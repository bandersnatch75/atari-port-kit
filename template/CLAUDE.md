# {{TITLE}} -> Atari Falcon030 / TT030

Personal port (not distributed) of {{TITLE}} ({{ORIGINAL_MACHINE}}, {{PUBLISHER}} {{YEAR}}) to the
Atari Falcon030 (then TT030, CT60), tested under Hatari on macOS. Project built with the atari-port-kit ({{KIT}}):
the method is in `{{KIT}}/FRAMEWORK.md`. Code, comments, docs and commit messages in English;
explain the choices to the owner in French.

## Commands
- `make`: assembles `src/*.s` -> `build/{{GAME}}.PRG` (the game) and `build/tests/*.PRG` (test
  variants, tools), data generated in `build/data/` (the release's data files go into a `DATA`
  subfolder, read as `DATA\NAME.EXT`: FRAMEWORK.md section 10); everything is copied to `emu/hd/` (= drive
  C: of the Falcon, flat).
- `scripts/run.sh [PROG.PRG]`: Hatari in a window (interactive use); `JOYPAD=1`: joypad A
  emulated on the keyboard.
- `scripts/shot.sh [PROG.PRG] [VBL] [out.png]`: capture without a window after N VBLs (50/s), in
  `shots/`. **Always use it to check a visual change**, then read the PNG. The EmuTOS boot takes
  >200 VBLs: capture at 400 at least.
- `scripts/series.sh PROG.PRG VBL COUNT [STEP]`: series of captures (animation frame by frame,
  with an AUTOTEST variant).
- `scripts/machine-test.sh PROG.PRG [st|ste|megaste|tt|falcon] [TOS image]`: a machine that is not a target
  gets a TOS message (`src/machcheck.i`, settings `MACH_TARGETS`, `MACH_MSG`) and the desktop again: captures
  `shots/mach_<machine>_a.png` (message) and `_b.png` (desktop), crash or not. `tools-py/check68000.py PROG.PRG`:
  68000 code from `start` to the refusal (vasm turns a far `bsr` into a 68020 `bsr.l`).
- `scripts/keytest.sh PROG.PRG CODE`: holds a key down (decimal ST code, 77 = right) and captures
  2 frames. Always make a control run with a key without effect (30 = A).
- `scripts/freeze.sh [folder]`: reference captures (`-DFREEZE=n`); `tools-py/compare_png.py ref
  other`: same rendering to the pixel?
- `tools-py/audit_release.py [--head] [--window 12] [--orig FOLDER] [FILE or FOLDER...]`: before publishing, every window
  of the original's data (`orig/` and `--orig` folders) searched in the git history and the files given (exit code 1 if found).
- `scripts/bench.sh PROG.PRG`: measure written to the TOS console (Hatari `--conout 2`).
  **Profile before optimising.**
- `scripts/fps.sh PROG.PRG [VBL]`: frame rate (screen flips over 250 VBLs, timed by the 200 Hz
  clock). `scripts/variant.sh NAME -DOPTION...`: a variant with its symbols (emu/hd/NAME.PRG);
  `scripts/profile.sh NAME.PRG [FROM_VBL] [TO_VBL]`: Hatari's profiler, ms per frame at 16 MHz per
  routine (`FRAME=`: the routine called once a frame, default `show_screen`; `SKIP=`: Hatari's own
  costs, FRAMEWORK.md section 12).
