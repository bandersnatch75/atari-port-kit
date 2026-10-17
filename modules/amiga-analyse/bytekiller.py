#!/usr/bin/env python3
"""Decompresseur ByteKiller, transcription de la routine du bootblock de Beast ($60070).

Format (lu a l'envers, mots longs big-endian) :
  +0 : distance jusqu'a la fin des donnees compressees
  fin-4 : taille decompressee ; fin-8 : checksum (EOR) ; fin-12 : premier mot de bits
La sortie est ecrite de la fin vers le debut.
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
    """Decompresse le bloc ByteKiller commencant a `start`. Retourne (octets, checksum_ok)."""
    end = start + struct.unpack(">I", data[start:start + 4])[0]
    src = _Bits(data, end)
    size = src.long()
    out = bytearray(size)
    dst = size
    chk = src.long()
    bits = src.long()
    chk ^= bits

    def getbit():
        # lsr.l #1,d0 ; si d0 devient nul, recharger un mot long (avec bit sentinelle)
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
                # 00 : 1 a 8 octets litteraux
                n = getbits(3) + 1
            else:
                # 01 : copie de 2 octets, distance sur 8 bits
                off = getbits(8)
                dst = _copy(out, dst, off, 2)
                continue
        else:
            t = getbits(2)
            if t == 3:
                # 111 : 9 a 264 octets litteraux
                n = getbits(8) + 9
            elif t < 2:
                # 100 / 101 : copie de 3 ou 4 octets, distance sur 9 ou 10 bits
                off = getbits(9 + t)
                dst = _copy(out, dst, off, t + 3)
                continue
            else:
                # 110 : copie de N+1 octets (N sur 8 bits), distance sur 12 bits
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
    print(f"{len(res)} octets, checksum {'OK' if ok else 'ERREUR'}", file=sys.stderr)
    if len(sys.argv) > 3:
        open(sys.argv[3], "wb").write(res)
