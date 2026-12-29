; The desktop picture: which it is, what it looks like on its island, and the panel to choose another.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
extern dc, upload, p_sees, p_area, room, f_x, f_r, f_h, spot, own, alloc, free_, scratch, wjoin, wkeep, wsame, wfind, wlen
extern limits_env, limits_age, limits_folder, pool_mark, pool_drain

MOST_WALLS equ 60
DEMO_WALLS equ 12
TILE equ 280                ; the longer side of a small picture on the panel
SMALL_W equ 320             ; the picture of the island
SMALL_H equ 180

struc WALL
.path: resq 1
.name: resq 1               ; without its ending
.pic: resq 1                ; a picture, or 0 until it is there
endstruc
; The worker fills it from the front: the number last.
struc WALLS
.next: resq 1               ; among those nobody looks at any more
.n: resd 1
.quit: resd 1               ; 1: nobody looks any more, the worker may stop
.done: resd 1               ; 1: the worker has let go of it
.most: resd 1
.items: resb WALL_size * MOST_WALLS
endstruc

section .bss
alignb 8
walls: resq 1               ; those of the open panel, or 0
old_walls: resq 1           ; those of earlier ones, until their workers are done
small: resq 1               ; what the island shows, a picture, or 0
small_new: resq 1           ; the next one, from a worker
small_asked: resd 1

section .rdata
align 4
; How a picture becomes a brush: no repetition, the best way of making it smaller
brush_how: dd 0, 0, 5
align 8
endings: dq .jpg, .jpeg, .png, .bmp, .webp, .jxl, 0
wide .jpg, W(".jpg")
wide .jpeg, W(".jpeg")
wide .png, W(".png")
wide .bmp, W(".bmp")
wide .webp, W(".webp")
wide .jxl, W(".jxl")

panel_ wallpaper, TP_WALL | TP_SETTINGS, ABOVE, 24.0, wallpaper_body

section .text
; --- pictures from files ---

; Object at rcx is let go, if there is one.
wall_let:
 mov rcx, [rcx]
 test rcx, rcx
 jz .out
 sub rsp, 40
 mov rax, [rcx]
 call [rax + 16]
 add rsp, 40
.out:
 ret
; The picture in file rcx, made smaller when its longer side has more than edx dots → rax: a picture, or 0. On any thread.
proc wall_load
 local %$most
 local %$f
 local %$d
 local %$frame
 local %$best
 local %$s
 local %$c
 local %$w
 local %$h
 local %$n
 begin
 mov rbx, rcx
 mov [%$most], rdx
 xor eax, eax
 mov [%$f], rax
 mov [%$d], rax
 mov [%$best], rax
 mov [%$s], rax
 mov [%$c], rax
 mov [%$n], rax
 mov [%$w], rax
 mov [%$h], rax
 xor r15d, r15d             ; the picture
 inv CoCreateInstance, &CLSID_WICImagingFactory, 0, 1, &IID_IWICImagingFactory, &%$f
 failed .out
 com [%$f], IWICImagingFactory.create_decoder_from_filename, rbx, 0, 0x80000000, 0, &%$d
 failed .out
 com [%$d], IWICBitmapDecoder.get_frame_count, &%$n
 failed .out
 ; Some files hold it in several sizes: the widest.
 xor esi, esi
 xor edi, edi
.frame:
 cmp esi, [%$n]
 jae .framed
 cmp esi, 16
 jae .framed
 mov qword [%$frame], 0
 com [%$d], IWICBitmapDecoder.get_frame, rsi, &%$frame
 failed .out
 com [%$frame], IWICBitmapSource.get_size, &%$w, &%$h
 cmp qword [%$best], 0
 je .better
 cmp edi, [%$w]
 jae .worse
.better:
 mov edi, [%$w]
 mov rax, [%$best]
 mov rcx, [%$frame]
 mov [%$best], rcx
 mov [%$frame], rax
.worse:
 lea rcx, [%$frame]
 call wall_let
 inc esi
 jmp .frame
