; What the window, the bar on it and the panels share. Everything seen is a page: a painted layer with
; a light under the pointer below it, on one of the glasses.
%ifndef LIVE_INC
%define LIVE_INC
P_START equ ISLANDS
P_BODY equ ISLANDS + 1      ; the part of Start that scrolls
P_PANEL equ ISLANDS + 2
P_PBODY equ ISLANDS + 3     ; the part of a panel that scrolls
P_MENU equ ISLANDS + 4
P_TIP equ ISLANDS + 5
PAGES equ ISLANDS + 6
G_START equ ISLANDS
G_PANEL equ ISLANDS + 1
G_MENU equ ISLANDS + 2
G_TIP equ ISLANDS + 3
GLASSES equ ISLANDS + 4
; Where they are
%define START_G glasses + G_START * GLASS_size
%define PANEL_G glasses + G_PANEL * GLASS_size
%define MENU_G glasses + G_MENU * GLASS_size
%define TIP_G glasses + G_TIP * GLASS_size
%define PAGE_(n) pages + (n) * PAGE_size

struc PAGE
.view: resb VIEW_size
.ink: resb LAYER_size
.glow: resb LAYER_size
.r: resd 4                  ; where it is on the overlay, in units of the interface
.host: resq 1
.draw: resq 1
endstruc

T_CLOCK equ 1
T_CARET equ 2
T_HIDE equ 3
T_WINDOWS equ 4
T_PICTURES equ 5
T_PANEL equ 6               ; a panel has finished going away
T_MENU equ 7
T_TIP equ 8                 ; the pointer has rested long enough
T_UNTIP equ 9
T_THUMBS equ 10              ; the panel has come to rest
T_COVER equ 14               ; hides the taskbar once more
T_LOOK equ 12                ; is the bar in the way?
T_THEME equ 13               ; Windows has changed its colours
T_ROW equ 15                 ; dragged apps have come to rest
T_SWITCH equ 11             ; Alt+Tab is still held

; page_ register, number: PAGE. Changes rax.
%macro page_ 2
 movsxd %1, %2
 imul %1, %1, PAGE_size
 lea rax, [pages]
 add %1, rax
%endmacro
%ifndef LIVE_OWN
extern pages, glasses, k, sw, sh, mouse_x, mouse_y, hot_page, hot_spot, start_on, page_new, page_paint, bar_root, pill_root, in_pixels, clickable, hover, bar_lay, root, start_close, act, isle_show, cold
%endif
%endif
