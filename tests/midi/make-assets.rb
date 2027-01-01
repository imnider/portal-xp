# SPDX-License-Identifier: GPL-3.0-or-later
# Writes a tiny SoundFont 2 bank and MIDI songs: make-assets.rb --out-dir DIR
# Bank: preset 0 a looped sine (sample 440 Hz = key 69), preset 1 the same but never used by the
# songs and much larger, bank 128 preset 0 (drums) a short noise.
require 'fileutils'

dir = ARGV[ARGV.index('--out-dir') + 1]
FileUtils.mkdir_p(dir)

RATE = 22_050
def chunk(id, data) = id + [data.bytesize].pack('V') + data + (data.bytesize.odd? ? "\0" : '')
def list(id, *chunks) = chunk('LIST', id + chunks.join)
def name(s) = [s].pack('a20')

sine = Array.new(RATE * 2 / 10) { |i| (12_000 * Math.sin(2 * Math::PI * 440 * i / RATE)).round } # 88 periods
rng = Random.new(1)
noise = Array.new(2000) { |i| (rng.rand(-8000..8000) * (1 - i / 2000.0)).round }
unused = Array.new(150_000) { |i| (i * 37) % 4000 }
samples = []
headers = [['sine', sine, 0, sine.size - 1], ['noise', noise, 0, 0], ['unused', unused, 0, 0]].map do |n, data, ls, le|
  start = samples.size
  samples.concat(data).concat([0] * 46)
  name(n) + [start, start + data.size, start + ls, start + le, RATE, 69, 0, 0, 1].pack('V5CcvS<')
end
headers << name('EOS') + [0, 0, 0, 0, 0, 0, 0, 0, 0].pack('V5CcvS<')

# One zone per instrument (sampleModes 54 where looped, sampleID 53), one per preset (instrument 41).
igen = [[54, 1], [53, 0], [53, 1], [53, 2], [0, 0]]
ibag = [0, 2, 3, 4]
pdta = list('pdta',
            chunk('phdr', [['sine', 0, 0, 0], ['unused', 1, 0, 1], ['drums', 0, 128, 2], ['EOP', 0, 0, 3]].map { |n, p, b, i| name(n) + [p, b, i, 0, 0, 0].pack('v3V3') }.join),
            chunk('pbag', [0, 1, 2, 3].map { |g| [g, 0].pack('v2') }.join),
            chunk('pmod', "\0" * 10),
            chunk('pgen', [[41, 0], [41, 2], [41, 1], [0, 0]].map { |g| g.pack('v2') }.join),
            chunk('inst', [['sine', 0], ['noise', 1], ['unused', 2], ['EOI', 3]].map { |n, i| name(n) + [i].pack('v') }.join),
            chunk('ibag', ibag.map { |g| [g, 0].pack('v2') }.join),
            chunk('imod', "\0" * 10),
            chunk('igen', igen.map { |g| g.pack('v2') }.join),
            chunk('shdr', headers.join))
File.binwrite(File.join(dir, 'bank.sf2'), chunk('RIFF', 'sfbk' + list('INFO', chunk('ifil', [2, 1].pack('v2'))) +
                                                        list('sdta', chunk('smpl', samples.pack('s<*'))) + pdta))

def varlen(n)
  out = [n & 127]
  out.unshift((n & 127) | 128) while (n >>= 7).positive?
  out.pack('C*')
end

# events: [delta ticks, bytes...]; 480 ticks per beat at 120 per minute: 960 ticks are a second.
def midi(events)
  track = events.map { |d, *b| varlen(d) + b.pack('C*') }.join
  "MThd#{[6, 0, 1, 480].pack('Nn3')}MTrk#{[track.bytesize].pack('N')}#{track}".b
end
fin = [0xFF, 0x2F, 0]
# 1 s of A4, a loop mark at 0.5 s, and the end at 2 s.
File.binwrite(File.join(dir, 'tone.mid'), midi([[0, 0xC0, 0], [0, 0x90, 69, 100], [480, 0xB0, 111, 0], [480, 0x80, 69, 0], [960, *fin]]))
File.binwrite(File.join(dir, 'drums.mid'), midi([[0, 0x99, 38, 100], [480, 0x99, 38, 100], [480, *fin]]))
# 60 notes at once: more than the synthesizer plays.
File.binwrite(File.join(dir, 'dense.mid'), midi((30...90).map { |k| [0, 0x90, k, 90] } + [[960, 0xB0, 123, 0], [0, *fin]]))
File.binwrite(File.join(dir, 'cut.mid'), File.binread(File.join(dir, 'tone.mid'))[0, 30])
File.binwrite(File.join(dir, 'text.mid'), 'not music')
File.binwrite(File.join(dir, 'cut.sf2'), File.binread(File.join(dir, 'bank.sf2'))[0, 3000])
