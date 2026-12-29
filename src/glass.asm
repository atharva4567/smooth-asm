; A piece of glass: backdrop, tint, rim, shadow and content that all follow one shape.
;
; The shape is five numbers in one property set. Springs run on those numbers inside the compositor
; of Windows, and everything else is an expression of them, so no part can lag behind another.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%define GLASS_OWN
%include "glass.inc"
extern own, keep, query, scratch, wlen, alloc, d2d_device, d3d_device, anim_go, p_begin, dc, alpha
extern lit_rim, lit_face, lit_bevel, g_stop

section .bss
global compositor
compositor: resq 1
comp2: resq 1
comp3: resq 1
comp4: resq 1
comp5: resq 1
comp6: resq 1
surfaces: resq 1
values: resq 1              ; makes boxes of numbers
shadow_brush: resq 1
live_brush: resq 2          ; what is behind a glass: light look, dark look
g_scale: resd 1
global glass_solid, glass_calm
glass_solid: resd 1         ; nothing shines through
glass_calm: resd 1          ; no light passing over what opens
reach: resd 1               ; of the shadow

section .text
; Nothing works without these calls: when one fails the program ends, and its exit code is the line.
%macro sure 0
 test eax, eax
 jns %%fine
 mov ecx, __LINE__
 call broken
%%fine:
%endmacro
proc broken
 begin
 inv ExitProcess, rcx
 leave_
endproc

; Text rcx as Windows Runtime wants it, until the end of the turn → rax
proc hs
 local %$h
 begin
 mov rbx, rcx
 call wlen
 mov rsi, rax
 mov ecx, 24
 call scratch
 inv WindowsCreateStringReference, rbx, rsi, rax, &%$h
 sure
 mov rax, [%$h]
 leave_
endproc
; q_ register, object, interface: another side of it
%macro q_ 3
 lea rdx, [%3]
 set_ rcx, %2
 call query
%ifnidni %1, rax
 mov %1, rax
%endif
%endmacro
; Object rcx heads for animation r8 on property rdx, a text
proc animate
 begin
 mov rbx, rcx
 mov rsi, r8
 mov rcx, rdx
 call hs
 mov rdi, rax
 q_ rsi, rsi, IID_ICompositionAnimation
 q_ rbx, rbx, IID_ICompositionObject
 com rbx, ICompositionObject.start_animation, rdi, rsi
 sure
 leave_
endproc
; Formula rcx in which `g` is property set rdx → rax
proc formula
 local %$x
 begin
 mov rsi, rdx
 call hs
 com [compositor], ICompositor.create_expression_animation_with_expression, rax, &%$x
 sure
 call_ own, [%$x]
 q_ rbx, rax, IID_ICompositionAnimation
 q_ rsi, rsi, IID_ICompositionObject
 lw rcx, "g"
 call hs
 com rbx, ICompositionAnimation.set_reference_parameter, rax, rsi
 sure
 mov rax, rbx
 leave_
endproc
; A number in a box, xmm0 → rax
proc boxed
 local %$o
 begin
 movaps xmm1, xmm0
 com [values], IPropertyValueStatics.create_single, _, &%$o
 sure
 call_ own, [%$o]
 leave_
endproc
; Property rdx of set rcx becomes xmm2.
proc number
 local %$v
 begin
 mov rbx, rcx
 movss [%$v], xmm2
 mov rcx, rdx
 call hs
 movss xmm2, [%$v]
 com rbx, ICompositionPropertySet.insert_scalar, rax
 sure
 leave_
endproc

; How something goes quickly at first and lands softly → rax
proc ease
 local %$e
 begin
 mov rdx, 0x3f8000003e23d70a ; 0.16, 1
 mov r8, 0x3f8000003e99999a ; 0.3, 1
 com [compositor], ICompositor.create_cubic_bezier_easing_function, rdx, r8, &%$e
 sure
 call_ own, [%$e]
 q_ rax, rax, IID_ICompositionEasingFunction
 leave_
endproc
; Number rdx of rcx goes to xmm2 in r9d milliseconds, or at once with 0
proc fade_to
 local %$to
 local %$a
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov edi, r9d
 movss [%$to], xmm2
 com [compositor], ICompositor.create_scalar_key_frame_animation, &%$a
 sure
 call_ own, [%$a]
 q_ r12, rax, IID_IScalarKeyFrameAnimation
 test edi, edi
 jnz .slowly
 ; An animation surely takes the place of the one before. A value set after stopping that one can
 ; get lost, because the compositor skips what it believes to be there already.
 mov edi, 1
 xorps xmm1, xmm1
 movss xmm2, [%$to]
 com r12, IScalarKeyFrameAnimation.insert_key_frame
 sure
.slowly:
 call ease
 lf xmm1, 1.0
 movss xmm2, [%$to]
 com r12, IScalarKeyFrameAnimation.insert_key_frame_with_easing_function, _, _, rax
 sure
 q_ rax, r12, IID_IKeyFrameAnimation
 imul rdx, rdi, 10000
 com rax, IKeyFrameAnimation.set_duration, rdx
 sure
 call_ animate, rbx, rsi, r12
 leave_
