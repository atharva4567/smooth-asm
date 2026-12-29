; Pictures from icons, and pictures into files. Everything here may run on any thread.
; A picture: width, height, room for what the painter makes of it, then the pixels, premultiplied.
%include "macros.inc"
%include "model.inc"
extern alloc, free_, own, query, scratch, wjoin, wstarts, wfind

section .text
; The pixels of GDI bitmap rcx → rax: a picture, or 0
proc from_hbitmap
 local %$b, BITMAP_size
 local %$head, 48
 local %$dc
 begin
 mov rbx, rcx
 test rcx, rcx
 jz .none
 inv GetObjectW, rbx, BITMAP_size, &%$b
 test eax, eax
 jz .none
 mov esi, [%$b + BITMAP.bm_width]
 mov edi, [%$b + BITMAP.bm_height]
 mov eax, edi
 neg eax
 cmovns edi, eax
 test esi, esi
 jle .none
 test edi, edi
 jz .none
 mov eax, esi
 imul eax, edi
 lea rcx, [rax * 4 + PICTURE]
 call alloc
 mov r12, rax
 mov [r12], esi
 mov [r12 + 4], edi
 xorps xmm0, xmm0
 movups [%$head], xmm0
 movups [%$head + 16], xmm0
 movups [%$head + 32], xmm0
 mov dword [%$head + BITMAPINFOHEADER.bi_size], BITMAPINFOHEADER_size
 mov [%$head + BITMAPINFOHEADER.bi_width], esi
 mov eax, edi
 neg eax                    ; from the top row down
 mov [%$head + BITMAPINFOHEADER.bi_height], eax
 mov dword [%$head + BITMAPINFOHEADER.bi_planes], 1 | 32 << 16
 inv GetDC, 0
 mov [%$dc], rax
 inv GetDIBits, [%$dc], rbx, 0, rdi, &r12 + PICTURE, &%$head, 0
 mov ebx, eax
 inv ReleaseDC, 0, [%$dc]
 mov rax, r12
 test ebx, ebx
 jnz .out
 call_ free_, r12
.none:
 xor eax, eax
.out:
 leave_
endproc

; The pixels of icon rcx → rax: a picture, or 0
proc from_hicon
 local %$i, ICONINFO_size
 local %$mask
 begin
 mov qword [%$mask], 0
 inv GetIconInfo, rcx, &%$i
 test eax, eax
 jz .none
 call_ from_hbitmap, [%$i + ICONINFO.hbm_color]
 mov rbx, rax
 call_ from_hbitmap, [%$i + ICONINFO.hbm_mask]
 mov [%$mask], rax
 inv DeleteObject, [%$i + ICONINFO.hbm_color]
 inv DeleteObject, [%$i + ICONINFO.hbm_mask]
 test rbx, rbx
 jz .none
 mov ecx, [rbx]
 imul ecx, [rbx + 4]
 lea rsi, [rbx + PICTURE]
 xor eax, eax
.alpha:
 cmp byte [rsi + rax * 4 + 3], 0
 jne .solid
 inc eax
 cmp eax, ecx
 jb .alpha
 ; An old icon without opacity: the mask says what is to be seen through.
 mov rdx, [%$mask]
 test rdx, rdx
 jz .free
 mov eax, [rdx]
 imul eax, [rdx + 4]
 cmp eax, ecx
 cmovb ecx, eax
 xor eax, eax
.mask:
 cmp byte [rdx + rax * 4 + PICTURE], 0
 setne r8b
 dec r8b
 mov [rsi + rax * 4 + 3], r8b
 inc eax
 cmp eax, ecx
 jb .mask
.solid:
 mov ecx, [rbx]
 imul ecx, [rbx + 4]
 mov r9d, 255
.colour:
 movzx r8d, byte [rsi + 3]
 cmp r8d, 255
 je .next
%assign i 0
%rep 3
 movzx eax, byte [rsi + i]
 imul eax, r8d
 xor edx, edx
 div r9d
 mov [rsi + i], al
