# SPDX-License-Identifier: GPL-3.0-or-later
# Controls a console that runs the engine with remote control for tests (see docs/REMOTE.md and scripts/px
# remote). The console's address is in PX_CONSOLE, the key in .px.local (PX_REMOTE_KEY, made by "install").
require 'fileutils'
require 'net/ftp'
require 'openssl'
require 'securerandom'
require 'socket'
require 'stringio'
require 'tempfile'
require 'zlib'

class Remote
  PORT = 5050
  LOCAL = '.px.local'
  APP = 'dist/portal-xp-remote.3dsx'
  CARD = 'sdmc:/portal-xp/'
  # KEY_* of libctru
  KEYS = { 'A' => 0, 'B' => 1, 'SELECT' => 2, 'START' => 3, 'RIGHT' => 4, 'LEFT' => 5, 'UP' => 6, 'DOWN' => 7,
           'R' => 8, 'L' => 9, 'X' => 10, 'Y' => 11 }.freeze

  class Refused < StandardError; end

  def self.key = File.exist?(LOCAL) && File.read(LOCAL)[/^PX_REMOTE_KEY=(\h{64})/, 1]

  def initialize(host: ENV.fetch('PX_CONSOLE'), key: Remote.key, timeout: 5)
    raise 'no key: run "scripts/px remote install" first' unless key

    @socket = Socket.tcp(host, PORT, connect_timeout: timeout)
    @socket.setsockopt(:SOCKET, :SNDBUF, 65_536) # writing waits for the console, so the answer comes soon after
    hello = @socket.gets.to_s[/\APORTALXP-REMOTE 1 (\h+)/, 1] or raise Refused, 'not a console with remote control'
    @socket.write("AUTH #{OpenSSL::HMAC.hexdigest('SHA256', key, hello)}\n")
    answer
  end

  # Keeps trying while the app starts
  def self.wait(seconds = 60)
    last = Time.now + seconds
    begin
      new(timeout: 2)
    rescue SystemCallError, Refused, EOFError
      raise if Time.now > last

      sleep 0.5
      retry
    end
  end

  def answer
    raise Errno::ETIMEDOUT unless @socket.wait_readable(70)

    line = @socket.gets or raise EOFError, 'the console closed the connection'
    raise Refused, line[4..].chomp if line.start_with?('ERR ')

    @socket.read(line[/\AOK (\d+)/, 1].to_i)
  end

  def ask(line, data = nil)
    @socket.write("#{line}\n")
    data && @socket.write(data)
    answer
  end

  def ping = ask('PING')
  def say(text) = ask("SAY #{text}").force_encoding('UTF-8')
  def get(path) = ask("GET #{card(path)}")
  def put(path, data) = ask("PUT #{card(path)} #{data.bytesize}", data)

  def send_file(path, data)
    packed = Zlib.deflate(data, 9)
    ask("PUTZ #{card(path)} #{packed.bytesize}", packed)
  end

  def close = @socket.close
  def card(path) = path.start_with?('sdmc:') ? path : CARD + path

  # Holds buttons ("RIGHT", "B+UP") for some time. Returns at once.
  def hold(names, milliseconds)
    mask = names.upcase.split('+').sum { |n| n == 'NONE' ? 0 : 1 << KEYS.fetch(n) }
    ask(format('KEYS %x %d', mask, milliseconds))
  end

  def press(names, milliseconds = 80, pause: 0.12)
    hold(names, milliseconds)
    sleep milliseconds / 1000.0 + pause
  end

  # State of the game as the script tests/probes/remote_probe.rb tells it: { 'map' => '7', ... }
  def state = say('state').split.to_h { |pair| pair.split('=', 2) }

  # A picture of a screen as PNG. In memory the screen lies on its side: columns from the left, each from below.
  # With 800 columns each pixel is twice as high as wide: every row is written twice.
  def shot(screen = 'top')
    data = ask("SHOT #{screen}")
    head, pixels = data.split("\n".b, 2)
    height, width, bytes = head.split.map(&:to_i)
    height, width, = [height, width].sort
    twice = width == 800 ? 2 : 1
    rows = Array.new(height) do |y|
      row = "\0".b
      width.times do |x|
        at = (x * height + height - 1 - y) * bytes
        row << case bytes
               when 2 then rgb565(pixels.byteslice(at, 2).unpack1('v'))
               when 4 then pixels.byteslice(at + 1, 3).reverse
               else pixels.byteslice(at, 3).reverse
               end
      end
      row * twice
    end
    chunk = ->(type, body) { [body.bytesize].pack('N') + type + body + [Zlib.crc32(type + body)].pack('N') }
    "\x89PNG\r\n\x1A\n".b + chunk.call('IHDR', [width, height * twice, 8, 2, 0, 0, 0].pack('NNCCCCC')) +
      chunk.call('IDAT', Zlib.deflate(rows.join)) + chunk.call('IEND', '')
  end

  # Part of the top screen that is black, 0 to 1. The bars beside a 4:3 picture are 0.2.
  def black
    head, pixels = ask('SHOT top').split("\n".b, 2)
    height, width, bytes = head.split.map(&:to_i)
    spots = (0...height * width).step(7)
    spots.count { |i| pixels.byteslice(i * bytes, bytes).each_byte.all? { |c| c < 9 } }.fdiv(spots.size)
  end

  def rgb565(v) = [(v >> 11) * 255 / 31, ((v >> 5) & 63) * 255 / 63, (v & 31) * 255 / 31].pack('CCC')

  # Sends the app beside the one that runs, and starts it. Returns the connection to the new one.
  def restart(app = nil, plain: false)
    target = nil
    if app
      last = (get('remote/last.txt') rescue 'b')
      name = last.strip == 'a' ? 'b' : 'a'
      target = "remote/#{name}.3dsx"
      plain ? put(target, File.binread(app)) : send_file(target, File.binread(app))
      put('remote/last.txt', name)
    else
      target = "remote/#{get('remote/last.txt').strip}.3dsx"
    end
    ask("RESTART #{card(target)}")
    close
    sleep 2
    Remote.wait(90)
  end

  # Sends our scripts and the settings of the converted games (/px-build/sd), not their files
  def sync(from = '/px-build/sd/portal-xp')
    there = Hash.new { |h, game| h[game] = (get("games/#{game}/mkxp.json") rescue nil) }
    Dir.glob('games/*/{mkxp.json,portal-xp/{patches,preload}/*.rb}', base: from).each do |path|
      next unless there[path.split('/')[1]] # not on the console

      data = File.binread(File.join(from, path))
      next if (get(path) rescue nil) == data

      put(path, data)
      puts path
    end
  end

  # First time, through ftpd: the app for the Homebrew Launcher and the key.
  def self.install
    unless key
      File.write(LOCAL, "#{File.read(LOCAL).chomp}\nPX_REMOTE_KEY=#{SecureRandom.hex(32)}\n".sub(/\A\n/, ''))
      puts "made a key in #{LOCAL}"
    end
    ftp = Net::FTP.new
    ftp.open_timeout = 10
    ftp.read_timeout = 60
    ftp.connect(ENV.fetch('PX_CONSOLE'), 5000)
    ftp.login
    ftp.binary = true
    %w[/3ds/portal-xp-remote /portal-xp/remote].each do |dir|
      ftp.sendcmd("MKD #{dir}")
    rescue Net::FTPPermError
      nil # exists
    end
    send = lambda do |data, path|
      Tempfile.create('remote', binmode: true) do |f|
        f.write(data)
        f.flush
        ftp.putbinaryfile(f.path, path)
      end
    end
    app = File.binread(APP)
    send.call(app, '/3ds/portal-xp-remote/portal-xp-remote.3dsx')
    send.call(app, '/portal-xp/remote/a.3dsx')
    send.call('a', '/portal-xp/remote/last.txt')
    send.call(key, '/portal-xp/remote.key')
    puts 'installed: open "Portal XP remote" in the Homebrew Launcher'
  ensure
    ftp&.close
  end
