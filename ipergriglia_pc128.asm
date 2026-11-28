*****************************************************************************
* SUN STAR (PC128 Olivetti Prodest / Thomson MO6 - Motorola 6809)
* Standalone assembly source (single binary < $A000, no external banks).
*
* Assemble with:
*   lwasm --decb --6809 -o sunstar.bin ipergriglia_pc128.asm
*
* Verified PC128 / MO6 hardware conventions:
*   Video mode $A7DC=$7B (160x200, 16 colors, 40 bytes/row per bank A/B)
*   Bank A ($A7C0 bit0=1): pixels 0-1 (high/low nibble)
*   Bank B ($A7C0 bit0=0): pixels 2-3 (high/low nibble)
*   Palette $A7DB=0, 32 writes to $A7DA: (G<<4)|R, B
*   VBL $A7E7 bit7, 50 Hz IRQ vector $2061, Joystick $A7CC/$A7CD, SN76489 $A7FF
*****************************************************************************

CODE_ORG	EQU	$3200
STACK_TOP	EQU	$31FF

VRAM		EQU	$0000
VROW		EQU	40
SCRH		EQU	200
SYSA_REG	EQU	$A7C0
GA_MODE		EQU	$A7DC
PAL_IDX		EQU	$A7DB
PAL_DATA	EQU	$A7DA
PIA_VBL		EQU	$A7E7
PIA_PRA		EQU	$A7CC
PIA_PRB		EQU	$A7CD
PIA_CRA		EQU	$A7CE
PIA_CRB		EQU	$A7CF
IRQVEC		EQU	$2061
SYSA_INIT	EQU	$00

* Joystick masks (active high after COMA in READJOY)
JU		EQU	1
JD		EQU	2
JL		EQU	4
JR		EQU	8
JF		EQU	16

* Palette indices
C_BLK		EQU	0		; Black
C_WHT		EQU	1		; White (Distruttore / Laser / Highlight)
C_CYN		EQU	2		; Light Cyan (Bevel / Scanner border)
C_BLU		EQU	3		; Indigo Blue (Frame / 7777 Border)
C_VIO		EQU	4		; Periwinkle Violet (Text / Frame trim)
C_BRN		EQU	5		; Red-Brown (Walls / ENG top / Speed idle)
C_YEL		EQU	6		; Pale Yellow-Green (3D Grid / Speed / Player)
C_GRN		EQU	7		; Bright Green (Crystals / CRY bar / Logo top)
C_AQA		EQU	8		; Bright Aqua (Accent)
C_RED		EQU	9		; Red (Damage / Low energy warning)
C_ORG		EQU	10		; Orange (Warp Cell exit)
C_OLV		EQU	11		; Olive Yellow-Brown (Title outer solar halo)

* Tile IDs in MAPBUF (32x32)
T_EMPTY		EQU	0
T_WALL		EQU	1
T_BORDER	EQU	2
T_CRIST		EQU	3
T_EXIT		EQU	4

* Game states
GS_READY	EQU	0
GS_WARP		EQU	1
GS_MAXE		EQU	2
GS_PLAY		EQU	3
GS_PHASEWIN	EQU	4
GS_GAMEOVER	EQU	5

* Sound IDs
SFX_LASER	EQU	0
SFX_CRIST	EQU	1
SFX_COLL	EQU	2
SFX_WARP	EQU	3
SFX_PHASE	EQU	4
SFX_OVER	EQU	5
SFX_EXPL	EQU	6
SFX_BUMP	EQU	7
SFX_ACCEL	EQU	8
SFX_DECEL	EQU	9

PSG_REG		EQU	$A7FF		; SN76489AN PSG write port

*---------------------------------------------------------------- Direct Page ($3000-$30FF)
DP_BASE		EQU	$3000
		SETDP	$30

SYS_A		EQU	DP_BASE+0
TICKSEEN	EQU	DP_BASE+1
JOY		EQU	DP_BASE+2
OLDJOY		EQU	DP_BASE+3
SNDPTR		EQU	DP_BASE+4	; 2B
SNDPRI		EQU	DP_BASE+6
SPH		EQU	DP_BASE+7	; 2B
SINC		EQU	DP_BASE+9	; 2B
SAMP		EQU	DP_BASE+11
SBASE		EQU	DP_BASE+12
SWAVE		EQU	DP_BASE+13
SLFSR		EQU	DP_BASE+14	; 2B

GSTATE		EQU	DP_BASE+16
PHASE		EQU	DP_BASE+17
GTIMER		EQU	DP_BASE+18
MSG_TMR		EQU	DP_BASE+19
MSG_ID		EQU	DP_BASE+20
INVULN		EQU	DP_BASE+21
FLASH_C		EQU	DP_BASE+22
NEWREC		EQU	DP_BASE+23

PX		EQU	DP_BASE+24
PY		EQU	DP_BASE+25
PDIR		EQU	DP_BASE+26	; 0=N, 1=E, 2=S, 3=W
SPEED		EQU	DP_BASE+27	; 1..6
ZPHASE		EQU	DP_BASE+28	; 0..7
XPHASE		EQU	DP_BASE+29	; signed -40..+40 px horizon pan/lean
TURNCNT		EQU	DP_BASE+30
MOVECNT		EQU	DP_BASE+31
ENERGY		EQU	DP_BASE+32	; 0..99
ENETICK		EQU	DP_BASE+33
CRIST_CNT	EQU	DP_BASE+34
EXIT_X		EQU	DP_BASE+35
EXIT_Y		EQU	DP_BASE+36
AXIS_HL		EQU	DP_BASE+37	; 0=none, 1=left, 2=fwd, 3=right
WARP_Y		EQU	DP_BASE+38
HALF_SEL	EQU	DP_BASE+39

LAS_ACT		EQU	DP_BASE+40
LAS_X		EQU	DP_BASE+41
LAS_Y		EQU	DP_BASE+42
LAS_DIR		EQU	DP_BASE+43
LAS_DIST	EQU	DP_BASE+44

ENEM_TMR	EQU	DP_BASE+45
FIRE_CD		EQU	DP_BASE+46
ANIM_T		EQU	DP_BASE+47

* 4 enemies x 4 bytes (EX, EY, EDIR, ERSP) = 16 bytes
ENEMIES		EQU	DP_BASE+48	; +48..+63
* Previous minimap positions for erase: player(2) + 4 enemies(8) = 10 bytes
OLD_PX		EQU	DP_BASE+64
OLD_PY		EQU	DP_BASE+65
OLD_EN		EQU	DP_BASE+66	; 8 bytes (+66..+73)

* 8-digit ASCII score & record
SCORE_D		EQU	DP_BASE+74	; 8 bytes (+74..+81)
RECORD_D	EQU	DP_BASE+82	; 8 bytes (+82..+89)

* 3D floor visibility table: 5 depth rows x 5 lanes = 25 bytes
ROW_COLS	EQU	DP_BASE+90	; +90..+114

* 3D scanline renderer scratch
SPAN_C		EQU	DP_BASE+115	; 5 bytes (+115..+119)
SPAN_P		EQU	DP_BASE+120	; 4 bytes (+120..+123) boundary pairs p1..p4
; ATTENZIONE: SPAN_P deve restare = SPAN_C+5 (usato da RENDER_BANK_LINE)
CUR_Y		EQU	DP_BASE+124
Y_END		EQU	DP_BASE+125
Z_EFF		EQU	DP_BASE+126
PREV_ZROW	EQU	DP_BASE+127
WAS_GRID	EQU	DP_BASE+128
SPAN_COL	EQU	DP_BASE+129
FILL_LEN	EQU	DP_BASE+130
BANK_CUR	EQU	DP_BASE+131
ROW_VRAM	EQU	DP_BASE+132	; 2B
LINE_PTR	EQU	DP_BASE+134	; 2B
TILE_PTR	EQU	DP_BASE+136	; 2B

* Text / Drawing scratch
TX_X		EQU	DP_BASE+138	; char col 0..39
TX_Y		EQU	DP_BASE+139	; pixel y
TX_COL		EQU	DP_BASE+140	; color 1..15
TMP		EQU	DP_BASE+141
TMP2		EQU	DP_BASE+142
TMP3		EQU	DP_BASE+143
TMP4		EQU	DP_BASE+144
TMPW		EQU	DP_BASE+145	; 2B
PTR		EQU	DP_BASE+147	; 2B
PTR2		EQU	DP_BASE+149	; 2B
STR_P		EQU	DP_BASE+151	; 2B
TMP5		EQU	DP_BASE+153
TURN_DIR	EQU	DP_BASE+154
SEAM_X		EQU	DP_BASE+155	; 4B (+155..+158)

* Extended-only globals (outside DP, at end of program)
		ORG	CODE_ORG

*****************************************************************************
* BOOT & MAIN 50 HZ SPLIT-TICK LOOP
*****************************************************************************
START		ORCC	#$50
		LDS	#STACK_TOP
		LDA	#$30
		TFR	A,DP
		LDX	#DP_BASE
		CLRA
ST_CLRDP	STA	,X+
		CMPX	#$3100
		BNE	ST_CLRDP

		CLR	>TICK
		CLR	>SPUR

		LDX	#RECORD_D
		LDB	#8
		LDA	#'0'
ST_REC		STA	,X+
		DECB
		BNE	ST_REC

		JSR	VIDEOINIT
		JSR	JOYINIT
		JSR	SNDINIT
		JSR	INSTALLIRQ
		ANDCC	#$AF		; enable IRQ

		JSR	ENTER_READY

MAIN_LOOP	LDA	GSTATE
		CMPA	#GS_WARP
		BEQ	ML_3D
		CMPA	#GS_PLAY
		BEQ	ML_3D

* Non-3D states (READY, MAXE, PHASEWIN, GAMEOVER): 1 tick per frame
		JSR	WAITVBL
		JSR	SNDTICK
		JSR	READJOY
		JSR	STEP_STATE
		BRA	MAIN_LOOP

* 3D active states (WARP, PLAY): split 56 scanlines across 2x20ms ticks -> 50Hz audio, 25fps 3D!
ML_3D		JSR	WAITVBL
		JSR	SNDTICK
		LDA	#28
		LDB	#56
		JSR	DRAW_3D_BAND	; Top half: y=28..55

		JSR	WAITVBL
		JSR	SNDTICK
		LDA	#56
		LDB	#84
		JSR	DRAW_3D_BAND	; Bottom half: y=56..83

		JSR	READJOY
		JSR	STEP_STATE
		BRA	MAIN_LOOP

*****************************************************************************
* HARDWARE INITIALIZATION, VBL, JOYSTICK, IRQ
*****************************************************************************
SELBANK_A	PSHS	A
		LDA	SYS_A
		ORA	#$01
		STA	SYS_A
		STA	SYSA_REG
		PULS	A,PC

SELBANK_B	PSHS	A
		LDA	SYS_A
		ANDA	#$FE
		STA	SYS_A
		STA	SYSA_REG
		PULS	A,PC

VIDEOINIT	LDA	#$7B
		STA	GA_MODE
		LDA	#0
		STA	PAL_IDX
		LDX	#PALETTE
		LDB	#32
VI_PAL		LDA	,X+
		STA	PAL_DATA
		DECB
		BNE	VI_PAL
		LDA	#SYSA_INIT
		STA	SYS_A
		JSR	SELBANK_A
		BSR	CLRBANK
		JSR	SELBANK_B
CLRBANK		LDX	#VRAM
		LDD	#0
CB_L		STD	,X++
		CMPX	#8000
		BNE	CB_L
		RTS

JOYINIT		LDA	PIA_CRA
		ORA	#4
		STA	PIA_CRA
		LDA	PIA_CRB
		ORA	#4
		STA	PIA_CRB
		RTS

READJOY		LDA	JOY
		STA	OLDJOY
		LDA	PIA_PRA
		COMA
		ANDA	#$0F
		LDB	PIA_PRB
		BITB	#$40
		BNE	RJ_X
		ORA	#JF
RJ_X		STA	JOY
		RTS

INSTALLIRQ	PSHS	CC
		ORCC	#$50
		LDX	IRQVEC
		CMPX	#IRQHOOK
		BEQ	II_X
		STX	>OLDIRQ
		LDX	#IRQHOOK
		STX	IRQVEC
II_X		PULS	CC,PC

IRQHOOK		PSHS	CC,A
		LDA	>PIA_CRA
		ORA	>PIA_CRB
		ANDA	#$C0
		BEQ	IH_NORM
		LDA	>PIA_PRA
		LDA	>PIA_PRB
		INC	>SPUR
		PULS	CC,A
		RTI
IH_NORM		INC	>TICK
		PULS	CC,A
		JMP	[>OLDIRQ]

WAITVBL		LDA	>TICK
		SUBA	TICKSEEN
		CMPA	#2
		BHS	WV_GO
WV_L		LDA	PIA_VBL
		BITA	#$80
		BNE	WV_L
WV_O		LDA	PIA_VBL
		BITA	#$80
		BEQ	WV_O
WV_GO		LDA	>TICK
		STA	TICKSEEN
		RTS

*****************************************************************************
* SN76489AN PSG SOUND ENGINE ($A7FF, 50 Hz frame-driven)
*****************************************************************************
SNDINIT		BSR	PSG_MUTE
		CLR	SNDPRI
		CLR	SWAVE
		LDX	#0
		STX	SNDPTR
		RTS

PSG_MUTE	LDA	#$9F
		STA	>PSG_REG
		NOP
		NOP
		LDA	#$BF
		STA	>PSG_REG
		NOP
		NOP
		LDA	#$DF
		STA	>PSG_REG
		NOP
		NOP
		LDA	#$FF
		STA	>PSG_REG
		RTS

SNDPLAY		PSHS	A,B,X
		TFR	A,B
		LDX	#SFXPRI
		LDA	B,X
		CMPA	SNDPRI
		BLO	SP_X
		STA	SNDPRI
		ASLB
		LDX	#SFXTAB
		LDX	B,X
		STX	SNDPTR
		CLR	SWAVE
		BSR	PSG_MUTE
SP_X		PULS	A,B,X,PC

SNDTICK		LDX	SNDPTR
		BEQ	ST_IDLE
		LDB	,X+
		CMPB	#$FF
		BEQ	ST_END
		TSTB
		BEQ	ST_HOLD
ST_LP		LDA	,X+
		STA	>PSG_REG
		NOP
		NOP
		NOP
		DECB
		BNE	ST_LP
ST_HOLD		STX	SNDPTR
ST_RTS		RTS
ST_END		BSR	PSG_MUTE
		LDX	#0
		STX	SNDPTR
		CLR	SNDPRI
		CLR	SWAVE
		RTS

* Noise-channel thruster rumble during active flight (Ch3 clocked by Tone 2 via $E7)
ST_IDLE		LDA	GSTATE
		CMPA	#GS_PLAY
		BEQ	ST_THRUST
		TST	SWAVE
		BEQ	ST_RTS
		CLR	SWAVE
		JSR	PSG_MUTE
		RTS
ST_THRUST	LDA	SPEED
		CMPA	SWAVE
		BEQ	ST_RTS
		STA	SWAVE
		DECA
		ASLA
		ASLA			; (SPEED - 1) * 4
		LDX	#THRUST_TBL
		LEAX	A,X
		LDA	#$E7		; White noise clocked by Tone 2
		STA	>PSG_REG
		NOP
		NOP
		LDB	#4
ST_THLP		LDA	,X+
		STA	>PSG_REG
		NOP
		NOP
		NOP
		DECB
		BNE	ST_THLP
		RTS

*****************************************************************************
* STATE MACHINE
*****************************************************************************
STEP_STATE	INC	ANIM_T
		LDA	GSTATE
		BEQ	SS_READY
		CMPA	#GS_WARP
		LBEQ	SS_WARP
		CMPA	#GS_MAXE
		LBEQ	SS_MAXE
		CMPA	#GS_PLAY
		LBEQ	SS_PLAY
		CMPA	#GS_PHASEWIN
		LBEQ	SS_PWIN
		LBRA	SS_GOVER

* ---- READY: press Fire to launch Warp
SS_READY	LDA	JOY
		EORA	OLDJOY
		ANDA	JOY
		BITA	#JF
		BEQ	SSR_IDLE
		JSR	START_NEW_GAME
