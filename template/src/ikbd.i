; ikbd.i - direct reading of the keyboard and joystick (ACIA interrupt, vector $118)
; (atari-port-kit, from Shadow of the Beast)
;
; The bytes of the keyboard processor (IKBD) arrive through the keyboard ACIA ($fffffc00/02).
; Decoded:
; - joystick 1 packets ($ff + state: bit 0 up, 1 down, 2 left, 3 right, 7 fire) -> joy1
; - key presses/releases (code < $f6, bit 7 = released) -> table `keys`
;   (one byte per key code, $ff = pressed)
; The other packets (mouse, clock, status) are ignored. The TOS no longer receives the keyboard
; while the routine is installed: test the keys with `keys`.
;
; install_ikbd / remove_ikbd: to be called in supervisor mode.
;
; Game controls: controls_read, at each tick (d0.b in JOY_* format: joystick, joypad, arrows, Space).
; They are also polled at each VBL (cmd_vbl, in the TOS VBL queue, $456) and accumulated (cmd_accum):
; a short press, pressed then released between two frames, is not lost when several ticks follow each
; other (25 fps, slow frame: without it, a press of one VBL in two is lost, measured in Beast). Poll
; routine: cmd_poll (default controls_now; a game can put its own there). It only accumulates if the
; game has read the controls less than CMD_LIFE VBLs ago: nothing old (the button of the title
; screen) at the first tick.
;
; STE / Jaguar joypad on port A (extended ports of the Falcon, read directly: read_pad, or
; joy_all = joystick + joypad). Four rows, selected by a 0 bit in $ff9202 (bits 0-3);
; then $ff9202 (bits 8-11) and $ff9200 (bits 0-1) are read, active low:
;   row 0: up, down, left, right; Pause (bit 0), A (bit 1)
;   row 1: *, 7, 4, 1; B        row 2: 0, 8, 5, 2; C       row 3: #, 9, 6, 3; Option
; Without a joypad (or Hatari without --joy2), everything reads as 1: nothing pressed.

ACIA_KBD	equ	$fffffc00	; control/status (+2: data)
ACIA_MIDI	equ	$fffffc04
MFP_ISRB	equ	$fffffa11
VEC_ACIA	equ	$118

KEY_ESC		equ	$01
KEY_UP		equ	$48
KEY_LEFT	equ	$4b
KEY_RIGHT	equ	$4d
KEY_DOWN	equ	$50
KEY_SPACE	equ	$39

JOY_UP		equ	0		; bits of joy1 / pad (and of the result of joy_all)
JOY_DOWN	equ	1
JOY_LEFT	equ	2
JOY_RIGHT	equ	3
JOY_FIRE	equ	7
CMD_LIFE	equ	10		; VBLs of polling after a read by the game (cmd_vbl)

JPAD_BUTTONS	equ	$ffff9200	; read: buttons of port A in bits 0-1
JPAD_ROWS	equ	$ffff9202	; write: row to read; read: port A in bits 8-11
JPAD_DELAY	equ	$fffffa01	; read to wait (MFP GPIP, no side effect)
PAD_A		equ	0		; bits of pad_buttons
PAD_B		equ	1
PAD_C		equ	2
PAD_OPTION	equ	3
PAD_PAUSE	equ	4

	section	text

install_ikbd:
	pea	ikbd_cmd_joy		; Ikbdws: joystick in event mode
	clr.w	-(sp)			; (number of bytes - 1)
	move.w	#25,-(sp)
	trap	#14
	addq.l	#8,sp
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	VEC_ACIA.w,ikbd_old
	move.l	#ikbd_irq,VEC_ACIA.w
	move.w	(sp)+,sr
	clr.w	cmd_life
	clr.b	cmd_accum
	tst.l	cmd_poll
	bne.s	.r
	move.l	#controls_now,cmd_poll
.r:	move.l	$456.w,a0		; a free slot in the TOS VBL queue
	move.w	$454.w,d0
	subq.w	#1,d0
	bmi.s	.f
