; What the user has chosen: lines of `name=value` in config.txt. Names are plain letters with points, such as `weather.town`.
; Read at the start; written at once when something changes. For the thread of the window only, except `cfg_get` and `cfg_int`,
; whose answers stay valid forever.
%include "macros.inc"
%include "panel.inc"
extern wsame, wkeep, wjoin, wcopy, scratch, wlen, wint

MOST equ 256
section .bss
alignb 8
names: resq MOST
values: resq MOST
known: resd 1
section .text

; Reads the file. In a picture for comparison nobody calls this, and everything has its default.
proc cfg_load
 local %$n
 begin
 lw rcx, "config.txt"
 call own_file
 call_ file_read, rax, &%$n
 test rax, rax
 jz .out
 call_ from_utf8, rax, dword [%$n]
 mov rbx, rax
.line:
 movzx eax, word [rbx]
 test eax, eax
 jz .out
 mov rsi, rbx               ; the name
 xor edi, edi               ; the value
.letter:
 movzx eax, word [rbx]
 test eax, eax
 jz .end
 cmp eax, 13
 je .cut
 cmp eax, 10
 je .cut
 cmp eax, '='
 jne .more
 test rdi, rdi
 jnz .more
 mov word [rbx], 0
 lea rdi, [rbx + 2]
.more:
 add rbx, 2
 jmp .letter
.cut:
 mov word [rbx], 0
 add rbx, 2
.end:
 test rdi, rdi
 jz .line
 call_ put, rsi, rdi
 jmp .line
.out:
 leave_
endproc
; Remembers value rdx for name rcx.
proc put
 begin
 mov rsi, rcx
 call_ wkeep, rdx
 mov rdi, rax
 xor ebx, ebx
.next:
 cmp ebx, [known]
 jae .new
 lea rax, [names]
 call_ wsame, rsi, [rax + rbx * 8]
 test eax, eax
 jnz .there
 inc ebx
 jmp .next
.new:
 cmp ebx, MOST
 jae .out
 call_ wkeep, rsi
 lea rcx, [names]
 mov [rcx + rbx * 8], rax
 lea rcx, [values]
 mov [rcx + rbx * 8], rdi
 inc dword [known]
 jmp .out
.there:
 ; The old one may be in use somewhere; it is small.
 lea rcx, [values]
 mov [rcx + rbx * 8], rdi
.out:
 leave_
endproc
; Value of name rcx → rax: a text, or 0 when it was never set
proc cfg_get
 begin
 mov rsi, rcx
 xor ebx, ebx
.next:
 cmp ebx, [known]
 jae .no
 lea rax, [names]
 call_ wsame, rsi, [rax + rbx * 8]
 test eax, eax
 jnz .there
 inc ebx
 jmp .next
.there:
 lea rax, [values]
 mov rax, [rax + rbx * 8]
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; The same as a whole number → eax; edx when it was never set
proc cfg_int
 begin
 mov ebx, edx
 call cfg_get
 test rax, rax
 jz .default
 xor ebx, ebx
 xor esi, esi
 cmp word [rax], '-'
 jne .digit
 inc esi
 add rax, 2
.digit:
 movzx ecx, word [rax]
 sub ecx, '0'
 cmp ecx, 9
 ja .end
 imul ebx, ebx, 10
 add ebx, ecx
 add rax, 2
 jmp .digit
.end:
 test esi, esi
 jz .default
 neg ebx
.default:
 mov eax, ebx
 leave_
endproc
; Name rcx gets text rdx, which must be one line. Is written down, and everybody learns of it.
proc cfg_set
 begin
 call put
 mov esi, 16
 xor ebx, ebx
.measure:
 cmp ebx, [known]
 jae .room
 lea rcx, [names]
 mov rcx, [rcx + rbx * 8]
 call wlen
 add esi, eax
 lea rcx, [values]
 mov rcx, [rcx + rbx * 8]
 call wlen
 lea esi, [rsi + rax + 3]
 inc ebx
 jmp .measure
.room:
 lea ecx, [rsi * 2]
 call scratch
 mov rsi, rax
 mov rdi, rax
 xor ebx, ebx
.next:
 cmp ebx, [known]
 jae .write
 lea rdx, [names]
 call_ wcopy, rdi, [rdx + rbx * 8]
 mov word [rax], '='
 lea rcx, [rax + 2]
 lea rdx, [values]
 mov rdx, [rdx + rbx * 8]
 call wcopy
 mov dword [rax], 13 | 10 << 16
 lea rdi, [rax + 4]
 mov word [rdi], 0
 inc ebx
 jmp .next
.write:
 call_ to_utf8, rsi
 mov rbx, rax
 mov esi, edx
 lw rcx, "config.txt"
 call own_file
 call_ file_write, rax, rbx, rsi
 call_ changed, TP_SETTINGS | TP_BAR
 leave_
endproc
; Name rcx gets the whole number edx.
proc cfg_put_int
 local %$b, 48
 begin
 mov rbx, rcx
 movsxd rdx, edx
 call_ wint, &%$b, rdx
 call_ cfg_set, rbx, &%$b
 leave_
endproc
