; The shell on the screen: the bar at the lower edge, Start above it, and what mouse and keyboard do
; to them. A trial: it leaves the Windows taskbar and all keys of Windows alone.
;
; What can be seen is made of pages. Each is one painted layer with a light under the pointer below
; it: one on each island, two on Start (the part that stays, and the part that scrolls), and those of
; open.asm and menu.asm.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "glass.inc"
%define LIVE_OWN
%include "panel.inc"
%include "live.inc"
%include "keys.inc"
extern taskbar_restore, taskbar_wanted, taskbar_news, taskbar_cover, taskbar_again, guard_start, feeds_again, screen_visible, panel_welcome, bar_carry, bar_keep, look_begin, look_news, size_factor, bar_look, cfg_is, cfg_int, screen_tick, net_refresh, keyless, panel_rests, modules_news, modules_end, modules_away, switcher_message, switcher_point, switching, panel_switcher, panel_clips, sound_step, sound_mute
extern cfg_load, bar_config, island_on, bar_order, bar_n, grown
extern panel_furnish, panel_on, panel_isle, panel_open, panel_close, panel_gone, panel_act, panel_answer, panel_news, panel_wheel, panel_scrolled, panel_key, sliding, slide_begin, slide_move, slide_end, field_char
extern menu_furnish, menu_on, menu_open, menu_close, menu_gone, menu_pick, tip_off, tip_soon, tip_now, soft, bar_menu, start_menu, task_fresh
extern modules_begin, modules_tick
extern paint_trim, base_init, pool_mark, pool_drain, wsame, wlen, wcopy
extern glass_init, attach, container, add_top, place_at, size_to, show, clip_edges, layer_new, layer_paint, fade_to, go_to
extern glass_carry, to_top, to_above, row_begin, row_move, row_drop, row_end, row_n, row_held
extern glass_new, glass_style, glass_move, glass_light, glass_shine
extern island, island_height, bar_layout, island_x, island_w, start_size, start_draw, start_body, body_r, body_h, ring_r, caret, view
extern sys_look, who, colours, arrange, click_task, to_front, open, find, apps_begin, icon_px, told, known_n, p_stroke, alpha

section .bss
global carrying, bar_root, pill_root, whole, stale, ring_w, laid, start_seen, screen, input_w, pages, glasses, k, sw, sh, mouse_x, mouse_y, hot_page, hot_spot, start_on, root, show_w
alignb 16
pages: resb PAGE_size * PAGES
glasses: resb GLASS_size * GLASSES
start_r: resd 4
hot_r: resd 4
isle_off: resd ISLANDS     ; 1: a panel has taken its place
isle_seen: resd ISLANDS
ring: resb LAYER_size
bar_caret: resb LAYER_size
ring_at: resb ANIM_size
scroll_at: resb ANIM_size
screen: resd 4              ; the overlay on the desktop: left, top, right, bottom, in pixels
whole: resd 4               ; the monitor
show_w: resq 1
input_w: resq 1
root: resq 1
well: resq 1                ; what the scrolling part is seen through
k: resd 1                   ; pixels in a unit
dpi: resd 1                 ; pixels in a unit of Windows
down_y: resb ANIM_size
pill_y: resb ANIM_size
pill_root: resq 1           ; the pill has its own: it comes out when there is something to tell
pill_off: resd 1
explorer_new: resd 1        ; what Explorer says when it has started again
bar_root: resq 1            ; the islands, which can go over the edge together
islands_off: resd 1
sw: resd 1                  ; the overlay in units
sh: resd 1
mouse_x: resd 1
mouse_y: resd 1
mouse_in: resd 1
moving: resd 1              ; the pointer itself has moved, and not what is under it
hot_page: resd 1
hot_spot: resd 1            ; -1 for none
down_page: resd 1
down_spot: resd 1
down_x: resd 1
pressed: resd 1             ; the button is held on an island that has not been dragged yet
down_app: resq 1            ; the app the button went down on (REC), or 0
hold: resd 1                ; from the left edge of the held island to the pointer
held_x: resd 1              ; where that edge is
carrying: resd 1            ; the island that is being dragged, counted from 1
glow_w: resd 1
glow_h: resd 1
glow_c: resd 1
start_on: resd 1
start_seen: resd 1          ; also while it goes away
blink: resd 1
ready: resd 1               ; the apps are known
laid: resd 1                ; the bar has been put somewhere before
hidden: resd 1              ; something fills the whole screen
drawing: resd 1
pending: resd 1
scroll: resd 1
stale: resd 1               ; the scrolling part has to be painted again
ring_w: resd 1

ALL_BUT_APPS equ ((1 << ISLANDS) - 1) & ~(1 << I_APPS)
section .rdata
align 4
; GUID_CONSOLE_DISPLAY_STATE
console_state: dd 0x6fe69556
 dw 0x704a, 0x47a0
 db 0x8f, 0x24, 0xc2, 0x8d, 0x93, 0x6f, 0xda, 0x47

section .text
; Rectangle rcx in units → rdx in whole pixels
proc in_pixels
 begin
 movups xmm0, [rcx]
 movss xmm1, [k]
 shufps xmm1, xmm1, 0
 mulps xmm0, xmm1
 roundps xmm0, xmm0, 0
 movups [rdx], xmm0
 leave_
endproc

; Where the first screen is, and which part of it is ours
proc screen_find
 local %$i, 48
 local %$x
 local %$mark
 begin
 inv MonitorFromPoint, 0, 1
 mov rbx, rax
 mov dword [%$i], 40
 inv GetMonitorInfoW, rbx, &%$i
 movups xmm0, [%$i + 4]
 movups [whole], xmm0
 movups xmm0, [%$i + 20]
 movups [screen], xmm0
 call taskbar_wanted
 test eax, eax
 jz .edge
 movups xmm0, [whole]       ; what the taskbar had is ours
 movups [screen], xmm0
.edge:
 mov dword [%$x], 96
 inv GetDpiForMonitor, rbx, 0, &%$x, &%$mark
 cvtsi2ss xmm0, dword [%$x]
 mfop xmm0, div, 96.0
 movss [dpi], xmm0
 movss [k], xmm0
 ; The Smooth that is installed keeps its place at the edge; this one goes above it.
 lw rcx, "SmoothShellHost"
 inv FindWindowW, rcx, 0
 test rax, rax
 jz .alone
 mf xmm0, [k], mul, 62.0
 cvtss2si eax, xmm0
 sub [screen + 12], eax
.alone:
 leave_
endproc
; The same again: something about the screens or the taskbar is new → eax: 1 when that made a difference
proc screen_again
 local %$was, 32
 begin
 movups xmm0, [screen]
 movups [%$was], xmm0
 mov eax, [dpi]
 mov [%$was + 16], eax
 call screen_find
 movups xmm0, [screen]
 movups xmm1, [%$was]
 pcmpeqd xmm0, xmm1
 movmskps ecx, xmm0
 xor eax, eax
 mov edx, [dpi]
 cmp edx, [%$was + 16]
 jne .new
 cmp ecx, 15
 je .out
.new:
 mov esi, [screen]
 mov edi, [screen + 4]
 mov r12d, [screen + 8]
 sub r12d, esi
 mov r13d, [screen + 12]
 sub r13d, edi
 inv SetWindowPos, [show_w], 0, rsi, rdi, r12, r13, 0x14
 inv SetWindowPos, [input_w], 0, rsi, rdi, r12, r13, 0x14
 call_ look_news, 1
 mov eax, 1
.out:
 leave_
endproc
; How large a unit is, and how large the overlay is in units
proc sizes_now
 begin
 call size_factor
 mulss xmm0, [dpi]
 movss [k], xmm0
 mov eax, [screen + 8]
 sub eax, [screen]
 cvtsi2ss xmm0, eax
 divss xmm0, [k]
 movss [sw], xmm0
 mov eax, [screen + 12]
 sub eax, [screen + 4]
 cvtsi2ss xmm0, eax
 divss xmm0, [k]
 movss [sh], xmm0
 leave_
endproc
; The pill alone goes over the edge (ecx 1) or comes back.
proc pill_down
 begin
 cmp ecx, [pill_off]
 je .out
 mov [pill_off], ecx
 lea r9, [sp_panel]
 xorps xmm3, xmm3
 test ecx, ecx
 jz .go
 lea r9, [sp_retreat]
 mf xmm3, [k], mul, 92.0
.go:
 lw rdx, "Offset.Y"
 call_ go_to, [pill_root], _, &pill_y, _
 call clickable
