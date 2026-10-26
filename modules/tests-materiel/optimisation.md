# Optimisation vers 50 images/s (branche optim-50, 2026-10-09)

## Constats (mesures Hatari, scripts/bench50.sh : un tick par image)
- **La memoire est le facteur limitant**, pas les instructions : copier 36000 octets coute
  9 ms (`move.l` ou `movem.l`, pareil), les ecrire 4,5 ms, un calcul equivalent sans memoire
  0,3 ms. Environ 0,13 us par octet lu ou ecrit : une image de 20 ms = ~155 Ko de trafic.
  Il faut donc **lire et ecrire moins d'octets** ; derouler les boucles ne sert a rien.
- Le **cache d'instructions** (256 octets) compte : une copie deroulee trop longue (`rept 18`
  en double) relit son code en memoire (fond 8,3 -> 11 ms) ; des boucles courtes y tiennent.
- Le **cache de donnees** aide les lectures repetees (tuile vide relue a chaque colonne) : en
  foret, chaque colonne lit une tuile differente.
- Avec deux ecrans alternes, chacun a deux ticks de retard : un tick par image ne reduit pas
  le nombre de lignes du fond qui changent (37,7 -> 38,9 images/s seulement).
- Pire cas : la **foret dense** (`-DCAM_DEPART=576`), aucune tuile vide au premier plan
  (78 % de tuiles vides en moyenne sur la carte).

