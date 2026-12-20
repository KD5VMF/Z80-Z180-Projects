; =====================================================================
; VORTEX 3D   /   FigTroniX   /   SC720 + TMSEMU3   /   v1.0
; =====================================================================
; CP/M 2.2+  Z80/Z180  TMS9918A Graphics II  16K VRAM  0100h
; Open this file in TMS ASM Builder REV11. Choose Build COM+HEX.
; Uses the two standard REV11 includes at the end of this file.
;
; VORTEX      60 Hz timing         VORTEX 50     50 Hz timing
; SPACE       jump to next test    Q / ESC / ^C  warm boot to CP/M
;
; Six deterministic 128-frame camera paths. No frame cap or input wait.
; Reports the last complete pass at exit. A skip voids just that pass.
; The independent six-digit frame counter wraps after 999999.
;
; RAM 4000h..57ffh CPU bitmap in native GII order, 5800h..5a3fh flags.
; VRAM 0000h..17ffh patterns, 1800h stars, 2000h..37ffh colours,
;      3800h..3affh names, 3b80h..3bffh sprite attributes.
; The VDP status port is polled between short batches. The timing
; assumes this program is the sole reader of VDP status. Use a separate
; CP/M console. No RTC, ROM-specific system calls or Z180 overclocking.
; =====================================================================

        org     100h
Canvas:         equ 4000h
FlagsMap:       equ 5800h
FirstRow:       equ 3
Rows:           equ 18
TestCount:      equ 6
FramesPerTest:  equ 128
FrameField:     equ 1600h+25*8
SpeedField:     equ 0100h+23*8
SceneField:     equ 1600h+1*8

Start:
        ld      (OldSP),sp
        ld      sp,StackTop
        ld      hl,(6)                  ; CP/M BDOS base = top of TPA
        ld      de,FlagsMap+Rows*32
        or      a
        sbc     hl,de
        jp      c,TooSmall
        call    ParseTail
        ld      de,Banner
        call    strout
        call    crlf
        call    z180detect
        ld      e,0
        jr      nz,TimingSet
        call    z180getclk
TimingSet:
        call    TmsSetWait
        call    TmsProbe
        jp      z,NoVideo
        call    TmsBitmap
        ld      a,TmsBlack
        call    TmsBackground
        ld      hl,Canvas+FirstRow*256
        ld      de,Canvas+FirstRow*256+1
        ld      bc,FlagsMap+Rows*32-(Canvas+FirstRow*256)-1
        ld      (hl),0
        ldir
        call    InstallHud
        call    InstallStars
        xor     a
StartPass:
        ld      (Skipped),a
        ld      (Scene),a
StartScene:
        call    SetupScene
        ld      hl,0
        ld      (SceneTicks),hl
        ld      (WindowTicks),hl
        ld      (WinFrames),hl
        xor     a
        ld      (Phase),a
        call    TmsRegIn                ; drop setup time and reset latch
Frame:
        call    Tick
        call    FlyStars
        call    Tick
        call    DrawScene
        call    Flush
        call    CountFrame
        call    Meter
        call    Tick
        call    UpdateRate
        call    keypress                ; nonblocking BDOS 6
        ld      (LastKey),a
        ld      hl,Phase
        inc     (hl)
        jp      m,CompleteScene         ; 127 -> 128
        call    CheckQuit
        cp      ' '
        jp      nz,Frame
        ld      a,1
        ld      (Skipped),a
        jr      Advance
CompleteScene:
        call    Tick
        ld      a,(Scene)
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,Times
        add     hl,de
        ld      de,(SceneTicks)
        ld      a,d
        or      e
        jr      nz,HaveSample
        ld      a,1                    ; discard untimed passes
        ld      (Skipped),a
HaveSample:
        ld      (hl),e
        inc     hl
        ld      (hl),d
Advance:
        ld      hl,Scene
        inc     (hl)
        ld      a,(hl)
        cp      TestCount
        jr      nc,EndOfPass
        call    CheckQuit
        jp      StartScene
EndOfPass:
        ld      a,(Skipped)
        or      a
        jr      nz,Restart
        ld      hl,Times
        ld      de,LastPass             ; most recent complete pass
        ld      bc,2*TestCount
        ldir
        ld      a,1
        ld      (HasScore),a
Restart:
        call    CheckQuit
        ld      a,(Theme)
        add     a,16
        and     30h
        ld      (Theme),a
        xor     a
        jp      StartPass

; Check after scoring so quitting on exactly frame 768 keeps the pass.
CheckQuit:
        ld      a,(LastKey)
        cp      27
        jp      z,Finish
        cp      3
        jp      z,Finish
        cp      'Q'
        jp      z,Finish
        cp      'q'
        jp      z,Finish
        ret

ParseTail:
        ld      a,(80h)
        or      a
        ret     z
        ld      b,a
        ld      hl,81h
TailLoop:
        ld      a,(hl)
        inc     hl
        cp      ' '
        jr      nz,TailRate
        djnz    TailLoop
        ret
TailRate:
        cp      '5'
        ret     nz
        ld      a,(hl)
        cp      '0'
        ret     nz
        ld      a,50
        ld      (Hz),a
        ld      a,'5'
        ld      (HzText),a
        ld      hl,500
        ld      (Units),hl
        ret

NoVideo:
        ld      de,NoVideoText
        jp      SayExit
TooSmall:
        ld      de,TpaText
        jp      SayExit
Finish:
        ld      a,Tms16k
        ld      e,TmsCtrl1Reg
        call    TmsSetReg               ; display off, no VDP interrupt
        ld      de,EndText
        call    strout
        ld      de,Digits
        call    strout
        call    crlf
        ld      a,(HasScore)
        or      a
        ld      de,Partial
        jp      z,SayExit
        ld      de,Report
        call    strout
        xor     a
        ld      (Scene),a
        ld      hl,0
        ld      (SumTicks),hl
ReportNext:
        call    ScenePtr
        inc     hl
        inc     hl
        ex      de,hl
        call    strout
        ld      a,(Scene)
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,LastPass
        add     hl,de
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        ld      hl,(SumTicks)
        add     hl,bc
        ld      (SumTicks),hl
        ld      de,FramesPerTest
        call    SayRate
        ld      hl,Scene
        inc     (hl)
        ld      a,(hl)
        cp      TestCount
        jr      c,ReportNext
        ld      de,Overall
        call    strout
        ld      bc,(SumTicks)
        ld      de,FramesPerTest*TestCount
        call    SayRate
        jr      Exit
SayRate:
        call    FormatRate
        ld      de,Rate
        call    strout
        ld      de,FpsTail
        jp      strout
SayExit:
        call    strout
Exit:
        ld      sp,(OldSP)
        rst     0

; CP/M console. No BIOS vector or UART assumptions.
strout:
        ld      c,9
        jp      5
crlf:
        ld      de,Newline
        jp      strout
