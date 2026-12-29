; Weather and contributions: fetching them, reading them, their panels and the island of GitHub. Nothing is asked for that the user has
; not switched on: no town, no weather; no name, no GitHub.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "feeds.inc"
extern p_area, alpha, measure, room, f_text, f_icon, f_x, f_r, f_h
extern alloc, free_, scratch, wlen, wcopy, wsame, wkeep, wint, wtwo, wfind, encode, pool_mark, pool_drain
extern cfg_get, cfg_int, put, web_get
extern json_read, json_key, json_item, json_count, json_text, json_num, json_whole, json_number
extern panel_settings, settings_page, limits_begin

WEATHER_EVERY equ 30 * 60000
WEATHER_AGAIN equ 60000     ; perhaps there is no network yet
GITHUB_EVERY equ 60 * 60000
SOON equ 8000               ; after the computer woke up or found a network
PAGE_FEEDS equ 8            ; of the settings
KEPT equ 16                 ; blocks that somebody may still be reading

section .bss
alignb 8
global weather_now, github_now, towns, towns_n, weather_glyph
weather_now: resq 1         ; WEATHER, or 0
github_now: resq 1          ; BUSIES, or 0
towns: resq 1               ; TOWNs that were found for `town_search`
towns_asked: resq 1
kept: resq KEPT
feeds_event: resq 1
; Of the worker: what it last fetched for, and when it is time again, in milliseconds since the computer started
town_was: resq 1
units_was: resq 1
weather_due: resq 1
user_was: resq 1
github_due: resq 1
profile_of: resq 1          ; of the window: whose address this is
profile: resq 1
to_feeds: resb PANEL_size
kept_n: resd 1
towns_n: resd 1
section .data
align 8
weather_glyph: dq glyphs.partly   ; for the bar, beside `s_weather`

section .rdata
align 8
glyphs: dq .sun, .partly, .cloud, .fog, .rain, .snow, .storm       ; by day
 dq .moon, .cloud, .cloud, .fog, .rain, .snow, .storm              ; and by night
wide .sun, W("☀️")
wide .moon, W("🌙")
wide .partly, W("⛅")
wide .cloud, W("☁️")
wide .fog, W("🌫️")
wide .rain, W("🌧️")
wide .snow, W("🌨️")
wide .storm, W("⛈️")
align 8
sky_names: dq .clear, .partly, .cloudy, .fog, .rain, .snow, .storm
wide .clear, W("Clear")
wide .partly, W("Partly cloudy")
wide .cloudy, W("Cloudy")
wide .fog, W("Fog")
wide .rain, W("Rain")
wide .snow, W("Snow")
wide .storm, W("Storm")
align 8
week: dq .mon, .tue, .wed, .thu, .fri, .sat, .sun
wide .mon, W("Monday")
wide .tue, W("Tuesday")
wide .wed, W("Wednesday")
wide .thu, W("Thursday")
wide .fri, W("Friday")
wide .sat, W("Saturday")
wide .sun, W("Sunday")
wide town_key, W("weather.town")
wide units_key, W("weather.units")
wide user_key, W("feeds.github")

panel_ weather, TP_WEATHER | TP_SETTINGS, ABOVE, 24.0
panel_ github, TP_FEEDS | TP_SETTINGS, ABOVE, 24.0
nothing_ weather_open
nothing_ weather_close
nothing_ weather_act
nothing_ github_open
nothing_ github_close
nothing_ github_act

; --- days and words ---

; Year ecx, month edx, day r8d → eax: days since 1970
proc feeds_days
 begin
 cmp edx, 2
 ja .late
 dec ecx                    ; years begin in March here, so that the odd day comes last
.late:
 lea eax, [rdx + 9]
 xor edx, edx
 mov r9d, 12
 div r9d
 imul eax, edx, 153
 add eax, 2
 xor edx, edx
 mov r9d, 5
 div r9d
 lea r8d, [r8 + rax - 1]
 imul r10d, ecx, 365
 add r8d, r10d
 mov eax, ecx
 shr eax, 2
 add r8d, eax
 mov eax, ecx
 xor edx, edx
 mov r9d, 100
 div r9d
 sub r8d, eax
 shr eax, 2
 lea eax, [r8 + rax - 719468]
 leave_
endproc
; A number of at most r8d digits at rcx → eax, edx: how many digits there were; rcx goes behind them
feeds_digits:
 xor edx, edx
 xor r9d, r9d
.next:
 cmp edx, r8d
 jae .out
 movzx eax, word [rcx]
 sub eax, '0'
 cmp eax, 9
 ja .out
 imul r9d, r9d, 10
 add r9d, eax
 inc edx
 add rcx, 2
 jmp .next
.out:
 mov eax, r9d
 ret
; `2026-12-25` at rcx, whatever comes after it → eax: the day, edx: 1; edx 0 when it is none
proc feeds_day_read
 begin
 mov r8d, 6
 call feeds_digits
 test edx, edx
 jz .no
 mov ebx, eax
 cmp word [rcx], '-'
 jne .no
 add rcx, 2
 mov r8d, 2
 call feeds_digits
 test edx, edx
 jz .no
 mov esi, eax
 dec eax
 cmp eax, 11
 ja .no
 cmp word [rcx], '-'
 jne .no
 add rcx, 2
 mov r8d, 2
 call feeds_digits
 cmp edx, 2
 jne .no
 mov edi, eax
 test eax, eax
 jz .no
 ; Longer than the month? Then the first of the next one comes before it.
 mov r12d, ebx
 lea r13d, [rsi + 1]
 cmp r13d, 12
 jbe .same_year
 mov r13d, 1
 inc r12d
.same_year:
 call_ feeds_days, r12, r13, 1
 mov r12d, eax
 call_ feeds_days, rbx, rsi, rdi
 cmp eax, r12d
 jge .no
 mov edx, 1
 jmp .out
.no:
 xor eax, eax
 xor edx, edx
.out:
 leave_
endproc
; Seconds since 1970 → rax
proc feeds_utc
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
; The day it is here → eax
proc feeds_today
 local %$t, 16
 begin
 cmp dword [demo_on], 0
 jne .demo
 inv GetLocalTime, &%$t
 movzx ecx, word [%$t]
 movzx edx, word [%$t + 2]
 movzx r8d, word [%$t + 6]
 call feeds_days
 jmp .out
.demo:
 call_ feeds_days, 2026, 5, 14
.out:
 leave_
endproc
; rcx seconds in words, `4h 13m` → rax
proc feeds_span
 begin
 mov rbx, rcx
 call_ scratch, 64
 mov rsi, rax
 mov rdi, rax
 lea rax, [rbx - 1]
 cmp rax, 59
 jae .minutes
 call_ wint, rdi, rbx
 mov dword [rax], 's'
 jmp .out
.minutes:
 test rbx, rbx
 jns .future
 xor ebx, ebx
.future:
 lea rax, [rbx + 30]
 xor edx, edx
 mov ecx, 60
 div rcx
 mov rbx, rax
 mov ecx, 1440
 lw r12, "d "
 lw r13, "h"
 mov r14d, 60
 cmp rbx, rcx
 jae .two
 mov ecx, 60
 lw r12, "h "
 lw r13, "m"
 mov r14d, 1
 cmp rbx, rcx
 jae .two
 call_ wint, rdi, rbx
 mov dword [rax], 'm'
 jmp .out