## Resultats (images/s, plaine au depart / foret)
| etape | plaine | foret |
|---|---|---|
| depart | 38,9 | 38,9 |
| A : premier plan, OU dans les registres (l'ecran n'est ecrit qu'une fois) | 45,5 | 39,3 |
| C : mur fusionne avec le fond (lit le fond dans fond8, pas dans l'ecran) | 47,6 | 41,3 |
| B : fond en 3 plans sur les lignes a plans 3-4 constants (couleurs en blocs de 8) | 48,8 | 42,3 |
| D : premier plan, cases deja nulles non reecrites (marquage par les objets) | 53,9 | 41,4 |
| F : lune et dirigeables non dessines en foret dense (16-138 pixels perdus ; `-DCIEL_FORET=0`) | 53,7 | 47,9 |
| G : `dessiner_fixe` (heros, energie) en boucle : son code tient dans le cache d'instructions | 54,6 | 48,8 |

Chaque etape donne un rendu identique au pixel pres (scripts/freeze.sh + tools-py/compare_png.py,
plus 15 captures de combat comparees a la version d'avant les optimisations).
Essais sans gain (annules) : mode de `dessiner_objet8` dans un registre (le dessin des objets
est limite par ses acces memoire) ; marques par groupe (lune, energie) au lieu de lignes entieres pour B (le cout
des tests par groupe annule le gain).

## Profil restant (foret, ms par image) et pistes
fond 7,0 ; premier plan 8,5 ; mur 2,3 ; heros 0,9 ; energie 1,1 ; son ~0,3 (ciel : 0 en foret
dense, ses objets y coutaient ~6 images/s : leur dessin, la copie complete des lignes 14-69 et
le marquage des cases du premier plan).
- **Fond cache par le premier plan** (essaye le 2026-10-09, abandonne) : en foret 56 % des
  groupes du fond sont entierement caches ligne par ligne (43 % par tranches de 5 lignes, 25 % par
  rangees de tuiles). Essai : table d'opacite des tuiles par tranche de 5 lignes, couverture
  calculee par le premier plan (dessine avant le fond), groupes caches sautes et suivis par ecran
  (perimes recopies quand ils redeviennent visibles). Rendu identique, mais plus lent (foret
  41,4 -> 38,3 images/s) : les lignes 0-69 (energie, lune, dirigeables) et celles du heros sont
  "a redessiner" a chaque image et doivent etre copiees entieres (des restes d'objet se
  verraient sous les tuiles), et le code du fond ne tient plus dans le cache d'instructions.
- Ciel (lune, dirigeables) et energie : redessines a chaque image car les lignes du ciel
  changent a chaque tick.
- Reserve : Hatari ne simule pas le vol de bus par la video et la vitesse exacte de la ST-RAM ;
  le vrai Falcon sera probablement plus lent. Une mesure sur une vraie machine dira la marge.

## Outils
- `scripts/bench50.sh` : mesure a 50 images/s (plaine et foret) ; `-DBENCH=2`.
- `scripts/freeze.sh [dossier]` : 12 captures de reference (`-DFIGE=n` : un tick par image puis
  image figee) ; `tools-py/compare_png.py ref autre` (comparaison en RVB : les index de couleur
  peuvent changer).

## Mesure en jeu (2026-10-10, jeu complet)
`scripts/bench50.sh` ne mesure que la plaine, sans les objets ajoutes depuis (porte, monstre,
ennemis...). `scripts/mesure50.sh` mesure dans la boucle de jeu reelle de chaque niveau
(`-DMESURE=n`) : nombre d'images a 50 / 25 img/s, travail moyen par image (ticks + rendu, horloge
200 Hz en moyenne) et profil par routine. Le jeu est deja adaptatif (autant de ticks que de VBL
ecoulees) : il passe a 50 img/s des que le travail tient dans 20 ms.

| niveau | img/s | travail (ms) | postes principaux (ms) |
|---|---|---|---|
| plaine (depart) | 25,1 | 22,9 | fond 7,8 ; ciel 4,4 ; premier plan 3,1 ; mur 2,2 ; energie 1,6 ; monstre 1,1 |
| plaine (combat, statue) | 39,9 | 18,7 | fond 6,4 ; ciel 3,5 ; mur 2,3 ; premier plan 1,7 |
| foret dense | 28,0 | 22,1 | premier plan 8,2 ; fond 6,3 ; mur 2,5 |
| arbre-maison | 25,0 | 23,4 | souterrain 19,1 ; heros 1,5 ; tick 1,4 |
| souterrain du puits (zone 2) | 25,0 | 24,2 | souterrain 18,8 ; heros 2,5 |
| chateau | 25,0 | 27,1 | souterrain 21,8 ; energie 2,4 |
| jetpack | 25,0 | 25,5 | souterrain 19,4 ; tick 2,1 |
| plaine finale | 27,5 | 22,4 | fond 7,6 ; ciel 4,5 ; premier plan 3,7 |
| puits (descente) | 50 | 14,1 | souterrain 8,8 (fond noir) |

(Travail a 25 img/s : 2 ticks de logique par image ; a 50 img/s, un seul.)
Souterrains avec un fond (arbre, chateau, jetpack) : `dessiner_souterrain` ecrit tout l'ecran
deux fois (tuiles en plans 5-7, puis plans 0-4 = fond combine avec la couleur de la bande sous
les pixels opaques des tuiles, masque relu dans l'ecran) : ~150 Ko de trafic par image.

## Plaine : etapes du 2026-10-10 (mesure en jeu, un tick par image : `MESURE_OPT=-DMESURE_1T`)
`-DMESURE_1T` force un tick par image : le travail d'une image a 50 img/s (a 25 img/s, deux
ticks par image font plus de lignes a redessiner). Travail moyen par image (ms) :

| etape | plaine (1) | combat | foret | finale | marche (2) |
|---|---|---|---|---|---|
| depart | 21,4 | 18,9 | 21,0 | 21,2 | - |
| H : groupes transparents sautes (objets, heros, energie : ecran ni lu ni ecrit) | 19,0 | 17,4 | 20,1 | - | - |
| I : groupes salis par ligne et par ecran (`invalider_g`) au lieu de lignes entieres | 18,7 | 14,8 | - | - | - |
| J : mur, groupes opaques (fond non lu) ou transparents (mur non lu) | 18,2 | 14,2 | 19,6 | 18,0 | 22,5 |
| K : objets, heros, energie, mur : 2 plans par instruction (mots longs), drapeaux en registre | 17,2 | 13,7 | - | - | 22,0 |

(1) AUTOTEST=1 : 75 % de marche. (2) AUTOTEST=4 : gauche en permanence (vers la foret), le pire
cas : fond 7,4, premier plan 7,3, ciel 1,6, arbre mort 1,2, mur 1,8, energie 1,0.
I : chaque objet (`dessiner_objet8`, `dessiner_fixe`, `dessiner_derriere`) ajoute sa plage de
groupes a la ligne (`sales1/2`, a SALE octets de `derniers1/2`) ; `dessiner_fond` ne recopie que
ces groupes (5 plans) si le decalage n'a pas change, sinon la ligne en 3 plans (fond3) plus les
plans 3-4 des groupes salis. Le ciel n'invalide plus les lignes 14-69 en bloc.
Rendu identique a chaque etape : `scripts/freeze.sh` (54 captures : plaine, foret, zone 4, combat,
plaine finale, arbre, zone 2, chateau, jetpack ; `SRC=dossier` pour la version de reference).
Essai sans suite : periode horizontale des lignes du fond (2 lignes unies sur 200).
Essai sans suite (2026-10-10) : objets derriere le premier plan non dessines la ou des tuiles
entierement opaques les recouvrent (table par tuile, couverture par rangee et groupe). Plus lent
(combat 14,2 -> 16,4 ms) : 4 seulement des 101 tuiles des rangees du ciel sont opaques (feuillage
a trous), la lune n'est entierement cachee que dans 0,1 % des positions, toutes deja en foret
dense (`cielforet`) ; les tests ajoutes coutent sans rien sauter. Lecon : le nombre d'instructions
compte aussi (une instruction ~ 2 octets lus), d'ou l'etape K.

## Cadence, barre de mesure et essais d'ecarts a l'original (2026-10-10)
- Constat (Laurent) : rendu autour de 18-22 ms -> le jeu alterne 1 et 2 VBL par image, tres
  saccade. Avant les optimisations (~23 ms), il etait a 25 img/s reguliers.
- `afficher_cadence` (boucles de jeu) : par defaut **libre** (`CADENCE=3`, chaque image affichee
  des qu'elle est prete), garde pour comprendre ce qui se passe. `-DCADENCE=0` : 25/50 tenus avec
  hysteresis (Timer A du MFP pour chronometrer) ; regle trop prudente (le travail mesure a 25
  img/s, 2 ticks par image, surestime celui d'une image a 50) : reste a 25. A revoir : monter a 50
  des que la marge existe, redescendre a la premiere image ratee, attendre de plus en plus avant
  de reessayer. (Attente sur `_vbclock`, pas `Vsync` : appele juste avant la VBL, il attend la
  suivante -> images a 3 VBL.)
- `-DBARRE=1` : barre du travail de l'image en haut (288 px = 20,8 ms), reperes noirs a 5, 10,
  15 ms et 20 ms (plus long). Coherente avec la fluidite observee (Laurent).
- Ecarts essayes (mesure a un tick par image : plaine / marche vers la foret / combat, ms) :
  | essai | plaine | marche | combat | verdict |
  |---|---|---|---|---|
  | reference | 17,8 | 21,8 | 14,4 | |
  | bandes lentes (1/2 et moins) a 25 Hz, pas de 2 px | 15,9 | 19,7 | 13,4 | rejete : saccade, "horrible" |
  | fenetre de 256 px | 18,1 | 21,7 | 14,2 | retire : bords a effacer en plus, rien gagne |
  | sans dirigeables (`-DDIRIGEABLES=0`) | 16,5 | 21,9 | 12,5 | garde en option, a decider |
  | bandeau noir de 22 lignes en haut (`-DBANDEAU=22`) | 15,3 | 18,9 | 12,4 | option a creuser (Laurent : nettement plus fluide, rendu acceptable sans etre ideal) |
- Potentiel mesure sur les donnees : fond cache par le premier plan opaque en foret 44 % par
  ligne, 28 % par 5 lignes, 11 % par rangee (ailleurs <= 4 %) : au mieux ~1 ms net, pas tente.
  Seuil "foret dense" du ciel releve : +9 colonnes a 3000 (lune perdue <= 117 px), negligeable.
- `-DBANDEAU=n` (n < 25) : lignes 0 a n - 1 de la plaine = bandeau noir fixe ; fond et premier
  plan dessines a partir de la ligne n (rangee 0 du premier plan : `ap_l0`/`ap_n0`), objets et
  ennemis coupes a n (`obj_saut`, `eb_haut`), energie redessinee seulement quand elle change
  dans cet ecran (`hud_signature`, par ecran), barre de mesure sur le bandeau (lignes 16-21).
  Variable `bandeau` : n dans la boucle de la plaine, 0 dans les souterrains et l'attract mode.
  Plaine : 495 images sur 500 a 50 img/s (contre 413) ; marche vers la foret : 279 (contre 41).

## Pistes laterales examinees (2026-10-10)
- **Blitter** (`src/blittest.s`, sortie console : Hatari `--conout 2`) : copie d'un fond de 179
  lignes x 18 groupes (comme `dessiner_fond`), ms par fond :
  | copie | 68030 | Blitter HOG | Blitter partage |
  |---|---|---|---|
  | 5 plans | 8,2 | 8,4 | 8,8 |
  | 3 plans | 5,7 | 5,2 | 5,4 |
  Pas de gain : CPU et Blitter attendent la ST-RAM au meme rythme (la memoire est le facteur
  limitant). Vitesse du Blitter du Falcon dans Hatari non verifiee sur vrai materiel.
- **Rasters** : invisibles dans Hatari sur Falcon (docs/experience-copper.md). Et ils ne
  reduiraient le cout qu'en passant a 16 couleurs (4 plans) avec une palette par bande, contre
  31 couleurs par ligne sur l'Amiga (playfields + sprites) : perte de couleurs.
- **Memoire** (configuration 14 Mo) : programme 1,9 Mo + tampon des tableaux 10,3 Mo (plaine +
  attract mode ; chateau 10 Mo) + ecrans et systeme ~0,6 Mo : ~1,2 Mo libre. Plus gros fichiers :
  creatures de la plaine 3,1 Mo, tuiles 2,3 Mo, fond 1,9 Mo, ennemis 1,2 Mo ; chateau :
  creatures 4,8 Mo. De nouveaux precalculs n'allegeraient pas l'ecriture de l'ecran (~64 Ko par
  image), qui fait l'essentiel du cout.
- **DSP** : la musique (8 voix a 32,8 kHz) en laisse du calcul libre (estimation, non mesure),
  mais sa memoire est presque pleine (echantillons residents ~78 Ko) et il n'a aucun acces a
  l'ecran ni a la ST-RAM : le 68030 devrait lire chaque mot au port hote puis l'ecrire. Pas
  utile pour le rendu.

## Deux modes : Quality et Performance (2026-10-10, decision de Laurent)
Choix sur l'ecran de titre (menu sous le logo). Quality : identique a l'Amiga, 25 img/s fixes
(plus de saccades). Performance : vise 50 img/s, affichage a la frequence reelle ; ecarts a
l'original : bandeau noir fixe en haut de la plaine (22 lignes ; energie redessinee seulement
quand elle change), sans dirigeables, nuages en 4 couleurs par ligne (le ciel + 3 gris de la moitie
du bloc des gris ou il est : 2 plans a copier au lieu de 3 ; un gris de nuage ne devient jamais
du ciel, sinon les nuages semblent moins remplir le ciel ; repartition des 6 gris qui deforme le
moins). Le bloc des gris de la palette est reordonne en consequence dans les deux modes (sans
effet sur le rendu Quality). Plaine finale (zone 10) : bandeau et pas de dirigeables, nuages
d'origine (autres couleurs).
Mesures (un tick par image, ms) :
| scenario | Quality | Performance |
|---|---|---|
| plaine (75 % de marche) | 18,3 | 14,0 (499/500 images a 50) |
| combat | 14,3 | 10,6 (500/500) |
| foret dense | 20,5 | 16,4 (471/500) |
| marche continue vers la foret | 23,4 | 18,7 (280/500) |
Piege : la copie a 2 plans placee dans la boucle generale de `dessiner_fond` (meme hors du
chemin courant) la faisait deborder du cache d'instructions : fond 6,9 -> 9,2 ms. D'ou la boucle
`.ciel` a part, parcourue avant la boucle generale.
Ecran de titre (attract.i) : ancien titre defilant (2 pages de 336 px, recopie a chaque image et
fond entierement redessine dessous) : 24 img/s irreguliers (27 images sur 300 a 3 VBL), 32 ms ;
logo BEAST seul reduit a 75 % : 25 img/s reguliers, 28 ms. Sans le titre, les objets "derriere le
premier plan" laissaient des plans 5-7 (lune verte) : passage du premier plan avec la carte
effacee (`ap_efface`), qui ne reecrit que les cases marquees.
Essai ecarte (Laurent prefere le decor qui defile, 25 img/s reguliers) : ecran de titre a decor
immobile, compose une fois dans un ecran cache (64 Ko) ; a chaque image, la place des objets
mobiles recopiee depuis ce decor puis les objets redessines : 1000 images sur 1000 a 50 img/s,
4,4 ms (contre 25,6 a un tick par image avec le defilement).

## Souterrains (2026-10-10)
Un tick par image (`MESURE_OPT="-DMESURE_1T -DMODE_PERF=1"`, `-DMESURE_1T` aussi dans la boucle
des souterrains), travail par image (ms) :
| niveau | depart | groupes pleins/vides | + bandeau (Performance) |
|---|---|---|---|
| arbre | 22,5 | 20,5 | 17,3 (478/500 a 50 img/s) |
| zone 2 | 22,6 | 20,5 | 18,2 (257/278) |
| chateau | 25,2 | 23,7 | 20,8 (25/293) |
| jetpack | 22,8 | 22,1 | 18,9 (371/500) |
- Passe du fond de `dessiner_souterrain` : groupe entierement couvert par les tuiles -> couleur de
  la bande directement (fond non lu) ; groupe sans tuile -> fond copie tel quel (sans calcul).
  Rendu identique (les deux modes).
- Mode Performance : bandeau comme dans la plaine (lignes 0-21), decor rendu a partir de la ligne
  22 ; monstre de la zone 2 et explosion du gardien coupes au bandeau ; pendant l'effet du
  teleporteur (ecran decale), bandeau suspendu puis remis au noir (`s_bandeau_net`) ;
  debordement de la 1re ligne de tuiles dans le groupe 19 de la ligne 21 efface.
- Tuiles vides (`s_vides`, recalculee quand le jeu de tuiles change ; 49-98 % des cases des
  cartes) : pointeur nul, rien a lire, zeros ecrits. Arbre 17,0 ms (480/500), zone 2 16,6
  (267/278), chateau 20,0 (81/293), jetpack 18,5 (418/500). Rendu identique.
- Essai sans suite : passe unique (tuiles et fond combines dans les registres, l'ecran n'est
  plus relu ; objets du premier plan : rectangles notes puis fond recalcule dessous). Plus lent :
  rendu de l'arbre 15,1 -> 17,6 ms, chateau 15,3 -> 20,9 (sans les corrections sous les objets :
  16,9 et 20,2). La boucle par ligne (358 octets) deborde du cache d'instructions et la boucle
  par groupe (etat A/B, raccourcis) coute plus que la relecture de l'ecran economisee.
- Pistes de palette (bande dans les plans 3-4, ou une copie des 7 couleurs du fond par bande) :
  bloquees, le heros et l'energie occupent 42 index (16 couleurs b entierement libres, il en
  faudrait 21-24) ; une copie du heros aux index des souterrains couterait ~1,4 Mo (le chateau
  depasserait les 14 Mo). A revoir apres la reduction de la memoire.

