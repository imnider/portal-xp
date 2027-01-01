# Performance

## Target
60 FPS on a New 3DS leaves 16.7 ms per frame. The screen refreshes at about 60 Hz, so more than 60
cannot be shown.

## Baseline
Upstream's measurements on a New 3DS (Essentials v21.1, 2026-11-19), not yet reproduced here:

| Per frame | Route 5 (96 events) | Route 3 (30 events) |
|---|---|---|
| Frame rate | 31.4 FPS | 39.2 FPS |
| Whole frame | 31.8 ms | 25.5 ms |
| `Scene_Map#update` (Ruby) | 28.6 ms | 22.5 ms |
| of which sprite updates | 21.6 ms | 19.1 ms |
| of which map and event logic | 4.3 ms | 1.6 ms |
| Drawing | 2.7 ms | 2.2 ms |

The game is capped at 40 FPS, which hides any headroom on light maps.

## What this means
- The GPU is not the bottleneck; Ruby is. Route 5 needs its Ruby time cut from 28.6 ms to about 13 ms.
- Sprite updates are the main target. Moving them to native code could be enough on its own if they
  drop below about 6 ms. This is an estimate to test, not a result.
- Drawing on the second core saves at most about 3 ms, so it comes later.
- Spikes of about 300 ms (map setup, garbage collection) need separate work.

## Order of work
1. Reproduce the baseline on our consoles.
2. Raise the cap to 60 and check that game speed stays correct. Essentials v21 appears to be
   time-based; verify it.
3. Native sprite updates, then whatever the profile shows next.
4. Garbage collection and loading spikes.

## Measurements
None of our own yet.
