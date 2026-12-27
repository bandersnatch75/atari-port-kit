# History of the kit

## 0.3 (upcoming)
- skeleton in English (for projects that can be published): names (`falcon.i`, `ikbd.i`, `lzb.i`, `-D`
  options, script variables), comments, scripts, Python and C tools, template docs (`docs/analysis.md`,
  `docs/hardware-tests.md`), template `CLAUDE.md` (rule: code, comments, docs and commits in English,
  explanations to the owner in French), `new-port.sh` (`{{TITLE}}`, `{{GAME}}`..., `TOOLS=`);
  `src/outils/` -> `src/utils/`, `fige.sh` -> `freeze.sh`, `serie.sh` -> `series.sh`, `son.sh` -> `sound.sh`;
  messages of the programs in English; `bancmem.s`: label `text` (a directive) renamed;
- checked: the 36 programs and option variants (DEMO, BANCMEM, RASTEST x 12 options) identical to the
  bit after renaming and translating the comments; then only the messages changed; under Hatari:
  DEMO (capture), frozen captures identical to the pixel (former `fige.sh` / `freeze.sh`), keytest
  (right / control), BANCMEM (results), RASTEST;
- `migrate/`: table of the names (`0.3-english.txt`) and a tool to rename a project (`rename.py`, dry
  run by default, collisions, old names left in comments); procedure: `migrate/README.md`;
- `FRAMEWORK.md`, modules and skill: stayed in French, names updated.

## Upcoming
- alignment (from Wing Commander III, 2026-12-27): `template/src/demo.s` ends its text and data sections on 16
  bytes (`cnop 0,16`), so the bss tables keep their alignment whatever the size of the code and data; rule and
  check in `FRAMEWORK.md` section 7 (a 2-byte change of the payload had cost a third of the frames).
- `scripts/profile.sh` (from Wing Commander III, 2026-12-26): the ROM's cycles (EmuTOS waiting for the VBL
  with `stop`, the interrupts: addresses from $e00000) were added to the program's last symbol (8.8 ms "in
  render" there); they are now their own line, `(TOS: VBL wait, interrupts)`.
- `techniques/` (the owner, 2026-12-24: techniques catalogued per machine, in each kit): one file per
  rendering technique, variants with figures, kept / abandoned and why, reference code, traps, sources.
  Machine-independent (linked from the Amiga kit): `3d-pipeline.md`, `visibility-order.md`,
  `meshes-converters.md`, `reference-renderers.md`. The Falcon's own: `pixel-output.md`, `dsp-geometry.md`,
  `gouraud.md`, `textures.md`, `detail-fog.md`, `sky-horizon.md`, `rasters.md`, `films.md`, `layers-2d.md`,
  `scaled-bitmaps.md`, `vector-webs.md`, `figures.md`. From the docs of Velocity, Dangerous Racing,
  UNDERCOVER, Way of the Falcon, Viewpoint, Wing Commander I and II, Beast, Tempest.
