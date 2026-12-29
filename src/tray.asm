; The icons of the notification area. Programs send them to whatever window is called `Shell_TrayWnd`; the one made here
; stands in front of Explorer's, keeps a copy, and passes every message on, so Explorer still knows all of them.
; Only `tray_begin` makes that window. Without it there are no icons, and nothing of Windows is touched.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "quick.inc"
extern wcopy, wsame, wlen, free_, release, pool_mark, pool_drain, from_hicon, p_picture, spot, menu_open

struc ICON
.hwnd: resq 1               ; whose it is
.pic: resq 1                ; 0 for none
.guid: resq 2               ; it may be known by this number instead of its window
.uid: resd 1
.callback: resd 1           ; the message it wants to be told clicks with
.version: resd 1
.hidden: resd 1
.serial: resd 1             ; ours; stays the same as long as the icon is there
.pad: resd 1
.tip: resw 132
endstruc
MOST_ICONS equ 128
TIP equ 132                 ; letters

; A request as it travels between processes
struc WIRE
.sign: resd 1
.what: resd 1
.size: resd 1
.hwnd: resd 1
.uid: resd 1
.flags: resd 1
.callback: resd 1
.icon: resd 1
.tip: resw 128
.state: resd 1
.mask: resd 1
.info: resw 256
.version: resd 1
.title: resw 64
.more: resd 1
.guid: resq 2
endstruc
WIRE_SIGN equ 0x34753423
W_ADD equ 0
W_MODIFY equ 1
W_DELETE equ 2
W_VERSION equ 4

; An old-style balloon
struc BALLOON
.hwnd: resq 1
.exe: resw 260              ; the program it is from, or empty
.title: resw 66
.body: resw 258
endstruc

section .bss
global tray_balloon, tray_w
alignb 16
; Held for moments only, by whoever reads or changes what is below.
tray_lock: resq 1
icons: resb ICON_size * MOST_ICONS
gone: resq MOST_ICONS * 2   ; pictures that were painted and are not needed any more; the painter has a part in them
gone_n: resd 1
icons_n: resd 1
serials: resd 1
tray_on: resd 1             ; wanted
tray_alive: resd 1          ; the thread is there
alignb 8
tray_w: resq 1
explorer: resq 1            ; its taskbar
tray_balloon: resq 1        ; the last BALLOON, or 0; TP_NOTES is told
balloons: resb BALLOON_size * 4
balloon_at: resd 1
click_serial: resd 1
tray_pid: resd 1             ; whom the menu of an icon is about
click_time: resq 1
tips: resw TIP * MOST_ICONS ; as they are on the page now

section .text
%macro lock_ 0
 inv AcquireSRWLockExclusive, &tray_lock
%endmacro
%macro unlock_ 0
 inv ReleaseSRWLockExclusive, &tray_lock
%endmacro

; --- the list. All of this with the lock held. ---

; Picture rcx is not needed any more.
proc tray_retire
 begin
 mov rbx, rcx
 test rcx, rcx
 jz .out
 cmp qword [rbx + 8], 0
 je .free
 ; Only the thread that paints may take it apart.
 mov eax, [gone_n]
 cmp eax, MOST_ICONS * 2
 jae .out
 inc dword [gone_n]
 lea rcx, [gone]
 mov [rcx + rax * 8], rbx
 jmp .out
.free:
 call free_
.out:
 leave_
endproc
; Takes icon number ecx out of the list.
proc tray_remove
 begin
 imul ebx, ecx, ICON_size
 mov esi, ecx
 lea rdi, [icons]
 add rdi, rbx
 call_ tray_retire, [rdi + ICON.pic]
 dec dword [icons_n]
 mov ecx, [icons_n]
 sub ecx, esi
 imul ecx, ICON_size / 8
 lea rsi, [rdi + ICON_size]
 rep movsq
 leave_
endproc
; The icon WIRE rcx is about → eax: its number, or -1
proc tray_find
 begin
 mov rbx, rcx
 xor eax, eax
 lea rdx, [icons]
 xor r8d, r8d
 test dword [rbx + WIRE.flags], NIF_GUID
 jz .next
 mov r8, [rbx + WIRE.guid]
 or r8, [rbx + WIRE.guid + 8]
