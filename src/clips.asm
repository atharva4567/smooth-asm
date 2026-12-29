; What was copied: the list with a closer look at what is selected, and the card of a screenshot that
; was just taken.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "stash.inc"
extern p_area, p_sees, p_icon, p_stroke, p_clip, p_unclip, spot, minus
extern ui_plate, ui_pool, ui_gem, measure, rgb, alpha, luminance
extern scratch, wlen, wcopy, wint, cfg_int
extern photo_want, photo_cover, photo_drop, text_height, grave_sweep
extern stash_now, stash_turn, stash_find, stash_get, stash_ago, stash_is_white, stash_act, stash_menu, stash_leaf
extern stash_demo, stash_demo_more
extern kept_facts, kept_icon, kept_tile, clip_into
extern active_win, panel_settings, settings_page

CLIP_SORT equ A_OWN         ; data: one of the parts S_
COLS equ 4                  ; pictures next to each other
PAGE equ 6                  ; rows Page Up and Page Down go
MOST_BIG equ 12             ; large pictures that stay in memory
MOST_SHOWN equ 4096
PRIVACY equ 9               ; the page of the settings that has a switch for this

section .bss
alignb 8
clip_field: resb FIELD_size
global clips_at, shot_id, shot_until, clip_selected, shot_shown
alignb 8
clip_ids: resq MOST_SHOWN
clip_on: resq 1             ; number of the selected one, or 0
bigs: resq MOST_BIG         ; items whose large picture was asked for last
shot_id: resq 1             ; the screenshot on offer, or 0
shot_until: resq 1          ; until when, GetTickCount64
clips_at: resd 4            ; where the selected one is in the part that scrolls
clip_corner: resd 1
clip_n: resd 1
clip_selected: resd 1
clip_sort: resd 1
clip_turn: resd 1           ; `stash_turn` when the list was made
clip_open: resd 1
shot_shown: resd 1          ; the card of the screenshot is open
big_at: resd 1

panel_ clips, TP_LISTS | TP_CLOCK | TP_SETTINGS, I_PILL, 28.0, body
panel_ shot, TP_LISTS | TP_NOTES, I_PILL, 28.0

; --- the list ---

; Looks up what is shown, and stays with what was selected.
proc clips_list
 begin
 mov eax, [stash_turn]
 mov [clip_turn], eax
 call_ stash_find, &clip_field + FIELD.text, dword [clip_sort], &clip_ids, MOST_SHOWN
 mov [clip_n], eax
 mov rdx, [clip_on]
 lea r8, [clip_ids]
 xor ecx, ecx
.look:
 cmp ecx, eax
 jae .gone
 cmp [r8 + rcx * 8], rdx
 je .here
 inc ecx
 jmp .look
.gone:
 ; The next one takes its place, or the last.
 mov ecx, [clip_selected]
 cmp ecx, eax
 jb .here
 lea ecx, [rax - 1]
 test eax, eax
 jnz .here
 xor ecx, ecx
.here:
 call clips_select
 leave_
endproc
; Selects the one at place ecx.
proc clips_select
 begin
 mov [clip_selected], ecx
 lea rdx, [clip_ids]
 xor eax, eax
 cmp ecx, [clip_n]
 jae .none
 mov rax, [rdx + rcx * 8]
.none:
 mov [clip_on], rax
 leave_
endproc
; Another list: begins at the newest. That is the first one that is not pinned; when something is
; searched for, the first of all.
proc clips_first
 begin
 mov qword [clip_on], 0
 mov dword [clip_selected], 0
 call clips_list
 call clips_searching
 xor ecx, ecx
 test eax, eax
 jnz .take
 call clips_pins
 xor ecx, ecx
 cmp eax, [clip_n]
 cmovb ecx, eax
.take:
 call clips_select
 leave_
endproc
; eax: 1 when there is something in the search field
proc clips_searching
 begin
 lea rsi, [clip_field + FIELD.text]
.next:
 movzx eax, word [rsi]
 test eax, eax
 jz .out
 add rsi, 2
 call stash_is_white
 je .next
 mov eax, 1
.out:
 leave_
endproc
; How many of those shown are kept for good → eax; they come first.
proc clips_pins
 begin
 xor ebx, ebx
.next:
 cmp ebx, [clip_n]
 jae .out
 call_ clips_item, rbx
 test rax, rax
 jz .out
 cmp dword [rax + ITEM.pinned], 0
 je .out
 inc ebx
 jmp .next
.out:
 mov eax, ebx
 leave_
endproc
; The item at place ecx → rax, or 0
clips_item:
 lea rax, [clip_ids]
 mov rcx, [rax + rcx * 8]
 jmp stash_get
; Makes the list again when something has changed since.
proc clips_fresh
 begin
 mov eax, [stash_turn]
 cmp eax, [clip_turn]
 je .out
 call clips_list
.out:
 leave_
endproc

; --- opening and closing ---

proc clips_open
 local %$pid
 begin
 mov dword [clip_open], 1
 cmp dword [demo_on], 0
 jne .list                  ; the picture decides what is shown
 ; Where it is going to be pasted. When that is us, the window before counts.
 inv GetForegroundWindow
 mov rbx, rax
 mov dword [%$pid], 0
 inv GetWindowThreadProcessId, rbx, &%$pid
 inv GetCurrentProcessId
 cmp eax, [%$pid]
 cmove rbx, [active_win]
 mov [clip_into], rbx
 call_ field_set, &clip_field, 0
 mov dword [clip_sort], S_ALL
 lea rax, [clip_field]
 mov [field_on], rax
