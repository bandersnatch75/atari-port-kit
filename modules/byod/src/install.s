; install.s - INSTALL.PRG: the player's disks -> the .DAT files of the game, on the Falcon ("bring your own disks",
; docs/sources-inventory.md, src/convert.i). Next to it: the 2 IPF images DISK1.IPF, DISK2.IPF, or the files of
; a WHDLoad install INIT, DISK.1, DISK.2; optional: PAINTING.BMP (640x400, 24 bits). Writes the .DAT files next to the
; game; working folder BEASTTMP (removed at the end). TOS text, any resolution (38 columns at most).
; -DINSTALL_AUTO: no key is waited for (tests).

CT_POOL		equ	1		; (convio.i: the outputs in memory, memory allowing)
CI_NEED_MEM	equ	2950*1024	; (free memory: the peak of the conversion, TIMES.TXT of conv_test.sh)
CI_NEED_DISK	equ	24*1024*1024	; (working files, states kept in files, .DAT, IPF images)

	section	text
start:
	move.l	4(sp),a5		; basepage: Mshrink
	move.b	$80(a5),ci_chained	; (length of the arguments: run by the game, which follows)
	lea	stack_top,sp
	move.l	$0c(a5),d0
	add.l	$14(a5),d0
	add.l	$1c(a5),d0
	add.l	#$100,d0
	move.l	d0,-(sp)
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp
	pea	ci_t_title
	bsr	ct_print
	moveq	#-1,d0			; memory
	bsr	ct_alloc
	cmp.l	#CI_NEED_MEM,d0
	bhs.s	.m
	pea	ci_t_mem
	bsr	ct_print
	bra	.key
.m:	lea	ct_n_ipf1,a0		; sources
	bsr	ct_length
	beq.s	.w
	lea	ct_n_ipf2,a0
	bsr	ct_length
	beq	.nosrc
	pea	ci_t_ipf
	bsr	ct_print
	bra.s	.pa
.w:	lea	ct_n_init,a0
	bsr	ct_length
	beq	.nosrc
	lea	ct_n_disk1,a0
	bsr	ct_length
	beq	.nosrc
	lea	ct_n_disk2,a0
	bsr	ct_length
	beq	.nosrc
	pea	ci_t_whd
	bsr	ct_print
.pa:	bsr	ci_painting		; the painting: from the player, or from the disks
	bsr	ci_disk_free		; room on the drive
	bhs.s	.dk
	pea	ci_t_disk
	bsr	ct_print
	bra	.key
.dk:	lea	ci_n_res,a0		; already installed?
	bsr	ct_length
	beq.s	.go
	pea	ci_t_again
	bsr	ct_print
	bra.s	.ask
.go:	pea	ci_t_start
	bsr	ct_print
.ask:	bsr	ci_key
	cmp.b	#27,d0
	beq	.quit
	pea	ci_dir			; working folder (already there: an error, without effect)
	move.w	#$39,-(sp)
	trap	#1
	addq.l	#6,sp
	bsr	ci_clock
	move.l	d0,ci_t0
	pea	ci_t_read
	bsr	ct_print
	bsr	ct_sources
	tst.l	d0
	bne	.err
	lea	ci_t_ntsc,a0
	tst.w	cv_pal
	beq.s	.ed
	lea	ci_t_pal,a0
.ed:	move.l	a0,-(sp)
	bsr	ct_print
	bsr	ct_convert
	tst.l	d0
	bne	.err
	bsr	ci_move			; the .DAT files in place
	tst.l	d0
	bne	.kept
	bsr	ci_clean
	lea	ci_t_done,a0
	tst.b	ci_chained
	beq.s	.done
	lea	ci_t_doneg,a0
.done:	move.l	a0,-(sp)
	bsr	ct_print
	bsr	ci_time
	bra.s	.key
.kept:	move.l	d0,d7			; (the working folder stays: the files are in it)
	pea	ci_t_err
	bsr	ct_print
	move.l	d7,-(sp)
	bsr	ct_print
	bra.s	.key
.err:	move.l	d0,d7			; (d7: kept by the traps)
	pea	ci_t_err
	bsr	ct_print
	move.l	d7,-(sp)
	bsr	ct_print
	bsr	ci_clean
	pea	ci_t_nofile
	bsr	ct_print
	bra.s	.key
.nosrc:	pea	ci_t_nosrc
	bsr	ct_print
.key:	pea	ci_t_key
	bsr	ct_print
	bsr	ci_key
.quit:
	ifd	INSTALL_AUTO
	clr.w	-(sp)			; (for the tests: finished)
	pea	ci_n_quit
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	endif
	clr.w	-(sp)			; Pterm0
	trap	#1

