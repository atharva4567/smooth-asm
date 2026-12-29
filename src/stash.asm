; What was copied, newest first: texts, files, pictures, codes from messages. Any thread may read the
; list; who changes it holds `stash_lock` and puts a new list in place of the old one.
;
; All of it is private: it is written to the folder of this program and goes nowhere else.
%include "macros.inc"
%include "float.inc"
%include "model.inc"
%include "panel.inc"
%include "stash.inc"
extern alloc, free_, scratch, wkeep, wlen, wcopy, wjoin, wsame, wstarts, wint, fold, bytes
extern grave_add, photo_load, clip_after, shot_look, pool_mark, pool_drain

; How many are kept, not counting pinned ones, and how much all of them may take
MOST_PICTURES equ 60
MOST_OTHERS equ 150
PICTURE_BYTES equ 400000000
TEXT_LETTERS equ 1500000
MOST_LOADED equ 4096
FIELDS equ 10

section .bss
global stash_now, stash_n, stash_turn
alignb 8
stash_now: resq 1           ; LIST of ITEMs, or 0
stash_lock: resq 1
save_lock: resq 1
stash_last: resq 1          ; the number given last
stash_n: resd 1
stash_turn: resd 1          ; one more after every change

section .text
; Zero flag: letter eax is some kind of space. Changes nothing else.
global stash_is_white
stash_is_white:
 cmp eax, 32
 je .yes
 ja .far
 cmp eax, 9
 jb .no
 cmp eax, 13
 jbe .yes
 jmp .no
.far:
 cmp eax, 0x85
 je .yes
 cmp eax, 0xA0
 je .yes
 cmp eax, 0x1680
 je .yes
 cmp eax, 0x2000
 jb .no
 cmp eax, 0x200A
 jbe .yes
 cmp eax, 0x2028
 je .yes
 cmp eax, 0x2029
 je .yes
 cmp eax, 0x202F
 je .yes
 cmp eax, 0x205F
 je .yes
 cmp eax, 0x3000
 je .yes
.no:
 test rsp, rsp
 ret
.yes:
 cmp eax, eax
 ret
; Seconds since 1970, UTC → rax
proc stash_utc
 local %$t
 begin
 inv GetSystemTimeAsFileTime, &%$t
 mov rax, [%$t]
 xor edx, edx
 mov ecx, 10000000
 div rcx
 mov rcx, 11644473600
 sub rax, rcx
 leave_
endproc
; How long ago moment rcx was, in a word or two → rax
proc stash_ago
 begin
 mov rbx, rcx
 call stash_utc
 sub rax, rbx
 jns .past
 xor eax, eax
.past:
 mov rbx, rax
 cmp rbx, 60
 jae .minutes
 lw rax, "now"
 jmp .out
.minutes:
 mov ecx, 60
 lw rsi, " min"
 cmp rbx, 3600
 jb .count
 mov ecx, 3600
 lw rsi, " h"
 cmp rbx, 86400
 jb .count
 mov ecx, 86400
 lw rsi, " days"
 cmp rbx, 2 * 86400
 jae .count
 lw rsi, " day"
.count:
 mov rax, rbx
 xor edx, edx
 div rcx
 mov rdi, rax
 call_ scratch, 80
 mov rbx, rax
 call_ wint, rbx, rdi
 call_ wcopy, rax, rsi
 mov rax, rbx
.out:
 leave_
endproc
; rcx bytes in a few letters → rax
proc stash_size_text
 begin
 mov rbx, rcx
 cmp rbx, 1000000
 jae .large
 call_ scratch, 64
 mov rsi, rax
 lea rdx, [rbx + 512]
 shr rdx, 10
 call_ wint, rsi, rdx
 lw rdx, " KB"
 call_ wcopy, rax
 mov rax, rsi
 jmp .out
.large:
 call_ bytes, rbx
.out:
 leave_
endproc

; --- what an item is called ---

; Zero flag: letter ax is a stroke between folders.
is_stroke:
 cmp ax, '\'
 je .out
 cmp ax, '/'
.out:
 ret
; The last part of path rcx, edx letters of it (-1: all) → rax
proc stash_leaf
 begin
 mov rbx, rcx
 mov esi, edx
 test esi, esi
 jns .end
 call wlen
 mov esi, eax
.end:
 test esi, esi
 jz .cut
 mov ax, [rbx + rsi * 2 - 2]
 call is_stroke
 jne .cut
 dec esi
 jmp .end
.cut:
 mov edi, esi
.begin:
 test edi, edi
 jz .copy
 mov ax, [rbx + rdi * 2 - 2]
 call is_stroke
 je .copy
 dec edi
 jmp .begin
.copy:
 sub esi, edi
 lea ecx, [rsi * 2 + 2]
 call scratch
 mov ecx, esi
 lea rsi, [rbx + rdi * 2]
 mov rdi, rax
 rep movsw
 leave_
endproc
; Is file rcx a picture, by its name? → eax
proc stash_is_picture
 begin
 mov rbx, rcx
 call wlen
 lea rsi, [rbx + rax * 2]
.back:
 cmp rsi, rbx
 je .no
 sub rsi, 2
 mov ax, [rsi]
 call is_stroke
 je .no
 cmp ax, '.'
 jne .back
 add rsi, 2
 lea rdi, [.kinds]
.kind:
 cmp word [rdi], 0
 je .no
 inv lstrcmpiW, rsi, rdi
 test eax, eax
 jz .yes
 add rdi, 10
 jmp .kind
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
[section .rdata]
align 2
.kinds:
%macro kinds_ 1-*
%rep %0
%%a%1: dw __utf16__(%str(%1))
 times 10 - ($ - %%a%1) db 0
%rotate 1
%endrep
%endmacro
 kinds_ png, jpg, jpeg, gif, webp, bmp, tif, tiff, heic, avif, ico
 dw 0
