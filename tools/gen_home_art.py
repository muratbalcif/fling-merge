"""Generates the home screen art: scenery, wooden logo sign, large mascots, foliage, card art, icons.

Run: python3 tools/gen_home_art.py [name ...]   (needs Pillow). Output: assets/ui/home/<name>.png
Everything is original and drawn from shapes; the mascots are the same fruit characters as
gen_theme_art.py with bigger shapes and livelier faces. Drawn large, then downsampled.
"""
import math, os, random, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui", "home")


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def dark(h, k):
    return lerp(rgb(h) if isinstance(h, str) else h, (30, 10, 60), k)


def light(h, k):
    return lerp(rgb(h) if isinstance(h, str) else h, (255, 255, 255), k)


def wave(x0, x1, y, amp, freq, ph, bottom, n=80):
    top = [(x0 + (x1 - x0) * i / n, y + math.sin(i / n * math.tau * freq + ph) * amp) for i in range(n + 1)]
    return top + [(x1, bottom), (x0, bottom)]


class Pic:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    # masks
    def m(self, fn):
        im = Image.new("L", (self.w, self.h), 0)
        fn(ImageDraw.Draw(im))
        return im

    def ell(self, cx, cy, rx, ry=None):
        ry = rx if ry is None else ry
        return self.m(lambda d: d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=255))

    def poly(self, pts):
        return self.m(lambda d: d.polygon(pts, fill=255))

    def rr(self, x0, y0, x1, y1, r):
        return self.m(lambda d: d.rounded_rectangle((x0, y0, x1, y1), r, fill=255))

    def stroke(self, pts, w):
        """Round-capped thick line."""
        def f(d):
            d.line(pts, fill=255, width=int(w), joint="curve")
            for x, y in pts:
                d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)
        return self.m(f)

    def leafm(self, x, y, ang, size, fat=0.34):
        ca, sa = math.cos(ang), math.sin(ang)
        up = [(i / 24 * size, math.sin((i / 24) ** 0.85 * math.pi) * size * fat) for i in range(25)]
        pts = up + [(a, -b) for a, b in reversed(up)]
        return self.poly([(x + a * ca - b * sa, y + a * sa + b * ca) for a, b in pts])

    # paint
    def fill(self, mask, col, a=1.0):
        lay = Image.new("RGBA", (self.w, self.h), tuple(col[:3]) + (255,))
        lay.putalpha(mask if a >= 1 else mask.point(lambda v: int(v * a)))
        self.img.alpha_composite(lay)

    def glow(self, cx, cy, r, col, a):
        self.fill(self.ell(cx, cy, r * 0.62).filter(ImageFilter.GaussianBlur(r * 0.26)), col, a)

    def shape(self, mask, top, bottom, edge=14, hi=0.45, lo=0.35, line=None, lw=0, shadow=0):
        """Soft 3D look: vertical gradient, lit upper edge, darker lower edge, optional dark outline."""
        bb = mask.getbbox()
        if not bb:
            return
        top = rgb(top) if isinstance(top, str) else top
        bottom = rgb(bottom) if isinstance(bottom, str) else bottom
        if shadow:
            sh = ImageChops.offset(mask, 0, shadow).filter(ImageFilter.GaussianBlur(shadow * 0.8))
            self.fill(sh, (25, 12, 60), 0.35)
        if line:
            self.fill(grow(mask, lw), rgb(line) if isinstance(line, str) else line)
        g = Image.new("L", (self.w, self.h), 0)
        g.paste(Image.linear_gradient("L").resize((bb[2] - bb[0], bb[3] - bb[1])), bb[:2])
        body = Image.composite(Image.new("RGB", g.size, bottom), Image.new("RGB", g.size, top), g).convert("RGBA")
        body.putalpha(mask)
        self.img.alpha_composite(body)
        if edge:
            soft = mask.filter(ImageFilter.GaussianBlur(edge * 0.5))
            up = ImageChops.subtract(mask, ImageChops.offset(soft, int(edge * 0.3), edge))
            dn = ImageChops.subtract(mask, ImageChops.offset(soft, -int(edge * 0.3), -edge))
            b = ImageFilter.GaussianBlur(edge * 0.35)
            self.fill(ImageChops.multiply(dn.filter(b), mask), lerp(bottom, (40, 10, 50), 0.55), lo)
            self.fill(ImageChops.multiply(up.filter(b), mask), (255, 255, 255), hi)

    def ball(self, mask, col, lw=10):
        """Glossy fruit body lit from the top-left."""
        bb = mask.getbbox()
        cx, cy = (bb[0] + bb[2]) / 2, (bb[1] + bb[3]) / 2
        r = max(bb[2] - bb[0], bb[3] - bb[1]) / 2
        self.shape(mask, light(col, 0.16), lerp(rgb(col), dark(col, 0.5), 0.45), edge=int(r * 0.16), hi=0.25, lo=0.55,
                   line=dark(col, 0.55), lw=lw)
        hl = self.ell(cx - r * 0.3, cy - r * 0.34, r * 0.55, r * 0.45).filter(ImageFilter.GaussianBlur(r * 0.22))
        self.fill(ImageChops.multiply(hl, mask), light(col, 0.6), 0.55)
        gl = self.ell(cx - r * 0.46, cy - r * 0.56, r * 0.2, r * 0.1).filter(ImageFilter.GaussianBlur(r * 0.03))
        self.fill(ImageChops.multiply(gl, mask), (255, 255, 255), 0.75)

    def leaf(self, x, y, ang, size, col="#4FBF4A", fat=0.34, lw=6):
        mk = self.leafm(x, y, ang, size, fat)
        self.shape(mk, light(col, 0.18), dark(col, 0.28), edge=max(4, int(size * 0.07)), hi=0.4, lo=0.3,
                   line=dark(col, 0.6) if lw else None, lw=lw)
        vein = self.stroke([(x + math.cos(ang) * size * t, y + math.sin(ang) * size * t) for t in (0.1, 0.8)], max(2, size * 0.025))
        self.fill(vein, dark(col, 0.45), 0.5)

    def face(self, cx, cy, s, eyes="oo"):
        """Laughing face; eyes: per eye 'o' open, '^' happy closed, '>' wink."""
        ink = (58, 18, 34)
        for sx in (-1, 1):
            self.fill(self.ell(cx + sx * s * 0.56, cy + s * 0.2, s * 0.16, s * 0.1).filter(ImageFilter.GaussianBlur(s * 0.03)), (255, 92, 110), 0.6)
        for k, sx in enumerate((-1, 1)):
            x, y, r = cx + sx * s * 0.34, cy - s * 0.06, s * 0.15
            if eyes[k] == "o":
                self.fill(self.ell(x, y, r, r * 1.25), ink)
                self.fill(self.ell(x - r * 0.25, y - r * 0.5, r * 0.42), (255, 255, 255))
                self.fill(self.ell(x + r * 0.35, y + r * 0.5, r * 0.2), (255, 255, 255), 0.9)
            else:
                pts = [(x + math.cos(a) * r * 1.1, y + r * 0.45 + math.sin(a) * r * 1.05) for a in [math.pi + math.pi * i / 12 for i in range(13)]]
                self.fill(self.stroke(pts, s * 0.07), ink)
        mw, mh, my = s * 0.24, s * 0.3, cy + s * 0.13
        mouth = self.m(lambda d: d.chord((cx - mw, my - mh, cx + mw, my + mh), 0, 180, fill=255))
        self.fill(grow(mouth, int(s * 0.03)), ink)
        self.fill(mouth, (150, 24, 48))
        self.fill(ImageChops.multiply(mouth, self.ell(cx, my + mh * 0.95, mw * 0.72, mh * 0.5)), (255, 112, 132))

    def star(self, x, y, r, col=(255, 240, 180), a=1.0):
        pts = []
        for i in range(8):
            t = math.pi / 4 * i - math.pi / 2
            q = r if i % 2 == 0 else r * 0.3
            pts.append((x + math.cos(t) * q, y + math.sin(t) * q))
        self.fill(self.poly(pts), col, a)

    def save(self, name, w, sticker=0):
        if sticker:  # thin light rim so characters separate from the scenery
            under = Pic(self.w, self.h)
            under.fill(grow(self.img.getchannel("A").point(lambda v: 255 if v > 100 else 0), sticker), (255, 246, 226), 0.9)
            under.img.alpha_composite(self.img)
            self.img = under.img
        os.makedirs(OUT, exist_ok=True)
        self.img.resize((w, round(self.h * w / self.w)), Image.LANCZOS).save(os.path.join(OUT, name + ".png"), optimize=True)
        print("ok", name)


