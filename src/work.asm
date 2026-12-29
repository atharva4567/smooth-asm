; Threads, news between them and the window, files, and what waiting for Windows Runtime takes.
%include "macros.inc"
%define WORK_OWN
%include "panel.inc"
extern thread_init, pool_mark, pool_drain, alloc, free_, scratch, own, query, hs, wkeep, wlen, wjoin, wcopy, release

section .bss
alignb 8
folder: resq 1
section .text

; What a new thread does: its pool, Windows Runtime, then the procedure
proc thread_main
 begin
 mov rbx, rcx
 call thread_init
 inv RoInitialize, 1
 mov rcx, [rbx + 8]
 call [rbx]
 call_ pool_drain, 0
 xor eax, eax
 leave_
endproc
; Runs procedure rcx with rdx on a thread of its own. The thread has a pool and must drain it itself when it goes on forever.
proc spawn
 begin
 mov rbx, rcx
 mov rsi, rdx
 call_ alloc, 16
 mov [rax], rbx
 mov [rax + 8], rsi
 inv CreateThread, 0, 0, &thread_main, rax, 0, 0
 inv CloseHandle, rax
 leave_
endproc
; Tells the window that the things in ecx (TP_ bits) have changed. From any thread; what it is about has to be in place before.
proc changed
 begin
 mov rbx, [input_w]
 test rbx, rbx
 jz .out
 mov esi, ecx
 inv PostMessageW, rbx, 0x8004, rsi, 0
.out:
 leave_
endproc

; --- Windows Runtime ---

; Face rdx (a GUID) of the class called rcx → rax, 0 if it is not there. Belongs to the pool.
proc ro_statics
 local %$o
 begin
 mov rsi, rdx
 mov qword [%$o], 0
 call hs
 inv RoGetActivationFactory, rax, rsi, &%$o
 test eax, eax
 js .no
 call_ own, [%$o]
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Waits for operation rcx, at most edx milliseconds → eax: 1 when it worked
proc ro_wait
 local %$state
 begin
 mov esi, edx
 call_ query, rcx, &.async
 test rax, rax
 jz .no
 mov rbx, rax
.look:
 mov dword [%$state], 0
 com rbx, 56, &%$state
 failed .no
 mov eax, [%$state]
 cmp eax, 1
 je .out
 ja .no
 inv Sleep, 5
 sub esi, 5
 jg .look
.no:
 xor eax, eax
.out:
 leave_
[section .rdata]
align 4
.async: dd 0x36
 dw 0, 0
 db 0xC0, 0, 0, 0, 0, 0, 0, 0x46
__?SECT?__
endproc
; What IAsyncOperation rcx came to, after at most edx milliseconds → rax: an object of the pool, or 0. The operation is the caller's to give back.
proc ro_result
 local %$o
 begin
 mov rbx, rcx
 call ro_wait
 test eax, eax
 jz .no
 mov qword [%$o], 0
 com rbx, 64, &%$o
 failed .no
 call_ own, [%$o]
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Text of HSTRING rcx, which is given back → rax: until the end of the turn
proc from_hs
 begin
 mov rbx, rcx
 inv WindowsGetStringRawBuffer, rbx, 0
 mov rsi, rax
 call_ wlen, rsi
 lea rcx, [rax * 2 + 2]
 call scratch
 mov rdi, rax
 call_ wcopy, rdi, rsi
 inv WindowsDeleteString, rbx
 mov rax, rdi
 leave_
endproc

; --- files ---

; Where this program keeps its things, with a stroke at the end → rax
proc own_dir
 local %$b, 600
 begin
 mov rax, [folder]
 test rax, rax
 jnz .out
 lw rcx, "LOCALAPPDATA"
 inv GetEnvironmentVariableW, rcx, &%$b, 260
 lw rdx, "\SmoothAsm"
 call_ wjoin, &%$b
 mov rbx, rax
 inv CreateDirectoryW, rbx, 0
 lw rdx, "\"
 call_ wjoin, rbx
 call_ wkeep, rax
 mov [folder], rax
.out:
 leave_
endproc
; The place of file rcx among them → rax, until the end of the turn
proc own_file
 begin
 mov rbx, rcx
 call own_dir
 call_ wjoin, rax, rbx
 leave_
endproc
; All of file rcx → rax: bytes until the end of the turn, two zeros after them; 0 if it cannot be read. rdx: where the number of bytes goes, or 0
proc file_read
 local %$n
 local %$got
 begin
 mov r12, rdx
 xor esi, esi
 inv CreateFileW, rcx, 0x80000000, 7, 0, 3, 0x80, 0
 cmp rax, -1
 je .out
 mov rbx, rax
 inv GetFileSizeEx, rbx, &%$n
 mov rcx, [%$n]
 cmp rcx, 64 << 20
 ja .shut
 add rcx, 4
 call scratch
 mov rsi, rax
 mov dword [%$got], 0
 inv ReadFile, rbx, rsi, dword [%$n], &%$got, 0
 test r12, r12
 jz .shut
 mov eax, [%$got]
 mov [r12], rax
.shut:
 inv CloseHandle, rbx
.out:
 mov rax, rsi
 leave_
endproc
; Writes r8d bytes at rdx to file rcx, first beside it, then in its place → eax: 1 when it worked
proc file_write
 local %$did
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov edi, r8d
 lw rdx, ".new"
 call_ wjoin, rbx
 mov r12, rax
 inv CreateFileW, r12, 0x40000000, 0, 0, 2, 0x80, 0
 cmp rax, -1
 je .no
 mov r13, rax
 inv WriteFile, r13, rsi, rdi, &%$did, 0
 mov r14d, eax
 inv CloseHandle, r13
 test r14d, r14d
 jz .no
 inv MoveFileExW, r12, rbx, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; UTF-16 text rcx as UTF-8 → rax, until the end of the turn, edx: its length
proc to_utf8
 begin
 mov rbx, rcx
 inv WideCharToMultiByte, 65001, 0, rbx, -1, 0, 0, 0, 0
 mov esi, eax
 lea ecx, [rax + 4]
 call scratch
 mov rdi, rax
 inv WideCharToMultiByte, 65001, 0, rbx, -1, rdi, rsi, 0, 0
 mov rax, rdi
 lea edx, [rsi - 1]
 leave_
endproc
; edx bytes of UTF-8 at rcx → rax: UTF-16 with a zero, until the end of the turn
proc from_utf8
 begin
 mov rbx, rcx
 mov esi, edx
 lea ecx, [rdx * 2 + 4]
 call scratch
 mov rdi, rax
 test esi, esi
 jz .out
 lea eax, [rsi + 1]
 inv MultiByteToWideChar, 65001, 0, rbx, rsi, rdi, rax
.out:
 mov rax, rdi
 leave_
endproc
