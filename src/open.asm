; Panels: they swell out of an island or float above it, and go back there. One is open at a time.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "glass.inc"
%include "panel.inc"
%include "live.inc"
%include "keys.inc"
extern place_at, size_to, show, container, clip_edges, add_top, fade_to, go_to, number, glass_move, glass_new, glass_style, glass_sweep, center_at, layer_new
extern grown, grown_w, grown_x, island_height, menu_close, tip_off, paint_trim, minus, wlen, body_r, body_h

section .bss
extern thumb_n, thumb_list, thumbs_show, thumbs_clear
global panel_on, panel_isle, sliding, keyless
alignb 8
panel_on: resq 1            ; the PANEL that is open, or 0
last: resq 1                ; the one that is going
panel_well: resq 1          ; what its scrolling part is seen through
slide_data: resq 1
scroll_at: resb ANIM_size
panel_r: resd 4
pics: resb THUMB_size * MOST_OPEN
from_r: resd 4              ; what it floats above
slide_r: resd 4             ; the slider in hand, on the overlay
panel_isle: resd 1          ; the island it belongs to
scroll: resd 1
sliding: resd 1
slide_act: resd 1
rested: resd 1               ; it is where it belongs
keyless: resd 1             ; it leaves the keyboard to the window in front
seen: resd 1                ; its glass is on the screen, maybe on its way out

section .text
; Its glass and pages. rcx: root of the overlay, xmm1, xmm2: size of the overlay in pixels
proc panel_furnish
 begin
 lea rbx, [PANEL_G]
 call_ glass_new, rbx, _, rcx
 call_ glass_style, rbx
 lw rdx, "cw"
 xorps xmm2, xmm2
 call_ number, [rbx + GLASS.props]
 lw rdx, "ch"
 xorps xmm2, xmm2
 call_ number, [rbx + GLASS.props]
 call container
 mov rdi, rax
 call_ add_top, [rbx + GLASS.content], rdi
 ; What is on it stays at the edge it grows from.
 follow rdi, "Offset", "Vector3(g.px - g.cw * g.ax, g.py - g.ch * g.ay, 0)"
 call_ page_new, P_PANEL, rdi, 0
 call container
 mov [panel_well], rax
 call_ add_top, rdi, rax
 call_ clip_edges, [panel_well]
 call container
 mov rsi, rax
 call_ add_top, [panel_well], rsi
 call_ page_new, P_PBODY, rsi, 0
 mov qword [PAGE_(P_PANEL) + PAGE.r + 8], 0
 mov qword [PAGE_(P_PBODY) + PAGE.r + 8], 0
 leave_
endproc

; Works out where the open panel goes, and sends it there on spring rcx; 0 puts it there.
proc panel_lay
 local %$px, 16
 local %$s, 16
 begin
 mov r12, rcx
 mov rbx, [panel_on]
 movss xmm1, [sh]
 movss xmm2, [sw]
 lea rcx, [%$s]
 call [rbx + PANEL.size]
 mov rax, [%$s]
 mov [panel_r + 8], rax
 mov eax, [rbx + PANEL.from]
 cmp eax, ABOVE
 je .above
 cmp eax, MIDDLE
 je .middle
 ; Out of an island: `bar_layout` says where, for the others make room.
 mov [grown], eax
 mov ecx, [%$s]
 mov [grown_w], ecx
 mov ecx, eax
 call_ bar_lay, 0
 mov eax, [grown_x]
 mov [panel_r], eax
 ; Its lower edge stays where the island's was.
 lf xmm3, 20.0
 cmp dword [grown], I_PILL
 jne .rest
 lf xmm3, 23.0
.rest:
 addss xmm3, [sh]
 mfop xmm3, sub, 31.0
 subss xmm3, [%$s + 4]
 movss [panel_r + 4], xmm3
 jmp .placed
.above:
 ; Above the middle of what opened it, but all of it on the screen
 mf xmm3, [%$s], mul, -0.5
 mf xmm1, [from_r + 8], mul, 0.5, add, [from_r]
 addss xmm3, xmm1
 mf xmm1, [sw], sub, 8.0, sub, [%$s], max, 8.0
 mfop xmm3, max, 8.0
 minss xmm3, xmm1
 movss [panel_r], xmm3
 mf xmm3, [sh], sub, 51.0
 minss xmm3, [from_r + 4]
 mfop xmm3, sub, 10.0
 subss xmm3, [%$s + 4]
 mfop xmm3, max, 8.0
 movss [panel_r + 4], xmm3
 jmp .placed
