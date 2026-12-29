; What the user keeps for the day: to-dos, events of their own and a timer, and reading what they type for them. Everything
; here belongs to the thread of the window. The files are lines of plain text next to the settings.
%include "macros.inc"
%include "float.inc"
%include "model.inc"
%include "panel.inc"
%include "home.inc"
extern alloc, scratch, wlen, wcopy, wkeep, wjoin, wint, wtwo, wsame, now
extern date_days, date_civil, date_weekday, date_split, date_utc, date_now, date_today, date_clock, date_exact
extern ics_events, media_track, note_say, pill_alarm

section .bss
alignb 8
global todos, todos_n, owns, owns_n, agenda, agenda_n, home_timer, home_quiet, day_shown, day_home_open
global field_todo, field_agenda, field_timer
todos: resb TODO_size * MOST_KEPT
owns: resb OWN_size * MOST_KEPT
agenda: resb ENTRY_size * MOST_AGENDA   ; what `day_agenda` found last
timer: resb TIMER_size
home_timer: resq 1          ; TIMER, or 0
gone: resq 1                ; the text thrown away last; a spot may still have it
alarm: resq 1
field_todo: resb FIELD_size
field_agenda: resb FIELD_size
field_timer: resb FIELD_size
todos_n: resd 1
owns_n: resd 1
agenda_n: resd 1
home_quiet: resd 1          ; 1 while a focus timer runs
day_shown: resd 1           ; the day the calendar is on
day_home_open: resd 1       ; 1 while the panel is open
minute: resd 1              ; the one shown last

section .text

; --- numbers in texts ---

; Exactly edx digits at rcx → eax: the number, or -1; rcx: behind them
global day_digits
day_digits:
 xor eax, eax
.next:
 test edx, edx
 jz .out
 movzx r8d, word [rcx]
 sub r8d, '0'
 cmp r8d, 9
 ja .no
 imul eax, eax, 10
 add eax, r8d
 add rcx, 2
 dec edx
 jmp .next
.no:
 mov eax, -1
.out:
 ret
; The whole number that text rcx is, nothing before or after it → rax, or -1. More than twelve digits are no number either.
global day_whole
day_whole:
 xor eax, eax
 xor edx, edx
.next:
 movzx r8d, word [rcx]
 test r8d, r8d
 jz .end
 sub r8d, '0'
 cmp r8d, 9
 ja .no
 imul rax, rax, 10
 add rax, r8
 add rcx, 2
 inc edx
 cmp edx, 12
 jbe .next
.no:
 mov rax, -1
 ret
.end:
 test edx, edx
 jz .no
 ret

; --- files ---

; Gives each line of own file rcx to procedure rdx, which answers 1 when it could read it. A file with a line nobody can read
; is copied to `.bad` before the next change writes over it.
proc each_line
 local %$path
 local %$n
 local %$bad
 begin
 mov r12, rdx
 mov dword [%$bad], 0
 call own_file
 mov [%$path], rax
 mov edi, 5
.try:
 call_ file_read, [%$path], &%$n
 test rax, rax
 jnz .there
 inv GetFileAttributesW, [%$path]
 cmp eax, -1
 je .out                    ; there is none
 inv Sleep, 50              ; somebody else is busy with it
 dec edi
 jnz .try
 mov dword [%$bad], 1
 jmp .aside
.there:
 call_ from_utf8, rax, dword [%$n]
 mov rbx, rax
 cmp word [rbx], 0xFEFF     ; the mark some editors put in front
 jne .line
 add rbx, 2
.line:
 mov rsi, rbx
.letter:
 movzx eax, word [rbx]
 cmp eax, 10
 je .end
 cmp eax, 13
 je .end
 test eax, eax
 jz .last
 add rbx, 2
 jmp .letter
.end:
 mov word [rbx], 0
 add rbx, 2
 cmp word [rsi], 0
 je .line
 call_ r12, rsi
 test eax, eax
 jnz .line
 mov dword [%$bad], 1
 jmp .line
.last:
 cmp word [rsi], 0
 je .aside
 call_ r12, rsi
 test eax, eax
 jnz .aside
 mov dword [%$bad], 1
.aside:
 cmp dword [%$bad], 0
 je .out
 lw rdx, ".bad"
 call_ wjoin, [%$path]
 inv CopyFileW, [%$path], rax, 0
.out:
 leave_
endproc
; Writes what lies between rdx and r8, UTF-16, to own file rcx. Never while pictures are made.
proc write_lines
 begin
 cmp dword [demo_on], 0
 jne .out
 mov rsi, rdx
 mov word [r8], 0
 call own_file
 mov rbx, rax
 call_ to_utf8, rsi
 mov r8d, edx
 call_ file_write, rbx, rax, r8
.out:
 leave_
