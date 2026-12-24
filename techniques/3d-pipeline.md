# The 3D pipeline: integer transform, projection, near clip, guard band

Machine-independent: the same integers on the 68030, the 68060, the DSP and in the Python
reference (`reference-renderers.md`). Reference code: Velocity `src/render.i` (`render_frame`,
`xform_all`, `xform_pts`, `draw_sections`, `poly`, `frag`; v1.5.3) and `src/geom.a56` (DSP).

## Kept
- **Fixed point**: matrices in 1.14 (9 `muls` a point), projection by a truncated `divs` only when
  z >= ZNEAR, edges in 16.16 with +0.5, half-open spans (Velocity `docs/prototype.md`, 2026-10-29).
  Way of the Falcon: sub-pixel edges in 12.4 (`docs/prototype.md`, 2026-11-24).
- **Near-plane clip** (Sutherland-Hodgman) per polygon, then a trivial reject against the view,
  edge tables (edges going down = right side, going up = left side), spans clamped to the view.
- **No 2D polygon clipping, a guard band instead**: clipping moved shared edges and left seams
  between floor quads; screen coordinates are kept below +-1140 over the lap (checked by
  `track_ref.py --check`), limit +-16384 (Velocity `docs/prototype.md`).
- **A shared edge crossing the near plane is cut from the point behind the plane**, whatever the
  direction: each polygon cutting from its own end gave seams (one unit at the near plane = 5 px)
  (Velocity `docs/design.md`, 2026-11-06).
- **Clip codes per point**, computed once in the transform (x<VX0, x>=VX1, y<VY0, y>=VY1, behind);
  quads accepted / rejected by AND / OR of 4 words: 26.1/29.6 -> 25.6/29.0 ms H16 (Velocity).
- **Back faces**: none needed for a track (their spans come out empty); for objects an exact test,
  triangle area <= 0, for a quad both halves <= 0 (twisted quads): 57 % of ship faces drew nothing
  before; 31.4/35.9 -> 30.5/35.3 ms H16, same pixels (Velocity `docs/decisions.md`).
- **Bounding sphere** before projecting an object (behind camera, beside the view): Dangerous
  Racing's car 27.1/45.0 -> 23.6/40.7 ms H16, same pixels (Dangerous `docs/decisions.md`).
- The cost is per polygon (clip, edge setup), not in the matrix products: transform 0.8-1.3 ms of
  7-8 ms of geometry (Velocity `docs/prototype.md`).
- 24.8 maths on the 68030 / 68040: 64-bit `muls.l` / `divs.l`, exact to the original's truncation;
  the 68060 lacks them and needs its own path (Wing Commander `docs/prototype.md`).
- Precomputed per-model tables: F << 14 / z per model, vertices stored as (x, y cos, z, y sin):
  2 `muls` and the `divu` less a vertex (Dangerous menus, `docs/decisions.md`).
- Terrain: a vertex grid projected once a frame by incremental transform, 1089 vertices 1.4 ms H16
  (UNDERCOVER `docs/prototype.md`, 2026-12-05); grid offsets are signed words, so at most 60x60.

## Cameras
- Chase camera behind and above, looking ahead; a path record per 50 Hz tick (camera section,
  position, 1.14 matrix) (Velocity). A camera matrix smoothed directly, no angles; no smoothing in
  loops (the lag opened a gap at the near plane) (Dangerous, 2026-11-07).
- The near plane must never meet a wall: camera boom ray-tested against building boxes grown by
  12 units (UNDERCOVER `docs/decisions.md`, 2026-12-06).
- A higher view as a shear (horizon row moved down the screen) rather than a pitched camera: the
  projection stays the shared exact one (UNDERCOVER, helicopter view).
- The renderer draws only ahead: intro cameras limited to ~35 degrees aside (Velocity `docs/design.md`).

## Traps
- Hatari counts `muls` / `divu` cheap: a horizon's `divu` cost 3.4 times more on the real Falcon
  (Dangerous `docs/decisions.md`).
- Edge division by a table of inverses: slower on the 68030 (23.3 -> 27.2 ms H16), loop out of the
  I-cache, table in ST-RAM; `divs.w` for short edges also slower (Way of the Falcon `docs/prototype.md`).
  On the 68060 a reciprocal table wins (division 38 cycles, product 2: Velocity `texture.i`).
