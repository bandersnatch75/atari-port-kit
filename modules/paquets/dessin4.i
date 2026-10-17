; dessin4.i - version 4 Mo (docs/memoire-4mo.md) : les donnees decalees ne sont pas
; precalculees (format compact des .DAT : version 0 seulement, paquets.i) ; le dessin decale
; lui-meme la version 0. Macros communes au rendu de la plaine (beast.s) et des souterrains
; (souterrain.i). La memoire est le facteur limitant : relire le mot voisin (cache de donnees) et
; le decaler dans un registre ne coute presque rien (src/decaltest.s : 8,2 -> 8,6 ms par fond).

; 4 Mo (docs/memoire-4mo.md) : d1.w + 1 groupes du fond, plans \1 a \1 + \2 - 1, decales au
; dessin depuis la version 0 (a0, groupes de 10 octets) vers l'ecran (a4) : mot de sortie =
; (mot du groupe : mot du groupe suivant) << fond_s, poids fort (le suivant, relu, est dans le
; cache de donnees). Detruit d0-d2.
FOND4	macro
	move.w	fond_s,d2
.f4\@:
FOND4_P	set	\1
	rept	\2
	move.w	FOND4_P*2(a0),d0
	swap	d0
	move.w	10+FOND4_P*2(a0),d0
	lsl.l	d2,d0
	swap	d0
	move.w	d0,FOND4_P*2(a4)
FOND4_P	set	FOND4_P+1
	endr
	lea	10(a0),a0
	lea	16(a4),a4
	dbra	d1,.f4\@
	endm

; 4 Mo : \5.w = mot decale au dessin, (mot \2(\1) : mot \2 + \3(\1)) << \4, poids fort
; (sens gauche : fonds, mur).
MOT4	macro
	move.w	\2(\1),\5
	swap	\5
	move.w	\2+\3(\1),\5
	lsl.l	\4,\5
	swap	\5
	endm

; 4 Mo (docs/memoire-4mo.md) : une ligne de tuile (a0 : 3 groupes x plans 5-7 de la version 0)
; decalee au dessin de \1 pixels vers la droite (sens droite : groupe k = (groupe k - 1 : groupe
; k) >> \1), ecrite comme dans dessiner_avant_plan : groupe 1 en OU avec la retenue (d1.l =
; plans 5-6, d2.w = plan 7) a 10(a4), groupe 2 a 26(a4), groupe 3 dans la retenue. Les mots
; d'un plan sont a 6 octets d'intervalle. \2 : registre de travail ; detruit d0.
AP4	macro
	move.w	(a0),d0			; plan 5 : groupes 1-2
	swap	d0
	move.w	6(a0),d0
	lsr.l	\1,d0
	move.w	d0,26(a4)
	swap	d0
	swap	d1
	or.w	d1,d0
	move.w	d0,10(a4)
	move.w	6(a0),\2		; groupe 3 : retenue
	swap	\2
	move.w	12(a0),\2
	lsr.l	\1,\2
	move.w	\2,d1
	move.w	2(a0),d0		; plan 6
	swap	d0
	move.w	8(a0),d0
	lsr.l	\1,d0
	move.w	d0,28(a4)
	swap	d0
	swap	d1
	or.w	d1,d0
	move.w	d0,12(a4)
	move.w	8(a0),\2
	swap	\2
	move.w	14(a0),\2
	lsr.l	\1,\2
	move.w	\2,d1
	move.w	4(a0),d0		; plan 7
	swap	d0
	move.w	10(a0),d0
	lsr.l	\1,d0
	move.w	d0,30(a4)
	swap	d0
	or.w	d2,d0
	move.w	d0,14(a4)
	move.w	10(a0),d2
	swap	d2
	move.w	16(a0),d2
	lsr.l	\1,d2
	endm

; 4 Mo : les 3 plans d'un groupe d'image du systeme B (a3, avance de 6) decales au dessin :
; (mot du groupe precedent a6 : mot) >> d3 -> d4, d5, d7.
EB4	macro
	move.w	(a6),d4
	swap	d4
	move.w	(a3)+,d4
	lsr.l	d3,d4
	move.w	2(a6),d5
	swap	d5
	move.w	(a3)+,d5
	lsr.l	d3,d5
	move.w	4(a6),d7
	swap	d7
	move.w	(a3)+,d7
	lsr.l	d3,d7
	endm


