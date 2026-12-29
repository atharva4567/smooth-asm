; Quick settings, what the island with the clock grows into, and the page about power behind them.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "power.inc"
%include "quick.inc"
extern p_area, p_icon, p_arc, ui_plate, ui_gem, spot, alpha, percent, wint, wcopy, wsame, scratch, cfg_int, cfg_put_int, cfg_set, app_of
extern battery_there, battery_percent, battery_plugged, battery_charging, battery_saver, battery_minutes, power_mode, plans, plans_n
extern power_begin, power_watch, power_look, power_battery, power_mode_set, power_plan_set, power_light, power_light_set, power_demo
extern tray_count, tray_paint, tray_click, tray_menu_key, tray_end_task, quick_pick
; from the other parts
extern panel_wifi, panel_bluetooth, panel_sound, panel_settings
extern net_wifi, net_bluetooth, net_name, net_bt_name, net_wifi_power, net_bluetooth_power, net_devices
extern sound_set, sound_mute, sound_name, sound_phones
extern home_quiet, day_timer, day_stop

PAD equ __float32__(16.0)
WIDTH equ __float32__(384.0)
LABEL equ 192               ; letters

panel_ quick, TP_SOUND | TP_NET | TP_POWER | TP_TIMER | TP_SETTINGS, I_STATUS, 28.0
; By hand, because `power_open` is something of Start's.
section .data
align 8
global panel_power
panel_power: dq pw_size, pw_draw, 0, quick_act, quick_open, quick_close
 dd TP_POWER | TP_SETTINGS, I_STATUS, __float32__(28.0), 0

section .bss
alignb 8
listener: resq 1            ; who uses the microphone: a program or the id of an app, or 0
ears: resw 260 * 2          ; two places for it, in turn
ears_at: resd 1
labels: resw LABEL * 8      ; the names of the wide tiles for those who cannot see them, and of their arrows

section .rdata
align 8
mode_names: dq .low, .middle, .high
wide .low, W("Efficiency")
wide .middle, W("Balanced")
wide .high, W("Performance")

section .text
proc quick_begin
 begin
 call power_begin
 leave_
endproc
quick_open:
 sub rsp, 40
 call power_look
 call net_devices           ; which one is connected
 mov ecx, 1
 call power_watch
 add rsp, 40
 ret
quick_close:
 sub rsp, 40
 xor ecx, ecx
 call power_watch
 add rsp, 40
 ret

; --- parts ---

; At most r8d letters of text rdx to rcx → rax: the end, where the zero is
quick_put:
 mov ax, [rdx]
 test ax, ax
 jz .end
 dec r8d
 js .end
 mov [rcx], ax
 add rcx, 2
 add rdx, 2
 jmp quick_put
.end:
 mov word [rcx], 0
 mov rax, rcx
 ret
; edx minutes to rcx as `5h 12m` → rax: the end
proc quick_span
 begin
 mov eax, edx
 mov r12d, 'd'
 mov r13d, 'h'
 mov r8d, 60
 xor edx, edx
 cmp eax, 1440
 jb .hours
 div r8d
 mov r8d, 24
 xor edx, edx
 jmp .two
.hours:
 mov r12d, 'h'
 mov r13d, 'm'
 cmp eax, 60
 jb .one
.two:
 div r8d
 mov ebx, edx
 call_ wint, rcx, rax
 mov [rax], r12w
 mov word [rax + 2], ' '
 lea rcx, [rax + 4]
 mov eax, ebx
.one:
 call_ wint, rcx, rax
 mov [rax], r13w
 mov word [rax + 2], 0
 add rax, 2
 leave_
endproc

; The line on top, with the way back: title rdx, rectangle rcx, which gets smaller
proc quick_head
 local %$h, 16
 local %$b, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 cut top, rbx, 36.0, %$h
 cut top, rbx, 12.0, _
 cut left, %$h, 34.0, %$b
 middle %$b, 32.0, 32.0, %$b
 lw rax, "Back"
 call_ ui_icon_button, &%$b, 0xE72B, A_PANEL, &panel_quick, rax
 cut left, %$h, 8.0, _
 text_ rsi, &%$h, 1500, 600, &c_text
 leave_
endproc

