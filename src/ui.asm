; What everything is made of, under the same lamp as the glass itself. Rectangles in rcx, corners in
; xmm1, colours in r8.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%define PANEL_OWN
%include "panel.inc"
extern p_fill, p_light, p_edge, p_picture, p_icon, p_sees, mix, alpha, rgb, wlen, scratch, grow, p_stroke, measure, center_in

section .bss
global grad, grad_n, view, wanted, field_on
field_on: resq 1            ; the FIELD the keyboard writes into
no_spot: resb SPOT_size
alignb 16
grad: resb 20 * 8
grad_n: resq 1
view: resq 1                ; the VIEW that what is drawn belongs to
wanted: resq 1              ; pictures were missing

section .text
; Adds a colour to `grad`: xmm0 where, rcx the colour, xmm1 its opacity. Changes rax, xmm4.
global g_stop
g_stop:
 mov eax, [grad_n]
 inc dword [grad_n]
 lea rax, [rax * 4 + rax]
 shl rax, 2
 push rdx
 lea rdx, [grad]
 add rax, rdx
 pop rdx
 movss [rax], xmm0
 movups xmm4, [rcx]
 movups [rax + 4], xmm4
 movss [rax + 16], xmm1
 ret

; light_ rectangle, corners, how many | direction; edge_ rectangle, corners, width, how many | direction
%macro light_ 3
 lfx xmm1, %2
 call_ p_light, %1, _, &grad, %3
%endmacro
%macro edge_ 4
 lfx xmm1, %2
 lfx xmm2, %3
 call_ p_edge, %1, _, _, &grad, %4
%endmacro
; %1 = 1.0 in the dark, %2 in the light
%macro dark_or 2
 lf %1, 1.0
 cmp dword [palette_dark], 0
 jne %%dark
 lf %1, %2
%%dark:
%endmacro

; Lies on the glass: a little brighter above, with a lit edge.
proc ui_plate
 local %$q
 local %$k
 begin
 mov rbx, rcx
 mov rsi, r8
 movss [%$q], xmm1
 stops_
 mf xmm5, [rsi + 12], mul, 1.35, min, 1.0
 stop_ 0.0, rsi, xmm5
 mf xmm5, [rsi + 12], mul, 0.72
 stop_ 1.0, rsi, xmm5
 light_ rbx, [%$q], 2
 dark_or xmm0, 3.6
 movss [%$k], xmm0
 stops_
 mf xmm5, 0.2, mul, [%$k]
 stop_ 0.0, white, xmm5
 mf xmm5, 0.055, mul, [%$k]
 stop_ 0.35, white, xmm5
 mf xmm5, 0.03, mul, [%$k]
 stop_ 0.8, white, xmm5
 mf xmm5, 0.09, mul, [%$k]
 stop_ 1.0, white, xmm5
 edge_ rbx, [%$q], 1.0, 4 | ACROSS
 leave_
endproc
; Sunk into the glass: shade under the upper edge, light on the lower one.
proc ui_pool
 local %$q
 begin
 mov rbx, rcx
 movss [%$q], xmm1
 call_ p_fill, rbx, _, r8
 stops_
 mf xmm5, [c_shade + 12], mul, 0.42
 stop_ 0.0, c_shade, xmm5
 mf xmm5, [c_shade + 12], mul, 0.08
 stop_ 0.5, c_shade, xmm5
 stop_ 1.0, c_shade, 0.0
 light_ rbx, [%$q], 3
 stops_
 stop_ 0.0, c_shade
 mf xmm5, [c_shade + 12], mul, 0.2
 stop_ 0.5, c_shade, xmm5
 lf xmm5, 0.13
 cmp dword [palette_dark], 0
 jne .dark
 lf xmm5, 0.7
.dark:
 stop_ 1.0, white, xmm5
 edge_ rbx, [%$q], 1.0, 3
 leave_
endproc
; Coloured glass with light in it.
proc ui_gem
 local %$q
 begin
 mov rbx, rcx
 mov rsi, r8
 movss [%$q], xmm1
 stops_
 lea rcx, [white]
 movss xmm1, [rsi + 12]
 call alpha
 mov rdx, rax
 lf xmm2, 0.2
 cmp dword [palette_dark], 0
 jne .dark
 lf xmm2, 0.1
