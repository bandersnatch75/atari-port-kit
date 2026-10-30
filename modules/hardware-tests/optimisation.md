# Optimisation towards 50 fps (branch optim-50, 2026-10-09)

## Findings (Hatari measures, scripts/bench50.sh: one tick per frame)
- **Memory is the limiting factor**, not the instructions: copying 36000 bytes costs
  9 ms (`move.l` or `movem.l`, the same), writing them 4.5 ms, an equivalent computation without memory
  0.3 ms. About 0.13 us per byte read or written: a 20 ms frame = ~155 KB of traffic.
  So **read and write fewer bytes**; unrolling the loops is useless.
- The **instruction cache** (256 bytes) matters: an unrolled copy that is too long (`rept 18`
  twice) reloads its code from memory (background 8.3 -> 11 ms); short loops fit in it.
- The **data cache** helps repeated reads (an empty tile read again at each column): in the
  forest, each column reads a different tile.
- With two alternate screens, each is two ticks behind: one tick per frame does not reduce
  the number of background lines that change (37.7 -> 38.9 fps only).
- Worst case: the **dense forest** (`-DCAM_DEPART=576`), no empty tile in the foreground
  (78 % empty tiles on average over the map).

## Results (fps, plain at the start / forest)
| step | plain | forest |
|---|---|---|
| start | 38.9 | 38.9 |
| A: foreground, OR in the registers (the screen is written only once) | 45.5 | 39.3 |
| C: wall merged with the background (reads the background in fond8, not in the screen) | 47.6 | 41.3 |
| B: background in 3 planes on the lines with constant planes 3-4 (colours in blocks of 8) | 48.8 | 42.3 |
| D: foreground, cells already zero not rewritten (marked by the objects) | 53.9 | 41.4 |
| F: moon and airships not drawn in the dense forest (16-138 pixels lost; `-DCIEL_FORET=0`) | 53.7 | 47.9 |
| G: `dessiner_fixe` (hero, energy) as a loop: its code fits in the instruction cache | 54.6 | 48.8 |

Each step gives a rendering identical to the pixel (scripts/freeze.sh + tools-py/compare_png.py,
plus 15 fight captures compared with the version before the optimisations).
Attempts without gain (cancelled): the mode of `dessiner_objet8` in a register (drawing the objects
is limited by its memory accesses); marks per group (moon, energy) instead of whole lines for B (the cost
of the tests per group cancels the gain).

## Remaining profile (forest, ms per frame) and leads
background 7.0; foreground 8.5; wall 2.3; hero 0.9; energy 1.1; sound ~0.3 (sky: 0 in the dense
forest, its objects cost ~6 fps there: their drawing, the full copy of lines 14-69 and
the marking of the foreground's cells).
- **Background hidden by the foreground** (tried on 2026-10-09, abandoned): in the forest 56 % of the
  background's groups are entirely hidden line by line (43 % by slices of 5 lines, 25 % by
  rows of tiles). Attempt: an opacity table of the tiles per slice of 5 lines, coverage
  computed by the foreground (drawn before the background), hidden groups skipped and tracked per screen
  (stale ones copied when they become visible again). Identical rendering, but slower (forest
  41.4 -> 38.3 fps): lines 0-69 (energy, moon, airships) and those of the hero are
  "to redraw" at each frame and must be copied whole (object leftovers would
  show under the tiles), and the background's code no longer fits in the instruction cache.
- Sky (moon, airships) and energy: redrawn at each frame because the sky's lines
  change at each tick.
- Caveat: Hatari simulates neither the bus stealing by the video nor the exact speed of the ST-RAM;
  the real Falcon will probably be slower. A measure on a real machine will tell the margin.

## Tools
- `scripts/bench50.sh`: measure at 50 fps (plain and forest); `-DBENCH=2`.
- `scripts/freeze.sh [folder]`: 12 reference captures (`-DFIGE=n`: one tick per frame then
  a frozen frame); `tools-py/compare_png.py ref other` (comparison in RGB: the colour indexes
  may change).

## Measure in game (2026-10-10, full game)
`scripts/bench50.sh` only measures the plain, without the objects added since (door, monster,
enemies...). `scripts/mesure50.sh` measures in the real game loop of each level
(`-DMESURE=n`): number of frames at 50 / 25 fps, average work per frame (ticks + rendering, 200 Hz
clock on average) and profile per routine. The game is already adaptive (as many ticks as VBLs
elapsed): it goes to 50 fps as soon as the work fits in 20 ms.

