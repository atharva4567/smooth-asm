; What opens above the middle island: music, a timer, things kept, to-dos and notifications, and the days ahead.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "home.inc"
extern p_area, p_light, p_stroke, p_icon, p_clip, p_unclip, p_sees, measure, spot, alpha, minus, greeting
extern ui_plate, ui_gem, ui_picture, wint, wcopy, wsame, cfg_int, palette_dark, panel_settings
extern date_days, date_civil, date_weekday, date_month_len, date_month_start, date_add_months, date_week_start, date_split, date_now, date_today
extern date_month, date_short, date_long, date_clock, date_countdown
extern day_begin, day_plan, day_flag, day_submit, day_timer, day_pause, day_stop, day_agenda, day_left, seconds_left, home_dial, pause_button
extern todos, todos_n, owns, owns_n, agenda, day_shown, day_home_open, home_timer, field_todo, field_agenda, field_timer
extern todo_add, todo_done, todo_delete, own_add, own_delete, ics_events, ics_begin, ics_look
extern media_begin, media_track, media_position, media_colour, media_do, media_slide, media_let_go, media_demo, track_picture
extern stash_n, stash_rows, stash_act, notes_n, notes_denied, notes_rows, notes_act, code_copy, stash_demo

LIST_HIGH equ 186
T_STASH equ 0
T_TODO equ 1
T_NOTES equ 2
DEMO_DAY equ 20587           ; Thursday, 14 May 2026

section .bss
tab: resd 1                 ; the one the user has chosen
month: resd 1               ; 1 while the whole month is shown
tabs_n: resd 1
tab_ids: resd 3
alignb 8
tab_names: resq 3           ; addresses of the texts below
alignb 2
tab_texts: resw 3 * 32
focus_text: resw 32
month_text: resw 32
day_texts: resw 42 * 48     ; what the days are called

section .text

; The app Windows knows as rcx → rax: REC, or 0
proc app_rec
 begin
 mov rsi, rcx
 mov rbx, [apps]
 mov edi, [apps_n]
.next:
 dec edi
 js .no
 call_ wsame, [rbx + REC.id], rsi
 test eax, eax
 jnz .this
 add rbx, REC_size
 jmp .next
.no:
 xor ebx, ebx
.this:
 mov rax, rbx
 leave_
endproc

; --- its shape ---

; Do weeks begin on Monday? → eax
proc monday
 begin
 lw rcx, "general.week_starts_monday"
 call_ day_flag, _, 1
 leave_
endproc
; Which tabs there are, into `tab_ids` → eax: the place of the one on show, -1 when there is none
proc tabs
 begin
 xor esi, esi
 lea rdi, [tab_ids]
%macro tab_ 2
 lw rcx, %1
 call_ day_flag, _, 1
 test eax, eax
 jz %%no
 mov dword [rdi + rsi * 4], %2
 inc esi
%%no:
%endmacro
 tab_ "home.stash", T_STASH
 tab_ "home.todo", T_TODO
 tab_ "home.notifications", T_NOTES
 mov [tabs_n], esi
 mov eax, -1
 test esi, esi
 jz .out
 mov ecx, [tab]
.find:
 dec esi
 js .first                  ; the chosen one has been switched off
 cmp [rdi + rsi * 4], ecx
 jne .find
 mov eax, esi
 jmp .out
.first:
 xor eax, eax
.out:
 leave_
endproc
; The first day the calendar shows → eax, edx: how many weeks
proc weeks
 begin
 call monday
 mov edi, eax
 mov ecx, [day_shown]
 cmp dword [month], 0
 jne .month
 call_ date_week_start, _, rdi
 mov edx, 1
 jmp .out
.month:
 call date_month_start
 mov ebx, eax
 call_ date_week_start, rax, rdi
 mov esi, eax
 call_ date_civil, rbx
 call_ date_month_len, rax, rdx
 add eax, ebx
 sub eax, esi
 add eax, 6
 xor edx, edx
 mov ecx, 7
 div ecx
 mov edx, eax
 mov eax, esi
.out:
 leave_
endproc
proc home_size
 local %$most
 local %$h
 begin
 mov rbx, rcx
 mfop xmm1, sub, 24.0
 movss [%$most], xmm1
 ff [rbx], 456.0
 mov esi, 18 + 50 + 12
 call has_media
 test rax, rax
 jz .timer
 add esi, 116 + 10
.timer:
 lw rcx, "home.timer"
 call_ day_flag, _, 1
 test eax, eax
 jz .tabs
 add esi, 52 + 10
.tabs:
 call tabs
 test eax, eax
 js .calendar
 add esi, 36 + 10 + LIST_HIGH + 10
.calendar:
 lw rcx, "home.calendar"
 call_ day_flag, _, 1
 test eax, eax
 jz .done
 call weeks
 imul edx, edx, 40
 lea esi, [rsi + rdx + 34 + 22 + 8 + 8 + 40 + 18 - 4]
 call_ day_agenda, dword [day_shown]
 mov ecx, 1
 test eax, eax
 cmovz eax, ecx
 mov ecx, 4
 cmp eax, ecx
 cmova eax, ecx
 imul eax, eax, 40
 add esi, eax
