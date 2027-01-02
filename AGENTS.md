# Agent guide

Load the `working-style` skill first if it is available. Read [docs/ROADMAP.md](docs/ROADMAP.md)
for the current phase and [docs/DECISIONS.md](docs/DECISIONS.md) before changing direction.

[docs/STATUS.md](docs/STATUS.md) says what is in progress and what comes next. Read it first, and after
every context compaction. Update it in the same commit whenever a step finishes, the plan changes, or
you start waiting for someone, and before any long task. It is public: no personal data.

## Commands
Everything runs in the development image through `scripts/px` (Git Bash on Windows).

| Task | Command |
|---|---|
| Build everything / one target | `scripts/px build` / `scripts/px build engine` |
| All emulator checks / one | `scripts/px check` / `scripts/px check render` |
| Convert a game | `scripts/px convert games/essentials-v21.1` |
| Copy it to the console | `scripts/px push` |
| Real game walking on maps (local) | `scripts/px check map` |
| Everything on the screen is in its place, real game (local) | `scripts/px check visible` |
| Play-session recorder on the real game (local) | `scripts/px check session` |
| Largest images fit in memory, real game (local) | `scripts/px check doors` |
| Bag in battle with little texture memory, real game (local) | `scripts/px check battle` |
| Map animations free their image, real game (local) | `scripts/px check grass` |
| Attacks with the largest images, real game (local) | `scripts/px check attack` |
| Nothing stays in memory over many battles, menus and maps, real game (local) | `scripts/px check leak` |
| SD card speed, on the console | `scripts/px build sdbench`, result in `sdbench.txt` |
| PNG reader / file cache / map scanner, on the PC | `scripts/px check png` / `... filecache` / `... mapscan` |
| Control the console for tests ([docs/REMOTE.md](docs/REMOTE.md)) | `scripts/px build remote`, `scripts/px remote state`, `... shot`, `... route walk` |
| Remote control, in the emulator (local) | `scripts/px check remote` |
| Lint scripts | `scripts/px lint` |
| Send to console | `scripts/px send dist/hello.3dsx` (address in `.px.local`) |
| Fetch console results | `scripts/px logs` |

Build output is on the Docker volume `portal-xp-build` (`/px-build`); finished apps are copied to
`dist/`. Logs are in `/px-build/logs/` (`scripts/px run cat /px-build/logs/build-ruby.log`).

## Rules
- Work on one roadmap phase at a time. A phase ends when its exit criterion is met on a console.
- No game content in the repository, PRs, CI or releases: no data, graphics, audio, scripts or
  ROMs. Tests use synthetic content.
- The emulator proves correctness only. Performance numbers come from a real console and go into
  docs/PERFORMANCE.md with the date, both commits and the settings.
- Prefer a fix in the engine over a patch for one game.
- Check licenses before copying code, and record the origin in THIRD_PARTY.md.
- New source files carry an SPDX header: `GPL-3.0-or-later` here, `GPL-2.0-or-later` in `engine/`.
- Pin every external version; `.devcontainer/Dockerfile` is the source of truth.

## Engine changes
`engine/` is a fork with its own history. Open a PR on `imnider/mkxp-z-3ds` (base `dev`), merge it,
then bump the submodule here in a separate PR. Always pass `--repo imnider/mkxp-z-3ds` to `gh`:
in a fork it can target the parent repository. Remotes `michvllni` and `mkxp-z` are for fetching.

## Pitfalls
- SD paths (`sdmc:/portal-xp/`), test markers (`PORTALXP_TEST`) and the Ruby classes `PortalXP*` are
  shared with the engine: change both sides together.
- Thousands of small files are slow through a Windows mount and over FTP. Work on copies on the
  volume, and let `scripts/px push` decide what to send.
- The emulator hides some console-only crashes: CPU access to VRAM and null pointers passed to
  citro3d work there.
- Never block before the first frame and `aptMainLoop`: the console shows black and HOME does not
  work. In particular, don't connect back to the 3dslink host; log to the SD card.
- Memory is tight on large maps: see [docs/MEMORY.md](docs/MEMORY.md). Run `check doors` and `check battle` after
  changes that keep data in memory.
- Checkouts need LF line endings, in the submodule too.