| level | fps | work (ms) | main items (ms) |
|---|---|---|---|
| plain (start) | 25.1 | 22.9 | background 7.8; sky 4.4; foreground 3.1; wall 2.2; energy 1.6; monster 1.1 |
| plain (fight, statue) | 39.9 | 18.7 | background 6.4; sky 3.5; wall 2.3; foreground 1.7 |
| dense forest | 28.0 | 22.1 | foreground 8.2; background 6.3; wall 2.5 |
| tree house | 25.0 | 23.4 | underground 19.1; hero 1.5; tick 1.4 |
| underground of the well (zone 2) | 25.0 | 24.2 | underground 18.8; hero 2.5 |
| castle | 25.0 | 27.1 | underground 21.8; energy 2.4 |
| jetpack | 25.0 | 25.5 | underground 19.4; tick 2.1 |
| final plain | 27.5 | 22.4 | background 7.6; sky 4.5; foreground 3.7 |
| well (descent) | 50 | 14.1 | underground 8.8 (black background) |

(Work at 25 fps: 2 logic ticks per frame; at 50 fps, only one.)
Underground with a background (tree, castle, jetpack): `dessiner_souterrain` writes the whole screen
twice (tiles in planes 5-7, then planes 0-4 = background combined with the band's colour under
the opaque pixels of the tiles, mask read back from the screen): ~150 KB of traffic per frame.

## Plain: steps of 2026-10-10 (measured in game, one tick per frame: `MESURE_OPT=-DMESURE_1T`)
`-DMESURE_1T` forces one tick per frame: the work of a frame at 50 fps (at 25 fps, two
ticks per frame make more lines to redraw). Average work per frame (ms):

| step | plain (1) | fight | forest | final | walking (2) |
|---|---|---|---|---|---|
| start | 21.4 | 18.9 | 21.0 | 21.2 | - |
| H: transparent groups skipped (objects, hero, energy: screen neither read nor written) | 19.0 | 17.4 | 20.1 | - | - |
| I: groups dirtied per line and per screen (`invalider_g`) instead of whole lines | 18.7 | 14.8 | - | - | - |
| J: wall, opaque groups (background not read) or transparent (wall not read) | 18.2 | 14.2 | 19.6 | 18.0 | 22.5 |
| K: objects, hero, energy, wall: 2 planes per instruction (long words), flags in a register | 17.2 | 13.7 | - | - | 22.0 |

(1) AUTOTEST=1: 75 % walking. (2) AUTOTEST=4: left all the time (towards the forest), the worst
case: background 7.4, foreground 7.3, sky 1.6, dead tree 1.2, wall 1.8, energy 1.0.
I: each object (`dessiner_objet8`, `dessiner_fixe`, `dessiner_derriere`) adds its range of
groups to the line (`sales1/2`, SALE bytes from `derniers1/2`); `dessiner_fond` only copies
those groups (5 planes) if the shift has not changed, otherwise the line in 3 planes (fond3) plus the
planes 3-4 of the dirtied groups. The sky no longer invalidates lines 14-69 as a block.
Identical rendering at each step: `scripts/freeze.sh` (54 captures: plain, forest, zone 4, fight,
final plain, tree, zone 2, castle, jetpack; `SRC=folder` for the reference version).
Attempt without follow-up: horizontal period of the background's lines (2 plain lines out of 200).
Attempt without follow-up (2026-10-10): objects behind the foreground not drawn where entirely
opaque tiles cover them (table per tile, coverage per row and group). Slower
(fight 14.2 -> 16.4 ms): only 4 of the 101 tiles of the sky's rows are opaque (foliage
with holes), the moon is entirely hidden in only 0.1 % of the positions, all already in the dense
forest (`cielforet`); the added tests cost without skipping anything. Lesson: the number of instructions
counts too (one instruction ~ 2 bytes read), hence step K.

## Rate, measure bar and attempts at differences from the original (2026-10-10)
- Finding (the owner): rendering around 18-22 ms -> the game alternates 1 and 2 VBLs per frame, very
  jerky. Before the optimisations (~23 ms), it was at a steady 25 fps.
