; The panels above the smaller islands: memory, processor, network, disks, screen time, and the apps the bar had no room for.
; Also the islands for network and screen time.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "stats.inc"
extern p_area, p_arc, p_chart, p_icon, chart_w, chart_bare, spot, ui_picture, ui_pool, ui_gem, ui_plate, alpha
extern percent, bytes, load_color, room, f_text, f_x, f_h, f_r, bar_apps
extern wjoin, wcopy, wint, scratch, net_name
extern stats_now, stats_asked, stats_cpu_log, stats_want, stats_enough, stats_poke, stats_prog
extern screen_today, screen_total, screen_top, screen_week, screen_weekday, screen_long_date, screen_span, screen_tick

SCREEN_DAY equ A_OWN        ; data: how many days from today, not above nought
MARGIN equ 18

section .bss
alignb 8
screen_day: resq 1          ; which day is looked at, from today
; What is said about spots has to last longer than a turn.
disk_names: resw 80 * MOST_DISKS
disk_roots: resw 4 * MOST_DISKS
day_names: resw 40 * 7

section .rdata
align 4
r_9: dd 9.0
r_14: dd 14.0
r_16: dd 16.0

section .text
; Everything inside the margin → rectangle %1
%macro inside 1
 lf xmm1, 18.0
 movaps xmm2, xmm1
 lea rcx, [p_area]
 lea r9, [%1]
 extern inset
 call inset
%endmacro
; Width and height, for the procedures that are asked for a size
%macro sized 2
 ff [rcx], %1
 ff [rcx + 4], %2
 ret
%endmacro
; Procedures for a panel that wants something to be measured while it is open
%macro watches 2
%1_open:
 mov ecx, %2
 jmp stats_want
%1_close:
 mov ecx, %2
 jmp stats_enough
%endmacro

; --- memory and processor ---

panel_ memory, TP_STATS, ABOVE, 24.0
panel_ cpu, TP_STATS, ABOVE, 24.0
 watches memory, WANT_MEMORY
 watches cpu, WANT_CPU
memory_size:
cpu_size:
 sized 340.0, 420.0
nothing_ memory_act
nothing_ cpu_act

proc memory_draw
 local %$a, 16
 begin
 inside %$a
 call_ bytes, [s_mem_used]
 lw rdx, " / "
 call_ wjoin, rax
 mov rbx, rax
 call_ bytes, [s_mem_total]
 call_ wjoin, rbx, rax
 lw rdx, "Memory"
 call_ ui_title, &%$a, _, rax
 movss xmm1, [s_mem]
 lw rdx, "in use"
 call_ widget_big, &%$a
 call_ widget_top, &%$a, 1
 leave_
endproc
proc cpu_draw
 local %$a, 16
 local %$r, 16
 local %$n, 16
 begin
 inside %$a
 lw rdx, "Processor"
 call_ ui_title, &%$a, _, 0
 cut top, %$a, 80.0, %$r
 cut top, %$a, 12.0, _
 call_ ui_card, &%$r
 inset_ %$r, 14.0, 12.0, %$r
 cut left, %$r, 86.0, %$n
 movss xmm0, [s_cpu]
 call percent
 text_ rax, &%$n, 2600, 600, &c_text
 movss xmm0, [s_cpu]
 call load_color
 mov r9, rax
 lea rdx, [stats_cpu_log]
 xor r8d, r8d
 call_ widget_chart, &%$r
 call_ widget_top, &%$a, 0
 leave_
endproc

; A minute of values at rdx in rectangle rcx, r8d: 1 without the fill, colour r9
proc widget_chart
 begin
 mov [chart_bare], r8d
 ff [chart_w], 2.0
 call_ p_chart, _, _, LOG
 ff [chart_w], 1.6
 mov dword [chart_bare], 0
 leave_
