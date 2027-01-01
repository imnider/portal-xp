// SPDX-License-Identifier: GPL-3.0-or-later
// Plays a MIDI file with the engine's synthesizer on the PC: render BANK SONG [OUT.wav]
// Prints what the test checks: length, loop, memory, loudness, and what happens around the end.
#include <chrono>
#include <cmath>
#include <cstdio>
#include <vector>

#include "midisynth.h"

static std::vector<char> slurp(const char *path) {
	std::vector<char> d;
	if (FILE *f = fopen(path, "rb")) {
		char buf[4096];
		for (size_t n; (n = fread(buf, 1, sizeof buf, f)) > 0;) d.insert(d.end(), buf, buf + n);
		fclose(f);
	}
	return d;
}

int main(int argc, char **argv) {
	if (argc < 3) return 2;
	const int RATE = 32728;
	std::vector<char> data = slurp(argv[2]);
	std::string error;
	MidiSong *s = MidiSong::open(data.data(), data.size(), {"missing.sf2", argv[1]}, RATE, error);
	if (!s) {
		printf("error=%s\n", error.c_str());
		return 1;
	}
	std::vector<int16_t> pcm(size_t(s->length + RATE * 5) * 2);
	long total = 0;
	int voices = 0;
	auto t0 = std::chrono::steady_clock::now();
	for (long n; (n = s->read(&pcm[total * 2], 1024)) > 0;) {
		total += n;
		voices = std::max(voices, s->voices());
	}
	double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
	double sum = 0;
	int peak = 0;
	long clipped = 0, first = -1, crossings = 0;
	for (long i = 0; i < total * 2; ++i) {
		int v = std::abs((int)pcm[i]);
		sum += double(v) * v;
		peak = std::max(peak, v);
		clipped += v >= 32767;
		if (v > 50 && first < 0) first = i / 2;
		if (i >= 2 && !(i & 1)) crossings += pcm[i - 2] < 0 && pcm[i] >= 0;
	}
	// The same second again after a jump back: it must sound the same once old notes are gone.
	s->seek(0);
	std::vector<int16_t> again(RATE * 2);
	s->read(again.data(), RATE);
	double diff = 0;
	for (size_t i = 0; i < again.size() && i < (size_t)total * 2; ++i) diff = std::max(diff, std::fabs(double(again[i]) - pcm[i]));
	printf("length=%lld loop=%lld total=%ld first=%ld voices=%d kib=%zu rms=%.0f peak=%d clipped=%ld crossings=%ld repeat_diff=%.0f ms=%.0f\n",
	       (long long)s->length, (long long)s->loopStart, total, first, voices, s->sampleBytes / 1024, std::sqrt(sum / (total * 2 + 1)),
	       peak, clipped, crossings, diff, ms);
	if (argc > 3)
		if (FILE *f = fopen(argv[3], "wb")) {
			uint32_t bytes = total * 4, h[11] = {0x46464952, bytes + 36, 0x45564157, 0x20746d66, 16, 0x00020001, RATE, RATE * 4, 0x00100004, 0x61746164, bytes};
			fwrite(h, 4, 11, f);
			fwrite(pcm.data(), 4, total, f);
			fclose(f);
		}
	delete s;
	return 0;
}