__?SECT?__
endproc
; Digits rcx in two halves, the way one reads them out → rax
proc stash_spaced
 begin
 mov rbx, rcx
 call wlen
 mov rsi, rax
 cmp esi, 5
 jb .same
 call_ wfind_any, rbx
 test eax, eax
 jnz .same
 lea ecx, [rsi * 2 + 4]
 call scratch
 mov rdx, rax
 mov ecx, esi
 shr ecx, 1
 mov rdi, rax
 mov r8d, esi
 mov rsi, rbx
 sub r8d, ecx
 rep movsw
 mov ax, ' '
 stosw
 mov ecx, r8d
 rep movsw
 mov rax, rdx
 jmp .out
.same:
 mov rax, rbx
.out:
 leave_
; eax: 1 when there is already something between them
wfind_any:
 xor eax, eax
.look:
 cmp word [rcx], 0
 je .end
 cmp word [rcx], '-'
 je .there
 cmp word [rcx], ' '
 je .there
 add rcx, 2
 jmp .look
.there:
 inc eax
.end:
 ret
endproc

; The text of item rcx in one line, not more than 400 letters → rax
proc stash_one_line
 begin
 mov rsi, [rcx + ITEM.text]
 call_ scratch, 820
 mov rdi, rax
 mov rbx, rax
 ; What stands in front does not count.
.front:
 movzx eax, word [rsi]
 test eax, eax
 jz .end
 call stash_is_white
 jne .words
 add rsi, 2
 jmp .front
.words:
 mov ecx, 400               ; somebody may have copied a book
 xor edx, edx               ; a space is due
.next:
 movzx eax, word [rsi]
 test eax, eax
 jz .end
 add rsi, 2
 call stash_is_white
 jne .letter
 mov edx, 1
 jmp .on
.letter:
 test edx, edx
 jz .put
 mov word [rdi], ' '
 add rdi, 2
 xor edx, edx
.put:
 stosw
.on:
 dec ecx
 jnz .next
.end:
 mov word [rdi], 0
 mov rax, rbx
 leave_
endproc
; Finds out what item rcx is called, and a few words more about it.
proc stash_describe
 begin
 mov rbx, rcx
 mov eax, [rbx + ITEM.kind]
 cmp eax, K_IMAGE
 je .image
 cmp eax, K_CODE
 je .code
 cmp eax, K_FILES
 je .files
 mov rcx, [rbx + ITEM.link]
 test rcx, rcx
 jnz .link
 call_ stash_one_line, rbx
 jmp .title
.link:
 mov edx, '/'
 call wfind
 lea rsi, [rax + 4]
.www:
 lw rdx, "www."
 call_ wstarts, rsi
 test eax, eax
 jz .bare
 add rsi, 8
 jmp .www
.bare:
 call_ wlen, rsi
 mov rdi, rax
.tail:
 test edi, edi
 jz .cut
 cmp word [rsi + rdi * 2 - 2], '/'
 jne .cut
 dec edi
 jmp .tail
.cut:
 lea ecx, [rdi * 2 + 2]
 call scratch
 mov ecx, edi
 mov rdi, rax
 rep movsw
 jmp .title
.image:
 lw rax, "Picture"
 cmp dword [rbx + ITEM.shot], 0
 je .title
 lw rax, "Screenshot"
 jmp .title
.code:
 call_ stash_spaced, [rbx + ITEM.text]
 jmp .title
.files:
 mov edx, -1
 call_ stash_leaf, [rbx + ITEM.text]
 cmp dword [rbx + ITEM.files], 1
 jbe .title
 mov rsi, rax
 call_ wlen, rsi
 lea ecx, [rax * 2 + 40]
 call scratch
 mov rdi, rax
 call_ wcopy, rdi, rsi
 lw rdx, " +"
 call_ wcopy, rax
 mov edx, [rbx + ITEM.files]
 dec edx
 call_ wint, rax, rdx
 mov rax, rdi
.title:
 call_ wkeep, rax
 mov rsi, rax
 call_ grave_add, [rbx + ITEM.title], 0
 mov [rbx + ITEM.title], rsi
 call_ stash_about, rbx
 call_ wkeep, rax
 mov rsi, rax
 call_ grave_add, [rbx + ITEM.about], 0
 mov [rbx + ITEM.about], rsi
 leave_
endproc
extern wfind
proc stash_about
 begin
 mov rbx, rcx
 call_ scratch, 128
 mov rdi, rax
 mov word [rdi], 0
 mov eax, [rbx + ITEM.kind]
 cmp eax, K_IMAGE
 je .image
 cmp eax, K_CODE
 je .code
 cmp eax, K_FILES
 je .files
 cmp qword [rbx + ITEM.link], 0
 jne .same
 mov rsi, [rbx + ITEM.text]
 xor ecx, ecx
.letter:
 movzx eax, word [rsi]
 test eax, eax
 jz .counted
 add rsi, 2
 call stash_is_white
 je .letter
 and eax, 0xfc00
 cmp eax, 0xdc00            ; the second half of a pair
 je .letter
 inc ecx
 jmp .letter
.counted:
 cmp ecx, 60
 jbe .same
 call_ wint, rdi, rcx
 lw rdx, " characters"
 call_ wcopy, rax
 jmp .same
.image:
 mov edx, [rbx + ITEM.w]
 test edx, edx
 jz .same
 call_ wint, rdi, rdx
 lw rdx, " × "
 call_ wcopy, rax
 mov edx, [rbx + ITEM.h]
 call_ wint, rax, rdx
 jmp .same
.code:
 lw rcx, "Code from "
 call_ wjoin, _, [rbx + ITEM.from]
 jmp .out
.files:
 ; The folder it is in
 mov rcx, [rbx + ITEM.text]
 call wlen
 mov rcx, [rbx + ITEM.text]
