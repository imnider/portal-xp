# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: animations on a map make only the sprites that they use.
# Each step on grass, and each bubble over a character, made 16 sprites and moved them all several times per
# frame. The grass uses one of them, the bubbles two. Several run at once when the player runs through grass.
# Left out when the game or a plugin has its own version of a method.
module PortalXP
  module AnimationCells
    SPRITES = 16

    @cells = {}.compare_by_identity
    @original = {}

    # Sprites that an animation uses, at least one: it holds the image
    def self.count(animation)
      @cells[animation] ||= animation.frames.first(animation.frame_max).map do |frame|
        data = frame.cell_data
        (0...[data.xsize, SPRITES].min).select { |i| (data[i, 0] || -1) != -1 }.max.to_i + 1
      end.max || 1
    end

    # Whether the class's own method, under the ones of these patches, is the one of Essentials
    def self.original?(owner, name)
      @original.fetch([owner, name]) do |key|
        method = owner.instance_method(name)
        method = method.super_method while method && method.owner != owner
        @original[key] = !method.nil? && method.source_location.to_a[0].to_s.include?('Sprite')
      end
    end

    module Animation
      def animation(animation, hit, height = 3)
        return super unless animation && AnimationCells.original?(SpriteAnimation, :animation) &&
                            AnimationCells.original?(SpriteAnimation, :x=) && AnimationCells.original?(SpriteAnimation, :y=)

        dispose_animation
        @_animation = animation
        @_animation_hit = hit
        @_animation_height = height
        @_animation_duration = animation.frame_max
        @_animation_index = -1
        rate = animation.name[/\[\s*(\d+?)\s*\]\s*$/, 1] || 20
        @_animation_time_per_frame = 1.0 / rate.to_i
        @_animation_timer_start = System.uptime
        bitmap = pbGetAnimation(animation.animation_name, animation.animation_hue)
        references = SpriteAnimation.class_variable_get(:@@_reference_count)
        references[bitmap] = (references[bitmap] || 0) + 1
        playing = SpriteAnimation.class_variable_get(:@@_animations)
        @_animation_sprites = []
        if animation.position != 3 || !playing.include?(animation)
          AnimationCells.count(animation).times do
            sprite = ::Sprite.new(viewport)
            sprite.bitmap = bitmap
            sprite.visible = false
            @_animation_sprites.push(sprite)
          end
          playing.push(animation) unless playing.include?(animation)
        end
        update_animation
      end

      # The game's own goes through 16 sprites, also where there are fewer
      def x=(value)
        by = value - x
        return if by == 0

        @_animation_sprites&.each { |s| s.x += by }
        @_loop_animation_sprites&.each { |s| s.x += by }
      end

      def y=(value)
        by = value - y
        return if by == 0

        @_animation_sprites&.each { |s| s.y += by }
        @_loop_animation_sprites&.each { |s| s.y += by }
      end
    end

    module OnTile
      def setCoords
        return super unless AnimationCells.original?(AnimationSprite, :setCoords)

        x = (((@tileX * Game_Map::REAL_RES_X) - @map.display_x) / Game_Map::X_SUBPIXELS).ceil + (Game_Map::TILE_WIDTH / 2)
        y = (((@tileY * Game_Map::REAL_RES_Y) - @map.display_y) / Game_Map::Y_SUBPIXELS).ceil + Game_Map::TILE_HEIGHT
        self.x = x if self.x != x
        self.y = y if self.y != y
      end
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'AnimationSprite'

    tp.disable
    tp.self.prepend(AnimationCells::OnTile)
  end.enable
end
