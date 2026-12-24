# An OPL2 (AdLib) on the Falcon's DSP (Wing Commander, 2026-11)

Tied to: nothing of a game in `opl.a56` / `opl2.py`; `opl_host.i` is an extract of Wing Commander's 68030 side, and each game's AdLib driver must be ported. Checked under Hatari only.

For a PC game with AdLib music: keep the game's driver and its data, port the driver to the 68030 (it is light: it
only writes registers), and synthesise the chip on the DSP. The writes go through the host port, at the driver's
tick; the DSP plays to the DAC. No conversion of the music, no sampled files.

**Status: checked under Hatari only, never on a real DSP.** The real DSP took about twice Hatari's time on
geometry (Wing Commander V23); here Hatari's load is 53.4 %. Figure from a machine still to come
(wingcommander-falcon `docs/hardware-tests.md`, V34): read it before reusing this.

## Files
- `opl2.py`: the model. `Opl2`: exact, at the chip's rate (49 716 Hz). `Light(rate, eg_every)`: integer, what the DSP does.
- `check_opl2.py`: `Opl2` against Nuked-OPL3, a test tool compiled apart. Never in a repository or a program: LGPL.
- **Licence: `opl2.py` and `opl.a56` are under the LGPL 2.1 or later (`LICENSE-LGPL`), not the port's licence.**
  `opl2.py`'s envelope was written after reading Nuked-OPL3, and its structure and constant tables are close. A published
  port keeps their notices, credits Nuke.YKT, ships the LGPL's text and gives its sources (Wing Commander, 2026-11-06).
- `opl.a56`: `Light(24585, 16)` to the bit: 9 melodic channels, 2 operators, waveforms 0-3. No rhythm mode (the game did not
  need it). A block of 16 samples in one go, a constant cost.
- `oplt.s`, `test_opl.py`, `opl_test.sh`: the DSP against the model, in Hatari, over a capture of a game's writes.
- `opl_host.i`: extract of the game: the program loaded, the matrix to the DAC, the writes sent from Timer A.
Paths and names are those of Wing Commander: to adapt. The capture of the writes comes from the original under a
bench (Unicorn, ports 388h / 389h). The game's driver itself is not here: it is specific (wingcommander-falcon
`src/adlib.i`, model `tools-py/wc/adlib.py`, `test_adlib.py`: random calls against the original driver).

## Measured
- `Opl2` against Nuked-OPL3, one introduction: 1 450 878 samples, 0 different. Two traps: its `OPL3_GenerateStream` resampler lags
  by one step (use `OPL3_Generate`); its channels 6-8 sound one sample later (carriers after its mix).
- 24 585 Hz against the chip's rate: same RMS, 0.1 % of the energy above 12.3 kHz, "very comparable" by ear.
- `Light`: envelopes every N samples against `Opl2` (0-12 kHz): N 8: 0.6 dB; 16: 1.0 dB; 32: 1.8 dB; 64: 6.6 dB. Chosen: 16.
- DSP against `Light`: 717 472 samples, 0 different.
- Not explained: one section of the introduction (20-27 s) whose envelope correlates less (0.55 against 0.82-0.87) between the
  game in Hatari and the bench. By ear, fine.
- With the music on the DSP, the geometry stayed on the 68030: no sharing written.

## DSP56001 traps met
- On the Falcon external Y:n is P:n below $4000, X:n is P:$4000+n, and Y:$4000 is Y:0 again: tables at Y:$4000 overwrote the code.
- No immediate AND; `AND` leaves the accumulator's extension (a test after a subtraction always "less": silence after one block).
- `REP` / `DO` with 0 repeat 65536 times: tables and masks rather than shifts by a variable.
- `move #x,x0` needs `#>`; limits of the parallel XY moves; `jclr`'s short address.
- Fast interrupts (SSI, host port) keep r6 and r7 for themselves.
- Settings that sound on a real Falcon (beast-falcon): `$0091` at `$ff8930`, `$2000` at `$ff8932`, prescale 3 at `$ff8935`, 2 at
  `$ff8937`; DSP CRA `$4100`, CRB `$5800`, PCC `$1f8`.
