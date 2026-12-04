"""Composite the GroupBeacon UI (name bubbles + edge arrows) onto a scene image.

Used for CurseForge / README preview images. The scene itself is an AI-generated
illustration (no real game assets); the overlay mimics what the addon draws.

    python tools/make_screenshot.py scene.png layout.json out.png

layout.json:
  {"ui": 2.0,
   "bubbles": [{"x": 640, "y": 300, "name": "Тарвин", "cls": "WARRIOR",
                "dist": 18, "hp": 0.8, "raid": 1, "leader": true, "dead": false}],
   "edges":   [{"angle": 150, "cls": "PALADIN"}]}   # degrees, + = left, 0 = ahead
x/y is the point above the character's head where the bubble tail ends.
Needs Pillow.
"""
import json
import math
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SS = 4  # supersampling for every sprite

CLASS = {  # RAID_CLASS_COLORS
    "WARRIOR": (0.78, 0.61, 0.43), "PALADIN": (0.96, 0.55, 0.73),
    "HUNTER": (0.67, 0.83, 0.45), "ROGUE": (1.00, 0.96, 0.41),
    "PRIEST": (1.00, 1.00, 1.00), "SHAMAN": (0.00, 0.44, 0.87),
    "MAGE": (0.25, 0.78, 0.92), "WARLOCK": (0.53, 0.53, 0.93),
    "DRUID": (1.00, 0.49, 0.04), "DEATHKNIGHT": (0.77, 0.12, 0.23),
}
FONT_NAME = "/System/Library/Fonts/Supplemental/Georgia Bold.ttf"
FONT_DIST = "/System/Library/Fonts/Supplemental/Trebuchet MS Bold.ttf"


def rgb(c, a=1.0):
    return tuple(int(round(v * 255)) for v in c) + (int(round(a * 255)),)


def dist_color(d):
    if d is None:
        return (0.45, 1, 0.45)
    return (1, 0.45, 0.35) if d > 80 else (1, 0.85, 0.3) if d > 35 else (0.45, 1, 0.45)


def glow_sprite(size, color, alpha):
    """Soft radial glow like Media/Glow.tga."""
    s = max(2, int(size))
    img = Image.new("RGBA", (s, s))
    px = img.load()
    for y in range(s):
        for x in range(s):
            d = math.hypot(x + .5 - s / 2, y + .5 - s / 2) / (s / 2)
            a = max(0.0, 1 - d) ** 1.6 * alpha
            px[x, y] = rgb(color, a)
    return img


def class_glyph(d, cx, cy, r, cls):
    """Very simple class emblem (stand-in for the in-game class circle icons)."""
    ink = (20, 14, 10, 235)
    w = max(2, int(r * .16))
    if cls == "WARRIOR":       # crossed swords
        for sgn in (-1, 1):
            d.line([(cx - .55 * r * sgn, cy + .55 * r), (cx + .5 * r * sgn, cy - .55 * r)], fill=ink, width=w)
            d.line([(cx - .62 * r * sgn + .2 * r * sgn, cy + .2 * r), (cx - .2 * r * sgn, cy + .62 * r)], fill=ink, width=w)
    elif cls == "MAGE":        # four-point star
        k = .2 * r
        d.polygon([(cx, cy - .7 * r), (cx + k, cy - k), (cx + .7 * r, cy), (cx + k, cy + k),
                   (cx, cy + .7 * r), (cx - k, cy + k), (cx - .7 * r, cy), (cx - k, cy - k)], fill=ink)
    elif cls == "PRIEST":      # cross
        d.rectangle([cx - .12 * r, cy - .65 * r, cx + .12 * r, cy + .65 * r], fill=ink)
        d.rectangle([cx - .45 * r, cy - .35 * r, cx + .45 * r, cy - .12 * r], fill=ink)
    elif cls == "HUNTER":      # arrow
        d.line([(cx - .55 * r, cy + .55 * r), (cx + .35 * r, cy - .35 * r)], fill=ink, width=w)
        d.polygon([(cx + .6 * r, cy - .6 * r), (cx + .1 * r, cy - .45 * r), (cx + .45 * r, cy - .1 * r)], fill=ink)
    elif cls == "PALADIN":     # sun
        d.ellipse([cx - .28 * r, cy - .28 * r, cx + .28 * r, cy + .28 * r], fill=ink)
        for i in range(8):
            a = i * math.pi / 4
            d.line([(cx + .4 * r * math.cos(a), cy + .4 * r * math.sin(a)),
                    (cx + .68 * r * math.cos(a), cy + .68 * r * math.sin(a))], fill=ink, width=w)
    elif cls == "ROGUE":       # dagger
        d.polygon([(cx, cy - .7 * r), (cx + .14 * r, cy + .15 * r), (cx - .14 * r, cy + .15 * r)], fill=ink)
        d.rectangle([cx - .4 * r, cy + .15 * r, cx + .4 * r, cy + .28 * r], fill=ink)
        d.rectangle([cx - .08 * r, cy + .28 * r, cx + .08 * r, cy + .65 * r], fill=ink)
    else:                      # leaf / generic
        d.ellipse([cx - .3 * r, cy - .6 * r, cx + .3 * r, cy + .6 * r], fill=ink)


