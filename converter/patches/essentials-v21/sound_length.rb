# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: how long a sound is, from the file in memory. When a Pokémon faints the
# game opens its cry to measure it. On the SD card that took 106 ms, although the cry had just been played.
module PortalXP
  module SoundLength
    # Seconds. Nil for what is not a single Vorbis stream.
    def self.ogg(data)
      return unless data.start_with?('OggS') && data.bytesize > 64

      packet = 27 + data.getbyte(26)
      return unless data.byteslice(packet, 7) == "\x01vorbis".b

      rate = data.byteslice(packet + 12, 4).unpack1('V')
      last = data.rindex('OggS'.b)
      return unless rate.positive? && data.bytesize >= last + 27 && data.byteslice(last + 14, 4) == data.byteslice(14, 4)

      data.byteslice(last + 6, 8).unpack1('Q<').to_f / rate
    end

    private

    def getPlayTime2(filename)
      if filename.start_with?('Audio/') && filename.downcase.end_with?('.ogg')
        seconds = begin
          SoundLength.ogg(load_data(filename, true))
        rescue StandardError
          nil # the game measures it itself
        end
        return seconds if seconds
      end
      super
    end
  end
end
Object.prepend(PortalXP::SoundLength)