.list:
 call clips_first
 leave_
endproc
proc clips_close
 begin
 mov dword [clip_open], 0
 mov qword [clip_into], 0
 lea rax, [clip_field]
 cmp [field_on], rax
 jne .thin
 mov qword [field_on], 0
.thin:
 call clips_thin
 leave_
endproc
; Large pictures go when nobody looks at them.
proc clips_thin
 begin
 cmp dword [clip_open], 0
 jne .out
 cmp dword [shot_shown], 0
 jne .out
 xor esi, esi
.next:
 lea rdi, [bigs]
 mov rcx, [rdi + rsi * 8]
 test rcx, rcx
 jz .on
 cmp rcx, [shot_id]
 je .on
 mov qword [rdi + rsi * 8], 0
 call stash_get
 test rax, rax
 jz .on
 call_ photo_drop, &rax + ITEM.big
.on:
 inc esi
 cmp esi, MOST_BIG
 jb .next
 call_ grave_sweep, 1
.out:
 leave_
endproc
; The large picture of item rcx, or the small one until it is there → rax, or 0
proc clips_big
 begin
 mov rbx, rcx
 mov rax, [rbx + ITEM.id]
 lea rdi, [bigs]
 xor ecx, ecx
.look:
 cmp [rdi + rcx * 8], rax
 je .want
 inc ecx
 cmp ecx, MOST_BIG
 jb .look
 ; It takes the place of the one that was asked for longest ago.
 mov esi, [big_at]
 lea ecx, [rsi + 1]
 xor edx, edx
 cmp ecx, MOST_BIG
 cmovae ecx, edx
 mov [big_at], ecx
 mov rcx, [rdi + rsi * 8]
 mov [rdi + rsi * 8], rax
 test rcx, rcx
 jz .want
 call stash_get
 test rax, rax
 jz .want
 call_ photo_drop, &rax + ITEM.big
.want:
 call_ photo_want, &rbx + ITEM.big
 test rax, rax
 jnz .out
 call_ photo_want, &rbx + ITEM.small
.out:
 leave_
endproc

; --- the panel ---

proc clips_size
 begin
 mf [rcx], xmm2, sub, 24.0, min, 800.0
 mf [rcx + 4], xmm1, sub, 24.0, min, 564.0
 leave_
endproc

proc clips_draw
 local %$a, 16
 local %$top, 16
 local %$r, 16
 local %$widest
 begin
 call clips_fresh
 mov qword [clips_at + 8], 0
 inset_ p_area, 18.0, 18.0, %$a
 cut top, %$a, 44.0, %$top
 mov dword [%$widest], 0
 xor esi, esi
.label:
 lea rcx, [.labels]
 call_ measure, [rcx + rsi * 8], 1250, 600
 mfop xmm0, add, 26.0
 maxss xmm0, [%$widest]
 movss [%$widest], xmm0
 inc esi
 cmp esi, 4
 jb .label
 mf xmm3, [%$top + 8], mul, 0.55
 mf xmm1, [%$widest], mul, 4.0
 minss xmm1, xmm3
 cut right, %$top, xmm1, %$r
 call_ ui_segments, &%$r, &.labels, 4, dword [clip_sort], CLIP_SORT
 cut right, %$top, 10.0, _
 lw r8, "Search what you copied"
 call_ ui_input, &%$top, &clip_field, _, 0xE721, 1500
 cut top, %$a, 12.0, _
 cut bottom, %$a, 20.0, %$r
 call_ clips_foot, &%$r
 cut bottom, %$a, 12.0, _
 cmp dword [clip_n], 0
 jne .some
 call_ clips_nothing, &%$a
 jmp .out
.some:
 cmp dword [clip_sort], S_PICTURES
 je .grid
 mf xmm1, [%$a + 8], mul, 0.42
 cut right, %$a, xmm1, %$r
 cut right, %$a, 14.0, _
 copy_ body_r, %$a
 ; Headings when something is pinned
 call clips_pins
 xor ecx, ecx
 test eax, eax
 jz .heads
 mov ecx, 1
 cmp eax, [clip_n]
 adc ecx, 0
.heads:
 imul ecx, ecx, 28
 imul eax, [clip_n], 56
 add eax, ecx
 cvtsi2ss xmm0, eax
 movss [body_h], xmm0
 call_ clips_item, dword [clip_selected]
 test rax, rax
 jz .out
 call_ clips_closer, rax, &%$r
 jmp .out
.grid:
 copy_ body_r, %$a
 mov eax, [clip_n]
 add eax, COLS - 1
 shr eax, 2
 imul eax, eax, 138
 cvtsi2ss xmm0, eax
 movss [body_h], xmm0
.out:
 leave_