; A wide tile: the left part switches, the arrow leads further. Rectangle rcx, icon edx, title r8, what is below it r9,
; [fifth]: on, [sixth]: act, [seventh]: its data, [eighth]: the PANEL behind the arrow or 0, [ninth]: which tile it is, from 0
proc quick_wide
 local %$a, 16
 local %$i, 16
 local %$r, 16
 local %$round
 begin
 mov rbx, rcx
 mov r12d, edx
 mov rsi, r8
 mov rdi, r9
 lea r13, [c_card]
 cmp dword [rbp + 48], 0
 je .plate
 lea rcx, [c_accent]
 lf xmm1, 0.24
 call alpha
 mov r13, rax
.plate:
 lf xmm1, 20.0
 call_ ui_plate, rbx, _, r13
 imul r14d, dword [rbp + 80], LABEL * 4
 lea rax, [labels]
 add r14, rax
 call_ wcopy, r14, rsi
 mov dword [rax], ':' | ' ' << 16
 lea rcx, [rax + 4]
 call_ quick_put, rcx, rdi, LABEL - 32
 mov dword [%$round], __float32__(20.0)
 call_ spot, rbx, dword [rbp + 56], [rbp + 64], r14, dword [%$round]
 last_ role, ROLE_TOGGLE
 mov ecx, [rbp + 48]
 last_ value, ecx
 inset_ rbx, 11.0, 0.0, %$a
 cut left, %$a, 36.0, %$i
 middle %$i, 36.0, 36.0, %$i
 lf xmm1, 18.0
 cmp dword [rbp + 48], 0
 je .off
 call_ ui_gem, &%$i, _, &c_accent
 lea r13, [c_on_accent]
 jmp .icon
.off:
 call_ ui_plate, &%$i, _, &c_track
 lea r13, [c_text]
.icon:
 call_ p_icon, r12, &%$i, 1600, r13
 cut left, %$a, 10.0, _
 cmp qword [rbp + 72], 0
 je .words
 cut right, %$a, 22.0, %$i
 call_ p_icon, 0xE76C, &%$i, 1100, &c_dim
 mf [%$r], [%$i], sub, 6.0
 mf [%$r + 8], [rbx], add, [rbx + 8], sub, [%$r]
 mov eax, [rbx + 4]
 mov [%$r + 4], eax
 mov eax, [rbx + 12]
 mov [%$r + 12], eax
 add r14, LABEL * 2
 call_ wcopy, r14, rsi
 lw rdx, ": more"
 call_ wcopy, rax
 call_ spot, &%$r, A_PANEL, [rbp + 72], r14, dword [%$round]
.words:
 mf [%$a + 4], [%$a + 12], mul, 0.5, add, [%$a + 4], sub, 18.0
 ff [%$a + 12], 18.0
 text_ rsi, &%$a, 1300, 600, &c_text
 mf [%$a + 4], [%$a + 4], add, 19.0
 ff [%$a + 12], 16.0
 text_ rdi, &%$a, 1150, 400, &c_dim
 leave_
endproc

; A small tile: rectangle rcx, icon edx, label r8, act r9d, [fifth]: its data, [sixth]: 1 on, 0 off, -1 when it is no switch
proc quick_small
 local %$r, 16
 local %$round
 begin
 mov rbx, rcx
 mov r12d, edx
 mov rsi, r8
 mov r13d, r9d
 lf xmm1, 18.0
 cmp dword [rbp + 56], 1
 je .lit
 call_ ui_plate, rbx, _, &c_card
 lea r14, [c_text]
 lea r15, [c_dim]
 jmp .icon
.lit:
 call_ ui_gem, rbx, _, &c_accent
 lea r14, [c_on_accent]
 mov r15, r14
.icon:
 copy_ %$r, rbx
 mf [%$r + 4], [%$r + 4], add, 9.0
 ff [%$r + 12], 24.0
 call_ p_icon, r12, &%$r, 1700, r14
 mf [%$r], [rbx], add, 3.0
 mf [%$r + 4], [rbx + 4], add, [rbx + 12], sub, 25.0
 mf [%$r + 8], [rbx + 8], sub, 6.0
 ff [%$r + 12], 16.0
 text_ rsi, &%$r, 1080, 400 | CENTER, r15
 mov dword [%$round], __float32__(18.0)
 call_ spot, rbx, r13, [rbp + 48], rsi, dword [%$round]
 mov ecx, [rbp + 56]
 test ecx, ecx
 js .out
 last_ role, ROLE_TOGGLE
 last_ value, ecx
.out:
 leave_
endproc

