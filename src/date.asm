; Days and times. A day is a whole number: days since 1970-01-01. A moment is seconds since then on the clock of whoever sits
; here. Weekdays count from Monday, which is 0; months from January, which is 1.
%include "macros.inc"
%include "model.inc"
extern wint, wtwo, wcopy, clock_12

; A thousand times 400 years, so that nothing here is ever below nought
FAR_YEARS equ 400000
FAR_DAYS equ 146097000
; The made-up day of the pictures: 14 May 2026, 16:29
DEMO_NOW equ 20587 * 86400 + 16 * 3600 + 29 * 60

section .rdata
align 8
months: dq .1, .2, .3, .4, .5, .6, .7, .8, .9, .10, .11, .12
days: dq .mo, .tu, .we, .th, .fr, .sa, .su
wide months.1, W("January")
wide months.2, W("February")
wide months.3, W("March")
wide months.4, W("April")
wide months.5, W("May")
wide months.6, W("June")
wide months.7, W("July")
wide months.8, W("August")
wide months.9, W("September")
wide months.10, W("October")
wide months.11, W("November")
wide months.12, W("December")
wide days.mo, W("Monday")
wide days.tu, W("Tuesday")
wide days.we, W("Wednesday")
wide days.th, W("Thursday")
wide days.fr, W("Friday")
wide days.sa, W("Saturday")
wide days.su, W("Sunday")
three: dw W("Mon"), 0, W("Tue"), 0, W("Wed"), 0, W("Thu"), 0, W("Fri"), 0, W("Sat"), 0, W("Sun"), 0

section .text
; Year ecx, month edx, day of the month r8d → eax: the day. The year is taken to begin in March, so that the odd day of leap
; years comes last.
proc date_days
 begin
 cmp edx, 3
 sbb ecx, 0
 lea ebx, [rcx + FAR_YEARS]
 lea eax, [rdx + 9]
 xor edx, edx
 mov ecx, 12
 div ecx                    ; edx: months since March
 imul eax, edx, 153
 add eax, 2
 xor edx, edx
 mov ecx, 5
 div ecx
 lea esi, [rax + r8 - 1]    ; days since the first of March
 mov eax, ebx
 xor edx, edx
 mov ecx, 400
 div ecx
 imul eax, eax, 146097
 add esi, eax
 imul eax, edx, 365
 add esi, eax
 mov eax, edx
 shr eax, 2
 add esi, eax
 mov eax, edx
 xor edx, edx
 mov ecx, 100
 div ecx
 sub esi, eax
 lea eax, [rsi - 719468 - FAR_DAYS]
 leave_
endproc
; Day ecx → eax: year, edx: month, r8d: day of the month
proc date_civil
 begin
 lea eax, [rcx + 719468 + FAR_DAYS]
 xor edx, edx
 mov ecx, 146097
 div ecx
 imul ebx, eax, 400
 mov esi, edx               ; the day among 400 years
 ; Which year that is: without the leap days before it, they are all 365 long.
 mov edi, esi
 mov eax, esi
 xor edx, edx
 mov ecx, 1460
 div ecx
 sub edi, eax
 mov eax, esi
 xor edx, edx
 mov ecx, 36524
 div ecx
 add edi, eax
 mov eax, esi
 xor edx, edx
 mov ecx, 146096
 div ecx
 sub edi, eax
 mov eax, edi
 xor edx, edx
 mov ecx, 365
 div ecx
 mov r9d, eax
 add ebx, eax
 imul ecx, eax, 365
 sub esi, ecx
 shr eax, 2
 sub esi, eax
 mov eax, r9d
 xor edx, edx
 mov ecx, 100
 div ecx
 add esi, eax               ; the day since the first of March
 lea eax, [rsi * 4 + rsi + 2]
 xor edx, edx
 mov ecx, 153
 div ecx
 mov edi, eax               ; the month since March
 imul eax, eax, 153
 add eax, 2
 xor edx, edx
 mov ecx, 5
 div ecx
 sub esi, eax
 lea r8d, [rsi + 1]
 lea edx, [rdi + 3]
 cmp edx, 12
 jbe .month
 sub edx, 12
 inc ebx