.out:
 leave_
endproc
; The islands go over the edge (ecx 1) or come back.
proc islands_down
 begin
 mov [islands_off], ecx
 lea r9, [sp_panel]
 xorps xmm3, xmm3
 test ecx, ecx
 jz .go
 lea r9, [sp_retreat]
 mf xmm3, [k], mul, 76.0
.go:
 lw rdx, "Offset.Y"
 call_ go_to, [bar_root], _, &down_y, _
 call clickable
 leave_
endproc

; --- painting ---

proc draw_island
 begin
 mov ecx, [drawing]
 call_ island, _, 1
 leave_
endproc
proc draw_glow
 begin
 extern p_area
 movss xmm1, [glow_c]
 call_ p_fill, &p_area, _, &c_glow
 leave_
extern p_fill
endproc
proc draw_ring
 begin
 lf xmm1, 14.0
 call_ p_fill, &p_area, _, &c_glow
 lea rcx, [c_accent]
 lf xmm1, 0.8
 call alpha
 mov r9, rax
 lf xmm1, 14.0
 lf xmm2, 1.4
 call_ p_stroke, &p_area
 leave_
endproc
proc draw_caret
 begin
 lf xmm1, 0.8
 call_ p_fill, &p_area, _, &c_accent
 leave_
endproc

; Makes page ecx inside container rdx, painted by r8.
proc page_new
 begin
 mov rdi, rdx
 mov rsi, r8
 page_ rbx, ecx
 mov [rbx + PAGE.draw], rsi
 mov [rbx + PAGE.host], rdi
 call_ layer_new, &rbx + PAGE.glow
 call_ layer_new, &rbx + PAGE.ink
 call_ add_top, rdi, [rbx + PAGE.glow + LAYER.visual]
 call_ add_top, rdi, [rbx + PAGE.ink + LAYER.visual]
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [rbx + PAGE.glow + LAYER.visual], _, _, 0
 leave_
endproc
; Paints page ecx and finds out what can be clicked on it.
proc page_paint
 begin
 mov [drawing], ecx
 page_ rbx, ecx
 mov dword [rbx + PAGE.view + VIEW.n], 0
 lea rax, [rbx + PAGE.view]
 mov [view], rax
 movss xmm1, [rbx + PAGE.r + 8]
 movss xmm2, [rbx + PAGE.r + 12]
 cmp dword [drawing], P_BODY
 je .long
 cmp dword [drawing], P_PBODY
 jne .size
.long:
 ; All of it, not only what is seen; a surface can only be so tall.
 lf xmm2, 16000.0
 divss xmm2, [k]
 minss xmm2, [body_h]
.size:
 call_ layer_paint, &rbx + PAGE.ink, _, _, [rbx + PAGE.draw]
 mov qword [view], 0
 leave_
endproc

; --- the bar ---

; Puts the islands where they belong; bit n of ecx: island n looks different
proc bar_lay
 local %$r, 16
 local %$px, 16
 local %$moved
 begin
 mov r12d, ecx
 mov dword [%$moved], 0
 movss xmm1, [sw]
 call bar_layout
 mov eax, [carrying]
 dec eax
 js .all_at_home
 lea rcx, [island_x]        ; the held one is where the pointer is
 mov edx, [held_x]
 mov [rcx + rax * 4], edx
.all_at_home:
 xor esi, esi
.next:
 page_ rdi, esi
 lea rax, [island_on]
 cmp dword [rax + rsi * 4], 0
 jne .wanted
 ; No room, or not wanted
 cmp dword [rdi + PAGE.r + 8], 0
 je .on
 mov qword [rdi + PAGE.r + 8], 0
 mov dword [rdi + PAGE.view + VIEW.n], 0
 mov dword [%$moved], 1
 mov ecx, esi
 call isle_look
 jmp .on
.wanted:
 lea rax, [island_x]
 mov eax, [rax + rsi * 4]
 mov [%$r], eax
 lea rax, [island_w]
 mov eax, [rax + rsi * 4]
 mov [%$r + 8], eax
 mov ecx, esi
 call island_height
 movss [%$r + 12], xmm0
 mfop xmm0, mul, 0.5
 mf xmm1, [sh], sub, 31.0
 subss xmm1, xmm0
 mf xmm0, [sh], sub, 8.0, sub, [%$r + 12]
 minss xmm1, xmm0           ; a tall one grows upwards
 lea eax, [rsi + 1]
 cmp eax, [carrying]
 jne .low
 mfop xmm1, sub, 3.0
.low:
 movss [%$r + 4], xmm1
 movups xmm0, [%$r]
 movups xmm1, [rdi + PAGE.r]
 pcmpeqd xmm1, xmm0
 movmskps eax, xmm1
 cmp eax, 15
 je .there
 mov ecx, [%$r + 8]
 cmp ecx, [rdi + PAGE.r + 8]
 je .width
 bts r12d, esi
.width:
 movups [rdi + PAGE.r], xmm0
 mov dword [%$moved], 1
 call_ in_pixels, &%$r, &%$px
 mf xmm2, [%$r + 12], mul, 0.5, min, 24.0
 mulss xmm2, [k]
 xor r9d, r9d
 cmp dword [laid], 0
 je .move
 lea rax, [isle_seen]
 cmp dword [rax + rsi * 4], 0
 je .move                   ; it was not there: no flying in
 lea r9, [sp_follow]
 cmp dword [grown], 0
 jl .move
 lea r9, [sp_panel]
.move:
 imul ecx, esi, GLASS_size
 lea rax, [glasses]
 add rcx, rax
 lea eax, [rsi + 1]
 cmp eax, [carrying]
 je .held
 call_ glass_move, _, &%$px
 jmp .moved
.held:
 call_ glass_carry, _, &%$px
.moved:
 mov ecx, esi
 call isle_look
.there:
 bt r12d, esi
 jnc .on
 mov ecx, esi
 call page_paint
.on:
 inc esi
 cmp esi, ISLANDS
 jb .next
 mov dword [laid], 1
 cmp dword [%$moved], 0
 je .out
 cmp dword [carrying], 0
 jne .out                   ; the mouse is ours anyway
 call clickable
.out:
 call hover
 leave_
endproc

; Island ecx is seen when there is room for it and no panel in its place.
proc isle_look
 begin
 mov esi, ecx
 lea rax, [island_on]
 mov edi, [rax + rsi * 4]
 lea rax, [isle_off]
 cmp dword [rax + rsi * 4], 0
 je .set
 xor edi, edi
.set:
 lea rax, [isle_seen]
 cmp [rax + rsi * 4], edi
 je .out
 mov [rax + rsi * 4], edi
 imul ecx, esi, GLASS_size
 lea rax, [glasses]
 call_ show, [rax + rcx + GLASS.root], rdi
.out:
 leave_
endproc
; Island ecx comes back (edx 1) or makes room for its panel (0).
proc isle_show
 begin
 lea rax, [isle_off]
 xor edx, 1
 mov [rax + rcx * 4], edx
 call isle_look
 leave_
endproc

; The windows take clicks only where something is.
proc clickable
 local %$region
 local %$px, 16
 begin
 inv CreateRectRgn, 0, 0, 0, 0
 mov [%$region], rax
 xor esi, esi
.next:
 page_ rcx, esi
 add rcx, PAGE.r
 xorps xmm0, xmm0
 comiss xmm0, [rcx + 8]
 jae .on
 cmp esi, P_BODY
 je .on
 cmp esi, P_PBODY
 je .on
 lf xmm3, 23.0
 cmp esi, P_START
 jb .island
 lf xmm3, 28.0
 ja .open
 cmp dword [start_on], 0
 je .on
 jmp .one
.island:
 mov eax, [islands_off]
 cmp esi, I_PILL
 cmove eax, [pill_off]
 test eax, eax
 je .one
 jmp .on
.open:
 lf xmm3, 18.0
 cmp esi, P_MENU
 je .one
 lf xmm3, 24.0
.one:
 mulss xmm3, [k]
 addss xmm3, xmm3
 cvtss2si r14d, xmm3
 call_ in_pixels, _, &%$px
 movups xmm0, [%$px]
 cvtps2dq xmm0, xmm0
 movd ebx, xmm0
 pextrd r12d, xmm0, 1
 pextrd edi, xmm0, 2
 pextrd r13d, xmm0, 3
 lea edi, [rdi + rbx + 1]
 lea r13d, [r13 + r12 + 1]
 inv CreateRoundRectRgn, rbx, r12, rdi, r13, r14, r14
 mov rbx, rax
 inv CombineRgn, [%$region], [%$region], rbx, 2
 inv DeleteObject, rbx
