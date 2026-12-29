; The network: which one is in use, the radios, Wi-Fi. A thread of its own does everything that may take its time; it gets orders
; through a queue, from the window, from Windows and from itself. The paired devices are in bluetooth.asm, the panels in netpanel.asm.
%include "macros.inc"
%include "model.inc"
%include "panel.inc"
%define NET_OWN
%include "net.inc"
extern alloc, free_, own, query, keep, release, wsame, wcopy, pool_mark, pool_drain, net_paired

MOST_RADIOS equ 16
MISMATCH equ 0x48015         ; WLAN_REASON_CODE_MSMSEC_PSK_MISMATCH_SUSPECTED

; A radio whose changes are heard. Kept, as the event dies with the object.
struc WATCHED
.radio: resq 1
.token: resq 1
.kind: resd 1
.pad: resd 1
endstruc

section .data
align 8
global net_wifi, net_bluetooth
net_wifi: dd -1
net_bluetooth: dd -1

section .bss
alignb 8
global net_name, net_bt_name, net_desk, net_out, net_seq, net_gate, net_looks_wifi, net_looks_bluetooth
net_name: resq 1
net_bt_name: resq 1
net_gate: resq 1            ; a lock: around `net_out` and the numbers above
net_seq: resd 1             ; counts what was published
net_asked: resd 1           ; how many times somebody has asked for a radio to be switched
net_looks_wifi: resd 1      ; the panel with the networks is open
net_looks_bluetooth: resd 1

; The queue
alignb 8
queue_first: resq 1
queue_lock: resq 1
net_bell: resq 1

; What only the thread touches
alignb 8
until: resq 1               ; somebody looks at the list of networks until then; nobody else needs it, and Windows shows that it was asked for
ear: resq 1                 ; the handle that listens
wlan_h: resq 1
wlan_face: resb 16
refused: resd 1             ; the number Windows gave as the reason
net_kept: resd 1          ; 0: the list starts afresh
attempt: resd 1
fresh_key: resd 1           ; the network being joined got its password just now
radio_n: resd 1             ; -1 when they could not be asked
watched_n: resd 1
net_fresh_n: resd 1
lined_n: resd 1
alignb 8
radio_p: resq MOST_RADIOS
radio_kind: resd MOST_RADIOS
watched: resb WATCHED_size * MOST_RADIOS
xml_at: resq 1
xml: resw 6144              ; a profile; may have a password in it, so it is wiped after use
net_fresh: resb WIFI_size * (MOST_NETS + 1)
lined: resb WIFI_size * MOST_NETS
net_desk: resb NET_size     ; what the thread works on
net_out: resb NET_size      ; what others may see, behind `net_gate`
NAMES equ 8
names: resw 128 * NAMES     ; the last few names; whoever reads one has time until it comes round again
names_at: resd 1

section .text
; --- small things ---

; edx zeros to rcx. Changes rax, rcx.
global net_zero
net_zero:
 push rdi
 mov rdi, rcx
 mov ecx, edx
 xor eax, eax
 rep stosb
 pop rdi
 ret
; Text rdx to rcx, where there is room for r8d letters with the zero; the rest becomes zeros, so that two of them can be compared as bytes
proc net_put
 begin
 mov rdi, rcx
 mov rsi, rdx
 mov ebx, r8d
 lea edx, [r8 * 2]
 call net_zero
 test rsi, rsi
 jz .out
.next:
 dec ebx
 jz .out
 mov ax, [rsi]
 test ax, ax
 jz .out
 mov [rdi], ax
 add rsi, 2
 add rdi, 2
 jmp .next
.out:
 leave_
endproc
; edx bytes of a network's name at rcx as text to r8. Needs no pool.
proc net_ssid
 begin
 mov rbx, rcx
 mov esi, edx
 mov rdi, r8
 call_ net_zero, rdi, SSID * 2
 cmp esi, 32
 jbe .length
 mov esi, 32
.length:
 test esi, esi
 jz .out
 inv MultiByteToWideChar, 65001, 0, rbx, rsi, rdi, SSID - 1
.out:
 leave_
endproc
; eax: 1 when the GUIDs at rcx and rdx are the same. Changes rax, r9.
global net_same_guid
net_same_guid:
 mov rax, [rcx]
 cmp rax, [rdx]
 jne .no
 mov rax, [rcx + 8]
 cmp rax, [rdx + 8]
 jne .no
 mov eax, 1
 ret
.no:
 xor eax, eax
 ret
; The small number in box rcx, which has to be of the kind rdx (a GUID) → eax, or -1
proc net_unbox
 local %$v
 begin
 call query
 test rax, rax
 jz .no
 mov qword [%$v], 0
 com rax, 48, &%$v
 failed .no
 movzx eax, byte [%$v]      ; only the first byte was written
 jmp .out
.no:
 mov eax, -1
.out:
 leave_
endproc
; Sorts edx things of r8d bytes (a multiple of four) at rcx. r9: a procedure that says in eax whether rcx goes before rdx.
; What is equal stays in its order.
proc net_sort
 local %$n
 local %$i
 begin
 mov rbx, rcx
 mov [%$n], edx
 mov r12d, r8d
 mov r13, r9
 mov dword [%$i], 1
.next:
 mov eax, [%$i]
 cmp eax, [%$n]
 jge .out
 imul eax, r12d
 lea rsi, [rbx + rax]
.down:
 cmp rsi, rbx
 jbe .placed
 mov rdi, rsi
 sub rdi, r12
 call_ r13, rsi, rdi
 test eax, eax
 jz .placed
 xor ecx, ecx
.swap:
 mov eax, [rsi + rcx]
 mov edx, [rdi + rcx]
 mov [rsi + rcx], edx
 mov [rdi + rcx], eax
 add ecx, 4
 cmp ecx, r12d
 jb .swap
 mov rsi, rdi
 jmp .down
.placed:
 inc dword [%$i]
 jmp .next
.out:
 leave_
endproc

; --- the queue ---

