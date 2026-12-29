; What windows look like: those of one app above its button, and all of them for Alt+Tab. The live pictures in them are made by
; the window manager, see thumbs.asm; here is only said where they go.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "keys.inc"
extern p_area, p_icon, p_stroke, p_light, p_clip, p_unclip, measure, alpha, rgb, spot, ui_plate, ui_picture, minus, wjoin, wcopy, wlen
extern wins, wins_n, list_wins, to_front, switching, score, m_ln
%include "search.inc"

ACROSS_N equ 4              ; windows of an app side by side
MOST_FILTER equ 60
A_SHUT_WINDOW equ A_OWN     ; HWND

section .bss
global thumb_list, thumb_n, windows_for
alignb 16
picked_r: resd 4            ; the chosen window in the switcher; no width for none
alignb 8
windows_for: resq 1         ; the TASK whose windows are shown; the core keeps it up to date
thumb_list: resb THUMB_size * MOST_OPEN
thumb_n: resd 1
alignb 8
switch_all: resq MOST_OPEN  ; the windows there were when it began, the one used last first
switch_: resq MOST_OPEN     ; those that match what was typed
all_n: resd 1
switch_n: resd 1
switch_at: resd 1           ; the chosen one
began: resd 1
filter_n: resd 1
filter: resw MOST_FILTER + 1
alignb 4
screen_w: resd 1
screen_h: resd 1
room_w: resd 1
room_h: resd 1
cols: resd 1
tile_w: resd 1
tile_h: resd 1
CLOSE_LETTERS equ 136
close_labels: resw CLOSE_LETTERS * MOST_OPEN

panel_ windows, TP_APPS, ABOVE, 24.0
panel_ switcher, TP_APPS, MIDDLE, 28.0

section .text

; --- both ---

; Asks window rcx to close, the way its own cross does.
proc window_close
 begin
 cmp dword [demo_on], 0     ; made-up numbers could be somebody's window
 jne .out
 inv PostMessageW, rcx, 0x10, 0, 0
.out:
 leave_
endproc
; Is window rcx only a button now? → eax
proc window_small
 begin
 cmp dword [demo_on], 0
 jne .demo
 inv IsIconic, rcx
 jmp .out
.demo:
 and ecx, 3
 xor eax, eax
 cmp ecx, 3
 sete al
.out:
 leave_
endproc
; What window WIN rdx looks like, for rectangle rcx: corners xmm1. The picture of its app, xmm2 large, when it is put away.
proc window_shot
 local %$r, 16
 local %$q
 local %$s
 begin
 mov rbx, rcx
 mov rsi, rdx
 movss [%$q], xmm1
 movss [%$s], xmm2
 call_ ui_plate, rbx, _, &c_card
 call_ window_small, [rsi + WIN.hwnd]
 test eax, eax
 jz .live
 middle rbx, [%$s], [%$s], %$r
 call_ ui_picture, [rsi + WIN.rec], &%$r
 jmp .out
.live:
 mov eax, [thumb_n]
 cmp eax, MOST_OPEN
 jae .out
 inc dword [thumb_n]
 imul eax, THUMB_size
 lea rcx, [thumb_list]
 add rcx, rax
 mov rax, [rsi + WIN.hwnd]
 mov [rcx + THUMB.hwnd], rax
 movups xmm0, [rbx]
 movups [rcx + THUMB.r], xmm0
.out:
 leave_
endproc
; In a picture for comparison there are no live ones: something dark stands in their place.
proc window_stand_ins
 begin
 cmp dword [demo_on], 0
 je .out
 lea rbx, [thumb_list + THUMB.r]
 mov esi, [thumb_n]
.next:
 dec esi
 js .out
 stops_
 mov ecx, 0x2b3350
 call rgb
 mov rcx, rax
 stop_ 0.0, rcx
 mov ecx, 0x10131f
 call rgb
 mov rcx, rax
 stop_ 1.0, rcx
 lf xmm1, 9.0
 call_ p_light, rbx, _, &grad, 2
 add rbx, THUMB_size
 jmp .next
.out:
 leave_
endproc

; --- the windows of one app ---

