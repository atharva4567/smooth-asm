; Calendars from addresses or files, as iCalendar has them. One thread reads them again every half hour and puts a new list in
; place of the old one; it is the only one that works with what lies here, apart from `ics_events`.
%include "macros.inc"
%include "model.inc"
%include "panel.inc"
%include "home.inc"
extern alloc, free_, grow, scratch, wlen, wcopy, wstarts, wjoin, wsame, pool_mark, pool_drain, cfg_get, web_get
extern date_days, date_civil, date_weekday, date_month_len, date_add_months, date_week_start, date_split, date_utc, date_local, date_now

DAY equ 86400
LATER equ 1 << 50            ; after everything that is asked for
OLD_LISTS equ 4

; One VEVENT the way it stands there; texts point into the file
struc RAW
.title: resq 1
.place: resq 1
.rule: resq 1
.uid: resq 1
.start: resq 1
.end: resq 1
.instead: resq 1            ; the moment this one stands in for
.skip: resq 1               ; the moments left out: where they begin in `skips`
.skips: resd 1
.has: resd 1                ; bits below
.wide: resq 1               ; title and place in UTF-16, once they are needed
.wide_place: resq 1
endstruc
HAS_START equ 1
HAS_END equ 2
HAS_INSTEAD equ 4
IS_WHOLE equ 8
IS_OFF equ 16

section .bss
alignb 16
name: resb 16               ; of the line that is read, in capitals, zeros after it
global ics_events
ics_events: resq 1          ; how many, then as many EVENTs, in order; or 0
old: resq OLD_LISTS
raws: resq 1
skips: resq 1
moved: resq 1               ; addresses of the RAWs that stand in for others
found: resq 1               ; EVENTs
found_n: resq 1
found_room: resq 1
now_raw: resq 1             ; the RAW whose moments are worked out
span: resq 1                ; how long it takes
from_: resq 1               ; what is asked for, moments
to_: resq 1
; the rule that is worked out
r_start: resq 1
r_until: resq 1
r_left: resq 1
r_from: resq 1
by_nth: resd 64
by_day: resd 64
known: resq 1               ; the setting as it was read last
ring: resq 1                ; an event: read again
raws_n: resd 1
skips_n: resd 1
moved_n: resd 1
by_n: resd 1
begun: resd 1
failed_: resd 1             ; an address did not answer

section .text

; Is text rcx the plain bytes at rdx? → eax. Changes only rcx and rdx.
is_text:
 mov al, [rcx]
 cmp al, [rdx]
 jne .no
 inc rcx
 inc rdx
 test al, al
 jnz is_text
 mov eax, 1
 ret
.no:
 xor eax, eax
 ret
; Digits edx at rcx → eax: the number, or -1; rcx: behind them. Changes only those and r8.
digits:
 xor eax, eax
.next:
 test edx, edx
 jz .out
 movzx r8d, byte [rcx]
 sub r8d, '0'
 cmp r8d, 9
 ja .no
 imul eax, eax, 10
 add eax, r8d
 inc rcx
 dec edx
 jmp .next
.no:
 mov eax, -1
.out:
 ret
; `20261224T150000Z`, `20261224T150000` or `20261224` at rcx, up to a zero, a comma or a semicolon → rax: the moment here;
; edx: 0 it is none, 1 a time, 2 a whole day
proc stamp
 local %$z
 begin
 mov rsi, rcx
 mov edx, 4
 call digits
 mov r12d, eax
 mov edx, 2
 call digits
 mov r13d, eax
 lea eax, [r13 - 1]
 cmp eax, 11
 ja .no
 mov edx, 2
 call digits
 mov r14d, eax
 test r12d, r12d
 js .no
 mov rdi, rcx
 call_ date_month_len, r12, r13
 lea ecx, [r14 - 1]
 cmp ecx, eax
 jae .no
 call_ date_days, r12, r13, r14
 movsxd rbx, eax
 imul rbx, rbx, DAY
 mov rcx, rsi
.length:
 movzx eax, byte [rcx]
 test eax, eax
 jz .long
 cmp eax, ','
 je .long
 cmp eax, ';'
 je .long
 mov [%$z], eax             ; the last letter
 inc rcx
 jmp .length
