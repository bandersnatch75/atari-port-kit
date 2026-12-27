# The method: porting a game to the Falcon030 / TT030 / CT60 (and the STE)

Rules first; where a rule was learnt, the source is in parentheses (project and version or
date), so that it can be checked. The stories and figures behind the rules are in `history.md`
(same section numbers); long rule sets in `framework/` (`palette-safety.md`,
`machine-check.md`); how our games are presented in `house/README.md`. Measured figures are
under Hatari, Falcon 16 MHz, unless said otherwise. The kit grows with each port (section 13).
Section numbers do not change: projects cite them.

## 0. Principles

1. **First a version faithful to the original** (same speeds, same values, same rendering), on
   the reference machine (Falcon 16 MHz, 14 MB, RGB). The variants (4 MB, 50 fps, VGA, TT,
   CT60, "remastered") come next, without closing the door on them.
2. **Logic at a fixed 50 Hz, rendering separate** (decisions 1 and 2 of the template `CLAUDE.md`).
3. **Measure before deciding, profile before optimising**: intuitions about the Falcon are often
   wrong (Beast).
4. **The reference rendering does not move**: every optimisation keeps a rendering identical to
   the pixel (frozen captures compared).
5. **Everything is checked by the picture**: automatic captures under Hatari (no window), read and
   compared; never "it should work".
6. **The owner tests before each commit** (Hatari, the original in its emulator); their
   observations correct the deductions made from the static code.
7. **Everything Hatari does not emulate goes into `docs/hardware-tests.md`**, as you go.
8. **The documents live with the code**: analysis of the original, dated decisions, measures,
   abandoned attempts with their figures.

## 1. Starting a port (day 1)

```bash
TOOLS=~/Projets/beast-falcon ~/Projets/atari-port-kit/new-port.sh ~/Projets/<game>-falcon "Game title" GAME
```
- `TOOLS=`: reuses the tools already built by another port.
- Fill in the remaining `{{...}}` of `CLAUDE.md` and `readme.txt` (the script lists them).
- `make && scripts/shot.sh DEMO.PRG 400`: the skeleton (`src/demo.s`) must show a gradient
  and a square; `scripts/run.sh` to play with it (arrows, Space, Esc).
- The original aside in `orig/` (gitignored), with what is needed to run it (`scripts/amiga.sh`
  for an Amiga game: FS-UAE + WHDLoad; adapt for ST, arcade...).
- First commit, then a branch per big piece of work if useful.

The skeleton holds the proven base: `falcon.i` (init/restore, VGA, TT, CT60, fast RAM, machine
check), `ikbd.i` (keyboard, joystick, joypad), `lzb.i` (compressed data), the Hatari scripts, the
test tools for a real machine (`BANCMEM`, `RASTEST`) and the generic test document. `demo.s` is
the model of the game loop: read it before writing the game's loop. How the game is presented
(logo, screens, files, release): `house/README.md`.

## 2. Phase 1: analysing the original

- **Extract** the game's files (disk format, compression) into `assets/extracted/` (gitignored);
  tools in `modules/amiga-analysis/` (ByteKiller, recursive disassembly, memory image, FS-UAE
  states, screen rebuilt from the copper list).
- **Disassemble by recursive descent** (follows the branches from entry points, a label file
  "ADDR name" enriched as the analysis goes). Rebuild the game's memory image at startup.
- **Dynamic analysis**: saved states of the emulator, provided by the owner at the requested places.
- The VBL interrupt's code and relative calls (`bsr`) escape searches by address; a static
  deduction is "to be confirmed" as long as it is not seen (Beast).
- Everything in `docs/analysis.md` (memory maps, formats, routines, addresses): the reference for
  the rest of the project.
- **Take the values as they are** (speeds, tables, durations in 50 Hz PAL VBLs); an NTSC
  original (60 Hz): decide the conversion explicitly and write it down.

## 3. Phase 2: prototype and choice of the engine