[section .data]
align 8
.labels: dq .all, .pictures, .texts, .files
.all: dw __utf16__("All"), 0
.pictures: dw __utf16__("Pictures"), 0
.texts: dw __utf16__("Texts"), 0
.files: dw __utf16__("Files"), 0
__?SECT?__
endproc
; The keys, and how many there are, in rectangle rcx
proc clips_foot
 local %$a, 16
 local %$k, 16
 begin
 copy_ %$a, rcx
 call_ scratch, 64
 mov rdi, rax
 mov edx, [clip_n]
 call_ wint, rdi
 lw rdx, " items"
 cmp dword [clip_n], 1
 jne .many
 lw rdx, " item"
.many:
 call_ wcopy, rax
 call_ measure, rdi, 1150, 400
 mf xmm1, xmm0, add, 4.0
 cut right, %$a, xmm1, %$k
 text_ rdi, &%$k, 1150, 400 | RIGHT, &c_faint
 lea rsi, [.keys]
.next:
 cmp word [rsi], 0
 je .out
 call_ measure, rsi, 1100, 600
 mf xmm1, xmm0, add, 12.0
 cut left, %$a, xmm1, %$k
 lf xmm1, 6.0
 call_ ui_plate, &%$k, _, &c_track
 text_ rsi, &%$k, 1100, 600 | CENTER, &c_dim
 cut left, %$a, 7.0, _
 call .on
 call_ measure, rsi, 1150, 400
 mf xmm1, xmm0, add, 18.0
 cut left, %$a, xmm1, %$k
 text_ rsi, &%$k, 1150, 400, &c_faint
 call .on
 jmp .next
.out:
 leave_
; The text after rsi
.on:
 mov rcx, rsi
 call wlen
 lea rsi, [rsi + rax * 2 + 2]
 ret
[section .rdata]
align 2
.keys: dw W("Enter"), 0, W("Paste"), 0, W("Ctrl + Enter"), 0, W("Only copy"), 0, W("Ctrl + P"), 0, W("Keep"), 0
 dw W("Del"), 0, W("Delete"), 0, W("Esc"), 0, W("Close"), 0, 0
__?SECT?__
endproc
; Why rectangle rcx is empty
proc clips_nothing
 local %$r, 16
 begin
 mov rbx, rcx
 call clips_searching
 test eax, eax
 jz .none
 lw r8, "Nothing found"
 call_ ui_empty, rbx, 0xE721, _, &clip_field + FIELD.text
 jmp .out
.none:
 lw rcx, "feeds.clipboard"
 call_ cfg_int, _, 1
 test eax, eax
 jz .off
 lw r9, "What you copy waits here for you"
 lw r8, "Nothing here yet"
 call_ ui_empty, rbx, 0xF0E3
 jmp .out
.off:
 mf xmm3, [rbx + 12], sub, 40.0
 rect_ %$r, [rbx], [rbx + 4], [rbx + 8], xmm3
 lw r9, "You decide that in the settings, under Privacy"
 lw r8, "What you copy is not remembered"
 call_ ui_empty, &%$r, 0xF0E3
 mf xmm3, [rbx + 8], mul, 0.5, add, [rbx], sub, 80.0
 mf xmm4, [rbx + 12], mul, 0.5, add, [rbx + 4], add, 26.0
 rect_ %$r, xmm3, xmm4, 160.0, 32.0
 ; The settings open at the page they showed last; the button leads to this one.
 mov dword [settings_page], PRIVACY
 lw rdx, "Open settings"
 call_ ui_press, &%$r, _, A_PANEL, &panel_settings, 0, 0
.out:
 leave_
endproc

; --- what scrolls ---

proc clips_body
 local %$a, 16
 local %$r, 16
 local %$c, 16
 local %$line, 16
 local %$pins
 begin
 copy_ %$a, p_area
 xor esi, esi
 cmp dword [clip_sort], S_PICTURES
 je .cells
 call clips_pins
 mov [%$pins], rax
.row:
 cmp esi, [clip_n]
 jae .ring
 mov eax, [%$pins]
 test eax, eax
 jz .no_head
 lw rdi, "Kept"
 test esi, esi
 jz .head
 lw rdi, "Recent"
 cmp esi, eax
 jne .no_head
.head:
 cut top, %$a, 28.0, %$r
 inset_ %$r, 6.0, 0.0, %$c
 text_ rdi, &%$c, 1200, 600, &c_faint
.no_head:
 cut top, %$a, 56.0, %$r
 call_ clips_item, rsi
 test rax, rax
 jz .on
 call_ clips_row, rax, &%$r, rsi
.on:
 inc esi
 jmp .row
.cells:
 cmp esi, [clip_n]
 jae .ring
 mov edi, esi
 and edi, COLS - 1
 jnz .cell
 cut top, %$a, 138.0, %$line
.cell:
 lf xmm1, 10.0
 call_ cell, &%$line, COLS, rdi, &%$c
 call_ clips_item, rsi
 test rax, rax
 jz .next
 call_ clips_cell, rax, &%$c, rsi
.next:
 inc esi
 jmp .cells
.ring:
 ; Around the selected one, over everything else
 xorps xmm0, xmm0
 ucomiss xmm0, [clips_at + 8]
 jae .out
 lea rcx, [c_accent]
 lf xmm1, 0.11
 call alpha
 fill_ &clips_at, [clip_corner], rax
 movss xmm1, [clip_corner]
 lf xmm2, 2.0
 call_ p_stroke, &clips_at, _, _, &c_accent
