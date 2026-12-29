; Battery, power modes and plans, and how bright the screens are.
;
; Brightness is slow: a monitor on a cable answers after tens of milliseconds. So a thread does it, and what the window
; asks for waits in a list with one place for each screen. A slider that is dragged only ever leaves its last value there.
%include "macros.inc"
%include "float.inc"
%include "model.inc"
%include "panel.inc"
%include "power.inc"
extern wcopy, pool_mark, pool_drain, quick_ears

struc LIGHT
.monitor: resq 1            ; HMONITOR
.level: resd 1              ; 0 to 1
.pad: resd 1
endstruc
MOST_LIGHTS equ 16
LCD_QUERY equ 0x230498      ; IOCTL_VIDEO_QUERY_DISPLAY_BRIGHTNESS
LCD_SET equ 0x23049C

section .bss
global battery_there, battery_percent, battery_plugged, battery_charging, battery_saver, battery_minutes, power_mode, plans, plans_n
alignb 16
plans: resb PLAN_size * MOST_PLANS
; Everything down to `lights_lock` is touched only while it is held.
lights: resb LIGHT_size * MOST_LIGHTS   ; what is known, the first screen of Windows in front
wishes: resb LIGHT_size * MOST_LIGHTS   ; what is still to be set
lights_n: resd 1
wishes_n: resd 1
wishes_all: resd 1          ; how many there have ever been
look: resd 1                ; the screens are to be asked
alignb 8
lights_lock: resq 1
bell: resq 1                ; there is work
last_power: resq 1          ; as Windows told it last, for the thread
power_mode: resd 1          ; 0 efficiency, 1 balanced, 2 performance, -1 when the plan has no modes
plans_n: resd 1
battery_there: resd 1
battery_percent: resd 1
battery_plugged: resd 1
battery_charging: resd 1
battery_saver: resd 1
battery_minutes: resd 1     ; how long it will last, or -1
watched: resd 1             ; how many panels that show all this are open

section .rdata
align 8
efficiency: dd 0x961cc777
 dw 0x2547, 0x4f9d
 dq 0x7a8a1b18867d7481
better: dd 0x3af9b8d9
 dw 0x7c97, 0x431d
 dq 0x9f43eabfa83478ad
best: dd 0xded574b5
 dw 0x45a0, 0x4f42
 dq 0x38c2095c34463787
balanced: dq 0, 0

section .text
proc power_begin
 begin
 mov dword [power_mode], -1
 inv CreateEventW, 0, 0, 0, 0
 mov [bell], rax
 call_ spawn, &power_worker, 0
 leave_
endproc
; A panel that shows all this opens (ecx: 1) or goes (0). While one is open the thread keeps an eye on the battery.
proc power_watch
 begin
 test ecx, ecx
 jz .less
 inc dword [watched]
 mov dword [look], 1
 inv SetEvent, [bell]
 jmp .out
.less:
 cmp dword [watched], 0
 je .out
 dec dword [watched]
.out:
 leave_
endproc

; --- battery ---

proc power_battery
 local %$s, 16
 begin
 cmp dword [demo_on], 0
 jne .out
 mov dword [battery_there], 0
 inv GetSystemPowerStatus, &%$s
 test eax, eax
 jz .out
 ; 128: there is none; 255, which has that bit as well: nobody knows
 test byte [%$s + SYSTEM_POWER_STATUS.battery_flag], 128
 jnz .out
 movzx eax, byte [%$s + SYSTEM_POWER_STATUS.battery_life_percent]
 cmp eax, 100
 ja .out
 mov [battery_percent], eax
 mov dword [battery_there], 1
 movzx eax, byte [%$s + SYSTEM_POWER_STATUS.battery_flag]
 shr eax, 3
 and eax, 1
 mov [battery_charging], eax
 xor eax, eax
 cmp byte [%$s + SYSTEM_POWER_STATUS.ac_line_status], 1
 sete al
 mov [battery_plugged], eax
 xor eax, eax
 cmp byte [%$s + SYSTEM_POWER_STATUS.system_status_flag], 1
 sete al
 mov [battery_saver], eax
 mov eax, [%$s + SYSTEM_POWER_STATUS.battery_life_time]
 cmp eax, -1
 je .minutes
 xor edx, edx
 mov ecx, 60
 div ecx
