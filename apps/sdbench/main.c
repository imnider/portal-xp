// SPDX-License-Identifier: GPL-3.0-or-later
// Measures the SD card with the files of the first game in sdmc:/portal-xp/games: what opening a file
// costs by folder, reading one that is already open, and what a second thread changes. Only a console gives useful
// numbers. Writes sdmc:/portal-xp/test/sdbench.txt; its temporary file is deleted at the end.
#include <3ds.h>
#include <dirent.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define TEST_DIR "sdmc:/portal-xp/test"
#define PACK TEST_DIR "/sdbench.bin"
#define PACK_BYTES (4 * 1024 * 1024)
#define PART_BYTES (32 * 1024)
#define SAMPLES 16
#define NAMES 1024

static FILE *report;
static char game[300], names[NAMES][96];
static u8 buffer[PART_BYTES];

static void note(const char *format, ...) {
	char line[200];
	va_list args;
	va_start(args, format);
	vsnprintf(line, sizeof line, format, args);
	va_end(args);
	printf("%s\n", line);
	if (report) fprintf(report, "%s\n", line);
	gfxFlushBuffers();
	gfxSwapBuffers();
	gspWaitForVBlank();
}

static double ms_since(u64 start) { return (double)(svcGetSystemTick() - start) / (SYSCLOCK_ARM11 / 1000.0); }

typedef struct {
	double sum, worst;
	int n;
} Times;
static void add(Times *t, double ms) {
	t->sum += ms;
	t->n++;
	if (ms > t->worst) t->worst = ms;
}
static double average(const Times *t) { return t->n ? t->sum / t->n : 0; }

// Names of the files in a folder; also times listing it.
static int list(const char *dir, double *ms) {
	const u64 start = svcGetSystemTick();
	int n = 0;
	DIR *d = opendir(dir);
	struct dirent *e;
	while (d && (e = readdir(d)) != NULL)
		if (strrchr(e->d_name, '.') && e->d_name[0] != '.' && strlen(e->d_name) < sizeof names[0] && n < NAMES) strcpy(names[n++], e->d_name);
	if (d) closedir(d);
	*ms = ms_since(start);
	return n;
}

static void folder(const char *name) {
	char dir[400], path[520];
	double listing;
	snprintf(dir, sizeof dir, "%s/%s", game, name);
	const int n = list(dir, &listing);
	if (!n) return;
	Times open = {0}, size = {0}, part = {0}, rest = {0}, shut = {0}, again = {0}, direct = {0}, missing = {0};
	for (int i = 0; i < SAMPLES && i < n; i++) {
		snprintf(path, sizeof path, "%s/%s", dir, names[(long)i * n / SAMPLES % n]);
		u64 t = svcGetSystemTick();
		FILE *f = fopen(path, "rb");
		add(&open, ms_since(t));
		if (!f) continue;
		setvbuf(f, NULL, _IONBF, 0);
		struct stat st;
		t = svcGetSystemTick();
		fstat(fileno(f), &st);
		add(&size, ms_since(t));
		t = svcGetSystemTick();
		size_t got = fread(buffer, 1, sizeof buffer, f);
		add(&part, ms_since(t));
		t = svcGetSystemTick();
		while (got == sizeof buffer) got = fread(buffer, 1, sizeof buffer, f);
		add(&rest, ms_since(t));
		t = svcGetSystemTick();
		fclose(f);
		add(&shut, ms_since(t));
		t = svcGetSystemTick();
		f = fopen(path, "rb");
		add(&again, ms_since(t));
		if (f) fclose(f);

		Handle h;
		t = svcGetSystemTick();
		const Result r = FSUSER_OpenFileDirectly(&h, ARCHIVE_SDMC, fsMakePath(PATH_EMPTY, ""), fsMakePath(PATH_ASCII, path + strlen("sdmc:")), FS_OPEN_READ, 0);
		add(&direct, ms_since(t));
		if (R_SUCCEEDED(r)) FSFILE_Close(h);
		strcat(path, "x");
		t = svcGetSystemTick();
		f = fopen(path, "rb");
		add(&missing, ms_since(t));
		if (f) fclose(f);
	}
	note("%s: %d files, listed in %.0f ms", name, n, listing);
	note(" open %.1f (worst %.1f) again %.1f direct %.1f missing %.1f", average(&open), open.worst, average(&again), average(&direct), average(&missing));
	note(" size %.1f first 32K %.1f rest %.1f close %.1f", average(&size), average(&part), average(&rest), average(&shut));
}

// Reads parts of the open file in no order
static void parts(FILE *f, const char *when) {
	static const int SIZES[] = {2048, 8192, 32768};
	unsigned at = 12345;
	double ms[3];
	Times all = {0};
	for (int s = 0; s < 3; s++) {
		Times t = {0};
		for (int i = 0; i < 40; i++) {
			at = at * 1103515245u + 12345u;
			const u64 start = svcGetSystemTick();
			fseek(f, (at >> 8) % (PACK_BYTES - PART_BYTES), SEEK_SET);
			fread(buffer, 1, SIZES[s], f);
			add(&t, ms_since(start));
			if (ms_since(start) > all.worst) all.worst = ms_since(start);
		}
		ms[s] = average(&t);
	}
	note("parts of an open file, %s:", when);
	note(" 2K %.1f, 8K %.1f, 32K %.1f ms (worst %.1f)", ms[0], ms[1], ms[2], all.worst);
}

