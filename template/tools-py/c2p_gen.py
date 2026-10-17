#!/usr/bin/env python3
"""Conversion chunky -> plans entrelaces du Falcon (8 bits), par fusions de registres : genere
build/data/c2p8.i (32 pixels lus en (a0)+ -> 2 groupes de 16 px ecrits en 0-31(a1) ; modifie
d0-d7/a6) et le verifie (mini-interpreteur des instructions utilisees, compare a une conversion
de reference sur des pixels aleatoires).

Fusion (A, B, s, masque) : t = ((A >> s) ^ B) & masque ; B ^= t ; A ^= t << s. Cinq passes
(decalages 16, 8, 4, 2, 1) entre registres dont l'indice differe d'un bit : la sequence ci-dessous
est la seule (recherche exhaustive) qui garde l'ordre des pixels ; le plan p est alors dans le
registre PLAN_DE.index(p). Les 8 valeurs occupent les 8 registres de donnees : une est garee dans
a6, d7 sert de temporaire. Outil de mesure (src/bancmem.s), pas utilise par le jeu.
Usage : c2p_gen.py SORTIE.i"""
import random
import sys

PASSES = [(16, 2), (8, 1), (4, 0), (2, 2), (1, 1)]   # (decalage, bit d'indice) ; A = indice avec le bit
MASQUE = {8: "$00ff00ff", 4: "$0f0f0f0f", 2: "$33333333", 1: "$55555555"}
PLAN_DE = [7, 3, 6, 2, 5, 1, 4, 0]                  # plan contenu par chaque valeur a la fin


def generer():
    lieu = {v: f"d{v}" for v in range(7)}
    lieu[7] = "a6"
    code = ["\tmovem.l\t(a0)+,d0-d6\t\t; 28 pixels", "\tmove.l\t(a0)+,a6\t\t; 4 pixels (gares)"]
    for s, m in PASSES:
        for i in range(8):
            if (i >> m) & 1:
                continue
            A, B = i | (1 << m), i
            for v in (A, B):
                if lieu[v] == "a6":   # la ramener en registre de donnees, a la place d'une autre
                    w = next(x for x in range(8) if x not in (A, B) and lieu[x] != "a6")
                    code.append(f"\texg\t{lieu[w]},a6")
                    lieu[v], lieu[w] = lieu[w], "a6"
            a, b = lieu[A], lieu[B]
            if s == 16:   # t = (A >> 16) ^ B.w, mot haut a 0 : pas de masque, swap pour t << 16
                code += [f"\tmove.l\t{a},d7", "\tclr.w\td7", "\tswap\td7", f"\teor.w\t{b},d7",
                         f"\teor.l\td7,{b}", "\tswap\td7", f"\teor.l\td7,{a}"]
            else:
                code += [f"\tmove.l\t{a},d7", f"\tlsr.l\t#{s},d7", f"\teor.l\t{b},d7",
                         f"\tand.l\t#{MASQUE[s]},d7", f"\teor.l\td7,{b}", f"\tlsl.l\t#{s},d7",
                         f"\teor.l\td7,{a}"]
    for v in range(8):   # la valeur garee : dans d7 (le temporaire est libre)
        if lieu[v] == "a6":
            code.append("\tmove.l\ta6,d7")
            lieu[v] = "d7"
    for v in range(8):   # mot haut -> groupe 0 (pixels 0-15), mot bas -> groupe 1
        p, r = PLAN_DE[v], lieu[v]
        code += [f"\tmove.w\t{r},{16 + 2 * p}(a1)", f"\tswap\t{r}", f"\tmove.w\t{r},{2 * p}(a1)"]
    return code


def executer(code, pixels):
    """Execute le code genere sur 32 pixels -> 32 octets de sortie."""
    M = 0xFFFFFFFF
    R = {f"d{i}": 0 for i in range(8)}
    R["a6"] = 0
    sortie, pos = bytearray(32), 0

    def lire():
        nonlocal pos
        pos += 4
        return int.from_bytes(bytes(pixels[pos - 4:pos]), "big")
    for ligne in code:
        ligne = ligne.split(";")[0].strip()
        op, args = ligne.split(None, 1)
        a = [x.strip() for x in args.split(",")]
        if op == "movem.l":
            for i in range(7):
                R[f"d{i}"] = lire()
        elif op == "move.l":
            R[a[1]] = lire() if a[0] == "(a0)+" else R[a[0]]
        elif op == "exg":
            R[a[0]], R[a[1]] = R[a[1]], R[a[0]]
        elif op == "clr.w":
            R[a[0]] &= 0xFFFF0000
        elif op == "swap":
            R[a[0]] = ((R[a[0]] << 16) | (R[a[0]] >> 16)) & M
        elif op == "eor.w":
            R[a[1]] ^= R[a[0]] & 0xFFFF
        elif op == "eor.l":
            R[a[1]] ^= R[a[0]]
        elif op == "lsr.l":
            R[a[1]] >>= int(a[0][1:])
        elif op == "lsl.l":
            R[a[1]] = (R[a[1]] << int(a[0][1:])) & M
        elif op == "and.l":
            R[a[1]] &= int(a[0][2:], 16)
        elif op == "move.w":
            d = int(a[1].split("(")[0])
            sortie[d:d + 2] = (R[a[0]] & 0xFFFF).to_bytes(2, "big")
        else:
            raise ValueError(ligne)
    return sortie


def reference(pixels):
    sortie = bytearray(32)
    for g in range(2):
        for p in range(8):
            w = 0
            for x in range(16):
                w = (w << 1) | ((pixels[16 * g + x] >> p) & 1)
            sortie[16 * g + 2 * p:16 * g + 2 * p + 2] = w.to_bytes(2, "big")
    return sortie


code = generer()
for _ in range(2000):
    px = [random.randrange(256) for _ in range(32)]
    assert executer(code, px) == reference(px), "c2p genere incorrect"
open(sys.argv[1], "w").write("; c2p8.i - genere par tools-py/c2p_gen.py (ne pas modifier)\n"
                             + "\n".join(code) + "\n")