; -> d0.b = a key (-DINSTALL_AUTO: none is waited for)
ci_key:
	ifd	INSTALL_AUTO
	moveq	#0,d0
	else
	move.w	#8,-(sp)		; Cnecin
	trap	#1
	addq.l	#2,sp
	endif
	rts

; PAINTING.BMP: checked now, not after the conversion; not usable: the painting of the disks
ci_painting:
	clr.w	ct_no_paint
	lea	ct_n_paint,a0
	bsr	ct_length
	beq	.none
	move.l	d0,d6
	clr.w	-(sp)			; Fopen, Fread (header), Fclose
	pea	ct_n_paint
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi	.bad
	move.w	d0,d7
	pea	ci_bmp
	move.l	#54,-(sp)
	move.w	d7,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	lea	ci_bmp,a0
	cmp.w	#'BM',(a0)
	bne	.bad
	lea	18(a0),a1		; width
	bsr.s	.le
	cmp.l	#640,d0
	bne	.bad
	lea	22(a0),a1		; height (< 0: top row first)
	bsr.s	.le
	tst.l	d0
	bpl.s	.h
	neg.l	d0
.h:	cmp.l	#400,d0
	bne	.bad
	cmp.b	#24,28(a0)
	bne	.bad
	lea	30(a0),a1		; no compression
	bsr.s	.le
	tst.l	d0
	bne	.bad
	lea	10(a0),a1		; all its pixels there
	bsr.s	.le
	add.l	#640*400*3,d0
	cmp.l	d6,d0
	bhi	.bad
	pea	ci_t_pbmp
	bra.s	.p
.bad:	move.w	#1,ct_no_paint
	pea	ci_t_pbad
	bra.s	.p
.none:	pea	ci_t_pdisk
.p:	bsr	ct_print
	rts
.le:	move.b	3(a1),d0		; a1 = little-endian long -> d0.l
	lsl.l	#8,d0
	move.b	2(a1),d0
	lsl.l	#8,d0
	move.b	1(a1),d0
	lsl.l	#8,d0
	move.b	(a1),d0
	rts

; -> cc: flags of the comparison free space / CI_NEED_DISK (bhs: enough)
ci_disk_free:
	clr.w	-(sp)			; Dfree(buffer, current drive)
	pea	ci_dfree
	move.w	#$36,-(sp)
	trap	#1
	addq.l	#8,sp
	lea	ci_dfree,a0
	move.l	8(a0),d0		; bytes per sector x sectors per cluster
	mulu.l	12(a0),d0
	move.l	(a0),d1			; free clusters (in KB, no overflow)
	lsr.l	#8,d0
	lsr.l	#2,d0
	mulu.l	d1,d0
	cmp.l	#CI_NEED_DISK/1024,d0
	rts

; The packets from the working folder to their place
ci_move:
	lea	cv_pk_list,a3
	moveq	#CV_PK_COUNT-1,d7
.p:	move.l	CV_PK_NAME(a3),a4
	lea	ct_path,a0		; <folder>\<name>
	lea	ct_tdir,a1
.d:	move.b	(a1)+,(a0)+
	bne.s	.d
	subq.l	#1,a0
	move.l	a4,a1
.n:	move.b	(a1)+,(a0)+
	bne.s	.n
	move.l	a4,-(sp)		; Fdelete (the old one), Frename
	move.w	#$41,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	a4,-(sp)
	pea	ct_path
	clr.w	-(sp)
	move.w	#$56,-(sp)
	trap	#1
	lea	12(sp),sp
	tst.l	d0
	bmi.s	.no
	move.l	a4,a0			; (really there?)
	bsr	ct_length
	beq.s	.no
	lea	CV_PK_SIZE(a3),a3
	dbra	d7,.p
	moveq	#0,d0
	rts
.no:	lea	ci_t_move,a0
	move.l	a0,d0
	rts

; The working folder emptied and removed
ci_clean:
	move.w	ct_tmp_f,d0		; (a temporary file being written)
	beq.s	.c0
	move.w	d0,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	clr.w	ct_tmp_f
.c0:	moveq	#0,d6
.c:	lea	ct_pa,a0		; (those in memory have no file)
	moveq	#0,d0
	move.w	d6,d0
	tst.l	(a0,d0.l*4)
	bne.s	.c1
	move.w	d6,d1
	lea	ct_n_tmp,a0
	bsr	ct_num
	bsr	.del
.c1:	addq.w	#1,d6
	cmp.w	#CV_RECIPE_OUTS,d6
	blo.s	.c
	moveq	#0,d6			; the states kept in files
.cs:	lea	cv_st_saved,a0
	tst.b	(a0,d6.w)
	beq.s	.cn
	move.w	d6,d1
	add.w	#900,d1
	lea	ct_n_tmp,a0
	bsr	ct_num
	bsr	.del