.long:
 sub rcx, rsi
 cmp rcx, 15
 jb .whole
 lea rcx, [rdi + 1]
 mov edx, 2
 call digits
 test eax, eax
 js .no
 imul eax, eax, 3600
 add rbx, rax
 mov edx, 2
 call digits
 test eax, eax
 js .no
 imul eax, eax, 60
 add rbx, rax
 mov edx, 2
 call digits
 test eax, eax
 js .no
 add rbx, rax
 mov rax, rbx
 cmp byte [%$z], 'Z'
 jne .time
 call_ date_local, rbx
.time:
 mov edx, 1
 jmp .out
.whole:
 mov rax, rbx
 mov edx, 2
 jmp .out
.no:
 xor eax, eax
 xor edx, edx
.out:
 leave_
endproc

; Text rcx (UTF-8, with the strokes iCalendar puts in front of some letters) → rax: UTF-16 without them, until the end of the turn
proc unescape
 begin
 test rcx, rcx
 jnz .some
 lea rcx, [.empty]
.some:
 mov rbx, rcx
.space:
 cmp byte [rbx], ' '
 jne .copy
 inc rbx
 jmp .space
.copy:
 mov rsi, rbx
 mov r12, rcx
 call_ blen, rbx
 lea ecx, [rax + 1]
 call scratch
 mov rdi, rax
 mov r12, rax
.next:
 lodsb
 cmp al, '\'
 jne .put
 lodsb
 cmp al, 'n'
 je .line
 cmp al, 'N'
 jne .put
.line:
 mov al, ' '
.put:
 test al, al
 jz .end
 stosb
 jmp .next
.end:
 cmp rdi, r12
 je .done
 cmp byte [rdi - 1], ' '
 jne .done
 dec rdi
 jmp .end
.done:
 sub rdi, r12
 call_ from_utf8, r12, rdi
 leave_
[section .rdata]
.empty: db 0
__?SECT?__
endproc
; Length of the bytes rcx → rax
global blen
blen:
 mov rax, rcx
.next:
 cmp byte [rax], 0
 je .out
 inc rax
 jmp .next
.out:
 sub rax, rcx
 ret

; --- reading ---

; Lines that go on in the next one are put together, in place. rcx: the text, with a zero at its end
proc unfold
 begin
 mov rsi, rcx
 mov rdi, rcx
.next:
 mov al, [rsi]
 cmp al, 13
 jne .plain
 cmp byte [rsi + 1], 10
 jne .put
 inc rsi
 mov al, 10
.plain:
 cmp al, 10
 jne .put
 mov cl, [rsi + 1]
 cmp cl, ' '
 je .on
 cmp cl, 9
 jne .put
.on:
 add rsi, 2
 jmp .next
.put:
 mov [rdi], al
 inc rsi
 inc rdi
 test al, al
 jnz .next
 leave_
endproc
; what_ name, label: goes there when the line is called that
%macro what_ 2
[section .rdata align=16]
align 16
%%n: db %1
 times 16 - ($ - %%n) db 0
__?SECT?__
 movdqa xmm1, [%%n]
 pcmpeqb xmm1, xmm0
 pmovmskb eax, xmm1
 cmp eax, 0xFFFF
 je %2
%endmacro
; All VEVENTs of text rcx, which is changed, edx bytes long → `raws`
proc read_all
 begin
 mov rbx, rcx
 mov esi, edx
 mov dword [raws_n], 0
 mov dword [skips_n], 0
 mov dword [moved_n], 0
 ; No event is shorter than its first and last line, no moment shorter than eight digits.
 mov eax, esi
 xor edx, edx
 mov ecx, 20
 div ecx
 inc eax
 mov edi, eax
 imul ecx, eax, RAW_size
 call scratch
 mov [raws], rax
 lea ecx, [rdi * 8]
 call scratch
 mov [moved], rax
 lea ecx, [rsi + 16]
 call scratch
 mov [skips], rax
 call_ unfold, rbx
 mov r12, [raws]            ; the event that is read
 xor r13d, r13d             ; 1 inside one
 xor r14d, r14d             ; how deep in other things inside it
.line:
 cmp byte [rbx], 0
 je .out
 mov rsi, rbx
 xor edi, edi               ; the value
.letter:
 mov al, [rbx]
 test al, al
 jz .ended
 cmp al, 10
 je .cut
 cmp al, ':'
 jne .more
 test rdi, rdi
 jnz .more
 lea rdi, [rbx + 1]
.more:
 inc rbx
 jmp .letter
.cut:
 mov byte [rbx], 0
 inc rbx
