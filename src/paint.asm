; Drawing: rounded boxes, light, text, icons, rings. Places are in units of the interface.
; One painter is at work at a time, so what it works with lies in fixed places.
;
; Sizes of text are given in hundredths, so that they fit into whole registers: 1350 is 13.5.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
extern alloc, own, keep, query, scratch, wlen, alpha, faded, mix, release

FORMATS equ 128
DEEP equ 8

section .bss
global d2d_factory, d2d_device, d3d_device, dc, p_seen, p_area, p_scale
alignb 16
p_state:                    ; all that `p_sub` has to bring back
p_seen: resd 4              ; what can be seen; anything outside is not worth drawing
p_area: resd 4
p_x: resd 1                 ; the origin, in pixels
p_y: resd 1
 resd 2
P_STATE equ $ - p_state
p_saved: resb P_STATE * DEEP
clips: resd 4 * DEEP
p_depth: resd 1
clip_n: resd 1
p_scale: resd 1
 resd 1
d2d_factory: resq 1
d2d_device: resq 1
d3d_device: resq 1
dwrite: resq 1
round_ends: resq 1
tabular: resq 1
dc: resq 1
font_name: resw 64          ; from the settings; empty for that of the system
formats_n: resq 1
formats: resq FORMATS * 2   ; key, format

section .rdata
align 8
round_cap: dd 2, 2, 0, 2, 1.0, 0, 0
pixels_kind: dd 87, 1, 96.0, 96.0, 0, 0, 0, 0       ; premultiplied BGRA to draw with
target_kind: dd 87, 1, 96.0, 96.0, 1, 0, 0, 0
read_kind: dd 87, 1, 96.0, 96.0, 6, 0, 0, 0
wide text_family, W("Segoe UI Variable Text")
wide display_family, W("Segoe UI Variable Display")
wide icon_family, W("Segoe Fluent Icons")

; Makes the devices → eax: 1 when it worked.
;
; Painting happens on the processor: a page is a few milliseconds of work, once, and every movement
; after that belongs to the compositor of Windows.
proc paint_init
 local %$o
 begin
 inv D2D1CreateFactory, 0, &IID_ID2D1Factory1, 0, &d2d_factory
 failed .no
 inv D3D11CreateDevice, 0, D3D_DRIVER_TYPE_WARP, 0, D3D11_CREATE_DEVICE_BGRA_SUPPORT, 0, 0, D3D11_SDK_VERSION, &d3d_device, 0, 0
 failed .no
 call_ query, [d3d_device], &IID_IDXGIDevice
 test rax, rax
 jz .no
 com [d2d_factory], ID2D1Factory1.create_device, rax, &d2d_device
 failed .no
 inv DWriteCreateFactory, 0, &IID_IDWriteFactory, &dwrite
 failed .no
 com [d2d_factory], ID2D1Factory.create_stroke_style, &round_cap, 0, 0, &round_ends
 failed .no
 ; Figures of equal width, so that clocks and percentages do not wobble
 com [dwrite], IDWriteFactory.create_typography, &tabular
 failed .no
 mov rdx, DWRITE_FONT_FEATURE_TAG_TABULAR_FIGURES | 1 << 32
 com [tabular], IDWriteTypography.add_font_feature, rdx
 failed .no
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc

; Gives back the memory the devices keep for later. What is on the screen stays.
proc paint_trim
 begin
 com [d2d_device], ID2D1Device.clear_resources, 0
 call_ query, [d3d_device], &IID_IDXGIDevice3
 test rax, rax
 jz .out
 com rax, IDXGIDevice3.trim
.out:
 leave_
endproc

; Tells the device context where the origin is now.
proc place
 local %$m, 24
 begin
 movss xmm0, [p_scale]
 movss [%$m], xmm0
 mov dword [%$m + 4], 0
 mov dword [%$m + 8], 0
 movss [%$m + 12], xmm0
 mov rax, [p_x]
 mov [%$m + 16], rax
 com [dc], ID2D1DeviceContext.set_transform, &%$m
 leave_
