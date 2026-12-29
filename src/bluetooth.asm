; The paired Bluetooth devices, and how full their batteries are. Only the thread of net.asm comes here.
%include "macros.inc"
%include "panel.inc"
%include "net.inc"
extern alloc, free_, own, query, hs, wlen, wsame, wstarts, net_iid_agile, net_iid_unknown

section .bss
alignb 8
paired_n: resd 1
merging: resd 1             ; many devices speak both languages; the second time they are known by name
paired: resb DEVICE_size * MOST_DEVICES

section .rdata
align 2
wide connected_, W("System.Devices.Aep.IsConnected")
wide battery_, W("{104EA319-6EE2-4701-BD47-8DDBF425BBE5} 2")

section .text
; Reads the paired devices into `net_desk`.
proc net_paired
 begin
 mov dword [paired_n], 0
 mov dword [merging], 0
 lw rcx, "Windows.Devices.Bluetooth.BluetoothDevice"
 call_ paired_ask, rcx, &IID_IBluetoothDeviceStatics2
 mov dword [merging], 1
 lw rcx, "Windows.Devices.Bluetooth.BluetoothLEDevice"
 call_ paired_ask, rcx, &IID_IBluetoothLEDeviceStatics2
 lea rbx, [paired]
 mov esi, [paired_n]
.next:
 test esi, esi
 jz .sort
 cmp dword [rbx + DEVICE.connected], 0
 jne .levels
 add rbx, DEVICE_size
 dec esi
 jmp .next
.levels:
 call paired_levels
.sort:
 call_ net_sort, &paired, dword [paired_n], DEVICE_size, &paired_before
 mov ecx, [paired_n]
 mov [net_desk + NET.devices_n], ecx
 imul ecx, DEVICE_size / 4
 lea rsi, [paired]
 lea rdi, [net_desk + NET.devices]
 rep movsd
 leave_
endproc
; Whether device rcx goes before rdx: the connected ones, then by name → eax
proc paired_before
 begin
 mov eax, [rcx + DEVICE.connected]
 cmp eax, [rdx + DEVICE.connected]
 jne .differ
 mov rbx, rcx
 inv CompareStringOrdinal, rbx, -1, rdx, -1, 1
 cmp eax, 1
 sete al
 jmp .out
.differ:
 seta al
.out:
 movzx eax, al
 leave_
endproc
; → rax: DeviceInformation with the face rcx (a GUID), or 0
proc paired_statics
 begin
 mov rdx, rcx
 lw rcx, "Windows.Devices.Enumeration.DeviceInformation"
 call_ ro_statics, rcx, rdx
 leave_
endproc
; Asks for the paired devices of class rcx, whose statics are rdx (a GUID) → eax: 1 when Windows has answered
proc paired_ask
 local %$s
 local %$o
 begin
 xor edi, edi
 call ro_statics
 test rax, rax
 jz .out
 mov qword [%$s], 0
 com rax, IBluetoothDeviceStatics2.get_device_selector_from_pairing_state, 1, &%$s
 failed .out
 call_ paired_statics, &IID_IDeviceInformationStatics
 test rax, rax
 jz .done
 mov qword [%$o], 0
 com rax, IDeviceInformationStatics.find_all_async_aqs_filter_and_additional_properties, [%$s], &text_connected, &%$o
 failed .done
 call_ own, [%$o]
 call_ paired_found, rax, &connected_, &IID_IReference_Boolean, &paired_add
 mov edi, eax
.done:
 inv WindowsDeleteString, [%$s]
.out:
 mov eax, edi
 leave_
endproc
; Battery levels hang on a driver-level device with a similar name → eax: 1 when Windows has answered
proc paired_levels
 local %$o
 begin
 lw rcx, 'System.Devices.DeviceInstanceId:~<"BTH"'
 call hs
 mov rbx, rax
 call_ paired_statics, &IID_IDeviceInformationStatics2
 test rax, rax
 jz .out
 mov qword [%$o], 0
 com rax, IDeviceInformationStatics2.find_all_async_with_kind_aqs_filter_and_additional_properties, rbx, &text_battery, DeviceInformationKind_Device, &%$o
 failed .no
 call_ own, [%$o]
 call_ paired_found, rax, &battery_, &IID_IReference_UInt8, &paired_level
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Calls r9 for each device that operation rcx finds: rcx: its name, edx: property rdx (a text) in a box of the kind r8 (a GUID), or -1
; → eax: 1 when it found an answer
proc paired_found
 local %$n
 local %$o
 local %$iid
 local %$name
 begin
 mov r12, rdx
 mov [%$iid], r8
 mov r13, r9
 call_ ro_result, rcx, PATIENCE
 test rax, rax
 jz .out
 mov rbx, rax
 mov dword [%$n], 0
 com rbx, 56, &%$n
 failed .no
 xor esi, esi
.next:
 cmp esi, [%$n]
 jae .yes
 mov qword [%$o], 0
 com rbx, 48, rsi, &%$o
 failed .skip
 call_ own, [%$o]
 call_ query, rax, &IID_IDeviceInformation
 test rax, rax
 jz .skip
 mov rdi, rax
 mov qword [%$o], 0
 com rdi, IDeviceInformation.name, &%$o
 failed .skip
 call_ from_hs, [%$o]
 mov [%$name], rax
 mov r14d, -1
 mov qword [%$o], 0
 com rdi, IDeviceInformation.properties, &%$o
 failed .told
 call_ own, [%$o]
 mov rdi, rax
 call_ hs, r12
 mov rdx, rax
 mov qword [%$o], 0
 com rdi, 48, rdx, &%$o     ; Lookup
 failed .told
 call_ own, [%$o]
 call_ net_unbox, rax, [%$iid]
 mov r14d, eax
