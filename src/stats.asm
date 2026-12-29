; Memory, processor, traffic and disks for the panels. A thread measures when `stats_tick` or a panel wakes it, and hands over a
; whole new block each time. What takes the most is only looked for while a panel shows it: that means asking every process.
%include "macros.inc"
%include "float.inc"
%include "model.inc"
%include "panel.inc"
%include "stats.inc"
extern now, icon, icon_px, wkeep, wsame, pool_mark, pool_drain, extra, extra_n, screen_begin, screen_demo, demo_rec, m_sin, m_cos, net_name, bar_apps

BLOCKS equ 8                ; a block is written again after as many rounds; nobody reads one for that long
MOST_PIDS equ 4096
MOST_PROGS equ 1024
MOST_KNOWN equ 256

; A program while its processes are added up
struc PROG
.hash: resq 1
.path: resq 1               ; 0 once it was chosen
.cpu: resq 1                ; in 100 nanoseconds
.memory: resq 1
endstruc

section .bss
global stats_asked, stats_cpu_log
alignb 8
stats_wake: resq 1
stats_wish: resq 1          ; what is wanted, and in the upper half for which opening
stats_asked equ stats_wish + 4
blocks: resb STATS_size * BLOCKS
known: resb REC_size * MOST_KNOWN ; programs that are in no list of apps
known_lock: resq 1
net_at: resq 1              ; when the traffic was read, in seconds
net_in: resq 1
net_out: resq 1
top_total: resq 1           ; the time of all processors when the processes were last asked
pids: resq 2 * MOST_PIDS * 2 ; two tables of: process, the time it has used
pids_n: resd 2
progs: resb PROG_size * MOST_PROGS
net_index: resd 1
block_at: resd 1
round: resd 1
pids_at: resd 1             ; the table of the last time
known_n: resd 1
stats_cpu_log: resd LOG

section .data
align 8
global stats_now
stats_now: dq blocks        ; the block that is finished
unknown: dq .id, .id, 0, 1, 0
.id: dw __utf16__("?"), 0

section .text
; Called once by the core.
proc stats_begin
 begin
 call screen_begin
 inv CreateEventW, 0, 0, 0, 0
 mov [stats_wake], rax
 call_ spawn, &stats_run, 0
 leave_
endproc
; Called by the core every second, after `sys_look`.
proc stats_tick
 begin
 lea rdi, [stats_cpu_log]
 lea rsi, [stats_cpu_log + 4]
 mov ecx, LOG - 1
 rep movsd
 mov eax, [s_cpu]
 mov [rdi], eax
 call stats_poke
 leave_
endproc
proc stats_poke
 begin
 mov rcx, [stats_wake]
 test rcx, rcx
 jz .out
 inv SetEvent, rcx
.out:
 leave_
endproc
; A panel that wants ecx (WANT_) opens. Numbers of an earlier opening are not shown any more.
proc stats_want
 begin
 mov eax, [stats_asked]
 inc eax
 shl rax, 32
 mov ecx, ecx
 or rax, rcx
 mov [stats_wish], rax
 call stats_poke
 leave_
endproc
; It closes; another one may have been faster.
proc stats_enough
 begin
 cmp [stats_wish], ecx
 jne .out
 mov dword [stats_wish], WANT_NOTHING
.out:
 leave_
endproc

proc stats_run
 local %$mark
 begin
 ; Pictures of programs want the other kind of thread.
 inv RoUninitialize
 inv CoInitializeEx, 0, 2
.wait:
 inv WaitForSingleObject, [stats_wake], -1
 call pool_mark
 mov [%$mark], rax
 call stats_measure
 call stats_pictures
 call_ pool_drain, [%$mark]
 jmp .wait
 leave_
endproc
; One round
proc stats_measure
 begin
 mov eax, [block_at]
 inc eax
 and eax, BLOCKS - 1
 mov [block_at], eax
 imul ebx, eax, STATS_size
 lea rax, [blocks]
 add rbx, rax
 mov rsi, [stats_now]
 mov rdi, rbx
 mov ecx, STATS_size / 8
 rep movsq
 call_ stats_traffic, rbx
 mov r12, [stats_wish]
 mov eax, [round]
 inc dword [round]
 test eax, 7                ; disks do not fill up that fast
 jz .disks
 cmp r12d, WANT_DISKS
 jne .top
