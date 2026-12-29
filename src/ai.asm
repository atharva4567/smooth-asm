; The panel of the AI limits, and their island. Where the numbers come from is in limits.asm.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "feeds.inc"
extern p_area, p_arc, p_text, alpha, measure, room, percent, load_color, f_text, f_icon, f_x, f_r, f_h, ui_pool, ui_gem, ui_letter, ui_picture
extern alloc, scratch, wlen, wcopy, wsame, wstarts, wjoin, wint, feeds_utc, feeds_span, limits_now, limits_seats, limits_main, limits_used
extern limits_gone, limits_runs_out, limits_shown, limits_count_used, limits_set, limits_name, limits_plan, limits_add, limits_open, limits_look
extern limits_event, panel_settings, settings_page

PAGE_AI equ 7               ; of the settings
PAD equ 18
HEAD equ 30
LIMIT_H equ 44
LINE_H equ 20

section .bss
alignb 8
to_ai: resb PANEL_size
ai_tip: resw 512            ; what the island says in words; it is read later than it is painted

section .rdata
wide detail_key, W("ai.detail")

panel_ ai, TP_FEEDS | TP_SETTINGS, ABOVE, 24.0, ai_body
nothing_ ai_act

; The settings, but at the page of the accounts. Called by `limits_begin`
proc ai_begin
 begin
 lea rsi, [panel_settings]
 lea rdi, [to_ai]
 mov ecx, PANEL_size / 8
 rep movsq
 lea rax, [ai_page_open]
 mov [to_ai + PANEL.open], rax
 leave_
endproc
ai_page_open:
 mov dword [settings_page], PAGE_AI
 jmp [panel_settings + PANEL.open]
proc ai_open
 begin
 mov dword [limits_open], 1
 mov dword [limits_look], 1
 inv SetEvent, [limits_event]
 leave_
endproc
ai_close:
 mov dword [limits_open], 0
 ret

; The accounts of the panel, or with ecx 1 those of the bar → rdx: the addresses of their PLANs, eax: how many
proc ai_plans
 local %$seats, 4 * MOST_PLANS
 local %$list
 begin
 mov r12d, ecx
 call_ scratch, 8 * MOST_PLANS
 mov [%$list], rax
 xor edi, edi
 mov rbx, [limits_now]
 test rbx, rbx
 jz .out
 call_ limits_seats, rbx, &%$seats
 xor esi, esi
.next:
 cmp esi, [rbx + PLANS.n]
 jae .out
 lea rax, [%$seats]
 mov eax, [rax + rsi * 4]
 imul ecx, esi, PLAN_size
 lea rcx, [rbx + rcx + PLANS.items]
 inc esi
 test r12d, r12d
 jz .panel
 cmp eax, SEAT_BAR
 jne .next
 cmp dword [rcx + PLAN.n], 0
 je .next
.panel:
 cmp eax, SEAT_HIDDEN
 je .next
 mov rax, [%$list]
 mov [rax + rdi * 8], rcx
 inc edi
 jmp .next
.out:
 mov eax, edi
 mov rdx, [%$list]
 leave_
endproc
; The worst that is about to happen to PLAN rcx at rdx → rax: words, or 0
proc ai_trouble
 local %$soon
 local %$what
 begin
 mov rbx, rdx
 mov edi, [rcx + PLAN.n]
 lea rsi, [rcx + PLAN.limits]
 mov rax, 0x7fffffffffffffff
 mov [%$soon], rax
 mov qword [%$what], 0
.next:
 test edi, edi
 jz .done
 lf xmm0, 99.5
 comiss xmm0, [rsi + LIMIT.used]
 jbe .on                    ; it is too late for that one
 mov rcx, rsi
 mov rdx, rbx
 call limits_runs_out
 test rax, rax
 js .on
 cmp rax, [%$soon]
 jge .on
 mov [%$soon], rax
 mov [%$what], rsi
.on:
 add rsi, LIMIT_size
 dec edi
 jmp .next
.done:
 xor eax, eax
 cmp qword [%$what], 0
 je .out
 call_ limits_name, [%$what]
 lw rdx, ": at this pace runs out in "
 call_ wjoin, rax
 mov rsi, rax
 call_ feeds_span, [%$soon]
 call_ wjoin, rsi, rax
.out:
 leave_
