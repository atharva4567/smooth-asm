; What the clicks in the settings do, the lists they change, starting with Windows, and the welcome of the first run.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "settings.inc"
extern p_area, p_icon, alloc, scratch, wlen, wcopy, wsame, wstarts, wfind, wjoin, open, panel_top
extern cfg_get, cfg_int, cfg_set, cfg_put_int, put
extern settings_page, settings_rows, settings_mark, settings_para, settings_choices, settings_r_theme, settings_r_size, settings_r_replace
extern town_search, towns, towns_n, ai_accounts, ai_accounts_n, ai_t3, ai_claude

ISLES equ 11

section .bss
alignb 8
global settings_f_name, settings_f_font, settings_f_github, settings_f_town, settings_f_calendar, settings_f_limits, settings_auto_on, settings_said, settings_said_at
settings_f_name: resb FIELD_size
settings_f_font: resb FIELD_size
settings_f_github: resb FIELD_size
settings_f_town: resb FIELD_size
settings_f_calendar: resb FIELD_size
settings_f_limits: resb FIELD_size
settings_said: resq 1                ; what went wrong, and at which FIELD or place it is told
settings_said_at: resq 1
town_timer: resq 1
opened: resd 1
settings_auto_on: resd 1             ; starts with Windows
welcome_step: resd 1

panel_ welcome, TP_SETTINGS, MIDDLE, 28.0

section .data
align 8
; The islands by their written names; settings_order counts them like this.
isles:
 at_ "status"
 at_ "pill"
 at_ "apps"
 at_ "memory"
 at_ "cpu"
 at_ "disk"
 at_ "network"
 at_ "ai"
 at_ "github"
 at_ "screen-time"
 at_ "wallpaper"
; Fields that hold a setting: FIELD, its name, 1 when only the name of a user counts
kept:
 dq settings_f_name
 at_ "general.name"
 dq 0
 dq settings_f_font
 at_ "look.font"
 dq 0
 dq settings_f_github
 at_ "feeds.github"
 dq 1
KEPT equ ($ - kept) / 24
seats:
 at_ "bar"
 at_ "panel"
 at_ "hidden"

section .rdata
align 2
nothing: dw 0
; Of this program only; the other Smooth has its own.
wide run_key, W("Software\Microsoft\Windows\CurrentVersion\Run")
; Task Manager's switch for it
wide approved_key, W("Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run")
wide run_name, W("SmoothAsm")
HKCU equ 0xffffffff80000001

; --- lists: parts with `|` between them ---

; Part edx of list rcx (or 0) → rax: until the end of the turn, 0 when there are not so many
proc settings_item
 begin
 mov rsi, rcx
 mov ebx, edx
 test rsi, rsi
 jz .none
 cmp word [rsi], 0
 je .none
.skip:
 test ebx, ebx
 jz .here
 call_ wfind, rsi, '|'
 test rax, rax
 jz .none
 lea rsi, [rax + 2]
 dec ebx
 jmp .skip
.here:
 extern settings_until
 call_ settings_until, rsi, '|'
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; Which part of list rcx is rdx → eax, -1 for none
proc settings_find
 begin
 mov rsi, rcx
 mov rdi, rdx
 xor ebx, ebx
.next:
 call_ settings_item, rsi, rbx
 test rax, rax
 jz .none
 call_ wsame, rax, rdi
 test eax, eax
 jnz .out
 inc ebx
 jmp .next
.none:
 mov ebx, -1
.out:
 mov eax, ebx
 leave_
endproc
; List rcx with rdx at its end → rax
proc settings_add
 begin
 mov rsi, rdx
 mov rax, rdx
 test rcx, rcx
 jz .out
 cmp word [rcx], 0
 je .out
 lw rdx, "|"
 call wjoin
 call_ wjoin, rax, rsi
.out:
 leave_
endproc
; List rcx without part edx → rax
proc settings_without
 begin
 mov rsi, rcx
 mov r12d, edx
 xor ebx, ebx
 lea rdi, [nothing]
.next:
 call_ settings_item, rsi, rbx
 test rax, rax
 jz .out
 cmp ebx, r12d
 je .on
 call_ settings_add, rdi, rax
 mov rdi, rax
.on:
 inc ebx
 jmp .next
.out:
 mov rax, rdi
 leave_
endproc
; Setting rcx, a list, gets rdx unless it has it.
proc settings_put_in
 begin
 mov rbx, rcx
 mov rsi, rdx
 call cfg_get
 mov rdi, rax
 test rax, rax
 jz .add
 call_ settings_find, rax, rsi
 test eax, eax
 jns .out
.add:
 call_ settings_add, rdi, rsi
 call_ cfg_set, rbx, rax
.out:
 leave_
endproc

; --- the order of the bar ---

