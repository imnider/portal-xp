# Performance

## Target
60 FPS on a New 3DS leaves 16.7 ms per frame. The screen refreshes at about 60 Hz, so more than 60
cannot be shown.

## Baseline
Ours: New 2DS XL, 2027-01-01, Essentials v21.1, 600 frames per map, `fixedFramerate` 60. Engine
`169452b6`; converter and probe from the working tree based on `376d30c`. Upstream: New 3DS, 2026-11-19, cap 40.

| Per frame | Route 5 (96 events) | upstream | Route 3 (30 events) | upstream |
|---|---|---|---|---|
| Frame rate | 31.9 FPS | 31.4 | 40.2 FPS | 39.2 |
| Whole frame, average | 31.4 ms | 31.8 | 24.9 ms | 25.5 |
| Whole frame, 95th percentile | 32.3 ms | | 26.0 ms | |
| Whole frame, worst | 311 ms | | 49 ms | |
| `Scene_Map#update` (Ruby) | 28.4 ms | 28.6 | 22.2 ms | 22.5 |
| of which sprite updates | 21.8 ms | 21.6 | 18.9 ms | 19.1 |
| of which map and event logic | 4.3 ms | 4.3 | 1.6 ms | 1.6 |
| Drawing | 2.6 ms | 2.7 | 2.2 ms | 2.2 |

The frame limiter waited 0.01 ms per frame, so the cap hides no headroom: Route 3 reaches about 40 FPS
on its own.

## What this means
- The GPU is not the bottleneck; Ruby is. Route 5 needs its Ruby time cut from 28.6 ms to about 13 ms.
- Sprite updates are the main target. Moving them to native code could be enough on its own if they
  drop below about 6 ms. This is an estimate to test, not a result.
- Drawing on the second core saves at most about 3 ms, so it comes later.
- Spikes of about 300 ms (map setup, garbage collection) need separate work.

## Order of work
1. Reproduce the baseline on our console: done.
2. The cap is 60. Check that game speed stays correct. Essentials v21 appears to be
   time-based; verify it.
3. Native sprite updates, then whatever the profile shows next.
4. Garbage collection and loading spikes.

## Slow moments in normal play, 2027-01-01
Third play session of Essentials v21.1 on the New 2DS XL, recorded by `tests/probes/session_probe.rb`
(portal-xp cf0ef92, engine 28e5d624). One frame each; the starting point for phase 3.

| Moment | Time | Of which images | Of which garbage collection |
|---|---|---|---|
| A wild battle starts, longest frame | 3.4 to 3.5 s | 2.3 to 2.4 s | 0.54 s |
| Same, just before it | 0.49 s | 0 | 0 |
| The Pokémon leaves the ball | 0.58 to 0.64 s | 0.44 to 0.49 s | 0 |
| Back to the map after a battle | 0.7 to 1.4 s | 0.6 to 1.3 s | 0 |
| The bag opens in battle | 1.3 to 1.8 s | 0.7 to 1.2 s | 0.01 s |
| First grass animation / later ones | 0.13 to 0.24 s / 0.006 s | most / 0 | 0 |
| Saving | 1.1 to 1.6 s | | |

**Images loaded more slowly with engine 43d56ff2, and are back** (eighth session, 2027-01-01, portal-xp f11a2a3, same
console, session recorder on; ninth session, same day, portal-xp and engine `feat/midi`). The cause was
asking for the free heap (`mallinfo`) for every 32 rows of an image:

| Moment | Seventh session (engine 235acd83) | Eighth session (engine 43d56ff2) | Ninth session |
|---|---|---|---|
| A wild battle starts outdoors, longest frame (28 images) | 3.3 to 4.3 s | 5.0 to 5.8 s | 3.4 and 4.3 s |
| Of which images | 2.1 to 2.4 s | 3.8 to 4.0 s | 2.3 and 2.4 s |
| `Focus Energy`, frame that loads its image | the game closed | 1.5 s | not seen; `Fire3` alone 1.3 s |

