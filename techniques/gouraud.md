# Gouraud shading: ramps in true colour, runs of one level in 8 bits

Only Velocity has it so far; fast RAM machines only. Its flat faces' code is untouched.

## True colour (Velocity mid-detail ships, option SHIP SHADING, 2026-12-02)
- Light per vertex from the converter (`mid_ships.py` `vertex_light`); per face the light as a plane
  through points 0, 1, 2 (16.16 a pixel and a row, one gradient a face; degenerate faces flat)
  (`render.i` `g_plane`); per pixel a colour from a 32-entry RGB565 ramp dark -> side -> top, with
  32 guards each side (`g_ramp_make`), clamped 0..31 (`gfrag`).
- Ramps cached per team and remade only when fog or the flash changes (15 % of asks): remaking all
  each frame cost 1 ms of 1.9 at 32 MHz (`g_ramp_get`).
- Cost H32F: 35.0 -> 32.7 fps, +2.0 ms (code layout alone moves 0.5 ms). Real CT60: to be measured
  (Velocity hardware test G13, no result yet).
- Decals, clipped and degenerate faces stay flat.

## 8 bits (Velocity title ship, 2026-12-03)
- Smooth normals within 65 degrees (hulls round, edges sharp); the light plane over the triangle,
  each row cut into runs of one level, each run a plain span (`titlescr.i` `ts_gour`, `trifill.i`
  `tri_fill8g`); a face or row within one level stays flat. H32F 15.0 -> 29.4 ms (worst 41.3: 25 fps
  instead of 50).
- A precomputed film can carry Gouraud for free at run time (16 levels, `make_film.py`).

## Traps
- A Gouraud quad as 2 triangles, each vertex projected once, one triangle in registers (Tempest web,
  `g8n_sort`, `g8n_half`: -10 % a frame) (Tempest `docs/native-engine.md`).
- A feature that costs nothing is suspect: look at its picture against the reference (the Amiga port
  of this code showed ships merely darker: `~/Projets/amiga-port-kit/techniques/shading-textures.md`).