.two:
 mov rax, rbx
 xor edx, edx
 div rcx
 mov rbx, rdx
 call_ wint, rdi, rax
 call_ wcopy, rax, r12
 mov rdi, rax
 mov rax, rbx
 xor edx, edx
 div r14
 call_ wint, rdi, rax
 call_ wcopy, rax, r13
.out:
 mov rax, rsi
 leave_
endproc
; Full hour ecx the way the user reads the clock → rax
proc feeds_clock
 local %$f, 160
 local %$n
 begin
 mov ebx, ecx
 call_ scratch, 32
 mov rsi, rax
 cmp dword [demo_on], 0
 jne .h24
 lw rcx, "general.clock"
 call cfg_get
 test rax, rax
 jz .system
 mov rdi, rax
 lw rdx, "h24"
 call_ wsame, rdi
 test eax, eax
 jnz .h24
 lw rdx, "h12"
 call_ wsame, rdi
 test eax, eax
 jnz .h12
.system:
 lea rcx, [%$f]
 mov dword [%$n], 160
 lw rdx, "Control Panel\International"
 lw r8, "sShortTime"
 mov rax, HKEY_USER
 inv RegGetValueW, rax, rdx, r8, 2, 0, rcx, &%$n
 test eax, eax
 jnz .h24
 call_ wfind, &%$f, 'H'
 test rax, rax
 jnz .h24
.h12:
 lw rdi, ":00 AM"
 cmp ebx, 12
 jb .morning
 lw rdi, ":00 PM"
 sub ebx, 12
.morning:
 test ebx, ebx
 jnz .write
 mov ebx, 12
 jmp .write
.h24:
 lw rdi, ":00"
.write:
 call_ wint, rsi, rbx
 call_ wcopy, rax, rdi
 mov rax, rsi
 leave_
endproc
HKEY_USER equ 0xFFFFFFFF80000001
; xmm0 as a whole number with rdx behind it → rax
proc feeds_whole
 begin
 mov rsi, rdx
 cvtss2si ebx, xmm0
 movsxd rbx, ebx
 call_ scratch, 64
 mov rdi, rax
 call_ wint, rdi, rbx
 call_ wcopy, rax, rsi
 mov rax, rdi
 leave_
endproc
; Temperature xmm0 (Celsius) in the user's degrees → rax
proc feeds_degrees
 local %$t
 begin
 movss [%$t], xmm0
 call_ cfg_get, &units_key
 test rax, rax
 jz .celsius
 lw rdx, "fahrenheit"
 call_ wsame, rax
 test eax, eax
 jz .celsius
 mf [%$t], [%$t], mul, 1.8, add, 32.0
.celsius:
 ; Halves go away from nought.
 movss xmm0, [%$t]
 lf xmm1, 0.5
 xorps xmm2, xmm2
 comiss xmm0, xmm2
 jae .up
 lf xmm1, -0.5
.up:
 addss xmm0, xmm1
 roundss xmm0, xmm0, 3
 lw rdx, "°"
 call feeds_whole
 leave_
endproc
; Part edx, counted from nought, of text rcx with `|` between them → rax, until the end of the turn; an empty text when there is none
proc feeds_part
 begin
 mov rbx, rcx
 mov esi, edx
 call wlen
 lea rcx, [rax * 2 + 2]
 call scratch
 mov rdi, rax
 mov rdx, rax
.next:
 movzx eax, word [rbx]
 add rbx, 2
 test eax, eax
 jz .out
 cmp eax, '|'
 je .bar
 test esi, esi
 jnz .next
 mov [rdx], ax
 add rdx, 2
 jmp .next
.bar:
 dec esi
 jns .next
.out:
 mov rax, rdi
 leave_
endproc
; The end of text rcx, at most edx letters of rcx fit at r8 → a copy that is cut there
global feeds_fit
feeds_fit:
 mov ax, [rcx]
 test ax, ax
 jz .end
 dec edx
 jz .end
 mov [r8], ax
 add rcx, 2
 add r8, 2
 jmp feeds_fit
.end:
 mov word [r8], 0
 ret
; Where text rdx first is in text rcx → rax, or 0
global feeds_find
feeds_find:
 movzx r8d, word [rdx]
.next:
 movzx eax, word [rcx]
 test eax, eax
 jz .no
 cmp eax, r8d
 je .maybe
.on:
 add rcx, 2
 jmp .next
.maybe:
 xor r9d, r9d
.letter:
 add r9, 2
 movzx eax, word [rdx + r9]
 test eax, eax
 jz .here
 cmp ax, [rcx + r9]
 je .letter
 jmp .on
.here:
 mov rax, rcx
 ret
.no:
 xor eax, eax
 ret
; Memory rcx is not in use any more, but somebody may be reading it: it goes after a few others have. From any thread.
proc feeds_retire
 begin
 mov rbx, rcx
 test rcx, rcx
 jz .out
 mov eax, 1
 lock xadd [kept_n], eax
 and eax, KEPT - 1
 lea rdx, [kept]
 xchg [rdx + rax * 8], rbx
 call_ free_, rbx
.out:
 leave_
endproc

; --- reading what came ---

; Number that JSON value rcx is, small enough for what it stands for: what is read may be anything → xmm0
proc feeds_small
 begin
 call json_num
 ld_ xmm1, 1.0e9
 ucomisd xmm0, xmm1
 jae .no
 ld_ xmm1, -1.0e9
 ucomisd xmm0, xmm1
 jbe .no
 cvtsd2ss xmm0, xmm0
 jmp .out
.no:
 xorps xmm0, xmm0
.out:
 leave_
endproc
; What the sky is like under code rcx of the weather service → eax
global feeds_sky
feeds_sky:
 mov eax, SKY_CLEAR
 cmp rcx, 1
 jbe .out                   ; and nothing below nought: that is far above
 mov eax, SKY_PARTLY
 cmp rcx, 2
 je .out
 mov eax, SKY_FOG
 cmp rcx, 45
 je .out
 cmp rcx, 48
 je .out
 mov eax, SKY_RAIN
 lea rdx, [rcx - 51]
 cmp rdx, 67 - 51
 jbe .out
 lea rdx, [rcx - 80]
 cmp rdx, 2
 jbe .out
 mov eax, SKY_SNOW
 lea rdx, [rcx - 71]
 cmp rdx, 77 - 71
 jbe .out
 lea rdx, [rcx - 85]
 cmp rdx, 1
 jbe .out
 mov eax, SKY_STORM
 cmp rcx, 95
 jge .out
 mov eax, SKY_CLOUDY
.out:
 ret
; eax: 1 when text rcx comes before text rdx
global feeds_less
feeds_less:
 movzx eax, word [rcx]
 cmp ax, [rdx]
 jne .differ
 add rcx, 2
 add rdx, 2
 test eax, eax
 jnz feeds_less
 ret
.differ:
 setb al
 movzx eax, al
 ret

