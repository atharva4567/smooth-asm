; Listening to the clipboard and writing to it, on a thread of its own: programs may take their time to
; hand something over. What a password manager marks as secret is left alone.
%include "macros.inc"
%include "float.inc"
%include "model.inc"
%include "panel.inc"
%include "stash.inc"
extern alloc, scratch, free_, pool_drain, wlen, wcopy, wjoin, wkeep, wtwo, wint, wstarts, from_hbitmap, cfg_int
extern stash_now, stash_new, stash_push, stash_get, stash_touch, stash_remove, stash_load, stash_save, stash_utc, stash_is_white, stash_leaf
extern photo_begin, photo_decode, photo_save, grave_sweep, code_digits, code_end, note_say, note_expire, shot_id, shot_until, shot_shown

LONGEST equ 200000          ; more letters are not something to keep
MOST_FILES equ 500
; What the window of the thread is told
C_AFTER equ 0x8001          ; wParam: a timer, lParam: milliseconds
C_COPY equ 0x8002           ; wParam: number of an item
C_PASTE equ 0x8003          ; the same, lParam: the window it goes to
C_TEXT equ 0x8004           ; lParam: a text, which is freed
; Its timers
T_PASTE equ 1
T_SAVE equ 2
T_SHOT equ 3
T_CODE equ 4
T_TOAST equ 5

section .bss
global snip_at, shot_at, clip_win
alignb 8
clip_win: resq 1
snip_at: resq 1             ; GetTickCount64 when the keys for a screenshot were pressed; the module of the keys writes it
shot_at: resq 1             ; when a screenshot was offered last
sketch: resq 1              ; the item that a program for screenshots is still drawing on
paste_to: resq 1
paste_since: resq 1
paste_there: resq 1         ; since when that window has the keyboard
unsaved: resd 1
alignb 8
f_png: resd 1               ; names of formats, as numbers
f_exclude: resd 1
f_ignore: resd 1
f_history: resd 1

section .text
; Starts everything about what is copied. Once, on the thread of the window.
proc clips_begin
 begin
 cmp dword [demo_on], 0
 jne .out
 call photo_begin
 call_ spawn, &clip_thread, 0
.out:
 leave_
endproc
; Writes down what was not saved yet, before the program ends.
proc clips_end
 begin
 cmp dword [unsaved], 0
 je .out
 mov dword [unsaved], 0
 call stash_save
.out:
 leave_
endproc
; Timer ecx goes off in edx milliseconds. From any thread.
proc clip_after
 begin
 cmp ecx, T_SAVE
 jne .post
 mov dword [unsaved], 1
.post:
 mov rax, [clip_win]
 test rax, rax
 jz .out
 mov r8d, ecx
 mov r9d, edx
 inv PostMessageW, rax, C_AFTER, _, _
.out:
 leave_
endproc
; Item number rdx goes to the clipboard; ecx = 1: and into window r8, too. From any thread.
proc clip_send
 begin
 mov rax, [clip_win]
 test rax, rax
 jz .out
 mov r9, r8
 mov r8, rdx
 lea edx, [rcx + C_COPY]
 inv PostMessageW, rax, _, _, _
.out:
 leave_
endproc
; Text rcx goes to the clipboard. From any thread.
proc clip_text
 begin
 cmp qword [clip_win], 0
 je .out
 call wkeep
 inv PostMessageW, [clip_win], C_TEXT, 0, rax
.out:
 leave_
endproc

proc clip_thread
 local %$c, 72
 local %$msg, 48
 begin
%macro format_ 2
 lw rcx, %2
 inv RegisterClipboardFormatW, _
 mov [%1], eax
%endmacro
 format_ f_png, "PNG"
 format_ f_exclude, "ExcludeClipboardContentFromMonitorProcessing"
 format_ f_ignore, "Clipboard Viewer Ignore"
 format_ f_history, "CanIncludeInClipboardHistory"
 call stash_load
 lea rdi, [%$c]
 xor eax, eax
 mov ecx, 9
 rep stosq
 lea rax, [clip_window]
 mov [%$c + 8], rax
 lw rsi, "SmoothAsmClips"
 mov [%$c + 64], rsi
 inv GetModuleHandleW, 0
 mov [%$c + 24], rax
 mov rbx, rax
 inv RegisterClassW, &%$c
 mov r10, -3                ; a window that is only there for messages
 inv CreateWindowExW, 0, rsi, rsi, 0, 0, 0, 0, 0, &r10, 0, &rbx, 0
 test rax, rax
 jz .out
 mov [clip_win], rax
 inv AddClipboardFormatListener, rax