nothing_ windows_open
nothing_ windows_close

; How many windows of app rcx there are → eax
proc windows_count
 begin
 xor eax, eax
 lea rdx, [wins]
 mov ebx, [wins_n]
.next:
 dec ebx
 js .out
 cmp [rdx + WIN.rec], rcx
 jne .other
 inc eax
.other:
 add rdx, WIN_size
 jmp .next
.out:
 leave_
endproc
; Whose windows are shown → rax: REC, or 0. Asked anew every time, because what `windows_for` points to is refreshed.
windows_owner:
 mov rax, [windows_for]
 test rax, rax
 jz .none
 mov rax, [rax + TASK.rec]
.none:
 ret

proc windows_size
 local %$h
 begin
 mov rbx, rcx
 mf [%$h], xmm1, sub, 90.0
 call windows_owner
 call_ windows_count, rax
 cmp eax, 1
 adc eax, 0                 ; never less than one
 mov ecx, eax
 cmp ecx, ACROSS_N
 jbe .few
 mov ecx, ACROSS_N
.few:
 cvtsi2ss xmm3, ecx
 mfop xmm3, mul, 236.0
 mfop xmm3, add, 20.0
 movss [rbx], xmm3
 add eax, ACROSS_N - 1
 shr eax, 2
 cvtsi2ss xmm3, eax
 mfop xmm3, mul, 176.0
 mfop xmm3, add, 20.0
 minss xmm3, [%$h]
 movss [rbx + 4], xmm3
 leave_
endproc

proc windows_draw
 local %$r, 16
 local %$h, 16
 local %$x, 16
 local %$rec
 local %$q
 begin
 mov dword [thumb_n], 0
 call windows_owner
 mov [%$rec], rax
 xor r12d, r12d             ; which of all
 xor r13d, r13d             ; which of these
.next:
 cmp r12d, [wins_n]
 jae .drawn
 imul ebx, r12d, WIN_size
 lea rax, [wins]
 add rbx, rax
 inc r12d
 mov rax, [rbx + WIN.rec]
 cmp rax, [%$rec]
 jne .next
 mov eax, r13d
 and eax, ACROSS_N - 1
 cvtsi2ss xmm3, eax
 mfop xmm3, mul, 236.0
 mfop xmm3, add, 13.0
 movss [%$r], xmm3
 mov eax, r13d
 shr eax, 2
 cvtsi2ss xmm3, eax
 mfop xmm3, mul, 176.0
 mfop xmm3, add, 13.0
 movss [%$r + 4], xmm3
 ff [%$r + 8], 230.0
 ff [%$r + 12], 170.0
 xor esi, esi
 mov rax, [rbx + WIN.hwnd]
 cmp rax, [active_win]
 jne .plain
 inc esi
 lea rcx, [c_accent]
 lf xmm1, 0.18
 call alpha
 mov r8, rax
 lf xmm1, 15.0
 call_ ui_plate, &%$r
.plain:
 mov dword [%$q], __float32__(15.0)
 call_ spot, &%$r, A_WINDOW, [rbx + WIN.hwnd], &rbx + WIN.title, dword [%$q]
 last_ role, ROLE_RADIO
 last_ value, esi
 ; Its name, and a cross
 mf [%$h], [%$r], add, 10.0
 mf [%$h + 4], [%$r + 4], add, 4.0
 ff [%$h + 8], 216.0
 ff [%$h + 12], 28.0
 cut right, %$h, 26.0, %$x
 middle %$x, 24.0, 24.0, %$x
 ; Whoever cannot see it hears which one it closes. The label has to stay for as long as the panel.
 imul edi, r13d, CLOSE_LETTERS * 2
 lea rax, [close_labels]
 add rdi, rax
 lw rdx, "Close "
 call_ wcopy, rdi
 call_ wcopy, rax, &rbx + WIN.title
 call_ ui_icon_button, &%$x, 0xE711, A_SHUT_WINDOW, [rbx + WIN.hwnd], rdi
 text_ &rbx + WIN.title, &%$h, 1200, 400, &c_text
 mf [%$h], [%$r], add, 8.0
 mf [%$h + 4], [%$r + 4], add, 34.0
 ff [%$h + 8], 214.0
 ff [%$h + 12], 128.0
 lf xmm1, 9.0
 lf xmm2, 40.0
 call_ window_shot, &%$h, rbx
 inc r13d
 jmp .next
