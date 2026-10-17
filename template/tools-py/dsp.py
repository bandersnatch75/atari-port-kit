#!/usr/bin/env python3
"""Assemble un source DSP56001 (src/*.a56) avec a56 et ecrit le binaire attendu par la fonction
XBIOS Dsp_ExecProg (format "LodToBinary") : pour chaque bloc de mots consecutifs, 3 octets type
de memoire (0 = P, 1 = X, 2 = Y), 3 octets adresse, 3 octets nombre de mots, puis les mots
(3 octets chacun, gros-boutiste).

Ecrit aussi un fichier .i (DSP_<NOM>_MOTS : taille en mots, pour Dsp_ExecProg) et les symboles
exportes du source (lignes ";EXPORT nom") sous la forme DSP_<NOM>_<SYMBOLE> equ adresse.

Usage : dsp.py source.a56 sortie.dsp
"""
import os
import re
import subprocess
import sys

ROOT = os.path.join(os.path.dirname(__file__), "..")
A56 = os.path.join(ROOT, "tools", "bin", "a56")
MEM = {"P": 0, "X": 1, "Y": 2}


def assembler(src):
    """-> (liste de (memoire, adresse, valeur), symboles {nom: adresse})."""
    out = os.path.splitext(src)[0] + ".lod.tmp"
    r = subprocess.run([A56, "-o", out, src], capture_output=True, text=True)
    erreurs = re.search(r"errors=(\d+)", r.stdout)
    if r.returncode or not erreurs or int(erreurs.group(1)):
        lignes = (r.stdout + r.stderr).splitlines()
        sys.stderr.write("\n".join(x for i, x in enumerate(lignes)
                                    if "error" in x or (i and "error" in lignes[i - 1])) + "\n")
        sys.exit("a56 : erreurs d'assemblage")
    mots, syms = [], {}
    for ligne in open(out):
        m = re.match(r"^([PXY]) ([0-9A-F]{4}) ([0-9A-F]{6})$", ligne.strip())
        if m:
            mots.append((m.group(1), int(m.group(2), 16), int(m.group(3), 16)))
        m = re.match(r"^I ([0-9A-F]{6}) (\S+)$", ligne.strip())
        if m:
            syms[m.group(2)] = int(m.group(1), 16)
    os.remove(out)
    return mots, syms


def binaire(mots):
    blocs = []
    for mem, adr, val in mots:
        if blocs and blocs[-1][0] == mem and blocs[-1][1] + len(blocs[-1][2]) == adr:
            blocs[-1][2].append(val)
        else:
            blocs.append((mem, adr, [val]))
    out = bytearray()
    for mem, adr, vals in blocs:
        for v in (MEM[mem], adr, len(vals)) + tuple(vals):
            out += v.to_bytes(3, "big")
    return bytes(out)


def main():
    src, dst = sys.argv[1], sys.argv[2]
    mots, syms = assembler(src)
    data = binaire(mots)
    open(dst, "wb").write(data)
    nom = os.path.splitext(os.path.basename(dst))[0].upper()
    exports = re.findall(r"^;EXPORT\s+(\w+)", open(src).read(), re.M)
    with open(os.path.splitext(dst)[0] + "_dsp.i", "w") as f:
        f.write(f"; genere par tools-py/dsp.py depuis {os.path.basename(src)} - ne pas modifier\n")
        f.write(f"DSP_{nom}_MOTS\tequ\t{len(data) // 3}\n")
        for s in exports:
            f.write(f"DSP_{nom}_{s.upper()}\tequ\t${syms[s]:x}\n")


if __name__ == "__main__":
    main()