.minutes:
 mov [battery_minutes], eax
.out:
 leave_
endproc

; --- modes and plans ---

; A function of powrprof.dll that is not in the documentation, called rcx (plain letters) → rax, 0 where there is none
proc power_hidden
 begin
 mov rbx, rcx
 lw rcx, "powrprof.dll"
 inv LoadLibraryExW, rcx, 0, 0x800      ; only from the folder of Windows
 test rax, rax
 jz .out
 inv GetProcAddress, rax, rbx
.out:
 leave_
endproc
; The slider in the power settings of Windows → `power_mode`
proc power_mode_look
 local %$g, 16
 begin
 mov dword [power_mode], -1
 call_ power_hidden, &.name
 test rax, rax
 jz .out
 lea rcx, [%$g]
 call rax
 test eax, eax
 jnz .out
 movups xmm0, [%$g]
 xor esi, esi
 movups xmm1, [efficiency]
 call .same
 je .put
 mov esi, 2
 movups xmm1, [best]
 call .same
 je .put
 movups xmm1, [better]
 call .same
 je .put
 mov esi, 1
.put:
 mov [power_mode], esi
.out:
 leave_
.same:
 pcmpeqb xmm1, xmm0
 pmovmskb eax, xmm1
 cmp eax, 0xffff
 ret
[section .rdata]
.name: db "PowerGetEffectiveOverlayScheme", 0
__?SECT?__
endproc
; Mode ecx is wanted.
proc power_mode_set
 local %$g, 16
 begin
 lea rbx, [efficiency]
 cmp ecx, 1
 jb .chosen
 lea rbx, [balanced]
 je .chosen
 lea rbx, [best]
.chosen:
 call_ power_hidden, &.name
 test rax, rax
 jz .out
 ; It takes the number itself, which on 64 bits means the address of a copy.
 copy_ %$g, rbx
 lea rcx, [%$g]
 call rax
 call power_mode_look
.out:
 leave_
[section .rdata]
.name: db "PowerSetActiveOverlayScheme", 0
__?SECT?__
endproc

; → `plans`
proc power_plans
 local %$active, 16
 local %$p
 local %$bytes
 local %$name, 520
 begin
 xorps xmm0, xmm0
 movups [%$active], xmm0
 mov qword [%$p], 0
 inv PowerGetActiveScheme, 0, &%$p
 test eax, eax
 jnz .list
 mov rax, [%$p]
 test rax, rax
 jz .list
 copy_ %$active, rax
 inv LocalFree, [%$p]
.list:
 xor esi, esi               ; the number of Windows
 xor r12d, r12d             ; ours
.next:
 cmp r12d, MOST_PLANS
 jae .done
 imul ebx, r12d, PLAN_size
 lea rax, [plans]
 add rbx, rax
 mov dword [%$bytes], 16
 inv PowerEnumerate, 0, 0, 0, 16, rsi, &rbx + PLAN.id, &%$bytes
 test eax, eax
 jnz .done
 inc esi
 mov dword [%$bytes], 512
 mov word [%$name], 0
 inv PowerReadFriendlyName, 0, &rbx + PLAN.id, 0, 0, &%$name, &%$bytes
 test eax, eax
 jnz .next
 mov word [%$name + PLAN_LETTERS * 2 - 2], 0
 call_ wcopy, &rbx + PLAN.name, &%$name
 movups xmm0, [%$active]
 movups xmm1, [rbx + PLAN.id]
 pcmpeqb xmm0, xmm1
 pmovmskb ecx, xmm0
 xor eax, eax
 cmp ecx, 0xffff
 sete al
 mov [rbx + PLAN.active], eax
 inc r12d
 jmp .next
.done:
 mov [plans_n], r12d
 leave_
