; convio.i - what the test of the converter (convt.s) and the installation program (install.s) share: the player's
; files, the memory, the hooks of convert.i. The program defines: ct_t_missing, ct_t_nomem, ct_t_write (texts);
; ct_n_tmp ("<folder>\C000.BIN", digits at CT_NUM_OFF), ct_n_img1, ct_n_img2, ct_tdir ("<folder>\\"); ct_on_chunk (a part of
; an output: a3 = data, d3.l = length, d5.w = output; preserves all), ct_on_out (d5.w = output done), ct_on_dat
; (a0 = name of the packet, written), ct_mem (d0.b = letter, d1.w = number: memory measured, for the tests).
; After a trap, d0-d2/a0-a2 are lost (TOS 4.04).

; The player's files (IPF images, or a WHDLoad install), the release, the memory at the start of the game
; -> d0.l = 0, or the address of a message. cv_mem_game
ct_sources:
	move.l	sp,ct_sp
	lea	ct_n_ipf1,a0	; the player's files: IPF images (DISK1.IPF, DISK2.IPF), decoded into
	bsr	ct_load			;  the layout of the WHDLoad images (written as CONV\IPF1.IMG,
	beq	.whd			;  IPF2.IMG, BOOT.BIN), or a WHDLoad install
	move.l	a0,a3
	move.l	d0,d3
	move.l	#160*CV_TRACK,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,a4
	move.l	#1024,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,cv_init
	move.l	a3,a0
	move.l	d3,d0
	move.l	a4,a1
	move.l	cv_init,a2
	bsr	cv_ipf
	move.l	d0,cv_disk1_len
	beq	.missing
	move.l	d1,d7			; bytes per track: the release
	lea	ct_n_img1,a0
	move.l	a4,a1
	move.l	cv_disk1_len,d0
	bsr	ct_write
	move.l	a3,a0
	bsr	ct_free
	move.l	a4,cv_disk1		; (in memory if there is room, ct_disks)
	lea	ct_n_ipf2,a0
	bsr	ct_load
	beq	.missing
	move.l	a0,a3
	move.l	d0,d3
	bsr	ct_room
	bne.s	.i2
	move.l	cv_disk1,a0
	bsr	ct_free
	clr.l	cv_disk1
.i2:	move.l	#160*CV_TRACK,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,a4
	move.l	a3,a0
	move.l	d3,d0
	move.l	a4,a1
	sub.l	a2,a2
	bsr	cv_ipf
	move.l	d0,cv_disk2_len
	beq	.missing
	lea	ct_n_img2,a0
	move.l	a4,a1
	move.l	cv_disk2_len,d0
	bsr	ct_write
	move.l	a3,a0
	bsr	ct_free
	move.l	a4,cv_disk2
	tst.l	cv_disk1
	bne.s	.i3
	move.l	a4,a0
	bsr	ct_free
	clr.l	cv_disk2
.i3:
	ifd	CT_TEST
	lea	ct_n_boot,a0
	move.l	cv_init,a1
	move.l	#1024,d0
	bsr	ct_write
	endif
	lea	ct_n_img1,a0
	move.l	a0,ct_name1
	lea	ct_n_img2,a0
	move.l	a0,ct_name2
	move.l	d7,d0
	bra.s	.loaded
.whd:	lea	ct_n_init,a0
	bsr	ct_load
	beq	.missing
	move.l	a0,cv_init
	lea	ct_n_disk1,a0	; (their lengths; in memory if there is room, otherwise read on demand)
	move.l	a0,ct_name1
	bsr	ct_length
	beq	.missing
	move.l	d0,cv_disk1_len
	lea	ct_n_disk2,a0
	move.l	a0,ct_name2
	bsr	ct_length
	beq	.missing
	move.l	d0,cv_disk2_len
	bsr	ct_room
	beq.s	.whn
	lea	ct_n_disk1,a0
	bsr	ct_load
	beq	.missing
	move.l	a0,cv_disk1
	lea	ct_n_disk2,a0
	bsr	ct_load
	beq	.missing
	move.l	a0,cv_disk2
