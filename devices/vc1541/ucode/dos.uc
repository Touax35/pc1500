; SPDX-License-Identifier: GPL-3.0-or-later
; dos.uc: the disk commands of the VC 1541 drives, for the sequencer vc_seq.vhd (tools/vcasm.py).
; Behavior: VC1541-SPECIFICATION.md. The code is new, it contains nothing of the Commodore ROM.
;
; Memory of each drive (2 KB):
;   000-3FF  buffers 0 to 3 for the channels      400-4FF  block map (track 18, block 0)
;   500-5EF  16 bytes for each channel 0 to 14    5F0-5FF, 6B0-6BF  the two channels of COPY
;   600-67F  variables of the drive (80H-FFH)     680-6AF  status text      6C0-6FF  name or command
; F00-F7F (drive 0 only): common variables (00H-7FH). 1000-11FF: the card buffer.

; common variables. Pairs are at even addresses, low byte first
ROLE = 0x00      ; bus role: 0 none, 1 listener, 2 talker, 3 not addressed
SA = 0x01        ; channel number of the bus command
LMODE = 0x02     ; received data: 0 ignore, 1 name for OPEN, 2 command, 3 file data
DRV = 0x03       ; selected drive
T = 0x04         ; track and block for the disk routines
S = 0x05
LB = 0x06        ; card block, 3 bytes
CLB = 0x09       ; card block in the buffer, 3 bytes
CV = 0x0C        ; 1: CLB is valid
CGEN = 0x0D      ; changes after each card error. A drive is ready when its MGEN is the same
RXF = 0x0E
B = 0x0F
CHP = 0x10       ; pair: the channel record of W
PT = 0x12        ; pair
NLEN = 0x14      ; length of the name or command
CT = 0x15
MK = 0x16
TM = 0x17
MX = 0x18
TR = 0x19
SINC = 0x1A      ; block distance: 10 for files, 3 for the directory
BPG = 0x1B       ; page of the buffer for rdblk and wrblk
DSEC = 0x1C      ; directory entry: block and offset
DPOS = 0x1D
NMP = 0x1E       ; pattern: start in the name buffer and length
NML = 0x1F
NMX = 0x20       ; where the parser stopped
CNT = 0x21
FTY = 0x22       ; file type of the name, 0 if not given
FMO = 0x23       ; mode letter of the name, 0 if not given
RECL = 0x24
ATF = 0x25       ; 1: the name starts with @
EC = 0x26
UNS = 0x27       ; 10H after a command that is not supported
N0 = 0x28        ; four numbers of a command
N1 = 0x29
N2 = 0x2A
N3 = 0x2B
OLDT = 0x2C
OLDS = 0x2D
PT2 = 0x2E       ; pair
X0 = 0x30        ; 24-bit number, low byte first
X1 = 0x31
X2 = 0x32
CT2 = 0x33
KT = 0x34
KS = 0x35
Y0 = 0x36
Y1 = 0x37
SSN = 0x38
SSO = 0x39
BKL = 0x3A       ; pair: wanted data block of a relative file
BKH = 0x3B
OFS = 0x3C
INCH = 0x3D      ; 1: an error frees the channel in W
SLOT = 0x3E
SLOT2 = 0x3F
CRF = 0x52       ; 1: a 0DH was removed from the end of the name buffer
CPY = 0x53       ; 1: COPY runs, an error frees its two channels
; the channel in use, a copy of its record
W = 0x40
WM = 0x40        ; 0 closed, 1 read, 2 write, 3 buffer, 4 relative, 5 directory listing
WB = 0x41        ; page of the buffer
WP = 0x42        ; next position. Relative: position in the record, from 0
WE = 0x43        ; last used position. Relative: 1 if the buffer was changed
WT = 0x44        ; block in the buffer
WS = 0x45
WDS = 0x46       ; directory entry
WDP = 0x47
WCL = 0x48       ; pair: block count. Relative: number of the block in the buffer
WCH = 0x49
WTY = 0x4A       ; file type. Relative: track of the first side block
WRL = 0x4B       ; record length
WF = 0x4C        ; bit 0 end was sent, 1 replace (@), 2 disk full. Relative: block of the first side block
WX = 0x4D        ; relative: 1 if the record is partly written, 2 if it is full
WRC = 0x4E       ; pair: record number, from 0
WRH = 0x4F
FSAV = 0x50      ; COPY

; variables of the drive
DEVL = 0x80      ; LISTEN byte and TALK byte of the drive
DEVT = 0x81
STN = 0x82       ; status: number (two BCD digits), track, block
STT = 0x83
STS = 0x84
SPTR = 0x85      ; next character of the status text, 0: the text must be made
SLEN = 0x86
MGEN = 0x87
IMG = 0x88
WPR = 0x89       ; bit 1: write protection
BUSED = 0x8A     ; a bit for each used buffer
OVS = 0x8B       ; 1: the test port chose the image OVI
OVI = 0x8C
FAST = 0x8D
PTRK = 0x8E      ; last program, for the name *
PSEC = 0x8F
OPENC = 0x90     ; number of open channels

CH0 = 0x500
STXT = 0x680
NBUF = 0x6C0
BAM = 0x400
BAMP = 4

; ------------------------------------------------------------------ start
start:  LD #1
        ST CGEN
        STZ CV
        STZ ROLE
        STZ LMODE
        STZ UNS
        STZ INCH
        STZ CPY
        LD #1
        CALL sel
        CALL dreset
        LD #0
        CALL sel
        CALL dreset
        JMP main

; the state of a drive after a reset: no channel, status 73, own device number.
; The image choice of the test port stays
dreset: LD DRV
        ADD #0x28
        ST DEVL
        ADD #0x20
        ST DEVT
        STZ FAST
        CALL clrch
        STZ PTRK
        STZ MGEN
        LD #0x73
        ST STN
        STZ STT
        STZ STS
        STZ SPTR
        LD DRV
        JMP sel

; closes all channels without writing
clrch:  LP #CH0
        LD #16
        ST CT
.l:     STZ (P)
        ADDP #16
        DEC CT
        BNE .l
        LP #0x6B0
        STZ (P)
        STZ BUSED
        STZ OPENC
        RET

sel:    ST DRV                    ; selects drive A
        OUT #7
        LD FAST
        SHL
        OR DRV
        OUT #7
        RET

; ------------------------------------------------------------------ main loop
main:   SP0
        CALL lamps
        IN #0
        TST #1
        BNE rx
        LD ROLE
        OR #4
        OUT #0
.p:     IN #0
        TST #1
        BNE rx
        LD ROLE
        BNE .p
        IN #3
        TST #1
        BEQ .p
        ; the test port chose other images
        OUT #9
        LD DRV
        ST TM
        LD #0
        CALL sel
        IN #4
        CALL newimg
        LD #1
        CALL sel
        IN #5
        CALL newimg
        LD TM
        CALL sel
        JMP main
newimg: ST OVI
        STZ OVS                   ; FEH: the choice of the card
        CMP #0xFE
        BEQ .c
        LD #1
        ST OVS
.c:
        STZ MGEN
        STZ PTRK
        JMP clrch

lamps:  LD DRV
        ST TR
        LD #1
        CALL sel
        LD UNS
        ST MK
        LD #2
        CALL .one
        LD #0
        CALL sel
        LD #1
        CALL .one
        LD MK
        OUT #8
        LD TR
        JMP sel
.one:   ST TM                     ; lamp bits of the selected drive
        LD OPENC
        BEQ .a
        LD MK
        OR TM
        ST MK
.a:     LD STN
        CMP #0x20
        BCC .b
        CMP #0x73
        BEQ .b
        LD TM
        SHL
        SHL
        OR MK
        ST MK
.b:     RET

ack:    LD ROLE                   ; the received byte was used
        OR #8
        OUT #0
        RET

rx:     IN #0
        ST RXF
        IN #1
        ST B
        LD RXF
        TST #4
        BNE atnb
        CALL ack
        LD LMODE
        BEQ main
        CMP #3
        BEQ .data
        LD NLEN                   ; a character of a name or a command
        CMP #63
        BCS main
        INC NLEN
        ADD #lo(NBUF)
        PHA #hi(NBUF)
        LD B
        ST (P)
        JMP main
.data:  CALL chload
        LD #1
        ST INCH
        CALL putb
        STZ INCH
        CALL chsave
        JMP main

; a byte under ATN
atnb:   LD B
        CMP #0x3F
        BEQ unl
        CMP #0x5F
        BEQ unt
        AND #0xE0
        CMP #0x20
        BEQ lsn
        CMP #0x40
        BEQ tlk
        LD ROLE
        BEQ ackm
        CMP #3
        BEQ ackm
        LD B
        CMP #0x60
        BCC ackm
        AND #15
        ST SA
        SWP
        PHA #hi(CH0)
        SPD CHP
        LD ROLE
        CMP #2
        BEQ .talk
        LD B
        AND #0xF0
        STZ NLEN
        CMP #0x60
        BEQ .lis
        CMP #0xF0
        BEQ .open
        CMP #0xE0
        BNE ackm
        STZ LMODE
        CALL ack
        CALL close
        JMP main
.open:  LD #1
        JMP .m
.lis:   LD SA
        CMP #15
        BEQ .c
        LD #3
        JMP .m
.c:     LD #2
.m:     ST LMODE
ackm:   CALL ack
        JMP main
unt:    STZ ROLE
        JMP ackm
unl:    STZ ROLE
        CALL ack
        LD LMODE
        STZ LMODE
        CMP #1
        BEQ .o
        CMP #2
        BNE main
.k:     CALL docmd
        JMP main
.o:     LD SA
        CMP #15
        BEQ .k
        CALL doopen
        JMP main

lsn:    STZ LMODE
        LD #0
        CALL sel
        LD B
        CMP DEVL
        BEQ .y
        LD #1
        CALL sel
        LD B
        CMP DEVL
        BEQ .y
.n:     LD #3
        JMP .s
.y:     LD #1
.s:     ST ROLE
        JMP ackm
tlk:    STZ LMODE
        LD #0
        CALL sel
        LD B
        CMP DEVT
        BEQ .y
        LD #1
        CALL sel
        LD B
        CMP DEVT
        BEQ .y
        LD #3
        JMP .s
.y:     LD #2
.s:     ST ROLE
        JMP ackm

