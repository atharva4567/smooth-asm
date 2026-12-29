; The keys the shell answers instead of Windows. The hook has a thread to itself: whatever the rest of the program
; does, typing stays immediate. Every key it does not know passes untouched.
;
; It is off unless a setting says 1 in so many words: general.win_key, general.alt_tab, general.media_keys (volume and
; mute), general.clips_key (only while feeds.clipboard is not 0).
;
; What it remembers: which modifiers are down, and for each key whether its press was kept from Windows, so that the release
; can be kept too. No order, no time, no text, and nothing of it goes anywhere but to our own window.
%include "macros.inc"
%include "model.inc"
%include "panel.inc"
%include "keys.inc"
extern cfg_int

OURS equ 0x534d4f4f         ; marks what is pressed here, so that the hook lets it pass
MEANS_NOTHING equ 0xE8

section .bss
global switching
switching: resd 1           ; the window switcher is at work; the hook sets it, whoever ends the switcher clears it
keys_on: resd 1             ; ON_ bits
running: resd 1             ; there is a thread
asked: resd 1               ; and there should be one
thread_id: resd 1
; How far the keys are
k_win: resd 1
k_used: resd 1              ; something else was pressed while Win was down, and Windows saw it
k_kept: resd 1              ; something was pressed and kept, so Windows thinks Win was pressed alone
k_alt: resd 1
k_shift: resd 1
k_alt_kept: resd 1
KEPT_ equ $ - k_win
eaten: resd 8               ; a bit for each key whose press never got to Windows
section .text

; Forgets everything about keys.
proc keys_reset
 begin
 xor eax, eax
 lea rdi, [k_win]
 mov ecx, KEPT_ / 4 + 8
 rep stosd
 leave_
endproc

; What to do with one key event. No calls to Windows, so it can be tried out.
; ecx: key, edx: 1 for down, r8d: H_ bits, r9d: ON_ bits → eax: K_ bits, edx: message or 0, r8d: its number
proc keys_step
 begin
 mov ebx, ecx
 mov esi, edx
 mov edi, r8d
 mov r12d, r9d
 xor r13d, r13d             ; the answer
 xor r14d, r14d             ; message
 xor r15d, r15d             ; number
 bt [eaten], ebx
 jnc .was
 or edi, H_THIS
.was:
 cmp ebx, VK_LWIN
 je .win
 cmp ebx, VK_RWIN
 je .win
 cmp ebx, VK_LMENU
 je .alt
 cmp ebx, VK_RMENU
 je .alt
 cmp ebx, VK_MENU
 je .alt
 cmp ebx, VK_LSHIFT
 je .shift
 cmp ebx, VK_RSHIFT
 je .shift
 cmp ebx, VK_SHIFT
 je .shift
 cmp ebx, VK_LCONTROL
 je .ctrl
 cmp ebx, VK_RCONTROL
 je .ctrl
 cmp ebx, VK_CONTROL
 je .ctrl
 ; Some releases never arrive: after Win+L they go to the lock screen, and a program running as administrator keeps its keys
 ; to itself. Without this the letters typed next would be taken for shortcuts.
 xor eax, eax
 test edi, H_WIN
 jnz .alt_too
 mov [k_win], eax
.alt_too:
 test edi, H_ALT
 jnz .shift_too
 mov [k_alt], eax
.shift_too:
 test edi, H_SHIFT
 jnz .agreed
 mov [k_shift], eax
.agreed:
 test r12d, ON_VOLUME
 jz .tab
 cmp dword [k_win], 0
 jne .tab
 cmp ebx, VK_VOLUME_UP
 je .up
 cmp ebx, VK_VOLUME_DOWN
 je .down
 cmp ebx, VK_VOLUME_MUTE
 je .mute
.tab:
 cmp dword [k_alt], 0
 je .with_win
 cmp ebx, VK_TAB
 jne .switching
 test r12d, ON_TAB
 jz .switching
 cmp dword [k_win], 0
 jne .switching
 mov dword [k_alt_kept], 1
 mov r15d, [k_shift]
 mov ecx, M_SWITCH
 jmp .taken
.switching:
 test r12d, ON_SWITCHING
 jz .with_win
 mov dword [k_alt_kept], 1
 mov r15d, ebx
 mov ecx, M_SWITCH_KEY
 jmp .taken
.with_win:
 cmp dword [k_win], 0
 je .settle
 cmp ebx, VK_V
 jne .others
 test r12d, ON_CLIPS
 jz .others
 mov eax, [k_alt]
 or eax, [k_shift]
 jnz .others
 test edi, H_CTRL
 jnz .others
 mov dword [k_kept], 1
 mov ecx, M_CLIPS
.once:
 ; Holding it does not repeat.
 or r13d, K_KEEP
 test edi, H_THIS
 jnz .settle
 jmp .told
.others:
 test esi, esi
 jz .settle
 mov dword [k_used], 1
 jmp .settle