.on:
 inc esi
 cmp esi, P_MENU
 jbe .next
.set:
 inv SetWindowRgn, [input_w], [%$region], 0
 leave_
endproc

; --- Start ---

; Where Start goes, for what it shows; r9: the spring that takes it there
proc start_lay
 local %$px, 16
 begin
 mov r12, r9
 mf xmm1, [pages + I_APPS * PAGE_size + PAGE.r + 4], add, 2.0
 movss xmm2, [sw]
 call_ start_size, &start_r + 8
 movups xmm0, [start_r]
 roundps xmm0, xmm0, 1
 movups [start_r], xmm0
 ; Its middle above the button it comes from, but all of it on the screen
 mf xmm0, [pages + I_APPS * PAGE_size + PAGE.r], add, 25.0
 mf xmm1, [start_r + 8], mul, 0.5
 subss xmm0, xmm1
 mf xmm1, [sw], sub, 12.0, sub, [start_r + 8]
 minss xmm0, xmm1
 mfop xmm0, max, 12.0
 roundss xmm0, xmm0, 1
 movss [start_r], xmm0
 mf [start_r + 4], [pages + I_APPS * PAGE_size + PAGE.r + 4], sub, 10.0, sub, [start_r + 12]
 copy_ pages + P_START * PAGE_size + PAGE.r, start_r
 call_ in_pixels, &start_r, &%$px
 lf xmm2, 28.0
 mulss xmm2, [k]
 call_ glass_move, &START_G, &%$px, _, r12
 movss xmm1, [%$px]
 movss xmm2, [%$px + 4]
 call_ place_at, [pages + P_START * PAGE_size + PAGE.host]
 leave_
endproc
; Paints Start: the part that stays, and the one that scrolls when it is out of date.
proc start_paint
 local %$px, 16
 begin
 call_ page_paint, P_START
 lea rbx, [pages + P_BODY * PAGE_size]
 xorps xmm0, xmm0
 comiss xmm0, [body_r + 8]
 jae .found
 mf [rbx + PAGE.r], [body_r], add, [start_r]
 mf [rbx + PAGE.r + 4], [body_r + 4], add, [start_r + 4]
 mov rax, [body_r + 8]
 mov [rbx + PAGE.r + 8], rax
 call_ in_pixels, &body_r, &%$px
 movss xmm1, [%$px]
 movss xmm2, [%$px + 4]
 call_ place_at, [well]
 movss xmm1, [%$px + 8]
 movss xmm2, [%$px + 12]
 call_ size_to, [well]
 cmp dword [stale], 0
 je .shown
 mov dword [stale], 0
 call_ page_paint, P_BODY
.shown:
 call_ show, [well], 1
 call_ show, [ring + LAYER.visual], 0
 jmp .caret
.found:
 mov qword [rbx + PAGE.r + 8], 0
 call_ show, [well], 0
 xorps xmm0, xmm0
 xor edx, edx
 comiss xmm0, [ring_r + 8]
 jae .ring
 ; The frame around the chosen one glides from line to line.
 mov eax, [ring_r + 8]
 cmp eax, [ring_w]
 je .same
 mov [ring_w], eax
 movss xmm1, [ring_r + 8]
 movss xmm2, [ring_r + 12]
 call_ layer_paint, &ring, _, _, &draw_ring
.same:
 mf xmm2, [ring_r], mul, [k]
 roundss xmm2, xmm2, 0
 lw rdx, "Offset.X"
 call_ fade_to, [ring + LAYER.visual], _, _, 0
 mf xmm3, [ring_r + 4], mul, [k]
 roundss xmm3, xmm3, 0
 lw rdx, "Offset.Y"
 call_ go_to, [ring + LAYER.visual], _, &ring_at, &sp_follow
 mov edx, 1
.ring:
 call_ show, [ring + LAYER.visual], rdx
.caret:
 call_ in_pixels, &caret, &%$px
 movss xmm1, [%$px]
 movss xmm2, [%$px + 4]
 call_ place_at, [bar_caret + LAYER.visual]
 mov dword [blink], 1
 call_ show, [bar_caret + LAYER.visual], 1
 inv SetTimer, [input_w], T_CARET, 530, 0
 leave_
endproc
; Scrolls to `scroll`, on spring rcx.
proc scroll_to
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
 lw rdx, "Offset.Y"
 call_ go_to, [pages + P_BODY * PAGE_size + PAGE.host], _, &scroll_at, rsi
 leave_
endproc

; After every change of what is typed
proc typed_now
 begin
 call_ wlen, &typed
 mov [typed_n], eax
 call find
 mov dword [scroll], 0
 call_ scroll_to, 0
 lea r9, [sp_follow]
 call start_lay
 call start_paint
 call clickable
 call hover
 leave_
endproc

proc start_open
 local %$px, 16
 begin
 cmp dword [start_on], 0
 jne .out
 call panel_close
 call menu_close
 call tip_off
 mov dword [start_on], 1
 mov dword [start_seen], 1
 mov dword [power_open], 0
 mov dword [typed], 0
 mov dword [typed_n], 0
 mov dword [caret_at], 0
 mov dword [hits_n], 0
 mov dword [scroll], 0
 mov dword [ring_w], 0
 inv KillTimer, [input_w], T_HIDE
 ; It grows out of the island its button is on.
 lea rbx, [START_G]
 call_ in_pixels, &pages + I_APPS * PAGE_size + PAGE.r, &%$px
 mf xmm2, [%$px + 12], mul, 0.5
 call_ glass_move, rbx, &%$px, _, 0
 lea r9, [sp_panel]
 call start_lay
 call start_paint
 call_ scroll_to, 0
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [rbx + GLASS.root], _, _, 0
 call_ show, [rbx + GLASS.root], 1
 lw rdx, "Opacity"
 lf xmm2, 1.0
 call_ fade_to, [rbx + GLASS.root], _, _, 160
 call clickable
 inv SetForegroundWindow, [input_w]
 inv SetFocus, [input_w]
 call hover
.out:
 leave_
endproc
proc start_close
 local %$px, 16
 begin
 cmp dword [start_on], 0
 je .out
 mov dword [start_on], 0
 inv KillTimer, [input_w], T_CARET
 lea rbx, [START_G]
 call_ in_pixels, &pages + I_APPS * PAGE_size + PAGE.r, &%$px
 mf xmm2, [%$px + 12], mul, 0.5
 call_ glass_move, rbx, &%$px, _, &sp_retreat
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [rbx + GLASS.root], _, _, 180
 call clickable
 call hover
 inv SetTimer, [input_w], T_HIDE, 260, 0
.out:
 leave_
endproc

; --- the pointer ---

; What is at xmm0, xmm1 on page ecx → eax: its number, or -1
proc spot_at
 begin
 page_ rbx, ecx
 mov eax, [rbx + PAGE.view + VIEW.n]
.next:
 dec eax
 js .out                    ; the last one lies on top
 imul ecx, eax, SPOT_size
 add rcx, [rbx + PAGE.view + VIEW.items]
 movss xmm2, [rcx + SPOT.r]
 comiss xmm0, xmm2
 jb .next
 addss xmm2, [rcx + SPOT.r + 8]
 comiss xmm0, xmm2
 jae .next
 movss xmm2, [rcx + SPOT.r + 4]
 comiss xmm1, xmm2
 jb .next
 addss xmm2, [rcx + SPOT.r + 12]
 comiss xmm1, xmm2
 jae .next
.out:
 leave_
endproc
; Is the pointer on page ecx? → eax; xmm0, xmm1: where on it
proc on_page
 begin
 page_ rbx, ecx
 xor eax, eax
 movss xmm0, [mouse_x]
 subss xmm0, [rbx + PAGE.r]
 movss xmm1, [mouse_y]
 subss xmm1, [rbx + PAGE.r + 4]
 xorps xmm2, xmm2
 comiss xmm0, xmm2
 jb .out
 comiss xmm1, xmm2
 jb .out
 comiss xmm0, [rbx + PAGE.r + 8]
 jae .out
 comiss xmm1, [rbx + PAGE.r + 12]
 jae .out
 mov eax, 1
.out:
 leave_