atnb.talk: LD B
        AND #0xF0
        CMP #0x60
        BNE ackm
        LD #2+4+8                 ; accept a new command at any time
        OUT #0
        ; fall into talk

; ------------------------------------------------------------------ talker
talk:   IN #0                     ; wait for the end of the turnaround
        TST #1
        BNE rx
        TST #0x40
        BEQ talk
        LD SA
        CMP #15
        BEQ .st
        CALL chload
        LD #1
        ST INCH
.l:     IN #0
        TST #0x11
        BNE .end
        CALL peek                 ; the byte in B, CNT: 0 nothing, 1 byte, 2 last byte
        LD CNT
        BEQ .no
        CALL send
        BCC .end
        CALL adv
        JMP .l
.no:    STZ ROLE
.end:   STZ INCH
        CALL chsave
        JMP main
        ; channel 15
.st:    LD SPTR
        BNE .s1
        CALL mkstat
.s1:    IN #0
        TST #0x11
        BNE main
        LD SPTR
        ADD #lo(STXT)-1
        PHA #hi(STXT)
        LD (P)
        ST B
        LD #1
        ST CNT
        LD SPTR
        CMP SLEN
        BNE .s2
        INC CNT
.s2:    CALL send
        BCC main
        LD SPTR
        INC SPTR
        CMP SLEN
        BNE .s1
        STZ SPTR                  ; the status was read
        STZ STN
        STZ STT
        STZ STS
        STZ ROLE
        JMP main

send:   LD CNT                    ; sends B. C = 0: ATN came first, the byte was not taken
        CMP #2
        LD B
        BCS .last
        OUT #1
        JMP .w
.last:  OUT #2
.w:     IN #0
        TST #8
        BNE .w
        TST #0x20
        BNE .d
        SEC
        RET
.d:     CLC
        RET

; ------------------------------------------------------------------ channels
chload: LPD CHP                   ; W := channel record
        LD (P+0)
        ST W+0
        LD (P+1)
        ST W+1
        LD (P+2)
        ST W+2
        LD (P+3)
        ST W+3
        LD (P+4)
        ST W+4
        LD (P+5)
        ST W+5
        LD (P+6)
        ST W+6
        LD (P+7)
        ST W+7
        LD (P+8)
        ST W+8
        LD (P+9)
        ST W+9
        LD (P+10)
        ST W+10
        LD (P+11)
        ST W+11
        LD (P+12)
        ST W+12
        LD (P+13)
        ST W+13
        LD (P+14)
        ST W+14
        LD (P+15)
        ST W+15
        RET
chsave: LPD CHP
        LD W+0
        ST (P+0)
        LD W+1
        ST (P+1)
        LD W+2
        ST (P+2)
        LD W+3
        ST (P+3)
        LD W+4
        ST (P+4)
        LD W+5
        ST (P+5)
        LD W+6
        ST (P+6)
        LD W+7
        ST (P+7)
        LD W+8
        ST (P+8)
        LD W+9
        ST (P+9)
        LD W+10
        ST (P+10)
        LD W+11
        ST (P+11)
        LD W+12
        ST (P+12)
        LD W+13
        ST (P+13)
        LD W+14
        ST (P+14)
        LD W+15
        ST (P+15)
        RET

; new channel in W with a free buffer. Error 70 if there is none
chnew:  STZ WB
        LD #1
        ST MK
.l:     LD BUSED
        TST MK
        BEQ .y
        LD MK
        SHL
        ST MK
        INC WB
        LD WB
        CMP #4
        BNE .l
        LD #0x70
        JMP err
.y:     OR MK
        ST BUSED
        INC OPENC
        STZ WP
        STZ WE
        STZ WT
        STZ WS
        STZ WCL
        STZ WCH
        STZ WF
        STZ WX
        STZ WRC
        STZ WRH
        STZ WRL
        LD #1
        ST INCH
        RET

chfree: LD WM                     ; frees the channel in W
        BEQ .r
        STZ WM
        LD #1
        ST MK
        LD WB
        ST TM
.l:     LD TM
        BEQ .y
        DEC TM
        LD MK
        SHL
        ST MK
        JMP .l
.y:     LD BUSED
        XOR MK
        ST BUSED
        DEC OPENC
.r:     STZ INCH
        RET

wptr:   LD WP                     ; P := position WP in the buffer of W
bptr:   ST PT                     ; P := position A in the buffer of W
        LD WB
        ST PT+1
        LPD PT
        RET

; the drive must still have the disk with which the channel was opened
ready:  LD MGEN
        CMP CGEN
        BNE .n
        RET
.n:     LD #0x74
        JMP err

; the next byte of the channel, without taking it: B and CNT
peek:   STZ CNT
        LD WM
        BEQ .r
        CMP #2
        BEQ .r
        CMP #4
        BEQ rlpeek
        LD WF
        TST #1
        BNE .r
        CALL wptr
        LD (P)
        ST B
        INC CNT
        LD WP
        CMP WE
        BNE .r
        LD WM                     ; the last byte of the buffer is the last of the file,
        CMP #1                    ; if there is no next block
        BEQ .f
        CMP #5
        BNE .e
        LD WX
        BEQ .r
        JMP .e
.f:     LD #0
        CALL bptr
        LD (P)
        BNE .r
.e:     INC CNT
.r:     RET

; takes the byte that peek gave
adv:    LD WM
        CMP #4
        BEQ rladv
        LD CNT
        CMP #2
        BEQ .last
        LD WP
        CMP WE
        BEQ .next
        INC WP
        RET
.last:  LD WM
        CMP #3
        BEQ .d
        LD #1
        OR WF
        ST WF
        RET
.d:     STZ WP                    ; a buffer channel starts again
        RET
.next:  LD WM
        CMP #5
        BEQ dirline
        LD #0
        CALL bptr
        LD (P)
        ST T
        LD (P+1)
        ST S
; block T, S into the buffer of a read channel
rdnext: CALL ready
        LD T
        ST WT
        LD S
        ST WS
        LD WB
        ST BPG
        CALL rdblk
        LD #0
        CALL bptr
        LD #255
        ST WE
        LD (P)
        BNE .m
        LD (P+1)
        ST WE
.m:     LD #2
        ST WP
        LD WE                     ; a block without data has nothing to give
        CMP #2
        BCS .r
        LD #1
        OR WF
        ST WF
.r:     RET

; writes byte B to the channel
putb:   LD WM
        CMP #2
        BEQ .w
        CMP #3
        BEQ .d
        CMP #4
        BEQ rlput
        STZ INCH
        LD #0x61
        JMP err
.d:     CALL wptr
        LD B
        ST (P)
        INC WP
        RET
.w:     LD WF
        TST #4
        BNE .r
        CALL ready
        LD WP
        BNE .s
        ; the buffer is full: get the next block, then write this one
        LD WT
        ST T
        LD WS
        ST S
        LD #10
        ST SINC
        CALL nextts
        BCS .g
        LD WF                     ; disk full: keep what is written, ignore the rest
        OR #4
        ST WF
        LD #0x72
        JMP seterr
.g:     LD #0
        CALL bptr
        LD T
        ST (P)
        LD S
        ST (P+1)
        CALL wout
        CALL lnk                  ; WT, WS := link
        INC WCL
        BNE .i
        INC WCH
.i:     LD #2
        ST WP
.s:     CALL wptr
        LD B
        ST (P)
        INC WP
.r:     RET
lnk:    LD #0
        CALL bptr
        LD (P)
        ST WT
        LD (P+1)
        ST WS
        RET
wout:   LD WT                     ; writes the buffer of W to block WT, WS
        ST T
        LD WS
        ST S
        LD WB
        ST BPG
        JMP wrblk

; closes channel SA. 15 closes all channels
close:  LD SA
        CMP #15
        BNE .one
        STZ SA
.l:     LD SA
        SWP
        PHA #hi(CH0)
        SPD CHP
        CALL .one
        INC SA
        LD SA
        CMP #15
        BNE .l
        RET
.one:   CALL chload
        CALL wclose
        JMP chsave

wclose: LD WM                     ; closes the channel in W
        BEQ .r
        LD #1
        ST INCH
        LD WM
        CMP #4
        BEQ rlclose
        CMP #2
        BNE chfree
        CALL ready
        LD WP
        CMP #2
        BNE .n
        LD WCH                    ; an empty file gets one byte, 0DH
        BNE .n
        LD WCL
        CMP #1
        BNE .n
        LD #0x0D
        ST B
        CALL putb
.n:     LD #0
        CALL bptr
        STZ (P)
        LD WP
        SUB #1
        ST (P+1)
        CALL wout
        LD WDS
        ST DSEC
        LD WDP
        ST DPOS
        CALL dirld
        LD WF
        TST #2
        BEQ .new
        LD (Q+3)                  ; replace: the new chain takes the place of the old one
        ST OLDT
        LD (Q+4)
        ST OLDS
        LD (Q+0x1C)
        ST (Q+3)
        LD (Q+0x1D)
        ST (Q+4)
        STZ (Q+0x1C)
        STZ (Q+0x1D)
.new:   LD WTY
        OR #0x80
        ST (Q+2)
        LD WCL
        ST (Q+0x1E)
        LD WCH
        ST (Q+0x1F)
        CALL blkwr
        LD WF
        TST #2
        BEQ .done
        LD OLDT
        ST T
        LD OLDS
        ST S
        CALL frchn
        CALL bamsv
.done:  CALL chfree
.r:     RET

; ------------------------------------------------------------------ card and blocks
; card block LB into the card buffer
blkrd:  LD CV
        BEQ .rd
        LD LB
        CMP CLB
        BNE .rd
        LD LB+1
        CMP CLB+1
        BNE .rd
        LD LB+2
        CMP CLB+2
        BNE .rd
        RET
.rd:    STZ CV
        LD LB
        ST CLB
        LD LB+1
        ST CLB+1
        LD LB+2
        ST CLB+2
        LD #1
        CALL sdgo
        LD #1
        ST CV
        RET
; the card buffer back to its block
blkwr:  LD #2
sdgo:   ST TM
.b:     IN #2                     ; a write from before a RESET can still run
        TST #1
        BNE .b
        LD CLB
        OUT #4
        LD CLB+1
        OUT #5
        LD CLB+2
        OUT #6
        LD TM
        OUT #3
        LD #0                     ; one instruction for busy to rise