; Order ecx with edx (a), r8d (b), r9: name of a network or 0, [fifth]: password or 0, [sixth]: in how many milliseconds.
; From any thread; needs no pool.
proc net_send
 begin
 mov ebx, ecx
 mov esi, edx
 mov r12d, r8d
 mov r13, r9
 call_ alloc, ORDER_size
 mov rdi, rax
 mov [rdi + ORDER.kind], ebx
 mov [rdi + ORDER.a], esi
 mov [rdi + ORDER.b], r12d
 test r13, r13
 jz .bare
 call_ net_put, &rdi + ORDER.ssid, r13, SSID
.bare:
 mov rdx, [rbp + 48]
 test rdx, rdx
 jz .open
 call_ net_put, &rdi + ORDER.key, rdx, 256
.open:
 inv GetTickCount64
 mov ecx, [rbp + 56]
 add rax, rcx
 mov [rdi + ORDER.due], rax
 inv AcquireSRWLockExclusive, &queue_lock
 lea rcx, [queue_first]
.next:
 mov rdx, [rcx]
 test rdx, rdx
 jz .end
 ; Windows says some things many times over. Once is enough.
 cmp ebx, O_DEVICES
 ja .other
 cmp [rdx + ORDER.kind], ebx
 jne .other
 cmp [rdx + ORDER.a], esi
 jne .other
 mov rax, [rdx + ORDER.due]
 cmp rax, [rdi + ORDER.due]
 jbe .twice
.other:
 mov rcx, rdx
 jmp .next
.end:
 mov [rcx], rdi
 inv ReleaseSRWLockExclusive, &queue_lock
 inv SetEvent, [net_bell]
 jmp .out
.twice:
 inv ReleaseSRWLockExclusive, &queue_lock
 call_ free_, rdi
.out:
 leave_
endproc
; Order ecx that needs nothing else, at once
proc net_order
 begin
 call_ net_send, rcx, 0, 0, 0, 0, 0
 leave_
endproc
; Waits at most ecx milliseconds (-1: for ever) for the next order → rax: ORDER, to be given to `net_drop`; 0 for none
proc net_take
 local %$end
 begin
 mov r12, -1
 cmp ecx, -1
 je .again
 mov r12d, ecx
 inv GetTickCount64
 add r12, rax
.again:
 inv GetTickCount64
 mov rsi, rax
 inv AcquireSRWLockExclusive, &queue_lock
 mov r14, -1                ; when the first of them is due
 xor edi, edi
 lea rcx, [queue_first]
.next:
 mov rdx, [rcx]
 test rdx, rdx
 jz .seen
 mov rax, [rdx + ORDER.due]
 cmp rax, r14
 jae .later
 mov r14, rax
 mov rdi, rcx
.later:
 mov rcx, rdx
 jmp .next
.seen:
 xor ebx, ebx
 test rdi, rdi
 jz .nothing
 cmp r14, rsi
 ja .nothing
 mov rbx, [rdi]
 mov rax, [rbx]
 mov [rdi], rax
.nothing:
 inv ReleaseSRWLockExclusive, &queue_lock
 test rbx, rbx
 jnz .out
 cmp rsi, r12
 jae .out
 cmp r12, r14
 cmovb r14, r12
 mov edx, -1
 cmp r14, -1
 je .wait
 mov rdx, r14
 sub rdx, rsi
 mov eax, 60000
 cmp rdx, rax
 cmova rdx, rax
.wait:
 mov edx, edx
 inv WaitForSingleObject, [net_bell], rdx
 jmp .again
.out:
 mov rax, rbx
 leave_
endproc
; Done with order rcx. There may have been a password in it.
proc net_drop
 begin
 mov rbx, rcx
 test rbx, rbx
 jz .out
 call_ net_zero, rbx, ORDER_size
 call_ free_, rbx
.out:
 leave_
endproc

; --- what others ask for ---

; Called once by the window thread; returns at once.
proc net_begin
 begin
 cmp qword [net_bell], 0
 jne .out
 inv CreateEventW, 0, 0, 0, 0
 mov [net_bell], rax
 call_ spawn, &net_work, 0
.out:
 leave_
endproc
; ecx: 1 on, 0 off. Shows at once; the radio follows.
proc net_wifi_power
 begin
 call_ net_switch, O_WIFI, rcx, &net_wifi
 leave_
endproc
proc net_bluetooth_power
 begin
 call_ net_switch, O_BLUETOOTH, rcx, &net_bluetooth
 leave_
endproc
; Order ecx, edx: on, r8: where it is shown
proc net_switch
 begin
 mov ebx, ecx
 mov esi, edx
 mov rdi, r8
 inv AcquireSRWLockExclusive, &net_gate
 inc dword [net_asked]
 mov [rdi], esi
 inv ReleaseSRWLockExclusive, &net_gate
 call_ net_send, rbx, rsi, 0, 0, 0, 0
 call_ changed, TP_NET | TP_BAR
 leave_
endproc
; Looks again at everything but the lists; after the computer has slept
proc net_refresh
 begin
 call_ net_order, O_REFRESH
 leave_
endproc
; Looks once at the paired devices, for whoever shows only the connected one
proc net_devices
 begin
 call_ net_order, O_DEVICES
 leave_
endproc

; --- what Windows says ---

; An object that is one function, for the events of the connection and of the radios. It says nothing but `look again`.
section .rdata
align 8
global net_iid_agile, net_iid_unknown
ear_calls: dq ear_query, ear_count, ear_count, ear_told
net_iid_agile: dd 0x94EA2B94
 dw 0xE9CC, 0x49E0
 db 0xC0, 0xFF, 0xEE, 0x64, 0xCA, 0x8F, 0x5B, 0x90
net_iid_unknown: dd 0
 dw 0, 0
 db 0xC0, 0, 0, 0, 0, 0, 0, 0x46
section .data
align 8
ear_object: dq ear_calls
section .text
; It is never given back, so nobody needs to count.
ear_count:
 mov eax, 1
 ret
; this, GUID, place
ear_query:
 mov r10, rcx
%macro ear_is 1
 lea rcx, [%1]
 call net_same_guid
 test eax, eax
 jnz .yes
%endmacro
 ear_is IID_NetworkStatusChangedEventHandler
 ear_is IID_TypedEventHandler_Radio_Object
 ear_is net_iid_unknown
 ear_is net_iid_agile
 mov qword [r8], 0
 mov eax, 0x80004002
 ret
.yes:
 mov [r8], r10
 xor eax, eax
 ret
