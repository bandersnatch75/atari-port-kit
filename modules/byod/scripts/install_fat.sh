#!/bin/bash
# Test of INSTALL.PRG on a real FAT16 disk image, with the file system of the Atari side (EmuTOS, IDE): Hatari's
# GEMDOS drive (every other test) goes through the host's file system and hides path and rename errors.
# Usage: scripts/install_fat.sh   (WHDLoad NTSC, without PAINTING.BMP); SOURCE=ipf BEAST_IPF=<folder>: the 2 IPF; VBLS=n: length of the run
# The image: shots/install_fat/d.cdr; the .DAT files are compared to those of the Python model.
source "$(dirname "$0")/hatari-common.sh"
make -C "$ROOT" -s build/INSTALL.PRG </dev/null || exit 1
D="$ROOT/shots/install_fat"; rm -rf "$D"; mkdir -p "$D"
hdiutil create -quiet -size 64m -type UDTO -layout MBRSPUD -fs "MS-DOS FAT16" -volname BEASTFAT "$D/d.cdr" || exit 1
M=$(hdiutil attach -nobrowse "$D/d.cdr" | tail -1 | cut -f3)
mkdir "$M/AUTO"
"$ROOT/tools/bin/vasmm68k_mot" -m68030 -Ftos -nosym -quiet -I "$ROOT/src" -I "$ROOT/build/data" -DINSTALL_AUTO \
  -o "$M/AUTO/INSTALL.PRG" "$ROOT/src/install.s" || { hdiutil detach -quiet "$M"; exit 1; }
W="$ROOT/orig/ShadowOfTheBeastNTSC"
if [ "$SOURCE" = ipf ]; then
  cp "$BEAST_IPF"/*"(US)(Disk 1 of 2).ipf" "$M/DISK1.IPF"; cp "$BEAST_IPF"/*"(US)(Disk 2 of 2).ipf" "$M/DISK2.IPF"
else
  cp "$W/Init" "$M/INIT"; cp "$W/Disk.1" "$M/DISK.1"; cp "$W/Disk.2" "$M/DISK.2"
fi
hdiutil detach -quiet "$M"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" --machine falcon --dsp emu --cpulevel 3 --cpuclock 16 --memsize 14 \
  --monitor rgb --tos "$ROOT/emu/rom/emutos.img" --ide-master "$D/d.cdr" --gemdos-drive skip --confirm-quit off \
  --statusbar off --sound off --fast-forward on --conout 2 --run-vbls "${VBLS:-60000}" </dev/null > "$D/log" 2>&1
tr '\r' '\n' < "$D/log" | LC_ALL=C sed 's/\x1b[A-Za-z]//g' | grep -a "[A-Za-z]" | grep -av "Converting\|INFO\|WARN\|ERROR\|natfeat\|NF_\|unit \|hda:" | tail -12
M=$(hdiutil attach -nobrowse "$D/d.cdr" | tail -1 | cut -f3)
echo "--- the disk:"; ( cd "$M" && ls | grep -v '^\._' | tr '\n' ' ' ); echo
mkdir -p "$D/dat"; cp "$M"/*.DAT "$D/dat/" 2>/dev/null
[ -d "$M/BEASTTMP" ] && echo "working folder left: $(ls "$M/BEASTTMP" | wc -l) files"
hdiutil detach -quiet "$M"
"$ROOT/tools/venv/bin/python" "$ROOT/tools-py/conv_ref.py" dat "$D/ref" --no-painting </dev/null || exit 1
bad=0
for d in "$ROOT"/build/data/*.DAT "$ROOT/emu/hd/SKY4.DAT"; do
  n=$(basename "$d"); r="$d"; [ -e "$D/ref/$n" ] && r="$D/ref/$n"
  cmp -s "$D/dat/$n" "$r" || { echo "$n: DIFFERENT or missing"; bad=$((bad+1)); }
done
[ $bad -eq 0 ] && echo ".DAT files: all identical" || echo "$bad .DAT files different"
[ $bad -eq 0 ]