.whn:	moveq	#0,d0			; (the release from the length of Disk.2)
.loaded:
	move.l	#ct_disk,cv_disk_hook
	move.l	d0,-(sp)
	move.l	#CT_RAW,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,ct_raw
	move.l	(sp)+,d0
	bsr	cv_edition
	tst.l	d0
	bne	.err
	move.l	#CV_TMP_SIZE,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,cv_tmp
	move.l	#$80000,d0		; MEMJEU: memory of the game at its start
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,a4
	move.l	#$80000/4-1,d0
.clr:	clr.l	(a0)+
	subq.l	#1,d0			; (more than 65536: not dbra)
	bpl.s	.clr
	move.l	a4,a0
	bsr	cv_mem
	tst.l	d0
	bne	.err
	move.l	a4,cv_mem_game
	moveq	#0,d0
	rts
.missing:
	lea	ct_t_missing,a0
	move.l	a0,d0
	bra.s	.err
.nomem:	lea	ct_t_nomem,a0
	move.l	a0,d0
.err:	move.l	ct_sp,sp
	rts

; The recipes, then the packets -> d0.l = 0, or the address of a message
ct_convert:
	move.l	sp,ct_sp
	lea	ct_list1,a2		; the recipes: memory that the end of the recipe (painting) gives back
	move.l	cv_mem_game,(a2)+	; (the memory of the game, the buffers of the unpackings and of the disks)
	move.l	cv_tmp,(a2)+
	move.l	ct_raw,(a2)+
	move.l	#CT_RAW,d0		; (the largest piece of the loader, unpacked)
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,cv_slot
	move.l	a0,(a2)+
	move.l	#$80000,d0		; the first place of the states; the others below
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,cv_st_addr
	move.l	a0,(a2)+
	move.l	a2,ct_list1p
	move.l	#CV_IMG_SIZE,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,cv_img
	lea	ct_list2,a2		; (what cv_packs gives back)
	move.l	#CV_RC_SIZE,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,cv_rc_buf
	move.l	a0,(a2)+
	move.l	#CV_OUT_SIZE,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,(a2)+
	move.l	a2,ct_list2p
	move.l	a0,a3			; (the output buffer, for cv_recipe)
	clr.l	cv_player		; the painting brought by the player (optional: read at the end)
	tst.w	ct_no_paint
	bne.s	.pnt
	lea	ct_n_paint,a0
	bsr	ct_length
	beq.s	.pnt
	move.l	d0,cv_player_len
	move.l	#1,cv_player
.pnt:	move.l	#ct_tmp,cv_out_hook
	move.l	#ct_rd,cv_rd_hook
	move.l	#ct_dat,cv_dat_hook
	move.l	#ct_pl,cv_pl_hook
	ifd	CT_POOL
	moveq	#-1,d0			; the outputs in memory, memory allowing (the rest: files)
	bsr	ct_alloc
	cmp.l	#CT_POOL_KEEP+CT_POOL_MIN,d0
	blo.s	.npool
	sub.l	#CT_POOL_KEEP,d0
	cmp.l	#CT_POOL_MAX,d0
	bls.s	.pz
	move.l	#CT_POOL_MAX,d0
.pz:	move.l	d0,d6
	bsr	ct_alloc
	beq.s	.npool
	move.l	a0,ct_pp
	add.l	d6,a0
	move.l	a0,ct_pe
.npool:
	endif
	move.l	#ct_st,cv_st_hook
	move.w	#1,cv_st_nb		; more places for the states, memory allowing: the recipes
	lea	cv_st_addr+4,a4		;  alternate between them, each one takes seconds to rebuild
.sl:	cmp.w	#CT_SLOTS,cv_st_nb
	bhs.s	.sld
	moveq	#-1,d0			; (the largest free block: 512 KB + a margin for the system)
	bsr	ct_alloc
	cmp.l	#$80000+CT_MARGIN,d0
	blo.s	.sld
	move.l	#$80000,d0
	bsr	ct_alloc
	beq.s	.sld
	move.l	a0,(a4)+
	move.l	ct_list1p,a1
	move.l	a0,(a1)+
	move.l	a1,ct_list1p
	addq.w	#1,cv_st_nb
	bra.s	.sl
