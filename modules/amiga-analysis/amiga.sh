#!/bin/bash
# Runs the Amiga original (WHDLoad) in FS-UAE, without the Launcher.
# - Boot disk: emu/amiga/hd (a copy of the one made by the Launcher, can be changed)
# - Delete/Backspace key (DebugKey=65 = $41, in decimal on the command line): quits the game and writes the memory into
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
