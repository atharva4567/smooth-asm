; What a click in quick settings does; `data` in brackets
%ifndef QUICK_INC
%define QUICK_INC
Q_WIFI equ A_OWN + 0        ; whether it is to be on
Q_BLUETOOTH equ A_OWN + 1   ; the same
Q_MUTE equ A_OWN + 2
Q_LIGHT equ A_OWN + 3       ; a slider; the screen
Q_VOLUME equ A_OWN + 4      ; a slider
Q_QUIET equ A_OWN + 5
Q_FOCUS equ A_OWN + 6
Q_THEME equ A_OWN + 7
Q_PICK equ A_OWN + 8
Q_TRAY equ A_OWN + 9        ; the number of the icon, see tray.asm
Q_TRAY_MENU equ A_OWN + 10  ; the same
Q_MODE equ A_OWN + 11       ; its number
Q_PLAN equ A_OWN + 12       ; the same
Q_END equ A_OWN + 13        ; the process
%endif
