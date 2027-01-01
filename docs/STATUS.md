# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 2, full loop · **Branch:** `feat/session-probe`, engine `fix/first-play-session`

## Now
First play session: new game, dialogue, menu and a battle work. Its problems, and the fixes that are on
the SD card but not yet confirmed there:

| Problem | Cause | Fix |
|---|---|---|
| Unreadable text | Font height, and rows dropped when shrinking | Upstream's branches, `bitmapSmoothScalingDown` |
| Stutter on grass, ledges, new areas; slow menus | Directory listed for every image, repeated file checks, images loaded again | Listings and images kept in memory |
| Save missing | Suspected: double slash in the path | `sdmc:/portal-xp/saves/<game>` |
| No sound | The audio module was empty | Upstream's audio branch (Ogg and WAV) |

In the emulator a grass rustle went from 275 to 17 ms after the first two.

## Next
1. The owner plays again: text, sound, save and load, grass, menus, Pokémon leaving the ball.
2. `scripts/px logs`. Slow loads are also in `mkxp-stderr.txt`. Record the results.
3. Engine PR, bump the submodule, merge this branch.
4. 33 music files of Essentials are MIDI, which the engine cannot play: render them to Ogg in the converter.
5. Garbage collection pauses (450 ms in the emulator) and native sprite updates are phase 3.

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
The second play session.