endproc
; A card with a ring, taken off the top of rectangle rcx: value xmm1, what it is rdx
proc widget_big
 local %$r, 16
 local %$ring, 16
 local %$t, 16
 local %$v
 begin
 mov rbx, rcx
 mov rsi, rdx
 movss [%$v], xmm1
 cut top, rbx, 80.0, %$r
 cut top, rbx, 12.0, _
 call_ ui_card, &%$r
 inset_ %$r, 16.0, 0.0, %$r
 cut left, %$r, 56.0, %$t
 cut left, %$r, 16.0, _
 mf [%$ring], [%$t + 8], mul, 0.5, add, [%$t]
 mf [%$ring + 4], [%$t + 12], mul, 0.5, add, [%$t + 4]
 ff [%$ring + 8], 24.0
 lf xmm1, 6.0
 lf xmm2, 1.0
 call_ p_arc, &%$ring, _, _, &c_track
 movss xmm0, [%$v]
 call load_color
 lf xmm1, 6.0
 movss xmm2, [%$v]
 call_ p_arc, &%$ring, _, _, rax
 copy_ %$t, %$r
 mf [%$t + 4], [%$ring + 4], sub, 25.0
 ff [%$t + 12], 32.0
 movss xmm0, [%$v]
 call percent
 text_ rax, &%$t, 2600, 600, &c_text
 mf [%$t + 4], [%$ring + 4], add, 7.0
 ff [%$t + 12], 18.0
 text_ rsi, &%$t, 1250, 400, &c_dim
 leave_
endproc
; The programs that take the most, in rectangle rcx. edx: 1 of memory, 0 of the processor
proc widget_top
 local %$r, 16
 begin
 mov rbx, rcx
 mov r12d, edx
 cut top, rbx, 28.0, %$r
 lw rcx, "Takes the most memory"
 lw rdx, "Works the hardest"
 test r12d, r12d
 cmovz rcx, rdx
 text_ rcx, &%$r, 1250, 600, &c_dim
 cut top, rbx, 6.0, _
 mov rsi, [stats_now]
 ; What another panel has asked for is not what this one shows.
 mov eax, [stats_asked]
 cmp eax, [rsi + STATS.asked]
 jne .out
 mov edi, [rsi + STATS.top_n]
 add rsi, STATS.top
.next:
 test edi, edi
 jz .out
 test r12d, r12d
 jz .share
 call_ bytes, [rsi + USED.memory]
 jmp .row
.share:
 movss xmm0, [rsi + USED.cpu]
 call widget_share
.row:
 mov r13, rax
 cut top, rbx, 38.0, %$r
 call_ widget_used, &%$r, [rsi + USED.rec], r13
 add rsi, USED_size
 dec edi
 jmp .next
.out:
 leave_
endproc
; xmm0 of one as a percentage → rax. Small loads with a digit after the point, or everything would be 0%.
proc widget_share
 begin
 mfop xmm0, mul, 100.0
 lf xmm1, 9.95
 xor esi, esi
 comiss xmm0, xmm1
 jae .whole
 mfop xmm0, mul, 10.0
 inc esi
.whole:
 cvtss2si ebx, xmm0
 call_ scratch, 48
 mov rdi, rax
 mov rcx, rax
 mov eax, ebx
 test esi, esi
 jz .number
 xor edx, edx
 mov r8d, 10
 div r8d
 mov ebx, edx
 mov edx, eax
 call wint
 mov word [rax], '.'
 lea rcx, [rax + 2]
.number:
 mov edx, ebx
 call wint
 mov dword [rax], '%'
 mov rax, rdi
 leave_
endproc
; An app and how much it had of something: rectangle rcx, REC rdx, text r8
proc widget_used
 local %$r, 16
 local %$p, 16
 begin
 mov rbx, rdx
 mov rsi, r8
 copy_ %$r, rcx
 cut left, %$r, 26.0, %$p
 middle %$p, 24.0, 24.0, %$p
 call_ ui_picture, rbx, &%$p
 cut left, %$r, 10.0, _
 cut right, %$r, 74.0, %$p
 text_ rsi, &%$p, 1250, 600 | RIGHT, &c_text
 text_ [rbx + REC.name], &%$r, 1300, 400, &c_text
 leave_
