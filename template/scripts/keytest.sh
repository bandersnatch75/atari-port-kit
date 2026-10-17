#!/bin/bash
# Test clavier automatique : lance un programme sans fenetre, maintient une touche enfoncee
# (via la FIFO de commandes de Hatari) et capture deux images pour verifier l'effet.
# Usage : scripts/keytest.sh PROG.PRG CODE_TOUCHE [VBL_A] [VBL_B]
#   CODE_TOUCHE : code de touche ST en decimal (77 = fleche droite, 75 = fleche gauche)
# Ecrit shots/key_a.png et shots/key_b.png ; affiche si elles different.
source "$(dirname "$0")/hatari-common.sh"
PRG="$1"; KEY="$2"; VA="${3:-1100}"; VB="${4:-1150}"
make -C "$ROOT" -s || exit 1
T="$(mktemp -d)"; F="$T/fifo"
A="$ROOT/shots/key_a.png"; B="$ROOT/shots/key_b.png"; rm -f "$A" "$B"
printf 'screenshot %s\n' "$A" > "$T/a.ini"
printf 'screenshot %s\n' "$B" > "$T/b.ini"
printf 'b VBL = %s :trace :once :file %s\nb VBL = %s :trace :once :file %s\n' \
  "$VA" "$T/a.ini" "$VB" "$T/b.ini" > "$T/i.ini"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound off --fast-forward on --cmd-fifo "$F" --parse "$T/i.ini" \
  --run-vbls $((VB + 20)) --auto "C:\\$PRG" > "$T/log" 2>&1 &
PID=$!
for i in $(seq 1 50); do [ -p "$F" ] && break; perl -e 'select(undef,undef,undef,0.1)'; done
perl -e 'select(undef,undef,undef,3.5)'   # attendre que le programme soit lance
# (ecriture limitee a 2 s : si Hatari a deja fini -- VBL_B atteinte en moins de 3,5 s avec --fast-forward --,
#  personne ne lit plus la FIFO et un simple echo bloquerait le script ; prendre alors des VBL plus lointaines)
perl -e 'alarm 2; open(my $f, ">", $ARGV[0]) or exit 1; print $f "hatari-event keydown $ARGV[1]\n"' "$F" "$KEY" \
  || echo "touche non envoyee (Hatari deja termine ? VBL_A / VBL_B plus grandes)" >&2
wait $PID
if [ ! -f "$A" ] || [ ! -f "$B" ]; then tail -20 "$T/log" >&2; echo "captures manquantes" >&2; exit 1; fi
cmp -s "$A" "$B" && echo "images identiques" || echo "images differentes"
rm -rf "$T"