.out:
 leave_
endproc
; Makes the place of item rcx behave: rectangle rdx, r8d: its number in the list, corners xmm3
proc clips_choice
 local %$q
 begin
 mov rbx, rcx
 mov rsi, rdx
 movss [%$q], xmm3
 xor edi, edi
 cmp r8d, [clip_selected]
 jne .spot
 mov edi, 1
 copy_ clips_at, rsi
 mov eax, [%$q]
 mov [clip_corner], eax
.spot:
 call_ spot, rsi, STASH_PASTE, [rbx + ITEM.id], [rbx + ITEM.title], dword [%$q]
 last_ role, ROLE_RADIO
 last_ value, edi
 last_ alt, A_MENU
 lea rdx, [stash_menu]
 last_ altdata, rdx
 leave_
endproc
; Item rcx in rectangle rdx, r8d: its number in the list
proc clips_row
 local %$q, 16
 local %$r, 16
 local %$t, 16
 local %$b, 16
 begin
 mov rbx, rcx
 mov esi, r8d
 inset_ rdx, 2.0, 1.5, %$q
 lf xmm3, 14.0
 call_ clips_choice, rbx, &%$q, rsi
 call_ p_sees, &%$q
 jz .out
 inset_ %$q, 5.0, 0.0, %$r
 cut left, %$r, 44.0, %$t
 middle %$t, 43.0, 43.0, %$b
 lf xmm2, 10.0
 call_ kept_tile, rbx, &%$b
 cut left, %$r, 12.0, _
 cut right, %$r, 5.0, _
 cmp dword [rbx + ITEM.pinned], 0
 je .words
 cut right, %$r, 18.0, %$t
 call_ p_icon, 0xE718, &%$t, 1200, &c_accent
.words:
 mf xmm3, [%$r + 4], add, 8.0
 rect_ %$t, [%$r], xmm3, [%$r + 8], 20.0
 mov r9d, 600
 cmp dword [rbx + ITEM.kind], K_TEXT
 jne .title
 mov r9d, 400
.title:
 text_ [rbx + ITEM.title], &%$t, 1300, _, &c_text
 mf xmm3, [%$r + 4], add, 28.0
 rect_ %$t, [%$r], xmm3, [%$r + 8], 17.0
 call_ kept_facts, rbx, 0
 text_ rax, &%$t, 1150, 400, &c_dim
.out:
 leave_
endproc
; The same as one of several pictures side by side
proc clips_cell
 local %$q, 16
 local %$a, 16
 local %$line, 16
 local %$b, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov edi, r8d
 mf xmm3, [rsi], add, 2.0
 mf xmm4, [rsi + 4], add, 2.0
 mf xmm5, [rsi + 8], sub, 4.0
 mf xmm2, [rsi + 12], sub, 6.0
 rect_ %$q, xmm3, xmm4, xmm5, xmm2
 lf xmm3, 15.0
 call_ clips_choice, rbx, &%$q, rdi
 call_ p_sees, &%$q
 jz .out
 inset_ %$q, 5.0, 5.0, %$a
 cut bottom, %$a, 20.0, %$b
 inset_ %$b, 4.0, 0.0, %$line
 lf xmm2, 11.0
 call_ kept_tile, rbx, &%$a
 cmp dword [rbx + ITEM.pinned], 0
 je .words
 mf xmm3, [%$a], add, [%$a + 8], sub, 25.0
 mf xmm4, [%$a + 4], add, 5.0
 rect_ %$b, xmm3, xmm4, 20.0, 20.0
 lf xmm1, 10.0
 call_ ui_gem, &%$b, _, &c_accent
 call_ p_icon, 0xE718, &%$b, 1000, &c_on_accent
.words:
 call_ stash_ago, [rbx + ITEM.at]
 mov rsi, rax
 call_ measure, rsi, 1100, 400
 mf xmm1, xmm0, add, 3.0
 cut right, %$line, xmm1, %$b
 text_ rsi, &%$b, 1100, 400 | RIGHT, &c_faint
 text_ [rbx + ITEM.title], &%$line, 1150, 400, &c_dim
.out:
 leave_
endproc

; --- a closer look ---

; A tool at the right end of rectangle rcx: icon edx, act r8d, data r9, [fifth] what it does
proc clips_tool
 local %$r, 16
 local %$b, 16
 begin
 mov ebx, edx
 mov esi, r8d
 mov rdi, r9
 cut right, rcx, 36.0, %$r
 middle %$r, 34.0, 34.0, %$b
 call_ ui_icon_button, &%$b, rbx, rsi, rdi, [rbp + 48]
 mov rdx, [rbp + 48]
 last_ tip, rdx
 leave_
endproc
%macro tool_ 3
 lw rax, %2
 call_ clips_tool, &%$line, %1, %3, [rbx + ITEM.id], rax
%endmacro
; Item rcx in rectangle rdx, and all that can be done with it
proc clips_closer
 local %$a, 16
 local %$line, 16
 local %$r, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 call_ ui_card, rsi
 inset_ rsi, 12.0, 12.0, %$a
 cut bottom, %$a, 36.0, %$line
 ; From the right to the left
 tool_ 0xE74D, "Delete", STASH_DELETE
 cmp dword [rbx + ITEM.pinned], 0
 jne .unpin
 tool_ 0xE718, "Keep", STASH_PIN
 jmp .pinned
