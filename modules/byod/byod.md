# Bring your own data (BYOD): the player brings the game, the port converts it

Tied to: Beast's bytecode operations, states and tables of the original's addresses (`convert.i`, the 68030 converter, stays in `~/Projets/beast-falcon`). Generic already in the skeleton: `tools-py/audit_release.py`.

Status: proven in three ports, on real hardware for two of them.
- **Wing Commander** (`~/Projets/wingcommander-falcon`, `docs/diffusion.md`, `docs/decisions.md` 2026-10-31): the player's
  GOG copy (PC files), a 68030 converter run at the first start, ~10 s under Hatari; recognition by size + CRC32 of every
  file read.
- **Beast 030** (`~/Projets/beast-falcon`, `docs/sources-inventory.md`, v0.7, 2026-11-08): the Amiga disks (2 IPF images or
  a WHDLoad install, US or European release); `INSTALL.PRG` on the Falcon (about 10 min on a real 16 MHz Falcon, 2 min 25 s
  under Hatari), or `install_pc.py` on a PC / Mac (about 10 s); the same 8 `.DAT` to the byte.
- **Beast STE** (`~/Projets/beast-ste`, branch `byod`, `docs/byod-ste.md`): the same disks, a 68000 `INSTALL.PRG` (30 min on
  an STE, 16 on a Mega STE, needs 3 525 KB free of 4 MB) and a PC / Mac converter.

The files here are Beast 030's (names, tables and operations of Beast), copied to be adapted, not generalised.

## The chain (Beast 030)

```
player's disks (IPF / WHDLoad)
  |  disks.py / cv_edition, cv_mem: release recognised (length of the tracks), memory at the start of the game,
  |  the files of the game's table, unpacked by the original's unpacker (in place: a "clean" unpack differs)
  |  fingerprint of all of it (sha256 / checksums): other disks refused, with a message
  v
28 "states" (cv_state): the memory the extraction tools used to read in saved states of an emulator, rebuilt
  |  statically: files at their load address + unpackings (state_loads.json, generated from runs of the
  |  original in a 68000 emulator), the screens composed by the engine rebuilt by running its routines
  v
recipes (recipe_engine.py / cv_recipe): a bytecode of ours run on these sources -> 130 outputs
  |  each output checked (checksum of ours, cv_sums / packs.json)
  v
packets (pack.layout / cv_packs) compressed (lzb.py / cv_lzb) -> the .DAT, written in a working folder,
moved next to the game at the very end
```

## What to take from it
1. **Separate the program from the data first** (Wing Commander step E1): no `incbin` of the original; the game reads
   its `.DAT`; check that the rendering stays identical to the pixel. From then on the program can be audited.
2. **Audit** (template `tools-py/audit_release.py`): every window of the original searched in the programs, the
   converter's kit, the release archive and the git history. Give it the game's data only (`--orig`: the disk images
   and the unpacked files), not the texts of an install (a WHDLoad `ReadMe` matches our English comments). 32 bytes
   for texts and pictures; 12 bytes to catch small tables copied by hand (Beast found 3 that way), but at 12 bytes
   code idioms and counting sequences (`11 12 13 ...`) match by chance: read each one.
3. **Decide the accepted sources early, legitimate copies only** (Beast: IPF images or WHDLoad installs, never the
   cracked ADFs, whose code differs anyway; Wing Commander: the GOG release). Several releases: compare them
   (Beast: same data, the PAL code recompiled: an address map of ~12 zones, `pal_map.json`); the tools work in the
   layout of one reference release.
4. **The Python model is the reference**; the converter on the target is checked against it piece by piece, to the
   bit (`CONVT.PRG` + `conv_test.sh`: each intermediate file compared, then the final files).
5. **Recipe + engine instead of porting the data tools to 68030** (Beast: 3 000 lines of `make_assets.py`). The
   Python tools take their decisions once (palette indexes, crops, tables of ours) and write them as a bytecode of
   ours: operations, offsets, counts, indexes; the colours and pixels are read in the player's copy at their address,
   never copied. The same bytecode is run by a Python engine (reference, `recipe.py check`, and the PC / Mac
   converter) and by the 68030 (`cv_recipe`). New operation: Python first, then 68030, both checked on all outputs.
