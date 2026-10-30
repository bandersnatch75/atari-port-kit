*=======================================================*
*	Floppy version (docs/disquettes.md): floppy change in drive A:. The TOS spots a
*	change through its VBL (flopvbl, write protect line), which does not run during the game (the VBL
*	is AGT's): the GEMDOS would keep the directory and the FAT of the previous floppy. disque_changement
*	makes it believe in a certain change (method of the Atari Compendium, "forcing a media change"):
*	hdv_mediach answers 2 (changed) for A:, hdv_rw -14 (E_CHNG), hdv_bpb puts the vectors back and calls the real one;
*	a Dfree on A: triggers the reread. To call in supervisor mode.
*-------------------------------------------------------*

	.globl	_disque_changement

hdv_bpb		=	$472
hdv_rw		=	$476
hdv_mediach	=	$47e

	.text

; --------------------------------------------------------------
; void disque_changement(): the GEMDOS will read the floppy of drive A: again at its next access
; --------------------------------------------------------------
_disque_changement:
	movem.l	d2/a2,-(sp)
	move.l	hdv_bpb.w,ancien_bpb
	move.l	hdv_rw.w,ancien_rw
	move.l	hdv_mediach.w,ancien_mch
	move.l	#nouveau_bpb,hdv_bpb.w
	move.l	#nouveau_rw,hdv_rw.w
	move.l	#nouveau_mch,hdv_mediach.w
	move.w	#1,-(sp)			; Dfree(buffer, drive 1 = A:)
	pea	dfree_tampon
	move.w	#$36,-(sp)
	trap	#1
	addq.l	#8,sp
	move.l	ancien_bpb,hdv_bpb.w		; (already put back by nouveau_bpb if the GEMDOS called it)
	move.l	ancien_rw,hdv_rw.w
	move.l	ancien_mch,hdv_mediach.w
	movem.l	(sp)+,d2/a2
	rts

nouveau_mch:
	tst.w	4(sp)				; drive A:?
	bne.s	.autre
	moveq	#2,d0				; changed
	rts
.autre:	move.l	ancien_mch,-(sp)
	rts

nouveau_rw:					; Rwabs(rwflag.w, buf.l, count.w, recno.w, dev.w)
	tst.w	14(sp)
	bne.s	.autre
	moveq	#-14,d0				; E_CHNG
	rts
.autre:	move.l	ancien_rw,-(sp)
	rts

nouveau_bpb:
	move.l	ancien_bpb,hdv_bpb.w
	move.l	ancien_rw,hdv_rw.w
	move.l	ancien_mch,hdv_mediach.w
	move.l	ancien_bpb,-(sp)
	rts

	.bss
ancien_bpb:	ds.l	1
ancien_rw:	ds.l	1
ancien_mch:	ds.l	1
dfree_tampon:	ds.l	4
