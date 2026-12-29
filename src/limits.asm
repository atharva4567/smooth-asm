; How much of an AI plan is used up: reading what the tools leave on this computer. The panel and the island are in ai.asm.
;
; Nothing here reads a key or signs in anywhere. The numbers come from what Claude Code tells its status line, from the session files of
; Codex and from Codex itself when it is asked, from the files T3 Code keeps about its providers, and from what the user names.
%include "macros.inc"
%include "float.inc"
%include "panel.inc"
%include "feeds.inc"
extern percent, alloc, free_, scratch, wlen, wcopy, wsame, wstarts, wjoin, wkeep, wfind, pool_mark, pool_drain
extern cfg_get, cfg_int, feeds_utc, feeds_span, feeds_find, feeds_fit, feeds_part, feeds_retire, feeds_day_read, feeds_page, ai_begin
extern from_utf8, own_file, feeds_less, spawn, changed
extern json_read, json_key, json_first, json_next, json_text, json_num, json_whole, json_number

FIVE_HOURS equ 5 * 3600
WEEK equ 7 * DAY_SECS
LIMITS_EVERY equ 60000
PAGE_KEPT equ 290000        ; so long a page or an answer of Codex is good enough
LOOKED equ 20000            ; and so long when somebody is looking
CODEX_PATIENCE equ 15000
WHOLE equ 64 << 20          ; of a file: all of it
MOST_FILES equ 4096
MOST_LOOKED equ 5           ; session files
HEARD equ 1 << 20           ; bytes; more than that is no answer

; A page that was fetched
struc KEPT_PAGE
.url: resq 1
.text: resq 1
.at: resq 1
endstruc

section .bss
alignb 8
global limits_now, ai_accounts, ai_accounts_n, ai_t3, ai_found, ai_found_n, ai_claude, limits_say, limits_open, limits_look, limits_event
limits_now: resq 1          ; PLANS, or 0
ai_accounts: resq 1         ; for the settings: ACCOUNTs
ai_found: resq 1            ; for each source a dd: how many accounts are in it
limits_say: resq 1          ; a procedure that shows a message, rcx: title, rdx: more; called on the worker. 0 for none
limits_event: resq 1
limits_seen: resq 1         ; when the numbers were last compared, Unix seconds
codex_at: resq 1            ; when Codex was asked, in milliseconds since the computer started
codex_live: resq 1          ; what it said, a PLAN, or 0
pages: resb KEPT_PAGE_size * MOST_SOURCES
limits_open: resd 1         ; the panel is there
limits_look: resd 1         ; and somebody has just opened it
ai_accounts_n: resd 1
ai_found_n: resd 1
ai_claude: resd 1
section .data
ai_t3: dd -1

section .rdata
align 8
; What the numbers depend on, apart from the clock
all_keys: dq accounts_key, count_key, number_key, sources_key, order_key, t3_key, codex_key, 0
wide accounts_key, W("ai.accounts")
wide count_key, W("ai.count")
wide number_key, W("ai.number")
wide sources_key, W("ai.sources")
wide order_key, W("bar.order")
wide t3_key, W("ai.t3")
wide codex_key, W("ai.codex")
wide limit_mark, W("rate_limits")
wide claude_name, W("Claude")
wide claude_id, W("claude")
wide codex_name, W("Codex")
wide codex_id, W("codex")
no_text: dw 0

section .text
; eax: 1 when setting rcx was set to rdx
proc limits_set
 begin
 mov rbx, rdx
 call cfg_get
 test rax, rax
 jz .out
 call_ wsame, rax, rbx
.out:
 leave_
endproc

; --- numbers ---

; The number in object rcx under the first of the names rdx (blanks between them) that is there, also one written as text → xmm0, eax: 1, or 0
proc limits_num
 local %$name, 128
 begin
 mov rbx, rcx
 mov rsi, rdx
.name:
 cmp word [rsi], 0
 je .no
 lea rdi, [%$name]
.letter:
 lodsw
 test ax, ax
 jz .last
 cmp ax, ' '
 je .cut
 stosw
 jmp .letter
.last:
 sub rsi, 2
.cut:
 mov word [rdi], 0
 call_ json_key, rbx, &%$name
 test rax, rax
 jz .name
 mov rsi, rax
 call_ json_num, rsi
 test eax, eax
 jnz .out
 cmp word [rsi], '"'
 jne .no
 lea rcx, [rsi + 2]
 call json_number
 test rax, rax
 jz .no
 cmp word [rax], '"'
 jne .no
 mov eax, 1
 jmp .out
.no:
 xorps xmm0, xmm0
 xor eax, eax
.out:
 leave_
endproc
; xmm0 minutes → rax: seconds
limits_minutes:
 ld_ xmm1, 60.0
 mulsd xmm0, xmm1
; xmm0 as whole seconds, within reason: what is read may be anything → rax
limits_secs:
 xor eax, eax
 xorpd xmm1, xmm1
 ucomisd xmm0, xmm1
 jbe .out
 mov rax, 100000000000
 cvtsi2sd xmm1, rax
 ucomisd xmm0, xmm1
 jae .out
 cvttsd2si rax, xmm0
.out:
 ret
; xmm0 as per cent → xmm0, a float; nonsense is nought
limits_share:
 ld_ xmm1, 1.0e9
 ucomisd xmm0, xmm1
 jae .no
 ld_ xmm1, -1.0e9
 ucomisd xmm0, xmm1
 jbe .no
 cvtsd2ss xmm0, xmm0
 ret
.no:
 xorps xmm0, xmm0
 ret
; Two digits at rcx + rdx * 2 → eax, below nought when they are none
limits_two:
 movzx eax, word [rcx + rdx * 2]
 sub eax, '0'
 cmp eax, 9
 ja .no
 movzx r8d, word [rcx + rdx * 2 + 2]
 sub r8d, '0'
 cmp r8d, 9
 ja .no
 imul eax, eax, 10
 add eax, r8d
 ret
.no:
 mov eax, -1
 ret
; A moment: JSON value rcx as Unix seconds, or written out like `2026-12-26T17:50:51.000Z` → rax, edx: 1, or 0
proc limits_moment
 begin
 mov rbx, rcx
 test rcx, rcx
 jz .no
 call json_num
 test eax, eax
 jz .text
 ; Some count in thousandths.
 ld_ xmm1, 1.0e11
 ucomisd xmm0, xmm1
 jbe .seconds
 ld_ xmm1, 1000.0
 divsd xmm0, xmm1
.seconds:
 call limits_secs
 jmp .yes
.text:
 call_ json_text, rbx
 test rax, rax
 jz .no
 mov rsi, rax
 call_ wlen, rsi
 mov r12d, eax
 cmp r12d, 10
 jb .no
 call_ feeds_day_read, rsi
 test edx, edx
 jz .no
 movsxd rdi, eax
 imul rdi, rdi, DAY_SECS
 cmp r12d, 10
 je .whole
 cmp r12d, 16
 jb .no
 mov rcx, rsi
 mov edx, 11
 call limits_two
 test eax, eax
 js .no
 imul eax, eax, 3600
 add rdi, rax
 mov edx, 14
 call limits_two
 test eax, eax
 js .no
 imul eax, eax, 60
 add rdi, rax
 cmp r12d, 19
 jb .whole
 mov edx, 17
 call limits_two
 test eax, eax
 js .zone
 add rdi, rax
.zone:
 cmp r12d, 19
 je .whole
 ; `+02:00` at the end
 lea r13d, [r12 - 6]
 movzx r14d, word [rsi + r13 * 2]
 cmp r14d, '+'
 je .away
 cmp r14d, '-'
 jne .whole
.away:
 cmp word [rsi + r13 * 2 + 6], ':'
 jne .whole
 lea edx, [r13 + 1]
 call limits_two
 test eax, eax
 js .no
 imul ebx, eax, 3600
 lea edx, [r13 + 4]
 call limits_two
 test eax, eax
 js .no
 imul eax, eax, 60
 add eax, ebx
 cmp r14d, '-'
 je .behind
 neg rax
.behind:
 add rdi, rax
.whole:
 mov rax, rdi
