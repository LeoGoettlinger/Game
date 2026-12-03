#!/usr/bin/env python3
"""
ChronoDeck — Procedural Asset Generator
Erstellt ALLE Grafiken (PNG) und Audio (WAV) des Spiels von Grund auf.
Keine externen Assets. Ausführen: python3 tools/generate_assets.py
"""
import math
import os
import random
import struct
import wave

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets", "textures")
AUD = os.path.join(ROOT, "assets", "audio")
os.makedirs(TEX, exist_ok=True)
os.makedirs(AUD, exist_ok=True)

# ---------------------------------------------------------------- Palette
VOID_DEEP = (10, 8, 26)
VOID = (24, 16, 52)
INDIGO = (52, 38, 110)
CYAN = (64, 224, 255)
TEAL = (45, 212, 191)
GOLD = (255, 199, 88)
CRIMSON = (255, 84, 112)
VIOLET = (167, 139, 250)
GREEN = (110, 231, 160)
WHITE = (240, 244, 255)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def vgrad(w, h, top, bottom):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=lerp(top, bottom, y / max(1, h - 1)))
    return img


def add_glow(img, cx, cy, radius, color, strength=120):
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    steps = 24
    for i in range(steps, 0, -1):
        r = radius * i / steps
        a = int(strength * (1 - i / steps) ** 2)
        gd.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color + (a,))
    img.alpha_composite(glow)


def stars(img, n, seed, max_y=None):
    rng = random.Random(seed)
    d = ImageDraw.Draw(img)
    w, h = img.size
    max_y = max_y or h
    for _ in range(n):
        x, y = rng.uniform(0, w), rng.uniform(0, max_y)
        r = rng.uniform(0.6, 2.2)
        a = rng.randint(60, 220)
        c = rng.choice([WHITE, CYAN, VIOLET, GOLD])
        d.ellipse([x - r, y - r, x + r, y + r], fill=c + (a,))


def vignette(img, strength=110):
    w, h = img.size
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    md.ellipse([-w * 0.25, -h * 0.25, w * 1.25, h * 1.25], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(w // 8))
    black = Image.new("RGBA", (w, h), (0, 0, 0, strength))
    img.paste(black, (0, 0), Image.eval(mask, lambda v: 255 - v))


# ---------------------------------------------------------------- Backgrounds
def background(name, seed, top, bottom, glow_color, glow_pos, horizon=True):
    w, h = 1920, 1080
    img = vgrad(w, h, top, bottom).convert("RGBA")
    rng = random.Random(seed)
    # Nebula blobs
    for _ in range(7):
        cx, cy = rng.uniform(0, w), rng.uniform(0, h * 0.7)
        r = rng.uniform(180, 520)
        c = rng.choice([INDIGO, VIOLET, (30, 60, 110)])
        add_glow(img, cx, cy, r, c, strength=rng.randint(40, 80))
    add_glow(img, glow_pos[0] * w, glow_pos[1] * h, 620, glow_color, strength=90)
    stars(img, 260, seed + 1)
    if horizon:
        d = ImageDraw.Draw(img)
        hy = int(h * 0.78)
        # distant clockwork skyline silhouette
        x = 0
        while x < w:
            bw = rng.randint(60, 200)
            bh = rng.randint(60, 260)
            d.rectangle([x, hy - bh, x + bw, hy], fill=(8, 6, 20, 200))
            if rng.random() < 0.5:
                d.ellipse([x + bw // 2 - 14, hy - bh - 14, x + bw // 2 + 14, hy - bh + 14],
                          fill=(8, 6, 20, 200))
            x += bw + rng.randint(10, 60)
        d.rectangle([0, hy, w, h], fill=(6, 4, 16, 235))
        # horizon glow line
        for i in range(6):
            d.line([(0, hy - i), (w, hy - i)], fill=glow_color + (int(60 - i * 9),))
    vignette(img)
    img.convert("RGB").save(os.path.join(TEX, name + ".png"))
    print("bg:", name)


def soft_particle():
    s = 64
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for i in range(16, 0, -1):
        r = i * 2
        a = int(255 * (1 - i / 16) ** 1.5)
        d.ellipse([s / 2 - r, s / 2 - r, s / 2 + r, s / 2 + r], fill=(255, 255, 255, a))
    img.save(os.path.join(TEX, "particle_soft.png"))
    print("particle")


# ---------------------------------------------------------------- Card frames
ARCHETYPES = {
    "physical": ((70, 90, 130), (30, 42, 66), (150, 190, 255)),
    "chrono": ((20, 110, 140), (10, 46, 66), CYAN),
    "paradox": ((110, 70, 170), (48, 26, 84), VIOLET),
    "void": ((140, 30, 60), (60, 12, 30), CRIMSON),
}


def card_frame(arch, upgraded=False):
    w, h = 512, 720
    base, dark, accent = ARCHETYPES[arch]
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    m = 10
    # outer body
    d.rounded_rectangle([m, m, w - m, h - m], radius=36, fill=dark + (255,),
                        outline=accent + (255,), width=6)
    # inner panel
    d.rounded_rectangle([m + 22, m + 22, w - m - 22, h - m - 22], radius=24,
                        fill=lerp(dark, base, 0.35) + (255,),
                        outline=accent + (140,), width=2)
    # art window
    d.rounded_rectangle([m + 40, m + 96, w - m - 40, m + 330], radius=18,
                        fill=lerp(dark, (0, 0, 0), 0.4) + (255,),
                        outline=accent + (200,), width=3)
    # corner gems
    for cx, cy in [(m + 44, m + 44), (w - m - 44, m + 44),
                   (m + 44, h - m - 44), (w - m - 44, h - m - 44)]:
        d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=accent + (255,))
        d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=(255, 255, 255, 220))
    # cost gem (top-left)
    d.ellipse([m + 18, m + 18, m + 86, m + 86], fill=accent + (255,),
              outline=(255, 255, 255, 255), width=3)
    if upgraded:
        # golden crown strip
        d.rounded_rectangle([m + 22, h - m - 64, w - m - 22, h - m - 22], radius=16,
                            fill=GOLD + (255,), outline=(255, 240, 200, 255), width=3)
    img.save(os.path.join(TEX, f"card_{arch}{'_up' if upgraded else ''}.png"))


# ---------------------------------------------------------------- Enemies
def gear(d, cx, cy, r, teeth, color, width=8):
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        x1, y1 = cx + (r - width) * math.cos(a), cy + (r - width) * math.sin(a)
        x2, y2 = cx + (r + width) * math.cos(a), cy + (r + width) * math.sin(a)
        d.line([x1, y1, x2, y2], fill=color, width=width)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=color, width=width)