.framed:
 cmp qword [%$best], 0
 je .out
 com [%$best], IWICBitmapSource.get_size, &%$w, &%$h
 failed .out
 mov esi, [%$w]
 mov edi, [%$h]
 test esi, esi
 jz .out
 test edi, edi
 jz .out
 mov rbx, [%$best]
 mov ecx, esi
 cmp ecx, edi
 cmovb ecx, edi             ; the longer side
 mov r8, [%$most]
 cmp ecx, r8d
 jbe .sized
 mov eax, esi
 mul r8
 div rcx
 mov esi, eax
 mov eax, edi
 mul r8
 div rcx
 mov edi, eax
 mov eax, 1
 test esi, esi
 cmovz esi, eax
 test edi, edi
 cmovz edi, eax
 com [%$f], IWICImagingFactory.create_bitmap_scaler, &%$s
 failed .out
 com [%$s], IWICBitmapScaler.initialize, rbx, rsi, rdi, WICBitmapInterpolationModeFant
 failed .out
 mov rbx, [%$s]
.sized:
 com [%$f], IWICImagingFactory.create_format_converter, &%$c
 failed .out
 pxor xmm0, xmm0
 com [%$c], IWICFormatConverter.initialize, rbx, &GUID_WICPixelFormat32bppPBGRA, 0, 0, 0, 0
 failed .out
 mov r12d, esi
 shl r12d, 2                ; bytes of a row
 mov eax, r12d
 mul rdi
 mov r13, rax
 mov rcx, 1 << 30
 cmp r13, rcx
 jae .out
 lea rcx, [r13 + PICTURE]
 call alloc
 mov r14, rax
 mov [r14], esi
 mov [r14 + 4], edi
 com [%$c], IWICBitmapSource.copy_pixels, 0, r12, r13, &r14 + PICTURE
 test eax, eax
 js .broken
 mov r15, r14
 jmp .out
.broken:
 call_ free_, r14
.out:
 lea rcx, [%$c]
 call wall_let
 lea rcx, [%$s]
 call wall_let
 lea rcx, [%$best]
 call wall_let
 lea rcx, [%$d]
 call wall_let
 lea rcx, [%$f]
 call wall_let
 mov rax, r15
 leave_
endproc
; Picture rcx and what the device made of it. Only on the thread of the window; 0 is nothing.
proc wall_free
 begin
 mov rbx, rcx
 test rcx, rcx
 jz .out
 lea rcx, [rbx + 8]
 call wall_let
 call_ free_, rbx
.out:
 leave_
endproc
; Fills rectangle rcx, corners xmm1, with the middle of picture rdx, so that nothing stays empty.
proc wall_fill
 local %$box, 24
 local %$how, 32
 local %$brush
 begin
 mov rbx, rcx
 mov rsi, rdx
 mf xmm0, [rbx + 8], min, [rbx + 12], mul, 0.5
 minss xmm1, xmm0
 movss [%$box + 16], xmm1
 movss [%$box + 20], xmm1
 mf [%$box], [rbx], add, 0.0
 mf [%$box + 4], [rbx + 4], add, 0.0
 mf [%$box + 8], [rbx], add, [rbx + 8]
 mf [%$box + 12], [rbx + 4], add, [rbx + 12]
 call_ p_sees, rbx
 jz .out
 call_ upload, rsi
 test rax, rax
 jz .out
 mov rdi, rax
 cvtsi2ss xmm4, dword [rsi]
 cvtsi2ss xmm5, dword [rsi + 4]
 movss xmm0, [rbx + 8]
 divss xmm0, xmm4
 movss xmm1, [rbx + 12]
 divss xmm1, xmm5
 maxss xmm0, xmm1
 ff [%$how], 1.0            ; all of it is there
 movss [%$how + 4], xmm0
 mov dword [%$how + 8], 0
 mov dword [%$how + 12], 0
 movss [%$how + 16], xmm0
 mulss xmm4, xmm0
 mulss xmm5, xmm0
 movss xmm1, [rbx + 8]
 subss xmm1, xmm4
 mfop xmm1, mul, 0.5
 addss xmm1, [%$box]
 movss [%$how + 20], xmm1
 movss xmm1, [rbx + 12]
 subss xmm1, xmm5
 mfop xmm1, mul, 0.5
 addss xmm1, [%$box + 4]
 movss [%$how + 24], xmm1
 mov qword [%$brush], 0
 com [dc], ID2D1DeviceContext.create_bitmap_brush, rdi, &brush_how, &%$how, &%$brush
 failed .out
 com [dc], ID2D1DeviceContext.fill_rounded_rectangle, &%$box, [%$brush]
 lea rcx, [%$brush]
 call wall_let
