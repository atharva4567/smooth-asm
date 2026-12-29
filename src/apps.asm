; Installed apps, recent files, what is pinned to the Windows taskbar, and the thread that fetches
; pictures for all of them. The thread works on its own; it only ever adds things that are finished.
%include "macros.inc"
%include "model.inc"
extern own, query, alloc, scratch, wkeep, wsame, wstarts, wlen, wjoin, wcopy, icon, shell_name, is_path, thread_init, pool_mark, pool_drain, free_, wfind

MOST_APPS equ 1024
M_APPS equ 0x8001           ; the lists are there
M_PICTURE equ 0x8002        ; a picture has come

section .bss
global wake, extra, extra_n, told
alignb 8
wake: resq 1                ; set when there are pictures to be fetched
teller: resq 1              ; the window to be told
extra: resb REC_size * 64   ; programs that are open but not in the list of apps
found: resq 1               ; the list in the making
extra_n: resd 1
found_n: resd 1
told: resd 1                ; a message about pictures is on its way

section .text
; Takes over a text of the shell's, rcx → rax: a copy that stays
proc take
 begin
 mov rbx, rcx
 call wkeep
 mov rsi, rax
 inv CoTaskMemFree, rbx
 mov rax, rsi
 leave_
endproc
; Property rdx of item rcx → rax: a text that stays, or 0
proc prop
 local %$t
 begin
 com rcx, IShellItem2.get_string, rdx, &%$t
 failed .none
 mov rcx, [%$t]
 test rcx, rcx
 jz .none
 call take
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; eax: 1 when text rcx ends like one of a manual or a web link
proc no_app
 begin
 mov rbx, rcx
 test rcx, rcx
 jz .no
 lw rdx, "http"
 call wstarts
 test eax, eax
 jnz .out
 mov rcx, rbx
 call wlen
 lea rsi, [rbx + rax * 2]
 mov rdi, rax
 lea r12, [.ends]
.next:
 movzx eax, word [r12]
 test eax, eax
 jz .no
 cmp rdi, rax
 jb .on
 add eax, eax
 mov rcx, rsi
 sub rcx, rax
 inv lstrcmpiW, rcx, &r12 + 2
 test eax, eax
 jz .yes
.on:
 add r12, 16
 jmp .next
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
[section .rdata]
align 2
.ends:
%macro ending 1
%%a: dw %strlen(%1), __utf16__(%1)
 times 16 - ($ - %%a) db 0
%endmacro
 ending ".url"
 ending ".chm"
 ending ".txt"
 ending ".pdf"
 ending ".html"
 ending ".htm"
 ending ".rtf"
 dw 0
__?SECT?__
endproc

; Everything in the list of Start → `apps`
proc list_apps
 local %$o
 local %$i
 local %$t
 local %$mark
 begin
 mov ecx, REC_size * MOST_APPS
 call alloc
 mov [found], rax
 mov dword [found_n], 0
 inv SHGetKnownFolderItem, &FOLDERID_AppsFolder, 0, 0, &IID_IShellItem, &%$o
 failed .done
 call_ own, [%$o]
 com rax, IShellItem.bind_to_handler, 0, &BHID_EnumItems, &IID_IEnumShellItems, &%$o
 failed .done
 call_ own, [%$o]
 mov rsi, rax
.next:
 call pool_mark
 mov [%$mark], rax
 mov qword [%$i], 0
 com rsi, IEnumShellItems.next, 1, &%$i, 0
 test eax, eax
 jnz .done
 cmp qword [%$i], 0
 je .done
 call_ own, [%$i]
 mov rdi, rax
 mov eax, [found_n]
 cmp eax, MOST_APPS
 jae .done
 imul ebx, eax, REC_size
 add rbx, [found]
 com rdi, IShellItem.get_display_name, dword [.parsing], &%$t
 failed .skip
 call_ take, [%$t]
 mov [rbx + REC.id], rax
 com rdi, IShellItem.get_display_name, 0, &%$t
 failed .skip
 call_ take, [%$t]
 mov [rbx + REC.name], rax
 call_ query, rdi, &IID_IShellItem2
 test rax, rax
 jz .kept
 call_ prop, rax, &PKEY_Link_TargetParsingPath
 mov [rbx + REC.target], rax
 call_ no_app, rax
 test eax, eax
 jnz .skip
 call_ no_app, [rbx + REC.id]
 test eax, eax
 jnz .skip
