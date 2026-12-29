; What is playing, from whichever app plays it. A thread listens to the media sessions of Windows and puts a new TRACK in place
; when anything about it has changed; the window reads it and sends commands.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "home.inc"
extern alloc, free_, scratch, own, query, keep, release, now, wlen, wcopy, wkeep, wsame, pool_mark, pool_drain
extern hsl, vivid, m_pow, cfg_get, photo_decode

; Methods of lists
LIST_AT equ 48
LIST_SIZE equ 56
PATIENCE equ 30000           ; an app that does not answer for so long is not going to
FOREVER equ 0x7FFFFFFF
LARGEST equ 400              ; pixels of a cover
; What the thread is told to look at again, bits
T_SESSIONS equ 1             ; sessions came or went
T_CHANGED equ 2
T_SONG equ 4                 ; title or cover changed
QUEUE equ 16
MOST_OLD equ 64
KEPT_OLD equ 6

section .bss
alignb 8
global track
track: resq 1               ; TRACK, or 0
lock_: resq 1
retired: resq MOST_OLD * 2  ; what is no longer shown: address, 1 for a cover
retired_n: resq 1
commands: resq QUEUE * 2    ; what, and a position in 100 ns
put_at: resd 1              ; both only grow
got_at: resd 1
todo: resd 1
quiet: resd 1               ; 1: the thread is not there
bell: resq 1
; what follows belongs to the thread
manager: resq 1
watched: resq 1             ; the session that is followed
token_song: resq 1
token_playback: resq 1
token_time: resq 1
picked: resq 1              ; the app the user has chosen, or 0
song_title: resq 1
song_artist: resq 1
song_cover: resq 1
sources: resq 1
alignb 16
share: resd 36              ; how much of each hue there is
reds: resd 36
greens: resd 36
blues: resd 36

section .text

; --- for the window ---

; What is playing → rax: TRACK, or 0. Throws away what nobody can be looking at any more: only this thread may, as pictures
; have a part that belongs to the painter.
proc media_track
 begin
.old:
 inv AcquireSRWLockExclusive, &lock_
 xor ebx, ebx
 cmp qword [retired_n], KEPT_OLD
 jbe .free
 mov rbx, [retired]
 mov r12, [retired + 8]
 dec qword [retired_n]
 lea rdi, [retired]
 lea rsi, [retired + 16]
 mov rcx, [retired_n]
 shl ecx, 1
 rep movsq
.free:
 inv ReleaseSRWLockExclusive, &lock_
 test rbx, rbx
 jz .out
 test r12, r12
 jz .block
 mov rsi, [rbx + COVER.pic]
 mov rcx, [rsi + 8]
 call release
 call_ free_, rsi
.block:
 call_ free_, rbx
 jmp .old
.out:
 mov rax, [track]
 leave_
endproc
; Where TRACK rcx is now → xmm0: seconds, a double
proc media_position
 begin
 mov rbx, rcx
 movsd xmm0, [rbx + TRACK.position]
 cmp dword [rbx + TRACK.playing], 0
 je .end
 call now
 subsd xmm0, [rbx + TRACK.at]
 xorpd xmm1, xmm1
 maxsd xmm0, xmm1
 addsd xmm0, [rbx + TRACK.position]
.end:
 xorpd xmm1, xmm1
 ucomisd xmm1, [rbx + TRACK.duration]
 jae .out
 minsd xmm0, [rbx + TRACK.duration]
.out:
 leave_
endproc
; The colour of the cover, if that is wanted and there is one, or else the accent → rax
proc media_colour
 begin
 lea rsi, [c_accent]
 mov rbx, [track]
 test rbx, rbx
 jz .out
 mov rbx, [rbx + TRACK.cover]
 test rbx, rbx
 jz .out
 cmp qword [rbx + COVER.state], 0
 je .out
 lw rcx, "look.album_colour"
 call_ day_flag, _, 1
 test eax, eax
 jz .out
 cmp qword [rbx + COVER.state], 2
 je .ready
 call_ vivid, &rbx + COVER.colour
 movups xmm0, [rax]
 movups [rbx + COVER.colour], xmm0
 mov qword [rbx + COVER.state], 2
.ready:
 lea rsi, [rbx + COVER.colour]
.out:
 mov rax, rsi
 leave_
endproc
; Is setting rcx on? edx: when it was never set → eax
proc day_flag
 begin
 mov ebx, edx
 call cfg_get
 test rax, rax
 jz .out
 movzx eax, word [rax]
 xor ebx, ebx
 cmp eax, '0'
 je .out
 cmp eax, 'f'
 je .out
 inc ebx
