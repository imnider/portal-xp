# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 2, full loop · **Branch:** `feat/session-probe`, engine `fix/first-play-session` (PR #6)

## Now
Second play session: sound and readable text are confirmed on the console, and menus feel better. Going
out of a house left the map black and going back in ended the game: the 8 and 16 MB tilesets did not fit
in memory. `check doors` reproduced it in the emulator. Fixed there, and on the SD card:
- Bitmaps of the same large image share it, and the last map's tileset is freed before the next loads.
- Small images are kept in linear memory, which has room. A failed load frees memory and tries again.

## Next
1. The owner plays again. Not confirmed on the console yet: the door fix, saving, and stutter on grass,
   ledges and in battle.
2. `scripts/px logs`, then record the results. Merge engine PR #6, bump the submodule, merge this branch.
3. 33 music files of Essentials are MIDI, which the engine cannot play: render them to Ogg in the converter.
4. Seen in the log, cause unknown: about 200 ms per message, and 500 ms garbage collections. Phase 3, with
   native sprite updates and map changes (2 to 3 s in the emulator).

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
The third play session.
