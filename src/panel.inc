; A panel: what opens above the bar. Each module makes its own and exports it as `panel_name`.
%ifndef PANEL_INC
%define PANEL_INC
struc PANEL
.size: resq 1               ; rcx: where its width and height go (two numbers), xmm1: height of the screen, xmm2: its width
.draw: resq 1               ; paints the part that stays, inside `p_area`; for a part that scrolls sets `body_r`, `body_h`
.body: resq 1               ; paints what scrolls, inside `p_area`; 0 for none
.act: resq 1                ; an act of its own: ecx: act, rdx: data, xmm2: value of a slider → eax: one of the answers; 0 for none
.open: resq 1               ; called before it is seen for the first time, and when it goes; 0 for nothing
.close: resq 1
.topics: resd 1             ; it is painted again when one of these has changed
.from: resd 1               ; the island it grows out of, or one of the two below
.round: resd 1              ; corners
.pad: resd 1
endstruc
ABOVE equ -1                ; floats above the island that opened it
MIDDLE equ -2               ; in the middle of the screen

; What an act of a panel asks for
NOTHING equ 0
PAINT equ 1                 ; paint it again
LAY equ 2                   ; the same, and its size may have changed
SHUT equ 3                  ; close it

; What `changed` can be told; bits
TP_STATS equ 1
TP_SOUND equ 2
TP_NET equ 4
TP_POWER equ 8
TP_MEDIA equ 16
TP_LISTS equ 32             ; clipboard history, to-dos
TP_NOTES equ 64
TP_WEATHER equ 128
TP_APPS equ 256
TP_CLOCK equ 512            ; every second
TP_SETTINGS equ 1024
TP_FEEDS equ 2048           ; GitHub, AI limits
TP_TIMER equ 4096
TP_WALL equ 8192
TP_SCREEN equ 0x4000        ; screen time
TP_BAR equ 0x40000000       ; an island looks different

; A line of text that can be written into
struc FIELD
.n: resd 1                  ; letters
.caret: resd 1
.secret: resd 1             ; 1 for a password
.pad: resd 1
.text: resw 256
endstruc

; panel_ name, topics, from, corners [, body] : needs name_size, name_draw, name_act; name_body with a body
%macro panel_ 4-5
section .data
align 8
global panel_%1
panel_%1: dq %1_size, %1_draw
%if %0 == 5
 dq %1_body
%else
 dq 0
%endif
 dq %1_act, %1_open, %1_close
 dd %2, %3, __float32__(%4), 0
section .text
%endmacro
; nothing_ name: a procedure that does nothing
%macro nothing_ 1
%1:
 xor eax, eax
 ret
%endmacro

%ifndef PANEL_OWN
extern body_r, body_h, field_on, spot_last, demo_on
%ifndef LIVE_OWN
extern input_w
%endif
extern ui_card, ui_meter, ui_bead, ui_slider, ui_toggle, ui_icon_button, ui_press, ui_segments, ui_input, ui_empty, ui_title, cell
extern field_set, menu_item, menu_bad, menu_line, menu_ask, menu_to, menu_data
%endif
%ifndef WORK_OWN
extern changed, spawn, ro_statics, ro_wait, ro_result, from_hs, own_dir, own_file, file_read, file_write, to_utf8, from_utf8
%endif
; last_ field, value: more about the SPOT made last. Changes rax; the value is a register or a plain number.
%macro last_ 2
 call spot_last
%ifidni %1, tip
 mov [rax + SPOT.tip], %2
%elifidni %1, alt
 mov dword [rax + SPOT.alt], %2
%elifidni %1, altdata
 mov [rax + SPOT.altdata], %2
%else
 mov dword [rax + SPOT.%1], %2
%endif
%endmacro
%endif
