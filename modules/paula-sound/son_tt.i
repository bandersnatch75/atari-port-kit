; son_tt.i - the TT's sound: no DSP nor matrix; the 68030 does Paula's work (son.a56 on
; the Falcon). The original player runs as on the Falcon (son_tick, 50 ticks per second);
; at each VBL, tt_son_mixer resamples the 8 active voices (registers of the fake Paula:
; address, length, period, volume; at the end of a segment, the loop = the current registers,
; like Paula) and mixes them (voices 0, 3, 4, 7 on the left; 1, 2, 5, 6 on the right) into a ring that the
; TT's DMA sound reads in a loop (signed 8 bits, stereo, 12517 Hz). The ring is filled up to
; TT_AVANCE frames ahead of the read position of the DMA (like CIBLE in son.a56).
;
; Voices: VX_POS = current byte, VX_REM = bytes before the end of the segment, VX_FRAC (low word) =
; fine position (16 bits). Volume: table tt_vol (sample x volume / 64: full scale per
; voice, like Paula; 8 bits: louder than half of the DSP), sum clipped (tt_ecret).

TT_SON_K	equ	18570689	; 16.16 step = TT_SON_K / period (3546895 x 65536 / 12517)
TT_ANNEAU	equ	2048		; frames of the DMA ring (2 bytes: left, right)
TT_AVANCE	equ	500		; frames ahead of the reading aimed at (40 ms)
TT_FIN_MAX	equ	8192		; longer segment: no end during a call (< 2048 x 2.3)
TT_TAMPONS	equ	4*TT_ANNEAU+65*512+1024	; left and right words, volumes, clipping
TT_DMA_CTRL	equ	$ffff8901	; bit 0 play, bit 1 loop
TT_DMA_MODE	equ	$ffff8921	; bits 0-1: 1 = 12517 Hz; bit 7 = 0: stereo

	section	text

