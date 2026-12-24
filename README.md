# atari-port-kit

Personal framework to port games to the Atari Falcon030, the TT030 and accelerated Falcons
(CT60), in 68030 assembler, checked under Hatari. From the port of Shadow of the
Beast (`~/Projets/beast-falcon`, version 0.3); since 0.2, also the lessons of its
STE versions (AGT, C++: `~/Projets/beast-ste`, 4 MB; `~/Projets/beast-ste-1m`, 1 MB on 3
floppies).

| | content |
|---|---|
| `FRAMEWORK.md` | **the method**: rules only (principles, phases, measured figures, traps), each with its source |
| `framework/` | long rule sets of the method: `palette-safety.md` (12 rules), `machine-check.md` |
| `techniques/` | rendering techniques on the Falcon / CT60 / TT: what was tried, kept, abandoned, with figures and sources |
| `history.md` | the stories and figures behind the rules, by section of `FRAMEWORK.md` |
| `new-port.sh` | creates a project from the template |
| `template/` | the skeleton of a project: tested 68030 base, Hatari scripts, tools, template docs |
| `modules/` | code proven in a port but still tied to it: to adapt (see their README) |
| `house/` | how our games are presented: Bandersnatch Games branding, screen order, files, release, YouTube videos |
| `skill/atari-port/` | Claude Code skill (installed in `~/.claude/skills/atari-port`) |
| `migrate/` | renaming a project created before 0.3 (French names) to the English skeleton |
| `CHANGELOG.md` | history of the kit |

## Getting started

```bash
TOOLS=~/Projets/beast-falcon ~/Projets/atari-port-kit/new-port.sh ~/Projets/xxx-falcon "Title" XXX
cd ~/Projets/xxx-falcon && make && scripts/shot.sh DEMO.PRG 400
```
(`TOOLS`: reuses the tools built by another port; without it, `setup-tools.sh` downloads
and builds them: vasm, vlink, a56, EmuTOS, Python venv.)

## The skeleton (template/)

- `src/falcon.i`: startup, video mode (RGB/VGA converted), screens (VGA margins, TT, fast
  RAM), `show_screen`, `vsync`, `clock50` (logic at 50 Hz everywhere), TT low, 68040/68060
  caches, cookies. Copied window configurable (`WIN_X0`, `WIN_W`, `WIN_H`).
- `src/ikbd.i`: keyboard, joystick (direct IKBD), relative mouse (`enable_mouse`), Jaguar/STE joypad of port A;
  `controls_read` (controls of the tick, also read at each VBL: a short press is not lost); ACIA overruns
  resynchronised; `midi_tx` (a routine for the MIDI transmitter's interrupt).
- `src/lzb.i`: loading + in-place decompression of the .DAT files (`tools-c/lzb.c`).
- `src/demo.s`: model of the game loop (50 Hz ticks, separate rendering, AUTOTEST, FREEZE).
- `src/utils/`: `BANCMEM.PRG` (memory throughput), `RASTEST.PRG` (Videl rasters).
- `scripts/`: `run`, `shot`, `series`, `keytest`, `keyhold` (real key presses), `mem_test` (a memory size, GEMDOS traced), `freeze`, `bench`, `memtrace`, `sound`,
  `kit-test`, `amiga`, `setup-tools`, `hatari-common` (Falcon, `MONITOR=vga`, `MACHINE=tt`,
  `CPULEVEL=6`, `MEMSIZE=4`).
- `tools-py/`: `compare_png`, `avi_sound`, `dsp` (a56 -> Dsp_ExecProg), `c2p_gen`, `planar`,
  `bitview`, `disasm`, `make_demo` (model of a data converter), `audit_release` (nothing of the original in what
  is published: FRAMEWORK.md section 17).
- `docs/`: `hardware-tests.md` (generic tests of the base), `analysis.md`, `decisions.md`.
- `CLAUDE.md`, `readme.txt`: templates (`{{...}}` to fill in).

Since 0.3 the skeleton is in English (names, comments, scripts, template docs): a project can
be published as it is; since 0.4 the whole kit is (method, modules, skill). Project created
before 0.3: `migrate/README.md` (tooled renaming, checked by md5).

Checked on 2026-10-11 (Hatari 2.6.1, EmuTOS 1.4): Falcon RGB and VGA, TT, 288 and 320 px windows,
`freeze.sh` captures identical from one run to the next; `BANCMEM` and `RASTEST` assembled.