keypress:
        ld      c,6
        ld      e,0ffh
        jp      5

; TMS9918 status bit 7 latches one field until read, even with IRQs off.
; Never spin waiting for it. A missing tick cannot trap the user.
; Preserves BC, DE, HL, IX, IY. Destroys AF.
Tick:
        call    TmsRegIn
        ret     p
        push    hl
        ld      hl,(WindowTicks)
        inc     hl
        ld      (WindowTicks),hl
        ld      hl,(SceneTicks)
        inc     hl
        ld      (SceneTicks),hl
        pop     hl
        ret

UpdateRate:
        ld      hl,(WinFrames)
        inc     hl
        ld      (WinFrames),hl
        ld      bc,(WindowTicks)
        ld      a,(Hz)
        cp      c
        jr      c,ShowRate
        jr      z,ShowRate
        ld      a,b
        or      a
        ret     z
ShowRate:
        ex      de,hl
        call    FormatRate
        ld      hl,0
        ld      (WindowTicks),hl
        ld      (WinFrames),hl
        ld      hl,Rate
        ld      de,SpeedField
        jp      TextOut

; DE frames / BC fields, rounded to nearest 0.1 FPS. Carry an integer
; remainder across frames to avoid overflowing a 16-bit numerator.
FormatRate:
        ld      a,b
        or      c
        jr      nz,HaveTicks
        ld      hl,Waiting
        ld      de,Rate
        ld      bc,4
        ldir
        ret
HaveTicks:
        ld      h,b
        ld      l,c
        srl     h
        rr      l                      ; start with half a field
        ld      ix,0
RateFrame:
        push    de
        ld      de,(Units)
        add     hl,de
        pop     de
RateDiv:
        or      a
        sbc     hl,bc
        jr      c,RateRem
        inc     ix
        jr      RateDiv
RateRem:
        add     hl,bc
        dec     de
        ld      a,d
        or      e
        jr      nz,RateFrame
        push    ix
        pop     hl
        ld      de,1000
        or      a
        sbc     hl,de
        jr      c,RateOk
        ld      hl,999
        jr      RateDigits
RateOk:
        add     hl,de
RateDigits:
        ld      de,100
        call    RateDigit
        ld      (Rate),a
        ld      de,10
        call    RateDigit
        ld      (Rate+1),a
        ld      a,l
        add     a,'0'
        ld      (Rate+3),a
        ret
RateDigit:
        ld      a,'0'-1
RateSub:
        inc     a
        or      a
        sbc     hl,de
        jr      nc,RateSub
        add     hl,de
        ret

; --- Screen furniture. One 8x8 glyph per cell. '$' terminates strings.
InstallHud:
        ld      de,2000h
        ld      bc,0200h
        ld      a,0f1h
        call    TmsFill
        ld      de,3500h
        ld      bc,0300h
        ld      a,071h
        call    TmsFill
        ld      hl,Logo
        ld      de,8
        ld      bc,LogoHalf-Logo
        call    TmsWrite
        ld      hl,LogoHalf
        ld      de,0108h
        ld      bc,LogoEnd-LogoHalf
        call    TmsWrite
        ld      hl,LogoInks
        ld      de,2008h
        ld      bc,InkHalf-LogoInks
        call    TmsWrite
        ld      hl,InkHalf
        ld      de,2108h
        ld      bc,InkEnd-InkHalf
        call    TmsWrite
        ld      hl,Stripe
        ld      de,0200h
        ld      bc,256
        call    TmsWrite
        ld      hl,StripeColors
        ld      de,2200h
        ld      bc,256
        call    TmsWrite
        ld      hl,HzText
        ld      de,0100h+17*8
        call    TextOut
        ld      hl,FpsLabel
        ld      de,SpeedField+5*8
        call    TextOut
        ld      hl,Digits
        ld      de,FrameField
        call    TextOut
        ld      hl,FrameLabel
        ld      de,FrameField-4*8
        call    TextOut
        ld      hl,HudInks
        ld      de,2100h+17*8
        ld      bc,14*8
        call    TmsWrite
        ld      hl,BottomInks
        ld      de,3600h
        ld      bc,256
        jp      TmsWrite

; HL text, DE VRAM pattern address
TextOut:
        call    TmsWriteAddr
TextLoop:
        ld      a,(hl)
        cp      '$'
        ret     z
        push    hl
        sub     32
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,Font
        add     hl,de
        ld      b,8
GlyphLoop:
        ld      a,(hl)
        call    TmsRamOut
        inc     hl
        djnz    GlyphLoop
        pop     hl
        inc     hl
        jr      TextLoop

; Update just the changed suffix, including the 999999 -> 000000 case.
CountFrame:
        ld      hl,Digits+5
        ld      de,FrameField+5*8
        ld      b,6
CountCarry:
        inc     (hl)
        ld      a,(hl)
        cp      '9'+1
        jp      c,TextOut
        ld      (hl),'0'
        dec     hl
        ld      a,e
        sub     8
        ld      e,a
        djnz    CountCarry
        inc     hl
        ld      de,FrameField
        jp      TextOut

; Fill a 256-pixel long track from left to right in 128 frames.
Meter:
        ld      a,(Phase)
        ld      c,a
        and     7ch
        add     a,a
        add     a,3
        ld      e,a
        ld      d,15h
        call    TmsWriteAddr
        ld      a,c
        and     3
        ld      e,a
        ld      d,0
        ld      hl,MeterBits
        add     hl,de
        ld      a,(hl)
        call    TmsRamOut
        ld      a,(hl)
        jp      TmsRamOut

ScenePtr:
        ld      a,(Scene)
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,Tests
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ret
SetupScene:
        call    ScenePtr
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      (SceneJump+1),de
        push    hl
        ld      de,SceneField
        call    TextOut
        pop     hl
        ld      de,20                  ; 19 chars and '$'
        add     hl,de
        ld      de,2300h
        ld      b,Rows
SetBand:
        push    bc
        push    de
        ld      a,(Theme)
        add     a,(hl)
        inc     hl
        push    hl
        ld      l,a
        ld      h,0
        ld      bc,Palettes
        add     hl,bc
        ld      a,(hl)
        pop     hl
        rlca
        rlca
        rlca
        rlca
        or      1
        ld      bc,100h
        call    TmsFill
        pop     de
        inc     d
        pop     bc
        djnz    SetBand
        ld      de,1500h
        ld      bc,100h
        xor     a
        call    TmsFill
        ld      hl,Waiting
        ld      de,SpeedField
        jp      TextOut
DrawScene:
        ld      a,(Phase)
        add     a,a                     ; 0..254: one turn per test
        ld      (Angle),a
SceneJump:
        jp      0

; 28 stars on 14 tracks, never more than four sprites on one scanline.
InstallStars:
        ld      de,(TmsSpritePatternAddr)
        ld      hl,StarPatterns
        ld      bc,StarEnd-StarPatterns
        jp      TmsWrite
