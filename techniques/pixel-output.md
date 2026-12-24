# Pixel output: true colour, 8-bit planes written directly, or chunky + c2p

The Falcon's first choice, and it differs per machine. Per-pixel costs on the real machines
(BANCMEM, Wing Commander RES030 / RES060, 2026-12-05): bare Falcon, a true-colour write to
ST-RAM ~0.37 us, an 8-bit write ~0.17 us, Kalms c2p ~1.1 us a pixel; CT60, TC write ~0.23 us,
8-bit write to fast RAM ~0.02 us, Kalms c2p ~0.13 us a pixel.

## Bare Falcon (16 MHz, no fast RAM)
- **A full-screen chunky + c2p is not viable**: ~70 ms a screen with Kalms' c2p on the real
  Falcon (14 frames/s at most). Velocity H16 320x200: c2p engine 149.7 ms (the generated `c2p8.i`
  125.6 alone), true colour RGB565 36.1, 8-bit spans straight into the planes 41.7 (`docs/prototype.md`,
  2026-10-29); UNDERCOVER: c2p 137.6 of 238.5 ms (2026-12-05); Wing Commander: 83.4 vs 25.4 ms TC.
- **True colour wins when each pixel is written about once** (front to back, `visibility-order.md`):
  Velocity, Wing Commander (real, fight: 59.6 ms TC vs 67.9 8-bit a drawn frame; the 8-bit turn
  gained 2.4 ms because the Videl reads half, its conversion cost 10.7 more), Way of the Falcon.
- **8-bit planes written directly win when the data are bytes and colour budgets are planned**:
  Beast 8-bit dual playfield 41.3 / 37.0 fps vs TC 25.8 / 16.2 (H16, `layers-2d.md`); UNDERCOVER
  flat spans into the 8 planes (16-px group = 8 words of 0/$ffff, masks only at span ends,
  `planar.i` `fill_poly`): 238 -> 156 ms; its chunky + Kalms variant lost on the bare Falcon (H16
  town 50.1 vs 44.3 ms); Dangerous Racing chose 256 colours (writes 7.4 vs ~17 ms in TC).
- Fewer planes: Viewpoint 5 / 6 / 8 planes +0 / +9 / +36 % (bench); VP4 (4 planes) on a stock Falcon,
  VP6 on accelerated ones, chosen by a launcher (2026-11-30). Dangerous 4 planes: real 24.8 vs
  30.0 ms, but the owner kept 256 colours (2026-12-06).
- Fewer pixels: 100 lines in RGB through the Videl's line doubling (Way of the Falcon, `choose_lines`):
  12.5 -> 14.7 fps H16; a narrower view (Dangerous 320 -> 256 px: 20.0 -> 17.9 ms H16).
- Rule of thumb: c2p pays on the bare Falcon only if each pixel is written more than ~5 times a frame
  (from the per-pixel costs above; to be confirmed per game).

## CT60 / 68030 32 MHz + fast RAM
- **Render into an 8-bit (or 16-bit) buffer in fast RAM, then one c2p (or copy)** as soon as most
  pixels change each frame: Kalms c2p of 320x200 H32F 5.0 ms (a 64 KB copy) vs 60.7 for `c2p8.i`
  (UNDERCOVER); CT60 real 7.2 ms to ST-RAM; a 16-bit screen copied from fast RAM 15.3-16.6 ms.
- Way of the Falcon: 16-bit buffer in fast RAM, render 16.8 + copy 10.0 = 26.9 ms H32F; a delta copy
  (changed longs only) loses under Hatari, expected to win on a CT60 (to be confirmed).
- Wing Commander CT60: 19.7 ms TC vs 24.2 8-bit a drawn frame: TC kept.
- The program itself in fast RAM (PRGFLAGS 3): Velocity Ring One 34.3 -> 48.8 fps H32F (2026-12-11);
  BSS long-aligned (+2 to +3 ms otherwise).

## TT
- No RGB565: an 8-bit build (Wing Commander WINGTT; Wing Commander II `FLIGHT8.PRG`, `src/tt8.i`:
  shown 30.7 -> 5.9 ms an image H TT, 2026-12-24); changed 16-byte groups through Kalms' c2p.

## Conversion of only what changed
- Shadow copy, changed 32-px blocks converted (Wing Commander `c2p8.i`); only lines marked written,
  per-line extents: 2.3 -> 0.76 ms; a direct TC path must also update the shadow (stale pixels,
  2026-11-06). Beast TC: unchanged lines skipped, 29.4 -> 36.4 fps.

## Reference code
- Kalms c2p1x1_8 cut into 16-px runs: Wing Commander `src/c2p_kalms.i` (`c2p_run`); 4 / 6 / 8-plane
  and 68060 versions: `~/Downloads/c2p/` (Kalms, MiKRO). In game it gained only 30 % on conversion
  (fragmented zones): never judge on the isolated bench.

## Abandoned
- Blitter for copies or c2p: no gain, CPU and Blitter wait for ST-RAM at the same rate (Beast,
  Viewpoint real: 15.5 / 16.5 ms vs 68030 14.9).
- `c2p8.i` (~450 bytes) does not fit the 256-byte instruction cache; Kalms' (~180) does.