.sld:	moveq	#'M',d0			; free memory at the tightest
	moveq	#1,d1
	bsr	ct_mem
	ifd	CT_TEST
	bsr	ct_clock
	move.l	d0,ct_t0
	endif
	move.l	a3,a0
	bsr	cv_recipe
	tst.l	d0
	bne	.err
	bsr	ct_free1		; the .DAT files: CONV\<name>.DAT
	lea	ct_list2,a2
	move.l	ct_list2p,a3
.f2:	cmp.l	a3,a2
	bhs.s	.f3
	move.l	(a2)+,a0
	bsr	ct_free
	bra.s	.f2
.f3:	move.l	#CV_PK_BUF,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,a3
	moveq	#'M',d0
	moveq	#2,d1
	bsr	ct_mem
	ifd	CT_TEST
	bsr	ct_clock
	move.l	d0,ct_t0
	endif
	move.l	a3,a0
	bsr	cv_packs
	tst.l	d0
	bne	.err
	moveq	#0,d0
	rts
.nomem:	lea	ct_t_nomem,a0
	move.l	a0,d0
.err:	move.l	ct_sp,sp
	rts

; (a hook) d0.l = message: everything abandoned, back to the caller of ct_sources or ct_convert
ct_fail:
	move.l	ct_sp,sp
	rts

; cv_recipe: a0 = data (compact format), d0.l = length, d1.w = output, d2.w = 1 at its end -> <folder>\Cnnn.BIN
ct_tmp:
	movem.l	d0-d2/a0,-(sp)
	move.l	a0,a3
	move.l	d0,d3
	move.w	d2,d4
	move.w	d1,d5
	ifd	CT_POOL
	tst.w	ct_tmp_f		; (already in a file)
	bne.s	.file
	move.l	ct_pp,a1
	add.l	d3,a1
	cmp.l	ct_pe,a1
	bhi.s	.file
	bsr	ct_on_chunk
	lea	ct_pa,a0
	moveq	#0,d0
	move.w	d5,d0
	tst.l	(a0,d0.l*4)
	bne.s	.p1
	move.l	ct_pp,(a0,d0.l*4)
.p1:	lea	ct_pn,a0
	add.l	d3,(a0,d0.l*4)
	move.l	a3,a1
	move.l	ct_pp,a0
	move.l	d3,d0
	bsr	ct_copy
	move.l	a0,ct_pp
	tst.w	d4
	beq	.e
	bsr	ct_on_out
	bra	.e
.file:
	endif
	move.w	d5,d1
	lea	ct_n_tmp,a0
	bsr	ct_num
	move.w	ct_tmp_f,d6		; the first part: Fcreate
	bne.s	.w
	clr.w	-(sp)
	move.l	a0,-(sp)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.no
	move.w	d0,d6
	move.w	d0,ct_tmp_f
	ifd	CT_POOL
	lea	ct_pa,a0		; (the start of this output, in memory until now)
	moveq	#0,d0
	move.w	d5,d0
	move.l	(a0,d0.l*4),d2
	beq.s	.w
	clr.l	(a0,d0.l*4)
	move.l	d2,ct_pp		; (its place given back)
	lea	ct_pn,a0
	move.l	(a0,d0.l*4),d1
	clr.l	(a0,d0.l*4)
	move.l	d1,d7
	move.l	d2,-(sp)
	move.l	d1,-(sp)
	move.w	d6,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	d7,d0
	bne	.no
	endif
.w:	bsr	ct_on_chunk
	move.l	a3,-(sp)
	move.l	d3,-(sp)
	move.w	d6,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	d3,d0
	bne.s	.no
	tst.w	d4
	beq.s	.e
	move.w	d6,-(sp)		; the end: Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	clr.w	ct_tmp_f
	bsr	ct_on_out
.e:	movem.l	(sp)+,d0-d2/a0
	rts
.no:	lea	ct_t_write,a0
	move.l	a0,d0
	bra	ct_fail

