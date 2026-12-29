; Menus of a right click, and the small texts that appear when the pointer rests somewhere.
;
; A menu is filled by a procedure each time it opens; its acts go to `menu_to` when they are of
; somebody's own.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "glass.inc"
%define PANEL_OWN
%include "panel.inc"
%include "live.inc"
extern measure, spot, p_area, p_icon, wlen, wcopy, wjoin, wsame, open, shell_name, cfg_get, cfg_set, alloc, scratch, arrange, app_of, to_front
extern glass_new, glass_style, glass_move, fade_to, show, container, add_top, center_at, place_at
extern cfg_int, keyless, panel_act, panel_answer, panel_open, panel_on, panel_isle, pivot, zoom, input_w, settings_page, panel_settings, panel_windows, windows_for
MOST_LINES equ 24
struc LINE_
.glyph: resd 1
.kind: resd 1               ; 0 plain, 1 red, 2 between two groups, 3 a question
.label: resq 1
.act: resd 1
.pad: resd 1
.data: resq 1
endstruc

section .bss
global menu_to, menu_data, menu_on, tip_on, soft, shown_task
menu_to: resq 1
menu_data: resq 1
menu_rec: resq 1
tip_text: resq 1
lines: resb LINE__size * MOST_LINES
lines_n: resd 1
menu_on: resd 1
tip_on: resd 1
soft: resd 1                ; the panel was opened by resting on something and goes when the pointer does
alignb 8
shown_task: resb TASK_size  ; whose windows are shown; the list itself moves about

section .text
; Glass esi with a page ecx on it, painted by rdx, in the root of the overlay r12; xmm6, xmm7: its size
proc glass_page
 local %$draw
 local %$page
 begin
 mov [%$page], ecx
 mov [%$draw], rdx
 imul ebx, esi, GLASS_size
 lea rax, [glasses]
 add rbx, rax
 movaps xmm1, xmm6
 movaps xmm2, xmm7
 call_ glass_new, rbx, _, r12
 call_ glass_style, rbx
 call container
 mov rdi, rax
 call_ add_top, [rbx + GLASS.content], rdi
 follow rdi, "Offset", "Vector3(g.px - g.w * g.ax, g.py - g.h * g.ay, 0)"
 mov ecx, [%$page]
 call_ page_new, _, rdi, [%$draw]
 leave_
endproc
; rcx: root of the overlay, xmm1, xmm2: size of the overlay
proc menu_furnish
 begin 2
 mov r12, rcx
 movaps xmm6, xmm1
 movaps xmm7, xmm2
 mov esi, G_MENU
 call_ glass_page, P_MENU, &menu_draw
 mov esi, G_TIP
 call_ glass_page, P_TIP, &tip_draw
 leave_
endproc

; --- filling ---

; A line of kind r10d
line:
 mov eax, [lines_n]
 cmp eax, MOST_LINES
 jae .out
 inc dword [lines_n]
 imul eax, eax, LINE__size
 lea r11, [lines]
 add rax, r11
 mov [rax + LINE_.glyph], ecx
 mov [rax + LINE_.kind], r10d
 mov [rax + LINE_.label], rdx
 mov [rax + LINE_.act], r8d
 mov [rax + LINE_.data], r9
.out:
 ret
global menu_item, menu_bad, menu_line, menu_ask
; ecx: icon, rdx: label, r8d: act, r9: data
menu_item:
 xor r10d, r10d
 jmp line
menu_bad:
 mov r10d, 1
 jmp line
menu_line:
 mov r10d, 2
 jmp line
menu_ask:
 mov rdx, rcx
 xor r8d, r8d
 mov r10d, 3
 jmp line

; How large the menu is → rcx: width, height
proc menu_size
 local %$w
 begin
 mov r12, rcx
 mov dword [%$w], __float32__(120.0)
 mov dword [r12 + 4], __float32__(14.0)
 lea rbx, [lines]
 mov esi, [lines_n]
.next:
 test esi, esi
 jz .out
 cmp dword [rbx + LINE_.kind], 2
 jne .text
 mf [r12 + 4], [r12 + 4], add, 9.0
 jmp .on
.text:
 mov r8d, 400
 cmp dword [rbx + LINE_.kind], 3
 jne .weight
 mov r8d, 600
.weight:
 call_ measure, [rbx + LINE_.label], 1300, _
 cmp dword [rbx + LINE_.kind], 3
 jne .wide
 mfop xmm0, sub, 28.0