.next:
 call_ pool_drain, 0
 inv GetMessageW, &%$msg, 0, 0, 0
 test eax, eax
 jle .out
 inv DispatchMessageW, &%$msg
 jmp .next
.out:
 leave_
endproc
proc clip_window
 local %$msg, 48
 begin
 mov rbx, rcx
 mov esi, edx
 mov rdi, r8
 mov r12, r9
 cmp edx, 0x31d             ; WM_CLIPBOARDUPDATE
 je .update
 cmp edx, 0x113             ; WM_TIMER
 je .timer
 cmp edx, C_AFTER
 je .after
 cmp edx, C_COPY
 je .copy
 cmp edx, C_PASTE
 je .paste
 cmp edx, C_TEXT
 je .text
 inv DefWindowProcW, rcx, rdx, r8, r9
 jmp .out
.update:
 ; Of several in a row only the last is still there.
 inv PeekMessageW, &%$msg, rbx, 0x31d, 0x31d, 1
 test eax, eax
 jnz .update
 call clip_look
 jmp .done
.after:
 inv SetTimer, rbx, rdi, r12, 0
 jmp .done
.copy:
 call_ clip_copy, rdi
 jmp .done
.paste:
 call_ clip_paste, rdi, r12
 jmp .done
.text:
 call_ clip_put_text, r12
 call_ free_, r12
 jmp .done
.timer:
 inv KillTimer, rbx, rdi
 cmp edi, T_PASTE
 je .go_on
 cmp edi, T_SAVE
 je .save
 cmp edi, T_SHOT
 je .shot
 cmp edi, T_CODE
 je .code
 call note_expire
 jmp .done
.go_on:
 call clip_go_on
 jmp .done
.save:
 mov dword [unsaved], 0
 call stash_save
 call_ grave_sweep, 0
 jmp .done
.code:
 call code_end
 jmp .done
.shot:
 call shot_expire
.done:
 xor eax, eax
.out:
 leave_
endproc

; --- reading ---

; Opens the clipboard → eax: 1 when that worked. Whoever opens it closes it again, or no other program can use it.
proc clip_open_
 begin
 mov ebx, 8
.again:
 inv OpenClipboard, [clip_win]
 test eax, eax
 jnz .yes
 inv Sleep, 5               ; another program may be holding it for a moment
 dec ebx
 jnz .again
 xor eax, eax
 jmp .out
.yes:
 mov eax, 1
.out:
 leave_
endproc
; What the open clipboard has in format ecx → rax: until the end of the turn, zeros after it, or 0; edx: how many bytes
proc clip_bytes
 begin
 inv GetClipboardData, rcx
 test rax, rax
 jz .none
 mov rbx, rax
 inv GlobalSize, rbx
 cmp rax, 1 << 30
 ja .none
 mov rsi, rax
 inv GlobalLock, rbx
 test rax, rax
 jz .none
 mov r12, rax
 lea rcx, [rsi + 4]
 call scratch
 mov r13, rax
 mov rdi, rax
 mov rcx, rsi
 mov rdx, rsi
 mov rsi, r12
 rep movsb
 mov r12, rdx
 inv GlobalUnlock, rbx
 mov rax, r13
 mov edx, r12d
 jmp .out
.none:
 xor eax, eax
 xor edx, edx
.out:
 leave_
endproc
; Something was copied somewhere.
proc clip_look
 local %$pid
 local %$program
 local %$n
 begin
 lw rcx, "feeds.clipboard"
 call_ cfg_int, _, 1
 test eax, eax
 jz .out
 ; What we copied ourselves is already where it belongs. The program is asked for first: it may be gone
 ; once its picture has been read.
 mov dword [%$pid], 0
 inv GetClipboardOwner
 test rax, rax
 jz .owned
 inv GetWindowThreadProcessId, rax, &%$pid
 inv GetCurrentProcessId
 cmp eax, [%$pid]
 je .out
.owned:
 call_ clip_program, dword [%$pid]
 mov [%$program], rax
 call clip_open_
 test eax, eax
 jz .out
 xor r12d, r12d             ; what there is
 xor r13d, r13d             ; its kind; 3 for a PNG file, 4 for a bitmap
 inv IsClipboardFormatAvailable, dword [f_exclude]
 test eax, eax
 jnz .close
 inv IsClipboardFormatAvailable, dword [f_ignore]
 test eax, eax
 jnz .close
 inv IsClipboardFormatAvailable, dword [f_history]
 test eax, eax
 jz .allowed
 call_ clip_bytes, dword [f_history]
 test edx, edx
 jz .allowed
 cmp byte [rax], 0
 je .close
