#!/bin/bash
# Test of the 68030 converter (src/convert.i): CONVT.PRG run in Hatari (fast forward) reads the player's
# disks on drive C: (a WHDLoad install: emu/hd/INIT, DISK.1, DISK.2, copied from its folder, never
# versioned) and writes emu/hd/CONV/*.BIN; each one compared to the bit with the file of the Python model.
# Usage: scripts/conv_test.sh [VBL]   (VBL: length of the run, default 1500)
#   EDITION=pal: the PAL release (WHDLoad v2.4 install in $BEAST_PAL; references: tools-py/conv_ref.py
#   into shots/conv_ref_pal/), otherwise NTSC (orig/ShadowOfTheBeastNTSC; references: assets/extracted)
#   SOURCE=ipf BEAST_IPF=<folder>: from the 2 IPF of the release instead (DISK1.IPF, DISK2.IPF; NTSC:
#   "...(US)(Disk 1 of 2).ipf", PAL: "ShadowOfTheBeast_Disk1.ipf"; also checked: the decoded images
#   against those of the WHDLoad install, the bootblock against its Init)
#   The painting brought by the player: PAINTING.BMP made from assets/intro/tableau.png (tools-py/painting.py
#   bmp, as make_assets.py takes it); NO_PAINTING=1: without it (painting8, paintingpal must not be written)
source "$(dirname "$0")/hatari-common.sh"
[ -n "$NOMAKE" ] || make -C "$ROOT" -s build/tests/CONVT.PRG || exit 1
if [ "$EDITION" = pal ]; then
  W="$BEAST_PAL"; IPF=("$BEAST_IPF/ShadowOfTheBeast_Disk1.ipf" "$BEAST_IPF/ShadowOfTheBeast_Disk2.ipf")
  [ -e "$W/Disk.1" ] || { echo "BEAST_PAL: folder of the WHDLoad v2.4 install"; exit 1; }
  REF="$ROOT/shots/conv_ref_pal"; rm -rf "$REF"
  "$ROOT/tools/venv/bin/python" "$ROOT/tools-py/conv_ref.py" "$W" "$REF" || exit 1
  MEM="$REF/MEMJEU.BIN"
