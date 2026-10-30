#!/usr/bin/env python3
"""Rebuilds the Amiga screen (dual playfield, 320x200) from a copy of the chip RAM.

Runs the copper list line by line (plane pointers, BPLCON1, modulos, colours) and
composes the two playfields (playfield 1 in front), then the 8 hardware sprites (in front of everything,
attached pairs in 16 colours). The sprites restarted during the screen by the copper list
(multiplexing) are taken into account.

Usage: amiga_screen.py chip.bin COPPERLIST output_prefix
Writes <prefix>.png (composition), <prefix>_pf1.png, <prefix>_pf2.png and <prefix>_spr.png.
"""
import os
import struct
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import copper  # noqa: E402

W, H, TOP = 320, 200, 0x2C
HPOS_DEBUT = 0x40  # copper horizontal position (colour clocks) of the start of the display (DIWSTRT $..81)
HPOS_FIN = 0xE0    # end of the display (DIWSTOP $..c1)
# Display window of the game (DIWSTRT $2c90 / DIWSTOP $f4b0, written by the CPU at $2a4f2):
# 288 px visible, from position $90 to $1b0. The pictures produced are cropped to it.
FENETRE = (0x90 - 0x81, 0x1B0 - 0x81)


def rgb(w):
    return (((w >> 8) & 15) * 17, ((w >> 4) & 15) * 17, (w & 15) * 17)


def sprite_chain(mem, addr, from_line):
    """List of the (vstart, vstop, hstart, attached, data_address) of a sprite chain."""
    out = []
    for _ in range(64):
        pos, ctl = struct.unpack(">HH", mem[addr:addr + 4])
        if pos == 0 and ctl == 0:
            break
        vstart = (pos >> 8) | ((ctl & 4) << 6)
        vstop = (ctl >> 8) | ((ctl & 2) << 7)
        hstart = ((pos & 0xFF) << 1) | (ctl & 1)
        if vstop <= vstart:
            break
        if vstart >= from_line:
            out.append((vstart, vstop, hstart, bool(ctl & 0x80), addr + 4))
        addr += 4 + (vstop - vstart) * 4
    return out


def sprite_lines(mem, ent):
    """Lines (2 words) of a sprite -> array (h, 16) of values 0..3."""
    vstart, vstop, _, _, a = ent
    h = vstop - vstart
    raw = np.frombuffer(mem[a:a + h * 4], ">u2").reshape(h, 2)
    bits = lambda w: (w[:, None] >> np.arange(15, -1, -1)) & 1  # noqa: E731
    return (bits(raw[:, 0]) | (bits(raw[:, 1]) << 1)).astype(np.uint8)


def sprite_visible(bplcon2, pair, p1, p2):
    """Amiga priority: the sprite pair `pair` is in front of a playfield if pair < PFxP."""
    pf1p, pf2p = bplcon2 & 7, (bplcon2 >> 3) & 7
    if p1 and pair >= pf1p:
        return False
    if p2 and pair >= pf2p:
        return False
    return True


def render_sprites(mem, cop, line_colors, out, spr_img, line_bplcon2=None, pf1=None, pf2=None,
                   seulement=None):
    """Draws the sprites; `seulement` = set of sprite numbers to draw (all if None)."""
    # sprite pointers written by the copper list, with the line where they are set
    line, cur, sets = 0, [0] * 8, []
    for _, kind, a, b in copper.decode(mem, cop):
        if kind == "WAIT":
            line = a
        elif kind == "MOVE" and 0x120 <= a <= 0x13E:
            i = (a - 0x120) // 4
            if a & 2:
                cur[i] = (cur[i] & 0xFFFF0000) | b
                sets.append((i, cur[i], line))
            else:
                cur[i] = (cur[i] & 0xFFFF) | (b << 16)
    ents = {i: [] for i in range(8)}
    for i, addr, l0 in sets:
        ents[i] += sprite_chain(mem, addr, l0)
    pals = np.array([[rgb(c) for c in lc] for lc in line_colors], np.uint8)  # (H, 32, 3)
    render_sprites.alpha = np.zeros((H, W), np.uint8)  # 1 = sprite pixel
    for pair in range(4):
        even, odd = ents[2 * pair], ents[2 * pair + 1]
        attached_odd = {(e[0], e[2]): e for e in odd if e[3]}
        for spr, lst in ((2 * pair, even), (2 * pair + 1, odd)):
            if seulement is not None and spr not in seulement:
                continue
            for e in lst:
                if spr % 2 == 1 and e[3]:
                    continue  # drawn with its even sprite
                px = sprite_lines(mem, e)
                att = attached_odd.get((e[0], e[2])) if spr % 2 == 0 else None
                if att is not None:
                    val = px | (sprite_lines(mem, att)[:len(px)] << 2)
                    first = 16
                else:
                    val = px
                    first = 16 + 4 * pair
                y0, x0 = e[0] - TOP, e[2] - 0x81
                for dy in range(len(val)):
                    y = y0 + dy
                    if not 0 <= y < H:
                        continue
                    cols = pals[y][first:first + 16]
                    for dx in range(16):
                        x = x0 + dx
                        if 0 <= x < W and val[dy, dx]:
                            spr_img[y, x] = cols[val[dy, dx]]
                            render_sprites.alpha[y, x] = 1
                            if line_bplcon2 is None or sprite_visible(
                                    line_bplcon2[y], pair, pf1[y, x], pf2[y, x]):
                                out[y, x] = cols[val[dy, dx]]


