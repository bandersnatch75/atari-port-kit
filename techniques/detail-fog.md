# Draw distance, detail by distance, fog, detail by machine

## Fog by palette offsets (Velocity)
- Colour index = base + 32 x fog level, 8 levels blended to the horizon colour in the palette
  (or the RGB565 table): fog costs one `add` a section (`docs/prototype.md`, 2026-10-29).
- Far polygons are cheap in pixels, dear in count: fog levels 3-7 = 52 % of polygons, 21 % of spans,
  4 % of pixels. Cut far work by polygon count first.
- Dangerous: fog per 32 m of depth, sky / ground ramps per row (`docs/decisions.md`).

## Detail by distance
- Velocity `-DLOD=k`: one quad for two sections from section k: LOD 8 22.6/26.0 vs 25.6/29.0 ms H16;
  the CPU path keeps full detail (the owner); the DSP path uses LOD 6 (real DSP 26.1 -> 21.4 ms, but
  the race stays bound by the 68030: 22.1 vs 21.9 fps).
- Draw distance (Velocity NVIS 12 / 20 / 30): 21.4 / 25.6 / 29.7 ms H16; NVIS 20 kept.
- Terrain (UNDERCOVER `docs/prototype.md`): 2x2 blocks merged beyond 14 tiles ~156 -> ~107 ms; LOD by
  distance alone (70.5 ms) wiped roads and cracked: merge only blocks of one tile type, flat ones at
  any distance, **stitched** (`lod_stitch`, polygons up to 16 points, half-open rows: watertight,
  checked by a Python model): 101.5 -> 96.5 ms. Roads aligned with 2x2 blocks: 52.7 -> 47.6 ms.
- Objects by levels (Dangerous cars near / 12 m / 28 m; Velocity mid-detail ships within 10 sections
  on fast RAM, arrows beyond; UNDERCOVER figures 4 LODs by camera distance: 5.2 -> 3.6 ms).
- Lighter meshes for the bare Falcon (Way of the Falcon 327-380 -> 209-248 faces: 12.5 -> 16.5 fps H16).
- Abandoned: a far-tower one-shade LOD (already occluded: no gain, UNDERCOVER); visibility settings
  (cone, PVS, distances) measured with little gain (Dangerous).

## Detail chosen by machine
- Options AUTO / OFF / ON, AUTO by the machine (fast RAM, 68060): Velocity horizon band, mid-detail
  ships, arches, textures; UNDERCOVER draw distance Standard / Extended (H32F city 40 / 69 ms) and
  Detail Low (buildings beyond 384 not drawn, half the crowd: H16 city 61.7 -> 52.9 ms; default on a
  bare Falcon in VGA; a shorter Low was judged too short by the owner on real VGA).
- VGA top rows black (UNDERCOVER `VIEW_LOW`): no gain under Hatari, a real-VGA bus gain to be measured.