.back:
 test eax, eax
 jz .same
 cmp word [rcx + rax * 2 - 2], '\'
 je .folder
 cmp word [rcx + rax * 2 - 2], '/'
 je .folder
 dec eax
 jmp .back
.folder:
 lea edx, [rax - 1]
 call stash_leaf
 jmp .out
.same:
 mov rax, rdi
.out:
 leave_
endproc

; --- one item ---

; A new item of kind ecx with text rdx (see ITEM.text) and sender r8 or 0 → rax. It is not in the list yet.
proc stash_new
 begin
 mov r12d, ecx
 mov rsi, rdx
 mov r13, r8
 call_ alloc, ITEM_size
 mov rbx, rax
 mov [rbx + ITEM.kind], r12d
 mov dword [rbx + ITEM.rgb], -1
 cmp r12d, K_FILES
 je .files
 call_ wlen, rsi
 jmp .length
.files:
 xor eax, eax
.file:
 cmp word [rsi + rax * 2], 0
 je .length
 inc dword [rbx + ITEM.files]
.part:
 inc eax
 cmp word [rsi + rax * 2], 0
 jne .part
 inc eax
 jmp .file
.length:
 mov [rbx + ITEM.len], rax
 mov rdi, rax
 lea rcx, [rax * 2 + 2]
 call alloc
 mov [rbx + ITEM.text], rax
 lea rcx, [rdi + 1]
 mov rdi, rax
 rep movsw
 test r13, r13
 jnz .from
 lw r13, ""
.from:
 call_ wkeep, r13
 mov [rbx + ITEM.from], rax
 cmp r12d, K_IMAGE
 je .image
 cmp r12d, K_FILES
 je .icons
 cmp r12d, K_TEXT
 jne .out
 call_ stash_look, rbx
 jmp .out
.image:
 mov rcx, [rbx + ITEM.text]
 jmp .face
.icons:
 mov rsi, [rbx + ITEM.text]
 lea rdi, [rbx + ITEM.icons]
 xor r14d, r14d
 xor r15d, r15d             ; the first one that is a picture
.icon:
 cmp word [rsi], 0
 je .faced
 cmp r14d, MOST_ICONS
 jae .looked
 mov [rdi + PHOTO.path], rsi
 mov dword [rdi + PHOTO.how], P_ICON
 mov dword [rdi + PHOTO.tell], TP_LISTS
 add rdi, PHOTO_size
.looked:
 inc r14d
 test r15, r15
 jnz .step
 call_ stash_is_picture, rsi
 test eax, eax
 cmovnz r15, rsi
.step:
 call_ wlen, rsi
 lea rsi, [rsi + rax * 2 + 2]
 jmp .icon
.faced:
 mov rcx, r15
 test rcx, rcx
 jz .out
.face:
 mov [rbx + ITEM.small + PHOTO.path], rcx
 mov [rbx + ITEM.big + PHOTO.path], rcx
 mov dword [rbx + ITEM.big + PHOTO.how], P_LARGE
 mov dword [rbx + ITEM.small + PHOTO.tell], TP_LISTS
 mov dword [rbx + ITEM.big + PHOTO.tell], TP_LISTS | TP_NOTES
.out:
 mov rax, rbx
 leave_
endproc
; Is the text of item rcx just an address, or a colour like #7aa2f7?
proc stash_look
 begin
 mov rbx, rcx
 mov rsi, [rbx + ITEM.text]
.front:
 movzx eax, word [rsi]
 test eax, eax
 jz .out
 call stash_is_white
 jne .word
 add rsi, 2
 jmp .front
.word:
 xor edi, edi
.letter:
 movzx eax, word [rsi + rdi * 2]
 test eax, eax
 jz .alone
 call stash_is_white
 je .ended
 inc edi
 jmp .letter
.ended:
 mov ecx, edi
.rest:
 movzx eax, word [rsi + rcx * 2]
 test eax, eax
 jz .alone
 call stash_is_white
 jne .out                   ; more than one word
 inc ecx
 jmp .rest
.alone:
 cmp edi, 7
 jb .out
 ja .address
 cmp word [rsi], '#'
 jne .out
 xor edx, edx
 mov ecx, 1
.digit:
 movzx eax, word [rsi + rcx * 2]
 sub eax, '0'
 cmp eax, 9
 jbe .add
 add eax, '0'
 or eax, 32
 sub eax, 'a' - 10
 cmp eax, 10
 jb .out
 cmp eax, 15
 ja .out
.add:
 shl edx, 4
 or edx, eax
 inc ecx
 cmp ecx, 7
 jb .digit
 mov [rbx + ITEM.rgb], edx
 jmp .out
.address:
 cmp edi, 10
 jbe .out
 lw rdx, "https://"
 call_ wstarts, rsi
 test eax, eax
 jnz .link
 lw rdx, "http://"
 call_ wstarts, rsi
 test eax, eax
 jz .out
.link:
 lea ecx, [rdi * 2 + 2]
 call alloc
 mov [rbx + ITEM.link], rax
 mov ecx, edi
 mov rdi, rax
 rep movsw
.out:
 leave_
endproc
; Item rcx is no longer in the list: its memory goes as soon as nobody can be reading it.
proc stash_bury
 begin
 mov rbx, rcx
 call_ photo_bury, &rbx + ITEM.small
 call_ photo_bury, &rbx + ITEM.big
 xor esi, esi
.icon:
 imul ecx, esi, PHOTO_size
 lea rcx, [rbx + rcx + ITEM.icons]
 call photo_bury
 inc esi
 cmp esi, MOST_ICONS
 jb .icon
 call_ grave_add, [rbx + ITEM.text], 0
 call_ grave_add, [rbx + ITEM.from], 0
 call_ grave_add, [rbx + ITEM.title], 0
 call_ grave_add, [rbx + ITEM.about], 0
 call_ grave_add, [rbx + ITEM.link], 0
 call_ grave_add, rbx, 0
 leave_