.yes:
 mov edx, 1
 jmp .out
.no:
 xor eax, eax
 xor edx, edx
.out:
 leave_
endproc

; --- reading what they write ---

; Adds a limit to PLAN rcx. rdx: how long it is in seconds, r8: when it starts again, xmm3: per cent used → rax: the LIMIT, or 0
proc limits_add
 begin
 xor eax, eax
 mov r9d, [rcx + PLAN.n]
 cmp r9d, MOST_LIMITS
 jae .out
 inc dword [rcx + PLAN.n]
 imul r9d, r9d, LIMIT_size
 lea rax, [rcx + r9 + PLAN.limits]
 mov [rax + LIMIT.length], rdx
 mov [rax + LIMIT.resets], r8
 movss [rax + LIMIT.used], xmm3
.out:
 leave_
endproc
; PLAN rcx becomes empty, with id rdx, name r8, maker r9, seen [fifth].
proc limits_plan
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov r12, r8
 mov r13, r9
 mov rdi, rcx
 mov ecx, PLAN_size / 8
 xor eax, eax
 rep stosq
 mov rax, [rbp + 48]
 mov [rbx + PLAN.seen], rax
 call_ feeds_fit, rsi, 512, &rbx + PLAN.id
 call_ feeds_fit, r12, 64, &rbx + PLAN.name
 call_ feeds_fit, r13, 64, &rbx + PLAN.maker
 leave_
endproc

; What Claude Code passes to a status line command: text rcx, written at rdx, into PLAN r8 → eax: 1 when there were limits in it
proc limits_claude
 local %$list
 local %$at
 begin
 mov rsi, rdx
 mov rbx, r8
 call json_read
 call_ json_key, rax, &limit_mark
 mov [%$list], rax
 call_ limits_plan, rbx, &claude_id, &claude_name, &claude_name, rsi
 lw rdx, "five_hour"
 mov edi, FIVE_HOURS
 xor r12d, r12d
.next:
 call_ json_key, [%$list]
 mov rsi, rax
 lw rdx, "resets_at"
 call_ limits_num, rsi
 test eax, eax
 jz .on
 call limits_secs
 mov [%$at], rax
 lw rdx, "used_percentage"
 call_ limits_num, rsi
 test eax, eax
 jz .on
 call limits_share
 movaps xmm3, xmm0
 call_ limits_add, rbx, rdi, [%$at]
.on:
 inc r12d
 lw rdx, "seven_day"
 mov edi, WEEK
 cmp r12d, 1
 je .next
 xor eax, eax
 cmp dword [rbx + PLAN.n], 0
 setne al
 leave_
endproc

; The limits of Codex, object rcx, known since rdx, into PLAN r8 → eax: 1 when they are those of the plan
proc limits_codex_plan
 local %$seen
 local %$length
 local %$at
 begin
 mov rsi, rcx
 mov [%$seen], rdx
 mov rbx, r8
 call_ limits_plan, rbx, &codex_id, &codex_name, &codex_name, rdx
 ; Single models can have limits of their own, which say nothing about the plan.
 lw rdx, "limit_id"
 xor r12d, r12d
.id:
 call_ json_key, rsi
 call_ json_text, rax
 test rax, rax
 jz .no_id
 cmp word [rax], 0
 je .no_id
 call_ wsame, rax, &codex_id
 test eax, eax
 jz .no
.no_id:
 inc r12d
 lw rdx, "limitId"
 cmp r12d, 1
 je .id

 lw rdx, "primary"
 mov edi, FIVE_HOURS
 xor r12d, r12d
.window:
 call_ json_key, rsi
 mov r13, rax
 test rax, rax
 jz .on
 cmp word [r13], '{'
 jne .on
 mov [%$length], rdi
 lw rdx, "window_minutes windowDurationMins"
 call_ limits_num, r13
 test eax, eax
 jz .when
 call limits_minutes
 mov [%$length], rax
.when:
 lw rdx, "resets_at resetsAt reset_at"
 call_ limits_num, r13
 test eax, eax
 jz .in
 call limits_secs
 jmp .at
.in:
 lw rdx, "resets_in_seconds"
 call_ limits_num, r13
 test eax, eax
 jz .no
 call limits_secs
 add rax, [%$seen]
.at:
 mov [%$at], rax
 lw rdx, "used_percent usedPercent"
 call_ limits_num, r13
 test eax, eax
 jz .no
 call limits_share
 movaps xmm3, xmm0
 call_ limits_add, rbx, [%$length], [%$at]
.on:
 inc r12d
 lw rdx, "secondary"
 mov edi, WEEK
 cmp r12d, 1
 je .window
 xor eax, eax
 cmp dword [rbx + PLAN.n], 0
 setne al
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; The last limits in a session of Codex: text rcx with one JSON object on each line, the file written at rdx, into PLAN r8 → eax: 1 when
; there are some. The text is written into.
proc limits_codex
 local %$seen
 begin
 mov rbx, rcx
 mov [%$seen], rdx
 mov r12, r8
 call wlen
 lea rsi, [rbx + rax * 2]   ; where the line ends
.line:
 mov word [rsi], 0
 mov rdi, rsi
.back:
 cmp rdi, rbx
 je .begun
 cmp word [rdi - 2], 10
 je .begun
 sub rdi, 2
 jmp .back
.begun:
 call_ feeds_find, rdi, &limit_mark
 test rax, rax
 jz .on
 call_ json_read, rdi
 mov r13, rax
 test rax, rax
 jz .on
 lw rdx, "payload"
 call_ json_key, r13
 call_ json_key, rax, &limit_mark
 test rax, rax
 jnz .limits
 call_ json_key, r13, &limit_mark
 test rax, rax
 jz .on
.limits:
 mov r14, rax
 ; The file may have been written to since, about other things.
 lw rdx, "timestamp"
 call_ json_key, r13
 call_ limits_moment, rax
 test edx, edx
 jnz .dated
 mov rax, [%$seen]
.dated:
 call_ limits_codex_plan, r14, rax, r12
 test eax, eax
 jnz .out
.on:
 xor eax, eax
 cmp rdi, rbx
 je .out
 lea rsi, [rdi - 2]
 jmp .line
.out:
 leave_
endproc
; What Codex answers when it is asked: line rcx, now rdx, into PLAN r8 → eax: 1 when there are limits in it
proc limits_answer
 begin
 mov rsi, rdx
 mov rdi, r8
 call json_read
 lw rdx, "result"
 call_ json_key, rax
 lw rdx, "rateLimits"
 call_ json_key, rax
 test rax, rax
 jz .out
 call_ limits_codex_plan, rax, rsi, rdi
.out:
 leave_
endproc

; The text of object rcx under name rdx → rax; an empty one when there is none
proc limits_text
 begin
 call json_key
 call_ json_text, rax
 test rax, rax
 jnz .out
 lea rax, [no_text]
.out:
 leave_
endproc
; One of the files in which T3 Code keeps what it knows about a provider: text rcx into PLAN rdx → eax: 1 when there are limits in it
proc limits_t3
 local %$driver
 local %$maker, 128
 local %$list
 begin
 mov rbx, rdx
 call json_read
 mov rsi, rax
 lw rdx, "enabled"
 call_ json_key, rsi
 test rax, rax
 jz .on
 cmp word [rax], 'f'
 je .no
.on:
 lw rdx, "usageLimits"
 call_ json_key, rsi
 mov [%$list], rax
 test rax, rax
 jz .no
 ; Its service, the way people write it
 lw rdx, "driver"
 call_ limits_text, rsi
 mov [%$driver], rax
 lea r12, [claude_name]
 lw rdx, "claudeAgent"
 call_ wsame, rax
 test eax, eax
 jnz .made
 lw r12, "OpenCode"
 lw rdx, "opencode"
 call_ wsame, [%$driver]
 test eax, eax
 jnz .made
 lea r12, [%$maker]
 call_ feeds_fit, [%$driver], 64, r12
 movzx ecx, word [r12]
 inv CharUpperW, rcx
 mov [r12], ax
