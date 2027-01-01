# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 2, full loop · **Branch:** `feat/session-probe`, engine `fix/first-play-session` (PR #6)

## Now
Fifth play session (11 minutes): the map stays right and a Pokémon was caught, but the bag in battle ended
up black again. Textures on the map had grown from 11 to 33 MB. **The cause of the growth is not known:**
`check leak` plays battles, menus, a capture and whole maps in the emulator and does not show it. Done
anyway, for any game, described in [MEMORY.md](MEMORY.md) and on the SD card:
- Unused textures are packed into the heap when one does not fit, and come back when needed. With 24 MB
  taken away, `check battle` passes; the version of the fifth session fails with the console's messages.
- The map tile atlas is bounded.

## Next
1. The owner plays 10 minutes or more. `session-log.txt` now lists, every minute, the bitmaps still alive
   and the code that made them: find what grows and fix it.
2. Then merge engine PR #6, bump the submodule, merge this branch.
3. 33 music files of Essentials are MIDI, which the engine cannot play. The converter will render them to
   Ogg for any game, in the converted copy only. It needs a soundfont with a license that allows it.
4. Phase 3: the slow moments in [PERFORMANCE.md](PERFORMANCE.md), mostly image loading (battle start 3.4 s),
   then 500 ms garbage collections, about 200 ms per message (cause unknown) and native sprite updates.
5. Not tried with any game but Essentials v21.1 yet. The map patch in `converter/patches/` is for v21.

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
The sixth play session: 10 minutes or more, with several houses, battles and the bag.
