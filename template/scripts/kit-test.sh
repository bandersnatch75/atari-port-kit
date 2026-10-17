#!/bin/bash
# Prepare le kit de test pour une vraie machine (docs/tests-materiel.md) dans kit-test/ (ou
# DOSSIER) : le programme, ses variantes de test, les outils, les .DAT, le readme et la liste
# des tests (texte CR/LF), et VERSION.TXT (md5 + version git).
# Usage : scripts/kit-test.sh [DOSSIER]
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/kit-test}"
JEU="${JEU:-DEMO}"; PRINCIPAL="${PRINCIPAL:-demo.s}"
VASM="$ROOT/tools/bin/vasmm68k_mot -m68030 -Ftos -nosym -quiet -I $ROOT/src -I $ROOT/build/data"
make -C "$ROOT" -s || exit 1
rm -rf "$OUT"; mkdir -p "$OUT"
cp "$ROOT/build/$JEU.PRG" "$ROOT/build/tests/BANCMEM.PRG" "$ROOT/build/tests/RASTEST.PRG" "$OUT/"
# nom : options (variantes du programme principal pour la vraie machine, ex. barre de mesure)
VARIANTES=(
)
for v in "${VARIANTES[@]}"; do
  # shellcheck disable=SC2086
  $VASM ${v#*:} -o "$OUT/${v%%:*}.PRG" "$ROOT/src/$PRINCIPAL" || exit 1
done
cp "$ROOT"/emu/hd/*.DAT "$OUT/" 2>/dev/null
sed 's/$/\r/' "$ROOT/docs/tests-materiel.md" > "$OUT/TESTS.TXT"
[ -f "$ROOT/readme.txt" ] && sed 's/$/\r/' "$ROOT/readme.txt" > "$OUT/README.TXT"
( cd "$OUT" && md5 -r *.PRG > VERSION.TXT; git -C "$ROOT" describe --tags --always --dirty >> VERSION.TXT )
ls -la "$OUT"; du -sh "$OUT"
