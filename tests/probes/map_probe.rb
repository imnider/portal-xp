# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP map probe: an mkxp-z preloadScript (runs before the game's own scripts) for
# performance measurements. It measures a Pokémon Essentials v21 game walking around its maps in the real
# runtime, without changing the game's files:
# - Essentials' intro scene (Scene_Intro, what pbCallTitle returns) is replaced when the game's
#   scripts define it (TracePoint on class definitions, as in title_probe.rb): a new game starts
#   (Game.start_new) and the player is moved to each map in MAPS, then Essentials' own Scene_Map
#   runs as usual. Not via Object.prepend: on the 3DS that crashed Ruby's compiler while the
#   game's scripts loaded.
# - Input is scripted: the player walks a 4-tile square (down, right, up, left) with Essentials'
#   debug walk ($DEBUG plus CTRL held: through walls, no trainer sight, no wild encounters), so
#   no battle or message interrupts the walk. All events, sprites and the tilemap keep updating.
# - Per map: SETTLE frames, then FRAMES measured frames. Measured are the interval between
#   frames (Scene_Map#update to Scene_Map#update, includes Graphics.update) and the time spent in
#   Scene_Map#update (Ruby: game logic and Essentials' sprite and tilemap updates).
# Results: sdmc:/portal-xp/test/realmap.txt (first line PORTALXP_TEST realmap PASS|FAIL ...), step
# log realmap-log.txt (appended line by line, survives a crash), a snapshot per map
# (realmap-<id>.png: game content, keep it out of the repo).
module PortalXPMapProbe
  LOG = 'sdmc:/portal-xp/test/realmap-log.txt'
  RESULT = 'sdmc:/portal-xp/test/realmap.txt'
  # Route 5 (96 events) and Route 3 (30 events) of the Essentials v21.1 demo
  MAPS = [41, 31].freeze unless const_defined?(:MAPS) # visible_probe has its own
  SETTLE = 60
  FRAMES = 600 unless const_defined?(:FRAMES)
  ROOM = 60 # tiles the player can reach from where the probe leaves them
  STEP = 16 # frames per direction of the square walk
  DIRS = [2, 6, 8, 4].freeze # down, right, up, left (Input.dir4 values)

  @t0 = System.uptime
  @frame = 0
  @measuring = false

  class << self
    attr_reader :frame

    # Appends one line with the time since start to the log (and stderr).
    def log(text)
      line = format('%7.2f s  %s', System.uptime - @t0, text)
      File.open(LOG, 'a') { |f| f.puts(line) }
      $stderr.puts("realmap: #{line}")
    end

    # Direction of the scripted walk for the current frame.
    def dir
      DIRS[(@frame / STEP) % 4]
    end

    # avg/p50/p95/max in ms of a list of seconds.
    def stats(times)
      t = times.sort
      format('avg %.2f ms, p50 %.2f, p95 %.2f, max %.2f', t.sum / t.size * 1000,
             t[t.size / 2] * 1000, t[(t.size * 0.95).to_i] * 1000, t[-1] * 1000)
    end

    # Puts the player in the middle of map_id.
    def go_to(map_id)
      $map_factory.setup(map_id)
      $game_player.moveto(*(defined?(PortalXPVisible) ? PortalXPVisible.crowd : [$game_map.width / 2, $game_map.height / 2]))
      $game_player.refresh
      pbMapInterpreter.clear
      log("map #{map_id}: #{$game_map.width}x#{$game_map.height}, #{$game_map.events.size} events")
    end

    # Called from Scene_Map#update (prepended): counts frames, measures, moves to the next map.
    def around_update(scene)
      now = System.uptime
      @frame += 1
      @plan ||= MAPS.dup
      @map_start ||= @frame
      n = @frame - @map_start
      if n == SETTLE
        @intervals = []
        @updates = []
        @gc0 = GC.count
        @parts = Hash.new(0.0)
        PortalXPProfile.read if defined?(PortalXPProfile) # reset the runtime's frame profile
      elsif n > SETTLE && n <= SETTLE + FRAMES
        @intervals << now - @last
      end
      @last = now
      a = System.uptime
      result = yield
      @updates << System.uptime - a if n > SETTLE && n <= SETTLE + FRAMES
      @measuring = (n >= SETTLE && n < SETTLE + FRAMES) # parts: the next FRAMES updates
      finish_map(scene) if n == SETTLE + FRAMES
      result
    end

    # Adds the time of a timed block to a part (only while measuring).
    def part(name)
      return yield unless @measuring

      a = System.uptime
      result = yield
      @parts[name] += System.uptime - a
      result
    end

    def finish_map(scene)
      map_id = $game_map.map_id
      fps = @intervals.size / @intervals.sum
      n = @intervals.size.to_f
      split = @parts.map { |k, v| format('%s %.2f', k, v / n * 1000) }.join(', ')
      if defined?(PortalXPProfile)
        prof = PortalXPProfile.read
        split += ' | present path ms/frame: ' +
                 %w[composite gl_draw gl_xform gl_upload draws limiter blit present].map { |k| format('%s %.2f', k, prof[k]) }.join(', ')
      end
      @lines ||= []
      @lines << format('map%d events=%d frames=%d fps=%.1f frame: %s | update: %s | gc_runs=%d',
                       map_id, $game_map.events.size, @intervals.size, fps, stats(@intervals),
                       stats(@updates), GC.count - @gc0)
      log(@lines.last)
      log("  map#{map_id} ms/frame: #{split}")
      @lines << "  map#{map_id} ms/frame: #{split}"
      snapshot(map_id)
      @plan.shift
      if @plan.empty?
        report
      else
        scene.disposeSpritesets
        go_to(@plan.first)
        scene.createSpritesets
        @map_start = @frame
      end
    end

    def snapshot(map_id)
      snap = Graphics.snap_to_bitmap
      path = "sdmc:/portal-xp/test/realmap-#{map_id}.png"
      snap.to_file(path)
      log("snapshot #{snap.width}x#{snap.height} -> #{path}")
      snap.dispose
    rescue StandardError => e
      log("snapshot: #{e.class}: #{e.message}")
    end

    def report
      worst = @lines.grep(/fps=/).map { |l| l[/fps=([\d.]+)/, 1].to_f }.min
      head = format('PORTALXP_TEST realmap PASS maps=%d min_fps=%.1f frame_rate=%d',
                    @lines.grep(/fps=/).size, worst, Graphics.frame_rate)
      leave_trees # before the result file: the emulator check ends when that appears
      log(head)
      File.write(RESULT, ([head] + @lines).join("\n") + "\n")
      @done = true
    end

    # The scripted walk goes through walls. Puts the player on the nearest free tile with at
    # least ROOM tiles in reach and turns developer mode off, so that someone can walk on from there.
    def leave_trees
      $DEBUG = false
      px = $game_player.x
      py = $game_player.y
      tiles = (0...$game_map.width).to_a.product((0...$game_map.height).to_a)
      spot = tiles.sort_by { |x, y| (x - px).abs + (y - py).abs }.find do |x, y|
        $game_map.events.values.none? { |e| e.x == x && e.y == y } && room?(x, y)
      end
      return note('no open tile found') unless spot

      $game_player.moveto(*spot)
      note("player at #{spot.inspect}, at least #{ROOM} tiles in reach")
    rescue StandardError => e
      note("leave_trees: #{e.class}: #{e.message}")
    end

    # Adds a line to the log and to the result file.
    def note(text)
      log(text)
      @lines << "  #{text}"
    end

    # True if at least ROOM tiles can be reached on foot from x, y.
    def room?(x, y)
      seen = { [x, y] => true }
      queue = [[x, y]]
      until queue.empty? || seen.size >= ROOM
        cx, cy = queue.shift
        { 2 => [0, 1], 4 => [-1, 0], 6 => [1, 0], 8 => [0, -1] }.each do |d, (dx, dy)|
          to = [cx + dx, cy + dy]
          next if seen[to] || !$game_map.valid?(*to)
          next unless $game_map.playerPassable?(cx, cy, d) && $game_map.playerPassable?(*to, 10 - d)

          seen[to] = true
          queue << to
        end
      end
      seen.size >= ROOM
    end

    def done? = @done

    # For the session probe's check: the walk never steps on grass, so show its animation eight times.
    def rustle(scene)
      @rustle = (@rustle || 0) + 1
      return if @rustle > 160 || @rustle % 20 != 0

      Game.save if @rustle == 20 # its time or error is in the session log
      scene.spriteset.addUserAnimation(Settings::GRASS_ANIMATION_ID, $game_player.x, $game_player.y, true, 1)
    end
  end

  # Replaces Essentials' intro (splashes and title): a new game on the first map of MAPS.
  module IntroHook
    def main(*_args)
      PortalXPMapProbe.log('Scene_Intro#main: new game instead of the title')
      Scene_Map.prepend(SceneHook)
      # the native map renderer's per-frame work, if the map patch is loaded
      PortalXP::EssentialsTilemap.prepend(TilemapHook) if defined?(PortalXP::EssentialsTilemap)
      Input.singleton_class.prepend(InputHook)
      Game.start_new # sets $scene to a new Scene_Map
      $DEBUG = true # Essentials' debug walk with CTRL (see InputHook)
      PortalXPMapProbe.go_to(MAPS.first)
    end
  end

  TRACE = TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Intro'

    tp.self.prepend(IntroHook)
    PortalXPMapProbe.log('Scene_Intro hooked')
    TRACE.disable
  end

  module TilemapHook
    def update(*args)
      PortalXPMapProbe.part('tilemap(in updateSpritesets)') { super }
    end
  end

  module SceneHook
    def updateMaps(*args)
      PortalXPMapProbe.part('updateMaps') { super }
    end

    def updateSpritesets(*args)
      PortalXPMapProbe.part('updateSpritesets') { super }
    end

    def update(*args)
      if PortalXPMapProbe.done?
        PortalXPMapProbe.rustle(self) if defined?(PortalXPSession)
        return super
      end

      PortalXPMapProbe.around_update(self) { super }
    end
  end

  # Scripted input: the square walk with CTRL held. Other keys stay as they are.
  module InputHook
    def dir4
      PortalXPMapProbe.done? ? super : PortalXPMapProbe.dir
    end

    def press?(key)
      return true if key == Input::CTRL && !PortalXPMapProbe.done?

      super
    end
  end
end

Dir.mkdir('sdmc:/portal-xp/test') unless Dir.exist?('sdmc:/portal-xp/test')
File.write(PortalXPMapProbe::LOG, "realmap probe loaded\n")
PortalXPMapProbe::TRACE.enable