.made:
 lw rdx, "instanceId"
 call_ limits_text, rsi
 mov r13, rax
 cmp word [rax], 0
 je .no_instance
 lw rdx, "claudeAgent"
 call_ wsame, rax
 test eax, eax
 jz .instance
 lea r13, [claude_id]
 jmp .instance
.no_instance:
 mov r13, [%$driver]
.instance:
 cmp word [r13], 0
 je .no
 lw rdx, "displayName"
 call_ limits_text, rsi
 mov r14, rax
 cmp word [rax], 0
 cmove r14, r12
 lw rdx, "checkedAt"
 call_ json_key, [%$list]
 call_ limits_moment, rax
 call_ limits_plan, rbx, r13, r14, r12, rax
 lw rdx, "resetCredits"
 call_ json_key, [%$list]
 lw rdx, "availableCount"
 call_ json_key, rax
 call_ json_whole, rax
 test rax, rax
 jle .spent
 mov ecx, 1000000
 cmp rax, rcx
 cmova rax, rcx
 mov [rbx + PLAN.spare], eax
.spent:
 lw rdx, "windows"
 call_ json_key, [%$list]
 call_ json_first, rax
.window:
 mov rsi, rax
 test rax, rax
 jz .done
 call_ limits_window, rbx, rsi, 0
 test rax, rax
 jz .next
 ; What limits everything needs no name.
 lea r12, [rax + LIMIT.label]
 lw rdx, "Session"
 call_ wsame, r12
 mov edi, eax
 lw rdx, "Weekly"
 call_ wsame, r12
 or edi, eax
 lw rdx, "Monthly"
 call_ wsame, r12
 or edi, eax
 lw rdx, "Overall"
 call_ wsame, r12
 or edi, eax
 jz .next
 mov word [r12], 0
.next:
 call_ json_next, rsi
 jmp .window
.done:
 xor eax, eax
 cmp dword [rbx + PLAN.n], 0
 setne al
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Adds window rdx to PLAN rcx, r8d: 0 the way T3 Code writes it, 1 the way people do → rax: the LIMIT, or 0
proc limits_window
 local %$used
 local %$length
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov r12d, r8d
 test r8d, r8d
 jnz .own
 lw rdx, "usedPercent"
 call_ limits_num, rsi
 test eax, eax
 jz .out
 jmp .used
.own:
 lw rdx, "used"
 call_ limits_num, rsi
 test eax, eax
 jz .out
 movsd [%$used], xmm0
 lw rdx, "of"
 call_ limits_num, rsi
 ld_ xmm1, 100.0
 xorpd xmm2, xmm2
 test eax, eax
 jz .of
 ucomisd xmm0, xmm2
 jbe .of
 movsd xmm1, xmm0
.of:
 movsd xmm0, [%$used]
 divsd xmm0, xmm1
 ld_ xmm1, 100.0
 mulsd xmm0, xmm1
 minsd xmm0, xmm1
 maxsd xmm0, xmm2
.used:
 call limits_share
 movss [%$used], xmm0
 lw rdx, "windowDurationMins"
 lw r13, "resetsAt"
 test r12d, r12d
 jz .names
 lw rdx, "minutes"
 lw r13, "resets_at"
.names:
 call_ limits_num, rsi
 call limits_minutes
 mov [%$length], rax
 call_ json_key, rsi, r13
 call_ limits_moment, rax
 movss xmm3, [%$used]
 call_ limits_add, rbx, [%$length], rax
 mov rdi, rax
 test rax, rax
 jz .out
 lw rdx, "label"
 call_ limits_text, rsi
 call_ feeds_fit, rax, 48, &rdi + LIMIT.label
 mov rax, rdi
.out:
 leave_
endproc

; Numbers somebody writes down for us: one account, a list of them, or `{"accounts": […]}`.
; `{"name": "…", "windows": [{"label": "…", "used": 42, "of": 100, "resets_at": …, "minutes": 10080}]}`
; rcx: the text, rdx: where it is from, r8: when it was written; they go into PLANS r9 → eax: how many
proc limits_own
 local %$from
 local %$seen
 local %$plan
 begin
 mov rsi, rcx
 mov [%$from], rdx
 mov [%$seen], r8
 mov rbx, r9
 xor r12d, r12d
 call_ scratch, PLAN_size
 mov [%$plan], rax
 call_ limits_t3, rsi, rax
 test eax, eax
 jz .own
 call_ limits_put, rbx, [%$plan]
 mov r12d, 1
 jmp .out
.own:
 call_ json_read, rsi
 mov rsi, rax
 test rax, rax
 jz .out
 lw rdx, "accounts"
 call_ json_key, rsi
 test rax, rax
 cmovnz rsi, rax
 xor edi, edi               ; 1 for a list
 cmp word [rsi], '['
 jne .account
 inc edi
 call_ json_first, rsi
 mov rsi, rax
.account:
 test rsi, rsi
 jz .out
 call_ limits_one, rsi, [%$from], [%$seen], [%$plan]
 test eax, eax
 jz .on
 inc r12d
 call_ limits_put, rbx, [%$plan]
.on:
 test edi, edi
 jz .out
 call_ json_next, rsi
 mov rsi, rax
 jmp .account
.out:
 mov eax, r12d
 leave_
endproc
; One of them: value rcx, rdx: where it is from, r8: when it was written, into PLAN r9 → eax: 1 when it has limits
proc limits_one
 local %$seen
 begin
 mov rsi, rcx
 mov rdi, rdx
 mov [%$seen], r8
 mov rbx, r9
 lw rdx, "name"
 call_ json_key, rsi
 test rax, rax
 jz .no
 lw rdx, "name"
 call_ limits_text, rsi
 mov r12, rax
 lw rdx, "seen"
 call_ json_key, rsi
 call_ limits_moment, rax
 test edx, edx
 jz .undated
 mov [%$seen], rax
.undated:
 lw rdx, "#"
 call_ wjoin, rdi
 call_ wjoin, rax, r12
 call_ limits_plan, rbx, rax, r12, r12, [%$seen]
 lw rdx, "windows"
 call_ json_key, rsi
 call_ json_first, rax
.window:
 mov rsi, rax
 test rax, rax
 jz .done
 call_ limits_window, rbx, rsi, 1
 call_ json_next, rsi
 jmp .window
.done:
 xor eax, eax
 cmp dword [rbx + PLAN.n], 0
 setne al
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc

; PLAN rdx goes into PLANS rcx. The same account can be read in more than one way: the newest numbers stay, at the place of the first.
proc limits_put
 begin
 mov rbx, rcx
 mov rsi, rdx
 xor edi, edi
 lea r12, [rbx + PLANS.items]
.next:
 cmp edi, [rbx + PLANS.n]
 jae .new
 call_ wsame, &r12 + PLAN.id, &rsi + PLAN.id
 test eax, eax
 jnz .same
 add r12, PLAN_size
 inc edi
 jmp .next
.new:
 cmp edi, MOST_PLANS
 jae .out
 inc dword [rbx + PLANS.n]
 jmp .copy
.same:
 mov rax, [rsi + PLAN.seen]
 cmp rax, [r12 + PLAN.seen]
 jle .out
.copy:
 mov rdi, r12
 mov ecx, PLAN_size / 8
 rep movsq
.out:
 leave_
endproc
; Claude and Codex first, accounts of one service together: the accounts of PLANS rcx, in that order, go to PLANS rdx.
proc limits_order
 local %$place, 4 * MOST_PLANS
 begin
 mov rbx, rcx
 mov r15, rdx
 mov r14d, [rbx + PLANS.n]
 xor r12d, r12d
.place:
 cmp r12d, r14d
 jae .placed
 imul esi, r12d, PLAN_size
 lea rsi, [rbx + rsi + PLANS.items]
 xor edi, edi
 call_ wsame, &rsi + PLAN.id, &claude_id
 test eax, eax
 jnz .put
 inc edi
 call_ wsame, &rsi + PLAN.id, &codex_id
 test eax, eax
 jnz .put
 ; The place of the first account of that service
 lea r13, [rbx + PLANS.items]
.maker:
 inc edi
 call_ wsame, &rsi + PLAN.maker, &r13 + PLAN.maker
 add r13, PLAN_size
 test eax, eax
 jz .maker                  ; it finds itself at the latest