endproc
global photo_bury
photo_bury:
 mov rcx, [rcx + PHOTO.pic]
 mov edx, 1
 jmp grave_add
; The same, and its picture goes from the disk if it is one of ours.
proc stash_forget
 local %$own
 begin
 mov rbx, rcx
 cmp dword [rbx + ITEM.kind], K_IMAGE
 jne .out
 cmp dword [demo_on], 0
 jne .out
 lw rcx, "stash\"
 call own_file
 mov [%$own], rax
 call_ wstarts, [rbx + ITEM.text], [%$own]
 test eax, eax
 jz .out
 ; Nothing that leads out of the folder again
 mov rsi, [rbx + ITEM.text]
.look:
 mov eax, [rsi]
 test ax, ax
 jz .ours
 cmp eax, '.' | '.' << 16
 je .out
 add rsi, 2
 jmp .look
.ours:
 inv DeleteFileW, [rbx + ITEM.text]
 ; Its folder goes with it; one that is not empty stays by itself.
 call_ wjoin, [rbx + ITEM.text], &.nothing
 mov rdi, rax
 call_ wlen, rdi
.back:
 dec eax
 js .out
 cmp word [rdi + rax * 2], '\'
 jne .back
 mov word [rdi + rax * 2], 0
 mov esi, eax
 call_ wlen, [%$own]
 cmp esi, eax
 jbe .out
 inv RemoveDirectoryW, rdi
.out:
 call_ stash_bury, rbx
 leave_
[section .rdata]
align 2
.nothing: dw 0
__?SECT?__
endproc

; --- the list ---

lock_:
 lea rcx, [stash_lock]
 sub rsp, 40
extern __imp_AcquireSRWLockExclusive, __imp_ReleaseSRWLockExclusive
 call [__imp_AcquireSRWLockExclusive]
 add rsp, 40
 ret
unlock_:
 lea rcx, [stash_lock]
 sub rsp, 40
 call [__imp_ReleaseSRWLockExclusive]
 add rsp, 40
 ret
; A copy of the list with room for ecx more → rax
proc stash_copy_list
 begin
 mov rsi, [stash_now]
 xor ebx, ebx
 test rsi, rsi
 jz .empty
 mov rbx, [rsi + LIST.n]
.empty:
 lea ecx, [rbx + rcx + 1]
 shl ecx, 3
 call alloc
 mov [rax + LIST.n], rbx
 test ebx, ebx
 jz .out
 mov ecx, ebx
 lea rdi, [rax + LIST.at]
 add rsi, LIST.at
 rep movsq
.out:
 leave_
endproc
; List rcx is the one from now on.
proc stash_publish
 begin
 mov rbx, rcx
 mov rsi, [stash_now]
 mov eax, [rbx + LIST.n]
 mov [stash_now], rbx
 mov [stash_n], eax
 inc dword [stash_turn]
 call_ grave_add, rsi, 0
 leave_
endproc
; After a change: it is saved soon, and everybody learns of it.
proc stash_changed
 begin
 call shot_look
 call_ clip_after, 2, 500
 call_ changed, TP_LISTS
 leave_
endproc

; Puts item rcx at the top at time rdx. The same thing copied again moves up, and rcx is given back → rax: the one that is in the list
proc stash_push
 local %$at
 local %$new
 begin
 mov r12, rcx
 mov [%$at], rdx
 mov [%$new], rcx
 call lock_
 call_ stash_copy_list, 1
 mov rbx, rax
 xor esi, esi
.look:
 cmp rsi, [rbx + LIST.n]
 jae .unknown
 mov r13, [rbx + LIST.at + rsi * 8]
 call_ stash_same, r13, r12
 test eax, eax
 jnz .known
 inc esi
 jmp .look
.known:
 ; Takes over what is new about it.
 cmp dword [r12 + ITEM.w], 0
 je .shot
 mov eax, [r12 + ITEM.w]
 mov [r13 + ITEM.w], eax
 mov eax, [r12 + ITEM.h]
 mov [r13 + ITEM.h], eax
 mov rax, [r12 + ITEM.bytes]
 mov [r13 + ITEM.bytes], rax
.shot:
 mov eax, [r12 + ITEM.shot]
 or [r13 + ITEM.shot], eax
 cmp r12, r13
 je .move
 call_ stash_bury, r12
 call_ stash_describe, r13
.move:
 mov r12, r13
 jmp .shift
.unknown:
 inc qword [stash_last]
 mov rax, [stash_last]
 mov [r12 + ITEM.id], rax
 call_ stash_describe, r12
 mov rsi, [rbx + LIST.n]
 inc qword [rbx + LIST.n]
.shift:
 ; Those above it move down by one.
 test esi, esi
 jz .top
 mov rax, [rbx + LIST.at + rsi * 8 - 8]
 mov [rbx + LIST.at + rsi * 8], rax
 dec esi
 jmp .shift
.top:
 mov [rbx + LIST.at], r12
 mov rax, [%$at]
 mov [r12 + ITEM.at], rax
 xor edx, edx
 cmp dword [r12 + ITEM.kind], K_IMAGE
 sete dl
 call_ stash_trim, rbx
 mov rsi, rax
 call_ stash_publish, rbx
 call unlock_
 ; Files are deleted when nothing is waiting for the lock.
.gone:
 mov rcx, [rsi]
 test rcx, rcx
 jz .out
 add rsi, 8
 call stash_forget
 jmp .gone
.out:
 call stash_changed
 mov rax, r12
 leave_