.kept:
 inc dword [found_n]
.skip:
 call_ pool_drain, [%$mark]
 jmp .next
.done:
 call sort_apps
 mov rax, [found]
 mov [apps], rax
 mov eax, [found_n]
 mov [apps_n], eax
 leave_
[section .rdata]
align 4
.parsing: dd SIGDN_PARENTRELATIVEPARSING
__?SECT?__
endproc
; By name. Windows gives them nearly in order, so putting each in its place is quick.
proc sort_apps
 local %$one, REC_size
 begin
 mov r12, [found]
 mov esi, 1
.next:
 cmp esi, [found_n]
 jge .out
 imul edi, esi, REC_size
 add rdi, r12
 movups xmm0, [rdi]
 movups xmm1, [rdi + 16]
 mov rax, [rdi + 32]
 movups [%$one], xmm0
 movups [%$one + 16], xmm1
 mov [%$one + 32], rax
 mov ebx, esi
.back:
 test ebx, ebx
 jz .put
 inv lstrcmpiW, [rdi - REC_size + REC.name], [%$one + REC.name]
 cmp eax, 0
 jle .put
 movups xmm0, [rdi - REC_size]
 movups xmm1, [rdi - REC_size + 16]
 mov rax, [rdi - REC_size + 32]
 movups [rdi], xmm0
 movups [rdi + 16], xmm1
 mov [rdi + 32], rax
 sub rdi, REC_size
 dec ebx
 jmp .back
.put:
 movups xmm0, [%$one]
 movups xmm1, [%$one + 16]
 mov rax, [%$one + 32]
 movups [rdi], xmm0
 movups [rdi + 16], xmm1
 mov [rdi + 32], rax
 inc esi
 jmp .next
.out:
 leave_
endproc

; The app that is called rcx, or whose program that is → rax: REC, or 0
proc app_of
 begin
 mov rsi, rcx
 test rcx, rcx
 jz .none
 cmp word [rcx], 0
 je .none
 mov rbx, [apps]
 mov edi, [apps_n]
.next:
 test edi, edi
 jz .none
 inv lstrcmpiW, [rbx + REC.id], rsi
 test eax, eax
 jz .this
 mov rax, [rbx + REC.target]
 test rax, rax
 jz .on
 inv lstrcmpiW, rax, rsi
 test eax, eax
 jz .this
.on:
 add rbx, REC_size
 dec edi
 jmp .next
.this:
 mov rax, rbx
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc

; What is pinned to the Windows taskbar, in its order → `pins`. In the registry: one byte, a length, a
; list of item ids, again and again; 0xFF ends them.
proc list_pins
 extern cfg_get, scratch, wcopy
 local %$n
 local %$i
 local %$t
 begin
 ; Once something has been pinned here, that list counts.
 lw rcx, "bar.pins"
 call cfg_get
 test rax, rax
 jz .taskbar
 mov rsi, rax
 call_ wlen, rsi
 lea ecx, [rax * 2 + 2]
 call scratch
 mov rbx, rax
 call_ wcopy, rbx, rsi
.word:
 mov rcx, rbx
.end:
 movzx eax, word [rbx]
 test eax, eax
 jz .last
 add rbx, 2
 cmp eax, '|'
 jne .end
 mov word [rbx - 2], 0
.last:
 mov edi, eax
 call app_of
 test rax, rax
 jz .on
 mov ecx, [pins_n]
 cmp ecx, 32
 jae .out
 lea rdx, [pins]
 mov [rdx + rcx * 8], rax
 inc dword [pins_n]
.on:
 test edi, edi
 jnz .word
 jmp .out
.taskbar:
 mov dword [%$n], 0
 lw rdx, "Software\Microsoft\Windows\CurrentVersion\Explorer\Taskband"
 lw r8, "Favorites"
 mov rcx, 0xffffffff80000001
 inv RegGetValueW, rcx, rdx, r8, 0xffff, 0, 0, &%$n
 test eax, eax
 jnz .out
 mov ecx, [%$n]
 add ecx, 16
 call scratch
 mov rbx, rax
 lw rdx, "Software\Microsoft\Windows\CurrentVersion\Explorer\Taskband"
 lw r8, "Favorites"
 mov rcx, 0xffffffff80000001
 inv RegGetValueW, rcx, rdx, r8, 0xffff, 0, rbx, &%$n
 test eax, eax
 jnz .out
 mov esi, [%$n]
 add rsi, rbx               ; the end
