; Live pictures of other windows, drawn by the window manager.
;
; They do not hang on the tree of our glass, because the two kinds of visuals cannot be mixed: Windows.UI.Composition does not
; take a visual of DirectComposition. Instead `show_w` gets a second tree, which lies on top of the first one. So nothing of
; ours can cover a picture and no glass clips or moves it: show them when the panel has come to rest, and clear them before it
; goes.
%include "macros.inc"
%include "float.inc"
%include "model.inc"
%include "keys.inc"
extern own, query, release, show_w

struc PIC
.source: resq 1             ; HWND
.id: resq 1
.page: resq 1               ; IDCompositionVisual2, only with rounded corners; otherwise 0
.at: resd 4                 ; the place it was given, in pixels
.fills: resd 4              ; the part of it that it fills
.k: resd 1
.pad: resd 1
endstruc
PROPS equ 45                ; DWM_THUMBNAIL_PROPERTIES has no gaps: opacity at 36, visible at 37

section .bss
alignb 8
dev: resq 1                 ; IDCompositionDesktopDevice, made when it is first needed
host: resq 1
target: resq 1
shared: resq 1              ; what makes a picture that is a visual
shown: resb PIC_size * MOST_OPEN
old: resb PIC_size * MOST_OPEN
shown_n: resd 1
round: resd 1               ; corners, in pixels
tried: resd 1
section .text

; Where visual rcx is in the window → xmm0, xmm1, in pixels. As told by whoever put it and what is around it there; movement
; that is under way does not count.
proc thumbs_origin
 local %$v, 16
 local %$x
 local %$y
 local %$o
 begin
 mov dword [%$x], 0
 mov dword [%$y], 0
.up:
 call_ query, rcx, &IID_IVisual
 test rax, rax
 jz .out
 mov rbx, rax
 com rbx, IVisual.offset, &%$v
 failed .out
 mf [%$x], [%$x], add, [%$v]
 mf [%$y], [%$y], add, [%$v + 4]
 mov qword [%$o], 0
 com rbx, IVisual.parent, &%$o
 failed .out
 cmp qword [%$o], 0
 je .out
 call_ own, [%$o]
 mov rcx, rax
 jmp .up
.out:
 movss xmm0, [%$x]
 movss xmm1, [%$y]
 leave_
endproc

; The tree on top of the glass, when there is none yet. Without it the pictures still work, only their corners are square.
proc thumbs_grow
 local %$o
 begin
 cmp dword [tried], 0
 jne .out
 mov dword [tried], 1
 ; Not in the documentation, but what the window switcher of Windows is made of
 lw rcx, "dwmapi.dll"
 inv GetModuleHandleW, rcx
 inv GetProcAddress, rax, 147
 mov [shared], rax
 test rax, rax
 jz .out
 lw rcx, "dcomp.dll"
 inv LoadLibraryExW, rcx, 0, 0x800
 test rax, rax
 jz .out
 inv GetProcAddress, rax, &.make
 test rax, rax
 jz .out
 mov qword [%$o], 0
 call_ rax, 0, &IID_IDCompositionDesktopDevice, &%$o
 failed .out
 mov rbx, [%$o]
 com rbx, IDCompositionDesktopDevice.create_target_for_hwnd, [show_w], 1, &target
 failed .no
 com rbx, IDCompositionDesktopDevice.create_visual, &host
 failed .no
 com [target], IDCompositionTarget.set_root, [host]
 failed .no
 mov [dev], rbx             ; all three stay for as long as the window
 jmp .out
.no:
 call_ release, rbx
.out:
 leave_
[section .rdata]
.make: db "DCompositionCreateDevice2", 0
__?SECT?__
endproc

; Puts PIC rcx where it belongs.
proc thumbs_place
 local %$m, 24
 local %$p, 48
 begin
 mov rbx, rcx
 cmp qword [rbx + PIC.page], 0
 je .flat
 call_ thumbs_matrix, rbx, &%$m
 com [rbx + PIC.page], IDCompositionVisual2.set_transform2, &%$m
 jmp .out