endproc
; How high the card of PLAN rcx is at rdx, with the gap below it → eax
proc ai_height
 begin
 mov rbx, rcx
 call ai_trouble
 imul ecx, [rbx + PLAN.n], LIMIT_H
 lea ecx, [rcx + 26 + HEAD + 10]
 lea edx, [rcx + LINE_H]
 test rax, rax
 cmovnz ecx, edx
 lea edx, [rcx + LINE_H]
 cmp dword [rbx + PLAN.spare], 0
 cmovne ecx, edx
 mov eax, ecx
 leave_
endproc
; All of them → eax, 0 when there are none
proc ai_heights
 begin
 xor ecx, ecx
 call ai_plans
 mov esi, eax
 mov rbx, rdx
 call feeds_utc
 mov r12, rax
 xor edi, edi
.next:
 test esi, esi
 jz .out
 call_ ai_height, [rbx], r12
 add edi, eax
 add rbx, 8
 dec esi
 jmp .next
.out:
 mov eax, edi
 leave_
endproc

proc ai_size
 local %$most
 begin
 mov rbx, rcx
 mf [%$most], xmm1, sub, 90.0
 call ai_heights
 mov ecx, 220
 test eax, eax
 cmovz eax, ecx
 add eax, PAD * 2 + 34 - 10
 cvtsi2ss xmm0, eax
 minss xmm0, [%$most]
 mfop xmm0, min, 620.0
 movss [rbx + 4], xmm0
 ff [rbx], 404.0
 leave_
endproc
proc ai_draw
 local %$a, 16
 local %$r, 16
 local %$w
 begin
 inset_ p_area, 18.0, 18.0, %$a
 lw rbx, "AI limits"
 call_ measure, rbx, 1500, 600
 mfop xmm0, add, 9.0
 movss [%$w], xmm0
 mf [%$r], [%$a], add, [%$w]
 mf [%$r + 4], [%$a + 4], add, 1.0
 mf [%$r + 8], [%$a + 8], sub, [%$w], sub, 30.0
 ff [%$r + 12], 24.0
 call limits_count_used
 lw rcx, "what is left"
 lw rdx, "what is used"
 test eax, eax
 cmovnz rcx, rdx
 text_ rcx, &%$r, 1250, 400, &c_faint
 mf [%$r], [%$a], add, [%$a + 8], sub, 26.0
 mf [%$r + 4], [%$a + 4], sub, 3.0
 ff [%$r + 8], 30.0
 ff [%$r + 12], 30.0
 call_ ui_title, &%$a, rbx, 0
 lw rax, "Settings"
 call_ ui_icon_button, &%$r, 0xE713, A_PANEL, &to_ai, rax
 cut top, %$a, 4.0, _
 call ai_heights
 test eax, eax
 jz .empty
 cvtsi2ss xmm0, eax
 movss [body_h], xmm0
 copy_ body_r, %$a
 jmp .out
.empty:
 cut bottom, %$a, 36.0, %$r
 lw r8, "No numbers yet"
 lw r9, "Choose where they should come from"
 call_ ui_empty, &%$a, 0xE945
 lw rdx, "Choose sources"
 call_ ui_press, &%$r, _, A_PANEL, &to_ai, 0, 0
.out:
 leave_
endproc
proc ai_body
 local %$a, 16
 local %$r, 16
 local %$h
 begin
 copy_ %$a, p_area
 call feeds_utc
 mov r12, rax
 xor ecx, ecx
 call ai_plans
 mov esi, eax
 mov rbx, rdx
.next:
 test esi, esi
 jz .out
 call_ ai_height, [rbx], r12
 cvtsi2ss xmm0, eax
 movss [%$h], xmm0
 cut top, %$a, [%$h], %$r
 mf [%$r + 12], [%$r + 12], sub, 10.0
 call_ ai_card, [rbx], &%$r, r12
 add rbx, 8
 dec esi
 jmp .next
.out:
 leave_
endproc

; The program of service rcx lends its icon, if it is here → rax: a REC, or 0
proc ai_program
 begin
 mov rsi, rcx
 mov rbx, [apps]
 mov edi, [apps_n]
.same:
 test edi, edi
 jz .starts
 inv lstrcmpiW, [rbx + REC.name], rsi
 test eax, eax
 jz .there
 add rbx, REC_size
 dec edi
 jmp .same
.starts:
 mov rbx, [apps]
 mov edi, [apps_n]
.start:
 test edi, edi
 jz .none
 call_ wstarts, [rbx + REC.name], rsi
 test eax, eax
 jnz .there
 add rbx, REC_size
 dec edi
 jmp .start
