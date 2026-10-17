; rastest.s - tests des effets "raster" du Videl sur un vrai Falcon (outil de test, pas le jeu ;
; Hatari ne les rend pas : docs/experience-copper.md). docs/tests-materiel.md, section R.
;
; Touches 1 a 6 (rangee des chiffres, sans majuscule, ou pave numerique) : test ; Echap :
; sortie. Le numero du test est affiche en haut a gauche (autant
; de petits carres blancs). Interruption Timer B du MFP en mode comptage d'evenements (une par
; ligne affichee ; en VGA, compte double), relancee a chaque VBL.
;  1 palette par bande : couleur 1 changee toutes les 25 lignes (8 bandes) ; moitie gauche en
;    couleur 1, moitie droite en couleur 2 (temoin, jamais changee).
;  2 palette par ligne : couleur 1 changee a chaque ligne (degrade de 200 teintes, le ciel de
;    l'Amiga fait par le copper) ; meme ecran.
;  3 16 couleurs par ligne : couleurs 1 a 16 changees a chaque ligne ; 16 bandes verticales de ces
;    couleurs. Si l'ecriture deborde sur la ligne affichee, les bandes de droite (ecrites en
;    dernier) changent plus bas que celles de gauche.
;  4 adresse par bande : image de 640 px (VWRAP), 8 bandes, chacune a sa vitesse ; bande 0 par
;    l'adresse de base (a la VBL : marche partout), bandes 1-7 par le compteur video ($ff8205-09)
;    reecrit par le Timer B. Pas de 16 px (adresse seulement).
;  5 comme 4 avec le defilement fin ($ff8264) par bande : mouvement au pixel.
;  6 temoin : toute l'image defile au pixel (adresse de base + defilement fin a la VBL).
; Touche C : compensation (ligne blanche sous le numero) : VWRAP diminue d'un groupe (8 mots)
; quand le defilement fin n'est pas nul (Hatari : sinon l'image part en biais ; vrai Videl ?).
; Tests 1-3 : barre en bas = temps processeur laisse libre (longueur totale = sans interruption).

	ifnd	TEST_DEPART		; -DTEST_DEPART=n : test affiche au lancement (captures)
TEST_DEPART	equ	1
	endc
	ifnd	COMPENSE		; -DCOMPENSE=1 : compensation active au lancement (touche C)
COMPENSE	equ	0
	endc
VSETMODE_MODE	equ	$23		; 8 bits, 320 x 200 (comme le jeu)
SCR_SIZE	equ	320*200

IERA		equ	$fffffa07
ISRA		equ	$fffffa0f
IMRA		equ	$fffffa13
TBCR		equ	$fffffa1b
TBDR		equ	$fffffa21
VEC_TIMERB	equ	$120
VEC_VBL		equ	$70
PALETTE		equ	$ffff9800
VWRAP		equ	$ffff8210
HSCROLL		equ	$ffff8264
LARGE		equ	640		; image des tests 4-6 : 640 px, 640 octets par ligne
H_BANDE		equ	25
NB_BANDES	equ	8
BARRE_Y		equ	192		; barre du temps libre : lignes 192-199

	include	"falcon.i"

main:
	tst.w	machine_tt
	beq.s	.falcon
	move.l	#t_tt,exit_msg
	rts
.falcon:
	move.l	a6,ecran
	move.l	#LARGE*200,d0		; image large des tests 4-6 (ST-RAM : lue par le Videl)
	bsr	alloc_stram
	bne.s	.ok
	move.l	#t_memoire,exit_msg
	rts
.ok:	move.l	d0,large
	moveq	#1,d0			; en VGA, le Timer B compte deux fois plus de lignes
	tst.w	moniteur_vga
	beq.s	.r
	moveq	#2,d0
.r:	move.w	d0,facteur
	lea	PALETTE,a0		; etat a rendre
	lea	pal_sauve,a1
	move.w	#255,d0
