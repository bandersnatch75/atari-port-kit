# Rasters: palette or address changed during the frame

**Possible and clean on a real Falcon in RGB** when each write fits in the line's blank; the noise
seen in some ports came from how they were written, not from the hardware (the owner, 2026-12-05).
Hatari draws the Videl picture in one block (no rasters, `$ff820e` ignored): check on the real
machine (`template/src/utils/rastest.s`, `docs/hardware-tests.md` section R).

## What the real Falcon does (Beast RASTEST, 2026-10-23/24, RGB and VGA)
- The palette changes per band and per line; 16 colours a line flicker (~1.5 us a write); the video
  counter rewritten per band works; a wider picture needs VWRAP = words shown and `$ff820e` = words
  skipped (VWRAP alone: one line in two black); fine scroll per band works with one group fewer a line.
- VGA: Timer B counts once per picture line, from the top of the margin; lines of 32 us leave a very
  short blank.

## How to write a clean raster (Tempest, real J21 OK in RGB, 2026-11-28)
- Timer B one event per change; wait for the end of the line (the counter changes, or IPRA bit 0
  pending for consecutive events), one MFP read per round; **colours already in registers before the
  wait**, written by `movem` in the border; **at most 8 colour writes an event**; the normal palette
  back at the VBL, never on a shown line. Before a raster, see if free palette entries (256 in 8 bits)
  avoid the need.
- VGA: still dashes; Tempest uses static gradients written at the VBL there.

## Results in ports
- Kept: Tempest texts and gradients in RGB (`-DPL_RASTER`).
- Viewpoint's HUD band by Timer B: noise on the band's first / last lines on the real Falcon (16 longs
  read from memory after the line's end; the game palette put back on a shown line): removed, the HUD
  uses its own entries 64-79 through plane 6 (2026-12-05).
- Beast "free lines": slower everywhere (+0.4 to +1.4 ms H16, 5-6 ms real), brief black lines with the
  per-line changes; Beast's 3+3+2 palette layout by Timer B: colour accuracy and memory, ~0.7 ms, not
  the speed hoped for (project only).
- Dangerous: 4 planes + sky / ground rasters: real 29.5 ms vs 30.0 in 256 colours: not kept (2026-12-06).
- Wing Commander's 8-bit noise band was not a raster: the palette written during the picture; fixed by
  writing it at the start of the VBL (`../modules/palette-vbl/`).