.drawn:
 call window_stand_ins
 leave_
endproc

proc windows_act
 begin
 cmp ecx, A_SHUT_WINDOW
 jne .out
 ; It may ask something first. Once it is gone the list of windows says so.
 call_ window_close, rdx
.out:
 xor eax, eax
 leave_
endproc

; --- all windows ---

; The window with handle rcx → rax: WIN, 0 when it is gone
proc window_of
 begin
 lea rax, [wins]
 mov ebx, [wins_n]
.next:
 dec ebx
 js .none
 cmp [rax + WIN.hwnd], rcx
 je .out
 add rax, WIN_size
 jmp .next
.none:
 xor eax, eax
.out:
 leave_
endproc

; Rows for `switch_n` windows, ecx in each → eax
proc switcher_rows
 begin
 mov eax, [switch_n]
 cmp eax, 1
 adc eax, 0
 lea eax, [rax + rcx - 1]
 xor edx, edx
 div ecx
 leave_
endproc
; How wide a tile can be with ecx columns → xmm0
proc switcher_tile
 begin
 mov ebx, ecx
 call switcher_rows
 cvtsi2ss xmm1, eax
 cvtsi2ss xmm2, ebx
 mf xmm0, [room_h], div, xmm1, sub, 32.0, mul, 1.6
 mf xmm3, [room_w], div, xmm2, min, 330.0
 minss xmm0, xmm3
 leave_
endproc
; Columns and tiles for `switch_n` windows on this screen
proc switcher_grid
 local %$most
 local %$best
 local %$shape
 begin
 mf [room_w], [screen_w], mul, 0.86, sub, 32.0
 mf [room_h], [screen_h], mul, 0.74, sub, 32.0
 mov esi, [switch_n]
 cmp esi, 1
 adc esi, 0
 mov r12d, esi              ; the most columns
 cmp r12d, 9
 jbe .few
 mov r12d, 9
.few:
 mov dword [%$most], 0
 mov edi, 1
.widest:
 call_ switcher_tile, rdi
 maxss xmm0, [%$most]
 movss [%$most], xmm0
 inc edi
 cmp edi, r12d
 jbe .widest
 mf [tile_h], [%$most], div, 1.6, add, 32.0
 ; As big as possible while everything fits. Several ways to do that: rather wide than tall, and full rows.
 mov dword [cols], 0
 mov edi, 1
.next:
 call_ switcher_tile, rdi
 mf xmm1, [%$most], sub, 0.5
 comiss xmm0, xmm1
 jbe .no
 call_ switcher_rows, rdi
 mov ebx, eax
 cvtsi2ss xmm1, edi
 mulss xmm1, [%$most]
 cvtsi2ss xmm2, ebx
 mulss xmm2, [tile_h]
 divss xmm1, xmm2
 mfop xmm1, div, 2.2
 cvtss2sd xmm0, xmm1
 call m_ln
 cvtsd2ss xmm0, xmm0
 pslld xmm0, 1
 psrld xmm0, 1              ; without its sign
 imul ebx, edi
 sub ebx, esi
 cvtsi2ss xmm1, ebx
 mfop xmm1, mul, 0.3
 addss xmm0, xmm1
 cmp dword [cols], 0
 je .better
 comiss xmm0, [%$best]
 jae .no
.better:
 movss [%$best], xmm0
 mov [cols], edi
.no:
 inc edi
 cmp edi, r12d
 jbe .next
 mov eax, [%$most]
 mov [tile_w], eax
 leave_
endproc

proc switcher_size
 begin
 mov rbx, rcx
 movss [screen_h], xmm1
 movss [screen_w], xmm2
 call switcher_begin
 xorps xmm0, xmm0
 cmp dword [filter_n], 0
 je .bare
 lf xmm0, 40.0