.q:	tst.l	(a0)
	beq.s	.l
	addq.l	#4,a0
	dbra	d0,.q
	rts
.l:	move.l	a0,cmd_slot
	move.l	#cmd_vbl,(a0)
.f:	rts

remove_ikbd:
	move.l	cmd_slot,d0		; (polling of the controls: out of the VBL queue)
	beq.s	.r
	move.l	d0,a0
	clr.l	(a0)
	clr.l	cmd_slot
.r:	move.l	ikbd_old,d0
	beq.s	.end
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	d0,VEC_ACIA.w
	move.w	(sp)+,sr
	pea	ikbd_cmd_mouse		; Ikbdws: relative mouse (desktop mode)
	clr.w	-(sp)
	move.w	#25,-(sp)
	trap	#14
	addq.l	#8,sp
.end:	rts

; d0.b = game controls (at each tick): those of the moment and those polled by the VBL since the
; last read, reset to zero
controls_read:
	move.l	a0,-(sp)
	move.l	cmd_poll,a0
	jsr	(a0)
	move.l	(sp)+,a0
	move.w	sr,-(sp)
	or.w	#$0700,sr
	or.b	cmd_accum,d0
	clr.b	cmd_accum
	move.w	#CMD_LIFE,cmd_life
	move.w	(sp)+,sr
	rts

; d0.b = controls of the moment: joystick, joypad, arrows, Space
controls_now:
	bsr	joy_all
	tst.b	keys+KEY_RIGHT
	beq.s	.k1
	bset	#JOY_RIGHT,d0
.k1:	tst.b	keys+KEY_LEFT
	beq.s	.k2
	bset	#JOY_LEFT,d0
.k2:	tst.b	keys+KEY_UP
	beq.s	.k3
	bset	#JOY_UP,d0
.k3:	tst.b	keys+KEY_DOWN
	beq.s	.k4
	bset	#JOY_DOWN,d0
.k4:	tst.b	keys+KEY_SPACE
	beq.s	.k5
	bset	#JOY_FIRE,d0
.k5:	rts

; TOS VBL queue (registers saved by the TOS): polls the controls while the game reads them
cmd_vbl:
	tst.w	cmd_life
	beq.s	.f
	subq.w	#1,cmd_life
	move.l	cmd_poll,d1
	beq.s	.f
	move.l	d1,a0
	jsr	(a0)
	or.b	d0,cmd_accum
.f:	rts

ikbd_irq:
	movem.l	d0-d1/a0,-(sp)
.more:
	move.b	ACIA_KBD.w,d0
	bpl.s	.midi			; bit 7: no keyboard interrupt request
	btst	#0,d0			; byte received?
	beq.s	.midi
	move.b	ACIA_KBD+2.w,d0
	bsr.s	ikbd_byte
	bra.s	.more
.midi:	btst	#0,ACIA_MIDI.w		; empty the MIDI ACIA (same interrupt)
	beq.s	.end
	move.b	ACIA_MIDI+2.w,d0
.end:	movem.l	(sp)+,d0-d1/a0
	bclr	#6,MFP_ISRB.w		; end of interrupt (MFP in software EOI mode)
	rte

; Handle a byte received from the IKBD (d0.b)
ikbd_byte:
	tst.b	ikbd_left
	bne.s	.packet
	cmp.b	#$f6,d0
	bcs.s	.key			; < $f6: key press or release
	move.b	d0,ikbd_type		; packet header: length according to the type
	moveq	#0,d1
	move.b	d0,d1
	sub.w	#$f6,d1
	lea	ikbd_lengths,a0
	move.b	(a0,d1.w),ikbd_left
	rts
.packet:
	subq.b	#1,ikbd_left
	cmp.b	#$ff,ikbd_type
	bne.s	.end
	move.b	d0,joy1
.end:	rts
.key:
	moveq	#0,d1
	move.b	d0,d1
	and.w	#$7f,d1
	lea	keys,a0
	tst.b	d0
	bmi.s	.released
	st	(a0,d1.w)
	rts
