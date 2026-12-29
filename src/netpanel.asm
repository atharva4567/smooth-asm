; The panels that the status island grows into for the network: Wi-Fi and Bluetooth.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "net.inc"
extern p_area, p_icon, spot, spot_last, wsame, wcopy, wint, net_wifi_power, net_bluetooth_power, panel_quick

W_SWITCH equ A_OWN
W_JOIN equ A_OWN + 1        ; WIFI
W_ASK equ A_OWN + 2         ; WIFI: writes its password first
W_CONNECT equ A_OWN + 3     ; with the password that was written
W_LEAVE equ A_OWN + 4

panel_ wifi, TP_NET, I_STATUS, 28.0, body
panel_ bluetooth, TP_NET, I_STATUS, 28.0, body

section .data
align 8
password: dd 0, 0, 1, 0     ; a FIELD whose letters nobody sees
 times 256 dw 0

section .bss
alignb 8
seen: resb NET_size         ; the window's own copy of `net_out`. What is clicked points into it.
seen_seq: resd 1
wifi_shown: resd 1
asked: resw SSID            ; the network whose password is being written, or empty
leave_label: resw SSID + 16

section .rdata
align 2
bars_: dw 0xEB5E, 0xE872, 0xE873, 0xE874, 0xE701
nothing_said: dw 0

section .text
; --- what the panels share ---

; The news since the last time, into `seen`
proc net_look
 begin
 mov eax, [net_seq]
 cmp eax, [seen_seq]
 je .out
 inv AcquireSRWLockShared, &net_gate
 mov esi, [seen + NET.denied]
 call_ net_copy, &seen, &net_out
 mov eax, [net_seq]
 mov [seen_seq], eax
 inv ReleaseSRWLockShared, &net_gate
 ; The password was wrong: ask again right away.
 test esi, esi
 jnz .out
 cmp dword [seen + NET.denied], 0
 je .out
 cmp dword [wifi_shown], 0
 je .out
 cmp word [asked], 0
 jne .out
 cmp word [seen + NET.failed], 0
 je .out
 call_ net_ask, &seen + NET.failed
.out:
 leave_
endproc
; Asks for the password of network rcx.
proc net_ask
 begin
 mov rbx, rcx
 call net_forget
 call_ net_put, &asked, rbx, SSID
 lea rax, [password]
 mov [field_on], rax
 leave_
endproc
; Nothing stays of a password that was written, and nobody is asked for one.
proc net_forget
 begin
 call_ net_zero, &password + FIELD.text, 512
 mov dword [password + FIELD.n], 0
 mov dword [password + FIELD.caret], 0
 mov word [asked], 0
 lea rax, [password]
 cmp [field_on], rax
 jne .out
 mov qword [field_on], 0
.out:
 leave_
endproc
; Says at once that network rcx is being joined; rdx: password or 0.
proc net_go
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov word [seen + NET.failed], 0
 mov dword [seen + NET.denied], 0
 xor r8d, r8d
 test rsi, rsi
 setnz r8b
 call_ net_send, O_CONNECT, 0, _, rbx, rsi, 0
 call_ net_put, &seen + NET.joining, rbx, SSID
 leave_
endproc

; rcx: place for width and height, xmm1: height of the screen
net_size:
 mov dword [rcx], __float32__(384.0)
 mfop xmm1, sub, 24.0
 mfop xmm1, min, 440.0
 movss [rcx + 4], xmm1
 ret
wifi_size equ net_size
bluetooth_size equ net_size

; The line on top: rectangle rcx, title rdx, r8d: -1 without a switch, else whether it is on, r9d: what the switch does
proc net_head
 local %$h, 16
 local %$b, 16
 local %$m, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov edi, r8d
 mov r12d, r9d
 cut top, rbx, 36.0, %$h
 cut top, rbx, 12.0, _
 cut left, %$h, 34.0, %$b
 middle %$b, 32.0, 32.0, %$m
 lw rax, "Back"
 call_ ui_icon_button, &%$m, 0xE72B, A_PANEL, &panel_quick, rax
 cut left, %$h, 8.0, _
 test edi, edi
 js .title
 cut right, %$h, 46.0, %$b
 call_ ui_toggle, &%$b, rdi, r12, 0, rsi
.title:
 text_ rsi, &%$h, 1500, 600, &c_text
 leave_
endproc
; Two lines in rectangle rcx: rdx with weight r8d, below it r9 in colour [fifth]
proc net_lines
 local %$r, 16
 begin
 mov rbx, rcx
 mov rsi, rdx
 mov edi, r8d
 mov r12, r9
 copy_ %$r, rbx
 mf [%$r + 4], [rbx + 4], add, 4.0
 ff [%$r + 12], 20.0
 text_ rsi, &%$r, 1300, rdi, &c_text
 mf [%$r + 4], [rbx + 4], add, 22.0
 ff [%$r + 12], 16.0
 text_ r12, &%$r, 1150, 400, [rbp + 48]
 leave_
