; FigTroniX CHESSAI 1.0  |  SC720  Z80/Z180  CP/M  TMSEMU3
; Build in TMS ASM Builder REV11 with its stock tms.asm and z180.asm.
; Standalone command: sjasmplus --raw=CHESSAI.COM CHESSAI.ASM
; Graphics II, 16 KiB VRAM. CPU workspace 4000h..82FFh.
; One CPU plays both colours continuously. P pause, F flip, S speed,
; C colours, N new game, Q quit. See README.txt for the build and terminal setup.
        org 100h
Board:      equ 4000h
Side:       equ Board+8
Rights:     equ Board+9
Ep:         equ Board+10
Kings:      equ Board+11
RootList:   equ 4100h
ReplyList:  equ 4500h
Original:   equ 4900h
Trial:      equ 4980h
StackTop:   equ 5000h
History:    equ 5000h
RamTop:     equ 8300h

; CP/M entry and tournament control.
Start:
        ld (OldSP),sp : ld hl,(6) : ld de,RamTop
        or a : sbc hl,de : jp c,NoRam
        ld sp,StackTop : ld de,Intro : call Print
        call z180detect
        ld e,0 : jr nz,.Clock
        call z180getclk
.Clock:
        call TmsSetWait
        call TmsProbe
        jp z,NoVideo
        ld a,r : xor 0b3h : ld (Seed+1),a
        call InitVideo
NewGame:
        ld sp,StackTop : ld hl,GameNo+3 : ld b,4
        call Increment
        call Setup
        call Wipe
Turn:
        xor a : ld (Result),a : call InCheck
        ld (Check),a : call DrawBoard
        call Panel
PositionShown:
        call Poll
        call Remember
        call Inventory
        call FindMove
AnalysisDone:
        ld a,(HasMoves) : or a : jr nz,.Live
        ld a,(Check) : or a : ld a,3
        jr z,.Result
        ld a,(Side) : or a : ld a,1
        jr nz,.Result
        inc a
.Result:
        ld (Result),a : jr Scored
.Live:
        ld a,(Result) : or a : jr nz,Scored
        ld a,(Speed) : cp 1 : jr z,Commit
        ld a,34 : jr c,.Hold
        ld a,105
.Hold:
        call Hold
Commit:
        call Animate
        call LogMove
        ld ix,BestMove : ld hl,(BestMove) : ld (LastMove),hl
        ld a,(Side) : or a : jr z,.WhiteMove
        ld (BlackLast),hl : ld hl,MoveNo+2 : ld b,3
        call Increment
        jr .Track
.WhiteMove:
        ld (WhiteLast),hl
.Track:
        ld a,(ix+3) : or a : jr nz,.Reset
        ld h,Board/256 : ld l,(ix+0) : ld a,(hl)
        and 7 : cp 1 : jr z,.Reset
        ld hl,Clock : inc (hl) : jr .Move
.Reset:
        xor a : ld (Clock),a
.Move:
        ld hl,Ply : ld a,(hl) : cp 255
        jr z,.Play
        inc (hl)
.Play:
        call Play
        jp Turn
Scored:
        ld hl,WWins+2 : cp 1 : jr z,.Count
        ld hl,BWins+2 : cp 2 : jr z,.Count
        ld hl,Draws+2
.Count:
        ld b,3 : call Increment
        call Panel
GameOver:
        ld a,208 : call Hold
        jp NewGame

Setup:
        ld hl,Board : ld de,Board+1 : ld bc,127
        ld (hl),0 : ldir
        ld hl,HomeRow : ld de,Board : ld b,8
.Back:
        ld a,(hl) : ld (de),a : add a,8
        set 6,e : set 5,e : set 4,e
        ld (de),a : res 4,e
        ld a,9 : ld (de),a : res 6,e
        res 5,e : set 4,e
        ld a,1 : ld (de),a : res 4,e
        inc hl : inc e : djnz .Back
        ld a,15 : ld (Rights),a : ld a,255
        ld (Ep),a : ld hl,7404h : ld (Kings),hl
        ld hl,0ffffh : ld (LastMove),hl : ld (WhiteLast),hl
        ld (BlackLast),hl : xor a : ld (Ply),a
        ld (Clock),a : ld (Paused),a : ld hl,3030h
        ld (MoveNo),hl : ld a,'1' : ld (MoveNo+2),a
        ret
HomeRow: db 4,2,3,5,6,3,2,4

Random:
        ld hl,(Seed) : srl h : rr l
        jr nc,.NoTap
        ld a,h : xor 0b4h : ld h,a
.NoTap:
        ld (Seed),hl : ld a,h : xor l
        ret
Increment:
        inc (hl) : ld a,(hl) : cp '9'+1
        ret c
        ld (hl),'0' : dec hl : djnz Increment
        ret

; Read the console between candidates, or once each refresh while idle.
; NewGame resets the stack, so skip and quit work from a nested search.
Poll:
        ld c,6 : ld e,255 : call 5
        cp 3 : jp z,Finish
        cp 27 : jp z,Finish
        cp ' ' : jr z,.Pause
        and 0dfh : cp 'Q' : jp z,Finish
        cp 'N' : jp z,NewGame
        cp 'P' : jr z,.Pause
        cp 'C' : jr z,.Theme
        cp 'F' : jr z,.Flip
        cp 'S' : jr z,.Speed
        ld a,(Paused) : or a : ret z
        call Sync
        jp Poll
.Theme:
        ld a,(Theme) : inc a : cp 3
        jr c,.Apply
        xor a
.Apply:
        ld (Theme),a : ld e,a : add a,a
        add a,e : ld e,a : ld d,0
        ld hl,Themes : add hl,de : ld de,Light
        ld bc,3 : ldir
        jr .Redraw
.Flip:
        ld a,(Flip) : xor 77h : ld (Flip),a
.Redraw:
        call Invalidate
        call DrawBoard
        jp Poll
.Speed:
        ld a,(Speed) : inc a : cp 3
        jr c,.Save
        xor a
.Save:
        ld (Speed),a : jr .Update
.Pause:
        ld a,(Paused) : xor 1 : ld (Paused),a
.Update:
        call Panel
        jp Poll
Hold:
        ld (Ticks),a
.Wait:
        call Sync
        call Poll
        ld hl,Ticks : dec (hl) : jr nz,.Wait
        ret
Sync:
        ld bc,8192
.Wait:
        call TmsRegIn
        ret m
        dec bc : ld a,b : or c
        jr nz,.Wait
        ret

Finish:
        ld a,Tms16k : ld e,TmsCtrl1Reg : call TmsSetReg
        ld de,Summary : jr Exit
NoVideo:
        ld de,VideoMsg : jr Exit
NoRam:
        ld de,RamMsg
Exit:
        call Print
        ld sp,(OldSP) : rst 0
Print:
        ld c,9 : jp 5

Intro: db 13,10,'FigTroniX CHESSAI 1.0   /   SC720 + TMSEMU3',13,10
        db 'One CPU plays both sides. Tournament starts automatically.',13,10
        db 'P/Space pause   F flip   S speed   C colours   N next   Q/ESC quit',13,10,'$'
