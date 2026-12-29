; Open windows, whose they are, and the buttons of the bar they make.
%include "macros.inc"
%include "model.inc"
extern app_of, own, query, wkeep, wsame, extra, extra_n, wake, scratch, wstarts, free_

section .bss
global wins, wins_n, known_n
alignb 8
wins: resb WIN_size * MOST_OPEN ; front to back
wins_n: resd 1
alignb 8
known: resq 2 * MOST_OPEN   ; whose a window was the last time: HWND, REC
known_n: resd 1

section .text
; Text rdx is the class of window rcx → eax
proc class_is
 local %$c, 256
 begin
 mov rbx, rdx
 inv GetClassNameW, rcx, &%$c, 128
 lea rcx, [%$c]
 mov rdx, rbx
 call wsame
 leave_
endproc
; Would the taskbar show window rcx? → eax
proc on_taskbar
 local %$v
 begin
 mov rbx, rcx
 inv IsWindowVisible, rbx
 test eax, eax
 jz .no
 inv GetWindowLongW, rbx, -20
 test eax, 0x40000          ; it asks to be there
 jnz .maybe
 test eax, 0x08000080       ; a tool window, or one that never gets the keyboard
 jnz .no
 inv GetWindow, rbx, 4
 test rax, rax
 jnz .no
.maybe:
 lw rdx, "ITaskList_Deleted"
 inv GetPropW, rbx, rdx
 test rax, rax
 jnz .no
 mov dword [%$v], 0
 inv DwmGetWindowAttribute, rbx, 14, &%$v, 4
 cmp dword [%$v], 0
 jne .no
%macro never 1
 lw rdx, %1
 call_ class_is, rbx
 test eax, eax
 jnz .no
%endmacro
 never "Shell_TrayWnd"
 never "Shell_SecondaryTrayWnd"
 never "Progman"
 never "WorkerW"
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc

; Whose window rcx is → rax: REC
proc owner
 local %$pid
 local %$n
 local %$o
 local %$value, 24
 local %$path, 1040
 begin
 mov rbx, rcx
 ; What the window says itself
 mov word [%$path], 0
 inv SHGetPropertyStoreForWindow, rbx, &IID_IPropertyStore, &%$o
 failed .process
 call_ own, [%$o]
 mov rsi, rax
 mov qword [%$value], 0
 com rsi, IPropertyStore.get_value, &PKEY_AppUserModel_ID, &%$value
 failed .process
 inv PropVariantToStringAlloc, &%$value, &%$o
 failed .clear
 call_ app_of, [%$o]
 mov rdi, rax
 inv CoTaskMemFree, [%$o]
 inv PropVariantClear, &%$value
 test rdi, rdi
 mov rax, rdi
 jnz .out
 jmp .process
.clear:
 inv PropVariantClear, &%$value
.process:
 inv GetWindowThreadProcessId, rbx, &%$pid
 ; Store apps live inside a frame that belongs to someone else.
 lw rdx, "ApplicationFrameWindow"
 call_ class_is, rbx
 test eax, eax
 jz .ask
 lw r8, "Windows.UI.Core.CoreWindow"
 inv FindWindowExW, rbx, 0, r8, 0
 test rax, rax
 jz .ask
 inv GetWindowThreadProcessId, rax, &%$pid
.ask:
 inv OpenProcess, 0x1000, 0, dword [%$pid]
 test rax, rax
 jz .unknown
 mov rsi, rax
 mov dword [%$n], 512
 inv GetApplicationUserModelId, rsi, &%$n, &%$path
 test eax, eax
 jnz .exe
 call_ app_of, &%$path
 mov rdi, rax
 test rax, rax
 jnz .close
.exe:
 mov dword [%$n], 512
 mov word [%$path], 0
 inv QueryFullProcessImageNameW, rsi, 0, &%$path, &%$n
 inv PathFindFileNameW, &%$path
 lw rdx, "explorer.exe"
 inv lstrcmpiW, rax, rdx
 lea rcx, [%$path]
 test eax, eax
 jnz .path
 lw rcx, "Microsoft.Windows.Explorer"