.unpin:
 tool_ 0xE77A, "Unpin", STASH_PIN
.pinned:
 mov eax, [rbx + ITEM.kind]
 cmp eax, K_CODE
 je .copy
 cmp eax, K_TEXT
 je .link
 tool_ 0xE8B7, "Show in folder", STASH_REVEAL
 cmp dword [rbx + ITEM.kind], K_IMAGE
 jne .copy
 tool_ 0xE70F, "Draw on it", STASH_EDIT
 jmp .copy
.link:
 cmp qword [rbx + ITEM.link], 0
 je .copy
 tool_ 0xE774, "Open link", STASH_OPEN
.copy:
 tool_ 0xE8C8, "Only copy", STASH_COPY
 cut right, %$line, 6.0, _
 lw rdx, "Paste"
 call_ ui_press, &%$line, _, STASH_PASTE, [rbx + ITEM.id], 1, 0
 cut bottom, %$a, 10.0, _
 cut bottom, %$a, 18.0, %$r
 call_ kept_facts, rbx, 1
 text_ rax, &%$r, 1150, 400 | CENTER, &c_dim
 cmp dword [rbx + ITEM.kind], K_TEXT
 je .gap
 cut bottom, %$a, 22.0, %$r
 text_ [rbx + ITEM.title], &%$r, 1400, 600 | CENTER, &c_text
.gap:
 cut bottom, %$a, 8.0, _
 cmp qword [rbx + ITEM.big + PHOTO.path], 0
 je .no_picture
 call_ clips_big, rbx
 test rax, rax
 jz .waiting
 call_ clips_framed, rax, &%$a
 jmp .out
.waiting:
 call_ p_icon, 0xE8B9, &%$a, 3400, &c_faint
 jmp .out
.no_picture:
 cmp dword [rbx + ITEM.kind], K_TEXT
 je .text
 cmp dword [rbx + ITEM.kind], K_FILES
 jne .tile
 cmp dword [rbx + ITEM.files], 1
 ja .files
.tile:
 middle %$a, 96.0, 96.0, %$r
 lf xmm2, 22.0
 call_ kept_tile, rbx, &%$r
 jmp .out
.text:
 call_ clips_written, rbx, &%$a
 jmp .out
.files:
 call_ clips_files, rbx, &%$a
.out:
 leave_
endproc
; As many files of item rcx as rectangle rdx has room for
proc clips_files
 local %$a, 16
 local %$r, 16
 local %$i, 16
 local %$b, 16
 begin
 mov rbx, rcx
 copy_ %$a, rdx
 mov rsi, [rbx + ITEM.text]
 lea rdi, [rbx + ITEM.icons]
 xor r12d, r12d
.next:
 cmp word [rsi], 0
 je .out
 lf xmm0, 30.0
 ucomiss xmm0, [%$a + 12]
 ja .out
 cut top, %$a, 30.0, %$r
 cut left, %$r, 24.0, %$i
 middle %$i, 22.0, 22.0, %$b
 cmp r12d, MOST_ICONS
 jae .name
 call_ kept_icon, rdi, &%$b
.name:
 cut left, %$r, 9.0, _
 mov edx, -1
 call_ stash_leaf, rsi
 text_ rax, &%$r, 1250, 400, &c_text
 call_ wlen, rsi
 lea rsi, [rsi + rax * 2 + 2]
 add rdi, PHOTO_size
 inc r12d
 jmp .next
.out:
 leave_
endproc
; How large picture rcx gets in rectangle rdx: as large as fits, but a small one is not blown up much
; → xmm3 wide, xmm4 high
clips_fitted:
 cvtsi2ss xmm3, dword [rcx]
 cvtsi2ss xmm4, dword [rcx + 4]
 movss xmm2, [rdx + 8]
 divss xmm2, xmm3
 movss xmm5, [rdx + 12]
 divss xmm5, xmm4
 minss xmm2, xmm5
 mfop xmm2, min, 2.0
 mulss xmm3, xmm2
 mulss xmm4, xmm2
 ret
proc clips_framed
 local %$r, 16
 local %$q
 begin
 mov rbx, rcx
 mov rsi, rdx
 call clips_fitted
 cvtss2si eax, xmm3
 cvtss2si ecx, xmm4
 cvtsi2ss xmm3, eax
 cvtsi2ss xmm4, ecx
 middle rsi, xmm3, xmm4, %$r
 mf [%$q], [%$r + 8], min, [%$r + 12], mul, 0.25, min, 12.0
 movss xmm2, [%$q]
 call_ photo_cover, rbx, &%$r
 movss xmm1, [%$q]
 lf xmm2, 1.0
 call_ p_stroke, &%$r, _, _, &c_line
 leave_