endproc

; --- network ---

panel_ network, TP_STATS | TP_NET, ABOVE, 24.0
nothing_ network_close
nothing_ network_act
network_open:
 jmp stats_poke
network_size:
 sized 340.0, 282.0

; rcx bytes per second as `1.3 MB/s` → rax
proc widget_speed
 begin
 mov rbx, rcx
 cmp rbx, 1000000
 jb .small
 call bytes
 jmp .end
.small:
 call_ scratch, 64
 mov rsi, rax
 lea rdx, [rbx + 512]
 shr rdx, 10
 call_ wint, rsi
 lw rdx, " KB"
 call_ wcopy, rax
 mov rax, rsi
.end:
 lw rdx, "/s"
 call_ wjoin, rax
 leave_
endproc

proc network_draw
 local %$a, 16
 local %$r, 16
 local %$q, 16
 local %$t, 16
 local %$peak
 local %$down, LOG * 4
 local %$up, LOG * 4
 begin
 inside %$a
 mov r8, [net_name]
 test r8, r8
 jz .nowhere
 cmp word [r8], 0
 jne .named
.nowhere:
 lw r8, "Not connected"
.named:
 lw rdx, "Network"
 call_ ui_title, &%$a
 cut top, %$a, 138.0, %$r
 cut top, %$a, 12.0, _
 call_ ui_card, &%$r
 mov rsi, [stats_now]
 ; Both against the highest of the minute, which is at least 64 KB, or silence would look like a storm.
 lf xmm1, 65536.0
 xor ecx, ecx
.high:
 maxss xmm1, [rsi + STATS.down_log + rcx * 4]
 maxss xmm1, [rsi + STATS.up_log + rcx * 4]
 inc ecx
 cmp ecx, LOG
 jb .high
 movss [%$peak], xmm1
 xor ecx, ecx
.scale:
 movss xmm0, [rsi + STATS.down_log + rcx * 4]
 divss xmm0, xmm1
 movss [%$down + rcx * 4], xmm0
 movss xmm0, [rsi + STATS.up_log + rcx * 4]
 divss xmm0, xmm1
 movss [%$up + rcx * 4], xmm0
 inc ecx
 cmp ecx, LOG
 jb .scale
 inset_ %$r, 12.0, 16.0, %$q
 call_ widget_chart, &%$q, &%$down, 0, &c_accent
 call_ widget_chart, &%$q, &%$up, 1, &c_good
 copy_ %$t, %$r
 mf [%$t + 4], [%$r + 4], add, 5.0
 mf [%$t + 8], [%$r + 8], sub, 10.0
 ff [%$t + 12], 14.0
 cvttss2si rcx, dword [%$peak]
 call widget_speed
 text_ rax, &%$t, 1050, 400 | RIGHT, &c_faint
 xor edi, edi
.half:
 lf xmm1, 10.0
 call_ cell, &%$a, 2, rdi, &%$q
 call_ ui_card, &%$q
 lea rbx, [c_accent]
 lw r12, "Download"
 mov r13, [rsi + STATS.down]
 test edi, edi
 jz .first
 lea rbx, [c_good]
 lw r12, "Upload"
 mov r13, [rsi + STATS.up]
