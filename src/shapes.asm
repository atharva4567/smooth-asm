; Rectangles and colours: four numbers with a point each, so one register holds a whole one.
; Colours are red, green, blue, opacity.
%include "macros.inc"
%include "float.inc"
extern m_pow

section .bss
alignb 16
global nowhere, pal, palette_dark
nowhere: resd 4
%include "palette.inc"
palette_dark: resd 1
ring_at: resd 1
alignb 16
ring: resd 4 * 256          ; colours made on the way; each lives for the next 255

section .rdata
align 16
global white, black, clear
white: dd 1.0, 1.0, 1.0, 1.0
black: dd 0.0, 0.0, 0.0, 1.0
clear: dd 0.0, 0.0, 0.0, 0.0

section .text
; rcx: rectangle, xmm1: how much, r8: where the strip goes. Change only xmm0-xmm3.
global cut_top, cut_bottom, cut_left, cut_right, inset, center_in
cut_top:
 minss xmm1, [rcx + 12]
 movups xmm0, [rcx]
 movups [r8], xmm0
 movss [r8 + 12], xmm1
 movss xmm2, [rcx + 4]
 addss xmm2, xmm1
 movss [rcx + 4], xmm2
 movss xmm2, [rcx + 12]
 subss xmm2, xmm1
 movss [rcx + 12], xmm2
 ret
cut_bottom:
 minss xmm1, [rcx + 12]
 movss xmm2, [rcx + 12]
 subss xmm2, xmm1
 movss [rcx + 12], xmm2
 movups xmm0, [rcx]
 movups [r8], xmm0
 addss xmm2, [rcx + 4]
 movss [r8 + 4], xmm2
 movss [r8 + 12], xmm1
 ret
cut_left:
 minss xmm1, [rcx + 8]
 movups xmm0, [rcx]
 movups [r8], xmm0
 movss [r8 + 8], xmm1
 movss xmm2, [rcx]
 addss xmm2, xmm1
 movss [rcx], xmm2
 movss xmm2, [rcx + 8]
 subss xmm2, xmm1
 movss [rcx + 8], xmm2
 ret
cut_right:
 minss xmm1, [rcx + 8]
 movss xmm2, [rcx + 8]
 subss xmm2, xmm1
 movss [rcx + 8], xmm2
 movups xmm0, [rcx]
 movups [r8], xmm0
 addss xmm2, [rcx]
 movss [r8], xmm2
 movss [r8 + 8], xmm1
 ret
; rcx, xmm1 to the sides, xmm2 up and down, r9: result
inset:
 unpcklps xmm1, xmm2        ; dx dy
 xorps xmm3, xmm3
 movaps xmm2, xmm1
 addps xmm2, xmm2
 subps xmm3, xmm2
 movlhps xmm1, xmm3         ; dx dy -2dx -2dy
 movups xmm0, [rcx]
 addps xmm0, xmm1
 xorps xmm2, xmm2
 movaps xmm3, xmm0
 maxps xmm3, xmm2
 shufps xmm0, xmm3, 0xe4    ; no size below nought
 movups [r9], xmm0
 ret
; rcx, xmm1 wide, xmm2 high, r9: result
center_in:
 movaps xmm3, xmm1
 unpcklps xmm3, xmm2        ; w h
 movups xmm0, [rcx]
 movhlps xmm2, xmm0         ; the width and height around it
 lf xmm1, 0.5
 shufps xmm1, xmm1, 0
 mulps xmm2, xmm1
 addps xmm0, xmm2
 mulps xmm1, xmm3
 subps xmm0, xmm1
 movlhps xmm0, xmm3
 movups [r9], xmm0
 ret

; A place for a colour → rax; changes nothing else
global tint_slot
tint_slot:
 mov eax, [ring_at]
 inc dword [ring_at]
 and eax, 255
 shl eax, 4
 push rcx
 lea rcx, [ring]
 add rax, rcx
 pop rcx
 ret
; Colour rcx with opacity xmm1 → rax
global alpha
alpha:
 call tint_slot
 movups xmm0, [rcx]
 movups [rax], xmm0
 movss [rax + 12], xmm1
 ret
