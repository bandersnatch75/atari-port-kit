; paquets.i - data of the levels read from the disk (C:), like the original which loads
; each level from the floppy during the loading screen. One file per level
; (tools-py/pack.py: INTRO.DAT, ATTRACT.DAT, PLAINE.DAT, ARBRE.DAT, CHATEAU.DAT,
; FINALE.DAT), read into a
; single buffer allocated at startup; after the reading, the pointers dat_<file> of the
; package are filled (address in the buffer). The plain and the attract mode (which shows it)
; are read one after the other; the other levels take the plain's place.
; Reading in chunks (lecture_debut, then lecture_morceau at each VBL of a loading
; screen) or in one go (charger_paquet). On an error: exit with a message.
; Compressed files (tools-c/lzb.c: header "LZB1", decompressed size, gap): the stream is
; read at the place + the gap, then decompressed in place towards the place, by slices (lzb_morceau).

	include	"pack_resident.i"
	include	"pack_intro.i"
	include	"pack_attract.i"
	include	"pack_plaine.i"
	include	"pack_arbre.i"
	include	"pack_chateau.i"
	include	"pack_finale.i"
	include	"ciel4z.i"		; (size of CIEL4.DAT, read after the plain and the attract mode)

PK_NOM		equ	0		; descriptor (pack.py): file name, pointers, count
PK_PTRS		equ	4
PK_N		equ	8
PK_GEN		equ	10		; pointer to the table of the shifted versions, or 0
LECTURE_MORCEAU	equ	64*1024		; bytes read per VBL of a loading screen
LZB_MORCEAU	equ	32*1024		; bytes decompressed per VBL (next)
GEN_MORCEAU	equ	12*1024		; words of the shifted versions computed per VBL (last)
; buffer: the largest of the needs (plain + attract mode + CIEL4.DAT, or another level)
TAMPON		set	PACK_PLAINE_TAILLE+PACK_ATTRACT_TAILLE+CIEL4_Z
	if	PACK_INTRO_TAILLE>TAMPON
TAMPON		set	PACK_INTRO_TAILLE
	endif
	if	PACK_ARBRE_TAILLE>TAMPON
TAMPON		set	PACK_ARBRE_TAILLE
	endif
	if	PACK_CHATEAU_TAILLE>TAMPON
TAMPON		set	PACK_CHATEAU_TAILLE
	endif
	if	PACK_FINALE_TAILLE>TAMPON
TAMPON		set	PACK_FINALE_TAILLE
	endif

; 4 MB version (docs/memoire-4mo.md): data in the compact format, smaller buffer.
TAMPON4		set	PACK_PLAINE_TAILLE4+PACK_ATTRACT_TAILLE4
	if	PACK_INTRO_TAILLE4>TAMPON4
TAMPON4		set	PACK_INTRO_TAILLE4
	endif
	if	PACK_ARBRE_TAILLE4>TAMPON4
TAMPON4		set	PACK_ARBRE_TAILLE4
	endif
	if	PACK_CHATEAU_TAILLE4>TAMPON4
TAMPON4		set	PACK_CHATEAU_TAILLE4
	endif
	if	PACK_FINALE_TAILLE4>TAMPON4
TAMPON4		set	PACK_FINALE_TAILLE4
	endif
MARGE_SYSTEME	equ	64*1024		; (memory left to the system: open files...)

; Memory test (4 MB version if the full version does not fit; -DMEM4=0/1: forced),
; allocate the buffer (Mxalloc mode 3: any memory), then read RESIDENT.DAT into
; an area of its own (kept for the whole game). Z = 1 on failure.
paquets_init:
	ifd	MEM4
	move.w	#MEM4,mem4
	else
	clr.w	mem4
	move.l	#-1,d0			; largest free block in ST-RAM: enough for everything?
	clr.w	d1
	bsr	.libre
	move.l	#TAMPON+16+PACK_RESIDENT_TAILLE+16,d1
	add.l	#INTRO_TAB_TAILLE+256+MARGE_SYSTEME,d1
	cmp.l	d1,d0
	bhs.s	.m14
	move.l	#-1,d0			; or in TT-RAM (the buffer and RESIDENT.DAT)
	moveq	#1,d1
	bsr	.libre
	cmp.l	#TAMPON+16+PACK_RESIDENT_TAILLE+16,d0
	bhs.s	.m14
	move.w	#1,mem4
