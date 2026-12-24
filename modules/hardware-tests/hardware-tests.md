# Tests on real hardware

Tied to: Beast Falcon (`~/Projets/beast-falcon`, 0.3): an example of a complete hardware test document, a model of tone and precision. The generic version is `template/docs/hardware-tests.md`.

The whole port is developed and checked under Hatari (Falcon 16 MHz, EmuTOS 1.4). This list
gathers what Hatari cannot guarantee, to check on real machines. It grows
as the work goes: each feature that depends on the hardware adds its tests here.

- **The owner**: Falcon030 (RGB/TV and VGA), with and without an accelerator card.
- **Beta testers** (later): TT, other configurations (section H).

Result: `OK`, `KO` (with a description, a photo or a video of the screen), `-` (not done).
Note for each session: machine, memory, TOS, monitor, accelerator card, disk.

## Test kit

Kit prepared by `scripts/kit-test.sh` in `kit-test/` (to copy to the Falcon's disk, into a
single folder):

| File | Content |
|---|---|
| `BEAST.PRG` | the game as released |
| `BEASTBAR.PRG` | the game with the bar of the working time (`-DBARRE=1`): at the top of the screen, one bar per frame, a mark at 20 ms (beyond: no 50 fps possible) |
| `BEAST4.PRG` | the 4 MB version forced (`-DMEM4=1`), to test it on a 14 MB machine |
| `BEASTBR1.PRG`, `BEASTBRA.PRG` | measure bar + buffers in fast RAM forced / chosen by the measure at startup (G-g, G5c) |
| `BANCMEM.PRG` | tool: measures of the memory and of the display (section M); results on screen and in `MESURES.TXT` |
| `RASTEST.PRG` | tool: Videl raster effects, palette and address during the frame (section R) |
| `*.DAT` | the data (required, in the same folder) |
| `TESTS.TXT` | this list, as text |

Pointers in the game: Space or button = fire, down = crouch, Esc = quit. Title screen:
up/down = selector, left/right = value (GRAPHIC MODE: Quality / Performance; DIFFICULTY).
Story (+30 energy) allows going far without dying.

