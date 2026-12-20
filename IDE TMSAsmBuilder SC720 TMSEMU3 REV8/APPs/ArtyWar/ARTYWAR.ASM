; FigTroniX ARTYWAR 1.0   /   SC720 - SC700 - Z80 or Z180 + TMSEMU3
; One CPU plays both batteries. CP/M COM at 0100h.
; Assemble in TMS ASM Builder REV11 or with sjasmplus --raw=ARTYWAR.COM ARTYWAR.ASM
; P/Space pause, S speed, T trace, N next field, Q/Escape quit.
; 3800h heights, 3900h scratch, 4000h sky and assets, 8000h field mirror.
; Only the initial scenery is packed. All physics and drawing run on the CPU.
        org 0100h
Heights:    equ 3800h
Temp:       equ 3900h
TraceBuf:   equ 3a00h
StackTop:   equ 4000h
Sky:        equ 4300h
SkyInk:     equ 5600h
Guns:       equ 6900h
Canvas:     equ 8000h
Colour:     equ 0a000h
RamEnd:     equ 0b600h
Hull:       equ 5
ShotLimit:  equ 24

Start:
        ld (OldSP),sp : ld hl,(6) : ld de,RamEnd
        or a : sbc hl,de : jp c,LowMem
        ld sp,StackTop : ld de,Intro : call Print
        call z180detect
        ld e,0 : jr nz,.Set
        call z180getclk
.Set:
        call TmsSetWait
        call TmsProbe
        jp z,NoTms
        ld a,r : xor 0b3h : ld (Seed+1),a
        call InitVideo

NewRound:
        ld sp,StackTop : call Hide
        call SmallSprites
        ld hl,RoundNum+3 : ld b,4 : call Increment
        ld hl,Starts : ld a,(hl) : xor 1
        ld (hl),a : ld (Turn),a : ld a,(Theme)
        inc a : cp 3 : jr c,.Map
        xor a
.Map:
        ld (Theme),a : xor a : ld (Paused),a
        ld (Shots),a : ld (Winner),a : ld (Wind),a
        ld (TraceCount),a : ld (Damage),a : ld (Notice),a
        ld (Elevation),a : ld (Power),a : ld hl,0
        ld (ArcMemory),hl : ld (Correction),hl : ld hl,Hull*257
        ld (Life),hl : ld hl,0202h : ld (Tilt),hl
        call Landscape
        call FreshField
        call ScorePanel
        call Readouts
        call Bottom
        ld a,38 : call Hold
NextShot:
        ld hl,Shots : inc (hl)
        call Plan
        call Readouts
        ld a,(Turn) : inc a
        call Announce
        call Adjust
        ld a,16 : call Hold
        ld hl,Total+5 : ld b,6 : call Increment
        call Fire
        call Impact
        ld a,(Winner) : or a : jr nz,Victory
        ld a,(Turn) : xor 1 : ld (Turn),a
        jr NextShot
Victory:
        ld hl,Wins+2 : cp 1 : jr z,.Count
        ld hl,EmberWins+2 : cp 2 : jr z,.Count
        ld hl,Ties+2
.Count:
        ld b,3 : call Increment
        call ScorePanel
        ld a,(Winner) : add a,9
        call Announce
RoundScored:
        ld a,87 : call Hold
        jp NewRound
Announce:
        ld (Notice),a : jp Bottom
Hold:
        ld (Counter),a
.Loop:
        call Tick
        ld hl,Counter : dec (hl) : jr nz,.Loop
        ret

; A logical frame spans 2, 1 or 4 refresh intervals. Bound each wait
; so that the console can still stop the program if video sync is lost.
Tick:
        push af : push bc : push de
        push hl : push ix : push iy
.Again:
        ld a,(Speed) : cp 1
        ld d,2 : jr c,.Delay
        ld d,1 : jr z,.Delay
        ld d,4
.Delay:
        ld bc,8192
.Wait:
        call TmsRegIn
        jp m,.Ready
        dec bc : ld a,b : or c
        jr nz,.Wait
.Ready:
        dec d : jr nz,.Delay
Poll:
        ld c,6 : ld e,255 : call 5
        cp 27 : jp z,Finish
        cp 3 : jp z,Finish
        cp ' ' : jr z,.Pause
        and 0dfh : cp 'Q' : jp z,Finish
        cp 'N' : jp z,NewRound
        cp 'S' : jr z,.Speed
        cp 'T' : jr z,.Trace
        cp 'P' : jr z,.Pause
        ld a,(Paused) : or a : jr nz,Tick.Again
        pop iy : pop ix : pop hl
        pop de : pop bc : pop af
        ret
.Speed:
        ld a,(Speed) : inc a : cp 3
        jr c,.Save
        xor a
.Save:
        ld (Speed),a : jr .Show
.Trace:
        ld a,(Trace) : xor 1 : ld (Trace),a
        call z,RestoreTrail
        jr .Show
.Pause:
        ld a,(Paused) : xor 1 : ld (Paused),a
.Show:
        call Bottom
        jp Tick.Again

Finish:
        ld a,Tms16k : ld e,TmsCtrl1Reg : call TmsSetReg
        ld de,Summary : jr Exit
NoTms:
        ld de,NoMsg : jr Exit
LowMem:
        ld de,MemMsg
Exit:
        call Print
        ld sp,(OldSP) : rst 0
Print:
        ld c,9 : jp 5
Increment:
        inc (hl) : ld a,(hl) : cp '9'+1
        ret c
        ld (hl),'0' : dec hl : djnz Increment
        ret
Random:
        ld hl,(Seed) : srl h : rr l
        jr nc,.Done
        ld a,h : xor 0b4h : ld h,a
.Done:
        ld (Seed),hl : ld a,h : xor l
        ret

Intro: db 13,10,'FigTroniX ARTYWAR 1.0     SC720 + TMSEMU3',13,10
        db 'One CPU plays both batteries.',13,10
        db 'P/Space pause   S speed   T trace   N new field   Q/Esc quit',13,10,'$'
NoMsg: db 'TMS video not detected.',13,10,'$'
MemMsg: db 'Free memory through B5FFh needed.',13,10,'$'
Summary: db 13,10,'ARTYWAR   '
RoundText: db 'R'
RoundNum: db '0000','   Shells '
Total: db '000000',13,10,'Azure '
Wins: db '000','   Ember '
EmberWins: db '000','   Draws '
Ties: db '000',13,10,'$'
OldSP: dw 0
Seed: dw 0cd39h
Speed: db 0
Paused: db 0
Trace: db 1
Theme: db 2
Starts: db 1
Turn: db 0
Life: db 5,5
Pads: db 0,0
Tilt: db 2,2
Shots: db 0
Winner: db 0
Damage: db 0
Counter: db 0
Notice: db 0
Wind: db 0
TraceCount: db 0
Elevation: db 0
Power: db 0

; Each gun uses its own forward X axis. Positions and velocities use 8.8
; fixed point. Wind is a signed horizontal acceleration. At step N,
; distance = N*V + acceleration*N*(N-1)/2, in either direction.
Plan:
.Wind:
        call Random
        and 7 : jr z,.Wind
        sub 4 : ld b,a : ld a,(Wind)
        cp b : jr z,.Wind
        ld a,b : ld (Wind),a : ld a,(Turn)
        or a : ld a,b : jr z,.Left
        neg
.Left:
        call SignExtend
        ld (Accel),hl : ld a,(Turn) : ld hl,Pads
        call Index
        ld a,(hl) : sub 9 : ld (StartY),a
        ld a,(Turn) : xor 1 : ld hl,Pads
        call Index
        ld a,(hl) : sub 5 : ld (GoalY),a
        ld hl,ArcMemory : ld a,(Turn) : call Index
        ld a,(hl) : or a : jr nz,.Prior
        call Random
        and 24 : add a,64
