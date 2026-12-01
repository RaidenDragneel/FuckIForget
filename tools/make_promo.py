#!/usr/bin/env python3
"""Logo, banner and screenshots for the project page.
Needs the 2x transparent renders first:  RENDER_SCALE=2 RENDER_ALPHA=1 python3 tests/render.py /tmp/hd
Usage: python3 tools/make_promo.py /tmp/hd outdir
Everything is drawn here (shapes + the addon's own fonts): no game images."""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

shots, out = sys.argv[1], sys.argv[2]
root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
os.makedirs(out, exist_ok=True)
F = lambda name, size: ImageFont.truetype(os.path.join(root, "Media", "fonts", name + ".ttf"), size)

NIGHT1, NIGHT2 = (9, 15, 32), (26, 40, 76)
GOLD, GOLD_T, GREEN, TEXT, DIM = (201, 162, 74), (230, 196, 106), (111, 208, 138), (236, 230, 214), (169, 180, 201)

def gradient(w, h, c1=NIGHT1, c2=NIGHT2, diag=True):
    g = Image.new("RGB", (w, h))
    px = g.load()
    for y in range(h):
        for x in range(0, w):
            t = ((x / w) * 0.45 + (y / h) * 0.55) if diag else y / h
            px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))
    return g.convert("RGBA")

def glow(img, center, radius, color, alpha=90):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    x, y = center
    d.ellipse([x - radius, y - radius, x + radius, y + radius], fill=color + (alpha,))
    layer = layer.filter(ImageFilter.GaussianBlur(radius * 0.6))
    img.alpha_composite(layer)

def shadow(img, box, radius=30, offset=(0, 18), alpha=150, blur=28):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    x0, y0, x1, y1 = box
    d.rounded_rectangle([x0 + offset[0], y0 + offset[1], x1 + offset[0], y1 + offset[1]], radius, fill=(0, 0, 0, alpha))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)))

def stars(img, n=90, seed=7):
    import random
    r = random.Random(seed)
    d = ImageDraw.Draw(img)
    w, h = img.size
    for _ in range(n):
        x, y, s = r.randrange(w), r.randrange(h), r.choice([1, 1, 1, 2])
        a = r.randrange(40, 120)
        d.ellipse([x, y, x + s, y + s], fill=(230, 220, 190, a))

def check(d, cx, cy, size, color, width):
    pts = [(cx - size * 0.45, cy + size * 0.02), (cx - size * 0.12, cy + size * 0.33), (cx + size * 0.48, cy - size * 0.32)]
    d.line(pts, fill=color, width=width, joint="curve")

# ------------------------------------------------------------------ logo (512 and 1024)
def logo(size):
    k = size / 512
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    base = gradient(size, size)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size - 1, size - 1], int(110 * k), fill=255)
    glow(base, (int(size * 0.35), int(size * 0.3)), int(170 * k), (201, 162, 74), 45)
    img.paste(base, (0, 0), mask)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([int(14 * k), int(14 * k), size - int(15 * k), size - int(15 * k)], int(96 * k), outline=GOLD, width=int(10 * k))
    d.rounded_rectangle([int(34 * k), int(34 * k), size - int(35 * k), size - int(35 * k)], int(78 * k), outline=(120, 96, 44), width=max(1, int(2 * k)))
    f = F("Cinzel-Bold", int(300 * k))
    text = "F!"
    bb = d.textbbox((0, 0), text, font=f)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    tx, ty = (size - tw) / 2 - bb[0] - 18 * k, (size - th) / 2 - bb[1] - 14 * k
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).text((tx + 6 * k, ty + 10 * k), text, font=f, fill=(0, 0, 0, 150))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(8 * k)))
    d.text((tx, ty), text, font=f, fill=GOLD_T)
    # green "done" badge: the thing you would have forgotten, ticked
    cx, cy, r = size - 128 * k, size - 128 * k, 74 * k
    d.ellipse([cx - r - 10 * k, cy - r - 10 * k, cx + r + 10 * k, cy + r + 10 * k], fill=NIGHT1)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=GREEN)
    check(d, cx, cy, r * 1.2, NIGHT1, int(18 * k))
    return img

logo(512).save(os.path.join(out, "logo_512.png"))
logo(1024).save(os.path.join(out, "logo_1024.png"))
logo(64).save(os.path.join(out, "logo_64.png"))

