#!/usr/bin/env python3
"""Approximate screenshots of the addon's frames, without the game.
Loads the addon on a layout-recording API (tests/render_stub.lua), fills a sample game state, opens every
tab and draws what the frames say (anchors, sizes, colors, text) with PIL. Not pixel-exact WoW: fonts are
DejaVu, Blizzard textures are skipped. Good enough to catch overlaps, clipping and broken layouts.
Usage: python3 tests/render.py [outdir]"""
import os, re, sys
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont

root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
outdir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(root, "tests", "shots")
SCALE = float(os.environ.get("RENDER_SCALE", "1"))
os.makedirs(outdir, exist_ok=True)

FONTS = {}
def font(size, serif=False):
    """serif = font file stem from SetFont (Inter-Regular, Cinzel-Bold...) or False for the game font"""
    key = (round(size), serif)
    if key not in FONTS:
        path = os.path.join(root, "Media", "fonts", "%s.ttf" % serif) if serif else ""
        if not serif or not os.path.exists(path):
            path = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
        FONTS[key] = ImageFont.truetype(path, max(6, round(size * 1.0)))
    return FONTS[key]
def glyph_font(size):
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", max(6, round(size)))

TOKEN = re.compile(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t|\n|[^|\n]+|\|")

def runs(text, base):
    """split into (kind, value, color): kind 'w' word chunk, 'i' icon glyph, 'n' newline"""
    color, out = base, []
    for tok in TOKEN.findall(text or ""):
        if tok.startswith("|c") and len(tok) == 10:
            h = tok[4:]; color = (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255)
        elif tok == "|r":
            color = base
        elif tok.startswith("|T"):
            parts = tok[2:-2].split(":")
            glyph = "•"
            if "icons" in parts[0] and len(parts) > 7:
                glyph = {"0": "◉", "192": "✓", "224": "›"}.get(parts[7], "■")
            c = color
            if len(parts) >= 14:
                c = (int(parts[11]) / 255, int(parts[12]) / 255, int(parts[13]) / 255)
            out.append(("i", glyph, c))
        elif tok == "\n":
            out.append(("n", "", color))
        else:
            for piece in re.split(r"( +)", tok):
                if piece:
                    out.append(("w", piece, color))
    return out

def layout_text(text, size, serif, width, spacing=0, base=(1, 1, 1)):
    f = font(size, serif)
    lines, cur, curw = [], [], 0
    for kind, val, c in runs(text, base):
        if kind == "n":
            lines.append(cur); cur, curw = [], 0; continue
        w = f.getlength(val) if kind == "w" else size
        if width and width > 0 and curw + w > width and cur and val.strip():
            lines.append(cur); cur, curw = [], 0
            if not val.strip():
                continue
        cur.append((kind, val, c, w)); curw += w
    lines.append(cur)
    lh = size + 3 + (spacing or 0)
    maxw = max([sum(x[3] for x in l) for l in lines] + [0])
    return lines, maxw, lh * len(lines)

def measure(text, size, serif=False, width=0, spacing=0):
    _, w, h = layout_text(text, size, serif, width, spacing)
    return w, h

lua = LuaRuntime(unpack_returned_tuples=True)
g = lua.globals()
g.MEASURE = measure
lua.execute(open(os.path.join(root, "tests", "wow_stub.lua"), encoding="utf-8").read())
lua.execute(open(os.path.join(root, "tests", "render_stub.lua"), encoding="utf-8").read())
lua.execute("""
function FIRE(event, ...)
  for _, o in ipairs(OBJS) do if o.events[event] and o.scripts.OnEvent then o.scripts.OnEvent(o, event, ...) end end
end
NS = {}
""")
toc = [l.strip().replace("\\", "/") for l in open(os.path.join(root, "FuckIForget.toc"), encoding="utf-8") if l.strip() and not l.startswith("#")]
loader = lua.eval("function(path, ns) local fn = assert(loadfile(path)); fn('FuckIForget', ns) end")
for f in toc:
    loader(os.path.join(root, f), g.NS)

TEX = {}
def media(path):
    m = re.search(r"Media\\(\w+)$", path or "")
    if not m: return None
    name = m.group(1)
    if name not in TEX:
        TEX[name] = Image.open(os.path.join(root, "Media", name + ".tga")).convert("RGBA")
    return TEX[name]

PT = {"TOPLEFT": (0, 0), "TOP": (.5, 0), "TOPRIGHT": (1, 0), "LEFT": (0, .5), "CENTER": (.5, .5), "RIGHT": (1, .5),
      "BOTTOMLEFT": (0, 1), "BOTTOM": (.5, 1), "BOTTOMRIGHT": (1, 1)}
LAYER = {"BACKGROUND": 0, "BORDER": 1, "ARTWORK": 2, "OVERLAY": 3, "HIGHLIGHT": 4}

class R:
    def __init__(self):
        self.cache = {}
    def rect(self, o):
        k = o.id
        if k in self.cache: return self.cache[k]
        self.cache[k] = None
        r = self._rect(o)
        self.cache[k] = r
        return r
    def _rect(self, o):
        if o.id == g.UIParent.id:
            return (0, 0, 1600, 1000)
        par = o.parent
        if par is not None and par.scrollChild is not None and par.scrollChild.id == o.id:
            pr = self.rect(par)
            if not pr: return None
            return (pr[0], pr[1] - (par.vscroll or 0), o.w or 0, o.h or 0)
        pts = list(o.points.values()) if o.points else []
        if not pts: return None
        L = Rr = T = B = CX = CY = None
        for p in pts:
            rr = self.rect(p.rel) if p.rel is not None else None
            if not rr: continue
            fx, fy = PT.get(p.rp, (0, 0))
            px = rr[0] + fx * rr[2] + (p.x or 0)
            py = rr[1] + fy * rr[3] - (p.y or 0)
            sx, sy = PT.get(p.p, (0, 0))
            if sx == 0: L = px
            elif sx == 1: Rr = px
            else: CX = px
            if sy == 0: T = py
            elif sy == 1: B = py
            else: CY = py
        w, h = o.w, o.h
        if o.kind == "font":
            ww = (Rr - L) if (L is not None and Rr is not None) else (o.w or 0)
            lines, mw, mh = layout_text(o.text, o.size or 12, o.serif or False, ww if o.wrap or ww else 0, o.spacing or 0)
            w = w or mw
            h = mh
        if L is not None and Rr is not None: w = Rr - L
        if T is not None and B is not None: h = B - T
        w, h = w or 0, h or 0
        if L is None: L = (Rr - w) if Rr is not None else ((CX - w / 2) if CX is not None else None)
        if T is None: T = (B - h) if B is not None else ((CY - h / 2) if CY is not None else None)
        if L is None or T is None: return None
        return (L, T, w, h)

def visible(o):
    while o is not None:
        if not o.shown: return False
        o = o.parent
    return True

def clip_of(o):
    c = None
    p = o.parent
    while p is not None:
        if p.kind == "scroll":
            c = p
        p = p.parent
    return c

def draw_frame(img, rs, frame, origin, clip):
    regions = [c for c in frame.children.values() if c.kind in ("tex", "font")]
    regions.sort(key=lambda r: (LAYER.get(r.layer, 2), r.sub or 0, r.id))
    for r in regions:
        if not r.shown: continue
        rc = rs.rect(r)
        if not rc: continue
        draw_region(img, r, rc, origin, clip)
    for c in sorted([c for c in frame.children.values() if c.kind in ("frame", "scroll")], key=lambda c: c.id):
        if not c.shown: continue
        cl = clip
        if c.kind == "scroll":
            sr = rs.rect(c)
            if sr: cl = (sr[0], sr[1], sr[0] + sr[2], sr[1] + sr[3])
            if c.scrollChild and c.scrollChild.shown:
                draw_frame(img, rs, c.scrollChild, origin, cl)
        draw_frame(img, rs, c, origin, cl)

def paste(img, layer, x, y, clip):
    x, y = int(round(x)), int(round(y))
    full = Image.new("RGBA", img.size, (0, 0, 0, 0))
    full.paste(layer, (x, y))
    if clip:
        mask = Image.new("L", img.size, 0)
        ImageDraw.Draw(mask).rectangle([clip[0], clip[1], clip[2] - 1, clip[3] - 1], fill=255)
        a = full.split()[3]
        from PIL import ImageChops
        full.putalpha(ImageChops.multiply(a, mask))
    img.alpha_composite(full)

def draw_region(img, r, rc, origin, clip):
    k = SCALE
    x, y, w, h = (rc[0] - origin[0]) * k, (rc[1] - origin[1]) * k, rc[2] * k, rc[3] * k
    cl = clip and ((clip[0] - origin[0]) * k, (clip[1] - origin[1]) * k, (clip[2] - origin[0]) * k, (clip[3] - origin[1]) * k)
    if r.kind == "tex":
        if w < 0.5 or h < 0.5: return
        W, H = max(1, int(round(w))), max(1, int(round(h)))
        if r.color is not None:
            c = r.color
            a = c[4] if c[4] is not None else 1
            if a <= 0: return
            layer = Image.new("RGBA", (W, H), (int(c[1] * 255), int(c[2] * 255), int(c[3] * 255), int(a * 255)))
            paste(img, layer, x, y, cl)
        elif r.file:
            src = media(r.file)
            if src is None: return
            tc = r.tc
            if tc:
                sw, sh = src.size
                box = (int(tc[1] * sw), int(tc[3] * sh), max(int(tc[1] * sw) + 1, int(tc[2] * sw)), max(int(tc[3] * sh) + 1, int(tc[4] * sh)))
                src = src.crop(box)
            layer = src.resize((W, H), Image.LANCZOS)
            vc = r.vc
            if vc:
                rr, gg, bb, aa = layer.split()
                rr = rr.point(lambda v: v * vc[1]); gg = gg.point(lambda v: v * vc[2]); bb = bb.point(lambda v: v * vc[3])
                aa = aa.point(lambda v: v * (vc[4] if vc[4] is not None else 1))
                layer = Image.merge("RGBA", (rr, gg, bb, aa))
            paste(img, layer, x, y, cl)
    else:
        if not r.text: return
        size = (r.size or 12) * k
        base = (r.color[1], r.color[2], r.color[3]) if r.color else (1, 1, 1)
        lines, mw, mh = layout_text(r.text, size, r.serif or False, w if (r.wrap and w) else 0, (r.spacing or 0) * k, base)
        f = font(size, r.serif or False)
        lh = size + 3 * k + (r.spacing or 0) * k
        W, H = int(max(w, mw)) + 4, int(max(h, mh)) + 4
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for i, ln in enumerate(lines):
            lw = sum(t[3] for t in ln)
            ox = 0
            if r.justify == "CENTER": ox = (w - lw) / 2
            elif r.justify == "RIGHT": ox = w - lw
            for kind, val, c, tw in ln:
                col = (int(c[0] * 255), int(c[1] * 255), int(c[2] * 255), 255)
                if kind == "i":
                    d.text((ox, i * lh), val, font=glyph_font(size), fill=col)
                else:
                    d.text((ox, i * lh), val, font=f, fill=col)
                ox += tw
        paste(img, layer, x, y, cl)

def shot(name, frames, pad=24, bg=None):
    bg = bg or ((0, 0, 0, 0) if os.environ.get("RENDER_ALPHA") else (52, 44, 36, 255))
    rs = R()
    rects = [rs.rect(f) for f in frames if f is not None and f.shown]
    rects = [r for r in rects if r]
    if not rects:
        print("nothing to draw for", name); return
    x0 = min(r[0] for r in rects) - pad; y0 = min(r[1] for r in rects) - pad
    x1 = max(r[0] + r[2] for r in rects) + pad; y1 = max(r[1] + r[3] for r in rects) + pad
    img = Image.new("RGBA", (int((x1 - x0) * SCALE), int((y1 - y0) * SCALE)), bg)
    for f in frames:
        if f is None or not f.shown: continue
        # draw the frame's own regions, then children (the frame itself has no rect-less parent issues)
        draw_frame(img, rs, f, (x0, y0), None)
    p = os.path.join(outdir, name + ".png")
    (img if os.environ.get("RENDER_ALPHA") else img.convert("RGB")).save(p)
    print("saved", p)

lua.execute(open(os.path.join(root, "tests", "zone_names.lua"), encoding="utf-8").read())
STATE_LUA = open(os.path.join(root, "tests", "render_state.lua"), encoding="utf-8").read()
lua.execute(STATE_LUA)
lua.execute("FIRE('ADDON_LOADED','FuckIForget'); FIRE('PLAYER_LOGIN')")
shot("setup_level34", [g.FuckIForgetSetup])
lua.execute("FuckIForgetSetup:Hide(); SlashCmdList.FUCKIFORGET('')")
shot("locked_level34", [g.FuckIForgetLocked])
lua.execute("FuckIForgetLocked:Hide(); RENDER_STATE_60(); FIRE('PLAYER_LEVEL_UP', 60); FIRE('TRADE_SKILL_SHOW'); FIRE('QUEST_LOG_UPDATE')")
for tab in ["weekly", "cooldowns", "raids", "preraid", "rep", "darkmoon"]:
    lua.execute("FuckIForget.Window.Show('%s'); FuckIForget.Refresh(true)" % tab)
    shot("window_" + tab, [g.FuckIForgetWindow])
lua.execute("FuckIForget.Window.Show('preraid')")
shot("box", [g.FuckIForgetBox])
lua.execute("FuckIForgetDB.setupDone = true; FuckIForget.Setup.Show()")
shot("setup_level60", [g.FuckIForgetSetup])

lua.execute("FuckIForget.Window.Show('rep')")
lua.execute("for _, o in ipairs(OBJS) do if o.data and o.data.name == 'Stormwind' and o.shown then o.scripts.OnClick(o) break end end")
shot("window_rep_detail", [g.FuckIForgetWindow])
lua.execute("FuckIForget.Window.Show('preraid')")
shot("window_preraid", [g.FuckIForgetWindow])
