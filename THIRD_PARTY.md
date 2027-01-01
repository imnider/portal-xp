# Third-party code

| Origin | License | Used here |
|---|---|---|
| [michvllni/rmxp3ds](https://github.com/michvllni/rmxp3ds) @ `8781764`, by Michael Villani | GPL-3.0 | `.devcontainer/` (Dockerfile, packages, installer, headless emulator), `tests/smoke/`, `tests/engine/`, `apps/hello/`, `converter/`, `tests/converter/`, `tests/fixtures/`, `tests/probes/`; adapted |
| [michvllni/mkxp-z-3ds](https://github.com/michvllni/mkxp-z-3ds) @ `73ada718`, by Michael Villani | GPL-2.0-or-later | `engine/` submodule (fork) |
| [mkxp-z](https://github.com/mkxp-z/mkxp-z) and its contributors | GPL-2.0-or-later | Base of `engine/` |
| [TinySoundFont](https://github.com/schellingb/TinySoundFont) @ `a3621a19`, by Bernhard Schelling, based on SFZero by Steve Folta | MIT (`tsf.h`), zlib (`tml.h`) | `engine/3ds/platform/midi/`; `tsf.h` is changed |

Libraries linked into the engine are listed in `engine/3ds/README.md` and `engine/3ds/deps/`.
