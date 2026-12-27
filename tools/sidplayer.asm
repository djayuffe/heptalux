; HEPTALUX three-voice player. PSID: init $1000, play $1003, once per frame. Song data is appended by make-sid-songs.py.
; Zero page, read by the host: $e0-$e2 note, $f3 song has wrapped, $f4/$f5 rows played, $f6-$f8 notes struck, $f9-$fb instrument.
        !cpu 6510
ptr   = $fc
tmp   = $fe
tmp2  = $ff
SID   = $d400
        * = $1000
        jmp init
        jmp play
init    ldx #vars_end-vars-1
        lda #0
-       sta vars,x
        dex
        bpl -
        ldx #$0c
-       sta $f0,x
        dex
        bpl -
        sta $e0
        sta $e1
        sta $e2
        ldx #$18
-       sta SID,x
        dex
        bpl -
        ldx #2
-       lda #8
        sta vpwh,x
        dex
        bpl -
        lda speeds
        sta spd
        lda #$30
        sta cut
        rts

; point ptr at the row (A = row) of voice x's pattern at position y, and leave that position's transpose in tmp
getrow  asl
        sta tmp2
        txa
        beq +
        cmp #1
        beq ++
        lda ord2,y
        sta tmp
        lda trn2,y
        jmp +++
+       lda ord0,y
        sta tmp
        lda trn0,y
        jmp +++
++      lda ord1,y
        sta tmp
        lda trn1,y
+++     pha
        ldy tmp
        lda patlo,y
        clc
        adc tmp2
        sta ptr
        lda pathi,y
        adc #0
        sta ptr+1
        pla
        sta tmp
        rts

play    lda tick
        beq +
        jmp effects
+       ldx #2
rowlp   lda row
        ldy pos
        jsr getrow
        ldy #0
        lda (ptr),y
        beq nonote
        cmp #$fe
        bne +
        lda #0
        sta vgate,x
        beq nonote
+       sta tmp2
        iny
        lda (ptr),y
        sta vins,x
        sta $f9,x
        tay
        cpy #5                  ; drums are never transposed
        bcc +
        lda tmp2
        clc
        adc tmp
        sta tmp2
+       lda tmp2
        sta vnote,x
        sta $e0,x
        lda iwave,y
        sta vwp,x
        lda #1
        sta vgate,x
        lda #0
        sta vage,x
        inc $f6,x
        lda ipw,y
        beq +
        sta vpwh,x
        lda #0
        sta vpwl,x
        sta vpdir,x
+       lda icut,y
        beq +
        sta cut
        lda icutsp,y
        sta cutsp
+       lda iglide,y
        bne +                   ; gliding instruments keep the old pitch and travel
        lda #0
        sta vfh,x
        sta vfl,x
+       ldy voff,x
        sty tmp
        ldy vins,x
        lda iad,y
        pha
        lda isr,y
        ldy tmp
        sta SID+6,y
        pla
        sta SID+5,y
nonote  dex
        bmi effects
        jmp rowlp

effects ldx #2
fxlp    ldy vins,x
        bne +
        jmp fxnext
+       ldy vwp,x
        lda wtw,y
        cmp #$ff
        bne +
        lda wtn,y
        tay
        lda wtw,y
+       sta vctl,x
        lda wtn,y
        iny
        pha
        tya
        sta vwp,x
        pla
        bmi absnote
        clc
        adc vnote,x
        jmp havenote
absnote and #$7f
havenote tay
        lda freqlo,y
        sta tgl
        lda freqhi,y
        sta tgh
        ldy vins,x
        lda iglide,y
        beq jump
        lda vfh,x
        ora vfl,x
        beq jump
        lda vfh,x               ; glide: up or down by iglide*16 a frame
        cmp tgh
        bcc up
        bne down
        lda vfl,x
        cmp tgl
        bcc up
        beq written
down    lda iglide,y
        asl
        asl
        asl
        asl
        sta tmp
        lda vfl,x
        sec
        sbc tmp
        sta vfl,x
        lda vfh,x
        sbc #0
        sta vfh,x
        cmp tgh
        bcc jump
        bne written
        lda vfl,x
        cmp tgl
        bcc jump
        jmp written
up      lda iglide,y
        asl
        asl
        asl
        asl
        clc
        adc vfl,x
        sta vfl,x
        lda vfh,x
        adc #0
        sta vfh,x
        cmp tgh
        bcc written
        bne jump
        lda vfl,x
        cmp tgl
        bcc written
