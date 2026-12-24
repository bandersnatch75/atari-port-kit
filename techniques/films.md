# Precomputed films and turning objects

When a live frame is too dear (the DSP busy with the music, many polygons), compute the pictures on
the Mac and replay them: the 68030 only writes pixels.

- **Velocity opening film** (2026-11-07, `make_film.py`, `src/filmplay.i`): a race replayed with free
  cameras; a frame = runs per row, the sky band copied by reference; 320x200 true colour, clock-driven,
  late frames skipped; 2.07 MB per 30 s raw, 0.81 MB LZB. Real bare Falcon 30.3 ms average, 0 frames
  over 40 (25 fps held); CT60 19.4 ms. Reason: the live frame cost 33.9 ms with the DSP playing MP3.
- Textured film (2026-12-12, fast RAM): frames redrawn offline with exact perspective, each 8-bit with
  its own 256 colours (median cut; RGB565 would take 22 MB): 197 frames, 10.7 MB in fast RAM, 2.8 MB
  on disk, 10.8 ms a frame H32F. Film ships with Gouraud for free at run time.
- **Turning objects in menus as precomputed angles**: Velocity track preview pages (128 angles, the
  68030 fills only visible faces); Dangerous title models as row runs per angle (128 angles,
  `TSEGn.DAT`, baked by the game's own code under Hatari, `SEGBAKE.PRG`): real ~60 ms expected vs 164.
- Checked frame by frame against the generator (`make_film.py --check`).
- Trap: the CT60 froze in the film player on a `mulu.l` of a register loaded as a word (TOS 4.04 left
  the high word dirty): `and.l` first (Velocity v1.4); long-align for the 68040 / 68060.
- The Amiga stores films as plane changes instead (`~/Projets/amiga-port-kit/techniques/films.md`).
