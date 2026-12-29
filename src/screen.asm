; Screen time: how long each app was in front, for the last sixty days. Kept in screen.txt, a line for each app and day:
; the day, the seconds, the app. Days are counted from the first of January 1601, a Monday. All of it is for the thread of the window.
%include "macros.inc"
%include "float.inc"
%include "model.inc"
%include "panel.inc"
%include "stats.inc"
extern wkeep, wlen, wsame, wcopy, wint, scratch, wins, wins_n

MOST_SPENT equ 8192
DAYS_KEPT equ 60
DAY_LONG equ 864000000000   ; in 100 nanoseconds
IDLE equ 180000             ; nobody has touched anything for so long: nobody is there
GAP equ 300000              ; the computer slept, or something else is wrong
SAVE_AFTER equ 60000

section .bss
alignb 8
spent: resb SPENT_size * MOST_SPENT
used: resq 1                ; the app in front, or 0
used_at: resq 1             ; until when its time was counted, in milliseconds
save_at: resq 1             ; when to write it down, 0 for nothing new
spent_n: resd 1
newest: resd 1              ; the last day something was added to
dark: resd 1                ; the screen is off

section .text
; Reads what is known. `stats_begin` calls it.
proc screen_begin
 local %$n
 begin
 inv GetTickCount64
 mov [used_at], rax
 lw rcx, "screen.txt"
 call own_file
 call_ file_read, rax, &%$n
 test rax, rax
 jz .out
 call_ from_utf8, rax, dword [%$n]
 call_ wkeep, rax           ; the names stay where they are
 mov rbx, rax
 xor edi, edi
.line:
 cmp word [rbx], 0
 je .out
 cmp edi, MOST_SPENT
 jae .out
 call .number
 mov r12d, eax
 call .number
 mov r13d, eax
 mov rsi, rbx               ; the app
.letter:
 movzx eax, word [rbx]
 cmp eax, 32
 jb .end
 add rbx, 2
 jmp .letter
.end:
 mov word [rbx], 0
 test eax, eax
 jz .put
.skip:
 add rbx, 2
 cmp word [rbx], 10
 je .skip
.put:
 ; A line that makes no sense is left out.
 test r12d, r12d
 jz .line
 test r13d, r13d
 jle .line
 cmp word [rsi], 0
 je .line
 mov eax, edi
 shl eax, 4
 lea rcx, [spent]
 add rcx, rax
 mov [rcx + SPENT.day], r12d
 mov [rcx + SPENT.secs], r13d
 mov [rcx + SPENT.app], rsi
 inc edi
 jmp .line
.out:
 mov [spent_n], edi
 leave_
; A number at rbx and the space behind it → eax
.number:
 xor eax, eax
.digit:
 movzx ecx, word [rbx]
 sub ecx, '0'
 cmp ecx, 9
 ja .past
 imul eax, eax, 10
 add eax, ecx
 add rbx, 2
 jmp .digit
.past:
 cmp word [rbx], ' '
 jne .read
 add rbx, 2
.read:
 ret
endproc
; Writes it down → eax: 1 when it worked. The core calls it at the end; in between it happens by itself.
proc screen_save
 begin
 mov dword [save_at], 0
 mov dword [save_at + 4], 0
 lea rbx, [spent]
 mov esi, [spent_n]
 mov edi, 1
.measure:
 test esi, esi
 jz .room
 call_ wlen, [rbx + SPENT.app]
 lea edi, [rdi + rax + 26]  ; two numbers, two spaces and the end of the line
 add rbx, SPENT_size
 dec esi
 jmp .measure
.room:
 lea ecx, [rdi * 2]
 call scratch
 mov r12, rax
 mov rdi, rax
 lea rbx, [spent]
 mov esi, [spent_n]
