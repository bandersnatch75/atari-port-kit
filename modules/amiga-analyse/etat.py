#!/usr/bin/env python3
"""Extraction d'un etat sauvegarde FS-UAE (.uss) : chip RAM, copperlist active, compteur VBL.

Usage : etat.py fichier.uss nom   -> assets/etat/<nom>.bin (chip RAM) et rendu shots/<nom>*.png
Format : blocs nom(4) taille(4) drapeaux(4) non alignes ; drapeau 1 = taille(4) + zlib.
"""
import os
import re
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(__file__))
ROOT = os.path.join(os.path.dirname(__file__), "..")


def lire(path):
    d = open(path, "rb").read()
    blocs = {}
    for m in re.finditer(rb"(CRAM|CHIP|CIAA|CIAB)", d):
        p = m.start()
        ln, fl = struct.unpack(">II", d[p + 4:p + 12])
        corps = d[p + 12:p + ln]
        if fl & 1:
            corps = zlib.decompress(corps[4:])
        blocs.setdefault(m.group().decode(), corps)
    cop = struct.unpack(">I", blocs["CHIP"][132:136])[0]
    tod = int.from_bytes(blocs["CIAA"][12:15], "little")  # VBL comptees par le TOD du CIA-A
    return blocs["CRAM"], cop, tod


def couleurs(path):
    """Les 32 registres de couleur ($0RGB) de l'etat (bloc AGAC : 256 x RGB 24 bits)."""
    d = open(path, "rb").read()
    p = d.find(b"AGAC")
    corps = d[p + 12:p + 12 + 128]
    rgb = struct.unpack(">32I", corps)
    return [((c >> 12) & 0xF00) | ((c >> 8) & 0xF0) | ((c >> 4) & 0xF) for c in rgb]


if __name__ == "__main__":
    chip, cop, tod = lire(sys.argv[1])
    nom = sys.argv[2]
    open(os.path.join(ROOT, "assets", "etat", f"{nom}.bin"), "wb").write(chip)
    print(f"COP1LC ${cop:05x}  VBL (TOD CIA-A) {tod}")
    import amiga_screen
    out, pf1, pf2, spr = amiga_screen.render(chip, cop, couleurs=couleurs(sys.argv[1]))
    x0, x1 = amiga_screen.FENETRE
    from PIL import Image
    Image.fromarray(out[:, x0:x1]).resize(((x1 - x0) * 2, 400), Image.NEAREST).save(
        os.path.join(ROOT, "shots", f"{nom}.png"))
    Image.fromarray(spr[:, x0:x1]).resize(((x1 - x0) * 2, 400), Image.NEAREST).save(
        os.path.join(ROOT, "shots", f"{nom}_spr.png"))
