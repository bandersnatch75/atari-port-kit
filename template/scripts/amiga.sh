#!/bin/bash
# Lance l'original Amiga (WHDLoad) dans FS-UAE, sans le Launcher (si le jeu d'origine est sur
# Amiga). Disque de boot : emu/amiga/hd (copie de celui genere par le Launcher, avec WHDLoad et
# le jeu installe) ; Kickstart : emu/amiga/kick31.rom. F12 > Save state : etats pour l'analyse
# dynamique (tools-py d'amiga-analyse dans le kit : etat.py, amiga_screen.py).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
A="$ROOT/emu/amiga"
CFG="$A/original.fs-uae"
cat > "$CFG" <<CFG
[fs-uae]
amiga_model = ${AMIGA_MODELE:-A1200}
kickstart_file = $A/kick31.rom
hard_drive_0 = $A/hd
CFG
exec /Applications/FS-UAE.app/Contents/MacOS/fs-uae "$CFG"