; The answer of the weather service rcx → rax: a WEATHER that stays, or 0
proc weather_read
 local %$hourly
 local %$daily
 local %$now
 local %$code
 local %$times
 local %$seen
 begin
 call json_read
 mov rsi, rax
 test rax, rax
 jz .no
 lw rdx, "hourly"
 call_ json_key, rsi
 mov [%$hourly], rax
 lw rdx, "daily"
 call_ json_key, rsi
 mov [%$daily], rax
 lw rdx, "current"
 call_ json_key, rsi
 mov rsi, rax
 lw rdx, "weather_code"
 call_ json_key, rsi
 mov rcx, rax
 call json_whole
 test edx, edx
 jz .no
 mov [%$code], rax
 lw rdx, "time"
 call_ json_key, rsi
 mov rcx, rax
 call json_text
 mov [%$now], rax
 test rax, rax
 jz .no
 cmp word [rax], 0
 je .no
 ; Hours are compared as they are written, without the minutes.
 call_ wlen, rax
 cmp eax, 13
 jb .cut
 mov rax, [%$now]
 mov word [rax + 26], 0
.cut:
 lw rdx, "time"
 call_ json_key, [%$daily]
 test rax, rax
 jz .no
 lw rdx, "time"
 call_ json_key, [%$hourly]
 mov [%$times], rax
 test rax, rax
 jz .no

 call_ alloc, WEATHER_size
 mov rbx, rax
 lw rdx, "temperature_2m"
 call_ json_key, rsi
 call_ feeds_small, rax
 movss [rbx + WEATHER.temp], xmm0
 lw rdx, "apparent_temperature"
 call_ json_key, rsi
 call_ feeds_small, rax
 movss [rbx + WEATHER.feels], xmm0
 lw rdx, "wind_speed_10m"
 call_ json_key, rsi
 call_ feeds_small, rax
 movss [rbx + WEATHER.wind], xmm0
 lw rdx, "relative_humidity_2m"
 call_ json_key, rsi
 call_ feeds_small, rax
 movss [rbx + WEATHER.humidity], xmm0
 lw rdx, "is_day"
 call_ json_key, rsi
 call_ json_whole, rax
 xor ecx, ecx
 test rax, rax
 setnz cl
 test edx, edx
 jnz .day
 mov ecx, 1
.day:
 mov [rbx + WEATHER.day], ecx
 mov rcx, [%$code]
 call feeds_sky
 mov [rbx + WEATHER.sky], eax

 ; The hours from this one on
 call_ json_count, [%$times]
 mov r12d, eax
 mov qword [%$seen], 0
 xor r13d, r13d
.hour:
 cmp r13d, r12d
 jae .hours_done
 call_ json_item, [%$times], r13
 call_ json_text, rax
 test rax, rax
 jz .next_hour
 mov r14, rax
 call_ feeds_less, r14, [%$now]
 test eax, eax
 jnz .next_hour
 inc qword [%$seen]
 cmp qword [%$seen], MOST_HOURS
 ja .hours_done
 call_ wlen, r14
 cmp eax, 13
 jb .next_hour
 lea rcx, [r14 + 22]
 mov r8d, 2
 call feeds_digits
 cmp edx, 2
 jne .next_hour
 mov r15d, eax
 call_ weather_sky, [%$hourly], r13
 test eax, eax
 js .next_hour
 mov edi, [rbx + WEATHER.hours_n]
 shl edi, 4
 lea rdi, [rbx + rdi + WEATHER.hours]
 mov [rdi + HOUR.hour], r15d
 mov [rdi + HOUR.sky], eax
 lw rdx, "temperature_2m"
 call_ weather_nth, [%$hourly], _, r13
 movss [rdi + HOUR.temp], xmm0
 lw rdx, "precipitation_probability"
 call_ weather_nth, [%$hourly], _, r13
 movss [rdi + HOUR.rain], xmm0
 inc dword [rbx + WEATHER.hours_n]
.next_hour:
 inc r13d
 jmp .hour
.hours_done:

 lw rdx, "time"
 call_ json_key, [%$daily]
 mov [%$times], rax
 call_ json_count, rax
 mov r12d, eax
 cmp r12d, MOST_DAYS
 jbe .days
 mov r12d, MOST_DAYS
.days:
 xor r13d, r13d
.date:
 cmp r13d, r12d
 jae .done
 call_ json_item, [%$times], r13
 call_ json_text, rax
 test rax, rax
 jz .next_date
 call_ feeds_day_read, rax
 test edx, edx
 jz .next_date
 mov r15d, eax
 call_ weather_sky, [%$daily], r13
 test eax, eax
 js .next_date
 mov edi, [rbx + WEATHER.days_n]
 shl edi, 4
 lea rdi, [rbx + rdi + WEATHER.days]
 mov [rdi + DAY.date], r15d
 mov [rdi + DAY.sky], eax
 lw rdx, "temperature_2m_min"
 call_ weather_nth, [%$daily], _, r13
 movss [rdi + DAY.low], xmm0
 lw rdx, "temperature_2m_max"
 call_ weather_nth, [%$daily], _, r13
 movss [rdi + DAY.high], xmm0
 inc dword [rbx + WEATHER.days_n]
.next_date:
 inc r13d
 jmp .date
.done:
 mov rax, rbx
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Number r8d of the list called rdx in rcx → xmm0
proc weather_nth
 begin
 mov ebx, r8d
 call json_key
 call_ json_item, rax, rbx
 call_ feeds_small, rax
 leave_
endproc
; Sky number edx in rcx → eax, below nought when nobody says
proc weather_sky
 begin
 mov ebx, edx
 lw rdx, "weather_code"
 call json_key
 call_ json_item, rax, rbx
 call_ json_whole, rax
 test edx, edx
 jz .no
 mov rcx, rax
 call feeds_sky
 jmp .out
.no:
 mov eax, -1
.out:
 leave_
endproc

; What the service found for a name, rcx → rax: TOWNs with their texts behind them, or 0; edx: how many
TEXT_ROOM equ 64
proc towns_read
 local %$list
 local %$lat
 local %$lon
 begin
 call json_read
 lw rdx, "results"
 call_ json_key, rax
 mov [%$list], rax
 call_ alloc, MOST_TOWNS * (TOWN_size + 4 * TEXT_ROOM * 2)
 mov rbx, rax
 ; Every text has its place, also those of towns that are not there.
 lea rdx, [rbx + MOST_TOWNS * TOWN_size]
 xor ecx, ecx
.place:
 mov [rbx + rcx * 8], rdx
 add rdx, TEXT_ROOM * 2
 inc ecx
 cmp ecx, MOST_TOWNS * 4
 jb .place
 xor r12d, r12d             ; towns
 xor r13d, r13d             ; which of the answer
 mov rdi, rbx
.next:
 cmp r12d, MOST_TOWNS
 jae .done
 call_ json_item, [%$list], r13
 inc r13d
 mov rsi, rax
 test rax, rax
 jz .done
 lw rdx, "latitude"
 call_ json_key, rsi
 mov [%$lat], rax
 call_ json_num, rax
 test eax, eax
 jz .next
 lw rdx, "longitude"
 call_ json_key, rsi
 mov [%$lon], rax
 call_ json_num, rax
 test eax, eax
 jz .next
 call_ towns_number, [%$lat], [rdi + TOWN.lat]
 call_ towns_number, [%$lon], [rdi + TOWN.lon]
 lw rdx, "name"
 call_ json_key, rsi
 call_ towns_text, rax, [rdi + TOWN.name], TEXT_ROOM
 lw rdx, "admin1"
 call_ json_key, rsi
 call_ towns_text, rax, [rdi + TOWN.area], TEXT_ROOM
 mov r14, rax
 lw rdx, "country"
 call_ json_key, rsi
 mov r15, rax
 test rax, rax
 jz .named
 mov rax, r14
 sub rax, [rdi + TOWN.area]
 jz .country
 shr eax, 1
 cmp eax, TEXT_ROOM - 4
 ja .named
 mov dword [r14], ',' | ' ' << 16
 add r14, 4