FlyStars:
        ld      hl,Stars+1
        ld      de,4
        ld      b,14
StarMove:
        dec     (hl)
        add     hl,de
        ld      a,(hl)
        sub     3
        ld      (hl),a
        add     hl,de
        djnz    StarMove
        ld      de,(TmsSpriteAttrAddr)
        ld      hl,Stars
        ld      bc,StarsEnd-Stars
        jp      TmsWrite

; Send a tile if the previous or new frame had any pixels in it.
; Upload and clear in one pass. No full-screen erase between frames.
Flush:
        ld      hl,Canvas+FirstRow*256
        ld      de,FlagsMap
        ld      b,0
Tile:
        ld      a,(hl)
        rept    7
        inc     l
        or      (hl)
        endr
        ld      c,a
        ld      a,(de)
        or      c
        ld      a,c
        ld      (de),a
        jr      z,EmptyTile
        ld      a,l
        xor     7
        ld      l,a
        push    de
        ld      d,h
        ld      e,l
        call    TmsWriteAddr            ; masks off Canvas bit 14
        rept    8
        ld      a,(hl)
        call    TmsRamOut
        ld      (hl),b
        inc     l
        endr
        pop     de
        jr      TileNext
EmptyTile:
        inc     l
TileNext:
        inc     de
        ld      a,l
        and     3fh
        jp      nz,Tile
        call    Tick                    ; once per eight cells
        ld      a,l
        or      a
        jp      nz,Tile
        inc     h
        ld      a,h
        cp      (Canvas >> 8)+FirstRow+Rows
        jp      c,Tile
        ret

; --- Integer line rasterizer. H,L = x0,y0, D,E = x1,y1.
; Endpoints are in the view. Sort on x once. The pointer advances
; within a GII 8x8 cell, crossing a 256-byte page at each tile row.
; Major length B (count) and E (constant), minor length C, mask D.
; The error stays in A' across pixel writes. No VRAM reads.

        macro   StepRight
        rrc     d
        jr      nc,.stay
        ld      a,l
        add     a,8
        ld      l,a
.stay:
        endm
        macro   StepDown
        inc     l
        ld      a,l
        and     7
        jr      nz,.stay
        ld      a,l
        sub     8
        ld      l,a
        inc     h
.stay:
        endm
        macro   StepUp
        ld      a,l
        and     7
        jr      nz,.stay
        ld      a,l
        add     a,8
        ld      l,a
        dec     h
.stay:
        dec     l
        endm
        macro   RasterLoop ystep
        ld      a,b
        cp      c
        jr      c,.steep
        or      a
        jp      z,EndPixel
        ld      e,b
        srl     a
.flat:
        ex      af,af'
        ld      a,d
        or      (hl)
        ld      (hl),a
        StepRight
        ex      af,af'
        sub     c
        jr      nc,.noY
        add     a,e
        ex      af,af'
        ystep
        ex      af,af'
.noY:
        djnz    .flat
        jp      EndPixel
.steep:
        ld      a,c
        ld      c,b
        ld      b,a
        ld      e,a
        srl     a
.vert:
        ex      af,af'
        ld      a,d
        or      (hl)
        ld      (hl),a
        ystep
        ex      af,af'
        sub     c
        jr      nc,.noX
        add     a,e
        ex      af,af'
        StepRight
        ex      af,af'
.noX:
        djnz    .vert
        jp      EndPixel
        endm
Line:
        ld      a,d
        sub     h
        jr      nc,Sorted
        ex      de,hl
        neg
Sorted:
        ld      b,a
        ld      a,e
        sub     l
        push    af
        jr      nc,AbsY
        neg
AbsY:
        ld      c,a
        ld      a,h
        and     7
        add     a,low Masks
        ld      e,a
        ld      d,high Masks
        ld      a,(de)
        ld      d,a
        ld      a,h
        and     0f8h
        ld      e,a
        ld      a,l
        rrca
        rrca
        rrca
        and     1fh
        add     a,high Canvas
        ld      h,a
        ld      a,l
        and     7
        or      e
        ld      l,a
        pop     af
        jp      c,LineUp
LineDown:
        RasterLoop StepDown
LineUp:
        RasterLoop StepUp
EndPixel:
        ld      a,d
        or      (hl)
        ld      (hl),a
        ret
        align   8,0
Masks:  db      128,64,32,16,8,4,2,1

; --- Signed fixed point. One turn = 256, unit length = 64.
Sin:
        ld      l,a
        ld      h,high Sine
        ld      a,(hl)
        ret
Cos:
        add     a,64
        jr      Sin
SinHalf:
        call    Sin
        sra     a
        ret
SinQ:
        call    SinHalf
        sra     a
        ret
Sin8:
        call    SinQ
        sra     a
        ret

; A * C / 64 with symmetric rounding. Inputs -127..127, result in
; -127..127. Keeps C. Uses the same instructions on Z80 and Z180.
Mul:
        ld      b,a
        xor     c
        push    af
        ld      a,b
        or      a
        jp      p,PosA
        neg
PosA:
        ld      h,a
        ld      l,0
        ld      a,c
        or      a
        jp      p,PosC
        neg
PosC:
        ld      e,a
        ld      d,0
        rept    8
        add     hl,hl
        jr      nc,$+3
        add     hl,de
        endr
        ld      de,32
        add     hl,de
        add     hl,hl
        add     hl,hl
        pop     af
        ld      a,h
        ret     p
        neg
        ret

; Set up six sine/cosine coefficients once for the whole mesh.
; A yaw (XZ), B pitch (YZ), C bank (XY).
Angles:
        ld      de,Coeffs
        call    Pair
        ld      a,b
        call    Pair
        ld      a,c
Pair:
        call    Sin
        ld      (de),a
        inc     de
        ld      a,l
        call    Cos
        ld      (de),a
        inc     de
        ret

; Rotate the signed pair (D,E). HL walks sin,cos coefficient pairs.
Twist:
        ld      a,d
        ld      (Uval),a
        ld      a,e
        ld      (Vval),a
        ld      a,(hl)
        ld      (SinVal),a
        inc     hl
        ld      c,(hl)
        inc     hl
        push    hl
        ld      a,(Uval)
        call    Mul
        ld      (Ucos),a
        ld      a,(Vval)
        call    Mul
        ld      (Vcos),a
        ld      a,(SinVal)
        ld      c,a
        ld      a,(Vval)
        call    Mul
        ld      b,a
        ld      a,(Ucos)
        sub     b
        ld      (NextU),a
        ld      a,(Uval)
        call    Mul
        ld      b,a
        ld      a,(Vcos)
        add     a,b
        ld      e,a
        ld      a,(NextU)
        ld      d,a
        pop     hl
        ret

; Mesh format: count, XYZ triplets, then pairs of vertex numbers, FF.
; Project the whole mesh into Points (Y,X) and reuse shared vertices.
Mesh:
        ld      b,(hl)
        inc     hl
        push    hl
        pop     ix
        ld      iy,Points