Before writing the game: a prototype of the worst screen (the most layers, the most movement),
measured (`-DBENCH=1`, `scripts/bench.sh`), in two or three architectures (Beast's: 8-bit planes
beat true colour, `history.md`). Measured facts that guide the choice:
- **Memory is the limiting factor**, not the instructions: ~0.13 us per byte read or written, a
  20 ms frame = ~155 KB of traffic; copying 36 KB = 9 ms (`move.l` or `movem.l`, the same). Read
  and write fewer bytes; unrolling loops is useless.
- **256-byte instruction cache**: keep the hot loops short, the rare cases out of the loop (Beast).
- Data cache: helps repeated reads, not streams.
- **Blitter**: no gain (CPU and Blitter wait for the ST-RAM at the same rate).
- **DSP**: perfect for the sound; useless for 2D rendering (no access to the screen); for 3D, a
  geometry coprocessor (Velocity).
- **Videl rasters**: not rendered by Hatari, so not checkable there; possible on a real Falcon in
  RGB if the write fits in the line's blank (`RASTEST.PRG`).
- Shifting while drawing costs almost as much as a precomputed version: useful to save memory (Beast 4 MB).

The techniques already tried, with their figures per machine: `techniques/` (pixel output, DSP
geometry, visibility order, textures, rasters...). Write the decision, the figures and the
alternatives in `docs/decisions.md` (and `CLAUDE.md`).

## 4. Phase 3: implementing, level by level

- **Game loop** (model: `demo.s`): 50 Hz ticks elapsed (`clock50`, 4 at most), logic per tick,
  then one rendering into the hidden screen, `show_screen`, `vsync`, swap.
- **Build variants** (`-D`), in the Makefile, each documented in `CLAUDE.md`:
  - `AUTOTEST=n`: joystick simulated by a deterministic scenario (captures without anyone);
  - start at a precise place (positions, objects taken, state of the world) to test a passage;
  - `FREEZE=n`: one tick per frame, then frame n stays (captures comparable to the pixel);
  - `BENCH`, measures, a bar of the working time, variables copied to memory for `scripts/memtrace.sh`.
  Check that a variant really differs (`md5` of the .PRG; zsh does not split `$opts`: `bash -c`
  or `${=opts}`).
- **Check each step by the picture**: `shot.sh`, `series.sh` (frame by frame), `keytest.sh` (a key
  held + a control key without effect), comparison with a state of the original
  (`modules/amiga-analysis/compare_etat.py`).
- **Controls read at each VBL** (`controls_read`, `ikbd.i`): reading the state only at each tick
  loses a short press when several ticks follow each other (Beast Falcon).
- **Rendering by layer**: background, foreground, objects; redraw only what changes (groups
  dirtied by the objects, per screen: with two screens, each is two ticks behind).
- Data converted by Python (`tools-py/make_assets.py <target>`, Makefile rules), never by hand;
  shared constants in `build/data/*.i`.
- The owner plays each step before the commit and compares with the original.

## 5. Sound

- **An Amiga game: run the original music player (68000 code) on the 68030 and imitate Paula on
  the DSP** rather than converting the music (`modules/paula-sound`, Beast): the player at the VBL,
  its hardware accesses redirected by a table of patches checked against the disassembly, caches
  flushed after patching; the DSP resamples 8 voices at 32780 Hz; the TT mixes on the 68030 (8-bit
  DMA at 12517 Hz); a Python reference of the player -> WAV compared with Hatari's recording
  (`scripts/sound.sh`).
- An ST game (YM): the player runs as it is. Music as samples (MP3, PCM): `~/Projets/falcon-mpeg`
  (MP3 on the DSP, PCM by DMA; Velocity).
- A PC game with AdLib music: the game's driver ported to the 68030, the OPL2 on the DSP
  (`modules/opl2-dsp`, Wing Commander). Let the player choose at the start: no sound, DSP, MT-32,
  with a default after 10 s (scripts and players without a keyboard do not hang).