.middle:
 mf xmm3, [sw], sub, [%$s], mul, 0.5
 roundss xmm3, xmm3, 0
 movss [panel_r], xmm3
 mf xmm3, [sh], sub, [%$s + 4], mul, 0.5, sub, 12.0, max, 8.0
 roundss xmm3, xmm3, 0
 movss [panel_r + 4], xmm3
.placed:
 copy_ PAGE_(P_PANEL) + PAGE.r, panel_r
 call_ in_pixels, &panel_r, &%$px
 lw rdx, "cw"
 movss xmm2, [%$px + 8]
 call_ number, [PANEL_G + GLASS.props]
 lw rdx, "ch"
 movss xmm2, [%$px + 12]
 call_ number, [PANEL_G + GLASS.props]
 mf xmm2, [rbx + PANEL.round], mul, [k]
 call_ glass_move, &PANEL_G, &%$px, _, r12
 leave_
endproc

; Paints the open panel.
proc panel_paint
 local %$px, 16
 begin
 mov rbx, [panel_on]
 test rbx, rbx
 jz .out
 mov rax, [rbx + PANEL.draw]
 mov [PAGE_(P_PANEL) + PAGE.draw], rax
 mov dword [body_h], 0
 mov dword [thumb_n], 0
 call_ page_paint, P_PANEL
 lea rsi, [PAGE_(P_PBODY)]
 xorps xmm0, xmm0
 cmp qword [rbx + PANEL.body], 0
 je .none
 comiss xmm0, [body_h]
 jae .none
 mf [rsi + PAGE.r], [body_r], add, [panel_r]
 mf [rsi + PAGE.r + 4], [body_r + 4], add, [panel_r + 4]
 mov rax, [body_r + 8]
 mov [rsi + PAGE.r + 8], rax
 call_ in_pixels, &body_r, &%$px
 movss xmm1, [%$px]
 movss xmm2, [%$px + 4]
 call_ place_at, [panel_well]
 movss xmm1, [%$px + 8]
 movss xmm2, [%$px + 12]
 call_ size_to, [panel_well]
 mov rax, [rbx + PANEL.body]
 mov [rsi + PAGE.draw], rax
 call_ page_paint, P_PBODY
 call_ show, [panel_well], 1
 ; It may have become shorter.
 call_ panel_scroll, 0
 jmp .out
.none:
 mov qword [rsi + PAGE.r + 8], 0
 mov dword [rsi + PAGE.view + VIEW.n], 0
 call_ show, [panel_well], 0
.out:
 call pictures
 leave_
endproc
; The live pictures of windows that the panel wants. They lie on top of everything and do not move with
; the glass, so they wait until it is at rest.
proc pictures
 begin
 cmp dword [rested], 0
 je .out
 mov ebx, [thumb_n]
 test ebx, ebx
 jnz .some
 call thumbs_clear
 jmp .out
.some:
 lea rsi, [thumb_list]
 lea rdi, [pics]
 mov ecx, ebx
.next:
 mov rax, [rsi]
 mov [rdi], rax
 movups xmm0, [rsi + THUMB.r]
 movq xmm1, [panel_r]
 addps xmm0, xmm1
 movups [rdi + THUMB.r], xmm0
 add rsi, THUMB_size
 add rdi, THUMB_size
 dec ecx
 jnz .next
 movss xmm3, [k]
 call_ thumbs_show, [root], &pics, rbx
.out:
 leave_
endproc
proc panel_rests
 begin
 cmp qword [panel_on], 0
 je .out
 mov dword [rested], 1
 call pictures
.out:
 leave_
endproc
; Something about it has changed: paints it, and looks again at what the pointer is on.
proc panel_again
 begin
 call panel_paint
 call_ cold, P_PANEL
 call_ cold, P_PBODY
 call hover
 leave_
endproc

