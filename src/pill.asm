; The island in the middle: it shows the one thing that matters most right now, and otherwise says hello. Also what it
; opens for a code from a message.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "home.inc"
%include "stash.inc"
extern room, f_text, f_icon, f_x, f_h, f_r, f_draws, island_w, percent, p_icon, p_arc, p_area, measure, spot
extern ui_mark, ui_picture, ui_plate, rgb, alpha, scratch, wcopy, wlen, wjoin, wint, wsame
extern media_track, media_colour, app_rec, home_timer, day_left, day_next, day_plan, date_now, date_countdown
extern sound_until, levels_now, levels_start, levels_stop, toast_now, panel_home, panel_shot, shot_id, shot_at, shot_item, photo_want, photo_cover
extern code_digits, code_from, code_copied, code_copy

; What it shows
S_IDLE equ 0
S_MEDIA equ 1
S_NEXT equ 2
S_AGENTS equ 3
S_TIMER equ 4
S_CODE equ 5
S_TOAST equ 6
S_SHOT equ 7
S_VOLUME equ 8

; The first words of a notification, see `toast_now`
struc SAID
.rec: resq 1
.app: resq 1
.title: resq 1
.body: resq 1
.data: resq 1
endstruc
MOST_SAID equ 200            ; letters

%macro gap_ 1
 mf [f_x], [f_x], add, %1
%endmacro

section .bss
alignb 8
global pill_agents
pill_agents: resq 1         ; how many, 1 when they wait, title, what it is doing; or 0. Nobody fills it yet.
toast_seen: resq 1
toast_at: resq 1
planned: resq 1             ; the end the clock was last set for
shown: resd 1               ; what was painted last
listening: resd 1
alignb 2
label: resw 3 * MOST_SAID + 8

section .text

; What is said in the pill → rax: SAID, or 0; r8: since when
proc saying
 begin
 mov rax, [toast_now]
 cmp rax, [toast_seen]
 je .known
 mov [toast_seen], rax
 inv GetTickCount64
 mov [toast_at], rax
.known:
 mov rax, [toast_seen]
 mov r8, [toast_at]
 leave_
endproc
; What the pill shows → eax. In the order of importance.
proc pill_mode
 begin
 inv GetTickCount64
 mov rsi, rax
 mov ebx, S_VOLUME
 cmp [sound_until], rsi
 ja .out
 call saying
 mov rsi, rax
 mov rdi, r8
 cmp qword [shot_id], 0
 je .toast
 call shot_item
 test rax, rax
 jz .toast
 mov ebx, S_SHOT
 test rsi, rsi
 jz .out
 cmp [shot_at], rdi
 ja .out
.toast:
 mov ebx, S_TOAST
 test rsi, rsi
 jnz .out
 mov ebx, S_CODE
 cmp qword [code_text], 0
 jne .out
 mov ebx, S_TIMER
 cmp qword [home_timer], 0
 jne .out
 mov ebx, S_MEDIA
 call media_track
 mov rdi, rax
 test rax, rax
 jz .next
 cmp dword [rax + TRACK.playing], 0
 jne .out
.next:
 mov ebx, S_NEXT
 call day_next
 test rax, rax
 jnz .out
 mov ebx, S_AGENTS
 cmp qword [pill_agents], 0
 jne .out
 mov ebx, S_MEDIA
 test rdi, rdi
 jnz .out
 xor ebx, ebx
.out:
 mov eax, ebx
 leave_
endproc
; Its height → xmm0
proc pill_height
 begin
 call pill_mode
 lf xmm0, 46.0
 cmp eax, S_TOAST
 jne .out
 lf xmm0, 62.0
.out:
 leave_
endproc
; What a click on it does → ecx: act, rdx: data, r8: what it is called; that stays until the next call
proc pill_act
 begin
 call pill_mode
 mov ebx, eax
 cmp ebx, S_TOAST
 je .toast
 cmp ebx, S_CODE
 je .code
 cmp ebx, S_SHOT
 je .shot
 lw r8, "Home"
 cmp ebx, S_MEDIA
 jne .home
 call media_track
 mov rbx, rax
 lea rsi, [label]
 call_ some, rsi, [rbx + TRACK.title]
 lw rdx, " – "
 call_ wcopy, rax
 call_ some, rax, [rbx + TRACK.artist]
 mov r8, rsi
