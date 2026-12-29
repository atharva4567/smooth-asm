"""Builds and runs the tests of the network: `python tools/net_tests.py [--look]`. First `python tools/build.py`: it uses its objects."""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build"
LIBS = "kernel32 user32 gdi32 ole32 oleaut32 shell32 shlwapi advapi32 d2d1 dwrite d3d11 dwmapi shcore runtimeobject propsys iphlpapi wlanapi secur32 powrprof ntdll dxva2 winhttp crypt32 comctl32 msimg32 uuid".split()


def run(*args):
    if subprocess.run([str(a) for a in args], cwd=ROOT).returncode:
        sys.exit(1)


run("nasm", "-f", "win64", "-Isrc/", "tests/net_tests.asm", "-o", "build/net_tests.obj")
objs = [OUT / (p.stem + ".o") for p in sorted((ROOT / "src").glob("*.asm")) if p.stem != "main"]
lib = Path(subprocess.run(["gcc", "-print-file-name=libkernel32.a"], capture_output=True, text=True).stdout.strip()).parent.as_posix()
run("ld", "-m", "i386pep", "--subsystem", "console", "-e", "start", "--gc-sections", "-o", OUT / "net_tests.exe", OUT / "net_tests.obj", *objs, OUT / "libcoremessaging.a", f"-L{lib}", *[f"-l{x}" for x in LIBS])
sys.exit(subprocess.run([OUT / "net_tests.exe", *sys.argv[1:]], timeout=60).returncode)
