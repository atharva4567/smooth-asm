; The page about sound: what plays through what, and how loud each program is.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "sound.inc"
extern p_area, p_icon, spot, minus, ui_plate, ui_picture, alpha, percent, wjoin, wkeep, app_of, extra, extra_n, wake
extern panel_quick

A_OUTPUT equ A_OWN          ; id
A_APP_MUTE equ A_OWN + 1    ; program
A_APP equ A_OWN + 2         ; program; dragged

panel_ sound, TP_SOUND | TP_APPS, I_STATUS, 28.0, body

section .text
proc sound_open
 begin
 call_ sound_watch, 1
 leave_
endproc
proc sound_close
 begin
 call_ sound_watch, 0
 leave_
endproc

; How tall the part that scrolls is → xmm0
sound_height:
 mov rax, [heard]
 mov ecx, [rax + HEARD.outputs_n]
 imul ecx, ecx, 44
 mov eax, [rax + HEARD.sessions_n]
 cmp eax, 1
 adc eax, 0                 ; a line says when there are none
 imul eax, eax, 56
 lea eax, [rax + rcx + 28 + 44]
 cvtsi2ss xmm0, eax
 ret
proc sound_size
 begin
 mov rbx, rcx
 ff [rbx], 384.0
 mf xmm2, xmm1, sub, 24.0
 call sound_height
 mfop xmm0, add, 80.0
 mfop xmm0, min, 620.0
 minss xmm0, xmm2
 movss [rbx + 4], xmm0
 leave_
endproc

proc sound_draw
 local %$a, 16
 local %$h, 16
 local %$r, 16
 begin
 inset_ p_area, 16.0, 16.0, %$a
 cut top, %$a, 36.0, %$h
 cut top, %$a, 12.0, _
 cut left, %$h, 34.0, %$r
 middle %$r, 32.0, 32.0, %$r
 lw rsi, "Back"
 call_ ui_icon_button, &%$r, 0xE72B, A_PANEL, &panel_quick, rsi
 cut left, %$h, 8.0, _
 lw rsi, "Sound"
 text_ rsi, &%$h, 1500, 600, &c_text
 copy_ body_r, %$a
 call sound_height
 movss [body_h], xmm0
 leave_
endproc
; A small heading: text rdx in a strip off the top of rectangle rcx
proc sound_heading
 local %$r, 16
 begin
 mov rsi, rdx
 cut top, rcx, 28.0, %$r
 inset_ %$r, 4.0, 0.0, %$r
 text_ rsi, &%$r, 1250, 600, &c_dim
 leave_
endproc
proc sound_body
 local %$a, 16
 local %$r, 16
 begin
 mov rbx, [heard]
 copy_ %$a, p_area
 lw rdx, "Play through"
 call_ sound_heading, &%$a
 xor esi, esi
 lea rdi, [rbx + HEARD.outputs]
.output:
 cmp esi, [rbx + HEARD.outputs_n]
 jae .apps
 cut top, %$a, 44.0, %$r
 inset_ %$r, 0.0, 2.0, %$r
 xor r8d, r8d
 mov rax, [rdi + OUTPUT.id]
 cmp rax, [rbx + HEARD.output]
 sete r8b
 call_ sound_choice, &%$r, rdi
 add rdi, OUTPUT_size
 inc esi
 jmp .output
.apps:
 cut top, %$a, 12.0, _
 lw rdx, "Apps"
 call_ sound_heading, &%$a
 cut top, %$a, 4.0, _
 cmp dword [rbx + HEARD.sessions_n], 0
 jne .some
 cut top, %$a, 40.0, %$r
 inset_ %$r, 4.0, 0.0, %$r
 lw rsi, "Nothing is playing"
 text_ rsi, &%$r, 1300, 400, &c_faint
.some:
 xor esi, esi
 lea rdi, [rbx + HEARD.sessions]
.app:
 cmp esi, [rbx + HEARD.sessions_n]
 jae .out
 cut top, %$a, 56.0, %$r
 inset_ %$r, 4.0, 2.0, %$r
 call_ sound_session, &%$r, rdi
 add rdi, SESSION_size
 inc esi
 jmp .app
.out:
 leave_
endproc
; Output rdx as a choice in rectangle rcx, r8d: it is the one in use
proc sound_choice
 local %$a, 16
 local %$i, 16
 local %$q
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov edi, r8d
 mov r12d, 400
 lea r8, [c_card]
 test edi, edi
 jz .plate
 mov r12d, 600
 lea rcx, [c_accent]
 lf xmm1, 0.22
 call alpha
 mov r8, rax
.plate:
 lf xmm1, 14.0
 call_ ui_plate, rbx
 inset_ rbx, 14.0, 0.0, %$a
 test edi, edi
 jz .name
 cut right, %$a, 20.0, %$i
 call_ p_icon, 0xE73E, &%$i, 1300, &c_accent
