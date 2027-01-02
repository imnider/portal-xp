# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP remote probe: an mkxp-z preloadScript for the engine with remote control for tests. Answers lines
# from the PC (scripts/container/remote.rb) in an Essentials v21 game:
#   state              where the player is and what goes on, as KEY=VALUE pairs
#   mark               starts to measure
#   stats              frames since "mark": FPS, percentiles, how many came late, the longest ones
#   time NAME...       measures methods for the list of late frames: Class#method, Module.method or function
#   go X Y | far       walks there by the shortest way, running; "far" is the place farthest away
#   roam               puts the player in the largest open area of the map, if it stands in a small one
#   doors              events that lead to another map: ID:X,Y>MAP
#   events TEXT        events of the map with this in their name: ID:X,Y NAME
#   enter ID           walks to such an event and into it
#   profile [longest]  samples the Ruby code that runs, or keeps only the longest frame;
#   profile stop       tells where the time went
#   gc [stop]          notes each run of the garbage collector; "stop" adds them up and lists the longest
#   fail               an error that nothing handles and that has no backtrace: the app must show it, not crash
#   maps               what the game and the map renderer know of the open maps, to find why one is not drawn
#   still ID N         holds an animation of the map on its frame N, at the player; "still" alone ends it
#   images             the images read since "mark", slowest first
#   preparing          how many images are still to be read on the other core
#   memory             heap, Ruby objects by type
#   internals          Ruby's internal objects that became more since the last time
#   warp MAP X Y       puts the player somewhere, without door or walk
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
    def add_image(seconds, name = nil, bitmap = nil)
      @images += seconds
      @read << [name, seconds * 1000, "#{bitmap&.width}x#{bitmap&.height}"] if @read && name && @read.size < 400
    end

    def frame(shown)
      now = System.uptime
      gc = GC.stat(:time)
      if @last && @marked
        @frames << [(now - @last) * 1000, @code * 1000, @images * 1000, shown * 1000, state_name, now, gc - (@gc || gc), @times]
      end
      @times = {}
      @gc = gc
      @last = now
      watch_walk if @way
      warp_now if @warp && !$game_player.moving? && !$game_player.jumping?
      @code = @images = 0.0
      line = PortalXPRemote.message
      return unless line

      PortalXPRemote.reply(answer(line).to_s)
      raise Unplaced, 'on purpose' if line == 'fail'
      @last = System.uptime
    end

    def state_name
      return 'title' unless $scene.is_a?(Scene_Map) && $game_temp
      return 'battle' if $game_temp.in_battle
      return 'menu' if $game_temp.in_menu
      return 'message' if $game_temp.message_window_showing

      'map'
    end

    # As Ruby's own errors when memory or the stack runs out
    Unplaced = Class.new(StandardError) { def backtrace = nil }

    def answer(line)
      what, *args = line.split
      case what
      when 'state' then state
      when 'mark'
        @frames.clear
        @read = []
        @marked = true
        'marked'
      when 'stats' then stats
      when 'fail' then 'failing'
      when 'maps' then maps
      when 'still' then still(*args.map(&:to_i))
      when 'images' then @read.sort_by { |_, ms, _| -ms }.first(25).map { |n, ms, size| format('%7.1f ms %s %s', ms, size, n) }.join("\n")
      when 'preparing' then PortalXPImages.left.to_s
      when 'memory' then memory
      when 'profile' then args[0] == 'stop' ? profile : PortalXPRemote.profile_start(args[0] == 'longest')
      when 'gc' then args[0] == 'stop' ? gc_runs : PortalXPRemote.gc_log(true)
      when 'internals'
        now = PortalXPRemote.internals
        more = now.map { |k, n| [k, n - (@internals || now)[k].to_i] }.select { |_, n| n > 5 }.sort_by { |_, n| -n }
        @internals = now
        "#{now.values.sum} in all; #{more.first(25).map { |k, n| "#{k} +#{n}" }.join(', ')}"
      when 'time' then args.map { |name| time(name) }.join(' ')
      when 'go' then args[0] == 'far' ? go(nil) : go(args.map(&:to_i))
      when 'roam' then roam
      when 'doors' then doors.map { |e, map| "#{e.id}:#{e.x},#{e.y}>#{map}" }.join(' ')
      when 'events'
        $game_map.events.values.select { |e| e.name.downcase.include?(args[0].to_s.downcase) }
                 .map { |e| "#{e.id}:#{e.x},#{e.y} #{e.name}" }.join("\n")
      when 'enter'
        event = $game_map.events[args[0].to_i]
        go([event.x, event.y], into: true)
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
      when 'almost' # one point below the next level
        first = $player.first_able_pokemon
        first.exp = first.growth_rate.minimum_exp_for_level(first.level + 1) - 1
        "#{first.name} #{first.level}"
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
        pairs.update(map: $game_map.map_id, x: $game_player.x, y: $game_player.y, dir: $game_player.direction, moving: busy, walking: !@way.nil?,
                     running: pbMapInterpreterRunning?, party: $player ? $player.party.size : 0)
      end
      pairs.map { |k, v| "#{k}=#{v}" }.join(' ')
    end

    # Direction for each tile on the way, which Input.dir4 then gives: real steps, with everything they cause.
    attr_reader :way

    STEPS = { 2 => [0, 1], 4 => [-1, 0], 6 => [1, 0], 8 => [0, -1] }.freeze

    # Tiles that start a cutscene, a fight or a door
    def closed_tiles
      $game_map.events.values.select { |e| e.list && e.trigger.between?(1, 2) }.to_h { |e| [[e.x, e.y], true] }
    end

    def roam
      closed = closed_tiles
      seen = {}
      areas = (2...$game_map.height).step(4).flat_map { |y| (2...$game_map.width).step(4).map { |x| [x, y] } }.filter_map do |start|
        next if seen[start] || closed[start] || STEPS.keys.none? { |d| $game_player.passable?(*start, d) }

        seen[start] = true
        queue = [start]
        queue.each do |tile|
          STEPS.each do |dir, (dx, dy)|
            to = [tile[0] + dx, tile[1] + dy]
            next if seen[to] || closed[to] || !$game_player.passable?(*tile, dir)

            seen[to] = true
            queue << to
          end
        end
        queue
      end
      area = areas.max_by(&:size)
      return 'here' if area.include?([$game_player.x, $game_player.y])

      $game_player.moveto(*area[0])
      "#{area[0].join(',')}, #{area.size} tiles"
    end

    def go(goal, into: false)
      start = [$game_player.x, $game_player.y]
      closed = closed_tiles
      came = { start => nil }
      queue = [start]
      last = start
      until queue.empty?
        last = tile = queue.shift
        break if tile == goal

        STEPS.each do |dir, (dx, dy)|
          to = [tile[0] + dx, tile[1] + dy]
          next if came.key?(to)
          next unless (into && to == goal) || (!closed[to] && $game_player.passable?(*tile, dir))

          came[to] = [tile, dir]
          queue << to
        end
      end
      return 'no way' if goal && last != goal

      way = {}
      way[last] = came[last][1] if into && came[last] # goes on pushing until the door opens
      tile = last
      while came[tile]
        from, dir = came[tile]
        way[from] = dir
        tile = from
      end
      @way_map = $game_map.map_id
      @way_at = nil
      @way = way
      "#{way.size} steps to #{last.join(',')}"
    end

    def way_dir = @way && @way[[$game_player.x, $game_player.y]]

    # The walk ends at its goal, on another map, or when nothing moves for a while.
    def watch_walk
      at = [$game_player.x, $game_player.y]
      if at != @way_at || pbMapInterpreterRunning?
        @way_at = at
        @way_since = @last
      end
      @way = nil if $game_map.map_id != @way_map || !@way[at] || @last - @way_since > 3
    end

    def doors
      $game_map.events.values.filter_map do |e|
        jump = e.list&.find { |c| c.code == 201 }
        [e, jump.parameters[1]] if jump && e.trigger == 1 && jump.parameters[0] == 0
      end
    end

    # Time of a method in each frame, with what it calls
    # The clock as it is before anything is timed: a timed System.uptime would call itself without end
    CLOCK = System.method(:uptime)

    def time(name)
      owner, method = name.split(/[#.]/)
      method, owner = owner, nil unless method
      target = owner ? Object.const_get(owner) : Object
      target = target.singleton_class if name.include?('.')
      return name if (@timed ||= []).include?(name) # a second timer would only take time

      return "#{name}:unknown" unless target.method_defined?(method) || target.private_method_defined?(method)

      @timed << name
      target.prepend(Module.new do
        define_method(method) do |*args, **keys, &block|
          a = CLOCK.call
          begin
            super(*args, **keys, &block)
          ensure
            key = args[0].is_a?(Symbol) ? "#{name}:#{args[0]}" : name
            PortalXPRemoteProbe.times[key] = (PortalXPRemoteProbe.times[key] || 0) + CLOCK.call - a
          end
        end
      end)
      name
    end

    def times = @times ||= {}

    # After the step that is being made: Essentials would finish it from the old place, for many seconds and with
    # the view outside the map, all black.
    def warp(*place)
      @way = nil
      @warp = place
      'warping'
    end

    def warp_now
      map, x, y = @warp
      @warp = nil
      $game_temp.player_new_map_id = map
      $game_temp.player_new_x = x
      $game_temp.player_new_y = y
      $game_temp.player_new_direction = 2
      $game_temp.player_transferring = true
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
      sums = Hash.new(0.0)
      @frames.each { |f| f[7].each { |k, t| sums[k] += t } }
      unless sums.empty?
        lines << "each frame, ms: #{sums.sort_by { |_, t| -t }.first(24).map { |k, t| format('%s %.2f', k, t * 1000 / @frames.size) }.join(' | ')}"
      end
      start = @frames[0][5]
      late.max_by(12) { |f| f[0] }.sort_by { |f| f[5] }.each do |f|
        top = f[7].select { |_, t| t > 0.002 }.sort_by { |_, t| -t }.first(8)
        lines << format('  %6.2f s %-7s %6.1f ms: code %.1f, images %.1f, drawing %.1f, gc %d %s', f[5] - start, f[4], *f.first(4), f[6],
                        top.map { |k, t| format('| %s %.1f', k, t * 1000) }.join(' '))
      end
      @frames.clear
      lines.join("\n")
    end

    def profile
      total, lines, with = PortalXPRemote.profile_stop
      share = ->(n) { format('%7.1f ms %5.1f %%', n / 1000.0, n * 100.0 / total) }
      own = Hash.new(0)
      lines.each { |k, n| own[k[/\A(.*) \(/, 1]] += n }
      top = ->(hash, count) { hash.sort_by { |_, n| -n }.first(count).map { |k, n| "#{share[n]} #{k}" } }
      "#{total / 1000} ms\nmethods, themselves:\n#{top[own, 40].join("\n")}\n" \
        "methods with what they call:\n#{top[with, 50].join("\n")}\nlines:\n#{top[lines, 40].join("\n")}"
    end

    def gc_runs
      runs = PortalXPRemote.gc_log(false)
      kinds = runs.group_by { |_, _, what| what.empty? ? 'a step' : what }
      lines = kinds.map do |what, list|
        us = list.map { |r| r[1] }.sort
        format('%-20s %5d times, %7.1f ms in all, median %.1f, longest %.1f', what, us.size, us.sum / 1000.0, us[us.size / 2] / 1000.0, us[-1] / 1000.0)
      end
      longest = runs.sort_by { |r| -r[1] }.first(12).map { |at, us, what| format('%7.2f s %6.1f ms %s', at, us / 1000.0, what) }
      stat = GC.stat
      numbers = %i[minor_gc_count major_gc_count heap_live_slots old_objects remembered_wb_unprotected_objects
                   malloc_increase_bytes_limit oldmalloc_increase_bytes_limit].map { |k| "#{k} #{stat[k]}" }
      [*lines, 'longest:', *longest, numbers.join(', '), GC.latest_gc_info.to_s].join("\n")
    end

    def maps
      pl = $game_player
      out = ["current #{$game_map.map_id} (#{$game_map.object_id}), player #{pl.x},#{pl.y} real #{pl.real_x},#{pl.real_y} " \
             "moving #{pl.moving?} forced #{pl.move_route_forcing} transfer #{$game_temp.player_transferring} fade #{$game_temp.transition_processing}"]
      $map_factory.maps.each do |m|
        d = m.data
        filled = (0...d.ysize).sum { |y| (0...d.xsize).count { |x| d[x, y, 0] > 0 } }
        out << "map #{m.map_id} (#{m.object_id}) display #{m.display_x},#{m.display_y} #{d.xsize}x#{d.ysize} filled #{filled} #{m.tileset_name}"
      end
      tiles = ObjectSpace.each_object(PortalXP::EssentialsTilemap).to_a
      tiles.each do |t|
        native = t.instance_variable_get(:@native)
        sources = t.instance_variable_get(:@sources).map { |k, v| "#{k[1]}:#{v[0]}x#{v[1]}#{'!' if v[2]&.disposed?}" }
        out << "renderer disposed #{t.disposed?}/#{native.disposed?} tone #{t.tone unless native.disposed?} #{sources.join(' ')}"
      end
      sets = $scene.instance_variable_get(:@spritesets)
      out << "spritesets #{sets&.map { |id, set| "#{id}:#{set.map.object_id}" }&.join(' ')}"
      out.join("\n")
    end

    def still(id = nil, frame = 0)
      @still&.dispose unless @still&.disposed?
      @still = nil
      return 'ended' unless id

      @still = $scene.spriteset.addUserAnimation(id, $game_player.x, $game_player.y, true, 1)
      animation = @still.instance_variable_get(:@animations)[0]
      long = 1_000_000.0
      animation.instance_variable_set(:@_animation_time_per_frame, long)
      animation.instance_variable_set(:@_animation_timer_start, System.uptime - (long * (frame + 0.5)))
      "frame #{frame} of #{$data_animations[id].frame_max}"
    end

    def memory
      prof = PortalXPProfile.read
      GC.start
      after = PortalXPProfile.read
      objects = ObjectSpace.count_objects
      format('heap used %d KiB (after GC %d), free %d, linear free %d, textures %d + %d | pages %d, live %d | ',
             prof['heap_used_kb'], after['heap_used_kb'], after['heap_free_kb'], after['linear_free_kb'], after['tex_linear_kb'],
             after['tex_vram_kb'], GC.stat(:heap_allocated_pages), GC.stat(:heap_live_slots)) +
        objects.reject { |k, _| k == :TOTAL }.sort_by { |_, n| -n }.first(9).map { |k, n| "#{k} #{n}" }.join(', ')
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

  module InputHook
    def dir4 = PortalXPRemoteProbe.way_dir || super
    # Running is the button or its absence, by the option of the game
    def press?(button) = button == Input::BACK && PortalXPRemoteProbe.way ? $PokemonSystem.runstyle != 1 : super
  end

  module BitmapHook
    def new(*args)
      return super unless args[0].is_a?(String)

      a = System.uptime
      result = super
      PortalXPRemoteProbe.add_image(System.uptime - a, args[0], result)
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
    Input.singleton_class.prepend(InputHook)
    Graphics.singleton_class.prepend(GraphicsHook)
    Bitmap.singleton_class.prepend(BitmapHook)
    Scene_Map.prepend(SceneHook)
  end
end

PortalXPRemoteProbe::TRACE.enable if defined?(PortalXPRemote)
