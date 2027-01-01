# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP grass probe: an mkxp-z preloadScript for the emulator check of Essentials v21.1. Two grass
# animations at the same time, as when walking, and then what the start of a battle does to the image
# cache, several times. FAILs if copies of the animation image stay in memory (2 MB each, one per
# battle). Result: sdmc:/portal-xp/test/grass.txt
module PortalXPGrass
  RESULT = 'sdmc:/portal-xp/test/grass.txt'
  ROUNDS = 5

  def self.copies
    GC.start(immediate_mark: true, immediate_sweep: true)
    count = 0
    ObjectSpace.each_object(Bitmap) { |b| count += 1 if !b.disposed? && b.width == 768 && b.height == 384 }
    count
  end

  module IntroHook
    def main(*)
      Scene_Map.prepend(SceneHook)
      Game.start_new
      $map_factory.setup(41)
      $game_player.moveto(18, 69)
      $game_player.refresh
      pbMapInterpreter.clear
    end
  end

  module SceneHook
    def update(*)
      super
      return if @portal_xp_done

      @portal_xp_done = true
      shown = left = ready = 0
      PortalXPGrass::ROUNDS.times do
        2.times do |i|
          spriteset.addUserAnimation(Settings::GRASS_ANIMATION_ID, 18 + i, 69, true, 1)
          3.times { updateSpritesets; Graphics.update }
        end
        shown = [shown, PortalXPGrass.copies].max
        60.times { updateSpritesets; Graphics.update }
        disposeSpritesets # pbSceneStandby, when a battle starts
        RPG::Cache.clear
        left = [left, PortalXPGrass.copies].max
        createSpritesets
        ready += 1 if PortalXPGrass.copies == 1 # loaded before the first step on grass
      end
      verdict = shown.zero? ? 'FAIL no animation was shown' : !left.zero? ? "FAIL #{left} copies left" : ready == PortalXPGrass::ROUNDS ? 'PASS' : "FAIL ready only #{ready} times"
      File.write(PortalXPGrass::RESULT, "PORTALXP_TEST grass #{verdict}\n  rounds #{PortalXPGrass::ROUNDS}, copies while shown #{shown}, left #{left}, ready #{ready}\n")
    rescue StandardError => e
      File.write(PortalXPGrass::RESULT, "PORTALXP_TEST grass FAIL #{e.class}: #{e.message} #{e.backtrace&.first}\n")
      raise
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Intro'

    tp.disable
    tp.self.prepend(IntroHook)
  end.enable
end

Dir.mkdir('sdmc:/portal-xp/test') unless Dir.exist?('sdmc:/portal-xp/test')