VideoMsg: db 'TMS video not detected.',13,10,'$'
RamMsg: db 'CHESSAI needs free memory through 82FFh.',13,10,'$'
Summary: db 13,10,'CHESSAI   Game '
GameNo:  db '0000',13,10,'White wins '
WWins:   db '000','   Black wins '
BWins:   db '000','   Draws '
Draws:   db '000',13,10,'$'
OldSP:   dw 0
Seed:    dw 0bd31h
Paused:  db 0
Speed:   db 0
Flip:    db 0
Ticks:   db 0
Ply:     db 0
Clock:   db 0
Check:   db 0
Result:  db 0
MoveNo:  db '001'
LastMove: dw 0
WhiteLast: dw 0
BlackLast: dw 0

; CHESSAI move generator. A1=00, H8=77. Bit 3 is the side in a piece.
; In a square number, bit 3 or 7 means that a step left the board.
; Generate writes four bytes per move and a final FF byte through IX.
; Each record has origin, target, promotion type and captured type.
; C holds the origin throughout each piece. HL points to the target.
Generate:
        ld c,0
NextMan:
        ld h,Board/256 : ld l,c : ld a,(hl)
        or a : jr z,Advance
        ld b,a : ld a,(Side) : xor b
        bit 3,a : jr nz,Advance
        ld (Kind),a : cp 1 : jp z,PawnMoves
        ld de,Leaps : ld b,8 : cp 2
        jr z,Directions
        ld de,Rays : cp 5 : jr nc,Directions
        ld b,4 : cp 4 : jr z,Directions
        ld de,Rays+4
Directions:
        ld l,c
.Trace:
        ld a,(de) : add a,l : ld l,a
        and 88h : jr nz,.Next
        ld a,(hl) : or a : jr z,.Empty
        ld a,(Side) : xor (hl) : bit 3,a
        call nz,PutMove
        jr .Next
.Empty:
        call PutMove
        ld a,(Kind) : cp 3 : jr c,.Next
        cp 6 : jr nz,.Trace
.Next:
        inc de : djnz Directions
        ld a,(Kind) : cp 6 : call z,CastleMoves
Advance:
        inc c : bit 3,c : jr z,NextMan
        ld a,c : add a,8 : ld c,a
        jp p,NextMan
        ld (ix+0),255 : ret

PutMove:
        ld a,(hl) : and 7 : ld (ix+3),a
        xor a
PutPromo:
        ld (ix+2),a : ld (ix+0),c : ld (ix+1),l
        inc ix : inc ix : inc ix
        inc ix : ret

PawnMoves:
        ld de,1010h : ld a,(Side) : or a
        jr z,.Go
        ld de,0f060h
.Go:
        ld a,c : add a,d : ld l,a
        ld a,(hl) : or a : jr nz,.Takes
        call PawnPut
        ld a,c : and 70h : cp e
        jr nz,.Takes
        ld a,c : add a,d : add a,d
        ld l,a : ld a,(hl) : or a
        call z,PutMove
.Takes:
        ld a,c : add a,d : dec a
        call .Take
        ld a,c : add a,d : inc a
        call .Take
        jp Advance
.Take:
        ld l,a : and 88h : ret nz
        ld a,(Ep) : cp l : jr nz,.Occupied
        ld (ix+3),1 : xor a : jp PutPromo
.Occupied:
        ld a,(hl) : or a : ret z
        ld a,(Side) : xor (hl) : bit 3,a
        ret z
PawnPut:
        ld a,l : and 70h : jr z,.Promotions
        cp 70h : jp nz,PutMove
.Promotions:
        ld a,(hl) : and 7 : ld (ix+3),a
        ld a,5 : call PutPromo
        ld a,4 : call .Add
        ld a,3 : call .Add
        ld a,2
.Add:
        push af : ld a,(hl) : and 7
        ld (ix+3),a
        pop af : jp PutPromo

; Check the initial square and the square crossed. The ordinary
; post-move safety test handles the landing square after the rook moves.
CastleMoves:
        push bc : ld a,(Rights) : ld b,a
        ld a,(Side) : or a : ld a,b
        jr z,.White
        rrca : rrca
.White:
        and 3 : jp z,.Done
        ld (Wings),a : ld a,c : ld (Home),a
        ld l,c : ld a,(Side) : call Attacked
        jr nz,.Done
        ld a,(Wings) : bit 0,a : jr z,.Long
        ld h,Board/256 : ld a,(Home) : ld l,a
        inc l : ld a,(hl) : inc l
        or (hl) : jr nz,.Long
        dec l : ld a,(Side) : call Attacked
        jr nz,.Long
        ld h,Board/256 : ld a,(Home) : ld c,a
        add a,2 : ld l,a : call PutMove
.Long:
        ld a,(Wings) : bit 1,a : jr z,.Done
        ld h,Board/256 : ld a,(Home) : ld l,a
        dec l : ld a,(hl) : dec l
        or (hl) : dec l : or (hl)
        jr nz,.Done
        inc l : inc l : ld a,(Side)
        call Attacked
        jr nz,.Done
        ld h,Board/256 : ld a,(Home) : ld c,a
        sub 2 : ld l,a : call PutMove
.Done:
        pop bc : ret

; NZ if a king, or a specified square L, is attacked.
InCheck:
        ld a,(Side)
CheckSide:
        ld hl,Kings : or a : jr z,.GotKing
        inc l
.GotKing:
        ld l,(hl)
Attacked:
        ld h,Board/256 : ld c,l : xor 8
        ld b,a : ld d,15 : or a
        jr nz,.PawnDir
        ld d,-17
.PawnDir:
        inc b : ld a,c : add a,d
        ld l,a : and 88h : jr nz,.Right
        ld a,(hl) : cp b : jp z,Hit
.Right:
        inc l : inc l : ld a,l
        and 88h : jr nz,.Knight
        ld a,(hl) : cp b : jp z,Hit
.Knight:
        inc b : ld de,Leaps
.Hop:
        ld a,(de) : inc de : add a,c
        ld l,a : and 88h : jr nz,.Skip
        ld a,(hl) : cp b : jr z,Hit
.Skip:
        ld a,e : cp low Rays : jr nz,.Hop
        dec b : dec b : ld a,4
        ld (RayType),a
.Ray:
        ld l,c : ld a,(de) : add a,l
        ld l,a : and 88h : jr nz,.Next
        ld a,(hl) : or a : jr z,.Slide
        xor b : cp 6 : jr z,Hit
        jr .Compare
.Slide:
        ld a,(de) : add a,l : ld l,a
        and 88h : jr nz,.Next
        ld a,(hl) : or a : jr z,.Slide
        xor b
.Compare:
        cp 5 : jr z,Hit
        push hl : ld hl,RayType : cp (hl)
        pop hl : jr z,Hit
.Next:
        inc de : ld a,e : cp low (Rays+4)
        jr nz,.Test
        ld a,3 : ld (RayType),a : jr .Ray
.Test:
        cp low (Rays+8) : jr nz,.Ray
        xor a : ret
Hit:
        ld a,1 : or a : ret
Leaps:  db -33,-31,-18,-14,14,18,31,33
Rays:   db -1,1,-16,16,-17,-15,15,17

; Apply a record, switch sides, then test the moving king. Z = legal.
Play:
        ld h,Board/256 : ld l,(ix+0) : ld d,(hl)
        ld (hl),0 : ld l,(ix+1) : ld (hl),d
        ld a,(Ep) : ld e,a : ld a,255
        ld (Ep),a : ld a,(ix+0) : call Revoke
        ld a,(ix+1) : call Revoke
        ld a,d : and 7 : cp 6
        jr z,.King
        cp 1 : jp nz,.Switch
        ld a,l : cp e : jr nz,.Double
        xor 10h : ld l,a : ld (hl),0
        jr .Switch
