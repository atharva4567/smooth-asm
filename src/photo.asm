; Pictures out of files, fetched on a thread of their own when somebody wants to see them; pictures
; cut to a shape; and the place where things wait until nobody can be looking at them any more.
%include "macros.inc"
%include "float.inc"
%include "model.inc"
%include "panel.inc"
%include "stash.inc"
extern alloc, free_, own, query, scratch, grow, release, pool_mark, pool_drain, wlen, from_hbitmap, icon, picture
extern dc, upload, p_sees, format, layout

ORDERS equ 256              ; a power of two
GRACE equ 60000             ; milliseconds something stays after it has left the lists

struc GRAVE
.what: resq 1
.when: resq 1
.kind: resq 1               ; 0 memory, 1 a picture
endstruc

section .bss
alignb 8
orders: resq ORDERS         ; PHOTOs; only the window puts some in, only the thread takes them out
order_in: resd 1
order_out: resd 1
photo_wake: resq 1
graves: resq 1
graves_n: resd 1
graves_room: resd 1
grave_lock: resq 1

section .text
; Starts the thread. May be called more than once, on the thread of the window.
proc photo_begin
 begin
 cmp qword [photo_wake], 0
 jne .out
 inv CreateEventW, 0, 0, 0, 0
 mov [photo_wake], rax
 call_ spawn, &photo_thread, 0
.out:
 leave_
endproc
proc photo_thread
 begin
.wait:
 inv WaitForSingleObject, [photo_wake], -1
.next:
 mov eax, [order_out]
 cmp eax, [order_in]
 je .wait
 and eax, ORDERS - 1
 lea rcx, [orders]
 mov rbx, [rcx + rax * 8]
 call_ photo_fill, rbx
 inc dword [order_out]
 mov ecx, [rbx + PHOTO.tell]
 call changed
 call_ pool_drain, 0
 jmp .next
 leave_
endproc

; Somebody wants to see PHOTO rcx → rax: its picture, or 0 while there is none. For the thread of the window.
proc photo_want
 begin
 mov rbx, rcx
 mov eax, [rbx + PHOTO.state]
 cmp eax, 2
 je .there
 test eax, eax
 jnz .none
 cmp qword [rbx + PHOTO.path], 0
 je .none
 cmp dword [demo_on], 0
 jne .now
 cmp qword [photo_wake], 0
 je .none
 mov eax, [order_in]
 mov ecx, eax
 sub ecx, [order_out]
 cmp ecx, ORDERS
 jae .none                  ; too many at once: asked again when it is painted the next time
 mov dword [rbx + PHOTO.state], 1
 and eax, ORDERS - 1
 lea rcx, [orders]
 mov [rcx + rax * 8], rbx
 inc dword [order_in]
 inv SetEvent, [photo_wake]
 jmp .none
.now:
 call_ photo_fill, rbx
 cmp dword [rbx + PHOTO.state], 2
 jne .none
.there:
 mov rax, [rbx + PHOTO.pic]
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; Fetches the picture of PHOTO rcx.
proc photo_fill
 begin
 mov rbx, rcx
 mov eax, [rbx + PHOTO.how]
 cmp eax, P_ICON
 je .icon
 cmp eax, P_SMALL
 je .small
 call_ photo_load, [rbx + PHOTO.path], rax
 test rax, rax
 jnz .there
.small:
 call_ photo_preview, [rbx + PHOTO.path]
 jmp .got
.icon:
 call_ icon, [rbx + PHOTO.path], 64
.got:
 test rax, rax
 jnz .there
 mov dword [rbx + PHOTO.state], 3
 jmp .out
.there:
 mov [rbx + PHOTO.pic], rax
 mov dword [rbx + PHOTO.state], 2
.out:
 leave_
endproc

; What the shell shows for file rcx: the picture itself, a page, a frame, or its icon → rax, or 0
proc photo_preview
 local %$i
 local %$h
 begin
 mov qword [%$i], 0
 inv SHCreateItemFromParsingName, rcx, 0, &IID_IShellItemImageFactory, &%$i
 failed .none
 call_ own, [%$i]
 mov rdx, 256 << 32 | 256
 com rax, IShellItemImageFactory.get_image, rdx, SIIGBF_RESIZETOFIT, &%$h
 failed .none
 call_ from_hbitmap, [%$h]
 mov rbx, rax
 inv DeleteObject, [%$h]
 mov rax, rbx
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc

; Picture file rcx, its longer side at most edx pixels (0: as it is) → rax: a picture, or 0
proc photo_load
 local %$f
 local %$d
 local %$n
 local %$frame
 local %$w
 local %$h
 local %$mark
 local %$best
 begin
 mov rsi, rcx
 mov r12d, edx
 ; A file stays open as long as something that reads it is there.
 call pool_mark
 mov [%$mark], rax
 xor r13d, r13d
 call photo_wic
 test rax, rax
 jz .out
 mov rdi, rax
 com rdi, IWICImagingFactory.create_decoder_from_filename, rsi, 0, dword [.reading], 0, &%$d
 failed .out
 call_ own, [%$d]
 com [%$d], IWICBitmapDecoder.get_frame_count, &%$n
 failed .out
 ; Files of icons hold several sizes; the biggest is wanted.
 mov qword [%$best], 0
 xor ebx, ebx
 xor r14d, r14d
.frame:
 cmp ebx, [%$n]
 jae .framed
 cmp ebx, 16
 jae .framed
 com [%$d], IWICBitmapDecoder.get_frame, rbx, &%$frame
 failed .framed
 call_ own, [%$frame]
 com [%$frame], IWICBitmapSource.get_size, &%$w, &%$h
 failed .framed
 inc ebx
 mov eax, [%$w]
 cmp eax, r14d
 jbe .frame
 mov r14d, eax
 mov rax, [%$frame]
 mov [%$best], rax
 jmp .frame
.framed:
 cmp qword [%$best], 0
 je .out
 call_ photo_copy, rdi, [%$best], r12
 mov r13, rax
.out:
 call_ pool_drain, [%$mark]
 mov rax, r13
 leave_
[section .rdata]
align 4
.reading: dd 0x80000000
__?SECT?__
endproc
; The same for edx bytes of a file at rcx, at most r8d pixels
proc photo_decode
 local %$s
 local %$d
 local %$frame
 local %$mark
 begin
 mov rsi, rcx
 mov ebx, edx
 mov r12d, r8d
 call pool_mark
 mov [%$mark], rax
 xor r13d, r13d
 call photo_wic
 test rax, rax
 jz .out
 mov rdi, rax
 com rdi, IWICImagingFactory.create_stream, &%$s
 failed .out
 call_ own, [%$s]
 com [%$s], FROM_MEMORY, rsi, rbx
 failed .out
 com rdi, IWICImagingFactory.create_decoder_from_stream, [%$s], 0, 0, &%$d
 failed .out
 call_ own, [%$d]
 com [%$d], IWICBitmapDecoder.get_frame, 0, &%$frame
 failed .out
 call_ own, [%$frame]
 call_ photo_copy, rdi, [%$frame], r12
 mov r13, rax
.out:
 call_ pool_drain, [%$mark]
 mov rax, r13
 leave_
endproc
FROM_MEMORY equ 128         ; IWICStream::InitializeFromMemory
; What makes readers and writers of pictures → rax, or 0
proc photo_wic
 local %$f
 begin
 mov qword [%$f], 0
 inv CoCreateInstance, &CLSID_WICImagingFactory, 0, 1, &IID_IWICImagingFactory, &%$f
 failed .none
 call_ own, [%$f]
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; Source rdx of factory rcx, its longer side at most r8d → rax: a picture that stays, or 0
proc photo_copy
 local %$w
 local %$h
 local %$s
 local %$c
 begin
 mov rdi, rcx
 mov rsi, rdx
 mov r12d, r8d
 com rsi, IWICBitmapSource.get_size, &%$w, &%$h
 failed .none
 mov eax, [%$w]
 mov ecx, [%$h]
 test eax, eax
 jz .none
 test ecx, ecx
 jz .none
 cmp eax, ecx
 cmovb eax, ecx
 test r12d, r12d
 jz .sized
 cmp eax, r12d
 jbe .sized
 cvtsi2sd xmm0, r12d
 cvtsi2sd xmm1, eax
 divsd xmm0, xmm1
%macro shrunk 1
 cvtsi2sd xmm1, dword [%1]
 mulsd xmm1, xmm0
 cvttsd2si eax, xmm1
 cmp eax, 1
 adc eax, 0                 ; nought becomes one
 mov [%1], eax
%endmacro
 shrunk %$w
 shrunk %$h
 com rdi, IWICImagingFactory.create_bitmap_scaler, &%$s
 failed .none
 call_ own, [%$s]
 com rax, IWICBitmapScaler.initialize, rsi, dword [%$w], dword [%$h], WICBitmapInterpolationModeFant
 failed .none
 mov rsi, [%$s]