.done:
 cvtsi2ss xmm0, esi
 minss xmm0, [%$most]
 movss [rbx + 4], xmm0
 leave_
endproc
; What is playing, if that is to be seen here → rax: TRACK or 0
proc has_media
 begin
 lw rcx, "home.media"
 call_ day_flag, _, 1
 test eax, eax
 jz .out
 call media_track
.out:
 leave_
endproc

proc home_open
 begin
 call date_today
 mov [day_shown], eax
 mov dword [day_home_open], 1
 call ics_look
 leave_
endproc
proc home_close
 begin
 mov dword [day_home_open], 0
 leave_
endproc

; --- painting ---

proc home_draw
 local %$a, 16
 local %$h, 16
 local %$r, 16
 local %$b, 128
 begin
 inset_ p_area, 18.0, 18.0, %$a
 cut top, %$a, 50.0, %$h
 cut top, %$a, 12.0, _
 cut right, %$h, 36.0, %$r
 middle %$r, 34.0, 34.0, %$r
 lw rax, "Settings"
 call_ ui_icon_button, &%$r, 0xE713, A_PANEL, &panel_settings, rax
 call date_now
 call_ date_split, rax
 mov ebx, eax               ; today
 mov eax, edx
 xor edx, edx
 mov ecx, 60
 div ecx
 call_ date_clock, &%$b, rax
 call_ measure, &%$b, 3000, 600
 mfop xmm0, add, 6.0
 movss [%$r], xmm0
 cut right, %$h, [%$r], %$r
 text_ &%$b, &%$r, 3000, 600 | RIGHT, &c_text
 cut right, %$h, 10.0, _
 mf xmm3, [%$h + 4], add, 2.0
 rect_ %$r, [%$h], xmm3, [%$h + 8], 26.0
 call greeting
 text_ rax, &%$r, 1900, 600, &c_text
 mf xmm3, [%$h + 4], add, 28.0
 rect_ %$r, [%$h], xmm3, [%$h + 8], 18.0
 call_ date_long, &%$b, rbx
 text_ &%$b, &%$r, 1250, 400, &c_dim

 call has_media
 mov rsi, rax
 test rax, rax
 jz .timer
 cut top, %$a, 116.0, %$r
 call_ music, rsi, &%$r
 cut top, %$a, 10.0, _
.timer:
 lw rcx, "home.timer"
 call_ day_flag, _, 1
 test eax, eax
 jz .tabs
 cut top, %$a, 52.0, %$r
 call_ timer_card, &%$r
 cut top, %$a, 10.0, _
.tabs:
 call tabs
 mov esi, eax
 test eax, eax
 js .calendar
 call tab_labels
 cut top, %$a, 36.0, %$r
 call_ ui_segments, &%$r, &tab_names, dword [tabs_n], rsi, H_TAB
 cut top, %$a, 10.0, _
 cut top, %$a, 186.0, %$r
 cut top, %$a, 10.0, _
 lea rax, [tab_ids]
 call_ lists, &%$r, dword [rax + rsi * 4]
.calendar:
 lw rcx, "home.calendar"
 call_ day_flag, _, 1
 test eax, eax
 jz .out
 call_ calendar, &%$a
.out:
 leave_
endproc

; TRACK rcx in rectangle rdx
proc music
 local %$a, 16
 local %$r, 16
 local %$top, 16
 local %$keys, 16
 local %$bar, 16
 local %$tint
 local %$v
 local %$now
 local %$b, 64
 begin
 mov rbx, rcx
 mov rsi, rdx
 call media_colour
 mov [%$tint], rax
 mov rdi, rax
 lf xmm1, 20.0
 call_ ui_plate, rsi, _, &c_card
 stops_
 stop_ 0.0, rdi, 0.34
 stop_ 0.6, rdi, 0.12
 stop_ 1.0, rdi, 0.04
 lf xmm1, 20.0
 call_ p_light, rsi, _, &grad, 3 | ACROSS
 inset_ rsi, 12.0, 12.0, %$a
 cut left, %$a, 92.0, %$r
 cmp qword [rbx + TRACK.cover], 0
 jne .cover
 fill_ &%$r, 13.0, &c_track
 middle %$r, 44.0, 44.0, %$r
.cover:
 lf xmm2, 13.0
 call_ track_picture, rbx, &%$r
 cut left, %$a, 14.0, _
 cut top, %$a, 40.0, %$top
 cmp dword [rbx + TRACK.sources], 1
 jbe .words
 cut right, %$top, 30.0, %$r
 ff [%$r + 8], 28.0
 ff [%$r + 12], 28.0
 lw rax, "Another player"
 call_ ui_icon_button, &%$r, 0xEC15, H_MEDIA, M_OTHER, rax
.words:
 rect_ %$r, [%$top], [%$top + 4], [%$top + 8], 21.0
 text_ [rbx + TRACK.title], &%$r, 1450, 600, &c_text
 mf xmm3, [%$top + 4], add, 20.0
 rect_ %$r, [%$top], xmm3, [%$top + 8], 18.0
 mov rcx, [rbx + TRACK.artist]
 cmp word [rcx], 0
 jne .artist
 lw rcx, "Unknown artist"