SSR_IDLE	RTS

* ---- START NEW GAME -> Enter WARP intro (Fase 00)
START_NEW_GAME	LDX	#SCORE_D
		LDB	#8
		LDA	#'0'
SNG_Z		STA	,X+
		DECB
		BNE	SNG_Z
		CLR	PHASE
		CLR	ENERGY
		CLR	CRIST_CNT
		CLR	NEWREC
		LDA	#1
		STA	SPEED
		CLR	ZPHASE
		CLR	XPHASE
		CLR	TURN_DIR
		CLR	LAS_ACT
		LDA	#28
		STA	WARP_Y

		JSR	DRAW_COCKPIT
		JSR	CLEAR_SCANNER
		JSR	CLEAR_MINIMAP
		JSR	DRAW_SHIP_CENTER
		JSR	UPDATE_SCORE_UI
		JSR	UPDATE_SPEED_UI
		JSR	UPDATE_TELEM_UI

		LDA	#GS_WARP
		STA	GSTATE
		LDA	#60
		STA	GTIMER
		LDA	#MSG_WARP
		JSR	SET_MSG
		LDA	#SFX_WARP
		JSR	SNDPLAY
		JSR	PREP_WARP_GRID
		RTS

ENTER_READY	CLR	PHASE
		CLR	ENERGY
		CLR	CRIST_CNT
		LDA	#1
		STA	SPEED
		CLR	ZPHASE
		CLR	XPHASE
		CLR	TURN_DIR
		CLR	LAS_ACT
		JSR	DRAW_TITLE_SCREEN
		CLR	GSTATE
		RTS

* ---- WARP INTRO (SUPER VELOCITA ATTIVATA)
SS_WARP		LDA	ZPHASE
		ADDA	SPEED
		ANDA	#7
		STA	ZPHASE

		LDA	GTIMER
		BITA	#7
		BNE	SW_NS
		LDA	SPEED
		CMPA	#5
		BHS	SW_NS
		INC	SPEED
		JSR	UPDATE_SPEED_UI
SW_NS		LDA	GTIMER
		BITA	#15
		BNE	SW_NE
		LDA	ENERGY
		CMPA	#4
		BHS	SW_NE
		INC	ENERGY
		JSR	UPDATE_TELEM_UI
SW_NE		; Move yellow blip upward on right minimap
		LDA	WARP_Y
		CMPA	#3
		BLS	SW_BLIP
		LDA	GTIMER
		BITA	#1
		BNE	SW_BLIP
		DEC	WARP_Y
SW_BLIP		JSR	DRAW_WARP_MINIMAP
		JSR	PREP_WARP_GRID

		DEC	GTIMER
		BNE	SW_RTS

		; Enter MAX ENERGIA state
		LDA	#GS_MAXE
		STA	GSTATE
		LDA	#35
		STA	GTIMER
		LDA	#1
		STA	SPEED
		JSR	UPDATE_SPEED_UI
		LDA	#MSG_MAXE
		JSR	SET_MSG
		JSR	PREP_MAXE_GRID
		LDA	#28
		LDB	#84
		JSR	DRAW_3D_BAND
		JSR	DRAW_MAXE_SCANNER
SW_RTS		RTS

* ---- MAX ENERGIA brief pause before Fase 01
SS_MAXE		LDA	ENERGY
		CMPA	#70
		BHS	SME_WAIT
		ADDA	#5
		CMPA	#70
		BLS	SME_ST
		LDA	#70
SME_ST		STA	ENERGY
		JSR	UPDATE_TELEM_UI
SME_WAIT	DEC	GTIMER
		BNE	SME_RTS
		LDA	#1
		STA	PHASE
		JSR	LOAD_PHASE
		LDA	#GS_PLAY
		STA	GSTATE
		LDA	#MSG_PHASE
		JSR	SET_MSG
		LDA	#SFX_PHASE
		JSR	SNDPLAY
SME_RTS		RTS

* ---- ACTIVE GAMEPLAY (GS_PLAY)
SS_PLAY		TST	INVULN
		BEQ	SP_NOINV
		DEC	INVULN
SP_NOINV	TST	FIRE_CD
		BEQ	SP_NOFCD
		DEC	FIRE_CD
SP_NOFCD	CLR	AXIS_HL
		TST	TURN_DIR
		BEQ	SP_CHKTN
		; Blazing 2-step (80ms) 90-degree snap turn sweep & banking (+/-24 px)
		LDA	TURN_DIR
		BPL	SP_HL_R
		LDA	#1
		BRA	SP_HL_ST
SP_HL_R		LDA	#3
SP_HL_ST	STA	AXIS_HL
		DEC	TURNCNT
		LDA	TURNCNT
		BEQ	SP_TNDONE
		; Commit PDIR and flip XPHASE to settle (+24 right, -24 left)
		LDA	PDIR
		ADDA	TURN_DIR
		ANDA	#3
		STA	PDIR
		LDA	#24
		TST	TURN_DIR
		BPL	SP_TNSET
		NEGA
SP_TNSET	STA	XPHASE
		BRA	SP_CHKFWD
SP_TNDONE	CLR	XPHASE
		CLR	TURN_DIR
		BRA	SP_CHKFWD

SP_CHKTN	; Start blazing 80ms 90-deg turn on JL / JR
		LDA	JOY
		BITA	#JL
		BEQ	SP_CHKR
		LDA	#-1
		STA	TURN_DIR
		LDA	#2
		STA	TURNCNT
		LDA	#24
		STA	XPHASE
		LDA	#1
		STA	AXIS_HL
		BRA	SP_CHKFWD

SP_CHKR		BITA	#JR
		BEQ	SP_CHKFWD
		LDA	#1
		STA	TURN_DIR
		LDA	#2
		STA	TURNCNT
		LDA	#-24
		STA	XPHASE
		LDA	#3
		STA	AXIS_HL

SP_CHKFWD	; Speed up/down with noise-channel acceleration SFX
		LDA	JOY
		EORA	OLDJOY
		ANDA	JOY
		BITA	#JU
		BEQ	SP_CHKDN
		LDA	SPEED
		CMPA	#6
		BHS	SP_MV
		INC	SPEED
		JSR	UPDATE_SPEED_UI
		LDA	#SFX_ACCEL
		JSR	SNDPLAY
		BRA	SP_MV
SP_CHKDN	BITA	#JD
		BEQ	SP_MV
		LDA	SPEED
		CMPA	#1
		BLS	SP_MV
		DEC	SPEED
		JSR	UPDATE_SPEED_UI
		LDA	#SFX_DECEL
		JSR	SNDPLAY

SP_MV		; Advance forward ZPHASE by SPEED (paused during 2-tick snap turns)
		LDA	AXIS_HL
		BNE	SP_NOHL
		LDA	#2
		STA	AXIS_HL
SP_NOHL		TST	TURN_DIR
		BNE	SP_FIRE
		LDA	ZPHASE
		ADDA	SPEED
		CMPA	#8
		BLO	SP_ZOK
		SUBA	#8
		STA	ZPHASE
		JSR	TRY_MOVE_FWD
		BRA	SP_FIRE
SP_ZOK		STA	ZPHASE

SP_FIRE		; Fire laser bolt on JF
		LDA	JOY
		BITA	#JF
		BEQ	SP_LAS_STEP
		TST	FIRE_CD
		BNE	SP_LAS_STEP
		TST	LAS_ACT
		BNE	SP_LAS_STEP
		LDA	PX
		STA	LAS_X
		LDA	PY
		STA	LAS_Y
		LDA	PDIR
		STA	LAS_DIR
		LDA	#1
		STA	LAS_ACT
		LDA	#6
		STA	LAS_DIST
		LDA	#6
		STA	FIRE_CD
		LDA	#SFX_LASER
		JSR	SNDPLAY

SP_LAS_STEP	TST	LAS_ACT
		BEQ	SP_ENEM
		JSR	STEP_LASER

SP_ENEM		INC	ENEM_TMR
		LDA	ENEM_TMR
		CMPA	#7
		BLO	SP_EDRAW
		CLR	ENEM_TMR
		JSR	STEP_ENEMIES

SP_EDRAW	; Energy drain over time (~1 per 28 game frames, faster at speed>=4)
		INC	ENETICK
		LDB	#28
		LDA	SPEED
		CMPA	#4
		BLO	SP_ED1
		LDB	#18
SP_ED1		CMPB	ENETICK
		BHI	SP_CHK_COL
		CLR	ENETICK
		LDA	ENERGY
		BEQ	SP_GAMEOVER
		DECA
		STA	ENERGY
		BEQ	SP_GAMEOVER
		JSR	UPDATE_TELEM_UI

SP_CHK_COL	JSR	CHECK_ENEMY_HIT
		LDA	ENERGY
		BEQ	SP_GAMEOVER

		; Check if message timer expired
		TST	MSG_TMR
		BEQ	SP_HUD
		DEC	MSG_TMR

SP_HUD		JSR	UPDATE_TOPBAR
		JSR	DRAW_SCANNER_9X9
		JSR	UPDATE_MINIMAP_DOTS
		JSR	PREP_3D_GRID
		RTS

SP_GAMEOVER	JSR	ENTER_GAMEOVER
		RTS

* ---- PHASE WIN TRANSITION
SS_PWIN		LDA	GTIMER
		BITA	#3
		BNE	SPW_NEXT
		LDA	#$11
		BITA	GTIMER
		BEQ	SPW_F1
		LDA	#C_WHT
		BRA	SPW_F2
SPW_F1		LDA	#C_YEL
SPW_F2		JSR	FLASH_3D_FLOOR
SPW_NEXT	DEC	GTIMER
		BNE	SPW_RTS
		INC	PHASE
		LDA	PHASE
		CMPA	#10
		BLO	SPW_L
		LDA	#1
		STA	PHASE
SPW_L		JSR	LOAD_PHASE
		LDA	#GS_PLAY
		STA	GSTATE
		LDA	#MSG_PHASE
		JSR	SET_MSG
SPW_RTS		RTS

* ---- GAME OVER CURTAIN + RETRY
SS_GOVER	LDA	GTIMER
		BEQ	SGO_WAIT
		DEC	GTIMER
		CMPA	#28
		BHI	SGO_CURT
		CMPA	#28
		BEQ	SGO_LOGO
		CMPA	#1
		BEQ	SGO_MSG
		RTS
SGO_CURT	JSR	DRAW_GOVER_CURTAIN
		RTS
SGO_LOGO	JSR	DRAW_GOVER_EMBLEM
		RTS
SGO_MSG		JSR	DRAW_RETRY_PROMPT
		RTS

SGO_WAIT	LDA	JOY
		EORA	OLDJOY
		ANDA	JOY
		BITA	#JF
		BEQ	SGO_RTS
		JSR	START_NEW_GAME
SGO_RTS		RTS

*****************************************************************************
* PLAYER MOVEMENT, LASER & ENEMY LOGIC
*****************************************************************************
* Returns B = tile value at (A=X, B=Y) in MAPBUF
GET_TILE	PSHS	A,X
		ANDB	#$1F
		LDA	#32
		MUL
		LDX	#MAPBUF
		LEAX	D,X
		LDA	,S
		ANDA	#$1F
		LDB	A,X
		PULS	A,X,PC

* Sets tile TMP at (A=X, B=Y) in MAPBUF
SET_TILE	PSHS	A,B,X
		ANDB	#$1F
		LDA	#32
		MUL
		LDX	#MAPBUF
		LEAX	D,X
		LDA	,S
		ANDA	#$1F
		LDB	TMP
		STB	A,X
		PULS	A,B,X,PC

* Compute forward delta in (A=dx, B=dy) for direction in A (0=N,1=E,2=S,3=W)
DIR_DELTA	ANDA	#3
		BEQ	DD_N
		CMPA	#1
		BEQ	DD_E
		CMPA	#2
		BEQ	DD_S
		LDA	#-1
		CLRB
		RTS
DD_N		CLRA
		LDB	#-1
		RTS
DD_E		LDA	#1
		CLRB
		RTS
DD_S		CLRA
		LDB	#1
		RTS

TRY_MOVE_FWD	LDA	PDIR
		BSR	DIR_DELTA
		ADDA	PX
		ADDB	PY
		STA	TMP2
		STB	TMP3
		BSR	GET_TILE
		CMPB	#T_WALL
		BEQ	TMF_WALL
		CMPB	#T_BORDER
		BEQ	TMF_WALL

		LDA	TMP2
		STA	PX
		LDA	TMP3
		STA	PY

		CMPB	#T_CRIST
		BEQ	TMF_CRIST
		CMPB	#T_EXIT
		BEQ	TMF_EXIT
		RTS

TMF_WALL	CLR	ZPHASE
		LDA	SPEED
		CMPA	#4
		BLO	TMF_W2
		LDA	#1
		STA	SPEED
		JSR	UPDATE_SPEED_UI
		LDA	ENERGY
		BEQ	TMF_W2
		DECA
		STA	ENERGY
		JSR	UPDATE_TELEM_UI
TMF_W2		LDA	#SFX_BUMP
		JSR	SNDPLAY
		RTS

TMF_CRIST	CLR	TMP
		LDA	PX
		LDB	PY
		JSR	SET_TILE
		INC	CRIST_CNT
		LDA	ENERGY
		ADDA	#8
		CMPA	#99
		BLS	TMF_CE
		LDA	#99
TMF_CE		STA	ENERGY
		LDD	#100
		JSR	ADD_SCORE
		JSR	UPDATE_SCORE_UI
		JSR	UPDATE_TELEM_UI
		LDA	CRIST_CNT
		CMPA	#10
		BEQ	TMF_ARMED
		LDA	#MSG_CRIST
		JSR	SET_MSG
		LDA	#SFX_CRIST
		JSR	SNDPLAY
		RTS
TMF_ARMED	LDA	#MSG_ARMED
		JSR	SET_MSG
		LDA	#SFX_PHASE
		JSR	SNDPLAY
		RTS

TMF_EXIT	LDA	CRIST_CNT
		CMPA	#10
		BHS	TMF_EXIT_WIN
		LDA	#MSG_NEEDCRY
		JSR	SET_MSG
		LDA	#SFX_BUMP
		JSR	SNDPLAY
		RTS
TMF_EXIT_WIN	LDD	#500
		JSR	ADD_SCORE
		LDA	ENERGY
		LDB	#10
		MUL
		JSR	ADD_SCORE
		JSR	UPDATE_SCORE_UI
		LDA	#GS_PHASEWIN
		STA	GSTATE
		LDA	#40
		STA	GTIMER
		LDA	#MSG_PHASE
		JSR	SET_MSG
		LDA	#SFX_PHASE
		JSR	SNDPLAY
		RTS

STEP_LASER	LDA	LAS_DIST
		CMPA	#6
		BEQ	SL_ONE		; Launch tick: step 1 tile (LAS_DIST -> 5)
		BSR	SL_ONE		; Flight ticks: fast 2-tile/frame bolt
		TST	LAS_ACT
		BEQ	SL_RTS
SL_ONE		LDA	LAS_DIR
		JSR	DIR_DELTA
		ADDA	LAS_X
		ADDB	LAS_Y
		STA	LAS_X
		STB	LAS_Y
		JSR	GET_TILE
		CMPB	#T_WALL
		BEQ	SL_OFF
		CMPB	#T_BORDER
		BEQ	SL_OFF
		CMPB	#T_EXIT
		BNE	SL_ENEMY
		LDA	CRIST_CNT
		CMPA	#10
		BLO	SL_NEEDCRY
		CLR	LAS_ACT
		BRA	TMF_EXIT_WIN
SL_NEEDCRY	LDA	#MSG_NEEDCRY
		JSR	SET_MSG
		LDA	#SFX_BUMP
		JSR	SNDPLAY
		BRA	SL_OFF

SL_ENEMY	; Check enemy hit
		LDX	#ENEMIES
		LDB	#4
SL_ELP		TST	3,X
		BNE	SL_ENX
		LDA	,X
		CMPA	LAS_X
		BNE	SL_ENX
		LDA	1,X
		CMPA	LAS_Y
		BEQ	SL_HIT
SL_ENX		LEAX	4,X
		DECB
		BNE	SL_ELP

		DEC	LAS_DIST
		BEQ	SL_OFF
SL_RTS		RTS