; One line of several to choose from: rectangle rcx, label rdx, r8d: chosen, act r9d, [fifth]: its data
proc quick_choice
 local %$a, 16
 local %$i, 16
 local %$round
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov edi, r8d
 mov r12d, r9d
 lea r13, [c_card]
 test edi, edi
 jz .plate
 lea rcx, [c_accent]
 lf xmm1, 0.22
 call alpha
 mov r13, rax
.plate:
 lf xmm1, 14.0
 call_ ui_plate, rbx, _, r13
 inset_ rbx, 14.0, 0.0, %$a
 mov r13d, 400
 test edi, edi
 jz .label
 cut right, %$a, 20.0, %$i
 call_ p_icon, 0xE73E, &%$i, 1300, &c_accent
 mov r13d, 600
.label:
 text_ rsi, &%$a, 1300, r13, &c_text
 mov dword [%$round], __float32__(12.0)
 call_ spot, rbx, r12, [rbp + 48], rsi, dword [%$round]
 last_ role, ROLE_RADIO
 last_ value, edi
 leave_
endproc

; --- the first page ---

; The brightness of the screen this is on, or of the first that has one → rax: which one, 0 for none, xmm0
proc quick_screen
 begin
 xor ecx, ecx
 cmp dword [demo_on], 0
 jne .ask
 inv MonitorFromWindow, [input_w], 2
 mov rcx, rax
.ask:
 call power_light
 leave_
endproc

proc quick_size
 local %$h
 begin
 mov rbx, rcx
 mf [%$h], xmm1, sub, 24.0
 call quick_screen
 lf xmm3, 412.0
 test rax, rax
 jz .dark
 mfop xmm3, add, 48.0
.dark:
 movss [rbx + 4], xmm3
 call tray_count
 test eax, eax
 jz .fit
 add eax, 7
 shr eax, 3
 cvtsi2ss xmm3, eax
 mfop xmm3, mul, 42.0
 mfop xmm3, add, 36.0
 addss xmm3, [rbx + 4]
 movss [rbx + 4], xmm3
.fit:
 mov dword [rbx], WIDTH
 mf [rbx + 4], [rbx + 4], min, [%$h]
 leave_
endproc

proc quick_draw
 local %$a, 16
 local %$row, 16
 local %$c, 16
 local %$light
 local %$on, 32
 begin
 call power_battery
 inset_ p_area, 16.0, 16.0, %$a

 cut top, %$a, 62.0, %$row
 lf xmm1, 8.0
 call_ cell, &%$row, 2, 0, &%$c
 lea rcx, [%$c]
 call quick_network
 lf xmm1, 8.0
 call_ cell, &%$row, 2, 1, &%$c
 lea rcx, [%$c]
 call quick_bluetooth
 cut top, %$a, 8.0, _
 cut top, %$a, 62.0, %$row
 lf xmm1, 8.0
 call_ cell, &%$row, 2, 0, &%$c
 lea rcx, [%$c]
 call quick_sound
 lf xmm1, 8.0
 call_ cell, &%$row, 2, 1, &%$c
 lea rcx, [%$c]
 call quick_power
 cut top, %$a, 12.0, _

 call quick_screen
 test rax, rax
 jz .volume
 mov rsi, rax
 movss [%$light], xmm0
 cut top, %$a, 38.0, %$c
 lw rax, "Brightness"
 movss xmm1, [%$light]
 call_ ui_slider, &%$c, 0xE706, Q_LIGHT | A_SLIDE, rsi, rax
 cut top, %$a, 10.0, _
.volume:
 cut top, %$a, 38.0, %$c
 call quick_speaker
 mov edx, eax
 lw rax, "Volume"
 xorps xmm1, xmm1
 cmp dword [s_muted], 0
 jne .slide
 movss xmm1, [s_volume]
.slide:
 call_ ui_slider, &%$c, _, Q_VOLUME | A_SLIDE, 0, rax
 cut top, %$a, 10.0, _

 ; What is on, tile by tile
 lea rdi, [%$on]
 mov eax, -1
 mov ecx, 8
 rep stosd
 lw rcx, "alerts.do_not_disturb"
 call_ cfg_int, _, 0
 mov [%$on], eax
 mov eax, [home_quiet]
 mov [%$on + 4], eax
 mov eax, [palette_dark]
 mov [%$on + 8], eax
 lea rsi, [.tiles]
 xor edi, edi
.tile:
 test edi, 3
 jnz .same
 cut top, %$a, 66.0, %$row
 cut top, %$a, 8.0, _
