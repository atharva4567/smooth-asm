; Volume, outputs and the volume of each program.
;
; One thread talks to Windows. The window sends it commands and shows at once what they will lead to; the
; thread does them, looks again and puts what it finds in place as a whole (`heard`). It sleeps until
; there is a command or Windows says that something changed.
%include "macros.inc"
%include "float.inc"
%include "model.inc"
%include "panel.inc"
%define SOUND_OWN
%include "sound.inc"
extern own, keep, release, query, alloc, wlen, wcopy, wsame, pool_mark, pool_drain, m_round
extern MMDeviceEnumerator, IID_IMMDeviceEnumerator, IID_IAudioEndpointVolume, IID_IAudioSessionManager2, IID_IAudioSessionControl2
extern IID_ISimpleAudioVolume, IID_IAudioEndpointVolumeCallback, IID_IMMNotificationClient

; Methods the list in win.inc does not have
IAudioEndpointVolume.set_master_volume_level_scalar equ 56
IAudioEndpointVolume.set_mute equ 112
IAudioSessionControl2.is_system_sounds_session equ 120
ISimpleAudioVolume.set_master_volume equ 24
ISimpleAudioVolume.set_mute equ 40
IPolicyConfig.set_default_endpoint equ 104

; Commands
C_REFRESH equ 0
C_VOLUME equ 1              ; value: 0 to 1
C_STEP equ 2                ; value: hundredths, a whole number
C_MUTE equ 3
C_OUTPUT equ 4              ; text: id
C_APP equ 5                 ; text: program, value: 0 to 1
C_APP_MUTE equ 6            ; text: program, value: 0 or 1
struc CMD
.kind: resd 1
.value: resd 1
.text: resq 1
endstruc
MOST_CMDS equ 64
KEPT equ 8                  ; how many states stay after a new one has come; a power of two
DRAG equ 400                ; this long after a slider moved the window knows better than Windows

section .data
align 8
global heard
heard: dq nothing_heard     ; HEARD; the window may change what it shows in it
; The two objects Windows tells about changes. They stay forever, so nobody counts.
volume_ear: dq volume_calls, IID_IAudioEndpointVolumeCallback
output_ear: dq output_calls, IID_IMMNotificationClient
volume_calls: dq ear_query, ear_count, ear_count, ear_heard
output_calls: dq ear_query, ear_count, ear_count, ear_heard, ear_nothing, ear_nothing, ear_heard, ear_nothing

section .rdata
align 8
; The part of Windows that chooses the output. It is not in the documentation, but the only way, and the
; same since Windows 7.
POLICY: dd 0x870af99c
 dw 0x171d, 0x4f9e
 dq 0xc92b0cf43de60daf
POLICY_CONFIG: dd 0xf8679f50
 dw 0x850a, 0x41cf
 dq 0xc89002290f43729c
PKEY_name: dd 0xa45c254e
 dw 0xdf1c, 0x4efd
 dq 0xe050a846d1672080
 dd 14
align 8
PKEY_form: dd 0x1da5d803
 dw 0xd492, 0x4edd
 dq 0x0e7feeffc0e0238c
 dd 0
wide empty, 0

section .bss
alignb 8
global sound_until, sound_name, sound_phones
sound_name: resq 1          ; what the output in use is called, 0 when there is none
sound_phones: resq 1        ; 1 when it is worn on the head
sound_until: resq 1         ; the volume was changed by a key: worth showing until then (GetTickCount64)
mine_until: resq 1          ; a slider is being dragged
wake_: resq 1
lock_: resq 1
texts: resq 1               ; all texts ever seen, each with the address of the next in front
enum_: resq 1
open_id: resq 1             ; the output that is listened to
open_d: resq 1
open_v: resq 1
cmds: resb CMD_size * MOST_CMDS
cmds_n: resd 1
watch: resd 1               ; somebody looks at the list of programs
kept_at: resd 1
alignb 8
nothing_heard: resb HEARD_size
fresh: resb HEARD_size      ; in the making
told: resb HEARD_size       ; what the window was told last
kept: resb HEARD_size * KEPT

