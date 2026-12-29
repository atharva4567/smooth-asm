; Start and search are one panel: typing turns the first into the second.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
extern ui_plate, ui_gem, ui_field, ui_picture, ui_button, ui_letter, spot, p_icon, p_area, measure, minus, p_sees, wlen, rgb, p_stroke, alpha

COLS equ 6
ROWS equ 7
MOST_RECENT equ 6

section .bss
global body_r, body_h, ring_r, scroll_y
alignb 16
body_r: resd 4              ; where the part that scrolls goes
ring_r: resd 4              ; the frame around the chosen hit; no width for none
body_h: resd 1              ; how tall it is
scroll_y: resd 1

section .text
; Rows for eax things, %1 in each → eax. Changes ecx, edx.
%macro rows_ 1
 mov ecx, %1
 lea eax, [eax + ecx - 1]
 xor edx, edx
 div ecx
%endmacro
; eax: how many recent files are shown
recents:
 mov eax, [recent_n]
 cmp eax, MOST_RECENT
 jbe .out
 mov eax, MOST_RECENT
.out:
 ret

; Height of the panel, its size at rcx. xmm1: height of the screen, xmm2: its width
proc start_size
 local %$h
 local %$w
 begin
 mov rbx, rcx
 movss [%$h], xmm1
 movss [%$w], xmm2
 cmp word [typed], 0
 je .start
 mf [rbx], [%$w], sub, 24.0, min, 800.0
 mov eax, [hits_n]
 cmp eax, ROWS
 jbe .few
 mov eax, ROWS
.few:
 cvtsi2ss xmm0, eax
 mfop xmm0, mul, 50.0
 mfop xmm0, max, 300.0
 mfop xmm0, add, 128.0
 movss [rbx + 4], xmm0
 jmp .out
.start:
 ff [rbx], 640.0
 mov eax, [pins_n]
 rows_ COLS
 test eax, eax
 jnz .one
 inc eax
.one:
 cmp eax, 3
 jbe .pins
 mov eax, 3
.pins:
 cvtsi2ss xmm3, eax
 mfop xmm3, mul, 92.0
 mfop xmm3, add, 30.0
 call recents
 rows_ 2
 test eax, eax
 jz .apps
 cvtsi2ss xmm0, eax
 mfop xmm0, mul, 48.0
 mfop xmm0, add, 34.0
 addss xmm3, xmm0
.apps:
 cmp dword [apps_n], 0
 je .sum
 mfop xmm3, add, 254.8
.sum:
 mfop xmm3, add, 146.0
 mf xmm0, [%$h], sub, 24.0
 minss xmm3, xmm0
 movss [rbx + 4], xmm3
.out:
 leave_
endproc

; A round button in the corner: strip rcx, icon edx, act r8d, label r9
proc corner
 local %$r, 16
 begin
 mov rbx, rcx
 mov esi, edx
 mov edi, r8d
 mov r12, r9
 middle rbx, 36.0, 36.0, %$r
 call_ p_icon, rsi, &%$r, 1500, &c_dim
 mov dword [%$r + 8], __float32__(36.0)
 call_ spot, &%$r, rdi, 0, r12, dword [.round]
 leave_
[section .rdata]
align 4
.round: dd 18.0
__?SECT?__
endproc

; The part that stays, for the panel that is being painted
proc start_draw
 local %$a, 16
 local %$top, 16
 local %$foot, 16
 local %$me, 16
 local %$pic, 16
 local %$c
 begin
 ff [ring_r + 8], 0.0
 inset_ p_area, 18.0, 18.0, %$a
 cut top, %$a, 48.0, %$top
 lea rcx, [%$top]
 call ui_field
 cut top, %$a, 12.0, _
 cmp word [typed], 0
 je .start
 ff [body_r + 8], 0.0
 lea rcx, [%$a]
 call results
 jmp .out
.start:
 cut bottom, %$a, 40.0, %$foot
 cut bottom, %$a, 10.0, _
 copy_ body_r, %$a
 ; How tall all of it is
 mov eax, [pins_n]
 rows_ COLS
 test eax, eax
 jnz .one
 inc eax
.one:
 cvtsi2ss xmm3, eax
 mfop xmm3, mul, 92.0
 mfop xmm3, add, 30.0
 call recents
 rows_ 2
 test eax, eax
 jz .apps
 cvtsi2ss xmm0, eax
 mfop xmm0, mul, 48.0
 mfop xmm0, add, 34.0
 addss xmm3, xmm0
