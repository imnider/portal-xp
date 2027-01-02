# Remote control for tests

A development build of the engine that a PC on the same network can control: hold buttons, take pictures
of the screens, measure, read and write files, replace the app and start it again. It is for testing on a real
console without someone pressing the buttons. **It is never part of a release**: the code is compiled only with
`-DPORTALXP_REMOTE=ON` (`scripts/px build remote`), and `scripts/px check remote` fails if the normal app has it.

## Use
1. `scripts/px build remote`, and convert the game with `--preload tests/probes/remote_probe.rb`.
2. Once, with ftpd open on the console: `scripts/px push`, then `scripts/px remote install`. This makes a key in
   `.px.local` (ignored by Git) and copies the key and the app to the card.
3. On the console, open "Portal XP remote" in the Homebrew Launcher. Leave it open and charging.

| Command | What it does |
|---|---|
| `scripts/px remote state` | Map, position, and what is going on |
| `scripts/px remote shot [FILE] [bottom]` | Picture of a screen as PNG |
| `scripts/px remote keys RIGHT 500 A 80` | Holds buttons, each for some milliseconds; `B+UP` for two |
| `scripts/px remote say TEXT` | A request to `remote_probe.rb`: `mark`, `stats`, `warp MAP X Y`, ... |
| `scripts/px remote get PATH [FILE]` | Reads a file under `sdmc:/portal-xp/`, such as `mkxp-stderr.txt` |
| `scripts/px remote sync` | Sends the scripts and settings of converted games |
| `scripts/px remote restart [dist/portal-xp-remote.3dsx]` | Sends a new build, if given, and starts again |
| `scripts/px remote route walk` | Walks on three maps, through a door, opens the party screen; report in `console-results/` |

## Limits
- The first start needs a person: nothing listens while the console shows the HOME Menu. The same is true
  after a crash that ends the app or freezes the console.
- Restarting uses the homebrew loader of Luma3DS (`hb:ldr`), as the Homebrew Launcher does. The emulator has no
  such loader, so only a console can show that it works.

## Safety
- It is off without `sdmc:/portal-xp/remote.key`. The client proves that it has the key (HMAC-SHA256 of a random
  number from the console); the key itself never goes over the network.
- Nothing is encrypted or protected against changes on the way: use it on a home network only.
- It reads and writes only under `sdmc:/portal-xp/`, never the key, and never writes to `saves/`.
- The game uses a copy of its saves, `saves/<game>-remote`, made the first time. The real ones are not touched.
