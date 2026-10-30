# 4 MB version (2026-10-11)

Goal (CLAUDE.md, roadmap): the game on a 4 MB Falcon, without separate files:
the program tests the memory at startup and chooses the version (`mem4`, paquets.i).

## Budget
Free memory on a 4 MB Falcon with EmuTOS 1.4 (Hatari, `Mxalloc(-1)`): **3 698 352
bytes** (14 MB: 14 184 112; EmuTOS keeps ~496 KB). Fixed needs: program ~118 KB (text,
data, BSS), two 8-bit screens (2 x 65 KB), screen of falcon.i (128 KB), 640x400 screen of
the intro and of the loading screens (256 KB), RESIDENT.DAT; then the buffer of the levels.

Before: RESIDENT.DAT 1.37 MB and a 10 MB buffer (castle): precomputed shifted versions
(16 or 8 per picture) = most of it (plain 4.85 MB out of 5.88; castle 8.89 out of 9.98).

| | 14 MB | 4 MB |
|---|---|---|
| program (text, data, BSS) | 0.12 MB | 0.12 MB |
| screens (falcon.i 8 bits, two of the game, 640x400) | 0.45 MB | 0.45 MB |
| RESIDENT.DAT (without the intro's music) | 1.17 MB | 1.17 MB |
| buffer of the levels (the largest) | 9.99 MB (castle) | 1.46 MB (tree) |
| total | 11.7 MB | **3.20 MB** (0.49 MB free with EmuTOS) |
Free memory of a real 4 MB Falcon with TOS 4.04: not measured (to check on the machine).
Files: 2.69 MB in all (before: 3.2 MB; the zeros of the versions are no longer compressed).

## Principle: shifting while drawing
Measured (src/decaltest.s, background of 179 lines x 18 groups x 5 planes, Hatari):
| copy | ms |
|---|---|
| precomputed version (dessiner_fond) | 8.20 |
| 68030, shifted from version 0, previous words in registers | 8.40 |
| 68030, next word read again (data cache) | 8.60 |
| Blitter (SKEW, FXSR), HOG / shared | 8.70 / 9.10 |
Memory is the limiting factor: the shift in a register (`swap`, `lsl.l`) costs
almost nothing, the neighbouring word read again is in the data cache. So in 4 MB, only version 0
of each picture is kept; the drawing shifts it (macros of `src/dessin4.i`).

## Compact format of the .DAT (a single set of files)
`tools-py/pack.py` / `decalages.py`: versions 1.. are no longer in the file (the
"holes" are removed from the compressed stream). "BPAK" header: number of files, extended size,
offsets of the files in the extended format then in the compact format. Table `gen_<name>`:
blocks to compute again (as before), holes (start, length, count, step), touch-ups (long words of
the headers that point at shifted data: table of the creatures, headers of the pictures of
system B, table of amenu8).
- 14 MB: after the decompression, `etendre` (paquets.i) puts the data back in place, from the
  last hole to the first (descending copy), then `gen_morceau` computes the versions as
  before. Memory identical byte for byte to the former format (`-DDUMP`, 7 packages).
- 4 MB: data left compact, touch-ups applied (`retoucher`). Leftward direction (backgrounds,
  wall): the last group of each line of versions 1.. stays in the file (it cannot be computed
  from version 0); compact line of fond8 = 380 + 15 x 10 bytes
  (`FOND8_LIGNE4`), of mur8 = 684 + 15 x 18 (`MUR8_LIGNE4`).
Size of the files: a bit smaller than before (the zeros of the versions are no longer
compressed).

## Drawing routines (variant `mem4`, identical rendering)
- `dessiner_fond`, `dessiner_mur` (plain): leftward, `(group : next group) << s`.
- `dessiner_avant_plan`, tiles of `dessiner_souterrain`: rightward from version 0
  (shift 1); `AP4`.
- `dessiner_objet8` (creatures, objects of the title screen...), `dessiner_image_pp` (system
  B): rightward; the group before the first group = zeros (`obj_zeros`).
- Backgrounds of the underground and of the castle (Performance mode: cfondA/B): the background repeats every
  20 groups (320 px); in 4 MB the starting group is brought back under 20 (version 0 has no
  39th group).

## Cache of the fixed objects (4 MB)
`obj_cache` (beast.s): an object drawn twice in a row at the same shift (logo and menu of
the title screen, moon, signs...) is shifted once into a copy (64 KB reserved at
startup, 8 slots), then drawn as in 14 MB. An object that moves stays shifted while
drawing. Cache emptied at each package read. Logo: 9.0 -> 6.8 ms (14 MB: 7.0). Empty tiles
of the foreground: null pointer, nothing to shift.

## Other reductions (both versions)
- Objects as a single objet8 drawn by `dessiner_objet8` (`OBJETS8` of decalages.py): title
  screen (logo, tree, menu: ATTRACT 0.96 MB -> 63 KB in 4 MB), moon, airships, dead tree,
  signs (WELCOME, door, message): plain 1.07 -> 0.75 MB, final plain 1.71 -> 1.39 MB.
- Sound bank of the intro (202 KB) in INTRO.DAT instead of RESIDENT.DAT: its player is patched
  (`son_corriger`) at its first use after each read of the package (`son_paquet_lu`).

## Measures (Quality mode, 2 ticks per frame, `MEM4=1`)
| scenario | 14 MB | 4 MB | frames at 16 fps (4 MB, out of 500) |
|---|---|---|---|
| title screen | 32.7 ms | 36.9 ms | 0 |
| plain at the start | 21.5 | 29.3 | 0 |
| walking to the forest | 25.8 | 33.9 | 5 |
| fight | 18.4 | 25.2 | 3 |
| dense forest | 22.3 | 28.8 | 3 |
| tree, zone 2, castle | 20-22 | 25-27 | 0 |
| jetpack | 23.7 | 28.2 | 2 |
| final plain | - | 28.9 | 2 |
In 14 MB: no frame lost. In 4 MB, shifting the tiles of the foreground costs the most
(+3.8 ms when walking). The Performance mode in 4 MB would mostly run at 25 fps (plain 25.4 ms
per tick): not offered.

## Attempts without follow-up
- Background by long words (two planes at a time, masks): slower (walking background 12.7 ->
  15.5 ms: misaligned long reads, bigger code).
- Background by the Blitter (SKEW + FXSR, HOG mode, one start per line and per group of planes):
  slower (title screen 14.5 -> 18.4 ms, walking 13.2 -> 16.4): the cost of each start
  outweighs the free shift.

- 4 MB title screen, clouds in 4 colours (CIEL4.DAT, like the Performance mode): slower
  (background 13.3 -> 14.4 ms: few lines of the sky change at each frame, and the separate path costs
  more than it brings).

## Title screen and choice of the version
`paquets_init`: full version if the largest free block of ST-RAM is enough for the buffer,
RESIDENT.DAT, the intro's screen and a margin (64 KB), or if the TT-RAM is enough for the buffer and
RESIDENT.DAT; otherwise the 4 MB version; if even that one does not fit: exit with a message.
In 4 MB: Quality mode only (the Performance mode would mostly run at 25 fps, see the
measures), line "GRAPHIC MODE  QUALITY (4 MB)" greyed (picture `ATTRACT_MODE4_IMG` of amenu8), the
selector stays on the difficulty, keys 1-2 without effect.
Title screen in 4 MB (Quality, 500 frames): 43.2 ms and 369 frames at 16 fps at the start; cache
of the fixed objects (logo, menu): 39.4 ms, 148; without the big tree (the owner's decision: a DIFFERENCE
from the original in 4 MB; when it moves, it is copied then shifted again: peaks beyond 40 ms):
36.8 ms, **0 frame lost**. Attempts set aside: black band at the top (-2.8 ms), without the
airships (-2 ms, the owner prefers to keep them), wall cut at the bottom (the wall is kept).

## Fix found on the way
`dessiner_energie`: `divu #10,d2` divides the 32 bits of d2, whose high word was not reset
to zero (since the counter went beyond 19): a wrong units digit depending on the content of the
register (stray display of the energy in the underground; bus error when the computed
address fell outside the memory, revealed by the shifting of the data).
