# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP session probe: an mkxp-z preloadScript that records performance while someone plays an
# Essentials v21 game normally. Unlike map_probe.rb it changes nothing in the game.
# sdmc:/portal-xp/test/session-log.txt gets, every FLUSH_S seconds:
# - per state (title, map, message, menu, battle): frames, FPS, 95th percentile and worst frame
# - every frame over SLOW_MS, with the time spent in image loading, map animations (grass, dust) and
#   garbage collection. Animation time includes the images it loads.
# - frames on the map that came late (over LATE_MS): how long the game's code and Graphics.update took in them
# - map animations: time to start each one, in order
# - walking: real time per tile against the time the game intends
# - every save: time, size, or the error the game hides
# - memory: main (heap), and what textures use and leave free
# - every LIVE_S seconds: the bitmaps not disposed, by file or size and by the code that made them, largest
#   first. Going through them takes about 0.1 s.
# The previous sessions stay in the file. The last seconds before the app is closed are lost. Writing takes a moment, so the frame after it is
# not counted.
# For the emulator check, session.txt reports PASS once every kind of data has been recorded.
module PortalXPSession
  LOG = 'sdmc:/portal-xp/test/session-log.txt'
  RESULT = 'sdmc:/portal-xp/test/session.txt'
  SLOW_MS = 60
  LATE_MS = 20
  FLUSH_S = 10 # writing takes 60 to 180 ms, so it waits for a moment without steps
  FLUSH_AT_LAST_S = 60
  LIVE_S = 60
  ORIGIN = ObjectSpace::WeakMap.new

  @frames = Hash.new { |h, k| h[k] = [] }
  @slow = []
  @late = []
  @code = @shown = 0.0
  @steps = Hash.new { |h, k| h[k] = [] }
  @cost = Hash.new(0.0)
  @count = Hash.new(0)
  @totals = Hash.new(0)
  @files = []
  @animations = []

  class << self
    def state
      return 'title' unless $scene.is_a?(Scene_Map) && $game_temp
      return 'battle' if $game_temp.in_battle
      return 'menu' if $game_temp.in_menu || $game_temp.in_storage
      return 'message' if $game_temp.message_window_showing

      'map'
    end

    # Adds the time of a block to a kind of cost in the current frame.
    def measure(kind, file = nil)
      a = System.uptime
      result = yield
      @cost[kind] += System.uptime - a
      @count[kind] += 1
      @totals[kind] += 1
      @files << file if file
      result
    end

    # Starting a map animation: total time, and the part spent loading images.
    def animation(id)
      images = @cost[:image]
      before = @cost[:animation]
      result = measure(:animation) { yield }
      @animations << format('#%s %.1f (images %.1f)', id, (@cost[:animation] - before) * 1000,
                            (@cost[:image] - images) * 1000)
      result
    end

    # Called after every Graphics.update.
    def frame
      now = System.uptime
      gc = GC.stat(:time) # ms since the start
      record((now - @last) * 1000, gc - @gc, now) if @last
      @cost.clear
      @count.clear
      @files.clear
      @code = @shown = 0.0
      waited = now - (@flushed ||= now)
      if waited >= FLUSH_S && (waited >= FLUSH_AT_LAST_S || !$game_player&.moving?)
        flush(now)
        now = @flushed = System.uptime
      end
      @last = now
      @gc = gc
    end

    # Time of the scene's code, and of Graphics.update, in this frame
    def add(code, shown)
      @code += code
      @shown += shown
    end

    def record(ms, gc_ms, now)
      s = state
      @frames[s] << ms
      @late << [ms, @code * 1000, @shown * 1000] if s == 'map' && ms > LATE_MS && ms < SLOW_MS
      return if ms < SLOW_MS || @slow.size >= 100

      @slow << format('  slow %8.2f s %-7s %6.1f ms | images %d, %.1f ms | animations %d, %.1f ms | sounds %d, %.1f ms | gc %d ms%s',
                      now, s, ms, @count[:image], @cost[:image] * 1000, @count[:animation],
                      @cost[:animation] * 1000, @count[:sound], @cost[:sound] * 1000, gc_ms, @files.empty? ? '' : " | #{@files.first(4).join(', ')}")
    end

    # Called when the player enters a tile: consecutive tiles give the real time per tile.
    def step(intended)
      now = System.uptime
      real = @step_at && now - @step_at
      @step_at = now
      return unless real && real < intended * 2

      @steps[intended] << real
      @totals[:step] += 1
    end

    def origin(bitmap, args)
      return if bitmap.mega? || bitmap.width * bitmap.height < 8192

      from = caller_locations(3, 9).reject { |l| l.label =~ /\A(new|initialize|block.*new.*)\z/ }.first(2)
      what = args[0].is_a?(String) ? args[0].sub('Graphics/', '') : "#{bitmap.width}x#{bitmap.height}"
      ORIGIN[bitmap] = "#{what} < #{from.map { |l| "#{File.basename(l.path)[0, 28]}:#{l.lineno} #{l.label}" }.join(' < ')}"
    end

    def live_bitmaps
      groups = Hash.new { |h, k| h[k] = [0, 0] }
      ObjectSpace.each_object(Bitmap) do |b|
        next if b.disposed? || b.mega?

        g = groups[ORIGIN[b] || (b.width * b.height < 8192 ? 'small' : "copied #{b.width}x#{b.height}")]
        g[0] += 1
        g[1] += b.width * b.height / 256
      end
      total = groups.values.sum { |g| g[1] }
      [format('  live bitmaps: %d, %d KiB', groups.values.sum { |g| g[0] }, total)] +
        groups.sort_by { |_, g| -g[1] }.first(14).map { |k, g| format('    %5d KiB in %d: %s', g[1], g[0], k) }
    end

    def flush(now)
      lines = [format('%8.2f s  totals: images %d, animations %d, live objects %d', now, @totals[:image],
                      @totals[:animation], GC.stat(:heap_live_slots))]
      prof = PortalXPProfile.read
      lines << format('  memory: heap used %d of %d KiB, free %d (count off by %d) | linear free %d | textures %d, VRAM %d', *%w[heap_used_kb heap_total_kb heap_free_kb heap_count_error_kb linear_free_kb tex_linear_kb tex_vram_kb].map { |k| prof[k] })
      lines << "  textures: #{PortalXPProfile.texture_sizes[0, 260]}"
      lines << format('  png files so far: %d, read %d ms, decode %d, upload %d, pack %d, memory %d, open %d, close %d, header %d, texture %d, keep %d, files from the cache %d', *%w[images read_ms decode_ms upload_ms pack_ms memory_ms open_ms close_ms begin_ms texture_ms keep_ms].map { |k| prof["png_#{k}"] }, prof['files_cached'])
      lines << format('  midi so far: %d songs, opened in %d ms, last one %d KiB, %.1f ms of core per second', *%w[songs open_ms kb ms_per_s].map { |k| prof["midi_#{k}"] })
      if now - (@live_at ||= now - LIVE_S) >= LIVE_S
        @live_at = now
        lines.concat(live_bitmaps)
      end
      @frames.each do |s, t|
        t = t.sort
        lines << format('  %-7s %5d frames %5.1f fps | p95 %.1f ms, worst %.1f ms', s, t.size,
                        t.size / t.sum * 1000, t[(t.size * 0.95).to_i], t[-1])
      end
      unless @late.empty?
        profile = %w[composite limiter blit present gl_draw].map { |k| format('%s %.1f', k, prof[k].to_f) }.join(', ')
        lines << format('  late map frames: %d, %.1f ms, code %.1f, graphics %.1f, longest code %.1f | all frames: %s', @late.size,
                        *3.times.map { |i| @late.sum { |l| l[i] } / @late.size }, @late.map { |l| l[1] }.max, profile)
      end
      @steps.each do |intended, t|
        lines << format('  walking %d tiles: %.3f s per tile, intended %.3f', t.size, t.sum / t.size, intended)
      end
      lines << "  animations started, ms: #{@animations.first(30).join(', ')}" unless @animations.empty?
      write(lines + @slow)
      pass(lines + @slow) if %i[image animation step].all? { |k| @totals[k].positive? }
      @frames.clear
      @steps.clear
      @late.clear
      @animations.clear
      @slow.clear
    end

    def write(lines)
      File.open(LOG, 'a') { |f| f.puts(lines) }
    end

    def pass(lines)
      return if @passed

      @passed = true
      File.write(RESULT, (['PORTALXP_TEST session PASS'] + lines).join("\n") + "\n")
    end
  end

  module GraphicsHook
    def update(*args)
      a = System.uptime
      result = super
      PortalXPSession.add(0, System.uptime - a)
      PortalXPSession.frame
      result
    end
  end

  module SceneHook
    def update(*args)
      a = System.uptime
      result = super
      PortalXPSession.add(System.uptime - a, 0)
      result
    end
  end

  module BitmapHook
    def new(*args)
      bitmap = args[0].is_a?(String) ? PortalXPSession.measure(:image, File.basename(args[0])) { super } : super
      PortalXPSession.origin(bitmap, args)
      bitmap
    end
  end

  # Starting a sound or a song: opening its file, and decoding all of a sound effect.
  module AudioHook
    %i[bgm_play bgs_play me_play se_play].each do |name|
      define_method(name) { |*args| PortalXPSession.measure(:sound) { super(*args) } }
    end
  end

  module SpritesetHook
    def addUserAnimation(*args)
      PortalXPSession.animation(args[0]) { super }
    end
  end

  module SaveHook
    def save_to_file(path)
      a = System.uptime
      result = super
      PortalXPSession.write(format('  save %s: %d bytes, %.0f ms', path, File.size(path), (System.uptime - a) * 1000))
      result
    rescue StandardError => e
      PortalXPSession.write("  save #{path} FAILED: #{e.class}: #{e.message}")
      raise
    end
  end

  module PlayerHook
    def update(*args)
      from = [@x, @y]
      result = super
      PortalXPSession.step(@move_time) if [@x, @y] != from && !jumping?
      result
    end
  end

  # Scene_Intro is defined after everything hooked here, and after the game's own Graphics aliases.
  TRACE = TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Intro'

    TRACE.disable
    Graphics.singleton_class.prepend(GraphicsHook)
    Bitmap.singleton_class.prepend(BitmapHook)
    Audio.singleton_class.prepend(AudioHook)
    SaveData.singleton_class.prepend(SaveHook)
    Spriteset_Map.prepend(SpritesetHook)
    Game_Player.prepend(PlayerHook)
    Scene_Map.prepend(SceneHook)
  end
end

Dir.mkdir('sdmc:/portal-xp/test') unless Dir.exist?('sdmc:/portal-xp/test')
File.open(PortalXPSession::LOG, 'a') { |f| f.puts('', "==== session started #{Time.now}") }
PortalXPSession::TRACE.enable
