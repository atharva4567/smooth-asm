; What the settings say about looks and movement, carried out while everything is on the screen.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "glass.inc"
%define PANEL_OWN
%include "panel.inc"
%include "live.inc"
extern cfg_get, cfg_int, colours, font_now, glass_scale, glass_style, glass_fit, glass_solid, glass_calm, wsame
extern panel_on, panel_lay, panel_paint, start_lay, start_paint, start_seen, stale, ring_w, laid, sizes_now, islands_down, wins, wins_n

section .bss
alignb 8
looks: resq 1               ; a number for the settings that were carried out last
down: resd 1                ; the bar has gone over the edge
section .text

; Is setting rcx the word rdx? → eax
global cfg_is
proc cfg_is
 begin
 mov rbx, rdx
 call cfg_get
 test rax, rax
 jz .out
 call_ wsame, rax, rbx
.out:
 leave_
endproc
; What is chosen in all the settings that are about looks, as one number → rax
proc looks_now
 begin
 mov rbx, 0xcbf29ce484222325
 lea rsi, [.names]
.next:
 mov rcx, [rsi]
 test rcx, rcx
 jz .out
 call cfg_get
 lea rdi, [.names]
 test rax, rax
 cmovnz rdi, rax
 test rax, rax
 jz .on
.letter:
 movzx eax, word [rdi]
 xor rbx, rax
 mov rcx, 0x100000001b3
 imul rbx, rcx
 add rdi, 2
 test eax, eax
 jnz .letter
.on:
 add rbx, 1
 mov rcx, 0x100000001b3
 imul rbx, rcx
 add rsi, 8
 jmp .next
.out:
 mov rax, rbx
 leave_
[section .data]
align 8
.names: dq .n1, .n2, .n3, .n4, .n5, .n6, .n7, .n8, 0
wide .n1, W("look.theme")
wide .n2, W("look.tint")
wide .n3, W("look.accent")
wide .n4, W("look.font")
wide .n5, W("look.glass")
wide .n6, W("look.style")
wide .n7, W("look.speed")
wide .n8, W("general.size")
__?SECT?__
endproc

; How fast everything moves, and whether it swings
proc springs
 local %$pace
 local %$calm
 begin
 mov dword [%$pace], __float32__(1.0)
 lw rcx, "look.speed"
 lw rdx, "relaxed"
 call cfg_is
 test eax, eax
 jz .snappy
 mov dword [%$pace], __float32__(0.72)
.snappy:
 lw rcx, "look.speed"
 lw rdx, "snappy"
 call cfg_is
 test eax, eax
 jz .style
 mov dword [%$pace], __float32__(1.4)
.style:
 lw rcx, "look.style"
 lw rdx, "calm"
 call cfg_is
 mov [%$calm], eax
 mov [glass_calm], eax
 lea rsi, [.all]
 mov ebx, 5
.next:
 mov rdi, [rsi]
 mf xmm0, [rsi + 8], mul, [%$pace]
 movss [rdi], xmm0
 lf xmm1, 10000000.0
 divss xmm1, xmm0
 cvttss2si rax, xmm1
 mov [rdi + 8], rax
 mov eax, [rsi + 12]
 cmp dword [%$calm], 0
 je .set
 mov eax, __float32__(1.0)
.set:
 mov [rdi + 4], eax
 add rsi, 16
 dec ebx
 jnz .next
 leave_
[section .data]
align 8
%macro of_ 3
 dq %1
 dd %2, %3
%endmacro
.all:
 of_ sp_panel, 15.0, 0.78
 of_ sp_retreat, 19.0, 1.0
 of_ sp_follow, 22.0, 0.82
 of_ sp_scroll, 34.0, 1.0
 of_ sp_feedback, 32.0, 1.0
__?SECT?__
endproc
; How large everything is besides what the screen asks for → xmm0
global size_factor
proc size_factor
 begin
 lea rsi, [.all]
.next:
 mov rdx, [rsi]
 test rdx, rdx
 jz .normal
 lw rcx, "general.size"
 call cfg_is
 test eax, eax
 jnz .this
 add rsi, 16
 jmp .next
.this:
 movss xmm0, [rsi + 8]
 jmp .out
