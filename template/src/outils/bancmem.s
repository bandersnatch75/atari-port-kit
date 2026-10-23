; bancmem.s - banc de mesure de la memoire et de l'affichage (outil de test pour une vraie
; machine, en particulier un Falcon avec CT60 ; pas utilise par le jeu). docs/tests-materiel.md.
;
; Mesure, en ecran 8 bits puis en ecran 16 bits (le Videl lit alors deux fois plus d'octets en
; ST-RAM) : vitesse de calcul, debit d'ecriture et de lecture en ST-RAM et en memoire rapide
; (FastRAM d'une CT60, TT-RAM ; Mxalloc mode 1), cout d'une copie d'image vers la ST-RAM (fenetre
; 288 x 200 en 8 bits comme le jeu, ecran 8 bits, ecran 16 bits), cout de la conversion chunky ->
; plans 8 bits de la fenetre (c2p8.i, genere par tools-py/c2p_gen.py), verifiee sur une ligne.
; Chaque mesure repete l'operation pendant au moins DUREE ticks du compteur a 200 Hz ($4ba).
; Resultats : a l'ecran apres la sortie (une touche pour revenir au bureau) et dans MESURES.TXT.

VSETMODE_MODE	equ	$23		; 8 bits, 320 x 200, RGB/TV (converti pour le VGA par falcon.i)
SCR_SIZE	equ	320*200*2	; (ecran alloue : assez pour le mode 16 bits)
_HZ_200		equ	$4ba
DUREE		equ	80		; ticks de 200 Hz par mesure (0,4 s)
ZONE		equ	2*128000	; zones de test : ST-RAM et memoire rapide (source, destination)
FEN		equ	288*200		; fenetre du jeu en chunky (un octet par pixel)
; unites des resultats
U_KOS		equ	0		; Ko/s (operation = 1 Ko)
U_MS		equ	1		; ms par operation
U_MIPS		equ	2		; millions d'instructions par seconde (operation = 4000 instructions)

	include	"falcon.i"

main:
	move.w	#1,sortie_attente
	move.l	a6,ecran
	lea	texte,a0
	tst.w	machine_tt
	beq.s	.falcon
	lea	t_tt,a1
	bsr	ecrire
	bra	.fin
.falcon:
	move.l	#ZONE,d0		; zone en ST-RAM
	bsr	alloc_stram
	beq	.mem
	move.l	d0,z_st
	add.l	#ZONE/2,d0
	move.l	d0,z_st2
	move.w	#1,-(sp)		; zone en memoire rapide (Mxalloc mode 1 : 0 s'il n'y en a pas)
	move.l	#ZONE+256,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	beq.s	.sans
	add.l	#255,d0
	and.l	#-256,d0
	move.l	d0,z_rap
	add.l	#ZONE/2,d0
	move.l	d0,z_rap2
.sans:
	lea	texte,a0		; (a0 detruit par Mxalloc : le TOS 4.04 d'un vrai Falcon y laisse une
					;  adresse de la ROM -> erreur de bus en ecrivant le texte, 2026-10-24)
	lea	t_titre,a1		; en-tete : processeur, memoire rapide, moniteur
	bsr	ecrire
	moveq	#0,d0
	move.w	type_cpu,d0
	add.l	#68000,d0
	bsr	ecrire_nombre
	lea	t_rapide,a1
	tst.l	z_rap
	bne.s	.r
	lea	t_pas_rapide,a1
.r:	bsr	ecrire
	lea	t_rgb,a1
	tst.w	moniteur_vga
	beq.s	.m
	lea	t_vga,a1
.m:	bsr	ecrire
	move.l	a0,txt
	bsr	remplir_chunky
	bsr	verifier_c2p
	move.l	txt,a0
	lea	t_c2p_ok,a1
	tst.w	d0
	beq.s	.v
	lea	t_c2p_err,a1
.v:	bsr	ecrire
	lea	t_8bits,a1		; ecran 8 bits (le mode du jeu)
	bsr	ecrire
	move.l	a0,txt
	lea	tests,a3
	bsr	serie
	move.w	#$24,d0			; ecran 16 bits (true color)
	bsr	mode_ecran
	move.w	d0,-(sp)		; (mode, pour mode_pal)
	move.w	d0,-(sp)		; VsetScreen(-1, -1, 3, mode)
	move.w	#3,-(sp)
	move.l	#-1,-(sp)
	move.l	#-1,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	move.w	(sp)+,d0		; VsetMode : le bit PAL (falcon.i)
	bsr	mode_pal
	move.l	txt,a0
	lea	t_16bits,a1
	bsr	ecrire
	move.l	a0,txt
	lea	tests_16,a3
	bsr	serie
	move.l	txt,a0
	bra.s	.fin