.flat:
 lea rdi, [%$p]
 xor eax, eax
 mov ecx, 6
 rep stosq
 mov dword [%$p], DWM_TNP_VISIBLE | DWM_TNP_RECTDESTINATION
 movups xmm0, [rbx + PIC.fills]
 movaps xmm1, xmm0
 movlhps xmm1, xmm1         ; left top left top
 xorps xmm2, xmm2
 movhlps xmm0, xmm0
 movlhps xmm2, xmm0         ; 0 0 width height
 addps xmm1, xmm2
 cvtps2dq xmm1, xmm1
 movups [%$p + 4], xmm1
 mov dword [%$p + 37], 1
 inv DwmUpdateThumbnailProperties, [rbx + PIC.id], &%$p
.out:
 leave_
endproc
; How PIC rcx is made smaller and moved → six numbers at rdx
proc thumbs_matrix
 begin
 mov eax, [rcx + PIC.k]
 mov [rdx], eax
 mov dword [rdx + 4], 0
 mov dword [rdx + 8], 0
 mov [rdx + 12], eax
 mov rax, [rcx + PIC.fills]
 mov [rdx + 16], rax
 leave_
endproc

; Makes the picture of window rdx for PIC rcx, whose place is known → eax: 1 when it worked
proc thumbs_add
 local %$src                ; its size
 local %$w
 local %$h
 begin
 mov rbx, rcx
 mov [rbx + PIC.source], rdx
 mov qword [rbx + PIC.page], 0
 mov qword [rbx + PIC.id], 0
 inv DwmRegisterThumbnail, [show_w], rdx, &rbx + PIC.id
 failed .no
 mov qword [%$src], 0
 inv DwmQueryThumbnailSourceSize, [rbx + PIC.id], &%$src
 cmp dword [%$src], 0
 jle .drop
 cmp dword [%$src + 4], 0
 jle .drop
 ; All of it, in the middle, never larger than it is
 cvtsi2ss xmm1, dword [%$src]
 cvtsi2ss xmm2, dword [%$src + 4]
 movss xmm3, [rbx + PIC.at + 8]
 divss xmm3, xmm1
 movss xmm0, [rbx + PIC.at + 12]
 divss xmm0, xmm2
 minss xmm3, xmm0
 mfop xmm3, min, 1.0
 movss [rbx + PIC.k], xmm3
 mulss xmm1, xmm3
 mulss xmm2, xmm3
 roundss xmm1, xmm1, 0
 roundss xmm2, xmm2, 0
 movss [rbx + PIC.fills + 8], xmm1
 movss [rbx + PIC.fills + 12], xmm2
 mf xmm0, [rbx + PIC.at + 8], sub, xmm1, mul, 0.5, add, [rbx + PIC.at]
 roundss xmm0, xmm0, 0
 movss [rbx + PIC.fills], xmm0
 mf xmm0, [rbx + PIC.at + 12], sub, xmm2, mul, 0.5, add, [rbx + PIC.at + 4]
 roundss xmm0, xmm0, 0
 movss [rbx + PIC.fills + 4], xmm0
 call thumbs_grow
 cmp qword [dev], 0
 je .flat
 mov rsi, [rbx + PIC.id]
 call_ thumbs_round, rbx, [%$src]
 test eax, eax
 jz .flat
 inv DwmUnregisterThumbnail, rsi
 jmp .yes
.flat:
 call_ thumbs_place, rbx
.yes:
 mov eax, 1
 jmp .out
.drop:
 inv DwmUnregisterThumbnail, [rbx + PIC.id]
.no:
 xor eax, eax
.out:
 leave_