endproc
; eax: 1 when items rcx and rdx hold the same thing
proc stash_same
 begin
 xor eax, eax
 mov r8d, [rcx + ITEM.kind]
 cmp r8d, [rdx + ITEM.kind]
 jne .out
 mov r9, [rcx + ITEM.len]
 cmp r9, [rdx + ITEM.len]
 jne .out
 mov rsi, [rcx + ITEM.text]
 mov rdi, [rdx + ITEM.text]
 mov r10, rcx
 mov rcx, r9
 inc rcx
 repe cmpsw
 jne .out
 mov rdx, [rdx + ITEM.from]
 call_ wsame, [r10 + ITEM.from]
.out:
 leave_
endproc
; Lets go of the oldest ones of list rcx while there are too many of a kind, edx: 1 for pictures. The
; newest always stays → rax: those that went, with a 0 at the end
proc stash_trim
 local %$most
 local %$bytes
 begin
 mov rbx, rcx
 mov r12d, edx
 mov ecx, [rbx + LIST.n]
 lea ecx, [rcx * 8 + 8]
 call scratch
 mov r13, rax
 mov r14, rax
 mov dword [%$most], MOST_OTHERS
 mov dword [%$bytes], TEXT_LETTERS
 test r12d, r12d
 jz .again
 mov dword [%$most], MOST_PICTURES
 mov dword [%$bytes], PICTURE_BYTES
.again:
 xor esi, esi
 xor edi, edi               ; how many
 xor r8d, r8d               ; how much
 mov r9, -1                 ; the last one
.count:
 cmp rsi, [rbx + LIST.n]
 jae .counted
 mov rdx, [rbx + LIST.at + rsi * 8]
 cmp dword [rdx + ITEM.pinned], 0
 jne .next
 xor eax, eax
 cmp dword [rdx + ITEM.kind], K_IMAGE
 sete al
 cmp eax, r12d
 jne .next
 inc edi
 mov r9, rsi
 mov rax, [rdx + ITEM.bytes]
 test r12d, r12d
 jnz .weight
 xor eax, eax
 cmp dword [rdx + ITEM.kind], K_TEXT
 cmove rax, [rdx + ITEM.len]
.weight:
 add r8, rax
.next:
 inc esi
 jmp .count
.counted:
 cmp edi, 1
 jbe .out
 cmp edi, [%$most]
 ja .drop
 mov eax, [%$bytes]
 cmp r8, rax
 jbe .out
.drop:
 mov rax, [rbx + LIST.at + r9 * 8]
 mov [r14], rax
 add r14, 8
 call_ stash_take_out, rbx, r9
 jmp .again
.out:
 mov rax, r13
 leave_
endproc
; Closes the gap at place rdx of list rcx. Changes rax, rdx.
global stash_take_out
stash_take_out:
 dec qword [rcx + LIST.n]
.next:
 cmp rdx, [rcx + LIST.n]
 jae .out
 mov rax, [rcx + LIST.at + rdx * 8 + 8]
 mov [rcx + LIST.at + rdx * 8], rax
 inc rdx
 jmp .next
.out:
 ret

; The item with number rcx → rax, or 0. Changes rax, rdx, r8.
global stash_get
stash_get:
 mov rdx, [stash_now]
 test rdx, rdx
 jz .none
 mov r8, [rdx + LIST.n]
.next:
 dec r8
 js .none
 mov rax, [rdx + LIST.at + r8 * 8]
 cmp [rax + ITEM.id], rcx
 jne .next
 ret
.none:
 xor eax, eax
 ret
; Moves item number rcx to the top, as if it had been copied just now.
proc stash_touch
 begin
 call stash_get
 test rax, rax
 jz .out
 mov rbx, rax
 call stash_utc
 call_ stash_push, rbx, rax
.out:
 leave_
endproc
; Keeps item number rcx for good, or no longer.
proc stash_pin
 begin
 call stash_get
 test rax, rax
 jz .out
 xor dword [rax + ITEM.pinned], 1
 inc dword [stash_turn]
 call stash_changed
.out:
 leave_
endproc
; Deletes item number rcx.
proc stash_remove
 begin
 mov r12, rcx
 call lock_
 call_ stash_copy_list, 0
 mov rbx, rax
 xor esi, esi
.look:
 cmp rsi, [rbx + LIST.n]
 jae .none
 mov rdi, [rbx + LIST.at + rsi * 8]
 cmp [rdi + ITEM.id], r12
 je .this
 inc esi
 jmp .look
.none:
 call unlock_
 call_ free_, rbx
 jmp .out
.this:
 call_ stash_take_out, rbx, rsi
 call_ stash_publish, rbx
 call unlock_
 call_ stash_forget, rdi
 call stash_changed
.out:
 leave_
endproc
; Deletes everything but what is pinned.
proc stash_clear
 begin
 call lock_
 mov r12, [stash_now]
 call_ stash_copy_list, 0
 mov rbx, rax
 xor esi, esi
.look:
 cmp rsi, [rbx + LIST.n]
 jae .looked
 mov rdi, [rbx + LIST.at + rsi * 8]
 cmp dword [rdi + ITEM.pinned], 0
 jne .stays
 call_ stash_take_out, rbx, rsi
 jmp .look
.stays:
 inc esi
 jmp .look
.looked:
 call_ stash_publish, rbx
 call unlock_
 test r12, r12
 jz .told
 ; Whatever is in the old list and not in the new one
 xor esi, esi
.old:
 cmp rsi, [r12 + LIST.n]
 jae .told
 mov rdi, [r12 + LIST.at + rsi * 8]
 inc esi
 xor ecx, ecx
.new:
 cmp rcx, [rbx + LIST.n]
 jae .gone
 cmp rdi, [rbx + LIST.at + rcx * 8]
 je .old
 inc ecx
 jmp .new
.gone:
 call_ stash_forget, rdi
 jmp .old
.told:
 call stash_changed
 leave_
endproc

; --- looking for something ---