.artist:
 text_ rcx, &%$r, 1250, 400, &c_dim
 cut bottom, %$a, 32.0, %$keys
 xorpd xmm0, xmm0
 ucomisd xmm0, [rbx + TRACK.duration]
 jae .buttons
 call_ media_position, rbx
 movsd [%$now], xmm0
 divsd xmm0, [rbx + TRACK.duration]
 cvtsd2ss xmm0, xmm0
 movss [%$v], xmm0
 mf xmm3, [%$a + 4], add, 3.0
 rect_ %$top, [%$a], xmm3, [%$a + 8], 14.0
 middle %$top, [%$top + 8], 4.0, %$bar
 movss xmm1, [%$v]
 call_ ui_meter, &%$bar, _, [%$tint]
 cmp dword [rbx + TRACK.can_seek], 0
 je .times
 ; What can be dragged ends where the line does.
 mf xmm3, [%$bar + 8], mul, [%$v], add, [%$bar], sub, 7.0
 mf xmm4, [%$bar], add, [%$bar + 8], sub, 14.0
 minss xmm3, xmm4
 maxss xmm3, [%$bar]
 mf xmm4, [%$bar + 4], sub, 3.0
 rect_ %$r, xmm3, xmm4, 14.0, 10.0
 call_ ui_bead, &%$r
 lw r9, "Position"
 call_ spot, &%$top, H_SEEK | A_SLIDE, 0, _, dword [minus]
 last_ role, ROLE_SLIDER
 mov ecx, [%$v]
 last_ value, ecx
.times:
 cvttsd2si edx, [%$now]
 call_ date_countdown, &%$b, _
 cut left, %$keys, 56.0, %$r
 text_ &%$b, &%$r, 1150, 400, &c_dim
 cvttsd2si edx, [rbx + TRACK.duration]
 call_ date_countdown, &%$b, _
 cut right, %$keys, 56.0, %$r
 text_ &%$b, &%$r, 1150, 400 | RIGHT, &c_dim
.buttons:
 middle %$keys, 128.0, 32.0, %$keys
 ff [%$keys + 8], 32.0
 cmp dword [rbx + TRACK.can_prev], 0
 je .middle
 lw rax, "Previous"
 call_ ui_icon_button, &%$keys, 0xF8AC, H_MEDIA, M_PREV, rax
.middle:
 mf [%$keys], [%$keys], add, 48.0
 fill_ &%$keys, 16.0, &c_text
 mov ecx, 0xF5B0
 lw rsi, "Play"
 cmp dword [rbx + TRACK.playing], 0
 je .icon
 mov ecx, 0xF8AE
 lw rsi, "Pause"
.icon:
 lea r9, [.ink]
 lea rax, [white]
 cmp dword [palette_dark], 0
 cmove r9, rax
 call_ p_icon, _, &%$keys, 1400, _
 mov dword [%$v], __float32__(16.0)
 call_ spot, &%$keys, H_MEDIA, M_TOGGLE, rsi, dword [%$v]
 cmp dword [rbx + TRACK.can_next], 0
 je .out
 mf [%$keys], [%$keys], add, 48.0
 lw rax, "Next"
 call_ ui_icon_button, &%$keys, 0xF8AD, H_MEDIA, M_NEXT, rax
.out:
 leave_
[section .rdata]
align 16
.ink: dd 0.06666667, 0.06666667, 0.07843137, 1.0
__?SECT?__
endproc

; The timer in rectangle rcx, or the ways to start one
proc timer_card
 local %$a, 16
 local %$r, 16
 local %$b, 64
 local %$q
 begin
 mov rbx, rcx
 call_ ui_card, rbx
 inset_ rbx, 10.0, 9.0, %$a
 mov rsi, [home_timer]
 test rsi, rsi
 jz .idle
 cut left, %$a, 34.0, %$r
 lf xmm1, 13.0
 lf xmm2, 3.2
 call_ home_dial, &%$r
 cut left, %$a, 10.0, _
 call seconds_left
 call_ date_countdown, &%$b, rax
 cut left, %$a, 86.0, %$r
 text_ &%$b, &%$r, 2000, 600, &c_text
 cut right, %$a, 34.0, %$r
 lw rax, "End"
 call_ ui_icon_button, &%$r, 0xE711, H_STOP, 0, rax
 cut right, %$a, 4.0, _
 cut right, %$a, 34.0, %$r
 call_ pause_button, &%$r
 lw rcx, "Timer"
 cmp dword [rsi + TIMER.focus], 0
 je .named
 lw rcx, "Focus: alerts are quiet"
.named:
 text_ rcx, &%$a, 1250, 400, &c_dim
 jmp .out
