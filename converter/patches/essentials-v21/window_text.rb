# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: lays out and draws the text of a window once per frame.
# Window_AdvancedTextPokemon does both again each time its text, width or height is set, letter by letter, and each
# letter four times for its shadow. The window with the new stats after a level up, which is made and then given a width,
# stopped the battle for 0.15 s. Here a text only marks the window, and is drawn right before the screen is shown, or when
# something asks for what depends on it. Texts that appear letter by letter are left as they are.
module PortalXP
  module WindowText
    PENDING = {}.compare_by_identity

    def self.flush
      until PENDING.empty?
        window, = PENDING.first
        window.disposed? ? PENDING.delete(window) : window.portal_xp_text_now
      end
    end

    # Before the windows: a new text may change their contents
    module Refresh
      def flush
        WindowText.flush
        super
      end
    end

    module Window
      def setText(value)
        PENDING.delete(self)
        return super if @letterbyletter || value.nil? || value.empty?

        WindowRefresh.watch_screen
        @text = value
        PENDING[self] = true
      end

      def portal_xp_text_now
        return unless PENDING.delete(self)

        method(:setText).super_method.call(@text)
      end

      # It comes with the text
      def refresh
        super unless PENDING.key?(self)
      end

      def dispose
        PENDING.delete(self)
        super
      end

      # Without drawing the text again, the game keeps the colors that it had
      def setSkin(skin, redraw = true)
        portal_xp_text_now unless redraw
        super
      end

      %i[contents contents= oy= baseColor= shadowColor= letterbyletter= waitcount waitcount= busy? pausing? resume position
         maxPosition skipAhead startPause stopPause moveCursor cursorMode= update].each do |name|
        define_method(name) do |*args|
          portal_xp_text_now
          super(*args)
        end
      end
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Window_AdvancedTextPokemon'

    tp.disable
    tp.self.prepend(WindowText::Window)
    WindowRefresh.singleton_class.prepend(WindowText::Refresh)
  end.enable
end
