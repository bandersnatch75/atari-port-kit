#!/usr/bin/env python3
"""Data file of a level (.DAT, read from the disk by src/paquets.i).

Usage: pack.py NAME output.DAT output.i [--partage name,name] file1.bin file2.bin ...
Format (extended): "BPAK", count n (long word), extended size (long), n offsets (long words,
from the start of the file) in the extended format, then the same in the compact format, then
the files, each aligned on 4 bytes (in the extended format).
Shifted versions (tools-py/decalages.py): missing from the file (compact format: the "holes"
are removed), and a table (file gen_<name> added at the end): long count of blocks to
compute again after the reading, then per block 24 bytes: long start from the start of the package
(extended), words lines, groups, words per group, versions, step, direction, longs gaps between lines
and between versions; long count of holes, then per hole 16 bytes (extended): start, length,
count, step (hole k: start + k x step); long count of touch-ups, then 8 bytes: position
(compact) of a long of a header, its value in the compact format.
The compressed stream (build/lzb, tools-c/lzb.c, header "LZB1", decompressed in place by
paquets.i) is the compact format. 14 MB machine: paquets.i puts the data back in place
(extended format) and computes the versions again; 4 MB: the data stay compact (touch-ups
applied) and the drawing shifts by itself (docs/memoire-4mo.md).
The .i defines PACK_<NAME>_TAILLE (room in the buffer: the larger of the extended
size and of the gap + the compressed stream, rounded to 16), PACK_<NAME>_TAILLE4 (the same, compact), the descriptor pack_<name> (file name, table of
pointers, n) and a pointer dat_<file> per file (filled after the reading). --partage:
files also present in another package, whose pointer is defined by that one (same
data, same constants: the code reaches them the same way in both levels).
"""
import os
import struct
import subprocess
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import decalages  # noqa: E402


def main():
    nom, sortie, inc, *fichiers = sys.argv[1:]
    partages = set()
    if fichiers and fichiers[0] == "--partage":
        partages = set(fichiers[1].split(","))
        fichiers = fichiers[2:]
    noms = [os.path.splitext(os.path.basename(f))[0] for f in fichiers]
    contenus = [open(f, "rb").read() for f in fichiers]
    n_fichiers = len(fichiers) + 1  # (+ the table of the blocks)
    entete = 12 + 8 * n_fichiers
    corps = bytearray()
    debuts, gen, t_abs, r_abs = [], bytearray(), [], []
    n_blocs = 0
    for nom_f, d in zip(noms, contenus):
        debuts.append(entete + len(corps))
        d, blocs = decalages.preparer(nom_f, d)
        for o, lignes, n, W, R, Vs, V, pas, sens in blocs:
            gen += struct.pack(">LHHHHHHLL", debuts[-1] + o, lignes, n, W, V, pas, sens, R, Vs)
        n_blocs += len(blocs)
        if blocs:
            t_abs += [(debuts[-1] + a, b, c, e) for a, b, c, e in decalages.trous(blocs)]
            r_abs += [(debuts[-1] + a, debuts[-1] + b, debuts[-1] + c)
                      for a, b, c in decalages.retouches(nom_f, d)]
        corps += d
        corps += bytes(-len(corps) % 4)
    debuts.append(entete + len(corps))
    # table (gen_<name>): blocks, holes (compact format), touch-ups of the headers (compact format)
    compact = decalages.vers_compact(t_abs)
    gen = struct.pack(">L", n_blocs) + gen
    gen += struct.pack(">L", len(t_abs)) + b"".join(struct.pack(">LLLL", *t) for t in t_abs)
    gen += struct.pack(">L", len(r_abs)) + b"".join(
        struct.pack(">LL", compact(p), compact(x) - compact(o)) for p, x, o in r_abs)
    corps += gen
    noms.append(f"gen_{nom}")
    etendu = bytearray(b"BPAK" + struct.pack(">II", n_fichiers, entete + len(corps)) + b"".join(
        struct.pack(">I", d) for d in debuts) + b"".join(
        struct.pack(">I", compact(d)) for d in debuts) + corps)
    for p, x, o in r_abs:  # (check: the headers do point at those positions)
        assert struct.unpack(">L", etendu[p:p + 4])[0] == x - o
    garde = np.ones(len(etendu), bool)  # compact format: without the holes
    for debut, longueur, nombre, pas in t_abs:
        for k in range(nombre):
            garde[debut + k * pas:debut + k * pas + longueur] = False
    data = np.frombuffer(bytes(etendu), np.uint8)[garde].tobytes()
    if os.environ.get("PACK_ETENDU"):  # (check: the memory expected in 14 MB, in 4 MB)
        open(sortie + ".etendu", "wb").write(etendu)
        compact4 = bytearray(data)
        for p, x, o in r_abs:
            compact4[compact(p):compact(p) + 4] = struct.pack(">L", compact(x) - compact(o))
        open(sortie + ".compact4", "wb").write(compact4)
    for p, x, o in r_abs:  # (check: the touch-ups fall outside the holes)
        assert garde[p]
    brut = sortie + ".brut"
    open(brut, "wb").write(data)
    lzb = os.path.join(os.path.dirname(__file__), "..", "build", "lzb")
    subprocess.run([lzb, brut, sortie], check=True, stdout=subprocess.DEVNULL)
    os.remove(brut)
    z = open(sortie, "rb").read()
    assert z[:4] == b"LZB1"
    u, ecart = struct.unpack(">II", z[4:12])
    assert u == len(data)
    place = (max(len(etendu), ecart + len(z) - 12) + 15) & ~15  # 14 MB: extended format
    place4 = (max(u, ecart + len(z) - 12) + 15) & ~15  # 4 MB: compact
    fichier_tos = os.path.basename(sortie).upper()
    N = nom.upper()
    with open(inc, "w") as f:
        f.write("; generated by tools-py/pack.py - do not edit\n")
        f.write(f"PACK_{N}_TAILLE\tequ\t{place}\n")
        f.write(f"PACK_{N}_TAILLE4\tequ\t{place4}\n")
        f.write("\tsection\tdata\n")
        f.write(f"pack_{nom}:\tdc.l\t.nom,.ptrs\n\tdc.w\t{n_fichiers}\n")
        f.write(f"\tdc.l\t{f'dat_gen_{nom}' if n_blocs else 0}\t; table of the shifted versions\n")
        f.write(f".nom:\tdc.b\t\"{fichier_tos}\",0\n\teven\n")
        f.write(".ptrs:\tdc.l\t" + ",".join(f"dat_{n}" for n in noms) + "\n")
        f.write("\tsection\tbss\n")
        for n in noms:
            if n not in partages:
                f.write(f"dat_{n}:\tds.l\t1\n")
        f.write("\tsection\ttext\n")
    print(f"{fichier_tos}: {len(fichiers)} files, {len(data)} bytes, compressed {len(z)} "
          f"({len(data) / len(z):.1f} x), {n_blocs} blocks of shifted versions, extended {len(etendu)}")


if __name__ == "__main__":
    main()
