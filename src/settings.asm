; The settings: a page is a table of rows, and every change applies at once. What the changes do is in settings2.asm.
%include "macros.inc"
%include "float.inc"
%include "colors.inc"
%include "model.inc"
%include "panel.inc"
%include "settings.inc"
extern p_area, p_stroke, p_icon, p_arc, measure, format, layout, alpha, rgb, scratch, wcopy, wsame, wint, wjoin, spot, ui_plate, minus
extern cfg_get, cfg_int, app_of
extern settings_commit, settings_item, settings_has, settings_seat, settings_stem, settings_host
extern settings_act, settings_open, settings_close
extern settings_f_name, settings_f_font, settings_f_github, settings_f_town, settings_f_calendar, settings_f_limits, settings_auto_on, settings_said, settings_said_at
extern towns, towns_n, ai_accounts, ai_accounts_n, ai_t3, ai_found, ai_found_n, ai_claude, notes_denied

PAGES equ 11

section .bss
global settings_page
settings_page: resd 1
dry: resd 1                 ; the page is only measured
alignb 16
left_: resd 4               ; what is left of the page
line_: resd 4               ; the inside of the row made last

panel_ settings, TP_SETTINGS | TP_WEATHER | TP_FEEDS | TP_APPS | TP_NOTES, MIDDLE, 28.0, body

section .data
align 8
; Sign, name, rows
pages:
%macro page_ 3
 dq %1
 at_ %2
 dq %3
%endmacro
 page_ 0xE713, "General", settings_rows
 page_ 0xE771, "Appearance", r_look
 page_ 0xE71D, "Bar", r_bar
 page_ 0xE80F, "Home panel", r_home
 page_ 0xE721, "Start and search", r_search
 page_ 0xEA8F, "Notifications", r_alerts
 page_ 0xE765, "Shortcuts", r_keys
 page_ 0xE945, "AI limits", r_ai
 page_ 0xE774, "Weather and accounts", r_feeds
 page_ 0xEA18, "Privacy", r_privacy
 page_ 0xE946, "About", r_about

; Every ROW lies between here and the end of the table, so that its number can be part of an act.
global settings_rows
settings_rows:
 row_ SECTION_, "Basics"
 row_ FIELD_, "What to call you", 0, 0, settings_f_name
 row_ PICK, "Size", 0, "general.size", sizes, 1
 row_ PICK, "Clock", 0, "general.clock", clocks
 row_ TOGGLE, "Week starts on Monday", 0, "general.week_starts_monday", 0, 1
 row_ SECTION_, "Windows"
 row_ ASK, settings_auto
 row_ TOGGLE, "Replace the taskbar", "The Windows taskbar hides while this runs", "general.replace_taskbar", 0, 1
 row_ TOGGLE, "Step aside for games", "Hides everything and lets go of the keyboard while a game is full screen", "games.step_aside", 0, 1
 row_ END_, 0
r_look:
 row_ SECTION_, "Glass"
 row_ PICK, "Theme", 0, "look.theme", themes, 2
 row_ PICK, "Background", "Live blurs what is behind; solid costs less", "look.glass", glasses
 row_ ASK, settings_tint
 row_ ASK, settings_accent
 row_ FIELD_, "Typeface", "Name of an installed font; empty for the system one", "Segoe UI", settings_f_font
 row_ SECTION_, "Motion"
 row_ PICK, "Character", 0, "look.style", styles
 row_ PICK, "Speed", 0, "look.speed", speeds, 1
 row_ TOGGLE, "Colour from the album cover", 0, "look.album_colour", 0, 1
 row_ EITHER, settings_still
 row_ END_, 0
r_bar:
 row_ SECTION_, "Position"
 row_ PICK, "Hide by itself", "Touch the edge of the screen to bring it back", "bar.hide", hides
 row_ EITHER, settings_hidden
 row_ SECTION_, "Islands"
 row_ NOTE, "Drag islands along the bar to arrange them."
 row_ ISLAND, "Memory", 0, "memory"
 row_ ISLAND, "Processor", 0, "cpu"
 row_ ISLAND, "Disks", 0, "disk"
 row_ ISLAND, "Network", 0, "network"
 row_ ISLAND, "AI limits", 0, "ai"
 row_ ISLAND, "GitHub", 0, "github"
 row_ ISLAND, "Screen time", 0, "screen-time"
 row_ ISLAND, "Wallpaper", 0, "wallpaper"
 row_ SECTION_, "Apps"
 row_ TOGGLE, "Show names while pointing", 0, "bar.labels", 0, 1
 row_ LIST, settings_app, "Hidden from the bar", "bar.hidden_apps", "Show again"
 row_ END_, 0
r_home:
 row_ SECTION_, "What the pill opens"
 row_ TOGGLE, "Music", 0, "home.media", 0, 1
 row_ TOGGLE, "Timer and focus", 0, "home.timer", 0, 1
 row_ TOGGLE, "Stash", "Remembers what you copied", "home.stash", 0, 1
 row_ TOGGLE, "To do", 0, "home.todo", 0, 1
 row_ TOGGLE, "Notifications", 0, "home.notifications", 0, 1
 row_ TOGGLE, "Calendar", 0, "home.calendar", 0, 1
 row_ SECTION_, "Focus"
 row_ PICK, "Length", 0, "home.focus_minutes", minutes, 1
 row_ END_, 0