Vertex:
        push    bc
        ld      d,(ix+0)
        ld      e,(ix+2)
        ld      hl,Coeffs
        call    Twist
        ld      a,d
        ld      (VX),a
        ld      d,(ix+1)
        call    Twist
        ld      a,e
        ld      (VZ),a
        ld      e,d
        ld      a,(VX)
        ld      d,a
        call    Twist
        ld      a,(VZ)
        ld      b,a
        ld      a,(Distance)
        add     a,b
        call    Project
        inc     ix
        inc     ix
        inc     ix
        call    Tick
        pop     bc
        djnz    Vertex
        push    ix
        pop     hl
        jp      Edges

; Perspective x = cx + x*128/z, y = cy + y*128/z.
; Use an indexed reciprocal. A = positive camera Z, D,E = X,Y.
; IY is advanced by one projected point. Clamp to protect the HUD.
Project:
        ld      l,a
        ld      h,high Scales
        ld      c,(hl)
ProjectC:
        ld      a,e
        ld      (VY),a
        ld      a,d
        call    Mul
        ld      b,a
        ld      a,(CenterX)
        add     a,b
        ld      (iy+1),a
        ld      a,(VY)
        call    Mul
        ld      b,a
        ld      a,(CenterY)
        add     a,b
        cp      24
        jr      nc,CheckBottom
        ld      a,24
CheckBottom:
        cp      168
        jr      c,StoreY
        ld      a,167
StoreY:
        ld      (iy+0),a
        inc     iy
        inc     iy
        ret

Edges:
        call    Tick
        ld      a,(hl)
        cp      255
        ret     z
        inc     hl
        ld      b,(hl)
        inc     hl
        push    hl
        add     a,a
        ld      l,a
        ld      h,high Points
        ld      e,(hl)
        inc     l
        ld      d,(hl)
        ld      a,b
        add     a,a
        ld      l,a
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a
        call    Line
        pop     hl
        jr      Edges

Origin:
        ld      hl,6080h               ; screen centre at (128,96)
        ld      (CenterX),hl
        ret

; =====================================================================
; Flight paths. Phase is 0..127. Angle is twice Phase.
; All perspective division, rotation and line work happens on the CPU.
; =====================================================================

; 01   A swept-wing interceptor. Orbit, roll and dolly.
Fighter:
        ld      a,(Phase)
        and     3
        add     a,a
        add     a,a
        sub     59                      ; twin engine plumes, -59..-47
        ld      (Jet+1+20*3),a
        ld      (Jet+1+21*3),a
        call    Origin
        ld      a,(Angle)
        call    SinHalf
        add     a,128
        ld      (CenterX),a
        ld      a,(Angle)
        add     a,a
        call    Sin8
        sra     a
        add     a,96
        ld      (CenterY),a
        ld      a,(Angle)
        sub     34
        call    SinQ
        add     a,137
        ld      (Distance),a
        ld      a,(Angle)
        add     a,a
        add     a,58
        call    SinHalf
        add     a,21
        ld      b,a
        ld      a,(Angle)
        sub     14
        call    SinQ
        sub     6
        ld      c,a
        ld      a,(Angle)
        sub     9
        call    Angles
        ld      hl,Jet
        jp      Mesh

; 02   Seven rotating octagonal sections sample an exponential depth
; ramp. X and Y radii diverge to fill the wide viewport. The vanishing
; point moves most for the distant rings.
Tunnel:
        xor     a
        ld      (Slice),a
        ld      iy,Points
TunnelRing:
        ld      a,(Slice)
        ld      e,a
        ld      d,0
        ld      hl,Radius
        add     hl,de
        ld      a,(hl)
        ld      (RadiusY),a
        srl     a
        srl     a
        ld      b,a
        ld      a,(hl)
        sub     b
        add     a,(hl)
        ld      (RadiusX),a
        ld      a,(Slice)
        ld      c,a
        ld      a,(Angle)
        add     a,c
        call    SinHalf
        call    Mul
        add     a,128
        ld      (CenterX),a
        ld      a,(Angle)
        add     a,a
        sub     c
        call    SinQ
        call    Mul
        add     a,96
        ld      (CenterY),a
        ld      a,(Phase)
        add     a,c
        ld      (Theta),a
        ld      b,8
TunnelCorner:
        push    bc
        ld      a,(RadiusX)
        ld      c,a
        ld      a,(Theta)
        call    Cos
        call    Mul
        ld      b,a
        ld      a,(CenterX)
        add     a,b
        ld      (iy+1),a
        ld      a,(RadiusY)
        ld      c,a
        ld      a,(Theta)
        call    Sin
        call    Mul
        ld      b,a
        ld      a,(CenterY)
        add     a,b
        ld      (iy+0),a
        inc     iy
        inc     iy
        ld      hl,Theta
        ld      a,(hl)
        add     a,32
        ld      (hl),a
        pop     bc
        djnz    TunnelCorner
        call    Tick
        call    NextSlice
        cp      97
        jp      c,TunnelRing
        ld      hl,TunnelLines
        jp      Edges

; Near rim remains fixed. The next six sections run through it.
NextSlice:
        ld      a,(Slice)
        or      a
        jr      nz,MoreDepth
        ld      a,(Phase)
        cpl
        and     15
        inc     a
        jr      GotDepth
MoreDepth:
        add     a,16
GotDepth:
        ld      (Slice),a
        ret

; 03   Two cubes, opposite camera paths and independent spin axes.
Binary:
        ld      a,(Angle)
        call    Satellite
        ld      a,(Angle)
        add     a,128
Satellite:
        ld      (Orbit),a
        call    Cos
        add     a,128
        ld      (CenterX),a
        ld      a,(Orbit)
        call    SinHalf
        ld      b,a
        sra     a
        sra     a
        ld      c,a
        ld      a,b
        sub     c
        add     a,96
        ld      (CenterY),a
        ld      a,(Orbit)
        call    SinQ
        add     a,133
        ld      (Distance),a
        ld      a,(Orbit)
        call    SinHalf
        add     a,18
        ld      b,a
        ld      a,(Orbit)
        neg
        ld      c,a
        ld      a,(Angle)
        add     a,a
        add     a,b
        call    Angles
        ld      hl,Cube
        jp      Mesh

; 04   A striped sun above a procedural valley. Log-spaced Z rows
; advance towards the camera. The centre two lanes stay flat and
; the outer slopes use two waves sampled in world space.
Ridge:
        ld      hl,Sun
        ld      de,Canvas+0400h+104
        ld      b,6
SunCopy:
        push    bc
        push    de
        ld      bc,48
        ldir
        pop     de
        inc     d
        pop     bc
        djnz    SunCopy
        ld      hl,Skyline
        ld      de,Points
        ld      bc,SkyEnd-Skyline
        ldir
        ld      hl,SkyLines
        call    Edges
        ld      iy,Points
        xor     a
        ld      (Slice),a
