; Reading JSON that other programs wrote. Nothing is built: a value is the address of its first letter in
; the text (UTF-16 with a zero at the end), and whatever is missing or of the wrong kind is 0.
;
; `json_read` has to come first. It looks at the whole text once; the rest relies on that.
%include "macros.inc"
extern scratch, wstarts

DEEPEST equ 100

section .text
; The first letter from rcx on that is not blank → rcx, and eax: that letter
json_blank:
 movzx eax, word [rcx]
 cmp eax, ' '
 je .on
 cmp eax, 13
 je .on
 cmp eax, 10
 je .on
 cmp eax, 9
 jne .out
.on:
 add rcx, 2
 jmp json_blank
.out:
 ret
; What is behind the string whose quotation mark is at rcx → rax, 0 when it has no end
json_quoted:
 add rcx, 2
 movzx eax, word [rcx]
 test eax, eax
 jz .broken
 cmp eax, '"'
 je .end
 cmp eax, '\'
 jne json_quoted
 add rcx, 2
 cmp word [rcx], 0
 jne json_quoted
.broken:
 xor eax, eax
 ret
.end:
 lea rax, [rcx + 2]
 ret

; Text rcx → rax: the value it is, or 0 when any of it is broken
proc json_read
 begin
 call json_blank
 mov rbx, rcx
 xor edx, edx
 call json_skip
 test rax, rax
 jz .out
 mov rcx, rax
 call json_blank
 test eax, eax
 mov eax, 0
 cmovz rax, rbx
.out:
 leave_
endproc
; What is behind the value at rcx, which lies in edx others → rax, or 0 when it is broken
proc json_skip
 begin
 lea esi, [rdx + 1]
 call json_blank
 mov rbx, rcx
 cmp eax, '"'
 je .string
 cmp eax, '{'
 je .object
 cmp eax, '['
 je .list
 cmp eax, 't'
 je .true
 cmp eax, 'f'
 je .false
 cmp eax, 'n'
 je .null
 call json_number
 jmp .out
.string:
 call json_quoted
 jmp .out
.true:
 lw rdx, "true"
 mov edi, 8
 jmp .word
.false:
 lw rdx, "false"
 mov edi, 10
 jmp .word
.null:
 lw rdx, "null"
 mov edi, 8
.word:
 call wstarts
 test eax, eax
 jz .no
 lea rax, [rbx + rdi]
 jmp .out

.list:
 cmp esi, DEEPEST
 ja .no
 add rcx, 2
 call json_blank
 cmp eax, ']'
 je .end
.item:
 mov edx, esi
 call json_skip
 test rax, rax
 jz .no
 mov rcx, rax
 call json_blank
 add rcx, 2
 cmp eax, ','
 je .item
 cmp eax, ']'
 jne .no
 mov rax, rcx
 jmp .out

.object:
 cmp esi, DEEPEST
 ja .no
 add rcx, 2
 call json_blank
 cmp eax, '}'
 je .end
.pair:
 call json_blank
 cmp eax, '"'
 jne .no
 call json_quoted
 test rax, rax
 jz .no
 mov rcx, rax
 call json_blank
 cmp eax, ':'
 jne .no
 add rcx, 2
 mov edx, esi
 call json_skip
 test rax, rax
 jz .no
 mov rcx, rax
 call json_blank
 add rcx, 2
 cmp eax, ','
 je .pair
 cmp eax, '}'
 jne .no
 mov rax, rcx
 jmp .out
.end:
 lea rax, [rcx + 2]
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc

; The number written at rcx → xmm0: a double, rax: what is behind it, or 0 when there is none
proc json_number
 local %$v
 begin
 xor esi, esi               ; 1 below nought
 xor edi, edi               ; the power of ten
 xor ebx, ebx               ; its digits
 mov r8, 922337203685477579 ; one more digit fits below this
 cmp word [rcx], '-'
 jne .first
 inc esi
 add rcx, 2
.first:
 movzx eax, word [rcx]
 sub eax, '0'
 cmp eax, 9
 ja .no
.digit:
 movzx eax, word [rcx]
 sub eax, '0'
 cmp eax, 9
 ja .point
 add rcx, 2
 cmp rbx, r8
 jae .long
 lea rbx, [rbx * 4 + rbx]
 lea rbx, [rbx * 2 + rax]
 jmp .digit