.same:
 mov eax, edi
 and eax, 3
 lf xmm1, 8.0
 call_ cell, &%$row, 4, rax, &%$c
 mov r8, [rsi + 8]
 mov r10, [rsi + 16]
 cmp edi, 2
 jne .label
 cmp dword [palette_dark], 0
 jne .label
 lw r8, "Light"
.label:
 call_ quick_small, &%$c, dword [rsi], _, dword [rsi + 4], r10, dword [%$on + rdi * 4]
 add rsi, 24
 inc edi
 cmp edi, 8
 jb .tile
 cut top, %$a, 4.0, _

 ; The icons of the notification area
 call tray_count
 test eax, eax
 jz .foot
 cut top, %$a, 28.0, %$c
 inset_ %$c, 4.0, 0.0, %$c
 lw rcx, "In the background"
 text_ rcx, &%$c, 1250, 600, &c_dim
 lea rcx, [%$a]
 call tray_paint
 cut top, %$a, 8.0, _
.foot:
 cut top, %$a, 36.0, %$row
 cut right, %$row, 36.0, %$c
 lw rax, "Power"
 call_ ui_icon_button, &%$c, 0xE7E8, A_MENU, &power_menu, rax
 cut right, %$row, 36.0, %$c
 lw rax, "Settings"
 call_ ui_icon_button, &%$c, 0xE713, A_PANEL, &panel_settings, rax
 cut right, %$row, 36.0, %$c
 lw rax, "Lock"
 call_ ui_icon_button, &%$c, 0xE72E, A_LOCK, 0, rax
 lea rcx, [%$row]
 call quick_state
 leave_
[section .rdata]
align 8
%macro tile_ 4
 dd %1, %2
 dq %3, %4
%endmacro
.tiles:
 tile_ 0xEA8F, Q_QUIET, .quiet, 0
 tile_ 0xF272, Q_FOCUS, .focus, 0
 tile_ 0xE771, Q_THEME, .dark, 0
 tile_ 0xE8B9, A_OPEN, .shot, .shot_at
 tile_ 0xEF3C, Q_PICK, .picker, 0
 tile_ 0xF08C, A_OPEN, .night, .night_at
 tile_ 0xEC15, A_OPEN, .cast, .cast_at
 tile_ 0xE776, A_OPEN, .access, .access_at
wide .quiet, W("Quiet")
wide .focus, W("Focus")
wide .dark, W("Dark")
wide .shot, W("Screenshot")
wide .shot_at, W("ms-screenclip:")
wide .picker, W("Colour picker")
wide .night, W("Night light")
wide .night_at, W("ms-settings:nightlight")
wide .cast, W("Cast")
wide .cast_at, W("ms-settings-connectabledevices:devicediscovery")
wide .access, W("Accessibility")
wide .access_at, W("ms-settings:easeofaccess")
__?SECT?__
endproc

; The icon of the network → eax
quick_net_icon:
 mov eax, 0xF384
 cmp dword [s_net], 1
 jb .out
 mov eax, 0xE839
 je .out
 mov ecx, [s_bars]
 cmp ecx, 4
 jbe .some
 mov ecx, 4
.some:
 lea rax, [.bars]
 movzx eax, word [rax + rcx * 2]
.out:
 ret
[section .rdata]
align 2
.bars: dw 0xEB5E, 0xE872, 0xE873, 0xE874, 0xE701
__?SECT?__
; The icon of the volume → eax
quick_speaker:
 mov eax, 0xE74F
 cmp dword [s_muted], 0
 jne .out
 mf xmm0, [s_volume], mul, 100.0
 cvttss2si ecx, xmm0
 mov eax, 0xE992
 test ecx, ecx
 jle .out
 inc eax
 cmp ecx, 33
 jbe .out
 inc eax
 cmp ecx, 66
 jbe .out
 inc eax
.out:
 ret

; The tile of the network in rectangle rcx
proc quick_network
 begin
 mov rbx, rcx
 mov rsi, [net_name]
 lw rdi, "Not connected"
 test rsi, rsi
 jz .nameless
 cmp word [rsi], 0
 je .nameless
 mov rdi, rsi
.named:
 cmp dword [net_wifi], 0
 jl .cable
 cmp dword [s_net], 2
 jne .both
