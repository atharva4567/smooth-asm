; What other apps have said. A thread asks Windows every now and then; what is new is shown in the pill for a
; moment, and all of it on Home.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "stash.inc"
extern p_area, p_sees, p_icon, spot
extern alloc, scratch, own, release, pool_drain, wlen, wcopy, wjoin, wkeep, wsame, wstarts, cfg_get, cfg_int, cfg_put_int, open, app_of, ui_picture, ui_letter
extern stash_ago, stash_utc, stash_take_out, stash_is_white, photo_want, photo_cover, photo_bury, grave_add, clip_after
extern code_find, code_offer, shot_at, home_quiet, demo_rec

ORDERS equ 64               ; a power of two
CLEAR equ -1
T_TOAST equ 5               ; see clipboard.asm

section .bss
global notes_now, notes_n, notes_denied, toast_now, toast_until, dnd
alignb 8
notes_now: resq 1           ; LIST of NOTEs that are shown, newest first, or 0
notes_all: resq 1           ; what Windows had at the last look, 0 before the first one; for the thread only
toast_now: resq 1           ; the NOTE the pill shows, or 0
toast_until: resq 1         ; GetTickCount64
note_ours: resq 1           ; the last one of our own
note_lock: resq 1
note_wake: resq 1
said: resq 1                ; what was said last, as a number, and when
said_at: resq 1
note_orders: resd ORDERS    ; numbers of those to remove, or CLEAR
note_in: resd 1
note_out: resd 1
notes_n: resd 1
notes_denied: resd 1        ; Windows does not let us read them
dnd: resd 1                 ; alerts are quiet
; winsqlite3.dll
alignb 8
sql_open: resq 1
sql_close: resq 1
sql_prepare: resq 1
sql_bind: resq 1
sql_step: resq 1
sql_blob: resq 1
sql_bytes: resq 1
sql_end: resq 1

section .rdata
align 2
note_break: dw 10, 0
section .text
; Starts the thread. Once, on the thread of the window.
proc notes_begin
 begin
 cmp dword [demo_on], 0
 jne .out
 call note_quiet
 inv CreateEventW, 0, 0, 0, 0
 mov [note_wake], rax
 call_ spawn, &notes_thread, 0
.out:
 leave_
endproc
; Tells the thread to remove notification ecx, or all of them. For the thread of the window.
proc note_order
 begin
 cmp qword [note_wake], 0
 je .out
 mov eax, [note_in]
 mov edx, eax
 sub edx, [note_out]
 cmp edx, ORDERS
 jae .out
 and eax, ORDERS - 1
 lea rdx, [note_orders]
 mov [rdx + rax * 4], ecx
 inc dword [note_in]
 inv SetEvent, [note_wake]
.out:
 leave_
endproc
; Finds out whether alerts are quiet → eax. Tells the window when that is new.
proc note_quiet
 begin
 lw rcx, "alerts.do_not_disturb"
 call_ cfg_int, _, 0
 or eax, [home_quiet]
 test eax, eax
 setne al
 movzx ebx, al
 cmp ebx, [dnd]
 je .out
 mov [dnd], ebx
 call_ changed, TP_NOTES | TP_BAR
.out:
 mov eax, ebx
 leave_
endproc
; Do not disturb: ecx 1 for on, 0 for off. For the thread of the window.
proc notes_dnd
 begin
 mov edx, ecx
 lw rcx, "alerts.do_not_disturb"
 call cfg_put_int
 call note_quiet
 leave_
endproc

proc notes_thread
 local %$l
 local %$o
 begin
 mov qword [%$l], 0
 lw rcx, "Windows.UI.Notifications.Management.UserNotificationListener"
 call_ ro_statics, _, &IID_IUserNotificationListenerStatics
 test rax, rax
 jz .denied
 com rax, IUserNotificationListenerStatics.current, &%$l
 failed .denied
 call_ note_allowed, [%$l]
 test eax, eax
 jnz .loop
 ; Windows asks the user, once.
 mov qword [%$o], 0
 com [%$l], IUserNotificationListener.request_access_async, &%$o
 failed .ask
 call_ own, [%$o]
 call_ ro_wait, rax, 600000
.ask:
 call_ note_allowed, [%$l]
 test eax, eax
 jnz .loop
.denied:
 mov dword [notes_denied], 1
 call_ changed, TP_NOTES
 cmp qword [%$l], 0
 je .out
.loop:
 call_ pool_drain, 0
 ; The event for changes only works for packaged apps, so there is a look every now and then.
 inv WaitForSingleObject, [note_wake], 1500
.order:
 mov eax, [note_out]
 cmp eax, [note_in]
 je .ordered
 and eax, ORDERS - 1
 lea rdx, [note_orders]
 mov edx, [rdx + rax * 4]
 inc dword [note_out]
 cmp edx, CLEAR
 je .clear
 com [%$l], IUserNotificationListener.remove_notification, _
 jmp .order
.clear:
 com [%$l], IUserNotificationListener.clear_notifications
 jmp .order
.ordered:
 call note_quiet
 call note_expire
 call_ note_allowed, [%$l]
 test eax, eax
 jz .loop
 cmp dword [notes_denied], 0
 je .look
 mov dword [notes_denied], 0
 call_ changed, TP_NOTES
.look:
 call_ notes_look, [%$l]
 jmp .loop
.out:
 leave_