endproc
; `2026-05-14` at rcx → eax: the day, or -1; rcx: behind it
proc read_day
 begin
 call_ day_digits, _, 4
 mov ebx, eax
 test eax, eax
 js .no
 cmp word [rcx], '-'
 jne .no
 add rcx, 2
 call_ day_digits, _, 2
 mov esi, eax
 dec eax
 cmp eax, 11
 ja .no
 cmp word [rcx], '-'
 jne .no
 add rcx, 2
 call_ day_digits, _, 2
 mov edi, eax
 mov r12, rcx
 extern date_month_len
 call_ date_month_len, rbx, rsi
 lea ecx, [rdi - 1]
 cmp ecx, eax
 jae .no
 call_ date_days, rbx, rsi, rdi
 mov rcx, r12
 jmp .out
.no:
 mov eax, -1
.out:
 leave_
endproc
; Writes day edx to rcx like that → rax: the end
proc write_day
 begin
 mov rbx, rcx
 mov ecx, edx
 call date_civil
 mov esi, edx
 mov edi, r8d
 call_ wint, rbx, rax
 mov word [rax], '-'
 lea rcx, [rax + 2]
 mov edx, esi
 call wtwo
 mov word [rax], '-'
 lea rcx, [rax + 2]
 mov edx, edi
 call wtwo
 leave_
endproc

; `x 2026-05-14 Send the invoice`, `-` in front of what is still to be done
proc todo_line
 begin
 mov rbx, rcx
 cmp dword [todos_n], MOST_KEPT
 jae .no
 xor esi, esi
 cmp word [rbx], '-'
 je .day
 inc esi
 cmp word [rbx], 'x'
 jne .no
.day:
 cmp word [rbx + 2], ' '
 jne .no
 lea rcx, [rbx + 4]
 call read_day
 cmp eax, -1
 je .no
 cmp word [rcx], ' '
 jne .no
 mov edx, eax
 mov r8d, esi
 add rcx, 2
 call todo_add
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; A to-do: text rcx, day edx, r8d: done
proc todo_add
 begin
 mov edi, edx
 mov esi, r8d
 mov eax, [todos_n]
 cmp eax, MOST_KEPT
 jae .out
 inc dword [todos_n]
 imul eax, eax, TODO_size
 lea rbx, [todos]
 add rbx, rax
 call wkeep
 mov [rbx + TODO.text], rax
 mov [rbx + TODO.day], edi
 mov [rbx + TODO.done], esi
.out:
 leave_
endproc
; `2026-05-14 17:30 Call the bank`
proc own_line
 begin
 cmp dword [owns_n], MOST_KEPT
 jae .no
 call read_day
 cmp eax, -1
 je .no
 mov ebx, eax
 cmp word [rcx], ' '
 jne .no
 add rcx, 2
 call_ day_digits, _, 2
 mov esi, eax
 cmp eax, 24
 jae .no
 cmp word [rcx], ':'
 jne .no
 add rcx, 2
 call_ day_digits, _, 2
 cmp eax, 60
 jae .no
 cmp word [rcx], ' '
 jne .no
 imul esi, esi, 60
 add esi, eax
 add rcx, 2
 call_ own_add, _, rbx, rsi
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; An event: title rcx, day edx, r8d: minutes after midnight
proc own_add
 begin
 movsxd rdi, edx
 mov esi, r8d
 mov eax, [owns_n]
 cmp eax, MOST_KEPT
 jae .out
 inc dword [owns_n]
 imul eax, eax, OWN_size
 lea rbx, [owns]
 add rbx, rax
 call wkeep
 mov [rbx + OWN.title], rax
 imul rdi, rdi, 86400
 imul esi, esi, 60
 add rdi, rsi
 mov [rbx + OWN.start], rdi
.out:
 leave_
endproc
; Room for all texts of edx entries of 16 bytes at rcx, the text first in each → rax
proc room_for
 begin
 mov rbx, rcx
 mov esi, edx
 mov edi, 8
.next:
 dec esi
 js .out
 mov rcx, [rbx]
 call wlen
 lea edi, [rdi + rax + 32]  ; the rest of a line is shorter than that
 add rbx, 16
 jmp .next
.out:
 lea ecx, [rdi * 2]
 call scratch
 leave_
endproc
proc todos_save
 begin
 call_ room_for, &todos, dword [todos_n]
 mov r12, rax
 mov rdi, rax
 lea rbx, [todos]
 mov esi, [todos_n]
.next:
 dec esi
 js .write
 mov eax, 'x' | ' ' << 16
 cmp dword [rbx + TODO.done], 0
 jne .mark
 mov eax, '-' | ' ' << 16
.mark:
 mov [rdi], eax
 lea rcx, [rdi + 4]
 mov edx, [rbx + TODO.day]
 call write_day
 mov word [rax], ' '
 lea rcx, [rax + 2]
 mov rdx, [rbx + TODO.text]
 call wcopy
 mov dword [rax], 13 | 10 << 16
 lea rdi, [rax + 4]
 add rbx, TODO_size
 jmp .next
.write:
 lw rcx, "todos.txt"
 call_ write_lines, _, r12, rdi
 call_ changed, TP_LISTS
 leave_
endproc
proc owns_save
 begin
 call_ room_for, &owns, dword [owns_n]
 mov r12, rax
 mov rdi, rax
 lea rbx, [owns]
 mov esi, [owns_n]