proc ear_told
 begin
 call_ net_order, O_REFRESH
 xor eax, eax
 leave_
endproc

; Wi-Fi has news: rcx: WLAN_NOTIFICATION_DATA, on a thread of Windows
proc net_on_wlan
 local %$ssid, SSID * 2
 begin
 mov rbx, rcx
 mov eax, [rbx + 4]
 ; Looked around, with or without success, or the list has changed; connection lost
 cmp eax, 7
 je .listed
 cmp eax, 8
 je .listed
 cmp eax, 21
 je .listed
 cmp eax, 26
 je .listed
 cmp eax, 10
 je .joined
 ; An adapter came or went
 cmp eax, 13
 je .adapter
 cmp eax, 14
 jne .out
.adapter:
 call_ net_order, O_REFRESH
 jmp .out
.joined:
 mov rsi, [rbx + 32]
 test rsi, rsi
 jz .listed
 cmp dword [rbx + 24], 564
 jb .listed
 call_ net_ssid, &rsi + 520, dword [rsi + 516], &%$ssid
 call_ net_send, O_JOINED, dword [rsi + 560], 0, &%$ssid, 0, 0
 jmp .out
.listed:
 call_ net_order, O_LISTED
.out:
 xor eax, eax
 leave_
endproc
; Listens for that until the handle is closed; `ear` stays 0 when there is no Wi-Fi to listen to.
proc net_listen
 local %$v
 local %$h
 begin
 mov qword [%$h], 0
 inv WlanOpenHandle, 2, 0, &%$v, &%$h
 test eax, eax
 jnz .out
 inv WlanRegisterNotification, [%$h], 8, 0, &net_on_wlan, 0, 0, 0
 test eax, eax
 jnz .no
 mov rax, [%$h]
 mov [ear], rax
 jmp .out
.no:
 inv WlanCloseHandle, [%$h], 0
.out:
 leave_
endproc

; --- radios ---

; → rax: IRadioStatics or 0
proc net_radio_statics
 begin
 lw rcx, "Windows.Devices.Radios.Radio"
 call_ ro_statics, rcx, &IID_IRadioStatics
 leave_
endproc
; Asks for all radios: there may be a second one of a kind on a stick. Into radio_p, radio_kind, radio_n; until the end of the turn
proc net_radios
 local %$o
 local %$n
 begin
 mov dword [radio_n], -1
 call net_radio_statics
 test rax, rax
 jz .out
 mov qword [%$o], 0
 com rax, IRadioStatics.get_radios_async, &%$o
 failed .out
 call_ own, [%$o]
 call_ ro_result, rax, PATIENCE
 test rax, rax
 jz .out
 mov rbx, rax
 mov dword [%$n], 0
 com rbx, 56, &%$n
 failed .out
 mov dword [radio_n], 0
 xor esi, esi
.next:
 cmp esi, [%$n]
 jae .out
 mov qword [%$o], 0
 com rbx, 48, rsi, &%$o
 failed .skip
 call_ own, [%$o]
 call_ query, rax, &IID_IRadio
 test rax, rax
 jz .skip
 mov rdi, rax
 mov dword [%$o], -1
 com rdi, IRadio.kind, &%$o
 failed .skip
 mov eax, [radio_n]
 cmp eax, MOST_RADIOS
 jae .out
 lea rcx, [radio_p]
 mov [rcx + rax * 8], rdi
 lea rcx, [radio_kind]
 mov edx, [%$o]
 mov [rcx + rax * 4], edx
 inc dword [radio_n]
.skip:
 inc esi
 jmp .next
.out:
 leave_
endproc
; Switches the radios of kind ecx; edx: on
proc net_power
 local %$o
 begin
 mov r12d, ecx
 mov r13d, RadioState_On
 mov eax, RadioState_Off
 test edx, edx
 cmovz r13d, eax
 call net_radio_statics
 test rax, rax
 jz .out
 mov qword [%$o], 0
 com rax, IRadioStatics.request_access_async, &%$o
 failed .out
 call_ own, [%$o]
 call_ ro_wait, rax, PATIENCE
 call net_radios
 xor esi, esi
.next:
 cmp esi, [radio_n]
 jge .out
 lea rcx, [radio_kind]
 cmp [rcx + rsi * 4], r12d
 jne .skip
 lea rcx, [radio_p]
 mov rbx, [rcx + rsi * 8]
 mov qword [%$o], 0
 com rbx, IRadio.set_state_async, r13, &%$o
 failed .skip
 call_ own, [%$o]
 call_ ro_wait, rax, PATIENCE
 test eax, eax
 jz .skip
 ; Some drivers say they are done before they are.
 mov edi, 40
.look:
 mov [%$o], r13d
 com rbx, IRadio.state, &%$o
 failed .skip
 cmp [%$o], r13d
 je .skip
 inv Sleep, 50
 dec edi
 jnz .look
.skip:
 inc esi
 jmp .next
.out:
 leave_
endproc
; Whether a radio of kind ecx is on; edx: how it was → eax: -1 there is none, 0, 1. What cannot be asked right now is as it was.
proc net_is_on
 local %$v
 begin
 mov r12d, ecx
 mov eax, edx
 cmp dword [radio_n], 0
 jl .out
 mov edi, -1
 xor esi, esi
.next:
 cmp esi, [radio_n]
 jge .done
 lea rcx, [radio_kind]
 cmp [rcx + rsi * 4], r12d
 jne .skip
 cmp edi, 1
 je .skip
 xor edi, edi
 mov dword [%$v], RadioState_Off
 lea rcx, [radio_p]
 com [rcx + rsi * 8], IRadio.state, &%$v
 failed .skip
 cmp dword [%$v], RadioState_On
 jne .skip
 mov edi, 1
.skip:
 inc esi
 jmp .next
.done:
 mov eax, edi
.out:
 leave_
endproc
; Listens to the radios of kind ecx. They come and go with their adapters.
proc net_watch
 local %$token
 begin
 mov r12d, ecx
 cmp dword [radio_n], 0
 jl .out
 xor edi, edi               ; how many there are, less how many are heard
 xor esi, esi
.count:
 cmp esi, [radio_n]
 jge .counted
 lea rcx, [radio_kind]
 cmp [rcx + rsi * 4], r12d
 jne .not
 inc edi