def grow(mask, r):
    """Rounded dilation (blur + threshold steps keep it fast at large sizes)."""
    r = int(r)
    while r > 0:
        k = min(r, 7)
        mask = mask.filter(ImageFilter.MaxFilter(3 if k < 2 else 2 * k + 1))
        r -= k
    return mask.filter(ImageFilter.GaussianBlur(3)).point(lambda v: max(0, min(255, (v - 90) * 4)))


def union(*ms):
    out = ms[0]
    for k in ms[1:]:
        out = ImageChops.lighter(out, k)
    return out


def smooth(mask, r):
    return mask.filter(ImageFilter.GaussianBlur(r)).point(lambda v: max(0, min(255, (v - 118) * 12)))


# --- mascots -------------------------------------------------------------------------------

def crown(p, cx, cy, s, tilt):
    def t(x, y):
        c, n = math.cos(tilt), math.sin(tilt)
        return (cx + (x * c - y * n) * s, cy + (x * n + y * c) * s)
    pts = [t(*q) for q in [(-1, .55), (-1.12, -.42), (-.5, .02), (0, -.8), (.5, .02), (1.12, -.42), (1, .55)]]
    body = smooth(p.poly(pts), 7)
    p.shape(body, "#FFE36B", "#F09A14", edge=int(s * .13), hi=.55, lo=.45, line="#8A4A08", lw=7)
    p.shape(p.stroke([t(-.98, .52), t(0, .64), t(.98, .52)], s * .24), "#FFD84A", "#E88A10", edge=8, line="#8A4A08", lw=5)
    for q in [(-1.12, -.5), (0, -.9), (1.12, -.5)]:
        p.shape(p.ell(*t(*q), s * .17), "#FFF0A0", "#F5A91E", edge=8, line="#8A4A08", lw=5)
    p.shape(p.ell(*t(0, .16), s * .17, s * .21), "#FF7FB0", "#D81E62", edge=8, hi=.6, line="#8A4A08", lw=4)


def strawberry():
    p = Pic(1024, 1024)
    for pts in ([(300, 640), (205, 600), (150, 520)], [(730, 640), (830, 640), (892, 590)]):  # waving arms
        p.shape(union(p.stroke(pts, 62), p.ell(*pts[-1], 48)), "#F0506A", "#C22340", edge=14, line="#7A1030", lw=9)
    body = smooth(union(p.ell(400, 520, 205, 200), p.ell(624, 520, 205, 200), p.poly([(205, 560), (819, 560), (600, 900), (512, 945), (424, 900)])), 34)
    p.ball(body, "#EE3F55")
    for x, y in [(290, 440), (400, 385), (640, 385), (740, 450), (262, 560), (766, 570), (330, 690), (700, 690), (400, 790), (512, 850), (625, 790)]:
        p.fill(p.ell(x, y + 3, 12, 17), (150, 20, 40), .5)
        p.fill(p.ell(x, y, 10, 15), (255, 214, 120))
    for a in (-2.95, -.2, -2.35, -.8, -1.57):
        p.leaf(512, 335, a + .0, 225, "#4DB848", .3)
    p.face(512, 575, 330, "o^")
    crown(p, 590, 205, 132, .22)
    p.save("hero_strawberry", 512, 9)