.wide:
 maxss xmm0, [%$w]
 movss [%$w], xmm0
 mf [r12 + 4], [r12 + 4], add, 34.0
.on:
 add rbx, LINE__size
 dec esi
 jmp .next
.out:
 mf xmm0, [%$w], min, 320.0
 roundss xmm0, xmm0, 2
 mfop xmm0, add, 68.0
 movss [r12], xmm0
 leave_
endproc
proc menu_draw
 local %$a, 16
 local %$r, 16
 local %$q, 16
 begin
 inset_ p_area, 7.0, 7.0, %$a
 lea rbx, [lines]
 mov esi, [lines_n]
.next:
 test esi, esi
 jz .out
 cmp dword [rbx + LINE_.kind], 2
 jne .text
 cut top, %$a, 9.0, %$r
 mf [%$r], [%$r], add, 8.0
 mf [%$r + 4], [%$r + 4], add, 4.0
 mf [%$r + 8], [%$r + 8], sub, 16.0
 ff [%$r + 12], 1.0
 fill_ &%$r, 0.0, &c_line
 jmp .on
.text:
 cut top, %$a, 34.0, %$r
 inset_ %$r, 11.0, 0.0, %$q
 cmp dword [rbx + LINE_.kind], 3
 jne .item
 text_ [rbx + LINE_.label], &%$q, 1300, 600, &c_text
 jmp .on
.item:
 ; It says its number; which act that is, is looked up at the click.
 mov eax, [lines_n]
 sub eax, esi
 mov r8, rax
 call_ spot, &%$r, A_MENU, _, [rbx + LINE_.label], __float32__(11.0)
 cut left, %$q, 16.0, %$r
 lea r12, [c_text]
 lea r9, [c_dim]
 cmp dword [rbx + LINE_.kind], 1
 jne .plain
 lea r12, [c_bad]
 mov r9, r12
.plain:
 mov ecx, [rbx + LINE_.glyph]
 call_ p_icon, _, &%$r, 1400, _
 cut left, %$q, 12.0, _
 text_ [rbx + LINE_.label], &%$q, 1300, 400, r12
.on:
 add rbx, LINE__size
 dec esi
 jmp .next
.out:
 leave_
endproc

; Opens the menu that procedure rcx fills, where the pointer is.
proc menu_open
 local %$r, 16
 local %$px, 16
 begin
 mov rbx, rcx
 mov dword [lines_n], 0
 mov qword [menu_to], 0
 call tip_off
 call rbx
 cmp dword [lines_n], 0
 je .out
 inv KillTimer, [input_w], T_MENU
 call_ menu_size, &%$r + 8
 movss xmm0, [mouse_x]
 movss xmm1, [mouse_y]
 mf xmm2, [sh], sub, 58.0
 comiss xmm1, xmm2
 jbe .beside
 ; Not over the bar
 mf xmm3, [%$r + 8], mul, 0.5
 subss xmm0, xmm3
 mf xmm1, [sh], sub, 62.0, sub, [%$r + 12]
 jmp .clamp
.beside:
 movaps xmm2, xmm1
 addss xmm2, [%$r + 12]
 mf xmm3, [sh], sub, 8.0
 comiss xmm2, xmm3
 jbe .clamp
 subss xmm1, [%$r + 12]
.clamp:
 mf xmm2, [sw], sub, [%$r + 8], sub, 8.0, max, 8.0
 mfop xmm0, max, 8.0
 minss xmm0, xmm2
 mfop xmm1, max, 8.0
 roundss xmm0, xmm0, 0
 roundss xmm1, xmm1, 0
 movss [%$r], xmm0
 movss [%$r + 4], xmm1
 copy_ PAGE_(P_MENU) + PAGE.r, %$r
 call_ in_pixels, &%$r, &%$px
 mf xmm2, [k], mul, 18.0
 call_ glass_move, &MENU_G, &%$px, _, 0
 mov dword [menu_on], 1
 call_ page_paint, P_MENU
 ; It opens from the pointer.
 mf xmm1, [mouse_x], mul, [k]
 mf xmm2, [mouse_y], mul, [k]
 call_ center_at, [MENU_G + GLASS.root]
 call_ zoom, &MENU_G, 1
 call clickable
 inv SetForegroundWindow, [input_w]
 inv SetFocus, [input_w]
 call_ cold, P_MENU
 call hover
.out:
 leave_