.name:
 text_ [rsi + OUTPUT.name], &%$a, 1300, r12, &c_text
 mov dword [%$q], __float32__(12.0)
 call_ spot, rbx, A_OUTPUT, [rsi + OUTPUT.id], [rsi + OUTPUT.name], dword [%$q]
 last_ role, ROLE_RADIO
 last_ value, edi
 leave_
endproc

; Who SESSION rcx is → rax: REC. Its picture comes by itself, like those of the programs in the bar.
proc sound_who
 begin
 mov rbx, rcx
 mov rax, [rbx + SESSION.rec]
 test rax, rax
 jnz .out
 mov rdi, [rbx + SESSION.exe]
 call_ app_of, rdi
 test rax, rax
 jnz .known
 ; A program that is in no list goes by its path.
 lea rsi, [extra]
 mov r12d, [extra_n]
.same:
 test r12d, r12d
 jz .new
 inv lstrcmpiW, [rsi + REC.id], rdi
 test eax, eax
 mov rax, rsi
 jz .known
 add rsi, REC_size
 dec r12d
 jmp .same
.new:
 lea rax, [.nobody]
 cmp dword [extra_n], 64
 jae .out
 mov [rsi + REC.id], rdi
 inv PathFindFileNameW, rdi
 call_ wkeep, rax
 mov [rsi + REC.name], rax
 inv PathRemoveExtensionW, rax
 inc dword [extra_n]
 inv SetEvent, [wake]
 mov rax, rsi
.known:
 mov [rbx + SESSION.rec], rax
.out:
 leave_
[section .data]
align 8
.nobody: dq .mark, .mark, 0, 1, 0
.mark: dw __utf16__("?"), 0
__?SECT?__
endproc
; The volume of program rdx (SESSION) in rectangle rcx
proc sound_session
 local %$r, 16
 local %$i, 16
 local %$top, 16
 local %$b, 16
 local %$v
 local %$q
 local %$name
 begin
 mov rsi, rdx
 copy_ %$r, rcx
 cut left, %$r, 32.0, %$i
 middle %$i, 30.0, 30.0, %$i
 mov rax, [rsi + SESSION.exe]
 cmp word [rax], 0
 jne .program
 lw rdi, "System sounds"
 call_ p_icon, 0xE7F5, &%$i, 1800, &c_dim
 jmp .pictured
.program:
 call_ sound_who, rsi
 mov rdi, [rax + REC.name]
 call_ ui_picture, rax, &%$i
.pictured:
 ; The picture is the switch for silence.
 lw rcx, "Mute "
 cmp dword [rsi + SESSION.muted], 0
 je .loud
 lw rcx, "Unmute "
.loud:
 call_ wjoin, _, rdi
 mov dword [%$q], __float32__(9.0)
 call_ spot, &%$i, A_APP_MUTE, [rsi + SESSION.exe], rax, dword [%$q]
 last_ role, ROLE_TOGGLE
 mov ecx, [rsi + SESSION.muted]
 last_ value, ecx
 cut left, %$r, 12.0, _
 cut top, %$r, 24.0, %$top
 cut right, %$top, 64.0, %$b
 lw rax, "Muted"
 mov dword [%$v], 0
 cmp dword [rsi + SESSION.muted], 0
 jne .said
 movss xmm0, [rsi + SESSION.volume]
 movss [%$v], xmm0
 call percent
.said:
 text_ rax, &%$b, 1150, 400 | RIGHT, &c_dim
 text_ rdi, &%$top, 1250, 600, &c_text
 ; A thin slider; all of the line can be taken hold of
 cut top, %$r, 18.0, %$top
 copy_ %$b, %$top
 mf [%$b + 4], [%$top + 12], mul, 0.5, add, [%$top + 4], sub, 3.0
 ff [%$b + 12], 6.0
 movss xmm1, [%$v]
 call_ ui_meter, &%$b, _, &c_accent
 mf [%$i], [%$b + 8], sub, 20.0, mul, [%$v], add, [%$b]
 mf [%$i + 4], [%$b + 4], sub, 4.0
 ff [%$i + 8], 20.0
 ff [%$i + 12], 14.0
 call_ ui_bead, &%$i
 call_ spot, &%$top, A_APP | A_SLIDE, [rsi + SESSION.exe], rdi, dword [minus]
 last_ role, ROLE_SLIDER
 mov ecx, [%$v]
 last_ value, ecx
 leave_
endproc

proc sound_act
 begin
 and ecx, ~A_SLIDE
 mov eax, ecx
 mov rcx, rdx
 cmp eax, A_OUTPUT
 je .output
 cmp eax, A_APP_MUTE
 je .mute
 cmp eax, A_APP
 je .app
 xor eax, eax
 jmp .out
.output:
 call sound_choose
 jmp .paint
.mute:
 call sound_app_mute
 jmp .paint
.app:
 movaps xmm1, xmm2
 call sound_app_set
.paint:
 mov eax, PAINT
.out:
 leave_
endproc
