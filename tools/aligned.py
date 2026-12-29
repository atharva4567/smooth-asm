"""Lists packed SSE instructions that read memory: those need an address that is a multiple of 16.
`python tools/aligned.py`; `movups` and the instructions for a single number are fine anywhere."""
import re
from pathlib import Path

PACKED = re.compile(r"^\s*(?!mov[ul]p|movd|movq|movs|pextr|pinsr|push|pop|p_|proc)([a-z0-9]+ps|[a-z0-9]+pd|p[a-z]+[bwdq]|cvt[a-z0-9]*p[a-z0-9]*)\s+xmm\d+\s*,\s*\[", re.I)
for f in sorted((Path(__file__).resolve().parent.parent / "src").glob("*.asm")):
    for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
        if PACKED.match(line):
            print(f"{f.name}:{n}:{line}")