## Taille memoire (2026-10-10)
Le tampon des tableaux (paquets.i) fait la taille du plus grand besoin. Donnees precalculees en
16 decalages fins : on ne garde que ceux qui servent (rendu identique, 54 captures).
- Tuiles du premier plan (plaine, zone 10) : la camera du premier plan avance de 2 px depuis une
  position impaire (AP_RECALAGE) : 8 versions (s impair, rang s >> 1), comme sous terre.
- Fond, mur et masque du ciel de la plaine : 38 groupes par ligne et par decalage au lieu de 59
  (decalage o au groupe o >> 4, plus les 18 visibles ; GROUPES_BANDE).
- Creatures (`dessiner_monstre`, boule, projectile, gouttes : x = 2 x ... a l'ecran, toujours
  pair) : 8 versions (s pair) ; `objet8(..., paires=True)`, bit 15 du nombre de groupes de
  l'en-tete, `dessiner_objet8` prend la version s >> 1.
| paquet | avant | apres |
|---|---|---|
| PLAINE.DAT (+ ATTRACT 0,73) | 9,43 Mo | 5,88 Mo |
| CHATEAU.DAT | 10,48 Mo | 8,10 Mo |
| ARBRE.DAT | 7,27 Mo | 5,93 Mo |
| FINALE.DAT | 7,93 Mo | 5,46 Mo |
| CIEL4.DAT | 0,92 Mo | 0,59 Mo |
Pire moment : le chateau, 8,1 Mo de tampon (avant : 10,5) ; avec le programme (1,9 Mo), les
ecrans et le systeme : ~10,4 Mo sur 14. Restent en 16 versions (x quelconque) : ennemis du
systeme B (enb8, aenb8, cenb8), fonds des souterrains (afond8, cfond8, jfond8).
- Heros : images normales seulement (heros8, heros8a, pf/pfheros8 : 539 -> 180 Ko ; ext8,
  pf/pfext8 : 354 -> 118 Ko). Le flash (blanc) et la mort (gris) sont des tables de couleurs du jeu
  normal (verifie : memes masques, conversion couleur par couleur) : en-tete de 64 octets
  (HEROS8_ENTETE, listes (index, nouvel index)) ; `heros_couleurs` convertit l'image dans un
  tampon (heros_conv, ext_conv), refait seulement si l'image ou la liste change. Les couleurs
  sont comparees a l'image d'origine (une couleur d'arrivee peut etre la couleur de depart d'une
  autre paire : avec la copie, double conversion, constate). BEAST.PRG 1,97 -> 1,47 Mo,
  CHATEAU.DAT 8,10 -> 7,74, FINALE.DAT 5,46 -> 4,87. Rendu identique : 54 captures + coup, flash
  et mort (captures figees, AUTOTEST=1 avec et sans -DENERGIE_DEPART=8).