.out:
 mov eax, ebx
 leave_
endproc
; Tells the thread to do ecx (M_ numbers), rdx: a position in 100 ns
proc media_send
 begin
 cmp dword [quiet], 0
 jne .out
 cmp qword [bell], 0
 je .out
 mov eax, [put_at]
 mov r8d, eax
 sub r8d, [got_at]
 cmp r8d, QUEUE
 jae .out
 and eax, QUEUE - 1
 shl eax, 4
 lea r8, [commands]
 mov [r8 + rax], rcx
 mov [r8 + rax + 8], rdx
 inc dword [put_at]
 inv SetEvent, [bell]
.out:
 leave_
endproc
; The user wants ecx (M_ numbers).
proc media_do
 begin
 mov esi, ecx
 cmp esi, M_TOGGLE
 jne .send
 ; Do not wait for the player to answer.
 mov rbx, [track]
 test rbx, rbx
 jz .out
 call_ media_position, rbx
 movsd [rbx + TRACK.position], xmm0
 call now
 movsd [rbx + TRACK.at], xmm0
 xor dword [rbx + TRACK.playing], 1
.send:
 call_ media_send, rsi, 0
 call_ changed, TP_MEDIA | TP_BAR
.out:
 leave_
endproc
; The finger is at xmm2 of the song, 0 to 1. Only the picture moves.
proc media_slide
 begin
 mov rbx, [track]
 test rbx, rbx
 jz .out
 cvtss2sd xmm0, xmm2
 mulsd xmm0, [rbx + TRACK.duration]
 movsd [rbx + TRACK.position], xmm0
 call now
 movsd [rbx + TRACK.at], xmm0
.out:
 leave_
endproc
; It has let go: now the song moves, once.
proc media_let_go
 begin
 mov rbx, [track]
 test rbx, rbx
 jz .out
 movsd xmm0, [rbx + TRACK.position]
 ld_ xmm1, 10000000.0
 mulsd xmm0, xmm1
 cvttsd2si rdx, xmm0
 call_ media_send, M_SEEK
.out:
 leave_
endproc

; --- what goes from the thread to the window ---

; Remembers that rcx is no longer shown; edx: 1 for a cover. With the lock held.
retire:
 test rcx, rcx
 jz .out
 mov rax, [retired_n]
 cmp rax, MOST_OLD
 jae .out                   ; the window has not looked for a long time; rather lose a little memory
 inc qword [retired_n]
 shl eax, 4
 lea r8, [retired]
 mov [r8 + rax], rcx
 mov [r8 + rax + 8], rdx
.out:
 ret
; TRACK rcx, or 0, takes the place of what was shown.
proc publish
 begin
 mov rbx, rcx
 inv AcquireSRWLockExclusive, &lock_
 xchg [track], rbx
 xor edx, edx
 mov rcx, rbx
 call retire
 inv ReleaseSRWLockExclusive, &lock_
 call_ changed, TP_MEDIA | TP_BAR
 leave_
endproc
; Cover rcx is no longer that of the song.
proc drop_cover
 begin
 mov rbx, rcx
 inv AcquireSRWLockExclusive, &lock_
 mov edx, 1
 mov rcx, rbx
 call retire
 inv ReleaseSRWLockExclusive, &lock_
 leave_
endproc

; --- events ---

; An object Windows calls when something happens: its methods, its interface, what to look at again. There is one for each
; kind, and they are never freed.
%macro listener_ 3
align 8
%1: dq listener, IID_TypedEventHandler_GlobalSystemMediaTransportControlsSession%2, %3
%endmacro
section .data
listener_ on_current, Manager_CurrentSessionChangedEventArgs, T_SESSIONS
listener_ on_sessions, Manager_SessionsChangedEventArgs, T_SESSIONS
listener_ on_song, _MediaPropertiesChangedEventArgs, T_SONG
listener_ on_playback, _PlaybackInfoChangedEventArgs, T_CHANGED
listener_ on_time, _TimelinePropertiesChangedEventArgs, T_CHANGED
section .rdata
align 8
listener: dq l_query, l_count, l_count, l_invoke
i_unknown: dd 0
 dw 0, 0
 db 0xC0, 0, 0, 0, 0, 0, 0, 0x46
i_agile: dd 0x94ea2b94
 dw 0xe9cc, 0x49e0
 db 0xc0, 0xff, 0xee, 0x64, 0xca, 0x8f, 0x5b, 0x90
section .text
l_query:
 mov rax, [rdx]
 mov r9, [rdx + 8]