endproc

; --- Wi-Fi ---

proc wifi_open
 begin
 call net_look
 call net_forget
 mov dword [wifi_shown], 1
 mov dword [net_looks_wifi], 1
 call_ net_order, O_SCAN
 leave_
endproc
proc wifi_close
 begin
 mov dword [wifi_shown], 0
 mov dword [net_looks_wifi], 0
 call net_forget
 leave_
endproc
proc wifi_draw
 local %$a, 16
 local %$b, 16
 begin
 call net_look
 inset_ p_area, 16.0, 16.0, %$a
 lw rdx, "Wi-Fi"
 call_ net_head, &%$a, rdx, dword [net_wifi], W_SWITCH
 cut bottom, %$a, 36.0, %$b
 lw rdx, "Network settings"
 lw r9, "ms-settings:network-wifi"
 call_ ui_press, &%$b, rdx, A_OPEN, r9, 0, 0
 cut bottom, %$a, 10.0, _
 mov dword [body_h], 0
 cmp dword [net_wifi], 1
 jne .off
 cmp dword [seen + NET.blocked], 0
 jne .blocked
 mov esi, [seen + NET.wifis_n]
 test esi, esi
 jz .looking
 copy_ body_r, %$a
 cvtsi2ss xmm0, esi
 mfop xmm0, mul, 48.0
 cmp word [asked], 0
 je .high
 mfop xmm0, add, 46.0
.high:
 movss [body_h], xmm0
 jmp .out
.off:
 lw r8, "Wi-Fi is off"
 call_ ui_empty, &%$a, 0xEB5E, r8, &nothing_said
 jmp .out
.looking:
 lw r8, "Looking for networks…"
 call_ ui_empty, &%$a, 0xE701, r8, &nothing_said
 jmp .out
.blocked:
 copy_ %$b, %$a
 mf [%$b + 12], [%$a + 12], sub, 40.0
 lw r8, "Windows hides the network list"
 lw r9, "Allow location access for desktop apps"
 call_ ui_empty, &%$b, 0xE707, r8, r9
 mf [%$b], [%$a + 8], mul, 0.5, add, [%$a], sub, 90.0
 mf [%$b + 4], [%$a + 4], add, [%$a + 12], sub, 110.0
 ff [%$b + 8], 180.0
 ff [%$b + 12], 34.0
 lw rdx, "Open settings"
 lw r9, "ms-settings:privacy-location"
 call_ ui_press, &%$b, rdx, A_OPEN, r9, 0, 0
.out:
 leave_
endproc
; The networks
proc wifi_body
 local %$a, 16
 local %$place, 16
 local %$r, 16
 local %$b, 16
 local %$c, 16
 local %$joining
 local %$failed
 local %$left
 begin
 copy_ %$a, p_area
 lea rbx, [seen + NET.wifis]
 mov eax, [seen + NET.wifis_n]
 mov [%$left], eax
.next:
 cmp dword [%$left], 0
 je .out
 cut top, %$a, 48.0, %$c
 inset_ %$c, 0.0, 2.0, %$place
 call_ wsame, &rbx + WIFI.ssid, &seen + NET.joining
 mov [%$joining], eax
 call_ wsame, &rbx + WIFI.ssid, &seen + NET.failed
 mov [%$failed], eax
 ; A click on the network in use does nothing, so nobody goes offline by accident.
 mov eax, [rbx + WIFI.connected]
 or eax, [%$joining]
 jnz .row
 mov r12d, W_JOIN
 mov r13, rbx
 cmp dword [rbx + WIFI.secure], 0
 je .spot
 cmp dword [rbx + WIFI.known], 0
 je .ask
 cmp dword [%$failed], 0
 je .spot
 cmp dword [seen + NET.denied], 0
 je .spot
.ask:
 mov r12d, W_ASK
 cmp dword [rbx + WIFI.lock], L_OTHER
 jne .spot
 mov r12d, A_OPEN
 lw r13, "ms-availablenetworks:"
.spot:
 mov dword [%$b], __float32__(12.0)
 call_ spot, &%$place, r12, r13, &rbx + WIFI.ssid, dword [%$b]
 last_ role, ROLE_RADIO