endproc
; Page ecx has been painted again. What the pointer was on may not be there any more.
proc cold
 begin
 cmp ecx, [hot_page]
 jne .out
 page_ rbx, ecx
 mov eax, [hot_spot]
 test eax, eax
 js .out
 cmp eax, [rbx + PAGE.view + VIEW.n]
 jae .gone
 imul eax, eax, SPOT_size
 add rax, [rbx + PAGE.view + VIEW.items]
 movups xmm0, [rax + SPOT.r]
 movups xmm1, [hot_r]
 pcmpeqd xmm0, xmm1
 movmskps eax, xmm0
 cmp eax, 15
 je .out
.gone:
 mov dword [hot_page], -1
 mov dword [hot_spot], -1
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [rbx + PAGE.glow + LAYER.visual], _, _, 60
.out:
 leave_
endproc
; Looks again at what the pointer is on.
proc hover
 local %$r, 16
 local %$x
 local %$y
 begin
 mov esi, -1                ; page
 mov edi, -1                ; spot
 ; Whatever is being dragged keeps shining, and nothing else does.
 mov eax, [carrying]
 dec eax
 cmovns esi, eax
 jns .found
 cmp dword [row_held], 0
 je .not_held
 mov esi, I_APPS
 jmp .found
.not_held:
 cmp dword [mouse_in], 0
 je .found
 ; A menu is alone: whatever is outside of it only closes it.
 cmp dword [menu_on], 0
 je .no_menu
 call_ on_page, P_MENU
 test eax, eax
 jz .found
 mov esi, P_MENU
 jmp .spot
.no_menu:
 cmp qword [panel_on], 0
 je .no_panel
 call_ on_page, P_PBODY
 test eax, eax
 jz .fixed
 mov esi, P_PBODY
 movss [%$y], xmm1
 movss [%$x], xmm0
 call panel_scrolled
 movaps xmm1, xmm0
 addss xmm1, [%$y]
 movss xmm0, [%$x]
 jmp .spot
.fixed:
 call_ on_page, P_PANEL
 mov esi, P_PANEL
 test eax, eax
 jnz .spot
.no_panel:
 cmp dword [start_on], 0
 je .bar
 call_ on_page, P_BODY
 test eax, eax
 jz .still
 mov esi, P_BODY
 addss xmm1, [scroll]
 jmp .spot
.still:
 call_ on_page, P_START
 mov esi, P_START
 test eax, eax
 jnz .spot
.bar:
 xor esi, esi
.island:
 mov ecx, esi
 call on_page
 test eax, eax
 jnz .spot
 inc esi
 cmp esi, ISLANDS
 jb .island
 mov esi, -1
 jmp .found
.spot:
 mov ecx, esi
 call spot_at
 mov edi, eax
.found:
 ; The glass under it shines.
 xor r12d, r12d
.glass:
 imul ebx, r12d, GLASS_size
 lea rax, [glasses]
 add rbx, rax
 mov eax, -1
 test esi, esi
 js .which
 lea rax, [.glass_of]
 movzx eax, byte [rax + rsi]
.which:
 xor edx, edx
 cmp eax, r12d
 sete dl
 test edx, edx
 jz .shine
 mf xmm1, [mouse_x], mul, [k]
 mf xmm2, [mouse_y], mul, [k]
 call_ glass_light, rbx
 mov edx, 1
.shine:
 call_ glass_shine, rbx
 inc r12d
 cmp r12d, G_TIP
 jb .glass
 ; What does not light up is as good as nothing here.
 test edi, edi
 js .compare
 page_ rbx, esi
 imul r13d, edi, SPOT_size
 add r13, [rbx + PAGE.view + VIEW.items]
.compare:
 cmp esi, [hot_page]
 jne .other
 cmp edi, [hot_spot]
 je .out
.other:
 mov eax, [hot_page]
 cmp dword [hot_spot], 0
 mov [hot_page], esi
 mov [hot_spot], edi
 jl .new
 test eax, eax
 js .new
 page_ rcx, eax
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [rcx + PAGE.glow + LAYER.visual], _, _, 140
.new:
 xor ecx, ecx
 test edi, edi
 js .about
 copy_ hot_r, r13 + SPOT.r
 mov rcx, r13
.about:
 mov edx, esi
 call tip_soon
 cmp esi, P_PANEL
 jne .not_window
 cmp dword [moving], 0
 je .not_window
 test edi, edi
 js .not_window
 cmp dword [r13 + SPOT.act], A_WINDOW
 jne .not_window
 lea rax, [panel_switcher]
 cmp [panel_on], rax
 jne .not_window
 call_ switcher_point, [r13 + SPOT.data]
 mov ecx, eax
 call panel_answer
 ; The spots may be others now.
 page_ rbx, esi
 imul r13d, edi, SPOT_size
 add r13, [rbx + PAGE.view + VIEW.items]
.not_window:
 test edi, edi
 js .out
 xorps xmm0, xmm0
 comiss xmm0, [r13 + SPOT.glow]
 ja .out
 mov eax, [r13 + SPOT.glow]
 mov [glow_c], eax
 movss xmm1, [r13 + SPOT.r + 8]
 movss xmm2, [r13 + SPOT.r + 12]
 call_ layer_paint, &rbx + PAGE.glow, _, _, &draw_glow
 call_ in_pixels, r13, &%$r
 movss xmm1, [%$r]
 movss xmm2, [%$r + 4]
 call_ place_at, [rbx + PAGE.glow + LAYER.visual]
 lw rdx, "Opacity"
 lf xmm2, 1.0
 call_ fade_to, [rbx + PAGE.glow + LAYER.visual], _, _, 90
.out:
 leave_
[section .rdata]
.glass_of:
%assign isle_nr 0
%rep ISLANDS
 db isle_nr
 %assign isle_nr isle_nr + 1
%endrep
 db G_START, G_START, G_PANEL, G_PANEL, G_MENU, G_TIP
__?SECT?__
endproc

; --- what clicks and keys do ---

; Act ecx with data rdx
proc act
 local %$b
 begin
 mov ebx, ecx
 mov rsi, rdx
 cmp ebx, A_HIT
 jne .plain
 cmp esi, [hits_n]
 jae .out
 imul eax, esi, HIT_size
 lea rcx, [hits]
 add rax, rcx
 mov ebx, [rax + HIT.act]
 mov rsi, [rax + HIT.data]
.plain:
%macro on_ 2
 cmp ebx, %1
 je %2
%endmacro
 cmp ebx, A_OWN
 jae .own
 on_ A_PANEL, .panel
 on_ A_MENU, .menu
 on_ A_FOCUS, .focus
 on_ A_CLOSE, .shut_panel
 on_ A_START, .start
 on_ A_LAUNCH, .launch
 on_ A_OPEN, .open
 on_ A_TASK, .task
 on_ A_WINDOW, .window
 on_ A_COPY, .copy
 on_ A_POWER, .power
 on_ A_BACK, .back
 on_ A_LOCK, .lock
 on_ A_SLEEP, .sleep
 on_ A_SIGN_OUT, .sign_out
 on_ A_RESTART, .restart
 on_ A_SHUT, .shut
 jmp .out
.own:
 mov ecx, ebx
 mov rdx, rsi
 call panel_act
 jmp .out
.panel:
 test rsi, rsi
 jz .out
 mov edx, [down_page]
 cmp edx, ISLANDS
 jb .isle
 mov edx, [panel_isle]
.isle:
 mov dword [soft], 0
 mov dword [keyless], 0
 call_ panel_open, rsi
 jmp .out
.menu:
 cmp dword [down_page], P_MENU
 je .pick
 call_ menu_open, rsi
 jmp .out
.pick:
 mov ecx, esi
 call menu_pick
 jmp .out
.focus:
 mov [field_on], rsi
 inv SetForegroundWindow, [input_w]
 inv SetFocus, [input_w]
 mov ecx, PAINT
 call panel_answer
 jmp .out
.shut_panel:
 call panel_close
 jmp .out
.start:
 cmp dword [start_on], 0
 jne .close
 call start_open
 jmp .out
.launch:
 mov rsi, [rsi + REC.id]
.open:
 test rsi, rsi
 jz .out
 call_ open, rsi
 jmp .close
.task:
 call_ click_task, rsi
 jmp .close
.window:
 call_ to_front, rsi
 jmp .close
.copy:
 call_ to_clipboard, rsi
 jmp .close
.power:
 mov dword [power_open], 1
 jmp .again
.back:
 mov dword [power_open], 0
.again:
 call start_paint
 mov dword [hot_page], -1
 mov dword [hot_spot], -1
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [pages + P_START * PAGE_size + PAGE.glow + LAYER.visual], _, _, 0
 call hover
 jmp .out