; The number of island rcx → eax, -1 when there is none of that name
proc settings_isle
 begin
 mov rsi, rcx
 lea rdi, [isles]
 xor ebx, ebx
.next:
 call_ wsame, rsi, [rdi + rbx * 8]
 test eax, eax
 jnz .out
 inc ebx
 cmp ebx, ISLES
 jb .next
 mov ebx, -1
.out:
 mov eax, ebx
 leave_
endproc
; Where byte dl is among the first r8d bytes at rcx → eax, -1 for nowhere. Changes only rax.
settings_byte:
 xor eax, eax
.next:
 cmp eax, r8d
 jae .no
 cmp [rcx + rax], dl
 je .out
 inc eax
 jmp .next
.no:
 mov eax, -1
.out:
 ret
; The islands on the bar from left to right, a byte each (see `isles`), at rcx, which has room for 16 → eax: how many.
; Whatever was written, the pill, the apps and the clock are among them and nothing is there twice.
proc settings_order
 begin
 mov rdi, rcx
 lw rcx, "bar.order"
 call cfg_get
 mov rsi, rax
 test rax, rax
 jnz .set
 lw rsi, "disk|memory|cpu|status|pill|apps|ai"
.set:
 xor ebx, ebx
 xor r12d, r12d
.next:
 call_ settings_item, rsi, rbx
 test rax, rax
 jz .listed
 inc ebx
 call_ settings_isle, rax
 test eax, eax
 js .next
 mov r13d, eax
 mov rcx, rdi
 mov edx, eax
 mov r8d, r12d
 call settings_byte
 test eax, eax
 jns .next
 mov [rdi + r12], r13b
 inc r12d
 jmp .next
.listed:
 mov edx, 1                 ; the pill, in the middle
 mov r9d, r12d
 shr r9d, 1
 call .must
 xor edx, edx               ; the clock, at the beginning
 xor r9d, r9d
 call .must
 mov edx, 2                 ; the apps, at the end
 mov r9d, r12d
 call .must
 mov eax, r12d
 leave_
; Island dl goes to place r9d if it is nowhere.
.must:
 mov rcx, rdi
 mov r8d, r12d
 call settings_byte
 test eax, eax
 jns .there
 mov eax, r12d
.shift:
 cmp eax, r9d
 jbe .put
 mov cl, [rdi + rax - 1]
 mov [rdi + rax], cl
 dec eax
 jmp .shift
.put:
 mov [rdi + rax], dl
 inc r12d
.there:
 ret
endproc
; Writes that order down: rcx the bytes, edx how many
proc settings_order_set
 begin
 mov rsi, rcx
 mov edi, edx
 xor ebx, ebx
 lea rax, [nothing]
.next:
 cmp ebx, edi
 jae .out
 movzx edx, byte [rsi + rbx]
 lea rcx, [isles]
 call_ settings_add, rax, [rcx + rdx * 8]
 inc ebx
 jmp .next
.out:
 lw rcx, "bar.order"
 call_ cfg_set, _, rax
 leave_
endproc
; eax: 1 when island rcx is on the bar
proc settings_has
 local %$order, 16
 begin
 call settings_isle
 mov ebx, eax
 call_ settings_order, &%$order
 mov r8d, eax
 mov edx, ebx
 lea rcx, [%$order]
 call settings_byte
 not eax
 shr eax, 31
 leave_
endproc
; Puts island rcx in front of island rdx; 0: at the end. For dragging along the bar and for switching one on.
proc settings_move
 local %$old, 16
 local %$new, 16
 begin
 mov rsi, rdx
 call settings_isle
 mov ebx, eax
 test eax, eax
 js .out
 mov edi, -1
 test rsi, rsi
 jz .order
 call_ settings_isle, rsi
 mov edi, eax
 cmp edi, ebx
 je .out
.order:
 call_ settings_order, &%$old
 mov r12d, eax
 xor esi, esi
 xor r13d, r13d
.next:
 cmp esi, r12d
 jae .end
 movzx eax, byte [%$old + rsi]
 inc esi
 cmp eax, ebx
 je .next
 cmp eax, edi
 jne .other
 mov [%$new + r13], bl
 inc r13d
 mov edi, -2                ; it has its place
.other:
 mov [%$new + r13], al
 inc r13d
 jmp .next
.end:
 cmp edi, -2
 je .placed
 mov [%$new + r13], bl
 inc r13d
.placed:
 cmp r13d, r12d
 jne .write
 lea rsi, [%$old]
 lea rdi, [%$new]
 mov ecx, r12d
 repe cmpsb
 je .out
.write:
 call_ settings_order_set, &%$new, r13
.out:
 leave_
