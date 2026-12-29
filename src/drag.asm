; An app on its way along the bar. For as long as one is dragged, every app has a layer of its own, so that the one
; that is held hangs on the pointer and the others glide out of its way. The island is painted without them meanwhile.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "glass.inc"
%include "live.inc"
extern tasks, tasks_n, pins, pins_n, bar_apps, apps_x, island_draw_task, f_r, f_h, input_w, stale
extern container, add_top, to_top, turn_about, show, layer_new, layer_paint, go_to, pins_save
global row_n, row_held

MOST_ICONS equ 64
%define WIDE_ 42.0          ; from one app to the next

struc ICON
.layer: resb LAYER_size
.x: resb ANIM_size          ; in pixels
endstruc

section .bss
alignb 8
icons: resb ICON_size * MOST_ICONS
row_box: resq 1
row_task: resq 1            ; the one being painted
lift: resb ANIM_size
row: resd MOST_ICONS        ; which icon stands at which place
made: resd 1
row_n: resd 1               ; how many are on their own; 0: they are part of the island
row_held: resd 1            ; the place of the one that is held, counted from 1
row_grip: resd 1            ; from its left edge to the pointer

section .text
; Icon of place ecx → rax
proc icon_of
 lea rax, [row]
 mov eax, [rax + rcx * 4]
 imul eax, eax, ICON_size
 lea rcx, [icons]
 add rax, rcx
 ret
endproc
; Where place ecx is on the island, in whole pixels → xmm3
proc place_px
 cvtsi2ss xmm3, ecx
 mfop xmm3, mul, WIDE_
 addss xmm3, [apps_x]
 mulss xmm3, [k]
 roundss xmm3, xmm3, 0
 ret
endproc
proc draw_icon
 begin
 mov qword [f_r], 0
 ff [f_r + 8], WIDE_
 mov eax, [f_h]
 mov [f_r + 12], eax
 call_ island_draw_task, [row_task]
 leave_
endproc
; Makes the held one a bit larger, or as large as it was: xmm3; r9: spring
proc lift_to
 local %$to
 begin
 mov rbx, rcx
 mov rsi, r9
 movss [%$to], xmm3
 lw rdx, "Scale.Y"
 call_ go_to, [rbx + ICON.layer + LAYER.visual], _, &lift, rsi
 lw rdx, "Scale.X"
 movss xmm3, [%$to]
 call_ go_to, [rbx + ICON.layer + LAYER.visual], _, &lift, rsi
 leave_
endproc

; The app rcx (REC) is taken; xmm1: where on the island the pointer took it → eax: 1 when it is there
proc row_begin
 local %$x
 begin
 mov r12, rcx
 movss [%$x], xmm1
 call row_end               ; the last one may still be settling
 mov r13d, [bar_apps]
 mov eax, [tasks_n]
 cmp r13d, eax
 cmova r13d, eax
 cmp r13d, MOST_ICONS
 ja .no
 xor esi, esi
 lea rdi, [tasks]
.find:
 cmp esi, r13d
 jae .no
 cmp [rdi + TASK.rec], r12
 je .found
 add rdi, TASK_size
 inc esi
 jmp .find
.found:
 mov r12d, esi              ; its place
 cvtsi2ss xmm0, esi
 mfop xmm0, mul, WIDE_
 addss xmm0, [apps_x]
 movss xmm1, [%$x]
 subss xmm1, xmm0
 movss [row_grip], xmm1
 cmp qword [row_box], 0
 jne .box
 call container
 mov [row_box], rax
 call_ add_top, [PAGE_(I_APPS) + PAGE.host], rax
.box:
 mov eax, [PAGE_(I_APPS) + PAGE.r + 12]
 mov [f_h], eax
 xor esi, esi
 lea rdi, [tasks]
 lea r14, [icons]
.icon:
 cmp esi, r13d
 jae .spare
 cmp esi, [made]
 jb .there
 call_ layer_new, &r14 + ICON.layer
 call_ add_top, [row_box], [r14 + ICON.layer + LAYER.visual]
 inc dword [made]
.there:
 lea rax, [row]
 mov [rax + rsi * 4], esi
 mov [row_task], rdi
 lf xmm1, WIDE_
 movss xmm2, [f_h]
 call_ layer_paint, &r14 + ICON.layer, _, _, &draw_icon
 mov ecx, esi
 call place_px
 lw rdx, "Offset.X"
 call_ go_to, [r14 + ICON.layer + LAYER.visual], _, &r14 + ICON.x, 0
 ff [lift + ANIM.goal], 1.0
 mov qword [lift + ANIM.spring], 0
 lf xmm3, 1.0
 call_ lift_to, r14, _, _, 0
 call_ show, [r14 + ICON.layer + LAYER.visual], 1
 add rdi, TASK_size
 add r14, ICON_size
 inc esi
 jmp .icon
.spare:
 cmp esi, [made]
 jae .shown
 call_ show, [r14 + ICON.layer + LAYER.visual], 0
 add r14, ICON_size
 inc esi
 jmp .spare
.shown:
 mov [row_n], r13d
 lea eax, [r12 + 1]
 mov [row_held], eax
 mov ecx, r12d
 call icon_of
 mov rbx, rax
 call_ to_top, [row_box], [rbx + ICON.layer + LAYER.visual]
 lf xmm1, WIDE_
 mulss xmm1, [k]
 mfop xmm1, mul, 0.5
 mf xmm2, [f_h], mul, [k], mul, 0.5
 call_ turn_about, [rbx + ICON.layer + LAYER.visual]
 lf xmm3, 1.16
 call_ lift_to, rbx, _, _, &sp_follow
 call_ page_paint, I_APPS   ; without them
 call_ show, [row_box], 1
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc

