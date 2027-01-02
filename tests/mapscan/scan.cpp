// SPDX-License-Identifier: GPL-3.0-or-later
// Prints what the engine's scanMap finds in each file: "TILESET NAME|NAME..." or "not a map". Then damages each file
// in many ways: the answer may be wrong, but it must stay inside the file (built with the address sanitizer).
#include <stdio.h>

#include <random>

#include "mapscan.h"

int main(int argc, char **argv) {
	std::mt19937 rnd(5);
	for (int i = 1; i < argc; i++) {
		std::vector<uint8_t> all;
		if (FILE *f = fopen(argv[i], "rb")) {
			for (int c; (c = fgetc(f)) != EOF;) all.push_back((uint8_t)c);
			fclose(f);
		}
		MapScan m;
		if (!scanMap(all.data(), all.size(), m)) puts("not a map");
		else {
			printf("%d ", m.tileset);
			for (size_t n = 0; n < m.characters.size(); n++) printf("%s%s", n ? "|" : "", m.characters[n].c_str());
			puts("");
		}
		for (int n = 0; n < 300 && !all.empty(); n++) {
			std::vector<uint8_t> bad(all.begin(), all.begin() + (n % 3 ? all.size() : rnd() % all.size()));
			for (int k = n % 3 * 2; k-- > 0;) bad[rnd() % bad.size()] = (uint8_t)rnd();
			bad.shrink_to_fit();
			scanMap(bad.data(), bad.size(), m);
		}
	}
}