.none:
 xor ebx, ebx
.there:
 mov rax, rbx
 leave_
endproc
; PLAN rcx in rectangle rdx at r8
proc ai_card
 local %$q, 16
 local %$h, 16
 local %$i, 16
 local %$w
 local %$now
 local %$old
 begin
 mov rbx, rcx
 mov [%$now], r8
 mov rsi, rdx
 call_ ui_card, rsi
 inset_ rsi, 15.0, 13.0, %$q
 cut top, %$q, 30.0, %$h
 mf [%$h + 4], [%$h + 4], add, 1.0
 ff [%$h + 12], 22.0
 cut left, %$h, 22.0, %$i
 call_ ai_program, &rbx + PLAN.maker
 test rax, rax
 jz .letter
 call_ ui_picture, rax, &%$i
 jmp .pictured
.letter:
 call_ ui_letter, &rbx + PLAN.maker, &%$i
.pictured:
 cut left, %$h, 9.0, _
 mov rcx, [%$now]
 sub rcx, [rbx + PLAN.seen]
 cmp rcx, 1800
 jle .fresh
 call feeds_span
 lw rcx, "Last seen "
 call_ wjoin, _, rax
 mov [%$old], rax
 call_ measure, rax, 1150, 400
 mfop xmm0, add, 4.0
 movss [%$w], xmm0
 cut right, %$h, [%$w], %$i
 text_ [%$old], &%$i, 1150, 400 | RIGHT, &c_faint
.fresh:
 call_ measure, &rbx + PLAN.name, 1400, 600
 minss xmm0, [%$h + 8]
 mfop xmm0, add, 7.0
 movss [%$w], xmm0
 cut left, %$h, [%$w], %$i
 text_ &rbx + PLAN.name, &%$i, 1400, 600, &c_text
 call_ wsame, &rbx + PLAN.name, &rbx + PLAN.maker
 test eax, eax
 jnz .limits
 text_ &rbx + PLAN.maker, &%$h, 1200, 400, &c_faint
.limits:
 lea rsi, [rbx + PLAN.limits]
 mov edi, [rbx + PLAN.n]
.limit:
 test edi, edi
 jz .trouble
 cut top, %$q, 44.0, %$i
 call_ ai_limit, rsi, &%$i, [%$now]
 add rsi, LIMIT_size
 dec edi
 jmp .limit
.trouble:
 call_ ai_trouble, rbx, [%$now]
 test rax, rax
 jz .spare
 mov rsi, rax
 cut top, %$q, 20.0, %$i
 text_ rsi, &%$i, 1200, 400, &c_warn
.spare:
 mov esi, [rbx + PLAN.spare]
 test esi, esi
 jz .out
 cut top, %$q, 20.0, %$i
 call_ scratch, 32
 mov rdi, rax
 call_ wint, rax, rsi
 lw rdx, " reset left to use"
 lw rcx, " resets left to use"
 cmp esi, 1
 cmovne rdx, rcx
 call_ wjoin, rdi
 text_ rax, &%$i, 1200, 400, &c_dim
.out:
 leave_
endproc
; One limit: its name, when it starts again, how much of it is left or used. LIMIT rcx in rectangle rdx at r8
proc ai_limit
 local %$l, 16
 local %$t, 16
 local %$r, 16
 local %$v
 local %$shown
 local %$w
 begin
 mov rbx, rcx
 mov rsi, r8
 copy_ %$l, rdx
 mov rdx, rsi
 call limits_used
 mfop xmm0, div, 100.0
 movss [%$v], xmm0
 call limits_shown
 movss [%$shown], xmm0
 cut top, %$l, 20.0, %$t
 cut right, %$t, 42.0, %$r
 lea rdi, [c_text]
 lf xmm1, 0.8
 movss xmm0, [%$v]
 comiss xmm0, xmm1
 jbe .plain
 call load_color
 mov rdi, rax
.plain:
 movss xmm0, [%$shown]
 call percent
 text_ rax, &%$r, 1300, 600 | RIGHT, rdi
 mov rcx, [rbx + LIMIT.resets]
 test rcx, rcx
 jz .name
 lw r12, "just reset"
 sub rcx, rsi
 jle .when
 call feeds_span
 lw rcx, "resets in "
 call_ wjoin, _, rax
 mov r12, rax