.mem:	lea	texte,a0		; (a0 detruit par Mxalloc)
	lea	t_memoire,a1
	bsr	ecrire
.fin:	clr.b	(a0)
	move.l	#texte,exit_msg
	bsr	fichier
	rts

; a3 = table de mesures (libelle, routine, source, destination, unite, memoire rapide exigee ;
; libelle 0 = fin) : les mesurer et ecrire les resultats a txt
serie:
.t:	move.l	(a3)+,d0
	beq	.f
	move.l	d0,a1
	move.l	(a3)+,a4
	move.l	(a3)+,a2		; (adresses des variables de zone)
	move.l	(a2),m_src
	move.l	(a3)+,a2
	move.l	(a2),m_dst
	move.w	(a3)+,d5		; unite
	move.w	(a3)+,d4		; memoire rapide exigee
	move.l	txt,a0
	bsr	ecrire
	tst.w	d4
	beq.s	.mes
	tst.l	z_rap
	bne.s	.mes
	lea	t_absent,a1
	bsr	ecrire
	bra.s	.s
.mes:	move.l	a0,txt
	movem.l	d5/a3,-(sp)
	bsr	mesurer
	movem.l	(sp)+,d5/a3
	move.l	txt,a0
	move.l	m_nombre,d0
	move.l	m_ticks,d1
	cmp.w	#U_MS,d5
	beq.s	.ms
	cmp.w	#U_MIPS,d5
	beq.s	.mips
	mulu.l	#200,d0			; Ko/s = nombre x 200 / ticks
	divu.l	d1,d0
	bsr	ecrire_nombre
	lea	t_kos,a1
	bra.s	.u
.ms:	move.l	d1,d2			; dixiemes de ms = ticks x 50 / nombre
	mulu.l	#50,d2
	divu.l	d0,d2
	move.l	d2,d0
	bsr	ecrire_dixiemes
	lea	t_ms,a1
	bra.s	.u
.mips:	lsl.l	#3,d0			; dixiemes de MIPS = nombre x 8 / ticks
	divu.l	d1,d0
	bsr	ecrire_dixiemes
	lea	t_mips,a1
.u:	bsr	ecrire
.s:	move.l	a0,txt
	bra	.t
.f:	rts

; a4 = routine : la repeter pendant au moins DUREE ticks -> m_nombre, m_ticks. La routine peut
; modifier tous les registres.
mesurer:
	move.l	a4,m_routine
	clr.l	m_nombre
	clr.l	m_ofs
	move.l	_HZ_200.w,d0
.s:	cmp.l	_HZ_200.w,d0		; debut d'un tick
	beq.s	.s
	move.l	_HZ_200.w,m_debut
.b:	move.l	m_routine,a4
	jsr	(a4)
	addq.l	#1,m_nombre
	move.l	_HZ_200.w,d0
	sub.l	m_debut,d0
	cmp.l	#DUREE,d0
	blo.s	.b
	move.l	d0,m_ticks
	rts

; ---- operations mesurees (m_src, m_dst) ----

; 1000 tours de 4 instructions de calcul (registres seulement)
op_calcul:
	move.w	#1000-1,d0
.l:	add.l	d1,d2
	eor.l	d2,d3
	lsl.l	#1,d4
	dbra	d0,.l
	rts

; 1 Ko ecrit (m_dst, 64 Ko parcourus)
op_ecrire:
	bsr.s	adr_zone
	moveq	#0,d1
	moveq	#1024/32-1,d0
.l:	move.l	d1,(a0)+
	move.l	d1,(a0)+
	move.l	d1,(a0)+
	move.l	d1,(a0)+
	move.l	d1,(a0)+
	move.l	d1,(a0)+
	move.l	d1,(a0)+
	move.l	d1,(a0)+
	dbra	d0,.l
	rts
adr_zone:				; a0 = m_dst + (m_ofs mod 64 Ko), m_ofs + 1 Ko
	move.l	m_ofs,d0
	add.l	#1024,m_ofs
	and.l	#$ffff,d0
	move.l	m_dst,a0
	add.l	d0,a0
	rts

; 1 Ko lu (m_dst, 64 Ko parcourus)
op_lire:
	bsr.s	adr_zone
	moveq	#1024/32-1,d0
.l:	move.l	(a0)+,d1
	move.l	(a0)+,d1
	move.l	(a0)+,d1
	move.l	(a0)+,d1
	move.l	(a0)+,d1
	move.l	(a0)+,d1
	move.l	(a0)+,d1
	move.l	(a0)+,d1
	dbra	d0,.l
	rts

; fenetre 288 x 200 d'un ecran 8 bits (x 16 a 303) : m_src -> m_dst (comme fr_vers_st)
op_copie_fen:
	move.l	m_src,a0
	move.l	m_dst,a1
	lea	16(a0),a0
	lea	16(a1),a1
	move.w	#200-1,d0