- Essai : ennemis du systeme B (enb8...) aux decalages pairs seulement : non, ils sont dessines
  aux deux parites (chateau : ~900 dessins sur 1600 a decalage impair). Pas de doublons dans les
  fonds des souterrains ni dans les images du heros.

## Chateau en mode Performance : deux groupes de couleurs (2026-10-11)
Les 3 bandes du chateau (zones 5-7) n'ont que 2 jeux de couleurs differents (table des points de
couleurs : bande du bas = jeu par defaut K ; bande du milieu = eclairage du lieu ; bande du haut =
celui du bas ou du milieu ; exception : un point de la zone 6, EE / FC / K). Deux groupes de 8
colonnes b de la palette (CPA_k, CPB_k de make_assets.py : les 16 seules colonnes ou aucun index
(f, b) n'est pris par le heros, l'energie ni les creatures du chateau) : (0, colonne k) = couleur k
du fond, (f, colonne k) = couleur f des tuiles du groupe. Le fond est encode dans chaque groupe
(cfondA, cfondB : +2 Mo dans CHATEAU.DAT, 9,98 Mo) ; chaque bande copie le sien : plus de masque
ni de relecture de l'ecran. `s_cperf_pal` (s_couleurs et s_fond_couleurs y sont rediriges),
`s_cperf_fin` (retour aux 3 bandes, ex. zone 8). Rendu identique au mode Quality hors bandeau
(captures figees du chateau, du passage au jetpack et de la zone 6 ; le point d'exception de la
zone 6, s'il est atteint, prend le jeu du milieu pour la bande du haut).
Chateau, un tick par image : 20,0 -> 15,9 ms (255 images sur 293 a 50 img/s, contre 81).
Essai ecarte : fusionner 2 bandes partout (arbre, jetpack) : couleurs visiblement changees au
jetpack (tronc du bas, ou racines du haut).

## Jetpack en mode Performance : decor recentre (2026-10-11)

Le bandeau de 22 lignes cachait presque toute la rangee du haut (tronc du plafond, il en restait
une ligne). Zones 8-9 en Performance (`s_jet_mode`, souterrain.i) : decor coupe de `JET_HAUT` = 16
lignes en haut (l'energie reste sur du noir) et de `JET_BAS` = 8 en bas (dessous du tronc), objets
coupes a `s_bas` ; image recentree sans cout en affichant a partir de `JET_DECALE` = 4 lignes avant
l'ecran (`vue_decalage`, marge de 1 Ko noire avant chaque ecran) : 20 lignes noires en haut et en
bas. Barre de mesure sous le decor (`barre_ligne`). Lignes coupees effacees une seule fois (les
effacer a chaque image coutait 0,3 ms).
Mesures (un tick par image, sans musique) : 22/0 18,5 ms (417/500 a 50 img/s), 16/6 18,6, 16/8
18,4 (421), 16/10 18,2 : les lignes du tronc du bas sont peu couteuses (~0,05 ms).
Correction : les variantes de test demarrees dans la zone 8 (`-DJET_BASE`) ne lancaient pas la
musique ; les mesures du jetpack ci-dessus etaient donc sans musique. Avec la musique (le vrai jeu) :
19,4 ms, 194/500 a 50 img/s (sans tirer : 19,0 ms, 220) : la musique coute ~1 ms par image, les
tirs ~0,5 ms.

## Taille des fichiers : compression des .DAT (2026-10-11)

Total avant : 30,1 Mo (BEAST.PRG 1,5 ; .DAT 28,6, surtout les versions decalees precalculees).
Les .DAT sont compresses par `build/lzb` (`tools-c/lzb.c`, appele par `pack.py`) : format
proche de LZ4 (jetons litteraux / copie, distance 16 bits), chaines de hachage et choix paresseux ;
decompression par le 68030 (`lzb_chunk`, paquets.i) **sur place** : le flux est lu a la place +
l'ecart calcule par le compresseur (la sortie ne rattrape jamais la lecture ; tampon = max(taille,
ecart + flux) : +16 octets), puis decompresse par tranches de 16 Ko par VBL pendant l'ecran de
chargement (lecture d'abord, par morceaux de 64 Ko). ~2,1 Mo/s dans Hatari.

| fichier | avant | apres |
|---|---|---|
| PLAINE.DAT | 5 876 752 | 1 733 517 (3,4 x) |
| ARBRE.DAT | 5 925 484 | 1 942 682 (3,1 x) |
| CHATEAU.DAT | 9 976 772 | 2 506 178 (4,0 x) |
| FINALE.DAT | 4 866 000 | 1 445 095 (3,4 x) |
| INTRO.DAT | 470 568 | 308 181 (1,5 x) |
| ATTRACT.DAT | 956 660 | 250 154 (3,8 x) |
| total (avec BEAST.PRG et CIEL4.DAT) | 30,1 Mo | 10,2 Mo |

Rendu identique (54 captures, reference avec les .DAT decompresses : `HD=`). Chargements d'un
bloc (sans ecran de chargement) plus longs : depart en zone 10 +5 s, avant l'ecran de titre ~3 s.
Ensuite (meme jour) : CIEL4.DAT compresse (590 Ko -> 76 Ko : `tools-py/ciel4z.py`, lignes du ciel
compressees puis les 200 codes tels quels ; lu apres la plaine et l'attract mode dans le tampon et
decompresse vers le fond) ; RESIDENT.DAT (pack `resident`, lu au lancement par `paquets_init` dans
une zone a lui) : banques son, heros, extensions, energie, crane, images des ecrans de chargement
(1,37 Mo -> 783 Ko ; les echantillons se compressent mal) : BEAST.PRG 1,47 Mo -> 102 Ko. Total :
**9,1 Mo**. (Piege rencontre : `ressources_zone0` appelee avant la lecture : pointeurs du heros a 0.)
Reste : les versions decalees calculees au chargement (8 a 16 fois moins pour les plus gros).

## Taille des fichiers : versions decalees calculees au chargement (2026-10-11)

Les versions decalees precalculees (creatures 8, ennemis B 16, fonds 16, mur 16, tuiles 8) sont
mises a zero dans les .DAT sauf la premiere (`tools-py/decalages.py`, appele par `pack.py` ; la
compression reduit les zeros a presque rien) ; une table de blocs (fichier `gen_<tableau>` du
paquet : debut, lignes, groupes, mots par groupe, versions, pas, sens, ecarts) est ajoutee. Apres
la decompression, `gen_morceau` (paquets.i) les recalcule depuis la version 0, par tranches de
12 K mots par VBL pendant l'ecran de chargement : droite = (mot du groupe precedent : mot) >> s ;
gauche (fonds, mur : lignes plus longues que les groupes stockes) = (mot : mot du groupe suivant)
<< s, le dernier groupe de chaque ligne garde tel quel. `decalages.py` verifie a la construction
que ce calcul (en numpy) retrouve les donnees d'origine.
Decompresseur accelere (copies par mots longs, suites d'un meme octet remplies) ; copies du
compresseur limitees a 32 Ko (une tranche tient dans une VBL : texte des ecrans de chargement
sans a-coup, ecart maximal mesure 1 VBL).

| fichier | compression seule | + versions calculees |
|---|---|---|
| PLAINE.DAT | 1 733 517 | 312 821 |
| ARBRE.DAT | 1 942 682 | 550 634 |
| CHATEAU.DAT | 2 506 178 | 363 111 |
| FINALE.DAT | 1 445 095 | 430 444 |
| total du jeu | 9,1 Mo | **3,2 Mo** |

Verifications : 54 captures identiques ; memoire apres chargement identique octet par octet aux
donnees d'origine pour les 7 paquets (`-DDUMP` : chaque paquet lu ecrit dans `<nom>.DMP` sur C:).
Chargement d'un bloc (depart en zone 10) : +0,5 s seulement (decompresseur plus rapide).

## Version 4 Mo (2026-10-11)

Voir `docs/memoire-4mo.md` : format compact des .DAT (versions decalees absentes des fichiers,
remises en place puis recalculees en 14 Mo), decalage fait au dessin dans la version 4 Mo
(choisie au lancement selon la memoire libre), mode Quality seulement en 4 Mo.