.ps:	move.l	(a0)+,(a1)+
	dbra	d0,.ps
	move.w	VWRAP,old_vwrap
	move.w	HSCROLL,old_hscroll
	move.l	VEC_TIMERB.w,old_timerb
	move.l	VEC_VBL.w,old_vbl
	move.b	TBCR.w,old_tbcr
	move.b	IERA.w,old_iera
	move.b	IMRA.w,old_imra
	bsr	tables
	bsr	motif_large
	move.w	#$2700,sr
	clr.b	TBCR.w
	move.l	#tb_rien,VEC_TIMERB.w
	move.l	#vbl,VEC_VBL.w
	bset	#0,IERA.w
	bset	#0,IMRA.w
	move.w	#$2300,sr
	clr.w	test			; reference du temps libre : sans Timer B, 25 images
	bsr	preparer
	moveq	#25,d7
.ref:	bsr	compter_image
	cmp.l	reference,d0
	bls.s	.rn
	move.l	d0,reference
.rn:	subq.w	#1,d7
	bne.s	.ref
	move.w	#TEST_DEPART,test
	if	COMPENSE
	st	compense
	endif
	bsr	preparer
.boucle:
	bsr	compter_image
	bsr	barre
	bsr	key_pressed
	beq.s	.boucle
	bsr	wait_key		; code de touche (bits 16-23 : independant du clavier
	swap	d0			;  AZERTY/QWERTY)
	and.w	#$ff,d0
	cmp.w	#1,d0			; Echap
	beq.s	.fin
	cmp.w	#$2e,d0			; C : compensation du defilement fin (tests 5-6)
	bne.s	.c
	not.w	compense
	bsr	preparer
	bra.s	.boucle
.c:
	lea	touches_test,a0		; rangee des chiffres 1-6, puis pave numerique 1-6
	moveq	#12-1,d1
.t:	cmp.b	(a0,d1.w),d0
	dbeq	d1,.t
	bne.s	.boucle
	cmp.w	#6,d1
	blo.s	.n
	subq.w	#6,d1
.n:	addq.w	#1,d1
	move.w	d1,test
	bsr	preparer
	bra.s	.boucle
.fin:	move.w	#$2700,sr
	clr.b	TBCR.w
	move.b	old_iera,IERA.w
	move.b	old_imra,IMRA.w
	move.b	old_tbcr,TBCR.w
	move.l	old_timerb,VEC_TIMERB.w
	move.l	old_vbl,VEC_VBL.w
	move.w	old_vwrap,VWRAP
	move.w	old_hscroll,HSCROLL
	move.w	#$2300,sr
	lea	pal_sauve,a0
	lea	PALETTE,a1
	move.w	#255,d0
.pr:	move.l	(a0)+,(a1)+
	dbra	d0,.pr
	rts

; Compter les tours de boucle jusqu'a la VBL suivante -> d0.l (temps libre de l'image)
compter_image:
	move.w	trame,d1
.s:	cmp.w	trame,d1		; d'une VBL a la suivante : une image entiere
	beq.s	.s
	move.w	trame,d1
	moveq	#0,d0
.c:	addq.l	#1,d0
	cmp.w	trame,d1
	beq.s	.c
	move.l	d0,libre
	rts

; ---- mise en place d'un test (test) ----
preparer:
	move.w	#$2700,sr
	clr.b	TBCR.w
	move.w	test,d0
	move.l	.vbl(pc,d0.w*4),vbl_test
	move.l	.tb(pc,d0.w*4),VEC_TIMERB.w
	move.w	#$2300,sr
	bsr	vsync			; (la VBL du test a eu lieu)
	move.w	test,d0
	move.l	.ecr(pc,d0.w*4),a0
	jsr	(a0)
	rts
.vbl:	dc.l	v_rien,v_bande,v_ligne,v_seize,v_adr,v_fin,v_temoin
.tb:	dc.l	tb_rien,tb_bande,tb_ligne,tb_seize,tb_adr,tb_fin,tb_rien
.ecr:	dc.l	e_moities,e_moities,e_moities,e_seize,e_large,e_large,e_large

; ecran 320 : moitie gauche couleur 1 (plan 0), moitie droite couleur 2 (plan 1)
e_moities:
	bsr	ecran_normal
	move.l	ecran,a0
	move.w	#200-1,d1
