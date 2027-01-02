# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: the images that every battle needs are read while the player walks, by a
# core of the console that the game does not use. A battle reads 25 images in one frame, which stopped the game for
# over half a second the first time. The engine leaves them out when memory is short.
module PortalXP
  module BattleImages
    # The largest first. With .png where the game asks so: the engine knows an image by the name it was asked for
    ALWAYS = %w[
      UI/Battle/cursor_fight UI/Battle/cursor_target UI/Battle/cursor_command
      Battle\ animations/black_screen UI/Battle/overlay_message UI/Battle/overlay_fight UI/Battle/overlay_command
      UI/types UI/Battle/databox_normal UI/Battle/ability_bar UI/Battle/databox_normal_foe
      Battle\ animations/black_bar UI/Battle/cursor_mega UI/Battle/cursor_shift UI/Battle/icon_numbers
      UI/Battle/overlay_lineup UI/Battle/overlay_hp UI/Battle/overlay_exp UI/Battle/overlay_lv.png
      UI/Battle/icon_own.png UI/Battle/icon_ball UI/Battle/icon_ball_empty
      UI/pause_arrow Transitions/black_square
      Battle\ animations/ballBurst_ray Battle\ animations/ballBurst_particle
    ].map { |name| "Graphics/#{name}".freeze }.freeze

    MOST_SPECIES = 16

    def self.names
      back = $player && GameData::TrainerType.player_back_sprite_filename($player.trainer_type)
      [back, *ALWAYS, *backdrop, MessageConfig.pbGetSystemFrame, *own_pokemon, *wild_pokemon].compact.reject(&:empty?).uniq
    end

    # The first to fight, and its ball
    def self.own_pokemon
      pokemon = $player&.first_able_pokemon
      return [] unless pokemon

      [GameData::Species.back_sprite_filename(pokemon.species, pokemon.form, pokemon.gender, pokemon.shiny?),
       GameData::Species.shadow_filename(pokemon.species, pokemon.form),
       *['', '_open'].map { |state| "Graphics/Battle animations/ball_#{pokemon.poke_ball}#{state}" }]
    end

    # Those of this map, the most frequent first
    def self.wild_pokemon
      chances = Hash.new(0)
      tables = $PokemonEncounters&.instance_variable_get(:@encounter_tables) || {}
      tables.each_value { |list| list.each { |chance, species, *| chances[species] += chance } }
      chances.sort_by { |_, chance| -chance }.first(MOST_SPECIES).flat_map do |id, _|
        species = GameData::Species.try_get(id)
        next [] unless species

        [GameData::Species.front_sprite_filename(species.species, species.form),
         GameData::Species.shadow_filename(species.species, species.form)]
      end
    end

    # As the game chooses them in Battle::Scene#pbCreateBackdropSprites. The ground depends on the tile: tall grass
    # where there are wild Pokémon on land. That of other tiles is read when the player steps on them, see update.
    def self.backdrop
      [timed(background, 'bg'), timed(background, 'message'),
       *ground($PokemonEncounters&.has_normal_land_encounters? ? 'grass' : nil)]
    end

    def self.background
      name = $game_map.metadata&.battle_background
      !name || name.empty? ? 'indoor1' : name
    end

    # kind: GameData::Environment#battle_base, such as "sand"
    def self.ground(kind)
      found = kind && ["#{background}_#{kind}", kind].find { |base| pbResolveBitmap("Graphics/Battlebacks/#{base}_base0") }
      %w[base0 base1].map { |part| timed(found || background, part) }
    end

    def self.timed(base, part)
      name = "Graphics/Battlebacks/#{base}_#{time_of_day}_#{part}"
      time_of_day && pbResolveBitmap(name) ? name : "Graphics/Battlebacks/#{base}_#{part}"
    end

    def self.ground_here
      GameData::Environment.try_get(pbGetEnvironment)&.battle_base
    end

    def self.time_of_day
      return 'night' if $game_map.metadata&.battle_environment == :Cave
      return unless Settings::TIME_SHADING

      now = pbGetTimeNow
      return 'night' if PBDayNight.isNight?(now)

      'eve' if PBDayNight.isEvening?(now)
    end

    # Also after a battle or a menu that took the memory. The screen is still dark: time for the list of the regional
    # Pokédex, which the game reads once, in its first battle.
    def createSpritesets(*)
      super
      @portal_xp_prepared = @portal_xp_tile = nil
      pbLoadRegionalDexes
    end

    def update(*)
      super
      here = [$game_map.map_id, $game_player.x, $game_player.y]
      return if @portal_xp_tile == here

      @portal_xp_tile = here
      begin
        ground = BattleImages.ground_here
        if @portal_xp_prepared != $game_map.map_id
          PortalXPImages.prepare(BattleImages.names + BattleImages.ground(ground))
        elsif @portal_xp_ground != ground
          PortalXPImages.prepare_first(BattleImages.ground(ground)) # keeps those still to be read
        end
        @portal_xp_ground = ground
      rescue StandardError => e
        # The battle reads them itself
        $stderr.puts("portal-xp battle images: #{e.class}: #{e.message}")
      end
      @portal_xp_prepared = $game_map.map_id
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Map'

    tp.disable
    tp.self.prepend(BattleImages)
  end.enable
end
