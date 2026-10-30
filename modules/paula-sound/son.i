; son.i - the game's sound (docs/son.md): David Whittaker's player of the original (68000 code,
; music and samples: son_plaine.bin) runs as it is on the 68030, its writes into
; Paula (the Amiga's sound chip) going to a fake Paula in memory; at each VBL, the state
; of the voices goes to the DSP (son.a56), which imitates Paula and outputs the sound.
;
; son_init / son_fin (supervisor), son_musique (d0.w = tune), son_bruitage (d0.w = code of
; the original: voice x $100 + number), son_arret: requests handled at the next VBL, like the
; calls $500, $538 and $51c of the original. son_banque (d0.w = SON_B_PLAINE, SON_B_FIN): changes
; the player (the original loads another file at $500), outside the interrupt; son_fini goes to 1
; at the end of the tune (the player cuts its voices).
;
; -DSON_SEPARE=0: like the Amiga, a sound effect takes one of the 4 voices from the music. By default,
; separate voices: the sound effects have their own voices (4-7 of the DSP), the music goes on.

	ifnd	SON_SEPARE
SON_SEPARE	equ	1
	endc

	include	"son_banques.i"
	include	"son_dsp.i"

DSP_PBASE	equ	$200		; samples resident in the DSP (PBASE of son.a56)
SON_NV		equ	8		; voices of the DSP
SON_PER_MIN	equ	124		; Paula's minimum period (the player does not go lower)
SON_FILE	equ	16		; pending requests (power of 2)
HOTE_ISR	equ	$ffffa202	; DSP host port: bit 0 word received, bit 1 transmitter free
HOTE_DATA	equ	$ffffa204	; (long word: bytes 1-3 = the 24-bit word)
; voices (68030 side)
VX_ACT		equ	0		; DMA of the voice on
VX_DEP		equ	2		; (re)started since the last tick
VX_DEB		equ	4		; start and length (bytes) taken at the start (like Paula)
VX_LONG		equ	8
VX_FLUX		equ	12		; streamed voice (sample outside the DSP's memory)
VX_POS		equ	14		; streamed voice: current byte, bytes before the end of the segment
VX_REM		equ	18
VX_FRAC		equ	22		; fine position (24 bits), like the DSP
VX_TAILLE	equ	26
; banks (son_banques): image of the player, patches, resident samples
BQ_IMAGE	equ	0
BQ_PATCH	equ	4
BQ_NB		equ	8
BQ_RDEB		equ	10
BQ_RFIN		equ	14
BQ_RMOTS	equ	18
BQ_TAILLE	equ	22
SON_B_PLAINE	equ	0
SON_B_FIN	equ	1
SON_B_INTRO	equ	2
SON_B_PUITS	equ	3
SON_B_CHATEAU	equ	4
SON_B_JETPACK	equ	5
SON_NB		equ	6

	section	text

son_init:
	movem.l	d0-d7/a0-a6,-(sp)
	tst.w	machine_tt		; TT: no DSP nor matrix: mixing by the 68030
	beq.s	.falcon			;  (son_tt.i)
	bsr	tt_son_init
	beq	.sans			; (no memory: no sound)
	bra.s	.commun
.falcon:
	bsr	matrice_sauver		; (before the DSP: it locks onto the frames of the serial port)
	move.w	#$0091,$ffff8930.w	; source: DSP transmitter connected, 25 MHz, no handshake
	move.w	#$2000,$ffff8932.w	; destination: converter <- DSP
	move.b	#SON_DIVISEUR,$ffff8935.w ; 25.175 MHz / 256 / 3 = 32780 Hz
	move.b	#2,$ffff8937.w		; converter: the matrix
	clr.w	$ffff8920.w		; one stereo track
	clr.b	$ffff8939.w
	clr.w	$ffff893a.w
	clr.w	-(sp)			; Dsp_ExecProg(code, words, capacity)
	move.l	#DSP_SON_WORDS,-(sp)
	pea	son_dsp_code
	move.w	#109,-(sp)
	trap	#14
	lea	12(sp),sp
.commun:
	moveq	#SON_NB-1,d0		; patch the players of the banks already read (the others:
.b:	bsr	son_corriger		;  at their first use, son_charger)
	dbra	d0,.b
	moveq	#SON_B_PLAINE,d0
	bsr	son_charger
	move.w	sr,-(sp)		; sound tick at each VBL
	or.w	#$0700,sr
	move.l	$70.w,son_vbl_ancien
	move.l	#son_vbl,$70.w
	move.w	(sp)+,sr
	move.w	#1,son_actif
	movem.l	(sp)+,d0-d7/a0-a6
	rts
.sans:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; d0.w = bank: change the player (outside the interrupt; the sound tick is suspended while
; loading the samples into the DSP, which stays silent).
son_banque:
	tst.w	son_actif		; (TT without memory for the sound)
	beq.s	.f
	movem.l	d0-d7/a0-a6,-(sp)
	move.w	#1,son_pause
	tst.w	machine_tt
	beq.s	.dsp
	bsr	tt_son_silence		; TT: ring at zero, voices stopped
	bra.s	.ch
.dsp:	move.w	d0,d1
	moveq	#3,d0			; DSP: silence
	bsr	dsp_ecrire
	move.w	d1,d0
.ch:	bsr	son_charger
	clr.w	son_pause
	movem.l	(sp)+,d0-d7/a0-a6
	rts
.f:	rts

; d0.w = bank: patch its player (son_patcher), if it is in memory and not yet patched
; (bank in the package of a level, e.g. the intro: son_paquet_lu). Preserves the registers.
son_corriger:
	movem.l	d0-d7/a0-a4,-(sp)
	lea	son_corrige,a0
	tst.b	(a0,d0.w)
	bne.s	.f
	move.w	d0,d1
	mulu	#BQ_TAILLE,d1
	lea	son_banques,a4
	add.l	d1,a4
	move.l	BQ_IMAGE(a4),a1
	move.l	(a1),d1
	beq.s	.f			; (not read yet)
	st	(a0,d0.w)
	move.l	d1,a1
	move.l	BQ_PATCH(a4),a0
	move.w	BQ_NB(a4),d7
	subq.w	#1,d7
	bsr	son_patcher
	bsr	flush_caches		; code modified (falcon.i)
.f:	movem.l	(sp)+,d0-d7/a0-a4
	rts

; A package has just been read from a1 to a2 (paquets.i): the banks in it are to be patched.
; Preserves the registers.
son_paquet_lu:
	movem.l	d0/a0/a3-a4,-(sp)
	lea	son_banques,a4
	lea	son_corrige,a0
	moveq	#SON_NB-1,d0
.b:	move.l	BQ_IMAGE(a4),a3
	move.l	(a3),a3
	cmp.l	a1,a3
	blo.s	.s
	cmp.l	a2,a3
	bhs.s	.s
	sf	(a0)
.s:	addq.l	#1,a0
	lea	BQ_TAILLE(a4),a4
	dbra	d0,.b
	movem.l	(sp)+,d0/a0/a3-a4
	rts

; d0.w = bank: take it (voices and requests reset, player stopped, resident
; samples sent to the DSP).
son_charger:
	bsr	son_corriger
	mulu	#BQ_TAILLE,d0
	lea	son_banques,a4
	add.l	d0,a4
	move.l	BQ_IMAGE(a4),a0
	move.l	(a0),a0
	move.l	a0,son_base
	add.l	BQ_RDEB(a4),a0
	move.l	a0,son_res
	move.l	BQ_RFIN(a4),d0
	sub.l	BQ_RDEB(a4),d0
	move.l	d0,son_res_long
	lea	son_voix,a0
	move.w	#SON_NV*VX_TAILLE/2-1,d0
.v:	clr.w	(a0)+
	dbra	d0,.v
	clr.w	son_q_lec
	clr.w	son_q_ecr
	move.l	son_base,a0
	jsr	$1c(a0)			; player: stop everything ($51c)
	tst.w	machine_tt		; (TT: no DSP, the samples stay where they are)
	bne.s	.rien
	tst.l	BQ_RMOTS(a4)		; (intro: everything streamed, nothing to load)
	beq.s	.rien
	moveq	#2,d0			; resident samples -> DSP
	bsr	dsp_ecrire
	move.l	#DSP_PBASE,d0
	bsr	dsp_ecrire
	move.l	BQ_RMOTS(a4),d0
	bsr	dsp_ecrire
	move.l	son_res,a0
	move.l	BQ_RMOTS(a4),d7
	subq.l	#1,d7
.r:	moveq	#0,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	bsr	dsp_ecrire
	dbra	d7,.r
.rien:	rts

son_fin:
	tst.w	son_actif		; (exit before son_init: nothing to give back)
	beq.s	.f
	clr.w	son_actif
	move.w	sr,-(sp)
	or.w	#$0700,sr
	move.l	son_vbl_ancien,$70.w
	move.w	(sp)+,sr
	tst.w	machine_tt
	bne	tt_son_fin
	bra	matrice_rendre
.f:	rts

; Fade of the music ($554; son_fini goes to 1 at the end)
son_fondu:
	movem.l	d0-d1/a0,-(sp)
	move.w	#$2000,d0
	bra.s	son_demande
; Stop everything (music and sound effects: $51c)
son_arret:
	movem.l	d0-d1/a0,-(sp)
	move.w	#$4000,d0
	bra.s	son_demande
; d0.w = tune / code of the sound effect
son_musique:
	movem.l	d0-d1/a0,-(sp)
	or.w	#$8000,d0
	bra.s	son_demande
son_bruitage:
	movem.l	d0-d1/a0,-(sp)
	and.w	#$1fff,d0
son_demande:
	lea	son_q,a0
	move.w	son_q_ecr,d1
	move.w	d0,(a0,d1.w*2)
	addq.w	#1,d1
	and.w	#SON_FILE-1,d1
	cmp.w	son_q_lec,d1		; queue full: request lost
	beq.s	.f
	move.w	d1,son_q_ecr
.f:	movem.l	(sp)+,d0-d1/a0
	rts

son_vbl:
	movem.l	d0-d7/a0-a6,-(sp)
	tst.w	son_pause
	bne.s	.p
	tst.w	vbl_60			; VGA, TT (60 Hz): one tick per 50 Hz tick elapsed (horloge50;
	beq.s	.t			;  2 at most), so none at one VBL in 6
	bsr	clock50
	move.l	d0,d7
	sub.l	son_horloge,d7
	move.l	d0,son_horloge
	tst.l	d7
	beq.s	.mx
	cmp.l	#2,d7
	bls.s	.n
	moveq	#2,d7
.n:	move.w	d7,-(sp)		; (son_tick modifies d7)
.v:	bsr	son_tick
	subq.w	#1,(sp)
	bne.s	.v
	addq.l	#2,sp
.mx:	tst.w	machine_tt		; TT: mixing at each VBL (son_tt.i)
	beq.s	.p
	ifd	MESURE_SON		; (measure: duration of the mixing, Timer A counts -> prof+4*31)
	moveq	#0,d0
	move.b	$fffffa1f.w,d0
	move.w	d0,-(sp)
	endif
	bsr	tt_son_mixer
	ifd	MESURE_SON
	moveq	#0,d0
	move.b	$fffffa1f.w,d0
	move.w	(sp)+,d1
	sub.w	d0,d1
	and.l	#255,d1
	add.l	d1,prof+4*31
	endif
	bra.s	.p
.t:
	ifd	MESURE_SON		; (measure: duration of the tick, Timer A counts -> prof+4*31)
	moveq	#0,d0
	move.b	$fffffa1f.w,d0
	move.w	d0,-(sp)
	endif
	bsr	son_tick
	ifd	MESURE_SON
	moveq	#0,d0
	move.b	$fffffa1f.w,d0
	move.w	(sp)+,d1
	sub.w	d0,d1
	and.l	#255,d1
	add.l	d1,prof+4*31
	endif
.p:
	movem.l	(sp)+,d0-d7/a0-a6
	move.l	son_vbl_ancien,-(sp)
	rts

; A tick: requests, player ($50e), then the state of the voices to the DSP.
son_tick:
.q:	move.w	son_q_lec,d0
	cmp.w	son_q_ecr,d0
	beq.s	.lecteur
	lea	son_q,a0
	move.w	(a0,d0.w*2),d1
	addq.w	#1,d0
	and.w	#SON_FILE-1,d0
	move.w	d0,son_q_lec
	move.l	son_base,a0
	move.w	d1,d0
	bclr	#15,d0
	beq.s	.b
	clr.w	son_fini
	jsr	(a0)			; tune ($500)
	bra.s	.q
.b:	bclr	#14,d0
	beq.s	.b1
	jsr	$1c(a0)			; stop everything ($51c)
	bra.s	.q
.b1:	bclr	#13,d0
	beq.s	.b2
	clr.w	son_fini
	jsr	$54(a0)			; fade of the music ($554)
	bra.s	.q
.b2:	jsr	$38(a0)			; sound effect ($538)
	bra.s	.q
.lecteur:
	move.l	son_base,a0
	jsr	$e(a0)
	tst.w	machine_tt		; (TT: the voices are mixed by tt_son_mixer)
	bne	.fin_tt
	moveq	#1,d0			; DSP tick: it answers N (frames to produce)
	bsr	dsp_ecrire
	bsr	dsp_lire
	move.l	d0,d6
	lea	son_voix,a2
	lea	son_paula+$a0,a3	; registers of the voice (LC.l, LEN.w, PER.w, VOL.w)
	moveq	#0,d7
.voix:	tst.w	VX_ACT(a2)
	bne.s	.act
	clr.w	VX_DEP(a2)
	moveq	#0,d0
	bsr	dsp_ecrire
	bra	.suiv
.act:	moveq	#2,d5			; ctrl: active
	tst.w	VX_DEP(a2)
	beq.s	.c1
	bset	#0,d5			; start: resident or streamed depending on the sample
	clr.w	VX_FLUX(a2)
	move.l	VX_DEB(a2),d0
	sub.l	son_res,d0
	cmp.l	son_res_long,d0
	blo.s	.c1
	move.w	#1,VX_FLUX(a2)
	move.l	VX_DEB(a2),VX_POS(a2)
	move.l	VX_LONG(a2),VX_REM(a2)
.c1:	tst.w	VX_FLUX(a2)
	beq.s	.c2
	bset	#2,d5
.c2:	move.l	d5,d0
	bsr	dsp_ecrire
	cmp.b	#3,d5			; start of a resident voice: starting position
	bne.s	.pasdep
	move.l	VX_DEB(a2),d0
	bsr	son_motph
	move.l	VX_LONG(a2),d0
	bsr	dsp_ecrire
.pasdep:	clr.w	VX_DEP(a2)
	moveq	#0,d1			; step = SON_K / period
	move.w	6(a3),d1
	cmp.w	#SON_PER_MIN,d1
	bhs.s	.per
	move.w	#SON_PER_MIN,d1
.per:	move.l	#SON_K,d0
	divu.l	d1,d0
	move.l	d0,d4
	bsr	dsp_ecrire
	moveq	#0,d0			; volume (0-64) x 2^16: 1/2 of the scale per voice, like
	move.w	8(a3),d0		;  Paula (2 voices per side)
	cmp.w	#64,d0
	bls.s	.vol
	moveq	#64,d0
.vol:	swap	d0
	bsr	dsp_ecrire
	move.l	VX_FRAC(a2),d0
	bsr	dsp_ecrire
	move.l	d4,d1			; fraction + N x step: C = integer part. d2:d1 = step x N,
	move.l	d4,d2			;  N < 65536 (frames of a tick): two mulu.w (no
	swap	d2			;  64-bit mulu.l, missing from the 68060)
	mulu.w	d6,d1			; (step & $ffff) x N
	mulu.w	d6,d2			; (step >> 16) x N, to shift by 16 bits
	move.l	d2,d0
	swap	d0
	clr.w	d0
	clr.w	d2
	swap	d2
	add.l	d0,d1
	moveq	#0,d3
	addx.l	d3,d2
	add.l	VX_FRAC(a2),d1
	addx.l	d3,d2
	move.l	d1,d0
	and.l	#$ffffff,d0
	move.l	d0,VX_FRAC(a2)
	rol.l	#8,d1
	and.l	#$ff,d1
	lsl.l	#8,d2
	or.l	d2,d1
	move.l	d1,d4			; C
	move.l	d1,d0
	bsr	dsp_ecrire
	tst.w	VX_FLUX(a2)
	bne.s	.flux
	move.l	(a3),d0			; resident: loop = current registers
	bsr	son_motph
	moveq	#0,d0
	move.w	4(a3),d0
	add.l	d0,d0
	bsr	dsp_ecrire
	bra.s	.suiv
.flux:	move.l	VX_POS(a2),a4		; streamed: C + 1 bytes, advancing by C; 3 bytes per
	move.l	VX_REM(a2),d3		;  word (the 1st at the top; 1 host port access for 3)
	moveq	#0,d1			; d1 = current word, d2 = bytes it still waits for
	moveq	#3,d2
.oct:	lsl.l	#8,d1
	move.b	(a4),d1
	subq.w	#1,d2
	bne.s	.ps
.att:	btst	#1,HOTE_ISR.w
	beq.s	.att
	move.l	d1,HOTE_DATA.w
	moveq	#0,d1
	moveq	#3,d2
.ps:	subq.l	#1,d4
	bmi.s	.foct
	addq.l	#1,a4
	subq.l	#1,d3
	bne.s	.oct
	move.l	(a3),a4			; end of the segment: the loop (current registers)
	moveq	#0,d3
	move.w	4(a3),d3
	add.l	d3,d3
	bra.s	.oct
.foct:	cmp.w	#3,d2			; incomplete word: bytes at the top, then sent
	beq.s	.fm
.dec:	lsl.l	#8,d1
	subq.w	#1,d2
	bne.s	.dec
.att2:	btst	#1,HOTE_ISR.w
	beq.s	.att2
	move.l	d1,HOTE_DATA.w
.fm:	move.l	a4,VX_POS(a2)
	move.l	d3,VX_REM(a2)
.suiv:	lea	VX_TAILLE(a2),a2
	lea	16(a3),a3
	addq.w	#1,d7
	cmp.w	#SON_NV,d7
	bne	.voix
.fin_tt:	rts

; d0.l = address of a resident sample -> to the DSP: P word, phase (byte in the word)
son_motph:
	sub.l	son_res,d0
	divu.w	#3,d0
	move.l	d0,d1
	swap	d1
	and.l	#$ffff,d0
	add.l	#DSP_PBASE,d0
	bsr.s	dsp_ecrire
	moveq	#0,d0
	move.w	d1,d0
dsp_ecrire:
	btst	#1,HOTE_ISR.w
	beq.s	dsp_ecrire
	move.l	d0,HOTE_DATA.w
	rts
dsp_lire:
	btst	#0,HOTE_ISR.w
	beq.s	dsp_lire
	move.l	HOTE_DATA.w,d0
	and.l	#$ffffff,d0
	rts

; Patches of the player (son_patch.bin, see make_assets.py son): accesses to Paula -> son_paula,
; writes to DMACON -> son_dma_*, busy wait -> rts; with separate voices, the sound effects
; write into voices 4-7 and no longer take the music's voice.
; a0 = patches, a1 = image, d7.w = count - 1. Destroys d0-d1/a2-a3.
son_patcher:
.p:	move.l	(a0)+,d0
	move.w	(a0)+,d1
	lea	(a1,d0.l),a2
	cmp.w	#SONP_ABS_BR,d1
	bhi.s	.dma
	move.l	(a2),d0			; absolute address
	cmp.l	#$bfe001,d0
	bne.s	.paula
	move.l	#son_cia,(a2)
	bra.s	.s
.paula:	and.l	#$fff,d0
	add.l	#son_paula,d0
	if	SON_SEPARE
	cmp.w	#SONP_ABS_BR,d1		; base of the voices in the code of the sound effects: voices 4-7
	bne.s	.pa
	add.l	#$40,d0
.pa:
	endif
	move.l	d0,(a2)
	bra.s	.s
.dma:	cmp.w	#SONP_RTS,d1
	beq.s	.rts
	bhi.s	.sep
	lea	son_dma_d1,a3
	cmp.w	#SONP_DMA_D1,d1
	beq.s	.jsr
	lea	son_dma_d2,a3
	cmp.w	#SONP_DMA_D2,d1
	beq.s	.jsr
	move.w	#$4e71,6(a2)		; (move.w #$f,abs.l: 8 bytes)
	lea	son_dma_tout,a3
	cmp.w	#SONP_DMA_TOUT,d1
	beq.s	.jsr
	lea	son_dma_fin,a3
.jsr:	move.w	#$4eb9,(a2)
	move.l	a3,2(a2)
	bra.s	.s
.rts:	move.w	#$4e75,(a2)
	if	SON_SEPARE
	bra.s	.s
	endif
.sep:
	if	SON_SEPARE
	cmp.w	#SONP_NOP,d1
	bne.s	.bra
	move.l	#$4e714e71,(a2)
	bra.s	.s
.bra:	move.w	#$6032,(a2)
	endif
.s:	dbra	d7,.p
	rts

; Writes of the player into DMACON: d0.w = value (bit 15: 1 = set, 0 = clear; bits
; 0-7: voices). Like Paula: a voice started starts again from the beginning (address and length of
; its registers at that moment); cleared, it goes silent. Registers preserved.
son_dma_d1:
	move.l	d0,-(sp)
	move.w	d1,d0
	bra.s	son_dma
son_dma_d2:
	move.l	d0,-(sp)
	move.w	d2,d0
	if	SON_SEPARE
	lsl.b	#4,d0			; sound effects: voices 4-7
	endif
	bra.s	son_dma
son_dma_tout:
	move.l	d0,-(sp)
	move.w	#$ff,d0
	bra.s	son_dma
son_dma_fin:
	move.w	#1,son_fini		; end of the tune
	move.l	d0,-(sp)
	moveq	#$f,d0
son_dma:
	movem.l	d1-d2/a0-a1,-(sp)
	lea	son_voix,a0
	lea	son_paula+$a0,a1
	moveq	#0,d1
.v:	btst	d1,d0
	beq.s	.s
	btst	#15,d0
	beq.s	.off
	tst.w	VX_ACT(a0)
	bne.s	.s
	move.w	#1,VX_ACT(a0)
	move.w	#1,VX_DEP(a0)
	move.l	(a1),VX_DEB(a0)
	moveq	#0,d2
	move.w	4(a1),d2
	add.l	d2,d2
	move.l	d2,VX_LONG(a0)
	clr.l	VX_FRAC(a0)
	bra.s	.s
.off:	clr.w	VX_ACT(a0)
.s:	lea	VX_TAILLE(a0),a0
	lea	16(a1),a1
	addq.w	#1,d1
	cmp.w	#SON_NV,d1
	bne.s	.v
	movem.l	(sp)+,d1-d2/a0-a1
	move.l	(sp)+,d0
	rts

; Falcon sound matrix: registers saved at init, given back at the end
matrice_sauver:
	lea	son_matrice,a0
	move.w	$ffff8930.w,(a0)+
	move.w	$ffff8932.w,(a0)+
	move.w	$ffff8934.w,(a0)+
	move.w	$ffff8936.w,(a0)+
	move.w	$ffff8938.w,(a0)+
	move.w	$ffff893a.w,(a0)+
	move.w	$ffff8920.w,(a0)+
	rts
matrice_rendre:
	lea	son_matrice,a0
	move.w	(a0)+,$ffff8930.w
	move.w	(a0)+,$ffff8932.w
	move.w	(a0)+,$ffff8934.w
	move.w	(a0)+,$ffff8936.w
	move.w	(a0)+,$ffff8938.w
	move.w	(a0)+,$ffff893a.w
	move.w	(a0)+,$ffff8920.w
	rts

	section	bss
son_corrige:	ds.b	SON_NB		; player of the bank patched (son_patcher)
	section	data
	even
; (BQ_IMAGE: address of the pointer to the image; beast.s, -DSON_RESIDENT: pointers dat_son_*
; filled by reading RESIDENT.DAT, paquets.i; otherwise images in the program)
son_banques:	dc.l	dat_son_plaine,son_patch_plaine
	dc.w	SON_PLAINE_PATCH_NB
	dc.l	SON_PLAINE_RES_DEBUT,SON_PLAINE_RES_FIN,SON_PLAINE_RES_MOTS
	dc.l	dat_son_fin,son_patch_fin
	dc.w	SON_FIN_PATCH_NB
	dc.l	SON_FIN_RES_DEBUT,SON_FIN_RES_FIN,SON_FIN_RES_MOTS
	dc.l	dat_son_intro,son_patch_intro
	dc.w	SON_INTRO_PATCH_NB
	dc.l	SON_INTRO_RES_DEBUT,SON_INTRO_RES_FIN,SON_INTRO_RES_MOTS
	dc.l	dat_son_puits,son_patch_puits
	dc.w	SON_PUITS_PATCH_NB
	dc.l	SON_PUITS_RES_DEBUT,SON_PUITS_RES_FIN,SON_PUITS_RES_MOTS
	dc.l	dat_son_chateau,son_patch_chateau
	dc.w	SON_CHATEAU_PATCH_NB
	dc.l	SON_CHATEAU_RES_DEBUT,SON_CHATEAU_RES_FIN,SON_CHATEAU_RES_MOTS
	dc.l	dat_son_jetpack,son_patch_jetpack
	dc.w	SON_JETPACK_PATCH_NB
	dc.l	SON_JETPACK_RES_DEBUT,SON_JETPACK_RES_FIN,SON_JETPACK_RES_MOTS
	ifnd	SON_RESIDENT
dat_son_plaine:	dc.l	son_img_plaine
dat_son_fin:	dc.l	son_img_fin
dat_son_intro:	dc.l	son_img_intro
dat_son_puits:	dc.l	son_img_puits
dat_son_chateau: dc.l	son_img_chateau
dat_son_jetpack: dc.l	son_img_jetpack
son_img_plaine:	incbin	"son_plaine.bin"	; player, music and samples of the plain
	even
son_img_fin:	incbin	"son_fin.bin"	; end of game screen ($386b8)
	even
son_img_intro:	incbin	"son_intro.bin"	; intro (loader: $500), without resident samples
	even
son_img_puits:	incbin	"son_puits.bin"	; underground of the well ($38630)
	even
son_img_chateau: incbin	"son_chateau.bin" ; castle ($38698; instruments too large for the DSP:
	even				;  everything streamed, like the intro)
son_img_jetpack: incbin	"son_jetpack.bin" ; jetpack level, zone 8 ($386f8)
	even
	endif
son_patch_plaine: incbin	"son_plaine_patch.bin"
son_patch_puits: incbin	"son_puits_patch.bin"
son_patch_chateau: incbin	"son_chateau_patch.bin"
son_patch_jetpack: incbin	"son_jetpack_patch.bin"
son_patch_fin:	incbin	"son_fin_patch.bin"
son_patch_intro: incbin	"son_intro_patch.bin"
	even
son_dsp_code:	incbin	"son.dsp"
	even

	section	bss
son_actif:	ds.w	1
son_pause:	ds.w	1		; tick suspended (bank change)
son_fini:	ds.w	1		; tune finished
son_res_long:	ds.l	1		; size of the resident samples
son_base:	ds.l	1
son_res:	ds.l	1		; start of the resident samples (in the image)
son_vbl_ancien:	ds.l	1
son_horloge:	ds.l	1		; (VGA) horloge50 at the last tick of the player
son_q_lec:	ds.w	1
son_q_ecr:	ds.w	1
son_q:		ds.w	SON_FILE
son_voix:	ds.b	SON_NV*VX_TAILLE
son_paula:	ds.b	$a0+16*SON_NV	; fake Paula: AUDx registers at +$a0 (8 voices)
son_cia:	ds.w	1		; dummy byte ($bfe001: filter / LED)
son_matrice:	ds.w	7
	section	text

	include	"son_tt.i"		; (TT: mixing by the 68030)
