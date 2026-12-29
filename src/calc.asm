; The calculator inside search: `2*(3+4)`, `sqrt(2)`, `15% of 80`.
%include "macros.inc"
extern scratch, m_sin, m_cos, m_tan, m_ln, m_log10, m_pow, m_round, wint

DEEPEST equ 64

section .bss
here: resq 1                  ; the next character
depth: resd 1
wrong: resd 1

section .text
; ax: the next character
%macro peek 0
 mov rax, [here]
 movzx eax, word [rax]
%endmacro
; eats character %1, or goes to %2
%macro eat 2
 peek
 cmp eax, %1
 jne %2
 add qword [here], 2
%endmacro

; rcx: a text → eax 1 and the value in xmm0, or eax 0 when it is no calculation
proc calc
 begin
 mov rsi, rcx
 mov dword [depth], 0
 mov dword [wrong], 0
 ; At least a digit or pi, and more than a plain number.
 xor ebx, ebx               ; bit 0: a digit or pi; bit 1: something else than a number
 xor edi, edi
.count:
 movzx eax, word [rsi + rdi * 2]
 inc rdi
 test eax, eax
 jnz .count
 lea rcx, [rdi * 2 + 2]
 call scratch
 mov [here], rax
 mov rdi, rax               ; what is left goes here
 mov r12, rax
.skip:
 call .blank
 jne .clean
 add rsi, 2
 jmp .skip
.clean:
 movzx eax, word [rsi]
 test eax, eax
 jz .cleaned
 call .blank
 jne .solid
 ; " of " and " z " are a multiplication
 cmp dword [rsi + 2], 'o' | 'f' << 16
 jne .z
 cmp word [rsi + 6], ' '
 jne .z
 add rsi, 8
 jmp .times
.z:
 cmp dword [rsi + 2], 'z' | ' ' << 16
 jne .space
 add rsi, 6
.times:
 mov eax, '*'
 or ebx, 2
 jmp .put
.space:
 ; Between two parts of a number a space makes it no number.
 or ebx, 4
 add rsi, 2
 jmp .clean
.solid:
 add rsi, 2
 test ebx, 4
 jz .joined
 or ebx, 2
.joined:
 cmp eax, ','
 jne .cross
 mov eax, '.'
.cross:
 cmp eax, 0xd7
 jne .divide
 mov eax, '*'
.divide:
 cmp eax, 0xf7
 jne .kind
 mov eax, '/'
.kind:
 cmp eax, '.'
 je .put
 cmp eax, '='
 je .put
 lea edx, [eax - '0']
 cmp edx, 9
 ja .other
 or ebx, 1
 jmp .put
.other:
 cmp eax, 'i'
 jne .sign
 cmp rdi, r12
 je .odd
 cmp word [rdi - 2], 'p'
 jne .odd
 or ebx, 3
 jmp .put
.sign:
 cmp rdi, r12
 jne .odd
 cmp eax, '-'
 je .put
 cmp eax, '+'
 je .put
.odd:
 or ebx, 2
.put:
 mov [rdi], ax
 add rdi, 2
 jmp .clean
.cleaned:
 cmp rdi, r12
 je .no
 cmp word [rdi - 2], '='
 jne .ended
 sub rdi, 2
 jmp .cleaned
.ended:
 mov word [rdi], 0
 and ebx, 3
 cmp ebx, 3
 jne .no
 call sum
 cmp dword [wrong], 0
 jne .no
 peek
 test eax, eax
 jnz .no
 ; Neither infinite nor nothing at all.
 movq rax, xmm0
 shr rax, 52
 and eax, 0x7ff
 cmp eax, 0x7ff
 je .no
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
; Zero flag: a space at rsi
.blank:
 movzx eax, word [rsi]
 cmp eax, ' '
 je .is
 cmp eax, 9
 je .is
 cmp eax, 0xa0
.is:
 ret
endproc

proc sum
 local %$v
 begin
 inc dword [depth]
 cmp dword [depth], DEEPEST
 ja .bad
 call product
 movsd [%$v], xmm0
.next:
 cmp dword [wrong], 0
 jne .out
 eat '+', .minus
 call product
 addsd xmm0, [%$v]
 movsd [%$v], xmm0
 jmp .next
.minus:
 eat '-', .done
 call product
 movsd xmm1, [%$v]
 subsd xmm1, xmm0
 movsd [%$v], xmm1
 jmp .next
.bad:
 mov dword [wrong], 1
.done:
 dec dword [depth]
.out:
 movsd xmm0, [%$v]
 leave_