.Prior:
        ld (Span),a : ld a,192 : ld (Range),a
; Try successively higher arcs with the live crater map. Occasionally
; take an early low shot to dig through a blocking ridge.
.Retry:
        call Solve
        call Launch
.Test:
        call Step
        or a : jr z,.Test
        ld a,(PosX+1) : cp 164 : jr nc,.Set
        ld a,(Span) : cp 112 : jr nc,.Set
        ld a,(Shots) : cp 5 : jr nc,.Higher
        call Random
        and 7 : jr z,.Set
.Higher:
        ld a,(Span) : add a,8 : ld (Span),a
        jr .Retry
; Independent ranging error narrows as the batteries get more shots.
.Set:
        call Random
        and 63 : sub 32 : ld b,a
        ld a,(Shots) : cp 5 : jr c,.Aim
        sra b : cp 9 : jr c,.Aim
        sra b
.Aim:
        ld hl,Correction : ld a,(Turn) : call Index
        ld a,(hl) : cp 127 : jr nz,.Correct
        sra b : xor a
.Correct:
        add a,b : add a,192 : ld (Range),a
        call Solve
        jp Gauges

; A battery remembers where its own last shell fell. A ridge strike
; raises the next arc. A distant landing shifts the next range estimate
; back toward the target. A direct hit reduces the remaining scatter.
Observe:
        ld hl,ArcMemory : ld a,(Turn) : call Index
        ld a,(Span) : ld (hl),a : ld b,127
        ld a,(Contact) : cp 2 : jr z,.Store
        ld a,(PosX+1) : cp 166 : jr nc,.Range
        ld a,(hl) : cp 112 : jr nc,.Range
        add a,8 : ld (hl),a
.Range:
        ld b,6 : ld a,(PosX+1) : cp 184
        jr c,.Store
        ld b,0 : cp 201 : jr c,.Store
        ld b,-6
.Store:
        ld hl,Correction : ld a,(Turn) : call Index
        ld (hl),b : ret
ArcMemory: dw 0
Correction: dw 0

; unsigned HL / C, C is 1..255. HL quotient, A remainder.
Divide:
        ld b,16 : xor a
.Loop:
        add hl,hl : rla : jr c,.Sub
        cp c : jr c,.Next
.Sub:
        sub c : inc l
.Next:
        djnz .Loop
        ret
SignExtend:
        ld l,a : add a,a : sbc a,a
        ld h,a : ret
Index:
        ld e,a : ld d,0 : add hl,de
        ret
NegHL:
        ex de,hl : ld hl,0 : or a
        sbc hl,de : ret

Solve:
        ld a,(Span) : ld c,a : ld a,(Range)
        ld h,a : ld l,0 : call Divide
        ld de,(Accel) : ld a,c : srl a
        ld b,a
.Wind:
        or a : sbc hl,de : djnz .Wind
        ld (LaunchX),hl : ld a,(StartY) : ld b,a
        ld a,(GoalY) : sub b
        push af : jp p,.Positive
        neg
.Positive:
        ld h,a : ld l,0 : call Divide
        pop af
        call m,NegHL
        ld b,c : dec b : ld de,-7
.Drop:
        add hl,de : djnz .Drop
        ld (LaunchY),hl : ret

; Degrees from a slope table. Power is a scaled speed estimate.
Gauges:
        ld hl,(LaunchY) : call NegHL
        call Shr3
        ld (Vertical),a : ld hl,(LaunchX) : call Shr3
        ld b,a : ld a,(Vertical) : ld d,a
        add a,b : ld c,a : ld a,d
        cp b : jr nc,.Sort
        ld d,b : ld b,a
.Sort:
        ld a,b : srl a : srl a
        add a,d : ld b,a : srl a
        srl a : cpl : inc a
        add a,b : cp 100 : jr c,.Save
        ld a,99
.Save:
        ld (Power),a : ld a,(Vertical) : ld l,a
        ld h,0 : ld b,6
.Scale:
        add hl,hl : djnz .Scale
        call Divide
        ld a,l : ld hl,Angles : call Index
        ld a,(hl) : ld (Elevation),a : ld b,0
.Frame:
        cp 25 : jr c,.Done
        sub 10 : inc b : jr .Frame
.Done:
        ld a,b : cp 7 : jr c,.FrameOK
        ld a,6
.FrameOK:
        ld (AimTilt),a : ret
Shr3:
        ld b,3
.A:
        srl h : rr l : djnz .A
        ld a,l : ret
Launch:
        ld hl,0 : ld (PosX),hl : ld a,(StartY)
        ld h,a : ld (PosY),hl : ld hl,(LaunchX)
        ld (VX),hl : ld hl,(LaunchY) : ld (VY),hl
        xor a : ld (Age),a : ret

; Return 0 in flight, 1 ground, 2 gun, 3 outside the field.
Step:
        ld hl,Age : inc (hl) : ld hl,(PosX)
        ld de,(VX) : add hl,de : ld (PosX),hl
        ld b,h : ld hl,(Accel) : add hl,de
        ld (VX),hl : ld hl,(PosY) : ld de,(VY)
        add hl,de : ld (PosY),hl : ld c,h
        ld hl,14 : add hl,de : ld (VY),hl
        ld a,(Turn) : or a : ld a,b
        jr z,.Forward
        ld a,224 : sub b : jr .Position
.Forward:
        add a,32
.Position:
        ld (ShellX),a : ld a,c : ld (ShellY),a
        cp 175 : jr nc,.Miss
        cp 28 : jr c,.Miss
        ld a,b : cp 221 : jr nc,.Miss
        ld a,(Age) : cp 158 : jr nc,.Miss
        ld a,b : sub 181 : cp 23
        jr nc,.TestGround
        ld a,(GoalY) : sub 7 : cp c
        jr c,.Hit
        jr z,.Hit
.TestGround:
        ld a,(ShellX) : srl a : ld l,a
        ld h,Heights/256 : ld a,c : cp (hl)
        jr nc,.Ground
        xor a : ret
.Ground:
        ld a,1 : ret
.Hit:
        ld a,2 : ret
.Miss:
        ld a,3 : ret

; Life is reduced only by an impact close enough to this target.
DamageTest:
        xor a : ld (Damage),a : ld a,(Contact)
        cp 3 : ret z
        cp 2
        ld a,3 : jr z,.Take
        ld a,(PosX+1) : sub 192 : jr nc,.DX
        neg
.DX:
        ld b,a : ld a,(GoalY) : ld c,a
        ld a,(ShellY) : sub c : jr nc,.DY
        neg
.DY:
        cp b : jr c,.Ordered
        ld c,a : ld a,b : ld b,c
.Ordered:
        srl a : add a,b : cp 24
        ret nc
        cp 17
        ld a,1 : jr nc,.Take
        inc a
.Take:
        ld (Damage),a : ld b,a : ld a,(Turn)
        xor 1 : ld hl,Life : call Index
        ld a,(hl) : sub b : jr c,.Kill
        ld (hl),a : ret nz
.Kill:
        ld (hl),0 : ld a,(Turn) : inc a
        ld (Winner),a : ret
Decide:
        ld a,(Winner) : or a : ret nz
        ld a,(Shots) : cp ShotLimit : ret c
        ld hl,Life+1 : ld a,(Life) : cp (hl)
        ld a,3 : jr z,.Result
        ld a,2 : jr c,.Result
        dec a
.Result:
        ld (Winner),a : ret

Accel:   dw 0
Span:    db 0
Range:   db 0
StartY:  db 0
GoalY:   db 0
LaunchX: dw 0
LaunchY: dw 0
PosX:    dw 0
PosY:    dw 0
VX:      dw 0
VY:      dw 0
Age:     db 0
Vertical: db 0
AimTilt: db 0
ShellX:  db 0
ShellY:  db 0
Contact: db 0