endproc
proc menu_close
 begin
 cmp dword [menu_on], 0
 je .out
 mov dword [menu_on], 0
 mov qword [PAGE_(P_MENU) + PAGE.r + 8], 0
 mov dword [PAGE_(P_MENU) + PAGE.view + VIEW.n], 0
 call_ zoom, &MENU_G, 0
 inv SetTimer, [input_w], T_MENU, 170, 0
 call clickable
.out:
 leave_
endproc
proc menu_gone
 begin
 cmp dword [menu_on], 0
 jne .out
 call_ show, [MENU_G + GLASS.root], 0
.out:
 leave_
endproc
; A click on line ecx
proc menu_pick
 begin
 cmp ecx, [lines_n]
 jae .out
 imul ebx, ecx, LINE__size
 lea rax, [lines]
 add rbx, rax
 mov esi, [rbx + LINE_.act]
 mov rdi, [rbx + LINE_.data]
 call menu_close
 cmp esi, A_OWN
 jb .core
 mov rax, [menu_to]
 test rax, rax
 jz .panel
 mov ecx, esi
 mov rdx, rdi
 call rax
 mov ecx, eax
 call panel_answer
 jmp .out
.panel:
 mov ecx, esi
 mov rdx, rdi
 call panel_act
 jmp .out
.core:
 test esi, esi
 jz .out
 mov ecx, esi
 mov rdx, rdi
 call act
.out:
 leave_
endproc

; --- the small text ---

proc tip_draw
 local %$q, 16
 begin
 inset_ p_area, 11.0, 0.0, %$q
 text_ [tip_text], &%$q, 1250, 400 | CENTER, &c_text
 leave_
endproc
; Text rcx above rectangle rdx (units)
proc tip_show
 local %$r, 16
 local %$px, 16
 begin
 mov [tip_text], rcx
 mov rbx, rdx
 call_ measure, _, 1250, 400
 mfop xmm0, min, 420.0
 mfop xmm0, add, 22.0
 roundss xmm0, xmm0, 2
 movss [%$r + 8], xmm0
 ff [%$r + 12], 30.0
 mfop xmm0, mul, -0.5
 mf xmm1, [rbx + 8], mul, 0.5, add, [rbx]
 addss xmm0, xmm1
 mf xmm1, [sw], sub, 8.0, sub, [%$r + 8]
 mfop xmm0, max, 8.0
 minss xmm0, xmm1
 roundss xmm0, xmm0, 0
 movss [%$r], xmm0
 mf xmm0, [rbx + 4], sub, 39.0
 comiss xmm0, [.least]
 jae .above
 mf xmm0, [rbx + 4], add, [rbx + 12], add, 9.0
.above:
 movss [%$r + 4], xmm0
 copy_ PAGE_(P_TIP) + PAGE.r, %$r
 call_ in_pixels, &%$r, &%$px
 mf xmm2, [k], mul, 11.0
 call_ glass_move, &TIP_G, &%$px, _, 0
 call_ page_paint, P_TIP
 mov qword [PAGE_(P_TIP) + PAGE.r + 8], 0
 call_ pivot, &TIP_G, &%$r, 1
 call_ zoom, &TIP_G, 1
 mov dword [tip_on], 1
 leave_
[section .rdata]
align 4
.least: dd 8.0
__?SECT?__
endproc
proc tip_off
 begin
 inv KillTimer, [input_w], T_TIP
 cmp dword [tip_on], 0
 je .out
 mov dword [tip_on], 0
 call_ show, [TIP_G + GLASS.root], 0
.out:
 leave_
endproc
; What the pointer is on has changed: SPOT rcx of page edx; rcx 0 for nothing. Later there may be a text about it.
proc tip_soon
 begin
 mov rbx, rcx
 mov esi, edx
 call tip_off
 cmp dword [menu_on], 0
 jne .out
 mov edi, 450
 test rbx, rbx
 jz .nothing
 cmp dword [rbx + SPOT.act], A_TASK
 jne .text
 cmp esi, ISLANDS
 jae .text
 mov rax, [rbx + SPOT.data]
 cmp dword [rax + TASK.n], 0
 je .text
 cmp dword [start_on], 0
 jne .out
 cmp dword [soft], 0
 je .windows
 ; From one app to the next without waiting
 inv KillTimer, [input_w], T_UNTIP
 mov rax, [rbx + SPOT.data]
 mov rax, [rax + TASK.rec]
 cmp rax, [shown_task + TASK.rec]
 je .out
 mov edi, 60
 jmp .wait
