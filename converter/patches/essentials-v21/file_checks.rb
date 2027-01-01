# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: knows that an image exists without opening it.
# pbResolveBitmap opens the file of each image and reads one byte, also when the image itself is already
# in memory. On the SD card that takes about 40 ms, and moving the cursor in the party screen does it
# six times. The engine answers FileTest.exist? for graphics and audio from memory. (The cost on the
# console is deduced from the play sessions: 250 ms for six images that were all in memory.)
module PortalXP
  module FileChecks
    private

    # Callers only look at whether there is a character
    def pbGetFileChar(file)
      return 'x' if file.start_with?('Graphics/', 'Audio/') && !file.end_with?('/') && FileTest.exist?(file)

      super
    end
  end
end
Object.prepend(PortalXP::FileChecks)