.apps:
 mov eax, [apps_n]
 rows_ COLS
 test eax, eax
 jz .sum
 cvtsi2ss xmm0, eax
 mfop xmm0, mul, 92.0
 mfop xmm0, add, 34.0
 addss xmm3, xmm0
.sum:
 movss [body_h], xmm3
 cmp dword [power_open], 0
 jne .power
 cut left, %$foot, 260.0, %$me
 mf [%$pic + 4], [%$me + 12], mul, 0.5, add, [%$me + 4], sub, 15.0
 mov eax, [%$me]
 mov [%$pic], eax
 ff [%$pic + 8], 30.0
 ff [%$pic + 12], 30.0
 lf xmm1, 15.0
 call_ ui_gem, &%$pic, _, &c_accent
 mov rsi, [user]
 movzx ecx, word [rsi]
 inv CharUpperW, rcx
 movzx eax, ax
 mov [%$c], rax
 text_ &%$c, &%$pic, 1350, 600 | CENTER, &c_on_accent
 inset_ %$me, -4.0, 1.0, %$top
 lw r8, "ms-settings:yourinfo"
 lw r9, "Account settings"
 mov dword [%$c], __float32__(16.0)
 call_ spot, &%$top, A_OPEN, r8, r9, dword [%$c]
 cut left, %$me, 40.0, _
 text_ rsi, &%$me, 1300, 600, &c_text
 cut right, %$foot, 40.0, %$me
 lw r9, "Power"
 call_ corner, &%$me, 0xE7E8, A_POWER, r9
 cut right, %$foot, 40.0, %$me
 lw r9, "Lock"
 call_ corner, &%$me, 0xE72E, A_LOCK, r9
 cut right, %$foot, 40.0, %$me
 lw r9, "Windows settings"
 call_ corner, &%$me, 0xE713, A_OPEN, r9
 mov rax, [view]
 test rax, rax
 jz .out
 mov ecx, [rax + VIEW.n]
 dec ecx
 imul ecx, SPOT_size
 add rcx, [rax + VIEW.items]
 lw rdx, "ms-settings:"
 mov [rcx + SPOT.data], rdx
 jmp .out
.power:
 ; So that no single click turns the computer off
 cut bottom, %$foot, 36.0, %$top
 lea rsi, [.ways]
.way:
 cmp qword [rsi], 0
 je .out
 cut left, %$top, 112.0, %$me
 call_ ui_button, &%$me, [rsi], [rsi + 8], 0, 0
 cut left, %$top, 11.0, _
 add rsi, 16
 jmp .way
.out:
 leave_
extern view
[section .rdata]
align 8
; Back is where the button for all this was: a second click by mistake must not end anything.
.ways: dq .shut, A_SHUT, .again, A_RESTART, .out_, A_SIGN_OUT, .sleep, A_SLEEP, .back, A_BACK, 0
wide .back, W("Back")
wide .sleep, W("Sleep")
wide .out_, W("Sign out")
wide .again, W("Restart")
wide .shut, W("Shut down")
__?SECT?__
endproc

; Record rcx as a tile in rectangle rdx
proc tile
 local %$q, 16
 local %$r, 16
 begin
 mov rbx, rcx
 inset_ rdx, 4.0, 3.0, %$q
 call_ spot, &%$q, A_LAUNCH, rbx, [rbx + REC.name], dword [.round]
 mf [%$r], [%$q + 8], mul, 0.5, add, [%$q], sub, 20.0
 mf [%$r + 4], [%$q + 4], add, 12.0
 ff [%$r + 8], 40.0
 ff [%$r + 12], 40.0
 call_ ui_picture, rbx, &%$r
 mf [%$r], [%$q], add, 5.0
 mf [%$r + 4], [%$q + 4], add, [%$q + 12], sub, 28.0
 mf [%$r + 8], [%$q + 8], sub, 10.0
 ff [%$r + 12], 20.0
 text_ [rbx + REC.name], &%$r, 1200, 400 | CENTER, &c_text
 leave_
[section .rdata]
align 4
.round: dd 16.0
__?SECT?__
endproc

; Tiles from rectangle rcx down: edx of them; r8: a list of records, or of their places if r9d is set
proc tiles
 local %$row, 16
 local %$cell, 16
 begin
 mov rbx, rcx
 mov r12d, edx
 mov r13, r8
 mov r14d, r9d
 xor esi, esi