.normal:
 lf xmm0, 1.0
.out:
 leave_
[section .data]
align 8
.all: dq .small
 dd 0.88, 0.0
 dq .large
 dd 1.14, 0.0
 dq .larger
 dd 1.3, 0.0
 dq 0
wide .small, W("small")
wide .large, W("large")
wide .larger, W("larger")
__?SECT?__
endproc

; What has to be known before the first glass is made
proc look_begin
 begin
 call looks_now
 mov [looks], rax
 call springs
 call font_now
 lw rcx, "look.glass"
 lw rdx, "solid"
 call cfg_is
 mov [glass_solid], eax
 leave_
endproc
; Carries out what the settings say now. ecx 1: also when they are the same, because Windows itself looks different.
proc look_news
 begin
 mov esi, ecx
 mov rdi, [looks]
 call look_begin
 cmp rdi, [looks]
 jne .new
 test esi, esi
 jz .out
.new:
 call colours
 call sizes_now
 movss xmm0, [k]
 call glass_scale
 lea rbx, [glasses]
 mov esi, GLASSES
.glass:
 call_ glass_fit, rbx
 call_ glass_style, rbx
 add rbx, GLASS_size
 dec esi
 jnz .glass
 mov dword [stale], 1
 mov dword [ring_w], 0
 mov dword [laid], 0
 call_ bar_lay, (1 << ISLANDS) - 1
 cmp dword [start_on], 0
 je .panel
 xor r9d, r9d
 call start_lay
 call start_paint
.panel:
 cmp qword [panel_on], 0
 je .edges
 call_ panel_lay, 0
 call panel_paint
.edges:
 call clickable
.out:
 leave_
endproc

; --- hiding by itself ---

; Looks whether the bar should be there: called a few times a second while it may hide.
proc bar_look
 local %$p
 local %$r, 16
 local %$top
 begin
 xor esi, esi               ; 1: over the edge with it
 lw rcx, "bar.hide"
 lw rdx, "always"
 call cfg_is
 test eax, eax
 jnz .away
 lw rcx, "bar.hide"
 lw rdx, "covered"
 call cfg_is
 test eax, eax
 jz .set
 ; Does a window reach under it?
 mf xmm0, [k], mul, 62.0
 cvttss2si eax, xmm0
 mov ecx, [screen + 12]
 sub ecx, eax
 mov [%$top], ecx
 mov ebx, [wins_n]
 lea rdi, [wins]
.window:
 test ebx, ebx
 jz .set
 inv IsIconic, [rdi + WIN.hwnd]
 test eax, eax
 jnz .on
 inv GetWindowRect, [rdi + WIN.hwnd], &%$r
 test eax, eax
 jz .on
 mov eax, [%$r + 12]
 cmp eax, [%$top]
 jle .on
 mov eax, [%$r]
 cmp eax, [screen + 8]
 jge .on
 mov eax, [%$r + 8]
 cmp eax, [screen]
 jg .away
.on:
 add rdi, WIN_size
 dec ebx
 jmp .window
.away:
 mov esi, 1
 ; Not from under the pointer, and not while something is open
 mov eax, [start_on]
 or eax, [menu_on]
 jnz .stay
 cmp qword [panel_on], 0
 jne .stay
 inv GetCursorPos, &%$p
 mov eax, [%$p]
 cmp eax, [screen]
 jl .set
 cmp eax, [screen + 8]
 jge .set
 mov ecx, [screen + 12]
 sub ecx, 3
 cmp dword [down], 0
 jne .near                  ; only the edge itself brings it back
 mf xmm0, [k], mul, 62.0
 cvttss2si eax, xmm0
 sub ecx, eax
.near:
 cmp [%$p + 4], ecx
 jl .set
.stay:
 xor esi, esi
.set:
 cmp esi, [down]
 je .pill
 mov [down], esi
 call_ islands_down, rsi
.pill:
 test esi, esi
 jz .pill_set
 call pill_mode             ; codes, notifications, screenshots and the volume are worth coming out for
 cmp eax, 5
 setb sil
 movzx esi, sil
.pill_set:
 call_ pill_down, rsi
.out:
 leave_
 extern menu_on, screen, pill_mode, pill_down
endproc