%macro is_ 1
 cmp rax, [%1]
 jne %%no
 cmp r9, [%1 + 8]
 je .yes
%%no:
%endmacro
 is_ i_unknown
 is_ i_agile
 mov r10, [rcx + 8]
 is_ r10
 mov qword [r8], 0
 mov eax, 0x80004002
 ret
.yes:
 mov [r8], rcx
 xor eax, eax
 ret
l_count:
 mov eax, 1
 ret
proc l_invoke
 begin
 mov eax, [rcx + 16]
 lock or [todo], eax
 inv SetEvent, [bell]
 xor eax, eax
 leave_
endproc

; Follows session rcx.
proc follow
 begin
 call keep
 mov rbx, rax
 mov [watched], rax
 com rbx, IGlobalSystemMediaTransportControlsSession.media_properties_changed, &on_song, &token_song
 com rbx, IGlobalSystemMediaTransportControlsSession.playback_info_changed, &on_playback, &token_playback
 com rbx, IGlobalSystemMediaTransportControlsSession.timeline_properties_changed, &on_time, &token_time
 leave_
endproc
proc unfollow
 begin
 mov rbx, [watched]
 test rbx, rbx
 jz .out
 com rbx, IGlobalSystemMediaTransportControlsSession.remove_media_properties_changed, [token_song]
 com rbx, IGlobalSystemMediaTransportControlsSession.remove_playback_info_changed, [token_playback]
 com rbx, IGlobalSystemMediaTransportControlsSession.remove_timeline_properties_changed, [token_time]
 call_ release, rbx
 mov qword [watched], 0
.out:
 leave_
endproc

; --- pictures ---

; The colour of picture rcx that stands out → at rdx, eax: 0 when there is none. Every pixel counts for its hue as much as it
; is colourful; the hue with the most wins, and what is next to it helps a little.
proc media_accent
 local %$c, 16
 local %$q, 16
 local %$k
 local %$out
 local %$n
 begin
 mov [%$out], rdx
 lea rdi, [share]
 xor eax, eax
 mov r8, rcx
 mov ecx, 36 * 4
 rep stosd
 mov dword [%$n], 0
 mov esi, [r8]
 imul esi, [r8 + 4]
 lea rbx, [r8 + PICTURE]
.pixel:
 dec esi
 js .counted
 mov eax, [rbx]
 add rbx, 4
 cmp eax, 129 << 24
 jb .pixel
 inc dword [%$n]
 movd xmm0, eax
 pxor xmm1, xmm1
 punpcklbw xmm0, xmm1
 punpcklwd xmm0, xmm1
 pshufd xmm0, xmm0, 0xC6
 cvtdq2ps xmm0, xmm0
 lf xmm1, 255.0
 shufps xmm1, xmm1, 0
 divps xmm0, xmm1
 movups [%$c], xmm0
 call_ hsl, &%$c, &%$q
 mf xmm0, [%$q + 8], mul, 2.0, sub, 1.0
 pslld xmm0, 1
 psrld xmm0, 1
 lf xmm1, 1.0
 subss xmm1, xmm0
 mfop xmm1, max, 0.0
 cvtss2sd xmm0, xmm1
 ld_ xmm1, 0.7
 call m_pow
 cvtsd2ss xmm0, xmm0
 mulss xmm0, [%$q + 4]
 lf xmm1, 0.06
 comiss xmm0, xmm1
 jb .pixel
 movss [%$k], xmm0
 mf xmm0, [%$q], div, 10.0
 cvttss2si eax, xmm0
 cmp eax, 36
 jb .hue
 xor eax, eax
.hue:
 lea rdi, [share]
 lea rdi, [rdi + rax * 4]
 movss xmm3, [%$k]
 mf [rdi], [rdi], add, xmm3
%assign i 0
%rep 3
 mf xmm0, [%$c + i * 4], mul, xmm3
 addss xmm0, [rdi + 144 + i * 144]
 movss [rdi + 144 + i * 144], xmm0
%assign i i + 1
%endrep
 jmp .pixel
.counted:
 lea rdi, [share]
 xor ebx, ebx               ; the best hue
 lf xmm4, -1.0
 xor esi, esi
.each:
 mov eax, esi
 inc eax
 cmp eax, 36
 jb .right
 xor eax, eax
.right:
 mov ecx, esi
 dec ecx
 jns .left
 mov ecx, 35
.left:
 movss xmm0, [rdi + rax * 4]
 addss xmm0, [rdi + rcx * 4]
 mfop xmm0, mul, 0.6
 addss xmm0, [rdi + rsi * 4]
 comiss xmm0, xmm4
 jb .on
 movaps xmm4, xmm0
 mov ebx, esi
