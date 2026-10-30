# La methode : porter un jeu vers le Falcon030 / TT030 / CT60 (et le STE)

Issue du portage de Shadow of the Beast (Amiga -> Falcon, 2026-10, `~/Projets/beast-falcon`), puis de ses
versions STE (`~/Projets/beast-ste` : 4 Mo, disque dur ; `~/Projets/beast-ste-1m` : 1 Mo, 3 disquettes ; sections
14 a 16).
Ce qui suit est ce qui a marche, ce qui a coute du temps, et les reperes chiffres. Le framework
evolue a chaque portage (section 13) : ce qui est encore trop propre a Beast est signale.

## 0. Principes

1. **D'abord une version conforme a l'original** (memes vitesses, memes valeurs, meme rendu), sur
   la machine de reference (Falcon 16 MHz, 14 Mo, RGB). Les variantes (4 Mo, 50 img/s, VGA, TT,
   CT60, "remastered") viennent ensuite, sans leur fermer la porte.
2. **Logique a 50 Hz fixe, rendu separe** (decisions 1 et 2 du `CLAUDE.md` modele). C'est ce qui
   a permis ensuite VGA (60 Hz), TT, CT60 et le mode 50 img/s sans toucher a la logique.
3. **Mesurer avant de decider, profiler avant d'optimiser.** Les intuitions sur le Falcon ont ete
   souvent fausses (deroulage inutile, Blitter sans gain, DSP inutile pour le rendu).
4. **Le rendu de reference ne bouge pas** : toute optimisation garde un rendu identique au pixel
   pres (captures figees comparees). C'est le garde-fou qui permet d'optimiser vite.
5. **Tout se verifie par l'image** : captures automatiques sous Hatari (sans fenetre), lues et
   comparees ; jamais "ca devrait marcher".
6. **Le proprietaire teste avant chaque commit** (Hatari, original dans son emulateur) ; ses
   observations corrigent les deductions faites sur le code statique.
7. **Tout ce qu'Hatari n'emule pas va dans `docs/hardware-tests.md`**, au fil de l'eau.
8. **Les documents vivent avec le code** : analyse de l'original, decisions datees, mesures,
   essais abandonnes (avec leurs chiffres : ils evitent de refaire le meme chemin).

## 1. Demarrer un portage (jour 1)

```bash
~/Projets/atari-port-kit/new-port.sh ~/Projets/<jeu>-falcon "Titre du jeu" JEU
```
- `TOOLS=~/Projets/beast-falcon` devant la commande : reprend les outils deja compiles.
- Remplir les `{{...}}` restants de `CLAUDE.md` et `readme.txt` (le script les liste).
- `make && scripts/shot.sh DEMO.PRG 400` : le squelette (`src/demo.s`) doit afficher un degrade
  et un carre ; `scripts/run.sh` pour jouer avec (fleches, Espace, Echap).
- Mettre l'original de cote dans `orig/` (gitignore), avec de quoi le lancer (`scripts/amiga.sh`
  pour un jeu Amiga : FS-UAE + WHDLoad ; adapter pour ST, arcade...).
- Premier commit, puis branche par grand chantier si utile.

Le squelette contient le socle eprouve : `falcon.i` (init/restauration, VGA, TT, CT60, memoire
rapide), `ikbd.i` (clavier, joystick, joypad), `lzb.i` (donnees compressees), les scripts
Hatari, les outils de test sur vraie machine (`BANCMEM`, `RASTEST`) et la doc de tests generique.
`demo.s` est le modele de boucle de jeu : a lire avant d'ecrire la boucle du jeu.

## 2. Phase 1 : analyser l'original

- **Extraire** les fichiers du jeu (format disque, compression : ex. ByteKiller pour Beast,
  `modules/amiga-analyse/bytekiller.py`) vers `assets/extracted/` (gitignore).
- **Desassembler par descente recursive** (`rdisasm.py` : suit les branchements depuis des
  points d'entree, fichier de labels "ADR nom" enrichi au fil de l'analyse). Reconstituer
  l'image memoire du jeu au lancement (`memimage.py`, ordre de chargement du loader).
