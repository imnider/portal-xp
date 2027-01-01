# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP battle probe: an mkxp-z preloadScript for the emulator check of Essentials v21.1. Starts a
# wild battle, opens the bag and looks at the picture: the background must be there. Battles need the
# most texture memory. Results: sdmc:/portal-xp/test/battle.txt and battle-bag.png (game content, keep
# it out of the repo).
module PortalXPBattle
  TEST_DIR = 'sdmc:/portal-xp/test'

  @lines = []
  @ticks = 0
  @bags = 0
  # The bag is checked in three battles; in the last one with this much texture memory taken away
  BATTLES = 3
  BALLAST = Array.new(ENV.fetch('BALLAST', '24').to_i)

  class << self
    attr_reader :done

    # Confirms messages: a short press twice a second.
    def press?
      @ticks += 1
      !@done && (@ticks % 30).zero?
    end

    def note(where)
      prof = PortalXPProfile.read
      @lines << format('  %s: linear free %d KiB, textures %d KiB (%d, unused %d KiB), heap used %d KiB', where,
                       prof['linear_free_kb'], prof['tex_linear_kb'], prof['tex_count'], prof['tex_dead_kb'],
                       prof['heap_used_kb'])
    end

    def take_memory
      BALLAST.map! { |b| b || Bitmap.new(512, 512) }
    end

    def bag(sprites)
      @bags += 1
      note("bag #{@bags}")
      @lines << "  #{PortalXPProfile.texture_sizes[0, 120]}"
      @lines << "  #{PortalXPProfile.read.select { |k, _| k.start_with?('png', 'files') }.map { |k, v| "#{k} #{v.round}" }.join(', ')}"
      sprites.each do |name, s|
        next unless s.is_a?(Sprite) && s.bitmap

        @lines << format('  %s %dx%d visible %s color %s', name, s.bitmap.width, s.bitmap.height, s.visible, s.color)
      end
      snap = Graphics.snap_to_bitmap
      snap.to_file("#{TEST_DIR}/battle-bag.png")
      points = [[4, 4], [500, 200], [300, 4], [4, 380]].map { |x, y| snap.get_pixel(x, y) }
      if points.none? { |c| c.red + c.green + c.blue > 60 }
        finish("FAIL bag #{@bags} has no background")
      elsif @bags == BATTLES
        finish('PASS')
      end
    end

    def finish(verdict)
      return if @done

      @done = true
      File.write("#{TEST_DIR}/battle.txt", (["PORTALXP_TEST battle #{verdict}"] + @lines).join("\n") + "\n")
    end
  end

  module IntroHook
    def main(*)
      Input.singleton_class.prepend(InputHook)
      Battle::Scene.prepend(SceneHook)
      PokemonBag_Scene.prepend(BagHook)
      Scene_Map.prepend(MapHook)
      Game.start_new
      $map_factory.setup(41)
      $game_player.moveto(18, 69)
      $game_player.refresh
      pbMapInterpreter.clear
      $player.party.push(Pokemon.new(:BULBASAUR, 20))
    end
  end

  module MapHook
    def update(*)
      super
      @portal_xp_frames = (@portal_xp_frames || 0) + 1
      return unless @portal_xp_frames == 30

      PortalXPBattle.note('map')
      (1..BATTLES).each do |n|
        PortalXPBattle.take_memory if n == BATTLES
        WildBattle.start(:PIDGEY, 3)
        PortalXPBattle.note("after battle #{n}")
      end
    rescue StandardError, SDLError, MKXPError => e
      PortalXPBattle.finish("FAIL #{e.class}: #{e.message}")
      raise
    end
  end

  module SceneHook
    def pbCommandMenu(*)
      @portal_xp_bag = !@portal_xp_bag
      @portal_xp_bag ? 1 : 3 # bag, then run
    end
  end

  module BagHook
    def pbChooseItem(*)
      3.times { Graphics.update }
      PortalXPBattle.bag(@sprites)
      nil # close
    end
  end

  module InputHook
    def trigger?(key)
      (key == Input::USE && PortalXPBattle.press?) || super
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Intro'

    tp.disable
    tp.self.prepend(IntroHook)
  end.enable
end

Dir.mkdir(PortalXPBattle::TEST_DIR) unless Dir.exist?(PortalXPBattle::TEST_DIR)