.not:
 inc esi
 jmp .count
.counted:
 xor esi, esi
 lea rbx, [watched]
.had:
 cmp esi, [watched_n]
 jge .compared
 cmp [rbx + WATCHED.kind], r12d
 jne .foreign
 dec edi
.foreign:
 add rbx, WATCHED_size
 inc esi
 jmp .had
.compared:
 test edi, edi
 jz .out
 call_ net_unwatch, r12
 xor esi, esi
.next:
 cmp esi, [radio_n]
 jge .out
 lea rcx, [radio_kind]
 cmp [rcx + rsi * 4], r12d
 jne .skip
 cmp dword [watched_n], MOST_RADIOS
 jae .out
 lea rcx, [radio_p]
 mov rbx, [rcx + rsi * 8]
 com rbx, IRadio.state_changed, &ear_object, &%$token
 failed .skip
 call_ keep, rbx
 mov eax, [watched_n]
 inc dword [watched_n]
 imul eax, WATCHED_size
 lea rcx, [watched]
 add rcx, rax
 mov [rcx + WATCHED.radio], rbx
 mov rax, [%$token]
 mov [rcx + WATCHED.token], rax
 mov [rcx + WATCHED.kind], r12d
.skip:
 inc esi
 jmp .next
.out:
 leave_
endproc
; No longer listens to those of kind ecx
proc net_unwatch
 begin
 mov r12d, ecx
 lea rbx, [watched]
 mov rdi, rbx               ; where the next one that stays goes
 mov esi, [watched_n]
 mov dword [watched_n], 0
.next:
 test esi, esi
 jz .out
 cmp [rbx + WATCHED.kind], r12d
 je .go
 movups xmm0, [rbx]
 movups [rdi], xmm0
 mov rax, [rbx + 16]
 mov [rdi + 16], rax
 add rdi, WATCHED_size
 inc dword [watched_n]
 jmp .more
.go:
 com [rbx + WATCHED.radio], IRadio.remove_state_changed, [rbx + WATCHED.token]
 call_ release, [rbx + WATCHED.radio]
.more:
 add rbx, WATCHED_size
 dec esi
 jmp .next
.out:
 leave_
endproc

; --- the connection ---

; → rax: INetworkInformationStatics or 0
proc net_information
 begin
 lw rcx, "Windows.Networking.Connectivity.NetworkInformation"
 call_ ro_statics, rcx, &IID_INetworkInformationStatics
 leave_
endproc
; Which connection leads out, into `net_desk`
proc net_status
 local %$o
 begin
 lea rbx, [net_desk]
 xor eax, eax
 mov [rbx + NET.online], eax
 mov [rbx + NET.wireless], eax
 mov [rbx + NET.bars], eax
 call_ net_put, &rbx + NET.name, 0, 128
 call net_information
 test rax, rax
 jz .out
 mov qword [%$o], 0
 com rax, INetworkInformationStatics.get_internet_connection_profile, &%$o
 failed .out
 mov rsi, [%$o]
 test rsi, rsi              ; not connected to anything
 jz .out
 call_ own, rsi
 mov dword [%$o], 0
 com rsi, IConnectionProfile.get_network_connectivity_level, &%$o
 xor eax, eax
 cmp dword [%$o], NetworkConnectivityLevel_InternetAccess
 sete al
 mov [rbx + NET.online], eax
 mov qword [%$o], 0
 com rsi, IConnectionProfile.profile_name, &%$o
 failed .named
 call_ from_hs, [%$o]
 call_ net_put, &rbx + NET.name, rax, 128
.named:
 mov dword [rbx + NET.bars], 4
 call_ query, rsi, &IID_IConnectionProfile2
 test rax, rax
 jz .out
 mov rsi, rax
 mov qword [%$o], 0
 com rsi, IConnectionProfile2.is_wlan_connection_profile, &%$o
 xor eax, eax
 cmp byte [%$o], 0
 setne al
 mov [rbx + NET.wireless], eax
 ; There are no bars on a cable.
 mov qword [%$o], 0
 com rsi, IConnectionProfile2.get_signal_bars, &%$o
 failed .out
 call_ own, [%$o]
 call_ net_unbox, rax, &IID_IReference_UInt8
 cmp eax, 4
 ja .out
 mov [rbx + NET.bars], eax
.out:
 leave_
endproc

; --- Wi-Fi ---

IFACE equ 532
; The Wi-Fi adapter that is connected, or else the first one, into wlan_h and wlan_face → eax: 1 when there is one; `net_shut` it.
proc net_wlan
 local %$v
 local %$l
 begin
 mov qword [wlan_h], 0
 inv WlanOpenHandle, 2, 0, &%$v, &wlan_h
 test eax, eax
 jnz .no
 mov qword [%$l], 0
 inv WlanEnumInterfaces, [wlan_h], 0, &%$l
 test eax, eax
 jnz .shut
 mov rbx, [%$l]
 test rbx, rbx
 jz .shut
 ; How many, a number nobody needs, and then the interfaces, which start with their id. Their state is the last word.
 mov ecx, [rbx]
 mov edi, ecx
 lea rsi, [rbx + 8]
 mov rdx, rsi
.next:
 test ecx, ecx
 jz .chosen
 cmp dword [rdx + IFACE - 4], 1
 je .connected
 add rdx, IFACE
 dec ecx
 jmp .next
.connected:
 mov rsi, rdx
.chosen:
 test edi, edi
 jz .none
 movups xmm0, [rsi]
 movups [wlan_face], xmm0
.none:
 inv WlanFreeMemory, rbx
 mov eax, 1
 test edi, edi
 jnz .out
.shut:
 call net_shut
.no:
 xor eax, eax
.out:
 leave_
endproc
proc net_shut
 begin
 inv WlanCloseHandle, [wlan_h], 0
 leave_
endproc
; Reads the list of networks into `net_fresh` → eax: 0, or why not
proc net_read
 local %$l
 begin
 mov dword [net_fresh_n], 0
 mov qword [%$l], 0
 inv WlanGetAvailableNetworkList, [wlan_h], &wlan_face, 0, 0, &%$l
 test eax, eax
 jnz .out
 mov rbx, [%$l]
 mov eax, -1
 test rbx, rbx
 jz .out
 call_ net_sift, rbx
 inv WlanFreeMemory, rbx
 xor eax, eax