r_search:
 row_ SECTION_, "Search"
 row_ PICK, "Search the web with", 0, "search.engine", engines
 row_ TOGGLE, "Find files", "Uses the index Windows already keeps", "search.files", 0, 1
 row_ SECTION_, "Start"
 row_ TOGGLE, "Show recent files", 0, "search.recent", 0, 1
 row_ TOGGLE, "Show all apps", "Without them only the pinned ones; search still finds everything", "search.all_apps", 0, 1
 row_ SECTION_, "Good to know"
 row_ NOTE, "Type a sum to calculate it, “timer 10” to start a timer, “yt”, “gh”, “wiki” or “maps” and a few words to search there."
 row_ END_, 0
r_alerts:
 row_ SECTION_, "Notifications"
 row_ TOGGLE, "Do not disturb", "New ones wait quietly in the home panel", "alerts.do_not_disturb"
 row_ TOGGLE, "Show in the pill", 0, "alerts.in_pill", 0, 1
 row_ PICK, "For how long", 0, "alerts.seconds", seconds, 1
 row_ TOGGLE, "Offer login codes", "A code from a message is one click from the clipboard", "alerts.codes", 0, 1
 row_ TOGGLE, "Screenshots", "They wait in the pill for a moment, to be dragged where you need them", "alerts.shots", 0, 1
 row_ SECTION_, "T3 Code"
 row_ EITHER, settings_agents
 row_ SECTION_, "From other programs"
 row_ LIST, settings_app, "Muted", "alerts.muted", "Unmute"
 row_ EITHER, settings_denied
 row_ PRESS, "Windows shows its own banners too", "You can switch them off there", "Open settings", A_OPEN, "ms-settings:notifications"
 row_ END_, 0
r_keys:
 row_ SECTION_, "Taken over from Windows"
 row_ TOGGLE, "Windows key", "Opens Start from here", "general.win_key", 0, 0
 row_ TOGGLE, "Alt+Tab", "Live window switcher; type to filter, Del closes", "general.alt_tab", 0, 0
 row_ TOGGLE, "Volume keys", "The pill shows the volume instead of the Windows bubble", "general.media_keys", 0, 0
 row_ EITHER, settings_clips
 row_ SECTION_, "All shortcuts"
 row_ CAP, "Start and search", 0, "Win"
 row_ CAP, "What you copied", 0, "Win + V"
 row_ CAP, "Switch windows", 0, "Alt + Tab"
 row_ CAP, "Close", 0, "Esc"
 row_ NOTE, "While a window that runs as administrator is in front, Windows keeps these keys to itself."
 row_ END_, 0
r_ai:
 row_ SECTION_, "Where the numbers come from"
 row_ ASK, settings_t3
 row_ TOGGLE, "Codex", "Asks Codex, and reads what it writes down on this PC", "ai.codex", 0, 1
 row_ LIST, settings_source, 0, "ai.sources", "Remove", settings_counted
 row_ FIELD_, "Something else", "A JSON file or an https:// address", "C:\…\limits.json", settings_f_limits
 row_ PRESS, "Example of such a file", "Any program or script can write one", "Copy", A_COPY, example
 row_ ASK, settings_accounts
 row_ SECTION_, "On the bar"
 row_ PICK, "How much to show", "A click always shows everything", "ai.detail", details
 row_ PICK, "Numbers and rings show", 0, "ai.count", counts
 row_ PICK, "Which limit", 0, "ai.number", numbers
 row_ ISLAND, "Show this island", 0, "ai"
 row_ SECTION_, "Notifications"
 row_ TOGGLE, "Tell me about my limits", "When one is nearly used up, and when it is back", "ai.warn", 0, 1
 row_ END_, 0
r_feeds:
 row_ SECTION_, "Weather"
 row_ ASK, settings_town
 row_ PICK, "Units", 0, "weather.units", units
 row_ SECTION_, "Calendars"
 row_ LIST, settings_host, "Refreshes every half hour", "feeds.calendars", "Remove"
 row_ FIELD_, "Add a calendar", "Private .ics address from Google, Outlook or Apple", "https://…", settings_f_calendar
 row_ SECTION_, "Accounts"
 row_ FIELD_, "GitHub", "Shows public contributions of this user", "User name", settings_f_github
 row_ END_, 0
r_privacy:
 row_ SECTION_, "What stays here"
 row_ NOTE, "There is no account and no tracking. Notes, codes, clipboard and screen time live in one folder on this PC and are never sent anywhere."
 row_ TOGGLE, "Remember what I copy", "Passwords from password managers are always skipped", "feeds.clipboard", 0, 1
 row_ SECTION_, "What goes online"
 row_ NOTE, "Only what you switch on: weather (Open-Meteo), calendars and limits at the addresses you add, public contributions from GitHub. Web searches open in your browser."
 row_ PRESS, "Your data", 0, "Open folder", S_FOLDER
 row_ END_, 0
r_about:
 row_ SECTION_, "Smooth"
 row_ PLAIN, "Version 0.1.0", "Written in assembly"
 row_ NOTE, "Free software under the GPL 3.0 licence. An independent project, not connected with Microsoft."
 row_ PRESS, "Quit", "The Windows taskbar comes back at once", "Quit", S_QUIT
 row_ END_, 0

