# Techniques on the Falcon030 / CT60 / TT: what was tried, kept, abandoned

One file per technique: the variants tried with their measured figures, the one kept, the ones
abandoned and why, the reference code (project, file, version or date), the traps. Every claim
has its source in parentheses; a deduction not measured says "to be confirmed". Techniques are
catalogued per machine (the owner, 2026-12-24): the Amiga's are in
`~/Projets/amiga-port-kit/techniques/`, which links here for what does not depend on the machine.

**Figures**: "H16" = Hatari Falcon 68030 16 MHz, ST-RAM only; "H32F" = Hatari 68030 32 MHz +
fast RAM (`--ttram 64 --addr24 off`, it stands for a CT60); "real" = the owner's Falcon 16 MHz
(TOS 4.04); "CT60" = a real CT60 (68060). **Hatari is optimistic**: the real 68030 is ~1.9 to
2.4 times slower on drawing (Wing Commander x2.1, Tempest x1.93, Way of the Falcon x2.4,
UNDERCOVER ~1.9, c2p ~2.5), the real DSP ~2 times slower than Hatari's, `muls` / `divu` much
dearer, and Hatari steals no bus for the Videl. Never decide between two close variants on
Hatari alone (Velocity's 16-colour texture table: equal under Hatari, slower on the real Falcon).

## Machine-independent (born on the Falcon; the Amiga kit links to these)
| file | one line |
|---|---|
| `3d-pipeline.md` | integer transform, projection, near-plane clip, guard band instead of 2D clipping, back faces, clip codes, cameras |
| `visibility-order.md` | sorting by track sections, painter's order vs front to back with a span buffer, depth buckets, occlusion |
| `meshes-converters.md` | track, mesh and pose formats made by Python converters |
| `reference-renderers.md` | Python renderers with the same integers, every variant compared to the pixel |

## The Falcon's own
| file | one line | machines |
|---|---|---|
| `pixel-output.md` | true colour, 8-bit planes written directly, or chunky + c2p: which wins where | bare Falcon / CT60 / TT |
| `dsp-geometry.md` | the DSP as a geometry coprocessor: when it pays, the host port, real vs Hatari | bare Falcon |
| `gouraud.md` | Gouraud in true colour (ramps) and in 8 bits (runs of one level) | fast RAM |
| `textures.md` | perspective texture mapping by the 68060 / 68030 + fast RAM, and by the DSP on a bare Falcon | all |
| `detail-fog.md` | draw distance, LOD by distance, fog by palette offsets, detail chosen by machine | all |
| `sky-horizon.md` | sky gradients rewritten only where needed, horizon panorama bands | all |
| `rasters.md` | palette and address changes during the frame (Timer B): clean on a real Falcon in RGB if done right | bare Falcon, RGB |
| `films.md` | precomputed films and turning objects replayed as runs | all |
| `layers-2d.md` | 2D layers, parallax, dual playfield in 8 bits, pre-shifted data, dirty rectangles and tiles | all |
| `scaled-bitmaps.md` | ships as pre-rendered bitmaps scaled and rotated exactly like the original | all |
| `vector-webs.md` | lines and filled webs in bitplanes by an EOR pass | bare Falcon |
| `figures.md` | animated people: real-time skeleton, or precomputed 2D poses | all |

Related: `../FRAMEWORK.md` section 3 (choosing an engine), section 7 (optimisation);
`../framework/palette-safety.md`; palette writes `../modules/palette-vbl/`.
