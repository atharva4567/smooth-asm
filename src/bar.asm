; The bar: the islands and the pill at rest. Each lays its parts out from left to right; when it does
; not draw, it only measures.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
extern app_menu, s_sky, cfg_get, wsame, pill, pill_height, pill_act, isle_network, isle_ai, isle_github, isle_screentime, isle_wallpaper, panel_memory, panel_cpu, panel_disk, panel_network, panel_ai, panel_github, panel_screentime, panel_wallpaper, panel_weather, panel_quick, panel_home, panel_apps
extern carrying
extern p_icon, p_arc, p_chart, p_area, measure, ui_mark, ui_picture, ui_letter, spot, wint, wtwo, wcopy, wjoin, scratch, wanted, mix, alpha

section .data
grown: dd -1
section .bss
f_x: resd 1
f_h: resd 1
f_draws: resd 1
global bar_apps, island_x, island_w, island_on, bar_order, bar_n, grown, grown_w, grown_x
bar_apps: resd 1            ; how many app buttons fit
global apps_x
apps_x: resd 1              ; where the first of them is on the island
bar_n: resd 1               ; islands in `bar_order`
bar_order: resd ISLANDS     ; from the left; what is not in it is switched off
island_on: resd ISLANDS     ; 1 for those there is room for
grown_w: resd 1             ; how wide that panel is
grown_x: resd 1
alignb 16
f_r: resd 4                 ; the last part
island_x: resd ISLANDS
island_w: resd ISLANDS

section .rdata
align 4
eleven: dd 11.0
sixteen: dd 16.0

%macro gap_ 1
 mf [f_x], [f_x], add, %1
%endmacro

section .text
; Room of width xmm0 for a part → f_r; zero flag: do not draw
global room, load_color, f_x, f_h, f_r, f_draws
room:
 mov eax, [f_x]
 mov [f_r], eax
 mov dword [f_r + 4], 0
 movss [f_r + 8], xmm0
 mov eax, [f_h]
 mov [f_r + 12], eax
 addss xmm0, [f_x]
 movss [f_x], xmm0
 cmp dword [f_draws], 0
 ret

; Text rcx, size edx, weight r8d, colour r9, in the space [fifth] would take, if that is wider: so
; that the island does not twitch with every digit
proc f_text
 local %$w
 begin
 mov rbx, rcx
 mov esi, edx
 mov edi, r8d
 mov r12, r9
 call measure
 movss [%$w], xmm0
 mov rcx, [rbp + 48]
 test rcx, rcx
 jz .alone
 call_ measure, rcx, rsi, rdi
 maxss xmm0, [%$w]
 movss [%$w], xmm0
.alone:
 movss xmm0, [%$w]
 roundss xmm0, xmm0, 2
 mfop xmm0, add, 1.0
 call room
 jz .out
 text_ rbx, &f_r, rsi, rdi, r12
.out:
 leave_
endproc
; Icon ecx, size edx, colour r8
proc f_icon
 begin
 mov ebx, ecx
 mov esi, edx
 mov rdi, r8
 cvtsi2ss xmm0, esi
 mfop xmm0, div, 100.0
 mfop xmm0, add, 2.0
 call room
 jz .out
 call_ p_icon, rbx, &f_r, rsi, rdi
.out:
 leave_
endproc

; Zero: how much xmm0 of something is used → rax: its colour
load_color:
 lea rax, [c_accent]
 comiss xmm0, [.warn]
 jbe .out
 lea rax, [c_warn]
 comiss xmm0, [.bad]
 jbe .out
 lea rax, [c_bad]
.out:
 ret