.out:
 leave_
endproc

; --- which it is ---

; The picture that is shown where the screens begin → rax: its path until the end of the turn, or 0; edx: the colour instead, 0xBBGGRR.
; It also works while Windows shows something that moves: that leaves a copy behind.
proc wall_current
 local %$d
 local %$n
 local %$id
 local %$at, 16
 local %$path
 local %$colour
 begin
 mov dword [%$colour], 30 << 16 | 22 << 8 | 20
 mov qword [%$path], 0
 mov qword [%$n], 0
 xor r12d, r12d
 inv CoCreateInstance, &DesktopWallpaper, 0, 23, &IID_IDesktopWallpaper, &%$d
 failed .none
 mov rbx, [%$d]
 com rbx, IDesktopWallpaper.get_monitor_device_path_count, &%$n
 failed .let
 xor esi, esi
.screen:
 cmp esi, [%$n]
 jae .all
 mov qword [%$id], 0
 com rbx, IDesktopWallpaper.get_monitor_device_path_at, rsi, &%$id
 failed .let
 inc esi
 ; A screen that is not connected has a path, but no place.
 com rbx, IDesktopWallpaper.get_monitor_rect, [%$id], &%$at
 test eax, eax
 js .on
 cmp dword [%$at], 0
 jg .on
 cmp dword [%$at + 4], 0
 jg .on
 cmp dword [%$at + 8], 0
 jle .on
 cmp dword [%$at + 12], 0
 jle .on
 com rbx, IDesktopWallpaper.get_wallpaper, [%$id], &%$path
 inv CoTaskMemFree, [%$id]
 jmp .all
.on:
 inv CoTaskMemFree, [%$id]
 jmp .screen
.all:
 call_ wall_take, [%$path]
 mov r12, rax
 test rax, rax
 jnz .path
 mov qword [%$path], 0
 com rbx, IDesktopWallpaper.get_wallpaper, 0, &%$path
 call_ wall_take, [%$path]
 mov r12, rax
 test rax, rax
 jz .plain
.path:
 call_ limits_age, r12
 test rax, rax
 jz .copy
 test edx, edx
 jz .let
.copy:
 lw rcx, "APPDATA"
 lw rdx, "\Microsoft\Windows\Themes\TranscodedWallpaper"
 call limits_env
 mov r12, rax
 test rax, rax
 jz .plain
 call_ limits_age, rax
 test rax, rax
 jnz .let
.plain:
 xor r12d, r12d
 com rbx, IDesktopWallpaper.get_background_color, &%$n
 failed .let
 mov eax, [%$n]
 mov [%$colour], eax
.let:
 lea rcx, [%$d]
 call wall_let
.none:
 mov rax, r12
 mov edx, [%$colour]
 leave_
endproc
; Text rcx of Windows' becomes ours → rax, until the end of the turn, or 0 when it is empty
proc wall_take
 begin
 mov rbx, rcx
 xor esi, esi
 test rcx, rcx
 jz .out
 cmp word [rcx], 0
 je .free
 lw rdx, ""
 call wjoin
 mov rsi, rax
.free:
 inv CoTaskMemFree, rbx
.out:
 mov rax, rsi
 leave_
endproc
; Makes file rcx the picture of all screens; the path is ours to free. Runs on a thread of its own.
proc wall_set
 local %$d
 begin
 mov rbx, rcx
 inv CoCreateInstance, &DesktopWallpaper, 0, 23, &IID_IDesktopWallpaper, &%$d
 failed .out
 com [%$d], IDesktopWallpaper.set_wallpaper, 0, rbx
 lea rcx, [%$d]
 call wall_let
