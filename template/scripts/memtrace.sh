#!/bin/bash
# Lance un programme sans fenetre ni son et affiche une zone de memoire a chaque VBL donnee
# (variables recopiees par une version -DDEBUG_MEM, ex. en $3e0-$3ff : memoire basse libre).
# Usage : scripts/memtrace.sh PROG.PRG VBL1 [VBL2 ...] ; ZONE="\$3e0-\$400" par defaut
source "$(dirname "$0")/hatari-common.sh"
PRG=$1; shift
ZONE="${ZONE:-\$3e0-\$400}"
T="$(mktemp -d)"; : > "$T/i.ini"; echo "m $ZONE" > "$T/m.ini"
MAX=0
for v in "$@"; do
  echo "b VBL = $v :trace :once :file $T/m.ini" >> "$T/i.ini"
  [ "$v" -gt "$MAX" ] && MAX=$v
done
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off \
  --fast-forward on --parse "$T/i.ini" --run-vbls $((MAX + 5)) --auto "C:\\$PRG" > "$T/log.txt" 2>&1
grep -a -i -E "^[0-9A-F]{8}:" "$T/log.txt" | cut -c1-58
rm -rf "$T"