.l:	rept	8
	movem.l	(a0)+,d1-d7/a2-a3
	movem.l	d1-d7/a2-a3,(a1)
	lea	36(a1),a1
	endr
	lea	32(a0),a0
	lea	32(a1),a1
	dbra	d0,.l
	rts

; ecran 8 bits entier (64000 octets) : m_src -> m_dst
op_copie_8:
	move.w	#64000/32-1,d0
	bra.s	copie32
; ecran 16 bits entier (128000 octets)
op_copie_16:
	move.w	#128000/32-1,d0
copie32:
	move.l	m_src,a0
	move.l	m_dst,a1
.l:	movem.l	(a0)+,d1-d7/a2
	movem.l	d1-d7/a2,(a1)
	lea	32(a1),a1
	dbra	d0,.l
	rts

; fenetre 288 x 200 : chunky (m_src, 57600 octets) -> plans 8 bits (m_dst, x 16 a 303)
op_c2p:
	move.l	m_src,a0
	move.l	m_dst,a1
	lea	16(a1),a1
	move.w	#200,c2p_y
.y:	move.w	#288/32,c2p_x
.x:
	include	"c2p8.i"
	lea	32(a1),a1
	subq.w	#1,c2p_x
	bne	.x
	lea	32(a1),a1
	subq.w	#1,c2p_y
	bne	.y
	rts

; ---- preparation, verification ----

; source chunky : pixel = (x + 3 y) mod 256 (dans z_rap, sinon z_st)
remplir_chunky:
	move.l	z_rap,d0
	bne.s	.a
	move.l	z_st,d0
.a:	move.l	d0,z_chunky
	move.l	d0,a0
	moveq	#0,d1			; y
.y:	move.w	d1,d2
	mulu	#3,d2
	move.w	#288-1,d0
.x:	move.b	d2,(a0)+
	addq.w	#1,d2
	dbra	d0,.x
	addq.w	#1,d1
	cmp.w	#200,d1
	bne.s	.y
	rts

; c2p de la fenetre dans z_st2, compare sur la premiere ligne a une conversion bit par bit ->
; d0.w = 0 si correct
verifier_c2p:
	move.l	z_chunky,m_src
	move.l	z_st2,m_dst
	bsr	op_c2p
	move.l	z_chunky,a0
	move.l	z_st2,a1
	lea	16(a1),a1
	moveq	#288/16-1,d4		; groupes de 16 px
.g:	moveq	#0,d3			; plan
.p:	moveq	#0,d2			; mot attendu
	moveq	#15,d1
.b:	move.b	(a0,d1.w),d0
	btst	d3,d0
	beq.s	.z
	moveq	#15,d0
	sub.w	d1,d0
	bset	d0,d2
.z:	dbra	d1,.b
	cmp.w	(a1)+,d2
	bne.s	.err
	addq.w	#1,d3
	cmp.w	#8,d3
	bne.s	.p
	lea	16(a0),a0
	dbra	d4,.g
	moveq	#0,d0
	rts
.err:	moveq	#1,d0
	rts

; ---- texte ----

; a1 = chaine (0 a la fin) -> a0 (avance a0)
ecrire:
.c:	move.b	(a1)+,(a0)+
	bne.s	.c
	subq.l	#1,a0
	rts

; d0.l -> decimal a a0 (avance a0)
ecrire_nombre:
	movem.l	d0-d1/a1,-(sp)
	lea	.tmp+12,a1
.d:	moveq	#0,d1			; d1 = d0 mod 10, d0 = d0 / 10
	divul.l	#10,d1:d0
	add.b	#'0',d1
	move.b	d1,-(a1)
	tst.l	d0
	bne.s	.d
.c:	move.b	(a1)+,(a0)+
	cmp.l	#.tmp+12,a1
	bne.s	.c
	movem.l	(sp)+,d0-d1/a1
	rts
.tmp:	ds.b	12

; d0.l = dixiemes -> "n,d" a a0
ecrire_dixiemes:
	movem.l	d0-d1,-(sp)
	moveq	#0,d1
	divul.l	#10,d1:d0
	bsr	ecrire_nombre
	move.b	#',',(a0)+
	add.b	#'0',d1
	move.b	d1,(a0)+
	movem.l	(sp)+,d0-d1
	rts

; texte -> MESURES.TXT (dossier courant)
fichier:
	clr.w	-(sp)			; Fcreate(nom, 0)
	pea	t_nom
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.w	d0
	bmi.s	.f
	move.w	d0,d3
	lea	texte,a0		; longueur
	move.l	a0,a1