endproc
; eax: 1 when Windows lets listener rcx read them. Does not ask anybody.
proc note_allowed
 local %$s
 begin
 mov dword [%$s], 0
 com rcx, IUserNotificationListener.get_access_status, &%$s
 xor eax, eax
 cmp dword [%$s], UserNotificationListenerAccessStatus_Allowed
 sete al
 leave_
endproc

; --- one look ---

; Asks listener rcx for all there is.
proc notes_look
 local %$o
 local %$n
 local %$new
 local %$old
 local %$shown
 local %$first
 begin
 mov qword [%$o], 0
 com rcx, IUserNotificationListener.get_notifications_async, 1, &%$o
 failed .out
 call_ own, [%$o]
 call_ ro_result, rax, 10000
 test rax, rax
 jz .out
 mov rbx, rax
 mov dword [%$n], 0
 com rbx, 56, &%$n
 failed .out
 mov ecx, [%$n]
 lea rcx, [rcx * 8 + 8]
 call alloc
 mov [%$new], rax
 mov rax, [notes_all]
 mov [%$old], rax
 xor r12d, r12d             ; how many were not there before
 xor esi, esi
.next:
 cmp esi, [%$n]
 jae .read
 mov qword [%$o], 0
 com rbx, 48, rsi, &%$o
 inc esi
 failed .next
 call_ own, [%$o]
 mov rdi, rax
 mov dword [%$first], 0
 com rdi, IUserNotification.id, &%$first
 failed .next
 ; One that is known stays as it is.
 call_ note_in_list, [%$old], dword [%$first]
 test rax, rax
 jnz .add
 call_ note_read, rdi, dword [%$first]
 test rax, rax
 jz .next
 inc r12d
.add:
 call_ note_sorted, [%$new], rax
 jmp .next
.read:
 mov rbx, [%$new]
 mov rsi, [%$old]
 test rsi, rsi
 jz .different
 test r12d, r12d
 jnz .different
 mov rax, [rsi + LIST.n]
 cmp rax, [rbx + LIST.n]
 jne .different
 call_ grave_add, rbx, 0
 jmp .out
.different:
 mov [notes_all], rbx
 call_ note_publish, rbx
 test rsi, rsi
 jz .told                   ; what was there before we started is not news
 ; From the oldest to the newest, so that the newest stays
 mov r13, [rbx + LIST.n]
.fresh:
 dec r13
 js .gone
 mov rdi, [rbx + LIST.at + r13 * 8]
 call_ note_in_list, rsi, dword [rdi + NOTE.data]
 test rax, rax
 jnz .fresh
 call_ note_news, rdi
 jmp .fresh
.gone:
 ; Those that are no longer there
 mov r13, [rsi + LIST.n]
.each:
 dec r13
 js .buried
 mov rdi, [rsi + LIST.at + r13 * 8]
 call_ note_in_list, rbx, dword [rdi + NOTE.data]
 test rax, rax
 jnz .each
 call_ note_bury, rdi
 jmp .each
.buried:
 call_ grave_add, rsi, 0
.told:
 call_ changed, TP_NOTES | TP_BAR
.out:
 leave_
endproc
; Notification edx in LIST rcx (or 0) → rax, or 0. Changes only rax and r8.
note_in_list:
 test rcx, rcx
 jz .none
 mov r8, [rcx + LIST.n]
.next:
 dec r8
 js .none
 mov rax, [rcx + LIST.at + r8 * 8]
 cmp [rax + NOTE.data], edx
 jne .next
 ret
.none:
 xor eax, eax
 ret
; Puts NOTE rdx into LIST rcx, newest first; there is room.
note_sorted:
 mov r8, [rcx + LIST.n]
 inc qword [rcx + LIST.n]
 mov r9, [rdx + NOTE.at]
.next:
 test r8, r8
 jz .here
 mov rax, [rcx + LIST.at + r8 * 8 - 8]
 cmp [rax + NOTE.at], r9
 jge .here
 mov [rcx + LIST.at + r8 * 8], rax
 dec r8
 jmp .next
.here:
 mov [rcx + LIST.at + r8 * 8], rdx
 ret
; Those of LIST rcx that say something are shown from now on.
proc note_publish
 begin
 mov rbx, rcx
 mov rcx, [rbx + LIST.n]
 lea rcx, [rcx * 8 + 8]
 call alloc
 mov rdi, rax
 xor ecx, ecx
.next:
 cmp rcx, [rbx + LIST.n]
 jae .out
 mov rax, [rbx + LIST.at + rcx * 8]
 inc rcx
 mov rdx, [rax + NOTE.title]
 mov dx, [rdx]
 mov r8, [rax + NOTE.body]
 or dx, [r8]
 jz .next
 mov rdx, [rdi + LIST.n]
 mov [rdi + LIST.at + rdx * 8], rax
 inc qword [rdi + LIST.n]
 jmp .next
.out:
 call_ note_swap, rdi
 leave_
endproc
; LIST rcx is what is shown.
proc note_swap
 begin
 mov rbx, rcx
 inv AcquireSRWLockExclusive, &note_lock
 mov rax, [rbx + LIST.n]
 mov [notes_n], eax
 mov rsi, rbx
 xchg rsi, [notes_now]
 inv ReleaseSRWLockExclusive, &note_lock
 call_ grave_add, rsi, 0
 leave_
