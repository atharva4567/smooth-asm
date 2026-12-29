; The tests of the network, without touching it: `python tools/net_tests.py`. A line with its number for each that fails; how many as exit
; code. With `--look` it also asks Windows what there is, and prints only numbers.
%include "macros.inc"
%include "model.inc"
%include "panel.inc"
%include "net.inc"
extern base_init, alloc, own, query, wsame, wint, wcopy, thread_init, pool_mark, pool_drain
extern net_take, net_drop, net_sift, net_settle, net_on_wlan, net_profile, net_denied, net_lock, net_bell, net_kept, net_fresh, net_fresh_n
extern net_look, net_ask, net_forget, net_status, net_radios, net_is_on, net_wlan, net_shut, net_read, net_begin, net_refresh, net_paired
extern paired_before, paired_statics, paired_ask, text_connected, wifi_open, wifi_close, wifi_act
extern net_iid_unknown

section .bss
alignb 8
bad: resd 1
all: resd 1
list: resb 8 + 6 * WLAN_AVAILABLE_NETWORK_size
news: resb 40
joined: resb 572
devices: resb DEVICE_size * 3

section .text
proc say
 local %$b, 2048
 local %$n
 begin
 inv WideCharToMultiByte, 65001, 0, rcx, -1, &%$b, 2048, 0, 0
 lea ebx, [rax - 1]
 inv GetStdHandle, -11
 inv WriteFile, rax, &%$b, rbx, &%$n, 0
 leave_
endproc
; Text rcx, then number edx (signed)
proc say_n
 local %$t, 64
 begin
 movsxd rbx, edx
 call say
 call_ wint, &%$t, rbx
 mov dword [rax], 10
 call_ say, &%$t
 leave_
endproc
; eax: 0 when a test has failed; they are counted as they come
proc told_
 begin
 inc dword [all]
 test eax, eax
 jnz .out
 inc dword [bad]
 mov edx, [all]
 lw rcx, "wrong: test number "
 call say_n
.out:
 leave_
endproc
%macro good 0
 call told_
%endmacro
; same [memory] or register, number
%macro same 2
 cmp %1, %2
 sete al
 movzx eax, al
 good
%endmacro
%macro text_is 2
 lw rdx, %2
 lea rcx, [%1]
 call wsame
 good
%endmacro
; Whether rcx has rdx in it → eax
proc has
 begin
 mov rbx, rcx
 mov rsi, rdx
.next:
 extern wstarts
 call_ wstarts, rbx, rsi
 test eax, eax
 jnz .out
 cmp word [rbx], 0
 je .out
 add rbx, 2
 jmp .next
.out:
 leave_
endproc
%macro has_ 1
 lw rdx, %1
 mov rcx, r15
 call has
 good
%endmacro
%macro hasnt 1
 lw rdx, %1
 mov rcx, r15
 call has
 xor eax, 1
 good
%endmacro
; put_ number, name in UTF-8, signal, secure, flags, profile, auth
%macro put_ 7
 lea rdi, [list + 8 + %1 * WLAN_AVAILABLE_NETWORK_size]
 mov dword [rdi + WLAN_AVAILABLE_NETWORK.wlan_signal_quality], %3
 mov dword [rdi + WLAN_AVAILABLE_NETWORK.b_security_enabled], %4
 mov dword [rdi + WLAN_AVAILABLE_NETWORK.dw_flags], %5
 mov dword [rdi + WLAN_AVAILABLE_NETWORK.dot11_default_auth_algorithm], %7
[section .rdata]
%%s: db %2
%%n equ $ - %%s
__?SECT?__
 lw rdx, %6
 call_ wcopy, rdi
 mov dword [rdi + WLAN_AVAILABLE_NETWORK.dot11_ssid], %%n
 lea rsi, [%%s]
 add rdi, WLAN_AVAILABLE_NETWORK.dot11_ssid + 4
 mov ecx, %%n
 rep movsb
%endmacro
; The next order, which has to be there already → rbx
%macro next_ 1
 call_ net_take, 0
 mov rbx, rax
 test rax, rax
 setne al
 movzx eax, al
 good
 same dword [rbx + ORDER.kind], %1
%endmacro
%macro none_ 0
 call_ net_take, 0
 same rax, 0
%endmacro
; Network number %1 in %2 is called %3
%macro named 3
 text_is %2 + %1 * WIFI_size + WIFI.ssid, %3
%endmacro
; seen_ slot, name, signal, connected
%macro seen_ 4
 lw rdx, %2
 call_ net_put, &rdi + %1 * WIFI_size + WIFI.ssid, rdx, SSID
 mov dword [rdi + %1 * WIFI_size + WIFI.signal], %3
 mov dword [rdi + %1 * WIFI_size + WIFI.connected], %4
 mov dword [rdi + %1 * WIFI_size + WIFI.secure], 1
