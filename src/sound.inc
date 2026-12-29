; What is known about the sound of this computer, and how it lies in memory.
%ifndef SOUND_INC
%define SOUND_INC
MOST_OUTPUTS equ 16
MOST_SESSIONS equ 32

; An output. Texts here are never given back and there is one of each, so the same address means the same text.
struc OUTPUT
.id: resq 1
.name: resq 1
.phones: resq 1             ; 1 for something worn on the head
endstruc
; The volume of one program
struc SESSION
.exe: resq 1                ; its path; an empty text for the sounds of the system
.rec: resq 1                ; for its name and picture; filled in by the panel
.volume: resd 1
.muted: resd 1
.playing: resd 1
.pad: resd 1
endstruc
struc HEARD
.volume: resd 1
.muted: resd 1
.outputs_n: resd 1
.sessions_n: resd 1
.output: resq 1             ; the id of the one in use, 0 for none
.outputs: resb OUTPUT_size * MOST_OUTPUTS
.sessions: resb SESSION_size * MOST_SESSIONS
endstruc

%ifndef SOUND_OWN
extern heard, sound_until, sound_watch, sound_choose, sound_app_set, sound_app_mute
%endif
%endif