.on:
 inc esi
 cmp esi, 36
 jb .each
 lea rdi, [rdi + rbx * 4]
 movss xmm3, [rdi]
 xorps xmm0, xmm0
 comiss xmm3, xmm0
 jbe .none
 cvtsi2ss xmm0, dword [%$n]
 mfop xmm0, mul, 0.004
 comiss xmm3, xmm0
 jb .none
 mov rsi, [%$out]
%assign i 0
%rep 3
 movss xmm0, [rdi + 144 + i * 144]
 divss xmm0, xmm3
 movss [rsi + i * 4], xmm0
%assign i i + 1
%endrep
 mov dword [rsi + 12], __float32__(1.0)
 mov eax, 1
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; Picture rcx as a cover, its colour worked out → rax: COVER
proc cover_of
 begin
 mov rsi, rcx
 call_ alloc, COVER_size
 mov rbx, rax
 mov [rbx + COVER.pic], rsi
 call_ media_accent, rsi, &rbx + COVER.colour
 mov [rbx + COVER.state], rax
 mov rax, rbx
 leave_
endproc
; The picture behind stream reference rcx → rax, or 0
proc thumbnail
 local %$o
 local %$bytes
 local %$reader
 begin
 mov qword [%$o], 0
 com rcx, IRandomAccessStreamReference.open_read_async, &%$o
 failed .none
 call_ own, [%$o]
 call_ ro_result, rax, PATIENCE
 call_ query, rax, &IID_IRandomAccessStream
 test rax, rax
 jz .none
 mov rbx, rax
 com rbx, IRandomAccessStream.size, &%$bytes
 failed .none
 mov rax, [%$bytes]
 dec rax
 cmp rax, 20000000
 jae .none
 com rbx, IRandomAccessStream.get_input_stream_at, 0, &%$o
 failed .none
 call_ own, [%$o]
 mov rsi, rax
 lw rcx, "Windows.Storage.Streams.DataReader"
 call_ ro_statics, _, &IID_IDataReaderFactory
 test rax, rax
 jz .none
 com rax, IDataReaderFactory.create_data_reader, rsi, &%$reader
 failed .none
 call_ own, [%$reader]
 mov rbx, rax
 com rbx, IDataReader.load_async, dword [%$bytes], &%$o
 failed .none
 call_ own, [%$o]
 call_ ro_wait, rax, PATIENCE
 test eax, eax
 jz .none
 mov rcx, [%$bytes]
 call scratch
 mov rsi, rax
 com rbx, IDataReader.read_bytes, dword [%$bytes], rsi
 failed .none
 call_ photo_decode, rsi, dword [%$bytes], LARGEST
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc

; --- the thread ---

; A text a method of object rcx (slot edx) gives → rax, until the end of the turn; empty when it fails
proc text_of
 local %$h
 begin
 mov qword [%$h], 0
 mov r8, rdx
 mov rax, [rcx]
 lea rdx, [%$h]
 call [rax + r8]
 call_ from_hs, [%$h]
 leave_
endproc
; A yes or no from method edx of object rcx → eax
proc flag_of
 local %$b
 begin
 mov dword [%$b], 0
 mov r8, rdx
 mov rax, [rcx]
 lea rdx, [%$b]
 call [rax + r8]
 movzx eax, byte [%$b]
 leave_
endproc
; Title, artist and cover of the session that is followed. The cover stays the same one when nothing changed, so that nothing
; is painted again for it.
proc learn
 local %$o
 begin
 mov rbx, [watched]
 com rbx, IGlobalSystemMediaTransportControlsSession.try_get_media_properties_async, &%$o
 failed .out
 call_ own, [%$o]
 call_ ro_result, rax, PATIENCE
 call_ query, rax, &IID_IGlobalSystemMediaTransportControlsSessionMediaProperties
 test rax, rax
 jz .out
 mov rbx, rax
 xor r12d, r12d             ; the picture
 mov qword [%$o], 0
 com rbx, IGlobalSystemMediaTransportControlsSessionMediaProperties.thumbnail, &%$o
 failed .words
 cmp qword [%$o], 0
 je .words
 call_ own, [%$o]
 call_ thumbnail, rax
 mov r12, rax
