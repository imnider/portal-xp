# Memory

How the engine fits RPG Maker XP games, made for PCs, into a New 3DS. Everything here is in the engine
and works for any game, except where it says otherwise. Code: `engine/3ds/display/`.

## What there is
| Memory | Size | Holds |
|---|---|---|
| Heap | about 76 MB | Ruby and the game's data, images over 1024 px, textures put away |
| Linear memory | 44 MB | Textures, vertices, decoded sounds, recently loaded images |
| VRAM | 6 MB | The screens, and bitmaps the game draws on |

A texture takes 4 bytes per pixel, and its sides are rounded up to a power of two: a 512x384 screen takes
1 MB. Essentials v21.1 uses 20 MB of textures in a battle with the bag open. Textures were seen to grow
from 11 to 33 MB on the map during an 11 minute session on the console. The cause is not known yet.

## Techniques
| Technique | What it does | Result |
|---|---|---|
| Packed images (`packedimage.h`) | Images over 1024 px (tilesets) cannot be textures. They are packed while the PNG is read: one byte per pixel and a palette for every 32 rows. Same colors; rows with over 256 colors stay as they are. Small blocks, so fragmentation does not matter. | `Outside` tileset: 16 MB to about 4 |
| Shared images (`bitmap.cpp`) | Bitmaps of the same packed file share it until one changes. | A door loads each tileset once, not three times |
| Linear memory of 44 MB (`main3ds.cpp`) | libctru's default is 32. Packed images freed the difference in the heap. | |
| Putting textures away (`storeUnused` in `gl3ds.cpp`) | When a texture does not fit, those unused for the longest time are packed into the heap. They come back when something draws or reads them. 6 MB of heap stay free for the game. | 60 MB of bitmaps work in 44 MB. In a battle, 8 textures of 8 MB took 1.5 MB |
| Closing gaps (`compactLinear`) | Free memory in small pieces is useless for a large texture. Textures slide together. | A 1 MB texture failed with 6 MB free; now it fits |
| Bounded tile atlas (`tilerenderer.cpp`) | Map tiles not seen for 120 updates give their place away. Before, a page of 4 MB was added for every 1,024 different tiles and never given back while the tileset was in use. | 2,710 tiles in 2 pages |
| Image cache (`bitmap.cpp`) | Up to 10 MB of recently loaded images, only while 8 MB are free. First to go when memory is short. | Grass animation: 275 ms to 17 in the emulator |
| Nothing black for reuse (`texpool.cpp`) | A texture that got no memory is not kept for the next bitmap. | |

## When a texture does not fit
In this order, until it does: free disposed bitmaps kept for reuse, wait for the GPU to release what it
used, drop the image cache, put textures away (6 MB more than needed, since screens ask for several in a
row), close gaps. If all fails, the texture is empty and `mkxp-stderr.txt` says `no linear memory`.

## Checks
| Check | Shows that |
|---|---|
| `check engine` | Packed images, fragmented memory and more bitmaps than fit keep every pixel |
| `check tile` | The atlas stays bounded and tiles come back right |
| `check doors` | The largest tilesets load with 10 MB of heap taken away |
| `check battle` | The bag opens in battle with 24 MB of textures taken away |
| `check leak` | Menus, battles, a capture and whole maps leave no textures behind |

On the console, `session-log.txt` records memory every 10 seconds, textures by size, and every minute the
bitmaps still alive with the code that made them.

## Ideas not used
- **16-bit and compressed texture formats** (RGBA5551, RGBA4, ETC1): a half or less of the memory, but
  they change colors or transparency. Kept for the Old 3DS, if at all.
- **RGB8 for images without transparency:** a quarter less, no loss. Only for bitmaps never drawn on,
  which the engine cannot know when it loads them.
- **Collecting Ruby's garbage more often:** each full collection stops the game for about 0.5 s.