; Rows that are there only at times
r_t3: row_ TOGGLE, "T3 Code", 0, "ai.t3", 0, 1
r_town: row_ FIELD_, "Town", "Weather comes from Open-Meteo once you choose one", "Search for a town", settings_f_town
r_still: row_ NOTE, "Animation effects are switched off in Windows, so everything appears at once here too."
r_reserve: row_ TOGGLE, "Keep space for the bar", "Maximised windows end above it", "bar.reserve_space", 0, 1
r_above: row_ NOTE, "It stays above other windows, except those that fill the whole screen."
r_covered: row_ NOTE, "The bar leaves while a window reaches it. The pill still comes out for notifications, codes and the volume."
r_always: row_ NOTE, "The pill still comes out for notifications, codes and the volume."
r_agents: row_ PICK, "Agents", "The pill tells, a click opens the thread", "alerts.agents", agents
r_no_agents: row_ PICK, "Agents", "T3 Code is not on this computer", "alerts.agents", agents
r_denied: row_ PRESS, "Windows is not sharing notifications", "Allow access in Windows settings", "Open settings", A_OPEN, "ms-settings:privacy-notifications"
r_clips: row_ TOGGLE, "Win+V", "What you copied, with pictures and a search", "general.clips_key", 0, 0
r_no_clips: row_ TOGGLE, "Win+V", "Needs “Remember what I copy”, under Privacy", "general.clips_key", 0, 0
; Those of the welcome, which draws them its own way
global settings_r_theme, settings_r_size, settings_r_replace
settings_r_theme: row_ PICK, "Theme", 0, "look.theme", themes, 2
settings_r_replace: row_ TOGGLE, "Replace the taskbar", "The Windows taskbar hides while this runs", "general.replace_taskbar", 0, 1
settings_r_size: row_ PICK, "Size", 0, "general.size", sizes, 1

; choices_ name, label, value, label, value...
%macro choices_ 3-*
%1:
%rotate 1
%rep %0 - 1
 at_ %1
%rotate 1
%endrep
 dq 0
%endmacro
 choices_ sizes, "Small", "small", "Normal", "normal", "Large", "large", "Larger", "larger"
 choices_ clocks, "Automatic", "auto", "24 h", "h24", "12 h", "h12"
 choices_ themes, "Dark", "dark", "Light", "light", "Like Windows", "auto"
 choices_ glasses, "Live", "live", "Solid", "solid"
 choices_ styles, "Springy", "springy", "Calm", "calm"
 choices_ speeds, "Relaxed", "relaxed", "Normal", "normal", "Snappy", "snappy"
 choices_ edges, "Bottom", "bottom", "Top", "top"
 choices_ hides, "Never", "never", "When in the way", "covered", "Always", "always"
 choices_ minutes, "15", "15", "25", "25", "45", "45", "60", "60", "90", "90"
 choices_ engines, "Google", "google", "DuckDuckGo", "duck-duck-go", "Bing", "bing", "Brave", "brave"
 choices_ seconds, "4 s", "4", "6 s", "6", "10 s", "10", "20 s", "20"
 choices_ agents, "Off", "off", "When needed", "needed", "Also when done", "all"
 choices_ details, "Only rings", "rings", "Numbers", "numbers", "Names too", "names"
 choices_ counts, "What is left", "left", "What is used", "used"
 choices_ numbers, "The most used", "fullest", "Session", "session", "Week", "week"
 choices_ units, "°C", "celsius", "°F", "fahrenheit"
MOST_CHOICES equ 5
seat_labels:
 at_ "On the bar"
 at_ "In the panel"
 at_ "Hidden"
; What to write into the settings, and the colour; the first follows the wallpaper
accents:
%macro accent_ 2
 at_ %1
 dq %2
%endmacro
 accent_ "", 0
 accent_ "#7aa2f7", 0x7aa2f7
 accent_ "#a78bfa", 0xa78bfa
 accent_ "#f472b6", 0xf472b6
 accent_ "#fb7185", 0xfb7185
 accent_ "#fb923c", 0xfb923c
 accent_ "#facc15", 0xfacc15
 accent_ "#4ade80", 0x4ade80
 accent_ "#2dd4bf", 0x2dd4bf
ACCENTS equ ($ - accents) / 16
kinds: dq 0, settings_section, settings_note, settings_plain, settings_toggle, settings_pick, settings_field, settings_press, settings_cap, settings_island, settings_list
 dq settings_ask, settings_either

section .rdata
align 4
twelve: dd 12.0
thirteen: dd 13.0
; Limits from anywhere, the way the feeds read them
wide example, W('{"name": "Budget", "windows": [{"label": "Tokens", "used": 40, "of": 200, "resets_at": "2027-02-01", "minutes": 43200}]}')

section .text
; rcx: where the size goes, xmm1: height of the screen, xmm2: its width
proc settings_size
 begin
 mf [rcx], xmm2, sub, 24.0, min, 880.0
 mf [rcx + 4], xmm1, sub, 90.0, min, 620.0
 leave_
endproc

; The part that stays: the pages on the left, the name of the page on the right
proc settings_draw
 local %$whole, 16
 local %$a, 16
 local %$top, 16
 local %$r, 16
 local %$i, 16
 local %$ring, 16
 begin
 call settings_commit
 copy_ %$whole, p_area
 cut left, %$whole, 216.0, %$a
 inset_ %$a, 12.0, 14.0, %$a
 cut top, %$a, 46.0, %$top
 cut left, %$top, 8.0, _
 cut left, %$top, 22.0, %$r
 middle %$r, 20.0, 20.0, %$r
 call_ settings_mark, &%$r
 cut left, %$top, 10.0, _
 lw rsi, "Smooth"
 text_ rsi, &%$top, 1500, 600, &c_text
 cut top, %$a, 6.0, _
 xor esi, esi
 lea rbx, [pages]