.disks:
 call_ stats_disks, rbx
.top:
 cmp r12d, WANT_CPU
 je .processes
 cmp r12d, WANT_MEMORY
 jne .put
.processes:
 call_ stats_top, rbx, r12
 shr r12, 32
 mov [rbx + STATS.asked], r12d
.put:
 mov [stats_now], rbx
 call_ changed, TP_STATS
 leave_
endproc

; Traffic since the last time, into block rcx. Only of the interface that leads to the internet: virtual ones would count twice.
proc stats_traffic
 local %$row, MIB_IF_ROW2_size
 local %$i
 local %$t
 begin
 mov rbx, rcx
 call now
 movsd [%$t], xmm0
 subsd xmm0, [net_at]
 ld_ xmm1, 0.3              ; too soon to tell
 ucomisd xmm0, xmm1
 jb .out
 mov dword [%$i], 0
 inv GetBestInterface, 0x01010101, &%$i
 xor esi, esi
 xor r12d, r12d
 test eax, eax
 jnz .none
 lea rdi, [%$row]
 mov ecx, MIB_IF_ROW2_size / 8
 xor eax, eax
 rep stosq
 mov eax, [%$i]
 mov [%$row + MIB_IF_ROW2.interface_index], eax
 inv GetIfEntry2, &%$row
 test eax, eax
 jnz .none
 mov rsi, [%$row + MIB_IF_ROW2.in_octets]
 mov r12, [%$row + MIB_IF_ROW2.out_octets]
 jmp .have
.none:
 mov dword [%$i], 0
.have:
 xor r13d, r13d
 xor r14d, r14d
 ; Another interface has counted something else.
 mov eax, [%$i]
 cmp eax, [net_index]
 mov [net_index], eax
 jne .rate
 mov rax, rsi
 sub rax, [net_in]
 cmovae r13, rax
 mov rax, r12
 sub rax, [net_out]
 cmovae r14, rax
.rate:
 mov [net_in], rsi
 mov [net_out], r12
 movsd xmm2, [%$t]
 movapd xmm3, xmm2
 subsd xmm2, [net_at]
 movsd [net_at], xmm3
 cvtsi2sd xmm0, r13
 divsd xmm0, xmm2
 cvtsi2sd xmm1, r14
 divsd xmm1, xmm2
 cvttsd2si rax, xmm0
 mov [rbx + STATS.down], rax
 cvttsd2si rax, xmm1
 mov [rbx + STATS.up], rax
 cvtsd2ss xmm0, xmm0
 cvtsd2ss xmm1, xmm1
 lea rdi, [rbx + STATS.down_log]
 lea rsi, [rdi + 4]
 mov ecx, LOG - 1
 rep movsd
 movss [rdi], xmm0
 lea rdi, [rbx + STATS.up_log]
 lea rsi, [rdi + 4]
 mov ecx, LOG - 1
 rep movsd
 movss [rdi], xmm1
.out:
 leave_
endproc

; The disks that are built in, into block rcx
proc stats_disks
 local %$root
 local %$free
 local %$total
 begin
 mov rbx, rcx
 lea rdi, [rbx + STATS.disks]
 xor r13d, r13d
 inv GetLogicalDrives
 mov r12d, eax
 xor esi, esi
.next:
 bt r12d, esi
 jnc .on
 mov rax, '\' << 32 | ':' << 16 | 'A'
 add rax, rsi
 mov [%$root], rax
 inv GetDriveTypeW, &%$root
 cmp eax, 3
 jne .on
 mov qword [%$total], 0
 inv GetDiskFreeSpaceExW, &%$root, &%$free, &%$total, 0
 test eax, eax
 jz .on
 mov rax, [%$total]
 test rax, rax
 jz .on
 mov [rdi + DISK.total], rax
 mov rax, [%$free]
 mov [rdi + DISK.free], rax
 lea eax, [rsi + 'A']
 mov [rdi + DISK.letter], rax
 mov word [rdi + DISK.label], 0
 inv GetVolumeInformationW, &%$root, &rdi + DISK.label, 64, 0, 0, 0, 0, 0
 test eax, eax
 jnz .named
 mov word [rdi + DISK.label], 0
