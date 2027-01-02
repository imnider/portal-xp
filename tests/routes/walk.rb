# SPDX-License-Identifier: GPL-3.0-or-later
# scripts/px remote route walk [SECONDS]: continues the saved game of Essentials v21.1, then walks on three
# maps, through a door and opens the party screen. Positions are of its sample maps. Pictures and numbers go to console-results/.
$stdout.sync = true
seconds = (ARGV[2] || 15).to_i
dir = Time.now.strftime('console-results/%Y%m%d-%H%M%S-walk')
FileUtils.mkdir_p(dir)
remote = Remote.wait(10)
# A route that was cut short can leave a menu or a battle open
remote = remote.restart unless %w[title map].include?(remote.state['state'])
report = []
note = lambda do |text|
  puts text
  report << text
end
at = -> { remote.state.values_at('map', 'x', 'y') }
# A map that is not drawn makes its numbers worthless
seen = lambda do |name|
  black = remote.black
  next if black < 0.6 || remote.state['state'] != 'map'

  File.binwrite("#{dir}/black.png", remote.shot)
  raise "#{name}: #{(black * 100).round} % of the screen is black, see #{dir}/black.png\n#{remote.say('maps')}"
end
measure = lambda do |name, &block|
  seen.call(name)
  remote.say('mark')
  block.call
  stats = remote.say('stats') # before the picture, which takes time from the game
  seen.call(name)
  note.call("== #{name} (#{at.call.join(' ')})\n#{stats}")
  File.binwrite("#{dir}/#{name}.png", remote.shot)
end
# Waits for the end of a walk
walk = lambda do |request, limit = seconds|
  answer = remote.say(request)
  raise "#{request}: #{answer}" if answer.start_with?('no way', 'error', 'unknown')

  last = Time.now + limit
  sleep 0.3 while remote.state['walking'] == 'true' && Time.now < last
end
settle = lambda do
  last = Time.now + 10
  sleep 0.3
  sleep 0.2 while remote.state.values_at('state', 'running') != %w[map false] && Time.now < last
end

note.call(remote.ping)
start = Time.now
until (now = remote.state)['state'] == 'map'
  # A in a menu would use or give items, again and again
  raise "not on the way to a map: #{now}" unless %w[title message].include?(now['state'])
  raise "still not on a map: #{now}" if Time.now > start + 90

  remote.press('A', 80, pause: 0.5)
end
sleep 2
remote.say('free')
remote.say('calm')
note.call("on the map after #{(Time.now - start).round} s: #{remote.state}")
names = %w[Scene_Map#updateMaps Scene_Map#updateSpritesets Game_Player#update Game_Map#update Interpreter#update
           EventHandlers.trigger pbBattleOnStepTaken pbSEPlay pbBGMPlay Spriteset_Map#update TilemapRenderer#update
           PokemonMapFactory#setCurrentMap PokemonMapFactory#getMap]
note.call(remote.say("time #{names.join(' ')}"))
{ 'route' => [41, 18, 69], 'town' => [5, 20, 20], 'city' => [7, 20, 20] }.each do |name, place|
  remote.say("warp #{place.join(' ')}")
  sleep 2
  settle.call
  remote.say('free')
  note.call("#{name}: #{remote.say('roam')}")
  sleep 1
  measure.call(name) { walk.call('go far') }
end
# In and out through a door of the city, on foot
remote.say('warp 7 20 20')
sleep 2
settle.call
door = remote.say('doors').split.map { |d| d.match(/(\d+):(\d+),(\d+)>(\d+)/).captures.map(&:to_i) }
             .reject { |d| d[3] == 7 }.min_by { |_, x, y,| (x - 20).abs + (y - 20).abs }
note.call("door #{door}")
measure.call('door') do
  2.times do
    walk.call("enter #{door[0]}")
    settle.call
    back = remote.say('doors')[/(\d+):\d+,\d+>7/, 1] or raise "no way out of map #{at.call}"
    walk.call("enter #{back}")
    settle.call
  end
end
measure.call('party') do
  2.times do
    remote.press('X', 80, pause: 1)
    remote.press('A', 80, pause: 1.5)
    File.binwrite("#{dir}/party-open.png", remote.shot)
    4.times { remote.press('B', 80, pause: 0.6) if remote.state['state'] == 'menu' }
  end
end
note.call("end: #{remote.state}")
File.binwrite("#{dir}/stderr.txt", remote.get('mkxp-stderr.txt'))
File.write("#{dir}/report.txt", "#{report.join("\n")}\n")
puts dir