.allowed:
 inv IsClipboardFormatAvailable, CF_HDROP
 test eax, eax
 jz .no_files
 call clip_files
 mov r12, rax
 mov r13d, K_FILES
 jmp .close
.no_files:
 inv IsClipboardFormatAvailable, CF_UNICODETEXT
 test eax, eax
 jz .no_text
 call_ clip_bytes, CF_UNICODETEXT
 mov r12, rax
 mov r13d, K_TEXT
 jmp .close
.no_text:
 ; The usual bitmap knows nothing of transparency.
 inv IsClipboardFormatAvailable, dword [f_png]
 test eax, eax
 jz .no_png
 call_ clip_bytes, dword [f_png]
 cmp edx, 8
 jb .no_png
 mov rcx, [.png_start]
 cmp [rax], rcx
 jne .no_png
 mov r12, rax
 mov [%$n], rdx
 mov r13d, 3
 jmp .close
.no_png:
 inv IsClipboardFormatAvailable, CF_DIB
 test eax, eax
 jz .close
 call_ clip_bytes, CF_DIB
 mov r12, rax
 mov [%$n], rdx
 mov r13d, 4
.close:
 inv CloseClipboard
 test r12, r12
 jz .out
 cmp r13d, 3
 jae .picture
 cmp r13d, K_FILES
 je .keep
 call_ clip_worth, r12
 test eax, eax
 jz .out
 ; A code that was just offered is already there.
 mov rdx, [code_digits]
 test rdx, rdx
 jz .keep
 inv lstrcmpW, rdx, r12
 test eax, eax
 jz .out
.keep:
 call_ stash_new, r13, r12, 0
 mov rbx, rax
 call stash_utc
 call_ stash_push, rbx, rax
 mov qword [sketch], 0
 jmp .out
.picture:
 je .file
 call_ clip_dib, r12, dword [%$n]
 xor r12d, r12d
 jmp .made
.file:
 call_ photo_decode, r12, dword [%$n], 0
.made:
 test rax, rax
 jz .out
 mov rbx, rax
 call_ clip_keep, rbx, r12, dword [%$n], [%$program]
 call_ free_, rbx
.out:
 leave_
[section .rdata]
align 8
.png_start: db 0x89, "PNG", 13, 10, 26, 10
__?SECT?__
endproc
; eax: 1 when text rcx is worth keeping: not only space, and not endless
proc clip_worth
 begin
 mov rsi, rcx
 call wlen
 cmp rax, LONGEST
 jae .no
.next:
 movzx eax, word [rsi]
 test eax, eax
 jz .no
 add rsi, 2
 call stash_is_white
 je .next
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; The files on the open clipboard → rax: their paths, a zero after each and one more at the end; or 0
proc clip_files
 local %$list
 begin
 inv GetClipboardData, CF_HDROP
 test rax, rax
 jz .none
 mov rbx, rax
 inv DragQueryFileW, rbx, 0xffffffff, 0, 0
 cmp eax, MOST_FILES
 jbe .few
 mov eax, MOST_FILES
.few:
 mov r12d, eax
 test eax, eax
 jz .none
 mov r13d, 1                ; letters all of them need
 xor esi, esi
.measure:
 inv DragQueryFileW, rbx, rsi, 0, 0
 lea r13d, [r13 + rax + 1]
 inc esi
 cmp esi, r12d
 jb .measure
 lea ecx, [r13 * 2]
 call scratch
 mov [%$list], rax
 mov rdi, rax
 xor esi, esi
.copy:
 inv DragQueryFileW, rbx, rsi, rdi, r13
 test eax, eax
 jz .on                     ; an empty one would end the list
 lea rdi, [rdi + rax * 2 + 2]
 sub r13d, eax
 dec r13d
.on:
 inc esi
 cmp esi, r12d
 jb .copy
 mov rax, [%$list]
 cmp word [rax], 0
 jne .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; The picture in the edx bytes of a device-independent bitmap at rcx → rax: a picture, or 0. GDI converts every variant for us.