.radio:
 mov r12d, [net_wifi]
 xor r13d, r13d             ; a click turns it round
 test r12d, r12d
 sete r13b
 call quick_net_icon
 mov edx, eax
 test r12d, r12d
 jnz .on
 mov edx, 0xEB5E
 lw rdi, "Off"
.on:
 lw r8, "Wi-Fi"
 call_ quick_wide, rbx, _, _, rdi, r12, Q_WIFI, r13, &panel_wifi, 0
 jmp .out
.nameless:
 cmp dword [net_wifi], 0
 jge .radio
 jmp .named
.both:
 ; On a cable, but there is a radio as well.
 call quick_net_icon
 mov edx, eax
 lw r8, "Network"
 call_ quick_wide, rbx, _, _, rdi, dword [s_online], A_PANEL, &panel_wifi, &panel_wifi, 0
 jmp .out
.cable:
 call quick_net_icon
 mov edx, eax
 lw r8, "Network"
 lw rax, "ms-settings:network"
 call_ quick_wide, rbx, _, _, rdi, dword [s_online], A_OPEN, rax, 0, 0
.out:
 leave_
endproc
proc quick_bluetooth
 begin
 mov rbx, rcx
 lw rdi, "Not available"
 lw r12, "ms-settings:bluetooth"
 mov r13d, A_OPEN
 xor r14d, r14d             ; the page behind it
 xor esi, esi
 mov eax, [net_bluetooth]
 test eax, eax
 js .draw
 mov esi, eax
 lea r14, [panel_bluetooth]
 mov r13d, Q_BLUETOOTH
 mov r12d, 1
 lw rdi, "Off"
 test esi, esi
 jz .draw
 xor r12d, r12d
 mov rdi, [net_bt_name]
 test rdi, rdi
 jnz .draw
 lw rdi, "On"
.draw:
 lw r8, "Bluetooth"
 call_ quick_wide, rbx, 0xE702, _, rdi, rsi, r13, r12, r14, 1
 leave_
endproc
proc quick_sound
 begin
 mov rbx, rcx
 mov r12d, 0xE7F5
 xor esi, esi
 mov rdi, [sound_name]
 test rdi, rdi
 jnz .there
 lw rdi, "No output"
 jmp .draw
.there:
 cmp dword [s_muted], 0
 sete sil
 cmp dword [sound_phones], 0
 je .draw
 inc r12d                   ; headphones
.draw:
 lw r8, "Sound"
 call_ quick_wide, rbx, r12, _, rdi, rsi, Q_MUTE, 0, &panel_sound, 2
 leave_
endproc
proc quick_power
 begin
 mov rbx, rcx
 xor esi, esi               ; whether it saves
 lea rdi, [.nothing]
 mov eax, [power_mode]
 test eax, eax
 js .plan
 sete sil
 lea rcx, [mode_names]
 mov rdi, [rcx + rax * 8]
 jmp .battery
.plan:
 lea rdx, [plans]
 mov ecx, [plans_n]
.next:
 test ecx, ecx
 jz .battery
 cmp dword [rdx + PLAN.active], 0
 jne .active
 add rdx, PLAN_size
 dec ecx
 jmp .next
.active:
 lea rdi, [rdx + PLAN.name]
.battery:
 cmp dword [battery_there], 0
 je .icon
 or esi, [battery_saver]
.icon:
 mov edx, 0xEC4A
 test esi, esi
 jz .draw
 mov edx, 0xEC0A
.draw:
 lw r8, "Power"
 lea rax, [panel_power]
 call_ quick_wide, rbx, _, _, rdi, rsi, A_PANEL, rax, rax, 3
 leave_
[section .rdata]
align 2
.nothing: dw 0
__?SECT?__
endproc

; How the battery is, or who listens, in rectangle rcx
proc quick_state
 local %$i, 16
 begin
 mov rbx, rcx
 mov ecx, 1024
 call scratch
 mov rsi, rax
 cmp dword [battery_there], 0
 je .ears
 mov eax, [battery_percent]
 add eax, 5
 xor edx, edx
 mov ecx, 10
 div ecx
 cmp eax, ecx
 cmova eax, ecx
 cmp dword [battery_plugged], 0
 je .unplugged
 add eax, 11
.unplugged:
 lea rcx, [.icons]
 movzx r12d, word [rcx + rax * 2]
 cut left, rbx, 24.0, %$i
 call_ p_icon, r12, &%$i, 1800, &c_text
 mov edx, [battery_percent]
 call_ wint, rsi, rdx
 mov dword [rax], '%'
 add rax, 2
 cmp dword [battery_minutes], 0
 jl .text
 lw rdx, " · "
 call_ wcopy, rax
 call_ quick_span, rax, dword [battery_minutes]
 jmp .text
