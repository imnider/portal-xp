# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 3, stability and speed · **Branch:** `feat/file-cache`, engine `perf/file-cache`

## Now
Phase 2 is done. Goal of phase 3: no visible stutter. Twelfth play session (6 minutes, no crash): leaving a house
again fell from 1.4 to 0.5 s and a second battle starts in half the time. The owner still notices stutter when
walking and the first time on grass. Causes, from the log:
- **Opening a file took 20 ms on average**, 7 s in the session: the console goes through the whole folder each time
  (`sdbench`, see [PERFORMANCE.md](PERFORMANCE.md)). Fixed with a cache file that stays open (`filecache.h`, engine
  `perf/file-cache`), **not measured on the console yet**. It fills while playing: the second session is the fast one.
- Images used often (grass, the player) now stay in memory during battles. Not measured yet either.
- 450 ms on each map change without images, and 60 to 110 ms when new events appear: not looked into yet.

## Next
1. Two play sessions with the file cache. To think about after them: filling it ahead of time while the game
   waits, without opening files when the game needs the card.
2. Ruby time on map changes and when events appear.
3. First load of an image: decode on the spare core, or ahead of time.
4. Text of windows: the level up window still lays out and draws its text about four times.
5. The rest of phase 3: the slow moments in [PERFORMANCE.md](PERFORMANCE.md), saving, then native sprite updates.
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
Two play sessions with the same route: the first fills the cache, the second uses it.