[section .rdata]
align 4
.warn: dd 0.8
.bad: dd 0.92
__?SECT?__
; A ring of value xmm0 around icon ecx
proc gauge
 local %$v
 local %$c, 16
 begin
 mov ebx, ecx
 movss [%$v], xmm0
 lf xmm0, 24.0
 call room
 jz .out
 mf [%$c], [f_r], add, 12.0
 mf [%$c + 4], [f_h], mul, 0.5
 ff [%$c + 8], 11.0
 lf xmm1, 2.4
 lf xmm2, 1.0
 call_ p_arc, &%$c, _, _, &c_track
 movss xmm0, [%$v]
 call load_color
 lf xmm1, 2.4
 movss xmm2, [%$v]
 call_ p_arc, &%$c, _, _, rax
 call_ p_icon, rbx, &f_r, 1000, &c_dim
.out:
 leave_
endproc
; xmm0 of one as `41%` → rax
proc percent
 begin
 mfop xmm0, max, 0.0
 mfop xmm0, min, 1.0
 mfop xmm0, mul, 100.0
 mfop xmm0, add, 0.5
 cvttss2si ebx, xmm0
 mov ecx, 32
 call scratch
 mov rsi, rax
 call_ wint, rax, rbx
 mov dword [rax], '%'
 mov rax, rsi
 leave_
endproc
; rcx bytes as `27.0 GB` → rax
proc bytes
 begin
 mov rbx, rcx
 mov ecx, 64
 call scratch
 mov rsi, rax
 cvtsi2sd xmm0, rbx
 lw rdi, " GB"
 ld_ xmm1, 1.0e12
 ucomisd xmm0, xmm1
 jb .less
 lw rdi, " TB"
 ld_ xmm1, 1099511627776.0
 jmp .unit
.less:
 ld_ xmm1, 1073741824.0
 mov rax, 1000000000
 cmp rbx, rax
 jae .unit
 lw rdi, " MB"
 ld_ xmm1, 1048576.0
.unit:
 divsd xmm0, xmm1
 ld_ xmm1, 100.0
 ucomisd xmm0, xmm1
 jae .whole
 ld_ xmm1, 10.0
 mulsd xmm0, xmm1
 cvtsd2si rax, xmm0
 xor edx, edx
 mov ecx, 10
 div rcx
 mov ebx, edx
 call_ wint, rsi, rax
 mov word [rax], '.'
 lea rcx, [rax + 2]
 mov edx, ebx
 call wint
 jmp .end
.whole:
 cvtsd2si rdx, xmm0
 mov rcx, rsi
 call wint
.end:
 mov rcx, rax
 mov rdx, rdi
 call wcopy
 mov rax, rsi
 leave_
endproc

; Everything from xmm0 to here can be clicked. ecx: act, rdx: data, r8: label
proc chunk
 local %$r, 16
 begin
 cmp dword [f_draws], 0
 je .out
 mov r9, r8
 mov r8, rdx
 mov edx, ecx
 movss [%$r], xmm0
 ff [%$r + 4], 4.0
 movss xmm1, [f_x]
 subss xmm1, xmm0
 movss [%$r + 8], xmm1
 mf [%$r + 12], [f_h], sub, 8.0
 call_ spot, &%$r, _, _, _, dword [sixteen]
.out:
 leave_
endproc

; Height of island ecx → xmm0
global island_height
island_height:
 cmp ecx, I_PILL
 je pill_height
 lf xmm0, 40.0
 ret
; Lays out island ecx, edx: whether it is drawn → xmm0: its width
proc island
 local %$from
 local %$v
 begin
 mov ebx, ecx
 mov [f_draws], edx
 ff [f_x], 0.0
 call island_height
 movss [f_h], xmm0
 lea rax, [.each]
 movsxd rdx, dword [rax + rbx * 4]
 add rax, rdx
 jmp rax
[section .rdata]
align 4
.each: dd .disk - .each, .memory - .each, .cpu - .each, .status - .each, .pill - .each, .apps - .each, .network - .each, .ai - .each, .github - .each, .screen - .each, .wall - .each
.wifi: dw 0xEB5E, 0xE872, 0xE873, 0xE874, 0xE701
.volume: dw 0xE992, 0xE993, 0xE994, 0xE995
.battery: dw 0xE850, 0xE851, 0xE852, 0xE853, 0xE854, 0xE855, 0xE856, 0xE857, 0xE858, 0xE859, 0xE83F
.charging: dw 0xE85A, 0xE85B, 0xE85C, 0xE85D, 0xE85E, 0xE85F, 0xE860, 0xE861, 0xE862, 0xE83E, 0xEA93
.days: dw __utf16__("Sun"), 0, __utf16__("Mon"), 0, __utf16__("Tue"), 0, __utf16__("Wed"), 0, __utf16__("Thu"), 0, __utf16__("Fri"), 0, __utf16__("Sat"), 0
__?SECT?__

