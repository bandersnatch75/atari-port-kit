# Machine check: a message and the desktop on a machine that is not a target

Status: in the skeleton (`template/src/machcheck.i`, included by `falcon.i`) since 2026-12-06,
put into every Falcon / TT port the same day. Checked under Hatari only (EmuTOS 1.4 and TOS
1.04, 1.62, 2.06, 3.06, 4.04; ST, STE, Mega STE, TT, Falcon).

## Why

Testers ran Dangerous Racing and Velocity in an ST / STE emulator: "address error" crash. The
programs are assembled with `-m68030`: vasm turns a `bsr` to a far label into `bsr.l` (opcode
`$61ff`, a 68020 instruction). The 68000 reads `$61ff` as a short branch of -1 byte: a jump to an
odd address, address error. In Dangerous Racing, the first one is `bsr pre_video`, 83 bytes after
`start`, before the program's own screen of the machine could say anything. Every port is in
the same case (`bsr read_cpu`, `bsr alloc_screen`...).

## What it does

`machcheck.i` is included inline in `start` (falcon.i), just after Mshrink and `Super(0)`. It reads
the cookies `_MCH` and `_CPU` (no cookie jar: an ST). On a machine that is not a target:
- back to user mode, then (Cconws) a clear screen, the program's message, "Machine found: an
  Atari STE." and "Press a key to return to the desktop.";
- Cnecin (a key), Pterm0: the TOS desktop again, nothing else touched (video, palette, IKBD,
  conterm, mouse: all as the desktop left them).
On a target it falls through, and the program goes on as before.

Settings (equ before `include "falcon.i"`):

| Symbol | Meaning | Default |
|---|---|---|
| `MACH_TARGETS` | sum of: 1 ST, 2 STE / Mega STE, 4 TT, 8 Falcon | 12 (Falcon, TT) |
| `MACH_CPU` | lowest `_CPU` accepted (40, 60) | 0 |
| `MACH_MSG` | defined: the program's own text, label `mach_msg` | a text built from the two above |
| `MACH_USER` | defined: included in user mode (a launcher without falcon.i) | supervisor, `old_ssp` |
| `MACH_FORCE` | `-DMACH_FORCE=n`: act as if `_MCH` were n (tests) | - |

A game sets its own text (lines of 38 characters at most: ST low resolution, 40 columns):

    MACH_TARGETS	equ	8		; machcheck.i: Falcon only
    MACH_MSG	equ	1
    	section	data
    mach_msg:	dc.b	"Velocity needs an Atari Falcon030.",13,10,0
    	even
    	section	text
    	include	"falcon.i"

Launchers and tools that do not use falcon.i (Viewpoint's `VP.PRG`, Tempest's `T2K.PRG`, Beast's
`INSTALL.PRG`): `MACH_USER equ 1` and `include "machcheck.i"` right after their Mshrink. A program
in C (Viewpoint's converter: gcc `-m68030` emits `extb.l`, `mulu.l`...): the check written by hand
in `crt0.s`, before the first call to the C (`viewpoint-falcon/src/conv/crt0.s`, gas syntax).

## Rules (the traps)

1. **68000 code only from `start` to the end of the check.** No `bsr` / `bra` to a far label
   (vasm: `.l` = 68020), no 68020+ instruction or addressing mode (`(d8,An,Xn*4)`, `extb.l`,
   `mulu.l`, bit fields), no word or long access at an odd address, no Videl / DSP / TT register.
   `machcheck.i` uses only local short branches; its texts are in the text section after its
   Pterm0, under local labels (a global label would end the scope of `start`'s local labels).
   Checked on the built program by `tools-py/check68000.py PROG.PRG` (capstone in 68000 mode, from
   the first byte to the refusal's Pterm0).
2. **No Line-A before the check, the message in user mode.** TOS 1.62 (STE): after Mshrink, a
   Line-A `$a00a` / `$a009` (mouse hidden, shown), or Cconws / Cnecin called in supervisor mode,
   end in a double bus error in the desktop after Pterm (Hatari, TOS 1.62 with its autostart;
   the same program without these runs fine). `falcon.i` hides the mouse after the check.
3. **`_MCH` values other than 0-3 are refused** (clones, ARAnyM = 5): the ports need the real
   Videl, DSP or TT video. A port that runs elsewhere sets its own rule.
4. **The Makefile**: `src/machcheck.i` next to `src/falcon.i` in the dependencies (otherwise a
   change of machcheck.i alone rebuilds nothing; in the ports made before 0.4: `touch src/falcon.i`).

## Testing

`scripts/machine-test.sh PROG.PRG [st|ste|megaste|tt|falcon] [TOS image]`: Hatari without a window,
driven in real time through its command FIFO: it waits for "Press a key" in the TOS text
(`--conout 2`), captures `shots/mach_<machine>_a.png`, presses Space, waits for the desktop,
captures `shots/mach_<machine>_b.png`, and says whether Hatari reported a crash. On a target there
is no refusal: capture a is the game after 40 s. `NO_MAKE=1` to run several machines at once.

To do before a release, for the game and each program of the zip: the 4 refusals (ST TOS 1.04,
STE TOS 1.62, Mega STE TOS 2.06, and the TT when it is not a target) and the targets (Falcon TOS
4.04, EmuTOS), then the contact sheets looked at: a = the message, b = the desktop.

Hatari traps seen:
- captures by VBL (the `b VBL = n` breakpoints of `shot.sh`) fall at different times from one TOS
  to another (TOS 1.04 boots for 9 s): the script works on the clock and on the TOS text;
- TOS 1.62 runs Hatari's autostart program again when the desktop comes back, when its name has
  7 or 8 characters (the script presses the key again, and says so);
- EmuTOS probes the hardware at boot: "Bus Error" lines with a PC in the ROM (`$e0xxxx`), not a
  crash.

## Not covered
- A program larger than the ST's free memory never runs: the TOS refuses to load it (Wing Commander,
  3.3 MB, on a 4 MB ST: "not enough memory" alert, Hatari's "Program too large"; no crash, but no
  message of ours either). `MEMSIZE=14 scripts/machine-test.sh` checks the refusal's code anyway.

- STE ports (AGT, C++, 68000 code): no 68020 trap; Beast STE has its own screen of the machine
  (`ecrans.inl`). The same module works for them with `MACH_TARGETS equ 2` if a port wants it.
- The program's later needs (memory, fast RAM, DSP version, monitor): the port's own screen of the
  machine, after the check, as before.