section .text
; --- the objects for Windows ---

; Asks object rcx for its side rdx → [r8]
ear_query:
 mov rax, [rdx]
 mov r9, [rdx + 8]
 mov r10, [rcx + 8]
 cmp rax, [r10]
 jne .plain
 cmp r9, [r10 + 8]
 je .yes
.plain:
 mov r10, 0x46000000000000C0 ; IUnknown
 test rax, rax
 jnz .no
 cmp r9, r10
 je .yes
.no:
 mov qword [r8], 0
 mov eax, 0x80004002
 ret
.yes:
 mov [r8], rcx
ear_nothing:
 xor eax, eax
 ret
ear_count:
 mov eax, 1
 ret
; Something changed. On a thread of Windows' own, so only a word to ours.
proc ear_heard
 begin
 call_ sound_send, C_REFRESH, 0, 0
 xor eax, eax
 leave_
endproc

; --- commands ---

; Puts command rdx into command rcx, which waits before it → eax: 0 when they are two separate things.
; A dragged slider sends many values; only the latest matters.
global sound_merge
sound_merge:
 mov r8d, [rcx + CMD.kind]
 mov r9d, [rdx + CMD.kind]
 cmp r9d, C_REFRESH
 je .done                   ; everybody looks again anyway
 cmp r8d, C_REFRESH
 je .replace
 cmp r8d, r9d
 jne .no
 cmp r8d, C_VOLUME
 je .replace
 cmp r8d, C_STEP
 je .sum
 cmp r8d, C_APP
 jne .no
 mov rax, [rcx + CMD.text]
 cmp rax, [rdx + CMD.text]
 je .replace
.no:
 xor eax, eax
 ret
.sum:
 mov eax, [rcx + CMD.value]
 add eax, [rdx + CMD.value]
 mov r8d, 1000              ; more than all there is
 cmp eax, r8d
 cmovg eax, r8d
 neg r8d
 cmp eax, r8d
 cmovl eax, r8d
 mov [rcx + CMD.value], eax
 jmp .done
.replace:
 movups xmm0, [rdx]
 movups [rcx], xmm0
.done:
 mov eax, 1
 ret
; Command ecx, its text rdx, its value r8d, for the thread. From anywhere.
proc sound_send
 local %$c, CMD_size
 begin
 mov [%$c + CMD.kind], ecx
 mov [%$c + CMD.text], rdx
 mov [%$c + CMD.value], r8d
 inv AcquireSRWLockExclusive, &lock_
 mov ebx, [cmds_n]
 imul esi, ebx, CMD_size
 lea rax, [cmds]
 add rsi, rax
 test ebx, ebx
 jz .new
 call_ sound_merge, &rsi - CMD_size, &%$c
 test eax, eax
 jnz .done
 cmp ebx, MOST_CMDS
 jae .done                  ; nobody has listened for a long time
.new:
 movups xmm0, [%$c]
 movups [rsi], xmm0
 inc dword [cmds_n]
.done:
 inv ReleaseSRWLockExclusive, &lock_
 inv SetEvent, [wake_]
 leave_
endproc
; The next command → at rcx; C_REFRESH when there is none
proc sound_next
 begin
 mov rbx, rcx
 xorps xmm0, xmm0
 movups [rbx], xmm0
 inv AcquireSRWLockExclusive, &lock_
 mov ecx, [cmds_n]
 test ecx, ecx
 jz .out
 dec ecx
 mov [cmds_n], ecx
 lea rdi, [cmds]
 lea rsi, [cmds + CMD_size]
 movups xmm0, [rdi]
 movups [rbx], xmm0
 imul ecx, ecx, CMD_size / 8
 rep movsq
.out:
 inv ReleaseSRWLockExclusive, &lock_
 leave_
endproc

; --- texts ---

; The one text that reads like rcx → rax. For our thread only.
proc sound_text
 begin
 mov rbx, rcx
 mov rsi, [texts]
