# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP probe, loaded before the map probe (check visible), which then walks where the most characters stand in
# a route at night and two towns with Essentials' own movement: after every frame, every character, light and shadow that can be seen must be where the game's own formulas put it, so that the patch
# off_screen leaves out only work that nobody can notice. A mistake is raised as an error.
module PortalXPMapProbe
  MAPS = [41, 5, 7].freeze # a route with 48 lights, Lappet Town, Cedolan City
  FRAMES = 200
end

module PortalXPVisible
  @frames = @seen = @away = @lights = 0

  class << self
    # The tile with the most characters around it
    def crowd
      shown = $game_map.events.values.reject { |e| e.character_name.empty? }
      best = shown.max_by { |e| shown.count { |o| (o.x - e.x).abs < 7 && (o.y - e.y).abs < 5 } }
      best ? [best.x, best.y] : [$game_map.width / 2, $game_map.height / 2]
    end

    def check(scene)
      night if @frames == 0
      windows if @frames == 10
      @frames += 1
      raise 'visible_probe: no light was seen' if @frames == 150 && @lights == 0
      bad = []
      scene.instance_variable_get(:@spritesets).each_value do |set|
        set.instance_variable_get(:@character_sprites).each { |s| character(s, bad) }
        set.instance_variable_get(:@usersprites).each { |s| light(s, bad) if s.is_a?(LightEffect_DayNight) && !s.disposed? }
      end
      player = scene.spritesetGlobal.playersprite
      character(player, bad)
      player.instance_variable_get(:@ombrelist).each do |s|
        source = s.instance_variable_get(:@source)
        range = s.instance_variable_get(:@distancemax)
        bad << "shadow of #{source.name}" if s.opacity.positive? != s.in_range?(s.character, source, range)
      end
      $stderr.puts("visible: #{$game_map.map_id}: seen #{@seen}, away #{@away}, lights #{@lights}") if @frames % 100 == 0
      @want ||= PBDayNight::HOURLY_TONES[19]
      tone(scene.map_renderer, 'the map', bad)
      raise "visible_probe: #{bad.size} out of place: #{bad.first(4).join('; ')}" unless bad.empty?
    end

    # A window that moves without a refresh has each of its sprites where the refresh of the game puts them
    def windows
      quick = 0
      [Window_AdvancedTextPokemon.new('Some place'), Window_CommandPokemon.new(%w[One Two Three])].each do |w|
        [255, 120].each do |openness|
          w.openness = openness
          PortalXP::WindowRefresh.flush
          [[0, 0], [5, -40], [0, -39.6], [0, -12.3], [0, -0.4], [3.7, 0.0], [3.7, 8.5], [100, 200], [100, 200]].each do |x, y|
            w.x = x
            w.y = y
            quick += 1 unless PortalXP::WindowRefresh::PENDING.key?(w)
            PortalXP::WindowRefresh.flush
            got = places(w)
            w.portal_xp_refresh(false)
            wrong = got.reject { |k, v| places(w)[k] == v }
            raise "visible_probe: #{w.class} at #{x}, #{y}: #{wrong} not #{places(w).slice(*wrong.keys)}" unless wrong.empty?

            w.send(:privRefresh)
            PortalXP::WindowRefresh.flush
          end
        end
        w.dispose
      end
      raise "visible_probe: #{quick} windows moved without a refresh" unless quick == 18
      $stderr.puts('visible: windows in their place')
    end

    def places(window)
      window.instance_variable_get(:@sprites).transform_values { |s| [s.x, s.y, s.ox, s.oy, s.zoom_x, s.zoom_y, s.visible] }
    end

    # Lights are only drawn in the dark. It is always 19:00, when the map is tinted.
    def night
      PBDayNight.define_singleton_method(:getShade) { 0 }
      Object.define_method(:pbGetTimeNow) { Time.local(2026, 6, 1, 19, 0, 0) }
      PBDayNight.instance_variable_set(:@dayNightToneLastUpdate, nil)
    end

    def tone(object, name, bad)
      return if @frames < 3 # drawn before the hour was set

      got, want = [object.tone, @want].map { |t| [t.red, t.green, t.blue, t.gray].map(&:round) }
      bad << "tone of #{name} #{got} not #{want}" if got != want
    end

    def on_screen?(x, y, width, height)
      x + width > 0 && x - width < Graphics.width && y + height > 0 && y - height < Graphics.height
    end

    def character(sprite, bad)
      c = sprite.character
      return if c.character_name.empty? && c.tile_id.zero?

      x = c.screen_x
      y = c.screen_y
      return @away += 1 unless on_screen?(x, y, sprite.src_rect.width, sprite.src_rect.height)

      @seen += 1
      got = [sprite.x, sprite.y, sprite.opacity, sprite.visible]
      want = [x, y, c.opacity, !c.transparent]
      want << [c.pattern, (c.direction - 2) / 2] && got << [sprite.src_rect.x / sprite.src_rect.width, sprite.src_rect.y / sprite.src_rect.height] if c.tile_id.zero?
      tone(sprite, "character #{c.id}", bad) if sprite.visible && sprite.blend_type.zero? && c.is_a?(Game_Player)
      bad << "#{c.id} #{got} not #{want}" if got != want
    end

    def light(light, bad)
      event = light.instance_variable_get(:@event)
      sprite = light.instance_variable_get(:@light)
      x = event.screen_x
      y = event.screen_y - (event.height * 16)
      return unless sprite.opacity.positive? && on_screen?(x, y, sprite.bitmap.width, sprite.bitmap.height)

      @lights += 1
      bad << "light #{event.id} #{[sprite.x, sprite.y]} not #{[x, y]}" if [sprite.x, sprite.y] != [x, y]
    end

    attr_reader :seen, :away
  end

  module Map
    def update(*)
      super
      PortalXPVisible.check(self) unless disposed_map?
    end

    def disposed_map? = @spritesets.nil? || @spritesets.empty?
  end
end
TracePoint.new(:end) do |tp|
  next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Map'

  tp.disable
  tp.self.prepend(PortalXPVisible::Map)
end.enable