.country:
 mov rax, r14
 sub rax, [rdi + TOWN.area]
 shr eax, 1
 mov r8d, TEXT_ROOM
 sub r8d, eax
 call_ towns_text, r15, r14
.named:
 add rdi, TOWN_size
 inc r12d
 jmp .next
.done:
 mov rax, rbx
 mov edx, r12d
 leave_
endproc
; Text of JSON value rcx goes to rdx, at most r8d letters with the zero; the `|` between the parts of a setting cannot be in it → rax: its end
proc towns_text
 begin
 mov rbx, rdx
 mov esi, r8d
 call json_text
 test rax, rax
 jz .end
.next:
 movzx ecx, word [rax]
 test ecx, ecx
 jz .end
 dec esi
 jz .end
 cmp ecx, ' '
 jb .blank
 cmp ecx, '|'
 jne .put
.blank:
 mov ecx, ' '
.put:
 mov [rbx], cx
 add rbx, 2
 add rax, 2
 jmp .next
.end:
 mov word [rbx], 0
 mov rax, rbx
 leave_
endproc
; The number at rcx goes to rdx the way it is written there.
proc towns_number
 begin
 mov rsi, rcx
 mov rdi, rdx
 call json_number
 mov rcx, rax
 sub rcx, rsi
 shr ecx, 1
 cmp ecx, 24
 jbe .fits
 mov ecx, 24
.fits:
 rep movsw
 mov word [rdi], 0
 leave_
endproc

; What stands in quotation marks behind `name="` (rdx) in tag rcx, which ends with a zero → rax, edx: how many letters; 0 when it is not there
proc github_word
 begin
 mov rbx, rdx
 call feeds_find
 test rax, rax
 jz .out
 mov rsi, rax
 call_ wlen, rbx
 lea rax, [rsi + rax * 2]
 xor edx, edx
.next:
 movzx ecx, word [rax + rdx * 2]
 test ecx, ecx
 jz .out
 cmp ecx, '"'
 je .out
 inc edx
 jmp .next
.out:
 leave_
endproc
; The public calendar of contributions, page rcx → rax: BUSIES that stay, oldest first. The page is written into.
proc github_read
 local %$tips
 local %$tips_n
 local %$tag
 local %$id
 local %$id_n
 local %$count
 begin
 mov rsi, rcx
 ; First the notes: `<tool-tip for="…">13 contributions on …`
 call_ scratch, MOST_BUSY * 24
 mov [%$tips], rax
 mov rdi, rax
 xor r12d, r12d
 mov r13, rsi
.tip:
 lw rdx, "<tool-tip"
 call_ feeds_find, r13
 test rax, rax
 jz .tipped
 lea r14, [rax + 18]
 call_ wfind, r14, '>'
 mov r13, rax
 test rax, rax
 jz .tipped
 mov word [r13], 0
 lw rdx, 'for="'
 call_ github_word, r14
 mov word [r13], '>'
 test rax, rax
 jz .tip
 mov [rdi], rax
 mov [rdi + 8], rdx
 ; How many: digits with a comma between thousands, or a word for none
 lea rcx, [r13 + 2]
.blank:
 movzx eax, word [rcx]
 cmp eax, ' '
 je .skip
 lea edx, [rax - 9]
 cmp edx, 4
 ja .number
.skip:
 add rcx, 2
 jmp .blank
.number:
 xor edx, edx
.digit:
 movzx eax, word [rcx]
 add rcx, 2
 cmp eax, ','
 je .digit
 sub eax, '0'
 cmp eax, 9
 ja .counted
 imul edx, edx, 10
 add edx, eax
 jmp .digit
.counted:
 mov [rdi + 16], rdx
 add rdi, 24
 inc r12d
 cmp r12d, MOST_BUSY
 jb .tip
.tipped:
 mov [%$tips_n], r12

 ; Then the days: `<td data-date="2026-12-24" id="…" data-level="3">`
 call_ alloc, BUSIES_size
 mov rbx, rax
 mov r13, rsi
.cell:
 cmp dword [rbx + BUSIES.n], MOST_BUSY
 jae .out
 lw rdx, "<td"
 call_ feeds_find, r13
 test rax, rax
 jz .out
 lea r14, [rax + 6]
 call_ wfind, r14, '>'
 mov r13, rax
 test rax, rax
 jz .out
 mov word [r13], 0
 lw rdx, 'data-date="'
 call_ github_word, r14
 test rax, rax
 jz .cell
 call_ feeds_day_read, rax
 test edx, edx
 jz .cell
 mov r15d, eax
 lw rdx, 'data-level="'
 call_ github_word, r14
 test rax, rax
 jz .cell
 mov rcx, rax
 mov r8d, 3
 call feeds_digits
 test edx, edx
 jz .cell
 cmp word [rcx], '"'
 jne .cell
 mov r12d, eax
 mov qword [%$count], 0
 lw rdx, 'id="'
 call_ github_word, r14
 test rax, rax
 jz .put
 mov [%$id], rax
 mov [%$id_n], rdx
 xor eax, eax
 mov r8, [%$tips]
.look:
 cmp rax, [%$tips_n]
 jae .put
 mov rcx, [%$id_n]
 cmp [r8 + 8], rcx
 jne .not_this
 mov rsi, [%$id]
 mov rdi, [r8]
 repe cmpsw
 jne .not_this
 mov rcx, [r8 + 16]
 mov [%$count], rcx         ; of several the last one holds
.not_this:
 add r8, 24
 inc eax
 jmp .look
.put:
 ; Into its place: they come by weekday, and the days before it are earlier.
 mov ecx, [rbx + BUSIES.n]
 inc dword [rbx + BUSIES.n]
 imul edx, ecx, BUSY_size
 lea rdx, [rbx + rdx + BUSIES.items]
.back:
 test ecx, ecx
 jz .here
 cmp [rdx - BUSY_size + BUSY.date], r15d
 jle .here
 mov rax, [rdx - BUSY_size]
 mov [rdx], rax
 mov eax, [rdx - BUSY_size + 8]
 mov [rdx + 8], eax
 sub rdx, BUSY_size
 dec ecx
 jmp .back
.here:
 mov [rdx + BUSY.date], r15d
 mov [rdx + BUSY.level], r12d
 mov rax, [%$count]
 mov [rdx + BUSY.count], eax
 jmp .cell
.out:
 mov rax, rbx
 leave_
endproc

; --- fetching ---

; Page rcx as text → rax, until the end of the turn, or 0
proc feeds_page
 local %$n
 begin
 call_ web_get, _, 0, &%$n
 test rax, rax
 jz .out
 extern from_utf8
 call_ from_utf8, rax, dword [%$n]
.out:
 leave_