.next:
 dec esi
 js .write
 call_ date_split, [rbx + OWN.start]
 mov r13d, edx
 call_ write_day, rdi, rax
 mov word [rax], ' '
 lea rcx, [rax + 2]
 mov eax, r13d
 xor edx, edx
 mov r8d, 3600
 div r8d
 mov r13d, edx
 mov edx, eax
 call wtwo
 mov word [rax], ':'
 lea rcx, [rax + 2]
 mov eax, r13d
 xor edx, edx
 mov r8d, 60
 div r8d
 mov edx, eax
 call wtwo
 mov word [rax], ' '
 lea rcx, [rax + 2]
 mov rdx, [rbx + OWN.title]
 call wcopy
 mov dword [rax], 13 | 10 << 16
 lea rdi, [rax + 4]
 add rbx, OWN_size
 jmp .next
.write:
 lw rcx, "events.txt"
 call_ write_lines, _, r12, rdi
 call_ changed, TP_LISTS | TP_BAR
 leave_
endproc

; Takes entry edx of 16 bytes out of the list rcx with r8d of them → eax: 1 when there was one. Its text stays until the next
; one goes: what is on the screen may still point to it.
proc take_out
 begin
 cmp edx, r8d
 jae .no
 mov ebx, r8d
 sub ebx, edx
 dec ebx
 shl edx, 4
 lea rsi, [rcx + rdx]
 mov rdi, [rsi]
 mov rcx, [gone]
 mov [gone], rdi
 extern free_
 call free_
 mov rdi, rsi
 add rsi, 16
 mov ecx, ebx
 shl ecx, 1
 rep movsq
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; To-do ecx is done, or it is not.
proc todo_done
 begin
 cmp ecx, [todos_n]
 jae .out
 shl ecx, 4
 lea rax, [todos]
 xor dword [rax + rcx + TODO.done], 1
 call todos_save
.out:
 leave_
endproc
proc todo_delete
 begin
 mov edx, ecx
 call_ take_out, &todos, _, dword [todos_n]
 sub [todos_n], eax
 call todos_save
 leave_
endproc
proc own_delete
 begin
 mov edx, ecx
 call_ take_out, &owns, _, dword [owns_n]
 sub [owns_n], eax
 call owns_save
 leave_
endproc
; To-dos ticked off before today have done their duty, and nobody looks at events three months old. The files follow with
; the next change.
proc day_tidy
 begin
 call date_today
 mov esi, eax
 mov ebx, [todos_n]
.todo:
 dec ebx
 js .events
 mov eax, ebx
 shl eax, 4
 lea rcx, [todos]
 add rax, rcx
 cmp dword [rax + TODO.done], 0
 je .todo
 cmp [rax + TODO.day], esi
 jge .todo
 call_ take_out, rcx, rbx, dword [todos_n]
 sub [todos_n], eax
 jmp .todo
.events:
 lea eax, [rsi - 90]
 movsxd rsi, eax
 imul rsi, rsi, 86400
 mov ebx, [owns_n]
.event:
 dec ebx
 js .out
 mov eax, ebx
 shl eax, 4
 lea rcx, [owns]
 cmp [rcx + rax + OWN.start], rsi
 jge .event
 call_ take_out, rcx, rbx, dword [owns_n]
 sub [owns_n], eax
 jmp .event
.out:
 leave_
endproc

; --- the agenda ---

; Puts an entry into `agenda`, in its place: by time, then by title. rcx: ENTRY
proc agenda_put
 begin
 mov rsi, rcx
 mov eax, [agenda_n]
 cmp eax, MOST_AGENDA
 jae .out
 inc dword [agenda_n]
 imul edi, eax, ENTRY_size
 lea rbx, [agenda]
 add rdi, rbx
.back:
 cmp rdi, rbx
 je .here
 mov rax, [rsi + ENTRY.start]
 cmp rax, [rdi - ENTRY_size + ENTRY.start]
 jg .here
 jl .move
 inv lstrcmpW, [rsi + ENTRY.title], [rdi - ENTRY_size + ENTRY.title]
 test eax, eax
 jns .here
.move:
%assign i 0
%rep ENTRY_size / 8
 mov rax, [rdi - ENTRY_size + i]
 mov [rdi + i], rax
%assign i i + 8
%endrep
 sub rdi, ENTRY_size
 jmp .back
.here:
 mov ecx, ENTRY_size / 8
 rep movsq
.out:
 leave_
endproc
; What happens on day ecx, own events included → `agenda`, eax: how many
proc day_agenda
 local %$e, ENTRY_size
 local %$from
 local %$to
 begin
 mov dword [agenda_n], 0
 movsxd rax, ecx
 imul rax, rax, 86400
 mov [%$from], rax
 add rax, 86400
 mov [%$to], rax
 mov rbx, [ics_events]
 test rbx, rbx
 jz .own
 mov rsi, [rbx]
 add rbx, 8