endproc
; Begins painting with context rcx on an area [rdx] = width, height. xmm2: scale, xmm3: packed, the
; origin in pixels
proc p_begin
 begin
 mov [dc], rcx
 movss [p_scale], xmm2
 movlps [p_x], xmm3
 mov rax, [rdx]
 mov qword [p_seen], 0
 mov [p_seen + 8], rax
 mov qword [p_area], 0
 mov [p_area + 8], rax
 mov dword [p_depth], 0
 mov dword [clip_n], 0
 call place
 com [dc], ID2D1DeviceContext.set_text_antialias_mode, 2
 leave_
endproc
; Draw inside rectangle rcx as if it were everything, until `p_leave`.
proc p_sub
 begin
 mov rsi, rcx
 mov eax, [p_depth]
 imul edx, eax, P_STATE
 inc dword [p_depth]
 lea rdi, [p_saved]
 add rdi, rdx
 lea rdx, [p_state]
 movups xmm0, [rdx]
 movups xmm1, [rdx + 16]
 movups xmm2, [rdx + 32]
 movups [rdi], xmm0
 movups [rdi + 16], xmm1
 movups [rdi + 32], xmm2
 mf [p_x], [rsi], mul, [p_scale], add, [p_x]
 mf [p_y], [rsi + 4], mul, [p_scale], add, [p_y]
 ; Things may stick out, so only the outer limits count.
 mf [p_seen], [p_seen], sub, [rsi]
 mf [p_seen + 4], [p_seen + 4], sub, [rsi + 4]
 mov rax, [rsi + 8]
 mov [p_area + 8], rax
 call place
 leave_
endproc
proc p_leave
 begin
 dec dword [p_depth]
 imul edx, [p_depth], P_STATE
 lea rdi, [p_saved]
 add rdi, rdx
 lea rdx, [p_state]
 movups xmm0, [rdi]
 movups xmm1, [rdi + 16]
 movups xmm2, [rdi + 32]
 movups [rdx], xmm0
 movups [rdx + 16], xmm1
 movups [rdx + 32], xmm2
 call place
 leave_
endproc

section .text
; Zero flag: nothing of rectangle rcx can be seen. Changes xmm0-xmm3 and rax.
global p_sees
p_sees:
 movups xmm0, [rcx]
 movups xmm1, [p_seen]
 movhlps xmm2, xmm0
 addps xmm2, xmm0           ; right and bottom of it
 movhlps xmm3, xmm1
 addps xmm3, xmm1
 cmpps xmm0, xmm3, 1        ; begins before the seen part ends
 cmpps xmm1, xmm2, 1
 andps xmm0, xmm1
 movmskps eax, xmm0
 and eax, 3
 cmp eax, 3
 sete al
 test al, al
 ret
; Rectangle rcx as left, top, right, bottom at rdx
edges:
 movups xmm0, [rcx]
 movaps xmm1, xmm0
 movlhps xmm1, xmm1         ; x y x y
 xorps xmm2, xmm2
 movhlps xmm3, xmm0
 movlhps xmm2, xmm3         ; 0 0 w h
 addps xmm1, xmm2
 movups [rdx], xmm1
 ret

; A brush of colour rcx → rax
proc brush
 local %$b
 begin
 mov qword [%$b], 0
 com [dc], ID2D1DeviceContext.create_solid_color_brush, rcx, 0, &%$b
 mov rcx, [%$b]
 call own
 leave_
endproc
; A rounded box: rectangle rcx, corners xmm1 → at rdx
rounded:
 movss xmm4, [rcx + 8]
 minss xmm4, [rcx + 12]
 mfop xmm4, mul, 0.5
 minss xmm1, xmm4
 movss [rdx + 16], xmm1
 movss [rdx + 20], xmm1
 jmp edges

