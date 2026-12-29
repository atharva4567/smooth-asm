; Shorthand for arithmetic on numbers with a point, all in the lowest place of an xmm register.
;
;   mf dst, a, op, b, op, c...   dst = ((a op b) op c), left to right. dst: a register or [memory];
;                                 the others may also be plain numbers. Works in xmm0 for memory.
;                                 op: add sub mul div min max
;   rect_ [r], x, y, w, h        fills four numbers
;   cut top, r, amount, out      takes a strip off a rectangle; `_` for out when it is just a gap
%ifndef FLOAT_INC
%define FLOAT_INC

; lfx register, operand: a number begins with a digit or a minus
%macro lfx 2
%defstr %%s %2
%substr %%c %%s 1
%if (%%c >= '0' && %%c <= '9') || %%c == '-'
 lf %1, %2
%elifnidni %1, %2
 movss %1, %2
%endif
%endmacro

%macro mf 2-*
%defstr %%s %1
%substr %%c %%s 1
%if %%c == '['
%define %%r xmm0
%else
%define %%r %1
%endif
 lfx %%r, %2
%xdefine %%d %1
%rotate 2
%rep (%0 - 2) / 2
 mfop %%r, %1, %2
%rotate 2
%endrep
%if %%c == '['
 movss %%d, xmm0
%endif
%endmacro
; mfop register, op, operand
%macro mfop 3
%defstr %%s %3
%substr %%c %%s 1
%if (%%c >= '0' && %%c <= '9') || %%c == '-'
[section .rdata]
align 4
%%f: dd __float32__(%3)
__?SECT?__
 %2ss %1, [%%f]
%else
 %2ss %1, %3
%endif
%endmacro

%define X(r) r
%define Y(r) r + 4
%define WW(r) r + 8
%define HH(r) r + 12

; rect_ place, x, y, w, h: each a number, [memory] or a register other than xmm0
%macro rect_ 5
 lfx xmm0, %2
 movss [%1], xmm0
 lfx xmm0, %3
 movss [%1 + 4], xmm0
 lfx xmm0, %4
 movss [%1 + 8], xmm0
 lfx xmm0, %5
 movss [%1 + 12], xmm0
%endmacro
%macro copy_ 2
 movups xmm0, [%2]
 movups [%1], xmm0
%endmacro

%macro cut 4
extern cut_%1, nowhere
 lfx xmm1, %3
 lea rcx, [%2]
%ifidni %4, _
 lea r8, [nowhere]
%else
 lea r8, [%4]
%endif
 call cut_%1
%endmacro
; inset r, dx, dy, out
%macro inset_ 4
extern inset
 lfx xmm1, %2
 lfx xmm2, %3
 lea rcx, [%1]
 lea r9, [%4]
 call inset
%endmacro
; middle r, w, h, out: a box of that size in the middle of r
%macro middle 4
extern center_in
 lfx xmm1, %2
 lfx xmm2, %3
 lea rcx, [%1]
 lea r9, [%4]
 call center_in
%endmacro
%endif
