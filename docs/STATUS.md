# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 3, stability and speed · **Branch:** `feat/faster-loading`, engine `perf/sd-reading`

## Now
Phase 2 is done. Goal of phase 3: no visible stutter. Eleventh play session (6.5 minutes, no crash, sound
right): garbage collection fell from 6.0 to 0.4 s of slow frames and sounds from 5.9 s to none. What is left
is mostly images. These are done and **not measured on the console yet**:
- Decoded images stay in linear memory, tilesets too (`ImageStore`). In the emulator the images of a second
  battle take 117 ms, not 1870.
- `pngreader.h` decodes PNG in place of libpng: 40 % less time in the emulator. Same pixels as libpng in all
  24,310 images of Essentials and Añil that it reads; 46 are left to libpng.
- `file_checks.rb`: asking whether an image exists no longer opens it (suspected cause of 250 ms per cursor
  move in the party screen).

## Next
1. Play session on the console with the above. About 20 ms per image are neither reading nor decoding: the
   log line `png files so far` now splits them (open, close, header, texture, keep). The emulator cannot
   tell: there opening or closing a file takes exactly one frame.
2. Open the pull requests: engine `perf/sd-reading`, then `feat/faster-loading` here.
3. First load of an image: decode on the spare core, or ahead of time.
4. Text of windows: the level up window still lays out and draws its text about four times.
5. The rest of phase 3: the slow moments in [PERFORMANCE.md](PERFORMANCE.md), saving (950 ms), then native
   sprite updates.
6. Not tried with any game but Essentials v21.1 yet. The patches in `converter/patches/` are for v21.

## Known facts
- Pokémon Añil 4.14 is in `games/` on the owner's PC for phase 4: 26,571 files, its own sound bank, 44 MP3,
  and a PC updater that the console does not need. Nothing looks encrypted so far.
- Test console: New 2DS XL, always the same one. ftpd is installed.
- ftpd drops connections now and then, and lists large directories very slowly. `push` retries and keeps
  a list of verified files on the card.
- Essentials v21.1 is in `games/essentials-v21.1` on the owner's PC (7,673 files, not encrypted).
- v21 moves characters by elapsed time, so the converter sets `fixedFramerate` to 60. In the
  emulator a tile takes 0.105 s, 0.100 intended; the owner finds the speed normal on the console.
- The Essentials kit sets `$DEBUG = true` in its Main script; the `release_mode` patch turns it off.
  A fresh kit has no compiled data (`Data/*.dat`), and the converter refuses it with an explanation.
- **Silence after a battle is a bug of Essentials**, seen in the emulator with its own scripts: the map goes on
  moving during the flashes before a battle, a second encounter can start inside the first, and the game
  forgets that the song of the map was paused. It comes back with the next song. Not patched.
- MIDI music plays well on the console (owner, ninth session). Games without a sound bank stay without it:
  a free one for the app is still to be chosen.

## Waiting for the owner
A play session of about 5 minutes with the version above, entering and leaving houses, with two or more
battles and the party screen.