.month:
 lea eax, [rbx - FAR_YEARS]
 leave_
endproc
; Weekday of day ecx → eax. Changes only rcx and rdx.
global date_weekday
date_weekday:
 lea eax, [rcx + 3 + 700000000]
 xor edx, edx
 mov ecx, 7
 div ecx
 mov eax, edx
 ret
; How many days month edx of year ecx has → eax. Changes only rcx, rdx and r8.
global date_month_len
date_month_len:
 mov r8d, edx
 mov eax, 31
 cmp edx, 2
 je .february
 ; April, June, September and November have 30.
 mov edx, (1 << 4) | (1 << 6) | (1 << 9) | (1 << 11)
 bt edx, r8d
 sbb eax, 0
 ret
.february:
 mov r8d, 28
 test ecx, 3
 jnz .out
 mov eax, ecx
 xor edx, edx
 mov ecx, 100
 div ecx
 test edx, edx
 jnz .leap
 test eax, 3                ; hundreds: only every fourth
 jnz .out
.leap:
 inc r8d
.out:
 mov eax, r8d
 ret
; The first of the month day ecx is in → eax
proc date_month_start
 begin
 mov ebx, ecx
 call date_civil
 mov eax, ebx
 sub eax, r8d
 inc eax
 leave_
endproc
; Day ecx, edx months later, or the last day of that month when it is shorter → eax
proc date_add_months
 begin
 mov esi, edx
 call date_civil
 mov edi, r8d
 imul eax, eax, 12
 lea eax, [rax + rdx - 1]
 add eax, esi
 xor edx, edx
 mov ecx, 12
 div ecx
 mov ebx, eax
 lea esi, [rdx + 1]
 call_ date_month_len, rbx, rsi
 cmp edi, eax
 cmova edi, eax
 call_ date_days, rbx, rsi, rdi
 leave_
endproc
; The day the week of day ecx begins with, edx: 1 when weeks begin on Monday → eax
proc date_week_start
 begin
 mov ebx, ecx
 mov esi, edx
 call date_weekday
 test esi, esi
 jnz .back
 inc eax
 cmp eax, 7
 jb .back
 xor eax, eax
.back:
 sub ebx, eax
 mov eax, ebx
 leave_
endproc
; Moment rcx → eax: its day, edx: seconds after midnight. Changes only rcx.
global date_split
date_split:
 mov rax, rcx
 mov ecx, 86400
 cqo
 idiv rcx
 test rdx, rdx
 jns .out
 add edx, 86400
 dec eax
.out:
 ret

; --- the clock ---

; Seconds since 1970 in UTC → rax
proc date_utc
 local %$t
 begin
 inv GetSystemTimeAsFileTime, &%$t
 mov rax, [%$t]
 xor edx, edx
 mov ecx, 10000000
 div rcx
 mov rcx, 11644473600
 sub rax, rcx
 leave_
endproc
; The same moment on the clock here, daylight saving included: rcx → rax
proc date_local
 local %$t
 local %$utc, 16
 local %$here, 16
 begin
 mov rbx, rcx
 mov rax, 11644473600
 add rax, rcx
 js .same
 mov rcx, 900000000000
 cmp rax, rcx
 ja .same
 imul rax, rax, 10000000
 mov [%$t], rax
 inv FileTimeToSystemTime, &%$t, &%$utc
 test eax, eax
 jz .same
 inv SystemTimeToTzSpecificLocalTime, 0, &%$utc, &%$here
 test eax, eax
 jz .same
 inv SystemTimeToFileTime, &%$here, &%$t
 test eax, eax
 jz .same
 mov rax, [%$t]
 xor edx, edx
 mov ecx, 10000000
 div rcx
 mov rcx, 11644473600
 sub rax, rcx
 jmp .out
.same:
 mov rax, rbx
.out:
 leave_
endproc
; What time it is here → rax
proc date_now
 begin
 mov rax, DEMO_NOW
 cmp dword [demo_on], 0
 jne .out
 call date_utc
 call_ date_local, rax
.out:
 leave_
endproc
; eax: today
proc date_today
 begin
 call date_now
 call_ date_split, rax
 leave_
