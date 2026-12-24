# A cache of blocks: all of a game's data on a machine that cannot hold it (Wing Commander, 2026-11)

Tied to: Wing Commander's handles, images and files (`cache.i`, `load.i` are extracts of the game); checked under Hatari only.

Wing Commander's prepared images: 7.9 MB in 626 blocks, read through handles (the game keeps far pointers, resolved at each use).
On 4 MB: about 1.4 MB for them. One program, chosen at the start from the free memory; 14 MB: nothing changes.

**Status: checked under Hatari (EmuTOS, `MEMSIZE=4`), not yet on a real 4 MB machine** (real free memory, time of a read in
flight: wingcommander-falcon `docs/hardware-tests.md`, V39). A block cache suits data read through a lookup; Beast's way
(`packages/memory-4mb.md`) suits data read level by level: see which one the game asks for.

## Principle (`cache.i`, `load.i`)
- A table handle -> address, 0 if absent: the miss costs nothing on the normal path.
- Miss: the first gap big enough (a list sorted by address), else the least recently used block put out, until it fits; Fseek,
  Fread. The file stays open; its header in memory. A clock in the long before each block, noted at each access;
  blocks that stay for good (tables kept in a pointer): clock -1.
- Read where the original reads: the moment it "loads" a block (`handle_l`), not at the first drawing. Reads in flight
  then look like the original's.
- **Give back what only the first start needs**: the converter's buffers (1.6 MB) are the last thing of the BSS (the include at the very
  end of the main source): they load with the program, and a second `Mshrink` after the data's load frees them, without
  changing a reference (`basepage`: `falcon.i`).
- **The installation in little memory**: the output written as it goes (the block, then the file, the header at the end). Room: buffers of the
  game unused yet, just before the buffers given back (cleared after).

## Checking
The dangers are a pointer kept across a miss, and a block the game changes (read again: the change is lost). Both are
provoked: `-DIMG_STRESS=size`: the cache far smaller than a real one, blocks copied from the whole file kept in memory; a block
put out is **compared with the original, then spoilt**. Every scene under the bench, against the model: any stale pointer shows as
differences, any written block as an internal error. Wing Commander: 340 KB: 0 difference, no block changed.
One kept pointer had to be handled by hand (`tx_ctx`, the font: its use noted, its key cleared when put out).
- `image_cache.py`: how many reads, how big, at the start of a mission and in flight.
- `scripts/mem_test.sh` (template): `--trace os_base,gemdos`: Mxalloc, Mshrink, each Fread in the log; captures at 4 and 14 MB.
- The first installation **from an empty data folder at 4 MB**, its files compared to the bit.
Measured, 27 missions in a quiet flight: start 35-40 reads, 400-500 KB; flight 4-16 reads, 30-252 KB. A big fight: not measured.