.next:
 cmp eax, [icons_n]
 jae .none
 test r8, r8
 jnz .by_guid
 movsxd rcx, dword [rbx + WIRE.hwnd]
 cmp rcx, [rdx + ICON.hwnd]
 jne .on
 mov ecx, [rbx + WIRE.uid]
 cmp ecx, [rdx + ICON.uid]
 je .out
 jmp .on
.by_guid:
 mov rcx, [rbx + WIRE.guid]
 cmp rcx, [rdx + ICON.guid]
 jne .on
 mov rcx, [rbx + WIRE.guid + 8]
 cmp rcx, [rdx + ICON.guid + 8]
 je .out
.on:
 inc eax
 add rdx, ICON_size
 jmp .next
.none:
 mov eax, -1
.out:
 leave_
endproc
; eax: 1 when pictures rcx and rdx show the same
proc tray_alike
 begin
 xor eax, eax
 test rcx, rcx
 jz .out
 test rdx, rdx
 jz .out
 mov r8, [rcx]              ; both sizes
 cmp r8, [rdx]
 jne .out
 lea rsi, [rcx + PICTURE]
 lea rdi, [rdx + PICTURE]
 mov ecx, r8d
 shr r8, 32
 imul ecx, r8d
 repe cmpsd
 sete al
 movzx eax, al
.out:
 leave_
endproc
; Does what WIRE rcx says, with picture rdx, which this takes over → eax: -1 when there is no such icon, 1 when the list
; looks different now, 0 when not
proc tray_apply
 local %$new
 begin
 mov rbx, rcx
 mov r12, rdx
 xor r13d, r13d             ; whether something has changed
 mov dword [%$new], 0
 call tray_find
 mov esi, eax
 mov ecx, [rbx + WIRE.what]
 cmp ecx, W_DELETE
 je .delete
 cmp ecx, W_VERSION
 je .version
 ja .done
 cmp ecx, W_MODIFY
 ja .done
 jb .add
 test esi, esi
 js .unknown
.add:
 test esi, esi
 jns .there
 mov esi, [icons_n]
 cmp esi, MOST_ICONS
 jae .done                  ; nobody could tell them apart any more
 inc dword [icons_n]
 imul ecx, esi, ICON_size
 lea rdi, [icons]
 add rdi, rcx
 mov r14, rdi
 xor eax, eax
 mov ecx, ICON_size / 8
 rep stosq
 mov rdi, r14
 inc dword [serials]
 mov eax, [serials]
 mov [rdi + ICON.serial], eax
 test dword [rbx + WIRE.flags], NIF_GUID
 jz .new
 copy_ rdi + ICON.guid, rbx + WIRE.guid
.new:
 mov r13d, 1
.there:
 imul ecx, esi, ICON_size
 lea rdi, [icons]
 add rdi, rcx
 ; An icon known by its number may have a new window, because its program was started again.
 movsxd rax, dword [rbx + WIRE.hwnd]
 cmp rax, [rdi + ICON.hwnd]
 je .same_window
 mov [rdi + ICON.hwnd], rax
 mov r13d, 1
.same_window:
 mov eax, [rbx + WIRE.uid]
 cmp eax, [rdi + ICON.uid]
 je .same_uid
 mov [rdi + ICON.uid], eax
 mov r13d, 1
.same_uid:
 test dword [rbx + WIRE.flags], NIF_MESSAGE
 jz .same_message
 mov eax, [rbx + WIRE.callback]
 mov [rdi + ICON.callback], eax
.same_message:
 test dword [rbx + WIRE.flags], NIF_TIP
 jz .same_tip
 call_ wsame, &rdi + ICON.tip, &rbx + WIRE.tip
 test eax, eax
 jnz .same_tip
 call_ wcopy, &rdi + ICON.tip, &rbx + WIRE.tip
 mov r13d, 1
.same_tip:
 test dword [rbx + WIRE.flags], NIF_ICON
 jz .same_picture
 test r12, r12
 jz .same_picture           ; one that cannot be read changes nothing
 call_ tray_alike, [rdi + ICON.pic], r12
 test eax, eax
 jnz .same_picture
 call_ tray_retire, [rdi + ICON.pic]
 mov [rdi + ICON.pic], r12
 xor r12d, r12d
 mov r13d, 1
