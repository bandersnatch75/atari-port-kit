; paquets.i - donnees des tableaux lues depuis le disque (C:), comme l'original qui charge
; chaque niveau depuis la disquette pendant l'ecran de chargement. Un fichier par tableau
; (tools-py/pack.py : INTRO.DAT, ATTRACT.DAT, PLAINE.DAT, ARBRE.DAT, CHATEAU.DAT,
; FINALE.DAT), lu dans un
; tampon unique alloue au demarrage ; apres la lecture, les pointeurs dat_<fichier> du
; paquet sont remplis (adresse dans le tampon). La plaine et l'attract mode (qui la montre)
; sont lus l'un apres l'autre ; les autres tableaux prennent la place de la plaine.
; Lecture par morceaux (lecture_debut, puis lecture_morceau a chaque VBL d'un ecran de
; chargement) ou d'un coup (charger_paquet). En cas d'erreur : sortie avec un message.
; Fichiers compresses (tools-c/lzb.c : en-tete "LZB1", taille decompressee, ecart) : le flux est
; lu a la place + l'ecart, puis decompresse sur place vers la place, par tranches (lzb_morceau).

	include	"pack_resident.i"
	include	"pack_intro.i"
	include	"pack_attract.i"
	include	"pack_plaine.i"
	include	"pack_arbre.i"
	include	"pack_chateau.i"
	include	"pack_finale.i"
	include	"ciel4z.i"		; (taille de CIEL4.DAT, lu apres la plaine et l'attract mode)

PK_NOM		equ	0		; descripteur (pack.py) : nom du fichier, pointeurs, nombre
PK_PTRS		equ	4
PK_N		equ	8
PK_GEN		equ	10		; pointeur de la table des versions decalees, ou 0
LECTURE_MORCEAU	equ	64*1024		; octets lus par VBL d'un ecran de chargement
LZB_MORCEAU	equ	32*1024		; octets decompresses par VBL (ensuite)
GEN_MORCEAU	equ	12*1024		; mots des versions decalees calcules par VBL (enfin)
; tampon : le plus grand des besoins (plaine + attract mode + CIEL4.DAT, ou un autre tableau)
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

; Version 4 Mo (docs/memoire-4mo.md) : donnees au format compact, tampon plus petit.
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
MARGE_SYSTEME	equ	64*1024		; (memoire laissee au systeme : fichiers ouverts...)

; Test de la memoire (version 4 Mo si la version complete ne tient pas ; -DMEM4=0/1 : imposee),
; allouer le tampon (Mxalloc mode 3 : n'importe quelle memoire), puis lire RESIDENT.DAT dans
; une zone a lui (gardee toute la partie). Z = 1 si echec.
paquets_init:
	ifd	MEM4
	move.w	#MEM4,mem4
	else
	clr.w	mem4
	move.l	#-1,d0			; plus grand bloc libre en ST-RAM : assez pour tout ?
	clr.w	d1
	bsr	.libre
	move.l	#TAMPON+16+PACK_RESIDENT_TAILLE+16,d1
	add.l	#INTRO_TAB_TAILLE+256+MARGE_SYSTEME,d1
	cmp.l	d1,d0
	bhs.s	.m14
	move.l	#-1,d0			; ou en TT-RAM (le tampon et RESIDENT.DAT)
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
	move.l	#OC_TAILLE,d0		; 4 Mo : cache des objets (beast.s, obj_cache)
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
.alloc:	moveq	#3,d1			; d0 = octets -> d0 = adresse alignee, Z = 1 si echec
	bsr	.libre
	tst.l	d0
	beq.s	.af
	addq.l	#3,d0
	and.l	#-4,d0
.af:	rts
.libre:	move.w	d1,-(sp)		; Mxalloc(d0, mode d1) ; (-1 : plus grand bloc libre)
	move.l	d0,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	rts

; a0 = paquet, d0.l = place dans le tampon : lire tout de suite (rien si deja lu a cette place).
charger_paquet:
	bsr	lecture_debut
.l:	bsr	lecture_morceau
	beq.s	.l
	rts

; a0 = paquet, d0.l = place dans le tampon : ouvrir le fichier (lecture_morceau lira la suite).
; Le paquet de la place 0 (pk_courant) n'est pas relu s'il y est deja, ni l'attract mode (place
; apres la plaine, pk_attract).
lecture_debut:
	movem.l	d0-d2/a0-a2,-(sp)
	clr.w	lect_actif
	tst.l	d0
	bne.s	.autre
	cmp.l	pk_courant,a0
	beq	.fin			; deja la
	move.l	a0,pk_courant
	clr.l	pk_attract		; (ecrase par ce paquet)
	bra.s	.ouvre
.autre:	cmp.l	pk_attract,a0
	beq	.fin			; deja la
	move.l	a0,pk_attract
.ouvre:	move.l	tampon,a1
	add.l	d0,a1
	bsr.s	lecture_ouvre
.fin:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; a0 = paquet, a1 = destination : ouvrir le fichier et lire l'en-tete (lecture_morceau lira
; la suite). Detruit d0-d2/a1-a2.
lecture_ouvre:
	move.l	a0,lect_pk
	move.l	a1,lect_dest
	clr.w	-(sp)			; Fopen(nom, lecture)
	move.l	PK_NOM(a0),-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi	paquet_erreur
	move.w	d0,lect_f
	pea	lect_entete		; Fread : en-tete (12 octets)
	move.l	#12,-(sp)
	move.w	d0,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	#12,d0
	bne	paquet_erreur
	cmp.l	#"LZB1",lect_entete
	bne	paquet_erreur
	move.l	lect_dest,a1		; le flux : a la place + l'ecart
	add.l	lect_entete+8,a1
	move.l	a1,lect_pos
	move.w	#1,lect_actif
	rts