- **Analyse dynamique** : etats sauvegardes de l'emulateur (FS-UAE : F12 > Save state ;
  `etat.py` extrait la chip RAM, `amiga_screen.py` reconstruit l'ecran depuis la copperlist :
  playfields, sprites). Le proprietaire fournit les etats aux endroits demandes.
- **Pieges** : le code de l'interruption VBL et les appels relatifs (`bsr`) echappent aux
  recherches par adresse ; une deduction statique est "a confirmer" tant qu'elle n'est pas vue
  (Beast : un arbre "qui revient tous les 512 px" faux, un dirigeable oublie, un puits vert au
  lieu de gris).
- Tout noter dans `docs/analysis.md` (cartes memoire, formats, routines, adresses) : c'est la
  reference de tout le reste du projet. Beast : 1200 lignes, consultees en permanence.
- **Reprendre les valeurs telles quelles** (vitesses, tables, durees en VBL de 50 Hz PAL) ; si
  l'original est NTSC (60 Hz), decider explicitement de la conversion et la noter.

## 3. Phase 2 : prototype et choix du moteur

Avant d'ecrire le jeu : un prototype du pire ecran (le plus de couches, le plus de mouvement),
mesure (`-DBENCH=1`, `scripts/bench.sh`), en deux ou trois architectures.

Reperes de Beast (parallaxe a 11 bandes + premier plan + sprites, fenetre 288x200) :
| moteur | plaine | foret dense |
|---|---|---|
| true color 16 bits (RGB565) | 26 img/s | 16 img/s |
| 8 bits plans entrelaces facon "dual playfield" | 41 img/s | 37 img/s |

Retenu pour Beast : **8 bits, plans 0-4 = fond, 5-7 = premier plan, priorite par la palette,
objets dans les index libres, decalages fins precalcules (16 versions)**. Contraintes : budget de
couleurs par couche (palette par niveau) et memoire (~4 Mo de precalculs pour la plaine).

Faits mesures qui guident le choix (Hatari, Falcon 16 MHz) :
- **La memoire est le facteur limitant**, pas les instructions : ~0,13 us par octet lu ou ecrit,
  une image de 20 ms = ~155 Ko de trafic. Copier 36 Ko = 9 ms (`move.l` ou `movem.l`, pareil).
  Il faut lire et ecrire moins d'octets ; derouler les boucles ne sert a rien.
- **Cache d'instructions de 256 octets** : une boucle deroulee qui en sort relit son code
  (fond 8,3 -> 11 ms). Garder les boucles chaudes courtes, les cas rares hors de la boucle.
- Cache de donnees : aide les lectures repetees (tuile vide relue), pas les flux.
- **Blitter** : pas de gain (CPU et Blitter attendent la ST-RAM au meme rythme).
- **DSP** : parfait pour le son ; inutile pour le rendu (pas d'acces a l'ecran).
- **Rasters du Videl** (palette ou adresse en cours de trame) : non rendus par Hatari, donc
  impossibles a construire et verifier ; peut-etre sur vrai Falcon (`RASTEST.PRG`).
- Decaler au dessin depuis la version 0 (registres, mot voisin en cache) coute presque autant
  qu'une version precalculee (8,4 contre 8,2 ms) : utile pour economiser la memoire (4 Mo).

Noter la decision, les chiffres et les alternatives dans `docs/decisions.md` (et `CLAUDE.md`).

## 4. Phase 3 : implementer, tableau par tableau

- **Boucle de jeu** (modele : `demo.s`) : ticks de 50 Hz ecoules (`clock50`, 4 au plus),
  logique par tick, puis un rendu dans l'ecran cache, `show_screen`, `vsync`, echange.
- **Variantes de compilation** (`-D`), dans le Makefile, chacune documentee dans `CLAUDE.md` :
  - `AUTOTEST=n` : joystick simule par un scenario deterministe (captures sans intervention) ;
  - depart a un endroit precis (`DEBUT`, positions, objets deja pris, etat du monde) pour
    tester un passage sans y aller a la main ;
  - `FREEZE=n` : un tick par image, puis l'image n reste (captures comparables au pixel pres) ;
  - `BENCH`, `MESURE`, `BARRE` (barre du temps de travail a l'ecran), `DEBUG_MEM` (variables
    recopiees en `$3e0` et lues par `scripts/memtrace.sh`).
  Verifier qu'une variante differe vraiment (`md5` des .PRG ; sous zsh, `$opts` n'est pas
  decoupe : `bash -c` ou `${=opts}`).
