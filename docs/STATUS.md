# Status

Working state, so that anyone (or an agent with a fresh context) can continue. Rewrite it, don't
append: keep it under a page. Finished work lives in Git, decisions in [DECISIONS.md](DECISIONS.md),
numbers in [PERFORMANCE.md](PERFORMANCE.md).

**Updated:** 2027-01-01 · **Phase:** 3, stability and speed · **Branch:** `feat/faster-loading`, engine `perf/sd-reading`

## Now
Phase 2 is done. Eighth play session (17 minutes): no crash, nothing black, Focus Energy used twice. Textures
on the map went back to 8 to 12 MB, or 17 to 22 with more maps around. The heap once had no block of 1 MB and
continued in linear memory. How memory is handled: [MEMORY.md](MEMORY.md).

## Next
1. Confirm on the console two changes to loading (`png files so far` in `session-log.txt`): files are read
   through a buffer of 64 KB (reading 158 images took 1.8 s in the emulator, now 0.07; 42 ms per image on the
   console before), and the heap is counted without `mallinfo` (20 ms per image before).
2. **Sounds**: in the ninth session images were 12 of the 41 s of slow frames in battles. Songs (0.45 s) and
   new sound effects (0.1 to 0.6 s) are opened and decoded on the game's thread. Each slow frame now says
   how much were sounds. If the buffer is not enough, move them to another thread. Then PNG decoding.
3. The rest of phase 3: the slow moments in [PERFORMANCE.md](PERFORMANCE.md), then 500 ms garbage
   collections, about 200 ms per message (cause unknown) and native sprite updates.
4. Not tried with any game but Essentials v21.1 yet. The patches in `converter/patches/` are for v21.

## Known facts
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
A play session of about 5 minutes with four or five battles, for the two points above.