.named:
 add rdi, DISK_size
 inc r13d
.on:
 inc esi
 cmp esi, 26
 jb .next
 mov [rbx + STATS.disks_n], r13d
 leave_
endproc

; The hungriest programs, processes of one program added together, into block rcx. edx: WANT_CPU or WANT_MEMORY
proc stats_top
 local %$block
 local %$want
 local %$dt
 local %$idle
 local %$kernel
 local %$user
 local %$snap
 local %$n
 local %$times, 32
 local %$c, PROCESS_MEMORY_COUNTERS_EX_size
 local %$e, PROCESSENTRY32W_size
 local %$path, 2048
 local %$old_n
 local %$old
 local %$new
 begin
 mov [%$block], rcx
 mov [%$want], edx
 inv GetSystemTimes, &%$idle, &%$kernel, &%$user
 mov rax, [%$kernel]        ; has the idle time in it
 add rax, [%$user]
 mov rcx, rax
 sub rcx, [top_total]
 mov [top_total], rax
 test rcx, rcx
 jg .time
 mov ecx, 1
.time:
 mov [%$dt], rcx
 ; Last time's table becomes the old one, the other one is filled anew.
 mov eax, [pids_at]
 lea rdx, [pids_n]
 mov ecx, [rdx + rax * 4]
 mov [%$old_n], ecx
 xor eax, 1
 mov [pids_at], eax
 mov dword [rdx + rax * 4], 0
 imul eax, eax, MOST_PIDS * 16
 lea rdx, [pids]
 lea rcx, [rdx + rax]
 mov [%$new], rcx
 xor eax, MOST_PIDS * 16
 add rdx, rax
 mov [%$old], rdx
 xor r14d, r14d             ; programs
 inv CreateToolhelp32Snapshot, TH32CS_SNAPPROCESS, 0
 cmp rax, -1
 je .out
 mov [%$snap], rax
 mov dword [%$e + PROCESSENTRY32W.dw_size], PROCESSENTRY32W_size
 inv Process32FirstW, [%$snap], &%$e
.process:
 test eax, eax
 jz .all
 mov ebx, [%$e + PROCESSENTRY32W.th32_process_id]
 cmp ebx, 4                 ; the first ones are Windows itself
 jbe .on
 inv OpenProcess, PROCESS_QUERY_LIMITED_INFORMATION, 0, rbx
 test rax, rax
 jz .on
 mov rsi, rax
 lea rdi, [%$c]
 xor eax, eax
 mov ecx, PROCESS_MEMORY_COUNTERS_EX_size / 8
 rep stosq
 lea rdi, [%$times]
 mov ecx, 4
 rep stosq
 mov word [%$path], 0
 mov dword [%$n], 1024
 inv K32GetProcessMemoryInfo, rsi, &%$c, PROCESS_MEMORY_COUNTERS_EX_size
 inv GetProcessTimes, rsi, &%$times, &%$times + 8, &%$times + 16, &%$times + 24
 inv QueryFullProcessImageNameW, rsi, 0, &%$path, &%$n
 inv CloseHandle, rsi
 mov rdi, [%$times + 16]
 add rdi, [%$times + 24]
 ; What it has used since the last time; nothing when it is new
 xor r12d, r12d
 mov rdx, [%$old]
 mov ecx, [%$old_n]
.look:
 test ecx, ecx
 jz .counted
 cmp [rdx], rbx
 je .before
 add rdx, 16
 dec ecx
 jmp .look
.before:
 mov rax, rdi
 sub rax, [rdx + 8]
 cmovae r12, rax
.counted:
 mov eax, [pids_at]
 lea rdx, [pids_n]
 mov ecx, [rdx + rax * 4]
 cmp ecx, MOST_PIDS
 jae .path
 inc dword [rdx + rax * 4]
 shl ecx, 4
 add rcx, [%$new]
 mov [rcx], rbx
 mov [rcx + 8], rdi
.path:
 lea rdx, [%$path]
 cmp word [rdx], 0
 je .on
 mov r15, 0xcbf29ce484222325
 mov rcx, 0x100000001b3