; Lire le morceau suivant ; a la fin, fermer et remplir les pointeurs. Z = 0 si c'est fini
; (ou si rien n'etait en cours).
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
	move.w	#2,lect_actif		; ensuite : decompression
	move.l	lect_dest,a1
	add.l	lect_entete+8,a1
	move.l	a1,lect_pos		; (flux)
	move.l	lect_dest,lect_sortie
	bra	.suite
.lzb:	move.l	lect_pos,a0		; une tranche
	move.l	lect_sortie,a1
	move.l	lect_dest,a2
	add.l	lect_entete+4,a2
	move.l	#LZB_MORCEAU,d6
	bsr	lzb_morceau
	move.l	a0,lect_pos
	move.l	a1,lect_sortie
	cmp.l	a2,a1
	blo	.suite
	clr.w	lect_actif
	move.l	lect_dest,a1		; pointeurs : debut + decalage
	cmp.l	#"BPAK",(a1)
	bne	paquet_erreur
	move.l	lect_pk,a0
	move.l	PK_PTRS(a0),a2
	move.w	PK_N(a0),d1
	cmp.w	6(a1),d1
	bne	paquet_erreur
	lea	12(a1),a0		; (decalages du format etendu)
	tst.w	mem4
	bne.s	.m4
	bsr	etendre			; 14 Mo : donnees remises a leur place
	bra.s	.p0
.m4:	move.w	d1,d0			; 4 Mo : format compact
	lsl.w	#2,d0
	add.w	d0,a0
.p0:	subq.w	#1,d1
.p:	move.l	(a0)+,d0
	add.l	a1,d0
	move.l	(a2)+,a3
	move.l	d0,(a3)
	dbra	d1,.p
	move.l	lect_pk,a0		; versions decalees a calculer (pack.py, decalages.py) ?
	move.l	PK_GEN(a0),d0
	beq.s	.fin
	move.l	d0,a3
	move.l	(a3),a3
	tst.w	mem4			; 4 Mo : en-tetes retouches (format compact), pas de versions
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
	bsr	obj_cache_vider		; (4 Mo : les objets copies ont pu changer)
	if	SON			; banques son du paquet : lecteurs a corriger (son.i)
	move.l	lect_dest,a1
	move.l	a1,a2
	add.l	8(a1),a2		; (taille etendue ; 4 Mo : compacte)
	tst.w	mem4
	beq.s	.s14
	move.l	a1,a2
	add.l	lect_entete+4,a2
.s14:	bsr	son_paquet_lu
	endif
	ifd	DUMP			; (test : -DDUMP : le paquet lu, dans <nom>.DMP sur C:)
	bsr	paquet_dump
	endif
	move.l	lect_pk,a0		; place 0 : nuages du mode Performance (beast.s)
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

; Format compact -> etendu (pack.py) : a1 = paquet decompresse (format compact), d1.w = nombre
; de fichiers (le dernier : la table gen_<nom>). La table est d'abord mise a sa place etendue,
; puis les donnees entre les trous, du dernier au premier (vers le haut : copie descendante).
; Le contenu des trous est laisse tel quel (les versions y sont recalculees : gen_morceau).
etendre:
	movem.l	d0-d7/a0/a2-a3,-(sp)
	moveq	#0,d2
	move.w	d1,d2
	lsl.l	#2,d2
	move.l	12-4(a1,d2.l),d3	; d3 = debut de la table, etendu
	add.l	d2,d2
	move.l	12-4(a1,d2.l),d4	; d4 = debut de la table, compact
	move.l	lect_entete+4,d0	; (taille compacte)
	sub.l	d4,d0
	lea	(a1,d4.l),a0
	lea	(a1,d3.l),a2
	bsr.s	copie_haut
	move.l	d3,d5
	sub.l	d4,d5			; d5 = octets des trous avant la position courante
	lea	(a1,d3.l),a3		; table : blocs, puis trous
	move.l	(a3)+,d0
	mulu.l	#24,d0
	add.l	d0,a3
	move.l	(a3)+,d6		; d6 = nombre de trous
	move.l	d6,d0
	lsl.l	#4,d0
	add.l	d0,a3			; (apres le dernier)
	move.l	d3,d7			; d7 = fin (etendue) de la partie a deplacer
	bra.s	.tf
.t:	lea	-16(a3),a3
	move.l	8(a3),d2		; trou k = debut + k x pas, k = nombre - 1 .. 0
	subq.l	#1,d2
	move.l	d2,d4
	mulu.l	12(a3),d4
	add.l	(a3),d4			; d4 = debut du trou k
.k:	move.l	d4,d0
	add.l	4(a3),d0		; donnees apres le trou : jusqu'a d7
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
	tst.l	d5			; (tous les trous retrouves)
	bne	paquet_erreur
	movem.l	(sp)+,d0-d7/a0/a2-a3
	rts

; Copie de d0.l octets (pair) de a0 vers a2 > a0, par la fin (zones qui se recouvrent).
; Detruit d0/a0/a2.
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

; 4 Mo : a3 = table gen_<nom> ; retouches des en-tetes (positions dans le format compact)
retoucher:
	movem.l	d0-d1/a1/a3,-(sp)
	move.l	lect_dest,a1
	move.l	(a3)+,d0		; (blocs)
	mulu.l	#24,d0
	add.l	d0,a3
	move.l	(a3)+,d0		; (trous)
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

; Versions decalees (tools-py/decalages.py) : blocs a partir de gen_ptr (gen_n restants),
; version gen_v, ligne gen_l, depuis la version 0 de chaque bloc (adresses : lect_dest + debut).
; Bloc (24 octets) : long debut, mots lignes, groupes n, mots par groupe W, versions, pas, sens
; (0 droite, 1 gauche), longs ecart entre lignes R, entre versions Vs. d6.l = mots a produire au
; moins (lignes entieres). Z = 1 si tout est fait.
gen_morceau:
	movem.l	d0-d7/a0-a2/a5-a6,-(sp)
.bloc:	tst.l	gen_n
	beq	.fait
	move.l	gen_ptr,a6
	move.l	lect_dest,a5
	add.l	(a6),a5			; version 0, ligne 0
.ligne:	moveq	#0,d0
	move.w	gen_l,d0
	mulu.l	16(a6),d0
	lea	(a5,d0.l),a0		; source : version 0, ligne gen_l
	moveq	#0,d0
	move.w	gen_v,d0
	mulu.l	20(a6),d0
	lea	(a0,d0.l),a1		; destination : version gen_v
	move.w	gen_v,d7
	mulu	12(a6),d7		; d7 = decalage (pixels)
	move.w	6(a6),d5		; n
	move.w	8(a6),d4		; W
	move.w	d4,d2
	add.w	d2,d2			; d2 = octets par groupe
	tst.w	14(a6)
	bne.s	.gauche
	move.w	d4,d3			; droite : groupe 0 (rien a sa gauche)
	subq.w	#1,d3
.g0:	moveq	#0,d0
	move.w	(a0)+,d0
	lsr.l	d7,d0
	move.w	d0,(a1)+
	dbra	d3,.g0
	move.w	d5,d3			; groupes suivants : (mot du groupe d'avant : mot) >> s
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
	move.w	d5,d3			; gauche : (mot : mot du groupe suivant) << s, poids fort ;
	subq.w	#1,d3			;  le dernier groupe est garde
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
.lfin:	mulu	d4,d5			; mots de la ligne
	sub.l	d5,d6
	addq.w	#1,gen_l		; ligne suivante, puis version suivante, puis bloc suivant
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
	moveq	#1,d0			; (Z = 0 : pas fini)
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
	move.l	lect_dest,a0		; Fwrite(taille etendue ; 4 Mo : compacte)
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

; Fichier absent ou incomplet : on quitte avec un message (pile de main retrouvee par
; paquet_pile, notee au debut de main).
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
pk_msg:		dc.b	13,10,"Fichier de donnees illisible : "
pk_msg_nom:	ds.b	16
pk_msg_fin:	dc.b	" (make, puis emu/hd/)",13,10,0
	ds.b	32
	even
	section	bss
tampon:		ds.l	1
pk_courant:	ds.l	1		; paquet a la place 0 du tampon
pk_attract:	ds.l	1		; paquet a la place apres la plaine
lect_pk:	ds.l	1
lect_dest:	ds.l	1
lect_pos:	ds.l	1		; lecture : ou lire ; decompression : le flux
lect_sortie:	ds.l	1		; decompression : la sortie
lect_entete:	ds.l	3		; "LZB1", taille decompressee, ecart
gen_ptr:	ds.l	1		; versions decalees : bloc courant
gen_n:		ds.l	1		;  blocs restants
gen_v:		ds.w	1		;  version (1..), ligne
gen_l:		ds.w	1
lect_f:		ds.w	1
lect_actif:	ds.w	1
mem4:		ds.w	1		; 1 : version 4 Mo (format compact, decalage au dessin)
paquet_pile:	ds.l	1
	section	text