endproc
; The same picture as a visual with round corners: PIC rcx, whose window is as large as rdx says → eax: 1 when it worked,
; and then the PIC has it.
proc thumbs_round
 local %$p, 48
 local %$raw
 local %$id
 local %$page
 local %$clip
 local %$m, 24
 local %$src
 local %$q
 begin
 mov rbx, rcx
 mov [%$src], rdx
 lea rdi, [%$p]
 xor eax, eax
 mov ecx, 6
 rep stosq
 mov [%$page], rax
 mov [%$raw], rax
 mov [%$id], rax
 ; The last one: in three dimensions
 mov dword [%$p], DWM_TNP_VISIBLE | DWM_TNP_RECTDESTINATION | DWM_TNP_RECTSOURCE | DWM_TNP_OPACITY | 0x4000000
 mov [%$p + 12], rdx
 mov [%$p + 28], rdx
 mov byte [%$p + 36], 255
 mov dword [%$p + 37], 1
 mov rax, [shared]
 call_ rax, [show_w], [rbx + PIC.source], 2, &%$p, [dev], &%$raw, &%$id
 failed .no
 call_ own, [%$raw]
 call_ query, rax, &IID_IDCompositionVisual2
 test rax, rax
 jz .undo
 mov rsi, rax
 com [dev], IDCompositionDesktopDevice.create_rectangle_clip, &%$clip
 failed .undo
 call_ own, [%$clip]
 mov rdi, rax
%macro side_ 1
 com rdi, IDCompositionRectangleClip.%1
 failed .undo
%endmacro
 xorps xmm1, xmm1
 side_ set_left2
 xorps xmm1, xmm1
 side_ set_top2
 cvtsi2ss xmm1, dword [%$src]
 side_ set_right2
 cvtsi2ss xmm1, dword [%$src + 4]
 side_ set_bottom2
 ; It is made smaller together with the picture.
 mf [%$q], [round], div, [rbx + PIC.k]
%macro corner_ 1
 movss xmm1, [%$q]
 side_ set_%1_radius_x2
 movss xmm1, [%$q]
 side_ set_%1_radius_y2
%endmacro
 corner_ top_left
 corner_ top_right
 corner_ bottom_left
 corner_ bottom_right
 com [dev], IDCompositionDesktopDevice.create_visual, &%$page
 failed .undo
 call_ thumbs_matrix, rbx, &%$m
 com [%$page], IDCompositionVisual2.set_transform2, &%$m
 failed .undo
 com [%$page], IDCompositionVisual2.set_clip, rdi
 failed .undo
 com [%$page], IDCompositionVisual2.add_visual, rsi, 0, 0
 failed .undo
 com [host], IDCompositionVisual2.add_visual, [%$page], 0, 0
 failed .undo
 mov rax, [%$id]
 mov [rbx + PIC.id], rax
 mov rax, [%$page]
 mov [rbx + PIC.page], rax
 mov eax, 1
 jmp .out
.undo:
 inv DwmUnregisterThumbnail, [%$id]
 call_ release, [%$page]
.no:
 xor eax, eax
.out:
 leave_
endproc
; Takes PIC rcx away.
proc thumbs_drop
 begin
 mov rbx, rcx
 inv DwmUnregisterThumbnail, [rbx + PIC.id]
 cmp qword [rbx + PIC.page], 0
 je .out
 com [host], IDCompositionVisual2.remove_visual, [rbx + PIC.page]
 call_ release, [rbx + PIC.page]
.out:
 leave_
endproc
proc thumbs_commit
 begin
 cmp qword [dev], 0
 je .out
 com [dev], IDCompositionDesktopDevice.commit
.out:
 leave_
endproc

; Shows exactly these windows, each whole inside its place. rcx: the container the page of the panel hangs in, rdx: THUMBs with
; places in units of that page, r8d: how many, xmm3: pixels in a unit. For the thread of the window.
proc thumbs_show
 local %$x
 local %$y
 local %$k
 local %$n
 local %$places, 16 * MOST_OPEN
 begin
 mov rsi, rdx
 mov r12d, r8d
 cmp r12d, MOST_OPEN
 jbe .fits
 mov r12d, MOST_OPEN
.fits:
 movss [%$k], xmm3
 mf [round], [%$k], mul, 9.0
 call thumbs_origin
 movss [%$x], xmm0
 movss [%$y], xmm1
 ; Their places in whole pixels: the edges are rounded, not the sizes. The same as before?
 xor edi, edi
 xor r13d, r13d
 cmp r12d, [shown_n]
 setne r13b
 lea r14, [%$places]
 lea r15, [shown]
.place:
 cmp edi, r12d
 jae .placed
