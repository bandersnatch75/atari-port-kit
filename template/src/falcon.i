; falcon.i - routines systeme communes (a inclure en tete de programme)
; (atari-port-kit, issu de Shadow of the Beast : Falcon RGB/VGA, TT, CT60)
;
; Le programme principal definit le label `main`, appele une fois l'ecran pret
; (a6 = adresse de l'ecran), en mode superviseur (acces aux variables systeme).
; Au retour de `main`, la video est restauree, le message pointe par `exit_msg`
; (chaine terminee par 0) est affiche s'il existe (puis une touche attendue si sortie_attente),
; et on quitte.
;
; Moniteur VGA (mon_type = 2) : les modes sont donnes pour un ecran RGB/TV (PAL) et convertis
; par mode_ecran (VGA, lignes doublees : 200 -> 240 lignes, 400 entrelacees -> 480). L'image est
; centree : affichee vga_marge octets avant l'ecran (show_screen), marges noires allouees avant et
; apres (alloc_screen ; les autres ecrans : marge_mode). En RGB, vga_marge = 0 (rien ne change).
;
; TT (cookie _MCH, machine_tt) : pas de Videl ; TT basse (320x480, 256 couleurs, memes plans
; entrelaces). Le programme dessine toujours en 320x200 ; show_screen recopie la fenetre en
; doublant les lignes dans l'un des deux ecrans TT (centree : TT_HAUT lignes noires en haut). Palette : ecrite dans pal_ombre (adr_palette), convertie a chaque VBL (tt_vbl) vers les
; registres du TT ($ff8400, 4 bits par composante). VBL a ~60 Hz : vbl_60 (horloge50).

	ifnd	VSETMODE_MODE
VSETMODE_MODE	equ	$24		; BPS16 (4) | PAL (32), 40 colonnes, ecran RGB
	endc
SCR_W		equ	320
SCR_H		equ	200
	ifnd	SCR_SIZE		; (taille de l'ecran alloue ici : true color par defaut)
SCR_SIZE	equ	SCR_W*SCR_H*2
	endc
; Fenetre recopiee (8 bits : 1 octet = 1 pixel) par fr_vers_st et tt_afficher : FEN_X0 premier
; pixel (multiple de 16), FEN_LARG largeur (multiple de 4), FEN_H lignes. Defaut : 288 x 200 a
; partir de x 16 (fenetre de l'Amiga, bords noirs) ; plein ecran : -DFEN_X0=0 -DFEN_LARG=320.
	ifnd	FEN_X0
FEN_X0		equ	16
	endc
	ifnd	FEN_LARG
FEN_LARG	equ	288
	endc
	ifnd	FEN_H
FEN_H		equ	200
	endc
FEN_BLOCS	equ	FEN_LARG/36		; copies de 36 octets (movem.l de 9 registres)
FEN_RESTE	equ	(FEN_LARG-FEN_BLOCS*36)/4	; puis mots longs
FEN_SAUT	equ	320-FEN_LARG		; octets sautes en fin de ligne

	section	text

start:
	move.l	4(sp),a5		; basepage
	lea	stack_top,sp

	; Mshrink : rendre au systeme la memoire non utilisee
	move.l	$0c(a5),d0		; taille TEXT
	add.l	$14(a5),d0		; + DATA
	add.l	$1c(a5),d0		; + BSS
	add.l	#$100,d0		; + basepage
	move.l	d0,-(sp)
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp

	dc.w	$a00a			; Line-A : cacher la souris

	clr.l	-(sp)			; Super(0) : passage en superviseur
	move.w	#$20,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	d0,old_ssp

	; sauvegarder l'etat video
	move.w	#2,-(sp)		; Physbase
	trap	#14
	addq.l	#2,sp
	move.l	d0,old_phys
	move.w	#3,-(sp)		; Logbase
	trap	#14
	addq.l	#2,sp
	move.l	d0,old_log
	bsr	lire_cpu
	move.l	#$ffff9800,adr_palette	; (Videl)
	move.w	#3,old_rez		; (Falcon : VsetScreen, mode)
	tst.w	machine_tt
	beq.s	.falcon
	move.w	#4,-(sp)		; TT : Getrez
	trap	#14
	addq.l	#2,sp
	move.w	d0,old_rez
	move.w	#1,vbl_60
	move.l	#pal_ombre,adr_palette
	bra.s	.ecran
.falcon:
	move.w	#-1,-(sp)		; VsetMode(-1) = lire le mode courant
	move.w	#88,-(sp)
	trap	#14
	addq.l	#4,sp
	move.w	d0,old_mode
	move.w	#89,-(sp)		; mon_type : 2 = VGA
	trap	#14
	addq.l	#2,sp
	cmp.w	#2,d0
	bne.s	.rgb
	move.w	#1,moniteur_vga
	move.w	#1,vbl_60
.rgb:	move.w	#VSETMODE_MODE,d0
	bsr	mode_ecran
	move.w	d0,mode_videl
.ecran:
	bsr	alloc_screen
	beq	sys_exit
	move.l	d0,screen
	tst.w	machine_tt
	beq.s	.vset
	bsr	tt_init
	beq	sys_exit
	bra.s	.main

.vset:	; VsetScreen(log, phys, 3, mode)
	move.w	mode_videl,-(sp)
	move.w	#3,-(sp)
	sub.l	vga_marge,d0
	move.l	d0,-(sp)
	move.l	d0,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	move.w	mode_videl,d0
	bsr	mode_pal
	bsr	mesure_vbl

.main:	move.l	screen,a6
	bsr	main

	tst.w	machine_tt
	beq.s	.vrest
	bsr	tt_fin
.vrest:	; restaurer la video : VsetScreen(log, phys, 3, mode) ; TT : Setscreen(log, phys, rez)
	move.w	old_mode,-(sp)
	move.w	old_rez,-(sp)
	move.l	old_phys,-(sp)
	move.l	old_log,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	tst.w	machine_tt
	beq.s	.pr
	bsr	tt_palette_rendre
.pr:
	move.l	old_ssp,-(sp)		; retour en mode utilisateur
	move.w	#$20,-(sp)
	trap	#1
	addq.l	#6,sp

	dc.w	$a009			; Line-A : montrer la souris

	move.l	exit_msg,d0		; message de fin (capture par Hatari --conout 2)
	beq.s	sys_exit
	move.l	d0,-(sp)
	move.w	#9,-(sp)		; Cconws
	trap	#1
	addq.l	#6,sp
	tst.w	sortie_attente		; (outils de test : le temps de lire, avant que le bureau
	beq.s	sys_exit		;  ne redessine l'ecran)
	bsr	wait_key
sys_exit:
	clr.w	-(sp)			; Pterm0
	trap	#1

; Allouer un ecran en ST-RAM, aligne sur 256 octets, avec vga_marge octets noirs avant et apres.
; Sortie : d0 = adresse (0 si echec, drapeau Z positionne)
alloc_screen:
	move.l	#SCR_SIZE,d0
	move.l	vga_marge,d1

; Allouer d0 octets en ST-RAM, avec d1 octets de marge noire avant et apres (aligne sur 256).
; alloc_marge_tt : pareil, en memoire rapide si possible sur TT (ecran jamais affiche par la
; video : recopie par tt_afficher). Sortie : d0 = adresse apres la marge (0 si echec, Z)
alloc_marge_tt:
	tst.w	machine_tt
	beq.s	alloc_marge
	move.w	#3,mx_mode
alloc_marge:
	movem.l	d1/a0,-(sp)
	add.l	d1,d0
	add.l	d1,d0
	move.l	d0,-(sp)
	bsr.s	alloc_stram
	clr.w	mx_mode
	move.l	(sp)+,d1		; (taille totale)
	tst.l	d0
	beq.s	.f
	move.l	d0,a0			; tout en noir (Mxalloc ne l'efface pas)
	lsr.l	#2,d1
.e:	clr.l	(a0)+
	subq.l	#1,d1
	bne.s	.e
	add.l	(sp),d0
.f:	movem.l	(sp)+,d1/a0
	tst.l	d0
	rts

; d0.w = mode VsetMode prevu pour un ecran RGB/TV -> d1.l = marge d'affichage en VGA (0 sinon) :
; 20 lignes (40 en 400 lignes) de la largeur du mode.
marge_mode:
	moveq	#0,d1
	tst.w	moniteur_vga
	beq.s	.f
	movem.l	d0/d2,-(sp)
	move.l	#320,d1			; octets par ligne : 320 ou 640 px (COL80) x bits par pixel / 8
	btst	#3,d0
	beq.s	.c
	add.l	d1,d1
.c:	moveq	#7,d2
	and.w	d0,d2
	lsl.l	d2,d1
	lsr.l	#3,d1
	moveq	#20,d2
	btst	#8,d0			; VERTFLAG (entrelace en RGB : 400 lignes)
	beq.s	.l
	moveq	#40,d2
.l:	mulu	d2,d1
	movem.l	(sp)+,d0/d2
.f:	rts

; d0.w = mode VsetMode prevu pour un ecran RGB/TV -> d0.w = mode pour le moniteur branche, et
; vga_marge (marge_mode). VGA : bit VGA, sans PAL, VERTFLAG inverse (en VGA : lignes doublees).
mode_ecran:
	move.l	d1,-(sp)
	bsr.s	marge_mode
	move.l	d1,vga_marge
	move.l	(sp)+,d1
	tst.w	moniteur_vga
	beq.s	.f
	eor.w	#$100,d0
	or.w	#$10,d0
	and.w	#$ffdf,d0
.f:	rts

; Allouer d0 octets en ST-RAM (Mxalloc mode 0, accessible par la video), aligne sur 256.
; Sortie : d0 = adresse (0 si echec, drapeau Z positionne)
alloc_stram:
	add.l	#256,d0
	move.w	mx_mode,-(sp)		; (0 : ST-RAM ; alloc_marge_tt : 3)
	move.l	d0,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	beq.s	.fin
	add.l	#255,d0
	and.l	#$ffffff00,d0
.fin:	rts

; Afficher l'ecran a0 a la prochaine VBL : Setscreen(-1, a0 - vga_marge, -1, -1). En VGA, les
; 1024 octets avant l'ecran (debordements du dessin avant la ligne 0, caches en RGB) sont effaces.
; TT : copie avec les lignes doublees dans l'ecran TT cache, affiche (tt_afficher).
; 68040/68060 : cache de donnees vide en memoire avant (si la ST-RAM est en copie differee, une
; partie de l'image serait encore dans le cache et pas dans l'ecran lu par le Videl).
; Tampon de dessin en memoire rapide (fr_actif) : recopie dans son ecran en ST-RAM (fr_vers_st).
show_screen:
	tst.w	machine_tt
	bne	tt_afficher
	bsr.s	fr_vers_st
	cmp.w	#40,type_cpu
	blo.s	.v
	nop
	dc.w	$f478			; cpusha dc (non assemblee en -m68030)
	nop
.v:	move.l	vga_marge,d0
	beq.s	.a
	move.l	a0,a1
	moveq	#0,d1
	move.w	#1024/16-1,d2
.e:	move.l	d1,-(a1)
	move.l	d1,-(a1)
	move.l	d1,-(a1)
	move.l	d1,-(a1)
	dbra	d2,.e
	sub.l	d0,a0
.a:	move.w	#-1,-(sp)
	move.w	#-1,-(sp)
	move.l	a0,-(sp)
	move.l	#-1,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	rts

; Falcon avec memoire rapide (FastRAM d'une CT60, TT-RAM ; fr_actif, mis en place par le
; programme) : il dessine dans deux tampons en memoire rapide (fr_rapide1/2), que le Videl ne
; peut pas lire ; chacun a son ecran en ST-RAM (fr_st1/2), de meme disposition (fr_avant octets
; avant l'adresse, fr_total en tout). a0 = adresse a afficher -> a0 = adresse en ST-RAM : pour
; un tampon rapide, sa fenetre (FEN_LARG x FEN_H a partir de x FEN_X0) est recopiee au
; meme decalage dans son ecran (les bords y restent noirs) ; sinon a0 tel quel. Preserve les
; autres registres.
fr_vers_st:
	tst.w	fr_actif
	beq	.f
	movem.l	d0-d7/a1-a4,-(sp)
	move.l	a0,d0
	sub.l	fr_rapide1,d0
	move.l	fr_st1,a1
	add.l	fr_avant,d0
	cmp.l	fr_total,d0
	blo.s	.c
	move.l	a0,d0
	sub.l	fr_rapide2,d0
	move.l	fr_st2,a1
	add.l	fr_avant,d0
	cmp.l	fr_total,d0
	bhs	.r			; (pas un tampon rapide)
.c:	sub.l	fr_avant,d0
	add.l	d0,a1			; meme decalage dans l'ecran en ST-RAM
	move.l	a1,a2
	lea	FEN_X0(a0),a0
	lea	FEN_X0(a1),a1
	move.w	#FEN_H-1,d0
.l:	rept	FEN_BLOCS
	movem.l	(a0)+,d1-d7/a3-a4
	movem.l	d1-d7/a3-a4,(a1)
	lea	36(a1),a1
	endr
	rept	FEN_RESTE
	move.l	(a0)+,(a1)+
	endr
	lea	FEN_SAUT(a0),a0
	lea	FEN_SAUT(a1),a1
	dbra	d0,.l
	move.l	a2,a0
.r:	movem.l	(sp)+,d0-d7/a1-a4
.f:	rts

; Processeur (cookie _CPU : 30, 40, 60 ; 30 sans cookie) -> type_cpu ; machine (cookie _MCH :
; $00020000 = TT) -> machine_tt. En superviseur.
lire_cpu:
	move.w	#30,type_cpu
	move.l	#'_CPU',d1
	bsr.s	cookie
	bmi.s	.m
	move.w	d0,type_cpu
.m:	move.l	#'_MCH',d1
	bsr.s	cookie
	bmi.s	.f
	swap	d0
	cmp.w	#2,d0
	bne.s	.f
	move.w	#1,machine_tt
.f:	rts

; d1.l = nom du cookie -> d0.l = valeur (N = 1 : absent). Modifie a0.
cookie:
	move.l	$5a0.w,d0		; boite a cookies
	beq.s	.non
	move.l	d0,a0
.c:	move.l	(a0)+,d0
	beq.s	.non
	cmp.l	d1,d0
	beq.s	.oui
	addq.l	#4,a0
	bra.s	.c
.oui:	move.l	(a0),d0
	and.b	#$f7,ccr		; (N = 0)
	rts
.non:	moveq	#-1,d0
	rts

; ---- TT ----
TT_LIGNE	equ	320			; octets par ligne (TT basse : 320 px, 8 plans)
TT_ECRAN	equ	TT_LIGNE*480
TT_HAUT		equ	(480-2*FEN_H)/2		; lignes noires au-dessus de l'image
TT_PALETTE	equ	$ffff8400		; 256 mots 0000RRRRGGGGBBBB

; Deux ecrans TT basse (ST-RAM), TT basse affiche, palette convertie a la VBL. Z = 1 si echec.
tt_init:
	move.l	#2*TT_ECRAN,d0
	moveq	#0,d1
	bsr	alloc_marge
	beq.s	.f
	move.l	d0,tt_visible
	add.l	#TT_ECRAN,d0
	move.l	d0,tt_cache
	lea	TT_PALETTE.w,a0		; palette du systeme (rendue par tt_fin)
	lea	tt_pal_sauve,a1
	move.w	#256/2-1,d0
.ps:	move.l	(a0)+,(a1)+
	dbra	d0,.ps
	move.w	#-1,-(sp)		; Setscreen(e, e, 7) : TT basse
	move.w	#7,-(sp)
	move.l	tt_visible,-(sp)
	move.l	tt_visible,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	move.w	sr,-(sp)
	or.w	#$0700,sr
	move.l	$70.w,tt_vbl_ancien
	move.l	#tt_vbl,$70.w
	move.w	(sp)+,sr
	moveq	#1,d0
.f:	rts

tt_fin:
	move.w	sr,-(sp)
	or.w	#$0700,sr
	move.l	tt_vbl_ancien,$70.w
	move.w	(sp)+,sr
	rts

; TT : palette du systeme rendue (apres le retour a la resolution d'origine)
tt_palette_rendre:
	lea	tt_pal_sauve,a0
	lea	TT_PALETTE.w,a1
	move.w	#256/2-1,d0
.p:	move.l	(a0)+,(a1)+
	dbra	d0,.p
	rts

; TT : les deux ecrans TT en noir (apres un ecran large, ecrit sur toute la largeur : les
; bords hors de la fenetre ne sont plus recopies ensuite)
tt_effacer:
	movem.l	d0-d1/a0,-(sp)
	move.l	tt_visible,a0
	move.l	tt_cache,d0
	cmp.l	a0,d0
	bhs.s	.a
	move.l	d0,a0			; (le premier des deux, alloues ensemble)
.a:	moveq	#0,d1
	move.l	#2*TT_ECRAN/16-1,d0
.e:	move.l	d1,(a0)+
	move.l	d1,(a0)+
	move.l	d1,(a0)+
	move.l	d1,(a0)+
	subq.l	#1,d0
	bpl.s	.e
	movem.l	(sp)+,d0-d1/a0
	rts

; VBL du TT : pal_ombre (format du Videl : RRRRRRxx GGGGGGxx 00000000 BBBBBBxx) -> palette du TT
tt_vbl:
	movem.l	d0-d3/a0-a1,-(sp)
	lea	pal_ombre,a0
	lea	TT_PALETTE.w,a1
	move.w	#255,d3
.c:	move.l	(a0)+,d0
	move.l	d0,d1
	swap	d1			; RRRRRRxx GGGGGGxx
	move.w	d1,d2
	lsr.w	#4,d2
	and.w	#$0f00,d2		; R
	and.w	#$00f0,d1		; G
	or.w	d1,d2
	lsr.b	#4,d0			; B
	and.w	#$000f,d0
	or.w	d0,d2
	move.w	d2,(a1)+
	dbra	d3,.c
	movem.l	(sp)+,d0-d3/a0-a1
	move.l	tt_vbl_ancien,-(sp)
	rts

; a0 = ecran 320x200 du programme -> ecran TT cache (lignes doublees, a partir de la ligne
; TT_HAUT), affiche a la prochaine VBL ; les deux ecrans TT echangent leur role.
tt_afficher:
	movem.l	d3-d7/a3-a4,-(sp)
	move.l	tt_cache,a1
	lea	TT_HAUT*TT_LIGNE+FEN_X0(a1),a1	; seulement la fenetre (les bords restent noirs)
	lea	FEN_X0(a0),a0
	move.w	#FEN_H-1,d0
	tst.w	tt_balayage
	bne	.b
.l:	rept	FEN_BLOCS		; chaque ligne ecrite deux fois
	movem.l	(a0)+,d1-d7/a3-a4
	movem.l	d1-d7/a3-a4,(a1)
	movem.l	d1-d7/a3-a4,TT_LIGNE(a1)
	lea	36(a1),a1
	endr
	rept	FEN_RESTE
	move.l	(a0),TT_LIGNE(a1)
	move.l	(a0)+,(a1)+
	endr
	lea	FEN_SAUT(a0),a0
	lea	TT_LIGNE+FEN_SAUT(a1),a1
	dbra	d0,.l
	bra	.a
.b:	rept	FEN_BLOCS		; lignes de balayage (mode SCANLINES) : une ligne sur deux,
	movem.l	(a0)+,d1-d7/a3-a4	;  l'autre reste noire (copie deux fois moins chere)
	movem.l	d1-d7/a3-a4,(a1)
	lea	36(a1),a1
	endr
	rept	FEN_RESTE
	move.l	(a0)+,(a1)+
	endr
	lea	FEN_SAUT(a0),a0
	lea	TT_LIGNE+FEN_SAUT(a1),a1
	dbra	d0,.b
.a:	movem.l	(sp)+,d3-d7/a3-a4
	move.l	tt_cache,a0
	move.l	tt_visible,tt_cache
	move.l	a0,tt_visible
	move.w	#-1,-(sp)		; Setscreen(-1, a0, -1)
	move.w	#-1,-(sp)
	move.l	a0,-(sp)
	move.l	#-1,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	rts

; Vider les caches d'instructions et de donnees (apres une modification de code). 68030 :
; bits CI/CD du CACR ; 68040/68060 (carte CT60...) : cpusha bc (le CACR n'a plus ces bits) ;
; 68060 : aussi le cache des branchements (bit CABC du CACR), que cpusha ne vide pas.
; En superviseur. Preserve les registres.
vider_caches:
	move.l	d0,-(sp)
	cmp.w	#40,type_cpu
	bhs.s	.c40
	movec	cacr,d0
	or.w	#$0808,d0
	movec	d0,cacr
	bra.s	.f
.c40:	nop
	dc.w	$f4f8			; cpusha bc (non assemblee en -m68030)
	nop
	cmp.w	#60,type_cpu
	bne.s	.f
	movec	cacr,d0
	or.l	#$00400000,d0		; CABC
	movec	d0,cacr
.f:	move.l	(sp)+,d0
	rts

; d0.w = mode deja mis par VsetScreen(.., 3, mode) -> VsetMode(mode) (Falcon). Le TOS 4.04 d'origine
; garde dans VsetScreen le bit PAL du bureau (bureau en NTSC : mode lu $0003 apres VsetScreen($23),
; 60 Hz) ; VsetMode le respecte (VBLTEST de beast-falcon, 2026-10-23 : 50 Hz). Detruit d0-d2/a0-a2 (XBIOS).
mode_pal:
	move.w	d0,-(sp)
	move.w	#88,-(sp)
	trap	#14
	addq.l	#4,sp
	rts

; Frequence reelle de la VBL apres le premier changement de mode (Falcon en RGB/TV ; en VGA,
; vbl_60 deja mis) : le TOS 4.04 d'un vrai Falcon peut donner 60 Hz malgre le bit PAL (beast-falcon,
; 2026-10-23) ; logique et musique a 60 ticks par seconde. 25 VBL comptees sur le Timer C (200 Hz :
; 100 a 50 Hz, 83 a 60 Hz) : a 60 Hz, vbl_60 = 1, comme en VGA (horloge50, vsync). ~0,5 s au
; lancement. -DVBL_60 : (test) vbl_60 impose ; -DSANS_MESURE_VBL : sans.
mesure_vbl:
	ifd	SANS_MESURE_VBL		; (test : comportement d'avant)
	rts
	endif
	ifd	VBL_60
	move.w	#1,vbl_60
	endif
	ifd	TEST_MESURE_VBL		; (test en VGA sous Hatari : la mesure doit retrouver le 60 Hz)
	clr.w	vbl_60
	endif
	tst.w	vbl_60
	bne.s	.f
	movem.l	d0-d1,-(sp)
	move.l	$462.w,d0
.a:	cmp.l	$462.w,d0		; debut d'une VBL
	beq.s	.a
	move.l	$4ba.w,d1
	move.l	$462.w,d0
	add.l	#25,d0
.b:	cmp.l	$462.w,d0
	bhi.s	.b
	move.l	$4ba.w,d0
	sub.l	d1,d0
	move.l	d0,vbl_mesure
	cmp.l	#92,d0
	bhs.s	.r
	move.w	#1,vbl_60
.r:
	ifd	TEST_MESURE_VBL		; (resultat en $3e0 : mesure.l, vbl_60.w ; scripts/memtrace.sh)
	move.l	vbl_mesure,$3e0.w
	move.w	vbl_60,$3e4.w
	endif
	movem.l	(sp)+,d0-d1
.f:	rts

; Attendre la VBL (Vsync). En VGA (60 Hz) : une VBL de plus si aucun tick de 50 Hz (horloge50)
; ne s'est ecoule depuis le retour precedent : 50 retours par seconde, toujours a une VBL (les
; boucles qui comptent les vsync gardent leur duree ; une VBL sur 6 est sautee).
vsync:
	move.w	#37,-(sp)
	trap	#14
	addq.l	#2,sp
	tst.w	vbl_60
	beq.s	.f
	bsr.s	horloge50
	cmp.l	vsync_tick,d0
	bne.s	.t
	move.w	#37,-(sp)
	trap	#14
	addq.l	#2,sp
	bsr.s	horloge50
.t:	move.l	d0,vsync_tick
.f:	rts

; d0.l = horloge du jeu a 50 Hz : compteur de VBL ($462) en RGB/TV (PAL : 50 Hz) ; en VGA
; (60 Hz), compteur a 200 Hz du systeme ($4ba, Timer C) / 4. (Ne modifie que d0.)
horloge50:
	tst.w	vbl_60
	bne.s	.vga
	move.l	$462.w,d0
	rts
.vga:	move.l	$4ba.w,d0
	lsr.l	#2,d0
	rts

; Touche disponible ? (Cconis) -> d0 = -1 si oui, 0 sinon
key_pressed:
	move.w	#11,-(sp)
	trap	#1
	addq.l	#2,sp
	tst.w	d0
	rts

; Convertir d0.w (0..65535) en decimal ASCII a l'adresse a0 (avance a0)
utoa:
	movem.l	d1-d2/a1,-(sp)
	lea	.tmp+6,a1
	and.l	#$ffff,d0
.div:	divu	#10,d0
	swap	d0
	add.b	#'0',d0
	move.b	d0,-(a1)
	clr.w	d0
	swap	d0
	tst.w	d0
	bne.s	.div
.cpy:	move.b	(a1)+,(a0)+
	cmp.l	#.tmp+6,a1
	bne.s	.cpy
	movem.l	(sp)+,d1-d2/a1
	rts
.tmp:	ds.b	6

; Attendre une touche (Crawcin)
wait_key:
	move.w	#7,-(sp)
	trap	#1
	addq.l	#2,sp
	rts

	section	bss

old_phys:	ds.l	1
old_log:	ds.l	1
screen:		ds.l	1
old_ssp:	ds.l	1
exit_msg:	ds.l	1
sortie_attente:	ds.w	1		; 1 : attendre une touche apres le message de sortie
vsync_tick:	ds.l	1		; (vsync en VGA) horloge50 au retour precedent
vga_marge:	ds.l	1		; octets affiches avant l'ecran (VGA : image centree), sinon 0
old_mode:	ds.w	1
mode_videl:	ds.w	1		; mode du programme (VSETMODE_MODE adapte au moniteur)
moniteur_vga:	ds.w	1		; 1 : moniteur VGA (mon_type = 2)
vbl_mesure:	ds.l	1		; Timer C (200 Hz) pendant 25 VBL au lancement (mesure_vbl ; 0 en VGA)
vbl_60:		ds.w	1		; 1 : VBL a ~60 Hz (VGA, TT) : horloge50 sur le Timer C
machine_tt:	ds.w	1		; 1 : TT (cookie _MCH)
mx_mode:	ds.w	1		; mode de Mxalloc d'alloc_stram (0, sauf alloc_marge_tt)
old_rez:	ds.w	1		; (restauration : 3 = Falcon, sinon resolution du TT)
adr_palette:	ds.l	1		; registres de couleur (Falcon : $ff9800 ; TT : pal_ombre)
tt_balayage:	ds.w	1		; 1 : lignes de balayage (une ligne sur deux : mode SCANLINES)
fr_actif:	ds.w	1		; 1 : dessin dans des tampons en memoire rapide (fr_vers_st)
fr_rapide1:	ds.l	1		; tampons en memoire rapide
fr_rapide2:	ds.l	1
fr_st1:		ds.l	1		; leurs ecrans en ST-RAM
fr_st2:		ds.l	1
fr_avant:	ds.l	1		; octets avant l'adresse d'un tampon (marges)
fr_total:	ds.l	1		; taille d'un tampon, marges comprises
tt_visible:	ds.l	1		; ecrans TT basse (affiche, cache)
tt_cache:	ds.l	1
tt_vbl_ancien:	ds.l	1
pal_ombre:	ds.l	256		; TT : palette au format du Videl (convertie par tt_vbl)
tt_pal_sauve:	ds.w	256		; TT : palette du systeme
type_cpu:	ds.w	1		; 30, 40 ou 60 (lire_cpu)
		ds.b	4096
stack_top:

	section	text
