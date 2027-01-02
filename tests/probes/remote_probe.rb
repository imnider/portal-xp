# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP remote probe: an mkxp-z preloadScript for the engine with remote control for tests. Answers lines
# from the PC (scripts/container/remote.rb) in an Essentials v21 game:
#   state              where the player is and what goes on, as KEY=VALUE pairs
#   mark               starts to measure
#   stats              frames since "mark": FPS, percentiles, how many came late, the longest ones
#   warp MAP X Y       takes the player to a place, as a door does
#   free               ends a cutscene that waits
#   calm [off]         no wild Pokémon
#   party SPECIES LEVEL [MOVE...]   adds a Pokémon
#   battle SPECIES LEVEL            starts a wild battle
# Without PortalXPRemote (other builds) it does nothing.
module PortalXPRemoteProbe
  LATE_MS = 20
  @frames = []
  @code = @images = 0.0

  class << self
    def add_code(seconds) = @code += seconds
    def add_image(seconds) = @images += seconds

    def frame(shown)
      now = System.uptime
      @frames << [(now - @last) * 1000, @code * 1000, @images * 1000, shown * 1000, state_name, now] if @last && @marked
      @last = now
      @code = @images = 0.0
      line = PortalXPRemote.message
      return unless line

      PortalXPRemote.reply(answer(line).to_s)
      @last = System.uptime
    end

    def state_name
      return 'title' unless $scene.is_a?(Scene_Map) && $game_temp
      return 'battle' if $game_temp.in_battle
      return 'menu' if $game_temp.in_menu
      return 'message' if $game_temp.message_window_showing

      'map'
    end

    def answer(line)
      what, *args = line.split
      case what
      when 'state' then state
      when 'mark'
        @frames.clear
        @marked = true
        'marked'
      when 'stats' then stats
      when 'warp' then warp(*args.map(&:to_i))
      when 'free'
        pbMapInterpreter.clear
        'free'
      when 'calm'
        $game_system.encounter_disabled = args[0] != 'off'
        'calm'
      when 'party'
        pokemon = Pokemon.new(args[0].to_sym, args[1].to_i)
        args[2..].each_with_index { |move, i| pokemon.moves[i] = Pokemon::Move.new(move.to_sym) }
        $player.party << pokemon
        "party of #{$player.party.size}"
      when 'battle'
        @battle = [args[0].to_sym, args[1].to_i]
        'battle starts'
      else 'unknown'
      end
    rescue StandardError => e
      "error #{e.class}: #{e.message}"
    end

    def state
      pairs = { state: state_name, scene: $scene.class, frame: Graphics.frame_count }
      if $game_map && $game_player
        busy = $game_player.moving? || $game_player.jumping?
        pairs.update(map: $game_map.map_id, x: $game_player.x, y: $game_player.y, dir: $game_player.direction, moving: busy,
                     running: pbMapInterpreterRunning?, party: $player ? $player.party.size : 0)
      end
      pairs.map { |k, v| "#{k}=#{v}" }.join(' ')
    end

    def warp(map, x, y)
      $game_temp.player_new_map_id = map
      $game_temp.player_new_x = x
      $game_temp.player_new_y = y
      $game_temp.player_new_direction = 2
      $game_temp.player_transferring = true
      'warping'
    end

    def stats
      @marked = false
      return 'no frames' if @frames.empty?

      ms = @frames.map(&:first).sort
      late = @frames.select { |f| f[0] > LATE_MS }
      mean = ->(list, i) { list.empty? ? 0 : list.sum { |f| f[i] } / list.size }
      prof = PortalXPProfile.read
      lines = [format('frames %d, %.1f s, %.1f FPS | p50 %.1f, p95 %.1f, p99 %.1f, worst %.1f ms | over %d ms: %d (%.1f %%), their code %.1f, drawing %.1f',
                      ms.size, ms.sum / 1000, ms.size / ms.sum * 1000, ms[ms.size / 2], ms[(ms.size * 0.95).to_i], ms[(ms.size * 0.99).to_i],
                      ms[-1], LATE_MS, late.size, late.size * 100.0 / ms.size, mean.call(late, 1), mean.call(late, 3))]
      lines << format('all frames: code %.1f ms, drawing %.1f | %s', mean.call(@frames, 1), mean.call(@frames, 3),
                      %w[composite limiter blit present gl_draw draws].map { |k| format('%s %.1f', k, prof[k].to_f) }.join(', '))
      lines << format('memory: heap used %d KiB, free %d, linear free %d', prof['heap_used_kb'], prof['heap_free_kb'], prof['linear_free_kb'])
      start = @frames[0][5]
      late.max_by(12) { |f| f[0] }.sort_by { |f| f[5] }.each do |f|
        lines << format('  %6.2f s %-7s %6.1f ms: code %.1f, images %.1f, drawing %.1f', f[5] - start, f[4], *f.first(4))
      end
      @frames.clear
      lines.join("\n")
    end

    def battle
      wanted = @battle
      @battle = nil
      WildBattle.start(*wanted) if wanted
    end
  end

  module GraphicsHook
    def update(*args)
      a = System.uptime
      result = super
      PortalXPRemoteProbe.frame(System.uptime - a)
      result
    end
  end

  module BitmapHook
    def new(*args)
      return super unless args[0].is_a?(String)

      a = System.uptime
      result = super
      PortalXPRemoteProbe.add_image(System.uptime - a)
      result
    end
  end

  module SceneHook
    def update(*args)
      a = System.uptime
      result = super
      PortalXPRemoteProbe.add_code(System.uptime - a)
      PortalXPRemoteProbe.battle
      result
    end
  end

  TRACE = TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Intro'

    TRACE.disable
    Graphics.singleton_class.prepend(GraphicsHook)
    Bitmap.singleton_class.prepend(BitmapHook)
    Scene_Map.prepend(SceneHook)
  end
end

PortalXPRemoteProbe::TRACE.enable if defined?(PortalXPRemote)