.m14:
	endif
	move.l	#TAMPON+16,d0
	tst.w	mem4
	beq.s	.t14
	move.l	#OC_TAILLE,d0		; 4 MB: cache of the objects (beast.s, obj_cache)
	bsr	.alloc
	move.l	d0,oc_reserve
	bsr	obj_cache_vider
	move.l	#TAMPON4+16,d0
.t14:	bsr	.alloc
	beq.s	.f
	move.l	d0,tampon
	clr.l	pk_courant
	clr.l	pk_attract
	move.l	#PACK_RESIDENT_TAILLE+16,d0
	bsr.s	.alloc
	beq.s	.f
	move.l	d0,a1
	lea	pack_resident,a0
	bsr	lecture_ouvre
.r:	bsr	lecture_morceau
	beq.s	.r
	moveq	#1,d0			; (Z = 0)
.f:	rts
.alloc:	moveq	#3,d1			; d0 = bytes -> d0 = aligned address, Z = 1 on failure
	bsr	.libre
	tst.l	d0
	beq.s	.af
	addq.l	#3,d0
	and.l	#-4,d0
.af:	rts
.libre:	move.w	d1,-(sp)		; Mxalloc(d0, mode d1); (-1: largest free block)
	move.l	d0,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	rts

; a0 = package, d0.l = place in the buffer: read at once (nothing if already read at that place).
charger_paquet:
	bsr	lecture_debut
.l:	bsr	lecture_morceau
	beq.s	.l
	rts

; a0 = package, d0.l = place in the buffer: open the file (lecture_morceau will read the rest).
; The package of place 0 (pk_courant) is not read again if it is already there, nor the attract mode (place
; after the plain, pk_attract).
lecture_debut:
	movem.l	d0-d2/a0-a2,-(sp)
	clr.w	lect_actif
	tst.l	d0
	bne.s	.autre
	cmp.l	pk_courant,a0
	beq	.fin			; already there
	move.l	a0,pk_courant
	clr.l	pk_attract		; (overwritten by this package)
	bra.s	.ouvre
.autre:	cmp.l	pk_attract,a0
	beq	.fin			; already there
	move.l	a0,pk_attract
.ouvre:	move.l	tampon,a1
	add.l	d0,a1
	bsr.s	lecture_ouvre
.fin:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; a0 = package, a1 = destination: open the file and read the header (lecture_morceau will read
; the rest). Destroys d0-d2/a1-a2.
lecture_ouvre:
	move.l	a0,lect_pk
	move.l	a1,lect_dest
	clr.w	-(sp)			; Fopen(name, read)
	move.l	PK_NOM(a0),-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi	paquet_erreur
	move.w	d0,lect_f
	pea	lect_entete		; Fread: header (12 bytes)
	move.l	#12,-(sp)
	move.w	d0,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	#12,d0
	bne	paquet_erreur
	cmp.l	#"LZB1",lect_entete
	bne	paquet_erreur
	move.l	lect_dest,a1		; the stream: at the place + the gap
	add.l	lect_entete+8,a1
	move.l	a1,lect_pos
	move.w	#1,lect_actif
	rts

; Read the next chunk; at the end, close and fill the pointers. Z = 0 if it is finished
; (or if nothing was in progress).
lecture_morceau:
	movem.l	d0-d2/d6/a0-a4,-(sp)
	tst.w	lect_actif
	beq	.fini
	cmp.w	#2,lect_actif
	beq	.lzb
	cmp.w	#3,lect_actif
	beq	.gen
	move.l	lect_pos,-(sp)		; Fread(f, LECTURE_MORCEAU, pos)
	move.l	#LECTURE_MORCEAU,-(sp)
	move.w	lect_f,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	tst.l	d0
	bmi	paquet_erreur
	add.l	d0,lect_pos
	cmp.l	#LECTURE_MORCEAU,d0
	beq	.suite
	move.w	lect_f,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	move.w	#2,lect_actif		; next: decompression
	move.l	lect_dest,a1
	add.l	lect_entete+8,a1
	move.l	a1,lect_pos		; (stream)
	move.l	lect_dest,lect_sortie
	bra	.suite
