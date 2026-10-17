#!/bin/bash
# Cree un nouveau projet de portage Falcon / TT / CT60 a partir du modele (template/).
# Usage : new-port.sh DOSSIER "Titre du jeu" [JEU]
#   JEU : nom du programme (8 lettres max, majuscules ; defaut : derive du dossier)
# OUTILS=dossier d'un autre portage : copie ses outils compiles (tools/bin, EmuTOS) au lieu de
# les retelecharger ; le venv Python est toujours recree (chemins absolus).
set -e
KIT="$(cd "$(dirname "$0")" && pwd)"
DEST="$1"; TITRE="$2"
[ -n "$DEST" ] && [ -n "$TITRE" ] || { sed -n '2,6p' "$0"; exit 1; }
[ -e "$DEST" ] && [ -n "$(ls -A "$DEST" 2>/dev/null)" ] && { echo "$DEST existe deja et n'est pas vide" >&2; exit 1; }
JEU="${3:-$(basename "$DEST" | tr '[:lower:]' '[:upper:]' | tr -cd 'A-Z0-9' | cut -c1-8)}"
mkdir -p "$DEST"
cp -R "$KIT/template/." "$DEST/"
DEST="$(cd "$DEST" && pwd)"
# Remplacements connus ; les autres {{...}} restent a remplir (liste a la fin)
for f in "$DEST"/CLAUDE.md "$DEST"/readme.txt "$DEST"/docs/*.md; do
  sed -i '' -e "s|{{TITRE}}|$TITRE|g" -e "s|{{JEU}}|$JEU|g" -e "s|{{KIT}}|$KIT|g" "$f"
done
echo "$(git -C "$KIT" describe --tags --always --dirty 2>/dev/null || echo inconnu)" > "$DEST/.kit-version"
if [ -n "$OUTILS" ]; then
  mkdir -p "$DEST/tools/bin" "$DEST/emu/rom"
  cp "$OUTILS"/tools/bin/* "$DEST/tools/bin/" 2>/dev/null || true
  cp "$OUTILS"/emu/rom/emutos.img "$DEST/emu/rom/" 2>/dev/null || true
fi
"$DEST/scripts/setup-tools.sh"
git -C "$DEST" init -q
echo
echo "Projet cree : $DEST (programme $JEU.PRG ; kit $(cat "$DEST/.kit-version"))"
echo "A remplir :"; (cd "$DEST" && grep -o "{{[A-Z_]*}}" CLAUDE.md readme.txt docs/*.md | sort -u | sed "s/^/  /")
echo "Ensuite : make && scripts/shot.sh DEMO.PRG 400 (le squelette doit afficher un degrade et un carre)."