.same_picture:
 test dword [rbx + WIRE.flags], NIF_STATE
 jz .done
 test dword [rbx + WIRE.mask], NIS_HIDDEN
 jz .done
 mov eax, [rbx + WIRE.state]
 and eax, NIS_HIDDEN
 cmp eax, [rdi + ICON.hidden]
 je .done
 mov [rdi + ICON.hidden], eax
 mov r13d, 1
 jmp .done
.version:
 test esi, esi
 js .unknown
 imul ecx, esi, ICON_size
 lea rdi, [icons]
 mov eax, [rbx + WIRE.version]
 mov [rdi + rcx + ICON.version], eax
 jmp .done
.delete:
 test esi, esi
 js .unknown
 call_ tray_remove, rsi
 mov r13d, 1
 jmp .done
.unknown:
 mov r13d, -1
.done:
 call_ free_, r12           ; nobody has painted it yet
 mov eax, r13d
 leave_
endproc

; --- what comes in ---

; A request: edx bytes at rcx, to which Explorer answered r8 → rax: what the program is answered
proc tray_receive
 local %$w, WIRE_size
 local %$n
 local %$pic
 begin
 mov r12, r8
 mov rsi, rcx
 cmp dword [tray_alive], 0
 je .through
 cmp edx, WIRE.icon + 4
 jb .through
 cmp dword [rsi + WIRE.sign], WIRE_SIGN
 jne .through
 mov eax, WIRE_size
 cmp edx, eax
 cmova edx, eax
 mov [%$n], edx
 ; A copy of which every field can be read. A text or number that did not come whole is as good as none.
 lea rdi, [%$w]
 xor eax, eax
 mov ecx, WIRE_size / 8
 rep stosq
 lea rdi, [%$w]
 mov ecx, edx
 rep movsb
 cmp dword [%$n], WIRE.tip + 256
 jae .tip
 mov word [%$w + WIRE.tip], 0
.tip:
 cmp dword [%$n], WIRE.info + 512
 jae .info
 mov word [%$w + WIRE.info], 0
.info:
 cmp dword [%$n], WIRE.title + 128
 jae .title
 mov word [%$w + WIRE.title], 0
.title:
 cmp dword [%$n], WIRE.guid + 16
 jae .guid
 mov qword [%$w + WIRE.guid], 0
 mov qword [%$w + WIRE.guid + 8], 0
.guid:
 mov word [%$w + WIRE.tip + 254], 0
 mov qword [%$pic], 0
 cmp dword [%$w + WIRE.what], W_MODIFY
 ja .apply
 test dword [%$w + WIRE.flags], NIF_ICON
 jz .apply
 movsxd rcx, dword [%$w + WIRE.icon]
 call from_hicon
 mov [%$pic], rax
.apply:
 lock_
 call_ tray_apply, &%$w, [%$pic]
 mov ebx, eax
 unlock_
 cmp ebx, 1
 jne .balloon
 call_ changed, TP_POWER
.balloon:
 cmp dword [%$w + WIRE.what], W_MODIFY
 ja .answer
 test dword [%$w + WIRE.flags], NIF_INFO
 jz .answer
 cmp word [%$w + WIRE.info], 0
 je .answer
 call_ tray_says, &%$w
.answer:
 xor eax, eax
 test ebx, ebx
 setns al
 jmp .out
.through:
 mov rax, r12
.out:
 leave_
endproc
; Puts the balloon of WIRE rcx where others can see it.
proc tray_says
 begin
 mov rbx, rcx
 mov eax, [balloon_at]
 inc dword [balloon_at]
 and eax, 3
 imul eax, BALLOON_size
 lea rsi, [balloons]
 add rsi, rax
 movsxd rax, dword [rbx + WIRE.hwnd]
 mov [rsi + BALLOON.hwnd], rax
 lea rdi, [rsi + BALLOON.exe]
 call_ tray_owner, rax
 call_ tray_program, rax, rdi
 mov word [rbx + WIRE.info + 510], 0
 call_ wcopy, &rsi + BALLOON.body, &rbx + WIRE.info
 mov word [rbx + WIRE.title + 126], 0
 call_ wcopy, &rsi + BALLOON.title, &rbx + WIRE.title
 mov [tray_balloon], rsi
 call_ changed, TP_NOTES
 leave_
