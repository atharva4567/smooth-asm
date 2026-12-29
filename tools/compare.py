"""How far two PNG files are from each other: `python tools/compare.py a.png b.png [x y w h x2 y2]`.
With numbers, only a part of the first against the same size of the second. Needs nothing but Python."""
import struct
import sys
import zlib


def load(path):
    data = open(path, "rb").read()
    at, body = 8, b""
    while at < len(data):
        n, kind = struct.unpack(">I4s", data[at:at + 8])
        part = data[at + 8:at + 8 + n]
        if kind == b"IHDR":
            w, h, depth, colour = struct.unpack(">IIBB", part[:10])
        elif kind == b"IDAT":
            body += part
        at += 12 + n
    bpp = {2: 3, 6: 4}[colour]
    raw, row, rows = zlib.decompress(body), w * bpp, []
    last = bytearray(row)
    for y in range(h):
        kind, line = raw[y * (row + 1)], bytearray(raw[y * (row + 1) + 1:(y + 1) * (row + 1)])
        for i in range(row):
            a = line[i - bpp] if i >= bpp else 0
            b, c = last[i], last[i - bpp] if i >= bpp else 0
            if kind == 1: line[i] = line[i] + a & 255
            elif kind == 2: line[i] = line[i] + b & 255
            elif kind == 3: line[i] = line[i] + (a + b) // 2 & 255
            elif kind == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[i] = line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c) & 255
        rows.append(line)
        last = line
    return w, h, bpp, rows


def main():
    (w, h, na, a), (w2, h2, nb, b) = load(sys.argv[1]), load(sys.argv[2])
    x, y, cw, ch, x2, y2 = map(int, sys.argv[3:9]) if len(sys.argv) > 8 else (0, 0, w, h, 0, 0)
    if len(sys.argv) <= 8 and (w, h) != (w2, h2):
        sys.exit(f"sizes differ: {w}x{h} and {w2}x{h2}")
    other = most = total = 0
    box = [cw, ch, -1, -1]
    for j in range(ch):
        for i in range(cw):
            d = max(abs(a[y + j][(x + i) * na + c] - b[y2 + j][(x2 + i) * nb + c]) for c in range(3))
            total += d
            most = max(most, d)
            if d > 2:
                other += 1
                box = [min(box[0], i), min(box[1], j), max(box[2], i), max(box[3], j)]
    print(f"{cw * ch} pixels, {other} differ by more than 2, at most by {most}, {total / (cw * ch):.4f} on average", f"within {box}" if other else "")


main()