; Colour rcx with its opacity times xmm1 → rax
global faded
faded:
 mulss xmm1, [rcx + 12]
 jmp alpha
; Colours rcx and rdx mixed, xmm2 of the second → rax
global mix
mix:
 call tint_slot
 shufps xmm2, xmm2, 0
 movups xmm0, [rcx]
 movups xmm1, [rdx]
 subps xmm1, xmm0
 mulps xmm1, xmm2
 addps xmm0, xmm1
 movups [rax], xmm0
 ret
; 0xRRGGBB in ecx → rax
global rgb
rgb:
 call tint_slot
 movd xmm0, ecx
 pxor xmm1, xmm1
 punpcklbw xmm0, xmm1
 punpcklwd xmm0, xmm1
 pshufd xmm0, xmm0, 0xc6    ; blue green red → red green blue
 cvtdq2ps xmm0, xmm0
 lf xmm1, 255.0
 shufps xmm1, xmm1, 0
 divps xmm0, xmm1
 movups [rax], xmm0
 mov dword [rax + 12], __float32__(1.0)
 ret

; How bright colour rcx looks → xmm0
proc luminance
 begin 2
 mov rbx, rcx
 lea rdi, [.weights]
 xorps xmm7, xmm7
 xor esi, esi
.next:
 movss xmm0, [rbx + rsi * 4]
 lf xmm1, 0.04045
 ucomiss xmm0, xmm1
 ja .curve
 mfop xmm0, div, 12.92
 jmp .add
.curve:
 mfop xmm0, add, 0.055
 mfop xmm0, div, 1.055
 cvtss2sd xmm0, xmm0
 ld_ xmm1, 2.4
 call m_pow
 cvtsd2ss xmm0, xmm0
.add:
 mulss xmm0, [rdi + rsi * 4]
 addss xmm7, xmm0
 inc esi
 cmp esi, 3
 jb .next
 movaps xmm0, xmm7
 leave_
[section .rdata]
align 4
.weights: dd 0.2126, 0.7152, 0.0722
__?SECT?__
endproc
; How well colours rcx and rdx can be told apart → xmm0
proc contrast
 begin 1
 mov rbx, rdx
 call luminance
 movaps xmm6, xmm0
 mov rcx, rbx
 call luminance
 movaps xmm1, xmm0
 maxss xmm0, xmm6
 minss xmm1, xmm6
 mfop xmm0, add, 0.05
 mfop xmm1, add, 0.05
 divss xmm0, xmm1
 leave_
endproc

; Colour rcx as hue 0-360, saturation, lightness at rdx
proc hsl
 begin 3
 movss xmm0, [rcx]
 movss xmm1, [rcx + 4]
 movss xmm2, [rcx + 8]
 movaps xmm3, xmm0
 maxss xmm3, xmm1
 maxss xmm3, xmm2           ; the most
 movaps xmm4, xmm0
 minss xmm4, xmm1
 minss xmm4, xmm2
 movaps xmm5, xmm3
 addss xmm5, xmm4
 mfop xmm5, mul, 0.5
 movss [rdx + 8], xmm5
 mov qword [rdx], 0
 movaps xmm8, xmm3          ; how far apart
 subss xmm8, xmm4
 lf xmm4, 0.00001
 ucomiss xmm8, xmm4
 jb .out
 ; hue
 ucomiss xmm3, xmm0
 jne .green
 subss xmm1, xmm2
 divss xmm1, xmm8
 xorps xmm0, xmm0
 ucomiss xmm1, xmm0
 jae .hue
 mfop xmm1, add, 6.0
 jmp .hue
.green:
 ucomiss xmm3, xmm1
 jne .blue
 subss xmm2, xmm0
 divss xmm2, xmm8
 mf xmm1, xmm2, add, 2.0
 jmp .hue
.blue:
 subss xmm0, xmm1
 divss xmm0, xmm8
 mf xmm1, xmm0, add, 4.0
