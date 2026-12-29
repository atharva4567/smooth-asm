; Springs that can be interrupted at any moment without a jump: the same movement the compositor of
; Windows makes, worked out here as well, so that a new target can start from the place and the
; speed on the screen.
%include "macros.inc"
%include "float.inc"
%define MOTION_OWN
extern now, m_exp, m_sin, m_cos

%include "glass.inc"

section .data
align 8
; frequency, damping, and the first one turned over in 100 ns, which Windows calls the period; the
; settings can change them
global sp_panel, sp_retreat, sp_follow, sp_scroll, sp_feedback
sp_panel: dd 15.0, 0.78
 dq 666666
sp_retreat: dd 19.0, 1.0
 dq 526315
sp_follow: dd 22.0, 0.82
 dq 454545
sp_scroll: dd 34.0, 1.0
 dq 294117
sp_feedback: dd 32.0, 1.0
 dq 312500

; Where ANIM rcx is now → xmm0, and how fast it moves → xmm1
proc anim_at
 local %$t
 local %$w
 local %$z
 local %$d
 local %$v0
 local %$e
 local %$wd
 local %$b
 local %$s
 begin
 mov rbx, rcx
 mov rsi, [rbx + ANIM.spring]
 test rsi, rsi
 jz .rest
 call now
 subsd xmm0, [rbx + ANIM.start]
 xorpd xmm1, xmm1
 maxsd xmm0, xmm1
 movsd [%$t], xmm0
 cvtss2sd xmm2, dword [rsi]
 cvtss2sd xmm3, dword [rsi + 4]
 movsd [%$w], xmm2
 movsd [%$z], xmm3
 mulsd xmm0, xmm2
 mulsd xmm0, xmm3
 ld_ xmm1, 7.6009
 ucomisd xmm0, xmm1
 ja .rest
 movsd xmm4, [.sign]
 xorpd xmm0, xmm4
 call m_exp
 movsd [%$e], xmm0
 cvtss2sd xmm0, dword [rbx + ANIM.x]
 cvtss2sd xmm1, dword [rbx + ANIM.goal]
 subsd xmm0, xmm1
 movsd [%$d], xmm0
 cvtss2sd xmm1, dword [rbx + ANIM.v]
 movsd [%$v0], xmm1
 ld_ xmm2, 0.999
 ucomisd xmm2, [%$z]
 ja .swings
 ; c = v0 + w d; x = (d + c t) e; v = (c - w (d + c t)) e
 movsd xmm2, [%$w]
 mulsd xmm2, xmm0
 addsd xmm2, xmm1
 movsd xmm3, xmm2
 mulsd xmm3, [%$t]
 addsd xmm3, xmm0
 movsd xmm1, xmm3
 mulsd xmm1, [%$w]
 subsd xmm2, xmm1
 mulsd xmm2, [%$e]
 mulsd xmm3, [%$e]
 movsd xmm0, xmm3
 movsd xmm1, xmm2
 jmp .put
.swings:
 ld_ xmm2, 1.0
 movsd xmm3, [%$z]
 mulsd xmm3, xmm3
 subsd xmm2, xmm3
 sqrtsd xmm2, xmm2
 mulsd xmm2, [%$w]
 movsd [%$wd], xmm2
 ; b = (v0 + z w d) / wd
 mulsd xmm0, [%$z]
 mulsd xmm0, [%$w]
 addsd xmm0, xmm1
 divsd xmm0, xmm2
 movsd [%$b], xmm0
 mulsd xmm2, [%$t]
 movsd [%$s], xmm2
 movsd xmm0, xmm2
 call m_cos
 movsd xmm1, [%$s]
 movsd [%$s], xmm0
 movsd xmm0, xmm1
 call m_sin
 ; x = e (d cos + b sin); v = -z w x + e wd (b cos - d sin)
 movsd xmm1, [%$d]
 mulsd xmm1, [%$s]
 movsd xmm2, [%$b]
 mulsd xmm2, xmm0
 addsd xmm1, xmm2
 mulsd xmm1, [%$e]          ; x
 movsd xmm2, [%$b]
 mulsd xmm2, [%$s]
 mulsd xmm0, [%$d]
 subsd xmm2, xmm0
 mulsd xmm2, [%$wd]
 mulsd xmm2, [%$e]
 movsd xmm3, [%$z]
 mulsd xmm3, [%$w]
 mulsd xmm3, xmm1
 subsd xmm2, xmm3
 movsd xmm0, xmm1
 movsd xmm1, xmm2
.put:
 cvtsd2ss xmm0, xmm0
 addss xmm0, [rbx + ANIM.goal]
 cvtsd2ss xmm1, xmm1
 jmp .out
.rest:
 movss xmm0, [rbx + ANIM.goal]
 xorps xmm1, xmm1
.out:
 leave_
[section .rdata]
align 16
.sign: dq 1 << 63, 0
__?SECT?__
endproc
; Heads ANIM rcx for xmm1 on spring rdx, or jumps there with 0 → xmm0: from where, xmm1: how fast;
; eax: 1 when there is a way to go
proc anim_go
 local %$to
 local %$x
 local %$v
 begin
 mov rbx, rcx
 mov rsi, rdx
 movss [%$to], xmm1
 call anim_at
 movss [%$x], xmm0
 movss [%$v], xmm1
 movss [rbx + ANIM.x], xmm0
 movss [rbx + ANIM.v], xmm1
 call now
 movsd [rbx + ANIM.start], xmm0
 mov eax, [%$to]
 mov [rbx + ANIM.goal], eax
 mov [rbx + ANIM.spring], rsi
 xor eax, eax
 test rsi, rsi
 jz .out
 movss xmm0, [%$x]
 subss xmm0, [%$to]
 mulss xmm0, xmm0
 movss xmm1, [%$v]
 mulss xmm1, xmm1
 addss xmm0, xmm1
 lf xmm1, 0.000001
 comiss xmm0, xmm1
 seta al
 ja .out
 mov qword [rbx + ANIM.spring], 0
.out:
 movss xmm0, [%$x]
 movss xmm1, [%$v]
 leave_
endproc
