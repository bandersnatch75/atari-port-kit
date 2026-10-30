#!/usr/bin/env python3
"""Compressed program (floppy version: BEAST1M.PRG -> BEAST.PRG on floppy 1, docs/disquettes.md): a PRG that
unpacks itself at startup.

The PRG produced: GEMDOS header (TEXT = unpacker + parameters + lzm stream, no DATA, a BSS big enough for the
original program, no relocation); at startup, the start of the unpacker copies its tail, the parameters and the
stream to the top of the program's memory (under the starting stack), jumps there; the tail unpacks the original program
(text, data, relocation table) in its place (start of the TEXT), applies the relocation, clears the BSS, fixes the
basepage (lengths and addresses of the segments), restores the starting stack and jumps to the program: it does not see the
difference. Decompression: the routine lzm_depack of src/lzm.s (independent of its address), assembled with the
unpacker by vasm (raw binary).

Usage: compacte_prg.py INPUT.PRG OUTPUT.PRG
"""
import os
import re
import struct
import subprocess
import sys
import tempfile

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.dirname(ICI)
VASM = os.path.expanduser("~/Projets/beast-falcon/tools/bin/vasmm68k_mot")
LZM = os.path.join(RACINE, "build", "lzm")

DECOMPACTEUR = r"""
; unpacker (tools-py/compacte_prg.py): a5 basepage, a4 starting stack, a6 start of the TEXT
debut:
	move.l	4(sp),a5			; basepage
	move.l	sp,a4				; starting stack (4(sp): the basepage, for the program)
	lea	queue(pc),a0
	move.l	#fin-queue,d0			; bytes to copy (tail, parameters, stream; beyond a 16-bit displacement)
	move.l	4(a5),d1			; p_hitpa
	sub.l	#8192,d1			; (under the starting stack)
	sub.l	d0,d1
	and.w	#-4,d1
	move.l	d1,a2
	move.l	a2,a3
	addq.l	#3,d0
	lsr.l	#2,d0
.cp:	move.l	(a0)+,(a2)+
	subq.l	#1,d0
	bne.s	.cp
	jmp	(a3)

queue:
	move.l	8(a5),a6			; p_tbase: the original program goes there
	lea	param(pc),a0
	move.l	12(a0),-(sp)			; decompressed size (text + data + relocation)
	move.l	a6,-(sp)
	pea	flux+12(pc)			; (after "LZM1", size, gap: close by, before the stream)
	bsr	_lzm_depack
	lea	12(sp),sp
	lea	param(pc),a0
	move.l	a6,a1
	add.l	(a0),a1
	add.l	4(a0),a1			; relocation table
	move.l	a6,d2
	move.l	(a1)+,d1
	beq.s	.bss
	move.l	a6,a2
	add.l	d1,a2
	add.l	d2,(a2)
.rl:	moveq	#0,d1
	move.b	(a1)+,d1
	beq.s	.bss
	cmp.b	#1,d1
	bne.s	.ad
	lea	254(a2),a2
	bra.s	.rl
.ad:	add.l	d1,a2
	add.l	d2,(a2)
	bra.s	.rl
.bss:	lea	param(pc),a0			; BSS cleared (the relocation table was there)
	move.l	a6,a1
	add.l	(a0),a1
	add.l	4(a0),a1
	move.l	8(a0),d0
	beq.s	.bp
.z:	clr.b	(a1)+
	subq.l	#1,d0
	bne.s	.z
.bp:	move.l	(a0),d0				; basepage: segments of the original program
	move.l	d0,12(a5)			; p_tlen
	add.l	a6,d0
	move.l	d0,16(a5)			; p_dbase
	move.l	4(a0),20(a5)			; p_dlen
	add.l	4(a0),d0
	move.l	d0,24(a5)			; p_bbase
	move.l	8(a0),28(a5)			; p_blen
	move.l	a4,sp
	jmp	(a6)

"""


def depack_source():
    """The routine _lzm_depack of src/lzm.s (up to the next routine)."""
    s = open(os.path.join(RACINE, "src", "lzm.s")).read()
    a = s.index("_lzm_depack:")
    b = s.index("; ----", a)
    return s[a:b]


def main():
    entree, sortie = sys.argv[1:3]
    d = open(entree, "rb").read()
    magic, tl, dl, bl, sl, _, flags, absf = struct.unpack(">HIIIIIIH", d[:28])
    assert magic == 0x601A and absf == 0, entree
    td = d[28:28 + tl + dl]
    reloc = d[28 + tl + dl + sl:]
    image = td + reloc
    with tempfile.TemporaryDirectory() as t:
        open(os.path.join(t, "i.bin"), "wb").write(image)
        subprocess.run([LZM, os.path.join(t, "i.bin"), os.path.join(t, "i.lzm")], check=True,
                       stdout=subprocess.DEVNULL)
        flux = open(os.path.join(t, "i.lzm"), "rb").read()
        assert flux[:4] == b"LZM1"
        src = (DECOMPACTEUR + depack_source() + "\n\teven\nparam:\n\tdc.l\t%d,%d,%d,%d\nflux:\n\tincbin\t\"i.lzm\"\n"
               "\teven\n\tcnop\t0,4\nfin:\n" % (tl, dl, bl, len(image)))
        open(os.path.join(t, "s.s"), "w").write(src)
        subprocess.run([VASM, "-Fbin", "-quiet", "-m68000", "-o", os.path.join(t, "s.bin"), os.path.join(t, "s.s")],
                       check=True, cwd=t)
        texte = open(os.path.join(t, "s.bin"), "rb").read()
    texte += bytes(len(texte) & 1)
    besoin = tl + dl + max(bl, len(reloc))      # (the original program, its relocation table, its BSS)
    bss = max(0, besoin - len(texte)) + 256
    out = struct.pack(">HIIIIIIH", 0x601A, len(texte), 0, bss, 0, 0, flags, 0) + texte + struct.pack(">I", 0)
    open(sortie, "wb").write(out)
    print(f"{os.path.basename(sortie)}: {len(d)} -> {len(out)} bytes")


if __name__ == "__main__":
    main()