- `afficher_cadence` (game loops): **free** by default (`CADENCE=3`, each frame shown
  as soon as it is ready), kept to understand what happens. `-DCADENCE=0`: 25/50 held with
  hysteresis (the MFP's Timer A to time); the rule is too cautious (the work measured at 25
  fps, 2 ticks per frame, overestimates that of a frame at 50): stays at 25. To revise: go up to 50
  as soon as the margin exists, come down at the first missed frame, wait longer and longer before
  trying again. (Waiting on `_vbclock`, not `Vsync`: called just before the VBL, it waits for the
  next one -> frames of 3 VBLs.)
- `-DBARRE=1`: bar of the frame's work at the top (288 px = 20.8 ms), black marks at 5, 10,
  15 ms and 20 ms (longer). Consistent with the observed smoothness (the owner).
- Differences tried (measured at one tick per frame: plain / walking to the forest / fight, ms):
  | attempt | plain | walking | fight | verdict |
  |---|---|---|---|---|
  | reference | 17.8 | 21.8 | 14.4 | |
  | slow bands (1/2 and less) at 25 Hz, steps of 2 px | 15.9 | 19.7 | 13.4 | rejected: jerky, "horrible" |
  | 256 px window | 18.1 | 21.7 | 14.2 | removed: more edges to clear, nothing gained |
  | without airships (`-DDIRIGEABLES=0`) | 16.5 | 21.9 | 12.5 | kept as an option, to decide |
  | black band of 22 lines at the top (`-DBANDEAU=22`) | 15.3 | 18.9 | 12.4 | option to explore (the owner: clearly smoother, rendering acceptable without being ideal) |
- Potential measured on the data: background hidden by the opaque foreground in the forest 44 % per
  line, 28 % per 5 lines, 11 % per row (elsewhere <= 4 %): at best ~1 ms net, not tried.
  The sky's "dense forest" threshold raised: +9 columns at 3000 (moon lost <= 117 px), negligible.
- `-DBANDEAU=n` (n < 25): lines 0 to n - 1 of the plain = fixed black band; background and fore-
  ground drawn from line n on (row 0 of the foreground: `ap_l0`/`ap_n0`), objects and
  enemies cut at n (`obj_saut`, `eb_haut`), energy redrawn only when it changes
  in that screen (`hud_signature`, per screen), measure bar on the band (lines 16-21).
  Variable `bandeau`: n in the plain's loop, 0 in the underground and the attract mode.
  Plain: 495 frames out of 500 at 50 fps (against 413); walking to the forest: 279 (against 41).

## Side leads examined (2026-10-10)
- **Blitter** (`src/blittest.s`, console output: Hatari `--conout 2`): copy of a background of 179
  lines x 18 groups (like `dessiner_fond`), ms per background:
  | copy | 68030 | Blitter HOG | Blitter shared |
  |---|---|---|---|
  | 5 planes | 8.2 | 8.4 | 8.8 |
  | 3 planes | 5.7 | 5.2 | 5.4 |
  No gain: CPU and Blitter wait for the ST-RAM at the same rate (memory is the limiting
  factor). Speed of the Falcon's Blitter in Hatari not checked on real hardware.
- **Rasters**: invisible in Hatari on the Falcon (docs/copper-experiment.md). And they would only
  reduce the cost by going to 16 colours (4 planes) with a palette per band, against
  31 colours per line on the Amiga (playfields + sprites): a loss of colours.
- **Memory** (14 MB configuration): program 1.9 MB + buffer of the levels 10.3 MB (plain +
  attract mode; castle 10 MB) + screens and system ~0.6 MB: ~1.2 MB free. Largest files:
  creatures of the plain 3.1 MB, tiles 2.3 MB, background 1.9 MB, enemies 1.2 MB; castle:
  creatures 4.8 MB. New precomputations would not lighten the writing of the screen (~64 KB per
  frame), which makes most of the cost.
- **DSP**: the music (8 voices at 32.8 kHz) leaves computation free (an estimate, not measured),
  but its memory is almost full (resident samples ~78 KB) and it has no access to
  the screen nor to the ST-RAM: the 68030 would have to read each word at the host port then write it. Not
  useful for the rendering.

