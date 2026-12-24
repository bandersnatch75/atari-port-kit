# Sound: the original player + Paula imitated on the DSP (2026-10-08)

Tied to: Beast Falcon (`~/Projets/beast-falcon`, 0.3): `son_patcher`'s table is specific to David Whittaker's player, the sound banks come from Beast's `make_assets.py son`. Generic: `son.a56` (Paula imitated on the DSP), `son_tt.i`.

## Choice
Beast's music is not a MOD: each piece of music is a file that holds **David Whittaker's
player** (68000 code), the sequences and the samples, loaded at `$500`. The
sound effects go through the same player (`$538`). Rather than converting (approximate), the
port **runs the original player on the 68030** and **imitates Paula on the DSP**:

| | role | cost |
|---|---|---|
| 68030 (VBL, `son.i`) | pending requests (`$500` tune, `$538` sound effect, `$51c` stop), tick of the player (`$50e`), state of the voices -> DSP | ~1 % (measured: 37.9 -> 37.5 fps) |
| DSP (`son.a56`) | 8 voices resampled at 32780 Hz, volume, loops, mixing, output | 0 for the 68030 |

## The player on the Falcon (`make_assets.py son`)
- One **bank** per sound file of the original: `plaine` (image `$500`-`$1e988` taken from the
  `welcome` state: the same image in every save of the plain, only the variables
  change) and `fin` (end screen, file `$386b8` loaded at `$500` by `loc_2a190`: another
  build of the same player, other addresses) -> `son_<bank>.bin`, `son_<bank>_patch.bin`,
  `son_banques.i`. Everything is found in the code of each player: table of the commands
  (`jmp (a3,a2.w)`), instruments (routine at the `move.l #$369e99`, whose "tables done" flag
  is reset to 0 so that they are computed again at the new address), busy wait, code
  of the sound effects (target of `$538`).
- `son_banque` (outside the interrupt) changes the player: tick suspended, DSP silent (command
  3), voices and requests reset, player stopped, resident samples reloaded.