Ninth session, 198 images in 5 minutes: reading the SD card 8.4 s, decoding 3.9, asking for the free heap
4.1 (20 ms per image, asked twice), packing 0.5, uploading 0.5. The heap is counted without `mallinfo`
since then: 71 ms to 3 for the 36 images of `check session` in the emulator, and 20 to 2.3 ms per image on
the console (tenth session).

**Garbage collection and sounds no longer stop the game** (tenth and eleventh sessions, 2027-01-01, same
console, session recorder on; portal-xp 564bbe3 and fcbe5fb, engine d2d5be17 in the eleventh). Time
added up over all slow frames. The sessions were not the same route, so compare the causes, not the totals:

| Cause | Tenth session (6 min) | Eleventh session (6.5 min) |
|---|---|---|
| Garbage collection | 6.0 s | 0.4 s |
| Loading sounds and songs | 5.9 s | 0 |
| Images | 11.6 s (168 decoded) | 19.2 s (457 decoded) |
| A wild battle starts, longest frame | 1.3 to 2.8 s | 1.2 to 1.4 s |
| Leaving a house | 1.8 to 2.1 s | 1.3 to 1.5 s |

More images were decoded because fewer stayed in memory: the image cache only used the heap, and only
while 10 MB of it were free. About half of the 19.2 s is not decoding but what surrounds it, 20 ms per image.

**Images stay in memory** (twelfth session, 2027-01-01, same console, session recorder on, 6 min; portal-xp a35637d and its
engine). Slow frames added up: images 13.3 s (19.2 before), the rest 15.0.

| Moment | Eleventh session | Twelfth session |
|---|---|---|
| Leaving a house, first time | 1.3 to 1.5 s | 1.3 s |
| Same, again | 1.3 to 1.5 s | 0.49 to 0.54 s, of which images 0.05 |
| A wild battle starts | 1.2 to 1.4 s | 1.0 s first, 0.54 the second |
| The party screen opens in battle, again | not compared | 0.22 s, of which images 0.05 |
| First step on grass | not compared | 0.10 s, of which images 0.07 |

345 images decoded: **opening the files 7.0 s (20 ms each)**, decoding 2.9, textures 0.9, uploading 0.6, asking for
memory 0.6, packing 0.6, closing 0.6, reading 0.3, keeping 0.3. Opening also counts sounds. `apps/sdbench` measured why:

**The console opens a file by going through its folder from the start** (`sdbench`, 2027-01-01, same console and
card, portal-xp 0de1b3a). Averages of 16 files per folder:

| Folder of Essentials v21.1 | Files | Opening one | Opening it again |
|---|---|---|---|
| `Graphics/Autotiles` | 40 | 3.9 ms | 3.9 ms |
| `Graphics/Animations` | 101 | 19.9 ms | 10.5 ms |
| `Graphics/Characters` | 211 | 32.7 ms | 27.8 ms |
| `Graphics/Pokemon/Icons` | 714 | 70.0 ms | 68.4 ms |
| `Graphics/Pokemon/Front` | 834 | 83.7 ms | 81.8 ms |

- A name that does not exist takes twice as long. Going around the C library changes nothing.
- A part of a file that is already open: 5.2 ms for 2 KB, 8.5 ms for 32 KB, at any place. Closing: 0.6 ms.
- Another thread that opens files at the same time makes those reads take 41 to 139 ms. One that writes, 18 ms.

So small files are copied into one file that stays open (`engine/3ds/platform/filecache.h`), written by a thread
while the game reads nothing. Two sessions of about 2.5 minutes with a similar route, one after the other (thirteenth and
fourteenth, 2027-01-01, same console, session recorder on; portal-xp `feat/file-cache`, engine f6aa7b3a):

