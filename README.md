# Portal XP

A game launcher and engine for playing Pokémon fan games made with RPG Maker XP and Pokémon
Essentials on the New Nintendo 3DS. Each game is a folder on the SD card.

**Status:** Essentials v21.1 is playable on a New 2DS XL: maps, battles, menus, saves and sound. MIDI
music is missing, and some moments are slow. Other games have not been tried. See
[docs/ROADMAP.md](docs/ROADMAP.md).

## Goals
- Port the engine once; fix problems in the engine, and use per-game patches as a last resort.
- 60 FPS on the overworld of a New 3DS, reached in stages
  ([docs/PERFORMANCE.md](docs/PERFORMANCE.md)).
- Pokémon Essentials v21.1 first.

## Setup
Needs Git and Docker. On Windows, run the commands in Git Bash.

```sh
git clone -c core.autocrlf=false --recurse-submodules https://github.com/imnider/portal-xp-3ds
cd portal-xp-3ds
scripts/px image    # development image: toolchain, host Ruby, emulator
scripts/px build    # toolchain test and engine, into dist/
scripts/px check    # boots them in a headless emulator
```

`scripts/px --help` lists every command. To run on a console, see
[docs/CONSOLE.md](docs/CONSOLE.md).

To contribute or test on a console, read [CONTRIBUTING.md](CONTRIBUTING.md).

## Layout
| Path | Content |
|---|---|
| `engine/` | Submodule: [mkxp-z-3ds](https://github.com/imnider/mkxp-z-3ds), the engine |
| `apps/` | Small test programs for the console |
| `tests/` | Emulator checks, with synthetic content only |
| `scripts/` | Task runner |
| `docs/` | Roadmap, decisions, performance, memory, toolchain, console guide |
| `games/`, `dist/` | Local only, ignored by Git: your games and the build output |

## Games
This repository contains no game content. Use games you obtained yourself and keep them in
`games/`.

## License and credits
GPL-3.0 ([LICENSE](LICENSE)); the engine is GPL-2.0-or-later. Portal XP builds on
[mkxp-z](https://github.com/mkxp-z/mkxp-z) and on Michael Villani's
[rmxp3ds](https://github.com/michvllni/rmxp3ds) and
[mkxp-z-3ds](https://github.com/michvllni/mkxp-z-3ds). Details: [THIRD_PARTY.md](THIRD_PARTY.md).