.long:
 inc edi
 jmp .digit
.point:
 cmp word [rcx], '.'
 jne .power
 add rcx, 2
 movzx eax, word [rcx]
 sub eax, '0'
 cmp eax, 9
 ja .no
.part:
 movzx eax, word [rcx]
 sub eax, '0'
 cmp eax, 9
 ja .power
 add rcx, 2
 cmp rbx, r8
 jae .part
 lea rbx, [rbx * 4 + rbx]
 lea rbx, [rbx * 2 + rax]
 dec edi
 jmp .part
.power:
 movzx eax, word [rcx]
 or eax, 32
 cmp eax, 'e'
 jne .put
 add rcx, 2
 xor r9d, r9d
 cmp word [rcx], '+'
 je .signed
 cmp word [rcx], '-'
 jne .unsigned
 inc r9d
.signed:
 add rcx, 2
.unsigned:
 xor edx, edx
 movzx eax, word [rcx]
 sub eax, '0'
 cmp eax, 9
 ja .no
.raise:
 movzx eax, word [rcx]
 sub eax, '0'
 cmp eax, 9
 ja .raised
 add rcx, 2
 cmp edx, 1000
 jae .raise
 imul edx, edx, 10
 add edx, eax
 jmp .raise
.raised:
 test r9d, r9d
 jz .up
 neg edx
.up:
 add edi, edx
.put:
 ; With 64 digits of precision on the way, what comes out is right to the last place of a double.
 mov [%$v], rbx
 fild qword [%$v]
 test esi, esi
 jz .plus
 fchs
.plus:
 mov dword [%$v], 10
 fild dword [%$v]
 fld1
 mov eax, edi
 neg eax
 cmovs eax, edi
 mov edx, 2000              ; beyond that it is nought or endless anyway
 cmp eax, edx
 cmova eax, edx
.times:
 test eax, eax
 jz .scaled
 fmul st0, st1
 dec eax
 jmp .times
.scaled:
 fstp st1
 test edi, edi
 js .small
 fmulp st1, st0
 jmp .done
.small:
 fdivp st1, st0
.done:
 fstp qword [%$v]
 movsd xmm0, [%$v]
 mov rax, rcx
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc

; What object rcx has under the name rdx → rax, or 0
proc json_key
 begin
 mov rsi, rdx
 test rcx, rcx
 jz .no
 cmp word [rcx], '{'
 jne .no
 add rcx, 2
.pair:
 call json_blank
 cmp eax, '"'
 jne .no
 lea rbx, [rcx + 2]
 call json_quoted
 mov rdi, rax
 ; Names with an escape in them are nobody's here.
 mov rdx, rsi
.letter:
 movzx eax, word [rdx]
 test eax, eax
 jz .ended
 cmp ax, [rbx]
 jne .other
 add rbx, 2
 add rdx, 2
 jmp .letter
.ended:
 cmp word [rbx], '"'
 je .this
.other:
 mov rcx, rdi
 call json_blank
 add rcx, 2                 ; the colon
 xor edx, edx
 call json_skip
 mov rcx, rax
 call json_blank
 add rcx, 2
 cmp eax, ','
 je .pair
.no:
 xor eax, eax
 jmp .out
.this:
 mov rcx, rdi
 call json_blank
 add rcx, 2
 call json_blank
 mov rax, rcx
.out:
 leave_
endproc
; The first thing in list rcx → rax, or 0
proc json_first
 begin
 test rcx, rcx
 jz .no
 cmp word [rcx], '['
 jne .no
 add rcx, 2
 call json_blank
 cmp eax, ']'
 mov rax, rcx
 jne .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; The thing behind rcx in its list → rax, or 0
proc json_next
 begin
 xor edx, edx
 call json_skip
 mov rcx, rax
 call json_blank
 cmp eax, ','
 mov eax, 0
 jne .out
 add rcx, 2
 call json_blank
 mov rax, rcx
.out:
 leave_
endproc
; Thing edx of list rcx, counted from nought → rax, or 0
proc json_item
 begin
 mov ebx, edx
 call json_first