.words:
 call_ text_of, rbx, IGlobalSystemMediaTransportControlsSessionMediaProperties.title
 mov rsi, rax
 call_ text_of, rbx, IGlobalSystemMediaTransportControlsSessionMediaProperties.artist
 mov rdi, rax
 mov rcx, [song_title]
 test rcx, rcx
 jz .new
 call_ wsame, _, rsi
 test eax, eax
 jz .new
 call_ wsame, [song_artist], rdi
 test eax, eax
 jz .new
 ; The same words; and the picture?
 mov rax, [song_cover]
 mov rcx, rax
 or rcx, r12
 jz .out
 test rax, rax
 jz .new
 test r12, r12
 jz .new
 mov rax, [rax + COVER.pic]
 mov rcx, [rax]
 cmp rcx, [r12]
 jne .new
 mov ecx, [rax]
 imul ecx, [rax + 4]
 push rsi
 push rdi
 lea rsi, [rax + PICTURE]
 lea rdi, [r12 + PICTURE]
 repe cmpsd
 pop rdi
 pop rsi
 jne .new
 call_ free_, r12
 jmp .out
.new:
 call_ free_, [song_title]
 call_ free_, [song_artist]
 call_ wkeep, rsi
 mov [song_title], rax
 call_ wkeep, rdi
 mov [song_artist], rax
 call_ drop_cover, [song_cover]
 xor eax, eax
 test r12, r12
 jz .cover
 call_ cover_of, r12
.cover:
 mov [song_cover], rax
.out:
 leave_
endproc
proc forget_song
 begin
 call_ free_, [song_title]
 call_ free_, [song_artist]
 mov qword [song_title], 0
 mov qword [song_artist], 0
 call_ drop_cover, [song_cover]
 mov qword [song_cover], 0
 leave_
endproc
; How the session that is followed is doing → rax: a new TRACK, or 0
proc read_track
 local %$info
 local %$keys
 local %$time
 local %$status
 local %$starts
 local %$ends
 local %$position
 local %$stamp
 local %$now
 begin
 mov rbx, [watched]
 test rbx, rbx
 jz .none
 mov rcx, [song_title]
 test rcx, rcx
 jz .none
 cmp word [rcx], 0
 je .none
 com rbx, IGlobalSystemMediaTransportControlsSession.get_playback_info, &%$info
 failed .none
 call_ own, [%$info]
 com [%$info], IGlobalSystemMediaTransportControlsSessionPlaybackInfo.controls, &%$keys
 failed .none
 call_ own, [%$keys]
 com [%$info], IGlobalSystemMediaTransportControlsSessionPlaybackInfo.playback_status, &%$status
 failed .none
 com rbx, IGlobalSystemMediaTransportControlsSession.get_timeline_properties, &%$time
 failed .none
 call_ own, [%$time]
 com [%$time], IGlobalSystemMediaTransportControlsSessionTimelineProperties.start_time, &%$starts
 failed .none
 com [%$time], IGlobalSystemMediaTransportControlsSessionTimelineProperties.end_time, &%$ends
 failed .none
 com [%$time], IGlobalSystemMediaTransportControlsSessionTimelineProperties.position, &%$position
 failed .none
 com [%$time], IGlobalSystemMediaTransportControlsSessionTimelineProperties.last_updated_time, &%$stamp
 failed .none
 call_ text_of, rbx, IGlobalSystemMediaTransportControlsSession.source_app_user_model_id
 mov r12, rax
 ; One block with its texts behind it
 call_ wlen, r12
 lea rsi, [rax + 3]
 call_ wlen, [song_title]
 add rsi, rax
 call_ wlen, [song_artist]
 add rsi, rax
 lea ecx, [rsi * 2 + TRACK_size]
 call alloc
 mov rbx, rax
 lea rcx, [rbx + TRACK_size]
 mov [rbx + TRACK.app], rcx
 call_ wcopy, _, r12
 lea rcx, [rax + 2]
 mov [rbx + TRACK.title], rcx
 call_ wcopy, _, [song_title]
 lea rcx, [rax + 2]
 mov [rbx + TRACK.artist], rcx
 call_ wcopy, _, [song_artist]
 mov rax, [song_cover]
 mov [rbx + TRACK.cover], rax
 mov eax, [sources]
 mov [rbx + TRACK.sources], eax
 xor eax, eax
 cmp dword [%$status], GlobalSystemMediaTransportControlsSessionPlaybackStatus_Playing
 sete al
 mov [rbx + TRACK.playing], eax
 mov [rbx + TRACK.was_playing], eax
 ld_ xmm2, 10000000.0
 xorpd xmm3, xmm3
 mov rax, [%$ends]
 sub rax, [%$starts]
 cvtsi2sd xmm0, rax
 divsd xmm0, xmm2
 maxsd xmm0, xmm3
 movsd [rbx + TRACK.duration], xmm0
 ; The position is as old as its moment says; some players never say when that was.
 xor esi, esi
 cmp dword [rbx + TRACK.playing], 0
 je .aged
 mov rax, 126444736000000000     ; 2001
 cmp [%$stamp], rax
 jb .aged
 inv GetSystemTimeAsFileTime, &%$now
 mov rsi, [%$now]
 sub rsi, [%$stamp]
 xor eax, eax
 test rsi, rsi
 cmovs rsi, rax
 mov rax, 6 * 3600 * 10000000
 cmp rsi, rax
 cmova rsi, rax
