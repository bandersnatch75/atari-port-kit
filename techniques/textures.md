# Texture mapping: the 68060 / 68030 + fast RAM, or the DSP on a bare Falcon

Only Velocity has textures so far (`docs/textures.md`). Textures index a ramp of the polygon's
own colour, so fog and flashes keep working; the same pixels are covered as flat (only `frag` ->
`tfrag`), so the span buffer is unchanged.

## CPU, accelerated Falcon (branch `textures-ct60`, 2026-12-11; `src/texture.i`)
- Floor, kerbs, walls, arches of the nearest 13 sections; ships (Gouraud), pads, sky flat; textured
  scenery added little.
- **Perspective-correct**: 1/z, u/z, v/z per point (`tpts`) and along edges (`tedge`: shared edges
  read the same texels, no seam), a division every 32 px, none when z hardly changes; a reciprocal
  table `t_recip` instead of a division (38 cycles on the 68060 vs 2 for a product).
- 64x64 textures, a byte a texel, 3 LODs, a 64-colour ramp per polygon colour; 680 KB of fast RAM.
- H32F Ring One: flat 20.4 ms, first textured 52.2, then 39.7 (25.2 fps) after: affine where z is
  nearly constant (-2.3), fragments of <= 3 px one texel, far kerbs flat, far LODs really smaller
  (97 KB vs 221: the 68060's 8 KB data cache), scenery flat, the perspective step in registers,
  per-polygon gradient steps (not pixel-identical, accepted), one texel for two pixels nearer than
  4 sections. Real CT60: to be measured.
- `-DTEX_PAIR=1` (two pixels interleaved for the 68060's pairing): no gain on Hatari's 68030; for a
  real CT60 only (to be confirmed).
- Abandoned: one texel for two pixels farther (detail lost), a fragment list drawn after the spans
  (-0.3 ms for 54 KB), a division every 64 px (close walls bend).
- The DSP for textures on a CT60: no (host port 1.9 us a word, a 68060 division + 2 products < 1 us).

## DSP, bare Falcon (2026-12-19/20; `src/geom.a56 -DTEXD` -> `geomtx.dsp`)
- The DSP computes the texels and sends them packed 4 a word; the 68030 only copies through a
  256-entry table per colour slot (32 slots, 64 KB) (`render.i` `.trd`/`.trc`, `tx_ramp`).
  Textures 32x32 floor, 16x16 walls, 16 levels (`make_dsptex.py`, `DSPTEX.DAT` 10 KB).
- Per quad an exact setup (N = E1xE2...), per fragment exact at segment ends, linear between;
  1 texel per 2 px near, 1 per 4 px beyond.
- Real Falcon: flat 21.7 fps, all textured 14.0 (frame 72.1 ms, only 4.6 waiting for the DSP: **the
  68030 is the limit**, ~12 us a texel word real vs ~5 Hatari). Kept: **floor only, 12 sections**,
  walls and kerbs flat: real 16.4 fps (flat 21.7); option off by default on a bare Falcon.
- Abandoned: a 16-colour table per slot and write-allocate off: equal under Hatari (30.5 / 30.7 /
  30.9 fps) but slower on the real Falcon (16.4 vs 15.1 / 15.3): never decide on Hatari here.
- DSP memory is shared with the mid-detail ships: not both.

## Other
- Billboards (fast RAM): one every 12-16 sections, 64x64, three levels: +1.8 ms textured H32F.
- A textured sphere from a per-pixel longitude / light table (Velocity menu planet).
- A textured film precomputed offline (`films.md`).
