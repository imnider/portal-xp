# SPDX-License-Identifier: GPL-3.0-or-later
# Tests the remote control (scripts/container/remote.rb, engine/3ds/platform/remote3ds.cpp) against the app in the
# emulator, started by scripts/container/check.sh with the key in PX_TEST_KEY. Writes the result through it.
require_relative '../../scripts/container/remote'

ENV['PX_CONSOLE'] = '127.0.0.1'
KEY = ENV.fetch('PX_TEST_KEY')
results = []
check = lambda do |name, good, note = ''|
  results << "#{results.size + 1} #{name} #{good ? 'ok' : 'FAILED'} #{note}"
  puts results.last
end
refused = lambda do |&b|
  b.call
  false
rescue Remote::Refused, EOFError, SystemCallError
  true
end
connect = lambda do |key = KEY|
  last = Time.now + 120
  begin
    Remote.new(key: key)
  rescue SystemCallError, EOFError
    raise if Time.now > last

    sleep 1
    retry
  end
end

remote = connect.call
check.call('ping', remote.ping.include?('essentials'), remote.ping)
remote.close
check.call('wrong_key', refused.call { connect.call('0' * 64) })
remote = connect.call
last = Time.now + 120
sleep 1 until (remote.state['state'] rescue 'starting') == 'map' || Time.now > last
state = remote.state
check.call('state', state['state'] == 'map', state.inspect)

remote.say('warp 7 20 20')
sleep 3
remote.say('free')
before = remote.state
%w[RIGHT LEFT DOWN UP].each do |way|
  remote.press(way, 1500)
  break if remote.state.values_at('x', 'y') != before.values_at('x', 'y')
end
after = remote.state
check.call('walk', after.values_at('x', 'y') != before.values_at('x', 'y'), "#{before.values_at('map', 'x', 'y')} -> #{after.values_at('map', 'x', 'y')}")
sleep 0.5
at = remote.state.values_at('x', 'y')
sleep 0.5
check.call('keys_released', remote.state.values_at('x', 'y') == at)

png = remote.shot
size = png.byteslice(16, 8).unpack('NN')
colors = Zlib.inflate(png[/IDAT(.*)....\0\0\0\0IEND/mn, 1]).bytes.each_slice(997).map(&:first).uniq.size
check.call('picture', size == [400, 240] && colors > 10, "#{size}, #{colors} values")
File.binwrite('dist/checks/remote-shot.png', png)

data = Random.new(1).bytes(100_000)
remote.put('test/remote.bin', data)
check.call('file_both_ways', remote.get('test/remote.bin') == data)
outside = ['remote.key', 'REMOTE.KEY', './remote.key', 'remote.key.', '../boot.3dsx', 'sdmc:/Nintendo 3DS/x']
text = (data + 'x' * 500_000) * 2
remote.send_file('test/remote.bin', text)
check.call('file_compressed', remote.get('test/remote.bin') == text)
check.call('file_damaged', refused.call { remote.ask("PUTZ #{remote.card('test/bad.bin')} 2000", data[0, 2000]) } && refused.call { remote.get('test/bad.bin') })
check.call('forbidden_reads', outside.all? { |path| refused.call { remote.get(path) } })
remote.close
saves = ['saves/essentials/x', 'SAVES/essentials/x', './saves/essentials/x', '/saves/essentials/x']
check.call('forbidden_saves', saves.all? { |path| refused.call { connect.call.put(path, 'x') } })
remote = connect.call
remote.say('mark')
sleep 2
stats = remote.say('stats')
check.call('stats', stats.start_with?('frames '), stats.lines.first.to_s.chomp)
check.call('restart_refused', refused.call { remote.ask('RESTART sdmc:/portal-xp/remote/none.3dsx') })
good = results.none? { |l| l.include?('FAILED') }
remote.put('test/remote.txt', "PORTALXP_TEST remote #{good ? 'PASS' : 'FAIL'} checks=#{results.size}\n#{results.join("\n")}\n")
remote.ask('QUIT')