.sized:
 ; Nothing larger than a gigabyte.
 mov eax, [%$w]
 mov ecx, [%$h]
 imul rax, rcx
 cmp rax, 1 << 28
 ja .none
 com rdi, IWICImagingFactory.create_format_converter, &%$c
 failed .none
 call_ own, [%$c]
 com rax, IWICFormatConverter.initialize, rsi, &GUID_WICPixelFormat32bppPBGRA, 0, 0, 0, 0
 failed .none
 mov ebx, [%$w]
 mov r13d, [%$h]
 mov rcx, rbx
 imul rcx, r13
 shl rcx, 2
 mov r14, rcx
 add rcx, PICTURE
 call alloc
 mov r12, rax
 mov [r12], ebx
 mov [r12 + 4], r13d
 lea r8d, [rbx * 4]
 lea r10, [r12 + PICTURE]
 com [%$c], IWICFormatConverter.copy_pixels, 0, r8, r14, r10
 test eax, eax
 js .bad
 mov rax, r12
 jmp .out
.bad:
 call_ free_, r12
.none:
 xor eax, eax
.out:
 leave_
endproc

; Picture rcx covering rectangle rdx (cut, never stretched), with corners xmm2
proc photo_cover
 local %$q
 local %$box, 24
 local %$how, 16
 local %$brush, 32
 local %$b
 begin
 mov rbx, rcx
 mov rsi, rdx
 movss [%$q], xmm2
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
 maxss xmm0, xmm1
 mov dword [%$brush], __float32__(1.0)
 movss [%$brush + 4], xmm0
 mov dword [%$brush + 8], 0
 mov dword [%$brush + 12], 0
 movss [%$brush + 16], xmm0
 mulss xmm4, xmm0
 mulss xmm5, xmm0
 mfop xmm4, mul, 0.5
 mfop xmm5, mul, 0.5
 mf xmm0, [rsi + 8], mul, 0.5, add, [rsi]
 subss xmm0, xmm4
 movss [%$brush + 20], xmm0
 mf xmm0, [rsi + 12], mul, 0.5, add, [rsi + 4]
 subss xmm0, xmm5
 movss [%$brush + 24], xmm0
 mov qword [%$how], 0       ; goes on with its last pixels
 mov dword [%$how + 8], 5   ; the best way to make it smaller
 com [dc], ID2D1DeviceContext.create_bitmap_brush, rdi, &%$how, &%$brush, &%$b
 failed .out
 call_ own, [%$b]
 mov eax, [rsi]
 mov [%$box], eax
 mov eax, [rsi + 4]
 mov [%$box + 4], eax
 mf [%$box + 8], [rsi], add, [rsi + 8]
 mf [%$box + 12], [rsi + 4], add, [rsi + 12]
 mov eax, [%$q]
 mov [%$box + 16], eax
 mov [%$box + 20], eax
 com [dc], ID2D1DeviceContext.fill_rounded_rectangle, &%$box, [%$b]
.out:
 leave_
endproc

; How high text rcx gets, size edx, weight r8d, when it is broken into lines xmm3 wide → xmm0
proc text_height
 local %$room
 local %$m, 48
 begin
 mov rsi, rcx
 mov ecx, edx
 mov edx, r8d
 movss [%$room], xmm3
 mov dword [%$room + 4], __float32__(100000.0)
 mov dword [%$m + 16], 0
 call_ format, _, _, 32
 mov rdx, rax
 call_ layout, rsi, rdx, &%$room
 test rax, rax
 jz .out
 com rax, IDWriteTextLayout.get_metrics, &%$m
.out:
 movss xmm0, [%$m + 16]
 leave_
endproc

; --- things that are no longer needed ---

; Memory rcx (edx: 0) or picture rcx (edx: 1) has left the lists. Somebody may still be reading it, so it is freed later.
proc grave_add
 begin
 test rcx, rcx
 jz .out
 mov rbx, rcx
 mov esi, edx
 inv AcquireSRWLockExclusive, &grave_lock
 mov eax, [graves_n]
 cmp eax, [graves_room]
 jb .room
 lea edx, [rax * 2 + 64]
 mov [graves_room], edx
 imul edx, GRAVE_size
 call_ grow, [graves], rdx
 mov [graves], rax
.room:
 inv GetTickCount64
 mov ecx, [graves_n]
 inc dword [graves_n]
 imul ecx, GRAVE_size
 add rcx, [graves]
 mov [rcx + GRAVE.what], rbx
 mov [rcx + GRAVE.when], rax
 mov [rcx + GRAVE.kind], rsi
 inv ReleaseSRWLockExclusive, &grave_lock
.out:
 leave_
