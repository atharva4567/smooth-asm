; Hiding the taskbar of Windows, and always being able to bring it back.
;
; Before anything is hidden the state it was in is written to a file. As long as that file exists the taskbar is ours to
; restore: at the end, by the guard, which is a second tiny process that waits for the first one to end, or by the next start.
%include "macros.inc"
%include "float.inc"
extern cfg_int, cfg_get, cfg_is, own_file, own_dir, file_read, file_write, wlen, wcopy, wint, pool_mark, pool_drain, tray_owner, tray_program, tray_begin, tray_end
extern whole, k, show_w
MOST_BARS equ 16

section .bss
alignb 8
bars: resq MOST_BARS
bars_n: resd 1
strip: resd 1               ; a place along the edge is reserved
replaced: resd 1            ; the taskbar has been replaced by this copy
note_byte: resd 1
section .text

; The taskbars of Explorer → `bars`, eax: how many. The window of our own that collects the icons has the same name and must
; not be touched.
proc taskbar_find
 local %$b, 528
 begin
 mov dword [bars_n], 0
 inv GetCurrentProcessId
 mov r12d, eax
 lw rsi, "Shell_TrayWnd"
.kind:
 xor ebx, ebx
.next:
 inv FindWindowExW, 0, rbx, rsi, 0
 mov rbx, rax
 test rax, rax
 jz .done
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
 mov eax, [bars_n]
 cmp eax, MOST_BARS
 jae .done
 inc dword [bars_n]
 lea rcx, [bars]
 mov [rcx + rax * 8], rbx
 jmp .next
.done:
 lw rax, "Shell_SecondaryTrayWnd"
 cmp rsi, rax
 mov rsi, rax
 jne .kind
 mov eax, [bars_n]
 leave_
endproc
; Tells Windows ecx about APPBARDATA rdx, which is emptied first but for window r8 → eax
proc taskbar_blank
 begin
 mov rdi, rcx
 xor eax, eax
 mov ecx, APPBARDATA_size / 8
 rep stosq
 mov dword [rdi - APPBARDATA_size], APPBARDATA_size
 mov [rdi - APPBARDATA_size + APPBARDATA.h_wnd], rdx
 leave_
endproc
; Asks Explorer ecx about APPBARDATA rdx → eax. Windows finds it by the name of its window and puts the question where only
; that program can read it, so the window of ours that has the same name steps back for as long as this takes.
proc appbar
 extern tray_w
 begin
 mov ebx, ecx
 mov rsi, rdx
 mov rdi, [tray_w]
 test rdi, rdi
 jz .ask
 inv SetWindowPos, rdi, 1, 0, 0, 0, 0, 0x13
.ask:
 inv SHAppBarMessage, rbx, rsi
 mov rbx, rax
 test rdi, rdi
 jz .out
 inv SetWindowPos, rdi, -1, 0, 0, 0, 0, 0x13
.out:
 mov rax, rbx
 leave_
endproc
; Whether the taskbar hides by itself → eax: ABS_ bits
proc taskbar_state
 local %$d, APPBARDATA_size
 begin
 call_ taskbar_blank, &%$d, 0
 call_ appbar, ABM_GETSTATE, &%$d
 leave_
endproc
; That state becomes ecx.
proc taskbar_set
 local %$d, APPBARDATA_size
 begin
 mov ebx, ecx
 call taskbar_find
 test eax, eax
 jz .out
 call_ taskbar_blank, &%$d, [bars]
 mov [%$d + APPBARDATA.l_param], rbx
 call_ appbar, ABM_SETSTATE, &%$d
.out:
 leave_
endproc
proc taskbar_note
 begin
 lw rcx, "taskbar.txt"
 call own_file
 leave_
endproc
; Is it ours to restore? → eax
proc taskbar_hidden
 begin
 call taskbar_note
 inv GetFileAttributesW, rax
 cmp eax, -1
 setne al
 movzx eax, al
 leave_
endproc
proc taskbar_hide
 begin
 call taskbar_hidden
 test eax, eax
 jnz .cover
 call taskbar_state
 add eax, '0'
 mov [note_byte], eax
 call taskbar_note
 call_ file_write, rax, &note_byte, 1
 test eax, eax
 jz .out                    ; it could not be brought back, so it stays
 call_ taskbar_set, ABS_AUTOHIDE
.cover:
 call taskbar_cover
.out:
 leave_
endproc
; Hides what Explorer has shown again.
proc taskbar_cover
 begin
 call taskbar_hidden
 test eax, eax
 jz .out
 call taskbar_find
 mov esi, eax
 lea rdi, [bars]