.path:
 call app_of
 mov rdi, rax
.close:
 inv CloseHandle, rsi
 mov rax, rdi
 test rax, rax
 jnz .out
.unknown:
 ; A program that is in no list goes by its path.
 mov rsi, [apps]
 cmp word [%$path], 0
 je .nameless
 lea rsi, [extra]
 mov edi, [extra_n]
.same:
 test edi, edi
 jz .new
 inv lstrcmpiW, [rsi + REC.id], &%$path
 test eax, eax
 mov rax, rsi
 jz .out
 add rsi, REC_size
 dec edi
 jmp .same
.nameless:
 lea rax, [nobody]
 jmp .out
.new:
 lea rax, [nobody]
 cmp dword [extra_n], 64
 jae .out
 call_ wkeep, &%$path
 mov [rsi + REC.id], rax
 inv PathFindFileNameW, rax
 call_ wkeep, rax
 mov [rsi + REC.name], rax
 inv PathRemoveExtensionW, rax
 inc dword [extra_n]
 inv SetEvent, [wake]
 mov rax, rsi
.out:
 leave_
[section .data]
align 8
nobody: dq .id, .id, 0, 1, 0
.id: dw __utf16__("?"), 0
__?SECT?__
endproc

proc each_window
 local %$title, 256
 begin
 mov rbx, rcx
 mov esi, [wins_n]
 cmp esi, MOST_OPEN
 jae .out
 call on_taskbar
 test eax, eax
 jz .out
 inv GetWindowTextW, rbx, &%$title, 128
 test eax, eax
 jz .out
 imul esi, WIN_size
 lea rax, [wins]
 add rsi, rax
 mov [rsi + WIN.hwnd], rbx
 lea rcx, [rsi + WIN.title]
 lea rdx, [%$title]
 call wcopy
 lea rdi, [known]
 mov ecx, [known_n]
.look:
 test ecx, ecx
 jz .ask
 cmp [rdi], rbx
 mov rax, [rdi + 8]
 je .have
 add rdi, 16
 dec ecx
 jmp .look
.ask:
 call_ owner, rbx
.have:
 mov [rsi + WIN.rec], rax
 inc dword [wins_n]
.out:
 mov eax, 1
 leave_
extern wcopy
endproc
; All windows somebody would look for → `wins`
proc list_wins
 begin
 mov dword [wins_n], 0
 inv EnumWindows, &each_window, 0
 ; Only who is still there is remembered.
 mov ecx, [wins_n]
 mov [known_n], ecx
 lea rsi, [wins]
 lea rdi, [known]
.next:
 test ecx, ecx
 jz .out
 mov rax, [rsi + WIN.hwnd]
 mov [rdi], rax
 mov rax, [rsi + WIN.rec]
 mov [rdi + 8], rax
 add rsi, WIN_size
 add rdi, 16
 dec ecx
 jmp .next
.out:
 leave_
endproc

; The button of REC rcx, a new one at the end if there is none; edx: it is a pin → rax: TASK, or 0
proc button
 extern list_has
 begin
 test rcx, rcx
 jz .full
 mov rsi, rcx
 mov edi, edx
 lw rcx, "bar.hidden_apps"
 call_ list_has, _, [rsi + REC.id]
 test eax, eax
 jnz .full
 mov rcx, rsi
 mov edx, edi
 lea rax, [tasks]
 mov ebx, [tasks_n]
.look:
 test ebx, ebx
 jz .new
 cmp [rax + TASK.rec], rcx
 je .this
 add rax, TASK_size
 dec ebx
 jmp .look
.new:
 cmp dword [tasks_n], 64
 jae .full
 inc dword [tasks_n]
 mov [rax + TASK.rec], rcx
 mov dword [rax + TASK.pinned], 0
 mov dword [rax + TASK.n], 0
.this:
 or [rax + TASK.pinned], edx
 jmp .out
.full:
 xor eax, eax
.out:
 leave_
