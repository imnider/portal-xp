# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-02 · **Phase:** 3, stability and speed · **Branch:** `perf/prepare-maps`, in both repositories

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

## Resume here
Stopped on 2027-01-02 at the owner's request, in the middle of the first entrance to a building.
1. PR #18 of this repository (`perf/gc`, engine already merged): merge it if its CI passed, then update this branch from `main`.
2. Why rooms stutter, measured on the console (map 7, door 12 to map 13): 236 ms in one frame while the screen is dark, 103 of
   them images; then, in sight, four frames of 65 to 73 ms, each opening one character's image. The console searches the folder from
   the start: file 10 of `Graphics/Characters` took 3.6 ms, file 211 took 63. Only the first time: then it is in the file cache.
3. Plan: near a door, the free core reads the images of the room behind it. Done: `scanMap` (engine `3ds/platform/mapscan.*`) finds
   the tileset and characters in a map's bytes, as opening it in Ruby takes 11 to 47 ms. `tests/mapscan` agrees with Ruby on all
   maps of Essentials and Añil. Missing:
   - Add it to `engine/3ds/CMakeLists.txt`, and `check mapscan` to `check.sh`, the CI and AGENTS.md.
   - `ImagePreparer` (`bitmap.cpp`): also read maps, and take names in front of the list (`prepare` replaces it, and would cut the
     images of battles short). Hand the bytes to `MapFiles` (`filesystem-binding.cpp`), so that `load_data` does not open the file again.
   - Patch `map_images.rb`: doors are events with command 201 (see `doors` in the remote probe); the nearest first. Then the same for
     maps joined at the edges, for the frame of 50 to 60 ms when crossing.
   - Measure before and after on the console, look at the pictures, run all checks.

## Next
1. Walking is at 60 FPS on the heaviest route and in the city, 57.5 on Route 1 (map 5) into the next town: grass is done,
   crossing into another map still takes one frame of 50 to 60 ms.
2. Start of a battle: 0.59 to 0.27 s, its images are read before by the free core. What is left: 125 ms of copying them to
   textures, 33 of windows drawn again, the rest spread out (`profile longest`).
   Party screen 0.52 to 0.23 s and bag 0.32 to 0.20, the same way, while the pause menu is open.
   **Next:** a building not entered before (see above), level up window, large attack sheets (`Fire3`: 0.44 s).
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

## Waiting for the owner
Nothing. The console stays on with "Portal XP remote" open.