.put:
 lea rax, [%$place]
 mov [rax + r12 * 4], edi
 inc r12d
 jmp .place
.placed:
 lea rdi, [r15 + PLANS.items]
 mov [r15 + PLANS.n], r14d
 xor r12d, r12d             ; the place that is looked for
.round:
 cmp r12d, MOST_PLANS + 2
 jae .out
 xor r13d, r13d
.look:
 cmp r13d, r14d
 jae .looked
 lea rax, [%$place]
 cmp [rax + r13 * 4], r12d
 jne .other
 imul esi, r13d, PLAN_size
 lea rsi, [rbx + rsi + PLANS.items]
 mov ecx, PLAN_size / 8
 rep movsq
.other:
 inc r13d
 jmp .look
.looked:
 inc r12d
 jmp .round
.out:
 leave_
endproc

; --- finding them on this computer ---

; Environment variable rcx with rdx behind it → rax: until the end of the turn, or 0
proc limits_env
 begin
 mov rsi, rcx
 mov rdi, rdx
 inv GetEnvironmentVariableW, rsi, 0, 0
 test eax, eax
 jz .none
 mov ebx, eax
 call_ scratch, &rbx * 2 + 2
 mov r12, rax
 inv GetEnvironmentVariableW, rsi, r12, rbx
 test eax, eax
 jz .none
 call_ wjoin, r12, rdi
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; When file rcx was written, Unix seconds → rax, or 0 when it is not there; edx: 1 for a folder
proc limits_age
 local %$d, 40
 begin
 inv GetFileAttributesExW, rcx, 0, &%$d
 test eax, eax
 jz .no
 mov rax, [%$d + 20]
 xor edx, edx
 mov ecx, 10000000
 div rcx
 mov rcx, 11644473600
 sub rax, rcx
 xor edx, edx
 test dword [%$d], 0x10
 setnz dl
 jmp .out
.no:
 xor eax, eax
 xor edx, edx
.out:
 leave_
endproc
; The last edx bytes of file rcx as text → rax, until the end of the turn, or 0
proc limits_tail
 local %$long
 local %$got
 begin
 mov edi, edx
 inv CreateFileW, rcx, 0x80000000, 7, 0, 3, 0x80, 0
 cmp rax, -1
 je .none
 mov rbx, rax
 mov qword [%$long], 0
 inv GetFileSizeEx, rbx, &%$long
 mov rax, [%$long]
 sub rax, rdi
 jbe .short
 inv SetFilePointerEx, rbx, rax, 0, 0
 jmp .read
.short:
 mov edi, [%$long]
.read:
 call_ scratch, &rdi + 4
 mov rsi, rax
 mov dword [%$got], 0
 inv ReadFile, rbx, rsi, rdi, &%$got, 0
 inv CloseHandle, rbx
 call_ from_utf8, rsi, dword [%$got]
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; What is in folder rcx, with whole paths, by name → rax: their addresses, until the end of the turn; edx: how many, -1 when it cannot be read
proc limits_folder
 local %$d, 600
 local %$find
 begin
 mov rsi, rcx
 lw rdx, "\*"
 call wjoin
 inv FindFirstFileW, rax, &%$d
 mov [%$find], rax
 mov r12d, -1
 cmp rax, -1
 je .out
 lw rdx, "\"
 call_ wjoin, rsi
 mov rsi, rax
 call_ scratch, MOST_FILES * 8
 mov rbx, rax
 xor r12d, r12d
.file:
 lea rcx, [%$d + 44]        ; its name
 cmp word [rcx], '.'
 jne .take
 cmp word [rcx + 2], 0
 je .next
 cmp dword [rcx + 2], '.'
 je .next
.take:
 call_ wjoin, rsi, rcx
 mov r13, rax
 ; Into its place
 mov edi, r12d
.back:
 test edi, edi
 jz .here
 call_ feeds_less, r13, [rbx + rdi * 8 - 8]
 test eax, eax
 jz .here
 mov rax, [rbx + rdi * 8 - 8]
 mov [rbx + rdi * 8], rax
 dec edi
 jmp .back
.here:
 mov [rbx + rdi * 8], r13
 inc r12d
 cmp r12d, MOST_FILES
 jae .shut
.next:
 inv FindNextFileW, [%$find], &%$d
 test eax, eax
 jnz .file
.shut:
 inv FindClose, [%$find]
.out:
 mov rax, rbx
 mov edx, r12d
 leave_
endproc

; The newest limits in the session files of Codex, below folder rcx, into PLAN rdx → eax: 1 when there are some.
; Year, month, day: the newest folders are the last ones by name.
proc limits_sessions
 local %$years
 local %$months
 local %$days
 local %$years_n
 local %$months_n
 local %$plan
 local %$files
 local %$files_n
 local %$best
 local %$mark
 local %$at
 begin
 mov [%$plan], rdx
 xor r15d, r15d             ; days that were looked into
 mov [%$best], r15
 mov [%$files_n], r15
 call limits_folder
 mov [%$years], rax
 mov [%$years_n], edx
 call_ scratch, MOST_FILES * 16
 mov [%$files], rax
 mov r12d, 2
.year:
 dec dword [%$years_n]
 js .listed
 mov eax, [%$years_n]
 mov rcx, [%$years]
 call_ limits_folder, [rcx + rax * 8]
 mov [%$months], rax
 mov [%$months_n], edx
 mov r13d, 2
.month:
 dec dword [%$months_n]
 js .year_on
 mov eax, [%$months_n]
 mov rcx, [%$months]
 call_ limits_folder, [rcx + rax * 8]
 mov [%$days], rax
 mov ebx, edx
 mov r14d, 4
.day:
 dec ebx
 js .month_on
 mov rcx, [%$days]
 call_ limits_folder, [rcx + rbx * 8]
 mov rsi, rax
 mov edi, edx
.file:
 dec edi
 js .day_on
 cmp qword [%$files_n], MOST_FILES
 jae .listed
 call_ limits_age, [rsi + rdi * 8]
 test rax, rax
 jz .file
 mov rcx, [%$files_n]
 inc qword [%$files_n]
 shl rcx, 4
 add rcx, [%$files]
 mov [rcx], rax
 mov rax, [rsi + rdi * 8]
 mov [rcx + 8], rax
 jmp .file
.day_on:
 inc r15d
 cmp r15d, 6
 jae .listed
 dec r14d
 jnz .day
.month_on:
 dec r13d
 jnz .month
.year_on:
 dec r12d
 jnz .year
.listed:

 mov r12d, MOST_LOOKED
.newest:
 ; The one written last of those that are left
 mov rcx, [%$files_n]
 mov rdx, [%$files]
 xor esi, esi
 xor eax, eax
.look:
 test rcx, rcx
 jz .looked
 cmp [rdx], rax
 jle .older
 mov rax, [rdx]
 mov rsi, rdx
.older:
 add rdx, 16
 dec rcx
 jmp .look
.looked:
 test rsi, rsi
 jz .out
 mov qword [rsi], 0
 mov [%$at], rax
 ; Nothing in a file is newer than the file.
 cmp qword [%$best], 0
 je .open
 mov rcx, [%$plan]
 cmp [rcx + PLAN.seen], rax
 jge .out
.open:
 call pool_mark
 mov [%$mark], rax
 call_ scratch, PLAN_size
 mov rbx, rax
 ; The limits are repeated all the time, so the end of the file is enough. After large pictures or long outputs it takes more of it.
 call_ limits_tail, [rsi + 8], 512 << 10
 test rax, rax
 jz .next
 call_ limits_codex, rax, [%$at], rbx
 test eax, eax
 jnz .read
 call_ limits_tail, [rsi + 8], 8 << 20
 test rax, rax
 jz .next
 call_ limits_codex, rax, [%$at], rbx
 test eax, eax
 jz .next
.read:
 mov rdi, [%$plan]
 cmp qword [%$best], 0
 je .better
 mov rax, [rbx + PLAN.seen]
 cmp rax, [rdi + PLAN.seen]
 jle .next
.better:
 mov qword [%$best], 1
 mov rsi, rbx
 mov ecx, PLAN_size / 8
 rep movsq