.Double:
        sub (ix+0) : cp 32 : jr z,.SetEp
        cp -32 : jr nz,.Promotion
.SetEp:
        ld a,l : xor 10h : ld (Ep),a
        jr .Switch
.Promotion:
        ld a,(ix+2) : or a : jr z,.Switch
        dec d : or d : ld (hl),a
        jr .Switch
.King:
        ld e,l : ld hl,Kings : ld a,(Side)
        or a : jr z,.Store
        inc l
.Store:
        ld (hl),e : ld a,e : sub (ix+0)
        cp 2 : jr z,.Short
        cp -2 : jr nz,.Switch
        ld a,e : sub 2 : ld l,a
        ld (hl),0 : ld l,e : inc l
        jr .Rook
.Short:
        ld l,e : inc l : ld (hl),0
        ld l,e : dec l
.Rook:
        dec d : dec d : ld (hl),d
.Switch:
        ld a,(Side) : xor 8 : ld (Side),a
        xor 8 : jp CheckSide
Revoke:
        cp 7 : jr z,.WS
        or a : jr z,.WL
        cp 4 : jr z,.WK
        cp 77h : jr z,.BS
        cp 70h : jr z,.BL
        cp 74h : ret nz
        ld a,3 : jr .Mask
.WS:    ld a,14
        jr .Mask
.WL:    ld a,13
        jr .Mask
.WK:    ld a,12
        jr .Mask
.BS:    ld a,11
        jr .Mask
.BL:    ld a,7
.Mask:  ld b,a
        ld a,(Rights) : and b : ld (Rights),a
        ret

Kind:   db 0
Home:   db 0
Wings:  db 0
RayType: db 0

; The same search plays both sides. Each root candidate is made on
; the live board and checked. Look for the opponent's best capture or
; promotion, and verify at least one legal reply even on quiet moves.
; A defended destination discounts the reply by its attacker's value.
; Material in centipawns, plus a positional change and a small tie break.
FindMove:
        xor a : ld (BestScore),a : ld (BestScore+1),a
        ld (HasMoves),a : ld hl,Board : ld de,Original
        ld bc,128 : ldir
        ld ix,RootList : call Generate
        ld ix,RootList
.Candidate:
        ld a,(ix+0) : cp 255 : ret z
        call Play
        jr nz,.Reject
.LegalCandidate:
        ld a,1 : ld (HasMoves),a : ld a,(Result)
        or a : jr nz,.Draw
        call Evaluate
        ld de,(BestScore)
        push hl : or a : sbc hl,de
        pop hl : jr c,.Reject
        ld (BestScore),hl
        push ix
        pop hl : ld de,BestMove : ld bc,4
        ldir
.Reject:
        call Restore
        push ix : call Poll
        pop ix : ld de,4 : add ix,de
        jp FindMove.Candidate
.Draw:
        jp Restore
Restore:
        ld hl,Original : ld de,Board : ld bc,128
        ldir
        ret

Evaluate:
        ld a,(ix+0) : ld (From),a : ld l,a
        ld h,Original/256 : ld a,(hl) : and 7
        ld (Moving),a : ld a,(ix+1) : ld (To),a
        call Gain
        ld de,16384 : add hl,de : ld (Score),hl
        call InCheck
        ld (GivesCheck),a
        push ix : ld hl,Board : ld de,Trial
        ld bc,128 : ldir
        ld ix,ReplyList : call Generate
        ld hl,0 : ld (Worst),hl : xor a
        ld (AnyReply),a : ld ix,ReplyList
.Reply:
        ld a,(ix+0) : cp 255 : jr z,.Done
        ld a,(ix+2) : or (ix+3) : jr nz,.Play
        ld a,(AnyReply) : or a : jr nz,.Skip
.Play:
        call Play
        jr nz,.Rewind
        ld a,1 : ld (AnyReply),a : ld a,(ix+2)
        or (ix+3) : jr z,.Rewind
        call Gain
        ld de,(Worst)
        push hl : or a : sbc hl,de
        pop hl : jr c,.Rewind
        push hl : ld l,(ix+1) : ld a,(Side)
        xor 8
        call Attacked
        pop hl : jr z,.Compare
        push hl : ld h,Board/256 : ld l,(ix+1)
        ld a,(hl) : and 7 : call PieceValue
        ex de,hl
        pop hl : or a : sbc hl,de
        jr c,.Rewind
.Compare:
        ld de,(Worst)
        push hl : or a : sbc hl,de
        pop hl : jr c,.Rewind
        ld (Worst),hl
.Rewind:
        ld hl,Trial : ld de,Board : ld bc,128
        ldir
.Skip:
        ld de,4 : add ix,de : jp .Reply
.Done:
        pop ix : ld a,(AnyReply) : or a
        jr nz,.Ordinary
        ld hl,30000 : ld a,(GivesCheck) : or a
        ret nz
        ld hl,16384 : ld de,(Balance) : or a
        sbc hl,de : ret
.Ordinary:
        ld hl,(Score) : ld de,(Worst) : or a
        sbc hl,de
        ld (Score),hl : ld a,(To) : call PosValue
        ld b,a : ld a,(From) : call PosValue
        ld c,a : ld h,0 : ld l,b
        ld b,0 : or a : sbc hl,bc
        ld de,(Score) : add hl,de : ld a,(GivesCheck)
        or a : jr z,.NoCheck
        ld de,15 : add hl,de
.NoCheck:
        ld a,(ix+3) : or a : jr z,.Quiet
        ld de,9 : add hl,de
.Quiet:
        ld a,(Moving) : cp 6 : jr nz,.NoCastle
        ld a,(To) : sub (ix+0) : cp 2
        jr z,.Bonus
        cp -2 : jr nz,.NoCastle
.Bonus:
        ld de,46 : add hl,de
.NoCastle:
        ld de,(WhiteLast) : ld a,(Side) : or a
        jr nz,.Prev
        ld de,(BlackLast)
.Prev:
        ld a,(From) : cp d : jr nz,.New
        ld a,(To) : cp e : jr nz,.New
        ld de,-37 : add hl,de
.New:
        push hl : call Random
        ld b,a : ld a,(Ply) : cp 12
        ld a,b : jr nc,.Mid
        and 31 : jr .Bias
.Mid:
        and 15
.Bias:
        ld e,a : ld d,0
        pop hl : add hl,de : ret

; Mirror every square for Black. The board already holds the reply side.
PosValue:
        ld e,a : ld a,(Side) : or a
        jr nz,.White
        ld a,e : xor 70h : ld e,a
.White:
        ld a,(Moving) : ld d,a : cp 6
        jr nz,.Table
        ld a,(Men) : cp 11 : jr nc,.Table
        inc d
.Table:
        dec d : srl d : jr nc,.Low
        set 7,e
.Low:
        ld hl,PieceSquares : add hl,de : ld a,(hl)
        ret

Gain:
        ld a,(ix+3) : call PieceValue
        ld a,(ix+2) : or a : ret z
        push hl : call PieceValue
        ld de,-100 : add hl,de
        pop de : add hl,de : ret
PieceValue:
        add a,a : ld e,a : ld d,0
        ld hl,Prices : add hl,de : ld e,(hl)
        inc hl : ld d,(hl) : ex de,hl
        ret
