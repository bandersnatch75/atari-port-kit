#!/usr/bin/env python3
"""Versions decalees calculees au chargement (taille des fichiers .DAT, docs/optimisation.md).

Les donnees decalees precalculees (objets, ennemis, tuiles, fonds) ont plusieurs versions d'une
meme image, chacune decalee de quelques pixels. pack.py met a zero toutes les versions sauf la
premiere (la compression les reduit a presque rien) et ecrit une table de blocs ; apres la
decompression, src/paquets.i (gen_morceau) les recalcule a partir de la premiere version.

Bloc (descripteur) : debut (octets, depuis le debut du fichier), lignes, groupes par ligne n,
mots par groupe W (plans entrelaces : le mot p du groupe g est le plan p), ecart entre deux
lignes R et entre deux versions Vs (octets), nombre de versions V, pas (pixels entre deux
versions), sens :
- 0 (droite) : version v = version 0 decalee de v x pas pixels vers la droite (pixels a gauche
  du groupe 0 : 0) ;
- 1 (gauche) : version v, groupe g = pixels 16 g + v x pas.. d'une ligne plus longue : calculee
  depuis les groupes g et g + 1 de la version 0, sauf le dernier groupe, garde tel quel.
"""
import struct

import numpy as np

DROITE, GAUCHE = 0, 1
FOND_G = 38  # groupes par ligne des fonds (GROUPES_BANDE, ARBRE_FOND_G de make_assets.py)


def bloc_objet8(d, o):
    """Objet au format objet8 (make_assets.objet8) a l'octet o."""
    h, n = struct.unpack(">HH", d[o:o + 4])
    paires = n & 0x8000
    n &= 0x7FFF
    R = n * 18
    return (o + 4, h, n, 9, R, h * R, 8 if paires else 16, 2 if paires else 1, DROITE)


def blocs_creatures(d):
    """Creatures (make_assets.creatures) : en-tete o_tab, o_offs, o_img (longs), images objet8."""
    o_offs, o_img = struct.unpack(">LL", d[4:12])
    offs = struct.unpack(f">{(o_img - o_offs) // 4}L", d[o_offs:o_img])
    return [bloc_objet8(d, o_img + o) for o in offs]