endproc
; Switches island rcx on, or off when it is on. The pill, the apps and the clock are the bar itself and stay.
proc settings_island_flip
 local %$order, 16
 begin
 mov rsi, rcx
 call settings_isle
 cmp eax, 3
 jb .out
 cmp eax, ISLES
 jae .out
 mov ebx, eax
 call_ settings_order, &%$order
 mov edi, eax
 mov r8d, eax
 mov edx, ebx
 lea rcx, [%$order]
 call settings_byte
 test eax, eax
 js .on
.close:
 lea ecx, [rax + 1]
 cmp ecx, edi
 jae .gone
 mov dl, [%$order + rcx]
 mov [%$order + rax], dl
 mov eax, ecx
 jmp .close
.gone:
 lea edx, [rdi - 1]
 call_ settings_order_set, &%$order
 jmp .out
.on:
 call_ settings_move, rsi, 0
.out:
 leave_
endproc

; --- accounts with limits ---

; Where account ecx is shown → eax: 0 on the bar, 1 in the panel, 2 nowhere. Unless told otherwise, the first account of each of the
; first three makers is on the bar.
proc settings_seat
 local %$list
 local %$id
 begin
 mov ebx, ecx
 shl ecx, 5
 mov rax, [ai_accounts]
 mov rax, [rax + rcx + ACCOUNT.id]
 mov [%$id], rax
 lw rcx, "ai.accounts"
 call cfg_get
 mov [%$list], rax
 xor esi, esi
.part:
 call_ settings_item, [%$list], rsi
 test rax, rax
 jz .unsaid
 inc esi
 call_ settings_rest, rax, [%$id]
 test rax, rax
 jz .part
 mov rdi, rax
 xor r12d, r12d
.name:
 lea rdx, [seats]
 call_ wsame, rdi, [rdx + r12 * 8]
 test eax, eax
 jnz .said
 inc r12d
 cmp r12d, 3
 jb .name
 jmp .part
.said:
 mov eax, r12d
 jmp .out
.unsaid:
 xor esi, esi               ; accounts looked at
 xor edi, edi               ; makers seen
.account:
 mov r13d, 1                ; the first of its maker, until one is found before it
 xor r12d, r12d
.before:
 cmp r12d, esi
 jae .looked
 mov ecx, r12d
 call .maker
 mov r14, rax
 mov ecx, esi
 call .maker
 call_ wsame, r14, rax
 test eax, eax
 jnz .again
 inc r12d
 jmp .before
.again:
 xor r13d, r13d
.looked:
 add edi, r13d
 cmp esi, ebx
 je .last
 inc esi
 jmp .account
.last:
 xor eax, eax
 test r13d, r13d
 jz .panel
 cmp edi, 3
 jbe .out
.panel:
 mov eax, 1
.out:
 leave_
.maker:
 shl ecx, 5
 mov rax, [ai_accounts]
 mov rax, [rax + rcx + ACCOUNT.maker]
 ret
endproc
; What follows `rdx>` in rcx → rax, 0 when it begins in another way
proc settings_rest
 begin
 mov rsi, rcx
 mov rdi, rdx
 call_ wstarts, rsi, rdi
 test eax, eax
 jz .out
 call_ wlen, rdi
 lea rdx, [rsi + rax * 2 + 2]
 xor eax, eax
 cmp word [rdx - 2], '>'
 cmove rax, rdx
.out:
 leave_
endproc
; Account ecx is to be shown at edx.
proc settings_seat_set
 local %$id
 local %$list
 begin
 mov r12d, edx
 shl ecx, 5
 mov rax, [ai_accounts]
 mov rax, [rax + rcx + ACCOUNT.id]
 mov [%$id], rax
 lw rcx, "ai.accounts"
 call cfg_get
 mov [%$list], rax
 lea rdi, [nothing]
 xor ebx, ebx
.next:
 call_ settings_item, [%$list], rbx
 test rax, rax
 jz .add
 inc ebx
 mov rsi, rax
 call_ settings_rest, rsi, [%$id]
 test rax, rax
 jnz .next
 call_ settings_add, rdi, rsi
 mov rdi, rax
 jmp .next
.add:
 lw rdx, ">"
 call_ wjoin, [%$id]
 lea rdx, [seats]
 call_ wjoin, rax, [rdx + r12 * 8]
 call_ settings_add, rdi, rax
 lw rcx, "ai.accounts"
 call_ cfg_set, _, rax
 leave_
endproc

; --- texts ---

; Text rcx without the space around it → rax. Signs that are no letters count as space: a setting is one line.
proc settings_trim
 begin
 mov rsi, rcx
.front:
 movzx eax, word [rsi]
 test eax, eax
 jz .copy
 cmp eax, ' '
 jbe .space
 cmp eax, 0xa0
 jne .copy
.space:
 add rsi, 2
 jmp .front
.copy:
 call_ settings_until, rsi, 0
 mov rbx, rax
 call_ wlen, rbx
 xor ecx, ecx
