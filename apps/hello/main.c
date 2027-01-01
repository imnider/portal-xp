// SPDX-License-Identifier: GPL-3.0-or-later
// Toolchain test for Portal XP (derived from michvllni/rmxp3ds): shows a text console on the top
// screen and reports a test result.
//
// Self-reporting test mode, shared with the engine checks: after RESULT_FRAME frames it writes one
// result line to sdmc:/portal-xp/test/hello.txt and shows it on the top screen. The app then waits
// for START, or, when sdmc:/portal-xp/test/autoexit exists (unattended runs), exits AUTOEXIT_DELAY
// frames later (time for a screenshot of the final state).
//
// It never connects back to a 3dslink host: libctru's connect blocks, so a PC that does not answer
// left the console on a black screen that ignored HOME.
#include <3ds.h>
#include <stdio.h>
#include <sys/stat.h>
#include <unistd.h>

#define RESULT_FRAME 60
#define AUTOEXIT_DELAY 180

// Writes the test result line to sdmc:/portal-xp/test/hello.txt. Returns 0 on success.
static int write_result(const char *line) {
	mkdir("sdmc:/portal-xp", 0777);
	mkdir("sdmc:/portal-xp/test", 0777);
	FILE *f = fopen("sdmc:/portal-xp/test/hello.txt", "w");
	if (f == NULL) return -1;
	int ok = fputs(line, f) >= 0;
	return (fclose(f) == 0 && ok) ? 0 : -1;
}

int main(void) {
	gfxInitDefault();
	PrintConsole top;
	consoleInit(GFX_TOP, &top);

	bool is_new3ds = false;
	APT_CheckNew3DS(&is_new3ds);
	printf("\x1b[2;2HPortal XP hello\n");
	printf("\x1b[4;2Hmodel: %s\n", is_new3ds ? "New 3DS" : "Old 3DS");
	printf("\x1b[6;2HPress START to exit.\n");

	bool autoexit = access("sdmc:/portal-xp/test/autoexit", F_OK) == 0;
	u32 frame = 0;
	bool reported = false;
	while (aptMainLoop()) {
		hidScanInput();
		if (hidKeysDown() & KEY_START) break;

		if (!reported && ++frame >= RESULT_FRAME) {
			char line[96];
			snprintf(line, sizeof line, "PORTALXP_TEST hello PASS frames=%lu new3ds=%d\n",
			         (unsigned long)frame, is_new3ds ? 1 : 0);
			int werr = write_result(line);
			printf("\x1b[8;2H%s", line);
			printf("\x1b[9;2Hresult file: %s\n", werr == 0 ? "written" : "FAILED");
			reported = true;
		} else if (reported && autoexit && ++frame >= RESULT_FRAME + AUTOEXIT_DELAY) {
			break;
		}

		gfxFlushBuffers();
		gfxSwapBuffers();
		gspWaitForVBlank();
	}

	gfxExit();
	return 0;
}