.released:
	sf	(a0,d1.w)
	rts

; d0.b = joystick 1 (IKBD packets) + joypad of port A (directions, A = fire)
joy_all:
	bsr.s	read_pad
	move.b	joy1,d0
	or.b	pad,d0
	rts

; Read the joypad of port A: pad (joy1 format: directions, bit 7 = A), pad_buttons (PAD_A...)
; and pad_keys (bit n = key n of the joypad keypad, 10 = *, 11 = #). Preserves the registers.
read_pad:
	tst.w	machine_tt		; (TT: no joypad port, bus error)
	beq.s	.pad
	rts
.pad:
	movem.l	d0-d5/a0,-(sp)
	move.w	sr,-(sp)		; (interrupts masked: the VBL polling, cmd_vbl, also selects
	or.w	#$0700,sr		;  the rows of the port)
	moveq	#0,d2			; buttons
	moveq	#0,d3			; keys
	move.w	#$fffe,JPAD_ROWS	; row 0: directions, A, Pause
	tst.b	JPAD_DELAY		; (time for the rows to settle: two reads
	tst.b	JPAD_DELAY		;  on the Falcon bus, same duration with a fast 68060)
	move.w	JPAD_BUTTONS,d1		; buttons first, like rows 1-3 (beast-falcon 0bd6948, real
	move.w	JPAD_ROWS,d0		;  Falcon 2026-10-24: read after the directions and 3
	not.w	d0			;  instructions, A was never seen ; PADTEST sees it, read right after)
	lsr.w	#8,d0
	and.b	#$0f,d0
	btst	#1,d1
	bne.s	.a
	bset	#7,d0			; A = fire (JOY_FIRE)
	bset	#PAD_A,d2
.a:	move.b	d0,pad
	btst	#0,d1
	bne.s	.p
	bset	#PAD_PAUSE,d2
.p:	lea	pad_keymap,a0
	moveq	#1,d1			; rows 1-3: B, C, Option (bit = row number) and keys
.l:	moveq	#-1,d0
	bclr	d1,d0
	move.w	d0,JPAD_ROWS
	tst.b	JPAD_DELAY
	tst.b	JPAD_DELAY
	move.w	JPAD_BUTTONS,d0
	btst	#1,d0
	bne.s	.nb
	bset	d1,d2
.nb:	move.w	JPAD_ROWS,d0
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
	move.w	#$ffff,JPAD_ROWS	; no row selected any more
	move.w	(sp)+,sr
	move.b	d2,pad_buttons
	move.w	d3,pad_keys
	movem.l	(sp)+,d0-d5/a0
	rts

	section	data
; data bytes after the header, for $f6 (status), $f7 (absolute mouse), $f8-$fb (relative
; mouse), $fc (clock), $fd (joystick report), $fe/$ff (joystick 0/1)
ikbd_lengths:	dc.b	7,5,2,2,2,2,6,2,1,1
ikbd_cmd_joy:	dc.b	$14
ikbd_cmd_mouse: dc.b	$08
; keys of rows 1-3 of the joypad (bits 8, 9, 10, 11 of $ff9202) -> bit number in pad_keys
pad_keymap:	dc.b	10,7,4,1, 0,8,5,2, 11,9,6,3
	even

	section	bss
cmd_slot:	ds.l	1		; slot of cmd_vbl in the TOS VBL queue (0: none)
cmd_poll:	ds.l	1		; controls poll routine (routine -> d0.b; default controls_now)
cmd_life:	ds.w	1		; VBLs of polling left (reset to CMD_LIFE at each read by the game)
cmd_accum:	ds.b	1		; controls polled since the last read by the game
	even
ikbd_old:	ds.l	1
keys:		ds.b	128
joy1:		ds.b	1
pad:		ds.b	1		; joypad of port A, in joy1 format (read_pad)
pad_buttons:	ds.b	1
	even
pad_keys:	ds.w	1
ikbd_left:	ds.b	1
ikbd_type:	ds.b	1
	even

	section	text