; Heights are sampled every two pixels. Interpolate ten segments
; between the batteries, with a new set of peaks each round.
Landscape:
        call BaseHeight
        ld (Pads),a : ld (Nodes),a : ld hl,Heights
        ld b,24 : call Level
        call BaseHeight
        ld (Pads+1),a : ld (Nodes+10),a : ld hl,Heights+104
        ld b,24 : call Level
        ld de,Nodes+1 : ld b,9
.Pick:
        call Random
        and 31 : ld hl,Baseline-Nodes-1 : add hl,de
        add a,(hl) : ld (de),a : inc de
        djnz .Pick
        ld ix,Nodes : ld de,Heights+24
.Segment:
        ld a,(ix+1) : sub (ix+0)
        call SignExtend
        ld (Rise),hl : ld h,0 : ld l,(ix+0)
        add hl,hl : add hl,hl : add hl,hl
        ld b,8
.Plot:
        push bc : push hl : call Shr3
        ld c,a : call Random
        and 3 : add a,c : dec a
        ld (de),a : inc e
        pop hl : ld bc,(Rise) : add hl,bc
        pop bc : djnz .Plot
        inc ix : ld a,e : cp 104
        jr nz,.Segment
        ret
BaseHeight:
        call Random
        and 24 : add a,128 : ret
Level:
        ld (hl),a : inc l : djnz Level
        ret
Baseline: db 106,89,74,81,100,79,73,93,112
Nodes: ds 11,0
Rise: dw 0

; Cut a circular profile on impact. A damaged gun support can settle,
; leaving a fresh launch height and a changed ridge for both teams.
Crater:
        ld b,0
.Loop:
        ld a,(ShellX) : sub b : jr nc,.Size
        neg
.Size:
        cp 22 : jr nc,.Skip
        ld hl,Bowl : call Index
        ld a,(ShellY) : add a,(hl) : cp 171
        jr c,.Bound
        ld a,170
.Bound:
        ld h,Heights/256 : ld l,b : srl l
        cp (hl) : jr c,.Skip
        ld (hl),a
.Skip:
        inc b : inc b : jr nz,.Loop
        ld a,(Damage) : or a : jr z,.Plateaus
        ld a,(Turn) : xor 1 : ld hl,Pads
        call Index
        ld a,(hl) : cp 160 : jr nc,.Plateaus
        add a,8 : ld (hl),a
.Plateaus:
        ld hl,Heights+8 : ld a,(Pads) : ld b,16
        call Level
        ld hl,Heights+104 : ld a,(Pads+1) : ld b,16
        call Level
        ld a,(ShellX) : sub 32 : jr c,.West
        cp 48 : jr nc,.Align
.West:
        xor a
.Align:
        and 0f8h : ld (LeftEdge),a : ld a,(ShellX)
        add a,40 : jr c,.East
        cp 208 : jr c,.End
.East:
        xor a
.End:
        and 0f8h : ld (RightEdge),a : call Terrain
        call BothGuns
        ld a,8 : jp Flush

; Copy a packed background into RAM and change its palette on each
; field. The clear sky is retained so craters expose the distant peaks.
FreshField:
        ld hl,Artwork : ld de,Sky : call Expand
        call DrawFrame
        call ShiftHorizon
        ld a,(Theme) : ld hl,Worlds : call Offset16
        ld (Palette),hl : ld de,Temp
.Map:
        ld a,e : and 15 : call Translate
        ld b,a : ld a,e : rrca
        rrca : rrca : rrca
        and 15 : call Translate
        rlca : rlca : rlca
        rlca : or b : ld (de),a
        inc e : jr nz,.Map
        ld hl,SkyInk : ld d,Temp/256
.Paint:
        ld e,(hl) : ld a,(de) : ld (hl),a
        inc hl : ld a,h : cp Guns/256
        jr nz,.Paint
        ld hl,Sky : ld de,Canvas+0300h : ld bc,1300h
        ldir
        ld hl,SkyInk : ld de,Colour+0300h : ld bc,1300h
        ldir
        xor a : ld (LeftEdge),a : ld (RightEdge),a
        call Terrain
        call BothGuns
        ld a,3 : jp Flush
; Move the ringed planet and skyline to a different sector each round.
ShiftHorizon:
        ld a,(Theme) : or a : ret z
        ld b,128 : cp 1 : jr z,.Select
        ld b,64
.Select:
        ld h,Sky/256
.Page:
        push bc : ld l,0
        push hl : ld de,3b00h : ld c,b
        ld b,0 : ldir
        pop de
        push de : ld c,l : xor a
        sub c : ld c,a : ldir
        ld hl,3b00h
        pop ix : pop bc
        push ix : push bc : ld c,b
        ld b,0 : ldir
        pop bc : pop hl : inc h
        ld a,h : cp Guns/256 : jr nz,.Page
        ret
Translate:
        ld hl,(Palette) : ld c,a : ld a,l
        add a,c : ld l,a : jr nc,.Read
        inc h
.Read:
        ld a,(hl) : ret
Offset16:
        add a,a : add a,a : add a,a
        add a,a : jp Index
Worlds:
        db 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
        db 0,1,4,7,4,5,5,7,7,7,14,15,4,5,14,15
        db 0,1,12,3,4,12,2,7,3,7,11,14,2,2,14,15
Palette: dw 0

; Four samples produce a mask for each 8 by 1 pattern and colour pair.
; A full row of rock restarts the sequence of surface and strata inks.
Terrain:
        ld a,(LeftEdge) : ld c,a
.Column:
        ld d,88h : ld e,c : ld b,64
        xor a : ld (SlopeRows),a : ld iy,Rock
.Row:
        ld a,c : srl a : ld l,a
        ld h,Heights/256 : ld a,b
        push de : ld e,0 : cp (hl)
        rl e : inc l : cp (hl)
        rl e : inc l : cp (hl)
        rl e : inc l : cp (hl)
        rl e
        ld a,e
        pop de : cpl : and 15
        jr z,.Sky
        cp 15 : jr z,.Soil
        ld hl,Masks : call Plus
        ld a,(hl) : ld (de),a : ld a,d
        sub 2dh : ld h,a : ld l,e
        ld a,(hl) : and 15
        push bc : ld c,a : ld hl,SlopeRows
        inc (hl) : ld a,(hl) : cp 3
        ld a,0f0h : jr c,.Lip
        ld a,(hl) : cp 5
        ld a,0b0h : jr c,.Lip
        ld a,60h
.Lip:
        ld h,Temp/256 : ld l,a : ld a,(hl)
        and 0f0h : or c
        pop bc : jr .Ink
.Sky:
        ld h,d : ld l,e : res 7,h
        set 6,h
        ld a,(hl) : ld (de),a : ld a,h
        add a,13h : ld h,a : ld a,(hl)
        jr .Ink
.Soil:
        ld a,(iy+0) : ld (de),a : ld a,(iy+1)
        ld hl,Temp : ld l,a : ld a,(hl)
        inc iy : inc iy
.Ink:
        set 5,d
        ld (de),a : res 5,d : inc b
        ld a,b : cp 176 : jr z,.Advance
        and 7 : jr z,.NextRow
        inc e : jp .Row
.NextRow:
        inc d : ld e,c : jp .Row
.Advance:
        ld a,c : add a,8 : ld c,a
        ld a,(RightEdge) : cp c : jp nz,.Column
        ret
Plus:
        add a,l : ld l,a : ret nc
        inc h : ret
Masks: db 0,3,12,15,48,51,60,63,192,195,204,207,240,243,252,255
SlopeRows: db 0
LeftEdge: db 0
RightEdge: db 0