; Scrolls to where `scroll` says, on spring rcx.
proc panel_scroll
 begin
 mov rsi, rcx
 mf xmm1, [body_h], sub, [body_r + 12], max, 0.0
 movss xmm0, [scroll]
 minss xmm0, xmm1
 mfop xmm0, max, 0.0
 movss [scroll], xmm0
 mulss xmm0, [k]
 roundss xmm0, xmm0, 0
 xorps xmm3, xmm3
 subss xmm3, xmm0
 test rsi, rsi
 jnz .go
 comiss xmm3, [scroll_at + ANIM.goal]
 je .out
.go:
 lw rdx, "Offset.Y"
 call_ go_to, [PAGE_(P_PBODY) + PAGE.host], _, &scroll_at, rsi
.out:
 leave_
endproc
; The wheel: xmm0 units further down → eax: 0 when nothing scrolls here
proc panel_wheel
 begin
 xor eax, eax
 cmp qword [panel_on], 0
 je .out
 xorps xmm1, xmm1
 comiss xmm1, [PAGE_(P_PBODY) + PAGE.r + 8]
 jae .out
 addss xmm0, [scroll]
 movss [scroll], xmm0
 call_ panel_scroll, &sp_scroll
 call hover
 mov eax, 1
.out:
 leave_
endproc
; How far it is scrolled, for whoever asks what is under the pointer → xmm0
global panel_scrolled
panel_scrolled:
 movss xmm0, [scroll]
 ret
; Back to the top; for a panel that shows something else now
proc panel_top
 begin
 mov dword [scroll], 0
 leave_
endproc

; What was painted fades in, a little smaller at first: it opens up together with the glass.
proc content_in
 begin
 mov rbx, [PAGE_(P_PANEL) + PAGE.host]
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, rbx, _, _, 0
 lw rdx, "Opacity"
 lf xmm2, 1.0
 call_ fade_to, rbx, _, _, 190
 leave_
endproc
; Glass rcx grows to its full size (edx 1) or shrinks a little (0) while it comes or goes.
proc zoom
 local %$from
 local %$to
 begin
 mov rbx, rcx
 mov esi, edx
 mov dword [%$from], __float32__(0.93)
 mov dword [%$to], __float32__(1.0)
 test esi, esi
 jnz .in
 mov dword [%$to], __float32__(0.96)
 jmp .go
.in:
 lw rdx, "Scale.X"
 movss xmm2, [%$from]
 call_ fade_to, [rbx + GLASS.root], _, _, 0
 lw rdx, "Scale.Y"
 movss xmm2, [%$from]
 call_ fade_to, [rbx + GLASS.root], _, _, 0
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [rbx + GLASS.root], _, _, 0
 call_ show, [rbx + GLASS.root], 1
.go:
 lw rdx, "Scale.X"
 movss xmm2, [%$to]
 call_ fade_to, [rbx + GLASS.root], _, _, 160
 lw rdx, "Scale.Y"
 movss xmm2, [%$to]
 call_ fade_to, [rbx + GLASS.root], _, _, 160
 lw rdx, "Opacity"
 cvtsi2ss xmm2, esi
 call_ fade_to, [rbx + GLASS.root], _, _, 140
 leave_
endproc
; Glass rcx at rectangle rdx (units) will come and go around the middle of its lower edge (r8d 1) or its middle (0).
proc pivot
 local %$px, 16
 begin
 mov rbx, rcx
 mov esi, r8d
 call_ in_pixels, rdx, &%$px
 mf xmm1, [%$px + 8], mul, 0.5, add, [%$px]
 mf xmm2, [%$px + 4], add, [%$px + 12]
 test esi, esi
 jnz .set
 mf xmm2, [%$px + 12], mul, 0.5, add, [%$px + 4]
.set:
 call_ center_at, [rbx + GLASS.root]
 leave_
endproc

; Opens PANEL rcx for island edx, or closes it when it is the one that is open.
proc panel_open
 local %$px, 16
 local %$old
 local %$isle
 begin
 mov rbx, rcx
 mov esi, edx
 cmp rbx, [panel_on]
 jne .other
 call panel_close
 jmp .out
