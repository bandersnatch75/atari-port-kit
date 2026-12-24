# Meshes, tracks, poses: made by Python converters

Machine-independent. Data are converted by Python, never by hand; constants shared with the
assembler generated into `build/data/*.i` (FRAMEWORK.md section 4).

- **Track as rings** (Velocity `tools-py/make_track.py` -> `TRACKn.DAT`, `build/data/track.i`):
  a section = a ring of 6 points (wall tops, floor edges, kerb edges), 5 quads to the next ring,
  banked, 128 units a section, loop closed by spreading the residual error; segments in a text
  file (sections, turn, rise, bank, gaps, sky, materials). Limits: 320 sections (DSP memory),
  coordinates +-15000 (`docs/prototype.md`, `docs/design.md`).
- Flat shading baked in Python (static light, 4 levels per material); colour index = base + 32 x
  fog level (Velocity).
- **Track from straights and arcs** (Dangerous `tools-py/make_track.py`): a polygon with rounded
  corners, height profile per straight, loops spliced, a frame per ring, a visibility list per
  camera section. A Catmull-Rom spline jumped in tight curves (6 falls a lap): replaced; bank
  interpolated (`docs/decisions.md`, 2026-11-07).
- Faces merged where a straight section's corners stray < 0.5 px: 440 -> 264 faces, same picture
  (Dangerous menus).
- **Car meshes by levels**: near 120 vertices / 56 faces, middle 104 / 46 from 12 m, rough 32 / 16
  beyond 28 m (Dangerous `docs/design.md`).
- Ships for the mid detail with per-vertex light (`mid_ships.py`), title models with smooth normals
  (`make_title.py`) (Velocity).
- **Skeleton meshes** (Way of the Falcon `tools-py/fdata.py`): 16 bones, ~330 faces a fighter, joint
  quaternions baked per tick; lighter meshes for the bare Falcon (209-248 faces); motion capture by
  `tools-py/mocap.py` (`figures.md`).
- **Precomputed 2D poses** (UNDERCOVER `tools-py/make_figure.py`): boxes on motion-capture joints,
  2D polygons per pose and direction (cars from 64 directions, 2 LODs), geometry split so no face
  crosses another; <1 % of pixels off against a depth render (`docs/car.md`, `docs/figure.md`).
- **World as boxes** (UNDERCOVER `tools-py/make_world.py`): buildings x0 z0 x1 z1 y0 y1 + colours,
  sorted by 32x32-tile cell.
- Converters that also run on the target must give the same bytes: Viewpoint's `make_vp.py` (Python)
  and `conv.c` (Falcon and PC), byte-identical (`scripts/conv_test.sh`); bring-your-own-data:
  `../modules/byod/`.