; Send only the dirty interval. A width of zero denotes all 256 pixels.
Flush:
        ld d,a : ld a,(LeftEdge) : ld e,a
        ld a,(RightEdge) : sub e : ld c,a
        ld b,0 : jr nz,.Row
        inc b
.Row:
        call WritePair
        inc d : ld a,d : cp 22
        jr nz,.Row
        ret
WritePair:
        push bc : ld h,d : ld l,e
        set 7,h
        call TmsWrite
        pop bc
        push bc : set 5,d
        ld h,d : ld l,e : set 7,h
        call TmsWrite
        res 5,d
        pop bc : ret

; Literal spans, nearby runs and absolute back-references in the
; background and gun tiles. No VRAM reads are required.
Expand:
        ld a,(hl) : inc hl : or a
        ret z
        jp m,.Match
        ld b,0 : ld c,a : ldir
        jr Expand
.Match:
        ld c,a : and 63 : add a,3
        ld b,a : bit 6,c : jr nz,.Far
        ld c,(hl) : inc hl
        push hl : ld h,d : ld l,e
        push bc : ld b,0 : or a
        sbc hl,bc
        pop bc : ld c,b : jr .Copy
.Far:
        ld c,(hl) : inc hl
        push hl : ld h,(hl) : ld l,c
        pop ix : inc ix
        push ix : ld c,b
.Copy:
        ld b,0 : ldir
        pop hl : jp Expand

; Guns are part of the bitmap. Each frame has three pattern strips
; followed by the matching ink. Empty strips restore the sky.
BothGuns:
        xor a
        call ComposeGun
        ld a,1 : jp ComposeGun
Adjust:
        ld a,(Turn) : ld hl,Tilt : call Index
        ld a,(AimTilt) : cp (hl) : ret z
        jr c,.Lower
        inc (hl) : jr .Moved
.Lower:
        dec (hl)
.Moved:
        ld a,(Turn) : call ComposeGun
        ld de,(GunAddr) : ld bc,32 : call WritePair
        inc d
        call WritePair
        inc d
        call WritePair
        ld a,4 : call Hold
        jr Adjust
ComposeGun:
        ld (GunID),a : ld hl,Pads : call Index
        ld a,(hl) : rrca : rrca
        rrca : sub 3 : ld d,a
        ld e,16 : ld a,(GunID) : or a
        jr z,.Here
        ld e,208
.Here:
        ld (GunAddr),de : ld hl,Life : call Index
        ld a,(hl) : or a : ld a,7
        jr z,.Type
        ld hl,Tilt : ld a,(GunID) : call Index
        ld a,(hl)
.Type:
        ld b,a : ld a,(GunID) : rlca
        rlca : rlca : add a,b
        ld b,a : ld hl,Guns : ld de,192
        or a : jr z,.Frame
.Add:
        add hl,de : djnz .Add
.Frame:
        push hl
        pop ix : ld de,96 : add hl,de
        push hl
        pop iy : ld de,(GunAddr) : set 7,d
        ld b,3
.Line:
        push de : ld c,32
.Next:
        ld a,(iy+0) : or a : jr z,.Clear
        set 5,d
        ld (de),a : res 5,d
        ld a,(ix+0) : ld (de),a : jr .Continue
.Clear:
        ld h,d : ld l,e : res 7,h
        set 6,h
        ld a,(hl) : ld (de),a : ld a,h
        add a,13h : ld h,a : ld a,(hl)
        set 5,d
        ld (de),a : res 5,d
.Continue:
        inc ix : inc iy : inc e
        dec c : jr nz,.Next
        pop de : inc d : djnz .Line
        ret
GunID:   db 0
GunAddr: dw 0

; Flight and impact effects. Four hardware sprites at most per line.
Fire:
        call Launch
        ld a,(Turn) : add a,3
        call Announce
        call SmallSprites
        ld a,3 : ld (DotClock),a
.Loop:
        call Step
        ld (Contact),a : or a : ret nz
        ld a,(Age) : cp 4 : jr c,.Loop
        cp 7 : jr nc,.Ball
        ld hl,(ShellX) : ld (LastXY),hl : ld (TailXY),hl
        ld a,1 : call Effect
        call Tick
        jr .Loop
.Ball:
        call Comet
        xor a
        call Effect
        ld a,(Trace) : or a : jr z,.Show
        ld hl,DotClock : dec (hl)
        call z,Dot
.Show:
        call Tick
        jr .Loop

; Two frames of previous motion provide a directional, moving tail.
Comet:
        ld hl,(ShellX) : ld de,(LastXY) : ld a,d
        sub h : ld (Script+8),a : ld a,e
        sub l : ld (Script+9),a
        push de : ld de,(TailXY) : ld a,d
        sub h : ld (Script+12),a : ld a,e
        sub l : ld (Script+13),a
        pop de : ld a,(Age) : and 1
        ret nz
        ld (TailXY),de : ld (LastXY),hl : ret
LastXY: dw 0
TailXY: dw 0
DotClock: db 0

Impact:
        call Observe
        call DamageTest
        call Decide
        ld a,(Contact) : cp 3 : jr nz,.Burst
        call Hide
        call RestoreTrail
        ld a,5 : call Announce
        ld a,22 : jp Hold
.Burst:
        ld a,(Damage) : add a,6
        call Announce
        call ScorePanel
        ld a,(ShellY) : cp 157 : jr c,.Safe
        ld a,156
.Safe:
        ld (BlastY),a : ld a,(ShellX) : cp 19
        jr nc,.West
        ld a,19
.West:
        cp 237 : jr c,.East
        ld a,236
.East:
        ld (BlastX),a : call Hide
        ld a,3 : call TmsSpriteConfig
        ld a,2 : call Boom
        ld a,3 : call Boom
        ld a,4 : call Boom
        call RestoreTrail
        call Crater
        ld a,5 : call Boom
        ld a,6 : call Boom
        ld a,7 : call Boom
        ld a,8 : call Boom
        ld a,9 : call Boom
        call Hide
        call SmallSprites
        jp Fragments
Boom:
        call Effect
        ld a,3 : jp Hold

; Ballistic debris on four short arcs. The last frame clears the
; sprites, leaving only the altered terrain and surviving guns.
Fragments:
        ld ix,Debris : ld b,18
.Frame:
        push bc : ld de,(TmsSpriteAttrAddr) : call TmsWriteAddr
        ld c,4
.Part:
        ld a,(BlastY) : add a,(ix+0)
        call TmsRamOut
        inc ix : ld a,(BlastX) : sub 8
        add a,(ix+0) : cp 240 : jr nc,.Outside
        call TmsRamOut
        ld a,44 : call TmsRamOut
        ld a,(ix+1) : call TmsRamOut
        jr .Next
.Outside:
        xor a
        call TmsRamOut
        call TmsRamOut
        call TmsRamOut
.Next:
        inc ix : inc ix : dec c
        jr nz,.Part
        ld a,208 : call TmsRamOut
        call Tick
        pop bc : djnz .Frame
        jp Hide
SmallSprites:
        ld a,2 : jp TmsSpriteConfig
Hide:
        ld de,(TmsSpriteAttrAddr) : call TmsWriteAddr
        ld a,208 : jp TmsRamOut
Effect:
        push af : ld de,(TmsSpriteAttrAddr) : call TmsWriteAddr
        pop af
        push af : ld hl,Script : call Offset16
        pop af : cp 2 : jr nc,.Big
        ld a,(ShellX) : cp 8 : jr nc,.Pos
        ld a,8
.Pos:
        sub 8 : ld e,a : ld a,(ShellY)
        sub 9 : ld d,a : jr .Begin
.Big:
        ld a,(BlastX) : sub 16 : ld e,a
        ld a,(BlastY) : sub 17 : ld d,a
.Begin:
        ld b,4
