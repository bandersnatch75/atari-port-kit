# Version 4 Mo (2026-10-11)

Objectif (CLAUDE.md, feuille de route) : le jeu sur un Falcon de 4 Mo, sans fichiers a part :
le programme teste la memoire au lancement et choisit la version (`mem4`, paquets.i).

## Budget
Memoire libre sur un Falcon de 4 Mo avec EmuTOS 1.4 (Hatari, `Mxalloc(-1)`) : **3 698 352
octets** (14 Mo : 14 184 112 ; EmuTOS garde ~496 Ko). Besoins fixes : programme ~118 Ko (texte,
donnees, BSS), deux ecrans 8 bits (2 x 65 Ko), ecran de falcon.i (128 Ko), ecran 640x400 de
l'intro et des ecrans de chargement (256 Ko), RESIDENT.DAT ; puis le tampon des tableaux.

Avant : RESIDENT.DAT 1,37 Mo et un tampon de 10 Mo (chateau) : versions decalees precalculees
(16 ou 8 par image) = l'essentiel (plaine 4,85 Mo sur 5,88 ; chateau 8,89 sur 9,98).

| | 14 Mo | 4 Mo |
|---|---|---|
| programme (texte, donnees, BSS) | 0,12 Mo | 0,12 Mo |
| ecrans (falcon.i 8 bits, deux du jeu, 640x400) | 0,45 Mo | 0,45 Mo |
| RESIDENT.DAT (sans la musique de l'intro) | 1,17 Mo | 1,17 Mo |
| tampon des tableaux (le plus grand) | 9,99 Mo (chateau) | 1,46 Mo (arbre) |
| total | 11,7 Mo | **3,20 Mo** (0,49 Mo libres avec EmuTOS) |
Memoire libre d'un vrai Falcon de 4 Mo avec TOS 4.04 : non mesuree (a verifier sur la machine).
Fichiers : 2,69 Mo au total (avant : 3,2 Mo ; les zeros des versions ne sont plus compresses).

## Principe : decaler au dessin
Mesure (src/decaltest.s, fond de 179 lignes x 18 groupes x 5 plans, Hatari) :
| copie | ms |
|---|---|
| version precalculee (dessiner_fond) | 8,20 |
| 68030, decale depuis la version 0, mots precedents dans les registres | 8,40 |
| 68030, mot suivant relu (cache de donnees) | 8,60 |
| Blitter (SKEW, FXSR), HOG / partage | 8,70 / 9,10 |
La memoire est le facteur limitant : le decalage dans un registre (`swap`, `lsl.l`) ne coute
presque rien, le mot voisin relu est dans le cache de donnees. Donc en 4 Mo, seule la version 0
de chaque image est gardee ; le dessin la decale (macros de `src/dessin4.i`).

## Format compact des .DAT (un seul jeu de fichiers)
`tools-py/pack.py` / `decalages.py` : les versions 1.. ne sont plus dans le fichier (les
"trous" sont retires du flux compresse). En-tete "BPAK" : nombre de fichiers, taille etendue,
decalages des fichiers dans le format etendu puis dans le format compact. Table `gen_<nom>` :
blocs a recalculer (comme avant), trous (debut, longueur, nombre, pas), retouches (mots longs des
en-tetes qui designent des donnees decalees : table des creatures, entetes des images du
systeme B, table de amenu8).
- 14 Mo : apres la decompression, `etendre` (paquets.i) remet les donnees a leur place, du
  dernier trou au premier (copie descendante), puis `gen_morceau` recalcule les versions comme
  avant. Memoire identique octet par octet a l'ancien format (`-DDUMP`, 7 paquets).
- 4 Mo : donnees laissees compactes, retouches appliquees (`retoucher`). Sens gauche (fonds,
  mur) : le dernier groupe de chaque ligne des versions 1.. reste dans le fichier (il ne se
  calcule pas depuis la version 0) ; ligne compacte de fond8 = 380 + 15 x 10 octets
  (`FOND8_LIGNE4`), de mur8 = 684 + 15 x 18 (`MUR8_LIGNE4`).
Taille des fichiers : un peu plus petite qu'avant (les zeros des versions ne sont plus a
compresser).

## Routines de dessin (variante `mem4`, rendu identique)
- `dessiner_fond`, `dessiner_mur` (plaine) : sens gauche, `(groupe : groupe suivant) << s`.
- `dessiner_avant_plan`, tuiles de `dessiner_souterrain` : sens droite depuis la version 0
  (decalage 1) ; `AP4`.
- `dessiner_objet8` (creatures, objets de l'ecran de titre...), `dessiner_image_pp` (systeme
  B) : sens droite ; groupe precedent du premier groupe = zeros (`obj_zeros`).
