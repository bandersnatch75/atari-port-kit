; Extract of wingcommander-falcon src/datafiles.i: whole file or cache, the buffers given back, the output written as it goes.
; The converter's buffers given back to the system (they are the end of the BSS) ; the memory checked for the
; cache -> d0 = 0, or the address of the message.
data_free:
	move.l	basepage,a0
	move.l	#cv_tail,d0
	sub.l	a0,d0
	move.l	d0,-(sp)		; Mshrink(0, basepage, size)
	move.l	a0,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp
	moveq	#0,d0
	ifd	DISPLAY
	tst.b	img_low
	beq.s	.f
	bsr	images_free
	cmp.l	#IMG_MIN+2*(SCR_SIZE+$1000),d0	; (the second screen and its margins are yet to come)
	bhs.s	.ok
	lea	df_t_mem(pc),a0
	move.l	a0,d0
	rts
.ok:	moveq	#0,d0
.f:
	endc
	rts

	ifd	DISPLAY
IMG_SPARE	equ	$80000		; (free beyond IMAGES.DAT to read it whole : the screens, the system)
IMG_KEEP	equ	$10000		; (left to the system by the cache)
IMG_MIN		equ	$c0000		; (the least for the cache : 2 x the biggest block, the screens of a flight)

; -> d0.l = the largest free block, any memory. Keeps the others.
images_free:
	movem.l	d1-d2/a0-a2,-(sp)
	move.w	#3,-(sp)		; Mxalloc(-1, any)
	move.l	#-1,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	movem.l	(sp)+,d1-d2/a0-a2
	rts

; d0.l = size -> d0.l = a block, any memory.
images_alloc:
	movem.l	d1-d2/a0-a2,-(sp)
	move.w	#3,-(sp)
	move.l	d0,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	movem.l	(sp)+,d1-d2/a0-a2
	rts

; IMAGES.DAT whole in memory if it can be ; else img_low.
images_mem:
	tst.l	images_ptr
	bne.s	.f
	tst.b	img_low
	bne.s	.f
	bsr	images_free
	cmp.l	#DF_IMAGES+IMG_SPARE,d0
	blo.s	.low
	move.l	#DF_IMAGES,d0
	bsr	images_alloc
	move.l	d0,images_ptr
	rts
.low:	st	img_low
.f:	rts

; WCDATA\IMAGES.DAT : read whole, or (img_low) its header, the file left open -> Z = 0 if it is missing
; or not of the expected size. Modifies d0-d2/d6/a0-a2.
images_load:
	clr.w	-(sp)			; Fopen(name, read)
	pea	df_n_images(pc)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi	.bad
	move.w	d0,d6
	move.w	#2,-(sp)		; Fseek(0, handle, from the end) : its size
	move.w	d6,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	cmp.l	#DF_IMAGES,d0
	bne	.close
	clr.w	-(sp)			; Fseek(0, handle, from the start)
	move.w	d6,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	tst.b	img_low
	bne.s	.hdr
	move.l	images_ptr,-(sp)	; Fread(handle, size, place)
	move.l	#DF_IMAGES,-(sp)
	move.w	d6,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	#DF_IMAGES,d0
	bne.s	.close
	bsr.s	.cl
	moveq	#0,d0
	rts
.hdr:	pea	img_hdr			; Fread(handle, room, header)
	move.l	#2+16*IMG_MAX,-(sp)
	move.w	d6,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	#2+16*IMG_MAX,d0
	bne.s	.close
	cmp.w	#IMG_MAX,img_hdr
	bhi.s	.close
	move.w	d6,img_fh
	moveq	#0,d0
	rts
.close:	bsr.s	.cl
.bad:	moveq	#1,d0
	rts
.cl:	move.w	d6,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	rts

; After the screens' allocations : disp_images ready (the cache : all the free memory but a little).
images_ready:
	tst.b	img_low
	bne.s	.c
	move.l	images_ptr,disp_images
	rts
.c:	bsr	images_free
	sub.l	#IMG_KEEP,d0
	and.w	#$fffc,d0
	move.l	d0,d1
	bsr	images_alloc
	move.l	d0,img_base
	add.l	d1,d0
	move.l	d0,img_end
	move.l	#img_hdr,disp_images
	bra	img_reset
	endc

; The place of IMAGES.DAT's conversion -> a5, Z = 1 ; little memory : the file open (cv_out), the room for the
; header and a block (309 KB at most) in the buffers of the game, not used yet, just before cv_tail : state_mem,
; screen_idx, view_idx, heap_far, map_pc (384 KB). Z = 0 : no file.
images_out:
	move.l	images_ptr,a5
	tst.b	img_low
	beq.s	.ok
	lea	state_mem,a5
	clr.w	-(sp)			; Fcreate
	pea	df_n_images(pc)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.no
	move.w	d0,cv_out
.ok:	moveq	#0,d0
	rts
.no:	moveq	#1,d0
	rts
; The file closed, the buffers clean again. Keeps d0.
images_out_end:
	tst.w	cv_out
	beq.s	.f
	move.l	d0,-(sp)
	move.w	cv_out,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	clr.w	cv_out
	lea	state_mem,a0
.c:	clr.l	(a0)+
	cmp.l	#cv_tail,a0
	blo.s	.c
	move.l	(sp)+,d0
.f:	rts
	endc