.told:
 call_ r13, [%$name], r14
.skip:
 inc esi
 jmp .next
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Device rcx, edx: 1 when it is connected
proc paired_add
 begin
 mov rsi, rcx
 xor edi, edi
 test edx, edx
 setg dil
 cmp word [rsi], 0
 je .out
 cmp dword [merging], 0
 je .new
 lea rbx, [paired]
 mov r12d, [paired_n]
.next:
 test r12d, r12d
 jz .new
 call_ wsame, &rbx + DEVICE.name, rsi
 test eax, eax
 jnz .known
 add rbx, DEVICE_size
 dec r12d
 jmp .next
.known:
 or [rbx + DEVICE.connected], edi
 jmp .out
.new:
 mov eax, [paired_n]
 cmp eax, MOST_DEVICES
 jae .out
 inc dword [paired_n]
 imul eax, DEVICE_size
 lea rbx, [paired]
 add rbx, rax
 call_ net_put, &rbx + DEVICE.name, rsi, 128
 mov [rbx + DEVICE.connected], edi
 mov dword [rbx + DEVICE.battery], -1
.out:
 leave_
endproc
; What is called rcx has edx percent, or says nothing (-1)
proc paired_level
 begin
 mov rsi, rcx
 mov edi, edx
 test edi, edi
 js .out
 mov eax, 100
 cmp edi, eax
 cmova edi, eax
 lea rbx, [paired]
 mov r12d, [paired_n]
.next:
 test r12d, r12d
 jz .out
 cmp dword [rbx + DEVICE.connected], 0
 je .skip
 call_ wstarts, rsi, &rbx + DEVICE.name
 test eax, eax
 jnz .this
.skip:
 add rbx, DEVICE_size
 dec r12d
 jmp .next
.this:
 mov [rbx + DEVICE.battery], edi
.out:
 leave_
endproc

; A collection of one text, which is how Windows wants to be told what to look up: its calls, then the text. It never goes away.
; What goes through it is made each time: its calls, the text, how many hold it, whether it is through.
ITER.text equ 8
ITER.held equ 16
ITER.through equ 20
section .rdata
align 8
text_calls: dq text_query, text_count, text_count, text_no, text_no, text_no, text_first
iter_calls: dq iter_query, iter_add, iter_release, text_no, text_no, text_no, iter_current, iter_has, iter_next, iter_many
IID_inspectable: dd 0xAF86E2E0
 dw 0xB12D, 0x4C6A
 db 0x9C, 0x5A, 0xD7, 0xAA, 0x65, 0x10, 0x1E, 0x90
section .data
align 8
global text_connected, text_battery
text_connected: dq text_calls, connected_
text_battery: dq text_calls, battery_
section .text
text_count:
 mov eax, 1
 ret
; Nobody asks for this.
text_no:
 mov eax, 0x80004001
 ret
; is_ GUID: goes to .yes when it is the one that is asked for
%macro is_ 1
 lea rcx, [%1]
 call net_same_guid
 test eax, eax
 jnz .yes
%endmacro
; this, GUID, place
text_query:
 mov r10, rcx
 is_ IID_IIterable_String
 is_ net_iid_unknown
 is_ net_iid_agile
 is_ IID_inspectable
 mov qword [r8], 0
 mov eax, 0x80004002
 ret
.yes:
 mov [r8], r10
 xor eax, eax
 ret
iter_query:
 mov r10, rcx
 is_ IID_IIterator_String
 is_ net_iid_unknown
 is_ net_iid_agile
 is_ IID_inspectable
 mov qword [r8], 0
 mov eax, 0x80004002
 ret
.yes:
 lock inc dword [r10 + ITER.held]
 mov [r8], r10
 xor eax, eax
 ret
; this, place
proc text_first
 begin
 mov rbx, rcx
 mov rsi, rdx
 call_ alloc, 24
 lea rcx, [iter_calls]
 mov [rax], rcx
 mov rcx, [rbx + 8]
 mov [rax + ITER.text], rcx
 mov dword [rax + ITER.held], 1
 mov [rsi], rax
 xor eax, eax
 leave_
endproc
iter_add:
 mov eax, 1
 lock xadd [rcx + ITER.held], eax
 inc eax
 ret
proc iter_release
 begin
 mov esi, -1
 lock xadd [rcx + ITER.held], esi
 dec esi
 jnz .out
 call free_
.out:
 mov eax, esi
 leave_
endproc
; The text as Windows wants it, for whoever goes through with rcx, to rdx → eax
proc iter_text
 begin
 mov rsi, [rcx + ITER.text]
 mov rdi, rdx
 call_ wlen, rsi
 inv WindowsCreateString, rsi, rax, rdi
 leave_
endproc
iter_current:
 mov qword [rdx], 0
 cmp dword [rcx + ITER.through], 0
 je iter_text
 mov eax, 0x8000000B        ; out of bounds
 ret
iter_has:
 xor eax, eax
 cmp dword [rcx + ITER.through], 0
 sete byte [rdx]
 ret
iter_next:
 mov dword [rcx + ITER.through], 1
 mov byte [rdx], 0
 xor eax, eax
 ret
; this, room, where the texts go, where their number goes
proc iter_many
 begin
 mov dword [r9], 0
 test edx, edx
 jz .out
 cmp dword [rcx + ITER.through], 0
 jne .out
 mov dword [rcx + ITER.through], 1
 mov dword [r9], 1
 mov rdx, r8
 call iter_text
 jmp .end
.out:
 xor eax, eax
.end:
 leave_
endproc
