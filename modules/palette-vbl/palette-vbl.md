# Palette VBL: safe palette writes on a real Falcon (2026-11)

Tied to: LIFT's reference code (names `pal_set`, `pal_black`, `pal_vbl_on/off`); the routines depend only on `falcon.i` (`palette_addr`, `machine_tt`, `pal_shadow`). The rules are in `framework/palette-safety.md`.

From LIFT (`~/Projets/fractal-falcon`, v0.9.4), and confirmed in Velocity, Dangerous Racing
and Beast Enhanced. The pattern is the same in all four; the reference code below is LIFT's
(the simplest: one include, one staging buffer, one hook).

## The bug

On a standard Falcon030 at 16 MHz, writing 256 colours to the Videl palette registers
(`$ff9800`, 1024 bytes) with a `move.l/dbra` loop takes about 480 us. The VBL blanking
period above the visible picture is about 7 ms in PAL 320x200, but the TOS's own palette
copy (VsetRGB, XBIOS 93) runs from the VBL queue (`$456`), which fires AFTER the $70
chain and the TOS's own housekeeping: by the time it starts, the beam may be less than
480 us from the first visible line. The result is graphic noise (scattered dots, random
lines) at the top of the screen for one frame, every time the palette changes.

**Hatari never shows this**: its Videl is rendered in one block per frame, and the host is
orders of magnitude faster than 16 MHz. The bug is visible only on real hardware.

## The fix

A staging buffer (`pal_buf`, 256 longs in BSS) and a $70 hook (`pal_vbl70`) that copies it
to the hardware registers with fast `movem` (8 registers, 32 bytes per iteration: 32
iterations for 1024 bytes, about 212 us at 16 MHz). The hook chains before the TOS handler
(it pushes the old vector and returns), so it runs first thing in the VBL, well within the
blanking period.

The game never writes `palette_addr` directly on the Falcon. It writes `pal_buf` through
`pal_set`, and sets `pal_pend`; the hook applies it at the next VBL and clears the flag.

The TT is not affected: its palette registers are written by `tt_vbl` (falcon.i) from
`pal_shadow` (= `palette_addr` on the TT), which is already in the $70 chain.

## API

All routines preserve the registers they use (movem save/restore).

- **`pal_vbl_on`**: installs the $70 hook. Call once at the start, before anything writes
  the palette. No-op on the TT.
- **`pal_vbl_off`**: restores the old $70 vector. Call at the end, after the last palette
  write.
- **`pal_set`** (d0.w = first index, d1.w = count, a0 = colours $00RRGGBB): copies into
  `pal_buf` on the Falcon, into `pal_shadow` on the TT. Sets `pal_pend`.
- **`pal_black`**: clears all 256 entries of `pal_buf` (Falcon) or `palette_addr` (TT).
  Sets `pal_pend`.
- **`vsetrgb_s`**: drop-in replacement for VsetRGB (same stack layout: colours .l, count .w,
  index .w); calls `pal_set`.
- **`set_palette`** (a0 = 256 colours): convenience, calls `vsetrgb_s` then `vsync`.

## Lifetime

```
bsr pal_vbl_on          ; once, early (before any palette write)
...
bsr pal_set / pal_black ; as many times as needed
...
bsr pal_vbl_off         ; once, at the end (after the last write, before exit)
```

The hook must be active for the entire game. Do not install it for just one phase (the
opening, one screen): every `pal_set` that happens while the hook is off falls back to
the caller's own write to `palette_addr`, which is the buggy pattern.

## Traps

1. **Exit without `pal_vbl_off`**: the hook reads BSS that may be freed. Every exit path
   (normal, error, Esc) must call `pal_vbl_off` before returning.
2. **Direct writes to `palette_addr` on the Falcon**: they bypass the staging buffer. The
   hook overwrites them at the next VBL if `pal_pend` is set, or they stay but were written
   with the slow loop. Grep for `palette_addr` and replace by `pal_set` or `pal_black`.
3. **VsetRGB (XBIOS 93)**: same problem as a direct write (it goes through the TOS, which
   uses its own slow loop). Replace by `vsetrgb_s` or `pal_set`.
4. **`pal_pend` cleared too early**: the hook clears it after the copy. Code that waits for
   it to be applied can check `pal_pend` (0 = done).