.w:     IN #2
        TST #1
        BNE .w
        TST #2
        BNE .e
        RET
.e:     STZ CV                    ; card error: both drives must read the card again
        INC CGEN
        BNE .f
        INC CGEN
.f:     LD #0x74
        JMP err

; Q := block T, S in the card buffer. Error 66 if there is no such block
sect:   CALL inrng
        BCS .ok
        LD #0x66
        JMP errts
.ok:    LP #trk1
        LD T
        PAX
        LWP                       ; P := number of the first block of the track
        LD S
        PAX
        SPD PT2
        LD PT2+1                  ; 10 bits, divided by 2
        SHR
        LD PT2
        ROR
        ST LB
        LD PT2+1
        SHR
        ST LB+1
        LD IMG                    ; + 2048 + 512 x image
        SHL
        ADD LB+1
        ADD #8
        ST LB+1
        LD #0
        ADC #0
        ST LB+2
        LD IMG
        SHR
        SWP
        SHR
        SHR
        AND #1
        ADD LB+2
        ST LB+2
        CALL blkrd
        LD PT2
        AND #1
        ST PT2+1
        STZ PT2
        LD PT2+1
        OR #0x10
        ST PT2+1
        LQD PT2
        RET

; C = 1 if block T, S exists. MX := blocks of the track
inrng:  LD T
        BEQ .n
        CMP #36
        BCS .n
        CALL maxsec
        LD S
        CMP MX
        BCS .n
        SEC
        RET
.n:     CLC
        RET
maxsec: LD #21
        ST MX
        LD T
        CMP #18
        BCC .r
        LD #19
        ST MX
        LD T
        CMP #25
        BCC .r
        DEC MX
        CMP #31
        BCC .r
        DEC MX
.r:     RET

rdblk:  CALL sect                 ; block T, S into page BPG
        CALL page
.l:     LD (Q)
        ST (P)
        ADDP #1
        ADDQ #1
        INC CT
        BNE .l
        RET
wrblk:  CALL sect                 ; page BPG to block T, S
        CALL page
.l:     LD (P)
        ST (Q)
        ADDP #1
        ADDQ #1
        INC CT
        BNE .l
        JMP blkwr
page:   STZ PT
        LD BPG
        ST PT+1
        LPD PT
        STZ CT
        RET

; ------------------------------------------------------------------ mount
; makes the disk ready, or gives error 74
disk:   LD MGEN
        CMP CGEN
        BNE mount
        RET
mount:  CALL clrch
        STZ PTRK
        STZ LB
        STZ LB+1
        STZ LB+2
        STZ CV
        CALL blkrd
        LP #0x1000
        PTQ
        LP #mark
        LD #9
        ST CT
.l:     LPM
        CMP (Q)
        BNE .no
        ADDQ #1
        DEC CT
        BNE .l
        LD (Q)                    ; number of images
        ST TM
        ADDQ #1
        LD DRV
        QAX
        LD (Q)
        ST IMG
        LD OVS
        BEQ .h
        LD OVI
        ST IMG
.h:     LD IMG
        CMP TM
        BCS .no
        PHA #0x11
        LD (P)
        ST WPR
        TST #1
        BEQ .no
        CALL bamld
        LD CGEN
        ST MGEN
        RET
.no:    LD #0x74
        JMP err
mark:   .text "VC1541SD"
        .word 1

bamld:  LD #18
        ST T
        STZ S
        LD #BAMP
        ST BPG
        JMP rdblk
bamsv:  LD T                      ; writes the block map. Keeps T and S
        ST KT
        LD S
        ST KS
        LD #18
        ST T
        STZ S
        LD #BAMP
        ST BPG
        CALL wrblk
        LD KT
        ST T
        LD KS
        ST S
        RET

; the disk must be writable: error 26 or 73
wrok:   LD WPR
        TST #2
        BEQ .a
        LD #0x26
        JMP err
.a:     LP #BAM
        LD (P+2)
        CMP #0x41
        BEQ .r
        LD #0x73
        JMP err
.r:     RET

; ------------------------------------------------------------------ block map
bamp:   LD T                      ; P := entry of track T
        SHL
        SHL
        PHA #hi(BAM)
        RET
bmask:  LD S                      ; MK := bit of block S, P + 1 := its byte
        AND #7
        ST TM
        LD #1
.l:     DEC TM
        BMI .d
        SHL
        JMP .l
.d:     ST MK
        LD S
        SHR
        SHR
        SHR
        ST TM
        CALL bamp
        LD TM
        PAX
        LD (P+1)
        TST MK                    ; Z = 1: used
        RET
use:    CALL bmask                ; marks T, S as used
        BEQ .r
        XOR MK
        ST (P+1)
        CALL bamp
        DEC (P)
.r:     RET
free:   CALL bmask                ; marks T, S as free
        BNE .r
        OR MK
        ST (P+1)
        CALL bamp
        INC (P)
.r:     RET
; frees the chain that starts at T, S. It stops at a block that is free or does not exist
frchn:  CALL inrng
        BCC .r
        CALL bmask
        BNE .r
        CALL free
        CALL sect
        LD (Q)
        ST T
        LD (Q+1)
        ST S
        JMP frchn
.r:     RET
; the first free block of track T from S on. C = 0: none
getsec: CALL maxsec
.l:     LD S
        CMP MX
        BCS .n
        CALL bmask
        BNE .y
        INC S
        JMP .l
.y:     SEC
        RET
.n:     CLC
        RET
; allocates the block after T, S. C = 0: disk full
nextts: LD #3
        ST TR
.a:     CALL bamp
        LD (P)
        BNE .f
        LD T
        CMP #18
        BEQ .full
        BCC .low
        INC T
        LD T
        CMP #36
        BNE .a
        LD #17
        JMP .t
.low:   DEC T
        BNE .a
        LD #19
.t:     ST T
        STZ S
        DEC TR
        BNE .a
.full:  CLC
        RET
.f:     LD S
        ADD SINC
        ST S
        CALL maxsec
        LD MX
        CMP S
        BCS .g
        LD S
        SUB MX
        ST S
        BEQ .g
        DEC S
.g:     CALL getsec
        BCS .y
        STZ S
        CALL getsec
        BCS .y
        LD #0x71                  ; the count and the bits do not agree
        JMP err
.y:     CALL use
        CALL bamsv
        SEC
        RET
; allocates the first block of a file, near track 18. C = 0: disk full
first:  LD #1
        ST TR
.l:     LD #18
        SUB TR
        BCC .up
        BEQ .up
        ST T
        CALL bamp
        LD (P)
        BNE .y
.up:    LD #18
        ADD TR
        ST T
        CMP #36
        BCS .n
        CALL bamp
        LD (P)
        BNE .y
        INC TR
        JMP .l
.y:     STZ S
        CALL getsec
        BCS nextts.y
        LD #0x71
        JMP err
.n:     CLC
        RET

; ------------------------------------------------------------------ directory
dirld:  LD #18                    ; Q := directory entry DSEC, DPOS in the card buffer
        ST T
        LD DSEC
        ST S
        CALL sect
        LD DPOS
        QAX
        RET
dir1:   LD #1                     ; first entry. C = 0: none
        ST DSEC
        STZ DPOS
        LD #19
        ST CT2
        CALL dirld
        SEC
        RET
dirnx:  LD DPOS                   ; next entry. C = 0: no more
        ADD #0x20
        ST DPOS
        BNE .same
        CALL dirld
        LD (Q)
        BEQ .n
        CMP #18
        BNE .bad
        DEC CT2
        BEQ .bad
        LD (Q+1)
        ST DSEC
.same:  CALL dirld
        SEC
        RET
.n:     CLC
        RET
.bad:   LD #0x71
        JMP err
; the first or the next entry that fits the pattern NMP, NML. C = 0: none
find1:  CALL dir1
        JMP findnx.t
findnx: CALL dirnx
        BCC .r
.t:     LD (Q+2)
        BEQ findnx
        CALL match
        BCC findnx
.r:     RET
; C = 1 if the name of entry Q fits the pattern
match:  LD NMP
        ADD #lo(NBUF)
        PHA #hi(NBUF)
        STZ CT
        SQD PT2
.l:     LD CT
        CMP #16
        BEQ .y
        CMP NML
        BEQ .end
        LD (P)
        CMP #'*'
        BEQ .y
        CMP #'?'
        BEQ .any
        CMP (Q+5)
        BNE .n
.go:    ADDP #1
        ADDQ #1
        INC CT
        JMP .l
.any:   LD (Q+5)
        CMP #0xA0
        BNE .go
.n:     CLC
        JMP .x
.end:   LD (Q+5)
        CMP #0xA0
        BNE .n
.y:     SEC
.x:     LQD PT2
        RET
; a free entry, or a new directory block. C = 0: the directory is full
dirnew: CALL dir1
.l:     LD (Q+2)
        BEQ .y
        CALL dirnx
        BCS .l
        LD #18                    ; another block for the directory
        ST T
        LD DSEC
        ST S
        LD #3
        ST SINC
        CALL nextts
        BCC .r
        LD S
        ST TR
        STZ DPOS
        CALL dirld
        LD #18
        ST (Q)
        LD TR
        ST (Q+1)
        CALL blkwr
        LD TR
        ST DSEC
        CALL dirld
        STZ CT
        SQD PT2
.z:     STZ (Q)
        ADDQ #1
        INC CT
        BNE .z
        LQD PT2
        LD #0xFF
        ST (Q+1)
.y:     SEC
.r:     RET
; writes the name NMP, NML into entry Q
wrname: LD NMP
        ADD #lo(NBUF)
        PHA #hi(NBUF)
        SQD PT2
        STZ CT
.l:     LD CT
        CMP NML
        LD #0xA0
        BCS .p
        LD (P)
        ADDP #1
.p:     ST (Q+5)
        ADDQ #1
        INC CT
        LD CT
        CMP #16
        BNE .l
        LQD PT2
        RET
; clears bytes 3 to 1FH of entry Q
clrent: SQD PT2
        LD #29
        ST CT
.l:     STZ (Q+3)
        ADDQ #1
        DEC CT
        BNE .l
        LQD PT2
        RET

; ------------------------------------------------------------------ names
; character A of the name buffer. C = 0 after the end
nch:    CMP NLEN
        BCS .n
        ADD #lo(NBUF)
        PHA #hi(NBUF)
        LD (P)
        SEC
        RET