proc clip_dib
 local %$bmp
 begin
 mov rbx, rcx
 mov esi, edx
 cmp edx, 40
 jb .none
 cmp dword [rbx + BITMAPINFOHEADER.bi_size], 40
 jb .none
 mov r8d, [rbx + BITMAPINFOHEADER.bi_width]
 lea eax, [r8 - 1]
 cmp eax, 20000
 jae .none
 mov r9d, [rbx + BITMAPINFOHEADER.bi_height]
 mov eax, r9d
 neg eax
 cmovns r9d, eax
 lea eax, [r9 - 1]
 cmp eax, 20000
 jae .none
 ; Where the pixels begin
 movzx ecx, word [rbx + BITMAPINFOHEADER.bi_bit_count]
 cmp ecx, 8
 je .bits
 cmp ecx, 16
 je .bits
 cmp ecx, 24
 je .bits
 cmp ecx, 32
 jne .none
.bits:
 mov edi, [rbx + BITMAPINFOHEADER.bi_clr_used]
 cmp edi, 256
 jbe .used
 mov edi, 256
.used:
 cmp ecx, 8
 jne .colours
 test edi, edi
 jnz .colours
 mov edi, 256
.colours:
 shl edi, 2
 cmp dword [rbx + BITMAPINFOHEADER.bi_size], 40
 jne .start
 cmp dword [rbx + BITMAPINFOHEADER.bi_compression], 3
 jne .start
 add edi, 12                ; masks of the colours
.start:
 mov eax, [rbx + BITMAPINFOHEADER.bi_size]
 add rdi, rax
 imul r8d, ecx
 add r8d, 31
 shr r8d, 5
 shl r8d, 2
 imul r8, r9
 add r8, rdi
 cmp r8, rsi
 ja .none
 inv GetDC, 0
 mov r12, rax
 lea r9, [rbx + rdi]
 inv CreateDIBitmap, r12, rbx, 4, _, rbx, 0
 mov [%$bmp], rax
 inv ReleaseDC, 0, r12
 cmp qword [%$bmp], 0
 je .none
 call_ from_hbitmap, [%$bmp]
 mov rbx, rax
 inv DeleteObject, [%$bmp]
 test rbx, rbx
 jz .none
 mov ecx, [rbx]
 imul ecx, [rbx + 4]
 lea rdx, [rbx + PICTURE]
.solid:
 mov byte [rdx + rcx * 4 - 1], 255
 dec ecx
 jnz .solid
 mov rax, rbx
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc

; The program of process ecx → rax: its path, or an empty text
proc clip_program
 local %$n
 begin
 mov ebx, ecx
 call_ scratch, 2048
 mov rsi, rax
 test ebx, ebx
 jz .out
 inv OpenProcess, 0x1000, 0, rbx
 test rax, rax
 jz .out
 mov rbx, rax
 mov dword [%$n], 1000
 inv QueryFullProcessImageNameW, rbx, 0, rsi, &%$n
 inv CloseHandle, rbx
.out:
 mov rax, rsi
 leave_
endproc
; eax: 1 when program rcx takes screenshots. Windows does some of it through helpers; for those the keys count, edx = 1: when they were
; pressed a moment ago.
proc clip_is_shot
 begin
 mov r12d, edx
 mov edx, -1
 call stash_leaf
 mov rbx, rax
 call_ wlen, rbx
 inv CharLowerBuffW, rbx, rax
 lea rsi, [.takers]
.taker:
 cmp word [rsi], 0
 je .helpers
 call_ wstarts, rbx, rsi
 test eax, eax
 jnz .yes
 call .on
 jmp .taker
.helpers:
 test r12d, r12d
 jz .no
 cmp word [rbx], 0
 je .yes
 lea rsi, [.helping]
.helper:
 cmp word [rsi], 0
 je .no
 call_ wstarts, rbx, rsi
 test eax, eax
 jnz .yes
 call .on
 jmp .helper
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
.on:
 mov rcx, rsi
 call wlen
 lea rsi, [rsi + rax * 2 + 2]
 ret
[section .rdata]
align 2
%macro names_ 1-*
%rep %0
 dw __utf16__(%1), 0
%rotate 1
%endrep
%endmacro
.takers: names_ "snippingtool", "screenclippinghost", "screensketch", "sharex", "greenshot", "lightshot", "flameshot", "picpick"
 names_ "snagit", "snipaste", "pixpin", "ksnip", "gyazo", "monosnap", "fscapture", "winsnap"
 dw 0
.helping: names_ "explorer.exe", "csrss.exe", "svchost.exe", "dllhost.exe", "shellexperiencehost.exe", "applicationframehost.exe"
 dw 0