## A. Startup and system

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| A1 | Startup under TOS 4.04 (real TOS, not EmuTOS) | `BEAST.PRG` from the desktop | intro, then title screen, no bombs | - |
| A2 | Back to the desktop | Esc in game, on the title screen, during the intro | desktop intact: resolution, colours, mouse, sound off | - |
| A3 | Memory detection, 14 MB | run with 14 MB | full version: Performance available on the title screen | - |
| A4 | Memory detection, 4 MB | 4 MB Falcon (or 14 MB with accessories that take > 10 MB) | 4 MB version: Performance greyed; full game playable | - |
| A5 | 4 MB version forced | `BEAST4.PRG` on 14 MB | like A4; rendering identical to `BEAST.PRG` in Quality | - |
| A6 | Reading the .DAT on a real disk | IDE / CF / SCSI; time the loading screens (plain, tree, castle, zone 10) | no error; durations noted (Hatari: reading almost instantaneous) | - |
| A7 | Startup from another folder than the root | kit in `C:\BEAST\` | the .DAT are found | - |
| A8 | With accessories / AUTO loaded (NVDI, etc.) | usual configuration | no conflict (IKBD and VBL interrupts taken over by the game) | - |

## B. Video, RGB monitor or TV (PAL 50 Hz)

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| B1 | Game screen 320x200, 256 colours | plain | stable picture, black edges left/right (x 0-15, 304-319), no tearing | - |
| B2 | Colours | compare with Hatari's captures (`shots/`) | same hues (the Videl's 18-bit palette) | - |
| B3 | Intro painting 640x400 interlaced | end of the intro (BEAST) | complete picture; note the flicker and a possible white flash at the mode change (seen in Hatari) | - |
| B4 | Loading screen 640x200 | after the title screen | picture + scrolling text, without a jump | - |
| B5 | Jetpack in Performance mode | zone 8 in Performance | picture centred again (video address: low byte `$ff820d`), black bands at the top and bottom | - |
| B6 | Television (TV plug) | if possible | whole picture visible (not cropped too much by the overscan) | - |

## C. Video, VGA monitor (60 Hz)

The mode is converted by the program (`screen_mode`, `falcon.i`); only EmuTOS's conversion has
been seen in Hatari.

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| C1 | Game screen 320x240 (doubled lines) | plain | centred picture, 20 black lines at the top and bottom, nothing in the bands | - |
| C2 | Intro painting 640x480 | end of the intro | centred picture, without interlacing | - |
| C3 | Loading screen 640x240 | after the title screen | centred, scrolling text | - |
| C4 | Speed of the game and the music | time the intro (startup -> BEAST painting) in VGA and in RGB | same durations (logic at 50 Hz: `clock50`) | - |
| C5 | Smoothness | scrolling of the plain, Quality then Performance | slight judder expected (50 ticks on 60 frames); note if it bothers | - |
| C6 | Drawing overflow | underground, castle, zone 10: look at the top black band | no stray dot (margin cleared by `show_screen`) | - |
| C7 | Performance in VGA | `BEASTBAR.PRG`, same places as D1-D2 | compare with RGB: the Videl takes more bus time in VGA (not emulated by Hatari) | - |

## D. Performance

Hatari does not emulate the bus stealing by the video: its measures are optimistic. Hatari reference:
`docs/optimisation.md` (e.g. Performance: plain ~50 fps, tree 96 %, jetpack 84 %, castle
15.9 ms per frame).

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| D1 | Quality: 25 fps everywhere | `BEASTBAR.PRG` in Quality: plain, dense forest, fight, tree, well, castle, jetpack, zone 10 | bars under 40 ms; no slowdown | - |
| D2 | Performance: share of frames at 50 fps | `BEASTBAR.PRG` in Performance, same places | note where the bars pass the 20 ms mark; compare with Hatari | - |
| D3 | 4 MB version | `BEAST4.PRG` (shifting while drawing, slower) | Quality holds 25 fps | - |
| D4 | Loadings | durations of A6 | acceptable (decompression + computing the shifted versions) | - |

## E. Sound (DSP 56001 + matrix)

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| E1 | Music and sound effects | intro, plain, tree, castle, jetpack, zone 10, end screen | like the Amiga; no crackles (Hatari's come from the Mac's real-time playback) | - |
| E2 | Volume and balance | listening | no saturation; left/right voices like the Amiga | - |
| E3 | Sound after going back to the desktop | Esc | silence; matrix and DSP given back to the system (another sound program works afterwards) | - |
| E4 | Level change | entering the tree, back to the plain, castle | no stuck sound nor a note that stays | - |
| E5 | Fade of the intro's music | end of the painting | clean fade down to silence | - |

## F. Controls

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| F1 | Joystick (port 1, IKBD) | directions, diagonals, fire, jump | immediate response | - |
| F2 | Jaguar/STE joypad (port A) | A = fire, B = jump, C = jump + kick, directions | **never tested** (no simulation possible in Hatari) | - |
| F3 | Joypad keypad | title screen: 1-2 = graphic mode, 4-6 = difficulty | selection | - |
| F4 | Keyboard | Space = fire, arrows, numeric keypad / digit row on the title screen, Esc | like in Hatari | - |
| F5 | Key D | in game | **test leftover: simulates a hit taken** (to remove before a release) | - |

## G. Accelerator card (CT60 / CT63, 68060)

Points found in the code:

- **G-a** (fixed) `son.i`: `mulu.l d6,d2:d1` (64-bit result, an instruction missing from the 68060)
  replaced by two `mulu.w` (N <= 900); same result (checked on a million cases).
- **G-b** (fixed) `son.i`: after patching the sound player's code (`son_patcher`), the
  caches are flushed by `flush_caches` (`falcon.i`): `cpusha bc` on 68040/68060 (cookie `_CPU`,
  `read_cpu`), CACR bits on 68030.
- **G-c** (precaution taken, to check) The 68060's cache in copyback mode: the screen is
  in ST-RAM, the data in FastRAM (`Mxalloc` mode 3). `show_screen` (`falcon.i`) does `cpusha dc`
  before each screen change on 68040/68060: the picture is in memory even if the ST-RAM is
  in copyback. Expected: picture without garbage.
- **G-d** (precaution taken, 2026-10-11) `flush_caches` also flushes the 68060's branch
  cache (CABC bit of the CACR, which `cpusha` does not flush).
- **G-e** (precaution taken, 2026-10-11) Joypad (`read_pad`, `ikbd.i`): the wait between selecting
  a line and reading it was two `nop` (processor time: much shorter on a 68060
  at 66-100 MHz); they are now two reads on the Falcon's bus (GPIP of the MFP), of the same duration
  whatever the card. To test: F2/F3 with the CT60 (G9).
- **G-f** (checked, 2026-10-11) No self-modifying code outside `son_patcher`: neither in our
  sources, nor in the six Amiga sound players (recursive disassembly, no write into
  their code). All the writes to the DSP wait for its signal (no timed transfer). The
  display loop always waits for a VBL: at most 50 fps, even on a very fast 68060.
- **G-g** (2026-10-11, off by default) Drawing buffers in fast RAM
  (`tampons_rapides`, `beast.s`; `fast_to_st`, `falcon.i`): on a Falcon with FastRAM/TT-RAM, the
  game draws in fast RAM and copies each frame (288 x 200, 57.6 KB) into a screen in
  ST-RAM, like on the TT but without doubling the lines. Rendering identical to the pixel under Hatari
  (RGB, VGA, jetpack Performance, back from the loading). **Slower under Hatari** (68030 + TT-RAM,
  Performance: forest 49.6 -> 26 fps, castle 49.8 -> 31.5; Unlocked: 49.5 -> 25): the drawing
  gains 2 to 4 ms, the copy costs ~7 (the game only redraws what changes). On a CT60, the
  reads of the drawing in ST-RAM may cost much more: to measure. Variants of the kit:
  `BEASTBAR` (no buffer), `BEASTBR1` (buffer forced), `BEASTBRA` (chosen by the measure at
  startup: on if writing to fast RAM is >= 2 times faster; Hatari 68030 +
  TT-RAM: 406 against 155 KB in 20 ms, so on, wrongly).
- **G-h** (fixed, 2026-10-11) Jetpack in Performance: the picture starts JET_DECALE = 4 lines
  (1280 bytes) before the screen, made black by `s_jet_mode`, but the margin before the screens
  was only 1024 bytes: 256 bytes written outside the allocated area (Falcon and TT). Margin
  raised to 1536 (`ECRAN_AVANT`, `beast.s`); rendering unchanged.
- **Hatari does not measure the speed of a 68060** (2026-10-11, plain while walking, Performance):
  68030 16 MHz 20.9 ms per frame; 68030 + TT-RAM 16.4 ms (299 frames out of 300 at 50 fps);
  68060 32 MHz 44.2 ms, with or without TT-RAM. Its 68060 serves to check that the code runs
  correctly, not the smoothness (G4-G5: only on a real card). Fast RAM
  (the CT60's FastRAM, TT-RAM) clearly speeds up the game (data in `Mxalloc` mode 3).
- Checked under Hatari in 68060 mode (`CPULEVEL=6 CPUCLOCK=32`, EmuTOS): game and music correct
  (same tempo as in 68030). Hatari emulates neither the CT60's FastRAM nor its bus: only a real
  test will tell the real speed. The code of the Amiga player (68000) has no instruction missing
  from the 68060 (`movep`...).

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| G1 | Startup, CT60 on | `BEAST.PRG` | like A1 | - |
| G2 | Sound with the CT60 | like E1 | music right (points G-a, G-b) | - |
| G3 | Picture with the CT60 | plain, underground | no garbage (G-c) | - |
| G4 | Speed of the game | time the intro like C4 | same duration as a bare Falcon (logic at 50 Hz, not faster) | - |
| G5 | Performance | `BEASTBAR.PRG`, Performance | 50 fps everywhere expected | - |
| G5b | Unlocked mode (offered only with fast RAM) | title screen: GRAPHIC MODE; plain, underground, castle | Unlocked close to 50 fps (Hatari + TT-RAM: plain while walking 37 fps, forest 50); without the CT60: Unlocked missing from the menu | - |
| G6 | RGB and VGA with the CT60 | C1-C3 | like without the card | - |
| G7 | CT60 off (68030 mode) | if the card allows it | like a bare Falcon | - |
| G5c | Buffers in fast RAM (G-g) | `BEASTBAR`, `BEASTBR1`, `BEASTBRA`: same place (dense forest, underground, castle, jetpack), Quality, Unlocked, Performance; compare the bars (copy included: the bar stops before) and the smoothness | note which one is the smoothest; BRA must choose like the better of the two (otherwise: the rule of the measure to revise) | - |
| G9 | Joypad with the CT60 | F2, F3 | like without the card (G-e) | - |
| G10 | Frequencies of the card | if adjustable (66, 75, 90, 95, 100 MHz...): G2, G3, G5 | no difference except smoothness | - |
| G11 | Screen on the Falcon's output | CT60 with CTPCI or SuperVidel: the game programs the Videl (the Falcon's video output) | picture on the Falcon's output; note what happens on the other output | - |
| G8 | Other cards (Centurbo, Nemesis...) | beta testers | bus clocks changed: check the sound (frequency) and the speed | - |

## M. Measures of the memory and of the display (`BANCMEM.PRG`)

A tool separate from the game (`src/bancmem.s`). Run it, wait ~10 s (black then coloured screen: normal),
read the results, a key to go back to the desktop; keep `MESURES.TXT` (same folder) and
attach it to the log. Measured in an 8-bit then 16-bit screen: computation, writing and reading in ST-RAM and
in fast RAM, picture copies to the ST-RAM (the game's window 288 x 200, 8 and 16-bit screens),
chunky -> planes conversion of the window (checked: the "correct" line must appear).
These figures decide what is possible for a "remastered" version on a CT60 without a video
card (bytes written to the screen per frame = the budget) and the rule of the buffer in fast RAM.
Hatari is not representative: no Videl competition (8 and 16 bits identical), pure
computation overestimated in 68030, inconsistent figures in 68060.

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| M1 | Bare Falcon (no card), RGB | `BANCMEM.PRG` | results + `MESURES.TXT`; Hatari reference: ST-RAM ~7300 KB/s, window ST->ST 14.4 ms, chunky->planes ~110 ms | - |
| M2 | Falcon + CT60 (75 MHz), RGB | the same | above all: copies to the ST-RAM in 8 and 16 bits, 8 / 16-bit difference, chunky->planes | - |
| M3 | Falcon + CT60, VGA | the same | compare with M2 (VGA reads the ST-RAM faster) | - |

## R. Videl raster effects (`RASTEST.PRG`)

A tool separate from the game (`src/rastest.s`): what Hatari does not render (docs/copper-experiment.md) and
that would cost much less than the software rendering if it works (sky as a gradient, parallax
without copying). Keys 1 to 6 (digit row without shift, or numeric keypad): test; C:
compensation of the fine scrolling (a white line under the number when it is on);
Esc: exit. The number of the test = number of small white squares at the top left. Tests 1-3:
white bar at the bottom = processor time left free (full length = no interrupt).
A photo or a video of the screen for each test, in RGB; again in VGA and with the CT60.

| No. | Test | How | Expected if it works | Result |
|---|---|---|---|---|
| R1 | Palette per band | key 1 | left half in 8 colour bands (red, orange, yellow, green, cyan, blue, white, grey), right half plain magenta; Hatari: left a single colour (grey) | - |
| R2 | Palette per line | key 2 | left half as a continuous gradient blue -> red -> yellow; note whether the left edge of the lines is clean (change during the horizontal return) or jagged; length of the bar | - |
| R3 | 16 colours per line | key 3 | 16 vertical bands in shifted grey gradients; if the writing overflows onto the displayed line, the right bands change one line lower: note from which band; length of the bar | - |
| R4 | Address per band | key 4 | 8 horizontal bands each scrolling at its own speed (in 16 px steps); Hatari: the whole picture follows the top band (and is shown on 640 px) | - |
| R5 | Address + fine scrolling per band | key 5, then C | bands at their speed, to the pixel; without C or with C: which one gives straight lines (not slanted)? Hatari: straight with C | - |
| R6 | Fine scrolling of the whole screen (control) | key 6, then C | the whole picture scrolls to the pixel; same question as R5 (Hatari: straight with C) | - |
| R7 | VGA | R1-R6 in VGA | same results (bands of the same height: Timer B counts double in VGA, assumed) | - |
| R8 | CT60 | R1-R6 with the CT60 | same results; longer bars (cheaper interrupts) | - |

## H. Other machines (beta testers, later)

| No. | Machine | Status |
|---|---|---|
| H1 | TT030: see section T | in progress |
| H2 | 4 MB Falcon, TOS 4.04, without a hard disk (floppy?) | to define |
| H3 | Falcon + CT60 on a TV | see G |

## T. TT030 (beta testers)

The same `BEAST.PRG`. Hatari (`MACHINE=tt`): TT low as seen by Hatari; a 640x400 painting in 256
colours was shown there without conversion, which the TT's hardware cannot do: only a real TT
confirms the display.

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| T1 | Startup, TOS 3.06 | `BEAST.PRG` | intro (without sound for now), title screen | - |
| T2 | Picture | plain, underground | 320x200 centred, doubled lines, 40 black lines at the top and bottom | - |
| T3 | Colours | compare with the Falcon | same hues (the TT's 12-bit palette); fades without a bothersome stutter | - |
| T4 | Painting and loading screen | intro, after the title screen | pictures halved in width, loading text readable | - |
| T5 | Back to the desktop | Esc | desktop intact (original resolution) | - |
| T6 | Speed | time the intro, compare with the Falcon | same durations (VBL at 60 Hz, logic at 50 Hz) | - |
| T7 | Smoothness | Quality / Unlocked / Performance / Scanlines | Hatari, plain while walking (300 frames, ceiling 250 in one VBL at 60 Hz): Performance ~190, Scanlines ~240; copy to the ST-RAM 8.5 ms (4.8 in Scanlines) | - |
| T7b | Look of the Scanlines mode | the TT's monitor | one line in two black: acceptable? too dark? | - |
| T8 | Without TT-RAM | TT with ST-RAM only | 4 MB version (checked under Hatari, 4 MB of ST-RAM); Unlocked missing | - |
| T8b | Sound (8-bit DMA, mixing by the 68030: son_tt.i) | intro, plain, tree, castle, sound effects | music at the right tempo, no crackles, right level (gain: sample x volume / 64 per voice, clipped); under Hatari: same tempo as the Falcon | - |
| T9 | Joystick, keyboard | | like on the Falcon (no joypad on the TT) | - |

## Log of the sessions

| Date | Machine / config | Tests done | Notes |
|---|---|---|---|