.ended:
 test rdi, rdi
 jz .line
 pxor xmm0, xmm0
 movdqa [name], xmm0
 lea rdx, [name]
 xor ecx, ecx
.name:
 mov al, [rsi + rcx]
 cmp al, ':'
 je .named
 cmp al, ';'
 je .named
 cmp ecx, 15
 jae .line                  ; nothing that matters is called that long
 cmp al, 'a'
 jb .capital
 cmp al, 'z'
 ja .capital
 sub al, 32
.capital:
 mov [rdx + rcx], al
 inc ecx
 jmp .name
.named:
 movdqa xmm0, [name]
 what_ "BEGIN", .begin
 what_ "END", .end
 test r13d, r13d
 jz .line
 test r14d, r14d
 jnz .line
 what_ "SUMMARY", .title
 what_ "LOCATION", .place
 what_ "DTSTART", .start
 what_ "DTEND", .stop
 what_ "RRULE", .rule
 what_ "EXDATE", .skip
 what_ "RECURRENCE-ID", .instead
 what_ "UID", .uid
 what_ "STATUS", .status
 jmp .line
.begin:
 lea rdx, [.vevent]
 call_ is_text, rdi
 test eax, eax
 jz .inner
 mov rdi, r12
 mov ecx, RAW_size / 8
 xor eax, eax
 rep stosq
 mov eax, [skips_n]
 mov [r12 + RAW.skip], rax
 mov r13d, 1
 jmp .line
.inner:
 add r14d, r13d
 jmp .line
.end:
 lea rdx, [.vevent]
 call_ is_text, rdi
 test eax, eax
 jnz .whole
 sub r14d, r13d
 jmp .line
.whole:
 test r13d, r13d
 jz .line
 xor r13d, r13d
 test dword [r12 + RAW.has], HAS_INSTEAD
 jz .count
 mov eax, [moved_n]
 inc dword [moved_n]
 mov rcx, [moved]
 mov [rcx + rax * 8], r12
.count:
 inc dword [raws_n]
 add r12, RAW_size
 jmp .line
.title:
 mov [r12 + RAW.title], rdi
 jmp .line
.place:
 mov [r12 + RAW.place], rdi
 jmp .line
.rule:
 mov [r12 + RAW.rule], rdi
 jmp .line
.uid:
 mov [r12 + RAW.uid], rdi
 jmp .line
.start:
 and dword [r12 + RAW.has], ~(HAS_START | IS_WHOLE)
 call_ stamp, rdi
 test edx, edx
 jz .line
 mov [r12 + RAW.start], rax
 or dword [r12 + RAW.has], HAS_START
 cmp edx, 2
 jne .line
 or dword [r12 + RAW.has], IS_WHOLE
 jmp .line
.stop:
 and dword [r12 + RAW.has], ~HAS_END
 call_ stamp, rdi
 test edx, edx
 jz .line
 mov [r12 + RAW.end], rax
 or dword [r12 + RAW.has], HAS_END
 jmp .line
.instead:
 and dword [r12 + RAW.has], ~HAS_INSTEAD
 call_ stamp, rdi
 test edx, edx
 jz .line
 mov [r12 + RAW.instead], rax
 or dword [r12 + RAW.has], HAS_INSTEAD
 jmp .line
.skip:
 call_ stamp, rdi
 test edx, edx
 jz .no_moment
 mov ecx, [skips_n]
 inc dword [skips_n]
 inc dword [r12 + RAW.skips]
 mov rdx, [skips]
 mov [rdx + rcx * 8], rax
.no_moment:
 mov al, [rdi]
 test al, al
 jz .line
 inc rdi
 cmp al, ','
 je .skip
 jmp .no_moment
.status:
 and dword [r12 + RAW.has], ~IS_OFF
 lea rdx, [.cancelled]
 inv lstrcmpiA, rdi, rdx
 test eax, eax
 jnz .line
 or dword [r12 + RAW.has], IS_OFF
 jmp .line
.out:
 leave_
[section .rdata]
.vevent: db "VEVENT", 0
.cancelled: db "CANCELLED", 0
__?SECT?__
endproc

; --- when things happen ---

; `now_raw` happens at moment rcx, if nothing speaks against it.
proc occurs
 begin
 mov rsi, rcx
 mov rbx, [now_raw]
 cmp rsi, [to_]
 jge .out
 cmp rsi, [from_]
 jge .touches
 mov rax, rsi
 add rax, [span]
 cmp rax, [from_]
 jle .out
