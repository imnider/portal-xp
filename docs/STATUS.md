# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 3, stability and speed · **Branch:** `feat/faster-loading`, engine `perf/sd-reading`

## Now
Phase 2 is done. Goal of phase 3: no visible stutter. Tenth play session (6 minutes, no crash): reading an
image fell from 42 to 1.4 ms and counting memory from 20 to 2.3 ms. What was left had other causes, and
these are fixed in the emulator but **not measured on the console yet**:
- Full garbage collections (540 ms on every map change and battle) now advance in small steps (Ruby patch
  0007). In the emulator the longest pause after a battle went from 870 to about 80 ms.
- The list of files in a folder was read again after a missing name or a screenshot (440 ms for cries in the emulator). Now
  once, in the background while the game starts.
- Songs are opened and sound effects decoded on a loader thread. The emulator has no sound: **this has only
  been compiled**, so listen for missing or wrong sounds.
- Windows are refreshed once per frame (`window_refresh.rb`), and drawn letters are kept as textures.

## Next
1. Play session on the console with the above, then open the pull requests.
2. Text of windows: the level up window still lays out and draws its text about four times.
3. Decoding PNG: 27 ms per image on the console, and 750 ms for the `Outside` tileset on each map change.
4. The rest of phase 3: the slow moments in [PERFORMANCE.md](PERFORMANCE.md), then native sprite
   updates.
5. Not tried with any game but Essentials v21.1 yet. The patches in `converter/patches/` are for v21.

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
The version above is on the console: a play session of about 5 minutes, listening to sounds and songs.
