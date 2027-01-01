# SPDX-License-Identifier: GPL-3.0-or-later
# Copies a directory to the console's SD card over FTP (see scripts/px push). Files already there
# with the same size are skipped, so an interrupted run continues where it stopped. Small files that
# change without changing size (our scripts, settings, the app) are always sent. Nothing on the card
# is deleted. Ends by listing the changed directories and comparing sizes.
#
# Listing a large directory takes the console up to minutes, so the sizes of all files that were
# verified are kept on the card in MANIFEST; --full ignores it and lists everything.
#
# Usage: ruby push.rb HOST DIR [--full]
require 'json'
require 'net/ftp'
require 'tempfile'

MANIFEST = '/portal-xp/.px-manifest.json'
CONNECTIONS = 3

$stdout.sync = true
full = !ARGV.delete('--full').nil?
HOST, DIR = ARGV
abort 'usage: push.rb HOST DIR [--full]' unless HOST && DIR && File.directory?(DIR)
ALWAYS = %r{(\.3dsx|/mkxp\.json|/portal-xp/(patches|preload)/[^/]+\.rb)\z}.freeze

def connect
  ftp = Net::FTP.new
  ftp.open_timeout = 10
  ftp.read_timeout = 60
  ftp.connect(HOST, 5000)
  ftp.login
  ftp.binary = true
  ftp
end

# {file name => size} of a directory on the card, or nil if it does not exist.
def remote_sizes(ftp, dir)
  ftp.chdir("/#{dir}")
  ftp.list.each_with_object({}) do |line, sizes|
    # The library returns bytes; names from the disk are UTF-8.
    m = line.dup.force_encoding('UTF-8').scrub.chomp.match(/\A(.)\S+\s+\d+\s+\S+\s+\S+\s+(\d+)\s+\S+\s+\S+\s+\S+ (.*)\z/)
    sizes[m[3]] = m[2].to_i if m && m[1] == '-'
  end
rescue Net::FTPPermError
  nil
end

# The sizes of several directories: {directory => remote_sizes}. ftpd drops a connection now and then;
# the listing continues on a new one.
def remote_listing(dirs)
  ftp = nil
  dirs.to_h do |dir|
    tries = 0
    begin
      ftp ||= connect
      [dir, remote_sizes(ftp, dir)]
    rescue EOFError, SystemCallError, IOError, Net::FTPError, Timeout::Error
      ftp&.close rescue nil # rubocop:disable Style/RescueModifier
      ftp = nil
      raise if (tries += 1) >= 5
      sleep tries
      retry
    end
  end
ensure
  ftp&.close
end

# {path => size} of the files verified by earlier runs, or nil.
def read_manifest
  ftp = connect
  JSON.parse(ftp.getbinaryfile(MANIFEST, nil).force_encoding('UTF-8'))
rescue Net::FTPPermError, JSON::ParserError
  nil
ensure
  ftp&.close
end

def write_manifest(sizes)
  ftp = connect
  Tempfile.create('manifest') do |f|
    f.write(JSON.generate(sizes))
    f.flush
    ftp.putbinaryfile(f.path, MANIFEST)
  end
ensure
  ftp&.close
end

files = Dir.glob('**/*', File::FNM_DOTMATCH, base: DIR).select { |f| File.file?(File.join(DIR, f)) }
           .to_h { |f| [f, File.size(File.join(DIR, f))] }
dirs = files.keys.map { |f| File.dirname(f) }.uniq.sort
puts "comparing #{files.size} files in #{dirs.size} directories with #{HOST}"
manifest = full ? nil : read_manifest
listing =
  if manifest
    puts 'using the list kept on the card'
    dirs.to_h { |d| [d, nil] }.merge(manifest.group_by { |f, _| File.dirname(f) }
                                             .transform_values { |l| l.to_h { |f, n| [File.basename(f), n] } })
  else
    remote_listing(dirs)
  end
ftp = connect

made = {}
todo = dirs.flat_map do |dir|
  sizes = listing[dir]
  if sizes.nil?
    parts = dir.split('/')
    (1..parts.size).each do |n|
      path = "/#{parts.first(n).join('/')}"
      next if made[path]
      begin
        ftp.sendcmd("MKD #{path}") # not mkdir: ftpd answers 250, which that method rejects
      rescue Net::FTPPermError
        nil # exists; a real failure shows up when files are sent
      end
      made[path] = true
    end
    sizes = {}
  end
  files.keys.select { |f| File.dirname(f) == dir && (f.match?(ALWAYS) || sizes[File.basename(f)] != files[f]) }
end
ftp.close
total = todo.sum { |f| files[f] }
puts format('sending %d files (%.1f MiB), %d already there', todo.size, total / 1048576.0, files.size - todo.size)

queue = Queue.new
todo.each { |f| queue << f }
queue.close
lock = Mutex.new
start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
done = bytes = 0
failed = []
workers = Array.new([CONNECTIONS, todo.size].min) do
  Thread.new do
    con = nil
    while (f = queue.pop)
      tries = 0
      begin
        con ||= connect
        con.putbinaryfile(File.join(DIR, f), "/#{f}", 65_536)
      rescue StandardError => e
        con&.close rescue nil # rubocop:disable Style/RescueModifier
        con = nil
        tries += 1
        if tries < 4
          sleep tries
          retry
        end
        lock.synchronize { failed << "#{f}: #{e.class}: #{e.message.strip}" }
        break if failed.size > 20
      end
      lock.synchronize do
        done += 1
        bytes += files[f]
        if (done % 250).zero? || done == todo.size
          s = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
          puts format('%d/%d files, %.1f MiB, %d s, %.1f files/s', done, todo.size, bytes / 1048576.0, s, done / s)
        end
      end
    end
    con&.close
  end
end
workers.each(&:join)

puts 'verifying'
touched = todo.map { |f| File.dirname(f) }.uniq
listing = remote_listing(touched)
wrong = touched.flat_map do |dir|
  sizes = listing[dir] || {}
  files.keys.select { |f| File.dirname(f) == dir && sizes[File.basename(f)] != files[f] }
end
failed.first(10).each { |l| puts "failed: #{l}" }
wrong.first(10).each { |f| puts "missing or wrong size: #{f}" }
abort "push: #{wrong.size} of #{files.size} files are not right; run it again to continue" unless wrong.empty?
write_manifest((manifest || {}).merge(files))
puts "verified: all #{files.size} files are on the card with the right size"
