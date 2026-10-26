# atari-port-kit

Framework personnel pour porter des jeux vers l'Atari Falcon030, le TT030 et les Falcon
acceleres (CT60), en assembleur 68030, verifies sous Hatari. Issu du portage de Shadow of the
Beast (`~/Projets/beast-falcon`, version 0.3) ; depuis la 0.2, aussi les enseignements de ses
versions STE (AGT, C++ : `~/Projets/beast-ste`, 4 Mo ; `~/Projets/beast-ste-1m`, 1 Mo sur 3
disquettes).

| | contenu |
|---|---|
| `FRAMEWORK.md` | **la methode** : principes, phases, reperes chiffres, pieges, collaboration avec Claude |
| `new-port.sh` | cree un projet a partir du modele |
| `template/` | le squelette d'un projet : socle 68030 teste, scripts Hatari, outils, docs modeles |
| `modules/` | code eprouve dans Beast mais encore lie a lui : a adapter (voir leur README) |
| `skill/atari-port/` | skill Claude Code (installe dans `~/.claude/skills/atari-port`) |
| `CHANGELOG.md` | evolution du kit |

## Demarrer

```bash
TOOLS=~/Projets/beast-falcon ~/Projets/atari-port-kit/new-port.sh ~/Projets/xxx-falcon "Titre" XXX
cd ~/Projets/xxx-falcon && make && scripts/shot.sh DEMO.PRG 400
```
(`TOOLS` : reprend les outils compiles d'un autre portage ; sans lui, `setup-tools.sh` les
telecharge et les compile : vasm, vlink, a56, EmuTOS, venv Python.)

## Le squelette (template/)

- `src/falcon.i` : demarrage, mode video (RGB/VGA converti), ecrans (marges VGA, TT, memoire
  rapide), `show_screen`, `vsync`, `clock50` (logique a 50 Hz partout), TT basse, caches
  68040/68060, cookies. Fenetre recopiee parametrable (`WIN_X0`, `WIN_W`, `WIN_H`).
- `src/ikbd.i` : clavier, joystick (IKBD direct), joypad Jaguar/STE du port A ; `controls_read`
  (commandes du tick, relevees aussi a chaque VBL : un appui bref n'est pas perdu).
- `src/lzb.i` : chargement + decompression sur place des .DAT (`tools-c/lzb.c`).
- `src/demo.s` : modele de boucle de jeu (ticks de 50 Hz, rendu separe, AUTOTEST, FREEZE).
- `src/utils/` : `BANCMEM.PRG` (debits memoire), `RASTEST.PRG` (rasters du Videl).
- `scripts/` : `run`, `shot`, `series`, `keytest`, `freeze`, `bench`, `memtrace`, `sound`,
  `kit-test`, `amiga`, `setup-tools`, `hatari-common` (Falcon, `MONITOR=vga`, `MACHINE=tt`,
  `CPULEVEL=6`, `MEMSIZE=4`).
- `tools-py/` : `compare_png`, `avi_sound`, `dsp` (a56 -> Dsp_ExecProg), `c2p_gen`, `planar`,
  `bitview`, `disasm`, `make_demo` (modele de convertisseur de donnees).
- `docs/` : `hardware-tests.md` (tests generiques du socle), `analysis.md`, `decisions.md`.
- `CLAUDE.md`, `readme.txt` : modeles (`{{...}}` a remplir).

Depuis la 0.3, le squelette est en anglais (noms, commentaires, scripts, docs modeles) : un
projet peut se publier tel quel. La methode (`FRAMEWORK.md`), les modules et le skill restent en
francais. Projet cree avant la 0.3 : `migrate/README.md` (renommage outille, verifie au md5).

Verifie le 2026-10-11 (Hatari 2.6.1, EmuTOS 1.4) : Falcon RGB et VGA, TT, fenetre 288 et 320 px,
captures `freeze.sh` identiques d'un lancement a l'autre ; `BANCMEM` et `RASTEST` assembles.