.lock:
 call start_close
 inv LockWorkStation
 jmp .out
.sleep:
 call start_close
 inv SetSuspendState, 0, 0, 0
 jmp .out
.sign_out:
 xor esi, esi
 jmp .leave
.restart:
 mov esi, 2
 jmp .leave
.shut:
 mov esi, 8 | 0x400000      ; off, and quick to start again
.leave:
 inv RtlAdjustPrivilege, 19, 1, 0, &%$b
 inv ExitWindowsEx, rsi, 0x80000000
.close:
 call start_close
 call panel_close
.out:
 leave_
endproc

proc to_clipboard
 begin
 mov rsi, rcx
 call wlen
 lea rdx, [rax * 2 + 2]
 inv GlobalAlloc, 2, rdx
 mov rbx, rax
 inv GlobalLock, rbx
 call_ wcopy, rax, rsi
 inv GlobalUnlock, rbx
 inv OpenClipboard, [input_w]
 test eax, eax
 jz .out
 inv EmptyClipboard
 inv SetClipboardData, 13, rbx
 inv CloseClipboard
.out:
 leave_
endproc

MOST_TYPED equ 250
; Puts character cx where the caret is.
proc insert
 begin
 mov ebx, ecx
 call_ wlen, &typed
 cmp eax, MOST_TYPED
 jae .out
 lea rdx, [typed]
 mov ecx, [caret_at]
.move:
 mov r8w, [rdx + rax * 2]
 mov [rdx + rax * 2 + 2], r8w
 cmp eax, ecx
 jbe .put
 dec eax
 jmp .move
.put:
 mov [rdx + rcx * 2], bx
 inc dword [caret_at]
.out:
 leave_
endproc
; Takes away the character at ecx.
proc remove
 begin
 lea rdx, [typed]
.next:
 mov ax, [rdx + rcx * 2]
 test ax, ax
 jz .out
 mov ax, [rdx + rcx * 2 + 2]
 mov [rdx + rcx * 2], ax
 inc ecx
 jmp .next
.out:
 leave_
endproc
proc on_char
 begin
 mov ebx, ecx
 call field_char
 test eax, eax
 jnz .out
 mov ecx, ebx
 cmp dword [start_on], 0
 je .out
 cmp ecx, 22                ; Ctrl+V
 je .paste
 cmp ecx, 127               ; Ctrl+Backspace
 je .clear
 cmp ecx, 8
 je .back
 cmp ecx, 32
 jb .out
 call insert
 jmp .typed
.clear:
 mov dword [typed], 0
 mov dword [caret_at], 0
 jmp .typed
.back:
 cmp dword [caret_at], 0
 je .out
 dec dword [caret_at]
 mov ecx, [caret_at]
 call remove
 jmp .typed
.paste:
 inv OpenClipboard, [input_w]
 test eax, eax
 jz .out
 inv GetClipboardData, 13
 test rax, rax
 jz .shut
 mov rdi, rax
 inv GlobalLock, rdi
 test rax, rax
 jz .shut
 mov rsi, rax
.letter:
 movzx ecx, word [rsi]
 cmp ecx, 32
 jb .pasted
 call insert
 add rsi, 2
 jmp .letter
.pasted:
 inv GlobalUnlock, rdi
.shut:
 inv CloseClipboard
.typed:
 call typed_now
.out:
 leave_
endproc
proc on_key
 begin
 mov ebx, ecx
 cmp dword [menu_on], 0
 je .no_menu
 call menu_close
 jmp .out
.no_menu:
 call panel_key
 test eax, eax
 jnz .out
 mov ecx, ebx
 cmp dword [start_on], 0
 je .out
 mov eax, [caret_at]
%macro key_ 2
 cmp ecx, %1
 je %2
%endmacro
 key_ 0x1B, .escape
 key_ 0x0D, .enter
 key_ 0x25, .left
 key_ 0x27, .right
 key_ 0x24, .home
 key_ 0x23, .end
 key_ 0x2E, .delete
 key_ 0x26, .up
 key_ 0x28, .down
 jmp .out
.escape:
 cmp word [typed], 0
 je .close
 call_ on_char, 127
 jmp .out
.close:
 call start_close
 jmp .out
.enter:
 cmp dword [hits_n], 0
 je .out
 mov edx, [chosen]
 call_ act, A_HIT
 jmp .out
.left:
 test eax, eax
 jz .out
 dec eax
 jmp .caret
.right:
 cmp eax, [typed_n]
 jae .out
 inc eax
 jmp .caret
.home:
 xor eax, eax
 jmp .caret
.end:
 mov eax, [typed_n]
.caret:
 mov [caret_at], eax
 jmp .paint
.delete:
 cmp eax, [typed_n]
 jae .out
 mov ecx, eax
 call remove
 call typed_now
 jmp .out
.up:
 cmp dword [chosen], 0
 je .out
 dec dword [chosen]
 jmp .paint
.down:
 mov eax, [chosen]
 inc eax
 cmp eax, [hits_n]
 jae .out
 cmp eax, 7                 ; as many as are shown
 jae .out
 mov [chosen], eax
.paint:
 call start_paint
.out:
 leave_
endproc

; --- windows ---

; Nothing of this may lie over a film or a game that fills the screen.
proc look_full
 local %$r, 16
 begin
 xor esi, esi
 lw rcx, "games.step_aside"
 call_ cfg_int, _, 1
 test eax, eax
 jz .set
 inv GetForegroundWindow
 mov rbx, rax
 test rax, rax
 jz .set
 cmp rax, [input_w]
 je .set
 inv GetShellWindow
 cmp rax, rbx
 je .set
 inv GetClassNameW, rbx, &%$r, 8
 lw rdx, "WorkerW"
 call_ wsame, &%$r
 test eax, eax
 jnz .set
 inv GetWindowRect, rbx, &%$r
 movups xmm0, [%$r]
 movups xmm1, [whole]
 pcmpeqd xmm0, xmm1
 movmskps eax, xmm0
 cmp eax, 15
 sete al
 movzx esi, al
.set:
 cmp esi, [hidden]
 je .out
 mov [hidden], esi
 mov ecx, esi
 call modules_away
 mov edx, 8                 ; shown without taking the keyboard
 test esi, esi
 jz .show
 xor edx, edx
.show:
 mov ebx, edx
 inv ShowWindow, [show_w], rbx
 inv ShowWindow, [input_w], rbx
.out:
 leave_
endproc

; Windows says that something about a window has changed.
proc on_event
 begin
 test r9d, r9d              ; only windows themselves, not what is in them
 jnz .out
 test r8, r8
 jz .out
 cmp dword [pending], 0
 jne .out
 mov rbx, r8
 inv GetAncestor, rbx, 2
 cmp rax, rbx
 jne .out
 mov dword [pending], 1
 inv SetTimer, [input_w], T_WINDOWS, 70, 0
.out:
 leave_
endproc

proc on_timer
 begin
 mov ebx, ecx
 cmp ebx, T_CLOCK
 je .clock
 cmp ebx, T_CARET
 je .caret
 cmp ebx, T_LOOK
 je .look
 inv KillTimer, [input_w], rbx
 cmp ebx, T_THEME
 je .theme
 cmp ebx, T_ROW
 je .row
 cmp ebx, T_COVER
 je .cover
 cmp ebx, T_PANEL
 je .panel
 cmp ebx, T_THUMBS
 je .rests
 cmp ebx, T_SWITCH
 je .switch
 cmp ebx, T_MENU
 je .menu
 cmp ebx, T_TIP
 je .tip
 cmp ebx, T_UNTIP
 je .untip
 cmp ebx, T_HIDE
 je .hide
 cmp ebx, T_WINDOWS
 je .windows
 cmp ebx, T_PICTURES
 je .pictures
 jmp .out
.clock:
 call sys_look
 mov ebx, eax
 call modules_tick
 test ebx, ebx
 jz .same
 call_ bar_lay, ALL_BUT_APPS
.same:
 call_ panel_news, TP_CLOCK
 jmp .out
.look:
 call bar_look
 jmp .out
.row:
 call row_end
 jmp .out
.theme:
 call screen_again
 test eax, eax
 jnz .out
 call_ look_news, 1
 jmp .out
.cover:
 call taskbar_cover
 jmp .out
.panel:
 call panel_gone
 jmp .out
.rests:
 call panel_rests
 jmp .out
