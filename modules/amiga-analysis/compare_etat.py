#!/usr/bin/env python3
"""Compares a Falcon capture (scripts/shot.sh, 640x400) with the rendering of an FS-UAE state.

Compares in 4-bit RGB (Amiga), in the window (288 px), sprites excluded and without the 16 top
lines (energy counter): the pixels of the foreground (playfield 1 not zero) and those of the
background (the rest). For each, also looks for the horizontal offset (Falcon - Amiga, in px) that
gives the fewest differences. Writes <capture>_diff.png (differences in red).

Usage: compare_etat.py capture.png state [--dx-max N] [--bas N]
(--bas: lines compared, 184 by default; 200 for the plain)
(state = name in assets/etat: <state>.bin and <state>.uss, or .uss in the FS-UAE folder)
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import amiga_screen  # noqa: E402
import etat  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HAUT = 16  # lines of the energy counter
BAS = 184  # lines shown by the Amiga (DIWSTOP $e4b0)


def main():
    cap, nom = sys.argv[1], sys.argv[2]
    dx_max = int(sys.argv[sys.argv.index("--dx-max") + 1]) if "--dx-max" in sys.argv else 32
    bas = int(sys.argv[sys.argv.index("--bas") + 1]) if "--bas" in sys.argv else BAS
    chip = open(os.path.join(ROOT, "assets", "etat", f"{nom}.bin"), "rb").read()
    uss = os.path.join(ROOT, "assets", "etat", f"{nom}.uss")
    _, cop, _ = etat.lire(uss)
    out, pf1, pf2, spr = amiga_screen.render(chip, cop, couleurs=etat.couleurs(uss))
    x0, x1 = amiga_screen.FENETRE
    am = out[:, x0:x1].astype(int) >> 4                       # (200, 288, 3)
    p1 = (pf1[:, x0:x1] != 0) if pf1.ndim == 2 else pf1[:, x0:x1].any(-1)
    sp = spr[:, x0:x1].any(-1)
    fa = np.array(Image.open(cap).convert("RGB"))[::2, ::2].astype(int) >> 4  # (200, 320, 3)
    ok = ~sp
    ok[:HAUT] = False
    ok[bas:] = False
    W = x1 - x0
    for nomc, masque in (("foreground", ok & p1), ("background", ok & ~p1)):
        res = []
        for dx in range(-dx_max, dx_max + 1):
            lo, hi = max(0, -dx), min(W, 320 - 16 - dx)
            m = masque[:, lo:hi]
            d = (fa[:, 16 + lo + dx:16 + hi + dx] != am[:, lo:hi]).any(-1) & m
            res.append((int(d.sum()) / max(1, int(m.sum())), dx, int(d.sum()), int(m.sum())))
        r0 = next(r for r in res if r[1] == 0)
        best = min(res)
        print(f"{nomc}: {r0[2]} / {r0[3]} pixels different (dx 0); best dx {best[1]}: "
              f"{best[2]} / {best[3]}")
    d = (fa[:, 16:16 + W] != am).any(-1) & ok
    img = (np.array(Image.open(cap).convert("RGB"))[::2, ::2][:, 16:16 + W] // 2).astype(np.uint8)
    img[d] = (255, 0, 0)
    Image.fromarray(img).resize((W * 2, 400), Image.NEAREST).save(cap.replace(".png", "_diff.png"))


if __name__ == "__main__":
    main()