%endmacro

proc t_profile
 begin
 lw rcx, 'a<b>&"c'
 lw rdx, "p&<w"
 call_ net_profile, rcx, rdx, L_WPA2
 mov r15, rax
 has_ "<name>a&lt;b&gt;&amp;&quot;c</name>"
 has_ "<keyMaterial>p&amp;&lt;w</keyMaterial>"
 has_ ">auto<"
 has_ "<authentication>WPA2PSK</authentication><encryption>AES<"
 has_ "</security></MSM></WLANProfile>"
 lw rcx, "open"
 call_ net_profile, rcx, &nobody, L_OPEN
 mov r15, rax
 hasnt "sharedKey"
 has_ ">manual<"
 has_ ">open</authentication><encryption>none<"
 lw rcx, "n"
 lw rdx, "password"
 call_ net_profile, rcx, rdx, L_WPA3
 mov r15, rax
 has_ ">WPA3SAE<"
 lw rcx, "n"
 lw rdx, "password"
 call_ net_profile, rcx, rdx, L_WPA
 mov r15, rax
 has_ ">WPAPSK</authentication><encryption>TKIP<"
 lw rcx, "n"
 call_ net_profile, rcx, &nobody, L_OWE
 mov r15, rax
 has_ ">OWE<"
 hasnt "sharedKey"
 leave_
[section .rdata]
nobody: dw 0
__?SECT?__
endproc
proc t_orders
 begin
 none_
 lw r9, "żółw"
 lw rax, "p&\w"
 call_ net_send, O_CONNECT, 0, 1, r9, rax, 0
 call_ net_order, O_DISCONNECT
 next_ O_CONNECT
 text_is rbx + ORDER.ssid, "żółw"
 text_is rbx + ORDER.key, "p&\w"
 same dword [rbx + ORDER.b], 1
 call_ net_drop, rbx
 next_ O_DISCONNECT
 call_ net_drop, rbx
 ; The same thing twice is one order, but not when they are different, and not what somebody clicked.
 call_ net_order, O_REFRESH
 call_ net_order, O_REFRESH
 call_ net_send, O_DEVICES, 1, 0, 0, 0, 0
 call_ net_send, O_DEVICES, 0, 0, 0, 0, 0
 call_ net_send, O_WIFI, 0, 0, 0, 0, 0
 call_ net_send, O_WIFI, 0, 0, 0, 0, 0
 next_ O_REFRESH
 next_ O_DEVICES
 next_ O_DEVICES
 next_ O_WIFI
 next_ O_WIFI
 none_
 ; One that comes later lets the others pass.
 call_ net_send, O_CHECK, 7, 3, 0, 0, 60
 call_ net_send, O_LISTED, 0, 0, 0, 0, 0
 next_ O_LISTED
 none_
 call_ net_take, 5000
 mov rbx, rax
 same dword [rbx + ORDER.kind], O_CHECK
 same dword [rbx + ORDER.a], 7
 same dword [rbx + ORDER.b], 3
 ; One for now beats a plan for later, which stays.
 call_ net_send, O_SCAN, 0, 0, 0, 0, 80
 call_ net_send, O_SCAN, 0, 0, 0, 0, 0
 next_ O_SCAN
 none_
 call_ net_take, 5000
 same dword [rax + ORDER.kind], O_SCAN
 none_
 leave_
endproc
proc t_list
 begin
 mov dword [list], 6
 put_ 0, "far", 20, 1, 0, "", 7
 put_ 1, "twice", 40, 0, 0, "", 1
 put_ 2, "", 99, 0, 0, "", 1
 put_ 3, "twice", 60, 1, 2, "twice 2", 6
 put_ 4, "żółw", 10, 1, 3, "home", 7
 put_ 5, "near", 90, 0, 0, "", 1
 call_ net_sift, &list
 same dword [net_fresh_n], 4
 lea rdi, [net_fresh]
 named 0, rdi, "żółw"
 same dword [rdi + WIFI.connected], 1
 same dword [rdi + WIFI.known], 1
 same dword [rdi + WIFI.lock], L_WPA2
 text_is rdi + WIFI.profile, "home"
 named 1, rdi, "twice"
 same dword [rdi + WIFI_size + WIFI.signal], 60
 same dword [rdi + WIFI_size + WIFI.secure], 1
 same dword [rdi + WIFI_size + WIFI.known], 1
 same dword [rdi + WIFI_size + WIFI.connected], 0
 same dword [rdi + WIFI_size + WIFI.lock], L_OTHER
 text_is rdi + WIFI_size + WIFI.profile, "twice 2"
 named 2, rdi, "near"
 same dword [rdi + 2 * WIFI_size + WIFI.secure], 0
 named 3, rdi, "far"
 leave_