.out:
 leave_
endproc
; A WLAN_AVAILABLE_NETWORK_LIST at rcx into `net_fresh`. Each name comes once; the best ones are in front.
proc net_sift
 begin
 mov r12d, [rcx]
 lea rsi, [rcx + 8]
 mov dword [net_fresh_n], 0
.next:
 test r12d, r12d
 jz .sort
 ; Written behind the others, where it stays when the name is a new one
 mov edi, [net_fresh_n]
 imul edi, WIFI_size
 lea rax, [net_fresh]
 add rdi, rax
 call_ net_zero, rdi, WIFI_size
 call_ net_ssid, &rsi + WLAN_AVAILABLE_NETWORK.dot11_ssid + 4, dword [rsi + WLAN_AVAILABLE_NETWORK.dot11_ssid], &rdi + WIFI.ssid
 cmp word [rdi + WIFI.ssid], 0
 je .skip
 call_ net_put, &rdi + WIFI.profile, &rsi + WLAN_AVAILABLE_NETWORK.str_profile_name, 256
 mov eax, [rsi + WLAN_AVAILABLE_NETWORK.wlan_signal_quality]
 mov [rdi + WIFI.signal], eax
 xor eax, eax
 cmp dword [rsi + WLAN_AVAILABLE_NETWORK.b_security_enabled], 0
 setne al
 mov [rdi + WIFI.secure], eax
 mov eax, [rsi + WLAN_AVAILABLE_NETWORK.dw_flags]
 mov ecx, eax
 and eax, 1
 mov [rdi + WIFI.connected], eax
 shr ecx, 1
 and ecx, 1
 mov [rdi + WIFI.known], ecx
 call_ net_lock, dword [rdi + WIFI.secure], dword [rsi + WLAN_AVAILABLE_NETWORK.dot11_default_auth_algorithm]
 mov [rdi + WIFI.lock], eax
 call_ net_find, &net_fresh, dword [net_fresh_n], &rdi + WIFI.ssid
 test rax, rax
 jnz .again
 cmp dword [net_fresh_n], MOST_NETS
 jae .skip
 inc dword [net_fresh_n]
 jmp .skip
.again:
 mov rbx, rax
 mov eax, [rdi + WIFI.signal]
 cmp eax, [rbx + WIFI.signal]
 jbe .weaker
 mov [rbx + WIFI.signal], eax
.weaker:
 mov eax, [rdi + WIFI.known]
 or [rbx + WIFI.known], eax
 mov eax, [rdi + WIFI.connected]
 or [rbx + WIFI.connected], eax
 ; Two different ones can have the same name. Better to ask for a password in vain.
 mov eax, [rdi + WIFI.secure]
 cmp eax, [rbx + WIFI.secure]
 jbe .as_safe
 mov [rbx + WIFI.secure], eax
 mov eax, [rdi + WIFI.lock]
 mov [rbx + WIFI.lock], eax
.as_safe:
 cmp word [rbx + WIFI.profile], 0
 jne .skip
 call_ net_put, &rbx + WIFI.profile, &rdi + WIFI.profile, 256
.skip:
 add rsi, WLAN_AVAILABLE_NETWORK_size
 dec r12d
 jmp .next
.sort:
 call_ net_sort, &net_fresh, dword [net_fresh_n], WIFI_size, &net_before
 leave_
endproc
; Whether network rcx goes before rdx: what is connected, then what is known, then the stronger one → eax
net_before:
 mov eax, [rcx + WIFI.connected]
 cmp eax, [rdx + WIFI.connected]
 jne .differ
 mov eax, [rcx + WIFI.known]
 cmp eax, [rdx + WIFI.known]
 jne .differ
 mov eax, [rcx + WIFI.signal]
 cmp eax, [rdx + WIFI.signal]
.differ:
 seta al
 movzx eax, al
 ret
; How a network is locked: ecx: whether it is, edx: DOT11_AUTH_ALGORITHM → eax
net_lock:
 mov eax, L_WPA
 cmp edx, 4
 je .out
 mov eax, L_WPA2
 cmp edx, 7
 je .out
 mov eax, L_WPA3
 cmp edx, 9
 je .out
 mov eax, L_OWE
 cmp edx, 10
 je .out
 mov eax, L_OPEN
 test ecx, ecx
 jz .out
 mov eax, L_OTHER
.out:
 ret
; The one called r8 among edx networks at rcx → rax or 0
proc net_find
 begin
 mov rbx, rcx
 mov esi, edx
 mov rdi, r8
.next:
 test esi, esi
 jz .no
 call_ wsame, &rbx + WIFI.ssid, rdi
 test eax, eax
 jnz .found
 add rbx, WIFI_size
 dec esi
 jmp .next
.found:
 mov rax, rbx
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Puts network rcx behind those in `lined`
proc net_line_up
 begin
 mov rsi, rcx
 mov eax, [lined_n]
 cmp eax, MOST_NETS
 jae .out
 inc dword [lined_n]
 imul eax, WIFI_size
 lea rdi, [lined]
 add rdi, rax
 mov ecx, WIFI_size / 4
 rep movsd
.out:
 leave_
endproc
; `net_fresh` becomes the list of `net_desk`, in the order of the old one, so that nothing moves away under the pointer. What is connected goes
; to the front, what is new to the end.
proc net_settle
 begin
 mov dword [lined_n], 0
 cmp dword [net_kept], 0
 je .rest
 lea rbx, [net_fresh]
 mov esi, [net_fresh_n]
.connected:
 test esi, esi
 jz .old
 cmp dword [rbx + WIFI.connected], 0
 je .not
 call_ net_line_up, rbx
.not:
 add rbx, WIFI_size
 dec esi
 jmp .connected
.old:
 lea rbx, [net_desk + NET.wifis]
 mov esi, [net_desk + NET.wifis_n]
.next:
 test esi, esi
 jz .rest
 call_ net_find, &net_fresh, dword [net_fresh_n], &rbx + WIFI.ssid
 test rax, rax
 jz .gone
 cmp dword [rax + WIFI.connected], 0
 jne .gone
 call_ net_line_up, rax