.first:
 mf [%$t], [%$q], add, 13.0
 mf [%$t + 4], [%$q + 4], add, 17.0
 ff [%$t + 8], 8.0
 ff [%$t + 12], 8.0
 fill_ &%$t, 4.0, rbx
 mf [%$t], [%$q], add, 28.0
 mf [%$t + 4], [%$q + 4], add, 11.0
 mf [%$t + 8], [%$q + 8], sub, 34.0
 ff [%$t + 12], 18.0
 text_ r12, &%$t, 1200, 400, &c_dim
 mf [%$t], [%$q], add, 14.0
 mf [%$t + 4], [%$q + 4], add, 31.0
 mf [%$t + 8], [%$q + 8], sub, 20.0
 ff [%$t + 12], 22.0
 call_ widget_speed, r13
 text_ rax, &%$t, 1500, 600, &c_text
 inc edi
 cmp edi, 2
 jb .half
 leave_
endproc

; --- disks ---

panel_ disk, TP_STATS, ABOVE, 24.0
 watches disk, WANT_DISKS
nothing_ disk_act
proc disk_size
 begin
 mov rax, [stats_now]
 mov eax, [rax + STATS.disks_n]
 test eax, eax
 jnz .some
 inc eax
.some:
 cvtsi2ss xmm0, eax
 mfop xmm0, mul, 72.0
 mfop xmm0, add, 110.0
 movss [rcx + 4], xmm0
 ff [rcx], 330.0
 leave_
endproc
proc disk_draw
 local %$a, 16
 local %$r, 16
 local %$q, 16
 local %$t, 16
 local %$p, 16
 local %$v
 begin
 inside %$a
 lw rdx, "Disks"
 call_ ui_title, &%$a, _, 0
 cut top, %$a, 4.0, _
 mov rsi, [stats_now]
 mov r12d, [rsi + STATS.disks_n]
 add rsi, STATS.disks
 lea r13, [disk_names]
 lea r14, [disk_roots]
.next:
 test r12d, r12d
 jz .foot
 cut top, %$a, 72.0, %$r
 inset_ %$r, 0.0, 4.0, %$r
 call_ ui_card, &%$r
 inset_ %$r, 14.0, 11.0, %$q
 ; `Games (D:)`, or `Disk C:`
 cmp word [rsi + DISK.label], 0
 je .plain
 call_ wcopy, r13, &rsi + DISK.label
 mov dword [rax], ' ' | '(' << 16
 lea rcx, [rax + 4]
 lea rdx, [rsi + DISK.letter]
 call wcopy
 mov dword [rax], ':' | ')' << 16
 mov word [rax + 4], 0
 jmp .named
.plain:
 lw rdx, "Disk "
 call_ wcopy, r13
 call_ wcopy, rax, &rsi + DISK.letter
 mov dword [rax], ':'
.named:
 cut top, %$q, 20.0, %$t
 cut right, %$t, 110.0, %$p
 call_ bytes, [rsi + DISK.free]
 lw rdx, " free"
 call_ wjoin, rax
 text_ rax, &%$p, 1200, 400 | RIGHT, &c_dim
 text_ r13, &%$t, 1300, 600, &c_text
 copy_ %$t, %$q
 mf [%$t + 4], [%$q + 4], add, [%$q + 12], sub, 10.0
 ff [%$t + 12], 7.0
 cvtsi2ss xmm1, qword [rsi + DISK.free]
 cvtsi2ss xmm2, qword [rsi + DISK.total]
 divss xmm1, xmm2
 mf xmm0, 1.0
 subss xmm0, xmm1
 movss [%$v], xmm0
 call load_color
 movss xmm1, [%$v]
 call_ ui_meter, &%$t, _, rax
 mov eax, [rsi + DISK.letter]
 mov [r14], ax
 mov dword [r14 + 2], ':' | '\' << 16
 mov word [r14 + 6], 0
 call_ spot, &%$r, A_OPEN, r14, r13, dword [r_16]
 add rsi, DISK_size
 add r13, 160
 add r14, 8
 dec r12d
 jmp .next
.foot:
 cut top, %$a, 6.0, _
 cut top, %$a, 34.0, %$r
 lw rdx, "Free up space"
 lw r9, "ms-settings:storagesense"
 call_ ui_press, &%$r, _, A_OPEN, _, 0, 0
 leave_
endproc

