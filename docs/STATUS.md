# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 3, stability and speed · **Branch:** `feat/remote`, engine the same

## Now
Phase 2 is done. Goal of phase 3: no visible stutter. The owner finds walking more fluid, with a few stutters left, and
confirmed the texts on half transparent panels on the console. Done since the seventeenth session:
- Map changes: the engine keeps the last maps, tiles are unpacked by row, autotiles and the grass image stay.
  Emulator: leaving a building 355 to 110 ms, entering 87 to 53. **Not measured on the console yet.**
- Small images (menus) are kept with less free memory. The effect can only be seen on the console.
- The session recorder tells, for late frames on the map, the time of the game's code and of drawing.
- Remote control for tests ([REMOTE.md](REMOTE.md)): a development build that the PC controls. Passes in the emulator and
  is installed on the console. **Not tried on the console yet**, above all whether the app can restart itself.

## Next
1. On the console: `scripts/px remote restart dist/portal-xp-remote.3dsx`, then `scripts/px remote route walk`: routes, in and
   out of a building, the party screen. Merge the branch when it works.
2. With "late map frames" of that session: what makes frames late while walking.
3. Images: the party screen (31, 0.27 s each time), if they still load again; decode large attack sheets
   (`Fire3`: 0.44 s) on the spare core or ahead of time.
4. Text of windows: the level up window still lays out and draws its text about four times.
5. Native sprite updates for what is on the screen, if the console is not at a stable 60 FPS. See [PERFORMANCE.md](PERFORMANCE.md).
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
To open "Portal XP remote" in the Homebrew Launcher once, and leave it open and charging.
