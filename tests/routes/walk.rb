# SPDX-License-Identifier: GPL-3.0-or-later
# scripts/px remote route walk [SECONDS]: continues the saved game of Essentials v21.1, then measures maps, a
# door and the party screen. Positions are of its sample maps. Pictures and numbers go to console-results/.
seconds = (ARGV[2] || 15).to_i
dir = Time.now.strftime('console-results/%Y%m%d-%H%M%S-walk')
FileUtils.mkdir_p(dir)
remote = Remote.wait(10)
report = []
note = lambda do |text|
  puts text
  report << text
end
at = -> { remote.state.values_at('map', 'x', 'y') }
measure = lambda do |name, &block|
  remote.say('mark')
  block.call
  note.call("== #{name} (#{at.call.join(' ')})\n#{remote.say('stats')}")
  File.binwrite("#{dir}/#{name}.png", remote.shot)
end
# Walks for a time, turning where the way is blocked
walk = lambda do |time, random|
  last = Time.now + time
  way = 'UP'
  while Time.now < last
    before = at.call
    remote.hold("B+#{way}", 1500)
    sleep 1.2
    way = (%w[UP DOWN LEFT RIGHT] - [way]).sample(random: random) if at.call == before || random.rand < 0.15
  end
  remote.hold('NONE', 0)
end

note.call(remote.ping)
start = Time.now
until remote.state['state'] == 'map'
  raise "still not on a map: #{remote.state}" if Time.now > start + 90

  remote.press('A', 80, pause: 0.5)
end
sleep 2
remote.say('free')
remote.say('calm')
note.call("on the map after #{(Time.now - start).round} s: #{remote.state}")
{ 'route' => [41, 18, 69], 'town' => [5, 20, 20], 'city' => [7, 20, 20] }.each do |name, place|
  remote.say("warp #{place.join(' ')}")
  sleep 3
  remote.say('free')
  measure.call(name) { walk.call(seconds, Random.new(7)) }
end
measure.call('maps') do
  2.times do
    remote.say('warp 3 5 5')
    sleep 2
    remote.say('warp 7 20 20')
    sleep 2
  end
end
measure.call('party') do
  2.times do
    remote.press('B', 80, pause: 1)
    remote.press('A', 80, pause: 1.5)
    4.times { remote.press('B', 80, pause: 0.6) if remote.state['state'] == 'menu' }
  end
end
note.call("end: #{remote.state}")
File.binwrite("#{dir}/stderr.txt", remote.get('mkxp-stderr.txt'))
File.write("#{dir}/report.txt", "#{report.join("\n")}\n")
puts dir