.disk:
 gap_ 10.0
 lf xmm0, 0.0
 cmp qword [s_total], 0
 je .disk_ring
 cvtsi2ss xmm1, qword [s_free]
 cvtsi2ss xmm2, qword [s_total]
 divss xmm1, xmm2
 lf xmm0, 1.0
 subss xmm0, xmm1
.disk_ring:
 mov ecx, 0xEDA2
 call gauge
 gap_ 8.0
 call_ bytes, [s_free]
 call_ f_text, rax, 1300, 600, &c_text, 0
 gap_ 5.0
 lw rcx, "free"
 call_ f_text, rcx, 1250, 400, &c_dim, 0
 lw r8, "Disks"
 lea rdx, [panel_disk]
 jmp .meter
.memory:
 gap_ 10.0
 movss xmm0, [s_mem]
 mov ecx, 0xEEA0
 call gauge
 gap_ 8.0
 movss xmm0, [s_mem]
 call percent
 lw rdx, "88%"
 call_ f_text, rax, 1300, 600, &c_text, rdx
 gap_ 6.0
 call_ bytes, [s_mem_total]
 mov rsi, rax
 call_ bytes, [s_mem_used]
 call_ f_text, rax, 1250, 400, &c_dim, rsi
 lw r8, "Memory"
 lea rdx, [panel_memory]
 jmp .meter
.cpu:
 gap_ 10.0
 call_ f_icon, 0xE950, 1500, &c_dim
 gap_ 7.0
 movss xmm0, [s_cpu]
 call percent
 lw rdx, "88%"
 call_ f_text, rax, 1300, 600, &c_text, rdx
 gap_ 8.0
 lf xmm0, 52.0
 call room
 jz .cpu_done
 ff [f_r + 4], 11.0
 mf [f_r + 12], [f_h], sub, 22.0
 movss xmm0, [s_cpu]
 call load_color
 call_ p_chart, &f_r, &s_cpu_log, 30, rax
.cpu_done:
 lw r8, "Processor"
 lea rdx, [panel_cpu]
 jmp .meter
.network:
 gap_ 10.0
 call isle_network
 lw r8, "Network"
 lea rdx, [panel_network]
 jmp .meter
.ai:
 gap_ 10.0
 call isle_ai
 lw r8, "AI limits"
 lea rdx, [panel_ai]
 jmp .meter
.github:
 gap_ 10.0
 call isle_github
 lw r8, "GitHub"
 lea rdx, [panel_github]
 jmp .meter
.screen:
 gap_ 10.0
 call isle_screentime
 lw r8, "Screen time"
 lea rdx, [panel_screentime]
 jmp .meter
.wall:
 ff [f_x], 5.0
 call isle_wallpaper
 lw r8, "Wallpaper"
 lea rdx, [panel_wallpaper]
 jmp .meter
.meter:
 gap_ 14.0
 cmp dword [f_draws], 0
 je .out
 ff [f_r], 0.0
 ff [f_r + 4], 0.0
 mov eax, [f_x]
 mov [f_r + 8], eax
 mov eax, [f_h]             ; a chart leaves its own height there
 mov [f_r + 12], eax
 mov r9, r8
 mov r8, rdx
 mov dword [%$v], __float32__(20.0)
 call_ spot, &f_r, A_PANEL, _, _, dword [%$v]
 jmp .out

