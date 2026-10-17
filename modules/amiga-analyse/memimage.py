#!/usr/bin/env python3
"""Reconstruit la memoire Amiga (512 Ko chip) au moment ou le loader saute au jeu ($1e986).

Les fichiers de assets/extracted/ sont places dans l'ordre de chargement du loader.
Usage : memimage.py  -> ecrit assets/extracted/mem_jeu.bin
"""
import os

ROOT = os.path.join(os.path.dirname(__file__), "..")
EXTRACTED = os.path.join(ROOT, "assets", "extracted")
MEM_SIZE = 0x80000

# (adresse, fichier) dans l'ordre de chargement
LOAD_ORDER = [
    (0x00008, "boot_0008.bin"),
    (0x68000, "loader_68000.bin"),
    (0x00500, "000500_code_intro.bin"),
    (0x6C780, "06c780_intro_2.bin"),
    (0x763C0, "0763c0_intro_image.bin"),
    (0x6C780, "06c780_intro_4.bin"),
    (0x32000, "032000_brut_128k.bin"),
    (0x1E986, "01e986_jeu_code.bin"),
    (0x27620, "027620_jeu_2.bin"),
    (0x58F00, "058f00_jeu_3.bin"),
]


def build():
    mem = bytearray(MEM_SIZE)
    for addr, fn in LOAD_ORDER:
        data = open(os.path.join(EXTRACTED, fn), "rb").read()
        mem[addr:addr + len(data)] = data
    return mem


def load():
    path = os.path.join(EXTRACTED, "mem_jeu.bin")
    if not os.path.exists(path):
        open(path, "wb").write(build())
    return open(path, "rb").read()


if __name__ == "__main__":
    open(os.path.join(EXTRACTED, "mem_jeu.bin"), "wb").write(build())
    print("assets/extracted/mem_jeu.bin")