.home:
 mov ecx, A_PANEL
 lea rdx, [panel_home]
 jmp .out
.shot:
 mov ecx, A_PANEL
 lea rdx, [panel_shot]
 lw r8, "Screenshot"
 jmp .out
.code:
 lea rsi, [label]
 lw rdx, "Copy: "
 call_ wcopy, rsi
 call_ some, rax, [code_text]
 mov r8, rsi
 mov ecx, H_CODE
 xor edx, edx
 jmp .out
.toast:
 call saying
 mov rbx, rax
 lea rsi, [label]
 call_ some, rsi, [rbx + SAID.app]
 mov dword [rax], ':' | ' ' << 16
 add rax, 4
 call_ some, rax, [rbx + SAID.title]
 mov dword [rax], '.' | ' ' << 16
 add rax, 4
 call_ some, rax, [rbx + SAID.body]
 mov r8, rsi
 mov ecx, N_OPEN
 mov rdx, [rbx + SAID.data]
.out:
 leave_
endproc
; Copies text rdx (or nothing, when it is 0) to rcx, no more than MOST_SAID letters → rax: the end
some:
 mov rax, rcx
 mov word [rax], 0
 test rdx, rdx
 jz .out
 mov ecx, MOST_SAID
.next:
 mov r8w, [rdx]
 mov [rax], r8w
 test r8w, r8w
 jz .out
 add rax, 2
 add rdx, 2
 dec ecx
 jnz .next
 mov word [rax], 0
.out:
 ret

; The volume has changed: the pill shows it for a moment.
proc pill_volume
 begin
 inv GetTickCount64
 add rax, 1500
 mov [sound_until], rax
 call_ changed, TP_BAR
 leave_
endproc
; Milliseconds until something in the pill is over → eax
proc pill_next
 begin
 inv GetTickCount64
 mov rcx, [sound_until]
 sub rcx, rax
 mov eax, 0x7FFFFFFF
 jbe .out                   ; long past
 cmp rcx, rax
 cmovb rax, rcx
.out:
 leave_
endproc
; When what goes by itself is over → rax: on the clock of GetTickCount64, 0 for never. The rest is told by those it belongs to.
ends:
 mov rax, [sound_until]
 ret
; The clock has rung → eax: what has changed, TP_ bits
proc pill_alarm
 begin
 call pill_mode
 xor ecx, ecx
 mov edx, TP_BAR
 cmp eax, [shown]
 cmovne ecx, edx
 mov eax, ecx
 leave_
endproc

; --- painting ---

; Two lines in the last part: rcx above, rdx below, whose colour is r8. A lone one stands in the middle.
proc two_lines
 local %$r, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov rdi, r8
 copy_ %$r, f_r
 cmp word [rsi], 0
 je .one
 ff [%$r + 4], 6.0
 ff [%$r + 12], 18.0
.one:
 text_ rbx, &%$r, 1300, 600, &c_text
 cmp word [rsi], 0
 je .out
 ff [%$r + 4], 23.0
 ff [%$r + 12], 16.0
 text_ rsi, &%$r, 1150, 400, rdi
.out:
 leave_
endproc
; Room for texts rcx (size edx) and r8 (size r9d), between xmm1 and xmm2 wide; as `room`
proc room_for_two
 local %$least
 local %$most
 local %$w
 begin
 mov rsi, r8
 mov edi, r9d
 movss [%$least], xmm1
 movss [%$most], xmm2
 call_ measure, _, _, 600
 movss [%$w], xmm0
 call_ measure, rsi, rdi, 400
 maxss xmm0, [%$w]
 roundss xmm0, xmm0, 2
 mfop xmm0, add, 2.0
 maxss xmm0, [%$least]
 minss xmm0, [%$most]
 call room
 leave_