## Two modes: Quality and Performance (2026-10-10, the owner's decision)
Chosen on the title screen (menu under the logo). Quality: identical to the Amiga, a fixed 25 fps
(no more jerks). Performance: aims at 50 fps, display at the real rate; differences from
the original: a fixed black band at the top of the plain (22 lines; energy redrawn only
when it changes), without airships, clouds in 4 colours per line (the sky + 3 greys of the half
of the block of greys where it is: 2 planes to copy instead of 3; a cloud grey never becomes
sky, otherwise the clouds seem to fill the sky less; the distribution of the 6 greys that distorts the
least). The block of greys of the palette is reordered accordingly in both modes (without
effect on the Quality rendering). Final plain (zone 10): band and no airships, the original
clouds (other colours).
Measures (one tick per frame, ms):
| scenario | Quality | Performance |
|---|---|---|
| plain (75 % walking) | 18.3 | 14.0 (499/500 frames at 50) |
| fight | 14.3 | 10.6 (500/500) |
| dense forest | 20.5 | 16.4 (471/500) |
| walking continuously to the forest | 23.4 | 18.7 (280/500) |
Trap: the 2-plane copy placed in the general loop of `dessiner_fond` (even outside the
current path) made it overflow the instruction cache: background 6.9 -> 9.2 ms. Hence the
separate `.ciel` loop, run before the general loop.
Title screen (attract.i): the former scrolling title (2 pages of 336 px, copied at each frame and
background entirely redrawn under it): an irregular 24 fps (27 frames out of 300 at 3 VBLs), 32 ms;
the BEAST logo alone reduced to 75 %: a steady 25 fps, 28 ms. Without the title, the objects "behind the
foreground" left planes 5-7 (green moon): a foreground pass with the map
cleared (`ap_efface`), which only rewrites the marked cells.
Attempt set aside (the owner prefers the scrolling scenery, a steady 25 fps): a title screen with still
scenery, composed once into a hidden screen (64 KB); at each frame, the place of the moving
objects copied from that scenery then the objects redrawn: 1000 frames out of 1000 at 50 fps,
4.4 ms (against 25.6 at one tick per frame with the scrolling).

## Underground (2026-10-10)
One tick per frame (`MESURE_OPT="-DMESURE_1T -DMODE_PERF=1"`, `-DMESURE_1T` also in the loop
of the underground), work per frame (ms):
| level | start | full/empty groups | + band (Performance) |
|---|---|---|---|
| tree | 22.5 | 20.5 | 17.3 (478/500 at 50 fps) |
| zone 2 | 22.6 | 20.5 | 18.2 (257/278) |
| castle | 25.2 | 23.7 | 20.8 (25/293) |
| jetpack | 22.8 | 22.1 | 18.9 (371/500) |
- Background pass of `dessiner_souterrain`: a group entirely covered by the tiles -> the band's colour
  directly (background not read); a group without a tile -> background copied as it is (no computation).
  Identical rendering (both modes).
- Performance mode: band as in the plain (lines 0-21), scenery rendered from line
  22 on; the monster of zone 2 and the guardian's explosion cut at the band; during the
  teleporter's effect (shifted screen), band suspended then made black again (`s_bandeau_net`);
  overflow of the 1st line of tiles into group 19 of line 21 cleared.
- Empty tiles (`s_vides`, computed again when the set of tiles changes; 49-98 % of the cells of the
  maps): null pointer, nothing to read, zeros written. Tree 17.0 ms (480/500), zone 2 16.6
  (267/278), castle 20.0 (81/293), jetpack 18.5 (418/500). Identical rendering.
- Attempt without follow-up: a single pass (tiles and background combined in the registers, the screen no
  longer read back; objects of the foreground: rectangles noted then background computed again under them). Slower:
  rendering of the tree 15.1 -> 17.6 ms, castle 15.3 -> 20.9 (without the corrections under the objects:
  16.9 and 20.2). The loop per line (358 bytes) overflows the instruction cache and the loop
  per group (state A/B, shortcuts) costs more than the screen read back that is saved.
- Palette leads (band in planes 3-4, or a copy of the 7 background colours per band):
  blocked, the hero and the energy take 42 indexes (16 colours b entirely free, 21-24 would be
  needed); a copy of the hero at the underground's indexes would cost ~1.4 MB (the castle would go
  beyond the 14 MB). To revisit after reducing the memory.

## Memory size (2026-10-10)
The buffer of the levels (paquets.i) is the size of the largest need. Data precomputed in
16 fine shifts: only those that are used are kept (identical rendering, 54 captures).
- Tiles of the foreground (plain, zone 10): the foreground's camera moves by 2 px from an
  odd position (AP_RECALAGE): 8 versions (odd s, rank s >> 1), as underground.
- Background, wall and mask of the plain's sky: 38 groups per line and per shift instead of 59
  (shift o at group o >> 4, plus the 18 visible; GROUPES_BANDE).