.next:
 call_ pool_drain, [%$mark]
 dec r12d
 jnz .newest
.out:
 mov eax, [%$best]
 leave_
endproc

; Where Codex is → rax: its program, or 0
proc limits_codex_exe
 begin
 lw rcx, "USERPROFILE"
 lw rdx, "\.codex\packages\standalone\current\bin\codex.exe"
 call limits_env
 mov rsi, rax
 test rax, rax
 jz .path
 call_ limits_age, rsi
 test rax, rax
 jz .path
 test edx, edx
 jz .here
.path:
 lw rcx, "PATH"
 lea rdx, [no_text]
 call limits_env
 mov rbx, rax
 test rax, rax
 jz .none
.folder:
 ; One of the folders, without quotation marks around it
 cmp word [rbx], 0
 je .none
 mov rdi, rbx
.letter:
 movzx eax, word [rbx]
 test eax, eax
 jz .cut
 add rbx, 2
 cmp eax, ';'
 jne .letter
 mov word [rbx - 2], 0
.cut:
 cmp word [rdi], '"'
 jne .bare
 add rdi, 2
 call_ wlen, rdi
 test eax, eax
 jz .folder
 cmp word [rdi + rax * 2 - 2], '"'
 jne .bare
 mov word [rdi + rax * 2 - 2], 0
.bare:
 call_ wfind, rdi, ':'
 test rax, rax
 jz .folder
 lw rdx, "\codex.exe"
 call_ wjoin, rdi
 mov rsi, rax
 call_ limits_age, rsi
 test rax, rax
 jz .folder
 test edx, edx
 jnz .folder
.here:
 mov rax, rsi
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; Its files only know what was used on this computer, and only once an answer is complete; Codex itself knows everything. It is asked at
; most every five minutes, or when somebody looks (ecx: 1) → `codex_live`
proc limits_ask_codex
 begin
 mov esi, PAGE_KEPT
 mov eax, LOOKED
 test ecx, ecx
 cmovnz esi, eax
 inv GetTickCount64
 mov rbx, rax
 mov rcx, [codex_at]
 test rcx, rcx
 jz .ask
 sub rax, rcx
 cmp rax, rsi
 jb .out
.ask:
 mov [codex_at], rbx
 call limits_codex_exe
 test rax, rax
 jz .out
 mov rsi, rax
 lw rcx, '"'
 call_ wjoin, _, rsi
 lw rdx, '" app-server'
 call_ wjoin, rax
 lw r8, '"rateLimits":'
 call_ limits_hear, rax, &.hello, _, CODEX_PATIENCE
 mov rsi, rax
 test rax, rax
 jz .out
 call_ alloc, PLAN_size
 mov rbx, rax
 call feeds_utc
 call_ limits_answer, rsi, rax, rbx
 test eax, eax
 jz .nothing
 xchg [codex_live], rbx
.nothing:
 call_ free_, rbx
.out:
 leave_
[section .rdata]
.hello: db '{"id":1,"method":"initialize","params":{"clientInfo":{"name":"smooth","title":"Smooth","version":"0.4.0"}}}', 10
 db '{"method":"initialized"}', 10
 db '{"id":2,"method":"account/rateLimits/read"}', 10, 0
__?SECT?__
endproc
; The first whole line with r8 in it that a program says when it is told something. It is for those that go on listening afterwards.
; rcx: its command line, which is written into, rdx: what it is told (bytes with a zero), r9d: milliseconds → rax: the line, or 0
proc limits_hear
 local %$command
 local %$text
 local %$mark
 local %$until
 local %$security, 24
 local %$its_in
 local %$to_it
 local %$from_it
 local %$its_out
 local %$nul
 local %$si, STARTUPINFOW_size
 local %$made, 24
 local %$n
 local %$found
 begin
 mov [%$command], rcx
 mov [%$text], rdx
 mov [%$mark], r8
 mov r12d, r9d
 inv GetTickCount64
 add rax, r12
 mov [%$until], rax
 xor eax, eax
 mov [%$found], rax
 mov [%$its_in], rax
 mov [%$to_it], rax
 mov [%$from_it], rax
 mov [%$its_out], rax
 mov qword [%$security], 24
 mov [%$security + 8], rax
 mov qword [%$security + 16], 1     ; can be inherited
 lw rcx, "NUL"
 mov edx, 0xC0000000
 inv CreateFileW, rcx, rdx, 3, &%$security, 3, 0, 0
 mov [%$nul], rax
 inv CreatePipe, &%$its_in, &%$to_it, &%$security, 0
 inv CreatePipe, &%$from_it, &%$its_out, &%$security, 0
 ; Our ends are nobody else's business; it would never hear that we are done.
 inv SetHandleInformation, [%$to_it], 1, 0
 inv SetHandleInformation, [%$from_it], 1, 0
 lea rdi, [%$si]
 mov ecx, STARTUPINFOW_size / 8
 xor eax, eax
 rep stosq
 mov dword [%$si + STARTUPINFOW.cb], STARTUPINFOW_size
 mov dword [%$si + STARTUPINFOW.dw_flags], 0x100
 mov rax, [%$its_in]
 mov [%$si + STARTUPINFOW.h_std_input], rax
 mov rax, [%$its_out]
 mov [%$si + STARTUPINFOW.h_std_output], rax
 mov rax, [%$nul]
 mov [%$si + STARTUPINFOW.h_std_error], rax
 ; Without a window
 inv CreateProcessW, 0, [%$command], 0, 0, 1, 0x08000000, 0, 0, &%$si, &%$made
 mov ebx, eax
 inv CloseHandle, [%$its_in]
 inv CloseHandle, [%$its_out]
 inv CloseHandle, [%$nul]
 test ebx, ebx
 jz .shut
 inv CloseHandle, [%$made + 8]
 mov rsi, [%$text]
 xor edi, edi
.length:
 cmp byte [rsi + rdi], 0
 je .tell
 inc edi
 jmp .length
.tell:
 mov dword [%$n], 0
 inv WriteFile, [%$to_it], rsi, rdi, &%$n, 0
 call_ scratch, HEARD + 4
 mov rbx, rax
 xor r12d, r12d             ; bytes heard
 xor r13d, r13d             ; how many of them are lines that were looked at
.listen:
 ; Reading waits for ever, so only what is there already is read.
 inv GetTickCount64
 cmp rax, [%$until]
 jae .enough
 mov dword [%$n], 0
 inv PeekNamedPipe, [%$from_it], 0, 0, 0, &%$n, 0
 test eax, eax
 jz .enough
 cmp dword [%$n], 0
 jne .there
 inv WaitForSingleObject, [%$made], 20
 test eax, eax
 jnz .listen
 inv Sleep, 5               ; it has ended; the pipe is about to say so itself
 jmp .listen
.there:
 mov r8d, HEARD
 sub r8d, r12d
 jz .enough
 lea rdx, [rbx + r12]
 inv ReadFile, [%$from_it], rdx, r8, &%$n, 0
 test eax, eax
 jz .enough
 add r12d, [%$n]
.line:
 mov edi, r13d
.end:
 cmp edi, r12d
 jae .listen
 cmp byte [rbx + rdi], 10
 je .ended
 inc edi
 jmp .end
.ended:
 mov edx, edi
 sub edx, r13d
 lea rcx, [rbx + r13]
 lea r13d, [rdi + 1]
 call from_utf8
 mov rsi, rax
 call_ feeds_find, rsi, [%$mark]
 test rax, rax
 jz .line
 mov [%$found], rsi
.enough:
 ; With nothing more to hear it leaves by itself.
 inv CloseHandle, [%$to_it]
 mov qword [%$to_it], 0
 inv WaitForSingleObject, [%$made], 3000
 test eax, eax
 jz .left
 inv TerminateProcess, [%$made], 1
.left:
 inv CloseHandle, [%$made]
.shut:
 cmp qword [%$to_it], 0
 je .silent
 inv CloseHandle, [%$to_it]
.silent:
 inv CloseHandle, [%$from_it]
 mov rax, [%$found]
 leave_
endproc

