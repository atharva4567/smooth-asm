; What Start finds for what was typed: a sum, apps, open windows, pages of the settings, the web.
%include "macros.inc"
%include "search.inc"
%include "model.inc"
extern calc, calc_show, score, as_url, encode, wkeep, wlen, wjoin, free_, list_wins, wins, wins_n

MOST_HITS equ 16
section .bss
kept: resq 64               ; texts made for the hits of now
kept_n: resd 1
one: resb HIT_size

section .text
; Text rcx for as long as these hits last → rax
proc hold
 begin
 cmp dword [kept_n], 64
 jae .out
 call wkeep
 mov ecx, [kept_n]
 inc dword [kept_n]
 lea rdx, [kept]
 mov [rdx + rcx * 8], rax
.out:
 leave_
endproc

; Puts the hit in `one` where it belongs: the best first, and of two equally good ones the shorter.
proc add_hit
 local %$n
 begin
 mov ebx, [hits_n]
 call_ wlen, [one + HIT.title]
 mov [%$n], rax
.up:
 test ebx, ebx
 jz .place
 imul eax, ebx, HIT_size
 lea rsi, [hits - HIT_size]
 add rsi, rax
 mov rax, [one + HIT.score]
 cmp rax, [rsi + HIT.score]
 jl .place
 jg .move
 call_ wlen, [rsi + HIT.title]
 cmp [%$n], rax
 jge .place
.move:
 cmp ebx, MOST_HITS
 jae .gone
 lea rdi, [rsi + HIT_size]
 mov ecx, HIT_size / 8
 rep movsq
.gone:
 dec ebx
 jmp .up
.place:
 cmp ebx, MOST_HITS
 jae .out
 imul eax, ebx, HIT_size
 lea rdi, [hits]
 add rdi, rax
 lea rsi, [one]
 mov ecx, HIT_size / 8
 rep movsq
 cmp dword [hits_n], MOST_HITS
 jae .out
 inc dword [hits_n]
.out:
 leave_
endproc
; hit_ title, sub, kind, record, icon, act, data, score: any registers or numbers but rax
%macro hit_ 8
%macro %%put 2
%ifidn %2, 0
 mov qword [one + %1], 0
%else
 mov [one + %1], %2
%endif
%endmacro
 %%put HIT.title, %1
 %%put HIT.sub, %2
 lw rax, %3
 mov [one + HIT.kind], rax
 %%put HIT.rec, %4
 mov dword [one + HIT.glyph], %5
 mov dword [one + HIT.act], %6
 %%put HIT.data, %7
 mov [one + HIT.score], %8
 call add_hit
%endmacro

; Looks for what is in `typed`.
proc find
 begin
 mov dword [hits_n], 0
 mov dword [chosen], 0
.free:
 mov eax, [kept_n]
 test eax, eax
 jz .begin
 dec eax
 mov [kept_n], eax
 lea rcx, [kept]
 mov rcx, [rcx + rax * 8]
 call free_
 jmp .free
.begin:
 lea r12, [typed]
.space:
 cmp word [r12], ' '
 jne .some
 add r12, 2
 jmp .space
.some:
 cmp word [r12], 0
 je .out
 call_ hold, r12
 mov r12, rax

 call_ calc, r12
 test eax, eax
 jz .apps
 call calc_show
 call_ hold, rax
 mov r13, rax
 mov ecx, 1000
 hit_ r13, r12, "Result", 0, 0xE8EF, A_COPY, r13, rcx
.apps:
 mov rbx, [apps]
 mov esi, [apps_n]
.app:
 test esi, esi
 jz .pages
 call_ score, r12, [rbx + REC.name]
 mov rcx, NO_MATCH
 cmp rax, rcx
 je .next_app
 ; Something already open or pinned is more likely to be meant.
 mov rcx, rax
 lea rdx, [tasks]
 mov edi, [tasks_n]
.known:
 test edi, edi
 jz .new
 cmp [rdx + TASK.rec], rbx
 je .open
 add rdx, TASK_size
 dec edi
 jmp .known
.open:
 add rcx, 25