.Part:
        ld a,(hl) : add a,d
        call TmsRamOut
        inc hl : ld a,(hl) : add a,e
        call TmsRamOut
        inc hl : ld a,(hl) : call TmsRamOut
        inc hl : ld a,(hl) : call TmsRamOut
        inc hl : djnz .Part
        ld a,208 : jp TmsRamOut
BlastX: db 0
BlastY: db 0

; Draw the dotted arc as temporary VRAM overrides. Keep an address
; list so the original pixels, highlights and shadows can be restored.
Dot:
        ld a,3 : ld (DotClock),a : ld a,0f0h
        ld (TrailInk),a : call MarkDot
        ld hl,ShellY : inc (hl) : ld a,0a0h
        ld (TrailInk),a : call MarkDot
        ld hl,ShellY : dec (hl) : ret
TrailInk: db 0
MarkDot:
        ld a,(ShellY) : ld c,a : srl a
        srl a : srl a : ld d,a
        ld a,(ShellX) : ld b,a : xor c
        and 7 : xor b : ld e,a
        ld a,(TraceCount) : ld l,a : ld h,TraceBuf/256
        ld (hl),e : inc l : ld (hl),d
        inc l : ld a,l : ld (TraceCount),a
        ld a,b : and 7 : ld hl,Bits
        call Plus
        ld b,(hl) : call TmsWriteAddr
        ld h,d : ld l,e : set 7,h
        ld a,(hl) : or b : call TmsRamOut
        set 5,d : set 5,h
        call TmsWriteAddr
        ld a,(hl) : and 15 : ld b,a
        ld a,(TrailInk) : or b : jp TmsRamOut
RestoreTrail:
        ld a,(TraceCount) : or a : ret z
        srl a : ld b,a : ld hl,TraceBuf
.Next:
        ld e,(hl) : inc hl : ld d,(hl)
        inc hl
        push hl : call TmsWriteAddr
        ld h,d : ld l,e : set 7,h
        ld a,(hl) : call TmsRamOut
        set 5,d : set 5,h
        call TmsWriteAddr
        ld a,(hl) : call TmsRamOut
        pop hl : djnz .Next
        xor a : ld (TraceCount),a : ret
Bits: db 192,192,48,48,12,12,3,3

; The top strip carries wins, armour, direction of wind and gun settings.
; The bottom strip has round, shot status, speed, and trace indicator.
InitVideo:
        call TmsBitmap
        ld a,TmsBlack : call TmsBackground
        call SmallSprites
        call Hide
        ld hl,Sprites : ld de,(TmsSpritePatternAddr) : ld bc,384
        jp TmsWrite
DrawFrame:
        ld hl,7500h : ld de,0 : ld bc,768
        call TmsWrite
        ld de,2000h : ld bc,768 : call TmsWrite
        ld de,1600h : ld bc,512 : call TmsWrite
        ld de,3600h : ld bc,512 : jp TmsWrite
ScorePanel:
        ld hl,Wins : ld de,56 : ld c,3
        call Text
        ld hl,EmberWins : ld de,176 : ld c,3
        call Text
        ld a,(Life) : ld de,0100h : call Shields
        ld a,(Life+1) : ld de,01b0h
Shields:
        ld c,a : call TmsWriteAddr
        ld d,5
.Sector:
        ld hl,Spent : ld a,c : or a
        jr z,.Write
        dec c : ld hl,Solid
.Write:
        ld b,16
.Loop:
        ld a,(hl) : call TmsRamOut
        inc hl : djnz .Loop
        dec d : jr nz,.Sector
        ret
Readouts:
        ld hl,Values+1 : ld a,(Elevation) : call TwoDigits
        ld hl,Values+6 : ld a,(Power) : call TwoDigits
        ld hl,Sequence+5 : ld a,(Shots) : call TwoDigits
        ld a,(Wind) : ld hl,WindMsg+5 : ld b,'>'
        or a : jp p,.Right
        ld b,'<' : neg
.Right:
        ld (hl),'=' : inc hl : ld (hl),'='
        or a : jr z,.Calm
        ld (hl),b : dec hl : ld (hl),b
.Calm:
        add a,'0' : ld (WindMsg+8),a : ld hl,Values
        ld de,0208h : ld c,8 : call Text
        ld hl,WindMsg : ld de,0258h : ld c,10
        call Text
        ld hl,Sequence : ld de,02c0h : ld c,7
        jp Text
TwoDigits:
        ld (hl),'0'
.Loop:
        cp 10 : jr c,.Done
        sub 10 : inc (hl) : jr .Loop
.Done:
        inc hl : add a,'0' : ld (hl),a
        ret
Bottom:
        ld hl,RoundText : ld de,1708h : ld c,5
        call Text
        ld a,(Notice) : ld hl,Messages : or a
        jr nz,.Status
        ld a,(Theme) : ld hl,Maps
.Status:
        call Offset16
        ld a,(Paused) : or a : jr z,.Text
        ld hl,PauseMsg
.Text:
        ld de,1740h : ld c,16 : call Text
        ld a,(Speed) : ld hl,Mode : ld (hl),' '
        ld de,5831h : or a : jr z,.Save
        ld e,'2' : cp 1 : jr z,.Save
        ld (hl),'1' : ld de,322fh
.Save:
        ld (Mode+1),de : ld a,(Trace) : or a
        ld a,' ' : jr z,.Off
        ld a,'T'
.Off:
        ld (Mode+4),a : ld hl,Mode : ld de,17c8h
        ld c,5 : jp Text
Text:
        call TmsWriteAddr
.Char:
        ld a,(hl) : inc hl
        push hl : sub 32 : ld l,a
        ld h,0 : add hl,hl : add hl,hl
        add hl,hl : ld de,Font : add hl,de
        ld b,8
.Byte:
        ld a,(hl) : call TmsRamOut
        inc hl : djnz .Byte
        pop hl : dec c : jr nz,.Char
        ret
WindMsg: db 'WIND >> 0 '
Values: db 'A00* P00'
Sequence: db 'SHOT 00'
Mode: db ' 1X T'

PauseMsg:
        db "     PAUSED     "
Maps:
        db "  SUNSET PASS   "
        db "   ICE RIDGE    "
        db "  JADE CRATER   "
Messages:
        db "                "
        db "   AZURE AIMS   "
        db "   EMBER AIMS   "
        db "  AZURE FIRES   "
        db "  EMBER FIRES   "
        db "   OFF TARGET   "
        db "     CRATER     "
        db "  GLANCING HIT  "
        db "   BLAST HIT    "
        db "   DIRECT HIT   "
        db "   AZURE WINS   "
        db "   EMBER WINS   "
        db "      DRAW      "
Font:
        db 0,0,0,0,0,0,0,0,16,16,16,16,16,0,16,0,0,0,0,0,0,0
        db 0,0,40,124,40,40,124,40,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,48,72,48,0,0,0,0,0
        db 0,16,16,124,16,16,0,0,0,0,0,0,0,0,0,0,0,0,0,124,0,0
        db 0,0,0,0,0,0,0,24,24,0,4,4,8,16,32,64,64,0,56,68,76,84
        db 100,68,56,0,16,48,16,16,16,16,56,0,120,4,4,56,64,64,124,0,120,4
        db 4,56,4,4,120,0,8,24,40,72,124,8,8,0,124,64,64,120,4,4,120,0
        db 56,64,64,120,68,68,56,0,124,4,8,16,32,32,32,0,56,68,68,56,68,68
        db 56,0,56,68,68,60,4,4,56,0,0,24,24,0,24,24,0,0,0,0,0,0
        db 0,0,0,0,4,8,16,32,16,8,4,0,0,0,124,0,124,0,0,0,64,32
        db 16,8,16,32,64,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 56,68,68,124,68,68,68,0,120,68,68,120,68,68,120,0,60,64,64,64,64,64
        db 60,0,120,68,68,68,68,68,120,0,124,64,64,120,64,64,124,0,124,64,64,120
        db 64,64,64,0,60,64,64,92,68,68,60,0,68,68,68,124,68,68,68,0,56,16
        db 16,16,16,16,56,0,28,8,8,8,8,72,48,0,68,72,80,96,80,72,68,0
        db 64,64,64,64,64,64,124,0,68,108,84,84,68,68,68,0,68,100,100,84,76,76
        db 68,0,56,68,68,68,68,68,56,0,120,68,68,120,64,64,64,0,56,68,68,68
        db 84,72,52,0,120,68,68,120,80,72,68,0,60,64,64,56,4,4,120,0,124,16
        db 16,16,16,16,16,0,68,68,68,68,68,68,56,0,68,68,68,68,68,40,16,0
        db 68,68,68,84,84,108,68,0,68,68,40,16,40,68,68,0,68,68,40,16,16,16
        db 16,0,124,4,8,16,32,64,124,0
