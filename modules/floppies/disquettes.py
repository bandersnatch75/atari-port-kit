#!/usr/bin/env python3
"""Floppy version: the game's files (emu/hd) spread over 3 floppies of 800 KB (80 tracks, 10 sectors,
double sided: read by every STE TOS), .ST images for Hatari and for copying to real floppies.

Distribution (docs/disquettes.md): a loading screen is read from the floppy still in the drive, before
asking for the next one: the entry screens of a level are with the plain (floppy 1), the exit ones with the
level. Each floppy carries a marker BEAST1M.Dn (an empty file) that the game looks for to know which one is in
the drive, and DISQUE.BIN (the message "INSERT DISK n", make_ecrans.py).

Usage: disquettes.py FOLDER[:FOLDER...] IMAGES_FOLDER   -> BEAST1M1.ST, BEAST1M2.ST, BEAST1M3.ST
(each file: from the first folder that has it; the Makefile puts build/disquettes, the compressed program, before emu/hd)
"""
import os
import struct
import sys
import time

COMMUNS = ["DISQUE.BIN"]
DISQUES = {
    1: ["BEAST.PRG",                                                        # program (BEAST1M.PRG compressed)
        "PSY.PCS", "REFL.PCS", "TITRE.PCS", "TABL16.BIN", "SONIN1M.BIN", "SONINTRO.COR",     # intro (painting in 16 colours)
        "TITREL.BIN", "FONDH1M.BIN",                                        # title screen
        "PLAIN1M.BIN", "OBJ1M.BIN", "OBJZ0.BIN", "OBJZ4.BIN", "SONPL1M.BIN", "SONPLAIN.COR",  # plain
        "CHMARAIS.BIN", "CHARBRE.BIN", "CHPUITE.BIN", "CHCHATE.BIN",        # screens: game, entries
        "CRANE.BIN"],                                                       # death (without the end music)
    2: ["SOUTER.OVL", "SOUTR1M.BIN", "SOUTZ0.BIN", "SOUTZ1.BIN", "SOUTZ2.BIN",  # tree and well
        "SONPU1M.BIN", "SONPUITS.COR",
        "CHARBRS.BIN", "CHPUITS.BIN", "CHPUITC.BIN",                        # exit screens
        "JET1M.BIN", "SONJE1M.BIN", "SONJET.COR",                           # jetpack (zones 8-9)
        "CHJETS.BIN"],                                                      # exit of zone 9 (-> zone 10)
    3: ["SOUTER.OVL", "CHAT1M.BIN", "CHATZ0.BIN", "CHATZ1.BIN", "CHATZ2.BIN",  # castle
        "SONCH1M.BIN", "SONCHAT.COR",
        "CHCHATS.BIN", "CHCHATT.BIN",                                       # exit screens
        "PLFIN1M.BIN", "OBJF1M.BIN", "SONPL1M.BIN", "SONPLAIN.COR",         # zone 10
        "FELIC.BIN",                                                        # end of the game
        "CRANE.BIN", "SONFIN.BIN", "SONFIN.COR"],                           # death (with the end music)
}

# geometry: 80 tracks x 2 sides x 10 sectors of 512 bytes; FAT12, 2 sectors per cluster
SECTEUR, SPT, FACES, PISTES = 512, 10, 2, 80
TOTAL = SPT * FACES * PISTES
SPC, RESERVES, NFAT, RACINE = 2, 1, 2, 112
SPF = 3                                     # sectors per FAT (800 clusters x 1.5 bytes)
DEBUT_DONNEES = RESERVES + NFAT * SPF + RACINE * 32 // SECTEUR
CLUSTERS = (TOTAL - DEBUT_DONNEES) // SPC
CLUSTER = SPC * SECTEUR


def secteur_boot(numero):
    """Non-executable boot sector (sum of the words other than $1234) with the BPB of the format."""
    b = bytearray(SECTEUR)
    b[0:2] = b"\x60\x38"
    b[2:8] = b"BEAST1"
    b[8:11] = bytes([0x42, 0x31, numero])   # serial number
    struct.pack_into("<HBHBHHBHHHH", b, 11, SECTEUR, SPC, RESERVES, NFAT, RACINE, TOTAL, 0xF9, SPF, SPT, FACES, 0)
    s = sum(struct.unpack(">256H", b)) & 0xFFFF
    if s == 0x1234:                         # (never executable)
        b[510] ^= 1
    return bytes(b)


def entree_repertoire(nom, cluster, taille, attr=0x20):
    base, _, ext = nom.partition(".")
    t = time.localtime()
    heure = (t.tm_hour << 11) | (t.tm_min << 5) | (t.tm_sec // 2)
    date = ((t.tm_year - 1980) << 9) | (t.tm_mon << 5) | t.tm_mday
    return (base.ljust(8).encode() + ext.ljust(3).encode() + bytes([attr]) + bytes(10)
            + struct.pack("<HHHI", heure, date, cluster, taille))


def image(numero, fichiers, dossier):
    fat = [0xFF9, 0xFFF] + [0] * CLUSTERS
    donnees = bytearray(CLUSTERS * CLUSTER)
    racine = bytearray()
    libre = 2
    for nom in fichiers:
        if nom == f"BEAST1M.D{numero}":
            contenu = b""
        else:
            chemin = next((os.path.join(dd, nom) for dd in dossier.split(":") if os.path.exists(os.path.join(dd, nom))),
                          None)
            if chemin is None:
                raise SystemExit(f"{nom}: not found in {dossier}")
            contenu = open(chemin, "rb").read()
        n = (len(contenu) + CLUSTER - 1) // CLUSTER
        if libre - 2 + n > CLUSTERS:
            raise SystemExit(f"floppy {numero} full: {nom} does not fit")
        premier = libre if n else 0
        for k in range(n):
            c = libre + k
            fat[c] = c + 1 if k < n - 1 else 0xFFF
            o = (c - 2) * CLUSTER
            donnees[o:o + CLUSTER] = contenu[k * CLUSTER:(k + 1) * CLUSTER].ljust(CLUSTER, b"\0")
        libre += n
        racine += entree_repertoire(nom, premier, len(contenu))
    if len(racine) > RACINE * 32:
        raise SystemExit(f"floppy {numero}: too many files")
    f = bytearray()
    for i in range(0, len(fat), 2):        # FAT12: 2 entries in 3 bytes
        a = fat[i]
        b = fat[i + 1] if i + 1 < len(fat) else 0
        f += bytes([a & 0xFF, ((a >> 8) & 0x0F) | ((b & 0x0F) << 4), b >> 4])
    f = bytes(f[:SPF * SECTEUR]).ljust(SPF * SECTEUR, b"\0")
    img = secteur_boot(numero) + f * NFAT + bytes(racine).ljust(RACINE * 32, b"\0") + bytes(donnees)
    assert len(img) == TOTAL * SECTEUR
    return img, (libre - 2) * CLUSTER


def main():
    source, sortie = sys.argv[1:3]
    os.makedirs(sortie, exist_ok=True)
    for n, liste in DISQUES.items():
        fichiers = liste + COMMUNS + [f"BEAST1M.D{n}"]
        img, occupe = image(n, fichiers, source)
        nom = os.path.join(sortie, f"BEAST1M{n}.ST")
        open(nom, "wb").write(img)
        print(f"{os.path.basename(nom)}: {len(fichiers)} files, {occupe // 1024} KB out of {CLUSTERS * CLUSTER // 1024}"
              f" ({(CLUSTERS * CLUSTER - occupe) // 1024} KB free)")


if __name__ == "__main__":
    main()
