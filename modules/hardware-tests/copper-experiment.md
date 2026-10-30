# Falcon "copper" experiment (src/copper.s) - 2026-10-05

Question: change the video address during the frame (start of each band), like the Amiga's
copper, to get a parallax without copying.

Setup: a virtual picture of 960 px; band 0 through the base address (`$ff8201/03/0d`) at each
VBL; bands 1-7 through the video counter (`$ff8205/07/09`) rewritten by a Timer B interrupt
(event count mode, every 25 lines).

## Results in Hatari 2.6.1
| Test | Result |
|---|---|
| Base address changed at each VBL | **works** (scrolling of the whole picture) |
| Video counter rewritten during the frame (Timer B) | **no effect**: Hatari renders the Falcon screen in one block from the base address |
| `$ff820e` (offset to next line) | **no effect** on the rendering |
| `VWRAP` (`$ff8210`) = 960 words | Hatari shows **960 px wide** (it takes VWRAP as the displayed width; on a real Falcon, the displayed width depends on HDB/HDE) |
| Copy of 128 KB in 16-bit vs 8-bit mode (`PLAINEB` / `PLAINEB8`) | **identical (29.4 fps)**: Hatari does not model the Videl/CPU competition on the bus |

Hardware traps met:
- Writing the high or middle byte of the base address resets the low byte (`$ff820d`) to 0:
  always write high, middle, **then** low.
- The MFP is in software end-of-interrupt mode under TOS: `bclr #0,$fffffa0f.w` at the end of the
  Timer B routine.

## Conclusions
- The Videl "raster" effects (address changed per band) are **not testable in Hatari**.
  They may work on a real Falcon, but the engine cannot be built on them.
- So the engine will render **in software** (like `plaine.s`); the effort will go into
  reducing the copies.
- Hatari's speed measures are **optimistic** for true colour video (no bus stealing
  by the Videl): plan a margin, and check on real hardware if possible.

# "Palette rasters" experiment (src/rasterpal.s) - 2026-10-10

Question: is the Videl's palette changed during the frame (Timer B, every 25 lines)
shown by Hatari? (lead: 16 colours + one palette per band, like the copper, for half
the bytes per frame of the current engine's 256 colours)

Setup: left half of the screen in colour 1, changed by Timer B at each band (8
colours); right half in colour 2 (control). 256-colour (`$23`) and 16-colour modes
(`$22`, `-DMODE4=1`). Assembly: `vasmm68k_mot ... -DMODE4=0|1 -o emu/hd/RASTER0.PRG
src/rasterpal.s`, captured by `scripts/shot.sh`.

Result (Hatari 2.6.1): in both modes, the left half is **a single colour, the
last one of the table**: the Timer B interrupts fire, but Hatari draws the Falcon screen
in one block with the palette of the end of the frame. No Hatari option changes that
(`--help`: nothing on a line by line rendering of the Videl). The rasters (address or palette) can
therefore only be tested on a real Falcon.
Also in the ST low compatible mode on the Falcon (`VsetMode $a2`, ST/STE palette `$ff8240`,
`-DMODEST=1`): a single colour, the last one. Hatari's manual confirms it: "Hatari Videl
emulation is not complete", "Videl emulation doesn't yet support palette effects". Hatari's
reputed fidelity (rasters, overscan, cycle sync) concerns the ST/STE (Shifter), not the
Falcon's Videl, even in its ST compatible modes.

# Test tool for a real Falcon (src/rastest.s, RASTEST.PRG) - 2026-10-11

Gathers and extends the two experiments above for a real Falcon (docs/hardware-tests.md,
section R): palette per band, per line, 16 colours per line, address per band (video
counter), address + fine scrolling per band, fine scrolling of the whole screen (control at the VBL).
Finding in Hatari: with a non-zero fine scroll (`$ff8264`), the picture slants if VWRAP
stays at the width of the line; straight if VWRAP is reduced by one group of 16 px (8 words in 8
bits): Hatari makes the Videl read one more group per line. Key C of the tool: this
compensation, to be confirmed on the real Videl.
