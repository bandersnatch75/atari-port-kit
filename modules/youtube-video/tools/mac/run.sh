#!/bin/bash
# The Mac clips: the game patched for recording (record-pc.diff: --record, the autopilot; record-raylib.diff:
# controlled time, keys, audio pulled), every script in tools/scr, then the sources put back.
set -e
S="$(cd "$(dirname "$0")" && pwd)"
PC=/Users/laurent/Projets/dangerous-pc
R="$PC/build/_deps/raylib-src"
OUT="$S/../../out"

cd "$S/.." && ../.venv/bin/python3 mac/gen.py

cd "$PC"
[ -z "$(git status --porcelain)" ] || { echo "dangerous-pc has local changes"; exit 1; }
git apply "$S/record-pc.diff"
patch -p1 -N -s -d "$R" < "$S/record-raylib.diff" || true
cmake --build build -j8

mkdir -p "$OUT"
cd "$S/.."
for f in scr/0*.txt; do
    echo "=== Mac clip $(basename "$f" .txt)"
    "$PC/build/Dangerous Racing.app/Contents/MacOS/Dangerous Racing" --record "$f" "$OUT" --windowed
done

cd "$PC" && git checkout -- src
patch -p1 -R -s -d "$R" < "$S/record-raylib.diff"
cmake --build build -j8
echo "Done. Clips in out/"