.up:
 mov r15d, 2
 mov ecx, M_VOLUME
 jmp .taken
.down:
 mov r15, -2
 mov ecx, M_VOLUME
 jmp .taken
.mute:
 mov ecx, M_MUTE
 jmp .once
; Ours, and Windows does not hear of it; told when it goes down.
.taken:
 or r13d, K_KEEP
.told:
 test esi, esi
 cmovnz r14d, ecx
 jmp .settle

.win:
 test esi, esi
 jz .win_up
 test edi, H_THIS
 jnz .settle
 mov dword [k_win], 1
 mov dword [k_used], 0
 mov dword [k_kept], 0
 jmp .settle
.win_up:
 mov dword [k_win], 0
 cmp dword [k_used], 0
 jne .settle
 cmp dword [k_kept], 0
 jne .hide
 test r12d, ON_WIN
 jz .settle
 mov r14d, M_WIN
.hide:
 or r13d, K_MASK
 jmp .settle
.alt:
 mov [k_alt], esi
 test esi, esi
 jnz .alt_down
 test r12d, ON_SWITCHING
 mov eax, M_SWITCH_DONE
 cmovnz r14d, eax
 cmp dword [k_alt_kept], 0
 je .alt_down
 mov dword [k_alt_kept], 0
 or r13d, K_MASK
.alt_down:
 cmp dword [k_win], 0
 je .settle
 mov dword [k_used], 1
 jmp .settle
.shift:
 mov [k_shift], esi
 jmp .settle
.ctrl:
 test esi, esi
 jz .settle
 cmp dword [k_win], 0
 je .settle
 mov dword [k_used], 1

.settle:
 ; A release has to go where the press went. If Windows saw one and not the other, the key would stay down for every
 ; program.
 test esi, esi
 jnz .pressed
 and r13d, ~K_KEEP
 btr [eaten], ebx
 jnc .out
 or r13d, K_KEEP
 jmp .out
.pressed:
 test r13d, K_KEEP
 jnz .kept
 btr [eaten], ebx
 jmp .out
.kept:
 test edi, H_THIS
 jnz .out
 bts [eaten], ebx
.out:
 mov eax, r13d
 mov edx, r14d
 mov r8, r15
 leave_
endproc

; Adds bits %2 to edi when key %1 is down.
%macro held_ 2
 inv GetAsyncKeyState, %1
 test ax, ax
 jns %%no
 or edi, %2
%%no:
%endmacro
; Key ecx goes down (edx 1) or up → eax: 1 when it is kept from Windows
proc keys_event
 begin
 mov ebx, ecx
 mov esi, edx
 mov r12d, [keys_on]
 cmp dword [switching], 0
 je .quiet
 or r12d, ON_SWITCHING
 jmp .look
.quiet:
 ; Nearly every key is one of these: no modifier, none held that matters, nothing of ours.
 mov eax, [k_win]
 or eax, [k_alt]
 jnz .look
 cmp ebx, VK_LWIN
 je .look
 cmp ebx, VK_RWIN
 je .look
 lea eax, [rbx - VK_SHIFT]
 cmp eax, VK_MENU - VK_SHIFT
 jbe .look
 lea eax, [rbx - VK_LSHIFT]
 cmp eax, VK_RMENU - VK_LSHIFT
 jbe .look
 lea eax, [rbx - VK_VOLUME_MUTE]
 cmp eax, VK_VOLUME_UP - VK_VOLUME_MUTE
 jbe .look
 xor eax, eax
 btr [eaten], ebx
 jnc .out
 test esi, esi
 setz al
 jmp .out
.look:
 xor edi, edi
 held_ VK_LWIN, H_WIN
 held_ VK_RWIN, H_WIN
 held_ VK_MENU, H_ALT
 held_ VK_SHIFT, H_SHIFT
 held_ VK_CONTROL, H_CTRL
 held_ rbx, H_THIS
 call_ keys_step, rbx, rsi, rdi, r12
 mov r13d, eax
 mov r14d, edx
 mov r15, r8
 test r12d, ON_SWITCHING
 jz .tell
 ; Alt was let go where this could not see it.
 cmp ebx, VK_LMENU
 je .tell
 cmp ebx, VK_RMENU
 je .tell
 cmp ebx, VK_MENU
 je .tell
 cmp dword [k_alt], 0
 jne .tell
 test edi, H_ALT
 jnz .tell
 mov dword [switching], 0
 inv PostMessageW, [input_w], M_SWITCH_DONE, 0, 0
.tell:
 test r14d, r14d
 jz .mask
 ; Set before the shell gets to it, so the next key already goes to the switcher, and one that comes after the end does not.
 cmp r14d, M_SWITCH
 jne .done
 mov dword [switching], 1
.done:
 cmp r14d, M_SWITCH_DONE
 jne .post
 mov dword [switching], 0
.post:
 inv PostMessageW, [input_w], r14, r15, 0
