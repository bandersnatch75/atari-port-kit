# Evolution du kit

## 0.3 (a venir)
- squelette en anglais (pour des projets publiables) : noms (`falcon.i`, `ikbd.i`, `lzb.i`, options `-D`,
  variables des scripts), commentaires, scripts, outils Python et C, docs modeles (`docs/analysis.md`,
  `docs/hardware-tests.md`), `CLAUDE.md` modele (regle : code, commentaires, docs et commits en anglais,
  explications au proprietaire en francais), `new-port.sh` (`{{TITLE}}`, `{{GAME}}`..., `TOOLS=`) ;
  `src/outils/` -> `src/utils/`, `fige.sh` -> `freeze.sh`, `serie.sh` -> `series.sh`, `son.sh` -> `sound.sh` ;
  messages des programmes en anglais ; `bancmem.s` : etiquette `text` (directive) renommee ;
- verifie : les 36 programmes et variantes d'options (DEMO, BANCMEM, RASTEST x 12 options) identiques au
  bit pres apres renommage et traduction des commentaires ; puis messages seuls changes ; sous Hatari :
  DEMO (capture), captures figees identiques au pixel pres (ancien `fige.sh` / `freeze.sh`), keytest
  (droite / temoin), BANCMEM (resultats), RASTEST ;
- `migrate/` : table des noms (`0.3-english.txt`) et outil de renommage d'un projet (`rename.py`, essai a
  blanc par defaut, collisions, anciens noms restes dans les commentaires) ; procedure : `migrate/README.md` ;
- `FRAMEWORK.md`, modules et skill : restent en francais, noms mis a jour.

## A venir
- squelette : `falcon.i` remet en noir les marges VGA apres le changement de mode du demarrage
  (`clear_margins`) : `VsetScreen` efface tout l'ecran de 320x240 a la couleur du fond du bureau (EmuTOS :
  blanc), bandes blanches au-dessus et au-dessous de l'image en vraies couleurs (en 8 bits, couleur 0 du jeu :
  invisible si elle est noire) ; de velocity-falcon c53e73c ; teste dans un projet cree (DEMO : RGB, VGA, TT)
  et dans Velocity (titre, menus, course en VGA) ; test C1 de `docs/hardware-tests.md` precise.
- `migrate/rename.py` : un nom colle a `-D` (`-DFIGE=n`) n'etait pas remplace (le `D` precedent empechait de
  le reconnaitre) : variantes assemblees sans l'option, sans erreur (captures de `freeze.sh` fausses) ;
  corrige (debut de nom : apres `-D` ou hors d'un identifiant), teste sur `-DFIGE=$n`, `-DSANS_MESURE_VBL`,
  `OPTS := -DFIGE=40`, `-DFEN_X0=0` et des temoins (`XDFIGE`, `-DFIGEX` inchanges).
- squelette : `falcon.i` force le 50 Hz en RGB (`mode_pal` : VsetMode apres le VsetScreen du demarrage ; bureau en
  NTSC sur un vrai Falcon, TOS 4.04 : 60 Hz sinon) et mesure la VBL au lancement (`mesure_vbl`, `vbl_60` si 60 Hz ;
  `-DVBL_60`, `-DSANS_MESURE_VBL`, `-DTEST_MESURE_VBL`) ; `bancmem.s` : `mode_pal` apres le passage en 16 bits ;
  `FRAMEWORK.md` section 8, test B4 de `docs/tests-materiel.md` (de beast-falcon 28de99b, verifie sur un Falcon).

## 0.2 (2026-10-17)
Enseignements de Beast v0.5 (Falcon, STE 4 Mo, STE 1 Mo sur disquettes) :
- squelette : `ikbd.i` releve les commandes a chaque VBL (`commandes_lire`, `commandes_instant`, `cmd_vbl` dans la
  file VBL du TOS, `cmd_releve`), `lire_pad` sous interruptions masquees ; `demo.s` s'en sert ; `keytest.sh` ne
  bloque plus quand Hatari a fini avant l'appui (ecriture dans la FIFO bornee) ; teste dans un projet cree
  (Falcon RGB, VGA, TT ; fleche droite contre touche temoin) ;
- `FRAMEWORK.md` : commandes a chaque VBL (mesure 4/8 -> 8/8), decompression sur place (`ecart + flux`), ecrans
  noirs pendant les chargements, images retournees au dessin, pieges Hatari/TOS (TOS 1.62 + `--auto` + chemin long,
  moyenne resolution, debogueur, `--fastfdc`, references de comparaison propres) et zsh ; nouvelles sections 14
  (cible STE, AGT), 15 (version disquettes), 16 (plusieurs versions, depots freres, unifdef) ;
- module `disquettes/` (de beast-ste-1m) : images `.ST`, PRG auto-decompactant, changement de support force,
  demande de disquette ;
- skill et README : cibles STE et disquettes.

## 0.1 (2026-10-11)
Premiere version, extraite de Shadow of the Beast v0.3 :
- methode (`FRAMEWORK.md`) ;
- squelette : `falcon.i` (fenetre parametrable : `FEN_X0`, `FEN_LARG`, `FEN_H`), `ikbd.i`
  (+ `JOY_*`, `TOUCHE_ESPACE`), `lzb.i` (nouveau : `lzb_charger`, d'un coup), `demo.s` (nouveau),
  scripts generalises (`fige.sh`, `kit-test.sh`, `memtrace.sh`, `bench.sh`, `amiga.sh`) ;
- modules a adapter : son Paula/DSP + TT, paquets par tableau et versions decalees, analyse Amiga,
  docs de Beast en exemple ;
- skill Claude Code `atari-port`.