__?SECT?__
endproc
; eax: 1 when the keys for a screenshot were pressed within the last minute
clip_snipped:
 sub rsp, 40
 extern __imp_GetTickCount64
 call [__imp_GetTickCount64]
 add rsp, 40
 mov rcx, [snip_at]
 test rcx, rcx
 jz .no
 sub rax, rcx
 cmp rax, 61000
 jae .no
 mov eax, 1
 ret
.no:
 xor eax, eax
 ret

; Keeps picture rcx, whose file is r8d bytes at rdx (0: there is none yet), copied by program r9. It gets a name that says something wherever it
; is dragged to, in a folder of its own, named after its pixels, so that copying it twice keeps it once.
proc clip_keep
 local %$file
 local %$n
 local %$from
 local %$shot
 local %$editing
 local %$pid
 local %$info, 40
 begin
 mov rbx, rcx
 mov [%$file], rdx
 mov [%$n], r8
 mov [%$from], r9
 call clip_snipped
 call_ clip_is_shot, [%$from], rax
 mov [%$shot], eax
 call_ clip_path, rbx, rax
 test rax, rax
 jz .out
 mov rsi, rax
 inv GetFileAttributesExW, rsi, 0, &%$info
 test eax, eax
 jnz .there
 cmp qword [%$file], 0
 je .encode
 call_ file_write, rsi, [%$file], dword [%$n]
 jmp .written
.encode:
 call_ photo_save, rbx, rsi
.written:
 test eax, eax
 jz .out
 inv GetFileAttributesExW, rsi, 0, &%$info
 test eax, eax
 jz .out
.there:
 call_ stash_new, K_IMAGE, rsi, 0
 mov rdi, rax
 mov eax, [rbx]
 mov [rdi + ITEM.w], eax
 mov eax, [rbx + 4]
 mov [rdi + ITEM.h], eax
 mov eax, [%$shot]
 mov [rdi + ITEM.shot], eax
 mov eax, [%$info + 32]
 mov [rdi + ITEM.bytes], rax
 ; Its editor copies after every stroke. Only the last version is worth keeping.
 mov dword [%$editing], 0
 test dword [%$shot], 1
 jz .push
 mov dword [%$pid], 0
 inv GetForegroundWindow
 inv GetWindowThreadProcessId, rax, &%$pid
 call_ clip_program, dword [%$pid]
 call_ clip_is_shot, rax, 0
 mov [%$editing], eax
 test eax, eax
 jz .push
 mov rcx, [sketch]
 test rcx, rcx
 jz .push
 mov rdx, [stash_now]
 test rdx, rdx
 jz .push
 mov rdx, [rdx + LIST.at]
 cmp [rdx + ITEM.id], rcx
 jne .push
 cmp dword [rdx + ITEM.pinned], 0
 jne .push
 inv lstrcmpW, [rdx + ITEM.text], rsi
 test eax, eax
 jz .push
 call_ stash_remove, [sketch]
.push:
 mov qword [sketch], 0
 call stash_utc
 call_ stash_push, rdi, rax
 mov rcx, [rax + ITEM.id]
 cmp dword [%$editing], 0
 je .offer
 mov [sketch], rcx
 jmp .out
.offer:
 cmp dword [%$shot], 0
 je .out
 call shot_offer
.out:
 leave_
endproc
; Where picture rcx is or will be kept, edx: 1 for a screenshot → rax, or 0
proc clip_path
 local %$find, 600
 local %$t, 16
 begin
 mov rbx, rcx
 mov r12d, edx
 lw rcx, "stash"
 call own_file
 mov rsi, rax
 inv CreateDirectoryW, rsi, 0
 call_ clip_sum, rbx
 mov rdi, rax
 call_ scratch, 48
 mov r13, rax
 mov word [rax], '\'
 mov ecx, 16
 lea r8, [.digits]
.digit:
 mov eax, edi
 and eax, 15
 movzx eax, byte [r8 + rax]
 mov [r13 + rcx * 2], ax
 shr rdi, 4
 dec ecx
 jnz .digit
 mov dword [r13 + 34], '\'
 call_ wjoin, rsi, r13
 mov rsi, rax
 ; It may be there already.
 lw rdx, "*.png"
 call_ wjoin, rsi
 inv FindFirstFileW, rax, &%$find
 cmp rax, -1
 je .new
 inv FindClose, rax
 call_ wjoin, rsi, &%$find + 44
 jmp .out