; --- the apps that did not fit ---

panel_ apps, TP_APPS, ABOVE, 24.0
nothing_ apps_open
nothing_ apps_close
nothing_ apps_act
; How many are left over → eax, the first of them → edx
apps_left:
 mov eax, [tasks_n]
 mov edx, [bar_apps]
 cmp edx, eax
 cmova edx, eax
 sub eax, edx
 ret
proc apps_size
 local %$most
 begin
 mov rbx, rcx
 mf [%$most], xmm1, sub, 90.0
 call apps_left
 mov ecx, 1
 test eax, eax
 cmovz eax, ecx
 lea edx, [rax + 4]
 mov ecx, 5
 cmp eax, ecx
 cmova eax, ecx
 cvtsi2ss xmm0, eax
 mfop xmm0, mul, 84.0
 mfop xmm0, add, 24.0
 movss [rbx], xmm0
 mov eax, edx
 xor edx, edx
 div ecx
 cvtsi2ss xmm0, eax
 mfop xmm0, mul, 86.0
 mfop xmm0, add, 24.0
 minss xmm0, [%$most]
 movss [rbx + 4], xmm0
 leave_
endproc
proc apps_draw
 local %$r, 16
 local %$p, 16
 local %$cx
 begin
 call apps_left
 mov r12d, eax
 imul ebx, edx, TASK_size
 lea rax, [tasks]
 add rbx, rax
 xor esi, esi
.next:
 cmp esi, r12d
 jae .out
 mov eax, esi
 xor edx, edx
 mov ecx, 5
 div ecx
 cvtsi2ss xmm0, edx
 mfop xmm0, mul, 84.0
 mfop xmm0, add, 14.0
 movss [%$r], xmm0
 cvtsi2ss xmm0, eax
 mfop xmm0, mul, 86.0
 mfop xmm0, add, 14.0
 movss [%$r + 4], xmm0
 ff [%$r + 8], 80.0
 ff [%$r + 12], 82.0
 mov rdi, [rbx + TASK.rec]
 call_ spot, &%$r, A_TASK, rbx, [rdi + REC.name], dword [r_14]
 last_ alt, A_MENU
 extern app_menu
 lea rcx, [app_menu]
 last_ altdata, rcx
 mf [%$cx], [%$r], add, 40.0
 mf [%$p], [%$cx], sub, 18.0
 mf [%$p + 4], [%$r + 4], add, 12.0
 ff [%$p + 8], 36.0
 ff [%$p + 12], 36.0
 call_ ui_picture, rdi, &%$p
 mf [%$p], [%$r], add, 4.0
 mf [%$p + 4], [%$r + 4], add, 56.0
 ff [%$p + 8], 72.0
 ff [%$p + 12], 18.0
 text_ [rdi + REC.name], &%$p, 1150, 400 | CENTER, &c_text
 cmp dword [rbx + TASK.n], 0
 je .on
 mf [%$p], [%$cx], sub, 3.0
 mf [%$p + 4], [%$r + 4], add, 51.0
 ff [%$p + 8], 6.0
 ff [%$p + 12], 3.0
 fill_ &%$p, 1.5, &c_accent
.on:
 add rbx, TASK_size
 inc esi
 jmp .next
.out:
 leave_
endproc

; --- screen time ---

panel_ screentime, TP_SCREEN, ABOVE, 24.0
nothing_ screentime_close
screentime_size:
 sized 350.0, 490.0
proc screentime_open
 begin
 mov qword [screen_day], 0
 call screen_tick
 leave_
endproc
proc screentime_act
 begin
 xor eax, eax
 cmp ecx, SCREEN_DAY
 jne .out
 mov rax, -59               ; as far back as anything is kept
 cmp rdx, rax
 cmovl rdx, rax
 xor eax, eax
 cmp rdx, rax
 cmovg rdx, rax
 mov [screen_day], rdx
 mov eax, PAINT
