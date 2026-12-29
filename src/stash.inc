; What was copied and what other apps have said: how it lies in memory, and the acts that belong to it.
%ifndef STASH_INC
%define STASH_INC

; A picture that comes when somebody wants to see it. See photo.asm.
struc PHOTO
.path: resq 1
.pic: resq 1                ; see `picture`
.state: resd 1              ; 0 nobody asked, 1 on its way, 2 there, 3 there is none
.how: resd 1                ; the longer side in pixels, or one of the two below
.tell: resd 1               ; who wants to know, TP_ bits
.pad: resd 1
endstruc
P_SMALL equ 0               ; the small picture the shell has of a file
P_ICON equ -1               ; its icon
P_LARGE equ 720

K_TEXT equ 0
K_FILES equ 1
K_IMAGE equ 2               ; a PNG in the folder of the stash
K_CODE equ 3                ; a code from a message
MOST_ICONS equ 12           ; files of one item that are shown with their icons

; Something that was copied. Once it is in the list only `at`, `pinned`, `shot` and the pictures change.
struc ITEM
.id: resq 1
.at: resq 1                 ; seconds since 1970, UTC
.kind: resd 1
.pinned: resd 1
.text: resq 1               ; the text, the code, the path; paths of files with a zero after each and one more at the end
.len: resq 1                ; letters in it, without the zero at the end
.from: resq 1               ; who sent the code; never 0
.bytes: resq 1              ; of a picture
.w: resd 1
.h: resd 1
.shot: resd 1               ; taken of the screen, and not copied from somewhere
.rgb: resd 1                ; the colour the text names, or -1
.title: resq 1              ; what it is called
.about: resq 1              ; a few words more, or an empty text
.link: resq 1               ; the address, when the text is nothing else; or 0
.files: resd 1              ; how many
.pad: resd 1
.small: resb PHOTO_size     ; the picture that stands for it; without a path there is none
.big: resb PHOTO_size
.icons: resb PHOTO_size * MOST_ICONS
endstruc

; A list that threads read without waiting: a new one takes its place when something changes.
struc LIST
.n: resq 1
.at: resq 1                 ; from here on, addresses
endstruc

; Parts of the list
S_ALL equ 0
S_PICTURES equ 1
S_TEXTS equ 2
S_FILES equ 3

; Something an app has said. The first five are what the pill shows.
struc NOTE
.rec: resq 1                ; the app, or 0
.app: resq 1
.title: resq 1
.body: resq 1
.data: resq 1               ; for NOTE_OPEN: its number, 0 for words of our own
.aumid: resq 1
.at: resq 1                 ; seconds since 1970, UTC
.line: resq 1               ; what it says, without breaks
.label: resq 1              ; all of it, for those who cannot see
.round: resd 1              ; whether the face is a circle
.pad: resd 1
.face: resb PHOTO_size      ; whoever wrote
.icon: resb PHOTO_size      ; the app, when it is none of the list
endstruc

; Acts of things kept; data: the number of the item. The core and Home hand them to `stash_act`.
STASH_COPY equ 0x100 + 0x100
STASH_PIN equ 0x100 + 0x101
STASH_DELETE equ 0x100 + 0x102
STASH_CLEAR equ 0x100 + 0x103
STASH_PASTE equ 0x100 + 0x104
STASH_REVEAL equ 0x100 + 0x105
STASH_EDIT equ 0x100 + 0x106
STASH_OPEN equ 0x100 + 0x107
; Acts of notifications; data: the number of the notification
NOTE_OPEN equ 0x100 + 0x200
NOTE_DROP equ 0x100 + 0x201
NOTES_CLEAR equ 0x100 + 0x202

; Text that is broken into lines, for the fourth argument of `text_`
WRAP equ 32 << 16
%endif
