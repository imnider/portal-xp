# SPDX-License-Identifier: GPL-3.0-or-later
# MIDI check for the 3DS runtime (customScript): the synthesizer on the ARM processor, without
# sound, because the emulator has no DSP. Music from tests/midi/make-assets.rb. Result in
# sdmc:/portal-xp/test/midi.txt.
Dir.mkdir('sdmc:/portal-xp/test') unless Dir.exist?('sdmc:/portal-xp/test')
failed = []
count = 0
check = lambda do |name, ok, info|
  count += 1
  failed << name unless ok
  $stderr.puts("check #{name} #{ok ? 'ok' : 'FAILED'} (#{info.inspect})")
end
begin
  r = PortalXPProfile.play_midi('tone.mid', 'bank.sf2', 2)
  check.call('tone', r.is_a?(Array) && r[3].between?(1000, 32_000) && r[2] < 12, r)
  again = PortalXPProfile.play_midi('tone.mid', 'bank.sf2', 2)
  check.call('tone_again', again.is_a?(Array) && again[3] == r[3], again)
  none = PortalXPProfile.play_midi('midicheck.rb', 'bank.sf2', 1)
  check.call('not_midi', none.is_a?(String), none)
  Audio.bgm_play('tone.mid', 80, 100) # nothing to hear here, but it must not fail
  10.times { Graphics.update }
  Audio.bgm_stop
  check.call('bgm_play', true, nil)
rescue Exception => e
  failed << "#{e.class}: #{e.message}"
end
File.write('sdmc:/portal-xp/test/midi.txt', failed.empty? ? "PORTALXP_TEST midi PASS checks=#{count}\n" : "PORTALXP_TEST midi FAIL #{failed.join(', ')}\n")
exit
