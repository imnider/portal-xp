# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: no work in each frame for what cannot be seen or does nothing.
# On a map with 96 events the game places every character, shadow and light again in each frame, also those
# far off the screen, and goes through every event that stands still. (Essentials means to leave out
# distant events, but never does: each one counts as updated in the frame before.) Here
# - a character or light that is off the screen, and was when it was last placed, stays as it is;
# - an event that stands still, runs nothing and is not under the player skips its update;
# - the images of characters far from the screen are not all loaded when a map opens, but one in each of the
#   following frames, or when they come near;
# - those that stay away for some frames are not even asked until then (SleepList);
# - empty pictures, and the shadows of the player from distant lights, are not gone through;
# - what the shadows of a character have in common is worked out once for all of them;
# - the tint and the light of the time of day are worked out once per frame.
# Each part is left out when the game or a plugin has its own version of the method.
module PortalXP
  module OffScreen
    # Positions of characters and maps are in quarters of a pixel
    MARGIN = 96 * 4 # around the screen: shadows, offsets, jumps

    LOOK_AGAIN = 12 # frames, at most
    @turn = 0
    FAST = 32 * 4 # further than anything moves in a frame, also in a slow one

    # Counts the frames in which the map is updated. A variable, because thousands of reads per frame add up.
    $portal_xp_tick = 0

    # Characters whose image is not loaded yet
    WAITING = []

    module Tick
      def update
        $portal_xp_tick += 1
        super
        sprite = WAITING.shift
        sprite = WAITING.shift while sprite&.disposed?
        sprite&.portal_xp_prepare
      end
    end

    # The sprites of a map, its lights, or the shadows of a character. While the map is updated, `each` leaves out
    # those that have said for how long they are away. Any jump of the tick, as when the view jumps, wakes all.
    module SleepList
      @updating = false
      class << self
        attr_accessor :updating
      end

      # Says until when it is away, or nil
      module Sleeper
        attr_reader :portal_xp_away
      end

      def each
        return super unless block_given? && SleepList.updating

        tick = $portal_xp_tick
        if @size_then != size || tick - @tick > 1
          @awake = to_a.dup
          @asleep = {}
          @size_then = size
        elsif (due = @asleep.delete(tick))
          @awake.concat(due)
        end
        @tick = tick
        i = 0
        while (sprite = @awake[i])
          yield sprite
          if Sleeper === sprite && (away = sprite.portal_xp_away) && away > tick
            (@asleep[away] ||= []) << sprite
            last = @awake.pop # takes its place
            @awake[i] = last if i < @awake.size
          else
            i += 1
          end
        end
        self
      end

      # Another sprite in the place of one
      def []=(*)
        @size_then = nil
        super
      end

      def clear
        @size_then = nil
        super
      end

      module Map
        def update
          [@character_sprites, @usersprites].each { |list| list.extend(SleepList) if list && !(SleepList === list) }
          before = SleepList.updating
          SleepList.updating = true
          super
        ensure
          SleepList.updating = before
        end
      end

      # A character is put somewhere else at once
      module Moved
        def moveto(*)
          $portal_xp_tick += LOOK_AGAIN
          super
        end
      end
    end

    # The view jumps: everything is looked at again
    module View
      def display_x=(value)
        $portal_xp_tick += LOOK_AGAIN if (value - @display_x.to_i).abs > FAST
        super
      end

      def display_y=(value)
        $portal_xp_tick += LOOK_AGAIN if (value - @display_y.to_i).abs > FAST
        super
      end
    end

    # For how many frames the character stays off the screen for sure: 0 if it may be on it
    def self.away(character, width, height)
      map = character.map
      x = character.real_x - map.display_x
      y = character.real_y - map.display_y
      wide = MARGIN + (width * 4)
      high = MARGIN + (height * 4)
      far = [x - WIDTH - wide, -x - wide - (character.width * 128), y - HEIGHT - high, -y - high].max
      far > 0 ? frames(far) : 0
    end

    # Not the same for all, or they would all be looked at in the same frame
    def self.frames(far)
      n = (far / FAST).to_i + 1
      n < 7 ? n : [n, LOOK_AGAIN - (@turn = (@turn + 1) % 6)].min
    end

    module Character
      include SleepList::Sleeper

      UNKNOWN = 256 # pixels: the size of a character before its image is loaded

      def update
        c = @character
        if @portal_xp_waiting.nil?
          @portal_xp_waiting = c.is_a?(Game_Event) && c.animation_id == 0 && look_away
          WAITING << self if @portal_xp_waiting
        end
        if @portal_xp_waiting
          return if $portal_xp_tick < @portal_xp_away && c.real_x == @portal_xp_x && c.real_y == @portal_xp_y
          return if c.animation_id == 0 && look_away

          @portal_xp_waiting = false
        end
        if @portal_xp_away && c.animation_id == 0 && c.tile_id == @tile_id && c.character_name.equal?(@character_name)
          # moved at once to another place: look
          return if $portal_xp_tick < @portal_xp_away && c.real_x == @portal_xp_x && c.real_y == @portal_xp_y
          return if look_away
        end

        super
        @portal_xp_away = nil
        return unless c.is_a?(Game_Event) && @animations.empty? && @loopAnimations.empty?

        look_away
      end

      def portal_xp_prepare
        return unless @portal_xp_waiting

        @portal_xp_waiting = @portal_xp_away = false
        update
      end

      private

      def look_away
        frames = OffScreen.away(@character, @cw || UNKNOWN, @ch || UNKNOWN)
        return @portal_xp_away = nil if frames == 0

        @portal_xp_x = @character.real_x
        @portal_xp_y = @character.real_y
        @portal_xp_away = $portal_xp_tick + frames
      end
    end

    module Light
      include SleepList::Sleeper

      def update
        return super if !@light || !@event

        return if @portal_xp_away && $portal_xp_tick < @portal_xp_away

        @portal_xp_size ||= [@light.bitmap.width, @light.bitmap.height].max
        frames = OffScreen.away(@event, @portal_xp_size, @portal_xp_size)
        super unless @portal_xp_away && frames > 0
        @portal_xp_away = frames > 0 ? $portal_xp_tick + frames : nil
      end
    end

    # How wet the ground of a berry plant is
    module Moisture
      include SleepList::Sleeper

      def update
        return super if !@sprite || !@event
        return if @portal_xp_away && $portal_xp_tick < @portal_xp_away

        frames = OffScreen.away(@event, 32, 32)
        plant = @event.variable
        nothing = @moisture_stage == -1 && !(plant.is_a?(BerryPlantData) && plant.planted?)
        super unless nothing || (@portal_xp_away && frames > 0)
        @portal_xp_away = frames > 0 ? $portal_xp_tick + frames : nil
      end
    end

    # The player has a shadow for every light of the map, and most are too far away to throw one
    module Shadow
      include SleepList::Sleeper

      @frame = @of = @x = @y = nil
      class << self
        attr_reader :x, :y, :screen_x, :screen_y, :screen_z, :pattern, :direction, :shown, :blend, :bush

        # What all shadows of a character need, once per frame
        def look(character)
          frame = $portal_xp_tick
          return if @frame == frame && @of.equal?(character)

          map = character.map
          @frame = frame
          @of = character
          @x = character.real_x - map.display_x
          @y = character.real_y - map.display_y
          @placed = false
        end

        def place(character, height)
          return if @placed == height

          @placed = height
          @screen_x = ScreenPosHelper.pbScreenX(character)
          @screen_y = ScreenPosHelper.pbScreenY(character)
          @screen_z = ScreenPosHelper.pbScreenZ(character, height) - 1
          @pattern = character.pattern
          @direction = character.direction
          @shown = !character.transparent
          @blend = character.blend_type
          @bush = character.bush_depth
        end
      end

      # The same as in the game, when only places have changed since an update of the game's own
      def portal_xp_place
        c = @character
        Shadow.place(c, @ch)
        x = Shadow.screen_x
        y = Shadow.screen_y
        dx = ScreenPosHelper.pbScreenX(@source) - x
        dy = ScreenPosHelper.pbScreenY(@source) - y
        if (dx * dx) + (dy * dy) > @distancemax * @distancemax
          self.opacity = 0
          return
        end
        angle = self.angle
        direction = Shadow.direction
        direction = 10 - direction if angle > 90 || angle < -90
        self.src_rect.set(Shadow.pattern * @cw, (direction - 2) / 2 * @ch, @cw, @ch)
        y -= 5
        dy += 5
        self.visible = Shadow.shown
        self.x = x
        self.y = y
        self.z = Shadow.screen_z
        self.blend_type = Shadow.blend
        self.bush_depth = Shadow.bush
        @deltax = dx
        @deltay = dy
        @distance = (dx * dx) + (dy * dy)
        self.opacity = @self_opacity * 13_000 / ((@distance * 370 / @distancemax) + 6000)
        self.angle = 57.3 * Math.atan2(dx, dy)
        @angle_trigo = self.angle + 90
        @angle_trigo += 360 if @angle_trigo < 0
      end

      def update
        return if @portal_xp_away && $portal_xp_tick < @portal_xp_away

        Shadow.look(@character)
        map = @source.map
        x = (@source.real_x - map.display_x - Shadow.x).abs
        y = (@source.real_y - map.display_y - Shadow.y).abs
        far = [x, y].max - ((@distancemax + 64) * 4)
        if far > 0
          self.opacity = 0 unless @portal_xp_away
          @portal_xp_away = $portal_xp_tick + OffScreen.frames(far)
          return
        end
        @portal_xp_away = nil
        c = @character
        if @portal_xp_plain && c.tile_id == 0 && c.animation_id == 0 && c.character_name == @character_name &&
           c.character_hue == @character_hue
          return portal_xp_place
        end

        super
        # not with pieces of a tileset, images that move, angles that are left out, or an animation
        @portal_xp_plain = @tile_id == 0 && @anglemin == 0 && @anglemax == 0 && @chbitmap.is_a?(AnimatedBitmap) &&
                           @chbitmap.totalFrames <= 1 && @animations.empty? && @loopAnimations.empty? && self.opacity > 0
      end
    end

    # A game has 100 pictures, nearly always empty: they are not gone through until one is shown
    module Pictures
      @changes = 0
      class << self
        attr_accessor :changes
      end

      module Picture
        def show(*)
          Pictures.changes += 1
          super
        end

        def erase(*)
          Pictures.changes += 1
          super
        end
      end

      module Global
        def initialize(*)
          super
          @picture_sprites.extend(List)
        end
      end

      module List
        def each
          return super unless block_given?
          return self if @seen == Pictures.changes

          super
          # an empty one has no sprite
          @seen = all? { |p| p.instance_variable_get(:@sprite).nil? } ? Pictures.changes : nil
          self
        end
      end
    end

    module Event
      def update
        if @updated_last_frame && @move_type == 0 && !@interpreter && !@step_anime && !@need_refresh && !@starting &&
           !@move_route_forcing && !@moveto_happened && !@move_timer && !@jump_timer &&
           !@moved_this_frame && !@moved_last_frame && @trigger != 3 && @trigger != 4 &&
           (@trigger != 2 || !at_coordinate?($game_player.x, $game_player.y))
          @last_update_time = nil # no time has passed for it
          return
        end

        super
      end
    end

    module DayMinutes
      def pbGetDayNightMinutes
        frame = Graphics.frame_count
        return @portal_xp_minutes if @portal_xp_frame == frame

        @portal_xp_frame = frame
        @portal_xp_minutes = super
      end
    end

    module Tint
      Black = Struct.new(:tone)

      private

      # Works the tone out for an object of its own, and gives it to all others in the same frame
      def pbDayNightTint(object)
        frame = Graphics.frame_count
        if @@frame != frame || !@@map.equal?($game_map) || !@@scene.equal?($scene)
          return super unless $scene.is_a?(Scene_Map)

          @@frame = frame
          @@map = $game_map
          @@scene = $scene
          super(@@shared)
        end
        t = @@shared.tone
        object.tone.set(t.red, t.green, t.blue, t.gray)
      end

      def self.prepare
        class_variable_set(:@@frame, nil)
        class_variable_set(:@@map, nil)
        class_variable_set(:@@scene, nil)
        class_variable_set(:@@shared, Black.new(Tone.new(0, 0, 0, 0)))
      end
    end

    # Whether a method is the one of these scripts of Essentials
    def self.original?(owner, name, *scripts)
      file, = owner.instance_method(name).source_location
      scripts.any? { |s| file.to_s.include?(s) }
    rescue NameError
      false
    end

    # When the first map opens: all scripts and plugins are loaded
    def self.install
      return if @installed

      @installed = true
      const_set(:WIDTH, Graphics.width * 4) # known once the game has set its screen
      const_set(:HEIGHT, Graphics.height * 4)
      if original?(Sprite_Picture, :update, 'Sprite_Picture') && original?(Game_Picture, :show, 'Game_Picture') &&
         original?(Game_Picture, :erase, 'Game_Picture') && original?(Spriteset_Global, :update, 'Spriteset_Global')
        Game_Picture.prepend(Pictures::Picture)
        Spriteset_Global.prepend(Pictures::Global)
      end
      install_sprites if original?(Game_Map, :display_x=, 'Game_Map') && original?(Game_Map, :display_y=, 'Game_Map')
      if original?(Game_Event, :update, 'Game_Event') && original?(Game_Character, :update, 'Game_Character')
        Game_Event.prepend(Event)
      end
      if original?(PBDayNight.singleton_class, :pbGetDayNightMinutes, 'Overworld_Time')
        PBDayNight.singleton_class.prepend(DayMinutes)
      end
      if original?(Object, :pbDayNightTint, 'Overworld_Time')
        Tint.prepare
        Object.prepend(Tint)
      end
    end

    def self.install_sprites
      Game_Map.prepend(View)
      Spriteset_Global.prepend(Tick)
      if original?(Spriteset_Map, :update, 'AnimationSprite', 'Spriteset_Map') && original?(Game_Character, :moveto, 'Game_Character')
        Spriteset_Map.prepend(SleepList::Map)
        Game_Character.prepend(SleepList::Moved)
      end
      Sprite_Character.prepend(Character) if original?(Sprite_Character, :update, 'Sprite_Character', 'Sprite_DynamicShadows')
      Sprite_Shadow.prepend(Shadow) if Object.const_defined?(:Sprite_Shadow) && original?(Sprite_Shadow, :update, 'DynamicShadows')
      if Object.const_defined?(:BerryPlantMoistureSprite) && original?(BerryPlantMoistureSprite, :update, 'BerryPlants')
        BerryPlantMoistureSprite.prepend(Moisture)
      end
      %w[LightEffect_Basic LightEffect_DayNight].each do |name|
        next unless Object.const_defined?(name) && original?(Object.const_get(name), :update, 'Overlays')

        Object.const_get(name).prepend(Light)
      end
    end

    module Install
      def new(*)
        OffScreen.install
        super
      end
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Map'

    tp.disable
    tp.self.singleton_class.prepend(OffScreen::Install)
  end.enable
end