.switch:
 cmp dword [switching], 0
 je .out
 call show_switcher
 jmp .out
.menu:
 call menu_gone
 jmp .out
.tip:
 call tip_now
 jmp .out
.untip:
 cmp dword [soft], 0
 je .out
 mov dword [soft], 0
 call panel_close
 jmp .out
.caret:
 xor dword [blink], 1
 mov edx, [blink]
 call_ show, [bar_caret + LAYER.visual]
 jmp .out
.hide:
 cmp dword [start_on], 0
 jne .out
 mov dword [start_seen], 0
 call_ show, [START_G + GLASS.root], 0
 call paint_trim
 jmp .out
.windows:
 cmp dword [row_n], 0
 je .look_now
 inv SetTimer, [input_w], T_WINDOWS, 150, 0   ; not while the buttons are on their way
 jmp .out
.look_now:
 mov dword [pending], 0
 call taskbar_cover          ; Explorer may have shown it again
 call look_full
 cmp dword [ready], 0
 je .out
 call arrange
 test eax, eax
 jz .out
 call_ bar_lay, 1 << I_APPS
 call task_fresh
 call screen_tick
 call_ panel_news, TP_APPS
 jmp .out
.pictures:
 mov dword [stale], 1
 call_ bar_lay, 1 << I_APPS
 call_ panel_news, TP_APPS
 cmp dword [start_on], 0
 je .out
 call start_paint
.out:
 leave_
endproc

; The keys of Windows, for those who want them here: message ecx, number edx
proc hot_key
 begin
 mov ebx, ecx
 mov esi, edx
 cmp ebx, M_WIN
 je .win
 cmp ebx, M_CLIPS
 je .clips
 cmp ebx, M_VOLUME
 je .volume
 cmp ebx, M_MUTE
 je .mute
 call switcher_message
 cmp eax, BEGUN
 je .begun
 cmp eax, LAY
 jne .answer
 lea rcx, [panel_switcher]
 cmp [panel_on], rcx
 je .answer
 call show_switcher
 jmp .out
.begun:
 inv SetTimer, [input_w], T_SWITCH, 90, 0
 jmp .out
.answer:
 lea rcx, [panel_switcher]
 cmp [panel_on], rcx
 jne .out
 mov ecx, eax
 call panel_answer
 jmp .out
.win:
 cmp qword [panel_on], 0
 je .start
 call panel_close
 jmp .out
.start:
 mov edx, 0
 call_ act, A_START
 jmp .out
.clips:
 mov dword [soft], 0
 mov dword [keyless], 0
 lea rcx, [panel_clips]
 call_ panel_open, _, I_PILL
 jmp .out
.volume:
 mov ecx, esi
 call sound_step
 jmp .out
.mute:
 call sound_mute
.out:
 leave_
endproc
proc show_switcher
 begin
 mov dword [soft], 0
 mov dword [keyless], 1
 lea rcx, [panel_switcher]
 call_ panel_open, _, I_PILL
 leave_
endproc

; The dragged island stays where it is.
proc carry_end
 begin
 mov ebx, [carrying]
 mov eax, ebx
 or eax, [pressed]
 or eax, [row_held]
 jz .out
 mov dword [carrying], 0
 mov dword [pressed], 0
 cmp dword [sliding], 0
 jne .drop                  ; that is for slide_end
 inv ReleaseCapture
.drop:
 call row_drop
 dec ebx
 js .out
 call bar_keep
 call_ bar_lay, 0           ; it glides into its place
 call clickable
 cmp ebx, I_PILL
 je .out
 call_ to_above, [root], [pill_root], [bar_root]
.out:
 leave_
endproc
; The island on page ecx is taken, at xmm1 units.
proc carry_begin
 begin
 mov ebx, ecx
 page_ rsi, ebx
 subss xmm1, [rsi + PAGE.r]
 movss [hold], xmm1
 mov eax, [rsi + PAGE.r]
 mov [held_x], eax
 lea eax, [rbx + 1]
 mov [carrying], eax
 cmp ebx, I_PILL
 je .lay
 ; Over the others, and over the pill
 imul ecx, ebx, GLASS_size
 lea rax, [glasses]
 call_ to_top, [bar_root], [rax + rcx + GLASS.root]
 call_ to_above, [root], [bar_root], [pill_root]
.lay:
 call_ bar_lay, 0
 leave_
endproc
; The pointer has moved with an island.
proc carry_move
 local %$px, 16
 begin
 mov ebx, [carrying]
 dec ebx
 page_ rsi, ebx
 mov edi, ISLANDS
.again:
 lea rax, [island_w]
 mf xmm1, [sw], sub, 8.0, sub, [rax + rbx * 4]
 mf xmm0, [mouse_x], sub, [hold]
 minss xmm0, xmm1
 mfop xmm0, max, 8.0
 movss [held_x], xmm0
 lea rax, [island_x]
 movss [rax + rbx * 4], xmm0
 ; A fast one passes several at once.
 mov ecx, ebx
 call bar_carry
 test eax, eax
 jz .stays
 movss xmm1, [sw]
 call bar_layout
 dec edi
 jnz .again
.stays:
 cmp edi, ISLANDS
 je .only
 call_ bar_lay, 0
 jmp .out
.only:
 mov eax, [held_x]
 mov [rsi + PAGE.r], eax
 call_ in_pixels, &rsi + PAGE.r, &%$px
 mf xmm2, [rsi + PAGE.r + 12], mul, 0.5, min, 24.0
 mulss xmm2, [k]
 imul ecx, ebx, GLASS_size
 lea rax, [glasses]
 add rcx, rax
 call_ glass_carry, _, &%$px
 call hover
.out:
 leave_
endproc

; Watches out only while the bar may go away.
proc hide_or_not
 begin
 lw rcx, "bar.hide"
 lw rdx, "always"
 call cfg_is
 mov ebx, eax
 lw rcx, "bar.hide"
 lw rdx, "covered"
 call cfg_is
 or ebx, eax
 jnz .watch
 inv KillTimer, [input_w], T_LOOK
 call bar_look
 jmp .out
.watch:
 inv SetTimer, [input_w], T_LOOK, 180, 0
.out:
 leave_
endproc

; Something the other threads or the panels have told: bits in ecx
proc news
 begin
 mov esi, ecx
 xor ebx, ebx
 test esi, TP_SETTINGS
 jz .same
 call taskbar_news
 call screen_again
 call_ look_news, 0
 call bar_config
 inv SetTimer, [input_w], T_COVER, 500, 0
 call modules_news
 call hide_or_not
 mov ebx, (1 << ISLANDS) - 1
.same:
 test esi, TP_SOUND | TP_NET | TP_POWER | TP_MEDIA | TP_NOTES | TP_WEATHER | TP_TIMER | TP_LISTS
 jz .rest
 or ebx, 1 << I_PILL | 1 << I_STATUS
.rest:
 test esi, TP_STATS
 jz .screen
 or ebx, 1 << I_NETWORK
.screen:
 test esi, TP_SCREEN
 jz .feeds
 or ebx, 1 << I_SCREEN
.feeds:
 test esi, TP_FEEDS | TP_WALL | TP_BAR
 jz .lay
 or ebx, ALL_BUT_APPS
.lay:
 test ebx, ebx
 jz .panel
 mov ecx, ebx
 call bar_lay
.panel:
 mov ecx, esi
 call panel_news
 leave_
endproc

; A right click
proc right
 begin
 mov esi, [hot_page]
 mov edi, [hot_spot]
 cmp dword [menu_on], 0
 je .look
 call menu_close
 jmp .out
.look:
 test esi, esi
 js .out
 test edi, edi
 js .bar
 page_ rbx, esi
 imul edi, edi, SPOT_size
 add rdi, [rbx + PAGE.view + VIEW.items]
 mov rax, [rdi + SPOT.data]
 mov [menu_data], rax
 cmp dword [rdi + SPOT.alt], A_MENU
 je .own
 cmp dword [rdi + SPOT.alt], A_OWN
 jae .alt
 cmp dword [rdi + SPOT.act], A_LAUNCH
 jne .bar
 lea rcx, [start_menu]
 call menu_open
 jmp .out
.own:
 call_ menu_open, [rdi + SPOT.altdata]
 jmp .out
.alt:
 mov ecx, [rdi + SPOT.alt]
 call_ panel_act, _, [rdi + SPOT.altdata]
 jmp .out
.bar:
 cmp esi, ISLANDS
 jae .out
 lea rcx, [bar_menu]
 call menu_open
.out:
 leave_
