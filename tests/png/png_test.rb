# frozen_string_literal: true

# SPDX-License-Identifier: GPL-3.0-or-later
# Makes synthetic PNG files of every kind, with all row filters, and has the engine's reader read them.
# Usage: ruby tests/png/png_test.rb READ_PROGRAM OUT_DIR
require 'fileutils'
require 'zlib'

PROGRAM, OUT = ARGV
FileUtils.mkdir_p(OUT)
RANDOM = Random.new(7)
CHANNELS = { 0 => 1, 2 => 3, 3 => 1, 4 => 2, 6 => 4 }.freeze

def chunk(type, data)
  [data.bytesize].pack('N') + type + data + [Zlib.crc32(type + data)].pack('N')
end

def paeth(a, b, c)
  p = a + b - c
  [a, b, c].min_by.with_index { |v, i| [(p - v).abs, i] }
end

def filter(kind, row, up, step)
  row.each_with_index.map do |v, i|
    a = i >= step ? row[i - step] : 0
    c = i >= step ? up[i - step] : 0
    b = up[i]
    (v - [0, a, b, (a + b) / 2, paeth(a, b, c)][kind]) & 255
  end
end

# Half noise, half areas of one color, like the empty parts of real images
def samples(count, max, above)
  value = Array.new(4) { RANDOM.rand(max + 1) }
  return above.dup if above && RANDOM.rand(4).zero?

  Array.new(count) { |i| i < count / 2 ? RANDOM.rand(max + 1) : value[i % 4] }
end

def make(name, type, depth, width, height, colors: nil, alphas: nil, idat: 1000, interlace: 0, wanted: true)
  max = type == 3 ? (colors || 256) - 1 : 255
  palette = Array.new(colors || 256) { Array.new(3) { RANDOM.rand(256) } }
  alpha = Array.new(alphas || 0) { RANDOM.rand(256) }
  step = CHANNELS[type]
  up = nil
  last = nil
  raw = +''.b
  rgba = []
  height.times do |y|
    row = last = samples(width * step, max, last)
    row.each_slice(step) do |v|
      rgba << case type
              when 0 then [v[0]] * 3 + [255]
              when 2 then v + [255]
              when 3 then palette[v[0]] + [alpha[v[0]] || 255]
              when 4 then [v[0]] * 3 + [v[1]]
              else v
              end
    end
    bytes = depth == 8 ? row : [row.map { |v| format("%0#{depth}b", v) }.join].pack('B*').bytes
    kind = y % 5
    raw << kind << filter(kind, bytes, up || [0] * bytes.size, step).pack('C*')
    up = bytes
  end
  png = "\x89PNG\r\n\x1a\n".b + chunk('IHDR', [width, height, depth, type, 0, 0, interlace].pack('NNCCCCC'))
  png << chunk('tEXt', "Comment\0#{'x' * 20_000}")
  png << chunk('PLTE', palette.flatten.pack('C*')) if type == 3
  png << chunk('tRNS', alpha.pack('C*')) if type == 3 && alphas
  png << chunk('tRNS', [0].pack('n')) if type.zero? && !wanted
  Zlib.deflate(raw).bytes.each_slice(idat) { |part| png << chunk('IDAT', part.pack('C*')) }
  png << chunk('IEND', '')
  file = File.join(OUT, "#{name}.png")
  File.binwrite(file, png)
  FileUtils.rm_f("#{file}.rgba")
  File.binwrite("#{file}.rgba", rgba.flatten.pack('C*')) if wanted
  file
end

files = [
  make('rgba', 6, 8, 61, 75), make('rgba-wide', 6, 8, 1100, 40), make('rgba-one', 6, 8, 1, 1),
  make('rgba-tiny-idat', 6, 8, 9, 12, idat: 1), make('rgb', 2, 8, 61, 75), make('rgb-narrow', 2, 8, 1, 9),
  make('gray', 0, 8, 61, 75), make('gray-alpha', 4, 8, 61, 75),
  make('palette', 3, 8, 61, 75), make('palette-alpha', 3, 8, 61, 75, alphas: 100),
  *[1, 2, 4].map { |d| make("palette-#{d}", 3, d, 61, 75, colors: 1 << d, alphas: 1) },
  make('interlaced', 6, 8, 8, 8, interlace: 1, wanted: false), make('gray-key', 0, 8, 8, 8, wanted: false)
]
exit(system(PROGRAM, *files) ? 0 : 1)
