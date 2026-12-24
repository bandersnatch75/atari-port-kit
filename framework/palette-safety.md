# Palette Safety: rules and checklist (2026-12)

Every Falcon/TT/STE port must follow these rules at every point where code writes the
palette, changes the video mode, switches the screen address, or transitions between
screens. Hatari hides most of these bugs: they appear only on real hardware (or in VGA
under Hatari for the margin/border ones). Check the rules below **at the time of coding**,
not after the fact.

Distilled from bugs fixed across Velocity, Dangerous Racing, Beast (STE, Falcon,
Enhanced), Viewpoint, LIFT, Wing Commander, Tempest, and Synthetic Warriors. See the
"Bug catalog" at the end for the full list.

---

## The 12 rules

### Rule 1 — Never write the palette outside the VBL

Palette registers ($ff9800 on the Falcon, $ff8240 on the STE) must be written **only
during the vertical blanking interval**, never from game logic, never from a fade routine
that runs mid-frame. A write that hits the hardware while the beam draws the visible area
shows as stray lines, bands of wrong colours, or scattered dots.

**How:** stage every palette change into a RAM buffer (pal_buf / pal_work / intro_shadow)
and let the VBL handler copy it to hardware. Never `move.l d0,$ff9800+n` from main code.

**Bug it prevents:** Viewpoint's fade band, Beast Enhanced's plain-palette noise,
Velocity's opening dashes.

### Rule 2 — Use fast movem, never a slow loop

A `move.l (a0)+,(a1)+ / dbra` loop over 256 entries takes ~480 us at 16 MHz. The VBL
blanking period is ~7 ms in PAL but the TOS housekeeping eats into it. Fast `movem.l`
(8 registers, 32 bytes per iteration) finishes in ~212 us.

**How:** `modules/palette-vbl/palette-vbl.md` has the reference code. All palette copies
(pal_set, pal_black, pal_copy256, pal8_show, any fade routine) must use movem. Never
VsetRGB (XBIOS 93) on the Falcon — it goes through the TOS's slow loop.

**Bug it prevents:** top-of-screen noise in Velocity, Beast Enhanced, Dangerous Racing,
LIFT.

### Rule 3 — Hook $70 (not the VBL queue)

The TOS's VBL queue ($456) fires AFTER the $70 chain and the TOS's own housekeeping. A
palette write from the queue may start too late. The hook must chain at the $70 vector
(push the old vector and RTS), running BEFORE the TOS handler.

**How:** `pal_vbl_on` / `pal_vbl_off` bracket the game. The hook checks a pending flag;
no copy when nothing changed.

**Bug it prevents:** Dangerous Racing's noise band on TOS 4.04, Velocity's menu flash.

### Rule 4 — Black the palette before anything slow or visible

Before a file read, a mode change, a screen-address change, or drawing into the visible
screen: set the palette to black and wait one VBL. The last picture must not stay visible
in its colours during a long operation.

**Sequence:** `pal_black` -> `vsync` -> (the slow operation) -> (clear the screen) ->
set the new palette.

**Bug it prevents:** Beast Enhanced's true-colour videos showing the previous scene during
the read; QUIT TO TITLE's freeze-looking screen.

### Rule 5 — The screen must be cleared before its palette arrives

Mxalloc does not zero the memory it returns. A mode change (VsetScreen with a mode
parameter) clears with the **desktop** colour, not black. After any allocation or mode
change, explicitly clear the screen to black before giving it a palette. On a 68040/68060
(CT60, ST-RAM in copyback), push the data cache after the clear (`flush_caches`): otherwise
the last ~8 KB of zeros stay in the cache and the Videl shows the old memory.

**Bug it prevents:** garbage from uninitialised memory shown in the new palette; the
desktop colour visible for one frame; on a real CT60, garbage under the picture at startup
until the game draws over it (Viewpoint 0.9.5, clear without a cache push).

### Rule 6 — VsetScreen must not load a mode (use VsetMode)

`VsetScreen(phys, log, 3, mode)` with a mode parameter causes the TOS to:
- clear the visible screen with the desktop colour (white under EmuTOS);
- reload the default palette (white);
- sometimes lose the screen address (TOS 4.04).

**How:** separate the calls:
1. `VsetScreen(phys, log, -1, -1)` — set the addresses without touching the mode;
2. `VsetMode(mode)` — change the mode alone;
3. `pal_black` / VsetRGB(all black, 256) immediately after;
4. hold the black for MODE_VBLS (3-4) VBLs — the TOS settles over several VBLs;
5. set `show_screen` to rewrite the address every frame (TOS 4.04 forgets it).

For the address alone, use `VsetScreen(phys, log, -1, -1)` only. For the mode alone,
use `VsetMode` only. The only time all parameters may appear is when a sacrificial
"hidden" logical screen absorbs the TOS's clear (Velocity's film, `open_scr_dummy`).

