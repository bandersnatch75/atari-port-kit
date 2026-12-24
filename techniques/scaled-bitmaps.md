# Scaled and rotated bitmaps (Wing Commander's ships)

Ships as pre-rendered bitmaps (37 views a ship), scaled and rotated exactly as the original's
`SUPERTM.DRV`: 8.8 scale, an 8-bit fraction accumulator, `addx` gives the pixels to write (0, 1 or
more), the same for lines; 0 pixels differ from the original code run in Unicorn
(`~/Projets/wingcommander-falcon`, `docs/prototype.md` "Exact scaling", 2026-10-21; `src/scale.i`
`draw_ship`, `rot_reduced`, `src/scale_enl.i`, `scale_dec.i`, `scale_straight.i`).

## Kept
- Every source pixel read, as the original: ships 12.0 -> 14.9 ms worst step H16, whole render 28.3 ms.
- One generic rotated-reduction routine for the original's 8 handlers (they differ by signs), **16
  versions built at assembly time** (macro `SCL_ROWS`, signs fixed, no run-time tests): 33.6 -> 22.6 ms.
- Profiler-guided (2026-10-22): next pixel inlined instead of `bsr`/`rts` (worst 79.4 -> 48.9 ms),
  variables off a5, segment set-up in registers: -> 41.8 ms. The pixel loops (66 % of the
  instructions, 1.9 cycles each, in the I-cache) cost less than the per-segment code (34 %, 6.7 cycles
  each, read from ST-RAM): "the instruction cache decides".
- Images in a prepared format (`tools-py/wc/make_images.py`); segments inside their extents take a
  no-clip path; 60 % of segments are single points: a shortcut. Compiled glyphs for texts.
- Wing Commander II scenes reuse the same scaler, in bytes (`SCL_BPP` 1): closest picture 286 -> 118 ms.

## Abandoned
- A column table (only written pixels read): slower (a table read in ST-RAM per pixel); carry-skip
  tables (128 KB): not faster; near ships one line in two: rejected by eye (the stripes turn with the roll).