.page:
 cut top, %$a, 40.0, %$r
 inset_ %$r, 0.0, 1.5, %$r
 call_ spot, &%$r, S_PAGE, rsi, [rbx + 8], dword [twelve]
 last_ role, ROLE_RADIO
 mov r12d, 400
 lea r13, [c_dim]
 cmp esi, [settings_page]
 jne .other
 last_ value, 1
 mov r12d, 600
 lea r13, [c_accent]
 copy_ %$ring, %$r
.other:
 inset_ %$r, 11.0, 0.0, %$r
 cut left, %$r, 18.0, %$i
 call_ p_icon, [rbx], &%$i, 1500, r13
 cut left, %$r, 11.0, _
 text_ [rbx + 8], &%$r, 1300, r12, &c_text
 add rbx, 24
 inc esi
 cmp esi, PAGES
 jb .page
 ; The frame around the page that is open
 lea rcx, [c_accent]
 lf xmm1, 0.11
 call alpha
 mov rsi, rax
 fill_ &%$ring, 12.0, rsi
 lf xmm1, 12.0
 lf xmm2, 2.0
 call_ p_stroke, &%$ring, _, _, &c_accent
 mf xmm2, [%$whole + 4], add, 16.0
 mf xmm3, [%$whole + 12], sub, 32.0
 rect_ %$r, [%$whole], xmm2, 1.0, xmm3
 fill_ &%$r, 0.0, &c_line
 inset_ %$whole, 26.0, 16.0, %$a
 cut top, %$a, 42.0, %$top
 cut right, %$top, 34.0, %$r
 middle %$r, 32.0, 32.0, %$r
 lw rsi, "Close"
 call_ ui_icon_button, &%$r, 0xE711, A_CLOSE, 0, rsi
 imul ebx, [settings_page], 24
 lea rax, [pages]
 add rbx, rax
 text_ [rbx + 8], &%$top, 2000, 600, &c_text
 cut top, %$a, 8.0, _
 ; How tall the page is, by laying it out without painting; 100000 is higher than any
 rect_ left_, 0.0, 0.0, [%$a + 8], 100000.0
 mov dword [dry], 1
 call settings_lay
 copy_ body_r, %$a
 mf [body_h], 100000.0, sub, [left_ + 12], add, 12.0
 leave_
endproc
; The part that scrolls
proc settings_body
 begin
 copy_ left_, p_area
 mov dword [dry], 0
 call settings_lay
 leave_
endproc
; All rows of the page
proc settings_lay
 begin
 imul ebx, [settings_page], 24
 lea rax, [pages]
 mov rbx, [rax + rbx + 16]
.next:
 cmp qword [rbx + ROW.kind], END_
 je .out
 mov rcx, rbx
 call settings_row
 add rbx, ROW_size
 jmp .next
.out:
 leave_
endproc
; ROW rcx, whatever it is
settings_row:
 mov rax, [rcx + ROW.kind]
 lea rdx, [kinds]
 jmp [rdx + rax * 8]
settings_ask:
 jmp [rcx + ROW.title]
settings_either:
 sub rsp, 40
 call [rcx + ROW.title]
 add rsp, 40
 test rax, rax
 mov rcx, rax
 jnz settings_row
 ret

; The mark of the program in the square rcx
proc settings_mark
 local %$r, 16
 local %$step
 begin
 mov rbx, rcx
 mf xmm3, [rbx + 8], mul, 0.46
 rect_ %$r, [rbx], [rbx + 4], xmm3, xmm3
 mf [%$step], [rbx + 8], mul, 0.54
 extern mix
 lea rcx, [c_accent]
 lea rdx, [c_text]
 lf xmm2, 0.55
 call mix
 mov rdi, rax
 lea r12, [c_accent]
 xor esi, esi
.next:
 mov r8, r12
 cmp esi, 1
 je .soft
 cmp esi, 2
 jne .drop
.soft:
 mov r8, rdi
.drop:
 mf xmm1, [%$r + 8], mul, 0.38
 call_ p_fill, &%$r
 inc esi
 mov eax, [rbx]
 mov [%$r], eax
 test esi, 1
 jz .left
 mf [%$r], [rbx], add, [%$step]
.left:
 cmp esi, 2
 jne .row
 mf [%$r + 4], [rbx + 4], add, [%$step]
.row:
 cmp esi, 4
 jb .next
 leave_
endproc
; Text rcx broken into lines from the corner of rectangle rdx on, as wide as that, size r8d, colour r9 (0: only to measure it) → xmm0: its height
proc settings_para
 local %$m, 48
 local %$r, 16
 begin
 mov rsi, rcx
 mov rbx, rdx
 mov r12d, r8d
 mov r13, r9
 copy_ %$r, rbx
 ff [%$r + 12], 100000.0
 ff [%$m + 16], 0.0
 call_ format, r12, 400, 32
 call_ layout, rsi, rax, &%$r + 8
 test rax, rax
 jz .measured
 com rax, IDWriteTextLayout.get_metrics, &%$m
.measured:
 test r13, r13
 jz .out
 mf [%$r + 12], [%$m + 16], add, 1.0
 text_ rsi, &%$r, r12, 400 | 32 << 16, r13