.line:
 cmp ecx, eax
 jae .back
 cmp word [rbx + rcx * 2], ' '
 jae .letter
 mov word [rbx + rcx * 2], ' '
.letter:
 inc ecx
 jmp .line
.back:
 test eax, eax
 jz .out
 mov dx, [rbx + rax * 2 - 2]
 cmp dx, ' '
 je .cut
 cmp dx, 0xa0
 jne .out
.cut:
 dec eax
 mov word [rbx + rax * 2], 0
 jmp .back
.out:
 mov rax, rbx
 leave_
endproc
; The user's name in rcx, which may be the address of a profile → rax. Changes the text.
proc settings_profile
 begin
 mov rbx, rcx
 call wlen
.end:
 test eax, eax
 jz .out
 cmp word [rbx + rax * 2 - 2], '/'
 jne .last
 dec eax
 mov word [rbx + rax * 2], 0
 jmp .end
.last:
 mov ecx, '/'
 call .after
 mov ecx, '@'
 call .after
.out:
 mov rax, rbx
 leave_
; rbx: what follows the last letter ecx in it
.after:
 mov rax, rbx
.next:
 movzx edx, word [rax]
 test edx, edx
 jz .there
 add rax, 2
 cmp edx, ecx
 cmove rbx, rax
 jmp .next
.there:
 ret
endproc
; The name of file rcx without its ending → rax
proc settings_stem
 begin
 mov rax, rcx
 mov rbx, rcx
.next:
 movzx edx, word [rax]
 test edx, edx
 jz .named
 add rax, 2
 cmp edx, '\'
 cmove rbx, rax
 cmp edx, '/'
 cmove rbx, rax
 jmp .next
.named:
 call_ settings_until, rbx, 0
 mov rbx, rax
 call_ wlen, rbx
.dot:
 test eax, eax
 jz .out
 dec eax
 jz .out                    ; a point in front belongs to the name
 cmp word [rbx + rax * 2], '.'
 jne .dot
 mov word [rbx + rax * 2], 0
.out:
 mov rax, rbx
 leave_
endproc
; The host of address rcx → rax; what follows may be a secret.
proc settings_host
 begin
 mov rbx, rcx
.next:
 movzx eax, word [rbx]
 test eax, eax
 jz .bare
 cmp dword [rbx], '/' | '/' << 16
 je .after
 add rbx, 2
 jmp .next
.bare:
 mov rbx, rcx
 jmp .host
.after:
 add rbx, 4
.host:
 call_ settings_until, rbx, '/'
 lw rdx, "/…"
 call_ wjoin, rax
 leave_
endproc
; Address rcx with its `|` written out, because that divides lists → rax
proc settings_plain_url
 begin
 mov rsi, rcx
 call wlen
 lea rcx, [rax * 3 + 1]
 add rcx, rcx
 call scratch
 mov rdi, rax
.next:
 movzx edx, word [rsi]
 add rsi, 2
 cmp edx, '|'
 jne .same
 mov dword [rdi], '%' | '7' << 16
 mov edx, 'C'
 add rdi, 4
.same:
 mov [rdi], dx
 add rdi, 2
 test edx, edx
 jnz .next
 leave_
endproc

; --- fields ---

; Fields that hold a setting take effect when they are left.
proc settings_commit
 begin
 cmp dword [opened], 0
 je .out
 lea rbx, [kept]
 mov esi, KEPT
.next:
 mov rcx, [rbx]
 cmp rcx, [field_on]
 je .on
 add rcx, FIELD.text
 call settings_trim
 cmp qword [rbx + 16], 0
 je .clean
 call_ settings_profile, rax
.clean:
 mov rdi, rax
 call_ cfg_get, [rbx + 8]
 lea rcx, [nothing]
 test rax, rax
 cmovz rax, rcx
 call_ wsame, rax, rdi
 test eax, eax
 jnz .on
 call_ cfg_set, [rbx + 8], rdi
.on:
 add rbx, 24
 dec esi
 jnz .next
.out:
 leave_
endproc
proc settings_open
 begin
 lea rbx, [kept]
 mov esi, KEPT
.next:
 call_ cfg_get, [rbx + 8]
 call_ field_set, [rbx], rax
 add rbx, 24
 dec esi
 jnz .next
 mov qword [settings_said_at], 0
 call autostart_get
 mov [settings_auto_on], eax
 mov dword [opened], 1
 leave_
endproc
proc settings_close
 begin
 call settings_leave
 call settings_commit
 mov dword [opened], 0
 call settings_no_timer
 leave_
endproc
; None of the fields here has the caret any more.
settings_leave:
 lea rax, [settings_f_name]
 mov rcx, [field_on]
 sub rcx, rax
 cmp rcx, FIELD_size * 6
 jae .out
 mov qword [field_on], 0
.out:
 ret