endproc
; Programs that ended without a word leave their icons behind.
proc tray_bury
 begin
 xor esi, esi               ; a number
 xor edi, edi               ; whether one had to go
 lock_
.next:
 cmp esi, [icons_n]
 jae .done
 imul ebx, esi, ICON_size
 lea rax, [icons]
 inv IsWindow, [rax + rbx + ICON.hwnd]
 test eax, eax
 jnz .alive
 call_ tray_remove, rsi
 inc edi
 jmp .next
.alive:
 inc esi
 jmp .next
.done:
 unlock_
 test edi, edi
 jz .out
 call_ changed, TP_POWER
.out:
 leave_
endproc

; The process window rcx belongs to → eax, 0 when it is gone
proc tray_owner
 local %$p
 begin
 mov dword [%$p], 0
 inv GetWindowThreadProcessId, rcx, &%$p
 mov eax, [%$p]
 leave_
endproc
; Where the program of process ecx is → 260 letters at rdx; empty when nobody may know
proc tray_program
 local %$n
 begin
 mov rsi, rdx
 mov word [rsi], 0
 mov r8d, ecx
 inv OpenProcess, 0x1000, 0, r8
 test rax, rax
 jz .out
 mov rbx, rax
 mov dword [%$n], 260
 inv QueryFullProcessImageNameW, rbx, 0, rsi, &%$n
 inv CloseHandle, rbx
.out:
 leave_
endproc

; --- the window ---

; Explorer's own taskbar → rax, or 0
proc tray_explorer
 local %$b, 528
 begin
 inv IsWindow, [explorer]
 test eax, eax
 mov rax, [explorer]
 jnz .out
 inv GetCurrentProcessId
 mov r12d, eax
 xor ebx, ebx
.next:
 lw r8, "Shell_TrayWnd"
 inv FindWindowExW, 0, rbx, r8, 0
 mov rbx, rax
 test rax, rax
 jz .put
 call_ tray_owner, rbx
 cmp eax, r12d
 je .next
 call_ tray_program, rax, &%$b
 call_ wlen, &%$b
 cmp eax, 13
 jb .next
 lea rcx, [%$b + rax * 2 - 26]
 lw rdx, "\explorer.exe"
 inv lstrcmpiW, rcx, rdx
 test eax, eax
 jnz .next
.put:
 mov [explorer], rbx
 mov rax, rbx
.out:
 leave_
endproc
; Passes message edx, r8, r9 on to it → rax: what it answers
proc tray_forward
 local %$answer
 begin
 mov esi, edx
 mov rdi, r8
 mov r12, r9
 mov qword [%$answer], 0
 call tray_explorer
 test rax, rax
 jz .out
 inv SendMessageTimeoutW, rax, rsi, rdi, r12, SMTO_ABORTIFHUNG | SMTO_NOTIMEOUTIFNOTHUNG, 1500, &%$answer
.out:
 mov rax, [%$answer]
 leave_
endproc
proc tray_raise
 begin
 inv SetWindowPos, rcx, -1, 0, 0, 0, 0, 0x13     ; above all; not moved, not made active
 leave_
endproc
; The procedure of our `Shell_TrayWnd`. Windows may call it again while Explorer thinks, so each call has its own part of
; the pool.
proc tray_message
 local %$mark
 local %$out
 begin
 mov rbx, rcx
 mov esi, edx
 mov rdi, r8
 mov r12, r9
 call pool_mark
 mov [%$mark], rax
 mov qword [%$out], 0
 cmp esi, WM_COPYDATA
 je .data
 cmp esi, WM_TIMER
 je .timer
 cmp esi, WM_CLOSE
 je .close
 cmp esi, WM_DESTROY
 je .destroy
 cmp esi, WM_USER
 jae .forward
 inv DefWindowProcW, rbx, rsi, rdi, r12
 mov [%$out], rax
 jmp .done
.forward:
 ; Everything else that programs ask of the taskbar goes to the real one.
 call_ tray_forward, rbx, rsi, rdi, r12
 mov [%$out], rax
 jmp .done