SL_HIT		LDA	#25
		STA	3,X		; respawn delay
		; Convert empty tile at (LAS_X, LAS_Y) into collectible green crystal
		LDA	LAS_X
		LDB	LAS_Y
		JSR	GET_TILE
		CMPB	#T_EMPTY
		BNE	SL_NOSPAWN
		LDA	#T_CRIST
		STA	TMP
		LDA	LAS_X
		LDB	LAS_Y
		JSR	SET_TILE
		LDA	#C_GRN
		STA	TMP4
		LDA	LAS_X
		LDB	LAS_Y
		JSR	PLOT_MM_PIX
SL_NOSPAWN	LDD	#150
		JSR	ADD_SCORE
		JSR	UPDATE_SCORE_UI
		LDA	#MSG_KILL
		JSR	SET_MSG
		LDA	#SFX_EXPL
		JSR	SNDPLAY
SL_OFF		CLR	LAS_ACT
		RTS

STEP_ENEMIES	LDX	#ENEMIES
		LDB	#4
SE_LOOP		PSHS	B
		TST	3,X
		BEQ	SE_ACT
		DEC	3,X
		LBRA	SE_NEXT

SE_ACT		; Chase player on alternating axis or keep direction if blocked
		LDA	,X
		STA	TMP2		; ex
		LDA	1,X
		STA	TMP3		; ey
		; Try X step toward PX
		LDA	PX
		CMPA	TMP2
		BEQ	SE_TRYY
		BLO	SE_XM
		INC	TMP2
		BRA	SE_CHKX
SE_XM		DEC	TMP2
SE_CHKX		LDA	TMP2
		LDB	TMP3
		JSR	GET_TILE
		CMPB	#T_WALL
		BEQ	SE_RESX
		CMPB	#T_BORDER
		BEQ	SE_RESX
		; Apply X move half the time
		LDA	ANIM_T
		BITA	#1
		BEQ	SE_APPLY
SE_RESX		LDA	,X
		STA	TMP2

SE_TRYY		LDA	PY
		CMPA	TMP3
		BEQ	SE_NEXT
		BLO	SE_YM
		INC	TMP3
		BRA	SE_CHKY
SE_YM		DEC	TMP3
SE_CHKY		LDA	TMP2
		LDB	TMP3
		JSR	GET_TILE
		CMPB	#T_WALL
		BEQ	SE_NEXT
		CMPB	#T_BORDER
		BEQ	SE_NEXT
SE_APPLY	LDA	TMP2
		STA	,X
		LDA	TMP3
		STA	1,X
SE_NEXT		LEAX	4,X
		PULS	B
		DECB
		BNE	SE_LOOP
		RTS

CHECK_ENEMY_HIT	TST	INVULN
		BNE	CEH_RTS
		LDX	#ENEMIES
		LDB	#4
CEH_LP		TST	3,X
		BNE	CEH_NX
		LDA	,X
		CMPA	PX
		BNE	CEH_NX
		LDA	1,X
		CMPA	PY
		BEQ	CEH_BOOM
CEH_NX		LEAX	4,X
		DECB
		BNE	CEH_LP
CEH_RTS		RTS

CEH_BOOM	LDA	#25
		STA	INVULN
		LDA	#18
		STA	3,X		; knock enemy into respawn cooldown
		LDA	ENERGY
		SUBA	#20
		BPL	CEH_OK
		CLRA
CEH_OK		STA	ENERGY
		JSR	UPDATE_TELEM_UI
		LDA	#MSG_COLL
		JSR	SET_MSG
		LDA	#SFX_COLL
		JSR	SNDPLAY
		LDA	#C_WHT
		JSR	FLASH_3D_FLOOR
		RTS

*****************************************************************************
* LOAD PHASE (Unpacks 256-byte map into 1024-byte MAPBUF + places Crystals/Exit/Enemies)
*****************************************************************************
LOAD_PHASE	CLR	ZPHASE
		CLR	XPHASE
		CLR	TURN_DIR
		CLR	LAS_ACT
		CLR	CRIST_CNT
		CLR	INVULN
		LDA	#1
		STA	SPEED
		LDA	#70
		STA	ENERGY

		; Map index = (PHASE - 1) mod 3
		LDA	PHASE
		DECA
LP_MOD		CMPA	#3
		BLO	LP_GOT
		SUBA	#3
		BRA	LP_MOD
LP_GOT		STA	TMP4
		LDX	#PHASE_MAPS
		ASLA
		LDX	A,X
		LDY	#MAPBUF
		LDB	#0		; 256 packed bytes -> 1024 tiles
LP_UNP		PSHS	B
		LDA	,X+
		LDB	#4
LP_NIB		PSHS	A
		LSRA
		LSRA
		LSRA
		LSRA
		LSRA
		LSRA
		ANDA	#3
		STA	,Y+
		PULS	A
		LSLA
		LSLA
		DECB
		BNE	LP_NIB
		PULS	B
		DECB
		BNE	LP_UNP

		; Load phase metadata table
		LDA	TMP4
		ASLA
		LDX	#PHASE_META
		LDX	A,X
		LDA	,X+
		STA	PX
		LDA	,X+
		STA	PY
		LDA	,X+
		STA	PDIR
		LDA	,X+
		STA	EXIT_X
		LDA	,X+
		STA	EXIT_Y
		LDA	#T_EXIT
		STA	TMP
		LDA	EXIT_X
		LDB	EXIT_Y
		JSR	SET_TILE

		; 8 crystals
		LDB	#8
		LDA	#T_CRIST
		STA	TMP
LP_CR		LDA	,X+
		PSHS	B
		LDB	,X+
		JSR	SET_TILE
		PULS	B
		DECB
		BNE	LP_CR

		; 4 enemies (first 2 active in Fase 1, 3 in Fase 2, 4 in Fase 3+)
		LDY	#ENEMIES
		LDB	#4
		CLR	TMP2
LP_EN		LDA	,X+
		STA	,Y+
		LDA	,X+
		STA	,Y+
		CLR	,Y+		; EDIR
		LDA	TMP2
		CMPA	PHASE
		BLS	LP_EN_ACT
		LDA	#255		; inactive on lower phase if desired
		BRA	LP_EN_ST
LP_EN_ACT	CLRA
LP_EN_ST	STA	,Y+
		INC	TMP2
		DECB
		BNE	LP_EN

		; Init old minimap positions
		LDA	PX
		STA	OLD_PX
		LDA	PY
		STA	OLD_PY
		LDX	#ENEMIES
		LDY	#OLD_EN
		LDB	#4
LP_OE		LDA	,X
		STA	,Y+
		LDA	1,X
		STA	,Y+
		LEAX	4,X
		DECB
		BNE	LP_OE

		JSR	DRAW_MINIMAP_BG
		JSR	UPDATE_MINIMAP_DOTS
		JSR	DRAW_SCANNER_9X9
		JSR	UPDATE_SPEED_UI
		JSR	UPDATE_TELEM_UI
		JSR	UPDATE_SCORE_UI
		JSR	UPDATE_TOPBAR
		JSR	PREP_3D_GRID
		RTS

*****************************************************************************
* SCORE / RECORD MATH (8-digit ASCII)
*****************************************************************************
* Adds D (unsigned 16-bit) to SCORE_D and updates RECORD_D if higher
ADD_SCORE	PSHS	X,Y,U
		LDX	#SCORE_D+7
AS_LOOP		CMPD	#0
		BEQ	AS_CHKREC
		; Divide D by 10 via repeated subtraction or fast 16/8
		BSR	DIV10_D		; D = D/10, B_rem in TMP
		LDA	,X
		ADDA	TMP
		CMPA	#'9'
		BLS	AS_NO_C
		SUBA	#10
		INC	-1,X
AS_NO_C		STA	,X
		; Propagate any carry leftward
		TFR	X,Y
AS_CARRY	LDA	,Y
		CMPA	#'9'
		BLS	AS_C_DONE
		SUBA	#10
		STA	,Y
		CMPY	#SCORE_D
		BEQ	AS_C_DONE
		INC	-1,Y
		LEAY	-1,Y
		BRA	AS_CARRY
AS_C_DONE	LEAX	-1,X
		CMPX	#SCORE_D-1
		BNE	AS_LOOP

AS_CHKREC	LDX	#SCORE_D
		LDY	#RECORD_D
		LDB	#8
AS_CMP		LDA	,X+
		CMPA	,Y+
		BHI	AS_COPYREC
		BLO	AS_DONE
		DECB
		BNE	AS_CMP
		BRA	AS_DONE
AS_COPYREC	LDA	#1
		STA	NEWREC
		LDX	#SCORE_D
		LDY	#RECORD_D
		LDB	#8
AS_CPY		LDA	,X+
		STA	,Y+
		DECB
		BNE	AS_CPY
AS_DONE		PULS	X,Y,U,PC

* Divides D by 10 -> quotient in D, remainder in TMP
DIV10_D		LDY	#0
D10_L		CMPD	#10
		BLO	D10_END
		SUBD	#10
		LEAY	1,Y
		BRA	D10_L
D10_END		STB	TMP
		TFR	Y,D
		RTS

*****************************************************************************
* GAME OVER TRANSITION
*****************************************************************************
ENTER_GAMEOVER	LDA	#GS_GAMEOVER
		STA	GSTATE
		LDA	#55
		STA	GTIMER
		LDA	#MSG_GOVER_OLD
		TST	NEWREC
		BEQ	EGO_M
		LDA	#MSG_GOVER_NEW
EGO_M		JSR	SET_MSG
		LDA	#C_VIO
		JSR	FLASH_3D_FLOOR
		LDA	#SFX_OVER
		JSR	SNDPLAY
		RTS

DRAW_GOVER_CURTAIN
		; Animated 7777-style mosaic wipe sweeping across y=112..187
		LDA	#55
		SUBA	GTIMER		; 0..26
		CMPA	#10
		BHS	DGC_DONE
		; Row y = 112 + A*8
		LDB	#8
		MUL
		ADDB	#112
		STB	TMP3
		LDA	#1
		STA	TMP2		; col cx=1..38
DGC_COL		LDA	TMP2
		LDB	TMP3
		LDY	#TILE_BORDER
		JSR	DRAW_TILE_4X8
		INC	TMP2
		LDA	TMP2
		CMPA	#39
		BLO	DGC_COL
DGC_DONE	RTS

DRAW_GOVER_EMBLEM
		; Clear lower panel inside frame (cx=1..38, y=110..189)
		LDA	#110
		STA	TMP3
DGE_YR		LDX	#VRAM
		LDA	TMP3
		LDB	#40
		MUL
		LEAX	D,X
		JSR	SELBANK_A
		BSR	DGE_CLRLINE
		JSR	SELBANK_B
		BSR	DGE_CLRLINE
		INC	TMP3
		LDA	TMP3
		CMPA	#190
		BLO	DGE_YR

		; Draw geometric diamond emblem in center (cx=15..24, y=132..163)
		LDB	#0
DGE_DLP		LDX	#EMBLEM_ROWS
		LDA	B,X
		BEQ	DGE_NX
		STA	TMP2		; half-width in cols
		LDA	#20
		SUBA	TMP2
		STA	TMP		; start cx
		LDA	TMP2
		ASLA
		STA	TMP4		; count
		PSHS	B
		LDB	,S
		LDA	#8
		MUL
		ADDB	#132
		STB	TMP3		; y
DGE_TILE	LDA	TMP
		LDB	TMP3
		LDY	#TILE_BORDER
		JSR	DRAW_TILE_4X8
		INC	TMP
		DEC	TMP4
		BNE	DGE_TILE
		PULS	B
DGE_NX		INCB
		CMPB	#4
		BLO	DGE_DLP
		RTS

DGE_CLRLINE	PSHS	X
		LEAX	1,X
		CLRA
		LDB	#38
DGE_CL1		STA	,X+
		DECB
		BNE	DGE_CL1
		PULS	X,PC

DRAW_RETRY_PROMPT
		; Clear emblem area and draw centered prompt
		LDA	#128
		STA	TMP3
DRP_CLR		LDX	#VRAM
		LDA	TMP3
		LDB	#40
		MUL
		LEAX	D,X
		JSR	SELBANK_A
		BSR	DGE_CLRLINE
		JSR	SELBANK_B
		BSR	DGE_CLRLINE
		INC	TMP3
		LDA	TMP3
		CMPA	#172
		BLO	DRP_CLR

		LDA	#C_VIO
		STA	TX_COL
		LDA	#4
		STA	TX_X
		LDA	#176
		STA	TX_Y
		LDX	#STR_RETRY
		JSR	DRAWSTR
		RTS

*****************************************************************************
* 3D PERSPECTIVE FLOOR RENDERER
*****************************************************************************
* Prepare 5x5 ROW_COLS for WARP intro (empty black space)
PREP_WARP_GRID	LDX	#ROW_COLS
		LDB	#25
		CLRA
PWG_L		STA	,X+
		DECB
		BNE	PWG_L
		RTS

* Prepare 5x5 ROW_COLS for MAX ENERGIA (horizon blue boundary)
PREP_MAXE_GRID	LDX	#ROW_COLS
		LDB	#20
		CLRA
PME_1		STA	,X+
		DECB
		BNE	PME_1
		LDA	#$33		; C_BLU pair
		LDB	#5
PME_2		STA	,X+
		DECB
		BNE	PME_2
		RTS

* Build ROW_COLS[z=0..4, lane=-2..+2] from PX, PY, PDIR in MAPBUF + Enemies + Laser
PREP_3D_GRID	CLR	TMP		; z = 0..4
		LDY	#ROW_COLS
P3G_Z		LDA	#-2
		STA	TMP2		; lane = -2..+2
P3G_X		; World offset from (PX,PY) given PDIR, forward f=1..5, right lane s=-2..+2
		; Matches rows f=+1..+5 ahead of ship on the 9x9 scanner 1-to-1!
		LDA	PDIR
		ANDA	#3
		BEQ	P3_N
		CMPA	#1
		BEQ	P3_E
		CMPA	#2
		BEQ	P3_S
		; West: wx = PX - f, wy = PY - s
		LDA	PX
		SUBA	TMP
		DECA
		LDB	PY
		SUBB	TMP2
		BRA	P3_SAM
P3_N		; North: wx = PX + s, wy = PY - f
		LDA	PX
		ADDA	TMP2
		LDB	PY
		SUBB	TMP
		DECB
		BRA	P3_SAM
P3_E		; East: wx = PX + f, wy = PY + s
		LDA	PX
		ADDA	TMP
		INCA
		LDB	PY
		ADDB	TMP2
		BRA	P3_SAM
P3_S		; South: wx = PX - s, wy = PY + f
		LDA	PX
		SUBA	TMP2
		LDB	PY
		ADDB	TMP
		INCB

P3_SAM		; Clamp outside 0..31 to T_BORDER
		CMPA	#32
		BHS	P3_OOB
		CMPB	#32
		BHS	P3_OOB
		STA	TMP3		; wx
		STB	TMP4		; wy

		; Check enemy overlay first (White $11)
		LDX	#ENEMIES
		LDB	#4
P3_ELP		TST	3,X
		BNE	P3_ENX
		LDA	,X
		CMPA	TMP3
		BNE	P3_ENX
		LDA	1,X
		CMPA	TMP4
		BNE	P3_ENX
		LDA	#$11		; Pure white Distruttore!
		BRA	P3_ST
P3_ENX		LEAX	4,X
		DECB
		BNE	P3_ELP

P3_MAP		LDA	TMP3
		LDB	TMP4
		JSR	GET_TILE
		CMPB	#T_EXIT
		BNE	P3_MTBL
		LDA	CRIST_CNT
		CMPA	#10
		BLO	P3_MTBL
		LDA	ANIM_T
		BITA	#4
		BEQ	P3_MTBL
		LDA	#$11		; Armed Warp Cell flashes white/orange
		BRA	P3_ST
P3_MTBL		LDX	#TILE_3D_COL
		LDA	B,X
		BRA	P3_ST

P3_OOB		LDA	#$33		; C_BLU pair
P3_ST		STA	,Y+
		INC	TMP2
		LDA	TMP2
		CMPA	#3
		LBLT	P3G_X
		INC	TMP
		LDA	TMP
		CMPA	#5
		LBLO	P3G_Z
		RTS