RidgeRow:
        ld      a,(Slice)
        ld      e,a
        ld      d,0
        ld      hl,GroundScale
        add     hl,de
        ld      c,(hl)
        ld      a,c
        ld      (GroundK),a
        ld      a,(Slice)
        add     a,a
        ld      b,a
        ld      a,(Angle)
        add     a,b
        call    Sin8
        add     a,128
        ld      (CenterX),a
        ld      a,(Phase)
        ld      b,a
        ld      a,(Slice)
        add     a,b
        add     a,a
        add     a,a
        ld      (Wave),a
        ld      ix,Hills
        ld      b,11
RidgePoint:
        push    bc
        ld      a,(GroundK)
        ld      c,a
        ld      a,(ix+0)
        call    Mul
        ld      b,a
        ld      a,(CenterX)
        add     a,b
        ld      (iy+1),a
        ld      a,(ix+1)
        or      a
        jr      z,FlatLand
        ld      a,(Wave)
        add     a,(ix+2)
        call    SinQ
        ld      b,a
        ld      a,(Wave)
        add     a,a
        sub     (ix+2)
        call    Sin8
        add     a,b
        add     a,(ix+1)
FlatLand:
        ld      b,a
        ld      a,78
        sub     b
        call    Mul
        add     a,82
        ld      (iy+0),a
        inc     iy
        inc     iy
        inc     ix
        inc     ix
        inc     ix
        call    Tick
        pop     bc
        djnz    RidgePoint
        call    NextSlice
        cp      97
        jp      c,RidgeRow
        ld      hl,RidgeLines
        jp      Edges

; 05   A gimballed gyroscope. Three independent local frames.
Gyro:
        call    Origin
        ld      a,(Angle)
        call    SinQ
        add     a,148
        ld      (Distance),a
        ld      a,(Angle)
        ld      c,a
        add     a,a
        ld      b,a
        ld      a,17
        call    Angles
        ld      hl,Outer
        call    Mesh
        ld      a,(Angle)
        neg
        ld      b,a
        ld      c,a
        add     a,a
        add     a,37
        call    Angles
        ld      hl,Inner
        call    Mesh
        ld      a,(Angle)
        add     a,a
        ld      b,a
        add     a,a
        ld      c,a
        sub     b
        add     a,23
        call    Angles
        ld      hl,Crystal
        jp      Mesh

; 06   Double helix with perspective foreshortening and a travelling
; bend. The second strand is 180 degrees out of phase with the first.
Helix:
        ld      a,128
        ld      (CenterX),a
        ld      a,(Angle)
        add     a,a
        ld      (Theta),a
        ld      a,-100
        ld      (Along),a
        ld      iy,Points
        ld      b,21
HelixPair:
        push    bc
        ld      a,(Along)
        ld      c,a
        ld      a,(Angle)
        add     a,c
        call    SinQ
        add     a,96
        ld      (CenterY),a
        ld      a,(Theta)
        call    Strand
        ld      a,(Theta)
        add     a,128
        call    Strand
        call    Tick
        ld      a,(Theta)
        add     a,22
        ld      (Theta),a
        ld      a,(Along)
        add     a,10
        ld      (Along),a
        pop     bc
        djnz    HelixPair
        ld      hl,HelixLines
        jp      Edges
Strand:
        push    af
        ld      c,48
        call    Sin
        call    Mul
        ld      (HelixY),a
        pop     af
        call    Cos
        ld      c,19
        call    Mul
        add     a,139
        ld      b,a
        ld      a,(Along)
        ld      d,a
        ld      a,(HelixY)
        ld      e,a
        ld      a,b
        jp      Project

; --- Text, score and local state
Banner: db      13,10,'FigTroniX  VORTEX 3D  1.0   /   TMSEMU3',13,10
        db      'SPACE next scene    Q or ESC stop and report',13,10
        db      'Timing: '
HzText: db      '60HZ$'
NoVideoText:
        db      13,10,'No TMS9918A field signal detected.',13,10,'$'
TpaText:db      13,10,'This program needs free memory through 5A3Fh.',13,10,'$'
EndText:db      13,10,13,10,'VORTEX 3D stopped. Frame counter: $'
Report: db      'Last complete pass    FPS',13,10,'$'
Overall:db      'ALL  768 FRAMES    $'
Partial:db      'No full pass yet. Let all six tests run without skipping.',13,10,'$'
FpsTail:db      ' FPS',13,10,'$'
Newline:db      13,10,'$'
Rate:   db      '--.-$'
Waiting:db      '--.-$'
Digits: db      '000000$'
FpsLabel:db     'FPS$'
FrameLabel:db   'FRM$'
MeterBits: db   0c0h,0f0h,0fch,0ffh

OldSP:  dw      0
Scene:  db      0
Phase:  db      0
Angle:  db      0
Hz:     db      60
Units:  dw      600
SceneTicks: dw  0
WindowTicks: dw 0
WinFrames: dw   0
LastKey:db      0
Theme:  db      0
Skipped:db      0
HasScore:db     0
Times:  ds      TestCount*2,0
LastPass: ds    TestCount*2,0
SumTicks: dw    0
CenterX:db      128
CenterY:db      96
Distance:db     144
VX:     db      0
VY:     db      0
VZ:     db      0
Coeffs: ds      6,0
Uval:   db      0
Vval:   db      0
Ucos:   db      0
Vcos:   db      0
SinVal: db      0
NextU:  db      0
Slice:  db      0
RadiusX:db      0
RadiusY:db      0
Theta:  db      0
Orbit:  db      0
GroundK:db      0
Wave:   db      0
Along:  db      0
HelixY: db      0

; Mesh and palette directory. Each colour is the ink of one
; eight-pixel band. The background is black in all six tests.
; Rotate the spectrum on every pass. Identical work, different inks.
Palettes:
        db      0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
        db      0,1,2,7,12,2,4,3,5,7,13,9,6,11,14,15
        db      0,1,3,11,6,9,12,11,2,3,7,5,4,7,14,15
        db      0,1,5,9,4,13,6,9,8,10,11,7,12,5,14,15
Tests:  dw      T0,T1,T2,T3,T4,T5
T0:     dw      Fighter
        db      '01  STARFIGHTER    $'
        db      13,5,5,7,7,7,15,15,15,15,7,7,5,5,13,13,9,9
T1:     dw      Tunnel
        db      '02  WARP TUNNEL    $'
        db      13,13,9,11,15,7,7,5,5,5,5,7,7,15,11,9,13,13
T2:     dw      Binary
        db      '03  TWIN CUBES     $'
        db      5,7,7,7,15,15,15,7,7,3,3,11,11,11,10,10,9,9
T3:     dw      Ridge
        db      '04  SOLAR RIDGE    $'
        db      11,11,11,10,9,9,13,13,13,13,5,5,7,7,7,15,15,15