def orange():
    p = Pic(1024, 1024)
    p.ball(p.ell(512, 585, 372, 350), "#FF9820")
    random.seed(3)
    for i in range(46):
        a, r = i * 2.4, 320 * math.sqrt((i + .5) / 46)
        p.fill(p.ell(512 + math.cos(a) * r, 585 + math.sin(a) * r, 6), (214, 104, 10), .4)
    p.shape(p.rr(492, 190, 534, 275, 16), "#8A5A2E", "#5A3418", edge=6)
    p.leaf(505, 245, -2.75, 270, "#4DB848")
    p.leaf(520, 235, -.55, 270, "#58C450")
    p.face(512, 600, 370, "^^")
    p.save("hero_orange", 420, 9)


def banana():
    p = Pic(1024, 1024)
    n = 40
    out, inn = [], []
    for i in range(n + 1):  # crescent, thick in the middle
        t = i / n
        a = math.pi * (0.98 - 0.96 * t)
        half = 40 + 128 * math.sin(math.pi * t) ** .75
        cx, cy = 512 + math.cos(a) * 330, 330 + math.sin(a) * 330
        out.append((cx + math.cos(a) * half, cy + math.sin(a) * half))
        inn.append((cx - math.cos(a) * half, cy - math.sin(a) * half))
    body = smooth(p.poly(out + inn[::-1]), 14)
    p.shape(p.stroke([(842, 330), (858, 235)], 66), "#C99A32", "#8A6420", edge=10, line="#5A3A14", lw=8)
    p.ball(body, "#FFD02E")
    p.fill(ImageChops.multiply(p.ell(185, 325, 46, 34), body), (110, 70, 26))
    p.shape(p.rr(818, 190, 898, 245, 18), "#7A5226", "#4A2E12", edge=6)
    p.face(512, 630, 300, "^^")
    p.save("hero_banana", 420, 9)


def pineapple():
    p = Pic(1024, 1024)
    for a, s, c in [(-2.75, 270, "#349A44"), (-.4, 270, "#349A44"), (-2.3, 320, "#43AC48"), (-.85, 320, "#43AC48"), (-1.85, 350, "#53BE50"), (-1.25, 350, "#53BE50"), (-1.57, 330, "#66CC5C")]:
        p.leaf(512, 400, a, s, c, .2)
    body = p.ell(512, 655, 285, 305)
    p.ball(body, "#FFC02A")
    ln = Image.new("L", (1024, 1024), 0)
    d = ImageDraw.Draw(ln)
    for k in range(-9, 10):
        for sg in (-1, 1):  # curved lattice follows the round body
            d.line([(512 + k * 92 + sg * (y - 655) * .75 + 0, y) for y in range(340, 975, 12)], fill=255, width=11)
    p.fill(ImageChops.multiply(ln, body), (206, 122, 10), .55)
    p.fill(p.ell(512, 665, 200, 130).filter(ImageFilter.GaussianBlur(30)), (255, 204, 70), .7)
    p.face(512, 650, 310, "^^")
    p.save("hero_pineapple", 420, 9)


def grapes():
    p = Pic(1024, 1024)
    p.shape(p.stroke([(520, 260), (540, 170), (600, 120)], 44), "#9A6A38", "#5E3A1A", edge=8, line="#3E2410", lw=6)
    for x, y in [(290, 400), (440, 345), (600, 345), (745, 410), (225, 560), (810, 570), (300, 715), (725, 725), (400, 850), (560, 880), (660, 830), (512, 560), (400, 540), (640, 550), (430, 700), (600, 705)]:
        p.ball(p.ell(x, y, 128), "#8A46DC", 8)
    p.leaf(530, 280, -2.7, 270, "#4DB848")
    p.leaf(540, 280, -.35, 270, "#58C450")
    p.face(512, 600, 350, "o^")
    p.save("hero_grapes", 420, 9)


def apple():
    p = Pic(1024, 1024)
    body = smooth(union(p.ell(385, 590, 270, 290), p.ell(639, 590, 270, 290), p.ell(512, 720, 250, 200)), 26)
    p.shape(p.stroke([(512, 330), (530, 190)], 44), "#8A5A2E", "#5A3418", edge=8, line="#3E2410", lw=6)
    p.ball(body, "#EC3A40")
    p.leaf(535, 265, -.4, 290, "#58C450")
    p.face(512, 610, 360, "^^")
    p.save("hero_apple", 420, 9)


# --- logo ------------------------------------------------------------------------------------

## letter skeletons in a 0..1 box (height 1): width, list of strokes
GLYPHS = {
    "F": (.56, [[(0, 1), (0, 0), (.56, 0)], [(0, .5), (.44, .5)]]),
    "L": (.52, [[(0, 0), (0, 1), (.52, 1)]]),
    "I": (.0, [[(0, 0), (0, 1)]]),
    "N": (.64, [[(0, 1), (0, 0), (.64, 1), (.64, 0)]]),
    "G": (.72, [[(.36 + math.cos(a) * .37, .5 + math.sin(a) * .5) for a in [-.75 - (math.tau - 1.35) * i / 90 for i in range(91)]] + [(.72, .56), (.46, .56)]]),
    "M": (.8, [[(0, 1), (.06, 0), (.4, .62), (.74, 0), (.8, 1)]]),
    "E": (.54, [[(.54, 0), (0, 0), (0, 1), (.54, 1)], [(0, .5), (.42, .5)]]),
    "R": (.58, [[(0, 1), (0, 0), (.3, 0)] + [(.3 + math.sin(a) * .28, .28 - math.cos(a) * .28) for a in [math.pi * i / 40 for i in range(41)]] + [(0, .56)], [(.28, .56), (.58, 1)]]),
}