endproc

proc product
 local %$v
 begin
 call unary
 movsd [%$v], xmm0
.next:
 cmp dword [wrong], 0
 jne .out
 eat '*', .over
.times:
 call unary
 mulsd xmm0, [%$v]
 movsd [%$v], xmm0
 jmp .next
.over:
 eat '/', .bracket
 call unary
 movsd xmm1, [%$v]
 divsd xmm1, xmm0
 movsd [%$v], xmm1
 jmp .next
.bracket:
 peek
 cmp eax, '('
 je .times
.out:
 movsd xmm0, [%$v]
 leave_
endproc

proc unary
 begin
 xor ebx, ebx
.next:
 eat '-', .plus
 xor ebx, 1
 jmp .next
.plus:
 eat '+', .value
 jmp .next
.value:
 call power
 test ebx, ebx
 jz .out
 xorpd xmm1, xmm1
 subsd xmm1, xmm0
 movapd xmm0, xmm1
.out:
 leave_
endproc

proc power
 local %$v
 begin
 call atom
 movsd [%$v], xmm0
.percent:
 cmp dword [wrong], 0
 jne .out
 eat '%', .raise
 movsd xmm0, [%$v]
 ld_ xmm1, 100.0
 divsd xmm0, xmm1
 movsd [%$v], xmm0
 jmp .percent
.raise:
 eat '^', .out
 inc dword [depth]
 cmp dword [depth], DEEPEST
 ja .bad
 call unary
 movapd xmm1, xmm0
 movsd xmm0, [%$v]
 call m_pow
 movsd [%$v], xmm0
 dec dword [depth]
 jmp .out
.bad:
 mov dword [wrong], 1
.out:
 movsd xmm0, [%$v]
 leave_
endproc

; A function: four letters at most, filled up with zeros, and where it is.
section .rdata
align 8
functions:
 dw 's','q','r','t'
 dq .sqrt
 dw 's','i','n',0
 dq m_sin
 dw 'c','o','s',0
 dq m_cos
 dw 't','a','n',0
 dq m_tan
 dw 'l','n',0,0
 dq m_ln
 dw 'l','o','g',0
 dq m_log10
 dw 'a','b','s',0
 dq .abs
 dq 0
section .text
functions.sqrt:
 sqrtsd xmm0, xmm0
 ret
functions.abs:
 psllq xmm0, 1
 psrlq xmm0, 1
 ret

proc atom
 local %$name, 16
 begin
 eat '(', .number
 call inside
 jmp .out
.number:
 mov rsi, [here]
 xor ebx, ebx               ; all digits as one whole number
 xor edi, edi               ; how many of them come after the point
 xor r12d, r12d             ; how many points
 xor r13d, r13d             ; how many digits
 pxor xmm6, xmm6
 ld_ xmm7, 10.0
.digit:
 movzx eax, word [rsi]
 cmp eax, '.'
 je .point
 sub eax, '0'
 cmp eax, 9
 ja .read
 add rsi, 2
 inc r13d
 cmp r13d, 18
 ja .far
 imul rbx, rbx, 10
 add rbx, rax
 add edi, r12d
 jmp .digit
.far:
 ; Beyond what a double can tell apart: only the size counts.
 test r12d, r12d
 jnz .digit
 dec edi
 jmp .digit
.point:
 add rsi, 2
 inc r12d
 jmp .digit
.read:
 cmp rsi, [here]
 je .word
 mov [here], rsi
 test r13d, r13d
 jz .bad
 cmp r12d, 1
 ja .bad
 cvtsi2sd xmm0, rbx
 ld_ xmm1, 1.0
 ld_ xmm2, 10.0
 mov eax, edi
 cdq
 xor eax, edx
 sub eax, edx
 jz .out
.tens:
 mulsd xmm1, xmm2
 dec eax
 jnz .tens
 test edi, edi
 js .big
 divsd xmm0, xmm1
 jmp .out
.big:
 mulsd xmm0, xmm1
 jmp .out
.word:
 mov qword [%$name], 0
 mov qword [%$name + 8], 0
 xor ecx, ecx
.letter:
 movzx eax, word [rsi]
 mov edx, eax
 or edx, 32
 sub edx, 'a'
 cmp edx, 25
 ja .named
 cmp ecx, 6
 jae .bad
 mov [%$name + rcx * 2], ax
 inc ecx
 add rsi, 2
 jmp .letter
.named:
 mov [here], rsi
 mov rax, [%$name]
 cmp rax, 'p' | 'i' << 16
 jne .e
 ld_ xmm0, 3.141592653589793
 jmp .out