T4:     dw      Gyro
        db      '05  GYROSCOPE      $'
        db      6,8,9,9,10,11,11,15,15,15,15,11,11,10,9,9,8,6
T5:     dw      Helix
        db      '06  DOUBLE HELIX   $'
        db      4,5,5,7,7,15,15,3,3,3,3,15,15,7,7,5,5,4

; x, mean height, phase bias
Hills:  db      -117,66,25,  -94,48,71,  -71,57,135,  -48,27,221
        db      -24,0,0,  0,0,0,  24,0,0
        db      48,30,143,  71,52,22,  94,43,201,  117,67,89

StarPatterns:
        db      0,0,0,10h,0,0,0,0
        db      0,0,0,38h,0,0,0,0
        db      0,0,10h,38h,10h,0,0,0
        db      0,0,0,7eh,0,0,0,0
StarEnd:

; --- Coordinates and indexed edge lists. Starfighter axes are
; X nose, Y down, Z starboard. Signed bytes, model units.
Jet:
        db      22
        db      61,1,0,19,-4,0,-6,-14,0,-20,-5,0
        db      -36,0,0,-13,7,0,14,0,-8,-30,0,-11
        db      -35,3,-48,-22,2,-48,-32,-25,-11,-4,0,-11
        db      -42,0,-9,14,0,8,-30,0,11,-35,3,48
        db      -22,2,48,-32,-25,11,-4,0,11,-42,0,9
        db      -56,0,-10,-56,0,10
JetEdges:
        db      0,1,1,2,2,3,3,4,4,5,5,0,0,6,6,9
        db      9,8,8,7,7,12,12,4,1,6,6,5,5,7,7,3
        db      3,11,11,10,10,7,2,11,11,9,6,11,11,7,12,10
        db      0,13,13,16,16,15,15,14,14,19,19,4,1,13,13,5
        db      5,14,14,3,3,18,18,17,17,14,2,18,18,16,13,18
        db      18,14,19,17,12,20,20,7,19,21,21,14,255
TunnelLines:
        db      0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,0
        db      8,9,9,10,10,11,11,12,12,13,13,14,14,15,15,8
        db      8,0,9,1,10,2,11,3,12,4,13,5,14,6,15,7
        db      16,17,17,18,18,19,19,20,20,21,21,22,22,23,23,16
        db      16,8,17,9,18,10,19,11,20,12,21,13,22,14,23,15
        db      24,25,25,26,26,27,27,28,28,29,29,30,30,31,31,24
        db      24,16,25,17,26,18,27,19,28,20,29,21,30,22,31,23
        db      32,33,33,34,34,35,35,36,36,37,37,38,38,39,39,32
        db      32,24,33,25,34,26,35,27,36,28,37,29,38,30,39,31
        db      40,41,41,42,42,43,43,44,44,45,45,46,46,47,47,40
        db      40,32,41,33,42,34,43,35,44,36,45,37,46,38,47,39
        db      48,49,49,50,50,51,51,52,52,53,53,54,54,55,55,48
        db      48,40,49,41,50,42,51,43,52,44,53,45,54,46,55,47
        db      255
Cube:
        db      16
        db      -21,-21,-21,21,-21,-21,21,21,-21,-21,21,-21
        db      -21,-21,21,21,-21,21,21,21,21,-21,21,21
        db      0,-13,-21,13,0,-21,0,13,-21,-13,0,-21
        db      0,-13,21,13,0,21,0,13,21,-13,0,21
CubeEdges:
        db      0,1,1,2,2,3,3,0,4,5,5,6,6,7,7,4
        db      0,4,1,5,2,6,3,7,8,9,9,10,10,11,11,8
        db      12,13,13,14,14,15,15,12,255
RidgeLines:
        db      0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8
        db      8,9,9,10,11,12,12,13,13,14,14,15,15,16,16,17
        db      17,18,18,19,19,20,20,21,11,0,12,1,13,2,14,3
        db      15,4,16,5,17,6,18,7,19,8,20,9,21,10,22,23
        db      23,24,24,25,25,26,26,27,27,28,28,29,29,30,30,31
        db      31,32,22,11,23,12,24,13,25,14,26,15,27,16,28,17
        db      29,18,30,19,31,20,32,21,33,34,34,35,35,36,36,37
        db      37,38,38,39,39,40,40,41,41,42,42,43,33,22,34,23
        db      35,24,36,25,37,26,38,27,39,28,40,29,41,30,42,31
        db      43,32,44,45,45,46,46,47,47,48,48,49,49,50,50,51
        db      51,52,52,53,53,54,44,33,45,34,46,35,47,36,48,37
        db      49,38,50,39,51,40,52,41,53,42,54,43,55,56,56,57
        db      57,58,58,59,59,60,60,61,61,62,62,63,63,64,64,65
        db      55,44,56,45,57,46,58,47,59,48,60,49,61,50,62,51
        db      63,52,64,53,65,54,66,67,67,68,68,69,69,70,70,71
        db      71,72,72,73,73,74,74,75,75,76,66,55,67,56,68,57
        db      69,58,70,59,71,60,72,61,73,62,74,63,75,64,76,65
        db      255
Skyline:
        db      94,2,90,12,84,18,86,24,79,35,87,43,85,51,90,58
        db      88,64,94,72,95,83,92,99,91,128,92,157,94,173,90,188
        db      84,197,87,209,79,217,82,223,80,228,89,239,86,246,91,253
SkyEnd:
SkyLines:
        db      0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8
        db      8,9,9,10,10,11,11,12,12,13,13,14,14,15,15,16
        db      16,17,17,18,18,19,19,20,20,21,21,22,22,23,255
Outer:
        db      24
        db      59,0,0,56,18,0,48,35,0,35,48,0
        db      18,56,0,0,59,0,-18,56,0,-35,48,0
        db      -48,35,0,-56,18,0,-59,0,0,-56,-18,0
        db      -48,-35,0,-35,-48,0,-18,-56,0,0,-59,0
        db      18,-56,0,35,-48,0,48,-35,0,56,-18,0
        db      49,0,0,-49,0,0,0,49,0,0,-49,0
OuterEdges:
        db      0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8
        db      8,9,9,10,10,11,11,12,12,13,13,14,14,15,15,16
        db      16,17,17,18,18,19,19,0,0,20,10,21,5,22,15,23
        db      255
Inner:
        db      24
        db      43,0,0,41,13,0,35,25,0,25,35,0
        db      13,41,0,0,43,0,-13,41,0,-25,35,0
        db      -35,25,0,-41,13,0,-43,0,0,-41,-13,0
        db      -35,-25,0,-25,-35,0,-13,-41,0,0,-43,0
        db      13,-41,0,25,-35,0,35,-25,0,41,-13,0
        db      33,0,0,-33,0,0,0,33,0,0,-33,0
