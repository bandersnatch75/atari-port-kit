#!/usr/bin/env python3
"""ByteKiller decompressor, a transcription of the routine of Beast's bootblock ($60070).

Format (read backwards, big-endian long words):
  +0: distance to the end of the compressed data
  end-4: decompressed size; end-8: checksum (EOR); end-12: first word of bits
The output is written from the end towards the start.
"""
import struct
import sys


class _Bits:
    def __init__(self, data, end):
        self.data, self.pos = data, end

    def long(self):
        self.pos -= 4
        return struct.unpack(">I", self.data[self.pos:self.pos + 4])[0]


def decrunch(data, start=0):
    """Decompresses the ByteKiller block starting at `start`. Returns (bytes, checksum_ok)."""
    end = start + struct.unpack(">I", data[start:start + 4])[0]
    src = _Bits(data, end)
    size = src.long()
    out = bytearray(size)
    dst = size
    chk = src.long()
    bits = src.long()
    chk ^= bits

    def getbit():
        # lsr.l #1,d0; if d0 becomes zero, reload a long word (with a sentinel bit)
        nonlocal bits, chk
        b = bits & 1
        bits >>= 1
        if bits == 0:
            bits = src.long()
            chk ^= bits
            b = bits & 1
            bits = (bits >> 1) | 0x80000000
        return b

    def getbits(n):
        v = 0
        for _ in range(n):
            v = (v << 1) | getbit()
        return v

    while dst > 0:
        if not getbit():
            if not getbit():
                # 00: 1 to 8 literal bytes
                n = getbits(3) + 1
            else:
                # 01: copy of 2 bytes, 8-bit distance
                off = getbits(8)
                dst = _copy(out, dst, off, 2)
                continue
        else:
            t = getbits(2)
            if t == 3:
                # 111: 9 to 264 literal bytes
                n = getbits(8) + 9
            elif t < 2:
                # 100 / 101: copy of 3 or 4 bytes, 9 or 10-bit distance
                off = getbits(9 + t)
                dst = _copy(out, dst, off, t + 3)
                continue
            else:
                # 110: copy of N+1 bytes (8-bit N), 12-bit distance
                n = getbits(8)
                off = getbits(12)
                dst = _copy(out, dst, off, n + 1)
                continue
        for _ in range(n):
            dst -= 1
            out[dst] = getbits(8)
    return bytes(out), chk == 0


def _copy(out, dst, off, n):
    for _ in range(n):
        dst -= 1
        out[dst] = out[dst + off]
    return dst


if __name__ == "__main__":
    data = open(sys.argv[1], "rb").read()
    start = int(sys.argv[2], 0) if len(sys.argv) > 2 else 0
    res, ok = decrunch(data, start)
    print(f"{len(res)} bytes, checksum {'OK' if ok else 'ERROR'}", file=sys.stderr)
    if len(sys.argv) > 3:
        open(sys.argv[3], "wb").write(res)