.status:
 gap_ 6.0
 cmp qword [s_weather], 0
 je .net
 movss xmm0, [f_x]
 movss [%$from], xmm0
 gap_ 9.0
 mov rcx, [s_sky]
 call_ f_text, rcx, 1400, 400, &c_text, 0
 gap_ 5.0
 call_ f_text, [s_weather], 1300, 600, &c_text, 0
 gap_ 9.0
 movss xmm0, [%$from]
 lw r8, "Weather"
 call_ chunk, A_PANEL, &panel_weather
.net:
 movss xmm0, [f_x]
 movss [%$from], xmm0
 gap_ 9.0
 mov ecx, 0xF384
 cmp dword [s_net], 0
 je .net_icon
 mov ecx, 0xE839
 cmp dword [s_net], 1
 je .net_icon
 mov eax, [s_bars]
 lea rcx, [.wifi]
 movzx ecx, word [rcx + rax * 2]
.net_icon:
 lea r8, [c_text]
 cmp dword [s_online], 0
 jne .online
 lea r8, [c_dim]
.online:
 mov edx, 1500
 call f_icon
 gap_ 8.0
 mov ecx, 0xE74F
 lea r8, [c_dim]
 cmp dword [s_muted], 0
 jne .volume_icon
 mf xmm0, [s_volume], mul, 100.0
 cvttss2si eax, xmm0
 xor edx, edx
 cmp eax, 1
 cmc
 adc edx, 0
 cmp eax, 34
 cmc
 adc edx, 0
 cmp eax, 67
 cmc
 adc edx, 0
 lea rcx, [.volume]
 movzx ecx, word [rcx + rdx * 2]
 lea r8, [c_text]
.volume_icon:
 mov edx, 1500
 call f_icon
 cmp dword [s_battery], 0
 jl .powered
 gap_ 8.0
 mov eax, [s_battery]
 add eax, 5
 xor edx, edx
 mov ecx, 10
 div ecx
 cmp eax, 10
 cmova eax, ecx
 lea rcx, [.battery]
 cmp dword [s_plugged], 0
 je .unplugged
 lea rcx, [.charging]
.unplugged:
 movzx ecx, word [rcx + rax * 2]
 lea r8, [c_text]
 cmp dword [s_battery], 10
 ja .enough
 cmp dword [s_plugged], 0
 jne .enough
 lea r8, [c_bad]
.enough:
 mov edx, 1700
 call f_icon
 gap_ 3.0
 cvtsi2ss xmm0, dword [s_battery]
 mfop xmm0, div, 100.0
 call percent
 lw rdx, "88%"
 call_ f_text, rax, 1250, 400, &c_dim, rdx
.powered:
 gap_ 9.0
 movss xmm0, [%$from]
 lw r8, "Quick settings"
 call_ chunk, A_PANEL, &panel_quick
 movss xmm0, [f_x]
 movss [%$from], xmm0
 gap_ 9.0
 mov ecx, 64
 call scratch
 mov rsi, rax
 mov eax, [s_weekday]
 shl eax, 3
 lea rdx, [.days]
 add rdx, rax
 call_ wcopy, rsi
 mov word [rax], ' '
 lea rcx, [rax + 2]
 mov edx, [s_day]
 call wint
 call_ f_text, rsi, 1300, 400, &c_dim, 0
 gap_ 7.0
 mov ecx, 64
 call scratch
 mov rsi, rax
 imul edx, dword [s_hour], 60
 add edx, [s_minutes]
 call_ date_clock, rsi
 extern date_clock
 lw rdx, "8:00 PM"
 cmp dword [clock_12], 0
 jne .clock_wide
 lw rdx, "20:00"
.clock_wide:
 call_ f_text, rsi, 1350, 600, &c_text, rdx
 gap_ 9.0
 movss xmm0, [%$from]
 lw r8, "Home"
 call_ chunk, A_PANEL, &panel_home
 gap_ 6.0
 jmp .out

