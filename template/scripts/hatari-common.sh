# Options Hatari communes (atari-port-kit) : Falcon030 16 MHz, 14 Mo ST-RAM, ecran RGB (PAL 50 Hz),
# EmuTOS (MONITOR=vga : ecran VGA ; CPULEVEL=6 CPUCLOCK=32 : 68060 facon CT60 ; MACHINE=tt : TT), et le dossier emu/hd vu comme le disque C:. Les fleches arrivent comme touches du
# clavier Atari (pas d'emulation joystick par Hatari : chemin teste par scripts/keytest.sh).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HATARI="${HATARI:-/Applications/Hatari.app/Contents/MacOS/Hatari}"
if [ "${MACHINE:-falcon}" = tt ]; then
  # MACHINE=tt : TT030 32 MHz, 4 Mo de ST-RAM + 64 Mo de TT-RAM, moniteur couleur (VGA)
  HATARI_OPTS=(
    --machine tt --cpulevel 3 --cpuclock 32 --memsize "${MEMSIZE:-4}" --addr24 off
    --ttram "${TTRAM:-64}" --monitor "${MONITOR:-vga}"
  )
else
  HATARI_OPTS=(
    --machine falcon --dsp emu --cpulevel "${CPULEVEL:-3}" --cpuclock "${CPUCLOCK:-16}"
    --memsize "${MEMSIZE:-14}" --monitor "${MONITOR:-rgb}"
  )
fi
HATARI_OPTS+=(
  --tos "$ROOT/emu/rom/emutos.img"
  --harddrive "${HD:-$ROOT/emu/hd}" --gemdos-drive C
  --confirm-quit off --statusbar off --crop on --borders off
)
# HATARI_EXTRA : options de plus (ex. "--ttram 64 --cpu-exact off")
HATARI_OPTS+=(${HATARI_EXTRA})
