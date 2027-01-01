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

