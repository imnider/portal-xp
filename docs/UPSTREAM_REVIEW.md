# Review of the upstream projects

Code and notes read on 2026-12-31. Upstream's measurements are quoted, not reproduced here.

## mkxp-z-3ds (engine): keep
About 5,100 added lines on top of mkxp-z, mostly isolated in `3ds/`, so merging from mkxp-z stays
practical (9 commits behind at review time). Upstream reports its checks, the Essentials title
screen and map walking on a New 3DS. Draft work exists for audio (PR 14), plus branches for clean
exit, font metrics and sprite scaling; upstream had not run the audio on a console.

## rmxp3ds (tools): use as a guide
| Piece | Verdict |
|---|---|
| Development image, emulator smoke script, engine checks | Imported in phase 0; pinned and useful |
| Marshal reader that never runs code from game data | Import in phase 1 |
| Converter checks (FAT32 names, missing assets, large images) | Reuse the ideas and the good parts in phase 1 |
| Native map renderer patch for Essentials v21 | Import in phase 1; maps cannot be drawn without it |
| Headless benchmark and console probes | Use as a reference for phase 2 measurements |
| `m2`, `hw3`, `title` scripts | Skip; one-off milestone kits with duplicated code |
| Coder workspace setup, 750-line notes file | Skip; specific to its maintainer |

Missing upstream, needed here: precompiled scripts for faster startup, asset preparation, audio on
`main`, encrypted archives (`Game.rgssad`), a real launcher and a CIA.

## RPG-Maker-XP-for-3DS: discarded
Checked again: still only a README, without code or a license.