; Fills rectangle rcx, corners xmm1, with colour r8.
proc p_fill
 local %$box, 24
 begin
 mov rbx, rcx
 mov rsi, r8
 xorps xmm0, xmm0
 ucomiss xmm0, [rsi + 12]
 jae .out
 ucomiss xmm0, [rbx + 8]
 jae .out
 ucomiss xmm0, [rbx + 12]
 jae .out
 lea rdx, [%$box]
 call rounded
 mov rcx, rbx
 call p_sees
 jz .out
 mov rcx, rsi
 call brush
 test rax, rax
 jz .out
 com [dc], ID2D1DeviceContext.fill_rounded_rectangle, &%$box, rax
.out:
 leave_
endproc
; Outlines rectangle rcx, corners xmm1, width xmm2, colour r9; the line stays inside.
proc p_stroke
 local %$r, 16
 local %$box, 24
 local %$w
 local %$q
 begin
 mov rbx, rcx
 mov rsi, r9
 movss [%$w], xmm2
 mfop xmm2, mul, 0.5
 subss xmm1, xmm2
 mfop xmm1, max, 0.0
 movss [%$q], xmm1
 inset_ rbx, xmm2, xmm2, %$r
 movss xmm1, [%$q]
 lea rcx, [%$r]
 lea rdx, [%$box]
 call rounded
 mov rcx, rsi
 call brush
 test rax, rax
 jz .out
 movss xmm3, [%$w]
 com [dc], ID2D1DeviceContext.draw_rounded_rectangle, &%$box, rax, _, 0
.out:
 leave_
endproc

; A brush that changes its colour from one point to another. rcx: colours, each with its place in
; front (20 bytes), edx: how many, r8: rectangle, r9d: 0 downwards, 1 to the right, 2 across → rax
proc gradient
 local %$ends, 16
 local %$c
 local %$b
 begin
 mov rbx, r8
 mov esi, r9d
 mov qword [%$c], 0
 mov qword [%$b], 0
 mov r8d, edx
 com [dc], ID2D1RenderTarget.create_gradient_stop_collection, rcx, r8, 0, 0, &%$c
 failed .none
 mov rcx, [%$c]
 call own
 mov rcx, rbx
 lea rdx, [%$ends]
 call edges
 test esi, esi
 jnz .right
 mov eax, [rbx]
 mov [%$ends + 8], eax
.right:
 cmp esi, 1
 jne .make
 mov eax, [rbx + 4]
 mov [%$ends + 12], eax
.make:
 com [dc], ID2D1DeviceContext.create_linear_gradient_brush, &%$ends, 0, [%$c], &%$b
 mov rcx, [%$b]
 call own
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; Fills rectangle rcx, corners xmm1, with colours r8, r9d of them, the direction in bits 8-9.
proc p_light
 local %$box, 24
 begin
 mov rbx, rcx
 mov rsi, r8
 mov edi, r9d
 xorps xmm0, xmm0
 ucomiss xmm0, [rbx + 8]
 jae .out
 ucomiss xmm0, [rbx + 12]
 jae .out
 lea rdx, [%$box]
 call rounded
 mov rcx, rbx
 call p_sees
 jz .out
 movzx edx, dil
 shr edi, 8
 call_ gradient, rsi, rdx, rbx, rdi
 test rax, rax
 jz .out
 com [dc], ID2D1DeviceContext.fill_rounded_rectangle, &%$box, rax
.out:
 leave_
endproc
; Outlines rectangle rcx, corners xmm1, width xmm2, in colours r9; [fifth] like r9d above.
proc p_edge
 local %$r, 16
 local %$box, 24
 local %$w
 local %$q
 begin
 mov rbx, rcx
 mov rsi, r9
 mov edi, [rbp + 48]
 movss [%$w], xmm2
 mfop xmm2, mul, 0.5
 subss xmm1, xmm2
 mfop xmm1, max, 0.0
 movss [%$q], xmm1
 inset_ rbx, xmm2, xmm2, %$r
 xorps xmm0, xmm0
 ucomiss xmm0, [%$r + 8]
 jae .out
 ucomiss xmm0, [%$r + 12]
 jae .out
 mov rcx, rbx
 call p_sees
 jz .out
 movss xmm1, [%$q]
 lea rcx, [%$r]
 lea rdx, [%$box]
 call rounded
 movzx edx, dil
 shr edi, 8
 call_ gradient, rsi, rdx, rbx, rdi
 test rax, rax
 jz .out
 movss xmm3, [%$w]
 com [dc], ID2D1DeviceContext.draw_rounded_rectangle, &%$box, rax, _, 0