.lzb:	move.l	lect_pos,a0		; one slice
	move.l	lect_sortie,a1
	move.l	lect_dest,a2
	add.l	lect_entete+4,a2
	move.l	#LZB_MORCEAU,d6
	bsr	lzb_chunk
	move.l	a0,lect_pos
	move.l	a1,lect_sortie
	cmp.l	a2,a1
	blo	.suite
	clr.w	lect_actif
	move.l	lect_dest,a1		; pointers: start + offset
	cmp.l	#"BPAK",(a1)
	bne	paquet_erreur
	move.l	lect_pk,a0
	move.l	PK_PTRS(a0),a2
	move.w	PK_N(a0),d1
	cmp.w	6(a1),d1
	bne	paquet_erreur
	lea	12(a1),a0		; (offsets of the extended format)
	tst.w	mem4
	bne.s	.m4
	bsr	etendre			; 14 MB: data put back in place
	bra.s	.p0
.m4:	move.w	d1,d0			; 4 MB: compact format
	lsl.w	#2,d0
	add.w	d0,a0
.p0:	subq.w	#1,d1
.p:	move.l	(a0)+,d0
	add.l	a1,d0
	move.l	(a2)+,a3
	move.l	d0,(a3)
	dbra	d1,.p
	move.l	lect_pk,a0		; shifted versions to compute (pack.py, decalages.py)?
	move.l	PK_GEN(a0),d0
	beq.s	.fin
	move.l	d0,a3
	move.l	(a3),a3
	tst.w	mem4			; 4 MB: headers touched up (compact format), no versions
	beq.s	.g14
	bsr	retoucher
	bra.s	.fin
.g14:	move.l	(a3)+,gen_n
	move.l	a3,gen_ptr
	clr.w	gen_l
	move.w	#1,gen_v
	move.w	#3,lect_actif
	bra	.suite
.gen:	move.l	#GEN_MORCEAU,d6
	bsr	gen_morceau
	bne	.suite
	clr.w	lect_actif
.fin:
	bsr	obj_cache_vider		; (4 MB: the copied objects may have changed)
	if	SON			; sound banks of the package: players to patch (son.i)
	move.l	lect_dest,a1
	move.l	a1,a2
	add.l	8(a1),a2		; (extended size; 4 MB: compact)
	tst.w	mem4
	beq.s	.s14
	move.l	a1,a2
	add.l	lect_entete+4,a2
.s14:	bsr	son_paquet_lu
	endif
	ifd	DUMP			; (test: -DDUMP: the package read, into <name>.DMP on C:)
	bsr	paquet_dump
	endif
	move.l	lect_pk,a0		; place 0: clouds of the Performance mode (beast.s)
	move.l	lect_dest,a1
	cmp.l	tampon,a1
	bne.s	.fini
	bsr	ciel_paquet
.fini:	moveq	#1,d0			; (Z = 0)
	movem.l	(sp)+,d0-d2/d6/a0-a4
	rts
.suite:	moveq	#0,d0
	movem.l	(sp)+,d0-d2/d6/a0-a4
	rts

; Decompression (format of tools-c/lzb.c): a0 = stream, a1 = output, a2 = end of the output,
; d6.l = bytes to produce at least (whole sequences) or up to a2. Returns a0 and a1 advanced.
; Copies by long words (the 68030 accepts odd addresses; in place: the compressor's gap
; keeps 16 bytes of margin); copy at distance 1 (run of the same byte, e.g.
; shifted versions at zero): fill. Destroys d0-d2/a3-a4.
lzb_chunk:
	move.l	a1,a3
	add.l	d6,a3			; a3 = limit of the slice
	cmp.l	a2,a3
	bls.s	.seq
	move.l	a2,a3
