# History: where the rules of FRAMEWORK.md come from

The stories, figures and bugs behind the rules, by section of `FRAMEWORK.md` (same numbers),
so that a rule can be traced back to what was seen, in which project, at which version. The
rules themselves stay in `FRAMEWORK.md`; the kit's own changes are in `CHANGELOG.md`.

The method comes from the port of Shadow of the Beast (Amiga -> Falcon, 2026-10,
`~/Projets/beast-falcon`), then its STE versions (`~/Projets/beast-ste`: 4 MB, hard disk;
`~/Projets/beast-ste-1m`: 1 MB, 3 floppies), then the distribution where the player brings the
game (Beast, Wing Commander), then every Falcon port and original game since (Velocity,
Dangerous Racing, Lost In Fractal Time, Viewpoint, Tempest, Wing Commander II, UNDERCOVER...).

## 0. Principles
- Logic at 50 Hz with rendering apart is what later allowed VGA (60 Hz), TT, CT60 and the
  50 fps mode in Beast without touching the logic.
- Intuitions about the Falcon were often wrong in Beast: unrolling useless, the Blitter without
  gain, the DSP useless for 2D rendering.

## 2. Analysing the original
- Static deductions proved wrong in Beast until seen: a tree "coming back every 512 px", a
  forgotten airship, a green well instead of a grey one.
- Beast's `docs/analysis.md`: 1200 lines, consulted all the time.

## 3. Prototype and choice of the engine
Beast's prototype (11-band parallax + foreground + sprites, 288x200 window, Hatari 16 MHz):
| engine | plain | dense forest |
|---|---|---|
| 16-bit true colour (RGB565) | 26 fps | 16 fps |
| 8-bit interleaved planes, "dual playfield" style | 41 fps | 37 fps |

Chosen for Beast: 8 bits, planes 0-4 = background, 5-7 = foreground, priority through the
palette, objects in the free indexes, fine shifts precomputed (16 versions). Constraints: a colour
budget per layer (palette per level) and ~4 MB of precomputed data for the plain. Specific to
Beast, not a rule: the 288x200 window, this engine, the 16 shifted versions, David Whittaker's music.
- Background unrolled out of the instruction cache: 8.3 -> 11 ms.
- Shifting while drawing from version 0: 8.4 ms against 8.2 for a precomputed version.
- DSP as a 3D geometry coprocessor: Velocity (2026-10), spans on the 68030.

## 4. Implementing
- Controls read at each VBL (Beast Falcon): a press of one VBL gave a punch 4 times out of 8,
  8 out of 8 with the reading. Test tools there: `-DAPPUI_BREF=n` (fire during one VBL, counter
  `$462`), `-DSANS_CUMUL` (former behaviour).
- Beast's variants: `DEBUT` (start at a place), `MESURE`, `BARRE` (bar of the working time),
  `DEBUG_MEM` (variables copied to `$3e0`, read by `scripts/memtrace.sh`).

## 5. Sound
- Beast: the original player costs 1 % of the 68030 at the VBL.
- The non-atomic DMA counter read hit three times: Beast's Paula, Wing Commander's OPL2,
  Dangerous Racing's engine sound; each time intermittent pops, silence or corruption on the real
  Falcon only, long to diagnose.
- OPL2 on the DSP (Wing Commander): 24 585 Hz, 53 % of Hatari's DSP; not measured on a real
  machine yet.

## 6. Data and memory
- LZB: Beast 30 MB -> 9 MB; shifted versions recomputed: 9 MB -> 3.2 MB.
- EmuTOS 1.4 on 4 MB: 3.7 MB free.
- Block cache (Wing Commander): 7.9 MB of images in a 1.4 MB cache.
- In-place decompression (Beast STE): pictures of 32032 bytes unreadable with a limit of 32032;
  32048 were needed.
- A package read at the first drawing: 8 s of black on a floppy (Beast STE).

## 7. Optimisation
- Lost In Fractal Time (2026-11) profile: 0.85 ms a 32-pixel sprite, the web lines 23 ms of a
  40 ms frame. Gains: a line with both ends on screen drawn without clipping (-3 ms a frame on
  320 lines); a sprite line that puts nothing in its last screen group skips its writes.
- Beast's gains, in order: write the screen only once (OR in the registers), do not read the
  screen back, skip empty or opaque groups, copy only the dirtied groups, two planes per
  instruction (long words), loops in the instruction cache, empty tiles as a null pointer.
- Wing Commander III (2026-12-27): adding two small tables to the payload (362 bytes) took FLY3D from 35.6 to
  25.2 fps with no change to the drawing; the previous commit's code built with the new payload was just as slow.
  A `cnop 0,16` in bss alone did not hold (data 2 bytes longer: 25.2 again): the sections are laid end to end,
  so their sizes had to end on 16 bytes too. With both, 2 bytes more code or data keep 35.2-35.4 fps.
  Losing attempts: fine coverage tests (they cost more than they skip), a single pass too long for
  the cache. Log: `modules/hardware-tests/optimisation.md`.
- Mirrored pictures made while drawing (Beast STE 1 MB, walking left in the forest): 2.96 ->
  2.10 VBLs per frame (right: 2.05); a jump (still picture) had hidden the cost.
- "A steady 25 fps is better than an irregular 25-50": the owner, on Beast.

## 8. Machines
- Testers ran Dangerous Racing and Velocity in an ST emulator: address error (2026-12-06):
  origin of `machcheck.i` (`framework/machine-check.md`).
- VGA: the desktop's background colour (EmuTOS: white) in the margins after a mode change
  (Velocity, 2026-10-29): origin of `clear_margins`.