endproc

; Lays out the pill in `f_x`, and paints it when `f_draws` is set. The place that can be clicked is added here, below the
; buttons that lie in it.
proc pill
 local %$r, 16
 local %$b, 128
 local %$v
 begin
 call pill_mode
 mov ebx, eax
 cmp dword [f_draws], 0
 je .show
 mov [shown], ebx
 call pill_act
 ff [%$r], 0.0
 ff [%$r + 4], 0.0
 mov eax, [island_w + I_PILL * 4]
 mov [%$r + 8], eax
 mov eax, [f_h]
 mov [%$r + 12], eax
 mf [%$v], [f_h], mul, 0.5, min, 24.0
 mov r9, r8
 mov r8, rdx
 mov edx, ecx
 call_ spot, &%$r, _, _, _, dword [%$v]
 cmp dword [demo_on], 0
 jne .show
 call_ listen, rbx
 call ends
 cmp rax, [planned]
 je .show
 mov [planned], rax
 call day_plan
.show:
 lea rax, [.each]
 movsxd rdx, dword [rax + rbx * 4]
 add rax, rdx
 jmp rax
[section .rdata]
align 4
.each: dd .idle - .each, .media - .each, .next - .each, .agents - .each, .timer - .each, .code - .each, .toast - .each, .shot - .each, .volume - .each
.glyphs: dw 0xE992, 0xE993, 0xE994, 0xE995
__?SECT?__

.idle:
 gap_ 18.0
 lf xmm0, 8.0
 call room
 jz .dotted
 middle f_r, 7.0, 7.0, %$r
 fill_ &%$r, 3.5, &c_accent
.dotted:
 gap_ 9.0
 call greeting
 call_ f_text, rax, 1350, 600, &c_text, 0
 gap_ 20.0
 jmp .out

.code:
 gap_ 18.0
 call_ f_icon, 0xE8D7, 1400, &c_dim
 gap_ 9.0
 call_ f_text, [code_text], 1600, 600, &c_text, 0
 gap_ 10.0
 mov ecx, 0xE8C8
 lea r8, [c_dim]
 cmp dword [code_copied], 0
 je .copy
 mov ecx, 0xE73E
 lea r8, [c_good]
.copy:
 call_ f_icon, _, 1400
 gap_ 18.0
 jmp .out

.volume:
 gap_ 16.0
 mov dword [%$v], 0
 mov ecx, 0xE74F
 cmp dword [s_muted], 0
 jne .volume_icon
 mov eax, [s_volume]
 mov [%$v], eax
 mf xmm0, [s_volume], mul, 100.0
 cvttss2si eax, xmm0
 xor edx, edx
%assign i 0
%rep 3
%if i == 0
 cmp eax, 1
%elif i == 1
 cmp eax, 34
%else
 cmp eax, 67
%endif
 cmc
 adc edx, 0
%assign i i + 1
%endrep
 lea rcx, [.glyphs]
 movzx ecx, word [rcx + rdx * 2]
.volume_icon:
 call_ f_icon, _, 1600, &c_text
 gap_ 12.0
 lf xmm0, 130.0
 call room
 jz .metered
 middle f_r, 130.0, 6.0, %$r
 movss xmm1, [%$v]
 call_ ui_meter, &%$r, _, &c_accent
.metered:
 gap_ 12.0
 movss xmm0, [%$v]
 call percent
 lw rdx, "100%"
 call_ f_text, rax, 1300, 600, &c_text, rdx
 gap_ 16.0
 jmp .out

.next:
 call day_next
 mov rsi, rax
 gap_ 16.0
 call_ f_icon, 0xE787, 1500, &c_accent
 gap_ 10.0
 call_ measure, [rsi + EVENT.title], 1300, 600
 mfop xmm0, min, 210.0
 roundss xmm0, xmm0, 2
 mfop xmm0, add, 1.0
 call room
 jz .titled
 text_ [rsi + EVENT.title], &f_r, 1300, 600, &c_text