.e:
 cmp rax, 'e'
 jne .function
 ld_ xmm0, 2.718281828459045
 jmp .out
.function:
 eat '(', .bad
 call inside
 cmp dword [wrong], 0
 jne .out
 mov rax, [%$name]
 cmp dword [%$name + 8], 0
 jne .round
 lea rsi, [functions]
.look:
 mov rdx, [rsi]
 test rdx, rdx
 jz .bad
 cmp rdx, rax
 je .found
 add rsi, 16
 jmp .look
.found:
 call [rsi + 8]
 jmp .out
.round:
 mov rdx, 'r' | 'o' << 16 | 'u' << 32 | 'n' << 48
 cmp rax, rdx
 jne .bad
 cmp dword [%$name + 8], 'd'
 jne .bad
 call m_round
 jmp .out
.bad:
 mov dword [wrong], 1
.out:
 leave_
endproc

; What is between brackets, the opening one already read.
proc inside
 local %$v
 begin
 call sum
 movsd [%$v], xmm0
 cmp dword [wrong], 0
 jne .out
 eat ')', .bad
 jmp .out
.bad:
 mov dword [wrong], 1
.out:
 movsd xmm0, [%$v]
 leave_
endproc

; The value in xmm0 as text → rax: at most ten places after the point and no idle zeros.
; A whole number of any size is written out to its last digit.
proc calc_show
 local %$limbs, 136
 local %$v
 begin
 movsd [%$v], xmm0
 mov ecx, 1024
 call scratch
 mov r12, rax
 mov rdi, rax
 mov rbx, [%$v]
 btr rbx, 63
 jnc .size
 mov word [rdi], '-'
 add rdi, 2
.size:
 mov [%$v], rbx
 movsd xmm0, [%$v]
 ld_ xmm1, 1.0e18
 ucomisd xmm0, xmm1
 jae .huge
 cvttsd2si rsi, xmm0
 cvtsi2sd xmm1, rsi
 subsd xmm0, xmm1
 ld_ xmm1, 1.0e10
 mulsd xmm0, xmm1
 cvtsd2si rbx, xmm0
 mov rax, 10000000000
 cmp rbx, rax
 jb .whole
 inc rsi
 xor ebx, ebx
.whole:
 mov rcx, rdi
 mov rdx, rsi
 call wint
 test rbx, rbx
 jz .sign
 ; Ten digits from the right, leaving out zeros at the end.
 mov word [rax], '.'
 lea rdi, [rax + 22]
 mov word [rdi], 0
 mov ecx, 10
 mov r8d, 10
 xor r9d, r9d
 mov rax, rbx
.digit:
 xor edx, edx
 div r8
 sub rdi, 2
 or r9d, edx
 jnz .keep
 mov word [rdi], 0
 jmp .on
.keep:
 add edx, '0'
 mov [rdi], dx
.on:
 dec ecx
 jnz .digit
.sign:
 ; There is no minus nought.
 cmp dword [r12], '-' | '0' << 16
 jne .out
 cmp word [r12 + 4], 0
 jne .out
 mov dword [r12], '0'
.out:
 mov rax, r12
 leave_
.huge:
 ; The number as 34 words of 32 bits, divided by ten until nothing is left.
 push rdi
 lea rdi, [%$limbs]
 mov ecx, 17
 xor eax, eax
 rep stosq
 pop rdi
 mov rcx, rbx
 shr rcx, 52
 sub ecx, 1075              ; how far to the left
 mov rax, 0xfffffffffffff
 and rbx, rax
 bts rbx, 52
 mov edx, ecx
 shr edx, 5
 and ecx, 31
 lea r8, [%$limbs + rdx * 4]
 mov rax, rbx
 shl rax, cl
 mov [r8], rax
 test ecx, ecx
 jz .placed
 neg ecx
 add ecx, 64
 shr rbx, cl
 mov [r8 + 8], ebx
.placed:
 xor esi, esi
 mov r10d, 10
.round:
 xor edx, edx
 xor r9d, r9d
 mov ecx, 33
.limb:
 mov eax, [%$limbs + rcx * 4]
 div r10d
 mov [%$limbs + rcx * 4], eax
 or r9d, eax
 dec ecx
 jns .limb
 add edx, '0'
 push rdx
 inc esi
 test r9d, r9d
 jnz .round
.pop:
 pop rdx
 mov [rdi], dx
 add rdi, 2
 dec esi
 jnz .pop
 mov word [rdi], 0
 jmp .out
endproc