.n:     LD #0
        CLC
        RET
; as nch, but a removed 0DH counts: it can be a number
nchx:   CMP NLEN
        BNE nch
        LD CRF
        BEQ nch.n
        LD #0x0D
        SEC
        RET
; parses {drive:}name from NMX on, up to a comma, an equals sign or the end: NMP, NML, NMX
name:   LD NMX
        ST NMP
.l:     LD NMX
        CALL nch
        BCC .e
        CMP #','
        BEQ .e
        CMP #'='
        BEQ .e
        INC NMX
        CMP #':'
        BNE .l
        JMP name
.e:     LD NMX
        SUB NMP
        ST NML
        CMP #17
        BCC .r
        LD #16
        ST NML
.r:     RET
; C = 1 if the name has a joker
joker:  LD NML
        ST TM
        LD NMP
        ADD #lo(NBUF)
        PHA #hi(NBUF)
.l:     LD TM
        BEQ .n
        DEC TM
        LD (P)
        ADDP #1
        CMP #'*'
        BEQ .y
        CMP #'?'
        BNE .l
.y:     SEC
        RET
.n:     CLC
        RET
; a new name must have 1 character or more and no joker
newnm:  LD NML
        BNE .a
        LD #0x34
        JMP err
.a:     CALL joker
        BCC .r
        LD #0x33
        JMP err
.r:     RET
; the text after the colon of a command. Error 34 if there is none
colon:  STZ NMX
.l:     LD NMX
        CALL nch
        BCC .n
        INC NMX
        CMP #':'
        BNE .l
        LD NMX
        CMP NLEN
        BCS .n
        RET
.n:     LD #0x34
        JMP err
; removes one 0DH at the end
strip:  STZ CRF
        LD NLEN
        BEQ .r
        SUB #1
        CALL nch
        CMP #0x0D
        BNE .r
        DEC NLEN
        INC CRF
.r:     LD NLEN
        CMP #42
        BCC .o
        LD #0x32
        JMP err
.o:     RET

; ------------------------------------------------------------------ OPEN
doopen: CALL chload
        CALL wclose               ; a channel that is still open is closed first
        CALL chsave
        STZ UNS
        CALL strip
        LD #0
        CALL nch
        BCC .noname
        CMP #'#'
        BEQ opbuf
        CALL disk
        CALL clrst
        LD #0
        CALL nch
        CMP #'$'
        BEQ opdir
        STZ ATF
        STZ NMX
        CMP #'@'
        BNE .a
        INC ATF
        INC NMX
.a:     CALL name
        LD NML
        BNE .b
.noname: LD #0x34
        JMP err
.b:     CALL optyp
        LD SA                     ; channels 0 and 1: program, read and write
        CMP #2
        BCS .c
        LD FTY
        BNE .b1
        LD #2
        ST FTY
.b1:    LD #'R'
        ST FMO
        LD SA
        BEQ .c
        LD #'W'
        ST FMO
.c:     LD FTY
        CMP #4
        BEQ rlopen
        LD FMO
        CMP #'W'
        BEQ opwr
        CMP #'A'
        BEQ opapp
        ; read
        LD NML                    ; * alone: the last program
        CMP #1
        BNE .f
        LD SA
        BNE .f
        LD NMP
        CALL nch
        CMP #'*'
        BNE .f
        LD PTRK
        BEQ .f
        ST T
        LD PSEC
        ST S
        JMP oprd1
.f:     CALL find1
        BCS .g
        LD #0x62
        JMP err
.g:     LD (Q+2)
        AND #7
        CMP #4
        BNE .h
        LD FTY                    ; a relative file, no type given
        BEQ rlopen
        JMP .mis
.h:     LD FTY
        BEQ .i
        LD (Q+2)
        AND #7
        CMP FTY
        BNE .mis
.i:     LD FMO
        CMP #'M'
        BEQ .j
        LD (Q+2)
        TST #0x80
        BNE .j
        LD #0x60
        JMP err
.j:     LD (Q+3)
        ST T
        LD (Q+4)
        ST S
        LD (Q+2)
        AND #7
        CMP #2
        BNE oprd1
        LD T
        ST PTRK
        LD S
        ST PSEC
        JMP oprd1
.mis:   LD #0x64
        JMP err
oprd1:  LD T                      ; opens a read channel at block T, S
        ST OLDT
        LD S
        ST OLDS
        CALL chnew
        LD #1
        ST WM
        LD OLDT
        ST T
        LD OLDS
        ST S
        CALL rdnext
        STZ INCH
        JMP chsave

; type and mode after the name: ",S,W" in any order. ",L," has a binary length
optyp:  STZ FTY
        STZ FMO
        STZ RECL
.l:     LD NMX
        CALL nch
        BCC .r
        CMP #','
        BNE .r
        LD NMX
        ADD #1
        CALL nch
        BCC .r
        ST TM
        LP #types
        STZ CT
.t:     LPM
        BEQ .mode
        CMP TM
        BEQ .ty
        INC CT
        JMP .t
.ty:    LD CT
        ST FTY
        CMP #4
        BNE .skip
        LD NMX                    ; the record length is the byte after the next comma
        ADD #3
        CALL nchx
        ST RECL
        RET
.mode:  LD TM
        ST FMO
.skip:  INC NMX                   ; go to the next comma
        LD NMX
        CALL nch
        BCC .r
        CMP #','
        BNE .skip
        JMP .l
.r:     RET
types:  .text "DSPUL"
        .word 0
tnames: .text "DELSEQPRGUSRREL"

; new file
opwr:   CALL newnm
        CALL wrok
        LD FTY
        BNE .a
        LD #1
        ST FTY
.a:     CALL find1
        BCC .new
        LD ATF
        BNE .rep
        LD #0x63
        JMP err
.rep:   LD (Q+2)
        TST #0x40
        BNE .lock
        AND #7
        CMP FTY
        BEQ .rep2
        LD #0x64
        JMP err
.lock:  LD #0x63
        JMP err
.rep2:  CALL .chan
        LD #2
        ST WF
        LD DSEC
        ST WDS
        LD DPOS
        ST WDP
        CALL dirld
        LD WT
        ST (Q+0x1C)
        LD WS
        ST (Q+0x1D)
        CALL blkwr
        STZ INCH
        JMP chsave
.new:   CALL .chan
        CALL dirnew
        BCS .ent
        LD WT                     ; directory full: give the block back
        ST T
        LD WS
        ST S
        CALL free
        CALL bamsv
        LD #0x72
        JMP err
.ent:   CALL clrent
        CALL wrname
        LD WTY
        ST (Q+2)
        LD WT
        ST (Q+3)
        LD WS
        ST (Q+4)
        LD DSEC
        ST WDS
        LD DPOS
        ST WDP
        CALL blkwr
        STZ INCH
        JMP chsave
.chan:  CALL chnew                ; a write channel with its first block
        LD #2
        ST WM
        CALL first
        BCS .c1
        LD #0x72
        JMP err
.c1:    LD T
        ST WT
        LD S
        ST WS
        LD FTY
        ST WTY
        LD #1
        ST WCL
        LD #0
        CALL bptr
        STZ CT
.z:     STZ (P)
        ADDP #1
        INC CT
        BNE .z
        LD #2
        ST WP
        RET

; append
opapp:  CALL wrok
        CALL find1
        BCS .a
        LD #0x62
        JMP err
.a:     LD (Q+2)
        AND #7
        CMP #4
        BEQ doopen.mis
        ST TM
        LD FTY
        BEQ .b
        CMP TM
        BNE doopen.mis
.b:     LD TM
        ST FTY
        LD (Q+2)
        TST #0x80
        BNE .c
        LD #0x60
        JMP err
.c:     TST #0x40
        BNE opwr.lock
        CALL chnew
        LD #2
        ST WM
        LD FTY
        ST WTY
        LD DSEC
        ST WDS
        LD DPOS
        ST WDP
        LD (Q+0x1E)
        ST WCL
        LD (Q+0x1F)
        ST WCH
        LD (Q+3)
        ST T
        LD (Q+4)
        ST S
        LD #0
        ST X0                     ; at most 1024 blocks: a loop in the chain ends here
        ST X1
.l:     CALL rdnext
        INC X0
        BNE .m
        INC X1
        LD X1
        CMP #4
        BNE .m
        LD #0x71
        JMP err
.m:     LD #0
        CALL bptr
        LD (P)
        BEQ .e
        ST T
        LD (P+1)
        ST S
        JMP .l
.e:     LD WE
        ADD #1
        ST WP
        STZ WF
        CALL dirld                ; the entry is open until CLOSE
        LD WTY
        ST (Q+2)
        CALL blkwr
        STZ INCH
        JMP chsave

; "#" or "#n": a buffer
opbuf:  CALL clrst
        LD #1
        CALL nch
        BCC .any
        SUB #'0'
        ST TM
        CMP #4
        BCS .no
        LD #1
        ST MK
.s:     DEC TM
        BMI .t
        LD MK
        SHL
        ST MK
        JMP .s
.t:     LD BUSED
        TST MK
        BNE .no
        ST X0                     ; let chnew see all other buffers as used
        LD #255
        XOR MK
        ST BUSED
        CALL chnew
        LD X0
        OR MK
        ST BUSED
        JMP .go
.no:    LD #0x70
        JMP err
.any:   CALL chnew
.go:    LD #3
        ST WM
        LD #1
        ST WP
        LD #255
        ST WE
        STZ INCH
        JMP chsave

; ------------------------------------------------------------------ directory listing
opdir:  LD SA
        BEQ .pgm
        LD #18                    ; other channels: the blocks themselves
        ST T
        STZ S
        JMP oprd1
.pgm:   LD #1
        ST NMX
        LD NLEN                   ; "$" and "$0" list all files
        CMP #3
        BCS .nm
        CMP #2
        BCC .all
        LD #1
        CALL nch
        CMP #'0'
        BEQ .all
.nm:    CALL name
        LD NML
        BNE .go
.all:   LD #1
        CALL .star
.go:    CALL chnew                ; the pattern goes into the second half of the buffer
        LD #5
        ST WM
        LD NML
        ST WRL
        LD #0x80
        CALL bptr
        PTQ
        LD NMP
        ADD #lo(NBUF)
        PHA #hi(NBUF)
        LD #16
        ST CT