; The page at address rcx, asked for at most every five minutes → rax: text until the end of the turn, or 0
proc limits_page
 begin
 mov rsi, rcx
 inv GetTickCount64
 mov r12, rax
 lea rdi, [pages]
 mov ebx, MOST_SOURCES
 xor r13d, r13d             ; a place for it
.next:
 cmp qword [rdi + KEPT_PAGE.url], 0
 je .free
 mov rax, r12
 sub rax, [rdi + KEPT_PAGE.at]
 cmp rax, PAGE_KEPT
 jae .old
 call_ wsame, rsi, [rdi + KEPT_PAGE.url]
 test eax, eax
 jnz .there
 jmp .on
.old:
 call_ free_, [rdi + KEPT_PAGE.url]
 call_ free_, [rdi + KEPT_PAGE.text]
 mov qword [rdi + KEPT_PAGE.url], 0
 mov qword [rdi + KEPT_PAGE.text], 0
.free:
 mov r13, rdi
.on:
 add rdi, KEPT_PAGE_size
 dec ebx
 jnz .next
 call_ feeds_page, rsi
 mov rbx, rax
 test r13, r13
 jz .out
 mov [r13 + KEPT_PAGE.at], r12
 call_ wkeep, rsi
 mov [r13 + KEPT_PAGE.url], rax
 test rbx, rbx
 jz .out
 call_ wkeep, rbx
 mov [r13 + KEPT_PAGE.text], rax
 jmp .out
.there:
 mov rbx, [rdi + KEPT_PAGE.text]
.out:
 mov rax, rbx
 leave_
endproc

; What is in note rcx (0 for none) of Claude's limits goes into PLANS rdx; r8: room for a PLAN.
proc limits_note
 begin
 mov rbx, rdx
 mov rdi, r8
 test rcx, rcx
 jz .out
 mov rsi, rcx
 call limits_age
 test rax, rax
 jz .out
 mov r12, rax
 call_ limits_tail, rsi, WHOLE
 test rax, rax
 jz .out
 call_ limits_claude, rax, r12, rdi
 test eax, eax
 jz .out
 mov dword [rbx + PLANS.claude], 1
 call_ limits_put, rbx, rdi
.out:
 leave_
endproc
; All limits there are, ecx: 1 when somebody is looking → rax: PLANS that stay
proc limits_collect
 local %$plan
 local %$fresh
 local %$dir
 local %$newest
 local %$sources
 begin
 mov [%$fresh], ecx
 call_ scratch, PLAN_size
 mov [%$plan], rax
 call_ scratch, PLANS_size
 mov rbx, rax
 mov dword [rbx + PLANS.t3], -1

 ; What Claude Code said last: our own note of it, and the one of the original
 lw rcx, "claude.json"
 call own_file
 call_ limits_note, rax, rbx, [%$plan]
 lw rcx, "SMOOTH_HOME"
 lw rdx, "\claude.json"
 call limits_env
 test rax, rax
 jnz .home
 lw rcx, "LOCALAPPDATA"
 lw rdx, "\Smooth\claude.json"
 call limits_env
.home:
 call_ limits_note, rax, rbx, [%$plan]

 call_ cfg_int, &codex_key, 1
 test eax, eax
 jz .no_codex
 lw rcx, "USERPROFILE"
 lw rdx, "\.codex\sessions"
 call limits_env
 test rax, rax
 jz .ask
 call_ limits_sessions, rax, [%$plan]
 test eax, eax
 jz .ask
 call_ limits_put, rbx, [%$plan]
.ask:
 call_ limits_ask_codex, dword [%$fresh]
 mov rax, [codex_live]
 test rax, rax
 jz .no_codex
 call_ limits_put, rbx, rax
.no_codex:

 ; One file for each provider of T3 Code
 lw rcx, "T3CODE_HOME"
 lw rdx, "\caches"
 call limits_env
 test rax, rax
 jnz .t3
 lw rcx, "USERPROFILE"
 lw rdx, "\.t3\caches"
 call limits_env
 test rax, rax
 jz .no_t3
.t3:
 call_ limits_folder, rax
 cmp edx, 0
 jl .no_t3
 mov [%$dir], rax
 mov r13d, edx
 call_ scratch, PLANS_size
 mov r14, rax
 xor r12d, r12d
.t3_file:
 cmp r12d, r13d
 jae .t3_read
 mov rax, [%$dir]
 mov rsi, [rax + r12 * 8]
 inc r12d
 inv PathFindExtensionW, rsi
 lw rdx, ".json"
 call_ wsame, rax
 test eax, eax
 jz .t3_file
 call_ limits_tail, rsi, WHOLE
 test rax, rax
 jz .t3_file
 mov edx, [r14 + PLANS.n]
 cmp edx, MOST_PLANS
 jae .t3_read
 imul edx, edx, PLAN_size
 lea rdx, [r14 + rdx + PLANS.items]
 call_ limits_t3, rax
 add [r14 + PLANS.n], eax
 jmp .t3_file
.t3_read:
 ; It reads all accounts together, so one that stayed behind was removed there.
 mov ecx, [r14 + PLANS.n]
 lea rsi, [r14 + PLANS.items]
 xor eax, eax
.newest:
 test ecx, ecx
 jz .dated
 cmp rax, [rsi + PLAN.seen]
 cmovl rax, [rsi + PLAN.seen]
 add rsi, PLAN_size
 dec ecx
 jmp .newest
.dated:
 sub rax, DAY_SECS
 mov [%$newest], rax
 call_ cfg_int, &t3_key, 1
 mov r15d, eax
 mov dword [rbx + PLANS.t3], 0
 mov r12d, [r14 + PLANS.n]
 lea rsi, [r14 + PLANS.items]
.t3_put:
 test r12d, r12d
 jz .no_t3
 mov rax, [%$newest]
 cmp [rsi + PLAN.seen], rax
 jle .t3_on
 inc dword [rbx + PLANS.t3]
 test r15d, r15d
 jz .t3_on
 call_ limits_put, rbx, rsi
.t3_on:
 add rsi, PLAN_size
 dec r12d
 jmp .t3_put
.no_t3:

 ; What the user names: files and addresses
 call_ cfg_get, &sources_key
 mov [%$sources], rax
 test rax, rax
 jz .found
 xor r12d, r12d
.source:
 call_ feeds_part, [%$sources], r12
 mov rsi, rax
 cmp word [rax], 0
 je .found
 lw rdx, "https://"
 call_ wstarts, rsi
 test eax, eax
 jz .file
 call feeds_utc
 mov r13, rax
 call_ limits_page, rsi
 jmp .text
.file:
 call_ limits_age, rsi
 mov r13, rax
 call_ limits_tail, rsi, WHOLE
.text:
 mov rcx, rax
 xor eax, eax
 test rcx, rcx
 jz .counted
 call_ limits_own, _, rsi, r13, rbx
.counted:
 mov [rbx + r12 * 4 + PLANS.own], eax
 inc r12d
 mov [rbx + PLANS.own_n], r12d
 cmp r12d, MOST_SOURCES
 jb .source

.found:
 call_ alloc, PLANS_size
 mov r12, rax
 call_ limits_order, rbx, r12
 lea rsi, [rbx + PLANS.t3]
 lea rdi, [r12 + PLANS.t3]
 mov ecx, (PLANS.items - PLANS.t3) / 4
 rep movsd
 mov rax, r12
 leave_
endproc

; --- what follows from them ---

; Where each account of PLANS rcx is shown → a dd each at rdx: SEAT_… Unless told otherwise, the first account of each of the first three
; services is on the bar.
proc limits_seats
 local %$makers
 begin
 mov rbx, rcx
 mov r14, rdx
 mov dword [%$makers], 0
 xor r12d, r12d
.next:
 cmp r12d, [rbx + PLANS.n]
 jae .out
 imul esi, r12d, PLAN_size
 lea rsi, [rbx + rsi + PLANS.items]
 ; Is there one of the same service before it?
 lea rdi, [rbx + PLANS.items]
.before:
 cmp rdi, rsi
 je .first
 call_ wsame, &rdi + PLAN.maker, &rsi + PLAN.maker
 test eax, eax
 jnz .later
 add rdi, PLAN_size
 jmp .before
