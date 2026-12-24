# The house: how our games are presented

What is not technique but the same for every game of ours, whatever the machine (the Amiga
kit has the same rules, `~/Projets/amiga-port-kit/house/README.md`: keep the two in step).
Where a rule was decided, the source is in parentheses (who, when).

## Original games and ports
- **Our original games** (Velocity...): the publisher is Bandersnatch Games, a fictional label
  (`branding/`: `bandersnatch-big.webp` the wide logo, first screen before the opening or the
  title, in silence, fading in and out; `bandersnatch-badge.webp` the square badge for small
  places). Convert it with the game's tools (never load a WebP on the Atari; Velocity's
  `tools-py/make_opening.py` makes a 640x400 picture in 256 colours).
- **Ports of existing games**: no logo of ours; the original's credits kept whole; the player
  brings the game's data when it is not ours (`FRAMEWORK.md` section 17, `modules/byod/`).
- **PC / Mac conversions of our Falcon games**: no "an Atari Falcon game" screen in their opening.

## The order of the screens
1. The publisher's logo (original games only), in silence.
2. The opening (if any), with the title music; fire or Esc skips to the title.
3. The title, "PRESS FIRE", then the menus. Esc goes back one step, from the title quits.
4. Quitting: back to the TOS desktop, as it was (its mode, palette, Videl state: `falcon.i`).
5. A machine that is not a target: a TOS message and the desktop, never a crash
   (`template/src/machcheck.i`, `framework/machine-check.md`).
Every change of screen, mode or palette goes through black, without a flash
(`framework/palette-safety.md`).

## The program and its files
- The release folder holds only the program(s) (`GAME.PRG`, its variants) and `README.TXT`;
  **all the data in `DATA\`** next to them (`.DAT`, music, pictures, records), opened as
  `DATA\NAME.EXT` (the owner, 2026-11-22: every ST / Falcon / TT game).
- The player's saves (`*.SAV`) in `DATA\` too: never in the release, never erased by a new
  version, never overwritten by tests (tests use their own names).
- Never a fixed drive letter: the game runs from any partition (`Dgetdrv`).

## The release
- A zip holding the folder `GAME/` = programs + `README.TXT` + `DATA/`. Unpacked over the old
  version: records and saves kept.
- README.TXT (`readme.txt`, plain ASCII, readable on the TOS, in English): the game,
  requirements (the plain Falcon first, what a CT60 / fast RAM / VGA / TT adds), installation,
  controls, modes and options, what is new in this version, credits (publisher, developer,
  authors, music, cover art), third-party code run or transcribed, tools used.
- Version numbers: 0.9.x until the owner says 1.0; every release says what is new, in English;
  the title screen's font must have the digits of the number.
- GitHub: a repository per game, private unless the owner decides otherwise; a release = the
  zip as an asset, notes in English, never a draft left behind; nothing of the original
  (`tools-py/audit_release.py`).
- The technical checks before a release are in `FRAMEWORK.md` section 10.

## YouTube videos
The owner's preferences and tools: `youtube-video/youtube-video.md` (read it before any video;
three films per game, cards and thumbnails with the title-screen logo, texts with chapters).