endproc
; The text of item rcx as large as it can be in rectangle rdx: a colour, an address, a few words, or the beginning of more
proc clips_written
 local %$w
 local %$h
 local %$a, 16
 local %$r, 16
 local %$b, 16
 local %$t
 begin
 mov rbx, rcx
 mov rsi, rdx
 mf [%$w], [rsi + 8], sub, 24.0
 call_ clips_trimmed, rbx
 mov [%$t], rax
 mov ecx, [rbx + ITEM.rgb]
 cmp ecx, -1
 je .no_colour
 call rgb
 mov rdi, rax
 fill_ rsi, 12.0, rdi
 mov rcx, rdi
 call luminance
 lea rdi, [white]
 lf xmm1, 0.4
 ucomiss xmm0, xmm1
 jbe .on_colour
 lea rdi, [black]
.on_colour:
 text_ [%$t], rsi, 2200, 600 | CENTER, rdi
 jmp .out
.no_colour:
 cmp qword [rbx + ITEM.link], 0
 je .no_link
 movss xmm3, [%$w]
 call_ text_height, [%$t], 1250, 400
 mfop xmm0, min, 120.0
 mfop xmm0, add, 116.0
 movss [%$h], xmm0
 middle rsi, [%$w], [%$h], %$a
 cut top, %$a, 72.0, %$b
 middle %$b, 72.0, 72.0, %$r
 lf xmm2, 20.0
 call_ kept_tile, rbx, &%$r
 cut top, %$a, 16.0, _
 cut top, %$a, 24.0, %$r
 call_ clips_host, [rbx + ITEM.title]
 text_ rax, &%$r, 1700, 600 | CENTER, &c_text
 cut top, %$a, 4.0, _
 call_ p_clip, &%$a
 text_ [%$t], &%$a, 1250, 400 | CENTER | WRAP, &c_accent
 call p_unclip
 jmp .out
.no_link:
 call_ clips_short, [%$t]
 test eax, eax
 jz .long
 ; A few words get the whole place.
 movss xmm3, [%$w]
 call_ text_height, [%$t], 1900, 400
 minss xmm0, [rsi + 12]
 mfop xmm0, add, 2.0
 movss [%$h], xmm0
 middle rsi, [%$w], [%$h], %$a
 text_ [%$t], &%$a, 1900, 400 | CENTER | WRAP, &c_text
 jmp .out
.long:
 inset_ rsi, 3.0, 2.0, %$a
 call_ clips_start, [rbx + ITEM.text]
 mov rdi, rax
 call_ p_clip, &%$a
 text_ rdi, &%$a, 1300, 400 | WRAP, &c_text
 call p_unclip
.out:
 leave_
endproc
; The text of item rcx without the space around it, at most 1600 letters → rax
proc clips_trimmed
 begin
 mov rsi, [rcx + ITEM.text]
.front:
 movzx eax, word [rsi]
 test eax, eax
 jz .begin
 call stash_is_white
 jne .begin
 add rsi, 2
 jmp .front
.begin:
 call_ scratch, 3204
 mov rbx, rax
 mov rdi, rax
 mov ecx, 1600
.next:
 lodsw
 test ax, ax
 jz .back
 stosw
 dec ecx
 jnz .next
.back:
 cmp rdi, rbx
 je .out
 movzx eax, word [rdi - 2]
 call stash_is_white
 jne .out
 sub rdi, 2
 mov word [rdi], 0
 jmp .back
.out:
 mov rax, rbx
 leave_
endproc
; eax: 1 when text rcx is not more than 90 letters in three lines
clips_short:
 xor eax, eax
 mov edx, 1                 ; lines
 xor r8d, r8d               ; letters
.next:
 movzx r9d, word [rcx]
 test r9d, r9d
 jz .end
 add rcx, 2
 cmp r9d, 10
 jne .letter
 inc edx
.letter:
 and r9d, 0xfc00
 cmp r9d, 0xdc00            ; the second half of a pair
 je .next
 inc r8d
 jmp .next
.end:
 cmp r8d, 90
 ja .out
 cmp edx, 3
 ja .out
 inc eax
.out:
 ret
; The beginning of text rcx: without empty lines in front, four spaces for a tab → rax
proc clips_start
 begin
 mov rsi, rcx
.front:
 cmp word [rsi], 10
 je .skip
 cmp word [rsi], 13
 jne .begin
.skip:
 add rsi, 2
 jmp .front
.begin:
 call_ scratch, 3216
 mov rbx, rax
 mov rdi, rax
 lea rdx, [rax + 3200]
.next:
 lodsw
 test ax, ax
 jz .end
 cmp ax, 9
 jne .put
 mov ax, ' '
 stosw
 stosw
 stosw
.put:
 stosw
 cmp rdi, rdx
 jb .next
 mov word [rdx], 0
 jmp .out
.end:
 ; Empty lines at its end would only make it look cut.
 cmp rdi, rbx
 je .out
 mov ax, [rdi - 2]
 cmp ax, 10
 je .back
 cmp ax, 13
 jne .out
.back:
 sub rdi, 2
 mov word [rdi], 0
 jmp .end
.out:
 mov rax, rbx
 leave_
endproc
; The site in address rcx, which has no `https://` in front any more → rax
proc clips_host
 begin
 mov rsi, rcx
 call wlen
 lea ecx, [rax * 2 + 2]
 call scratch
 mov rdi, rax
 mov rbx, rax
.next:
 lodsw
 test ax, ax
 jz .out
 cmp ax, '/'
 je .out
 cmp ax, '?'
 je .out
 cmp ax, '#'
 je .out
 stosw
 jmp .next
