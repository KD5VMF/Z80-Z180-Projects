; FigTroniX EVOLIFE 1.0  |  SC720 + TMSEMU3  |  CP/M 2.2+
; A living reef for one Z80 or Z180. Self-play starts at the CP/M prompt.
; Assemble with TMS ASM Builder REV11 or sjasmplus --raw=EVOLIFE.COM EVOLIFE.ASM
; P/Space pause, S speed, D panel, F follow, N new reef, Q/Escape stop.
; Positions are in half-tiles. All time and memory limits are bounded.
        org 0100h
Xs:         equ 4000h
Ys:         equ 4100h
Pool:       equ 4200h
Field:      equ 4800h
Chart:      equ 4b00h
Cache:      equ 4d00h
StackTop:   equ 5400h
Atlas:      equ 5400h
RamTop:     equ 8800h
First:      equ 40
Pred:       equ 72
Limit:      equ 80
Record:     equ 16
; Record layout at IX. X=255 means free in any pool, including food.
Kind:       equ 0
Energy:     equ 1
Age:        equ 2
Pace:       equ 3
Sight:      equ 4
Brood:      equ 5
Swim:       equ 6
Facing:     equ 7
Rise:       equ 8
Nest:       equ 9
Gen:        equ 10
Rest:       equ 12
Drift:      equ 13
Glow:       equ 14
Slot:       equ 15

Start:
        ld (OldSP),sp : ld hl,(6) : ld de,RamTop
        or a : sbc hl,de : jp c,LowMem
        ld sp,StackTop : ld de,Intro : call Print
        call z180detect
        ld e,0 : jr nz,.Clock
        call z180getclk
.Clock:
        call TmsSetWait
        call TmsProbe
        jp z,NoTms
        ld a,r : xor 0b3h : ld (Seed+1),a
        call Video
NewWorld:
        ld sp,StackTop : ld hl,World+3 : ld b,4
        call IncDec
        ld hl,Xs : ld de,Xs+1 : ld bc,Cache+256-Xs-1
        ld (hl),0 : ldir
        ld hl,Xs : ld de,Xs+1 : ld bc,Limit-1
        ld (hl),255 : ldir
        ld hl,ZeroBegin : ld de,ZeroBegin+1 : ld bc,ZeroEnd-ZeroBegin-1
        ld (hl),0 : ldir
        ld hl,Digits : ld de,Digits+1 : ld bc,DigitEnd-Digits-1
        ld (hl),'0' : ldir
        ld a,'1' : ld (HighGen+4),a : ld a,1
        ld (High),a : call SeedReef
        call Census
        call ChartInit
        call Draw
BeginFrame:
        ld c,6 : ld e,255 : call 5
        cp 27 : jp z,Finish
        cp 3 : jp z,Finish
        cp ' ' : jr z,PauseKey
        and 0dfh : cp 'Q' : jp z,Finish
        cp 'N' : jp z,NewWorld
        cp 'P' : jr z,PauseKey
        cp 'S' : jr z,SpeedKey
        cp 'F' : jr z,TrackKey
        cp 'D' : jr z,ViewKey
        ld a,(Paused) : or a : jr z,Live
        ld d,2 : call WaitFields
        jr BeginFrame
Live:
        ld a,(Speed) : cp 1 : jr z,.Now
        ld d,4 : jr c,.Delay
        ld d,10
.Delay:
        call WaitFields
.Now:
        call Simulate
        call Draw
        jp BeginFrame
PauseKey:
        ld hl,Paused : ld a,(hl) : xor 1
        ld (hl),a : jr Repaint
SpeedKey:
        ld hl,Speed : jr Cycle
TrackKey:
        ld a,(Track) : inc a : and 3
        ld (Track),a : xor a : ld (Watch),a
        jr Repaint
ViewKey:
        ld a,(Track) : or a : jr z,.Select
        xor a : ld (Watch),a : ld (Track),a
        jr Repaint
.Select:
        ld hl,View
Cycle:
        inc (hl) : ld a,(hl) : cp 3
        jr c,Repaint
        ld (hl),0
Repaint:
        call Draw
        jp BeginFrame
WaitFields:
        ld bc,8192
.Wait:
        call TmsRegIn
        jp m,.Ready
        dec bc : ld a,b : or c
        jr nz,.Wait
.Ready:
        dec d : jr nz,WaitFields
        ret

Finish:
        ld a,Tms16k : ld e,TmsCtrl1Reg : call TmsSetReg
        ld de,Summary : call Print
        ld de,LifeMsg : call Print
        ld de,Born : call PrintNum
        ld de,HuntMsg : call Print
        ld de,Caught : call PrintNum
        ld de,MutMsg : call Print
        ld de,Changed : call PrintNum
        ld de,ArrMsg : call Print
        ld de,Wave : call PrintNum
        ld de,PeakMsg : call Print
        ld de,HighGen : call Print
        ld de,CRLF : jr Exit
PrintNum:
        ld hl,7 : add hl,de : ld b,(hl)
        ld (hl),'$'
        push hl : push bc : call Print
        pop bc : pop hl : ld (hl),b
        ret
NoTms:
        ld de,NoMsg : jr Exit
LowMem:
        ld de,MemMsg
Exit:
        call Print
        ld sp,(OldSP) : rst 0
Print:
        ld c,9 : jp 5
Inc7:
        ld b,7 : jr IncDec
Inc5:
        ld b,5
IncDec:
        inc (hl) : ld a,(hl) : cp '9'+1
        ret c
        ld (hl),'0' : dec hl : djnz IncDec
        ret
Random:
        ld hl,(Seed) : srl h : rr l
        jr nc,.Skip
        ld a,h : xor 0b4h : ld h,a
.Skip:
        ld (Seed),hl : ld a,h : xor l
        ret
Offset:
        add a,l : ld l,a : ret nc
        inc h : ret

Intro: db 13,10,'FigTroniX EVOLIFE 1.0    /    One CPU, one living reef',13,10
        db 'P/Space pause   F follow   D panel   S speed   N new reef   Q/Esc quit',13,10,'$'
NoMsg: db 'TMS video not detected.',13,10,'$'
MemMsg: db 'Free memory through 87FFh needed.',13,10,'$'
Summary: db 13,10,'EVOLIFE   Reef '
World: db '0000','$'
LifeMsg: db 13,10,'Births         $'
HuntMsg: db 13,10,'Hunts          $'
MutMsg: db 13,10,'Mutations      $'
ArrMsg: db 13,10,'Migrant waves  $'
PeakMsg: db 13,10,'Peak lineage   $'
CRLF: db 13,10,'$'
Digits:
Born:     db '0000000'
Caught:   db '0000000'
Changed:  db '0000000'
Wave:     db '0000000'
HighGen:  db '00000'
DigitEnd: db '$'
OldSP:    dw 0
Seed:     dw 0c795h
Speed:    db 0
View:     db 0
ZeroBegin:
Paused:   db 0
Track:    db 0
Watch:    db 0
Clock:    dw 0
High:     dw 0
Counts:   db 0,0,0
Food:     db 0
Tide:     db 0
Event:    db 0
EventTTL: db 0
EventKind: db 0
ZeroEnd:

