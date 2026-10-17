#!/bin/bash
# Lance l'original Amiga (WHDLoad) dans FS-UAE, sans le Launcher.
# - Disque de boot : emu/amiga/hd (copie de celui genere par le Launcher, modifiable)
# - Touche Effacement/Backspace (DebugKey=65 = $41, en decimal sur la ligne de commande) : quitte le jeu et ecrit la memoire dans
#   emu/amiga/hd/ShadowOfTheBeastNTSC/.whdl_memory (+ .whdl_dump, .whdl_custom)
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
A="$ROOT/emu/amiga"
CFG="$A/beast.fs-uae"
cat > "$CFG" <<CFG
[fs-uae]
amiga_model = A1200
kickstart_file = $A/kick31.rom
hard_drive_0 = $A/hd
CFG
exec /Applications/FS-UAE.app/Contents/MacOS/fs-uae "$CFG"