.idle:
 lw rdx, "Focus "
 call_ wcopy, &focus_text
 mov rdi, rax
 call focus_minutes
 call_ wint, rdi, rax
 cut right, %$a, 118.0, %$r
 call_ ui_press, &%$r, &focus_text, H_FOCUS, 0, 1, 0xF272
 cut right, %$a, 8.0, _
 cut right, %$a, 62.0, %$r
 lw rdx, "15 min"
 call_ ui_press, &%$r, _, H_TIMER, 15 * 60, 0, 0
 lw rcx, "Timer 15 min"
 call spot_last
 mov [rax + SPOT.label], rcx
 cut right, %$a, 6.0, _
 cut right, %$a, 55.0, %$r
 lw rdx, "5 min"
 call_ ui_press, &%$r, _, H_TIMER, 5 * 60, 0, 0
 lw rcx, "Timer 5 min"
 call spot_last
 mov [rax + SPOT.label], rcx
 cut right, %$a, 6.0, _
 mov dword [%$q], __float32__(10.0)
 lw r9, "Set a timer"
 call_ spot, &%$a, A_FOCUS, &field_timer, _, dword [%$q]
 last_ role, ROLE_FIELD
 cut left, %$a, 20.0, %$r
 call_ p_icon, 0xE916, &%$r, 1500, &c_dim
 cut left, %$a, 6.0, _
 lw r8, "Timer: 1h 30…"
 call_ write_line, &%$a, &field_timer, _
.out:
 leave_
endproc
; How long a focus lasts → eax: minutes
proc focus_minutes
 begin
 lw rcx, "home.focus_minutes"
 call_ cfg_int, _, 25
 mov ecx, 1
 cmp eax, ecx
 cmovl eax, ecx
 mov ecx, 240
 cmp eax, ecx
 cmovg eax, ecx
 leave_
endproc
; A field without a frame of its own: rectangle rcx, FIELD rdx, r8: what it says while it is empty
proc write_line
 local %$i, 16
 local %$w
 local %$shift
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov rax, r8
 cmp dword [rsi + FIELD.n], 0
 jne .some
 text_ rax, rbx, 1300, 400, &c_faint
.some:
 xorps xmm0, xmm0
 mov edi, [rsi + FIELD.caret]
 test edi, edi
 jz .measured
 lea rdi, [rsi + FIELD.text + rdi * 2]
 mov r12w, [rdi]
 mov word [rdi], 0
 call_ measure, &rsi + FIELD.text, 1300, 400
 mov [rdi], r12w
.measured:
 movss [%$w], xmm0
 mf [%$shift], [%$w], sub, [rbx + 8], add, 4.0, max, 0.0
 cmp dword [rsi + FIELD.n], 0
 je .caret
 inset_ rbx, -1.0, 0.0, %$i
 call_ p_clip, &%$i
 copy_ %$i, rbx
 mf [%$i], [%$i], sub, [%$shift]
 mf [%$i + 8], [%$i + 8], add, [%$shift], add, 1000.0
 text_ &rsi + FIELD.text, &%$i, 1300, 400, &c_text
 call p_unclip
.caret:
 cmp rsi, [field_on]
 jne .out
 middle rbx, 1.6, 18.2, %$i
 mf [%$i], [rbx], add, [%$w], sub, [%$shift]
 fill_ &%$i, 0.8, &c_accent
.out:
 leave_
endproc

; What the tabs are called: with how many there are to look at
proc tab_labels
 begin
 xor ebx, ebx
.next:
 cmp ebx, [tabs_n]
 jae .out
 imul eax, ebx, 64
 lea rdi, [tab_texts]
 add rdi, rax
 lea rax, [tab_names]
 mov [rax + rbx * 8], rdi
 lea rax, [tab_ids]
 mov eax, [rax + rbx * 4]
 xor esi, esi
 lw rdx, "Stash"
 cmp eax, T_STASH
 je .write
 cmp eax, T_NOTES
 je .notes
 lw rdx, "To do"
 mov ecx, [todos_n]
 lea r8, [todos]
.open:
 dec ecx
 js .write
 cmp dword [r8 + TODO.done], 1
 adc esi, 0
 add r8, TODO_size
 jmp .open
.notes:
 lw rdx, "Notifications"
 mov esi, [notes_n]
.write:
 call_ wcopy, rdi
 test esi, esi
 jz .on
 mov dword [rax], ' ' | ' ' << 16
 lea rcx, [rax + 4]
 call_ wint, _, rsi
.on:
 inc ebx
 jmp .next
.out:
 leave_
endproc

; The list of tab edx in rectangle rcx, or why there is nothing in it. The rows are painted by `home_body`.
proc lists
 local %$l, 16
 local %$r, 16
 begin
 mov esi, edx
 copy_ %$l, rcx
 mov ebx, 46
 mov edi, [stash_n]
 cmp esi, T_STASH
 je .counted
 mov ebx, 62
 mov edi, [notes_n]
 cmp esi, T_NOTES
 je .counted
 mov ebx, 36
 mov edi, [todos_n]
 cut bottom, %$l, 36.0, %$r
 lw r8, "Add a to-do"
 call_ ui_input, &%$r, &field_todo, _, 0xE710, 1300
 cut bottom, %$l, 6.0, _
.counted:
 test edi, edi
 jz .none
 copy_ body_r, %$l
 imul ebx, edi
 cmp esi, T_TODO
 je .high
 add ebx, 34                ; the buttons below
.high:
 cvtsi2ss xmm0, ebx
 movss [body_h], xmm0
 jmp .out
