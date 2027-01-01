# SPDX-License-Identifier: GPL-3.0-or-later
# Writes the SD card package of a game: OUT/portal-xp/games/<id>/ with the game's files (without
# PC-only files), mkxp.json for the 3DS runtime, the profile's patch set and the report; and the
# runtime app in OUT/3ds/portal-xp/ if given.
require 'digest'
require 'fileutils'
require 'json'
require_relative 'game'
require_relative 'validator'

module PortalXP
  class Package
    PATCHES = File.expand_path('../../patches', __dir__)
    # Left out of the package: Windows programs and libraries, editor and shortcut files, the
    # game's own mkxp.json (replaced), OS litter. Of the SoundFonts only the one for MIDI music stays.
    EXCLUDE_EXT = %w[.exe .dll .url .lnk .rxproj].freeze
    EXCLUDE_NAMES = %w[mkxp.json thumbs.db desktop.ini .ds_store].freeze
    EXCLUDE_DIRS = %w[.git __macosx portal-xp].freeze # portal-xp/: our own files in the package
    # Name of the file in the package's portal-xp/ that records which game directory it came from.
    SOURCE_FILE = 'source.txt'
    # Image height up to which the RGSS Tilemap of the runtime still draws a tileset.
    RGSS_TILESET_HEIGHT = 1300

    attr_reader :game, :id, :height, :fps, :report, :validator

    # opts: id, out, height, fps, patch_set ('auto', 'none' or a directory), preloads (files),
    # runtime (.3dsx or nil), clean (remove the package directory first).
    def initialize(game, opts)
      @game = game
      @opts = opts
      @id = opts[:id] || slug(game.title)
      raise ArgumentsError, "--id #{@id.inspect}: use letters, digits, '-' and '_'" unless @id.match?(/\A[A-Za-z0-9_-]+\z/)
      @height = opts[:height] || game.screen_size[1]
      @fps = opts[:fps] || game.profile[:fps]
      @report = []
      check_paths
    end

    def dest
      File.join(@opts[:out], 'portal-xp', 'games', @id)
    end

    # Validates; writes the package unless there are errors (or dry_run). Returns true on success.
    def run(dry_run: false)
      @dry_run = dry_run
      included, excluded = @game.files.partition { |f| include?(f) }
      @validator = Validator.new(@game, included).run
      patches = patch_files
      write_report(included, excluded, patches)
      return false if @validator.errors?
      return true if dry_run

      FileUtils.rm_rf(dest) if @opts[:clean]
      check_source
      removed = remove_stale(included)
      copied = copy_files(included)
      FileUtils.mkdir_p(File.join(dest, 'portal-xp'))
      File.write(File.join(dest, 'portal-xp', SOURCE_FILE), "#{@game.dir}\n")
      preload_paths = install_preloads(patches)
      File.write(File.join(dest, 'mkxp.json'), mkxp_json(preload_paths))
      @report << "copied #{copied} of #{included.size} files (others unchanged since the last run)"
      @report << "removed #{removed} files no longer in the game" if removed.positive?
      install_runtime
      File.write(File.join(dest, 'portal-xp', 'convert-report.txt'), "#{@report.join("\n")}\n")
      true
    end

    private

    # Package name from the title: ASCII letters and digits; titles that are mostly not ASCII get
    # a short hash of the game directory so that two such games do not share a package.
    def slug(title)
      s = title.to_s.b.downcase.gsub(/[^a-z0-9]+/n, '-').gsub(/\A-|-\z/, '')[0, 40]
      s.length < 4 ? "game-#{Digest::SHA256.hexdigest(@game.dir)[0, 8]}" : s
    end

    # Refuses an output that overlaps the game: the package inside the game, or the game inside
    # the directory the converter writes (OUT/portal-xp). Directories are compared by identity
    # (device and inode), which also covers symbolic links, case-insensitive file systems and
    # bind mounts. Symbolic links inside OUT/portal-xp/games/ID's path are refused outright.
    def check_paths
      out = File.expand_path(@opts[:out])
      writes = File.join(out, 'portal-xp')
      [writes, File.join(writes, 'games'), dest].each do |p|
        raise ConvertError, "#{p} is a symbolic link; the package path must be real directories" if File.symlink?(p)
      end
      overlap = parents(@game.dir).any? { |p| File.identical?(p, writes) } ||
                parents(deepest_existing(dest)).any? { |p| File.identical?(p, @game.dir) }
      return unless overlap
      raise ConvertError, '--out overlaps the game directory (the package must be outside the game, and the ' \
                          'game outside OUT/portal-xp)'
    end

    # The path and all its parents up to the root.
    def parents(path)
      list = [path]
      list << File.dirname(list.last) until File.dirname(list.last) == list.last
      list
    end

    def deepest_existing(path)
      path = File.dirname(path) until File.exist?(path) || File.dirname(path) == path
      path
    end

    # A package directory belongs to one game: refuse another game's package unless --clean.
    def check_source
      marker = File.join(dest, 'portal-xp', SOURCE_FILE)
      return unless File.file?(marker)
      source = File.read(marker, encoding: 'UTF-8').chomp("\n")
      return if source == @game.dir
      raise ConvertError, "#{dest} holds a package of #{source}; choose another --id or use --clean"
    end

    def include?(rel)
      parts = rel.split('/')
      return false if parts.size > 1 && EXCLUDE_DIRS.include?(parts.first.downcase)
      name = parts.last.downcase
      return false if parts.size == 1 && EXCLUDE_NAMES.include?(name)
      return false if %w[thumbs.db desktop.ini .ds_store].include?(name) || name.start_with?('._')
      return rel == soundfont if File.extname(name) == '.sf2'
      !EXCLUDE_EXT.include?(File.extname(name))
    end

    # The sound bank for MIDI music, as spelled on disk: the one of the game's mkxp.json, else an
    # .sf2 next to Game.ini, else none.
    def soundfont
      return @soundfont if defined?(@soundfont)
      conf = File.join(@game.dir, 'mkxp.json')
      named = File.file?(conf) && File.binread(conf)[%r{^\s*"midiSoundFont"\s*:\s*"([^"]+)"}, 1]
      banks = @game.files.select { |f| File.extname(f).downcase == '.sf2' }
      wanted = named && named.force_encoding('UTF-8').tr('\\', '/').delete_prefix('./').downcase
      @soundfont = banks.find { |f| f.downcase == wanted } || banks.find { |f| !f.include?('/') }
    end

    # [[source path, name in the package]] for the profile's patch set and the extra preloads.
    def patch_files
      set = @opts[:patch_set] || 'auto'
      dir = case set
            when 'none' then nil
            when 'auto' then @game.profile[:patch_set] && File.join(PATCHES, @game.profile[:patch_set])
            else set
            end
      patches = dir ? Dir.glob(File.join(dir, '*.rb')).sort : []
      if dir && patches.empty?
        raise ConvertError, "patch set #{dir} of profile #{@game.profile[:id]}: no *.rb files" if set == 'auto'
        raise ArgumentsError, "--patch-set #{dir}: no *.rb files"
      end
      list = patches.map { |p| [p, "portal-xp/patches/#{File.basename(p)}"] }
      Array(@opts[:preloads]).each_with_index do |p, i|
        raise ArgumentsError, "--preload #{p}: not found" unless File.file?(p)
        list << [p, format('portal-xp/preload/%02d_%s', i, File.basename(p))]
      end
      list
    end

    def copy_files(files)
      copied = 0
      files.each do |rel|
        src = File.join(@game.dir, rel)
        dst = File.join(dest, rel)
        File.unlink(dst) if File.symlink?(dst) # never write through a link in the package
        next if same_file?(src, dst)
        FileUtils.mkdir_p(File.dirname(dst))
        FileUtils.cp(src, dst, preserve: true)
        copied += 1
      end
      copied
    end

    # Deletes files of an earlier run that are no longer in the game (or now left out, or now
    # spelled in another case: FAT would hold only one of them). Our own files (mkxp.json,
    # portal-xp/) stay. Runs before the copy, so on a case-insensitive file system the file
    # deleted for its old spelling is copied again. Returns the count.
    def remove_stale(included)
      keep = included.to_h { |f| [f, true] }
      stale = Dir.glob('**/*', File::FNM_DOTMATCH, base: dest).select do |f|
        next false if f == 'mkxp.json' || f == 'portal-xp' || f.start_with?('portal-xp/')
        (File.file?(File.join(dest, f)) || File.symlink?(File.join(dest, f))) && !keep[f]
      end
      stale.each { |f| File.delete(File.join(dest, f)) }
      stale.size
    end

    # Same size and modification time (seconds): unchanged. An edit within the same second that
    # keeps the size is not seen; --clean copies everything.
    def same_file?(src, dst)
      File.file?(dst) && File.size(dst) == File.size(src) && File.mtime(dst).to_i == File.mtime(src).to_i
    end

    def install_preloads(patches)
      FileUtils.rm_rf(File.join(dest, 'portal-xp', 'patches'))
      FileUtils.rm_rf(File.join(dest, 'portal-xp', 'preload'))
      patches.map do |src, rel|
        FileUtils.mkdir_p(File.dirname(File.join(dest, rel)))
        FileUtils.cp(src, File.join(dest, rel))
        rel
      end
    end

    def factor
      240.0 / @height
    end

    def mkxp_json(preloads)
      <<~JSON
        // mkxp-z-3ds config written by portal-xp-convert (replaces the game's own mkxp.json)
        {
          "rgssVersion": 1,
          // the game screen (height #{@height}) scaled to the 3DS height, bitmaps at full size
          "enableHires": true,
          "framebufferScalingFactor": #{format('%.6f', factor)},
          "textureScalingFactor": 1.0,
          // blend pixels when the screen shrinks them: otherwise whole rows of small text vanish
          "bitmapSmoothScalingDown": 1,
#{fps_json}#{midi_json}          // no path cache: the SD card (FAT) already matches names without case, and listing
          // thousands of files took minutes at start
          "pathCache": false,
          "preloadScript": #{JSON.generate(preloads)}
        }
      JSON
    end

    # Frame rate limit; without it the engine uses RGSS1's 40, which old games count frames by.
    def fps_json
      @fps ? "  \"fixedFramerate\": #{@fps},\n" : ''
    end

    def midi_json
      soundfont ? "  \"midiSoundFont\": #{JSON.generate(soundfont)},\n" : ''
    end

    def install_runtime
      return unless @opts[:runtime]
      dir = File.join(@opts[:out], '3ds', 'portal-xp')
      FileUtils.mkdir_p(dir)
      FileUtils.cp(@opts[:runtime], File.join(dir, 'portal-xp.3dsx'))
      @report << "runtime: #{@opts[:runtime]} -> 3ds/portal-xp/portal-xp.3dsx"
    end

    def mib(bytes)
      format('%.1f MiB', bytes / 1048576.0)
    end

    def write_report(included, excluded, patches)
      v = @validator
      size = ->(list) { list.sum { |f| File.size(File.join(@game.dir, f)) } }
      w, h = @game.screen_size
      r = @report
      r << "portal-xp-convert report for #{@game.title.dup.force_encoding('UTF-8').scrub('?')}"
      r << "game: #{@game.dir}"
      r << (@dry_run ? "package (dry run, nothing written): portal-xp/games/#{@id}/" : "package: #{dest} (SD card: portal-xp/games/#{@id}/)")
      r << "profile: #{@game.profile[:id]} (#{@game.profile[:name]})"
      r << "screen: #{w}x#{h}, height used #{@height}, scaling factor #{format('%.4f', factor)}"
      r << "frame rate limit: #{@fps || '40 (RGSS1 default)'}"
      r << "scripts: #{@game.sections.size} sections"
      r << "sound bank for MIDI: #{soundfont || 'none in the game'}"
      r << "patches: #{patches.empty? ? 'none' : patches.map(&:last).join(', ')}"
      r << "files: #{included.size} (#{mib(size.call(included))}); left out #{excluded.size} (#{mib(size.call(excluded))})"
      excluded.first(20).each { |f| r << "  left out: #{f}" }
      r << "  ... #{excluded.size - 20} more" if excluded.size > 20
      large = v.large_images
      unless large.empty?
        r << "images over #{Validator::TEXTURE_LIMIT} px: #{large.size} (drawn from CPU memory, slower)"
        large.each { |f, iw, ih| r << "  #{f}: #{iw}x#{ih}" }
        if patches.none? { |_src, rel| rel.start_with?('portal-xp/patches/') }
          large.select { |f, _iw, ih| f.downcase.start_with?('graphics/tilesets/') && ih > RGSS_TILESET_HEIGHT }.each do |f, _iw, ih|
            v.findings << Finding.new(:warning, "#{f}: tileset #{ih} px tall; the RGSS Tilemap of the runtime " \
                                                'draws up to about 1300 px (needs a patch set with the native renderer)')
          end
        end
      end
      unless v.missing.empty?
        r << "missing files named by the data: #{v.missing.size} (graphics/audio not in the game; RTP files are not added)"
        v.missing.each { |f, where| r << "  #{f} (#{where})" }
      end
      %i[error warning].each do |level|
        list = v.findings.select { |f| f.level == level }
        next if list.empty?
        r << "#{level}s: #{list.size}"
        list.each { |f| r << "  #{f.text}" }
      end
      r << (v.errors? ? 'result: FAILED (errors above, nothing written)' : 'result: OK')
    end
  end
end
