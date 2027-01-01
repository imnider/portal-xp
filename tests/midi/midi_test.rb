# SPDX-License-Identifier: GPL-3.0-or-later
# The engine's MIDI player on the PC, with synthetic music: midi_test.rb RENDER ASSETS_DIR
require 'minitest/autorun'
require 'open3'

RENDER, ASSETS = ARGV.shift(2)

class MidiTest < Minitest::Test
  RATE = 32_728

  def play(song, bank = 'bank.sf2')
    out, st = Open3.capture2e(RENDER, File.join(ASSETS, bank), File.join(ASSETS, song))
    refute_match(/runtime error|AddressSanitizer/, out)
    [out.scan(/(\w+)=(-?\d+)/).to_h { |k, v| [k.to_sym, v.to_i] }, st.success?, out]
  end

  def test_tone_length_pitch_and_loop
    r, ok, out = play('tone.mid')
    assert ok, out
    assert_equal RATE * 2, r[:length]
    assert_equal RATE / 2, r[:loop]
    assert_in_delta 440, r[:crossings], 4 # one second of A4
    assert_operator r[:peak], :>, 1000
    assert_equal 0, r[:clipped]
    assert_operator r[:first], :<, 64
  end

  def test_only_the_samples_of_the_song_are_loaded
    r, = play('tone.mid')
    assert_operator r[:kib], :<, 12 # the bank has 300
  end

  def test_drums_use_their_own_bank
    r, ok, out = play('drums.mid')
    assert ok, out
    assert_operator r[:rms], :>, 50
    assert_operator r[:kib], :<, 5
  end

  def test_many_notes_are_limited
    r, ok, out = play('dense.mid')
    assert ok, out
    assert_equal 40, r[:voices]
  end

  def test_going_back_sounds_the_same
    assert_equal 0, play('tone.mid').first[:repeat_diff]
  end

  def test_broken_files_are_refused_or_cut
    assert_match(/not a MIDI file/, play('text.mid').last)
    assert_match(/no sound bank/, play('tone.mid', 'cut.sf2').last)
    assert_match(/no sound bank/, play('tone.mid', 'nothing.sf2').last)
    play('cut.mid')
  end
end