.none:
 cmp esi, T_NOTES
 je .notes
 cmp esi, T_TODO
 je .todo
 lw r8, "Nothing here yet"
 lw r9, "What you copy waits here for you"
 call_ ui_empty, &%$l, 0xF0E3, _, _
 jmp .out
.todo:
 lw r8, "All done"
 lw r9, "Write down what you must not forget"
 call_ ui_empty, &%$l, 0xE9D5, _, _
 jmp .out
.notes:
 cmp dword [notes_denied], 0
 jne .denied
 lw r8, "No notifications"
 lw r9, "Enjoy the quiet"
 call_ ui_empty, &%$l, 0xEA8F, _, _
 jmp .out
.denied:
 cut bottom, %$l, 40.0, %$r
 mf [%$r + 4], [%$r + 4], sub, 4.0
 ff [%$r + 12], 32.0
 middle %$r, 160.0, 32.0, %$r
 lw rdx, "Open settings"
 lw r9, "ms-settings:privacy-notifications"
 call_ ui_press, &%$r, _, A_OPEN, _, 0, 0
 lw r8, "Windows is not sharing notifications"
 lw r9, "Allow access in Windows settings"
 call_ ui_empty, &%$l, 0xEA8F, _, _
.out:
 leave_
endproc
proc home_body
 local %$a, 16
 local %$r, 16
 begin
 call tabs
 test eax, eax
 js .out
 lea rcx, [tab_ids]
 mov eax, [rcx + rax * 4]
 cmp eax, T_TODO
 je .todo
 cmp eax, T_NOTES
 je .notes
 call stash_rows
 jmp .out
.notes:
 call notes_rows
 jmp .out
.todo:
 copy_ %$a, p_area
 xor esi, esi
.next:
 cmp esi, [todos_n]
 jae .out
 cut top, %$a, 36.0, %$r
 call_ todo_row, rsi, &%$r
 inc esi
 jmp .next
.out:
 leave_
endproc
; To-do ecx in rectangle rdx, which gets used up
proc todo_row
 local %$i, 16
 local %$q
 begin
 mov edi, ecx
 mov rsi, rdx
 mov eax, edi
 shl eax, 4
 lea rbx, [todos]
 add rbx, rax
 call_ p_sees, rsi
 jz .out
 inset_ rsi, 0.0, 1.0, %$i
 mov dword [%$q], __float32__(10.0)
 call_ spot, &%$i, H_TODO, rdi, [rbx + TODO.text], dword [%$q]
 last_ role, ROLE_TOGGLE
 mov ecx, [rbx + TODO.done]
 last_ value, ecx
 cut left, rsi, 8.0, _
 cut left, rsi, 20.0, %$i
 middle %$i, 18.0, 18.0, %$i
 cmp dword [rbx + TODO.done], 0
 je .open
 lf xmm1, 6.0
 call_ ui_gem, &%$i, _, &c_accent
 call_ p_icon, 0xE73E, &%$i, 1100, &c_on_accent
 lea r12, [c_faint]
 jmp .text
.open:
 lf xmm1, 6.0
 lf xmm2, 1.6
 call_ p_stroke, &%$i, _, _, &c_faint
 lea r12, [c_text]
.text:
 cut left, rsi, 10.0, _
 cut right, rsi, 30.0, %$i
 middle %$i, 26.0, 26.0, %$i
 lw rax, "Delete"
 call_ ui_icon_button, &%$i, 0xE711, H_TODO_DELETE, rdi, rax
 text_ [rbx + TODO.text], rsi, 1300, 400, r12
.out:
 leave_
endproc

; --- the calendar ---

; Everything about the days in rectangle rcx, which gets used up
proc calendar
 local %$h, 16
 local %$r, 16
 local %$c, 16
 local %$today
 local %$first
 local %$weeks
 local %$n
 local %$w
 local %$b, 32
 begin
 mov rbx, rcx
 call date_today
 mov [%$today], eax
 cut top, rbx, 34.0, %$h
 cut right, %$h, 30.0, %$r
 middle %$r, 28.0, 28.0, %$r
 call_ step, 1
 mov r9d, eax
 lw rax, "Later"
 call_ ui_icon_button, &%$r, 0xE76C, H_DAY, _, rax
 cut right, %$h, 30.0, %$r
 middle %$r, 28.0, 28.0, %$r
 call_ step, -1
 mov r9d, eax
 lw rax, "Earlier"
 call_ ui_icon_button, &%$r, 0xE76B, H_DAY, _, rax
 mov eax, [%$today]
 cmp eax, [day_shown]
 je .title
 cut right, %$h, 68.0, %$r
 inset_ %$r, 2.0, 3.0, %$r
 lw rdx, "Today"
 mov r9d, [%$today]
 call_ ui_press, &%$r, _, H_DAY, _, 0, 0