.out:
 leave_
endproc

; An arc from twelve o'clock, clockwise. rcx: middle and radius (three numbers), xmm1: width,
; xmm2: how much of a turn, r9: colour
proc p_arc
 local %$el, 16
 local %$w
 local %$len
 local %$g
 local %$s
 local %$b
 local %$arc, 28
 begin
 mov rbx, rcx
 movss [%$w], xmm1
 mfop xmm2, max, 0.0
 mfop xmm2, min, 1.0
 movss [%$len], xmm2
 lf xmm0, 0.002
 ucomiss xmm2, xmm0
 jbe .out
 mov rcx, r9
 call brush
 mov [%$b], rax
 test rax, rax
 jz .out
 mov rax, [rbx]
 mov [%$el], rax
 mov eax, [rbx + 8]
 mov [%$el + 8], eax
 mov [%$el + 12], eax
 movss xmm2, [%$len]
 lf xmm0, 0.999
 ucomiss xmm2, xmm0
 jb .part
 movss xmm3, [%$w]
 com [dc], ID2D1DeviceContext.draw_ellipse, &%$el, [%$b], _, 0
 jmp .out
.part:
 com [d2d_factory], ID2D1Factory.create_path_geometry, &%$g
 failed .out
 mov rcx, [%$g]
 call own
 com rax, ID2D1PathGeometry.open, &%$s
 failed .out
 mov rcx, [%$s]
 call own
 mov rsi, rax
 ; the top
 movss xmm0, [rbx + 4]
 subss xmm0, [rbx + 8]
 movss [%$arc + 4], xmm0
 mov eax, [rbx]
 mov [%$arc], eax
 mov rdx, [%$arc]
 com rsi, ID2D1GeometrySink.begin_figure, rdx, 1
 fldpi
 fadd st0, st0
 fmul dword [%$len]
 fsincos
 fmul dword [rbx + 8]
 fchs
 fadd dword [rbx + 4]
 fstp dword [%$arc + 4]
 fmul dword [rbx + 8]
 fadd dword [rbx]
 fstp dword [%$arc]
 mov eax, [rbx + 8]
 mov [%$arc + 8], eax
 mov [%$arc + 12], eax
 mov dword [%$arc + 16], 0
 mov dword [%$arc + 20], 1
 xor eax, eax
 lf xmm0, 0.5
 comiss xmm0, [%$len]
 setb al
 mov [%$arc + 24], eax
 com rsi, ID2D1GeometrySink.add_arc, &%$arc
 com rsi, ID2D1GeometrySink.end_figure, 0
 com rsi, ID2D1GeometrySink.close
 movss xmm3, [%$w]
 com [dc], ID2D1DeviceContext.draw_geometry, [%$g], [%$b], _, [round_ends]
.out:
 leave_
endproc

section .data
align 4
global chart_w, chart_bare
chart_w: dd 1.6             ; how thick the line of a chart is
chart_bare: dd 0            ; 1: no colour below it
section .text
; A smooth line through r8d values at rdx (0 to 1, left to right) in rectangle rcx, colour r9, with
; a soft fill below
proc p_chart
 local %$g
 local %$s
 local %$b
 local %$step
 local %$pt
 local %$prev
 local %$bez, 24
 local %$ends, 16
 local %$c
 local %$st, 40
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov r12d, r8d
 mov r13, r9
 lea eax, [r12 - 1]
 cvtsi2ss xmm1, eax
 movss xmm0, [rbx + 8]
 divss xmm0, xmm1
 movss [%$step], xmm0
 mov r14d, 1                ; first the fill, then the line
 sub r14d, [chart_bare]
