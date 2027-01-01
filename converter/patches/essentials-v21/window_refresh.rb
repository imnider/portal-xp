# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: draws each window once per frame.
# SpriteWindow places all its sprites again, and often redraws its frame, whenever one property changes:
# its position, size, skin, contents... Opening a message does that about ten times, and the start of a
# battle 60. Here a change only marks the window, and it is refreshed right before the screen is shown.
module PortalXP
  module WindowRefresh
    # window => whether its frame must be drawn again
    PENDING = {}.compare_by_identity

    def self.flush
      until PENDING.empty?
        window, redraw = PENDING.shift
        window.portal_xp_refresh(redraw) unless window.disposed?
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