.seq:	cmp.l	a3,a1
	bhs	.fin
	moveq	#0,d0
	move.b	(a0)+,d0		; token: literals (4 high bits), copy - 4 (low)
	move.l	d0,d1
	lsr.w	#4,d1
	beq.s	.copie
	cmp.w	#15,d1
	bne.s	.lit
.le:	moveq	#0,d2			; 15: bytes added while they are 255
	move.b	(a0)+,d2
	add.l	d2,d1
	cmp.b	#255,d2
	beq.s	.le
.lit:	subq.l	#4,d1			; literals: by 4, then the rest
	bcs.s	.lr
.l4:	move.l	(a0)+,(a1)+
	subq.l	#4,d1
	bcc.s	.l4
.lr:	addq.l	#4,d1
	beq.s	.lf
.l1:	move.b	(a0)+,(a1)+
	subq.l	#1,d1
	bne.s	.l1
.lf:	cmp.l	a2,a1
	bhs	.fin
.copie:	moveq	#0,d1			; distance
	move.b	(a0)+,d1
	lsl.w	#8,d1
	move.b	(a0)+,d1
	move.l	a1,a4
	sub.l	d1,a4
	and.w	#15,d0
	cmp.w	#15,d0
	bne.s	.m
.me:	moveq	#0,d2
	move.b	(a0)+,d2
	add.l	d2,d0
	cmp.b	#255,d2
	beq.s	.me
.m:	addq.l	#4,d0
	cmp.w	#4,d1
	bhs.s	.c4
	cmp.w	#1,d1
	beq.s	.r1
.mc:	move.b	(a4)+,(a1)+		; distance 2-3: byte by byte (overlap)
	subq.l	#1,d0
	bne.s	.mc
	bra	.seq
.c4:	subq.l	#4,d0			; distance >= 4: by 4
	bcs.s	.cr
.c44:	move.l	(a4)+,(a1)+
	subq.l	#4,d0
	bcc.s	.c44
.cr:	addq.l	#4,d0
	beq	.seq
.c1:	move.b	(a4)+,(a1)+
	subq.l	#1,d0
	bne.s	.c1
	bra	.seq
.r1:	move.b	(a4),d1			; distance 1: the previous byte, repeated
	move.b	d1,d2
	lsl.w	#8,d2
	move.b	d1,d2
	move.w	d2,d1
	swap	d1
	move.w	d2,d1
	subq.l	#4,d0
	bcs.s	.rr
.r4:	move.l	d1,(a1)+
	subq.l	#4,d0
	bcc.s	.r4
.rr:	addq.l	#4,d0
	beq	.seq
.rb:	move.b	d1,(a1)+
	subq.l	#1,d0
	bne.s	.rb
	bra	.seq
.fin:	rts

; Compact -> extended format (pack.py): a1 = decompressed package (compact format), d1.w = number
; of files (the last one: the table gen_<name>). The table is first put at its extended place,
; then the data between the holes, from the last to the first (upwards: descending copy).
; The content of the holes is left as it is (the versions are computed there again: gen_morceau).
etendre:
	movem.l	d0-d7/a0/a2-a3,-(sp)
	moveq	#0,d2
	move.w	d1,d2
	lsl.l	#2,d2
	move.l	12-4(a1,d2.l),d3	; d3 = start of the table, extended
	add.l	d2,d2
	move.l	12-4(a1,d2.l),d4	; d4 = start of the table, compact
	move.l	lect_entete+4,d0	; (compact size)
	sub.l	d4,d0
	lea	(a1,d4.l),a0
	lea	(a1,d3.l),a2
	bsr.s	copie_haut
	move.l	d3,d5
	sub.l	d4,d5			; d5 = bytes of the holes before the current position
	lea	(a1,d3.l),a3		; table: blocks, then holes
	move.l	(a3)+,d0
	mulu.l	#24,d0
	add.l	d0,a3
	move.l	(a3)+,d6		; d6 = number of holes
	move.l	d6,d0
	lsl.l	#4,d0
	add.l	d0,a3			; (after the last one)
	move.l	d3,d7			; d7 = end (extended) of the part to move
	bra.s	.tf
