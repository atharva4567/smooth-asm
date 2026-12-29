; What the program knows, and the made-up day the pictures for comparison show.
%define MODEL_OWN
%include "macros.inc"
%include "float.inc"
%include "model.inc"
extern alloc

MOST_TASKS equ 64
section .bss
global apps, apps_n, tasks, tasks_n, pins, pins_n, recent, recent_n, hits, hits_n, chosen, typed, typed_n, caret_at
global user, greeting_name, power_open, demo_on, active_win, code_text, MOST_TASKS
global s_cpu, s_mem, s_mem_used, s_mem_total, s_free, s_total, s_volume, s_muted, s_net, s_bars, s_online, s_battery, s_plugged, s_minutes, s_day, s_weekday, s_hour, s_cpu_log, s_weather, s_sky
alignb 16
apps: resq 1                ; RECs, by name
pins: resq MOST_TASKS       ; RECs
tasks: resb TASK_size * MOST_TASKS
recent: resb REC_size * 8
hits: resb HIT_size * 16
user: resq 1
greeting_name: resq 1       ; a text
active_win: resq 1
code_text: resq 1           ; a code in the pill, or 0
s_weather: resq 1           ; `17°`, or 0
s_sky: resq 1               ; a picture letter for it
s_mem_used: resq 1
s_mem_total: resq 1
s_free: resq 1
s_total: resq 1
typed: resw 260             ; what is searched for
s_cpu_log: resd 30
apps_n: resd 1
tasks_n: resd 1
pins_n: resd 1
recent_n: resd 1
hits_n: resd 1
chosen: resd 1
typed_n: resd 1
caret_at: resd 1
power_open: resd 1
demo_on: resd 1
s_cpu: resd 1
s_mem: resd 1
s_volume: resd 1
s_muted: resd 1
s_net: resd 1               ; 0 none, 1 by cable, 2 without
s_bars: resd 1
s_online: resd 1
s_battery: resd 1           ; percent, or -1
s_plugged: resd 1
s_hour: resd 1
global clock_12
clock_12: resd 1            ; hours only go to 12
s_minutes: resd 1
s_day: resd 1
s_weekday: resd 1

section .rdata
align 8
demo_apps:
 dq .i1, .n1, .i2, .n2, .i3, .n3, .i4, .n4, .i5, .n5, .i6, .n6, .i7, .n7, .i8, .n8, 0
wide .i1, W("Microsoft.Windows.Explorer")
wide .n1, W("Explorer")
wide .i2, W("Microsoft.WindowsNotepad_8wekyb3d8bbwe!App")
wide .n2, W("Notepad")
wide .i3, W("Microsoft.WindowsCalculator_8wekyb3d8bbwe!App")
wide .n3, W("Calculator")
wide .i4, W("Microsoft.Paint_8wekyb3d8bbwe!App")
wide .n4, W("Paint")
wide .i5, W("Microsoft.WindowsTerminal_8wekyb3d8bbwe!App")
wide .n5, W("Terminal")
wide .i6, W("MSEdge")
wide .n6, W("Microsoft Edge")
wide .i7, W("Notes")
wide .n7, W("Notes")
wide .i8, W("windows.immersivecontrolpanel_cw5n1h2txyewy!microsoft.windows.immersivecontrolpanel")
wide .n8, W("Settings")

; The same day the demonstration of the original shows.
proc demo_load
 begin
 mov dword [demo_on], 1
 call_ alloc, REC_size * 8
 mov [apps], rax
 mov rbx, rax
 lea rsi, [demo_apps]
 lea rdi, [tasks]
 lea r13, [pins]
 xor r12d, r12d
.app:
 mov rax, [rsi]
 mov [rbx + REC.id], rax
 mov rax, [rsi + 8]
 mov [rbx + REC.name], rax
 mov [rdi + TASK.rec], rbx
 cmp r12d, 5
 jae .loose
 mov [r13 + r12 * 8], rbx
.loose:
 test r12d, 1
 jnz .closed
 ; 1, 1, 2, 3 windows
 mov eax, r12d
 xor edx, edx
 mov ecx, 3
 div ecx
 inc eax
 mov [rdi + TASK.n], eax
 imul ecx, r12d, 10
 inc ecx
 mov [rdi + TASK.win], rcx
.closed:
 add rsi, 16
 add rbx, REC_size
 add rdi, TASK_size
 inc r12d
 cmp r12d, 8
 jb .app
 mov dword [apps_n], 8
 mov dword [tasks_n], 8
 mov dword [pins_n], 5
 mov qword [active_win], 21
 lw rax, "C:\Windows\notepad.exe"
 mov [recent + REC.id], rax
 lw rax, "notepad.exe"
 mov [recent + REC.name], rax
 lw rax, "C:\Windows\win.ini"
 mov [recent + REC_size + REC.id], rax
 lw rax, "win.ini"
 mov [recent + REC_size + REC.name], rax
 mov dword [recent_n], 2
 lw rax, "Ada Nowak"
 mov [user], rax
 lw rax, "Ada"
 mov [greeting_name], rax
 lw rax, "482 913"
 mov [code_text], rax
 lw rax, "17°"
 mov [s_weather], rax
 lw rax, "⛅"
 mov [s_sky], rax
 mov dword [s_hour], 16
 mov dword [s_minutes], 29
 mov dword [s_day], 14
 mov dword [s_weekday], 4
 mov dword [s_battery], 78
 mov dword [s_net], 2
 mov dword [s_bars], 3
 mov dword [s_online], 1
 ff [s_volume], 0.62
 ff [s_cpu], 0.41
 ff [s_mem], 0.84375
 mov rax, 27 << 30
 mov [s_mem_used], rax
 mov rax, 32 << 30
 mov [s_mem_total], rax
 mov rax, 296 << 30
 mov [s_free], rax
 mov rax, 953 << 30
 mov [s_total], rax
 ; 0.25 + 0.2 |sin 0.35 t|, and more every thirteenth time
 mov esi, 30
 lea rdi, [s_cpu_log]
.log:
 extern m_sin
 cvtsi2sd xmm0, esi
 ld_ xmm1, 0.35
 mulsd xmm0, xmm1
 call m_sin
 cvtsd2ss xmm0, xmm0
 pslld xmm0, 1
 psrld xmm0, 1
 mfop xmm0, mul, 0.2
 mfop xmm0, add, 0.25
 mov eax, esi
 xor edx, edx
 mov ecx, 13
 div ecx
 test edx, edx
 jnz .usual
 mfop xmm0, add, 0.25
.usual:
 movss [rdi + rsi * 4 - 120], xmm0
 inc esi
 cmp esi, 60
 jb .log
 leave_
endproc