.aged:
 add rsi, [%$position]
 cvtsi2sd xmm0, rsi
 ld_ xmm2, 10000000.0
 xorpd xmm3, xmm3
 divsd xmm0, xmm2
 maxsd xmm0, xmm3
 movsd [rbx + TRACK.position], xmm0
 movsd [rbx + TRACK.was_position], xmm0
 call now
 movsd [rbx + TRACK.at], xmm0
 movsd [rbx + TRACK.was_at], xmm0
 call_ flag_of, [%$keys], IGlobalSystemMediaTransportControlsSessionPlaybackControls.is_next_enabled
 mov [rbx + TRACK.can_next], eax
 call_ flag_of, [%$keys], IGlobalSystemMediaTransportControlsSessionPlaybackControls.is_previous_enabled
 mov [rbx + TRACK.can_prev], eax
 xorpd xmm0, xmm0
 ucomisd xmm0, [rbx + TRACK.duration]
 jae .done
 call_ flag_of, [%$keys], IGlobalSystemMediaTransportControlsSessionPlaybackControls.is_playback_position_enabled
 mov [rbx + TRACK.can_seek], eax
.done:
 mov rax, rbx
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; eax: 1 when nobody would see a difference between TRACK rcx, which is shown, and rdx, which is new. Either may be 0.
proc same_track
 begin
 mov rbx, rcx
 mov rsi, rdx
 cmp rbx, rsi
 je .yes
 test rbx, rbx
 jz .no
 test rsi, rsi
 jz .no
 mov rax, [rbx + TRACK.cover]
 cmp rax, [rsi + TRACK.cover]
 jne .no
 mov rax, [rbx + TRACK.duration]
 cmp rax, [rsi + TRACK.duration]
 jne .no
 mov eax, [rbx + TRACK.was_playing]
 cmp eax, [rsi + TRACK.playing]
 jne .no
 mov rax, [rbx + TRACK.can_next]        ; two at once
 cmp rax, [rsi + TRACK.can_next]
 jne .no
 mov rax, [rbx + TRACK.can_seek]        ; and how many sources
 cmp rax, [rsi + TRACK.can_seek]
 jne .no
%assign i 0
%rep 3
 call_ wsame, [rbx + TRACK.app + i], [rsi + TRACK.app + i]
 test eax, eax
 jz .no
%assign i i + 8
%endrep
 movsd xmm0, [rbx + TRACK.was_position]
 cmp dword [rbx + TRACK.was_playing], 0
 je .still
 addsd xmm0, [rsi + TRACK.at]
 subsd xmm0, [rbx + TRACK.was_at]
.still:
 xorpd xmm1, xmm1
 ucomisd xmm1, [rsi + TRACK.duration]
 jae .endless
 minsd xmm0, [rsi + TRACK.duration]
.endless:
 subsd xmm0, [rsi + TRACK.position]
 mulsd xmm0, xmm0
 ld_ xmm1, 2.25             ; a second and a half, either way
 ucomisd xmm0, xmm1
 jae .no
.yes:
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Which app session rcx belongs to → rax
session_app:
 mov edx, IGlobalSystemMediaTransportControlsSession.source_app_user_model_id
 jmp text_of
; The session the user has picked, or the one Windows thinks matters → rax: of the pool, or 0. rcx: the list of all, edx: how many
proc choose
 local %$s
 begin
 mov rbx, rcx
 mov edi, edx
 cmp qword [picked], 0
 je .current
 xor esi, esi
.next:
 cmp esi, edi
 jae .current
 call_ session_at, rbx, rsi
 mov r12, rax
 inc esi
 test rax, rax
 jz .next
 call_ session_app, rax
 call_ wsame, rax, [picked]
 test eax, eax
 jz .next
 mov rax, r12
 jmp .out