.hue:
 mfop xmm1, mul, 60.0
 movss [rdx], xmm1
 ; saturation
 mf xmm1, xmm5, mul, 2.0, sub, 1.0
 pslld xmm1, 1
 psrld xmm1, 1
 lf xmm0, 1.0
 subss xmm0, xmm1
 mfop xmm0, max, 0.00001
 divss xmm8, xmm0
 mfop xmm8, min, 1.0
 movss [rdx + 4], xmm8
.out:
 leave_
endproc
; Hue xmm0, saturation xmm1, lightness xmm2 → rax: a colour
proc from_hsl
 begin 3
 movaps xmm6, xmm0
 movaps xmm7, xmm2
 mfop xmm2, mul, 2.0
 mfop xmm2, sub, 1.0
 pslld xmm2, 1
 psrld xmm2, 1
 lf xmm3, 1.0
 subss xmm3, xmm2
 mulss xmm3, xmm1           ; c
 movaps xmm8, xmm3
.round:
 lf xmm4, 360.0
 ucomiss xmm6, xmm4
 jb .low
 subss xmm6, xmm4
 jmp .round
.low:
 mfop xmm6, div, 60.0
 cvttss2si ebx, xmm6
 mov eax, ebx
 and eax, -2
 cvtsi2ss xmm0, eax
 subss xmm6, xmm0
 mfop xmm6, sub, 1.0
 pslld xmm6, 1
 psrld xmm6, 1
 lf xmm0, 1.0
 subss xmm0, xmm6
 mulss xmm0, xmm3           ; x
 mfop xmm3, mul, 0.5
 subss xmm7, xmm3           ; m
 call tint_slot
 lea rdx, [.order]
 lea rcx, [rbx * 2 + rbx]
 add rdx, rcx
 xor ecx, ecx
.part:
 xorps xmm1, xmm1
 cmp byte [rdx + rcx], 1
 jb .put
 movaps xmm1, xmm8
 je .put
 movaps xmm1, xmm0
.put:
 addss xmm1, xmm7
 movss [rax + rcx * 4], xmm1
 inc ecx
 cmp ecx, 3
 jb .part
 mov dword [rax + 12], __float32__(1.0)
 leave_
[section .rdata]
; which of nothing, c and x is red, green and blue
.order: db 1,2,0, 2,1,0, 0,1,2, 0,2,1, 2,0,1, 1,0,2
__?SECT?__
endproc

; The same hue as rcx, where it works on dark and light glass → rax
proc vivid
 local %$q, 16
 begin
 lea rdx, [%$q]
 call hsl
 movss xmm0, [%$q]
 mf xmm1, [%$q + 4], max, 0.55, min, 0.85
 mf xmm2, [%$q + 8], max, 0.58, min, 0.68
 call from_hsl
 mov rbx, rax
 mov ecx, 0x131318
 call rgb
 mov rsi, rax
 mov edi, 8
.next:
 mov rcx, rbx
 mov rdx, rsi
 call contrast
 lf xmm1, 5.0
 ucomiss xmm0, xmm1
 jae .out
 lf xmm2, 0.08
 mov rcx, rbx
 lea rdx, [white]
 call mix
 mov rbx, rax
 dec edi
 jnz .next
.out:
 mov rax, rbx
 leave_
endproc

; pal_ name, colour, opacity
%macro pal_ 2-3
%ifidni %2, _
%elifnum %2
 mov ecx, %2
 call rgb
 mov rcx, rax
%else
 lea rcx, [%2]
%endif
%if %0 == 3
 lfx xmm1, %3
 call alpha
 mov rcx, rax
%endif
 movups xmm0, [rcx]
 movups [pal.%1], xmm0
%endmacro
%macro hue_ 2-3 0.0
 mf xmm0, [%$q], add, %3
 lf xmm1, %1
 lf xmm2, %2
 call from_hsl
 mov rcx, rax
%endmacro