.out:
 movss xmm0, [%$m + 16]
 leave_
endproc

; --- the kinds of rows; rcx: ROW ---

proc settings_section
 local %$r, 16
 begin
 mov rbx, rcx
 cut top, left_, 8.0, _
 cut top, left_, 28.0, %$r
 cmp dword [dry], 0
 jne .out
 inset_ %$r, 4.0, 0.0, %$r
 text_ [rbx + ROW.title], &%$r, 1250, 600, &c_dim
.out:
 leave_
endproc
proc settings_note
 local %$r, 16
 local %$h
 begin
 mov rbx, rcx
 mf xmm3, [left_ + 8], sub, 8.0
 rect_ %$r, 0.0, 0.0, xmm3, 0.0
 call_ settings_para, [rbx + ROW.title], &%$r, 1250, 0
 mfop xmm0, add, 12.0
 movss [%$h], xmm0
 cut top, left_, [%$h], %$r
 cmp dword [dry], 0
 jne .out
 mf [%$r], [%$r], add, 4.0
 mf [%$r + 4], [%$r + 4], add, 4.0
 mf [%$r + 8], [%$r + 8], sub, 8.0
 call_ settings_para, [rbx + ROW.title], &%$r, 1250, &c_dim
.out:
 leave_
endproc
; The frame of one setting: title rcx, sub rdx (0 or empty for none), xmm2: width of the control → rax: the inside of the frame,
; 0 (and the zero flag) while the page is only measured
proc settings_frame
 local %$r, 16
 local %$w
 begin
 mov rsi, rcx
 mov rdi, rdx
 movss [%$w], xmm2
 test rdi, rdi
 jz .short
 cmp word [rdi], 0
 jne .tall
 xor edi, edi
.short:
 cut top, left_, 50.0, %$r
 jmp .cut
.tall:
 cut top, left_, 62.0, %$r
.cut:
 xor eax, eax
 cmp dword [dry], 0
 jne .out
 inset_ %$r, 0.0, 3.0, %$r
 lf xmm1, 16.0
 call_ ui_plate, &%$r, _, &c_card
 inset_ %$r, 16.0, 0.0, line_
 copy_ %$r, line_
 mf [%$r + 8], [%$r + 8], sub, [%$w], sub, 14.0
 test rdi, rdi
 jz .title
 ff [%$r + 12], 18.0
 mf [%$r + 4], [line_ + 4], add, 29.0
 text_ rdi, &%$r, 1200, 400, &c_faint
 ff [%$r + 12], 20.0
 mf [%$r + 4], [line_ + 4], add, 9.0
.title:
 text_ rsi, &%$r, 1350, 400, &c_text
 lea rax, [line_]
.out:
 test rax, rax
 leave_
endproc
; A place for a control at the right end of that inside: xmm0 wide, xmm1 high → rectangle rcx. Changes xmm2, xmm3.
settings_right:
 movss [rcx + 8], xmm0
 movss [rcx + 12], xmm1
 mf xmm2, [line_], add, [line_ + 8]
 subss xmm2, xmm0
 movss [rcx], xmm2
 mf xmm2, [line_ + 12], mul, 0.5, add, [line_ + 4]
 mf xmm3, xmm1, mul, 0.5
 subss xmm2, xmm3
 movss [rcx + 4], xmm2
 ret

proc settings_plain
 begin
 xorps xmm2, xmm2
 call_ settings_frame, [rcx + ROW.title], [rcx + ROW.sub]
 leave_
endproc
; A switch: title rcx, sub rdx, r8d: on, r9d: act, [fifth] its data
proc settings_switch
 begin
 mov rsi, rcx
 mov ebx, r8d
 mov edi, r9d
 lf xmm2, 44.0
 call settings_frame
 test rax, rax
 jz .out
 call_ ui_toggle, rax, rbx, rdi, [rbp + 48], rsi
.out:
 leave_
endproc
settings_toggle:
 mov rdx, [rcx + ROW.sub]
; Switch rcx with another sub, rdx
proc settings_toggle_as
 begin
 mov rbx, rcx
 mov rsi, rdx
 call_ cfg_int, [rbx + ROW.key], dword [rbx + ROW.def]
 call_ settings_switch, [rbx + ROW.title], rsi, rax, S_FLIP, rbx
 leave_
endproc
proc settings_island
 begin
 mov rbx, rcx
 call_ settings_has, [rbx + ROW.key]
 call_ settings_switch, [rbx + ROW.title], 0, rax, S_ISLAND, [rbx + ROW.key]
 leave_
endproc

; Which choice of ROW rcx holds → eax, -1 for none of them; edx: how many there are; their labels go to rdx
proc settings_which
 begin
 mov rbx, rcx
 mov rdi, rdx
 mov r12d, [rbx + ROW.def]
 call_ cfg_get, [rbx + ROW.key]
 mov r13, rax
 test rax, rax
 jz .look
 ; A number of one's own is none of the choices; any other text that is unknown counts as never set.
 movzx ecx, word [rax]
 sub ecx, '0'
 cmp ecx, 9
 ja .look
 mov r12d, -1
.look:
 mov rbx, [rbx + ROW.data]
 xor esi, esi
.next:
 mov rax, [rbx]
 test rax, rax
 jz .out
 mov [rdi + rsi * 8], rax
 test r13, r13
 jz .on
 call_ wsame, r13, [rbx + 8]
 test eax, eax
 cmovnz r12d, esi