.title:
 call_ date_civil, dword [day_shown]
 mov esi, eax
 call_ date_month, rdx
 call_ wcopy, &month_text, rax
 mov word [rax], ' '
 lea rcx, [rax + 2]
 call_ wint, _, rsi
 call_ measure, &month_text, 1400, 600
 mfop xmm0, add, 34.0
 movss [%$w], xmm0
 cut left, %$h, [%$w], %$c
 inset_ %$c, -4.0, 3.0, %$r
 mov dword [%$w], __float32__(9.0)
 lw r9, "Whole month"
 call_ spot, &%$r, H_MONTH, 0, _, dword [%$w]
 last_ role, ROLE_TOGGLE
 mov ecx, [month]
 last_ value, ecx
 cut right, %$c, 20.0, %$r
 call_ p_icon, 0xE70D, &%$r, 1000, &c_dim
 text_ &month_text, &%$c, 1400, 600, &c_text

 call weeks
 mov [%$first], eax
 mov [%$weeks], edx
 cut top, rbx, 22.0, %$h
 xor esi, esi
.name:
 mov ecx, [%$first]
 add ecx, esi
 call date_weekday
 call_ date_short, rax
 mov rdi, rax
 lf xmm1, 4.0
 call_ cell, &%$h, 7, rsi, &%$c
 text_ rdi, &%$c, 1150, 400 | CENTER, &c_faint
 inc esi
 cmp esi, 7
 jb .name
 xor r12d, r12d             ; which day from the first
.week:
 cut top, rbx, 40.0, %$h
 inset_ %$h, 0.0, 1.0, %$h
 xor esi, esi
.day:
 lf xmm1, 4.0
 call_ cell, &%$h, 7, rsi, &%$c
 middle %$c, 36.0, 36.0, %$c
 mov ecx, [%$first]
 add ecx, r12d
 call_ day_cell, _, r12, &%$c, dword [%$today]
 inc r12d
 inc esi
 cmp esi, 7
 jb .day
 dec dword [%$weeks]
 jnz .week

 cut top, rbx, 8.0, _
 call_ day_agenda, dword [day_shown]
 mov [%$n], eax
 test eax, eax
 jnz .some
 cut top, rbx, 40.0, %$r
 inset_ %$r, 4.0, 0.0, %$r
 lw rcx, "Nothing planned"
 text_ rcx, &%$r, 1300, 400, &c_dim
 jmp .field
.some:
 xor esi, esi
 lea rdi, [agenda]
.entry:
 cut top, rbx, 40.0, %$r
 inset_ %$r, 0.0, 2.0, %$r
 xor r8d, r8d
 cmp esi, 3
 jne .all
 mov r8d, [%$n]
 sub r8d, 4
.all:
 call_ entry, rdi, &%$r, _, dword [%$today]
 add rdi, ENTRY_size
 inc esi
 cmp esi, 4
 jae .field
 cmp esi, [%$n]
 jb .entry
.field:
 cut top, rbx, 8.0, _
 cut top, rbx, 40.0, %$r
 lw r8, "Add to today: lunch 13:00"
 mov eax, [%$today]
 cmp eax, [day_shown]
 je .hint
 lw r8, "Add to this day: lunch 13:00"
.hint:
 call_ ui_input, &%$r, &field_agenda, _, 0xE710, 1300
 leave_
endproc
; The day a week (or a month, while one is shown) after the one on show, ecx: 1, or before it, -1 → eax
proc step
 begin
 mov edx, ecx
 mov ecx, [day_shown]
 cmp dword [month], 0
 jne .month
 imul eax, edx, 7
 add eax, ecx
 jmp .out
.month:
 call date_add_months
.out:
 leave_
endproc
; Day ecx, number edx of those on show, in rectangle r8; r9d: today. A dot for each thing planned
proc day_cell
 local %$r, 16
 local %$b, 32
 local %$q
 local %$n
 begin
 mov esi, ecx
 mov edi, edx
 mov rbx, r8
 lea r12, [c_text]
 lea r13, [c_accent]        ; the dots
 cmp esi, [day_shown]
 jne .other
 lf xmm1, 12.0
 call_ ui_gem, rbx, _, &c_accent
 lea r12, [c_on_accent]
 mov r13, r12
 jmp .number
.other:
 cmp esi, r9d
 jne .plain
 lf xmm1, 12.0
 lf xmm2, 1.5
 call_ p_stroke, rbx, _, _, &c_accent
.plain:
 cmp dword [month], 0
 je .number
 call_ date_civil, dword [day_shown]
 mov r14d, edx
 call_ date_civil, rsi
 cmp edx, r14d
 je .number
 lea r12, [c_faint]
.number:
 call_ date_civil, rsi
 call_ wint, &%$b, r8
 mf xmm3, [rbx + 4], sub, 1.0
 mf xmm4, [rbx + 12], sub, 4.0
 rect_ %$r, [rbx], xmm3, [rbx + 8], xmm4
 text_ &%$b, &%$r, 1350, 600 | CENTER, r12
 call_ day_agenda, rsi
 mov ecx, 3
 cmp eax, ecx
 cmova eax, ecx
 mov [%$n], eax
 test eax, eax
 jz .spot
 ; Five apart, around the middle
 lea ecx, [rax - 1]
 cvtsi2ss xmm3, ecx
 mfop xmm3, mul, -2.5
 mf xmm0, [rbx + 8], mul, 0.5, add, [rbx], sub, 1.7
 addss xmm3, xmm0
 mf xmm4, [rbx + 4], add, [rbx + 12], sub, 8.2
 rect_ %$r, xmm3, xmm4, 3.4, 3.4