; The pointer has moved.
proc row_move
 local %$x
 begin
 mov r12d, [row_held]
 dec r12d
 js .out
 ; It stays between the first and the last place.
 mov eax, [row_n]
 dec eax
 cvtsi2ss xmm1, eax
 mfop xmm1, mul, WIDE_
 addss xmm1, [apps_x]
 mf xmm0, [mouse_x], sub, [PAGE_(I_APPS) + PAGE.r], sub, [row_grip]
 minss xmm0, xmm1
 maxss xmm0, [apps_x]
 movss [%$x], xmm0
.step:
 cvtsi2ss xmm1, r12d
 mfop xmm1, mul, WIDE_
 addss xmm1, [apps_x]
 movss xmm0, [%$x]
 subss xmm0, xmm1
 ; A bit more than half of the way, so that it does not waver between two places.
 mov esi, r12d
 lf xmm1, 25.0
 comiss xmm0, xmm1
 ja .on
 lf xmm1, -25.0
 comiss xmm1, xmm0
 jbe .there
 dec esi
 jmp .swap
.on:
 inc esi
.swap:
 mov ecx, r12d
 mov edx, esi
 call row_swap
 ; The other one goes to where this one was.
 mov ecx, r12d
 call icon_of
 mov rbx, rax
 mov ecx, r12d
 call place_px
 lw rdx, "Offset.X"
 call_ go_to, [rbx + ICON.layer + LAYER.visual], _, &rbx + ICON.x, &sp_follow
 mov r12d, esi
 lea eax, [rsi + 1]
 mov [row_held], eax
 jmp .step
.there:
 mov ecx, r12d
 call icon_of
 mov rbx, rax
 mf xmm3, [%$x], mul, [k]
 roundss xmm3, xmm3, 0
 comiss xmm3, [rbx + ICON.x + ANIM.goal]
 je .out
 lw rdx, "Offset.X"
 call_ go_to, [rbx + ICON.layer + LAYER.visual], _, &rbx + ICON.x, 0
.out:
 leave_
endproc
; Places ecx and edx change with each other, in the list of buttons too.
proc row_swap
 begin
 lea r8, [row]
 mov eax, [r8 + rcx * 4]
 mov r9d, [r8 + rdx * 4]
 mov [r8 + rcx * 4], r9d
 mov [r8 + rdx * 4], eax
 imul ecx, ecx, TASK_size
 imul edx, edx, TASK_size
 lea r8, [tasks]
 add rcx, r8
 add rdx, r8
 mov r8d, TASK_size / 8
.next:
 mov rax, [rcx]
 mov r9, [rdx]
 mov [rcx], r9
 mov [rdx], rax
 add rcx, 8
 add rdx, 8
 dec r8d
 jnz .next
 leave_
endproc

; Let go: it glides into its place, and the order is kept.
proc row_drop
 begin
 mov esi, [row_held]
 dec esi
 js .out
 mov dword [row_held], 0
 mov ecx, esi
 call icon_of
 mov rbx, rax
 mov ecx, esi
 call place_px
 lw rdx, "Offset.X"
 call_ go_to, [rbx + ICON.layer + LAYER.visual], _, &rbx + ICON.x, &sp_follow
 lf xmm3, 1.0
 call_ lift_to, rbx, _, _, &sp_follow
 ; What can be clicked is where it will be.
 call_ page_paint, I_APPS
 call_ cold, I_APPS
 call pins_sort
 inv SetTimer, [input_w], T_ROW, 420, 0
.out:
 leave_
endproc
; They have come to rest and are part of the island again.
proc row_end
 begin
 cmp dword [row_n], 0
 je .out
 call row_drop
 inv KillTimer, [input_w], T_ROW
 mov dword [row_n], 0
 call_ page_paint, I_APPS
 call_ cold, I_APPS
 call_ show, [row_box], 0
.out:
 leave_
endproc

; The pinned ones get the order they have on the bar; those that are not there come last.
proc pins_sort
 local %$new, 256
 begin
 xor ebx, ebx
 lea rdi, [%$new]
 lea rsi, [tasks]
 mov ecx, [tasks_n]
.task:
 test ecx, ecx
 jz .others
 cmp dword [rsi + TASK.pinned], 0
 je .on
 cmp ebx, 32
 jae .others
 mov rax, [rsi + TASK.rec]
 mov [rdi + rbx * 8], rax
 inc ebx
.on:
 add rsi, TASK_size
 dec ecx
 jmp .task
.others:
 lea rsi, [pins]
 xor ecx, ecx
.pin:
 cmp ecx, [pins_n]
 jae .compare
 mov rax, [rsi + rcx * 8]
 inc ecx
 xor edx, edx
.known:
 cmp edx, ebx
 jae .new
 cmp [rdi + rdx * 8], rax
 je .pin
 inc edx
 jmp .known
.new:
 cmp ebx, 32
 jae .compare
 mov [rdi + rbx * 8], rax
 inc ebx
 jmp .pin
.compare:
 cmp ebx, [pins_n]          ; the same ones, or something is wrong here
 jne .out
 xor ecx, ecx
 xor edx, edx
.each:
 cmp ecx, ebx
 jae .all
 mov rax, [rdi + rcx * 8]
 cmp rax, [rsi + rcx * 8]
 je .same
 mov [rsi + rcx * 8], rax
 mov edx, 1
.same:
 inc ecx
 jmp .each
.all:
 test edx, edx
 jz .out
 mov dword [stale], 1
 call pins_save
.out:
 leave_
endproc