endproc
; Nobody needs NOTE rcx any more.
proc note_bury
 begin
 mov rbx, rcx
 cmp rbx, [toast_now]
 jne .bury
 mov qword [toast_now], 0
.bury:
 call_ grave_add, [rbx + NOTE.app], 0
 call_ grave_add, [rbx + NOTE.title], 0
 call_ grave_add, [rbx + NOTE.body], 0
 call_ grave_add, [rbx + NOTE.aumid], 0
 call_ grave_add, [rbx + NOTE.line], 0
 call_ grave_add, [rbx + NOTE.label], 0
 call_ grave_add, [rbx + NOTE.face + PHOTO.path], 0
 call_ grave_add, [rbx + NOTE.icon + PHOTO.path], 0
 call_ photo_bury, &rbx + NOTE.face
 call_ photo_bury, &rbx + NOTE.icon
 call_ grave_add, rbx, 0
 leave_
endproc

; Reads IUserNotification rcx, whose number is edx → rax: NOTE
proc note_read
 local %$o
 local %$v
 local %$texts
 local %$n
 local %$m
 local %$j
 local %$title
 local %$body
 local %$app
 local %$aumid
 local %$when
 local %$id
 begin
 mov rbx, rcx
 mov [%$id], rdx
 lw rax, ""
 mov [%$title], rax
 mov [%$body], rax
 mov [%$app], rax
 mov [%$aumid], rax
 mov qword [%$when], 0
 com rbx, IUserNotification.creation_time, &%$when
 ; Windows does not say who sent it when the program was not installed as a package.
 com rbx, IUserNotification.app_info, &%$o
 failed .words
 mov rcx, [%$o]
 test rcx, rcx
 jz .words
 call own
 mov rsi, rax
 com rsi, IAppInfo.app_user_model_id, &%$v
 failed .name
 call_ from_hs, [%$v]
 mov [%$aumid], rax
.name:
 com rsi, IAppInfo.display_info, &%$o
 failed .words
 call_ own, [%$o]
 com rax, IAppDisplayInfo.display_name, &%$v
 failed .words
 call_ from_hs, [%$v]
 mov [%$app], rax
.words:
 com rbx, IUserNotification.notification, &%$o
 failed .make
 call_ own, [%$o]
 com rax, INotification.visual, &%$o
 failed .make
 mov rcx, [%$o]
 test rcx, rcx
 jz .make
 call own
 com rax, INotificationVisual.bindings, &%$o
 failed .make
 call_ own, [%$o]
 mov rsi, rax
 mov dword [%$n], 0
 com rsi, 56, &%$n
 xor r12d, r12d             ; bindings
 xor r13d, r13d             ; lines
.binding:
 cmp r12d, [%$n]
 jae .make
 com rsi, 48, r12, &%$o
 inc r12d
 failed .binding
 call_ own, [%$o]
 com rax, INotificationBinding.get_text_elements, &%$texts
 failed .binding
 call_ own, [%$texts]
 mov rdi, rax
 mov dword [%$m], 0
 com rdi, 56, &%$m
 mov dword [%$j], 0
.text:
 mov r8d, [%$j]
 cmp r8d, [%$m]
 jae .binding
 inc dword [%$j]
 com rdi, 48, r8, &%$o
 failed .text
 call_ own, [%$o]
 com rax, IAdaptiveNotificationText.text, &%$v
 failed .text
 call_ from_hs, [%$v]
 call_ note_trim, rax
 cmp word [rax], 0
 je .text
 inc r13d
 cmp r13d, 2
 ja .more
 je .second
 mov [%$title], rax
 jmp .text
.second:
 mov [%$body], rax
 jmp .text
.more:
 mov r14, rax
 lea rdx, [note_break]
 call_ wjoin, [%$body]
 call_ wjoin, rax, r14
 mov [%$body], rax
 jmp .text
.make:
 call_ note_new, [%$app], [%$aumid], [%$title], [%$body]
 mov rbx, rax
 mov eax, [%$id]
 mov [rbx + NOTE.data], rax
 mov rax, [%$when]
 xor edx, edx
 mov ecx, 10000000
 div rcx
 mov rcx, 11644473600
 sub rax, rcx
 mov [rbx + NOTE.at], rax
 call_ note_look_up, rbx
 mov rax, rbx
 leave_
endproc
; Text rcx, which may be changed, without the space around it → rax
note_trim:
 mov rdx, rcx
.front:
 movzx eax, word [rdx]
 test eax, eax
 jz .out
 call stash_is_white
 jne .words
 add rdx, 2
 jmp .front
.words:
 mov rcx, rdx
 call wlen
 lea rcx, [rdx + rax * 2]
.back:
 movzx eax, word [rcx - 2]
 call stash_is_white
 jne .cut
 sub rcx, 2
 jmp .back
.cut:
 mov word [rcx], 0
.out:
 mov rax, rdx
 ret
; A NOTE that stays: app rcx, its id rdx, title r8, body r9 → rax
proc note_new
 begin
 mov rsi, rcx
 mov rdi, rdx
 mov r12, r8
 mov r13, r9
 call_ alloc, NOTE_size
 mov rbx, rax
 call_ wkeep, rsi
 mov [rbx + NOTE.app], rax
 call_ wkeep, rdi
 mov [rbx + NOTE.aumid], rax
 call_ wkeep, r12
 mov [rbx + NOTE.title], rax
 call_ wkeep, r13
 mov [rbx + NOTE.body], rax
 ; In one piece; without a body the app stands there.
 mov rcx, r13
 cmp word [r13], 0
 cmove rcx, rsi
 call wkeep
 mov [rbx + NOTE.line], rax
