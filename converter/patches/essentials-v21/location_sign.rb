# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: walking into a joined map stopped the game for 62 ms, 42 of them for the
# sign with its name. Its text was drawn twice, the second time to fit a size that it had already; and all of it in the
# frame that changes the map. Now it is made in the next frame and its border in the one after, while it is still
# above the screen.
module PortalXP
  # A new window already has the size of its text: fitting it to the same text again changes nothing
  module FittedText
    def initialize(text = '', *)
      super
      @portal_xp_fitted = portal_xp_fit(text.dup, Graphics.width)
    end

    def portal_xp_fit(text, maxwidth)
      font = contents.font
      [text, maxwidth, @letterbyletter, font.name, font.size, font.bold, font.italic]
    end

    def resizeToFit(text, maxwidth = -1)
      super unless @portal_xp_fitted && @portal_xp_fitted == portal_xp_fit(text, maxwidth)
    end

    # Everything that draws the text again or for another size comes through one of these
    def setText(*)
      @portal_xp_fitted = nil
      super
    end

    def refresh(*)
      @portal_xp_fitted = nil
      super
    end

    def setSkin(*)
      @portal_xp_fitted = nil
      super
    end

    def contents=(*)
      @portal_xp_fitted = nil
      super
    end
  end

  module LocationSign
    def initialize(name)
      @portal_xp_sign = [name, $game_map.map_id]
      @portal_xp_wait = true # the frame that changes the map
    end

    def update
      return super unless @portal_xp_sign || @portal_xp_border
      return @portal_xp_wait = false if @portal_xp_wait

      if @portal_xp_sign
        name, map = @portal_xp_sign
        @portal_xp_sign = nil
        return @portal_xp_gone = true if map != $game_map.map_id

        portal_xp_make(name)
        @portal_xp_border = WindowRefresh::PENDING.delete(@window) == true
        return
      end
      @portal_xp_border = false
      WindowRefresh::PENDING[@window] = true unless @window.disposed?
      super
    end

    def disposed? = @portal_xp_sign ? false : @portal_xp_gone || super

    def dispose
      return super unless @portal_xp_sign || @portal_xp_gone

      @portal_xp_sign = nil
      @portal_xp_gone = true
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class)

    case tp.self.name
    when 'Window_AdvancedTextPokemon' then tp.self.prepend(FittedText)
    when 'LocationWindow'
      tp.self.alias_method(:portal_xp_make, :initialize)
      tp.self.prepend(LocationSign)
      tp.disable
    end
  end.enable
end