.ears:
 mov rdi, [listener]
 test rdi, rdi
 jz .out
 cut left, rbx, 20.0, %$i
 call_ p_icon, 0xE720, &%$i, 1400, &c_warn
 call_ app_of, rdi
 test rax, rax
 jz .program
 mov rdx, [rax + REC.name]
 jmp .name
.program:
 ; What comes after the last stroke, if it is a path
 mov rdx, rdi
.letter:
 mov ax, [rdi]
 test ax, ax
 jz .name
 add rdi, 2
 cmp ax, '\'
 jne .letter
 mov rdx, rdi
 jmp .letter
.name:
 call_ quick_put, rsi, _, 300
 lw rdx, " is listening"
 call_ wcopy, rax
.text:
 cut left, rbx, 6.0, _
 text_ rsi, rbx, 1250, 400, &c_dim
.out:
 leave_
[section .rdata]
align 2
.icons: dw 0xE850, 0xE851, 0xE852, 0xE853, 0xE854, 0xE855, 0xE856, 0xE857, 0xE858, 0xE859, 0xE83F
 dw 0xE85A, 0xE85B, 0xE85C, 0xE85D, 0xE85E, 0xE85F, 0xE860, 0xE861, 0xE862, 0xE83E, 0xEA93
__?SECT?__
endproc

; --- the page about power ---

proc pw_size
 local %$h
 begin
 mov rbx, rcx
 mf [%$h], xmm1, sub, 24.0
 call power_battery
 lf xmm3, 152.0
 cmp dword [battery_there], 0
 je .mode
 mfop xmm3, add, 76.0
.mode:
 cmp dword [power_mode], 0
 jl .plans
 mfop xmm3, add, 80.0
.plans:
 cvtsi2ss xmm0, dword [plans_n]
 mfop xmm0, mul, 42.0
 addss xmm3, xmm0
 mov dword [rbx], WIDTH
 minss xmm3, [%$h]
 movss [rbx + 4], xmm3
 leave_
endproc
proc pw_draw
 local %$a, 16
 local %$r, 16
 local %$q, 16
 local %$c, 16
 begin
 call power_battery
 inset_ p_area, 16.0, 16.0, %$a
 lw rdx, "Power"
 call_ quick_head, &%$a
 cmp dword [battery_there], 0
 je .mode
 cut top, %$a, 64.0, %$r
 cut top, %$a, 12.0, _
 lea rcx, [%$r]
 call ui_card
 inset_ %$r, 16.0, 0.0, %$r
 cut left, %$r, 44.0, %$q
 mf [%$c], [%$q + 8], mul, 0.5, add, [%$q]
 mf [%$c + 4], [%$q + 12], mul, 0.5, add, [%$q + 4]
 ff [%$c + 8], 18.0
 lf xmm1, 4.5
 lf xmm2, 1.0
 call_ p_arc, &%$c, _, _, &c_track
 lea rsi, [c_good]
 cmp dword [battery_percent], 15
 ja .ring
 cmp dword [battery_plugged], 0
 jne .ring
 lea rsi, [c_bad]
.ring:
 cvtsi2ss xmm2, dword [battery_percent]
 mfop xmm2, div, 100.0
 lf xmm1, 4.5
 call_ p_arc, &%$c, _, _, rsi
 cut left, %$r, 12.0, _
 mf [%$r + 4], [%$r + 12], mul, 0.5, add, [%$r + 4], sub, 21.0
 ff [%$r + 12], 22.0
 mov ecx, 128
 call scratch
 mov rsi, rax
 mov edx, [battery_percent]
 call_ wint, rsi, rdx
 mov dword [rax], '%'
 text_ rsi, &%$r, 1700, 600, &c_text
 lw rdi, "Charging"
 cmp dword [battery_charging], 0
 jne .how
 lw rdi, "Plugged in"
 cmp dword [battery_plugged], 0
 jne .how
 lw rdi, "On battery"
 cmp dword [battery_minutes], 0
 jl .how
 call_ quick_span, rsi, dword [battery_minutes]
 lw rdx, " left"
 call_ wcopy, rax
 mov rdi, rsi