Prices: dw 0,100,310,325,500,910,0

; Take material inventory and detect dead material. Kings alone,
; a single minor, or bishops confined to just one square colour.
Inventory:
        ld hl,0 : ld (Balance),hl : xor a
        ld (Men),a : ld (Minors),a : ld (BishopMask),a
        ld (Heavy),a : ld c,0
.Loop:
        ld h,Board/256 : ld l,c : ld a,(hl)
        or a : jr z,.Next
        ld b,a : ld hl,Men : inc (hl)
        and 7 : cp 6 : jr z,.Next
        call PieceValue
        ex de,hl : ld hl,(Balance) : ld a,(Side)
        xor b : bit 3,a : jr z,.Own
        or a : sbc hl,de : jr .Sum
.Own:
        add hl,de
.Sum:
        ld (Balance),hl : ld a,b : and 7
        cp 2 : jr z,.Knight
        cp 3 : jr z,.Bishop
        ld a,1 : ld (Heavy),a : jr .Next
.Knight:
        ld hl,Minors : inc (hl) : jr .Next
.Bishop:
        ld a,c : rrca : rrca
        rrca : rrca : xor c
        and 1 : inc a : ld hl,BishopMask
        or (hl) : ld (hl),a
.Next:
        inc c : bit 3,c : jp z,.Loop
        ld a,c : add a,8 : ld c,a
        jp p,.Loop
        ld a,(Heavy) : or a : ret nz
        ld a,(Men) : cp 4 : jr c,.Dead
        ld a,(Minors) : or a : ret nz
        ld a,(BishopMask) : cp 3 : ret z
.Dead:
        ld a,4 : ld (Result),a : ret

; Keep the en passant target only when at least one legal capture
; exists. This makes the equality test for repetitions exact.
NormalizeEP:
        ld a,(Ep) : cp 255 : ret z
        ld (EpTry+1),a : xor 10h : dec a
        ld (EpTry),a : call TestEp
        ret z
        ld hl,EpTry : inc (hl) : inc (hl)
        call TestEp
        ret z
        ld a,255 : ld (Ep),a : ret
TestEp:
        ld a,(EpTry) : ld l,a : and 88h
        ret nz
        ld h,Board/256 : ld a,(Side) : inc a
        cp (hl) : ret nz
        ld hl,Board : ld de,Original : ld bc,128
        ldir
        ld ix,EpTry : call Play
        push af : call Restore
        pop af : ret
EpTry: db 0,0,0,1

; Each 128-byte record includes the side, rights, EP target and both
; kings. Compare earlier positions with the same side to move.
Remember:
        call NormalizeEP
        ld a,(Clock) : ld hl,History : srl a
        jr nc,.Even
        ld l,128
.Even:
        add a,h : ld h,a
        push hl : ex de,hl : ld hl,Board
        ld bc,128 : ldir
        pop hl : ld a,(Clock) : cp 100
        jr c,.Count
        ld a,6 : ld (Result),a : ret
.Count:
        srl a : ret z
        ld b,a : ld c,2
.Prev:
        dec h
        push hl : ld de,Board
.Equal:
        ld a,(de) : cp (hl) : jr nz,.Different
        inc hl : inc e : bit 7,e
        jr z,.Equal
        dec c : jr z,.Third
.Different:
        pop hl : djnz .Prev
        ret
.Third:
        pop hl : ld a,5 : ld (Result),a
        ret

From:       db 0
To:         db 0
Moving:     db 0
GivesCheck: db 0
AnyReply:   db 0
HasMoves:   db 0
Worst:      dw 0
Score:      dw 0
BestScore:  dw 0
BestMove:   db 0,0,0,0
Balance:    dw 0
Men:        db 0
Minors:     db 0
Heavy:      db 0
BishopMask: db 0

; Graphics II. The board fills the left 24 x 24 characters.
; The work buffers are outside the file image. Only changed cells
; cross the VDP bus. Coordinates are part of the square patterns.
OldMan:     equ 4a00h
OldTint:    equ 4a80h
Pixels:     equ 4b00h
Inks:       equ 4b48h
InitVideo:
        call TmsBitmap
        ld a,TmsBlack : call TmsBackground
        ld a,TmsSprite32 : call TmsSpriteConfig
        call Hide
        ld hl,Gliders : ld de,(TmsSpritePatternAddr) : ld bc,384
        call TmsWrite
        ld hl,Brand : ld de,0c0h : call FourRows
        ld hl,BrandInk : ld de,20c0h : call FourRows
        jp InitPanel
FourRows:
        ld a,4
.Row:
        push af : ld bc,64 : call TmsWrite
        inc d
        pop af : dec a : jr nz,.Row
        ret
Hide:
        ld de,(TmsSpriteAttrAddr) : call TmsWriteAddr
        ld a,208 : jp TmsRamOut

Wipe:
        ld hl,HistoryText : ld de,HistoryText+1 : ld (hl),' '
        ld bc,31 : ldir
Invalidate:
        ld hl,OldMan : ld de,OldMan+1 : ld (hl),255
        ld bc,255 : ldir
        ret

DrawBoard:
        xor a
.Next:
        ld (Cell),a : call DrawOne
        ld a,(Cell) : inc a : bit 3,a
        jr z,.Next
        add a,8 : jp p,.Next
        jp Hide
DrawOne:
        ld c,a : ld a,(Flip) : xor c
        xor 70h : ld (Square),a : ld l,a
        ld h,Board/256 : ld a,(hl) : ld (Man),a
        ld a,c : rrca : rrca
        rrca : rrca : xor c
        and 1 : ld a,(Light) : jr z,.Colour
        ld a,(Dark)
.Colour:
        ld b,a : ld a,(Square) : ld hl,(LastMove)
        cp l : jr nz,.NotSource
        ld a,(Trail) : ld b,a : ld a,(Square)
.NotSource:
        cp h : jr nz,.NotTarget
        ld b,7
.NotTarget:
        ld a,(Check) : or a : jr z,.Test
        ld a,(Side) : add a,6 : ld d,a
        ld a,(Man) : cp d : jr nz,.Test
        ld b,9
.Test:
        ld a,b : ld (Tint),a : ld h,OldMan/256
        ld l,c : ld a,(Man) : cp (hl)
        ld (hl),a : set 7,l
        ld a,b : jr nz,.Paint
        cp (hl) : ret z
.Paint:
        ld (hl),a
Stamp:
        ld a,(Man) : bit 3,a : jr z,.Type
        sub 2
.Type:
        or a : ld hl,0 : ld de,72
        jr z,.Offset
        ld b,a
.Step:
        add hl,de : djnz .Step
.Offset:
        push hl : ld de,Stamps : add hl,de
        ld de,Pixels : ld bc,72 : ldir
        pop hl : ld de,StampInk : add hl,de
        ld a,(Man) : bit 3,a
        ld bc,0f0f1h : jr nz,.Black
        or a : jr nz,.Ink
.Black:
        ld bc,101fh
.Ink:
        ld a,(Tint) : or b : ld b,a
        ld de,Inks
.InkLoop:
        ld a,(hl) : or a : jr z,.Main
        dec a : ld a,c : jr z,.Emit
        ld a,(Tint) : or 10h : jr .Emit
.Main:
        ld a,b