.next:
 cmp word [rax], 0
 je .label
 cmp word [rax], 10
 jne .on
 mov word [rax], ' '
.on:
 add rax, 2
 jmp .next
.label:
 lw rdx, ": "
 call_ wjoin, rsi
 call_ wjoin, rax, r12
 lw rdx, ". "
 call_ wjoin, rax
 call_ wjoin, rax, r13
 call wkeep_
 mov [rbx + NOTE.label], rax
 mov dword [rbx + NOTE.face + PHOTO.how], 128
 mov dword [rbx + NOTE.face + PHOTO.tell], TP_NOTES | TP_BAR
 mov dword [rbx + NOTE.icon + PHOTO.how], 128
 mov dword [rbx + NOTE.icon + PHOTO.tell], TP_NOTES | TP_BAR
 mov rax, rbx
 leave_
wkeep_:
 mov rcx, rax
 jmp wkeep
endproc
; Finds the app, the picture of it, and the picture of whoever wrote NOTE rcx.
proc note_look_up
 local %$round
 begin
 mov rbx, rcx
 mov rcx, [rbx + NOTE.aumid]
 cmp word [rcx], 0
 je .face
 call_ note_sender, rbx
 mov [rbx + NOTE.rec], rax
 test rax, rax
 jnz .face
 ; No app of the list. What a program registered for its notifications, when there is something
 call_ note_registered, [rbx + NOTE.aumid]
 mov [rbx + NOTE.icon + PHOTO.path], rax
.face:
 call_ note_xml, dword [rbx + NOTE.data]
 test rax, rax
 jz .out
 call_ note_face, rax, &%$round
 test rax, rax
 jz .out
 call_ wkeep, rax
 mov [rbx + NOTE.face + PHOTO.path], rax
 mov eax, [%$round]
 mov [rbx + NOTE.round], eax
.out:
 leave_
endproc
; The app that sent NOTE rcx → rax: REC, or 0
proc note_sender
 begin
 mov rbx, rcx
 call_ app_of, [rbx + NOTE.aumid]
 test rax, rax
 jnz .out
 ; `App.something` belongs to `App`: the longest that fits
 mov rsi, [apps]
 mov edi, [apps_n]
 xor r12d, r12d
 xor r13d, r13d
.next:
 test edi, edi
 jz .named
 call_ wstarts, [rbx + NOTE.aumid], [rsi + REC.id]
 test eax, eax
 jz .on
 call_ wlen, [rsi + REC.id]
 mov rcx, [rbx + NOTE.aumid]
 cmp word [rcx + rax * 2], '.'
 jne .on
 cmp eax, r12d
 jbe .on
 mov r12d, eax
 mov r13, rsi
.on:
 add rsi, REC_size
 dec edi
 jmp .next
.named:
 mov rax, r13
 test rax, rax
 jnz .out
 mov rcx, [rbx + NOTE.app]
 cmp word [rcx], 0
 je .out
 mov rsi, [apps]
 mov edi, [apps_n]
.name:
 test edi, edi
 jz .none
 call_ wsame, [rbx + NOTE.app], [rsi + REC.name]
 test eax, eax
 jnz .this
 add rsi, REC_size
 dec edi
 jmp .name
.this:
 mov rax, rsi
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; The picture that was registered for app id rcx → rax: a path that stays, or 0
proc note_registered
 local %$b, 1040
 local %$n
 begin
 mov rdx, rcx
 lw rcx, "Software\Classes\AppUserModelId\"
 call wjoin
 mov rsi, rax
 mov rbx, 0x80000001        ; the user's, then everybody's
.root:
 mov dword [%$n], 1040
 lw r8, "IconUri"
 inv RegGetValueW, rbx, rsi, _, 2, 0, &%$b, &%$n
 test eax, eax
 jz .there
 inc rbx
 cmp ebx, 0x80000002
 jbe .root
 xor eax, eax
 jmp .out
.there:
 call_ wkeep, &%$b
.out:
 leave_
endproc

; --- faces ---

; The original text (XML) of notification ecx, from the list Windows itself keeps → rax: until the end of the turn, or 0. The official
; way in leaves out its pictures; if this ever stops working, there are icons instead.
proc note_xml
 local %$db
 local %$st
 local %$dir, 600
 begin
 mov r12d, ecx
 xor r13d, r13d
 call note_sql
 test eax, eax
 jz .out
 lw rcx, "LOCALAPPDATA"
 inv GetEnvironmentVariableW, _, &%$dir, 260
 test eax, eax
 jz .out
 lw rdx, "\Microsoft\Windows\Notifications\wpndatabase.db"
 call_ wjoin, &%$dir
 call_ to_utf8, rax
 mov qword [%$db], 0
 mov qword [%$st], 0
 call_ [sql_open], rax, &%$db, 1, 0
 test eax, eax
 jnz .close
 call_ [sql_prepare], [%$db], &.question, -1, &%$st, 0
 test eax, eax
 jnz .close
 call_ [sql_bind], [%$st], 1, r12
 call_ [sql_step], [%$st]
 cmp eax, 100               ; a row
 jne .end
 call_ [sql_blob], [%$st], 0
 mov rsi, rax
 call_ [sql_bytes], [%$st], 0
 test rsi, rsi
 jz .end
 test eax, eax
 jle .end
 call_ from_utf8, rsi, rax
 mov r13, rax
