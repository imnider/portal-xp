# SPDX-License-Identifier: GPL-3.0-or-later
# Render check for the 3DS runtime (mkxp-z-3ds, run as customScript): Bitmap operations on the GPU
# read back with get_pixel (texture layout, render targets, ReadPixels), then a screen scene for the
# screenshot: four colored quadrants (red top left, green top right, blue bottom left, white bottom
# right) over a gray background. Result in sdmc:/portal-xp/test/render.txt (details render-results.txt).
results = []
Dir.mkdir('sdmc:/portal-xp/test') unless Dir.exist?('sdmc:/portal-xp/test')
log_path = 'sdmc:/portal-xp/test/render-results.txt'
# Every line is appended at once (file closed after each), so a crash or freeze keeps what ran.
log_line = lambda do |text|
  File.open(log_path, 'a') { |f| f.puts(text) }
  $stderr.puts(text)
end
File.write(log_path, "PORTALXP_TEST render RUNNING\n")
check = lambda do |name, ok, info = nil|
  results << format('check %s %s%s', name, ok ? 'ok' : 'FAILED', info ? " (#{info})" : '')
  log_line.call(results.last)
end
px = ->(c) { [c.red.round, c.green.round, c.blue.round, c.alpha.round] }
RED = Color.new(255, 0, 0); GREEN = Color.new(0, 255, 0); BLUE = Color.new(0, 0, 255)
WHITE = Color.new(255, 255, 255)
begin
  b = Bitmap.new(64, 32)
  b.fill_rect(0, 0, 32, 16, RED)
  b.fill_rect(32, 16, 32, 16, BLUE)
  check.call('fill_top_left', px.call(b.get_pixel(5, 5)) == [255, 0, 0, 255], px.call(b.get_pixel(5, 5)).inspect)
  check.call('fill_bottom_right', px.call(b.get_pixel(40, 20)) == [0, 0, 255, 255], px.call(b.get_pixel(40, 20)).inspect)
  check.call('untouched_transparent', px.call(b.get_pixel(40, 5)) == [0, 0, 0, 0], px.call(b.get_pixel(40, 5)).inspect)
  b.clear_rect(0, 0, 8, 8)
  check.call('clear_rect', px.call(b.get_pixel(2, 2)) == [0, 0, 0, 0] && px.call(b.get_pixel(10, 10)) == [255, 0, 0, 255],
             "#{px.call(b.get_pixel(2, 2)).inspect} #{px.call(b.get_pixel(10, 10)).inspect}")
  d = Bitmap.new(64, 32)
  d.fill_rect(d.rect, WHITE)
  d.blt(0, 0, b, b.rect)
  check.call('blt', px.call(d.get_pixel(12, 5)) == [255, 0, 0, 255] && px.call(d.get_pixel(40, 5)) == [255, 255, 255, 255],
             "#{px.call(d.get_pixel(12, 5)).inspect} #{px.call(d.get_pixel(40, 5)).inspect}")
  t = Bitmap.new(96, 32)
  t.font.size = 20
  t.draw_text(0, 0, 96, 32, 'Abc')
  inked = 0
  (0...32).each { |y| (0...96).each { |x| inked += 1 if t.get_pixel(x, y).alpha > 0 } }
  check.call('draw_text', inked > 50, "#{inked} pixels")

  # The engine keeps drawn texts: the second time must look the same, and another color must not
  texts = [[255, 0, 0], [255, 0, 0], [0, 255, 0]].map do |rgb|
    b = Bitmap.new(96, 32)
    b.font.color = Color.new(*rgb)
    b.draw_text(0, 0, 96, 32, 'Again')
    b.raw_data
  end
  check.call('draw_text_again', texts[0] == texts[1] && texts[0] != texts[2], 'kept texts')

  log_line.call('stage blt')
  # Bitmap#blt compositing (bitmapBlit.frag) with opacity: onto transparent and opaque pixels
  near = ->(a, b) { a.zip(b).all? { |x, y| (x - y).abs <= 3 } }
  src = Bitmap.new(16, 16)
  src.fill_rect(src.rect, RED)
  tdst = Bitmap.new(16, 16)
  tdst.blt(0, 0, src, src.rect, 128)
  check.call('blt_transparent_dst', near.call(px.call(tdst.get_pixel(8, 8)), [255, 0, 0, 128]), px.call(tdst.get_pixel(8, 8)).inspect)
  odst = Bitmap.new(16, 16)
  odst.fill_rect(odst.rect, WHITE)
  odst.blt(0, 0, src, src.rect, 128)
  check.call('blt_opaque_dst', near.call(px.call(odst.get_pixel(8, 8)), [255, 127, 127, 255]), px.call(odst.get_pixel(8, 8)).inspect)
  # A destination that is partly transparent, as the panels of a menu: the exact result is the weighted mean of both
  # colors. The GPU cannot divide, so some of it is approximated, but empty pixels of the source must change nothing.
  panel_bad = []
  [0, 64, 128, 200, 255].product([0, 64, 128, 255]).each do |da, sa|
    panel = Bitmap.new(16, 16)
    panel.fill_rect(0, 0, 16, 16, Color.new(40, 100, 200, da))
    image = Bitmap.new(16, 16)
    image.fill_rect(0, 0, 16, 16, Color.new(255, 180, 20, sa))
    times = sa.zero? ? 8 : 1 # a text is drawn four times, and again when it changes
    times.times { panel.blt(0, 0, image, Rect.new(0, 0, 16, 16)) }
    alpha = sa + (da * (255 - sa) / 255.0)
    next if alpha.zero?

    want = [[255, 40], [180, 100], [20, 200]].map { |c, d| ((sa * c) + (da * (255 - sa) / 255.0 * d)) / alpha } << alpha
    got = px.call(panel.get_pixel(8, 8))
    allowed = sa.zero? ? 0 : sa == 255 || [0, 255].include?(da) ? 2 : da >= 128 ? 7 : 20
    panel_bad << "#{da}+#{sa}: #{got} not #{want.map(&:round)}" if got.zip(want).any? { |g, w| (g - w.round).abs > allowed }
    [panel, image].each(&:dispose)
  end
  check.call('blt_half_transparent_dst', panel_bad.empty?, panel_bad.join('; '))

  log_line.call('stage vram')
  # VRAM pressure: 12 window-sized bitmaps drawn into on the GPU (2 MB each padded, VRAM 6 MB);
  # the first ones must keep their content when they are moved out of VRAM
  big = Array.new(12) do |i|
    bm = Bitmap.new(640, 480)
    bm.fill_rect(0, 0, 64, 64, i.even? ? RED : BLUE)
    bm.draw_text(0, 100, 200, 40, "Bitmap #{i}")
    bm
  end
  big.each { |bm| bm.blt(100, 0, src, src.rect) } # draw into all of them again (evictions)
  firsts = [0, 1, 11].map { |i| px.call(big[i].get_pixel(10, 10)) + px.call(big[i].get_pixel(108, 8)) }
  check.call('vram_pressure', firsts == [[255, 0, 0, 255] * 2, [0, 0, 255, 255, 255, 0, 0, 255], [0, 0, 255, 255, 255, 0, 0, 255]],
             firsts.inspect)
  big.each(&:dispose)

  log_line.call('stage many draws')
  # Many GPU draws without a frame end (GPU command buffer): 1500 one-pixel blts with opacity
  # (always drawn on the GPU, two draws each), then a fill of the render target
  many = Bitmap.new(100, 15)
  gsrc = Bitmap.new(1, 1)
  gsrc.fill_rect(gsrc.rect, GREEN)
  1500.times { |i| many.blt(i % 100, i / 100, gsrc, gsrc.rect, 254) }
  many.fill_rect(99, 14, 1, 1, BLUE)
  check.call('many_draws', near.call(px.call(many.get_pixel(50, 10)), [0, 255, 0, 254]) && px.call(many.get_pixel(99, 14)) == [0, 0, 255, 255],
             "#{px.call(many.get_pixel(50, 10)).inspect} #{px.call(many.get_pixel(99, 14)).inspect}")
  # A fill with an empty rectangle draws nothing (an empty scissor box must not disable clipping)
  many.fill_rect(0, 0, 0, 15, RED)
  check.call('empty_fill', px.call(many.get_pixel(5, 5))[0] < 10, px.call(many.get_pixel(5, 5)).inspect)
  # 20 bitmaps become render targets in one frame (GPU queue entries per frame are limited)
  targets = Array.new(20) do
    bm = Bitmap.new(32, 32)
    bm.blt(0, 0, gsrc, gsrc.rect, 128)
    bm
  end
  check.call('many_targets', targets.all? { |bm| bm.get_pixel(0, 0).green > 100 }, targets.map { |bm| bm.get_pixel(0, 0).green.round }.uniq.inspect)
  targets.each(&:dispose)

  log_line.call('stage window')
  # Window contents at the window's position (simpleColor.vert translation)
  win = Window.new
  win.x = 320; win.y = 240; win.width = 160; win.height = 120
  win.contents = Bitmap.new(128, 88)
  win.contents.fill_rect(win.contents.rect, GREEN)
  Graphics.update
  snap = Graphics.snap_to_bitmap
  sx = snap.width / 640.0
  inside = px.call(snap.get_pixel((400 * sx).to_i, (300 * sx).to_i))
  outside = px.call(snap.get_pixel((100 * sx).to_i, (100 * sx).to_i))
  check.call('window_position', inside[0..2] == [0, 255, 0] && outside[0..2] != [0, 255, 0],
             "#{snap.width}x#{snap.height} inside #{inside.inspect} outside #{outside.inspect}")
  win.dispose

  log_line.call('stage effects')
  # Effects on the screen (TEV presets), read back with snap_to_bitmap: 100x100 sprites/planes in
  # a grid, sampled in their centers
  solid = lambda do |color|
    bm = Bitmap.new(100, 100)
    bm.fill_rect(bm.rect, color)
    bm
  end
  objs = []
  place = lambda do |obj, col, row|
    obj.x = 10 + col * 120 if obj.respond_to?(:x=)
    obj.y = 10 + row * 120 if obj.respond_to?(:y=)
    objs << obj
    obj
  end
  sp = ->(color, col, row) { s1 = Sprite.new; s1.bitmap = solid.call(color); place.call(s1, col, row) }
  sp.call(RED, 0, 0).tone = Tone.new(-255, 100, 0)                 # tone: (0, 100, 0)
  sp.call(GREEN, 1, 0).tone = Tone.new(0, 0, 0, 255)               # gray: luma of green 150
  sp.call(RED, 2, 0).color = Color.new(0, 0, 255, 128)             # color: (127, 0, 128)
  bush = sp.call(WHITE, 3, 0)                                      # bush: lower 30 rows at 128
  bush.bush_depth = 30
  sp.call(GREEN, 4, 0).tone = Tone.new(-100, 0, 0, 255)            # gray + negative tone: (50, 150, 150)
  inv = sp.call(RED, 0, 1)                                         # invert (mkxp-z): (0, 255, 255)
  inv.invert = true
  tc = sp.call(Color.new(51, 51, 51), 1, 1)                        # tone + color, GLSL clamps once:
  tc.tone = Tone.new(-255, -255, -255)                             # mix(0.2 - 1, 1, 0.5) -> 26
  tc.color = Color.new(255, 255, 255, 128)
  it = sp.call(RED, 2, 1)                                          # invert after tone: (0, 155, 255)
  it.tone = Tone.new(0, 100, 0)
  it.invert = true
  vp = Viewport.new(130, 250, 100, 100)                            # viewport tone: (0, 0, 255)
  vp.tone = Tone.new(-255, -255, 0)
  vs = Sprite.new(vp); vs.bitmap = solid.call(WHITE); objs << vs << vp
  vg = Viewport.new(250, 250, 100, 100)                            # viewport gray: 150
  vg.tone = Tone.new(0, 0, 0, 255)
  vgs = Sprite.new(vg); vgs.bitmap = solid.call(GREEN); objs << vgs << vg
  pv = Viewport.new(370, 250, 100, 100)                            # plane tone: (255, 0, 255)
  pl = Plane.new(pv); pl.bitmap = solid.call(BLUE); pl.tone = Tone.new(255, 0, 0); objs << pl << pv
  Graphics.update
  fx = Graphics.snap_to_bitmap
  at = ->(x, y) { px.call(fx.get_pixel(x, y))[0..2] }
  check.call('sprite_tone', near.call(at.call(60, 60), [0, 100, 0]), at.call(60, 60).inspect)
  check.call('sprite_gray', near.call(at.call(180, 60), [150, 150, 150]), at.call(180, 60).inspect)
  check.call('sprite_color', near.call(at.call(300, 60), [127, 0, 128]), at.call(300, 60).inspect)
  check.call('sprite_bush', near.call(at.call(420, 30), [255, 255, 255]) && near.call(at.call(420, 100), [128, 128, 128]),
             "#{at.call(420, 30).inspect} #{at.call(420, 100).inspect}")
  check.call('sprite_gray_tone', near.call(at.call(540, 60), [50, 150, 150]), at.call(540, 60).inspect)
  check.call('sprite_invert', near.call(at.call(60, 180), [0, 255, 255]), at.call(60, 180).inspect)
  check.call('sprite_tone_color', near.call(at.call(180, 180), [26, 26, 26]), at.call(180, 180).inspect)
  check.call('sprite_invert_tone', near.call(at.call(300, 180), [0, 155, 255]), at.call(300, 180).inspect)
  check.call('viewport_tone', near.call(at.call(180, 300), [0, 0, 255]), at.call(180, 300).inspect)
  check.call('viewport_gray', near.call(at.call(300, 300), [150, 150, 150]), at.call(300, 300).inspect)
  check.call('plane_tone', near.call(at.call(420, 300), [255, 0, 255]), at.call(420, 300).inspect)
  fx.dispose
  objs.each(&:dispose)

  log_line.call('stage transitions')
  # Transitions: fade from black to a blue screen, plain and with a transition map
  # (trans-map.png from make-transmap.rb, a vertical gradient); the new scene must be on screen
  # afterwards
  [nil, 'trans-map.png'].each_with_index do |file, i|
    Graphics.freeze
    blue = Sprite.new; blue.bitmap = solid.call(BLUE); blue.zoom_x = 6.4; blue.zoom_y = 4.8
    file ? Graphics.transition(20, file, 40) : Graphics.transition(20)
    shot2 = Graphics.snap_to_bitmap
    check.call("transition_#{i}", near.call(px.call(shot2.get_pixel(320, 240))[0..2], [0, 0, 255]), px.call(shot2.get_pixel(320, 240)).inspect)
    shot2.dispose
    blue.dispose
    Graphics.update
  end

  log_line.call('stage hidden colour')
  # A black disc whose transparent pixels are white, as in many images, drawn smoothed on black: no light edge.
  # Then a white one on white, with black hidden: no dark edge. Then from a file, which comes in parts of 32 rows:
  # a box that starts and ends where a part does.
  edges = [[0, 255, false], [255, 0, false], [255, 0, true]].map do |visible, hidden, from_file|
    back = Sprite.new
    back.bitmap = Bitmap.new(640, 480)
    back.bitmap.fill_rect(back.bitmap.rect, Color.new(visible, visible, visible))
    disc = Sprite.new
    disc.bitmap = Bitmap.new(64, 64)
    disc.bitmap.raw_data = Array.new(64 * 64) do |i|
      seen = ((i % 64) - 32)**2 + ((i / 64) - 32)**2 < 600
      [*[seen ? visible : hidden] * 3, seen ? 255 : 0].pack('C4')
    end.join
    if from_file
      box = Bitmap.new(64, 96)
      box.raw_data = Array.new(64 * 96) do |i|
        seen = (16...48).cover?(i % 64) && (32...64).cover?(i / 64)
        [*[seen ? visible : hidden] * 3, seen ? 255 : 0].pack('C4')
      end.join
      Dir.mkdir('Pics') unless Dir.exist?('Pics')
      box.to_file('Pics/box.png')
      [box, disc.bitmap].each(&:dispose)
      disc.bitmap = Bitmap.new('Pics/box')
    end
    disc.x = 101; disc.y = 101; disc.z = 5; disc.zoom_x = disc.zoom_y = 1.3
    Graphics.update
    picture = Graphics.snap_to_bitmap
    worst = (100..190).step(2).flat_map { |y| (100..190).step(2).map { |x| (picture.get_pixel(x, y).red - visible).abs } }.max
    [picture, disc.bitmap, disc, back.bitmap, back].each(&:dispose)
    worst.round
  end
  check.call('hidden_colour_stays_hidden', edges.max <= 8, "off by #{edges.inspect}")

  # An image goes to its texture in one way from plain pixels, and in another from the packed copy of its file:
  # both must look the same, also at the edges, which are drawn smoothed. Sizes with and without whole blocks of 8x8,
  # rows of few colors, of one, and of too many for a palette.
  Dir.mkdir('Pics') unless Dir.exist?('Pics')
  # Not with to_file: the engine has changed the colours of hidden pixels by then
  png = lambda do |w, h, pixels|
    rows = Array.new(h) { |y| "\0".b + pixels.byteslice(y * w * 4, w * 4) }.join
    chunk = ->(type, body) { [body.bytesize].pack('N') + type + body + [Zlib.crc32(type + body)].pack('N') }
    "\x89PNG\r\n\x1A\n".b + chunk.call('IHDR', [w, h, 8, 6, 0, 0, 0].pack('NNC5')) +
      chunk.call('IDAT', Zlib::Deflate.deflate(rows)) + chunk.call('IEND', '')
  end
  random = Random.new(5)
  different = [[96, 104, 6], [77, 70, 6], [128, 96, 4000], [61, 33, 4000]].map do |w, h, colors|
    made = Bitmap.new(w, h)
    pixels = Array.new(w * h) do |i|
      x = i % w; y = i / w
      seen = y < 32 ? (x / 5 + y / 3).odd? : y < 64 ? (x - 30)**2 + (y - 52)**2 < 150 : random.rand(3) > 0
      c = random.rand(colors)
      [c * 37 & 255, c * 91 >> 2 & 255, c * 13 >> 4 & 255, seen ? [255, 255, 120][x % 3] : 0].pack('C4')
    end.join
    made.raw_data = pixels
    File.binwrite("Pics/packed#{w}.png", png.call(w, h, pixels))
    Bitmap.new("Pics/packed#{w}").dispose # from now on packed in memory
    looks = [made, Bitmap.new("Pics/packed#{w}")].map do |bitmap|
      sprite = Sprite.new
      sprite.bitmap = bitmap
      sprite.x = 11; sprite.y = 13; sprite.z = 90; sprite.zoom_x = sprite.zoom_y = 1.3
      Graphics.update
      picture = Graphics.snap_to_bitmap
      look = picture.raw_data
      [picture, sprite.bitmap, sprite].each(&:dispose)
      look
    end
    looks[0].unpack('V*').zip(looks[1].unpack('V*')).count { |one, two| one != two }
  end
  check.call('packed_image_looks_the_same', different == [0, 0, 0, 0], different.inspect)

  log_line.call('stage screen scene')
  # Screen scene: 640x480 game screen, quadrants as one 64x64 bitmap scaled 5x
  bg = Sprite.new
  bg.bitmap = Bitmap.new(640, 480)
  bg.bitmap.fill_rect(bg.bitmap.rect, Color.new(96, 96, 96))
  q = Bitmap.new(64, 64)
  q.fill_rect(0, 0, 32, 32, RED); q.fill_rect(32, 0, 32, 32, GREEN)
  q.fill_rect(0, 32, 32, 32, BLUE); q.fill_rect(32, 32, 32, 32, WHITE)
  s = Sprite.new
  s.bitmap = q; s.x = 160; s.y = 80; s.zoom_x = 5.0; s.zoom_y = 5.0; s.z = 10
  60.times { Graphics.update }
  shot = Graphics.snap_to_bitmap
  scene = [[600, 440], [200, 100], [400, 150], [200, 300], [400, 300]].map { |x, y| px.call(shot.get_pixel(x, y))[0..2] }
  check.call('screen_scene', scene == [[96, 96, 96], [255, 0, 0], [0, 255, 0], [0, 0, 255], [255, 255, 255]], scene.inspect)
  shot.dispose
rescue Exception => e
  check.call('exception', false, "#{e.class}: #{e.message} @ #{e.backtrace&.first}")
end
ok = results.none? { |l| l.include?('FAILED') }
line = "PORTALXP_TEST render #{ok ? 'PASS' : 'FAIL'} checks=#{results.size}\n"
log_line.call(line.chomp)
File.write('sdmc:/portal-xp/test/render.txt', line)
240.times { Graphics.update } # keep the scene on screen for the screenshot
[s, bg].compact.each { |o| o.bitmap&.dispose; o.dispose } # leave a clean screen (tools/hw3 runs more checks after this one)