.t:	lea	-16(a3),a3
	move.l	8(a3),d2		; hole k = start + k x step, k = count - 1 .. 0
	subq.l	#1,d2
	move.l	d2,d4
	mulu.l	12(a3),d4
	add.l	(a3),d4			; d4 = start of hole k
.k:	move.l	d4,d0
	add.l	4(a3),d0		; data after the hole: up to d7
	lea	(a1,d0.l),a2
	move.l	a2,a0
	sub.l	d5,a0
	neg.l	d0
	add.l	d7,d0
	ble.s	.v
	bsr.s	copie_haut
.v:	sub.l	4(a3),d5
	move.l	d4,d7
	sub.l	12(a3),d4
	subq.l	#1,d2
	bpl.s	.k
.tf:	subq.l	#1,d6
	bpl.s	.t
	tst.l	d5			; (all the holes found)
	bne	paquet_erreur
	movem.l	(sp)+,d0-d7/a0/a2-a3
	rts

; Copy of d0.l bytes (even) from a0 to a2 > a0, from the end (overlapping areas).
; Destroys d0/a0/a2.
copie_haut:
	add.l	d0,a0
	add.l	d0,a2
	btst	#1,d0
	beq.s	.l
	move.w	-(a0),-(a2)
.l:	lsr.l	#2,d0
	beq.s	.f
	subq.l	#1,d0
.c:	move.l	-(a0),-(a2)
	subq.l	#1,d0
	bpl.s	.c
.f:	rts

; 4 MB: a3 = table gen_<name>; touch-ups of the headers (positions in the compact format)
retoucher:
	movem.l	d0-d1/a1/a3,-(sp)
	move.l	lect_dest,a1
	move.l	(a3)+,d0		; (blocks)
	mulu.l	#24,d0
	add.l	d0,a3
	move.l	(a3)+,d0		; (holes)
	lsl.l	#4,d0
	add.l	d0,a3
	move.l	(a3)+,d1
	bra.s	.f
.r:	move.l	(a3)+,d0
	move.l	(a3)+,(a1,d0.l)
.f:	subq.l	#1,d1
	bpl.s	.r
	movem.l	(sp)+,d0-d1/a1/a3
	rts

; Shifted versions (tools-py/decalages.py): blocks from gen_ptr (gen_n left),
; version gen_v, line gen_l, from version 0 of each block (addresses: lect_dest + start).
; Block (24 bytes): long start, words lines, groups n, words per group W, versions, step, direction
; (0 rightward, 1 leftward), longs gap between lines R, between versions Vs. d6.l = words to produce at
; least (whole lines). Z = 1 if everything is done.
gen_morceau:
	movem.l	d0-d7/a0-a2/a5-a6,-(sp)
.bloc:	tst.l	gen_n
	beq	.fait
	move.l	gen_ptr,a6
	move.l	lect_dest,a5
	add.l	(a6),a5			; version 0, line 0
.ligne:	moveq	#0,d0
	move.w	gen_l,d0
	mulu.l	16(a6),d0
	lea	(a5,d0.l),a0		; source: version 0, line gen_l
	moveq	#0,d0
	move.w	gen_v,d0
	mulu.l	20(a6),d0
	lea	(a0,d0.l),a1		; destination: version gen_v
	move.w	gen_v,d7
	mulu	12(a6),d7		; d7 = shift (pixels)
	move.w	6(a6),d5		; n
	move.w	8(a6),d4		; W
	move.w	d4,d2
	add.w	d2,d2			; d2 = bytes per group
	tst.w	14(a6)
	bne.s	.gauche
	move.w	d4,d3			; rightward: group 0 (nothing on its left)
	subq.w	#1,d3
.g0:	moveq	#0,d0
	move.w	(a0)+,d0
	lsr.l	d7,d0
	move.w	d0,(a1)+
	dbra	d3,.g0
	move.w	d5,d3			; next groups: (word of the group before : word) >> s
	subq.w	#1,d3
	mulu	d4,d3
	beq.s	.lfin
	subq.w	#1,d3
	move.l	a0,a2
	sub.w	d2,a2
.gd:	move.w	(a2)+,d0
	swap	d0
	move.w	(a0)+,d0
	lsr.l	d7,d0
	move.w	d0,(a1)+
	dbra	d3,.gd
	bra.s	.lfin
