; Memory, texts and objects. Texts are UTF-16 with a zero at the end, the way Windows wants them.
;
; The pool: objects, texts and memory that belong to nobody are given back at the end of the turn.
%define OWN_STACK
%include "macros.inc"

section .bss
heap: resq 1
pool_slot: resd 1           ; where a thread keeps its pool; every thread has one
alignb 8
global ticks_per_ms
ticks_per_ms: resq 1        ; a double

; Windows makes a stack grow page by page. rax: how much is wanted; keeps everything.
; A pool: entries (an address, its lowest bit set for plain memory), how many, room for how many
POOL.at equ 0
POOL.n equ 8
POOL.room equ 16
; %1: the pool of this thread
%macro pool_ 1
 mov R32(%1), [pool_slot]
 mov %1, gs:[0x1480 + %1 * 8]
%endmacro

section .text
global touch_stack
touch_stack:
 push rcx
 push rax
 lea rcx, [rsp + 24]
.page:
 cmp rax, 4096
 jb .rest
 sub rcx, 4096
 test [rcx], ecx
 sub rax, 4096
 jmp .page
.rest:
 sub rcx, rax
 test [rcx], ecx
 pop rax
 pop rcx
 ret

proc base_init
 local %$f
 begin
 inv GetProcessHeap
 mov [heap], rax
 inv TlsAlloc
 mov [pool_slot], eax
 call thread_init
 inv QueryPerformanceFrequency, &%$f
 cvtsi2sd xmm0, qword [%$f]
 ld_ xmm1, 1000.0
 divsd xmm0, xmm1
 movsd [ticks_per_ms], xmm0
 leave_
endproc

; Every thread that uses the pool begins with this.
proc thread_init
 begin
 mov ecx, 24
 call alloc
 mov rbx, rax
 mov ecx, 8 * 4096
 call alloc
 mov [rbx + POOL.at], rax
 mov qword [rbx + POOL.room], 4096
 mov eax, [pool_slot]
 mov gs:[0x1480 + rax * 8], rbx
 leave_
endproc

; Seconds since the computer started, a double in xmm0.
proc now
 local %$t
 begin
 inv QueryPerformanceCounter, &%$t
 cvtsi2sd xmm0, qword [%$t]
 divsd xmm0, [ticks_per_ms]
 ld_ xmm1, 1000.0
 divsd xmm0, xmm1
 leave_
endproc

; rcx bytes of zeros → rax. No memory left ends the program.
proc alloc
 begin
 mov rbx, rcx
 inv HeapAlloc, [heap], 8, rbx
 test rax, rax
 jnz .ok
 inv ExitProcess, 3
.ok:
 leave_
endproc
proc free_
 begin
 test rcx, rcx
 jz .out
 mov r8, rcx
 inv HeapFree, [heap], 0, r8
.out:
 leave_
endproc
; rcx memory, rdx its new size; what is added is zero → rax
proc grow
 begin
 mov rbx, rcx
 mov rsi, rdx
 test rcx, rcx
 jnz .more
 mov rcx, rsi
 call alloc
 jmp .out
.more:
 inv HeapReAlloc, [heap], 8, rbx, rsi
 test rax, rax
 jnz .out
 inv ExitProcess, 3
.out:
 leave_
endproc

; Remembers rcx, with the lowest bit set for memory → rcx without the bit
proc pool_add
 begin
 mov rbx, rcx
 test rbx, rbx
 jz .out
 pool_ rax
 mov rsi, rax
 mov rax, [rsi + POOL.n]
 cmp rax, [rsi + POOL.room]
 jb .room
 shl qword [rsi + POOL.room], 1
 mov rdx, [rsi + POOL.room]
 shl rdx, 3
 call_ grow, [rsi + POOL.at], rdx
 mov [rsi + POOL.at], rax
.room:
 mov rax, [rsi + POOL.n]
 mov rdx, [rsi + POOL.at]
 mov [rdx + rax * 8], rbx
 inc qword [rsi + POOL.n]
.out:
 mov rax, rbx
 and rax, -2
 leave_
endproc
; An object whose count is ours to give back → rax the same
global own
own equ pool_add
; Memory until the end of the turn
proc scratch
 begin
 call alloc
 lea rcx, [rax + 1]
 call pool_add
 leave_
endproc
section .text
global pool_mark
pool_mark:
 pool_ rax
 mov rax, [rax + POOL.n]
 ret
; Gives back what came after mark rcx
proc pool_drain
 begin
 mov rbx, rcx
 pool_ rax
 mov rsi, rax
