#!/usr/bin/env python3
"""Desassembleur 68000 minimal pour binaires Amiga (format hunk) ou bruts.

Usage :
  disasm.py fichier [--raw] [--base ADR] [--start OFF] [--len N]

Sans --raw, le fichier est lu comme un executable hunk (HUNK_HEADER $3f3)
et le premier hunk de code est desassemble avec base 0.
"""
import argparse
import struct
import sys

from capstone import Cs, CS_ARCH_M68K, CS_MODE_M68K_000


def load_hunk(data):
    """Retourne le contenu du premier HUNK_CODE d'un executable Amiga."""
    if struct.unpack(">I", data[:4])[0] != 0x3F3:
        raise ValueError("pas un executable hunk")
    pos = 4
    while struct.unpack(">I", data[pos:pos + 4])[0]:  # noms de librairies residents
        pos += 4 + struct.unpack(">I", data[pos:pos + 4])[0] * 4
    pos += 4
    _, first, last = struct.unpack(">III", data[pos:pos + 12])
    pos += 12 + (last - first + 1) * 4
    while pos < len(data):
        kind = struct.unpack(">I", data[pos:pos + 4])[0] & 0x3FFFFFFF
        if kind in (0x3E9, 0x3EA):  # HUNK_CODE / HUNK_DATA
            n = struct.unpack(">I", data[pos + 4:pos + 8])[0] * 4
            return data[pos + 8:pos + 8 + n]
        raise ValueError(f"hunk inattendu ${kind:x}")
    raise ValueError("aucun hunk de code")


def disasm(code, base, start, length, out=sys.stdout):
    md = Cs(CS_ARCH_M68K, CS_MODE_M68K_000)
    md.skipdata = True
    end = len(code) if length is None else min(len(code), start + length)
    for ins in md.disasm(code[start:end], base + start):
        raw = code[ins.address - base:ins.address - base + ins.size].hex()
        print(f"{ins.address:06x}  {raw:<20} {ins.mnemonic:<8} {ins.op_str}", file=out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("file")
    ap.add_argument("--raw", action="store_true", help="fichier brut, pas un hunk")
    ap.add_argument("--base", type=lambda s: int(s, 0), default=0)
    ap.add_argument("--start", type=lambda s: int(s, 0), default=0)
    ap.add_argument("--len", type=lambda s: int(s, 0), default=None)
    a = ap.parse_args()
    data = open(a.file, "rb").read()
    code = data if a.raw else load_hunk(data)
    disasm(code, a.base, a.start, a.len)


if __name__ == "__main__":
    main()
