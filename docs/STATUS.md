# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 2, full loop · **Branch:** `feat/session-probe`, engine `fix/first-play-session` (PR #6)

## Now
Seventh play session (13 minutes, with a cave): textures no longer grow (about 10 MB on the map after a
battle), so the patch `animation_references` works on the console. The game closed when Focus Energy was
used: its image is larger than a texture and has many colors. Loading, storing and drawing such images was
rewritten for any game: see "Large images with many colors" in [MEMORY.md](MEMORY.md). Also:
- The heap continues in linear memory when it is full, for Ruby and every library.
- `hue_change` did nothing on the 3DS; it works now.
- Attacks with large images are shown whole: the time to load them no longer counts (patch
  `animation_load_time`). Loading `Fire3` still takes 1.2 s in the emulator: phase 3.

## Next
1. The owner plays again. If it closes, look at the heap in `session-log.txt`: 55 to 63 of 75 MB were in use.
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
The eighth play session: 15 minutes or more, with many different attacks.