.next:
 lea rax, [rbx + 5]
 cmp rax, rsi
 ja .out
 cmp byte [rbx], 0xff
 je .out
 mov edi, [rbx + 1]
 add rax, rdi
 cmp rax, rsi
 ja .out
 lea r12, [rbx + 5]
 mov rbx, rax
 ; Only lists whose own chain of lengths ends inside: the shell walks it without looking.
 mov rcx, r12
.link:
 lea rax, [rcx + 2]
 cmp rax, rbx
 ja .next
 movzx eax, word [rcx]
 test eax, eax
 jz .whole
 cmp eax, 2
 jb .next
 add rcx, rax
 jmp .link
.whole:
 inv SHCreateItemFromIDList, r12, &IID_IShellItem2, &%$i
 failed .next
 call_ own, [%$i]
 mov rdi, rax
 call_ prop, rdi, &PKEY_AppUserModel_ID
 test rax, rax
 jz .target
 call_ app_of, rax
 test rax, rax
 jnz .add
.target:
 call_ prop, rdi, &PKEY_Link_TargetParsingPath
 call_ app_of, rax
 test rax, rax
 jnz .add
 com rdi, IShellItem.get_display_name, dword [.path], &%$t
 failed .next
 call_ take, [%$t]
 call_ app_of, rax
 test rax, rax
 jz .next
.add:
 mov ecx, [pins_n]
 cmp ecx, 32
 jae .out
 lea rdx, [pins]
 mov [rdx + rcx * 8], rax
 inc dword [pins_n]
 jmp .next
.out:
 leave_
[section .rdata]
align 4
.path: dd SIGDN_FILESYSPATH
__?SECT?__
endproc

; The files used last → `recent`
MOST_LINKS equ 32
proc list_recent
 local %$dir, 600
 local %$found, 592
 local %$h
 local %$times, MOST_LINKS * 8
 local %$names, MOST_LINKS * 8
 local %$n
 local %$i
 begin
 mov dword [%$n], 0
 lw rcx, "%APPDATA%\Microsoft\Windows\Recent\"
 inv ExpandEnvironmentStringsW, rcx, &%$dir, 300
 lw rdx, "*.lnk"
 lea rcx, [%$dir]
 call wjoin
 inv FindFirstFileW, rax, &%$found
 cmp rax, -1
 je .out
 mov [%$h], rax
.file:
 ; the newest first
 mov rbx, [%$found + 20]
 mov esi, [%$n]
 cmp esi, MOST_LINKS
 jb .room
 dec esi
 cmp rbx, [%$times + rsi * 8]
 jbe .on
.room:
 test esi, esi
 jz .put
 cmp rbx, [%$times + rsi * 8 - 8]
 jbe .put
 cmp esi, MOST_LINKS
 jae .lower
 mov rax, [%$times + rsi * 8 - 8]
 mov [%$times + rsi * 8], rax
 mov rax, [%$names + rsi * 8 - 8]
 mov [%$names + rsi * 8], rax
.lower:
 dec esi
 jmp .room
.put:
 cmp esi, MOST_LINKS
 jae .on
 mov [%$times + rsi * 8], rbx
 lea rcx, [%$dir]
 lea rdx, [%$found + 44]
 call wjoin
 mov [%$names + rsi * 8], rax
 cmp dword [%$n], MOST_LINKS
 jae .on
 inc dword [%$n]
.on:
 inv FindNextFileW, [%$h], &%$found
 test eax, eax
 jnz .file
 inv FindClose, [%$h]
 xor esi, esi