.pill:
 call pill
 cmp dword [f_draws], 0
 je .out
 ff [f_r], 0.0
 ff [f_r + 4], 0.0
 mov eax, [f_x]
 mov [f_r + 8], eax
 mov eax, [f_h]
 mov [f_r + 12], eax
 mov dword [%$v], __float32__(23.0)
 call pill_act
 mov r8, rdx
 mov edx, ecx
 lw r9, "Home"
 call_ spot, &f_r, _, _, _, dword [%$v]
 jmp .out

.apps:
 gap_ 5.0
 lf xmm0, 42.0
 call room
 jz .mark
 mov ecx, A_START
 xor edx, edx
 lw r8, "Start"
 call slot_spot
 middle f_r, 26.0, 26.0, f_r
 call_ ui_mark, &f_r
.mark:
 mov eax, [f_x]
 mov [apps_x], eax
 xor esi, esi
.app:
 cmp esi, [tasks_n]
 jae .listed
 cmp esi, [bar_apps]
 jae .listed
 lf xmm0, 42.0
 call room
 jz .drawn
 imul ecx, esi, TASK_size
 lea rdx, [tasks]
 add rcx, rdx
 call task
.drawn:
 inc esi
 jmp .app
.listed:
 cmp esi, [tasks_n]
 jae .all
 lf xmm0, 42.0
 call room
 jz .all
 call_ p_icon, 0xE712, &f_r, 1600, &c_dim
 lw r8, "More apps"
 call_ slot_spot, A_PANEL, &panel_apps
.all:
 gap_ 5.0
.out:
 movss xmm0, [f_x]
 roundss xmm0, xmm0, 2
 leave_
endproc
; The slot at f_r can be clicked: ecx: act, rdx: data, r8: label
proc slot_spot
 local %$r, 16
 begin
 mov ebx, ecx
 mov rsi, rdx
 mov rdi, r8
 middle f_r, 38.0, 34.0, %$r
 call_ spot, &%$r, rbx, rsi, rdi, dword [eleven]
 leave_
endproc
; The button of task rcx at f_r
proc task
 begin
 mov rbx, rcx
 mov rsi, [rbx + TASK.rec]
 call_ slot_spot, A_TASK, rbx, [rsi + REC.name]
 mov rcx, [rsi + REC.name]
 last_ tip, rcx
 last_ alt, A_MENU
 lea rcx, [app_menu]
 last_ altdata, rcx
 cmp dword [row_n], 0
 jne .out                   ; they are on their own, see drag.asm
 call_ island_draw_task, rbx
.out:
 leave_
extern row_n
endproc
; What is seen of TASK rcx, at f_r
proc island_draw_task
 local %$r, 16
 local %$d, 16
 begin
 mov rbx, rcx
 mov rsi, [rbx + TASK.rec]
 middle f_r, 26.0, 26.0, %$r
 mf [%$r + 4], [%$r + 4], sub, 1.0
 call_ ui_picture, rsi, &%$r
 cmp dword [rbx + TASK.n], 0
 je .out
 ; A dot for one window, a longer one for more, a line for the one in front
 lea r12, [c_faint]
 lf xmm3, 4.0
 cmp dword [rbx + TASK.n], 1
 jbe .one
 lf xmm3, 9.0
.one:
 mov rax, [active_win]
 xor ecx, ecx
.window:
 cmp rax, [rbx + TASK.win + rcx * 8]
 je .front
 inc ecx
 cmp ecx, [rbx + TASK.n]
 jb .window
 jmp .dot
.front:
 lf xmm3, 16.0
 lea r12, [c_accent]
.dot:
 movss [%$d + 8], xmm3
 mfop xmm3, mul, 0.5
 mf xmm0, [f_r + 8], mul, 0.5, add, [f_r]
 subss xmm0, xmm3
 movss [%$d], xmm0
 mf [%$d + 4], [f_r + 12], sub, 6.0
 ff [%$d + 12], 3.4
 fill_ &%$d, 1.7, r12
.out:
 leave_
endproc