.touches:
 mov rdx, [skips]
 mov rax, [rbx + RAW.skip]
 lea rdx, [rdx + rax * 8]
 mov ecx, [rbx + RAW.skips]
.skip:
 dec ecx
 js .stays
 cmp [rdx + rcx * 8], rsi
 je .out
 jmp .skip
.stays:
 test dword [rbx + RAW.has], HAS_INSTEAD
 jnz .add
 ; Another one may stand in for it.
 mov edi, [moved_n]
.moved:
 dec edi
 js .add
 mov rax, [moved]
 mov r12, [rax + rdi * 8]
 cmp [r12 + RAW.instead], rsi
 jne .moved
 mov rcx, [rbx + RAW.uid]
 mov rdx, [r12 + RAW.uid]
 lea rax, [.none]
 test rcx, rcx
 cmovz rcx, rax
 test rdx, rdx
 cmovz rdx, rax
 call is_text
 test eax, eax
 jz .moved
 jmp .out
.add:
 mov rax, [found_n]
 cmp rax, [found_room]
 jb .room
 lea rdx, [rax * 2 + 64]
 mov [found_room], rdx
 imul rdx, rdx, EVENT_size
 call_ grow, [found]
 mov [found], rax
.room:
 cmp qword [rbx + RAW.wide], 0
 jne .words
 call_ unescape, [rbx + RAW.title]
 mov [rbx + RAW.wide], rax
 call_ unescape, [rbx + RAW.place]
 mov [rbx + RAW.wide_place], rax
.words:
 imul rdi, [found_n], EVENT_size
 inc qword [found_n]
 add rdi, [found]
 mov rax, [rbx + RAW.wide]
 mov [rdi + EVENT.title], rax
 mov rax, [rbx + RAW.wide_place]
 mov [rdi + EVENT.place], rax
 mov [rdi + EVENT.start], rsi
 add rsi, [span]
 mov [rdi + EVENT.end], rsi
 xor eax, eax
 test dword [rbx + RAW.has], IS_WHOLE
 setnz al
 mov [rdi + EVENT.whole], rax
.out:
 leave_
[section .rdata]
.none: db 0
__?SECT?__
endproc
; The rule falls on day ecx. eax: is it worth going on?
proc emit
 begin
 movsxd rbx, ecx
 imul rbx, rbx, DAY
 call_ date_split, [r_start]
 mov edx, edx
 add rbx, rdx
 cmp rbx, [r_start]
 jl .on
 cmp rbx, [r_until]
 jg .enough
 cmp rbx, [to_]
 jge .enough
 cmp qword [r_left], 0
 jle .enough
 dec qword [r_left]
 cmp rbx, [r_from]
 jl .on
 call_ occurs, rbx
.on:
 mov eax, 1
 jmp .out
.enough:
 xor eax, eax
.out:
 leave_
endproc
; What rule rcx says about key rdx, both plain bytes → rax: where that begins, or 0
proc part
 begin
 mov rsi, rcx
 mov rbx, rdx
.part:
 xor ecx, ecx
.letter:
 mov al, [rbx + rcx]
 test al, al
 jz .key
 cmp al, [rsi + rcx]
 jne .next
 inc ecx
 jmp .letter
.key:
 cmp byte [rsi + rcx], '='
 jne .next
 lea rax, [rsi + rcx + 1]
 jmp .out
.next:
 mov al, [rsi]
 test al, al
 jz .no
 inc rsi
 cmp al, ';'
 jne .next
 jmp .part
.no:
 xor eax, eax
.out:
 leave_
endproc
; The whole number at rcx, up to the end of its part → rax; rdx when there is none
number:
 test rcx, rcx
 jz .none
 mov r8, rcx
 cmp byte [rcx], '-'
 jne .first
 inc rcx
.first:
 xor eax, eax
 xor r9d, r9d
.next:
 movzx r10d, byte [rcx]
 sub r10d, '0'
 cmp r10d, 9
 ja .end
 imul rax, rax, 10
 add rax, r10
 inc rcx
 inc r9d
 cmp r9d, 15
 jbe .next
.none:
 mov rax, rdx
 ret
.end:
 test r9d, r9d
 jz .none
 cmp r10d, ';' - '0'
 je .good
 cmp r10d, -'0'
 jne .none
.good:
 cmp byte [r8], '-'
 jne .out
 neg rax