.letter:
 movzx eax, word [rdx]
 test eax, eax
 jz .hashed
 xor r15, rax
 imul r15, rcx
 add rdx, 2
 jmp .letter
.hashed:
 lea rsi, [progs]
 mov r13d, r14d
.known:
 test r13d, r13d
 jz .new
 cmp [rsi + PROG.hash], r15
 jne .other
 call_ wsame, [rsi + PROG.path], &%$path
 test eax, eax
 jnz .add
.other:
 add rsi, PROG_size
 dec r13d
 jmp .known
.new:
 cmp r14d, MOST_PROGS
 jae .on
 inc r14d
 mov [rsi + PROG.hash], r15
 lea rdx, [%$path]
 lw rcx, ""
 extern wjoin
 call wjoin                 ; a copy until the end of the round
 mov [rsi + PROG.path], rax
 mov qword [rsi + PROG.cpu], 0
 mov qword [rsi + PROG.memory], 0
.add:
 add [rsi + PROG.cpu], r12
 mov rax, [%$c + PROCESS_MEMORY_COUNTERS_EX.private_usage]
 add [rsi + PROG.memory], rax
.on:
 inv Process32NextW, [%$snap], &%$e
 jmp .process
.all:
 inv CloseHandle, [%$snap]
.out:
 ; The biggest, six times
 xor r12d, r12d
 mov rbx, [%$block]
 lea rdi, [rbx + STATS.top]
.choose:
 cmp r12d, TOP
 jae .done
 xor esi, esi               ; the best so far
 lea rcx, [progs]
 mov edx, r14d
.each:
 test edx, edx
 jz .chosen
 cmp qword [rcx + PROG.path], 0
 je .less
 test rsi, rsi
 jz .better
 cmp dword [%$want], WANT_MEMORY
 je .memory
 mov rax, [rcx + PROG.cpu]
 cmp rax, [rsi + PROG.cpu]
 ja .better
 jb .less
.memory:
 mov rax, [rcx + PROG.memory]
 cmp rax, [rsi + PROG.memory]
 jbe .less
.better:
 mov rsi, rcx
.less:
 add rcx, PROG_size
 dec edx
 jmp .each
.chosen:
 test rsi, rsi
 jz .done
 call_ stats_prog, [rsi + PROG.path]
 mov [rdi + USED.rec], rax
 mov qword [rsi + PROG.path], 0
 mov rax, [rsi + PROG.memory]
 mov [rdi + USED.memory], rax
 cvtsi2ss xmm0, qword [rsi + PROG.cpu]
 cvtsi2ss xmm1, qword [%$dt]
 divss xmm0, xmm1
 movss [rdi + USED.cpu], xmm0
 add rdi, USED_size
 inc r12d
 jmp .choose
.done:
 mov [rbx + STATS.top_n], r12d
 leave_
endproc

; The app or program called rcx (an id or a path) → rax: REC. One that is in no list goes by the name of its file, and its picture
; is fetched by the thread. From any thread.
proc stats_prog
 begin
 mov rsi, rcx
 mov edi, [apps_n]          ; first, because it is written last
 mov rbx, [apps]
 call .look
 jnz .out
 lea rbx, [extra]
 mov edi, [extra_n]
 call .look
 jnz .out
 inv AcquireSRWLockExclusive, &known_lock
 lea rbx, [known]
 mov edi, [known_n]
 call .look
 jnz .have
 lea rax, [unknown]
 cmp dword [known_n], MOST_KNOWN
 jae .have
 call_ wkeep, rsi
 mov [rbx + REC.id], rax
 inv PathFindFileNameW, rax
 call_ wkeep, rax
 mov [rbx + REC.name], rax
 inv PathRemoveExtensionW, rax
 inc dword [known_n]
 call stats_poke
 mov rax, rbx
.have:
 mov rbx, rax
 inv ReleaseSRWLockExclusive, &known_lock
 mov rax, rbx
.out:
 leave_
; edi records from rbx on: zero flag when none is called rsi, or rax: that one
.look:
 test edi, edi
 jz .no
 mov rcx, [rbx + REC.id]
 mov rdx, rsi
 call wsame
 test eax, eax
 mov rax, rbx
 jnz .no
 add rbx, REC_size
 dec edi
 jmp .look
.no:
 ret