.out:
 call_ free_, rbx
 leave_
endproc

; --- the ones to choose from ---

; Adds the pictures of folder rcx to WALLS rdx.
proc wall_folder
 local %$files
 local %$n
 begin
 mov rbx, rdx
 call limits_folder
 mov [%$files], rax
 mov [%$n], edx
 xor r12d, r12d
.file:
 cmp r12d, [%$n]
 jge .out
 mov eax, [rbx + WALLS.most]
 cmp [rbx + WALLS.n], eax
 jae .out
 mov rax, [%$files]
 mov rsi, [rax + r12 * 8]
 inc r12d
 inv PathFindExtensionW, rsi
 mov r13, rax
 lea rdi, [endings]
.ending:
 mov rdx, [rdi]
 test rdx, rdx
 jz .file
 add rdi, 8
 inv lstrcmpiW, r13, rdx
 test eax, eax
 jnz .ending
 ; Not twice
 mov edi, [rbx + WALLS.n]
 lea r14, [rbx + WALLS.items]
.same:
 test edi, edi
 jz .new
 call_ wsame, [r14 + WALL.path], rsi
 test eax, eax
 jnz .file
 add r14, WALL_size
 dec edi
 jmp .same
.new:
 call_ wkeep, rsi
 mov [r14 + WALL.path], rax
 inv PathFindFileNameW, rsi
 mov word [r13], 0
 call_ wkeep, rax
 mov [r14 + WALL.name], rax
 inc dword [rbx + WALLS.n]
 jmp .file
.out:
 leave_
endproc
; Next to the current one, in Pictures\Wallpapers, and those that come with Windows, for WALLS rcx
proc wall_choices
 local %$dirs
 local %$n
 begin
 mov rbx, rcx
 call wall_current
 test rax, rax
 jz .own
 mov rsi, rax
 inv PathFindFileNameW, rsi
 cmp rax, rsi
 jbe .own
 mov word [rax - 2], 0
 ; That is where Windows keeps its copies.
 call_ wlen, rsi
 cmp eax, 7
 jb .folder
 lw rdx, "\Themes"
 call_ wsame, &rsi + rax * 2 - 14
 test eax, eax
 jnz .own
.folder:
 call_ wall_folder, rsi, rbx
.own:
 lw rcx, "USERPROFILE"
 lw rdx, "\Pictures\Wallpapers"
 call limits_env
 test rax, rax
 jz .windows
 call_ wall_folder, rax, rbx
.windows:
 lw rcx, "WINDIR"
 lw rdx, "\Web\Wallpaper"
 call limits_env
 test rax, rax
 jz .out
 call limits_folder
 mov [%$dirs], rax
 mov [%$n], edx
 xor esi, esi
.dir:
 cmp esi, [%$n]
 jge .out
 mov rax, [%$dirs]
 call_ wall_folder, [rax + rsi * 8], rbx
 inc esi
 jmp .dir
.out:
 leave_
endproc
; Finds them and makes them small, for WALLS rcx. Runs on a thread of its own.
proc wall_worker
 local %$mark
 begin
 mov rbx, rcx
 call pool_mark
 mov [%$mark], rax
 call_ wall_choices, rbx
 call_ pool_drain, [%$mark]
 call_ changed, TP_WALL
 lea rsi, [rbx + WALLS.items]
 mov edi, [rbx + WALLS.n]
.next:
 test edi, edi
 jz .done
 cmp dword [rbx + WALLS.quit], 0
 jne .done
 call_ wall_load, [rsi + WALL.path], TILE
 mov [rsi + WALL.pic], rax
 call_ changed, TP_WALL
 add rsi, WALL_size
 dec edi
 jmp .next
.done:
 mov dword [rbx + WALLS.done], 1
 leave_
endproc
; Frees what earlier panels showed, as soon as their workers have let go of it.
proc wall_sweep
 begin
 lea rsi, [old_walls]
.next:
 mov rbx, [rsi]
 test rbx, rbx
 jz .out
 cmp dword [rbx + WALLS.done], 0
 jne .free
 mov rsi, rbx               ; WALLS.next is at its beginning
 jmp .next
