"""Builds smooth-asm: `python tools/build.py [--tests] [--debug]`. Needs NASM and the linker and windres of MinGW-w64."""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build"  # each copy of the tree has its own
LIBS = "kernel32 user32 gdi32 ole32 oleaut32 shell32 shlwapi advapi32 d2d1 dwrite d3d11 dwmapi shcore runtimeobject propsys iphlpapi wlanapi secur32 powrprof ntdll dxva2 winhttp crypt32 comctl32 msimg32 uuid".split()


def run(*args):
    done = subprocess.run([str(a) for a in args], cwd=ROOT, capture_output=True, text=True)
    if done.returncode or done.stderr.strip():
        sys.exit("\n".join((done.stdout + done.stderr).splitlines()[:40]))


def make(src):
    obj = OUT / (src.stem + ".o")
    deps = [src, ROOT / "src" / "macros.inc", ROOT / "src" / "win.inc", *(ROOT / "src").glob("*.inc")]
    if not obj.exists() or obj.stat().st_mtime < max(d.stat().st_mtime for d in deps):
        run("nasm", "-f", "win64", "-Isrc/", "-w+error=label-orphan", src.relative_to(ROOT).as_posix(), "-o", obj.relative_to(ROOT).as_posix())
    return obj


def main():
    OUT.mkdir(exist_ok=True)
    tests = "--tests" in sys.argv
    parts = sorted((ROOT / "src").glob("*.asm"))
    if tests:
        parts = [p for p in parts if p.stem in ("base", "number", "calc", "search", "guids")] + [ROOT / "tests" / "tests.asm"]
    with ThreadPoolExecutor() as pool:
        objs = list(pool.map(make, parts))
    exe = OUT / ("tests.exe" if tests else "smooth-asm.exe")
    extra = []
    if not tests:
        run("windres", "res/smooth.rc", "-O", "coff", "-o", "build/smooth.res.o")
        # MinGW has no import library for this one.
        run("dlltool", "-m", "i386:x86-64", "-d", "res/coremessaging.def", "-l", "build/libcoremessaging.a")
        extra = [OUT / "smooth.res.o", OUT / "libcoremessaging.a"]
    run("ld", "-m", "i386pep", "--subsystem", "console" if tests else "windows", "-e", "start", "--gc-sections", *([] if "--debug" in sys.argv else ["-s"]), "--dynamicbase", "--nxcompat",
        "--high-entropy-va", "-o", exe, *objs, *extra, "-L/mingw/x86_64-w64-mingw32/lib", f"-L{lib_dir()}", *[f"-l{x}" for x in LIBS])
    lines = sum(len(p.read_text(encoding="utf-8").splitlines()) for p in parts if p.stem != "guids")
    print(f"{exe} {exe.stat().st_size / 1024:.1f} KB from {lines} lines")


def lib_dir():
    where = subprocess.run(["gcc", "-print-file-name=libkernel32.a"], capture_output=True, text=True).stdout.strip()
    return Path(where).parent.as_posix()


main()
