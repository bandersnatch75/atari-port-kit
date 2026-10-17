#!/usr/bin/env python3
"""Desassembleur 68000 par descente recursive sur l'image memoire du jeu.

Suit les branchements (bra/bcc/dbcc/bsr/jsr/jmp vers adresses connues) depuis un ou
plusieurs points d'entree, ne desassemble que le code atteint, et pose des labels.

Usage : rdisasm.py ADR [ADR...] [--out fichier] [--labels fichier]
  --labels : fichier texte "ADR nom" pour nommer les routines au fur et a mesure de l'analyse
"""
import argparse
import os
import re
import sys

from capstone import Cs, CS_ARCH_M68K, CS_MODE_M68K_000

sys.path.insert(0, os.path.dirname(__file__))
import memimage  # noqa: E402

STOP = {"rts", "rte", "rtr", "jmp", "bra", "illegal"}
BRANCH_RE = re.compile(r"^(b[a-z]{2}|bra|bsr|db[a-z]{1,2}|jsr|jmp)(\.[bwl])?$")
ABS_RE = re.compile(r"^\$([0-9a-f]+)(\.[wl])?$")


def target(ins):
    """Adresse cible d'un branchement si elle est statique, sinon None."""
    m = BRANCH_RE.match(ins.mnemonic)
    if not m:
        return None
    op = ins.op_str.split(",")[-1].strip()
    t = ABS_RE.match(op)
    return int(t.group(1), 16) if t else None


def explore(mem, entries):
    md = Cs(CS_ARCH_M68K, CS_MODE_M68K_000)
    code, labels, calls = {}, set(entries), set(entries)
    todo = list(entries)
    while todo:
        pc = todo.pop()
        while pc not in code and 0 <= pc < len(mem):
            ins = next(md.disasm(mem[pc:pc + 10], pc), None)
            if ins is None:
                break
            code[pc] = ins
            t = target(ins)
            base = ins.mnemonic.split(".")[0]
            if t is not None and t < len(mem):
                labels.add(t)
                if base in ("bsr", "jsr"):
                    calls.add(t)
                todo.append(t)
            if base in STOP:
                break
            pc += ins.size
    return code, labels, calls


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("entries", nargs="+", type=lambda s: int(s, 0))
    ap.add_argument("--out")
    ap.add_argument("--labels")
    a = ap.parse_args()
    mem = memimage.load()
    names = {}
    if a.labels and os.path.exists(a.labels):
        for line in open(a.labels):
            line = line.split(";")[0].split()
            if len(line) >= 2:
                names[int(line[0], 16)] = line[1]
    code, labels, calls = explore(mem, a.entries)

    def lab(addr):
        return names.get(addr) or (f"sub_{addr:05x}" if addr in calls else f"loc_{addr:05x}")

    out = open(a.out, "w") if a.out else sys.stdout
    prev_end = None
    for pc in sorted(code):
        ins = code[pc]
        if prev_end is not None and pc != prev_end:
            print("", file=out)
        if pc in labels:
            if pc in calls:
                print(f"\n; ---------------- {lab(pc)}", file=out)
            print(f"{lab(pc)}:", file=out)
        op = ins.op_str
        t = target(ins)
        if t is not None and t in labels:
            op = re.sub(r"\$[0-9a-f]+(\.[wl])?$", lab(t), op)
        raw = mem[pc:pc + ins.size].hex()
        print(f"  {pc:05x}  {raw:<20} {ins.mnemonic:<8} {op}", file=out)
        prev_end = pc + ins.size
    print(f"{len(code)} instructions, {len(calls)} routines", file=sys.stderr)


if __name__ == "__main__":
    main()