; Food, fin/ray, and jaw slots occupy consecutive ranges. A single
; position index is sufficient for vision, rendering and collision.
SeedReef:
        ld b,28
.Food:
        push bc : call Grow
        pop bc : djnz .Food
        ld a,1 : ld b,9 : call Group
        ld a,2 : ld b,9 : call Group
        ld a,3 : ld b,4
Group:
        push af : push bc : call Founder
        pop bc : pop af : djnz Group
        ret

; Find a free population slot. On success IY points at its record.
Free:
        ld de,First*256+Pred : cp 3 : jr nz,.Try
        ld de,Pred*256+Limit
.Try:
        ld l,d : ld h,Xs/256
.Next:
        ld a,(hl) : cp 255 : jr z,.OK
        inc l : ld a,l : cp e
        jr c,.Next
        or a : ret
.OK:
        ld a,l : ld h,0 : add hl,hl
        add hl,hl : add hl,hl : add hl,hl
        ld de,Pool : add hl,de
        push hl
        pop iy : ld (iy+Slot),a : scf
        ret

Founder:
        ld (Species),a : call Free
        ret nc
        ld c,a : call Place
        ld a,(Species) : ld (iy+Kind),a : ld (iy+Energy),132
        ld (iy+Gen),1 : ld (iy+Gen+1),0 : call Random
        and 3 : ld (iy+Pace),a : call Random
        and 3 : ld (iy+Sight),a : call Random
        and 3 : ld (iy+Brood),a
Newborn:
        ld (iy+Age),0 : ld (iy+Swim),0 : ld (iy+Rise),0
        ld (iy+Rest),0 : ld (iy+Glow),0 : ld (iy+Drift),0
        ld (iy+Nest),26 : call Random
        and 1 : add a,a : dec a
        ld (iy+Facing),a : ret

Grow:
        ld a,(Patch) : ld l,a : ld h,Xs/256
        ld b,First
.Next:
        inc l : ld a,l : cp First
        jr c,.OK
        ld l,0
.OK:
        ld a,(hl) : cp 255 : jr z,.Free
        djnz .Next
        ret
.Free:
        ld c,l : ld a,c : ld (Patch),a
Place:
        call Random
        and 62 : cp 62 : jr z,Place
        ld h,Xs/256 : ld l,c : ld (hl),a
.Y:
        call Random
        and 30 : cp 25 : jr nc,.Y
        ld h,Ys/256 : ld l,c : ld (hl),a
        ret

Simulate:
        ld hl,(Clock) : inc hl : ld (Clock),hl
        ld a,h : and 3 : ld (Tide),a
        ld hl,EventTTL : ld a,(hl) : or a
        jr z,.Plant
        dec (hl)
.Plant:
        ld a,(Tide) : ld hl,Supply : call Offset
        ld b,(hl) : call Random
        cp b : call c,Grow
        ld ix,Pool+First*Record : ld c,First
.Loop:
        ld h,Xs/256 : ld l,c : ld a,(hl)
        cp 255 : jr z,.Next
        push bc : call Animal
        pop bc
.Next:
        ld de,Record : add ix,de : inc c
        ld a,c : cp Limit : jr nz,.Loop
        call Census
        ld a,(Clock) : and 127 : call z,Migrate
        ld a,(Clock) : and 7 : ret nz
        jp History

; Restore a missing family only at a migration interval. No living
; resident is ever replaced. An occupied pool defers immigration.
Migrate:
        ld hl,Counts : ld c,1
.Test:
        ld a,(hl) : or a : jr z,.Missing
        inc hl : inc c : ld a,c
        cp 4 : jr c,.Test
        ret
.Missing:
        ld a,c : ld (Species),a : call Free
        ret nc
        ld a,(Species) : ld b,3 : call Group
        ld hl,Wave+6 : call Inc7
        ld a,(Species) : ld (EventKind),a : ld a,(iy+Slot)
        call MarkPosition
        ld a,4 : call SetEvent
        jp Census

; A longer visual range and a faster stroke both increase food demand.
; Ages advance every other tick. Nesting and feeding have separate timers.
Animal:
        ld a,(Clock) : and 1 : jr nz,.Cost
        inc (ix+Age) : jp z,Expire
.Cost:
        ld a,(ix+Pace) : add a,(ix+Sight) : ld b,a
        ld a,(Clock) : and 7 : cp b
        ld a,(ix+Energy) : sbc a,1 : jp c,Expire
        jp z,Expire
        ld (ix+Energy),a : ld a,(ix+Glow) : or a
        jr z,.Rest
        dec (ix+Glow)
.Rest:
        ld a,(ix+Rest) : or a : jr z,.Nest
        dec (ix+Rest)
.Nest:
        ld a,(ix+Nest) : or a : jr z,.Stroke
        dec (ix+Nest)
.Stroke:
        ld a,(ix+Kind) : cp 3
        ld a,2 : jr nz,.Add
        add a,2
.Add:
        add a,(ix+Pace) : add a,(ix+Swim) : cp 7
        jr c,.Wait
        sub 7 : ld (ix+Swim),a : call Steer
        jp Breed
.Wait:
        ld (ix+Swim),a : ret
Expire:
        ld h,Xs/256 : ld l,(ix+Slot) : jp Vacate

; D,E are the swimmer coordinates. Search by Manhattan distance.
; The exclusive upper index is written into this loop for the scan.
Scan:
        ld (.End+1),a : ld h,Xs/256 : ld b,255
.Next:
        ld a,(hl) : cp 255 : jr z,.Skip
        sub d : jr nc,.Right
        neg
.Right:
        cp c : jr nc,.Skip
        push bc : ld b,a : inc h
        ld a,(hl) : dec h : sub e
        jr nc,.Below
        neg
.Below:
        add a,b
        pop bc : cp c : jr nc,.Skip
        ld c,a : ld b,l
.Skip:
        inc l : ld a,l
.End:
        cp 0 : jr c,.Next
        ld a,b : cp 255 : ret

Steer:
        ld h,Xs/256 : ld l,(ix+Slot) : ld d,(hl)
        inc h : ld e,(hl) : ld a,(ix+Kind)
        cp 3 : jr z,.Hunt
        ld a,(ix+Sight) : add a,5 : ld c,a
        ld l,Pred : ld a,Limit : call Scan
        ld a,1 : jr nz,.Aim
        ld l,0 : ld a,(ix+Sight) : add a,a
        add a,a : add a,7 : ld c,a
        ld a,(ix+Kind) : cp 2
        ld a,First-10 : jr nz,.Zone
        ld l,10 : ld a,First
.Zone:
        call Scan
        jr z,Wander
        jr .Close
.Hunt:
        ld a,(ix+Rest) : or a : jr nz,Wander
        ld l,First : ld a,(ix+Sight) : add a,a
        add a,a : add a,14 : ld c,a
        ld a,Pred : call Scan
        jr z,Wander
.Close:
        ld a,c : cp 3 : jp c,Feed
        xor a
.Aim:
        ld (Evade),a : ld h,Xs/256 : ld l,b
        ld a,(hl) : sub d
        call Direction
        ld b,a : or a : jr z,.Y
        ld (ix+Facing),a
.Y:
        inc h : ld a,(hl) : sub e
        call Direction
        ld c,a : jr SwimStep