def word(p, text, cy, h, w, arc, face, side, gap):
    """Chunky round letters on a gentle arc: outline, extrusion, lit face."""
    total = sum(GLYPHS[c][0] * h + w for c in text) + gap * (len(text) - 1)
    x = p.w / 2 - total / 2
    strokes = []
    for c in text:
        gw = GLYPHS[c][0] * h
        mid = x + (gw + w) / 2
        u = (mid - p.w / 2) / (total / 2)
        rot, oy = u * arc * .0022, arc * u * u
        for s in GLYPHS[c][1]:
            pts = []
            for px, py in s:
                dx, dy = x + w / 2 + px * h - mid, (py - .5) * h
                pts.append((mid + dx * math.cos(rot) - dy * math.sin(rot), cy + oy + dx * math.sin(rot) + dy * math.cos(rot)))
            strokes.append(pts)
        x += gw + w + gap
    mk = lambda ww: union(*[p.stroke(s, ww) for s in strokes])
    rim, core = mk(w + 58), mk(w)
    p.fill(ImageChops.offset(rim, 0, 34).filter(ImageFilter.GaussianBlur(14)), (20, 8, 50), .5)
    for d in range(26, -1, -2):
        p.fill(ImageChops.offset(rim, 0, d), (44, 28, 104) if d else (62, 42, 138))
    for d in range(18, 0, -2):
        p.fill(ImageChops.offset(core, 0, d), rgb(side))
    p.shape(core, face[0], face[1], edge=18, hi=.75, lo=.28)


def logo():
    p = Pic(2048, 1360)
    for x, y, a, s in [(300, 330, -2.6, 330), (330, 520, 2.9, 300), (1740, 330, -.5, 330), (1720, 540, .3, 300), (700, 190, -2.7, 240), (1380, 190, -.44, 240), (270, 900, 2.6, 260), (1790, 900, .5, 260)]:
        p.leaf(x, y, a, s, "#4DB848", .33, 8)
    wood = smooth(p.poly([(360, 170), (700, 95), (1024, 70), (1350, 95), (1690, 170), (1770, 420), (1745, 640), (1880, 820), (1840, 1130), (1700, 1240), (1024, 1180), (350, 1240), (205, 1130), (170, 820), (305, 640), (280, 420)]), 46)
    p.shape(wood, "#A8694A", "#6E3B33", edge=34, hi=.35, lo=.5, line="#40202E", lw=16, shadow=30)
    inner = wood.filter(ImageFilter.GaussianBlur(40)).point(lambda v: 255 if v > 235 else 0).filter(ImageFilter.GaussianBlur(4))
    p.fill(inner, (92, 48, 46), .55)
    random.seed(5)
    grain = Image.new("L", (p.w, p.h), 0)
    d = ImageDraw.Draw(grain)
    for y0 in range(130, 1240, 62):
        ph = random.random() * 6
        d.line([(x, y0 + math.sin(x / 210 + ph) * 13) for x in range(150, 1900, 20)], fill=255, width=6)
    p.fill(ImageChops.multiply(grain, wood), (62, 28, 36), .45)
    word(p, "FLING", 390, 290, 118, 26, ("#FFFFFF", "#CFC4F2"), "#8F7FCB", 32)
    word(p, "MERGE", 822, 318, 126, 38, ("#FFE467", "#FFB01E"), "#D9700F", 28)
    p.save("logo", 1024)


# --- scenery ---------------------------------------------------------------------------------

