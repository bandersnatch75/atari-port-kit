#!/bin/bash
# Test of the installation program (src/install.s): a folder as the player has it (the game, INSTALL.PRG, the disks)
# -> its .DAT files compared to those of the Python model, the game started from them.
# Usage: scripts/install_test.sh CASE   (default whd)
#   whd: WHDLoad install, NTSC, with PAINTING.BMP   nopaint: without    badbmp: PAINTING.BMP of a wrong size (ignored)
#   ipf (BEAST_IPF=<folder>): the 2 IPF, NTSC       pal (BEAST_PAL=<WHDLoad v2.4>): the PAL release
#   corrupt: a byte of DISK.2 changed, corrupt2: a byte of a music: refused, nothing installed   none: no disks   again: replaces .DAT files
#   MEMSIZE=4: at 4 MB. INSTALL_AUTO variant: no key waited for. shots/install/: the folder
source "$(dirname "$0")/hatari-common.sh"
CASE="${1:-whd}"
make -C "$ROOT" -s build/BEAST030.PRG build/INSTALL.PRG </dev/null || exit 1
HDI="$ROOT/shots/install"; rm -rf "$HDI"; mkdir -p "$HDI"
"$ROOT/tools/bin/vasmm68k_mot" -m68030 -Ftos -nosym -quiet -I "$ROOT/src" -I "$ROOT/build/data" -DINSTALL_AUTO -o "$HDI/INSTALL.PRG" "$ROOT/src/install.s" || exit 1
cp "$ROOT/build/BEAST030.PRG" "$ROOT/build/tests/BEASTT.PRG" "$HDI/"
W="$ROOT/orig/ShadowOfTheBeastNTSC"; REF=""; NOP=""
case "$CASE" in
  pal) W="$BEAST_PAL"; REF="$ROOT/shots/conv_ref_pal"; rm -rf "$REF"
       "$ROOT/tools/venv/bin/python" "$ROOT/tools-py/conv_ref.py" "$W" "$REF" </dev/null || exit 1 ;;
esac
case "$CASE" in
  ipf) cp "$BEAST_IPF"/*"(US)(Disk 1 of 2).ipf" "$HDI/DISK1.IPF"; cp "$BEAST_IPF"/*"(US)(Disk 2 of 2).ipf" "$HDI/DISK2.IPF" ;;
  none) ;;
  *) cp "$W/Init" "$HDI/INIT"; cp "$W/Disk.1" "$HDI/DISK.1"; cp "$W/Disk.2" "$HDI/DISK.2" ;;
esac
case "$CASE" in
  corrupt) printf '\xa5' | dd of="$HDI/DISK.2" bs=1 seek=300000 conv=notrunc 2>/dev/null ;;
  again) echo old > "$HDI/RESIDENT.DAT" ;;
  corrupt2) "$ROOT/tools/venv/bin/python" -c "
import sys; f='$HDI/DISK.1'; d=open(f,'rb').read(); m=open('$ROOT/assets/extracted/jeu/385d0.bin','rb').read()
k=d.find(m[:64]); f,d,k=(f,d,k) if k>=0 else ('$HDI/DISK.2',open('$HDI/DISK.2','rb').read(),None); k=k if k is not None else d.find(m[:64]); assert k>=0; b=bytearray(d); b[k+5000]^=1; open(f,'wb').write(b)" </dev/null || exit 1 ;;
esac
case "$CASE" in
  nopaint|pal|corrupt|corrupt2|none) NOP=1 ;;
  badbmp) NOP=1; head -c 1000 /dev/zero > "$HDI/PAINTING.BMP" ;;
  *) "$ROOT/tools/venv/bin/python" "$ROOT/tools-py/painting.py" bmp "$ROOT/assets/intro/tableau.png" "$HDI/PAINTING.BMP" </dev/null || exit 1 ;;
esac
HD="$HDI"; source "$(dirname "$0")/hatari-common.sh"
T=$(mktemp -d)
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on \
  --conout 2 --run-vbls "${VBLS:-400000}" --auto "C:\\INSTALL.PRG" </dev/null > "$T/log" 2>&1 &
PID=$!
while kill -0 $PID 2>/dev/null && [ ! -e "$HDI/QUIT.FLG" ]; do perl -e 'select(undef,undef,undef,0.5)'; done
perl -e 'select(undef,undef,undef,0.5)'; kill $PID 2>/dev/null; wait $PID 2>/dev/null; rm -f "$HDI/QUIT.FLG"
tr '\r' '\n' < "$T/log" | grep -av "Converting\|^$" | LC_ALL=C sed 's/\x1b[A-Za-z]//g' | grep -a "[A-Za-z]" | tail -${LINES_SHOWN:-16}
rm -rf "$T"
echo "--- $CASE: folder:"; ( cd "$HDI" && ls | tr '\n' ' ' ); echo
[ "$CASE" = none ] && exit 0
if [ "$CASE" = corrupt ] || [ "$CASE" = corrupt2 ]; then
  n=$(ls "$HDI"/*.DAT 2>/dev/null | wc -l); [ "$n" -eq 0 ] && [ ! -d "$HDI/BEASTTMP" ] && echo "refused, nothing left: OK" || echo "FAILED: $n .DAT files left, or the working folder"
  exit 0
fi
DR="$ROOT/shots/conv_dat_ref"; rm -rf "$DR"
"$ROOT/tools/venv/bin/python" "$ROOT/tools-py/conv_ref.py" dat "$DR" ${REF:+--pal "$REF"} ${NOP:+--no-painting} </dev/null || exit 1
bad=0
for d in "$ROOT"/build/data/*.DAT "$ROOT/emu/hd/SKY4.DAT"; do
  n=$(basename "$d"); r="$d"; [ -e "$DR/$n" ] && r="$DR/$n"
  cmp -s "$HDI/$n" "$r" || { echo "$n: DIFFERENT"; bad=$((bad+1)); }
done
[ $bad -eq 0 ] && echo ".DAT files: all identical" || echo "$bad .DAT files different"
[ -d "$HDI/BEASTTMP" ] && echo "working folder left!"
HD="$HDI" "$ROOT/scripts/shot.sh" BEASTT.PRG 1000 "$ROOT/shots/install_game.png" >/dev/null 2>&1 </dev/null
HD="$HDI" "$ROOT/scripts/shot.sh" BEAST030.PRG 800 "$ROOT/shots/install_intro.png" >/dev/null 2>&1 </dev/null
[ $bad -eq 0 ]