.data:
 call_ tray_forward, rbx, rsi, rdi, r12
 mov [%$out], rax
 test r12, r12
 jz .done
 cmp qword [r12 + COPYDATASTRUCT.dw_data], 1
 jne .done
 mov rcx, [r12 + COPYDATASTRUCT.lp_data]
 test rcx, rcx
 jz .done
 call_ tray_receive, rcx, dword [r12 + COPYDATASTRUCT.cb_data], rax
 mov [%$out], rax
 jmp .done
.timer:
 ; Explorer raises its own window now and then; whoever is in front gets the icons.
 lw rcx, "Shell_TrayWnd"
 inv FindWindowW, rcx, 0
 test rax, rax
 jz .bury
 cmp rax, rbx
 je .bury
 call_ tray_raise, rbx
.bury:
 call tray_bury
 jmp .done
.close:
 inv DestroyWindow, rbx
 jmp .done
.destroy:
 inv PostQuitMessage, 0
.done:
 call_ pool_drain, [%$mark]
 mov rax, [%$out]
 leave_
endproc
; The thread
proc tray_main
 local %$c, WNDCLASSW_size
 local %$m, MSG_size
 begin
 lea rdi, [%$c]
 xor eax, eax
 mov ecx, WNDCLASSW_size / 8
 rep stosq
 lea rax, [tray_message]
 mov [%$c + WNDCLASSW.lpfn_wnd_proc], rax
 lw rdi, "Shell_TrayWnd"
 mov [%$c + WNDCLASSW.lpsz_class_name], rdi
 inv GetModuleHandleW, 0
 mov rsi, rax
 mov [%$c + WNDCLASSW.h_instance], rax
 inv RegisterClassW, &%$c
 inv CreateWindowExW, 0x08000088, rdi, 0, 0x80000000, 0, 0, 0, 0, 0, 0, rsi, 0
 test rax, rax
 jz .gone
 mov rbx, rax
 ; Programs look for the notification area inside.
 lw rdx, "Static"
 inv CreateWindowExW, 0, rdx, 0, 0x40000000, 0, 0, 0, 0, rbx, 0, rsi, 0
 ; Those that run as administrator are allowed to talk to us, and so are the ones below.
 inv ChangeWindowMessageFilterEx, rbx, WM_COPYDATA, MSGFLT_ALLOW, 0
 call_ tray_raise, rbx
 mov [tray_w], rbx
 cmp dword [tray_on], 0
 jne .wanted
 inv PostMessageW, rbx, WM_CLOSE, 0, 0
.wanted:
 inv SetTimer, rbx, 1, 2000, 0
 ; Everybody sends their icons again, as if Explorer had been started again.
 lw rcx, "TaskbarCreated"
 inv RegisterWindowMessageW, rcx
 inv SendNotifyMessageW, 0xffff, rax, 0, 0
.turn:
 inv GetMessageW, &%$m, 0, 0, 0
 cmp eax, 0
 jle .gone
 inv DispatchMessageW, &%$m
 jmp .turn
.gone:
 mov qword [tray_w], 0
 lock_
.next:
 mov ecx, [icons_n]
 test ecx, ecx
 jz .empty
 dec ecx
 call tray_remove
 jmp .next
.empty:
 unlock_
 inv UnregisterClassW, rdi, rsi
 mov dword [tray_alive], 0
 call_ changed, TP_POWER
 leave_
endproc

; Starts to collect the icons. Only for when Smooth takes the place of the taskbar.
proc tray_begin
 begin
 mov dword [tray_on], 1
 cmp dword [tray_alive], 0
 jne .out
 mov dword [tray_alive], 1
 call_ spawn, &tray_main, 0
.out:
 leave_
endproc
; Leaves the icons to Explorer again; it has known all of them the whole time.
proc tray_end
 begin
 mov dword [tray_on], 0
 mov rcx, [tray_w]
 test rcx, rcx
 jz .out
 inv PostMessageW, rcx, WM_CLOSE, 0, 0
 mov ebx, 100
.wait:
 cmp dword [tray_alive], 0
 je .out
 inv Sleep, 2
 dec ebx
 jnz .wait
.out:
 leave_
endproc

; --- for the window of the shell ---