proc settings_no_timer
 begin
 mov rdx, [town_timer]
 test rdx, rdx
 jz .out
 mov qword [town_timer], 0
 inv KillTimer, 0, rdx
.out:
 leave_
endproc
; Somebody is writing the name of a town: look once there is a pause.
proc settings_town_typed
 begin
 call settings_no_timer
 inv SetTimer, 0, 0, 350, &settings_town_ask
 mov [town_timer], rax
 leave_
endproc
proc settings_town_ask
 begin
 call settings_no_timer
 call_ settings_trim, &settings_f_town + FIELD.text
 mov rbx, rax
 call_ wlen, rbx
 cmp eax, 2
 jb .out
 call_ town_search, rbx
.out:
 leave_
endproc
; Town ecx of those that were found is ours.
proc settings_town_set
 begin
 cmp ecx, [towns_n]
 jae .out
 mov ebx, ecx
 shl ebx, 5
 add rbx, [towns]
 mov rdi, [rbx]
 mov esi, 1
.next:
 call_ settings_add, rdi, [rbx + rsi * 8]
 mov rdi, rax
 inc esi
 cmp esi, 4
 jb .next
 mov dword [towns_n], 0
 call settings_leave
 call_ field_set, &settings_f_town, 0
 call settings_no_timer
 lw rcx, "weather.town"
 call_ cfg_set, _, rdi
.out:
 leave_
endproc
; Enter in FIELD rcx
proc settings_entered
 begin
 mov rbx, rcx
 lea rax, [settings_f_town]
 cmp rbx, rax
 je .town
 call_ settings_trim, &rbx + FIELD.text
 mov rsi, rax
 lea rax, [settings_f_calendar]
 cmp rbx, rax
 je .calendar
 lea rax, [settings_f_limits]
 cmp rbx, rax
 je .limits
 call settings_leave
 call settings_commit
 jmp .out
.town:
 call_ settings_town_set, 0
 jmp .out
.calendar:
 lw rdx, "webcal://"
 call_ wstarts, rsi
 test eax, eax
 jz .address
 lw rcx, "https://"
 call_ wjoin, _, &rsi + 18
 mov rsi, rax
.address:
 lw r12, "feeds.calendars"
 call .https
 test eax, eax
 jnz .add
 jmp .out
.limits:
 ; Explorer copies paths in quotes.
.quote:
 cmp word [rsi], '"'
 jne .open
 add rsi, 2
 jmp .quote
.open:
 call_ wlen, rsi
 test eax, eax
 jz .out
 cmp word [rsi + rax * 2 - 2], '"'
 jne .path
 mov word [rsi + rax * 2 - 2], 0
 jmp .open
.path:
 lw r12, "ai.sources"
 call .https
 test eax, eax
 jnz .add
 cmp qword [settings_said_at], 0
 jne .out
 inv GetFileAttributesW, rsi
 cmp eax, -1
 je .no_file
 test eax, 16
 jz .add
.no_file:
 lw rax, "There is no such file"
 jmp .say
.add:
 call settings_leave
 call_ field_set, rbx, 0
 call_ settings_plain_url, rsi
 call_ settings_put_in, r12, rax
.out:
 leave_
.say:
 mov [settings_said], rax
 mov [settings_said_at], rbx
 jmp .out
; eax: 1 when text rsi is an address that may be asked; says so when it is one that may not
.https:
 sub rsp, 40
 lw rdx, "https://"
 call_ wstarts, rsi
 test eax, eax
 jnz .answer
 lw rdx, "http://"
 call_ wstarts, rsi
 test eax, eax
 jz .answer
 lw rax, "Only addresses that start with https:// work"
 mov [settings_said], rax
 mov [settings_said_at], rbx
 xor eax, eax
.answer:
 add rsp, 40
 ret
endproc

; --- the acts ---

; ecx: act, rdx: data, xmm2: value of the slider → eax: what is to be done
proc settings_act
 local %$v
 begin
 mov ebx, ecx
 mov rsi, rdx
 movss [%$v], xmm2
 btr ebx, 15                ; A_SLIDE
 cmp ebx, A_TYPED
 je .typed
 mov qword [settings_said_at], 0
 cmp ebx, A_ENTERED
 je .entered
 call settings_commit
 cmp ebx, S_KEYS
 ja .numbered
 mov eax, ebx
 sub eax, S_PAGE
 jb .nothing
 lea rcx, [.acts]
 jmp [rcx + rax * 8]
.numbered:
 mov eax, ebx
 and eax, 0xff
 and ebx, -256
 cmp ebx, S_SEAT
 je .seat
 imul eax, ROW_size
 lea rdi, [settings_rows]
 add rdi, rax
 cmp ebx, S_PICK
 je .pick
 cmp ebx, S_DROP
 je .drop
.nothing:
 xor eax, eax
 jmp .out
