# Son : lecteur original + imitation de Paula sur le DSP (2026-10-08)

## Choix
La musique de Beast n'est pas en MOD : chaque musique est un fichier qui contient le **lecteur
de David Whittaker** (code 68000), les sequences et les echantillons, charge en `$500`. Les
bruitages passent par le meme lecteur (`$538`). Plutot que de convertir (approximatif), le
portage **execute le lecteur original sur le 68030** et **imite Paula sur le DSP** :

| | role | cout |
|---|---|---|
| 68030 (VBL, `son.i`) | demandes en attente (`$500` morceau, `$538` bruitage, `$51c` arret), tick du lecteur (`$50e`), etat des voix -> DSP | ~1 % (mesure : 37,9 -> 37,5 img/s) |
| DSP (`son.a56`) | 8 voix reechantillonnees a 32780 Hz, volume, boucles, mixage, sortie | 0 pour le 68030 |

## Le lecteur sur le Falcon (`make_assets.py son`)
- Une **banque** par fichier son de l'original : `plaine` (image `$500`-`$1e988` prise dans
  l'etat `welcome` : meme image dans toutes les sauvegardes de la plaine, seules les variables
  changent) et `fin` (ecran de fin, fichier `$386b8` charge en `$500` par `loc_2a190` : autre
  compilation du meme lecteur, autres adresses) -> `son_<banque>.bin`, `son_<banque>_patch.bin`,
  `son_banques.i`. Tout est retrouve dans le code de chaque lecteur : table des commandes
  (`jmp (a3,a2.w)`), instruments (routine au `move.l #$369e99`, dont le drapeau "tables faites"
  est remis a 0 pour qu'elles soient recalculees a la nouvelle adresse), attente active, code
  des bruitages (cible de `$538`).
- `son_banque` (hors interruption) change de lecteur : tick suspendu, DSP en silence (commande
  3), voix et demandes remises a zero, arret du lecteur, echantillons residents recharges.
- Le lecteur est **independant de son adresse** : `lea $500(pc),a3`, donnees relatives a `a3`,
  tables de decalages ; les pointeurs (`$5f4(a3)` = `$af4`, `$16e4(a3)` = `$1be4`...) sont
  calcules a l'initialisation. Seuls les acces au materiel sont corriges au demarrage
  (`son_patch.bin`, 32 corrections verifiees au desassemblage) :
  - `$dff0xx` -> fausse Paula en memoire (`son_paula`), `$bfe001` -> octet factice ;
  - ecritures de DMACON (`move.w dN/#$f,$dff096`) -> `jsr son_dma_*` : comme Paula, une voix
    mise en marche part de l'adresse et de la longueur de ses registres a cet instant ; a la fin
    de l'echantillon, elle reprend les registres actuels (boucle) ;
  - attente active `sub_01760` (DMA de Paula) -> `rts`.
- **Voix separees** (defaut ; `-DSON_SEPARE=0` = comme l'Amiga) : le code des bruitages ecrit
  dans les voix 4-7 (bases `lea $dff0x0` + `$40`, bits de DMACON decales de 4), ne coupe plus la
  voix de la musique (`st.b $b(a4,d7)` -> `nop`) et ne lui rend plus ses registres a la fin
  (`beq` -> `bra` en `$17ea`). Verifie dans l'emulateur 68000 : avec les bruitages, les
  ecritures des voix 0-3 sont identiques a la musique seule (0 tick different sur 1500).
- Morceaux de la plaine : 2 = depart ; 3 = zone 4 (`$311ba`) : **le meme air sans son
  introduction** (listes de sequences decalees d'un cran : `$98c` au lieu de `$98a`...),
  l'original le fait aussi repartir au passage de la limite ; 4 = souterrains (`loc_28d30`,
  niveau du puits, `$382e4` = 1). Ecran de fin : banque `fin`, morceau 0, lance apres le fondu
  d'entree (`$2a2ca`) ; le jeu attend sa fin (`$ad4`) : `son_fini` (le lecteur coupe ses voix
  par `DMACON #$f`, `SON_DMA_FIN`), environ 32 s. Verifie : enveloppes correlees a 0,967 /
  0,993 avec le rendu de `son.py`, meme niveau ; la musique de la plaine repart identique apres
  (0,995).

## Imitation de Paula (`son.a56`)
- Sortie : port serie du DSP (SSI, mode reseau, 2 mots de 16 bits par trame) -> matrice
  (`$ff8930` = `$0091`, `$ff8932` = `$2000`, `$ff8935` = 2 : 32780 Hz). La matrice est reglee
  **avant** de lancer le DSP (il se cale sur les trames). Anneau de 2048 mots (X:`$3800`) vide
  par une interruption rapide ; synchronisation sur la tranche 0 (bit TFS) : le 1er mot
  d'interruption part a droite.
- Chaque tick (VBL), le DSP repond N = trames a produire pour garder ~900 trames d'avance
  (27 ms) : la cadence suit la VBL sans deriver. Le 68030 tient la position fine de chaque voix
  (fraction 24 bits, meme calcul que le DSP) et envoie C = octets a avancer.
- Echantillons des instruments (plaine 77956 octets, fin 70360) **residents** dans le DSP
  (P:`$200`-`$67ff`, 3 octets par mot ; zone de travail en X:`$2800` = P:`$6800`) : le DSP suit
  lui-meme la boucle. Echantillons hors de cette zone (bruitages, 36 Ko) :
  voix **en flux**, le 68030 envoie les C + 1 octets lus pendant le tick, 3 par mot de 24 bits
  (le 1er en haut ; depuis le 2026-10-11, avant 1 par mot) : le DSP en recoit (C + 3) / 3 mots
  (division par multiplication par 1/3) et les redecoupe. Jetpack en tirant : son 1,0 -> 0,7 ms
  par image (393 -> 407 images sur 500 a 50 img/s). Verifie : enveloppes identiques (0,9998-1),
  energie par bande a 0,05 dB pres (intro, jetpack, SONPLAIN ; l'ecart echantillon par
  echantillon entre deux enregistrements vient du calage du DSP sur la VBL).
- Instruments trop grands pour le DSP (78336 octets) : chateau 82860, jetpack 88342, intro
  192820. Seule la plus longue suite d'instruments qui tient est residente (`make_assets.py`,
  `son_banque`) ; les autres instruments passent en flux. (Avant le 2026-10-11 : tout en flux
  pour ces banques. Mesure du tick du lecteur, `-DMESURE` : chateau 4,3 -> 0,6 ms par image,
  jetpack 3,6 -> 1,0 ; plaine et arbre 0,3-0,4. Le flux coute ~1 octet par acces au port hote.)
  Son verifie : enveloppes identiques avant/apres (correlation 0,98-1,000 : chateau, jetpack, intro).