.next:
 test rsi, rsi
 jz .new
 call_ wsame, rbx, &rsi + 8
 test eax, eax
 jnz .this
 mov rsi, [rsi]
 jmp .next
.new:
 call_ wlen, rbx
 lea rcx, [rax * 2 + 10]
 call alloc
 mov rsi, rax
 call_ wcopy, &rsi + 8, rbx
 mov rax, [texts]
 mov [rsi], rax
 mov [texts], rsi
.this:
 lea rax, [rsi + 8]
 leave_
endproc
; The same for a text Windows made, which is given back
proc sound_take
 begin
 mov rbx, rcx
 call sound_text
 mov rsi, rax
 inv CoTaskMemFree, rbx
 mov rax, rsi
 leave_
endproc

; --- what there is ---

; Lets go of the output that was in use.
proc sound_shut
 begin
 cmp qword [open_v], 0
 je .out
 com [open_v], IAudioEndpointVolume.unregister_control_change_notify, &volume_ear
 call_ release, [open_v]
 call_ release, [open_d]
 xor eax, eax
 mov [open_v], rax
 mov [open_d], rax
 mov [open_id], rax
.out:
 leave_
endproc
; Finds the output in use and listens to it, if it is another one now → `fresh`
proc sound_output
 local %$o
 begin
 xor esi, esi
 xor edi, edi
 com [enum_], IMMDeviceEnumerator.get_default_audio_endpoint, eRender, 1, &%$o
 failed .known
 call_ own, [%$o]
 mov rsi, rax
 com rsi, IMMDevice.get_id, &%$o
 failed .known
 call_ sound_take, [%$o]
 mov rdi, rax
.known:
 mov [fresh + HEARD.output], rdi
 cmp rdi, [open_id]
 je .out
 call sound_shut
 test rdi, rdi
 jz .out
 com rsi, IMMDevice.activate, &IID_IAudioEndpointVolume, CLSCTX_ALL, 0, &%$o
 failed .out
 mov rax, [%$o]
 mov [open_v], rax
 com rax, IAudioEndpointVolume.register_control_change_notify, &volume_ear
 call_ keep, rsi
 mov [open_d], rsi
 mov [open_id], rdi
.out:
 leave_
endproc
; All outputs → `fresh`
proc sound_outputs
 local %$o
 local %$n
 local %$v, PROPVARIANT_size
 local %$phones
 local %$name
 begin
 com [enum_], IMMDeviceEnumerator.enum_audio_endpoints, eRender, DEVICE_STATE_ACTIVE, &%$o
 failed .out
 call_ own, [%$o]
 mov rsi, rax
 com rsi, IMMDeviceCollection.get_count, &%$n
 failed .out
 xor ebx, ebx
 lea r13, [fresh + HEARD.outputs]
.next:
 cmp ebx, [%$n]
 jae .out
 cmp dword [fresh + HEARD.outputs_n], MOST_OUTPUTS
 jae .out
 com rsi, IMMDeviceCollection.item, rbx, &%$o
 failed .skip
 call_ own, [%$o]
 mov rdi, rax
 com rdi, IMMDevice.open_property_store, 0, &%$o
 failed .skip
 call_ own, [%$o]
 mov r12, rax
 mov qword [%$phones], 0
 mov qword [%$v], 0
 com r12, IPropertyStore.get_value, &PKEY_form, &%$v
 failed .form
 cmp word [%$v], 19         ; a whole number
 jne .form
 mov eax, [%$v + 8]
 cmp eax, 3                 ; headphones
 je .phones
 cmp eax, 5                 ; a headset
 jne .form
.phones:
 mov qword [%$phones], 1
.form:
 inv PropVariantClear, &%$v
 mov qword [%$v], 0
 com r12, IPropertyStore.get_value, &PKEY_name, &%$v
 failed .skip
 lea rcx, [empty]
 cmp word [%$v], 31         ; a text
 jne .named
 mov rcx, [%$v + 8]