Direction:
        ret z
        ld a,1 : jr nc,.OK
        ld a,255
.OK:
        ld c,a : ld a,(Evade) : or a
        ld a,c : ret z
        neg : ret

Wander:
        ld a,(ix+Drift) : or a : jr nz,.Known
        call Random
        and 7 : add a,3 : ld (ix+Drift),a
        call Random
        and 3 : ld hl,Drifts : call Offset
        ld a,(hl) : ld (ix+Rise),a : call Random
        and 7 : jr nz,.Known
        ld a,(ix+Facing) : neg
        ld (ix+Facing),a
.Known:
        dec (ix+Drift) : ld b,(ix+Facing) : ld c,(ix+Rise)
SwimStep:
        ld h,Xs/256 : ld l,(ix+Slot) : ld a,d
        add a,b : cp 61 : jr c,.X
        ld a,b : neg
        ld (ix+Facing),a : add a,d
.X:
        ld (hl),a : inc h : ld a,e
        add a,c : cp 25 : jr c,.Y
        ld a,c : neg
        ld (ix+Rise),a : add a,e
.Y:
        ld (hl),a : ret
Feed:
        ld l,b : ld h,Xs/256 : call Vacate
        ld a,(ix+Kind) : cp 3
        ld b,62 : jr nz,.Gain
        ld hl,Caught+6 : call Inc7
        ld a,2 : call Report
        ld (ix+Rest),52 : ld b,85
.Gain:
        ld a,(ix+Energy) : add a,b : jr nc,.Store
        ld a,255
.Store:
        ld (ix+Energy),a : ld (ix+Glow),4 : ret

; Between bloom and lean tides, incoming plankton becomes scarce.
Supply: db 217,250,178,126
Drifts: db 0,1,0,-1
Species: db 0
Evade: db 0
Patch: db 0

; A child inherits the three trait bytes. At birth one in four
; offspring gets a different value for one randomly selected trait.
Breed:
        ld a,(ix+Nest) : or a : ret nz
        ld a,(ix+Brood) : rlca : rlca
        rlca : rlca : add a,148
        ld b,a : ld a,(ix+Energy) : cp b
        ret c
        ld a,(ix+Kind) : call Free
        jr c,.Open
        ld (ix+Nest),8 : ret
.Open:
        ld a,(ix+Kind) : ld (iy+Kind),a : ld a,(ix+Pace)
        ld (iy+Pace),a : ld a,(ix+Sight) : ld (iy+Sight),a
        ld a,(ix+Brood) : ld (iy+Brood),a : ld a,(ix+Energy)
        srl a : ld (ix+Energy),a : ld (iy+Energy),a
        ld (ix+Nest),35 : ld h,Xs/256 : ld l,(ix+Slot)
        ld a,(hl) : ld b,3 : cp 58
        jr c,.East
        ld b,-3
.East:
        add a,b : ld l,(iy+Slot) : ld (hl),a
        inc h : ld l,(ix+Slot) : ld a,(hl)
        ld l,(iy+Slot) : ld (hl),a : call Newborn
        ld a,(Watch) : cp (ix+Slot) : jr nz,.Other
        ld a,(iy+Slot) : ld (Watch),a
.Other:
        ld l,(ix+Gen) : ld h,(ix+Gen+1) : inc hl
        ld a,h : or l : jr nz,.Level
        dec hl
.Level:
        ld (iy+Gen),l : ld (iy+Gen+1),h : ld de,(High)
        push hl : or a : sbc hl,de
        pop hl : jr c,.Existing
        jr z,.Existing
        ld (High),hl : ld hl,HighGen+4 : call Inc5
.Existing:
        ld hl,Born+6 : call Inc7
        call Random
        and 3 : jr z,.Mutate
        ld (iy+Glow),8 : ld a,1 : jp Report
.Mutate:
        call Random
        and 3 : cp 3 : jr z,.Mutate
        add a,Pace
        push iy
        pop hl
        call Offset
        push hl
.Choose:
        call Random
        and 3 : jr z,.Choose
        pop hl : add a,(hl) : and 3
        ld (hl),a : ld hl,Changed+6 : call Inc7
        ld (iy+Glow),14 : ld a,3
Report:
        ld b,a : ld a,(EventTTL) : or a
        jr z,.OK
        ld a,(Event) : cp b : ret nc
.OK:
        ld a,(ix+Slot) : call MarkPosition
        ld a,(ix+Kind) : ld (EventKind),a : ld a,b
SetEvent:
        ld (Event),a : ld a,16 : ld (EventTTL),a
        ret

; Aggregate current populations and trait sums from live records.
Census:
        xor a : ld hl,Counts : ld (hl),a
        inc hl : ld (hl),a : inc hl
        ld (hl),a : ld hl,Traits : ld de,Traits+1
        ld bc,8 : ld (hl),a : ldir
        ld hl,Xs : ld b,First : ld c,0
.Food:
        ld a,(hl) : cp 255 : jr z,.Empty
        inc c
.Empty:
        inc l : djnz .Food
        ld a,c : ld (Food),a : ld ix,Pool+First*Record
        ld b,Limit-First : ld c,First
.Body:
        ld l,c : ld h,Xs/256 : ld a,(hl)
        cp 255 : jr z,.Next
        ld a,(ix+Kind) : dec a : ld e,a
        ld hl,Counts : call Offset
        inc (hl) : ld a,e : add a,a
        add a,e : ld hl,Traits : call Offset
        ld a,(ix+Pace) : add a,(hl) : inc a
        ld (hl),a : inc hl : ld a,(ix+Sight)
        add a,(hl) : inc a : ld (hl),a
        inc hl : ld a,(ix+Brood) : add a,(hl)
        inc a : ld (hl),a
.Next:
        ld de,Record : add ix,de : inc c
        djnz .Body
        ret
Traits: ds 9,0

; Pattern and colour data stay in VRAM. Moving fish select pre-shifted
; 12 x 8 drawings by rewriting the name table. Only bubbles and transient
; markers use hardware sprites, leaving the fish free of scanline limits.
Video:
        call TmsBitmap
        ld a,TmsBlack : call TmsBackground
        ld de,(TmsSpriteAttrAddr) : call TmsWriteAddr
        ld a,208 : call TmsRamOut
        ld hl,BankData : ld de,Atlas : call Expand
AtlasReady:
        ld hl,Atlas : ld de,0 : ld bc,1800h
        call TmsWrite
        ld de,2000h : ld bc,1800h : call TmsWrite
        ld hl,Icons : ld de,(TmsSpritePatternAddr) : ld bc,IconsEnd-Icons
        jp TmsWrite

Draw:
        xor a : ld (TagY),a : call FindTrack
        ld hl,Atlas+3000h : ld de,Field : ld bc,768
        ldir
        ld c,0
.Algae:
        call Coords
        jr c,.Next
        ld a,(Clock) : rrca : rrca
        xor c : and 1 : add a,145
        ld (hl),a
.Next:
        inc c : ld a,c : cp First
        jr nz,.Algae
        ld a,(Watch) : or a : jr z,.All
        ld c,a : ld l,a : ld h,0
        add hl,hl : add hl,hl : add hl,hl
        add hl,hl : ld de,Pool : add hl,de
        push hl
        pop ix
        call Coords
        call nc,Stamp