%assign i i + 1
%endrep
.next:
 add rsi, 4
 dec ecx
 jnz .colour
 jmp .out
.free:
 call_ free_, rbx
.none:
 xor ebx, ebx
.out:
 call_ free_, [%$mask]
 mov rax, rbx
 leave_
endproc

; Cuts empty margins off picture rcx, so that icons from different places end up the same size
; → rax: it, or another in its place
proc trim
 local %$x0
 local %$x1
 local %$y0
 local %$y1
 begin
 mov rbx, rcx
 test rcx, rcx
 jz .same
 mov r14d, [rbx]
 mov r15d, [rbx + 4]
 mov [%$x0], r14
 mov [%$y0], r15
 mov qword [%$x1], 0
 mov qword [%$y1], 0
 lea rsi, [rbx + PICTURE]
 xor r8d, r8d               ; row
.row:
 xor ecx, ecx
.dot:
 cmp byte [rsi + 3], 12
 jbe .clear
 cmp rcx, [%$x0]
 cmovb rax, rcx
 jae .left
 mov [%$x0], rcx
.left:
 cmp r8, [%$y0]
 jae .top
 mov [%$y0], r8
.top:
 lea rax, [rcx + 1]
 cmp rax, [%$x1]
 jbe .right
 mov [%$x1], rax
.right:
 lea rax, [r8 + 1]
 mov [%$y1], rax
.clear:
 add rsi, 4
 inc ecx
 cmp ecx, r14d
 jb .dot
 inc r8d
 cmp r8d, r15d
 jb .row
 mov rax, [%$x1]
 sub rax, [%$x0]
 jle .same
 mov rdx, [%$y1]
 sub rdx, [%$y0]
 cmp rax, rdx
 cmovb rax, rdx
 mov r12, rax               ; the side of the new one
 mov edx, r14d
 cmp edx, r15d
 cmovb edx, r15d
 imul edx, 92
 imul eax, r12d, 100
 cmp eax, edx
 jae .same
 mov eax, r12d
 imul eax, eax
 lea rcx, [rax * 4 + PICTURE]
 call alloc
 mov r13, rax
 mov [r13], r12d
 mov [r13 + 4], r12d
 lea rdi, [r13 + PICTURE]
 xor r8d, r8d
.to_row:
 mov rax, [%$y0]
 add rax, [%$y1]
 lea rax, [rax + r8 * 2]
 sub rax, r12
 cqo                        ; halves towards nought, as whole numbers do
 sub rax, rdx
 sar rax, 1
 mov r9, rax
 xor ecx, ecx
.to_dot:
 mov rax, [%$x0]
 add rax, [%$x1]
 lea rax, [rax + rcx * 2]
 sub rax, r12
 cqo
 sub rax, rdx
 sar rax, 1
 cmp rax, r14
 jae .outside               ; below nought is far beyond as well
 cmp r9, r15
 jae .outside
 mov rdx, r9
 imul rdx, r14
 add rdx, rax
 mov eax, [rbx + rdx * 4 + PICTURE]
 mov [rdi], eax
.outside:
 add rdi, 4
 inc ecx
 cmp ecx, r12d
 jb .to_dot
 inc r8d
 cmp r8d, r12d
 jb .to_row
 call_ free_, rbx
 mov rax, r13
 jmp .out
.same:
 mov rax, rbx
.out:
 leave_
endproc

; eax: 1 when rcx is a place on a disk and not the name of an app
proc is_path
 begin
 mov rbx, rcx
 lw rdx, "\\"
 call wstarts
 test eax, eax
 jnz .out
 mov rcx, rbx
 lw rdx, "::"
 call wstarts
 test eax, eax
 jnz .out
 cmp word [rbx], 0
 je .no
 cmp dword [rbx + 2], ':' | '\' << 16
 jne .no
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; What the shell calls id rcx → rax
proc shell_name
 begin
 mov rbx, rcx
 call is_path
 test eax, eax
 mov rax, rbx
 jnz .out
 lw rdx, "steam:"
 mov rcx, rbx
 call wstarts
 test eax, eax
 mov rax, rbx
 jnz .out
 lw rcx, "shell:AppsFolder\"
 mov rdx, rbx
 call wjoin
