# Contributing

## What you need
| For | Needed |
|---|---|
| Building and emulator checks | Git and Docker. On Windows also Git Bash, which comes with Git. Everything else is in the image. |
| Testing on a console | A New 3DS or New 2DS XL with Luma3DS, the Homebrew Launcher and [ftpd](https://github.com/mtheall/ftpd), on the same network as the PC. See [docs/CONSOLE.md](docs/CONSOLE.md). |
| Testing a real game | Your own copy of Pokémon Essentials v21.1 in `games/essentials-v21.1/`, with `Game.ini` directly inside. |

You can contribute without a console or a game: the standard checks use synthetic content.

## Workflow
1. Follow the setup in [README.md](README.md).
2. Branch from `main`; one topic per branch.
3. Make the change and run `scripts/px lint`, `scripts/px build` and `scripts/px check`.
4. Open a pull request. CI repeats those steps on a clean machine.
5. Merge with a merge commit once CI passes.

Changes to the engine go to [imnider/mkxp-z-3ds](https://github.com/imnider/mkxp-z-3ds) first (base
branch `dev`); a second pull request here then updates the `engine` submodule. That repository has no
CI of its own: this one builds and checks it.

Use [Conventional Commits](https://www.conventionalcommits.org), in English. Project rules and known
pitfalls are in [AGENTS.md](AGENTS.md).

## What CI covers
It catches changes that only work on one PC, and it keeps game content out. It cannot tell whether
something works or how fast it runs on a console, so say in the pull request what you tried on one.

## Never commit
- Game files, ROMs, or screenshots and logs taken from real games.
- Personal data, credentials, or the address of your console. Settings of your own go into
  `.px.local`, which Git ignores.