endproc
; Number rdx of object rcx, kept in ANIM r8, heads for xmm3 on spring r9; 0 jumps there.
proc go_to
 local %$to
 local %$from
 local %$v
 local %$s
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov r12, r8
 mov r13, r9
 movss [%$to], xmm3
 movaps xmm1, xmm3
 call_ anim_go, r12, r13
 movss [%$from], xmm0
 movss [%$v], xmm1
 test eax, eax
 jz .jump
 com [comp4], ICompositor4.create_spring_scalar_animation, &%$s
 sure
 call_ own, [%$s]
 mov rdi, rax
 movss xmm1, [r13 + 4]
 com rdi, ISpringScalarNaturalMotionAnimation.set_damping_ratio
 sure
 com rdi, ISpringScalarNaturalMotionAnimation.set_period, [r13 + 8]
 sure
 q_ r14, rdi, IID_IScalarNaturalMotionAnimation
 movss xmm0, [%$to]
 call boxed
 q_ rax, rax, IID_IReference_Single
 com r14, IScalarNaturalMotionAnimation.set_final_value, rax
 sure
 movss xmm0, [%$from]
 call boxed
 q_ rax, rax, IID_IReference_Single
 com r14, IScalarNaturalMotionAnimation.set_initial_value, rax
 sure
 movss xmm1, [%$v]
 com r14, IScalarNaturalMotionAnimation.set_initial_velocity
 sure
 call_ animate, rbx, rsi, rdi
 jmp .out
.jump:
 movss xmm2, [%$to]
 call_ fade_to, rbx, rsi, _, 0
.out:
 leave_
endproc

; The compositor and what it paints on. xmm0: how large the interface is.
; Everything is drawn xmm0 times as large.
proc glass_scale
 begin
 ucomiss xmm0, [g_scale]
 je .out                    ; as before: the shadow can stay
 movss [g_scale], xmm0
 mfop xmm0, mul, 34.0
 roundss xmm0, xmm0, 0
 movss [reach], xmm0
 call shadow_init
.out:
 leave_
endproc
; The shadow of glass rcx is as far as it should be now.
proc glass_fit
 begin
 mov rbx, rcx
 lw rdx, "reach"
 movss xmm2, [reach]
 call_ number, [rbx + GLASS.props]
 lw rdx, "drop"
 mf xmm2, [reach], mul, 0.18
 roundss xmm2, xmm2, 0
 call_ number, [rbx + GLASS.props]
 leave_
endproc
proc glass_init
 local %$o
 begin
 movss [g_scale], xmm0
 mfop xmm0, mul, 34.0
 roundss xmm0, xmm0, 0
 movss [reach], xmm0
 mov rcx, 2 << 32 | 12      ; this thread, without a message loop of its own kind
 mov [%$o], rcx
 mov ecx, 12
 call scratch
 mov dword [rax], 12
 mov dword [rax + 4], 2
 mov dword [rax + 8], 0
 inv CreateDispatcherQueueController, rax, &%$o
 sure
 lw rcx, "Windows.UI.Composition.Compositor"
 call hs
 inv RoActivateInstance, rax, &%$o
 sure
 mov rbx, [%$o]
%macro side 2
 q_ rax, rbx, IID_%2
 mov [%1], rax
 call_ keep, rax
%endmacro
 side compositor, ICompositor
 side comp2, ICompositor2
 side comp3, ICompositor3
 side comp4, ICompositor4
 side comp5, ICompositor5
 side comp6, ICompositor6
 q_ rax, rbx, IID_ICompositorInterop
 com rax, ICompositorInterop.create_graphics_device, [d2d_device], &%$o
 sure
 mov rbx, [%$o]
 side surfaces, ICompositionGraphicsDevice
 lw rcx, "Windows.Foundation.PropertyValue"
 call hs
 inv RoGetActivationFactory, rax, &IID_IPropertyValueStatics, &values
 sure
 call shadow_init
 leave_
endproc

; Shows window rcx the visuals below a new container → rax: the container
proc attach
 local %$o
 begin
 mov rbx, rcx
 q_ rax, [compositor], IID_ICompositorDesktopInterop
 com rax, ICompositorDesktopInterop.create_desktop_window_target, rbx, 0, &%$o
 sure
 mov rcx, [%$o]             ; stays for as long as the window
 q_ rsi, rcx, IID_ICompositionTarget
 call container
 mov rbx, rax
 q_ rax, rbx, IID_IVisual
 com rsi, ICompositionTarget.set_root, rax
 sure
 mov rax, rbx
 leave_
endproc
proc container
 local %$o
 begin
 com [compositor], ICompositor.create_container_visual, &%$o
 sure
 mov rax, [%$o]
 leave_
endproc
proc sprite
 local %$o
 begin
 com [compositor], ICompositor.create_sprite_visual, &%$o
 sure
 mov rax, [%$o]
 leave_
endproc
; Puts visual rdx on top of what container rcx has
proc add_top
 local %$o
 begin
 mov rbx, rdx
 q_ rax, rcx, IID_IContainerVisual
 com rax, IContainerVisual.children, &%$o
 sure
 call_ own, [%$o]
 mov rsi, rax
 q_ rax, rbx, IID_IVisual
 com rsi, IVisualCollection.insert_at_top, rax
 sure
 leave_
endproc

; Where visual rcx is: xmm1, xmm2
proc place_at
 local %$v, 16
 begin
 movss [%$v], xmm1
 movss [%$v + 4], xmm2
 mov dword [%$v + 8], 0
 q_ rax, rcx, IID_IVisual
 com rax, IVisual.set_offset, &%$v
 sure
 leave_
endproc
; How large visual rcx is: xmm1, xmm2
proc size_to
 local %$v
 begin
 movss [%$v], xmm1
 movss [%$v + 4], xmm2
 q_ rax, rcx, IID_IVisual
 com rax, IVisual.set_size, [%$v]
 sure
 leave_
endproc
; Visual rcx is seen (edx 1) or not
proc show
 begin
 mov ebx, edx
 q_ rax, rcx, IID_IVisual
 com rax, IVisual.set_is_visible, rbx
 sure
 leave_
