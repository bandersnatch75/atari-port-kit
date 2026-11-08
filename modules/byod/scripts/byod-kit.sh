#!/bin/bash
# Folder of the converter on a PC or a Mac, for the player (tools-py/install_pc.py, readme.txt "On a PC or a Mac"):
# the Python tools it uses and data/ (the bytecode of the recipes, the table of the packets): nothing of the original.
# Usage: scripts/byod-kit.sh [folder]   (default build/byod/beast030-convert)
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
D="${1:-$ROOT/build/byod/beast030-convert}"
make -C "$ROOT" -s build/data/recipe.i build/data/packs.i </dev/null || exit 1
rm -rf "$D"; mkdir -p "$D/tools-py" "$D/data"
for f in install_pc disks ipf recipe_engine planar painting pack shift_gen lzb; do cp "$ROOT/tools-py/$f.py" "$D/tools-py/"; done
cp "$ROOT/tools-py/state_loads.json" "$ROOT/tools-py/pal_map.json" "$D/tools-py/"
cp "$ROOT/build/data/recipe_pc.lzb" "$ROOT/build/data/recipe_names.txt" "$ROOT/build/data/packs.json" "$D/data/"
sed -n '/^On a PC or a Mac/,/^     BEAST030.PRG\./p' "$ROOT/readme.txt" > "$D/README.TXT"
echo "$D"