.l:	moveq	#0,d0			; groupe
.g:	moveq	#-1,d3
	moveq	#0,d4
	cmp.w	#10,d0
	blo.s	.p
	moveq	#0,d3
	moveq	#-1,d4
.p:	move.w	d3,(a0)+
	move.w	d4,(a0)+
	rept	6
	clr.w	(a0)+
	endr
	addq.w	#1,d0
	cmp.w	#20,d0
	bne.s	.g
	dbra	d1,.l
	move.l	ecran,a0
	bra	numero

; ecran 320 : 16 bandes verticales de 16 px, couleurs 1 a 16 (groupes 2 a 17)
e_seize:
	bsr	ecran_normal
	move.l	ecran,a0
	move.w	#200-1,d1
.l:	moveq	#0,d0
.g:	moveq	#0,d2			; couleur du groupe
	cmp.w	#2,d0
	blo.s	.c
	cmp.w	#18,d0
	bhs.s	.c
	move.w	d0,d2
	subq.w	#1,d2
.c:	moveq	#0,d3			; plan
.p:	moveq	#0,d4
	btst	d3,d2
	beq.s	.w
	moveq	#-1,d4
.w:	move.w	d4,(a0)+
	addq.w	#1,d3
	cmp.w	#8,d3
	bne.s	.p
	addq.w	#1,d0
	cmp.w	#20,d0
	bne.s	.g
	dbra	d1,.l
	move.l	ecran,a0
	bra	numero

; image large (tests 4-6)
e_large:
	move.w	#LARGE/2,VWRAP		; ligne en memoire : 640 octets
	move.l	large,a0
	bra	numero

; ecran 320 normal : adresse de base, VWRAP, defilement fin
ecran_normal:
	move.w	#$2700,sr
	move.w	#320/2,VWRAP
	clr.w	HSCROLL
	move.l	ecran,d0
	bsr	base_video
	move.w	#$2300,sr
	rts

; d0.l = adresse -> registres de base (haut, moyen, puis bas ; en VGA : vga_marge avant)
base_video:
	sub.l	vga_marge,d0
	swap	d0
	move.b	d0,$ffff8201.w
	rol.l	#8,d0
	move.b	d0,$ffff8203.w
	rol.l	#8,d0
	move.b	d0,$ffff820d.w
	rts

; a0 = image (sa largeur : VWRAP) : numero du test (petits carres blancs, couleur 255) en haut a
; gauche, palette de base (pal_normale)
numero:
	move.w	VWRAP,d2
	add.w	d2,d2			; octets par ligne
	move.l	a0,a1			; lignes 2 a 5, a partir du groupe 1
	move.w	d2,d0
	add.w	d0,d0
	add.w	d0,a1
	lea	16(a1),a1
	moveq	#4-1,d1
.y:	move.l	a1,a2
	move.w	test,d3
	subq.w	#1,d3
	bmi.s	.n
.c:	moveq	#8-1,d0			; un carre : 8 px de couleur 255, 8 de noir
.p:	move.w	#$ff00,(a2)+
	dbra	d0,.p
	dbra	d3,.c
.n:	add.w	d2,a1
	dbra	d1,.y
	tst.w	compense		; compensation (touche C) : une ligne blanche dessous
	beq.s	.pal
	add.w	d2,a1
	moveq	#8*6-1,d0
.cl:	move.w	#$ffff,(a1)+
	dbra	d0,.cl
.pal:
	lea	PALETTE,a1
	lea	pal_normale,a0
	move.w	#255,d0
.pl:	move.l	(a0)+,(a1)+
	dbra	d0,.pl
	rts

; Barre du temps libre (tests 1-3) : lignes BARRE_Y a 199 de l'ecran 320, 288 px = reference
barre:
	move.w	test,d0
	beq.s	.f
	cmp.w	#3,d0
	bhi.s	.f
	move.l	libre,d0
	mulu.l	#288,d0
	move.l	reference,d1
	beq.s	.f
	divu.l	d1,d0
	cmp.l	#288,d0
	bls.s	.b
	move.l	#288,d0