.end:
 call_ [sql_end], [%$st]
.close:
 ; It has to be closed even when opening it failed.
 call_ [sql_close], [%$db]
.out:
 mov rax, r13
 leave_
[section .rdata]
.question: db "SELECT Payload FROM Notification WHERE Id = ?1 ORDER BY ArrivalTime DESC LIMIT 1", 0
__?SECT?__
endproc
; Loads the SQLite that comes with Windows → eax: 1 when it is there
proc note_sql
 begin
 cmp qword [sql_end], 0
 jne .yes
 lw rcx, "winsqlite3.dll"
 inv LoadLibraryExW, _, 0, 0x800
 test rax, rax
 jz .out
 mov rbx, rax
%macro sql_ 2
[section .rdata]
%%n: db %2, 0
__?SECT?__
 inv GetProcAddress, rbx, &%%n
 test rax, rax
 jz .out
 mov [%1], rax
%endmacro
 sql_ sql_open, "sqlite3_open_v2"
 sql_ sql_close, "sqlite3_close"
 sql_ sql_prepare, "sqlite3_prepare_v2"
 sql_ sql_bind, "sqlite3_bind_int64"
 sql_ sql_step, "sqlite3_step"
 sql_ sql_blob, "sqlite3_column_blob"
 sql_ sql_bytes, "sqlite3_column_bytes"
 sql_ sql_end, "sqlite3_finalize"
.yes:
 mov eax, 1
.out:
 leave_
endproc
; The picture in XML text rcx that stands in for the icon of the app → rax: its path when it is a file of this computer, or 0; dword [rdx]: 1 when it is
; to be round
proc note_face
 local %$round
 begin
 mov rsi, rcx
 mov [%$round], rdx
 mov dword [rdx], 0
.tag:
 lw rdx, "<image"
 inv StrStrW, rsi, rdx
 test rax, rax
 jz .none
 lea rbx, [rax + 12]
 call_ wfind, rbx, '>'
 test rax, rax
 jz .none
 mov rsi, rax
 mov word [rsi], 0          ; the end of the tag for a moment
 lw rdx, "placement"
 call_ note_attribute, rbx
 test rax, rax
 jz .on
 lw rdx, "appLogoOverride"
 inv lstrcmpiW, rax, rdx
 test eax, eax
 jz .this
.on:
 mov word [rsi], '>'
 jmp .tag
.this:
 lw rdx, "hint-crop"
 call_ note_attribute, rbx
 test rax, rax
 jz .source
 lw rdx, "circle"
 inv lstrcmpiW, rax, rdx
 test eax, eax
 jnz .source
 mov rax, [%$round]
 mov dword [rax], 1
.source:
 lw rdx, "src"
 call_ note_attribute, rbx
 mov word [rsi], '>'
 test rax, rax
 jz .none
 call_ note_file, rax
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
extern wfind
; Value of attribute rdx in tag rcx → rax: until the end of the turn, or 0
proc note_attribute
 begin
 mov rbx, rcx
 mov rsi, rcx
 mov rdi, rdx
 call_ wlen, rdi
 mov r12, rax
.look:
 inv StrStrW, rsi, rdi
 test rax, rax
 jz .none
 lea rsi, [rax + r12 * 2]
 cmp rax, rbx
 je .look
 movzx eax, word [rax - 2]
 call stash_is_white
 jne .look
 mov rcx, rsi
 call .space
 cmp word [rcx], '='
 jne .look
 add rcx, 2
 call .space
 mov r13w, [rcx]
 cmp r13w, '"'
 je .quoted
 cmp r13w, "'"
 jne .none
.quoted:
 lea rsi, [rcx + 2]
 movzx edx, r13w
 call_ wfind, rsi
 test rax, rax
 jz .none
 sub rax, rsi
 mov r12, rax
 lea rcx, [rax + 2]
 call scratch
 mov rcx, r12
 shr rcx, 1
 mov rdi, rax
 mov rbx, rax
 rep movsw
 call_ note_plain, rbx
 mov rax, rbx
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
; Skips space at rcx.
.space:
 movzx eax, word [rcx]
 test eax, eax
 jz .word
 call stash_is_white
 jne .word
 add rcx, 2
 jmp .space
.word:
 ret
endproc
; Turns `&amp;` and the like in text rcx into what they stand for.
proc note_plain
 begin
 mov rsi, rcx
 mov rdi, rcx
.next:
 mov ax, [rsi]
 cmp ax, '&'
 jne .put
 lea rbx, [.names]
.name:
 cmp word [rbx], 0
 je .put
 call_ wstarts, rsi, &rbx + 2
 test eax, eax
 jz .on
 call_ wlen, &rbx + 2
 lea rsi, [rsi + rax * 2 - 2]
 mov ax, [rbx]
 jmp .put
.on:
 add rbx, 16
 jmp .name
.put:
 stosw
 add rsi, 2
 test ax, ax
 jnz .next
 leave_
[section .rdata]
align 2
%macro name_ 2
%%n: dw %1, __utf16__(%2)
 times 16 - ($ - %%n) db 0