.how:
 mf [%$r + 4], [%$r + 4], add, 23.0
 ff [%$r + 12], 18.0
 text_ rdi, &%$r, 1250, 400, &c_dim
.mode:
 cmp dword [power_mode], 0
 jl .plan
 lw rdx, "Mode"
 call_ quick_title, &%$a
 cut top, %$a, 40.0, %$r
 call_ ui_segments, &%$r, &mode_names, 3, dword [power_mode], Q_MODE
 cut top, %$a, 12.0, _
.plan:
 lw rdx, "Plan"
 call_ quick_title, &%$a
 lea rsi, [plans]
 xor edi, edi
.next:
 cmp edi, [plans_n]
 jae .settings
 cut top, %$a, 42.0, %$r
 inset_ %$r, 0.0, 2.0, %$r
 call_ quick_choice, &%$r, &rsi + PLAN.name, dword [rsi + PLAN.active], Q_PLAN, rdi
 add rsi, PLAN_size
 inc edi
 jmp .next
.settings:
 cut top, %$a, 8.0, _
 cut top, %$a, 36.0, %$r
 lw rdx, "Power settings"
 lw r9, "ms-settings:powersleep"
 call_ ui_press, &%$r, _, A_OPEN, _, 0, 0
 leave_
endproc
; A small heading rdx off the top of rectangle rcx
proc quick_title
 local %$r, 16
 begin
 mov rsi, rdx
 cut top, rcx, 28.0, %$r
 inset_ %$r, 4.0, 0.0, %$r
 text_ rsi, &%$r, 1250, 600, &c_dim
 leave_
endproc

; --- what clicks do ---

; For both pages. ecx: act, rdx: data, xmm2: where a slider is
proc quick_act
 local %$v
 begin
 and ecx, ~A_SLIDE
 mov rsi, rdx
 movss [%$v], xmm2
%macro q_ 2
 cmp ecx, %1
 je %2
%endmacro
 q_ Q_WIFI, .wifi
 q_ Q_BLUETOOTH, .bluetooth
 q_ Q_MUTE, .mute
 q_ Q_LIGHT, .light
 q_ Q_VOLUME, .volume
 q_ Q_QUIET, .quiet
 q_ Q_FOCUS, .focus
 q_ Q_THEME, .theme
 q_ Q_PICK, .pick
 q_ Q_TRAY, .tray
 q_ Q_TRAY_MENU, .tray_menu
 q_ Q_MODE, .mode
 q_ Q_PLAN, .plan
 q_ Q_END, .end
 xor eax, eax
 jmp .out
.wifi:
 call_ net_wifi_power, rsi
 jmp .paint
.bluetooth:
 call_ net_bluetooth_power, rsi
 jmp .paint
.mute:
 call sound_mute
 jmp .paint
.light:
 movss xmm1, [%$v]
 call_ power_light_set, rsi
 jmp .paint
.volume:
 movss xmm1, [%$v]
 call sound_set
 jmp .paint
.quiet:
 lw rcx, "alerts.do_not_disturb"
 call_ cfg_int, _, 0
 xor edx, edx
 test eax, eax
 sete dl
 lw rcx, "alerts.do_not_disturb"
 call_ cfg_put_int, _, rdx
 jmp .paint
.focus:
 cmp dword [home_quiet], 0
 je .begin
 call day_stop
 jmp .paint
.begin:
 lw rcx, "home.focus_minutes"
 call_ cfg_int, _, 25
 mov ecx, 1
 cmp eax, ecx
 cmovl eax, ecx
 mov ecx, 240
 cmp eax, ecx
 cmovg eax, ecx
 imul ecx, eax, 60
 call_ day_timer, _, 1
 jmp .paint
.theme:
 lw rcx, "look.theme"
 lw rdx, "light"
 cmp dword [palette_dark], 0
 jne .put
 lw rdx, "dark"
.put:
 call cfg_set
 jmp .paint
.pick:
 call quick_pick
 mov eax, SHUT
 jmp .out
.tray:
 call_ tray_click, rsi, 0
 xor eax, eax
 jmp .out
.tray_menu:
 call_ tray_menu_key, rsi
 test eax, eax
 jnz .nothing
 call_ tray_click, rsi, 1
.nothing:
 xor eax, eax
 jmp .out
.end:
 call_ tray_end_task, rsi
 xor eax, eax
 jmp .out
.mode:
 call_ power_mode_set, rsi
 jmp .lay