.row:
 inset_ %$place, 12.0, 0.0, %$r
 ; One to four bars
 mov eax, [rbx + WIFI.signal]
 xor edx, edx
 mov ecx, 25
 div ecx
 mov ecx, 1
 cmp eax, ecx
 cmovb eax, ecx
 mov ecx, 4
 cmp eax, ecx
 cmova eax, ecx
 lea rcx, [bars_]
 movzx esi, word [rcx + rax * 2]
 lea rdi, [c_text]
 lea rax, [c_accent]
 cmp dword [rbx + WIFI.connected], 0
 cmovne rdi, rax
 cut left, %$r, 20.0, %$b
 call_ p_icon, rsi, &%$b, 1600, rdi
 cut left, %$r, 12.0, _
 cmp dword [rbx + WIFI.connected], 0
 je .away
 cut right, %$r, 96.0, %$b
 middle %$b, 96.0, 30.0, %$c
 lw rdx, "Disconnect"
 call_ ui_press, &%$c, rdx, W_LEAVE, 0, 0, 0
 call_ wcopy, &leave_label, &rbx + WIFI.ssid
 lw rdx, ": Disconnect"
 call_ wcopy, rax
 lea rcx, [leave_label]
 call spot_last
 mov [rax + SPOT.label], rcx
 cut right, %$r, 8.0, _
 lw r9, "Connected"
 mov r8d, 600
 lea rax, [c_dim]
 jmp .lines
.away:
 cmp dword [rbx + WIFI.secure], 0
 je .open
 cut right, %$r, 18.0, %$b
 call_ p_icon, 0xE72E, &%$b, 1100, &c_faint
.open:
 lw r9, "Connecting…"
 mov r8d, 600
 lea rax, [c_accent]
 cmp dword [%$joining], 0
 jne .lines
 cmp dword [%$failed], 0
 je .alone
 lw r9, "Wrong password"
 lw rcx, "Could not connect"
 cmp dword [seen + NET.denied], 0
 cmove r9, rcx
 mov r8d, 400
 lea rax, [c_warn]
.lines:
 call_ net_lines, &%$r, &rbx + WIFI.ssid, r8, r9, rax
 jmp .password
.alone:
 text_ &rbx + WIFI.ssid, &%$r, 1300, 400, &c_text
.password:
 cmp word [asked], 0
 je .done
 call_ wsame, &rbx + WIFI.ssid, &asked
 test eax, eax
 jz .done
 cut top, %$a, 46.0, %$c
 inset_ %$c, 0.0, 4.0, %$r
 cut right, %$r, 90.0, %$b
 lw rdx, "Connect"
 call_ ui_press, &%$b, rdx, W_CONNECT, 0, 1, 0
 cut right, %$r, 8.0, _
 lw r8, "Password"
 call_ ui_input, &%$r, &password, r8, 0xE8D7, 1300
.done:
 add rbx, WIFI_size
 dec dword [%$left]
 jmp .next
.out:
 leave_
endproc
; ecx: act, rdx: data
proc wifi_act
 local %$ssid, SSID * 2
 begin
 mov rbx, rdx
 mov eax, PAINT
 cmp ecx, A_TYPED
 je .out
 cmp ecx, A_ENTERED
 je .connect
 cmp ecx, W_CONNECT
 je .connect
 cmp ecx, W_JOIN
 je .join
 cmp ecx, W_ASK
 je .ask
 cmp ecx, W_LEAVE
 je .leave
 cmp ecx, W_SWITCH
 je .switch
 xor eax, eax
 jmp .out
.switch:
 xor ecx, ecx
 cmp dword [net_wifi], 1
 setne cl
 call net_wifi_power
 mov eax, LAY
 jmp .out
.leave:
 call_ net_order, O_DISCONNECT
 xor eax, eax
 jmp .out
.ask:
 call_ net_ask, &rbx + WIFI.ssid
 mov eax, LAY
 jmp .out
.join:
 call net_forget
 call_ net_go, &rbx + WIFI.ssid, 0
 mov eax, LAY
 jmp .out
.connect:
 xor eax, eax
 cmp word [asked], 0
 je .out
 cmp dword [password + FIELD.n], 8
 jae .long
 ; No network has a shorter one, so there is no need to try.
 call_ net_put, &seen + NET.failed, &asked, SSID
 mov dword [seen + NET.denied], 1
 mov eax, PAINT
 jmp .out
.long:
 call_ net_go, &asked, &password + FIELD.text
 call net_forget
 mov eax, LAY
.out:
 leave_
endproc

; --- Bluetooth ---

proc bluetooth_open
 begin
 call net_look
 mov dword [net_looks_bluetooth], 1
 call_ net_order, O_DEVICES
 leave_
endproc
proc bluetooth_close
 begin
 mov dword [net_looks_bluetooth], 0
 leave_