.bare:
 movss [rbx + 4], xmm0
 cmp dword [switch_n], 0
 jne .some
 ff [rbx], 380.0
 mf [rbx + 4], [rbx + 4], add, 130.0
 jmp .out
.some:
 call switcher_grid
 cvtsi2ss xmm3, dword [cols]
 mulss xmm3, [tile_w]
 mfop xmm3, add, 32.0
 mfop xmm3, max, 260.0
 movss [rbx], xmm3
 call_ switcher_rows, dword [cols]
 cvtsi2ss xmm3, eax
 mulss xmm3, [tile_h]
 mfop xmm3, add, 32.0
 addss xmm3, [rbx + 4]
 movss [rbx + 4], xmm3
.out:
 leave_
endproc

; What was typed, in the strip rcx
proc switcher_filter
 local %$a, 16
 local %$i, 16
 local %$w
 begin
 copy_ %$a, rcx
 cut left, %$a, 28.0, %$i
 call_ p_icon, 0xE721, &%$i, 1400, &c_dim
 call_ measure, &filter, 1400, 400
 movss [%$w], xmm0
 inset_ %$a, -1.0, 0.0, %$i
 call_ p_clip, &%$i
 ; Its end stays in view.
 mf xmm3, [%$w], sub, [%$a + 8], add, 4.0, max, 0.0
 mf [%$a], [%$a], sub, xmm3
 mf [%$a + 8], [%$a + 8], add, xmm3, add, 1000.0
 text_ &filter, &%$a, 1400, 400, &c_text
 call p_unclip
 leave_
endproc

proc switcher_draw
 local %$a, 16
 local %$r, 16
 local %$left
 begin
 mov dword [thumb_n], 0
 ff [picked_r + 8], 0.0
 inset_ p_area, 16.0, 16.0, %$a
 cmp dword [filter_n], 0
 je .bare
 cut top, %$a, 34.0, %$r
 cut top, %$a, 6.0, _
 call_ switcher_filter, &%$r
.bare:
 cmp dword [switch_n], 0
 jne .some
 lw r8, "No windows"
 lw r9, ""
 cmp dword [filter_n], 0
 je .empty
 lw r9, "Nothing matches"
.empty:
 call_ ui_empty, &%$a, 0xE8A7
 jmp .out
.some:
 call switcher_grid
 cvtsi2ss xmm3, dword [cols]
 mulss xmm3, [tile_w]
 mf xmm0, [%$a + 8], sub, xmm3, mul, 0.5, add, [%$a]
 movss [%$left], xmm0
 xor esi, esi
.next:
 cmp esi, [switch_n]
 jae .drawn
 lea rcx, [switch_]
 call_ window_of, [rcx + rsi * 8]
 test rax, rax
 jz .gone
 mov rbx, rax
 mov eax, esi
 xor edx, edx
 div dword [cols]
 cvtsi2ss xmm3, edx
 mulss xmm3, [tile_w]
 mf [%$r], [%$left], add, xmm3, add, 4.0
 cvtsi2ss xmm3, eax
 mulss xmm3, [tile_h]
 mf [%$r + 4], [%$a + 4], add, xmm3, add, 4.0
 mf [%$r + 8], [tile_w], sub, 8.0
 mf [%$r + 12], [tile_h], sub, 8.0
 call_ switcher_window, &%$r, rbx, rsi
.gone:
 inc esi
 jmp .next
.drawn:
 ; The frame around the chosen one
 xorps xmm0, xmm0
 comiss xmm0, [picked_r + 8]
 jae .out
 lea rcx, [c_accent]
 lf xmm1, 0.11
 call alpha
 fill_ &picked_r, 16.0, rax
 lf xmm1, 16.0
 lf xmm2, 2.0
 call_ p_stroke, &picked_r, _, _, &c_accent
.out:
 call window_stand_ins
 leave_
endproc
; WIN rdx, number r8d, in rectangle rcx
proc switcher_window
 local %$t, 16
 local %$i, 16
 local %$c
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov edi, r8d
 xor r12d, r12d
 cmp edi, [switch_at]
 jne .plain
 inc r12d
 copy_ picked_r, rbx
