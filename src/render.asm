; Draws the bar or Start into a file, without touching the screen: `smooth-asm --render start out.png
; [light]`. The same made-up day as `--render` of the original, so that both can be compared.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
extern put, github_demo, ai_demo, bar_config, island_on, demo_load, palette, rgb, offscreen, save_png, icon, p_light, p_sub, p_leave, p_clip, p_unclip, p_area, ui_glass
extern start_size, start_draw, start_body, body_r, body_h, island, island_height, bar_layout, island_x, island_w, wanted, pool_mark, pool_drain

section .bss
wide_: resd 1
high: resd 1
what: resd 1
alignb 8
panel: resq 1

section .text
; Pictures for all records at rcx, edx of them
proc load_all
 begin
 mov rbx, rcx
 mov esi, edx
.next:
 test esi, esi
 jz .out
 call_ icon, [rbx + REC.id], 64
 mov [rbx + REC.pic], rax
 mov ecx, 1
 cmp rax, 1
 sbb ecx, -1
 mov [rbx + REC.state], rcx
 add rbx, REC_size
 dec esi
 jmp .next
.out:
 leave_
endproc

proc scene
 local %$r, 16
 begin
 stops_
 mov ecx, 0x3a4a7a
 call rgb
 mov rcx, rax
 stop_ 0.0, rcx
 mov ecx, 0xb0688c
 call rgb
 mov rcx, rax
 stop_ 1.0, rcx
 xorps xmm1, xmm1
 call_ p_light, &p_area, _, &grad, 2 | RIGHT_
 cmp dword [what], 0
 je .bar
 cmp qword [panel], 0
 jne .panel
 ff [%$r], 40.0
 ff [%$r + 4], 40.0
 mf [%$r + 8], [wide_], sub, 80.0
 mf [%$r + 12], [high], sub, 80.0
 lf xmm1, 28.0
 call_ ui_glass, &%$r
 call_ p_sub, &%$r
 call start_draw
 call_ p_clip, &body_r
 copy_ %$r, body_r
 mov eax, [body_h]
 mov [%$r + 12], eax
 call_ p_sub, &%$r
 call start_body
 call p_leave
 call p_unclip
 call p_leave
 jmp .out
.panel:
 mov rbx, [panel]
 ff [%$r], 40.0
 ff [%$r + 4], 40.0
 mf [%$r + 8], [wide_], sub, 80.0
 mf [%$r + 12], [high], sub, 80.0
 movss xmm1, [rbx + PANEL.round]
 call_ ui_glass, &%$r
 call_ p_sub, &%$r
 mov dword [body_h], 0
 call [rbx + PANEL.draw]
 cmp qword [rbx + PANEL.body], 0
 je .panelled
 cmp dword [body_h], 0
 je .panelled
 call_ p_clip, &body_r
 copy_ %$r, body_r
 mov eax, [body_h]
 mov [%$r + 12], eax
 call_ p_sub, &%$r
 call [rbx + PANEL.body]
 call p_leave
 call p_unclip
.panelled:
 call p_leave
 jmp .out
.bar:
 xor esi, esi
.island:
 lea rcx, [island_on]
 cmp dword [rcx + rsi * 4], 0
 je .none
 mov ecx, esi
 call island_height
 movss [%$r + 12], xmm0
 lea rcx, [island_x]
 mov eax, [rcx + rsi * 4]
 mov [%$r], eax
 lea rcx, [island_w]
 mov eax, [rcx + rsi * 4]
 mov [%$r + 8], eax
 lf xmm1, 99.0
 mf xmm0, [%$r + 12], mul, 0.5
 subss xmm1, xmm0
 movss [%$r + 4], xmm1
 movaps xmm1, xmm0
 mfop xmm1, min, 24.0
 call_ ui_glass, &%$r
 call_ p_sub, &%$r
 call_ island, rsi, 1
 call p_leave
.none:
 inc esi
 cmp esi, ISLANDS
 jb .island
.out:
 leave_
endproc

; ecx: 0 the bar, 1 Start; rdx: file; r8d: 1 for dark; r9: a line of `views` or 0 → eax: 0 when it worked
proc render
 local %$accent, 16
 begin
 mov [what], ecx
 mov r12, r9
 mov rbx, rdx
 mov esi, r8d
 call demo_load
 mov ecx, 0x7aa2f7
 call rgb
 mov rcx, rax
 lf xmm2, 0.62
 call_ palette, _, rsi
 call_ load_all, [apps], 8
 call_ load_all, &recent, 2
 test r12, r12
 jz .none
 mov rax, [r12 + 8]
 mov [panel], rax
 mov rax, [r12 + 16]
 test rax, rax
 jz .none
 call rax
.none:
 ff [wide_], 1920.0
 ff [high], 130.0
 cmp dword [what], 0
 jne .start
 lw rcx, "bar.order"
 lw rdx, "wallpaper|github|cpu|memory|status|pill|apps|ai|disk"
 call put
 call github_demo
 call ai_demo
 call bar_config
 lf xmm1, 1920.0
 call bar_layout
 jmp .paint
.start:
 lf xmm1, 1080.0
 lf xmm2, 1920.0
 mov rax, [panel]
 test rax, rax
 jz .own
 lea rcx, [wide_]
 call [rax + PANEL.size]
 jmp .sized
.own:
 call_ start_size, &wide_
.sized:
 mf [wide_], [wide_], add, 80.0
 mf [high], [high], add, 80.0
.paint:
 cvttss2si r12d, dword [wide_]
 cvttss2si r13d, dword [high]
 lf xmm2, 1.0
 call_ offscreen, r12, r13, _, &scene
 test rax, rax
 jz .no
 call_ save_png, rbx, rax, r12, r13
 jmp .out
.no:
 mov eax, 1
.out:
 leave_
endproc