- Voix 0, 3, 4, 7 a gauche ; 1, 2, 5, 6 a droite. Volume Paula (0-64) : 1/2 de l'echelle par
  voix au maximum, comme Paula (2 voix par cote).
- Verifie contre `tools-py/son.py` (lecteur dans machine68k + Paula en Python) : memes hauteurs,
  meme niveau, enveloppes correlees a 0,97 / 0,997 (musique), bruitages echantillonnes
  identiques. Les bruitages "synthetiques" (`$38x`, `loc_0169c`) sont muets dans `son.py`
  (lacune de son rendu) mais joues par le Falcon.

## Bruitages branches dans `beast.s` (macros `BRUIT`, `BRUIT2`)
coup de poing / de pied `$380`/`$381` (`sub_2cb38`) ; coup recu `$383`/`$384` (`sub_2ca1e`) ;
ennemi, obstacle, monstre touche `$385` ; obstacle detruit `$387` ; bonus `$30e` ; saut `$382` ;
pic `$30f` ; piege `$288` ; fosse `$30f` puis `$386` ; mort `$386` (une fois, `$382ba`) ;
torche `$300` ; entrees de l'arbre-maison et du chateau `$389`. (`BRUIT2` : code ou code + 1,
un tick sur deux, la ou l'original tire au hasard.)

## Outils
- `tools/bin/a56` (assembleur DSP56001, source et correctifs Debian, `setup-tools.sh`),
  `tools-py/dsp.py` (`.a56` -> binaire pour `Dsp_ExecProg` + `<nom>_dsp.i`).
- `scripts/sound.sh PROG.PRG [VBL]` : enregistre le son (AVI de Hatari -> WAV, `avi_sound.py`).
- `SONPLAIN.PRG` / `SONPLAI0.PRG` : musique + un bruitage toutes les 2 s (voix separees / comme
  l'Amiga) ; `-DSANS_MUSIQUE=1` : bruitages seuls. `-DSON=0` : jeu sans le son.

## TT030 : mixage par le 68030 (`src/son_tt.i`)

Le TT n'a ni DSP ni matrice : son son DMA (comme le STE) lit en boucle un tampon de la ST-RAM,
8 bits signes stereo, a 6258, 12517, 25033 ou 50066 Hz. Le lecteur original tourne comme sur le
Falcon (`son_tick` : demandes, lecteur, 50 ticks par seconde ; la VBL du TT est a 60 Hz :
`clock50`). A chaque VBL, `tt_son_mixer` fait le travail du DSP :

- position de lecture du DMA (`$ff8909`) ; trames manquantes jusqu'a `TT_AVANCE` (500 trames,
  40 ms) devant elle (si l'ecriture est en retard : repartir devant) ;
- pour chaque voix active : depart (adresse et longueur prises au DMACON, `son_dma`), pas 16.16 =
  `TT_SON_K` / periode (3546895 x 65536 / 12517), volume par table (`tt_vol` : echantillon x
  volume / 64), fin de segment = les registres actuels (comme Paula) ; le calcul est fait par
  morceaux jusqu'a la fin du segment (boucle interne de 5 instructions, sans test de fin) ;
- gauche (voix 0, 3, 4, 7) et droite (1, 2, 5, 6) en mots, ecretes sur 8 bits (`tt_ecret`),
  dans l'anneau (2048 trames).

Cout mesure sous Hatari (TT 32 MHz, plaine) : mixage 0,6 ms par image, plus le lecteur (~0,5 ms).
12517 Hz : compromis (les echantillons de l'Amiga sont souvent a 8-16 kHz) ; 25033 Hz doublerait le
cout du mixage. Changement de banque : anneau a zero, voix arretees (`tt_son_silence`).
