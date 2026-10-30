# Migrating a project to the 0.3 skeleton (English)

Since 0.3 the kit's skeleton (`template/`) is in English: names (labels, `equ`,
`-D` options, script variables), comments, scripts, template docs. A project created before
keeps its French names as long as it does not migrate; nothing forces it to.

## What changes name

`0.3-english.txt`: the complete table (one pair per line). In short:
- `falcon.i`: `horloge50` -> `clock50`, `FEN_X0/FEN_LARG/FEN_H` -> `WIN_X0/WIN_W/WIN_H`,
  `adr_palette` -> `palette_addr`, `mode_ecran` -> `screen_mode`, `vga_marge` -> `vga_margin`,
  `mode_pal` -> `set_pal_mode`, `mesure_vbl` -> `measure_vbl`, `vider_caches` -> `flush_caches`,
  `fr_vers_st` -> `fast_to_st`, `tt_afficher` -> `tt_show`, `type_cpu` -> `cpu_type`...
- `ikbd.i`: `touches` -> `keys`, `TOUCHE_*` -> `KEY_*`, `JOY_HAUT/BAS/GAUCHE/DROITE/FEU` ->
  `JOY_UP/DOWN/LEFT/RIGHT/FIRE`, `installer_ikbd` -> `install_ikbd`, `commandes_lire` ->
  `controls_read`, `joy_tout` -> `joy_all`, `lire_pad` -> `read_pad`...
- `lzb.i`: `lzb_charger` -> `lzb_load`, `lzb_morceau` -> `lzb_chunk`.
- options: `-DFIGE` -> `-DFREEZE`, `-DSANS_MESURE_VBL` -> `-DNO_VBL_MEASURE`; `dsp.py` writes
  `DSP_<NAME>_WORDS` (instead of `_MOTS`).
- files: `scripts/fige.sh` -> `freeze.sh`, `serie.sh` -> `series.sh`, `son.sh` -> `sound.sh`,
  `tools-py/avi_son.py` -> `avi_sound.py`, `docs/analyse.md` -> `analysis.md`,
  `docs/tests-materiel.md` -> `hardware-tests.md`, `src/outils/` -> `src/utils/`.
- variables: `JEU` -> `GAME`, `PRINCIPAL` -> `MAIN_SRC`, `MOTIF` -> `PATTERN`, `SON_OPTS` ->
  `SOUND_OPTS`, `FIGE_OPT`/`FIGE_MARGE` -> `FREEZE_OPT`/`FREEZE_MARGIN`; `new-port.sh`:
  `TOOLS=` (`OUTILS=` still accepted).
- unchanged: `main`, `start`, `screen`, `show_screen`, `vsync`, `vbl_60`, `machine_tt`,
  `exit_msg`, `joy1`, `pad`, `BANCMEM`/`RASTEST`/`MESURES.TXT`, `AUTOTEST`, `VSETMODE_MODE`...

## Procedure (in the project, on a clean branch)

1. Reference: `make`, then the md5 of every program and variant (`md5 -r build/*.PRG
   build/tests/*.PRG`), and `fige.sh` captures if the project has them.
2. Dry run: `~/Projets/atari-port-kit/migrate/rename.py .`: files touched, collisions
   (a new name already taken by the project: rename it first), old names left in
   comments or prose (to translate by hand).
3. `rename.py . --write` (files moved by `git mv`).
4. `make`: the `.PRG` must be **identical to the bit** (vasm `-nosym`: the names are
   not in the program). A difference = a name wrongly replaced; do not go on.
   Think of the variants assembled outside the Makefile (scripts that pass `-DFIGE`...).
5. Update what the tool does not see: the project's CLAUDE.md (names in the prose outside
   backticks), Claude's memories, the project's own scripts that build names.
6. Only then, if the project also goes to English: translate the comments and the docs
   file by file, checking the md5 at each batch; the displayed messages separately (the only
   change of the `.PRG`).

The copies of the base (`falcon.i`, `ikbd.i`...) that diverged in the project keep their
additions: the tool only renames. To take the kit's English comments too,
then compare the project's file with the kit's (`diff`) and carry them over by hand.
