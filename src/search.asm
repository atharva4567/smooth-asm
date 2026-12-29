; Ranking for Start: accent-blind, forgiving, and fast enough to run on every key.
%include "macros.inc"
%include "search.inc"
extern scratch, wlen, wstarts, wcopy, wjoin, wsame

MOST equ 250                ; letters of a name that count

section .bss
alignb 8
low: resw MOST + 6          ; the name, folded
starts: resb MOST + 6       ; whether a word begins there
name_n: resq 1

section .rdata
align 2
; A letter in small, and what it is without its accent.
folds:
 dw 0x105,'a',0xe1,'a',0xe0,'a',0xe2,'a',0xe4,'a',0xe3,'a',0xe5,'a',0x107,'c',0xe7,'c',0x10d,'c'
 dw 0x119,'e',0xe9,'e',0xe8,'e',0xea,'e',0xeb,'e',0x11b,'e',0xed,'i',0xec,'i',0xee,'i',0xef,'i'
 dw 0x142,'l',0x144,'n',0xf1,'n',0x148,'n',0xf3,'o',0xf2,'o',0xf4,'o',0xf6,'o',0xf5,'o',0xf8,'o'
 dw 0x15b,'s',0x161,'s',0xdf,'s',0xfa,'u',0xf9,'u',0xfb,'u',0xfc,'u',0x16f,'u',0x17a,'z',0x17c,'z'
 dw 0x17e,'z',0xfd,'y',0xff,'y',0,0

; cx: a letter → ax: in small and without its accent
proc fold
 begin
 movzx ecx, cx
 cmp ecx, 128
 jae .far
 mov eax, ecx
 sub ecx, 'A'
 cmp ecx, 25
 ja .out
 or eax, 32
 jmp .out
.far:
 inv CharLowerW, rcx
 movzx eax, ax
 lea rdx, [folds]
.look:
 movzx ecx, word [rdx]
 test ecx, ecx
 jz .out
 cmp ecx, eax
 je .found
 add rdx, 4
 jmp .look
.found:
 movzx eax, word [rdx + 2]
.out:
 leave_
endproc

; Takes the name rcx apart into `low` and `starts`.
proc take_apart
 begin
 mov rsi, rcx
 xor ebx, ebx
 mov r12d, ' '              ; the letter before, as it is
 lea r13, [low]
 lea r14, [starts]
.next:
 movzx edi, word [rsi + rbx * 2]
 test edi, edi
 jz .out
 cmp ebx, MOST
 jae .out
 mov ecx, edi
 call fold
 mov [r13 + rbx * 2], ax
 mov r15d, eax
 mov byte [r14 + rbx], 1
 test ebx, ebx
 jz .on
 movzx ecx, word [r13 + rbx * 2 - 2]
 inv IsCharAlphaNumericW, rcx
 test eax, eax
 jz .on
 ; A big letter after a small one
 mov ecx, edi
 inv CharLowerW, rcx
 cmp ax, di
 je .figure
 mov ecx, r12d
 inv CharUpperW, rcx
 cmp ax, r12w
 jne .on
.figure:
 ; A figure after something else
 lea eax, [r15 - '0']
 cmp eax, 9
 ja .inside
 movzx eax, word [r13 + rbx * 2 - 2]
 sub eax, '0'
 cmp eax, 9
 ja .on
.inside:
 mov byte [r14 + rbx], 0
.on:
 mov r12d, edi
 inc ebx
 jmp .next
.out:
 mov [name_n], rbx
 leave_
endproc

; Query rcx, name rdx → rax: higher is better, NO_MATCH when it does not match.
; Every word of the query must match somewhere.
proc score
 local %$word, 128
 begin
 mov rsi, rcx
 mov rcx, rdx
 call take_apart
 xor r12d, r12d             ; the sum
 xor r13d, r13d             ; words
.next:
 movzx eax, word [rsi]
 test eax, eax
 jz .end
 cmp eax, ' '
 jne .word
 add rsi, 2
 jmp .next
