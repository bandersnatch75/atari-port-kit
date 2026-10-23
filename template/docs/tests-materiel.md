# Tests sur du vrai materiel

Le portage est developpe et verifie sous Hatari (Falcon 16 MHz, EmuTOS 1.4). Cette liste
rassemble ce qu'Hatari ne peut pas garantir, a verifier sur de vraies machines. Elle s'enrichit
au fil du travail : **chaque fonction qui depend du materiel y ajoute ses tests** (video, son,
cache, timings, commandes, accelerateur, TOS 4.04).

Resultat : `OK`, `KO` (avec une description, une photo ou une video de l'ecran), `-` (non fait).
Noter pour chaque seance : machine, memoire, TOS, moniteur, carte acceleratrice, disque.

(Modele de l'atari-port-kit : les tests generiques du socle sont deja la ; ajouter ceux du jeu.)

## Kit de test

Prepare par `scripts/kit-test.sh` dans `kit-test/` (a copier dans un meme dossier du disque) :

| Fichier | Contenu |
|---|---|
| `{{JEU}}.PRG` | le jeu tel que distribue |
| `BANCMEM.PRG` | outil : mesures de la memoire et de l'affichage (section M) ; resultats dans `MESURES.TXT` |
| `RASTEST.PRG` | outil : effets raster du Videl (section R) |
| `*.DAT` | les donnees (dans le meme dossier) |
| `README.TXT`, `TESTS.TXT`, `VERSION.TXT` | readme, cette liste, md5 et version |

## A. Lancement et systeme

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| A1 | Lancement sous TOS 4.04 (vrai TOS, pas EmuTOS) | depuis le bureau | demarrage sans bombe | - |
| A2 | Retour au bureau | Echap a chaque ecran | bureau intact : resolution, couleurs, souris, son coupe | - |
| A3 | Detection de la memoire | 14 Mo, puis 4 Mo | version choisie comme prevu | - |
| A4 | Lecture des .DAT sur un vrai disque | IDE / CF / SCSI ; chronometrer les chargements | pas d'erreur ; durees notees (Hatari : quasi instantane) | - |
| A5 | Lancement depuis un sous-dossier | kit dans `C:\{{JEU}}\` | les .DAT sont trouves | - |
| A6 | Avec des accessoires / AUTO (NVDI...) | configuration habituelle | pas de conflit (IKBD et VBL detournees) | - |

## B. Video, RGB / TV (PAL 50 Hz)

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| B1 | Ecran 320x200, 256 couleurs | jeu | image stable, bords noirs hors fenetre, pas de dechirure | - |
| B2 | Couleurs | comparer aux captures de Hatari | memes teintes | - |
| B3 | Television | si possible | image entiere visible (surbalayage) | - |
| B4 | Frequence a 50 Hz, bureau en NTSC | TOS 4.04 d'origine (CT60 desactivee), bureau en NTSC (60 Hz) ; lancer le jeu, lire la frequence dans le menu du moniteur ; chronometrer une sequence (musique) | 50 Hz dans le menu ; meme duree qu'en PAL et que sous Hatari (`mode_pal` : VsetMode apres VsetScreen ; sinon `mesure_vbl` met `vbl_60`). Sur beast-falcon, sans le correctif : 60 Hz, jeu et musique 20 % trop rapides | - |

## C. Video, VGA (60 Hz)

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| C1 | Ecran 320x240 (lignes doublees) | jeu | image centree, bandes noires propres | - |
| C2 | Vitesse du jeu et de la musique | chronometrer une sequence en VGA et en RGB | memes durees (`horloge50`) | - |
| C3 | Fluidite | defilement | leger tremblement attendu (50 ticks sur 60 images) | - |

## D. Performances

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| D1 | Cadence de reference | variante a barre de mesure (si prevue) aux endroits les plus charges | comme sous Hatari, ou noter l'ecart (vol de bus du Videl) | - |

## E. Son

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| E1 | Musique et bruitages | chaque niveau | comme l'original ; pas de craquements | - |
| E2 | Son apres retour au bureau | Echap | silence ; DSP et matrice rendus au systeme | - |

## F. Commandes

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| F1 | Joystick (port 1, IKBD) | directions, diagonales, feu | reponse immediate | - |
| F2 | Joypad Jaguar/STE (port A) | boutons, directions | **non simulable sous Hatari** | - |
| F3 | Clavier | touches du jeu, Echap | comme dans Hatari | - |

## G. Carte acceleratrice (CT60 / CT63, 68060)

Points du socle (falcon.i, ikbd.i), deja traites :
- `vider_caches` : `cpusha bc` + cache des branchements (CABC) sur 68060, CACR sur 68030 ;
  a appeler apres toute modification de code (correctifs d'un lecteur son d'origine...).
- `show_screen` : `cpusha dc` avant chaque changement d'ecran (ST-RAM en copie differee).
- `lire_pad` : attente par lectures sur le bus (pas de `nop`, trop courts sur 68060).
- Instructions absentes du 68060 a eviter : `mulu.l`/`divu.l` 64 bits, `movep`, `cas2`, `chk2`...
- Hatari : execution correcte en 68060, vitesse NON representative.

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| G1 | Lancement, CT60 active | jeu | comme A1 | - |
| G2 | Son avec CT60 | E1 | musique juste | - |
| G3 | Image avec CT60 | jeu | pas de dechets (caches) | - |
| G4 | Vitesse du jeu | chronometrer comme C2 | meme duree (logique a 50 Hz) | - |
| G5 | Joypad avec CT60 | F2 | comme sans carte | - |

## M. Mesures de la memoire et de l'affichage (`BANCMEM.PRG`)

Lancer, attendre ~10 s, lire, une touche ; garder `MESURES.TXT`. Reference Hatari (Falcon nu) :
ST-RAM ~7300 Ko/s, fenetre 288x200 ST->ST 14,4 ms, chunky->plans ~110 ms.

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| M1 | Falcon nu, RGB | `BANCMEM.PRG` | resultats + `MESURES.TXT` | - |
| M2 | Falcon + CT60 | idem | copies vers la ST-RAM, 8 / 16 bits | - |

## R. Effets raster du Videl (`RASTEST.PRG`)

Touches 1 a 6 : test ; C : compensation du defilement fin ; Echap : sortie. Photo ou video.

| N° | Test | Attendu si ca marche | Resultat |
|---|---|---|---|
| R1 | Palette par bande (1) | 8 bandes de couleurs a gauche | - |
| R2 | Palette par ligne (2) | degrade continu a gauche | - |
| R3 | 16 couleurs par ligne (3) | bandes de gris decalees | - |
| R4 | Adresse par bande (4) | bandes a vitesses differentes | - |
| R5 | Adresse + defilement fin (5, C) | au pixel, lignes droites avec ou sans C ? | - |
| R6 | Defilement fin de tout l'ecran (6, C) | idem | - |

## T. TT030

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| T1 | Lancement, TOS 3.06 | jeu | demarrage | - |
| T2 | Image | jeu | fenetre centree, lignes doublees | - |
| T3 | Couleurs | comparer au Falcon | palette 12 bits du TT | - |
| T4 | Retour au bureau | Echap | resolution d'origine | - |
| T5 | Son (DMA 8 bits, mixage 68030) | si prevu | tempo juste, pas de craquements | - |