.gauche:
	move.w	d5,d3			; leftward: (word : word of the next group) << s, high half;
	subq.w	#1,d3			;  the last group is kept
	mulu	d4,d3
	beq.s	.lfin
	subq.w	#1,d3
	lea	(a0,d2.w),a2
.gg:	move.w	(a0)+,d0
	swap	d0
	move.w	(a2)+,d0
	lsl.l	d7,d0
	swap	d0
	move.w	d0,(a1)+
	dbra	d3,.gg
.lfin:	mulu	d4,d5			; words of the line
	sub.l	d5,d6
	addq.w	#1,gen_l		; next line, then next version, then next block
	move.w	gen_l,d0
	cmp.w	4(a6),d0
	blo.s	.encore
	clr.w	gen_l
	addq.w	#1,gen_v
	move.w	gen_v,d0
	cmp.w	10(a6),d0
	blo.s	.encore
	move.w	#1,gen_v
	add.l	#24,gen_ptr
	subq.l	#1,gen_n
	tst.l	d6
	bgt	.bloc
	bra.s	.pas_fait
.encore:
	tst.l	d6
	bgt	.ligne
.pas_fait:
	moveq	#1,d0			; (Z = 0: not finished)
	movem.l	(sp)+,d0-d7/a0-a2/a5-a6
	rts
.fait:	moveq	#0,d0
	movem.l	(sp)+,d0-d7/a0-a2/a5-a6
	rts

	ifd	DUMP
paquet_dump:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	lect_pk,a0
	move.l	PK_NOM(a0),a0
	lea	dump_nom,a1
.c:	move.b	(a0)+,d0
	move.b	d0,(a1)+
	cmp.b	#'.',d0
	bne.s	.c
	move.b	#'D',(a1)+
	move.b	#'M',(a1)+
	move.b	#'P',(a1)+
	clr.b	(a1)
	clr.w	-(sp)			; Fcreate
	pea	dump_nom
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,d2
	move.l	lect_dest,a0		; Fwrite(extended size; 4 MB: compact)
	move.l	lect_entete+4,d0
	tst.w	mem4
	bne.s	.t4
	move.l	8(a0),d0
.t4:	move.l	a0,-(sp)
	move.l	d0,-(sp)
	move.w	d2,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d2,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	movem.l	(sp)+,d0-d2/a0-a2
	rts
	section	bss
dump_nom:	ds.b	16
	section	text
	endif

; File missing or incomplete: quit with a message (main's stack found again through
; paquet_pile, noted at the start of main).
paquet_erreur:
	move.l	lect_pk,a0
	move.l	PK_NOM(a0),a0
	lea	pk_msg_nom,a1
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	subq.l	#1,a1
	lea	pk_msg_fin,a0
.c2:	move.b	(a0)+,(a1)+
	bne.s	.c2
	move.l	#pk_msg,exit_msg
	move.l	paquet_pile,sp
	bra	main_fin

	section	data
pk_msg:		dc.b	13,10,"Unreadable data file: "
pk_msg_nom:	ds.b	16
pk_msg_fin:	dc.b	" (make, then emu/hd/)",13,10,0
	ds.b	32
	even
	section	bss
tampon:		ds.l	1
pk_courant:	ds.l	1		; package at place 0 of the buffer
pk_attract:	ds.l	1		; package at the place after the plain
lect_pk:	ds.l	1
lect_dest:	ds.l	1
lect_pos:	ds.l	1		; reading: where to read; decompression: the stream
lect_sortie:	ds.l	1		; decompression: the output
lect_entete:	ds.l	3		; "LZB1", decompressed size, gap
gen_ptr:	ds.l	1		; shifted versions: current block
gen_n:		ds.l	1		;  blocks left
gen_v:		ds.w	1		;  version (1..), line
gen_l:		ds.w	1
lect_f:		ds.w	1
lect_actif:	ds.w	1
mem4:		ds.w	1		; 1: 4 MB version (compact format, shifting while drawing)
paquet_pile:	ds.l	1
	section	text