.out:
 ret
; `2TU,-1FR` at rcx → `by_nth`, `by_day`, `by_n`
proc by_days
 begin
 mov dword [by_n], 0
 test rcx, rcx
 jz .out
 mov rsi, rcx
.next:
 ; which one of the month
 xor edi, edi
 xor r12d, r12d
 mov al, [rsi]
 cmp al, '-'
 jne .plus
 inc r12d
 inc rsi
.plus:
 cmp al, '+'
 jne .digit
 inc rsi
.digit:
 movzx eax, byte [rsi]
 sub eax, '0'
 cmp eax, 9
 ja .day
 imul edi, edi, 10
 add edi, eax
 cmp edi, 100
 jbe .small
 mov edi, 100
.small:
 inc rsi
 jmp .digit
.day:
 test r12d, r12d
 jz .which
 neg edi
.which:
 mov al, [rsi]
 test al, al
 jz .out
 cmp al, ';'
 je .out
 mov ax, [rsi]
 lea rdx, [.names]
 xor ecx, ecx
.name:
 cmp ax, [rdx + rcx * 2]
 je .this
 inc ecx
 cmp ecx, 7
 jb .name
 jmp .skip
.this:
 mov eax, [by_n]
 cmp eax, 64
 jae .out
 inc dword [by_n]
 lea rdx, [by_nth]
 mov [rdx + rax * 4], edi
 lea rdx, [by_day]
 mov [rdx + rax * 4], ecx
.skip:
 mov al, [rsi]
 test al, al
 jz .out
 cmp al, ';'
 je .out
 inc rsi
 cmp al, ','
 jne .skip
 jmp .next
.out:
 leave_
[section .rdata]
.names: db "MOTUWETHFRSASU"
__?SECT?__
endproc
; All moments of `now_raw`, which has a rule
proc repeat
 local %$step
 local %$first
 local %$year
 local %$month
 local %$dom
 local %$freq
 local %$i
 begin
 mov rbx, [now_raw]
 mov rsi, [rbx + RAW.rule]
 mov rax, [rbx + RAW.start]
 mov [r_start], rax
 mov rax, [from_]
 sub rax, [span]
 mov [r_from], rax
 lea rdx, [.interval]
 call_ part, rsi
 mov edx, 1
 call_ number, rax
 mov edx, 1
 test rax, rax
 cmovle rax, rdx
 mov edx, 40000             ; more than a hundred years at once is never
 cmp rax, rdx
 cmova rax, rdx
 mov [%$step], rax
 mov rax, LATER
 mov [r_until], rax
 lea rdx, [.until]
 call_ part, rsi
 test rax, rax
 jz .count
 call_ stamp, rax
 test edx, edx
 jz .count
 cmp edx, 2
 jne .until_time
 add rax, DAY - 1           ; that day as well
.until_time:
 mov [r_until], rax
.count:
 lea rdx, [.many]
 call_ part, rsi
 mov rdx, LATER
 call_ number, rax
 mov [r_left], rax
 lea rdx, [.byday]
 call_ part, rsi
 call_ by_days, rax
 call_ date_split, [r_start]
 mov [%$first], eax
 mov ecx, eax
 call date_civil
 mov [%$year], eax
 mov [%$month], edx
 mov [%$dom], r8d
 lea rdx, [.freq]
 call_ part, rsi
 xor edi, edi
 test rax, rax
 jz .known
 mov eax, [rax]
 inc edi
 cmp eax, 'DAIL'
 je .known
 inc edi
 cmp eax, 'WEEK'
 je .known
 inc edi
 cmp eax, 'MONT'
 je .known
 inc edi
 cmp eax, 'YEAR'
 je .known
 xor edi, edi
.known:
 mov [%$freq], edi
 mov dword [%$i], 0
.round:
 mov ecx, [%$i]
 cmp ecx, 73000             ; two hundred years of days
 jae .out
 inc dword [%$i]
 mov eax, [%$step]
 imul rcx, rax              ; so many days, weeks, months or years after the first
 mov edi, [%$freq]
 cmp edi, 1
 je .daily
 cmp edi, 2
 je .weekly
 cmp edi, 3
 je .monthly
 cmp edi, 4
 je .yearly
 call_ emit, dword [%$first]
 jmp .out
.daily:
 add ecx, [%$first]
 call emit
 jmp .again
