; Arithmetic Windows has no function for in its own libraries, on the old floating point unit.
; One double in xmm0, and xmm1 for `pow`; the result in xmm0. No other register changes.
%include "macros.inc"

%macro one 1+
 movsd [rsp + 8], xmm0
 fld qword [rsp + 8]
 %1
 fstp qword [rsp + 8]
 movsd xmm0, [rsp + 8]
 ret
%endmacro
section .text
global m_sin, m_cos, m_tan, m_ln, m_log10, m_exp, m_pow, m_round
m_sin:
 one fsin
m_cos:
 one fcos
m_tan:
 movsd [rsp + 8], xmm0
 fld qword [rsp + 8]
 fptan
 fstp st0
 jmp give
m_ln:
 fldln2
 jmp log_
m_log10:
 fldlg2
log_:
 movsd [rsp + 8], xmm0
 fld qword [rsp + 8]
 fyl2x
give:
 fstp qword [rsp + 8]
 movsd xmm0, [rsp + 8]
 ret
m_exp:
 movsd [rsp + 8], xmm0
 fldl2e
 fmul qword [rsp + 8]
; 2 to the power of what is on the stack
raise:
 fld st0
 frndint
 fsub st1, st0
 fxch st1
 f2xm1
 fld1
 faddp st1, st0
 fscale
 fstp st1
 jmp give
; xmm0 to the power of xmm1
m_pow:
 xorpd xmm2, xmm2
 ucomisd xmm1, xmm2
 jne .some
 jp .some
 ld_ xmm0, 1.0
 ret
.some:
 ucomisd xmm0, xmm2
 je .zero
 jb .minus
.plus:
 movsd [rsp + 8], xmm1
 fld qword [rsp + 8]
 movsd [rsp + 8], xmm0
 fld qword [rsp + 8]
 fyl2x
 jmp raise
.zero:
 ucomisd xmm1, xmm2
 ja .out
 ld_ xmm0, __Infinity__
.out:
 ret
.minus:
 ; Only whole powers of a negative number are numbers.
 cvttsd2si rax, xmm1
 cvtsi2sd xmm3, rax
 ucomisd xmm3, xmm1
 jne .none
 subsd xmm2, xmm0
 movapd xmm0, xmm2
 test al, 1
 jz .plus
 sub rsp, 24
 call .plus
 add rsp, 24
 xorpd xmm2, xmm2
 subsd xmm2, xmm0
 movapd xmm0, xmm2
 ret
.none:
 ld_ xmm0, __QNaN__
 ret
; Halves go away from zero.
m_round:
 movapd xmm4, xmm0
 roundsd xmm4, xmm0, 3
 subsd xmm0, xmm4
 addsd xmm0, xmm0
 roundsd xmm0, xmm0, 3
 addsd xmm0, xmm4
 ret