.first:
 inc dword [%$makers]
 mov r13d, SEAT_BAR
 cmp dword [%$makers], 3
 jbe .told
.later:
 mov r13d, SEAT_PANEL
.told:
 call_ limits_told, &rsi + PLAN.id
 test eax, eax
 cmovns r13d, eax
 mov [r14 + r12 * 4], r13d
 inc r12d
 jmp .next
.out:
 leave_
endproc
; Where the user wants account rcx → eax: SEAT_…, or below nought when nothing was said.
; The setting `ai.accounts` looks like this: `claude>bar|codex>hidden`
proc limits_told
 begin
 mov rsi, rcx
 call wlen
 mov r12d, eax
 call_ cfg_get, &accounts_key
 mov rbx, rax
 test rax, rax
 jz .no
.part:
 cmp word [rbx], 0
 je .no
 mov rdi, rbx
.end:
 movzx eax, word [rdi]
 test eax, eax
 jz .ended
 cmp eax, '|'
 je .ended
 add rdi, 2
 jmp .end
.ended:
 ; Its name in front, all of it
 xor eax, eax
.letter:
 cmp eax, r12d
 jae .name
 mov dx, [rbx + rax * 2]
 cmp dx, [rsi + rax * 2]
 jne .on
 inc eax
 jmp .letter
.name:
 lea rbx, [rbx + rax * 2]
 cmp rbx, rdi
 jae .on
 cmp word [rbx], '>'
 jne .on
 mov rcx, rdi
 sub rcx, rbx               ; `>bar`, in bytes
 xor eax, eax
 cmp ecx, 4 * 2
 je .out
 mov eax, SEAT_PANEL
 cmp ecx, 6 * 2
 je .out
 mov eax, SEAT_HIDDEN
 cmp ecx, 7 * 2
 je .out
.on:
 mov rbx, rdi
 cmp word [rbx], 0
 je .no
 add rbx, 2
 jmp .part
.no:
 mov eax, -1
.out:
 leave_
endproc
; How much of LIMIT rcx is used at rdx (Unix seconds): after its reset nothing is → xmm0
global limits_used, limits_gone, limits_runs_out
limits_used:
 movss xmm0, [rcx + LIMIT.used]
 mov rax, [rcx + LIMIT.resets]
 test rax, rax
 jle .out
 cmp rdx, rax
 jl .out
 xorps xmm0, xmm0
.out:
 ret
; How much of the time of LIMIT rcx has gone by at rdx → xmm0: 0 to 1, below nought when nobody knows
limits_gone:
 lf xmm0, -1.0
 mov rax, [rcx + LIMIT.resets]
 sub rax, rdx
 jle .out
 mov r8, [rcx + LIMIT.length]
 cmp rax, r8
 jg .out
 cvtsi2ss xmm1, rax
 cvtsi2ss xmm2, r8
 divss xmm1, xmm2
 lf xmm0, 1.0
 subss xmm0, xmm1
.out:
 ret
; In how many seconds LIMIT rcx, at rdx, will be used up, if things go on like this and that is before its reset → rax, or -1
limits_runs_out:
 movss xmm0, [rcx + LIMIT.used]
 mov r8, [rcx + LIMIT.resets]
 sub r8, rdx                ; what is left of its time
 jle .no
 mov rax, [rcx + LIMIT.length]
 mov r9, rax
 sub r9, r8                 ; what has gone by
 ; The first moments of a window say little about the rest.
 cqo
 mov r10d, 20
 idiv r10
 cmp r9, rax
 jle .no
 lf xmm1, 1.0
 comiss xmm0, xmm1
 jbe .no
 cvtss2sd xmm0, xmm0
 ld_ xmm1, 100.0
 subsd xmm1, xmm0
 cvtsi2sd xmm2, r9
 mulsd xmm1, xmm2
 divsd xmm1, xmm0
 cvtsi2sd xmm2, r8
 ucomisd xmm1, xmm2
 jae .no
 cvttsd2si rax, xmm1
 test rax, rax
 jns .out
 xor eax, eax
.out:
 ret
.no:
 mov rax, -1
 ret
; What happened to a limit of which xmm0 was used and xmm1 is, in per cent → eax: 1 nearly used up, 2 fresh again, 0 nothing worth telling
global limits_turn
limits_turn:
 xor eax, eax
 lf xmm2, 90.0
 comiss xmm0, xmm2
 jae .was
 comiss xmm1, xmm2
 setae al
 ret
.was:
 mfop xmm0, mul, 0.5
 comiss xmm0, xmm1
 seta al
 add eax, eax
 ret
; The one limit that stands for all of PLAN rcx at rdx, as the settings want it → rax: LIMIT or 0, xmm0: how much of it is used
proc limits_main
 local %$used
 local %$whole
 begin
 mov rbx, rcx
 mov rsi, rdx
 lw rdx, "session"
 call_ limits_set, &number_key
 mov r12d, eax
 lw rdx, "week"
 call_ limits_set, &number_key
 lea r12d, [r12 + rax * 2]  ; 0 the fullest, 1 the shortest, 2 the one nearest to a week
 ; A limit on everything says more than one on a single model.
 mov ecx, [rbx + PLAN.n]
 lea rdi, [rbx + PLAN.limits]
 xor eax, eax
.label:
 test ecx, ecx
 jz .labels
 cmp word [rdi + LIMIT.label], 0
 je .unnamed
 add rdi, LIMIT_size
 dec ecx
 jmp .label
.unnamed:
 inc eax
.labels:
 mov [%$whole], eax
 mov dword [%$used], 0
 xor r13d, r13d             ; the best so far
 mov r14d, [rbx + PLAN.n]
 lea rdi, [rbx + PLAN.limits]
.next:
 test r14d, r14d
 jz .done
 cmp dword [%$whole], 0
 je .take
 cmp word [rdi + LIMIT.label], 0
 jne .on
.take:
 mov rcx, rdi
 mov rdx, rsi
 call limits_used
 test r13, r13
 jz .better
 mov rax, [rdi + LIMIT.length]
 mov rcx, [r13 + LIMIT.length]
 cmp r12d, 1
 je .shorter
 ja .week
 comiss xmm0, [%$used]
 jae .better
 jmp .on
.week:
 sub rax, WEEK
 mov r8, rax
 neg rax
 cmovs rax, r8
 sub rcx, WEEK
 mov r8, rcx
 neg rcx
 cmovs rcx, r8
.shorter:
 cmp rax, rcx
 jge .on
.better:
 movss [%$used], xmm0
 mov r13, rdi
.on:
 add rdi, LIMIT_size
 dec r14d
 jmp .next
.done:
 movss xmm0, [%$used]
 mov rax, r13
 leave_
endproc
; eax: 1 when the numbers are about what is used, 0 for what is left
proc limits_count_used
 begin
 lw rdx, "used"
 call_ limits_set, &count_key
 leave_
endproc
; xmm0 of one is used: what to show for that → xmm0
proc limits_shown
 local %$v
 begin
 movss [%$v], xmm0
 call limits_count_used
 movss xmm0, [%$v]
 test eax, eax
 jnz .out
 lf xmm0, 1.0
 subss xmm0, [%$v]
.out:
 leave_
endproc
; xmm0 of a hundred is used, in words: `42% left` → rax
proc limits_words
 begin
 mfop xmm0, div, 100.0
 call limits_shown
 call percent
 mov rbx, rax
 call limits_count_used
 test eax, eax
 mov rax, rbx
 jnz .out
 lw rdx, " left"
 call_ wjoin, rbx
.out:
 leave_
endproc
; What LIMIT rcx is on, in words → rax
proc limits_name
 begin
 lea r8, [rcx + LIMIT.label]
 cmp word [r8], 0
 jne .out
 mov rax, [rcx + LIMIT.length]
 lw r8, "Limit"
 test rax, rax
 jz .out
 xor edx, edx
 mov ecx, DAY_SECS
 div rcx
 lw r8, "Session"
 cmp rax, 1
 jbe .out
 lw r8, "Week"
 cmp rax, 10
 jbe .out
 lw r8, "Month"
.out:
 mov rax, r8
 leave_