.next:
 test esi, esi
 jz .out
 mov rbx, [rdi]
 add rdi, 8
 dec esi
 inv IsWindowVisible, rbx
 test eax, eax
 jz .next
 ; Not waiting: if Explorer hangs, the bar must not hang with it.
 inv ShowWindowAsync, rbx, 0
 jmp .next
.out:
 leave_
endproc
; Puts everything back. Safe at any time, from any process.
proc taskbar_restore
 local %$n
 begin
 call taskbar_note
 mov r12, rax
 call_ file_read, r12, &%$n
 test rax, rax
 jz .out
 mov r13d, ABS_ALWAYSONTOP  ; what hides nothing, when the file makes no sense
 movzx eax, byte [rax]
 sub eax, '0'
 cmp eax, 3
 ja .bars
 mov r13d, eax
.bars:
 ; Without Explorer there is nothing to show. It is going to start with a visible taskbar; the file stays for later.
 call taskbar_find
 mov esi, eax
 test eax, eax
 jz .out
 ; Forgotten first: nobody must hide it again.
 inv DeleteFileW, r12
 lea rdi, [bars]
.next:
 inv ShowWindow, [rdi], 8
 add rdi, 8
 dec esi
 jnz .next
 call_ taskbar_set, r13
.out:
 leave_
endproc
; One that hides by itself can come back stuck in view until the pointer passes over it. For when things have calmed down.
proc taskbar_settle
 begin
 call taskbar_state
 mov ebx, eax
 test eax, ABS_AUTOHIDE
 jz .out
 call taskbar_hidden
 test eax, eax
 jnz .out
 call_ taskbar_set, ABS_ALWAYSONTOP
 call_ taskbar_set, rbx
.out:
 leave_
endproc

; --- the place along the edge ---

proc strip_free
 local %$d, APPBARDATA_size
 begin
 cmp dword [strip], 0
 je .out
 mov dword [strip], 0
 call_ taskbar_blank, &%$d, [show_w]
 call_ appbar, ABM_REMOVE, &%$d
.out:
 leave_
endproc
; Keeps maximised windows off the bar.
proc strip_take
 local %$d, APPBARDATA_size
 begin
 call_ taskbar_blank, &%$d, [show_w]
 cmp dword [strip], 0
 jne .there
 mov dword [strip], 1
 mov dword [%$d + APPBARDATA.u_callback_message], 0x8020
 call_ appbar, ABM_NEW, &%$d
.there:
 mov dword [%$d + APPBARDATA.u_edge], ABE_BOTTOM
 movups xmm0, [whole]
 movups [%$d + APPBARDATA.rc], xmm0
 mf xmm0, [k], mul, 58.0
 cvtss2si ecx, xmm0
 mov eax, [whole + 12]
 sub eax, ecx
 mov [%$d + APPBARDATA.rc + 4], eax
 ; It is not asked for: the place of the bar is fixed, only that it is kept free matters.
 call_ appbar, ABM_SETPOS, &%$d
 leave_
endproc

; --- what the settings want ---

; Is the taskbar to be replaced? → eax
proc taskbar_wanted
 begin
 lw rcx, "general.replace_taskbar"
 call_ cfg_int, _, 1
 leave_
endproc
; At the start, and after every change of the settings
proc taskbar_news
 begin
 call taskbar_wanted
 test eax, eax
 jz .give_back
 mov dword [replaced], 1
 call taskbar_hide
 call tray_begin
 lw rcx, "bar.reserve_space"
 call_ cfg_int, _, 1
 test eax, eax
 jz .free
 lw rcx, "bar.hide"
 call cfg_get
 test rax, rax
 jz .take
 lw rcx, "bar.hide"
 lw rdx, "never"
 call cfg_is
 test eax, eax
 jz .free
.take:
 call strip_take
 jmp .out
.free:
 call strip_free
 jmp .out
.give_back:
 call taskbar_end
.out:
 leave_
endproc
proc taskbar_end
 begin
 cmp dword [replaced], 0
 je .out
 mov dword [replaced], 0
 call strip_free
 call tray_end
 call taskbar_restore
.out:
 leave_
endproc
; Explorer has started again: its new taskbar knows nothing about the old one, nor about our place.
proc taskbar_again
 begin
 cmp dword [replaced], 0
 je .out
 call taskbar_hidden
 test eax, eax
 jz .out
 call_ taskbar_set, ABS_AUTOHIDE
 call taskbar_cover
 cmp dword [strip], 0
 je .out
 call strip_free
 call strip_take
.out:
 leave_
endproc

; --- the guard ---

