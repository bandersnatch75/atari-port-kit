; ikbd.i - lecture directe du clavier et du joystick (interruption ACIA, vecteur $118)
; (atari-port-kit, issu de Shadow of the Beast)
;
; Les octets du processeur clavier (IKBD) arrivent par l'ACIA clavier ($fffffc00/02). On decode :
; - les paquets joystick 1 ($ff + etat : bit 0 haut, 1 bas, 2 gauche, 3 droite, 7 feu) -> joy1
; - les appuis/relachements de touches (code < $f6, bit 7 = relache) -> table `touches`
;   (un octet par code de touche, $ff = enfoncee)
; Les autres paquets (souris, horloge, etat) sont ignores. Le TOS ne recoit plus le clavier
; pendant que la routine est installee : tester les touches avec `touches`.
;
; installer_ikbd / retirer_ikbd : a appeler en superviseur.
;
; Commandes du jeu : commandes_lire, a chaque tick (d0.b au format JOY_* : joystick, joypad, fleches, Espace).
; Elles sont aussi relevees a chaque VBL (cmd_vbl, dans la file VBL du TOS, $456) et cumulees (cmd_cumul) : un
; appui bref, enfonce puis relache entre deux images, n'est pas perdu quand plusieurs ticks s'enchainent (25
; img/s, image lente : sans cela, un appui d'une VBL sur deux est perdu, mesure dans Beast). Releve :
; cmd_releve (defaut commandes_instant ; un jeu peut y mettre la sienne). Il ne cumule que si le jeu a lu les
; commandes depuis moins de CMD_VIE VBL : rien d'ancien (le bouton de l'ecran de titre) au premier tick.
;
; Joypad STE / Jaguar du port A (ports etendus du Falcon, lus directement : lire_pad, ou
; joy_tout = joystick + joypad). Quatre lignes, choisies par un bit a 0 dans $ff9202 (bits 0-3) ;
; on lit alors $ff9202 (bits 8-11) et $ff9200 (bits 0-1), actifs a 0 :
;   ligne 0 : haut, bas, gauche, droite ; Pause (bit 0), A (bit 1)
;   ligne 1 : *, 7, 4, 1 ; B        ligne 2 : 0, 8, 5, 2 ; C       ligne 3 : #, 9, 6, 3 ; Option
; Sans joypad (ou Hatari sans --joy2), tout se lit a 1 : rien d'appuye.

ACIA_CLAVIER	equ	$fffffc00	; controle/etat (+2 : donnees)
ACIA_MIDI	equ	$fffffc04
MFP_ISRB	equ	$fffffa11
VEC_ACIA	equ	$118

TOUCHE_ECHAP	equ	$01
TOUCHE_HAUT	equ	$48
TOUCHE_GAUCHE	equ	$4b
TOUCHE_DROITE	equ	$4d
TOUCHE_BAS	equ	$50
TOUCHE_ESPACE	equ	$39

JOY_HAUT	equ	0		; bits de joy1 / pad (et du resultat de joy_tout)
JOY_BAS		equ	1
JOY_GAUCHE	equ	2
JOY_DROITE	equ	3
JOY_FEU		equ	7
CMD_VIE		equ	10		; VBL de releve apres une lecture du jeu (cmd_vbl)

JPAD_BOUTONS	equ	$ffff9200	; lecture : boutons du port A en bits 0-1
JPAD_LIGNES	equ	$ffff9202	; ecriture : ligne lue ; lecture : port A en bits 8-11
JPAD_ATTENTE	equ	$fffffa01	; lu pour attendre (GPIP du MFP, sans effet de bord)
PAD_A		equ	0		; bits de pad_boutons
PAD_B		equ	1
PAD_C		equ	2
PAD_OPTION	equ	3
PAD_PAUSE	equ	4

	section	text