endproc
; xmm0, a double, with three digits after the point at rcx → rax: the end
proc feeds_fixed
 begin
 mov rsi, rcx
 ld_ xmm1, 1000.0
 mulsd xmm0, xmm1
 cvtsd2si rax, xmm0
 test rax, rax
 jns .plus
 neg rax
 mov word [rsi], '-'
 add rsi, 2
.plus:
 xor edx, edx
 mov ecx, 1000
 div rcx
 mov ebx, edx
 call_ wint, rsi, rax
 mov word [rax], '.'
 lea rsi, [rax + 2]
 mov eax, ebx
 xor edx, edx
 mov ecx, 100
 div ecx
 mov ebx, edx
 add eax, '0'
 mov [rsi], ax
 call_ wtwo, &rsi + 2, rbx
 leave_
endproc
; Where setting rcx says the weather is wanted → rax: the address to ask, or 0. Made from numbers only, so nothing else gets into it.
proc weather_address
 local %$lat
 local %$lon
 begin
 mov rbx, rcx
 mov edx, 2
 call feeds_part
 call_ json_number, rax
 test rax, rax
 jz .no
 movsd [%$lat], xmm0
 call_ feeds_part, rbx, 3
 call_ json_number, rax
 test rax, rax
 jz .no
 movsd [%$lon], xmm0
 ld_ xmm2, 360.0
 ucomisd xmm0, xmm2
 ja .no
 ucomisd xmm2, [%$lat]
 jb .no
 ld_ xmm2, -360.0
 ucomisd xmm0, xmm2
 jb .no
 ucomisd xmm2, [%$lat]
 ja .no
 call_ scratch, 1200
 mov rsi, rax
 lw rdx, "https://api.open-meteo.com/v1/forecast?latitude="
 call_ wcopy, rsi
 movsd xmm0, [%$lat]
 call_ feeds_fixed, rax
 lw rdx, "&longitude="
 call_ wcopy, rax
 movsd xmm0, [%$lon]
 call_ feeds_fixed, rax
 lw rdx, "&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day&hourly=temperature_2m,weather_code,precipitation_probability&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=7"
 call_ wcopy, rax
 mov rax, rsi
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; The address of the contributions of user rcx → rax, or 0: nothing but letters, digits and dashes may get into it
proc github_address
 begin
 mov rbx, rcx
 mov rdx, rcx
 cmp word [rcx], 0
 je .no
.next:
 movzx eax, word [rdx]
 test eax, eax
 jz .good
 add rdx, 2
 cmp eax, '-'
 je .next
 lea ecx, [rax - '0']
 cmp ecx, 9
 jbe .next
 or eax, 32
 sub eax, 'a'
 cmp eax, 25
 jbe .next
.no:
 xor eax, eax
 jmp .out
.good:
 call_ wlen, rbx
 lea rcx, [rax * 2 + 160]
 call scratch
 mov rsi, rax
 lw rdx, "https://github.com/users/"
 call_ wcopy, rsi
 call_ wcopy, rax, rbx
 lw rdx, "/contributions"
 call_ wcopy, rax
 mov rax, rsi
.out:
 leave_
endproc

; What the bar says about the weather
proc weather_told
 begin
 mov rbx, [weather_now]
 xor esi, esi
 test rbx, rbx
 jz .put
 movss xmm0, [rbx + WEATHER.temp]
 call feeds_degrees
 call_ wkeep, rax
 mov rsi, rax
 call_ feeds_glyph, dword [rbx + WEATHER.sky], dword [rbx + WEATHER.day]
 mov [weather_glyph], rax
.put:
 xchg [s_weather], rsi
 call_ feeds_retire, rsi
 call_ changed, TP_WEATHER | TP_BAR
 leave_
endproc
proc weather_turn
 begin
 call_ cfg_get, &town_key
 mov rbx, rax
 cmp rax, [town_was]
 je .same
 ; Another town, or none any more
 mov [town_was], rax
 mov qword [weather_due], 0
 xor esi, esi
 xchg [weather_now], rsi
 call_ feeds_retire, rsi
 call weather_told
.same:
 call_ cfg_get, &units_key
 cmp rax, [units_was]
 je .units
 mov [units_was], rax
 call weather_told
.units:
 test rbx, rbx
 jz .out
 cmp word [rbx], 0
 je .out
 inv GetTickCount64
 cmp rax, [weather_due]
 jb .out
 add rax, WEATHER_AGAIN
 mov [weather_due], rax
 call_ weather_address, rbx
 test rax, rax
 jz .out
 call_ feeds_page, rax
 test rax, rax
 jz .out
 call_ weather_read, rax
 test rax, rax
 jz .out
 xchg [weather_now], rax
 call_ feeds_retire, rax
 call weather_told
 inv GetTickCount64
 add rax, WEATHER_EVERY
 mov [weather_due], rax
.out:
 leave_
endproc
proc github_turn
 begin
 call_ cfg_get, &user_key
 mov rbx, rax
 cmp rax, [user_was]
 je .same
 mov [user_was], rax
 mov qword [github_due], 0
 xor esi, esi
 xchg [github_now], rsi
 call_ feeds_retire, rsi
 call_ changed, TP_FEEDS | TP_BAR
.same:
 test rbx, rbx
 jz .out
 inv GetTickCount64
 cmp rax, [github_due]
 jb .out
 add rax, GITHUB_EVERY
 mov [github_due], rax
 call_ github_address, rbx
 test rax, rax
 jz .out
 call_ feeds_page, rax
 test rax, rax
 jz .out
 call_ github_read, rax
 xchg [github_now], rax
 call_ feeds_retire, rax
 call_ changed, TP_FEEDS | TP_BAR
.out:
 leave_
endproc
proc towns_turn
 begin
 xor ebx, ebx
 xchg [towns_asked], rbx
 test rbx, rbx
 jz .out
 xor esi, esi
 xor edi, edi
 cmp word [rbx], 0
 je .none
 lw rdx, "https://geocoding-api.open-meteo.com/v1/search?count=6&language=en&name="
 call_ encode, rbx
 call_ feeds_page, rax
 test rax, rax
 jz .none
 call_ towns_read, rax
 mov rsi, rax
 mov edi, edx
.none:
 call_ free_, rbx
 ; Fewer before the new ones are there, more after: whoever counts to the old number finds empty texts.
 test edi, edi
 jnz .some
 mov [towns_n], edi
.some:
 test rsi, rsi
 jz .told
 xchg [towns], rsi
 call_ feeds_retire, rsi
 mov [towns_n], edi
.told:
 call_ changed, TP_FEEDS | TP_SETTINGS
.out:
 leave_
endproc
proc feeds_worker
 begin
 call pool_mark
 mov rbx, rax
.turn:
 call weather_turn
 call github_turn
 call towns_turn
 call_ pool_drain, rbx
 inv WaitForSingleObject, [feeds_event], 5000
 jmp .turn
 leave_
endproc

; Looks for towns called rcx; what is found goes to `towns`.
proc town_search
 begin
 call wkeep
 xchg [towns_asked], rax
 call_ free_, rax
 inv SetEvent, [feeds_event]
 leave_
endproc
; The computer has just woken up, or there is a network again: what is shown may be old.
proc feeds_again
 begin
 inv GetTickCount64
 add rax, SOON
 cmp qword [weather_due], 0
 je .no_weather             ; not asked for, or about to be anyway
 mov [weather_due], rax