; Starts this program with word rcx, number edx and flags r8d.
proc guard_run
 local %$line, 1400
 local %$si, 104
 local %$pi, 24
 begin
 mov rsi, rcx
 mov r12d, edx
 mov r13d, r8d
 mov word [%$line], '"'
 inv GetModuleFileNameW, 0, &%$line + 2, 600
 lea rbx, [%$line + 2 + rax * 2]
 mov dword [rbx], '"' | ' ' << 16
 mov word [rbx + 4], 0
 test rsi, rsi
 jz .start
 call_ wcopy, &rbx + 4, rsi
 mov word [rax], ' '
 call_ wint, &rax + 2, r12
.start:
 lea rdi, [%$si]
 xor eax, eax
 mov ecx, 13
 rep stosq
 mov dword [%$si], 104
 lea rbx, [%$si]
 lea rdi, [%$pi]
 inv CreateProcessW, 0, &%$line, 0, 0, 0, r13, 0, 0, rbx, rdi
 test eax, eax
 jz .out
 inv CloseHandle, [%$pi]
 inv CloseHandle, [%$pi + 8]
 mov eax, 1
.out:
 leave_
endproc
; A process of its own, that closing a console or the end of whoever started us does not take along.
proc guard_alone
 begin
 mov rbx, rcx
 mov esi, edx
 call_ guard_run, rbx, rsi, 0x01000208
 test eax, eax
 jnz .out
 call_ guard_run, rbx, rsi, 0x208
.out:
 leave_
endproc
proc guard_start
 begin
 inv GetCurrentProcessId
 lw rcx, "--guard"
 call_ guard_alone, _, rax
 leave_
endproc
; The guard is started by a process that ends at once. That way it belongs to nobody, and "End process tree" does not
; reach it.
proc guard_detach
 begin
 mov edx, ecx
 lw rcx, "--watch"
 call guard_alone
 leave_
endproc
; Is there a copy that shows the bar? → eax
proc guard_running
 begin
 lw rcx, "SmoothAsmInput"
 inv FindWindowW, rcx, 0
 test rax, rax
 setnz al
 movzx eax, al
 leave_
endproc
; Waits for process ecx to end. However that happens, the taskbar comes back.
proc guard_watch
 local %$code
 local %$mark
 begin
 inv OpenProcess, 0x101000, 0, rcx
 mov rbx, rax
 test rax, rax
 jnz .wait
 call taskbar_restore
 jmp .out
.wait:
 ; Holds almost nothing in memory while it waits.
 inv GetCurrentProcess
 inv SetProcessWorkingSetSize, rax, -1, -1
 inv GetTickCount64
 mov rsi, rax
 inv WaitForSingleObject, rbx, -1
 mov dword [%$code], 0
 inv GetExitCodeProcess, rbx, &%$code
 inv CloseHandle, rbx
 inv GetTickCount64
 sub rax, rsi
 mov rsi, rax
 ; The next copy may be there already. It looks after the taskbar itself.
 call guard_running
 test eax, eax
 jnz .out
 call taskbar_restore
 inv Sleep, 2000
 call guard_running
 test eax, eax
 jnz .out
 call taskbar_settle
 ; Comes back after a crash, but not in circles, and not when somebody ended it on purpose.
 cmp dword [%$code], 0xC0000000
 jb .explorer
 cmp rsi, 60000
 jbe .explorer
 call_ guard_run, 0, 0, 0
 jmp .out
.explorer:
 ; Explorer itself may be down, or just starting: until there is a taskbar to give back.
 mov edi, 600
.again:
 call pool_mark
 mov [%$mark], rax
 call taskbar_hidden
 test eax, eax
 jz .out
 call guard_running
 test eax, eax
 jnz .out
 inv Sleep, 1000
 call taskbar_restore
 call_ pool_drain, [%$mark]
 dec edi
 jnz .again
.out:
 leave_
endproc
; What the command line rdx, of ecx words, wants from the guard → eax: 1 when that was all
proc guard_asked
 extern wsame
 begin
 mov rbx, rdx
 mov esi, ecx
 xor eax, eax
 cmp esi, 2
 jb .out
 lw rdx, "--restore"
 call_ wsame, [rbx + 8]
 test eax, eax
 jz .others
 call taskbar_restore
 mov eax, 1
 jmp .out
.others:
 cmp esi, 3
 jb .no
 ; The number
 mov rcx, [rbx + 16]
 xor edi, edi
.digit:
 movzx eax, word [rcx]
 sub eax, '0'
 cmp eax, 9
 ja .number
 imul edi, edi, 10
 add edi, eax
 add rcx, 2
 jmp .digit
.number:
 lw rdx, "--guard"
 call_ wsame, [rbx + 8]
 test eax, eax
 jz .watch
 call_ guard_detach, rdi
 mov eax, 1
 jmp .out
.watch:
 lw rdx, "--watch"
 call_ wsame, [rbx + 8]
 test eax, eax
 jz .no
 call_ guard_watch, rdi
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
