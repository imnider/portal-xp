// SPDX-License-Identifier: GPL-3.0-or-later
// Reads PNG files with the engine's PngReader and compares them with the pixels they were made from
// (FILE.rgba next to each). Then damages every file in many ways: the reader may refuse or give wrong
// pixels, but must stay inside its memory (built with the address sanitizer). See png_test.rb.
#include <stdio.h>
#include <string.h>

#include <algorithm>
#include <random>
#include <string>
#include <vector>

#include "pngreader.h"

typedef std::vector<uint8_t> Bytes;

static Bytes contents(const std::string &name) {
	Bytes all;
	FILE *f = fopen(name.c_str(), "rb");
	if (!f) return all;
	uint8_t part[4096];
	for (size_t n; (n = fread(part, 1, sizeof part, f)) > 0;) all.insert(all.end(), part, part + n);
	fclose(f);
	return all;
}

struct Source {
	const Bytes &data;
	size_t at;
};
static size_t take(void *from, void *to, size_t size) {
	Source &s = *static_cast<Source *>(from);
	const size_t n = std::min(size, s.data.size() - s.at);
	if (n) memcpy(to, s.data.data() + s.at, n);
	s.at += n;
	return n;
}

enum Result { LEFT, DAMAGED, READ };

static Result decode(const Bytes &file, int step, std::vector<uint32_t> &pixels) {
	Source source = {file, 0};
	PngReader reader(take, &source);
	if (!reader.open()) return LEFT;
	// a damaged size may ask for gigabytes: only the rows that matter here
	const int h = std::min(reader.height(), 2000);
	std::vector<uint32_t> part((size_t)reader.width() * step);
	pixels.clear();
	for (int y = 0; y < h; y += step) {
		const int n = std::min(step, h - y);
		if (!reader.rows(n, part.data())) return DAMAGED;
		pixels.insert(pixels.end(), part.begin(), part.begin() + (size_t)reader.width() * n);
	}
	return READ;
}

int main(int argc, char **argv) {
	int bad = 0, read = 0, left = 0, damaged = 0;
	std::mt19937 random(1);
	std::vector<uint32_t> pixels;
	for (int i = 1; i < argc; i++) {
		const std::string name = argv[i];
		const Bytes file = contents(name), expected = contents(name + ".rgba");
		const bool wanted = !expected.empty();
		for (int step : {32, 1, 7}) {
			const Result r = decode(file, step, pixels);
			const bool good = wanted ? r == READ && pixels.size() * 4 == expected.size() && !memcmp(pixels.data(), expected.data(), expected.size()) : r == LEFT;
			if (!good) {
				printf("FAIL %s, %d rows at a time: result %d\n", name.c_str(), step, (int)r);
				bad++;
			}
		}
		(wanted ? read : left)++;
		for (int n = 0; n < 200; n++) {
			Bytes broken = file;
			if (n % 4 == 0) broken.resize(random() % broken.size());
			else
				for (int k = n % 4; k > 0; k--) broken[random() % broken.size()] = (uint8_t)random();
			decode(broken, 32, pixels);
			damaged++;
		}
	}
	printf("PORTALXP_TEST png %s read %d, left to libpng %d, damaged %d\n", bad ? "FAIL" : "PASS", read, left, damaged);
	return bad ? 1 : 0;
}