endproc

; The pointer is at rcx, as Windows packs it; bit 0 of edx: the button is down.
proc pointer
 local %$t, 24
 local %$from
 begin
 mov r12d, edx
 movsx eax, cx
 cvtsi2ss xmm0, eax
 divss xmm0, [k]
 movss [mouse_x], xmm0
 shr ecx, 16
 movsx eax, cx
 cvtsi2ss xmm0, eax
 divss xmm0, [k]
 movss [mouse_y], xmm0
 cmp dword [mouse_in], 0
 jne .hover
 mov dword [mouse_in], 1
 mov rax, 2 << 32 | 24      ; tell when it leaves
 mov [%$t], rax
 mov rax, [input_w]
 mov [%$t + 8], rax
 mov qword [%$t + 16], 0
 inv TrackMouseEvent, &%$t
.hover:
 test r12d, 1
 jnz .down
 ; Nobody has told us that it was let go.
 call slide_end
 call carry_end
.down:
 cmp dword [sliding], 0
 je .look
 call slide_move
 jmp .out
.look:
 mov eax, [carrying]
 or eax, [row_held]
 jnz .carry
 cmp dword [pressed], 0
 je .free
 ; Far enough, and it is no click any more. It starts from there, so that nothing jumps.
 lf xmm2, 8.0
 cmp qword [down_app], 0
 je .far
 lf xmm2, 5.0
.far:
 movss xmm1, [down_x]
 movss xmm0, [mouse_x]
 subss xmm0, xmm1
 comiss xmm0, xmm2
 ja .right
 xorps xmm3, xmm3
 subss xmm3, xmm2
 movaps xmm2, xmm3
 comiss xmm2, xmm0
 jbe .free
.right:
 addss xmm1, xmm2
 movss [%$from], xmm1
 mov dword [down_spot], -2
 mov dword [pressed], 0
 call tip_off
 mov rcx, [down_app]
 test rcx, rcx
 jz .island
 movss xmm1, [%$from]
 subss xmm1, [PAGE_(I_APPS) + PAGE.r]
 call row_begin
 test eax, eax
 jnz .carry
 jmp .free                  ; it has been closed in the meantime
.island:
 mov ecx, [down_page]
 movss xmm1, [%$from]
 call carry_begin
.carry:
 ; Something has opened over it: the hand is empty.
 mov rax, [panel_on]
 test rax, rax
 jnz .drop
 mov eax, [start_on]
 or eax, [menu_on]
 jz .on
.drop:
 call carry_end
 jmp .free
.on:
 cmp dword [carrying], 0
 je .app
 call carry_move
 jmp .out
.app:
 call row_move
 call hover
 jmp .out
.free:
 mov dword [moving], 1
 call hover
 mov dword [moving], 0
.out:
 leave_
endproc

; The procedure of both windows
proc on_message
 begin
 mov rbx, rcx
 mov esi, edx
 mov rdi, r8
 mov r12, r9
 cmp rbx, [input_w]
 jne .default
%macro is_ 2
 cmp esi, %1
 je %2
%endmacro
 is_ 0x200, .move
 is_ 0x2A3, .leave
 is_ 0x201, .down
 is_ 0x203, .down
 is_ 0x202, .up
 is_ 0x205, .right
 is_ 0x20A, .wheel
 is_ 0x21, .activate
 is_ 0x100, .key
 is_ 0x102, .char
 is_ 0x08, .unfocus
 is_ 0x113, .timer
 is_ 0x8001, .apps
 is_ 0x8002, .picture
 is_ 0x8003, .toggle
 is_ 0x8004, .news
 is_ 0x8005, .levels
 is_ 0x215, .let_go
 is_ 0x218, .power
 is_ 0x1A, .theme
 is_ 0x320, .theme
 is_ 0x7E, .theme
 is_ 0x16, .ending
 cmp esi, [explorer_new]
 je .explorer
 lea eax, [rsi - M_WIN]
 cmp eax, M_SWITCH_DONE - M_WIN
 jbe .hot_key
 is_ 0x02, .destroy
.default:
 inv DefWindowProcW, rbx, rsi, rdi, r12
 jmp .out
.move:
 call_ pointer, r12, rdi
 jmp .done
.news:
 mov ecx, edi
 call news
 jmp .done
.levels:
 call_ page_paint, I_PILL
 call_ cold, I_PILL
 jmp .done
.hot_key:
 mov ecx, esi
 mov edx, edi
 call hot_key
 jmp .done
.theme:
 inv SetTimer, rbx, T_THEME, 300, 0
 jmp .default
.power:
 cmp edi, 0x8013            ; the screen has gone off (0), on, or is dimmed
 je .screen
 cmp edi, 0x12              ; awake again
 jne .default
 call net_refresh
 call feeds_again
 jmp .default
.screen:
 xor ecx, ecx
 cmp dword [r12 + 20], 0
 setne cl
 call screen_visible
 jmp .default
.explorer:
 cmp dword [explorer_new], 0
 je .default
 call taskbar_again
 inv SetTimer, rbx, T_COVER, 1500, 0
 jmp .default
.ending:
 test edi, edi
 jz .default
 call modules_end           ; after this the program is simply gone
 jmp .done
.let_go:
 cmp r12, [input_w]         ; from us to us
 je .done
 call carry_end
 call slide_end
 jmp .done
.leave:
 mov dword [mouse_in], 0
 call hover
 jmp .done
.down:
 call carry_end              ; the end of the last one may have been missed
 ; A finger has not been anywhere before it touches.
 call_ pointer, r12, 1
 mov eax, [hot_page]
 mov [down_page], eax
 mov eax, [hot_spot]
 mov [down_spot], eax
 mov eax, [mouse_x]
 mov [down_x], eax
 call tip_off
 xor eax, eax
 cmp dword [hot_page], ISLANDS   ; -1 counts as a large number here
 setb al
 mov ecx, [menu_on]
 or ecx, [start_on]
 jnz .busy
 cmp qword [panel_on], 0
 je .press
.busy:
 xor eax, eax
.press:
 mov [pressed], eax
 mov qword [down_app], 0
 cmp dword [menu_on], 0
 je .slide
 cmp dword [hot_page], P_MENU
 je .done
 call menu_close
 mov dword [down_spot], -2
 jmp .done
.slide:
 mov eax, [hot_spot]
 test eax, eax
 js .hold
 mov edx, [hot_page]
 page_ rcx, edx
 imul eax, [hot_spot], SPOT_size
 add rax, [rcx + PAGE.view + VIEW.items]
 test dword [rax + SPOT.act], A_SLIDE
 jnz .slides
 cmp dword [rax + SPOT.act], A_TASK
 jne .hold
 cmp dword [hot_page], I_APPS
 jne .hold
 mov rax, [rax + SPOT.data]
 mov rax, [rax + TASK.rec]
 mov [down_app], rax
.hold:
 ; From here on the mouse is ours, however fast it leaves the bar.
 cmp dword [pressed], 0
 je .done
 inv SetCapture, [input_w]
 jmp .done
.slides:
 mov dword [down_spot], -2
 mov rcx, rax
 call slide_begin
 jmp .done
.up:
 call_ pointer, r12, 1
 call carry_end
 cmp dword [sliding], 0
 je .click
 call slide_end
 jmp .done
.click:
 mov esi, [hot_page]
 mov edi, [hot_spot]
 cmp esi, [down_page]
 jne .done
 cmp edi, [down_spot]
 jne .done
 mov dword [down_spot], -2
 test edi, edi
 js .done
 page_ rcx, esi
 imul eax, edi, SPOT_size
 add rax, [rcx + PAGE.view + VIEW.items]
 mov ecx, [rax + SPOT.act]
 call_ act, _, [rax + SPOT.data]
 jmp .done
.right:
 mov eax, [carrying]
 or eax, [row_held]
 jnz .done                  ; there is something in the hand
 call_ pointer, r12, 1
 mov eax, [hot_page]
 mov [down_page], eax
 call right
 jmp .done
.wheel:
 mov eax, edi
 sar eax, 16
 cvtsi2ss xmm0, eax
 mfop xmm0, mul, -0.9
 call panel_wheel
 test eax, eax
 jnz .done
 cmp dword [start_on], 0
 je .done
 xorps xmm0, xmm0
 comiss xmm0, [pages + P_BODY * PAGE_size + PAGE.r + 8]
 jae .done
 sar edi, 16
 cvtsi2ss xmm0, edi
 mfop xmm0, mul, -0.9       ; a notch is 120
 addss xmm0, [scroll]
 movss [scroll], xmm0
 call_ scroll_to, &sp_scroll
 call hover
 jmp .done
