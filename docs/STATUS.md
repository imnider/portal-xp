# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 1 done, 2 next · **Branch:** `docs/close-phase-1`

## Now
Second console run passed: the owner walked on the map, the engine log ends with `exit: clean shutdown`,
and ftpd opened normally afterwards. Frame rates match the recorded baseline. Engine PRs #4 and #5 are
merged, the submodule is on `dev`, and portal-xp PR #3 is merged. The owner has not yet said whether walking speed looks normal.

## Next
1. Start the engine over Wi-Fi once. This is untested since the black screen fix.
2. Phase 2: try new game, dialogue, menu, battle, save and audio on the console, and record failures, FPS
   and memory. Speed work (native sprite updates first) is phase 3.

## Known facts
- Test console: New 2DS XL, always the same one. ftpd is installed.
- ftpd drops connections now and then, and lists large directories very slowly. `push` retries and keeps
  a list of verified files on the card.
- Essentials v21.1 is in `games/essentials-v21.1` on the owner's PC (7,673 files, not encrypted).
- v21 moves characters by elapsed time, so the converter sets `fixedFramerate` to 60. To confirm on
  the console: game speed stays the same.
- The Essentials kit sets `$DEBUG = true` in its Main script; the `release_mode` patch turns it off.
  A fresh kit has no compiled data (`Data/*.dat`), and the converter refuses it with an explanation.

## Waiting for the owner
Starting the engine over Wi-Fi, and whether walking speed looks normal.
