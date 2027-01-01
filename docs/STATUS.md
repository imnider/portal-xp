# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2026-12-31 · **Phase:** 1, first map · **Branch:** `feat/converter`

## Now
Converter imported from rmxp3ds and adapted in `converter/`; `check converter` passes. `check map`
(Essentials v21.1 walking two maps in the emulator) waits for compiled game data.

## Next
1. Merge the converter PR once CI passes.
2. Get `check map` to pass once the data is compiled.
3. Build `dist/sd` with the map probe; the owner copies it to the SD card.
4. Start the engine over Wi-Fi on the console. This is untested since the black screen fix.
5. Record our own baseline in PERFORMANCE.md. Phase 1 ends when the owner walks on a map.

## Known facts
- Test console: New 2DS XL, always the same one. ftpd is installed.
- Essentials v21.1 is in `games/essentials-v21.1` on the owner's PC (7,673 files, not encrypted).
- v21 moves characters by elapsed time, so the converter sets `fixedFramerate` to 60. To confirm on
  the console: game speed stays the same.

- The Essentials kit sets `$DEBUG = true` in its Main script; the `release_mode` patch turns it off.
  A fresh kit has no compiled data (`Data/*.dat`), and the converter refuses it with an explanation.

## Waiting for the owner
Open `games/essentials-v21.1/Game.exe` once on the PC and close it at the first screen, so that
Essentials compiles its data.