.cp:    LD (P)
        ST (Q)
        ADDP #1
        ADDQ #1
        DEC CT
        BNE .cp
        ; first line: load address, link, drive 0, name of the disk
        LD #0
        CALL lnew
        LD #0
        CALL bptr
        LD #1
        ST (P)
        LD #4
        ST (P+1)
        LD #2+4
        CALL bptr
        LD #0x12
        ST (P)
        LD #0x22
        ST (P+1)
        ST (P+18)
        ADDP #2
        XPQ
        LP #BAM+0x90
        LD #16
        CALL .cpn
        ADDQ #2
        LP #BAM+0xA2
        LD #5
        CALL .cpn
        STZ WP
        LD #33
        ST WE
        LD #0xFF                  ; WCL: directory block, 255 before the first
        ST WCL
        STZ INCH
        JMP chsave
.star:  ST NML                    ; the pattern *
        LD #0
        ST NMP
        LP #NBUF
        LD #'*'
        ST (P)
        RET
.cpn:   ST CT                     ; copies A characters, A0H becomes a space
.c1:    LD (P)
        CMP #0xA0
        BNE .c2
        LD #0x20
.c2:    ST (Q)
        ADDP #1
        ADDQ #1
        DEC CT
        BNE .c1
        RET

; an empty line at position 2 (A = 0) or 0: 01 01 00 00, 27 spaces, 00
lnew:   LD #0
        CALL bptr
        LD WCL
        CMP #0
        BNE .z
        ADDP #2
.z:     LD #1
        ST (P)
        ST (P+1)
        STZ (P+2)
        STZ (P+3)
        ADDP #4
        LD #27
        ST CT
        LD #0x20
.l:     ST (P)
        ADDP #1
        DEC CT
        BNE .l
        STZ (P)
        RET

; the next line into the buffer: a file, or the line with the free blocks and the end
dirline: CALL ready
        LD WCL
        CMP #0xFF
        BNE .nx
        LD #1                     ; first file
        ST WCL
        STZ WCH
        JMP .t
.nx:    LD WCH                    ; next entry
        ADD #0x20
        ST WCH
        BNE .t
        CALL .ld
        LD (Q)
        BEQ .free
        LD (Q+1)
        ST WCL
        INC WRC                   ; a loop in the directory ends after 18 blocks
        LD WRC
        CMP #19
        BCS .free
.t:     CALL .ld
        LD (Q+2)
        BEQ .nx
        LD #0x80                  ; the pattern: compare in the buffer of W
        CALL bptr
        LD WRL
        ST NML
        STZ CT
        SQD PT2
        CALL match.l
        BCC .nx
        CALL lnew
        LD #2
        CALL bptr
        LD (Q+0x1E)
        ST (P)
        ST TM
        LD (Q+0x1F)
        ST (P+1)
        ADDP #2
        BNE .p1                   ; 1 space from 100 blocks on, 2 from 10 on, else 3
        LD TM
        CMP #100
        BCS .p1
        CMP #10
        BCS .p2
        ADDP #1
.p2:    ADDP #1
.p1:    ADDP #1
        SPD PT
        LD #0x22
        ST (P)
        ADDP #1
        SQD PT2
        LD #16
        ST CT
        STZ TM
.n1:    LD (Q+5)
        CMP #0xA0
        BNE .n2
        LD TM
        BNE .n3
        INC TM                    ; the end of the name: a quote, then spaces
        LD #0x22
        JMP .n2
.n3:    LD #0x20
.n2:    ST (P)
        ADDP #1
        ADDQ #1
        DEC CT
        BNE .n1
        LD TM
        BNE .n4
        LD #0x22
        ST (P)
.n4:    LQD PT2
        LPD PT
        ADDP #18
        LD (Q+2)
        TST #0x80
        BNE .c1
        LD #'*'
        ST (P)
.c1:    LD (Q+2)
        TST #0x40
        BEQ .c2
        LD #'<'
        ST (P+4)
.c2:    ADDP #1
        SPD PT
        LD (Q+2)
        AND #7
        CMP #5
        BCC .c3
        LD #0
.c3:    ST TM
        SHL
        ADD TM
        LQD PT
        LP #tnames
        PAX
        LPM
        ST (Q)
        LPM
        ST (Q+1)
        LPM
        ST (Q+2)
        LD #31
        ST WE
        STZ WP
        STZ WX
        RET
.free:  CALL lnew
        CALL nfree
        LD #2
        CALL bptr
        LD X0
        ST (P)
        LD X1
        ST (P+1)
        ADDP #2
        XPQ
        LP #blkfr
        LD #12
        ST CT
.f1:    LPM
        ST (Q)
        ADDQ #1
        DEC CT
        BNE .f1
        LD #32
        CALL bptr
        STZ (P)
        STZ (P+1)
        LD #33
        ST WE
        STZ WP
        LD #1
        ST WX                     ; the last line
        RET
.ld:    LD #18
        ST T
        LD WCL
        ST S
        CALL sect
        LD WCH
        QAX
        RET
blkfr:  .text "BLOCKS FREE."

nfree:  LP #BAM+4                 ; X0, X1 := free blocks, without track 18
        STZ X0
        STZ X1
        LD #1
        ST TM
.l:     LD TM
        CMP #18
        BEQ .s
        LD (P)
        ADD X0
        ST X0
        LD #0
        ADC X1
        ST X1
.s:     ADDP #4
        INC TM
        LD TM
        CMP #36
        BNE .l
        RET

; ------------------------------------------------------------------ commands
clrst:  STZ STN
        STZ STT
        STZ STS
        STZ SPTR
        RET

docmd:  CALL strip
        LD NLEN
        BEQ .r
        STZ UNS
        CALL clrst
        LD #0
        CALL nch
        ST TM
        LP #cmds
.l:     LPM
        BEQ .bad
        CMP TM
        BEQ .go
        ADDP #1
        JMP .l
.go:    LWP
        JPP
.bad:   LD #0x31
        JMP err
.r:     RET
cmds:   .word 'I', cinit, 'N', cnew, 'S', cscr, 'R', cren, 'C', ccopy, 'V', cval
        .word 'P', cpos, 'U', cuser, 'B', cblk, 'M', cmem, '&', unsup, 0
; a command that needs the processor of the drive
unsup:  LD #0x10
        ST UNS
        LD #0x31
        JMP err

cinit:  STZ MGEN
        JMP disk

; N:name{,id}
cnew:   CALL colon
        CALL name
        CALL newnm
        CALL disk
        LD WPR
        TST #2
        BEQ .a
        LD #0x26
        JMP err
.a:     LD NMX
        CALL nch
        CMP #','
        BEQ .id
        LP #BAM                   ; clear only: the disk must have the right format
        LD (P+2)
        CMP #0x41
        BEQ .bam
        LD #0x73
        JMP err
.id:    INC NMX
        LD NMX
        CALL nch
        ST N0
        INC NMX
        LD NMX
        CALL nch
        ST N1
        CALL clrch
        STZ PTRK
        LP #BAM
        LD N0
        ST (P+0xA2)
        LD N1
        ST (P+0xA3)
        ; all blocks: one byte 4BH, then 01H
        LD #1
        ST T
.t:     STZ S
.s:     CALL sect
        LD #0x4B
        ST (Q)
        LD #1
        ST CT
.f:     ADDQ #1
        LD #1
        ST (Q)
        INC CT
        BNE .f
        INC S
        LD PT2+1                  ; write the card block when both halves are done
        AND #1
        BNE .w
        CALL inrng
        BCS .s
        LD T                      ; the last block of a track can share its card block
        CMP #35
        BNE .nt
.w:     CALL blkwr
        CALL inrng
        BCS .s
.nt:    INC T
        LD T
        CMP #36
        BNE .t
.bam:   CALL clrch
        CALL newmap
        LP #BAM+0x90
        PTQ
        ADDQ #-5
        CALL wrname
        CALL .wr
        LD #1                     ; the first directory block: empty
        ST DSEC
        STZ DPOS
        CALL dirld
        STZ CT
        SQD PT2
.z:     STZ (Q)
        ADDQ #1
        INC CT
        BNE .z
        LQD PT2
        LD #0xFF
        ST (Q+1)
        CALL blkwr
        RET
.wr:    LP #BAM                   ; the fixed parts of block 18, 0
        LD #0xA0
        ST (P+0xA0)
        ST (P+0xA1)
        ST (P+0xA4)
        ST (P+0xA7)
        ST (P+0xA8)
        ST (P+0xA9)
        ST (P+0xAA)
        LD #'2'
        ST (P+0xA5)
        LD #0x41
        ST (P+0xA6)
        LP #BAM+0xAB
        LD #85
        ST CT
.y:     STZ (P)
        ADDP #1
        DEC CT
        BNE .y
        JMP bamsv
; a block map with all blocks free, except the first two of the directory
newmap: LP #BAM
        LD #18
        ST (P)
        LD #1
        ST (P+1)
        LD #0x41
        ST (P+2)
        STZ (P+3)
        LD #1
        ST T
.t:     CALL maxsec
        CALL bamp
        LD MX
        ST (P)
        LD #255
        ST (P+1)
        ST (P+2)
        LD MX                     ; 17 to 21 blocks: 1 to 5 bits in the last byte
        SUB #16
        ST CT
        LD #0
.b:     SEC
        ROL
        DEC CT
        BNE .b
        ST (P+3)
        INC T
        LD T
        CMP #36
        BNE .t
        LD #18
        ST T
        STZ S
        CALL use
        LD #1
        ST S
        JMP use

; S:name{,name}
cscr:   CALL colon
        CALL disk
        CALL wrok
        STZ CNT
.next:  CALL name
        LD NML
        BEQ .sk
        CALL find1
.l:     BCC .sk
        LD (Q+2)
        TST #0x40
        BNE .skip                 ; locked
        CALL inuse
        BCS .skip
        STZ (Q+2)
        LD (Q+3)
        ST OLDT
        LD (Q+4)
        ST OLDS
        LD (Q+0x15)
        ST N0
        LD (Q+0x16)
        ST N1
        CALL blkwr
        CALL .chain
        LD N0
        ST OLDT
        LD N1
        ST OLDS
        CALL .chain
        CALL bamsv
        INC CNT