- Creatures (`dessiner_monstre`, ball, projectile, drops: x = 2 x ... on screen, always
  even): 8 versions (even s); `objet8(..., paires=True)`, bit 15 of the number of groups of
  the header, `dessiner_objet8` takes version s >> 1.
| package | before | after |
|---|---|---|
| PLAINE.DAT (+ ATTRACT 0.73) | 9.43 MB | 5.88 MB |
| CHATEAU.DAT | 10.48 MB | 8.10 MB |
| ARBRE.DAT | 7.27 MB | 5.93 MB |
| FINALE.DAT | 7.93 MB | 5.46 MB |
| CIEL4.DAT | 0.92 MB | 0.59 MB |
Worst moment: the castle, 8.1 MB of buffer (before: 10.5); with the program (1.9 MB), the
screens and the system: ~10.4 MB out of 14. Left in 16 versions (any x): enemies of
system B (enb8, aenb8, cenb8), backgrounds of the underground (afond8, cfond8, jfond8).
- Hero: normal pictures only (heros8, heros8a, pf/pfheros8: 539 -> 180 KB; ext8,
  pf/pfext8: 354 -> 118 KB). The flash (white) and the death (grey) are colour tables of the normal
  game (checked: same masks, conversion colour by colour): a 64-byte header
  (HEROS8_ENTETE, lists (index, new index)); `heros_couleurs` converts the picture into a
  buffer (heros_conv, ext_conv), redone only if the picture or the list changes. The colours
  are compared with the original picture (an arrival colour can be the start colour of another
  pair: with the copy, a double conversion, found). BEAST.PRG 1.97 -> 1.47 MB,
  CHATEAU.DAT 8.10 -> 7.74, FINALE.DAT 5.46 -> 4.87. Identical rendering: 54 captures + hit, flash
  and death (frozen captures, AUTOTEST=1 with and without -DENERGIE_DEPART=8).
- Attempt: enemies of system B (enb8...) at even shifts only: no, they are drawn
  at both parities (castle: ~900 drawings out of 1600 at an odd shift). No duplicates in the
  backgrounds of the underground nor in the hero's pictures.

