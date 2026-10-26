#!/bin/bash
# Creates a new Falcon / TT / CT60 port project from the model (template/).
# Usage: new-port.sh FOLDER "Title of the game" [GAME]
#   GAME: name of the program (8 letters max, upper case; default: derived from the folder)
# TOOLS=folder of another port: copies its built tools (tools/bin, EmuTOS) instead of
# downloading them again; the Python venv is always recreated (absolute paths).
set -e
KIT="$(cd "$(dirname "$0")" && pwd)"
DEST="$1"; TITLE="$2"
[ -n "$DEST" ] && [ -n "$TITLE" ] || { sed -n '2,6p' "$0"; exit 1; }
[ -e "$DEST" ] && [ -n "$(ls -A "$DEST" 2>/dev/null)" ] && { echo "$DEST already exists and is not empty" >&2; exit 1; }
GAME="${3:-$(basename "$DEST" | tr '[:lower:]' '[:upper:]' | tr -cd 'A-Z0-9' | cut -c1-8)}"
TOOLS="${TOOLS:-$OUTILS}"   # (OUTILS: former name of the variable)
mkdir -p "$DEST"
cp -R "$KIT/template/." "$DEST/"
DEST="$(cd "$DEST" && pwd)"
# Known replacements; the other {{...}} remain to be filled in (list at the end)
for f in "$DEST"/CLAUDE.md "$DEST"/readme.txt "$DEST"/docs/*.md; do
  sed -i '' -e "s|{{TITLE}}|$TITLE|g" -e "s|{{GAME}}|$GAME|g" -e "s|{{KIT}}|$KIT|g" "$f"
done
echo "$(git -C "$KIT" describe --tags --always --dirty 2>/dev/null || echo unknown)" > "$DEST/.kit-version"
if [ -n "$TOOLS" ]; then
  mkdir -p "$DEST/tools/bin" "$DEST/emu/rom"
  cp "$TOOLS"/tools/bin/* "$DEST/tools/bin/" 2>/dev/null || true
  cp "$TOOLS"/emu/rom/emutos.img "$DEST/emu/rom/" 2>/dev/null || true
fi
"$DEST/scripts/setup-tools.sh"
git -C "$DEST" init -q
echo
echo "Project created: $DEST (program $GAME.PRG; kit $(cat "$DEST/.kit-version"))"
echo "To fill in:"; (cd "$DEST" && grep -o "{{[A-Z_]*}}" CLAUDE.md readme.txt docs/*.md | sort -u | sed "s/^/  /")
echo "Then: make && scripts/shot.sh DEMO.PRG 400 (the skeleton must show a gradient and a square)."