.b:	move.l	ecran,a0
	add.l	#BARRE_Y*320+16,a0
	moveq	#200-BARRE_Y-1,d3
.y:	move.l	a0,a1
	move.w	d0,d1			; pixels restants
	moveq	#18-1,d2
.g:	moveq	#0,d4			; masque du groupe
	cmp.w	#16,d1
	blo.s	.part
	moveq	#-1,d4
	sub.w	#16,d1
	bra.s	.w
.part:	tst.w	d1
	beq.s	.w
	moveq	#-1,d4			; d1 pixels a gauche
	lsr.w	d1,d4
	not.w	d4
	moveq	#0,d1
.w:	rept	8
	move.w	d4,(a1)+
	endr
	dbra	d2,.g
	lea	320(a0),a0
	dbra	d3,.y
.f:	rts

; ---- interruptions ----
vbl:
	addq.w	#1,trame
	movem.l	d0-d3/a0,-(sp)
	move.l	vbl_test,a0
	jsr	(a0)
	movem.l	(sp)+,d0-d3/a0
	move.l	old_vbl,-(sp)		; puis la VBL du systeme
	rts

; d0.w = lignes -> Timer B relance (mode comptage d'evenements)
relancer:
	clr.b	TBCR.w
	mulu	facteur,d0
	move.b	d0,TBDR.w
	move.b	#8,TBCR.w
	rts

v_rien:
	clr.b	TBCR.w
	rts
tb_rien:
	bclr	#0,ISRA.w
	rte

v_bande:
	move.l	coul_bandes,PALETTE+4
	move.l	#coul_bandes+4,tb_ptr
	moveq	#H_BANDE,d0
	bra.s	relancer
tb_bande:
	move.l	a0,-(sp)
	move.l	tb_ptr,a0
	move.l	(a0)+,PALETTE+4
	move.l	a0,tb_ptr
	move.l	(sp)+,a0
	bclr	#0,ISRA.w
	rte

v_ligne:
	move.l	coul_lignes,PALETTE+4
	move.l	#coul_lignes+4,tb_ptr
	moveq	#1,d0
	bra.s	relancer
tb_ligne:
	move.l	a0,-(sp)
	move.l	tb_ptr,a0
	move.l	(a0)+,PALETTE+4
	move.l	a0,tb_ptr
	move.l	(sp)+,a0
	bclr	#0,ISRA.w
	rte

v_seize:
	lea	coul_seize,a0
	movem.l	(a0)+,d0-d3		; (VBL : 4 registres sauves seulement)
	movem.l	d0-d3,PALETTE+4
	movem.l	(a0)+,d0-d3
	movem.l	d0-d3,PALETTE+4+16
	movem.l	(a0)+,d0-d3
	movem.l	d0-d3,PALETTE+4+32
	movem.l	(a0)+,d0-d3
	movem.l	d0-d3,PALETTE+4+48
	move.l	a0,tb_ptr
	moveq	#1,d0
	bra	relancer
tb_seize:
	movem.l	d0-d7/a0,-(sp)
	move.l	tb_ptr,a0
	movem.l	(a0)+,d0-d7
	movem.l	d0-d7,PALETTE+4
	movem.l	(a0)+,d0-d7
	movem.l	d0-d7,PALETTE+4+32
	move.l	a0,tb_ptr
	movem.l	(sp)+,d0-d7/a0
	bclr	#0,ISRA.w
	rte

; tests 4-5 : decalage de la bande b = (b + 1) x trame px (modulo 320) ; test 4 : arrondi a 16 px
v_adr:
	moveq	#0,d3			; sans defilement fin
	bra.s	v_bandes
v_fin:
	moveq	#1,d3
v_bandes:
	lea	adresses,a0
	moveq	#0,d2			; bande
.b:	move.w	d2,d0			; px = (bande + 1) x trame mod 320
	addq.w	#1,d0
	mulu	trame,d0
	divu	#320,d0
	swap	d0
	and.l	#$ffff,d0
	moveq	#15,d1			; defilement fin (test 5)
	and.w	d0,d1
	tst.w	d3
	bne.s	.f
	moveq	#0,d1
.f:	and.w	#$fff0,d0		; groupes de 16 px = 16 octets (8 bits)
	add.l	large,d0
	move.l	d0,(a0)+		; (debut de la bande : ajoute plus bas)
	move.w	d1,(a0)+
	bsr	vwrap_pour
	move.w	d1,(a0)+
	addq.w	#1,d2
	cmp.w	#NB_BANDES,d2
	bne.s	.b
	lea	adresses,a0		; + debut de chaque bande (bande x H_BANDE lignes)
	moveq	#0,d0
	moveq	#NB_BANDES-1,d2
.d:	add.l	d0,(a0)
	addq.l	#8,a0
	add.l	#H_BANDE*LARGE,d0
	dbra	d2,.d
	move.l	-8(a0),(a0)+		; sentinelle (interruption apres la derniere ligne)
	move.l	-8(a0),(a0)+
	lea	adresses,a0		; bande 0 : adresse de base, defilement fin, largeur
	move.l	(a0)+,d0
	bsr	base_video
	move.w	(a0)+,HSCROLL
	move.w	(a0)+,VWRAP
	move.l	a0,tb_ptr
	moveq	#H_BANDE,d0
	bra	relancer

; d1.w = defilement fin -> d1.w = VWRAP de l'image large (compense : un groupe de 16 px de moins
; si le defilement fin n'est pas nul, le Videl lisant alors un groupe de plus par ligne)
vwrap_pour:
	tst.w	d1
	beq.s	.n
	tst.w	compense
	beq.s	.n
	move.w	#LARGE/2-8,d1
	rts
.n:	move.w	#LARGE/2,d1
	rts

tb_adr:
tb_fin:
	movem.l	d0/a0,-(sp)
	move.l	tb_ptr,a0
	move.l	(a0)+,d0
	swap	d0			; compteur video : haut, moyen, bas
	move.b	d0,$ffff8205.w
	rol.l	#8,d0
	move.b	d0,$ffff8207.w
	rol.l	#8,d0
	move.b	d0,$ffff8209.w
	move.w	(a0)+,HSCROLL
	move.w	(a0)+,VWRAP
	move.l	a0,tb_ptr
	movem.l	(sp)+,d0/a0
	bclr	#0,ISRA.w
	rte

; test 6 : toute l'image a trame px (modulo 320), au pixel, a la VBL
v_temoin:
	clr.b	TBCR.w
	moveq	#0,d0
	move.w	trame,d0
	divu	#320,d0
	swap	d0
	move.w	d0,d1
	and.w	#15,d1
	move.w	d1,HSCROLL
	move.w	d0,d2
	bsr	vwrap_pour
	move.w	d1,VWRAP
	moveq	#0,d0
	move.w	d2,d0
	and.w	#$fff0,d0
	add.l	large,d0
	bra	base_video

; ---- donnees des tests ----

; tables de couleurs (format Videl : R en bits 31-26, V en 23-18, B en 7-2)
tables:
	lea	coul_lignes,a0		; test 2 : degrade bleu -> rouge -> jaune sur 200 lignes
	moveq	#0,d1			; t (ligne)
.l:	move.w	d1,d0			; rouge = 63 t / 199 ; bleu = 63 - rouge
	mulu	#63,d0
	divu	#199,d0
	moveq	#0,d2
	move.w	d0,d2
	ror.l	#6,d2			; rouge en bits 31-26
	moveq	#63,d3
	sub.w	d0,d3
	lsl.w	#2,d3			; bleu en bits 7-2
	or.w	d3,d2
	move.w	d1,d0			; vert = 63 (t - 100) / 99 au-dela de la ligne 100
	sub.w	#100,d0
	bpl.s	.v
	moveq	#0,d0
.v:	mulu	#63,d0
	divu	#99,d0
	moveq	#0,d3
	move.w	d0,d3
	swap	d3
	lsl.l	#2,d3			; vert en bits 23-18
	or.l	d3,d2
	move.l	d2,(a0)+
	addq.w	#1,d1
	cmp.w	#200,d1
	bne.s	.l
	move.l	-4(a0),(a0)+		; (sentinelle)
	lea	coul_seize,a0		; test 3 : 16 couleurs x 201 lignes : couleur k de la ligne
	moveq	#0,d1			;  y = gris (y + 12 k) mod 64
.s:	moveq	#0,d3
.k:	move.w	d3,d0
	mulu	#12,d0
	add.w	d1,d0
	and.w	#63,d0
	lsl.w	#2,d0
	moveq	#0,d2
	move.b	d0,d2			; B
	move.l	d2,d4
	swap	d4			; V (bits 23-18)
	or.l	d4,d2
	lsl.l	#8,d4			; R (bits 31-26)
	or.l	d4,d2
	move.l	d2,(a0)+
	addq.w	#1,d3
	cmp.w	#16,d3
	bne.s	.k
	addq.w	#1,d1
	cmp.w	#201,d1
	bne.s	.s
	rts

; image large : bandes verticales de 16 px, couleurs 1 a 16 (motif de 256 px), repere blanc
; (couleur 255, 2 px) au debut de chaque groupe de 64 px ; lignes de BARRE_Y a la fin : noires
motif_large:
	move.l	large,a0
	move.w	#200-1,d1
.l:	moveq	#0,d0			; groupe 0..39
.g:	move.w	d0,d2
	and.w	#15,d2
	addq.w	#1,d2			; couleur
	moveq	#0,d5
	move.w	d0,d4
	and.w	#3,d4
	bne.s	.c
	move.w	#$c000,d5		; repere
.c:	moveq	#0,d3
.p:	moveq	#0,d4
	btst	d3,d2
	beq.s	.w
	moveq	#-1,d4
.w:	or.w	d5,d4
	move.w	d4,(a0)+
	addq.w	#1,d3
	cmp.w	#8,d3
	bne.s	.p
	addq.w	#1,d0
	cmp.w	#LARGE/16,d0
	bne.s	.g
	dbra	d1,.l
	rts

	section	data
; palette de base : 0 noir, 1 rouge, 2 magenta (temoin), 1-16 arc-en-ciel (tests 3-6), 255 blanc
pal_normale:
	dc.l	$00000000,$fc000000,$fc0000fc,$fcfc0000,$80fc0000,$00fc0000,$00fc0080,$00fc00fc
	dc.l	$0080fc00,$000000fc,$800000fc,$fc0000fc,$fc000080,$fc800000,$80800080,$c0c000c0
	dc.l	$40400040
	dcb.l	255-17,$00000000
	dc.l	$fcfc00fc
touches_test:	dc.b	$02,$03,$04,$05,$06,$07,$6d,$6e,$6f,$6a,$6b,$6c	; 1-6, pave 1-6
coul_bandes:	dc.l	$fc000000,$fc800000,$fcfc0000,$00fc0000	; rouge, orange, jaune, vert
		dc.l	$00fc00fc,$000000fc,$fcfc00fc,$80800080	; cyan, bleu, blanc, gris
		dc.l	$80800080
t_tt:		dc.b	"RASTEST : Falcon seulement",13,10,0
t_memoire:	dc.b	"RASTEST : pas assez de memoire",13,10,0
	even

	section	bss
ecran:		ds.l	1
large:		ds.l	1
vbl_test:	ds.l	1
tb_ptr:		ds.l	1
libre:		ds.l	1		; tours de boucle de la derniere image
reference:	ds.l	1		; idem sans Timer B (le plus grand)
adresses:	ds.b	8*(NB_BANDES+1)	; par bande : adresse, defilement fin, VWRAP
coul_lignes:	ds.l	201
coul_seize:	ds.l	16*201
pal_sauve:	ds.l	256
old_timerb:	ds.l	1
old_vbl:	ds.l	1
trame:		ds.w	1
test:		ds.w	1
compense:	ds.w	1		; 1 : VWRAP compense quand le defilement fin n'est pas nul
facteur:	ds.w	1
old_vwrap:	ds.w	1
old_hscroll:	ds.w	1
old_tbcr:	ds.b	1
old_iera:	ds.b	1
old_imra:	ds.b	1
	even
