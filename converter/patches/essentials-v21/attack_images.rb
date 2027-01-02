# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: while the player chooses in a battle, a core of the console that the game
# does not use reads the animation sheets of the moves that the Pokémon in it have. The first attack stopped the game
# for 148 ms: 87 to read its sheet and 26 for the table of animations, which is now read while the map is dark. See
# battle_images.rb.
module PortalXP
  module AttackImages
    def self.names(scene, battle)
      animations = pbLoadBattleAnimations or return []
      battle.battlers.compact.reject(&:fainted?).flat_map do |battler|
        battler.moves.compact.filter_map do |move|
          id, = scene.pbFindMoveAnimation(move.id, battler.index, 0)
          sheet = id && animations[id]&.graphic
          "Graphics/Animations/#{sheet}" unless sheet.nil? || sheet.empty?
        end
      end.uniq
    end

    def pbCommandMenuEx(*)
      begin
        names = AttackImages.names(self, @battle)
        PortalXPImages.prepare(names)
      rescue StandardError => e
        # The attack reads it itself
        $stderr.puts("portal-xp attack images: #{e.class}: #{e.message}")
      end
      super
    end

    module Map
      def createSpritesets(*)
        super
        pbLoadMoveToAnim
      end
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class)

    case tp.self.name
    when 'Scene_Map' then tp.self.prepend(AttackImages::Map)
    when 'Battle::Scene'
      next unless tp.self.method_defined?(:pbCommandMenuEx)

      tp.self.prepend(AttackImages)
      tp.disable
    end
  end.enable
end