- **The DMA play position (`$ffff8909`/`$890b`/`$890d`) is read one byte at a time: re-read and
  verify, from the start, in every read** (Beast, Wing Commander, Dangerous Racing; Hatari's counter
  is atomic and hides it):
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

## 6. Data and memory

- **One .DAT file per level**, read during the loading screen in chunks at each VBL (the loading
  screen stays animated), into a single buffer the size of the largest need; access through
  pointers `dat_<file>` (`modules/packages`).
- **LZB compression** (`tools-c/lzb.c`, `src/lzb.i`): close to LZ4, decompressed in place by slices
  (~2 MB/s under Hatari). In place, the room needed is `gap + stream` (read in the header), a bit
  more than the decompressed size (Beast STE).
- **Shifted versions recomputed at load time** rather than stored, the computation checked at
  build time (numpy).
- **4 MB version**: the same files in a compact format, shifting while drawing, chosen at startup
  from the free memory; identical rendering. Data larger than the memory: a cache of blocks read on
  demand, its bugs provoked by a tiny cache that spoils what it puts out (`modules/block-cache`,
  Wing Commander).
- **Buffers needed once** (a converter, a first installation): last in the BSS, given back by a
  second `Mshrink` after the load.
- Check a load byte by byte (`-DDUMP`: each package read written to C:).
- **Black screens**: measure them (captures every 25 VBLs, sorted black / loading / game); read
  everything during the loading screen; during a long loading without a planned screen, a still
  picture on the TOS screen (outside the heap) rather than black.

## 7. Optimisation (after the faithful version)

- **Profile per routine in game** (timed call macros, Timer A or the 200 Hz clock), per level, with
  a simulated joystick; one tick per frame for the work of a 50 fps frame. Without touching the
  code: Hatari's profiler, `scripts/variant.sh` then `scripts/profile.sh` (ms per frame per routine).
  Compare the same game state: count the calls. The ROM's time (the TOS waiting for the VBL, the
  interrupts) is its own line, not work of the program: before 2026-12-26 it went to the program's last
  symbol (Wing Commander III: 8.8 ms "in render", idle time).
- **Each step keeps the rendering identical**: `scripts/freeze.sh` before/after, `compare_png.py`
  (in RGB: the indexes may change); **targeted** captures on what the change touches, the full
  series only for a change that touches the whole rendering.
- Keep the table of the steps (ms per frame, per scenario) and of the abandoned attempts, with the
  why (example: `modules/hardware-tests/optimisation.md`; Beast's and LIFT's gains: `history.md`).