.weekly:
 imul r12d, ecx, 7
 add r12d, [%$first]
 cmp dword [by_n], 0
 jne .week
 call_ emit, r12
 jmp .again
.week:
 call_ date_week_start, r12, 1
 mov r12d, eax
 xor r13d, r13d
.weekday:
 xor r14d, r14d
.by:
 cmp r14d, [by_n]
 jae .on
 lea rax, [by_day]
 mov eax, [rax + r14 * 4]
 inc r14d
 cmp eax, r13d
 jne .by
 lea ecx, [r12 + r13]
 call emit
 test eax, eax
 jz .out
 jmp .by
.on:
 inc r13d
 cmp r13d, 7
 jb .weekday
 jmp .round
.monthly:
 mov eax, [%$year]
 imul eax, eax, 12
 add eax, [%$month]
 dec eax
 add eax, ecx
 xor edx, edx
 mov ecx, 12
 div ecx
 mov r12d, eax
 lea r13d, [rdx + 1]
 call_ date_month_len, r12, r13
 mov r14d, eax
 call_ date_days, r12, r13, 1
 mov r15d, eax              ; the first of that month
 movsxd rax, eax
 imul rax, rax, DAY
 cmp rax, [to_]
 jge .out
 cmp dword [by_n], 0
 jne .nth
 mov ecx, [%$dom]
 cmp ecx, r14d
 ja .round                  ; it has no such day
 lea ecx, [r15 + rcx - 1]
 call emit
 jmp .again
.nth:
 call_ date_weekday, r15
 mov r13d, eax
 xor r12d, r12d
.each:
 cmp r12d, [by_n]
 jae .round
 lea rax, [by_day]
 mov eax, [rax + r12 * 4]
 sub eax, r13d
 jns .lead
 add eax, 7
.lead:                      ; eax: the first such weekday, from 0
 lea rcx, [by_nth]
 mov ecx, [rcx + r12 * 4]
 inc r12d
 test ecx, ecx
 js .from_the_end
 jz .the_day
 dec ecx
 imul ecx, ecx, 7
 add eax, ecx
 jmp .the_day
.from_the_end:
 mov edi, eax
 inc ecx
 imul esi, ecx, 7
 lea eax, [r14 - 1]
 sub eax, edi
 xor edx, edx
 mov ecx, 7
 div ecx
 imul eax, eax, 7
 add eax, edi
 add eax, esi
.the_day:
 cmp eax, r14d
 jae .each                  ; before the month or after it
 lea ecx, [r15 + rax]
 call emit
 test eax, eax
 jz .out
 jmp .each
.yearly:
 add ecx, [%$year]
 mov r12d, ecx
 call_ date_month_len, r12, dword [%$month]
 cmp [%$dom], eax
 ja .round                  ; 29 February
 call_ date_days, r12, dword [%$month], dword [%$dom]
 mov ecx, eax
 call emit
.again:
 test eax, eax
 jnz .round
.out:
 leave_
[section .rdata]
.interval: db "INTERVAL", 0
.until: db "UNTIL", 0
.many: db "COUNT", 0
.byday: db "BYDAY", 0
.freq: db "FREQ", 0
__?SECT?__
endproc

; Everything in calendar rcx (UTF-8, edx bytes, a zero after them; is changed) that touches the days r8d up to r9d, that one
; excluded, is added to `found`. Its texts live until the end of the turn.
proc ics_read
 begin
 movsxd rax, r8d
 imul rax, rax, DAY
 mov [from_], rax
 movsxd rax, r9d
 imul rax, rax, DAY
 mov [to_], rax
 call read_all
 mov rbx, [raws]
 mov esi, [raws_n]
.next:
 dec esi
 js .out
 mov eax, [rbx + RAW.has]
 test eax, IS_OFF
 jnz .on
 test eax, HAS_START
 jz .on
 mov [now_raw], rbx
 mov rcx, [rbx + RAW.end]
 sub rcx, [rbx + RAW.start]
 test eax, HAS_END
 jnz .long
 xor ecx, ecx
 mov edx, DAY
 test eax, IS_WHOLE
 cmovnz ecx, edx
.long:
 xor edx, edx
 test rcx, rcx
 cmovs rcx, rdx
 mov [span], rcx
 test eax, HAS_INSTEAD
 jnz .once
 mov rcx, [rbx + RAW.rule]
 test rcx, rcx
 jz .once
 cmp byte [rcx], 0
 je .once
 call repeat
 jmp .on
