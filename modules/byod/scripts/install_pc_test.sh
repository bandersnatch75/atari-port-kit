#!/bin/bash
# Test of the converter on a PC or a Mac (tools-py/install_pc.py), run from the folder of scripts/byod-kit.sh (a copy
# in shots/install_pc/, never the repository): .DAT files compared to the Python model.
# Usage: scripts/install_pc_test.sh CASE
#   whd: WHDLoad install, NTSC   paint: the same with the picture of the painting (assets/intro/tableau.png)
#   ipf (BEAST_IPF=<folder>): the 2 IPF of the US release   pal (BEAST_PAL=<WHDLoad v2.4>): the PAL release
#   ipfpal (BEAST_IPF_PAL=<folder>, BEAST_PAL for the references): the 2 IPF of SPS 1357
#   corrupt: a byte of Disk.2 changed: refused, nothing written   none: no disks
CASE="${1:-whd}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PY="$ROOT/tools/venv/bin/python"
T="$ROOT/shots/install_pc"; rm -rf "$T"; mkdir -p "$T/disks" "$T/game"
K=$("$ROOT/scripts/byod-kit.sh" "$T/kit") || exit 1
W="$ROOT/orig/ShadowOfTheBeastNTSC"; REF=""; NOP=1; PIC=""
case "$CASE" in
  whd|corrupt|paint) cp "$W/Init" "$W/Disk.1" "$W/Disk.2" "$T/disks/" ;;
  pal) cp "$BEAST_PAL/Init" "$BEAST_PAL/Disk.1" "$BEAST_PAL/Disk.2" "$T/disks/" ;;
  ipf) cp "$BEAST_IPF"/*"(US)(Disk 1 of 2).ipf" "$T/disks/DISK1.IPF"; cp "$BEAST_IPF"/*"(US)(Disk 2 of 2).ipf" "$T/disks/DISK2.IPF" ;;
  ipfpal) cp "$BEAST_IPF_PAL"/*Disk1.ipf "$T/disks/DISK1.IPF"; cp "$BEAST_IPF_PAL"/*Disk2.ipf "$T/disks/DISK2.IPF" ;;
  none) ;;
  *) echo "unknown case: $CASE"; exit 1 ;;
esac
case "$CASE" in
  corrupt) printf '\xa5' | dd of="$T/disks/Disk.2" bs=1 seek=300000 conv=notrunc 2>/dev/null ;;
  paint) PIC="$ROOT/assets/intro/tableau.png"; NOP="" ;;
  pal|ipfpal) REF="$T/ref_pal"; "$PY" "$ROOT/tools-py/conv_ref.py" "$BEAST_PAL" "$REF" </dev/null >/dev/null || exit 1 ;;
esac
"$PY" -I "$K/tools-py/install_pc.py" "$T/disks" "$T/game" $PIC </dev/null; rc=$?
if [ "$CASE" = corrupt ] || [ "$CASE" = none ]; then
  n=$(ls -A "$T/game" | wc -l)
  [ $rc -ne 0 ] && [ "$n" -eq 0 ] && echo "refused, nothing written: OK" && exit 0
  echo "FAILED: exit $rc, $n files written"; exit 1
fi
[ $rc -eq 0 ] || exit 1
DR="$T/ref"
"$PY" "$ROOT/tools-py/conv_ref.py" dat "$DR" ${REF:+--pal "$REF"} ${NOP:+--no-painting} </dev/null >/dev/null || exit 1
bad=0
for d in "$ROOT"/build/data/*.DAT "$ROOT/emu/hd/SKY4.DAT"; do
  n=$(basename "$d"); r="$d"; [ -e "$DR/$n" ] && r="$DR/$n"
  cmp -s "$T/game/$n" "$r" || { echo "$n: DIFFERENT or missing"; bad=$((bad+1)); }
done
[ $(ls "$T/game" | wc -l) -eq 8 ] || { echo "not 8 files in the game's folder"; bad=$((bad+1)); }
[ $bad -eq 0 ] && echo ".DAT files: all identical" || echo "$bad .DAT files different"
[ $bad -eq 0 ]
