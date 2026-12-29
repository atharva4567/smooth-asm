; The beginning. `--render start|power|bar|(a name in panels.asm) file [light]` draws into a file, everything else runs the shell.
%include "macros.inc"
extern guard_asked, base_init, paint_init, render, wsame, live, power_open, views

proc start
 local %$n
 begin
 call base_init
 inv GetCommandLineW
 inv CommandLineToArgvW, rax, &%$n
 mov rbx, rax
 call_ guard_asked, dword [%$n], rbx
 test eax, eax
 jz .shell
 inv ExitProcess, 0
.shell:
 inv RoInitialize, 0
 call paint_init
 test eax, eax
 jz .broken
 cmp dword [%$n], 4
 jb .live
 lw rdx, "--render"
 mov rcx, [rbx + 8]
 call wsame
 test eax, eax
 jz .live
 lw rdx, "bar"
 mov rcx, [rbx + 16]
 call wsame
 xor eax, 1
 mov esi, eax
 lw rdx, "power"
 mov rcx, [rbx + 16]
 call wsame
 mov [power_open], eax
 lea r12, [views]
.view:
 mov rdx, [r12]
 test rdx, rdx
 jz .unknown
 call_ wsame, [rbx + 16]
 test eax, eax
 jnz .known
 add r12, 24
 jmp .view
.unknown:
 xor r12d, r12d
.known:
 mov edi, 1
 cmp dword [%$n], 5
 jb .dark
 lw rdx, "light"
 mov rcx, [rbx + 32]
 call wsame
 xor eax, 1
 mov edi, eax
.dark:
 call_ render, rsi, [rbx + 24], rdi, r12
 inv ExitProcess, rax
.live:
 call_ live, dword [%$n], rbx
 inv ExitProcess, rax
.broken:
 lw r8, "Smooth"
 lw rdx, "The painter of Windows could not be started."
 inv MessageBoxW, 0, rdx, r8, 16
 inv ExitProcess, 2
 leave_
endproc