| | Filling the cache | With the cache |
|---|---|---|
| Opening files | 3.3 s | 0.3 s |
| Files from the cache / images decoded | 7 / 157 | 196 / 171 |
| First battle starts, longest frame | 0.99 s | 0.56 s |
| Berry trees appear | 0.45 s | 0.15 s |
| First step on grass | 0.10 s, images 0.07 | 0.10 s, images 0.06 |
| Entering the town again | 0.51 s | 0.51 s, of which images 0.05 |
| Slow frames on the map: images / the rest | 2.6 / 3.6 s | 2.2 / 4.0 s |

Decoding (8 ms per image) and the game's own code are the largest costs left.

**Changing maps, and attacks that could not be seen** (fifteenth session, 2027-01-01, same console, session recorder on,
4.5 min; portal-xp 9afe8fc, engine 9e27c126). No crash.

| | Before | Now |
|---|---|---|
| Returning to the town, longest frame | 0.51 s | 0.38 to 0.48 s, of which the game's code 0.33 to 0.38 |
| Entering the Pokémon Center | not measured | 0.20 to 0.32 s |
| First frame of an attack with a recolored sheet (`rockice`, `fire5`) | not measured | 0.45 to 0.60 s, images 0.12 to 0.26 |
| Saving (140 KB) | 0.95 s | 1.78 s |
| Party screen in battle | not measured | 0.44 to 0.48 s, images 0.27 |

Those attacks made their sound but showed nothing: see "Images that cannot be drawn into" in [MEMORY.md](MEMORY.md).
Copying and recoloring their sheet on the CPU was also most of the long frame. Fixed after this session, together with
saving, which wrote the file in many small pieces.

**Saving and recolored attacks, measured** (sixteenth session, 2027-01-01, same console, session recorder on, 4 min;
portal-xp cfca119, engine 59ebfe4e). No crash, no image lost, and the attacks can be seen.

| | Fifteenth session | Sixteenth session |
|---|---|---|
| Saving | 1.78 s | 0.11 s |
| First frame of `fire5` / `rockice` | 0.46 / 0.60 s | 0.14 to 0.17 / 0.14 s |
| First grass animation, later with the image gone | not measured | 0.11 s, 0.08 s |
| Leaving / entering the Pokémon Center | 0.38 to 0.48 / 0.20 to 0.32 s | 0.43 to 0.44 / 0.21 to 0.29 s |
| Walking on maps | 45 to 58 FPS | 43 to 58 FPS, 95th percentile 20 to 39 ms |

**Walking: no work for what cannot be seen.** The stutter while walking is not a few long stops but many frames that
take 33 ms instead of 16.7, because the game's code places every character, light and shadow of the map again in
each frame. The patches `off_screen` and `step_images` leave that out for distant ones, and load the image of the
grass while the screen is dark. Emulator, `Scene_Map#update` on average:

| Map | Before | After | Objects made per frame |
|---|---|---|---|
| Route 5 (96 events, 48 lights) | 31.6 ms | about 14 ms | 2290 to 1400 |
| Route 3 (30 events) | 26.2 ms | about 5.5 ms | 1665 to 510 |

On the console (seventeenth session, 2027-01-01, session recorder on, 5 min; portal-xp 54d041e, engine 59ebfe4e), maps
run at 50 to 59 FPS in most stretches (43 to 58 before), and the 95th percentile is 17 to 37 ms (20 to 39 before). Routes differ
between sessions. The first step on grass loads no image any more; the animation starts in 6 to 7 ms. No crash. Longest
frames left: leaving a building 0.39 to 0.41 s (the game's code 0.31 to 0.35), entering one 0.27 to 0.29 (one not loaded
before 0.57), the party screen 0.43 to 0.46, a battle 0.29 to 0.55, the first map 1.4 + 0.5.

What is left on Route 5 is mostly what is on the screen: 0.2 ms for each light, 0.1 for each shadow and character,
and 1 ms for drawing the map.