.plain:
 call_ spot, rbx, A_WINDOW, [rsi + WIN.hwnd], &rsi + WIN.title, dword [minus]
 last_ role, ROLE_RADIO
 last_ value, r12d
 mf [%$t], [rbx], add, 10.0
 mf [%$t + 4], [rbx + 4], add, 5.0
 mf [%$t + 8], [rbx + 8], sub, 14.0
 ff [%$t + 12], 22.0
 cut left, %$t, 18.0, %$i
 middle %$i, 17.0, 17.0, %$i
 call_ ui_picture, [rsi + WIN.rec], &%$i
 cut left, %$t, 7.0, _
 ; The first nine can be chosen by their number.
 cmp edi, 9
 jae .name
 cut right, %$t, 18.0, %$i
 lea eax, [rdi + '1']
 mov [%$c], rax
 text_ &%$c, &%$i, 1100, 600 | CENTER, &c_faint
.name:
 mov r13d, 400
 lea r14, [c_dim]
 test r12d, r12d
 jz .text
 mov r13d, 600
 lea r14, [c_text]
.text:
 text_ &rsi + WIN.title, &%$t, 1200, r13, r14
 mf [%$t], [rbx], add, 7.0
 mf [%$t + 4], [rbx + 4], add, 30.0
 mf [%$t + 8], [rbx + 8], sub, 14.0
 mf [%$t + 12], [rbx + 12], sub, 37.0
 lf xmm1, 11.0
 lf xmm2, 48.0
 call_ window_shot, &%$t, rsi
 leave_
endproc

; --- choosing ---

; Takes down which windows there are, unless that has been done.
proc switcher_begin
 begin
 cmp dword [began], 0
 jne .out
 mov dword [began], 1
 mov dword [filter_n], 0
 mov word [filter], 0
 mov dword [switch_at], 0
 cmp dword [demo_on], 0
 jne .listed
 call list_wins
.listed:
 mov ecx, [wins_n]
 mov [all_n], ecx
 mov [switch_n], ecx
 lea rsi, [wins]
 lea rdi, [switch_all]
 lea rdx, [switch_]
.next:
 dec ecx
 js .out
 mov rax, [rsi + WIN.hwnd]
 mov [rdi], rax
 mov [rdx], rax
 add rsi, WIN_size
 add rdi, 8
 add rdx, 8
 jmp .next
.out:
 leave_
endproc
; It has not come from the keys: the window before this one is chosen, as after one Alt+Tab.
proc switcher_open
 begin
 cmp dword [began], 0
 jne .out
 call switcher_begin
 call_ switcher_choose, 0
.out:
 leave_
endproc
proc switcher_close
 begin
 cmp dword [began], 0       ; ended already; the next Alt+Tab may have begun in the meantime
 je .out
 call switcher_end
.out:
 leave_
endproc
; Over: nothing is chosen any more.
proc switcher_end
 begin
 mov dword [switching], 0
 call switcher_forget
 leave_
endproc
switcher_forget:
 mov dword [began], 0
 mov dword [all_n], 0
 mov dword [switch_n], 0
 mov dword [switch_at], 0
 mov dword [filter_n], 0
 mov word [filter], 0
 ret

; The next one, or with ecx 1 the one before → eax: what to do
proc switcher_choose
 begin
 mov ebx, [switch_n]
 test ebx, ebx
 jz .out                    ; eax: whatever, nothing changes
 mov eax, [switch_at]
 inc eax
 test ecx, ecx
 jz .on
 lea eax, [rax + rbx - 2]
.on:
 xor edx, edx
 div ebx
 mov [switch_at], edx
.out:
 mov eax, PAINT
 leave_
endproc
; Goes to the chosen window → eax: SHUT
proc switcher_done
 local %$i, INPUT_size
 begin
 xor ebx, ebx
 mov eax, [switch_at]
 cmp eax, [switch_n]
 jae .ended
 lea rcx, [switch_]
 mov rbx, [rcx + rax * 8]
.ended:
 call switcher_forget
 test rbx, rbx
 jz .out
 cmp dword [demo_on], 0
 jne .out
 ; Windows lets whoever sent the last input bring a window forward. This input does nothing.
 lea rdi, [%$i]
 xor eax, eax
 mov ecx, INPUT_size / 8
 rep stosq
 inv SendInput, 1, &%$i, INPUT_size
 call_ to_front, rbx