.new:
 inv CreateDirectoryW, rsi, 0
 inv GetLocalTime, &%$t
 call_ scratch, 128
 mov rdi, rax
 lw rdx, "Picture "
 test r12d, r12d
 jz .named
 lw rdx, "Screenshot "
.named:
 call_ wcopy, rdi
 movzx edx, word [%$t]
 call_ wint, rax
%macro part_ 2
 mov word [rax], %1
 lea rcx, [rax + 2]
 movzx edx, word [%$t + %2]
 call wtwo
%endmacro
 part_ '-', 2
 part_ '-', 6
 part_ ' ', 8
 movzx edx, word [%$t + 10]
 call_ wtwo, rax
 movzx edx, word [%$t + 12]
 call_ wtwo, rax
 lw rdx, ".png"
 call_ wcopy, rax
 call_ wjoin, rsi, rdi
.out:
 leave_
[section .rdata]
.digits: db "0123456789abcdef"
__?SECT?__
endproc
; A number that says which picture rcx is → rax
clip_sum:
 mov eax, [rcx]
 mov edx, [rcx + 4]
 mov r8d, eax
 imul r8, rdx
 shr r8, 1
 imul rax, rax, 31
 add rax, rdx
 mov r9, 0x517cc1b727220a95
 add rcx, PICTURE
.next:
 test r8, r8
 jz .out
 rol rax, 5
 xor rax, [rcx]
 imul rax, r9
 add rcx, 8
 dec r8
 jmp .next
.out:
 ret

; --- a screenshot on offer ---

; Offers item rcx in the pill.
proc shot_offer
 begin
 mov rbx, rcx
 lw rcx, "alerts.shots"
 call_ cfg_int, _, 1
 test eax, eax
 jz .out
 call note_patience
 mov esi, eax
 inv GetTickCount64
 mov [shot_at], rax
 add rax, rsi
 mov [shot_until], rax
 mov [shot_id], rbx
 call_ clip_after, T_SHOT, rsi
 call_ changed, TP_NOTES | TP_BAR
.out:
 leave_
endproc
extern note_patience
; Its time is up, unless somebody is looking at it.
proc shot_expire
 begin
 cmp qword [shot_id], 0
 je .out
 cmp dword [shot_shown], 0
 je .gone
 add qword [shot_until], 2500
 call_ clip_after, T_SHOT, 2500
 jmp .out
.gone:
 mov qword [shot_id], 0
 call_ changed, TP_NOTES | TP_BAR
.out:
 leave_
endproc

; --- writing ---

; r8d bytes at rdx go to the open clipboard as format ecx → eax: 1 when it took them
proc clip_set
 begin
 mov r12d, ecx
 mov rsi, rdx
 mov ebx, r8d
 inv GlobalAlloc, GMEM_MOVEABLE, rbx
 test rax, rax
 jz .out
 mov r13, rax
 inv GlobalLock, r13
 test rax, rax
 jz .free
 mov rdi, rax
 mov ecx, ebx
 rep movsb
 inv GlobalUnlock, r13
 inv SetClipboardData, r12, r13
 test rax, rax
 jz .free
 mov eax, 1                 ; from here on it belongs to the clipboard
 jmp .out
.free:
 inv GlobalFree, r13
 xor eax, eax
.out:
 leave_
endproc
; Text rcx → eax: 1 when it is on the clipboard
proc clip_put_text
 begin
 mov rsi, rcx
 call_ wlen, rsi
 lea ebx, [rax * 2 + 2]
 call clip_open_
 test eax, eax
 jz .out
 inv EmptyClipboard
 call_ clip_set, CF_UNICODETEXT, rsi, rbx
 mov ebx, eax
 inv CloseClipboard
 mov eax, ebx
.out:
 leave_
endproc
; Item rcx → eax: 1 when it is on the clipboard. Says so when it is no longer there.
proc clip_put
 local %$n
 local %$dib
 begin
 mov rbx, rcx
 mov eax, [rbx + ITEM.kind]
 cmp eax, K_FILES
 je .files
 cmp eax, K_IMAGE
 je .image
 call_ clip_put_text, [rbx + ITEM.text]
 jmp .out
.files:
 ; DROPFILES: names start at 20, they are UTF-16, and a second zero ends them.
 mov rcx, [rbx + ITEM.len]
 lea rcx, [rcx * 2 + 32]
 call scratch
 mov r12, rax
 mov dword [rax], 20
 mov dword [rax + 16], 1
 lea rdi, [rax + 20]
 mov rsi, [rbx + ITEM.text]