; a1 -> a0, d0.l bytes -> a0, a1 advanced (long words: the bytes of an output add up)
ct_copy:
	move.l	d1,-(sp)
	move.l	d0,d1
	lsr.l	#2,d1
	beq.s	.b
.l:	move.l	(a1)+,(a0)+
	subq.l	#1,d1
	bne.s	.l
.b:	and.w	#3,d0
	beq.s	.f
	subq.w	#1,d0
.c:	move.b	(a1)+,(a0)+
	dbra	d0,.c
.f:	move.l	(sp)+,d1
	rts

; cv_st_get: d0.w = state, a0 = its place, d1.w = 1: written to <folder>\C9nn.BIN, 0: read from it -> d0.l = 0 if
; done (a file that could not be written whole is removed); preserves the rest
ct_st:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a3
	move.w	d1,d4
	move.w	d0,d1
	add.w	#900,d1
	lea	ct_n_tmp,a0
	bsr	ct_num
	tst.w	d4
	bne.s	.w
	clr.w	-(sp)			; Fopen, Fread, Fclose
	pea	ct_n_tmp
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.no
	move.w	d0,d3
	move.l	a3,-(sp)
	move.l	#$80000,-(sp)
	move.w	d3,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	bra.s	.cl
.w:	clr.w	-(sp)			; Fcreate, Fwrite, Fclose
	pea	ct_n_tmp
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.no
	move.w	d0,d3
	move.l	a3,-(sp)
	move.l	#$80000,-(sp)
	move.w	d3,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
.cl:	move.l	d0,d5
	move.w	d3,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	cmp.l	#$80000,d5
	beq.s	.ok
	tst.w	d4
	beq.s	.no
	pea	ct_n_tmp		; (a part only: not to be read later)
	move.w	#$41,-(sp)
	trap	#1
	addq.l	#6,sp
.no:	moveq	#-1,d0
	bra.s	.f
.ok:	moveq	#0,d0
.f:	movem.l	(sp)+,d1-d7/a0-a6
	rts

; cv_recipe, the painting of the player -> a0 = it (0: failed): the memory that the end of the recipe does
; not need given back, the file read, scratch of cv_paint
ct_pl:
	move.l	a3,-(sp)
	bsr	ct_free1
	moveq	#'M',d0
	moveq	#3,d1
	bsr	ct_mem
	lea	ct_n_paint,a0
	bsr	ct_load
	beq.s	.no
	move.l	a0,a3
	move.l	a0,cv_player
	move.l	#CV_PS_SIZE,d0
	bsr	ct_alloc
	beq.s	.no
	move.l	a0,cv_ps_mem
	move.l	ct_list2p,a1
	move.l	a0,(a1)+
	move.l	a3,(a1)+
	move.l	a1,ct_list2p
	move.l	a3,a0
	move.l	(sp)+,a3
	rts
.no:	sub.l	a0,a0
	move.l	(sp)+,a3
	rts

; d0.l = offset, d1.l = size, d2.w = disk -> a0 = these bytes (0: failed): in memory, or read (ct_raw)
ct_disk:
	movem.l	d3-d4/a3,-(sp)
	move.l	d0,d3
	move.l	d1,d4
	move.l	cv_disk1,a0
	move.l	ct_name1,a3
	cmp.w	#2,d2
	bne.s	.d
	move.l	cv_disk2,a0
	move.l	ct_name2,a3
.d:	move.l	a0,d1
	beq.s	.rd
	add.l	d3,a0			; in memory
	bra.s	.f
.rd:	cmp.l	#CT_RAW,d4
	bhi.s	.no
	clr.w	-(sp)			; Fopen, Fseek, Fread, Fclose (names: not kept open, few at once)
	move.l	a3,-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.no
	move.w	d0,a3
	clr.w	-(sp)
	move.w	a3,-(sp)
	move.l	d3,-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	ct_raw,-(sp)
	move.l	d4,-(sp)
	move.w	a3,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	d0,d3
	move.w	a3,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	cmp.l	d3,d4
	bne.s	.no
	move.l	ct_raw,a0
	bra.s	.f
.no:	sub.l	a0,a0
.f:	movem.l	(sp)+,d3-d4/a3
	rts

