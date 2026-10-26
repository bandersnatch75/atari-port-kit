# Experience "copper" Falcon (src/copper.s) - 2026-10-05

Question : changer l'adresse video en cours de trame (debut de chaque bande), comme le copper
Amiga, pour obtenir une parallaxe sans copie.

Montage : image virtuelle de 960 px ; bande 0 via l'adresse de base (`$ff8201/03/0d`) a chaque
VBL ; bandes 1-7 via le compteur video (`$ff8205/07/09`) reecrit par une interruption Timer B
(mode comptage d'evenements, toutes les 25 lignes).

## Resultats dans Hatari 2.6.1
| Test | Resultat |
|---|---|
| Adresse de base changee a chaque VBL | **fonctionne** (defilement de toute l'image) |
| Compteur video reecrit en cours de trame (Timer B) | **sans effet** : Hatari rend l'ecran Falcon d'un bloc depuis l'adresse de base |
| `$ff820e` (offset to next line) | **sans effet** sur le rendu |
| `VWRAP` (`$ff8210`) = 960 mots | Hatari affiche **960 px de large** (il prend VWRAP comme largeur affichee ; sur vrai Falcon, la largeur affichee depend de HDB/HDE) |
| Copie 128 Ko en mode 16 bits vs 8 bits (`PLAINEB` / `PLAINEB8`) | **identique (29.4 img/s)** : Hatari ne modelise pas la concurrence Videl/CPU sur le bus |

Pieges materiels rencontres :
- Ecrire l'octet haut ou moyen de l'adresse de base remet l'octet bas (`$ff820d`) a 0 :
  toujours ecrire haut, moyen, **puis** bas.
- Le MFP est en mode fin d'interruption logicielle sous TOS : `bclr #0,$fffffa0f.w` en fin de
  routine Timer B.

## Conclusions
- Les effets "raster" Videl (changement d'adresse par bande) ne sont **pas testables dans Hatari**.
  Ils marchent peut-etre sur vrai Falcon, mais on ne peut pas construire le moteur dessus.
- Le moteur fera donc le rendu **en logiciel** (comme `plaine.s`) ; l'effort portera sur la
  reduction des copies.
- Les mesures de vitesse Hatari sont **optimistes** pour la video true color (pas de vol de bus
  par le Videl) : prevoir de la marge, et verifier sur vrai materiel si possible.

# Experience "rasters de palette" (src/rasterpal.s) - 2026-10-10

Question : la palette du Videl changee en cours de trame (Timer B, toutes les 25 lignes) est-elle
affichee par Hatari ? (piste : 16 couleurs + une palette par bande, comme le copper, pour deux
fois moins d'octets par image que les 256 couleurs du moteur actuel)

Montage : moitie gauche de l'ecran en couleur 1, changee par le Timer B a chaque bande (8
couleurs) ; moitie droite en couleur 2 (temoin). Modes 256 couleurs (`$23`) et 16 couleurs
(`$22`, `-DMODE4=1`). Assemblage : `vasmm68k_mot ... -DMODE4=0|1 -o emu/hd/RASTER0.PRG
src/rasterpal.s`, capture par `scripts/shot.sh`.

Resultat (Hatari 2.6.1) : dans les deux modes, la moitie gauche est **d'une seule couleur, la
derniere de la table** : les interruptions Timer B se declenchent, mais Hatari dessine l'ecran
Falcon d'un bloc avec la palette de la fin de trame. Aucune option de Hatari ne change cela
(`--help` : rien sur le rendu ligne par ligne du Videl). Les rasters (adresse ou palette) ne
sont donc testables que sur un vrai Falcon.
Aussi en mode compatible ST basse sur Falcon (`VsetMode $a2`, palette ST/STE `$ff8240`,
`-DMODEST=1`) : une seule couleur, la derniere. Le manuel de Hatari le confirme : "Hatari Videl
emulation is not complete", "Videl emulation doesn't yet support palette effects". La fidelite
reputee de Hatari (rasters, overscan, synchro au cycle) concerne l'ST/STE (Shifter), pas le
Videl du Falcon, meme dans ses modes compatibles ST.

# Outil de test sur vrai Falcon (src/rastest.s, RASTEST.PRG) - 2026-10-11

Reunit et prolonge les deux experiences ci-dessus pour un vrai Falcon (docs/hardware-tests.md,
section R) : palette par bande, par ligne, 16 couleurs par ligne, adresse par bande (compteur
video), adresse + defilement fin par bande, defilement fin de tout l'ecran (temoin a la VBL).
Constat dans Hatari : avec un defilement fin (`$ff8264`) non nul, l'image part en biais si VWRAP
reste a la largeur de la ligne ; droite si VWRAP est diminue d'un groupe de 16 px (8 mots en 8
bits) : Hatari fait lire au Videl un groupe de plus par ligne. Touche C de l'outil : cette
compensation, a confirmer sur le vrai Videl.
