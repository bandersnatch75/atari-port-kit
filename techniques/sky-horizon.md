# Sky and horizon: gradients written only where needed, panorama bands

## Sky gradient (Velocity, `docs/design.md`, `docs/prototype.md`)
- A 512-row vertical gradient, horizon row from the camera's pitch (slides with pitch, not tilted
  with bank). The renderer rewrites a row's gaps only when its colour changed since that screen's
  last frame, else only where a polygon was (`render.i` `draw_sky`, `sky_horizon`; DSP `dsky`):
  ~1-2 ms where the horizon moves. A whole-screen sky would cost 8-12 ms at 16 MHz (estimate).
- UNDERCOVER: a full sky clear 8.0 ms H16; restored only from the top row painted last time in that
  screen: 35.5 -> 33.9 ms; skipped under building cover. Day and night by interpolating 4 palettes,
  0.75 ms once a game minute (`docs/decisions.md`).
- Dangerous: sky / ground ramps per row from tables (no `divu` per row): horizon 0.8 -> 0.6 ms H16.
- Untouched sky pixels are never erased, so overlays drawn on them cost little (Velocity mini map +0.3 ms).

## Horizon band (Velocity, 2026-11-02/03)
- A panorama per planet, 1024 px a turn, up to 64 rows above and 16 below the horizon, scrolled by the
  camera heading; rows stored 1344 px wide (the first 320 repeated: a span never wraps); a per-8-px
  table tells scenery or gradient; copy unrolled by 8 (`band_copy`, `band_span`, `band_row`). Built
  by `make_band.py` from the owner's pictures (seam matched, crossfade).
- Cost H16: +3 to +5.5 ms a frame; real Falcon 22.5 fps. **The owner's decision (2026-11-07): the band
  on accelerated Falcons only**, the gradient alone on a bare Falcon; none in two-player.
- Abandoned: skipping the sky when only the band moved (36 % fewer pixels, no time saved: I-cache);
  coarser band steps (the band jumped).
- Way of the Falcon: a procedural 180-degree panorama, only its lowest 76 rows visible; halved in width
  without fast RAM (9.2 -> 7.6 ms H16).

## By rasters
- Sky / ground gradients by Timer B palette changes in a 4-plane view (Dangerous, real 29.5 vs 24.8 ms
  without): not kept in the game. `rasters.md`.
