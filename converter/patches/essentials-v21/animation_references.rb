# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: frees the image of map animations (grass, dust).
# SpriteAnimation asks RPG::Cache for the image once per animation, and the cache counts each request,
# but it gives back only one when the last animation ends. With two at the same time, as when walking on
# grass, the image is never freed. The next battle empties the cache, so the game then loads another
# copy: 2 MB more each time. SpriteAnimation keeps a list of the images, so Ruby cannot free them either.
# Here every animation gives back its own request.
module PortalXP
  module AnimationReferences
    def animation(animation, *)
      super
      # An animation for the whole screen that is already playing makes no sprites
      return unless animation && @_animation_sprites&.empty?

      path = "Graphics/Animations/#{animation.animation_name}"
      hue = animation.animation_hue
      bitmap = RPG::Cache.fromCache(hue.zero? ? path : [path, hue])
      references = SpriteAnimation.class_variable_get(:@@_reference_count)
      return unless bitmap && references[bitmap].to_i > 1

      references[bitmap] -= 1
      bitmap.dispose
    end

    def dispose_animation
      bitmap = @_animation_sprites&.first&.bitmap
      super
      PortalXP::AnimationReferences.give_back(bitmap)
    end

    def dispose_loop_animation
      bitmap = @_loop_animation_sprites&.first&.bitmap
      super
      PortalXP::AnimationReferences.give_back(bitmap)
    end

    # The game's own code has just counted this animation out, and freed the image if it was the last
    def self.give_back(bitmap)
      return unless bitmap

      references = SpriteAnimation.class_variable_get(:@@_reference_count)
      if references[bitmap].to_i.positive?
        bitmap.dispose # a BitmapWrapper: counts one request less
      else
        references.delete(bitmap)
      end
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'SpriteAnimation'

    tp.disable
    tp.self.prepend(AnimationCells::Animation) # first, so that what follows also sees its sprites
    tp.self.prepend(AnimationReferences)
  end.enable
end
