; What the program knows, and how it lies in memory.
%ifndef MODEL_INC
%define MODEL_INC

; Something with a picture: an app, a file.
struc REC
.id: resq 1                 ; what Windows knows it by, or a path
.name: resq 1
.pic: resq 1                ; see `picture`
.state: resq 1              ; 0 nothing asked for, 1 on its way or none there, 2 there
.target: resq 1             ; the program behind it
endstruc

PICTURE equ 16               ; where the pixels of a picture begin
MOST_WINS equ 16
; A button of the bar
struc TASK
.rec: resq 1
.pinned: resd 1
.n: resd 1                  ; windows
.win: resq MOST_WINS        ; the one used last first
endstruc

; Something found by search
struc HIT
.title: resq 1
.sub: resq 1
.kind: resq 1
.rec: resq 1                ; for its picture, or 0
.glyph: resd 1
.act: resd 1
.data: resq 1
.score: resq 1
endstruc

; An open window
struc WIN
.hwnd: resq 1
.rec: resq 1                ; whose it is
.title: resw 128
endstruc
MOST_OPEN equ 128

; Something that can be clicked, in the numbers of its view
struc SPOT
.r: resd 4
.act: resd 1
.glow: resd 1               ; the corners of the light under the pointer; below nought for none
.data: resq 1
.label: resq 1
.tip: resq 1                ; a text shown when the pointer rests on it, or 0
.altdata: resq 1
.alt: resd 1                ; the act of a right click, or 0
.role: resd 1               ; for those who cannot see it: 0 button, or one of the numbers below
.value: resd 1              ; of a slider, or 1 for on
.pad: resd 1
endstruc
ROLE_TOGGLE equ 1
ROLE_SLIDER equ 2
ROLE_RADIO equ 3
ROLE_FIELD equ 4
struc VIEW
.items: resq 1
.n: resd 1
.room: resd 1
endstruc

; What a click does; `data` in brackets
A_NONE equ 0
A_START equ 1
A_LAUNCH equ 2              ; REC
A_OPEN equ 3                ; a path or an address
A_TASK equ 4                ; TASK
A_LOCK equ 5
A_POWER equ 6
A_HIT equ 7                 ; number of the hit
A_FIELD equ 8
A_COPY equ 9                ; a text
A_SLEEP equ 10
A_RESTART equ 11
A_SHUT equ 12
A_BACK equ 13
A_SIGN_OUT equ 14
A_WINDOW equ 15              ; HWND
A_PANEL equ 16               ; PANEL; opens it, or closes it when it is open
A_MENU equ 17                ; a procedure that fills a menu
A_FOCUS equ 18               ; FIELD
A_CLOSE equ 19               ; closes the panel
; From here on every panel has its own numbers; the core hands them to its procedure for acts.
A_OWN equ 0x100
; One that is dragged: the procedure gets where the pointer is, 0 to 1, in xmm2. Add it to a number.
A_SLIDE equ 0x8000
; What the core tells a panel about its fields; data: FIELD
A_TYPED equ 0x90
A_ENTERED equ 0x91
A_KEY equ 0x92                ; a key nobody else wanted (arrows, Enter, Delete); data: its number
A_LET_GO equ 0x93             ; a slider has been let go; data: that of its spot

; The islands
I_DISK equ 0
I_MEMORY equ 1
I_CPU equ 2
I_STATUS equ 3
I_PILL equ 4
I_APPS equ 5
I_NETWORK equ 6
I_AI equ 7
I_GITHUB equ 8
I_SCREEN equ 9
I_WALL equ 10
ISLANDS equ 11

%ifndef MODEL_OWN
extern apps, apps_n, tasks, tasks_n, tasks_room, pins, pins_n, recent, recent_n, hits, hits_n, chosen, typed, typed_n, caret_at
extern user, greeting_name, power_open, demo_on, active_win, code_text
extern s_cpu, s_mem, s_mem_used, s_mem_total, s_free, s_total, s_volume, s_muted, s_net, s_bars, s_online, s_battery, s_plugged, s_minutes, s_day, s_weekday, s_hour, s_cpu_log, s_weather
%endif

; stops_ / stop_ at, colour[, opacity]: colours of a gradient, see `p_light`
%macro stops_ 0
extern grad, grad_n, g_stop
 mov dword [grad_n], 0
%endmacro
%macro stop_ 2-3
%ifnidni %2, rcx
 lea rcx, [%2]
%endif
%if %0 == 3
 lfx xmm1, %3
%else
 movss xmm1, [rcx + 12]
%endif
 lfx xmm0, %1
 call g_stop
%endmacro

DOWN_ equ 0
ACROSS equ 0x200
RIGHT_ equ 0x100
LEFT equ 0
CENTER equ 0x10000
RIGHT equ 0x20000

; text_ text, rectangle, size in hundredths, weight | side, colour
%macro text_ 5
extern p_text
 call_ p_text, %1, %2, %3, %4, %5
%endmacro
; fill_ rectangle, corners, colour
%macro fill_ 3
extern p_fill
 lfx xmm1, %2
 call_ p_fill, %1, _, %3
%endmacro
%endif