jump    lda tgl
        sta vfl,x
        lda tgh
        sta vfh,x
written lda vfl,x
        sta outl
        lda vfh,x
        sta outh
        ldy vins,x              ; vibrato after a quarter of a second
        lda ivib,y
        beq novib
        lda vage,x
        cmp #13
        bcc novib
        and #7
        tay
        lda vibn,y
        sta tmp
        lda vibs,y
        sta tmp2
vibl    lda tmp
        beq novib
        dec tmp
        ldy vins,x
        lda tmp2
        bne vibdn
        lda outl
        clc
        adc ivib,y
        sta outl
        bcc vibl
        inc outh
        jmp vibl
vibdn   lda outl
        sec
        sbc ivib,y
        sta outl
        bcs vibl
        dec outh
        jmp vibl
novib   ldy vins,x              ; pulse width sweeps to and fro
        lda ipsp,y
        beq nopw
        sta tmp
        lda vpdir,x
        bne pwdn
        lda vpwl,x
        clc
        adc tmp
        sta vpwl,x
        lda vpwh,x
        adc #0
        sta vpwh,x
        cmp #$0e
        bcc nopw
        inc vpdir,x
        bne nopw
pwdn    lda vpwl,x
        sec
        sbc tmp
        sta vpwl,x
        lda vpwh,x
        sbc #0
        sta vpwh,x
        cmp #$02
        bcs nopw
        lda #0
        sta vpdir,x
nopw    ldy voff,x
        lda outl
        sta SID,y
        lda outh
        sta SID+1,y
        lda vpwl,x
        sta SID+2,y
        lda vpwh,x
        sta SID+3,y
        lda vctl,x
        and #$fe
        ora vgate,x
        sta SID+4,y
        lda vage,x
        cmp #$f0
        bcs fxnext
        inc vage,x
fxnext  dex
        bmi +
        jmp fxlp
+       lda cut                 ; the one filter
        clc
        adc cutsp
        cmp #$10
        bcc +
        cmp #$e0
        bcs +
        sta cut
+       lda cut
        sta SID+$16
        lda filtres
        sta SID+$17
        lda filtmode
        sta SID+$18
        inc tick
        lda tick
        clc
        adc #2
        cmp spd
        bne nohard
        lda row                 ; hard restart: two frames before a note, empty its envelope
        ldy pos
        clc
        adc #1
        cmp #32
        bcc +
        lda #0
        iny
        cpy npos
        bcc +
        ldy #0
+       sta nrow
        sty npos2
        ldx #2
hrlp    lda nrow
        ldy npos2
        jsr getrow
        ldy #0
        lda (ptr),y
        beq +
        cmp #$fe
        beq +
        lda #0
        sta vgate,x
        ldy voff,x
        sta SID+5,y
        sta SID+6,y
        lda vctl,x
        and #$fe
        sta SID+4,y
+       dex
        bpl hrlp
nohard  lda tick
        cmp spd
        bcc done
        lda #0
        sta tick
        inc $f4
        bne +
        inc $f5
+       lda odd
        eor #1
        sta odd
        tay
        lda speeds,y
        sta spd
        inc row
        lda row
        cmp #32
        bcc done
        lda #0
        sta row
        inc pos
        lda pos
        cmp npos
        bcc done
        lda #0
        sta pos
        lda #1
        sta $f3
done    rts

voff    !byte 0,7,14
vibn    !byte 0,1,2,1,0,1,2,1
vibs    !byte 0,0,0,0,0,1,1,1
vars
tick    !byte 0
spd     !byte 0
odd     !byte 0
row     !byte 0
pos     !byte 0
nrow    !byte 0
npos2   !byte 0
cut     !byte 0
cutsp   !byte 0
tgl     !byte 0
tgh     !byte 0
outl    !byte 0
outh    !byte 0
vins    !byte 0,0,0
vnote   !byte 0,0,0
vwp     !byte 0,0,0
vctl    !byte 0,0,0
vfl     !byte 0,0,0
vfh     !byte 0,0,0
vpwl    !byte 0,0,0
vpwh    !byte 0,0,0
vpdir   !byte 0,0,0
vgate   !byte 0,0,0
vage    !byte 0,0,0
vars_end