.dark:
 mov rcx, rsi
 call mix
 mov rcx, rax
 stop_ 0.0, rcx
 stop_ 0.55, rsi
 lea rcx, [black]
 movss xmm1, [rsi + 12]
 call alpha
 mov rdx, rax
 lf xmm2, 0.1
 mov rcx, rsi
 call mix
 mov rcx, rax
 stop_ 1.0, rcx
 light_ rbx, [%$q], 3
 stops_
 mf xmm5, 0.6, mul, [rsi + 12]
 stop_ 0.0, white, xmm5
 mf xmm5, 0.14, mul, [rsi + 12]
 stop_ 0.4, white, xmm5
 mf xmm5, 0.26, mul, [rsi + 12]
 stop_ 1.0, white, xmm5
 edge_ rbx, [%$q], 1.0, 3 | ACROSS
 leave_
endproc

; Something like the glass, for a picture that has no compositor behind it.
proc ui_glass
 local %$q
 local %$r, 16
 local %$g
 local %$shade, 16
 begin
 mov rbx, rcx
 movss [%$q], xmm1
 movups xmm0, [black]
 movups [%$shade], xmm0
 ff [%$shade + 12], 0.018
 cmp dword [palette_dark], 0
 jne .dark
 ff [%$shade + 12], 0.007
.dark:
 mov esi, 14
.ring:
 cvtsi2ss xmm0, esi
 mfop xmm0, mul, 1.6
 movss [%$g], xmm0
 mf [%$r], [rbx], sub, [%$g]
 mf [%$r + 4], [rbx + 4], sub, [%$g], add, 5.0
 mf [%$r + 8], [rbx + 8], add, [%$g], add, [%$g]
 mf [%$r + 12], [rbx + 12], add, [%$g], add, [%$g]
 mf xmm1, [%$q], add, [%$g]
 call_ p_fill, &%$r, _, &%$shade
 dec esi
 jnz .ring
 stops_
 stop_ 0.0, c_tint_top
 stop_ 1.0, c_tint_bottom
 light_ rbx, [%$q], 2
 call lit_face
 light_ rbx, [%$q], 5 | ACROSS
 call lit_bevel
 inset_ rbx, 1.0, 1.0, %$r
 mf xmm1, [%$q], sub, 1.0
 lf xmm2, 2.5
 call_ p_edge, &%$r, _, _, &grad, 4
 call lit_rim
 edge_ rbx, [%$q], 1.0, 5 | ACROSS
 leave_
endproc
; How light falls on the rim: from the top left, with an echo in the opposite corner. The same for
; everything, so that all glass seems to lie under one lamp. Into `grad`.
proc lit_rim
 begin
 stops_
 stop_ 0.0, c_gleam
 lea rcx, [c_rim]
 lea rdx, [c_gleam]
 lf xmm2, 0.22
 call mix
 mov rcx, rax
 stop_ 0.22, rcx
 stop_ 0.5, c_rim
 lea rcx, [c_rim]
 lea rdx, [c_gleam]
 lf xmm2, 0.12
 call mix
 mov rcx, rax
 stop_ 0.82, rcx
 mf xmm5, [c_gleam + 12], mul, 0.6
 stop_ 1.0, c_gleam, xmm5
 leave_
endproc
; What lies on the tint: light where it comes in, colour where it gathers.
proc lit_face
 begin
 stops_
 stop_ 0.0, c_sheen
 mf xmm5, [c_sheen + 12], mul, 0.36
 stop_ 0.2, c_sheen, xmm5
 stop_ 0.46, c_sheen, 0.0
 mf xmm5, [c_aura + 12], mul, 0.4
 stop_ 0.74, c_aura, xmm5
 stop_ 1.0, c_aura_far
 leave_