.row:
 cmp esi, r12d
 jae .out
 cut top, rbx, 92.0, %$row
 xor edi, edi
.cell:
 copy_ %$cell, %$row
 mf [%$cell + 8], [%$row + 8], div, 6.0
 cvtsi2ss xmm0, edi
 mulss xmm0, [%$cell + 8]
 addss xmm0, [%$row]
 movss [%$cell], xmm0
 imul ecx, esi, REC_size
 add rcx, r13
 test r14d, r14d
 jz .record
 mov rcx, [r13 + rsi * 8]
.record:
 lea rdx, [%$cell]
 call tile
 inc esi
 inc edi
 cmp esi, r12d
 jae .out
 cmp edi, COLS
 jb .cell
 jmp .row
.out:
 leave_
endproc
; A small heading: text rdx in a strip of rectangle rcx, r8: its height
proc heading
 local %$r, 16
 local %$h
 begin
 mov rsi, rdx
 movss [%$h], xmm2
 cut top, rcx, [%$h], %$r
 inset_ %$r, 6.0, 0.0, %$r
 text_ rsi, &%$r, 1300, 600, &c_dim
 leave_
endproc

; The part that scrolls
proc start_body
 local %$a, 16
 local %$row, 16
 local %$r, 16
 local %$i, 16
 local %$n
 begin
 copy_ %$a, p_area
 lw rdx, "Pinned"
 lf xmm2, 30.0
 call_ heading, &%$a
 cmp dword [pins_n], 0
 jne .pins
 cut top, %$a, 92.0, %$r
 inset_ %$r, 6.0, 0.0, %$r
 lw r12, "Pin apps to the Windows taskbar to see them here"
 text_ r12, &%$r, 1300, 400, &c_faint
.pins:
 call_ tiles, &%$a, dword [pins_n], &pins, 1
 call recents
 mov [%$n], eax
 test eax, eax
 jz .apps
 lw rdx, "Recent"
 lf xmm2, 34.0
 call_ heading, &%$a
 xor esi, esi
.file:
 cmp esi, [%$n]
 jae .apps
 test esi, 1
 jnz .same
 cut top, %$a, 48.0, %$row
.same:
 copy_ %$r, %$row
 mf [%$r + 8], [%$row + 8], sub, 6.0, mul, 0.5
 test esi, 1
 jz .first
 mf [%$r], [%$row], add, [%$r + 8], add, 6.0
.first:
 inset_ %$r, 2.0, 2.0, %$r
 imul ebx, esi, REC_size
 lea rcx, [recent]
 add rbx, rcx
 call_ spot, &%$r, A_OPEN, [rbx + REC.id], [rbx + REC.name], dword [.round]
 cut left, %$r, 8.0, _
 cut left, %$r, 28.0, %$i
 middle %$i, 26.0, 26.0, %$i
 call_ ui_picture, rbx, &%$i
 cut left, %$r, 10.0, _
 text_ [rbx + REC.name], &%$r, 1250, 400, &c_text
 inc esi
 jmp .file
.apps:
 cmp dword [apps_n], 0
 je .out
 lw rdx, "All apps"
 lf xmm2, 34.0
 call_ heading, &%$a
 call_ tiles, &%$a, dword [apps_n], [apps], 0
.out:
 leave_
[section .rdata]
align 4
.round: dd 12.0
__?SECT?__
endproc

; The picture of hit rcx in rectangle rdx
proc hit_picture
 begin
 mov rbx, rcx
 mov rsi, rdx
 cmp qword [rbx + HIT.rec], 0
 je .glyph
 call_ ui_picture, [rbx + HIT.rec], rsi
 jmp .out
.glyph:
 mf xmm0, [rsi + 12], mul, 56.0
 cvtss2si r8d, xmm0
 mov ecx, [rbx + HIT.glyph]
 call_ p_icon, rcx, rsi, r8, &c_text
.out:
 leave_
endproc

; What was found, in rectangle rcx
proc results
 local %$a, 16
 local %$foot, 16
 local %$side, 16
 local %$r, 16
 local %$q, 16
 local %$w
 begin
 copy_ %$a, rcx
 cut bottom, %$a, 20.0, %$foot
 lea rsi, [.keys]