.out:
 leave_
endproc
proc screentime_draw
 local %$a, 16
 local %$h, 16
 local %$r, 16
 local %$top, 6 * 8
 begin
 inside %$a
 call screen_today
 mov r12d, eax
 mov r13d, eax
 add r13d, [screen_day]     ; the day that is shown
 cut top, %$a, 34.0, %$h
 cut top, %$a, 6.0, _
 cut right, %$h, 30.0, %$r
 cmp qword [screen_day], 0
 je .last
 middle %$r, 28.0, 28.0, %$r
 mov r9, [screen_day]
 inc r9
 lw r11, "Next day"
 mov rbx, r11
 call_ ui_icon_button, &%$r, 0xE76C, SCREEN_DAY, _, rbx
.last:
 cut right, %$h, 30.0, %$r
 middle %$r, 28.0, 28.0, %$r
 mov r9, [screen_day]
 dec r9
 lw rbx, "Previous day"
 call_ ui_icon_button, &%$r, 0xE76B, SCREEN_DAY, _, rbx
 lw rcx, "Screen time"
 text_ rcx, &%$h, 1500, 600, &c_text
 cut top, %$a, 60.0, %$r
 ff [%$r + 12], 34.0
 call_ screen_total, r13
 call_ screen_span, rax
 text_ rax, &%$r, 2800, 600, &c_text
 mf [%$r + 4], [%$r + 4], add, 35.0
 ff [%$r + 12], 18.0
 lw rax, "Today"
 cmp r13d, r12d
 je .named
 lea ecx, [r12 - 1]
 lw rax, "Yesterday"
 cmp r13d, ecx
 je .named
 call_ screen_long_date, r13
.named:
 text_ rax, &%$r, 1250, 400, &c_dim
 cut top, %$a, 118.0, %$r
 call_ widget_week, &%$r, r13, r12
 cut top, %$a, 8.0, _
 call_ screen_top, r13, TOP, &%$top
 mov r14d, eax
 xor esi, esi
 test eax, eax
 jnz .app
 cut top, %$a, 38.0, %$r
 lw rcx, "Nothing recorded that day"
 text_ rcx, &%$r, 1300, 400, &c_faint
 jmp .out
.app:
 cut top, %$a, 38.0, %$r
 mov rdi, [%$top + rsi * 8]
 mov ecx, [rdi + SPENT.secs]
 call screen_span
 mov rbx, rax
 call_ stats_prog, [rdi + SPENT.app]
 call_ widget_used, &%$r, rax, rbx
 inc esi
 cmp esi, r14d
 jb .app
.out:
 leave_
endproc
; The week around day edx, a bar for each: rectangle rcx, today r8d
proc widget_week
 local %$c, 16
 local %$b, 16
 local %$most
 local %$secs
 begin
 mov rbx, rcx
 mov r12d, edx
 mov r13d, r8d
 call_ screen_week, rdx
 mov r14d, eax
 ; Against the longest day, which has an hour at least
 mov edi, 3600
 xor esi, esi
.longest:
 lea ecx, [r14 + rsi]
 call screen_total
 cmp eax, edi
 cmovg edi, eax
 inc esi
 cmp esi, 7
 jb .longest
 mov [%$most], edi
 xor esi, esi
.day:
 lf xmm1, 8.0
 call_ cell, rbx, 7, rsi, &%$c
 lea ecx, [r14 + rsi]
 call screen_total
 mov [%$secs], eax
 mf [%$b], [%$c], add, 4.0
 mov eax, [%$c + 4]
 mov [%$b + 4], eax
 mf [%$b + 8], [%$c + 8], sub, 8.0
 mf [%$b + 12], [%$c + 12], sub, 24.0
 lf xmm1, 8.0
 call_ ui_pool, &%$b, _, &c_card
 lea r15d, [r14 + rsi]
 cmp dword [%$secs], 0
 je .label
 cvtsi2ss xmm3, dword [%$secs]
 cvtsi2ss xmm2, dword [%$most]
 divss xmm3, xmm2
 mulss xmm3, [%$b + 12]
 mfop xmm3, max, 8.0
 mf xmm2, [%$b + 4], add, [%$b + 12]
 subss xmm2, xmm3
 movss [%$b + 4], xmm2
 movss [%$b + 12], xmm3
 lea rax, [c_accent]
 cmp r15d, r12d
 je .bar
 lea rcx, [c_accent]
 lf xmm1, 0.38
 call alpha