.current:
 mov qword [%$s], 0
 com [manager], IGlobalSystemMediaTransportControlsSessionManager.get_current_session, &%$s
 failed .none
 mov rax, [%$s]
 test rax, rax
 jz .out
 call_ own, rax
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; Session edx of list rcx → rax: of the pool, or 0
proc session_at
 local %$s
 begin
 mov qword [%$s], 0
 com rcx, LIST_AT, rdx, &%$s
 failed .none
 call_ own, [%$s]
 jmp .out
.none:
 xor eax, eax
.out:
 leave_
endproc
; Picks the app after the one that is followed; the first comes after the last. rcx: the list, edx: how many
proc pick_next
 begin
 mov rbx, rcx
 mov edi, edx
 xor r12d, r12d             ; the place of the one that is followed
 cmp qword [watched], 0
 je .this
 call_ session_app, [watched]
 mov r13, rax
 xor esi, esi
.next:
 cmp esi, edi
 jae .this
 call_ session_at, rbx, rsi
 test rax, rax
 jz .on
 call_ session_app, rax
 call_ wsame, rax, r13
 test eax, eax
 jz .on
 mov r12d, esi
 jmp .this
.on:
 inc esi
 jmp .next
.this:
 inc r12d
 cmp r12d, edi
 jb .pick
 xor r12d, r12d
.pick:
 call_ session_at, rbx, r12
 test rax, rax
 jz .out
 call_ session_app, rax
 call_ wkeep, rax
 xchg [picked], rax
 call_ free_, rax
.out:
 leave_
endproc
; Tells the session that is followed to do ecx, rdx: where to go. Nobody waits for it; the events tell what came of it.
proc obey
 local %$op
 begin
 mov rbx, [watched]
 test rbx, rbx
 jz .out
 mov qword [%$op], 0
 cmp ecx, M_TOGGLE
 je .toggle
 cmp ecx, M_NEXT
 je .next
 cmp ecx, M_PREV
 je .prev
 cmp ecx, M_SEEK
 jne .out
 com rbx, IGlobalSystemMediaTransportControlsSession.try_change_playback_position_async, _, &%$op
 jmp .asked
.toggle:
 com rbx, IGlobalSystemMediaTransportControlsSession.try_toggle_play_pause_async, &%$op
 jmp .asked
.next:
 com rbx, IGlobalSystemMediaTransportControlsSession.try_skip_next_async, &%$op
 jmp .asked
.prev:
 com rbx, IGlobalSystemMediaTransportControlsSession.try_skip_previous_async, &%$op
.asked:
 call_ release, [%$op]
.out:
 leave_
endproc
; Whether objects rcx and rdx are one → eax
proc one_object
 begin
 mov rbx, rdx
 call_ query, _, &i_unknown
 mov rsi, rax
 call_ query, rbx, &i_unknown
 cmp rax, rsi
 sete al
 movzx eax, al
 leave_
endproc
; Asks Windows for its media sessions → eax: 1 when they can be had
proc media_open
 local %$o
 begin
 inv CreateEventW, 0, 0, 0, 0
 mov [bell], rax
 lw rcx, "Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager"
 call_ ro_statics, _, &IID_IGlobalSystemMediaTransportControlsSessionManagerStatics
 test rax, rax
 jz .no
 com rax, IGlobalSystemMediaTransportControlsSessionManagerStatics.request_async, &%$o
 failed .no
 call_ own, [%$o]
 call_ ro_result, rax, FOREVER
 call_ query, rax, &IID_IGlobalSystemMediaTransportControlsSessionManager
 test rax, rax
 jz .no
 mov [manager], rax
 mov rbx, rax
 com rbx, IGlobalSystemMediaTransportControlsSessionManager.current_session_changed, &on_current, &%$o
 com rbx, IGlobalSystemMediaTransportControlsSessionManager.sessions_changed, &on_sessions, &%$o
 mov dword [todo], T_SESSIONS
 mov eax, 1
 jmp .out
.no:
 xor eax, eax
.out:
 leave_
endproc
; Does what has come in and looks at what is playing, once.
proc media_round
 local %$list
 local %$n
 local %$what
 local %$where
 begin
 xor esi, esi
 xchg [todo], esi
 mov qword [%$what], 0
 mov eax, [got_at]
 cmp eax, [put_at]
 je .sessions
 and eax, QUEUE - 1
 shl eax, 4
 lea rcx, [commands]
 mov rdx, [rcx + rax]
 mov [%$what], rdx
 mov rdx, [rcx + rax + 8]
 mov [%$where], rdx
 inc dword [got_at]
.sessions:
 mov qword [%$list], 0
 mov dword [%$n], 0
 com [manager], IGlobalSystemMediaTransportControlsSessionManager.get_sessions, &%$list
 failed .counted
 call_ own, [%$list]
 com rax, LIST_SIZE, &%$n
