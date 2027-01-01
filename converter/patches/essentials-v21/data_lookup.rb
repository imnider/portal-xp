# SPDX-License-Identifier: GPL-3.0-or-later
# Portal XP patch for Pokémon Essentials v21: finds game data with one lookup.
# GameData::Species.get(:PIDGEY) and the like first check the kind of their argument, which makes a hash,
# three arrays and a dozen calls each time. Maps and battles do it constantly: the terrain under every
# character, moves, types. Here the data is looked up first; whatever is not found that way (names as
# text, the data itself, mistakes) goes through the game's own method, with its checks and errors.
module PortalXP
  module DataLookup
    def get(other, *) = (self::DATA[other] unless other.nil?) || super
    def try_get(other, *) = (self::DATA[other] unless other.nil?) || super
    def exists?(other, *) = (!other.nil? && !self::DATA[other].nil?) || super
  end

  waiting = %w[GameData::ClassMethods GameData::ClassMethodsSymbols GameData::ClassMethodsIDNumbers GameData::TerrainTag]
  TracePoint.new(:end) do |tp|
    next unless tp.self.is_a?(Module) && waiting.delete(tp.self.name)

    # TerrainTag has its own try_get
    (tp.self.is_a?(Class) ? tp.self.singleton_class : tp.self).prepend(DataLookup)
    tp.disable if waiting.empty?
  end.enable
end