; Is word rdx (folded) somewhere in the r8 letters at rcx? → eax
proc stash_holds
 begin
 mov rsi, rcx
 mov rdi, rdx
 mov rcx, rdx
 mov rbx, r8
 call wlen
 mov r12, rax
 sub rbx, rax
 js .no
 xor r13d, r13d
.place:
 cmp r13, rbx
 ja .no
 xor r14d, r14d
.letter:
 cmp r14, r12
 jae .yes
 lea rax, [r13 + r14]
 movzx ecx, word [rsi + rax * 2]
 mov eax, ecx
 cmp ecx, 128
 jae .fold
 sub ecx, 'A'
 cmp ecx, 25
 ja .folded
 or eax, 32
 jmp .folded
.fold:
 call fold
.folded:
 cmp ax, [rdi + r14 * 2]
 jne .on
 inc r14
 jmp .letter
.on:
 inc r13
 jmp .place
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Has item rcx all of the words at rdx (folded, a zero after each, one more at the end)? → eax
proc stash_has_words
 begin
 mov rbx, rcx
 mov rsi, rdx
.word:
 cmp word [rsi], 0
 je .yes
 cmp dword [rbx + ITEM.kind], K_IMAGE
 je .more
 mov r8, [rbx + ITEM.len]
 cmp r8, 20000
 jbe .short
 mov r8d, 20000
.short:
 call_ stash_holds, [rbx + ITEM.text], rsi
 test eax, eax
 jnz .found
.more:
 ; Words that are not in it but describe it
 cmp dword [rbx + ITEM.kind], K_CODE
 jne .no_code
 lw rcx, "code"
 call_ stash_holds, _, rsi, 4
 test eax, eax
 jnz .found
 call_ wlen, [rbx + ITEM.from]
 mov r8, rax
 call_ stash_holds, [rbx + ITEM.from], rsi
 test eax, eax
 jnz .found
.no_code:
 cmp qword [rbx + ITEM.small + PHOTO.path], 0
 je .no_picture
 lw rcx, "picture"
 call_ stash_holds, _, rsi, 7
 test eax, eax
 jnz .found
.no_picture:
 cmp dword [rbx + ITEM.shot], 0
 je .no_shot
 lw rcx, "screenshot"
 call_ stash_holds, _, rsi, 10
 test eax, eax
 jnz .found
.no_shot:
 cmp qword [rbx + ITEM.link], 0
 je .no
 lw rcx, "link"
 call_ stash_holds, _, rsi, 4
 test eax, eax
 jz .no
.found:
 call_ wlen, rsi
 lea rsi, [rsi + rax * 2 + 2]
 jmp .word
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Does item rcx belong to part edx? → eax. Changes nothing else.
fits:
 xor eax, eax
 cmp edx, S_PICTURES
 jb .yes
 je .picture
 cmp edx, S_FILES
 je .files
 cmp dword [rcx + ITEM.kind], K_TEXT
 je .yes
 cmp dword [rcx + ITEM.kind], K_CODE
 je .yes
 ret
.picture:
 cmp qword [rcx + ITEM.small + PHOTO.path], 0
 jne .yes
 ret
.files:
 cmp dword [rcx + ITEM.kind], K_FILES
 je .yes
 ret
.yes:
 inc eax
 ret
; What fits query rcx in part edx: pinned ones first, then the newest. Their numbers go to r8, r9d at most → eax: how many
proc stash_find
 local %$room
 begin
 mov rsi, rcx
 mov r12d, edx
 mov r13, r8
 mov [%$room], r9
 call_ wlen, rsi
 lea ecx, [rax * 2 + 8]
 call scratch
 mov r14, rax
 mov rdi, rax
.letter:
 movzx eax, word [rsi]
 add rsi, 2
 test eax, eax
 jz .folded
 call stash_is_white
 je .space
 mov ecx, eax
 call fold
 stosw
 jmp .letter
.space:
 cmp rdi, r14
 je .letter
 cmp word [rdi - 2], 0
 je .letter
 xor eax, eax
 stosw
 jmp .letter
.folded:
 mov rbx, [stash_now]
 xor r15d, r15d
 test rbx, rbx
 jz .out
 mov edi, 1                 ; first the pinned ones
.pass:
 xor esi, esi
.item:
 cmp rsi, [rbx + LIST.n]
 jae .passed
 cmp r15d, [%$room]
 jae .out
 mov rcx, [rbx + LIST.at + rsi * 8]
 inc esi
 cmp [rcx + ITEM.pinned], edi
 jne .item
 mov edx, r12d
 call fits
 test eax, eax
 jz .item
 call_ stash_has_words, _, r14
 test eax, eax
 jz .item
 mov rcx, [rbx + LIST.at + rsi * 8 - 8]
 mov rax, [rcx + ITEM.id]
 mov [r13 + r15 * 8], rax
 inc r15d
 jmp .item
.passed:
 dec edi
 jns .pass
.out:
 mov eax, r15d
 leave_
endproc

; --- keeping it ---

; Writes everything to stash.txt: a line for each, its parts separated by tabs.
proc stash_save
 local %$mark
 local %$list
 begin
 cmp dword [demo_on], 0
 jne .out
 inv AcquireSRWLockExclusive, &save_lock
 call pool_mark
 mov [%$mark], rax
 mov rbx, [stash_now]
 mov [%$list], rbx
 mov r12d, 64
 xor esi, esi
 test rbx, rbx
 jz .room
.measure:
 cmp rsi, [rbx + LIST.n]
 jae .room
 mov rdx, [rbx + LIST.at + rsi * 8]
 mov rcx, [rdx + ITEM.from]
 call wlen
 add rax, [rdx + ITEM.len]
 lea r12, [r12 + rax * 2 + 200]    ; any letter may need a second one in front
 inc esi
 jmp .measure
.room:
 lea rcx, [r12 * 2]
 call scratch
 mov r13, rax
 mov rdi, rax
 xor esi, esi
 test rbx, rbx
 jz .write