else
  W="$ROOT/orig/ShadowOfTheBeastNTSC"; IPF=("$BEAST_IPF"/*"(US)(Disk 1 of 2).ipf" "$BEAST_IPF"/*"(US)(Disk 2 of 2).ipf")
  MEM="$ROOT/assets/extracted/mem_jeu.bin"
fi
rm -f "$ROOT"/emu/hd/INIT "$ROOT"/emu/hd/DISK.? "$ROOT"/emu/hd/DISK?.IPF
if [ "$SOURCE" = ipf ]; then
  cp "${IPF[0]}" "$ROOT/emu/hd/DISK1.IPF" || exit 1
  cp "${IPF[1]}" "$ROOT/emu/hd/DISK2.IPF" || exit 1
else
  cp "$W/Init" "$ROOT/emu/hd/INIT"; cp "$W/Disk.1" "$ROOT/emu/hd/DISK.1"; cp "$W/Disk.2" "$ROOT/emu/hd/DISK.2"
fi
rm -f "$ROOT/emu/hd/PAINTING.BMP"
[ -z "$NO_PAINTING" ] && { "$ROOT/tools/venv/bin/python" "$ROOT/tools-py/painting.py" bmp \
  "$ROOT/assets/intro/tableau.png" "$ROOT/emu/hd/PAINTING.BMP" || exit 1; }
rm -rf "$ROOT/emu/hd/CONV"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on \
  --conout 2 --run-vbls "${1:-1500}" --auto "C:\\CONVT.PRG" 2>&1 | grep -a "CONVT\|missing\|unpack\|outside\|unknown" | tr -d '\r'
ok=0; bad=0
check() {   # $1 = file written by CONVT, $2 = reference [, $3: only the length of the reference compared]
  if [ ! -e "$1" ]; then echo "$(basename "$1"): not written"; bad=$((bad+1)); return; fi
  a="$1"; [ -n "$3" ] && a=<(head -c "$(stat -f %z "$2")" "$1")
  if cmp -s "$a" "$2"; then echo "$(basename "$1"): identical$3"; ok=$((ok+1))
  else echo "$(basename "$1"): DIFFERENT ($(cmp "$a" "$2" 2>&1 | head -1))"; bad=$((bad+1)); fi
}
if [ "$SOURCE" = ipf ]; then        # the IPF decoded: the images and the bootblock of the WHDLoad install
  # (the PAL disk 1 of WHDLoad leaves out the 40 unused last tracks of the IPF)
  check "$ROOT/emu/hd/CONV/IPF1.IMG" "$W/Disk.1" " (on the length of Disk.1)"
  check "$ROOT/emu/hd/CONV/IPF2.IMG" "$W/Disk.2"
  check "$ROOT/emu/hd/CONV/BOOT.BIN" "$W/Init"
fi
check "$ROOT/emu/hd/CONV/MEMJEU.BIN" "$MEM"
n_ok=$ok
if [ "$EDITION" = pal ]; then
  for f in "$REF"/[FD]*.BIN; do
    out=$(check "$ROOT/emu/hd/CONV/$(basename "$f")" "$f"); echo "$out" | grep -v ": identical$"
    case "$out" in *": identical") ok=$((ok+1)) ;; *) bad=$((bad+1)) ;; esac
  done
else
  for f in "$ROOT"/assets/extracted/jeu/3*.bin; do       # the files of the table (extract_game.py)
    n=$(basename "$f" .bin); t=$(echo "${n%_disk1}" | tr a-f A-F)
    case "$n" in *_disk1) l=D ;; *) l=F ;; esac
    out=$(check "$ROOT/emu/hd/CONV/$l$t.BIN" "$f"); echo "$out" | grep -v ": identical$"
    case "$out" in *": identical") ok=$((ok+1)) ;; *) bad=$((bad+1)) ;; esac
  done
fi
echo "files of the table: $((ok - n_ok)) identical"
# the 28 states (static_states.py, BEAST_EDITION=pal: in the NTSC layout; zone 10: BEAST_SEGMENTS=colours)
st="$ROOT/shots/static"; [ "$EDITION" = pal ] && st="$ROOT/shots/static_pal"
if true; then
  n_ok=$ok; i=0
  final=" $("$ROOT/tools/venv/bin/python" -c "import sys; sys.path.insert(0,'$ROOT/tools-py'); import rebuild_states; print(' '.join(rebuild_states.FINAL))") "
  for s in $("$ROOT/tools/venv/bin/python" -c "import json; print(' '.join(sorted(json.load(open('$ROOT/tools-py/state_loads.json')))))"); do
    r="$st/$s.bin"; case "$final" in *" $s "*) r="${st}_colours/$s.bin" ;; esac
    f="$ROOT/emu/hd/CONV/S$(printf %02d $i).BIN"       # (the 512 KB of the game)
    head -c 524288 "$r" > "$ROOT/shots/conv_state.bin"  # (macOS cmp -n: EOF at the limit)
    if [ -e "$f" ] && cmp -s "$f" "$ROOT/shots/conv_state.bin"; then ok=$((ok+1))
    else echo "$s ($(basename "$f")): DIFFERENT ($(cmp "$f" "$ROOT/shots/conv_state.bin" 2>&1 | head -1))"; bad=$((bad+1)); fi
    i=$((i+1))
  done
  rm -f "$ROOT/shots/conv_state.bin"
  echo "states: $((ok - n_ok)) identical (references: tools-py/static_states.py, zone 10 with BEAST_SEGMENTS=colours)"
fi
rm -f "$ROOT"/emu/hd/INIT "$ROOT"/emu/hd/DISK.? "$ROOT"/emu/hd/DISK?.IPF "$ROOT/emu/hd/PAINTING.BMP"
n_ok=$ok; i=0      # the outputs of the recipes (tools-py/recipe.py), compact format: the files of make_assets.py
CREF="$ROOT/shots/conv_compact"; rm -rf "$CREF"; "$ROOT/tools/venv/bin/python" "$ROOT/tools-py/packs_table.py" compact "$CREF" || exit 1
while read -r n; do
  k=$(printf %03d $i); f="$ROOT/emu/hd/CONV/C$k.BIN"; r="$CREF/$k.bin"
  [ "$EDITION" = pal ] && [ -e "$REF/$n.bin" ] && r="$REF/$n.bin"    # (PAL: its own sound banks, conv_ref.py)
  if [ -n "$NO_PAINTING" ] && { [ "$n" = painting8 ] || [ "$n" = paintingpal ]; }; then
    if [ -e "$f" ]; then echo "$n: written without PAINTING.BMP"; bad=$((bad+1)); else ok=$((ok+1)); fi
    i=$((i+1)); continue
  fi
  if [ -e "$f" ] && cmp -s "$f" "$r"; then ok=$((ok+1))
  else echo "$n ($(basename "$f")): DIFFERENT ($(cmp "$f" "$r" 2>&1 | head -1))"; bad=$((bad+1)); fi
  i=$((i+1))
done < "$ROOT/build/data/recipe_names.txt"
echo "outputs of the recipes: $((ok - n_ok)) identical to build/data, compact format (PAL: sound banks of the release)"
n_ok=$ok                # the .DAT files (tools-py/pack.py, build/lzb); PAL, no painting: references of conv_ref.py
DAT_REF="$ROOT/shots/conv_dat_ref"; rm -rf "$DAT_REF"
"$ROOT/tools/venv/bin/python" "$ROOT/tools-py/conv_ref.py" dat "$DAT_REF" ${REF:+--pal "$REF"} ${NO_PAINTING:+--no-painting} || exit 1
for d in "$ROOT"/build/data/*.DAT "$ROOT/emu/hd/SKY4.DAT"; do
  n=$(basename "$d"); r="$d"; [ -e "$DAT_REF/$n" ] && r="$DAT_REF/$n"
  if [ -e "$ROOT/emu/hd/CONV/$n" ] && cmp -s "$ROOT/emu/hd/CONV/$n" "$r"; then ok=$((ok+1))
  else echo "$n: DIFFERENT ($(cmp "$ROOT/emu/hd/CONV/$n" "$r" 2>&1 | head -1))"; bad=$((bad+1)); fi
done
echo ".DAT files: $((ok - n_ok)) identical"
echo "$ok identical, $bad different"
[ $bad -eq 0 ]