.l:	tst.b	(a1)+
	bne.s	.l
	sub.l	a0,a1
	subq.l	#1,a1
	pea	texte			; Fwrite(h, longueur, texte)
	move.l	a1,-(sp)
	move.w	d3,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d3,-(sp)		; Fclose(h)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.f:	rts

	section	data
; libelle, routine, source, destination (adresses des variables), unite, memoire rapide exigee
tests:	dc.l	l_calcul,op_calcul,z_st,z_st
	dc.w	U_MIPS,0
tests_16:
	dc.l	l_ecr_st,op_ecrire,z_st,z_st
	dc.w	U_KOS,0
	dc.l	l_lec_st,op_lire,z_st,z_st
	dc.w	U_KOS,0
	dc.l	l_ecr_rap,op_ecrire,z_rap,z_rap
	dc.w	U_KOS,1
	dc.l	l_lec_rap,op_lire,z_rap,z_rap
	dc.w	U_KOS,1
	dc.l	l_fen_st,op_copie_fen,z_st,z_st2
	dc.w	U_MS,0
	dc.l	l_fen_rap,op_copie_fen,z_rap,z_st
	dc.w	U_MS,1
	dc.l	l_e8_rap,op_copie_8,z_rap,z_st
	dc.w	U_MS,1
	dc.l	l_e16_rap,op_copie_16,z_rap,z_st
	dc.w	U_MS,1
	dc.l	l_e16_st,op_copie_16,z_st,z_st2
	dc.w	U_MS,0
	dc.l	l_c2p_st,op_c2p,z_chunky,z_st2
	dc.w	U_MS,0
	dc.l	l_c2p_rap,op_c2p,z_chunky,z_rap2
	dc.w	U_MS,1
	dc.l	0

t_titre:	dc.b	13,10,"BANCMEM - mesures de la memoire et de l'affichage (Falcon)",13,10
		dc.b	"Processeur : ",0
t_rapide:	dc.b	", memoire rapide : oui",0
t_pas_rapide:	dc.b	", memoire rapide : non",0
t_rgb:		dc.b	", moniteur RGB/TV",13,10,0
t_vga:		dc.b	", moniteur VGA",13,10,0
t_c2p_ok:	dc.b	"Conversion chunky -> plans : correcte",13,10,0
t_c2p_err:	dc.b	"Conversion chunky -> plans : ERREUR",13,10,0
t_8bits:	dc.b	13,10,"Ecran 8 bits (256 couleurs, mode du jeu) :",13,10,0
t_16bits:	dc.b	13,10,"Ecran 16 bits (true color : le Videl lit 2 fois plus) :",13,10,0
l_calcul:	dc.b	" calcul (registres)                 ",0
l_ecr_st:	dc.b	" ecriture ST-RAM                    ",0
l_lec_st:	dc.b	" lecture ST-RAM                     ",0
l_ecr_rap:	dc.b	" ecriture memoire rapide            ",0
l_lec_rap:	dc.b	" lecture memoire rapide             ",0
l_fen_st:	dc.b	" copie fenetre 57,6 Ko ST->ST       ",0
l_fen_rap:	dc.b	" copie fenetre 57,6 Ko rapide->ST   ",0
l_e8_rap:	dc.b	" copie ecran 8 bits rapide->ST      ",0
l_e16_rap:	dc.b	" copie ecran 16 bits rapide->ST     ",0
l_e16_st:	dc.b	" copie ecran 16 bits ST->ST         ",0
l_c2p_st:	dc.b	" chunky->plans fenetre vers ST      ",0
l_c2p_rap:	dc.b	" chunky->plans fenetre (rapide)     ",0
t_kos:		dc.b	" Ko/s",13,10,0
t_ms:		dc.b	" ms",13,10,0
t_mips:		dc.b	" MIPS",13,10,0
t_absent:	dc.b	" -",13,10,0
t_tt:		dc.b	"BANCMEM : Falcon seulement",13,10,0
t_memoire:	dc.b	"BANCMEM : pas assez de memoire",13,10,0
t_nom:		dc.b	"MESURES.TXT",0
	even

	section	bss
ecran:		ds.l	1
txt:		ds.l	1		; position dans le texte
z_st:		ds.l	1		; zones de test (z_rap = 0 : pas de memoire rapide)
z_st2:		ds.l	1
z_rap:		ds.l	1
z_rap2:		ds.l	1
z_chunky:	ds.l	1		; source chunky (z_rap, sinon z_st)
m_routine:	ds.l	1
m_src:		ds.l	1
m_dst:		ds.l	1
m_nombre:	ds.l	1
m_debut:	ds.l	1
m_ticks:	ds.l	1
m_ofs:		ds.l	1
c2p_x:		ds.w	1
c2p_y:		ds.w	1
texte:		ds.b	4096
	even