5. **Fast RAM and the DMA sound**: the staging buffer is in BSS (ST-RAM by default with the
   kit's link script). If BSS is in fast RAM, `palette_addr` (the Videl registers) is still
   at `$ff9800`, accessed through the bus: no issue. The DMA sound buffer must stay in
   ST-RAM (unrelated, but often forgotten alongside).
6. **Mode switches**: a `VsetScreen` that changes the video mode resets the Videl palette.
   After it, write the new palette through `pal_set` and it will be applied at the next VBL.
   The one white/black frame of the mode switch itself is unavoidable.

## Reference code (from LIFT, `src/fractal.i`)

```asm
; --- text section ---

; VsetRGB replacement (same stack layout as the XBIOS call)
vsetrgb_s:
    movem.l d0-d2/a0-a2,-(sp)
    move.w  24+4(sp),d0         ; index
    move.w  24+6(sp),d1         ; count
    move.l  24+8(sp),a0         ; colours
    bsr.s   pal_set
    movem.l (sp)+,d0-d2/a0-a2
    rts

; d0.w = first index, d1.w = count, a0 = $00RRGGBB colours
pal_set:
    tst.w   machine_tt
    bne.s   .tt
    lea     pal_buf,a1
    lsl.w   #2,d0
    add.w   d0,a1
    subq.w  #1,d1
    bmi.s   .r
.fc: move.l  (a0)+,(a1)+
    dbra    d1,.fc
    move.w  #1,pal_pend
    rts
.tt: lea     pal_shadow,a1       ; TT: $00RRGGBB -> $RRGG00BB into the shadow
    lsl.w   #2,d0
    add.w   d0,a1
    subq.w  #1,d1
    bmi.s   .r
.c:  move.l  (a0)+,d0
    move.l  d0,d2
    lsl.l   #8,d0
    clr.w   d0
    and.l   #$ff,d2
    or.l    d2,d0
    move.l  d0,(a1)+
    dbra    d1,.c
.r:  rts

; All 256 colours black
pal_black:
    movem.l d0-d1/a0,-(sp)
    tst.w   machine_tt
    bne.s   .tt
    lea     pal_buf,a0
    move.w  #256-1,d0
    moveq   #0,d1
.b:  move.l  d1,(a0)+
    dbra    d0,.b
    move.w  #1,pal_pend
    bra.s   .e
.tt: move.l  palette_addr,a0
    move.w  #256-1,d0
.bt: clr.l   (a0)+
    dbra    d0,.bt
.e:  movem.l (sp)+,d0-d1/a0
    rts

; $70 hook: fast movem copy of pal_buf to the Videl registers
pal_vbl70:
    tst.w   pal_pend
    beq.s   .j
    movem.l d0-d7/a0-a2,-(sp)
    lea     pal_buf,a0
    move.l  palette_addr,a1
    moveq   #256/8-1,d4
.cl: movem.l (a0)+,d0-d3/d5-d7/a2
    movem.l d0-d3/d5-d7/a2,(a1)
    lea     32(a1),a1
    dbra    d4,.cl
    clr.w   pal_pend
    movem.l (sp)+,d0-d7/a0-a2
.j:  move.l  pal_old70,-(sp)
    rts

; Install / remove the $70 hook (Falcon only; no-op on the TT)
pal_vbl_on:
    tst.w   machine_tt
    bne.s   .e
    move.w  sr,-(sp)
    or.w    #$0700,sr
    move.l  $70.w,pal_old70
    move.l  #pal_vbl70,$70.w
    move.w  (sp)+,sr
.e:  rts

pal_vbl_off:
    tst.w   machine_tt
    bne.s   .e
    move.w  sr,-(sp)
    or.w    #$0700,sr
    move.l  pal_old70,$70.w
    move.w  (sp)+,sr
.e:  rts

; --- BSS section ---
pal_buf:    ds.l    256     ; the palette staged for pal_vbl70
pal_pend:   ds.w    1       ; 1 when pal_buf has changed (cleared by pal_vbl70)
pal_old70:  ds.l    1       ; the $70 vector before pal_vbl70
```

## Adapting to a new game

1. Add the routines above to the game's main include (or a new `pal_vbl.i`).
2. Call `pal_vbl_on` at the start (before anything writes the palette).
3. Replace every `move.l (a0)+,(a1)+; dbra` to `palette_addr` by `pal_set` or `pal_black`.
4. Replace every VsetRGB (XBIOS 93) call by `vsetrgb_s`.
5. Call `pal_vbl_off` on every exit path.
6. Grep for `palette_addr` on the Falcon path: any remaining write is a bug.

## Games fixed (2026-11-29)

- **LIFT** (`fractal-falcon`): `src/fractal.i` (pal_set, pal_black, pal_vbl70, the full API),
  `src/opening.i` (opening fades through pal_buf), `src/game.s` (pal_vbl_on/off).
- **Velocity** (`velocity-falcon`): `src/screen8.i` (m8_vbl70, same pattern with m8_pal_out).
- **Dangerous Racing** (`dangerous-falcon`): `src/intro.i` (intro_vbl, chain before + fast movem).
- **Beast Enhanced** (`beast-falcon-enhanced`): `src/sound.i` (sound_vbl), `src/intro.i`
  (palette_vbl, pal8_show).
