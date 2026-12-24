# Animated people: a real-time skeleton or precomputed 2D poses

## Real-time skeleton (Way of the Falcon, `~/Projets/way-of-the-falcon`, v0.2, `docs/prototype.md`, `docs/mocap.md`)
- 16 bones, quaternions per tick (136 bytes a pose), 5-tick nlerp blends, rigid faces per bone (no
  skinning), one light per face (16 levels); bucket sort, painter's order (`visibility-order.md`).
- Bones on the DSP on a bare Falcon (`geo.a56`: the 68030 sends ~170 words; 12.6 -> 5.8 ms H16; 33 ms
  gained on the real Falcon); CT60 / TT keep the 68030.
- 16-bit buffer in fast RAM + copy: 26.9 ms H32F; bare Falcon: direct into the hidden screen, 100 lines
  in RGB, three screens, short spans by a jump into 7 long moves: 16.6 -> 21.1 fps H16; real v0.2
  7.7 fps (Hatari 2.4 times too fast).
- Motion capture: `tools-py/mocap.py` BVH / ASF-AMC -> 16 bones (retarget error 1.2 cm mean), baked to
  59 KB, loops, feet planted by IK; ACCAD (CC BY 3.0) and CMU clips; tempo raised 1.2-1.4x.
- Python reference `fight_ref.py`: 0 different pixels.

## Precomputed 2D poses (UNDERCOVER, `~/Projets/openworld-falcon`, v0.8.1, `docs/figure.md`, `docs/car.md`)
- 13 boxes on motion-capture joints (ACCAD), 16 poses a cycle, 2D polygons precomputed from a fixed
  camera angle, scaled to the feet's depth (one `divs.l` + `muls` per coordinate); real 3D (16 bones,
  ~80 faces + sort) and sprites rejected (2026-12-06). Feet do not slide: the animation advances by the
  ground covered.
- Faces drawn by a small-polygon fill in registers (1/dy table): 3.6 -> 2.9 ms (2-3 px off against the
  general fill); 4 LODs by camera distance.
- People and animals from 16 directions (`make_npc.py`, 1.37 MB): 1.3 ms a person in sight.
- Cars the same way from 64 directions, 2 LODs.
