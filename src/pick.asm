; Picking a colour from the screen: a small sign beside the pointer says which one is under it, a click copies it, Esc and
; the right button give up.
;
; Two threads of their own, as nothing here may wait for anything else: every movement of the mouse waits for the first, so
; that one only writes down where the pointer is; reading a pixel can take a whole frame, and the second does that. The
; window's thread only paints the sign, from a timer that brings its own procedure.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
extern p_area, p_fill, ui_glass, p_sub, p_leave, measure, offscreen, rgb, wcopy, to_clipboard

IDLE equ 0
LOOKING equ 1
TAKEN equ 2                 ; a click
DROPPED equ 3               ; given up
SAID equ 4                  ; the sign says that it was copied
TIMER equ 0x5049
AROUND equ 26               ; room for the shadow of the sign

section .bss
alignb 8
pick_at: resq 1             ; where the pointer is: x below, y above
pick_seen: resd 1           ; the colour there, 0xRRGGBB, -1 when nobody has looked yet
pick_state: resd 1
pick_read: resd 1           ; the pixel of the click has been read
pick_shown: resd 1          ; the colour the sign says, -1 for none
pick_w: resq 1              ; the sign
pick_wide: resd 1           ; in units
pick_high: resd 1
pick_px: resd 2             ; in pixels
pick_text: resw 32

section .text
; Follows the pointer until a click.
proc quick_pick
 begin
 cmp dword [pick_state], IDLE
 jne .out
 mov dword [pick_state], LOOKING
 mov dword [pick_seen], -1
 mov dword [pick_shown], -1
 mov dword [pick_read], 0
 inv GetCursorPos, &pick_at
 ; Without a pool, for they come and go.
 inv CreateThread, 0, 0, &pick_hooks, 0, 0, 0
 inv CloseHandle, rax
 inv CreateThread, 0, 0, &pick_watch, 0, 0, 0
 inv CloseHandle, rax
 inv SetTimer, [input_w], TIMER, 15, &pick_tick
.out:
 leave_
endproc

; State ecx is how it ends → rax: 1, so that nobody else gets the click
proc pick_finish
 begin
 mov [pick_state], ecx
 inv PostQuitMessage, 0
 mov eax, 1
 leave_
endproc
proc pick_mouse
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov rdi, r8
 test ecx, ecx
 jnz .next
 cmp dword [pick_state], LOOKING
 jne .next
 mov rax, [rdi]
 mov [pick_at], rax
 ; Both the press and the release are ours, so nothing under the pointer is clicked.
 mov eax, 1
 cmp esi, WM_LBUTTONDOWN
 je .out
 cmp esi, WM_RBUTTONDOWN
 je .out
 mov ecx, TAKEN
 cmp esi, WM_LBUTTONUP
 je .finish
 mov ecx, DROPPED
 cmp esi, WM_RBUTTONUP
 je .finish
.next:
 inv CallNextHookEx, 0, rbx, rsi, rdi
 jmp .out
.finish:
 call pick_finish
.out:
 leave_
endproc
proc pick_keys
 begin
 test ecx, ecx
 jnz .next
 cmp dword [r8], 0x1B       ; Esc
 jne .next
 mov ecx, DROPPED
 call pick_finish
 jmp .out
.next:
 mov r9, r8
 mov r8, rdx
 mov rdx, rcx
 inv CallNextHookEx, 0, rdx, r8, r9
.out:
 leave_
endproc
proc pick_hooks
 local %$m, MSG_size
 begin
 inv GetModuleHandleW, 0
 mov rdi, rax
 inv SetWindowsHookExW, 14, &pick_mouse, rdi, 0
 mov rbx, rax
 inv SetWindowsHookExW, 13, &pick_keys, rdi, 0
 mov rsi, rax
 test rbx, rbx
 jz .broken
 test rsi, rsi
 jz .broken
.turn:
 inv GetMessageW, &%$m, 0, 0, 0
 cmp eax, 0
 jg .turn
 jmp .out
.broken:
 mov dword [pick_state], DROPPED
.out:
 inv UnhookWindowsHookEx, rbx
 inv UnhookWindowsHookEx, rsi
 xor eax, eax
 leave_
endproc

; Reads the pixel under the pointer, a resting one as well: what is below it may change.
proc pick_watch
 begin