def scene():
    W, H = 1620, 2100
    p = Pic(W, H)
    full = Image.new("L", (W, H), 255)
    p.shape(full, "#3B45B8", "#C79AE0", edge=0)
    p.fill(p.poly([(0, 0), (W, 0), (W, 520), (0, 520)]).filter(ImageFilter.GaussianBlur(200)), rgb("#3440B0"), .7)
    p.fill(p.ell(W / 2, 940, 1100, 260).filter(ImageFilter.GaussianBlur(120)), rgb("#F2A8C8"), .6)  # sunset band
    for i in range(14):  # rays behind the mascot
        a = math.tau * i / 14 + .1
        q = [(W / 2, 640)] + [(W / 2 + math.cos(a + k) * 1000, 640 + math.sin(a + k) * 1000) for k in (-.09, .09)]
        p.fill(p.poly(q).filter(ImageFilter.GaussianBlur(14)), (255, 240, 220), .06)
    p.glow(W / 2, 640, 620, (255, 214, 190), .5)
    p.glow(W / 2, 620, 340, (255, 238, 205), .55)

    def cloud(x, y, s, a):
        k = union(*[p.ell(x + dx * s, y + dy * s, r * s) for dx, dy, r in [(-150, 20, 70), (-70, -35, 95), (40, -60, 120), (150, -5, 85), (230, 30, 55)]], p.rr(x - 220 * s, y + 10 * s, x + 285 * s, y + 90 * s, 40 * s))
        q = Pic(W, H)
        q.shape(k, "#FFE3F0", "#B79BE6", edge=int(34 * s), hi=.6, lo=.12)
        q.img.putalpha(q.img.getchannel("A").point(lambda v: int(v * a)))
        p.img.alpha_composite(q.img)
    cloud(70, 640, 1.15, .85); cloud(1560, 700, 1.1, .8); cloud(330, 330, .6, .4); cloud(1260, 400, .5, .35)
    for x, y, r in [(520, 660, 26), (1200, 600, 28), (1165, 640, 12), (180, 300, 14), (1420, 250, 16), (860, 330, 12)]:
        p.star(x, y, r, (255, 246, 214), .9)
    # mountains
    p.shape(p.poly([(0, 1010), (90, 930), (200, 1000), (330, 900), (470, 1010), (760, 1130), (760, 1250), (0, 1250)]), "#7A78CF", "#8F93DC", edge=10, hi=.25, lo=0)
    p.shape(p.poly([(860, 1150), (1130, 1010), (1240, 1060), (1360, 960), (1620, 900), (1620, 1250), (1000, 1250)]), "#7F7FD4", "#93A0E0", edge=10, hi=.25, lo=0)
    p.shape(smooth(p.poly(wave(0, W, 1130, 26, 2.2, .4, 1300)), 6), "#4E8E92", "#4B9A86", edge=14, hi=.25, lo=0)
    # lake
    p.shape(p.poly([(0, 1180), (W, 1180), (W, 1640), (0, 1640)]), "#74C4F2", "#3E7FD6", edge=0)
    random.seed(8)
    for i in range(60):
        y = 1195 + random.random() ** 1.4 * 400
        x, l = random.random() * W, 40 + random.random() * 130 * (y - 1100) / 300
        p.fill(p.rr(x, y, x + l, y + 5, 2), (255, 255, 255), .3)
    p.fill(p.ell(W / 2, 1290, 360, 90).filter(ImageFilter.GaussianBlur(45)), (255, 226, 214), .5)
    # cliff with waterfall
    cliff = smooth(p.poly([(1280, 1235), (1310, 1120), (1335, 960), (1420, 905), (1620, 860), (1620, 1290)]), 16)
    p.shape(cliff, "#8E6E86", "#57506F", edge=22, hi=.25, lo=.4)
    for x, y0, y1 in [(1345, 1010, 1190), (1590, 950, 1200)]:
        p.fill(p.stroke([(x, y0), (x + 8, y1)], 10), (60, 44, 84), .4)
    fall = smooth(p.poly([(1405, 925), (1545, 900), (1562, 1080), (1580, 1250), (1375, 1250), (1392, 1080)]), 10)
    p.shape(fall, "#E4FAFF", "#62B8F4", edge=12, hi=.4, lo=.1)
    for k, x in enumerate([1420, 1445, 1470, 1500, 1530]):
        p.fill(p.stroke([(x, 930 + k * 9 % 30), (x + (x - 1475) * .2, 1215)], 9), (255, 255, 255), .6)
    for x, y, r in [(1370, 1250, 34), (1420, 1262, 42), (1480, 1258, 46), (1540, 1262, 42), (1595, 1250, 34)]:
        p.fill(p.ell(x, y, r, r * .6).filter(ImageFilter.GaussianBlur(5)), (240, 252, 255), .85)

    def bush(x, y, s, col):
        k = union(*[p.ell(x + dx * s, y + dy * s, r * s) for dx, dy, r in [(-95, 20, 62), (-40, -25, 72), (35, -35, 78), (100, 15, 64), (0, 30, 80)]])
        p.shape(k, light(col, .2), dark(col, .3), edge=int(26 * s), hi=.35, lo=.3)
    bush(1350, 925, .8, "#4FA85A"); bush(1590, 850, 1.0, "#58B45C"); bush(1300, 1225, .6, "#3F9660")
    # tree
    p.shape(smooth(p.poly([(80, 1160), (150, 1160), (150, 1290), (195, 1370), (30, 1370), (78, 1290)]), 8), "#8A5A44", "#5A3640", edge=12, line=None)
    for x, y, s in [(110, 1130, 1.25), (30, 1070, 1.05), (185, 1065, 1.05), (108, 1010, 1.1)]:
        bush(x, y, s, "#4CA35C")
    # shores and foreground meadow
    p.shape(smooth(p.poly([(0, 1290), (150, 1300), (330, 1370), (470, 1450), (640, 1530), (640, 1700), (0, 1700)]), 14), "#8CCB5C", "#3F9A5A", edge=22, hi=.4, lo=.1)
    p.shape(smooth(p.poly([(W, 1270), (1440, 1290), (1290, 1370), (1140, 1460), (980, 1530), (980, 1700), (W, 1700)]), 14), "#86C85C", "#3C9458", edge=22, hi=.4, lo=.1)
    p.shape(smooth(p.poly(wave(-40, W + 40, 1560, 38, .5, 3.5, H + 40)), 10), "#93CF58", "#3E9A5E", edge=26, hi=.4, lo=0)
    path = p.ell(W / 2, 1960, 980, 330)
    p.fill(path.filter(ImageFilter.GaussianBlur(12)), (190, 226, 110), .3)
    bush(70, 1660, 1.2, "#3E9C62"); bush(1560, 1650, 1.2, "#58B050"); bush(1440, 1700, .7, "#469F56"); bush(205, 1710, .7, "#4FAA56")

    def flower(x, y, s):
        p.fill(p.stroke([(x, y), (x + 4 * s, y + 60 * s)], 8 * s), (62, 140, 74))
        for i in range(5):
            a = math.tau * i / 5 - 1.57
            p.shape(p.ell(x + math.cos(a) * 26 * s, y + math.sin(a) * 26 * s, 21 * s), "#FFC4DC", "#F58AB4", edge=max(3, int(6 * s)))
        p.fill(p.ell(x, y, 13 * s), (255, 214, 92))
    for x, y, s in [(100, 1530, 1.35), (1555, 1555, 1.2), (1120, 1585, .95), (720, 1570, .75), (630, 1600, .55), (290, 1600, .6), (1250, 1625, .6)]:
        flower(x, y, s)
    # melt into the purple of the lower screen
    fade = Image.new("L", (W, H), 255)
    fd = ImageDraw.Draw(fade)
    for y in range(1600, H):
        t = (y - 1600) / (H - 1600)
        fd.line((0, y, W, y), fill=int(255 * (1 - t * t * (3 - 2 * t))))
    p.img.putalpha(fade)
    p.save("scene", 1080)


def foliage():
    """Top-left corner leaves; mirrored / flipped in code for the other corners."""
    p = Pic(1024, 700)
    for x, y, a, s, c in [(-40, 260, .95, 420, "#2F8A4A"), (300, -60, .75, 430, "#2F8A4A"), (560, -80, .5, 420, "#35934A"),
                          (-60, 60, .85, 520, "#46A84A"), (140, -70, .95, 540, "#4DB04C"), (420, -90, .8, 440, "#58BC4E"), (-50, -60, .55, 520, "#66C654"), (-70, 180, .35, 330, "#58BC4E")]:
        p.leaf(x, y, a, s, c, .24, 0)
    p.save("foliage", 512)


# --- card art and icons -------------------------------------------------------------------------