.out:
 mov rax, rbx
 leave_
endproc

; --- acts and keys ---

proc clips_act
 begin
 mov rsi, rdx
 cmp ecx, CLIP_SORT
 je .sort
 cmp ecx, A_TYPED
 je .typed
 cmp ecx, A_ENTERED
 je .entered
 cmp ecx, A_KEY
 je .key
 cmp ecx, STASH_COPY
 jb .nothing
 call stash_act
 jmp .out
.sort:
 mov [clip_sort], esi
.typed:
 call clips_first
 mov eax, PAINT
 jmp .out
.entered:
 mov esi, VK_RETURN
.key:
 mov edx, esi
 call clips_key
 jmp .out
.nothing:
 xor eax, eax
.out:
 leave_
endproc
; Key edx, with Ctrl or without → eax: an answer
proc clips_key
 local %$ctrl
 begin
 mov ebx, edx
 inv GetKeyState, VK_CONTROL
 shr eax, 15
 and eax, 1
 mov [%$ctrl], eax
 mov esi, [clip_selected]
 mov edi, 1                 ; a row
 cmp dword [clip_sort], S_PICTURES
 jne .rows
 mov edi, COLS
.rows:
 mov r12d, [clip_n]
 cmp ebx, VK_TAB
 je .tab
 test r12d, r12d
 jz .nothing
 dec r12d                   ; the last one
 cmp ebx, VK_UP
 je .up
 cmp ebx, VK_DOWN
 je .down
 cmp ebx, VK_LEFT
 je .left
 cmp ebx, VK_RIGHT
 je .right
 cmp ebx, VK_PRIOR
 je .page_up
 cmp ebx, VK_NEXT
 je .page_down
 cmp ebx, VK_HOME
 je .home
 cmp ebx, VK_END
 je .end
 cmp ebx, VK_RETURN
 je .enter
 cmp ebx, VK_DELETE
 je .delete
 cmp dword [%$ctrl], 0
 je .nothing
 mov ecx, STASH_PIN
 cmp ebx, VK_P
 je .this
 mov ecx, STASH_COPY
 cmp ebx, VK_C
 je .this
.nothing:
 xor eax, eax
 jmp .out
.enter:
 mov ecx, STASH_PASTE
 mov eax, STASH_COPY
 cmp dword [%$ctrl], 0
 cmovne ecx, eax
 jmp .this
.delete:
 ; It belongs to the search as long as there is something to delete.
 mov eax, [clip_field + FIELD.caret]
 cmp eax, [clip_field + FIELD.n]
 jne .nothing
 mov ecx, STASH_DELETE
.this:
 call_ stash_act, _, [clip_on]
 jmp .out
.tab:
 cmp dword [%$ctrl], 0
 je .nothing
 mov eax, [clip_sort]
 inc eax
 and eax, 3
 mov [clip_sort], eax
 call clips_first
 jmp .paint
.up:
 cmp esi, edi
 jb .go
 sub esi, edi
 jmp .go
.down:
 ; The last row may be a short one.
 mov eax, esi
 xor edx, edx
 div edi
 mov ecx, eax
 mov eax, r12d
 xor edx, edx
 div edi
 cmp ecx, eax
 jae .go
 add esi, edi
 jmp .most
.left:
 cmp edi, 1
 je .nothing
 dec esi
 jmp .least
.right:
 cmp edi, 1
 je .nothing
 inc esi
 jmp .most
.page_up:
 imul edi, edi, PAGE
 sub esi, edi
.least:
 test esi, esi
 jns .go
 xor esi, esi
 jmp .go
.page_down:
 imul edi, edi, PAGE
 add esi, edi
.most:
 cmp esi, r12d
 cmova esi, r12d
 jmp .go
.home:
 cmp dword [%$ctrl], 0
 je .nothing
 xor esi, esi
 jmp .go
.end:
 cmp dword [%$ctrl], 0
 je .nothing
 mov esi, r12d
.go:
 call_ clips_select, rsi
.paint:
 mov eax, PAINT
.out:
 leave_
endproc
; The pointer rests on item rcx (the data of its SPOT) → eax: PAINT when another one is selected now. For the core.
proc clips_point
 begin
 cmp rcx, [clip_on]
 je .nothing
 lea rdx, [clip_ids]
 xor eax, eax
.look:
 cmp eax, [clip_n]
 jae .nothing
 cmp [rdx + rax * 8], rcx
 je .here
 inc eax
 jmp .look
.here:
 call_ clips_select, rax
 mov eax, PAINT
 jmp .out
.nothing:
 xor eax, eax
.out:
 leave_
endproc

; --- a screenshot that was just taken ---

; The item on offer → rax, or 0
global shot_item
shot_item:
 xor eax, eax
 mov rcx, [shot_id]
 test rcx, rcx
 jnz stash_get
 ret
; It is offered as long as it is in the list. After every change of the list, from any thread.
proc shot_look
 begin
 cmp qword [shot_id], 0
 je .out
 call shot_item
 test rax, rax
 jnz .out
 mov qword [shot_id], 0
 call_ changed, TP_NOTES | TP_BAR
.out:
 leave_
endproc
proc shot_open
 begin
 mov dword [shot_shown], 1
 leave_