.next:
 mov esi, [pick_state]
 cmp esi, DROPPED
 je .done
 mov rdi, [pick_at]
 inv GetDC, 0
 mov rbx, rax
 movsxd rdx, edi
 sar rdi, 32
 inv GetPixel, rbx, rdx, rdi
 mov edi, eax
 inv ReleaseDC, 0, rbx
 cmp edi, -1                ; between two screens
 je .keep
 bswap edi                  ; 00BBGGRR → RRGGBB00
 shr edi, 8
 mov [pick_seen], edi
.keep:
 cmp esi, TAKEN
 je .done
 inv Sleep, 12
 jmp .next
.done:
 mov dword [pick_read], 1
 xor eax, eax
 leave_
endproc

; --- the sign, on the thread of the window ---

; The timer: rcx: the window, r8: the timer
proc pick_tick
 begin
 cmp dword [pick_state], SAID
 je .away
 cmp dword [pick_read], 0
 jne .end
 mov eax, [pick_seen]
 cmp eax, -1
 je .out
 cmp eax, [pick_shown]
 je .move
 mov [pick_shown], eax
 call pick_name
 call pick_paint
.move:
 call pick_place
 jmp .out
.end:
 cmp dword [pick_state], TAKEN
 jne .away
 mov eax, [pick_seen]
 cmp eax, -1
 je .away
 mov [pick_shown], eax
 call pick_name
 call_ to_clipboard, &pick_text
 lw rdx, " copied"
 call_ wcopy, &pick_text + 14
 call pick_paint
 call pick_place
 mov dword [pick_state], SAID
 inv SetTimer, [input_w], TIMER, 1200, &pick_tick
 jmp .out
.away:
 inv KillTimer, [input_w], TIMER
 mov rcx, [pick_w]
 mov qword [pick_w], 0
 test rcx, rcx
 jz .gone
 inv DestroyWindow, rcx
.gone:
 mov dword [pick_state], IDLE
.out:
 leave_
endproc
; `#7aa2f7` → `pick_text`
proc pick_name
 begin
 lea rcx, [pick_text]
 mov word [rcx], '#'
 mov eax, [pick_shown]
 mov edx, 6
.digit:
 mov r8d, eax
 and r8d, 15
 lea r9d, [r8 + '0']
 cmp r8d, 10
 jb .put
 lea r9d, [r8 + 'a' - 10]
.put:
 mov [rcx + rdx * 2], r9w
 shr eax, 4
 dec edx
 jnz .digit
 mov word [rcx + 14], 0
 leave_
endproc
; Pixels in a unit where the pointer is → xmm0
proc pick_scale
 local %$x
 local %$y
 begin
 mov dword [%$x], 96
 inv MonitorFromPoint, [pick_at], 2
 inv GetDpiForMonitor, rax, 0, &%$x, &%$y
 cvtsi2ss xmm0, dword [%$x]
 mfop xmm0, div, 96.0
 leave_
endproc
; The sign with its shadow, in `p_area`
proc pick_draw
 local %$a, 16
 local %$c, 16
 begin
 rect_ %$a, 26.0, 26.0, [pick_wide], 30.0
 ; Nothing blurs what is behind it, so it lets less through than the other glass.
 lea rcx, [c_solid]
 extern alpha
 lf xmm1, 0.8
 call alpha
 lf xmm1, 11.0
 call_ p_fill, &%$a, _, rax
 lf xmm1, 11.0
 call_ ui_glass, &%$a
 cut left, %$a, 9.0, _
 cut left, %$a, 16.0, %$c
 middle %$c, 16.0, 16.0, %$c
 mov ecx, [pick_shown]
 call rgb
 lf xmm1, 5.0
 call_ p_fill, &%$c, _, rax
 inset_ %$a, 6.0, 0.0, %$a
 text_ &pick_text, &%$a, 1250, 400 | CENTER, &c_text
 leave_
endproc
; Makes the window if there is none, and gives it a new picture.
proc pick_paint
 local %$scale
 local %$bits
 local %$dc
 local %$bitmap
 local %$old
 local %$head, 48
 local %$c, WNDCLASSW_size
 begin
 call_ measure, &pick_text, 1250, 400
 roundss xmm0, xmm0, 2
 mfop xmm0, add, 44.0
 movss [pick_wide], xmm0
 call pick_scale
 movss [%$scale], xmm0
 mf xmm1, [pick_wide], add, 52.0
 mulss xmm1, xmm0
 cvttss2si esi, xmm1
 mfop xmm0, mul, 82.0
 cvttss2si edi, xmm0
 mov [pick_px], esi
 mov [pick_px + 4], edi
 cmp qword [pick_w], 0
 jne .there
 mov rcx, rdi
 mov rbx, rcx
 lea rdi, [%$c]
 xor eax, eax
 mov ecx, WNDCLASSW_size / 8
 rep stosq
 mov rdi, rbx
 mov rax, [__imp_DefWindowProcW]