installer_ikbd:
	pea	ikbd_cmd_joy		; Ikbdws : joystick en mode evenements
	clr.w	-(sp)			; (nombre d'octets - 1)
	move.w	#25,-(sp)
	trap	#14
	addq.l	#8,sp
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	VEC_ACIA.w,ikbd_ancien
	move.l	#ikbd_interruption,VEC_ACIA.w
	move.w	(sp)+,sr
	clr.w	cmd_vie
	clr.b	cmd_cumul
	tst.l	cmd_releve
	bne.s	.r
	move.l	#commandes_instant,cmd_releve
.r:	move.l	$456.w,a0		; une place libre de la file VBL du TOS
	move.w	$454.w,d0
	subq.w	#1,d0
	bmi.s	.f
.q:	tst.l	(a0)
	beq.s	.l
	addq.l	#4,a0
	dbra	d0,.q
	rts
.l:	move.l	a0,cmd_place
	move.l	#cmd_vbl,(a0)
.f:	rts

retirer_ikbd:
	move.l	cmd_place,d0		; (le releve des commandes : hors de la file VBL)
	beq.s	.r
	move.l	d0,a0
	clr.l	(a0)
	clr.l	cmd_place
.r:	move.l	ikbd_ancien,d0
	beq.s	.fin
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	d0,VEC_ACIA.w
	move.w	(sp)+,sr
	pea	ikbd_cmd_souris		; Ikbdws : souris relative (mode du bureau)
	clr.w	-(sp)
	move.w	#25,-(sp)
	trap	#14
	addq.l	#8,sp
.fin:	rts

; d0.b = commandes du jeu (a chaque tick) : celles du moment et celles relevees par la VBL depuis la derniere
; lecture, remises a zero
commandes_lire:
	move.l	a0,-(sp)
	move.l	cmd_releve,a0
	jsr	(a0)
	move.l	(sp)+,a0
	move.w	sr,-(sp)
	or.w	#$0700,sr
	or.b	cmd_cumul,d0
	clr.b	cmd_cumul
	move.w	#CMD_VIE,cmd_vie
	move.w	(sp)+,sr
	rts

; d0.b = commandes du moment : joystick, joypad, fleches, Espace
commandes_instant:
	bsr	joy_tout
	tst.b	touches+TOUCHE_DROITE
	beq.s	.k1
	bset	#JOY_DROITE,d0
.k1:	tst.b	touches+TOUCHE_GAUCHE
	beq.s	.k2
	bset	#JOY_GAUCHE,d0
.k2:	tst.b	touches+TOUCHE_HAUT
	beq.s	.k3
	bset	#JOY_HAUT,d0
.k3:	tst.b	touches+TOUCHE_BAS
	beq.s	.k4
	bset	#JOY_BAS,d0
.k4:	tst.b	touches+TOUCHE_ESPACE
	beq.s	.k5
	bset	#JOY_FEU,d0
.k5:	rts

; file VBL du TOS (registres sauves par le TOS) : releve des commandes tant que le jeu les lit
cmd_vbl:
	tst.w	cmd_vie
	beq.s	.f
	subq.w	#1,cmd_vie
	move.l	cmd_releve,d1
	beq.s	.f
	move.l	d1,a0
	jsr	(a0)
	or.b	d0,cmd_cumul
.f:	rts

ikbd_interruption:
	movem.l	d0-d1/a0,-(sp)
.encore:
	move.b	ACIA_CLAVIER.w,d0
	bpl.s	.midi			; bit 7 : pas de demande d'interruption clavier
	btst	#0,d0			; octet recu ?
	beq.s	.midi
	move.b	ACIA_CLAVIER+2.w,d0
	bsr.s	ikbd_octet
	bra.s	.encore
.midi:	btst	#0,ACIA_MIDI.w		; vider l'ACIA MIDI (meme interruption)
	beq.s	.fin
	move.b	ACIA_MIDI+2.w,d0
.fin:	movem.l	(sp)+,d0-d1/a0
	bclr	#6,MFP_ISRB.w		; fin d'interruption (MFP en mode EOI logiciel)
	rte

; Traite un octet recu de l'IKBD (d0.b)
ikbd_octet:
	tst.b	ikbd_restant
	bne.s	.paquet
	cmp.b	#$f6,d0
	bcs.s	.touche			; < $f6 : appui ou relachement de touche
	move.b	d0,ikbd_type		; en-tete de paquet : longueur selon le type
	moveq	#0,d1
	move.b	d0,d1
	sub.w	#$f6,d1
	lea	ikbd_longueurs,a0
	move.b	(a0,d1.w),ikbd_restant
	rts
.paquet:
	subq.b	#1,ikbd_restant
	cmp.b	#$ff,ikbd_type
	bne.s	.fin
	move.b	d0,joy1
.fin:	rts
.touche:
	moveq	#0,d1
	move.b	d0,d1
	and.w	#$7f,d1
	lea	touches,a0
	tst.b	d0
	bmi.s	.relache
	st	(a0,d1.w)
	rts
.relache:
	sf	(a0,d1.w)
	rts

; d0.b = joystick 1 (paquets IKBD) + joypad du port A (directions, A = feu)
joy_tout:
	bsr.s	lire_pad
	move.b	joy1,d0
	or.b	pad,d0
	rts

; Lit le joypad du port A : pad (format de joy1 : directions, bit 7 = A), pad_boutons (PAD_A...)
; et pad_touches (bit n = touche n du clavier du joypad, 10 = *, 11 = #). Preserve les registres.
lire_pad:
	tst.w	machine_tt		; (TT : pas de port joypad, bus error)
	beq.s	.pad
	rts
.pad:
	movem.l	d0-d5/a0,-(sp)
	move.w	sr,-(sp)		; (interruptions masquees : le releve de la VBL, cmd_vbl, choisit
	or.w	#$0700,sr		;  aussi les lignes du port)
	moveq	#0,d2			; boutons
	moveq	#0,d3			; touches
	move.w	#$fffe,JPAD_LIGNES	; ligne 0 : directions, A, Pause
	tst.b	JPAD_ATTENTE		; (le temps que les lignes se stabilisent : deux lectures
	tst.b	JPAD_ATTENTE		;  sur le bus du Falcon, meme duree avec un 68060 rapide)
	move.w	JPAD_LIGNES,d0
	not.w	d0
	lsr.w	#8,d0
	and.b	#$0f,d0
	move.w	JPAD_BOUTONS,d1
	btst	#1,d1
	bne.s	.a
	bset	#7,d0			; A = feu (JOY_FEU)
	bset	#PAD_A,d2
.a:	move.b	d0,pad
	btst	#0,d1
	bne.s	.p
	bset	#PAD_PAUSE,d2
.p:	lea	pad_cles,a0
	moveq	#1,d1			; lignes 1-3 : B, C, Option (bit = numero de ligne) et touches
.l:	moveq	#-1,d0
	bclr	d1,d0
	move.w	d0,JPAD_LIGNES
	tst.b	JPAD_ATTENTE
	tst.b	JPAD_ATTENTE
	move.w	JPAD_BOUTONS,d0
	btst	#1,d0
	bne.s	.nb
	bset	d1,d2
.nb:	move.w	JPAD_LIGNES,d0
	lsr.w	#8,d0
	moveq	#3,d4
.k:	move.b	(a0)+,d5
	lsr.b	#1,d0
	bcs.s	.kn
	bset	d5,d3
.kn:	dbra	d4,.k
	addq.w	#1,d1
	cmp.w	#4,d1
	bne.s	.l
	move.w	#$ffff,JPAD_LIGNES	; plus de ligne choisie
	move.w	(sp)+,sr
	move.b	d2,pad_boutons
	move.w	d3,pad_touches
	movem.l	(sp)+,d0-d5/a0
	rts

	section	data
; octets de donnees apres l'en-tete, pour $f6 (etat), $f7 (souris absolue), $f8-$fb (souris
; relative), $fc (horloge), $fd (rapport joysticks), $fe/$ff (joystick 0/1)
ikbd_longueurs:	dc.b	7,5,2,2,2,2,6,2,1,1
ikbd_cmd_joy:	dc.b	$14
ikbd_cmd_souris: dc.b	$08
; touches des lignes 1-3 du joypad (bits 8, 9, 10, 11 de $ff9202) -> numero de bit de pad_touches
pad_cles:	dc.b	10,7,4,1, 0,8,5,2, 11,9,6,3
	even

	section	bss
cmd_place:	ds.l	1		; place de cmd_vbl dans la file VBL du TOS (0 : aucune)
cmd_releve:	ds.l	1		; releve des commandes (routine -> d0.b ; defaut commandes_instant)
cmd_vie:	ds.w	1		; VBL de releve restantes (remis a CMD_VIE a chaque lecture du jeu)
cmd_cumul:	ds.b	1		; commandes relevees depuis la derniere lecture du jeu
	even
ikbd_ancien:	ds.l	1
touches:	ds.b	128
joy1:		ds.b	1
pad:		ds.b	1		; joypad du port A, au format de joy1 (lire_pad)
pad_boutons:	ds.b	1
	even
pad_touches:	ds.w	1
ikbd_restant:	ds.b	1
ikbd_type:	ds.b	1
	even

	section	text