endproc
; Plan number ecx of the list is wanted.
proc power_plan_set
 begin
 cmp ecx, [plans_n]
 jae .out
 imul ebx, ecx, PLAN_size
 lea rax, [plans]
 add rbx, rax
 inv PowerSetActiveScheme, 0, &rbx + PLAN.id
 call power_plans
 call power_mode_look       ; another plan, another mode
.out:
 leave_
endproc

; Everything a panel wants to know when it opens. The brightness comes later.
proc power_look
 begin
 cmp dword [demo_on], 0
 jne .out
 call power_battery
 call power_mode_look
 call power_plans
.out:
 leave_
endproc

; --- brightness ---

; Where screen rcx is among the edx places at r8 → rax: LIGHT, or 0. Changes nothing else but rdx, r8.
light_at:
 mov rax, r8
.next:
 test edx, edx
 jz .no
 cmp [rax + LIGHT.monitor], rcx
 je .out
 add rax, LIGHT_size
 dec edx
 jmp .next
.no:
 xor eax, eax
.out:
 ret

; The brightness of screen rcx, or of the first that has one → rax: which screen that is, 0 for none; xmm0: 0 to 1
proc power_light
 local %$level
 begin
 mov rbx, rcx
 xor esi, esi
 inv AcquireSRWLockExclusive, &lights_lock
 cmp dword [lights_n], 0
 je .done
 lea r8, [lights]
 mov edx, [lights_n]
 mov rcx, rbx
 call light_at
 test rax, rax
 jnz .this
 lea rax, [lights]
.this:
 mov rsi, [rax + LIGHT.monitor]
 mov eax, [rax + LIGHT.level]
 mov [%$level], eax
.done:
 inv ReleaseSRWLockExclusive, &lights_lock
 movss xmm0, [%$level]
 mov rax, rsi
 leave_
endproc
; Screen rcx is to be as bright as xmm1 says.
proc power_light_set
 local %$level
 begin
 mov rbx, rcx
 mfop xmm1, max, 0.0
 mfop xmm1, min, 1.0
 movss [%$level], xmm1
 inv AcquireSRWLockExclusive, &lights_lock
 inc dword [wishes_all]
 lea r8, [lights]
 mov edx, [lights_n]
 mov rcx, rbx
 call light_at
 test rax, rax
 jz .wish
 mov ecx, [%$level]
 mov [rax + LIGHT.level], ecx
.wish:
 ; The one that waits already is out of date.
 lea r8, [wishes]
 mov edx, [wishes_n]
 mov rcx, rbx
 call light_at
 test rax, rax
 jnz .put
 mov eax, [wishes_n]
 cmp eax, MOST_LIGHTS
 jae .done
 inc dword [wishes_n]
 imul eax, LIGHT_size
 lea rcx, [wishes]
 add rax, rcx
 mov [rax + LIGHT.monitor], rbx
.put:
 mov ecx, [%$level]
 mov [rax + LIGHT.level], ecx
.done:
 inv ReleaseSRWLockExclusive, &lights_lock
 inv SetEvent, [bell]
 leave_
endproc

; The panel of a laptop. edx: 1 to set it to xmm0 → eax: 1 when there is one, xmm0: how bright
proc light_panel
 local %$level
 local %$b
 local %$n
 begin
 movss [%$level], xmm0
 mov esi, edx
 xor edi, edi
 lw rcx, "\\.\LCD"
 inv CreateFileW, rcx, 0, 3, 0, 3, 0, 0
 cmp rax, -1
 je .out
 mov rbx, rax
 ; Which of the two levels counts: 1 on mains, 2 on battery, 3 both; then the levels
 mov qword [%$b], 0
 mov dword [%$n], 0
 test esi, esi
 jz .ask
 mf xmm0, [%$level], mul, 100.0, add, 0.5
 cvttss2si eax, xmm0
 mov byte [%$b], 3
 mov [%$b + 1], al
 mov [%$b + 2], al
 inv DeviceIoControl, rbx, LCD_SET, &%$b, 3, 0, 0, &%$n, 0
 test eax, eax
 setnz al
 movzx edi, al
 jmp .shut