.next:
 test esi, esi
 jz .write
 mov edx, [rbx + SPENT.day]
 call_ wint, rdi
 mov word [rax], ' '
 lea rcx, [rax + 2]
 mov edx, [rbx + SPENT.secs]
 call wint
 mov word [rax], ' '
 lea rcx, [rax + 2]
 mov rdx, [rbx + SPENT.app]
 call wcopy
 mov dword [rax], 13 | 10 << 16
 lea rdi, [rax + 4]
 mov word [rdi], 0
 add rbx, SPENT_size
 dec esi
 jmp .next
.write:
 call_ to_utf8, r12
 mov rbx, rax
 mov esi, edx
 lw rcx, "screen.txt"
 call own_file
 call_ file_write, rax, rbx, rsi
 test eax, eax
 jnz .out
 ; The disk may be full or busy: again in half a minute.
 inv GetTickCount64
 add rax, SAVE_AFTER / 2
 mov [save_at], rax
 xor eax, eax
.out:
 leave_
endproc

; Gives the time since the last look to the app that was in front, unless nobody was there, and looks who is in front now. Every few
; seconds, and whenever another window came to the front (after `arrange`).
proc screen_tick
 local %$i, LASTINPUTINFO_size
 local %$pid
 begin
 inv GetTickCount64
 mov rbx, rax
 mov rsi, rax
 sub rsi, [used_at]
 cmp rsi, 1000
 jb .front                  ; it adds up
 cmp dword [dark], 0
 jne .lost
 cmp qword [used], 0
 je .lost
 cmp rsi, GAP
 ja .lost
 mov dword [%$i], LASTINPUTINFO_size
 inv GetLastInputInfo, &%$i
 test eax, eax
 jz .lost
 mov eax, ebx               ; the same clock, but it begins anew after 49 days
 sub eax, [%$i + LASTINPUTINFO.dw_time]
 cmp eax, IDLE
 jae .lost
 mov rax, rsi
 xor edx, edx
 mov ecx, 1000
 div rcx
 mov edi, eax
 imul rax, rax, 1000
 add [used_at], rax         ; what is less than a second stays for the next time
 call screen_today
 mov ecx, eax
 call_ screen_add, _, [used], rdi
 cmp qword [save_at], 0
 jne .told
 lea rax, [rbx + SAVE_AFTER]
 mov [save_at], rax
.told:
 call_ changed, TP_SCREEN
 jmp .front
.lost:
 mov [used_at], rbx
.front:
 inv GetForegroundWindow
 test rax, rax
 jz .save
 inv GetAncestor, rax, 3
 test rax, rax
 jz .save
 mov rsi, rax
 ; Our own panels are not what somebody works with.
 inv GetWindowThreadProcessId, rsi, &%$pid
 inv GetCurrentProcessId
 cmp eax, [%$pid]
 je .save
 xor edx, edx
 lea rcx, [wins]
 mov eax, [wins_n]
.look:
 test eax, eax
 jz .found
 cmp [rcx + WIN.hwnd], rsi
 je .this
 add rcx, WIN_size
 dec eax
 jmp .look
.this:
 mov rdx, [rcx + WIN.rec]
 mov rdx, [rdx + REC.id]
 cmp word [rdx], '?'        ; nobody knows whose it is
 jne .found
 xor edx, edx
.found:
 mov [used], rdx
.save:
 mov rax, [save_at]
 test rax, rax
 jz .out
 cmp rbx, rax
 jb .out
 call screen_save
.out:
 leave_
endproc
; ecx: 1 when the screen went on, 0 when it went off
proc screen_visible
 begin
 mov ebx, ecx
 call screen_tick
 xor ebx, 1
 mov [dark], ebx
 leave_
endproc

; r8d more seconds on day ecx for app rdx, a text that stays
proc screen_add
 begin
 mov ebx, ecx
 mov rsi, rdx
 mov edi, r8d
 cmp ebx, [newest]
 je .find
 mov [newest], ebx
 ; A new day: what is too old goes.
 lea rcx, [spent]
 mov rdx, rcx
 mov eax, [spent_n]
 xor r12d, r12d
 lea r8d, [rbx - DAYS_KEPT]