endproc
proc t_settle
 begin
 lea rdi, [net_desk + NET.wifis]
 seen_ 0, "a", 90, 1
 seen_ 1, "b", 60, 0
 seen_ 2, "c", 50, 0
 seen_ 3, "gone", 40, 0
 mov dword [net_desk + NET.wifis_n], 4
 lea rdi, [net_fresh]
 seen_ 0, "c", 95, 1
 seen_ 1, "new", 80, 0
 seen_ 2, "b", 20, 0
 seen_ 3, "a", 10, 0
 mov dword [net_fresh_n], 4
 mov dword [net_kept], 1
 call net_settle
 same dword [net_desk + NET.wifis_n], 4
 lea rdi, [net_desk + NET.wifis]
 named 0, rdi, "c"
 named 1, rdi, "a"
 named 2, rdi, "b"
 named 3, rdi, "new"
 same dword [rdi + 2 * WIFI_size + WIFI.signal], 20
 mov dword [net_kept], 0
 call net_settle
 named 0, rdi, "c"
 named 1, rdi, "new"
 named 3, rdi, "a"
 leave_
endproc
%macro denies 3
 call_ net_denied, %1, %2
 same eax, %3
%endmacro
%macro locks 3
 call_ net_lock, %1, %2
 same eax, %3
%endmacro
proc t_reasons
 begin
 denies 0x48015, 0, 1
 denies 0x48015, 1, 1
 denies 0x48004, 1, 1
 denies 0x48004, 0, 0
 denies 0, 1, 0
 denies 0x38002, 1, 0
 locks 1, 7, L_WPA2
 locks 1, 9, L_WPA3
 locks 1, 6, L_OTHER
 locks 0, 1, L_OPEN
 locks 1, 1, L_OTHER
 locks 0, 10, L_OWE
 leave_
endproc
%macro hears 2
 mov dword [news + 4], %1
 call_ net_on_wlan, &news, 0
 next_ %2
%endmacro
proc t_hears
 begin
 hears 7, O_LISTED
 hears 26, O_LISTED
 hears 21, O_LISTED
 hears 13, O_REFRESH
 mov dword [news + 4], 9
 call_ net_on_wlan, &news, 0
 none_
 hears 10, O_LISTED
 mov dword [news + 24], 572
 lea rax, [joined]
 mov [news + 32], rax
 mov dword [joined + 516], 4
 mov dword [joined + 520], 'home'
 mov dword [joined + 560], 0x48015
 hears 10, O_JOINED
 same dword [rbx + ORDER.a], 0x48015
 text_is rbx + ORDER.ssid, "home"
 leave_
endproc
proc t_devices
 begin
 lea rdi, [devices]
 lw rdx, "b"
 call_ net_put, rdi, rdx, 128
 lw rdx, "A"
 call_ net_put, &rdi + DEVICE_size, rdx, 128
 lw rdx, "z"
 call_ net_put, &rdi + DEVICE_size * 2, rdx, 128
 mov dword [rdi + DEVICE_size * 2 + DEVICE.connected], 1
 call_ net_sort, rdi, 3, DEVICE_size, &paired_before
 text_is rdi, "z"
 text_is rdi + DEVICE_size, "A"
 text_is rdi + DEVICE_size * 2, "b"
 leave_
endproc
; A collection of one text, the way Windows goes through it
proc t_text
 local %$o
 local %$has
 begin
 call_ query, &text_connected, &IID_IIterable_String
 mov rsi, rax
 test rax, rax
 setne al
 movzx eax, al
 good
 com rsi, 48, &%$o
 call_ own, [%$o]
 call_ query, rax, &IID_IIterator_String
 mov rsi, rax
 mov dword [%$has], 0
 com rsi, 56, &%$has
 same dword [%$has], 1
 com rsi, 48, &%$o
 same eax, 0
 call_ from_hs, [%$o]
 mov r15, rax
 text_is r15, "System.Devices.Aep.IsConnected"
 com rsi, 64, &%$has
 same byte [%$has], 0
 com rsi, 48, &%$o
 same eax, 0x8000000B
 com rsi, 72, 4, &%$o, &%$has
 same dword [%$has], 0
 leave_
