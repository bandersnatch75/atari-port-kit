# The DSP as a geometry coprocessor

On a bare Falcon the DSP takes the geometry while the 68030 writes pixels; a CT60 computes it
faster itself. Reference code: Velocity `src/geom.a56` (from Wing Commander's), loaded by
`Dsp_ExecBoot` of `loader.a56`, `tools-py/dsp.py`; Dangerous Racing reuses it; UNDERCOVER
`src/geom.a56` (whole terrain pipeline).

## When it pays
- **Work heavy per word exchanged**: data resident in the DSP, the camera sent per frame, the
  results back as a stream. Velocity sends a path record (~160 words) and gets spans
  (`$800000|y` row headers, `adv<<18|x<<9|width` fragments): H16 30.5/35.3 -> 16.8/22.0 ms
  (`docs/prototype.md`, 2026-10-29). Dangerous H16 23.8 -> 16.5 ms. UNDERCOVER terrain town
  95.5 -> 58.5 ms H16; Way of the Falcon bones 12.6 -> 5.8 ms H16, 33 ms gained on the real Falcon.
- **Not per operation**: Wing Commander's fmul / fdiv calls: 18 us round trip for 3.5 us of work;
  whole projection on the DSP saved ~2 ms of ~61-66 a turn on the real Falcon. Tempest's vertex
  projection on the DSP: no gain (~15 words a vertex for ~200 instructions).
- Same integers as the 68030 path (truncated `divs`, exact `udiv`): pixel-identical, so both paths
  can be compared (`reference-renderers.md`).

## Real Falcon vs Hatari
- The real DSP runs at about half Hatari's speed (Velocity DSPSPEED.PRG: Hatari 64 M cycles/s for
  32); Wing Commander 2x; Way of the Falcon: Hatari showed the DSP gain 5 times too small.
- Host port: Hatari ~1.3 us a word; real 1.9 us (Velocity), 3.7 us (Dangerous).
- Velocity real: DSP geometry 35.2/45.7 ms; CT60 CPU geometry 16.8/21.3: the game picks the CPU on a
  68060 (`geom_cpu`, `_CPU` >= 60). UNDERCOVER real: the DSP is the limit (59.8 ms bare, 57.9 CT60),
  the 68060 alone 27.8 ms: any Falcon with fast RAM uses the CPU path.

## Kept details
- Pipelining: the next frame's record sent before vsync, the DSP computes while the 68030 swaps
  (Velocity `pipe_send`); a frame in flight (68030 draws k-1 while the DSP prepares k): UNDERCOVER
  44.3 -> 31.0 ms H16. The input ring must hold a whole frame.
- Hot routines in internal P memory (external ~4 cycles an instruction against ~2: Wing Commander);
  DSP profiles by routine (`dspprof`).
- The 68030 does other work in its DSP waits (UNDERCOVER buildings).

## Traps
- **BCR (X:$FFFE) not cleared: 15 wait states on external memory** (Dangerous real: DSP wait
  56.4 -> 6.6 ms after `movep #0,x:BCR`).
- TOS 4.04 `Dsp_ExecBoot` does not pad the loader to 512 words; the real DSP RAM is not cleared
  (Hatari starts at 0) (Wing Commander, 2026-10-31).
- The DSP cannot write the screen: a 4-plane view = 9728 words = 36 ms of host port (Dangerous).
- Toggling the receive interrupt lost a word (UNDERCOVER); read a command list whole before
  replying (Dangerous).