.gone:
 add rbx, WIFI_size
 dec esi
 jmp .next
.rest:
 lea rbx, [net_fresh]
 mov esi, [net_fresh_n]
.new:
 test esi, esi
 jz .put
 call_ net_find, &lined, dword [lined_n], &rbx + WIFI.ssid
 test rax, rax
 jnz .there
 call_ net_line_up, rbx
.there:
 add rbx, WIFI_size
 dec esi
 jmp .new
.put:
 mov ecx, [lined_n]
 mov [net_desk + NET.wifis_n], ecx
 imul ecx, WIFI_size / 4
 lea rsi, [lined]
 lea rdi, [net_desk + NET.wifis]
 rep movsd
 mov dword [net_kept], 1
 leave_
endproc

; --- joining ---

; Text rcx to the end of `xml`
proc net_say
 begin
 mov rdx, rcx
 call_ wcopy, [xml_at]
 mov [xml_at], rax
 leave_
endproc
; The same for a text that may have signs in it that mean something there
proc net_say_safe
 begin
 mov rsi, rcx
 mov rdi, [xml_at]
.next:
 movzx eax, word [rsi]
 add rsi, 2
 lw rcx, "&amp;"
 cmp eax, '&'
 je .sign
 lw rcx, "&lt;"
 cmp eax, '<'
 je .sign
 lw rcx, "&gt;"
 cmp eax, '>'
 je .sign
 lw rcx, "&quot;"
 cmp eax, '"'
 je .sign
 mov [rdi], ax
 test eax, eax
 jz .out
 add rdi, 2
 jmp .next
.sign:
 mov rdx, rcx
 mov rcx, rdi
 call wcopy
 mov rdi, rax
 jmp .next
.out:
 mov [xml_at], rdi
 leave_
endproc
%macro say 1
 lw rcx, %1
 call net_say
%endmacro
; Writes a profile into `xml`: network rcx, password rdx (may be empty), lock r8d → rax: xml
proc net_profile
 begin
 mov rsi, rcx
 mov rdi, rdx
 mov ebx, r8d
 lea rax, [xml]
 mov [xml_at], rax
 say '<?xml version="1.0"?><WLANProfile xmlns="http://www.microsoft.com/networking/WLAN/profile/v1"><name>'
 call_ net_say_safe, rsi
 say '</name><SSIDConfig><SSID><name>'
 call_ net_say_safe, rsi
 say '</name></SSID></SSIDConfig><connectionType>ESS</connectionType><connectionMode>'
 ; Anybody can put up an open network with the same name, so those are never joined unasked.
 lw rcx, "manual"
 cmp word [rdi], 0
 je .mode
 lw rcx, "auto"
.mode:
 call net_say
 say '</connectionMode><MSM><security><authEncryption><authentication>'
 lw rcx, "OWE"
 lw r12, "AES"
 cmp ebx, L_OWE
 je .kind
 lw rcx, "WPA3SAE"
 cmp ebx, L_WPA3
 je .kind
 lw rcx, "WPAPSK"
 lw r12, "TKIP"
 cmp ebx, L_WPA
 je .kind
 lw rcx, "open"
 lw r12, "none"
 cmp word [rdi], 0
 je .kind
 lw rcx, "WPA2PSK"
 lw r12, "AES"
.kind:
 call net_say
 say '</authentication><encryption>'
 call_ net_say, r12
 say '</encryption><useOneX>false</useOneX></authEncryption>'
 cmp word [rdi], 0
 je .open
 say '<sharedKey><keyType>passPhrase</keyType><protected>false</protected><keyMaterial>'
 call_ net_say_safe, rdi
 say '</keyMaterial></sharedKey>'
.open:
 say '</security></MSM></WLANProfile>'
 lea rax, [xml]
 leave_
endproc
; Gives Windows a profile: network rcx, password rdx, lock r8d, r9d: 1 to replace the one that is there → eax: 0, or why it does not take it
proc net_save
 local %$why
 begin
 mov ebx, r9d
 call net_profile
 inv WlanSetProfile, [wlan_h], &wlan_face, 0, &xml, 0, rbx, 0, &%$why
 mov esi, eax
 call_ net_zero, &xml, 6144 * 2
 mov eax, esi
 leave_
endproc
; Starts joining network rcx; rdx: password or 0 → eax: 1, or 0 with the reason in `refused`, which is 0 when it is not there any more
proc net_join
 local %$c, WLAN_CONNECTION_PARAMETERS_size
 begin
 mov rsi, rcx
 mov rdi, rdx
 call net_read
 mov [refused], eax
 test eax, eax
 jnz .no
 call_ net_find, &net_fresh, dword [net_fresh_n], rsi
 test rax, rax
 jz .no
 mov rbx, rax
 mov r12, rsi               ; what the profile is called
 test rdi, rdi
 jz .no_key
 call_ net_save, rsi, rdi, dword [rbx + WIFI.lock], 1
 test eax, eax
 jnz .mismatch
 jmp .go
.no_key:
 cmp dword [rbx + WIFI.known], 0
 je .new
 lea r12, [rbx + WIFI.profile]
 jmp .go
.new:
 cmp dword [rbx + WIFI.secure], 0
 jne .mismatch
 ; One that is there already will do as well.
 mov dword [%$c], 0
 call_ net_save, rsi, &%$c, dword [rbx + WIFI.lock], 0
.go:
 call_ net_zero, &%$c, WLAN_CONNECTION_PARAMETERS_size
 mov [%$c + WLAN_CONNECTION_PARAMETERS.str_profile], r12
 mov dword [%$c + WLAN_CONNECTION_PARAMETERS.dot11_bss_type], 3
 inv WlanConnect, [wlan_h], &wlan_face, &%$c, 0
 mov [refused], eax
 test eax, eax
 jnz .no
 mov eax, 1
 jmp .out
.mismatch:
 mov dword [refused], MISMATCH
.no:
 xor eax, eax
.out:
 leave_
endproc
; Whether the password was wrong: ecx: the reason, edx: 1 for one nobody has used before → eax. A network that just does not finish
; talking about the key can also be far away; that only counts against a new password.
net_denied:
 mov eax, 1
 cmp ecx, MISMATCH
 je .out
 test edx, edx
 jz .no
 cmp ecx, 0x48002
 jb .no
 cmp ecx, 0x48005
 jbe .out
