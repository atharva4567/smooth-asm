; What is known about the network, and the orders its thread takes.
%ifndef NET_INC
%define NET_INC
MOST_NETS equ 48
MOST_DEVICES equ 32
SSID equ 34                 ; letters a name of a network needs at most, with the zero

; A Wi-Fi network
struc WIFI
.ssid: resw SSID
.profile: resw 256          ; what Windows calls it; not always the name of the network
.signal: resd 1             ; 0 to 100
.secure: resd 1
.known: resd 1
.connected: resd 1
.lock: resd 1
.pad: resd 1
endstruc
; How a network is locked, which is what a new profile for it has to say
L_OPEN equ 0
L_OWE equ 1                 ; open, but nobody else can listen
L_WPA equ 2
L_WPA2 equ 3
L_WPA3 equ 4
L_OTHER equ 5               ; a password alone is not enough here; Windows has to ask

; A paired Bluetooth device
struc DEVICE
.name: resw 128
.connected: resd 1
.battery: resd 1            ; percent, or -1
endstruc

struc NET
.online: resd 1
.wireless: resd 1
.bars: resd 1               ; 0 to 4
.wifi: resd 1               ; -1 no such radio, 0 off, 1 on
.bluetooth: resd 1
.blocked: resd 1            ; Windows wants the location permission before it lists networks
.denied: resd 1             ; it was the password
.switched: resd 1           ; how many times a radio was switched because somebody asked for it
.wifis_n: resd 1
.devices_n: resd 1
.failed: resw SSID          ; the network that could not be joined last time, or empty
.joining: resw SSID         ; the one that is being joined, or empty
.name: resw 128             ; of the connection; the network's name on Wi-Fi
.wifis: resb WIFI_size * MOST_NETS
.devices: resb DEVICE_size * MOST_DEVICES
endstruc

; An order
struc ORDER
.next: resq 1               ; has to be the first
.due: resq 1                ; when, in milliseconds since the computer started
.kind: resd 1
.a: resd 1
.b: resd 1
.pad: resd 1
.ssid: resw SSID
.key: resw 256              ; a password
endstruc
O_REFRESH equ 0
O_LISTED equ 1              ; read the list again: there may be something new in it
O_SCAN equ 2                ; look around for networks
O_DEVICES equ 3             ; look at the paired devices; a: 1 when it is asked for again and again
O_WIFI equ 4                ; a: on or off
O_BLUETOOTH equ 5
O_CONNECT equ 6             ; ssid; b: 1 with a password
O_CHECK equ 7               ; see whether joining has worked; a: which attempt, b: how many looks are left
O_JOINED equ 8              ; Windows is through with joining ssid; a: 0 when it worked, or the reason
O_DISCONNECT equ 9

PATIENCE equ 10000          ; radios and devices may take their time; nobody waits longer than this for them

%ifndef NET_OWN
extern net_wifi, net_bluetooth, net_name, net_bt_name, net_desk, net_out, net_seq, net_gate, net_looks_wifi, net_looks_bluetooth
extern net_send, net_order, net_put, net_zero, net_copy, net_find, net_sort, net_unbox, net_publish, net_same_guid
%endif
%endif