- `scripts/sound.sh PROG.PRG [VBL] [out.wav]`: records the sound (Hatari AVI -> WAV).
- `scripts/memtrace.sh PROG.PRG VBL...`: memory `$3e0-$3ff` of a `-DDEBUG_MEM` version.
- `scripts/kit-test.sh`: kit for a real machine in `kit-test/` (the release's layout: data in
  `DATA\` without the player's files, `NO_KIT`; its `VARIANTS`, e.g. a frame rate one); **tests on
  real hardware: `docs/hardware-tests.md`, to extend with each feature that depends on the
  hardware**.
- `scripts/amiga.sh`: the original in FS-UAE (if Amiga); F12 > Save state for the analysis.
- `scripts/setup-tools.sh`: reinstalls the tools (vasm, vlink, a56, EmuTOS, Python venv).
- Variants: {{VARIANTS}} (list kept up to date: name, options, what it is for).

## Tools
- Assembler: vasm (Motorola syntax, `tools/bin/vasmm68k_mot`), direct TOS output (`-Ftos`).
- DSP56001: a56 (`tools/bin/a56`), through `tools-py/dsp.py`. a56: no local labels, `movec`
  for the `m` registers, an address register is usable one instruction after it is loaded
  (pipeline).
- Emulator: `/Applications/Hatari.app` (v2.6.1). Options in `scripts/hatari-common.sh`:
  Falcon 16 MHz, 14 MB, RGB PAL 50 Hz, EmuTOS 1.4 FR. `MONITOR=vga`, `MACHINE=tt`,
  `CPULEVEL=6 CPUCLOCK=32` (68060), `MEMSIZE=4`, `HATARI_EXTRA="--addr24 off --ttram 64"`.
- Python: `tools/venv/bin/python` (capstone, pillow, numpy). Tools in `tools-py/`.
- Original: {{ORIGINAL_TOOLS}} (emulator, archive, where the original game is).
- Analysis of the original: `docs/analysis.md` (to keep up to date).

## Layout
- `src/`: 68030 assembler sources (`falcon.i`, `ikbd.i`, `lzb.i`: base of the kit)
- `scripts/`: build, run, captures, measures
- `tools-py/`, `tools-c/`: analysis, conversion and compression tools
- `docs/`: analysis of the original, decisions, measures, tests on real hardware
- `orig/`, `assets/extracted/`, `assets/etat/`, `emu/amiga/`: data of the original game, saved
  states, ROM - **gitignored, never commit**

## Architecture decisions (to follow)
1. **Game logic at a fixed 50 Hz**, independent of the display: one "tick" per 50 Hz VBL
   (`clock50`). All speeds, timers and animations in 50 Hz ticks (the values of the original are
   kept as they are). Never write logic "per displayed frame".
2. **Rendering separate from the logic**, organised by layer: the logic produces a state, the
   rendering draws it. Going from 25 to 50 fps must remain work on the rendering only.
3. **Engine**: {{ENGINE}} (decision taken after a measured prototype: see `docs/prototype.md`).
4. **Roadmap**: first a version faithful to the original (14 MB, few compromises), "Quality"
   reference rendering identical to the pixel; then 4 MB variant, 50 fps, TT, CT60. Do not close
   these doors (data that can be precomputed at loading time, rendering by layer).
{{DECISIONS}}

## VGA monitor, TT030, CT60
Common base (`falcon.i`, see the kit): the game is written for RGB/TV PAL 50 Hz, converted at
startup for VGA (`screen_mode`, `vga_margin`, `clock50` on `$4ba`/4, `vsync` skips one VBL in
6). Desktop in NTSC (real Falcon, original TOS 4.04): `VsetScreen(.., 3, mode)` keeps the PAL bit
of the desktop (60 Hz: logic and music 20 % too fast); `set_pal_mode` (falcon.i: VsetMode after
each VsetScreen that changes the mode) brings 50 Hz back. Safety net: `measure_vbl` (at startup)
counts 25 VBLs on Timer C and sets `vbl_60` as in VGA (`vbl_measured`; `-DVBL_60`,
`-DNO_VBL_MEASURE`, `-DTEST_VBL_MEASURE`: result at `$3e0`, `scripts/memtrace.sh`: 100 in RGB,
~84 in VGA). TT: same executable (cookie `_MCH`, `machine_tt`), drawn in 320x200 and copied in
TT low (`tt_show`), palette through `palette_addr` (never `$ff9800` directly).
**Palette writes on the Falcon**: never write `palette_addr` directly with a `move.l/dbra` loop
and never call VsetRGB (XBIOS 93): at 16 MHz the TOS's own copy takes ~480 us, long enough for
the beam to reach the visible area. Use a staging buffer (`pal_buf`) and a $70 hook (`pal_vbl70`)
with fast `movem` (~212 us); the game calls `pal_set` / `pal_black` and the hook applies it at
the start of the next VBL, before the TOS handler. See `{{KIT}}/modules/palette-vbl/palette-vbl.md` for
the reference code, the API and the traps. The TT is not affected (`tt_vbl`).
**Each change of video mode, screen or palette**: apply the 12 palette safety rules
(`{{KIT}}/framework/palette-safety.md`): palette black before anything slow or visible, screen cleared
before palette arrives, VsetScreen without the mode (VsetMode separately), hold black 3-4 VBLs after VsetMode,
palette + screen switch atomically in the same VBL, long-word writes only, true-colour border set, VGA margins
cleared, desktop palette from falcon.i. Verify by registers at each VBL around the change in Hatari's debugger
(`$ff8200` address, `$ff8266` SPSHIFT, `$ff9800` palette), not by screenshots; in the four configurations;
then on real hardware. FRAMEWORK.md section 12 (owner's rule, 2026-12-02).
**Desktop palette at the exit**: saved by `falcon.i` before any video change, given back last
(`desk_pal_restore`); the game neither saves nor restores it (a palette read in `main` is the
game's mode's: in true colour, colour 0 is the border). Check by the palette registers before
the launch and after the exit (FRAMEWORK.md section 12). CT60:
`flush_caches`, `cpusha dc` before each screen change, no instruction missing from the 68060
(64-bit `mulu.l`, `movep`...). Never give the Videl the address of a buffer in fast RAM
(`fast_to_st`).

## Limits of Hatari (Falcon) to know
Videl rendered in one block per frame: no raster effect (palette or address changed during the
frame has no effect), `$ff820e` ignored, `VWRAP` taken as the displayed width, no bus stealing
by the video (optimistic measures), speed of a 68060 not representative, joypad not simulated
(port A). The engine renders each frame in software; the rest is checked on real hardware
(`RASTEST.PRG`, `BANCMEM.PRG`, `docs/hardware-tests.md`).

## Falcon conventions
- Visible window: {{WINDOW}} (`WIN_X0`, `WIN_W`, `WIN_H` of `falcon.i`); all drawing is clipped
  to the window.
- 8-bit 320x200 video: interleaved planes (8 words per group of 16 px, 320 bytes per line),
  VsetMode mode `$23` (BPS8|PAL), palette saved/restored. Screens in ST-RAM (Mxalloc mode 0),
  aligned on 256; data in any memory (mode 3).
- Each program does `include "falcon.i"` and defines `main` (a6 = screen, supervisor).
- Keyboard and joystick: `src/ikbd.i` (ACIA interrupt): `joy1`, `keys`, `joy_all`. The TOS path
  (`Kbdvbase`/`joyvec`) received nothing in Hatari + EmuTOS. `ikbd_resync` after `install_ikbd` and
  on entering each menu (a lost joystick event leaves a direction held).
- Constants shared by Python and the assembler: generated in `build/data/*.i`, never copied.
- numpy data for the Falcon: always `.astype(">u2")` (a scalar or an `np.concatenate` goes back
  to little-endian).
- Data by table (compressed `.DAT`, `lzb.i`), read during the loading screens like the
  original; the code reaches it through pointers.
- vasm: **do not use `elseif`** (always taken as true); an expression of several symbols defined
  further down may be computed wrongly (check in a `-L` listing); avoid labels that are
  directives (`image`, `text`...); check that a variant differs (`md5` of the .PRG).
- Video address: write `$ff8201`, `$ff8203`, then `$ff820d` (otherwise the low byte is reset
  to 0).
- MFP under TOS: software end of interrupt (`bclr #n,$fffffa0f/11`).
- Code comments in English, plain ASCII (tool compatibility).
