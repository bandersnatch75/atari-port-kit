#!/usr/bin/env python3
"""Shifted versions computed at load time (size of the .DAT files, docs/optimisation.md).

The precomputed shifted data (objects, enemies, tiles, backgrounds) have several versions of the
same picture, each shifted by a few pixels. pack.py sets all the versions to zero except the
first (the compression reduces them to almost nothing) and writes a table of blocks; after the
decompression, src/paquets.i (gen_morceau) computes them again from the first version.

Block (descriptor): start (bytes, from the start of the file), lines, groups per line n,
words per group W (interleaved planes: word p of group g is plane p), gap between two
lines R and between two versions Vs (bytes), number of versions V, step (pixels between two
versions), direction:
- 0 (rightward): version v = version 0 shifted by v x step pixels to the right (pixels left
  of group 0: 0);
- 1 (leftward): version v, group g = pixels 16 g + v x step.. of a longer line: computed
  from groups g and g + 1 of version 0, except the last group, kept as it is.
"""
import struct

import numpy as np

DROITE, GAUCHE = 0, 1
FOND_G = 38  # groups per line of the backgrounds (GROUPES_BANDE, ARBRE_FOND_G of make_assets.py)


def bloc_objet8(d, o):
    """Object in the objet8 format (make_assets.objet8) at byte o."""
    h, n = struct.unpack(">HH", d[o:o + 4])
    paires = n & 0x8000
    n &= 0x7FFF
    R = n * 18
    return (o + 4, h, n, 9, R, h * R, 8 if paires else 16, 2 if paires else 1, DROITE)


def blocs_creatures(d):
    """Creatures (make_assets.creatures): header o_tab, o_offs, o_img (longs), objet8 pictures."""
    o_offs, o_img = struct.unpack(">LL", d[4:12])
    offs = struct.unpack(f">{(o_img - o_offs) // 4}L", d[o_offs:o_img])
    return [bloc_objet8(d, o_img + o) for o in offs]