; Memory (ring in ST-RAM, buffers and tables in fast RAM), tables, playing started.
; Z = 1 on failure (no sound).
tt_son_init:
	move.l	#2*TT_ANNEAU,d0
	bsr	alloc_stram
	beq	.f
	move.l	d0,tt_anneau
	move.w	#3,mx_mode
	move.l	#TT_TAMPONS,d0
	bsr	alloc_stram
	clr.w	mx_mode
	tst.l	d0
	beq	.f
	move.l	d0,tt_gauche
	add.l	#2*TT_ANNEAU,d0
	move.l	d0,tt_droite
	add.l	#2*TT_ANNEAU,d0
	move.l	d0,tt_vol
	add.l	#65*512+512,d0
	move.l	d0,tt_ecret		; (middle of the table: sum 0)
	move.l	tt_vol,a0		; volumes: for each volume 0-64, the 256 bytes (unsigned
	moveq	#0,d2			;  as an index) -> signed sample x volume / 64
.v:	moveq	#0,d1
.o:	move.b	d1,d0
	ext.w	d0
	muls.w	d2,d0
	asr.w	#6,d0
	move.w	d0,(a0)+
	addq.w	#1,d1
	cmp.w	#256,d1
	bne.s	.o
	addq.w	#1,d2
	cmp.w	#65,d2
	bne.s	.v
	move.w	#-512,d0		; clipping: sum -512..511 -> -128..127
.c:	move.w	d0,d1
	cmp.w	#127,d1
	ble.s	.c1
	moveq	#127,d1
.c1:	cmp.w	#-128,d1
	bge.s	.c2
	moveq	#-128,d1
.c2:	move.b	d1,(a0)+
	addq.w	#1,d0
	cmp.w	#512,d0
	bne.s	.c
	bsr	tt_son_silence
	clr.b	TT_DMA_CTRL.w
	move.l	tt_anneau,d0		; start and end of the ring (high, middle, low bytes)
	swap	d0
	move.b	d0,$ffff8903.w
	rol.l	#8,d0
	move.b	d0,$ffff8905.w
	rol.l	#8,d0
	move.b	d0,$ffff8907.w
	add.l	#2*TT_ANNEAU,d0
	swap	d0
	move.b	d0,$ffff890f.w
	rol.l	#8,d0
	move.b	d0,$ffff8911.w
	rol.l	#8,d0
	move.b	d0,$ffff8913.w
	move.b	#1,TT_DMA_MODE.w	; 12517 Hz, stereo
	move.b	#3,TT_DMA_CTRL.w	; play in a loop
	moveq	#1,d0
.f:	rts

tt_son_fin:
	clr.b	TT_DMA_CTRL.w
	rts

; Silence: ring at zero, voices stopped (bank change: the tick is suspended)
tt_son_silence:
	movem.l	d0/a0,-(sp)
	move.l	tt_anneau,a0
	move.w	#2*TT_ANNEAU/4-1,d0
.e:	clr.l	(a0)+
	dbra	d0,.e
	lea	son_voix,a0
	moveq	#SON_NV-1,d0
.v:	clr.w	VX_ACT(a0)
	clr.w	VX_DEP(a0)
	lea	VX_TAILLE(a0),a0
	dbra	d0,.v
	movem.l	(sp)+,d0/a0
	rts

; d0.l = frame read by the DMA (0 to TT_ANNEAU - 1)
tt_son_lecture:
	moveq	#0,d0
	move.b	$ffff8909.w,d0
	lsl.l	#8,d0
	move.b	$ffff890b.w,d0
	lsl.l	#8,d0
	move.b	$ffff890d.w,d0
	sub.l	tt_anneau,d0
	lsr.l	#1,d0
	and.l	#TT_ANNEAU-1,d0
	rts

; At each VBL (son_vbl, after the ticks): the frames missing up to TT_AVANCE ahead of the
; reading. Destroys all the registers (son_vbl saves them).
tt_son_mixer:
	bsr.s	tt_son_lecture
	move.l	tt_ecrit,d1
	move.l	d1,d2			; current lead (writing - reading)
	sub.l	d0,d2
	and.l	#TT_ANNEAU-1,d2
	cmp.l	#TT_AVANCE,d2
	bls.s	.ok
	move.l	d0,d1			; the writing is behind the reading: start again ahead
	moveq	#0,d2
.ok:	move.l	#TT_AVANCE,d3
	sub.l	d2,d3			; d3 = N frames to produce
	ble	.f
	move.l	d1,-(sp)		; (start of the writing)
	move.l	d3,-(sp)		; (N)
	move.l	tt_gauche,a0		; buffers at zero
	move.l	tt_droite,a1
	move.w	d3,d0
	subq.w	#1,d0
.z:	clr.w	(a0)+
	clr.w	(a1)+
	dbra	d0,.z
	lea	son_voix,a2
	lea	son_paula+$a0,a3
	moveq	#0,d7
.voix:	tst.w	VX_ACT(a2)
	beq.s	.suiv
	tst.w	VX_DEP(a2)		; start: from the beginning (address and length taken at the DMACON)
	beq.s	.cote
	clr.w	VX_DEP(a2)
	move.l	VX_DEB(a2),VX_POS(a2)
	move.l	VX_LONG(a2),VX_REM(a2)
	clr.l	VX_FRAC(a2)
.cote:	move.l	tt_gauche,a6
	move.b	.cotes(pc,d7.w),d0
	beq.s	.g
	move.l	tt_droite,a6
.g:	move.l	(sp),d3
	move.w	d7,-(sp)
	bsr.s	tt_voix
	move.w	(sp)+,d7
.suiv:	lea	VX_TAILLE(a2),a2
	lea	16(a3),a3
	addq.w	#1,d7
	cmp.w	#SON_NV,d7
	bne.s	.voix
	move.l	(sp)+,d3		; N
	move.l	(sp)+,d1		; writing
	move.l	d1,d0			; next position
	add.l	d3,d0
	and.l	#TT_ANNEAU-1,d0
	move.l	d0,tt_ecrit
	move.l	tt_anneau,a0		; left, right clipped -> ring (with the wrap to the start)
	lea	(a0,d1.l*2),a1
	move.l	tt_gauche,a4
	move.l	tt_droite,a5
	move.l	tt_ecret,a6
	move.l	#TT_ANNEAU,d2
	sub.l	d1,d2			; frames before the end of the ring
.m:	move.l	d3,d4
	cmp.l	d2,d4
	bls.s	.m1
	move.l	d2,d4
.m1:	sub.l	d4,d3
	subq.w	#1,d4
.e:	move.w	(a4)+,d0
	move.b	(a6,d0.w),(a1)+
	move.w	(a5)+,d0
	move.b	(a6,d0.w),(a1)+
	dbra	d4,.e
	move.l	a0,a1			; the rest at the start of the ring
	move.l	#TT_ANNEAU,d2
	tst.l	d3
	bne.s	.m
.f:	rts
.cotes:	dc.b	0,1,1,0,0,1,1,0
	even

; One voice: a2 = voice, a3 = its registers (address.l, length.w in words, period.w,
; volume.w), a6 = buffer of its side (words), d3.l = N frames -> added to the buffer.
tt_voix:
	moveq	#0,d1			; 16.16 step: d4 = integer part, d5 = fraction
	move.w	6(a3),d1
	cmp.w	#SON_PER_MIN,d1
	bhs.s	.per
	move.w	#SON_PER_MIN,d1
.per:	move.l	#TT_SON_K,d4
	divu.l	d1,d4
	move.w	d4,d5
	clr.w	d4
	swap	d4
	moveq	#0,d0			; volume (0-64) -> table
	move.w	8(a3),d0
	cmp.w	#64,d0
	bls.s	.vol
	moveq	#64,d0
.vol:	lsl.l	#8,d0
	add.l	d0,d0
	move.l	tt_vol,a5
	add.l	d0,a5
	move.l	VX_POS(a2),a4
	move.l	VX_REM(a2),d2
	move.w	VX_FRAC+2(a2),d6
.seg:	tst.l	d3
	beq	.fini
	move.l	d3,d1			; d1 = frames of this piece: up to the end of the segment or N
	cmp.l	#TT_FIN_MAX,d2
	bhs.s	.k
	move.l	d2,d0			; ceil(((rem << 16) - fraction) / step)
	swap	d0
	clr.w	d0
	moveq	#0,d1
	move.w	d6,d1
	sub.l	d1,d0
	move.l	d4,d1
	swap	d1
	move.w	d5,d1
	add.l	d1,d0
	subq.l	#1,d0
	divu.l	d1,d0
	move.l	d3,d1
	cmp.l	d0,d1
	bls.s	.k
	move.l	d0,d1
.k:	sub.l	d1,d3
	move.l	d2,-(sp)
	move.w	d1,d2
	subq.w	#1,d2
	moveq	#0,d0			; (unsigned index of the table: low byte only)
	moveq	#0,d7			; bytes advanced in the segment
.t:	move.b	(a4,d7.l),d0
	move.w	(a5,d0.w*2),d1
	add.w	d1,(a6)+
	add.w	d5,d6
	addx.l	d4,d7
	dbra	d2,.t
	move.l	(sp)+,d2
	add.l	d7,a4
	sub.l	d7,d2
	bgt.s	.seg
.recharge:				; end of the segment: the loop (current registers), with what
	neg.l	d2			;  was read beyond
	move.l	(a3),a4
	moveq	#0,d0
	move.w	4(a3),d0
	add.l	d0,d0
	bne.s	.l
	moveq	#2,d0
.l:	add.l	d2,a4
	sub.l	d2,d0
	move.l	d0,d2
	ble.s	.recharge
	bra	.seg
.fini:	move.l	a4,VX_POS(a2)
	move.l	d2,VX_REM(a2)
	move.w	d6,VX_FRAC+2(a2)
	rts

	section	bss
tt_anneau:	ds.l	1		; DMA ring (ST-RAM)
tt_ecrit:	ds.l	1		; next frame to write
tt_gauche:	ds.l	1		; words of the left, right voices (N frames)
tt_droite:	ds.l	1
tt_vol:		ds.l	1		; 65 x 256 words
tt_ecret:	ds.l	1		; middle of the clipping table
	section	text