endproc
proc clip_edges
 local %$c
 begin
 mov rbx, rcx
 com [compositor], ICompositor.create_inset_clip, &%$c
 sure
 call_ own, [%$c]
 q_ rsi, rax, IID_ICompositionClip
 q_ rax, rbx, IID_IVisual
 com rax, IVisual.set_clip, rsi
 sure
 leave_
endproc

; --- layers ---

; Makes LAYER rcx.
proc layer_new
 local %$o
 begin
 mov rbx, rcx
 call sprite
 mov [rbx + LAYER.visual], rax
 com [compositor], ICompositor.create_surface_brush, &%$o
 sure
 mov rsi, [%$o]
 q_ rax, rsi, IID_ICompositionSurfaceBrush
 mov [rbx + LAYER.brush], rax
 call_ keep, rax
 mov rsi, rax
 com rsi, ICompositionSurfaceBrush.set_stretch, CompositionStretch_None
 xorps xmm1, xmm1
 com rsi, ICompositionSurfaceBrush.set_horizontal_alignment_ratio
 xorps xmm1, xmm1
 com rsi, ICompositionSurfaceBrush.set_vertical_alignment_ratio
 q_ rdi, rsi, IID_ICompositionBrush
 q_ rax, [rbx + LAYER.visual], IID_ISpriteVisual
 com rax, ISpriteVisual.set_brush, rdi
 sure
 leave_
endproc
; Paints LAYER rcx, xmm1 by xmm2 units of the interface, with procedure r9.
proc layer_paint
 local %$area
 local %$px
 local %$o
 local %$at
 local %$dc
 local %$size_
 begin
 mov rbx, rcx
 mov r12, r9
 movss [%$area], xmm1
 movss [%$area + 4], xmm2
 mf xmm0, [%$area], mul, [g_scale], max, 1.0
 roundss xmm0, xmm0, 2
 movss [%$size_], xmm0
 cvttss2si eax, xmm0
 mov [%$px], eax
 mf xmm0, [%$area + 4], mul, [g_scale], max, 1.0
 roundss xmm0, xmm0, 2
 movss [%$size_ + 4], xmm0
 cvttss2si eax, xmm0
 mov [%$px + 4], eax
 cmp qword [rbx + LAYER.surface], 0
 jne .there
 com [surfaces], ICompositionGraphicsDevice.create_drawing_surface, [%$size_], 87, 1, &%$o
 sure
 q_ rsi, [%$o], IID_ICompositionSurface
 com [rbx + LAYER.brush], ICompositionSurfaceBrush.set_surface, rsi
 sure
 q_ rax, [%$o], IID_ICompositionDrawingSurfaceInterop
 mov [rbx + LAYER.surface], rax
 call_ keep, rax
 jmp .sized
.there:
 mov rax, [%$px]
 cmp rax, [rbx + LAYER.w]
 je .same
 com [rbx + LAYER.surface], ICompositionDrawingSurfaceInterop.resize, rax
 sure
.sized:
 mov rax, [%$px]
 mov [rbx + LAYER.w], rax
 movss xmm1, [%$size_]
 movss xmm2, [%$size_ + 4]
 call_ size_to, [rbx + LAYER.visual]
.same:
 com [rbx + LAYER.surface], ICompositionDrawingSurfaceInterop.begin_draw, 0, &IID_ID2D1DeviceContext, &%$dc, &%$at
 sure
 mov rsi, [%$dc]
 lf xmm1, 96.0
 movaps xmm2, xmm1
 com rsi, ID2D1DeviceContext.set_dpi
 cvtsi2ss xmm0, dword [%$at]
 movss [%$at], xmm0
 cvtsi2ss xmm0, dword [%$at + 4]
 movss [%$at + 4], xmm0
 movss xmm2, [g_scale]
 movq xmm3, [%$at]
 call_ p_begin, rsi, &%$area
 com rsi, ID2D1DeviceContext.clear, 0
 call r12
 com [rbx + LAYER.surface], ICompositionDrawingSurfaceInterop.end_draw
 sure
 mov rax, [rsi]
 mov rcx, rsi
 call [rax + 16]
 leave_
endproc

; --- the shadow ---

section .bss
shadow_layer: resb LAYER_size
shadow_box: resd 4
section .text
; Boxes on top of each other make a fall-off: wide and soft, with a tight one where it touches.
; Coverage a in n steps: each adds what is missing of the one before.
proc shadow_paint
 local %$r, 16
 local %$c, 16
 local %$g
 local %$last
 begin
 movups xmm0, [black]
 movups [%$c], xmm0
 mov dword [%$last], 0
 mov esi, 96
.ring:
 ; d: how far from the edge, as a part of the reach, 1 to 0
 cvtsi2ss xmm0, esi
 mfop xmm0, div, 96.0
 movss [%$g], xmm0
 lf xmm1, 0.88
 subss xmm1, xmm0
 mfop xmm1, max, 0.0
 movaps xmm2, xmm1
 mulss xmm1, xmm2
 mulss xmm1, xmm2
 mfop xmm1, mul, 0.62
 lf xmm2, 1.0
 mf xmm3, [%$g], div, 0.22
 subss xmm2, xmm3
 mfop xmm2, max, 0.0
 mulss xmm2, xmm2
 mfop xmm2, mul, 0.30
 addss xmm1, xmm2           ; how dark it is to be here
 cmp dword [palette_dark], 0
 jne .dark
 mfop xmm1, mul, 0.55