endproc
; The glass seen from the side: bright above, dark in the middle, a little light below.
proc lit_bevel
 local %$k
 begin
 dark_or xmm0, 3.2
 movss [%$k], xmm0
 stops_
 mf xmm5, 0.13, mul, [%$k]
 stop_ 0.0, white, xmm5
 mf xmm5, 0.03, mul, [%$k]
 stop_ 0.3, white, xmm5
 mf xmm5, 0.015, mul, [%$k]
 stop_ 0.72, white, xmm5
 mf xmm5, 0.07, mul, [%$k]
 stop_ 1.0, white, xmm5
 leave_
endproc

; Makes rectangle rcx clickable. edx: act, r8: its data, r9: label, xmm0 → [fifth]: corners of the light
proc spot
 begin
 mov rbx, rcx
 mov esi, edx
 mov r12, r8
 mov r13, r9
 mov rdi, [view]
 test rdi, rdi
 jz .out
 mov eax, [rdi + VIEW.n]
 cmp eax, [rdi + VIEW.room]
 jb .room
 lea edx, [rax * 2 + 32]
 mov [rdi + VIEW.room], edx
 imul edx, SPOT_size
 call_ grow, [rdi + VIEW.items], rdx
 mov [rdi + VIEW.items], rax
.room:
 mov eax, [rdi + VIEW.n]
 inc dword [rdi + VIEW.n]
 imul eax, SPOT_size
 add rax, [rdi + VIEW.items]
 movups xmm0, [rbx]
 movups [rax + SPOT.r], xmm0
 mov [rax + SPOT.act], esi
 mov [rax + SPOT.data], r12
 mov [rax + SPOT.label], r13
 mov edx, [rbp + 48]
 mov [rax + SPOT.glow], edx
 xor edx, edx
 mov [rax + SPOT.tip], rdx
 mov [rax + SPOT.altdata], rdx
 mov [rax + SPOT.alt], rdx  ; and its role
 mov [rax + SPOT.value], rdx
.out:
 leave_
endproc
; The SPOT made last → rax. Changes nothing else. Without a view it is one nobody looks at.
global spot_last
spot_last:
 push rcx
 mov rax, [view]
 test rax, rax
 jz .none
 mov ecx, [rax + VIEW.n]
 test ecx, ecx
 jz .none
 dec ecx
 imul ecx, SPOT_size
 mov rax, [rax + VIEW.items]
 add rax, rcx
 pop rcx
 ret
.none:
 lea rax, [no_spot]
 pop rcx
 ret

; The mark of the program: four drops around a point, for rectangle rcx
proc ui_mark
 local %$r, 16
 local %$cx
 local %$cy
 local %$s
 begin
 mf [%$cx], [rcx + 8], mul, 0.5, add, [rcx]
 mf [%$cy], [rcx + 12], mul, 0.5, add, [rcx + 4]
 mf [%$s], [rcx + 12], mul, 0.285
 mov eax, [%$s]
 mov [%$r + 8], eax
 mov [%$r + 12], eax
 lea rcx, [c_accent]
 lea rdx, [c_text]
 lf xmm2, 0.55
 call mix
 mov rdi, rax
 xor esi, esi
.next:
 mf xmm3, [%$cx], add, 1.0
 test esi, 1
 jnz .right
 mf xmm3, [%$cx], sub, 1.0, sub, [%$s]
.right:
 movss [%$r], xmm3
 mf xmm3, [%$cy], add, 1.0
 test esi, 2
 jnz .low
 mf xmm3, [%$cy], sub, 1.0, sub, [%$s]
.low:
 movss [%$r + 4], xmm3
 lea r8, [c_accent]
 mov eax, esi
 shr eax, 1
 xor eax, esi
 test eax, 1
 cmovnz r8, rdi
 mf xmm1, [%$s], mul, 0.38
 call_ p_fill, &%$r, _, r8
 inc esi
 cmp esi, 4
 jb .next
 leave_
endproc
; The first letter of name rcx in rectangle rdx
proc ui_letter
 local %$c
 begin
 mov rbx, rdx
 movzx ecx, word [rcx]
 test ecx, ecx
 jnz .some
 mov ecx, '?'
