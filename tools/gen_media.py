# Generates white RGBA TGA textures (tinted in-game with SetVertexColor).
import struct, sys, math
out = sys.argv[1]
SS = 4  # supersampling

def write_tga(path, w, h, alpha_fn):
    px = bytearray()
    for y in range(h):              # top-left origin (descriptor 0x28)
        for x in range(w):
            a = 0.0
            for sy in range(SS):
                for sx in range(SS):
                    a += alpha_fn((x + (sx + .5) / SS) / w, (y + (sy + .5) / SS) / h)
            a = max(0.0, min(1.0, a / (SS * SS)))
            px += bytes((255, 255, 255, int(round(a * 255))))
    hdr = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x28)
    open(path, 'wb').write(hdr + px)

def in_poly(u, v, pts):
    inside = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]; xj, yj = pts[j]
        if (yi > v) != (yj > v) and u < (xj - xi) * (v - yi) / (yj - yi) + xi:
            inside = not inside
        j = i
    return 1.0 if inside else 0.0

# Arrow pointing up (navigation-style chevron arrow).
arrow = [(.5, .06), (.90, .90), (.5, .70), (.10, .90)]
write_tga(f'{out}/Arrow.tga', 64, 64, lambda u, v: in_poly(u, v, arrow))
# Speech-bubble tail pointing down.
tail = [(.15, 0), (.85, 0), (.5, .95)]
write_tga(f'{out}/Tail.tga', 32, 16, lambda u, v: in_poly(u, v, tail))
# Soft round glow / dot.
def glow(u, v):
    d = math.hypot(u - .5, v - .5) / .5
    return max(0.0, 1 - d) ** 1.6
write_tga(f'{out}/Glow.tga', 64, 64, glow)
# Ring used behind the compass arrow.
def ring(u, v):
    d = math.hypot(u - .5, v - .5)
    return 1.0 if .40 < d < .47 else 0.0
write_tga(f'{out}/Ring.tga', 64, 64, ring)

# Solid disc for the radar and its markers.
write_tga(f'{out}/Disc.tga', 128, 128, lambda u, v: float(math.hypot(u - .5, v - .5) <= .495))