# ------------------------------------------------------------------ banner 1600 x 400
def banner():
    W, H = 1600, 400
    img = gradient(W, H)
    stars(img)
    glow(img, (330, 120), 260, (201, 162, 74), 40)
    win = Image.open(os.path.join(shots, "window_weekly.png"))
    k = 470 / win.height
    win = win.resize((int(win.width * k), int(win.height * k)), Image.LANCZOS)
    x, y = W - win.width + 260, 40
    shadow(img, (x + 30, y + 30, x + win.width - 30, y + win.height - 30))
    img.alpha_composite(win, (x, y))
    fade = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fade)
    for i in range(420):
        a = int(235 * max(0, 1 - i / 420) ** 1.4)
        fd.line([(x - 60 + i, 0), (x - 60 + i, H)], fill=NIGHT1 + (a,))
    fd.rectangle([0, 0, x - 60, H], fill=NIGHT1 + (235,))
    img.alpha_composite(fade)
    glow(img, (330, 150), 240, (201, 162, 74), 30)
    lg = logo(230)
    img.alpha_composite(lg, (70, 85))
    d = ImageDraw.Draw(img)
    d.text((340, 112), "FUCK!I FORGET", font=F("Cinzel-Bold", 74), fill=GOLD_T)
    d.text((345, 212), "Weekly · Cooldowns · Raids · Reputation", font=F("Inter-SemiBold", 31), fill=TEXT)
    d.text((345, 262), "Everything a level 60 forgets in WoW Forever, ticked for you.", font=F("Inter-Regular", 22), fill=DIM)
    d.line([(345, 200), (800, 200)], fill=(120, 96, 44), width=2)
    return img.convert("RGB")

banner().save(os.path.join(out, "banner_1600x400.png"))

# ------------------------------------------------------------------ screenshots 1920 x 1080
def scene(title, sub, items, name):
    W, H = 1920, 1080
    img = gradient(W, H)
    stars(img, 140)
    glow(img, (260, 120), 380, (201, 162, 74), 26)
    d = ImageDraw.Draw(img)
    d.text((80, 52), title, font=F("Cinzel-Bold", 52), fill=GOLD_T)
    d.text((82, 122), sub, font=F("Inter-Regular", 26), fill=DIM)
    top, bottom = 185, H - 50
    for file, (x, y, h) in items:
        im = Image.open(os.path.join(shots, file))
        k = h / im.height
        im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
        if x is None: x = (W - im.width) // 2
        shadow(img, (x + 24, y + 24, x + im.width - 24, y + im.height - 24))
        img.alpha_composite(im, (x, y))
    lg = logo(84)
    img.alpha_composite(lg, (W - 84 - 60, 48))
    img.convert("RGB").save(os.path.join(out, name))

scene("Weekly quests", "In Demand and Field of Honor, with their objectives. In Demand turns orange: it does not carry over.",
      [("window_weekly.png", (None, 180, 870))], "01_weekly.png")
scene("Your box, only what you track", "Press Track. The box ticks itself as you play, and hides when nothing is tracked.",
      [("window_cooldowns.png", (70, 190, 820)), ("box.png", (1290, 230, 560))], "02_box.png")
scene("Raids", "Barrow Deeps, Hyjal Summit, Onyxia's Lair. In game the cards show the raid artwork from the Encounter Journal.",
      [("window_raids.png", (None, 180, 870))], "03_raids.png")
scene("Pre-raid", "Onyxia attunement and T0.5 chains step by step, and the dungeon set pieces you own.",
      [("window_preraid.png", (None, 180, 870))], "04_preraid.png")
scene("Reputation", "Only the factions you can still raise with quests.",
      [("window_rep.png", (None, 180, 870))], "05_reputation.png")
scene("Quests that raise it", "Click a faction: the quests you can take now. Level, race, class, profession, reputation and chains checked.",
      [("window_rep_detail.png", (None, 180, 870))], "06_reputation_quests.png")
scene("Darkmoon Faire", "Next opening and location, Sayge, prize tickets.",
      [("window_darkmoon.png", (None, 180, 870))], "07_darkmoon.png")
scene("Made for level 60", "First setup with a clear disclaimer. Below 60 it sleeps and wakes up by itself.",
      [("setup_level34.png", (190, 200, 840)), ("locked_level34.png", (1110, 330, 470))], "08_setup.png")
print("done ->", out)
