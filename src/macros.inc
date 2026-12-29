; The few macros everything here is written with. Nothing in them hides a decision: each stands
; for the same handful of instructions every time.
;
;   proc name          a procedure; `local %$x, 16` names room in its frame as [%$x]
;   begin / leave_     sets up the frame and saves rbx rsi rdi r12-r15 / undoes that and returns
;   endproc
;   inv Func, a, b     calls Windows; `&x` passes the address of x, `_` leaves an argument alone
;   call_ func, a, b   the same for procedures of this program
;   com obj, slot, a   calls a method of a COM object
;
; Whole numbers and addresses go through these macros, numbers with a point are put into xmm0-3
; by hand. Stack arguments may be anything. Arguments are loaded from the last to the first.

%ifndef MACROS_INC
%define MACROS_INC
bits 64
default rel
%include "win.inc"

%define SAVED 56            ; the seven saved registers
%define OUT_ROOM 136        ; arguments of calls

%macro proc 1
section .text
align 16
global %1
%1:
%push proc
%assign %$size 0
%assign %$xmms 0
%endmacro

; Room in the frame, always at a multiple of eight.
%macro local 1-2 8
%assign %$size %$size + ((%2 + 7) / 8) * 8
%xdefine %1 rbp - SAVED - %$size
%endmacro

; begin [n]: also saves xmm6 and the n-1 registers after it.
%macro begin 0-1 0
%assign %$xmms %1
%assign %$size %$size + %1 * 16
%assign %$xat SAVED + %$size
%assign %$all ((%$size + OUT_ROOM + 15) / 16) * 16 + 8
 push rbp
 mov rbp, rsp
 push rbx
 push rsi
 push rdi
 push r12
 push r13
 push r14
 push r15
%if %$all > 4000
 mov eax, %$all
 call touch_stack
 sub rsp, rax
%else
 sub rsp, %$all
%endif
%assign %%i 0
%rep %1
%assign %%r 6 + %%i
 movups [rbp - %$xat + %%i * 16], xmm%[%%r]
%assign %%i %%i + 1
%endrep
%endmacro

%macro leave_ 0
%assign %%i 0
%rep %$xmms
%assign %%r 6 + %%i
 movups xmm%[%%r], [rbp - %$xat + %%i * 16]
%assign %%i %%i + 1
%endrep
 lea rsp, [rbp - SAVED]
 pop r15
 pop r14
 pop r13
 pop r12
 pop rdi
 pop rsi
 pop rbx
 pop rbp
 ret
%endmacro
%macro endproc 0
%pop proc
%endmacro

; set_ register, argument
%macro set_ 2
%defstr %%s %2
%substr %%c %%s 1
%substr %%d %%s 1,5
%ifidni %2, _
%elifidni %1, %2
%elif %%c == '&'
%substr %%t %%s 2,-1
%deftok %%u %%t
 lea %1, [%%u]
%elif %%d == 'dword'
 mov R32(%1), %2
%elifidn %2, 0
 xor R32(%1), R32(%1)
%else
 mov %1, %2
%endif
%endmacro
%define R32(r) R32_ %+ r
%define R32_rax eax
%define R32_rcx ecx
%define R32_rdx edx
%define R32_r8 r8d
%define R32_r9 r9d
%define R32_r11 r11d

; onto_ place, argument: for the stack; uses r11
%macro onto_ 2
%defstr %%s %2
%substr %%c %%s 1
%substr %%d %%s 1,5
%ifidni %2, _
%elif %%c == '&' || %%c == '[' || %%d == 'dword'
 set_ r11, %2
 mov [rsp + %1], r11
%else
 mov qword [rsp + %1], %2
%endif
%endmacro

%macro inv 1-14
%xdefine %%f %1
%rotate -1
%assign %%k %0 - 1
%rep %0 - 1
 arg_ %%k, %1
%rotate -1
%assign %%k %%k - 1
%endrep
extern __imp_%[%%f]
 call [__imp_%[%%f]]
%endmacro

%macro call_ 1-14
%xdefine %%f %1
%rotate -1
%assign %%k %0 - 1
%rep %0 - 1
 arg_ %%k, %1
%rotate -1
%assign %%k %%k - 1
%endrep
 call %%f
%endmacro

%macro com 2-14
%xdefine %%o %1
%xdefine %%f %2
%rotate -1
%assign %%k %0 - 1
%rep %0 - 2
 arg_ %%k, %1
%rotate -1
%assign %%k %%k - 1
%endrep
 set_ rcx, %%o
 mov rax, [rcx]
 call [rax + %%f]
%endmacro

; arg_ number from 1, argument
%macro arg_ 2
%if %1 == 1
 set_ rcx, %2
%elif %1 == 2
 set_ rdx, %2
%elif %1 == 3
 set_ r8, %2
%elif %1 == 4
 set_ r9, %2
%else
 onto_ (%1 - 1) * 8, %2
%endif
%endmacro

; Go to %1 when the last call to COM failed.
%macro failed 1
 test eax, eax
 js %1
%endmacro

; lw register, "text": the address of a UTF-16 text with a zero at its end
%macro lw 2
[section .rdata]
align 2
%%t: dw __utf16__(%2), 0
__?SECT?__
 lea %1, [%%t]
%endmacro
%macro wide 2+
%1: dw %2, 0
%endmacro
%define W(t) __utf16__(t)

; lf xmm, number: a constant with a point
%macro lf 2
[section .rdata]
align 4
%%f: dd __float32__(%2)
__?SECT?__
 movss %1, [%%f]
%endmacro
%macro ld_ 2
[section .rdata]
align 8
%%f: dq %2
__?SECT?__
 movsd %1, [%%f]
%endmacro
; ff [place], number: puts a constant with a point into memory
%macro ff 2
 mov dword %1, __float32__(%2)
%endmacro

%ifndef OWN_STACK
extern touch_stack
%endif
%endif