def card_map():
    p = Pic(1200, 760)
    x = [150, 420, 700, 1010]
    for i in range(3):
        up, dn = (26, -26) if i % 2 == 0 else (-26, 26)
        fold = p.poly([(x[i], 210 + up), (x[i + 1], 210 + dn), (x[i + 1], 660 + dn), (x[i], 660 + up)])
        p.shape(fold, "#FFF6E0" if i % 2 == 0 else "#F3DFBC", "#F6E2BE" if i % 2 == 0 else "#E2C898", edge=8, hi=.5, lo=.25, shadow=14)
    for pts in ([(200, 560), (300, 360), (350, 420), (400, 380), (480, 560)], [(640, 600), (750, 470), (800, 520), (850, 480), (930, 600)]):
        p.shape(smooth(p.poly(pts), 8), "#8FD66A", "#3FA456", edge=14)
    pts = [(270, 520), (400, 440), (520, 455), (640, 510), (760, 450), (850, 350)]
    for i in range(len(pts) - 1):
        for k in (0, .5):
            a, b = [(pts[i][0] + (pts[i + 1][0] - pts[i][0]) * t, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * t) for t in (k + .06, k + .32)]
            p.fill(p.stroke([a, b], 17), (112, 74, 50))
    pin = smooth(union(p.ell(880, 170, 118), p.poly([(778, 225), (982, 225), (880, 400)])), 12)
    p.shape(pin, "#FF6A78", "#D32446", edge=22, line="#8A1436", lw=6, shadow=14)
    p.shape(p.ell(880, 168, 48), "#FFFFFF", "#F3E4EC", edge=8)
    cl = union(p.ell(150, 200, 78), p.ell(245, 150, 96), p.ell(345, 200, 74), p.rr(80, 180, 410, 272, 46))
    p.shape(cl, "#FFFFFF", "#E8DDF2", edge=16, lo=.12, shadow=12)
    p.save("card_map", 480)


def card_palette():
    p = Pic(1200, 760)
    body = smooth(union(p.ell(520, 420, 340, 250), p.ell(720, 340, 170, 150)), 20)
    hole = p.ell(610, 555, 62, 50)
    body = ImageChops.subtract(body, hole)
    p.shape(body, "#FFF0D2", "#E8C088", edge=24, hi=.5, lo=.35, line="#A9713E", lw=7, shadow=18)
    for x, y, c in [(330, 330, "#8C9A3A"), (500, 262, "#F0566A"), (300, 480, "#FF8E3A"), (440, 575, "#FFC22E"), (680, 290, "#5FA8F5")]:
        p.shape(p.ell(x, y, 64, 54), light(c, .15), dark(c, .15), edge=12, hi=.5)
    p.shape(p.stroke([(790, 370), (850, 300)], 74), "#6A5F9A", "#3E3670", edge=12)
    p.shape(smooth(p.poly([(690, 480), (735, 350), (800, 330), (840, 380), (800, 440)]), 8), "#5FA8F5", "#3A62C8", edge=12, hi=.5)
    p.shape(smooth(p.poly([(815, 290), (1010, 60), (1080, 40), (1075, 110), (880, 350)]), 12), "#F08A48", "#A8482C", edge=18, line="#6E2C22", lw=6)
    for x, y, r in [(170, 130, 60), (70, 300, 38), (1050, 520, 62), (960, 640, 30)]:
        p.star(x, y, r, (255, 240, 178))
    p.save("card_palette", 480)


GOLD = ("#FFE46A", "#F5A41C")


def icon_mission():
    p = Pic(512, 512)
    p.shape(p.rr(96, 86, 416, 470, 56), *GOLD, edge=18, line="#A8600A", lw=6)
    p.shape(p.rr(150, 146, 362, 416, 24), "#5A3FA8", "#46308C", edge=8, hi=.1)
    p.shape(p.rr(176, 40, 336, 126, 34), "#FFEFA0", "#F5B02E", edge=12, line="#A8600A", lw=6)
    p.shape(p.stroke([(196, 285), (242, 335), (322, 228)], 42), "#FFE97A", "#FFC22E", edge=8)
    p.save("icon_mission", 128)


def icon_trophy():
    p = Pic(512, 512)
    for s in (-1, 1):
        pts = [(256 + s * (150 + math.sin(t) * 62), 130 + 75 - math.cos(t) * 72) for t in [math.pi * i / 10 for i in range(11)]]
        p.shape(p.stroke(pts, 34), *GOLD, edge=6, line="#A8600A", lw=5)
    p.shape(p.rr(226, 300, 286, 420, 10), "#F5B02E", "#D98412", edge=8, line="#A8600A", lw=5)
    p.shape(p.rr(150, 396, 362, 462, 24), *GOLD, edge=12, line="#A8600A", lw=6)
    cup = smooth(p.poly([(100, 60), (412, 60), (396, 210), (330, 318), (256, 342), (182, 318), (116, 210)]), 14)
    p.shape(cup, *GOLD, edge=24, hi=.6, line="#A8600A", lw=6)
    p.save("icon_trophy", 128)


def icon_album():
    p = Pic(512, 512)
    p.shape(p.rr(92, 60, 430, 460, 44), "#E0559A", "#B2367A", edge=14, line="#7A1E58", lw=6)
    p.shape(p.rr(120, 82, 430, 430, 30), "#FFFFFF", "#E9DDF2", edge=8)
    p.shape(p.rr(92, 50, 404, 420, 44), "#FFA6D0", "#F0689F", edge=20, line="#7A1E58", lw=6)
    p.shape(p.rr(92, 50, 150, 420, 24), "#F27AAE", "#CF4688", edge=10)
    pts = [(278 + math.cos(-1.57 + math.pi / 5 * i) * (88 if i % 2 == 0 else 42), 232 + math.sin(-1.57 + math.pi / 5 * i) * (88 if i % 2 == 0 else 42)) for i in range(10)]
    p.shape(smooth(p.poly(pts), 8), "#FFF3B0", "#FFC93A", edge=10)
    p.save("icon_album", 128)