.Emit:
        ld (de),a : inc hl : inc e
        ld a,e : cp low (Inks+72) : jr nz,.InkLoop
        ld a,(Cell) : and 7 : call z,RankNumber
        ld a,(Cell) : and 70h : cp 70h
        call z,FileLetter
        ld a,(Cell) : call XY
        ld hl,Pixels
        push de : call ThreeStrips
        pop de : set 5,d
        ld hl,Inks
ThreeStrips:
        ld bc,24 : call TmsWrite
        inc d : ld bc,24 : call TmsWrite
        inc d : ld bc,24 : jp TmsWrite
; A is a visual square, return D as the tile row, E as pixel X.
XY:
        ld c,a : and 70h : rrca
        rrca : rrca : rrca
        ld d,a : add a,a : add a,d
        ld d,a : ld a,c : and 7
        ld e,a : add a,a : add a,e
        add a,a : add a,a : add a,a
        ld e,a : ret
RankNumber:
        ld a,(Square) : rrca : rrca
        rrca : rrca : and 7
        ld hl,Ranks : call SmallType
        ld de,Pixels : ld b,5
.Rank:
        ld a,(de) : or (hl) : ld (de),a
        ld a,e : add a,72 : ld e,a
        ld a,(Tint) : or 10h : ld (de),a
        ld a,e : sub 71 : ld e,a
        inc hl : djnz .Rank
        ret
FileLetter:
        ld a,(Square) : and 7 : ld hl,Files
        call SmallType
        ld de,Pixels+67 : ld b,5
.File:
        ld a,(hl) : rrca : rrca
        rrca : ld c,a : ld a,(de)
        or c : ld (de),a : ld a,e
        add a,72 : ld e,a : ld a,(Tint)
        or 10h : ld (de),a : ld a,e
        sub 71 : ld e,a : inc hl
        djnz .File
        ret
SmallType:
        ld e,a : add a,a : add a,a
        add a,e : ld e,a : ld d,0
        add hl,de : ret

Theme:  db 0
Light:  db 11
Dark:   db 12
Trail:  db 5
Themes: db 11,12,5, 10,4,3, 14,6,3
Cell:   db 0
Square: db 0
Man:    db 0
Tint:   db 0

; Pairs of 16x16 hardware sprites carry a piece along its move.
; Fixed point 8.8 allows equal flight time even for long diagonals.
Animate:
        ld a,(Speed) : cp 1 : ret z
        ld a,(BestMove) : call Locate
        ld (Cell),a : ld a,(BestMove) : ld (Square),a
        ld l,a : ld h,Board/256 : ld a,(hl)
        and 7 : dec a : add a,a
        add a,a : add a,a : ld (Symbol),a
        add a,4 : ld (Under),a : ld a,(Side)
        or a : ld hl,010fh : jr z,.White
        ld hl,0f01h
.White:
        ld a,l : ld (TopInk),a : ld a,h
        ld (LowInk),a : ld a,(Cell) : ld l,a
        ld h,OldMan/256 : ld (hl),255 : set 7,l
        ld a,(hl) : ld (Tint),a : xor a
        ld (Man),a : call Stamp
        ld a,(Cell) : call Center
        ld a,e : ld (Xfix+1),a : ld a,d
        ld (Yfix+1),a : xor a : ld (Xfix),a
        ld (Yfix),a : ld a,(BestMove+1) : call Locate
        call Center
        push de : ld a,(Xfix+1) : call Delta
        ld (DX),hl
        pop de : ld e,d : ld a,(Yfix+1)
        call Delta
        ld (DY),hl : ld b,16
.Fly:
        push bc : call Sync
        ld hl,(Xfix) : ld de,(DX) : add hl,de
        ld (Xfix),hl : ld a,h : ld (SX),a
        ld (UnderX),a : ld hl,(Yfix) : ld de,(DY)
        add hl,de : ld (Yfix),hl : ld a,h
        ld (SY),a : inc a : ld (UnderY),a
        ld hl,SpriteData : ld de,(TmsSpriteAttrAddr) : ld bc,9
        call TmsWrite
SpriteShown:
        pop bc : djnz Animate.Fly
        ret
Delta:
        ld l,e : ld h,0 : ld e,a
        ld d,0 : or a : sbc hl,de
        add hl,hl : add hl,hl : add hl,hl
        add hl,hl : ret
Locate:
        ld c,a : ld a,(Flip) : xor c
        xor 70h : ret
Center:
        call XY
        ld a,d : add a,a : add a,a
        add a,a : add a,3 : ld d,a
        ld a,e : add a,4 : ld e,a
        ret
SpriteData:
SY:     db 0
SX:     db 0
Symbol: db 0
TopInk: db 0
UnderY:     db 0
UnderX:     db 0
Under:  db 0
LowInk: db 0
        db 208
Xfix:   dw 0
Yfix:   dw 0
DX:     dw 0
DY:     dw 0
; Tournament strip. Each line occupies the rightmost eight characters.
InitPanel:
        ld hl,LabelMoves : ld d,10 : ld a,71h
        call Row
        ld hl,LabelScore : ld d,16 : ld a,71h
        call Row
        ld hl,LabelPlay : ld d,21 : ld a,71h
        call Row
        ld d,6 : call Rule
        ld d,9 : call Rule
        ld d,15 : call Rule
        ld d,20 : call Rule
        ld d,23
Rule:
        ld e,192 : ld hl,Divider : ld bc,64
        call TmsWrite
        ld a,51h : jp Colour

Panel:
        ld hl,GameNo : ld de,TitleGame+4 : ld bc,4
        ldir
        ld hl,MoveNo : ld de,TitleMove+5 : ld bc,3
        ldir
        ld hl,WWins : ld de,TitleWhite+5 : ld bc,3
        ldir
        ld hl,BWins : ld de,TitleBlack+5 : ld bc,3
        ldir
        ld hl,Draws : ld de,TitleDraw+5 : ld bc,3
        ldir
        ld d,4 : ld hl,TitleGame : ld a,0b1h
        call Row
        ld de,24e0h : ld bc,0120h : ld a,0f1h
        call TmsFill
        ld d,5 : ld hl,TitleMove : ld a,0f1h
        call Row
        ld d,17 : ld hl,TitleWhite : ld a,0f1h
        call Row
        ld d,18 : ld hl,TitleBlack : ld a,0b1h
        call Row
        ld d,19 : ld hl,TitleDraw : ld a,0e1h
        call Row
        ld d,11 : ld hl,HistoryText
.History:
        ld a,(hl) : cp 'W'
        ld a,0f1h : jr z,.White
        ld a,0b1h
.White:
        push de : call Row
        pop de : inc d : ld a,d
        cp 15 : jr nz,.History
        ld a,(Paused) : or a : ld hl,PauseName
        ld a,19h : jr nz,.DoSpeed
        ld hl,SpeedNames : ld a,(Speed) : call IndexRow
        ld a,0f1h
.DoSpeed:
        ld d,22 : call Row
        ld a,(Result) : or a : jr nz,.End
        ld a,(Side) : or a : ld hl,SideWhite
        ld a,1fh : jr z,.Who
        ld hl,SideBlack : ld a,1bh
.Who:
        ld d,7 : call Row
        ld a,(Check) : or a : ld hl,ToMove
        ld a,0f1h : jr z,.Action
        ld hl,CheckName : ld a,19h
.Action:
        ld d,8 : jp Row
.End:
        cp 3
        ld hl,DrawName : ld a,17h : jr nc,.Header
        ld hl,MateName : ld a,19h
