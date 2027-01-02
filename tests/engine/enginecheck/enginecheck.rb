# SPDX-License-Identifier: GPL-3.0-or-later
# Engine check for the 3DS runtime (mkxp-z-3ds, run as customScript; no rendering checks yet):
# RGSS classes, Zlib, fonts, Input, Graphics frame counting, platform. Writes the self-reporting
# result to sdmc:/portal-xp/test/mkxp.txt (details in mkxp-results.txt).
results = []
Dir.mkdir('sdmc:/portal-xp/test') unless Dir.exist?('sdmc:/portal-xp/test')
log_path = 'sdmc:/portal-xp/test/mkxp-results.txt'
# Every line is appended at once (file closed after each), so a crash or freeze keeps what ran.
log_line = lambda do |text|
  File.open(log_path, 'a') { |f| f.puts(text) }
  $stderr.puts(text)
end
File.write(log_path, "PORTALXP_TEST mkxp RUNNING\n")
check = lambda do |name, ok, info = nil|
  results << format('check %s %s%s', name, ok ? 'ok' : 'FAILED', info ? " (#{info})" : '')
  log_line.call(results.last)
end
begin
  zl = begin; require 'zlib'; 'loaded'; rescue Exception => e; "#{e.class}: #{e.message}"; end
  check.call('zlib', defined?(Zlib) && Zlib::Inflate.inflate(Zlib::Deflate.deflate('abc')) == 'abc', "#{zl}; features=#{$LOADED_FEATURES.grep(/zlib/).inspect}")
  # encoding table linked (enc/encinit.a before libruby-static.a): constants and a transcoder
  enc_ok = begin
    Encoding.const_defined?(:UTF_8) && Encoding.name_list.size > 50 &&
      "caf\u00e9".encode('ISO-8859-1').bytesize == 4
  rescue Exception => e
    "#{e.class}: #{e.message}"
  end
  check.call('encodings', enc_ok == true, "#{Encoding.name_list.size} names; #{enc_ok}")
  # Ruby's compiler with devkitARM's one-byte enums (fork Ruby patch 0006): `next` in a `while`
  # loop compiles to putnil, ADJUST(redo label), jump. Without the patch, an ADJUST whose label
  # pointer has the low byte 60 (= BIN(jump)) was taken for a jump and crashed the peephole
  # optimizer. 120 loops put their redo labels on many arena addresses, and the 60 compiles shift
  # the arena; a broken build crashes here with high likelihood.
  src = +"def rb3ds_compile_check(a)\n  out = []\n"
  120.times do |k|
    src << "  i = 0\n  while i < a.size\n    i += 1\n    next if a[i - 1] == #{k % 7}\n    out << #{k}\n  end\n"
  end
  src << "  out\nend\n"
  pads = []
  60.times do |n|
    pads << ('p' * (n * 13 % 97 + 1))
    RubyVM::InstructionSequence.compile(src)
  end
  eval(src)
  cres = rb3ds_compile_check([0, 1, 2])
  # values 0..2 each skip the loops with k % 7 == value: 120 * 3 - 52 = 308 entries
  check.call('compile_next_loops', cres.size == 308 && cres.first(4) == [0, 0, 1, 1], "#{cres.size} values")
  # `super` from one place for many classes, with and without keywords (fork Ruby patch 0008): each call left
  # an object in the method tables
  callers = Array.new(3) do |n|
    base = Class.new { define_method(:go) { |v, k: 0| v + k + n } }
    Class.new(base).tap { |c| [0, 1].each { |k| c.prepend(Module.new { define_method(:go) { |v, **keys| super(v + k, **keys) } }) } }.new
  end
  internal = -> { GC.start; ObjectSpace.count_objects[:T_IMEMO] }
  sum = ->(times) { times.times.sum { callers.sum { |c| c.go(1) + c.go(1, k: 2) } } }
  sum.call(50)
  before = internal.call
  total = sum.call(2000)
  grown = internal.call - before
  check.call('super_leaves_nothing', total == 2000 * 24 && grown < 500, "sum #{total}, #{grown} objects more")
  # methods that call themselves without end raise an error, and do not run over the stack of the thread
  plain = Class.new { def again(n) = again(n + 1) + 1 }
  wrapped = Class.new { def again(*) = 1 }
  wrapped.prepend(Module.new do
    define_method(:again) do |*args, **keys, &block|
      a = again(*args)
      super(*args, **keys, &block) + a
    end
  end)
  sorted = Class.new { def again(n) = [2, 1].sort_by { again(n + 1) } }
  ends = [plain, wrapped, sorted].map do |kind|
    kind.new.again(0)
    'no error'
  rescue SystemStackError
    'error'
  end
  check.call('endless_recursion', ends.all?('error'), ends.join(', '))
  # textures of bitmaps read with get_pixel are released on dispose (fork bitmap.cpp hook):
  # 24 x 640x480 (2 MB of linear memory each on the 3DS) would exhaust the 32 MB linear heap
  red = Color.new(255, 0, 0)
  24.times do
    lb = Bitmap.new(640, 480)
    lb.fill_rect(0, 0, 640, 480, red)
    lb.get_pixel(1, 1)
    lb.dispose
  end
  lb = Bitmap.new(640, 480)
  lb.fill_rect(0, 0, 640, 480, red)
  lc = lb.get_pixel(320, 240)
  lb.dispose
  check.call('get_pixel_no_texture_leak', lc.red.round == 255 && lc.alpha.round == 255,
             "#{lc.red.round},#{lc.green.round},#{lc.blue.round},#{lc.alpha.round}")
  t = Table.new(4, 3, 2); t[3, 2, 1] = 77
  check.call('table', t[3, 2, 1] == 77 && t.xsize == 4)
  c = Color.new(10, 20, 30, 40); tone = Tone.new(-10, 0, 10, 50); r = Rect.new(1, 2, 3, 4)
  check.call('color_tone_rect', c.red == 10 && tone.gray == 50 && r.width == 3)
  check.call('marshal_table', Marshal.load(Marshal.dump(t))[3, 2, 1] == 77)
  b = Bitmap.new(64, 32)
  check.call('bitmap', b.width == 64 && b.height == 32 && b.rect.width == 64)
  b.font.size = 22
  sz = b.text_size('portal-xp')
  check.call('text_size', sz.width > 40 && sz.height > 10, "#{sz.width}x#{sz.height}")
  vp = Viewport.new(0, 0, 320, 240); vp.z = 5
  sp = Sprite.new(vp); sp.bitmap = b; sp.x = 10; sp.zoom_x = 2.0; sp.opacity = 128
  check.call('sprite', sp.x == 10 && sp.zoom_x == 2.0 && sp.opacity == 128 && sp.viewport == vp)
  w = Window.new; w.x = 4; w.width = 100; w.height = 64; w.contents = Bitmap.new(68, 32)
  check.call('window', w.width == 100 && w.contents.width == 68)
  # textures are at most 1024 px (PICA200): mkxp-z's RGSS Tilemap takes tilesets up to about
  # 1300 px tall (atlas lanes) and refuses taller ones; the converter splits those (PLAN 3.2)
  tm = Tilemap.new(vp); tm.tileset = Bitmap.new(256, 1024); tm.map_data = Table.new(20, 15, 3)
  check.call('tilemap_tileset_1024', tm.tileset.height == 1024)
  tall = begin
    tm.tileset = Bitmap.new(256, 4096)
    'accepted'
  rescue MKXPError, StandardError => e # MKXPError is not a StandardError
    e.message
  end
  check.call('tilemap_tall_tileset_refused', tall.include?('tileset atlas'), tall)
  tm.dispose
  # movies are left out on the 3DS: play_movie logs and returns, even for a missing file
  movie = begin
    Graphics.play_movie('missing.ogv')
    nil
  rescue StandardError => e
    e.message
  end
  check.call('play_movie', movie.nil?, movie || 'returned')
  check.call('controller_name', Input::Controller.name == 'Nintendo 3DS', Input::Controller.name.inspect)
  dd = System.data_directory
  check.call('data_directory', dd == 'sdmc:/portal-xp/saves/game' && File.directory?(dd), dd)
  # games save with System.data_directory + "/Game.rxdata"
  save = "#{dd}/Game.rxdata"
  File.open(save, 'wb') { |f| Marshal.dump({ gold: 42 }, f) }
  check.call('save_and_load', File.open(save, 'rb') { |f| Marshal.load(f) } == { gold: 42 }, save)
  # Bitmap.new finds files without extension and without case, also ones written after the engine
  # listed the directory, and raises for missing ones
  Dir.mkdir('Pics') unless Dir.exist?('Pics')
  pic = Bitmap.new(8, 4)
  pic.to_file('Pics/First one.png')
  first = Bitmap.new('Pics/first ONE')
  Bitmap.new(16, 4).to_file('Pics/Second.v2.png')
  second = Bitmap.new('Pics/second.V2')
  exact = Bitmap.new('Pics/Second.v2.png')
  missing = begin
    Bitmap.new('Pics/First')
    'found'
  rescue SystemCallError, StandardError => e
    e.class.name
  end
  check.call('find_files', [first.width, second.width, exact.width] == [8, 16, 16] && missing != 'found',
             "#{first.width} #{second.width} #{exact.width} #{missing}")
  # questions for graphics and audio are answered from memory, also with folders to take out
  ['Graphics', 'Graphics/Up'].each { |dir| Dir.mkdir(dir) unless Dir.exist?(dir) }
  Bitmap.new(8, 4).to_file('Graphics/Up/one.png')
  asked = ['Graphics/Up/one.png', 'Graphics/Up/../../Graphics/Up/one.png', 'Graphics/Up/./one.png', 'Graphics/Up/../one.png',
           'Graphics/Up/../Up/two.png'].map { |name| FileTest.exist?(name) }
  check.call('exist_with_folders', asked == [true, true, true, false, false], asked.inspect)
  raw = Array.new(2) { load_data('Graphics/Up/one.png', true) } # the second from memory
  check.call('load_data_raw', raw == [File.binread('Graphics/Up/one.png')] * 2, raw.map(&:bytesize).inspect)
  # images over 1024 px stay in main memory and bitmaps of the same file share it: a change to one
  # must not show in the others, nor in a bitmap loaded later
  tall = Bitmap.new(32, 2048)
  tall.fill_rect(0, 0, 32, 2048, red)
  tall.to_file('Pics/tall.png')
  tall.dispose
  one, two = Array.new(2) { Bitmap.new('Pics/tall') }
  one.fill_rect(0, 0, 32, 2048, Color.new(0, 0, 255))
  two.set_pixel(1, 1, Color.new(0, 255, 0))
  three = Bitmap.new('Pics/tall')
  colors = [one, two, three].map { |bmp| c = bmp.get_pixel(1, 1); [c.red, c.green, c.blue].map(&:round) }
  [one, two].each(&:dispose)
  after = three.get_pixel(5, 2000).red.round
  three.dispose
  check.call('shared_large_images', colors == [[0, 0, 255], [0, 255, 0], [255, 0, 0]] && after == 255,
             "#{colors.inspect} #{after}")
  # tall images are packed by rows of 32 pixels: with few and with many colors, and with a last row that
  # is not complete, every pixel must come back, also through blt and raw_data
  tall = Bitmap.new(64, 1100)
  color_at = ->(x, y) { y < 64 ? [x * 4, y * 4, (x * y) % 256, 255 - (x + y)] : [x / 8 * 30, y % 7 * 30, 90, y.odd? ? 255 : 128] }
  raw = (0...1100).flat_map { |y| (0...64).flat_map { |x| color_at.call(x, y) } }.pack('C*')
  tall.raw_data = raw
  tall.to_file('Pics/packed.png')
  tall.dispose
  packed = Bitmap.new('Pics/packed')
  same_raw = packed.raw_data == raw
  spots = [[0, 0], [63, 63], [5, 40], [63, 64], [10, 1099], [33, 777]]
  same_pixels = spots.all? { |x, y| c = packed.get_pixel(x, y); [c.red, c.green, c.blue, c.alpha].map(&:round) == color_at.call(x, y) }
  part = Bitmap.new(40, 60)
  part.blt(0, 0, packed, Rect.new(10, 1041, 40, 59))
  c = part.get_pixel(23, 58)
  same_blt = [c.red, c.green, c.blue, c.alpha].map(&:round) == color_at.call(33, 1099)
  copy = packed.clone
  packed.dispose
  c = copy.get_pixel(5, 40)
  same_clone = [c.red, c.green].map(&:round) == color_at.call(5, 40)[0, 2]
  [copy, part].each(&:dispose)
  check.call('packed_images', same_raw && same_pixels && same_blt && same_clone,
             "raw #{same_raw}, pixels #{same_pixels}, blt #{same_blt}, clone #{same_clone}")
  # images read on another core before they are needed: the right pixels, no file read by the game, a missing one is
  # passed over, and an image written in between is not taken from before
  noise = Bitmap.new(200, 300)
  noise_raw = (0...300).flat_map { |y| (0...200).flat_map { |x| [x, y % 256, (x * y) % 256, 255] } }.pack('C*')
  noise.raw_data = noise_raw
  flat = Bitmap.new(300, 200)
  flat.fill_rect(0, 0, 300, 200, Color.new(10, 200, 30))
  noise.to_file('Pics/early1.png')
  flat.to_file('Pics/early2.png')
  PortalXPImages.prepare(%w[Pics/early1 Pics/not_there Pics/early2])
  frames = 0
  frames += 1 while PortalXPImages.left.positive? && frames < 600 && Graphics.update.nil?
  read_before = PortalXPProfile.read['png_images']
  early = %w[Pics/early1 Pics/early2].map { |n| Bitmap.new(n) }
  by_game = PortalXPProfile.read['png_images'] - read_before
  early_same = early[0].raw_data == noise_raw && early[1].get_pixel(299, 199).green.round == 200
  flat.fill_rect(0, 0, 300, 200, Color.new(250, 0, 0))
  flat.to_file('Pics/early2.png')
  written = Bitmap.new('Pics/early2')
  new_red = written.get_pixel(5, 5).red.round
  [noise, flat, written, *early].each(&:dispose)
  check.call('prepared_images', frames < 600 && by_game.zero? && early_same && new_red == 250,
             "#{frames} frames, #{by_game} read by the game, same #{early_same}, red #{new_red}")
  # more textures than linear memory holds (60 of 1 MB in 40): the ones not in use are put away, and every
  # one must come back with its pixels, for reading and for drawing
  many = Array.new(60) do |i|
    bmp = Bitmap.new(512, 512)
    bmp.fill_rect(0, 0, 512, 512, Color.new(i * 4, 0, 200))
    bmp.fill_rect(i, i, 3, 3, Color.new(0, 250, i))
    Graphics.update
    bmp
  end
  near_all = ->(got, want) { got.zip(want).all? { |x, y| (x - y).abs < 4 } }
  wrong = []
  many.each_with_index do |bmp, i|
    # through a small copy: get_pixel keeps a copy of the whole bitmap in the heap
    part = Bitmap.new(8, 8)
    part.blt(0, 0, bmp, Rect.new(i + 1, i + 1, 1, 1))
    part.blt(4, 4, bmp, Rect.new(500, 500, 4, 4))
    dot, rest = part.get_pixel(0, 0), part.get_pixel(5, 5)
    part.dispose
    got = [dot.green, dot.blue, rest.red, rest.blue].map(&:round)
    wrong << "read #{i} #{got}" unless near_all.call(got, [250, i, i * 4, 200])
  end
  spr = Sprite.new
  spr.z = 9999
  [0, 31, 59, 1].each do |i|
    spr.bitmap = many[i]
    Graphics.update
    shot = Graphics.snap_to_bitmap
    shown = shot.get_pixel(200, 200)
    shot.dispose
    got = [shown.red, shown.blue].map(&:round)
    wrong << "drawn #{i} #{got}" unless near_all.call(got, [i * 4, 200])
  end
  sizes = PortalXPProfile.texture_sizes
  check.call('textures_put_away', wrong.empty? && sizes[/(\d+) so far/, 1].to_i > 0, "#{wrong.first(6).join(', ')} (#{wrong.size} wrong), #{sizes[0, 60]}")
  [spr, *many].each(&:dispose)
  # fragmented heap: an attack animation needs 2 MB as RGBA, and after a while of play the heap has that
  # much only in pieces. Blocks of 64 KB fill it, then 48 that do not touch go (3 MB). Every row has 960
  # colors, which packing does not make smaller, so the image must go straight to its texture.
  sheet = Bitmap.new(960, 1000)
  sheet.raw_data = Array.new(960) { |x| [x % 256, x / 256 * 60, 77, 255].pack('C4') }.join * 1000
  sheet.to_file('Pics/sheet.png')
  sheet.dispose
  sheet = Bitmap.new(960, 1152)
  sheet.raw_data = Array.new(36) { |k| Array.new(960) { |x| [x % 256, x / 256 * 60, k * 7, 255].pack('C4') }.join * 32 }.join
  sheet.to_file('Pics/tallsheet.png')
  sheet.dispose
  blocks = []
  begin
    # until the heap is full: from then on blocks come from linear memory
    linear = PortalXPProfile.read['linear_free_kb']
    blocks << ("\1" * (64 << 10)) while blocks.size < 2000 && PortalXPProfile.read['linear_free_kb'] >= linear
  rescue NoMemoryError
    nil # full
  end
  full = PortalXPProfile.read
  blocks.each_with_index { |s, i| s.clear if i.odd? && i < 96 }
  room = PortalXPProfile.read['heap_free_kb']
  loaded = begin
    bmp = Bitmap.new('Pics/sheet')
    good = [[910, 510], [5, 999], [300, 0]].all? do |x, y|
      c = bmp.get_pixel(x, y)
      [c.red, c.green, c.blue].map(&:round) == [x % 256, x / 256 * 60, 77]
    end
    bmp.dispose
    good
  rescue StandardError, NoMemoryError => e
    e.message
  end
  # the same with a sheet taller than a texture, shown by 60 sprites as an attack animation does. The
  # cells must be right and cost their own size, not a texture of 4 MB for each sprite.
  tex = -> { PortalXPProfile.read['tex_linear_kb'] }
  before = tex.call
  cells = Array.new(60) { |i| Sprite.new.tap { |s| s.z = 9000 + i } }
  tall_sheet = begin
    bmp = Bitmap.new('Pics/tallsheet')
    bad = []
    [0, 7, 29].each do |cell| # the last one crosses row 1024
      cx = cell % 5 * 192
      cy = cell / 5 * 192
      cells.each_with_index do |s, i|
        s.bitmap ||= bmp
        s.src_rect.set(cx, cy, 192, 192)
        s.x = i % 3 * 200
        s.y = i % 2 * 200
      end
      Graphics.update
      snap = Graphics.snap_to_bitmap
      [[0, 0], [100, 100], [191, 191]].each do |x, y|
        c = snap.get_pixel(200 + x, 200 + y)
        want = [(cx + x) % 256, (cx + x) / 256 * 60, (cy + y) / 32 * 7]
        got = [c.red, c.green, c.blue].map(&:round)
        bad << "#{cell}:#{x},#{y} #{got} not #{want}" unless got.zip(want).all? { |a, b| (a - b).abs <= 1 }
      end
      snap.dispose
    end
    grown = tex.call - before
    cells.each(&:dispose)
    bmp.dispose
    bad.empty? && grown < 8192 ? true : "#{bad.first(3).join('; ')} (#{bad.size} bad), #{grown} KiB of textures"
  rescue StandardError, NoMemoryError => e
    "#{e.class} #{e.message}"
  end
  cells.each { |s| s.dispose unless s.disposed? }
  # no room anywhere: parts of the image are missing, but the game goes on
  begin
    blocks.map!.with_index { |s, i| s.empty? && i > 32 ? "\1" * (64 << 10) : s } # 1 MB is left for Ruby
  rescue NoMemoryError
    nil
  end
  filler = []
  filler << Bitmap.new(512, 512) while PortalXPProfile.read['linear_free_kb'] > 1500 && filler.size < 60
  no_room = begin
    bmp = Bitmap.new('Pics/tallsheet')
    ok_size = bmp.height == 1152
    bmp.dispose
    ok_size
  rescue StandardError, NoMemoryError => e
    "#{e.class} #{e.message}"
  end
  filler.each(&:dispose)
  blocks.each(&:clear)
  again = Bitmap.new('Pics/tallsheet') # with memory again: whole, also when parts were missing before
  whole_again = (0...36).all? { |k| again.get_pixel(5, k * 32).blue.round == k * 7 && again.get_pixel(5, k * 32).alpha.round == 255 }
  again.dispose
  check.call('no_gaps_kept', whole_again)
  # a full heap is not the end: Ruby goes on in linear memory, also when a block grows, and gives it back
  linear = PortalXPProfile.read['linear_free_kb']
  more = Array.new(200) { |i| (i % 250).chr * (50 << 10) }
  more.each { |s| s << 'end' * 9000 }
  in_linear = linear - PortalXPProfile.read['linear_free_kb']
  intact = more.each_with_index.all? { |s, i| s.getbyte(51_000) == i % 250 && s.end_with?('endend') && s.size == (50 << 10) + 27_000 }
  more.each(&:clear)
  back = linear - PortalXPProfile.read['linear_free_kb']
  check.call('heap_continues_in_linear', intact && back < 1024, "intact #{intact}, #{in_linear} KiB taken, #{back} not returned")
  check.call('tall_sheet_on_60_sprites', tall_sheet == true, tall_sheet.to_s)
  check.call('no_room_for_an_image', no_room == true, no_room.to_s)
  # a part larger than a texture, and colors changed by hue_change in small and tall images
  bmp = Bitmap.new('Pics/tallsheet')
  whole = Sprite.new
  whole.z = 9999
  whole.bitmap = bmp
  whole.y = -900
  Graphics.update
  snap = Graphics.snap_to_bitmap
  c = snap.get_pixel(100, 200)
  shown = [c.red, c.green, c.blue].map(&:round)
  check.call('part_larger_than_a_texture', shown.zip([100, 0, 1100 / 32 * 7]).all? { |a, b| (a - b).abs <= 1 }, shown.inspect)
  [snap, whole].each(&:dispose)
  rgb = ->(b, x, y) { c = b.get_pixel(x, y); [c.red, c.green, c.blue, c.alpha].map(&:round) }
  flat = Bitmap.new(40, 70)
  flat.fill_rect(0, 0, 40, 70, Color.new(200, 50, 50))
  flat.fill_rect(0, 60, 40, 10, Color.new(90, 90, 90, 128))
  flat.hue_change(120)
  source = rgb.call(bmp, 200, 5)
  bmp.hue_change(120)
  turned = rgb.call(bmp, 200, 5)
  hues = [rgb.call(flat, 5, 5), rgb.call(flat, 5, 65), source, turned]
  check.call('hue_change', hues == [[50, 200, 50, 255], [90, 90, 90, 128], [200, 0, 0, 255], [0, 200, 0, 255]], hues.inspect)
  [flat, bmp].each(&:dispose)
  # over 512x512 a texture cannot be drawn into: every change, copy and way to show such a bitmap
  big = Bitmap.new(900, 800)
  big.fill_rect(0, 0, 900, 800, Color.new(200, 50, 50))
  stamp = Bitmap.new(20, 20)
  stamp.fill_rect(0, 0, 20, 20, Color.new(0, 0, 250))
  big.blt(600, 700, stamp, stamp.rect)
  big.stretch_blt(Rect.new(700, 700, 40, 40), stamp, stamp.rect)
  big.to_file('Pics/big.png')
  file = Bitmap.new('Pics/big')
  turned = file.dup
  turned.hue_change(120)
  copy = turned.dup
  copy.fill_rect(0, 0, 50, 50, Color.new(1, 2, 3))
  big.hue_change(120)
  at = ->(b) { [[5, 5], [300, 300], [610, 710], [720, 720]].map { |x, y| rgb.call(b, x, y)[0, 3] } }
  drawn = [[200, 50, 50], [200, 50, 50], [0, 0, 250], [0, 0, 250]]
  green = [[50, 200, 50], [50, 200, 50], [250, 0, 0], [250, 0, 0]]
  got = [file, big, turned, copy].map(&at)
  check.call('large_bitmap_changed', got == [drawn, green, green, [[1, 2, 3]] + green[1, 3]], got.inspect)
  show = lambda do |x, y|
    Graphics.update
    snap = Graphics.snap_to_bitmap
    c = rgb.call(snap, x, y)[0, 3]
    snap.dispose
    c
  end
  near = ->(a, b) { a.zip(b).all? { |i, j| (i - j).abs <= 1 } }
  cell = Sprite.new
  cell.z = 9999
  cell.bitmap = turned
  cell.src_rect.set(600, 700, 20, 20)
  seen = [show.call(10, 10)]
  cell.src_rect.set(0, 0, 900, 800)
  seen << show.call(300, 300)
  cell.dispose
  plane = Plane.new
  plane.z = 9999
  plane.bitmap = turned
  plane.ox = 595
  plane.oy = 695
  seen << show.call(10, 10) << show.call(200, 200)
  turned.fill_rect(0, 0, 900, 800, Color.new(9, 99, 199))
  seen << show.call(200, 200)
  plane.dispose
  wanted = [[250, 0, 0], [50, 200, 50], [250, 0, 0], [50, 200, 50], [9, 99, 199]]
  check.call('large_bitmap_shown', seen.zip(wanted).all? { |a, b| near.call(a, b) }, seen.inspect)
  blurred = Bitmap.new(1000, 1000)
  blurred.fill_rect(0, 0, 1000, 1000, Color.new(0, 200, 0))
  blurred.blur
  check.call('large_bitmap_blur', near.call(rgb.call(blurred, 500, 500)[0, 3], [0, 200, 0]), rgb.call(blurred, 500, 500).inspect)
  [big, stamp, file, turned, copy, blurred].each(&:dispose)
  object = { a: [1.5, 'text', nil], 'b' => Array.new(5000) { |i| i.to_s } }
  File.open('sdmc:/portal-xp/test/object.bin', 'wb') { |f| check.call('dump_returns_file', Marshal.dump(object, f).equal?(f)) ; Marshal.dump(7, f) }
  back = File.open('sdmc:/portal-xp/test/object.bin', 'rb') { |f| [Marshal.load(f), Marshal.load(f)] }
  too_deep = begin
    Marshal.dump([[[1]]], 2)
  rescue ArgumentError
    :refused
  end
  check.call('dump_to_file', back == [object, 7] && Marshal.load(Marshal.dump(object)) == object && too_deep == :refused)
  check.call('image_with_fragmented_heap', loaded == true, "#{blocks.size} blocks, full at #{full['heap_used_kb']} + #{full['heap_free_kb']} of #{full['heap_total_kb']} KiB, #{room} free in pieces: #{loaded}")
  # fragmented texture memory: with every second small bitmap gone there is room for a large one only
  # after moving the others, which must keep their pixels
  free = -> { PortalXPProfile.read['linear_free_kb'] }
  small = []
  small << Bitmap.new(128, 128).tap { |bmp| bmp.fill_rect(0, 0, 128, 128, Color.new(small.size % 200 + 20, 0, 0)) } while free.call > 1024 && small.size < 1000
  small.each_with_index { |bmp, i| bmp.dispose if i.odd? }
  Graphics.update
  large = Array.new(4) { Bitmap.new(1024, 500) }
  large.each { |bmp| bmp.fill_rect(0, 0, 1024, 500, red) }
  filled = large.all? { |bmp| bmp.get_pixel(1000, 450).red.round == 255 }
  kept = small.each_with_index.all? { |bmp, i| i.odd? || (bmp.get_pixel(64, 64).red - (i % 200 + 20)).abs < 2 }
  check.call('fragmented_memory', filled && kept, "#{small.size} bitmaps, filled #{filled}, kept #{kept}")
  (small + large).each { |bmp| bmp.dispose unless bmp.disposed? }
  f0 = Graphics.frame_count
  t0 = Time.now
  30.times { Graphics.update; Input.update }
  dt = Time.now - t0
  check.call('graphics_update', Graphics.frame_count - f0 == 30, format('30 frames in %.2f s, rate %d', dt, Graphics.frame_rate))
  check.call('input', !Input.press?(Input::C) && Input.dir4 == 0)
  check.call('rgss1', defined?(RPG::Sprite) && RUBY_VERSION == '3.1.3' && System.platform == 'Nintendo 3DS', "#{RUBY_VERSION} #{System::VERSION rescue '?'}")
  [sp, w, vp, b].each(&:dispose)
  check.call('dispose', b.disposed? && sp.disposed?)
rescue Exception => e
  check.call('exception', false, "#{e.class}: #{e.message} @ #{e.backtrace&.first}")
end
ok = results.none? { |l| l.include?('FAILED') }
line = "PORTALXP_TEST mkxp #{ok ? 'PASS' : 'FAIL'} checks=#{results.size}\n"
log_line.call(line.chomp)
File.write('sdmc:/portal-xp/test/mkxp.txt', line)
