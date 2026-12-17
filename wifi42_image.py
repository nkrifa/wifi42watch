#!/usr/bin/env python3
# Convertit une image PNG (un personnage sur fond uni) en pixels pour l'animation "duel avec ton image".
# usage : wifi42_image.py image.png [hauteur en pixels, 14 par defaut]
# ecrit wifi42_image.txt a cote du script : une ligne par rangee de pixels, "rrggbb" ou "......" (transparent)
import sys, os, zlib, struct

def load(path):
    d = open(path, "rb").read(); pos = 8; idat = b""
    while pos < len(d):
        l = struct.unpack(">I", d[pos:pos + 4])[0]; t = d[pos + 4:pos + 8]; c = d[pos + 8:pos + 8 + l]
        if t == b"IHDR": w, h, bd, ct = struct.unpack(">IIBB", c[:10])
        if t == b"IDAT": idat += c
        pos += 12 + l
    bpp = {6: 4, 2: 3}[ct]; raw = zlib.decompress(idat); st = w * bpp; prev = bytearray(st); i = 0; px = []
    for y in range(h):
        f = raw[i]; i += 1; L = bytearray(raw[i:i + st]); i += st
        for x in range(st):
            a = L[x - bpp] if x >= bpp else 0; b = prev[x]; c = prev[x - bpp] if x >= bpp else 0
            if f == 1: L[x] = (L[x] + a) & 255
            elif f == 2: L[x] = (L[x] + b) & 255
            elif f == 3: L[x] = (L[x] + ((a + b) >> 1)) & 255
            elif f == 4:
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                L[x] = (L[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        px.append([tuple(L[x * bpp:x * bpp + 3]) for x in range(w)]); prev = L
    return w, h, px

w, h, P = load(sys.argv[1]); TH = int(sys.argv[2]) if len(sys.argv) > 2 else 14
bg = P[h // 2][w - 4]                                   # couleur du fond (bord droit)
near = lambda p, q: sum(abs(p[i] - q[i]) for i in range(3)) < 40
T = [[False] * w for _ in range(h)]                     # True = fond (transparent)
st = [(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)]
seen = set()
while st:
    x, y = st.pop()
    if (x, y) in seen or not (0 <= x < w and 0 <= y < h): continue
    seen.add((x, y))
    if not near(P[y][x], bg): continue
    T[y][x] = True; st += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
for y in range(h):                                      # bandeau sombre d'une capture d'ecran, au bord gauche
    for x in range(min(12, w)):
        if max(P[y][x]) < 45: T[y][x] = True
ys = [y for y in range(h) if not all(T[y])]; xs = [x for x in range(w) if not all(T[y][x] for y in range(h))]
y0, y1, x0, x1 = ys[0], ys[-1] + 1, xs[0], xs[-1] + 1
cell = (y1 - y0) / TH; TW = round((x1 - x0) / cell); out = []
for r in range(TH):
    row = []
    for c in range(TW):
        ya = min(h - 1, int(y0 + r * cell)); yb = min(h, max(ya + 1, int(y0 + (r + 1) * cell)))
        xa = min(w - 1, int(x0 + c * cell)); xb = min(w, max(xa + 1, int(x0 + (c + 1) * cell)))
        pts = [P[y][x] for y in range(ya, yb) for x in range(xa, xb) if not T[y][x]]
        if len(pts) < 0.4 * (yb - ya) * (xb - xa): row.append("......"); continue
        row.append("%02x%02x%02x" % tuple(sum(p[i] for p in pts) // len(pts) for i in range(3)))
    out.append(" ".join(row))
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "wifi42_image.txt"), "w").write("\n".join(out) + "\n")
print("%d x %d pixels -> wifi42_image.txt" % (TW, TH))