.titled:
 gap_ 8.0
 call date_now
 mov rcx, [rsi + EVENT.start]
 sub rcx, rax
 lea eax, [rcx + 59]
 cdq
 mov ecx, 60
 idiv ecx
 lw rcx, "now"
 test eax, eax
 jle .when
 mov esi, eax
 lw rdx, "in "
 call_ wcopy, &%$b
 call_ wint, rax, rsi
 lw rdx, " min"
 call_ wcopy, rax
 lea rcx, [%$b]
.when:
 call_ f_text, _, 1250, 400, &c_dim, 0
 gap_ 18.0
 jmp .out

.timer:
 mov rsi, [home_timer]
 gap_ 10.0
 lf xmm0, 28.0
 call room
 jz .dialled
 lf xmm1, 12.0
 lf xmm2, 3.0
 call_ home_dial, &f_r
 mov ecx, 0xF272
 mov eax, 0xE916
 cmp dword [rsi + TIMER.focus], 0
 cmove ecx, eax
 call_ p_icon, _, &f_r, 1100, &c_dim
.dialled:
 gap_ 10.0
 call_ date_countdown, &%$b + 64, dword [rsi + TIMER.total]
 call seconds_left
 call_ date_countdown, &%$b, rax
 call_ f_text, &%$b, 1500, 600, &c_text, &%$b + 64
 gap_ 8.0
 lw rcx, "Paused"
 cmp dword [rsi + TIMER.paused], 0
 jne .named
 lw rcx, "Focus"
 cmp dword [rsi + TIMER.focus], 0
 jne .named
 lw rcx, "Timer"
.named:
 call_ f_text, _, 1250, 400, &c_dim, 0
 gap_ 10.0
 lf xmm0, 30.0
 call room
 jz .held
 middle f_r, 30.0, 30.0, %$r
 call_ pause_button, &%$r
.held:
 gap_ 8.0
 jmp .out

.media:
 call media_track
 mov rsi, rax
 gap_ 8.0
 lf xmm0, 30.0
 call room
 jz .covered
 middle f_r, 30.0, 30.0, %$r
 lf xmm2, 9.0
 call_ track_picture, rsi, &%$r
.covered:
 gap_ 10.0
 lf xmm1, 60.0
 lf xmm2, 210.0
 call_ room_for_two, [rsi + TRACK.title], 1300, [rsi + TRACK.artist], 1150
 cmp dword [f_draws], 0
 je .sung
 call_ two_lines, [rsi + TRACK.title], [rsi + TRACK.artist], &c_dim
.sung:
 gap_ 14.0
 lf xmm0, 26.0
 call room
 jz .waved
 call wave
.waved:
 gap_ 16.0
 jmp .out

.agents:
 mov rsi, [pill_agents]
 gap_ 11.0
 lf xmm0, 26.0
 call room
 jz .worker
 call_ p_icon, 0xE943, &f_r, 1600, &c_dim
.worker:
 gap_ 10.0
 lea r12, [c_dim]
 lea r13, [c_text]
 lw rdx, " agents at work"
 cmp qword [rsi + 8], 0
 je .busy
 lea r12, [c_warn]
 lea r13, [c_warn]
 lw rdx, " agents wait for you"
.busy:
 mov rdi, [rsi + 16]
 cmp qword [rsi], 1
 je .agent
 mov rdi, rdx
 call_ wint, &%$b, [rsi]
 call_ wcopy, rax, rdi
 lea rdi, [%$b]
.agent:
 lf xmm1, 60.0
 lf xmm2, 230.0
 call_ room_for_two, rdi, 1300, rdi, 100
 cmp dword [f_draws], 0
 je .worked
 cmp qword [rsi], 1
 je .doing
 text_ rdi, &f_r, 1300, 600, r13
 jmp .worked
.doing:
 call_ two_lines, rdi, [rsi + 24], r12
.worked:
 gap_ 18.0
 jmp .out