.Header:
        ld d,7 : call Row
        ld a,(Result) : dec a : ld hl,Ends
        call IndexRow
        ld a,0f1h : jr .Action
IndexRow:
        add a,a : add a,a : add a,a
        ld e,a : ld d,0 : add hl,de
        ret
Row:
        ld e,192
        push de : push af : call TmsWriteAddr
        ld c,8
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
        pop af : pop de
Colour:
        set 5,d
        ld bc,0140h : jp TmsFill

; Scroll the move log, then append side, origin, separator, landing
; square and any promoted piece. Show castling in short notation.
LogMove:
        ld hl,HistoryText+8 : ld de,HistoryText : ld bc,24
        ldir
        ld a,(Side) : or a : ld a,'W'
        jr z,.Colour
        ld a,'B'
.Colour:
        ld (Recent),a : ld a,' ' : ld (Recent+1),a
        ld (Recent+7),a : ld hl,(BestMove) : ld c,h
        ld h,Board/256 : ld a,(hl) : and 7
        cp 6 : jr nz,.Standard
        ld a,c : sub l : cp 2
        jr z,.Short
        cp -2 : jr nz,.Standard
        ld hl,LongText : jr .Castle
.Short:
        ld hl,ShortText
.Castle:
        ld de,Recent+2 : ld bc,5 : ldir
        ret
.Standard:
        ld de,Recent+2 : ld a,(BestMove) : call Coords
        ld a,(BestMove+3) : or a : ld a,'-'
        jr z,.Plain
        ld a,'*'
.Plain:
        ld (de),a : inc de : ld a,(BestMove+1)
        call Coords
        ld a,(BestMove+2) : ld e,a : ld d,0
        ld hl,PieceTags : add hl,de : ld a,(hl)
        ld (Recent+7),a : ret
Coords:
        ld c,a : and 7 : add a,'A'
        ld (de),a : inc de : ld a,c
        rrca : rrca : rrca
        rrca : and 7 : add a,'1'
        ld (de),a : inc de : ret

TitleGame:  db "GAME0000"
TitleMove:  db "MOVE 000"
LabelMoves: db "  LOG   "
LabelScore: db " SCORE  "
LabelPlay:  db "  AUTO  "
TitleWhite: db "WHT  000"
TitleBlack: db "BLK  000"
TitleDraw:  db "DRAW 000"
SideWhite:  db " WHITE  "
SideBlack:  db " BLACK  "
ToMove:     db "TO MOVE "
CheckName:  db " CHECK  "
MateName:   db "  MATE  "
DrawName:   db "  DRAW  "
Ends:       db "WHT WINS","BLK WINS","NO MOVES","MATERIAL","REPEAT  ","50 MOVES"
PauseName:  db " PAUSED "
SpeedNames: db " NORMAL ","  FAST  ","  SLOW  "
LongText:   db "O-O-O"
ShortText:  db "O-O  "
PieceTags:  db " PNBRQK"
HistoryText: ds 24,32
Recent:      ds 8,32
Divider:
        dup 8
        db 0,0,0,0,126,0,0,0
        edup

; Position bonuses by type, relative rank, and file. Holes use zero.
PieceSquares:
        db 60,60,60,60,60,60,60,60,0,0,0,0,0,0,0,0
        db 60,60,60,60,60,60,60,60,0,0,0,0,0,0,0,0
        db 66,68,65,67,67,65,68,66,0,0,0,0,0,0,0,0
        db 70,72,86,97,97,86,72,70,0,0,0,0,0,0,0,0
        db 74,76,90,101,101,90,76,74,0,0,0,0,0,0,0,0
        db 91,93,107,118,118,107,93,91,0,0,0,0,0,0,0,0
        db 136,138,140,142,142,140,138,136,0,0,0,0,0,0,0,0
        db 160,162,164,166,166,164,162,160,0,0,0,0,0,0,0,0
        db 47,56,65,74,74,65,56,47,0,0,0,0,0,0,0,0
        db 56,78,87,96,96,87,78,56,0,0,0,0,0,0,0,0
        db 65,87,96,105,105,96,87,65,0,0,0,0,0,0,0,0
        db 74,96,105,114,114,105,96,74,0,0,0,0,0,0,0,0
        db 74,96,105,114,114,105,96,74,0,0,0,0,0,0,0,0
        db 65,87,96,105,105,96,87,65,0,0,0,0,0,0,0,0
        db 56,78,87,96,96,87,78,56,0,0,0,0,0,0,0,0
        db 47,56,65,74,74,65,56,47,0,0,0,0,0,0,0,0
        db 60,64,68,72,72,68,64,60,0,0,0,0,0,0,0,0
        db 75,79,83,87,87,83,79,75,0,0,0,0,0,0,0,0
        db 79,83,87,91,91,87,83,79,0,0,0,0,0,0,0,0
        db 83,87,91,95,95,91,87,83,0,0,0,0,0,0,0,0
        db 83,87,91,95,95,91,87,83,0,0,0,0,0,0,0,0
        db 79,83,87,91,91,87,83,79,0,0,0,0,0,0,0,0
        db 75,79,83,87,87,83,79,75,0,0,0,0,0,0,0,0
        db 60,64,68,72,72,68,64,60,0,0,0,0,0,0,0,0
        db 60,62,64,66,66,64,62,60,0,0,0,0,0,0,0,0
        db 60,62,64,66,66,64,62,60,0,0,0,0,0,0,0,0
        db 60,62,64,66,66,64,62,60,0,0,0,0,0,0,0,0
        db 61,63,65,67,67,65,63,61,0,0,0,0,0,0,0,0
        db 62,64,66,68,68,66,64,62,0,0,0,0,0,0,0,0
        db 65,67,69,71,71,69,67,65,0,0,0,0,0,0,0,0
        db 82,84,86,88,88,86,84,82,0,0,0,0,0,0,0,0
        db 72,74,76,78,78,76,74,72,0,0,0,0,0,0,0,0
        db 60,62,64,66,66,64,62,60,0,0,0,0,0,0,0,0
        db 56,58,60,62,62,60,58,56,0,0,0,0,0,0,0,0
        db 58,60,62,64,64,62,60,58,0,0,0,0,0,0,0,0
        db 66,68,70,72,72,70,68,66,0,0,0,0,0,0,0,0
        db 66,68,70,72,72,70,68,66,0,0,0,0,0,0,0,0
        db 64,66,68,70,70,68,66,64,0,0,0,0,0,0,0,0
        db 62,64,66,68,68,66,64,62,0,0,0,0,0,0,0,0
        db 60,62,64,66,66,64,62,60,0,0,0,0,0,0,0,0
        db 105,99,102,87,87,93,108,105,0,0,0,0,0,0,0,0
        db 96,90,84,78,78,84,90,96,0,0,0,0,0,0,0,0
        db 87,81,75,69,69,75,81,87,0,0,0,0,0,0,0,0
        db 78,72,66,60,60,66,72,78,0,0,0,0,0,0,0,0
        db 69,63,57,51,51,57,63,69,0,0,0,0,0,0,0,0
        db 60,54,48,42,42,48,54,60,0,0,0,0,0,0,0,0
        db 51,45,39,33,33,39,45,51,0,0,0,0,0,0,0,0
        db 42,36,30,24,24,30,36,42,0,0,0,0,0,0,0,0
        db 60,73,86,99,99,86,73,60,0,0,0,0,0,0,0,0
        db 73,86,99,112,112,99,86,73,0,0,0,0,0,0,0,0
        db 86,99,112,125,125,112,99,86,0,0,0,0,0,0,0,0
        db 99,112,125,138,138,125,112,99,0,0,0,0,0,0,0,0
        db 99,112,125,138,138,125,112,99,0,0,0,0,0,0,0,0
        db 86,99,112,125,125,112,99,86,0,0,0,0,0,0,0,0
        db 73,86,99,112,112,99,86,73,0,0,0,0,0,0,0,0
        db 60,73,86,99,99,86,73,60,0,0,0,0,0,0,0,0