.event:
 dec rsi
 js .own
 mov rax, [rbx + EVENT.start]
 cmp rax, [%$to]
 jge .own                   ; they are in order
 mov rcx, [rbx + EVENT.end]
 lea rdx, [rax + 1]
 cmp rcx, rdx
 cmovl rcx, rdx
 cmp rcx, [%$from]
 jle .skip
 mov rcx, [rbx + EVENT.end]
 cmp dword [rbx + EVENT.whole], 0
 je .timed
 mov rax, [%$from]
 mov rcx, [%$to]
.timed:
 mov [%$e + ENTRY.start], rax
 mov [%$e + ENTRY.end], rcx
 mov rax, [rbx + EVENT.title]
 mov [%$e + ENTRY.title], rax
 mov rax, [rbx + EVENT.place]
 mov [%$e + ENTRY.place], rax
 mov qword [%$e + ENTRY.own], -1
 call_ agenda_put, &%$e
.skip:
 add rbx, EVENT_size
 jmp .event
.own:
 lea rbx, [owns]
 xor esi, esi
.mine:
 cmp esi, [owns_n]
 jae .out
 mov rax, [rbx + OWN.start]
 cmp rax, [%$from]
 jl .on
 cmp rax, [%$to]
 jge .on
 mov [%$e + ENTRY.start], rax
 mov [%$e + ENTRY.end], rax
 mov rax, [rbx + OWN.title]
 mov [%$e + ENTRY.title], rax
 mov qword [%$e + ENTRY.place], 0
 mov [%$e + ENTRY.own], rsi
 call_ agenda_put, &%$e
.on:
 add rbx, OWN_size
 inc esi
 jmp .mine
.out:
 mov eax, [agenda_n]
 leave_
endproc
; The event that begins within the hour, or began five minutes ago → rax: EVENT, or 0
proc day_next
 begin
 call date_now
 lea rsi, [rax - 300]
 lea rdi, [rax + 3600]
 mov rbx, [ics_events]
 test rbx, rbx
 jz .none
 mov rcx, [rbx]
 add rbx, 8
.next:
 dec rcx
 js .none
 mov rax, [rbx + EVENT.start]
 cmp rax, rdi
 jg .none
 cmp rax, rsi
 jl .on
 cmp dword [rbx + EVENT.whole], 0
 jne .on
 mov rax, rbx
 jmp .out
.on:
 add rbx, EVENT_size
 jmp .next
.none:
 xor eax, eax
.out:
 leave_
endproc

; --- reading what is typed ---

; Is text rcx one of the words at rdx, each with its zero, an empty one at the end? → eax: which one from 1, or 0
proc one_of
 begin
 mov rsi, rcx
 mov rbx, rdx
 xor edi, edi
.next:
 cmp word [rbx], 0
 je .no
 inc edi
 call_ wsame, rsi, rbx
 test eax, eax
 jnz .this
.skip:
 add rbx, 2
 cmp word [rbx - 2], 0
 jne .skip
 jmp .next
.no:
 xor edi, edi
.this:
 mov eax, edi
 leave_
endproc
; Lower case copy of text rcx, until the end of the turn → rax
proc lower
 begin
 lw rdx, ""
 call wjoin
 mov rbx, rax
 inv CharLowerW, rbx
 mov rax, rbx
 leave_
endproc
; `15:30`, `12.00`, `3pm` → eax: minutes after midnight, or -1. rcx: in small letters; may be changed
proc time_of
 begin
 mov rbx, rcx
 call wlen
 mov esi, eax
 xor edi, edi               ; 1: am, 2: pm
 cmp esi, 3
 jb .numbers
 mov eax, [rbx + rsi * 2 - 4]
 mov ecx, 1
 cmp eax, 'a' | 'm' << 16
 je .half
 inc ecx
 cmp eax, 'p' | 'm' << 16
 jne .numbers
.half:
 mov edi, ecx
 mov word [rbx + rsi * 2 - 4], 0
.numbers:
 xor r12d, r12d             ; minutes
 mov rax, rbx
.find:
 movzx ecx, word [rax]
 test ecx, ecx
 jz .hours
 cmp ecx, ':'
 je .split
 cmp ecx, '.'
 je .split
 add rax, 2
 jmp .find
.split:
 mov word [rax], 0
 lea rcx, [rax + 2]
 call_ day_digits, _, 2
 cmp eax, 60
 jae .no                    ; or no number, which is far beyond as well
 cmp word [rcx], 0
 jne .no
 mov r12d, eax
 jmp .hour
.hours:
 test edi, edi              ; a number alone is no time
 jz .no
.hour:
 call_ day_whole, rbx
 test edi, edi
 jz .day
 lea rcx, [rax - 1]
 cmp rcx, 12
 jae .no
 cmp eax, 12
 jne .noon
 xor eax, eax
.noon:
 cmp edi, 2
 jne .day
 add eax, 12
.day:
 cmp rax, 24
 jae .no
 imul eax, eax, 60
 add eax, r12d
 jmp .out
.no:
 mov eax, -1
.out:
 leave_