.shot:
 call shot_item
 mov rsi, rax
 gap_ 6.0
 cvtsi2ss xmm0, dword [rsi + ITEM.w]
 mov ecx, 1
 mov eax, [rsi + ITEM.h]
 cmp eax, ecx
 cmovl eax, ecx
 cvtsi2ss xmm1, eax
 mfop xmm0, mul, 34.0
 divss xmm0, xmm1
 mfop xmm0, max, 34.0
 mfop xmm0, min, 64.0
 roundss xmm0, xmm0, 0
 call room
 jz .taken
 middle f_r, [f_r + 8], 34.0, %$r
 call_ photo_want, &rsi + ITEM.big
 test rax, rax
 jz .awaited
 lf xmm2, 10.0
 call_ photo_cover, rax, &%$r
 extern p_stroke
 lf xmm1, 10.0
 lf xmm2, 1.0
 call_ p_stroke, &%$r, _, _, &c_line
 jmp .taken
.awaited:
 fill_ &%$r, 10.0, &c_track ; its place, until it is there
.taken:
 gap_ 11.0
 lw rsi, "Screenshot"
 lw rdi, "Drag it anywhere"
 lf xmm1, 0.0
 lf xmm2, 400.0
 call_ room_for_two, rsi, 1300, rdi, 1150
 cmp dword [f_draws], 0
 je .offered
 call_ two_lines, rsi, rdi, &c_dim
.offered:
 gap_ 20.0
 jmp .out

.toast:
 call saying
 mov rsi, rax
 gap_ 16.0
 lf xmm0, 32.0
 call room
 jz .sender
 call_ sender, rsi
.sender:
 gap_ 13.0
 ; Everything on one line
 call_ scratch, 2 * (3 * MOST_SAID + 8)
 mov r13, rax
 mov rdi, rax
 mov rbx, [rsi + SAID.body]
 mov ecx, MOST_SAID
 test rbx, rbx
 jz .read
.letter:
 movzx eax, word [rbx]
 add rbx, 2
 test eax, eax
 jz .read
 cmp eax, 13
 je .letter
 cmp eax, 10
 jne .plain
 mov dword [rdi], ' ' | 0xB7 << 16
 add rdi, 4
 mov eax, ' '
.plain:
 stosw
 dec ecx
 jnz .letter
.read:
 mov word [rdi], 0
 cmp word [r13], 0
 jne .body
 mov r13, [rsi + SAID.app]
.body:
 mov rdi, [rsi + SAID.title]
 test rdi, rdi
 jz .nameless
 cmp word [rdi], 0
 jne .title
.nameless:
 mov rdi, [rsi + SAID.app]
.title:
 lf xmm1, 152.0
 lf xmm2, 332.0
 call_ room_for_two, rdi, 1350, r13, 1250
 cmp dword [f_draws], 0
 je .said
 copy_ %$r, f_r
 ff [%$r + 4], 11.0
 ff [%$r + 12], 20.0
 text_ rdi, &%$r, 1350, 600, &c_text
 ff [%$r + 4], 31.0
 ff [%$r + 12], 18.0
 text_ r13, &%$r, 1250, 400, &c_dim
.said:
 gap_ 8.0
 lf xmm0, 30.0
 call room
 jz .dismissed
 middle f_r, 28.0, 28.0, %$r
 lw rax, "Dismiss"
 call_ ui_icon_button, &%$r, 0xE711, N_DISMISS, [rsi + SAID.data], rax
.dismissed:
 gap_ 12.0
.out:
 leave_
endproc
; Listens to the sound only while its wave can be seen. ecx: what the pill shows
proc listen
 begin
 xor ebx, ebx
 cmp ecx, S_MEDIA
 jne .known
 call media_track
 test rax, rax
 jz .known
 mov ebx, [rax + TRACK.playing]
.known:
 cmp ebx, [listening]
 je .out
 mov [listening], ebx
 test ebx, ebx
 jz .stop
 call levels_start
 jmp .out
.stop:
 call levels_stop
.out:
 leave_