.dot:
 fill_ &%$r, 1.7, r13
 mf [%$r], [%$r], add, 5.0
 dec dword [%$n]
 jnz .dot
.spot:
 imul eax, edi, 96
 lea rdi, [day_texts]
 add rdi, rax
 call_ date_long, rdi, rsi
 mov dword [%$q], __float32__(12.0)
 call_ spot, rbx, H_DAY, rsi, rdi, dword [%$q]
 last_ role, ROLE_RADIO
 xor ecx, ecx
 cmp esi, [day_shown]
 sete cl
 last_ value, ecx
 leave_
endproc
; ENTRY rcx in rectangle rdx, which gets used up; r8d: how many more there would be, r9d: today
proc entry
 local %$r, 16
 local %$b, 64
 local %$w
 local %$today
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov edi, r8d
 mov [%$today], r9d
 lf xmm1, 13.0
 call_ ui_plate, rsi, _, &c_card
 ; All day? When it lasts that long, or runs from midnight to midnight; one of the user's own has no end.
 mov rax, [rbx + ENTRY.end]
 mov rcx, [rbx + ENTRY.start]
 sub rax, rcx
 mov r12d, 1
 cmp rax, 86400
 jge .known
 call_ date_split, rcx
 test edx, edx
 jnz .timed
 cmp qword [rbx + ENTRY.own], 0
 jge .known
 mov rcx, [rbx + ENTRY.end]
 cmp rcx, [rbx + ENTRY.start]
 jle .timed
 call_ date_split, rcx
 test edx, edx
 jz .known
.timed:
 xor r12d, r12d
.known:
 ; Over?
 xor r13d, r13d
 test r12d, r12d
 jz .clock
 mov eax, [day_shown]
 cmp eax, [%$today]
 setl r13b
 jmp .bar
.clock:
 call date_now
 mov rcx, [rbx + ENTRY.start]
 cmp rcx, [rbx + ENTRY.end]
 cmovl rcx, [rbx + ENTRY.end]
 cmp rcx, rax
 setl r13b
.bar:
 mf xmm3, [rsi], add, 7.0
 mf xmm4, [rsi + 4], add, 8.0
 mf xmm5, [rsi + 12], sub, 16.0
 rect_ %$r, xmm3, xmm4, 3.0, xmm5
 lea r8, [c_accent]
 lea rax, [c_faint]
 test r13d, r13d
 cmovnz r8, rax
 lf xmm1, 1.5
 call_ p_fill, &%$r, _, _
 cut left, rsi, 18.0, _
 lw rcx, "All day"
 test r12d, r12d
 jnz .when
 call_ date_split, [rbx + ENTRY.start]
 mov eax, edx
 xor edx, edx
 mov ecx, 60
 div ecx
 call_ date_clock, &%$b, rax
 lea rcx, [%$b]
.when:
 mov r14, rcx
 cut left, rsi, 62.0, %$r
 text_ r14, &%$r, 1250, 600, &c_dim
 cmp qword [rbx + ENTRY.own], 0
 jl .more
 cut right, rsi, 32.0, %$r
 middle %$r, 26.0, 26.0, %$r
 lw rax, "Delete"
 call_ ui_icon_button, &%$r, 0xE711, H_EVENT_DELETE, [rbx + ENTRY.own], rax
.more:
 test edi, edi
 jle .title
 mov word [%$b], '+'
 call_ wint, &%$b + 2, rdi
 cut right, rsi, 34.0, %$r
 inset_ %$r, 6.0, 0.0, %$r
 text_ &%$b, &%$r, 1200, 600 | RIGHT, &c_dim
.title:
 call_ measure, [rbx + ENTRY.title], 1300, 400
 minss xmm0, [rsi + 8]
 movss [%$w], xmm0
 lea r8, [c_text]
 lea rax, [c_dim]
 test r13d, r13d
 cmovnz r8, rax
 mov r14, r8
 text_ [rbx + ENTRY.title], rsi, 1300, 400, r14
 mov r12, [rbx + ENTRY.place]
 test r12, r12
 jz .out
 cmp word [r12], 0
 je .out
 mf xmm3, [rsi + 8], sub, [%$w]
 comiss xmm3, [.least]
 jbe .out
 mfop xmm3, sub, 18.0
 mf xmm4, [rsi], add, [%$w], add, 10.0
 rect_ %$r, xmm4, [rsi + 4], xmm3, [rsi + 12]
 text_ r12, &%$r, 1200, 400, &c_faint
.out:
 leave_
[section .rdata]
align 4
.least: dd 60.0
__?SECT?__
endproc

; --- what clicks do ---

; ecx: act, rdx: data, xmm2: where a slider is → eax: what the panel has to do. Also for clicks in the pill, where nobody needs
; the answer.
proc home_act
 begin
 mov rsi, rdx
 cmp ecx, A_LET_GO
 je .let_go
 cmp ecx, A_ENTERED
 je .entered
 cmp ecx, A_TYPED
 je .paint
 and ecx, ~A_SLIDE
 cmp ecx, A_OWN + 0x100
 jae .others
 sub ecx, H_TAB
 cmp ecx, H_CODE - H_TAB
 ja .nothing
 lea rax, [.each]
 movsxd rdx, dword [rax + rcx * 4]
 add rax, rdx
 jmp rax