**Map changes.** Most of the time was the game's data, not its images: each change made the objects of four maps again,
one of them only to see which song it has. The engine now keeps the last maps, the tile renderer unpacks rows
instead of pixels, and autotiles and the grass image stay from one map to the next. Emulator, `transfer_player`;
**not measured on the console yet**:

| | Before | After |
|---|---|---|
| Leaving a building | 355 ms | 110 ms |
| Entering it | 87 ms | 53 ms |

Memory is the same after 40 changes. What is left: making the sprites and events of the map, and its first drawing.
Calling back into Ruby for the encoding of every loaded text was measured too: 5 to 40 % of loading, not changed.

**New map tiles, measured by remote control** ([REMOTE.md](REMOTE.md); 2027-01-02, same console, `remote route walk` with
timers on; before: portal-xp ec3e0da with engine cfbdb805, after: engine 1036ac7c with Ruby patch 0008). Each time a tile
came into view that was not in texture memory yet, the whole 4 MB page was copied, in case the GPU was still reading it.
New tiles go to places that no frame shows, so they are now written directly.

| Frames while walking on a route | Before | After |
|---|---|---|
| 99th percentile | 66.7 ms | 22.3 ms |
| Longest | 144.7 ms | 36.1 ms |
| Leaving / entering a building | 0.23 / 0.14 s | 0.10 / 0.05 s |

The routes were not exactly the same: the first one began in a small fenced area. Left: a building not entered before
0.46 s, the party screen 0.44 s the first time and 0.16 later. Frames of a route are at 13.5 ms of the game's code and
3.8 of drawing on average. The session recorder itself stopped the game for 60 to 180 ms every 10 s; it now waits for a
moment without steps, so the numbers of earlier sessions are a little too high.

**The game's own code, standing still** (2027-01-01, same console by remote control, 5 s per place; before: portal-xp
8e6e4b3 with engine 69c7f6ae). Milliseconds of each frame, without drawing (about 6 more, unchanged):

| | Map 41, 96 events | Map 7, city |
|---|---|---|
| Before | 12.5 | 8.8 |
| Ruby without stack protection | 11.7 | 8.5 |
| + sprites far away are not even asked, shadows share their work | 9.8 | 7.5 |
| + battery asked now and then, not in each frame (1 ms in the system) | 8.4 | 6.0 |
| 95th percentile of whole frames, before / after | 26.5 / 22.4 | 20.5 / 18.6 |

Ruby with `-O3` was no better than with `-O2` (11.6 and 8.4) and is 0.5 MB larger. A sampling profiler for Ruby found the
battery (`profile` in the remote control).

The same version on `remote route walk 15` (timers on):

| | FPS | 95th / 99th percentile | Longest | Frames over 20 ms |
|---|---|---|---|---|
| Route (map 41) | 59.9 (56.8 before) | 16.8 / 19.2 ms | 34.1 ms | 5 of 919 |
| Route 1 (map 5) into the next town | 55.0 (52.1) | 22.6 / 35.5 ms | 62.4 ms | 30 of 176 |
| City (map 7) | 59.7 (58.1) | 17.1 / 18.5 ms | 51.3 ms | 3 of 550 |
| Door, in and out | 56.8 (56.6) | 17.3 / 19.3 ms | 460 ms, first entry | 5 of 629 |
| Party screen | 54.8 (52.7) | 23.6 / 41.1 ms | 440 ms, first time | 77 of 864 |

Route 1 was measured in a second run: in the first one the test moved the player in the middle of a step, which left the view
outside the map, all black. The route now stops when the screen is black. Left on maps: a row of frames of 21 to 35 ms on
Route 1, garbage collection (11 to 20 ms) and crossing into another map (51 ms).

**Running on grass** (same day and console, Route 1, tiles 18,2 to 18,23, timers on in both). Each step made 16 sprites for
an animation that uses one, and moved them all several times per frame. Patch `animation_cells` makes those that are used;
the moisture of berry plants far away is no longer placed either (`off_screen`).

