# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: while the player chooses in the pause menu, a core of the console that
# the game does not use reads the images of the party and the bag. Opening the party stopped the game for half a second
# the first time, half of it for its 25 images. See battle_images.rb.
module PortalXP
  module MenuImages
    PANELS = %w[rect round].flat_map do |shape|
      ['', '_sel', '_faint', '_faint_sel', '_swap', '_swap_sel', '_swap_sel2'].map { |state| "Party/panel_#{shape}#{state}" }
    end
    # In the order of use. With .png where the game asks so: the engine knows an image by the name it was asked for
    ALWAYS = [
      'Party/bg.png', 'Party/panel_blank', *PANELS, 'statuses',
      *%w[icon_ball icon_ball_sel icon_cancel icon_cancel_sel overlay_hp_back overlay_hp_back_faint overlay_hp_back_swap
          overlay_hp overlay_lv.png].map { |name| "Party/#{name}" },
      'Bag/icon_slider', 'Bag/cursor', 'Bag/cursor_swap', 'left_arrow', 'right_arrow', 'Bag/icon_pocket'
    ].map { |name| "Graphics/UI/#{name}".freeze }.freeze

    def self.names
      icons = $player.party.map { |pokemon| GameData::Species.icon_filename_from_pokemon(pokemon) }
      pocket = $bag&.last_viewed_pocket
      bag = pocket ? ["Graphics/UI/Bag/bg_#{pocket}", "Graphics/UI/Bag/bag_#{pocket}"] : []
      [*icons.compact, *ALWAYS, *bag]
    end

    def pbStartPokemonMenu(*)
      begin
        PortalXPImages.prepare(MenuImages.names)
      rescue StandardError => e
        # The menus read them themselves
        $stderr.puts("portal-xp menu images: #{e.class}: #{e.message}")
      end
      super
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'PokemonPauseMenu'

    tp.disable
    tp.self.prepend(MenuImages)
  end.enable
end
