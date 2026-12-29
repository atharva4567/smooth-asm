; How the computer is doing: clock, load, memory, disk, battery, volume, network. Only looks.
%include "macros.inc"
%include "float.inc"
%include "model.inc"
extern cfg_int, cfg_get, wsame, release, wjoin, wkeep, wcopy, palette, rgb, vivid

section .bss
alignb 8
idle: resq 1
busy: resq 1
sound: resq 1               ; the volume of the device that plays
round: resd 1

section .text
; Fills in what the bar shows → eax: 1 when something to be seen has changed
proc sys_look
 local %$t, 16
 local %$m, MEMORYSTATUSEX_size
 local %$p, SYSTEM_POWER_STATUS_size
 local %$idle
 local %$kernel
 local %$user
 local %$before, 80
 begin
 lea rsi, [s_cpu]
 lea rdi, [%$before]
 mov ecx, 13
 rep movsd
 inv GetLocalTime, &%$t
 movzx eax, word [%$t + 8]
 mov [s_hour], eax
 movzx eax, word [%$t + 10]
 mov [s_minutes], eax
 movzx eax, word [%$t + 6]
 mov [s_day], eax
 movzx eax, word [%$t + 4]
 mov [s_weekday], eax

 mov dword [%$m], MEMORYSTATUSEX_size
 inv GlobalMemoryStatusEx, &%$m
 mov rax, [%$m + MEMORYSTATUSEX.ull_total_phys]
 mov [s_mem_total], rax
 cvtsi2ss xmm1, rax
 sub rax, [%$m + MEMORYSTATUSEX.ull_avail_phys]
 mov [s_mem_used], rax
 cvtsi2ss xmm0, rax
 divss xmm0, xmm1
 movss [s_mem], xmm0

 inv GetSystemTimes, &%$idle, &%$kernel, &%$user
 mov rax, [%$kernel]        ; has the idle time in it
 add rax, [%$user]
 mov rcx, rax
 sub rcx, [busy]
 mov [busy], rax
 mov rax, [%$idle]
 mov rdx, rax
 sub rdx, [idle]
 mov [idle], rax
 test rcx, rcx
 jle .same
 cvtsi2ss xmm1, rdx
 cvtsi2ss xmm2, rcx
 divss xmm1, xmm2
 lf xmm0, 1.0
 subss xmm0, xmm1
 mfop xmm0, max, 0.0
 movss [s_cpu], xmm0
.same:
 lea rdi, [s_cpu_log]
 lea rsi, [s_cpu_log + 4]
 mov ecx, 29
 rep movsd
 mov eax, [s_cpu]
 mov [s_cpu_log + 29 * 4], eax

 inv GetSystemPowerStatus, &%$p
 movzx eax, byte [%$p + SYSTEM_POWER_STATUS.battery_life_percent]
 test byte [%$p + SYSTEM_POWER_STATUS.battery_flag], 128
 jnz .none
 cmp eax, 100
 jbe .battery
.none:
 mov eax, -1
.battery:
 mov [s_battery], eax
 movzx eax, byte [%$p + SYSTEM_POWER_STATUS.ac_line_status]
 cmp eax, 1
 sete al
 movzx eax, al
 mov [s_plugged], eax

 mov eax, [round]
 inc dword [round]
 test eax, 7
 jnz .quick
 lw rcx, "C:\"
 inv GetDiskFreeSpaceExW, rcx, &%$idle, &%$kernel, 0
 mov rax, [%$idle]
 mov [s_free], rax
 mov rax, [%$kernel]
 mov [s_total], rax
.quick:
 lea rsi, [s_cpu]
 lea rdi, [%$before]
 mov ecx, 13
 repe cmpsd
 setne al
 movzx eax, al
 leave_
endproc

; The name of whoever is here, and their first name for the greeting
proc who
 local %$b, 512
 local %$n
 begin
 mov dword [%$n], 256
 inv GetUserNameExW, 3, &%$b, &%$n
 test al, al
 jz .short
 cmp dword [%$n], 0
 jne .put
.short:
 mov dword [%$n], 256
 inv GetUserNameW, &%$b, &%$n
.put:
 lea rcx, [%$b]
 call wkeep
 mov [user], rax
 lea rcx, [%$b]
 call wkeep
 mov [greeting_name], rax
.letter:
 cmp word [rax], 0
 je .out
 cmp word [rax], ' '
 je .cut
 add rax, 2
 jmp .letter
.cut:
 mov word [rax], 0
.out:
 leave_
endproc

; The colours as Windows is set: dark or light, and its accent
proc colours
 local %$v
 local %$n
 begin
 mov dword [%$n], 4
 mov dword [%$v], 0
 mov rcx, 0xffffffff80000001
 lw rdx, "Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
 lw r8, "SystemUsesLightTheme"
 inv RegGetValueW, rcx, rdx, r8, 0x10, 0, &%$v, &%$n
 mov esi, [%$v]
 xor esi, 1
 ; Unless the settings say otherwise
 lw rcx, "look.theme"
 call cfg_get
 test rax, rax
 jz .auto
 mov rdi, rax
 lw rdx, "dark"
 call_ wsame, rdi
 test eax, eax
 cmovnz esi, eax
 lw rdx, "light"
 call_ wsame, rdi
 test eax, eax
 jz .auto
 xor esi, esi
.auto:
 mov dword [%$v], 0xff7aa2f7
 inv DwmGetColorizationColor, &%$v, &%$n
 mov ecx, [%$v]
 and ecx, 0xffffff
 call rgb
 mov rcx, rax
 call vivid
 mov rbx, rax
 ; One of our own, as `#rrggbb`
 lw rcx, "look.accent"
 call cfg_get
 test rax, rax
 jz .tint
 cmp word [rax], '#'
 jne .tint
 xor ecx, ecx
 mov edx, 6
.digit:
 add rax, 2
 movzx r8d, word [rax]
 or r8d, 32
 sub r8d, '0'
 cmp r8d, 10
 jb .add
 sub r8d, 'a' - '0' - 10
 cmp r8d, 16
 jae .tint
.add:
 shl ecx, 4
 or ecx, r8d
 dec edx
 jnz .digit
 call rgb
 mov rbx, rax
.tint:
 lw rcx, "look.tint"
 call_ cfg_int, _, 62
 cvtsi2ss xmm2, eax
 mfop xmm2, mul, 0.01
 mov rcx, rbx
 call_ palette, _, rsi
 leave_
endproc
