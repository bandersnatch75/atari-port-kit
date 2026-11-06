; Extract of wingcommander-falcon src/sound.i: the OPL2 program on the DSP, the codec's matrix, the writes sent (not assembled here).

	ifd	ADLIB
OPL_ISR		equ	$ffffa202	; the DSP's host port : bit 1 transmitter free
OPL_DATA	equ	$ffffa204
; The matrix to the DAC from the DSP (24 585 Hz), opl.a56 loaded, its tables, its sound started : src/opl.a56 (as
; beast-falcon's, the machine's path). Falcon only ; the matrix given back by snd_opl_stop
snd_opl_start:
	movem.l	d0-d2/a0-a2,-(sp)
	lea	snd_matrix,a0
	move.w	$ffff8930.w,(a0)+
	move.w	$ffff8932.w,(a0)+
	move.w	$ffff8934.w,(a0)+
	move.w	$ffff8936.w,(a0)+
	move.w	$ffff8938.w,(a0)+
	move.w	$ffff893a.w,(a0)+
	move.w	$ffff8920.w,(a0)+
	move.w	#$0091,$ffff8930.w		; source : the DSP's transmitter, 25 MHz, no handshake
	move.w	#$2000,$ffff8932.w		; destination : the DAC <- the DSP
	move.b	#3,$ffff8935.w			; 25.175 MHz / 256 / 4 = 24 585 Hz
	move.b	#2,$ffff8937.w			; the DAC : the matrix
	clr.w	$ffff8920.w			; one stereo track
	clr.b	$ffff8939.w
	clr.w	$ffff893a.w
	clr.w	-(sp)				; Dsp_ExecBoot(loader, 512 words), then the program
	move.l	#512,-(sp)
	pea	dg_loader
	move.w	#110,-(sp)
	trap	#14
	lea	12(sp),sp
	clr.b	$ffffa200.w			; (no interrupt of the host port on the 68030's side)
	lea	opl_code,a0
	move.w	#DSP_OPL_WORDS-1,d1
.c:	moveq	#0,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	bsr.s	.w
	dbra	d1,.c
	moveq	#3,d0
	bsr.s	.w
	moveq	#1,d0				; the tables
	bsr.s	.w
	lea	opl_tables,a0
	move.w	#OPL_TABLE_WORDS-1,d1
.t:	move.l	(a0)+,d0
	bsr.s	.w
	dbra	d1,.t
	moveq	#5,d0				; the sound
	bsr.s	.w
	movem.l	(sp)+,d0-d2/a0-a2
	rts
.w:	btst	#1,OPL_ISR.w
	beq.s	.w
	move.l	d0,OPL_DATA.w
	rts
; The writes waiting (ad_buf) to the DSP : Timer A's interrupt ; the DSP takes each at once (fast interrupt)
snd_opl_send:
	lea	ad_buf,a0
	move.w	ad_tail,d1
.l:	cmp.w	ad_head,d1
	beq.s	.f
	moveq	#100,d2				; (the port busy too long : the rest at the next tick)
.w:	btst	#1,OPL_ISR.w
	bne.s	.o
	subq.w	#1,d2
	bne.s	.w
	bra.s	.f
.o:	moveq	#0,d0
	move.w	(a0,d1.w),d0
	move.l	d0,OPL_DATA.w
	addq.w	#2,d1
	and.w	#2*AD_BUF-1,d1
	bra.s	.l
.f:	move.w	d1,ad_tail
	rts
; The DSP silent, the matrix back
snd_opl_stop:
	movem.l	d0-d1/a0-a1,-(sp)
	bsr	snd_opl_send
	move.l	#20000,d1
.w:	btst	#1,OPL_ISR.w
	bne.s	.o
	subq.l	#1,d1
	bne.s	.w
	bra.s	.m
.o:	move.l	#$ffffff,OPL_DATA.w
.m:	lea	snd_matrix,a0
	move.w	(a0)+,$ffff8930.w
	move.w	(a0)+,$ffff8932.w
	move.w	(a0)+,$ffff8934.w
	move.w	(a0)+,$ffff8936.w
	move.w	(a0)+,$ffff8938.w
	move.w	(a0)+,$ffff893a.w
	move.w	(a0)+,$ffff8920.w
	movem.l	(sp)+,d0-d1/a0-a1
	rts

; The AdLib's start (0xc348 : the driver's entry 2, the timbres ; 0xc4ae : the drums' programs, channels 10-26)
