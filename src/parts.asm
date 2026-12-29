; All the parts that keep something of their own: starts them, tells them that a second has passed or
; that the settings are others, and ends them.
%include "macros.inc"
extern taskbar_end, home_begin, home_news, clips_begin, clips_end, notes_begin, feeds_begin
extern stats_begin, stats_tick, screen_tick, screen_save, quick_begin, net_begin, sound_begin, keys_begin, keys_end
section .bss
seconds: resd 1
section .text
proc modules_begin
 begin
 call sound_begin
 call net_begin
 call stats_begin
 call quick_begin
 call home_begin
 call clips_begin
 call notes_begin
 call feeds_begin
 call keys_begin
 leave_
endproc
proc modules_tick
 begin
 call stats_tick
 inc dword [seconds]
 mov eax, [seconds]
 and eax, 3
 jnz .out
 call screen_tick
.out:
 leave_
endproc
; The settings have changed.
proc modules_news
 begin
 call home_news
 call keys_begin
 leave_
endproc
; Something fills the whole screen (ecx 1), or not any more (0).
proc modules_away
 begin
 test ecx, ecx
 jz .back
 call keys_end
 jmp .out
.back:
 call keys_begin
.out:
 leave_
endproc
proc modules_end
 begin
 call screen_save
 call clips_end
 call keys_end
 call taskbar_end
 leave_
endproc