.word:
 xor ebx, ebx
.letter:
 movzx ecx, word [rsi]
 test ecx, ecx
 jz .whole
 cmp ecx, ' '
 je .whole
 cmp ebx, 63
 jae .none
 call fold
 mov [%$word + rbx * 2], ax
 inc ebx
 add rsi, 2
 jmp .letter
.whole:
 inc r13d
 call_ word_score, &%$word, rbx
 mov rdx, NO_MATCH
 cmp rax, rdx
 je .none
 add r12, rax
 jmp .next
.end:
 test r13d, r13d
 jz .none
 mov rax, [name_n]
 shr rax, 2
 sub r12, rax
 mov rax, r12
 jmp .out
.none:
 mov rax, NO_MATCH
.out:
 leave_
endproc

; Folded word rcx of rdx letters against the name → rax
proc word_score
 begin
 mov rsi, rcx
 mov rbx, rdx
 lea r13, [low]
 lea r14, [starts]
 mov r12, [name_n]
 cmp rbx, r12
 ja .none
 mov r15, -1                ; the best so far
 xor edi, edi               ; where
 sub r12, rbx
.place:
 xor ecx, ecx
 lea rdx, [r13 + rdi * 2]
.same:
 mov ax, [rsi + rcx * 2]
 cmp ax, [rdx + rcx * 2]
 jne .next
 inc rcx
 cmp rcx, rbx
 jb .same
 test edi, edi
 jnz .later
 mov eax, 800
 cmp rbx, [name_n]
 jne .worth
 mov eax, 1000
 jmp .worth
.later:
 mov eax, 600
 cmp byte [r14 + rdi], 0
 jne .worth
 mov ecx, 40
 cmp edi, ecx
 cmovb ecx, edi
 mov eax, 300
 sub eax, ecx
.worth:
 lea rax, [rax + rbx * 4]
 cmp rax, r15
 cmovg r15, rax
.next:
 inc rdi
 cmp rdi, r12
 jbe .place
 test r15, r15
 jns .best
 cmp ebx, 2
 jb .none
 call initials
 test eax, eax
 jz .holes
 lea rax, [rbx * 4 + 500]
 jmp .out
.holes:
 ; Letters in order, starting at a word, without big holes
 cmp ebx, 3
 jb .none
 xor edi, edi
 mov r12, [name_n]
 mov r15, NO_MATCH
.from:
 cmp rdi, r12
 jae .best
 mov ax, [rsi]
 cmp ax, [r13 + rdi * 2]
 jne .on
 cmp byte [r14 + rdi], 0
 je .on
 mov rdx, rdi               ; the place of the letter before
 xor r9d, r9d               ; letters left out
 mov ecx, 1
.follow:
 mov ax, [rsi + rcx * 2]
.seek:
 inc rdx
 cmp rdx, r12
 jae .on
 cmp ax, [r13 + rdx * 2]
 je .hit
 inc r9d
 jmp .seek
.hit:
 inc ecx
 cmp ecx, ebx
 jb .follow
 cmp r9d, ebx
 ja .on
 imul eax, r9d, -15
 add eax, 200
 cdqe
 cmp rax, r15
 cmovg r15, rax
.on:
 inc rdi
 jmp .from
.best:
 mov rax, r15
 jmp .out
.none:
 mov rax, NO_MATCH
.out:
 leave_
endproc

; "vsc" finds Visual Studio Code. rsi: the word, rbx: its letters → eax
proc initials
 begin
 xor edi, edi               ; in the name
 xor r12d, r12d             ; in the word
 lea r13, [low]
 lea r14, [starts]
.next:
 cmp rdi, [name_n]
 jae .no
 cmp byte [r14 + rdi], 0
 je .on
 movzx ecx, word [r13 + rdi * 2]
 inv IsCharAlphaNumericW, rcx
 test eax, eax
 jz .on
 mov ax, [r13 + rdi * 2]
 cmp ax, [rsi + r12 * 2]
 jne .no
 inc r12
 cmp r12, rbx
 je .yes
