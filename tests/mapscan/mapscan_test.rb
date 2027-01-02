# SPDX-License-Identifier: GPL-3.0-or-later
# Compares what the engine finds in the bytes of a map with what Ruby finds in the loaded map.
# Usage: ruby mapscan_test.rb SCAN_PROGRAM OUT_DIR [GAME_DIR]   (with a game: also all of its maps)
require 'fileutils'

module RPG
  class Map; end
  class Event
    class Page
      class Condition; end
      class Graphic; end
    end
  end
  class EventCommand; end
  class MoveRoute; end
  class MoveCommand; end
  class AudioFile; end
end
# Tables, colors and tones: bytes that only the game understands
%w[Table Color Tone].each do |name|
  Object.const_set(name, Class.new do
    def self._load(bytes) = new.tap { |o| o.instance_variable_set(:@bytes, bytes) }
    def _dump(_) = @bytes
  end)
end

scan, dir, game = ARGV
FileUtils.mkdir_p(dir)

def object(type, **members) = type.allocate.tap { |o| members.each { |k, v| o.instance_variable_set("@#{k}", v) } }

def map(tileset, names)
  events = names.each_with_index.to_h do |name, i|
    list = [object(RPG::EventCommand, code: 201, indent: 0, parameters: [0, i, 2.5, -70_000, nil, true, :sym, 'text', 2**40, Table._load("\0" * i)])]
    graphic = object(RPG::Event::Page::Graphic, tile_id: 0, character_name: name, character_hue: 0, opacity: 255)
    [i + 1, object(RPG::Event, id: i + 1, name: "EV#{i}", pages: [object(RPG::Event::Page, graphic: graphic, list: list)] * 2)]
  end
  object(RPG::Map, tileset_id: tileset, width: 20, height: 15, bgm: object(RPG::AudioFile, name: 'Song'),
                   data: Table._load("\1\2" * 900), encounter_list: [], events: events)
end

files = {}
add = lambda { |name, data| File.binwrite(File.join(dir, name), data); files[File.join(dir, name)] = nil }
add['small', Marshal.dump(map(3, ['NPC 01', '', 'NPC 01', 'trainer_Ñandú']))]
add['large_id', Marshal.dump(map(70_000, %w[a b c]))]
add['binary_names', Marshal.dump(map(300, ['NPC 1'.b, 'x'.b * 300]))] # as RPG Maker itself writes them
add['empty', '']
add['other', Marshal.dump([1, 2, { 'a' => nil }])]
add['text', 'hello']
Dir[File.join(game, 'Data', 'Map[0-9]*.rxdata')].sort.each { |f| files[f] = nil } if game

got = IO.popen([scan, *files.keys], external_encoding: 'BINARY', &:read).lines(chomp: true)
abort 'the program failed' unless $?.success?
abort "#{got.size} answers for #{files.size} files" unless got.size == files.size
wrong = files.keys.zip(got).filter_map do |file, line|
  loaded = Marshal.load(File.binread(file)) rescue nil
  want = 'not a map'
  if loaded.is_a?(RPG::Map)
    names = loaded.instance_variable_get(:@events).values.flat_map { |e| e.instance_variable_get(:@pages) }
                  .map { |page| page.instance_variable_get(:@graphic).instance_variable_get(:@character_name).b }
    want = "#{loaded.instance_variable_get(:@tileset_id)} #{names.reject(&:empty?).uniq.join('|')}"
  end
  "#{File.basename(file)}: #{line[0, 200]}\n  not #{want[0, 200]}" unless want.b.split(/[ |]/).sort == line.split(/[ |]/).sort
end
puts wrong
abort "PORTALXP_TEST mapscan FAIL #{wrong.size} of #{files.size}" unless wrong.empty?
puts "PORTALXP_TEST mapscan PASS maps #{files.size}, damaged #{files.size * 300}"