.plan:
 call_ power_plan_set, rsi
.lay:
 mov eax, LAY                ; a plan may have no modes
 jmp .out
.paint:
 mov eax, PAINT
.out:
 leave_
endproc

; The menu of the button with the sign for off
proc power_menu
 begin
 lea rsi, [.items]
.next:
 mov rdx, [rsi + 8]
 test rdx, rdx
 jnz .item
 cmp dword [rsi], 0
 je .out
 call menu_line
 jmp .on
.item:
 call_ menu_item, dword [rsi], _, dword [rsi + 4], 0
.on:
 add rsi, 16
 jmp .next
.out:
 leave_
[section .rdata]
align 8
.items: dd 0xE72E, A_LOCK
 dq .lock
 dd 0xE708, A_SLEEP
 dq .sleep
 dd 0xF3B1, A_SIGN_OUT
 dq .sign_out
 dd 1, 0
 dq 0                       ; a line
 dd 0xE777, A_RESTART
 dq .restart
 dd 0xE7E8, A_SHUT
 dq .shut
 dq 0, 0
wide .lock, W("Lock")
wide .sleep, W("Sleep")
wide .sign_out, W("Sign out")
wide .restart, W("Restart")
wide .shut, W("Shut down")
__?SECT?__
endproc

; --- who listens ---

; Looks who uses the microphone now → `listener`. The thread of power.asm calls it while a page is open.
; Windows writes down when each program began and when it stopped, 0 for not yet.
proc quick_ears
 local %$name, 528
 local %$key
 local %$n
 local %$time
 begin
 cmp dword [demo_on], 0
 jne .out
 xor esi, esi               ; apps first, then programs
.kind:
 lw rdx, "Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone"
 test esi, esi
 jz .open
 lw rdx, "Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone\NonPackaged"
.open:
 mov rcx, 0xffffffff80000001
 inv RegOpenKeyExW, rcx, rdx, 0, 0x20019, &%$key
 test eax, eax
 jnz .on
 xor edi, edi
.next:
 mov dword [%$n], 260
 inv RegEnumKeyExW, [%$key], rdi, &%$name, &%$n, 0, 0, 0, 0
 test eax, eax
 jnz .shut
 inc edi
 lw r8, "LastUsedTimeStart"
 call .when
 jnz .next
 cmp qword [%$time], 0
 je .next
 lw r8, "LastUsedTimeStop"
 call .when
 jnz .next
 cmp qword [%$time], 0
 jne .next
 ; Programs are written with # for the strokes of their path.
 lea rax, [%$name]
.letter:
 cmp word [rax], 0
 je .written
 cmp word [rax], '#'
 jne .other
 mov word [rax], '\'
.other:
 add rax, 2
 jmp .letter
.written:
 ; The parts of Windows itself are not worth telling.
 lw rdx, "\windows\system32\"
 inv StrStrIW, &%$name, rdx
 test rax, rax
 jnz .next
 inv RegCloseKey, [%$key]
 jmp .found
.shut:
 inv RegCloseKey, [%$key]
.on:
 inc esi
 cmp esi, 2
 jb .kind
 xor eax, eax
 xchg rax, [listener]
 test rax, rax
 jz .out
 jmp .tell
.found:
 mov rcx, [listener]
 test rcx, rcx
 jz .new
 call_ wsame, rcx, &%$name
 test eax, eax
 jnz .out
.new:
 xor dword [ears_at], 1
 imul ebx, dword [ears_at], 520
 lea rax, [ears]
 add rbx, rax
 call_ wcopy, rbx, &%$name
 mov [listener], rbx
.tell:
 call_ changed, TP_POWER
.out:
 leave_
.when:
 ; Time r8 of the program → `time`; zero flag: it is there
 mov dword [%$n], 8
 mov qword [%$time], 0
 sub rsp, OUT_ROOM          ; with the way back a multiple of 16
 inv RegGetValueW, [%$key], &%$name, r8, 0xffff, 0, &%$time, &%$n
 add rsp, OUT_ROOM
 test eax, eax
 ret
endproc

; For pictures
proc quick_demo
 begin
 call power_demo
 mov dword [net_wifi], 1
 mov dword [net_bluetooth], 1
 lw rax, "Lighthouse"
 mov [net_name], rax
 lw rax, "Headphones"
 mov [net_bt_name], rax
 mov [sound_name], rax
 mov dword [sound_phones], 1
 leave_
endproc