.other:
 call start_close
 call menu_close
 call tip_off
 inv KillTimer, [input_w], T_PANEL
 mov rax, [panel_on]
 mov [%$old], rax
 mov eax, [panel_isle]
 mov [%$isle], eax
 mov eax, [rbx + PANEL.from]
 test eax, eax
 js .free
 mov esi, eax
.free:
 test esi, esi
 jns .known
 mov esi, I_PILL
.known:
 ; The one before goes without a farewell, for this one takes over its glass.
 mov rdi, [%$old]
 test rdi, rdi
 jz .fresh
 mov qword [panel_on], 0
 call [rdi + PANEL.close]
 jmp .set
.fresh:
 cmp dword [seen], 0
 je .set
 mov eax, [%$isle]
 mov rcx, [last]
 cmp dword [rcx + PANEL.from], 0
 jl .set
 call_ isle_show, rax, 1
.set:
 mov dword [rested], 0
 call thumbs_clear
 inv SetTimer, [input_w], T_THUMBS, 170, 0
 mov qword [field_on], 0
 mov dword [scroll], 0
 mov dword [sliding], 0
 mov [panel_isle], esi
 mov [panel_on], rbx
 page_ rcx, esi
 copy_ from_r, rcx + PAGE.r
 call [rbx + PANEL.open]
 mov rdi, [%$old]
 test rdi, rdi
 jz .come
 cmp esi, [%$isle]
 jne .leave
 mov eax, [rdi + PANEL.from]
 cmp eax, [rbx + PANEL.from]
 jne .leave
 ; From one page of the same thing to another: the glass only changes its shape.
 call_ panel_lay, &sp_panel
 jmp .paint
.leave:
 cmp dword [rdi + PANEL.from], 0
 jl .come
 mov dword [grown], -1
 call_ isle_show, dword [%$isle], 1
.come:
 mov dword [seen], 1
 mov dword [grown], -1
 cmp dword [rbx + PANEL.from], 0
 jl .float
 ; It begins as the island it comes from and swells.
 page_ rcx, esi
 call_ in_pixels, &rcx + PAGE.r, &%$px
 mf xmm2, [%$px + 12], mul, 0.5
 call_ glass_move, &PANEL_G, &%$px, _, 0
 lw rdx, "Scale.X"
 lf xmm2, 1.0
 call_ fade_to, [PANEL_G + GLASS.root], _, _, 0
 lw rdx, "Scale.Y"
 lf xmm2, 1.0
 call_ fade_to, [PANEL_G + GLASS.root], _, _, 0
 call_ show, [PANEL_G + GLASS.root], 1
 lw rdx, "Opacity"
 lf xmm2, 1.0
 call_ fade_to, [PANEL_G + GLASS.root], _, _, 0
 call_ isle_show, rsi, 0
 call_ panel_lay, &sp_panel
 call_ glass_sweep, &PANEL_G
 jmp .paint
.float:
 call_ bar_lay, 0
 call_ panel_lay, 0
 xor r8d, r8d
 cmp dword [rbx + PANEL.from], ABOVE
 sete r8b
 call_ pivot, &PANEL_G, &panel_r
 call_ zoom, &PANEL_G, 1
 call_ glass_sweep, &PANEL_G
.paint:
 call panel_paint
 call content_in
 call clickable
 cmp dword [keyless], 0
 jne .warm
 inv SetForegroundWindow, [input_w]
 inv SetFocus, [input_w]
.warm:
 call_ cold, P_PANEL
 call_ cold, P_PBODY
 call hover
.out:
 leave_
endproc

proc panel_close
 local %$px, 16
 begin
 mov rbx, [panel_on]
 test rbx, rbx
 jz .out
 mov qword [panel_on], 0
 mov [last], rbx
 mov dword [rested], 0
 call thumbs_clear
 mov qword [field_on], 0
 mov dword [sliding], 0
 call [rbx + PANEL.close]
 mov qword [PAGE_(P_PANEL) + PAGE.r + 8], 0
 mov qword [PAGE_(P_PBODY) + PAGE.r + 8], 0
 mov dword [PAGE_(P_PANEL) + PAGE.view + VIEW.n], 0
 mov dword [PAGE_(P_PBODY) + PAGE.view + VIEW.n], 0
 mov dword [grown], -1
 call_ bar_lay, 0
 cmp dword [rbx + PANEL.from], 0
 jl .float
 ; Back into the island
 mov eax, [panel_isle]
 page_ rcx, eax
 call_ in_pixels, &rcx + PAGE.r, &%$px
 mf xmm2, [%$px + 12], mul, 0.5
 call_ glass_move, &PANEL_G, &%$px, _, &sp_retreat
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [PAGE_(P_PANEL) + PAGE.host], _, _, 90
 inv SetTimer, [input_w], T_PANEL, 230, 0
 jmp .rest
