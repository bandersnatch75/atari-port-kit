#!/usr/bin/env python3
"""Fichier de donnees d'un tableau (.DAT, lu depuis le disque par src/paquets.i).

Usage : pack.py NOM sortie.DAT sortie.i [--partage nom,nom] fichier1.bin fichier2.bin ...
Format (etendu) : "BPAK", nombre n (mot long), taille etendue (long), n decalages (mots longs,
depuis le debut du fichier) dans le format etendu, puis les memes dans le format compact, puis
les fichiers, chacun aligne sur 4 octets (dans le format etendu).
Versions decalees (tools-py/decalages.py) : absentes du fichier (format compact : les "trous"
sont retires), et une table (fichier gen_<nom> ajoute a la fin) : long nombre de blocs a
recalculer apres la lecture, puis par bloc 24 octets : long debut depuis le debut du paquet
(etendu), mots lignes, groupes, mots par groupe, versions, pas, sens, longs ecarts entre lignes
et entre versions ; long nombre de trous, puis par trou 16 octets (etendu) : debut, longueur,
nombre, pas (trou k : debut + k x pas) ; long nombre de retouches, puis 8 octets : position
(compacte) d'un long d'en-tete, sa valeur dans le format compact.
Le flux compresse (build/lzb, tools-c/lzb.c, en-tete "LZB1", decompresse sur place par
paquets.i) est le format compact. Machine de 14 Mo : paquets.i remet les donnees a leur place
(format etendu) et recalcule les versions ; 4 Mo : les donnees restent compactes (retouches
appliquees) et le dessin decale lui-meme (docs/memoire-4mo.md).
Le .i definit PACK_<NOM>_TAILLE (place dans le tampon : la plus grande de la taille
etendue et de l'ecart + le flux compresse, arrondie a 16), PACK_<NOM>_TAILLE4 (idem, compact), le descripteur pack_<nom> (nom du fichier, table des
pointeurs, n) et un pointeur dat_<fichier> par fichier (rempli apres la lecture). --partage :
fichiers aussi presents dans un autre paquet, dont le pointeur est defini par celui-ci (meme
donnees, memes constantes : le code y accede de la meme facon dans les deux tableaux).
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
    n_fichiers = len(fichiers) + 1  # (+ la table des blocs)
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
    # table (gen_<nom>) : blocs, trous (format compact), retouches des en-tetes (format compact)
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
    for p, x, o in r_abs:  # (verification : les en-tetes designent bien ces positions)
        assert struct.unpack(">L", etendu[p:p + 4])[0] == x - o
    garde = np.ones(len(etendu), bool)  # format compact : sans les trous
    for debut, longueur, nombre, pas in t_abs:
        for k in range(nombre):
            garde[debut + k * pas:debut + k * pas + longueur] = False
    data = np.frombuffer(bytes(etendu), np.uint8)[garde].tobytes()
    if os.environ.get("PACK_ETENDU"):  # (verification : la memoire attendue en 14 Mo, en 4 Mo)
        open(sortie + ".etendu", "wb").write(etendu)
        compact4 = bytearray(data)
        for p, x, o in r_abs:
            compact4[compact(p):compact(p) + 4] = struct.pack(">L", compact(x) - compact(o))
        open(sortie + ".compact4", "wb").write(compact4)
    for p, x, o in r_abs:  # (verification : les retouches tombent hors des trous)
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
    place = (max(len(etendu), ecart + len(z) - 12) + 15) & ~15  # 14 Mo : format etendu
    place4 = (max(u, ecart + len(z) - 12) + 15) & ~15  # 4 Mo : compact
    fichier_tos = os.path.basename(sortie).upper()
    N = nom.upper()
    with open(inc, "w") as f:
        f.write("; genere par tools-py/pack.py - ne pas modifier\n")
        f.write(f"PACK_{N}_TAILLE\tequ\t{place}\n")
        f.write(f"PACK_{N}_TAILLE4\tequ\t{place4}\n")
        f.write("\tsection\tdata\n")
        f.write(f"pack_{nom}:\tdc.l\t.nom,.ptrs\n\tdc.w\t{n_fichiers}\n")
        f.write(f"\tdc.l\t{f'dat_gen_{nom}' if n_blocs else 0}\t; table des versions decalees\n")
        f.write(f".nom:\tdc.b\t\"{fichier_tos}\",0\n\teven\n")
        f.write(".ptrs:\tdc.l\t" + ",".join(f"dat_{n}" for n in noms) + "\n")
        f.write("\tsection\tbss\n")
        for n in noms:
            if n not in partages:
                f.write(f"dat_{n}:\tds.l\t1\n")
        f.write("\tsection\ttext\n")
    print(f"{fichier_tos} : {len(fichiers)} fichiers, {len(data)} octets, compresse {len(z)} "
          f"({len(data) / len(z):.1f} x), {n_blocs} blocs de versions decalees, etendu {len(etendu)}")


if __name__ == "__main__":
    main()
