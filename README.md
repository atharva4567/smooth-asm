# Smooth in assembly

A shell for Windows 11 in one file of about 415 KB, written by hand in x86-64 assembly: a floating bar of glass islands, and one pill
that grows into whatever you need. It takes the place of the taskbar and has its own Start menu, window switcher and quick settings.

## Install

1. **[Download smooth-asm.exe](https://github.com/atharva4567/smooth-asm/releases/latest/download/smooth-asm.exe)** and put it in a folder where it can stay.
2. Double-click it. That's it: the bar is there, and the Windows taskbar is hidden for as long as it runs.

You need Windows 11, 64-bit, and nothing else.

**Windows warns about an unknown publisher?** The file is not signed. If you would rather not run it, [build it yourself](#build-it-yourself).

## Use

- **Arrange:** drag the islands and the app icons. The Start icon moves the whole island of apps.
- **Settings:** right-click the bar. To have it every time you sign in, switch on *Start with Windows* there.
- **Keys:** it leaves the Windows key, Alt+Tab, Win+V and the volume keys alone until you switch them on in the settings.

| Command | What it does |
|---|---|
| `.\smooth-asm.exe --quit` | Ends it, and the taskbar comes back |
| `.\smooth-asm.exe --restore` | Brings the taskbar back, if it is ever missing |

To remove it, end it and delete the file. It keeps its settings in `%LOCALAPPDATA%\SmoothAsm`.

It is young, so expect rough edges. Compared to the original it has no updates, languages other than English, screen readers, more than
one screen, bar at the top, magnified icons, or connecting to Claude Code from the settings.

## Build it yourself

You need [NASM](https://www.nasm.us) 2.16, MinGW-w64 (`gcc`, `ld`, `windres` and `dlltool` in the path) and Python 3.

```
python tools\build.py              makes build\smooth-asm.exe
python tools\build.py --tests      makes build\tests.exe
```

## Licence

[GNU GPL, version 3](LICENSE). Based on [Smooth](https://github.com/fursonek/smooth) by fursonek, rewritten in assembly in December 2026
by way of [a version in Blood](https://github.com/atharva4567/smooth-blood).
Weather data by [Open-Meteo](https://open-meteo.com), CC BY 4.0.
