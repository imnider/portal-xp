# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP door probe: an mkxp-z preloadScript for the emulator check of Essentials v21.1. Starts a new
# game and goes in and out of a house: the indoor and outdoor tilesets are the largest images of the
# game (8 and 16 MB in memory). FAILs if an image does not load. Result: sdmc:/portal-xp/test/doors.txt
module PortalXPDoors
  RESULT = 'sdmc:/portal-xp/test/doors.txt'
  TRIPS = 5
  STAY = 20 # frames on each map
  # Memory a long session would hold, in small pieces
  BALLAST = Array.new(10 * 64) { 'x' * 16_384 }

  @lines = []

  class << self
    attr_accessor :failed

    # The ids of an outdoor and an indoor map that use the two largest tilesets.
    def maps
      @maps ||= begin
        tilesets = load_data('Data/Tilesets.rxdata')
        found = {}
        load_data('Data/MapInfos.rxdata').keys.sort.each do |id|
          name = tilesets[load_data(format('Data/Map%03d.rxdata', id)).tileset_id].tileset_name
          found[name] ||= id if ['Outside', 'Interior general'].include?(name)
          break if found.size == 2
        end
        [found['Interior general'], found['Outside']]
      end
    end

    def update
      @frame = (@frame || 0) + 1
      return if @done || @frame % STAY != 0

      note if @frame > STAY
      trip = @frame / STAY
      return finish if trip > TRIPS || failed

      @t0 = System.uptime
      $game_temp.player_new_map_id = maps[trip % 2]
      $game_temp.player_new_x = $game_temp.player_new_y = 10
      $game_temp.player_new_direction = 2
      $game_temp.player_transferring = true
    end

    def note
      prof = PortalXPProfile.read
      @lines << format('  map %d: %.0f ms, heap used %d KiB, free %d KiB, linear free %d KiB', $game_map.map_id,
                       (@entered - @t0) * 1000, prof['heap_used_kb'], prof['heap_free_kb'], prof['linear_free_kb'])
    end

    def entered
      @entered = System.uptime
    end

    def finish
      @done = true
      File.write(RESULT, (["PORTALXP_TEST doors #{failed ? "FAIL #{failed}" : 'PASS'}"] + @lines).join("\n") + "\n")
    end
  end

  module IntroHook
    def main(*)
      Scene_Map.prepend(SceneHook)
      $stderr.singleton_class.prepend(ErrorHook)
      Game.start_new
      $map_factory.setup(PortalXPDoors.maps[0])
      $game_player.moveto(10, 10)
      $game_player.refresh
      pbMapInterpreter.clear
    end
  end

  module SceneHook
    def update(*)
      super
      PortalXPDoors.update
    rescue StandardError, SDLError, MKXPError => e
      PortalXPDoors.failed = "#{e.class}: #{e.message}"
      PortalXPDoors.finish
      raise
    end

    def transfer_player(*)
      super
      pbMapInterpreter.clear # no cutscene that waits for a button
      PortalXPDoors.entered
    end
  end

  # The map renderer replaces an image that does not load with a blank one and reports it here.
  module ErrorHook
    def puts(*args)
      PortalXPDoors.failed ||= args.first if args.first.to_s.start_with?('portal-xp tilemap:')
      super
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Intro'

    tp.disable
    tp.self.prepend(IntroHook)
  end.enable
end

Dir.mkdir('sdmc:/portal-xp/test') unless Dir.exist?('sdmc:/portal-xp/test')