.some:
 inv CharUpperW, rcx
 movzx eax, ax
 mov [%$c], rax
 mf xmm1, [rbx + 12], mul, 0.26
 call_ p_fill, rbx, _, &c_track
 mf xmm0, [rbx + 12], mul, 50.0
 cvtss2si eax, xmm0
 text_ &%$c, rbx, rax, 600 | CENTER, &c_dim
 leave_
endproc
; The picture of record rcx in rectangle rdx, or its first letter until it arrives
proc ui_picture
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov rcx, rdx
 call p_sees
 jz .out
 cmp dword [rbx + REC.state], 2
 je .there
 cmp dword [rbx + REC.state], 0
 jne .letter
 mov qword [wanted], 1
.letter:
 call_ ui_letter, [rbx + REC.name], rsi
 jmp .out
.there:
 lf xmm2, 1.0
 call_ p_picture, [rbx + REC.pic], rsi
.out:
 leave_
endproc

extern p_clip, p_unclip
section .bss
global caret
caret: resd 4               ; where the caret is, in the view that was drawn last; no width for none
section .text
; The search field in rectangle rcx
proc ui_field
 local %$r, 16
 local %$a, 16
 local %$i, 16
 local %$w
 local %$shift
 local %$left
 begin
 mov rbx, rcx
 copy_ %$r, rbx
 lf xmm1, 14.0
 call_ ui_pool, rbx, _, &c_well
 ff [caret + 8], 0.0
 cmp dword [demo_on], 0
 jne .quiet
 call_ alpha_accent
 lf xmm1, 14.0
 lf xmm2, 1.5
 call_ p_stroke, rbx, _, _, rax
.quiet:
 inset_ rbx, 14.0, 0.0, %$a
 cut left, %$a, 18.0, %$i
 mov ecx, 0xE721
 call_ p_icon, rcx, &%$i, 1500, &c_dim
 cut left, %$a, 8.0, _
 call_ spot, rbx, A_FIELD, 0, 0, dword [minus]
 cmp word [typed], 0
 jne .some
 lw r12, "Search apps, files and the web"
 text_ r12, &%$a, 1500, 400, &c_faint
.some:
 ; How far the caret is, by hiding what comes after it
 mov eax, [caret_at]
 lea rsi, [typed]
 lea rsi, [rsi + rax * 2]
 mov di, [rsi]
 mov word [rsi], 0
 lea rcx, [typed]
 mov edx, 1500
 mov r8d, 400
 xorps xmm0, xmm0
 cmp word [rcx], 0
 je .none
 call measure
.none:
 mov [rsi], di
 movss [%$w], xmm0
 mf [%$shift], [%$w], sub, [%$a + 8], add, 4.0, max, 0.0
 cmp word [typed], 0
 je .caret
 inset_ %$a, -1.0, 0.0, %$i
 call_ p_clip, &%$i
 copy_ %$i, %$a
 mf [%$i], [%$i], sub, [%$shift]
 mf [%$i + 8], [%$i + 8], add, [%$shift], add, 1000.0
 text_ &typed, &%$i, 1500, 400, &c_text
 call p_unclip
.caret:
 cmp dword [demo_on], 0
 jne .out
 mf [caret], [%$a], add, [%$w], sub, [%$shift]
 mf [caret + 4], [%$a + 12], mul, 0.5, add, [%$a + 4], sub, 10.5
 ff [caret + 8], 1.6
 ff [caret + 12], 21.0
.out:
 leave_
endproc
section .rdata
global minus
minus: dd -1.0
section .text
proc alpha_accent
 begin
 lea rcx, [c_accent]
 lf xmm1, 0.75
 call alpha
 leave_
endproc

; A button: rectangle rcx, label rdx, act r8d, its data r9, [fifth]: 1 for the important one
proc ui_button
 local %$r, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov r12d, r8d
 mov r13, r9
 mov edi, [rbp + 48]
 mf xmm1, [rbx + 12], mul, 0.5, min, 14.0
 test edi, edi
 jz .normal
 call_ ui_gem, rbx, _, &c_accent
 lea rdi, [c_on_accent]
 jmp .label
.normal:
 call_ ui_plate, rbx, _, &c_track
 lea rdi, [c_text]