**Bug it prevents:** Velocity's white flash, Beast Enhanced's white frame between screens,
Wing Commander's white screen on TOS 4.04.

### Rule 7 — The TOS rewrites its palette every VBL (TOS 4.04)

TOS 4.04's VBL handler restores its own palette (and border colour) each frame. A game
palette written in the VBL queue is overwritten the same VBL by the TOS. This is not
visible under EmuTOS or Hatari.

**How:** the $70 hook (rule 3) must run before the TOS, or the game must rewrite its
palette unconditionally after the TOS's pass. For true colour, write both $ff9800
(colour 0 = border) and $ff8240 (ST palette 0, which the TOS also touches).

**Bug it prevents:** Wing Commander's white border, Velocity's one-frame flash,
Dangerous Racing's noise band.

### Rule 8 — Palette and screen must switch in the same VBL

When transitioning between two pictures with different palettes, the new palette and the
new screen address must arrive at the hardware in the **same VBL**. If the palette is
asked one VBL before the screen (through the pending mechanism), the new screen shows
one frame in the old palette. If the screen switches first, the old screen shows one
frame in the new palette.

**How:** queue both the screen switch and the palette for the same VBL (Beast Enhanced's
pq_* pattern: `pq_state` holds both the target screen and palette; the VBL handler
switches both atomically). Or set the palette pending and vsync, then switch the screen
in the same VBL handler pass.

**Bug it prevents:** Beast Enhanced's ending (one frame in previous palette), pause menu
noise, Viewpoint's stage start in the launch palette.

### Rule 9 — Write palette registers as long words only

The Videl palette registers ($ff9800) must be written as `move.l`, never `move.b` or
`move.w`. Byte writes lose the red channel on a real Falcon; Hatari accepts them fine.

**Bug it prevents:** Viewpoint's missing red in fades.

### Rule 10 — True colour: colour 0 is the border, not a palette entry

In true colour (16-bit) mode, $ff9800 colour 0 is the **border colour** (the frame
around the picture), not a palette entry. Set it explicitly (usually black). When
switching back to 8-bit mode, the 256 Videl registers still hold whatever the
true-colour mode left; black them all before the switch.

**How:** `clr.l $ff9800` for a black border in true colour; `pal_black` before switching
from true colour to 8-bit.

**Bug it prevents:** Velocity's white border on the title, Wing Commander's white border.

### Rule 11 — VGA margins must be cleared

In VGA, the overscan margins (the bands above and below the picture) are drawn by the
Videl in colour 0 and may contain desktop remnants or garbage after a mode change. Clear
them explicitly after every mode change and whenever the border colour changes.

**How:** `clear_margins` / `fill_margins` fills the bands with the current border pixel;
called after VsetMode and after any border colour change, followed by `flush_caches` (68040 /
68060: the zeros must reach memory, not stay in the data cache).

**Bug it prevents:** Velocity's VGA dashes, Dangerous Racing's beige frame and dotted
lines.

### Rule 12 — The desktop palette belongs to falcon.i

The desktop's palette must be saved by falcon.i **before any video change** (desk_pal:
$ff9800 256 longs + $ff8240 16 words), and restored **last** at exit (desk_pal_restore),
after the desktop mode is back. The game never saves "the system palette" itself: in
main, the game's mode is already set, and reading the palette there returns the game's
colours.

**How:** `desk_pal` / `desk_pal_restore` in falcon.i. Never read palette registers in
main to save them. Check by registers in Hatari's debugger before the launch and after
the exit (identical), under EmuTOS AND TOS 4.04.

**Bug it prevents:** Velocity's black desktop windows, every project's exit palette.

---

## Checklist (apply every time)

Run through this checklist every time you write code that:
- writes to $ff9800, $ff8240, palette_addr, pal_buf, or pal_shadow;
- calls VsetScreen, VsetMode, VsetRGB, Setpalette, Setcolor;
- changes the shown screen address ($ff8201/03/0d or VsetScreen);
- draws into the currently visible screen;
- loads data (Fread, Fopen) while a picture is on screen;
- transitions between game states (menu -> game, game -> pause, etc.).

