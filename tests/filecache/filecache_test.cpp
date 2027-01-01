// SPDX-License-Identifier: GPL-3.0-or-later
// Tests the engine's FileCache on the PC: what it gives back must be right also after the program ended
// in the middle of writing, or something else damaged its files. Usage: filecache_test OUT_DIR
#include <stdio.h>
#include <unistd.h>

#include <random>

#include "filecache.h"

static int failed = 0, checks = 0;
#define CHECK(what) \
	do { \
		checks++; \
		if (!(what)) printf("FAIL line %d: %s\n", __LINE__, #what), failed++; \
	} while (0)

static std::mt19937 rnd(3);

static FileCache::Bytes some(size_t size) {
	auto b = std::make_shared<std::vector<uint8_t>>(size);
	for (uint8_t &v : *b) v = (uint8_t)rnd();
	return b;
}
static bool same(const FileCache::Bytes &a, const FileCache::Bytes &b) { return a && b && *a == *b; }
static void writeEverything(FileCache &c) {
	while (c.step()) {}
}
static std::vector<uint8_t> contents(const std::string &name) {
	std::vector<uint8_t> all;
	if (FILE *f = fopen(name.c_str(), "rb")) {
		for (int v; (v = fgetc(f)) != EOF;) all.push_back((uint8_t)v);
		fclose(f);
	}
	return all;
}
static void replace(const std::string &name, const std::vector<uint8_t> &all) {
	FILE *f = fopen(name.c_str(), "wb");
	if (!all.empty()) fwrite(all.data(), 1, all.size(), f);
	fclose(f);
}

int main(int argc, char **argv) {
	const std::string base = std::string(argc > 1 ? argv[1] : ".") + "/cache", pak = base + ".pak", idx = base + ".idx";
	unlink(pak.c_str());
	unlink(idx.c_str());

	std::vector<std::pair<std::string, FileCache::Bytes>> files;
	for (int i = 0; i < 30; i++) files.emplace_back("graphics/characters/npc " + std::to_string(i) + ".png", some(1 + rnd() % 60000));
	{
		FileCache c;
		CHECK(!c.get("x"));
		CHECK(c.open(base));
		CHECK(!c.step());
		for (auto &f : files) c.add(f.first, f.second);
		CHECK(same(c.get(files[3].first), files[3].second)); // still waiting
		writeEverything(c);
		CHECK(!c.waiting());
		for (auto &f : files) CHECK(same(c.get(f.first), f.second));
		c.add("large", some(FileCache::MAX_FILE + 1));
		c.add("empty", some(0));
		CHECK(!c.waiting());
		for (int i = 0; i < 8; i++) c.add("much " + std::to_string(i), some(400 * 1024));
		CHECK(c.get("much 0") && !c.get("much 7")); // too many waiting
		c.forget("much 0");
		CHECK(!c.get("much 0"));
	} // the rest is never written
	{
		FileCache c;
		CHECK(c.open(base));
		CHECK(!c.get(files[0].first)); // the game's folder was not read yet
		for (auto &f : files) c.seen(f.first, f.second->size());
		for (auto &f : files) CHECK(same(c.get(f.first), f.second));
		c.seen(files[1].first, files[1].second->size() + 1); // another version
		CHECK(!c.get(files[1].first));
		files[1].second = some(100);
		c.add(files[1].first, files[1].second);
		writeEverything(c);
	}
	{
		FileCache c;
		CHECK(c.open(base));
		for (auto &f : files) c.seen(f.first, f.second->size());
		for (auto &f : files) CHECK(same(c.get(f.first), f.second)); // the newer of two copies
	}
	// Cut or damaged at any place: right or absent, and it goes on working
	const std::vector<uint8_t> goodPak = contents(pak), goodIdx = contents(idx);
	for (int n = 0; n < 400; n++) {
		std::vector<uint8_t> p = goodPak, i = goodIdx;
		switch (n % 4) {
		case 0: i.resize(rnd() % i.size()); break;
		case 1: p.resize(rnd() % p.size()); break;
		case 2: i[rnd() % i.size()] ^= (uint8_t)(1 + rnd() % 255); break;
		case 3: p[rnd() % p.size()] ^= (uint8_t)(1 + rnd() % 255); break;
		}
		replace(pak, p);
		replace(idx, i);
		for (int pass = 0; pass < 2; pass++) {
			FileCache c;
			CHECK(c.open(base));
			int missing = 0;
			for (auto &f : files) {
				c.seen(f.first, f.second->size());
				const FileCache::Bytes got = c.get(f.first);
				if (!got) {
					missing++;
					c.add(f.first, f.second);
				} else if (!same(got, f.second)) {
					CHECK(!"wrong contents");
				}
			}
			writeEverything(c);
			if (pass) CHECK(!missing);
		}
	}
	unlink(pak.c_str());
	unlink(idx.c_str());
	printf("PORTALXP_TEST filecache %s checks=%d\n", failed ? "FAIL" : "PASS", checks);
	return failed ? 1 : 0;
}