.counted:
 mov eax, [%$n]
 mov [sources], rax
 cmp dword [%$what], M_OTHER
 jne .which
 or esi, T_SESSIONS
 cmp dword [%$n], 2
 jb .which
 call_ pick_next, [%$list], dword [%$n]
.which:
 cmp qword [watched], 0
 je .choose
 test esi, T_SESSIONS
 jz .followed
.choose:
 call_ choose, [%$list], dword [%$n]
 mov rdi, rax
 test rax, rax
 jz .other
 cmp qword [watched], 0
 je .other
 call_ one_object, rdi, [watched]
 test eax, eax
 jnz .followed
.other:
 call unfollow
 test rdi, rdi
 jz .followed
 call_ follow, rdi
 or esi, T_SONG
.followed:
 cmp qword [watched], 0
 jne .obey
 call forget_song
 jmp .read
.obey:
 call_ obey, dword [%$what], [%$where]
 test esi, T_SONG
 jz .read
 call learn
.read:
 call read_track
 mov rbx, rax
 call_ same_track, [track], rbx
 test eax, eax
 jnz .same
 call_ publish, rbx
 jmp .out
.same:
 call_ free_, rbx
.out:
 leave_
endproc
proc media_thread
 begin
 call media_open
 test eax, eax
 jnz .open
 mov dword [quiet], 1
 jmp .out
.open:
 call pool_mark
 mov rbx, rax               ; the manager stays
.next:
 call media_round
 call_ pool_drain, rbx
 mov eax, [got_at]
 cmp eax, [put_at]
 jne .next
 inv WaitForSingleObject, [bell], -1
 jmp .next
.out:
 leave_
endproc
proc media_begin
 begin
 call_ spawn, &media_thread, 0
 leave_
endproc

; --- the made-up day ---

; A sunset of 96 pixels, and a song that goes with it
proc media_demo
 local %$d
 local %$y
 local %$row
 begin
 call_ alloc, 96 * 96 * 4 + PICTURE
 mov rbx, rax
 mov dword [rbx], 96
 mov dword [rbx + 4], 96
 lea rdi, [rbx + PICTURE]
 xor esi, esi               ; y
.row:
 xor r12d, r12d             ; x
.dot:
 cvtsi2ss xmm0, r12d
 mfop xmm0, sub, 60.0
 mulss xmm0, xmm0
 cvtsi2ss xmm1, esi
 movss [%$y], xmm1
 mfop xmm1, sub, 38.0
 mulss xmm1, xmm1
 addss xmm0, xmm1
 sqrtss xmm0, xmm0
 mfop xmm0, div, 26.0
 mfop xmm0, min, 1.0
 movss [%$d], xmm0
 mf xmm3, [%$d], mul, 70.0
 lf xmm2, 150.0
 subss xmm2, xmm3
 cvttss2si eax, xmm2
 stosb
 lf xmm2, 1.0
 subss xmm2, [%$d]
 mfop xmm2, mul, 60.0
 mfop xmm2, add, 120.0
 cvttss2si eax, xmm2
 stosb
 mf xmm3, [%$d], mul, 60.0
 lf xmm2, 240.0
 subss xmm2, xmm3
 mf xmm3, [%$y], mul, 0.6
 subss xmm2, xmm3
 cvttss2si eax, xmm2
 stosb
 mov al, 255
 stosb
 inc r12d
 cmp r12d, 96
 jb .dot
 inc esi
 cmp esi, 96
 jb .row
 call_ cover_of, rbx
 mov rsi, rax
 call_ alloc, TRACK_size
 mov rbx, rax
 mov [rbx + TRACK.cover], rsi
 lw rax, "MSEdge"
 mov [rbx + TRACK.app], rax
 lw rax, "Northern Lights"
 mov [rbx + TRACK.title], rax
 lw rax, "The Quiet Hours"
 mov [rbx + TRACK.artist], rax
 ld_ xmm0, 83.0
 movsd [rbx + TRACK.position], xmm0
 ld_ xmm0, 214.0
 movsd [rbx + TRACK.duration], xmm0
 call now
 movsd [rbx + TRACK.at], xmm0
 mov dword [rbx + TRACK.playing], 1
 mov dword [rbx + TRACK.can_next], 1
 mov dword [rbx + TRACK.can_prev], 1
 mov dword [rbx + TRACK.can_seek], 1
 mov dword [rbx + TRACK.sources], 2
 mov [track], rbx
 leave_
endproc