endproc
; The day word rcx means, seen from day edx → eax, or -1. In small letters. The user may write Polish too.
proc day_of
 begin
 mov rbx, rcx
 mov esi, edx
 call_ one_of, rbx, &.near
 mov edi, eax
 test eax, eax
 jz .weekday
 lea rcx, [.ahead]
 movzx eax, byte [rcx + rdi - 1]
 add eax, esi
 jmp .out
.weekday:
 call_ one_of, rbx, &.days
 mov edi, eax
 test eax, eax
 jz .no
 lea rcx, [.which]
 movzx edi, byte [rcx + rdi - 1]
 call_ date_weekday, rsi
 sub edi, eax
 jg .later
 add edi, 7                 ; today's name means the next one
.later:
 lea eax, [rsi + rdi]
 jmp .out
.no:
 mov eax, -1
.out:
 leave_
[section .rdata]
align 2
.near: dw W("today"), 0, W("dzisiaj"), 0, W("dziś"), 0, W("dzis"), 0, W("tomorrow"), 0, W("jutro"), 0, W("pojutrze"), 0, 0
.days: dw W("monday"), 0, W("mon"), 0, W("poniedziałek"), 0, W("poniedzialek"), 0, W("pon"), 0
 dw W("tuesday"), 0, W("tue"), 0, W("wtorek"), 0, W("wt"), 0
 dw W("wednesday"), 0, W("wed"), 0, W("środa"), 0, W("środę"), 0, W("sroda"), 0, W("srode"), 0, W("śr"), 0
 dw W("thursday"), 0, W("thu"), 0, W("czwartek"), 0, W("czw"), 0
 dw W("friday"), 0, W("fri"), 0, W("piątek"), 0, W("piatek"), 0, W("pt"), 0
 dw W("saturday"), 0, W("sat"), 0, W("sobota"), 0, W("sobotę"), 0, W("sobote"), 0, W("sob"), 0
 dw W("sunday"), 0, W("sun"), 0, W("niedziela"), 0, W("niedzielę"), 0, W("niedziele"), 0, W("nd"), 0, 0
.ahead: db 0, 0, 0, 0, 1, 1, 2
.which: db 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5, 6, 6, 6, 6, 6, 6
__?SECT?__
endproc
; Cuts characters r8d and r9d off both ends of text rcx, which is changed → rax: where it begins now
proc trim_ends
 begin
 mov rbx, rcx
.front:
 movzx eax, word [rbx]
 test eax, eax
 jz .out
 cmp eax, r8d
 je .off
 cmp eax, r9d
 jne .back
.off:
 add rbx, 2
 jmp .front
.back:
 call_ wlen, rbx
.last:
 movzx ecx, word [rbx + rax * 2 - 2]
 cmp ecx, r8d
 je .cut
 cmp ecx, r9d
 jne .out
.cut:
 dec eax
 mov word [rbx + rax * 2], 0
 jmp .last
.out:
 mov rax, rbx
 leave_
endproc

MOST_WORDS equ 160
; `Dentist tomorrow 3pm` in rcx, on day edx → eax: 1 when it says anything; r8: ENTRY gets the title, the day in `own` and
; minutes after midnight in `start`, -1 when no time was named. The title lives until the end of the turn.
proc day_parse
 local %$words, MOST_WORDS * 8
 local %$out
 local %$today
 local %$day
 local %$minutes
 local %$text
 begin
 mov [%$out], r8
 mov [%$today], edx
 mov [%$day], edx
 mov dword [%$minutes], -1
 lw rdx, ""
 call wjoin                 ; a copy that may be cut up
 mov rbx, rax
 xor r12d, r12d             ; words that belong to the title
.word:
 movzx eax, word [rbx]
 test eax, eax
 jz .join
 cmp eax, ' '
 jbe .space
 cmp eax, 0xA0
 je .space
 mov rsi, rbx
.letter:
 add rbx, 2
 movzx eax, word [rbx]
 test eax, eax
 jz .read
 cmp eax, 0xA0
 je .ends
 cmp eax, ' '
 ja .letter
.ends:
 mov word [rbx], 0
 add rbx, 2
.read:
 call_ lower, rsi
 mov r8d, ','
 mov r9d, ';'
 call_ trim_ends, rax
 mov rdi, rax
 cmp dword [%$minutes], -1
 jne .date
 ; `3 pm`
 mov eax, [rbx]
 or eax, 0x200020
 mov r13d, eax
 cmp eax, 'p' | 'm' << 16
 je .joined
 cmp eax, 'a' | 'm' << 16
 jne .time
.joined:
 cmp word [rbx + 4], ' '
 ja .time
 mov [%$text], r13d
 mov word [%$text + 4], 0
 call_ wjoin, rdi, &%$text
 call_ time_of, rax
 cmp eax, -1
 je .time
 add rbx, 4
 jmp .timed
.time:
 call_ lower, rdi
 call_ time_of, rax
 cmp eax, -1
 je .date
.timed:
 mov [%$minutes], eax
 jmp .joiner
.date:
 mov eax, [%$day]
 cmp eax, [%$today]
 jne .title
 call_ day_of, rdi, dword [%$today]
 cmp eax, -1
 je .title
 mov [%$day], eax
