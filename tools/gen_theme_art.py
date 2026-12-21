"""Generates the original theme sprites (fruits, drinks, sweets, animals) and particle textures.

Run: python3 tools/gen_theme_art.py   (needs Pillow). Output: assets/themes/<theme>/<id>.png (256 px,
transparent). Everything is drawn from simple shapes here: soft 3D shading lit from the top-left,
glossy highlight, dark soft outline, and a cute face. Drawn at 4x and downsampled for smooth edges.
"""
import math, os
from PIL import Image, ImageDraw, ImageFilter, ImageChops

S = 1024           # work canvas
OUT = 256          # sprite size
C = S // 2
ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "themes")


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(4))


def dark(c, k):
    return (int(c[0] * (1 - k)), int(c[1] * (1 - k)), int(c[2] * (1 - k)), c[3])


def light(c, k):
    return tuple(int(c[i] + (255 - c[i]) * k) for i in range(3)) + (c[3],)


# --- masks -------------------------------------------------------------------------------

def mask():
    return Image.new("L", (S, S), 0)


def ell(x0, y0, x1, y1):
    m = mask()
    ImageDraw.Draw(m).ellipse((x0, y0, x1, y1), fill=255)
    return m


def circ(cx, cy, r):
    return ell(cx - r, cy - r, cx + r, cy + r)


def poly(pts):
    m = mask()
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return m


def rrect(x0, y0, x1, y1, r):
    m = mask()
    ImageDraw.Draw(m).rounded_rectangle((x0, y0, x1, y1), r, fill=255)
    return m


def union(*ms):
    out = ms[0]
    for m in ms[1:]:
        out = ImageChops.lighter(out, m)
    return out


def minus(a, b):
    return ImageChops.subtract(a, b)


def inter(a, b):
    return ImageChops.multiply(a, b)


def smooth(m, r=14):
    return m.filter(ImageFilter.GaussianBlur(r)).point(lambda v: 255 if v > 127 else 0)


# --- painting ----------------------------------------------------------------------------

