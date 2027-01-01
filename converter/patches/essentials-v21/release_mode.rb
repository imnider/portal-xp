# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: turns developer mode off. Essentials' development kit
# sets $DEBUG at the top of its last script, which starts the PBS compiler (minutes on the console,
# and it deletes the compiled data first) and skips the title screen. Released games don't set it.
# Scene_DebugIntro is the first class defined after that line and before the game starts.
module PortalXP
  RELEASE_MODE_TRACE = TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'Scene_DebugIntro'

    $DEBUG = false
    RELEASE_MODE_TRACE.disable
  end
end

PortalXP::RELEASE_MODE_TRACE.enable