.joiner:
 ; `at 3pm`, `on Friday`: the little word goes as well.
 test r12d, r12d
 jz .word
 lea rax, [%$words]
 call_ lower, [rax + r12 * 8 - 8]
 call_ one_of, rax, &.joiners
 cmp eax, 1
 sbb eax, eax
 inc eax
 sub r12d, eax
 jmp .word
.title:
 cmp r12d, MOST_WORDS
 jae .word
 lea rax, [%$words]
 mov [rax + r12 * 8], rsi
 inc r12d
 jmp .word
.space:
 add rbx, 2
 jmp .word
.join:
 call_ scratch, 2048
 mov rdi, rax
 mov [%$text], rax
 xor esi, esi
.next:
 cmp esi, r12d
 jae .joined_all
 test esi, esi
 jz .first
 mov word [rdi], ' '
 add rdi, 2
.first:
 lea rax, [%$words]
 call_ wcopy, rdi, [rax + rsi * 8]
 mov rdi, rax
 inc esi
 jmp .next
.joined_all:
 mov r8d, ','
 mov r9d, ' '
 call_ trim_ends, [%$text]
 cmp word [rax], 0
 je .nothing
 mov rcx, [%$out]
 mov [rcx + ENTRY.title], rax
 movsxd rax, dword [%$day]
 mov [rcx + ENTRY.own], rax
 movsxd rax, dword [%$minutes]
 mov [rcx + ENTRY.start], rax
 mov eax, 1
 jmp .out
.nothing:
 xor eax, eax
.out:
 leave_
[section .rdata]
align 2
.joiners: dw W("at"), 0, W("on"), 0, W("o"), 0, W("w"), 0, W("we"), 0, W("na"), 0, W("@"), 0, 0
__?SECT?__
endproc

; `25`, `10m`, `1h 30m`, `1h 30`, `90s`, `1:30` in rcx → eax: seconds, 0 when it is not a time or longer than a day
proc day_duration
 local %$unit, 32
 local %$total
 begin
 call lower
 mov r8d, ' '
 mov r9d, 9
 call_ trim_ends, rax
 mov rbx, rax
 call_ day_whole, rbx
 cmp rax, -1
 je .parts
 lea rcx, [rax - 1]
 cmp rcx, 1440
 jae .no
 imul eax, eax, 60
 jmp .out
.parts:
 mov qword [%$total], 0
 extern wfind
 call_ wfind, rbx, ':'
 test rax, rax
 jz .units
 ; minutes and seconds
 mov word [rax], 0
 lea rsi, [rax + 2]
 call_ day_whole, rbx
 cmp rax, -1
 je .no
 imul rdi, rax, 60
 call_ day_whole, rsi
 cmp rax, -1
 je .no
 add rax, rdi
 jmp .check
.units:
 xor r12d, r12d             ; what the unit before was worth
.number:
 ; Anything that is neither a letter nor a digit only separates.
 movzx eax, word [rbx]
 test eax, eax
 jz .sum
 call_ is_letter, rax
 test eax, eax
 jnz .no                    ; a unit without a number
 movzx eax, word [rbx]
 sub eax, '0'
 cmp eax, 9
 jbe .digits
 add rbx, 2
 jmp .number
.digits:
 xor esi, esi
 xor r13d, r13d
.digit:
 movzx eax, word [rbx]
 mov ecx, eax
 sub ecx, '0'
 cmp ecx, 9
 ja .unit
 imul rsi, rsi, 10
 add rsi, rcx
 add rbx, 2
 inc r13d
 cmp r13d, 8
 ja .no
 jmp .digit
.unit:
 lea rdi, [%$unit]
.gather:
 movzx eax, word [rbx]
 test eax, eax
 jz .named
 mov r13d, eax
 call_ is_letter, rax
 test eax, eax
 jnz .letter
 lea eax, [r13 - '0']
 cmp eax, 9
 jbe .named
 add rbx, 2
 jmp .gather
.letter:
 mov [rdi], r13w
 add rdi, 2
 add rbx, 2
 lea rax, [%$unit + 24]
 cmp rdi, rax
 jae .no
 jmp .gather
.named:
 mov word [rdi], 0
 cmp word [%$unit], 0
 jne .word
 ; `1h 30`: what follows hours are minutes.
 cmp r12d, 3600
 jne .no
 mov eax, 60
 jmp .worth
.word:
 mov r13d, 3600
 call_ one_of, &%$unit, &.hours
 test eax, eax
 jnz .known
 mov r13d, 60
 call_ one_of, &%$unit, &.minutes
 test eax, eax
 jnz .known
 mov r13d, 1
 call_ one_of, &%$unit, &.seconds
 test eax, eax
 jz .no
.known:
 mov eax, r13d
.worth:
 mov r12d, eax
 imul rsi, rax
 add [%$total], rsi
 jmp .number
.sum:
 mov rax, [%$total]
.check:
 cmp rax, 86400
 jbe .out
.no:
 xor eax, eax
.out:
 leave_
