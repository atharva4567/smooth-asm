; What is kept, wherever it is shown: its small picture, its rows on Home, its menu, and what can be
; done with it.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "stash.inc"
extern p_area, p_sees, p_icon, p_stroke, p_picture, spot, ui_plate, ui_letter, rgb, measure
extern photo_want, photo_cover, text_height, stash_ago, stash_size_text, stash_leaf
extern stash_now, stash_get, stash_pin, stash_remove, stash_clear, clip_send
extern scratch, wcopy, wjoin, wlen, wkeep, free_, own, open, active_win, panel_clips
extern minus

section .bss
global clip_into
alignb 8
clip_into: resq 1           ; the window that was in front when the list was opened, or 0

section .text
; What is said about item rcx: how long ago, more about it, and with edx = 1 how large its picture is → rax
proc kept_facts
 begin
 mov rbx, rcx
 mov esi, edx
 call_ scratch, 1200
 mov rdi, rax
 call_ stash_ago, [rbx + ITEM.at]
 call_ wcopy, rdi, rax
 mov r12, rax
 mov rax, [rbx + ITEM.about]
 cmp word [rax], 0
 je .size
 lw rdx, " · "
 call_ wcopy, r12
 ; The name of a folder or of a sender; neither is endless.
 inv lstrcpynW, rax, [rbx + ITEM.about], 400
 call_ wlen, rdi
 lea r12, [rdi + rax * 2]
.size:
 test esi, esi
 jz .out
 cmp qword [rbx + ITEM.bytes], 0
 je .out
 call_ stash_size_text, [rbx + ITEM.bytes]
 mov rsi, rax
 lw rdx, " · "
 call_ wcopy, r12
 call_ wcopy, rax, rsi
.out:
 mov rax, rdi
 leave_
endproc
; The picture of PHOTO rcx as a whole in rectangle rdx, or the first letter of its file until it is there
proc kept_icon
 begin
 mov rbx, rcx
 mov rsi, rdx
 call_ p_sees, rsi
 jz .out
 call_ photo_want, rbx
 test rax, rax
 jz .letter
 lf xmm2, 1.0
 call_ p_picture, rax, rsi
 jmp .out
.letter:
 cmp qword [rbx + PHOTO.path], 0
 je .out
 mov edx, -1
 call_ stash_leaf, [rbx + PHOTO.path]
 call_ ui_letter, rax, rsi
.out:
 leave_
endproc
; The small picture of item rcx in rectangle rdx, corners xmm2: itself, its icon, its colour, or a sign
proc kept_tile
 local %$q
 local %$r, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 movss [%$q], xmm2
 call_ p_sees, rsi
 jz .out
 mov edi, 0xE8B9
 cmp qword [rbx + ITEM.small + PHOTO.path], 0
 je .no_picture
 call_ photo_want, &rbx + ITEM.small
 test rax, rax
 jz .sign
 movss xmm2, [%$q]
 call_ photo_cover, rax, rsi
 jmp .edge
.no_picture:
 mov eax, [rbx + ITEM.kind]
 cmp eax, K_FILES
 je .file
 mov edi, 0xE8D7
 cmp eax, K_CODE
 je .sign
 mov ecx, [rbx + ITEM.rgb]
 cmp ecx, -1
 je .words
 call rgb
 fill_ rsi, [%$q], rax
.edge:
 movss xmm1, [%$q]
 lf xmm2, 1.0
 call_ p_stroke, rsi, _, _, &c_line
 jmp .out
.words:
 mov edi, 0xE8D2
 cmp qword [rbx + ITEM.link], 0
 je .sign
 mov edi, 0xE71B
 jmp .sign
.file:
 mf xmm3, [rsi + 12], mul, 0.74, min, 34.0
 middle rsi, xmm3, xmm3, %$r
 call_ kept_icon, &rbx + ITEM.icons, &%$r
 jmp .out
.sign:
 movss xmm1, [%$q]
 call_ ui_plate, rsi, _, &c_track
 mf xmm0, [rsi + 12], mul, 0.4, min, 22.0
 mfop xmm0, mul, 100.0
 cvtss2si r8d, xmm0
 call_ p_icon, rdi, rsi, _, &c_dim
.out:
 leave_
endproc

; --- on Home ---

