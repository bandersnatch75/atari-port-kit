# Floppy version (STE 1 MB, 3 floppies of 800 KB) - 2026-10-17

Tied to: Beast STE 1 MB (`~/Projets/beast-ste-1m`, 0.5): the distribution of its files (`DISQUES`), its AGT loading screen (`disque_attendre.inl`), its lzm unpacker (`compacte_prg.py`). Generic: `disque.s` (68000).

The owner's decision (2026-10-17): the Falcon and the STE 4 MB stay hard disk versions (UltraSatan...,
room for the drivers); the STE 1 MB version becomes the floppy version, in its own repository
(`~/Projets/beast-ste-1m`, separate from `~/Projets/beast-ste`, remote `ste4`). The game also works from a hard disk
(all the files in the same folder: no request).

## Format and images
- `make disquettes` -> `build/disquettes/BEAST1M1.ST`, `BEAST1M2.ST`, `BEAST1M3.ST` (`tools-py/disquettes.py`):
  80 tracks, 2 sides, 10 sectors (800 KB, read by every STE TOS; 793 clusters of 1 KB), FAT12, 112 directory
  entries, non-executable boot sector, serial number (bytes 8-10) `B1n`.
- Compressed program (`tools-py/compacte_prg.py`): BEAST1M.PRG 163 -> 67 KB, `BEAST.PRG` on floppy 1 (a short
  path: `A:\BEAST1M.PRG` overflowed a buffer of TOS 1.62 at Hatari's automatic start, CLAUDE.md). An unpacker at the head (text), the
  lzm stream (`_lzm_depack` of src/lzm.s); at startup it copies itself to the top of its memory, unpacks the original
  program in its place, relocates it, clears its BSS, fixes the basepage and jumps to it. Free memory identical.
- `CRANE.BIN`, `FELIC.BIN` and the loading screens `CH*.BIN` are compressed (lzm, read by `lire_dans`).

## Distribution (tools-py/disquettes.py, DISQUES)
| floppy | content | used |
|---|---|---|
| 1 | program, intro (painting in 16 colours), title, plain, game screen (marsh), entry screens (tree, well, castle), skull | 745 KB |
| 2 | SOUTER.OVL, tree and well, exit screens, jetpack (zones 8-9), exit screen of zone 9 | 738 KB |
| 3 | SOUTER.OVL, castle, its exit screens, zone 10 (and the sound of the plain), "Congratulations", skull, end music | 685 KB |

A loading screen is read from the floppy still in the drive, before asking for the next one: entry screens
with the plain, exit screens with the level. Each floppy has `DISQUE.BIN` (the message) and an empty marker
`BEAST1M.Dn`. Death: the skull on 1 and 3; the end music (SONFIN) only on 3 (elsewhere: the plain's death
jingle, `ecran_fin`).

## Floppy request
- `ouvrir()` (src/fichier.h) replaces Fopen: file missing -> `disque_attendre()` (ecrans.inl; the underground
  module reaches it through `ovl_t::disque_attendre`), then a new attempt.
- `disque_voulu` (`DISQUE_VOULU(n)`): 1 intro, title, plain; 2 tree, well, jetpack; 3 castle, zone 10.
  If the marker `BEAST1M.Dn` is there, the file is really missing: a normal failure.
- Message "Please insert disk one / two / three" (`make_ecrans.py disque` -> DISQUE.BIN: colour, 3 bands of 16
  lines in the loading screens' font): in place of the text of the loading screen shown (even finished:
  the text resumes, or is drawn again once, afterwards), otherwise on a black screen (area of the screen being prepared, or at
  the top of the heap).
- Detection without a key: the boot sector is read (XBIOS Floprd) every 25 VBLs, up to the right serial
  number. The TOS's VBL (flopvbl, which sees the changes) does not run during the game: the GEMDOS would keep the
  directory of the former floppy; `disque_changement()` (src/disque.s) forces a media change
  (hdv_mediach answers 2, hdv_rw E_CHNG, hdv_bpb puts the vectors back; a Dfree triggers the reread).
- `OVL_ETAT_N` (size of the module's state) comes from `build/data/ovl_etat.h` (generated from SOUTER.OVL): the
  program no longer reads SOUTER.OVL at startup (it is not on floppy 1).

## Tests (Hatari, real drive: `--fastfdc off`; plain ~2500 VBLs to read)
Variants with a scripted module, without `OVL_FICHIER`: the test module is put on the floppies under the name SOUTER.OVL
(`compacte_prg.py` of the PRG as BEAST.PRG, folder at the head of `disquettes.py`'s list), floppy changed
by Hatari's debugger (`setopt --disk-a`, at a given VBL):
- `BEAST1DQ` (+ SOUTOVLA): tree (floppy 2 requested on the entry screen), exit (floppy 1 requested).
- `BEAST1DJ` (+ SOUTOVLJ): castle (floppy 3), jetpack (floppy 2, black screen).
- `BEAST1DM` (+ SOUTOVLM, `-DMORT_AUTO=200` in the module): death at the castle: floppy 1 (black screen), skull.
- `BEAST1DP`: start in zone 10 (floppy 3), boss, "Congratulations", floppy 1 for the title.
Checked under TOS 1.62, 2.06 and EmuTOS (tree). Heap margins (MEM_TAS, from Hatari's hard disk, without a driver):
TOS 2.06 plain 11.2 KB, tree 52, castle 27, jetpack 55, zone 10 129; TOS 1.62 plain 36; EmuTOS 22.

Fixed in passing: the compressed CRANE.BIN and FELIC.BIN could not be read (`IMG_MAX`: in-place decompression
needs a bit more than the picture, 32048 bytes).
Title screen: it starts at camera 3100, in the anchored interval of the left forest (up to 3203); the
mountains were anchored there (8 px per frame, like the ground) for ~28 VBLs before the parallax (2 px). The title has
no foreground: no more anchoring on the title screen (`composer`, `!en_titre`).

## Black screens after the loading screens (2026-10-17, measured on floppy, captures every 25 VBLs)
Variants `BEAST1DR` (like BEAST1DQ, screens up to the end of their text) and `BEAST1DT` (intro, title, button,
marsh, game).
- Entry of the tree (and of the well, the castle): 575 VBLs of black after the screen. The package of the start zone
  (SOUTZn / CHATZn, `paquet_suivre`) was only read at the first drawing (`composer_fenetre`): 422 VBLs on a floppy, 30
  on a hard disk. Now read before `attente` (souter.cpp), during the screen: 25 VBLs of black.
- Title -> game: 400 VBLs of black after the marsh screen: the pictures of zone 0 (OBJZ0, in place of the
  title's) were read after (`titre_sortir`). `partie_ecran` (ecrans.inl) reads them during the screen: 25 VBLs.
- After the intro's painting: ~1800 VBLs of black (36 s: the plain for the title screen; the intro fills the memory
  before). The owner's idea: the painting in 16 colours instead of PhotoChrome (`TABL16.BIN`, make_ecrans.py
  tableau16: the same source, without dithering, 31 KB instead of the 52 of TABLEAU.PCS). `intro_tableau16` (ecrans.inl):
  shown on the TOS screen in low resolution (outside the heap), fades by the palette, music from the TOS's VBL
  queue, keyboard and joystick polled (only the ACIA interrupt cut: the TOS clock and the player work);
  it stays on screen while the plain and the title's data are read (`charger_titre` at startup,
  `titre_pret`; `pal_jeu` copied at the entry of the title, after `plaine_activer`), fade out (`tableau16_fin`).
  Black left: 75 VBLs. Title screen and start of the game identical to the pixel (5 VBLs earlier).
- Left: after REFL ~550 VBLs (TITRE and the painting, `intro_paire2`); before each loading screen 150-225 VBLs
  (the screen's own file).
- Room on floppy 1: also FONDH1M.BIN (7 -> 2.4 KB) and the sound banks SONIN1M, SONPL1M (-3 KB each)
  compressed (read by lire_fichier; 18 more bytes in memory): 745 KB out of 793.

## To do / not checked
- On a real machine: real drive and speed, floppy changed by hand (`docs/hardware-tests.md`).
- Going from zone 9 to zone 10 (CHJETS on floppy 2, then floppy 3 requested on that screen): the same mechanism as the
  entry of the tree, not tested on its own.
- Cleaning of the two repositories (here: the 4 MB parts; in beast-ste: the 1 MB parts).