.float:
 call_ zoom, &PANEL_G, 0
 inv SetTimer, [input_w], T_PANEL, 170, 0
.rest:
 call clickable
 call hover
.out:
 leave_
endproc
; Its way out is over.
proc panel_gone
 begin
 cmp qword [panel_on], 0
 jne .out
 mov rcx, [last]
 test rcx, rcx
 jz .out
 mov dword [seen], 0
 cmp dword [rcx + PANEL.from], 0
 jl .hide
 call_ isle_show, dword [panel_isle], 1
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [PANEL_G + GLASS.root], _, _, 130
 jmp .trim
.hide:
 call_ show, [PANEL_G + GLASS.root], 0
.trim:
 call paint_trim
.out:
 leave_
endproc

; Does what answer eax of an act asks for.
proc panel_answer
 begin
 cmp ecx, PAINT
 je .paint
 cmp ecx, LAY
 je .lay
 cmp ecx, SHUT
 jne .out
 call panel_close
 jmp .out
.lay:
 cmp qword [panel_on], 0
 je .out
 call_ panel_lay, &sp_follow
 call panel_again
 call clickable
 jmp .out
.paint:
 call panel_again
.out:
 leave_
endproc
; An act of the open panel's own: ecx, rdx, xmm2
proc panel_act
 begin
 mov rax, [panel_on]
 test rax, rax
 jz .out
 call [rax + PANEL.act]
 mov ecx, eax
 call panel_answer
.out:
 leave_
endproc
; Topics ecx have something new.
proc panel_news
 begin
 mov rbx, [panel_on]
 test rbx, rbx
 jz .out
 test [rbx + PANEL.topics], ecx
 jz .out
 cmp dword [sliding], 0
 jne .paint                 ; it would slip out of the hand
 call_ panel_lay, &sp_follow
.paint:
 call panel_again
 call clickable
.out:
 leave_
endproc

; --- sliders ---

; The pointer has gone down on SPOT rcx of page edx, which can be dragged.
proc slide_begin
 begin
 mov rbx, rcx
 page_ rsi, edx
 copy_ slide_r, rbx + SPOT.r
 mf [slide_r], [slide_r], add, [rsi + PAGE.r]
 mov eax, [rbx + SPOT.act]
 mov [slide_act], eax
 mov rax, [rbx + SPOT.data]
 mov [slide_data], rax
 mov dword [sliding], 1
 inv SetCapture, [input_w]
 call slide_move
 leave_
endproc
proc slide_move
 begin
 cmp dword [sliding], 0
 je .out
 ; A thick one has its round ends outside of the way; a thin one, not over 26 high, goes from edge to edge.
 mf xmm2, [mouse_x], sub, [slide_r]
 movss xmm3, [slide_r + 8]
 lf xmm0, 26.0
 comiss xmm0, [slide_r + 12]
 jae .thin
 mf xmm1, [slide_r + 12], mul, 0.5
 subss xmm2, xmm1
 subss xmm3, [slide_r + 12]
.thin:
 divss xmm2, xmm3
 mfop xmm2, max, 0.0
 mfop xmm2, min, 1.0
 mov ecx, [slide_act]
 call_ panel_act, _, [slide_data]
.out:
 leave_
endproc
proc slide_end
 begin
 cmp dword [sliding], 0
 je .out
 mov dword [sliding], 0
 inv ReleaseCapture
 call_ panel_act, A_LET_GO, [slide_data]
.out:
 leave_
endproc

; --- writing into a field ---