; Rows of 46 and two buttons below them
proc stash_rows
 local %$a, 16
 local %$r, 16
 local %$two, 16
 local %$c, 16
 local %$q
 begin
 copy_ %$a, p_area
 mov rbx, [stash_now]
 test rbx, rbx
 jz .buttons
 xor esi, esi
.next:
 cmp rsi, [rbx + LIST.n]
 jae .buttons
 cut top, %$a, 46.0, %$r
 call_ kept_row, [rbx + LIST.at + rsi * 8], &%$r
 inc esi
 jmp .next
.buttons:
 mf xmm3, [%$a + 8], min, 340.0
 middle %$a, xmm3, 28.0, %$two
 lf xmm1, 8.0
 call_ cell, &%$two, 2, 0, &%$c
 lw rdx, "Show everything"
 call_ ui_press, &%$c, _, A_PANEL, &panel_clips, 2, 0
 lf xmm1, 8.0
 call_ cell, &%$two, 2, 1, &%$c
 lw rdx, "Clear everything"
 call_ ui_press, &%$c, _, STASH_CLEAR, 0, 2, 0
 leave_
endproc
; Item rcx in rectangle rdx, which gets used up
proc kept_row
 local %$i, 16
 local %$b, 16
 local %$q
 begin
 mov rbx, rcx
 mov rsi, rdx
 call_ p_sees, rsi
 jz .out
 mf xmm3, [rsi + 4], add, 1.0
 mf xmm4, [rsi + 12], sub, 2.0
 rect_ %$i, [rsi], xmm3, [rsi + 8], xmm4
 lw rcx, "Copy: "
 call_ wjoin, _, [rbx + ITEM.title]
 mov r9, rax
 mov dword [%$q], __float32__(12.0)
 call_ spot, &%$i, STASH_COPY, [rbx + ITEM.id], _, dword [%$q]
 last_ alt, A_MENU
 lea rdx, [stash_menu]
 last_ altdata, rdx
 cut left, rsi, 6.0, _
 cut left, rsi, 34.0, %$i
 middle %$i, 34.0, 34.0, %$b
 lf xmm2, 9.0
 call_ kept_tile, rbx, &%$b
 cut left, rsi, 10.0, _
 cut right, rsi, 30.0, %$i
 middle %$i, 28.0, 28.0, %$b
 lw rax, "Delete"
 call_ ui_icon_button, &%$b, 0xE711, STASH_DELETE, [rbx + ITEM.id], rax
 cmp dword [rbx + ITEM.pinned], 0
 je .when
 cut right, rsi, 20.0, %$i
 call_ p_icon, 0xE718, &%$i, 1200, &c_accent
.when:
 cut right, rsi, 58.0, %$i
 call_ stash_ago, [rbx + ITEM.at]
 text_ rax, &%$i, 1150, 400 | RIGHT, &c_faint
 cut right, rsi, 8.0, _
 cmp dword [rbx + ITEM.kind], K_CODE
 je .code
 text_ [rbx + ITEM.title], rsi, 1300, 400, &c_text
 jmp .out
.code:
 mf xmm3, [rsi + 4], add, 5.0
 rect_ %$i, [rsi], xmm3, [rsi + 8], 20.0
 text_ [rbx + ITEM.title], &%$i, 1400, 600, &c_text
 mf xmm3, [rsi + 4], add, 24.0
 rect_ %$i, [rsi], xmm3, [rsi + 8], 16.0
 text_ [rbx + ITEM.about], &%$i, 1150, 400, &c_dim
.out:
 leave_
endproc

; --- its menu ---

; For A_MENU: `menu_data` is the number of the item that was clicked.
proc stash_menu
 begin
 lea rax, [stash_act]
 mov [menu_to], rax
 mov rsi, [menu_data]
 mov rcx, rsi
 call stash_get
 test rax, rax
 jz .out
 mov rbx, rax
%macro choice_ 3
 lw rdx, %2
 call_ menu_item, %1, _, %3, rsi
%endmacro
 choice_ 0xE77F, "Paste", STASH_PASTE
 choice_ 0xE8C8, "Copy", STASH_COPY
 cmp dword [rbx + ITEM.pinned], 0
 jne .unpin
 choice_ 0xE718, "Keep", STASH_PIN
 jmp .pinned
