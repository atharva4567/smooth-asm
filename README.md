# Smooth in assembly

A shell for Windows 11, written by hand in x86-64 assembly: a floating bar of glass islands, and one pill that grows into whatever
you need. It takes the place of the taskbar and has its own Start menu, window switcher and quick settings.

One file of about 410 KB, no C runtime, nothing to install. It is young: expect rough edges.

## Building

You need Windows 11 on x64, [NASM](https://www.nasm.us) 2.16, MinGW-w64 (`gcc`, `ld`, `windres` and `dlltool` in the path) and Python 3.

```
python tools\build.py              makes build\smooth-asm.exe
python tools\build.py --tests      makes build\tests.exe
python tools\net_tests.py          the tests of the network, after the first of these
python tools\aligned.py            lists packed SSE operands that might not be aligned; silent when all is well
```

## Running

```
smooth-asm.exe                     hides the Windows taskbar for as long as it runs
smooth-asm.exe --quit              ends it, and the taskbar comes back
smooth-asm.exe --restore           brings the taskbar back, if it is ever missing
smooth-asm.exe --render home a.png draws a panel into a file, with a made-up day
```

A second, tiny process waits for the first one to end, so that the taskbar also comes back after a crash.

Taking over the Windows key, Alt+Tab, Win+V and the volume keys is off until you switch it on in the settings.

## Not there

Compared to the original: updates, languages other than English, screen readers, more than one screen, the bar at the top, magnified
icons, and connecting to Claude Code from the settings.

## Licence

[GNU GPL, version 3](LICENSE). Based on [Smooth](https://github.com/fursonek/smooth) by fursonek, rewritten in assembly in December 2026
by way of [a version in Blood](https://github.com/atharva4567/smooth-blood).
Weather data by [Open-Meteo](https://open-meteo.com), CC BY 4.0.