.windows:
 cmp qword [panel_on], 0
 jne .out
 jmp .wait
.text:
 cmp qword [rbx + SPOT.tip], 0
 je .nothing
 cmp dword [rbx + SPOT.act], A_TASK
 jne .wait
 lw rcx, "bar.labels"
 call_ cfg_int, _, 1
 test eax, eax
 jnz .wait
.nothing:
 xor edi, edi
.wait:
 cmp dword [soft], 0
 je .set
 cmp edi, 60
 je .set
 ; Over the pictures themselves they stay.
 cmp esi, P_PANEL
 je .stay
 cmp esi, P_PBODY
 je .stay
 inv SetTimer, [input_w], T_UNTIP, 260, 0
 jmp .set
.stay:
 inv KillTimer, [input_w], T_UNTIP
.set:
 test edi, edi
 jz .out
 inv SetTimer, [input_w], T_TIP, rdi, 0
.out:
 leave_
endproc
; The pointer has rested on it.
proc tip_now
 local %$r, 16
 begin
 mov esi, [hot_page]
 mov edi, [hot_spot]
 test edi, edi
 js .out
 page_ rbx, esi
 cmp edi, [rbx + PAGE.view + VIEW.n]
 jae .out
 imul edi, edi, SPOT_size
 add rdi, [rbx + PAGE.view + VIEW.items]
 cmp dword [rdi + SPOT.act], A_TASK
 jne .text
 cmp esi, ISLANDS
 jae .text
 mov rax, [rdi + SPOT.data]
 cmp dword [rax + TASK.n], 0
 je .text
 call_ windows_of, rax, 1
 jmp .out
.text:
 mov rcx, [rdi + SPOT.tip]
 test rcx, rcx
 jz .out
 copy_ %$r, rdi + SPOT.r
 mf [%$r], [%$r], add, [rbx + PAGE.r]
 mf [%$r + 4], [%$r + 4], add, [rbx + PAGE.r + 4]
 call_ tip_show, _, &%$r
.out:
 leave_
endproc
; Shows the windows of TASK rcx, edx 1: as long as the pointer is there.
proc windows_of
 begin
 mov ebx, edx
 mov rsi, rcx
 lea rdi, [shown_task]
 mov ecx, TASK_size / 8
 rep movsq
 lea rax, [shown_task]
 mov [windows_for], rax
 lea rcx, [panel_windows]
 cmp [panel_on], rcx
 je .other
 mov [keyless], ebx
 mov [soft], ebx
 call_ panel_open, _, I_APPS
 jmp .out
.other:
 mov ecx, LAY
 call panel_answer
.out:
 leave_
endproc
; After every look at the windows: is there still something to show?
global task_fresh
proc task_fresh
 extern tasks, tasks_n, panel_close
 begin
 lea rax, [panel_windows]
 cmp [panel_on], rax
 jne .out
 lea rsi, [tasks]
 mov ebx, [tasks_n]
.next:
 test ebx, ebx
 jz .gone
 mov rax, [rsi + TASK.rec]
 cmp rax, [shown_task + TASK.rec]
 je .there
 add rsi, TASK_size
 dec ebx
 jmp .next
.there:
 cmp dword [rsi + TASK.n], 0
 je .gone
 lea rdi, [shown_task]
 mov ecx, TASK_size / 8
 rep movsq
 mov ecx, LAY
 call panel_answer
 jmp .out
.gone:
 call panel_close
.out:
 leave_
endproc

; --- what stands in the menus of the core ---

M_SETTINGS equ A_OWN
M_ADMIN equ A_OWN + 1
M_WINDOWS equ A_OWN + 2
M_PIN equ A_OWN + 3
M_UNPIN equ A_OWN + 4
M_HIDE equ A_OWN + 5
M_CLOSE equ A_OWN + 6
M_END equ A_OWN + 7
M_QUIT equ A_OWN + 8
%macro item_ 3-4 0          ; icon, label, act, data
 mov r9, %4
 lw rdx, %2
 mov r8d, %3
 mov ecx, %1
 call menu_item