.All:
        ld c,First : ld ix,Pool+First*Record
.School:
        ld a,(Watch) : cp c : jr z,.Skip
        call Coords
        call nc,Stamp
.Skip:
        ld de,Record : add ix,de : inc c
        ld a,c : cp Limit : jr c,.School
        call Dashboard
        call Bubbles
        ld hl,Field : ld de,(TmsNameAddr) : ld bc,768
        jp TmsWrite
Coords:
        ld h,Xs/256 : ld l,c : ld a,(hl)
        cp 255 : scf : ret z
        ld d,a : inc h : ld a,(hl)
        ld e,a
MapCell:
        and 0feh : ld h,0 : ld l,a
        add hl,hl : add hl,hl : add hl,hl
        add hl,hl : ld a,d : srl a
        add a,96 : add a,l : ld l,a
        ld a,h : adc a,Field/256
        ld h,a : or a : ret

; Keep schooling fish intact. At an overlap, render in the nearest
; free lane. Only drawing is adjusted, never distance or feeding.
FreePair:
        ld a,(hl) : dec a : cp 144
        ret c
        inc hl : ld a,(hl) : dec hl
        dec a : cp 144 : ret
Stamp:
        call FreePair
        jr c,.Crowd
        bit 0,e : jr z,Paint
        push hl : push de : ld de,32
        add hl,de
        call FreePair
        pop de : pop hl : jr nc,Paint
        res 0,e : jr Paint
.Crowd:
        res 0,e
        push bc : ld iy,Lanes
.Try:
        ld a,(iy+0) : cp 127 : jr z,.Full
        add a,e : cp 25 : jr nc,.Next
        ld b,a : ld a,(iy+1) : add a,d
        cp 61 : jr nc,.Next
        push de : ld d,a : ld e,b
        ld a,e : call MapCell
        call FreePair
        jr nc,.Found
        pop de
.Next:
        inc iy : inc iy : jr .Try
.Full:
        pop bc : ret
.Found:
        pop bc : pop bc
Paint:
        ld a,(Watch) : cp c : call z,Tag
        ld a,(ix+Kind) : ld b,1 : dec a
        jr z,.Side
        ld b,49 : dec a : jr z,.Side
        ld b,97
.Side:
        bit 7,(ix+Facing) : jr z,.Tail
        ld a,b : add a,24 : ld b,a
.Tail:
        ld a,(Clock) : bit 1,(ix+Pace) : jr nz,.Beat
        rrca
.Beat:
        xor c : and 1 : jr z,.Phase
        ld a,b : add a,12 : ld b,a
.Phase:
        ld a,b : bit 0,d : jr z,.High
        add a,6
.High:
        bit 0,e : jr z,.Pair
        add a,2 : ld (hl),a : inc hl
        inc a : ld (hl),a : inc a
        ld de,31 : add hl,de
.Pair:
        ld (hl),a : inc a : inc hl
        ld (hl),a : ret

; Eight rising bubbles are sixteen lines apart. The event sprite
; floats above a recent birth, catch, mutation or migration.
Bubbles:
        ld de,(TmsSpriteAttrAddr) : call TmsWriteAddr
        call Arrows
        ld a,(EventTTL) : or a : jr z,.Air
        ld b,a : ld a,(MarkY) : add a,b
        sub 19 : cp 22 : jr nc,.Place
        ld a,22
.Place:
        call TmsRamOut
        ld a,(MarkX) : call TmsRamOut
        ld a,(Event) : inc a
        call TmsRamOut
        ld a,(Event) : ld hl,Blinks-1 : call Offset
        ld a,(hl) : call TmsRamOut
.Air:
        ld a,(Clock) : rrca : neg
        ld c,a : ld hl,Spouts : ld b,8
.Loop:
        ld a,c : and 127 : add a,20
        call TmsRamOut
        ld a,c : rrca : rrca
        and 7
        push hl : ld hl,Wiggle : call Offset
        ld a,(hl)
        pop hl : add a,(hl) : inc hl
        call TmsRamOut
        ld a,b : and 1 : call TmsRamOut
        ld a,b : and 3 : ld a,5
        jr nz,.Blue
        ld a,7
.Blue:
        call TmsRamOut
        ld a,c : add a,16 : ld c,a
        djnz .Loop
        ld a,208 : jp TmsRamOut
MarkPosition:
        ld l,a : ld h,Xs/256 : ld a,(hl)
        add a,a : add a,a : add a,2
        ld (MarkX),a : inc h : ld a,(hl)
        add a,a : add a,a : add a,24
        ld (MarkY),a : ret
MarkX: db 0
MarkY: db 0
Blinks: db 13,11,15,7
Spouts: db 15,117,51,189,123,214,14,78
Wiggle: db 0,1,2,2,1,0,-1,-1
Icons:
        db 0,0,0,24,24,0,0,0
        db 0,0,24,36,36,24,0,0
        db 0,102,255,255,126,60,24,0
        db 129,36,24,102,102,24,36,129
        db 24,90,60,255,255,60,90,24
        db 0,72,36,18,36,72,0,0
        db 0,0,0,126,60,24,0,0
        db 0,0,24,60,126,0,0,0
IconsEnd:

; dy,dx in 4-pixel units. Search up to two cells before skipping a body.
Lanes:
        db 2,0,-2,0,0,2,0,-2,2,2,2,-2,-2,2,-2,-2,4,0,-4,0,0,4,0,-4
        db 4,2,4,-2,-4,2,-4,-2,2,4,2,-4,-2,4,-2,-4,4,4,-4,4,4,-4,-4,-4,127

; Population histories. One pixel per eight ticks, newest on the right.
; Each row is independent so the three graph colours never collide.
ChartInit:
        ld hl,Chart : ld de,Chart+1 : ld (hl),0
        ld bc,311 : ldir
History:
        ld hl,Chart+96 : ld a,(Counts) : call Scale
        call PlotBar
        ld hl,Chart+200 : ld a,(Counts+1) : call Scale
        call PlotBar
        ld hl,Chart+304 : ld a,(Counts+2) : call PlotBar
        ld hl,Chart : ld de,1680h : ld bc,312
        jp TmsWrite
Scale:
        add a,3 : srl a : srl a
        ret
PlotBar:
        ld c,a : ld b,8
.Line:
        push bc : push hl : ld a,c
        cp b : ccf
        ld b,13 : ld de,-8
.Move:
        rl (hl)
        push af : add hl,de
        pop af : djnz .Move
        pop hl : pop bc : inc hl
        djnz .Line
        ret

; The right column can alternate, stay on totals, or show live
; population means for speed, vision and reproduction threshold.
Dash: equ Field+640
SideBar: equ Dash+15
Dashboard:
        ld a,(Counts) : ld de,Field+47 : call Number
        ld a,(Counts+1) : ld de,Field+54 : call Number
        ld a,(Counts+2) : ld de,Field+61 : call Number
        ld de,Dash+1 : ld a,'G'-32+112 : ld (de),a
        inc de : ld hl,HighGen : ld bc,7b05h
        call WriteChars
        ld de,Dash+9 : ld a,(Speed) : add a,a
        add a,a : ld hl,SpeedNames : call Offset
        ld a,(Paused) : or a : jr z,.Active
        ld hl,Frozen