- **Modes chosen by the player** when the original does not hold 50 fps: "Quality" (identical, the
  original's fixed rate), "Performance" (assumed differences), "Unlocked" (Quality at the real rate)
  with fast RAM.
- A steady 25 fps is better than an irregular 25-50 (the owner).
- **Align the hot tables on 16 bytes from the program's start**: vasm's TOS output puts text, data and bss end to
  end, so a table in bss moves with the size of the code and the data. A payload grown by 362 bytes (2 mod 4)
  dropped Wing Commander III's stock-Falcon build from 35.6 to 25.2 fps, the old code as well (2026-12-27): the
  ships', bolts' and objects' tables read in longs had lost their alignment. `cnop 0,16` at the end of the text
  section and of the data section, and before each hot table in bss (the template's `demo.s`); tables inside a
  payload: padded to 16 in the converter. Check: a variant with 2 bytes more code, one with 2 bytes more data,
  same rate (`scripts/fps.sh`). Compare frame rates between two builds only with this in place.
- **Mirrored pictures made while drawing** when memory counts: a 256-byte table of reversed bytes,
  bytes read backwards and written forwards, only the colour variants drawn, the picture's edge by
  an OR of the mask's columns; keep the last one made (Beast STE 1 MB).

## 8. Machines: VGA, TT030, CT60

The base (`falcon.i`) already handles them; points to respect in the game's code:
- **Other machines (ST, STE...)**: `machcheck.i`, at the top of `start`, refuses them with a TOS
  message and the desktop again. Each game sets `MACH_TARGETS` (1 ST, 2 STE, 4 TT, 8 Falcon) and its
  text; **68000 code only before the check** (vasm makes a far `bsr` a `bsr.l`);
  `scripts/machine-test.sh`, `tools-py/check68000.py`; `framework/machine-check.md` (2026-12-06).
- **VGA**: modes written for RGB, converted by `screen_mode`; screens allocated with `vga_margin`
  (`alloc_margin`); logic on `clock50` (60 Hz -> 50 ticks/s); never count VBLs. The mode change
  clears the shown screen with the desktop's colour: `clear_margins` makes the margins black again
  (Velocity).
- **RGB at 50 Hz**: a real Falcon's TOS 4.04 with an NTSC desktop keeps it through
  `VsetScreen(.., 3, mode)`: `VsetMode(mode)` after each `VsetScreen` that changes the mode
  (`set_pal_mode`), `measure_vbl` at startup as a safety net (`vbl_60`). Hatari does not reproduce
  it (Beast, 2026-10-23).
- **TT**: the same executable; draw into `alloc_margin_tt` buffers (fast RAM), `show_screen` copies
  the window into TT low; palette through `palette_addr`; 640 px screens: one pixel in two; no DSP
  (sound by the 68030), no joypad.
- **CT60 (68060)**: no 64-bit `mulu.l`/`divu.l`, `movep`, `cas2`, `chk2`; `flush_caches` after
  modifying code (branch cache included); `cpusha dc` before showing a screen and after clearing a
  screen or its margins (`alloc_margin`, `clear_margins`), `screen_settle` after the mode change
  (Viewpoint 0.9.5-0.9.7); hardware waits by bus reads, never by `nop`; display loop always locked on
  a VBL. Hatari in 68060 mode checks the execution, not the speed (accelerated Falcon under Hatari:
  68030 32 MHz + `--ttram 64 --addr24 off`). Fast RAM: data in Mxalloc mode 3; never a screen in fast
  RAM for the Videl (`fast_to_st`). The real DSP runs at about half Hatari's speed: a CT60 may do the
  DSP's work faster itself (Velocity).

## 9. Tests on real hardware

- `docs/hardware-tests.md` (generic template already filled for the base): one table per domain,
  columns Test / How / Expected / Result. **Each feature that depends on the hardware adds its
  tests there** when it is written.
- `scripts/kit-test.sh`: the kit to copy to the machine (game, measure variants, tools, README.TXT,
  TESTS.TXT in CR/LF, VERSION.TXT with md5 and git version, data in `DATA/`).
- `BANCMEM.PRG` (memory throughput, copies to the screen, chunky->planes) and `RASTEST.PRG` (Videl
  rasters) measure what Hatari cannot: their results decide the next options.
- **The frame rate on the real machine**: a variant counts the frames shown in each second of the
  50 Hz clock and writes them where the score is drawn (no new display code), built by
  `kit-test.sh` (`VARIANTS`) for the busiest place in an autotest scenario, and played by hand;
  Hatari's values (`scripts/fps.sh`) into `docs/hardware-tests.md` section D (Lost In Fractal Time).
- Do not ask the owner to test on the real machine at each step: Hatari first, the real machine for
  releases and for what Hatari cannot show.

## 10. Release (even private)

- The layout, README.TXT, versions and GitHub: `house/README.md` (programs + README.TXT, data in
  `DATA\`, opened as `dc.b "DATA",92,"NAME.EXT",0`: section 12; the generators write into
  `emu/hd/DATA/`).
- Tagged versions (`v0.1`...), test kit regenerated, `VERSION.TXT`.
- **A first start from a fresh copy**, in an empty folder (`HD=folder`); compare the files to the
  bit (Wing Commander).
- **The 4 key configurations, every project** (the owner, 2026-11-30): the release folder run under
  Hatari on a Falcon at 16 MHz and on a 68030 at 32 MHz with fast RAM (`--cpuclock 32 --ttram 64
  --addr24 off`), each in RGB and in VGA (and the TT if a target); the release build going on its
  own through the opening, the title and a little of the game (`-DTITLE_AUTOFIRE=n`, Esc at a
  tick); captures at regular intervals, a contact sheet per configuration, **every one looked at**
  (wrong colours, a palette left over, a crash, a black screen). At most 2 minutes a
  configuration, 8 in all (`--fast-forward on`, no window). Model: Lost In Fractal Time's
  `scripts/release-check.sh`.
- **And the machines it refuses** (2026-12-06): each program on an ST (TOS 1.04) and an STE
  (TOS 1.62), `scripts/machine-test.sh PROG.PRG st|ste [TOS]`; `tools-py/check68000.py` on each.
- **Build the release once from a fresh worktree** (`git worktree add`, `make`): an old `build/`
  hides generated files missing from the Makefile (Wing Commander).
- Never any data of the original in the repository (gitignore: `orig/`, `assets/extracted/`...);
  before publishing a repository or a release: `tools-py/audit_release.py` (section 17).
- YouTube videos of a release: `house/youtube-video/youtube-video.md`.

## 11. Working with Claude Code

- The project's `CLAUDE.md` = the working memory: commands, variants, decisions, conventions,
  traps; kept up to date with each variant or decision.
- Explanations to the owner in French; code, comments, docs, commits, release notes in English;
  a deduction not observed is "to be confirmed".
- Offer the test to the owner before each commit, and wait for their feedback.
- Targeted checks: the captures that cover the change rather than chaining full series (the owner).
- Claude's memory: only what is neither in the code nor in `CLAUDE.md` (preferences, feedback,
  resume point).
- Skill `atari-port` (`~/.claude/skills/atari-port`): recalls this method in any porting project.

## 12. Known traps

**vasm**
- `elseif` always taken as true: nest `if` / `else` / `endif`.
- An expression of several symbols defined further down may be computed wrongly: define the
  constant after its components, check in a listing (`-L file`).
- Labels that are directives (`image`, `text`...): avoid them.
- 68040/68060 instructions in `-m68030`: `dc.w` (e.g. `cpusha dc` = `$f478`, `bc` = `$f4f8`).
- `\\` in a string stays two bytes: `"DIR\\FILE"` works on Hatari's GEMDOS drive and names every
  file `DIR.*` on a real TOS. Write `"DIR",92,"FILE"` (Beast's installer, 2026-11-07).

**Hatari (Falcon)**
- Videl rendered in one block per frame: no rasters, `$ff820e` ignored, `VWRAP` = displayed width;
  fine scrolling (`$ff8264`): compensate VWRAP by one group (to be confirmed on a real Videl).
- No bus stealing by the video: optimistic measures (true colour and VGA above all).
- 68060: speed not representative. DSP: about twice as fast as the real one. Port A joypad: cannot
  be simulated without `--joy2`.
- Port A joypad, real Falcon: read `$ff9200` (buttons) right after the row is selected and the
  delay, before `$ff9202` (directions), or button A of row 0 is never seen (beast-falcon 2026-10-24).
  **A fix to a base file (`falcon.i`, `ikbd.i`, `lzb.i`) goes into `template/` and into the other
  ports the same day**: each port keeps its own copy.
- The TOS path of the keyboard (`Kbdvbase`/`joyvec`) received nothing under EmuTOS: read the IKBD.
- EmuTOS boots in >200 VBLs (68060: ~1000): captures at 400 VBLs at least.
- Short `keypress` through the FIFO is too short for programs that read the state of the keys:
  `scripts/keyhold.sh` (real time, held 0.25 s). `keytest.sh` under fast forward can reach its VBLs
  before the key is sent ("missing captures"): take distant VBLs.
- `keydown` through the FIFO: for the digits, the code sent gives the next scancode; `01` is Esc,
  `1` the character.
- A capture depends on the breakpoints: other VBLs asked, one frame can differ by a sprite line (the
  flip's timing). Before suspecting the code, run the same list of VBLs and compare with the
  neighbouring frames. At 32 MHz + fast RAM, screenshots can be thousands of VBLs old: check by
  breakpoints on the routines.
- `--trace os_base,gemdos`: each Mxalloc, Mshrink, Fread in the log (`scripts/mem_test.sh`).
- **The GEMDOS drive (`--harddrive`) goes through the host's file system**: wrong paths, failed
  `Frename`, several files of the same name are all hidden, reads are free, and every register is
  kept across `trap #1` (a real TOS may change d0-d2/a0-a2: a value used after a GEMDOS call lives
  in d3-d7/a3-a6). Anything that writes files is also tested on a real FAT16 image
  (`modules/byod/scripts/install_fat.sh`: EmuTOS on IDE, `--ide-master d.cdr --gemdos-drive skip`)
  (Beast, Wing Commander II).
- A breakpoint without `:trace` stops in the debugger: a run without a window waits for ever. Every
  breakpoint of a script: `:trace` (and `:file` for its commands).
- `--sound off` in the measuring scripts: polling the DMA sound counter costs milliseconds a frame
  under Hatari only: set it apart (`profile.sh` `SKIP=`), compare builds measured the same way
  (Lost In Fractal Time).
- `--addr24 off` whenever fast RAM is given (`--ttram`).
- Debugger: `b ($addr).l ! ($addr).l :trace :file x.ini` (who overwrites this memory?);
  `--debug-except bus,address,illegal,zerodiv,chk,trapv,privilege`; the PC of a bus error may be
  the prefetched address; without symbols (`-nosym`) go through test options; `$462` (the TOS's
  VBL) is ~250 behind Hatari's counter.
- Floppies: `--fastfdc off` (~6 KB/s, a real drive); change the floppy at a VBL: `setopt --disk-a
  image.st` in the file of a breakpoint `b VBL = n`.
- TOS 1.62 + `--auto` + a path longer than 13 characters: the TOS overflows a buffer, "double
  bus/address error": use a short name (Beast STE, 2026-10-17).
- `--auto` starts the program in medium resolution (STE): giving it back at the exit is normal;
  `--tos-res` changes nothing.
- Two builds do not give the same frames in free play: compare frozen captures (`-DFREEZE`), and a
  reference built cleanly (`git archive` / worktree), never the files of `emu/hd` (stale).
- Kill only your own Hatari, by PID: other sessions run theirs.

**Hardware / TOS**
- **The IKBD's joystick events only tell changes**: one lost in an ACIA overrun leaves the last
  direction in `joy1`. `ikbd.i` asks for the state (`ikbd_resync`, IKBD `$16`): after
  `install_ikbd`, on entering each menu, and after an overrun (`ikbd_check`, in `controls_read`; a
  game reading `joy1` itself calls it). Hatari never overruns: test by setting `joy1` before the
  call (Dangerous Racing, 2026-11-29).
- Video address: `$ff8201`, `$ff8203`, then `$ff820d` (otherwise the low byte falls back to 0);
  address and palette at the start of the `$70` routine, before the sound.
- MFP under TOS: software end of interrupt (`bclr` in ISRA/ISRB).
- **Never a fixed drive letter** (not even C:): `Dgetdrv`; `Dsetdrv` only as a fallback when
  `--auto` leaves the drive on A: or B: (Wing Commander 030, 2026-11-15).
- Mxalloc does not clear: make the screens black; screens in ST-RAM aligned on 256.
- Drawing overflowing before line 0 or on the edges: plan allocated margins.
- **The desktop's palette at the exit is `falcon.i`'s** (`desk_pal`, saved before any video change,
  written back last). The game never saves "the system palette" itself and never writes a palette
  after the exit. Check by the registers: `m $ff8240-$ff8260` and `m $ff9800-$ff9c00` before the
  launch and after the exit, identical, under EmuTOS and TOS 4.04 (Velocity 1.32, 2026-11-30).
- **The desktop's Videl state at the exit is `falcon.i`'s too** (`save_videl` / `restore_videl`):
  the registers alone do not tell the whole state (`$ff8260` vs `$ff8266`, the last written wins).
  Check the return from several desktop modes (16, 4 and 2 colours, ST low, medium, high in VGA),
  registers and a capture (2026-12-06).
- **Every change of video mode, screen or palette is checked for its blackouts and flashes** (the
  owner, 2026-12-02): the 12 rules and their checklist, `framework/palette-safety.md`. In short:
  black before anything slow or visible; the shown screen cleared before the palette comes back;
  no palette of the TOS (address by `VsetScreen(a, a, -1, -1)`, mode by `VsetMode` alone); new
  colours never meet the old picture; the palette written at the VBL by fast movem
  (`modules/palette-vbl`); true colour: colour 0 of `$ff9800` is the border, black the 256
  registers before going back to 8 bits. **Check by the registers at each VBL around the change**
  (`scripts/vbl_regs.sh`), never by screenshots, in the 4 configurations; then real hardware.
- **A key held when the program takes the ACIA vector**: the TOS never sees the release and repeats
  and clicks for ever; `falcon.i` clears conterm (`$484`) bits 0 and 1 and gives it back at the exit.
  A silent recording proves nothing (a DAC on the matrix only does not play the YM): count the TOS's
  YM writes (`--trace psg_write`) (Wing Commander, 2026-11-06).

**make**
- The Makefile is not a prerequisite of the programs: changing `OPTS` alone rebuilds nothing
  (`make -B target`, then check with `md5`).
- GNU make 3.81 of macOS may spin idle (100 % CPU) after files were deleted: kill it, run it again.

**zsh (the shell of the sessions)**
- No splitting of variables: `bash -c` or `${=L}`; a pattern without a match stops the command
  (`*.OVL`): `bash -c 'shopt -s nullglob; ...'`.

**Python -> Falcon**
- numpy: always `.astype(">u2")` on output (scalars and `np.concatenate` go back to little-endian).

## 13. Evolving the framework

When a piece of work produces something reusable (base code, script, tool, trap, figure):
- code into `template/`, generalised and **tested in a project created by `new-port.sh`** (`make`,
  `scripts/shot.sh DEMO.PRG 400`, `MONITOR=vga`, `MACHINE=tt`);
- a port's code still tied to it into `modules/`, with its document saying what it is tied to; it
  moves into `template/` when a second port uses it;
- knowledge into this file (the rule, its source in parentheses) and the story into `history.md`;
- a rendering technique tried (kept or abandoned, with its figures) into `techniques/`;
- presentation into `house/` (in step with `~/Projets/amiga-port-kit/house/`);
- a line in `CHANGELOG.md`; a project notes the kit version it was made from (`.kit-version`).

## 14. STE target (AGT, C++)

Reference projects: `~/Projets/beast-ste` (STE 4 MB, hard disk), `~/Projets/beast-ste-1m` (STE 1 MB,
floppies); their `CLAUDE.md` have the detail. Why the STE: Hatari emulates it cycle-exact (rasters,
hardware scrolling, Blitter, DMA sound): the tricks are checked by capture.
- **Engine**: AGT (Atari Game Tools, dml), kept as it is in a shared repository (`~/Projets/agtools`);
  the game in C++ (gcc 4.6.4 m68k-atari-mint) and RMAC. Display list by Timer B (palette and video
  address line by line), objects by the Blitter, 25 fps; the Mega STE at 16 MHz with the cache.
- **RMAC**: local labels `.l` `.w` `.s` `.b` taken as size suffixes; expressions evaluated left to
  right without precedence (`a+3*b` = `(a+3)*b`).
- **AGT**: `g_vbl` decreases; palette written after `shift.init()`; `-O2` rather than AGT's `-Ofast`
  (3 times the code); link only what is used (pflib, spritelib: -67 KB); data scripts: export `AGTROOT`.
- GNU make 3.81: `TOOLCHAIN_PREFIX` as an absolute path; 8.3 file names (beyond, Hatari runs
  another program).
- **Memory of a 1 MB STE**, program loaded: TOS 1.62 ~765 KB free, EmuTOS ~751, TOS 2.06 ~740.

## 15. Floppy version

`modules/floppies/` (Beast STE 1 MB, 3 floppies).
- 800 KB `.ST` images (80 tracks, 2 sides, 10 sectors, FAT12: every STE TOS); a non-executable boot
  sector with a serial number (bytes 8-10) per floppy.
- A compressed program that unpacks itself (free memory unchanged).
- Distribution: a loading screen is read from the floppy still in the drive; common files
  duplicated if needed.
- Floppy change without a key: file missing -> a message on the loading screen or a black screen,
  the boot sector read (`Floprd`) every 25 VBLs until the right number, then a **forced media
  change** for the GEMDOS (`disque.s`: `hdv_mediach` answers 2, `hdv_rw` E_CHNG, `hdv_bpb` puts the
  vectors back; a `Dfree`): the TOS's VBL does not run under the game's engine.
- A short program name (TOS 1.62 trap, section 12).

## 16. Several versions, sister repositories

- **One version per repository** when they really diverge: clone, then remove from each what serves
  the other: sort the test variants by their `#include` chains; `unifdef -DX` / `-UX` on the sources,
  then simplify the compound expressions by hand and look for orphan macros; check programs
  identical byte for byte (md5) against a clean build (Beast STE 4 MB / 1 MB).
- **Carrying from one repository to the other**: review the commits since the last common version,
  sort them, have the owner choose and write their choice down.
- The same version number while the versions move together; its own number once one moves on.
  Check that the title screen's font has the digits of the number.

## 17. Bring your own data: the player brings the game

The programs and the repository hold nothing of the original; the player brings their copy and a
converter makes the port's data files (Wing Commander, Beast 030, Beast STE; detail and Beast's
files: `modules/byod/`).
- **Order**: separate the program from the data (no `incbin`, rendering identical to the pixel);
  audit; decide the accepted sources (legitimate copies only); the Python tools stay the reference;
  the converter on the target is checked against them piece by piece, to the bit (`conv_test.sh`).
- **Audit** (`tools-py/audit_release.py`): every window of the original's data (`--orig`: the disk
  images and the files unpacked from them) searched in the programs, the kits and the git history;
  32 bytes for texts and pictures, 12 to catch small tables copied by hand, reading each hit.
- **Recognition**: a fingerprint of what the converter reads (size and CRC32 per file, or one hash);
  another copy is refused with a message that names the file, before anything is written.
- **Recipe + engine** rather than porting thousands of lines of data tools: the Python takes its
  decisions once and writes a bytecode of ours (operations, offsets, indexes; pixels and colours read
  in the player's copy); the same bytecode runs in Python (reference, PC converter) and on the 68030.
  Integer algorithms wherever both must give the same result (no PIL in that path) (Beast 030).
- **Installer**: checks first (memory, files, room on the drive), a working folder, each output
  checked, files moved in place at the end; every `Fopen`/`Fwrite`/`Frename` checked; tested on a FAT
  image (section 12). Started by the game when its data are missing. Timed on the real machine.
- **Speed on the target**: light compression settings (depth 16, no lazy choice), do not compute
  what the packed format drops, cache the expensive intermediate results; on FAT, few big calls
  (`modules/byod/byod.md`); aim at the smallest machine from the start (a 4 MB Falcon).
