# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: near a door, a core of the console that the game does not use reads the
# room behind it: the map, its tileset and its characters. The first time they are needed the console searches each file
# in its folder, up to 63 ms for one character, and the player saw the game stop several times after going in. The maps
# joined to this one at its edges are read too. See battle_images.rb.
module PortalXP
  module MapImages
    NEAR = 10 # tiles
    EVERY = 15 # frames

    # Map number => names of its images, or nil while it is read
    IMAGES = {}

    def self.file(id) = format('Data/Map%03d.rxdata', id)

    # [x, y, map] of each event that takes the player to another map
    def self.doors
      $game_map.events.values.filter_map do |event|
        jump = event.list&.find { |command| command.code == 201 && command.parameters[0] == 0 }
        [event.x, event.y, jump.parameters[1]] if jump && jump.parameters[1] != $game_map.map_id
      end
    end

    def self.neighbours
      ids = []
      MapFactoryHelper.eachConnectionForMap($game_map.map_id) { |connection| ids << connection[0] << connection[3] }
      ids.uniq - [$game_map.map_id]
    end

    def self.names(tileset_id, characters)
      tileset = $data_tilesets[tileset_id]
      names = characters.map { |name| "Graphics/Characters/#{name}" }
      return names unless tileset

      ["Graphics/Tilesets/#{tileset.tileset_name}",
       *tileset.autotile_names.reject(&:empty?).map { |name| "Graphics/Autotiles/#{name}" }, *names]
    end

    # The player running: the first time it took 26 ms in the middle of a walk
    def self.player
      name = $player && GameData::PlayerMetadata.get($player.character_ID).run_charset
      name ? ["Graphics/Characters/#{name}"] : []
    end

    def self.take_maps
      while (file, tileset_id, characters = PortalXPImages.take_map)
        IMAGES[file[/\d+/].to_i] = names(tileset_id, characters)
      end
    end

    # After a battle or a menu too: they may have taken the memory
    def createSpritesets(*)
      super
      @portal_xp_places = nil
    end

    def update(*)
      super
      return if @portal_xp_failed || (Graphics.frame_count % EVERY) != 0

      begin
        portal_xp_read_ahead
      rescue StandardError => e
        # The game reads them itself
        @portal_xp_failed = true
        $stderr.puts("portal-xp map images: #{e.class}: #{e.message}")
      end
    end

    private

    def portal_xp_read_ahead
      MapImages.take_maps
      if @portal_xp_map != $game_map.map_id || !@portal_xp_places
        @portal_xp_map = $game_map.map_id
        @portal_xp_places = MapImages.doors
        @portal_xp_left = MapImages.neighbours
        @portal_xp_done = []
        PortalXPImages.prepare_first(MapImages.player)
      end
      near = @portal_xp_places.map { |x, y, id| [($game_player.x - x).abs + ($game_player.y - y).abs, id] }
      near = near.select { |distance, _| distance <= NEAR }.sort.map(&:last)
      # One at a time: the next when its images are in the list
      id = (near + @portal_xp_left - @portal_xp_done).first
      return unless id

      unless IMAGES.key?(id)
        IMAGES[id] = nil
        PortalXPImages.prepare_map(MapImages.file(id))
      end
      return unless IMAGES[id]

      @portal_xp_done << id
      PortalXPImages.prepare_first(IMAGES[id])
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Map'

    tp.disable
    tp.self.prepend(MapImages)
  end.enable
end