; Zero flag: ICON rdx is not worth showing: hidden, without a picture, or volume, network, battery or notifications,
; which Windows itself puts there. Changes rax.
tray_worth:
 cmp dword [rdx + ICON.hidden], 0
 jne .no
 mov eax, [rdx + ICON.guid]
 sub eax, 0x7820AE73
 cmp eax, 3
 jbe .no
 cmp qword [rdx + ICON.pic], 0
 ret
.no:
 cmp eax, eax
 ret
; → eax: how many icons there are to be shown
proc tray_count
 begin
 lock_
 xor ebx, ebx
 xor esi, esi
 lea rdi, [icons]
.next:
 cmp esi, [icons_n]
 jae .done
 mov rdx, rdi
 call tray_worth
 jz .on
 inc ebx
.on:
 add rdi, ICON_size
 inc esi
 jmp .next
.done:
 unlock_
 mov eax, ebx
 leave_
endproc
; The icons in rows of eight, 42 high, from the top of rectangle rcx, which gets smaller
proc tray_paint
 local %$row, 16
 local %$q, 16
 local %$round
 begin
 mov rbx, rcx
 mov dword [%$round], __float32__(11.0)
 lock_
 ; Now nothing of an earlier picture is in use.
.old:
 mov eax, [gone_n]
 test eax, eax
 jz .fresh
 dec eax
 mov [gone_n], eax
 lea rcx, [gone]
 mov rsi, [rcx + rax * 8]
 call_ release, [rsi + 8]
 call_ free_, rsi
 jmp .old
.fresh:
 xor r12d, r12d             ; shown
 xor r13d, r13d
 lea rdi, [icons]
.next:
 cmp r13d, [icons_n]
 jae .done
 mov rdx, rdi
 call tray_worth
 jz .on
 test r12d, 7
 jnz .same
 cut top, rbx, 42.0, %$row
.same:
 mov r8d, r12d
 and r8d, 7
 xorps xmm1, xmm1
 call_ cell, &%$row, 8, _, &%$q
 middle %$q, 38.0, 38.0, %$q
 ; What it says, on one line. The page needs it longer than the lock is held.
 imul esi, r12d, TIP * 2
 lea rax, [tips]
 add rsi, rax
 xor ecx, ecx
.letter:
 mov ax, [rdi + ICON.tip + rcx * 2]
 test ax, ax
 jz .said
 cmp ax, 13
 je .space
 cmp ax, 10
 jne .plain
.space:
 mov ax, ' '
.plain:
 mov [rsi + rcx * 2], ax
 inc ecx
 jmp .letter
.said:
 mov [rsi + rcx * 2], ax
 test ecx, ecx
 jnz .named
 lw rsi, "App in the background"
.named:
 mov r14d, [rdi + ICON.serial]
 call_ spot, &%$q, Q_TRAY, r14, rsi, dword [%$round]
 last_ alt, Q_TRAY_MENU
 last_ altdata, r14
 last_ tip, rsi
 middle %$q, 20.0, 20.0, %$q
 lf xmm2, 1.0
 call_ p_picture, [rdi + ICON.pic], &%$q
 inc r12d
.on:
 add rdi, ICON_size
 inc r13d
 jmp .next
.done:
 unlock_
 leave_
endproc

; What a click consists of, for icons up to version 2 and for later ones
section .rdata
align 4
tray_left: dd WM_LBUTTONDOWN, WM_LBUTTONUP, NIN_SELECT
tray_right: dd WM_RBUTTONDOWN, WM_RBUTTONUP, WM_CONTEXTMENU
tray_double: dd WM_LBUTTONDBLCLK, WM_LBUTTONUP, 0
section .text
; Tells whoever put it there that the icon with number ecx was clicked where the pointer is. edx: 1 for the right button.
; A second click soon after the first makes a double click, of which the first part is already said.
proc tray_click
 local %$at
 local %$hwnd
 local %$uid
 local %$callback
 local %$version
 begin
 mov ebx, ecx
 mov esi, edx
 mov dword [%$callback], 0
 lock_
 lea rdx, [icons]
 mov ecx, [icons_n]
.find:
 test ecx, ecx
 jz .looked
 cmp [rdx + ICON.serial], ebx
 je .this
 add rdx, ICON_size
 dec ecx
 jmp .find
