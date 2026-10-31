# Branding: Bandersnatch Games

Bandersnatch Games is the fictional publisher of our original games (Velocity...: not the ports
of existing games, which keep no logo of ours). The owner's logos (2026-10-31):

| file | use |
|---|---|
| `bandersnatch-big.webp` | the wide logo (1588x990, black background, ratio 1.6 = 640x400): the first screen of an original game, before its opening or title (Velocity: `src/opening.i`, shown in silence, fading in and out) |
| `bandersnatch-badge.webp` | the square badge (1254x1254): small places (a credits page, the box, a readme picture, the kit's folder icon) |

Copy the file into the game's `assets/` and convert it with the game's tools (never load the
WebP on the Atari): Velocity's `tools-py/make_opening.py` makes a 640x400 picture in 256
colours from it (`OPEN0.DAT`).