.free:
 mov rax, [rbx + WALLS.next]
 mov [rsi], rax
 lea rdi, [rbx + WALLS.items]
 mov r12d, [rbx + WALLS.n]
.wall:
 test r12d, r12d
 jz .walls
 call_ wall_free, [rdi + WALL.pic]
 call_ free_, [rdi + WALL.path]
 call_ free_, [rdi + WALL.name]
 add rdi, WALL_size
 dec r12d
 jmp .wall
.walls:
 call_ free_, rbx
 jmp .next
.out:
 leave_
endproc

; --- the panel ---

proc wallpaper_open
 begin
 call wall_sweep
 cmp qword [walls], 0
 jne .out                   ; it is open already
 call_ alloc, WALLS_size
 mov [walls], rax
 mov dword [rax + WALLS.most], MOST_WALLS
 call_ spawn, &wall_worker, rax
.out:
 leave_
endproc
proc wallpaper_close
 begin
 xor eax, eax
 xchg [walls], rax
 test rax, rax
 jz .out
 mov dword [rax + WALLS.quit], 1
 mov rcx, [old_walls]
 mov [rax + WALLS.next], rcx
 mov [old_walls], rax
.out:
 call wall_sweep
 leave_
endproc
; rdx: the path of the one that was clicked
proc wallpaper_act
 begin
 call_ wkeep, rdx           ; the panel may be gone before it is done
 call_ spawn, &wall_set, rax
 mov eax, NOTHING
 leave_
endproc
wallpaper_size:
 ff [rcx], 440.0
 mf xmm0, xmm1, sub, 90.0
 mfop xmm0, min, 460.0
 movss [rcx + 4], xmm0
 ret
proc wallpaper_draw
 local %$a, 16
 local %$r, 16
 begin
 inset_ p_area, 18.0, 18.0, %$a
 lw rdx, "Wallpaper"
 call_ ui_title, &%$a, _, 0
 cut top, %$a, 4.0, _
 cut bottom, %$a, 34.0, %$r
 lw rdx, "Personalisation"
 lw rax, "ms-settings:personalization-background"
 call_ ui_press, &%$r, _, A_OPEN, rax, 0, 0
 cut bottom, %$a, 10.0, _
 mov rbx, [walls]
 test rbx, rbx
 jz .out
 mov eax, [rbx + WALLS.n]
 test eax, eax
 jz .out
 xor edx, edx
 add eax, 2
 mov ecx, 3
 div ecx
 imul eax, eax, 88
 cvtsi2ss xmm0, eax
 movss [body_h], xmm0
 copy_ body_r, %$a
.out:
 leave_
endproc
proc wallpaper_body
 local %$a, 16
 local %$row, 16
 local %$r, 16
 begin
 copy_ %$a, p_area
 mov rbx, [walls]
 test rbx, rbx
 jz .out
 mov r12d, [rbx + WALLS.n]
 lea rsi, [rbx + WALLS.items]
 xor edi, edi               ; the column
.next:
 test r12d, r12d
 jz .out
 test edi, edi
 jnz .cell
 cut top, %$a, 88.0, %$row
 mf [%$row + 12], [%$row + 12], sub, 8.0
.cell:
 lf xmm1, 8.0
 call_ cell, &%$row, 3, rdi, &%$r
 mov rdx, [rsi + WALL.pic]
 test rdx, rdx
 jz .empty
 lf xmm1, 12.0
 call_ wall_fill, &%$r
 jmp .there
.empty:
 fill_ &%$r, 12.0, &c_card
.there:
 call_ spot, &%$r, A_OWN, [rsi + WALL.path], [rsi + WALL.name], __float32__(12.0)
 add rsi, WALL_size
 inc edi
 cmp edi, 3
 jne .same_row
 xor edi, edi
.same_row:
 dec r12d
 jmp .next
.out:
 leave_
endproc

; --- the island ---

; Looks up what the desktop looks like now. Call it when Windows says that the wallpaper has changed.
proc wall_look
 begin
 mov dword [small_asked], 1
 call_ spawn, &wall_small, 0
 leave_
