; What the parts of the home panel and the pill share.
%ifndef HOME_INC
%define HOME_INC
MOST_KEPT equ 1000           ; to-dos, and events of one's own
MOST_AGENDA equ 100

struc TODO
.text: resq 1
.done: resd 1
.day: resd 1
endstruc
struc OWN
.title: resq 1
.start: resq 1              ; a moment, see date.asm
endstruc
; An event of a calendar
struc EVENT
.title: resq 1
.place: resq 1              ; may be empty
.start: resq 1
.end: resq 1
.whole: resq 1              ; 1 for whole days
endstruc
; One line of the agenda
struc ENTRY
.start: resq 1
.end: resq 1
.title: resq 1
.place: resq 1              ; or 0
.own: resq 1                ; number of the user's own event, or -1
endstruc
struc TIMER
.total: resd 1              ; seconds
.focus: resd 1
.paused: resd 1
.pad: resd 1
.ends: resq 1               ; on the clock of `now`, a double
.left: resq 1               ; seconds left when it was paused, a double
endstruc
; What is playing. Position, at and playing are the window's to change; the thread remembers what it has told in `was_`.
struc TRACK
.app: resq 1
.title: resq 1
.artist: resq 1
.cover: resq 1              ; COVER, or 0
.position: resq 1           ; seconds at the moment `at`, a double like the next two
.duration: resq 1
.at: resq 1                 ; on the clock of `now`
.was_position: resq 1
.was_at: resq 1
.playing: resd 1
.was_playing: resd 1
.can_next: resd 1
.can_prev: resd 1
.can_seek: resd 1
.sources: resd 1            ; how many apps offer something to play
endstruc
struc COVER
.pic: resq 1
.state: resq 1              ; 0: no colour in it, 1: as it was found, 2: ready to be used
.colour: resd 4
endstruc

; Acts of the home panel and of the pill, which `home_act` does
H_TAB equ A_OWN + 1
H_TIMER equ A_OWN + 2       ; seconds
H_FOCUS equ A_OWN + 3
H_PAUSE equ A_OWN + 4
H_STOP equ A_OWN + 5
H_TODO equ A_OWN + 6
H_TODO_DELETE equ A_OWN + 7
H_DAY equ A_OWN + 8         ; day
H_MONTH equ A_OWN + 9
H_EVENT_DELETE equ A_OWN + 10
H_MEDIA equ A_OWN + 11      ; one of the numbers below
H_SEEK equ A_OWN + 12       ; a slider
H_CODE equ A_OWN + 13
; What notes_act is told about a notification; data: its act data
N_OPEN equ A_OWN + 0x200
N_DISMISS equ A_OWN + 0x201

M_TOGGLE equ 1
M_NEXT equ 2
M_PREV equ 3
M_SEEK equ 4
M_OTHER equ 5
%endif
