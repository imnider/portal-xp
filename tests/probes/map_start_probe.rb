# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP probe: a new game of Essentials v21 that starts on a map at once, without title and introduction.
module PortalXPMapStart
  module IntroHook
    def main(*)
      Game.start_new
      $map_factory.setup(7)
      $game_player.moveto(20, 20)
      $game_player.refresh
      pbMapInterpreter.clear
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_Intro'

    tp.disable
    tp.self.prepend(IntroHook)
  end.enable
end