endproc
; Pictures for programs that are new
proc stats_pictures
 begin
 xor esi, esi
 lea rbx, [known]
 xor edi, edi
.next:
 cmp edi, [known_n]
 jae .told
 cmp qword [rbx + REC.state], 0
 jne .on
 mov qword [rbx + REC.state], 1
 call_ icon, [rbx + REC.id], dword [icon_px]
 test rax, rax
 jz .on
 mov [rbx + REC.pic], rax
 mov qword [rbx + REC.state], 2
 inc esi
.on:
 add rbx, REC_size
 inc edi
 jmp .next
.told:
 test esi, esi
 jz .out
 call_ changed, TP_STATS | TP_SCREEN
.out:
 leave_
endproc

; The made-up day
proc stats_demo
 local %$b, 64
 begin
 lw rax, "Lighthouse"
 mov [net_name], rax
 mov eax, [tasks_n]
 mov [bar_apps], eax        ; the bar has room for all of them
 mov rbx, [stats_now]
 mov qword [rbx + STATS.down], 1400000
 mov qword [rbx + STATS.up], 92000
 mov dword [rbx + STATS.disks_n], 2
 lea rdi, [rbx + STATS.disks]
 mov qword [rdi + DISK.letter], 'C'
 mov rax, 296 << 30
 mov [rdi + DISK.free], rax
 mov rax, 953 << 30
 mov [rdi + DISK.total], rax
 add rdi, DISK_size
 mov qword [rdi + DISK.letter], 'D'
 mov rax, 120 << 30
 mov [rdi + DISK.free], rax
 mov rax, 1862 << 30
 mov [rdi + DISK.total], rax
 lw rdx, "Games"
 extern wcopy
 call_ wcopy, &rdi + DISK.label
 xor esi, esi
.second:
 ; 0.25 + 0.2 |sin 0.35 t|, and more every thirteenth time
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
 lea rax, [stats_cpu_log]
 movss [rax + rsi * 4], xmm0
 cvtsi2sd xmm0, esi
 ld_ xmm1, 0.3
 mulsd xmm0, xmm1
 call m_sin
 cvtsd2ss xmm0, xmm0
 mfop xmm0, mul, 500000.0
 mfop xmm0, add, 600000.0
 movss [rbx + STATS.down_log + rsi * 4], xmm0
 cvtsi2sd xmm0, esi
 ld_ xmm1, 0.5
 mulsd xmm0, xmm1
 call m_cos
 cvtsd2ss xmm0, xmm0
 mfop xmm0, mul, 80000.0
 mfop xmm0, add, 100000.0
 movss [rbx + STATS.up_log + rsi * 4], xmm0
 inc esi
 cmp esi, LOG
 jb .second
 mov dword [rbx + STATS.top_n], TOP
 lea rdi, [rbx + STATS.top]
 lea rsi, [.programs]
 mov r12d, TOP
.program:
 call_ demo_rec, [rsi], [rsi + 8]
 mov [rdi + USED.rec], rax
 mov eax, [rsi + 16]
 mov [rdi + USED.cpu], eax
 mov eax, [rsi + 20]
 shl rax, 20
 mov [rdi + USED.memory], rax
 add rsi, 24
 add rdi, USED_size
 dec r12d
 jnz .program
 call screen_demo
 leave_
[section .rdata]
align 8
%macro program_ 3
[section .rdata]
%%p: dw __utf16__(%1), 0
%%n: dw __utf16__(%2), 0
[section .data]
 dq %%p, %%n
 dd %3
%endmacro
[section .data]
align 8
.programs:
 program_ "C:\Windows\explorer.exe", "explorer", {0.12, 900}
 program_ "C:\Windows\notepad.exe", "notepad", {0.06, 420}
 program_ "C:\Windows\regedit.exe", "regedit", {0.02, 300}
 program_ "C:\Windows\write.exe", "write", {0.01, 210}
 program_ "C:\Windows\hh.exe", "hh", {0.01, 120}
 program_ "C:\Windows\splwow64.exe", "splwow64", {0.0, 80}
__?SECT?__
endproc
; The same with a bar that has room for three
proc stats_narrow_demo
 begin
 call stats_demo
 mov dword [bar_apps], 3
 leave_
endproc