InnerEdges:
        db      0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8
        db      8,9,9,10,10,11,11,12,12,13,13,14,14,15,15,16
        db      16,17,17,18,18,19,19,0,0,20,10,21,5,22,15,23
        db      255
Crystal:
        db      6
        db      27,0,0,0,0,27,-27,0,0,0,0,-27
        db      0,-32,0,0,32,0
CrystalEdges:
        db      0,1,1,2,2,3,3,0,0,4,0,5,1,4,1,5
        db      2,4,2,5,3,4,3,5,255
HelixLines:
        db      0,2,2,4,4,6,6,8,8,10,10,12,12,14,14,16
        db      16,18,18,20,20,22,22,24,24,26,26,28,28,30,30,32
        db      32,34,34,36,36,38,38,40,1,3,3,5,5,7,7,9
        db      9,11,11,13,13,15,15,17,17,19,19,21,21,23,23,25
        db      25,27,27,29,29,31,31,33,33,35,35,37,37,39,39,41
        db      0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
        db      16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
        db      32,33,34,35,36,37,38,39,40,41,255
; Depth ramps, near to far
Radius:
        db      67,66,64,63,61,60,59,57,56,55,54,52,51,50,49,48
        db      47,46,45,44,43,42,41,40,39,38,38,37,36,35,34,34
        db      33,32,31,31,30,29,29,28,28,27,26,26,25,25,24,24
        db      23,23,22,22,21,21,20,20,19,19,18,18,18,17,17,16
        db      16,16,15,15,15,14,14,14,14,13,13,13,12,12,12,12
        db      11,11,11,11,10,10,10,10,9,9,9,9,9,8,8,8
        db      8
GroundScale:
        db      64,63,62,61,60,59,58,58,57,56,55,54,53,53,52,51
        db      50,49,49,48,47,47,46,45,45,44,43,43,42,41,41,40
        db      39,39,38,38,37,37,36,35,35,34,34,33,33,32,32,31
        db      31,31,30,30,29,29,28,28,27,27,27,26,26,25,25,25
        db      24,24,24,23,23,23,22,22,22,21,21,21,20,20,20,19
        db      19,19,19,18,18,18,17,17,17,17,16,16,16,16,15,15
        db      15
; Stars: VDP Y-1, X, pattern, colour
Stars:
        db      24,6,0,5,29,236,0,15,33,230,0,14,38,154,1,7
        db      45,224,0,5,48,151,2,15,57,129,0,14,56,84,1,15
        db      66,127,0,5,68,194,1,14,76,158,0,5,76,41,1,5
        db      84,150,0,14,90,214,1,5,97,64,0,4,99,73,0,15
        db      103,155,0,5,108,57,2,5,113,219,0,5,118,145,2,7
        db      124,46,0,5,126,99,1,14,134,26,0,4,138,180,3,5
        db      144,79,0,5,148,30,0,14,154,55,0,4,158,95,2,7
        db      208
StarsEnd:
Sun:
        db      0,0,0,0,0,0,0,0,0,0,0,3,15,63,127,255
        db      0,31,255,255,255,255,255,255,0,248,255,255,255,255,255,255
        db      0,0,0,192,240,252,254,255,0,0,0,0,0,0,0,0
        db      1,3,7,7,15,15,31,31,255,255,255,255,255,255,255,255
        db      255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255
        db      255,255,255,255,255,255,255,255,128,192,224,224,240,240,248,248
        db      63,63,63,127,0,127,127,127,255,255,255,255,0,255,255,255
        db      255,255,255,255,0,255,255,255,255,255,255,255,0,255,255,255
        db      255,255,255,255,0,255,255,255,252,252,252,254,0,254,254,254
        db      127,0,127,127,127,63,0,0,255,0,255,255,255,255,0,0
        db      255,0,255,255,255,255,0,0,255,0,255,255,255,255,0,0
        db      255,0,255,255,255,255,0,0,254,0,254,254,254,252,0,0
        db      31,31,15,0,0,7,3,1,255,255,255,0,0,255,255,255
        db      255,255,255,0,0,255,255,255,255,255,255,0,0,255,255,255
        db      255,255,255,0,0,255,255,255,248,248,240,0,0,224,192,128
        db      0,0,0,0,0,0,0,0,0,0,63,15,0,0,0,0
        db      0,0,255,255,0,0,31,0,0,0,255,255,0,0,248,0
        db      0,0,252,240,0,0,0,0,0,0,0,0,0,0,0,0
; Compact 5x7 capitals. Characters from SPACE through Z.
Font:
        db      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db      0,0,0,0,0,0,0,0,0,0,0,124,0,0,0,0
        db      0,0,0,0,0,24,24,0,0,0,0,0,0,0,0,0
        db      56,68,76,84,100,68,56,0,16,48,16,16,16,16,56,0
        db      120,4,4,56,64,64,124,0,120,4,4,56,4,4,120,0
        db      8,24,40,72,124,8,8,0,124,64,64,120,4,4,120,0
        db      56,64,64,120,68,68,56,0,124,4,8,16,32,32,32,0
        db      56,68,68,56,68,68,56,0,56,68,68,60,4,4,56,0
        db      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db      0,0,0,0,0,0,0,0,56,68,68,124,68,68,68,0
        db      120,68,68,120,68,68,120,0,60,64,64,64,64,64,60,0
        db      120,68,68,68,68,68,120,0,124,64,64,120,64,64,124,0
        db      124,64,64,120,64,64,64,0,60,64,64,92,68,68,60,0
        db      68,68,68,124,68,68,68,0,56,16,16,16,16,16,56,0
        db      28,8,8,8,8,72,48,0,68,72,80,96,80,72,68,0
        db      64,64,64,64,64,64,124,0,68,108,84,84,68,68,68,0
        db      68,100,100,84,76,76,68,0,56,68,68,68,68,68,56,0
        db      120,68,68,120,64,64,64,0,56,68,68,68,84,72,52,0
        db      120,68,68,120,80,72,68,0,60,64,64,56,4,4,120,0
        db      124,16,16,16,16,16,16,0,68,68,68,68,68,68,56,0
        db      68,68,68,68,68,40,16,0,68,68,68,84,84,108,68,0
        db      68,68,40,16,40,68,68,0,68,68,40,16,16,16,16,0
        db      124,4,8,16,32,64,124,0
; Two tile rows of italic lettering and their per-line colours.
Logo:
        db      0,0,0,60,60,60,60,120,0,0,0,120,120,120,120,241
        db      0,0,0,240,240,240,240,224,0,0,0,48,48,48,48,96
        db      0,0,0,48,48,51,51,102,0,0,0,252,252,3,3,6
        db      0,0,0,63,63,48,48,127,0,0,0,195,195,48,48,128
        db      0,0,0,255,255,48,48,96,0,0,0,63,63,48,48,127
        db      0,0,0,243,243,0,0,128,0,0,0,3,3,204,204,96
        db      0,0,0,7,7,0,0,3,0,0,0,248,248,6,6,240
        db      0,0,0,127,127,96,96,192,0,0,0,128,128,96,96,192