.cn:	addq.w	#1,d6
	cmp.w	#64,d6
	blo.s	.cs
	lea	ct_n_img1,a0
	bsr	.del
	lea	ct_n_img2,a0
	bsr	.del
	lea	cv_pk_list,a3
	moveq	#CV_PK_COUNT-1,d7
.p:	move.l	CV_PK_NAME(a3),a4
	lea	ct_path,a0
	lea	ct_tdir,a1
.d:	move.b	(a1)+,(a0)+
	bne.s	.d
	subq.l	#1,a0
.n:	move.b	(a4)+,(a0)+
	bne.s	.n
	lea	ct_path,a0
	bsr	.del
	lea	CV_PK_SIZE(a3),a3
	dbra	d7,.p
	pea	ci_dir			; Ddelete
	move.w	#$3a,-(sp)
	trap	#1
	addq.l	#6,sp
	rts
.del:	move.l	a0,-(sp)		; Fdelete
	move.w	#$41,-(sp)
	trap	#1
	addq.l	#6,sp
	rts

; -> d0.l = the 200 Hz clock
ci_clock:
	pea	.rd(pc)
	move.w	#38,-(sp)
	trap	#14
	addq.l	#6,sp
	move.l	ci_clk,d0
	rts
.rd:	move.l	$4ba.w,ci_clk
	rts
; How long it took (a line to note: the time of a real machine)
ci_time:
	bsr.s	ci_clock
	sub.l	ci_t0,d0
	divu.l	#200,d0
	divu.w	#60,d0
	lea	ci_t_time+6,a1
	bsr	ci_dec3
	swap	d0
	lea	ci_t_time+14,a1
	bsr	ci_dec3
	pea	ci_t_time
	bsr	ct_print
	rts
; Esc: the installation abandoned
ci_esc:
	movem.l	d0-d2/a0-a2,-(sp)
	move.w	#$b,-(sp)		; Cconis
	trap	#1
	addq.l	#2,sp
	tst.w	d0
	beq.s	.n
	move.w	#8,-(sp)		; Cnecin
	trap	#1
	addq.l	#2,sp
	cmp.b	#27,d0
	bne.s	.n
	lea	ci_t_abort,a0
	move.l	a0,d0
	bra	ct_fail