| | FPS | 95th percentile | Frames over 20 ms |
|---|---|---|---|
| Before | 56.1 | 23.7 ms | 19 of 168 |
| After, two runs | 59.3, 60.0 | 18.9, 17.6 ms | 6 of 222, 5 of 223 |

The whole stage of the route, which goes on into the next town, is at 57.5 FPS with 28 of 179 frames over 20 ms: what is left
comes mostly with the change of map.

**Start of a battle** (same day and console, first battle after the start, three runs): one frame of 0.54 s, of which 389 ms read
25 images. Most are the same in every battle: cursors, panels and bars of the interface, about 300 ms. Hiding the white of
transparent pixels (no light line around sprites any more) costs 25 ms more there, 389 to 414.

Then, step by step, the longest frame of the first battle:

| Change | Frame | Of it, images |
|---|---|---|
| Before | 588 ms | 412 ms |
| Images read before by the free core (`PortalXPImages.prepare`, `battle_images.rb`) | 354 ms | 172 ms |
| Packed images go to their texture faster | 323 ms | 142 ms |
| Also the wild Pokémon of the map, the tall grass, the window frame and the list of the regional Pokédex (Route 1, two runs) | 266 and 281 ms | 127 and 124 ms |

While the other core reads, in about a second after a map opens, no frame is late (60.3 FPS, worst 16.8 ms).
From a packed image to a texture (mean of 8 times): 512x288 from 10.6 to 6.7 ms, 384x874 from 24.0 to 18.6. What
did not help: writing the texture in its own order of 8x8 blocks, alone, took 10 % longer. Measured per pixel, the search
for hidden pixels at the edges was the slow part (24 to 49 ns of about 65); it now looks at groups of 8 pixels.
A name of a font that is not there cost 10 ms each time, for its line in the log: now it is written once.

**Party and bag** (same day and console, opened for the first time; `menu_images.rb` reads their images while the pause menu
is open): party 517 to 227 ms, of them images 260 to 47; bag 316 to 202, images 122 to 36. Opened again they took 162 and
143 ms before this change.

**After entering a map** (2027-01-02, same console, standing still, two starts of each version, three maps each, 8 s per map):
one frame in ten was late, and sometimes one took 57 ms. Two causes:

| | Before | After |
|---|---|---|
| The sign with the name of the place: 7 ms per frame for two seconds, because every window was built again when told its position, even the same one. Now its sprites move (`window_refresh.rb`) | about 50 of 480 frames over 20 ms | 1 of 367 |
| Ruby's collector: a minor collection went through all that the map had just loaded. Now what survives a full collection counts as old at once, and the steps of a full one are smaller (Ruby patch 0009) | longest 39.4, 39.3 ms | longest 6.0 ms |

Walking, the collector takes steps of about 2 ms and one of 6 to 7 every few seconds. `GC.stat(:time)` cannot tell this per frame:
it adds the time of a whole collection when it ends. Use the command `gc` of the remote probe, which logs each run.
What did not help: giving the collector the time left over in each frame.

**Entering rooms and joined maps** (2027-01-02, same console). Near a door the free core reads the map behind it, its tileset and
its characters (`scanMap`, `map_images.rb`). Longest frame, while the screen is dark:

| Room of the city (map 7) | Before | After |
|---|---|---|
| 13, in the file cache | 221 ms, then four of 24 to 25 in sight | 131 ms, none of those |
| 13, files never opened | 236 ms, then four of 65 to 73 in sight | not measured: they are in the cache since |
| 14 | 154 ms | 71 ms |
| 11 and 10, large tilesets, with and without room for them (up to 2.25 MB if 5 MB of the heap stay free) | 401, 253 ms | 95, 75 ms |

Crossing into a joined map: 62 ms, 42 of them for the sign with its name, whose text was drawn twice (`location_sign.rb`).
Now 39 ms the first time and 24 to 28 after that.