- kit sorted into four places, as `~/Projets/amiga-port-kit` was built: `template/` (unchanged code),
  `modules/` (each module's document now says what it is tied to; `README.md` a table with its source;
  new `packages.md`, `amiga-analysis.md`), `house/` (new: `README.md` in step with the Amiga kit's,
  `branding/` <- `branding/`, `youtube-video/` <- `modules/youtube-video/`), `FRAMEWORK.md` (rules only,
  sources in parentheses, the same section numbers 0-17; 536 -> 430 lines). New `framework/`
  (`palette-safety.md`, `machine-check.md`, moved from `modules/`: rules, not a port's code) and
  `history.md` (the stories and figures taken out of the rules, by section). Added to `FRAMEWORK.md` from
  the owner's standing rules: `--addr24 off` with fast RAM, kill only one's own Hatari, Videl address
  and palette at the start of `$70`, screenshots at 32 MHz + fast RAM can be stale, rasters possible in
  RGB on a real Falcon, real machine only for releases. Template: `CLAUDE.md` points to the palette
  documents through `{{KIT}}`. Skill, `CLAUDE.md`, `README.md` updated. Checked: a project created by
  `new-port.sh` builds the same programs to the bit as before, DEMO captures identical (RGB, VGA, TT).
- `modules/byod`, `FRAMEWORK.md` : GEMDOS may change d0-d2/a0-a2 (EmuTOS does, Hatari's GEMDOS drive never : only the FAT
  image shows it) ; installers on FAT : the directory read once, files kept open, a container's table then one block, work
  gathered by source file, writes buffered, phases timed on the FAT image (Wing Commander II : 376 s -> 113 s) ;
- skeleton: `screen_settle` after the mode change (Falcon): the screen cleared again, the cache pushed, its
  address given again by `Setscreen(-1, screen, -1, -1)` and written into the Videl at the start of a VBL. The
  cache push alone (below) did not fix the garbage of a real CT60 (TOS 4.04 of 2019): a 240-line screen still
  showed old memory on its lines 200-239 until the first picture; `screen_settle` did (Viewpoint 0.9.7,
  4362fed, confirmed on the CT60). Measured there: that TOS ignores the addresses of `VsetScreen(log, phys,
  3, mode)` and shows its own screen (top of ST-RAM), cleared on 200 lines only. Not reproduced under Hatari.
- skeleton: `alloc_margin` and `clear_margins` push the data cache (`flush_caches`) after clearing the screen
  and its VGA margins. On a 68040/68060 with ST-RAM in copyback, the last ~8 KB of zeros stayed in the data cache
  and the Videl showed the old memory at the bottom of the screen until the game drew over it (real CT60,
  Viewpoint 0.9.5, 2026-12-19; fixed there in d6348fb). Hatari does not emulate the 68060 data cache: checked
  only that a created project still starts (68060, fast RAM). Palette safety rules 5 and 11 and FRAMEWORK.md
  (CT60) say so.
- skeleton: target machine check at startup (`src/machcheck.i`, included by `falcon.i` just after Mshrink and
  `Super(0)`): on another machine (ST, STE, Mega STE, a TT if not a target, clones), back to user mode, a TOS text
  ("<game> needs an Atari Falcon030.", "Machine found: an Atari STE.", "Press a key to return to the desktop."),
  a key, Pterm0. Settings `MACH_TARGETS` (1 ST, 2 STE, 4 TT, 8 Falcon; default 12), `MACH_CPU`, `MACH_MSG`
  (the program's text), `MACH_USER` (a launcher in user mode), `MACH_FORCE` (tests). Testers in an ST emulator
  (Dangerous Racing, Velocity, 2026-12-06): address error, vasm's `bsr.l` (`$61ff`) read by the 68000 as a branch
  to an odd address. `falcon.i` hides the mouse after the check (TOS 1.62: Line-A or TOS text in supervisor mode
  after Mshrink = double bus error in the desktop); the Makefile depends on `src/machcheck.i`.
  `scripts/machine-test.sh` (Hatari driven by its command FIFO, any machine and TOS, captures message / desktop,
  crash detection), `tools-py/check68000.py` (68000 code from `start` to the refusal), `docs/hardware-tests.md` A0,
  `modules/machine-check/machine-check.md`. Checked under Hatari: EmuTOS 1.4 and TOS 1.04 (no cookie jar), 1.62,
  2.06, 3.06, 4.04, in a created project (DEMO, BANCMEM, RASTEST) and in every port.
- skeleton: `falcon.i` saves and restores the desktop's whole Videl state (`save_videl`, `restore_videl`), on the
  model of the Videl save / restore of mikrosk's ScummVM Atari backend (`backends/graphics/atari/atari-graphics-asm.S`,
  2023): the screen address, `$ff820a`, `$ff820e`, `$ff8210`, `$ff8265`, `$ff8282-$ff8290`, `$ff82a2-$ff82ac`,
  `$ff82c0`, `$ff82c2`, `$ff8260` / `$ff8266`; written back after the TOS's VsetMode / VsetScreen, just after a VBL;
  a mode of the ST shifter (HHT <= `$b0`: ST low, ST medium, the Falcon's 4-colour modes) gets `$ff8266`, then
  `$ff8260`, then `$ff82c2`, `$ff8210`, `$ff820e` again; a Falcon mode gets `$ff8266` cleared at a VBL and written at
  the next one. The former `save_videl` (17 words at shifted offsets: the read-only VFC counter `$ff82a0` written
  back, HSS and `$ff82c2` never, `$ff8266` written last) left every 4-colour desktop scrambled (testers of Velocity,
  LIFT and Dangerous Racing, 2026-12-06: "the resolution is not restored"; seen under Hatari too). Checked under Hatari
  by comparing the registers and the desktop before / after (EmuTOS and TOS 4.04, RGB and VGA, 11 desktop modes).
  Every port's `falcon.i` has to take the new pair (the old one is in all of them).
- `modules/palette-safety/`: the 12 palette safety rules distilled from bugs fixed across all projects (Velocity,
  Dangerous Racing, Beast STE/Falcon/Enhanced, Viewpoint, LIFT, Wing Commander, Tempest), with a checklist, a
  verification procedure and the full bug catalog with commit references. Referenced from FRAMEWORK.md section 12,
  the template's CLAUDE.md, and the atari-port skill.
- rule (owner, 2026-12-02): every change of video mode, screen or palette is checked for its blackouts and flashes,
  by the Videl's registers at each VBL around it (Hatari's debugger), not by screenshots; the list of the defects met
  (palette not black while a file is read, TOS palette of VsetScreen, palette one VBL late, slow writes, true colour
  border and registers): FRAMEWORK.md section 12 and the template's CLAUDE.md. From Beast Enhanced's true colour videos.
- skeleton: `falcon.i` saves the desktop's palettes (256 Videl colours `$ff9800`, 16 ST colours `$ff8240`) before any video
  change (`desk_pal`) and writes them back as the last video step of the Falcon exit (`desk_pal_restore`), from Velocity
  (2026-11-30). A palette saved by the game in its own mode is not the desktop's (true colour: colour 0 is the border):
  Velocity 1.32 gave back its border's black as the desktop's colour 0 (white windows black). Checked under Hatari (EmuTOS
  and TOS 4.04, RGB; TT): the desktop's registers after DEMOT's exit identical to those before the launch. The demo no
  longer saves nor gives back "the system palette" itself; the rule and its check (the registers before / after, both
  TOS) in FRAMEWORK.md section 12 and the template's CLAUDE.md.
- skeleton: `ikbd.i` asks the IKBD for the joysticks' state (`ikbd_resync`: command `$16`, its answer `$fd joy0 joy1` parsed;
  joystick 0's `$fe` events kept in `joy0`), from Dangerous Racing (dangerous-falcon 19ac465, 2026-11-29). The joystick events
  only tell changes: an ACIA overrun drops the packet in progress, and a lost "back to centre" left a direction in `joy1` until
  the next event (testers on a real Falcon, TOS 4.04: the title's mode went back by itself, the arrows did nothing, until a
  joystick fire). The overrun now sets `ikbd_lost`; `ikbd_check` (in `controls_read`) asks again; `ikbd_resync` after
  `install_ikbd` (demo) and on entering each menu (the game). `ikbd_resync` keeps d0-d2/a0-a2 (TOS 4.04's XBIOS). Checked in a
  created project under Hatari (which answers `$16`): `make`; the demo's captures unchanged (RGB, VGA, TT), the right arrow
  still moves it (`keyhold.sh`); throwaway builds with `joy1` set to right before the call: with `ikbd_resync` the capture identical to the demo's, without it the square at the right edge, with
  `ikbd_lost` set instead the square 2 px right (one tick before the answer). Ported the same day into the games that carry a copy.
  Not checked: the real machine (template F4).
- test tools, from Lost In Fractal Time (2026-11-28): `scripts/kit-test.sh` builds the kit in the release's layout (programs,
  README.TXT, TESTS.TXT, VERSION.TXT on top, data in `DATA\` without the player's files, `NO_KIT`; still flat for a project
  that is, like the demo), its `VARIANTS` assembled with the Makefile's `VFLAGS` (read through a second makefile on stdin:
  Apple's make 3.81 has no `--eval`); new `scripts/fps.sh` (frame rate), `scripts/variant.sh` (a variant with its symbols),
  `scripts/profile.sh` (Hatari's profiler: ms per frame per routine, `FRAME=`, `SKIP=`); `FRAMEWORK.md` sections 7 (profiling
  with Hatari, two cheap gains), 9 (the frame rate on the real machine: a variant writing frames x 100 in the score), 12
  (`:trace` on every breakpoint; `--sound off` and DMA sound polling); template `docs/hardware-tests.md` (kit table, D1).
  Checked in a created project: `make`; `kit-test.sh` flat, then with `emu/hd/DATA/` (HISCORE.DAT and a .SAV left out) and a
  variant identical to the bit to `make`'s DEMOT.PRG; `variant.sh` (symbols kept); `profile.sh` on the demo (299 frames in 300
  VBLs, `draw` 16 ms); `fps.sh` (50.3 fps).
- module `youtube-video/` (Velocity, Dangerous Racing, 2026-11): the owner's preferences for the YouTube films of a game
  (three films, races and a few menus, the AI driving, title / end cards and thumbnails with the title-screen logo,
  texts with chapters), Dangerous Racing's tools, traps; pointers in `FRAMEWORK.md` section 10 and in the skill.
- `FRAMEWORK.md` section 10: every ST / Falcon / TT game is released (and run under Hatari) with its programs
  and README.TXT at the top and **all its data in a `DATA` subfolder** (`DATA\NAME.EXT`, generators writing into
  `emu/hd/DATA/`); the owner's rule (2026-11-22), from Dangerous Racing and Lost In Fractal Time. Not yet applied
  to the template's demo (`DEMO.DAT` still flat in `emu/hd/`): to do with the next skeleton change, and checked.
- bring your own data (Beast 030 v0.7, Wing Commander, Beast STE, 2026-11): `FRAMEWORK.md` section 17 and traps of
  section 12 (vasm keeps `\\` as two bytes in a path; Hatari's GEMDOS drive hides file errors and makes reads free);
  module `byod/` (Beast's converter on a PC / Mac, 68030 installer, tests on a real FAT16 image, `byod.md`); skeleton:
  `tools-py/audit_release.py` (from Wing Commander's, generalised: `--orig`, `--window`, `--no-git`, files or folders).
  Checked in a created project: a copy of 40 bytes found in a file and in the git history, clean with `--head` once removed,
  31 bytes missed at 32 and found at 12; on Beast 030 at 12 bytes: only the texts of a WHDLoad install (`--orig` must name the
  game's data) and known coincidences (a counting sequence, two instruction idioms). Section 16: one version number per
  repository once they diverge.
- skeleton: `falcon.i` clears conterm (`$484`, the TOS's key click and repeat) from the start and gives it back at every exit
  (normal, `pre_video` refusing, screen not allocated: `quit_super`): a key held across `install_ikbd` repeated and clicked for
  ever (from wingcommander-falcon 18f6d34; the two allocation failures are new here). Checked in a created project under
  Hatari, EmuTOS (Falcon RGB, VGA, TT): key held from 4 to 10 s across the takeover, the old demo has noise and about 250 TOS
  YM writes per second to the end of the recording, the new one none from the start of the program; control without a key:
  none; conterm 04 in the program, 07 after Esc and after both early exits (04 without the restore, as a negative control);
  captures identical to the pixel. Left: after the exit, clicks on the desktop until the next key press. No real machine: test A7 of
  `docs/hardware-tests.md`.
- `FRAMEWORK.md`: this trap; changing `OPTS` alone rebuilds nothing (`make -B`); a release built once from a fresh worktree.
- from Wing Commander (`~/Projets/wingcommander-falcon`, 2026-11):
  - skeleton: `ikbd.i`: relative mouse (`enable_mouse`, `mouse_dx`, `mouse_dy`, `mouse_buttons`), ACIA overrun resynchronised (`ikbd_skip`), several
    bytes per interrupt, `midi_tx`, the joypad's Pause seen at both reads of row 0 (`-DPAD_NO_PAUSE`); `falcon.i`: `basepage`,
    `-DPRE_VIDEO` (`pre_video`: before any video change); `scripts/keyhold.sh`, `scripts/mem_test.sh`;
  - modules: `opl2-dsp/`, `block-cache/` (checked under Hatari only); `FRAMEWORK.md`: AdLib, cache of blocks, buffers given
    back, a first start from a fresh copy, Hatari traps;
  - checked in a created project: `make`, `shot` (RGB, VGA, TT), `-DPRE_VIDEO` with a stub, `keyhold` (the square moves), `mem_test`
    (4 and 14 MB identical). Not exercised by the demo: the mouse, `midi_tx`, the overrun path: used by Wing Commander (`midi_tx`: its
    MT-32 on the owner's Falcon, test E3; the mouse's own test F4 not recorded). `keytest.sh`'s default VBLs give "missing captures" (fast machine; the same before these changes).
- `branding/`: the logos of Bandersnatch Games, the fictional publisher of our original games (the
  owner's, 2026-10-31): the wide one as the first screen of a game, the badge for small places;
- `ikbd.i` `read_pad`: the buttons of row 0 read before the directions (button A never seen on a real
  Falcon otherwise; beast-falcon's fix of 2026-10-24, missing from the template until now);
- the whole kit in English: `FRAMEWORK.md`, `README.md`, `CLAUDE.md` (rule: everything in English, plain
  ASCII; explanations to the owner in French), this file, the skill, `migrate/README.md`, the modules
  (documents and code comments; the code keeps Beast's names). Module folders and documents renamed:
  `amiga-analyse/` -> `amiga-analysis/`, `son-paula/` -> `paula-sound/` (`son.md` -> `sound.md`),
  `paquets/` -> `packages/` (`memoire-4mo.md` -> `memory-4mb.md`), `tests-materiel/` -> `hardware-tests/`
  (`tests-materiel.md` -> `hardware-tests.md`, `experience-copper.md` -> `copper-experiment.md`),
  `disquettes/` -> `floppies/` (`disquettes.md` -> `floppies.md`). `FRAMEWORK.md` also gains Velocity's
  findings (DSP as a 3D geometry coprocessor, the real DSP about half as fast as Hatari's, falcon-mpeg
  for sampled music). Checked: the code of the modules identical apart from comments, docstrings and
  messages (comparison without comments, Python ASTs, `son.a56` assembled to the same a56 output); the
  three template comments that named the old module paths (`amiga.sh`, `lzb.i`, `rastest.s`) updated,
  the programs of a created project identical to the bit (md5).
- skeleton: `falcon.i` makes the VGA margins black again after the startup mode change
  (`clear_margins`): `VsetScreen` clears the whole 320x240 screen with the desktop's background colour (EmuTOS:
  white), white bands above and below the picture in true colour (in 8 bits, the game's colour 0:
  invisible if it is black); from velocity-falcon c53e73c; tested in a created project (DEMO: RGB, VGA, TT)
  and in Velocity (title, menus, race in VGA); test C1 of `docs/hardware-tests.md` made precise.
- `migrate/rename.py`: a name stuck to `-D` (`-DFIGE=n`) was not replaced (the preceding `D` prevented
  recognising it): variants assembled without the option, without an error (wrong `freeze.sh` captures);
  fixed (start of a name: after `-D` or outside an identifier), tested on `-DFIGE=$n`, `-DSANS_MESURE_VBL`,
  `OPTS := -DFIGE=40`, `-DFEN_X0=0` and controls (`XDFIGE`, `-DFIGEX` unchanged).
- skeleton: `falcon.i` forces 50 Hz in RGB (`mode_pal`: VsetMode after the startup VsetScreen; desktop in
  NTSC on a real Falcon, TOS 4.04: 60 Hz otherwise) and measures the VBL at startup (`mesure_vbl`, `vbl_60` at 60 Hz;
  `-DVBL_60`, `-DSANS_MESURE_VBL`, `-DTEST_MESURE_VBL`); `bancmem.s`: `mode_pal` after switching to 16 bits;
  `FRAMEWORK.md` section 8, test B4 of `docs/tests-materiel.md` (from beast-falcon 28de99b, checked on a Falcon).

## 0.2 (2026-10-17)
Lessons of Beast v0.5 (Falcon, STE 4 MB, STE 1 MB on floppies):
- skeleton: `ikbd.i` reads the controls at each VBL (`commandes_lire`, `commandes_instant`, `cmd_vbl` in the
  TOS's VBL queue, `cmd_releve`), `lire_pad` with interrupts masked; `demo.s` uses it; `keytest.sh` no longer
  hangs when Hatari finished before the press (bounded write into the FIFO); tested in a created project
  (Falcon RGB, VGA, TT; right arrow against a control key);
- `FRAMEWORK.md`: controls at each VBL (measured 4/8 -> 8/8), in-place decompression (`gap + stream`), black
  screens during the loadings, mirrored pictures made while drawing, Hatari/TOS traps (TOS 1.62 + `--auto` + long
  path, medium resolution, debugger, `--fastfdc`, clean comparison references) and zsh; new sections 14
  (STE target, AGT), 15 (floppy version), 16 (several versions, sister repositories, unifdef);
- module `disquettes/` (from beast-ste-1m): `.ST` images, self-unpacking PRG, forced media change,
  floppy request;
- skill and README: STE and floppy targets.

## 0.1 (2026-10-11)
First version, extracted from Shadow of the Beast v0.3:
- method (`FRAMEWORK.md`);
- skeleton: `falcon.i` (configurable window: `FEN_X0`, `FEN_LARG`, `FEN_H`), `ikbd.i`
  (+ `JOY_*`, `TOUCHE_ESPACE`), `lzb.i` (new: `lzb_charger`, in one go), `demo.s` (new),
  generalised scripts (`fige.sh`, `kit-test.sh`, `memtrace.sh`, `bench.sh`, `amiga.sh`);
- modules to adapt: Paula/DSP + TT sound, packages per level and shifted versions, Amiga analysis,
  Beast's docs as examples;
- Claude Code skill `atari-port`.