* Flash entire 3D floor (A = color 0..15)
FLASH_3D_FLOOR	TFR	A,B
		ASLA
		ASLA
		ASLA
		ASLA
		PSHS	B
		ORA	,S+
		STA	SPAN_COL
		LDA	#28
		STA	CUR_Y
		JSR	SELBANK_A
		BSR	F3F_BANK
		JSR	SELBANK_B
		LDA	#28
		STA	CUR_Y
		BSR	F3F_BANK
		RTS
F3F_BANK	LDA	CUR_Y
		LDB	#40
		MUL
		ADDD	#VRAM+1
		TFR	D,X
		LDA	SPAN_COL
		TFR	A,B
		PSHS	D
		LDA	#38
		STA	FILL_LEN
		PULS	D
		JSR	FILL_SPAN
		INC	CUR_Y
		LDA	CUR_Y
		CMPA	#84
		BLO	F3F_BANK
		RTS

*----------------------------------------------------------------
* DRAW_3D_BAND: renders scanlines A .. (B-1) (within 28..83)
* Splits cleanly across Tick A (28..55) and Tick B (56..83)!
*----------------------------------------------------------------
DRAW_3D_BAND	STA	CUR_Y
		STB	Y_END

		; Init PREV_ZROW from scanline CUR_Y - 1
		SUBA	#28
		BEQ	D3B_TOP
		DECA
		ASLA
		LDX	#PERSP_TBL
		LDA	A,X
		BRA	D3B_ZP
D3B_TOP		LDA	#32		; PERSP_Z_PREV for y=27
D3B_ZP		ADDA	ZPHASE
		LSRA
		LSRA
		LSRA
		CMPA	#4
		BLS	D3B_ZPOK
		LDA	#4
D3B_ZPOK	STA	PREV_ZROW

D3B_LINE_LOOP	LDA	CUR_Y
		SUBA	#28
		ASLA
		LDX	#PERSP_TBL
		LEAX	A,X
		STX	LINE_PTR

		; Row VRAM base offset = CUR_Y * 40
		LDA	CUR_Y
		LDB	#40
		MUL
		ADDD	#VRAM
		STD	ROW_VRAM

		; Compute z_eff & z_row
		LDX	LINE_PTR
		LDA	,X		; Z_Q
		ADDA	ZPHASE
		LSRA
		LSRA
		LSRA			; z_row = 0..5
		CMPA	#4
		BLS	D3B_ZR
		LDA	#4
D3B_ZR		TFR	A,B		; B = z_row (0..4)

		; Check 1-scanline horizontal grid line crossing
		CMPB	PREV_ZROW
		BEQ	D3B_TILELINE
		STB	PREV_ZROW
D3B_DRAWGRID	; Crisp 1-scanline pale yellow-green grid line across cols 1..38
		LDA	#$66		; C_YEL | C_YEL
		STA	SPAN_COL
		LDA	#38
		STA	FILL_LEN
		JSR	SELBANK_A
		LDX	ROW_VRAM
		LEAX	1,X
		JSR	FILL_SPAN
		JSR	SELBANK_B
		LDX	ROW_VRAM
		LEAX	1,X
		JSR	FILL_SPAN
		TST	LAS_ACT
		LBEQ	D3B_NEXT
		JSR	CALC_XCY
		STA	TMP5
		LBRA	D3B_CHKLAS

D3B_TILELINE	; Load 5 lane colors for z_row in B (0..4)
		LDA	#5
		MUL
		LDX	#ROW_COLS
		LEAX	D,X
		LDA	,X
		STA	SPAN_C
		LDA	1,X
		STA	SPAN_C+1
		LDA	2,X
		STA	SPAN_C+2
		LDA	3,X
		STA	SPAN_C+3
		LDA	4,X
		STA	SPAN_C+4

		JSR	CALC_XCY
		STA	TMP5

D3T_XC		; Compute 4 single-pixel diagonals SEAM_X[0..3] & pair boundaries SPAN_P[0..3]
		PSHS	A		; ,S = xc_y (40..120)
		LDX	LINE_PTR
		LDB	1,X		; W1_px (8..30)
		STB	TMP
		; x2 = xc_y - W1_px (always 26..96)
		SUBA	TMP
		STA	SEAM_X+1
		LSRA
		STA	SPAN_P+1
		; x3 = xc_y + W1_px (always 64..134)
		LDA	,S
		ADDA	TMP
		STA	SEAM_X+2
		LSRA
		STA	SPAN_P+2
		; 3 * W1_px (24..90)
		LDA	#3
		MUL
		STB	TMP2
		; x1 = xc_y - 3*W1_px (clamp >= 4 for seam, p1 >= 2)
		LDA	,S
		SUBA	TMP2
		BLO	D3T_X1OOB
		CMPA	#4
		BLO	D3T_X1OOB
		STA	SEAM_X+0
		LSRA
		STA	SPAN_P+0
		BRA	D3T_X4
D3T_X1OOB	LDA	#$FF
		STA	SEAM_X+0
		LDA	#2
		STA	SPAN_P+0
D3T_X4		; x4 = xc_y + 3*W1_px (clamp <= 155 for seam, p4 <= 78)
		LDA	,S+
		ADDA	TMP2
		BCS	D3T_X4OOB
		CMPA	#156
		BHS	D3T_X4OOB
		STA	SEAM_X+3
		LSRA
		STA	SPAN_P+3
		BRA	D3T_RENDER
D3T_X4OOB	LDA	#$FF
		STA	SEAM_X+3
		LDA	#78
		STA	SPAN_P+3

D3T_RENDER	; Render Bank A (bit 1 = 0 in pixel coords)
		JSR	SELBANK_A
		CLR	BANK_CUR
		JSR	RENDER_BANK_LINE

		; Render Bank B (bit 1 = 1 in pixel coords)
		JSR	SELBANK_B
		LDA	#1
		STA	BANK_CUR
		JSR	RENDER_BANK_LINE

		; Fast flying perspective white square laser bolt (LAS_DIST = 1..5)
D3B_CHKLAS	TST	LAS_ACT
		BEQ	D3B_NEXT
		LDA	#5
		SUBA	LAS_DIST
		BHS	D3L_IDXOK
		CLRA
D3L_IDXOK	CMPA	#4
		BLS	D3L_TBL
		LDA	#4
D3L_TBL		ASLA
		ASLA
		LDX	#LAS_BOX_TBL
		LEAX	A,X		; X -> (y_top, y_bot, p_off, w_pairs)
		LDA	CUR_Y
		CMPA	,X
		BLO	D3B_NEXT
		CMPA	1,X
		BHI	D3B_NEXT
		LDA	TMP5
		LSRA			; pC = xc_y >> 1
		SUBA	2,X		; pL = pC - p_off
		LDB	3,X		; w_pairs (1..5)
D3L_PAIRLP	PSHS	A,B
		BITA	#1
		BNE	D3L_B
		JSR	SELBANK_A
		BRA	D3L_WR
D3L_B		JSR	SELBANK_B
D3L_WR		LDA	,S
		LSRA
		TFR	A,B
		LDX	ROW_VRAM
		ABX
		LDA	#$11
		STA	,X
		PULS	A,B
		INCA
		DECB
		BNE	D3L_PAIRLP

D3B_NEXT	INC	CUR_Y
		LDA	CUR_Y
		CMPA	Y_END
		LBLO	D3B_LINE_LOOP
		RTS

; Compute banked perspective center xc_y (40..120 px) from XPHASE (-40..+40)
; Returns A = xc_y (delta up to 34 px between horizon and foreground)
CALC_XCY	LDA	XPHASE
		BEQ	CXC_ZERO
		BPL	CXC_POS
		NEGA			; ax = 1..40
		PSHS	A
		LDA	CUR_Y
		SUBA	#28		; dy = 0..55
		LDB	,S+
		MUL
		ASLB
		ROLA
		ASLB
		ROLA			; A = (ax * dy) >> 6 (0..34)
		ADDA	XPHASE		; eff = XPHASE + delta
		ADDA	#80
		RTS
CXC_POS		PSHS	A
		LDA	CUR_Y
		SUBA	#28
		LDB	,S+
		MUL
		ASLB
		ROLA
		ASLB
		ROLA			; delta (0..34)
		NEGA
		ADDA	XPHASE		; eff = XPHASE - delta
		ADDA	#80
		RTS
CXC_ZERO	LDA	#80
		RTS

; Perspective square laser bolt sizes (y_top, y_bot, p_off, w_pairs)
LAS_BOX_TBL	FCB	66,81,2,5
		FCB	55,67,2,4
		FCB	46,55,1,3
		FCB	38,44,1,2
		FCB	32,35,0,1

*----------------------------------------------------------------
* RENDER_BANK_LINE: fills cols 1..38 of current bank & stamps 1-px seams
* BANK_CUR = 0 (Bank A, even pairs) or 1 (Bank B, odd pairs)
*----------------------------------------------------------------
RENDER_BANK_LINE
		LDB	#1		; current col cursor (1..39)
		STB	TMP2
; FIX 3D: niente LDY #SPAN_P, FILL_SPAN distrugge Y
		LDU	#SPAN_C

		; 4 segments before p1..p4
		LDA	#4
		STA	TMP3
RBL_LOOP	LDA	5,U		; FIX 3D: SPAN_P[i] = SPAN_C[i]+5 (2..78)
		ADDA	#1
		SUBA	BANK_CUR
		LSRA			; end_col (1..39)
		CMPA	#39
		BLS	RBL_C1
		LDA	#39
RBL_C1		SUBA	TMP2		; len = end_col - cur_col
		BLS	RBL_NXSEG
		STA	FILL_LEN
		LDA	,U
		STA	SPAN_COL
		LDX	ROW_VRAM
		LDB	TMP2
		ABX
		JSR	FILL_SPAN
		LDA	TMP2
		ADDA	FILL_LEN
		STA	TMP2
RBL_NXSEG	LEAU	1,U
		DEC	TMP3
		BNE	RBL_LOOP

		; Final segment up to col 39
		LDA	#39
		SUBA	TMP2
		BLS	RBL_SEAMS
		STA	FILL_LEN
		LDA	,U
		STA	SPAN_COL
		LDX	ROW_VRAM
		LDB	TMP2
		ABX
		JSR	FILL_SPAN

RBL_SEAMS	; Stamp crisp 1-pixel diagonal grid lines (C_YEL = 6) using SEAM_X[0..3]
		LDY	#SEAM_X
		LDA	#4
		STA	TMP4
RBL_SLP		LDA	,Y+
		CMPA	#$FF
		BEQ	RBL_SNX
		; Check bank match: ((x >> 1) & 1) == BANK_CUR
		TFR	A,B
		LSRB
		ANDB	#1
		CMPB	BANK_CUR
		BNE	RBL_SNX
		; Byte col = x >> 2 (1..38)
		TFR	A,B
		LSRB
		LSRB
		LDX	ROW_VRAM
		ABX
		BITA	#1
		BNE	RBL_SLOW
		; High nibble = left pixel of pair
		LDA	,X
		ANDA	#$0F
		ORA	#$60
		STA	,X
		BRA	RBL_SNX
RBL_SLOW	; Low nibble = right pixel of pair
		LDA	,X
		ANDA	#$F0
		ORA	#$06
		STA	,X
RBL_SNX		DEC	TMP4
		BNE	RBL_SLP
		RTS

*****************************************************************************
* FAST UNROLLED SPAN FILLER (40 bytes max, 4 cycles/byte)
* Inputs: X = dest VRAM ptr, FILL_LEN = 0..40, SPAN_COL = byte to repeat
*****************************************************************************
FILL_SPAN	LDB	FILL_LEN
		BEQ	FS_RTS
		CMPB	#40
		BLS	FS_OK
		LDB	#40
FS_OK		ASLB
		LDY	#FS_JMPTAB
		LDY	B,Y
		LDA	SPAN_COL
		TFR	A,B
		JMP	,Y
FS_RTS		RTS

FS_JMPTAB	FDB	FS_0,FS_1,FS_2,FS_3,FS_4,FS_5,FS_6,FS_7,FS_8,FS_9
		FDB	FS_10,FS_11,FS_12,FS_13,FS_14,FS_15,FS_16,FS_17,FS_18,FS_19
		FDB	FS_20,FS_21,FS_22,FS_23,FS_24,FS_25,FS_26,FS_27,FS_28,FS_29
		FDB	FS_30,FS_31,FS_32,FS_33,FS_34,FS_35,FS_36,FS_37,FS_38,FS_39
		FDB	FS_40

FS_40		STD	,X++
FS_38		STD	,X++
FS_36		STD	,X++
FS_34		STD	,X++
FS_32		STD	,X++
FS_30		STD	,X++
FS_28		STD	,X++
FS_26		STD	,X++
FS_24		STD	,X++
FS_22		STD	,X++
FS_20		STD	,X++
FS_18		STD	,X++
FS_16		STD	,X++
FS_14		STD	,X++
FS_12		STD	,X++
FS_10		STD	,X++
FS_8		STD	,X++
FS_6		STD	,X++
FS_4		STD	,X++
FS_2		STD	,X++
FS_0		RTS

FS_39		STA	,X+
		BRA	FS_38
FS_37		STA	,X+
		BRA	FS_36
FS_35		STA	,X+
		BRA	FS_34
FS_33		STA	,X+
		BRA	FS_32
FS_31		STA	,X+
		BRA	FS_30
FS_29		STA	,X+
		BRA	FS_28
FS_27		STA	,X+
		BRA	FS_26
FS_25		STA	,X+
		BRA	FS_24
FS_23		STA	,X+
		BRA	FS_22
FS_21		STA	,X+
		BRA	FS_20
FS_19		STA	,X+
		BRA	FS_18
FS_17		STA	,X+
		BRA	FS_16
FS_15		STA	,X+
		BRA	FS_14
FS_13		STA	,X+
		BRA	FS_12
FS_11		STA	,X+
		BRA	FS_10
FS_9		STA	,X+
		BRA	FS_8
FS_7		STA	,X+
		BRA	FS_6
FS_5		STA	,X+
		BRA	FS_4
FS_3		STA	,X+
		BRA	FS_2
FS_1		STA	,X+
		RTS

*****************************************************************************
* COCKPIT CHROME & HUD RENDERING
*****************************************************************************
* Draw horizontal solid line across both banks: A=y, B=col_pair ($33 etc), TMP=x_start_col, TMP2=len_cols
DRAW_HBAR	PSHS	A,B,X
		STB	SPAN_COL
		LDB	#40
		MUL
		ADDD	#VRAM
		TFR	D,X
		LDB	TMP
		ABX
		LDA	TMP2
		STA	FILL_LEN
		PSHS	X
		JSR	SELBANK_A
		LDX	,S
		JSR	FILL_SPAN
		JSR	SELBANK_B
		LDX	,S++
		JSR	FILL_SPAN
		PULS	A,B,X,PC

* Draw vertical 2-px stripe in one bank: A=col(0..39), B=bank(0=A,1=B), TMP=y_start, TMP2=y_end, TMP3=col_pair
DRAW_VSTRIPE	PSHS	A,B,X
		TSTB
		BNE	DVS_B
		JSR	SELBANK_A
		BRA	DVS_GO
DVS_B		JSR	SELBANK_B
DVS_GO		LDA	TMP
DVS_LP		PSHS	A
		LDB	#40
		MUL
		ADDD	#VRAM
		TFR	D,X
		LDB	1,S		; col
		ABX
		LDA	TMP3
		STA	,X
		PULS	A
		INCA
		CMPA	TMP2
		BLO	DVS_LP
		PULS	A,B,X,PC

*****************************************************************************
* C64 SUN STAR TITLE SCREEN (Concentric Sun + Green/Blue Logo + Sparkle)
*****************************************************************************
DRAW_TITLE_SCREEN
		JSR	SELBANK_A
		JSR	CLRBANK
		JSR	SELBANK_B
		JSR	CLRBANK

		; Draw 4 concentric solar halo rings centered at (p=40, y=88)
		LDY	#HALO_SPEC
		LDB	#4