.path:
 com [d2d_factory], ID2D1Factory.create_path_geometry, &%$g
 failed .out
 call_ own, [%$g]
 com rax, ID2D1PathGeometry.open, &%$s
 failed .out
 call_ own, [%$s]
 mov rdi, rax
 xor ecx, ecx
 call .point
 mov [%$prev], rax
 test r14d, r14d
 jz .line
 mov eax, [rbx]
 mov [%$pt], eax
 mf [%$pt + 4], [rbx + 4], add, [rbx + 12]
 mov rdx, [%$pt]
 com rdi, ID2D1GeometrySink.begin_figure, rdx, 0
 mov rdx, [%$prev]
 com rdi, ID2D1GeometrySink.add_line, rdx
 jmp .curve
.line:
 mov rdx, [%$prev]
 com rdi, ID2D1GeometrySink.begin_figure, rdx, 1
.curve:
 mov r15d, 1
.next:
 mov ecx, r15d
 call .point
 mov [%$bez + 16], rax
 mf xmm0, [%$prev], add, [%$bez + 16], mul, 0.5
 movss [%$bez], xmm0
 movss [%$bez + 8], xmm0
 mov eax, [%$prev + 4]
 mov [%$bez + 4], eax
 mov eax, [%$bez + 20]
 mov [%$bez + 12], eax
 com rdi, ID2D1GeometrySink.add_bezier, &%$bez
 mov rax, [%$bez + 16]
 mov [%$prev], rax
 inc r15d
 cmp r15d, r12d
 jb .next
 test r14d, r14d
 jz .stroke
 mf [%$pt], [rbx], add, [rbx + 8]
 mf [%$pt + 4], [rbx + 4], add, [rbx + 12]
 mov rdx, [%$pt]
 com rdi, ID2D1GeometrySink.add_line, rdx
 com rdi, ID2D1GeometrySink.end_figure, 1
 com rdi, ID2D1GeometrySink.close
 movups xmm0, [r13]
 mov dword [%$st], 0
 movups [%$st + 4], xmm0
 mov dword [%$st + 20], __float32__(1.0)
 movups [%$st + 24], xmm0
 mf [%$st + 16], [r13 + 12], mul, 0.35
 mov dword [%$st + 36], 0
 call_ gradient, &%$st, 2, rbx, 0
 test rax, rax
 jz .out
 com [dc], ID2D1DeviceContext.fill_geometry, [%$g], rax, 0
 xor r14d, r14d
 jmp .path
.stroke:
 com rdi, ID2D1GeometrySink.end_figure, 0
 com rdi, ID2D1GeometrySink.close
 call_ brush, r13
 test rax, rax
 jz .out
 movss xmm3, [chart_w]
 com [dc], ID2D1DeviceContext.draw_geometry, [%$g], rax, _, [round_ends]
.out:
 leave_
; Where value ecx is → rax: x and y
.point:
 cvtsi2ss xmm0, ecx
 mulss xmm0, [%$step]
 addss xmm0, [rbx]
 movss [%$pt], xmm0
 mf xmm1, [rsi + rcx * 4], max, 0.0, min, 1.0
 mulss xmm1, [rbx + 12]
 mf xmm0, [rbx + 4], add, [rbx + 12]
 subss xmm0, xmm1
 movss [%$pt + 4], xmm0
 mov rax, [%$pt]
 ret
endproc

; A format for text. ecx: size in hundredths, edx: weight, r8d: 0 left, 1 middle, 2 right; 16 more
; for icons, 32 more to break lines → rax
; Takes the typeface from the settings; what was made for the one before is let go.
proc font_now
 extern cfg_get, wsame, release
 begin
 lw rcx, "look.font"
 call cfg_get
 lea rsi, [font_name]
 xor edi, edi
 test rax, rax
 jz .put
.letter:
 movzx ecx, word [rax + rdi * 2]
 test ecx, ecx
 jz .put
 mov [rsi + rdi * 2], cx
 inc edi
 cmp edi, 62
 jb .letter
