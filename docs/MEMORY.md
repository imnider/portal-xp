# Memory

How the engine fits RPG Maker XP games, made for PCs, into a New 3DS. Everything here is in the engine
and works for any game, except where it says otherwise. Code: `engine/3ds/display/`.

## What there is
| Memory | Size | Holds |
|---|---|---|
| Heap | 75 MB | Ruby and the game's data, images over 1024 px or over 512 px both ways, recently loaded images, textures put away |
| Linear memory | 40 MB | Textures, vertices, decoded sounds |
| VRAM | 6 MB | The screens, and bitmaps the game draws on |

A texture takes 4 bytes per pixel, and its sides are rounded up to a power of two: a 512x384 screen takes
1 MB. Essentials v21.1 uses 20 MB of textures in a battle with the bag open. Essentials also
lost 2 MB at a time on the map: see [Images that Essentials never frees](#images-that-essentials-never-frees).

## Techniques
| Technique | What it does | Result |
|---|---|---|
| Packed images (`packedimage.h`) | Every PNG is packed while it is read, 32 rows at a time: one byte per pixel and a palette for those rows. Same colors; rows with over 256 colors stay as they are. Images over 1024 px (tilesets), or over 512 px both ways (attacks), cannot be textures that the game draws into and stay like this; smaller ones go straight to their texture, 32 rows at a time, and are packed only for the image cache. | `Outside` tileset: 16 MB to about 4. An attack animation of 960x1000 with many colors loads with 3 MB of heap in pieces of 64 KB |
| Shared images (`bitmap.cpp`) | Bitmaps of the same packed file share it until one changes. | A door loads each tileset once, not three times |
| Linear memory of 40 MB (`main3ds.cpp`) | libctru's default is 32. The heap gets the rest. | |
| Putting textures away (`storeUnused` in `gl3ds.cpp`) | When a texture does not fit, those unused for the longest time are packed into the heap. They come back when something draws or reads them. 6 MB of heap stay free for the game. | 60 MB of bitmaps work in 40 MB. In a battle, 8 textures of 8 MB took 1.5 MB |
| Closing gaps (`compactLinear`) | Free memory in small pieces is useless for a large texture. Textures slide together. | A 1 MB texture failed with 6 MB free; now it fits |
| Bounded tile atlas (`tilerenderer.cpp`) | Map tiles not seen for 120 updates give their place away. Before, a page of 4 MB was added for every 1,024 different tiles and never given back while the tileset was in use. | 2,710 tiles in 2 pages |
| Image cache (`bitmap.cpp`) | Up to 12 MB of recently loaded images, packed, up to 6 MB each: in linear memory while 10 MB stay free for textures, else in the heap while it has 10 MB. The oldest go one by one when a texture needs the room, later if they were asked for again before. Writing an image file forgets only that image. | Second battle: its 28 images take 117 ms, not 1870 (emulator). Tilesets stay when entering a house |
| Images read before they are needed (`ImagePreparer`, `bitmap.cpp`) | `PortalXPImages.prepare(names)`: the free core of a New 3DS reads and packs them into the heap, one at a time, and the game's thread adds each to the image cache. It stops while memory is short, by the same rule as that cache. | First battle: its images take 142 ms, not 412 (console) |
| Files being copied to the cache (`filecache.cpp`) | Up to 1.5 MB in the heap, for a second or two. Beyond that they are not copied. | |
| Map files (`filesystem-binding.cpp`) | Contents of the last map files, up to 1 MB, as they are on the card. | |
| Drawn texts (`TextCache`, `bitmap.cpp`) | Up to 1 MB of texts of up to 256 px as textures. | Drawing a letter again: 0.45 ms to 0.20 (emulator) |
| Nothing black for reuse (`texpool.cpp`) | A texture that got no memory is not kept for the next bitmap. | |

## Images that Essentials never frees
Each map animation (grass, dust) asks for its image, and the game gives it back only once for all those
playing at the same time. With two, as when walking on grass, the image stays. The next battle empties
the game's cache, so another copy is loaded: 8 copies of 2 MB, some of them put away, after an 11 minute
session on the console (2027-01-01). The game keeps a list of them, so the engine cannot know that they
are not needed. `converter/patches/essentials-v21/animation_references.rb` gives back every request.
Other games made with v21 get it too; other versions have not been looked at.

## Large images with many colors
Attack animations are sheets of cells of 192x192. In Essentials, `Fire3` and `Heal3` are 960x1152, taller
than a texture, with thousands of colors, so packing does not help: 3.8 MB. `Focus Energy` uses `Fire3`,
and closed the game after 13 minutes (2027-01-01) with 12 MB of heap free in pieces. Loading was only the
first problem: each of the up to 60 sprites of an attack then took its own texture of 960x1024, 4 MB.
For any image of any size:
- **Storage** (`PackedImage::Block`): strips with many colors go to linear memory while 10 MB stay free
  there. Every strip uses the other memory if the first has no room.
- **Drawing** (`BitmapPrivate::Part`): a sprite shows a texture of the size of its `src_rect`, shared by
  all sprites that show the same part. 4 MB of recent parts are kept.
- **Images that cannot be drawn into** (`gl3dsCanDrawInto`): the GPU draws only into VRAM, which is two banks of
  3 MB. A texture of 1024x1024 takes 4 MB, so copying, recoloring or drawing into a bitmap over 512 px in both
  directions did nothing. Attacks with a recolored sheet were invisible: 62 images of Essentials and 168 of Añil have
  sheets of that size. Such bitmaps now stay in main memory like those over 1024 px. Sprites take a texture for
  the cell they show, planes and transitions one for the whole image. Dragon Breath needs 0.3 MB of textures
  instead of 10.
- **Lost images are failures**: every check fails when the engine reports an image or texture it could not show whole
  (`--allow-lost-images` in `azahar-smoke.sh` for the one that fills the memory on purpose), and `scripts/px logs`
  prints those of a console session. An image read with parts missing is not kept for the next time.
- **No room anywhere** (`PackedImage::allowGaps`): after freeing caches and collecting garbage, strips that
  do not fit are transparent and `mkxp-stderr.txt` says so. The game goes on.

`check attack` plays Focus Energy, Morning Sun, Explosion and Silver Wind: the sprites of the first three
take about 1 MB of textures in all. The version of that session fails there with the message of the console.

## When the heap is full
Ruby and the libraries also ask for blocks, and without one the game closed with no message. Now `malloc`
and its family continue in linear memory (`engine/3ds/platform/memory3ds.cpp`), where 10 to 20 MB are
usually free. The first time, `mkxp-stderr.txt` says `continuing in linear memory`. A crash by an uncaught
exception or `abort` is now written there too, as `fatal:`.

## When a texture does not fit
In this order, until it does: free disposed bitmaps kept for reuse, wait for the GPU to release what it
used, drop the image cache, put textures away (6 MB more than needed, since screens ask for several in a
row), close gaps. If all fails, the texture is empty and `mkxp-stderr.txt` says `no linear memory`.

## Checks
| Check | Shows that |
|---|---|
| `check engine` | Packed images, fragmented memory (texture and heap) and more bitmaps than fit keep every pixel |
| `check tile` | The atlas stays bounded and tiles come back right |
| `check doors` | The largest tilesets load with 10 MB of heap taken away |
| `check battle` | The bag opens in battle with 24 MB of textures taken away |
| `check grass` | Animations at the same time leave no image behind (5 of 5 stayed without the patch), and the image is ready before the first step on grass |
| `check attack` | The attacks with the largest images play with 12 MB of heap in pieces |
| `check leak` | Menus, battles, a capture and whole maps leave no textures behind |

On the console, `session-log.txt` records memory every 10 seconds, textures by size, and every minute the
bitmaps still alive with the code that made them.

## Ideas not used
- **16-bit and compressed texture formats** (RGBA5551, RGBA4, ETC1): a half or less of the memory, but
  they change colors or transparency. Kept for the Old 3DS, if at all.
- **RGB8 for images without transparency:** a quarter less, no loss. Only for bitmaps never drawn on,
  which the engine cannot know when it loads them.
- **Collecting Ruby's garbage more often:** each full collection stops the game for about 0.5 s.

## Ruby's own leak on 32-bit processors
`super` made a call info object each time, and with receivers of different classes the method tables kept them all
(`TODO: equality` in Ruby 3.1). With the timers of the remote control on, the console ran out of memory after about 20
minutes. Fixed by Ruby patch 0008: no object more in 2,100 frames. The engine check `super_leaves_nothing` guards it.
To look for such leaks: `scripts/px remote say internals` twice, with time between them.