.this:
 mov rax, [rdx + ICON.hwnd]
 mov [%$hwnd], rax
 mov eax, [rdx + ICON.uid]
 mov [%$uid], eax
 mov eax, [rdx + ICON.callback]
 mov [%$callback], eax
 mov eax, [rdx + ICON.version]
 mov [%$version], eax
.looked:
 unlock_
 lea rdi, [tray_right]
 test esi, esi
 jnz .chosen
 lea rdi, [tray_left]
 inv GetTickCount64
 mov r13, rax
 inv GetDoubleClickTime
 mov ecx, eax
 mov rax, r13
 sub rax, [click_time]
 mov edx, [click_serial]
 mov dword [click_serial], 0
 cmp rax, rcx
 jae .first
 cmp edx, ebx
 jne .first
 lea rdi, [tray_double]
 jmp .chosen
.first:
 mov [click_serial], ebx
 mov [click_time], r13
.chosen:
 cmp dword [%$callback], 0
 je .out
 inv IsWindow, [%$hwnd]
 test eax, eax
 jz .out
 inv GetCursorPos, &%$at
 ; Its menu may come to the front.
 call_ tray_owner, [%$hwnd]
 inv AllowSetForegroundWindow, rax
 call_ tray_tell, [%$hwnd], [%$uid], WM_MOUSEMOVE, [%$at], dword [%$callback], dword [%$version]
 xor ebx, ebx
.next:
 mov r8d, [rdi + rbx * 4]
 test r8d, r8d
 jz .out
 cmp ebx, 2
 jb .tell
 cmp dword [%$version], 3
 jb .out
.tell:
 call_ tray_tell, [%$hwnd], [%$uid], _, [%$at], dword [%$callback], dword [%$version]
 inc ebx
 cmp ebx, 3
 jb .next
.out:
 leave_
endproc
; Tells window rcx about its icon edx: message r8d at place r9 (x below, y above). [fifth]: what it wants to be told with, [sixth]: its
; version. Since version 4 the place comes along, before that only the number of the icon.
proc tray_tell
 begin
 mov eax, [rbp + 48]
 cmp dword [rbp + 56], 4
 jae .place
 mov r9d, r8d
 mov r8d, edx
 jmp .send
.place:
 mov r10, r9
 mov r9d, edx
 shl r9d, 16
 or r9d, r8d
 mov r8d, r10d
 and r8d, 0xffff
 shr r10, 32
 shl r10d, 16
 or r8d, r10d
.send:
 inv SendNotifyMessageW, rcx, rax, r8, r9
 leave_
endproc
; A right click with Shift on the icon with number ecx: a way to end its program, for when it has no menu of its own, or no
; longer → eax: 1 when that menu is open, 0 when the icon should get the click
proc tray_menu_key
 begin
 mov ebx, ecx
 xor esi, esi
 inv GetKeyState, 0x10
 test ax, ax
 jns .out
 lock_
 lea rdx, [icons]
 mov ecx, [icons_n]
.find:
 test ecx, ecx
 jz .looked
 cmp [rdx + ICON.serial], ebx
 je .this
 add rdx, ICON_size
 dec ecx
 jmp .find
.this:
 mov rsi, [rdx + ICON.hwnd]
.looked:
 unlock_
 call_ tray_owner, rsi
 mov esi, eax
 call tray_desktop
 test esi, esi
 jz .out
 cmp eax, esi
 je .out
 mov [tray_pid], esi
 call_ menu_open, &tray_menu
 mov eax, 1
 jmp .done
.out:
 xor eax, eax
.done:
 leave_
endproc
proc tray_menu
 begin
 lw rdx, "End task"
 mov r9d, [tray_pid]
 call_ menu_bad, 0xE71A, _, Q_END
 leave_
endproc
; The process of the desktop → eax. Ending it would take the whole desktop away.
proc tray_desktop
 begin
 inv GetShellWindow
 call_ tray_owner, rax
 leave_
endproc
; Ends process ecx, but never the desktop.
proc tray_end_task
 begin
 mov ebx, ecx
 call tray_desktop
 test ebx, ebx
 jz .out
 cmp eax, ebx
 je .out
 inv OpenProcess, 1, 0, rbx
 test rax, rax
 jz .out
 mov rsi, rax
 inv TerminateProcess, rsi, 1
 inv CloseHandle, rsi
.out:
 leave_
endproc