.next:
 test rax, rax
 jz .out
 test ebx, ebx
 jz .out
 dec ebx
 mov rcx, rax
 call json_next
 jmp .next
.out:
 leave_
endproc
; How long list rcx is → eax; anything else is no list.
proc json_count
 begin
 xor ebx, ebx
 call json_first
.next:
 test rax, rax
 jz .out
 inc ebx
 mov rcx, rax
 call json_next
 jmp .next
.out:
 mov eax, ebx
 leave_
endproc
; What is in value rcx at path rdx: names and places in lists with points between them, `daily.time.0` → rax, or 0
proc json_get
 local %$name, 128
 begin
 mov rbx, rcx
 mov rsi, rdx
.part:
 test rbx, rbx
 jz .out
 movzx eax, word [rsi]
 test eax, eax
 jz .out
 lea rdi, [%$name]
 xor edx, edx               ; its number, if it is one
 mov r12d, 1
 mov ecx, 62
.letter:
 movzx eax, word [rsi]
 test eax, eax
 jz .cut
 add rsi, 2
 cmp eax, '.'
 je .cut
 stosw
 sub eax, '0'
 cmp eax, 9
 jbe .digit
 xor r12d, r12d
.digit:
 imul edx, edx, 10
 add edx, eax
 dec ecx
 jnz .letter
.cut:
 mov word [rdi], 0
 test r12d, r12d
 jz .name
 cmp word [rbx], '['
 jne .name
 call_ json_item, rbx
 mov rbx, rax
 jmp .part
.name:
 call_ json_key, rbx, &%$name
 mov rbx, rax
 jmp .part
.out:
 mov rax, rbx
 leave_
endproc

; The number that value rcx is → xmm0: a double, eax: 1; 0 when it is none
proc json_num
 begin
 test rcx, rcx
 jz .no
 movzx eax, word [rcx]
 cmp eax, '-'
 je .try
 sub eax, '0'
 cmp eax, 9
 ja .no
.try:
 call json_number
 test rax, rax
 setnz al
 movzx eax, al
 jmp .out
.no:
 xorps xmm0, xmm0
 xor eax, eax
.out:
 leave_
endproc
; The whole number that value rcx is → rax, edx: 1; 0 when it is none
proc json_whole
 begin
 call json_num
 test eax, eax
 jz .no
 cvttsd2si rax, xmm0
 cvtsi2sd xmm1, rax
 mov edx, 1
 ucomisd xmm0, xmm1
 je .out
.no:
 xor eax, eax
 xor edx, edx
.out:
 leave_
endproc
; The text that value rcx is → rax, until the end of the turn; 0 when it is none
proc json_text
 begin
 test rcx, rcx
 jz .no
 cmp word [rcx], '"'
 jne .no
 lea rsi, [rcx + 2]
 call json_quoted
 sub rax, rsi
 lea rcx, [rax + 2]
 call scratch
 mov rbx, rax
 mov rdi, rax
.next:
 lodsw
 cmp ax, '"'
 je .end
 cmp ax, '\'
 jne .put
 lodsw
 cmp ax, 'u'
 je .code
 cmp ax, 'n'
 je .line
 cmp ax, 't'
 je .tab
 cmp ax, 'r'
 je .return
 cmp ax, 'b'
 je .drop
 cmp ax, 'f'
 je .drop
.put:
 stosw
 jmp .next
.line:
 mov ax, 10
 jmp .put
.tab:
 mov ax, 9
 jmp .put
.return:
 mov ax, 13
 jmp .put
.drop:
 mov ax, ' '
 jmp .put
.code:
 ; Four hexadecimal digits: one unit of UTF-16, just what is wanted.
 xor edx, edx
 mov ecx, 4
.hex:
 movzx eax, word [rsi]
 sub eax, '0'
 cmp eax, 9
 jbe .value
 movzx eax, word [rsi]
 or eax, 32
 sub eax, 'a'
 cmp eax, 5
 ja .coded
 add eax, 10
.value:
 shl edx, 4
 or edx, eax
 add rsi, 2
 dec ecx
 jnz .hex
.coded:
 mov eax, edx
 test eax, eax
 jnz .put
 jmp .next                  ; nothing may end the text early
.end:
 mov word [rdi], 0
 mov rax, rbx
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