.label:
 inset_ rbx, 8.0, 0.0, %$r
 text_ rsi, &%$r, 1300, 600 | CENTER, rdi
 mov dword [%$r], __float32__(14.0)
 call_ spot, rbx, r12, r13, rsi, dword [%$r]
 leave_
endproc

; --- controls ---

; A card: rectangle rcx
proc ui_card
 begin
 lf xmm1, 18.0
 call_ ui_plate, rcx, _, &c_card
 leave_
endproc
; A drop to take hold of
proc ui_bead
 local %$r, 16
 local %$g
 local %$dim, 16
 begin
 mov rbx, rcx
 movups xmm0, [black]
 movups [%$dim], xmm0
 ff [%$dim + 12], 0.07
 mov dword [%$g], __float32__(2.4)
 mov esi, 3
.ring:
 mf [%$r], [rbx], sub, [%$g]
 mf [%$r + 4], [rbx + 4], sub, [%$g], add, 1.2
 mf [%$r + 8], [rbx + 8], add, [%$g], add, [%$g]
 mf [%$r + 12], [rbx + 12], add, [%$g], add, [%$g]
 mf xmm1, [rbx + 12], mul, 0.5, add, [%$g]
 call_ p_fill, &%$r, _, &%$dim
 mf [%$g], [%$g], sub, 0.8
 dec esi
 jnz .ring
 stops_
 stop_ 0.0, white
 mov ecx, 0xe4e6ee
 call rgb
 mov rcx, rax
 stop_ 1.0, rcx
 mf xmm1, [rbx + 12], mul, 0.5
 call_ p_light, rbx, _, &grad, 2
 leave_
endproc
; How much of something there is: rectangle rcx, xmm1: 0 to 1, colour r8
proc ui_meter
 local %$r, 16
 local %$v
 begin
 mov rbx, rcx
 mov rsi, r8
 mfop xmm1, min, 1.0
 movss [%$v], xmm1
 mf xmm1, [rbx + 12], mul, 0.5
 call_ ui_pool, rbx, _, &c_track
 xorps xmm0, xmm0
 comiss xmm0, [%$v]
 jae .out
 copy_ %$r, rbx
 mf [%$r + 8], [rbx + 8], mul, [%$v], max, [rbx + 12]
 mf xmm1, [rbx + 12], mul, 0.5
 call_ ui_gem, &%$r, _, rsi
.out:
 leave_
endproc
; A thick slider with an icon inside: rectangle rcx, value xmm1, icon edx, act r8d (with A_SLIDE), data r9, [fifth] label
proc ui_slider
 local %$r, 16
 local %$v
 local %$c, 16
 begin
 mov rbx, rcx
 mov esi, edx
 mov r12d, r8d
 mov r13, r9
 mfop xmm1, max, 0.0
 mfop xmm1, min, 1.0
 movss [%$v], xmm1
 mf xmm1, [rbx + 12], mul, 0.5
 call_ ui_pool, rbx, _, &c_track
 copy_ %$r, rbx
 mf xmm3, [rbx + 8], sub, [rbx + 12], mul, [%$v], add, [rbx + 12]
 movss [%$r + 8], xmm3
 mf xmm1, [rbx + 12], mul, 0.5
 call_ ui_gem, &%$r, _, &c_accent
 mf xmm0, [rbx + 12], mul, 1.5
 movss xmm1, [%$r + 8]
 comiss xmm1, xmm0
 jbe .icon
 ; Something to take hold of, where there is room beside the icon
 mf xmm3, [rbx + 12], mul, -0.375, add, [%$r], add, [%$r + 8]
 movss [%$r], xmm3
 mf [%$r + 4], [rbx + 12], mul, 0.31, add, [rbx + 4]
 ff [%$r + 8], 3.0
 mf [%$r + 12], [rbx + 12], mul, 0.38
 lea rcx, [c_on_accent]
 lf xmm1, 0.6
 call alpha
 mov r8, rax
 lf xmm1, 1.5
 call_ p_fill, &%$r
