# atari-port-kit

Framework de portage vers Falcon030 / TT030 / CT60 (voir `README.md`, `FRAMEWORK.md`). Le
proprietaire apprend Claude Code : expliquer les choix, en francais.

- `template/` est copie tel quel par `new-port.sh` dans chaque nouveau projet : tout changement
  doit y etre **teste dans un projet cree** (scratchpad : `OUTILS=~/Projets/beast-falcon
  ./new-port.sh <dossier> "Essai"`, puis `make`, `scripts/shot.sh`, `MONITOR=vga`, `MACHINE=tt`).
- `modules/` : copies de Beast, non generalisees ; ne pas les modifier sans un portage qui s'en
  sert (les generaliser alors, et les passer dans `template/`).
- Garder `FRAMEWORK.md` court et chiffre ; noter chaque version dans `CHANGELOG.md` (tag git).
- Conventions de code : celles du `CLAUDE.md` modele (commentaires en francais sans accents,
  pieges vasm, `.astype(">u2")`).
- Le skill est dans `skill/atari-port/` ; l'installer par `ln -s` dans `~/.claude/skills/`.