; Z clear if the disks can stay in memory (the conversion is faster)
ct_room:
	moveq	#-1,d0
	bsr	ct_alloc
	cmp.l	#CT_DISKS_MEM,d0
	blo.s	.no
	moveq	#1,d0
	rts
.no:	moveq	#0,d0
	rts

; a0 = name -> d0.l = its length; Z set if missing
ct_length:
	movem.l	d1-d2/a0-a2,-(sp)
	clr.w	-(sp)
	move.l	a0,-(sp)
	move.w	#$4e,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bne.s	.no
	move.w	#$2f,-(sp)
	trap	#1
	addq.l	#2,sp
	move.l	d0,a0
	move.l	26(a0),d0
	bra.s	.f
.no:	moveq	#0,d0
.f:	movem.l	(sp)+,d1-d2/a0-a2
	tst.l	d0
	rts

; a0 = block -> Mfree (it may be 0)
ct_free:
	move.l	a0,d0
	beq.s	.f
	movem.l	d1-d2/a0-a2,-(sp)
	move.l	a0,-(sp)
	move.w	#$49,-(sp)
	trap	#1
	addq.l	#6,sp
	movem.l	(sp)+,d1-d2/a0-a2
.f:	rts

; ct_list1 given back (once)
ct_free1:
	movem.l	a2-a3,-(sp)
	lea	ct_list1,a2
	move.l	ct_list1p,a3
	move.l	a2,ct_list1p
.l:	cmp.l	a3,a2
	bhs.s	.e
	move.l	(a2)+,a0
	bsr	ct_free
	bra.s	.l
.e:	movem.l	(sp)+,a2-a3
	rts

; cv_packs: a0 = destination, d1.w = output -> its file, d0.l = length
ct_rd:
	ifd	CT_POOL
	lea	ct_pa,a1		; (in memory)
	moveq	#0,d0
	move.w	d1,d0
	move.l	(a1,d0.l*4),d2
	beq.s	.nm
	lea	ct_pn,a1
	move.l	(a1,d0.l*4),d3
	move.l	d3,d0
	move.l	d2,a1
	bsr	ct_copy
	move.l	d3,d0
	rts
.nm:
	endif
	move.l	a0,a5
	lea	ct_n_tmp,a0
	bsr	ct_num
	clr.w	-(sp)			; Fopen, Fread (all), Fclose
	move.l	a0,-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.e
	move.w	d0,d3
	move.l	a5,-(sp)
	move.l	#$200000,-(sp)
	move.w	d3,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	d0,d4
	move.w	d3,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	move.l	d4,d0
	ble.s	.e			; (an output is never empty: a failed read must not make a wrong file)
	rts
.e:	lea	ct_t_reread,a0
	move.l	a0,d0
	bra	ct_fail
; cv_packs: a0 = name, a1 = data, d0.l = length -> <folder>\<name>
ct_dat:
	move.l	a0,a3
	lea	ct_path,a2
	lea	ct_tdir,a0
.d:	move.b	(a0)+,(a2)+
	bne.s	.d
	subq.l	#1,a2
	move.l	a3,a0
.n:	move.b	(a0)+,(a2)+
	bne.s	.n
	lea	ct_path,a0
	clr.w	ct_wr_err
	bsr	ct_write
	tst.w	ct_wr_err
	bne.s	.no
	move.l	a3,a0
	bra	ct_on_dat
.no:	lea	ct_t_write,a0
	move.l	a0,d0
	bra	ct_fail

; a0 = "CONV\Xnnn.BIN", d1.w = n -> the digits (d2 destroyed)
ct_num:
	moveq	#0,d2
	move.w	d1,d2
	divu.w	#100,d2
	add.b	#'0',d2
	move.b	d2,CT_NUM_OFF(a0)
	clr.w	d2
	swap	d2
	divu.w	#10,d2
	add.b	#'0',d2
	move.b	d2,CT_NUM_OFF+1(a0)
	swap	d2
	add.b	#'0',d2
	move.b	d2,CT_NUM_OFF+2(a0)
	rts

; (sp) = text: Cconws
ct_print:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	28(sp),-(sp)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	movem.l	(sp)+,d0-d2/a0-a2
	move.l	(sp)+,(sp)
	rts