def eye(d, cx, cy, r, color):
    d.ellipse([cx - r, cy - r * 0.8, cx + r, cy + r * 0.8], fill=(255, 255, 255, 255))
    d.ellipse([cx - r * 0.45, cy - r * 0.45, cx + r * 0.45, cy + r * 0.45], fill=color)
    d.ellipse([cx - r * 0.18, cy - r * 0.18, cx + r * 0.18, cy + r * 0.18], fill=(10, 10, 20, 255))


def enemy_sprite(name, kind, body, accent, dark):
    s = 512
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = s // 2, s // 2 + 20
    outline = (12, 10, 24, 255)

    if kind == "imp":
        # small horned imp with gear
        d.ellipse([cx - 90, cy - 70, cx + 90, cy + 110], fill=body, outline=outline, width=6)
        d.polygon([(cx - 70, cy - 60), (cx - 110, cy - 140), (cx - 30, cy - 80)], fill=accent, outline=outline)
        d.polygon([(cx + 70, cy - 60), (cx + 110, cy - 140), (cx + 30, cy - 80)], fill=accent, outline=outline)
        eye(d, cx - 38, cy - 10, 20, accent)
        eye(d, cx + 38, cy - 10, 20, accent)
        d.arc([cx - 30, cy + 30, cx + 30, cy + 70], 20, 160, fill=outline, width=6)
        gear(d, cx, cy + 150, 46, 8, accent, 10)
    elif kind == "golem":
        d.rounded_rectangle([cx - 130, cy - 120, cx + 130, cy + 150], radius=30,
                            fill=body, outline=outline, width=6)
        d.rectangle([cx - 130, cy - 30, cx + 130, cy + 10], fill=dark, outline=outline, width=4)
        d.rounded_rectangle([cx - 170, cy - 90, cx - 120, cy + 60], radius=20,
                            fill=body, outline=outline, width=6)
        d.rounded_rectangle([cx + 120, cy - 90, cx + 170, cy + 60], radius=20,
                            fill=body, outline=outline, width=6)
        eye(d, cx, cy - 70, 26, accent)
        gear(d, cx, cy + 70, 40, 8, accent, 9)
        for gx in (-90, 0, 90):
            d.ellipse([cx + gx - 10, cy + 120 - 10, cx + gx + 10, cy + 120 + 10], fill=accent)
    elif kind == "wraith":
        d.polygon([(cx - 100, cy + 160), (cx - 110, cy - 60), (cx, cy - 150),
                   (cx + 110, cy - 60), (cx + 100, cy + 160)], fill=body, outline=outline)
        for i in range(5):
            x = cx - 80 + i * 40
            d.polygon([(x - 18, cy + 160), (x + 18, cy + 160), (x, cy + 110)], fill=dark)
        eye(d, cx - 40, cy - 40, 22, accent)
        eye(d, cx + 40, cy - 40, 22, accent)
        d.ellipse([cx - 16, cy + 10, cx + 16, cy + 50], fill=outline)
        d.ellipse([cx - 140, cy - 120, cx - 60, cy - 40], fill=accent + (120,))
        d.ellipse([cx + 60, cy - 120, cx + 140, cy - 40], fill=accent + (120,))
    elif kind == "knight":
        d.rounded_rectangle([cx - 90, cy - 140, cx + 90, cy + 60], radius=40,
                            fill=body, outline=outline, width=6)
        d.polygon([(cx - 90, cy - 120), (cx, cy - 200), (cx + 90, cy - 120)], fill=dark, outline=outline)
        d.rectangle([cx - 90, cy - 60, cx + 90, cy - 30], fill=accent, outline=outline, width=4)
        eye(d, cx, cy - 90, 18, accent)
        d.rounded_rectangle([cx - 150, cy - 60, cx - 100, cy + 120], radius=24,
                            fill=dark, outline=outline, width=6)
        d.rounded_rectangle([cx + 100, cy - 60, cx + 150, cy + 120], radius=24,
                            fill=dark, outline=outline, width=6)
        d.polygon([(cx + 150, cy - 60), (cx + 230, cy - 140), (cx + 160, cy + 40)], fill=accent, outline=outline)
        gear(d, cx, cy + 30, 34, 8, accent, 8)
    elif kind == "spider":
        for side in (-1, 1):
            for i in range(4):
                y = cy - 60 + i * 50
                d.line([(cx + side * 60, y), (cx + side * 170, y + 40)], fill=dark, width=14)
                d.line([(cx + side * 170, y + 40), (cx + side * 200, y + 110)], fill=dark, width=10)
        d.ellipse([cx - 80, cy - 70, cx + 80, cy + 90], fill=body, outline=outline, width=6)
        d.ellipse([cx - 50, cy + 60, cx + 50, cy + 150], fill=dark, outline=outline, width=5)
        for ex in (-45, -15, 15, 45):
            eye(d, cx + ex, cy - 20, 13, accent)
        gear(d, cx, cy + 105, 26, 8, accent, 7)
    elif kind == "eye":
        d.ellipse([cx - 130, cy - 110, cx + 130, cy + 110], fill=body, outline=outline, width=6)
        eye(d, cx, cy, 70, accent)
        for i in range(8):
            a = 2 * math.pi * i / 8
            x, y = cx + 160 * math.cos(a), cy + 140 * math.sin(a)
            d.ellipse([x - 16, y - 16, x + 16, y + 16], fill=dark, outline=accent, width=4)
            d.line([cx + 110 * math.cos(a), cy + 95 * math.sin(a), x, y], fill=accent, width=4)
        gear(d, cx, cy + 170, 36, 8, accent, 8)
    elif kind == "serpent":
        d.polygon([(cx - 60, cy + 170), (cx - 40, cy - 40), (cx - 90, cy - 160),
                   (cx + 90, cy - 160), (cx + 40, cy - 40), (cx + 60, cy + 170)],
                  fill=body, outline=outline)
        d.polygon([(cx - 90, cy - 160), (cx, cy - 230), (cx + 90, cy - 160)], fill=accent, outline=outline)
        eye(d, cx - 40, cy - 110, 20, accent)
        eye(d, cx + 40, cy - 110, 20, accent)
        for i in range(4):
            y = cy - 20 + i * 50
            d.ellipse([cx - 26, y, cx + 26, y + 26], fill=accent + (200,))
        d.polygon([(cx - 12, cy + 170), (cx + 12, cy + 170), (cx, cy + 220)], fill=accent, outline=outline)
    elif kind == "warden":
        # boss: crowned titan with clock core
        d.rounded_rectangle([cx - 150, cy - 110, cx + 150, cy + 170], radius=36,
                            fill=body, outline=outline, width=8)
        d.polygon([(cx - 150, cy - 110), (cx - 110, cy - 210), (cx - 50, cy - 140),
                   (cx, cy - 230), (cx + 50, cy - 140), (cx + 110, cy - 210),
                   (cx + 150, cy - 110)], fill=accent, outline=outline)
        d.ellipse([cx - 30, cy - 260, cx + 30, cy - 200], fill=GOLD, outline=outline, width=4)
        eye(d, cx - 60, cy - 50, 24, accent)
        eye(d, cx + 60, cy - 50, 24, accent)
        gear(d, cx, cy + 70, 62, 10, accent, 12)
        d.ellipse([cx - 22, cy + 48, cx + 22, cy + 92], fill=(255, 255, 255, 255))
        d.rounded_rectangle([cx - 210, cy - 80, cx - 150, cy + 140], radius=26,
                            fill=dark, outline=outline, width=6)
        d.rounded_rectangle([cx + 150, cy - 80, cx + 210, cy + 140], radius=26,
                            fill=dark, outline=outline, width=6)
        d.polygon([(cx + 210, cy - 80), (cx + 268, cy - 180), (cx + 224, cy + 60)], fill=accent, outline=outline)
    elif kind == "player":
        # hero: hooded chrono-mage
        d.polygon([(cx - 90, cy + 170), (cx - 100, cy - 40), (cx, cy - 170),
                   (cx + 100, cy - 40), (cx + 90, cy + 170)], fill=body, outline=outline)
        d.ellipse([cx - 55, cy - 120, cx + 55, cy - 10], fill=(16, 12, 30, 255))
        eye(d, cx - 24, cy - 70, 15, accent)
        eye(d, cx + 24, cy - 70, 15, accent)
        gear(d, cx, cy + 60, 40, 8, accent, 9)
        d.polygon([(cx + 90, cy - 20), (cx + 170, cy - 90), (cx + 130, cy + 40)], fill=accent, outline=outline)
        d.ellipse([cx + 150, cy - 110, cx + 185, cy - 75], fill=CYAN + (220,))
    img.save(os.path.join(TEX, f"enemy_{name}.png"))
    print("enemy:", name)