.file:
 cmp word [rsi], 0
 je .filed
 inv GetFileAttributesW, rsi
 mov r13d, eax
 call_ wlen, rsi
 lea rcx, [rax + 1]
 cmp r13d, -1
 je .gone
 rep movsw
 jmp .file
.gone:
 lea rsi, [rsi + rcx * 2]
 jmp .file
.filed:
 sub rdi, r12
 cmp edi, 20
 je .missing
 call clip_open_
 test eax, eax
 jz .out
 inv EmptyClipboard
 lea r8d, [rdi + 2]
 call_ clip_set, CF_HDROP, r12, _
 jmp .close
.image:
 call_ file_read, [rbx + ITEM.text], &%$n
 test rax, rax
 jz .missing
 mov rsi, rax
 call_ photo_decode, rsi, dword [%$n], 0
 mov [%$dib], rax
 test rax, rax
 jz .plain
 mov rdi, rax
 call_ clip_as_dib, rdi
 mov [%$dib], rax
 mov r12d, edx
 call_ free_, rdi
.plain:
 call clip_open_
 test eax, eax
 jz .out
 inv EmptyClipboard
 ; Both, because half of all programs know only one of them.
 cmp qword [%$dib], 0
 je .png
 call_ clip_set, CF_DIB, [%$dib], r12
.png:
 call_ clip_set, dword [f_png], rsi, dword [%$n]
.close:
 mov ebx, eax
 inv CloseClipboard
 mov eax, ebx
 jmp .out
.missing:
 lw rdx, "The file was moved or deleted"
 lw rcx, "It is no longer there"
 call note_say
 xor eax, eax
.out:
 leave_
endproc
; Picture rcx on white paper, from the bottom row up → rax: until the end of the turn, edx: how many bytes
proc clip_as_dib
 begin
 mov rbx, rcx
 mov r12d, [rbx]
 mov r13d, [rbx + 4]
 mov eax, r12d
 imul eax, r13d
 lea r14d, [rax * 4 + 40]
 call_ scratch, r14
 mov dword [rax], 40
 mov [rax + 4], r12d
 mov [rax + 8], r13d
 mov dword [rax + 12], 1 | 32 << 16
 lea rdi, [rax + 40]
 mov r8d, r12d
 shl r8d, 2                 ; a row
.row:
 dec r13d
 js .out
 mov esi, r13d
 imul rsi, r8
 lea rsi, [rbx + rsi + PICTURE]
 mov ecx, r12d
.pixel:
 ; What is not covered shows the paper.
 movd xmm0, dword [rsi]
 movd xmm1, dword [.white]
 movzx edx, byte [rsi + 3]
 xor edx, 255
 imul edx, edx, 0x010101
 movd xmm2, edx
 paddusb xmm0, xmm2
 por xmm0, xmm1
 movd [rdi], xmm0
 add rsi, 4
 add rdi, 4
 dec ecx
 jnz .pixel
 jmp .row
.out:
 mov edx, r14d
 leave_
[section .rdata]
align 4
.white: dd 0xff000000
__?SECT?__
endproc

; --- using it ---

; Item number rcx to the clipboard, and to the top of the list.
proc clip_copy
 begin
 mov rsi, rcx
 call stash_get
 test rax, rax
 jz .out
 call_ clip_put, rax
 test eax, eax
 jz .out
 call_ stash_touch, rsi
 lw rdx, ""
 lw rcx, "Copied"
 call note_say
.out:
 leave_
endproc
; Item number rcx to the clipboard, back to window rdx, and Ctrl+V there.
proc clip_paste
 local %$pid
 begin
 mov rsi, rcx
 mov rbx, rdx
 inv IsWindow, rbx
 test eax, eax
 jz .copy
 mov dword [%$pid], 0
 inv GetWindowThreadProcessId, rbx, &%$pid
 mov edi, [%$pid]
 test edi, edi
 jz .copy
 inv GetShellWindow
 inv GetWindowThreadProcessId, rax, &%$pid
 cmp edi, [%$pid]
 je .copy
 ; Windows does not pass keys on to a program that may do more than we may.
 call_ clip_elevated, rdi
 test eax, eax
 jz .go
 inv GetCurrentProcessId
 cmp eax, edi
 je .copy
 call_ clip_elevated, rax
 test eax, eax
 jnz .go
.copy:
 call_ clip_copy, rsi
 jmp .out