def icon_shirt():
    p = Pic(512, 512)
    k = p.poly([(170, 70), (342, 70), (400, 96), (492, 200), (412, 268), (376, 232), (376, 450), (136, 450), (136, 232), (100, 268), (20, 200), (112, 96)])
    k = ImageChops.subtract(smooth(k, 14), p.ell(256, 62, 66, 52))
    p.shape(k, "#DCCBFF", "#9A7CF0", edge=22, hi=.5, line="#5A3FA8", lw=6)
    p.save("icon_shirt", 128)


def icon_gear():
    p = Pic(512, 512)
    teeth = [p.stroke([(256, 256), (256 + math.cos(math.tau * i / 8) * 178, 256 + math.sin(math.tau * i / 8) * 178)], 84) for i in range(8)]
    k = ImageChops.subtract(smooth(union(p.ell(256, 256, 164), *teeth), 9), p.ell(256, 256, 70))
    p.shape(k, "#E4DAFA", "#A596D6", edge=22, hi=.55, line="#5A4A94", lw=6)
    p.save("icon_gear", 128)


def icon_gift():
    p = Pic(512, 512)
    for s in (-1, 1):
        bow = p.stroke([(256, 150), (256 + s * 60, 62), (256 + s * 130, 74), (256 + s * 118, 136), (256, 156)], 34)
        p.shape(bow, "#FF6A7C", "#D42C50", edge=8, line="#8A1436", lw=5)
    p.shape(p.rr(92, 220, 420, 462, 34), "#FFE9A8", "#F2B24A", edge=16, line="#A8600A", lw=6)
    p.shape(p.rr(66, 146, 446, 250, 28), "#FFF3C4", "#FFCB62", edge=14, line="#A8600A", lw=6)
    p.shape(p.rr(220, 146, 292, 462, 6), "#FF6A7C", "#D42C50", edge=8)
    p.save("icon_gift", 128)


def icon_coin():
    p = Pic(512, 512)
    p.shape(p.ell(256, 266, 222), "#F2A51E", "#C4700C", edge=12, line="#9A5408", lw=6)
    p.shape(p.ell(256, 250, 216), "#FFE772", "#FFB81E", edge=18, hi=.6)
    p.shape(p.ell(256, 250, 150), "#F7AE22", "#FFD54A", edge=12, hi=0, lo=.2)
    p.fill(p.ell(190, 176, 52, 26).filter(ImageFilter.GaussianBlur(8)), (255, 255, 255), .8)
    p.save("icon_coin", 128)


# --- settings icons (white glyphs, 512 canvas) ------------------------------------------------------

def glyph(name, *masks, cut=(), top="#FFFFFF", bottom="#DCD0FA", line=None):
    p = Pic(512, 512)
    k = union(*masks)
    for c in cut:
        k = ImageChops.subtract(k, c)
    p.shape(k, top, bottom, edge=14, hi=.3, lo=.2, line=line, lw=6 if line else 0, shadow=10)
    p.save("set_" + name, 96)


def arc(cx, cy, r, a0, a1, n=30):
    return [(cx + math.cos(a0 + (a1 - a0) * i / n) * r, cy + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n + 1)]


def ring(p, pts, w):
    return p.stroke(pts + [pts[0]], w)


def bell(p):
    body = smooth(p.poly([(92, 372)] + [(130, 320)] + arc(256, 210, 122, math.pi, math.tau) + [(382, 320), (420, 372)]), 12)
    return union(body, p.ell(256, 84, 30), p.ell(256, 402, 46, 40))