; Character ecx → eax: 1 when it was for a field
proc field_char
 begin
 mov rbx, [field_on]
 xor eax, eax
 test rbx, rbx
 jz .out
 mov esi, ecx
 cmp esi, 13
 je .taken
 cmp esi, 27
 je .taken
 cmp esi, 9
 je .taken
 cmp esi, 22
 je .paste
 cmp esi, 127
 je .clear
 cmp esi, 8
 je .back
 cmp esi, 32
 jb .taken
 call put
 jmp .typed
.clear:
 call_ field_set, rbx, 0
 jmp .typed
.back:
 cmp dword [rbx + FIELD.caret], 0
 je .taken
 dec dword [rbx + FIELD.caret]
 call take
 jmp .typed
.paste:
 inv OpenClipboard, [input_w]
 test eax, eax
 jz .taken
 inv GetClipboardData, 13
 test rax, rax
 jz .shut
 mov rdi, rax
 inv GlobalLock, rdi
 test rax, rax
 jz .shut
 mov r12, rax
.letter:
 movzx esi, word [r12]
 cmp esi, 32
 jb .pasted
 call put
 add r12, 2
 jmp .letter
.pasted:
 inv GlobalUnlock, rdi
.shut:
 inv CloseClipboard
.typed:
 call_ panel_act, A_TYPED, rbx
 call panel_again
.taken:
 mov eax, 1
.out:
 leave_
; esi goes in where the caret of the field at rbx is. Changes rax, rcx, rdx.
put:
 mov eax, [rbx + FIELD.n]
 cmp eax, 250
 jae .full
 mov ecx, [rbx + FIELD.caret]
.move:
 mov dx, [rbx + FIELD.text + rax * 2]
 mov [rbx + FIELD.text + rax * 2 + 2], dx
 cmp eax, ecx
 jbe .in
 dec eax
 jmp .move
.in:
 mov [rbx + FIELD.text + rcx * 2], si
 inc dword [rbx + FIELD.n]
 inc dword [rbx + FIELD.caret]
.full:
 ret
; The letter at the caret goes.
take:
 mov ecx, [rbx + FIELD.caret]
 cmp ecx, [rbx + FIELD.n]
 jae .end
 dec dword [rbx + FIELD.n]
.pull:
 mov ax, [rbx + FIELD.text + rcx * 2 + 2]
 mov [rbx + FIELD.text + rcx * 2], ax
 inc ecx
 test ax, ax
 jnz .pull
.end:
 ret
endproc
; Key ecx while a panel is open → eax: 1 when it was used
proc panel_key
 begin
 mov esi, ecx
 xor eax, eax
 cmp qword [panel_on], 0
 je .out
 mov rbx, [field_on]
 cmp esi, 0x1B
 je .escape
 test rbx, rbx
 jz .plain
 mov eax, [rbx + FIELD.caret]
 cmp esi, 0x0D
 je .enter
 cmp esi, 0x25
 je .left
 cmp esi, 0x27
 je .right
 cmp esi, 0x24
 je .home
 cmp esi, 0x23
 je .end
 cmp esi, 0x2E
 je .delete
.plain:
 cmp esi, 0x21              ; page up and down
 je .up
 cmp esi, 0x22
 je .down
 mov edx, esi
 call_ panel_act, A_KEY
 jmp .used
.up:
 lf xmm0, -300.0
 call panel_wheel
 jmp .used
.down:
 lf xmm0, 300.0
 call panel_wheel
 jmp .used
.escape:
 test rbx, rbx
 jz .close
 cmp dword [rbx + FIELD.n], 0
 je .close
 call_ field_char, 127
 jmp .used
.close:
 call panel_close
 jmp .used
.enter:
 call_ panel_act, A_ENTERED, rbx
 jmp .used
.left:
 sub eax, 1
 js .used
 jmp .caret
.right:
 cmp eax, [rbx + FIELD.n]
 jae .used
 inc eax
 jmp .caret
.home:
 xor eax, eax
 jmp .caret
.end:
 mov eax, [rbx + FIELD.n]
.caret:
 mov [rbx + FIELD.caret], eax
 call panel_again
 jmp .used
.delete:
 call take
 call_ panel_act, A_TYPED, rbx
 call panel_again
.used:
 mov eax, 1
.out:
 leave_
endproc