.named:
 call sound_text
 mov [%$name], rax
 inv PropVariantClear, &%$v
 com rdi, IMMDevice.get_id, &%$o
 failed .skip
 call_ sound_take, [%$o]
 mov [r13 + OUTPUT.id], rax
 mov rax, [%$name]
 mov [r13 + OUTPUT.name], rax
 mov rax, [%$phones]
 mov [r13 + OUTPUT.phones], rax
 add r13, OUTPUT_size
 inc dword [fresh + HEARD.outputs_n]
.skip:
 inc ebx
 jmp .next
.out:
 leave_
endproc

; Calls procedure rcx for the volume of every program: with rcx: IAudioSessionControl2, rdx: ISimpleAudioVolume,
; r8: the program, r9: what is in rdx here
proc sound_each
 local %$o
 local %$n
 local %$what
 local %$path, 2048
 begin
 mov r14, rcx
 mov r15, rdx
 com [open_d], IMMDevice.activate, &IID_IAudioSessionManager2, CLSCTX_ALL, 0, &%$o
 failed .out
 call_ own, [%$o]
 com rax, IAudioSessionManager2.get_session_enumerator, &%$o
 failed .out
 call_ own, [%$o]
 mov rsi, rax
 com rsi, IAudioSessionEnumerator.get_count, &%$n
 failed .out
 xor ebx, ebx
.next:
 cmp ebx, [%$n]
 jge .out
 com rsi, IAudioSessionEnumerator.get_session, rbx, &%$o
 failed .skip
 call_ own, [%$o]
 call_ query, rax, &IID_IAudioSessionControl2
 test rax, rax
 jz .skip
 mov rdi, rax
 com rdi, IAudioSessionControl2.get_state, &%$what
 failed .skip
 cmp dword [%$what], AudioSessionStateExpired
 je .skip
 mov word [%$path], 0
 ; Success with a 1 means that it is an ordinary program.
 com rdi, IAudioSessionControl2.is_system_sounds_session
 test eax, eax
 jz .named
 mov dword [%$what], 0
 com rdi, IAudioSessionControl2.get_process_id, &%$what
 failed .skip
 inv OpenProcess, 0x1000, 0, dword [%$what]
 test rax, rax
 jz .skip
 mov r12, rax
 mov dword [%$what], 1024
 inv QueryFullProcessImageNameW, r12, 0, &%$path, &%$what
 mov r13d, eax
 inv CloseHandle, r12
 test r13d, r13d
 jz .skip
 cmp word [%$path], 0
 je .skip
.named:
 call_ sound_text, &%$path
 mov r12, rax
 call_ query, rdi, &IID_ISimpleAudioVolume
 test rax, rax
 jz .skip
 call_ r14, rdi, rax, r12, r15
.skip:
 inc ebx
 jmp .next
.out:
 leave_
endproc
; Adds one to HEARD r9.
proc sound_add
 local %$x
 begin
 mov rdi, rdx
 mov r12, r8
 mov r13, r9
 mov dword [%$x], 0
 com rcx, IAudioSessionControl2.get_state, &%$x
 xor r14d, r14d
 cmp dword [%$x], AudioSessionStateActive
 sete r14b
 ; A program may have several; it is shown once.
 lea rsi, [r13 + HEARD.sessions]
 mov ebx, [r13 + HEARD.sessions_n]
.same:
 test ebx, ebx
 jz .new
 cmp [rsi + SESSION.exe], r12
 je .there
 add rsi, SESSION_size
 dec ebx
 jmp .same
.there:
 or [rsi + SESSION.playing], r14d
 jmp .out
.new:
 cmp dword [r13 + HEARD.sessions_n], MOST_SESSIONS
 jae .out
 inc dword [r13 + HEARD.sessions_n]
 mov [rsi + SESSION.exe], r12
 mov [rsi + SESSION.playing], r14d
 ff [%$x], 1.0
 com rdi, ISimpleAudioVolume.get_master_volume, &%$x
 mov eax, [%$x]
 mov [rsi + SESSION.volume], eax
 mov dword [%$x], 0
 com rdi, ISimpleAudioVolume.get_mute, &%$x
 xor eax, eax
 cmp dword [%$x], 0
 setne al
 mov [rsi + SESSION.muted], eax