.no_weather:
 cmp qword [github_due], 0
 je .out
 mov [github_due], rax
.out:
 leave_
endproc
; Called once, on the thread of the window
proc feeds_begin
 begin
 ; The settings, but at the page of the feeds
 lea rsi, [panel_settings]
 lea rdi, [to_feeds]
 mov ecx, PANEL_size / 8
 rep movsq
 lea rax, [feeds_page_open]
 mov [to_feeds + PANEL.open], rax
 inv CreateEventW, 0, 0, 0, 0
 mov [feeds_event], rax
 call_ spawn, &feeds_worker, 0
 call limits_begin
 leave_
endproc
feeds_page_open:
 mov dword [settings_page], PAGE_FEEDS
 jmp [panel_settings + PANEL.open]

; --- the weather ---

; Sky ecx, edx: 1 by day → rax: a picture letter
global feeds_glyph
feeds_glyph:
 lea rax, [glyphs]
 test edx, edx
 jnz .day
 add rax, 7 * 8
.day:
 mov rax, [rax + rcx * 8]
 ret

proc weather_size
 begin
 ff [rcx], 400.0
 ff [rcx + 4], 376.0
 leave_
endproc
proc weather_draw
 local %$a, 16
 local %$h, 16
 local %$r, 16
 local %$c, 16
 begin
 mov rbx, [weather_now]
 test rbx, rbx
 jz .out
 inset_ p_area, 18.0, 18.0, %$a
 cut top, %$a, 64.0, %$h
 cut left, %$h, 60.0, %$r
 call_ feeds_glyph, dword [rbx + WEATHER.sky], dword [rbx + WEATHER.day]
 text_ rax, &%$r, 4200, 400, &c_text
 cut left, %$h, 8.0, _
 cut left, %$h, 84.0, %$r
 movss xmm0, [rbx + WEATHER.temp]
 call feeds_degrees
 text_ rax, &%$r, 3800, 600, &c_text
 copy_ %$r, %$h
 mf [%$r + 4], [%$h + 4], add, 10.0
 ff [%$r + 12], 22.0
 call_ cfg_get, &town_key
 test rax, rax
 jz .nameless
 call_ feeds_part, rax, 0
 text_ rax, &%$r, 1500, 600 | RIGHT, &c_text
.nameless:
 mf [%$r + 4], [%$h + 4], add, 32.0
 ff [%$r + 12], 18.0
 mov eax, [rbx + WEATHER.sky]
 lea rcx, [sky_names]
 mov rcx, [rcx + rax * 8]
 text_ rcx, &%$r, 1250, 400 | RIGHT, &c_dim
 cut top, %$a, 8.0, _
 cut top, %$a, 24.0, %$h

 lf xmm1, 4.0
 call_ cell, &%$h, 3, 0, &%$r
 movss xmm0, [rbx + WEATHER.feels]
 call feeds_degrees
 lw rdx, "Feels like"
 call_ weather_fact, &%$r, _, rax
 lf xmm1, 4.0
 call_ cell, &%$h, 3, 1, &%$r
 movss xmm0, [rbx + WEATHER.wind]
 lw rdx, " km/h"
 call feeds_whole
 lw rdx, "Wind"
 call_ weather_fact, &%$r, _, rax
 lf xmm1, 4.0
 call_ cell, &%$h, 3, 2, &%$r
 movss xmm0, [rbx + WEATHER.humidity]
 lw rdx, "%"
 call feeds_whole
 lw rdx, "Humidity"
 call_ weather_fact, &%$r, _, rax

 cut top, %$a, 10.0, _
 cut top, %$a, 92.0, %$h
 call_ ui_card, &%$h
 inset_ %$h, 8.0, 8.0, %$h
 ; Every other hour
 mov r12d, [rbx + WEATHER.hours_n]
 inc r12d
 shr r12d, 1
 cmp r12d, 7
 jbe .hours
 mov r12d, 7
.hours:
 xor esi, esi
.hour:
 cmp esi, r12d
 jae .days
 mov edi, esi
 shl edi, 5
 lea rdi, [rbx + rdi + WEATHER.hours]
 xorps xmm1, xmm1
 call_ cell, &%$h, 7, rsi, &%$c
 copy_ %$r, %$c
 ff [%$r + 12], 16.0
 call_ feeds_clock, dword [rdi + HOUR.hour]
 text_ rax, &%$r, 1080, 400 | CENTER, &c_faint
 mf [%$r + 4], [%$c + 4], add, 18.0
 ff [%$r + 12], 24.0
 mov ecx, [rdi + HOUR.hour]
 sub ecx, 6
 xor edx, edx
 cmp ecx, 15                ; from six to nine in the evening
 setb dl
 call_ feeds_glyph, dword [rdi + HOUR.sky]
 text_ rax, &%$r, 1700, 400 | CENTER, &c_text
 mf [%$r + 4], [%$c + 4], add, 43.0
 ff [%$r + 12], 18.0
 movss xmm0, [rdi + HOUR.temp]
 call feeds_degrees
 text_ rax, &%$r, 1300, 600 | CENTER, &c_text
 lf xmm1, 10.0
 movss xmm0, [rdi + HOUR.rain]
 comiss xmm0, xmm1
 jb .dry
 lw rdx, "%"
 call feeds_whole
 mov r13, rax
 mf [%$r + 4], [%$c + 4], add, 61.0
 ff [%$r + 12], 14.0
 text_ r13, &%$r, 1050, 400 | CENTER, &c_accent
.dry:
 inc esi
 jmp .hour
.days:
 cut top, %$a, 10.0, _
 call_ weather_days, rbx, &%$a
.out:
 leave_
endproc
; A name and a value: rectangle rcx, name rdx, value r8
proc weather_fact
 local %$r, 16
 local %$w
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov rdi, r8
 call_ measure, rsi, 1200, 400
 mfop xmm0, add, 5.0
 movss [%$w], xmm0
 text_ rsi, rbx, 1200, 400, &c_faint
 copy_ %$r, rbx
 cut left, %$r, [%$w], _
 text_ rdi, &%$r, 1200, 600, &c_dim
 leave_
endproc
; The coming days of WEATHER rcx in rectangle rdx, each with its part of what the coldest and the warmest make up together
proc weather_days
 local %$a, 16
 local %$r, 16
 local %$c, 16
 local %$lo
 local %$k
 begin
 mov rbx, rcx
 copy_ %$a, rdx
 mov r12d, [rbx + WEATHER.days_n]
 cmp r12d, 5
 jbe .few
 mov r12d, 5
.few:
 test r12d, r12d
 jz .out
 lea rdi, [rbx + WEATHER.days]
 movss xmm0, [rdi + DAY.low]
 movss xmm1, [rdi + DAY.high]
 mov ecx, r12d
 mov rdx, rdi
.range:
 minss xmm0, [rdx + DAY.low]
 maxss xmm1, [rdx + DAY.high]
 add rdx, DAY_size
 dec ecx
 jnz .range
 movss [%$lo], xmm0
 subss xmm1, xmm0
 mfop xmm1, max, 1.0
 movss [%$k], xmm1
 xor esi, esi