endproc
; What the panel does with a password
proc t_password
 local %$w, WIFI_size
 begin
 lw rdx, "Harbour"
 call_ net_put, &%$w + WIFI.ssid, rdx, SSID
 call wifi_open
 next_ O_SCAN
 call_ wifi_act, A_OWN + 2, &%$w
 same eax, LAY
 mov r12, [field_on]
 test r12, r12
 setne al
 movzx eax, al
 good
 same dword [r12 + FIELD.secret], 1
 ; Too short: nobody is asked.
 lw rdx, "seven77"
 call_ field_set, r12, rdx
 call_ wifi_act, A_ENTERED, r12
 same eax, PAINT
 none_
 same [field_on], r12
 lw rdx, "long enough"
 call_ field_set, r12, rdx
 call_ wifi_act, A_OWN + 3, 0
 same eax, LAY
 next_ O_CONNECT
 text_is rbx + ORDER.ssid, "Harbour"
 text_is rbx + ORDER.key, "long enough"
 same dword [rbx + ORDER.b], 1
 same qword [field_on], 0
 ; Not a letter is left.
 lea rdi, [r12 + FIELD.text]
 mov ecx, 256
 xor eax, eax
 cmp eax, eax
 repe scasw
 sete al
 movzx eax, al
 good
 same dword [r12 + FIELD.n], 0
 ; It was wrong: asked again, once.
 lw rdx, "Harbour"
 call_ net_put, &net_desk + NET.failed, rdx, SSID
 mov dword [net_desk + NET.denied], 1
 call_ net_publish, 1
 call net_look
 same [field_on], r12
 call net_forget
 call_ net_publish, 1
 call net_look
 same qword [field_on], 0
 ; A network that is known, or open, is joined without asking.
 call_ wifi_act, A_OWN + 1, &%$w
 next_ O_CONNECT
 same dword [rbx + ORDER.b], 0
 call_ net_ask, &%$w + WIFI.ssid
 call wifi_close
 same qword [field_on], 0
 leave_
endproc
; What there is on this computer. Only numbers, and nothing is changed.
%macro shows 2
 mov edx, %2
 lw rcx, %1
 call say_n
%endmacro
proc look
 begin
 call net_radios
 call_ net_is_on, 1, 7
 shows "wifi (7: not told) ", eax
 call_ net_is_on, 3, 7
 shows "bluetooth ", eax
 call net_status
 shows "online ", [net_desk + NET.online]
 shows "wireless ", [net_desk + NET.wireless]
 shows "bars ", [net_desk + NET.bars]
 call_ wlen, &net_desk + NET.name
 test eax, eax
 setne al
 movzx eax, al
 shows "has a name ", eax
 extern wlen
 call net_paired
 shows "paired ", [net_desk + NET.devices_n]
 xor esi, esi
 xor edi, edi
 xor ecx, ecx
 lea rbx, [net_desk + NET.devices]
.device:
 cmp ecx, [net_desk + NET.devices_n]
 jae .devices
 add esi, [rbx + DEVICE.connected]
 mov eax, [rbx + DEVICE.battery]
 not eax
 shr eax, 31
 add edi, eax
 add rbx, DEVICE_size
 inc ecx
 jmp .device
.devices:
 shows "connected ", esi
 shows "with a battery ", edi
 lw rcx, "Windows.Devices.Bluetooth.BluetoothDevice"
 call_ paired_ask, rcx, &IID_IBluetoothDeviceStatics2
 shows "answered ", eax
 call net_wlan
 shows "adapter ", eax
 test eax, eax
 jz .worker
 call net_read
 shows "why no list ", eax
 shows "networks ", [net_fresh_n]
 call net_shut
.worker:
 ; The thread itself: what it says first, and that it says it only once
 mov dword [net_seq], 0
 inv CloseHandle, [net_bell]
 mov qword [net_bell], 0
 call net_begin
 mov esi, 200
.wait:
 inv Sleep, 100
 cmp dword [net_seq], 0
 jne .said
 dec esi
 jnz .wait
.said:
 shows "worker said ", [net_seq]
 shows "wifi ", [net_wifi]
 shows "bluetooth ", [net_bluetooth]
 call net_refresh
 call net_refresh
 inv Sleep, 3000
 shows "worker said ", [net_seq]
 leave_
endproc
proc start
 begin
 call base_init
 inv RoInitialize, 1
 inv CreateEventW, 0, 0, 0, 0
 mov [net_bell], rax
 call t_profile
 call t_orders
 call t_list
 call t_settle
 call t_reasons
 call t_hears
 call t_devices
 call t_text
 call t_password
 mov edx, [all]
 lw rcx, "tests "
 call say_n
 mov edx, [bad]
 lw rcx, "wrong "
 call say_n
 inv GetCommandLineW
 lw rdx, "--look"
 call_ has, rax
 test eax, eax
 jz .end
 ; As the program begins
 call_ net_zero, &net_desk, NET_size
 call look
.end:
 inv ExitProcess, dword [bad]
 leave_
endproc
