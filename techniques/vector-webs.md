# Lines and filled webs in bitplanes (Tempest)

`~/Projets/tempest-falcon` (v1.1, `docs/performance.md`, `docs/planar.md`; `src/web_fast.i`, `src/obj_fast.i`).

- **Bitplane web by an EOR pass**: outlines with one pixel toggled per column, then a vertical EOR pass
  fills; the cost does not depend on the lane count; bands in Gray code so each ring is one plane.
  1-4 planes: 9.4 / 12.3 / 17.0 / 23.6 ms H16 (MMU off). Limit: overlapping lanes cancel (even-odd).
- Fast version: per-column extents (clear and EOR only there), real clipping, flat segments in one
  pass with the line, steep lines unrolled: 37 webs mean 16.3 -> 11.2 ms, worst 23.5 -> 14.8; pixel-checked.
- Objects in planes 4-7, the web in 0-3 (index = object x 16 + web); three screens (with two the Videl
  still showed the one being redrawn). Bitplane version 24.3 fps vs 10.9 for the true-colour one (H16).
- Hot loops on `cnop 0,16`: timings no longer depend on code placement.
- A Gouraud web lane = 2 triangles, each vertex projected once (`gouraud.md`).
- Real-Falcon cost of the native web: not measured (to be confirmed).
- Trap: Hatari's MMU emulation made its 68030 too fast (`--mmu off`: 31.1 -> 6.2 MIPS, real 4.5):
  earlier Hatari figures are not comparable.