- **Verifier chaque etape par l'image** : `shot.sh` (une capture), `series.sh` (animation image par
  image), `keytest.sh` (une touche tenue + un temoin sans effet), comparaison a un etat de
  l'original (`compare_etat.py` : premier plan et fond, hors sprites, decalage horizontal).
- **Commandes relevees a chaque VBL** (`controls_read`, `ikbd.i` du squelette) : quand plusieurs ticks
  s'enchainent (25 img/s, image lente), lire l'etat du moment a chaque tick perd un appui bref (enfonce puis
  relache entre deux images) : mesure dans Beast Falcon, un appui d'une VBL donnait un coup de poing 4 fois sur 8,
  8 sur 8 avec le releve. Outils de test : feu pendant une seule VBL (`-DAPPUI_BREF=n`, compteur `$462`),
  comportement d'avant (`-DSANS_CUMUL`).
- **Rendu par couche** : fond, premier plan, objets ; ne redessiner que ce qui change (groupes
  "salis" par les objets, par ecran : avec deux ecrans alternes, chacun a deux ticks de retard).
- Donnees converties par Python (`tools-py/make_assets.py <cible>`, regles du Makefile), jamais
  a la main ; constantes partagees dans `build/data/*.i`.
- Le proprietaire joue chaque etape avant le commit et compare a l'original.

## 5. Son

Strategie de Beast (`modules/son-paula`, `docs/son.md` du module) : **executer le lecteur de
musique d'origine (code 68000) sur le 68030 et imiter la puce son sur le DSP** plutot que de
convertir la musique (approximatif).
- Le lecteur tourne a la VBL (1 % du 68030) ; ses acces au materiel (`$dff0xx` de Paula,
  DMACON, attentes actives) sont rediriges par une table de correctifs verifiee au
  desassemblage ; caches vides apres correction (`flush_caches`).
- Le DSP (`son.a56`) reechantillonne 8 voix (musique et bruitages separes) a 32780 Hz.
- TT (pas de DSP) : le 68030 fait le mixage (`son_tt.i`, DMA 8 bits 12517 Hz, anneau rempli a
  chaque VBL).
- Reference : le meme lecteur dans un emulateur 68000 en Python (`son.py`, machine68k) -> WAV,
  compare a l'enregistrement de Hatari (`scripts/sound.sh`).
Pour un autre jeu Amiga : meme principe, nouvelle table de correctifs ; pour un jeu ST (YM) :
le lecteur tourne tel quel (le Falcon a le YM2149).

## 6. Donnees et memoire

