# Roadmap

One phase at a time. Each ends when its exit criterion is met on a real New 3DS.

| Phase | Work | Exit criterion |
|---|---|---|
| 0. Environment (done 2026-12-31) | Repository, image, build, emulator checks, console deployment | `hello.3dsx` reports PASS on the console |
| 1. First map (done 2027-01-01) | Converter, Essentials v21.1 demo, baseline measurements | Walk on a map on the console |
| 2. Full loop (done 2027-01-01) | New game, dialogue, menu, battle, save, audio; record failures, FPS and memory | Every item tried and recorded |
| **3. Stability, then speed** (next) | Fix blockers, then memory and stutter; stable 40 FPS, then 60 FPS. Target for the slow moments: 10 times shorter than in the third play session ([PERFORMANCE.md](PERFORMANCE.md)), and no visible stutter | Demo loop playable; 60 FPS on the overworld |
| 4. Pokémon Añil 4.x, without a PC | First, the app prepares games by itself: it recognizes the game and its Essentials version, and applies settings and patches, with no long conversion. Then Añil, without online features | Añil, copied to the SD card as it is, reaches the title screen, then is playable |
| 5. Second fan game | A different game, to prove the engine is generic | Playable without engine changes specific to it |
| 6. Launcher | Visual design of the app; covers, compatibility, favorites; a menu on the bottom screen during play (close the game, return to the launcher); evaluate a CIA and the Old 3DS | Launcher used for every game, none of them converted on a PC |

## Phase 0 checklist
- [x] Development image builds
- [x] Engine and test app build
- [x] Emulator checks pass
- [x] CI passes
- [x] `hello.3dsx` reports PASS on the console (2026-12-31, sent over Wi-Fi, clean exit)
