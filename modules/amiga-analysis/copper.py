#!/usr/bin/env python3
"""Decodes an Amiga copper list from the memory image of the game.

Usage: copper.py ADDR [max_instructions]
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(__file__))
import memimage  # noqa: E402

REGS = {0x080: "COP1LC", 0x084: "COP2LC", 0x088: "COPJMP1", 0x08A: "COPJMP2",
        0x08E: "DIWSTRT", 0x090: "DIWSTOP", 0x092: "DDFSTRT", 0x094: "DDFSTOP",
        0x096: "DMACON", 0x09A: "INTENA", 0x09C: "INTREQ",
        0x100: "BPLCON0", 0x102: "BPLCON1", 0x104: "BPLCON2", 0x108: "BPL1MOD", 0x10A: "BPL2MOD"}
for i in range(8):
    REGS[0x0E0 + i * 4] = f"BPL{i + 1}PTH"
    REGS[0x0E2 + i * 4] = f"BPL{i + 1}PTL"
    REGS[0x120 + i * 4] = f"SPR{i}PTH"
    REGS[0x122 + i * 4] = f"SPR{i}PTL"
for i in range(32):
    REGS[0x180 + i * 2] = f"COLOR{i:02d}"


def decode(mem, addr, limit=2000):
    out = []
    for _ in range(limit):
        w1, w2 = struct.unpack(">HH", mem[addr:addr + 4])
        if w1 & 1:
            kind = "SKIP" if w2 & 1 else "WAIT"
            if w1 == 0xFFFF and w2 == 0xFFFE:
                out.append((addr, "END", None, None))
                break
            out.append((addr, kind, (w1 >> 8) & 0xFF, (w1 >> 1) & 0x7F))
        else:
            out.append((addr, "MOVE", w1 & 0x1FE, w2))
        addr += 4
    return out


if __name__ == "__main__":
    mem = memimage.load()
    a = int(sys.argv[1], 0)
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 2000
    for adr, kind, x, y in decode(mem, a, n):
        if kind == "MOVE":
            print(f"{adr:05x}  {REGS.get(x, f'${x:03x}'):<9} = ${y:04x}")
        elif kind == "END":
            print(f"{adr:05x}  END")
        else:
            print(f"{adr:05x}  {kind} line ${x:02x} x=${y * 2:02x}")