def blocs_enb(d, p_ent):
    """Pictures of the enemies of system B (eb_images_bin): headers (words width w, height h;
    longs size of a version, offset), 16 versions of h lines x (w + 1) groups x 3 planes."""
    o_ent, o_img = struct.unpack(">LL", d[p_ent:p_ent + 8])
    blocs = []
    for k in range((o_img - o_ent) // 12):
        w, h, taille, dec = struct.unpack(">HHLL", d[o_ent + 12 * k:o_ent + 12 * k + 12])
        R = (w + 1) * 6
        assert taille == h * R
        blocs.append((o_img + dec, h, w + 1, 3, R, taille, 16, 1, DROITE))
    return blocs


# Files of a single objet8 (drawn by dessiner_objet8): title screen, sky and signs of
# the plain
OBJETS8 = ("alogo8", "aarbre8", "arbre_mort8", "dirigeable8", "gros8", "lune8", "message8",
           "ouvre8", "porte8", "welcome8")


def blocs_fichier(nom, d):
    """Blocks of a data file (name without extension nor folder), or [] (no versions)."""
    if nom in ("creatures8", "acreatures8", "ccreatures8"):
        return blocs_creatures(d)
    if nom in OBJETS8:
        return [bloc_objet8(d, 0)]
    if nom == "amenu8":  # longs: offset of each objet8 from the start, then the objet8
        n = struct.unpack(">L", d[:4])[0] // 4
        return [bloc_objet8(d, o) for o in struct.unpack(f">{n}L", d[:4 * n])]
    if nom == "enb8":
        return blocs_enb(d, 16)
    if nom in ("aenb8", "cenb8"):
        return blocs_enb(d, 4)
    if nom in ("afond8", "cfond8", "cfondA", "cfondB", "jfond8"):  # [version][line 184][group][5]
        R = FOND_G * 10
        assert len(d) == 16 * 184 * R
        return [(0, 184, FOND_G, 5, R, 184 * R, 16, 1, GAUCHE)]
    if nom == "fond8":  # plain: [line 200][version][group][5]
        assert len(d) == 200 * 16 * FOND_G * 10
        return [(0, 200, FOND_G, 5, 16 * FOND_G * 10, FOND_G * 10, 16, 1, GAUCHE)]
    if nom == "mur8":  # [line][version][group][mask + 8]
        R = 16 * FOND_G * 18
        assert len(d) % R == 0
        return [(0, len(d) // R, FOND_G, 9, R, FOND_G * 18, 16, 1, GAUCHE)]
    if nom in ("tuiles8", "atuiles8", "a2tuiles8", "ctuiles8"):  # [odd s 8][tile][25][3][3]
        assert len(d) % (8 * 450) == 0
        lignes = len(d) // (8 * 18)
        return [(0, lignes, 3, 3, 18, lignes * 18, 8, 2, DROITE)]
    return []


def _versions(a, bloc):
    """View (versions V, lines, groups n, words W) in words, of the word array a."""
    o, lignes, n, W, R, Vs, V, pas, sens = bloc
    return np.lib.stride_tricks.as_strided(
        a[o // 2:], shape=(V, lignes, n, W), strides=(Vs, R, 2 * W, 2), writeable=True)


def zero(d, blocs):
    """Versions 1.. set to zero (except the last group of each line, leftward)."""
    a = np.frombuffer(bytearray(d), ">u2").copy()
    for b in blocs:
        v = _versions(a, b)
        if b[8] == DROITE:
            v[1:] = 0
        else:
            v[1:, :, :-1] = 0
    return a.astype(">u2").tobytes()


def generer(d, blocs):
    """The computation of paquets.i (gen_morceau), in numpy: versions 1.. from version 0."""
    a = np.frombuffer(bytearray(d), ">u2").copy()
    for b in blocs:
        v = _versions(a, b)
        v0 = v[0].astype(np.uint32)
        for k in range(1, b[6]):
            s = k * b[7]
            if b[8] == DROITE:
                prec = np.zeros_like(v0)
                prec[:, 1:] = v0[:, :-1]
                v[k] = ((prec << 16 | v0) >> s) & 0xFFFF
            else:
                v[k, :, :-1] = ((v0[:, :-1] << 16 | v0[:, 1:]) >> (16 - s)) & 0xFFFF
    return a.astype(">u2").tobytes()


def preparer(nom, d):
    """-> (data with the versions at zero, blocks); checks that the computation gives back d."""
    blocs = blocs_fichier(nom, d)
    if not blocs:
        return d, []
    z = zero(d, blocs)
    assert generer(z, blocs) == d, f"{nom}: shifted versions not found again"
    return z, blocs


# --- Compact format (4 MB version, docs/memoire-4mo.md) ---
# The .DAT no longer hold versions 1.. (holes): in 14 MB, paquets.i puts the data back in
# place (extended) then computes the versions again; in 4 MB, the data stay compact and the
# drawing shifts version 0 itself.

def trous(blocs):
    """Parts of versions 1.. missing from the compact format: (start, length, count, step),
    bytes from the start of the file, increasing and disjoint (hole k: start + k x step).
    Leftward: the last group of each line of each version stays (it cannot be computed
    from version 0)."""
    t = []
    for o, lignes, n, W, R, Vs, V, pas, sens in blocs:
        if sens == DROITE:
            assert Vs == lignes * R
            t.append((o + Vs, (V - 1) * Vs, 1, 0))
        elif Vs == lignes * R:  # [version][line][group]
            for v in range(1, V):
                t.append((o + v * Vs, (n - 1) * W * 2, lignes, R))
        else:  # [line][version][group]
            assert Vs == n * W * 2 and R == V * Vs
            for ligne in range(lignes):
                t.append((o + ligne * R + Vs, (n - 1) * W * 2, V - 1, Vs))
    return t


def vers_compact(trous_abs):
    """-> function: position in the extended format -> position in the compact format."""
    import bisect
    debuts, cumul, s = [], [], 0
    for debut, longueur, nombre, pas in trous_abs:
        for k in range(nombre):
            debuts.append(debut + k * pas)
            s += longueur
            cumul.append((longueur, s))

    def f(x):
        i = bisect.bisect_right(debuts, x) - 1
        if i < 0:
            return x
        longueur, s = cumul[i]
        assert x >= debuts[i] + longueur, "position inside a hole"
        return x - s
    return f


def retouches(nom, d):
    """Long words of the headers that point at a position in the shifted data, to fix
    for the compact format: [(position of the long in the file, position pointed at in the
    file, origin of the value)] (value = position pointed at - origin)."""
    r = []
    if nom in ("creatures8", "acreatures8", "ccreatures8"):
        o_offs, o_img = struct.unpack(">LL", d[4:12])
        for p in range(o_offs, o_img, 4):
            (off,) = struct.unpack(">L", d[p:p + 4])
            r.append((p, o_img + off, o_img))
    elif nom == "amenu8":
        n = struct.unpack(">L", d[:4])[0] // 4
        for p in range(0, 4 * n, 4):
            r.append((p, struct.unpack(">L", d[p:p + 4])[0], 0))
    elif nom in ("enb8", "aenb8", "cenb8"):
        p_ent = 16 if nom == "enb8" else 4
        o_ent, o_img = struct.unpack(">LL", d[p_ent:p_ent + 8])
        for k in range((o_img - o_ent) // 12):
            p = o_ent + 12 * k + 8
            (dec,) = struct.unpack(">L", d[p:p + 4])
            r.append((p, o_img + dec, o_img))
    return r