.day:
 cut top, %$a, 27.0, %$r
 lw r13, "Today"
 test esi, esi
 jz .named
 ; The first of January 1970 was a Thursday.
 mov eax, [rdi + DAY.date]
 add eax, 3 + 7 * 200000
 xor edx, edx
 mov ecx, 7
 div ecx
 lea rcx, [week]
 mov r13, [rcx + rdx * 8]
.named:
 cut left, %$r, 108.0, %$c
 text_ r13, &%$c, 1300, 400, &c_text
 cut left, %$r, 34.0, %$c
 call_ feeds_glyph, dword [rdi + DAY.sky], 1
 text_ rax, &%$c, 1500, 400 | CENTER, &c_text
 cut left, %$r, 38.0, %$c
 movss xmm0, [rdi + DAY.low]
 call feeds_degrees
 text_ rax, &%$c, 1250, 400 | RIGHT, &c_dim
 cut right, %$r, 36.0, %$c
 movss xmm0, [rdi + DAY.high]
 call feeds_degrees
 text_ rax, &%$c, 1250, 600 | RIGHT, &c_text
 extern ui_pool, p_light
 mf [%$c], [%$r], add, 10.0
 mf [%$c + 4], [%$r + 12], mul, 0.5, add, [%$r + 4], sub, 2.5
 mf [%$c + 8], [%$r + 8], sub, 14.0
 ff [%$c + 12], 5.0
 lf xmm1, 2.5
 call_ ui_pool, &%$c, _, &c_track
 mf xmm3, [rdi + DAY.low], sub, [%$lo], mul, [%$c + 8], div, [%$k], add, [%$c]
 mf xmm4, [rdi + DAY.high], sub, [rdi + DAY.low], mul, [%$c + 8], div, [%$k], max, 5.0
 movss [%$c], xmm3
 movss [%$c + 8], xmm4
 stops_
 stop_ 0.0, c_accent
 stop_ 1.0, c_warn
 lf xmm1, 2.5
 call_ p_light, &%$c, _, &grad, 2 | RIGHT_
 add rdi, DAY_size
 inc esi
 cmp esi, r12d
 jb .day
.out:
 leave_
endproc

; --- contributions ---

; How a day with level ecx looks → rax: a colour
proc github_color
 begin
 lea rax, [c_track]
 test ecx, ecx
 jz .out
 dec ecx
 mov eax, 3
 cmp ecx, eax
 cmova ecx, eax
 lea rax, [.shades]
 movss xmm1, [rax + rcx * 4]
 lea rcx, [c_accent]
 call alpha
.out:
 leave_
[section .rdata]
align 4
.shades: dd 0.35, 0.55, 0.78, 1.0
__?SECT?__
endproc
; The contributions of the last ecx days → eax, edx: how many days in a row there was something
proc github_sum
 begin
 mov esi, ecx
 call feeds_today
 mov edi, eax
 sub esi, eax
 neg esi                    ; the day before the first that counts
 xor ebx, ebx
 mov r8, [github_now]
 test r8, r8
 jz .out
 mov ecx, [r8 + BUSIES.n]
 lea r9, [r8 + BUSIES.items]
.next:
 test ecx, ecx
 jz .summed
 mov eax, [r9 + BUSY.date]
 cmp eax, esi
 jle .not
 cmp eax, edi
 jg .not
 add ebx, [r9 + BUSY.count]
.not:
 add r9, BUSY_size
 dec ecx
 jmp .next
.summed:
 ; Back from today, which does not break the streak until it is over
 xor r12d, r12d
 mov esi, edi
.day:
 mov ecx, [r8 + BUSIES.n]
 lea r9, [r8 + BUSIES.items]
.look:
 test ecx, ecx
 jz .nothing
 cmp [r9 + BUSY.date], esi
 jne .other
 cmp dword [r9 + BUSY.count], 0
 jne .something
.other:
 add r9, BUSY_size
 dec ecx
 jmp .look
.something:
 inc r12d
 jmp .back
.nothing:
 cmp esi, edi
 jne .out
.back:
 dec esi
 lea eax, [rsi + 400]
 cmp eax, edi
 jg .day
.out:
 mov eax, ebx
 mov edx, r12d
 test r8, r8
 jnz .known
 xor edx, edx
.known:
 leave_
endproc
; The name on GitHub → rax: a text or 0
proc github_user
 begin
 call_ cfg_get, &user_key
 test rax, rax
 jz .out
 cmp word [rax], 0
 jne .out
 xor eax, eax
.out:
 leave_
endproc

proc github_size
 begin
 ff [rcx], 400.0
 ff [rcx + 4], 260.0
 leave_
endproc
proc github_draw
 local %$a, 16
 local %$h, 16
 local %$r, 16
 local %$t, 16
 local %$b, 64
 local %$cell
 local %$first
 begin
 inset_ p_area, 18.0, 18.0, %$a
 call github_user
 mov rbx, rax
 lw rdx, "GitHub"
 call_ ui_title, &%$a, _, rbx
 mov rdi, [github_now]
 lw r8, "Whose contributions?"
 test rbx, rbx
 jz .empty
 lw r8, "Nothing to show yet"
 test rdi, rdi
 jz .empty
 cmp dword [rdi + BUSIES.n], 0
 je .empty

 cut top, %$a, 56.0, %$h
 xor esi, esi
.card:
 lf xmm1, 8.0
 call_ cell, &%$h, 3, rsi, &%$r
 call_ ui_card, &%$r
 mov ecx, 1
 lw r12, "Today"
 cmp esi, 1
 jb .count
 mov ecx, 7
 lw r12, "Week"
 je .count
 lw r12, "Streak"
 call github_sum
 mov eax, edx
 jmp .counted
.count:
 call github_sum
.counted:
 call_ wint, &%$b, rax
 mf [%$t], [%$r], add, 13.0
 mf [%$t + 4], [%$r + 4], add, 7.0
 mf [%$t + 8], [%$r + 8], sub, 20.0
 ff [%$t + 12], 24.0
 text_ &%$b, &%$t, 1800, 600, &c_text
 mf [%$t + 4], [%$r + 4], add, 31.0
 ff [%$t + 12], 16.0
 text_ r12, &%$t, 1150, 400, &c_dim
 inc esi
 cmp esi, 3
 jb .card

 ; 24 weeks, one column each
 cut top, %$a, 12.0, _
 call feeds_today
 mov r12d, eax
 lw rcx, "general.week_starts_monday"
 mov edx, 1
 call cfg_int
 xor ecx, ecx
 test eax, eax
 setz cl
 lea eax, [r12 + rcx + 3 + 7 * 200000]
 xor edx, edx
 mov ecx, 7
 div ecx
 mov eax, r12d
 sub eax, edx
 sub eax, 23 * 7
 mov [%$first], eax
 mf [%$cell], [%$a + 8], add, 3.0, div, 24.0
 mov r13d, [rdi + BUSIES.n]
 lea r14, [rdi + BUSIES.items]
