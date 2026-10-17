# Tests sur du vrai materiel

Tout le portage est developpe et verifie sous Hatari (Falcon 16 MHz, EmuTOS 1.4). Cette liste
rassemble ce qu'Hatari ne peut pas garantir, a verifier sur de vraies machines. Elle s'enrichit
au fil du travail : chaque fonction qui depend du materiel y ajoute ses tests.

- **Laurent** : Falcon030 (RGB/TV et VGA), avec et sans carte acceleratrice.
- **Beta-testeurs** (plus tard) : TT, autres configurations (section H).

Resultat : `OK`, `KO` (avec une description, une photo ou une video de l'ecran), `-` (non fait).
Noter pour chaque seance : machine, memoire, TOS, moniteur, carte acceleratrice, disque.

## Kit de test

Kit prepare par `scripts/kit-test.sh` dans `kit-test/` (a copier sur le disque du Falcon, dans un
meme dossier) :

| Fichier | Contenu |
|---|---|
| `BEAST.PRG` | le jeu tel que distribue |
| `BEASTBAR.PRG` | le jeu avec la barre du temps de travail (`-DBARRE=1`) : en haut de l'ecran, une barre par image, repere a 20 ms (au-dela : pas de 50 img/s possible) |
| `BEAST4.PRG` | la version 4 Mo imposee (`-DMEM4=1`), pour la tester sur une machine de 14 Mo |
| `BEASTBR1.PRG`, `BEASTBRA.PRG` | barre de mesure + tampons en memoire rapide forces / choisis par la mesure au lancement (G-g, G5c) |
| `BANCMEM.PRG` | outil : mesures de la memoire et de l'affichage (section M) ; resultats a l'ecran et dans `MESURES.TXT` |
| `RASTEST.PRG` | outil : effets raster du Videl, palette et adresse en cours de trame (section R) |
| `*.DAT` | les donnees (obligatoires, dans le meme dossier) |
| `TESTS.TXT` | cette liste, en texte |

Reperes dans le jeu : Espace ou bouton = feu, bas = s'accroupir, Echap = quitter. Ecran de titre :
haut/bas = selecteur, gauche/droite = valeur (GRAPHIC MODE : Quality / Performance ; DIFFICULTY).
Story (+30 d'energie) permet d'aller loin sans mourir.

## A. Lancement et systeme

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| A1 | Lancement sous TOS 4.04 (vrai TOS, pas EmuTOS) | `BEAST.PRG` depuis le bureau | intro, puis ecran de titre, sans bombe | - |
| A2 | Retour au bureau | Echap en jeu, a l'ecran de titre, pendant l'intro | bureau intact : resolution, couleurs, souris, son coupe | - |
| A3 | Detection de la memoire, 14 Mo | lancer avec 14 Mo | version complete : Performance disponible sur l'ecran de titre | - |
| A4 | Detection de la memoire, 4 Mo | Falcon de 4 Mo (ou 14 Mo avec des accessoires qui occupent > 10 Mo) | version 4 Mo : Performance grise ; jeu complet jouable | - |
| A5 | Version 4 Mo imposee | `BEAST4.PRG` sur 14 Mo | comme A4 ; rendu identique a `BEAST.PRG` en Quality | - |
| A6 | Lecture des .DAT sur un vrai disque | IDE / CF / SCSI ; chronometrer les ecrans de chargement (plaine, arbre, chateau, zone 10) | pas d'erreur ; durees notees (Hatari : lecture quasi instantanee) | - |
| A7 | Lancement depuis un autre dossier que la racine | kit dans `C:\BEAST\` | les .DAT sont trouves | - |
| A8 | Avec des accessoires / AUTO charges (NVDI, etc.) | configuration habituelle | pas de conflit (interruptions IKBD et VBL detournees par le jeu) | - |

## B. Video, moniteur RGB ou TV (PAL 50 Hz)

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| B1 | Ecran du jeu 320x200, 256 couleurs | plaine | image stable, bords noirs a gauche/droite (x 0-15, 304-319), pas de dechirure | - |
| B2 | Couleurs | comparer avec les captures de Hatari (`shots/`) | memes teintes (palette 18 bits du Videl) | - |
| B3 | Tableau de l'intro 640x400 entrelace | fin de l'intro (BEAST) | image complete ; noter le scintillement et un eventuel flash blanc au changement de mode (vu dans Hatari) | - |
| B4 | Ecran de chargement 640x200 | apres l'ecran de titre | image + texte qui defile, sans saut | - |
| B5 | Jetpack en mode Performance | zone 8 en Performance | image recentree (adresse video : octet bas `$ff820d`), bandes noires en haut et en bas | - |
| B6 | Television (prise TV) | si possible | image entiere visible (pas trop rognee par le surbalayage) | - |

## C. Video, moniteur VGA (60 Hz)

Le mode est converti par le programme (`mode_ecran`, `falcon.i`) ; seule la conversion d'EmuTOS a
ete vue dans Hatari.

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| C1 | Ecran du jeu 320x240 (lignes doublees) | plaine | image centree, 20 lignes noires en haut et en bas, rien dans les bandes | - |
| C2 | Tableau de l'intro 640x480 | fin de l'intro | image centree, sans entrelacement | - |
| C3 | Ecran de chargement 640x240 | apres l'ecran de titre | centre, texte qui defile | - |
| C4 | Vitesse du jeu et de la musique | chronometrer l'intro (lancement -> tableau BEAST) en VGA et en RGB | memes durees (logique a 50 Hz : `horloge50`) | - |
| C5 | Fluidite | defilement de la plaine, Quality puis Performance | leger tremblement attendu (50 ticks sur 60 images) ; noter s'il gene | - |
| C6 | Debordement du dessin | souterrains, chateau, zone 10 : regarder la bande noire du haut | aucun point parasite (marge effacee par `show_screen`) | - |
| C7 | Performances en VGA | `BEASTBAR.PRG`, memes endroits que D1-D2 | comparer a RGB : le Videl prend plus de temps de bus en VGA (non emule par Hatari) | - |

## D. Performances

Hatari n'emule pas le vol de bus par la video : ses mesures sont optimistes. Reference Hatari :
`docs/optimisation.md` (ex. Performance : plaine ~50 img/s, arbre 96 %, jetpack 84 %, chateau
15,9 ms par image).

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| D1 | Quality : 25 img/s partout | `BEASTBAR.PRG` en Quality : plaine, foret dense, combat, arbre, puits, chateau, jetpack, zone 10 | barres sous 40 ms ; aucun ralentissement | - |
| D2 | Performance : part d'images a 50 img/s | `BEASTBAR.PRG` en Performance, memes endroits | noter ou les barres depassent le repere de 20 ms ; comparer a Hatari | - |
| D3 | Version 4 Mo | `BEAST4.PRG` (decalage au dessin, plus lent) | Quality tenu a 25 img/s | - |
| D4 | Chargements | durees de A6 | acceptables (decompression + calcul des versions decalees) | - |

## E. Son (DSP 56001 + matrice)

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| E1 | Musique et bruitages | intro, plaine, arbre, chateau, jetpack, zone 10, ecran de fin | comme l'Amiga ; pas de craquements (ceux d'Hatari viennent de la lecture en temps reel du Mac) | - |
| E2 | Volume et equilibre | ecoute | pas de saturation ; voix gauche/droite comme l'Amiga | - |
| E3 | Son apres retour au bureau | Echap | silence ; matrice et DSP rendus au systeme (un autre programme son marche ensuite) | - |
| E4 | Changement de niveau | entree dans l'arbre, retour a la plaine, chateau | pas de son bloque ni de note qui reste | - |
| E5 | Fondu de la musique de l'intro | fin du tableau | fondu propre jusqu'au silence | - |

## F. Commandes

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| F1 | Joystick (port 1, IKBD) | directions, diagonales, feu, saut | reponse immediate | - |
| F2 | Joypad Jaguar/STE (port A) | A = feu, B = saut, C = saut + coup de pied, directions | **jamais teste** (pas de simulation possible dans Hatari) | - |
| F3 | Clavier du joypad | ecran de titre : 1-2 = mode graphique, 4-6 = difficulte | selection | - |
| F4 | Clavier | Espace = feu, fleches, pave numerique / rangee des chiffres a l'ecran de titre, Echap | comme dans Hatari | - |
| F5 | Touche D | en jeu | **reste de test : simule un coup recu** (a retirer avant une diffusion) | - |

## G. Carte acceleratrice (CT60 / CT63, 68060)

Points releves dans le code :

- **G-a** (corrige) `son.i` : `mulu.l d6,d2:d1` (resultat 64 bits, instruction absente du 68060)
  remplace par deux `mulu.w` (N <= 900) ; meme resultat (verifie sur un million de cas).
- **G-b** (corrige) `son.i` : apres la correction du code du lecteur son (`son_patcher`), les
  caches sont vides par `vider_caches` (`falcon.i`) : `cpusha bc` sur 68040/68060 (cookie `_CPU`,
  `lire_cpu`), bits du CACR sur 68030.
- **G-c** (precaution prise, a verifier) Cache du 68060 en copie differee (copyback) : l'ecran est
  en ST-RAM, les donnees en FastRAM (`Mxalloc` mode 3). `show_screen` (`falcon.i`) fait `cpusha dc`
  avant chaque changement d'ecran sur 68040/68060 : l'image est en memoire meme si la ST-RAM est
  en copie differee. Attendu : image sans dechets.
- **G-d** (precaution prise, 2026-10-11) `vider_caches` vide aussi le cache des branchements du
  68060 (bit CABC du CACR, que `cpusha` ne vide pas).
- **G-e** (precaution prise, 2026-10-11) Joypad (`lire_pad`, `ikbd.i`) : l'attente entre le choix
  d'une ligne et sa lecture etait de deux `nop` (temps du processeur : bien plus court sur un 68060
  a 66-100 MHz) ; ce sont maintenant deux lectures sur le bus du Falcon (GPIP du MFP), de meme duree
  quelle que soit la carte. A tester : F2/F3 avec la CT60 (G9).
- **G-f** (verifie, 2026-10-11) Pas de code qui se modifie lui-meme hors `son_patcher` : ni dans nos
  sources, ni dans les six lecteurs son de l'Amiga (desassemblage recursif, aucune ecriture dans
  leur code). Toutes les ecritures vers le DSP attendent son signal (pas de transfert minute). La
  boucle d'affichage attend toujours une VBL : au plus 50 img/s, meme sur un 68060 tres rapide.
- **G-g** (2026-10-11, desactive par defaut) Tampons de dessin en memoire rapide
  (`tampons_rapides`, `beast.s` ; `fr_vers_st`, `falcon.i`) : sur un Falcon avec FastRAM/TT-RAM, le
  jeu dessine en memoire rapide et recopie chaque image (288 x 200, 57,6 Ko) dans un ecran en
  ST-RAM, comme sur le TT mais sans doubler les lignes. Rendu identique au pixel pres sous Hatari
  (RGB, VGA, jetpack Performance, retour du chargement). **Plus lent sous Hatari** (68030 + TT-RAM,
  Performance : foret 49,6 -> 26 img/s, chateau 49,8 -> 31,5 ; Unlocked : 49,5 -> 25) : le dessin
  gagne 2 a 4 ms, la copie en coute ~7 (le jeu ne redessine que ce qui change). Sur une CT60, les
  lectures du dessin en ST-RAM peuvent couter bien plus : a mesurer. Variantes du kit :
  `BEASTBAR` (sans tampon), `BEASTBR1` (tampon force), `BEASTBRA` (choix par la mesure au
  lancement : actif si l'ecriture en memoire rapide est >= 2 fois plus rapide ; Hatari 68030 +
  TT-RAM : 406 contre 155 Ko en 20 ms, donc actif, a tort).
- **G-h** (corrige, 2026-10-11) Jetpack en Performance : l'image commence JET_DECALE = 4 lignes
  (1280 octets) avant l'ecran, mises au noir par `s_jet_mode`, mais la marge avant les ecrans
  n'etait que de 1024 octets : 256 octets ecrits hors de la zone allouee (Falcon et TT). Marge
  portee a 1536 (`ECRAN_AVANT`, `beast.s`) ; rendu inchange.
- **Hatari ne mesure pas la vitesse d'un 68060** (2026-10-11, plaine en marche, Performance) :
  68030 16 MHz 20,9 ms par image ; 68030 + TT-RAM 16,4 ms (299 images sur 300 a 50 img/s) ;
  68060 32 MHz 44,2 ms, avec ou sans TT-RAM. Son 68060 sert a verifier que le code s'execute
  correctement, pas la fluidite (G4-G5 : seulement sur une vraie carte). La memoire rapide
  (FastRAM de la CT60, TT-RAM) accelere nettement le jeu (donnees en `Mxalloc` mode 3).
- Verifie sous Hatari en 68060 (`CPULEVEL=6 CPUCLOCK=32`, EmuTOS) : jeu et musique corrects
  (meme tempo qu'en 68030). Hatari n'emule ni la FastRAM de la CT60 ni son bus : seul un vrai
  test dira la vitesse reelle. Le code du lecteur de l'Amiga (68000) n'a pas d'instruction absente
  du 68060 (`movep`...).

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| G1 | Lancement, CT60 actif | `BEAST.PRG` | comme A1 | - |
| G2 | Son avec CT60 | comme E1 | musique juste (points G-a, G-b) | - |
| G3 | Image avec CT60 | plaine, souterrains | pas de dechets (G-c) | - |
| G4 | Vitesse du jeu | chronometrer l'intro comme C4 | meme duree qu'un Falcon nu (logique a 50 Hz, pas plus rapide) | - |
| G5 | Performances | `BEASTBAR.PRG`, Performance | 50 img/s partout attendus | - |
| G5b | Mode Unlocked (propose seulement avec de la memoire rapide) | ecran de titre : GRAPHIC MODE ; plaine, souterrains, chateau | Unlocked proche de 50 img/s (Hatari + TT-RAM : plaine en marche 37 img/s, foret 50) ; sans CT60 : Unlocked absent du menu | - |
| G6 | RGB et VGA avec CT60 | C1-C3 | comme sans carte | - |
| G7 | CT60 desactivee (mode 68030) | si la carte le permet | comme un Falcon nu | - |
| G5c | Tampons en memoire rapide (G-g) | `BEASTBAR`, `BEASTBR1`, `BEASTBRA` : meme endroit (foret dense, souterrains, chateau, jetpack), Quality, Unlocked, Performance ; comparer les barres (copie comprise : la barre s'arrete avant) et la fluidite | noter lequel est le plus fluide ; BRA doit choisir comme le meilleur des deux (sinon : regle de la mesure a revoir) | - |
| G9 | Joypad avec CT60 | F2, F3 | comme sans carte (G-e) | - |
| G10 | Frequences de la carte | si reglable (66, 75, 90, 95, 100 MHz...) : G2, G3, G5 | aucune difference hors fluidite | - |
| G11 | Ecran sur la sortie du Falcon | CT60 avec CTPCI ou SuperVidel : le jeu programme le Videl (sortie video du Falcon) | image sur la sortie du Falcon ; noter ce qui se passe sur l'autre sortie | - |
| G8 | Autres cartes (Centurbo, Nemesis...) | beta-testeurs | horloges du bus changees : verifier son (frequence) et vitesse | - |

## M. Mesures de la memoire et de l'affichage (`BANCMEM.PRG`)

Outil separe du jeu (`src/bancmem.s`). Lancer, attendre ~10 s (ecran noir puis colore : normal),
lire les resultats, une touche pour revenir au bureau ; garder `MESURES.TXT` (meme dossier) et le
joindre au journal. Mesure en ecran 8 bits puis 16 bits : calcul, ecriture et lecture en ST-RAM et
en memoire rapide, copies d'image vers la ST-RAM (fenetre du jeu 288 x 200, ecrans 8 et 16 bits),
conversion chunky -> plans de la fenetre (verifiee : la ligne "correcte" doit apparaitre).
Ces chiffres decident de ce qui est possible pour une version "remastered" sur CT60 sans carte
video (octets ecrits a l'ecran par image = le budget) et de la regle du tampon en memoire rapide.
Hatari n'est pas representatif : pas de concurrence du Videl (8 et 16 bits identiques), calcul
pur surestime en 68030, chiffres incoherents en 68060.

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| M1 | Falcon nu (sans carte), RGB | `BANCMEM.PRG` | resultats + `MESURES.TXT` ; reference Hatari : ST-RAM ~7300 Ko/s, fenetre ST->ST 14,4 ms, chunky->plans ~110 ms | - |
| M2 | Falcon + CT60 (75 MHz), RGB | idem | surtout : copies vers la ST-RAM en 8 et 16 bits, ecart 8 / 16 bits, chunky->plans | - |
| M3 | Falcon + CT60, VGA | idem | comparer a M2 (le VGA lit plus vite la ST-RAM) | - |

## R. Effets raster du Videl (`RASTEST.PRG`)

Outil separe du jeu (`src/rastest.s`) : ce que Hatari ne rend pas (docs/experience-copper.md) et
qui couterait beaucoup moins cher que le rendu logiciel s'il marche (ciel en degrade, parallaxe
sans copie). Touches 1 a 6 (rangee des chiffres sans majuscule, ou pave numerique) : test ; C :
compensation du defilement fin (une ligne blanche sous le numero quand elle est active) ;
Echap : sortie. Le numero du test = nombre de petits carres blancs en haut a gauche. Tests 1-3 :
barre blanche en bas = temps processeur laisse libre (pleine longueur = sans interruption).
Photo ou video de l'ecran pour chaque test, en RGB ; refaire en VGA et avec la CT60.

| N° | Test | Comment | Attendu si ca marche | Resultat |
|---|---|---|---|---|
| R1 | Palette par bande | touche 1 | moitie gauche en 8 bandes de couleurs (rouge, orange, jaune, vert, cyan, bleu, blanc, gris), moitie droite magenta uniforme ; Hatari : gauche d'une seule couleur (grise) | - |
| R2 | Palette par ligne | touche 2 | moitie gauche en degrade continu bleu -> rouge -> jaune ; noter si le bord gauche des lignes est net (changement pendant le retour de ligne) ou dentele ; longueur de la barre | - |
| R3 | 16 couleurs par ligne | touche 3 | 16 bandes verticales en degrades de gris decales ; si l'ecriture deborde sur la ligne affichee, les bandes de droite changent une ligne plus bas : noter a partir de quelle bande ; longueur de la barre | - |
| R4 | Adresse par bande | touche 4 | 8 bandes horizontales qui defilent chacune a sa vitesse (par sauts de 16 px) ; Hatari : toute l'image suit la bande du haut (et s'affiche sur 640 px) | - |
| R5 | Adresse + defilement fin par bande | touche 5, puis C | bandes a leur vitesse, au pixel ; sans C ou avec C : laquelle donne des lignes droites (pas en biais) ? Hatari : droites avec C | - |
| R6 | Defilement fin de tout l'ecran (temoin) | touche 6, puis C | toute l'image defile au pixel ; meme question que R5 (Hatari : droites avec C) | - |
| R7 | VGA | R1-R6 en VGA | memes resultats (bandes de meme hauteur : le Timer B compte double en VGA, suppose) | - |
| R8 | CT60 | R1-R6 avec la CT60 | memes resultats ; barres plus longues (interruptions moins couteuses) | - |

## H. Autres machines (beta-testeurs, plus tard)

| N° | Machine | Statut |
|---|---|---|
| H1 | TT030 : voir section T | en cours |
| H2 | Falcon 4 Mo, TOS 4.04, sans disque dur (disquette ?) | a definir |
| H3 | Falcon + CT60 en TV | voir G |

## T. TT030 (beta-testeurs)

Meme `BEAST.PRG`. Hatari (`MACHINE=tt`) : TT basse vue par Hatari ; un tableau 640x400 en 256
couleurs s'y affichait sans conversion, ce que le materiel du TT ne sait pas faire : seul un vrai TT
confirme l'affichage.

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| T1 | Lancement, TOS 3.06 | `BEAST.PRG` | intro (sans son pour l'instant), ecran de titre | - |
| T2 | Image | plaine, souterrains | 320x200 centre, lignes doublees, 40 lignes noires en haut et en bas | - |
| T3 | Couleurs | comparer au Falcon | memes teintes (palette 12 bits du TT) ; fondus sans saccade genante | - |
| T4 | Tableau et ecran de chargement | intro, apres l'ecran de titre | images reduites de moitie en largeur, texte du chargement lisible | - |
| T5 | Retour au bureau | Echap | bureau intact (resolution d'origine) | - |
| T6 | Vitesse | chronometrer l'intro, comparer au Falcon | memes durees (VBL a 60 Hz, logique a 50 Hz) | - |
| T7 | Fluidite | Quality / Unlocked / Performance / Scanlines | Hatari, plaine en marche (300 images, plafond 250 en une VBL a 60 Hz) : Performance ~190, Scanlines ~240 ; copie vers la ST-RAM 8,5 ms (4,8 en Scanlines) | - |
| T7b | Aspect du mode Scanlines | moniteur du TT | une ligne sur deux noire : acceptable ? trop sombre ? | - |
| T8 | Sans TT-RAM | TT avec seulement de la ST-RAM | version 4 Mo (verifiee sous Hatari, 4 Mo de ST-RAM) ; Unlocked absent | - |
| T8b | Son (DMA 8 bits, mixage par le 68030 : son_tt.i) | intro, plaine, arbre, chateau, bruitages | musique au bon tempo, pas de craquements, niveau correct (gain : echantillon x volume / 64 par voix, ecrete) ; sous Hatari : meme tempo que le Falcon | - |
| T9 | Joystick, clavier | | comme sur Falcon (pas de joypad sur TT) | - |

## Journal des seances

| Date | Machine / config | Tests faits | Notes |
|---|---|---|---|
