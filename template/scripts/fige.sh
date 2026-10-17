#!/bin/bash
# Captures de reference du rendu : le programme (variante AUTOTEST, scenario deterministe) avance
# d'un tick par image et s'arrete apres N images (-DFIGE=N), pour plusieurs N et plusieurs
# departs ; les PNG vont dans DOSSIER (defaut shots/fige). Deux dossiers -> comparer au pixel pres
# (rendu identique ?) : tools-py/compare_png.py ref autre.
# Usage : scripts/fige.sh [DOSSIER] [filtre]
# SRC=dossier : sources a assembler (ex. une copie de la version precedente : git worktree) ;
# FIGE_OPT : options de plus ; FIGE_MARGE=n : captures n VBL plus tard (chargements plus longs).
# Garder des captures CIBLEES pour un changement local ; la serie complete pour un changement
# qui touche tout le rendu.
source "$(dirname "$0")/hatari-common.sh"
OUT="${1:-$ROOT/shots/fige}"; mkdir -p "$OUT"
SRC="${SRC:-$ROOT/src}"
PRINCIPAL="${PRINCIPAL:-demo.s}"
make -C "$ROOT" -s || exit 1
# nom : VBL avant la premiere image (demarrage d'EmuTOS > 200 VBL, chargements) : options
CONFIGS=(
  "depart:350:-DAUTOTEST=1"
)
for cfg in "${CONFIGS[@]}"; do
  nom=${cfg%%:*}; reste=${cfg#*:}; vbl0=${reste%%:*}; opt=${reste#*:}
  [[ -n "$2" && "$nom" != *"$2"* ]] && continue
  for n in 40 97 150 233; do
    # shellcheck disable=SC2086
    "$ROOT/tools/bin/vasmm68k_mot" -m68030 -Ftos -nosym -quiet -I "$SRC" -I "$ROOT/src" \
      -I "$ROOT/build/data" -DFIGE=$n $opt ${FIGE_OPT} -o "${HD:-$ROOT/emu/hd}/FIGE.PRG" "$SRC/$PRINCIPAL" || exit 1
    "$ROOT/scripts/shot.sh" FIGE.PRG $((vbl0 + n * 3 + ${FIGE_MARGE:-0})) "$OUT/${nom}_$n.png" >/dev/null 2>&1 || echo "echec $nom $n"
  done
done
rm -f "${HD:-$ROOT/emu/hd}/FIGE.PRG"
ls "$OUT" | wc -l