**First attack of a battle** (2027-01-02, same console, Pidgey, Scratch). The sheets of the moves of all Pokémon in the battle are read
by the free core while the player chooses, and the table of animations while the map is dark (`attack_images.rb`):

| Longest frame | Before | After |
|---|---|---|
| The attack | 148 ms (sheet 87, table 26) | 61 ms (sheet 27: to its texture) |
| Opening the list of moves: `get_pixel` copied the whole image, 384x874, to read one color. The engine now reads only that pixel the first 16 times | 94 ms | 36 ms |
| The foe's attack | 77 ms | 40 ms |

**Sharper picture** (2027-01-02, same console). Before, each sprite was shrunk to 62.5 % on its own. Now the game is drawn at its own
512x384, enlarged once to 640x480 in the middle of 800x480, and the display hardware averages it down. The enlargement blends
neighbours: taking the nearest pixel left straight lines with teeth, because every fifth column falls between two pixels:

| Top screen | Models | Size of the game on it |
|---|---|---|
| 800x240 | all but the Old 2DS, XL or not (libctru, `gfxSetWide`) | 640x240: no column is lost, each row is the mean of two |
| 400x240 | Old 2DS | 320x240, each pixel the mean of four |

60.0 FPS on map 7 and map 41 and 59.5 in a battle with the blending; 60.0 on both maps with the Old 2DS mode forced on this console (before
the blending) and, on map 7, with the former size. The start of a battle took 307 ms while pictures were taken (270 before, without).
The buffer of the last picture, 1 MB at this size, now exists only during transitions: kept all the time, it left the check `attack`
without memory. The check now ends with 9.6 MB of linear memory free, 7.5 before this change. No model but the New 2DS XL has been tried. Games of 640x480 are still drawn at 512x384 first: buffers of their
size would take nearly all of the 6 MB of video memory.

**End of a battle** (2027-01-02, same console), longest frames before and after:

| Moment | Before | After | Cause |
|---|---|---|---|
| The foe faints | 115 ms | 45 ms | Essentials opened the cry to measure its length, 106 ms. Now from the file in memory (`sound_length.rb`) |
| Victory | 102 ms | not among the late frames | It asks for `Audio/BGM/../../Audio/BGM/song`, which went to the SD card four times, 59 ms. The engine now answers from memory |
| Back on the map, dark | 95 ms | 92 ms | 39 ms are packed images copied to textures. Open |

The sampling profile blamed `Font#initialize` for the last one: it charges the time of an image to what runs right after it. Time the methods
(`time` in the remote control) before changing anything.

**Packed images to textures, again** (2027-01-02, same console, engine d9930905 against 87aa8326). Both ways ran on the same 88 images of the game, one
after the other, and gave the same pixels. Now palette entries are converted once per strip and written straight in the order of
the GPU, blocks of one color are filled, and hidden pixels are found from the palette:

| Image | Before | After |
|---|---|---|
| 384x874 | 17.1 ms | 10.8 ms |
| 768x384 | 13.3 ms | 6.0 ms |
| 960x384 | 20.8 ms | 10.4 ms |
| 512x384, without hidden pixels | 5.4 ms | 1.1 ms |
| All 88 | 169 ms | 99 ms |

The longest frame at the start of a battle, on sand, one run each:

| Change | Frame | Of it, images |
|---|---|---|
| Before | 272 ms | 136 ms |
| The faster copy | 245 ms | 112 ms |
| Also read before: the ground of the tile the player is on, the arrow of messages, `black_square` | 236 ms | 101 ms |
| Also the shadows and the burst of the ball | 223 ms | 87 ms |

Looking at the ground on each step costs 0.01 ms per frame. Return to the map: 92 to 82 ms. Party and bag gain little, 238 to 227 and 209 to 206.

**MIDI music** (ninth session, 11 songs): 5.5 to 8.3 % of the audio core (core 2). Opening a song takes
0.14 s on average, 0.29 at most, on the game's thread. Opening an Ogg song takes 0.45 to 0.5 s.