[section .rdata]
align 2
.hours: dw W("h"), 0, W("hr"), 0, W("hour"), 0, W("hours"), 0, W("godz"), 0, W("g"), 0, 0
.minutes: dw W("m"), 0, W("min"), 0, W("mins"), 0, W("minutes"), 0, W("minut"), 0, 0
.seconds: dw W("s"), 0, W("sec"), 0, W("secs"), 0, W("sek"), 0, 0
__?SECT?__
endproc
proc is_letter
 begin
 inv IsCharAlphaW, rcx
 leave_
endproc

; Enter in one of the fields: rcx → eax: what the panel has to do
proc day_submit
 local %$e, ENTRY_size
 begin
 mov rbx, rcx
 lea rax, [field_timer]
 cmp rbx, rax
 je .timer
 call date_today
 mov esi, eax
 call_ day_parse, &rbx + FIELD.text, rsi, &%$e
 test eax, eax
 jz .nothing
 mov edi, [%$e + ENTRY.own]
 lea rax, [field_agenda]
 cmp rbx, rax
 jne .todo
 ; On the page of another day, a day has to be named only to mean a different one.
 cmp edi, esi
 jne .event
 mov edi, [day_shown]
 jmp .event
.todo:
 cmp dword [%$e + ENTRY.start], -1
 jne .shown
 call_ todo_add, [%$e + ENTRY.title], rdi, 0
 call todos_save
 jmp .empty
.shown:
 mov [day_shown], edi
.event:
 mov eax, [%$e + ENTRY.start]
 xor ecx, ecx
 test eax, eax
 cmovs eax, ecx
 call_ own_add, [%$e + ENTRY.title], rdi, rax
 call owns_save
.empty:
 call_ field_set, rbx, 0
 mov eax, LAY
 jmp .out
.timer:
 call_ day_duration, &rbx + FIELD.text
 test eax, eax
 jz .nothing
 mov esi, eax
 call_ field_set, rbx, 0
 mov qword [field_on], 0
 call_ day_timer, rsi, 0
 mov eax, LAY
 jmp .out
.nothing:
 xor eax, eax
.out:
 leave_
endproc

; --- the timer ---

; Seconds left on it → xmm0, a double
proc day_left
 begin
 movsd xmm0, [timer + TIMER.left]
 cmp dword [timer + TIMER.paused], 0
 jne .out
 call now
 movsd xmm1, [timer + TIMER.ends]
 subsd xmm1, xmm0
 xorpd xmm0, xmm0
 maxsd xmm0, xmm1
.out:
 leave_
endproc
; Starts one of ecx seconds, edx: 1 for a time without alerts
proc day_timer
 begin
 mov ebx, ecx
 mov [timer + TIMER.total], ebx
 mov [timer + TIMER.focus], edx
 mov dword [timer + TIMER.paused], 0
 call now
 cvtsi2sd xmm1, ebx
 addsd xmm0, xmm1
 movsd [timer + TIMER.ends], xmm0
 lea rax, [timer]
 mov [home_timer], rax
 call timer_changed
 leave_
endproc
; Stops it for a while, or lets it go on.
proc day_pause
 begin
 cmp qword [home_timer], 0
 je .out
 cmp dword [timer + TIMER.paused], 0
 jne .on
 call day_left
 movsd [timer + TIMER.left], xmm0
 mov dword [timer + TIMER.paused], 1
 jmp .done
.on:
 mov dword [timer + TIMER.paused], 0
 call now
 addsd xmm0, [timer + TIMER.left]
 movsd [timer + TIMER.ends], xmm0
.done:
 call timer_changed
.out:
 leave_
endproc
proc day_stop
 begin
 mov qword [home_timer], 0
 call timer_changed
 leave_
endproc
; After every change: who has to know, and a file, so that it goes on when the program is started again. Total, milliseconds
; left, when that was, paused, focus.
proc timer_changed
 local %$b, 200
 begin
 xor eax, eax
 cmp qword [home_timer], 0
 je .quiet
 mov eax, [timer + TIMER.paused]
 xor eax, 1
 and eax, [timer + TIMER.focus]
.quiet:
 mov [home_quiet], eax
 cmp dword [demo_on], 0
 jne .out
 cmp qword [home_timer], 0
 jne .write
 lw rcx, "timer.txt"
 call own_file
 inv DeleteFileW, rax
 jmp .tell
.write:
 call_ wint, &%$b, dword [timer + TIMER.total]
 mov word [rax], ' '
 lea rbx, [rax + 2]
 call day_left
 ld_ xmm1, 1000.0
 mulsd xmm0, xmm1
 cvttsd2si rdx, xmm0
 call_ wint, rbx
 mov word [rax], ' '
 lea rbx, [rax + 2]
 call date_utc
 call_ wint, rbx, rax
 mov word [rax], ' '
 lea rcx, [rax + 2]
 mov edx, [timer + TIMER.paused]
 call wint
 mov word [rax], ' '
 lea rcx, [rax + 2]
 mov edx, [timer + TIMER.focus]
 call wint
 mov r8, rax
 lw rcx, "timer.txt"
 call_ write_lines, _, &%$b