.typed:
 cmp rsi, [settings_said_at]
 jne .told
 mov qword [settings_said_at], 0
.told:
 lea rax, [settings_f_town]
 cmp rsi, rax
 jne .paint
 call settings_town_typed
 jmp .paint
.entered:
 test rsi, rsi
 jz .nothing
 call_ settings_entered, rsi
 jmp .paint

.pick:
 mov rax, [rdi + ROW.data]
 shl esi, 4
 call_ cfg_set, [rdi + ROW.key], [rax + rsi + 8]
 jmp .paint
.drop:
 call_ cfg_get, [rdi + ROW.key]
 test rax, rax
 jz .paint
 call_ settings_without, rax, rsi
 call_ cfg_set, [rdi + ROW.key], rax
 jmp .paint
.seat:
 call_ settings_seat_set, rax, rsi
 jmp .paint

.page:
 call settings_leave
 call settings_commit
 mov [settings_page], esi
 call panel_top
 jmp .paint
.flip:
 call_ cfg_int, [rsi + ROW.key], dword [rsi + ROW.def]
 xor edx, edx
 test eax, eax
 setz dl
 call_ cfg_put_int, [rsi + ROW.key]
 jmp .paint
.island:
 call_ settings_island_flip, rsi
 jmp .paint
.tint:
 ; In hundredths, and only when it is another one: every change is written down.
 mf xmm0, [%$v], max, 0.0, min, 1.0
 mfop xmm0, mul, 65.0
 mfop xmm0, add, 30.0
 cvtss2si edi, xmm0
 lw rcx, "look.tint"
 mov rsi, rcx
 call_ cfg_int, _, 62
 cmp eax, edi
 je .nothing
 call_ cfg_put_int, rsi, rdi
 mov eax, PAINT
 jmp .out
.accent:
 lw rcx, "look.accent"
 call_ cfg_set, _, rsi
 jmp .paint
.town:
 call_ settings_town_set, rsi
 jmp .paint
.no_town:
 mov dword [towns_n], 0
 lw rcx, "weather.town"
 call_ cfg_set, _, &nothing
 jmp .paint
.autostart:
 mov ecx, [settings_auto_on]
 xor ecx, 1
 call autostart_set
 test eax, eax
 jnz .started
 lw rax, "That did not work"
 mov [settings_said], rax
 lea rax, [settings_auto_on]
 mov [settings_said_at], rax
.started:
 call autostart_get
 mov [settings_auto_on], eax
 jmp .paint
.folder:
 extern own_dir
 call own_dir
 call_ open, rax
 mov eax, SHUT
 jmp .out
.quit:
 inv DestroyWindow, [input_w] ; what comes with it is up to the core
 mov eax, SHUT
 jmp .out
.keys:
 call settings_keys
 xor edi, edi
 test eax, eax
 setz dil
 lw rcx, "general.win_key"
 call_ cfg_put_int, _, rdi
 lw rcx, "general.alt_tab"
 call_ cfg_put_int, _, rdi
.paint:
 mov eax, LAY                ; what can be clicked may lie elsewhere now
.out:
 leave_
section .data
align 8
; From S_PAGE on
.acts: dq .page, .flip, .island, .tint, .accent, .town, .no_town, .autostart, .paint, .folder, .quit, .keys
endproc
; eax: 1 when both the Windows key and Alt+Tab are ours
proc settings_keys
 begin
 lw rcx, "general.win_key"
 call_ cfg_int, _, 1
 mov ebx, eax
 lw rcx, "general.alt_tab"
 call_ cfg_int, _, 1
 test ebx, ebx
 cmovz eax, ebx
 test eax, eax
 setnz al
 movzx eax, al
 leave_
endproc

; --- starting with Windows ---

; eax: 1 when it does: the entry is there and Task Manager has not switched it off
proc autostart_get
 local %$b, 64
 local %$n
 begin
 mov dword [%$n], 0
 mov rbx, HKCU
 inv RegGetValueW, rbx, &run_key, &run_name, 2, 0, 0, &%$n
 test eax, eax
 jnz .no
 mov dword [%$n], 64
 inv RegGetValueW, rbx, &approved_key, &run_name, 8, 0, &%$b, &%$n
 test eax, eax
 jnz .yes
 cmp dword [%$n], 0
 je .yes
 test byte [%$b], 1
 jnz .no
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; ecx: whether it is to start with Windows → eax: 1 when that worked
proc autostart_set
 local %$b, 1100
 begin
 mov esi, ecx
 mov rbx, HKCU
 inv RegDeleteKeyValueW, rbx, &approved_key, &run_name
 test esi, esi
 jz .off
 mov word [%$b], '"'
 inv GetModuleFileNameW, 0, &%$b + 2, 520
 test eax, eax
 jz .no
 cmp eax, 520
 jae .no
 mov dword [%$b + 2 + rax * 2], '"'
 lea edi, [rax * 2 + 6]     ; with both quotes and the zero
 inv RegSetKeyValueW, rbx, &run_key, &run_name, 1, &%$b, rdi
 test eax, eax
 jz .yes
 jmp .no