DTS_HL		PSHS	B,Y
		LDA	,Y		; rx_pairs
		STA	TMP
		LDA	1,Y		; ry_rows
		STA	TMP2
		LDA	2,Y		; recip (32*256/ry)
		STA	TMP3
		LDA	3,Y		; col_pair
		STA	SPAN_COL
		JSR	DRAW_SOLAR_ELLIPSE
		PULS	B,Y
		LEAY	4,Y
		DECB
		BNE	DTS_HL

		; Draw "SUN" (y=58..84, top 3 rows green, bottom 6 blue) & "STAR" (y=92..118, blue)
		; Black drop shadow first (+1 pair right, +2 scanlines down)
		LDX	#LOGO_SUN
		CLR	TMP4		; col_pair = black shadow
		LDA	#60		; y0 + 2
		LDB	#25		; x0_pair + 1
		PSHS	B
		LDB	#9
		JSR	DRAW_LOGO_BLK
		PULS	B

		LDX	#LOGO_STAR
		LDA	#94		; y0 + 2
		LDB	#25		; x0_pair + 1
		PSHS	B
		LDB	#9
		JSR	DRAW_LOGO_BLK
		PULS	B

		; Foreground SUN: top 3 rows bright green ($77), rows 3..8 indigo blue ($33)
		LDX	#LOGO_SUN
		LDA	#$77
		STA	TMP4
		LDA	#58
		LDB	#24
		PSHS	B
		LDB	#3
		JSR	DRAW_LOGO_BLK
		PULS	B

		LDX	#LOGO_SUN+12
		LDA	#$33
		STA	TMP4
		LDA	#67
		LDB	#24
		PSHS	B
		LDB	#6
		JSR	DRAW_LOGO_BLK
		PULS	B

		; Foreground STAR: all 9 rows indigo blue ($33)
		LDX	#LOGO_STAR
		LDA	#$33
		STA	TMP4
		LDA	#92
		LDB	#24
		PSHS	B
		LDB	#9
		JSR	DRAW_LOGO_BLK
		PULS	B

		; 4-point white star sparkle at (pair=60, y=88)
		LDA	#$11
		STA	SPAN_COL
		; Vertical ray: pair 60, y=74..102
		LDA	#74
DTS_SV		PSHS	A
		LDB	#60
		JSR	PLOT_SOLAR_PAIR
		PULS	A
		INCA
		CMPA	#103
		BLO	DTS_SV
		; Horizontal ray: y=87..89, pairs 53..67
		LDA	#87
DTS_SHY		STA	Y_END
		LDA	#53
		LDB	#67
		JSR	PLOT_PAIR_SPAN
		LDA	Y_END
		INCA
		CMPA	#90
		BLO	DTS_SHY
		; Center 3x3 pair square y=85..91, pairs 59..61
		LDA	#85
DTS_SCY		STA	Y_END
		LDA	#59
		LDB	#61
		JSR	PLOT_PAIR_SPAN
		LDA	Y_END
		INCA
		CMPA	#92
		BLO	DTS_SCY

		; Bottom credits & launch prompt
		LDA	#C_CYN
		STA	TX_COL
		LDA	#1
		STA	TX_X
		LDA	#172
		STA	TX_Y
		LDX	#STR_WRITTEN
		JSR	DRAWSTR
		LDA	#C_VIO
		STA	TX_COL
		LDA	#1
		STA	TX_X
		LDA	#180
		STA	TX_Y
		LDX	#STR_AUTHOR
		JSR	DRAWSTR
		LDA	#27
		STA	TX_X
		LDA	#180
		STA	TX_Y
		LDX	#STR_COPY
		JSR	DRAWSTR
		LDA	#C_YEL
		STA	TX_COL
		LDA	#10
		STA	TX_X
		LDA	#191
		STA	TX_Y
		LDX	#STR_LAUNCH
		JSR	DRAWSTR
		RTS

; Draw B rows of 32-bit bitmap at X, top y=A, left_pair at 2,S, color TMP4
DRAW_LOGO_BLK	STA	CUR_Y
		STB	TMP2		; row count
DLB_ROW		LDA	#3		; 3 scanlines per bitmap row
		STA	TMP3
DLB_SL		LDY	#4		; 4 bytes = 32 bits
		LDA	2,S		; left_pair
		STA	TMP
		PSHS	X
DLB_BYT		LDA	,X+
		LDB	#8
DLB_BIT		ROLA
		BCC	DLB_SKP
		PSHS	A,B,X,Y
		LDA	TMP4
		STA	SPAN_COL
		LDA	CUR_Y
		LDB	TMP
		BSR	PLOT_SOLAR_PAIR
		PULS	A,B,X,Y
DLB_SKP		INC	TMP
		DECB
		BNE	DLB_BIT
		LEAY	-1,Y
		BNE	DLB_BYT
		PULS	X
		INC	CUR_Y
		DEC	TMP3
		BNE	DLB_SL
		LEAX	4,X
		DEC	TMP2
		BNE	DLB_ROW
		RTS

; Plot pair B (0..79) at scanline A in SPAN_COL
PLOT_SOLAR_PAIR	PSHS	A,B,X
		LDB	#40
		MUL
		ADDD	#VRAM
		TFR	D,X
		LDB	1,S		; pair
		BITB	#1
		BNE	PSP_B
		JSR	SELBANK_A
		BRA	PSP_W
PSP_B		JSR	SELBANK_B
PSP_W		LDB	1,S
		LSRB
		ABX
		LDA	SPAN_COL
		STA	,X
		PULS	A,B,X,PC

; Draw filled ellipse centered at (40, 88) using TMP=rx, TMP2=ry, TMP3=recip, SPAN_COL
DRAW_SOLAR_ELLIPSE
		CLR	CUR_Y		; dy = 0..ry
DSE_LP		LDA	CUR_Y
		CMPA	TMP2
		BHI	DSE_RTS
		LDB	TMP3
		MUL			; A = (dy*recip)>>8 = idx 0..32
		CMPA	#32
		BLS	DSE_IOK
		LDA	#32
DSE_IOK		LDX	#Q_CIRCLE
		LDA	A,X		; cos factor 0..255
		LDB	TMP		; rx
		MUL			; A = half_width in pairs
		STA	TMP4
		LDA	#88
		SUBA	CUR_Y
		STA	Y_END
		LDA	#40
		SUBA	TMP4
		LDB	#40
		ADDB	TMP4
		BSR	PLOT_PAIR_SPAN
		TST	CUR_Y
		BEQ	DSE_NX
		LDA	#88
		ADDA	CUR_Y
		STA	Y_END
		LDA	#40
		SUBA	TMP4
		LDB	#40
		ADDB	TMP4
		BSR	PLOT_PAIR_SPAN
DSE_NX		INC	CUR_Y
		BRA	DSE_LP
DSE_RTS		RTS

; Fill horizontal span of pairs [A=pL .. B=pR] on scanline Y_END in SPAN_COL
PLOT_PAIR_SPAN	PSHS	A,B,X
		LDA	Y_END
		LDB	#40
		MUL
		ADDD	#VRAM
		STD	ROW_VRAM
		; Bank A even pairs: col0 = (pL + 1) >> 1, col1 = pR >> 1
		LDA	,S		; pL
		INCA
		LSRA
		STA	TMP5
		LDA	1,S		; pR
		LSRA
		SUBA	TMP5
		BLO	PPS_BK_B
		INCA
		STA	FILL_LEN
		JSR	SELBANK_A
		LDX	ROW_VRAM
		LDB	TMP5
		ABX
		JSR	FILL_SPAN
PPS_BK_B	; Bank B odd pairs: col0 = pL >> 1, col1 = (pR - 1) >> 1
		LDA	,S		; pL
		LSRA
		STA	TMP5
		LDA	1,S		; pR
		DECA
		BMI	PPS_DONE
		LSRA
		SUBA	TMP5
		BLO	PPS_DONE
		INCA
		STA	FILL_LEN
		JSR	SELBANK_B
		LDX	ROW_VRAM
		LDB	TMP5
		ABX
		JSR	FILL_SPAN
PPS_DONE	PULS	A,B,X,PC

DRAW_COCKPIT	; Clear entire screen black first
		JSR	SELBANK_A
		JSR	CLRBANK
		JSR	SELBANK_B
		JSR	CLRBANK

		; Top bezel y=0..3
		CLR	TMP
		LDA	#40
		STA	TMP2
		LDA	#0
		LDB	#$44		; C_VIO
		JSR	DRAW_HBAR
		LDA	#1
		JSR	DRAW_HBAR
		LDA	#2
		LDB	#$33		; C_BLU
		JSR	DRAW_HBAR
		LDA	#3
		JSR	DRAW_HBAR

		; Thin horizon frame y=14..15
		LDA	#14
		LDB	#$33
		JSR	DRAW_HBAR
		LDA	#15
		LDB	#$22		; C_CYN
		JSR	DRAW_HBAR

		; Left outer viewport border (col 0A+0B, y=4..199)
		LDA	#4
		STA	TMP
		LDA	#200
		STA	TMP2
		LDA	#$33
		STA	TMP3
		LDA	#0
		CLRB
		JSR	DRAW_VSTRIPE
		LDA	#$44
		STA	TMP3
		LDA	#0
		LDB	#1
		JSR	DRAW_VSTRIPE

		; Right outer border (col 39B full height y=4..199; 39A only above/below minimap)
		LDA	#$33
		STA	TMP3
		LDA	#39
		LDB	#1
		JSR	DRAW_VSTRIPE
		LDA	#4
		STA	TMP
		LDA	#104
		STA	TMP2
		LDA	#$44
		STA	TMP3
		LDA	#39
		CLRB
		JSR	DRAW_VSTRIPE
		LDA	#190
		STA	TMP
		LDA	#200
		STA	TMP2
		LDA	#39
		CLRB
		JSR	DRAW_VSTRIPE

		; Cockpit angled shelf y=84..92
		CLR	TMP
		LDA	#40
		STA	TMP2
		LDA	#84
		LDB	#$55		; C_BRN sill
		JSR	DRAW_HBAR
		LDA	#85
		JSR	DRAW_HBAR
		LDA	#86
		LDB	#$22		; C_CYN bevel
		JSR	DRAW_HBAR
		LDA	#87
		JSR	DRAW_HBAR
		LDA	#88
		JSR	DRAW_HBAR
		LDA	#89
		LDB	#$44		; C_VIO
		JSR	DRAW_HBAR
		LDA	#90
		JSR	DRAW_HBAR
		LDA	#91
		LDB	#$33		; C_BLU
		JSR	DRAW_HBAR
		LDA	#92
		JSR	DRAW_HBAR

		; Dashboard outer frame top (y=96..101) and bottom (y=190..199)
		LDA	#96
		LDB	#$22
		JSR	DRAW_HBAR
		LDA	#97
		JSR	DRAW_HBAR
		LDA	#98
		LDB	#$44
		JSR	DRAW_HBAR
		LDA	#99
		JSR	DRAW_HBAR
		LDA	#100
		LDB	#$33
		JSR	DRAW_HBAR
		LDA	#101
		JSR	DRAW_HBAR

		LDA	#190
		LDB	#$22
		JSR	DRAW_HBAR
		LDA	#191
		LDB	#$44
		JSR	DRAW_HBAR
		LDA	#192
		JSR	DRAW_HBAR
		LDA	#193
		LDB	#$33
		JSR	DRAW_HBAR
		LDA	#194
		JSR	DRAW_HBAR
		LDA	#195
		LDB	#$33
		JSR	DRAW_HBAR
		LDA	#196
		LDB	#$44
		JSR	DRAW_HBAR
		LDA	#197
		LDB	#$22
		JSR	DRAW_HBAR
		LDA	#198
		LDB	#$33
		JSR	DRAW_HBAR
		LDA	#199
		JSR	DRAW_HBAR

		; Panel vertical dividers (y=102..189): col 10A, col 12B, col 31A
		LDA	#102
		STA	TMP
		LDA	#190
		STA	TMP2
		LDA	#$44
		STA	TMP3
		LDA	#10
		CLRB
		JSR	DRAW_VSTRIPE
		LDA	#12
		LDB	#1
		JSR	DRAW_VSTRIPE
		LDA	#31
		CLRB
		JSR	DRAW_VSTRIPE

		; Center score horizontal divider (cx=13..30, y=166..168)
		LDA	#13
		STA	TMP
		LDA	#18
		STA	TMP2
		LDA	#166
		LDB	#$22
		JSR	DRAW_HBAR
		LDA	#167
		LDB	#$44
		JSR	DRAW_HBAR
		LDA	#168
		LDB	#$33
		JSR	DRAW_HBAR

		; Static dashboard labels
		LDA	#C_VIO
		STA	TX_COL
		; Speed digits 6..1 at col 11
		LDA	#11
		STA	TX_X
		LDA	#110
		STA	TX_Y
		LDA	#'6'
		JSR	DRAWCHAR
		LDA	#123
		STA	TX_Y
		LDA	#'5'
		JSR	DRAWCHAR
		LDA	#136
		STA	TX_Y
		LDA	#'4'
		JSR	DRAWCHAR
		LDA	#149
		STA	TX_Y
		LDA	#'3'
		JSR	DRAWCHAR
		LDA	#162
		STA	TX_Y
		LDA	#'2'
		JSR	DRAWCHAR
		LDA	#175
		STA	TX_Y
		LDA	#'1'
		JSR	DRAWCHAR

		; Center Telemetry labels (cx=13)
		LDA	#13
		STA	TX_X
		LDA	#105
		STA	TX_Y
		LDX	#STR_STATO
		JSR	DRAWSTR
		LDA	#13
		STA	TX_X
		LDA	#114
		STA	TX_Y
		LDX	#STR_ENE
		JSR	DRAWSTR
		LDA	#13
		STA	TX_X
		LDA	#123
		STA	TX_Y
		LDX	#STR_CRI
		JSR	DRAWSTR
		LDA	#13
		STA	TX_X
		LDA	#132
		STA	TX_Y
		LDX	#STR_LIM
		JSR	DRAWSTR
		LDA	#13
		STA	TX_X
		LDA	#142
		STA	TX_Y
		LDX	#STR_ETOT
		JSR	DRAWSTR
		LDA	#13
		STA	TX_X
		LDA	#153
		STA	TX_Y
		LDX	#STR_USCITA
		JSR	DRAWSTR

		LDA	#13
		STA	TX_X
		LDA	#172
		STA	TX_Y
		LDX	#STR_CRIST
		JSR	DRAWSTR
		LDA	#13
		STA	TX_X
		LDA	#181
		STA	TX_Y
		LDX	#STR_RECORD
		JSR	DRAWSTR
		RTS

*****************************************************************************
* HUD UPDATERS (Topbar, Speed, Telemetry, Score, Scanner, Minimap)
*****************************************************************************
SET_MSG		STA	MSG_ID
		LDA	#55
		STA	MSG_TMR
		; Fall through / immediately render message
DRAW_ACTIVE_MSG
		BSR	CLEAR_TOPBAR
		LDA	#C_VIO
		STA	TX_COL
		LDA	#1
		STA	TX_X
		LDA	#6
		STA	TX_Y
		LDA	MSG_ID
		ASLA
		LDX	#MSG_TABLE
		LDX	A,X
		JSR	DRAWSTR
		LDA	MSG_ID
		CMPA	#MSG_PHASE
		BNE	DAM_RTS
		LDA	#27
		STA	TX_X
		LDA	PHASE
		JSR	DRAWDEC2
DAM_RTS		RTS

CLEAR_TOPBAR	LDA	#5
		STA	TMP
CTB_LP		LDX	#VRAM+1
		LDA	TMP
		LDB	#40
		MUL
		LEAX	D,X
		PSHS	X
		JSR	SELBANK_A
		LDX	,S
		CLRA
		LDB	#38
CTB_1		STA	,X+
		DECB
		BNE	CTB_1
		JSR	SELBANK_B
		LDX	,S++
		CLRA
		LDB	#38
CTB_2		STA	,X+
		DECB
		BNE	CTB_2
		INC	TMP
		LDA	TMP
		CMPA	#13
		BLO	CTB_LP
		RTS

UPDATE_TOPBAR	TST	MSG_TMR
		LBNE	UTB_MSG
		BSR	CLEAR_TOPBAR
		LDA	#C_VIO
		STA	TX_COL
		LDA	#1
		STA	TX_X
		LDA	#6
		STA	TX_Y
		LDX	#STR_LINEA
		JSR	DRAWSTR
		LDA	PHASE
		ADDA	#'0'
		JSR	DRAWCHAR

		; Compute heading-relative U, V
		LDA	PDIR
		BITA	#1
		BNE	UTB_SW
		LDA	PX
		LDB	PY
		BRA	UTB_COORD