.put:
 mov word [rsi + rdi * 2], 0
 lea rbx, [formats]
 mov edi, [formats_n]
 mov qword [formats_n], 0
.next:
 test edi, edi
 jz .out
 call_ release, [rbx + 8]
 add rbx, 16
 dec edi
 jmp .next
.out:
 leave_
endproc
proc format
 local %$f
 local %$dots
 local %$trim, 16
 begin
 mov ebx, ecx
 mov esi, edx
 mov edi, r8d
 mov r12, rbx
 shl r12, 16
 or r12, rsi
 shl r12, 8
 or r12, rdi
 lea r13, [formats]
 mov rcx, [formats_n]
 xor eax, eax
.look:
 cmp rax, rcx
 jae .make
 mov rdx, rax
 shl rdx, 4
 cmp [r13 + rdx], r12
 je .found
 inc rax
 jmp .look
.found:
 mov rax, [r13 + rdx + 8]
 jmp .out
.make:
 cvtsi2ss xmm0, ebx
 mfop xmm0, div, 100.0
 movss [%$trim], xmm0
 lea rdx, [icon_family]
 test edi, 16
 jnz .family
 lea rdx, [text_family]
 cmp ebx, 1800
 jb .family
 lea rdx, [display_family]
.family:
 cmp word [font_name], 0
 je .own
 test edi, 16
 jnz .own
 lea rdx, [font_name]
.own:
 lw r10, ""
 com [dwrite], IDWriteFactory.create_text_format, rdx, 0, rsi, 0, 5, dword [%$trim], &r10, &%$f
 failed .none
 mov r14, [%$f]
 mov edx, edi
 and edx, 3
 lea rcx, [.sides]
 mov edx, [rcx + rdx * 4]
 com r14, IDWriteTextFormat.set_text_alignment, rdx
 mov r15d, edi
 shr r15d, 5                ; 1 when lines are broken
 mov edx, 2                 ; in the middle, or at the top
 test r15d, r15d
 jz .height
 xor edx, edx
.height:
 com r14, IDWriteTextFormat.set_paragraph_alignment, rdx
 mov edx, r15d
 xor edx, 1
 com r14, IDWriteTextFormat.set_word_wrapping, rdx
 test edi, 16
 jnz .keep
 com [dwrite], IDWriteFactory.create_ellipsis_trimming_sign, r14, &%$dots
 failed .keep
 mov dword [%$trim], 1
 mov dword [%$trim + 4], 0
 mov dword [%$trim + 8], 0
 com r14, IDWriteTextFormat.set_trimming, &%$trim, [%$dots]
 call_ release, [%$dots]
.keep:
 mov rax, [formats_n]
 cmp rax, FORMATS
 jb .room
 xor eax, eax               ; sizes of text are few; this never happens in practice
.room:
 mov rdx, rax
 shl rdx, 4
 mov [r13 + rdx], r12
 mov [r13 + rdx + 8], r14
 inc rax
 mov [formats_n], rax
 mov rax, r14
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
[section .rdata]
align 4
.sides: dd 0, 2, 1
__?SECT?__
endproc

; Text rcx laid out in format rdx, width [r8], height [r8 + 4] → rax
proc layout
 local %$l
 begin
 mov rsi, rcx
 mov r9, rdx
 mov rdi, r8
 call wlen
 mov rbx, rax
 com [dwrite], IDWriteFactory.create_text_layout, rsi, rbx, r9, dword [rdi], dword [rdi + 4], &%$l
 failed .none
 mov rcx, [%$l]
 call own
 mov rsi, rax
 mov r8, 0xffffffff << 32
 com rsi, IDWriteTextLayout.set_typography, [tabular], r8
 mov rax, rsi
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; Text rcx in rectangle rdx, size r8d, weight r9d with the side (see `format`) in bits 16 and up,
; [fifth] colour. One line in the middle, with dots at the end when it does not fit.
proc p_text
 begin
 mov rsi, rcx
 mov rdi, rdx
 mov r12d, r8d
 mov r13d, r9d
 cmp word [rsi], 0
 je .out
 xorps xmm0, xmm0
 ucomiss xmm0, [rdi + 8]
 jae .out
 mov rcx, rdi
 call p_sees
 jz .out
 mov r8d, r13d
 shr r8d, 16
 and r13d, 0xffff
 call_ format, r12, r13, r8
 test rax, rax
 jz .out
 lea r8, [rdi + 8]
 call_ layout, rsi, rax, r8
 test rax, rax
 jz .out
 mov rbx, rax
 mov rcx, [rbp + 48]
 call brush
 test rax, rax
 jz .out
 mov rdx, [rdi]
 com [dc], ID2D1DeviceContext.draw_text_layout, rdx, rbx, rax, 6
