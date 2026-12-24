# The method: porting a game to the Falcon030 / TT030 / CT60 (and the STE)

From the port of Shadow of the Beast (Amiga -> Falcon, 2026-10, `~/Projets/beast-falcon`), then of its
STE versions (`~/Projets/beast-ste`: 4 MB, hard disk; `~/Projets/beast-ste-1m`: 1 MB, 3 floppies; sections
14 to 16), and of the distribution where the player brings the game (Beast, Wing Commander; section 17).
What follows is what worked, what cost time, and the measured figures. The framework evolves with
each port (section 13): what is still too specific to Beast is flagged.

## 0. Principles

1. **First a version faithful to the original** (same speeds, same values, same rendering), on
   the reference machine (Falcon 16 MHz, 14 MB, RGB). The variants (4 MB, 50 fps, VGA, TT,
   CT60, "remastered") come next, without closing the door on them.
2. **Logic at a fixed 50 Hz, rendering separate** (decisions 1 and 2 of the template `CLAUDE.md`). This
   is what later allowed VGA (60 Hz), TT, CT60 and the 50 fps mode without touching the logic.
3. **Measure before deciding, profile before optimising.** Intuitions about the Falcon were
   often wrong (useless unrolling, Blitter without gain, DSP useless for the rendering).
4. **The reference rendering does not move**: every optimisation keeps a rendering identical to
   the pixel (frozen captures compared). This is the safeguard that allows optimising fast.
5. **Everything is checked by the picture**: automatic captures under Hatari (no window), read and
   compared; never "it should work".
6. **The owner tests before each commit** (Hatari, the original in its emulator); their
   observations correct the deductions made from the static code.
7. **Everything Hatari does not emulate goes into `docs/hardware-tests.md`**, as you go.
8. **The documents live with the code**: analysis of the original, dated decisions, measures,
   abandoned attempts (with their figures: they avoid walking the same path twice).

## 1. Starting a port (day 1)

```bash
~/Projets/atari-port-kit/new-port.sh ~/Projets/<game>-falcon "Game title" GAME
```
- `TOOLS=~/Projets/beast-falcon` in front of the command: reuses the tools already built.
- Fill in the remaining `{{...}}` of `CLAUDE.md` and `readme.txt` (the script lists them).
- `make && scripts/shot.sh DEMO.PRG 400`: the skeleton (`src/demo.s`) must show a gradient
  and a square; `scripts/run.sh` to play with it (arrows, Space, Esc).
- Put the original aside in `orig/` (gitignored), with what is needed to run it (`scripts/amiga.sh`
  for an Amiga game: FS-UAE + WHDLoad; adapt for ST, arcade...).
- First commit, then a branch per big piece of work if useful.

The skeleton holds the proven base: `falcon.i` (init/restore, VGA, TT, CT60, fast
RAM), `ikbd.i` (keyboard, joystick, joypad), `lzb.i` (compressed data), the Hatari
scripts, the test tools for a real machine (`BANCMEM`, `RASTEST`) and the generic test document.
`demo.s` is the model of the game loop: read it before writing the game's loop.

## 2. Phase 1: analysing the original

- **Extract** the game's files (disk format, compression: e.g. ByteKiller for Beast,
  `modules/amiga-analysis/bytekiller.py`) into `assets/extracted/` (gitignored).
- **Disassemble by recursive descent** (`rdisasm.py`: follows the branches from entry
  points, a label file "ADDR name" enriched as the analysis goes). Rebuild the game's memory
  image at startup (`memimage.py`, load order of the loader).
- **Dynamic analysis**: saved states of the emulator (FS-UAE: F12 > Save state;
  `etat.py` extracts the chip RAM, `amiga_screen.py` rebuilds the screen from the copper list:
  playfields, sprites). The owner provides the states at the requested places.
- **Traps**: the code of the VBL interrupt and relative calls (`bsr`) escape searches by
  address; a static deduction is "to be confirmed" as long as it is not seen
  (Beast: a tree "coming back every 512 px" that was wrong, a forgotten airship, a green well
  instead of grey).
- Write everything down in `docs/analysis.md` (memory maps, formats, routines, addresses): it is the
  reference for the whole rest of the project. Beast: 1200 lines, consulted all the time.
- **Take the values as they are** (speeds, tables, durations in 50 Hz PAL VBLs); if
  the original is NTSC (60 Hz), decide the conversion explicitly and write it down.

## 3. Phase 2: prototype and choice of the engine

Before writing the game: a prototype of the worst screen (the most layers, the most movement),
measured (`-DBENCH=1`, `scripts/bench.sh`), in two or three architectures.

Figures from Beast (11-band parallax + foreground + sprites, 288x200 window):
| engine | plain | dense forest |
|---|---|---|
| 16-bit true colour (RGB565) | 26 fps | 16 fps |
| 8-bit interleaved planes, "dual playfield" style | 41 fps | 37 fps |

Chosen for Beast: **8 bits, planes 0-4 = background, 5-7 = foreground, priority through the palette,
objects in the free indexes, fine shifts precomputed (16 versions)**. Constraints: colour budget
per layer (palette per level) and memory (~4 MB of precomputed data for the plain).