endproc
proc bluetooth_draw
 local %$a, 16
 local %$b, 16
 begin
 call net_look
 inset_ p_area, 16.0, 16.0, %$a
 lw rdx, "Bluetooth"
 call_ net_head, &%$a, rdx, dword [net_bluetooth], W_SWITCH
 cut bottom, %$a, 36.0, %$b
 lw rdx, "Devices"
 lw r9, "ms-settings:bluetooth"
 call_ ui_press, &%$b, rdx, A_OPEN, r9, 0, 0xE710
 cut bottom, %$a, 10.0, _
 mov dword [body_h], 0
 lea r9, [nothing_said]
 cmp dword [net_bluetooth], 0
 jl .none
 je .off
 mov esi, [seen + NET.devices_n]
 test esi, esi
 jz .nobody
 copy_ body_r, %$a
 cvtsi2ss xmm0, esi
 mfop xmm0, mul, 48.0
 movss [body_h], xmm0
 jmp .out
.none:
 lw r8, "No Bluetooth adapter"
 lw r9, "Windows does not see one"
 jmp .empty
.off:
 lw r8, "Bluetooth is off"
 jmp .empty
.nobody:
 lw r8, "No paired devices"
.empty:
 call_ ui_empty, &%$a, 0xE702, r8, r9
.out:
 leave_
endproc
; The devices
proc bluetooth_body
 local %$a, 16
 local %$r, 16
 local %$b, 16
 local %$c, 16
 local %$t, 16
 begin
 copy_ %$a, p_area
 lea rbx, [seen + NET.devices]
 mov esi, [seen + NET.devices_n]
.next:
 test esi, esi
 jz .out
 cut top, %$a, 48.0, %$c
 inset_ %$c, 12.0, 2.0, %$r
 cut left, %$r, 20.0, %$b
 lea rdi, [c_dim]
 lea rax, [c_accent]
 cmp dword [rbx + DEVICE.connected], 0
 cmovne rdi, rax
 call_ p_icon, 0xE702, &%$b, 1500, rdi
 cut left, %$r, 12.0, _
 cmp dword [rbx + DEVICE.battery], 0
 jl .lines
 mov edx, [rbx + DEVICE.battery]
 call_ wint, &%$t
 mov dword [rax], '%'
 cut right, %$r, 44.0, %$b
 text_ &%$t, &%$b, 1250, 600 | RIGHT, &c_dim
.lines:
 lw r9, "Paired"
 lw rax, "Connected"
 cmp dword [rbx + DEVICE.connected], 0
 cmovne r9, rax
 call_ net_lines, &%$r, &rbx + DEVICE.name, 600, r9, &c_dim
 add rbx, DEVICE_size
 dec esi
 jmp .next
.out:
 leave_
endproc
; ecx: act
proc bluetooth_act
 begin
 xor eax, eax
 cmp ecx, W_SWITCH
 jne .out
 xor ecx, ecx
 cmp dword [net_bluetooth], 1
 setne cl
 call net_bluetooth_power
 mov eax, LAY
.out:
 leave_
endproc

; --- for pictures ---

; The made-up day: three networks, two devices. Nothing is asked of Windows.
proc net_demo
 begin
 lea rbx, [net_desk]
 mov eax, 1
 mov [rbx + NET.online], eax
 mov [rbx + NET.wireless], eax
 mov [rbx + NET.wifi], eax
 mov [rbx + NET.bluetooth], eax
 mov dword [rbx + NET.bars], 3
 mov dword [rbx + NET.wifis_n], 3
 mov dword [rbx + NET.devices_n], 2
 lw rdx, "Lighthouse"
 call_ net_put, &rbx + NET.name, rdx, 128
 lw rdx, "Harbour Guest"
 call_ net_put, &rbx + NET.failed, rdx, SSID
 lea rsi, [rbx + NET.wifis]
 lw rdx, "Lighthouse"
 call_ net_put, &rsi + WIFI.ssid, rdx, SSID
 mov dword [rsi + WIFI.signal], 90
 mov dword [rsi + WIFI.secure], 1
 mov dword [rsi + WIFI.known], 1
 mov dword [rsi + WIFI.connected], 1
 add rsi, WIFI_size
 lw rdx, "Harbour Guest"
 call_ net_put, &rsi + WIFI.ssid, rdx, SSID
 mov dword [rsi + WIFI.signal], 70
 add rsi, WIFI_size
 lw rdx, "Library"
 call_ net_put, &rsi + WIFI.ssid, rdx, SSID
 mov dword [rsi + WIFI.signal], 40
 mov dword [rsi + WIFI.secure], 1
 mov dword [rsi + WIFI.lock], L_WPA2
 lea rsi, [rbx + NET.devices]
 lw rdx, "Headphones"
 call_ net_put, &rsi + DEVICE.name, rdx, 128
 mov dword [rsi + DEVICE.connected], 1
 mov dword [rsi + DEVICE.battery], 80
 add rsi, DEVICE_size
 lw rdx, "Keyboard"
 call_ net_put, &rsi + DEVICE.name, rdx, 128
 mov dword [rsi + DEVICE.battery], -1
 call_ net_publish, 1
 lw rdx, "Library"
 call_ net_put, &asked, rdx, SSID
 leave_
endproc