.on:
 add rbx, 16
 inc esi
 jmp .next
.out:
 mov eax, r12d
 mov edx, esi
 leave_
endproc
; The choices of ROW rdx in rectangle rcx
proc settings_choices
 local %$labels, 8 * MOST_CHOICES
 begin
 mov rsi, rcx
 mov rbx, rdx
 call_ settings_which, rbx, &%$labels
 mov rcx, rbx
 call settings_number
 lea r10d, [rcx + S_PICK]
 call_ ui_segments, rsi, &%$labels, rdx, rax, r10
 leave_
endproc
; The number of ROW rcx → ecx. Changes only r8 and r9.
global settings_number
settings_number:
 lea r8, [settings_rows]
 sub rcx, r8
 mov r8, rax
 mov r9, rdx
 mov rax, rcx
 xor edx, edx
 mov ecx, ROW_size
 div ecx
 mov ecx, eax
 mov rax, r8
 mov rdx, r9
 ret
; Several choices: title rcx, sub rdx, r8: labels, r9d: how many, [fifth] the one that holds, [sixth] act
proc settings_pick_of
 local %$r, 16
 local %$w
 begin
 mov r12, rcx
 mov r13, rdx
 mov rsi, r8
 mov edi, r9d
 ; As wide as the widest label wants, times their number, but the title needs room too
 mov dword [%$w], 0
 cmp dword [dry], 0
 jne .wide
 xor ebx, ebx
.label:
 call_ measure, [rsi + rbx * 8], 1250, 600
 maxss xmm0, [%$w]
 movss [%$w], xmm0
 inc ebx
 cmp ebx, edi
 jb .label
 cvtsi2ss xmm3, edi
 mf [%$w], [%$w], add, 26.0, mul, xmm3
 mf xmm3, [left_ + 8], sub, 32.0, mul, 0.62
 mf [%$w], [%$w], min, xmm3
.wide:
 movss xmm2, [%$w]
 call_ settings_frame, r12, r13
 test rax, rax
 jz .out
 movss xmm0, [%$w]
 lf xmm1, 34.0
 lea rcx, [%$r]
 call settings_right
 call_ ui_segments, &%$r, rsi, rdi, dword [rbp + 48], dword [rbp + 56]
.out:
 leave_
endproc
proc settings_pick
 local %$labels, 8 * MOST_CHOICES
 begin
 mov rbx, rcx
 call_ settings_which, rbx, &%$labels
 mov rcx, rbx
 call settings_number
 lea r10d, [rcx + S_PICK]
 mov r11d, eax
 mov r9d, edx
 mov [rsp + 32], r11
 mov [rsp + 40], r10
 call_ settings_pick_of, [rbx + ROW.title], [rbx + ROW.sub], &%$labels
 leave_
endproc

; Title rcx, sub rdx, r8: label of the button, r9d: act, [fifth] its data
proc settings_button
 local %$r, 16
 local %$w
 begin
 mov rsi, rcx
 mov rdi, rdx
 mov rbx, r8
 mov r12d, r9d
 call_ measure, rbx, 1300, 600
 mfop xmm0, add, 32.0
 movss [%$w], xmm0
 movaps xmm2, xmm0
 call_ settings_frame, rsi, rdi
 test rax, rax
 jz .out
 movss xmm0, [%$w]
 lf xmm1, 32.0
 lea rcx, [%$r]
 call settings_right
 call_ ui_press, &%$r, rbx, r12, [rbp + 48], 0, 0
.out:
 leave_
endproc
proc settings_press
 begin
 mov rbx, rcx
 call_ settings_button, [rbx + ROW.title], [rbx + ROW.sub], [rbx + ROW.key], [rbx + ROW.data], [rbx + ROW.def]
 leave_
endproc
proc settings_field
 local %$r, 16
 local %$w
 begin
 mov rbx, rcx
 mf [%$w], [left_ + 8], sub, 32.0, mul, 0.36
 movss xmm2, [%$w]
 mov rdx, [rbx + ROW.sub]
 mov rax, [rbx + ROW.data]
 cmp rax, [settings_said_at]
 jne .sub
 mov rdx, [settings_said]
.sub:
 call_ settings_frame, [rbx + ROW.title], rdx
 test rax, rax
 jz .out
 movss xmm0, [%$w]
 lf xmm1, 34.0
 lea rcx, [%$r]
 call settings_right
 mov rsi, [rbx + ROW.key]
 test rsi, rsi
 jnz .hint
 ; Up to the first space
 mov rcx, [user]
 mov edx, ' '
 call settings_until
 mov rsi, rax
.hint:
 call_ ui_input, &%$r, [rbx + ROW.data], rsi, 0, 1300
.out:
 leave_
endproc
; Text rcx up to letter edx → rax
proc settings_until
 begin
 mov rsi, rcx
 mov edi, edx
 extern wlen
 call wlen
 lea ecx, [rax * 2 + 2]
 call scratch
 xor ecx, ecx
.next:
 mov dx, [rsi + rcx * 2]
 cmp dx, di
 je .out
 mov [rax + rcx * 2], dx
 inc ecx
 test dx, dx
 jnz .next
.out:
 leave_