def settings_icons():
    p = Pic(512, 512)
    A = arc
    glyph("sound", smooth(p.poly([(70, 190), (150, 190), (266, 90), (266, 422), (150, 322), (70, 322)]), 10),
          p.stroke(A(270, 256, 92, -.8, .8), 34), p.stroke(A(270, 256, 168, -.85, .85), 34))
    glyph("vibration", p.rr(164, 74, 348, 438, 40), p.stroke([(108, 170), (84, 215), (112, 256), (84, 300), (108, 342)], 26),
          p.stroke([(404, 170), (428, 215), (400, 256), (428, 300), (404, 342)], 26), cut=[p.rr(196, 118, 316, 376, 14)])
    glyph("motion", ring(p, [(160, 110), (400, 256), (160, 402)], 62), cut=[p.poly([(196, 176), (330, 256), (196, 336)])])
    glyph("globe", ring(p, A(256, 256, 180, 0, math.tau), 34), p.stroke([(80, 256), (432, 256)], 28), p.stroke([(256, 80), (256, 432)], 28),
          p.stroke([(256 + math.cos(t) * 84, 256 + math.sin(t) * 178) for t in [math.tau * i / 60 for i in range(61)]], 28))
    glyph("bell_gold", bell(p), top="#FFE08A", bottom="#F59A3C", line="#A8600A")
    glyph("bell", bell(p))
    glyph("calendar", p.rr(84, 104, 428, 430, 52), p.rr(150, 60, 190, 150, 18), p.rr(322, 60, 362, 150, 18),
          cut=[ImageChops.subtract(p.rr(122, 196, 390, 392, 20), p.stroke([(190, 290), (238, 336), (324, 246)], 36))])
    glyph("history", p.stroke(A(268, 256, 168, -2.7, 2.5), 38), p.poly([(40, 150), (180, 160), (92, 268)]), p.stroke([(268, 164), (268, 262), (336, 306)], 34))
    layer = lambda y: smooth(p.poly([(256, y - 100), (452, y), (256, y + 100), (60, y)]), 8)
    glyph("layers", layer(170), ImageChops.subtract(layer(262), layer(214)), ImageChops.subtract(layer(354), layer(306)))
    glyph("clock", ring(p, A(256, 256, 176, 0, math.tau), 38), p.stroke([(256, 152), (256, 262), (330, 306)], 34))
    shield = smooth(p.poly([(256, 50), (430, 112), (424, 270), (372, 380), (256, 466), (140, 380), (88, 270), (82, 112)]), 12)
    inner = smooth(p.poly([(256, 98), (386, 144), (382, 262), (340, 350), (256, 412), (172, 350), (130, 262), (126, 144)]), 10)
    star = p.poly([(256 + math.cos(-1.57 + math.pi / 5 * i) * (88 if i % 2 == 0 else 40), 246 + math.sin(-1.57 + math.pi / 5 * i) * (88 if i % 2 == 0 else 40)) for i in range(10)])
    glyph("privacy", shield, cut=[star])
    glyph("shield", shield, cut=[ImageChops.subtract(inner, p.stroke([(186, 252), (240, 304), (330, 200)], 38))])
    glyph("consent", smooth(p.poly([(96, 200), (200, 200), (386, 96), (386, 400), (200, 306), (96, 306)]), 10), p.stroke([(160, 310), (190, 416)], 58), p.stroke([(436, 200), (436, 300)], 34))
    glyph("cart", p.stroke([(56, 96), (118, 96), (176, 330), (398, 330)], 34), ImageChops.subtract(smooth(p.poly([(128, 140), (456, 140), (410, 288), (164, 288)]), 8), p.rr(200, 196, 390, 226, 12)),
          p.ell(206, 402, 36), p.ell(370, 402, 36))
    glyph("replay", p.stroke(A(256, 256, 160, -2.9, -.35), 42), p.stroke(A(256, 256, 160, .25, 2.8), 42), p.poly([(456, 110), (446, 262), (322, 190)]), p.poly([(56, 402), (66, 250), (190, 322)]))
    glyph("device", p.rr(130, 50, 382, 462, 46), cut=[p.rr(168, 100, 344, 388, 12), p.ell(256, 424, 18)])
    glyph("tutorial", smooth(p.poly([(40, 200), (256, 100), (472, 200), (256, 300)]), 8), ImageChops.subtract(p.rr(130, 250, 382, 392, 40), p.poly([(40, 226), (256, 326), (472, 226), (472, 100), (40, 100)])), p.stroke([(440, 210), (440, 350)], 24))
    ad = [p.stroke([(150, 310), (196, 200), (242, 310)], 26), p.stroke([(170, 276), (222, 276)], 20), p.stroke([(286, 204), (286, 308), (322, 300), (350, 256), (322, 212), (286, 204)], 26)]
    glyph("no_ads", ring(p, A(256, 256, 186, 0, math.tau), 36), *ad, p.stroke([(130, 382), (382, 130)], 34))
    # round flags
    disc = p.ell(256, 256, 226)
    q = Pic(512, 512)
    q.shape(disc, "#F0343F", "#CF1526", edge=14, hi=.3, lo=.25, shadow=8)
    q.fill(ImageChops.subtract(p.ell(220, 256, 112), p.ell(250, 256, 90)), (255, 255, 255))
    q.fill(p.poly([(346 + math.cos(math.pi + math.pi / 5 * i) * (52 if i % 2 == 0 else 20), 256 + math.sin(math.pi + math.pi / 5 * i) * (52 if i % 2 == 0 else 20)) for i in range(10)]), (255, 255, 255))
    q.save("set_flag_tr", 96)
    q = Pic(512, 512)
    q.shape(disc, "#2B4DA8", "#1E3580", edge=0, shadow=8)
    for w, c in ((92, (255, 255, 255)), (34, (207, 26, 50))):
        for a, b in (((20, 20), (492, 492)), ((492, 20), (20, 492))):
            q.fill(ImageChops.multiply(p.stroke([a, b], w), disc), c)
    for w, c in ((140, (255, 255, 255)), (82, (207, 26, 50))):
        for a, b in (((0, 256), (512, 256)), ((256, 0), (256, 512))):
            q.fill(ImageChops.multiply(p.stroke([a, b], w), disc), c)
    q.save("set_flag_en", 96)


def mode_icons():
    p = Pic(512, 512)
    p.shape(p.stroke([(256, 470), (256, 270)], 36), "#8FE06A", "#3E9A3E", edge=8, line="#1F5A34", lw=6)
    p.leaf(256, 300, -2.55, 235, "#5CC94E", .5, 7); p.leaf(256, 300, -.6, 235, "#6ED85A", .5, 7)
    p.save("diff_easy", 96, 0)
    p = Pic(512, 512)
    crown(p, 256, 280, 185, 0)
    p.save("diff_normal", 96)
    p = Pic(512, 512)
    flame = lambda k, dy: smooth(p.poly([(256 + x * k, 470 - y * k + dy) for x, y in [(0, 430), (70, 330), (92, 260), (120, 300), (165, 170), (130, 50), (0, 0), (-130, 50), (-165, 170), (-120, 270), (-70, 250), (-50, 330)]]), 14)
    p.shape(flame(1, 0), "#FF8A3C", "#E8322E", edge=22, hi=.4, line="#8A1A2A", lw=6)
    p.shape(flame(.58, -12), "#FFF0A0", "#FFB02E", edge=12, hi=.4)
    p.save("diff_hard", 96)
    p = Pic(512, 512)
    body = smooth(union(p.rr(96, 150, 416, 320, 80), p.ell(128, 300, 92, 112), p.ell(384, 300, 92, 112)), 16)
    p.shape(ImageChops.subtract(body, p.ell(256, 420, 92, 74)), "#FFFFFF", "#BDB2E8", edge=22, hi=.5, line="#4A3A94", lw=8)
    p.shape(union(p.rr(110, 218, 206, 250, 10), p.rr(142, 186, 174, 282, 10)), "#7E6CD0", "#5A48AC", edge=5)
    for x, y, c in [(352, 192, "#FFC93C"), (352, 268, "#5CD07A"), (314, 230, "#4DA8FF"), (390, 230, "#FF5C7E")]:
        p.shape(p.ell(x, y, 23), light(c, .25), c, edge=6)
    p.save("icon_gamepad", 128)


ALL = [strawberry, orange, banana, pineapple, grapes, apple, logo, scene, foliage, card_map, card_palette,
       icon_mission, icon_trophy, icon_album, icon_shirt, icon_gear, icon_gift, icon_coin, settings_icons, mode_icons]

if __name__ == "__main__":
    for fn in ALL:
        if len(sys.argv) < 2 or fn.__name__ in sys.argv[1:]:
            fn()