.ask:
 inv DeviceIoControl, rbx, LCD_QUERY, 0, 0, &%$b, 3, &%$n, 0
 test eax, eax
 jz .shut
 cmp dword [%$n], 3
 jne .shut
 movzx eax, byte [%$b + 2]
 cmp byte [%$b], 1
 jne .level
 movzx eax, byte [%$b + 1]
.level:
 cvtsi2ss xmm0, eax
 mfop xmm0, div, 100.0
 movss [%$level], xmm0
 mov edi, 1
.shut:
 inv CloseHandle, rbx
.out:
 mov eax, edi
 movss xmm0, [%$level]
 leave_
endproc
; Screen rcx on a cable, by DDC/CI. edx: 1 to set it to xmm0 → eax: 1 when it answers, xmm0: how bright
proc light_cable
 local %$level
 local %$n
 local %$low
 local %$now
 local %$high
 local %$each, PHYSICAL_MONITOR_size * 4
 begin
 movss [%$level], xmm0
 mov rbx, rcx
 mov esi, edx
 xor edi, edi
 mov dword [%$n], 0
 inv GetNumberOfPhysicalMonitorsFromHMONITOR, rbx, &%$n
 test eax, eax
 jz .out
 mov eax, [%$n]
 dec eax
 cmp eax, 3                 ; none, or more than anybody has
 ja .out
 inv GetPhysicalMonitorsFromHMONITOR, rbx, dword [%$n], &%$each
 test eax, eax
 jz .out
 xor r12d, r12d
.next:
 cmp r12d, [%$n]
 jae .free
 imul eax, r12d, PHYSICAL_MONITOR_size
 inc r12d
 mov r13, [%$each + rax]
 inv GetMonitorBrightness, r13, &%$low, &%$now, &%$high
 test eax, eax
 jz .next
 mov eax, [%$high]
 sub eax, [%$low]
 jbe .next
 mov edi, 1
 cvtsi2ss xmm1, eax
 test esi, esi
 jnz .set
 mov eax, [%$now]
 sub eax, [%$low]
 jae .above
 xor eax, eax
.above:
 cvtsi2ss xmm0, eax
 divss xmm0, xmm1
 movss [%$level], xmm0
 jmp .next
.set:
 mulss xmm1, [%$level]
 mfop xmm1, add, 0.5
 cvttss2si edx, xmm1
 add edx, [%$low]
 inv SetMonitorBrightness, r13, rdx
 jmp .next
.free:
 inv DestroyPhysicalMonitors, dword [%$n], &%$each
.out:
 mov eax, edi
 movss xmm0, [%$level]
 leave_
endproc

; Windows tells about screen rcx; r9: a list, how many and then a number to sort by and the screen, for each
proc light_note
 local %$i, 40
 begin
 mov rbx, rcx
 mov rsi, r9
 mov dword [%$i], MONITORINFO_size
 inv GetMonitorInfoW, rbx, &%$i
 test eax, eax
 jz .out
 cmp dword [rsi], MOST_LIGHTS
 jae .out
 ; The main one first, then from the left
 xor eax, eax
 test byte [%$i + MONITORINFO.dw_flags], 1
 jnz .main
 mov eax, [%$i + MONITORINFO.rc_monitor + RECT.left]
 xor eax, 0x80000000
 shl rax, 32
 mov ecx, [%$i + MONITORINFO.rc_monitor + RECT.top]
 xor ecx, 0x80000000
 or rax, rcx
.main:
 mov ecx, [rsi]
 inc dword [rsi]
 shl ecx, 4
 lea rdx, [rsi + rcx + 8]   ; behind the last one
 lea rcx, [rsi + 8]
.sort:
 cmp rdx, rcx
 je .put
 cmp [rdx - 16], rax
 jbe .put
 movups xmm0, [rdx - 16]
 movups [rdx], xmm0
 sub rdx, 16
 jmp .sort
.put:
 mov [rdx], rax
 mov [rdx + 8], rbx
.out:
 mov eax, 1
 leave_
