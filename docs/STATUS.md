# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 3, stability and speed · **Branch:** `fix/blend-on-panels`, engine the same

## Now
Phase 2 is done. Goal of phase 3: no visible stutter. Seventeenth play session, no crash. The owner finds it more fluid,
with a few stutters left. Maps run at 50 to 59 FPS in most stretches (43 to 58 before).
- `off_screen` and `step_images` patches: no work for what cannot be seen, grass image ready before the first step.
- **Boxes around texts on half transparent panels** (the load screen) are fixed in the engine: the blend let empty pixels
  change the panel. It was there since the first versions. **Not seen on the console yet.**
- The purple tint of the map at about 19:00 is the game's own; `check visible` compares it.

## Next
1. Owner: look at the texts of the load screen and the menus.
2. The game's code in map changes (0.3 s), when a neighbouring map appears (50 to 110 ms), and in the menus.
3. Images: keep those of the party screen in battle (31, 0.27 s each time); decode large attack sheets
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
A look at the texts of the load screen and the menus.