.dark:
 ; with what lies there already: 1 - (1 - a) / (1 - last)
 lf xmm2, 1.0
 subss xmm2, xmm1
 lf xmm3, 1.0
 subss xmm3, [%$last]
 divss xmm2, xmm3
 lf xmm3, 1.0
 subss xmm3, xmm2
 movss [%$c + 12], xmm3
 movss [%$last], xmm1
 lf xmm2, 1.0
 subss xmm2, [%$g]
 mulss xmm2, [reach]
 inset_ shadow_box, xmm2, xmm2, %$r
 mf xmm1, [%$g], mul, [reach]
 mf xmm0, [real_scale], mul, 22.0
 addss xmm1, xmm0
 call_ p_fill, &%$r, _, &%$c
 dec esi
 jnz .ring
 leave_
extern p_fill
endproc
proc shadow_init
 local %$o
 begin
 lea rcx, [shadow_layer]
 call layer_new
 mf xmm0, [g_scale], mul, 22.0
 addss xmm0, [reach]
 addss xmm0, xmm0
 mfop xmm0, add, 2.0
 movss [shadow_box + 8], xmm0
 movss [shadow_box + 12], xmm0
 movaps xmm1, xmm0
 movaps xmm2, xmm0
 call_ layer_paint_px, &shadow_layer, _, _, &shadow_paint
 com [shadow_layer + LAYER.brush], ICompositionSurfaceBrush.set_stretch, CompositionStretch_Fill
 sure
 com [comp2], ICompositor2.create_nine_grid_brush, &%$o
 sure
 mov rbx, [%$o]
 mf xmm1, [g_scale], mul, 22.0
 addss xmm1, [reach]
 com rbx, ICompositionNineGridBrush.set_insets
 sure
 q_ rax, [shadow_layer + LAYER.brush], IID_ICompositionBrush
 com rbx, ICompositionNineGridBrush.set_source, rax
 sure
 q_ rax, rbx, IID_ICompositionBrush
 mov [shadow_brush], rax
 call_ keep, rax
 leave_
endproc
; `layer_paint` with sizes in pixels
proc layer_paint_px
 local %$k
 begin
 mov eax, [g_scale]
 mov [%$k], eax
 mov dword [g_scale], __float32__(1.0)
 mov eax, [%$k]
 mov [real_scale], eax      ; for what is painted here
 call layer_paint
 mov eax, [%$k]
 mov [g_scale], eax
 leave_
endproc
section .bss
real_scale: resd 1

; --- glass ---

section .text
; A sprite over all of the glass at rbx, in the container of its body → rax
proc pane
 begin
 call sprite
 mov rsi, rax
 follow rsi, "Offset", "Vector3(g.px - g.w * g.ax, g.py - g.h * g.ay, 0)"
 follow rsi, "Size", "Vector2(g.w, g.h)"
 call_ add_top, [rbx + GLASS.body], rsi
 mov rax, rsi
 leave_
endproc
proc rounded_geometry
 local %$o
 begin
 com [comp5], ICompositor5.create_rounded_rectangle_geometry, &%$o
 sure
 mov rax, [%$o]
 leave_
endproc
; An outline of the glass at rbx on geometry rcx, xmm1 thick → rax
proc outline
 local %$o
 local %$w
 begin
 movss [%$w], xmm1
 q_ rax, rcx, IID_ICompositionGeometry
 com [comp5], ICompositor5.create_sprite_shape_with_geometry, rax, &%$o
 sure
 movss xmm1, [%$w]
 com [%$o], ICompositionSpriteShape.set_stroke_thickness
 sure
 mov rax, [%$o]
 leave_
endproc
; A shape visual → rax
proc shape_visual
 local %$o
 begin
 com [comp5], ICompositor5.create_shape_visual, &%$o
 sure
 mov rax, [%$o]
 leave_
endproc
; Puts shape rdx into shape visual rcx
proc add_shape
 local %$l
 begin
 mov rbx, rdx
 q_ rax, rcx, IID_IShapeVisual
 com rax, IShapeVisual.shapes, &%$l
 sure
 q_ rsi, [%$l], IID_IVector_CompositionShape
 q_ rax, rbx, IID_ICompositionShape
 com rsi, 13 * 8, rax
 sure
 leave_
endproc

; Makes GLASS rcx on an overlay xmm1 by xmm2 pixels large, in container r8.
proc glass_new
 local %$w
 local %$h
 local %$o
 begin
 mov rbx, rcx
 mov r15, r8
 movss [%$w], xmm1
 movss [%$h], xmm2
 com [compositor], ICompositor.create_property_set, &%$o
 sure
 mov rax, [%$o]
 mov [rbx + GLASS.props], rax
 lea rsi, [.names]
.name:
 cmp word [rsi], 0
 je .named
 movss xmm2, [rsi + 8]
 call_ number, [rbx + GLASS.props], rsi
 add rsi, 12
 jmp .name
.named:
 lw rdx, "reach"
 movss xmm2, [reach]
 call_ number, [rbx + GLASS.props]
 lw rdx, "drop"
 mf xmm2, [reach], mul, 0.18
 roundss xmm2, xmm2, 0
 call_ number, [rbx + GLASS.props]

 call container
 mov [rbx + GLASS.root], rax
 call sprite
 mov [rbx + GLASS.shadow], rax
 call container
 mov [rbx + GLASS.body], rax
 movss xmm1, [%$w]
 movss xmm2, [%$h]
 call_ size_to, rax
 ; the shape all of it is cut to
 call rounded_geometry
 mov rdi, rax
 follow rdi, "Offset", "Vector2(g.px - g.w * g.ax, g.py - g.h * g.ay)"
 follow rdi, "Size", "Vector2(g.w, g.h)"
 follow rdi, "CornerRadius", "Vector2(Min(g.r, g.h / 2), Min(g.r, g.h / 2))"
 q_ rax, rdi, IID_ICompositionGeometry
 com [comp6], ICompositor6.create_geometric_clip_with_geometry, rax, &%$o
 sure
 q_ rsi, [%$o], IID_ICompositionClip
 q_ rax, [rbx + GLASS.body], IID_IVisual
 com rax, IVisual.set_clip, rsi
 sure
 call pane
 mov [rbx + GLASS.backdrop], rax
 call pane
 mov [rbx + GLASS.tint], rax
 call pane
 mov [rbx + GLASS.sheen], rax
 call pane
 mov [rbx + GLASS.beam], rax
 call container
 mov [rbx + GLASS.content], rax
 call_ add_top, [rbx + GLASS.body], rax