- The player is **independent of its address**: `lea $500(pc),a3`, data relative to `a3`,
  offset tables; the pointers (`$5f4(a3)` = `$af4`, `$16e4(a3)` = `$1be4`...) are
  computed at initialisation. Only the hardware accesses are patched at startup
  (`son_patch.bin`, 32 patches checked against the disassembly):
  - `$dff0xx` -> a fake Paula in memory (`son_paula`), `$bfe001` -> a dummy byte;
  - writes to DMACON (`move.w dN/#$f,$dff096`) -> `jsr son_dma_*`: like Paula, a voice
    started starts from the address and length of its registers at that moment; at the end
    of the sample, it takes the current registers again (loop);
  - busy wait `sub_01760` (Paula's DMA) -> `rts`.
- **Separate voices** (default; `-DSON_SEPARE=0` = like the Amiga): the code of the sound effects writes
  into voices 4-7 (bases `lea $dff0x0` + `$40`, DMACON bits shifted by 4), no longer cuts the
  music's voice (`st.b $b(a4,d7)` -> `nop`) and no longer gives its registers back at the end
  (`beq` -> `bra` at `$17ea`). Checked in the 68000 emulator: with the sound effects, the
  writes of voices 0-3 are identical to the music alone (0 tick different out of 1500).
- Tunes of the plain: 2 = start; 3 = zone 4 (`$311ba`): **the same tune without its
  introduction** (sequence lists shifted by one step: `$98c` instead of `$98a`...),
  the original also restarts it when crossing the limit; 4 = underground (`loc_28d30`,
  level of the well, `$382e4` = 1). End screen: bank `fin`, tune 0, started after the fade
  in (`$2a2ca`); the game waits for its end (`$ad4`): `son_fini` (the player cuts its voices
  with `DMACON #$f`, `SON_DMA_FIN`), about 32 s. Checked: envelopes correlated at 0.967 /
  0.993 with the rendering of `son.py`, same level; the music of the plain restarts identical after
  (0.995).

## Paula imitated (`son.a56`)
- Output: the DSP's serial port (SSI, network mode, 2 16-bit words per frame) -> matrix
  (`$ff8930` = `$0091`, `$ff8932` = `$2000`, `$ff8935` = 2: 32780 Hz). The matrix is set
  **before** starting the DSP (it locks onto the frames). A ring of 2048 words (X:`$3800`) emptied
  by a fast interrupt; synchronised on slot 0 (TFS bit): the 1st interrupt
  word goes to the right.
- At each tick (VBL), the DSP answers N = frames to produce to keep ~900 frames ahead
  (27 ms): the rate follows the VBL without drifting. The 68030 keeps the fine position of each voice
  (24-bit fraction, the same computation as the DSP) and sends C = bytes to advance.
- Samples of the instruments (plain 77956 bytes, end 70360) **resident** in the DSP
  (P:`$200`-`$67ff`, 3 bytes per word; work area at X:`$2800` = P:`$6800`): the DSP follows
  the loop itself. Samples outside that area (sound effects, 36 KB):
  **streamed** voices, the 68030 sends the C + 1 bytes read during the tick, 3 per 24-bit word
  (the 1st at the top; since 2026-10-11, before 1 per word): the DSP receives (C + 3) / 3 words
  (division by multiplying by 1/3) and splits them again. Jetpack while firing: sound 1.0 -> 0.7 ms
  per frame (393 -> 407 frames out of 500 at 50 fps). Checked: identical envelopes (0.9998-1),
  energy per band within 0.05 dB (intro, jetpack, SONPLAIN; the difference sample by
  sample between two recordings comes from the DSP locking onto the VBL).
- Instruments too large for the DSP (78336 bytes): castle 82860, jetpack 88342, intro
  192820. Only the longest run of instruments that fits is resident (`make_assets.py`,
  `son_banque`); the other instruments are streamed. (Before 2026-10-11: everything streamed
  for those banks. Measure of the player's tick, `-DMESURE`: castle 4.3 -> 0.6 ms per frame,
  jetpack 3.6 -> 1.0; plain and tree 0.3-0.4. Streaming costs ~1 byte per access to the host port.)
  Sound checked: identical envelopes before/after (correlation 0.98-1.000: castle, jetpack, intro).
- Voices 0, 3, 4, 7 on the left; 1, 2, 5, 6 on the right. Paula volume (0-64): 1/2 of the scale per
  voice at most, like Paula (2 voices per side).
- Checked against `tools-py/son.py` (the player in machine68k + Paula in Python): same pitches,
  same level, envelopes correlated at 0.97 / 0.997 (music), sampled sound effects
  identical. The "synthetic" sound effects (`$38x`, `loc_0169c`) are silent in `son.py`
  (a gap of its rendering) but played by the Falcon.

## Sound effects wired in `beast.s` (macros `BRUIT`, `BRUIT2`)
punch / kick `$380`/`$381` (`sub_2cb38`); hit taken `$383`/`$384` (`sub_2ca1e`);
enemy, obstacle, monster hit `$385`; obstacle destroyed `$387`; bonus `$30e`; jump `$382`;
spike `$30f`; trap `$288`; pit `$30f` then `$386`; death `$386` (once, `$382ba`);
torch `$300`; entries of the tree house and of the castle `$389`. (`BRUIT2`: code or code + 1,
one tick in two, where the original draws at random.)

## Tools
- `tools/bin/a56` (DSP56001 assembler, Debian source and patches, `setup-tools.sh`),
  `tools-py/dsp.py` (`.a56` -> binary for `Dsp_ExecProg` + `<name>_dsp.i`).
- `scripts/sound.sh PROG.PRG [VBL]`: records the sound (Hatari's AVI -> WAV, `avi_sound.py`).
- `SONPLAIN.PRG` / `SONPLAI0.PRG`: music + a sound effect every 2 s (separate voices / like
  the Amiga); `-DSANS_MUSIQUE=1`: sound effects alone. `-DSON=0`: the game without sound.

## TT030: mixing by the 68030 (`src/son_tt.i`)

The TT has neither a DSP nor a matrix: its DMA sound (like the STE's) reads a buffer of the ST-RAM in a loop,
signed 8-bit stereo, at 6258, 12517, 25033 or 50066 Hz. The original player runs as on the
Falcon (`son_tick`: requests, player, 50 ticks per second; the TT's VBL is at 60 Hz:
`clock50`). At each VBL, `tt_son_mixer` does the DSP's work:

- read position of the DMA (`$ff8909`); missing frames up to `TT_AVANCE` (500 frames,
  40 ms) ahead of it (if the writing is late: start again ahead);
- for each active voice: start (address and length taken at the DMACON, `son_dma`), 16.16 step =
  `TT_SON_K` / period (3546895 x 65536 / 12517), volume by table (`tt_vol`: sample x
  volume / 64), end of segment = the current registers (like Paula); the computation is done in
  pieces up to the end of the segment (inner loop of 5 instructions, without an end test);
- left (voices 0, 3, 4, 7) and right (1, 2, 5, 6) in words, clipped to 8 bits (`tt_ecret`),
  into the ring (2048 frames).

Cost measured under Hatari (TT 32 MHz, plain): mixing 0.6 ms per frame, plus the player (~0.5 ms).
12517 Hz: a compromise (the Amiga's samples are often at 8-16 kHz); 25033 Hz would double the
cost of the mixing. Bank change: ring at zero, voices stopped (`tt_son_silence`).