.next:
 cmp [rsi + POOL.n], rbx
 jbe .out
 dec qword [rsi + POOL.n]
 mov rax, [rsi + POOL.n]
 mov rdx, [rsi + POOL.at]
 mov rcx, [rdx + rax * 8]
 test cl, 1
 jnz .memory
 mov rax, [rcx]
 call [rax + 16]
 jmp .next
.memory:
 dec rcx
 call free_
 jmp .next
.out:
 leave_
endproc

; Another side of object rcx, by the GUID at rdx → rax, 0 if it has none. Belongs to the pool.
proc query
 local %$o
 begin
 test rcx, rcx
 jz .none
 mov qword [%$o], 0
 com rcx, 0, rdx, &%$o
 failed .none
 call_ own, [%$o]
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
proc keep
 begin
 mov rbx, rcx
 test rcx, rcx
 jz .out
 com rcx, 8
.out:
 mov rax, rbx
 leave_
endproc
proc release
 begin
 test rcx, rcx
 jz .out
 com rcx, 16
.out:
 leave_
endproc

; --- texts ---

section .text
; Length of the text rcx → rax. Changes only rax.
global wlen
wlen:
 xor eax, eax
 test rcx, rcx
 jz .out
.next:
 cmp word [rcx + rax * 2], 0
 je .out
 inc rax
 jmp .next
.out:
 ret
; Copies text rdx with its zero to rcx → rax: where the zero went
global wcopy
wcopy:
 mov ax, [rdx]
 mov [rcx], ax
 test ax, ax
 jz .out
 add rcx, 2
 add rdx, 2
 jmp wcopy
.out:
 mov rax, rcx
 ret
; eax: 1 when texts rcx and rdx are the same
global wsame
wsame:
 mov ax, [rcx]
 cmp ax, [rdx]
 jne .no
 add rcx, 2
 add rdx, 2
 test ax, ax
 jnz wsame
 mov eax, 1
 ret
.no:
 xor eax, eax
 ret
; eax: 1 when rcx begins with rdx
global wstarts
wstarts:
 mov ax, [rdx]
 test ax, ax
 jz .yes
 cmp ax, [rcx]
 jne .no
 add rcx, 2
 add rdx, 2
 jmp wstarts
.yes:
 mov eax, 1
 ret
.no:
 xor eax, eax
 ret
; Where character edx first is in rcx → rax, or 0
global wfind
wfind:
 mov ax, [rcx]
 test ax, ax
 jz .no
 cmp ax, dx
 je .here
 add rcx, 2
 jmp wfind
.here:
 mov rax, rcx
 ret
.no:
 xor eax, eax
 ret

; A copy of text rcx that stays → rax
proc wkeep
 begin
 mov rbx, rcx
 call wlen
 lea rcx, [rax * 2 + 2]
 call alloc
 mov rsi, rax
 test rbx, rbx
 jz .out
 mov rcx, rax
 mov rdx, rbx
 call wcopy
.out:
 mov rax, rsi
 leave_
endproc
; rcx and rdx put together, until the end of the turn → rax
proc wjoin
 begin
 mov rbx, rcx
 mov rsi, rdx
 call wlen
 mov rdi, rax
 mov rcx, rsi
 call wlen
 lea rcx, [rax + rdi]
 lea rcx, [rcx * 2 + 2]
 call scratch
 mov rdi, rax
 mov rcx, rax
 mov rdx, rbx
 call wcopy
 mov rcx, rax
 mov rdx, rsi
 call wcopy
 mov rax, rdi
 leave_
endproc
; Writes the whole number rdx to rcx → rax: the end, where the zero is
global wint
wint:
 mov r8, rcx
 mov rax, rdx
 test rax, rax
 jns .plus
 mov word [r8], '-'
 add r8, 2
 neg rax
.plus:
 mov r10d, 10
 xor r9d, r9d
.digit:
 xor edx, edx
 div r10
 add edx, '0'
 push rdx
 inc r9d
 test rax, rax
 jnz .digit
.out:
 pop rdx
 mov [r8], dx
 add r8, 2
 dec r9d
 jnz .out
 mov word [r8], 0
 mov rax, r8
 ret
; Two digits of number edx to rcx, a zero in front if there is one → rax: the end
global wtwo
wtwo:
 mov eax, edx
 xor edx, edx
 mov r8d, 10
 div r8d
 add eax, '0'
 add edx, '0'
 mov [rcx], ax
 mov [rcx + 2], dx
 mov word [rcx + 4], 0
 lea rax, [rcx + 4]
 ret