.off:
 inv RegDeleteKeyValueW, rbx, &run_key, &run_name
 test eax, eax
 jz .yes
 cmp eax, 2                 ; it was not there
 je .yes
.no:
 xor eax, eax
 jmp .out
.yes:
 mov eax, 1
.out:
 leave_
endproc

; --- the first run: three short questions and nothing else ---

proc welcome_size
 begin
 ff [rcx], 520.0
 ff [rcx + 4], 400.0
 leave_
endproc
proc welcome_open
 begin
 mov dword [welcome_step], 0
 mov qword [settings_said_at], 0
 call autostart_get
 mov [settings_auto_on], eax
 leave_
endproc
proc welcome_close
 begin
 lw rbx, "general.welcomed"
 call_ cfg_int, rbx, 0
 test eax, eax
 jnz .out
 call_ cfg_put_int, rbx, 1
.out:
 leave_
endproc
; Enter goes on like the button.
proc welcome_act
 begin
 cmp ecx, S_STEP
 je .step
 cmp ecx, A_KEY
 jne .other
 xor eax, eax
 cmp edx, 13
 jne .out
 mov eax, SHUT
 mov edx, [welcome_step]
 inc edx
 cmp edx, 3
 jae .out
.step:
 mov [welcome_step], edx
 mov eax, LAY
 jmp .out
.other:
 call settings_act
.out:
 leave_
endproc
proc welcome_draw
 local %$a, 16
 local %$foot, 16
 local %$r, 16
 local %$next, 16
 begin
 mov ebx, [welcome_step]
 inset_ p_area, 34.0, 30.0, %$a
 cut bottom, %$a, 40.0, %$foot
 ; Which of the three this is
 xor esi, esi
 mf [%$r], [%$foot], add, 0.0
 mf [%$r + 4], [%$foot + 12], mul, 0.5, add, [%$foot + 4], sub, 3.5
 ff [%$r + 12], 7.0
.dot:
 cmp esi, ebx
 je .this
 ff [%$r + 8], 7.0
 fill_ &%$r, 3.5, &c_track
 mf [%$r], [%$r], add, 14.0
 jmp .dotted
.this:
 extern ui_gem
 ff [%$r + 8], 21.0
 lf xmm1, 3.5
 call_ ui_gem, &%$r, _, &c_accent
 mf [%$r], [%$r], add, 28.0
.dotted:
 inc esi
 cmp esi, 3
 jb .dot
 cut right, %$foot, 140.0, %$next
 lea rcx, [%$a]
 lea rax, [welcome_first]
 lea rdx, [welcome_looks]
 cmp ebx, 1
 cmove rax, rdx
 lea rdx, [welcome_depth]
 cmova rax, rdx
 call rax
 test ebx, ebx
 jz .on
 cut right, %$foot, 110.0, %$r
 inset_ %$r, 6.0, 0.0, %$r
 lw rsi, "Back"
 lea r9d, [rbx - 1]
 call_ ui_press, &%$r, rsi, S_STEP, _, 2, 0
.on:
 lw rsi, "Continue"
 mov edi, S_STEP
 lea r9d, [rbx + 1]
 cmp ebx, 2
 jb .button
 lw rsi, "Start"
 mov edi, A_CLOSE
.button:
 call_ ui_press, &%$next, rsi, rdi, _, 1, 0
 leave_
endproc
; What it is, and what there is to know before it begins. rcx: the rectangle there is
proc welcome_first
 local %$r, 16
 local %$i, 16
 local %$h
 begin
 mov rbx, rcx
 rect_ %$r, [rbx], [rbx + 4], 44.0, 44.0
 call_ settings_mark, &%$r
 cut top, rbx, 62.0, _
 cut top, rbx, 36.0, %$r
 lw rsi, "This is Smooth"
 text_ rsi, &%$r, 2600, 600, &c_text
 cut top, rbx, 6.0, _
 lw rsi, "A floating bar instead of the taskbar, and one pill in the middle that turns into whatever you need: music, search, notes, a timer."
 call_ settings_para, rsi, rbx, 1400, &c_dim
 mfop xmm0, add, 20.0
 movss [%$h], xmm0
 cut top, rbx, [%$h], _
 lea rsi, [.facts]
.next:
 cut top, rbx, 30.0, %$r
 cut left, %$r, 20.0, %$i
 call_ p_icon, [rsi], &%$i, 1500, &c_accent
 cut left, %$r, 12.0, _
 text_ [rsi + 8], &%$r, 1350, 400, &c_text
 add rsi, 16
 cmp qword [rsi], 0
 jne .next
 leave_