.new:
 mov rdx, [rbx + REC.name]
 hit_ rdx, 0, "App", rbx, 0, A_LAUNCH, rbx, rcx
.next_app:
 add rbx, REC_size
 dec esi
 jmp .app
.pages:
 lea rbx, [pages]
.page:
 mov r13, [rbx]
 test r13, r13
 jz .windows
 call_ score, r12, r13
 mov rcx, NO_MATCH
 cmp rax, rcx
 je .next_page
 lea rcx, [rax - 45]
 mov r8d, [rbx + 16]
 mov rdx, [rbx + 8]
 lw r9, "Windows settings"
 hit_ r13, r9, "Settings", 0, r8d, A_OPEN, rdx, rcx
.next_page:
 add rbx, 24
 jmp .page
.windows:
 call_ wlen, r12
 cmp eax, 3
 jb .web
 call list_wins
 lea rbx, [wins]
 mov esi, [wins_n]
.window:
 test esi, esi
 jz .web
 call_ score, r12, &rbx + WIN.title
 cmp rax, 100
 jle .next_window
 lea rdi, [rax - 70]
 call_ hold, &rbx + WIN.title
 mov rdx, rax
 mov r8, [rbx + WIN.rec]
 mov r9, [r8 + REC.name]
 mov r10, [rbx + WIN.hwnd]
 hit_ rdx, r9, "Open window", r8, 0, A_WINDOW, r10, rdi
.next_window:
 add rbx, WIN_size
 dec esi
 jmp .window
.web:
 call_ as_url, r12
 test rax, rax
 jz .search
 call_ hold, rax
 mov rdx, rax
 mov ecx, 940
 lw r9, "Open in the browser"
 hit_ r12, r9, "Web", 0, 0xE774, A_OPEN, rdx, rcx
.search:
 lw rdx, "https://www.google.com/search?q="
 call_ encode, r12
 call_ hold, rax
 mov rdx, rax
 mov ecx, 40
 lw r9, "Search with Google"
 hit_ r12, r9, "Web", 0, 0xE774, A_OPEN, rdx, rcx
.out:
 leave_
endproc

section .rdata
align 8
%macro page 3
 dq %%a, %%b, %3
[section .texts2 rdata align=2]
%%a: dw __utf16__(%1), 0
%%b: dw __utf16__(%2), 0
__?SECT?__
%endmacro
section .pages rdata align=8
pages:
 page "Display", "ms-settings:display", 0xE7F4
 page "Sound", "ms-settings:sound", 0xE7F5
 page "Bluetooth and devices", "ms-settings:bluetooth", 0xE702
 page "Wi-Fi", "ms-settings:network-wifi", 0xE701
 page "Network and internet", "ms-settings:network", 0xE968
 page "Wallpaper", "ms-settings:personalization-background", 0xE8B9
 page "Colours", "ms-settings:personalization-colors", 0xE771
 page "Installed apps", "ms-settings:appsfeatures", 0xE71D
 page "Default apps", "ms-settings:defaultapps", 0xE71D
 page "Startup apps", "ms-settings:startupapps", 0xE71D
 page "Windows Update", "ms-settings:windowsupdate", 0xE777
 page "Power and sleep", "ms-settings:powersleep", 0xE7E8
 page "Storage", "ms-settings:storagesense", 0xEDA2
 page "Mouse", "ms-settings:mousetouchpad", 0xE713
 page "Keyboard", "ms-settings:easeofaccess-keyboard", 0xE765
 page "Language and region", "ms-settings:regionlanguage", 0xE774
 page "Date and time", "ms-settings:dateandtime", 0xE823
 page "Printers and scanners", "ms-settings:printers", 0xE8A5
 page "Accounts", "ms-settings:yourinfo", 0xE77B
 page "Privacy and security", "ms-settings:privacy", 0xEA18
 page "Windows Security", "windowsdefender:", 0xEA18
 page "Night light", "ms-settings:nightlight", 0xF08C
 page "Taskbar", "ms-settings:taskbar", 0xE71D
 page "About this PC", "ms-settings:about", 0xE946
 dq 0