typedef enum { OPENING, WRITING } Work;
static volatile bool stop;
static Work work;
static Times background;
static void worker(void *arg) {
	(void)arg;
	static u8 own[PART_BYTES];
	char path[520];
	FILE *out = work == WRITING ? fopen(PACK "2", "wb") : NULL;
	for (int i = 0; !stop; i++) {
		const u64 start = svcGetSystemTick();
		if (work == WRITING) {
			if (out) fwrite(own, 1, sizeof own, out), fflush(out);
			if (i % 64 == 63) rewind(out);
		} else {
			snprintf(path, sizeof path, "%s/Graphics/Pokemon/Front/%s", game, names[i * 7 % NAMES]);
			FILE *f = names[i * 7 % NAMES][0] ? fopen(path, "rb") : NULL;
			if (f) fclose(f);
			else continue;
		}
		add(&background, ms_since(start));
		svcSleepThread(1000000);
	}
	if (out) fclose(out);
}

static void with_worker(FILE *f, Work w, const char *when) {
	char path[700], dir[400];
	double ms;
	snprintf(dir, sizeof dir, "%s/Graphics/Pokemon/Front", game);
	memset(names, 0, sizeof names);
	list(dir, &ms);
	work = w;
	stop = false;
	memset(&background, 0, sizeof background);
	s32 priority = 0x30;
	svcGetThreadPriority(&priority, CUR_THREAD_HANDLE);
	Thread t = threadCreate(worker, NULL, 16 * 1024, priority + 4, 2, false);
	if (!t) {
		note("no thread on core 2");
		return;
	}
	parts(f, when);
	Times open = {0};
	snprintf(dir, sizeof dir, "%s/Graphics/Characters", game);
	for (int i = 0; i < 1; i++) {
		DIR *d = opendir(dir);
		struct dirent *e;
		while (d && open.n < SAMPLES && (e = readdir(d)) != NULL) {
			if (!strchr(e->d_name, '.')) continue;
			snprintf(path, sizeof path, "%s/%s", dir, e->d_name);
			const u64 start = svcGetSystemTick();
			FILE *q = fopen(path, "rb");
			add(&open, ms_since(start));
			if (q) fclose(q);
		}
		if (d) closedir(d);
	}
	stop = true;
	threadJoin(t, U64_MAX);
	threadFree(t);
	note(" meanwhile: opening %.1f ms, the thread %.1f ms x %d", average(&open), average(&background), background.n);
}

static void measure(void) {
	DIR *d = opendir("sdmc:/portal-xp/games");
	struct dirent *e;
	while (d && !game[0] && (e = readdir(d)) != NULL)
		if (e->d_name[0] != '.') snprintf(game, sizeof game, "sdmc:/portal-xp/games/%s", e->d_name);
	if (d) closedir(d);
	if (!game[0]) {
		note("no game in sdmc:/portal-xp/games");
		return;
	}
	static const char *const FOLDERS[] = {"Graphics/Autotiles", "Graphics/Animations", "Graphics/Characters", "Graphics/Pokemon/Icons", "Graphics/Pokemon/Front", "Audio/SE"};
	for (size_t i = 0; i < sizeof FOLDERS / sizeof *FOLDERS; i++) folder(FOLDERS[i]);

	FILE *f = fopen(PACK, "wb");
	if (!f) {
		note("cannot write " PACK);
		return;
	}
	Times write = {0};
	setvbuf(f, NULL, _IONBF, 0);
	for (int i = 0; i < PACK_BYTES / PART_BYTES; i++) {
		const u64 start = svcGetSystemTick();
		fwrite(buffer, 1, sizeof buffer, f);
		add(&write, ms_since(start));
	}
	fclose(f);
	note("writing 32K at a time: %.1f ms (worst %.1f)", average(&write), write.worst);
	f = fopen(PACK, "rb");
	if (f) {
		setvbuf(f, NULL, _IONBF, 0);
		parts(f, "alone");
		with_worker(f, OPENING, "a thread opens files");
		with_worker(f, WRITING, "a thread writes");
		fclose(f);
	}
	remove(PACK);
	remove(PACK "2");
}

int main(void) {
	gfxInitDefault();
	consoleInit(GFX_TOP, NULL);
	osSetSpeedupEnable(true);
	mkdir("sdmc:/portal-xp", 0777);
	mkdir(TEST_DIR, 0777);
	report = fopen(TEST_DIR "/sdbench.tmp", "w");
	note("Measuring the SD card, about a minute...");
	measure();
	note("PORTALXP_TEST sdbench %s", game[0] ? "PASS" : "FAIL");
	if (report) fclose(report);
	report = NULL;
	remove(TEST_DIR "/sdbench.txt");
	rename(TEST_DIR "/sdbench.tmp", TEST_DIR "/sdbench.txt"); // whole from the start, for whoever waits for it
	printf("\nDone. Press START to exit.\n");
	const bool autoexit = access(TEST_DIR "/autoexit", F_OK) == 0;
	for (int frame = 0; aptMainLoop() && !(autoexit && frame > 180); frame++) {
		hidScanInput();
		if (hidKeysDown() & KEY_START) break;
		gfxFlushBuffers();
		gfxSwapBuffers();
		gspWaitForVBlank();
	}
	gfxExit();
	return 0;
}