Font:
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,68,40,16,40,68,0,0,16,16,124,16,16,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,124,0,0,0,0
        db 0,0,0,0,0,24,24,0,0,0,0,0,0,0,0,0
        db 56,68,76,84,100,68,56,0,16,48,16,16,16,16,56,0
        db 120,4,4,56,64,64,124,0,120,4,4,56,4,4,120,0
        db 8,24,40,72,124,8,8,0,124,64,64,120,4,4,120,0
        db 56,64,64,120,68,68,56,0,124,4,8,16,32,32,32,0
        db 56,68,68,56,68,68,56,0,56,68,68,60,4,4,56,0
        db 0,24,24,0,24,24,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,124,0,124,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,56,68,68,124,68,68,68,0
        db 120,68,68,120,68,68,120,0,60,64,64,64,64,64,60,0
        db 120,68,68,68,68,68,120,0,124,64,64,120,64,64,124,0
        db 124,64,64,120,64,64,64,0,60,64,64,92,68,68,60,0
        db 68,68,68,124,68,68,68,0,56,16,16,16,16,16,56,0
        db 28,8,8,8,8,72,48,0,68,72,80,96,80,72,68,0
        db 64,64,64,64,64,64,124,0,68,108,84,84,68,68,68,0
        db 68,100,100,84,76,76,68,0,56,68,68,68,68,68,56,0
        db 120,68,68,120,64,64,64,0,56,68,68,68,84,72,52,0
        db 120,68,68,120,80,72,68,0,60,64,64,56,4,4,120,0
        db 124,16,16,16,16,16,16,0,68,68,68,68,68,68,56,0
        db 68,68,68,68,68,40,16,0,68,68,68,84,84,108,68,0
        db 68,68,40,16,40,68,68,0,68,68,40,16,16,16,16,0
        db 124,4,8,16,32,64,124,0
; Three rows of three Graphics II tiles per blank or piece.
Stamps:
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 60,60,126,126,0,0,0,0,0,0,0,0
        db 0,0,0,1,0,0,0,1,126,60,126,255
        db 60,60,126,255,0,0,0,128,0,0,0,128
        db 1,3,3,3,0,0,0,0,255,0,255,0
        db 0,0,0,0,128,192,192,192,0,0,0,0
        db 0,0,0,0,1,1,1,3,0,0,0,216
        db 216,254,255,159,0,0,0,0,0,0,128,128
        db 3,7,15,6,7,1,1,1,157,254,190,124
        db 249,243,255,255,192,192,192,224,224,224,224,192
        db 3,6,7,7,0,0,0,0,255,0,255,0
        db 0,0,0,0,192,96,224,224,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,24
        db 24,60,24,60,0,0,0,0,0,0,0,0
        db 0,1,1,1,0,1,0,1,120,243,231,255
        db 126,255,66,126,0,128,128,128,0,128,0,128
        db 1,6,7,7,0,0,0,0,255,0,255,0
        db 0,0,0,0,128,96,224,224,0,0,0,0
        db 0,0,0,0,7,7,7,7,0,0,0,0
        db 60,60,60,255,0,0,0,0,224,224,224,224
        db 7,3,3,1,1,1,1,1,255,0,255,255
        db 255,255,255,255,224,192,192,128,128,128,128,128
        db 3,6,7,7,0,0,0,0,255,0,255,0
        db 0,0,0,0,192,96,224,224,0,0,0,0
        db 0,0,0,0,1,1,13,12,0,0,0,24
        db 24,153,153,153,0,0,0,0,128,128,176,48
        db 4,6,3,3,1,1,1,3,219,219,255,255
        db 129,255,255,255,32,96,192,192,128,128,128,192
        db 3,6,7,7,0,0,0,0,255,0,255,0
        db 0,0,0,0,192,96,224,224,0,0,0,0
        db 0,0,0,0,0,0,1,1,0,0,0,24
        db 24,126,24,153,0,0,0,0,0,0,128,128
        db 3,7,7,3,1,1,1,1,255,255,189,219
        db 255,129,255,255,192,224,224,192,128,128,128,128
        db 1,6,7,7,0,0,0,0,255,0,255,0
        db 0,0,0,0,128,96,224,224,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,60,126,126,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,126,60,126,255
        db 60,60,126,255,0,0,0,0,0,0,0,0
        db 1,3,3,0,0,0,0,0,255,0,255,0
        db 0,0,0,0,128,192,192,0,0,0,0,0
        db 0,0,0,0,0,0,1,3,0,0,0,0
        db 216,254,255,159,0,0,0,0,0,0,0,128
        db 3,7,15,6,0,1,1,1,157,254,190,124
        db 249,243,255,255,192,192,192,224,224,224,224,192
        db 3,6,7,0,0,0,0,0,255,0,255,0
        db 0,0,0,0,192,96,224,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 24,60,24,60,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,120,243,231,255
        db 126,255,66,126,0,0,0,0,0,0,0,0
        db 1,6,7,0,0,0,0,0,255,0,255,0
        db 0,0,0,0,128,96,224,0,0,0,0,0
        db 0,0,0,0,0,7,7,7,0,0,0,0
        db 0,60,60,255,0,0,0,0,0,224,224,224
        db 7,3,0,0,0,0,0,1,255,0,255,255
        db 255,255,255,255,224,192,0,0,0,0,0,128
        db 3,6,7,0,0,0,0,0,255,0,255,0
        db 0,0,0,0,192,96,224,0,0,0,0,0
        db 0,0,0,0,0,1,13,12,0,0,0,0
        db 24,153,153,153,0,0,0,0,0,128,176,48
        db 4,6,3,3,1,1,0,0,219,219,255,255
        db 129,255,255,255,32,96,192,192,128,128,0,0
        db 3,6,7,0,0,0,0,0,255,0,255,0
        db 0,0,0,0,192,96,224,0,0,0,0,0
        db 0,0,0,0,0,0,0,1,0,0,0,0
        db 24,126,24,153,0,0,0,0,0,0,0,128
        db 3,7,7,3,1,1,0,0,255,255,189,219
        db 255,129,255,255,192,224,224,192,128,128,0,0
        db 1,6,7,0,0,0,0,0,255,0,255,0
        db 0,0,0,0,128,96,224,0,0,0,0,0