; Which islands there are, and in which order. After every change of the settings.
proc bar_config
 extern cfg_is, clock_12
 local %$name, 64
 begin
 ; Which clock
 mov dword [clock_12], 1
 lw rcx, "general.clock"
 lw rdx, "h12"
 call cfg_is
 test eax, eax
 jnz .clocked
 mov dword [clock_12], 0
 lw rcx, "general.clock"
 lw rdx, "h24"
 call cfg_is
 test eax, eax
 jnz .clocked
 inv GetLocaleInfoEx, 0, 0x23, &%$name, 8   ; the first letter is 0 for one that ends at 12
 cmp word [%$name], '0'
 sete al
 movzx eax, al
 mov [clock_12], eax
.clocked:
 mov dword [bar_n], 0
 lw rcx, "bar.order"
 call cfg_get
 mov rbx, rax
 test rax, rax
 jnz .word
 lw rbx, "disk|memory|cpu|status|pill|apps|ai"
.word:
 lea rdi, [%$name]
 xor ecx, ecx
.letter:
 movzx eax, word [rbx]
 test eax, eax
 jz .cut
 add rbx, 2
 cmp eax, '|'
 je .cut
 cmp ecx, 30
 jae .letter
 mov [rdi + rcx * 2], ax
 inc ecx
 jmp .letter
.cut:
 mov word [rdi + rcx * 2], 0
 test ecx, ecx
 jz .done
 xor esi, esi
.name:
 lea rdx, [isle_names]
 mov rdx, [rdx + rsi * 8]
 call_ wsame, rdi
 test eax, eax
 jnz .known
 inc esi
 cmp esi, ISLANDS
 jb .name
 jmp .word
.known:
 mov ecx, esi
 call must
 jmp .word
.done:
 ; The bar cannot do without these.
 call_ must, I_STATUS
 call_ must, I_PILL
 call_ must, I_APPS
 leave_
[section .rdata]
align 8
isle_names: dq .n0, .n1, .n2, .n3, .n4, .n5, .n6, .n7, .n8, .n9, .n10
wide .n0, W("disk")
wide .n1, W("memory")
wide .n2, W("cpu")
wide .n3, W("status")
wide .n4, W("pill")
wide .n5, W("apps")
wide .n6, W("network")
wide .n7, W("ai")
wide .n8, W("github")
wide .n9, W("screen-time")
wide .n10, W("wallpaper")
__?SECT?__
endproc
; Island ecx comes last, unless it is there already.
proc must
 begin
 lea rdx, [bar_order]
 xor eax, eax
.next:
 cmp eax, [bar_n]
 jae .add
 cmp [rdx + rax * 4], ecx
 je .out
 inc eax
 jmp .next
.add:
 mov [rdx + rax * 4], ecx
 inc dword [bar_n]
.out:
 leave_
endproc

; Island ecx is held where `island_x` says. When its edge is past the middle of a neighbour, they change places → eax: 1
; when they did. The neighbour then goes further away by all of the held one, so that it does not come back at once.
proc bar_carry
 begin
 lea rax, [island_x]
 movss xmm1, [rax + rcx * 4]
 movaps xmm2, xmm1
 lea rax, [island_w]
 addss xmm2, [rax + rcx * 4]
 lea rsi, [bar_order]
 xor ebx, ebx
.find:
 cmp ebx, [bar_n]
 jae .no
 cmp [rsi + rbx * 4], ecx
 je .found
 inc ebx
 jmp .find
.found:
 lea rdi, [island_on]
 mov edx, ebx
.left:                      ; the next one that can be seen
 dec edx
 js .right
 mov eax, [rsi + rdx * 4]
 cmp dword [rdi + rax * 4], 0
 je .left
 call .middle
 comiss xmm0, xmm1
 ja .swap
.right:
 mov edx, ebx
.further:
 inc edx
 cmp edx, [bar_n]
 jae .no
 mov eax, [rsi + rdx * 4]
 cmp dword [rdi + rax * 4], 0
 je .further
 call .middle
 comiss xmm2, xmm0
 jbe .no