.skip:  CALL findnx
        JMP .l
.sk:    LD NMX
        CALL nch
        BCC .end
        INC NMX
        CMP #','
        BEQ .next
.end:   STZ PTRK
        LD CNT
        ST T
        STZ S
        LD #1
        JMP setts
.chain: LD OLDT
        ST T
        LD OLDS
        ST S
        JMP frchn

; C = 1: the entry DSEC, DPOS is open for write or as a relative file
inuse:  LP #CH0
        LD #16
        ST CT
.l:     LD (P)
        CMP #2
        BEQ .c
        CMP #4
        BNE .n
.c:     LD (P+6)
        CMP DSEC
        BNE .n
        LD (P+7)
        CMP DPOS
        BNE .n
        SEC
        RET
.n:     ADDP #16
        DEC CT
        BNE .l
        CLC
        RET

; R:new=old
cren:   CALL two
        CALL find1
        BCS .ex
        CALL .old
        CALL find1
        BCC .nf
        CALL .new
        CALL wrname
        JMP blkwr
.ex:    LD #0x63
        JMP err
.nf:    LD #0x62
        JMP err
.old:   LD NMP
        ST N0
        LD NML
        ST N1
        LD N2
        ST NMP
        LD N3
        ST NML
        RET
.new:   LD N0
        ST NMP
        LD N1
        ST NML
        RET
; parses new=old: the new name in NMP and NML, the old one in N2 and N3
two:    CALL colon
        CALL name
        CALL newnm
        LD NMP
        ST N0
        LD NML
        ST N1
        LD NMX
        CALL nch
        CMP #'='
        BEQ .a
        LD #0x30
        JMP err
.a:     INC NMX
        CALL name
        LD NML
        BNE .b
        LD #0x34
        JMP err
.b:     LD NMP
        ST N2
        LD NML
        ST N3
        CALL cren.new
        CALL disk
        JMP wrok

; C:new=old{,old}
ccopy:  CALL two
        LD NMX
        ST FSAV
        CALL find1
        BCS cren.ex
        CALL cren.old
        CALL .src
        ST FTY
        CALL cren.new
        LP #0x6B0                 ; the new file
        SPD CHP
        CALL opwr.new
        LD #1
        ST CPY
.f:     CALL cren.old             ; each source
        CALL cren.back
        CALL .src
        LP #CH0+0xF0
        SPD CHP
        CALL oprd1
.b:     LP #CH0+0xF0
        SPD CHP
        CALL chload
        CALL peek
        LD CNT
        BEQ .e
        CALL adv
        CALL chsave
        LD CNT
        ST SLOT
        CALL .put
        LD SLOT
        CMP #2
        BNE .b
.e:     LP #CH0+0xF0
        SPD CHP
        CALL chload
        CALL chfree
        CALL chsave
        LD FSAV
        ST NMX
        CALL nch
        BCC .end
        CMP #','
        BNE .end
        INC NMX
        CALL name
        LD NMX
        ST FSAV
        LD NMP
        ST N2
        LD NML
        ST N3
        JMP .f
.end:   LP #0x6B0
        SPD CHP
        CALL chload
        STZ CPY
        CALL wclose
        JMP chsave
.put:   LP #0x6B0
        SPD CHP
        CALL chload
        LD #1
        ST INCH
        CALL putb
        STZ INCH
        JMP chsave
.src:   CALL find1                ; the source must be a closed file, not a relative one
        BCC cren.nf
        LD (Q+2)
        TST #0x80
        BNE .s1
        LD #0x60
        JMP err
.s1:    AND #7
        CMP #4
        BEQ doopen.mis
        ST TM
        LD (Q+3)
        ST T
        LD (Q+4)
        ST S
        LD TM
        RET
cren.back: LD N2
        ST NMP
        LD N3
        ST NML
        RET

; V: a new block map from the directory
cval:   CALL disk
        CALL wrok
        STZ MGEN                  ; after an error the old map is read again
        CALL newmap
        CALL dir1
.l:     LD DPOS
        BNE .e
        LD #18
        ST T
        LD DSEC
        ST S
        CALL use
        CALL dirld
.e:     LD (Q+2)
        BEQ .n
        TST #0x80
        BNE .f
        STZ (Q+2)                 ; a file that was not closed is removed
        CALL blkwr
        JMP .n
.f:     LD (Q+0x15)
        ST N0
        LD (Q+0x16)
        ST N1
        LD (Q+3)
        ST T
        LD (Q+4)
        ST S
        CALL .mark
        LD N0
        ST T
        LD N1
        ST S
        CALL .mark
.n:     CALL dirnx
        BCS .l
        CALL bamsv
        LD CGEN
        ST MGEN
        CALL clrch
        RET
.mark:  LD T
        BEQ .r
        CALL sect                 ; error 66 for a wrong link
        CALL bmask
        BNE .m
        LD #0x71                  ; two files use this block
        JMP errts
.m:     CALL use
        LD (Q)
        ST T
        LD (Q+1)
        ST S
        JMP .mark
.r:     RET

; M-W 77H 00H: the device number. Other memory commands are not supported
cmem:   LD #2
        CALL nch
        CMP #'W'
        BNE unsup
        LD #4
        CALL nch
        BNE unsup
        LD #3
        CALL nch
        CMP #0x77
        BEQ .a
        CMP #0x78
        BNE unsup
        LD #5
        CALL nch
        CMP #1
        BNE unsup
        LD #6
        CALL nch
        JMP .t
.a:     LD #5
        CALL nch
        ST TM
        CMP #3
        BCS unsup
        CMP #1
        BCC .r
        LD #6
        CALL nch
        ST DEVL
        LD TM
        CMP #2
        BNE .r
        LD #7
        CALL nch
.t:     ST DEVT
.r:     RET

cuser:  LD #1
        CALL nch
        AND #15
        CMP #1
        BEQ cu1
        CMP #2
        BEQ cu2
        CMP #9
        BEQ .ui
        CMP #10
        BNE unsup
.rs:    JMP dreset
.ui:    LD #2
        CALL nch
        BCC .rs
        CMP #'+'
        BEQ .p
        CMP #'-'
        BNE .rs
        LD #1
.s:     ST FAST
        LD DRV
        JMP sel
.p:     LD #0
        JMP .s

; decimal numbers N0 to N3 from position NMX on
nums:   LD #0
        ST N0
        ST N1
        ST N2
        ST N3
        LP #0xF00+N0
        PTQ
        LD #4
        ST CT
.sk:    LD NMX                    ; skip what is not a digit
        CALL nch
        BCC .r
        CALL .dig
        BCS .n
        INC NMX
        JMP .sk
.n:     LD (Q)                    ; x 10 + digit
        SHL
        ST TM
        SHL
        SHL
        ADD TM
        ADD MK
        ST (Q)
        INC NMX
        LD NMX
        CALL nch
        BCC .r
        CALL .dig
        BCS .n
        ADDQ #1
        DEC CT
        BNE .sk
.r:     RET
.dig:   CMP #'0'                  ; C = 1: MK := digit
        BCC .d
        CMP #'9'+1
        BCS .e
        SUB #'0'
        ST MK
        SEC
        RET
.e:     CLC
.d:     RET

; parameters: channel, drive, track, block. The channel must be a buffer
blkpar: LD #2
        ST NMX
blkp2:  CALL nums
        LD N2
        ST T
        LD N3
        ST S
bufch:  LD N0                     ; W := channel N0
        CMP #15
        BCS .n
        SWP
        PHA #hi(CH0)
        SPD CHP
        CALL chload
        LD WM
        CMP #3
        BNE .n
        RET
.n:     LD #0x70
        JMP err
cu1:    CALL blkpar
cu1a:   CALL disk1
        LD WB
        ST BPG
        CALL rdblk
        STZ WP
        LD #255
        ST WE
        STZ WF
        JMP chsave
cu2:    CALL blkpar
        CALL disk1
        CALL wrok
        LD WB
        ST BPG
        CALL wrblk
cu2a:   LD T                      ; a new map from the user
        CMP #18
        BNE .r
        LD S
        BNE .r
        CALL bamld
.r:     RET
; as disk, but the buffer channel must stay open
disk1:  LD MGEN
        CMP CGEN
        BEQ .r
        LD T
        ST OLDT
        LD S
        ST OLDS
        CALL mount                ; this closes all channels. Open this one again
        LD #1
        ST MK
        LD WB
        ST TM
.l:     LD TM
        BEQ .y
        DEC TM
        LD MK
        SHL
        ST MK
        JMP .l
.y:     LD MK
        ST BUSED
        LD #1
        ST OPENC
        LD #3
        ST WM
        CALL chsave
        LD OLDT
        ST T
        LD OLDS
        ST S
.r:     RET

; B-R B-W B-A B-F B-P
cblk:   LD #1
        CALL nch
        CMP #'-'
        BEQ .a
.bad:   LD #0x31
        JMP err
.a:     LD #3
        ST NMX
        LD #2
        CALL nch
        CMP #'P'
        BEQ .p
        CMP #'A'
        BEQ .al
        CMP #'F'
        BEQ .fr
        CMP #'R'
        BEQ .r
        CMP #'W'
        BEQ .w
        CMP #'E'
        BEQ unsup
        JMP .bad
.p:     CALL nums
        CALL bufch
        LD N1
        ST WP
        LD #255
        ST WE
        STZ WF
        JMP chsave
.r:     CALL blkp2                ; the first byte is the position of the last byte
        CALL cu1a
        LD #0
        CALL bptr
        LD (P)
        ST WE
        LD #1
        ST WP
        JMP chsave
.w:     CALL blkp2
        CALL disk1
        CALL wrok
        LD WP
        SUB #1
        ST TM
        LD #0
        CALL bptr
        LD TM
        ST (P)
        LD WB
        ST BPG
        CALL wrblk
        LD #1
        ST WP
        CALL chsave
        JMP cu2a
.par:   CALL nums                 ; drive, track, block
        CALL disk
        CALL wrok
        LD N1
        ST T
        LD N2
        ST S
        CALL inrng
        BCS .ok
        LD #0x66
        JMP errts
.ok:    RET
.fr:    CALL .par
        CALL free
        JMP bamsv
.al:    CALL .par
        CALL bmask
        BEQ .used
        CALL use
        JMP bamsv