; Per byte, 0 means piece on tile, 1 is two-tone, 2 draws an edge.
StampInk:
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 2,1,1,1,0,0,0,0,0,0,0,0
        db 0,0,0,2,0,0,0,2,1,1,1,1
        db 1,1,1,1,0,0,0,2,0,0,0,2
        db 0,0,0,2,0,0,0,0,1,1,1,1
        db 0,0,0,0,0,0,0,2,0,0,0,0
        db 0,0,0,0,2,2,0,0,0,0,0,2
        db 1,1,1,1,0,0,0,0,0,0,2,0
        db 0,0,0,0,2,0,0,0,1,1,1,1
        db 1,1,1,1,0,0,0,0,0,0,0,0
        db 0,0,0,2,0,0,0,0,1,1,1,1
        db 0,0,0,0,0,0,0,2,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,2
        db 0,1,0,1,0,0,0,0,0,0,0,0
        db 0,2,2,2,0,2,0,2,1,1,1,1
        db 1,1,1,1,0,2,2,2,0,2,0,2
        db 0,0,0,2,0,0,0,0,1,1,1,1
        db 0,0,0,0,0,0,0,2,0,0,0,0
        db 0,0,0,0,2,0,0,0,0,0,0,0
        db 2,1,1,1,0,0,0,0,2,0,0,0
        db 0,0,2,2,2,2,2,0,1,1,1,1
        db 1,1,1,1,0,0,2,2,2,2,2,0
        db 0,0,0,2,0,0,0,0,1,1,1,1
        db 0,0,0,0,0,0,0,2,0,0,0,0
        db 0,0,0,0,2,0,0,0,0,0,0,2
        db 0,1,1,1,0,0,0,0,2,0,0,0
        db 0,0,0,0,0,0,2,2,1,1,1,1
        db 1,1,1,1,0,0,0,0,0,0,2,2
        db 0,0,0,2,0,0,0,0,1,1,1,1
        db 0,0,0,0,0,0,0,2,0,0,0,0
        db 0,0,0,0,0,0,2,0,0,0,0,2
        db 0,1,1,1,0,0,0,0,0,0,2,0
        db 0,0,0,0,0,0,2,2,1,1,1,1
        db 1,1,1,1,0,0,0,0,0,0,2,2
        db 0,0,0,2,0,0,0,0,1,1,1,1
        db 0,0,0,0,0,0,0,2,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,1,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,1,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,1,1,0,0
        db 1,1,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,1,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,1,1,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,1,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,1,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,1,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 1,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,1,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,1,1
        db 0,1,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,1,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0
; For each piece, a 16 x 16 cutout followed by its backing sprite.
Gliders:
        db 0,3,7,7,7,3,7,15,3,3,7,15,31,48,63,0
        db 0,192,224,224,224,192,224,240,192,192,224,240,248,12,252,0
        db 0,3,7,7,7,3,7,15,3,3,7,15,31,63,63,0
        db 0,192,224,224,224,192,224,240,192,192,224,240,248,252,252,0
        db 13,15,31,57,57,127,251,103,15,31,31,31,63,96,127,0
        db 128,224,240,248,220,236,236,206,158,62,254,252,252,6,254,0
        db 13,15,31,63,63,127,251,103,15,31,31,31,63,127,127,0
        db 128,224,240,248,252,252,252,254,254,254,254,252,252,254,254,0
        db 1,3,1,3,7,15,14,15,7,15,4,7,31,96,127,0
        db 128,192,128,192,128,48,112,240,224,240,32,224,248,6,254,0
        db 1,3,1,3,7,15,15,15,7,15,7,7,31,127,127,0
        db 128,192,128,192,224,240,240,240,224,240,224,224,248,254,254,0
        db 0,115,115,127,127,48,15,15,15,15,15,31,63,96,127,0
        db 0,206,206,254,254,12,240,240,240,240,240,248,252,6,254,0
        db 0,115,115,127,127,63,15,15,15,15,15,31,63,127,127,0
        db 0,206,206,254,254,252,240,240,240,240,240,248,252,254,254,0
        db 1,25,217,201,77,109,63,63,24,31,15,15,63,96,127,0
        db 128,152,155,147,178,182,252,252,24,248,240,240,252,6,254,0
        db 1,25,217,201,77,109,63,63,31,31,15,15,63,127,127,0
        db 128,152,155,147,178,182,252,252,248,248,240,240,252,254,254,0
        db 1,7,1,25,63,127,123,61,31,24,15,15,31,96,127,0
        db 128,224,128,152,252,254,222,188,248,24,240,240,248,6,254,0
        db 1,7,1,25,63,127,127,63,31,31,15,15,31,127,127,0
        db 128,224,128,152,252,254,254,252,248,248,240,240,248,254,254,0
Files:
        db 32,80,112,80,80,96,80,96,80,96
        db 48,64,64,64,48,96,80,80,80,96
        db 112,64,96,64,112,112,64,96,64,64
        db 48,64,80,80,48,80,80,112,80,80
Ranks:
        db 32,96,32,32,112,112,16,32,64,112
        db 112,16,32,16,112,80,80,112,16,16
        db 112,64,96,16,112,48,64,96,80,32
        db 112,16,16,32,32,32,80,32,80,32
Brand:
        db 0,0,0,7,7,24,24,24,0,0,0,249,249,1,1,1
        db 0,0,0,129,129,129,129,129,0,0,0,159,159,152,152,152
        db 0,0,0,248,248,1,1,1,0,0,0,127,127,128,128,128
        db 0,0,0,135,135,24,24,24,0,0,0,248,248,0,0,0
        db 24,24,24,24,24,24,24,7,1,1,1,1,1,1,1,249
        db 129,255,255,129,129,129,129,129,152,159,159,152,152,152,152,159
        db 1,224,224,0,0,0,0,249,128,126,126,1,1,1,1,254
        db 24,7,7,128,128,128,128,31,0,224,224,24,24,24,24,224
        db 7,0,0,0,0,0,7,0,249,0,0,0,0,0,255,0
        db 129,0,0,0,0,0,248,0,159,0,0,0,56,68,68,124
        db 249,0,0,0,56,16,16,16,254,0,0,0,0,0,31,0
        db 31,0,0,0,0,0,255,0,224,0,0,0,0,0,224,0
        db 7,0,0,0,0,0,0,0,255,0,0,0,0,0,0,0
        db 248,0,0,0,0,0,0,0,68,68,68,0,0,0,0,0
        db 16,16,56,0,0,0,0,0,31,0,0,0,0,0,0,0
        db 255,0,0,0,0,0,0,0,224,0,0,0,0,0,0,0
BrandInk:
        db 241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db 241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db 241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db 241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db 241,241,241,241,225,225,225,225,241,241,241,241,225,225,225,225
        db 241,241,241,241,225,225,225,225,241,241,241,241,225,225,225,225
        db 241,241,241,241,225,225,225,225,241,241,241,241,225,225,225,225
        db 241,241,241,241,225,225,225,225,241,241,241,241,225,225,225,225
        db 225,225,113,113,113,113,113,113,225,225,113,113,113,113,113,113
        db 225,225,113,113,113,113,113,113,225,225,113,113,113,113,113,113
        db 225,225,113,113,113,113,113,113,225,225,113,113,113,113,113,113
        db 225,225,113,113,113,113,113,113,225,225,113,113,113,113,113,113
        db 113,113,113,113,113,113,113,113,113,113,113,113,113,113,113,113
        db 113,113,113,113,113,113,113,113,113,113,113,113,113,113,113,113
        db 113,113,113,113,113,113,113,113,113,113,113,113,113,113,113,113
        db 113,113,113,113,113,113,113,113,113,113,113,113,113,113,113,113

        include "tms.asm"
        include "z180.asm"
ImageEnd:
        assert ImageEnd <= Board
        end
