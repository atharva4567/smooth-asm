; What the thread of the keyboard hook posts to `input_w`. The number of the message, then what is in wParam.
%ifndef KEYS_INC
%define KEYS_INC
M_WIN equ 0x8010            ; the Windows key was pressed alone: Start opens, or what is open closes
M_CLIPS equ 0x8011          ; Win+V: the clipboard panel, or closes it
M_VOLUME equ 0x8012         ; hundredths, signed, for `sound_step`
M_MUTE equ 0x8013           ; for `sound_mute`
; These three go to `switcher_message`.
M_SWITCH equ 0x8014         ; Alt+Tab; 1 for backwards
M_SWITCH_KEY equ 0x8015     ; a key pressed while the switcher is open and Alt is held: its virtual key
M_SWITCH_DONE equ 0x8016    ; Alt was let go

; What `switcher_message` answers besides NOTHING, PAINT, LAY and SHUT: it has just begun. Open the panel in 90
; milliseconds if `switching` is still set then, so that a quick press switches without showing anything.
BEGUN equ 4

; What the hook may answer, for `keys_step`
ON_WIN equ 1
ON_TAB equ 2
ON_VOLUME equ 4
ON_CLIPS equ 8
ON_SWITCHING equ 16
; What is held down as far as Windows knows, before this event
H_WIN equ 1
H_ALT equ 2
H_SHIFT equ 4
H_CTRL equ 8
H_THIS equ 16               ; the key this is about: it repeats
; Its answer
K_KEEP equ 1                ; Windows does not hear of it
K_MASK equ 2                ; slip in a key that means nothing, so that letting go of Win or Alt does not open anything

struc THUMB                 ; a live picture that is wanted
.hwnd: resq 1
.r: resd 4
endstruc
%endif