endproc
; Five bars that follow the sound, in the last part
proc wave
 local %$r, 16
 local %$b, 16
 begin
 call media_colour
 mov rdi, rax
 middle f_r, 26.0, 20.0, %$r
 lea rsi, [levels_now]
 cmp dword [demo_on], 0
 je .live
 lea rsi, [.still]
.live:
 xor ebx, ebx
.bar:
 cvtsi2ss xmm0, ebx
 mfop xmm0, mul, 5.6
 addss xmm0, [%$r]
 movss [%$b], xmm0
 ff [%$b + 8], 3.4
 mf [%$b + 12], [rsi + rbx * 4], min, 1.0, mul, 20.0, max, 3.4
 mf xmm1, [%$b + 12], mul, 0.5
 mf xmm0, [%$r + 12], mul, 0.5, add, [%$r + 4]
 subss xmm0, xmm1
 movss [%$b + 4], xmm0
 fill_ &%$b, 1.7, rdi
 inc ebx
 cmp ebx, 5
 jb .bar
 leave_
[section .rdata]
align 4
.still: dd 0.45, 0.8, 1.0, 0.6, 0.3
__?SECT?__
endproc
; The colour that text rcx names (`#7aa2f7`) → eax, -1 when it is none
hex_colour:
 mov eax, -1
 test rcx, rcx
 jz .out
 cmp word [rcx], '#'
 jne .out
 xor r8d, r8d
 mov r9d, 6
.next:
 add rcx, 2
 movzx edx, word [rcx]
 cmp edx, '0'
 jb .out
 cmp edx, '9'
 jbe .digit
 or edx, 32
 cmp edx, 'a'
 jb .out
 cmp edx, 'f'
 ja .out
 sub edx, 'a' - '0' - 10
.digit:
 sub edx, '0'
 shl r8d, 4
 add r8d, edx
 dec r9d
 jnz .next
 cmp word [rcx + 2], 0
 cmove eax, r8d
.out:
 ret
; Who said SAID rcx, in the last part
proc sender
 local %$r, 16
 begin
 mov rbx, rcx
 mov rsi, [rbx + SAID.rec]
 test rsi, rsi
 jz .words
 middle f_r, 34.0, 34.0, %$r
 call_ ui_picture, rsi, &%$r
 jmp .out
.words:
 mov rcx, [rbx + SAID.body]
 call hex_colour
 cmp eax, -1
 je .mark
 call_ rgb, rax
 mov rsi, rax
 middle f_r, 30.0, 30.0, %$r
 fill_ &%$r, 9.0, rsi
 jmp .out
.mark:
 lw rcx, "Smooth"
 call_ wsame, _, [rbx + SAID.app]
 test eax, eax
 jz .bell
 middle f_r, 26.0, 26.0, %$r
 call_ ui_mark, &%$r
 jmp .out
.bell:
 call_ p_icon, 0xEA8F, &f_r, 2000, &c_dim
.out:
 leave_
endproc

; --- shared with the panel ---

; `Good evening, Ada` → rax
proc greeting
 begin
 lw rsi, "Good night"
 mov eax, [s_hour]
 cmp eax, 5
 jb .hello
 lw rsi, "Good morning"
 cmp eax, 12
 jb .hello
 lw rsi, "Good afternoon"
 cmp eax, 18
 jb .hello
 lw rsi, "Good evening"
 cmp eax, 23
 jb .hello
 lw rsi, "Good night"
.hello:
 mov rdi, [greeting_name]
 cmp word [rdi], 0
 mov rax, rsi
 je .out
 lw rdx, ", "
 mov rcx, rsi
 call wjoin
 mov rcx, rax
 mov rdx, rdi
 call wjoin
.out:
 leave_
endproc

; Whole seconds left on the timer, a begun one counts → eax
proc seconds_left
 begin
 call day_left
 roundsd xmm0, xmm0, 2
 cvttsd2si eax, xmm0
 leave_