section .data
align 8
.facts:
 dq 0xE765
 at_ "Click the four dots for Start and search"
 dq 0xEA18
 at_ "No account, no tracking, everything stays on this PC"
 dq 0xE777
 at_ "Quit at any time and your taskbar comes back"
 dq 0
endproc
; A heading in rectangle rcx: title rdx, below it r8
proc welcome_head
 local %$r, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov rdi, r8
 cut top, rbx, 36.0, %$r
 text_ rsi, &%$r, 2400, 600, &c_text
 cut top, rbx, 24.0, %$r
 text_ rdi, &%$r, 1350, 400, &c_dim
 cut top, rbx, 18.0, _
 leave_
endproc
proc welcome_looks
 local %$r, 16
 begin
 mov rbx, rcx
 lw rdx, "How should it look?"
 lw r8, "You can change all of this later in settings."
 call welcome_head
 lea rsi, [settings_r_theme]
.next:
 cut top, rbx, 26.0, %$r
 text_ [rsi + ROW.title], &%$r, 1250, 600, &c_dim
 cut top, rbx, 42.0, %$r
 call_ settings_choices, &%$r, rsi
 cut top, rbx, 14.0, _
 lea rax, [settings_r_size]
 cmp rsi, rax
 mov rsi, rax
 jne .next
 leave_
endproc
proc welcome_depth
 begin
 mov rbx, rcx
 lw rdx, "How deep should it go?"
 lw r8, "Everything here can be undone with one click."
 call welcome_head
 lea rsi, [settings_r_replace]
 call_ cfg_int, [rsi + ROW.key], 1
 call_ welcome_row, rbx, rsi, rax, S_FLIP, rsi
 call settings_keys
 call_ welcome_row, rbx, &.keys, rax, S_KEYS, 0
 call_ welcome_row, rbx, &.auto, dword [settings_auto_on], S_AUTOSTART, 0
 leave_
section .data
align 8
.keys: row_ TOGGLE, "Windows key and Alt+Tab", "Open Start and the window switcher from here"
.auto: row_ TOGGLE, "Start with Windows", "Be there right after signing in"
endproc
; Takes a switch off rectangle rcx: ROW rdx, r8d: on, r9d: act, [fifth] its data
proc welcome_row
 local %$q, 16
 local %$r, 16
 begin
 mov rsi, rdx
 mov edi, r8d
 mov r12d, r9d
 cut top, rcx, 60.0, %$q
 inset_ %$q, 0.0, 4.0, %$q
 call_ ui_card, &%$q
 inset_ %$q, 16.0, 0.0, %$q
 copy_ %$r, %$q
 mf [%$r + 8], [%$q + 8], sub, 60.0
 mf [%$r + 4], [%$q + 4], add, 7.0
 ff [%$r + 12], 20.0
 text_ [rsi + ROW.title], &%$r, 1350, 600, &c_text
 mf [%$r + 4], [%$q + 4], add, 27.0
 ff [%$r + 12], 18.0
 text_ [rsi + ROW.sub], &%$r, 1200, 400, &c_dim
 call_ ui_toggle, &%$q, rdi, r12, [rbp + 48], [rsi + ROW.title]
 leave_
endproc

; --- for pictures ---

; The made-up day; `put` does not write it down.
proc settings_demo
 begin
 lw rcx, "bar.order"
 lw rdx, "wallpaper|github|cpu|memory|status|pill|apps|ai|disk"
 call put
 lw rcx, "bar.hidden_apps"
 lw rdx, "Hidden"
 call put
 lw rcx, "weather.town"
 lw rdx, "Kraków|Małopolskie, Polska|50|20"
 call put
 lea rax, [.accounts]
 mov [ai_accounts], rax
 mov dword [ai_accounts_n], 2
 mov dword [ai_t3], 2
 leave_
section .data
align 8
.accounts:
 at_ "claude"
 at_ "Claude"
 at_ "Claude"
 at_ "42% left"
 at_ "codex"
 at_ "Codex"
 at_ "Codex"
 at_ "19% left"
endproc
; demo_page name, number of the page
%macro demo_page 2
global settings_demo_%1
settings_demo_%1:
 mov dword [settings_page], %2
 jmp settings_demo
%endmacro
section .text
 demo_page general, 0
 demo_page look, 1
 demo_page bar, 2
 demo_page home, 3
 demo_page search, 4
 demo_page alerts, 5
 demo_page keys, 6
 demo_page ai, 7
 demo_page feeds, 8
 demo_page privacy, 9
 demo_page about, 10
global welcome_demo0, welcome_demo1, welcome_demo2
welcome_demo2:
 inc dword [welcome_step]
welcome_demo1:
 inc dword [welcome_step]
welcome_demo0:
 ret