.out:
 leave_
endproc
; How wide text rcx is on one line, size edx, weight r8d → xmm0, its height in xmm1
proc measure
 local %$m, 48
 local %$room
 begin
 mov rsi, rcx
 mov ecx, edx
 mov edx, r8d
 xor r8d, r8d
 call format
 mov rdx, rax
 mov dword [%$room], __float32__(100000.0)
 mov dword [%$room + 4], __float32__(100000.0)
 mov dword [%$m + 12], 0
 mov dword [%$m + 16], 0
 call_ layout, rsi, rdx, &%$room
 test rax, rax
 jz .out
 com rax, IDWriteTextLayout.get_metrics, &%$m
.out:
 movss xmm0, [%$m + 12]
 movss xmm1, [%$m + 16]
 leave_
endproc
; Icon cx of the system's font in the middle of rectangle rdx, size r8d, colour r9
proc p_icon
 local %$g
 local %$r, 16
 local %$box, 16
 begin
 mov [%$g], cx
 mov rdi, rdx
 mov esi, r8d
 mov rbx, r9
 mov rcx, rdi
 call p_sees
 jz .out
 call_ format, rsi, 400, 17
 mov r12, rax
 mov rcx, rbx
 call brush
 mov rbx, rax
 test rax, rax
 jz .out
 cvtsi2ss xmm1, esi
 mfop xmm1, div, -100.0
 movaps xmm2, xmm1
 inset_ rdi, xmm1, xmm2, %$r
 lea rcx, [%$r]
 lea rdx, [%$box]
 call edges
 com [dc], ID2D1DeviceContext.draw_text, &%$g, 1, r12, &%$box, rbx, 0, 0
.out:
 leave_
endproc

; --- pictures: width, height (both dd), what the device made of it, then the pixels ---

; Pixels rcx, width edx, height r8d → rax: a picture that stays


proc picture
 begin
 mov rsi, rcx
 mov ebx, edx
 mov r12d, r8d
 imul edx, r8d
 lea rcx, [rdx * 4 + PICTURE]
 lea r13, [rdx * 4]
 call alloc
 mov [rax], ebx
 mov [rax + 4], r12d
 lea rdi, [rax + PICTURE]
 mov rcx, r13
 rep movsb
 leave_
endproc
; What the device makes of picture rcx → rax
proc upload
 begin
 mov rbx, rcx
 mov rax, [rbx + 8]
 test rax, rax
 jnz .out
 mov r9d, [rbx]
 shl r9d, 2
 mov rdx, [rbx]
 lea r8, [rbx + PICTURE]
 com [dc], ID2D1DeviceContext.create_bitmap, rdx, r8, r9, &pixels_kind, &rbx + 8
 mov rax, [rbx + 8]
.out:
 leave_
endproc
; Picture rcx whole inside rectangle rdx, opacity xmm2
proc p_picture
 local %$r, 16
 local %$box, 16
 local %$o
 begin
 mov rbx, rcx
 mov rsi, rdx
 movss [%$o], xmm2
 mov rcx, rdx
 call p_sees
 jz .out
 mov rcx, rbx
 call upload
 test rax, rax
 jz .out
 mov rdi, rax
 cvtsi2ss xmm4, dword [rbx]
 cvtsi2ss xmm5, dword [rbx + 4]
 movss xmm0, [rsi + 8]
 divss xmm0, xmm4
 movss xmm1, [rsi + 12]
 divss xmm1, xmm5
 minss xmm0, xmm1
 mulss xmm4, xmm0
 mulss xmm5, xmm0
 middle rsi, xmm4, xmm5, %$r
 lea rcx, [%$r]
 lea rdx, [%$box]
 call edges
 movss xmm3, [%$o]
 com [dc], ID2D1DeviceContext.draw_bitmap, rdi, &%$box, _, 5, 0, 0