| # | Check | Rule |
|---|-------|------|
| 1 | Is the palette written from a VBL handler (not from main code)? | 1 |
| 2 | Does the VBL handler use fast movem (not move.l/dbra, not VsetRGB)? | 2 |
| 3 | Is the handler hooked at $70, chained before the TOS? | 3 |
| 4 | Is the palette black before any file read or mode change? | 4 |
| 5 | Is the screen cleared to black before the palette arrives (cache pushed on a 68040/060)? | 5 |
| 6 | Does VsetScreen avoid the mode parameter (uses VsetMode separately)? | 6 |
| 7 | After VsetMode, is the palette held black for 3-4 VBLs? | 6, 7 |
| 8 | Is show_screen rewriting the address every frame? | 6 |
| 9 | Do the palette and the screen switch in the same VBL? | 8 |
| 10 | Are palette registers written as long words only? | 9 |
| 11 | In true colour, is $ff9800 colour 0 set for the border? | 10 |
| 12 | Before switching TC -> 8-bit, are all 256 regs blacked? | 10 |
| 13 | After a mode change, are VGA margins cleared (cache pushed on a 68040/060)? | 11 |
| 14 | Is desk_pal saved before any video change and restored last? | 12 |

## Verification procedure

Screenshots and captures are **not reliable** for one-frame palette defects (Hatari at
32 MHz can be thousands of VBLs out of date). Verify by registers:

1. Find the routine's address: `vasm -L` listing + `info basepage` in Hatari's debugger.
2. Set a breakpoint at the routine: `b pc = $addr`.
3. At the breakpoint, step through VBLs: `b VBL = n :trace :once :file f.ini` with f.ini:
   ```
   m $ff8200-$ff820e
   m $ff8264-$ff8268
   m $ff9800-$ff9840
   e VBL
   e a5
   ```
4. At each VBL, check: (a) is the palette black when the screen is not yet the new
   picture? (b) does the palette arrive in the same VBL as the screen address? (c) is
   there any VBL where a non-black palette meets an old or uninitialised screen?
5. Repeat in all 4 configurations: 16 MHz RGB, 16 MHz VGA, 32 MHz + fast RAM RGB,
   32 MHz + fast RAM VGA. And on the TT if it is a target.
6. Test on real hardware: `docs/hardware-tests.md`.

---

## Bug catalog (2026-12, all projects)

### Slow palette writes (noise at top of screen)
- Velocity: c73d14c, e9192a9, defe43b, 263fb1a
- Dangerous Racing: e292f16, faa5b7b
- Beast Enhanced: 96d271e, f82fa68
- LIFT: 836a508 (the original fix, now in palette-vbl module)
- Viewpoint: f660832

### Palette written mid-frame
- Viewpoint: f660832 (fade_to wrote directly to hardware)
- Beast Enhanced: 1a6e912 (apply_pp, daynight, lightning_fx mid-frame)

### White/colour flash at mode changes
- Velocity: 83843b6, f84d79f
- Beast Enhanced: 842e789 (exit flash), d364fa0 (quit to title)
- Beast Falcon: 1c3676f (VsetScreen + TOS palette)

### New palette meets old picture / old palette meets new picture
- Beast Enhanced: fcf4247 (pause menu), ending (one frame in previous colours)
- Beast Falcon: 8ee4db6, cfd99a1
- Viewpoint: f660832, 2017743
- Velocity: e9192a9

### Byte writes to palette (no red)
- Viewpoint: f3546d1

### Desktop palette not restored
- Velocity: 92b6f80 (falcon.i)
- All projects: propagated through falcon.i updates

### True colour / border colour wrong
- Velocity: adc20a0, db948b8
- Wing Commander: 2f933a1, dd11e33, a826d89, b075679
- Dangerous Racing: 58edc43 (VGA borders in beige)

### VGA margins
- Velocity: 7939de3, db948b8
- Dangerous Racing: 58edc43

### Screen cleared but left in the data cache (68040/68060)
- Viewpoint: d6348fb (alloc_margin and clear_margins without `flush_caches`; garbage under
  the picture on a real CT60). Not enough on its own: 4362fed (`screen_settle` after the mode
  change: clear again, push the cache, the address by Setscreen and into the Videl) fixed it.
  Measured on the CT60 (VIDDIAG.TXT): the CT60's TOS 4.04 (2019) ignores the addresses given to
  `VsetScreen(log, phys, 3, mode)` and shows its own screen (top of ST-RAM, $DE8500), cleared on
  200 lines only. The cause is the TOS, not the cache: give the address again after a mode change.

### TOS palette rewrite (TOS 4.04)
- Wing Commander: 45c792d, 4a5b06e (both $ff9800 and $ff8240 needed)
- Velocity: 1169704, defe43b
- Dangerous Racing: faa5b7b

### File reads without blackout
- Beast Enhanced: documented in FRAMEWORK.md (true-colour videos)

### VsetScreen with mode parameter
- Beast Falcon: 1c3676f (white frame)
- Velocity: f84d79f (sacrificial screen)
- Wing Commander: d8d1ae2 (address lost on TOS 4.04)

### STE-specific
- Beast STE: be56d2a (video base address not rewritten in VBL)
- Beast STE: 395177c (desktop mode not saved before AGT changes it)
- Beast STE: 2ecb0a7 (intro loaded during visible frames on 1 MB)
