# 2D layers, parallax, pre-shifted data, dirty rectangles

## Beast: 8-bit dual playfield (`~/Projets/beast-falcon`, `docs/plain-prototype.md`, `docs/optimisation.md`, 2026-10)
- Planes 0-4 background, 5-7 foreground, priority by the palette ((f<<5)|b): layers written without
  masks; objects in the indexes the layers never produce; objects behind the foreground drawn after the
  layers where opaque AND sky AND planes 5-7 are zero. H16: 41.3 / 37.0 fps against 25.8 / 16.2 in true
  colour (the background is 3.2 times fewer bytes).
- **Fine shifts precomputed** (16 versions; later only those used: PLAIN.DAT 9.43 -> 5.88 MB) and
  recomputed at load time rather than stored (`../modules/packages/`).
- Steps to 50 fps, each pixel-identical: foreground OR'ed in registers, wall merged with the background,
  3 planes where planes 3-4 are constant, zero cells not rewritten, loops in the I-cache (54.6 / 48.8 fps);
  dirty groups per line and per screen, 2 planes per long: 21.4 -> 17.2 ms.
- Abandoned: background hidden by the foreground, single-pass undergrounds, objects culled under opaque
  tiles (I-cache spills and test costs); slow bands at 25 Hz ("horrible", the owner).
- "Performance" mode: a banner, no airships, 2-plane clouds: 18.3 -> 14.0 ms.
- True colour parallax: each line copied from a 960-px band at its own offset; opaque segments
  (x, length, pixels) instead of masks: 23.5 -> 27.8 fps.

## Viewpoint: pre-shifted floor (`docs/decisions.md`, 2026-11)
- 16 ring buffers, one per fine shift (3.4 MB, 2.5 MB at 6 planes), cells built while scrolling, a
  movem copy: 965 -> 329 ticks per 100 frames. Planes 6-7 always 0: copy planes 0-5 only (14.9 -> 11.2 ms).
- A half-speed back layer in pre-shifted ring buffers + a masked front layer: 28 vs 50 ms for masked tiles.
- Triple buffering: about +22 % frames.

## Dirty rectangles and tiles
- Wing Commander: per screen, ship rectangles (original box + 1, merged), only windows cleared, the
  cockpit restored from a pre-converted copy: 35.9 -> 30.9 ms.
- Wing Commander II: 16x8 tiles per screen instead (~30 objects, no merging): drawing 39.1 -> 18.3 ms.
- Tempest: clearing by 8-line bands of extents; each screen lists what it drew, erased two frames later.
- Logic at a fixed rate, a late drawn frame skipped (Wing Commander `disp_skip`).
