; Extract of wingcommander-falcon src/pilots.i: the cache of the blocks (not assembled here). Its macro, and the hit path:
IMG_TOUCH	macro
	tst.b	img_on
	beq.s	.t\@
	addq.l	#1,img_clock
	move.l	img_clock,-4(\1)
.t\@:
	endm

	section	text

; --- the cache of the blocks (little memory : IMAGES.DAT does not fit, datafiles.i) ------------------------
; Blocks read when they are needed, where there is room in img_base..img_end ; none : the least recently used
; put out (img_clock, the long before each block ; -1 : never, the file $FFFF). img_list : the blocks there,
; by address : start (that long), end, entry x 4. The pointers into a block stay good until the next miss
; that puts it out : it needs to be the oldest of all (tx_ctx notes its use of the font too).
; -DIMG_STRESS=size : the blocks copied from the whole of images.bin, kept at disp_images (aff68.py), into a
; cache of this size at IMG_STRESS_AT ; a block put out : checked unchanged, then spoilt.
IMG_MAX		equ	640		; (entries of IMAGES.DAT, 626)
IMG_STRESS_AT	equ	$c00000

	ifd	IMG_STRESS
; First use : the cache empty, on. Keeps the registers.
img_start:
	tst.b	img_on
	bne	img_ret
	move.l	#IMG_STRESS_AT,img_base
	move.l	#IMG_STRESS_AT+IMG_STRESS,img_end
	endc
; The cache img_base..img_end, empty, on. Keeps the registers.
img_reset:
	movem.l	d0/a0,-(sp)
	clr.w	img_n
	clr.l	img_clock
	lea	img_ptr,a0
	move.w	#IMG_MAX-1,d0
.p:	clr.l	(a0)+
	dbra	d0,.p
	lea	hdl_table,a0
	move.w	#64*64-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	st	img_on
	movem.l	(sp)+,d0/a0
	rts

; a0 = entry of the header -> a0 = its block, in the cache (read if needed). Keeps the other registers.
img_get:
	movem.l	d0-d7/a1-a6,-(sp)
	move.l	a0,a2
	move.l	a0,d7
	sub.l	disp_images,d7
	subq.l	#2,d7
	lsr.l	#2,d7			; entry x 4
	lea	img_ptr,a1
	move.l	(a1,d7.l),d0
	beq.s	.miss
	move.l	d0,a0
	cmp.w	#$ffff,(a2)
	beq	.r
	IMG_TOUCH	a0
	bra	.r
.miss:	move.l	12(a2),d6		; its room : the long, the block, up to a long
	addq.l	#4+3,d6
	and.w	#$fffc,d6
.find:	lea	img_list,a3		; the first gap big enough
	move.w	img_n,d5
	move.l	img_base,d0
	bra.s	.f2
.f1:	move.l	(a3),d1
	sub.l	d0,d1
	cmp.l	d6,d1
	bhs.s	.place
	move.l	4(a3),d0
	lea	12(a3),a3
.f2:	dbra	d5,.f1
	move.l	img_end,d1
	sub.l	d0,d1
	cmp.l	d6,d1
	bhs.s	.place
	bsr	img_evict
	bra.s	.find
.place:	move.w	d5,d1			; d5 + 1 entries after a3 : moved up
	addq.w	#1,d1
	mulu	#12,d1
	lea	(a3,d1.l),a0
	lea	12(a0),a1
	lsr.w	#2,d1
	bra.s	.s2
.s1:	move.l	-(a0),-(a1)
.s2:	dbra	d1,.s1
	move.l	d0,(a3)
	add.l	d0,d6
	move.l	d6,4(a3)
	move.l	d7,8(a3)
	addq.w	#1,img_n
	move.l	d0,a4			; the long
	lea	4(a4),a0
	bsr	img_fetch
	lea	4(a4),a0
	moveq	#-1,d0			; (file $FFFF : stays)
	cmp.w	#$ffff,(a2)
	beq.s	.st
	addq.l	#1,img_clock
	move.l	img_clock,d0
.st:	move.l	d0,(a4)
	lea	img_ptr,a1
	move.l	a0,(a1,d7.l)
	move.w	(a2),d0
	cmp.w	#64,d0
	bhs.s	.r
	move.w	2(a2),d1
	cmp.w	#64,d1
	bhs.s	.r
	lsl.w	#6,d0
	add.w	d1,d0
	lea	hdl_table,a1
	move.l	a0,(a1,d0.w*4)
