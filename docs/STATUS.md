# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 1, first map · **Branch:** `feat/wifi-sync`

## Now
The engine ran on the console and our baseline is recorded. Two problems showed up:
- After closing the engine, the screen was black in the next app (ftpd), which still answered over the
  network. Engine PR #4 merges upstream's shutdown fix. That it cures this is not confirmed.
- The map probe left the player shut in between trees. It now ends on a tile with room to walk.

Everything is renamed from `rmxp3ds` to Portal XP: engine PR #5 (stacked on #4), this branch, and the
folders on the SD card (renamed over FTP).

## Next
1. `scripts/px push`, then the owner runs the app again: walk on the map, exit with HOME, open ftpd.
2. `scripts/px logs`: `mkxp-stderr.txt` should end with `exit: clean shutdown`.
3. Merge engine PRs #4 and #5, bump the submodule to `dev`, merge this branch.
4. Start the engine over Wi-Fi once. This is untested since the black screen fix.
5. Phase 1 ends when the owner walks on a map.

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
The second console run, once the push is done.
