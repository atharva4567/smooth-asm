; What the measuring thread hands to the panels: a whole block of numbers at a time.
%ifndef STATS_INC
%define STATS_INC
LOG equ 60                  ; seconds that are remembered
TOP equ 6
MOST_DISKS equ 26

; A program and how much it takes, all its processes together
struc USED
.rec: resq 1
.memory: resq 1
.cpu: resd 1                ; 0 to 1
.pad: resd 1
endstruc
struc DISK
.free: resq 1
.total: resq 1
.letter: resq 1             ; one character and a zero
.label: resw 64
endstruc
struc STATS
.asked: resd 1              ; which opening of a panel `top` was measured for
.top_n: resd 1
.disks_n: resd 1
.pad: resd 1
.down: resq 1               ; bytes per second
.up: resq 1
.top: resb USED_size * TOP
.disks: resb DISK_size * MOST_DISKS
.down_log: resd LOG
.up_log: resd LOG
endstruc

; What a panel wants to be measured
WANT_NOTHING equ 0
WANT_CPU equ 1
WANT_MEMORY equ 2
WANT_DISKS equ 3

; An app and the seconds it was in front on a day
struc SPENT
.day: resd 1                ; since 1601, as Windows counts
.secs: resd 1
.app: resq 1
endstruc

%endif
