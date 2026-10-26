# Migration d'un projet vers le squelette 0.3 (anglais)

Depuis la 0.3, le squelette du kit (`template/`) est en anglais : noms (etiquettes, `equ`,
options `-D`, variables des scripts), commentaires, scripts, docs modeles. Un projet cree avant
garde ses noms francais tant qu'il ne migre pas ; rien ne l'y oblige.

## Ce qui change de nom

`0.3-english.txt` : la table complete (une paire par ligne). En bref :
- `falcon.i` : `horloge50` -> `clock50`, `FEN_X0/FEN_LARG/FEN_H` -> `WIN_X0/WIN_W/WIN_H`,
  `adr_palette` -> `palette_addr`, `mode_ecran` -> `screen_mode`, `vga_marge` -> `vga_margin`,
  `mode_pal` -> `set_pal_mode`, `mesure_vbl` -> `measure_vbl`, `vider_caches` -> `flush_caches`,
  `fr_vers_st` -> `fast_to_st`, `tt_afficher` -> `tt_show`, `type_cpu` -> `cpu_type`...
- `ikbd.i` : `touches` -> `keys`, `TOUCHE_*` -> `KEY_*`, `JOY_HAUT/BAS/GAUCHE/DROITE/FEU` ->
  `JOY_UP/DOWN/LEFT/RIGHT/FIRE`, `installer_ikbd` -> `install_ikbd`, `commandes_lire` ->
  `controls_read`, `joy_tout` -> `joy_all`, `lire_pad` -> `read_pad`...
- `lzb.i` : `lzb_charger` -> `lzb_load`, `lzb_morceau` -> `lzb_chunk`.
- options : `-DFIGE` -> `-DFREEZE`, `-DSANS_MESURE_VBL` -> `-DNO_VBL_MEASURE` ; `dsp.py` ecrit
  `DSP_<NOM>_WORDS` (au lieu de `_MOTS`).
- fichiers : `scripts/fige.sh` -> `freeze.sh`, `serie.sh` -> `series.sh`, `son.sh` -> `sound.sh`,
  `tools-py/avi_son.py` -> `avi_sound.py`, `docs/analyse.md` -> `analysis.md`,
  `docs/tests-materiel.md` -> `hardware-tests.md`, `src/outils/` -> `src/utils/`.
- variables : `JEU` -> `GAME`, `PRINCIPAL` -> `MAIN_SRC`, `MOTIF` -> `PATTERN`, `SON_OPTS` ->
  `SOUND_OPTS`, `FIGE_OPT`/`FIGE_MARGE` -> `FREEZE_OPT`/`FREEZE_MARGIN` ; `new-port.sh` :
  `TOOLS=` (`OUTILS=` accepte encore).
- inchanges : `main`, `start`, `screen`, `show_screen`, `vsync`, `vbl_60`, `machine_tt`,
  `exit_msg`, `joy1`, `pad`, `BANCMEM`/`RASTEST`/`MESURES.TXT`, `AUTOTEST`, `VSETMODE_MODE`...

## Procedure (dans le projet, sur une branche propre)

1. Reference : `make`, puis md5 de tous les programmes et variantes (`md5 -r build/*.PRG
   build/tests/*.PRG`), et des captures `fige.sh` si le projet en a.
2. Essai a blanc : `~/Projets/atari-port-kit/migrate/rename.py .` : fichiers touches, collisions
   (un nouveau nom deja pris par le projet : le renommer d'abord), anciens noms restes dans des
   commentaires ou de la prose (a traduire a la main).
3. `rename.py . --write` (fichiers deplaces par `git mv`).
4. `make` : les `.PRG` doivent etre **identiques au bit pres** (vasm `-nosym` : les noms ne sont
   pas dans le programme). Une difference = un nom mal remplace ; ne pas continuer.
   Penser aux variantes assemblees hors du Makefile (scripts qui passent `-DFIGE`...).
5. Mettre a jour ce que l'outil ne voit pas : CLAUDE.md du projet (noms dans la prose hors
   `backticks`), memoires de Claude, scripts propres au projet qui construisent des noms.
6. Ensuite seulement, si le projet passe aussi en anglais : traduire les commentaires et les docs
   fichier par fichier, en verifiant les md5 a chaque lot ; les messages affiches a part (seul
   changement des `.PRG`).

Les copies du socle (`falcon.i`, `ikbd.i`...) qui ont diverge dans le projet gardent leurs
ajouts : l'outil ne fait que renommer. Pour reprendre aussi les commentaires anglais du kit,
comparer ensuite le fichier du projet a celui du kit (`diff`) et reporter a la main.
