; Finds one-time codes in what other apps say. All of it happens on this computer.
%include "macros.inc"
%include "model.inc"
%include "panel.inc"
%include "stash.inc"
extern scratch, wlen, wcopy, wkeep, grave_add, stash_new, stash_push, stash_utc, stash_spaced, clip_after, clip_text

LONGEST equ 4000            ; letters that are looked at
; A word made of letters and digits
struc TOKEN
.at: resq 1                 ; address of its first letter
.n: resd 1
.bad: resd 1                ; part of a price, a time, an address
.digits: resd 1
.pad: resd 1
endstruc

section .bss
global code_digits, code_from, code_copied
alignb 8
code_digits: resq 1         ; the code on offer as it was sent, or 0; `code_text` is the same, easier to read
code_from: resq 1
code_copied: resd 1         ; 1 for a moment after it was copied

section .text
; Is ax a digit, or (codes_plain) a digit or a plain letter? Carry flag for yes. Changes r11.
codes_digit:
 lea r11d, [rax - '0']
 cmp r11w, 10
 ret
codes_plain:
 lea r11d, [rax - '0']
 cmp r11w, 10
 jc .out
 mov r11d, eax
 or r11d, 32
 sub r11d, 'a'
 cmp r11w, 26
.out:
 ret

; The code in text rcx → rax: its letters until the end of the turn, or 0
proc code_find
 local %$near
 local %$best
 local %$odd
 local %$far
 local %$end
 begin
 mov rbx, rcx
 call wlen
 cmp eax, LONGEST
 jbe .sized
 mov eax, LONGEST
.sized:
 mov r12d, eax
 mov qword [%$best], 0
 ; Without a word that gives it away a number is just a number.
 lea ecx, [r12 * 2 + 2]
 call scratch
 mov rsi, rax
 lea r8d, [r12 + 1]
 inv lstrcpynW, rsi, rbx, _
 inv CharLowerBuffW, rsi, r12
 mov dword [%$near], -1
 lea rdi, [.hints]
.hint:
 cmp word [rdi], 0
 je .hinted
 inv StrStrW, rsi, rdi
 test rax, rax
 jz .on
 sub rax, rsi
 shr rax, 1
 cmp eax, [%$near]
 jae .on
 mov [%$near], eax
.on:
 mov rcx, rdi
 call wlen
 lea rdi, [rdi + rax * 2 + 2]
 jmp .hint
.hinted:
 cmp dword [%$near], -1
 je .out
 ; Its words
 imul ecx, r12d, TOKEN_size / 2
 add ecx, TOKEN_size * 2
 call scratch
 mov r13, rax
 mov rdi, rax
 mov rsi, rbx
 lea rax, [rbx + r12 * 2]
 mov [%$end], rax
.letter:
 cmp rsi, [%$end]
 jae .words
 mov ax, [rsi]
 call codes_plain
 jc .word
 add rsi, 2
 jmp .letter
.word:
 mov [rdi + TOKEN.at], rsi
.more:
 mov ax, [rsi]
 call codes_digit
 adc dword [rdi + TOKEN.digits], 0
 inc dword [rdi + TOKEN.n]
 add rsi, 2
 cmp rsi, [%$end]
 jae .ended
 mov ax, [rsi]
 call codes_plain
 jc .more
.ended:
 call .around
 mov [rdi + TOKEN.bad], eax
 add rdi, TOKEN_size
 jmp .letter
.words:
 ; "482 913" and "482-913" are one code.
 lea rsi, [r13 + TOKEN_size]
.pair:
 cmp rsi, rdi
 jae .single
 mov rax, [rsi - TOKEN_size + TOKEN.at]
 mov ecx, [rsi - TOKEN_size + TOKEN.n]
 mov edx, [rsi - TOKEN_size + TOKEN.digits]
 mov r8d, [rsi - TOKEN_size + TOKEN.bad]
 xor ecx, 3
 or r8d, ecx
 xor edx, 3
 or r8d, edx
 mov ecx, [rsi + TOKEN.n]
 xor ecx, 3
 or r8d, ecx
 mov ecx, [rsi + TOKEN.digits]
 xor ecx, 3
 or r8d, ecx
 or r8d, [rsi + TOKEN.bad]
 jnz .paired
 add rax, 8
 cmp rax, [rsi + TOKEN.at]
 jne .paired
 call_ scratch, 16
 mov rcx, [rsi - TOKEN_size + TOKEN.at]
 mov r8, [rcx]              ; three letters and what is between
 mov [rax], r8
 mov r8, [rcx + 8]
 mov [rax + 6], r8d
 shr r8, 32
 mov [rax + 10], r8w
 mov r8, rcx
 mov edx, 6
 call .offer
.paired:
 add rsi, TOKEN_size
 jmp .pair
.single:
 mov rsi, r13
.one:
 cmp rsi, rdi
 jae .out
 cmp dword [rsi + TOKEN.bad], 0
 jne .next
 call .plausible
 test eax, eax
 jz .next
 mov ecx, [rsi + TOKEN.n]
 lea ecx, [rcx * 2 + 2]
 call scratch
 mov r8, [rsi + TOKEN.at]
 mov edx, [rsi + TOKEN.n]
 xor ecx, ecx
