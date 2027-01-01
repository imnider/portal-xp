# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 3, stability and speed · **Branch:** `feat/midi` on top of `feat/faster-images`; engine `feat/midi` on top of `perf/image-loading`

## Now
Phase 2 is done. Eighth play session (17 minutes): no crash, nothing black, Focus Energy used twice. Textures
on the map went back to 8 to 12 MB, or 17 to 22 with more maps around. The heap once had no block of 1 MB and
continued in linear memory. How memory is handled: [MEMORY.md](MEMORY.md).

## Next
1. **Loading images got slower** with engine 43d56ff2: 28 images at a battle start went from about 2.3 to
   3.9 s ([PERFORMANCE.md](PERFORMANCE.md)). Suspect: asking for the free heap (`mallinfo`) for every 32 rows,
   1.2 ms each in the emulator. Now once or twice per image, on the SD card, not confirmed on the console.
   `session-log.txt` has a line `png files so far` with the time of each step.
2. **MIDI music** (33 files of Essentials) is played by the engine with the game's sound bank, on the
   audio thread. All songs tried on the PC, a synthetic one in the emulator (`check midi`), which has no
   sound. To measure on the console: the line `midi so far` in `session-log.txt` (time to open a song,
   milliseconds of the core per second of music), and how it sounds. Games without a bank stay without
   MIDI: a free one for the app is still to be chosen.
3. The rest of phase 3: the slow moments in [PERFORMANCE.md](PERFORMANCE.md), then 500 ms garbage
   collections, about 200 ms per message (cause unknown) and native sprite updates.
4. Not tried with any game but Essentials v21.1 yet. The patches in `converter/patches/` are for v21.

## Known facts
- Test console: New 2DS XL, always the same one. ftpd is installed.
- ftpd drops connections now and then, and lists large directories very slowly. `push` retries and keeps
  a list of verified files on the card.
- Essentials v21.1 is in `games/essentials-v21.1` on the owner's PC (7,673 files, not encrypted).
- v21 moves characters by elapsed time, so the converter sets `fixedFramerate` to 60. In the
  emulator a tile takes 0.105 s, 0.100 intended; the owner finds the speed normal on the console.
- The Essentials kit sets `$DEBUG = true` in its Main script; the `release_mode` patch turns it off.
  A fresh kit has no compiled data (`Data/*.dat`), and the converter refuses it with an explanation.

## Waiting for the owner
A play session of about 5 minutes with four or five battles, to compare the time of a battle start
and hear the MIDI music.
