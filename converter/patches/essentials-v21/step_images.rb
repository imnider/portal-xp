# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: the images of the grass and dust animations are loaded when a map
# outdoors opens, while the screen is still dark, and not at the first step on grass, where loading them stops the game
# for about a tenth of a second. They stay from one map to the next, and are given back in a battle, which needs the
# memory.
module PortalXP
  module StepImages
    def transfer_player(*)
      @portal_xp_transfer = true
      super
    ensure
      @portal_xp_transfer = false
    end

    def createSpritesets(*)
      super
      portal_xp_hold_images
    end

    def disposeSpritesets(*)
      unless @portal_xp_transfer
        @portal_xp_images&.each_value(&:dispose) # a BitmapWrapper: counts one request less
        @portal_xp_images = nil
      end
      super
    end

    private

    def portal_xp_hold_images
      if @portal_xp_images
        # The game has emptied its cache: put them back, or it loads others
        @portal_xp_images.each { |key, bitmap| RPG::Cache.setKey(key, bitmap) unless RPG::Cache.fromCache(key) }
        return
      end
      return unless $game_map&.metadata&.outdoor_map

      @portal_xp_images = {}
      [Settings::GRASS_ANIMATION_ID, Settings::DUST_ANIMATION_ID].each do |id|
        animation = $data_animations[id]
        next if !animation || animation.animation_name.empty?

        path = "Graphics/Animations/#{animation.animation_name}"
        hue = animation.animation_hue
        key = hue.zero? ? path : [path, hue]
        @portal_xp_images[key] ||= RPG::Cache.animation(animation.animation_name, hue)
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