- Fonds des souterrains et du chateau (mode Performance : cfondA/B) : le fond se repete tous
  les 20 groupes (320 px) ; en 4 Mo le groupe de depart est ramene sous 20 (la version 0 n'a pas
  de 39e groupe).

## Cache des objets fixes (4 Mo)
`obj_cache` (beast.s) : un objet dessine deux fois de suite au meme decalage (logo et menu de
l'ecran de titre, lune, panneaux...) est decale une fois dans une copie (64 Ko reserves au
lancement, 8 emplacements), puis dessine comme en 14 Mo. Un objet qui bouge reste decale au
dessin. Cache vide a chaque lecture de paquet. Logo : 9,0 -> 6,8 ms (14 Mo : 7,0). Tuiles vides
du premier plan : pointeur nul, rien a decaler.

## Autres reductions (les deux versions)
- Objets en un seul objet8 dessines par `dessiner_objet8` (`OBJETS8` de decalages.py) : ecran de
  titre (logo, arbre, menu : ATTRACT 0,96 Mo -> 63 Ko en 4 Mo), lune, dirigeables, arbre mort,
  panneaux (WELCOME, porte, message) : plaine 1,07 -> 0,75 Mo, plaine finale 1,71 -> 1,39 Mo.
- Banque son de l'intro (202 Ko) dans INTRO.DAT au lieu de RESIDENT.DAT : son lecteur est corrige
  (`son_corriger`) a son premier usage apres chaque lecture du paquet (`son_paquet_lu`).

## Mesures (mode Quality, 2 ticks par image, `MEM4=1`)
| scenario | 14 Mo | 4 Mo | images a 16 img/s (4 Mo, sur 500) |
|---|---|---|---|
| ecran de titre | 32,7 ms | 36,9 ms | 0 |
| plaine au depart | 21,5 | 29,3 | 0 |
| marche vers la foret | 25,8 | 33,9 | 5 |
| combat | 18,4 | 25,2 | 3 |
| foret dense | 22,3 | 28,8 | 3 |
| arbre, zone 2, chateau | 20-22 | 25-27 | 0 |
| jetpack | 23,7 | 28,2 | 2 |
| plaine finale | - | 28,9 | 2 |
En 14 Mo : aucune image perdue. En 4 Mo, le decalage des tuiles du premier plan coute le plus
(+3,8 ms en marche). Le mode Performance en 4 Mo tournerait surtout a 25 img/s (plaine 25,4 ms
par tick) : non propose.

## Essais sans suite
- Fond par mots longs (deux plans a la fois, masques) : plus lent (fond de la marche 12,7 ->
  15,5 ms : lectures longues mal alignees, code plus gros).
- Fond par le Blitter (SKEW + FXSR, mode HOG, un lancement par ligne et par groupe de plans) :
  plus lent (ecran de titre 14,5 -> 18,4 ms, marche 13,2 -> 16,4) : le cout de chaque lancement
  l'emporte sur le decalage gratuit.

- Ecran de titre 4 Mo, nuages en 4 couleurs (CIEL4.DAT, comme le mode Performance) : plus lent
  (fond 13,3 -> 14,4 ms : peu de lignes du ciel changent a chaque image, et le chemin a part coute
  plus qu'il ne rapporte).

## Ecran de titre et choix de la version
`paquets_init` : version complete si le plus grand bloc libre de ST-RAM suffit pour le tampon,
RESIDENT.DAT, l'ecran de l'intro et une marge (64 Ko), ou si la TT-RAM suffit pour le tampon et
RESIDENT.DAT ; sinon version 4 Mo ; si meme celle-ci ne tient pas : sortie avec un message.
En 4 Mo : mode Quality seulement (le mode Performance tournerait surtout a 25 img/s, voir les
mesures), ligne "GRAPHIC MODE  QUALITY (4 MB)" grisee (image `ATTRACT_MODE4_IMG` de amenu8), le
selecteur reste sur la difficulte, touches 1-2 sans effet.
Ecran de titre en 4 Mo (Quality, 500 images) : 43,2 ms et 369 images a 16 img/s au depart ; cache
des objets fixes (logo, menu) : 39,4 ms, 148 ; sans le grand arbre (decision de Laurent : ECART
a l'original en 4 Mo ; quand il bouge, il est recopie puis redecale : pointes au-dela de 40 ms) :
36,8 ms, **0 image perdue**. Essais ecartes : bandeau noir en haut (-2,8 ms), sans les
dirigeables (-2 ms, Laurent prefere les garder), mur coupe en bas (le mur est garde).

## Correctif trouve en route
`dessiner_energie` : `divu #10,d2` divise les 32 bits de d2, dont le mot haut n'etait pas remis a
zero (depuis le compteur au-dela de 19) : chiffre des unites aberrant selon le contenu du
registre (affichage parasite de l'energie dans les souterrains ; erreur de bus quand l'adresse
calculee tombait hors de la memoire, revele par le decalage des donnees).