%macro line_ 5              ; place, inside, thick, twice inside, visual
 call rounded_geometry
 mov rdi, rax
 follow rdi, "Offset", %2
 follow rdi, "Size", %4
 follow rdi, "CornerRadius", %5
 lf xmm1, %3
 call_ outline, rdi
 mov [rbx + GLASS.%1], rax
%endmacro
 line_ bevel, "Vector2(g.px - g.w * g.ax + 2.25, g.py - g.h * g.ay + 2.25)", 2.5, "Vector2(Max(g.w - 4.5, 0), Max(g.h - 4.5, 0))", "Vector2(Max(Min(g.r, g.h / 2) - 2.25, 0), Max(Min(g.r, g.h / 2) - 2.25, 0))"
 line_ edge, "Vector2(g.px - g.w * g.ax + 0.5, g.py - g.h * g.ay + 0.5)", 1.0, "Vector2(Max(g.w - 1, 0), Max(g.h - 1, 0))", "Vector2(Max(Min(g.r, g.h / 2) - 0.5, 0), Max(Min(g.r, g.h / 2) - 0.5, 0))"
 line_ lit, "Vector2(g.px - g.w * g.ax + 0.75, g.py - g.h * g.ay + 0.75)", 1.5, "Vector2(Max(g.w - 1.5, 0), Max(g.h - 1.5, 0))", "Vector2(Max(Min(g.r, g.h / 2) - 0.75, 0), Max(Min(g.r, g.h / 2) - 0.75, 0))"
 call shape_visual
 mov [rbx + GLASS.rim], rax
 movss xmm1, [%$w]
 movss xmm2, [%$h]
 call_ size_to, rax
 call_ add_shape, [rbx + GLASS.rim], [rbx + GLASS.bevel]
 call_ add_shape, [rbx + GLASS.rim], [rbx + GLASS.edge]
 call shape_visual
 mov [rbx + GLASS.halo], rax
 movss xmm1, [%$w]
 movss xmm2, [%$h]
 call_ size_to, rax
 call_ add_shape, [rbx + GLASS.halo], [rbx + GLASS.lit]
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [rbx + GLASS.halo], _, _, 0
 lw rdx, "Opacity"
 xorps xmm2, xmm2
 call_ fade_to, [rbx + GLASS.beam], _, _, 0

 call_ add_top, [rbx + GLASS.root], [rbx + GLASS.shadow]
 call_ add_top, [rbx + GLASS.root], [rbx + GLASS.body]
 call_ add_top, [rbx + GLASS.root], [rbx + GLASS.rim]
 call_ add_top, [rbx + GLASS.root], [rbx + GLASS.halo]
 call_ show, [rbx + GLASS.root], 0
 call_ add_top, r15, [rbx + GLASS.root]
 leave_
[section .rdata]
align 4
; Four letters at most, and what it is at first. The point that stays while it grows is the middle
; of the lower edge.
%macro named 2
%%a: dw __utf16__(%1)
 times 8 - ($ - %%a) db 0
 dd %2
%endmacro
.names: 
 named "px", 0.0
 named "py", 0.0
 named "w", 0.0
 named "h", 0.0
 named "r", 0.0
 named "ax", 0.5
 named "ay", 1.0
 named "lx", 0.0
 named "ly", 0.0
 named "cw", 0.0
 named "ch", 0.0
 named "sw", 0.0
 dd 0
__?SECT?__
endproc

; Colour rcx as Windows wants it → eax: opacity, red, green, blue from the lowest byte on
proc ui_color
 begin
 movups xmm0, [rcx]
 shufps xmm0, xmm0, 0x93    ; opacity first
 xorps xmm1, xmm1
 maxps xmm0, xmm1
 lf xmm1, 1.0
 shufps xmm1, xmm1, 0
 minps xmm0, xmm1
 lf xmm1, 255.0
 shufps xmm1, xmm1, 0
 mulps xmm0, xmm1
 cvtps2dq xmm0, xmm0
 packssdw xmm0, xmm0
 packuswb xmm0, xmm0
 movd eax, xmm0
 leave_
endproc
; The colours in `grad` go into gradient brush rcx → rax: it as a brush
proc fill_stops
 local %$o
 local %$c, 16
 begin
 mov rbx, rcx
 q_ rax, rbx, IID_ICompositionGradientBrush
 com rax, ICompositionGradientBrush.color_stops, &%$o
 sure
 q_ rsi, [%$o], IID_IVector_CompositionColorGradientStop
 xor edi, edi
.next:
 imul eax, edi, 20
 lea rcx, [grad]
 lea r12, [rcx + rax]
 lea rcx, [r12 + 4]
 call ui_color
 movss xmm1, [r12]
 com [comp4], ICompositor4.create_color_gradient_stop_with_offset_and_color, _, rax, &%$o
 sure
 com rsi, 13 * 8, [%$o]
 sure
 call_ own, [%$o]
 inc edi
 cmp edi, [grad_n]
 jb .next
 q_ rax, rbx, IID_ICompositionBrush
 leave_