.out:
 mov eax, SHUT
 leave_
endproc
; The pointer is on window rcx: that chooses it → eax: PAINT when it was another one
proc switcher_point
 begin
 xor eax, eax
 lea rdx, [switch_]
.next:
 cmp eax, [switch_n]
 jae .no
 cmp [rdx + rax * 8], rcx
 je .this
 inc eax
 jmp .next
.this:
 cmp eax, [switch_at]
 je .no
 mov [switch_at], eax
 mov eax, PAINT
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Takes window rbx out of the list rcx, whose length is at rdx
proc switcher_drop
 begin
 mov rsi, rcx
 mov rdi, rcx
 mov ecx, [rdx]
.next:
 dec ecx
 js .out
 lodsq
 cmp rax, rbx
 je .this
 stosq
 jmp .next
.this:
 dec dword [rdx]
 jmp .next
.out:
 leave_
endproc
; Keeps the windows whose app or title matches what was typed → eax: LAY
proc switcher_match
 begin
 mov dword [switch_n], 0
 mov dword [switch_at], 0
 lea rcx, [filter]
.blank:
 cmp word [rcx], ' '
 jne .typed
 add rcx, 2
 jmp .blank
.typed:
 movzx r12d, word [rcx]     ; 0: only spaces, which match everything
 xor esi, esi
.next:
 cmp esi, [all_n]
 jae .out
 lea rcx, [switch_all]
 mov rdi, [rcx + rsi * 8]
 inc esi
 call_ window_of, rdi
 test rax, rax
 jz .next
 mov rbx, rax
 test r12d, r12d
 jz .good
 mov r13, NO_MATCH
 mov rax, [rbx + WIN.rec]
 call_ score, &filter, [rax + REC.name]
 cmp rax, r13
 jne .good
 call_ score, &filter, &rbx + WIN.title
 cmp rax, r13
 je .next
.good:
 mov eax, [switch_n]
 inc dword [switch_n]
 lea rcx, [switch_]
 mov [rcx + rax * 8], rdi
 jmp .next
.out:
 mov eax, LAY
 leave_
endproc
; Virtual key ecx, pressed while the switcher is at work → eax: what to do
proc switcher_key
 begin
 mov ebx, ecx
 mov esi, [switch_at]
%macro key_ 2
 cmp ebx, %1
 je %2
%endmacro
 key_ VK_ESCAPE, .escape
 key_ VK_LEFT, .left
 key_ VK_RIGHT, .right
 key_ VK_UP, .up
 key_ VK_DOWN, .down
 key_ VK_RETURN, .enter
 key_ VK_DELETE, .delete
 key_ VK_BACK, .back
 ; A number goes to its window at once, unless something is being typed.
 cmp dword [filter_n], 0
 jne .letter
 lea eax, [rbx - '1']
 cmp eax, 8
 ja .letter
 cmp eax, [switch_n]
 jae .no
 mov [switch_at], eax
.enter:
 mov dword [switching], 0
 call switcher_done
 jmp .out
.letter:
 inv MapVirtualKeyW, rbx, MAPVK_VK_TO_CHAR
 movzx ebx, ax
 test ebx, ebx
 jz .no
 cmp ebx, ' '
 je .add
 inv IsCharAlphaNumericW, rbx
 test eax, eax
 jz .no
.add:
 mov eax, [filter_n]
 cmp eax, MOST_FILTER
 jae .no
 inv CharLowerW, rbx        ; one letter instead of an address
 mov edx, [filter_n]
 lea rcx, [filter]
 mov [rcx + rdx * 2], ax
 mov word [rcx + rdx * 2 + 2], 0
 inc dword [filter_n]
 jmp .match
.back:
 mov eax, [filter_n]
 test eax, eax
 jz .no
 dec eax
 mov [filter_n], eax
 lea rcx, [filter]
 mov word [rcx + rax * 2], 0
.match:
 call switcher_match
 jmp .out
.escape:
 call switcher_end
 mov eax, SHUT
 jmp .out
