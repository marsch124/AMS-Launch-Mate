#!/usr/bin/env python3
"""Draws the AMS Launch Mate app icon: flat plum squircle, white hand-drawn launcher bar
(a bar with a magnifier and a cursor, two result lines under it). 24-point grid, round line ends."""
import math, os, shutil, subprocess, tempfile, random
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SS = 4
S = 1024 * SS
PLUM = (0x8A, 0x4A, 0x8F, 255)
WHITE = (255, 255, 255, 255)

def render(stroke):
    random.seed(7)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    n_exp, a_rad, N = 4.5, 412 * SS, 1440
    pts = []
    for i in range(N):
        t = 2 * math.pi * i / N
        c, sn = math.cos(t), math.sin(t)
        pts.append((S / 2 + a_rad * math.copysign(abs(c) ** (2 / n_exp), c),
                    S / 2 + a_rad * math.copysign(abs(sn) ** (2 / n_exp), sn)))
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    img.paste(Image.new("RGBA", (S, S), PLUM), (0, 0), mask)

    scale = 620 * SS / 24
    ox, oy = S / 2 - 12.0 * scale, S / 2 - 12.6 * scale
    P = lambda x, y: (ox + x * scale, oy + y * scale)
    r = stroke * scale / 2
    step = 1.5 * SS

    def dab(pt):
        d.ellipse([pt[0] - r, pt[1] - r, pt[0] + r, pt[1] + r], fill=WHITE)

    def line(a, b):
        (ax, ay), (bx, by) = P(*a), P(*b)
        n = max(1, int(math.hypot(bx - ax, by - ay) / step))
        # a slight hand wobble across the line
        nx, ny = -(by - ay), (bx - ax)
        ln = math.hypot(nx, ny) or 1
        amp = 0.05 * scale * random.choice((-1, 1))
        for i in range(n + 1):
            t = i / n
            w = amp * math.sin(math.pi * t)
            dab((ax + (bx - ax) * t + nx / ln * w, ay + (by - ay) * t + ny / ln * w))

    def arc(cx_, cy_, rad, a0, a1):
        c = P(cx_, cy_)
        R = rad * scale
        n = max(1, int(abs(a1 - a0) * math.pi / 180 * R / step))
        for i in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * i / n)
            dab((c[0] + R * math.cos(a), c[1] + R * math.sin(a)))

    def rrect(x0, y0, x1, y1, rad):
        arc(x1 - rad, y0 + rad, rad, -90, 0); line((x1, y0 + rad), (x1, y1 - rad))
        arc(x1 - rad, y1 - rad, rad, 0, 90); line((x1 - rad, y1), (x0 + rad, y1))
        arc(x0 + rad, y1 - rad, rad, 90, 180); line((x0, y1 - rad), (x0, y0 + rad))
        arc(x0 + rad, y0 + rad, rad, 180, 270); line((x0 + rad, y0), (x1 - rad, y0))

    rrect(2.5, 5.0, 21.5, 13.0, 4.0)          # the bar
    arc(7.4, 8.7, 1.7, 0, 360)                # the magnifier
    line((8.7, 10.0), (10.0, 11.3))
    line((13.0, 7.3), (13.0, 10.7))           # the cursor
    line((5.0, 17.0), (17.0, 17.0))           # two results
    line((5.0, 20.6), (12.5, 20.6))
    return img.resize((1024, 1024), Image.LANCZOS)

img = render(1.9)
heavy = render(2.5)
os.makedirs(os.path.join(ROOT, "Docs"), exist_ok=True)
os.makedirs(os.path.join(ROOT, "App", "Resources"), exist_ok=True)
img.save(os.path.join(ROOT, "Docs", "icon-1024.png"))
tmp = tempfile.mkdtemp()
iconset = os.path.join(tmp, "AppIcon.iconset")
os.makedirs(iconset)
for base in (16, 32, 128, 256, 512):
    for mult, suffix in ((1, ""), (2, "@2x")):
        px = base * mult
        (heavy if px <= 64 else img).resize((px, px), Image.LANCZOS).save(os.path.join(iconset, f"icon_{base}x{base}{suffix}.png"))
subprocess.run(["iconutil", "-c", "icns", iconset, "-o", os.path.join(ROOT, "App", "Resources", "AppIcon.icns")], check=True)
shutil.rmtree(tmp)
print("ok")