endproc
proc shot_close
 begin
 mov dword [shot_shown], 0
 call clips_thin
 leave_
endproc
proc shot_size
 local %$h
 begin
 mov rbx, rcx
 ff [rbx], 380.0
 ff [%$h], 216.0            ; when nobody knows its shape
 call shot_item
 test rax, rax
 jz .size
 cmp dword [rax + ITEM.w], 0
 je .size
 cvtsi2ss xmm0, dword [rax + ITEM.h]
 cvtsi2ss xmm1, dword [rax + ITEM.w]
 divss xmm0, xmm1
 mfop xmm0, mul, 360.0
 movss [%$h], xmm0
.size:
 mf xmm0, [%$h], max, 96.0, min, 250.0
 cvtss2si eax, xmm0
 add eax, 68
 cvtsi2ss xmm0, eax
 movss [rbx + 4], xmm0
 leave_
endproc
; The pill, grown to show the screenshot: to be drawn on, kept or deleted
proc shot_draw
 local %$a, 16
 local %$line, 16
 local %$r, 16
 begin
 call shot_item
 test rax, rax
 jz .out
 mov rbx, rax
 inset_ p_area, 10.0, 10.0, %$a
 cut bottom, %$a, 40.0, %$line
 cut bottom, %$a, 8.0, _
 lf xmm1, 18.0
 call_ ui_pool, &%$a, _, &c_well
 call_ clips_big, rbx
 test rax, rax
 jz .spot
 mov rdi, rax
 mov rcx, rax
 lea rdx, [%$a]
 call clips_fitted
 middle %$a, xmm3, xmm4, %$r
 ; Corners like those of the well only when it fills the well
 lf xmm2, 6.0
 mf xmm0, [%$a + 12], sub, 2.0
 ucomiss xmm0, [%$r + 12]
 jae .picture
 mf xmm0, [%$a + 8], sub, 2.0
 ucomiss xmm0, [%$r + 8]
 jae .picture
 lf xmm2, 18.0
.picture:
 call_ photo_cover, rdi, &%$r
.spot:
 ; Light over it would only dull the picture.
 lw r9, "Screenshot: Draw on it"
 call_ spot, &%$a, STASH_EDIT, [rbx + ITEM.id], _, dword [minus]
 last_ alt, A_MENU
 lea rdx, [stash_menu]
 last_ altdata, rdx
%macro button_ 3
 cut right, %$line, 36.0, %$r
 middle %$r, 34.0, 34.0, %$a
 lw rax, %2
 call_ ui_icon_button, &%$a, %1, %3, [rbx + ITEM.id], rax
%endmacro
 button_ 0xE74D, "Delete", STASH_DELETE
 cmp dword [rbx + ITEM.pinned], 0
 jne .unpin
 button_ 0xE718, "Keep", STASH_PIN
 jmp .pinned
.unpin:
 button_ 0xE77A, "Unpin", STASH_PIN
.pinned:
 button_ 0xE8B7, "Show in folder", STASH_REVEAL
 button_ 0xE70F, "Draw on it", STASH_EDIT
 cut left, %$line, 8.0, _
 cut right, %$line, 4.0, _
 mf xmm3, [%$line + 4], add, 3.0
 rect_ %$r, [%$line], xmm3, [%$line + 8], 19.0
 lw rdi, "Drag it anywhere"
 text_ rdi, &%$r, 1300, 600, &c_text
 mf xmm3, [%$line + 4], add, 21.0
 rect_ %$r, [%$line], xmm3, [%$line + 8], 16.0
 text_ [rbx + ITEM.about], &%$r, 1150, 400, &c_dim
.out:
 leave_
endproc
proc shot_act
 begin
 mov ebx, ecx
 cmp ecx, STASH_COPY
 jb .nothing
 call stash_act
 cmp ebx, STASH_DELETE
 je .shut
 cmp ebx, STASH_EDIT
 jne .out
 ; Somebody is drawing on it, so it need not be offered any more.
 mov qword [shot_id], 0
 call_ changed, TP_NOTES | TP_BAR
.shut:
 mov eax, SHUT
 jmp .out
.nothing:
 xor eax, eax
.out:
 leave_
endproc

; --- pictures for comparison ---

proc clips_demo
 begin
 call stash_demo
 call stash_demo_more
 call clips_demo_empty
 leave_
endproc
proc clips_demo_pictures
 begin
 mov dword [clip_sort], S_PICTURES
 call clips_demo
 leave_
endproc
proc clips_demo_search
 begin
 lw rdx, "the"
 call_ field_set, &clip_field
 call clips_demo
 leave_
endproc
proc clips_demo_empty
 begin
 lea rax, [clip_field]
 mov [field_on], rax
 call clips_open
 leave_
endproc
proc shot_demo
 begin
 call stash_demo
 call stash_demo_more
 ; The first one that was taken of the screen
 mov rdx, [stash_now]
 xor ecx, ecx
.look:
 cmp rcx, [rdx + LIST.n]
 jae .out
 mov rax, [rdx + LIST.at + rcx * 8]
 inc ecx
 cmp dword [rax + ITEM.shot], 0
 je .look
 mov rax, [rax + ITEM.id]
 mov [shot_id], rax
 call shot_open
.out:
 leave_
endproc