def badge_sprite(size, cls, dim=False):
    """Black halo + class icon circle + coloured ring (ns.CreateClassBadge)."""
    color = CLASS[cls]
    total = int(size * 1.35) + 2
    big = total * SS
    img = Image.new("RGBA", (big, big))
    img.alpha_composite(glow_sprite(big, (0, 0, 0), .9))
    d = ImageDraw.Draw(img)
    c = big / 2
    r = size * SS / 2
    # icon: radial gradient in class colour (light centre, darker edge)
    for i in range(int(r), 0, -1):
        t = i / r
        col = tuple(min(1, v * (1.15 - .55 * t) + .12 * (1 - t)) for v in color)
        if dim:
            g = sum(col) / 3 * .6
            col = (g, g, g)
        d.ellipse([c - i, c - i, c + i, c + i], fill=rgb(col))
    class_glyph(d, c, c, r, cls)
    # ring (Media/Ring.tga tinted with the class colour)
    ring_r = size * 1.3 * SS / 2
    ring_col = tuple(v * .5 for v in color) if dim else color
    d.ellipse([c - ring_r, c - ring_r, c + ring_r, c + ring_r], outline=rgb(ring_col), width=int(ring_r * .2))
    return img.resize((total, total), Image.LANCZOS)


def arrow_sprite(size, color, angle):
    """Media/Arrow.tga rotated by angle (radians, + = counter-clockwise)."""
    s = int(size) * SS
    img = Image.new("RGBA", (s, s))
    pts = [(.5, .06), (.90, .90), (.5, .70), (.10, .90)]
    ImageDraw.Draw(img).polygon([(u * s, v * s) for u, v in pts], fill=rgb(color))
    img = img.rotate(math.degrees(angle), resample=Image.BICUBIC, expand=False)
    return img.resize((int(size), int(size)), Image.LANCZOS)


def raid_star(size):
    s = int(size) * SS
    img = Image.new("RGBA", (s, s))
    d = ImageDraw.Draw(img)
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = s * (.48 if i % 2 == 0 else .2)
        pts.append((s / 2 + rr * math.cos(a), s / 2 + rr * math.sin(a)))
    d.polygon(pts, fill=(255, 220, 40, 255), outline=(120, 80, 0, 255), width=SS * 2)
    return img.resize((int(size), int(size)), Image.LANCZOS)


def crown(size):
    s = int(size) * SS
    img = Image.new("RGBA", (s, s))
    d = ImageDraw.Draw(img)
    d.polygon([(.08 * s, .85 * s), (.08 * s, .3 * s), (.3 * s, .55 * s), (.5 * s, .15 * s),
               (.7 * s, .55 * s), (.92 * s, .3 * s), (.92 * s, .85 * s)],
              fill=(255, 205, 60, 255), outline=(110, 70, 0, 255), width=SS * 2)
    return img.resize((int(size), int(size)), Image.LANCZOS)


def paste_center(canvas, sprite, x, y):
    canvas.alpha_composite(sprite, (int(round(x - sprite.width / 2)), int(round(y - sprite.height / 2))))


def text(canvas, x, y, s, font, color, anchor="lm", shadow=1):
    d = ImageDraw.Draw(canvas)
    d.text((x + shadow, y + shadow), s, font=font, fill=(0, 0, 0, 255), anchor=anchor)
    d.text((x, y), s, font=font, fill=rgb(color), anchor=anchor)


