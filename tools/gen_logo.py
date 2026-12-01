# Generates logo.png (400x400) for the CurseForge page. Pure Python, no deps.
import zlib, struct, math, sys
W = H = 400
out = sys.argv[1]

def in_poly(u, v, pts):
    inside = False; j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]; xj, yj = pts[j]
        if (yi > v) != (yj > v) and u < (xj - xi) * (v - yi) / (yj - yi) + xi:
            inside = not inside
        j = i
    return inside

def rot(pts, cx, cy, a, s):
    c, si = math.cos(a), math.sin(a)
    return [(cx + (x * c - y * si) * s, cy + (x * si + y * c) * s) for x, y in pts]

ARROW = [(0, -1), (0.8, 0.8), (0, 0.4), (-0.8, 0.8)]
main_arrow = rot(ARROW, 200, 205, 0, 70)
allies = [  # (angle on orbit, class colour)
    (math.radians(-35), (0.25, 0.78, 0.92)),
    (math.radians(95), (0.96, 0.55, 0.73)),
    (math.radians(215), (0.67, 0.83, 0.45)),
]
ORBIT = 150

def shade(x, y):
    # background: deep night blue with a soft vignette
    d = math.hypot(x - 200, y - 200) / 283
    r, g, b = 0.05 + 0.06 * (1 - d), 0.07 + 0.09 * (1 - d), 0.12 + 0.14 * (1 - d)
    def over(cr, cg, cb, a):
        nonlocal r, g, b
        r, g, b = r * (1 - a) + cr * a, g * (1 - a) + cg * a, b * (1 - a) + cb * a
    dc = math.hypot(x - 200, y - 200)
    # central glow + ring
    over(0.4, 0.8, 1.0, max(0, 1 - dc / 150) ** 2 * 0.35)
    if 100 <= dc <= 114: over(0.4, 0.8, 1.0, 1)
    # allies on the orbit: class-coloured discs with a ring and a pointer outward
    for ang, (cr, cg, cb) in allies:
        ax, ay = 200 + math.cos(ang) * ORBIT, 200 + math.sin(ang) * ORBIT
        da = math.hypot(x - ax, y - ay)
        over(cr, cg, cb, max(0, 1 - da / 60) ** 2 * 0.5)
        if da <= 30: over(0.08, 0.08, 0.12, 1)
        if da <= 22: over(cr * 0.85, cg * 0.85, cb * 0.85, 1)
        if 26 <= da <= 32: over(cr, cg, cb, 1)
        tip = rot(ARROW, ax + math.cos(ang) * 44, ay + math.sin(ang) * 44, ang + math.pi / 2, 12)
        if in_poly(x, y, tip): over(cr, cg, cb, 1)
    if in_poly(x, y, main_arrow): over(1, 1, 1, 1)
    return r, g, b

SS = 3
rows = bytearray()
for y in range(H):
    rows.append(0)
    for x in range(W):
        acc = [0, 0, 0]
        for sy in range(SS):
            for sx in range(SS):
                c = shade(x + (sx + .5) / SS, y + (sy + .5) / SS)
                for i in range(3): acc[i] += c[i]
        rows += bytes(int(max(0, min(1, v / (SS * SS))) * 255) for v in acc)

def chunk(t, d):
    return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', W, H, 8, 2, 0, 0, 0)) \
    + chunk(b'IDAT', zlib.compress(bytes(rows), 9)) + chunk(b'IEND', b'')
open(out, 'wb').write(png)
