#!/usr/bin/env python3
"""Vue brute 1 bit/pixel d'un fichier, pour reperer visuellement sa structure.

Usage : bitview.py fichier sortie.png [largeur_pixels=320] [hauteur_colonne=640]
Les lignes sont reparties en colonnes de `hauteur_colonne` pour garder une image compacte.
"""
import sys

import numpy as np
from PIL import Image


def bitview(data, width=320, col_h=640):
    row = width // 8
    n = len(data) // row
    bits = np.unpackbits(np.frombuffer(data[:n * row], dtype=np.uint8)).reshape(n, width)
    cols = (n + col_h - 1) // col_h
    img = np.full((min(n, col_h), cols * (width + 8)), 128, dtype=np.uint8)
    for c in range(cols):
        part = bits[c * col_h:(c + 1) * col_h]
        img[:len(part), c * (width + 8):c * (width + 8) + width] = (1 - part) * 255
    return Image.fromarray(img)


if __name__ == "__main__":
    w = int(sys.argv[3]) if len(sys.argv) > 3 else 320
    h = int(sys.argv[4]) if len(sys.argv) > 4 else 640
    bitview(open(sys.argv[1], "rb").read(), w, h).save(sys.argv[2])