.key:
 mov rbx, [rsi]
 test rbx, rbx
 jz .keyed
 call_ measure, rbx, 1100, 600
 mfop xmm0, add, 12.0
 movss [%$w], xmm0
 cut left, %$foot, [%$w], %$r
 lf xmm1, 6.0
 call_ ui_plate, &%$r, _, &c_track
 text_ rbx, &%$r, 1100, 600 | CENTER, &c_dim
 cut left, %$foot, 7.0, _
 call_ measure, [rsi + 8], 1150, 400
 mfop xmm0, add, 18.0
 movss [%$w], xmm0
 cut left, %$foot, [%$w], %$r
 text_ [rsi + 8], &%$r, 1150, 400, &c_faint
 add rsi, 16
 jmp .key
.keyed:
 cut bottom, %$a, 12.0, _
 mf [%$w], [%$a + 8], mul, 0.4
 cut right, %$a, [%$w], %$side
 cut right, %$a, 14.0, _
 xor esi, esi
.hit:
 cmp esi, [hits_n]
 jae .listed
 cmp esi, ROWS
 jae .listed
 cut top, %$a, 50.0, %$r
 call_ found, &%$r, rsi
 inc esi
 jmp .hit
.listed:
 mov eax, [chosen]
 cmp eax, [hits_n]
 jae .out
 imul ebx, eax, HIT_size
 lea rcx, [hits]
 add rbx, rcx
 lf xmm1, 18.0
 call_ ui_plate, &%$side, _, &c_card
 inset_ %$side, 14.0, 16.0, %$side
 cut top, %$side, 62.0, %$r
 middle %$r, 58.0, 58.0, %$r
 call_ hit_picture, rbx, &%$r
 cut top, %$side, 10.0, _
 cut top, %$side, 24.0, %$r
 text_ [rbx + HIT.title], &%$r, 1600, 600 | CENTER, &c_text
 cut top, %$side, 20.0, %$r
 mov rsi, [rbx + HIT.sub]
 test rsi, rsi
 jnz .sub
 mov rsi, [rbx + HIT.kind]
.sub:
 text_ rsi, &%$r, 1200, 400 | CENTER, &c_dim
 cut top, %$side, 12.0, _
 cut top, %$side, 36.0, %$r
 lw rdx, "Open"
 mov r9d, [chosen]
 call_ ui_button, &%$r, rdx, A_HIT, r9, 1
.out:
 leave_
[section .rdata]
align 8
.keys: dq .enter, .open, .arrows, .choose, .esc, .close, 0
wide .enter, W("Enter")
wide .open, W("Open")
wide .arrows, W("↑ ↓")
wide .choose, W("Choose")
wide .esc, W("Esc")
wide .close, W("Close")
__?SECT?__
endproc

; One line of what was found: rectangle rcx, number edx
proc found
 local %$q, 16
 local %$r, 16
 local %$i, 16
 local %$w
 begin
 mov esi, edx
 inset_ rcx, 0.0, 1.5, %$q
 imul ebx, esi, HIT_size
 lea rcx, [hits]
 add rbx, rcx
 cmp esi, [chosen]
 jne .plain
 copy_ ring_r, %$q
.plain:
 call_ spot, &%$q, A_HIT, rsi, [rbx + HIT.title], dword [.round]
 inset_ %$q, 10.0, 0.0, %$r
 cut left, %$r, 30.0, %$i
 middle %$i, 28.0, 28.0, %$i
 call_ hit_picture, rbx, &%$i
 cut left, %$r, 12.0, _
 call_ measure, [rbx + HIT.kind], 1150, 400
 mfop xmm0, add, 4.0
 movss [%$w], xmm0
 cut right, %$r, [%$w], %$i
 text_ [rbx + HIT.kind], &%$i, 1150, 400 | RIGHT, &c_faint
 cut right, %$r, 8.0, _
 mov rsi, [rbx + HIT.sub]
 test rsi, rsi
 jnz .two
 text_ [rbx + HIT.title], &%$r, 1350, 600, &c_text
 jmp .out
.two:
 cut top, %$r, 5.0, _
 cut top, %$r, 20.0, %$i
 text_ [rbx + HIT.title], &%$i, 1350, 600, &c_text
 mf [%$i + 4], [%$q + 4], add, 24.0
 ff [%$i + 12], 17.0
 text_ rsi, &%$i, 1150, 400, &c_dim
.out:
 leave_
[section .rdata]
align 4
.round: dd 13.0
__?SECT?__
endproc
