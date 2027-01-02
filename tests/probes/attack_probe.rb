# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP attack probe: an mkxp-z preloadScript for the emulator check of Essentials v21.1. Plays the
# attack animations with the largest images and one with a recolored image (960x1152, thousands of colors, 60 sprites) in a battle,
# attack animations with the largest images (960x1152, thousands of colors, 60 sprites) and one with a
# recolored image in a battle,
# textures grow too much. Results: sdmc:/portal-xp/test/attack.txt and attack-*.png (game content, keep it
# out of the repo).
module PortalXPAttack
  TEST_DIR = 'sdmc:/portal-xp/test'
  MOVES = %i[FOCUSENERGY MORNINGSUN EXPLOSION SILVERWIND DRAGONBREATH].freeze
  MAX_GROWTH_KB = 12_288

  @lines = []
  @ticks = 0
  @frames = 0

  class << self
    attr_accessor :move, :frames

    def press?
      @ticks += 1
      !@done && (@ticks % 30).zero?
    end

    def heap_left
      m = PortalXPProfile.read
      (m['heap_total_kb'] || 77_824) - m['heap_used_kb']
    end

    def free
      prof = PortalXPProfile.read
      format('heap %d, linear %d, video %d KiB', heap_left, prof['linear_free_kb'], prof['vram_free_kb'] || -1)
    end

    def break_up_heap
      blocks = []
      begin
        linear = PortalXPProfile.read['linear_free_kb']
        while blocks.size < 1000 && heap_left > 3072 && PortalXPProfile.read['linear_free_kb'] >= linear
          blocks << ("\1" * (64 << 10))
        end
      rescue NoMemoryError
        nil
      end
      freed = 0
      blocks.each_with_index do |s, i|
        next if i.even? || heap_left > 12_288

        s.clear
        freed += 1
      end
      @blocks = blocks
      @lines << "  heap: #{heap_left} KiB left, #{freed} pieces of 64 KiB"
    end

    def frame
      @frames += 1
      prof = PortalXPProfile.read
      @peak = [@peak || 0, prof['tex_linear_kb']].max
      return unless @frames == 12

      snap = Graphics.snap_to_bitmap
      snap.to_file("#{TEST_DIR}/attack-#{@move}.png")
      snap.dispose
    end

    def run(battle)
      break_up_heap
      # First as in the game, which loads the image while the clock of the animation runs (see the patch
      # animation_load_time), then with the image loaded.
      MOVES.product([false, true]).each do |move, loaded|
        @move = move
        graphic = nil
        pbLoadBattleAnimations.each { |a| graphic ||= a.graphic if a && a.name == "Move:#{move}" }
        image = loaded ? AnimatedBitmap.new("Graphics/Animations/#{graphic}") : nil
        @frames = 0
        before = @peak = PortalXPProfile.read['tex_linear_kb']
        t = System.uptime
        battle.pbAnimation(move, battle.battlers[0], [battle.battlers[1]])
        image&.dispose
        @lines << format('  %s %s: %.1f s, %d frames, textures %d KiB, at most %d more, free: %s', move, loaded ? "#{graphic} loaded" : 'cold', System.uptime - t, @frames, before, @peak - before, free)
        return finish("FAIL #{move} took #{@peak - before} KiB of textures") if @peak - before > MAX_GROWTH_KB
        return finish("FAIL #{move} was not shown") if @frames < (move == :DRAGONBREATH ? 4 : 12) # half a second long
      end
      finish('PASS')
    rescue StandardError, NoMemoryError, SDLError, MKXPError => e
      finish("FAIL #{@move} #{e.class}: #{e.message} (free: #{free})")
    end

    def finish(verdict)
      return if @done

      @done = true
      @blocks&.each(&:clear)
      File.write("#{TEST_DIR}/attack.txt", (["PORTALXP_TEST attack #{verdict}"] + @lines).join("\n") + "\n")
    end
  end

  module IntroHook
    def main(*)
      Input.singleton_class.prepend(InputHook)
      Battle::Scene.prepend(SceneHook)
      PBAnimationPlayerX.prepend(PlayerHook)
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
      WildBattle.start(:RATTATA, 3) if @portal_xp_frames == 30
    end
  end

  module SceneHook
    def pbCommandMenu(*)
      PortalXPAttack.run(@battle) unless @portal_xp_done
      @portal_xp_done = true
      3 # run
    end
  end

  module PlayerHook
    def update(*)
      super
      PortalXPAttack.frame
    end
  end

  module InputHook
    def trigger?(key)
      (key == Input::USE && PortalXPAttack.press?) || super
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Intro'

    tp.disable
    tp.self.prepend(IntroHook)
  end.enable
end

Dir.mkdir(PortalXPAttack::TEST_DIR) unless Dir.exist?(PortalXPAttack::TEST_DIR)