extern grad, grad_n
endproc
; The colours in `grad`, from the top to the bottom and rdx (0 or 1, as a number with a point) to
; the side by the time they get there → rax
proc along
 local %$o
 begin
 mov esi, edx
 com [comp4], ICompositor4.create_linear_gradient_brush, &%$o
 sure
 call_ own, [%$o]
 mov rbx, rax
 q_ rdi, rbx, IID_ICompositionLinearGradientBrush
 com rdi, ICompositionLinearGradientBrush.set_start_point, 0
 sure
 mov rdx, 0x3f800000 << 32
 or rdx, rsi
 com rdi, ICompositionLinearGradientBrush.set_end_point, rdx
 sure
 call_ fill_stops, rbx
 leave_
endproc
; Round light of colour rcx around where the pointer is, for the glass at rbx; formula rdx says how
; wide → rax
proc around
 local %$o
 local %$c
 local %$k
 begin
 mov [%$c], rcx
 mov rdi, rdx
 stops_
 lea rsi, [.steps]
.step:
 mov rcx, [%$c]
 mf xmm1, [rcx + 12], mul, [rsi + 4]
 movss xmm0, [rsi]
 call g_stop
 add rsi, 8
 lea rax, [.steps + 32]
 cmp rsi, rax
 jb .step
 q_ rax, [compositor], IID_ICompositorWithRadialGradient
 com rax, ICompositorWithRadialGradient.create_radial_gradient_brush, &%$o
 sure
 call_ own, [%$o]
 mov rsi, rax
 follow rsi, "EllipseCenter", "Vector2((g.lx + g.sw - g.px + g.w * g.ax) / Max(g.w, 1), (g.ly - g.py + g.h * g.ay) / Max(g.h, 1))"
 mov rcx, rdi
 mov rdx, [rbx + GLASS.props]
 call formula
 anim_ rsi, "EllipseRadius", rax
 call_ fill_stops, rsi
 leave_
[section .rdata]
align 4
.steps: dd 0.0, 1.0, 0.35, 0.62, 0.7, 0.18, 1.0, 0.0
__?SECT?__
endproc
; Brush rdx for sprite rcx
proc paint_with
 begin
 mov rbx, rdx
 q_ rax, rcx, IID_ISpriteVisual
 com rax, ISpriteVisual.set_brush, rbx
 sure
 leave_
endproc

; Gives glass rcx its colours.
proc glass_style
 local %$o
 local %$c, 16
 begin
 mov rbx, rcx
 cmp dword [glass_solid], 0
 je .live
 lea rcx, [c_solid]
 call ui_color
 com [compositor], ICompositor.create_color_brush_with_color, rax, &%$o
 sure
 q_ rax, [%$o], IID_ICompositionBrush
 call_ paint_with, [rbx + GLASS.backdrop], rax
 jmp .tint
.live:
 ; What is behind the window, blurred by the compositor. That washes colours out; put some life back.
 ; One such brush serves every glass; there is one for the dark look and one for the light.
 lea rsi, [live_brush]
 mov eax, [palette_dark]
 test eax, eax
 setnz al
 movzx eax, al
 lea rsi, [rsi + rax * 8]
 cmp qword [rsi], 0
 jne .made
 com [comp3], ICompositor3.create_host_backdrop_brush, &%$o
 sure
 call_ own, [%$o]
 call_ livelier, rax
 mov [rsi], rax
 call_ keep, rax
.made:
 call_ paint_with, [rbx + GLASS.backdrop], [rsi]
.tint:
 stops_
 stop_ 0.0, c_tint_top
 stop_ 1.0, c_tint_bottom
 call_ along, _, 0
 call_ paint_with, [rbx + GLASS.tint], rax
 call lit_face
 call_ along, _, 0x3f800000
 call_ paint_with, [rbx + GLASS.sheen], rax
 call lit_rim
 call_ along, _, 0x3f800000
 mov rsi, rax
 com [rbx + GLASS.edge], ICompositionSpriteShape.set_stroke_brush, rsi
 sure
 call lit_bevel
 call_ along, _, 0
 mov rsi, rax
 com [rbx + GLASS.bevel], ICompositionSpriteShape.set_stroke_brush, rsi
 sure
 lw rdx, "Vector2(g.reach * 5 / Max(g.w, 1), g.reach * 5 / Max(g.h, 1))"
 call_ around, &c_beam
 call_ paint_with, [rbx + GLASS.beam], rax
 lea rcx, [c_gleam]
 lf xmm1, 0.95
 call alpha
 mov rcx, rax
 lw rdx, "Vector2(g.reach * 3 / Max(g.w, 1), g.reach * 3 / Max(g.h, 1))"
 call around
 mov rsi, rax
 com [rbx + GLASS.lit], ICompositionSpriteShape.set_stroke_brush, rsi
 sure
 call_ paint_with, [rbx + GLASS.shadow], [shadow_brush]
 follow [rbx + GLASS.shadow], "Offset", "Vector3(g.px - g.w * g.ax - g.reach, g.py - g.h * g.ay - g.reach + g.drop, 0)"
 follow [rbx + GLASS.shadow], "Size", "Vector2(g.w + g.reach * 2, g.h + g.reach * 2)"
 leave_
endproc

