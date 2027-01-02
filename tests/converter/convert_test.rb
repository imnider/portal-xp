# SPDX-License-Identifier: GPL-3.0-or-later
# Host tests of converter/portal-xp-convert with synthetic games (tests/fixtures/make-rmxp-game.rb).
# Run: ruby tests/converter/convert_test.rb
require 'minitest/autorun'
require 'open3'
require 'tmpdir'
require 'zlib'
require_relative '../../converter/lib/portal_xp/package'

class ConvertTest < Minitest::Test
  REPO = File.expand_path('../..', __dir__)
  CONVERT = File.join(REPO, 'converter/portal-xp-convert')
  MAKE_GAME = File.join(REPO, 'tests/fixtures/make-rmxp-game.rb')

  def setup
    @tmp = Dir.mktmpdir('portal-xp-convert-test')
    @game = File.join(@tmp, 'game')
    @out = File.join(@tmp, 'sd')
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def make_game(*args)
    _o, e, s = Open3.capture3(RbConfig.ruby, MAKE_GAME, '--out', @game, *args)
    assert s.success?, e
  end

  def convert(*args)
    Open3.capture3(RbConfig.ruby, CONVERT, '--game', @game, '--out', @out, *args)
  end

  def pkg(rel = '')
    File.join(@out, 'portal-xp/games/t', rel)
  end

  def test_package_layout_and_report
    make_game
    runtime = File.join(@tmp, 'engine.3dsx')
    File.write(runtime, 'app')
    out, err, st = convert('--id', 't', '--patch-set', File.join(REPO, 'tests/converter/patches'), '--runtime', runtime)
    assert st.success?, err + out
    assert File.file?(pkg('Data/Scripts.rxdata'))
    assert File.file?(pkg('Graphics/Pictures/portal-xp-test.png'))
    %w[Game.exe RGSS102E.dll Game.rxproj Audio/desktop.ini].each { |f| refute File.exist?(pkg(f)), f }
    conf = File.read(pkg('mkxp.json'))
    refute_includes conf, 'framebufferScalingFactor' # the engine follows the size that the game sets
    refute_includes conf, 'fixedFramerate' # RGSS1 games count frames: keep the engine's 40
    assert_includes conf, '"preloadScript": ["portal-xp/patches/00_marker.rb"]'
    assert File.file?(pkg('portal-xp/patches/00_marker.rb'))
    assert_equal 'app', File.read(File.join(@out, '3ds/portal-xp/portal-xp.3dsx'))
    assert_includes out, 'profile: rmxp'
    assert_includes out, 'Graphics/Autotiles/portal-xp-missing (Tilesets.rxdata #1)'
    assert_includes out, 'Graphics/Tilesets/portal-xp-tiles.png: 256x1100'
    assert_includes out, 'left out: Game.exe'
    assert_includes File.read(pkg('portal-xp/convert-report.txt')), 'result: OK'
  end

  # The bank for MIDI music goes along; other banks stay out.
  def test_sound_bank
    make_game
    File.write(File.join(@game, 'Other.sf2'), 'b')
    FileUtils.mkdir_p(File.join(@game, 'Audio'))
    File.write(File.join(@game, 'Audio/Bank.sf2'), 'a')
    _o, _e, st = convert('--id', 't')
    assert st.success?
    assert File.file?(pkg('Other.sf2'))
    refute File.exist?(pkg('Audio/Bank.sf2'))
    File.write(File.join(@game, 'mkxp.json'), "{\n  // \"midiSoundFont\": \"no.sf2\",\n  \"midiSoundFont\": \"audio/bank.sf2\",\n}")
    out, = convert('--id', 't')
    assert_includes out, 'sound bank for MIDI: Audio/Bank.sf2'
    assert File.file?(pkg('Audio/Bank.sf2'))
    refute File.exist?(pkg('Other.sf2'))
    assert_includes File.read(pkg('mkxp.json')), '"midiSoundFont": "Audio/Bank.sf2"'
  end

  def test_second_run_copies_only_changes
    make_game
    convert('--id', 't')
    out, _e, st = convert('--id', 't')
    assert st.success?
    assert_includes out, 'copied 0 of 8 files'
  end

  def test_bad_file_name_is_an_error_and_writes_nothing
    make_game('--bad-name')
    out, _e, st = convert('--id', 't')
    assert_equal 1, st.exitstatus
    assert_includes out, 'bad?name.png: the name is not allowed'
    refute File.exist?(pkg)
  end

  def test_out_inside_the_game_is_refused
    make_game
    _o, err, st = Open3.capture3(RbConfig.ruby, CONVERT, '--game', @game, '--out', File.join(@game, 'sd'))
    assert_equal 1, st.exitstatus
    assert_includes err, '--out overlaps the game directory'
  end

  # The game inside OUT/portal-xp (e.g. converting a package again into the same SD tree): --clean
  # would delete the game, so it is refused.
  def test_game_inside_the_package_tree_is_refused
    inner = File.join(@out, 'portal-xp/games/t')
    _o, e, s = Open3.capture3(RbConfig.ruby, MAKE_GAME, '--out', inner)
    assert s.success?, e
    _o, err, st = Open3.capture3(RbConfig.ruby, CONVERT, '--game', inner, '--out', @out, '--id', 't', '--clean')
    assert_equal 1, st.exitstatus
    assert_includes err, '--out overlaps the game directory'
    assert File.file?(File.join(inner, 'Game.ini'))
  end

  # A symbolic link inside the package path pointing back at the game's parent: refused before
  # anything is written or deleted.
  def test_symlink_in_the_package_path_is_refused
    games = File.join(@tmp, 'games')
    _o, e, s = Open3.capture3(RbConfig.ruby, MAKE_GAME, '--out', File.join(games, 'foo'))
    assert s.success?, e
    FileUtils.mkdir_p(File.join(@out, 'portal-xp'))
    File.symlink(games, File.join(@out, 'portal-xp/games'))
    _o, err, st = Open3.capture3(RbConfig.ruby, CONVERT, '--game', File.join(games, 'foo'), '--out', @out,
                                 '--id', 'foo', '--clean')
    assert_equal 1, st.exitstatus
    assert_includes err, 'is a symbolic link'
    assert File.file?(File.join(games, 'foo/Game.exe'))
  end

  def test_package_of_another_game_is_refused
    make_game
    assert convert('--id', 't')[2].success?
    other = File.join(@tmp, 'other')
    Open3.capture3(RbConfig.ruby, MAKE_GAME, '--out', other)
    _o, err, st = Open3.capture3(RbConfig.ruby, CONVERT, '--game', other, '--out', @out, '--id', 't')
    assert_equal 1, st.exitstatus
    assert_includes err, 'holds a package of'
    _o, _e, st = Open3.capture3(RbConfig.ruby, CONVERT, '--game', other, '--out', @out, '--id', 't', '--clean')
    assert st.success?
  end

  def test_stale_files_are_removed
    make_game
    convert('--id', 't')
    File.delete(File.join(@game, 'Graphics/Pictures/portal-xp-test.png'))
    out, _e, st = convert('--id', 't')
    assert st.success?
    assert_includes out, 'removed 1 files'
    refute File.exist?(pkg('Graphics/Pictures/portal-xp-test.png'))
    assert File.file?(pkg('mkxp.json'))
  end

  def test_names_differing_in_case_are_an_error
    make_game
    FileUtils.cp(File.join(@game, 'Graphics/Pictures/portal-xp-test.png'), File.join(@game, 'Graphics/Pictures/PORTAL-XP-test.png'))
    out, _e, st = convert('--id', 't')
    assert_equal 1, st.exitstatus
    assert_includes out, 'names differ only in case'
  end

  def test_name_not_utf8_is_an_error
    make_game
    File.write(File.join(@game, "Graphics/Pictures/caf\xE9.png".b), 'x')
    out, _e, st = convert('--id', 't')
    assert_equal 1, st.exitstatus
    assert_includes out, 'the file name is not UTF-8'
  end

  # Names in the data are UTF-8 bytes; the file index must match them (and fold case).
  def test_non_ascii_names_in_the_data
    make_game
    FileUtils.cp(File.join(@game, 'Graphics/Pictures/portal-xp-test.png'), File.join(@game, 'Graphics/Tilesets/Pokémon.png'))
    ts = Class.new { def initialize = (@tileset_name, @autotile_names = 'POKÉMON'.b, ['ÉCRAN']) }
    Object.const_set(:PortalXPTilesetProbe, ts)
    File.binwrite(File.join(@game, 'Data/Tilesets.rxdata'), Marshal.dump([nil, PortalXPTilesetProbe.new]))
    out, _e, st = convert('--id', 't', '--dry-run')
    assert st.success?
    refute_includes out, 'Graphics/Tilesets/POK'
    assert_includes out, 'Graphics/Autotiles/ÉCRAN (Tilesets.rxdata #1)'
  ensure
    Object.send(:remove_const, :PortalXPTilesetProbe) if defined?(PortalXPTilesetProbe)
  end

  def test_symlink_outside_the_game_is_left_out
    make_game
    secret = File.join(@tmp, 'secret.txt')
    File.write(secret, 'x')
    File.symlink(secret, File.join(@game, 'Data/link.txt'))
    out, _e, st = convert('--id', 't')
    assert st.success?
    assert_includes out, 'Data/link.txt: symbolic link to a file outside the game, left out'
    refute File.exist?(pkg('Data/link.txt'))
  end

  def test_wrong_arguments
    _o, _e, st = Open3.capture3(RbConfig.ruby, CONVERT, '--out', @out)
    assert_equal 2, st.exitstatus
    make_game
    _o, _e, st = convert('--fps', '90')
    assert_equal 2, st.exitstatus
    _o, _e, st = convert('--id', 'a/b')
    assert_equal 2, st.exitstatus
    _o, _e, st = convert('--preload', File.join(@tmp, 'nothing.rb'))
    assert_equal 2, st.exitstatus
  end

  # An Essentials-like script list (synthetic text with the markers the profile looks for).
  def test_essentials_profile
    make_game
    text = "module Settings\n  SCREEN_WIDTH  = 512\n  SCREEN_HEIGHT = 384\nend\n" \
           "module Essentials\n  VERSION = \"21.1\"\nend\n"
    File.binwrite(File.join(@game, 'Data/Scripts.rxdata'), Marshal.dump([[1, 'Settings', Zlib::Deflate.deflate(text)]]))
    out, _err, st = convert('--id', 't')
    assert_equal 1, st.exitstatus
    assert_includes out, 'the game data is not compiled'
    refute File.exist?(pkg)
    File.write(File.join(@game, 'Data/species.dat'), 'x')
    out, err, st = convert('--id', 't')
    assert st.success?, err
    assert_includes out, 'profile: essentials-v21'
    assert_includes out, 'screen: 512x384'
    conf = File.read(pkg('mkxp.json'))
    assert_includes conf, '"bitmapSmoothScalingDown": 1'
    assert_includes conf, '"fixedFramerate": 60'
    %w[animation_load_time animation_references release_mode tilemap_renderer].each { |p| assert File.file?(pkg("portal-xp/patches/#{p}.rb")), p }
  end

  # The patch that measures sounds, with two synthetic Ogg pages: 22050 samples at 44100 Hz
  def test_sound_length
    source = File.read(File.join(REPO, 'converter/patches/essentials-v21/sound_length.rb'))
    measure = Module.new.tap { |m| m.module_eval(source.sub(/^Object\.prepend.*/, '')) }.const_get(:PortalXP)::SoundLength
    page = ->(samples, serial, body) { ['OggS', 0, 0, samples, serial, 0, 0, 1, body.bytesize].pack('a4CCQ<VVVCC') + body }
    head = "\x01vorbis".b + [0, 1, 44_100].pack('VCV') + ("\0" * 14)
    assert_in_delta 0.5, measure.ogg(page.(0, 7, head) + page.(22_050, 7, 'sound' * 9))
    assert_nil measure.ogg(page.(0, 7, head) + page.(22_050, 8, 'sound' * 9)), 'two streams'
    assert_nil measure.ogg('RIFF' + ("\0" * 99))
    assert_nil measure.ogg('OggS')
  end

  def test_win32api_is_reported
    make_game
    text = "X = Win32API.new('user32', 'GetKeyState', 'i', 'i')\n"
    File.binwrite(File.join(@game, 'Data/Scripts.rxdata'), Marshal.dump([[1, 'Keys', Zlib::Deflate.deflate(text)]]))
    out, _e, st = convert('--id', 't', '--dry-run')
    assert st.success?
    assert_match(/Win32API user32: 1 script\(s\) \(Keys\)/, out)
  end

  # The reader never instantiates classes named in the data, existing ones included.
  def test_marshal_reader
    probe = Class.new do
      def initialize = (@v = 5)
      def marshal_load(_d) = raise('must not be called')
      def _dump(_d) = 'abc'
    end
    cp = Class.new { def _dump(_d) = 'é'.encode('Windows-1252') }
    Object.const_set(:PortalXPCp1252Probe, cp)
    one = PortalXPCp1252Probe.new
    got = PortalXP::Data.load(Marshal.dump([one, one, 'x']))
    assert_same got[0], got[1] # object links in Ruby's order (dumped string's ivars first)
    assert_equal 'x', got[2]
    Object.const_set(:PortalXPLoaderProbe, probe)
    plain = Class.new { def initialize = (@v = [1, 'é', { a: 2.5 }]) }
    Object.const_set(:PortalXPPlainProbe, plain)
    raw = PortalXP::Data.load(Marshal.dump(PortalXPLoaderProbe.new))
    assert_instance_of PortalXP::Data::Raw, raw
    assert_equal ['PortalXPLoaderProbe', 'abc'], [raw.class_name, raw.raw]
    obj = PortalXP::Data.load(Marshal.dump([PortalXPPlainProbe.new] * 2))
    assert_same obj[0], obj[1]
    assert_equal 'PortalXPPlainProbe', obj[0].class_name
    assert_equal [1, 'é', { 'a' => 2.5 }], obj[0][:v].map { |v| v.is_a?(Hash) ? v.transform_keys(&:to_s) : v }
    assert_equal Encoding::UTF_8, obj[0][:v][1].encoding
    assert_nil PortalXP::Data.load(Marshal.dump(nil))
    [0, -1, 122, -124, 255, -256, 2**40, -(2**70), 'x'.b, true].each do |v|
      assert_equal v, PortalXP::Data.load(Marshal.dump(v))
    end
    assert_raises(PortalXP::Data::FormatError) { PortalXP::Data.load("\x04\x08[\x07".b) }
    # negative object link, nesting bomb
    assert_raises(PortalXP::Data::FormatError) { PortalXP::Data.load("\x04\x08[\x07\"\x06a@\xFA".b) }
    assert_raises(PortalXP::Data::FormatError) { PortalXP::Data.load("\x04\x08".b + "[\x06".b * 5000 + '0') }
    # a 1 MB bignum is read in linear time
    n = 1 << 20
    t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    big = PortalXP::Data.load("\x04\x08l+".b + [4, n / 2].pack('Cl<') + "\xFF".b * n)
    assert (big == (1 << (8 * n)) - 1), 'bignum value'
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - t, :<, 5
    # symbol with encoding in a name position (Ruby 1.9+ non-ASCII struct member)
    st = Struct.new(:"ä")
    Object.const_set(:PortalXPStructProbe, st)
    assert_equal 1, PortalXP::Data.load(Marshal.dump(PortalXPStructProbe.new(1)))[:"ä"]
  ensure
    Object.send(:remove_const, :PortalXPLoaderProbe) if defined?(PortalXPLoaderProbe)
    Object.send(:remove_const, :PortalXPPlainProbe) if defined?(PortalXPPlainProbe)
    Object.send(:remove_const, :PortalXPCp1252Probe) if defined?(PortalXPCp1252Probe)
    Object.send(:remove_const, :PortalXPStructProbe) if defined?(PortalXPStructProbe)
  end

  def test_cyclic_plugin_data
    make_game
    a = []
    a << a << ['x.rb', Zlib::Deflate.deflate('Win32API.new("kernel32", "Sleep", "l", "v")')]
    File.binwrite(File.join(@game, 'Data/PluginScripts.rxdata'), Marshal.dump(a))
    out, err, st = convert('--id', 't', '--dry-run')
    assert st.success?, err
    assert_includes out, 'Win32API kernel32: 1 script(s) (x.rb)'
  end

  def test_image_sizes
    png = File.join(@tmp, 'a.png')
    File.binwrite(png, "\x89PNG\r\n\x1a\n".b + [13].pack('N') + 'IHDR' + [300, 2000].pack('NN') + "\0" * 9)
    assert_equal [300, 2000], PortalXP::Images.size(png)
    bmp = File.join(@tmp, 'a.bmp')
    File.binwrite(bmp, 'BM' + "\0" * 16 + [64, -48].pack('l<l<') + "\0" * 8)
    assert_equal [64, 48], PortalXP::Images.size(bmp)
    File.binwrite(bmp, 'BM' + "\0" * 12 + [12, 640, 480].pack('Vvv') + "\0" * 4)
    assert_equal [640, 480], PortalXP::Images.size(bmp)
    jpg = File.join(@tmp, 'a.jpg')
    File.binwrite(jpg, "\xFF\xD8\xFF\xE0".b + [4].pack('n') + "\0\0".b + "\xFF\xC0".b + [17].pack('n') +
                       [8, 120, 1300].pack('Cnn') + "\0" * 12)
    assert_equal [1300, 120], PortalXP::Images.size(jpg)
  end
end