.icon:
 test esi, esi
 jz .spot
 copy_ %$r, rbx
 mov eax, [rbx + 12]
 mov [%$r + 8], eax
 mf xmm0, [rbx + 12], mul, 44.0, min, 1700.0
 cvtss2si r8d, xmm0
 call_ p_icon, rsi, &%$r, r8, &c_on_accent
.spot:
 call_ spot, rbx, r12, r13, [rbp + 48], dword [minus]
 call spot_last
 mov dword [rax + SPOT.role], ROLE_SLIDER
 mov ecx, [%$v]
 mov [rax + SPOT.value], ecx
 leave_
endproc
; A switch at the right end of rectangle rcx, edx: on, act r8d, data r9, [fifth] label. All of the rectangle can be clicked.
proc ui_toggle
 local %$t, 16
 local %$b, 16
 local %$twelve
 begin
 mov rbx, rcx
 mov esi, edx
 mov r12d, r8d
 mov r13, r9
 mf [%$t], [rbx], add, [rbx + 8], sub, 42.0
 mf [%$t + 4], [rbx + 12], mul, 0.5, add, [rbx + 4], sub, 12.0
 ff [%$t + 8], 42.0
 ff [%$t + 12], 24.0
 lf xmm1, 12.0
 mf [%$b], [%$t], add, 3.0
 test esi, esi
 jz .off
 call_ ui_gem, &%$t, _, &c_accent
 mf [%$b], [%$t], add, 17.0
 jmp .bead
.off:
 lf xmm1, 12.0
 call_ ui_pool, &%$t, _, &c_track
.bead:
 mf [%$b + 4], [%$t + 4], add, 3.0
 ff [%$b + 8], 22.0
 ff [%$b + 12], 18.0
 call_ ui_bead, &%$b
 mov dword [%$twelve], __float32__(12.0)
 call_ spot, rbx, r12, r13, [rbp + 48], dword [%$twelve]
 call spot_last
 mov dword [rax + SPOT.role], ROLE_TOGGLE
 mov [rax + SPOT.value], esi
 leave_
endproc
; Rectangle rcx, icon edx, act r8d, data r9, [fifth] label
proc ui_icon_button
 local %$q
 begin
 mov rbx, rcx
 mov esi, edx
 mov r12d, r8d
 mov r13, r9
 call_ p_icon, rsi, rbx, 1500, &c_dim
 mf [%$q], [rbx + 12], mul, 0.5
 call_ spot, rbx, r12, r13, [rbp + 48], dword [%$q]
 leave_
endproc
; A button: rectangle rcx, label rdx (may be empty), act r8d, data r9, [fifth]: 0 normal, 1 the important one, 2 quiet; [sixth]: icon or 0
proc ui_press
 local %$r, 16
 local %$i, 16
 local %$q
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov r12d, r8d
 mov r13, r9
 mf [%$q], [rbx + 12], mul, 0.5, min, 14.0
 movss xmm1, [%$q]
 lea rdi, [c_dim]
 mov eax, [rbp + 48]
 cmp eax, 2
 je .label
 cmp eax, 1
 je .first
 call_ ui_plate, rbx, _, &c_track
 lea rdi, [c_text]
 jmp .label
.first:
 call_ ui_gem, rbx, _, &c_accent
 lea rdi, [c_on_accent]
.label:
 mov r14d, [rbp + 56]
 test r14d, r14d
 jz .words
 test rsi, rsi
 jz .icon
 cmp word [rsi], 0
 jne .both
.icon:
 call_ p_icon, r14, rbx, 1400, rdi
 jmp .spot
.both:
 call_ measure, rsi, 1300, 600
 mfop xmm0, add, 22.0
 mf xmm1, [rbx + 8], sub, 12.0
 minss xmm1, xmm0
 movss xmm2, [rbx + 12]
 call_ center_in, rbx, _, _, &%$r
 cut left, %$r, 16.0, %$i
 call_ p_icon, r14, &%$i, 1400, rdi
 cut left, %$r, 6.0, _
 text_ rsi, &%$r, 1300, 600, rdi
 jmp .spot