.item:
 cmp rsi, [rbx + LIST.n]
 jae .write
 mov r14, [rbx + LIST.at + rsi * 8]
 inc esi
%macro number_ 1
 mov rdx, %1
 call_ wint, rdi
 mov word [rax], 9
 lea rdi, [rax + 2]
%endmacro
%macro small_ 1
 mov edx, %1
 call_ wint, rdi
 mov word [rax], 9
 lea rdi, [rax + 2]
%endmacro
 small_ [r14 + ITEM.kind]
 number_ [r14 + ITEM.id]
 number_ [r14 + ITEM.at]
 small_ [r14 + ITEM.pinned]
 small_ [r14 + ITEM.w]
 small_ [r14 + ITEM.h]
 number_ [r14 + ITEM.bytes]
 small_ [r14 + ITEM.shot]
 call_ wlen, [r14 + ITEM.from]
 mov r8, rax
 call_ hide, rdi, [r14 + ITEM.from]
 mov word [rax], 9
 lea rdi, [rax + 2]
 call_ hide, rdi, [r14 + ITEM.text], [r14 + ITEM.len]
 mov word [rax], 10
 lea rdi, [rax + 2]
 jmp .item
.write:
 mov word [rdi], 0
 call_ to_utf8, r13
 mov rbx, rax
 mov esi, edx
 lw rcx, "stash.txt"
 call own_file
 call_ file_write, rax, rbx, rsi
 call_ pool_drain, [%$mark]
 inv ReleaseSRWLockExclusive, &save_lock
.out:
 leave_
endproc
; Copies r8 letters from rdx to rcx; what would end a line or a part is written as two letters → rax: the end
hide:
 push rdi
 mov rdi, rcx
.next:
 dec r8
 js .out
 movzx eax, word [rdx]
 add rdx, 2
 mov ecx, '0'
 test eax, eax
 jz .two
 mov ecx, 't'
 cmp eax, 9
 je .two
 mov ecx, 'n'
 cmp eax, 10
 je .two
 mov ecx, 'r'
 cmp eax, 13
 je .two
 mov ecx, '\'
 cmp eax, ecx
 je .two
 stosw
 jmp .next
.two:
 shl ecx, 16
 or ecx, '\'
 mov [rdi], ecx
 add rdi, 4
 jmp .next
.out:
 mov rax, rdi
 pop rdi
 ret
; Text rcx as it was, in its own place → rax: how many letters. Changes rcx, rdx, r8.
show_:
 mov r8, rcx
 mov rdx, rcx
.next:
 movzx eax, word [rcx]
 test eax, eax
 jz .out
 add rcx, 2
 cmp eax, '\'
 jne .put
 movzx eax, word [rcx]
 test eax, eax
 jz .out
 add rcx, 2
 cmp eax, '0'
 je .zero
 cmp eax, 't'
 je .tab
 cmp eax, 'n'
 je .line
 cmp eax, 'r'
 jne .put
 mov eax, 13
 jmp .put
.zero:
 xor eax, eax
 jmp .put
.tab:
 mov eax, 9
 jmp .put
.line:
 mov eax, 10
.put:
 mov [rdx], ax
 add rdx, 2
 jmp .next
.out:
 mov word [rdx], 0
 mov rax, rdx
 sub rax, r8
 shr rax, 1
 ret
; The whole number at rcx → rax. Changes rcx, rdx.
number_at:
 xor eax, eax
.next:
 movzx edx, word [rcx]
 sub edx, '0'
 cmp edx, 9
 ja .out
 lea rax, [rax * 4 + rax]
 lea rax, [rax * 2 + rdx]
 add rcx, 2
 jmp .next
.out:
 ret

; Reads what was kept the last time. What does not make sense is left out.
proc stash_load
 local %$n
 local %$part, FIELDS * 8
 local %$list
 begin
 lw rcx, "stash.txt"
 call own_file
 call_ file_read, rax, &%$n
 test rax, rax
 jz .out
 call_ from_utf8, rax, dword [%$n]
 mov rsi, rax
 call_ scratch, MOST_LOADED * 8
 mov [%$list], rax
 xor r12d, r12d
.line:
 cmp word [rsi], 0
 je .read
 cmp r12d, MOST_LOADED
 jae .read
 mov [%$part], rsi
 mov edi, 1
.letter:
 movzx eax, word [rsi]
 test eax, eax
 jz .parts
 add rsi, 2
 cmp eax, 10
 je .cut
 cmp eax, 9
 jne .letter
 mov word [rsi - 2], 0
 cmp edi, FIELDS
 jae .letter
 mov [%$part + rdi * 8], rsi
 inc edi
 jmp .letter
.cut:
 mov word [rsi - 2], 0
.parts:
 cmp edi, FIELDS
 jne .line
 call_ show_, [%$part + 64]
 call_ show_, [%$part + 72]
 mov r13, rax
 test rax, rax
 jz .line
 call_ number_at, [%$part]
 cmp rax, K_CODE
 ja .line
 mov ebx, eax
 cmp eax, K_FILES
 jne .make
 mov rdx, [%$part + 72]
 cmp word [rdx + r13 * 2 - 2], 0
 jne .line
.make:
 call_ stash_new, rbx, [%$part + 72], [%$part + 64]
 mov rbx, rax
 call_ number_at, [%$part + 8]
 mov [rbx + ITEM.id], rax
 call_ number_at, [%$part + 16]
 mov [rbx + ITEM.at], rax
%macro flag_ 2
 call_ number_at, [%$part + %1 * 8]
 mov [rbx + ITEM.%2], eax