.n:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; hooks of convio.i
; a part of an output: its checksum (rol.l #5 + byte, packs_table.py; cv_sums: value, bytes)
ct_on_chunk:
	movem.l	d0-d3/a0-a1,-(sp)
	lea	cv_sums,a0
	move.w	d5,d0
	lsl.w	#3,d0
	move.l	4(a0,d0.w),d1		; bytes checked
	sub.l	ci_sum_n,d1
	bls.s	.f
	cmp.l	d3,d1
	bls.s	.b
	move.l	d3,d1
.b:	add.l	d1,ci_sum_n
	move.l	a3,a1
	move.l	ci_sum,d0
	subq.l	#1,d1
	moveq	#0,d2
.l:	move.b	(a1)+,d2
	rol.l	#5,d0
	add.l	d2,d0
	subq.l	#1,d1
	bpl.s	.l
	move.l	d0,ci_sum
.f:	movem.l	(sp)+,d0-d3/a0-a1
	rts
; an output done: checked, progress, Esc
ct_on_out:
	lea	cv_sums,a0
	move.w	d5,d0
	lsl.w	#3,d0
	move.l	ci_sum,d1
	move.l	4(a0,d0.w),d2
	cmp.l	ci_sum_n,d2
	bne	.bad
	cmp.l	(a0,d0.w),d1
	bne	.bad
	clr.l	ci_sum
	clr.l	ci_sum_n
	lea	ci_t_prog,a0		; "Converting nnn / nnn"
	moveq	#0,d0
	move.w	d5,d0
	addq.w	#1,d0
	lea	CI_PROG_N(a0),a1
	bsr	ci_dec3
	move.l	a0,-(sp)
	bsr	ct_print
	bra	ci_esc
.bad:	lea	ci_t_bad,a0
	move.l	a0,d0
	bra	ct_fail
; a packet written: its name
ct_on_dat:
	move.l	a0,a3
	pea	ci_t_pack
	bsr	ct_print
	move.l	a3,-(sp)
	bsr	ct_print
	pea	ci_t_eol
	bsr	ct_print
	bra	ci_esc
ct_mem:
	rts
; d0.w -> 3 digits at a1
ci_dec3:
	movem.l	d0-d1,-(sp)
	and.l	#$ffff,d0
	divu.w	#100,d0
	add.b	#'0',d0
	move.b	d0,(a1)+
	clr.w	d0
	swap	d0
	divu.w	#10,d0
	add.b	#'0',d0
	move.b	d0,(a1)+
	swap	d0
	add.b	#'0',d0
	move.b	d0,(a1)+
	movem.l	(sp)+,d0-d1
	rts

	include	"convio.i"

CT_NUM_OFF	equ	10
CI_PROG_N	equ	12
	section	data
ci_t_title:	dc.b	27,"E",27,"e","BEAST 030 - installation",13,10,10,0
ci_t_mem:	dc.b	"Not enough free memory: 3 MB needed.",13,10
		dc.b	"Remove accessories, then try again.",13,10,0
ci_t_ipf:	dc.b	"Disks:    DISK1.IPF, DISK2.IPF",13,10,0
ci_t_whd:	dc.b	"Disks:    WHDLoad install",13,10,0
ci_t_nosrc:	dc.b	"The game's disks are not here. Put",13,10
		dc.b	"next to INSTALL.PRG, either the two",13,10
		dc.b	"IPF images, named DISK1.IPF and",13,10
		dc.b	"DISK2.IPF, or the files of a WHDLoad",13,10
		dc.b	"install: INIT, DISK.1, DISK.2.",13,10,0
ci_t_pbmp:	dc.b	"Painting: PAINTING.BMP",13,10,0
ci_t_pdisk:	dc.b	"Painting: the one of the disks",13,10,0
ci_t_pbad:	dc.b	"PAINTING.BMP is not a BMP of 640x400,",13,10
		dc.b	"24 bits: ignored.",13,10
		dc.b	"Painting: the one of the disks",13,10,0
ci_t_disk:	dc.b	"Not enough room on this drive:",13,10
		dc.b	"24 MB needed during the installation.",13,10,0
ci_t_again:	dc.b	13,10,"The game is already installed.",13,10
		dc.b	"Any key: install again (Esc: quit)",13,10,0
ci_t_start:	dc.b	13,10,"This takes a few minutes.",13,10
		dc.b	"Any key: start (Esc: quit)",13,10,0
ci_t_read:	dc.b	13,10,"Reading the disks...",13,10,0
ci_t_ntsc:	dc.b	"Release: NTSC",13,10,0
ci_t_pal:	dc.b	"Release: PAL",13,10,0
ci_t_prog:	dc.b	13,"Converting 000 / ",CV_RECIPE_OUTS/100+'0',(CV_RECIPE_OUTS/10)//10+'0',CV_RECIPE_OUTS//10+'0',0
ci_t_pack:	dc.b	13,27,"K","Written: ",0
ci_t_eol:	dc.b	" ",0
ci_t_done:	dc.b	13,27,"K","Done. Run BEAST030.PRG.",13,10
		dc.b	"You can now remove the disks' files",13,10
		dc.b	"from this folder.",13,10,0
ci_t_doneg:	dc.b	13,27,"K","Done. The game follows.",13,10
		dc.b	"You can now remove the disks' files",13,10
		dc.b	"from this folder.",13,10,0
ci_t_time:	dc.b	"Time: 000 min 000 s",13,10,0
ci_t_err:	dc.b	13,10,10,"Stopped: ",0
ci_t_nofile:	dc.b	"Nothing was installed.",13,10,0
ci_t_key:	dc.b	13,10,"Press a key.",13,10,0
ci_t_abort:	dc.b	"Esc pressed.",13,10,0
ci_t_bad:	dc.b	"these disks are not the",13,10
		dc.b	"expected ones (damaged, or another",13,10
		dc.b	"release of the game).",13,10,0
ct_t_missing:	dc.b	"a file of the disks cannot be read.",13,10,0
ct_t_nomem:	dc.b	"not enough memory.",13,10,0
ct_t_write:	dc.b	"cannot write on this drive.",13,10,0
ct_t_reread:	dc.b	"cannot read back a working file.",13,10,0
ci_t_move:	dc.b	"cannot move the .DAT files from",13,10
		dc.b	"the folder BEASTTMP: they are in it.",13,10,0
ci_dir:		dc.b	"BEASTTMP",0
ct_tdir:	dc.b	"BEASTTMP",92,0		; (92: a backslash; vasm keeps "\\" as two, which only Hatari accepts)
ct_n_tmp:	dc.b	"BEASTTMP",92,"C000.BIN",0
ct_n_img1:	dc.b	"BEASTTMP",92,"IPF1.IMG",0
ct_n_img2:	dc.b	"BEASTTMP",92,"IPF2.IMG",0
ci_n_res:	dc.b	"RESIDENT.DAT",0
ci_n_quit:	dc.b	"QUIT.FLG",0
	even

	section	bss
ci_chained:	ds.w	1		; (a byte) INSTALL.PRG run by the game
ci_clk:		ds.l	1
ci_t0:		ds.l	1
ci_sum:		ds.l	1		; checksum of the current output, bytes done
ci_sum_n:	ds.l	1
ci_dfree:	ds.l	4
ci_bmp:		ds.b	54
	even
	ds.b	4096
stack_top:
