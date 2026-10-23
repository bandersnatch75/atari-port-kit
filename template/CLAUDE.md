# {{TITRE}} -> Atari Falcon030 / TT030

Portage personnel (non distribue) de {{TITRE}} ({{MACHINE_ORIGINE}}, {{EDITEUR}} {{ANNEE}}) vers
l'Atari Falcon030 (puis TT030, CT60), teste sous Hatari sur macOS. Projet construit avec
l'atari-port-kit ({{KIT}}) : la methode est dans `{{KIT}}/FRAMEWORK.md`. Expliquer les choix, en
francais.

## Commandes
- `make` : assemble `src/*.s` -> `build/{{JEU}}.PRG` (le jeu) et `build/tests/*.PRG` (variantes
  de test, outils), donnees generees dans `build/data/` ; tout est copie dans `emu/hd/` (= disque
  C: du Falcon, a plat).
- `scripts/run.sh [PROG.PRG]` : Hatari en fenetre (usage interactif) ; `JOYPAD=1` : joypad A
  emule au clavier.
- `scripts/shot.sh [PROG.PRG] [VBL] [out.png]` : capture sans fenetre apres N VBL (50/s), dans
  `shots/`. **Toujours l'utiliser pour verifier un changement visuel**, puis lire le PNG. Le boot
  EmuTOS prend >200 VBL : capturer a 400 minimum.
- `scripts/serie.sh PROG.PRG VBL NOMBRE [PAS]` : serie de captures (animation image par image,
  avec une variante AUTOTEST).
- `scripts/keytest.sh PROG.PRG CODE` : maintient une touche (code ST decimal, 77 = droite) et
  capture 2 images. Toujours faire un temoin avec une touche sans effet (30 = A).
- `scripts/fige.sh [dossier]` : captures de reference (`-DFIGE=n`) ; `tools-py/compare_png.py ref
  autre` : rendu identique au pixel pres ?
- `scripts/bench.sh PROG.PRG` : mesure ecrite sur la console TOS (Hatari `--conout 2`).
  **Profiler avant d'optimiser.**
- `scripts/son.sh PROG.PRG [VBL] [out.wav]` : enregistre le son (AVI de Hatari -> WAV).
- `scripts/memtrace.sh PROG.PRG VBL...` : memoire `$3e0-$3ff` d'une version `-DDEBUG_MEM`.
- `scripts/kit-test.sh` : kit pour une vraie machine dans `kit-test/` ; **tests sur vrai materiel :
  `docs/tests-materiel.md`, a enrichir a chaque fonction qui depend du materiel**.
- `scripts/amiga.sh` : l'original dans FS-UAE (si Amiga) ; F12 > Save state pour l'analyse.
- `scripts/setup-tools.sh` : reinstalle les outils (vasm, vlink, a56, EmuTOS, venv Python).
- Variantes : {{VARIANTES}} (liste tenue a jour : nom, options, a quoi elle sert).

## Outils
- Assembleur : vasm (syntaxe Motorola, `tools/bin/vasmm68k_mot`), sortie TOS directe (`-Ftos`).
- DSP56001 : a56 (`tools/bin/a56`), via `tools-py/dsp.py`. a56 : pas d'etiquettes locales,
  `movec` pour les registres `m`, registre d'adresse utilisable une instruction apres son
  chargement (pipeline).
- Emulateur : `/Applications/Hatari.app` (v2.6.1). Options dans `scripts/hatari-common.sh` :
  Falcon 16 MHz, 14 Mo, RGB PAL 50 Hz, EmuTOS 1.4 FR. `MONITOR=vga`, `MACHINE=tt`,
  `CPULEVEL=6 CPUCLOCK=32` (68060), `MEMSIZE=4`, `HATARI_EXTRA="--addr24 off --ttram 64"`.
- Python : `tools/venv/bin/python` (capstone, pillow, numpy). Outils dans `tools-py/`.
- Original : {{ORIGINE_OUTILS}} (emulateur, archive, ou est le jeu d'origine).
- Analyse de l'original : `docs/analyse.md` (a tenir a jour).

## Arborescence
- `src/` : sources assembleur 68030 (`falcon.i`, `ikbd.i`, `lzb.i` : socle du kit)
- `scripts/` : build, lancement, captures, mesures
- `tools-py/`, `tools-c/` : outils d'analyse, de conversion, de compression
- `docs/` : analyse de l'original, decisions, mesures, tests sur vrai materiel
- `orig/`, `assets/extracted/`, `assets/etat/`, `emu/amiga/` : donnees du jeu original, etats
  sauvegardes, ROM - **gitignore, ne jamais committer**

## Decisions d'architecture (a respecter)
1. **Logique du jeu a 50 Hz fixe**, independante de l'affichage : un "tick" par VBL de 50 Hz
   (`horloge50`). Toutes les vitesses, timers et animations en ticks de 50 Hz (on reprend les
   valeurs de l'original telles quelles). Ne jamais ecrire de logique "par image affichee".
2. **Rendu separe de la logique**, organise par couche : la logique produit un etat, le rendu le
   dessine. Passer de 25 a 50 img/s doit rester un travail sur le rendu seul.
3. **Moteur** : {{MOTEUR}} (decision prise apres prototype mesure : voir `docs/prototype.md`).
4. **Feuille de route** : d'abord une version conforme a l'original (14 Mo, peu de compromis),
   rendu de reference "Quality" identique au pixel pres ; puis variante 4 Mo, 50 img/s, TT, CT60.
   Ne pas fermer ces portes (donnees precalculables au chargement, rendu par couche).
{{DECISIONS}}

## Moniteur VGA, TT030, CT60
Socle commun (`falcon.i`, voir le kit) : le jeu est ecrit pour RGB/TV PAL 50 Hz, converti au
lancement pour le VGA (`mode_ecran`, `vga_marge`, `horloge50` sur `$4ba`/4, `vsync` saute une VBL
sur 6). Bureau en NTSC (vrai Falcon, TOS 4.04 d'origine) : `VsetScreen(.., 3, mode)` garde le bit PAL
du bureau (60 Hz : logique et musique 20 % trop rapides) ; `mode_pal` (falcon.i : VsetMode apres
chaque VsetScreen qui change de mode) remet le 50 Hz. Filet : `mesure_vbl` (au lancement) compte 25 VBL
sur le Timer C et met `vbl_60` comme en VGA (`vbl_mesure` ; `-DVBL_60`, `-DSANS_MESURE_VBL`,
`-DTEST_MESURE_VBL` : resultat en `$3e0`, `scripts/memtrace.sh` : 100 en RGB, ~84 en VGA). TT : meme executable (cookie `_MCH`, `machine_tt`), dessin en 320x200 recopie en TT basse
(`tt_afficher`), palette via `adr_palette` (jamais `$ff9800` directement). CT60 : `vider_caches`,
`cpusha dc` avant chaque changement d'ecran, pas d'instruction absente du 68060 (`mulu.l` 64 bits,
`movep`...). Ne jamais donner au Videl l'adresse d'un tampon en memoire rapide (`fr_vers_st`).

## Limites de Hatari (Falcon) a connaitre
Rendu Videl d'un bloc par trame : pas d'effet raster (palette ou adresse en cours de trame sans
effet), `$ff820e` ignore, `VWRAP` pris comme largeur affichee, pas de vol de bus par la video
(mesures optimistes), vitesse d'un 68060 non representative, joypad non simulable (port A). Le
moteur rend chaque image en logiciel ; le reste se verifie sur vrai materiel (`RASTEST.PRG`,
`BANCMEM.PRG`, `docs/tests-materiel.md`).

## Conventions Falcon
- Fenetre visible : {{FENETRE}} (`FEN_X0`, `FEN_LARG`, `FEN_H` de `falcon.i`) ; tout dessin
  decoupe a la fenetre.
- Video 8 bits 320x200 : plans entrelaces (8 mots par groupe de 16 px, 320 octets par ligne), mode
  VsetMode `$23` (BPS8|PAL), palette sauvee/restauree. Ecrans en ST-RAM (Mxalloc mode 0), alignes
  sur 256 ; donnees en n'importe quelle memoire (mode 3).
- Chaque programme fait `include "falcon.i"` et definit `main` (a6 = ecran, superviseur).
- Clavier et joystick : `src/ikbd.i` (interruption ACIA) : `joy1`, `touches`, `joy_tout`. La voie
  TOS (`Kbdvbase`/`joyvec`) n'a rien recu dans Hatari + EmuTOS.
- Constantes partagees Python/assembleur : generees dans `build/data/*.i`, jamais recopiees.
- Donnees numpy vers le Falcon : toujours `.astype(">u2")` (un scalaire ou un `np.concatenate`
  repasse en petit-boutiste).
- Donnees par tableau (`.DAT` compresses, `lzb.i`), lues pendant les ecrans de chargement comme
  l'original ; le code y accede par des pointeurs.
- vasm : **ne pas utiliser `elseif`** (toujours pris comme vrai) ; une expression de plusieurs
  symboles definis plus loin peut etre mal calculee (verifier dans un listing `-L`) ; eviter les
  labels qui sont des directives (`image`...) ; verifier qu'une variante differe (`md5` des .PRG).
- Adresse video : ecrire `$ff8201`, `$ff8203`, puis `$ff820d` (sinon l'octet bas est remis a 0).
- MFP sous TOS : fin d'interruption logicielle (`bclr #n,$fffffa0f/11`).
- Commentaires du code en francais, sans accents (compatibilite outils).