.go:
 call_ stash_get, rsi
 test rax, rax
 jz .out
 call_ clip_put, rax
 test eax, eax
 jz .out
 call_ stash_touch, rsi
 call_ clip_front, rbx
 mov [paste_to], rbx
 mov qword [paste_there], 0
 inv GetTickCount64
 mov [paste_since], rax
 inv SetTimer, [clip_win], T_PASTE, 12, 0
.out:
 leave_
endproc
; Gives window rcx the keyboard.
proc clip_front
 local %$in, 40
 begin
 mov rbx, rcx
 inv IsIconic, rbx
 test eax, eax
 jz .front
 inv ShowWindowAsync, rbx, 9
.front:
 ; Windows grants this to whoever sent the last input, so one that means nothing is sent.
 lea rdi, [%$in]
 xor eax, eax
 mov ecx, 5
 rep stosq
 inv SendInput, 1, &%$in, 40
 inv GetLastActivePopup, rbx
 inv SetForegroundWindow, rax
 leave_
endproc
; The next step on the way. It waits for the keys that chose it to be released: an Enter that is still down
; would repeat in the other window, and in a chat that sends the message.
proc clip_go_on
 begin
 mov rbx, [paste_to]
 test rbx, rbx
 jz .out
 inv GetTickCount64
 mov rsi, rax
 sub rax, [paste_since]
 cmp rax, 3000
 ja .late
 inv IsWindow, rbx
 test eax, eax
 jz .late
 inv GetForegroundWindow
 cmp rax, rbx
 jne .away
 call clip_busy
 test eax, eax
 jnz .again
 ; The window needs a moment to give the keyboard to the field that had it.
 cmp qword [paste_there], 0
 jne .since
 mov [paste_there], rsi
.since:
 sub rsi, [paste_there]
 cmp rsi, 30
 jb .again
 mov qword [paste_to], 0
 call clip_keys
 jmp .out
.away:
 mov qword [paste_there], 0
.again:
 inv SetTimer, [clip_win], T_PASTE, 12, 0
 jmp .out
.late:
 mov qword [paste_to], 0
 lw rdx, "Ctrl+V puts it where you want it"
 lw rcx, "Copied"
 call note_say
.out:
 leave_
endproc
; eax: 1 while a key is down that would turn Ctrl+V into something else, or Enter, which would repeat
proc clip_busy
 begin
 lea rsi, [.keys]
.next:
 movzx ecx, byte [rsi]
 xor eax, eax
 test ecx, ecx
 jz .out
 inc rsi
 inv GetAsyncKeyState, rcx
 test ax, ax
 jns .next
 mov eax, 1
.out:
 leave_
[section .rdata]
.keys: db VK_LWIN, VK_RWIN, VK_SHIFT, VK_CONTROL, VK_MENU, VK_RETURN, 'V', 0
__?SECT?__
endproc
; Presses Ctrl+V.
proc clip_keys
 local %$in, 40 * 4
 begin
 lea rdi, [%$in]
 xor eax, eax
 mov ecx, 20
 rep stosq
 lea rdi, [%$in]
 lea rsi, [.keys]
 mov ecx, 4
.next:
 mov dword [rdi + INPUT.type_], 1
 movzx eax, byte [rsi]
 mov [rdi + INPUT.anonymous + KEYBDINPUT.w_vk], ax
 movzx eax, byte [rsi + 1]
 mov [rdi + INPUT.anonymous + KEYBDINPUT.dw_flags], eax
 add rsi, 2
 add rdi, 40
 dec ecx
 jnz .next
 inv SendInput, 4, &%$in, 40
 leave_
[section .rdata]
.keys: db VK_CONTROL, 0, 'V', 0, 'V', 2, VK_CONTROL, 2
__?SECT?__
endproc
; eax: 1 when process ecx runs as administrator. One we may not even ask counts as that.
proc clip_elevated
 local %$t
 local %$e
 local %$n
 begin
 mov dword [%$e], 1
 mov qword [%$t], 0
 inv OpenProcess, 0x1000, 0, rcx
 test rax, rax
 jz .out
 mov rbx, rax
 inv OpenProcessToken, rbx, 8, &%$t
 test eax, eax
 jz .shut
 inv GetTokenInformation, [%$t], 20, &%$e, 4, &%$n
 test eax, eax
 jnz .token
 mov dword [%$e], 1
.token:
 inv CloseHandle, [%$t]
.shut:
 inv CloseHandle, rbx
.out:
 xor eax, eax
 cmp dword [%$e], 0
 setne al
 leave_
endproc
