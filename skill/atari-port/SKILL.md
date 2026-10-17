---
name: atari-port
description: Methode et squelette pour porter un jeu (Amiga, ST, arcade...) vers l'Atari Falcon030, le TT030 ou un Falcon accelere (CT60), en assembleur 68030 verifie sous Hatari, et reperes pour une version STE (AGT, C++) ou sur disquettes. A utiliser pour demarrer un nouveau projet de portage Atari, ou pour travailler dans un projet cree par l'atari-port-kit (fichier .kit-version a la racine, ou CLAUDE.md qui cite l'atari-port-kit) : organisation, boucle de jeu, verification par captures, mesures, tests sur vrai materiel, diffusion.
---

# Portage vers Falcon / TT / CT60 (atari-port-kit)

Le kit est dans `~/Projets/atari-port-kit` (depot git). **Lire `FRAMEWORK.md`** avant de
proposer une organisation, un moteur ou une optimisation : il contient les principes, les
phases, les reperes mesures et les pieges deja rencontres (Shadow of the Beast).

## Nouveau portage
1. Demander (si absent de la demande) : titre, machine d'origine, dossier, nom du programme
   (8 lettres), et ou est l'original.
2. Creer le projet :
   `OUTILS=~/Projets/beast-falcon ~/Projets/atari-port-kit/new-port.sh <dossier> "<Titre>" <JEU>`
   (sans `OUTILS` si ce dossier n'existe pas : les outils sont telecharges et compiles).
3. Verifier le squelette : `make && scripts/shot.sh DEMO.PRG 400`, lire le PNG (degrade + carre).
4. Remplir avec le proprietaire les `{{...}}` de `CLAUDE.md` et `readme.txt` (credits : editeur,
   developpeur, auteurs, musique, couverture).
5. Suivre les phases de `FRAMEWORK.md` : analyse de l'original -> prototype mesure du pire ecran
   et choix du moteur (note dans `docs/decisions.md`) -> implementation tableau par tableau.

## Dans un projet existant du kit
- Respecter les decisions d'architecture du `CLAUDE.md` du projet (logique a 50 Hz par
  `horloge50`, rendu separe, version conforme d'abord, rendu de reference identique au pixel).
- Commandes du jeu par `commandes_lire` (ikbd.i : releve a chaque VBL, les appuis brefs ne se perdent pas).
- Verifier tout changement visuel par capture (`scripts/shot.sh`, `serie.sh`, `fige.sh` +
  `tools-py/compare_png.py`), avec des captures ciblees ; profiler avant d'optimiser.
- Toute fonction qui depend du materiel : ajouter ses tests dans `docs/tests-materiel.md`.
- Proposer au proprietaire de tester avant chaque commit ; une deduction non observee est
  "a confirmer".
- Tenir `CLAUDE.md` (variantes `-D`, commandes) et `docs/` a jour au fil du travail.

## Versions STE et disquettes
Cible STE (AGT, C++), version 1 Mo, plusieurs disquettes, depots freres : `FRAMEWORK.md` sections 14 a 16,
`modules/disquettes/` ; projets de reference `~/Projets/beast-ste` (4 Mo) et `~/Projets/beast-ste-1m` (1 Mo).

## Faire evoluer le kit
Quand un chantier produit quelque chose de reutilisable (code du socle, script, outil, piege,
repere chiffre) : le proposer pour le kit. Code : generaliser dans `template/`, tester dans un
projet cree par `new-port.sh` (Falcon RGB, `MONITOR=vga`, `MACHINE=tt`), noter dans
`CHANGELOG.md`. Connaissance : une ligne dans `FRAMEWORK.md`. Les `modules/` (code de Beast lie
a son contexte) passent dans `template/` quand un deuxieme portage s'en sert.
