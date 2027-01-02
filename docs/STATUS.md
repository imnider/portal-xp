# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-02 · **Phase:** 3, stability and speed · **Branch:** `perf/battle-end`, in both repositories

## Now
Phase 2 is done. Goal of phase 3: no visible stutter. The owner finds walking more fluid, with a few stutters left, and
confirmed the texts on half transparent panels on the console. Done since the seventeenth session:
- Remote control for tests ([REMOTE.md](REMOTE.md)) works on the console: plays routes, measures, restarts itself, takes a new
  build in 13 s. Only the first start, or one after a crash, needs the owner.
- Measured with it: new map tiles no longer copy 4 MB (longest frame on a route 145 to 36 ms), map changes 0.10 / 0.05 s.
- The game's own code, standing still: 12.5 to 8.4 ms per frame on the heaviest map, 8.8 to 6.0 in the city.
- Errors without a backtrace crashed the console; they now show their message (provoked there with `fail`).
- A leak in Ruby itself on 32-bit processors is closed ([MEMORY.md](MEMORY.md)).
- The shadows beside street lamps are right: Essentials draws them so.
- Standing after entering a map: late frames from 1 in 10 to 1 in 367; the collector's longest run from 39 to 6 ms.
- Rooms: no more stutters in sight after going in, and the dark frame is half to a quarter. Joined maps: 62 to 24-39 ms.
- Sharper picture for all games: top screen at 800x240, a fallback for the Old 2DS ([PERFORMANCE.md](PERFORMANCE.md)). The owner accepted it.
  An "exact pixels" mode comes much later, with more games (decision 13). Games of 640x480 have not been tried.

## Next
1. Walking is at 60 FPS on the heaviest route and in the city, 57.5 on Route 1 (map 5) into the next town: grass is done,
   crossing into another map takes one frame of 24 to 39 ms.
2. Start of a battle: 0.59 to 0.27 s, its images are read before by the free core. What is left: 125 ms of copying them to
   textures, 33 of windows drawn again, the rest spread out (`profile longest`).
   Party screen 0.52 to 0.23 s and bag 0.32 to 0.20, the same way, while the pause menu is open.
   First attack 148 to 61 ms. End of a battle: a foe faints 115 to 45 ms, the victory 102 ms to none in sight.
   **Next:** copying packed images to textures (`gl3dsUploadPacked`): 20 ms for 768x384. It is what is left of the start of a battle
   (125 ms) and of the return to the map (92 ms, on a dark screen; its images are in memory, reading them ahead did not help).
   Then the level up window, and `Fire3` again (was 0.44 s).
3. The owner asked for stress tests through the remote control: long walks, many battles and menus, little memory.
   Look at the heap: after a long session it was full once and went on in linear memory (23 MB free there).
4. Phase 4. The patches in `converter/patches/` are for v21 only; no other game has been tried.

## Known facts
- Pokémon Añil 4.14 is in `games/` on the owner's PC for phase 4: 26,571 files, its own sound bank, 44 MP3,
  and a PC updater that the console does not need. Nothing looks encrypted so far.
- Test console: New 2DS XL, always the same one. ftpd is installed.
- ftpd drops connections now and then, and lists large directories very slowly. `push` retries and keeps
  a list of verified files on the card.
- Essentials v21.1 is in `games/essentials-v21.1` on the owner's PC (7,673 files, not encrypted).
- v21 moves characters by elapsed time, so the converter sets `fixedFramerate` to 60. In the
  emulator a tile takes 0.105 s, 0.100 intended; the owner finds the speed normal on the console.
- The Essentials kit sets `$DEBUG = true` in its Main script; the `release_mode` patch turns it off.
  A fresh kit has no compiled data (`Data/*.dat`), and the converter refuses it with an explanation.
- **Silence after a battle is a bug of Essentials**, seen in the emulator with its own scripts: the map goes on
  moving during the flashes before a battle, a second encounter can start inside the first, and the game
  forgets that the song of the map was paused. It comes back with the next song. Not patched.
- MIDI music plays well on the console (owner, ninth session). Games without a sound bank stay without it:
  a free one for the app is still to be chosen.

## Next time ftpd is open
- Delete `sdmc:/portal-xp/cache/essentials-remote.idx`: an empty file that a test left there. Nothing uses it.
- Delete `slow.txt` and `portal-xp/preload/slow_probe.rb` in `sdmc:/portal-xp/games/essentials/`: a log of a test, not in use either.

## Waiting for the owner
Nothing. The console stays on with "Portal XP remote" open.