.words:
 inset_ rbx, 8.0, 0.0, %$r
 text_ rsi, &%$r, 1300, 600 | CENTER, rdi
.spot:
 call_ spot, rbx, r12, r13, rsi, dword [%$q]
 leave_
endproc
; Part r8d of rectangle rcx cut into edx equal ones side by side, xmm1 apart → rectangle r9
proc cell
 local %$w
 local %$gap
 begin
 movss [%$gap], xmm1
 cvtsi2ss xmm2, edx
 movaps xmm3, xmm2
 mfop xmm3, sub, 1.0
 mulss xmm3, xmm1
 movss xmm0, [rcx + 8]
 subss xmm0, xmm3
 divss xmm0, xmm2
 movss [%$w], xmm0
 mov eax, [rcx + 4]
 mov edx, [rcx + 12]
 movss xmm4, [rcx]
 mov [r9 + 4], eax
 mov [r9 + 12], edx
 movss [r9 + 8], xmm0
 addss xmm0, [%$gap]
 cvtsi2ss xmm1, r8d
 mulss xmm0, xmm1
 addss xmm0, xmm4
 movss [r9], xmm0
 leave_
endproc
; One of several choices: rectangle rcx, rdx: the addresses of their labels, r8d: how many, r9d: the chosen one, [fifth] act; its data is
; the number of the choice
proc ui_segments
 local %$in, 16
 local %$c, 16
 local %$t, 16
 local %$q
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov r12d, r8d
 mov r13d, r9d
 lf xmm1, 12.0
 call_ ui_pool, rbx, _, &c_well
 inset_ rbx, 3.0, 3.0, %$in
 mov dword [%$q], __float32__(9.5)
 xor edi, edi
.next:
 cmp edi, r12d
 jae .out
 lf xmm1, 3.0
 call_ cell, &%$in, r12, rdi, &%$c
 mov r14d, 400 | CENTER
 lea r15, [c_dim]
 cmp edi, r13d
 jne .label
 lf xmm1, 9.5
 call_ ui_plate, &%$c, _, &c_raised
 mov r14d, 600 | CENTER
 lea r15, [c_text]
.label:
 inset_ %$c, 4.0, 0.0, %$t
 text_ [rsi + rdi * 8], &%$t, 1250, r14, r15
 mov eax, [rbp + 48]
 call_ spot, &%$c, rax, rdi, [rsi + rdi * 8], dword [%$q]
 call spot_last
 mov dword [rax + SPOT.role], ROLE_RADIO
 xor ecx, ecx
 cmp edi, r13d
 sete cl
 mov [rax + SPOT.value], ecx
 inc edi
 jmp .next
.out:
 leave_
endproc
; Something to write into: rectangle rcx, FIELD rdx, r8: what it says while it is empty, r9d: icon or 0,
; [fifth]: size of the text in hundredths
proc ui_input
 local %$a, 16
 local %$i, 16
 local %$q
 local %$w
 local %$shift
 local %$text
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov rdi, r8
 mov r12d, r9d
 mov r13d, [rbp + 48]
 mf [%$q], [rbx + 12], mul, 0.5, min, 14.0
 movss xmm1, [%$q]
 call_ ui_pool, rbx, _, &c_well
 cmp rsi, [field_on]
 jne .quiet
 call alpha_accent
 mov r9, rax
 movss xmm1, [%$q]
 lf xmm2, 1.5
 call_ p_stroke, rbx
.quiet:
 inset_ rbx, 14.0, 0.0, %$a
 test r12d, r12d
 jz .bare
 cut left, %$a, 18.0, %$i
 call_ p_icon, r12, &%$i, 1500, &c_dim
 cut left, %$a, 8.0, _
.bare:
 call_ spot, rbx, A_FOCUS, rsi, rdi, dword [minus]
 call spot_last
 mov dword [rax + SPOT.role], ROLE_FIELD
 ; What is shown: the text, or a dot for each letter
 call_ scratch, 1024
 mov [%$text], rax
 xor ecx, ecx
.letter:
 movzx edx, word [rsi + FIELD.text + rcx * 2]
 test edx, edx
 jz .copied
 cmp dword [rsi + FIELD.secret], 0
 je .plain
 mov edx, 0x2022