; d0.l = size -> a0 = block (Malloc, any memory), Z set if none
ct_alloc:
	movem.l	d1-d2/a1-a2,-(sp)
	move.l	d0,-(sp)
	move.w	#$48,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	d0,a0
	movem.l	(sp)+,d1-d2/a1-a2
	tst.l	d0
	rts

; a0 = name -> a0 = the file in memory, d0.l = its length; Z set if missing
ct_load:
	movem.l	d1-d7/a1-a6,-(sp)
	move.l	a0,a5
	clr.w	-(sp)			; Fsfirst(name): length
	move.l	a5,-(sp)
	move.w	#$4e,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bne.s	.no
	move.w	#$2f,-(sp)		; Fgetdta
	trap	#1
	addq.l	#2,sp
	move.l	d0,a0
	move.l	26(a0),d6		; length
	move.l	d6,d0
	bsr	ct_alloc
	beq.s	.no
	move.l	a0,a4
	clr.w	-(sp)			; Fopen, Fread, Fclose
	move.l	a5,-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.no
	move.w	d0,d7
	move.l	a4,-(sp)
	move.l	d6,-(sp)
	move.w	d7,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	move.l	a4,a0
	move.l	d6,d0
	moveq	#1,d1			; (Z clear)
	bra.s	.f
.no:	moveq	#0,d1
.f:	movem.l	(sp)+,d1-d7/a1-a6
	rts

; a0 = name, a1 = data, d0.l = length: Fcreate, Fwrite, Fclose
ct_write:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	d0,d6
	move.l	a1,a4
	clr.w	-(sp)
	move.l	a0,-(sp)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.f
	move.w	d0,d7
	move.l	a4,-(sp)
	move.l	d6,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	d6,d0
	beq.s	.c
	st	ct_wr_err
.c:	move.w	d7,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	movem.l	(sp)+,d0-d7/a0-a6
	rts
.f:	st	ct_wr_err
	movem.l	(sp)+,d0-d7/a0-a6
	rts


	section	bss
CT_RAW		equ	$32000		; (what is read of a disk at once, a piece of the loader unpacked)
CT_MARGIN	equ	$40000
CT_POOL_KEEP	equ	3*$80000+CT_MARGIN	; (left for the places of the states: the others in files)
CT_POOL_MIN	equ	$100000
CT_POOL_MAX	equ	$800000
CT_DISKS_MEM	equ	$800000		; (free memory to keep the disks in memory)
ct_sp:		ds.l	1		; stack on entry of ct_sources, ct_convert
ct_tmp_f:	ds.w	1		; the temporary file being written
	ifd	CT_POOL
ct_pa:		ds.l	CV_RECIPE_OUTS	; an output in memory: its address (0: a file), its length
ct_pn:		ds.l	CV_RECIPE_OUTS
ct_pp:		ds.l	1		; the free part of that memory
ct_pe:		ds.l	1
	endif
ct_no_paint:	ds.w	1		; 1: PAINTING.BMP not used
ct_wr_err:	ds.w	1		; ct_write failed
	even
ct_name1:	ds.l	1		; the disks, as files
ct_name2:	ds.l	1
ct_raw:		ds.l	1		; what is read of them (CT_RAW)
ct_list1:	ds.l	24		; memory to give back
ct_list1p:	ds.l	1
ct_list2:	ds.l	8
ct_list2p:	ds.l	1
ct_path:	ds.b	64
	even
	ifnd	CT_SLOTS
CT_SLOTS	equ	CV_ST_SLOTS	; (-DCT_SLOTS=n: at most n places, to test with little memory)
	endif
	section	text
ct_n_init:	dc.b	"INIT",0
ct_n_ipf1:	dc.b	"DISK1.IPF",0
ct_n_ipf2:	dc.b	"DISK2.IPF",0
ct_n_disk1:	dc.b	"DISK.1",0
ct_n_disk2:	dc.b	"DISK.2",0
ct_n_paint:	dc.b	"PAINTING.BMP",0
	even

	include	"convert.i"

	section	text