endproc
; Runs on a thread of its own.
proc wall_small
 local %$k
 begin
 call_ alloc, SMALL_W * SMALL_H * 4 + PICTURE
 mov rbx, rax
 mov dword [rbx], SMALL_W
 mov dword [rbx + 4], SMALL_H
 call wall_current
 mov r15d, edx
 test rax, rax
 jz .colour
 call_ wall_load, rax, SMALL_W * 2
 mov rsi, rax
 test rax, rax
 jnz .crop
 mov r15d, 30 << 16 | 22 << 8 | 20
.colour:
 mov eax, r15d
 bswap eax
 shr eax, 8
 or eax, 0xFF000000
 lea rdi, [rbx + PICTURE]
 mov ecx, SMALL_W * SMALL_H
 rep stosd
 jmp .give
.crop:
 ; Its middle, the way Windows fills the screen
 cvtsi2ss xmm1, dword [rsi]
 cvtsi2ss xmm2, dword [rsi + 4]
 lf xmm0, 320.0
 divss xmm0, xmm1
 lf xmm3, 180.0
 divss xmm3, xmm2
 maxss xmm0, xmm3
 movss [%$k], xmm0
 lf xmm1, 320.0
 divss xmm1, xmm0
 cvttss2si eax, xmm1
 mov r12d, [rsi]
 sub r12d, eax
 mov eax, 0
 cmovs r12d, eax
 shr r12d, 1                ; where it begins
 lf xmm1, 180.0
 divss xmm1, xmm0
 cvttss2si eax, xmm1
 mov r13d, [rsi + 4]
 sub r13d, eax
 mov eax, 0
 cmovs r13d, eax
 shr r13d, 1
 lea rdi, [rbx + PICTURE]
 xor r8d, r8d
.row:
 cvtsi2ss xmm0, r8d
 divss xmm0, [%$k]
 cvttss2si eax, xmm0
 add eax, r13d
 mov ecx, [rsi + 4]
 dec ecx
 cmp eax, ecx
 cmova eax, ecx
 imul eax, [rsi]
 lea r9, [rsi + rax * 4 + PICTURE]
 mov r10d, [rsi]
 dec r10d
 xor ecx, ecx
.dot:
 cvtsi2ss xmm0, ecx
 divss xmm0, [%$k]
 cvttss2si eax, xmm0
 add eax, r12d
 cmp eax, r10d
 cmova eax, r10d
 mov eax, [r9 + rax * 4]
 stosd
 inc ecx
 cmp ecx, SMALL_W
 jb .dot
 inc r8d
 cmp r8d, SMALL_H
 jb .row
 call_ free_, rsi
.give:
 xchg [small_new], rbx
 call_ free_, rbx           ; one that was never shown: the device knows nothing of it
 call_ changed, TP_WALL | TP_BAR
 leave_
endproc
; All of its island, but for the last gap
proc isle_wallpaper
 local %$r, 16
 begin
 ff [f_x], 5.0
 lf xmm0, 74.0
 call room
 jz .out
 xor eax, eax
 xchg [small_new], rax
 test rax, rax
 jz .same
 xchg [small], rax
 call_ wall_free, rax
.same:
 cmp dword [small_asked], 0
 jne .asked
 cmp dword [demo_on], 0
 jne .asked
 call wall_look
.asked:
 inset_ f_r, 0.0, 5.0, %$r
 mf xmm1, [%$r + 12], mul, 0.5
 mov rdx, [small]
 test rdx, rdx
 jz .empty
 call_ wall_fill, &%$r
 jmp .out
.empty:
 extern p_fill
 call_ p_fill, &%$r, _, &c_track
.out:
 ; Behind it are only 5, and the bar is going to add 14.
 ff [f_x], 70.0
 leave_
endproc

; --- the made-up day ---

proc wallpaper_demo
 begin
 call_ alloc, WALLS_size
 mov rbx, rax
 mov dword [rbx + WALLS.most], DEMO_WALLS
 mov [walls], rbx
 call_ wall_worker, rbx
 leave_
endproc