Angles:
        db 0,1,2,3,4,5,6,7,8,9,10,12,13,14,16,17,18,20,21,23,24,26
        db 28,29,31,33,34,36,38,40,41,43,45,47,49,50,52,54,56,57,59,61,62,64
        db 66,67,69,70,72,73,74,76,77,78,80,81,82,83,84,85,86,87,88,89,90
Bowl:
        db 22,21,21,21,21,21,21,20,20,20,19,19,18,17,16,16,15,13,12,11,9,6
Rock:
        db 255,241,255,177,219,182,85,150,255,97,187,97,253,97,84,97,170,97,17,97,66,97
        db 0,17,34,65,85,65,129,65,0,17,0,17,128,65,34,65,85,65,170,65,84,65
        db 16,65,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17
        db 0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,128,65,34,65,85,65
        db 170,65,84,65,16,65,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17
        db 0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17
        db 0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17
        db 0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17
        db 0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17
        db 0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17,0,17
        db 0,17,0,17
Solid:
        db 0,31,31,63,63,127,0,0,0,255,255,254,254,252,0,0
Spent:
        db 0,31,16,32,32,127,0,0,0,255,1,2,2,252,0,0
Script:
        db 0,0,0,15,0,0,4,10,0,0,0,8,0,0,44,9,0,0,4,15,0,0
        db 20,11,0,0,8,8,0,0,0,0,0,0,4,15,0,0,8,11,0,0,20,8
        db 0,0,0,0,0,0,8,15,0,0,20,11,0,0,12,10,0,0,16,8,0,0
        db 8,11,0,0,12,8,252,0,28,15,0,0,16,6,255,0,20,15,0,0,24,9
        db 251,254,28,11,252,3,28,8,254,0,24,8,248,3,32,11,246,253,28,8,251,0
        db 40,10,245,3,36,15,242,253,32,11,252,0,28,6,250,254,40,14,240,3,36,11
        db 238,253,36,8,245,0,40,14,252,254,40,6,242,3,36,6,237,253,36,14,241,0
        db 40,5,254,254,44,8
Sprites:
        db 0,0,0,0,0,0,3,3,3,3,0,0,0,0,0,0,0,0,0,0,0,0
        db 192,192,192,192,0,0,0,0,0,0,0,0,0,0,0,3,7,7,7,7,3,0
        db 0,0,0,0,0,0,0,0,0,192,224,224,224,224,192,0,0,0,0,0,0,0
        db 0,3,15,15,31,31,31,31,15,15,3,0,0,0,0,0,0,192,240,240,248,248
        db 248,248,240,240,192,0,0,0,0,0,7,31,31,63,63,63,63,63,63,31,31,7
        db 0,0,0,0,224,248,248,252,252,252,252,252,252,248,248,224,0,0,3,15,31,63
        db 127,127,255,255,255,255,127,127,63,31,15,3,192,240,248,252,254,254,255,255,255,255
        db 254,254,252,248,240,192,0,1,1,17,9,7,7,255,255,7,7,9,17,1,1,0
        db 0,128,128,136,144,224,224,255,255,224,224,144,136,128,128,0,0,15,31,56,112,96
        db 96,96,96,96,96,112,56,31,15,0,0,240,248,28,14,6,6,6,6,6,6,14
        db 28,248,240,0,2,13,24,32,96,64,128,64,192,128,64,64,32,40,11,2,192,176
        db 12,0,6,0,3,2,1,3,2,4,0,20,96,192,1,1,32,32,32,0,0,0
        db 0,0,0,32,32,32,1,1,0,8,8,8,0,0,0,0,0,0,0,0,8,8
        db 8,0,4,0,32,0,0,0,0,0,0,0,0,32,0,0,32,4,0,128,16,2
        db 0,0,2,0,0,2,0,0,2,0,16,0,0,0,0,0,0,2,8,1,4,0
        db 2,8,0,0,0,0,0,0,0,0,128,16,64,0,32,128,16,64,0,0,0,0
        db 0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,128,128,0,0,0,0,0,0,0