endproc
; Works out the buttons → eax: 1 when they are not as before
proc arrange
 local %$before
 begin
 call mix_up
 mov [%$before], rax
 call list_wins
 inv GetForegroundWindow
 inv GetAncestor, rax, 3
 mov [active_win], rax
 ; Nobody has windows until they are found.
 lea rax, [tasks]
 mov ecx, [tasks_n]
.clear:
 test ecx, ecx
 jz .pins
 mov dword [rax + TASK.n], 0
 add rax, TASK_size
 dec ecx
 jmp .clear
.pins:
 xor esi, esi
.pin:
 cmp esi, [pins_n]
 jae .windows
 lea rcx, [pins]
 call_ button, [rcx + rsi * 8], 1
 inc esi
 jmp .pin
.windows:
 ; New ones from the back, because older windows are there; then all from the front.
 mov esi, [wins_n]
.old:
 dec esi
 js .own
 imul eax, esi, WIN_size
 lea rcx, [wins]
 call_ button, [rcx + rax + WIN.rec], 0
 jmp .old
.own:
 xor esi, esi
.window:
 cmp esi, [wins_n]
 jae .drop
 imul edi, esi, WIN_size
 lea rcx, [wins]
 add rdi, rcx
 call_ button, [rdi + WIN.rec], 0
 test rax, rax
 jz .next
 mov ecx, [rax + TASK.n]
 cmp ecx, MOST_WINS
 jae .next
 mov rdx, [rdi + WIN.hwnd]
 mov [rax + TASK.win + rcx * 8], rdx
 inc dword [rax + TASK.n]
.next:
 inc esi
 jmp .window
.drop:
 ; Closed, and not pinned: gone
 lea rsi, [tasks]
 mov rdi, rsi
 mov ebx, [tasks_n]
 xor edx, edx
.keep:
 test ebx, ebx
 jz .kept
 mov eax, [rsi + TASK.n]
 or eax, [rsi + TASK.pinned]
 jz .gone
 push rsi
 mov ecx, TASK_size / 8
 rep movsq
 pop rsi
 inc edx
.gone:
 add rsi, TASK_size
 dec ebx
 jmp .keep
.kept:
 mov [tasks_n], edx
 call mix_up
 cmp rax, [%$before]
 setne al
 movzx eax, al
 leave_
endproc
; A number that is another one when the buttons look different → rax
proc mix_up
 begin
 lea rsi, [tasks]
 mov ecx, [tasks_n]
 imul ecx, TASK_size / 8
 mov rax, [active_win]
 mov rdx, 0x9e3779b97f4a7c15
.next:
 test ecx, ecx
 jz .out
 xor rax, [rsi]
 imul rax, rdx
 rol rax, 23
 add rsi, 8
 dec ecx
 jmp .next
.out:
 leave_
endproc

; Brings window rcx to the front.
proc to_front
 begin
 mov rbx, rcx
 inv IsIconic, rbx
 test eax, eax
 jz .front
 inv ShowWindowAsync, rbx, 9
.front:
 inv GetLastActivePopup, rbx
 inv SetForegroundWindow, rax
 leave_
endproc
; A click on button rcx: opens the app, brings its window to the front, puts it away, or goes to the
; next one.
proc click_task
 extern open
 begin
 mov rbx, rcx
 mov ecx, [rbx + TASK.n]
 test ecx, ecx
 jnz .windows
 mov rax, [rbx + TASK.rec]
 call_ open, [rax + REC.id]
 jmp .out
.windows:
 mov rax, [active_win]
 xor edx, edx
.look:
 cmp rax, [rbx + TASK.win + rdx * 8]
 je .front
 inc edx
 cmp edx, ecx
 jb .look
 call_ to_front, [rbx + TASK.win]
 jmp .out
.front:
 cmp ecx, 1
 jne .next
 inv ShowWindowAsync, rax, 6
 jmp .out
.next:
 ; The one used longest ago, so that every one gets its turn
 call_ to_front, [rbx + TASK.win + rcx * 8 - 8]
.out:
 leave_
endproc