endproc
; Frees what has waited long enough. ecx: 1 on the thread of the window; only that one may give back what the painter has made.
proc grave_sweep
 begin
 mov r12d, ecx
 cmp dword [graves_n], 0
 je .out
 inv AcquireSRWLockExclusive, &grave_lock
 inv GetTickCount64
 lea r13, [rax - GRACE]
 xor esi, esi               ; read
 xor edi, edi               ; written
.next:
 cmp esi, [graves_n]
 jae .done
 imul ebx, esi, GRAVE_size
 add rbx, [graves]
 inc esi
 cmp [rbx + GRAVE.when], r13
 jg .keep
 cmp qword [rbx + GRAVE.kind], 0
 je .free
 mov rax, [rbx + GRAVE.what]
 mov rcx, [rax + 8]
 test rcx, rcx
 jz .free
 test r12d, r12d
 jz .keep
 call release
.free:
 call_ free_, [rbx + GRAVE.what]
 jmp .next
.keep:
 imul eax, edi, GRAVE_size
 add rax, [graves]
 inc edi
 movups xmm0, [rbx]
 mov rdx, [rbx + 16]
 movups [rax], xmm0
 mov [rax + 16], rdx
 jmp .next
.done:
 mov [graves_n], edi
 inv ReleaseSRWLockExclusive, &grave_lock
.out:
 leave_
endproc
; Lets go of the picture of PHOTO rcx; it is fetched again when somebody wants to see it.
proc photo_drop
 begin
 mov rbx, rcx
 cmp dword [rbx + PHOTO.state], 2
 jne .out
 mov rsi, [rbx + PHOTO.pic]
 mov dword [rbx + PHOTO.state], 0
 mov qword [rbx + PHOTO.pic], 0
 call_ grave_add, rsi, 1
.out:
 leave_
endproc
; Writes picture rcx to file rdx as PNG → eax: 1 when it worked
proc photo_save
 local %$c
 local %$s
 local %$e
 local %$frame
 local %$opt
 local %$bmp
 local %$rect, 16
 local %$format, 16
 local %$mark
 begin
 mov rbx, rcx
 mov rsi, rdx
 call pool_mark
 mov [%$mark], rax
 xor r15d, r15d
 mov r12d, [rbx]
 mov r13d, [rbx + 4]
 call photo_wic
 test rax, rax
 jz .out
 mov rdi, rax
 lea r10d, [r12 * 4]
 mov r14d, r10d
 imul r14d, r13d
 lea rax, [rbx + PICTURE]
 com rdi, IWICImagingFactory.create_bitmap_from_memory, r12, r13, &GUID_WICPixelFormat32bppPBGRA, &r10, &r14, &rax, &%$bmp
 failed .out
 call_ own, [%$bmp]
 com rdi, IWICImagingFactory.create_format_converter, &%$c
 failed .out
 call_ own, [%$c]
 com [%$c], IWICFormatConverter.initialize, [%$bmp], &GUID_WICPixelFormat32bppBGRA, 0, 0, 0, 0
 failed .out
 com rdi, IWICImagingFactory.create_stream, &%$s
 failed .out
 call_ own, [%$s]
 com [%$s], IWICStream.initialize_from_filename, rsi, dword [.writing]
 failed .out
 com rdi, IWICImagingFactory.create_encoder, &GUID_ContainerFormatPng, 0, &%$e
 failed .out
 call_ own, [%$e]
 com [%$e], IWICBitmapEncoder.initialize, [%$s], 2
 failed .out
 mov qword [%$opt], 0
 com [%$e], IWICBitmapEncoder.create_new_frame, &%$frame, &%$opt
 failed .out
 call_ own, [%$frame]
 call_ own, [%$opt]
 com [%$frame], IWICBitmapFrameEncode.initialize, 0
 failed .out
 com [%$frame], IWICBitmapFrameEncode.set_size, r12, r13
 failed .out
 movups xmm0, [GUID_WICPixelFormat32bppBGRA]
 movups [%$format], xmm0
 com [%$frame], IWICBitmapFrameEncode.set_pixel_format, &%$format
 failed .out
 mov qword [%$rect], 0
 mov [%$rect + 8], r12d
 mov [%$rect + 12], r13d
 com [%$frame], IWICBitmapFrameEncode.write_source, [%$c], &%$rect
 failed .out
 com [%$frame], IWICBitmapFrameEncode.commit
 failed .out
 com [%$e], IWICBitmapEncoder.commit
 failed .out
 inc r15d
.out:
 ; Only now is the file closed.
 call_ pool_drain, [%$mark]
 mov eax, r15d
 leave_
[section .rdata]
align 4
.writing: dd 0x40000000
__?SECT?__
endproc
