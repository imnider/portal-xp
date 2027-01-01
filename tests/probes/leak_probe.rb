# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP leak probe: an mkxp-z preloadScript that plays Essentials v21.1 by itself, always something
# new (wild Pokémon with the bag and an attack, whole maps), and looks at the bitmaps that stay after
# each round and a garbage collection. To find what keeps texture memory in long sessions.
# FAILs when texture memory on the map grows by more than GROWTH_KB after the first round.
# Result: sdmc:/portal-xp/test/leak.txt
module PortalXPLeak
  RESULT = 'sdmc:/portal-xp/test/leak.txt'
  GROWTH_KB = 6 * 1024
  SPECIES = %i[PIDGEY RATTATA ODDISH].freeze
  MAPS = [[7, 20, 20], [5, 15, 20], [41, 18, 69]].freeze
  ORIGIN = ObjectSpace::WeakMap.new

  @lines = []
  @ticks = 0
  @sizes = []

  class << self
    def catching
      $player.party.size == 1 && @lines.any? { |l| l.start_with?('battle') }
    end

    def press?
      @ticks += 1
      !@done && (@ticks % 12).zero?
    end

    def live
      list = []
      ObjectSpace.each_object(Bitmap) { |b| list << b unless b.disposed? }
      list
    end

    def note(what)
      prof = PortalXPProfile.read
      @lines << format('%s, before collecting: textures %d KiB (%d)', what, prof['tex_linear_kb'] + prof['tex_vram_kb'], prof['tex_count'])
      GC.start(immediate_mark: true, immediate_sweep: true)
      prof = PortalXPProfile.read
      @sizes << prof['tex_linear_kb'] + prof['tex_vram_kb']
      @lines << format('%s: textures %d KiB (%d), linear free %d, heap %d', what, @sizes[-1], prof['tex_count'],
                       prof['linear_free_kb'], prof['heap_used_kb'])
      @lines << "    #{PortalXPProfile.texture_sizes[0, 300]}"
      now = live.group_by { |b| ORIGIN[b] || '?' }.transform_values { |l| [l.size, l.sum { |b| b.mega? ? 0 : b.width * b.height * 4 / 1024 }] }
      @before ||= {}
      grown = now.map { |k, v| [k, v[0] - (@before[k] || [0, 0])[0], v[1] - (@before[k] || [0, 0])[1]] }
      grown.select { |g| g[2] > 60 }.sort_by { |g| -g[2] }.first(8).each { |k, n, kb| @lines << format('    +%d, %d KiB: %s', n, kb, k) }
      @before = now
      File.write(RESULT.sub('leak.txt', 'leak-log.log'), @lines.join("\n") + "\n")
    end

    # Opens and closes the screens of the pause menu.
    def menus
      @menus = true
      bag = PokemonBag_Scene.new
      pbFadeOutIn { PokemonBagScreen.new(bag, $bag).pbStartScreen }
      party = PokemonParty_Scene.new
      pbFadeOutIn { PokemonPartyScreen.new(party, $player.party).pbPokemonScreen }
      summary = PokemonSummary_Scene.new
      pbFadeOutIn { PokemonSummaryScreen.new(summary).pbStartScreen($player.party, 0) }
      $PokemonGlobal.pokedexDex = -1
      dex = PokemonPokedex_Scene.new
      pbFadeOutIn { PokemonPokedexScreen.new(dex).pbStartScreen }
      card = PokemonTrainerCard_Scene.new
      pbFadeOutIn { PokemonTrainerCardScreen.new(card).pbStartScreen }
    ensure
      @menus = false
    end
    def key
      @menus ? Input::BACK : Input::USE
    end

    def finish(verdict = nil)
      return if @done

      @done = true
      growth = @sizes[-1].to_i - @sizes[1].to_i
      verdict ||= 'FAIL no Pokémon was caught' if $player.party.size < 2
      verdict ||= growth > GROWTH_KB ? "FAIL textures grow by #{growth} KiB" : 'PASS'
      File.write(RESULT, (["PORTALXP_TEST leak #{verdict}"] + @lines).join("\n") + "\n")
    end
  end

  module BitmapHook
    def new(*args)
      b = super
      from = caller(1, 14).map { |l| l[/([^:\/]+:\d+):in `(.*)'/] ? "#{$1} #{$2}" : l }
      from = from.reject { |l| l =~ /initialize|new|leak_probe|session_probe/ }.first(3).join(' < ')
      ORIGIN[b] = "#{args.map { |a| a.is_a?(String) ? a : a.class == Integer ? a : a.class }.join(',')} | #{from}"
      b
    end
  end

  module NicknameHook
    def pbConfirmMessage(*)
      false
    end
  end

  module IntroHook
    def main(*)
      Object.prepend(NicknameHook)
      Input.singleton_class.prepend(InputHook)
      Battle::Scene.prepend(SceneHook)
      PokemonBag_Scene.prepend(BagHook)
      Scene_Map.prepend(MapHook)
      Game.start_new
      $map_factory.setup(41)
      $game_player.moveto(18, 69)
      $game_player.refresh
      pbMapInterpreter.clear
      $bag.add(:MASTERBALL, 5)
      $player.has_pokedex = true
      (PortalXPLeak::SPECIES + [:CHARMANDER]).each { |species| $player.pokedex.register(species) }
      $player.pokedex.unlock(-1)
      pokemon = Pokemon.new(:CHARMANDER, 30)
      pokemon.learn_move(:EMBER)
      $player.party.push(pokemon)
    end
  end

  module MapHook
    def update(*)
      super
      @portal_xp_frames = (@portal_xp_frames || 0) + 1
      return if @portal_xp_frames % 20 != 0 || $game_temp.player_transferring

      round = @portal_xp_round = (@portal_xp_round || -1) + 1
      return PortalXPLeak.note('start') if round.zero?
      return PortalXPLeak.finish if round > SPECIES.size * 2

      if round.odd?
        PortalXPLeak.menus
        PortalXPLeak.note("menus #{round}")
        WildBattle.start(SPECIES[round / 2], 3)
        PortalXPLeak.note("battle #{SPECIES[round / 2]}")
      else
        map = MAPS[round / 2 - 1]
        $game_temp.player_new_map_id, $game_temp.player_new_x, $game_temp.player_new_y = map
        $game_temp.player_new_direction = 2
        $game_temp.player_transferring = true
        transfer_player
        pbMapInterpreter.clear
        # the whole map passes over the screen
        (6...$game_map.height).step(10) do |y|
          (8...$game_map.width).step(14) do |x|
            $game_player.moveto(x, y)
            2.times { updateMaps; updateSpritesets; Graphics.update }
          end
        end
        $game_player.moveto(map[1], map[2])
        5.times { updateSpritesets; Graphics.update }
        PortalXPLeak.note("map #{map[0]}")
      end
    rescue StandardError, SDLError, MKXPError => e
      PortalXPLeak.finish("FAIL #{e.class}: #{e.message} #{e.backtrace&.first}")
      raise
    end
  end

  # bag, then attack until the battle ends; in the second battle, catch the Pokémon
  module SceneHook
    def pbItemMenu(*)
      super unless PortalXPLeak.catching
      yield(:MASTERBALL, 4, 1, -1, self) if PortalXPLeak.catching
    end

    def pbFightMenu(*)
      @portal_xp_move = ((@portal_xp_move || -1) + 1) % 2
      yield(@battle.battlers[0].moves.length > 1 ? @portal_xp_move : 0)
    end

    def pbCommandMenu(*)
      @portal_xp_bag ? 0 : ((@portal_xp_bag = true) && 1)
    end
  end

  module BagHook
    def pbChooseItem(*)
      3.times { Graphics.update }
      nil
    end
  end

  module InputHook
    def trigger?(key)
      (key == PortalXPLeak.key && PortalXPLeak.press?) || super
    end
  end

  Bitmap.singleton_class.prepend(BitmapHook)
  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Intro'

    tp.disable
    tp.self.prepend(IntroHook)
  end.enable
end

Dir.mkdir('sdmc:/portal-xp/test') unless Dir.exist?('sdmc:/portal-xp/test')
