"""Writes src/win.inc and src/guids.asm from the bindings of the Blood version.

    python tools/bindings.py ../smooth/blood/win/gen.blood

Only numbers are taken over: constants, places in method tables, places of fields, GUIDs.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASIC = {"u8": 1, "i8": 1, "u16": 2, "i16": 2, "u32": 4, "i32": 4, "f32": 4, "u64": 8, "i64": 8, "f64": 8, "Guid": 16}


def main():
    text = Path(sys.argv[1]).read_text(encoding="utf-8")
    out = ["; Written by tools/bindings.py. Do not change it by hand.", "%ifndef WIN_INC", "%define WIN_INC"]
    guids = ["; Written by tools/bindings.py. Do not change it by hand.", "section .rdata align=8"]
    structs = {}
    for name, body in re.findall(r"pub struct (\w+) \{ (.*) \}", text):
        structs[name] = re.findall(r"pub (\w+): (\[\w+; \d+\]|\w+)", body)

    def layout(name):
        at, align, places = 0, 1, []
        for field, kind in structs[name]:
            many = re.match(r"\[(\w+); (\d+)\]", kind)
            one, n = (many.group(1), int(many.group(2))) if many else (kind, 1)
            if one == "Guid":
                size, al = 16, 4
            elif one in BASIC:
                size = al = BASIC[one]
            else:
                size, al, _ = layout(one)
            at = (at + al - 1) // al * al
            places.append((field, at))
            at += size * n
            align = max(align, al)
        return (at + align - 1) // align * align, align, places

    for name in structs:
        try:
            size, _, places = layout(name)
        except KeyError:
            continue
        out.append(f"{name}_size equ {size}")
        out += [f"{name}.{f} equ {at}" for f, at in places]
    known = set()
    for name, kind, value in re.findall(r"^pub const (\w+): (\w+) = (-?(?:0x)?[0-9a-fA-F_]+)$", text, re.M):
        if kind not in ("f32", "f64"):
            out.append(f"{name} equ {value.replace('_', '')}")
            known.add(name)
    for name, a, b, c, d in re.findall(r"^pub const (\w+): Guid = Guid \{ a: (\w+), b: (\w+), c: (\w+), d: (\w+) \}", text, re.M):
        guids += [f"global {name}", f"{name}: dd {a}", f" dw {b},{c}", f" dq {d.replace('_', '')}"]
        out.append(f"extern {name}")
    for name, a, b, c, d, pid in re.findall(r"^pub const (\w+): (?:PROPERTYKEY|DEVPROPKEY) = \w+ \{ fmtid: Guid \{ a: (\w+), b: (\w+), c: (\w+), d: (\w+) \}, pid: (\d+) \}", text, re.M):
        guids += [f"global {name}", f"{name}: dd {a}", f" dw {b},{c}", f" dq {d.replace('_', '')}", f" dd {pid}"]
        out.append(f"extern {name}")
    done = set()
    for face, method, body in re.findall(r"^pub fn (\w+)\.(\w+)\(this(.*(?:\n    .*)*)", text, re.M):
        slot = re.search(r"slot\(this\.p, (\d+)\)", body)
        if slot and not method.endswith("_raw") and (face, method) not in done:
            done.add((face, method))
            out.append(f"{face}.{method} equ {int(slot.group(1)) * 8}")
    out.append("%endif")
    (ROOT / "src" / "win.inc").write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    (ROOT / "src" / "guids.asm").write_text("\n".join(guids) + "\n", encoding="utf-8", newline="\n")
    print(len(structs), "structures,", len(known), "numbers,", len(done), "methods")


main()