.day:
 mov eax, [r14 + BUSY.date]
 cmp eax, r12d
 jg .next
 sub eax, [%$first]
 js .next
 xor edx, edx
 mov ecx, 7
 div ecx
 cvtsi2ss xmm3, eax
 mulss xmm3, [%$cell]
 addss xmm3, [%$a]
 movss [%$r], xmm3
 cvtsi2ss xmm3, edx
 mulss xmm3, [%$cell]
 addss xmm3, [%$a + 4]
 movss [%$r + 4], xmm3
 mf [%$r + 8], [%$cell], sub, 3.0
 mf [%$r + 12], [%$cell], sub, 3.0
 call_ github_color, dword [r14 + BUSY.level]
 fill_ &%$r, 3.4, rax
.next:
 add r14, BUSY_size
 dec r13d
 jnz .day
 copy_ %$r, %$a
 mf [%$r + 12], [%$cell], mul, 7.0
 call_ github_profile, rbx
 lw r9, "Open profile"
 mov dword [%$cell], __float32__(-1.0)
 extern spot
 call_ spot, &%$r, A_OPEN, rax, _, dword [%$cell]
 jmp .out
.empty:
 copy_ %$r, %$a
 mf [%$r + 12], [%$a + 12], sub, 46.0
 lw r9, "Enter a user name in settings"
 call_ ui_empty, &%$r, 0xE943
 cut bottom, %$a, 36.0, %$r
 lw rdx, "Open settings"
 call_ ui_press, &%$r, _, A_PANEL, &to_feeds, 0, 0
.out:
 leave_
endproc
; The page of user rcx → rax. It stays: what is clicked is looked up later.
proc github_profile
 begin
 mov rbx, rcx
 cmp rcx, [profile_of]
 je .there
 mov [profile_of], rcx
 call_ wlen, rbx
 lea rcx, [rax * 2 + 64]
 call alloc
 mov rsi, rax
 lw rdx, "https://github.com/"
 call_ wcopy, rsi
 call_ wcopy, rax, rbx
 xchg [profile], rsi
 call_ feeds_retire, rsi
.there:
 mov rax, [profile]
 leave_
endproc

; Between the first and the last gap of its island: how many today, and the last seven days
proc isle_github
 local %$b, 64
 local %$today
 local %$r, 16
 begin
 call feeds_today
 mov [%$today], eax
 mov ecx, eax
 call github_day
 mov ebx, edx
 call_ f_icon, 0xE943, 1400, &c_dim
 mf [f_x], [f_x], add, 8.0
 call_ wint, &%$b, rbx
 call_ f_text, &%$b, 1300, 600, &c_text, 0
 mf [f_x], [f_x], add, 5.0
 lw rcx, "today"
 call_ f_text, rcx, 1250, 400, &c_dim, 0
 mf [f_x], [f_x], add, 9.0
 mov esi, -6
.day:
 mov ecx, [%$today]
 add ecx, esi
 call github_day
 mov edi, eax
 lf xmm0, 10.0
 call room
 jz .drawn
 middle f_r, 10.0, 10.0, %$r
 call_ github_color, rdi
 fill_ &%$r, 3.0, rax
.drawn:
 test esi, esi
 jz .out
 mf [f_x], [f_x], add, 3.0
 inc esi
 jmp .day
.out:
 leave_
endproc
; Day ecx → eax: its level, edx: how many contributions
proc github_day
 begin
 xor eax, eax
 xor edx, edx
 mov r8, [github_now]
 test r8, r8
 jz .out
 mov r9d, [r8 + BUSIES.n]
 add r8, BUSIES.items
.next:
 test r9d, r9d
 jz .out
 cmp [r8 + BUSY.date], ecx
 jne .on
 mov eax, [r8 + BUSY.level]
 mov edx, [r8 + BUSY.count]
.on:
 add r8, BUSY_size
 dec r9d
 jmp .next
.out:
 leave_
endproc

; --- the made-up day ---

proc weather_demo
 begin
 lw rdx, "Kraków|Małopolskie, Polska|50.0|20.0"
 call_ put, &town_key
 call_ alloc, WEATHER_size
 mov rbx, rax
 ff [rbx + WEATHER.temp], 17.0
 ff [rbx + WEATHER.feels], 15.4
 ff [rbx + WEATHER.wind], 14.0
 ff [rbx + WEATHER.humidity], 62.0
 mov dword [rbx + WEATHER.sky], SKY_PARTLY
 mov dword [rbx + WEATHER.day], 1
 mov dword [rbx + WEATHER.hours_n], 24
 lea rdi, [rbx + WEATHER.hours]
 xor esi, esi
.hour:
 lea eax, [rsi + 16]
 xor edx, edx
 mov ecx, 24
 div ecx
 mov [rdi + HOUR.hour], edx
 cvtsi2ss xmm1, esi
 mfop xmm1, mul, 0.4
 lf xmm0, 17.0
 subss xmm0, xmm1
 movss [rdi + HOUR.temp], xmm0
 mov eax, esi
 xor edx, edx
 mov ecx, 5
 div ecx
 mov dword [rdi + HOUR.sky], SKY_PARTLY
 cmp edx, 3
 jne .dry
 mov dword [rdi + HOUR.sky], SKY_RAIN
.dry:
 imul eax, esi, 7
 xor edx, edx
 mov ecx, 60
 div ecx
 cvtsi2ss xmm0, edx
 movss [rdi + HOUR.rain], xmm0
 add rdi, HOUR_size
 inc esi
 cmp esi, 24
 jb .hour
 mov dword [rbx + WEATHER.days_n], 7
 lea rdi, [rbx + WEATHER.days]
 xor esi, esi
.day:
 call feeds_today
 add eax, esi
 mov [rdi + DAY.date], eax
 lea eax, [rsi + 6]
 cvtsi2ss xmm0, eax
 movss [rdi + DAY.low], xmm0
 mov eax, esi
 xor edx, edx
 mov ecx, 3
 div ecx
 lea rax, [.skies]
 mov eax, [rax + rdx * 4]
 mov [rdi + DAY.sky], eax
 lea eax, [rdx * 2 + 15]
 cvtsi2ss xmm0, eax
 movss [rdi + DAY.high], xmm0
 add rdi, DAY_size
 inc esi
 cmp esi, 7
 jb .day
 mov [weather_now], rbx
 leave_
[section .rdata]
align 4
.skies: dd SKY_PARTLY, SKY_RAIN, SKY_CLEAR
__?SECT?__
endproc
proc github_demo
 begin
 lw rdx, "ada"
 call_ put, &user_key
 call_ alloc, BUSIES_size
 mov rbx, rax
 mov dword [rbx + BUSIES.n], 200
 lea rdi, [rbx + BUSIES.items]
 call feeds_today
 lea r12d, [rax - 199]
 xor esi, esi
.day:
 lea eax, [r12 + rsi]
 mov [rdi + BUSY.date], eax
 mov eax, esi
 imul eax, esi
 xor edx, edx
 mov ecx, 7
 div ecx
 lea rax, [.levels]
 movzx eax, byte [rax + rdx]
 mov [rdi + BUSY.level], eax
 xor ecx, ecx
 test eax, eax
 jz .none
 add edx, edx
 mov ecx, 1
 cmp edx, ecx
 cmova ecx, edx
.none:
 mov [rdi + BUSY.count], ecx
 add rdi, BUSY_size
 inc esi
 cmp esi, 200
 jb .day
 mov [github_now], rbx
 leave_
[section .rdata]
.levels: db 0, 2, 1, 3, 4, 0, 1
__?SECT?__
endproc