.r:	movem.l	(sp)+,d0-d7/a1-a6
	rts

; (handle_l, the cache on : the handle on the stack, taken off) Its block read if it exists. Keeps the registers.
img_load:
	movem.l	d0-d2/a0,-(sp)
	move.l	20(sp),d0
	move.w	d0,d1			; block
	subq.w	#1,d1
	swap	d0
	and.w	#$ff,d0			; file
	move.l	disp_images,a0
	move.w	(a0)+,d2
	subq.w	#1,d2
.e:	cmp.w	(a0),d0
	bne.s	.n
	cmp.w	2(a0),d1
	bne.s	.n
	bsr	img_get
	bra.s	.r
.n:	lea	16(a0),a0
	dbra	d2,.e
.r:	movem.l	(sp)+,d0-d2/a0
	move.l	(sp)+,(sp)		; (the return in the handle's place)
	rts

; The least recently used block put out. Modifies d0-d2/a0-a1.
img_evict:
	lea	img_list,a0
	moveq	#-1,d1
	move.w	img_n,d0
	bra.s	.c2
.c1:	move.l	(a0),a1
	move.l	(a1),d2
	cmp.l	d1,d2
	bhs.s	.c3
	move.l	d2,d1
	move.l	a0,img_old
.c3:	lea	12(a0),a0
.c2:	dbra	d0,.c1
	cmp.l	#-1,d1
	bne.s	.got
	INTERR	62			; (all of it in the file $FFFF : a cache far too small)
.got:	move.l	img_old,a0
	move.l	8(a0),d2		; entry x 4
	lea	img_ptr,a1
	clr.l	(a1,d2.l)
	move.l	d2,d1
	lsl.l	#2,d1
	move.l	disp_images,a1
	lea	2(a1,d1.l),a1		; its entry
	move.w	(a1),d0
	cmp.w	#64,d0
	bhs.s	.nt
	move.w	2(a1),d1
	cmp.w	#64,d1
	bhs.s	.nt
	lsl.w	#6,d0
	add.w	d1,d0
	move.l	a0,-(sp)
	lea	hdl_table,a0
	clr.l	(a0,d0.w*4)
	move.l	(sp)+,a0
.nt:	clr.l	disp_derp		; (the addresses kept)
	clr.l	tx_pol_key
	ifd	IMG_STRESS
	movem.l	a0-a2,-(sp)		; the block unchanged ? Then spoilt : a pointer kept shows
	move.l	(a0),a2
	addq.l	#4,a2
	move.l	12(a1),d0
	move.l	8(a1),a1
	add.l	disp_images,a1
	bra.s	.v2
.v1:	move.b	(a1)+,d1
	cmp.b	(a2),d1
	beq.s	.v3
	INTERR	64			; (a block changed by the game : read again, the change would be lost)
.v3:	move.b	#$a5,(a2)+
.v2:	subq.l	#1,d0
	bpl.s	.v1
	movem.l	(sp)+,a0-a2
	endc
	lea	12(a0),a1		; out of the list
	move.w	img_n,d0
	subq.w	#1,img_n
	move.l	a0,d1
	sub.l	#img_list,d1
	divu	#12,d1
	sub.w	d1,d0
	subq.w	#1,d0
	mulu	#3,d0
	bra.s	.m2
.m1:	move.l	(a1)+,(a0)+
.m2:	dbra	d0,.m1
	rts

; a0 = place, a2 = entry : the block read. Modifies d0-d2/a0-a1.
img_fetch:
	ifd	IMG_STRESS
	move.l	8(a2),a1
	add.l	disp_images,a1
	move.l	12(a2),d0
	bra.s	.c2
.c1:	move.b	(a1)+,(a0)+
.c2:	subq.l	#1,d0
	bpl.s	.c1
	else
	move.l	a0,-(sp)
	clr.w	-(sp)			; Fseek(offset, handle, from the start)
	move.w	img_fh,-(sp)
	move.l	8(a2),-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	(sp)+,a0
	tst.l	d0
	bmi.s	.e
	move.l	a0,-(sp)		; Fread(handle, size, place)
	move.l	12(a2),-(sp)
	move.w	img_fh,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	12(a2),d0
	beq.s	.f
.e:	INTERR	63			; (WCDATA\IMAGES.DAT unreadable : a disk error)
.f:
	endc
	rts

