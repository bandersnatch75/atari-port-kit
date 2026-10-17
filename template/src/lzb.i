; lzb.i - fichiers de donnees compresses (format de tools-c/lzb.c), decompresses par le 68030
; (atari-port-kit, issu de Shadow of the Beast : src/paquets.i)
;
; Format : "LZB1", taille decompressee U, ecart D (mots longs), puis le flux. Decompression
; SUR PLACE : le flux est lu a destination + D, la sortie (a destination) ne le rattrape jamais.
; Le tampon doit faire max(U, D + taille du flux) : le generateur l'ecrit dans un .i (voir
; tools-py/make_demo.py, <NOM>_TAILLE) ; ne jamais le recopier a la main.
;
; lzb_charger : lecture + decompression d'un coup. Pour un ecran de chargement anime, lire par
; morceaux puis appeler lzb_morceau par tranches a chaque VBL (exemple complet : modules/paquets).

	section	text

; a0 = nom du fichier (termine par 0), a1 = destination -> d0.l = taille decompressee, ou -1
; (fichier absent, illisible ou pas au format LZB1 ; N = 1). Preserve les autres registres.
lzb_charger:
	movem.l	d1-d7/a0-a4,-(sp)
	move.l	a1,a4			; a4 = destination
	clr.w	-(sp)			; Fopen(nom, lecture)
	move.l	a0,-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi	.err
	move.w	d0,d7			; d7 = handle
	pea	lzb_entete		; Fread : en-tete (12 octets)
	move.l	#12,-(sp)
	move.w	d7,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	#12,d0
	bne.s	.ferme
	cmp.l	#"LZB1",lzb_entete
	bne.s	.ferme
	move.l	a4,a3			; le flux : a destination + ecart
	add.l	lzb_entete+8,a3
	move.l	a3,-(sp)		; Fread(handle, tout le reste, a3)
	move.l	#$7fffffff,-(sp)
	move.w	d7,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	d0,d5
	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	tst.l	d5
	ble.s	.err
	move.l	a3,a0			; decompression d'un coup
	move.l	a4,a1
	move.l	a4,a2
	add.l	lzb_entete+4,a2
	move.l	lzb_entete+4,d6
	bsr.s	lzb_morceau
	move.l	lzb_entete+4,d0
	movem.l	(sp)+,d1-d7/a0-a4
	rts
.ferme:	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.err:	moveq	#-1,d0
	movem.l	(sp)+,d1-d7/a0-a4
	rts

; Decompression (format de tools-c/lzb.c) : a0 = flux, a1 = sortie, a2 = fin de la sortie,
; d6.l = octets a produire au moins (sequences entieres) ou jusqu'a a2. Rend a0 et a1 avances.
; Copies par mots longs (le 68030 accepte les adresses impaires ; sur place : l'ecart du
; compresseur garde 16 octets de marge) ; copie a la distance 1 (suite d'un meme octet, ex.
; versions decalees a zero) : remplissage. Detruit d0-d2/a3-a4.
lzb_morceau:
	move.l	a1,a3
	add.l	d6,a3			; a3 = limite de la tranche
	cmp.l	a2,a3
	bls.s	.seq
	move.l	a2,a3
.seq:	cmp.l	a3,a1
	bhs	.fin
	moveq	#0,d0
	move.b	(a0)+,d0		; jeton : litteraux (4 bits hauts), copie - 4 (bas)
	move.l	d0,d1
	lsr.w	#4,d1
	beq.s	.copie
	cmp.w	#15,d1
	bne.s	.lit
.le:	moveq	#0,d2			; 15 : octets ajoutes tant qu'ils valent 255
	move.b	(a0)+,d2
	add.l	d2,d1
	cmp.b	#255,d2
	beq.s	.le
.lit:	subq.l	#4,d1			; litteraux : par 4, puis le reste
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
.mc:	move.b	(a4)+,(a1)+		; distance 2-3 : octet par octet (recouvrement)
	subq.l	#1,d0
	bne.s	.mc
	bra	.seq
.c4:	subq.l	#4,d0			; distance >= 4 : par 4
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
.r1:	move.b	(a4),d1			; distance 1 : l'octet precedent, repete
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

	section	bss
lzb_entete:	ds.l	3		; "LZB1", taille decompressee, ecart
	section	text
