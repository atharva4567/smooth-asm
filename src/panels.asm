; The panels by name, for pictures: name, panel, what fills it with the made-up day (or 0).
%include "macros.inc"
%include "panel.inc"
%macro view_ 3
extern panel_%2
[section .rdata]
align 2
%%n: dw __utf16__(%1), 0
__?SECT?__
%ifidn %3, 0
 dq %%n, panel_%2, 0
%else
extern %3
 dq %%n, panel_%2, %3
%endif
%endmacro
section .data
align 8
global views
views:
; one line for each: view_ "name", panel, procedure or 0
 view_ "windows", windows, windows_demo
 view_ "switcher", switcher, switcher_demo
 view_ "wifi", wifi, net_demo
 view_ "bluetooth", bluetooth, net_demo
 view_ "settings-general", settings, settings_demo_general
 view_ "settings-look", settings, settings_demo_look
 view_ "settings-bar", settings, settings_demo_bar
 view_ "settings-home", settings, settings_demo_home
 view_ "settings-search", settings, settings_demo_search
 view_ "settings-alerts", settings, settings_demo_alerts
 view_ "settings-keys", settings, settings_demo_keys
 view_ "settings-ai", settings, settings_demo_ai
 view_ "settings-feeds", settings, settings_demo_feeds
 view_ "settings-privacy", settings, settings_demo_privacy
 view_ "settings-about", settings, settings_demo_about
 view_ "welcome0", welcome, welcome_demo0
 view_ "welcome1", welcome, welcome_demo1
 view_ "welcome2", welcome, welcome_demo2
 view_ "widget-memory", memory, stats_demo
 view_ "widget-cpu", cpu, stats_demo
 view_ "widget-network", network, stats_demo
 view_ "widget-disk", disk, stats_demo
 view_ "widget-apps", apps, stats_demo
 view_ "widget-apps-more", apps, stats_narrow_demo
 view_ "widget-screentime", screentime, stats_demo
 view_ "quick", quick, quick_demo
 view_ "quick-power", power, quick_demo
 view_ "sound", sound, sound_demo
view_ "home", home, home_demo
view_ "month", home, month_demo
view_ "notes", home, home_notes_demo
view_ "code", code, code_demo
view_ "pill-idle", pill, pill_demo_idle
view_ "pill-music", pill, pill_demo_music
view_ "pill-volume", pill, pill_demo_volume
view_ "pill-timer", pill, pill_demo_timer
view_ "pill-next", pill, pill_demo_next
view_ "pill-agents", pill, pill_demo_agents
view_ "pill-code", pill, pill_demo_code
view_ "pill-toast", pill, pill_demo_toast
view_ "pill-shot", pill, pill_demo_shot
view_ "clips", clips, clips_demo
view_ "clips-pictures", clips, clips_demo_pictures
view_ "clips-search", clips, clips_demo_search
view_ "clips-empty", clips, clips_demo_empty
view_ "shot", shot, shot_demo
view_ "weather", weather, weather_demo
view_ "widget-github", github, github_demo
view_ "widget-ai", ai, ai_demo
view_ "widget-wallpaper", wallpaper, wallpaper_demo
 dq 0
; For pictures: a record with its picture. rcx: id or path, rdx: name → rax
proc demo_rec
extern alloc, icon
%include "model.inc"
 begin
 mov rsi, rcx
 mov rdi, rdx
 call_ alloc, REC_size
 mov rbx, rax
 mov [rbx + REC.id], rsi
 mov [rbx + REC.name], rdi
 call_ icon, rsi, 64
 mov [rbx + REC.pic], rax
 mov ecx, 1
 cmp rax, 1
 sbb ecx, -1
 mov [rbx + REC.state], rcx
 mov rax, rbx
 leave_
endproc