.activate:
 mov eax, 3                 ; clicks do not take the keyboard away from anyone
 jmp .out
.key:
 mov ecx, edi
 call on_key
 jmp .done
.char:
 mov ecx, edi
 call on_char
 jmp .done
.unfocus:
 call menu_close
 call start_close
 cmp dword [keyless], 0
 jne .done
 call panel_close
 jmp .done
.timer:
 mov ecx, edi
 call on_timer
 jmp .done
.apps:
 call carry_end
 call row_end
 mov dword [ready], 1
 mov dword [stale], 1
 mov dword [tasks_n], 0
 mov dword [known_n], 0
 call arrange
 call_ bar_lay, 1 << I_APPS
 jmp .done
.picture:
 ; They come in crowds; look at them now and then only.
 mov dword [told], 0
 inv SetTimer, rbx, T_PICTURES, 120, 0
 jmp .done
.toggle:
 call_ act, A_START, 0
 jmp .done
.destroy:
 call modules_end
 inv PostQuitMessage, 0
.done:
 xor eax, eax
.out:
 leave_
endproc

; A window over the work area with extended style ecx, called rdx → rax
proc window
 local %$c, 80
 local %$on
 begin
 mov r14d, ecx
 mov r15, rdx
 lea rdi, [%$c]
 xor eax, eax
 mov ecx, 10
 rep stosq
 lea rax, [on_message]
 mov [%$c + 8], rax
 inv GetModuleHandleW, 0
 mov rsi, rax
 mov [%$c + 24], rax
 inv LoadCursorW, 0, 32512
 mov [%$c + 40], rax
 mov [%$c + 64], r15
 inv RegisterClassW, &%$c
 mov ebx, [screen]
 mov edi, [screen + 4]
 mov r12d, [screen + 8]
 sub r12d, ebx
 mov r13d, [screen + 12]
 sub r13d, edi
 inv CreateWindowExW, r14, r15, r15, 0x80000000, rbx, rdi, r12, r13, 0, 0, rsi, 0
 mov rbx, rax
 mov dword [%$on], 1
 inv DwmSetWindowAttribute, rbx, 17, &%$on, 4
 inv DwmSetWindowAttribute, rbx, 12, &%$on, 4
 mov rax, rbx
 leave_
endproc

; Makes everything that can be seen.
proc furnish
 local %$w
 local %$h
 begin
 call_ attach, [show_w]
 mov [root], rax
 cvtsi2ss xmm0, dword [screen + 8]
 cvtsi2ss xmm1, dword [screen]
 subss xmm0, xmm1
 movss [%$w], xmm0
 divss xmm0, [k]
 movss [sw], xmm0
 cvtsi2ss xmm0, dword [screen + 12]
 cvtsi2ss xmm1, dword [screen + 4]
 subss xmm0, xmm1
 movss [%$h], xmm0
 divss xmm0, [k]
 movss [sh], xmm0
 call container
 mov [bar_root], rax
 call_ add_top, [root], rax
 call container
 mov [pill_root], rax
 call_ add_top, [root], rax
 xor esi, esi
.glass:
 imul ebx, esi, GLASS_size
 lea rax, [glasses]
 add rbx, rax
 mov r8, [pill_root]
 cmp esi, I_PILL
 je .in_bar
 mov r8, [bar_root]
 cmp esi, ISLANDS
 jb .in_bar
 mov r8, [root]
.in_bar:
 movss xmm1, [%$w]
 movss xmm2, [%$h]
 call_ glass_new, rbx, _, _
 call_ glass_style, rbx
 call container
 mov rdi, rax
 call_ add_top, [rbx + GLASS.content], rdi
 lea r8, [start_draw]
 cmp esi, ISLANDS
 je .page
 ; What is on an island goes where the island goes.
 follow rdi, "Offset", "Vector3(g.px - g.w * g.ax, g.py - g.h * g.ay, 0)"
 lea r8, [draw_island]
.page:
 mov ecx, esi
 call_ page_new, _, rdi
 inc esi
 cmp esi, ISLANDS
 jbe .glass
 ; On Start: a hole, and in it what scrolls
 mov rdi, [pages + P_START * PAGE_size + PAGE.host]
 call container
 mov [well], rax
 call_ add_top, rdi, rax
 call_ clip_edges, [well]
 call container
 mov rsi, rax
 call_ add_top, [well], rsi
 call_ page_new, P_BODY, rsi, &start_body
 call_ layer_new, &ring
 call_ add_top, rdi, [ring + LAYER.visual]
 call_ layer_new, &bar_caret
 call_ add_top, rdi, [bar_caret + LAYER.visual]
 lf xmm1, 1.6
 lf xmm2, 21.0
 call_ layer_paint, &bar_caret, _, _, &draw_caret
 movss xmm1, [%$w]
 movss xmm2, [%$h]
 call_ panel_furnish, [root]
 movss xmm1, [%$w]
 movss xmm2, [%$h]
 call_ menu_furnish, [root]
 mov dword [hot_page], -1
 mov dword [hot_spot], -1
 mov dword [stale], 1
 leave_
endproc

; ecx: how many words the command line has, rdx: they. `--start` opens or closes Start of the one that
; runs, `--quit` ends it → eax: exit code
proc live
 local %$m, 48
 local %$i, 48
 local %$mark
 local %$x
 begin
 mov r12d, ecx
 mov r13, rdx
 lw rcx, "SmoothAsmInput"
 inv FindWindowW, rcx, 0
 mov rbx, rax
 cmp r12d, 2
 jb .plain
 lw rdx, "--quit"
 call_ wsame, [r13 + 8]
 test eax, eax
 jnz .quit
 lw rdx, "--start"
 call_ wsame, [r13 + 8]
 test eax, eax
 jnz .toggle
.plain:
 test rbx, rbx
 jnz .fine                  ; one is enough
 jmp .begin
.quit:
 test rbx, rbx
 jz .fine
 inv PostMessageW, rbx, 0x10, 0, 0
 jmp .fine
.toggle:
 test rbx, rbx
 jz .begin
 inv AllowSetForegroundWindow, -1
 inv PostMessageW, rbx, 0x8003, 0, 0
.fine:
 xor eax, eax
 jmp .out
.begin:
 mov dword [icon_px], 64
 call cfg_load
 call taskbar_restore        ; a copy that did not end properly may have left it hidden
 call guard_start
 call screen_find
 call bar_config
 call who
 call look_begin
 call sizes_now
 call colours
 lw rdx, "SmoothAsmShow"
 call_ window, 0x082800A8   ; see through, on top, no taskbar button, never active, no surface of its own
 mov [show_w], rax
 inv SetLayeredWindowAttributes, rax, 0, 255, 2
 lw rdx, "SmoothAsmInput"
 call_ window, 0x08200088
 mov [input_w], rax
 movss xmm0, [k]
 call glass_init
 call furnish
 call sys_look
 call_ bar_lay, (1 << ISLANDS) - 1
 inv ShowWindow, [show_w], 8
 inv ShowWindow, [input_w], 8
 inv SetTimer, [input_w], T_CLOCK, 1000, 0
 lw rcx, "TaskbarCreated"
 inv RegisterWindowMessageW, rcx
 mov [explorer_new], eax
 call modules_begin
 call taskbar_news
 inv SetTimer, [input_w], T_COVER, 500, 0
 call hide_or_not
 inv RegisterPowerSettingNotification, [input_w], &console_state, 0
 call_ apps_begin, [input_w]
 lw rcx, "general.welcomed"
 call_ cfg_int, _, 0
 test eax, eax
 jnz .turn_
 lea rcx, [panel_welcome]
 call_ panel_open, _, I_PILL
.turn_:
 inv SetWinEventHook, 3, 3, 0, &on_event, 0, 0, 2
 inv SetWinEventHook, 0x8001, 0x8003, 0, &on_event, 0, 0, 2
 inv SetWinEventHook, 0x16, 0x17, 0, &on_event, 0, 0, 2
.turn:
 call pool_mark
 mov [%$mark], rax
 inv GetMessageW, &%$m, 0, 0, 0
 cmp eax, 0
 jle .end
 inv TranslateMessage, &%$m
 inv DispatchMessageW, &%$m
 call_ pool_drain, [%$mark]
 jmp .turn
.end:
 xor eax, eax
.out:
 leave_
endproc
