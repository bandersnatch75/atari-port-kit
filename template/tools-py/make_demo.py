#!/usr/bin/env python3
"""Donnees du programme de demonstration (src/demo.s) : modele d'un convertisseur de donnees.

Ecrit build/data/demo.bin (palette 256 couleurs du Videl + fond 320x200 en 8 plans entrelaces),
le compresse (build/lzb) dans emu/hd/DEMO.DAT et ecrit build/data/demo.i : les constantes
partagees Python / assembleur (decalages, taille du tampon), jamais recopiees a la main.

Usage : make_demo.py   (appele par le Makefile)
"""
import os
import struct
import subprocess

import numpy as np

ROOT = os.path.join(os.path.dirname(__file__), "..")
DATA = os.path.join(ROOT, "build", "data")
HD = os.path.join(ROOT, "emu", "hd")


def palette_videl(rgb):
    """[(r, g, b) 8 bits] x 256 -> 1024 octets : RRRRRRxx GGGGGGxx 00000000 BBBBBBxx."""
    out = bytearray()
    for r, g, b in rgb:
        out += bytes((r & 0xFC, g & 0xFC, 0, b & 0xFC))
    return bytes(out)


def plans8(idx):
    """Indices (h, 320) -> 8 plans entrelaces (8 mots par groupe de 16 px), gros-boutiste."""
    h, w = idx.shape
    g = idx.reshape(h, w // 16, 16).astype(np.uint16)
    poids = (1 << np.arange(15, -1, -1)).astype(np.uint16)
    mots = np.stack([(((g >> p) & 1) * poids).sum(-1) for p in range(8)], -1)
    return mots.astype(">u2").tobytes()  # (toujours .astype(">u2") : voir CLAUDE.md)


def main():
    os.makedirs(DATA, exist_ok=True)
    os.makedirs(HD, exist_ok=True)
    # couleurs 1-199 : degrade ; 255 : blanc (le carre) ; 0 : noir (bords)
    rgb = [(0, 0, 0)] * 256
    for i in range(1, 200):
        t = i / 199
        rgb[i] = (int(255 * t), int(80 + 100 * (1 - t)), int(255 * (1 - t)))
    rgb[255] = (255, 255, 255)
    y, x = np.mgrid[0:200, 0:320]
    idx = 1 + (y + (x >> 3) + ((x >> 5) & 1) * 20) % 199
    idx[:, :16] = 0          # fenetre de 288 px (x 16 a 303), comme FEN_X0 / FEN_LARG
    idx[:, 304:] = 0
    pal = palette_videl(rgb)
    fond = plans8(idx)
    brut = os.path.join(DATA, "demo.bin")
    open(brut, "wb").write(pal + fond)
    dat = os.path.join(HD, "DEMO.DAT")
    subprocess.run([os.path.join(ROOT, "build", "lzb"), brut, dat], check=True)
    d = open(dat, "rb").read()
    magie, u, ecart = struct.unpack(">4sLL", d[:12])
    assert magie == b"LZB1" and u == len(pal) + len(fond)
    taille = max(u, ecart + len(d) - 12)
    taille = (taille + 15) & ~15
    with open(os.path.join(DATA, "demo.i"), "w") as f:
        f.write("; genere par tools-py/make_demo.py : ne pas modifier\n")
        f.write(f"DEMO_TAILLE\tequ\t{taille}\t\t; tampon (decompression sur place)\n")
        f.write(f"DEMO_PAL\tequ\t0\t\t; palette (256 mots longs du Videl)\n")
        f.write(f"DEMO_FOND\tequ\t{len(pal)}\t\t; fond 320x200, 8 plans\n")
        f.write("DEMO_BLANC\tequ\t255\n")


if __name__ == "__main__":
    main()