.link:
 cmp esi, [%$n]
 jae .out
 cmp dword [recent_n], 6
 jae .out
 inv SHCreateItemFromParsingName, [%$names + rsi * 8], 0, &IID_IShellItem2, &%$i
 failed .next
 call_ own, [%$i]
 call_ prop, rax, &PKEY_Link_TargetParsingPath
 mov rdi, rax
 test rax, rax
 jz .next
 ; Do not wake a sleeping network share just to list it.
 call_ is_path, rdi
 test eax, eax
 jz .next
 cmp word [rdi], '\'
 je .next
 inv GetFileAttributesW, rdi
 test eax, 0x10             ; a folder, or not there: then every bit is set
 jnz .next
 xor ebx, ebx
.known:
 cmp ebx, [recent_n]
 jae .new
 imul eax, ebx, REC_size
 lea rcx, [recent]
 mov rcx, [rcx + rax + REC.id]
 inv lstrcmpiW, rcx, rdi
 test eax, eax
 jz .next
 inc ebx
 jmp .known
.new:
 imul ebx, ebx, REC_size
 lea rcx, [recent]
 add rbx, rcx
 mov [rbx + REC.id], rdi
 inv PathFindFileNameW, rdi
 mov [rbx + REC.name], rax
 inc dword [recent_n]
.next:
 inc esi
 jmp .link
.out:
 leave_
endproc

; Fetches the picture of REC rcx if nobody has yet.
proc fetch
 local %$mark
 begin
 mov rbx, rcx
 cmp qword [rbx + REC.state], 0
 jne .out
 mov qword [rbx + REC.state], 1
 call pool_mark
 mov [%$mark], rax
 call_ icon, [rbx + REC.id], dword [icon_px]
 test rax, rax
 jz .none
 mov [rbx + REC.pic], rax
 mov qword [rbx + REC.state], 2
 ; One message for all that come before it is read
 mov eax, 1
 xchg [told], eax
 test eax, eax
 jnz .none
 inv PostMessageW, [teller], M_PICTURE, 0, 0
.none:
 call_ pool_drain, [%$mark]
.out:
 leave_
endproc
section .bss
global icon_px
icon_px: resd 1
section .text
; Pictures for edx records from rcx on
proc fetch_all
 begin
 mov rbx, rcx
 mov esi, edx
.next:
 test esi, esi
 jz .out
 call_ fetch, rbx
 add rbx, REC_size
 dec esi
 jmp .next
.out:
 leave_
endproc

; The thread itself
proc worker
 begin
 call thread_init
 inv CoInitializeEx, 0, 2
 inv SetThreadPriority, -2, -1
 call list_apps
 call list_pins
 call list_recent
 inv PostMessageW, [teller], M_APPS, 0, 0
 xor ebx, ebx
.pin:
 cmp ebx, [pins_n]
 jae .rest
 lea rcx, [pins]
 call_ fetch, [rcx + rbx * 8]
 inc ebx
 jmp .pin
.rest:
 call_ fetch_all, &extra, dword [extra_n]
 call_ fetch_all, &recent, dword [recent_n]
 call_ fetch_all, [apps], dword [apps_n]
.wait:
 inv WaitForSingleObject, [wake], -1
 call_ fetch_all, &extra, dword [extra_n]
 jmp .wait
 leave_
endproc
; Starts it; window rcx is told.
proc apps_begin
 begin
 mov [teller], rcx
 inv CreateEventW, 0, 0, 0, 0
 mov [wake], rax
 inv CreateThread, 0, 0, &worker, 0, 0, 0
 leave_
endproc

; Starts app or opens file, address or folder rcx.
proc open
 begin
 mov rsi, rcx
 ; An address, or a program of Windows itself such as `taskmgr.exe`, goes as it is.
 xor eax, eax
 xor ecx, ecx
.look:
 movzx edx, word [rsi + rcx * 2]
 test edx, edx
 jz .looked
 inc ecx
 cmp edx, ':'
 je .plain
 cmp edx, '\'
 jne .look
 inc eax
 jmp .look
.looked:
 test eax, eax
 jnz .app
 cmp ecx, 5
 jb .app
 lw rdx, ".exe"
 call_ wsame, &rsi + rcx * 2 - 8
 test eax, eax
 jz .app
.plain:
 mov rax, rsi
 jmp .go
.app:
 call_ shell_name, rsi
.go:
 lw rdx, "open"
 inv ShellExecuteW, 0, rdx, rax, 0, 0, 1
 leave_
endproc