.used:  CALL getsec               ; the next free block, not on track 18
        BCS .f1
.nt:    INC T
        STZ S
        LD T
        CMP #18
        BEQ .nt
        CMP #36
        BCC .used
        STZ T
.f1:    LD #0x65
        JMP errts

; ------------------------------------------------------------------ relative files
; P channel, record low, record high, position. Without a position, the 0DH of PRINT# counts as one
cpos:   LD #1
        CALL nch
        BCC .bad
        AND #15
        CMP #15
        BEQ .bad
        SWP
        PHA #hi(CH0)
        SPD CHP
        CALL chload
        LD WM
        CMP #4
        BNE .nc
        LD WX
        BEQ .a
        CALL rlend                ; finish a record that was partly written
.a:     LD #2
        CALL nch
        ST WRC
        LD #3
        CALL nchx
        ST WRH
        LD WRC                    ; records count from 1 for the user. 0 is as 1
        OR WRH
        BEQ .z
        LD WRC
        SUB #1
        ST WRC
        LD WRH
        SBC #0
        ST WRH
.z:     LD #4
        CALL nchx
        ST WP
        LD WP
        BEQ .c
        DEC WP
.c:     LD WP
        CMP WRL
        BCS .ovf
        CALL rlthere
        BCS chsave
        CALL chsave
        LD #0x50
        JMP err
.ovf:   STZ WP
        CALL chsave
        LD #0x51
        JMP err
.nc:    LD #0x70
        JMP err
.bad:   LD #0x30
        JMP err

rlopen: CALL find1
        BCC .new
        LD (Q+2)
        AND #7
        CMP #4
        BNE doopen.mis
        LD (Q+0x17)
        ST TM
        LD RECL
        BEQ .a
        CMP TM
        BEQ .a
        LD #0x50
        JMP err
.a:     CALL chnew
        LD #4
        ST WM
        LD DSEC
        ST WDS
        LD DPOS
        ST WDP
        LD (Q+0x15)
        ST WTY
        LD (Q+0x16)
        ST WF
        LD (Q+0x17)
        ST WRL
        LD #0xFF                  ; no block in the buffer
        ST WCH
        STZ INCH
        JMP chsave
.new:   LD RECL
        BNE .n1
        LD #0x62
        JMP err
.n1:    CMP #255
        BEQ .bad
        CALL newnm
        CALL wrok
        CALL need2
        CALL .chan
        ; the first side block
        CALL first
        BCC .full
        LD T
        ST WTY
        LD S
        ST WF
        CALL sect
        SQD PT2
        STZ CT
.z:     STZ (Q)
        ADDQ #1
        INC CT
        BNE .z
        LQD PT2
        LD #0x0F
        ST (Q+1)
        LD WRL
        ST (Q+3)
        LD WTY
        ST (Q+4)
        LD WF
        ST (Q+5)
        CALL blkwr
        CALL dirnew
        BCS .n2
        LD WTY
        ST T
        LD WF
        ST S
        CALL free
        CALL bamsv
.full:  LD #0x72
        JMP err
.bad:   LD #0x30
        JMP err
.n2:    CALL clrent
        CALL wrname
        LD #0x84
        ST (Q+2)
        LD WTY
        ST (Q+0x15)
        LD WF
        ST (Q+0x16)
        LD WRL
        ST (Q+0x17)
        LD #1
        ST (Q+0x1E)
        LD DSEC
        ST WDS
        LD DPOS
        ST WDP
        CALL blkwr
        STZ BKL                   ; the first data block
        STZ BKH
        CALL rladd
        CALL rlflush
        STZ INCH
        JMP chsave
.chan:  CALL chnew
        LD #4
        ST WM
        LD RECL
        ST WRL
        LD #0xFF
        ST WCH
        RET

; error 72 if there are less than two free blocks
need2:  CALL nfree
        LD X1
        BNE .r
        LD X0
        CMP #2
        BCS .r
        LD #0x72
        JMP err
.r:     RET

; X := record WRC x length + WP, then BKL, BKH := block, OFS := place in the block
rlcalc: STZ X0
        STZ X1
        STZ X2
        LD WRL
        ST TM
        LD #8
        ST CT
.m:     LD X0                     ; X := 2 X
        SHL
        ST X0
        LD X1
        ROL
        ST X1
        LD X2
        ROL
        ST X2
        LD TM
        SHL
        ST TM
        BCC .m1
        LD X0
        ADD WRC
        ST X0
        LD X1
        ADC WRH
        ST X1
        LD X2
        ADC #0
        ST X2
.m1:    DEC CT
        BNE .m
        LD X0
        ADD WP
        ST X0
        LD X1
        ADC #0
        ST X1
        LD X2
        ADC #0
        ST X2
; X / 254. C = 0: 720 blocks or more
rldiv:  LD X2                     ; 720 x 254 = 2CA60H
        CMP #3
        BCS .big
        STZ BKL
        STZ BKH
        ; 10 steps: subtract 254 x 512, 254 x 256 ... 254 x 1
        LD #0xFC
        ST Y1                     ; 1FC00H = 254 x 512. Y: X2 part, Y1, Y0
        STZ Y0
        LD #1
        ST SSO
        LD #10
        ST CT
.d:     LD X0
        SUB Y0
        LD X1
        SBC Y1
        LD X2
        SBC SSO
        BCC .no
        LD X0
        SUB Y0
        ST X0
        LD X1
        SBC Y1
        ST X1
        LD X2
        SBC SSO
        ST X2
        SEC
.no:    LD BKL
        ROL
        ST BKL
        LD BKH
        ROL
        ST BKH
        LD SSO
        SHR
        ST SSO
        LD Y1
        ROR
        ST Y1
        LD Y0
        ROR
        ST Y0
        DEC CT
        BNE .d
        LD X0
        ST OFS
        LD BKL                    ; 720 = 2D0H
        SUB #0xD0
        LD BKH
        SBC #2
        BCS .big
        SEC
        RET
.big:   CLC
        RET

; Q := pointer of data block BKL, BKH in its side block. C = 0: there is no such side block
; SSN := number of the side block, SSO := offset of the pointer
rlside: LD BKL
        ST X0
        LD BKH
        ST X1
        STZ SSN
.d:     LD X0                     ; / 120
        SUB #120
        ST TM
        LD X1
        SBC #0
        BCC .e
        ST X1
        LD TM
        ST X0
        INC SSN
        JMP .d
.e:     LD X0
        SHL
        ADD #0x10
        ST SSO
        LD WTY
        ST T
        LD WF
        ST S
        CALL sect
        LD SSN
        BEQ .f
        SHL
        QAX
        LD (Q+4)
        BEQ .n
        ST T
        LD (Q+5)
        ST S
        CALL sect
.f:     LD SSO
        QAX
        SEC
        RET
.n:     CLC
        RET

; block BKL, BKH into the buffer. C = 0: it does not exist
rlget:  CALL ready
        LD BKL
        CMP WCL
        BNE .l
        LD BKH
        CMP WCH
        BEQ .y
.l:     CALL rlflush
        CALL rlside
        BCC .r
        LD (Q)
        BEQ .n
        ST T
        LD (Q+1)
        ST S
        LD T
        ST WT
        LD S
        ST WS
        LD #0xFF
        ST WCH
        LD WB
        ST BPG
        CALL rdblk
        LD BKL
        ST WCL
        LD BKH
        ST WCH
.y:     SEC
.r:     RET
.n:     CLC
        RET
rlflush: LD WE                    ; writes a changed buffer
        BEQ .r
        STZ WE
        CALL wout
.r:     RET

; C = 1 if the record exists: its last byte is in the file. Keeps the state of W
rlthere: LD WP
        ST SLOT
        LD WRL
        SUB #1
        ST WP
        CALL rlcalc
        LD SLOT
        ST WP
        BCC .n
        CALL rlget
        BCC .r
        LD #0
        CALL bptr
        LD (P)
        BNE .y
        LD (P+1)                  ; last block: the record must end before its end
        SUB #2
        CMP OFS
        RET
.y:     SEC
.r:     RET
.n:     CLC
        RET

; P := byte WP of the record. C = 0: it does not exist
rlbyte: CALL rlcalc
        BCC .r
        CALL rlget
        BCC .r
        LD OFS
        ADD #2
        CALL bptr
        SEC
.r:     RET

; peek for a relative file
rlpeek: LD WX
        BEQ .a
        CALL rlend
.a:     LD WP
        BNE .b                    ; at the start of a record: does it exist?
        CALL rlthere
        BCC .miss
.b:     CALL rlbyte
        BCC .miss
        LD (P)
        ST B
        LD #1
        ST CNT
        ; last byte: only 00H follow in the record
        LD WP
        ST SLOT2
.l:     INC WP
        LD WP
        CMP WRL
        BCS .last
        CALL rlbyte
        BCC .last
        LD (P)
        BEQ .l
        LD SLOT2
        ST WP
        RET
.last:  LD SLOT2
        ST WP
        INC CNT
        RET
.miss:  LD #0x0D                  ; the drive sends 0DH and gives error 50
        ST B
        LD #2
        ST CNT
        LD #0x50
        JMP seterr
rladv:  LD CNT
        CMP #2
        BEQ .n
        INC WP
        RET
.n:     STZ WP                    ; the next record
        INC WRC
        BNE .r
        INC WRH
.r:     RET

; writes byte B into the record. The last byte signal ends the record
rlput:  CALL wrok
        LD WX
        CMP #2
        BEQ .full
        LD WX
        BNE .go
        CALL rlgrow               ; first byte: make the record
        LD #1
        ST WX
.go:    LD WP
        CMP WRL
        BCC .w
        LD #2
        ST WX
.full:  LD #0x51                  ; the rest of the data is lost
        CALL seterr
        JMP .e
.w:     LD B
        ST SLOT2
        CALL rlbyte
        LD SLOT2
        ST (P)
        LD #1
        ST WE
        INC WP
.e:     LD RXF
        TST #2
        BNE rlend
        RET
; fills the rest of the record with 00H and goes to the next one
rlend:  LD WX
        BEQ .r
        CMP #2
        BEQ .n
.l:     LD WP
        CMP WRL
        BCS .n
        CALL rlbyte
        STZ (P)
        LD #1
        ST WE
        INC WP
        JMP .l
