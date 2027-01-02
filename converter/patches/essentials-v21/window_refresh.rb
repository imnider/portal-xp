# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: draws each window once per frame.
# SpriteWindow places all its sprites again, and often redraws its frame, whenever one property changes:
# its position, size, skin, contents... Opening a message does that about ten times, and the start of a
# battle 60. Here a change only marks the window, and it is refreshed right before the screen is shown.
# A window that only moves, or is told the place where it already is, is not refreshed: its sprites move. The sign with
# the name of a place took 7 ms of each frame for two seconds after entering it, also while it stood still.
module PortalXP
  module WindowRefresh
    # window => whether its frame must be drawn again
    PENDING = {}.compare_by_identity

    def self.flush
      until PENDING.empty?
        window, redraw = PENDING.shift
        window.portal_xp_refresh_now(redraw) unless window.disposed?
      end
    end

    # Not earlier: the scripts of the game redefine methods of Graphics while they load
    def self.watch_screen
      return if @watching

      @watching = true
      Graphics.singleton_class.prepend(Screen)
    end

    module Window
      def privRefresh(redraw = false)
        WindowRefresh.watch_screen
        PENDING[self] = redraw || PENDING[self] || false
      end

      def x=(value)
        return super unless portal_xp_only_moves?
        return if value == @x

        @x = value
        portal_xp_move
      end

      def y=(value)
        return super unless portal_xp_only_moves?
        return if value == @y

        @y = value
        portal_xp_move
      end

      def portal_xp_refresh_now(redraw)
        @portal_xp_places = @portal_xp_base = nil
        return portal_xp_refresh(redraw) unless @openness == 255 && @zoom_x == 1 && @zoom_y == 1

        x = @x
        y = @y
        # Whole numbers, to know afterwards how far from the corner each sprite is
        @portal_xp_base = [@x = x.to_i, @y = y.to_i]
        portal_xp_refresh(redraw)
        @x = x
        @y = y
        portal_xp_move unless @portal_xp_base == [x, y]
      end

      private

      def portal_xp_only_moves? = @visible && @portal_xp_base && !PENDING.key?(self)

      # The height is in oy: SpriteWindow leaves y alone, as sprites with the same z are drawn in the order of their y
      def portal_xp_move
        base_x, base_y = @portal_xp_base
        # SpriteWindow never places its sprite "pause"
        @portal_xp_places ||= @sprites.except('pause').values.compact.map { |sprite| [sprite, sprite.x - base_x, sprite.oy + base_y] }
        @portal_xp_places.each do |sprite, x, oy|
          next if sprite.disposed?

          sprite.x = @x + x
          sprite.oy = oy - @y
        end
      end
    end

    module Screen
      %i[update transition freeze snap_to_bitmap].each do |name|
        define_method(name) do |*args|
          WindowRefresh.flush
          super(*args)
        end
      end
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'SpriteWindow'

    tp.disable
    tp.self.alias_method(:portal_xp_refresh, :privRefresh)
    tp.self.send(:public, :portal_xp_refresh)
    tp.self.prepend(WindowRefresh::Window)
  end.enable
end