def bubble(canvas, b, u, yd):
    cls = b["cls"]
    dead = b.get("dead", False)
    color = tuple(v * .5 for v in CLASS[cls]) if dead else CLASS[cls]
    f_name = ImageFont.truetype(FONT_NAME, int(13 * u))
    f_dist = ImageFont.truetype(FONT_DIST, int(11 * u))
    hp = None if dead else b.get("hp", 1.0)
    h = (30 if hp is not None else 22) * u
    row = (4 if hp is not None else 0) * u   # text row above the health bar
    x = 22 * u
    has_raid = b.get("raid") is not None
    if has_raid:
        x += (16 + 3) * u
    name_w = f_name.getlength(b["name"])
    if dead:
        dist_s, dcol = b.get("deadText", "мёртв"), (0.9, 0.3, 0.3)
    else:
        dist_s, dcol = f'{b["dist"]} {yd}', dist_color(b["dist"])
    dist_w = f_dist.getlength(dist_s)
    w = max(40 * u, x + name_w + 6 * u + dist_w + 8 * u)
    tail_h = 8 * u - 3 * u
    left = b["x"] - w / 2
    top = b["y"] - tail_h - h
    # pulsing glow (frozen at a nice moment)
    g = glow_sprite(int(w + 36 * u), color, .55).resize((int(w + 36 * u), int(h + 30 * u)))
    canvas.alpha_composite(g, (int(left - 18 * u), int(top - 14 * u)))
    # tooltip-style box
    box = Image.new("RGBA", canvas.size)
    d = ImageDraw.Draw(box)
    d.rounded_rectangle([left, top, left + w, top + h], radius=4 * u, fill=(10, 10, 18, 217),
                        outline=rgb(color), width=max(2, int(1.6 * u)))
    # tail
    tx = b["x"]
    d.polygon([(tx - 6 * u, top + h - 1.5 * u), (tx + 6 * u, top + h - 1.5 * u), (tx, top + h + tail_h)],
              fill=rgb(color))
    canvas.alpha_composite(box)
    if hp is not None:   # health bar under the name (Blizzard's plate is hidden in game)
        d = ImageDraw.Draw(canvas)
        bx0, bx1, by1 = left + 20 * u, left + w - 6 * u, top + h - 5 * u
        d.rectangle([bx0, by1 - 5 * u, bx1, by1], fill=(0, 0, 0, 180))
        d.rectangle([bx0, by1 - 5 * u, bx0 + (bx1 - bx0) * hp, by1], fill=(51, 217, 77, 255))
    cy = top + h / 2
    paste_center(canvas, badge_sprite(24 * u, cls, dead), left + 4 * u, cy)
    cy -= row
    if b.get("leader"):
        paste_center(canvas, crown(12 * u), left + 4 * u, cy - 12 * u - 4 * u)
    tx = left + 22 * u
    if has_raid:
        paste_center(canvas, raid_star(16 * u), tx + 8 * u, cy)
        tx += 19 * u
    text(canvas, tx, cy, b["name"], f_name, color, shadow=max(1, int(u)))
    text(canvas, tx + name_w + 6 * u, cy + 1, dist_s, f_dist, dcol, shadow=max(1, int(u)))


def edge(canvas, e, u):
    """Pointers.lua: badge on the screen edge, small arrow orbiting it."""
    W, H = canvas.size
    a = math.radians(e["angle"])
    ARROW, EDGE = 34 * u, 40 * u
    hw, hh = W / 2 - EDGE, H / 2 - EDGE
    dx, dy = -math.sin(a), math.cos(a)
    t = min(hw / max(abs(dx), 1e-3), hh / max(abs(dy), 1e-3))
    x, y = W / 2 + dx * t, H / 2 - dy * t           # screen y grows downward
    color = CLASS[e["cls"]]
    paste_center(canvas, glow_sprite(ARROW * 2, color, .5), x, y)
    paste_center(canvas, badge_sprite(ARROW, e["cls"], e.get("dead", False)), x, y)
    orbit = ARROW * .88
    ax, ay = x + dx * orbit, y - dy * orbit
    shadow = arrow_sprite(ARROW * .7, (0, 0, 0), a)
    shadow.putalpha(shadow.getchannel("A").point(lambda v: int(v * .85)))
    paste_center(canvas, shadow, ax, ay)
    paste_center(canvas, arrow_sprite(ARROW * .55, color, a), ax, ay)


def main(scene, layout, out):
    canvas = Image.open(scene).convert("RGBA")
    cfg = json.load(open(layout, encoding="utf-8"))
    u = cfg.get("ui", canvas.height / 768 * 1.4)
    yd = cfg.get("yd", "ярд")
    for b in cfg.get("bubbles", []):
        bubble(canvas, b, u, yd)
    for e in cfg.get("edges", []):
        edge(canvas, e, u)
    if cfg.get("caption"):
        f = ImageFont.truetype(FONT_NAME, int(15 * u))
        text(canvas, 16 * u, canvas.height - 16 * u, cfg["caption"], f, (1, .85, .45), anchor="ls", shadow=2)
    canvas.convert("RGB").save(out, optimize=True, quality=92)


if __name__ == "__main__":
    main(*sys.argv[1:4])
