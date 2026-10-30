; dessin4.i - 4 MB version (docs/memoire-4mo.md): the shifted data are not
; precomputed (compact format of the .DAT: version 0 only, paquets.i); the drawing shifts
; version 0 itself. Macros shared by the rendering of the plain (beast.s) and of the underground
; (souterrain.i). Memory is the limiting factor: reading the neighbouring word again (data cache) and
; shifting it in a register costs almost nothing (src/decaltest.s: 8.2 -> 8.6 ms per background).

; 4 MB (docs/memoire-4mo.md): d1.w + 1 groups of the background, planes \1 to \1 + \2 - 1, shifted while
; drawing from version 0 (a0, groups of 10 bytes) to the screen (a4): output word =
; (word of the group : word of the next group) << fond_s, high half (the next one, read again, is in the
; data cache). Destroys d0-d2.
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

; 4 MB: \5.w = word shifted while drawing, (word \2(\1) : word \2 + \3(\1)) << \4, high half
; (leftward: backgrounds, wall).
MOT4	macro
	move.w	\2(\1),\5
	swap	\5
	move.w	\2+\3(\1),\5
	lsl.l	\4,\5
	swap	\5
	endm

; 4 MB (docs/memoire-4mo.md): a line of a tile (a0: 3 groups x planes 5-7 of version 0)
; shifted while drawing by \1 pixels to the right (rightward: group k = (group k - 1 : group
; k) >> \1), written as in dessiner_avant_plan: group 1 ORed with the carry (d1.l =
; planes 5-6, d2.w = plane 7) at 10(a4), group 2 at 26(a4), group 3 into the carry. The words
; of a plane are 6 bytes apart. \2: work register; destroys d0.
AP4	macro
	move.w	(a0),d0			; plane 5: groups 1-2
	swap	d0
	move.w	6(a0),d0
	lsr.l	\1,d0
	move.w	d0,26(a4)
	swap	d0
	swap	d1
	or.w	d1,d0
	move.w	d0,10(a4)
	move.w	6(a0),\2		; group 3: carry
	swap	\2
	move.w	12(a0),\2
	lsr.l	\1,\2
	move.w	\2,d1
	move.w	2(a0),d0		; plane 6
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
	move.w	4(a0),d0		; plane 7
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

; 4 MB: the 3 planes of a picture group of system B (a3, advances by 6) shifted while drawing:
; (word of the previous group a6 : word) >> d3 -> d4, d5, d7.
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