%endmacro
.names:
 name_ '"', "&quot;"
 name_ "'", "&apos;"
 name_ '<', "&lt;"
 name_ '>', "&gt;"
 name_ '&', "&amp;"
 dw 0
__?SECT?__
endproc
; `C:\…` or `file:///C:/…` in rcx → rax: a path until the end of the turn. Whatever would have to be fetched is left alone: 0
proc note_file
 begin
 mov rsi, rcx
 lw rdx, "file:"
 inv StrCmpNIW, rsi, rdx, 5
 test eax, eax
 jnz .path
 add rsi, 10
.stroke:
 cmp word [rsi], '/'
 jne .decode
 add rsi, 2
 jmp .stroke
.decode:
 ; `%C4%85` back into letters, by way of UTF-8
 call_ to_utf8, rsi
 mov rsi, rax
 mov rdi, rax
 mov rbx, rax
.byte:
 mov al, [rsi]
 inc rsi
 cmp al, '%'
 jne .put
 movzx ecx, byte [rsi]
 call .hex
 jc .put
 mov edx, ecx
 movzx ecx, byte [rsi + 1]
 call .hex
 jc .put
 shl edx, 4
 or edx, ecx
 mov al, dl
 add rsi, 2
 mov [rdi], al
 inc rdi
 jmp .byte
.put:
 mov [rdi], al
 inc rdi
 test al, al
 jnz .byte
 mov rdx, rdi
 sub rdx, rbx
 call_ from_utf8, rbx, _
 mov rsi, rax
.path:
 mov rcx, rsi
.turn:
 cmp word [rcx], '/'
 jne .turned
 mov word [rcx], '\'
.turned:
 cmp word [rcx], 0
 lea rcx, [rcx + 2]
 jne .turn
 movzx eax, word [rsi]
 or eax, 32
 sub eax, 'a'
 cmp eax, 25
 ja .none
 cmp dword [rsi + 2], ':' | '\' << 16
 jne .none
 cmp word [rsi + 6], 0
 je .none
 mov rax, rsi
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
; Digit cl → ecx; carry flag when it is none
.hex:
 sub ecx, '0'
 cmp ecx, 10
 jb .digit
 add ecx, '0'
 or ecx, 32
 sub ecx, 'a' - 10
 cmp ecx, 10
 jb .bad
 cmp ecx, 16
 jae .bad
.digit:
 clc
 ret
.bad:
 stc
 ret
endproc

; --- in the pill ---

; How long the pill shows something → eax: milliseconds
proc note_patience
 begin
 lw rcx, "alerts.seconds"
 call_ cfg_int, _, 6
 cmp eax, 2
 jge .most
 mov eax, 2
.most:
 cmp eax, 60
 jle .out
 mov eax, 60
.out:
 imul eax, eax, 1000
 leave_
endproc
; eax: 1 when app id rcx is one of those that are not to be heard
proc note_muted
 begin
 mov rsi, rcx
 cmp word [rsi], 0
 je .no
 call_ wlen, rsi
 mov r12, rax
 lw rcx, "alerts.muted"
 call cfg_get
 mov rbx, rax
.next:
 test rbx, rbx
 jz .no
 cmp word [rbx], 0
 je .no
 call_ wstarts, rbx, rsi
 test eax, eax
 jz .on
 movzx eax, word [rbx + r12 * 2]
 test eax, eax
 jz .yes
 cmp eax, '|'
 je .yes
.on:
 call_ wfind, rbx, '|'
 test rax, rax
 jz .no
 lea rbx, [rax + 2]
 jmp .next
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; NOTE rcx is new: a code is offered, everything else shown for a moment.
proc note_news
 begin
 mov rbx, rcx
 mov rax, [rbx + NOTE.title]
 mov ax, [rax]
 mov rcx, [rbx + NOTE.body]
 or ax, [rcx]
 jz .out
 call_ note_muted, [rbx + NOTE.aumid]
 test eax, eax
 jnz .out
 lea rdx, [note_break]
 call_ wjoin, [rbx + NOTE.title]
 call_ wjoin, rax, [rbx + NOTE.body]
 mov rsi, rax
 ; The same thing said twice: by a program and by the phone, or as a balloon that Windows turns into a notification
 mov rdi, 0xcbf29ce484222325
 mov r8, 0x100000001b3
 mov rcx, rsi
.sum:
 movzx eax, word [rcx]
 test eax, eax
 jz .summed
 xor rdi, rax
 imul rdi, r8
 add rcx, 2
 jmp .sum
.summed:
 inv GetTickCount64
 mov r12, rax
 mov rcx, rax
 xchg rcx, [said_at]
 mov rdx, rdi
 xchg rdx, [said]
 cmp rdx, rdi
 jne .new
 sub rax, rcx
 cmp rax, 4000
 jb .out
.new:
 ; The Snipping Tool tells about the screenshot that the pill already shows.
 lw rdx, "Microsoft.ScreenSketch_"
 call_ wstarts, [rbx + NOTE.aumid]
 test eax, eax
 jz .code
 mov rax, [shot_at]
 test rax, rax
 jz .code
 sub r12, rax
 cmp r12, 5000
 jb .out