.old:
 test eax, eax
 jz .kept
 cmp [rcx + SPENT.day], r8d
 jl .gone
 movups xmm0, [rcx]
 movups [rdx], xmm0
 add rdx, SPENT_size
 inc r12d
.gone:
 add rcx, SPENT_size
 dec eax
 jmp .old
.kept:
 mov [spent_n], r12d
.find:
 ; Today is at the end.
 mov r12d, [spent_n]
.next:
 dec r12d
 js .new
 mov eax, r12d
 shl eax, 4
 lea r13, [spent]
 add r13, rax
 cmp [r13 + SPENT.day], ebx
 jne .next
 call_ wsame, [r13 + SPENT.app], rsi
 test eax, eax
 jz .next
 add [r13 + SPENT.secs], edi
 jmp .out
.new:
 mov eax, [spent_n]
 cmp eax, MOST_SPENT
 jae .out
 inc dword [spent_n]
 shl eax, 4
 lea r13, [spent]
 add r13, rax
 mov [r13 + SPENT.day], ebx
 mov [r13 + SPENT.secs], edi
 mov [r13 + SPENT.app], rsi
.out:
 leave_
endproc
; Seconds of day ecx → eax. Changes only rax, rcx, rdx, r8.
global screen_total
screen_total:
 lea rdx, [spent]
 mov r8d, [spent_n]
 xor eax, eax
.next:
 test r8d, r8d
 jz .out
 cmp [rdx + SPENT.day], ecx
 jne .on
 add eax, [rdx + SPENT.secs]
.on:
 add rdx, SPENT_size
 dec r8d
 jmp .next
.out:
 ret
; The edx apps (at most 8) that were in front the longest on day ecx: their SPENTs go to r8 → eax: how many
proc screen_top
 begin
 mov ebx, ecx
 mov r12d, edx
 mov rdi, r8
 xor esi, esi               ; how many there are
 lea r13, [spent]
 mov r14d, [spent_n]
.next:
 test r14d, r14d
 jz .out
 cmp [r13 + SPENT.day], ebx
 jne .on
 mov r15d, esi
.up:
 ; Past everything that was shorter, or as long and later in the alphabet
 test r15d, r15d
 jz .put
 mov rdx, [rdi + r15 * 8 - 8]
 mov eax, [r13 + SPENT.secs]
 cmp eax, [rdx + SPENT.secs]
 jb .put
 ja .move
 mov rcx, [r13 + SPENT.app]
 mov r8, [rdx + SPENT.app]
.letter:
 mov ax, [rcx]
 cmp ax, [r8]
 jb .move
 ja .put
 test ax, ax
 jz .put
 add rcx, 2
 add r8, 2
 jmp .letter
.move:
 cmp r15d, r12d
 jae .lost
 mov [rdi + r15 * 8], rdx
.lost:
 dec r15d
 jmp .up
.put:
 cmp r15d, r12d
 jae .on
 mov [rdi + r15 * 8], r13
 cmp esi, r12d
 jae .on
 inc esi
.on:
 add r13, SPENT_size
 dec r14d
 jmp .next
.out:
 mov eax, esi
 leave_
endproc

; --- days ---

; Today → eax
proc screen_today
 local %$t, 16
 local %$f
 begin
 inv GetLocalTime, &%$t
 cmp dword [demo_on], 0
 je .real
 mov dword [%$t], 2026 | 5 << 16
 mov dword [%$t + 4], 14 << 16
.real:
 inv SystemTimeToFileTime, &%$t, &%$f
 mov rax, [%$f]
 xor edx, edx
 mov rcx, DAY_LONG
 div rcx
 leave_
endproc
; Day ecx as `Thursday, May 14` → rax: until the end of the turn
proc screen_long_date
 local %$t, 16
 local %$f
 begin
 mov ebx, ecx
 mov rax, DAY_LONG
 imul rax, rbx
 mov [%$f], rax
 inv FileTimeToSystemTime, &%$f, &%$t
 call_ scratch, 80
 mov rsi, rax
 call_ screen_weekday, rbx
 call_ wcopy, rsi, rax
 mov dword [rax], ',' | ' ' << 16
 movzx edx, word [%$t + 2]
 lea rcx, [screen_months]
 mov rdx, [rcx + rdx * 8 - 8]
 lea rcx, [rax + 4]
 call wcopy
 mov word [rax], ' '
 movzx edx, word [%$t + 6]
 lea rcx, [rax + 2]
 call wint
 mov rax, rsi
 leave_