; Glass rcx heads for the rectangle rdx in pixels, corners xmm2, on spring r9; 0 jumps there.
; The children of visual rcx, without rdx for now → rax
proc without
 local %$o
 begin
 mov rbx, rdx
 q_ rax, rcx, IID_IContainerVisual
 com rax, IContainerVisual.children, &%$o
 sure
 call_ own, [%$o]
 mov rsi, rax
 q_ rax, rbx, IID_IVisual
 com rsi, IVisualCollection.remove, rax
 sure
 mov rax, rsi
 leave_
endproc
; Child rdx of rcx comes to lie on top of all others.
proc to_top
 begin
 mov rbx, rdx
 call without
 mov rsi, rax
 q_ rax, rbx, IID_IVisual
 com rsi, IVisualCollection.insert_at_top, rax
 sure
 leave_
endproc
; Child rdx of rcx comes to lie right above r8.
proc to_above
 begin
 mov rbx, rdx
 mov rdi, r8
 call without
 mov rsi, rax
 q_ rdi, rdi, IID_IVisual
 q_ rax, rbx, IID_IVisual
 com rsi, IVisualCollection.insert_above, rax, rdi
 sure
 leave_
endproc
; Visual rcx grows around xmm1, xmm2.
proc turn_about
 local %$v, 16
 begin
 movss [%$v], xmm1
 movss [%$v + 4], xmm2
 mov dword [%$v + 8], 0
 q_ rax, rcx, IID_IVisual
 com rax, IVisual.set_center_point, &%$v
 sure
 leave_
endproc
; Like glass_move, but its middle is there at once: it hangs on the pointer.
proc glass_carry
 local %$round
 begin
 mov rbx, rcx
 mov rsi, rdx
 movss [%$round], xmm2
 mf xmm3, [rdx + 8], mul, 0.5, add, [rdx]
 comiss xmm3, [rbx + GLASS.values + ANIM.goal]
 je .there
 lw rdx, "px"
 call_ go_to, [rbx + GLASS.props], _, &rbx + GLASS.values, 0
.there:
 movss xmm2, [%$round]
 call_ glass_move, rbx, rsi, _, &sp_follow
 leave_
extern sp_follow
endproc
proc glass_move
 local %$t, 24
 begin
 mov rbx, rcx
 mov r12, r9
 mf [%$t], [rdx + 8], mul, 0.5, add, [rdx]
 mf [%$t + 4], [rdx + 4], add, [rdx + 12]
 mov rax, [rdx + 8]
 mov [%$t + 8], rax
 movss [%$t + 16], xmm2
 xor esi, esi
 lea rdi, [glass_new.names]
 lea r13, [rbx + GLASS.values]
.next:
 movss xmm3, [%$t + rsi * 4]
 comiss xmm3, [r13 + ANIM.goal]
 jne .go
 test r12, r12
 jnz .same
.go:
 call_ go_to, [rbx + GLASS.props], rdi, r13, r12
.same:
 add rdi, 12
 add r13, ANIM_size
 inc esi
 cmp esi, 5
 jb .next
 leave_
endproc

; Light under the pointer: glass rcx, at xmm1, xmm2
proc glass_light
 local %$y
 begin
 mov rbx, rcx
 movss [%$y], xmm2
 lw rdx, "lx"
 movaps xmm2, xmm1
 call_ number, [rbx + GLASS.props]
 lw rdx, "ly"
 movss xmm2, [%$y]
 call_ number, [rbx + GLASS.props]
 leave_
endproc
; Glass rcx lights up (edx 1) or goes dark again
proc glass_shine
 local %$to
 begin
 mov rbx, rcx
 mov esi, edx
 cmp [rbx + GLASS.bright], esi
 je .out
 mov [rbx + GLASS.bright], esi
 cvtsi2ss xmm0, esi
 movss [%$to], xmm0
 test esi, esi
 jz .fade
 lw rdx, "sw"
 xorps xmm2, xmm2
 call_ fade_to, [rbx + GLASS.props], _, _, 0
.fade:
 lw rdx, "Opacity"
 movss xmm2, [%$to]
 call_ fade_to, [rbx + GLASS.beam], _, _, 280
 lw rdx, "Opacity"
 movss xmm2, [%$to]
 call_ fade_to, [rbx + GLASS.halo], _, _, 280
.out:
 leave_
endproc

; Zooming and turning of visual rcx go around xmm1, xmm2.
proc center_at
 local %$v, 16
 begin
 movss [%$v], xmm1
 movss [%$v + 4], xmm2
 mov dword [%$v + 8], 0
 q_ rax, rcx, IID_IVisual
 com rax, IVisual.set_center_point, &%$v
 sure
 leave_
endproc
; Number rdx of rcx goes through the pairs (when, value) at r8, r9d milliseconds in all; the time -1 ends them.
proc keys_to
 local %$a
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov rdi, r8
 mov r13d, r9d
 com [compositor], ICompositor.create_scalar_key_frame_animation, &%$a
 sure
 call_ own, [%$a]
 q_ r12, rax, IID_IScalarKeyFrameAnimation
.next:
 movss xmm1, [rdi]
 xorps xmm0, xmm0
 comiss xmm0, xmm1
 ja .set
 movss xmm2, [rdi + 4]
 com r12, IScalarKeyFrameAnimation.insert_key_frame
 sure
 add rdi, 8
 jmp .next
.set:
 q_ rax, r12, IID_IKeyFrameAnimation
 imul rdx, r13, 10000
 com rax, IKeyFrameAnimation.set_duration, rdx
 sure
 call_ animate, rbx, rsi, r12
 leave_