Artwork:
        db 5,0,0,0,1,0,148,1,2,64,0,189,1,1,32,171,47,2,8,128,170,49,191,1,1,4
        db 144,10,2,0,128,130,139,145,47,1,16,128,210,1,112,163,163,1,1,159,24,2,64,224,192,28
        db 67,146,103,140,163,1,2,134,61,8,3,7,0,0,7,31,224,128,137,37,3,192,240,3,134,43
        db 2,128,192,128,7,135,201,137,13,148,107,213,235,67,1,96,128,232,128,65,135,76,138,7,1,32
        db 144,62,142,122,145,91,205,107,68,166,175,7,15,31,240,224,192,192,128,138,36,3,3,15,224,134
        db 240,8,224,15,7,31,7,3,1,1,138,31,7,113,51,103,0,128,15,15,132,39,195,20,68,164
        db 1,170,218,2,128,8,128,110,204,83,67,3,2,7,2,161,79,222,56,68,130,1,3,7,25,128
        db 137,19,4,3,3,3,128,147,45,11,6,0,1,6,27,78,48,192,0,206,56,194,180,68,1,18
        db 181,120,1,4,199,8,68,244,4,67,1,16,150,117,156,56,18,56,16,1,7,15,0,3,14,57
        db 31,204,152,28,31,177,193,1,1,133,64,128,1,1,3,130,1,2,115,135,128,15,9,6,55,56
        db 128,0,1,9,78,112,129,28,128,243,194,177,70,1,0,138,184,200,231,69,129,31,215,143,69,211
        db 73,67,128,24,128,230,135,16,144,56,3,1,3,1,132,157,138,24,131,254,151,112,128,87,129,3
        db 131,151,137,24,4,224,224,224,3,129,107,2,224,128,132,24,132,254,9,7,15,192,224,15,7,15
        db 1,129,130,15,132,115,128,19,133,12,7,3,7,7,15,224,192,128,211,74,71,2,1,15,149,136
        db 129,2,196,18,71,128,8,128,148,128,6,132,16,218,99,70,129,56,133,68,131,6,201,59,71,3
        db 8,60,129,132,217,1,2,204,36,72,143,56,128,76,200,130,72,128,50,150,170,131,122,128,243,1
        db 64,129,240,133,220,2,15,192,218,67,71,3,79,1,15,132,94,1,240,132,72,169,1,2,176,3
        db 167,44,9,1,7,7,201,199,135,136,60,129,128,209,131,170,4,224,135,31,31,146,43,191,1,191
        db 1,5,8,30,224,200,225,193,229,69,6,128,128,224,131,131,30,200,172,70,9,14,60,60,240,192
        db 3,79,3,3,131,253,6,64,192,224,160,199,30,201,14,71,4,12,212,132,140,133,228,129,248,5
        db 15,14,31,15,200,204,205,72,3,7,7,7,197,66,72,5,128,192,96,224,48,132,23,131,83,3
        db 32,96,7,130,8,3,6,23,192,197,182,72,156,174,210,17,73,205,134,73,12,1,15,192,129,0
        db 8,24,28,138,24,28,130,132,87,131,104,3,0,44,60,200,152,70,5,6,6,6,15,8,128,175
        db 131,145,196,65,72,4,44,8,9,36,128,7,1,28,133,24,198,192,69,129,199,12,1,3,3,4
        db 240,240,228,240,15,224,192,208,196,174,69,4,7,131,31,7,129,60,2,15,224,128,13,2,192,192
        db 214,240,73,4,24,28,15,5,129,8,3,15,128,131,194,195,71,4,34,96,7,2,128,80,17,7
        db 6,23,224,31,150,224,224,128,192,64,135,199,224,224,199,31,196,128,75,211,184,70,19,5,15,224
        db 224,224,228,128,26,30,128,154,0,192,240,195,130,128,15,139,129,24,2,67,16,128,136,3,208,210
        db 168,129,12,1,112,192,173,69,129,207,129,4,10,7,224,3,7,120,226,64,0,29,64,128,60,2
        db 44,60,198,164,71,7,224,7,135,225,24,48,176,203,44,72,130,49,6,23,224,30,192,156,225,128
        db 47,128,204,4,23,1,193,22,131,24,2,2,40,128,184,4,15,195,15,15,216,135,75,4,199,195
        db 15,7,197,65,72,3,192,224,224,202,71,76,145,104,5,7,47,199,7,208,128,80,133,233,1,225
        db 196,89,75,8,224,15,3,193,192,232,7,7,132,170,3,224,0,1,192,66,75,128,41,9,161,1
        db 3,7,15,212,192,192,30,196,142,76,3,131,15,11,132,111,4,128,192,216,67,129,10,11,9,11
        db 47,2,0,0,75,160,3,75,160,129,72,148,124,128,103,131,54,10,128,194,140,140,49,4,14,2
        db 67,132,128,3,129,16,205,99,68,3,10,15,224,128,21,132,208,228,31,74,2,160,176,195,27,75
        db 132,153,3,15,15,5,137,123,3,15,15,64,128,104,152,63,3,1,3,23,129,63,1,92,128,36
        db 6,20,4,64,192,192,7,192,94,74,193,152,77,192,226,69,128,56,233,32,74,1,224,196,172,73
        db 1,1,147,103,4,15,224,14,15,131,81,3,128,176,13,131,21,130,105,128,233,1,15,203,16,76
        db 200,163,71,4,224,7,3,2,134,220,133,74,128,157,130,50,2,15,7,131,42,131,120,136,14,3
        db 3,52,32,157,174,5,3,7,224,192,23,204,16,76,199,90,75,3,128,192,23,128,119,219,128,75
        db 1,2,128,112,192,202,72,199,139,76,201,74,78,1,3,132,103,3,9,224,32,151,139,128,60,162
        db 1,2,192,15,195,90,70,4,7,7,192,192,219,135,75,193,170,72,135,135,141,242,2,2,3,192
        db 168,72,226,105,71,198,250,75,134,76,2,160,7,129,211,128,242,2,192,64,192,68,76,128,66,175
        db 1,191,1,230,1,80,199,66,77,4,7,7,32,0,192,125,79,176,70,191,1,191,1,191,1,191
        db 1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191
        db 1,5,17,17,17,241,17,148,1,2,81,17,170,1,191,66,3,225,241,225,170,48,191,160,142,10
        db 197,0,86,146,137,1,113,128,3,2,113,113,183,250,201,0,86,130,75,148,60,138,49,136,16,3
        db 241,241,241,129,5,8,251,251,187,187,17,241,255,187,129,1,129,16,1,27,128,8,131,43,2,177
        db 177,138,175,167,167,142,55,1,225,128,157,137,30,1,177,132,130,138,55,138,110,157,122,130,86,141
        db 117,165,175,128,218,1,27,128,1,2,249,249,130,245,3,187,153,153,129,6,4,75,75,148,148,128
        db 7,1,68,129,1,128,31,10,228,84,20,20,20,17,17,238,17,85,129,49,14,238,238,225,21,81
        db 81,225,17,225,30,30,30,225,225,135,199,164,1,170,218,2,177,81,128,219,201,150,87,195,120,87
        db 246,53,87,137,75,131,1,4,225,249,153,136,130,1,9,153,153,136,72,72,72,88,88,148,130,246
        db 3,85,85,68,137,8,5,84,229,229,17,81,128,245,1,225,128,247,128,1,132,240,146,178,158,153
        db 157,154,128,242,220,18,89,170,237,202,113,87,132,193,7,30,225,81,81,30,81,81,193,174,87,2
        db 17,221,128,1,5,253,253,253,21,77,129,1,3,93,93,94,129,238,8,228,229,229,68,84,84,228
        db 228,129,255,128,6,5,68,68,21,21,20,128,218,145,84,156,128,1,20,212,226,89,1,65,138,199
        db 1,241,143,56,129,174,143,239,128,56,130,135,151,112,128,140,129,3,131,151,137,56,193,226,88,129
        db 123,4,21,225,238,30,129,18,2,85,225,130,7,12,17,229,94,21,21,81,81,20,81,229,69,85
        db 130,1,192,196,89,128,252,2,84,69,129,8,129,1,7,20,20,21,20,65,65,65,206,92,90,131
        db 185,137,224,139,168,1,20,128,2,129,64,3,17,81,65,129,8,1,180,128,6,130,16,2,68,241
        db 131,8,128,37,131,8,133,24,130,8,2,244,68,133,56,128,68,130,8,2,65,241,136,32,3,180
        db 180,75,129,56,4,180,68,68,228,133,56,1,84,131,8,143,56,5,17,244,17,68,228,129,17,132
        db 112,1,113,140,112,140,56,5,21,21,81,17,84,128,8,4,69,85,85,81,131,249,1,84,148,168
        db 1,228,131,56,3,113,20,113,130,15,128,64,130,112,140,88,193,183,91,129,1,147,8,2,181,91
        db 133,16,159,8,10,180,181,181,91,219,219,91,219,189,189,193,168,90,131,16,2,93,93,146,48,191
        db 8,191,8,14,180,180,91,91,93,189,189,85,85,189,189,189,219,155,128,8,129,182,5,153,189,181
        db 181,189,130,1,1,91,128,4,129,201,128,32,128,1,134,32,128,16,6,93,93,93,213,149,69,131
        db 16,2,89,93,131,32,2,217,219,129,46,137,1,130,63,134,64,1,185,133,64,131,8,3,189,185
        db 219,138,8,2,221,185,134,96,149,8,133,64,153,24,128,168,2,219,85,128,192,3,219,219,219,134
        db 104,133,168,133,48,128,224,129,176,134,175,133,9,128,52,129,9,1,93,128,15,138,1,128,217,128
        db 22,130,244,4,181,212,69,84,129,1,194,244,92,1,213,132,12,130,54,128,30,136,51,206,75,94
        db 130,8,128,96,130,80,128,81,129,80,4,91,91,181,93,129,67,4,189,189,157,157,128,63,1,212
        db 128,156,128,1,2,217,217,128,8,130,1,135,8,129,22,2,217,157,128,160,129,40,1,69,128,212
        db 1,189,128,8,1,213,130,24,1,157,128,88,192,5,94,132,104,130,138,131,142,7,69,69,189,213
        db 213,85,69,128,171,128,11,130,177,128,48,5,89,89,149,149,69,129,40,141,164,5,77,77,77,212
        db 93,129,209,129,40,128,92,129,50,130,24,3,212,68,68,128,77,129,66,150,1,129,55,129,57,133
        db 72,137,88,146,104,2,93,69,130,105,133,83,128,13,130,11,1,217,193,130,95,4,93,212,212,153
        db 193,182,88,128,237,128,245,194,112,95,129,22,3,77,212,212,193,44,95,131,112,129,111,130,208,130
        db 47,131,8,128,17,133,167,149,171,131,54,128,40,129,209,192,204,88,130,216,129,136,139,49,1,20
        db 128,3,194,203,91,130,13,128,11,1,68,158,1,131,42,131,72,194,241,93,129,225,2,84,85,132
        db 1,129,16,128,17,128,104,153,63,128,64,129,7,5,65,17,17,181,181,129,47,2,81,65,128,55
        db 129,1,129,247,165,1,130,187,132,7,142,184,133,208,128,3,194,249,91,133,8,132,23,128,24,203
        db 205,91,133,14,130,30,128,13,133,67,134,74,130,24,129,40,131,42,133,120,198,72,97,156,186,133
        db 120,129,69,145,120,2,84,84,131,96,133,43,141,61,138,136,131,56,138,1,133,208,129,36,130,163
        db 214,231,91,163,1,133,69,153,78,131,112,131,122,133,161,139,175,132,176,168,120,133,110,196,73,98
        db 129,96,130,8,153,134,191,1,191,1,128,164,128,1,198,70,98,128,16,177,176,191,1,191,1,191
        db 1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191,1,191
        db 1,191,1,232,213,85,5,31,127,255,207,127,128,8,11,192,247,255,254,248,0,28,62,254,252,144
        db 193,176,68,7,63,15,3,2,3,3,255,128,1,4,187,170,187,255,133,8,3,128,224,248,192,20
        db 78,234,160,78,5,241,113,113,113,81,134,8,2,241,241,128,8,5,0,0,113,241,113,193,222,88
        db 1,81,130,8,1,225,143,8,155,83,2,8,56,143,192,9,1,199,255,252,252,248,124,124,248,192
        db 106,81,188,192,128,165,143,192,128,6,128,8,128,191,128,190,188,192,3,112,240,248,141,192,5,1
        db 3,7,222,252,128,192,1,240,192,204,77,161,192,155,191,143,192,128,4,130,192,129,190,175,192,198
        db 48,79,1,3,195,146,77,2,224,192,141,192,5,7,14,28,248,248,128,192,128,16,181,192,194,152
        db 105,130,7,151,192,128,152,173,192,200,192,72,3,7,15,12,128,9,194,201,76,141,192,5,28,24
        db 56,240,240,168,192,146,190,128,170,197,250,106,143,192,128,154,185,192,4,12,30,30,62,128,165,213
        db 24,105,4,48,112,112,224,169,192,145,191,129,161,212,120,105,191,192,7,120,120,120,112,96,96,96
        db 149,192,1,96,192,93,107,134,192,191,192,191,192,190,1,14,4,6,5,19,31,14,0,0,33,32
        db 25,255,255,238,128,17,2,140,204,130,8,6,64,96,80,248,240,232,191,96,10,129,225,97,225,97
        db 17,0,0,225,17,128,10,192,87,73,128,7,128,8,130,24,128,8,158,63,5,56,124,127,63,9
        db 130,10,4,3,239,255,127,193,135,76,5,248,254,255,243,254,198,76,107,192,202,69,193,162,70,193
        db 208,109,4,221,85,221,255,133,8,5,224,248,252,240,192,192,146,78,155,93,202,184,107,5,241,145
        db 145,145,97,133,8,133,31,8,145,241,145,97,17,17,17,97,129,8,192,60,110,141,8,132,40,2
        db 16,28,149,95,3,62,62,31,196,219,79,5,128,227,255,63,63,174,192,133,165,152,191,1,145,131
        db 10,128,182,181,192,2,14,15,214,95,74,2,15,5,198,182,72,2,123,63,176,192,131,165,153,192
        db 133,190,179,192,130,131,3,7,7,3,131,164,215,134,75,5,224,112,56,31,31,176,192,197,126,111
        db 197,60,112,143,90,190,192,192,205,69,196,24,78,3,224,240,48,149,96,5,56,24,28,15,15,179
        db 192,133,190,129,191,140,192,191,192,134,65,4,48,120,120,124,128,165,149,96,4,12,14,14,7,177
        db 192,130,37,134,191,153,192,128,146,185,192,4,30,30,30,14,192,243,75,149,96,1,6,192,69,113
        db 142,192,191,192,191,192,190,1,6,2,6,10,31,15,23,128,9,10,49,51,255,255,119,0,0,132
        db 4,152,130,8,6,32,96,160,200,248,112,191,96,2,129,97,197,236,110,195,228,110,3,97,17,129
        db 128,8,129,24,129,8,197,158,70,17,0,225,16,16,240,16,17,17,0,241,17,33,65,129,1,240
        db 0,196,53,90,2,0,225,128,5,5,65,33,17,0,240,193,254,79,128,6,160,1,130,80,26,63
        db 63,192,129,129,129,255,0,15,15,204,152,152,152,159,0,240,240,12,24,24,24,224,0,255,255,129
        db 8,15,24,0,204,204,12,24,6,6,1,0,12,12,12,25,97,128,160,2,192,192,129,48,4,153
        db 0,195,195,134,48,4,25,25,25,249,128,48,129,24,1,254,193,7,114,226,93,105,12,31,16,16
        db 30,16,16,31,0,17,27,21,21,193,253,104,192,162,91,129,3,133,24,130,16,2,20,18,128,248
        db 175,1,163,252,194,177,71,3,0,255,129,131,8,4,159,153,51,48,128,1,3,0,224,128,128,226
        db 128,8,3,24,24,48,129,1,134,40,1,129,132,40,5,153,153,51,207,207,129,48,1,152,131,32
        db 3,249,25,51,129,1,6,0,254,152,48,12,12,128,24,139,1,191,1,191,1,191,1,191,1,191
        db 1,1,113,172,1,1,241,152,1,191,1,191,1,1,145,172,1,130,213,192,209,89,131,8,191,8
        db 1,177,129,1,128,88,144,8,191,8,133,181,192,164,117,131,8,191,8,1,225,138,1,191,1,1
        db 177,154,1,191,1,139,110,191,1,198,237,73,3,128,128,255,196,173,117,1,255,195,250,119,128,16
        db 1,0,163,16,176,64,191,64,191,64,1,240,252,186,80,191,1,191,1,255,191,119,188,1,1,81
        db 186,1,191,1,1,145,188,1,245,200,122,193,204,120,191,1,191,1,253,112,122,0
Debris:
        db 241,255,11,242,2,9,243,254,8,241,1,14,237,253,11,239,3,9,239,252,8,235,2,14
        db 232,252,11,235,5,9,237,250,8,230,3,14,229,251,11,233,7,9,234,248,8,226,4,14
        db 226,250,11,231,8,9,233,247,8,223,5,14,224,248,11,230,10,9,232,245,8,220,5,14
        db 223,247,11,230,12,9,232,243,8,218,6,14,222,246,11,230,13,9,233,241,8,216,7,14
        db 222,245,11,231,15,9,234,239,8,216,8,14,223,243,11,233,16,9,237,237,8,216,9,14
        db 224,242,11,235,18,9,239,235,8,216,10,14,226,241,11,239,20,9,243,233,8,218,11,14
        db 229,239,11,242,21,9,247,231,0,220,12,14,232,238,11,247,23,0,252,230,0,223,13,14
        db 237,237,11,252,25,0,1,228,0,226,14,14,241,236,11,2,26,0,8,226,0,230,15,14
        db 247,234,0,9,28,0,15,224,0,235,15,14,253,233,0,16,30,0,22,222,0,241,16,14
        include "tms.asm"
        include "z180.asm"
ImageEnd:
        assert ImageEnd <= Heights
        end