.once:
 call_ occurs, [rbx + RAW.start]
.on:
 add rbx, RAW_size
 jmp .next
.out:
 leave_
endproc

; eax: does EVENT rsi come before EVENT rdi? By time, then by title.
proc before
 begin
 mov rax, [rsi + EVENT.start]
 cmp rax, [rdi + EVENT.start]
 jl .yes
 jg .no
 inv lstrcmpW, [rsi + EVENT.title], [rdi + EVENT.title]
 test eax, eax
 js .yes
.no:
 xor eax, eax
 jmp .out
.yes:
 mov eax, 1
.out:
 leave_
endproc
; Puts `found` in order, in ever smaller steps.
proc sort
 local %$held, EVENT_size
 begin
 mov r12, [found_n]
.gap:
 shr r12, 1
 jz .out
 mov r13, r12
.next:
 cmp r13, [found_n]
 jae .gap
 imul rsi, r13, EVENT_size
 add rsi, [found]
 lea rdi, [%$held]
 mov ecx, EVENT_size / 8
 rep movsq
 mov r14, r13
.back:
 cmp r14, r12
 jb .here
 mov rax, r14
 sub rax, r12
 imul rbx, rax, EVENT_size
 add rbx, [found]
 lea rsi, [%$held]
 mov rdi, rbx
 call before
 test eax, eax
 jz .here
 imul rdi, r14, EVENT_size
 add rdi, [found]
 mov rsi, rbx
 mov ecx, EVENT_size / 8
 rep movsq
 sub r14, r12
 jmp .back
.here:
 imul rdi, r14, EVENT_size
 add rdi, [found]
 lea rsi, [%$held]
 mov ecx, EVENT_size / 8
 rep movsq
 inc r13
 jmp .next
.out:
 leave_
endproc
; Puts `found` in place of the list everybody reads: in one block, texts and all. The last lists are kept for a while, as
; somebody may be in the middle of one.
proc ics_publish
 begin
 call sort
 imul edi, [found_n], EVENT_size
 lea edi, [rdi + 8]
 mov r12d, edi              ; where the texts begin
 mov rbx, [found]
 mov rsi, [found_n]
.measure:
 dec rsi
 js .make
 mov rcx, [rbx + EVENT.title]
 call wlen
 lea edi, [rdi + rax * 2 + 2]
 mov rcx, [rbx + EVENT.place]
 call wlen
 lea edi, [rdi + rax * 2 + 2]
 add rbx, EVENT_size
 jmp .measure
.make:
 mov ecx, edi
 call alloc
 mov r13, rax
 lea r14, [rax + r12]
 mov rsi, [found_n]
 mov [r13], rsi
 lea rdi, [r13 + 8]
 mov rbx, [found]
.copy:
 dec rsi
 js .swap
 mov [rdi + EVENT.title], r14
 call_ wcopy, r14, [rbx + EVENT.title]
 lea r14, [rax + 2]
 mov [rdi + EVENT.place], r14
 call_ wcopy, r14, [rbx + EVENT.place]
 lea r14, [rax + 2]
 mov rax, [rbx + EVENT.start]
 mov [rdi + EVENT.start], rax
 mov rax, [rbx + EVENT.end]
 mov [rdi + EVENT.end], rax
 mov rax, [rbx + EVENT.whole]
 mov [rdi + EVENT.whole], rax
 add rdi, EVENT_size
 add rbx, EVENT_size
 jmp .copy
.swap:
 xchg [ics_events], r13
 lea rbx, [old]
%assign i 0
%rep OLD_LISTS
 xchg [rbx + i * 8], r13
%assign i i + 1
%endrep
 call_ free_, r13
 mov qword [found_n], 0
 leave_
endproc

; --- fetching ---

; Where the last copy of address rcx is kept → rax
proc copy_of
 local %$b, 80
 begin
 mov rax, 0xcbf29ce484222325
 mov r8, 0x100000001b3
.letter:
 movzx edx, word [rcx]
 add rcx, 2
 test edx, edx
 jz .name
 xor rax, rdx
 imul rax, r8
 jmp .letter
.name:
 mov rsi, rax
 lea rdi, [%$b]
 lw rdx, "calendar-"
 call_ wcopy, rdi
 mov rdi, rax
 mov ecx, 16
.digit:
 rol rsi, 4
 mov eax, esi
 and eax, 15
 cmp eax, 10
 jb .low
 add eax, 'a' - '0' - 10