endproc
; How much of the timer is left, as a ring in the middle of rectangle rcx: radius xmm1, width xmm2
proc home_dial
 local %$c, 16
 local %$w
 local %$v
 begin
 movss [%$c + 8], xmm1
 movss [%$w], xmm2
 mf [%$c], [rcx + 8], mul, 0.5, add, [rcx]
 mf [%$c + 4], [rcx + 12], mul, 0.5, add, [rcx + 4]
 movss xmm1, [%$w]
 lf xmm2, 1.0
 call_ p_arc, &%$c, _, _, &c_track
 call day_left
 mov rax, [home_timer]
 cvtsd2ss xmm0, xmm0
 cvtsi2ss xmm1, dword [rax + TIMER.total]
 divss xmm0, xmm1
 mfop xmm0, min, 1.0
 movss [%$v], xmm0
 movss xmm1, [%$w]
 movss xmm2, [%$v]
 call_ p_arc, &%$c, _, _, &c_accent
 leave_
endproc
; The button in rectangle rcx that holds the timer or lets it go on
proc pause_button
 begin
 mov rbx, rcx
 mov rax, [home_timer]
 mov edx, 0xF8AE
 lw rcx, "Pause"
 cmp dword [rax + TIMER.paused], 0
 je .running
 mov edx, 0xF5B0
 lw rcx, "Resume"
.running:
 mov rax, rcx
 call_ ui_icon_button, rbx, _, H_PAUSE, 0, rax
 leave_
endproc
; The cover of TRACK rcx in rectangle rdx, corners xmm2, or the app that plays it
proc track_picture
 begin
 mov rbx, rdx
 mov rax, [rcx + TRACK.cover]
 test rax, rax
 jz .app
 call_ photo_cover, [rax + COVER.pic], rbx
 jmp .out
.app:
 mov rcx, [rcx + TRACK.app]
 call app_rec
 test rax, rax
 jz .out
 call_ ui_picture, rax, rbx
.out:
 leave_
endproc

; --- the panel for a code ---

nothing_ code_open
nothing_ code_close
proc code_size
 begin
 ff [rcx], 400.0
 ff [rcx + 4], 196.0
 leave_
endproc
proc code_draw
 local %$a, 16
 local %$h, 16
 local %$r, 16
 local %$w
 local %$x
 local %$half
 local %$one
 begin
 cmp qword [code_digits], 0
 je .out
 inset_ p_area, 22.0, 20.0, %$a
 cut top, %$a, 22.0, %$h
 cut right, %$h, 24.0, %$r
 lw rax, "Close"
 call_ ui_icon_button, &%$r, 0xE711, A_CLOSE, 0, rax
 cut left, %$h, 18.0, %$r
 call_ p_icon, 0xE8D7, &%$r, 1400, &c_dim
 cut left, %$h, 8.0, _
 lw rcx, "Code from "
 call_ wjoin, _, [code_from]
 text_ rax, &%$h, 1300, 400, &c_dim
 cut top, %$a, 16.0, _
 cut top, %$a, 60.0, %$h
 mov rbx, [code_digits]
 call_ wlen, rbx
 test eax, eax
 jz .button
 mov esi, eax
 mov ecx, eax
 shr ecx, 1
 cmp eax, 5
 cmovb ecx, eax
 mov [%$half], ecx
 cvtsi2ss xmm2, esi
 mf xmm0, [%$h + 8], sub, 16.0
 divss xmm0, xmm2
 mfop xmm0, sub, 6.0
 mfop xmm0, min, 48.0
 movss [%$w], xmm0
 addss xmm0, [.gap]
 mulss xmm0, xmm2
 subss xmm0, [.gap]
 cmp ecx, esi
 jae .total
 mfop xmm0, add, 8.0
.total:
 mfop xmm0, mul, 0.5
 mf xmm1, [%$h + 8], mul, 0.5, add, [%$h]
 subss xmm1, xmm0
 movss [%$x], xmm1
 xor edi, edi
 lea r12, [c_card]
 lea r13, [c_text]
 cmp dword [code_copied], 0
 je .digit
 lf xmm1, 0.22
 call_ alpha, &c_good
 mov r12, rax
 lea r13, [c_good]
