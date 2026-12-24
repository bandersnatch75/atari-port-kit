# YouTube videos of a game: three films, cards, thumbnails, texts

From Velocity (`~/Projets/velocity-video`, 2026-11-24) and Dangerous Racing (`~/Projets/dangerous-video`,
2026-11-26). Nothing is filmed off a screen: the Falcon is recorded by Hatari (AVI), the PC / Mac version by
the game itself (frames read back from the GPU, sound pulled from raylib), both driven by scripts. The tools
in `tools/` are Dangerous Racing's (paths, symbols, tracks, racers to adapt).

## The owner's preferences

- **Three films per game**, same structure, uploaded separately:
  - **Mac / PC**: 2560x1440, 60 fps;
  - **Falcon accelerated**: 68030 32 MHz + 64 MB fast RAM, MMU on (`--addr24 off --ttram 64 --mmu on`): it stands
    for a Falcon with a CT60 (a 32 MHz Falcon does not exist), 3840x2160, 50 fps;
  - **Falcon standard**: 16 MHz, 14 MB, no fast RAM, **without the MMU** (closer to the real machine; Velocity's
    choice), 3840x2160, 50 fps.
- **Content**: a mix of races and menus, without dwelling on every menu: the opening, the title and one pass
  through the selections (a second each), then races, each **26-36 s, long enough for the music to take off**;
  different circuits / divisions / views in each film; two players (split screen), the championship (its screen,
  a race, its result), one race shown to its finish and its result screen. About 3 minutes.
- **The player's car is driven by the game's own AI** on every version (Falcon `-DAUTOTEST=1` / `-DAUTOPILOT=1`,
  PC: the patch's `rec_autopilot`). Say so in the description.
- **Title card** (3.2 s, fade in / out): **the game's own logo from its title screen** (not text in the game's
  font), drop shadow, under it the version ("MAC AND PC VERSION" / "ATARI FALCON030" + the machine) and how it was
  recorded, in the game's font. **End card** (4.5 s, crossfaded on the last clip, music fading out): the logo
  smaller, "AN ORIGINAL GAME BY BANDERSNATCH GAMES", "ORIGINAL SCORE BUILT WITH SUNO", the platforms.
  `tools/cards.py`.
- **Thumbnails**, one per film, 1280x720 (PNG + JPEG): a frame **in the race, cars moving** (the rival visible),
  colour graded (saturation, contrast, darker top and bottom, vignette), **the title-screen logo** at the top with
  a drop shadow, a badge bottom left (platform in white, the machine / resolution in orange, a red slash). Falcon:
  the 320x200 view cut and enlarged x4 nearest neighbour; Mac: a frame of the film with a zoom blur at the edges.
  `tools/thumbs.py`.
- **Texts** (`youtube.md`, in English): per film a title ("<Game> on an accelerated Atari Falcon030 (32 MHz, fast
  RAM): v1.1"...), a description (the game in two sentences, what this version does: resolution, fps, DSP music...;
  how it was recorded: Hatari and its settings, "the emulator is faster than the real machine" for 16 MHz; the AI
  drives; "Original score built with Suno"), and the **chapters** with the times `edit.py` prints (YouTube needs
  the first at 0:00 for the Mac film; the Falcon films start after the title card).
- Encoding: H.264 CRF 15, AAC 320k 48 kHz, BT.709, short fades between clips (0.2 s in, 0.3 s out).

## How

Falcon (`tools/`): `build.sh` (the game assembled with `-DAUTOTEST=1`, one hard disk per machine), `gen.py`
(Hatari scripts: keys written into the game's `keys` table at breakpoints on its state variables), `all.sh`
(every clip, in parallel, a VBL budget each), `rec.py` (Hatari headless, AVI), `mkf.py` (AVI -> 4K clips),
`edit.py 16|32 OUT.mp4` (cards + clips, `tail=` keeps the last seconds of a long clip, e.g. a race to its finish).

Mac / PC (`tools/mac/`): `run.sh` applies `record-pc.diff` to the game (`--record SCRIPT OUTDIR`: script commands
key / wait / set / state / intro / rank / in / out; `game_set` to start a race directly; `rec_autopilot`) and
`record-raylib.diff` to raylib 5.5 in `build/_deps/raylib-src` (time advanced 1/60 s per frame, keys from the
script, the audio device not started and its mix pulled with `RecPullAudio`), records `scr/0*.txt` (`gen.py`), then
puts both back and rebuilds. `edit.py mac OUT.mp4`.

## Traps

- **Check that the player's car moves before recording everything** (the speedometer on a contact sheet:
  `ffmpeg -i clip.mov -vf "fps=1/4,scale=480:-1,tile=3x2" -frames:v 1 sheet.png`). Dangerous Racing's first Mac
  film had the car standing on the grid for 3 minutes: the PC game had no autopilot, the patch declared one and
  nothing used it; only the rival moved.
- raylib's sources are in `build/_deps/raylib-src`, **outside git** (`git checkout` there does nothing): put them
  back with `patch -R`, then rebuild, or the normal game is left silent (audio device never started).
- Hatari: the AVI is recorded at the boot size (640x480): source line `int(y*5/6+0.58)` gives back 640x400; scale
  by an integer, nearest neighbour. `--frameskips 0 --fast-forward off` (or 1 frame in 6). A `HOME` of its own
  (the user's `hatari.nvram` may be in 60 Hz). `--addr24 off` with fast RAM. Breakpoint conditions: a single `=`
  (`( race_count ).w = 0`).
- `edit.py` reads its clips by relative paths: run it from the folder its paths start from.
- **The recordings share one hard disk**: what a clip saves (options, records, campaign) changes the next run. Velocity
  1.3.8 (2026-12-04): the menu clip's Esc on the OPTIONS page saved `OPTIONS.SAV`, and the re-recorded films kept the
  old defaults; `TIMES.SAV` turned "NEW RECORD" into "YOUR TIME". Delete the saves before every batch (`all.sh`).
- A race to its finish takes 3 minutes: record it whole, keep the last 30 s (`tail`).