.out:
 leave_
endproc
; eax: 1 when SESSION rcx comes before rdx: what plays first, the sounds of the system last
proc sound_before
 begin
 mov rsi, [rcx + SESSION.exe]
 mov rdi, [rdx + SESSION.exe]
 mov r8d, [rcx + SESSION.playing]
 mov r9d, [rdx + SESSION.playing]
 xor ebx, ebx
 cmp word [rsi], 0
 je .out                    ; there is only one of those
 inc ebx
 cmp word [rdi], 0
 je .out
 cmp r8d, r9d
 ja .out
 mov ebx, 0
 jb .out
 inv CompareStringOrdinal, rsi, -1, rdi, -1, 1
 cmp eax, 1
 sete bl
.out:
 mov eax, ebx
 leave_
endproc
; Puts the sessions of HEARD rcx in order.
proc sound_sort
 local %$one, SESSION_size
 begin
 lea r12, [rcx + HEARD.sessions]
 mov r13d, [rcx + HEARD.sessions_n]
 mov esi, 1
.next:
 cmp esi, r13d
 jge .out
 imul edi, esi, SESSION_size
 add rdi, r12
 movups xmm0, [rdi]
 movups xmm1, [rdi + 16]
 movups [%$one], xmm0
 movups [%$one + 16], xmm1
.back:
 cmp rdi, r12
 je .put
 call_ sound_before, &%$one, &rdi - SESSION_size
 test eax, eax
 jz .put
 movups xmm0, [rdi - SESSION_size]
 movups xmm1, [rdi - SESSION_size + 16]
 movups [rdi], xmm0
 movups [rdi + 16], xmm1
 sub rdi, SESSION_size
 jmp .back
.put:
 movups xmm0, [%$one]
 movups xmm1, [%$one + 16]
 movups [rdi], xmm0
 movups [rdi + 16], xmm1
 inc esi
 jmp .next
.out:
 leave_
endproc

; --- doing it ---

; Sets the volume of IAudioEndpointVolume rcx to xmm1, and silence at nought.
proc sound_put
 local %$x
 begin
 mov rbx, rcx
 mfop xmm1, max, 0.0
 mfop xmm1, min, 1.0
 movss [%$x], xmm1
 com rbx, IAudioEndpointVolume.set_master_volume_level_scalar, _, 0
 xor edx, edx
 lf xmm0, 0.001
 comiss xmm0, [%$x]
 setae dl
 com rbx, IAudioEndpointVolume.set_mute, _, 0
 leave_
endproc
; For `sound_each`: CMD r9 for one program
proc sound_put_app
 begin
 mov rbx, rdx
 mov rsi, r9
 cmp r8, [rsi + CMD.text]
 jne .out
 movss xmm1, [rsi + CMD.value]
 mfop xmm1, max, 0.0
 mfop xmm1, min, 1.0
 com rbx, ISimpleAudioVolume.set_master_volume, _, 0
 com rbx, ISimpleAudioVolume.set_mute, 0, 0
.out:
 leave_
endproc
proc sound_quiet_app
 begin
 cmp r8, [r9 + CMD.text]
 jne .out
 mov rcx, rdx
 com rcx, ISimpleAudioVolume.set_mute, dword [r9 + CMD.value], 0
.out:
 leave_
endproc
; Makes output rcx (its id) the one for everything.
proc sound_play_on
 local %$o
 begin
 mov rsi, rcx
 inv CoCreateInstance, &POLICY, 0, CLSCTX_ALL, &POLICY_CONFIG, &%$o
 failed .out
 call_ own, [%$o]
 mov rdi, rax
 xor ebx, ebx               ; for the system, for music, for calls