.on:
 inc rdi
 jmp .next
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc

; Text rcx the way it goes into an address, behind text rdx → rax
proc encode
 local %$utf, 1024
 begin 
 mov rsi, rcx
 mov rbx, rdx
 inv WideCharToMultiByte, 65001, 0, rsi, -1, &%$utf, 1024, 0, 0
 test eax, eax
 jnz .fits
 mov byte [%$utf], 0
.fits:
 mov rcx, rbx
 call wlen
 lea rcx, [rax * 2 + 6200]
 call scratch
 mov r12, rax
 mov rcx, rax
 mov rdx, rbx
 call wcopy
 mov rdi, rax
 lea rsi, [%$utf]
 lea r13, [.hex]
.next:
 movzx eax, byte [rsi]
 inc rsi
 test eax, eax
 jz .out
 lea edx, [eax - '0']
 cmp edx, 9
 jbe .plain
 mov edx, eax
 or edx, 32
 sub edx, 'a'
 cmp edx, 25
 jbe .plain
 cmp eax, '-'
 je .plain
 cmp eax, '_'
 je .plain
 cmp eax, '.'
 je .plain
 cmp eax, '~'
 je .plain
 mov word [rdi], '%'
 mov edx, eax
 shr edx, 4
 movzx edx, byte [r13 + rdx]
 mov [rdi + 2], dx
 and eax, 15
 movzx eax, byte [r13 + rax]
 mov [rdi + 4], ax
 add rdi, 6
 jmp .next
.plain:
 mov [rdi], ax
 add rdi, 2
 jmp .next
.out:
 mov word [rdi], 0
 mov rax, r12
 leave_
[section .rdata]
.hex: db "0123456789ABCDEF"
__?SECT?__
endproc

; `example.com/x` typed into search is an address, `file.txt` is not. rcx → rax: the address or 0
proc as_url
 local %$last, 32
 begin
 mov rsi, rcx
 lw rdx, "https://"
 call wstarts
 test eax, eax
 jnz .given
 mov rcx, rsi
 lw rdx, "http://"
 call wstarts
 test eax, eax
 jnz .given
 cmp word [rsi], '.'
 je .none
 xor edi, edi               ; behind the last point
 mov rbx, rsi
.host:
 movzx eax, word [rbx]
 test eax, eax
 jz .ended
 cmp eax, '/'
 je .ended
 cmp eax, ' '
 je .none
 add rbx, 2
 cmp eax, '.'
 jne .host
 mov rdi, rbx
 jmp .host
.ended:
 ; No space behind it either
 mov rcx, rbx
.rest:
 movzx eax, word [rcx]
 test eax, eax
 jz .solid
 cmp eax, ' '
 je .none
 add rcx, 2
 jmp .rest
.solid:
 test rdi, rdi
 jz .none
 mov rcx, rbx
 sub rcx, rdi
 cmp ecx, 4
 jb .none
 cmp ecx, 6
 ja .none
 xor eax, eax
 movzx edx, word [rdi]
 mov eax, edx
 movzx edx, word [rdi + 2]
 shl edx, 8
 or eax, edx
 cmp ecx, 6
 jne .known
 movzx edx, word [rdi + 4]
 shl edx, 16
 or eax, edx
.known:
 lea rdx, [.names]
.look:
 cmp dword [rdx], 0
 je .none
 cmp eax, [rdx]
 je .yes
 add rdx, 4
 jmp .look
.yes:
 lw rcx, "https://"
 mov rdx, rsi
 call wjoin
 jmp .out
.given:
 mov rcx, rsi
 call wlen
 cmp eax, 10
 mov rax, rsi
 ja .out
.none:
 xor eax, eax
.out:
 leave_
[section .rdata]
align 4
.names: dd 'com','org','net','io','dev','pl','eu','de','uk','app','ai','gg','tv','me','co','gov','edu','xyz','rs',0
__?SECT?__
endproc