.swap:
 mov eax, [rsi + rdx * 4]
 mov ecx, [rsi + rbx * 4]
 mov [rsi + rdx * 4], ecx
 mov [rsi + rbx * 4], eax
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
.middle:
 lea r8, [island_w]
 mf xmm0, [r8 + rax * 4], mul, 0.5
 lea r8, [island_x]
 addss xmm0, [r8 + rax * 4]
 ret
endproc
; Writes down in which order the islands are.
proc bar_keep
 extern cfg_set
 local %$t, 512
 begin
 lea rdi, [%$t]
 mov rcx, rdi
 xor ebx, ebx
.next:
 cmp ebx, [bar_n]
 jae .set
 lea rax, [bar_order]
 mov eax, [rax + rbx * 4]
 lea rdx, [isle_names]
 mov rdx, [rdx + rax * 8]
 test ebx, ebx
 jz .name
 mov word [rcx], '|'
 add rcx, 2
.name:
 call wcopy
 mov rcx, rax
 inc ebx
 jmp .next
.set:
 lw rcx, "bar.order"
 call cfg_get
 test rax, rax
 jz .new
 call_ wsame, rax, rdi
 test eax, eax
 jnz .out                   ; as it was
.new:
 lw rcx, "bar.order"
 call_ cfg_set, _, rdi
.out:
 leave_
endproc

; Where everything goes on a screen xmm1 units wide → `island_x`, `island_w`, `island_on`, `bar_apps`. When a
; panel has grown out of an island (`grown`, `grown_w`), the others make room for it, and it is at `grown_x`.
proc bar_layout
 local %$w
 local %$sum
 local %$room
 local %$mid
 local %$at
 begin
 movss [%$w], xmm1
 lea rdi, [island_on]
 xor eax, eax
 mov ecx, ISLANDS
 rep stosd
 xor esi, esi
.measure:
 cmp esi, [bar_n]
 jae .fit
 lea rax, [bar_order]
 mov ebx, [rax + rsi * 4]
 lea rax, [island_on]
 mov dword [rax + rbx * 4], 1
 cmp ebx, I_PILL
 jne .no_pill
 mov [%$mid], esi
.no_pill:
 cmp ebx, I_APPS
 je .measured
 call_ island, rbx, 0
 lea rax, [island_w]
 movss [rax + rbx * 4], xmm0
.measured:
 inc esi
 jmp .measure
.fit:
 ; The apps take what the others leave.
 xorps xmm1, xmm1
 xor esi, esi
.add:
 lea rax, [island_on]
 cmp dword [rax + rsi * 4], 0
 je .skip
 cmp esi, I_APPS
 je .skip
 lea rax, [island_w]
 addss xmm1, [rax + rsi * 4]
 mfop xmm1, add, 8.0
.skip:
 inc esi
 cmp esi, ISLANDS
 jb .add
 movss [%$sum], xmm1
 mf xmm0, [%$w], sub, 16.0, sub, [%$sum]
 movss [%$room], xmm0
 mfop xmm0, sub, 52.0
 mfop xmm0, div, 42.0
 mfop xmm0, max, 1.0
 cvttss2si eax, xmm0
 mov ecx, [tasks_n]
 cmp ecx, eax
 jbe .all
 lea ecx, [rax - 1]         ; the last one is for those left over
.all:
 mov [bar_apps], ecx
 mov eax, [tasks_n]
 cmp eax, 4
 jbe .few
 mov eax, 4
.few:
 cmp ecx, eax
 jb .tight
 movss xmm0, [%$room]
 lf xmm1, 52.0
 comiss xmm0, xmm1
 jae .fits
.tight:
 ; Apps matter more than the widgets, and those furthest from the pill go first.
 mov edi, -1
 xor r12d, r12d
 xor esi, esi