%endmacro
global bar_menu, app_menu, start_menu
proc bar_menu
 begin
 lea rax, [core_menu]
 mov [menu_to], rax
 item_ 0xE713, "Settings", M_SETTINGS, 0
 item_ 0xE71D, "What is on the bar", M_SETTINGS, 2
 call menu_line
 lw r9, "taskmgr.exe"
 item_ 0xEC4A, "Task Manager", A_OPEN, r9
 call menu_line
 item_ 0xE711, "Quit", M_QUIT
 leave_
endproc
; A right click on the button of an app
proc app_menu
 begin
 lea rax, [core_menu]
 mov [menu_to], rax
 mov rbx, [menu_data]
 mov rsi, [rbx + TASK.rec]
 mov [menu_rec], rsi
 cmp dword [rbx + TASK.n], 0
 jne .runs
 item_ 0xE8A7, "Open", A_LAUNCH, rsi
 jmp .admin
.runs:
 item_ 0xE710, "New window", A_LAUNCH, rsi
.admin:
 item_ 0xEA18, "Run as administrator", M_ADMIN
 cmp dword [rbx + TASK.n], 2
 jb .line
 item_ 0xE71D, "All windows", M_WINDOWS
.line:
 call menu_line
 cmp dword [rbx + TASK.pinned], 0
 jne .pinned
 item_ 0xE718, "Pin to the bar", M_PIN
 jmp .hide
.pinned:
 item_ 0xE77A, "Unpin from the bar", M_UNPIN
.hide:
 item_ 0xED1A, "Hide from the bar", M_HIDE
 cmp dword [rbx + TASK.n], 0
 je .out
 call menu_line
 cmp dword [rbx + TASK.n], 1
 je .one
 item_ 0xE711, "Close all windows", M_CLOSE
 jmp .end
.one:
 item_ 0xE711, "Close", M_CLOSE
.end:
 ; Explorer is also the desktop.
 lw rdx, "Microsoft.Windows.Explorer"
 inv lstrcmpiW, [rsi + REC.id], rdx
 test eax, eax
 jz .out
 xor r9d, r9d
 lw rdx, "End task"
 call_ menu_bad, 0xE71A, _, M_END
.out:
 leave_
endproc
; A right click on an app in Start
proc start_menu
 begin
 lea rax, [core_menu]
 mov [menu_to], rax
 mov rsi, [menu_data]
 mov [menu_rec], rsi
 item_ 0xE8A7, "Open", A_LAUNCH, rsi
 mov rcx, [rsi + REC.id]
 call is_app
 test eax, eax
 jz .out
 item_ 0xEA18, "Run as administrator", M_ADMIN
 call menu_line
 call_ pinned, rsi
 test eax, eax
 jnz .there
 item_ 0xE718, "Pin to the bar", M_PIN
 jmp .out
.there:
 item_ 0xE77A, "Unpin from the bar", M_UNPIN
.out:
 leave_
endproc
; Is rcx one of the installed apps, and not a file? → eax
proc is_app
 begin
 call app_of
 test rax, rax
 setne al
 movzx eax, al
 leave_
endproc
; Is REC rcx pinned? → eax
proc pinned
 extern pins, pins_n
 begin
 lea rdx, [pins]
 mov r8d, [pins_n]
 xor eax, eax
.next:
 test r8d, r8d
 jz .out
 dec r8d
 cmp [rdx + r8 * 8], rcx
 jne .next
 mov eax, 1
.out:
 leave_
endproc
; The windows of the app the menu is about → rax: TASK, or 0
proc menu_task
 begin
 lea rax, [tasks]
 mov ecx, [tasks_n]
 mov rdx, [menu_rec]
.next:
 test ecx, ecx
 jz .none
 cmp [rax + TASK.rec], rdx
 je .out
 add rax, TASK_size
 dec ecx
 jmp .next
.none:
 xor eax, eax
.out:
 leave_
endproc
proc core_menu
 local %$pid
 begin
 mov rsi, rdx
 mov rdi, [menu_rec]
%macro on_ 2
 cmp ecx, %1
 je %2
%endmacro
 on_ M_SETTINGS, .settings
 on_ M_ADMIN, .admin
 on_ M_WINDOWS, .windows
 on_ M_PIN, .pin
 on_ M_UNPIN, .unpin
 on_ M_HIDE, .hide
 on_ M_CLOSE, .close
 on_ M_END, .end
 on_ M_QUIT, .quit
 jmp .out
.settings:
 mov [settings_page], esi
 lea rcx, [panel_settings]
 cmp [panel_on], rcx
 je .again
 mov dword [keyless], 0
 mov dword [soft], 0
 call_ panel_open, _, I_PILL
 jmp .out