extern __imp_DefWindowProcW
 mov [%$c + WNDCLASSW.lpfn_wnd_proc], rax
 lw r12, "SmoothAsmColour"
 mov [%$c + WNDCLASSW.lpsz_class_name], r12
 inv GetModuleHandleW, 0
 mov r13, rax
 mov [%$c + WNDCLASSW.h_instance], rax
 inv RegisterClassW, &%$c    ; the second time it is there already
 ; Above all, not in the way of clicks, never active
 inv CreateWindowExW, 0x080800A8, r12, r12, 0x80000000, 0, 0, rsi, rdi, 0, 0, r13, 0
 mov [pick_w], rax
.there:
 movss xmm2, [%$scale]
 call_ offscreen, rsi, rdi, _, &pick_draw
 test rax, rax
 jz .out
 mov r12, rax
 lea rcx, [%$head]
 xorps xmm0, xmm0
 movups [rcx], xmm0
 movups [rcx + 16], xmm0
 movups [rcx + 32], xmm0
 mov dword [%$head + BITMAPINFOHEADER.bi_size], BITMAPINFOHEADER_size
 mov [%$head + BITMAPINFOHEADER.bi_width], esi
 mov eax, edi
 neg eax                    ; from the top row down
 mov [%$head + BITMAPINFOHEADER.bi_height], eax
 mov dword [%$head + BITMAPINFOHEADER.bi_planes], 1 | 32 << 16
 inv CreateCompatibleDC, 0
 mov [%$dc], rax
 mov qword [%$bits], 0
 inv CreateDIBSection, rax, &%$head, 0, &%$bits, 0, 0
 mov [%$bitmap], rax
 test rax, rax
 jz .free
 mov ecx, esi
 imul ecx, edi
 mov rsi, r12
 mov rdi, [%$bits]
 rep movsd
 inv SelectObject, [%$dc], [%$bitmap]
 mov [%$old], rax
 mov qword [%$bits], 0      ; where in it to begin
 mov dword [%$scale], 0x01FF0000        ; with the opacity of each pixel
 inv UpdateLayeredWindow, [pick_w], 0, 0, &pick_px, [%$dc], &%$bits, 0, &%$scale, 2
 inv SelectObject, [%$dc], [%$old]
 inv DeleteObject, [%$bitmap]
.free:
 inv DeleteDC, [%$dc]
.out:
 leave_
endproc
; Puts it beside the pointer, far enough for its shadow not to change the colour that is being picked.
proc pick_place
 local %$scale
 local %$i, 40
 begin
 call pick_scale
 movss [%$scale], xmm0
 inv MonitorFromPoint, [pick_at], 2
 mov rbx, rax
 mov dword [%$i], MONITORINFO_size
 inv GetMonitorInfoW, rbx, &%$i
 ; Its middle is 90 to the right, or to the left where there is no room, and 20 below.
 cvtsi2ss xmm3, dword [pick_at]
 mf xmm1, [%$scale], mul, 90.0
 mf xmm2, [%$scale], mul, 180.0
 addss xmm2, xmm3
 cvtsi2ss xmm0, dword [%$i + MONITORINFO.rc_monitor + RECT.right]
 comiss xmm2, xmm0
 jbe .right
 xorps xmm0, xmm0
 subss xmm0, xmm1
 movaps xmm1, xmm0
.right:
 addss xmm3, xmm1
 cvtsi2ss xmm0, dword [pick_px]
 mfop xmm0, mul, 0.5
 subss xmm3, xmm0
 cvtss2si esi, xmm3
 cvtsi2ss xmm3, dword [pick_at + 4]
 mf xmm0, [%$scale], mul, 20.0
 addss xmm3, xmm0
 cvtsi2ss xmm0, dword [pick_px + 4]
 mfop xmm0, mul, 0.5
 subss xmm3, xmm0
 cvtss2si edi, xmm3
 movsxd rsi, esi
 movsxd rdi, edi
 inv SetWindowPos, [pick_w], -1, rsi, rdi, 0, 0, 0x51    ; same size, not active, shown
 leave_
endproc