endproc
proc settings_cap
 local %$r, 16
 begin
 mov rbx, rcx
 lf xmm2, 190.0
 call_ settings_frame, [rbx + ROW.title], 0
 test rax, rax
 jz .out
 call_ measure, [rbx + ROW.key], 1250, 600
 mfop xmm0, add, 20.0
 lf xmm1, 26.0
 lea rcx, [%$r]
 call settings_right
 lf xmm1, 8.0
 call_ ui_plate, &%$r, _, &c_track
 text_ [rbx + ROW.key], &%$r, 1250, 600 | CENTER, &c_dim
.out:
 leave_
endproc
proc settings_list
 local %$sub
 begin
 mov rbx, rcx
 xor esi, esi
.next:
 call_ cfg_get, [rbx + ROW.key]
 call_ settings_item, rax, rsi
 test rax, rax
 jz .out
 mov rcx, rax
 call [rbx + ROW.title]
 mov rdi, rax
 mov rax, [rbx + ROW.sub]
 mov [%$sub], rax
 mov rax, [rbx + ROW.def]
 test rax, rax
 jz .button
 mov ecx, esi
 call rax
 mov [%$sub], rax
.button:
 mov rcx, rbx
 call settings_number
 lea r9d, [rcx + S_DROP]
 call_ settings_button, rdi, [%$sub], [rbx + ROW.data], _, rsi
 inc esi
 jmp .next
.out:
 leave_
endproc

; --- rows with something to decide ---

; The name of app rcx → rax
proc settings_app
 begin
 mov rbx, rcx
 call app_of
 test rax, rax
 jz .file
 mov rax, [rax + REC.name]
 test rax, rax
 jnz .out
.file:
 call_ settings_stem, rbx
.out:
 leave_
endproc
; What to call source rcx of limits → rax. The whole address may hold a secret.
proc settings_source
 begin
 mov rbx, rcx
 lw rdx, "https://"
 extern wstarts
 call wstarts
 mov rcx, rbx
 test eax, eax
 jz .file
 call settings_host
 jmp .out
.file:
 call settings_stem
.out:
 leave_
endproc
; How many accounts are in source ecx → rax: a text, 0 as long as nobody looked
proc settings_counted
 begin
 xor eax, eax
 cmp ecx, [ai_found_n]
 jae .out
 mov rdx, [ai_found]
 mov ecx, [rdx + rcx * 4]
 lw rax, "No limits in there"
 test ecx, ecx
 jz .out
 call settings_accounts_n
.out:
 leave_
endproc
; `2 accounts with limits` for ecx → rax
proc settings_accounts_n
 begin
 mov ebx, ecx
 call_ scratch, 80
 mov rsi, rax
 call_ wint, rsi, rbx
 lw rdx, " account with limits"
 cmp ebx, 1
 je .one
 lw rdx, " accounts with limits"
.one:
 call_ wcopy, rax
 mov rax, rsi
 leave_
endproc
proc settings_t3
 begin
 mov ecx, [ai_t3]
 test ecx, ecx
 js .none
 call settings_accounts_n
 lw rcx, "Found: "
 call_ wjoin, _, rax
 call_ settings_toggle_as, &r_t3, rax
 jmp .out
.none:
 lw rcx, "T3 Code"
 lw rdx, "Not on this PC. It knows the limits of all accounts you use in it"
 xorps xmm2, xmm2
 call settings_frame
.out:
 leave_
endproc
proc settings_claude
 begin
 lw rsi, "Claude Code"
 cmp dword [ai_claude], 0
 jne .ready
 lw rdx, "Reads your limits from its status line, never your account"
 lea rax, [ai_claude]
 cmp rax, [settings_said_at]
 jne .sub
 mov rdx, [settings_said]
.sub:
 lw r8, "Connect"
 call_ settings_button, rsi, _, _, S_CLAUDE, 0
 jmp .out
.ready:
 lw rdx, "Connected: limits update while you use it"
 xorps xmm2, xmm2
 call_ settings_frame, rsi
.out:
 leave_
endproc
; Where each account is shown
proc settings_accounts
 local %$row, ROW_size
 begin
 cmp dword [ai_accounts_n], 0
 je .out
 lw rax, "Accounts"
 mov [%$row + ROW.title], rax
 call_ settings_section, &%$row
 xor esi, esi
.next:
 mov ebx, esi
 shl ebx, 5
 add rbx, [ai_accounts]
 mov rdi, [rbx + ACCOUNT.used]
 call_ wsame, [rbx + ACCOUNT.maker], [rbx + ACCOUNT.name]
 test eax, eax
 jnz .sub
 lw rdx, ", "
 call_ wjoin, [rbx + ACCOUNT.maker]
 call_ wjoin, rax, rdi
 mov rdi, rax
.sub:
 mov ecx, esi
 call settings_seat
 lea r10d, [rsi + S_SEAT]
 call_ settings_pick_of, [rbx + ACCOUNT.name], rdi, &seat_labels, 3, rax, r10
 inc esi
 cmp esi, [ai_accounts_n]
 jb .next
.out:
 leave_
endproc
proc settings_auto
 begin
 lw rcx, "Start with Windows"
 xor edx, edx
 lea rax, [settings_auto_on]
 cmp rax, [settings_said_at]
 cmove rdx, [settings_said]
 call_ settings_switch, _, _, dword [settings_auto_on], S_AUTOSTART, 0
 leave_
endproc
proc settings_town
 local %$area
 begin
 lw rcx, "weather.town"
 call cfg_get
 mov rbx, rax
 call_ settings_item, rbx, 0
 mov rsi, rax
 test rax, rax
 jz .none
 call_ settings_item, rbx, 1
 lw r8, "Remove"
 call_ settings_button, rsi, rax, _, S_NO_TOWN, 0
 jmp .out