.low:
 add eax, '0'
 stosw
 dec ecx
 jnz .digit
 lw rdx, ".ics"
 call_ wcopy, rdi
 call_ own_file, &%$b
 leave_
endproc
; eax: 1 when the rdx bytes at rcx are a calendar
proc is_calendar
 begin
 test rcx, rcx
 jz .no
 mov rbx, rcx
 lea rsi, [rcx + rdx - 15]
.next:
 cmp rbx, rsi
 ja .no
 mov rax, 'BEGIN:VC'
 cmp [rbx], rax
 jne .on
 mov eax, 1
 jmp .out
.on:
 inc rbx
 jmp .next
.no:
 xor eax, eax
.out:
 leave_
endproc
; Calendar rcx, a file or an address → rax: its bytes, a zero after them, or 0; edx: how many. One that cannot be fetched
; keeps its last copy.
proc fetch_one
 local %$n
 begin
 mov rbx, rcx
 mov qword [%$n], 0
 lw rdx, "webcal://"
 call wstarts
 test eax, eax
 jz .address
 lw rcx, "https://"
 lea rdx, [rbx + 18]
 call wjoin
 mov rbx, rax
.address:
 lw rdx, "https://"
 call_ wstarts, rbx
 test eax, eax
 jnz .web
 call_ file_read, rbx, &%$n
 jmp .read
.web:
 call_ copy_of, rbx
 mov r12, rax
 call_ web_get, rbx, 0, &%$n
 mov rsi, rax
 call_ is_calendar, rsi, [%$n]
 test eax, eax
 jz .copy
 call_ file_write, r12, rsi, dword [%$n]
 ; A copy of our own, with a zero at its end
 mov ecx, [%$n]
 inc ecx
 call scratch
 mov rdi, rax
 mov ecx, [%$n]
 rep movsb
 jmp .out
.copy:
 mov dword [failed_], 1
 call_ file_read, r12, &%$n
.read:
 test rax, rax
 jz .out
 mov rsi, rax
 call_ is_calendar, rax, [%$n]
 test eax, eax
 mov eax, 0
 cmovnz rax, rsi
.out:
 mov edx, [%$n]
 leave_
endproc
; Reads all calendars of the settings.
proc read_calendars
 local %$list
 local %$today
 begin
 call date_now
 call_ date_split, rax
 mov [%$today], eax
 mov dword [failed_], 0
 lw rcx, "feeds.calendars"
 call cfg_get
 mov [known], rax
 test rax, rax
 jz .publish
 lw rdx, ""
 call_ wjoin, rax
 mov rbx, rax
.next:
 mov rsi, rbx
.letter:
 movzx eax, word [rbx]
 test eax, eax
 jz .one
 cmp eax, '|'
 je .cut
 add rbx, 2
 jmp .letter
.cut:
 mov word [rbx], 0
 add rbx, 2
.one:
 cmp word [rsi], 0
 je .on
 call_ fetch_one, rsi
 test rax, rax
 jz .on
 mov r8d, [%$today]
 lea r9d, [r8 + 370]
 sub r8d, 60
 call_ ics_read, rax
.on:
 cmp word [rbx], 0
 jne .next
.publish:
 call ics_publish
 call_ changed, TP_LISTS | TP_BAR
 leave_
endproc
; The thread itself
proc ics_thread
 begin
 call pool_mark
 mov rbx, rax
.round:
 call read_calendars
 call_ pool_drain, rbx
 mov eax, 30 * 60000
 mov ecx, 5 * 60000         ; the network may only just be waking up
 cmp dword [failed_], 0
 cmovne eax, ecx
 inv WaitForSingleObject, [ring], rax
 jmp .round
 leave_
endproc
proc ics_begin
 begin
 inv CreateEventW, 0, 0, 0, 0
 mov [ring], rax
 mov dword [begun], 1
 lw rcx, "feeds.calendars"
 call cfg_get
 mov [known], rax
 call_ spawn, &ics_thread, 0
 leave_
endproc
; Have the calendars of the settings changed? Then they are read again. For the thread of the window; costs next to nothing.
proc ics_look
 begin
 cmp dword [begun], 0
 je .out
 lw rcx, "feeds.calendars"
 call cfg_get
 cmp rax, [known]
 je .out
 mov [known], rax
 inv SetEvent, [ring]
.out:
 leave_
endproc