.left:
 call_ switcher_choose, 1
 jmp .out
.right:
 call_ switcher_choose, 0
 jmp .out
.up:
 mov eax, esi
 sub eax, [cols]
 js .no
 jmp .there
.down:
 ; The last row may be short: then its last one is the nearest.
 mov ecx, [cols]
 test ecx, ecx
 jz .no                     ; not drawn yet
 mov eax, esi
 xor edx, edx
 div ecx
 mov edi, eax
 mov eax, [switch_n]
 dec eax
 js .no
 mov r12d, eax
 xor edx, edx
 div ecx
 cmp edi, eax
 jae .no
 lea eax, [rsi + rcx]
 cmp eax, r12d
 cmova eax, r12d
.there:
 mov [switch_at], eax
 mov eax, PAINT
 jmp .out
.delete:
 cmp esi, [switch_n]
 jae .no
 lea rcx, [switch_]
 mov rbx, [rcx + rsi * 8]
 call_ window_close, rbx
 call_ switcher_drop, &switch_, &switch_n
 call_ switcher_drop, &switch_all, &all_n
 mov eax, [switch_n]
 cmp eax, 1
 adc eax, -1                ; the last one there is, or 0
 cmp esi, eax
 cmova esi, eax
 mov [switch_at], esi
 mov eax, LAY
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc

; What the hook says about the switcher: message ecx, its number edx → eax: NOTHING, PAINT, LAY, SHUT or BEGUN, about
; panel_switcher. LAY also while it is not open yet: something was typed, so it is time to open it.
proc switcher_message
 begin
 mov esi, edx
 cmp ecx, M_SWITCH
 je .switch
 cmp ecx, M_SWITCH_KEY
 je .key
 cmp ecx, M_SWITCH_DONE
 je .done
.no:
 xor eax, eax
 jmp .out
.switch:
 mov ebx, [began]
 call switcher_begin
 call_ switcher_choose, rsi
 test ebx, ebx
 jnz .out
 mov eax, BEGUN
 jmp .out
.key:
 cmp dword [began], 0       ; ended with Esc, and Alt is still down
 je .no
 call_ switcher_key, rsi
 jmp .out
.done:
 cmp dword [began], 0
 je .no
 call switcher_done
.out:
 leave_
endproc

; Keys that come to the panel itself, when the keyboard is ours and no hook is at work
proc switcher_act
 begin
 cmp ecx, A_KEY
 jne .no
 mov ebx, edx
 cmp ebx, VK_TAB
 jne .key
 inv GetKeyState, VK_SHIFT
 movzx ecx, ax
 shr ecx, 15
 call switcher_choose
 jmp .out
.key:
 call_ switcher_key, rbx
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc

; --- the made-up day ---

proc windows_demo
 begin
 lea rsi, [.titles]
 lea rdi, [wins]
 mov ebx, 7
.next:
 movzx eax, word [rsi]
 mov [rdi + WIN.hwnd], rax
 movzx eax, word [rsi + 2]
 imul eax, REC_size
 add rax, [apps]
 mov [rdi + WIN.rec], rax
 call_ wcopy, &rdi + WIN.title, &rsi + 4
 add rsi, 4 + 24 * 2
 add rdi, WIN_size
 dec ebx
 jnz .next
 mov dword [wins_n], 7
 lea rax, [tasks + 6 * TASK_size]
 mov [windows_for], rax
 leave_
[section .rdata]
align 2
; Number of the window, of its app, title
%macro made_ 3
%%at: dw %1, %2, __utf16__(%3), 0
 times 4 + 24 * 2 - ($ - %%at) db 0
%endmacro
.titles:
 made_ 1, 0, "Pictures"
 made_ 21, 2, "Calculator"
 made_ 41, 4, "cargo build"
 made_ 42, 4, "~/projects"
 made_ 61, 6, "Packing list"
 made_ 62, 6, "Recipes"
 made_ 63, 6, "Ideas for the garden"
__?SECT?__
endproc
proc switcher_demo
 begin
 call windows_demo
 call switcher_begin
 mov dword [switch_at], 1
 leave_
endproc