.when:
 call_ measure, r12, 1200, 400
 mfop xmm0, add, 6.0
 movss [%$w], xmm0
 cut right, %$t, [%$w], %$r
 text_ r12, &%$r, 1200, 400 | RIGHT, &c_faint
.name:
 call_ limits_name, rbx
 text_ rax, &%$t, 1300, 400, &c_dim

 mf [%$l + 4], [%$l + 4], add, 5.0
 ff [%$l + 12], 7.0
 movss xmm0, [%$v]
 call ai_track
 lf xmm1, 3.5
 call_ ui_pool, &%$l, _, rax
 xorps xmm0, xmm0
 comiss xmm0, [%$shown]
 jae .pace
 copy_ %$r, %$l
 mf [%$r + 8], [%$shown], min, 1.0, mul, [%$l + 8], max, 7.0
 movss xmm0, [%$v]
 call load_color
 lf xmm1, 3.5
 call_ ui_gem, &%$r, _, rax
.pace:
 ; Where an even pace would be by now.
 mov rcx, rbx
 mov rdx, rsi
 call limits_gone
 xorps xmm1, xmm1
 comiss xmm1, xmm0
 ja .out
 call limits_shown
 mf xmm1, xmm0, mul, [%$l + 8], add, [%$l]
 mf xmm2, [%$l], add, 1.0
 maxss xmm1, xmm2
 mf xmm2, [%$l], add, [%$l + 8], sub, 3.0
 minss xmm1, xmm2
 movss [%$r], xmm1
 mf [%$r + 4], [%$l + 4], sub, 2.0
 ff [%$r + 8], 2.0
 ff [%$r + 12], 11.0
 lf xmm1, 0.55
 call_ alpha, &c_text
 fill_ &%$r, 1.0, rax
.out:
 leave_
endproc
; The empty part next to it, xmm0 of one is used → rax: a colour. That is all there is to see of a limit with nothing left, so it has to say so.
proc ai_track
 begin
 call load_color
 lea rcx, [c_accent]
 cmp rax, rcx
 lea rcx, [c_track]
 je .out
 lf xmm1, 0.3
 call_ alpha, rax
 mov rcx, rax
.out:
 mov rax, rcx
 leave_
endproc

; --- the island ---

; A ring in `f_r`: radius xmm0, width xmm1, xmm2 of a turn, colour rcx, the rest in colour rdx
proc ai_ring
 local %$c, 16
 local %$w
 local %$v
 begin
 mov rbx, rcx
 movss [%$c + 8], xmm0
 movss [%$w], xmm1
 movss [%$v], xmm2
 mov rsi, rdx
 mf [%$c], [f_r + 8], mul, 0.5, add, [f_r]
 mf [%$c + 4], [f_r + 12], mul, 0.5, add, [f_r + 4]
 movss xmm1, [%$w]
 lf xmm2, 1.0
 call_ p_arc, &%$c, _, _, rsi
 movss xmm1, [%$w]
 movss xmm2, [%$v]
 call_ p_arc, &%$c, _, _, rbx
 leave_
endproc
; How much account ecx of list rdx uses → xmm0, of one
proc ai_value
 begin
 mov rbx, [rdx + rcx * 8]
 call feeds_utc
 call_ limits_main, rbx, rax
 mfop xmm0, div, 100.0
 leave_
endproc
; After the first gap of its island
proc isle_ai
 local %$v
 local %$shown
 begin
 mov ecx, 1
 call ai_plans
 mov r12d, eax
 mov r13, rdx
 lw rdx, "names"
 call_ limits_set, &detail_key
 mov r14d, eax              ; 1 with names
 lw rdx, "numbers"
 call_ limits_set, &detail_key
 xor esi, esi
 or eax, r14d
 jnz .each
 test r12d, r12d
 jz .each

 ; One small thing, quiet until a limit is nearly used up. The rest is a click away.
 mf [f_x], [f_h], sub, 24.0, mul, 0.5
 lf xmm0, 24.0
 call room
 jz .ringed
 mov eax, 3
 cmp r12d, eax
 cmova r12d, eax
.ring:
 call_ ai_value, rsi, r13
 movss [%$v], xmm0
 call limits_shown
 movss [%$shown], xmm0
 movss xmm0, [%$v]
 call ai_track
 mov rdi, rax
 movss xmm0, [%$v]
 call load_color
 lea rcx, [c_accent]
 cmp rax, rcx
 lea rcx, [c_dim]
 cmove rax, rcx
 mov rcx, rax
 cvtsi2ss xmm1, esi
 mfop xmm1, mul, 3.7
 lf xmm0, 10.6
 subss xmm0, xmm1
 lf xmm1, 2.3
 movss xmm2, [%$shown]
 call_ ai_ring, _, rdi
 inc esi
 cmp esi, r12d
 jb .ring