.role:
 com rdi, IPolicyConfig.set_default_endpoint, rsi, rbx
 inc ebx
 cmp ebx, 3
 jb .role
.out:
 leave_
endproc
; Does command rcx.
proc sound_obey
 local %$x
 begin
 mov rbx, rcx
 mov eax, [rbx + CMD.kind]
 cmp eax, C_OUTPUT
 je .output
 mov rsi, [open_v]
 test rsi, rsi
 jz .out
 cmp eax, C_VOLUME
 je .volume
 cmp eax, C_STEP
 je .step
 cmp eax, C_MUTE
 je .mute
 lea rcx, [sound_put_app]
 cmp eax, C_APP
 je .app
 lea rcx, [sound_quiet_app]
 cmp eax, C_APP_MUTE
 jne .out
.app:
 call_ sound_each, _, rbx
 jmp .out
.output:
 call_ sound_play_on, [rbx + CMD.text]
 jmp .out
.volume:
 movss xmm1, [rbx + CMD.value]
 call_ sound_put, rsi
 jmp .out
.step:
 mov dword [%$x], 0
 com rsi, IAudioEndpointVolume.get_master_volume_level_scalar, &%$x
 ; From one whole hundredth to another
 cvtss2sd xmm0, [%$x]
 ld_ xmm1, 100.0
 mulsd xmm0, xmm1
 call m_round
 cvtsi2sd xmm1, dword [rbx + CMD.value]
 addsd xmm0, xmm1
 ld_ xmm1, 100.0
 divsd xmm0, xmm1
 cvtsd2ss xmm1, xmm0
 call_ sound_put, rsi
 jmp .out
.mute:
 mov dword [%$x], 0
 com rsi, IAudioEndpointVolume.get_mute, &%$x
 xor edx, edx
 cmp dword [%$x], 0
 sete dl
 com rsi, IAudioEndpointVolume.set_mute, _, 0
.out:
 leave_
endproc

; Looks at everything → `fresh`
proc sound_look
 local %$x
 begin
 call sound_outputs
 mov rsi, [open_v]
 test rsi, rsi
 jz .out
 mov dword [%$x], 0
 com rsi, IAudioEndpointVolume.get_master_volume_level_scalar, &%$x
 mov eax, [%$x]
 mov [fresh + HEARD.volume], eax
 mov dword [%$x], 0
 com rsi, IAudioEndpointVolume.get_mute, &%$x
 xor eax, eax
 cmp dword [%$x], 0
 setne al
 mov [fresh + HEARD.muted], eax
 cmp dword [watch], 0
 je .unwatched
 call_ sound_each, &sound_add, &fresh
 call_ sound_sort, &fresh
 jmp .out
.unwatched:
 ; The list stays as it was: then a panel does not lose it while it closes, and has something to show
 ; when it opens.
 mov eax, [told + HEARD.sessions_n]
 mov [fresh + HEARD.sessions_n], eax
 lea rsi, [told + HEARD.sessions]
 lea rdi, [fresh + HEARD.sessions]
 mov ecx, SESSION_size * MOST_SESSIONS / 8
 rep movsq
.out:
 leave_
endproc
; Finds the output in use of `heard` → `sound_name`, `sound_phones`. Changes rax, rcx, rdx, r8.
sound_find:
 mov rcx, [heard]
 mov edx, [rcx + HEARD.outputs_n]
 mov r8, [rcx + HEARD.output]
 add rcx, HEARD.outputs
.next:
 xor eax, eax
 test edx, edx
 jz .none
 cmp [rcx + OUTPUT.id], r8
 je .this
 add rcx, OUTPUT_size
 dec edx
 jmp .next
.this:
 mov rax, [rcx + OUTPUT.phones]
 mov [sound_phones], rax
 mov rax, [rcx + OUTPUT.name]
 mov [sound_name], rax
 ret
.none:
 mov [sound_phones], rax
 mov [sound_name], rax
 ret