%macro edges_ 2             ; which of the two directions, where the origin is
 mf xmm0, [rsi + THUMB.r + %1], mul, [%$k], add, [%2]
 roundss xmm0, xmm0, 0
 mf xmm3, [rsi + THUMB.r + %1], add, [rsi + THUMB.r + %1 + 8], mul, [%$k], add, [%2]
 roundss xmm3, xmm3, 0
 subss xmm3, xmm0
 movss [r14 + %1], xmm0
 movss [r14 + %1 + 8], xmm3
%endmacro
 edges_ 0, %$x
 edges_ 4, %$y
 cmp edi, [shown_n]
 jae .other
 mov rax, [rsi + THUMB.hwnd]
 cmp rax, [r15 + PIC.source]
 jne .other
 movups xmm0, [r14]
 movups xmm1, [r15 + PIC.at]
 pcmpeqd xmm0, xmm1
 movmskps eax, xmm0
 cmp eax, 15
 je .same
.other:
 mov r13d, 1
.same:
 inc edi
 add rsi, THUMB_size
 add r14, 16
 add r15, PIC_size
 jmp .place
.placed:
 test r13d, r13d
 jz .out
 imul eax, r12d, THUMB_size
 sub rsi, rax
 ; What was shown is looked through for those that stay.
 mov eax, [shown_n]
 mov [%$n], eax
 imul ecx, eax, PIC_size / 8
 mov rdx, rsi
 lea rsi, [shown]
 lea rdi, [old]
 rep movsq
 mov rsi, rdx
 mov dword [shown_n], 0
 lea r14, [%$places]
.next:
 dec r12d
 js .rest
 imul ebx, [shown_n], PIC_size
 lea rax, [shown]
 add rbx, rax
 mov rdx, [rsi + THUMB.hwnd]
 lea rdi, [old]
 mov ecx, [%$n]
.look:
 dec ecx
 js .new
 cmp [rdi + PIC.source], rdx
 jne .not_it
 ; Starting over makes it blink, so one that has only moved is moved. Rounding may have changed its size by one.
%macro near_ 1
 movss xmm0, [rdi + PIC.at + %1]
 subss xmm0, [r14 + %1]
 mulss xmm0, xmm0
 mfop xmm0, sub, 2.25
 xorps xmm1, xmm1
 comiss xmm0, xmm1
 jae .not_it
%endmacro
 near_ 8
 near_ 12
 jmp .stays
.not_it:
 add rdi, PIC_size
 jmp .look
.stays:
 mf [rdi + PIC.fills], [rdi + PIC.fills], add, [r14], sub, [rdi + PIC.at]
 mf [rdi + PIC.fills + 4], [rdi + PIC.fills + 4], add, [r14 + 4], sub, [rdi + PIC.at + 4]
 copy_ rdi + PIC.at, r14
 mov rdx, rsi
 mov rsi, rdi
 xchg rdi, rbx
 mov ecx, PIC_size / 8
 rep movsq
 mov rsi, rdx
 mov qword [rbx + PIC.source], 0 ; taken; no window has this number
 lea rcx, [rdi - PIC_size]
 call thumbs_place
 inc dword [shown_n]
 jmp .done
.new:
 copy_ rbx + PIC.at, r14
 call_ thumbs_add, rbx, rdx
 add [shown_n], eax
.done:
 add rsi, THUMB_size
 add r14, 16
 jmp .next
.rest:
 lea rbx, [old]
 mov esi, [%$n]
.drop:
 dec esi
 js .commit
 cmp qword [rbx + PIC.source], 0
 je .kept
 call_ thumbs_drop, rbx
.kept:
 add rbx, PIC_size
 jmp .drop
.commit:
 call thumbs_commit
.out:
 leave_
endproc
; Takes all of them away. Costs nothing when there are none.
proc thumbs_clear
 begin
 mov esi, [shown_n]
 test esi, esi
 jz .out
 lea rbx, [shown]
.next:
 call_ thumbs_drop, rbx
 add rbx, PIC_size
 dec esi
 jnz .next
 mov dword [shown_n], 0
 call thumbs_commit
.out:
 leave_
endproc