[section .rdata]
align 4
.each: dd .tab - .each, .timer - .each, .focus - .each, .pause - .each, .stop - .each, .todo - .each, .todo_delete - .each, .day - .each
 dd .month - .each, .event_delete - .each, .media - .each, .seek - .each, .code - .each
__?SECT?__
.others:
 mov rdx, rsi
 cmp ecx, A_OWN + 0x200
 jae .notes
 call stash_act
 jmp .out
.notes:
 call notes_act
 jmp .out
.tab:
 cmp esi, [tabs_n]
 jae .nothing
 lea rax, [tab_ids]
 mov eax, [rax + rsi * 4]
 mov [tab], eax
 mov qword [field_on], 0
 jmp .lay
.timer:
 call_ day_timer, rsi, 0
 jmp .lay
.focus:
 call focus_minutes
 imul ecx, eax, 60
 call_ day_timer, _, 1
 jmp .lay
.pause:
 call day_pause
 jmp .paint
.stop:
 call day_stop
 jmp .lay
.todo:
 call_ todo_done, rsi
 jmp .lay
.todo_delete:
 call_ todo_delete, rsi
 jmp .lay
.day:
 mov [day_shown], esi
 jmp .lay
.month:
 xor dword [month], 1
 jmp .lay
.event_delete:
 call_ own_delete, rsi
 jmp .lay
.media:
 call_ media_do, rsi
 jmp .paint
.seek:
 call media_slide
 jmp .paint
.let_go:
 call media_let_go
 jmp .paint
.entered:
 call_ day_submit, rsi
 jmp .out
.code:
 call code_copy
.nothing:
 xor eax, eax
 jmp .out
.lay:
 mov eax, LAY
 jmp .out
.paint:
 mov eax, PAINT
.out:
 leave_
endproc
 panel_ home, TP_MEDIA | TP_LISTS | TP_NOTES | TP_TIMER | TP_SETTINGS, I_PILL, 28.0, body

; Starts everything this panel and the pill show. For the thread of the window.
proc home_begin
 begin
 call media_begin
 call ics_begin
 call day_begin
 leave_
endproc
; The settings are others.
proc home_news
 begin
 call ics_look
 call_ changed, TP_BAR
 leave_
endproc

; --- the made-up day ---

global home_demo, home_notes_demo, month_demo, timer_demo, ics_demo_later, media_forget
proc home_demo
 extern notes_demo
 begin
 call stash_demo
 call notes_demo
 mov dword [todos_n], 0
 mov dword [owns_n], 0
 mov dword [day_shown], DEMO_DAY
 call media_demo
 lw rcx, "Send the invoice"
 call_ todo_add, _, DEMO_DAY, 0
 lw rcx, "Water the plants"
 call_ todo_add, _, DEMO_DAY, 0
 lw rcx, "Book train tickets"
 call_ todo_add, _, DEMO_DAY, 1
 lw rcx, "Call the bank"
 call_ own_add, _, DEMO_DAY, 17 * 60 + 30
 lea rax, [demo_events]
 mov [ics_events], rax
 leave_
endproc
; The whole month, and what there is to do
proc month_demo
 begin
 call home_demo
 mov dword [tab], T_TODO
 mov dword [month], 1
 leave_
endproc
proc home_notes_demo
 begin
 call home_demo
 mov dword [tab], T_NOTES
 leave_
endproc
; 18:32 left of a focus of 25 minutes
proc timer_demo
 begin
 call_ day_timer, 1500, 1
 mov rbx, [home_timer]
 mov dword [rbx + TIMER.paused], 1
 ld_ xmm0, 1112.0
 movsd [rbx + TIMER.left], xmm0
 extern now
 call now
 ld_ xmm1, 1111.9
 addsd xmm0, xmm1
 movsd [rbx + TIMER.ends], xmm0
 mov dword [rbx + TIMER.paused], 0
 leave_
endproc
; The first event only begins in twelve minutes.
proc ics_demo_later
 begin
 call date_now
 add rax, 720
 mov [demo_events + 8 + EVENT.start], rax
 leave_
endproc
proc media_forget
 extern track
 begin
 mov qword [track], 0
 leave_
endproc
section .data
align 8
%macro event_ 6              ; title, place, day after, minutes, how long, 1 for whole days
 dq %1, %2, (DEMO_DAY + %3) * 86400 + %4 * 60, (DEMO_DAY + %3) * 86400 + (%4 + %5) * 60, %6
%endmacro
demo_events: dq 4
 event_ .e1, .room, 0, 990, 45, 0
 event_ .e2, .none, 0, 1140, 90, 0
 event_ .e3, .none, 2, 600, 30, 0
 event_ .e4, .none, 4, 540, 60, 0
section .rdata
align 2
demo_events.e1: dw W("Design review"), 0
demo_events.e2: dw W("Dinner with Ola"), 0
demo_events.e3: dw W("Dentist"), 0
demo_events.e4: dw W("Release day"), 0
demo_events.room: dw W("Small room"), 0
demo_events.none: dw 0