end

if $PROGRAM_NAME == __FILE__
  command, *args = ARGV
  case command
  when 'install' then Remote.install
  when 'state' then Remote.new.state.each { |k, v| puts "#{k}: #{v}" }
  when 'ping' then puts Remote.new.ping
  when 'shot'
    file = args[0] || 'console-results/screen.png'
    FileUtils.mkdir_p(File.dirname(file))
    File.binwrite(file, Remote.new.shot(args[1] || 'top'))
    puts file
  when 'keys'
    remote = Remote.new
    args.each_slice(2) { |names, ms| remote.press(names, (ms || 80).to_i) }
  when 'say' then puts Remote.new.say(args.join(' '))
  when 'get' then File.binwrite(args[1] || File.basename(args[0]), Remote.new.get(args[0]))
  when 'put' then Remote.new.put(args[1], File.binread(args[0]))
  when 'restart' then puts Remote.new.restart(args[0], plain: args[1] == 'plain').ping
  when 'sync' then Remote.new.sync
  when 'route' then load File.join('tests/routes', "#{args.shift}.rb")
  else abort 'remote: install, ping, state, shot [FILE] [bottom], keys NAMES MS.., say TEXT, get PATH [FILE], put FILE PATH, sync, restart [APP], route NAME'
  end
end