.Active:
        ld c,4 : call WriteWhite
        ld a,(Track) : or a : jp nz,TrackPanel
        ld a,(View) : dec a : jr z,Totals
        jp p,GenePanel
        ld a,(Clock) : bit 7,a : jp nz,GenePanel
Totals:
        ld hl,FoodLabel : ld de,SideBar : ld c,5
        call WriteWhite
        ld a,(Food) : ld b,112-32 : call NumOffset
        ld a,(Tide) : add a,a : add a,a
        add a,a : ld hl,TideNames : call Offset
        ld de,SideBar+8 : ld c,8 : call WriteWhite
        ld hl,BirthLabel : ld de,SideBar+32 : ld c,8
        call WriteWhite
        ld hl,Born : ld de,SideBar+40 : ld b,171-48
        ld c,7 : call WriteChars
        ld hl,HuntLabel : ld de,SideBar+64 : ld c,8
        call WriteWhite
        ld hl,Caught : ld de,SideBar+72 : ld b,183-48
        ld c,7 : call WriteChars
        ld hl,MutLabel : ld de,SideBar+96 : ld c,8
        call WriteWhite
        ld hl,Changed : ld de,SideBar+104 : ld b,195-48
        ld c,7 : jp WriteChars

GenePanel:
        ld hl,Legend : ld de,SideBar : ld c,16
        call WriteWhite
        ld ix,Traits : ld a,(Counts) : ld de,SideBar+33
        ld b,171 : call Family
        ld a,(Counts+1) : ld de,SideBar+65 : ld b,183
        call Family
        ld a,(Counts+2) : ld de,SideBar+97 : ld b,195
Family:
        ld (GroupSize),a : ld a,b : ld (Tint),a
        ld b,3
.Next:
        push bc : push de : ld a,(GroupSize)
        or a : jr z,.Absent
        call Average
        pop de : ld b,0
.Tenths:
        cp 10 : jr c,.Show
        sub 10 : inc b : jr .Tenths
.Show:
        ld c,a : ld a,(Tint) : add a,b
        ld (de),a : inc de : ld a,(Tint)
        add a,10 : ld (de),a : inc de
        ld a,(Tint) : add a,c : ld (de),a
        inc de : jr .Step
.Absent:
        pop de : ld a,'-'+80 : ld (de),a
        inc de : ld (de),a : inc de
        ld (de),a : inc de
.Step:
        inc de : inc de : inc ix
        pop bc : djnz .Next
        ret
Average:
        ld c,a : srl a : ld l,(ix+0)
        ld h,0 : add hl,hl : ld d,h
        ld e,l : add hl,hl : add hl,hl
        add hl,de : ld e,a : ld d,0
        add hl,de : ld e,c : xor a
.More:
        sbc hl,de : ret c
        inc a : jr .More
Number:
        ld b,196-48
NumOffset:
        ld c,'0'
.Loop:
        cp 10 : jr c,.Show
        sub 10 : inc c : jr .Loop
.Show:
        push af : ld a,c : add a,b
        ld (de),a : inc de
        pop af : add a,'0' : add a,b
        ld (de),a : inc de : ret
WriteWhite:
        ld b,112-32
WriteChars:
        ld a,(hl) : add a,b : ld (de),a
        inc de : inc hl : dec c
        jr nz,WriteChars
        ret
GroupSize: db 0
Tint: db 0
SpeedNames: db ' 1X ','FAST','SLOW'
Frozen: db 'HOLD'
FoodLabel: db 'FOOD '
BirthLabel: db 'BIRTHS  '
HuntLabel: db 'HUNTS   '
MutLabel: db 'MUTANTS '
TideNames: db '  NORMAL','   BLOOM','   EBB  ','   LEAN '
Legend: db ' SPD  EYE  NEST '

; F selects a family. Keep watching that individual's line through the
; next birth. If the watched animal dies, find another living member.
FindTrack:
        ld a,(Track) : or a : ret z
        ld b,a : ld a,(Watch) : or a
        ret nz
        ld ix,Pool+First*Record : ld hl,Xs+First : ld de,Record
.Scan:
        ld a,(hl) : cp 255 : jr z,.Next
        ld a,(ix+Kind) : cp b : jr z,.Lock
.Next:
        add ix,de : inc l : ld a,l
        cp Limit : jr c,.Scan
        ret
.Lock:
        ld a,l : ld (Watch),a : ret

; The same slot can be occupied by a new baby later in this tick.
Vacate:
        ld (hl),255 : ld a,(Watch) : cp l
        ret nz
        xor a : ld (Watch),a : ret

; Record the adjusted screen position for both indicator sprites.
Tag:
        ld (TargetPtr),ix : ld a,d : add a,a
        add a,a : add a,2 : ld (TagX),a
        ld a,e : add a,a : add a,a
        add a,15 : ld (TagY),a : ret
Arrows:
        ld a,(TagY) : or a : ret z
        ld b,6 : call .Write
        ld a,(TagY) : add a,16 : ld b,7
.Write:
        call TmsRamOut
        ld a,(TagX) : call TmsRamOut
        ld a,b : call TmsRamOut
        ld a,15 : jp TmsRamOut

; Species, generation, age, energy, and three four-segment trait bars.
TrackPanel:
        ld a,(Track) : dec a : ld c,a
        add a,a : add a,a : ld hl,FamilyNames
        call Offset
        ld a,c : ld b,a : add a,a
        add a,b : add a,a : add a,a
        add a,171 : ld (Tint),a : ld de,SideBar
        ld c,4 : call WriteWhite
        ld a,(TagY) : or a : jr nz,.Live
        ld de,SideBar+9 : ld hl,AwayText : ld c,6
        call WriteWhite
        ld hl,Waiting : ld de,SideBar+64 : ld c,16
        jp WriteWhite
.Live:
        ld ix,(TargetPtr) : ld de,SideBar+7 : ld hl,GenText
        ld c,4 : call WriteWhite
        ld l,(ix+Gen) : ld h,(ix+Gen+1) : ld bc,10000
        call Digit
        ld bc,1000 : call Digit
        call Triple
        ld de,SideBar+32 : ld hl,AgeText : ld c,4
        call WriteWhite
        ld l,(ix+Age) : ld h,0 : call Triple
        ld de,SideBar+41 : ld hl,FuelText : ld c,4
        call WriteWhite
        ld l,(ix+Energy) : ld h,0 : call Triple
        ld de,SideBar+64 : ld hl,Legend : ld c,16
        call WriteWhite
        ld de,SideBar+97 : ld a,(ix+Pace) : call TraitBar
        ld a,(ix+Sight) : call TraitBar
        ld a,(ix+Brood)
TraitBar:
        inc a : ld c,a : ld b,4
.Segment:
        ld a,c : or a : ld a,247
        jr z,.Store
        dec c : ld a,(Track) : add a,247
.Store:
        ld (de),a : inc de : djnz .Segment
        inc de : ret
Triple:
        ld bc,100 : call Digit
        ld bc,10 : call Digit
        ld bc,1
Digit:
        ld a,(Tint) : or a