endproc
; A gleam passes over glass rcx that has just opened, once.
proc glass_sweep
 local %$k, 64
 begin
 mov rbx, rcx
 cmp dword [glass_calm], 0
 jne .out
 cmp dword [rbx + GLASS.bright], 0
 jne .out
 movss xmm1, [rbx + GLASS.values + ANIM.goal]
 mf xmm2, [rbx + GLASS.values + ANIM_size * 3 + ANIM.goal], mul, -0.88, add, [rbx + GLASS.values + ANIM_size + ANIM.goal]
 call_ glass_light, rbx
 mf xmm0, [rbx + GLASS.values + ANIM_size * 2 + ANIM.goal], mul, 0.75
 ; Slow at both ends
 lea rsi, [.way]
 lea rdi, [%$k]
 mov ecx, 7
.point:
 mov eax, [rsi]
 mov [rdi], eax
 movss xmm1, [rsi + 4]
 mulss xmm1, xmm0
 movss [rdi + 4], xmm1
 add rsi, 8
 add rdi, 8
 dec ecx
 jnz .point
 mov dword [rdi], __float32__(-1.0)
 lw rdx, "sw"
 call_ keys_to, [rbx + GLASS.props], _, &%$k, 950
 lw rdx, "Opacity"
 call_ keys_to, [rbx + GLASS.beam], _, &.light, 950
 lw rdx, "Opacity"
 call_ keys_to, [rbx + GLASS.halo], _, &.light, 950
.out:
 leave_
[section .rdata]
align 4
.way: dd 0.0, -1.0, 0.15, -0.88, 0.35, -0.3, 0.55, 0.35, 0.75, 0.8, 0.98, 1.0, 1.0, 0.0
.light: dd 0.0, 0.0, 0.3, 0.9, 0.94, 0.0, 1.0, 0.0, -1.0
__?SECT?__
endproc

; --- the effect ---

; Brush rcx with more colour → rax. The effect factory of the compositor only needs to be told which
; Direct2D effect it is and what its properties are, by an object with three faces.
proc livelier
 local %$o
 local %$name_
 begin
 mov r12, rcx
 lw rcx, "Windows.UI.Composition.CompositionEffectSourceParameter"
 call hs
 inv RoGetActivationFactory, rax, &IID_ICompositionEffectSourceParameterFactory, &%$o
 sure
 call_ own, [%$o]
 mov rbx, rax
 lw rcx, "behind"
 call hs
 mov [%$name_], rax
 com rbx, ICompositionEffectSourceParameterFactory.create, rax, &%$o
 sure
 q_ rax, [%$o], IID_IGraphicsEffectSource
 mov [effect.source], rax
 call_ keep, rax
 lf xmm0, 1.55
 cmp dword [palette_dark], 0
 jne .dark
 lf xmm0, 1.35
.dark:
 call boxed
 q_ rax, rax, IID_IPropertyValue
 mov [effect.amount], rax
 call_ keep, rax
 lea rax, [effect.calls]
 mov [effect], rax
 lea rax, [effect.plain]
 mov [effect + 8], rax
 lea rax, [effect.graph]
 mov [effect + 16], rax
 com [compositor], ICompositor.create_effect_factory, &effect, &%$o
 sure
 q_ rax, [%$o], IID_ICompositionEffectFactory
 com rax, ICompositionEffectFactory.create_brush, &%$o
 sure
 call_ own, [%$o]
 mov rbx, rax
 q_ rsi, r12, IID_ICompositionBrush
 com rbx, ICompositionEffectBrush.set_source_parameter, [%$name_], rsi
 sure
 q_ rax, rbx, IID_ICompositionBrush
 leave_
endproc

section .bss
alignb 8
effect: resq 3
.source: resq 1
.amount: resq 1
section .rdata
align 8
effect.calls: dq e_query, e_one, e_one, e_no, e_no, e_no, e_name, e_no
effect.plain: dq e_query, e_one, e_one, e_no, e_no, e_no
effect.graph: dq e_query, e_one, e_one, e_id, e_no, e_count, e_property, e_source, e_count
section .text
; There is one object, and it is always there, so nobody needs to count.
e_one:
 mov eax, 1
 ret
e_no:
 mov eax, 0x80004001
 ret
e_name:
 mov qword [rdx], 0
 xor eax, eax
 ret
e_count:
 mov dword [rdx], 1
 xor eax, eax
 ret
e_id:
 movups xmm0, [CLSID_D2D1Saturation]
 movups [rdx], xmm0
 xor eax, eax
 ret
; this, number, place
proc e_property
 begin
 mov rbx, [effect.amount]
 mov [r8], rbx
 call_ keep, rbx
 xor eax, eax
 leave_
endproc
proc e_source
 begin
 mov rbx, [effect.source]
 mov [r8], rbx
 call_ keep, rbx
 xor eax, eax
 leave_
endproc
%macro face 2
 movups xmm1, [%1]
 pcmpeqb xmm1, xmm0
 pmovmskb eax, xmm1
 cmp eax, 0xffff
 lea rax, [effect + %2]
 je .yes
%endmacro
e_query:
 movups xmm0, [rdx]
 face IID_IGraphicsEffect, 0
 face IID_IUnknown_, 0
 face IID_IInspectable_, 0
 face IID_IGraphicsEffectSource, 8
 face IID_IGraphicsEffectD2D1Interop, 16
 mov qword [r8], 0
 mov eax, 0x80004002
 ret
.yes:
 mov [r8], rax
 xor eax, eax
 ret
section .rdata
align 16
IID_IUnknown_: dd 0
 dw 0, 0
 db 0xC0, 0, 0, 0, 0, 0, 0, 0x46
IID_IInspectable_: dd 0xAF86E2E0
 dw 0xB12D, 0x4C6A
 db 0x9C, 0x5A, 0xD7, 0xAA, 0x65, 0x10, 0x1E, 0x90
