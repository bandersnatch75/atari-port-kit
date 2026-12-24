# Reference renderers: every variant compared to the pixel

Machine-independent, and what makes fast optimisation safe (FRAMEWORK.md principle 4).

- **A Python renderer with the same integers** as the assembler: Velocity `tools-py/track_ref.py`;
  `scripts/proto_check.sh` captures frozen frames (`-DFREEZE=n`) and compares: 0 different pixels
  on 7 ticks for the c2p, true colour and planes engines (`docs/prototype.md`, 2026-10-29). Every
  optimisation since kept pixel-identical; the DSP geometry too.
- The reference also checks invariants (`track_ref.py --check`: guard-band ranges, intervals per
  row, back faces), picks the worst frame, and simulates statistics before writing code (occlusion
  7 %: not worth it) (Velocity).
- Way of the Falcon `tools-py/fight_ref.py`: 0 pixels on 12 ticks (H32F), also with the delta copy
  and in 68060 mode; game logic by `fsim.py` (`scripts/game_check.sh`).
- Wing Commander `tools-py/proto_ref.py` (0 pixels, found an address overflow `y*640` with
  `add.w`); the original x86 code run in Unicorn as the reference of the scaler (`proto_orig.py`);
  `memprof68.py` counts bus words per routine and predicted the real 68030 within ~10 %.
- **Two renderers of the game against each other** when there is no Python one: Dangerous runs the
  DSP and the 68030 on the same frame and compares row runs (`-DDSP_LCHECK=1`), a planted error is
  caught, 3 bugs found; UNDERCOVER compares the DSP and 68030 paths (`scripts/dsp_check.sh`).
- A precomputed film checked frame by frame against its generator (Velocity `make_film.py --check`).
- What has no reference (Velocity's first-person camera) has no pixel check: say so.
- Accepted differences are measured and named: Velocity's per-polygon texture steps moved
  15 000-65 000 pixels by a texel, accepted by eye (`docs/textures.md`).
- **Trap**: `compare_png.py` given two files compared nothing and printed 0 (UNDERCOVER, 2026-12-05):
  compare folders, with a broken witness.
- Rasters cannot be captured under Hatari: rebuild the picture the Videl should show from the raster
  list (Beast `RASTER_SIM`, Tempest `raster_preview.py`), not a hardware proof.
