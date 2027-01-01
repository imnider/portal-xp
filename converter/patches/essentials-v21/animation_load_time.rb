# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: shows attack animations whole. PBAnimationPlayerX starts
# its clock and then loads the image in the first update. On the console that takes up to more than a
# second, about as long as the animation, so most of it was skipped. Here the clock starts when the image
# is ready.
module PortalXP
  module AnimationLoadTime
    def update
      return super if @animbitmap && !@animbitmap.disposed?

      before = System.uptime
      super
      @timer_start += System.uptime - before if @timer_start && @animbitmap
    end
  end

  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Class) && tp.self.name == 'PBAnimationPlayerX'

    tp.disable
    tp.self.prepend(AnimationLoadTime)
  end.enable
end
