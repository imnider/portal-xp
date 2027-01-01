# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 2, full loop · **Branch:** `feat/session-probe`

## Now
The engine also starts over Wi-Fi (clean exit). `tests/probes/session_probe.rb` records performance during
normal play, and the SD card has a package with it: the owner plays from the title screen.

Found so far:
- The owner feels stutter when walking on grass and after ledge jumps. In the emulator every grass
  rustle freezes the game for about 0.3 s: Essentials frees the animation image each time and loads
  it again. Dust uses the same image. To confirm on the console. Preferred fix: keep it in the engine.
- In the emulator one garbage collection on Route 5 took about 450 ms.

## Next
1. The owner plays: new game, dialogue, menu, battle, save, load. Audio has not been tried either.
2. `scripts/px logs`, then record failures, FPS and memory from `session-log.txt`.
3. Merge this branch. Speed work (native sprite updates first) is phase 3.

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
The first play session.
