# Packages: one .DAT per level, loaded during the loading screen

Tied to: Beast Falcon (`~/Projets/beast-falcon`, 0.3): the list of its packages, the places in the buffer
(plain + attract mode), CIEL4.DAT. Simple version already in the skeleton: `template/src/lzb.i` (`lzb_load`,
in one go).

- `pack.py`: a "BPAK" file (files + table of pointers), compressed by `build/lzb`, and its `.i`
  (`pack_<name>`, pointers `dat_<file>`, sizes 14 MB / 4 MB).
- `paquets.i`: reading in chunks at each VBL, decompression by slices, putting back in place (extended
  format), computing the shifted versions (`gen_morceau`), 4 MB version (`mem4`).
- `decalages.py`: shifted versions removed from the files and recomputed (checked with numpy).
- `dessin4.i`, `memory-4mb.md`: shifting while drawing for the 4 MB version.

Figures and method: `FRAMEWORK.md` section 6.