; Tells the window about `fresh`, if it is news.
proc sound_tell
 begin
 lea rsi, [fresh]
 lea rdi, [told]
 mov ecx, HEARD_size / 8
 repe cmpsq
 je .out
 lea rsi, [fresh]
 lea rdi, [told]
 mov ecx, HEARD_size / 8
 rep movsq
 mov eax, [kept_at]
 inc eax
 and eax, KEPT - 1
 mov [kept_at], eax
 imul eax, eax, HEARD_size
 lea rdi, [kept]
 add rdi, rax
 mov rbx, rdi
 lea rsi, [fresh]
 mov ecx, HEARD_size / 8
 rep movsq
 mov [heard], rbx
 call sound_find
 mov eax, [fresh + HEARD.volume]
 mov [s_volume], eax
 mov eax, [fresh + HEARD.muted]
 mov [s_muted], eax
 call_ changed, TP_SOUND | TP_BAR
.out:
 leave_
endproc

; The thread
proc sound_worker
 local %$c, CMD_size
 local %$mark
 begin
 inv CoCreateInstance, &MMDeviceEnumerator, 0, CLSCTX_ALL, &IID_IMMDeviceEnumerator, &enum_
 failed .out
 com [enum_], IMMDeviceEnumerator.register_endpoint_notification_callback, &output_ear
 call pool_mark
 mov [%$mark], rax
.round:
 call_ sound_next, &%$c
 lea rdi, [fresh]
 mov ecx, HEARD_size / 8
 xor eax, eax
 rep stosq
 call sound_output
 call_ sound_obey, &%$c
 call sound_look
 mov ebx, -1
 cmp dword [watch], 0
 je .patient
 mov ebx, 900               ; nobody tells us about programs that begin to play
.patient:
 ; While a slider is being dragged the window knows better; afterwards it hears what came of it.
 inv GetTickCount64
 mov rcx, [mine_until]
 sub rcx, rax
 jg .later
 call sound_tell
 jmp .told
.later:
 cmp ebx, ecx
 cmova ebx, ecx
.told:
 call_ pool_drain, [%$mark]
 cmp dword [cmds_n], 0
 jne .round
 inv WaitForSingleObject, [wake_], rbx
 jmp .round
.out:
 leave_
endproc

; --- for the window ---

; Called once at the start.
proc sound_begin
 begin
 inv CreateEventW, 0, 0, 0, 0
 mov [wake_], rax
 call_ spawn, &sound_worker, 0
 leave_
endproc
; Shows what volume xmm0 and silence eax will be like, before it is so.
proc sound_show
 begin
 mov rcx, [heard]
 movss [rcx + HEARD.volume], xmm0
 mov [rcx + HEARD.muted], eax
 movss [s_volume], xmm0
 mov [s_muted], eax
 call_ changed, TP_SOUND | TP_BAR
 leave_
endproc
dragged:
 sub rsp, 40
 inv GetTickCount64
 add rax, DRAG
 mov [mine_until], rax
 add rsp, 40
 ret
; The volume becomes xmm1, 0 to 1.
proc sound_set
 local %$x
 begin
 mfop xmm1, max, 0.0
 mfop xmm1, min, 1.0
 movss [%$x], xmm1
 call dragged
 call_ sound_send, C_VOLUME, 0, dword [%$x]
 movss xmm0, [%$x]
 xor eax, eax
 call sound_show
 leave_
endproc
; Silence, or no longer
proc sound_mute
 begin
 call_ sound_send, C_MUTE, 0, 0
 mov rcx, [heard]
 movss xmm0, [rcx + HEARD.volume]
 mov eax, [rcx + HEARD.muted]
 xor eax, 1
 call sound_show
 leave_
endproc
; ecx hundredths louder, or less when it is negative
proc sound_step
 begin
 mov ebx, ecx
 call_ sound_send, C_STEP, 0, rbx
 inv GetTickCount64
 add rax, 1500
 mov [sound_until], rax
 mov rcx, [heard]
 cvtsi2ss xmm0, ebx
 mfop xmm0, div, 100.0
 addss xmm0, [rcx + HEARD.volume]
 mfop xmm0, max, 0.0
 mfop xmm0, min, 1.0
 mov eax, [rcx + HEARD.muted]
 test ebx, ebx
 jle .same
 xor eax, eax