- **Un fichier .DAT par tableau**, lu pendant l'ecran de chargement comme l'original (par
  morceaux a chaque VBL : l'ecran de chargement reste anime), dans un tampon unique de la taille
  du plus grand besoin ; acces par pointeurs `dat_<fichier>` (`modules/paquets`).
- **Compression LZB** (`tools-c/lzb.c`, `src/lzb.i`) : format proche de LZ4, decompression sur
  place par tranches (~2 Mo/s sous Hatari). Beast : 30 Mo -> 9 Mo.
- **Versions decalees recalculees au chargement** plutot que stockees (`decalages.py`,
  `gen_morceau`) : 9 Mo -> 3,2 Mo ; le calcul est verifie a la construction (numpy).
- **Version 4 Mo** : memes fichiers au format compact, decalage fait au dessin, choisie au
  lancement selon la memoire libre (EmuTOS 1.4 sur 4 Mo : 3,7 Mo libres). Rendu identique.
- Verifier un chargement octet par octet : `-DDUMP` ecrit chaque paquet lu sur C:.
- **Decompression sur place** : la place necessaire est `ecart + flux` (lue dans l'en-tete), un peu plus que la
  taille decompressee (Beast STE : images de 32032 octets illisibles avec une limite de 32032 : il en fallait 32048).
- **Ecrans noirs** : les mesurer (captures toutes les 25 VBL, classees noir / ecran de chargement / jeu) ; tout lire
  pendant l'ecran de chargement (un paquet lu au premier dessin : 8 s de noir sur disquette) ; pendant un long
  chargement sans ecran prevu, une image fixe sur l'ecran du TOS (hors du tas) plutot que le noir.

## 7. Optimisation (apres la version conforme)

- **Profil par routine en jeu** (`-DMESURE=n`, macros d'appel chronometrees, Timer A ou horloge
  200 Hz), par niveau, avec un joystick simule ; `-DMESURE_1T` : un tick par image (le travail
  d'une image a 50 img/s).
- **Chaque etape garde le rendu identique** : `scripts/freeze.sh` avant/apres, `compare_png.py`
  (en RVB : les index peuvent changer). Captures **ciblees** sur ce que le changement touche ;
  la serie complete seulement pour un changement qui touche tout le rendu.
- Tenir le tableau des etapes (ms par image, par scenario) et des essais abandonnes, avec le
  pourquoi (Beast : `modules/tests-materiel/optimisation.md`, exemple de journal).
- Gains de Beast, dans l'ordre : ecrire l'ecran une seule fois (OU dans les registres), ne pas
  relire l'ecran, sauter les groupes vides ou opaques, ne recopier que les groupes salis, deux
  plans par instruction (mots longs), boucles dans le cache d'instructions, tuiles vides en
  pointeur nul. Essais perdants : tests de couverture fins (coutent plus qu'ils ne sautent),
  passe unique trop longue pour le cache.
- **Modes au choix du joueur** quand l'original ne tient pas 50 img/s : "Quality" (identique a
  l'original, cadence de l'original fixe) et "Performance" (ecarts assumes : bandeau noir, moins
  d'objets decoratifs) ; "Unlocked" (Quality a la frequence reelle) si memoire rapide.
- Cadence : 25 img/s reguliers valent mieux que 25-50 irreguliers (constat du proprietaire).
- **Images retournees fabriquees au dessin** (memoire comptee) : table de 256 octets d'octets retournes, octets lus
  a l'envers et ecrits a l'endroit (~30 cycles par octet sur 68000), seulement les variantes de couleurs dessinees,
  bord de l'image par un OU des colonnes du masque ; garder la derniere faite. Beast STE 1 Mo, marche a gauche en
  foret : 2,96 -> 2,10 VBL par image (a droite : 2,05) ; un saut (image fixe) masquait le cout.

## 8. Machines : VGA, TT030, CT60

Le socle (`falcon.i`) les gere deja ; points a respecter dans le code du jeu :
- **VGA** : modes ecrits pour RGB, convertis par `screen_mode` ; ecrans alloues avec `vga_margin`
  (`alloc_margin`) ; logique sur `clock50` (60 Hz -> 50 ticks/s) ; jamais compter les VBL. Le changement
  de mode efface tout l'ecran montre (marges comprises) a la couleur du fond du bureau (EmuTOS : blanc,
  visible en vraies couleurs) : `clear_margins` les remet en noir apres (Velocity, 2026-10-29).
- **RGB a 50 Hz** : le TOS 4.04 d'origine d'un vrai Falcon dont le bureau est en NTSC garde son bit PAL
  dans `VsetScreen(.., 3, mode)` (60 Hz : jeu et musique 20 % trop rapides ; Beast, 2026-10-23) :
  `VsetMode(mode)` apres chaque `VsetScreen` qui change de mode (`set_pal_mode`), et `measure_vbl` au
  lancement en filet (`vbl_60` si la VBL reste a 60 Hz). Hatari ne le reproduit pas.
- **TT** : meme executable ; dessiner dans des tampons `alloc_margin_tt` (memoire rapide),
  `show_screen` recopie la fenetre en TT basse ; palette via `palette_addr` ; ecrans larges
  (640 px) : un pixel sur deux ; pas de DSP (son par le 68030), pas de joypad.
- **CT60 (68060)** : pas de `mulu.l`/`divu.l` 64 bits, `movep`, `cas2`, `chk2` ;
  `flush_caches` apres modification de code (y compris le cache des branchements) ; `cpusha dc`
  avant de montrer un ecran ; attentes materielles par lectures de bus, jamais par `nop` ;
  boucle d'affichage toujours calee sur une VBL. Hatari en 68060 : verifie l'execution, pas la
  vitesse. Memoire rapide : donnees en Mxalloc mode 3 ; jamais d'ecran en memoire rapide pour le
  Videl (`fast_to_st`). Option tampons de dessin en memoire rapide : a mesurer sur vraie carte.

## 9. Tests sur vrai materiel

- `docs/hardware-tests.md` (modele generique deja rempli pour le socle) : un tableau par domaine
  (lancement, video RGB/VGA, performances, son, commandes, CT60, TT, outils M et R), colonnes
  Test / Comment / Attendu / Resultat. **Chaque fonction qui depend du materiel y ajoute ses
  tests** au moment ou elle est ecrite.
- `scripts/kit-test.sh` : le kit a copier sur la machine (jeu, variantes de mesure, outils,
  .DAT, README.TXT, TESTS.TXT en CR/LF, VERSION.TXT avec md5 et version git).
- `BANCMEM.PRG` (debits memoire, copies vers l'ecran, chunky->plans) et `RASTEST.PRG` (rasters
  du Videl) mesurent ce qu'Hatari ne sait pas : leurs resultats decident des options suivantes.

## 10. Diffusion (meme privee)

- `readme.txt` en anglais, ASCII (lisible sur le TOS) : description, configuration requise,
  installation, commandes, modes, fonctionnalites du portage, **credits** (editeur, developpeur,
  auteurs, musique, illustration de couverture ; code d'autrui execute ou transcrit ; outils).
- Versions taguees (`v0.1`...), kit de test regenere, `VERSION.TXT`.
- Jamais de donnees de l'original dans le depot (gitignore : `orig/`, `assets/extracted/`...).

## 11. Travailler avec Claude Code

- `CLAUDE.md` du projet = la memoire de travail : commandes, variantes, decisions, conventions,
  pieges. Le tenir a jour a chaque variante ou decision (Beast : ~200 lignes, utilisees a chaque
  session).
- Expliquer les choix en francais ; presenter une deduction non observee comme "a confirmer".
- Proposer le test au proprietaire avant chaque commit, et attendre son retour.
- Verifications ciblees : choisir les captures qui couvrent le changement plutot que d'enchainer
  des series completes ("on n'avance pas").
- Memoire de Claude (dossier memory du projet) : seulement ce qui n'est ni dans le code ni dans
  `CLAUDE.md` (preferences, retours, point de reprise).
- Skill `atari-port` (`~/.claude/skills/atari-port`) : rappelle cette methode dans tout projet de
  portage.

## 12. Pieges connus

**vasm**
- `elseif` toujours pris comme vrai : imbriquer `if` / `else` / `endif`.
- Expression de plusieurs symboles definis plus loin : peut etre mal calculee ; definir la
  constante apres ses composants, verifier dans un listing (`-L fichier`).
- Labels qui sont des directives (`image`...) : a eviter.
- Instructions 68040/68060 en `-m68030` : `dc.w` (ex. `cpusha dc` = `$f478`, `bc` = `$f4f8`).

**Hatari (Falcon)**
- Videl rendu d'un bloc par trame : pas de rasters, `$ff820e` ignore, `VWRAP` = largeur affichee,
  defilement fin (`$ff8264`) : compenser VWRAP d'un groupe (a confirmer sur vrai Videl).
- Pas de vol de bus par la video : mesures optimistes (surtout true color et VGA).
- 68060 : vitesse non representative. Joypad du port A : non simulable sans `--joy2`.
- La voie TOS du clavier (`Kbdvbase`/`joyvec`) n'a rien recu sous EmuTOS : lire l'IKBD soi-meme.
- EmuTOS demarre en >200 VBL (68060 : ~1000) : captures a 400 VBL minimum.
- `keydown` par la FIFO : pour les chiffres, le code envoye donne le scancode suivant.

**Materiel / TOS**
- Adresse video : `$ff8201`, `$ff8203`, puis `$ff820d` (sinon l'octet bas retombe a 0).
- MFP sous TOS : fin d'interruption logicielle (`bclr` dans ISRA/ISRB).
- Mxalloc n'efface pas : mettre les ecrans au noir ; ecrans en ST-RAM alignes sur 256.
- Debordements de dessin avant la ligne 0 ou sur les bords : prevoir des marges allouees.

**Hatari / TOS (session du 2026-10-17)**
- TOS 1.62 + `--auto` + chemin de plus de 13 caracteres (`A:\BEAST1M.PRG`) : le TOS deborde un tampon (copie du
  chemin en `$86b2`, sur une structure de l'AES) : "double bus/address error" au retour au bureau. Pas un defaut du
  jeu : nom court (`A:\BEAST.PRG`) ; non reproduit avec un programme vide, ni sous TOS 4.04 / 3.06 / EmuTOS.
- `--auto` lance le programme en moyenne resolution (STE) : il y revient en sortant, c'est normal (rendre la
  resolution trouvee ; en forcer une autre casse le bureau) ; `--tos-res` n'y change rien.
- Debogueur : `b ($adr).l ! ($adr).l :trace :file x.ini` (arret a chaque changement de valeur : qui ecrase cette
  memoire ?) ; `--debug-except bus,address,illegal,zerodiv,chk,trapv,privilege` ; le PC d'une erreur de bus peut
  etre l'adresse prechargee (desassembler autour) ; sans table de symboles (`-nosym`) les noms ne se resolvent pas :
  passer par des options de test ; `$462` (VBL du TOS) a ~250 de retard sur le compteur de Hatari.
- Disquettes : `--fastfdc off` (vitesse du vrai lecteur : ~6 Ko/s) ; changer de disquette a une VBL donnee :
  `setopt --disk-a image.st` dans le fichier d'un point d'arret `b VBL = n`.
- `keytest.sh` : avec `--fast-forward`, l'appui part apres 3,5 s reelles (des milliers de VBL) ; si Hatari a deja
  fini, la FIFO n'est plus lue (ecriture bornee dans le script) : prendre des VBL lointaines.
- Deux builds differents ne donnent pas les memes images en jeu libre (timings) : comparer des captures figees
  (`-DFIGE`), et une reference construite proprement (`git archive` / worktree), jamais les fichiers de `emu/hd`
  (perimes : `make` ne refait pas tout).
- GNU make 3.81 de macOS : vu deux fois tourner a vide (100 % CPU) apres des suppressions de fichiers : le tuer,
  relancer.

**zsh (le shell des sessions)**
- Pas de decoupage des variables (`set -- $v`, `for x in $L`) : `bash -c` ou `${=L}` ; un motif sans
  correspondance arrete la commande (`*.OVL`) : `bash -c 'shopt -s nullglob; ...'`.

**Python -> Falcon**
- numpy : toujours `.astype(">u2")` en sortie (scalaires et `np.concatenate` repassent en
  petit-boutiste).

## 13. Faire evoluer le framework

- A la fin de chaque grand chantier d'un portage : se demander ce qui est reutilisable, et le
  remonter dans le kit (code generalise et teste dans un projet cree par `new-port.sh`, ou
  simplement une ligne dans ce document). Noter la version du kit utilisee (`.kit-version`).
- `modules/` : code eprouve mais encore lie a Beast, a adapter (son Paula/DSP, paquets et
  versions decalees, analyse Amiga). Quand un deuxieme portage s'en sert, le generaliser et le
  passer dans `template/`.
- Specifique a Beast pour l'instant (a ne pas prendre pour une regle) : la fenetre 288x200,
  le moteur "dual playfield" en 8 bits, les 16 versions decalees, la musique de David Whittaker.
- Historique des changements du kit : `CHANGELOG.md`.

## 14. Cible STE (AGT, C++)

Projets freres de Beast : `~/Projets/beast-ste` (STE 4 Mo, disque dur) et `~/Projets/beast-ste-1m` (STE 1 Mo,
disquettes) ; leurs `CLAUDE.md` ont le detail. Pourquoi le STE : Hatari l'emule au cycle pres (rasters, defilement
materiel, Blitter, son DMA) : les astuces se verifient par capture, ce que le Videl sous Hatari ne permet pas.
- **Moteur** : AGT (Atari Game Tools, dml), garde tel quel dans un depot partage (`~/Projets/agtools`) ; le jeu en
  C++ (gcc 4.6.4 m68k-atari-mint) et RMAC. Liste d'affichage par le Timer B (palette et adresse video ligne par
  ligne : parallaxe par bandes en defilement materiel), objets par le Blitter, 25 img/s ; Mega STE passe a 16 MHz
  avec le cache (+ delai des entrees de liste).
- **Pieges RMAC** : etiquettes locales `.l` `.w` `.s` `.b` prises pour des suffixes de taille (`.ligne`, `.o`) ;
  expressions evaluees de gauche a droite sans priorite (`a+3*b` = `(a+3)*b`).
- **Pieges AGT** : `g_vbl` decroit ; palette a ecrire apres `shift.init()` ; `-Ofast` d'AGT triple la taille du code
  (`-O2`) ; ne lier que ce qui sert (pflib, spritelib : -67 Ko) ; scripts de donnees : exporter `AGTROOT`.
- GNU make 3.81 de macOS : `TOOLCHAIN_PREFIX` en chemin absolu ; noms de fichiers 8.3 (au-dela, Hatari lance un
  autre programme).
- **Memoire d'un STE de 1 Mo**, programme charge : TOS 1.62 ~765 Ko libres, EmuTOS ~751, TOS 2.06 ~740 ; Beast tient
  avec 11 Ko de marge sous 2.06 (version 1 Mo : sans premier plan sauf deux decors, son a mi-frequence, souterrains
  en module charge a la demande, images retournees au dessin ; `beast-ste-1m/docs/version-1mo.md`).

## 15. Version disquettes

Beast STE 1 Mo sur 3 disquettes (`beast-ste-1m/docs/disquettes.md`, `modules/disquettes/`).
- Images `.ST` de 800 Ko (80 pistes, 2 faces, 10 secteurs, FAT12, 793 clusters de 1 Ko : tous les TOS du STE) par
  `disquettes.py` ; secteur de demarrage non executable avec un numero de serie (octets 8-10) par disquette.
- Programme compresse qui se decompacte lui-meme (`compacte_prg.py` : 163 -> 67 Ko, memoire libre inchangee).
- Repartition : un ecran de chargement est lu sur la disquette encore dans le lecteur (ecrans d'entree avec le niveau
  d'avant, de sortie avec le niveau) ; fichiers communs en double si besoin.
- Changement de disquette sans touche : fichier absent -> message ("Please insert disk n") dans la bande de texte de
  l'ecran de chargement (meme fini) ou sur un ecran noir ; lecture du secteur de demarrage (`Floprd`) toutes les
  25 VBL jusqu'au bon numero ; puis **changement de support force** pour le GEMDOS (`disque.s` : `hdv_mediach` repond
  2, `hdv_rw` E_CHNG, `hdv_bpb` remet les vecteurs ; un `Dfree`) : le VBL du TOS, qui voit les changements, ne
  tourne pas sous le moteur du jeu.
- Lecteur reel sous Hatari (`--fastfdc off`) : ~6 Ko/s (la plaine de Beast : ~50 s) ; nom du programme court
  (piege TOS 1.62, section 12).

## 16. Plusieurs versions, depots freres

- **Une version par depot** quand elles divergent vraiment (Beast : STE 4 Mo / STE 1 Mo) : cloner, puis retirer de
  chaque depot ce qui sert a l'autre :
  - classer les variantes de test par leurs chaines d'`#include` (une variante qui inclut une variante) ;
  - `unifdef -DX` / `-UX` sur les sources ; il laisse les expressions composees (`defined(X) && ...`) : les
    simplifier a la main ; chercher les macros devenues orphelines (definies seulement sous la branche retiree) ;
  - verifier des programmes identiques octet pour octet (md5) contre une compilation propre ; une variante d'une
    version qui essayait une option de l'autre change : la retirer.
- **Porter d'un depot a l'autre** : passer en revue les commits depuis la derniere version commune, classer
  (concerne / ne concerne pas), faire choisir le proprietaire et noter son choix (Beast : le releve des commandes
  porte sur le Falcon, le projectile du STE garde comme l'original).
- Meme numero de version partout (V0.5) ; verifier que la police de l'ecran de titre a les chiffres du numero (le
  Falcon n'avait pas le 5).
