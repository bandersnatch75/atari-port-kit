---
name: atari-port
description: Method and skeleton to port a game (Amiga, ST, arcade...) to the Atari Falcon030, the TT030 or an accelerated Falcon (CT60), in 68030 assembler checked under Hatari, and pointers for an STE version (AGT, C++) or a floppy version. Use it to start a new Atari porting project, or to work in a project created by the atari-port-kit (a .kit-version file at the root, or a CLAUDE.md that mentions the atari-port-kit): organisation, game loop, checks by captures, measures, tests on real hardware, release, and the YouTube videos of a game (films of the Falcon and PC / Mac versions, title cards, thumbnails, texts).
---

# Porting to the Falcon / TT / CT60 (atari-port-kit)

The kit is in `~/Projets/atari-port-kit` (git repository). **Read `FRAMEWORK.md`** before
proposing an organisation, an engine or an optimisation: it holds the principles, the
phases, the measured figures and the traps already met, each with its source (the stories
behind them: `history.md`). The kit has four places: `template/` (the tested skeleton),
`modules/` (a port's code still tied to it), `house/` (how our games are presented: logo,
screens, files, release, videos: `house/README.md`), `FRAMEWORK.md` (+ `framework/`).

## New port
1. Ask (if missing from the request): title, original machine, folder, program name
   (8 letters), and where the original is.
2. Create the project:
   `TOOLS=~/Projets/beast-falcon ~/Projets/atari-port-kit/new-port.sh <folder> "<Title>" <GAME>`
   (without `TOOLS` if that folder does not exist: the tools are downloaded and built).
3. Check the skeleton: `make && scripts/shot.sh DEMO.PRG 400`, read the PNG (gradient + square).
4. Fill in with the owner the `{{...}}` of `CLAUDE.md` and `readme.txt` (credits: publisher,
   developer, authors, music, cover art).
5. Before choosing an engine, read `techniques/README.md` (true colour or planes or c2p per
   machine, DSP geometry, span buffer, textures, rasters: figures already measured).
6. Follow the phases of `FRAMEWORK.md`: analysis of the original -> measured prototype of the worst screen
   and choice of the engine (written in `docs/decisions.md`) -> implementation level by level.

## In an existing project of the kit
- Respect the architecture decisions of the project's `CLAUDE.md` (logic at 50 Hz through
  `clock50`, separate rendering, faithful version first, reference rendering identical to the pixel).
- Game controls through `controls_read` (ikbd.i: read at each VBL, short presses are not lost).
- **Palette safety**: every time you write code that touches palette registers ($ff9800, $ff8240,
  palette_addr, pal_buf), changes video mode (VsetScreen, VsetMode), switches the screen address,
  draws into the visible screen, or transitions between game states: read and apply the 12 rules
  in `framework/palette-safety.md`. Run through its checklist before saying the code
  is done. Verify by registers in Hatari's debugger, not by screenshots.
- Check every visual change by capture (`scripts/shot.sh`, `series.sh`, `freeze.sh` +
  `tools-py/compare_png.py`), with targeted captures; profile before optimising
  (`scripts/variant.sh` + `scripts/profile.sh`, `scripts/fps.sh`).
- Every feature that depends on the hardware: add its tests to `docs/hardware-tests.md`, and to
  `scripts/kit-test.sh` the variants they need (e.g. the frame rate on the screen).
- Offer the owner to test before each commit; a deduction not observed is
  "to be confirmed".
- Keep `CLAUDE.md` (`-D` variants, commands) and `docs/` up to date as the work goes.
- Code, comments, docs and commits in English; explanations to the owner in French.

## STE and floppy versions
STE target (AGT, C++), 1 MB version, several floppies, sister repositories: `FRAMEWORK.md` sections 14 to 16,
`modules/floppies/`; reference projects `~/Projets/beast-ste` (4 MB) and `~/Projets/beast-ste-1m` (1 MB).

## The player brings the game (no data of the original distributed)
`FRAMEWORK.md` section 17 and `modules/byod/byod.md`: program separated from the data, audit (`tools-py/audit_release.py`),
accepted copies recognised by a fingerprint, the Python tools as the reference of a converter on the target (recipe +
engine, checked to the bit), installer tested on a real FAT16 image (Hatari's GEMDOS drive hides file errors), and
optionally the same chain in Python for a PC / Mac. Reference projects: `~/Projets/beast-falcon` (Amiga disks),
`~/Projets/wingcommander-falcon` (GOG copy).

## YouTube videos of a game
**Read `house/youtube-video/youtube-video.md` first**: the owner's preferences (three films: Mac / PC 1440p60, Falcon
32 MHz + fast RAM, Falcon 16 MHz; races and a few menus; the game's AI drives; title card and thumbnails with the
title-screen logo; texts with chapters), the tools (Hatari scripted, the PC game recording itself) and the traps (check
that the player's car moves before recording everything). Reference projects: `~/Projets/dangerous-video`,
`~/Projets/velocity-video`.

## Presentation and release
Logo (original games only), order of the screens, `DATA\` layout, README.TXT, versions,
GitHub: `house/README.md` (shared with the Amiga kit). Technical checks before a release
(4 configurations, refused machines, fresh worktree, audit): `FRAMEWORK.md` section 10.

## Evolving the kit
When a piece of work produces something reusable (base code, script, tool, trap,
measured figure): propose it for the kit. Code: generalise it in `template/`, test it in a
project created by `new-port.sh` (Falcon RGB, `MONITOR=vga`, `MACHINE=tt`), note it in
`CHANGELOG.md`. Knowledge: the rule in `FRAMEWORK.md` with its source in parentheses, the
story in `history.md`. Presentation: `house/`. The `modules/` (code of a port tied to its
context, each document saying to what) move into `template/` when a second port uses them.