def blocs_enb(d, p_ent):
    """Images des ennemis du systeme B (eb_images_bin) : entetes (mots largeur w, hauteur h ;
    longs taille d'une version, decalage), 16 versions de h lignes x (w + 1) groupes x 3 plans."""
    o_ent, o_img = struct.unpack(">LL", d[p_ent:p_ent + 8])
    blocs = []
    for k in range((o_img - o_ent) // 12):
        w, h, taille, dec = struct.unpack(">HHLL", d[o_ent + 12 * k:o_ent + 12 * k + 12])
        R = (w + 1) * 6
        assert taille == h * R
        blocs.append((o_img + dec, h, w + 1, 3, R, taille, 16, 1, DROITE))
    return blocs


# Fichiers d'un seul objet8 (dessines par dessiner_objet8) : ecran de titre, ciel et panneaux de
# la plaine
OBJETS8 = ("alogo8", "aarbre8", "arbre_mort8", "dirigeable8", "gros8", "lune8", "message8",
           "ouvre8", "porte8", "welcome8")


def blocs_fichier(nom, d):
    """Blocs d'un fichier de donnees (nom sans extension ni dossier), ou [] (pas de versions)."""
    if nom in ("creatures8", "acreatures8", "ccreatures8"):
        return blocs_creatures(d)
    if nom in OBJETS8:
        return [bloc_objet8(d, 0)]
    if nom == "amenu8":  # longs : decalage de chaque objet8 depuis le debut, puis les objet8
        n = struct.unpack(">L", d[:4])[0] // 4
        return [bloc_objet8(d, o) for o in struct.unpack(f">{n}L", d[:4 * n])]
    if nom == "enb8":
        return blocs_enb(d, 16)
    if nom in ("aenb8", "cenb8"):
        return blocs_enb(d, 4)
    if nom in ("afond8", "cfond8", "cfondA", "cfondB", "jfond8"):  # [version][ligne 184][groupe][5]
        R = FOND_G * 10
        assert len(d) == 16 * 184 * R
        return [(0, 184, FOND_G, 5, R, 184 * R, 16, 1, GAUCHE)]
    if nom == "fond8":  # plaine : [ligne 200][version][groupe][5]
        assert len(d) == 200 * 16 * FOND_G * 10
        return [(0, 200, FOND_G, 5, 16 * FOND_G * 10, FOND_G * 10, 16, 1, GAUCHE)]
    if nom == "mur8":  # [ligne][version][groupe][masque + 8]
        R = 16 * FOND_G * 18
        assert len(d) % R == 0
        return [(0, len(d) // R, FOND_G, 9, R, FOND_G * 18, 16, 1, GAUCHE)]
    if nom in ("tuiles8", "atuiles8", "a2tuiles8", "ctuiles8"):  # [s impair 8][tuile][25][3][3]
        assert len(d) % (8 * 450) == 0
        lignes = len(d) // (8 * 18)
        return [(0, lignes, 3, 3, 18, lignes * 18, 8, 2, DROITE)]
    return []


def _versions(a, bloc):
    """Vue (versions V, lignes, groupes n, mots W) en mots, du tableau de mots a."""
    o, lignes, n, W, R, Vs, V, pas, sens = bloc
    return np.lib.stride_tricks.as_strided(
        a[o // 2:], shape=(V, lignes, n, W), strides=(Vs, R, 2 * W, 2), writeable=True)


def zero(d, blocs):
    """Versions 1.. mises a zero (sauf le dernier groupe de chaque ligne, sens gauche)."""
    a = np.frombuffer(bytearray(d), ">u2").copy()
    for b in blocs:
        v = _versions(a, b)
        if b[8] == DROITE:
            v[1:] = 0
        else:
            v[1:, :, :-1] = 0
    return a.astype(">u2").tobytes()


def generer(d, blocs):
    """Le calcul de paquets.i (gen_morceau), en numpy : versions 1.. depuis la version 0."""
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
    """-> (donnees avec les versions a zero, blocs) ; verifie que le calcul retrouve d."""
    blocs = blocs_fichier(nom, d)
    if not blocs:
        return d, []
    z = zero(d, blocs)
    assert generer(z, blocs) == d, f"{nom} : versions decalees non retrouvees"
    return z, blocs


# --- Format compact (version 4 Mo, docs/memoire-4mo.md) ---
# Les .DAT ne contiennent plus les versions 1.. (trous) : en 14 Mo, paquets.i remet les donnees a
# leur place (etendue) puis recalcule les versions ; en 4 Mo, les donnees restent compactes et le
# dessin decale lui-meme la version 0.

def trous(blocs):
    """Parties des versions 1.. absentes du format compact : (debut, longueur, nombre, pas),
    octets depuis le debut du fichier, croissantes et disjointes (trou k : debut + k x pas).
    Sens gauche : le dernier groupe de chaque ligne de chaque version reste (il ne se calcule
    pas depuis la version 0)."""
    t = []
    for o, lignes, n, W, R, Vs, V, pas, sens in blocs:
        if sens == DROITE:
            assert Vs == lignes * R
            t.append((o + Vs, (V - 1) * Vs, 1, 0))
        elif Vs == lignes * R:  # [version][ligne][groupe]
            for v in range(1, V):
                t.append((o + v * Vs, (n - 1) * W * 2, lignes, R))
        else:  # [ligne][version][groupe]
            assert Vs == n * W * 2 and R == V * Vs
            for ligne in range(lignes):
                t.append((o + ligne * R + Vs, (n - 1) * W * 2, V - 1, Vs))
    return t


def vers_compact(trous_abs):
    """-> fonction : position dans le format etendu -> position dans le format compact."""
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
        assert x >= debuts[i] + longueur, "position dans un trou"
        return x - s
    return f


def retouches(nom, d):
    """Mots longs des en-tetes qui designent une position dans les donnees decalees, a corriger
    pour le format compact : [(position du long dans le fichier, position designee dans le
    fichier, origine de la valeur)] (valeur = position designee - origine)."""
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