.n:     STZ WX
        STZ WP
        INC WRC
        BNE .f
        INC WRH
.f:     CALL rlflush
.r:     RET
rlclose: CALL ready
        CALL rlend
        CALL rlflush
        JMP chfree

; adds blocks until the record exists
rlgrow: CALL rlthere
        BCS .r
        LD WP
        ST SLOT
        LD WRL
        SUB #1
        ST WP
        CALL rlcalc
        LD SLOT
        ST WP
        BCS .a
        LD #0x52
        JMP err
.a:     LD BKL                    ; the wanted block
        ST N0
        LD BKH
        ST N1
        STZ BKL                   ; look for the first missing block
        STZ BKH
.s:     CALL rlside
        BCC .add
        LD (Q)
        BEQ .add
        CALL .inc
        JMP .s
.add:   CALL rladd
        LD N0
        CMP BKL
        BNE .more
        LD N1
        CMP BKH
        BEQ .r
.more:  CALL .inc
        JMP .add
.inc:   INC BKL
        BNE .i
        INC BKH
.i:     RET
.r:     RET

; adds data block BKL, BKH to the file, filled with empty records. It is then in the buffer
rladd:  CALL rlflush
        LD #10
        ST SINC
        LD BKL
        OR BKH
        BNE .nx
        CALL first
        BCS .got
        JMP .full
.nx:    CALL rlside               ; with a new side block, two blocks must be free
        BCS .n0
        CALL need2
.n0:    LD BKL                    ; after the block before
        SUB #1
        ST BKL
        LD BKH
        SBC #0
        ST BKH
        CALL rlget
        LD WT
        ST T
        LD WS
        ST S
        INC BKL
        BNE .n1
        INC BKH
.n1:    CALL nextts
        BCS .n2
.full:  LD #0x72
        JMP err
.n2:    LD #0                     ; link it to the block before
        CALL bptr
        LD T
        ST (P)
        LD S
        ST (P+1)
        LD T
        ST OLDT
        LD S
        ST OLDS
        CALL wout
        LD OLDT
        ST T
        LD OLDS
        ST S
.got:   LD T
        ST WT
        LD S
        ST WS
        LD BKL
        ST WCL
        LD BKH
        ST WCH
        ; MK := place in the record of the first byte: (block x 254) mod length
        LD BKL
        ST X0
        LD BKH
        ST X1
        STZ MK
        LD #254
.st:    CMP WRL
        BCC .st1
        SUB WRL
        JMP .st
.st1:   ST TM
.mod:   LD X0
        OR X1
        BEQ .fill
        LD X0
        SUB #1
        ST X0
        LD X1
        SBC #0
        ST X1
        LD MK
        ADD TM
        BCS .big
        CMP WRL
        BCC .m1
.big:   SUB WRL
.m1:    ST MK
        JMP .mod
.fill:  LD #0
        CALL bptr
        STZ (P)
        LD #1                     ; the end: the last byte of the last whole record
        ST (P+1)
        SPD PT2
        LD #2
        ST CT
        ADDP #2
.f:     LD MK
        BNE .f0
        LD #0xFF
        ST (P)
        JMP .f1
.f0:    STZ (P)
.f1:    INC MK
        LD MK
        CMP WRL
        BNE .f2
        STZ MK
        SPD PT
        LPD PT2
        LD CT
        ST (P+1)
        LPD PT
.f2:    ADDP #1
        INC CT
        BNE .f
        LD #1
        ST WE
        ; the pointer in the side block
        CALL rlside
        BCS .p
        CALL rlnewss
        CALL rlside
.p:     LD WT
        ST (Q)
        LD WS
        ST (Q+1)
        SQD PT2                   ; back to the start of the side block
        STZ PT2
        LQD PT2
        LD SSO
        ADD #1
        ST (Q+1)
        CALL blkwr
        LD BKL                    ; the first data block goes into the directory entry
        OR BKH
        BNE cntup
        CALL wdir
        LD WT
        ST (Q+3)
        LD WS
        ST (Q+4)
        JMP cntup.i
; one more block in the directory entry
cntup:  CALL wdir
.i:
        INC (Q+0x1E)
        BNE .c
        INC (Q+0x1F)
.c:     JMP blkwr
wdir:   LD WDS                    ; Q := directory entry of the channel
        ST DSEC
        LD WDP
        ST DPOS
        JMP dirld

; adds side block SSN
rlnewss: LD WT
        ST T
        LD WS
        ST S
        CALL nextts
        BCC rladd.full
        LD T
        ST N2
        LD S
        ST N3
        ; the new side block: a copy of the first one without data pointers
        LD WTY
        ST T
        LD WF
        ST S
        CALL sect
        LD SSN                    ; its place goes into the first one
        SHL
        QAX
        LD N2
        ST (Q+4)
        LD N3
        ST (Q+5)
        CALL blkwr
        LD WTY                    ; keep the table of the side blocks
        ST T
        LD WF
        ST S
        CALL sect
        LP #NBUF
        LD #12
        ST CT
.c:     LD (Q+4)
        ST (P)
        ADDP #1
        ADDQ #1
        DEC CT
        BNE .c
        LD N2
        ST T
        LD N3
        ST S
        CALL sect
        SQD PT2
        STZ CT
.z:     STZ (Q)
        ADDQ #1
        INC CT
        BNE .z
        LQD PT2
        LD #0x0F
        ST (Q+1)
        LD SSN
        ST (Q+2)
        LD WRL
        ST (Q+3)
        CALL .tab
        CALL blkwr
        ; all others get the table, the last one also the link
        STZ Y0
        LD SSN
        ST CT2
.o:     LD Y0
        SHL
        ADD #lo(NBUF)
        PHA #hi(NBUF)
        LD (P)
        ST T
        LD (P+1)
        ST S
        CALL sect
        CALL .tab
        LD Y0
        ADD #1
        CMP SSN
        BNE .o1
        LD N2
        ST (Q)
        LD N3
        ST (Q+1)
.o1:    CALL blkwr
        INC Y0
        DEC CT2
        BNE .o
        JMP cntup
.tab:   SQD PT2
        LP #NBUF
        LD #12
        ST CT
.t:     LD (P)
        ST (Q+4)
        ADDP #1
        ADDQ #1
        DEC CT
        BNE .t
        LQD PT2
        RET

; ------------------------------------------------------------------ status
; ends the operation with status A. errts keeps track and block
err:    STZ T
        STZ S
errts:  CALL setts
        LD INCH
        BEQ .a
        CALL chfree
        CALL chsave
.a:     LD CPY
        BEQ .b
        STZ CPY
        LP #0x6B0
        SPD CHP
        CALL .fr
        LP #CH0+0xF0
        SPD CHP
        CALL .fr
.b:     STZ INCH
        STZ ROLE
        STZ LMODE
        JMP main
.fr:    CALL chload
        CALL chfree
        JMP chsave
; sets the status and goes on
seterr: STZ T
        STZ S
setts:  ST STN
        LD T
        ST STT
        LD S
        ST STS
        STZ SPTR
        RET

; the status text
mkstat: LP #STXT
        PTQ
        LD STN
        SWP
        AND #15
        ADD #'0'
        CALL .put
        LD STN
        AND #15
        ADD #'0'
        CALL .put
        CALL .comma
        LP #msgs
.f:     LPM                       ; the first text whose number is not lower
        CMP STN
        BCS .y
.s:     LPM
        BNE .s
        JMP .f
.y:     LPM
        BEQ .d
        CALL .put
        JMP .y
.d:     CALL .comma
        LD STT
        CALL .dec
        CALL .comma
        LD STS
        CALL .dec
        LD #0x0D
        CALL .put
        TQA
        SUB #lo(STXT)
        ST SLEN
        LD #1
        ST SPTR
        RET
.comma: LD #','
.put:   ST (Q)
        ADDQ #1
        RET
.dec:   ST TM                     ; two or three digits
        LD #'0'
        ST CT
        LD TM
        CMP #100
        BCC .t
.h:     SUB #100
        INC CT
        CMP #100
        BCS .h
        ST TM
        LD CT
        CALL .put
        LD #'0'
        ST CT
        LD TM
.t:     CMP #10
        BCC .u
        SUB #10
        INC CT
        JMP .t
.u:     ST TM
        LD CT
        CALL .put
        LD TM
        ADD #'0'
        JMP .put

; texts: the highest number for the text, characters, 0
msgs:   .word 0x00
        .text " OK"
        .word 0, 0x01
        .text "FILES SCRATCHED"
        .word 0, 0x24
        .text "READ ERROR"
        .word 0, 0x25
        .text "WRITE ERROR"
        .word 0, 0x26
        .text "WRITE PROTECT ON"
        .word 0, 0x27
        .text "READ ERROR"
        .word 0, 0x28
        .text "WRITE ERROR"
        .word 0, 0x29
        .text "DISK ID MISMATCH"
        .word 0, 0x34
        .text "SYNTAX ERROR"
        .word 0, 0x39
        .text "FILE NOT FOUND"
        .word 0, 0x50
        .text "RECORD NOT PRESENT"
        .word 0, 0x51
        .text "OVERFLOW IN RECORD"
        .word 0, 0x52
        .text "FILE TOO LARGE"
        .word 0, 0x60
        .text "WRITE FILE OPEN"
        .word 0, 0x61
        .text "FILE NOT OPEN"
        .word 0, 0x62
        .text "FILE NOT FOUND"
        .word 0, 0x63
        .text "FILE EXISTS"
        .word 0, 0x64
        .text "FILE TYPE MISMATCH"
        .word 0, 0x65
        .text "NO BLOCK"
        .word 0, 0x67
        .text "ILLEGAL TRACK OR SECTOR"
        .word 0, 0x70
        .text "NO CHANNEL"
        .word 0, 0x71
        .text "DIR ERROR"
        .word 0, 0x72
        .text "DISK FULL"
        .word 0, 0x73
        .text "CBM DOS V2.6 1541"
        .word 0, 0xFF
        .text "DRIVE NOT READY"
        .word 0

; number of the first block of each track
trk1:   .word 0
        .word 0, 21, 42, 63, 84, 105, 126, 147, 168, 189, 210, 231, 252, 273, 294, 315, 336
        .word 357, 376, 395, 414, 433, 452, 471
        .word 490, 508, 526, 544, 562, 580
        .word 598, 615, 632, 649, 666
