; What the two files of the settings share.
%ifndef SETTINGS_INC
%define SETTINGS_INC

; One line of a page. What the fields mean depends on the kind; texts may be 0 for none.
struc ROW
.kind: resq 1
.title: resq 1
.sub: resq 1
.key: resq 1                ; the name of the setting
.data: resq 1
.def: resq 1                ; what holds while it was never set
endstruc
END_ equ 0
SECTION_ equ 1              ; title
NOTE equ 2                  ; title: broken into lines
PLAIN equ 3                 ; title, sub
TOGGLE equ 4                ; title, sub, key, -, 0 or 1
PICK equ 5                  ; title, sub, key, choices (label and value in turns, 0 at the end), number of the one that holds at first
FIELD_ equ 6                ; title, sub, what it says while empty (0: the first name of the user), FIELD
PRESS equ 7                 ; title, sub, label of the button, act, its data
CAP equ 8                   ; title, -, keys to press
ISLAND equ 9                ; title, sub, name of the island
LIST equ 10                 ; one line for each part of a list: procedure that names it, sub, key, label of the button, procedure for the sub or 0
ASK equ 11                  ; a procedure that adds lines itself
EITHER equ 12               ; a procedure that says which ROW it is → rax, 0 for none

; An address; a text in quotes is put aside and gives its own.
%macro at_ 1
%ifstr %1
[section .rdata]
align 2
%%t: dw __utf16__(%1), 0
__?SECT?__
 dq %%t
%else
 dq %1
%endif
%endmacro
%macro row_ 2-6 0, 0, 0, 0
 dq %1
 at_ %2
 at_ %3
 at_ %4
 at_ %5
 at_ %6
%endmacro

; The acts. The ones with room after them are followed by the number of a ROW or an account.
S_PAGE equ A_OWN            ; number of the page
S_FLIP equ A_OWN + 1        ; ROW of a switch
S_ISLAND equ A_OWN + 2      ; name of an island
S_TINT equ A_OWN + 3
S_ACCENT equ A_OWN + 4      ; `#rrggbb`, or nothing in it
S_TOWN equ A_OWN + 5        ; number of a town that was found
S_NO_TOWN equ A_OWN + 6
S_AUTOSTART equ A_OWN + 7
S_CLAUDE equ A_OWN + 8
S_FOLDER equ A_OWN + 9
S_QUIT equ A_OWN + 10
S_KEYS equ A_OWN + 11       ; the Windows key and Alt+Tab
S_STEP equ A_OWN + 12       ; page of the welcome
S_PICK equ A_OWN + 0x400    ; + ROW; number of the choice
S_DROP equ A_OWN + 0x500    ; + ROW; number of the part
S_SEAT equ A_OWN + 0x600    ; + account; 0 on the bar, 1 in the panel, 2 hidden

; What the feeds know about an account with limits, all of them texts
struc ACCOUNT
.id: resq 1
.name: resq 1
.maker: resq 1
.used: resq 1               ; `42% left`
endstruc
; A town that was found, all of them texts
struc TOWN
.name: resq 1
.area: resq 1
.lat: resq 1
.lon: resq 1
endstruc
%endif