.none:
 call_ settings_field, &r_town
 xor esi, esi
.next:
 cmp esi, [towns_n]
 jae .out
 cmp esi, 6
 jae .out
 mov ebx, esi
 shl ebx, 5
 add rbx, [towns]
 lw r8, "Choose"
 call_ settings_button, [rbx + TOWN.name], [rbx + TOWN.area], _, S_TOWN, rsi
 inc esi
 jmp .next
.out:
 leave_
endproc
proc settings_tint
 local %$r, 16
 begin
 lw rcx, "Tint"
 lw rdx, "How strongly the glass is coloured"
 mov rsi, rcx
 lf xmm2, 230.0
 call settings_frame
 test rax, rax
 jz .out
 lf xmm0, 220.0
 lf xmm1, 30.0
 lea rcx, [%$r]
 call settings_right
 lw rcx, "look.tint"
 call_ cfg_int, _, 62
 cvtsi2ss xmm3, eax
 mf xmm1, xmm3, div, 100.0, sub, 0.3, div, 0.65
 call_ ui_slider, &%$r, 0, S_TINT | A_SLIDE, 0, rsi
.out:
 leave_
endproc
proc settings_accent
 local %$r, 16
 local %$c, 16
 local %$x
 local %$now
 begin
 lw rcx, "Accent"
 lw rdx, "Automatic follows the wallpaper"
 lf xmm2, 290.0
 call settings_frame
 test rax, rax
 jz .out
 lw rcx, "look.accent"
 call cfg_get
 lea rcx, [.nothing]
 test rax, rax
 cmovz rax, rcx
 mov [%$now], rax
 ; From the right to the left
 mf [%$x], [line_], add, [line_ + 8], sub, 28.0
 lea rbx, [accents + (ACCENTS - 1) * 16]
.next:
 mf xmm3, [line_ + 12], mul, 0.5, add, [line_ + 4], sub, 13.0
 rect_ %$r, [%$x], xmm3, 26.0, 26.0
 lea r12, [c_accent]
 mov ecx, [rbx + 8]
 test ecx, ecx
 jz .colour
 call rgb
 mov r12, rax
.colour:
 inset_ %$r, 3.0, 3.0, %$c
 fill_ &%$c, 10.0, r12
 mov rdi, [rbx]
 cmp word [rdi], 0
 jne .named
 mov ecx, 0x101014
 call rgb
 mov r12, rax
 lw rdi, "A"
 text_ rdi, &%$r, 1100, 600 | CENTER, r12
 lw rdi, "Automatic"
.named:
 call_ wsame, [rbx], [%$now]
 mov esi, eax
 test eax, eax
 jz .off
 mf [%$c], [%$r], add, 13.0
 mf [%$c + 4], [%$r + 4], add, 13.0
 ff [%$c + 8], 12.6
 ; Twice, like a full ring on its track
 mov r13d, 2
.ring:
 lf xmm1, 1.8
 lf xmm2, 1.0
 call_ p_arc, &%$c, _, _, &c_text
 dec r13d
 jnz .ring
.off:
 call_ spot, &%$r, S_ACCENT, [rbx], rdi, dword [thirteen]
 last_ role, ROLE_RADIO
 last_ value, esi
 mf [%$x], [%$x], sub, 31.0
 sub rbx, 16
 lea rax, [accents]
 cmp rbx, rax
 jae .next
.out:
 leave_
[section .rdata]
align 2
.nothing: dw 0
__?SECT?__
endproc

; Which ROW stands there → rax, 0 for none
proc settings_still
 local %$on
 begin
 xor eax, eax
 cmp dword [demo_on], 0
 jne .out
 mov dword [%$on], 1
 inv SystemParametersInfoW, 0x1042, 0, &%$on, 0 ; SPI_GETCLIENTAREAANIMATION
 xor eax, eax
 cmp dword [%$on], 0
 jne .out
 lea rax, [r_still]
.out:
 leave_
endproc
proc settings_hidden
 extern cfg_int
 begin
 lw rcx, "general.replace_taskbar"
 call_ cfg_int, _, 1
 lea rbx, [r_reserve]
 lea rcx, [r_above]
 test eax, eax
 cmovz rbx, rcx
 lw rcx, "bar.hide"
 call cfg_get
 test rax, rax
 jz .out
 mov rsi, rax
 lw rdx, "covered"
 call_ wsame, rsi
 lea rcx, [r_covered]
 test eax, eax
 cmovnz rbx, rcx
 lw rdx, "always"
 call_ wsame, rsi
 lea rcx, [r_always]
 test eax, eax
 cmovnz rbx, rcx
.out:
 mov rax, rbx
 leave_
endproc
settings_agents:
 lea rax, [r_agents]
 lea rdx, [r_no_agents]
 cmp dword [ai_t3], 0
 cmovl rax, rdx
 ret
settings_denied:
 lea rax, [r_denied]
 xor edx, edx
 cmp dword [notes_denied], 0
 cmove rax, rdx
 ret
proc settings_clips
 begin
 lw rcx, "feeds.clipboard"
 call_ cfg_int, _, 1
 lea rdx, [r_no_clips]
 test eax, eax
 lea rax, [r_clips]
 cmovz rax, rdx
 leave_
endproc