class Art:
    def __init__(self):
        self.img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    def solid(self, m, col):
        layer = Image.new("RGBA", (S, S), col)
        layer.putalpha(ImageChops.multiply(m, Image.new("L", (S, S), col[3])))
        self.img.alpha_composite(layer)

    def part(self, m, col, outline=True, gloss=True, shade=0.32):
        """Outlined, shaded, glossy blob."""
        bb = m.getbbox()
        if not bb:
            return
        if outline:
            self.solid(m.filter(ImageFilter.MaxFilter(17)), dark(col, 0.62))
        cx, cy = (bb[0] + bb[2]) / 2, (bb[1] + bb[3]) / 2
        R = max(bb[2] - bb[0], bb[3] - bb[1]) / 2
        body = Image.new("RGBA", (S, S), dark(col, shade))
        d = ImageDraw.Draw(body)
        n = 22
        for i in range(n):
            t = i / (n - 1)
            r = R * (1.15 - 0.85 * t)
            ox, oy = cx - R * 0.22 * t, cy - R * 0.3 * t
            d.ellipse((ox - r, oy - r, ox + r, oy + r), fill=mix(dark(col, shade), light(col, 0.28), t))
        body = body.filter(ImageFilter.GaussianBlur(max(2, R * 0.05)))
        body.putalpha(m)
        self.img.alpha_composite(body)
        if gloss:
            g = ell(cx - R * 0.62, cy - R * 0.78, cx - R * 0.02, cy - R * 0.38).filter(ImageFilter.GaussianBlur(R * 0.06))
            g = inter(g, m).point(lambda v: int(v * 0.6))
            self.solid_alpha(g, (255, 255, 255, 255))
            dot = circ(cx - R * 0.45, cy - R * 0.5, R * 0.07)
            self.solid_alpha(inter(dot, m), (255, 255, 255, 235))

    def solid_alpha(self, a, col):
        layer = Image.new("RGBA", (S, S), col)
        layer.putalpha(ImageChops.multiply(a, Image.new("L", (S, S), col[3])))
        self.img.alpha_composite(layer)

    def draw(self):
        return ImageDraw.Draw(self.img)

    def face(self, cx, cy, s, mood="happy", eye_col=(40, 22, 40, 255)):
        """Cute face centered at (cx, cy); s = size scale (about the body radius)."""
        d = self.draw()
        # blush
        bl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        bd = ImageDraw.Draw(bl)
        for sx in (-1, 1):
            x = cx + sx * s * 0.42
            bd.ellipse((x - s * 0.13, cy + s * 0.12, x + s * 0.13, cy + s * 0.24), fill=(255, 90, 130, 120))
        self.img.alpha_composite(bl.filter(ImageFilter.GaussianBlur(s * 0.03)))
        ew, eh = s * 0.12, s * 0.16
        for sx in (-1, 1):
            x = cx + sx * s * 0.24
            if mood == "wink" and sx > 0:
                d.arc((x - ew, cy - eh * 0.6, x + ew, cy + eh * 0.6), 200, 340, fill=eye_col, width=int(s * 0.05))
                continue
            d.ellipse((x - ew, cy - eh, x + ew, cy + eh), fill=eye_col)
            d.ellipse((x - ew * 0.55, cy - eh * 0.75, x + ew * 0.05, cy - eh * 0.1), fill=(255, 255, 255, 255))
            d.ellipse((x + ew * 0.15, cy + eh * 0.25, x + ew * 0.45, cy + eh * 0.55), fill=(255, 255, 255, 220))
        # mouth: open smile with tongue
        mw, mh = s * 0.16, s * 0.15
        my = cy + s * 0.14
        d.chord((cx - mw, my - mh, cx + mw, my + mh), 0, 180, fill=(110, 26, 46, 255))
        d.chord((cx - mw * 0.55, my + mh * 0.25, cx + mw * 0.55, my + mh * 0.95), 0, 180, fill=(255, 110, 140, 255))

    def sparkle(self, x, y, r, col=(255, 255, 255, 255)):
        pts = []
        for i in range(8):
            a = math.pi / 4 * i - math.pi / 2
            rr = r if i % 2 == 0 else r * 0.28
            pts.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
        self.draw().polygon(pts, fill=col)

    def save(self, path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        self.img.resize((OUT, OUT), Image.LANCZOS).save(path)


def leaf(a, x, y, ang, size, col="#4CC75A"):
    pts = []
    for i in range(24):
        t = i / 23 * math.pi
        r = math.sin(t) * size * 0.38
        along = (i / 23) * size
        pts.append((along, r))
    for i in range(23, -1, -1):
        t = i / 23 * math.pi
        pts.append(((i / 23) * size, -math.sin(t) * size * 0.38))
    ca, sa = math.cos(ang), math.sin(ang)
    pts = [(x + px * ca - py * sa, y + px * sa + py * ca) for px, py in pts]
    a.part(poly(pts), hexc(col), gloss=False)


def star_pts(x, y, r, inner=0.45, n=5, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        rr = r if i % 2 == 0 else r * inner
        an = rot + math.pi / n * i
        pts.append((x + math.cos(an) * rr, y + math.sin(an) * rr))
    return pts


def straw(a, x0, y0, x1, y1, w=34, col="#FFFFFF", stripe="#FF4F8B"):
    d = a.draw()
    d.line((x0, y0, x1, y1), fill=dark(hexc(stripe), 0.5), width=w + 14)
    d.line((x0, y0, x1, y1), fill=hexc(col), width=w)
    n = 6
    for i in range(n):
        t0, t1 = i / n, (i + 0.45) / n
        d.line((x0 + (x1 - x0) * t0, y0 + (y1 - y0) * t0, x0 + (x1 - x0) * t1, y0 + (y1 - y0) * t1), fill=hexc(stripe), width=w)


# --- FRUITS --------------------------------------------------------------------------------

def strawberry():
    a = Art()
    body = smooth(union(ell(150, 230, 874, 720), poly([(170, 470), (854, 470), (512, 950)])), 40)
    a.part(body, hexc("#FF3B5C"))
    d = a.draw()
    for y in range(360, 900, 95):
        for x in range(200, 860, 110):
            xx = x + (55 if (y // 95) % 2 else 0)
            if body.getpixel((int(xx), int(y))) and abs(xx - 512) + abs(y - 560) > 230:
                d.ellipse((xx - 14, y - 20, xx + 14, y + 20), fill=hexc("#FFE27A"))
    for i in range(5):
        leaf(a, 512, 250, -math.pi / 2 + (i - 2) * 0.55, 230, "#3DBE55")
    a.part(rrect(492, 80, 532, 250, 18), hexc("#2E9E44"), gloss=False)
    a.face(512, 520, 360)
    return a


def grapes():
    a = Art()
    d = a.draw()
    d.line((512, 70, 512, 230), fill=hexc("#6B4423"), width=40)
    leaf(a, 520, 170, -0.4, 260, "#4CC75A")
    pos = [(330, 330), (512, 300), (694, 330), (250, 520), (430, 500), (600, 500), (774, 520),
           (340, 690), (512, 680), (684, 690), (430, 850), (594, 850)]
    for x, y in pos:
        a.part(circ(x, y, 125), hexc("#8E4CE0"))
    a.face(512, 560, 330)
    return a


def orange():
    a = Art()
    body = circ(512, 540, 400)
    a.part(body, hexc("#FF9A1F"))
    d = a.draw()
    for i in range(70):
        an = i * 2.39996
        rr = 360 * math.sqrt((i + 0.5) / 70)
        x, y = 512 + math.cos(an) * rr, 540 + math.sin(an) * rr
        d.ellipse((x - 7, y - 7, x + 7, y + 7), fill=hexc("#E07A0A", 140))
    a.part(rrect(496, 110, 528, 190, 14), hexc("#6B4423"), gloss=False)
    leaf(a, 520, 160, -0.35, 230)
    a.face(512, 560, 360)
    return a


def apple():
    a = Art()
    body = smooth(union(circ(390, 560, 310), circ(634, 560, 310), ell(250, 440, 774, 940)), 30)
    body = minus(body, circ(512, 225, 70))
    a.part(body, hexc("#E8303A"))
    a.draw().line((512, 260, 545, 110), fill=hexc("#6B4423"), width=42)
    leaf(a, 545, 170, -0.25, 240)
    a.face(512, 580, 360)
    return a


def banana():
    a = Art()
    outer = ell(120, 120, 940, 940)
    inner = ell(60, -40, 820, 700)
    body = smooth(minus(outer, inner), 22)
    a.part(body, hexc("#FFD93B"))
    d = a.draw()
    d.ellipse((860, 330, 940, 430), fill=hexc("#5A3A1E"))
    d.ellipse((230, 820, 300, 900), fill=hexc("#5A3A1E"))
    a.face(600, 720, 260)
    return a


def pineapple():
    a = Art()
    for i, ang in enumerate([-1.9, -1.6, -1.25, -1.57]):
        leaf(a, 512, 330, ang + (0.0 if i < 3 else 0.0), 300 if i != 1 else 330, "#3DBE55")
    leaf(a, 512, 330, -2.2, 250, "#2FA548")
    leaf(a, 512, 330, -0.95, 250, "#2FA548")
    body = ell(230, 300, 794, 960)
    a.part(body, hexc("#FFC23A"))
    d = a.draw()
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    for k in range(-8, 9):
        ld.line((230 + k * 90, 300, 230 + k * 90 + 660, 960), fill=hexc("#D68A10"), width=12)
        ld.line((794 - k * 90, 300, 794 - k * 90 - 660, 960), fill=hexc("#D68A10"), width=12)
    lay.putalpha(ImageChops.multiply(lay.getchannel("A"), body.filter(ImageFilter.MinFilter(21))))
    a.img.alpha_composite(lay)
    a.face(512, 640, 300)
    return a


def watermelon():
    a = Art()
    body = circ(512, 530, 420)
    a.part(body, hexc("#3FBF4A"))
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    for k in range(-3, 4):
        x0 = 512 + k * 125
        pts = [(x0 + math.sin(y / 45.0) * 22, y) for y in range(100, 960, 10)]
        ld.line(pts, fill=hexc("#1F7A2E"), width=46)
    lay.putalpha(ImageChops.multiply(lay.getchannel("A"), body.filter(ImageFilter.MinFilter(25))))
    a.img.alpha_composite(lay)
    a.part(ell(250, 150, 560, 380).point(lambda v: 0), hexc("#FFFFFF"))
    g = ell(260, 220, 520, 400).filter(ImageFilter.GaussianBlur(25))
    a.solid_alpha(inter(g, body).point(lambda v: int(v * 0.45)), (255, 255, 255, 255))
    a.draw().line((512, 120, 560, 50), fill=hexc("#6B4423"), width=30)
    a.face(512, 560, 380)
    for x, y, r in [(170, 180, 60), (880, 260, 45), (860, 880, 55)]:
        a.sparkle(x, y, r, hexc("#FFF6B0"))
    return a


# --- DRINKS ------------------------------------------------------------------------------

def water():
    a = Art()
    a.part(rrect(430, 70, 594, 170, 26), hexc("#2F7BEA"))
    body = smooth(union(rrect(250, 300, 774, 950, 130), poly([(330, 330), (694, 330), (600, 170), (424, 170)])), 20)
    a.part(body, hexc("#7FD3FF"))
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(lay).rectangle((250, 470, 774, 640), fill=hexc("#FFFFFF", 200))
    lay.putalpha(ImageChops.multiply(lay.getchannel("A"), body))
    a.img.alpha_composite(lay)
    a.draw().line([(x, 555 + math.sin(x / 40) * 18) for x in range(290, 740, 10)], fill=hexc("#2F7BEA"), width=18)
    a.face(512, 760, 300)
    return a


def glass(a, col, top=300, bottom=950):
    m = smooth(poly([(240, top), (784, top), (700, bottom), (324, bottom)]), 24)
    a.part(m, col)
    a.draw().ellipse((240, top - 40, 784, top + 40), fill=light(col, 0.5))
    return m


def juice():
    a = Art()
    straw(a, 560, 400, 760, 60)
    glass(a, hexc("#FF9A2F"))
    o = circ(750, 300, 120)
    a.part(o, hexc("#FFB347"), gloss=False)
    d = a.draw()
    d.ellipse((660, 210, 840, 390), fill=hexc("#FFE0A0"))
    for i in range(8):
        an = math.pi / 4 * i
        d.line((750, 300, 750 + math.cos(an) * 85, 300 + math.sin(an) * 85), fill=hexc("#FF9A2F"), width=10)
    a.face(512, 620, 300)
    return a


def lemonade():
    a = Art()
    straw(a, 470, 400, 330, 50, stripe="#3EC9A0")
    m = glass(a, hexc("#FFE45C"))
    for x, y in [(380, 420), (600, 460)]:
        a.part(rrect(x - 70, y - 70, x + 70, y + 70, 26), hexc("#E8FBFF", 210), gloss=False)
    d = a.draw()
    d.pieslice((620, 150, 880, 410), 180, 360, fill=hexc("#C9D92F"))
    d.pieslice((645, 175, 855, 385), 180, 360, fill=hexc("#F8FF9E"))
    a.face(512, 680, 290)
    return a


def soda():
    a = Art()
    body = rrect(260, 170, 764, 950, 110)
    a.part(body, hexc("#FF4058"))
    a.part(ell(280, 140, 744, 260), hexc("#D9DDE8"), gloss=False)
    d = a.draw()
    d.rounded_rectangle((470, 160, 560, 200), 16, fill=hexc("#9AA0B4"))
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(lay).line([(x, 420 + math.sin(x / 70) * 40) for x in range(250, 780, 8)], fill=hexc("#FFFFFF"), width=60)
    lay.putalpha(ImageChops.multiply(lay.getchannel("A"), body))
    a.img.alpha_composite(lay)
    for x, y, r in [(330, 330, 22), (700, 380, 16), (360, 860, 18)]:
        d.ellipse((x - r, y - r, x + r, y + r), outline=hexc("#FFFFFF", 200), width=6)
    a.face(512, 660, 300)
    return a


def milkshake():
    a = Art()
    straw(a, 560, 300, 700, 30, stripe="#FF4F8B")
    glass(a, hexc("#FF8FC8"), top=380)
    cream = smooth(union(circ(360, 340, 120), circ(512, 300, 150), circ(664, 340, 120), ell(260, 320, 764, 460)), 18)
    a.part(cream, hexc("#FFF7FB"))
    a.part(circ(512, 150, 70), hexc("#E8203F"))
    a.draw().arc((512, 30, 640, 160), 180, 260, fill=hexc("#2E7D32"), width=14)
    a.face(512, 680, 280)
    return a


def bubbletea():
    a = Art()
    straw(a, 512, 300, 600, 20, w=70, col="#FF7AA8", stripe="#FF7AA8")
    m = glass(a, hexc("#D9A06B"), top=330)
    a.part(ell(240, 190, 784, 400).point(lambda v: v), hexc("#F3E9FF", 200), gloss=True)
    d = a.draw()
    for x, y in [(360, 860), (440, 880), (520, 870), (600, 880), (670, 860), (400, 810), (560, 815), (640, 805)]:
        d.ellipse((x - 34, y - 34, x + 34, y + 34), fill=hexc("#3A2320"))
        d.ellipse((x - 18, y - 24, x - 4, y - 10), fill=hexc("#8A6A60"))
    a.face(512, 600, 290)
    return a


def special_drink():
    a = Art()
    d = a.draw()
    d.line((512, 620, 512, 900), fill=hexc("#B9C7FF"), width=46)
    a.part(ell(330, 860, 694, 960), hexc("#B9C7FF"), gloss=False)
    bowl = smooth(union(ell(170, 160, 854, 700), poly([(170, 420), (854, 420), (512, 700)])), 10)
    bowl = minus(bowl, rrect(0, 0, S, 300, 0))
    lay = Image.new("RGBA", (S, S))
    ld = ImageDraw.Draw(lay)
    cols = ["#FF5D8F", "#FF9A3C", "#FFD23F", "#3EE6C1", "#4DA8FF", "#A779FF"]
    for i, c in enumerate(cols):
        ld.rectangle((0, 300 + i * 70, S, 300 + (i + 1) * 70), fill=hexc(c))
    a.solid(bowl.filter(ImageFilter.MaxFilter(17)), hexc("#3A1B7A"))
    lay = lay.filter(ImageFilter.GaussianBlur(18))
    lay.putalpha(bowl)
    a.img.alpha_composite(lay)
    g = ell(250, 320, 520, 470).filter(ImageFilter.GaussianBlur(20))
    a.solid_alpha(inter(g, bowl).point(lambda v: int(v * 0.6)), (255, 255, 255, 255))
    d.polygon([(640, 300), (860, 120), (900, 200)], fill=hexc("#FF4F8B"))
    d.line((640, 300, 880, 160), fill=hexc("#6B4423"), width=14)
    a.face(512, 470, 270)
    for x, y, r in [(150, 140, 70), (880, 420, 50), (250, 760, 45), (820, 760, 60)]:
        a.sparkle(x, y, r, hexc("#FFF6B0"))
    return a


# --- SWEETS ------------------------------------------------------------------------------

def candy():
    a = Art()
    a.part(smooth(poly([(330, 512), (60, 300), (60, 724)]), 18), hexc("#FFD23F"))
    a.part(smooth(poly([(694, 512), (964, 300), (964, 724)]), 18), hexc("#FFD23F"))
    body = circ(512, 512, 270)
    a.part(body, hexc("#FF5FA8"))
    lay = Image.new("RGBA", (S, S))
    ld = ImageDraw.Draw(lay)
    for k in range(5):
        ld.arc((512 - 80 - k * 55, 512 - 80 - k * 55, 512 + 80 + k * 55, 512 + 80 + k * 55), k * 60, k * 60 + 160, fill=hexc("#FFFFFF", 200), width=26)
    lay.putalpha(ImageChops.multiply(lay.getchannel("A"), body))
    a.img.alpha_composite(lay)
    a.face(512, 530, 230)
    return a


def cookie():
    a = Art()
    body = smooth(union(*[circ(512 + math.cos(i) * 20, 520 + math.sin(i) * 20, 400) for i in range(0, 6)]), 10)
    body = minus(body, circ(880, 240, 110))
    a.part(body, hexc("#D99A55"))
    for x, y, r in [(320, 330, 45), (650, 330, 38), (260, 600, 40), (720, 640, 48), (430, 800, 40), (620, 820, 34), (780, 470, 32)]:
        a.part(smooth(circ(x, y, r), 6), hexc("#5A3420"), gloss=False)
    a.face(500, 540, 330)
    return a


def donut():
    a = Art()
    ring = minus(circ(512, 540, 420), circ(512, 540, 120))
    a.part(ring, hexc("#E8A35A"))
    icing = smooth(minus(union(circ(512, 520, 370), *[circ(512 + math.cos(i * 0.7) * 330, 520 + math.sin(i * 0.7) * 330 + 30, 70) for i in range(9)]), circ(512, 540, 160)), 16)
    a.part(icing, hexc("#FF7DB5"))
    a.solid(circ(512, 540, 120).point(lambda v: 0), (0, 0, 0, 0))
    d = a.draw()
    cols = ["#FFFFFF", "#FFD23F", "#4DA8FF", "#3EE6C1", "#A779FF"]
    for i in range(40):
        an = i * 2.39996
        rr = 190 + (i * 37 % 150)
        x, y = 512 + math.cos(an) * rr, 520 + math.sin(an) * rr
        if icing.getpixel((int(x), int(y))) and not (380 < y < 700 and 300 < x < 724):
            ang = an * 3
            dx, dy = math.cos(ang) * 22, math.sin(ang) * 22
            d.line((x - dx, y - dy, x + dx, y + dy), fill=hexc(cols[i % 5]), width=16)
    # keep the hole clear, face goes on the lower ring
    hole = circ(512, 540, 120)
    a.img.putalpha(ImageChops.subtract(a.img.getchannel("A"), hole))
    a.face(512, 300, 220)
    return a


def cupcake():
    a = Art()
    wrap = smooth(poly([(250, 560), (774, 560), (690, 960), (334, 960)]), 10)
    a.part(wrap, hexc("#59C3F0"))
    d = a.draw()
    for k in range(7):
        x = 300 + k * 70
        d.line((x, 580, x + (512 - x) * 0.17, 940), fill=hexc("#2E8FC0"), width=12)
    frost = smooth(union(ell(200, 440, 824, 640), ell(270, 300, 754, 500), ell(350, 180, 674, 360)), 20)
    a.part(frost, hexc("#FFB3D9"))
    a.part(circ(512, 140, 70), hexc("#E8203F"))
    a.face(512, 470, 250)
    return a


def icecream():
    a = Art()
    cone = smooth(poly([(270, 520), (754, 520), (512, 990)]), 10)
    a.part(cone, hexc("#E5A55A"), gloss=False)
    lay = Image.new("RGBA", (S, S))
    ld = ImageDraw.Draw(lay)
    for k in range(-6, 7):
        ld.line((270 + k * 80, 520, 270 + k * 80 + 480, 990), fill=hexc("#B9762F"), width=12)
        ld.line((754 - k * 80, 520, 754 - k * 80 - 480, 990), fill=hexc("#B9762F"), width=12)
    lay.putalpha(ImageChops.multiply(lay.getchannel("A"), cone.filter(ImageFilter.MinFilter(15))))
    a.img.alpha_composite(lay)
    a.part(smooth(union(circ(512, 470, 260), circ(330, 560, 90), circ(694, 560, 90)), 16), hexc("#8FF0C8"))
    a.part(circ(512, 260, 210), hexc("#FF9AC8"))
    a.part(circ(512, 70, 55), hexc("#E8203F"))
    a.face(512, 300, 200, mood="wink")
    return a


def cake():
    a = Art()
    body = rrect(170, 400, 854, 900, 90)
    a.part(body, hexc("#FFE0B0"))
    icing = smooth(union(ell(170, 330, 854, 520), *[ell(200 + k * 120, 420, 280 + k * 120, 580 + (k % 2) * 50) for k in range(6)]), 12)
    a.part(icing, hexc("#FF6FA8"))
    a.draw().rectangle((190, 700, 834, 730), fill=hexc("#FF6FA8", 220))
    for x in (330, 512, 694):
        a.part(smooth(union(circ(x, 330, 60), poly([(x - 58, 340), (x + 58, 340), (x, 430)])), 8), hexc("#FF2F4F"))
    a.face(512, 760, 210)
    return a


def mega_cake():
    a = Art()
    tiers = [(130, 640, 894, 960, "#FFE0B0"), (230, 400, 794, 680, "#FFF3D6"), (330, 220, 694, 440, "#FFE0B0")]
    for x0, y0, x1, y1, c in tiers:
        a.part(rrect(x0, y0, x1, y1, 60), hexc(c))
        a.part(smooth(union(ell(x0, y0 - 30, x1, y0 + 70), *[ell(x0 + 30 + k * 110, y0 + 20, x0 + 100 + k * 110, y0 + 110 + (k % 2) * 30) for k in range(int((x1 - x0 - 60) / 110))]), 10), hexc("#A779FF"))
    d = a.draw()
    for x in (410, 614):
        d.rounded_rectangle((x - 16, 120, x + 16, 220), 8, fill=hexc("#4DA8FF"))
        a.part(ell(x - 22, 60, x + 22, 125), hexc("#FFB020"), outline=False, gloss=False)
    a.part(poly(star_pts(512, 120, 85, 0.45)), hexc("#FFD23F"))
    a.face(512, 800, 250)
    for x, y, r in [(110, 300, 70), (910, 240, 60), (900, 560, 45), (120, 560, 40)]:
        a.sparkle(x, y, r, hexc("#FFF6B0"))
    return a


# --- ANIMALS -----------------------------------------------------------------------------

def head(a, col, cy=560, r=360):
    m = ell(512 - r * 1.08, cy - r, 512 + r * 1.08, cy + r * 0.95)
    a.part(m, col)
    return m


def tri_ear(a, x, col, inner, flip=1, h=300, y=330):
    a.part(smooth(poly([(x - 120 * flip, y + 60), (x + 100 * flip, y - 10), (x - 40 * flip, y - h)]), 14), col)
    a.part(smooth(poly([(x - 70 * flip, y + 30), (x + 50 * flip, y - 5), (x - 30 * flip, y - h * 0.7)]), 10), inner, outline=False, gloss=False)


def nose(a, x, y, s, col="#3A2320"):
    a.draw().ellipse((x - s, y - s * 0.7, x + s, y + s * 0.7), fill=hexc(col))


def cat():
    a = Art()
    tri_ear(a, 300, hexc("#FFB15C"), hexc("#FF9AB8"), 1)
    tri_ear(a, 724, hexc("#FFB15C"), hexc("#FF9AB8"), -1)
    m = head(a, hexc("#FFB15C"))
    d = a.draw()
    for k in (-1, 0, 1):
        d.line((512 + k * 70, 210, 512 + k * 50, 300), fill=hexc("#D9802A"), width=26)
    for sx in (-1, 1):
        for dy in (-20, 30):
            d.line((512 + sx * 180, 640 + dy * 0.3, 512 + sx * 420, 620 + dy), fill=hexc("#5A3420"), width=8)
    a.face(512, 560, 330)
    nose(a, 512, 590, 26, "#FF6F91")
    return a


def rabbit():
    a = Art()
    for x, ang in ((380, -0.18), (644, 0.18)):
        ear = smooth(ell(x - 80, 0, x + 80, 450), 10).rotate(math.degrees(-ang), center=(x, 400))
        a.part(ear, hexc("#F5F0FF"))
        a.part(smooth(ell(x - 40, 60, x + 40, 400), 8).rotate(math.degrees(-ang), center=(x, 400)), hexc("#FFB3D0"), outline=False, gloss=False)
    head(a, hexc("#F5F0FF"), cy=620, r=330)
    a.face(512, 610, 300)
    d = a.draw()
    d.rounded_rectangle((482, 700, 542, 770), 10, fill=hexc("#FFFFFF"), outline=hexc("#C9C0E0"), width=6)
    nose(a, 512, 655, 22, "#FF6F91")
    return a


def panda():
    a = Art()
    for x in (270, 754):
        a.part(circ(x, 260, 120), hexc("#2A2733"))
    head(a, hexc("#FAFAFF"))
    d = a.draw()
    for sx in (-1, 1):
        x = 512 + sx * 110
        patch = ell(x - 105, 420, x + 105, 640).rotate(sx * 25, center=(x, 530))
        a.solid(patch, hexc("#2A2733"))
    a.face(512, 540, 330, eye_col=(250, 250, 255, 255))
    d.ellipse((470, 610, 554, 660), fill=hexc("#2A2733"))
    return a


def fox():
    a = Art()
    tri_ear(a, 290, hexc("#FF7A2F"), hexc("#3A2320"), 1, h=340)
    tri_ear(a, 734, hexc("#FF7A2F"), hexc("#3A2320"), -1, h=340)
    m = smooth(poly([(140, 420), (884, 420), (780, 760), (512, 930), (244, 760)]), 60)
    a.part(m, hexc("#FF7A2F"))
    cheeks = smooth(poly([(170, 600), (512, 690), (854, 600), (700, 820), (512, 920), (324, 820)]), 40)
    a.solid(inter(cheeks, m), hexc("#FFF3E6"))
    a.face(512, 600, 320)
    nose(a, 512, 700, 30)
    return a


def bear():
    a = Art()
    for x in (260, 764):
        a.part(circ(x, 260, 120), hexc("#A8673A"))
        a.part(circ(x, 265, 60), hexc("#E0A878"), outline=False, gloss=False)
    head(a, hexc("#A8673A"))
    a.part(ell(390, 600, 634, 790), hexc("#E8C49A"), outline=False, gloss=False)
    a.face(512, 540, 320)
    nose(a, 512, 640, 40)
    return a


def lion():
    a = Art()
    mane = union(*[circ(512 + math.cos(i * math.pi / 7) * 360, 540 + math.sin(i * math.pi / 7) * 360, 140) for i in range(14)], circ(512, 540, 380))
    a.part(smooth(mane, 10), hexc("#E07A1F"))
    for x in (330, 694):
        a.part(circ(x, 300, 70), hexc("#FFC23A"))
    head(a, hexc("#FFC23A"), cy=560, r=290)
    a.part(ell(410, 600, 614, 750), hexc("#FFE9B8"), outline=False, gloss=False)
    a.face(512, 540, 280)
    nose(a, 512, 620, 34)
    return a


def legendary():
    a = Art()
    glow = circ(512, 520, 480).filter(ImageFilter.GaussianBlur(40))
    a.solid_alpha(glow.point(lambda v: int(v * 0.5)), hexc("#FFE680"))
    mane_cols = ["#FF5D8F", "#FF9A3C", "#FFD23F", "#3EE6C1", "#4DA8FF", "#A779FF"]
    for i, c in enumerate(mane_cols):
        a.part(circ(250 + i * 20, 330 + i * 95, 120), hexc(c), gloss=False)
    tri_ear(a, 360, hexc("#F3EDFF"), hexc("#FFB3D0"), 1, h=260, y=300)
    tri_ear(a, 700, hexc("#F3EDFF"), hexc("#FFB3D0"), -1, h=260, y=300)
    head(a, hexc("#F3EDFF"), cy=580, r=330)
    horn = poly([(460, 260), (564, 260), (512, 20)])
    a.part(horn, hexc("#FFD23F"))
    d = a.draw()
    for k in range(4):
        y = 230 - k * 55
        d.line((470 + k * 12, y, 554 - k * 12, y - 30), fill=hexc("#E0A000"), width=12)
    a.face(512, 600, 300)
    for x, y, r in [(150, 150, 70), (880, 170, 60), (900, 760, 55), (140, 820, 50)]:
        a.sparkle(x, y, r, hexc("#FFF6B0"))
    return a


THEMES = {
    "fruit": [strawberry, grapes, orange, apple, banana, pineapple, watermelon],
    "drink": [water, juice, lemonade, soda, milkshake, bubbletea, special_drink],
    "sweet": [candy, cookie, donut, cupcake, icecream, cake, mega_cake],
    "animal": [cat, rabbit, panda, fox, bear, lion, legendary],
}


def particles():
    out = os.path.join(ROOT, "particles")
    os.makedirs(out, exist_ok=True)
    P = 256

    def save(img, name):
        img.resize((64, 64), Image.LANCZOS).save(os.path.join(out, name + ".png"))

    def new():
        return Image.new("RGBA", (P, P), (0, 0, 0, 0))

    img = new(); ImageDraw.Draw(img).ellipse((40, 40, 216, 216), fill=(255, 255, 255, 255)); save(img, "dot")
    img = new(); d = ImageDraw.Draw(img)
    d.ellipse((60, 90, 196, 226), fill=(255, 255, 255, 255)); d.polygon([(70, 130), (186, 130), (128, 20)], fill=(255, 255, 255, 255)); save(img, "drop")
    img = new(); d = ImageDraw.Draw(img)
    d.ellipse((30, 30, 226, 226), outline=(255, 255, 255, 255), width=26); d.ellipse((70, 70, 110, 110), fill=(255, 255, 255, 255)); save(img, "bubble")
    img = new(); ImageDraw.Draw(img).rounded_rectangle((100, 20, 156, 236), 28, fill=(255, 255, 255, 255)); save(img, "sprinkle")
    img = new(); d = ImageDraw.Draw(img)
    d.ellipse((30, 50, 138, 158), fill=(255, 255, 255, 255)); d.ellipse((118, 50, 226, 158), fill=(255, 255, 255, 255))
    d.polygon([(36, 125), (220, 125), (128, 230)], fill=(255, 255, 255, 255)); save(img, "heart")


if __name__ == "__main__":
    for theme, fns in THEMES.items():
        for i, fn in enumerate(fns):
            fn().save(os.path.join(ROOT, theme, "%s_%d.png" % (theme, i + 1)))
            print("ok", theme, i + 1, fn.__name__)
    particles()