.Sub:
        sbc hl,bc : jr c,.Ready
        inc a : jr .Sub
.Ready:
        add hl,bc : ld (de),a : inc de
        ret
FamilyNames: db 'FINSRAYSJAWS'
AwayText: db 'ABSENT'
Waiting: db ' AWAITING RETURN'
AgeText: db 'AGE '
FuelText: db 'ENG '
GenText: db 'GEN '
TagX: db 0
TagY: db 0
TargetPtr: dw 0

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

BankData:
        db 1,0,133,1,6,14,159,255,223,143,3,128,9,4,192,176,240,224,135,20,128,6,130,20,128,28
        db 130,10,134,28,5,0,9,15,13,8,128,7,6,224,252,251,255,254,48,134,20,128,5,130,20,128
        db 28,130,1,134,28,5,14,31,255,255,79,134,96,133,20,134,96,128,28,140,96,4,1,15,15,4
        db 134,96,133,20,134,96,128,28,139,96,6,7,63,223,255,127,12,128,9,5,144,240,176,16,0,134
        db 20,128,6,130,20,128,28,130,10,134,28,5,0,3,13,15,7,128,7,6,112,249,255,251,241,192
        db 134,20,128,5,130,20,128,28,130,1,128,28,140,96,4,128,240,240,32,138,96,129,20,134,96,128
        db 28,140,96,4,248,255,255,242,137,96,130,20,134,96,133,28,15,3,7,141,221,253,141,7,3,0
        db 128,192,160,240,192,128,134,20,129,8,129,20,129,28,129,11,128,28,132,76,14,8,13,15,8,0
        db 0,48,120,220,218,223,220,120,48,132,20,128,96,131,20,128,28,130,1,129,28,131,76,4,13,253
        db 253,77,135,96,133,20,133,96,128,28,133,96,133,193,192,155,84,135,96,133,20,133,96,128,28,138
        db 96,13,12,30,59,91,251,59,30,12,0,0,16,176,240,192,241,84,133,20,129,8,129,20,129,28
        db 129,10,133,28,16,0,1,3,5,15,3,1,0,192,224,177,187,191,177,224,192,133,20,128,6,130
        db 20,128,28,130,19,129,28,133,76,132,68,192,51,85,138,96,130,87,133,96,128,28,140,96,4,176
        db 191,191,178,138,96,130,20,133,96,133,28,8,12,142,223,127,254,223,140,8,193,132,84,193,143,84
        db 133,20,197,128,84,129,28,202,139,84,3,8,13,7,192,59,84,128,76,6,252,251,224,255,206,128
        db 133,20,128,6,130,20,128,28,130,19,133,28,7,12,14,31,255,254,95,12,139,96,200,125,84,128
        db 28,133,96,199,147,84,128,174,133,96,133,20,133,96,128,28,138,96,12,3,7,63,223,7,255,115
        db 1,0,16,176,224,193,211,84,133,20,129,8,129,20,128,28,130,241,128,28,199,103,85,11,15,7
        db 0,48,113,251,254,127,251,49,16,200,104,85,130,20,128,28,130,18,129,28,137,96,194,48,85,1
        db 160,132,46,200,61,85,133,96,128,28,139,96,6,112,248,255,127,250,48,137,96,130,20,133,96,135
        db 28,4,8,28,54,8,130,173,3,56,108,16,158,16,135,1,1,32,136,12,2,0,4,130,141,130
        db 38,137,23,1,2,129,5,1,64,137,18,130,74,1,1,130,147,131,1,133,181,2,0,48,131,1
        db 128,8,1,51,129,1,132,32,134,24,130,38,131,56,131,16,2,192,192,129,7,4,192,0,12,12
        db 129,39,1,60,132,30,130,80,136,95,133,17,129,71,129,42,1,0,128,91,1,60,128,45,139,95
        db 2,192,192,197,21,86,131,16,128,24,1,192,132,119,1,60,134,72,139,1,10,124,64,64,120,64
        db 64,64,0,56,16,129,1,37,56,0,68,100,100,84,76,76,68,0,60,64,64,56,4,4,120,0
        db 120,68,68,120,80,72,68,0,56,68,68,124,68,68,68,0,68,68,40,129,41,134,32,2,28,8
        db 128,1,2,72,48,136,32,4,68,84,84,108,134,64,128,24,8,76,84,100,68,56,0,16,48,131
        db 96,7,120,4,4,56,64,64,124,129,8,130,32,7,8,24,40,72,124,8,8,130,136,129,16,128
        db 29,128,115,9,56,0,124,4,8,16,32,32,32,129,88,129,3,129,8,1,60,128,51,135,185,1
        db 120,129,236,192,146,87,196,249,86,6,0,192,0,128,0,7,128,16,1,30,192,211,88,194,122,88
        db 2,3,128,196,42,86,129,41,128,20,132,56,5,128,7,192,0,192,128,13,3,60,1,224,130,26
        db 1,1,132,29,3,224,15,224,131,48,4,3,15,0,1,129,25,132,28,3,120,224,15,128,93,128
        db 79,2,7,7,128,17,135,73,128,70,129,23,197,146,87,135,10,133,60,128,2,129,19,133,95,2
        db 128,1,131,144,199,80,89,133,29,131,13,2,3,15,134,19,138,40,130,80,197,207,88,133,11,129
        db 199,2,1,7,130,96,3,1,3,1,142,53,131,201,128,3,128,40,194,125,90,129,15,128,2,130
        db 223,128,14,135,80,132,172,138,114,130,27,4,15,224,7,224,131,159,128,2,130,35,147,1,214,0
        db 84,255,25,84,255,91,84,255,157,84,255,223,84,255,33,85,255,99,85,255,165,85,255,231,85,255
        db 41,86,255,107,86,255,173,86,255,239,86,255,49,87,255,115,87,255,181,87,255,247,87,255,57,88
        db 255,123,88,255,189,88,130,7,132,8,3,128,152,240,192,2,95,158,1,191,1,191,1,191,1,8
        db 24,12,6,12,27,30,28,24,194,128,90,9,192,216,240,96,96,224,224,96,96,196,145,95,3,4
        db 14,14,130,8,3,16,27,30,138,53,3,96,102,108,164,94,1,48,186,157,3,48,51,54,131,9
        db 2,12,120,173,59,139,192,2,24,24,131,17,2,3,6,135,92,128,250,42,3,3,1,48,240,120
        db 56,24,12,28,74,225,193,195,93,77,124,60,28,192,128,0,2,3,3,27,27,14,14,14,241,240
        db 14,14,15,28,24,56,240,176,224,96,193,15,97,1,6,193,1,98,8,56,48,48,216,151,151,39
        db 216,152,118,13,27,13,6,3,195,224,192,192,96,225,225,97,97,128,78,5,131,60,60,60,220,136
        db 32,3,193,96,48,193,86,98,6,12,152,216,112,48,96,144,64,20,13,7,3,1,1,28,24,24
        db 188,55,23,79,111,112,96,96,192,192,128,160,128,48,5,1,1,65,30,30,193,31,98,6,152,140
        db 134,131,131,0,206,187,91,128,152,2,120,56,193,110,90,7,54,31,15,228,228,14,14,128,189,128
        db 4,4,24,24,56,225,193,211,96,6,28,24,48,176,240,112,200,46,89,196,127,90,8,156,57,102
        db 102,77,69,108,108,199,19,94,24,15,13,15,159,203,31,228,31,216,156,199,193,192,192,113,49,129
        db 15,15,241,143,31,176,224,130,1,1,192,128,135,10,1,3,31,15,7,181,19,216,176,176,128,16
        db 134,133,6,3,6,12,12,152,131,128,108,129,90,26,3,19,187,199,115,99,95,47,115,178,121,241
        db 227,229,194,151,31,121,15,192,224,232,236,204,220,236,129,43,20,1,51,15,17,124,120,240,224,224
        db 63,248,227,216,240,224,192,192,198,195,193,194,176,95,128,1,134,80,129,1,24,25,13,7,79,95
        db 207,143,159,165,133,213,240,176,176,176,225,195,113,28,31,7,224,228,31,128,1,17,3,3,7,13
        db 12,30,15,7,176,224,192,128,192,193,184,92,3,128,206,20,29,71,15,15,62,60,23,15,240,240
        db 241,213,228,63,157,227,79,149,22,10,128,192,21,14,142,241,143,227,0,71,103,102,102,118,159,229
        db 234,209,124,120,204,236,139,171,129,100,134,108,7,15,7,3,211,151,248,240,128,146,6,224,15,192
        db 192,208,66,130,140,5,240,43,60,168,15,129,1,29,206,79,15,15,31,128,129,81,7,117,31,224
        db 192,3,3,3,120,87,7,1,193,192,192,248,111,97,167,7,7,128,169,2,70,240,128,37,8,232
        db 224,128,0,62,193,0,132,129,60,128,36,6,139,200,137,15,39,7,128,1,46,143,3,65,131,5
        db 9,31,224,204,135,224,193,194,196,200,208,32,64,128,3,15,240,13,200,225,104,205,14,141,143,19
        db 2,192,192,155,90,178,96,33,162,60,124,115,110,27,208,128,204,37,240,141,14,39,7,3,224,3
        db 3,135,143,23,39,224,224,30,30,95,31,199,248,0,0,7,1,224,198,198,200,0,0,31,195,15
        db 31,21,240,128,100,10,11,178,17,130,128,1,1,31,225,196,194,233,96,2,177,9,195,187,99,54
        db 31,232,60,216,86,31,15,0,7,2,136,224,48,71,225,0,240,142,174,206,158,46,192,192,143,3
        db 11,10,13,27,214,192,51,204,186,169,211,120,51,0,7,199,197,200,160,128,0,224,225,31,31,67
        db 15,7,129,240,6,187,135,240,225,226,36,129,68,4,74,66,5,4,128,19,4,0,2,128,64,195
        db 192,96,12,4,1,65,224,224,224,225,228,0,148,0,193,128,1,30,128,16,0,7,7,15,0,1
        db 22,192,2,136,31,64,64,16,137,64,132,0,8,16,0,66,128,132,0,32,3,64,128,53,10,81
        db 0,64,71,31,16,0,50,9,0,129,56,4,64,0,12,6,193,75,101,5,7,27,1,2,64,193
        db 15,98,2,38,27,193,8,97,128,1,4,130,1,16,4,129,104,3,0,128,8,193,60,101,7,15
        db 2,4,0,224,224,232,129,35,128,8,2,224,218,129,28,19,0,65,28,8,114,0,64,33,0,128
        db 76,24,2,128,10,16,0,0,97,193,117,91,6,17,1,131,3,0,164,130,242,5,8,68,0,19
        db 73,128,43,4,136,9,2,134,193,247,96,29,9,2,192,144,4,2,0,0,72,0,1,136,0,32
        db 192,192,212,32,0,128,34,133,192,192,192,72,0,0,20,128,64,6,8,1,196,40,10,42,128,96
        db 14,76,106,2,4,4,7,7,7,79,79,33,10,0,200,128,58,1,19,195,191,96,194,127,95,179
        db 8,191,1,194,201,89,200,215,96,3,40,124,40,128,3,175,72,3,48,72,48,133,81,1,124,128
        db 81,202,180,89,134,10,4,24,24,0,4,193,89,90,2,64,64,203,31,90,255,45,90,129,92,128
        db 3,135,117,129,39,3,16,8,4,129,127,130,129,1,64,128,14,128,121,141,183,198,7,90,128,93
        db 129,3,192,23,90,129,1,1,60,128,16,128,1,128,16,129,128,128,152,197,191,89,129,32,1,92
        db 128,115,2,0,68,131,56,197,199,89,198,255,89,4,68,72,80,96,193,228,89,129,70,129,56,4
        db 68,108,84,84,128,40,196,207,89,128,48,128,13,128,184,129,96,129,80,130,16,3,84,72,52,196
        db 223,89,199,22,90,2,124,16,130,1,128,104,130,48,129,8,193,240,89,198,15,90,129,13,1,40
        db 199,237,89,195,55,104,128,112,207,0,104,255,50,90,200,83,104,179,96,191,96,191,96,191,1,191
        db 1,191,1,191,1,191,1,2,126,126,130,6,129,1,141,8,167,69,1,17,133,1,6,81,113,113
        db 113,241,81,134,8,133,12,149,8,131,12,191,48,191,48,191,48,191,48,191,48,4,177,161,177,177
        db 128,4,1,161,133,8,133,12,149,8,131,4,191,48,191,48,191,48,191,48,191,48,8,129,145,145
        db 129,129,241,145,97,133,8,133,12,149,8,131,12,191,48,191,48,191,48,191,48,191,48,8,17,17
        db 177,49,33,193,17,17,164,8,134,1,1,65,188,1,2,17,241,131,1,3,17,255,255,129,79,1
        db 31,133,16,134,8,2,31,31,131,8,1,113,131,1,134,121,2,23,23,130,16,132,8,1,23,134
        db 8,2,119,119,130,30,132,38,130,71,3,225,225,225,128,89,128,1,2,238,238,133,16,129,8,2
        db 31,30,133,32,2,30,30,130,95,3,81,21,21,131,53,128,8,133,16,129,86,3,81,81,81,133
        db 8,131,89,2,85,85,133,95,128,40,155,1,1,177,156,1,1,145,156,1,1,241,138,1,191,1
        db 4,17,85,119,85,192,56,105,128,228,1,113,128,8,1,65,129,8,128,15,129,244,5,119,69,68
        db 20,20,131,24,1,65,128,17,3,85,113,84,130,24,1,81,128,24,130,32,1,17,132,56,128,24
        db 1,65,129,40,1,23,128,48,130,24,129,72,130,24,131,32,5,23,84,68,20,65,128,64,128,24
        db 128,7,130,40,128,41,129,24,129,8,5,68,85,20,85,17,128,39,5,68,81,17,81,17,128,32
        db 128,3,132,1,1,20,130,6,134,18,128,32,128,19,130,72,129,8,3,20,81,20,192,130,109,128
        db 56,133,46,133,55,133,69,128,32,128,29,130,48,128,6,135,30,128,42,130,56,128,10,130,8,132
        db 61,3,65,81,65,128,128,129,160,3,20,21,17,137,1,138,88,128,43,130,5,130,176,130,128,128
        db 46,1,21,132,130,138,43,131,93,130,13,131,3,128,88,130,19,128,48,131,46,147,1,245,0,108
        db 179,48,191,48,191,48,191,48,191,48,255,118,109,179,48,191,48,191,48,191,48,191,48,255,246,110
        db 188,48,191,48,191,48,191,48,191,48,255,127,112,188,1,128,67,1,193,132,79,1,33,129,1,217
        db 237,115,191,1,191,1,191,1,134,237,1,193,130,240,1,49,128,243,128,10,2,193,193,131,18,130
        db 29,192,255,113,133,8,136,51,130,40,161,92,193,118,115,173,144,141,104,181,72,146,192,128,229,128
        db 5,133,11,129,237,128,239,129,8,7,49,18,193,33,193,18,194,131,250,196,255,113,6,97,22,22
        db 97,97,97,129,9,4,97,81,81,65,129,50,129,142,129,35,4,18,18,18,193,154,245,3,81,81
        db 193,128,51,128,8,2,177,145,129,78,4,25,25,25,209,128,24,138,122,130,39,128,37,133,21,141
        db 32,130,104,3,82,82,18,128,35,129,73,1,145,129,197,1,177,128,73,128,32,2,145,81,129,16
        db 206,187,115,128,48,3,33,33,65,130,128,128,114,3,145,145,209,130,1,1,145,129,9,194,245,121
        db 131,234,138,104,128,5,1,194,128,250,2,194,194,135,24,129,38,9,193,35,18,33,25,21,81,145
        db 145,128,123,1,22,193,19,123,2,150,105,128,116,195,13,123,192,2,121,130,74,1,194,128,109,128
        db 136,134,56,129,166,3,65,69,69,195,42,115,4,53,84,65,18,128,32,4,44,146,37,69,128,57
        db 6,84,77,212,73,148,29,129,141,3,212,212,212,129,139,4,193,65,20,84,129,141,4,33,28,37
        db 33,128,220,194,81,123,197,188,120,134,136,129,104,1,49,128,104,1,66,129,88,2,37,21,129,125
        db 1,22,128,4,1,105,128,143,1,22,128,1,130,56,129,5,130,8,2,21,84,128,48,4,17,65
        db 36,69,128,88,23,18,66,196,196,196,69,25,65,148,25,148,84,84,84,29,29,93,209,209,157,217
        db 73,17,130,192,3,89,213,50,193,4,123,3,193,194,18,201,127,123,129,104,2,18,194,128,214,129
        db 1,2,21,84,130,133,12,81,65,81,20,65,20,65,65,97,97,97,100,129,1,24,81,81,69,69
        db 84,21,65,65,33,197,84,20,22,27,177,27,33,193,33,37,84,180,171,106,128,41,5,65,27,171
        db 106,70,128,7,5,17,107,171,102,164,129,60,6,27,186,166,164,69,84,128,157,4,75,186,166,148
        db 129,133,6,84,75,171,212,77,212,130,1,129,14,9,100,75,20,65,33,196,66,37,84,193,64,124
        db 128,188,129,1,128,6,2,20,20,129,210,129,117,128,83,128,165,14,193,196,36,75,186,81,65,35
        db 82,36,75,187,170,145,193,31,124,11,180,187,170,22,150,22,22,150,107,187,170,128,40,6,20,100
        db 180,27,186,69,192,118,123,128,116,1,187,128,54,129,203,4,187,82,84,36,128,194,2,81,187,128
        db 83,5,69,84,20,81,187,131,119,2,27,186,128,16,129,19,11,171,18,193,194,194,82,36,196,187
        db 81,69,129,104,3,17,177,81,128,133,2,97,177,193,105,124,12,50,18,36,180,84,36,17,187,170
        db 102,164,161,192,186,124,131,8,2,17,84,128,8,2,68,161,130,203,2,100,161,192,170,115,128,7
        db 1,65,128,23,4,81,70,20,17,194,183,124,1,20,128,28,193,172,113,128,20,128,7,192,56,125
        db 129,6,128,2,1,100,192,158,122,129,10,3,106,70,20,130,9,130,64,132,88,2,74,161,193,218
        db 122,192,61,125,128,61,1,84,129,104,128,33,2,27,171,129,42,130,96,130,201,128,7,194,126,124
        db 129,133,1,21,128,32,128,8,130,105,128,141,128,23,4,81,81,166,164,128,142,128,32,129,166,129
        db 122,129,8,129,123,130,8,131,16,130,128,128,118,129,128,128,136,1,164,130,56,133,32,128,111,1
        db 74,129,8,2,27,186,131,106,1,20,130,136,128,192,131,1,128,19,130,1,173,16,246,87,122,199
        db 102,114,191,1,191,1,191,1,191,1,191,1,191,1,191,1,1,113,188,1,222,192,113,188,1,251
        db 224,113,191,1,207,184,113,191,1,255,156,129,191,1,163,254,191,1,197,56,127,133,224,141,128,229
        db 88,127,24,160,161,162,163,164,165,166,167,168,169,170,171,0,184,185,186,187,0,0,0,188,189,190
        db 191,128,7,22,192,193,194,195,0,172,173,174,175,176,177,178,179,180,181,182,183,0,1,2,196,196
        db 128,25,2,49,50,130,7,2,97,98,128,7,16,206,207,208,209,210,211,212,213,214,215,216,217,218
        db 219,220,221,141,16,35,222,223,224,225,226,227,228,229,230,231,232,233,234,235,236,237,238,239,240,241
        db 242,243,244,245,246,247,248,249,250,251,252,253,0,0,158,196,249,107,5,154,0,156,0,159,210,235
        db 107,1,155,128,26,1,154,135,15,3,156,153,159,136,14,129,26,2,156,152,131,25,132,4,5,0
        db 153,152,153,156,131,29,128,25,132,10,1,157,129,24,128,4,130,32,128,21,1,157,132,51,128,129
        db 128,6,130,73,129,46,1,158,129,75,131,110,128,142,128,43,129,69,129,132,129,3,133,63,129,16
        db 1,159,130,63,128,88,129,66,131,98,129,19,2,156,156,134,153,129,25,128,2,1,154,128,217,129
        db 30,128,11,1,155,128,83,131,89,1,155,128,51,130,82,132,136,133,23,133,242,128,24,1,156,130
        db 13,2,160,161,129,15,1,156,131,97,128,44,204,141,132,1,191,194,27,132,1,197,129,149,1,202
        db 131,181,3,0,210,211,131,8,4,218,219,220,159,197,96,132,128,15,8,233,234,235,0,237,238,0
        db 0,194,115,132,1,0,195,121,132,107,0,254,255,1,2,3,4,5,6,0,8,9,10,11,12,13
        db 14,15,16,0,18,19,20,21,22,23,24,25,26,27,28,29,0,31,32,33,34,35,36,37,38,39
        db 40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65
        db 66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91
        db 92,93,94,95,96,97,98,99,100,101,102,103,104,149,8,222,223,107,202,82,132,144,32,202,95,132
        db 144,32,202,108,132,143,31,0
        include "tms.asm"
        include "z180.asm"
ImageEnd:
        assert ImageEnd <= Xs
        end