## Castle in Performance mode: two groups of colours (2026-10-11)
The 3 bands of the castle (zones 5-7) only have 2 different colour sets (table of the colour
points: bottom band = default set K; middle band = lighting of the place; top band =
that of the bottom or the middle; exception: one point of zone 6, EE / FC / K). Two groups of 8
columns b of the palette (CPA_k, CPB_k of make_assets.py: the only 16 columns where no index
(f, b) is taken by the hero, the energy or the castle's creatures): (0, column k) = colour k
of the background, (f, column k) = colour f of the group's tiles. The background is encoded in each group
(cfondA, cfondB: +2 MB in CHATEAU.DAT, 9.98 MB); each band copies its own: no more mask
nor reading back of the screen. `s_cperf_pal` (s_couleurs and s_fond_couleurs are redirected to it),
`s_cperf_fin` (back to the 3 bands, e.g. zone 8). Rendering identical to the Quality mode outside the band
(frozen captures of the castle, of the passage to the jetpack and of zone 6; the exception point of
zone 6, if reached, takes the middle set for the top band).
Castle, one tick per frame: 20.0 -> 15.9 ms (255 frames out of 293 at 50 fps, against 81).
Attempt set aside: merging 2 bands everywhere (tree, jetpack): colours visibly changed at the
jetpack (bottom trunk, or top roots).

## Jetpack in Performance mode: scenery centred again (2026-10-11)

The 22-line band hid almost the whole top row (trunk of the ceiling, one line of it was
left). Zones 8-9 in Performance (`s_jet_mode`, souterrain.i): scenery cut by `JET_HAUT` = 16
lines at the top (the energy stays on black) and by `JET_BAS` = 8 at the bottom (under the trunk), objects
cut at `s_bas`; picture centred again at no cost by displaying from `JET_DECALE` = 4 lines before
the screen (`vue_decalage`, a black margin of 1 KB before each screen): 20 black lines at the top and
bottom. Measure bar under the scenery (`barre_ligne`). Cut lines cleared only once (clearing
them at each frame cost 0.3 ms).
Measures (one tick per frame, without music): 22/0 18.5 ms (417/500 at 50 fps), 16/6 18.6, 16/8
18.4 (421), 16/10 18.2: the lines of the bottom trunk are cheap (~0.05 ms).
Correction: the test variants started in zone 8 (`-DJET_BASE`) did not start the
music; the jetpack measures above were therefore without music. With the music (the real game):
19.4 ms, 194/500 at 50 fps (without firing: 19.0 ms, 220): the music costs ~1 ms per frame, the
shots ~0.5 ms.

## Size of the files: compression of the .DAT (2026-10-11)

Total before: 30.1 MB (BEAST.PRG 1.5; .DAT 28.6, mostly the precomputed shifted versions).
The .DAT are compressed by `build/lzb` (`tools-c/lzb.c`, called by `pack.py`): a format
close to LZ4 (literal / copy tokens, 16-bit distance), hash chains and lazy matching;
decompression by the 68030 (`lzb_chunk`, paquets.i) **in place**: the stream is read at the place +
the gap computed by the compressor (the output never catches up with the reading; buffer = max(size,
gap + stream): +16 bytes), then decompressed by slices of 16 KB per VBL during the loading
screen (reading first, by chunks of 64 KB). ~2.1 MB/s in Hatari.

| file | before | after |
|---|---|---|
| PLAINE.DAT | 5 876 752 | 1 733 517 (3.4 x) |
| ARBRE.DAT | 5 925 484 | 1 942 682 (3.1 x) |
| CHATEAU.DAT | 9 976 772 | 2 506 178 (4.0 x) |
| FINALE.DAT | 4 866 000 | 1 445 095 (3.4 x) |
| INTRO.DAT | 470 568 | 308 181 (1.5 x) |
| ATTRACT.DAT | 956 660 | 250 154 (3.8 x) |
| total (with BEAST.PRG and CIEL4.DAT) | 30.1 MB | 10.2 MB |

Identical rendering (54 captures, reference with the decompressed .DAT: `HD=`). Loadings in one
block (without a loading screen) longer: start in zone 10 +5 s, before the title screen ~3 s.
Then (same day): CIEL4.DAT compressed (590 KB -> 76 KB: `tools-py/ciel4z.py`, lines of the sky
compressed then the 200 codes as they are; read after the plain and the attract mode into the buffer and
decompressed towards the background); RESIDENT.DAT (pack `resident`, read at startup by `paquets_init` into
an area of its own): sound banks, hero, extensions, energy, skull, pictures of the loading screens
(1.37 MB -> 783 KB; the samples compress badly): BEAST.PRG 1.47 MB -> 102 KB. Total:
**9.1 MB**. (Trap met: `ressources_zone0` called before the reading: pointers of the hero at 0.)
Left: the shifted versions computed at load time (8 to 16 times less for the largest).

## Size of the files: shifted versions computed at load time (2026-10-11)

The precomputed shifted versions (creatures 8, enemies B 16, backgrounds 16, wall 16, tiles 8) are
set to zero in the .DAT except the first (`tools-py/decalages.py`, called by `pack.py`; the
compression reduces the zeros to almost nothing); a table of blocks (file `gen_<level>` of the
package: start, lines, groups, words per group, versions, step, direction, gaps) is added. After
the decompression, `gen_morceau` (paquets.i) computes them again from version 0, by slices of
12 K words per VBL during the loading screen: rightward = (word of the previous group : word) >> s;
leftward (backgrounds, wall: lines longer than the stored groups) = (word : word of the next group)
<< s, the last group of each line kept as it is. `decalages.py` checks at build time
that this computation (in numpy) gives back the original data.
Faster decompressor (copies by long words, runs of the same byte filled); copies of the
compressor limited to 32 KB (a slice fits in a VBL: text of the loading screens
without a jolt, largest gap measured 1 VBL).

| file | compression alone | + versions computed |
|---|---|---|
| PLAINE.DAT | 1 733 517 | 312 821 |
| ARBRE.DAT | 1 942 682 | 550 634 |
| CHATEAU.DAT | 2 506 178 | 363 111 |
| FINALE.DAT | 1 445 095 | 430 444 |
| total of the game | 9.1 MB | **3.2 MB** |

Checks: 54 identical captures; memory after loading identical byte for byte to the
original data for the 7 packages (`-DDUMP`: each package read written into `<name>.DMP` on C:).
Loading in one block (start in zone 10): only +0.5 s (faster decompressor).

## 4 MB version (2026-10-11)

See `docs/memoire-4mo.md` (in the kit: `modules/packages/memory-4mb.md`): compact format of the .DAT (shifted
versions missing from the files, put back in place then computed again in 14 MB), shifting done while drawing in the 4 MB version
(chosen at startup from the free memory), Quality mode only in 4 MB.
