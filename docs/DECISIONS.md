# Decisions

| # | Date | Decision | Reason |
|---|---|---|---|
| 1 | 2026-12-31 | Keep the existing engine port as a fork (`engine/`). | It has the hard parts working on a real console: CRuby 3.1.3, a citro3d renderer and a native map renderer. Rewriting it would repeat solved work. |
| 2 | 2026-12-31 | Start this repository fresh instead of forking rmxp3ds. Import only pieces that earn their place, with credit. | See [UPSTREAM_REVIEW.md](UPSTREAM_REVIEW.md). |
| 3 | 2026-12-31 | Make games playable at a stable 40 FPS first, then reach 60 FPS on the overworld, in dialogue and in menus. Battles aim for 60 but may drop. | Owner's choice. See [PERFORMANCE.md](PERFORMANCE.md). |
| 4 | 2026-12-31 | Target the New 3DS family. Evaluate the Old 3DS once the engine is optimized. | Owner's choice. Its CPU is about three times slower and it has much less memory. |
| 5 | 2026-12-31 | Support only Essentials v21.1 at first. | One known target before generalizing. |
| 6 | 2026-12-31 | Deploy builds and collect logs over Wi-Fi (3dslink, ftpd). | Owner's choice. |
| 7 | 2026-12-31 | Build output goes on a Docker volume; `scripts/px` is the only entry point. | File access through a Windows bind mount is slow, and CI runs the same commands. |
| 8 | 2026-12-31 | Measure on one console, a New 2DS XL. | Owner's choice; keeps measurements comparable. |
| 9 | 2027-01-01 | Handle memory pressure in the engine, without loss of color: pack large images and textures not in use. | Larger games come next, and games keep textures they do not show. See [MEMORY.md](MEMORY.md). |
| 10 | 2027-01-01 | When memory runs out, lose an effect, never the game. The heap continues in linear memory. | Fangames bring more and larger images than Essentials, and a crash loses progress. |
| 11 | 2027-01-01 | The repository is `portal-xp-3ds`; the app stays "Portal XP", and so do the SD card folders. | The repository name says which console it is for. On the console that is not needed, and saves and games stay where they are. |
| 12 | 2027-01-01 | The goal is to play a game by copying its folder to the SD card, without a PC. Patches and settings move into the app in phase 4, so that Añil is tried that way. Nothing slow may run on the console, so no conversion of music there: first try to play MIDI in the engine. | A conversion on a PC keeps people away, and so does a long wait on the console. |
| 13 | 2027-01-02 | Draw a game at its own size and shrink the picture once, to 800x240 or on an Old 2DS to 400x240. An "exact pixels" mode (256x192 with black borders) waits until several games run. | The owner accepted the picture on the console. 384 rows do not fit in 240, so thin horizontal lines stay uneven; whether exact pixels look better depends on the art of each game, not on Essentials alone. |