endproc
; Asks all screens → `lights`. Slow.
proc power_lights
 local %$list, 8 + 16 * MOST_LIGHTS
 local %$new, LIGHT_size * MOST_LIGHTS
 local %$n
 local %$own
 local %$has
 local %$before
 begin
 mov eax, [wishes_all]
 mov [%$before], eax
 mov qword [%$list], 0
 inv EnumDisplayMonitors, 0, 0, &light_note, &%$list
 xor edx, edx
 call light_panel
 mov [%$has], eax
 movss [%$own], xmm0
 mov dword [%$n], 0
 xor esi, esi
.next:
 cmp esi, [%$list]
 jae .done
 mov ecx, esi
 shl ecx, 4
 mov rbx, [%$list + rcx + 16]
 xor edx, edx
 mov rcx, rbx
 call light_cable
 test eax, eax
 jnz .put
 ; One that does not answer is the laptop's own, if it is the main one or the only one.
 test esi, esi
 jnz .on
 cmp dword [%$has], 0
 je .on
 movss xmm0, [%$own]
.put:
 mov eax, [%$n]
 inc dword [%$n]
 shl eax, 4
 mov [%$new + rax + LIGHT.monitor], rbx
 movss [%$new + rax + LIGHT.level], xmm0
.on:
 inc esi
 jmp .next
.done:
 inv AcquireSRWLockExclusive, &lights_lock
 ; Somebody moved the slider in the meantime: the answers are old.
 mov eax, [wishes_all]
 cmp eax, [%$before]
 jne .old
 mov ecx, [%$n]
 mov [lights_n], ecx
 shl ecx, 2
 lea rsi, [%$new]
 lea rdi, [lights]
 rep movsd
.old:
 inv ReleaseSRWLockExclusive, &lights_lock
 call_ changed, TP_POWER
 leave_
endproc

; The thread
proc power_worker
 local %$mark
 local %$mine, LIGHT_size * MOST_LIGHTS
 local %$n
 local %$look
 local %$s, 16
 begin
.wait:
 mov rdx, 0xffffffff
 cmp dword [watched], 0
 je .sleep
 mov edx, 10000
.sleep:
 inv WaitForSingleObject, [bell], rdx
 cmp eax, -1
 je .out
 call pool_mark
 mov [%$mark], rax
 inv AcquireSRWLockExclusive, &lights_lock
 mov ecx, [wishes_n]
 mov [%$n], ecx
 shl ecx, 2
 lea rsi, [wishes]
 lea rdi, [%$mine]
 rep movsd
 mov dword [wishes_n], 0
 xor eax, eax
 xchg eax, [look]
 mov [%$look], eax
 inv ReleaseSRWLockExclusive, &lights_lock
 xor ebx, ebx
.set:
 cmp ebx, [%$n]
 jae .all_set
 mov eax, ebx
 shl eax, 4
 lea rsi, [%$mine + rax]
 inc ebx
 movss xmm0, [rsi + LIGHT.level]
 mov edx, 1
 mov rcx, [rsi + LIGHT.monitor]
 call light_cable
 test eax, eax
 jnz .set
 movss xmm0, [rsi + LIGHT.level]
 mov edx, 1
 call light_panel
 jmp .set
.all_set:
 cmp dword [%$look], 0
 je .looked
 call power_lights
.looked:
 cmp dword [watched], 0
 je .drain
 mov qword [%$s], 0
 inv GetSystemPowerStatus, &%$s
 mov rax, [%$s]
 cmp rax, [last_power]
 je .ears
 mov [last_power], rax
 call_ changed, TP_POWER
.ears:
 call quick_ears
.drain:
 call_ pool_drain, [%$mark]
 jmp .wait
.out:
 leave_
endproc

; For pictures
proc power_demo
 begin
 mov dword [battery_there], 1
 mov dword [battery_percent], 78
 mov dword [battery_minutes], 312
 mov dword [power_mode], 1
 mov dword [plans_n], 2
 mov dword [plans + PLAN.active], 1
 lw rdx, "Balanced"
 call_ wcopy, &plans + PLAN.name
 lw rdx, "High performance"
 call_ wcopy, &plans + PLAN_size + PLAN.name
 mov dword [lights_n], 1
 mov qword [lights + LIGHT.monitor], 1
 ff [lights + LIGHT.level], 0.7
 leave_
endproc