.copy:
 mov r9w, [r8 + rcx * 2]
 mov [rax + rcx * 2], r9w
 inc ecx
 cmp ecx, edx
 jb .copy
 call .offer
.next:
 add rsi, TOKEN_size
 jmp .one
.out:
 mov rax, [%$best]
 leave_
; Code rax of edx letters, found at r8. Codes of six come first, then the ones closest to the word that gave them away.
.offer:
 xor r9d, r9d
 cmp edx, 6
 setne r9b
 sub r8, rbx
 shr r8, 1
 sub r8d, [%$near]
 mov ecx, r8d
 neg ecx
 cmovns r8d, ecx
 cmp qword [%$best], 0
 je .better
 cmp r9d, [%$odd]
 jb .better
 ja .worse
 cmp r8d, [%$far]
 jae .worse
.better:
 mov [%$best], rax
 mov [%$odd], r9d
 mov [%$far], r8d
.worse:
 ret
; eax: 1 when what stands around word rdi says that it is no code; rsi: what comes after it
.around:
 mov rcx, [rdi + TOKEN.at]
 xor edx, edx               ; before
 cmp rcx, rbx
 je .after
 movzx edx, word [rcx - 2]
 cmp edx, ':'
 jne .after
 ; After a colon it has been announced, unless that is part of a time.
 lea rax, [rcx - 4]
 cmp rax, rbx
 jb .good
 mov ax, [rax]
 call codes_digit
 jnc .good
.after:
 lea r8, [.marks]
.mark:
 movzx eax, word [r8]
 add r8, 2
 test eax, eax
 jz .unmarked
 cmp eax, edx
 jne .mark
 jmp .no_code
.unmarked:
 cmp rsi, [%$end]
 jae .good
 movzx eax, word [rsi]
 cmp eax, ':'
 je .no_code
 cmp eax, '/'
 je .no_code
 cmp eax, '%'
 je .no_code
 cmp eax, '@'
 je .no_code
 cmp eax, '.'
 je .decimals
 cmp eax, ','
 jne .good
.decimals:
 lea rcx, [rsi + 2]
 cmp rcx, [%$end]
 jae .good
 mov ax, [rcx]
 call codes_digit
 jnc .good
.no_code:
 mov eax, 1
 ret
.good:
 xor eax, eax
 ret
; eax: 1 when word rsi looks like a code
.plausible:
 mov ecx, [rsi + TOKEN.n]
 mov r8, [rsi + TOKEN.at]
 cmp ecx, [rsi + TOKEN.digits]
 jne .mixed
 lea eax, [rcx - 4]
 cmp eax, 4
 ja .good
 test eax, eax
 jnz .no_code
 cmp dword [r8], '1' | '9' << 16
 je .good                   ; a year
 cmp dword [r8], '2' | '0' << 16
 je .good
 jmp .no_code
.mixed:
 ; Letters and digits: six to eight, no small letters
 lea eax, [rcx - 6]
 cmp eax, 2
 ja .good
 cmp dword [rsi + TOKEN.digits], 0
 je .good
.small:
 dec ecx
 js .no_code
 cmp word [r8 + rcx * 2], 'a'
 jb .small
 jmp .good
[section .rdata]
align 2
.marks: dw '$', 0x20ac, 0xa3, '#', '.', ',', ':', '/', '+', '@', 0
.hints:
%macro hints_ 1-*
%rep %0
 dw __utf16__(%1), 0
%rotate 1
%endrep
%endmacro
 hints_ "code", "otp", "one-time", "one time", "passcode", "verification", "verify", "login", "log in"
 hints_ "sign in", "sign-in", "2fa", "kod", "hasło jednorazowe", "weryfik", "logowani"
 hints_ "autoryz", "uwierzyteln", "código", "codigo", "codice", "bestätigung", "bestatigung"
 dw 0
__?SECT?__
endproc

; Code rcx from rdx is offered in the pill for a while, and kept. From any thread.
proc code_offer
 begin
 mov rbx, rcx
 mov rsi, rdx
 call_ stash_new, K_CODE, rbx, rsi
 mov rdi, rax
 call stash_utc
 call_ stash_push, rdi, rax
 mov dword [code_copied], 0
 call_ wkeep, rsi
 xchg rax, [code_from]
 call_ grave_add, rax, 0
 call_ wkeep, rbx
 xchg rax, [code_digits]
 call_ grave_add, rax, 0
 call_ stash_spaced, rbx
 call_ wkeep, rax
 xchg rax, [code_text]
 call_ grave_add, rax, 0
 call_ clip_after, 4, 45000
 call_ changed, TP_NOTES | TP_BAR
 leave_
endproc
; Its time is over.
proc code_end
 begin
 xor eax, eax
 xchg rax, [code_text]
 call_ grave_add, rax, 0
 xor eax, eax
 xchg rax, [code_digits]
 call_ grave_add, rax, 0
 mov dword [code_copied], 0
 call_ changed, TP_NOTES | TP_BAR
 leave_
endproc
; Copies it: for a click on the pill. It stays a moment longer to say so.
proc code_copy
 begin
 mov rcx, [code_digits]
 test rcx, rcx
 jz .out
 call clip_text
 mov dword [code_copied], 1
 call_ clip_after, 4, 1800
 call_ changed, TP_NOTES | TP_BAR
.out:
 leave_
endproc