Measured facts that guide the choice (Hatari, Falcon 16 MHz):
- **Memory is the limiting factor**, not the instructions: ~0.13 us per byte read or written,
  a 20 ms frame = ~155 KB of traffic. Copying 36 KB = 9 ms (`move.l` or `movem.l`, the same).
  Read and write fewer bytes; unrolling loops is useless.
- **256-byte instruction cache**: an unrolled loop that leaves it reloads its code
  (background 8.3 -> 11 ms). Keep the hot loops short, the rare cases out of the loop.
- Data cache: helps repeated reads (an empty tile read again), not streams.
- **Blitter**: no gain (CPU and Blitter wait for the ST-RAM at the same rate).
- **DSP**: perfect for the sound; useless for 2D rendering (no access to the screen). For 3D, a
  geometry coprocessor (Velocity, 2026-10: transforms and projection on the DSP, spans on the 68030).
- **Videl rasters** (palette or address changed during the frame): not rendered by Hatari, so
  impossible to build and check; maybe on a real Falcon (`RASTEST.PRG`).
- Shifting while drawing from version 0 (registers, neighbouring word in cache) costs almost as much
  as a precomputed version (8.4 against 8.2 ms): useful to save memory (4 MB).

Write the decision, the figures and the alternatives in `docs/decisions.md` (and `CLAUDE.md`).

## 4. Phase 3: implementing, level by level

- **Game loop** (model: `demo.s`): 50 Hz ticks elapsed (`clock50`, 4 at most),
  logic per tick, then one rendering into the hidden screen, `show_screen`, `vsync`, swap.
- **Build variants** (`-D`), in the Makefile, each documented in `CLAUDE.md`:
  - `AUTOTEST=n`: joystick simulated by a deterministic scenario (captures without anyone);
  - start at a precise place (`DEBUT` in Beast, positions, objects already taken, state of the world)
    to test a passage without going there by hand;
  - `FREEZE=n`: one tick per frame, then frame n stays (captures comparable to the pixel);
  - `BENCH`, `MESURE`, `BARRE` (Beast: bar of the working time on screen), `DEBUG_MEM` (variables
    copied to `$3e0` and read by `scripts/memtrace.sh`).
  Check that a variant really differs (`md5` of the .PRG; under zsh, `$opts` is not
  split: `bash -c` or `${=opts}`).
- **Check each step by the picture**: `shot.sh` (one capture), `series.sh` (animation frame by
  frame), `keytest.sh` (a key held + a control key without effect), comparison with a state of
  the original (`compare_etat.py`: foreground and background, sprites excluded, horizontal offset).
- **Controls read at each VBL** (`controls_read`, `ikbd.i` of the skeleton): when several ticks
  follow each other (25 fps, slow frame), reading the state of the moment at each tick loses a short
  press (pressed then released between two frames): measured in Beast Falcon, a press of one VBL gave
  a punch 4 times out of 8, 8 out of 8 with the reading. Test tools: fire during one VBL only
  (`-DAPPUI_BREF=n` in Beast, counter `$462`), former behaviour (`-DSANS_CUMUL`).
- **Rendering by layer**: background, foreground, objects; redraw only what changes (groups
  "dirtied" by the objects, per screen: with two alternate screens, each is two ticks behind).
- Data converted by Python (`tools-py/make_assets.py <target>`, Makefile rules), never
  by hand; shared constants in `build/data/*.i`.
- The owner plays each step before the commit and compares with the original.

## 5. Sound

Beast's strategy (`modules/paula-sound`, the module's `sound.md`): **run the original music
player (68000 code) on the 68030 and imitate the sound chip on the DSP** rather than
converting the music (approximate).
- The player runs at the VBL (1 % of the 68030); its hardware accesses (`$dff0xx` of Paula,
  DMACON, busy waits) are redirected by a table of patches checked against the
  disassembly; caches flushed after patching (`flush_caches`).
- The DSP (`son.a56`) resamples 8 voices (music and sound effects separate) at 32780 Hz.
- TT (no DSP): the 68030 does the mixing (`son_tt.i`, 8-bit DMA at 12517 Hz, ring filled at
  each VBL).
- Reference: the same player in a 68000 emulator in Python (`son.py`, machine68k) -> WAV,
  compared with Hatari's recording (`scripts/sound.sh`).
For another Amiga game: same principle, a new table of patches; for an ST game (YM):
the player runs as it is (the Falcon has the YM2149). Music already as samples (MP3, PCM): the
falcon-mpeg library (`~/Projets/falcon-mpeg`: MP3 on the DSP, PCM by DMA; Velocity).
PC game with AdLib music: the game's driver ported to the 68030 and the OPL2 on the DSP (`modules/opl2-dsp`, Wing
Commander: 24 585 Hz, 53 % of Hatari's DSP; real machine not measured yet). Let the player choose at the start: no
sound, DSP, MT-32 (a default after 10 s, so scripts and players without a keyboard do not hang).