.ringed:
 ; There is no gap behind it, but the bar is going to add one.
 mf [f_x], [f_h], sub, 24.0, mul, 0.5, add, [f_x], sub, 14.0
 jmp .out

.each:
 cmp esi, r12d
 jae .all
 test esi, esi
 jz .first
 mf [f_x], [f_x], add, 12.0
.first:
 call_ ai_value, rsi, r13
 movss [%$v], xmm0
 call limits_shown
 movss [%$shown], xmm0
 lf xmm0, 20.0
 call room
 jz .measured
 movss xmm0, [%$v]
 call ai_track
 mov rdi, rax
 movss xmm0, [%$v]
 call load_color
 lf xmm0, 8.5
 lf xmm1, 3.0
 movss xmm2, [%$shown]
 call_ ai_ring, rax, rdi
.measured:
 mf [f_x], [f_x], add, 7.0
 test r14d, r14d
 jz .number
 mov rcx, [r13 + rsi * 8]
 call_ f_text, &rcx + PLAN.name, 1250, 400, &c_dim, 0
 mf [f_x], [f_x], add, 5.0
.number:
 movss xmm0, [%$shown]
 call percent
 lw rdi, "88%"
 call_ f_text, rax, 1300, 600, &c_text, rdi
 inc esi
 jmp .each
.all:
 test esi, esi
 jnz .out
 call_ f_icon, 0xE945, 1400, &c_dim
 mf [f_x], [f_x], add, 7.0
 lw rcx, "AI limits"
 call_ f_text, rcx, 1250, 400, &c_dim, 0
.out:
 leave_
endproc
; The same in words, `Left: Claude 42%, Codex 19%` → rax. It stays until the next call.
proc ai_words
 begin
 mov ecx, 1
 call ai_plans
 mov r12d, eax
 mov r13, rdx
 lw rbx, ""
 test eax, eax
 jz .done
 call limits_count_used
 lw rcx, "Left: "
 test eax, eax
 cmovz rbx, rcx
 xor esi, esi
.next:
 cmp esi, 12
 jae .done
 test esi, esi
 jz .first
 lw rdx, ", "
 call_ wjoin, rbx
 mov rbx, rax
.first:
 mov rdx, [r13 + rsi * 8]
 call_ wjoin, rbx, &rdx + PLAN.name
 lw rdx, " "
 call_ wjoin, rax
 mov rbx, rax
 call_ ai_value, rsi, r13
 call limits_shown
 call percent
 call_ wjoin, rbx, rax
 mov rbx, rax
 inc esi
 cmp esi, r12d
 jb .next
.done:
 extern feeds_fit
 call_ feeds_fit, rbx, 512, &ai_tip
 lea rax, [ai_tip]
 leave_
endproc

; --- the made-up day ---

proc ai_demo
 local %$now
 begin
 call_ alloc, PLANS_size
 mov rbx, rax
 mov dword [rbx + PLANS.n], 2
 mov dword [rbx + PLANS.t3], 2
 call feeds_utc
 mov [%$now], rax
 lw rdx, "claude"
 lw r8, "Claude"
 mov r9, r8
 lea rsi, [rbx + PLANS.items]
 call_ limits_plan, rsi, _, _, _, rax
 lf xmm3, 58.0
 mov r8, [%$now]
 add r8, 7200
 call_ limits_add, rsi, 18000
 lf xmm3, 34.0
 mov r8, [%$now]
 add r8, 4 * DAY_SECS
 call_ limits_add, rsi, 7 * DAY_SECS
 add rsi, PLAN_size
 lw rdx, "codex"
 lw r8, "Codex"
 mov r9, r8
 mov rax, [%$now]
 sub rax, 4000
 call_ limits_plan, rsi, _, _, _, rax
 lf xmm3, 81.0
 mov r8, [%$now]
 add r8, 9000
 call_ limits_add, rsi, 18000
 lf xmm3, 61.0
 mov r8, [%$now]
 add r8, 2 * DAY_SECS
 call_ limits_add, rsi, 7 * DAY_SECS
 mov [limits_now], rbx
 leave_
endproc