endproc
; The name of the weekday of day ecx → rax, and its number from Monday on in edx
global screen_weekday
screen_weekday:
 mov eax, ecx
 xor edx, edx
 mov ecx, 7
 div ecx
 lea rax, [screen_days]
 mov rax, [rax + rdx * 8]
 ret
; The first day of the week of day ecx → eax
proc screen_week
 begin
 mov ebx, ecx
 mov esi, ecx
 lw rcx, "general.week_starts_monday"
 extern cfg_int
 call_ cfg_int, _, 1
 xor eax, 1
 and eax, 1
 add eax, esi               ; with Sunday first, Sunday counts as one day later
 xor edx, edx
 mov ecx, 7
 div ecx
 mov eax, ebx
 sub eax, edx
 leave_
endproc
; ecx seconds as `4h 13m`, `8m`, `20s` → rax: until the end of the turn
proc screen_span
 begin
 mov ebx, ecx
 call_ scratch, 64
 mov rsi, rax
 mov edi, 's'
 lea eax, [rbx - 1]
 cmp eax, 59
 jb .last
 add ebx, 30                ; to the nearest minute
 mov eax, ebx
 xor edx, edx
 mov ecx, 60
 div ecx
 mov ebx, eax
 mov edi, 'm'
 cmp eax, 60
 jb .last
 mov r12d, 'h'
 cmp eax, 1440
 jb .two
 ; Days and hours
 xor edx, edx
 div ecx
 mov ebx, eax
 mov edi, 'h'
 mov r12d, 'd'
 mov ecx, 24
.two:
 mov eax, ebx
 xor edx, edx
 div ecx
 mov ebx, edx
 mov edx, eax
 call_ wint, rsi
 mov [rax], r12w
 mov word [rax + 2], ' '
 lea rcx, [rax + 4]
 jmp .end
.last:
 mov rcx, rsi
.end:
 mov edx, ebx
 call wint
 mov [rax], di
 mov word [rax + 2], 0
 mov rax, rsi
 leave_
endproc

; The made-up week
proc screen_demo
 begin
 mov dword [spent_n], 0
 call screen_today
 mov ebx, eax
 xor esi, esi
.day:
 xor edi, edi
.app:
 mov ecx, ebx
 sub ecx, esi
 imul edx, edi, REC_size
 add rdx, [apps]
 mov eax, 5
 sub eax, edi
 imul r8d, eax, 900
 imul eax, esi, 700
 add r8d, eax
 mov [newest], ecx          ; it comes backwards; nothing is to be thrown away
 call_ screen_add, _, [rdx + REC.id]
 inc edi
 cmp edi, 5
 jb .app
 inc esi
 cmp esi, 7
 jb .day
 leave_
endproc
section .rdata
align 8
global screen_days
screen_days: dq .d1, .d2, .d3, .d4, .d5, .d6, .d7
wide .d1, W("Monday")
wide .d2, W("Tuesday")
wide .d3, W("Wednesday")
wide .d4, W("Thursday")
wide .d5, W("Friday")
wide .d6, W("Saturday")
wide .d7, W("Sunday")
align 8
screen_months: dq .m1, .m2, .m3, .m4, .m5, .m6, .m7, .m8, .m9, .m10, .m11, .m12
wide .m1, W("January")
wide .m2, W("February")
wide .m3, W("March")
wide .m4, W("April")
wide .m5, W("May")
wide .m6, W("June")
wide .m7, W("July")
wide .m8, W("August")
wide .m9, W("September")
wide .m10, W("October")
wide .m11, W("November")
wide .m12, W("December")
