#!/usr/bin/env python3
"""Compare une capture du Falcon (scripts/shot.sh, 640x400) au rendu d'un etat FS-UAE.

Compare en RVB 4 bits (Amiga), dans la fenetre (288 px), hors sprites et hors des 16 lignes
du haut (compteur d'energie) : les pixels du premier plan (playfield 1 non nul) et ceux du
fond (le reste). Pour chacun, cherche aussi le decalage horizontal (Falcon - Amiga, en px) qui
donne le moins d'ecarts. Ecrit <capture>_diff.png (ecarts en rouge).

Usage : compare_etat.py capture.png etat [--dx-max N] [--bas N]
(--bas : lignes comparees, 184 par defaut ; 200 pour la plaine)
(etat = nom dans assets/etat : <etat>.bin et <etat>.uss, ou .uss dans le dossier FS-UAE)
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import amiga_screen  # noqa: E402
import etat  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HAUT = 16  # lignes du compteur d'energie
BAS = 184  # lignes affichees par l'Amiga (DIWSTOP $e4b0)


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
    for nomc, masque in (("premier plan", ok & p1), ("fond", ok & ~p1)):
        res = []
        for dx in range(-dx_max, dx_max + 1):
            lo, hi = max(0, -dx), min(W, 320 - 16 - dx)
            m = masque[:, lo:hi]
            d = (fa[:, 16 + lo + dx:16 + hi + dx] != am[:, lo:hi]).any(-1) & m
            res.append((int(d.sum()) / max(1, int(m.sum())), dx, int(d.sum()), int(m.sum())))
        r0 = next(r for r in res if r[1] == 0)
        best = min(res)
        print(f"{nomc} : {r0[2]} / {r0[3]} pixels differents (dx 0) ; meilleur dx {best[1]} : "
              f"{best[2]} / {best[3]}")
    d = (fa[:, 16:16 + W] != am).any(-1) & ok
    img = (np.array(Image.open(cap).convert("RGB"))[::2, ::2][:, 16:16 + W] // 2).astype(np.uint8)
    img[d] = (255, 0, 0)
    Image.fromarray(img).resize((W * 2, 400), Image.NEAREST).save(cap.replace(".png", "_diff.png"))


if __name__ == "__main__":
    main()