%endmacro
 flag_ 3, pinned
 and dword [rbx + ITEM.pinned], 1
 flag_ 4, w
 flag_ 5, h
 flag_ 7, shot
 and dword [rbx + ITEM.shot], 1
 call_ number_at, [%$part + 48]
 mov [rbx + ITEM.bytes], rax
 call_ stash_describe, rbx
 mov rdx, [%$list]
 mov [rdx + r12 * 8], rbx
 inc r12d
 jmp .line
.read:
 test r12d, r12d
 jz .out
 ; Something may have been copied in the meantime; it stands above.
 call lock_
 call_ stash_copy_list, r12
 mov rbx, rax
 xor esi, esi
.number:
 cmp rsi, [rbx + LIST.n]
 jae .add
 mov rax, [rbx + LIST.at + rsi * 8]
 mov rcx, 1 << 40
 add [rax + ITEM.id], rcx   ; out of the way of the old numbers
 inc esi
 jmp .number
.add:
 xor ecx, ecx
 mov rdx, [%$list]
.each:
 mov rax, [rdx + rcx * 8]
 mov r8, [rax + ITEM.id]
 cmp r8, [stash_last]
 jbe .lower
 mov [stash_last], r8
.lower:
 mov r8, [rbx + LIST.n]
 mov [rbx + LIST.at + r8 * 8], rax
 inc qword [rbx + LIST.n]
 inc ecx
 cmp ecx, r12d
 jb .each
 ; Numbers for those that had to make way
 xor ecx, ecx
.again:
 cmp ecx, esi
 jae .numbered
 inc qword [stash_last]
 mov rax, [rbx + LIST.at + rcx * 8]
 mov r8, [stash_last]
 mov [rax + ITEM.id], r8
 inc ecx
 jmp .again
.numbered:
 call_ stash_publish, rbx
 call unlock_
 call_ changed, TP_LISTS
.out:
 leave_
endproc

; --- the made-up day ---

section .rdata
align 2
demo_link: dw W("https://www.rust-lang.org/learn"), 0
; What was copied on Home
proc stash_demo
 begin
 cmp qword [stash_now], 0
 jne .out
 lea rsi, [.things]
 call_ stash_make_up, rsi
 ; The second one from the top is kept for good.
 mov rax, [stash_now]
 mov rax, [rax + LIST.at + 8]
 mov dword [rax + ITEM.pinned], 1
.out:
 leave_
[section .data]
align 8
.things:
 dq 500, K_TEXT, demo_link, 0
 dq 90, K_FILES, .two, 0
 dq 40, K_TEXT, .meet, 0
 dq 5, K_CODE, .digits, .sender
 dq 0, -1
.two: dw W("C:\Windows\notepad.exe"), 0, W("b"), 0, 0
.meet: dw W("Meet at the north entrance, 13:00"), 0
.digits: dw W("482913"), 0
.sender: dw W("Messages"), 0
__?SECT?__
endproc
; Puts the things at rcx into the list: seconds ago, kind, text, sender.
proc stash_make_up
 begin
 mov rsi, rcx
 call stash_utc
 mov rdi, rax
.next:
 cmp qword [rsi + 8], 0
 jl .out
 mov r8, [rsi + 24]
 call_ stash_new, dword [rsi + 8], [rsi + 16]
 mov rdx, rdi
 sub rdx, [rsi]
 call_ stash_push, rax
 add rsi, 32
 jmp .next
.out:
 leave_
endproc
; Somebody has been copying for a while; the pictures are the ones Windows comes with.
proc stash_demo_more
 local %$at
 local %$info, 40
 begin
 mov qword [%$at], 86400 * 3
 lea rsi, [.pictures]
 xor r12d, r12d
.picture:
 cmp word [rsi], 0
 je .rest
 lw rcx, "C:\Windows\Web\"
 call_ wjoin, _, rsi
 lw rdx, ".jpg"
 call_ wjoin, rax
 mov rdi, rax
 call_ photo_load, rdi, 4096
 test rax, rax
 jz .next
 mov r13, rax
 call_ stash_new, K_IMAGE, rdi, 0
 mov rbx, rax
 mov eax, [r13]
 mov [rbx + ITEM.w], eax
 mov eax, [r13 + 4]
 mov [rbx + ITEM.h], eax
 mov eax, r12d
 and eax, 1
 mov [rbx + ITEM.shot], eax
 call_ free_, r13
 inv GetFileAttributesExW, rdi, 0, &%$info
 mov eax, [%$info + 32]
 mov [rbx + ITEM.bytes], rax
 call stash_utc
 sub rax, [%$at]
 call_ stash_push, rbx, rax
 mov rax, [%$at]
 xor edx, edx
 mov ecx, 3
 div rcx
 mov [%$at], rax
.next:
 inc r12d
 call_ wlen, rsi
 lea rsi, [rsi + rax * 2 + 2]
 jmp .picture
.rest:
 call_ stash_make_up, &.things
 leave_
[section .data]
align 8
.things:
 dq 400, K_TEXT, .blue, 0
 dq 200, K_TEXT, .harbour, 0
 dq 120, K_FILES, .two, 0
 dq 50, K_TEXT, demo_link, 0
 dq 0, -1
.blue: dw W("#2f7cf6"), 0
.harbour: dw W("The harbour office opens at eight. Bring the blue folder and both sets of keys, and ask for the tide table at the desk."), 10, 10
 dw W("The boat leaves from the second pier."), 0
.two: dw W("C:\Windows\notepad.exe"), 0, W("C:\Windows\win.ini"), 0, 0
.pictures:
 dw W("Screen\img105"), 0, W("Wallpaper\ThemeB\img25"), 0, W("Wallpaper\ThemeC\img30"), 0, W("Screen\img104"), 0
 dw W("Wallpaper\ThemeD\img33"), 0, W("Wallpaper\ThemeA\img21"), 0, W("Wallpaper\Windows\img19"), 0, W("Screen\img101"), 0, 0
__?SECT?__
endproc