- RGB 50 Hz: a real Falcon's TOS 4.04 with an NTSC desktop kept 60 Hz through
  `VsetScreen(.., 3, mode)`: Beast's game and music 20 % too fast (2026-10-23).
- CT60: zeros of a cleared screen left in the data cache showed old memory at the bottom of the
  screen (Viewpoint 0.9.5, 2026-12-19); a 240-line screen still showed old memory on lines
  200-239 until `screen_settle` (Viewpoint 0.9.7).
- The real DSP runs at about half the speed of Hatari's (Velocity, 2026-10-30).

## 9. Real hardware
- The frame-rate variant comes from Lost In Fractal Time (`-DSHOW_FPS`: frames x 100 where the
  score is drawn, 002500 = 25 fps).

## 10. Release
- `DATA\` layout (the owner, 2026-11-22): done first in Dangerous Racing (2026-11-18) and Lost In
  Fractal Time (2026-11-22).
- First start from a fresh copy: Wing Commander's disks always had a file made on the Mac whose
  converter did not exist; any new player would have stopped there.
- The 4 configurations (the owner, 2026-11-30): Lost In Fractal Time v0.9.6 went out with Mandy
  cyan and the wasps green (the palette written to the Videl unconverted, `$00RRGGBB` for
  `$RRGG00BB`), seen by a player: a capture made at the time showed it, nobody looked. Its
  `scripts/release-check.sh` (~2.5 min for the 4) is the model.
- Fresh worktree build: Wing Commander's game depended on two generated files missing from its
  Makefile, which only an old `build/` was hiding.

## 11. Working with Claude Code
- "We are not moving forward": the owner, about full capture series chained for a small change.
- Beast's `CLAUDE.md`: ~200 lines, used at each session.

## 12. Known traps
- vasm `\\`: Beast's installer (2026-11-07) named every file `DIR.*` on a real TOS.
- Port A joypad button A of row 0 never seen: beast-falcon (2026-10-24), then again in Tempest and
  Wing Commander, which had the older `ikbd.i`.
- GEMDOS drive vs FAT: a real Falcon on a memory card took ~4 times longer than Hatari for Beast's
  installation; Wing Commander II, twice, a change passed on the GEMDOS drive and failed on the FAT
  image (registers d0-d2/a0-a2 changed by EmuTOS).
- `--sound off`: polling the DMA sound counter took 4 to 13 ms a frame in Lost In Fractal Time's
  profile.
- IKBD joystick events lost (Dangerous Racing's testers, real Falcon, TOS 4.04, 2026-11-29): a
  direction held on the title, the mode moving by itself, the arrows dead until a fire.
- Drive letters: Wing Commander 030 (2026-11-15), players on O:, P:...
- Desktop palette at the exit: Velocity 1.32 gave back its black border, the desktop's windows
  black (checked rule, 2026-11-30).
- Videl state at the exit (2026-12-06, all ports): writing `$ff8266` after the TOS had set a
  4-colour desktop left it reading 4 planes, the registers reading back identical. `save_videl` /
  `restore_videl` follow mikrosk's ScummVM backend.
- Blackouts and flashes (the owner, 2026-12-02): the same palette defects came back in every port;
  Beast Enhanced's true colour videos (the last picture kept its colours during a file read), Beast's
  ending (one frame in the previous colours at each video frame). Full catalog:
  `framework/palette-safety.md`.
- A key held when the ACIA vector is taken (Wing Commander, 2026-11-06): the TOS repeats and clicks
  for ever; Beast and Velocity do not play this noise (DAC on the matrix only) though the TOS
  still writes.
- Session of 2026-10-17 (Beast STE): TOS 1.62 + `--auto` + a path longer than 13 characters
  (`A:\BEAST1M.PRG`) overflows a buffer (copy at `$86b2`): "double bus/address error"; not
  reproduced with an empty program, nor under TOS 4.04 / 3.06 / EmuTOS.

## 13. Evolving the framework
- `modules/` started as Beast's code (Paula/DSP sound, packages, Amiga analysis), then Wing
  Commander's (OPL2, block cache, BYOD), LIFT's (palette VBL).
- 0.5 (2026-12-24): the kit sorted into `template/`, `modules/`, `house/`, `FRAMEWORK.md`
  (+ `framework/`, this file), as `~/Projets/amiga-port-kit` was built.

## 14-16. STE, floppies, sister repositories
- Beast STE 4 MB and 1 MB: their `CLAUDE.md`, `beast-ste-1m/docs/version-1mo.md` and
  `docs/disquettes.md`.
- Beast fits a 1 MB STE with 11 KB to spare under TOS 2.06 (1 MB version: no foreground except two
  sceneries, sound at half rate, underground as a module loaded on demand, mirrored pictures).
- Compressed program: 163 -> 67 KB; real drive under Hatari: Beast's plain ~50 s.
- Carrying between repositories (Beast): the reading of the controls carried to the Falcon, the
  STE's projectile kept like the original. Version numbers: Falcon V0.7, STE V0.5; the Falcon's
  title font lacked the 5, the 6 and the 7, one at a time.

## 17. Bring your own data
- Wing Commander: GOG copy, 68030 converter at the first start, ~10 s under Hatari.
- Beast 030: Amiga disks (IPF or WHDLoad); `INSTALL.PRG` ~10 min on a real Falcon, or a PC / Mac
  converter in ~10 s, the same files to the byte; Beast refuses cracked disks.
- Beast STE: 68000, 30 min.
- Audit: quotes of Wing Commander's texts left in older versions of a doc: the history needs the
  audit too.
- Beast's converter peaks at 2.9 MB (a 4 MB Falcon); light compression settings 3 times faster,
  files +5 %.