.digit:
 rect_ %$r, [%$x], [%$h + 4], [%$w], [%$h + 12]
 lf xmm1, 14.0
 call_ ui_plate, &%$r, _, r12
 movzx eax, word [rbx + rdi * 2]
 mov [%$one], eax
 text_ &%$one, &%$r, 2800, 600 | CENTER, r13
 mf xmm0, [%$x], add, [%$w], add, 6.0
 inc edi
 cmp edi, [%$half]
 jne .on
 mfop xmm0, add, 8.0
.on:
 movss [%$x], xmm0
 cmp edi, esi
 jb .digit
.button:
 cut bottom, %$a, 38.0, %$r
 cmp dword [code_copied], 0
 jne .copied
 lw rdx, "Copy"
 call_ ui_press, &%$r, _, H_CODE, 0, 1, 0xE8C8
 jmp .out
.copied:
 lw rdx, "Copied"
 call_ ui_press, &%$r, _, H_CODE, 0, 0, 0xE73E
.out:
 leave_
[section .rdata]
align 4
.gap: dd 6.0
__?SECT?__
endproc
proc pick_code
 begin
 xor eax, eax
 cmp ecx, H_CODE
 jne .out
 call code_copy
 mov eax, PAINT
.out:
 leave_
endproc
%define code_act pick_code
 panel_ code, TP_NOTES, I_PILL, 28.0
%undef code_act

; --- for the pictures: the pill alone, as a panel ---

nothing_ pill_open
nothing_ pill_close
nothing_ pill_none
proc alone_size
 begin
 mov rbx, rcx
 mov dword [f_draws], 0
 mov dword [f_x], 0
 call pill_height
 movss [f_h], xmm0
 movss [rbx + 4], xmm0
 mfop xmm0, mul, 0.5
 mfop xmm0, min, 24.0
 movss [panel_pill + PANEL.round], xmm0
 call pill
 movss xmm0, [f_x]
 roundss xmm0, xmm0, 2
 movss [rbx], xmm0
 leave_
endproc
proc alone_draw
 begin
 mov dword [f_draws], 1
 mov dword [f_x], 0
 mov eax, [p_area + 12]
 mov [f_h], eax
 call pill
 leave_
endproc
section .data
align 8
global panel_pill
panel_pill: dq alone_size, alone_draw, 0, pill_none, pill_open, pill_close
 dd 0, I_PILL, 23.0, 0
section .text
; The made-up code
proc code_demo
 begin
 lw rcx, "482913"
 mov [code_digits], rcx
 lw rcx, "Messages"
 mov [code_from], rcx
 lw rcx, "482 913"
 mov [code_text], rcx
 leave_
endproc
extern home_demo, media_forget, timer_demo, ics_demo_later
%macro demo_ 1
proc pill_demo_%1
 begin
 call home_demo
 mov qword [code_text], 0
%ifnidn %1, music
 call media_forget
%endif
%endmacro
 demo_ idle
 leave_
endproc
 demo_ music
 leave_
endproc
 demo_ volume
 mov qword [sound_until], -1
 leave_
endproc
 demo_ timer
 call timer_demo
 leave_
endproc
 demo_ next
 call ics_demo_later
 leave_
endproc
 demo_ agents
 lea rax, [.two]
 mov [pill_agents], rax
 leave_
[section .rdata]
align 8
.two: dq 2, 0, 0, 0
__?SECT?__
endproc
 demo_ code
 call code_demo
 leave_
endproc
 demo_ toast
 mov rax, [apps]
 add rax, 5 * REC_size      ; Edge
 mov [.note + SAID.rec], rax
 lea rax, [.note]
 mov [toast_now], rax
 leave_
[section .data]
align 8
.note: dq 0, .app, .title, .body, 1
__?SECT?__
[section .rdata]
align 2
.app: dw W("Mail"), 0
.title: dw W("Olek Kowal"), 0
.body: dw W("Are we still on for tomorrow? I can bring the prints."), 0
__?SECT?__
endproc
extern shot_demo
 demo_ shot
 call shot_demo
 leave_
endproc
