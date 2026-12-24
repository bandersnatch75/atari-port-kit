# Visibility order: sections, painter, front to back with a span buffer, buckets

Machine-independent. Reference code: Velocity `src/render.i` and `src/geom.a56` (front to back,
v1.5.3); UNDERCOVER `src/ow.s` (`bucket_quads`, `draw_buckets`, `bld_occlude`; v0.8.1).

## Track games: front to back with a span buffer (kept)
- First: painter's order by section, far to near, then the ship. Exact only without hairpins or
  crossings (Velocity `docs/prototype.md`, 2026-10-29).
- Kept: **front to back**, each row keeps its covered intervals (<= 5 a row on the lap, MAXI 16),
  a new span writes only the gaps: each pixel written once, no clear, the sky in the gaps, and
  rewritten only where a polygon was last time in that screen (each screen keeps its previous
  coverage: 3 slots with triple buffering). H16 lap/worst: painter + clear 36.4/38.4 -> front to
  back 32.4/35.1 -> sky only where needed 26.1/29.6 -> clip codes 25.6/29.0 ms; identical to the
  painter reference (Velocity `docs/decisions.md`). Same in Dangerous Racing, with crossings and
  bridges, and a visibility list per camera section capped at build time (PVS 46 -> 34).
- Objects in the front-to-back pass: drawn with their section, before its quads (Velocity). An
  object whose rear overlaps the previous section must go before all the sections it covers;
  in a concave loop before the road; camera under its section's plane: after (Dangerous).
- Convex parts in slabs: the camera's slab selects one of 10 precomputed part orders, no face sort
  (Velocity mid-detail ships, `draw_mid`).
- Abandoned: span writer unrolled by 16 (39.1/43.7 ms) and a fast path for spans hidden by one
  interval (27.4/31.4): both left the 256-byte instruction cache (span loop + writer = 236 bytes);
  occlusion of whole polygons against the span buffer: only 7 % hidden (Velocity).

## Open terrain and buildings: depth buckets (kept)
- Terrain quads sorted into 512 depth buckets (1024 in Extended), drawn far to near; a whole 4x4
  block behind or beside the view skipped (UNDERCOVER `docs/prototype.md`, `docs/drawdist.md`).
- Buildings sorted by the plane between two boxes, each drawn before the first terrain polygon of a
  nearer bucket; cars inserted by scanning the whole order (stopping early drew cars over buildings,
  fixed 2026-12-17).
- **Occlusion by columns**: buildings walked near to far against a cover (rows covered per 4-px
  column), fully covered ones skipped, each drawn only in its uncovered columns, sky skipped under
  cover: city 84.4 -> 61.3 ms H16 with the DSP, same pixels (UNDERCOVER, 2026-12-08).
- Fighters: both fighters' faces bucket-sorted by depth, painter's order: 3.9 % of their area wrong
  against a true z-buffer (mean z 3.5 %, max z 4.5 %, by bone 5.2 %), errors at same-colour joints:
  accepted (Way of the Falcon `docs/prototype.md`, `fight_ref.py --sort`).
- Precomputed models: the order found offline by a z-buffer pass, no sort at run time (UNDERCOVER
  `docs/figure.md`). Sprites: 112 buckets keyed by anchor line, <= 1 ms (Viewpoint `docs/decisions.md`).

## Not tried
- Front-to-back spans for fighters (Way of the Falcon `docs/prototype.md`, "not looked at").