.no:
 xor eax, eax
.out:
 ret
; For the tests
global net_denied, net_lock, net_bell, net_kept, net_fresh, net_fresh_n
; Joining network rcx came to nothing, for reason edx. An adapter is open.
proc net_give_up
 begin
 mov esi, edx
 call_ net_put, &net_desk + NET.failed, rcx, SSID
 call_ net_put, &net_desk + NET.joining, 0, SSID
 call_ net_denied, rsi, dword [fresh_key]
 mov [net_desk + NET.denied], eax
 cmp dword [fresh_key], 0
 je .out
 ; A wrong password must not stay, or nobody would be asked for the right one.
 inv WlanDeleteProfile, [wlan_h], &wlan_face, &net_desk + NET.failed, 0
.out:
 leave_
endproc

; --- the thread ---

; Does what ORDER rcx says, as far as it changes something
proc net_obey
 begin
 mov rbx, rcx
 mov eax, [rbx + ORDER.kind]
 cmp eax, O_WIFI
 je .wifi
 cmp eax, O_BLUETOOTH
 je .bluetooth
 cmp eax, O_CONNECT
 je .connect
 cmp eax, O_CHECK
 je .check
 cmp eax, O_JOINED
 je .joined
 cmp eax, O_DISCONNECT
 je .disconnect
 jmp .out
.wifi:
 mov ecx, RadioKind_WiFi
 jmp .power
.bluetooth:
 mov ecx, RadioKind_Bluetooth
.power:
 call_ net_power, rcx, dword [rbx + ORDER.a]
 inc dword [net_desk + NET.switched]
 jmp .out
.connect:
 call_ net_put, &net_desk + NET.failed, 0, SSID
 call_ net_put, &net_desk + NET.joining, 0, SSID
 mov dword [net_desk + NET.denied], 0
 inc dword [attempt]
 mov eax, [rbx + ORDER.b]
 mov [fresh_key], eax
 call net_wlan
 test eax, eax
 jz .out
 xor edx, edx
 lea rax, [rbx + ORDER.key]
 cmp dword [rbx + ORDER.b], 0
 cmovne rdx, rax
 call_ net_join, &rbx + ORDER.ssid, rdx
 test eax, eax
 jz .refused
 call_ net_put, &net_desk + NET.joining, &rbx + ORDER.ssid, SSID
 ; In case nothing is heard
 call_ net_send, O_CHECK, dword [attempt], 10, 0, 0, 2000
 jmp .shut
.refused:
 call_ net_give_up, &rbx + ORDER.ssid, dword [refused]
 jmp .shut
.check:
 mov eax, [rbx + ORDER.a]
 cmp eax, [attempt]
 jne .out
 cmp word [net_desk + NET.joining], 0
 je .out
 call net_wlan
 test eax, eax
 jz .out
 call net_read
 test eax, eax
 jnz .not_yet
 call_ net_find, &net_fresh, dword [net_fresh_n], &net_desk + NET.joining
 test rax, rax
 jz .not_yet
 cmp dword [rax + WIFI.connected], 0
 je .not_yet
 call_ net_put, &net_desk + NET.joining, 0, SSID
 jmp .shut
.not_yet:
 mov esi, [rbx + ORDER.b]
 test esi, esi
 jz .too_long
 dec esi
 call_ net_send, O_CHECK, dword [attempt], rsi, 0, 0, 2000
 jmp .shut
.too_long:
 call_ net_put, &rbx + ORDER.ssid, &net_desk + NET.joining, SSID
 call_ net_give_up, &rbx + ORDER.ssid, 0
 jmp .shut
.joined:
 cmp word [net_desk + NET.joining], 0
 je .out
 call_ wsame, &net_desk + NET.joining, &rbx + ORDER.ssid
 test eax, eax
 jz .out
 cmp dword [rbx + ORDER.a], 0
 je .worked
 call net_wlan
 test eax, eax
 jz .out
 call_ net_give_up, &rbx + ORDER.ssid, dword [rbx + ORDER.a]
 jmp .shut
.worked:
 call_ net_put, &net_desk + NET.joining, 0, SSID
 jmp .out
.disconnect:
 call_ net_put, &net_desk + NET.joining, 0, SSID
 call net_wlan
 test eax, eax
 jz .out
 inv WlanDisconnect, [wlan_h], &wlan_face, 0
.shut:
 call net_shut
.out:
 leave_
endproc
; Looks around. The list comes at once as far as it is known; Windows says when there is more.
proc net_scan
 begin
 inv GetTickCount64
 cmp rax, [until]
 jb .looking
 mov dword [net_kept], 0
.looking:
 add rax, 25000
 mov [until], rax
 cmp qword [ear], 0
 jne .hears
 call net_listen
.hears:
 ; Looking around takes the radio away from a network that is just being joined.
 cmp word [net_desk + NET.joining], 0
 jne .out
 call net_wlan
 test eax, eax
 jz .out
 inv WlanScan, [wlan_h], &wlan_face, 0, 0, 0
 call net_shut
 ; In case nothing is heard
 call_ net_send, O_LISTED, 0, 0, 0, 0, 4000
.out:
 leave_
endproc
; The list of networks, while somebody looks
proc net_list
 begin
 cmp dword [net_desk + NET.wifi], 0
 je .off
 inv GetTickCount64
 cmp rax, [until]
 jae .out
 call net_wlan
 test eax, eax
 jz .out
 call net_read
 mov esi, eax
 test eax, eax
 jnz .no
 call net_settle
.no:
 xor eax, eax
 cmp esi, ERROR_ACCESS_DENIED
 sete al
 mov [net_desk + NET.blocked], eax
 call net_shut
 jmp .out
.off:
 mov dword [net_desk + NET.wifis_n], 0
.out:
 leave_
endproc

; NET rdx to rcx, as much of it as is in use
proc net_copy
 begin
 mov rbx, rcx
 mov r12, rdx
 mov rdi, rbx
 mov rsi, r12
 mov ecx, NET.wifis / 4
 rep movsd
 imul ecx, [r12 + NET.wifis_n], WIFI_size / 4
 lea rdi, [rbx + NET.wifis]
 lea rsi, [r12 + NET.wifis]
 rep movsd
 imul ecx, [r12 + NET.devices_n], DEVICE_size / 4
 lea rdi, [rbx + NET.devices]
 lea rsi, [r12 + NET.devices]
 rep movsd
 leave_