def render(mem, cop, mods=(0x2C, 0x28), couleurs=None):
    # Modulos written by the CPU before the copper list (plain: $2a4d2): BPL1MOD, BPL2MOD;
    # colours: those of the registers at the start of the frame (etat.couleurs: the colours the
    # CPU writes outside the copper list, e.g. 9-15 of the background of the underground and the castle)
    regs = {0x108: mods[0], 0x10A: mods[1], 0x102: 0}
    ptr = [0] * 6
    colors = list(couleurs) if couleurs else [0] * 32
    prog = copper.decode(mem, cop)
    pc = 0
    line_colors = []
    line_bplcon2 = []
    pf1 = np.zeros((H, W), np.uint8)
    pf2 = np.zeros((H, W), np.uint8)
    out = np.zeros((H, W, 3), np.uint8)
    for y in range(H):
        vpos = TOP + y
        # apply the instructions up to the WAIT of a later line
        # instructions up to the start of the visible part of the line (WAIT h <= HPOS_DEBUT)
        def step(stop_h):
            nonlocal pc
            while pc < len(prog):
                _, kind, a, b = prog[pc]
                if kind == "END":
                    return
                if kind == "WAIT" and (a > vpos or (a == vpos and b * 2 > stop_h)):
                    return
                if kind == "MOVE":
                    if 0xE0 <= a <= 0xF6:
                        i = (a - 0xE0) // 4
                        if a & 2:
                            ptr[i] = (ptr[i] & 0xFFFF0000) | b
                        else:
                            ptr[i] = (ptr[i] & 0xFFFF) | (b << 16)
                    elif 0x180 <= a <= 0x1BE:
                        colors[(a - 0x180) // 2] = b
                    else:
                        regs[a] = b
                pc += 1

        step(HPOS_DEBUT)
        line = []
        for i in range(6):
            buf = np.frombuffer(mem[ptr[i]:ptr[i] + 42], np.uint8)
            line.append(np.unpackbits(buf))
        # DDFSTRT $38 (20 words, no word ahead): the 1st pixel read shows at $81 + fine
        # shift (BPLCON1), like a sprite at HSTART $81; the first d pixels are empty.
        # (Before 2026-10-07: one word too early, playfields 16 px too far left.)
        line = [np.concatenate([np.zeros(16, np.uint8), b_]) for b_ in line]
        d1, d2 = regs[0x102] & 15, (regs[0x102] >> 4) & 15
        a = sum(line[p][16 - d1:16 - d1 + W].astype(np.uint8) << k for k, p in enumerate((0, 2, 4)))
        b = sum(line[p][16 - d2:16 - d2 + W].astype(np.uint8) << k for k, p in enumerate((1, 3, 5)))
        pf1[y], pf2[y] = a, b
        line_colors.append(list(colors))
        line_bplcon2.append(regs.get(0x104, 0x24))
        # segments: each WAIT of this line in the visible area changes the palette from x on
        x0 = 0
        while True:
            nxt = prog[pc] if pc < len(prog) else None
            split = None
            if nxt and nxt[1] == "WAIT" and nxt[2] == vpos and nxt[3] * 2 < HPOS_FIN:
                split = min(W, max(x0, nxt[3] * 4 - 0x81))  # h (colour clocks) -> screen pixel
            x1 = W if split is None else split
            pal = np.array([rgb(c) for c in colors], np.uint8)
            seg = slice(x0, x1)
            out[y, seg] = np.where((a[seg] > 0)[:, None], pal[a[seg]],
                                   np.where((b[seg] > 0)[:, None], pal[8 + b[seg]], pal[0]))
            if split is None:
                break
            pc += 1
            step(HPOS_FIN - 2)
            x0 = x1
        for i in range(6):
            mod = regs[0x108] if i % 2 == 0 else regs[0x10A]
            mod -= 0x10000 if mod & 0x8000 else 0
            ptr[i] += 40 + mod
        step(0x1FF)  # end of the line (border): apply the rest before the next line
    spr = np.zeros((H, W, 3), np.uint8)
    render_sprites(mem, cop, line_colors, out, spr, line_bplcon2, pf1, pf2)
    render.line_colors = line_colors
    return out, pf1, pf2, spr


def line_palettes(mem, cop, mods=(0x2C, 0x28)):
    """Palette (32 colours $0RGB) visible on each of the 200 lines."""
    render(mem, cop, mods)
    return render.line_colors


if __name__ == "__main__":
    mem = open(sys.argv[1], "rb").read()
    out, pf1, pf2, spr = render(mem, int(sys.argv[2], 0))
    x0, x1 = FENETRE
    out, pf1, pf2, spr = out[:, x0:x1], pf1[:, x0:x1], pf2[:, x0:x1], spr[:, x0:x1]
    w2 = (x1 - x0) * 2
    pre = sys.argv[3]
    Image.fromarray(out).resize((w2, 400), Image.NEAREST).save(pre + ".png")
    gray = np.array([0, 60, 90, 120, 150, 180, 210, 255], np.uint8)
    Image.fromarray(gray[pf1]).resize((w2, 400), Image.NEAREST).save(pre + "_pf1.png")
    Image.fromarray(gray[pf2]).resize((w2, 400), Image.NEAREST).save(pre + "_pf2.png")
    Image.fromarray(spr).resize((w2, 400), Image.NEAREST).save(pre + "_spr.png")
