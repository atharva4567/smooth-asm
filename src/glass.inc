; A number on a spring, a painted layer, a piece of glass.
%ifndef GLASS_INC
%define GLASS_INC
struc ANIM
.spring: resq 1             ; the place of two numbers: angular frequency and damping; 0 at rest
.start: resq 1              ; seconds, a double
.x: resd 1
.v: resd 1
.goal: resd 1
 resd 1
endstruc

struc LAYER
.visual: resq 1             ; an ISpriteVisual
.brush: resq 1
.surface: resq 1
.w: resd 1
.h: resd 1
endstruc
struc GLASS
.props: resq 1
.root: resq 1
.body: resq 1               ; clipped to the shape
.backdrop: resq 1
.tint: resq 1
.sheen: resq 1
.beam: resq 1
.content: resq 1            ; its origin is the origin of the overlay
.shadow: resq 1
.rim: resq 1
.halo: resq 1
.bevel: resq 1
.edge: resq 1
.lit: resq 1
.values: resb ANIM_size * 5 ; the middle of the lower edge, width, height, corners
.shown: resd 1
.bright: resd 1
endstruc
%ifndef MOTION_OWN
extern sp_panel, sp_retreat, sp_follow, sp_scroll, sp_feedback
%endif
; anim_ object, "property", animation
%macro anim_ 3
 set_ r8, %3
 set_ rcx, %1
 lw rdx, %2
 call animate
%endmacro
; follow object, "property", "formula" about the glass at rbx
%macro follow 3
 lw rcx, %3
 mov rdx, [rbx + GLASS.props]
 call formula
 anim_ %1, %2, rax
%endmacro
%ifndef GLASS_OWN
extern animate, formula
%endif
%endif