endproc
; eax: 1 when NETs rcx and rdx say the same
proc net_alike
 begin
 mov rbx, rcx
 mov r12, rdx
 mov rdi, rbx
 mov rsi, r12
 mov ecx, NET.wifis / 4
 repe cmpsd
 jne .no
 imul ecx, [r12 + NET.wifis_n], WIFI_size / 4
 lea rdi, [rbx + NET.wifis]
 lea rsi, [r12 + NET.wifis]
 cmp eax, eax               ; none at all are the same
 repe cmpsd
 jne .no
 imul ecx, [r12 + NET.devices_n], DEVICE_size / 4
 lea rdi, [rbx + NET.devices]
 lea rsi, [r12 + NET.devices]
 cmp eax, eax
 repe cmpsd
 jne .no
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Text rdx (may be empty) becomes what the place at rcx points to
proc net_call_it
 begin
 mov rbx, rcx
 mov rsi, rdx
 cmp word [rsi], 0
 jne .some
 mov qword [rbx], 0
 jmp .out
.some:
 mov rcx, [rbx]
 test rcx, rcx
 jz .new
 call_ wsame, rcx, rsi
 test eax, eax
 jnz .out
.new:
 mov eax, [names_at]
 inc eax
 and eax, NAMES - 1
 mov [names_at], eax
 shl eax, 8
 lea rdi, [names]
 add rdi, rax
 call_ net_put, rdi, rsi, 128
 mov [rbx], rdi
.out:
 leave_
endproc
; Shows `net_desk` to the others when something in it is new; ecx: 1 for in any case
proc net_publish
 begin
 test ecx, ecx
 jnz .tell
 cmp dword [net_seq], 0
 je .tell
 call_ net_alike, &net_out, &net_desk
 test eax, eax
 jnz .out
.tell:
 inv AcquireSRWLockExclusive, &net_gate
 call_ net_copy, &net_out, &net_desk
 inc dword [net_seq]
 ; Not switched yet: the switch stays where it was put.
 mov eax, [net_desk + NET.switched]
 cmp eax, [net_asked]
 jne .switching
 mov eax, [net_desk + NET.wifi]
 mov [net_wifi], eax
 mov eax, [net_desk + NET.bluetooth]
 mov [net_bluetooth], eax
.switching:
 call_ net_call_it, &net_name, &net_desk + NET.name
 ; The connected ones are in front.
 lea rdx, [net_desk + NET.devices + DEVICE.name]
 cmp dword [net_desk + NET.devices_n], 0
 je .no_device
 cmp dword [net_desk + NET.devices + DEVICE.connected], 0
 jne .device
.no_device:
 lea rdx, [nobody]
.device:
 call_ net_call_it, &net_bt_name, rdx
 xor eax, eax
 cmp word [net_desk + NET.name], 0
 je .kind
 mov eax, [net_desk + NET.wireless]
 inc eax
.kind:
 mov [s_net], eax
 mov eax, [net_desk + NET.bars]
 mov [s_bars], eax
 mov eax, [net_desk + NET.online]
 mov [s_online], eax
 inv ReleaseSRWLockExclusive, &net_gate
 call_ changed, TP_NET | TP_BAR
.out:
 leave_
[section .rdata]
align 2
nobody: dw 0
__?SECT?__
endproc

; Runs as long as the program
proc net_work
 local %$token
 local %$mark
 local %$kind
 begin
 mov dword [net_desk + NET.wifi], -1
 mov dword [net_desk + NET.bluetooth], -1
 call net_listen
 call net_information
 test rax, rax
 jz .deaf
 com rax, INetworkInformationStatics.network_status_changed, &ear_object, &%$token
.deaf:
 ; All of the above stays until the end.
 call pool_mark
 mov [%$mark], rax
 xor ebx, ebx
 mov dword [%$kind], O_REFRESH
.turn:
 test rbx, rbx
 jz .done
 mov eax, [rbx + ORDER.kind]
 mov [%$kind], eax
 call_ net_obey, rbx
 call_ net_drop, rbx
.done:
 call net_status
 call net_radios
 call_ net_watch, RadioKind_WiFi
 call_ net_watch, RadioKind_Bluetooth
 call_ net_is_on, RadioKind_WiFi, dword [net_desk + NET.wifi]
 mov [net_desk + NET.wifi], eax
 call_ net_is_on, RadioKind_Bluetooth, dword [net_desk + NET.bluetooth]
 mov [net_desk + NET.bluetooth], eax
 cmp dword [%$kind], O_SCAN
 jne .list
 call net_scan
 call_ net_send, O_SCAN, 0, 0, 0, 0, 15000
.list:
 call net_list
 cmp dword [net_desk + NET.bluetooth], 1
 je .paired
 mov dword [net_desk + NET.devices_n], 0
 jmp .again
.paired:
 cmp dword [%$kind], O_DEVICES
 jne .publish
 call net_paired
.again:
 cmp dword [%$kind], O_DEVICES
 jne .publish
 cmp dword [net_looks_bluetooth], 0
 je .publish
 call_ net_send, O_DEVICES, 1, 0, 0, 0, 3000
.publish:
 ; Whoever asked to join shows that already, and has to hear even that nothing came of it.
 xor ecx, ecx
 cmp dword [%$kind], O_CONNECT
 sete cl
 call net_publish
 call_ pool_drain, [%$mark]
.wait:
 call_ net_take, -1
 mov rbx, rax
 test rbx, rbx
 jz .wait
 ; What was planned for a panel that has gone since
 cmp dword [rbx + ORDER.kind], O_SCAN
 jne .devices
 cmp dword [net_looks_wifi], 0
 jne .turn
 jmp .forget
.devices:
 cmp dword [rbx + ORDER.kind], O_DEVICES
 jne .turn
 cmp dword [rbx + ORDER.a], 0
 je .turn
 cmp dword [net_looks_bluetooth], 0
 jne .turn
.forget:
 call_ net_drop, rbx
 jmp .wait
 leave_
endproc