.same:
 call sound_show
 leave_
endproc
; Whether the list of programs is to be kept fresh: ecx
proc sound_watch
 begin
 mov [watch], ecx
 call_ sound_send, C_REFRESH, 0, 0
 leave_
endproc
; Plays through the output with id rcx, a text of `heard`.
proc sound_choose
 begin
 mov rax, [heard]
 mov [rax + HEARD.output], rcx
 call_ sound_send, C_OUTPUT, rcx, 0
 call sound_find
 call_ changed, TP_SOUND
 leave_
endproc
; SESSION of program rcx, a text of `heard` → rax, or 0
sound_of:
 mov rax, [heard]
 mov edx, [rax + HEARD.sessions_n]
 add rax, HEARD.sessions
.next:
 test edx, edx
 jz .none
 cmp [rax + SESSION.exe], rcx
 je .out
 add rax, SESSION_size
 dec edx
 jmp .next
.none:
 xor eax, eax
.out:
 ret
; The volume of program rcx becomes xmm1.
proc sound_app_set
 local %$x
 begin
 mov rbx, rcx
 mfop xmm1, max, 0.0
 mfop xmm1, min, 1.0
 movss [%$x], xmm1
 call dragged
 call_ sound_of, rbx
 test rax, rax
 jz .out
 mov ecx, [%$x]
 mov [rax + SESSION.volume], ecx
 mov dword [rax + SESSION.muted], 0 ; the thread sees to that as well
 call_ sound_send, C_APP, rbx, rcx
 call_ changed, TP_SOUND
.out:
 leave_
endproc
; Silences program rcx, or no longer.
proc sound_app_mute
 begin
 mov rbx, rcx
 call sound_of
 test rax, rax
 jz .out
 mov ecx, [rax + SESSION.muted]
 xor ecx, 1
 mov [rax + SESSION.muted], ecx
 call_ sound_send, C_APP_MUTE, rbx, rcx
 call_ changed, TP_SOUND
.out:
 leave_
endproc

; The made-up day
proc sound_demo
extern demo_rec
 begin
 lea rbx, [nothing_heard]
 mov eax, [s_volume]
 mov [rbx + HEARD.volume], eax
 mov dword [rbx + HEARD.outputs_n], 2
 lw rax, "a"
 mov [rbx + HEARD.output], rax
 mov [rbx + HEARD.outputs + OUTPUT.id], rax
 lw rax, "Headphones"
 mov [rbx + HEARD.outputs + OUTPUT.name], rax
 mov qword [rbx + HEARD.outputs + OUTPUT.phones], 1
 lw rax, "b"
 mov [rbx + HEARD.outputs + OUTPUT_size + OUTPUT.id], rax
 lw rax, "Desk speakers"
 mov [rbx + HEARD.outputs + OUTPUT_size + OUTPUT.name], rax
 mov dword [rbx + HEARD.sessions_n], 3
 lea rsi, [rbx + HEARD.sessions]
 lw rcx, "C:\Windows\explorer.exe"
 mov [rsi + SESSION.exe], rcx
 lw rdx, "explorer"
 call demo_rec
 mov [rsi + SESSION.rec], rax
 ff [rsi + SESSION.volume], 0.8
 add rsi, SESSION_size
 lw rcx, "C:\Windows\notepad.exe"
 mov [rsi + SESSION.exe], rcx
 lw rdx, "notepad"
 call demo_rec
 mov [rsi + SESSION.rec], rax
 ff [rsi + SESSION.volume], 0.4
 mov dword [rsi + SESSION.muted], 1
 add rsi, SESSION_size
 lea rax, [empty]
 mov [rsi + SESSION.exe], rax
 ff [rsi + SESSION.volume], 0.5
 call sound_find
 leave_
endproc