.far:
 cmp esi, [bar_n]
 jae .furthest
 lea rax, [bar_order]
 mov ebx, [rax + rsi * 4]
 lea rax, [island_on]
 cmp dword [rax + rbx * 4], 0
 je .near
 cmp ebx, I_STATUS
 je .near
 cmp ebx, I_PILL
 je .near
 cmp ebx, I_APPS
 je .near
 mov eax, [carrying]
 dec eax
 cmp ebx, eax
 je .near                   ; not while it is held
 mov eax, esi
 sub eax, [%$mid]
 mov ecx, eax
 neg ecx
 cmovns eax, ecx
 cmp eax, r12d
 jb .near
 mov r12d, eax
 mov edi, ebx
.near:
 inc esi
 jmp .far
.furthest:
 test edi, edi
 js .fits
 lea rax, [island_on]
 mov dword [rax + rdi * 4], 0
 jmp .fit
.fits:
 call_ island, I_APPS, 0
 movss [island_w + I_APPS * 4], xmm0
 addss xmm0, [%$sum]
 movss xmm1, [%$w]
 subss xmm1, xmm0
 mfop xmm1, mul, 0.5
 mfop xmm1, add, 0.5
 roundss xmm1, xmm1, 1
 xor esi, esi
.place:
 cmp esi, [bar_n]
 jae .placed
 lea rax, [bar_order]
 mov ebx, [rax + rsi * 4]
 lea rax, [island_on]
 cmp dword [rax + rbx * 4], 0
 je .gone
 lea rcx, [island_x]
 lea rdx, [island_w]
 movss [rcx + rbx * 4], xmm1
 addss xmm1, [rdx + rbx * 4]
 mfop xmm1, add, 8.0
.gone:
 inc esi
 jmp .place
.placed:
 mov edi, [grown]
 test edi, edi
 js .out
 lea rax, [island_on]
 cmp dword [rax + rdi * 4], 0
 je .out
 ; Where in the row it is
 xor esi, esi
 lea rax, [bar_order]
.where:
 cmp [rax + rsi * 4], edi
 je .here
 inc esi
 jmp .where
.here:
 mov [%$at], esi
 ; A panel stays over its island, and one from the side opens away from the pill.
 lea rcx, [island_x]
 lea rdx, [island_w]
 mf xmm1, [rdx + rdi * 4], sub, [grown_w]
 mov eax, [%$mid]
 cmp esi, eax
 jb .hold
 je .half
 xorps xmm1, xmm1
.half:
 mfop xmm1, mul, 0.5
.hold:
 addss xmm1, [rcx + rdi * 4]
 roundss xmm1, xmm1, 0
 mf xmm2, [%$w], sub, 8.0, sub, [grown_w], max, 8.0
 mfop xmm1, max, 8.0
 minss xmm1, xmm2
 movss [grown_x], xmm1
 ; To the left, from the one that grows outwards; who does not fit any more is not there.
 lea r8, [island_on]
 lea r9, [bar_order]
 movss xmm3, [%$w]
 mfop xmm3, sub, 8.0
 lf xmm4, 8.0
.left:
 dec esi
 js .turn
 mov ebx, [r9 + rsi * 4]
 cmp dword [r8 + rbx * 4], 0
 je .left
 subss xmm1, xmm4
 subss xmm1, [rdx + rbx * 4]
 comiss xmm4, xmm1
 ja .hide_left
 movss [rcx + rbx * 4], xmm1
 jmp .left
.hide_left:
 mov dword [r8 + rbx * 4], 0
 jmp .left
.turn:
 mov esi, [%$at]
 movss xmm1, [grown_x]
 addss xmm1, [grown_w]
.right:
 inc esi
 cmp esi, [bar_n]
 jae .out
 mov ebx, [r9 + rsi * 4]
 cmp dword [r8 + rbx * 4], 0
 je .right
 addss xmm1, xmm4
 movaps xmm2, xmm1
 addss xmm2, [rdx + rbx * 4]
 comiss xmm2, xmm3
 ja .hide_right
 movss [rcx + rbx * 4], xmm1
 movaps xmm1, xmm2
 jmp .right
.hide_right:
 mov dword [r8 + rbx * 4], 0
 movaps xmm1, xmm3          ; and none after it
 jmp .right
.out:
 leave_
endproc