.mask:
 test r13d, K_MASK
 jz .answer
 call keys_mask
.answer:
 mov eax, r13d
 and eax, K_KEEP
.out:
 leave_
endproc
; Presses a key that means nothing to anyone.
proc keys_mask
 local %$i, INPUT_size * 2
 begin
 lea rdi, [%$i]
 xor eax, eax
 mov ecx, INPUT_size * 2 / 8
 rep stosq
 mov ecx, OURS
 mov dword [%$i], INPUT_KEYBOARD
 mov word [%$i + 8 + KEYBDINPUT.w_vk], MEANS_NOTHING
 mov [%$i + 8 + KEYBDINPUT.dw_extra_info], rcx
 mov dword [%$i + INPUT_size], INPUT_KEYBOARD
 mov word [%$i + INPUT_size + 8 + KEYBDINPUT.w_vk], MEANS_NOTHING
 mov dword [%$i + INPUT_size + 8 + KEYBDINPUT.dw_flags], 2 ; up
 mov [%$i + INPUT_size + 8 + KEYBDINPUT.dw_extra_info], rcx
 inv SendInput, 2, &%$i, INPUT_size
 leave_
endproc

; What Windows calls for every key: ecx: code, rdx: message, r8: KBDLLHOOKSTRUCT
proc keys_hook
 begin
 mov ebx, ecx
 mov rsi, rdx
 mov rdi, r8
 test ebx, ebx
 jnz .pass                  ; only 0 is about a key
 cmp qword [rdi + KBDLLHOOKSTRUCT.dw_extra_info], OURS
 je .pass
 movzx ecx, byte [rdi + KBDLLHOOKSTRUCT.vk_code]
 xor edx, edx
 cmp esi, 0x100
 je .down
 cmp esi, 0x104             ; the same while Alt is held
 jne .step
.down:
 inc edx
.step:
 call keys_event
 test eax, eax
 jnz .out
.pass:
 inv CallNextHookEx, 0, rbx, rsi, rdi
.out:
 leave_
endproc
; The thread of the hook, which does nothing else.
proc keys_thread
 local %$m, 48
 begin
 inv GetCurrentThread
 inv SetThreadPriority, rax, THREAD_PRIORITY_TIME_CRITICAL
 inv PeekMessageW, &%$m, 0, 0, 0, 0 ; from here on it can be sent messages
 call keys_reset
 inv GetCurrentThreadId
 xchg [thread_id], eax
 xor ebx, ebx
 cmp dword [asked], 0       ; it may be over already
 je .end
 inv GetModuleHandleW, 0
 mov rsi, rax
 inv SetWindowsHookExW, WH_KEYBOARD_LL, &keys_hook, rsi, 0
 mov rbx, rax
 test rax, rax
 jz .end
.next:
 inv GetMessageW, &%$m, 0, 0, 0
 cmp eax, 0
 jg .next
.end:
 test rbx, rbx
 jz .gone
 inv UnhookWindowsHookEx, rbx
.gone:
 mov dword [switching], 0
 mov dword [thread_id], 0
 mov dword [running], 0
 leave_
endproc

; Does what the settings say: at the start, and again when one of them has changed. Installs nothing unless one of them is 1.
; For the thread of the window.
proc keys_begin
 begin
 xor ebx, ebx
 cmp dword [demo_on], 0
 jne .none
%macro wants 2
 lw rcx, %1
 xor edx, edx
 call cfg_int
 cmp eax, 1
 jne %%no
 or ebx, %2
%%no:
%endmacro
 wants "general.win_key", ON_WIN
 wants "general.alt_tab", ON_TAB
 wants "general.media_keys", ON_VOLUME
 wants "general.clips_key", ON_CLIPS
 ; The list of Windows does the job when ours has nothing to show.
 lw rcx, "feeds.clipboard"
 mov edx, 1
 call cfg_int
 test eax, eax
 jnz .set
 and ebx, ~ON_CLIPS
.set:
 mov [keys_on], ebx
 test ebx, ebx
 jz .none
 cmp dword [running], 0
 je .start
 cmp dword [asked], 0
 jne .out                   ; it reads what is new by itself
 call keys_end              ; still on its way out
.start:
 mov eax, 1
 xchg [asked], eax
 mov dword [running], 1
 call_ spawn, &keys_thread, 0
 jmp .out
.none:
 call keys_end
.out:
 leave_
endproc
; Takes the hook away: at the end of the program, or while a game fills the screen. Waits until it is gone, a tenth of a
; second at most.
proc keys_end
 begin
 xor eax, eax
 xchg [asked], eax
 mov ecx, [thread_id]
 test ecx, ecx
 jz .wait
 inv PostThreadMessageW, rcx, 0x12, 0, 0
.wait:
 mov esi, 50
.look:
 cmp dword [running], 0
 je .out
 inv Sleep, 2
 dec esi
 jnz .look
.out:
 mov dword [switching], 0
 leave_
endproc