.bar:
 lf xmm1, 8.0
 call_ ui_gem, &%$b, _, rax
.label:
 mf [%$b], [%$c], sub, 4.0
 mf [%$b + 4], [%$c + 4], add, [%$c + 12], sub, 19.0
 mf [%$b + 8], [%$c + 8], add, 8.0
 ff [%$b + 12], 16.0
 ; The first three letters
 call_ screen_weekday, r15
 mov rdi, rax
 call_ scratch, 8
 mov ecx, [rdi]
 mov [rax], ecx
 mov cx, [rdi + 4]
 mov [rax + 4], cx
 mov r9d, 400 | CENTER
 lea r10, [c_faint]
 cmp r15d, r12d
 jne .word
 mov r9d, 600 | CENTER
 lea r10, [c_text]
.word:
 text_ rax, &%$b, 1100, r9, &r10
 cmp r15d, r13d
 jg .next
 ; `Monday: 3h 45m`
 imul ecx, esi, 80
 lea rax, [day_names]
 add rcx, rax
 mov [%$b], rcx
 mov rdx, rdi
 call wcopy
 mov dword [rax], ':' | ' ' << 16
 lea rdi, [rax + 4]
 mov ecx, [%$secs]
 call screen_span
 call_ wcopy, rdi, rax
 mov r8d, r15d
 sub r8d, r13d
 movsxd r8, r8d
 call_ spot, &%$c, SCREEN_DAY, _, [%$b], dword [r_9]
 last_ role, ROLE_RADIO
 xor ecx, ecx
 cmp r15d, r12d
 sete cl
 last_ value, ecx
.next:
 inc esi
 cmp esi, 7
 jb .day
 leave_
endproc

; --- islands ---

%macro gap_ 1
 mf [f_x], [f_x], add, %1
%endmacro
; What goes between the first and the last gap of the island of the network
proc isle_network
 begin
 mov rbx, [stats_now]
 lw rcx, "↓"
 lw rsi, "88.8 MB/s"
 call_ f_text, rcx, 1300, 600, &c_accent, 0
 gap_ 4.0
 call_ widget_speed, [rbx + STATS.down]
 call_ f_text, rax, 1250, 400, &c_text, rsi
 gap_ 8.0
 lw rcx, "↑"
 call_ f_text, rcx, 1300, 600, &c_accent, 0
 gap_ 4.0
 call_ widget_speed, [rbx + STATS.up]
 call_ f_text, rax, 1250, 400, &c_text, rsi
 leave_
endproc
; The same for screen time: the three apps of today, and all of it
proc isle_screentime
 local %$top, 3 * 8
 local %$r, 16
 begin
 call screen_today
 mov r12d, eax
 call_ screen_top, r12, 3, &%$top
 mov r13d, eax
 xor esi, esi
.app:
 cmp esi, r13d
 jae .all
 lf xmm0, 20.0
 call room
 jz .on
 middle f_r, 20.0, 20.0, %$r
 mov rax, [%$top + rsi * 8]
 call_ stats_prog, [rax + SPENT.app]
 call_ ui_picture, rax, &%$r
.on:
 gap_ 3.0
 inc esi
 jmp .app
.all:
 gap_ 5.0
 call_ screen_total, r12
 call_ screen_span, rax
 call_ f_text, rax, 1300, 600, &c_text, 0
 leave_
endproc