**DMA counter non-atomic read** (`$ffff8909`/`$890b`/`$890d`): the 3-byte DMA play position
is read one byte at a time; the high byte can change between reads, giving a position off by up
to 65 536 bytes. Hit three times (Beast Paula, Wing Commander OPL2, Dangerous Racing engine):
any code that reads the DMA position to decide where to write into the play buffer **must re-read
and verify**:
```asm
.rdma:  moveq   #0,d0
        move.b  $ffff8909.w,d0      ; high
        move.b  d0,d2               ; save
        swap    d0
        move.b  $ffff890b.w,d1      ; mid
        lsl.w   #8,d1
        move.b  $ffff890d.w,d1      ; low
        move.w  d1,d0               ; d0.l = 24-bit address
        cmp.b   $ffff8909.w,d2      ; high byte changed?
        bne.s   .rdma               ; yes: retry
```
Hatari's DMA counter is atomic (the bug is invisible there). On real hardware, without the
verify loop, the VBL handler occasionally writes to a wrong position in the buffer, producing
pops, silence or data corruption. The symptom is intermittent and hard to reproduce, which makes
it costly to diagnose after the fact: **add the verify loop in every DMA-position read from
the start**.

## 6. Data and memory

- **One .DAT file per level**, read during the loading screen like the original (in
  chunks at each VBL: the loading screen stays animated), into a single buffer the size
  of the largest need; access through pointers `dat_<file>` (`modules/packages`).
- **LZB compression** (`tools-c/lzb.c`, `src/lzb.i`): a format close to LZ4, decompressed in
  place by slices (~2 MB/s under Hatari). Beast: 30 MB -> 9 MB.
- **Shifted versions recomputed at load time** rather than stored (`decalages.py`,
  `gen_morceau`): 9 MB -> 3.2 MB; the computation is checked at build time (numpy).
- **4 MB version**: the same files in a compact format, shifting done while drawing, chosen at
  startup from the free memory (EmuTOS 1.4 on 4 MB: 3.7 MB free). Identical rendering. Data read through
  handles: a cache of blocks read on demand, same program (`modules/block-cache`, Wing Commander: 7.9 MB of
  images in a 1.4 MB cache; its bugs provoked by a tiny cache that spoils what it puts out).
- **Buffers needed once** (a converter, a first installation): last in the BSS, given back by a second `Mshrink`
  after the load (`basepage`); no reference changes.
- Check a load byte by byte: `-DDUMP` writes each package read to C:.
- **In-place decompression**: the room needed is `gap + stream` (read in the header), a bit more than the
  decompressed size (Beast STE: pictures of 32032 bytes unreadable with a limit of 32032: 32048 were needed).
- **Black screens**: measure them (captures every 25 VBLs, sorted black / loading screen / game); read
  everything during the loading screen (a package read at the first drawing: 8 s of black on a floppy); during a
  long loading without a planned screen, a still picture on the TOS screen (outside the heap) rather than black.

## 7. Optimisation (after the faithful version)

- **Profile per routine in game** (`-DMESURE=n` in Beast, timed call macros, Timer A or the 200 Hz
  clock), per level, with a simulated joystick; `-DMESURE_1T`: one tick per frame (the work
  of a frame at 50 fps). Without touching the code: Hatari's profiler, `scripts/variant.sh` (the
  symbols) then `scripts/profile.sh` (ms per frame at 16 MHz per routine; Lost In Fractal Time,
  2026-11: 0.85 ms a 32-pixel sprite, the web lines 23 ms of a 40 ms frame). Compare the same game
  state: a scenario where the enemies die faster draws fewer sprites (count the calls).
- Cheap gains found that way (Lost In Fractal Time): a line with both ends on the screen drawn
  without the clipping (-3 ms a frame on 320 lines); a sprite line that puts nothing in its last
  screen group skips its writes (the screen writes in ST-RAM are most of a masked blit).
- **Each step keeps the rendering identical**: `scripts/freeze.sh` before/after, `compare_png.py`
  (in RGB: the indexes may change). **Targeted** captures on what the change touches;
  the full series only for a change that touches the whole rendering.
- Keep the table of the steps (ms per frame, per scenario) and of the abandoned attempts, with the
  why (Beast: `modules/hardware-tests/optimisation.md`, an example of a log).
- Beast's gains, in order: write the screen only once (OR in the registers), do not
  read the screen back, skip empty or opaque groups, copy only the dirtied groups, two
  planes per instruction (long words), loops in the instruction cache, empty tiles as a
  null pointer. Losing attempts: fine coverage tests (they cost more than they skip),
  a single pass too long for the cache.
- **Modes chosen by the player** when the original does not hold 50 fps: "Quality" (identical to
  the original, the original's fixed rate) and "Performance" (assumed differences: black band, fewer
  decorative objects); "Unlocked" (Quality at the real rate) with fast RAM.