endproc

; --- in words ---

; Month ecx → rax: its name
global date_month
date_month:
 lea rax, [months]
 mov rax, [rax + rcx * 8 - 8]
 ret
; Weekday ecx → rax: three letters
global date_short
date_short:
 lea rax, [three]
 lea rax, [rax + rcx * 8]
 ret
; Writes day edx to rcx as `Thursday, May 14` → rax: the end
proc date_long
 begin
 mov rbx, rcx
 mov esi, edx
 call_ date_weekday, rsi
 lea rdx, [days]
 call_ wcopy, rbx, [rdx + rax * 8]
 mov dword [rax], ',' | ' ' << 16
 lea rbx, [rax + 4]
 call_ date_civil, rsi
 mov edi, r8d
 mov ecx, edx
 call date_month
 call_ wcopy, rbx, rax
 mov word [rax], ' '
 lea rcx, [rax + 2]
 call_ wint, rcx, rdi
 leave_
endproc
; Do clocks here count to 24? → eax
global date_h24
date_h24:
 xor eax, eax
 cmp dword [clock_12], 0
 sete al
 ret
; Writes the time edx minutes after midnight to rcx: `17:30`, or `5:30 PM` → rax: the end
proc date_clock
 begin
 mov rbx, rcx
 mov eax, edx
 xor edx, edx
 mov ecx, 60
 div ecx
 mov edi, edx
 xor edx, edx
 mov ecx, 24
 div ecx
 mov esi, edx
 call date_h24
 mov r12d, eax
 mov edx, esi
 test eax, eax
 jnz .hours
 cmp edx, 12
 jbe .half
 sub edx, 12
.half:
 test edx, edx
 jnz .hours
 mov edx, 12
.hours:
 call_ wint, rbx
 mov word [rax], ':'
 lea rcx, [rax + 2]
 mov edx, edi
 call wtwo
 test r12d, r12d
 jnz .out
 lw rdx, " AM"
 cmp esi, 12
 jb .before
 lw rdx, " PM"
.before:
 call_ wcopy, rax
.out:
 leave_
endproc
; Writes edx seconds to rcx as `1:05` or `1:02:03` → rax: the end
proc date_countdown
 begin
 mov rbx, rcx
 xor eax, eax
 test edx, edx
 cmovs edx, eax
 mov eax, edx
 xor edx, edx
 mov ecx, 60
 div ecx
 mov edi, edx               ; seconds
 xor edx, edx
 div ecx
 mov esi, edx               ; minutes
 test eax, eax
 jz .short
 call_ wint, rbx, rax
 mov word [rax], ':'
 lea rcx, [rax + 2]
 mov edx, esi
 call wtwo
 jmp .seconds
.short:
 call_ wint, rbx, rsi
.seconds:
 mov word [rax], ':'
 lea rcx, [rax + 2]
 mov edx, edi
 call wtwo
 leave_
endproc
; Writes edx seconds to rcx for people: `4h 13m`, `1m 30s`, `20s` → rax: the end
proc date_exact
 begin
 mov rbx, rcx
 mov eax, edx
 xor edx, edx
 mov ecx, 60
 div ecx
 mov edi, edx               ; seconds
 mov esi, eax               ; minutes
 test esi, esi
 jz .seconds
 cmp esi, 60
 jae .hours
 call_ wint, rbx, rsi
 mov dword [rax], 'm'
 lea rbx, [rax + 2]
 mov rax, rbx
 test edi, edi
 jz .out
 mov dword [rbx], ' '
 add rbx, 2
.seconds:
 call_ wint, rbx, rdi
 mov dword [rax], 's'
 add rax, 2
 jmp .out
.hours:
 cmp edi, 30
 sbb esi, -1                ; to the nearest minute
 mov eax, esi
 xor edx, edx
 mov ecx, 60
 div ecx
 mov esi, edx
 call_ wint, rbx, rax
 mov dword [rax], 'h' | ' ' << 16
 lea rcx, [rax + 4]
 mov edx, esi
 call wint
 mov dword [rax], 'm'
 add rax, 2
.out:
 leave_
endproc