.plain:
 mov [rax + rcx * 2], dx
 inc ecx
 jmp .letter
.copied:
 cmp word [rax], 0
 jne .some
 text_ rdi, &%$a, r13, 400, &c_faint
.some:
 xorps xmm0, xmm0
 mov ecx, [rsi + FIELD.caret]
 test ecx, ecx
 jz .none
 mov rax, [%$text]
 mov r14w, [rax + rcx * 2]
 mov word [rax + rcx * 2], 0
 call_ measure, rax, r13, 400
 mov rax, [%$text]
 mov ecx, [rsi + FIELD.caret]
 mov [rax + rcx * 2], r14w
.none:
 movss [%$w], xmm0
 mf [%$shift], [%$w], sub, [%$a + 8], add, 4.0, max, 0.0
 mov rax, [%$text]
 cmp word [rax], 0
 je .caret
 inset_ %$a, -1.0, 0.0, %$i
 call_ p_clip, &%$i
 copy_ %$i, %$a
 mf [%$i], [%$i], sub, [%$shift]
 mf [%$i + 8], [%$i + 8], add, [%$shift], add, 1000.0
 text_ [%$text], &%$i, r13, 400, &c_text
 call p_unclip
.caret:
 cmp rsi, [field_on]
 jne .out
 cvtsi2ss xmm3, r13d
 mfop xmm3, mul, 0.014
 movss [%$i + 12], xmm3
 ff [%$i + 8], 1.6
 mf [%$i], [%$a], add, [%$w], sub, [%$shift]
 mf [%$i + 4], [%$i + 12], mul, -0.5, add, [%$a + 4]
 mf xmm0, [%$a + 12], mul, 0.5
 addss xmm0, [%$i + 4]
 movss [%$i + 4], xmm0
 fill_ &%$i, 0.8, &c_accent
.out:
 leave_
endproc
; Text rdx becomes what FIELD rcx holds; 0 empties it.
proc field_set
 begin
 mov rbx, rcx
 xor ecx, ecx
 test rdx, rdx
 jz .end
.next:
 mov ax, [rdx + rcx * 2]
 test ax, ax
 jz .end
 cmp ecx, 250
 jae .end
 mov [rbx + FIELD.text + rcx * 2], ax
 inc ecx
 jmp .next
.end:
 mov word [rbx + FIELD.text + rcx * 2], 0
 mov [rbx + FIELD.n], ecx
 mov [rbx + FIELD.caret], ecx
 leave_
endproc
; Why there is nothing: rectangle rcx, icon edx, title r8, more r9
proc ui_empty
 local %$a, 16
 local %$r, 16
 begin
 mov rdi, r8
 mov r12, r9
 mov esi, edx
 mf xmm1, [rcx + 8], sub, 40.0
 lf xmm2, 78.0
 call_ center_in, rcx, _, _, &%$a
 cut top, %$a, 26.0, %$r
 call_ p_icon, rsi, &%$r, 2200, &c_faint
 cut top, %$a, 6.0, _
 cut top, %$a, 20.0, %$r
 text_ rdi, &%$r, 1300, 600 | CENTER, &c_dim
 cut top, %$a, 18.0, %$r
 text_ r12, &%$r, 1200, 400 | CENTER, &c_faint
 leave_
endproc
; Takes a heading of 30 units off the top of rectangle rcx: title rdx, on the right r8 or 0
proc ui_title
 local %$h, 16
 local %$r, 16
 local %$w
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov rdi, r8
 cut top, rbx, 24.0, %$h
 cut top, rbx, 6.0, _
 test rdi, rdi
 jz .title
 cmp word [rdi], 0
 je .title
 call_ measure, rdi, 1250, 400
 mfop xmm0, add, 4.0
 movss [%$w], xmm0
 cut right, %$h, [%$w], %$r
 text_ rdi, &%$r, 1250, 400 | RIGHT, &c_dim
.title:
 text_ rsi, &%$h, 1500, 600, &c_text
 leave_
endproc
