# Amiga analysis: reading an Amiga game before porting it

Tied to: Beast Falcon (`~/Projets/beast-falcon`, 0.3): its paths, addresses and label files; `amiga.sh` is
Beast's FS-UAE launcher (a generic one is `template/scripts/amiga.sh`).

- `rdisasm.py`: recursive disassembly from entry points, with a label file "ADDR name".
- `memimage.py`: the game's memory image at startup (load order of the loader).
- `bytekiller.py`: ByteKiller unpacker.
- `etat.py`: FS-UAE `.uss` state -> chip RAM; `copper.py`: the copper list; `amiga_screen.py`: the screen
  rebuilt (dual playfield, sprites); `compare_etat.py`: a Falcon capture against an Amiga state.

Method: `FRAMEWORK.md` section 2.