UTB_SW		LDA	PY
		LDB	PX
UTB_COORD	STA	TMP2		; U
		STB	TMP3		; V

		; Highlight blocks (Green) for AXIS_HL (1=N1, 2=N2, 3=N3)
		LDA	AXIS_HL
		CMPA	#1
		BNE	UTB_N1
		LDA	#10
		BSR	DRAW_GRN_BLK
		LDA	#13
		BSR	DRAW_GRN_BLK
UTB_N1		LDA	#11
		STA	TX_X
		LDA	TMP2
		JSR	DRAWDEC2

		LDA	AXIS_HL
		CMPA	#2
		BNE	UTB_N2
		LDA	#17
		BSR	DRAW_GRN_BLK
		LDA	#20
		BSR	DRAW_GRN_BLK
UTB_N2		LDA	#18
		STA	TX_X
		LDA	TMP3
		JSR	DRAWDEC2

		LDA	AXIS_HL
		CMPA	#3
		BNE	UTB_N3
		LDA	#24
		BSR	DRAW_GRN_BLK
		LDA	#27
		BSR	DRAW_GRN_BLK
UTB_N3		LDA	#25
		STA	TX_X
		LDA	TMP2
		JSR	DRAWDEC2

		LDA	#31
		STA	TX_X
		LDX	#STR_E_HDR
		JSR	DRAWSTR
		LDA	PHASE
		JSR	DRAWDEC2
		RTS
UTB_MSG		LBRA	DRAW_ACTIVE_MSG

; Draws 1 green block (4x6) at col A, y=6..11
DRAW_GRN_BLK	PSHS	A,X
		STA	TMP4
		LDA	#6
DGB_LP		PSHS	A
		LDB	#40
		MUL
		ADDD	#VRAM
		ADDB	TMP4
		ADCA	#0
		TFR	D,X
		JSR	SELBANK_A
		LDA	#$77
		STA	,X
		JSR	SELBANK_B
		LDA	#$77
		STA	,X
		PULS	A
		INCA
		CMPA	#12
		BLO	DGB_LP
		PULS	A,X,PC

* Update Speed Gauge (6..1): left bar col 10B, right bar col 12A
* Idle slots = Red-Brown ($55), Active slots = Yellow-Green ($66)
UPDATE_SPEED_UI
		CLR	TMP4		; level 0..5 (1..6)
US_LP		LDA	#5
		SUBA	TMP4		; 5..0 -> y = 110 + lvl*13
		LDB	#13
		MUL
		ADDB	#109
		STB	TMP		; y_top
		ADDB	#11
		STB	TMP2		; y_bot
		LDA	TMP4
		INCA			; speed threshold 1..6
		CMPA	SPEED
		BHI	US_OFF
		LDA	#$66		; C_YEL active
		BRA	US_DRW
US_OFF		LDA	#$55		; C_BRN inactive (C64 Sun Star look)
US_DRW		STA	TMP3
		LDA	#10
		LDB	#1		; Bank B (col 10B)
		JSR	DRAW_VSTRIPE
		LDA	#12
		CLRB			; Bank A (col 12A)
		JSR	DRAW_VSTRIPE
		INC	TMP4
		LDA	TMP4
		CMPA	#6
		BLO	US_LP
		RTS

* Update ENG bar, CRY bar, TRK status, ENERGY BANK, WARP CELL E
UPDATE_TELEM_UI
		; ENG bar (y=115..119, cx=17..29, max 13 cols)
		LDA	ENERGY
		LSRA
		LSRA
		LSRA			; 0..12
		CMPA	#11
		BLO	UT_EOK
		LDA	ENERGY
		CMPA	#92
		BLO	UT_EOK
		LDA	#13
		BRA	UT_EL
UT_EOK		CMPA	#13
		BLS	UT_EL
		LDA	#13
UT_EL		STA	TMP3
		LDA	#115
		BSR	DRAW_STAT_BAR_ENE

		; CRY bar (y=124..128, cx=17..29, max 13 cols for quota 10)
		LDA	CRIST_CNT
		CMPA	#4
		BLO	UT_C1
		INCA
		CMPA	#8
		BLO	UT_C1
		INCA
		LDA	CRIST_CNT
		CMPA	#10
		BLO	UT_C0
		LDA	#13
		BRA	UT_CL
UT_C0		LDA	CRIST_CNT
		ADDA	#2
		BRA	UT_CL
UT_C1		; 0..3 -> same
UT_CL		CMPA	#13
		BLS	UT_CL2
		LDA	#13
UT_CL2		STA	TMP3
		LDA	#124
		BSR	DRAW_STAT_BAR_CRI

		; TRK: WARP ARMED (if CRIST_CNT>=10), DISRUPTER (PLAY), ACTIVE (WARP/READY)
		LDA	#C_VIO
		STA	TX_COL
		LDA	#17
		STA	TX_X
		LDA	#132
		STA	TX_Y
		LDA	GSTATE
		CMPA	#GS_PLAY
		BNE	UT_LACT
		LDA	CRIST_CNT
		CMPA	#10
		BHS	UT_LWARP
		LDX	#STR_L_DIS
		BRA	UT_LDRW
UT_LWARP	LDA	#C_GRN
		STA	TX_COL
		LDX	#STR_L_ARM
		BRA	UT_LDRW
UT_LACT		LDX	#STR_L_ATT
UT_LDRW		JSR	DRAWSTR
		LDA	#C_VIO
		STA	TX_COL

		; ENERGY BANK:XX at cx=25, y=142
		LDA	#25
		STA	TX_X
		LDA	#142
		STA	TX_Y
		LDA	ENERGY
		JSR	DRAWDEC2

		; WARP CELL E:XX at cx=25, y=153
		LDA	#25
		STA	TX_X
		LDA	#153
		STA	TX_Y
		LDA	PHASE
		JSR	DRAWDEC2
		RTS

; Draws dual-tone ENG bar at y=A (top 3 lines $55 brown, bottom 2 lines $22 cyan), cols 17..29
DRAW_STAT_BAR_ENE
		STA	TMP
		ADDA	#5
		STA	TMP2
DSE_YLP		LDA	TMP
		SUBA	#115
		CMPA	#3
		BLO	DSE_TOP
		LDA	#$22		; Bottom 2 scanlines light cyan
		BRA	DSE_PUT
DSE_TOP		LDA	#$55		; Top 3 scanlines red-brown
DSE_PUT		STA	TMP4
		BSR	DSB_ONE_ROW
		INC	TMP
		LDA	TMP
		CMPA	TMP2
		BLO	DSE_YLP
		RTS

; Draws 5-line CRY bar in bright green ($77) at y=A, cols 17..29
DRAW_STAT_BAR_CRI
		LDB	#$77		; C_GRN
		STB	TMP4
		STA	TMP		; y_start
		ADDA	#5
		STA	TMP2		; y_end
DSB_YLP		BSR	DSB_ONE_ROW
		INC	TMP
		LDA	TMP
		CMPA	TMP2
		BLO	DSB_YLP
		RTS

DSB_ONE_ROW	LDA	TMP
		LDB	#40
		MUL
		ADDD	#VRAM+17
		TFR	D,X
		PSHS	X
		JSR	SELBANK_A
		LDX	,S
		BSR	DSB_FILLROW
		JSR	SELBANK_B
		LDX	,S++
		BSR	DSB_FILLROW
		RTS

DSB_FILLROW	LDB	#13
		CLR	STR_P		; counter 0..12
DSB_RLP		LDA	STR_P
		CMPA	TMP3
		BHS	DSB_BLK
		LDA	TMP4
		BRA	DSB_ST
DSB_BLK		CLRA
DSB_ST		STA	,X+
		INC	STR_P
		DECB
		BNE	DSB_RLP
		RTS

* Update CRYSTALS: XXXXXXXX and HIGHEST : XXXXXXXX at cx=23..30
UPDATE_SCORE_UI
		LDA	#C_VIO
		STA	TX_COL
		LDA	#23
		STA	TX_X
		LDA	#172
		STA	TX_Y
		LDX	#SCORE_D
		LDB	#8
USU_1		LDA	,X+
		PSHS	B,X
		JSR	DRAWCHAR
		PULS	B,X
		DECB
		BNE	USU_1

		LDA	#23
		STA	TX_X
		LDA	#181
		STA	TX_Y
		LDX	#RECORD_D
		LDB	#8
USU_2		LDA	,X+
		PSHS	B,X
		JSR	DRAWCHAR
		PULS	B,X
		DECB
		BNE	USU_2
		RTS

*****************************************************************************
* LEFT 9x9 PLAYER-ORIENTED SCANNER (cx=1..9, y=112..183)
*****************************************************************************
CLEAR_SCANNER	CLR	TMP
CS_ROW		CLR	TMP2
CS_COL		LDA	TMP2
		INCA
		LDB	TMP
		LDA	#8
		MUL
		ADDB	#112
		LDA	TMP2
		INCA
		LDY	#TILE_EMPTY
		JSR	DRAW_TILE_4X8
		INC	TMP2
		LDA	TMP2
		CMPA	#9
		BLO	CS_COL
		INC	TMP
		LDA	TMP
		CMPA	#9
		BLO	CS_ROW
		RTS

DRAW_SHIP_CENTER
		LDA	#5		; col 5 (center of 1..9)
		LDB	#152		; row 5 (112 + 5*8)
		LDY	#TILE_SHIP
		JSR	DRAW_TILE_4X8
		RTS

DRAW_MAXE_SCANNER
		BSR	CLEAR_SCANNER
		CLR	TMP
DMS_R		CLR	TMP2
DMS_C		LDA	TMP2
		INCA
		LDB	TMP
		PSHS	A
		LDA	#8
		MUL
		ADDB	#112
		PULS	A
		LDY	#TILE_BORDER
		JSR	DRAW_TILE_4X8
		INC	TMP2
		LDA	TMP2
		CMPA	#9
		BLO	DMS_C
		INC	TMP
		LDA	TMP
		CMPA	#3
		BLO	DMS_R
		BRA	DRAW_SHIP_CENTER

* Full 9x9 player-relative scanner around (PX, PY, PDIR), player at local (4,5)
DRAW_SCANNER_9X9
		CLR	TMP		; r = 0..8 (forward offset f = 5 - r)
DS9_R		CLR	TMP2		; c = 0..8 (right offset s = c - 4)
DS9_C		; Compute forward f = 5 - TMP, right s = TMP2 - 4
		LDA	#5
		SUBA	TMP
		STA	TMP3		; f (-3..+5)
		LDA	TMP2
		SUBA	#4
		STA	TMP4		; s (-4..+4)

		; Player center at (4,5)
		BNE	DS9_WORLD
		TST	TMP3
		BNE	DS9_WORLD
		LDY	#TILE_SHIP
		LBRA	DS9_DRAW

DS9_WORLD	; Rotate (s, f) by PDIR into world (wx, wy)
		LDA	PDIR
		ANDA	#3
		BEQ	DS9_N
		CMPA	#1
		BEQ	DS9_E
		CMPA	#2
		BEQ	DS9_S
		; West: wx = PX - f, wy = PY - s
		LDA	PX
		SUBA	TMP3
		LDB	PY
		SUBB	TMP4
		BRA	DS9_CHK
DS9_N		; North: wx = PX + s, wy = PY - f
		LDA	PX
		ADDA	TMP4
		LDB	PY
		SUBB	TMP3
		BRA	DS9_CHK
DS9_E		; East: wx = PX + f, wy = PY + s
		LDA	PX
		ADDA	TMP3
		LDB	PY
		ADDB	TMP4
		BRA	DS9_CHK
DS9_S		; South: wx = PX - s, wy = PY + f
		LDA	PX
		SUBA	TMP4
		LDB	PY
		ADDB	TMP3

DS9_CHK		CMPA	#32
		BHS	DS9_BRD
		CMPB	#32
		BHS	DS9_BRD

		; Check Enemy overlay
		PSHS	A,B
		LDX	#ENEMIES
		LDB	#4
DS9_ELP		TST	3,X
		BNE	DS9_ENX
		LDA	,X
		CMPA	,S
		BNE	DS9_ENX
		LDA	1,X
		CMPA	1,S
		BNE	DS9_ENX
		PULS	A,B
		LDY	#TILE_ENEMY
		BRA	DS9_DRAW
DS9_ENX		LEAX	4,X
		DECB
		BNE	DS9_ELP
		PULS	A,B

		; Check Laser overlay
		TST	LAS_ACT
		BEQ	DS9_MAP
		CMPA	LAS_X
		BNE	DS9_MAP
		CMPB	LAS_Y
		BNE	DS9_MAP
		LDY	#TILE_LASER
		BRA	DS9_DRAW

DS9_MAP		JSR	GET_TILE
		ASLB
		LDX	#SCAN_TILES
		LDY	B,X
		BRA	DS9_DRAW

DS9_BRD		LDY	#TILE_BORDER
DS9_DRAW	LDA	TMP2
		INCA			; cx = 1..9
		PSHS	A
		LDA	TMP
		LDB	#8
		MUL
		ADDB	#112		; y
		PULS	A
		BSR	DRAW_TILE_4X8
		INC	TMP2
		LDA	TMP2
		CMPA	#9
		LBLO	DS9_C
		INC	TMP
		LDA	TMP
		CMPA	#9
		LBLO	DS9_R
		RTS

* Draw 4x8 tile at cx=A (0..39), y=B (0..192), ptr=Y (8B Bank A, 8B Bank B)
DRAW_TILE_4X8	PSHS	A,B,X,Y
		LDA	#40
		MUL
		ADDD	#VRAM
		ADDB	,S		; + cx
		ADCA	#0
		TFR	D,X
		JSR	SELBANK_A
		BSR	DT48_B
		JSR	SELBANK_B
		LDA	1,S		; y
		LDB	#40
		MUL
		ADDD	#VRAM
		ADDB	,S
		ADCA	#0
		TFR	D,X
		BSR	DT48_B
		PULS	A,B,X,Y,PC

DT48_B		LDB	#8
DT48_L		LDA	,Y+
		STA	,X
		LEAX	40,X
		DECB
		BNE	DT48_L
		RTS

*****************************************************************************
* RIGHT 32x32 MINIMAP (x=126..157 -> cols 31B..39A, y=116..179, 1x2 px per tile)
*****************************************************************************
CLEAR_MINIMAP	LDA	#112
		STA	TMP
CMM_LP		LDX	#VRAM+32
		LDA	TMP
		LDB	#40
		MUL
		LEAX	D,X
		PSHS	X
		JSR	SELBANK_A	; Clear cols 32A..39A (preserves 31A divider!)
		LDX	,S
		CLRA
		LDB	#8
CMM_1		STA	,X+
		DECB
		BNE	CMM_1
		JSR	SELBANK_B	; Clear cols 31B..38B (preserves 39B border!)
		LDX	,S++
		LEAX	-1,X
		CLRA
		LDB	#8
CMM_2		STA	,X+
		DECB
		BNE	CMM_2
		INC	TMP
		LDA	TMP
		CMPA	#188
		BLO	CMM_LP
		RTS

DRAW_WARP_MINIMAP
		BSR	CLEAR_MINIMAP
		LDA	#C_YEL
		STA	TMP4
		LDA	#15
		LDB	WARP_Y
		JSR	PLOT_MM_2X2
		RTS

DRAW_MINIMAP_BG
		BSR	CLEAR_MINIMAP
		CLR	TMP2		; y = 0..31
DMB_Y		CLR	TMP		; x = 0..31
DMB_X		LDA	TMP
		LDB	TMP2
		JSR	GET_TILE
		LDX	#MM_COLORS
		LDA	B,X
		BEQ	DMB_NX
		STA	TMP4
		LDA	TMP
		LDB	TMP2
		JSR	PLOT_MM_PIX
DMB_NX		INC	TMP
		LDA	TMP
		CMPA	#32
		BLO	DMB_X
		INC	TMP2
		LDA	TMP2
		CMPA	#32
		BLO	DMB_Y
		RTS