LogoHalf:
        db      120,120,120,241,241,241,241,0,241,241,241,227,227,227,227,0
        db      224,224,224,192,192,192,192,0,96,96,96,51,51,12,12,0
        db      102,102,102,12,12,3,3,0,6,6,6,12,12,240,240,0
        db      127,102,102,195,195,192,192,0,128,0,0,0,0,192,192,0
        db      96,96,96,192,192,192,192,0,127,96,96,192,192,255,255,0
        db      128,0,0,3,3,204,204,0,96,96,96,48,48,12,12,0
        db      3,0,0,0,0,31,31,0,240,12,12,25,25,225,225,0
        db      192,192,192,129,129,254,254,0,192,192,192,128,128,0,0,0
LogoEnd:
LogoInks:
        db      145,145,145,145,145,145,145,145,161,161,161,161,161,161,161,161
        db      177,177,177,177,177,177,177,177,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      177,177,177,177,177,177,177,177,177,177,177,177,177,177,177,177
        db      177,177,177,177,177,177,177,177,177,177,177,177,177,177,177,177
InkHalf:
        db      145,145,145,145,145,145,145,145,161,161,161,161,161,161,161,161
        db      177,177,177,177,177,177,177,177,241,113,113,113,113,81,81,81
        db      241,113,113,113,113,81,81,81,241,113,113,113,113,81,81,81
        db      241,113,113,113,113,81,81,81,241,113,113,113,113,81,81,81
        db      241,113,113,113,113,81,81,81,241,113,113,113,113,81,81,81
        db      241,113,113,113,113,81,81,81,241,113,113,113,113,81,81,81
        db      177,161,161,161,161,161,161,161,177,161,161,161,161,161,161,161
        db      177,161,161,161,161,161,161,161,177,161,161,161,161,161,161,161
InkEnd:
Stripe:
        db      0,0,0,0,0,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,128,255,128,0,0,0
        db      0,0,128,255,128,0,0,0,0,0,0,0,0,0,0,0
StripeColors:
        db      81,81,81,81,81,81,81,81,113,113,113,113,113,113,113,113
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,113,113,113,113,113,113,113,113
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,113,113,113,113,113,113,113,113
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,113,113,113,113,113,113,113,113
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,113,113,113,113,113,113,113,113
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,113,113,113,113,113,113,113,113
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,113,113,113,113,113,113,113,113
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,113,113,113,113,113,113,113,113
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
HudInks:
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,177,177,177,177,177,177,177,177
        db      177,177,177,177,177,177,177,177,177,177,177,177,177,177,177,177
        db      177,177,177,177,177,177,177,177,177,177,177,177,177,177,177,177
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
BottomInks:
        db      177,177,177,177,177,177,177,177,177,177,177,177,177,177,177,177
        db      177,177,177,177,177,177,177,177,177,177,177,177,177,177,177,177
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      241,241,241,241,241,241,241,241,241,241,241,241,241,241,241,241
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,81,81,81,81,81,81,81,81
        db      81,81,81,81,81,81,81,81,113,113,113,113,113,113,113,113
        db      113,113,113,113,113,113,113,113,113,113,113,113,113,113,113,113
        db      113,113,113,113,113,113,113,113,113,113,113,113,113,113,113,113
        db      113,113,113,113,113,113,113,113,113,113,113,113,113,113,113,113
; Keep each indexed table on one page.
        align   256,0
Sine:
        db      0,2,3,5,6,8,9,11,12,14,16,17,19,20,22,23
        db      24,26,27,29,30,32,33,34,36,37,38,39,41,42,43,44
        db      45,46,47,48,49,50,51,52,53,54,55,56,56,57,58,59
        db      59,60,60,61,61,62,62,62,63,63,63,64,64,64,64,64
        db      64,64,64,64,64,64,63,63,63,62,62,62,61,61,60,60
        db      59,59,58,57,56,56,55,54,53,52,51,50,49,48,47,46
        db      45,44,43,42,41,39,38,37,36,34,33,32,30,29,27,26
        db      24,23,22,20,19,17,16,14,12,11,9,8,6,5,3,2
        db      0,-2,-3,-5,-6,-8,-9,-11,-12,-14,-16,-17,-19,-20,-22,-23
        db      -24,-26,-27,-29,-30,-32,-33,-34,-36,-37,-38,-39,-41,-42,-43,-44
        db      -45,-46,-47,-48,-49,-50,-51,-52,-53,-54,-55,-56,-56,-57,-58,-59
        db      -59,-60,-60,-61,-61,-62,-62,-62,-63,-63,-63,-64,-64,-64,-64,-64
        db      -64,-64,-64,-64,-64,-64,-63,-63,-63,-62,-62,-62,-61,-61,-60,-60
        db      -59,-59,-58,-57,-56,-56,-55,-54,-53,-52,-51,-50,-49,-48,-47,-46
        db      -45,-44,-43,-42,-41,-39,-38,-37,-36,-34,-33,-32,-30,-29,-27,-26
        db      -24,-23,-22,-20,-19,-17,-16,-14,-12,-11,-9,-8,-6,-5,-3,-2
Scales:
        db      127,127,127,127,127,127,127,127,127,127,127,127,127,127,127,127
        db      127,127,127,127,127,127,127,127,127,127,127,127,127,127,127,127
        db      127,127,127,127,127,127,127,127,127,127,127,127,127,127,127,127
        db      127,127,127,127,127,127,127,127,127,127,127,127,127,127,127,127
        db      127,126,124,122,120,119,117,115,114,112,111,109,108,106,105,104
        db      102,101,100,99,98,96,95,94,93,92,91,90,89,88,87,86
        db      85,84,84,83,82,81,80,80,79,78,77,77,76,75,74,74
        db      73,72,72,71,71,70,69,69,68,68,67,67,66,66,65,65
        db      64,64,63,63,62,62,61,61,60,60,59,59,59,58,58,57
        db      57,56,56,56,55,55,55,54,54,54,53,53,53,52,52,52
        db      51,51,51,50,50,50,49,49,49,48,48,48,48,47,47,47
        db      47,46,46,46,46,45,45,45,45,44,44,44,44,43,43,43
        db      43,42,42,42,42,42,41,41,41,41,41,40,40,40,40,40
        db      39,39,39,39,39,38,38,38,38,38,38,37,37,37,37,37
        db      37,36,36,36,36,36,36,35,35,35,35,35,35,35,34,34
        db      34,34,34,34,34,33,33,33,33,33,33,33,33,32,32,32
Points: ds      256,0
        ds      512,0
StackTop:
        include "tms.asm"
        include "z180.asm"


ImageEnd:
        assert  ImageEnd <= Canvas
        end