.out:
 leave_
endproc

; The icon of app or file rcx, edx pixels wide → rax: a picture, or 0
proc icon
 local %$item
 local %$x
 local %$path, 2048
 local %$at
 local %$how
 local %$h
 begin
 mov ebx, edx
 call shell_name
 mov rcx, rax
 inv SHCreateItemFromParsingName, rcx, 0, &IID_IShellItem, &%$item
 failed .none
 call_ own, [%$item]
 mov rsi, rax
 ; Straight from the file it is in: the usual way leaves every icon in a list of the shell's for as
 ; long as the process lives.
 com rsi, IShellItem.bind_to_handler, 0, &BHID_SFUIObject, &IID_IExtractIconW, &%$x
 failed .usual
 call_ own, [%$x]
 mov rdi, rax
 mov qword [%$h], 0
 mov dword [%$how], 0
 com rdi, 24, GIL_FORSHELL, &%$path, 1024, &%$at, &%$how
 test eax, eax
 jnz .usual
 test dword [%$how], GIL_NOTFILENAME
 jnz .ask
 inv SHDefExtractIconW, &%$path, dword [%$at], 0, &%$h, 0, rbx
 jmp .got
.ask:
 com rdi, 32, &%$path, dword [%$at], &%$h, 0, rbx
.got:
 test eax, eax
 jnz .usual
 cmp qword [%$h], 0
 je .usual
 call_ from_hicon, [%$h]
 mov r12, rax
 inv DestroyIcon, [%$h]
 test r12, r12
 jz .usual
 call_ trim, r12
 jmp .out
.usual:
 call_ query, rsi, &IID_IShellItemImageFactory
 test rax, rax
 jz .none
 mov edx, ebx
 shl rdx, 32
 or rdx, rbx
 com rax, IShellItemImageFactory.get_image, rdx, SIIGBF_ICONONLY, &%$h
 failed .none
 call_ from_hbitmap, [%$h]
 mov r12, rax
 inv DeleteObject, [%$h]
 call_ trim, r12
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc

; Writes pixels rdx, r8d wide and r9d high, into file rcx as PNG → eax: 0 when all went well
proc save_png
 local %$f
 local %$bmp
 local %$c
 local %$s
 local %$e
 local %$frame
 local %$opt
 local %$rect, 16
 local %$format, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov r12d, r8d
 mov r13d, r9d
 inv CoCreateInstance, &CLSID_WICImagingFactory, 0, 1, &IID_IWICImagingFactory, &%$f
 failed .out
 mov rdi, [%$f]
 mov eax, r12d
 imul eax, r13d
 shl eax, 2
 mov r14d, eax
 mov r10d, r12d
 shl r10d, 2
 com rdi, IWICImagingFactory.create_bitmap_from_memory, r12, r13, &GUID_WICPixelFormat32bppPBGRA, &r10, &r14, &rsi, &%$bmp
 failed .out
 com rdi, IWICImagingFactory.create_format_converter, &%$c
 failed .out
 pxor xmm0, xmm0
 com [%$c], IWICFormatConverter.initialize, [%$bmp], &GUID_WICPixelFormat32bppBGRA, 0, 0, 0, 0
 failed .out
 com rdi, IWICImagingFactory.create_stream, &%$s
 failed .out
 com [%$s], IWICStream.initialize_from_filename, rbx, GENERIC_WRITE
 failed .out
 com rdi, IWICImagingFactory.create_encoder, &GUID_ContainerFormatPng, 0, &%$e
 failed .out
 com [%$e], IWICBitmapEncoder.initialize, [%$s], 2
 failed .out
 com [%$e], IWICBitmapEncoder.create_new_frame, &%$frame, &%$opt
 failed .out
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
.out:
 leave_
endproc
