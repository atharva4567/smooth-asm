; The tests of the parts that need no window. A line for each that fails; how many as exit code.
%include "macros.inc"
%include "search.inc"
extern base_init, calc, calc_show, score, encode, as_url, wsame, wlen, pool_mark, pool_drain, scratch
section .bss
bad: resd 1
all: resd 1
section .rdata
%macro sums 2
align 8
 dq %%a, %%b
[section .texts rdata]
%%a: dw __utf16__(%1), 0
%%b: dw __utf16__(%2), 0
__?SECT?__
%endmacro
section .cases rdata align=8
calcs:
 sums "2*(3+4)", "14"
 sums "2+3*4-1", "13"
 sums "-2^2", "-4"
 sums "15% of 80", "12"
 sums "1,5 * 2", "3"
 sums "0.1+0.2", "0.3"
 sums "sqrt(2)*10", "14.1421356237"
 sums "2(3)", "6"
 sums "2^3^2", "512"
 sums "42", "nothing"
 sums "disc", "nothing"
 sums "3+", "nothing"
 sums "1/0", "nothing"
 sums "c++", "nothing"
 sums "2026-", "nothing"
 sums "x64", "nothing"
 sums "2^70", "1180591620717411303424"
 sums "round(2.5)=", "3"
 sums " 7 z 6 ", "42"
 sums "sin(pi/2)+cos(0)", "2"
 sums "log(1000)*ln(e)", "3"
 sums "(-2)^3", "-8"
 sums "1-1.1", "-0.1"
 sums "6÷4×2", "3"
 dq 0
urls:
 sums "github.com/x", "https://github.com/x"
 sums "notes.txt", "nothing"
 sums "hello world.com", "nothing"
 sums "https://a.b/cde", "https://a.b/cde"
 dq 0
bests:
 sums "disc", "Discord"
 sums "vsc", "Visual Studio Code"
 sums "code", "Visual Studio Code"
 sums "zrodlo", "Źródło"
 sums "edge mic", "Microsoft Edge"
 sums "dscrd", "Discord"
 sums "qqq", "nothing"
 sums "", "nothing"
 sums "3d", "Paint 3D"
 dq 0
encodes:
 sums "zażółć", "za%C5%BC%C3%B3%C5%82%C4%87"
 sums "lo fi", "lo%20fi"
 dq 0
apps: dq a1, a2, a3, a4, a5, a6, a7, a8, a9, 0
wide a1, W("Visual Studio Code")
wide a2, W("Discord")
wide a3, W("Disk Cleanup")
wide a4, W("Microsoft Edge")
wide a5, W("Settings")
wide a6, W("Źródło")
wide a7, W("Paint 3D")
wide a8, W("Notepad++")
wide a9, W("Steam")
wide nothing, W("nothing")
wide empty, 0

; prints text rcx
proc say
 local %$b, 2048
 begin
 mov rsi, rcx
 inv WideCharToMultiByte, 65001, 0, rsi, -1, &%$b, 2048, 0, 0
 lea ebx, [eax - 1]
 inv GetStdHandle, -11
 inv WriteFile, rax, &%$b, rbx, &%$b + 2040, 0
 leave_
endproc
; the list rcx through the function rdx: text → text or 0
proc run
 begin
 mov rsi, rcx
 mov rdi, rdx
.next:
 mov rcx, [rsi]
 test rcx, rcx
 jz .out
 inc dword [all]
 call rdi
 test rax, rax
 jnz .some
 lea rax, [nothing]
.some:
 mov rbx, rax
 mov rcx, rax
 mov rdx, [rsi + 8]
 call wsame
 test eax, eax
 jnz .on
 inc dword [bad]
 call_ say, [rsi]
 lw rcx, "  gives  "
 call say
 call_ say, rbx
 lw rcx, "  not  "
 call say
 call_ say, [rsi + 8]
 lw rcx, `\n`
 call say
.on:
 add rsi, 16
 jmp .next
.out:
 leave_
endproc
proc t_calc
 begin
 call calc
 test eax, eax
 jz .out
 call calc_show
.out:
 leave_
endproc
proc t_encode
 begin
 lea rdx, [empty]
 call encode
 leave_
endproc
proc t_best
 begin
 mov rsi, rcx
 xor ebx, ebx
 mov r12, NO_MATCH
 lea rdi, [apps]
.next:
 mov r13, [rdi]
 test r13, r13
 jz .out
 call_ score, rsi, r13
 cmp rax, r12
 jle .on
 mov r12, rax
 mov rbx, r13
.on:
 add rdi, 8
 jmp .next
.out:
 mov rax, rbx
 leave_
endproc
proc start
 begin
 call base_init
 call_ run, &calcs, &t_calc
 call_ run, &urls, &as_url
 call_ run, &bests, &t_best
 call_ run, &encodes, &t_encode
 ; Far too deep
 mov ecx, 200100
 call scratch
 mov rdi, rax
 mov rbx, rax
 mov ecx, 50000
 mov eax, '2' | '(' << 16
 rep stosd
 call_ calc, rbx
 inc dword [all]
 test eax, eax
 jz .fine
 inc dword [bad]
.fine:
 cmp dword [bad], 0
 jne .end
 lw rcx, `all fine\n`
 call say
.end:
 inv ExitProcess, dword [bad]
 leave_
endproc