.code:
 lw rcx, "alerts.codes"
 call_ cfg_int, _, 1
 test eax, eax
 jz .show
 call_ code_find, rsi
 test rax, rax
 jz .show
 mov rdx, [rbx + NOTE.title]
 cmp word [rdx], 0
 cmove rdx, [rbx + NOTE.app]
 call_ code_offer, rax, _
 jmp .out
.show:
 lw rcx, "alerts.in_pill"
 call_ cfg_int, _, 1
 test eax, eax
 jz .out
 call note_quiet
 test eax, eax
 jnz .out
 call_ note_show, rbx
.out:
 leave_
endproc
; The pill shows NOTE rcx.
proc note_show
 begin
 mov rbx, rcx
 call note_patience
 mov esi, eax
 inv GetTickCount64
 add rax, rsi
 mov [toast_until], rax
 mov [toast_now], rbx
 lea edx, [rsi + 20]
 call_ clip_after, T_TOAST, _
 call_ changed, TP_NOTES | TP_BAR
 leave_
endproc
; Lets go of what the pill shows when its time is over.
proc note_expire
 begin
 cmp qword [toast_now], 0
 je .out
 inv GetTickCount64
 cmp rax, [toast_until]
 jb .out
 mov qword [toast_now], 0
 call_ changed, TP_NOTES | TP_BAR
.out:
 leave_
endproc
; A message of our own: title rcx, more about it rdx. From any thread.
proc note_say
 begin
 mov r9, rdx
 mov r8, rcx
 lw rcx, "Smooth"
 lw rdx, ""
 call_ note_new, _, _, _, _
 mov rbx, rax
 call stash_utc
 mov [rbx + NOTE.at], rax
 mov rsi, rbx
 xchg rsi, [note_ours]
 call_ note_show, rbx
 test rsi, rsi
 jz .out
 call_ note_bury, rsi
.out:
 leave_
endproc

; --- on Home ---

; Whoever sent NOTE rcx in rectangle rdx: their picture with the app in the corner, or just the app. The pill uses it, too.
proc note_picture
 local %$r, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 call_ p_sees, rsi
 jz .out
 cmp qword [rbx + NOTE.face + PHOTO.path], 0
 je .app
 call_ photo_want, &rbx + NOTE.face
 test rax, rax
 jz .app
 mf xmm2, [rsi + 12], mul, 0.26
 cmp dword [rbx + NOTE.round], 0
 je .corners
 mf xmm2, [rsi + 12], mul, 0.5
.corners:
 call_ photo_cover, rax, rsi
 mov rax, [rbx + NOTE.aumid]
 cmp word [rax], 0
 je .out
 mf xmm0, [rsi + 12], mul, 0.5
 cvtss2si eax, xmm0
 cvtsi2ss xmm3, eax
 mf xmm4, [rsi], add, [rsi + 8], sub, xmm3, add, 3.0
 mf xmm5, [rsi + 4], add, [rsi + 12], sub, xmm3, add, 3.0
 rect_ %$r, xmm4, xmm5, xmm3, xmm3
 lea rsi, [%$r]
.app:
 mov rcx, [rbx + NOTE.rec]
 test rcx, rcx
 jz .unknown
 call_ ui_picture, rcx, rsi
 jmp .out
.unknown:
 mov rax, [rbx + NOTE.aumid]
 cmp word [rax], 0
 jne .registered
 mf xmm0, [rsi + 12], mul, 56.0
 cvtss2si r8d, xmm0
 call_ p_icon, 0xEA8F, rsi, _, &c_text
 jmp .out
.registered:
 cmp qword [rbx + NOTE.icon + PHOTO.path], 0
 je .letter
 call_ photo_want, &rbx + NOTE.icon
 test rax, rax
 jz .letter
 mf xmm2, [rsi + 12], mul, 0.26
 call_ photo_cover, rax, rsi
 jmp .out
.letter:
 call_ ui_letter, [rbx + NOTE.app], rsi
.out:
 leave_
endproc
; Rows of 62 and a button below them
proc notes_rows
 local %$a, 16
 local %$r, 16
 begin
 copy_ %$a, p_area
 mov rbx, [notes_now]
 test rbx, rbx
 jz .button
 xor esi, esi
.next:
 cmp rsi, [rbx + LIST.n]
 jae .button
 cut top, %$a, 62.0, %$r
 call_ note_row, [rbx + LIST.at + rsi * 8], &%$r
 inc esi
 jmp .next
.button:
 middle %$a, 170.0, 28.0, %$r
 lw rdx, "Clear everything"
 call_ ui_press, &%$r, _, NOTES_CLEAR, 0, 2, 0
 leave_