# ---------------------------------------------------------------- Icons
def icon(name, draw_fn, bg=(30, 24, 60), fg=CYAN):
    s = 128
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([4, 4, s - 4, s - 4], radius=22, fill=bg + (255,),
                        outline=fg + (255,), width=4)
    draw_fn(d, s // 2, s // 2, fg)
    img.save(os.path.join(TEX, f"icon_{name}.png"))


def make_icons():
    def bolt(d, cx, cy, fg):
        d.polygon([(cx + 10, cy - 44), (cx - 26, cy + 8), (cx - 2, cy + 8),
                   (cx - 10, cy + 44), (cx + 26, cy - 8), (cx + 2, cy - 8)], fill=fg)

    def hourglass(d, cx, cy, fg):
        d.polygon([(cx - 30, cy - 40), (cx + 30, cy - 40), (cx, cy), (cx + 30, cy + 40),
                   (cx - 30, cy + 40), (cx, cy)], outline=fg, width=6)
        d.polygon([(cx - 18, cy - 30), (cx + 18, cy - 30), (cx, cy - 6)], fill=fg)
        d.ellipse([cx - 8, cy + 16, cx + 8, cy + 32], fill=fg)

    def coin(d, cx, cy, fg):
        d.ellipse([cx - 34, cy - 34, cx + 34, cy + 34], fill=fg, outline=(255, 255, 255, 255), width=3)
        d.ellipse([cx - 20, cy - 20, cx + 20, cy + 20], outline=(120, 80, 0, 255), width=4)

    def heart(d, cx, cy, fg):
        d.polygon([(cx, cy + 36), (cx - 38, cy - 2), (cx - 20, cy - 30), (cx, cy - 12),
                   (cx + 20, cy - 30), (cx + 38, cy - 2)], fill=fg)

    def shield(d, cx, cy, fg):
        d.polygon([(cx - 32, cy - 36), (cx + 32, cy - 36), (cx + 32, cy + 4),
                   (cx, cy + 40), (cx - 32, cy + 4)], fill=fg)
        d.polygon([(cx - 20, cy - 24), (cx + 20, cy - 24), (cx + 20, cy + 2),
                   (cx, cy + 26), (cx - 20, cy + 2)], fill=(30, 24, 60, 255))

    def sword(d, cx, cy, fg):
        d.polygon([(cx, cy - 46), (cx + 10, cy - 20), (cx + 6, cy + 16), (cx - 6, cy + 16),
                   (cx - 10, cy - 20)], fill=fg)
        d.rectangle([cx - 24, cy + 16, cx + 24, cy + 26], fill=fg)
        d.rectangle([cx - 6, cy + 26, cx + 6, cy + 44], fill=fg)

    def skull(d, cx, cy, fg):
        d.ellipse([cx - 30, cy - 36, cx + 30, cy + 14], fill=fg)
        d.rectangle([cx - 16, cy + 8, cx + 16, cy + 34], fill=fg)
        d.ellipse([cx - 18, cy - 16, cx - 4, cy - 2], fill=(20, 16, 36, 255))
        d.ellipse([cx + 4, cy - 16, cx + 18, cy - 2], fill=(20, 16, 36, 255))

    def star(d, cx, cy, fg):
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            r = 40 if i % 2 == 0 else 17
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        d.polygon(pts, fill=fg)

    def gear_i(d, cx, cy, fg):
        gear(d, cx, cy, 26, 8, fg, 8)
        d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=fg)

    def eye_i(d, cx, cy, fg):
        eye(d, cx, cy, 30, fg)

    def flame(d, cx, cy, fg):
        d.polygon([(cx, cy - 44), (cx + 26, cy - 6), (cx + 34, cy + 30),
                   (cx, cy + 40), (cx - 34, cy + 30), (cx - 26, cy - 6)], fill=fg)
        d.polygon([(cx, cy - 16), (cx + 12, cy + 8), (cx, cy + 26), (cx - 12, cy + 8)],
                  fill=(255, 220, 120, 255))

    def moon(d, cx, cy, fg):
        d.ellipse([cx - 30, cy - 34, cx + 30, cy + 34], fill=fg)
        d.ellipse([cx - 12, cy - 34, cx + 42, cy + 34], fill=(30, 24, 60, 255))

    def key(d, cx, cy, fg):
        d.ellipse([cx - 34, cy - 30, cx - 6, cy - 2], outline=fg, width=8)
        d.line([cx - 14, cy - 8, cx + 34, cy + 40], fill=fg, width=8)
        d.line([cx + 18, cy + 24, cx + 32, cy + 10], fill=fg, width=8)
        d.line([cx + 30, cy + 36, cx + 44, cy + 22], fill=fg, width=8)

    def gem(d, cx, cy, fg):
        d.polygon([(cx - 30, cy - 10), (cx - 12, cy - 36), (cx + 12, cy - 36), (cx + 30, cy - 10),
                   (cx, cy + 38)], fill=fg)
        d.line([cx - 30, cy - 10, cx + 30, cy - 10], fill=(255, 255, 255, 200), width=3)

    def potion(d, cx, cy, fg):
        d.rectangle([cx - 8, cy - 44, cx + 8, cy - 16], fill=fg)
        d.ellipse([cx - 26, cy - 20, cx + 26, cy + 40], fill=fg)
        d.ellipse([cx - 16, cy - 8, cx + 16, cy + 30], fill=(255, 255, 255, 160))

    def crown(d, cx, cy, fg):
        d.polygon([(cx - 36, cy + 24), (cx - 36, cy - 20), (cx - 12, cy + 2), (cx, cy - 28),
                   (cx + 12, cy + 2), (cx + 36, cy - 20), (cx + 36, cy + 24)], fill=fg)
        d.rectangle([cx - 36, cy + 24, cx + 36, cy + 34], fill=fg)

    def spiral(d, cx, cy, fg):
        pts = []
        for i in range(120):
            t = i / 120 * 4 * math.pi
            r = 4 + i / 120 * 30
            pts.append((cx + r * math.cos(t), cy + r * math.sin(t)))
        d.line(pts, fill=fg, width=6)

    def drop(d, cx, cy, fg):
        d.polygon([(cx, cy - 42), (cx + 26, cy + 4), (cx + 26, cy + 26), (cx, cy + 40),
                   (cx - 26, cy + 26), (cx - 26, cy + 4)], fill=fg)

    def bell(d, cx, cy, fg):
        d.polygon([(cx, cy - 40), (cx + 28, cy - 4), (cx + 28, cy + 24), (cx - 28, cy + 24),
                   (cx - 28, cy - 4)], fill=fg)
        d.rectangle([cx - 34, cy + 24, cx + 34, cy + 34], fill=fg)
        d.ellipse([cx - 8, cy + 34, cx + 8, cy + 46], fill=fg)

    def anvil(d, cx, cy, fg):
        d.polygon([(cx - 44, cy - 26), (cx + 44, cy - 26), (cx + 30, cy - 6), (cx - 30, cy - 6)], fill=fg)
        d.rectangle([cx - 10, cy - 6, cx + 10, cy + 22], fill=fg)
        d.rectangle([cx - 26, cy + 22, cx + 26, cy + 34], fill=fg)

    def leaf(d, cx, cy, fg):
        d.polygon([(cx, cy - 40), (cx + 32, cy), (cx, cy + 40), (cx - 32, cy)], fill=fg)
        d.line([cx, cy - 40, cx, cy + 40], fill=(30, 24, 60, 255), width=4)

    def chest(d, cx, cy, fg):
        d.rounded_rectangle([cx - 36, cy - 20, cx + 36, cy + 32], radius=8, fill=fg)
        d.rectangle([cx - 36, cy - 20, cx + 36, cy - 4], fill=fg)
        d.rectangle([cx - 8, cy - 24, cx + 8, cy + 10], fill=(255, 255, 255, 255))

    def arrow(d, cx, cy, fg):
        d.polygon([(cx + 36, cy), (cx - 20, cy - 26), (cx - 20, cy - 10), (cx - 36, cy - 10),
                   (cx - 36, cy + 10), (cx - 20, cy + 10), (cx - 20, cy + 26)], fill=fg)

    def check(d, cx, cy, fg):
        d.line([cx - 30, cy + 4, cx - 8, cy + 26, cx + 34, cy - 26], fill=fg, width=12)

    def cross(d, cx, cy, fg):
        d.line([cx - 26, cy - 26, cx + 26, cy + 26], fill=fg, width=12)
        d.line([cx + 26, cy - 26, cx - 26, cy + 26], fill=fg, width=12)

    def pause(d, cx, cy, fg):
        d.rectangle([cx - 26, cy - 34, cx - 6, cy + 34], fill=fg)
        d.rectangle([cx + 6, cy - 34, cx + 26, cy + 34], fill=fg)

    def play(d, cx, cy, fg):
        d.polygon([(cx - 24, cy - 34), (cx + 34, cy), (cx - 24, cy + 34)], fill=fg)

    def sound(d, cx, cy, fg):
        d.polygon([(cx - 34, cy - 12), (cx - 14, cy - 12), (cx + 8, cy - 30), (cx + 8, cy + 30),
                   (cx - 14, cy + 12), (cx - 34, cy + 12)], fill=fg)
        for r in (18, 30):
            d.arc([cx + 8, cy - r, cx + 8 + r, cy + r], -50, 50, fill=fg, width=5)

    def music(d, cx, cy, fg):
        d.ellipse([cx - 30, cy + 18, cx - 6, cy + 38], fill=fg)
        d.ellipse([cx + 10, cy + 22, cx + 34, cy + 42], fill=fg)
        d.line([cx - 8, cy + 28, cx - 8, cy - 34], fill=fg, width=6)
        d.line([cx + 32, cy + 32, cx + 32, cy - 26], fill=fg, width=6)
        d.polygon([(cx - 8, cy - 34), (cx + 32, cy - 26), (cx + 32, cy - 12), (cx - 8, cy - 20)], fill=fg)

    def rewind(d, cx, cy, fg):
        d.arc([cx - 32, cy - 32, cx + 32, cy + 32], 40, 320, fill=fg, width=9)
        d.polygon([(cx - 30, cy - 34), (cx - 6, cy - 38), (cx - 18, cy - 14)], fill=fg)

    def draw_i(d, cx, cy, fg):
        d.rounded_rectangle([cx - 20, cy - 34, cx + 20, cy + 34], radius=6, outline=fg, width=7)
        d.line([cx - 20, cy - 34, cx - 34, cy - 20], fill=fg, width=7)
        d.line([cx + 20, cy - 34, cx + 34, cy - 20], fill=fg, width=7)

    def exhaust_i(d, cx, cy, fg):
        d.polygon([(cx, cy - 38), (cx + 30, cy + 26), (cx - 30, cy + 26)], outline=fg, width=7)
        d.line([cx, cy - 14, cx, cy + 10], fill=fg, width=7)
        d.ellipse([cx - 4, cy + 16, cx + 4, cy + 24], fill=fg)

    def shop_i(d, cx, cy, fg):
        d.polygon([(cx - 38, cy - 8), (cx - 30, cy - 34), (cx + 30, cy - 34), (cx + 38, cy - 8)], fill=fg)
        d.rectangle([cx - 30, cy - 8, cx + 30, cy + 30], outline=fg, width=6)
        d.line([cx, cy - 8, cx, cy + 30], fill=fg, width=5)

    def rest_i(d, cx, cy, fg):
        d.polygon([(cx - 36, cy + 30), (cx - 36, cy - 6), (cx, cy - 30), (cx + 36, cy - 6),
                   (cx + 36, cy + 30)], outline=fg, width=6)
        d.line([cx - 20, cy + 30, cx - 20, cy + 6], fill=fg, width=5)
        d.line([cx + 20, cy + 30, cx + 20, cy + 6], fill=fg, width=5)

    def event_i(d, cx, cy, fg):
        d.ellipse([cx - 30, cy - 30, cx + 30, cy + 30], outline=fg, width=7)
        d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=fg)
        for i in range(4):
            a = i * math.pi / 2
            d.line([cx + 38 * math.cos(a), cy + 38 * math.sin(a),
                    cx + 48 * math.cos(a), cy + 48 * math.sin(a)], fill=fg, width=6)

    def map_i(d, cx, cy, fg):
        d.polygon([(cx - 40, cy - 20), (cx - 10, cy - 34), (cx + 20, cy - 20), (cx + 40, cy - 34),
                   (cx + 40, cy + 24), (cx + 10, cy + 34), (cx - 20, cy + 20), (cx - 40, cy + 34)],
                  outline=fg, width=6)
        d.ellipse([cx - 24, cy + 2, cx - 12, cy + 14], fill=fg)
        d.ellipse([cx + 12, cy - 16, cx + 24, cy - 4], fill=fg)

    def scroll(d, cx, cy, fg):
        d.rounded_rectangle([cx - 26, cy - 38, cx + 26, cy + 38], radius=10, outline=fg, width=6)
        for i in range(4):
            y = cy - 22 + i * 14
            d.line([cx - 14, y, cx + 14, y], fill=fg, width=5)

    def strength_i(d, cx, cy, fg):
        d.rectangle([cx - 30, cy - 10, cx - 18, cy + 10], fill=fg)
        d.rectangle([cx + 18, cy - 10, cx + 30, cy + 10], fill=fg)
        d.rectangle([cx - 18, cy - 6, cx + 18, cy + 6], fill=fg)
        d.rectangle([cx - 38, cy - 22, cx - 30, cy + 22], fill=fg)
        d.rectangle([cx + 30, cy - 22, cx + 38, cy + 22], fill=fg)

    def vulnerable_i(d, cx, cy, fg):
        d.polygon([(cx, cy - 40), (cx + 34, cy + 30), (cx - 34, cy + 30)], fill=fg)
        d.polygon([(cx, cy - 18), (cx + 18, cy + 20), (cx - 18, cy + 20)], fill=(30, 24, 60, 255))

    def weak_i(d, cx, cy, fg):
        d.arc([cx - 30, cy - 30, cx + 30, cy + 30], 200, 340, fill=fg, width=8)
        d.line([cx - 30, cy + 20, cx + 30, cy - 20], fill=fg, width=8)

    def poison_i(d, cx, cy, fg):
        for ex, ey, r in [(-16, 10, 16), (14, -8, 20), (2, 24, 12)]:
            d.ellipse([cx + ex - r, cy + ey - r, cx + ex + r, cy + ey + r], fill=fg)

    def regen_i(d, cx, cy, fg):
        d.line([cx - 8, cy - 34, cx - 8, cy + 34], fill=fg, width=10)
        d.line([cx - 34, cy - 8, cx + 34, cy - 8], fill=fg, width=10)
        d.line([cx - 8, cy + 8, cx + 34, cy + 34], fill=fg, width=8)

    def thorns_i(d, cx, cy, fg):
        for i in range(5):
            x = cx - 32 + i * 16
            d.polygon([(x - 7, cy + 20), (x + 7, cy + 20), (x, cy - 30)], fill=fg)

    def block_i(d, cx, cy, fg):
        shield(d, cx, cy, fg)

    icons = {
        "energy": (bolt, (30, 24, 60), GOLD),
        "fragment": (hourglass, (20, 40, 60), CYAN),
        "gold": (coin, (60, 44, 16), GOLD),
        "hp": (heart, (60, 20, 30), CRIMSON),
        "block": (block_i, (24, 40, 66), (150, 190, 255)),
        "sword": (sword, (30, 24, 60), (200, 210, 230)),
        "skull": (skull, (40, 30, 50), VIOLET),
        "star": (star, (60, 44, 16), GOLD),
        "gear": (gear_i, (30, 24, 60), (180, 190, 210)),
        "eye": (eye_i, (20, 40, 60), CYAN),
        "flame": (flame, (60, 24, 16), (255, 140, 60)),
        "moon": (moon, (24, 20, 50), VIOLET),
        "key": (key, (60, 44, 16), GOLD),
        "gem": (gem, (20, 50, 60), TEAL),
        "potion": (potion, (40, 20, 60), VIOLET),
        "crown": (crown, (60, 44, 16), GOLD),
        "spiral": (spiral, (40, 20, 60), VIOLET),
        "drop": (drop, (20, 40, 60), CYAN),
        "bell": (bell, (60, 44, 16), GOLD),
        "anvil": (anvil, (40, 40, 50), (190, 200, 220)),
        "leaf": (leaf, (20, 50, 36), GREEN),
        "chest": (chest, (60, 44, 16), GOLD),
        "arrow": (arrow, (30, 24, 60), CYAN),
        "check": (check, (20, 50, 36), GREEN),
        "cross": (cross, (60, 20, 30), CRIMSON),
        "pause": (pause, (30, 24, 60), WHITE),
        "play": (play, (20, 50, 36), GREEN),
        "sound": (sound, (30, 24, 60), CYAN),
        "music": (music, (30, 24, 60), VIOLET),
        "rewind": (rewind, (20, 40, 60), CYAN),
        "draw": (draw_i, (30, 24, 60), (150, 190, 255)),
        "exhaust": (exhaust_i, (60, 20, 30), CRIMSON),
        "shop": (shop_i, (60, 44, 16), GOLD),
        "rest": (rest_i, (20, 50, 36), GREEN),
        "event": (event_i, (40, 20, 60), VIOLET),
        "map": (map_i, (20, 40, 60), CYAN),
        "scroll": (scroll, (30, 24, 60), (220, 210, 180)),
        "strength": (strength_i, (60, 24, 16), (255, 140, 60)),
        "vulnerable": (vulnerable_i, (60, 20, 30), CRIMSON),
        "weak": (weak_i, (40, 40, 50), (170, 180, 200)),
        "poison": (poison_i, (20, 50, 36), GREEN),
        "regen": (regen_i, (20, 50, 36), GREEN),
        "thorns": (thorns_i, (40, 30, 20), (255, 170, 80)),
    }
    for name, (fn, bg, fg) in icons.items():
        icon(name, fn, bg, fg)
    print("icons:", len(icons))


