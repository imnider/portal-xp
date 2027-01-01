# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2026-12-31 · **Phase:** 1, first map · **Branch:** `docs/first-map`

## Now
Converter merged. `check map` passes: Essentials v21.1 walks Route 5 and Route 3 in the emulator. The
SD card folder `dist/sd` (with the map probe) is for the first console run.

## Next
1. The owner copies `dist/sd` to the SD card and starts the engine. The probe walks by itself for
   about a minute, then the player has control.
2. Fetch the results with `scripts/px logs` and record our baseline in PERFORMANCE.md.
3. Start the engine over Wi-Fi once. This is untested since the black screen fix.
4. Phase 1 ends when the owner walks on a map.

## Known facts
- Test console: New 2DS XL, always the same one. ftpd is installed.
- Essentials v21.1 is in `games/essentials-v21.1` on the owner's PC (7,673 files, not encrypted).
- v21 moves characters by elapsed time, so the converter sets `fixedFramerate` to 60. To confirm on
  the console: game speed stays the same.

- The Essentials kit sets `$DEBUG = true` in its Main script; the `release_mode` patch turns it off.
  A fresh kit has no compiled data (`Data/*.dat`), and the converter refuses it with an explanation.

## Waiting for the owner
The console run above.
