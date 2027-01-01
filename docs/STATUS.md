# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 3, stability and speed · **Branch:** `feat/faster-maps`, engine `perf/faster-maps`

## Now
Phase 2 is done. Goal of phase 3: no visible stutter. Fourteenth play session, no crash. The file cache works on the
console: opening files fell from 3.3 to 0.3 s and the first battle starts in 0.56 s instead of 0.99. What is left:
- **The game's own code**: 450 ms on each change to the town, 60 to 80 ms when new events appear, 100 to 200 in menus.
  Entering the town again fell from about 680 to 275 ms in the emulator (`check doors`), **not measured on the console
  yet**: map files are kept in memory (`MapFiles`), autotiles are no longer read back from their textures
  (`Bitmap::sourceImage`), and game data is found with one lookup (`data_lookup.rb`), which also helps walking and battles.
- Decoding images the first time in a session: 8 ms on average, 300 for the largest tileset.
- While walking the map runs at 45 to 53 FPS, not 60.

## Next
1. Play session with the above. Then the Ruby time when events appear, and in the menus.
2. First load of an image: decode on the spare core, or ahead of time.
3. Text of windows: the level up window still lays out and draws its text about four times.
4. Native sprite updates, for a stable 60 FPS on the map. Saving (950 ms). See [PERFORMANCE.md](PERFORMANCE.md).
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
A play session of about 3 minutes.