UPDATE_MINIMAP_DOTS
		; Erase old player 1x2 blip
		LDA	OLD_PX
		LDB	OLD_PY
		BSR	ERASE_MM_PIX
		; Erase old enemies
		LDX	#OLD_EN
		LDB	#4
UMD_ER		LDA	,X+
		PSHS	B,X
		LDB	,X+
		BSR	ERASE_MM_PIX
		PULS	B,X
		LEAX	1,X
		DECB
		BNE	UMD_ER

		; Draw active enemies (White 1x2 px)
		LDX	#ENEMIES
		LDY	#OLD_EN
		LDB	#4
		LDA	#C_WHT
		STA	TMP4
UMD_EN		TST	3,X
		BNE	UMD_EN_NX
		LDA	,X
		STA	,Y
		PSHS	B,X,Y
		LDB	1,X
		STB	1,Y
		BSR	PLOT_MM_PIX
		PULS	B,X,Y
UMD_EN_NX	LEAX	4,X
		LEAY	2,Y
		DECB
		BNE	UMD_EN

		; Draw Exit pulse (Orange / White when armed)
		LDA	#C_ORG
		LDB	CRIST_CNT
		CMPB	#10
		BLO	UMD_EX
		LDB	ANIM_T
		BITB	#4
		BEQ	UMD_EX
		LDA	#C_WHT
UMD_EX		STA	TMP4
		LDA	EXIT_X
		LDB	EXIT_Y
		BSR	PLOT_MM_PIX

		; Draw Player Yellow blip
		LDA	#C_YEL
		STA	TMP4
		LDA	PX
		STA	OLD_PX
		LDB	PY
		STB	OLD_PY
		BSR	PLOT_MM_PIX
		RTS

ERASE_MM_PIX	PSHS	A,B
		JSR	GET_TILE
		LDX	#MM_COLORS
		LDA	B,X
		STA	TMP4
		PULS	A,B
		BSR	PLOT_MM_PIX
		RTS

; Plots 2x2 minimap blip at (A=mx, B=my)
PLOT_MM_2X2	BSR	PLOT_MM_PIX
		INCA
		BSR	PLOT_MM_PIX
		RTS

; Plots 1x2 pixel cell at map (A=0..31, B=0..31) in color TMP4 (0..15)
; Screen pos: x = 126 + A, y = 116 + 2*B (rows y and y+1)
PLOT_MM_PIX	PSHS	A,B,X
		ANDA	#$1F
		ADDA	#126		; x = 126..157
		STA	TMP3		; save x
		ANDB	#$1F
		ASLB
		ADDB	#116		; y = 116..178
		LDA	#40
		MUL
		ADDD	#VRAM
		PSHS	D		; save row_base on stack
		LDA	TMP3
		LSRA
		LSRA			; byte col = x >> 2 (31..39)
		TFR	A,B
		LDX	,S++
		ABX			; X = VRAM byte address for y
		LDA	TMP3
		BITA	#2
		BNE	PMP_B
		JSR	SELBANK_A
		BRA	PMP_NIB
PMP_B		JSR	SELBANK_B
PMP_NIB		LDA	TMP3
		BITA	#1
		BNE	PMP_LOW
		; High nibble
		LDA	TMP4
		ASLA
		ASLA
		ASLA
		ASLA
		STA	TMP3
		LDA	,X
		ANDA	#$0F
		ORA	TMP3
		STA	,X
		LDA	40,X
		ANDA	#$0F
		ORA	TMP3
		STA	40,X
		PULS	A,B,X,PC
PMP_LOW		; Low nibble
		LDA	,X
		ANDA	#$F0
		ORA	TMP4
		STA	,X
		LDA	40,X
		ANDA	#$F0
		ORA	TMP4
		STA	40,X
		PULS	A,B,X,PC

*****************************************************************************
* 4x6 MICRO-FONT TEXT RENDERER
*****************************************************************************
; Draws decimal 00..99 at TX_X, TX_Y in TX_COL; advances TX_X by 2
DRAWDEC2	PSHS	A,B
		CLRB
DD2_LP		CMPA	#10
		BLO	DD2_OUT
		SUBA	#10
		INCB
		BRA	DD2_LP
DD2_OUT		PSHS	A
		TFR	B,A
		ADDA	#'0'
		BSR	DRAWCHAR
		PULS	A
		ADDA	#'0'
		BSR	DRAWCHAR
		PULS	A,B,PC

; Draws null-terminated string at X using TX_X, TX_Y, TX_COL
DRAWSTR		LDA	,X+
		BEQ	DS_DONE
		PSHS	X
		BSR	DRAWCHAR
		PULS	X
		BRA	DRAWSTR
DS_DONE		RTS

; Draws ASCII char A at col TX_X (advances TX_X), row TX_Y (6 lines), color TX_COL
DRAWCHAR	PSHS	A,B,X,Y
		; Map ASCII to glyph index 0..41
		CMPA	#' '
		BEQ	DC_SP
		CMPA	#'0'
		BLO	DC_SYM
		CMPA	#'9'
		BLS	DC_DIG
		CMPA	#'A'
		BLO	DC_SYM
		CMPA	#'Z'
		BLS	DC_LET
		BRA	DC_SP
DC_DIG		SUBA	#'0'		; 0..9 -> 1..10
		INCA
		BRA	DC_PTR
DC_LET		SUBA	#'A'
		ADDA	#11		; A..Z -> 11..36
		BRA	DC_PTR
DC_SYM		CMPA	#':'
		BNE	DC_S2
		LDA	#37
		BRA	DC_PTR
DC_S2		CMPA	#'.'
		BNE	DC_S3
		LDA	#38
		BRA	DC_PTR
DC_S3		CMPA	#'-'
		BNE	DC_S4
		LDA	#39
		BRA	DC_PTR
DC_S4		CMPA	#'!'
		BNE	DC_S5
		LDA	#40
		BRA	DC_PTR
DC_S5		CMPA	#'+'
		BNE	DC_S6
		LDA	#41
		BRA	DC_PTR
DC_S6		CMPA	#'('
		BNE	DC_S7
		LDA	#42
		BRA	DC_PTR
DC_S7		CMPA	#')'
		BNE	DC_SP
		LDA	#43
		BRA	DC_PTR
DC_SP		CLRA

DC_PTR		LDB	#3
		MUL
		LDY	#FONT_TBL
		LEAY	D,Y		; Y -> 3 packed bytes (6 nibbles)

		; Color broadcast byte = (TX_COL << 4) | TX_COL
		LDA	TX_COL
		ASLA
		ASLA
		ASLA
		ASLA
		ORA	TX_COL
		STA	TMP3

		; VRAM start X = VRAM + TX_Y * 40 + TX_X
		LDA	TX_Y
		LDB	#40
		MUL
		ADDD	#VRAM
		ADDB	TX_X
		ADCA	#0
		TFR	D,X

		; Render 3 byte pairs = 6 scanlines
		LDB	#3
DC_ROWLP	PSHS	B
		LDA	,Y+
		; High nibble = row 0
		PSHS	A
		LSRA
		LSRA
		LSRA
		LSRA
		BSR	DC_OUTROW
		LEAX	40,X
		; Low nibble = row 1
		PULS	A
		ANDA	#$0F
		BSR	DC_OUTROW
		LEAX	40,X
		PULS	B
		DECB
		BNE	DC_ROWLP

		INC	TX_X
		PULS	A,B,X,Y,PC

; Expands 4-bit glyph nibble in A into Bank A (high 2 bits) and Bank B (low 2 bits) at ,X
DC_OUTROW	PSHS	A
		LSRA
		LSRA
		ANDA	#3
		PSHS	U
		LDU	#NIB_MASKS
		LDA	A,U
		ANDA	TMP3
		JSR	SELBANK_A
		STA	,X
		LDA	2,S		; original nibble (behind U)
		ANDA	#3
		LDA	A,U
		ANDA	TMP3
		JSR	SELBANK_B
		STA	,X
		PULS	U
		PULS	A,PC

*****************************************************************************
* DATA TABLES, FONT, TILES, MAPS, AUDIO
*****************************************************************************
PALETTE		; 16 colors: (G<<4)|R, B
		FCB	$00,$00		; 0 C_BLK: Black
		FCB	$FF,$0F		; 1 C_WHT: White
		FCB	$C8,$0D		; 2 C_CYN: Light Cyan
		FCB	$34,$0B		; 3 C_BLU: Indigo Blue
		FCB	$AB,$0F		; 4 C_VIO: Bright Periwinkle (High-contrast text)
		FCB	$48,$04		; 5 C_BRN: Red-Brown
		FCB	$ED,$07		; 6 C_YEL: Pale Yellow
		FCB	$B5,$05		; 7 C_GRN: Bright Green
		FCB	$E5,$0E		; 8 C_AQA: Bright Aqua
		FCB	$2C,$02		; 9 C_RED: Bright Red
		FCB	$6D,$01		; 10 C_ORG: Orange (Hyperwarp Cell)
		FCB	$77,$02		; 11 C_OLV: Olive Yellow-Brown (Solar halo)
		FCB	$8E,$02		; 12
		FCB	$AA,$0A		; 13
		FCB	$66,$06		; 14
		FCB	$FF,$0F		; 15

NIB_MASKS	FCB	$00,$0F,$F0,$FF

* Tile colors in 3D view (byte pairs) indexed by T_EMPTY..T_EXIT
TILE_3D_COL	FCB	$00		; T_EMPTY  -> Black
		FCB	$55		; T_WALL   -> Red-Brown
		FCB	$33		; T_BORDER -> Indigo Blue
		FCB	$77		; T_CRIST  -> Bright Green
		FCB	$AA		; T_EXIT   -> Orange

* Tile colors on 32x32 minimap
MM_COLORS	FCB	C_BLK		; T_EMPTY
		FCB	C_VIO		; T_WALL
		FCB	C_BLU		; T_BORDER
		FCB	C_GRN		; T_CRIST
		FCB	C_ORG		; T_EXIT

EMBLEM_ROWS	FCB	1,2,3,2

* Quarter-circle cos table (33 entries) & 4 concentric solar halo rings (rx, ry, recip, col)
Q_CIRCLE	FCB	255,255,255,254,253,252,250,249,247,245,242,239,236,233,229,225
		FCB	221,216,211,205,199,192,185,177,169,159,149,137,123,108,89,63,0
HALO_SPEC	FCB	26,66,124,$BB	; Outer Olive halo
		FCB	22,56,146,$55	; Middle Red-Brown halo
		FCB	18,45,182,$66	; Inner Pale Yellow-Green halo
		FCB	14,34,240,$11	; Core White sun

* SUN STAR 32x9 Title Bitmaps (zero spaces in FCB)
LOGO_SUN	FCB	$1F,$98,$6C,$30
		FCB	$3F,$D8,$6E,$30
		FCB	$30,$18,$6F,$30
		FCB	$30,$18,$6F,$B0
		FCB	$1F,$98,$6D,$F0
		FCB	$00,$D8,$6C,$F0
		FCB	$00,$D8,$6C,$70
		FCB	$3F,$DF,$EC,$30
		FCB	$1F,$8F,$CC,$30
LOGO_STAR	FCB	$7E,$7F,$3E,$7E
		FCB	$FF,$7F,$7F,$7F
		FCB	$C0,$1C,$63,$63
		FCB	$C0,$1C,$63,$63
		FCB	$7E,$1C,$7F,$7E
		FCB	$03,$1C,$7F,$7C
		FCB	$03,$1C,$63,$66
		FCB	$FF,$1C,$63,$63
		FCB	$7E,$1C,$63,$63

* 56-scanline perspective table (Z_Q=32..0, W1_px=8..30) for y=28..83
PERSP_TBL	FCB	32,8,31,8,30,9,29,9,28,10,27,10,26,10,25,11
		FCB	24,11,23,12,22,12,21,12,20,13,19,13,18,14,17,14
		FCB	17,14,16,15,15,15,14,16,14,16,13,16,12,17,11,17
		FCB	11,18,10,18,9,18,9,19,8,19,8,20,7,20,7,20
		FCB	6,21,6,21,5,22,5,22,4,22,4,23,3,23,3,24
		FCB	3,24,2,24,2,25,2,25,2,26,1,26,1,26,1,27
		FCB	1,27,0,28,0,28,0,28,0,29,0,29,0,30,0,30

* 9x9 Scanner tile table
SCAN_TILES	FDB	TILE_EMPTY,TILE_WALL,TILE_BORDER,TILE_CRIST,TILE_EXIT

TILE_EMPTY	FCB	$00,$00,$00,$00,$00,$00,$00,$00
		FCB	$00,$00,$00,$00,$00,$00,$00,$00
TILE_WALL	FCB	$15,$55,$55,$55,$55,$55,$55,$00
		FCB	$55,$50,$50,$50,$50,$50,$50,$00
TILE_BORDER	FCB	$32,$34,$34,$34,$34,$34,$34,$00
		FCB	$22,$40,$40,$40,$40,$40,$40,$00
TILE_CRIST	FCB	$00,$07,$71,$77,$71,$07,$00,$00
		FCB	$00,$70,$17,$77,$77,$70,$00,$00
TILE_EXIT	FCB	$0A,$A1,$A6,$A1,$A6,$A1,$0A,$00
		FCB	$A0,$1A,$6A,$1A,$6A,$1A,$A0,$00
TILE_SHIP	FCB	$01,$01,$12,$11,$21,$22,$01,$00
		FCB	$00,$10,$21,$11,$12,$22,$10,$00
TILE_ENEMY	FCB	$01,$12,$21,$11,$12,$01,$10,$00
		FCB	$10,$21,$12,$11,$21,$10,$01,$00
TILE_LASER	FCB	$00,$01,$01,$01,$01,$01,$00,$00
		FCB	$00,$10,$10,$10,$10,$10,$00,$00

* Strings (C64 Sun Star English HUD)
STR_WRITTEN	FCC	"WRITTEN BY"
		FCB	0
STR_AUTHOR	FCC	"GLEN CASSIM"
		FCB	0
STR_COPY	FCC	"(C) CRL 1987"
		FCB	0
STR_LAUNCH	FCC	"PRESS FIRE TO LAUNCH"
		FCB	0
STR_LINEA	FCC	"TRACK: "
		FCB	0
STR_E_HDR	FCC	"E: "
		FCB	0
STR_STATO	FCC	"SYSTEM STATUS:"
		FCB	0
STR_ENE		FCC	"ENG:"
		FCB	0
STR_CRI		FCC	"CRY:"
		FCB	0
STR_LIM		FCC	"TRK:"
		FCB	0
STR_L_DIS	FCC	"DISRUPTER "
		FCB	0
STR_L_ARM	FCC	"WARP ARMED"
		FCB	0
STR_L_ATT	FCC	"ACTIVE    "
		FCB	0
STR_ETOT	FCC	"ENERGY BANK:"
		FCB	0
STR_USCITA	FCC	"WARP CELL E:"
		FCB	0
STR_CRIST	FCC	"CRYSTALS: "
		FCB	0
STR_RECORD	FCC	"HIGHEST : "
		FCB	0
STR_RETRY	FCC	"PRESS FIRE TO RESTART..........."
		FCB	0

MSG_READY	EQU	0
MSG_WARP	EQU	1
MSG_MAXE	EQU	2
MSG_PHASE	EQU	3
MSG_COLL	EQU	4
MSG_CRIST	EQU	5
MSG_KILL	EQU	6
MSG_GOVER_OLD	EQU	7
MSG_GOVER_NEW	EQU	8
MSG_ARMED	EQU	9
MSG_NEEDCRY	EQU	10

MSG_TABLE	FDB	M_READY,M_WARP,M_MAXE,M_PHASE,M_COLL,M_CRIST,M_KILL,M_GOLD,M_GNEW,M_ARMED,M_NEEDCRY

M_READY		FCC	"COMPUTER: PRESS FIRE TO LAUNCH"
		FCB	0
M_WARP		FCC	"COMPUTER: HYPERDRIVE ENGAGED"
		FCB	0
M_MAXE		FCC	"COMPUTER: MAX ENERGY"
		FCB	0
M_PHASE		FCC	"COMPUTER: TRACK COMPLETED"
		FCB	0
M_COLL		FCC	"COMPUTER: DISRUPTER COLLISION"
		FCB	0
