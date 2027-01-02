# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: draws maps with the runtime's
# native PortalXPTileRenderer instead of Essentials' Ruby TilemapRenderer (one Sprite per screen
# cell and layer). Loaded as an mkxp-z preload script, before the game's scripts; it changes no
# game file. When the game defines TilemapRenderer, its `new` is redirected to
# PortalXP::EssentialsTilemap, which keeps the interface the game uses (add_/remove_tileset,
# add_/remove_autotile, add_/remove_extra_autotiles, refresh, update, tone, color, dispose).
# TilemapRenderer's constants and helpers (ZOOM_X/Y, TilesetWrapper, ...) stay the game's own.
# Without PortalXPTileRenderer (other runtimes) nothing is changed.
module PortalXP
  class EssentialsTilemap
    AUTOTILE_SECONDS = 5 / 20.0 # Essentials' default autotile frame duration

    KEPT_PIXELS = 1 << 20 # of autotiles that no map on the screen uses, for the next time

    attr_reader :viewport
    attr_accessor :ox, :oy, :visible # no effect, as in Essentials

    def initialize(viewport = nil)
      @viewport = viewport
      @native = PortalXPTileRenderer.new(viewport)
      @t0 = System.uptime
      @sources = {} # [kind, name] => [handle, references, owned mega bitmap or nil]
      @flags = {}   # tileset id => Table of per-tile-id flags
      @ox = @oy = 0
      @visible = true
      @disposed = false
    end

    def tone = @native.tone
    def tone=(value)
      @native.tone = value
    end

    def color = @native.color
    def color=(value)
      @native.color = value
    end

    def add_tileset(name) = add_source(:tileset, name)
    def remove_tileset(name) = remove_source(:tileset, name)
    def add_autotile(name) = add_source(:autotile, name)
    def remove_autotile(name) = remove_source(:autotile, name)

    def add_extra_autotiles(tileset_id)
      extras(tileset_id).flatten.each { |name| add_autotile(name) }
    end

    def remove_extra_autotiles(tileset_id)
      extras(tileset_id).flatten.each { |name| remove_autotile(name) }
    end

    def refresh; end # the native renderer rebuilds every frame

    def update
      return if @disposed || @native.disposed? # Graphics.reset disposes the native side

      release_unused

      maps = $map_factory ? $map_factory.maps : [$game_map]
      inputs = maps.compact.map { |map| map_input(map) }
      cur = $game_map
      px = (cur.display_x / 4.0).round % 32
      py = (cur.display_y / 4.0).round % 32
      bridge = $PokemonGlobal && $PokemonGlobal.bridge.to_i > 0
      @native.update(inputs, px, py, bridge, System.uptime - @t0)
    end

    def dispose
      return if @disposed

      @native.dispose if !@native.disposed?
      @sources.each_value { |entry| entry[2]&.dispose }
      @sources.clear
      @disposed = true
    end

    def disposed? = @disposed

    private

    def extras(tileset_id)
      table = defined?(TilemapRenderer::EXTRA_AUTOTILES) ? TilemapRenderer::EXTRA_AUTOTILES : {}
      entry = table[tileset_id] || [[], []]
      [Array(entry[0]), Array(entry[1])]
    end

    # Copies a tileset or autotile image into the native atlas (reference-counted per file name).
    def add_source(kind, name)
      return if name.nil? || name.empty?

      key = [kind, name]
      if (entry = @sources[key])
        entry[1] += 1 # also revives an entry waiting for release_unused (map transfers)
        @sources[key] = @sources.delete(key) # last used last
        return
      end
      release_unused(large_only: true) # the last map's tileset and the next one may not fit together
      bitmap, own = load_bitmap(kind, name)
      seconds = AUTOTILE_SECONDS
      seconds = Regexp.last_match(1).to_i / 20.0 if kind == :autotile && name[/\[\s*(\d+)\s*\]\s*$/]
      begin
        handle = @native.add_source(bitmap, kind == :tileset ? 0 : 1, seconds)
      rescue StandardError, MKXPError
        bitmap.dispose if own
        raise
      end
      pixels = bitmap.width * bitmap.height
      keep = own && bitmap.mega? # read in place by the native side: alive until released
      bitmap.dispose if own && !keep
      @sources[key] = [handle, 1, keep ? bitmap : nil, pixels]
    end

    # Returns [bitmap, owned]. Images are loaded uncached and owned here: the native side copies
    # small ones, and reads tall ones (above 1024 px, CPU "mega" bitmaps) in place until they are
    # released. Autotile names starting with "[N]" keep Essentials' loader (it keeps the first of
    # N strips; cached, left to the cache). A missing or unreadable image gives a blank bitmap,
    # like Essentials' loader.
    def load_bitmap(kind, name)
      return [pbGetAutotile(name), false] if kind == :autotile && name.start_with?('[')

      dir = (kind == :tileset) ? 'Graphics/Tilesets/' : 'Graphics/Autotiles/'
      [Bitmap.new(dir + name), true]
    rescue StandardError, MKXPError, SDLError, PHYSFSError => e
      $stderr.puts("portal-xp tilemap: #{kind} #{name}: #{e.class}: #{e.message}")
      [Bitmap.new(32, 32), true]
    end

    def remove_source(kind, name)
      entry = @sources[[kind, name]]
      return if !entry

      entry[1] -= 1 if entry[1] > 0
    end

    # Releases sources nobody uses any more, once per frame: a map transfer removes and re-adds
    # the same tileset, which then stays in the atlas instead of being decoded again. Autotiles are small and come
    # back after every house: the last ones stay until they are too many.
    def release_unused(large_only: false)
      return unless @sources.any? { |_key, entry| entry[1] <= 0 }

      unused = @sources.sum { |key, entry| key[0] == :autotile && entry[1] <= 0 ? entry[3] : 0 }
      @sources.delete_if do |key, entry|
        next false if entry[1] > 0 || (large_only && !entry[2])
        if key[0] == :autotile && !entry[2]
          next false if unused <= KEPT_PIXELS

          unused -= entry[3]
        end

        @native.remove_source(entry[0])
        entry[2]&.dispose
        true
      end
    end

    def handle(kind, name)
      return -1 if name.nil? || name.empty?

      entry = @sources[[kind, name]]
      entry ? entry[0] : -1
    end

    # Per tile id: priority (bits 0-2), shows reflections (bit 3), bridge (bit 4).
    def flags_for(map)
      @flags[map.tileset_id] ||= begin
        prio = map.priorities
        tags = map.terrain_tags
        n = [prio ? prio.xsize : 0, tags ? tags.xsize : 0].max
        t = Table.new(n)
        # thousands of tiles share a few terrain tags, and looking one up is slow
        bits = Hash.new do |h, number|
          tag = GameData::TerrainTag.try_get(number)
          h[number] = (tag&.shows_reflections ? 8 : 0) | (tag&.bridge ? 16 : 0)
        end
        n.times do |id|
          p = (prio && prio[id]) || 0
          p = 0 if p < 0 || p > 7 # out-of-range priorities count as 0
          t[id] = p | bits[(tags && tags[id]) || 0]
        end
        t
      end
    end

    def map_input(map)
      dx = (map.display_x / 4.0).round
      dy = (map.display_y / 4.0).round
      large, single = extras(map.tileset_id)
      [map.data, flags_for(map), dx.div(32), dy.div(32), handle(:tileset, map.tileset_name),
       Array.new(7) { |i| handle(:autotile, map.autotile_names[i]) },
       large.map { |n| handle(:autotile, n) }, single.map { |n| handle(:autotile, n) }]
    end
  end

  # Redirects TilemapRenderer.new once the game has defined the class.
  module TilemapRendererNew
    def new(*args) = PortalXP::EssentialsTilemap.new(*args)
  end

  TILEMAP_TRACE = TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'TilemapRenderer'

    tp.self.singleton_class.prepend(TilemapRendererNew)
    TILEMAP_TRACE.disable
  end
end

PortalXP::TILEMAP_TRACE.enable if defined?(PortalXPTileRenderer)