.unpin:
 choice_ 0xE77A, "Unpin", STASH_PIN
.pinned:
 call menu_line
 mov eax, [rbx + ITEM.kind]
 cmp eax, K_CODE
 je .delete
 cmp eax, K_TEXT
 je .text
 choice_ 0xE8A7, "Open", STASH_OPEN
 cmp dword [rbx + ITEM.kind], K_IMAGE
 jne .folder
 choice_ 0xE70F, "Draw on it", STASH_EDIT
.folder:
 choice_ 0xE8B7, "Show in folder", STASH_REVEAL
 jmp .line
.text:
 cmp qword [rbx + ITEM.link], 0
 je .delete
 choice_ 0xE774, "Open link", STASH_OPEN
.line:
 call menu_line
.delete:
 lw rdx, "Delete"
 call_ menu_bad, 0xE74D, _, STASH_DELETE, rsi
.out:
 leave_
endproc

; --- what can be done with it ---

; ecx: one of the STASH_ acts, rdx: number of the item → eax: an answer
proc stash_act
 begin
 mov esi, ecx
 mov rdi, rdx
 cmp ecx, STASH_CLEAR
 je .clear
 mov rcx, rdx
 call stash_get
 test rax, rax
 jz .nothing
 mov rbx, rax
 cmp esi, STASH_COPY
 je .copy
 cmp esi, STASH_PIN
 je .pin
 cmp esi, STASH_DELETE
 je .delete
 cmp esi, STASH_PASTE
 je .paste
 cmp esi, STASH_REVEAL
 je .reveal
 cmp esi, STASH_EDIT
 je .edit
 cmp esi, STASH_OPEN
 je .open
.nothing:
 xor eax, eax
 jmp .out
.clear:
 call stash_clear
 jmp .lay
.pin:
 call_ stash_pin, rdi
 jmp .lay
.delete:
 call_ stash_remove, rdi
.lay:
 mov eax, LAY
 jmp .out
.copy:
 call_ clip_send, 0, rdi, 0
 jmp .shut
.paste:
 mov r8, [clip_into]
 test r8, r8
 jnz .into
 mov r8, [active_win]
.into:
 call_ clip_send, 1, rdi, _
 jmp .shut
.reveal:
 cmp dword [demo_on], 0
 jne .shut
 lw rcx, '/select,"'
 call_ wjoin, _, [rbx + ITEM.text]
 lw rdx, '"'
 call_ wjoin, rax
 mov r9, rax
 lw r8, "explorer.exe"
 inv ShellExecuteW, 0, 0, _, _, 0, 1
 jmp .shut
.edit:
 cmp dword [demo_on], 0
 jne .shut
 call_ wkeep, [rbx + ITEM.text]
 call_ spawn, &kept_draw_on, rax
 jmp .shut
.open:
 cmp dword [demo_on], 0
 jne .shut
 mov rcx, [rbx + ITEM.link]
 test rcx, rcx
 cmovz rcx, [rbx + ITEM.text]
 call open
.shut:
 mov eax, SHUT
.out:
 leave_
endproc
; Opens picture rcx where it can be drawn on: in the Snipping Tool, or in whatever changes pictures here.
proc kept_draw_on
 local %$m
 local %$i
 local %$list
 local %$pid
 begin
 mov rbx, rcx
 mov qword [%$m], 0
 mov qword [%$i], 0
 mov qword [%$list], 0
 inv CoCreateInstance, &ApplicationActivationManager, 0, 0x17, &IID_IApplicationActivationManager, &%$m
 failed .other
 call_ own, [%$m]
 inv SHCreateItemFromParsingName, rbx, 0, &IID_IShellItem, &%$i
 failed .other
 call_ own, [%$i]
 inv SHCreateShellItemArrayFromShellItem, [%$i], &IID_IShellItemArray, &%$list
 failed .other
 call_ own, [%$list]
 lw r9, "open"
 lw rdx, "Microsoft.ScreenSketch_8wekyb3d8bbwe!App"
 com [%$m], IApplicationActivationManager.activate_for_file, _, [%$list], _, &%$pid
 test eax, eax
 jns .out
.other:
 lw rdx, "edit"
 inv ShellExecuteW, 0, rdx, rbx, 0, 0, 1
.out:
 call_ free_, rbx
 leave_
endproc