6. **Algorithms in integers** wherever the target must give the same result: no PIL resampling or palette reduction
   in the path of a converted file (Beast: `reduce_3_4`, `median_cut`, the dithering of the player's painting).
7. **Optional assets of the player** (Beast: a picture of the intro's painting): the simplest format for the target
   (BMP 640x400, 24 bits, uncompressed), a replacement from the copy when it is missing (the 16-colour painting of the
   disks), never checked by checksum.
8. **The installer** (`src/install.s`, `src/convio.i`): checks first (free memory, the files, room on the drive,
   already installed: ask), then the work in a working folder with its progress, Esc abandons; each output checked;
   the files moved in place at the very end, the folder removed; a failed read, write or move stops with a message
   and keeps the files. Started by the game itself at its first start (no data file: `Pexec`, then the game follows).
9. **Also a PC / Mac converter**, the player's choice (`tools-py/install_pc.py`, `scripts/byod-kit.sh`): the same
   chain in Python (the engine, `lzb.py` = `lzb.c` to the byte), numpy + pillow only, nothing of the original nor the
   data tools in its folder; checked by `install_pc_test.sh` on every release. Wing Commander chose the 68030 only.

## Speed on the target (Beast, real Falcon 16 MHz)
The first real run took 21 min and failed; after these changes, ~10 min (Hatari: ~5 min -> 2 min 25 s):
- **light compression on the target**: hash chains of depth 16, no lazy choice (`lzb.c` and `cv_lzb` with the same
  settings): 183 s -> 60 s, files 4.6 % larger (the template's `lzb.c` keeps the heavy settings: change both together);
- **do not compute what the packed format drops** (Beast: the shifted versions of the compact format, `cv_fl_try`);
- **cache the expensive intermediate results** (Beast: the states not requested again evicted first, the others kept
  in temporary files; Beast STE: 46 unpackings instead of 522 by planning the order of the states);
- **outputs kept in memory** when there is room, files otherwise;
- **Hatari flatters**: the GEMDOS drive reads the host's files for free; on the real machine (memory card through IDE)
  the same run took ~4 times longer. Time the installer (`Time:` at the end) and note it in `docs/hardware-tests.md`.

## Traps met
- **vasm keeps `\\` in a string as two bytes**: `"BEASTTMP\\C000.BIN"` worked under Hatari and named every file
  `BEASTTMP.BIN` on the real Falcon. Write paths `"FOLDER",92,"NAME"`.
- **Hatari's GEMDOS drive (`--harddrive`) goes through the host's file system, whatever the TOS**: wrong paths,
  failed `Frename`, files of the same name: all hidden. Test the installer on a real FAT16 image
  (`scripts/install_fat.sh`: `hdiutil create -type UDTO -layout MBRSPUD -fs "MS-DOS FAT16"`, EmuTOS on IDE:
  `--ide-master d.cdr --gemdos-drive skip`, the program in `AUTO\`). TOS 4.04 cannot boot such an image without an
  Atari hard disk driver.
- Check the return of every `Fopen`, `Fread`, `Fwrite`, `Frename` (Beast's first version did not, and lost the files).
- **GEMDOS may change d0-d2/a0-a2** (the TOS's convention ; EmuTOS does it, Hatari's GEMDOS drive never): a name, a length
  or a table pointer used after a `trap #1` goes in d3-d7/a3-a6. Only the FAT image shows it (Wing Commander II: a0, the
  file's name, changed by an `Fclose` -> the next `Fopen` failed ; another time, a wrong FLIGHT.DAT).
- **On FAT, few big calls, not many small ones** (Wing Commander II's installer, 332 files in GAMEDAT\, EmuTOS on IDE,
  16 MHz : 376 s -> 113 s, the same files) :
  - each name looked up (`Fopen`, `Fsfirst`, a failed one too) reads the directory again: read it once (`Fsfirst`/`Fsnext`,
    names and sizes in a table) and answer "is it there, how large" from it ; keep the files read often open (a few
    handles, the oldest closed) instead of `Fopen`/`Fclose` around each read ;
  - every byte read costs about as much as a memory copy (EmuTOS's IDE by the CPU): when one block of a container is
    needed, read its table then that block (`Fseek`), not the whole file ; a length can often come from the table alone ;
  - but thousands of small reads (a few bytes to a few KB each) were slower than reading the file whole: gather the work
    by source file (several outputs built together, each source read once) ;
  - writes: gather them in a buffer (64 KB ; written before each `Fseek` and at the close) ;
  - print each phase's time (the 200 Hz clock) in the test program and measure on the FAT image: the GEMDOS drive's
    times say nothing (there, Wing Commander II's installation took 37 s against 145 s on FAT) ;
  - a memory cache of whole files did not help (its copies cost as much as the reads).
- Memory: aim at the smallest target from the start (Beast: the converter peaks at 2.9 MB, a 4 MB Falcon has 3.4 MB
  free: disks read on demand, one place for the states, the bytecode in compressed chunks).
- A downloaded copy is untrusted data: extract each archive into its own new folder, run the Python that reads it
  with `-I`.

## Files
| file | role |
|---|---|
| `tools-py/disks.py` | the disks -> sources of the recipes, in memory (Amiga: IPF / WHDLoad, ByteKiller, states, PAL map, fingerprint) |
| `tools-py/ipf.py` | IPF reader without capsimage (the game's own track format: to adapt) |
| `tools-py/recipe_engine.py` | the Python engine of Beast's bytecode (its operations are described in Beast's `recipe.py`) |
| `tools-py/lzb.py` | `lzb.c` (light settings) in Python, the same stream, and the in-place unpacking of `lzb.i` |
| `tools-py/install_pc.py` | the PC / Mac converter |
| `scripts/byod-kit.sh` | its folder for the player; `install_pc_test.sh`: its test on each release |
| `src/install.s`, `src/convio.i` | the 68030 installer (TOS text, checks, working folder, pool of outputs, file I/O); the converter itself, `convert.i` (4 000 lines), stays in Beast |
| `scripts/conv_test.sh`, `install_test.sh`, `install_fat.sh` | tests under Hatari: pieces against the Python model, installer cases, real FAT16 image |
