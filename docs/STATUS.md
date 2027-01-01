# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 2, full loop · **Branch:** `feat/session-probe`, engine `fix/first-play-session` (PR #6)

## Now
Fourth play session: the bag was right in two battles, but after the lab the map outside was black and
then the bag too. The 16 MB tileset no longer fit in memory. `check doors`, now with 10 MB taken away,
fails the same way on that version. Fixed in the engine for any game, and on the SD card:
- Images over 1024 px are packed while they load: a quarter of the memory, same colors, small blocks.
- Textures get 44 MB instead of 32.

## Next
1. The owner repeats the route: lab, outside, battle, bag. Then merge engine PR #6, bump the submodule,
   merge this branch. `session-log.txt` now records memory too.
2. 33 music files of Essentials are MIDI, which the engine cannot play. The converter will render them to
   Ogg for any game, in the converted copy only. It needs a soundfont with a license that allows it.
3. Phase 3: the slow moments in [PERFORMANCE.md](PERFORMANCE.md), mostly image loading (battle start 3.4 s),
   then 500 ms garbage collections, about 200 ms per message (cause unknown) and native sprite updates.
4. Not tried with any game but Essentials v21.1 yet. The map patch in `converter/patches/` is for v21.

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
The fifth play session: lab, outside, battle, bag.