M_CRIST		FCC	"COMPUTER: CRYSTAL COLLECTED +100"
		FCB	0
M_KILL		FCC	"COMPUTER: CRYSTAL RELEASED +150"
		FCB	0
M_GOLD		FCC	"ENERGY LOW: OLD HIGH REMAINS"
		FCB	0
M_GNEW		FCC	"ENERGY LOW: NEW HIGH SCORE!"
		FCB	0
M_ARMED		FCC	"COMPUTER: WARP CELL ARMED!"
		FCB	0
M_NEEDCRY	FCC	"COMPUTER: COLLECT 10 CRYSTALS"
		FCB	0

* 4x6 Micro-Font (3 bytes/char, 2 rows/byte; 44 glyphs: sp, 0..9, A..Z, : . - ! + ( ))
FONT_TBL	FCB	$00,$00,$00	; ' '
		FCB	$EA,$AA,$E0	; '0'
		FCB	$4C,$44,$E0	; '1'
		FCB	$E2,$E8,$E0	; '2'
		FCB	$E2,$62,$E0	; '3'
		FCB	$AA,$E2,$20	; '4'
		FCB	$E8,$E2,$E0	; '5'
		FCB	$E8,$EA,$E0	; '6'
		FCB	$E2,$24,$40	; '7'
		FCB	$EA,$EA,$E0	; '8'
		FCB	$EA,$E2,$E0	; '9'
		FCB	$4A,$EA,$A0	; 'A'
		FCB	$CA,$CA,$C0	; 'B'
		FCB	$68,$88,$60	; 'C'
		FCB	$CA,$AA,$C0	; 'D'
		FCB	$E8,$C8,$E0	; 'E'
		FCB	$E8,$C8,$80	; 'F'
		FCB	$E8,$AE,$E0	; 'G'
		FCB	$AA,$EA,$A0	; 'H'
		FCB	$E4,$44,$E0	; 'I'
		FCB	$22,$2A,$40	; 'J'
		FCB	$AA,$CA,$A0	; 'K'
		FCB	$88,$88,$E0	; 'L'
		FCB	$AE,$AA,$A0	; 'M'
		FCB	$CE,$AA,$A0	; 'N'
		FCB	$6A,$AA,$60	; 'O'
		FCB	$CA,$C8,$80	; 'P'
		FCB	$6A,$AA,$62	; 'Q'
		FCB	$CA,$CA,$A0	; 'R'
		FCB	$68,$42,$C0	; 'S'
		FCB	$E4,$44,$40	; 'T'
		FCB	$AA,$AA,$E0	; 'U'
		FCB	$AA,$A4,$40	; 'V'
		FCB	$AA,$EE,$A0	; 'W'
		FCB	$AA,$4A,$A0	; 'X'
		FCB	$AA,$44,$40	; 'Y'
		FCB	$E2,$48,$E0	; 'Z'
		FCB	$04,$04,$00	; ':'
		FCB	$00,$00,$40	; '.'
		FCB	$00,$E0,$00	; '-'
		FCB	$44,$40,$40	; '!'
		FCB	$04,$E4,$00	; '+'
		FCB	$24,$44,$20	; '('
		FCB	$42,$22,$40	; ')'

* Maps & Phase Metadata
PHASE_MAPS	FDB	MAP1,MAP2,MAP3
PHASE_META	FDB	META1,META2,META3

* Meta: PX, PY, PDIR, EXIT_X, EXIT_Y, 8x(CX,CY), 4x(EX,EY)
META1		FCB	24,6,0,29,3
		FCB	4,4,15,3,25,6,3,20,14,23,23,14,28,28,10,12
		FCB	8,8,18,20,4,27,28,18
META2		FCB	5,5,1,16,15
		FCB	3,3,15,4,28,4,5,15,26,15,4,28,16,27,28,27
		FCB	15,6,15,25,26,5,5,26
META3		FCB	2,2,1,16,15
		FCB	15,2,29,15,16,29,2,16,15,6,24,15,15,15,12,18
		FCB	28,28,28,3,3,28,16,20

MAP1		FCB	$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$80,$00,$00,$00,$00,$00,$00,$02
		FCB	$80,$00,$00,$00,$00,$00,$00,$02,$80,$04,$00,$00,$00,$10,$00,$42
		FCB	$80,$04,$00,$00,$00,$10,$00,$42,$80,$04,$00,$00,$00,$10,$00,$42
		FCB	$80,$04,$00,$00,$00,$10,$00,$42,$80,$04,$00,$15,$55,$10,$00,$42
		FCB	$80,$04,$00,$00,$00,$10,$00,$42,$80,$04,$00,$00,$00,$15,$55,$42
		FCB	$80,$04,$00,$00,$00,$00,$00,$02,$80,$04,$00,$01,$00,$00,$00,$02
		FCB	$80,$04,$00,$01,$00,$00,$00,$02,$80,$04,$00,$01,$00,$00,$00,$02
		FCB	$80,$04,$00,$01,$00,$00,$00,$02,$80,$05,$55,$41,$00,$00,$00,$02
		FCB	$80,$00,$00,$01,$00,$00,$04,$02,$80,$00,$00,$01,$00,$00,$04,$02
		FCB	$80,$00,$00,$00,$00,$00,$04,$02,$80,$00,$00,$00,$00,$00,$04,$02
		FCB	$80,$00,$00,$00,$00,$00,$04,$02,$80,$00,$00,$55,$50,$00,$04,$02
		FCB	$80,$00,$00,$40,$10,$00,$04,$02,$81,$55,$00,$40,$00,$00,$04,$02
		FCB	$80,$00,$00,$40,$00,$00,$04,$02,$80,$00,$00,$40,$10,$00,$04,$02
		FCB	$80,$00,$00,$55,$50,$00,$04,$02,$80,$00,$00,$00,$00,$55,$54,$02
		FCB	$80,$00,$00,$00,$00,$00,$00,$02,$80,$00,$00,$00,$00,$00,$00,$02
		FCB	$80,$00,$00,$00,$00,$00,$00,$02,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA

MAP2		FCB	$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$80,$00,$00,$00,$00,$00,$00,$02
		FCB	$80,$00,$00,$00,$00,$00,$00,$02,$80,$00,$00,$00,$00,$00,$00,$02
		FCB	$80,$00,$04,$00,$00,$10,$00,$02,$80,$00,$04,$00,$00,$10,$00,$02
		FCB	$80,$00,$04,$00,$00,$10,$00,$02,$80,$00,$04,$00,$00,$10,$00,$02
		FCB	$80,$41,$55,$54,$15,$55,$41,$02,$80,$00,$04,$00,$00,$10,$00,$02
		FCB	$80,$00,$04,$00,$00,$10,$00,$02,$80,$00,$04,$00,$00,$10,$00,$02
		FCB	$80,$00,$04,$01,$00,$10,$00,$02,$80,$00,$04,$01,$00,$10,$00,$02
		FCB	$80,$00,$00,$01,$00,$00,$00,$02,$80,$00,$00,$00,$00,$00,$00,$02
		FCB	$80,$00,$00,$01,$00,$00,$00,$02,$80,$00,$04,$01,$00,$10,$00,$02
		FCB	$80,$00,$04,$01,$00,$10,$00,$02,$80,$00,$04,$01,$00,$10,$00,$02
		FCB	$80,$00,$04,$00,$00,$10,$00,$02,$80,$00,$04,$00,$00,$10,$00,$02
		FCB	$80,$00,$04,$00,$00,$10,$00,$02,$80,$41,$55,$54,$15,$55,$41,$02
		FCB	$80,$00,$04,$00,$00,$10,$00,$02,$80,$00,$04,$00,$00,$10,$00,$02
		FCB	$80,$00,$04,$00,$00,$10,$00,$02,$80,$00,$04,$00,$00,$10,$00,$02
		FCB	$80,$00,$00,$00,$00,$00,$00,$02,$80,$00,$00,$00,$00,$00,$00,$02
		FCB	$80,$00,$00,$00,$00,$00,$00,$02,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA

MAP3		FCB	$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$80,$00,$00,$00,$00,$00,$00,$02
		FCB	$80,$00,$00,$00,$00,$00,$00,$02,$80,$00,$00,$00,$00,$00,$00,$02
		FCB	$80,$55,$55,$54,$55,$55,$55,$02,$80,$40,$00,$00,$00,$00,$01,$02
		FCB	$80,$40,$00,$00,$00,$00,$01,$02,$80,$40,$00,$00,$00,$00,$01,$02
		FCB	$80,$40,$00,$00,$00,$00,$01,$02,$80,$40,$15,$55,$55,$14,$01,$02
		FCB	$80,$40,$10,$00,$00,$04,$01,$02,$80,$40,$10,$00,$00,$04,$01,$02
		FCB	$80,$40,$10,$00,$00,$04,$01,$02,$80,$40,$10,$00,$00,$04,$01,$02
		FCB	$80,$40,$10,$00,$00,$04,$01,$02,$80,$00,$00,$00,$00,$00,$01,$02
		FCB	$80,$40,$10,$00,$00,$04,$00,$02,$80,$40,$10,$00,$00,$04,$01,$02
		FCB	$80,$40,$10,$00,$00,$04,$01,$02,$80,$40,$10,$00,$00,$04,$01,$02
		FCB	$80,$40,$10,$00,$00,$04,$01,$02,$80,$40,$10,$00,$00,$04,$01,$02
		FCB	$80,$40,$14,$55,$55,$54,$01,$02,$80,$40,$00,$00,$00,$00,$01,$02
		FCB	$80,$40,$00,$00,$00,$00,$01,$02,$80,$40,$00,$00,$00,$00,$01,$02
		FCB	$80,$40,$00,$00,$00,$00,$01,$02,$80,$55,$55,$55,$15,$55,$55,$02
		FCB	$80,$00,$00,$00,$00,$00,$00,$02,$80,$00,$00,$00,$00,$00,$00,$02
		FCB	$80,$00,$00,$00,$00,$00,$00,$02,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA

* SN76489AN SFX priority & 50Hz frame streams (count_or_0_hold, bytes..., $FF=end)
SFXPRI		FCB	2,4,7,5,6,9,6,3,3,2
SFXTAB		FDB	S_LASER,S_CRIST,S_COLL,S_WARP,S_PHASE,S_OVER,S_EXPL,S_BUMP,S_ACCEL,S_DECEL

S_LASER		FCB	$06,$85,$05,$91,$A2,$08,$B4,$04,$87,$08,$A3,$0C,$06,$88,$0C,$93
		FCB	$A8,$11,$B6,$04,$82,$12,$95,$B9,$04,$8A,$19,$98,$BC,$04,$80,$23
		FCB	$9B,$BF,$FF

S_CRIST		FCB	$06,$8F,$0E,$92,$A8,$07,$B5,$00,$06,$8E,$0B,$91,$AF,$05,$B4,$00
		FCB	$06,$80,$0A,$91,$A0,$05,$B3,$00,$06,$88,$07,$92,$AC,$03,$B5,$02
		FCB	$97,$B9,$02,$9B,$BD,$FF

S_COLL		FCB	$0B,$E6,$F0,$80,$1C,$90,$A0,$21,$B0,$C0,$0C,$D2,$08,$E7,$F0,$C0
		FCB	$11,$80,$24,$90,$B1,$07,$F0,$C0,$17,$80,$2C,$91,$B2,$09,$E6,$F1
		FCB	$80,$32,$A0,$37,$92,$B2,$D5,$06,$E7,$F1,$C0,$21,$93,$B4,$06,$F2
		FCB	$C0,$29,$94,$B6,$D8,$05,$F3,$C0,$32,$96,$B8,$04,$F5,$98,$BA,$DB
		FCB	$03,$F7,$9A,$BC,$03,$F9,$9C,$BD,$03,$FB,$9D,$BE,$03,$FD,$9E,$BF
		FCB	$FF

S_WARP		FCB	$06,$80,$2D,$92,$A0,$1E,$B4,$06,$8C,$26,$92,$AD,$19,$B4,$06,$82
		FCB	$21,$92,$A1,$16,$B4,$06,$82,$1C,$92,$AC,$12,$B4,$06,$8C,$17,$92
		FCB	$AD,$0F,$B4,$06,$80,$14,$92,$A5,$0D,$B4,$06,$8E,$10,$92,$A4,$0B
		FCB	$B4,$06,$81,$0E,$92,$A6,$09,$B4,$06,$8E,$0B,$92,$AE,$07,$B4,$06
		FCB	$80,$0A,$92,$AA,$06,$B4,$06,$87,$08,$92,$AA,$05,$B4,$06,$83,$07
		FCB	$92,$AC,$04,$B4,$06,$82,$06,$92,$A1,$04,$B4,$06,$84,$05,$92,$A8
		FCB	$03,$B4,$02,$96,$B7,$02,$9A,$BB,$FF

S_PHASE		FCB	$06,$8F,$0E,$92,$CE,$1D,$D4,$00,$06,$8E,$0B,$92,$AF,$0E,$B4,$00
		FCB	$06,$80,$0A,$91,$AE,$0B,$B3,$00,$09,$88,$07,$91,$A0,$0A,$B3,$CF
		FCB	$0E,$D4,$00,$00,$03,$94,$B6,$D7,$03,$98,$BA,$DB,$03,$9C,$BD,$DE
		FCB	$FF

S_OVER		FCB	$06,$84,$0B,$92,$AC,$0D,$B4,$06,$8C,$0D,$92,$A4,$10,$B4,$06,$8E
		FCB	$10,$92,$A6,$13,$B4,$06,$8A,$14,$93,$A2,$17,$B5,$06,$80,$19,$93
		FCB	$A8,$1B,$B5,$06,$80,$1E,$93,$A8,$20,$B5,$06,$84,$24,$94,$AC,$26
		FCB	$B6,$06,$82,$2B,$94,$AA,$2D,$B6,$06,$8A,$32,$94,$A2,$35,$B6,$06
		FCB	$8C,$3A,$95,$A4,$3D,$B7,$04,$E6,$F6,$99,$BA,$03,$FA,$9C,$BD,$03
		FCB	$FD,$9E,$BF,$FF

S_EXPL		FCB	$04,$C6,$04,$E7,$F1,$03,$C6,$09,$F3,$03,$C4,$10,$F6,$04,$FA,$86
		FCB	$09,$92,$04,$FF,$8E,$06,$93,$01,$97,$01,$9B,$FF

S_BUMP		FCB	$09,$DF,$E6,$F0,$80,$2E,$90,$A0,$38,$B1,$07,$E7,$C0,$18,$F0,$80
		FCB	$35,$91,$05,$F0,$C0,$22,$92,$B3,$06,$E6,$F1,$80,$3C,$94,$B5,$06
		FCB	$E7,$C0,$2E,$F2,$96,$B7,$03,$F4,$98,$B9,$03,$F6,$9A,$BB,$03,$F9
		FCB	$9C,$BD,$03,$FC,$9E,$BF,$FF

S_ACCEL		FCB	$05,$E7,$C0,$28,$DB,$F2,$04,$C0,$20,$DB,$F1,$04,$C0,$19,$DA,$F0
		FCB	$04,$C8,$13,$DA,$F0,$04,$C0,$0F,$D9,$F0,$04,$C8,$0B,$D9,$F1,$04
		FCB	$CC,$08,$DA,$F1,$04,$CE,$06,$DB,$F2,$04,$C8,$05,$DC,$F3,$FF

S_DECEL		FCB	$05,$E7,$C8,$06,$DA,$F2,$04,$C8,$09,$DB,$F3,$04,$C0,$0E,$DC,$F4
		FCB	$04,$C0,$14,$DC,$F5,$04,$C0,$1C,$DD,$F6,$04,$C0,$26,$DE,$F8,$FF

THRUST_TBL	FCB	$CE,$27,$DB,$F7,$CE,$1A,$DB,$F6,$CE,$11,$DA,$F5
		FCB	$C0,$0C,$DA,$F4,$C2,$08,$D9,$F3,$C9,$05,$D8,$F2

*****************************************************************************
* EXTENDED RAM BUFFERS & IRQ GLOBALS (< $A000)
*****************************************************************************
TICK		RMB	1
SPUR		RMB	1
OLDIRQ		RMB	2
MAPBUF		RMB	1024

		END	START