endproc
; NOTE rcx in rectangle rdx, which gets used up
proc note_row
 local %$i, 16
 local %$b, 16
 local %$q
 begin
 mov rbx, rcx
 mov rsi, rdx
 call_ p_sees, rsi
 jz .out
 mf xmm3, [rsi + 4], add, 1.0
 mf xmm4, [rsi + 12], sub, 2.0
 rect_ %$i, [rsi], xmm3, [rsi + 8], xmm4
 mov dword [%$q], __float32__(12.0)
 call_ spot, &%$i, NOTE_OPEN, [rbx + NOTE.data], [rbx + NOTE.label], dword [%$q]
 cut left, rsi, 8.0, _
 cut left, rsi, 34.0, %$i
 middle %$i, 32.0, 32.0, %$b
 call_ note_picture, rbx, &%$b
 cut left, rsi, 10.0, _
 cut right, rsi, 30.0, %$i
 middle %$i, 28.0, 28.0, %$b
 lw rax, "Dismiss"
 call_ ui_icon_button, &%$b, 0xE711, NOTE_DROP, [rbx + NOTE.data], rax
 mf xmm3, [rsi], add, [rsi + 8], sub, 60.0
 mf xmm4, [rsi + 4], add, 8.0
 rect_ %$i, xmm3, xmm4, 56.0, 16.0
 call_ stash_ago, [rbx + NOTE.at]
 text_ rax, &%$i, 1150, 400 | RIGHT, &c_faint
 mf xmm3, [rsi + 4], add, 6.0
 mf xmm4, [rsi + 8], sub, 64.0
 rect_ %$i, [rsi], xmm3, xmm4, 20.0
 text_ [rbx + NOTE.title], &%$i, 1300, 600, &c_text
 mf xmm3, [rsi + 4], add, 25.0
 rect_ %$i, [rsi], xmm3, [rsi + 8], 32.0
 text_ [rbx + NOTE.line], &%$i, 1200, 400 | WRAP, &c_dim
.out:
 leave_
endproc

; ecx: one of the NOTE_ acts, rdx: number of the notification → eax: an answer
proc notes_act
 begin
 mov esi, ecx
 mov edi, edx
 cmp ecx, NOTES_CLEAR
 je .clear
 cmp ecx, NOTE_DROP
 je .drop
 cmp ecx, NOTE_OPEN
 je .open
 xor eax, eax
 jmp .out
.clear:
 call_ note_order, CLEAR
 call_ alloc, 8
 call_ note_swap, rax
 mov qword [toast_now], 0
 jmp .lay
.drop:
 call_ note_dismiss, rdi
.lay:
 call_ changed, TP_NOTES | TP_BAR
 mov eax, LAY
 jmp .out
.open:
 ; Words of our own lead nowhere.
 test edi, edi
 jz .shown
 call_ note_in_list, [notes_now], rdi
 test rax, rax
 jnz .this
.shown:
 mov rax, [toast_now]
 test rax, rax
 jz .shut
 cmp [rax + NOTE.data], edi
 jne .shut
.this:
 mov rbx, rax
 call_ note_dismiss, rdi
 call_ changed, TP_NOTES | TP_BAR
 cmp dword [demo_on], 0
 jne .shut
 mov rcx, [rbx + NOTE.aumid]
 cmp word [rcx], 0
 je .shut
 mov rax, [rbx + NOTE.rec]
 test rax, rax
 jz .start
 mov rcx, [rax + REC.id]
.start:
 call open
.shut:
 mov eax, SHUT
.out:
 leave_
endproc
; Notification ecx goes, here and in the list of Windows.
proc note_dismiss
 begin
 mov edi, ecx
 mov rax, [toast_now]
 test rax, rax
 jz .list
 cmp [rax + NOTE.data], edi
 jne .list
 mov qword [toast_now], 0
.list:
 test edi, edi
 jz .out
 call_ note_order, rdi
 inv AcquireSRWLockExclusive, &note_lock
 mov rbx, [notes_now]
 inv ReleaseSRWLockExclusive, &note_lock
 test rbx, rbx
 jz .out
 mov rcx, [rbx + LIST.n]
 lea rcx, [rcx * 8 + 8]
 call alloc
 mov r12, rax
 xor ecx, ecx
.next:
 cmp rcx, [rbx + LIST.n]
 jae .swap
 mov rax, [rbx + LIST.at + rcx * 8]
 inc rcx
 cmp [rax + NOTE.data], edi
 je .next
 mov rdx, [r12 + LIST.n]
 mov [r12 + LIST.at + rdx * 8], rax
 inc qword [r12 + LIST.n]
 jmp .next
.swap:
 call_ note_swap, r12
.out:
 leave_
endproc

; The made-up day
proc notes_demo
 begin
 cmp qword [notes_now], 0
 jne .out
 call_ alloc, 24
 mov r12, rax
 lea rsi, [.things]
 mov edi, 1
.next:
 cmp qword [rsi], 0
 je .shown
 call_ note_new, [rsi], [rsi + 8], [rsi + 16], [rsi + 24]
 mov rbx, rax
 mov [rbx + NOTE.data], rdi
 call_ demo_rec, [rsi + 8], [rsi]
 mov [rbx + NOTE.rec], rax
 call stash_utc
 sub rax, [rsi + 32]
 mov [rbx + NOTE.at], rax
 call_ note_sorted, r12, rbx
 add rsi, 40
 inc edi
 jmp .next
.shown:
 call_ note_swap, r12
.out:
 leave_
[section .data]
align 8
.things:
 dq .mail, .edge, .olek, .prints, 240
 dq .calendar, .notepad, .review, .room, 3000
 dq 0
.mail: dw W("Mail"), 0
.edge: dw W("MSEdge"), 0
.olek: dw W("Olek Kowal"), 0
.prints: dw W("Are we still on for tomorrow? I can bring the prints."), 0
.calendar: dw W("Calendar"), 0
.notepad: dw W("Microsoft.WindowsNotepad_8wekyb3d8bbwe!App"), 0
.review: dw W("Design review"), 0
.room: dw W("Starts in 15 minutes in the small room"), 0
__?SECT?__
endproc