.again:
 mov eax, LAY
 jmp .answer
.admin:
 call_ shell_name, [rdi + REC.id]
 lw rdx, "runas"
 inv ShellExecuteW, 0, rdx, rax, 0, 0, 1
 call start_close
 jmp .out
.windows:
 call menu_task
 test rax, rax
 jz .out
 call_ windows_of, rax, 0
 jmp .out
.pin:
 call_ pinned, rdi
 test eax, eax
 jnz .out
 mov ecx, [pins_n]
 cmp ecx, 32
 jae .out
 lea rdx, [pins]
 mov [rdx + rcx * 8], rdi
 inc dword [pins_n]
 jmp .pinned
.unpin:
 lea rdx, [pins]
 xor ecx, ecx
 xor r8d, r8d
.keep:
 cmp ecx, [pins_n]
 jae .kept
 mov rax, [rdx + rcx * 8]
 inc ecx
 cmp rax, rdi
 je .keep
 mov [rdx + r8 * 8], rax
 inc r8d
 jmp .keep
.kept:
 mov [pins_n], r8d
.pinned:
 call pins_save
 jmp .look
.hide:
 call_ list_add, &hidden_name, [rdi + REC.id]
.look:
 mov dword [tasks_n], 0
 call arrange
 call bar_lay_apps
 jmp .out
.close:
 call menu_task
 test rax, rax
 jz .out
 mov rbx, rax
 mov esi, [rbx + TASK.n]
.shut:
 test esi, esi
 jz .out
 dec esi
 inv PostMessageW, [rbx + TASK.win + rsi * 8], 0x10, 0, 0
 jmp .shut
.end:
 call menu_task
 test rax, rax
 jz .out
 cmp dword [rax + TASK.n], 0
 je .out
 inv GetWindowThreadProcessId, [rax + TASK.win], &%$pid
 inv OpenProcess, 1, 0, dword [%$pid]
 test rax, rax
 jz .out
 mov rbx, rax
 inv TerminateProcess, rbx, 1
 inv CloseHandle, rbx
 jmp .out
.quit:
 inv DestroyWindow, [input_w]
.out:
 xor eax, eax
.answer:
 leave_
endproc
bar_lay_apps:
 mov ecx, 1 << I_APPS
 jmp bar_lay

; --- lists in the settings ---

[section .rdata]
align 2
hidden_name: dw __utf16__("bar.hidden_apps"), 0
__?SECT?__
; Is text rdx one of those in list rcx of the settings? → eax
global list_has
proc list_has
 begin
 mov rsi, rdx
 call cfg_get
 test rax, rax
 jz .no
 mov rbx, rax
 call_ wlen, rsi
 mov edi, eax
.word:
 xor ecx, ecx
.end:
 movzx eax, word [rbx + rcx * 2]
 test eax, eax
 jz .cut
 cmp eax, '|'
 je .cut
 inc ecx
 jmp .end
.cut:
 lea r12, [rbx + rcx * 2]
 cmp ecx, edi
 jne .next
 inv CompareStringOrdinal, rsi, rdi, rbx, rdi, 1
 cmp eax, 2
 je .yes
.next:
 cmp word [r12], 0
 je .no
 lea rbx, [r12 + 2]
 jmp .word
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Text rdx is added to list rcx of the settings.
proc list_add
 begin
 mov rbx, rcx
 mov rsi, rdx
 call list_has
 test eax, eax
 jnz .out
 call_ cfg_get, rbx
 test rax, rax
 jz .first
 cmp word [rax], 0
 je .first
 lw rdx, "|"
 call_ wjoin, rax
 call_ wjoin, rax, rsi
 mov rsi, rax
.first:
 call_ cfg_set, rbx, rsi
.out:
 leave_
endproc
; Keeps the pins in the settings.
proc pins_save
 begin
 xor ebx, ebx
 lw rsi, ""
.next:
 cmp ebx, [pins_n]
 jae .out
 lea rax, [pins]
 mov rdi, [rax + rbx * 8]
 test ebx, ebx
 jz .add
 lw rdx, "|"
 call_ wjoin, rsi
 mov rsi, rax
.add:
 call_ wjoin, rsi, [rdi + REC.id]
 mov rsi, rax
 inc ebx
 jmp .next
.out:
 lw rcx, "bar.pins"
 call_ cfg_set, _, rsi
 leave_
endproc