# ---------------------------------------------------------------- Audio
SR = 22050


def save_wav(name, samples, sr=SR):
    path = os.path.join(AUD, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(struct.pack("<%dh" % len(samples),
                                  *[max(-32767, min(32767, int(s * 32767))) for s in samples]))
    print("audio:", name)


def tone(freq, dur, kind="sine", vol=0.5, attack=0.005, decay=None, slide_to=None, sr=SR):
    n = int(dur * sr)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / sr
        f = freq if slide_to is None else freq + (slide_to - freq) * (i / n)
        phase += 2 * math.pi * f / sr
        if kind == "sine":
            v = math.sin(phase)
        elif kind == "square":
            v = 1.0 if math.sin(phase) >= 0 else -1.0
        elif kind == "saw":
            v = 2 * (phase / (2 * math.pi) % 1) - 1
        elif kind == "noise":
            v = random.uniform(-1, 1)
        else:
            v = math.sin(phase)
        env = min(1.0, t / attack)
        if decay is not None:
            env *= math.exp(-t / decay)
        out.append(v * vol * env)
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for t in tracks:
        for i, v in enumerate(t):
            out[i] += v
    peak = max(1e-6, max(abs(v) for v in out))
    if peak > 0.95:
        out = [v * 0.95 / peak for v in out]
    return out


def seq(notes, note_dur, kind="sine", vol=0.4, gap=0.0):
    out = []
    for f in notes:
        if f is None:
            out += [0.0] * int(note_dur * SR)
        else:
            out += tone(f, note_dur, kind, vol, decay=note_dur * 0.9)
        out += [0.0] * int(gap * SR)
    return out


def make_audio():
    random.seed(7)
    save_wav("sfx_click", tone(880, 0.06, "square", 0.25, decay=0.03))
    save_wav("sfx_hover", tone(1320, 0.04, "sine", 0.12, decay=0.02))
    save_wav("sfx_card", mix(tone(300, 0.18, "noise", 0.3, decay=0.08, slide_to=900),
                             tone(520, 0.12, "sine", 0.2, decay=0.06)))
    save_wav("sfx_hit", mix(tone(140, 0.22, "saw", 0.5, decay=0.09),
                            tone(90, 0.3, "sine", 0.6, decay=0.12)))
    save_wav("sfx_block", mix(tone(1200, 0.15, "square", 0.2, decay=0.05),
                              tone(2400, 0.1, "sine", 0.15, decay=0.04)))
    save_wav("sfx_heal", seq([523, 659, 784, 1047], 0.12, "sine", 0.3))
    save_wav("sfx_rewind", mix(tone(1600, 0.5, "sine", 0.3, decay=0.4, slide_to=200),
                               tone(200, 0.5, "sine", 0.25, decay=0.4, slide_to=1600),
                               seq([1047, 784, 659, 523], 0.09, "sine", 0.2)))
    save_wav("sfx_death", tone(220, 0.6, "saw", 0.4, decay=0.3, slide_to=40))
    save_wav("sfx_gold", seq([1568, 2093], 0.07, "square", 0.2))
    save_wav("sfx_upgrade", seq([392, 523, 659, 784], 0.1, "triangle", 0.3))
    save_wav("sfx_error", tone(160, 0.2, "square", 0.3, decay=0.1))
    save_wav("sfx_draw", tone(600, 0.1, "noise", 0.2, decay=0.05, slide_to=1000))
    save_wav("sfx_victory", seq([523, 659, 784, 1047, 784, 1047, 1319], 0.16, "triangle", 0.35))
    save_wav("sfx_defeat", seq([392, 330, 262, 196], 0.3, "saw", 0.25))
    save_wav("sfx_boss", mix(tone(65, 1.2, "saw", 0.5, decay=0.8), tone(98, 1.2, "square", 0.3, decay=0.8)))

    # --- Music loops -------------------------------------------------
    def loop_track(chords, bpm, kind, vol, bass_vol=0.25, arp=False):
        beat = 60.0 / bpm
        bar = beat * 4
        total = int(bar * len(chords) * SR)
        out = [0.0] * total
        for ci, (root, notes) in enumerate(chords):
            start = int(ci * bar * SR)
            # pad
            for f in notes:
                t = tone(f, bar, kind, vol, attack=bar * 0.25, decay=bar * 0.8)
                for i, v in enumerate(t):
                    if start + i < total:
                        out[start + i] += v
            # bass
            b = tone(root / 2, bar, "sine", bass_vol, attack=0.02, decay=bar * 0.9)
            for i, v in enumerate(b):
                if start + i < total:
                    out[start + i] += v
            if arp:
                step = bar / 8
                for s in range(8):
                    f = notes[s % len(notes)] * 2
                    t = tone(f, step * 0.9, "square", 0.08, decay=step * 0.5)
                    off = start + int(s * step * SR)
                    for i, v in enumerate(t):
                        if off + i < total:
                            out[off + i] += v
        peak = max(1e-6, max(abs(v) for v in out))
        return [v * 0.9 / peak for v in out]

    # Menu: Am - F - C - G (slow, warm)
    menu = loop_track([(110, [220, 261.6, 329.6]), (87.3, [174.6, 220, 261.6]),
                       (130.8, [261.6, 329.6, 392]), (98, [196, 246.9, 293.7])],
                      72, "triangle", 0.30)
    save_wav("music_menu", menu)
    # Combat: Am - Am - F - E (driving)
    combat = loop_track([(110, [220, 261.6, 329.6]), (110, [220, 261.6, 329.6]),
                         (87.3, [174.6, 220, 261.6]), (82.4, [164.8, 207.7, 246.9])],
                        112, "saw", 0.16, bass_vol=0.3, arp=True)
    save_wav("music_combat", combat)
    # Boss: Dm - Dm - Bb - A (dark, faster)
    boss = loop_track([(73.4, [146.8, 174.6, 220]), (73.4, [146.8, 174.6, 220]),
                       (58.3, [116.5, 146.8, 174.6]), (55, [110, 138.6, 164.8])],
                      128, "saw", 0.18, bass_vol=0.32, arp=True)
    save_wav("music_boss", boss)


# ---------------------------------------------------------------- App icon
def app_icon():
    s = 512
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([8, 8, s - 8, s - 8], radius=90, fill=(16, 12, 36, 255),
                        outline=CYAN + (255,), width=10)
    # clock ring
    gear(d, s // 2, s // 2, 150, 12, VIOLET, 22)
    d.ellipse([s // 2 - 150, s // 2 - 150, s // 2 + 150, s // 2 + 150], outline=CYAN + (255,), width=10)
    # hands
    d.line([s // 2, s // 2, s // 2 + 90, s // 2 - 60], fill=GOLD + (255,), width=18)
    d.line([s // 2, s // 2, s // 2 - 40, s // 2 - 100], fill=CRIMSON + (255,), width=14)
    d.ellipse([s // 2 - 16, s // 2 - 16, s // 2 + 16, s // 2 + 16], fill=(255, 255, 255, 255))
    img.save(os.path.join(TEX, "app_icon.png"))
    # SVG icon for Godot project
    svg = """<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
<rect x="8" y="8" width="496" height="496" rx="90" fill="#100c24" stroke="#40e0ff" stroke-width="10"/>
<circle cx="256" cy="256" r="150" fill="none" stroke="#40e0ff" stroke-width="10"/>
<circle cx="256" cy="256" r="150" fill="none" stroke="#a78bfa" stroke-width="22" stroke-dasharray="18 60"/>
<line x1="256" y1="256" x2="346" y2="196" stroke="#ffc758" stroke-width="18" stroke-linecap="round"/>
<line x1="256" y1="256" x2="216" y2="156" stroke="#ff5470" stroke-width="14" stroke-linecap="round"/>
<circle cx="256" cy="256" r="16" fill="#ffffff"/>
</svg>"""
    with open(os.path.join(ROOT, "icon.svg"), "w") as f:
        f.write(svg)
    print("app icon")


def main():
    background("bg_menu", 11, (8, 6, 24), (30, 18, 60), CYAN, (0.5, 0.35))
    background("bg_combat", 23, (12, 6, 28), (36, 14, 48), VIOLET, (0.5, 0.3))
    background("bg_map", 37, (6, 10, 26), (16, 30, 52), TEAL, (0.5, 0.4))
    background("bg_boss", 51, (20, 4, 14), (48, 10, 26), CRIMSON, (0.5, 0.3))
    soft_particle()
    for arch in ARCHETYPES:
        card_frame(arch, False)
        card_frame(arch, True)
    enemy_sprite("clockwork_imp", "imp", (150, 90, 200), CYAN, (90, 50, 130))
    enemy_sprite("rust_golem", "golem", (150, 110, 80), (255, 170, 80), (90, 60, 40))
    enemy_sprite("void_wraith", "wraith", (60, 50, 110), VIOLET, (30, 24, 60))
    enemy_sprite("gear_knight", "knight", (90, 110, 160), (150, 190, 255), (50, 64, 100))
    enemy_sprite("tick_spider", "spider", (120, 60, 90), CRIMSON, (60, 30, 50))
    enemy_sprite("chrono_eye", "eye", (50, 90, 130), CYAN, (26, 46, 70))
    enemy_sprite("paradox_knight", "knight", (130, 80, 170), VIOLET, (70, 40, 100))
    enemy_sprite("void_serpent", "serpent", (60, 120, 90), GREEN, (30, 70, 50))
    enemy_sprite("time_warden", "golem", (80, 100, 150), TEAL, (44, 58, 90))
    enemy_sprite("chronos_warden", "warden", (110, 60, 90), CRIMSON, (60, 30, 50))
    enemy_sprite("player", "player", (50, 70, 130), CYAN, (28, 40, 80))
    make_icons()
    make_audio()
    app_icon()
    print("DONE ->", TEX)


if __name__ == "__main__":
    main()

# ---------------------------------------------------------------- ICNS (macOS)
def app_icns():
    """Baut ein gültiges .icns aus der App-Icon-PNG (PNG-komprimierte Chunks)."""
    import struct as _struct
    import io
    src = Image.open(os.path.join(TEX, "app_icon.png"))
    sizes = [(16, b"ic04"), (32, b"ic05"), (64, b"ic06"), (128, b"ic07"),
             (256, b"ic08"), (512, b"ic09"), (1024, b"ic10")]
    body = b""
    for px, chunk in sizes:
        im = src.resize((px, px), Image.LANCZOS)
        buf = io.BytesIO()
        im.save(buf, format="PNG")
        data = buf.getvalue()
        body += chunk + _struct.pack(">I", len(data) + 8) + data
    with open(os.path.join(ROOT, "icon.icns"), "wb") as f:
        f.write(b"icns" + _struct.pack(">I", len(body) + 8) + body)
    print("app icns")


# beim Import als Skript nicht automatisch ausführen