endproc

; What the settings show of PLANS rcx
proc limits_tell
 begin
 mov rbx, rcx
 ; Room for all there can be, so that nobody reads behind the end while the number and the list do not fit together
 call_ alloc, MOST_PLANS * (ACCOUNT_size + 64)
 mov r12, rax
 xor esi, esi
.account:
 mov edi, esi
 shl edi, 5
 add rdi, r12
 imul eax, esi, PLAN_size
 lea r13, [rbx + rax + PLANS.items]
 lea rax, [r13 + PLAN.id]
 mov [rdi + ACCOUNT.id], rax
 lea rax, [r13 + PLAN.name]
 mov [rdi + ACCOUNT.name], rax
 lea rax, [r13 + PLAN.maker]
 mov [rdi + ACCOUNT.maker], rax
 mov eax, esi
 shl eax, 6
 lea r14, [r12 + rax + MOST_PLANS * ACCOUNT_size]
 mov [rdi + ACCOUNT.used], r14
 cmp esi, [rbx + PLANS.n]
 jae .on
 call feeds_utc
 call_ limits_main, r13, rax
 test rax, rax
 jz .on
 call limits_words
 call_ wcopy, r14, rax
.on:
 inc esi
 cmp esi, MOST_PLANS
 jb .account
 xchg [ai_accounts], r12
 call_ feeds_retire, r12
 mov eax, [rbx + PLANS.n]
 mov [ai_accounts_n], eax
 lea rax, [rbx + PLANS.own]
 mov [ai_found], rax
 mov eax, [rbx + PLANS.own_n]
 mov [ai_found_n], eax
 mov eax, [rbx + PLANS.t3]
 mov [ai_t3], eax
 mov eax, [rbx + PLANS.claude]
 mov [ai_claude], eax
 leave_
endproc

; Says when a limit is nearly used up, and when it is back. rcx: what was known until now or 0, rdx: PLANS as they are
proc limits_warn
 local %$seats, 4 * MOST_PLANS
 local %$now
 local %$was
 local %$is
 local %$says
 local %$left
 begin
 mov rbx, rcx
 mov r12, rdx
 call feeds_utc
 mov [%$now], rax
 test rbx, rbx
 jz .out
 cmp qword [limits_say], 0
 je .out
 lw rcx, "ai.warn"
 call_ cfg_int, _, 1
 test eax, eax
 jz .out
 call_ limits_seats, r12, &%$seats
 xor esi, esi
.plan:
 cmp esi, [r12 + PLANS.n]
 jae .out
 lea rax, [%$seats]
 cmp dword [rax + rsi * 4], SEAT_HIDDEN
 je .plan_on
 imul edi, esi, PLAN_size
 lea rdi, [r12 + rdi + PLANS.items]
 lea r14, [rdi + PLAN.limits]
 mov r13d, [rdi + PLAN.n]
.limit:
 test r13d, r13d
 jz .plan_on
 call_ limits_same, rbx, rdi, r14
 test rax, rax
 jz .on
 mov rcx, rax
 mov rdx, [limits_seen]
 call limits_used
 movss [%$was], xmm0
 mov rcx, r14
 mov rdx, [%$now]
 call limits_used
 movss [%$is], xmm0
 movaps xmm1, xmm0
 movss xmm0, [%$was]
 call limits_turn
 test eax, eax
 jz .on
 mov r15d, eax
 call_ limits_name, r14
 mov [%$says], rax
 lw rdx, ": limit is back"
 cmp r15d, 2
 je .say
 lw rdx, ": "
 call_ wjoin, [%$says]
 mov [%$says], rax
 movss xmm0, [%$is]
 call limits_words
 call_ wjoin, [%$says], rax
 mov [%$says], rax
 mov rcx, [r14 + LIMIT.resets]
 sub rcx, [%$now]
 jle .nearly
 call feeds_span
 mov [%$left], rax
 lw rdx, ", resets in "
 call_ wjoin, [%$says]
 call_ wjoin, rax, [%$left]
 mov [%$says], rax
.nearly:
 lw rdx, ": limit nearly used up"
.say:
 call_ wjoin, &rdi + PLAN.name
 mov rcx, rax
 mov rdx, [%$says]
 call [limits_say]
.on:
 add r14, LIMIT_size
 dec r13d
 jmp .limit
.plan_on:
 inc esi
 jmp .plan
.out:
 mov rax, [%$now]
 mov [limits_seen], rax
 leave_
endproc
; In PLANS rcx: what LIMIT r8 of PLAN rdx was → rax: a LIMIT, or 0
proc limits_same
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov rdi, r8
 mov r12d, [rbx + PLANS.n]
 add rbx, PLANS.items
.plan:
 test r12d, r12d
 jz .no
 call_ wsame, &rbx + PLAN.id, &rsi + PLAN.id
 test eax, eax
 jnz .account
 add rbx, PLAN_size
 dec r12d
 jmp .plan
.account:
 mov r12d, [rbx + PLAN.n]
 add rbx, PLAN.limits
.limit:
 test r12d, r12d
 jz .no
 mov rax, [rbx + LIMIT.length]
 cmp rax, [rdi + LIMIT.length]
 jne .on
 call_ wsame, &rbx + LIMIT.label, &rdi + LIMIT.label
 test eax, eax
 mov rax, rbx
 jnz .out
.on:
 add rbx, LIMIT_size
 dec r12d
 jmp .limit
.no:
 xor eax, eax
.out:
 leave_
endproc

; --- the worker ---

; eax: 1 when somebody can see the numbers: the panel is open, or the island is on the bar
proc limits_wanted
 begin
 mov eax, [limits_open]
 test eax, eax
 jnz .out
 call_ cfg_get, &order_key
 mov rsi, rax
 test rax, rax
 mov eax, 1                 ; it is there until the user says otherwise
 jz .out
 xor ebx, ebx
.part:
 call_ feeds_part, rsi, rbx
 cmp word [rax], 0
 je .no
 inc ebx
 lw rdx, "ai"
 call_ wsame, rax
 test eax, eax
 jz .part
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
proc limits_worker
 local %$due
 local %$sum
 local %$mark
 local %$forced
 begin
 mov qword [%$due], 0
 mov qword [%$sum], 0
 call pool_mark
 mov [%$mark], rax
.turn:
 call limits_wanted
 test eax, eax
 jz .rest
 ; Another value of a setting lies at another place, so the places tell whether anything was changed.
 xor esi, esi
 lea rdi, [all_keys]
.key:
 mov rcx, [rdi]
 test rcx, rcx
 jz .keys
 call cfg_get
 rol rsi, 7
 xor rsi, rax
 add rdi, 8
 jmp .key
.keys:
 xor eax, eax
 cmp rsi, [%$sum]
 setne al
 mov [%$forced], rax
 mov [%$sum], rsi
 xor r12d, r12d
 xchg [limits_look], r12d
 inv GetTickCount64
 cmp rax, [%$due]
 jae .read
 mov ecx, r12d
 or ecx, [%$forced]
 jz .rest
.read:
 add rax, LIMITS_EVERY
 mov [%$due], rax
 call_ limits_collect, r12
 mov rbx, rax
 call_ limits_warn, [limits_now], rbx
 mov rdi, [limits_now]
 test rdi, rdi
 jz .new
 cmp qword [%$forced], 0
 jne .new
 mov rsi, rbx
 mov ecx, PLANS_size / 8
 repe cmpsq
 jne .new
 call_ free_, rbx
 jmp .told
.new:
 mov rcx, rbx
 call limits_tell
 xchg [limits_now], rbx
 call_ feeds_retire, rbx
.told:
 ; Also with the same numbers: a minute has passed, so limits may have started again.
 call_ changed, TP_FEEDS | TP_BAR
.rest:
 call_ pool_drain, [%$mark]
 inv WaitForSingleObject, [limits_event], 5000
 jmp .turn
 leave_
endproc
; Called by `feeds_begin`
proc limits_begin
 begin
 call ai_begin
 inv CreateEventW, 0, 0, 0, 0
 mov [limits_event], rax
 call_ spawn, &limits_worker, 0
 leave_
endproc