.tell:
 call_ changed, TP_TIMER | TP_BAR
 call day_plan
.out:
 leave_
endproc
proc timer_line
 local %$v, 40
 begin
 mov rbx, rcx
 xor esi, esi
.next:
 mov rdi, rbx
.digit:
 movzx eax, word [rbx]
 test eax, eax
 jz .number
 add rbx, 2
 cmp eax, ' '
 jne .digit
 mov word [rbx - 2], 0
.number:
 call_ day_whole, rdi
 cmp rax, -1
 je .no
 mov [%$v + rsi * 8], rax
 inc esi
 cmp esi, 5
 jb .next
 mov rsi, [%$v + 8]
 cmp qword [%$v + 24], 0
 jne .still
 call date_utc
 sub rax, [%$v + 16]
 xor ecx, ecx
 test rax, rax
 cmovs rax, rcx             ; the clock was set back
 imul rax, rax, 1000
 sub rsi, rax
.still:
 mov eax, 1
 test rsi, rsi
 jle .out                   ; over long ago
 mov eax, [%$v]
 test eax, eax
 jz .no
 mov [timer + TIMER.total], eax
 mov eax, [%$v + 24]
 mov [timer + TIMER.paused], eax
 mov eax, [%$v + 32]
 mov [timer + TIMER.focus], eax
 cvtsi2sd xmm0, rsi
 ld_ xmm1, 1000.0
 divsd xmm0, xmm1
 movsd [timer + TIMER.left], xmm0
 movsd [%$v], xmm0
 call now
 addsd xmm0, [%$v]
 movsd [timer + TIMER.ends], xmm0
 lea rax, [timer]
 mov [home_timer], rax
 mov eax, [timer + TIMER.paused]
 xor eax, 1
 and eax, [timer + TIMER.focus]
 mov [home_quiet], eax
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; It has run out: a sound, and a word in the pill.
proc timer_done
 local %$b, 128
 begin
 mov ebx, [timer + TIMER.focus]
 call_ date_exact, &%$b, dword [timer + TIMER.total]
 call day_stop
 inv MessageBeep, 0x40
 lw rcx, "Time is up"
 test ebx, ebx
 jz .say
 lw rcx, "Focus is over"
.say:
 call_ note_say, _, &%$b
 leave_
endproc

; --- the hand of the clock ---

; Sets the one alarm for the next moment at which something looks different.
proc day_plan
 local %$ms
 begin
 cmp dword [demo_on], 0
 jne .out
 ; the next minute
 call date_utc
 xor edx, edx
 mov ecx, 60
 div rcx
 imul ebx, edx, -1000
 add ebx, 60020
 cmp qword [home_timer], 0
 je .music
 cmp dword [timer + TIMER.paused], 0
 jne .music
 ; the next second of the timer, a hair after it has changed
 call day_left
 ld_ xmm1, 1000.0
 mulsd xmm0, xmm1
 cvttsd2si rax, xmm0
 mov ecx, 1
 test rax, rax
 jz .second
 xor edx, edx
 mov ecx, 1000
 div rcx
 lea ecx, [rdx + 2]
.second:
 cmp ecx, ebx
 cmovb ebx, ecx
.music:
 cmp dword [day_home_open], 0
 je .pill
 call media_track
 test rax, rax
 jz .pill
 cmp dword [rax + TRACK.playing], 0
 je .pill
 cmp ebx, 1000
 jbe .pill
 mov ebx, 1000
.pill:
 extern pill_next
 call pill_next
 cmp eax, ebx
 cmovb ebx, eax
 cmp ebx, 10
 jae .set
 mov ebx, 10
.set:
 inv SetTimer, 0, [alarm], rbx, &day_alarm
 mov [alarm], rax
.out:
 leave_
endproc
; Windows calls this from the loop of the window's thread.
proc day_alarm
 begin
 xor ebx, ebx
 cmp qword [home_timer], 0
 je .minute
 cmp dword [timer + TIMER.paused], 0
 jne .minute
 or ebx, TP_TIMER | TP_BAR
 call day_left
 xorpd xmm1, xmm1
 ucomisd xmm0, xmm1
 ja .minute
 call timer_done
.minute:
 call date_utc
 xor edx, edx
 mov ecx, 60
 div rcx
 cmp eax, [minute]
 je .music
 mov [minute], eax
 or ebx, TP_CLOCK | TP_BAR
.music:
 cmp dword [day_home_open], 0
 je .pill
 call media_track
 test rax, rax
 jz .pill
 cmp dword [rax + TRACK.playing], 0
 je .pill
 or ebx, TP_MEDIA
.pill:
 call pill_alarm
 or ebx, eax
 jz .plan
 call_ changed, rbx
.plan:
 call day_plan
 leave_
endproc

proc day_begin
 begin
 lw rcx, "todos.txt"
 call_ each_line, _, &todo_line
 lw rcx, "events.txt"
 call_ each_line, _, &own_line
 lw rcx, "timer.txt"
 call_ each_line, _, &timer_line
 call day_tidy
 call date_today
 mov [day_shown], eax
 call day_plan
 leave_
endproc
