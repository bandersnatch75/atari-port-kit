#!/bin/bash
# Lance un programme de mesure (assemble avec -DBENCH=1) sans fenetre et affiche son resultat,
# ecrit sur la console TOS (capturee par Hatari --conout 2).
# Usage : scripts/bench.sh PROG.PRG [VBL max] ; MOTIF : lignes gardees (regexp, defaut "MESURE|images/s")
source "$(dirname "$0")/hatari-common.sh"
PRG="$1"; VBL="${2:-1500}"
make -C "$ROOT" -s || exit 1
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound off --fast-forward on --conout 2 --run-vbls "$VBL" --auto "C:\\$PRG" 2>/dev/null \
  | tr -d '\r' | grep -a -E "${MOTIF:-MESURE|images/s}" || { echo "pas de resultat (augmenter VBL ?)" >&2; exit 1; }