- Rate: a steady 25 fps is better than an irregular 25-50 (the owner's finding).
- **Mirrored pictures made while drawing** (memory counted): a 256-byte table of reversed bytes, bytes read
  backwards and written forwards (~30 cycles per byte on a 68000), only the colour variants drawn,
  edge of the picture by an OR of the mask's columns; keep the last one made. Beast STE 1 MB, walking left in
  the forest: 2.96 -> 2.10 VBLs per frame (right: 2.05); a jump (still picture) hid the cost.

## 8. Machines: VGA, TT030, CT60

The base (`falcon.i`) already handles them; points to respect in the game's code:
- **Other machines (ST, STE...)**: `machcheck.i`, at the top of `start`, refuses them with a TOS message and
  the desktop again (testers in an ST emulator: address error, 2026-12-06). Each game sets `MACH_TARGETS` (1 ST,
  2 STE, 4 TT, 8 Falcon) and its text; **68000 code only before the check** (vasm makes a far `bsr` a `bsr.l`);
  `scripts/machine-test.sh`, `tools-py/check68000.py`; `modules/machine-check/machine-check.md`.
- **VGA**: modes written for RGB, converted by `screen_mode`; screens allocated with `vga_margin`
  (`alloc_margin`); logic on `clock50` (60 Hz -> 50 ticks/s); never count VBLs. The mode
  change clears the whole shown screen (margins included) with the desktop's background colour
  (EmuTOS: white, visible in true colour): `clear_margins` makes them black again (Velocity, 2026-10-29).
- **RGB at 50 Hz**: the original TOS 4.04 of a real Falcon whose desktop is in NTSC keeps its PAL bit
  in `VsetScreen(.., 3, mode)` (60 Hz: game and music 20 % too fast; Beast, 2026-10-23):
  `VsetMode(mode)` after each `VsetScreen` that changes the mode (`set_pal_mode`), and `measure_vbl` at
  startup as a safety net (`vbl_60` if the VBL stays at 60 Hz). Hatari does not reproduce it.
- **TT**: the same executable; draw into `alloc_margin_tt` buffers (fast RAM),
  `show_screen` copies the window into TT low; palette through `palette_addr`; wide screens
  (640 px): one pixel in two; no DSP (sound by the 68030), no joypad.
- **CT60 (68060)**: no 64-bit `mulu.l`/`divu.l`, `movep`, `cas2`, `chk2`;
  `flush_caches` after modifying code (branch cache included); `cpusha dc`
  before showing a screen, and after clearing a screen or its margins (`alloc_margin`,
  `clear_margins`: zeros left in the cache, garbage on a real CT60); hardware waits by bus reads, never by `nop`;
  display loop always locked on a VBL. Hatari in 68060 mode: checks the execution, not the
  speed. Fast RAM: data in Mxalloc mode 3; never a screen in fast RAM for the
  Videl (`fast_to_st`). Option of drawing buffers in fast RAM: to measure on a real card.
  The real DSP runs at about half the speed of Hatari's (Velocity, 2026-10-30): a CT60 may do
  the DSP's work faster itself.

## 9. Tests on real hardware

- `docs/hardware-tests.md` (generic template already filled for the base): one table per domain
  (startup, RGB/VGA video, performance, sound, controls, CT60, TT, tools M and R), columns
  Test / How / Expected / Result. **Each feature that depends on the hardware adds its
  tests there** when it is written.
- `scripts/kit-test.sh`: the kit to copy to the machine (game, measure variants, tools,
  README.TXT, TESTS.TXT in CR/LF, VERSION.TXT with md5 and git version, the data in `DATA/`:
  section 10).
- `BANCMEM.PRG` (memory throughput, copies to the screen, chunky->planes) and `RASTEST.PRG` (Videl
  rasters) measure what Hatari cannot: their results decide the next options.
- **The frame rate on the real machine**: a variant (`-DSHOW_FPS` in Lost In Fractal Time) counts the
  frames shown in each second of the 50 Hz clock and writes frames x 100 where the score is drawn
  (002500 = 25 fps: no new display code); built by `kit-test.sh` (`VARIANTS`) for the busiest place,
  in an autotest scenario (one tick per frame: the same frames as under Hatari), and played by hand.
  Hatari's values (`scripts/fps.sh`) go into `docs/hardware-tests.md` section D.

## 10. Release (even private)

- **Layout of every ST / Falcon / TT game (the owner's rule, 2026-11-22)**: the folder of the
  release holds only the program(s) (`GAME.PRG`, its variants) and `README.TXT`; **all the data
  files go into a `DATA` subfolder** next to them (`.DAT`, music `.MP3` / `.PCM`, pictures, the
  saved high scores...). The program opens each one as `DATA\NAME.EXT` (vasm: `dc.b
  "DATA",92,"NAME.EXT",0`, a backslash written as 92: section 12; digits patched at run time
  move 5 bytes further); the generators write into `emu/hd/DATA/` (Hatari's C: drive holds
  the programs, `DATA/` the data), the zip is `GAME/` = programs + README.TXT + `DATA/`. Done in
  Dangerous Racing (2026-11-18) and Lost In Fractal Time (2026-11-22). A new project does it
  from the start; an older one when it is next released.
- `readme.txt` in English, ASCII (readable on the TOS): description, requirements,
  installation, controls, modes, features of the port, **credits** (publisher, developer,
  authors, music, cover art; other people's code run or transcribed; tools).
- Tagged versions (`v0.1`...), test kit regenerated, `VERSION.TXT`.
- Before a release, **a first start from a fresh copy**, in an empty folder (`HD=folder`): Wing Commander's disks always
  had a file made on the Mac, whose converter did not exist: any new player would have stopped there. Compare the files to the bit.
- **Before every release, the 4 key configurations (the owner's rule, 2026-11-30, every project)**: the release
  folder run under Hatari on a Falcon at 16 MHz and on a 68030 at 32 MHz with fast RAM (`--cpuclock 32 --ttram 64
  --addr24 off`), each in RGB and in VGA (and the TT if the game runs there), the release build going on its own
  through the opening, the title and a little of the game (`-DTITLE_AUTOFIRE=n`, Esc at a tick); captures at regular
  intervals, a contact sheet per configuration, every one looked at: wrong colours, a palette left over, a crash, a
  black screen. **At most 2 minutes a configuration, 8 in all** (`--fast-forward on`, no window). Model: Lost In
  Fractal Time's `scripts/release-check.sh` (~2.5 min for the 4). Its v0.9.6 went out with Mandy cyan and the wasps
  green (the palette written to the Videl unconverted, `$00RRGGBB` for `$RRGG00BB`), seen by a player: a capture made
  at the time showed it, nobody looked.
- **And the machines it refuses** (2026-12-06): each program of the zip on an ST (TOS 1.04) and an STE (TOS 1.62),
  `scripts/machine-test.sh PROG.PRG st|ste [TOS]`: its message, then the desktop; `tools-py/check68000.py` on each
  program (section 8).
- **Build the release once from a fresh worktree** (`git worktree add`, `make`): Wing Commander's game depended on two
  generated files missing from its Makefile, which only an old `build/` was hiding.
- Never any data of the original in the repository (gitignore: `orig/`, `assets/extracted/`...); before publishing a
  repository or a release: `tools-py/audit_release.py` (section 17).
- YouTube videos of a release (three films: Mac / PC, Falcon accelerated, Falcon standard; title cards and thumbnails
  with the title-screen logo): `modules/youtube-video/youtube-video.md`.

## 11. Working with Claude Code

- The project's `CLAUDE.md` = the working memory: commands, variants, decisions, conventions,
  traps. Keep it up to date with each variant or decision (Beast: ~200 lines, used at each
  session).
- Explain the choices to the owner in their language (French so far); present a deduction not
  observed as "to be confirmed".
- Offer the test to the owner before each commit, and wait for their feedback.
- Targeted checks: choose the captures that cover the change rather than chaining
  full series ("we are not moving forward").
- Claude's memory (the project's memory folder): only what is neither in the code nor in
  `CLAUDE.md` (preferences, feedback, resume point).
- Skill `atari-port` (`~/.claude/skills/atari-port`): recalls this method in any porting
  project.

## 12. Known traps

**vasm**
- `elseif` always taken as true: nest `if` / `else` / `endif`.
- An expression of several symbols defined further down: may be computed wrongly; define the
  constant after its components, check in a listing (`-L file`).
- Labels that are directives (`image`, `text`...): avoid them.
- 68040/68060 instructions in `-m68030`: `dc.w` (e.g. `cpusha dc` = `$f478`, `bc` = `$f4f8`).
- `\\` in a string stays two bytes: a path `"DIR\\FILE"` works on Hatari's GEMDOS drive and names every file `DIR.*` on
  a real TOS (Beast's installer, 2026-11-07). Write `"DIR",92,"FILE"`.

**Hatari (Falcon)**
- Videl rendered in one block per frame: no rasters, `$ff820e` ignored, `VWRAP` = displayed width,
  fine scrolling (`$ff8264`): compensate VWRAP by one group (to be confirmed on a real Videl).
- No bus stealing by the video: optimistic measures (true colour and VGA above all).
- 68060: speed not representative. DSP: about twice as fast as the real one. Port A joypad: cannot be
  simulated without `--joy2`.
- Port A joypad, real Falcon: read `$ff9200` (buttons) right after the row is selected and the delay,
  before `$ff9202` (directions): read a few instructions later, button A of row 0 is never seen
  (beast-falcon 2026-10-24, then again in Tempest and Wing Commander, which had the older `ikbd.i`).
  A fix to a base file (`falcon.i`, `ikbd.i`, `lzb.i`) goes into `template/` and into the other
  ports the same day: each port keeps its own copy.
- The TOS path of the keyboard (`Kbdvbase`/`joyvec`) received nothing under EmuTOS: read the IKBD yourself.
- EmuTOS boots in >200 VBLs (68060: ~1000): captures at 400 VBLs at least.
- Short `keypress` through the FIFO: too short for programs that read the state of the keys: `scripts/keyhold.sh` (real
  time, held 0.25 s). `keytest.sh` under fast forward can reach its VBLs before the key is sent ("missing captures").
- A capture depends on the breakpoints: the same program, other VBLs asked: one frame can differ by a line of a sprite (the
  flip's timing). Before suspecting the code: run the same list of VBLs, and compare with the neighbouring frames.
- `--trace os_base,gemdos`: each Mxalloc, Mshrink, Fread in the log, without touching the program (`scripts/mem_test.sh`).
- `keydown` through the FIFO: for the digits, the code sent gives the next scancode.
- The GEMDOS drive (`--harddrive`) goes through the host's file system, whatever the TOS: wrong paths, failed `Frename`,
  several files of the same name are all hidden. Anything that writes files (an installer) is also tested on a real FAT16
  image (`modules/byod/scripts/install_fat.sh`: EmuTOS on IDE, `--ide-master d.cdr --gemdos-drive skip`). Its reads are
  also free: a real Falcon on a memory card took ~4 times longer than Hatari for Beast's installation.
  The GEMDOS drive also keeps every register across `trap #1`; a real TOS may change d0-d2/a0-a2 (EmuTOS does): a value used after
  a GEMDOS call lives in d3-d7/a3-a6. Wing Commander II: twice a change passed on the GEMDOS drive and failed on the FAT image.

- A breakpoint without `:trace` stops in Hatari's debugger: a run without a window (`--parse`) waits
  for ever. Every breakpoint of a script: `:trace` (and `:file` for its commands).
- `--sound off` (the measuring scripts): polling the DMA sound counter (`$ff8909-$ff890d`, read twice
  until equal: a mixer's position) took 4 to 13 ms a frame in Lost In Fractal Time's profile, the
  same code costing little on a real Falcon as far as we know: set it apart (`profile.sh` `SKIP=`)
  and compare frame rates of builds measured the same way.

**Hardware / TOS**
- **The IKBD's joystick events only tell changes**: one lost (an ACIA overrun during a long masked stretch: loading, a mode
  change; `ikbd_irq` drops the packet in progress) leaves the last direction in `joy1` until the next event. Dangerous Racing's
  testers (real Falcon, TOS 4.04, 2026-11-29): a direction held on the title, the mode moving by itself, the arrows dead until a
  joystick fire. `ikbd.i` asks for the state (`ikbd_resync`, IKBD `$16`): after `install_ikbd`, on entering each menu, and after
  an overrun (`ikbd_check`, in `controls_read`; a game reading `joy1` itself calls it). Keys lost in an overrun cannot be asked
  again. Hatari answers `$16` but never overruns: test by setting `joy1` before the call.
- Video address: `$ff8201`, `$ff8203`, then `$ff820d` (otherwise the low byte falls back to 0).
- MFP under TOS: software end of interrupt (`bclr` in ISRA/ISRB).
- **Never hardcode a drive letter** (not even C:): the player's hard disk can be any letter (O:, P:...),
  especially on Falcons with small partitions. Use `Dgetdrv` (`$19`) to get the current drive; `Dsetdrv`
  only as a fallback when `--auto` leaves the drive on A: or B: (Wing Commander 030, 2026-11-15).
- Mxalloc does not clear: make the screens black; screens in ST-RAM aligned on 256.
- A mode change (VsetScreen) clears the shown screen with the desktop colour: margins to make
  black again (section 8).
- **The desktop's palette at the exit is `falcon.i`'s** (`desk_pal`, saved before any video change, written back last:
  `desk_pal_restore`). The game never saves "the system palette" itself: in `main` the game's mode is already set (true
  colour: colour 0 is the border; Velocity 1.32 gave back its black border, the desktop's windows black), and never writes
  a palette after the exit. Check the return by the registers, not by a glance: `m $ff8240-$ff8260` and `m $ff9800-$ff9c00`
  in Hatari's debugger before the launch and after the exit, identical, under EmuTOS and TOS 4.04 (2026-11-30).
- **The desktop's Videl state at the exit is `falcon.i`'s too** (`save_videl` at startup, `restore_videl` after the
  TOS's VsetMode / VsetScreen; after mikrosk's ScummVM backend): the registers alone do not tell the whole state. The
  Videl takes its shift mode from the last of `$ff8260` (ST shifter: ST low, ST medium, the Falcon's 4 colours) and
  `$ff8266` written: writing `$ff8266` after the TOS had set a 4-colour desktop left it reading 4 planes, the
  registers read back identical (2026-12-06, all ports). Check the return from several desktop modes (16, 4 and 2
  colours, ST low, ST medium, ST high in VGA), registers and a capture of the desktop.
- **Every change of video mode, screen or palette is checked for its blackouts and flashes** (owner's rule,
  2026-12-02: the same palette defects came back in every port). The full 12-rule checklist with the
  bug catalog across all projects is in `modules/palette-safety/palette-safety.md`. At each such change, check that:
  - the palette is black **before** anything slow or visible happens: reading a file (the last picture stayed in
    its colours during the read, then the mode changed: Beast Enhanced's true colour videos), a mode change, a
    new screen address, a picture drawn into the shown screen;
  - the screen shown is cleared (Mxalloc does not clear; a mode change clears with the desktop colour) before the
    palette comes back;
  - the TOS writes no palette of its own: VsetScreen with a mode loads the default palette (white frame under
    EmuTOS): address by VsetScreen(a, a, -1, -1), mode by VsetMode alone, VsetRGB(black) after, the VBL chain
    held black for a few VBLs (Beast's `intro_mode`, `mode_vbl`);
  - the new colours never meet the old picture, nor the old colours the new picture: the palette is asked one
    VBL before its screen when `palette_vbl` writes it a VBL later (Beast's ending: one frame in the previous
    colours at each video frame);
  - the palette is written in the VBL with fast movem (`modules/palette-vbl`), never by a slow loop nor VsetRGB;
  - true colour: no palette, colour 0 of `$ff9800` is the border; back in 8 bits, the 256 registers still hold
    whatever was there: black them before the mode.
  **How:** by the registers at each VBL around the change, not by screenshots (a one-frame flash is missed, and
  under Hatari at 32 MHz + fast RAM the screenshots can be thousands of VBLs old): in Hatari's debugger
  `b VBL = n :trace :once :file f.ini` for each VBL of the window (find it first with `b pc = <routine>` and
  `e VBL`), f.ini holding `m $ff8200-$ff820e` (address), `m $ff8264-$ff8268` (SPSHIFT: `$0100` true colour, `$0010`
  8 bits), `m $ff9800-$ff9840` (palette); no VBL may show a non-black palette with a screen that is not yet the
  new picture. In the four configurations (16 / 32 MHz + fast RAM, RGB / VGA), and on the TT if it is a target.
  Then on real hardware: `docs/hardware-tests.md` (Hatari's Videl hides the beam).
- Drawing overflowing before line 0 or on the edges: plan allocated margins.
- **A key held when the program takes the ACIA vector** (`install_ikbd`): the TOS never sees the release and
  repeats and clicks for ever. `falcon.i` clears conterm (`$484`) bits 0 and 1 from the start and gives it back at the exit
  (click alone: still ~1 s of sound with a key held over 4 s). Left as it is: the desktop may click after the exit, until the
  next key press. Measured under Hatari only (demo: Falcon RGB, VGA, TT, EmuTOS): count the TOS's YM writes (`--trace psg_write`: a
  ROM `pc`), which music does not mask, and record the sound. A Falcon game whose DAC takes only the matrix (`$ff8937` = 2) does not
  play this noise, though the TOS still writes (Beast, Velocity): a silent recording alone proves nothing. Key codes in the FIFO: `01` is Esc, `1` the character.

**Hatari / TOS (session of 2026-10-17)**
- TOS 1.62 + `--auto` + a path longer than 13 characters (`A:\BEAST1M.PRG`): the TOS overflows a buffer (copy of
  the path at `$86b2`, over an AES structure): "double bus/address error" back at the desktop. Not a fault of the
  game: a short name (`A:\BEAST.PRG`); not reproduced with an empty program, nor under TOS 4.04 / 3.06 / EmuTOS.
- `--auto` starts the program in medium resolution (STE): it goes back to it when quitting, that is normal (give
  back the resolution found; forcing another one breaks the desktop); `--tos-res` changes nothing.
- Debugger: `b ($addr).l ! ($addr).l :trace :file x.ini` (stop at each change of the value: who overwrites this
  memory?); `--debug-except bus,address,illegal,zerodiv,chk,trapv,privilege`; the PC of a bus error may
  be the prefetched address (disassemble around it); without a symbol table (`-nosym`) the names do not resolve:
  go through test options; `$462` (the TOS's VBL) is ~250 behind Hatari's counter.
- Floppies: `--fastfdc off` (speed of the real drive: ~6 KB/s); change the floppy at a given VBL:
  `setopt --disk-a image.st` in the file of a breakpoint `b VBL = n`.
- `keytest.sh`: with `--fast-forward`, the press starts after 3.5 real seconds (thousands of VBLs); if Hatari has
  already finished, the FIFO is no longer read (bounded write in the script): take distant VBLs.
- Two different builds do not give the same frames in free play (timings): compare frozen captures
  (`-DFREEZE`), and a reference built cleanly (`git archive` / worktree), never the files of `emu/hd`
  (stale: `make` does not redo everything).
- GNU make 3.81 of macOS: seen twice spinning idle (100 % CPU) after files were deleted: kill it,
  run it again.

**make**
- The Makefile is not a prerequisite of the programs: changing `OPTS` alone rebuilds nothing, the old program stays
  (`make -B target`, then check with `md5`).

**zsh (the shell of the sessions)**
- No splitting of variables (`set -- $v`, `for x in $L`): `bash -c` or `${=L}`; a pattern without
  a match stops the command (`*.OVL`): `bash -c 'shopt -s nullglob; ...'`.

**Python -> Falcon**
- numpy: always `.astype(">u2")` on output (scalars and `np.concatenate` go back to
  little-endian).

## 13. Evolving the framework

- At the end of each big piece of work of a port: ask what is reusable, and bring it
  up into the kit (code generalised and tested in a project created by `new-port.sh`, or
  simply a line in this document). Note the version of the kit used (`.kit-version`).
- `modules/`: proven code but still tied to Beast, to adapt (Paula/DSP sound, packages and
  shifted versions, Amiga analysis). When a second port uses it, generalise it and
  move it into `template/`.
- Specific to Beast for now (not to be taken as a rule): the 288x200 window,
  the 8-bit "dual playfield" engine, the 16 shifted versions, David Whittaker's music.
- History of the kit's changes: `CHANGELOG.md`.

## 14. STE target (AGT, C++)

Sister projects of Beast: `~/Projets/beast-ste` (STE 4 MB, hard disk) and `~/Projets/beast-ste-1m` (STE 1 MB,
floppies); their `CLAUDE.md` have the detail. Why the STE: Hatari emulates it cycle-exact (rasters, hardware
scrolling, Blitter, DMA sound): the tricks are checked by capture, which the Videl under Hatari does not allow.
- **Engine**: AGT (Atari Game Tools, dml), kept as it is in a shared repository (`~/Projets/agtools`); the game in
  C++ (gcc 4.6.4 m68k-atari-mint) and RMAC. Display list by Timer B (palette and video address line by
  line: parallax by bands in hardware scrolling), objects by the Blitter, 25 fps; the Mega STE goes to 16 MHz
  with the cache (+ delay of the list entries).
- **RMAC traps**: local labels `.l` `.w` `.s` `.b` taken as size suffixes (`.ligne`, `.o`);
  expressions evaluated left to right without precedence (`a+3*b` = `(a+3)*b`).
- **AGT traps**: `g_vbl` decreases; palette to write after `shift.init()`; AGT's `-Ofast` triples the size of the
  code (`-O2`); link only what is used (pflib, spritelib: -67 KB); data scripts: export `AGTROOT`.
- GNU make 3.81 of macOS: `TOOLCHAIN_PREFIX` as an absolute path; 8.3 file names (beyond, Hatari runs
  another program).
- **Memory of a 1 MB STE**, program loaded: TOS 1.62 ~765 KB free, EmuTOS ~751, TOS 2.06 ~740; Beast fits
  with 11 KB to spare under 2.06 (1 MB version: no foreground except two sceneries, sound at half rate, underground
  as a module loaded on demand, mirrored pictures made while drawing; `beast-ste-1m/docs/version-1mo.md`).

## 15. Floppy version

Beast STE 1 MB on 3 floppies (`beast-ste-1m/docs/disquettes.md`, `modules/floppies/`).
- 800 KB `.ST` images (80 tracks, 2 sides, 10 sectors, FAT12, 793 clusters of 1 KB: every STE TOS) by
  `disquettes.py`; non-executable boot sector with a serial number (bytes 8-10) per floppy.
- Compressed program that unpacks itself (`compacte_prg.py`: 163 -> 67 KB, free memory unchanged).
- Distribution: a loading screen is read from the floppy still in the drive (entry screens with the level
  before, exit screens with the level); common files duplicated if needed.
- Floppy change without a key: file missing -> message ("Please insert disk n") in the text band of
  the loading screen (even finished) or on a black screen; the boot sector read (`Floprd`) every
  25 VBLs until the right number; then a **forced media change** for the GEMDOS (`disque.s`: `hdv_mediach` answers
  2, `hdv_rw` E_CHNG, `hdv_bpb` puts the vectors back; a `Dfree`): the TOS's VBL, which sees the changes, does not
  run under the game's engine.
- Real drive under Hatari (`--fastfdc off`): ~6 KB/s (Beast's plain: ~50 s); a short program name
  (TOS 1.62 trap, section 12).

## 16. Several versions, sister repositories

- **One version per repository** when they really diverge (Beast: STE 4 MB / STE 1 MB): clone, then remove from
  each repository what serves the other:
  - sort the test variants by their `#include` chains (a variant that includes a variant);
  - `unifdef -DX` / `-UX` on the sources; it leaves the compound expressions (`defined(X) && ...`): simplify
    them by hand; look for the macros that became orphans (defined only under the removed branch);
  - check programs identical byte for byte (md5) against a clean build; a variant of one
    version that tried an option of the other changes: remove it.
- **Carrying from one repository to the other**: review the commits since the last common version, sort them
  (relevant / not relevant), have the owner choose and write their choice down (Beast: the reading of the controls
  carried to the Falcon, the STE's projectile kept like the original).
- The same version number while the versions move together (V0.5); its own number once one of them moves on (Beast
  Falcon V0.7, STE V0.5). Check that the title screen's font has the digits of the number (the Falcon's lacked the 5,
  the 6 and the 7, one at a time).

## 17. Bring your own data: the player brings the game

The programs and the repository hold nothing of the original; the player brings their copy and a converter makes
the port's data files. Done three times: Wing Commander (GOG copy, 68030 converter at the first start, ~10 s under
Hatari), Beast 030 (Amiga disks: IPF or WHDLoad; `INSTALL.PRG` ~10 min on a real Falcon, or a PC / Mac converter in
~10 s, the same files to the byte), Beast STE (68000, 30 min). Detail, measures and Beast's files: `modules/byod/`.
- **Order**: separate the program from the data (no `incbin`, rendering identical to the pixel); audit; decide the
  accepted sources (legitimate copies only: Beast refuses the cracked disks); the Python tools stay the reference;
  the converter on the target is checked against them piece by piece, to the bit (a test program, `conv_test.sh`).
- **Audit** (`tools-py/audit_release.py`): every window of the original's data (`--orig`: the disk images and the
  files unpacked from them, not the texts of an install) searched in the programs, the kits and the git history.
  32 bytes for texts and pictures; 12 to catch small tables copied by hand, reading each hit (code idioms match by
  chance). Wing Commander: quotes of the game's texts left in older versions of a doc: the history needs the audit too.
- **Recognition**: a fingerprint of what the converter reads (size and CRC32 per file, or one hash of everything);
  another copy is refused with a message that names the file, before anything is written.
- **Recipe + engine** (Beast) rather than porting thousands of lines of data tools to the target: the Python takes
  its decisions once and writes a bytecode of ours (operations, offsets, indexes; the pixels and colours read in the
  player's copy at their address); the same bytecode runs in Python (reference, PC converter) and on the 68030.
  Integer algorithms wherever both must give the same result (no PIL in that path).
- **Installer**: checks first (memory, files, room on the drive), a working folder, each output checked, files
  moved in place at the end; every `Fopen`/`Fwrite`/`Frename` checked (vasm's `\\` and Hatari's GEMDOS drive hid
  a broken installer: section 12). Started by the game when its data are missing. Time it on the real machine.
- **Speed on the target**: light compression settings (depth 16, no lazy choice: 3 times faster, files +5 %), do
  not compute what the packed format drops, cache the expensive intermediate results, aim at the smallest machine
  from the start (Beast: 2.9 MB at the peak, a 4 MB Falcon).