.out:
 leave_
endproc

proc p_clip
 local %$box, 16
 begin
 mov rbx, rcx
 lea rdx, [%$box]
 call edges
 com [dc], ID2D1DeviceContext.push_axis_aligned_clip, &%$box, 0
 mov eax, [clip_n]
 inc dword [clip_n]
 shl eax, 4
 lea rdx, [clips]
 movups xmm0, [p_seen]
 movups [rdx + rax], xmm0
 lea rcx, [p_seen]
 lea rdx, [%$box]
 ; both as edges: the larger beginnings, the smaller ends
 movups xmm4, [%$box]
 call edges
 movups xmm1, [%$box]
 movaps xmm2, xmm1
 maxps xmm1, xmm4
 minps xmm2, xmm4
 movhlps xmm2, xmm2         ; right bottom
 subps xmm2, xmm1
 xorps xmm0, xmm0
 maxps xmm2, xmm0
 movlhps xmm1, xmm2
 movups [p_seen], xmm1
 leave_
endproc
proc p_unclip
 begin
 dec dword [clip_n]
 mov eax, [clip_n]
 shl eax, 4
 lea rdx, [clips]
 movups xmm0, [rdx + rax]
 movups [p_seen], xmm0
 com [dc], ID2D1DeviceContext.pop_axis_aligned_clip
 leave_
endproc

; Paints into memory: ecx pixels wide, edx high, at scale xmm2, with procedure r9 → rax: pixels
proc offscreen
 local %$dc
 local %$target
 local %$back
 local %$map, 16
 local %$px
 local %$area
 local %$scale
 begin
 mov [%$px], ecx
 mov [%$px + 4], edx
 mov rbx, r9
 movss [%$scale], xmm2
 cvtsi2ss xmm0, ecx
 divss xmm0, xmm2
 movss [%$area], xmm0
 cvtsi2ss xmm0, edx
 divss xmm0, xmm2
 movss [%$area + 4], xmm0
 com [d2d_device], ID2D1Device.create_device_context, 0, &%$dc
 failed .no
 com [%$dc], ID2D1DeviceContext.create_bitmap, [%$px], 0, 0, &target_kind, &%$target
 failed .no
 com [%$dc], ID2D1DeviceContext.create_bitmap, [%$px], 0, 0, &read_kind, &%$back
 failed .no
 com [%$dc], ID2D1DeviceContext.set_target, [%$target]
 com [%$dc], ID2D1DeviceContext.begin_draw
 com [%$dc], ID2D1DeviceContext.clear, 0
 movss xmm2, [%$scale]
 xorps xmm3, xmm3
 call_ p_begin, [%$dc], &%$area
 call rbx
 com [%$dc], ID2D1DeviceContext.end_draw, 0, 0
 failed .no
 com [%$back], ID2D1Bitmap1.copy_from_bitmap, 0, [%$target], 0
 failed .no
 com [%$back], ID2D1Bitmap1.map, 1, &%$map
 failed .no
 mov ecx, [%$px]
 imul ecx, [%$px + 4]
 shl rcx, 2
 call scratch
 mov r12, rax
 mov rdi, rax
 mov ebx, [%$px + 4]
 mov rdx, [%$map + 8]
 mov r8d, [%$map]
.row:
 mov rsi, rdx
 mov ecx, [%$px]
 rep movsd
 add rdx, r8
 dec ebx
 jnz .row
 com [%$back], ID2D1Bitmap1.unmap
 call_ release, [%$back]
 call_ release, [%$target]
 call_ release, [%$dc]
 mov rax, r12
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
