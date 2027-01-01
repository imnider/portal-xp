# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: the images of the grass and dust animations are loaded when a map
# outdoors opens, while the screen is still dark, and not at the first step on grass, where loading them stops the game
# for about a tenth of a second. They are given back whenever the game takes its maps down: in a battle, which needs
# the memory, and before another map opens.
module PortalXP
  module StepImages
    def createSpritesets(*)
      super
      portal_xp_hold_images
    end

    def disposeSpritesets(*)
      @portal_xp_images&.each(&:dispose) # a BitmapWrapper: counts one request less
      @portal_xp_images = nil
      super
    end

    private

    def portal_xp_hold_images
      return if @portal_xp_images || !$game_map&.metadata&.outdoor_map

      @portal_xp_images = [Settings::GRASS_ANIMATION_ID, Settings::DUST_ANIMATION_ID].filter_map do |id|
        animation = $data_animations[id]
        next if !animation || animation.animation_name.empty?

        RPG::Cache.animation(animation.animation_name, animation.animation_hue)
      end
    rescue StandardError => e
      # The game loads them itself when it needs them
      $stderr.puts("portal-xp step images: #{e.class}: #{e.message}")
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Map'

    tp.disable
    tp.self.prepend(StepImages)
  end.enable
end