; Fills `pal`. rcx: accent, edx: 1 for dark, xmm2: how strong the glass is tinted
proc palette
 local %$q, 16
 local %$k
 local %$accent, 16
 begin
 mov [palette_dark], edx
 mov ebx, edx
 mfop xmm2, max, 0.3
 mfop xmm2, min, 0.95
 movss [%$k], xmm2
 copy_ %$accent, rcx
 lea rdx, [%$q]
 call hsl
 test ebx, ebx
 jz .light
 pal_ text, 0xf6f6f8
 pal_ dim, white, 0.66
 pal_ faint, white, 0.46
 pal_ card, white, 0.065
 pal_ track, white, 0.12
 pal_ well, white, 0.065
 pal_ raised, white, 0.17
 pal_ glow, white, 0.065
 pal_ line, white, 0.09
 pal_ accent, %$accent
 mov ecx, 0x101014
 call rgb
 mov rsi, rax
 lea rcx, [%$accent]
 mov rdx, rsi
 call contrast
 movss [%$q + 12], xmm0
 lea rcx, [%$accent]
 lea rdx, [white]
 call contrast
 ucomiss xmm0, [%$q + 12]
 jbe .ink
 lea rsi, [white]
.ink:
 pal_ on_accent, rsi
 hue_ 0.16, 0.075
 pal_ tint_top, _, [%$k]
 hue_ 0.20, 0.055
 mov rsi, rax
 mf xmm5, [%$k], add, 0.08, min, 0.97
 mov rcx, rsi
 pal_ tint_bottom, _, xmm5
 hue_ 0.10, 0.09
 pal_ solid, _
 pal_ rim, white, 0.11
 pal_ gleam, white, 0.62
 pal_ sheen, white, 0.12
 hue_ 0.75, 0.6
 pal_ aura, _, 0.13
 hue_ 0.7, 0.62, 42.0
 pal_ aura_far, _, 0.09
 lea rcx, [%$accent]
 lea rdx, [white]
 lf xmm2, 0.72
 call mix
 mov rcx, rax
 pal_ beam, _, 0.21
 pal_ shade, black, 0.34
 pal_ good, 0x4ade80
 pal_ warn, 0xfbbf24
 pal_ bad, 0xf87171
 jmp .out
.light:
 ; White glass needs more body than black, or a dark wallpaper makes it look dirty.
 lf xmm0, 1.0
 subss xmm0, [%$k]
 mfop xmm0, mul, 0.62
 lf xmm1, 1.0
 subss xmm1, xmm0
 movss [%$k], xmm1
 ; Darker, but no less of a colour
 lea rsi, [%$accent]
.darker:
 mov rcx, rsi
 lea rdx, [white]
 call contrast
 lf xmm1, 4.5
 ucomiss xmm0, xmm1
 jae .deep
 mf [%$q + 8], [%$q + 8], sub, 0.015
 movss xmm0, [%$q]
 mf xmm1, [%$q + 4], max, 0.62
 movss xmm2, [%$q + 8]
 call from_hsl
 mov rsi, rax
 jmp .darker
.deep:
 pal_ accent, rsi
 pal_ text, 0x16161a
 pal_ dim, black, 0.62
 pal_ faint, black, 0.48
 pal_ card, white, 0.46
 pal_ track, black, 0.08
 pal_ well, black, 0.055
 pal_ raised, white, 0.88
 pal_ glow, black, 0.045
 pal_ line, black, 0.08
 pal_ on_accent, white
 hue_ 0.30, 0.97
 mov rsi, rax
 pal_ tint_top, _, [%$k]
 hue_ 0.35, 0.9
 mov rdx, rax
 mov rcx, rsi
 lf xmm2, 0.6
 call mix
 mf xmm5, [%$k], add, 0.06, min, 0.97
 mov rcx, rax
 pal_ tint_bottom, _, xmm5
 hue_ 0.16, 0.95
 pal_ solid, _
 pal_ rim, white, 0.5
 pal_ gleam, white
 pal_ sheen, white, 0.55
 hue_ 0.75, 0.62
 pal_ aura, _, 0.13
 hue_ 0.7, 0.66, 42.0
 pal_ aura_far, _, 0.10
 pal_ beam, white, 0.62
 pal_ shade, black, 0.13
 pal_ good, 0x16a34a
 pal_ warn, 0xb45309
 pal_ bad, 0xdc2626
.out:
 leave_
endproc
