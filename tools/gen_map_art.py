"""Generates the adventure map art, one set per world: three islands (landmark, falls, grove),
the sky scene behind the header and the world thumbnail, plus the reward chest.

Run: python3 tools/gen_map_art.py [world 0-4 | chest ...]   (needs Pillow). Output: assets/ui/map/
Islands grow out of the LEFT screen edge; the game mirrors them for the right side.
Everything is original and drawn from shapes; characters are the game's own sprites.
"""
import math, os, random, sys
from PIL import Image, ImageChops, ImageFilter
import gen_home_art as g
from gen_home_art import Pic, rgb, light, dark, lerp, grow, union, smooth

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
g.OUT = os.path.join(ROOT, "ui", "map")
S = 1000  # island canvas; saved at 520
blur = ImageFilter.GaussianBlur

# top, side, second top (cream, glow...), shore ring, sky top, sky bottom, far hill, near hill
PAL = [
    ["#8FD14F", "#A8623F", "#FF9FD2", "#FFFFFF", "#5FA8F2", "#CFE6FF", "#8FC58A", "#8FD14F"],
    ["#45CDA8", "#4A5FB4", "#7DF0E4", "#C8FFF6", "#3A6FC8", "#A6E8F2", "#3E8FB4", "#45C0A0"],
    ["#7A4650", "#43243A", "#FFA02E", "#FFD36B", "#7A2A4A", "#FF9A4E", "#5E2A40", "#6E3C48"],
    ["#F4FAFF", "#7FB0EA", "#CFE9FF", "#FFFFFF", "#4568C8", "#C4DEFF", "#A9C8F4", "#EAF4FF"],
    ["#7FDC86", "#B07CE0", "#FFC2E6", "#FFFFFF", "#7C7CF0", "#FFD0EC", "#B99AF0", "#86DC92"],
]


def paste(p, path, cx, cy, w, rot=0.0):
    """A game character standing at (cx, cy = feet) with a soft contact shadow."""
    im = Image.open(os.path.join(ROOT, path)).convert("RGBA")
    im = im.crop(im.getbbox())
    im = im.resize((int(w), int(im.height * w / im.width)), Image.LANCZOS).rotate(rot, expand=True, resample=Image.BICUBIC)
    p.fill(p.ell(cx, cy - 4, w * .42, w * .1).filter(blur(8)), (30, 20, 60), .4)
    p.img.alpha_composite(im, (int(cx - im.width / 2), max(0, int(cy - im.height))))


def flower(p, x, y, s, col="#FFFFFF"):
    for i in range(5):
        a = math.tau * i / 5 - 1.57
        p.shape(p.ell(x + math.cos(a) * 17 * s, y + math.sin(a) * 13 * s, 14 * s, 11 * s), light(col, .3), dark(col, .1), edge=max(3, int(4 * s)))
    p.shape(p.ell(x, y, 9 * s, 7 * s), "#FFE27A", "#F0A830", edge=3)


def swirl_ball(p, x, y, r, a, b, turn=0.0):
    ball = p.ell(x, y, r)
    p.shape(ball, light(a, .2), dark(a, .2), edge=int(r * .22), hi=.5, lo=.4, shadow=8)
    for i in range(6):
        pts = []
        for w in (0, .5):
            arm = [(x + math.cos(t * 1.5 + math.tau * (i + w) / 6 + turn) * r * t, y + math.sin(t * 1.5 + math.tau * (i + w) / 6 + turn) * r * t) for t in [k / 14 for k in range(15)]]
            pts += arm if w == 0 else arm[::-1]
        p.fill(ImageChops.multiply(p.poly(pts), ball), rgb(b), .85)
    p.fill(p.ell(x - r * .35, y - r * .45, r * .26, r * .14).filter(blur(4)), (255, 255, 255), .8)


def lolly(p, x, y, r, h, a="#FF5C9E", b="#FFFFFF"):
    p.shape(p.stroke([(x, y), (x, y - h)], r * .2), "#FFFFFF", "#D9CBE6", edge=5)
    swirl_ball(p, x, y - h - r * .6, r, a, b)


def tree(p, x, y, s, col, trunk="#8A5A44"):
    p.shape(smooth(p.poly([(x - 16 * s, y - 90 * s), (x + 16 * s, y - 90 * s), (x + 24 * s, y), (x - 24 * s, y)]), 4), trunk, dark(trunk, .4), edge=6)
    for dx, dy, r in [(-46, -110, 50), (46, -108, 50), (0, -120, 60), (-24, -165, 46), (28, -168, 44), (2, -205, 36)]:
        p.shape(p.ell(x + dx * s, y + dy * s, r * s), light(col, .3), dark(col, .22), edge=int(16 * s), hi=.5, lo=.3)


def pine(p, x, y, s, col="#4FA8A0", snow=None):
    p.shape(p.rr(x - 12 * s, y - 40 * s, x + 12 * s, y, 5), "#7A5A6A", "#4F3A54", edge=4)
    for k, (w, b, t) in enumerate([(92, 30, 150), (74, 100, 210), (52, 165, 270)]):
        q = smooth(p.poly([(x - w * s, y - b * s), (x + w * s, y - b * s), (x, y - t * s)]), 9 * s)
        p.shape(q, light(col, .15), dark(col, .3), edge=int(14 * s), hi=.4, lo=.3)
        if snow:
            p.shape(ImageChops.multiply(q, smooth(p.poly([(x - w * s, y - (b + 34) * s), (x - w * .3 * s, y - (b + 18) * s), (x, y - (b + 40) * s), (x + w * .4 * s, y - (b + 20) * s), (x + w * s, y - (b + 40) * s), (x, y - (t + 10) * s)]), 6)), "#FFFFFF", snow, edge=8)


def crystals(p, x, y, s, cols):
    for (dx, w, h, lean), c in zip([(-78, 34, 150, -.22), (76, 34, 170, .2), (-34, 42, 250, -.08), (38, 40, 215, .1), (4, 44, 130, 0)], cols):
        bx, tx = x + dx * s, x + (dx + lean * h) * s
        a = [(bx - w * s, y - 6), (tx - w * .9 * s, y - h * .72 * s), (tx + lean * 40 * s, y - h * s), (tx + w * .9 * s, y - h * .66 * s), (bx + w * s, y - 6)]
        p.shape(p.poly(a), light(c, .45), dark(c, .25), edge=9, hi=.6, lo=.3, line=dark(c, .45), lw=3)
        p.fill(p.poly([a[1], a[2], (tx + w * .1 * s, y - h * .6 * s), (bx + w * .1 * s, y - 8), a[0]]), (255, 255, 255), .3)
    p.glow(x, y - 100 * s, 210 * s, (190, 255, 250), .22)


def house(p, x, y, s, wall, roof, icing=True):
    X = lambda v: x + v * s
    Y = lambda v: y - v * s
    p.shape(p.rr(X(-120), Y(170), X(120), Y(0), 18 * s), light(wall, .15), dark(wall, .25), edge=int(18 * s), shadow=8)
    for k in range(1, 5):
        p.fill(p.rr(X(-116), Y(k * 34 + 2), X(116), Y(k * 34 - 2), 2), dark(wall, .5), .25)
    r = smooth(p.poly([(X(-165), Y(140)), (X(-120), Y(178)), (X(-8), Y(318)), (X(8), Y(318)), (X(120), Y(178)), (X(165), Y(140)), (X(120), Y(128)), (X(0), Y(238)), (X(-120), Y(128))]), 10 * s)
    gable = p.poly([(X(-112), Y(150)), (X(0), Y(290)), (X(112), Y(150))])
    p.shape(gable, light(wall, .2), dark(wall, .1), edge=0)
    if icing:
        r = union(r, *[p.ell(X(sx * (30 + k * 34)), Y(236 - k * 32), 19 * s, 26 * s) for sx in (-1, 1) for k in range(4)], p.ell(X(0), Y(250), 20 * s, 26 * s))
    p.shape(r, light(roof, .35), dark(roof, .12), edge=int(18 * s), hi=.55, lo=.35, shadow=7)
    glow = lambda m: (p.fill(grow(m, 8 * s), light(roof, .55)), p.shape(m, "#FFF2A8", "#FFB23E", edge=0))
    door = union(p.rr(X(-34), Y(92), X(34), Y(0), 8), p.ell(X(0), Y(90), 34 * s))
    glow(door)
    p.fill(p.stroke([(X(0), Y(120)), (X(0), Y(4))], 7 * s), light(roof, .5))
    for wx in (-78, 78):
        glow(p.rr(X(wx - 18), Y(98), X(wx + 18), Y(56), 8))
        p.fill(p.stroke([(X(wx), Y(96)), (X(wx), Y(58))], 5 * s), light(roof, .5))
    glow(p.ell(X(0), Y(190), 21 * s))
    p.glow(x, y - 50 * s, 180 * s, (255, 224, 130), .22)


def castle(p, x, y, s, wall, roof):
    X = lambda v: x + v * s
    Y = lambda v: y - v * s
    for dx, w, h in [(-150, 42, 210), (150, 42, 230), (-72, 40, 300), (80, 40, 280), (0, 92, 200)]:
        p.shape(p.rr(X(dx - w), Y(h), X(dx + w), Y(0), 10 * s), light(wall, .3), dark(wall, .18), edge=int(14 * s))
        if w < 60:
            c = smooth(p.poly([(X(dx - w - 16), Y(h - 6)), (X(dx), Y(h + 130)), (X(dx + w + 16), Y(h - 6))]), 7 * s)
            p.shape(c, light(roof, .3), dark(roof, .2), edge=int(14 * s), hi=.5)
            p.fill(p.stroke([(X(dx), Y(h + 124)), (X(dx), Y(h + 170))], 5 * s), dark(roof, .3))
            p.shape(p.poly([(X(dx), Y(h + 170)), (X(dx + 44), Y(h + 158)), (X(dx), Y(h + 140))]), "#FF6F9E", "#E23A74", edge=0)
            p.fill(union(p.rr(X(dx - 9), Y(h - 40), X(dx + 9), Y(h - 80), 4), p.ell(X(dx), Y(h - 42), 9 * s)), (255, 214, 120))
        else:
            for k in range(-2, 3):
                p.shape(p.rr(X(dx + k * 38 - 13), Y(h + 26), X(dx + k * 38 + 13), Y(h - 8), 5 * s), light(wall, .35), wall, edge=5)
            p.shape(union(p.rr(X(-34), Y(70), X(34), Y(0), 4), p.ell(X(0), Y(70), 34 * s)), "#FFD98A", "#E08A3A", edge=0)


def volcano(p, x, y, s):
    X = lambda v: x + v * s
    Y = lambda v: y - v * s
    p.glow(x, Y(330), 190 * s, (255, 190, 90), .6)
    for dx, dy, r in [(-10, 400, 44), (34, 440, 54), (-30, 480, 40), (10, 520, 32)]:
        p.shape(p.ell(X(dx), Y(dy), r * s), "#B98A9A", "#6E4A66", edge=int(14 * s), hi=.3)
    m = smooth(p.poly([(X(-250), Y(0)), (X(-150), Y(130)), (X(-66), Y(320)), (X(66), Y(320)), (X(150), Y(140)), (X(260), Y(0))]), 14 * s)
    p.shape(m, "#8E5058", "#3E1E34", edge=int(26 * s), hi=.3, lo=.5)
    lava = smooth(p.poly([(X(-70), Y(334)), (X(70), Y(334)), (X(58), Y(230)), (X(84), Y(120)), (X(52), Y(70)), (X(30), Y(170)), (X(6), Y(90)), (X(-20), Y(40)), (X(-34), Y(170)), (X(-62), Y(190))]), 10 * s)
    p.shape(lava, "#FFE07A", "#FF5A26", edge=int(12 * s), hi=.5, lo=.2)
    p.shape(p.ell(X(0), Y(328), 70 * s, 18 * s), "#FFF3B0", "#FFB03A", edge=0)


def snowman(p, x, y, s):
    X = lambda v: x + v * s
    Y = lambda v: y - v * s
    p.fill(p.ell(x, y, 110 * s, 20 * s).filter(blur(9)), (60, 80, 150), .4)
    for dy, r in [(80, 90), (205, 66)]:
        p.shape(p.ell(X(0), Y(dy), r * s), "#FFFFFF", "#B4CBF2", edge=int(24 * s), hi=.5, lo=.35)
    p.shape(p.stroke([(X(-54), Y(150)), (X(0), Y(138)), (X(54), Y(150))], 26 * s), "#FF6F8E", "#D93A62", edge=6)
    p.shape(p.stroke([(X(36), Y(140)), (X(48), Y(84))], 24 * s), "#FF6F8E", "#D93A62", edge=6)
    p.face(X(0), Y(205), 74 * s)
    p.shape(p.poly([(X(-6), Y(214)), (X(-6), Y(196)), (X(48), Y(200))]), "#FFB04A", "#E8742A", edge=3)
    p.shape(p.rr(X(-66), Y(272), X(66), Y(254), 8 * s), "#5B4BC0", "#352A86", edge=5)
    p.shape(p.rr(X(-42), Y(340), X(42), Y(262), 12 * s), "#6B5AD6", "#3C2F94", edge=9)
    p.fill(p.rr(X(-42), Y(284), X(42), Y(270), 2), (255, 111, 142))


def igloo(p, x, y, s):
    dome = ImageChops.multiply(p.ell(x, y, 170 * s, 165 * s), p.poly([(0, 0), (p.w, 0), (p.w, y), (0, y)]))
    p.shape(dome, "#FFFFFF", "#A9C8F4", edge=int(26 * s), hi=.5, lo=.4)
    for k in range(1, 4):
        yy = y - k * 42 * s
        hw = 168 * s * math.sqrt(max(0, 1 - (k * 42 / 165) ** 2))
        p.fill(p.stroke([(x - hw, yy), (x, yy - 8 * s), (x + hw, yy)], 5 * s), (120, 160, 220), .5)
        for j in range(-3, 4):
            xx = x + (j + (k % 2) * .5) * 52 * s
            if abs(xx - x) < hw - 14 * s:
                p.fill(p.stroke([(xx, yy), (xx, yy + 38 * s)], 5 * s), (120, 160, 220), .4)
    p.shape(ImageChops.multiply(p.ell(x + 40 * s, y, 72 * s, 92 * s), p.poly([(0, 0), (p.w, 0), (p.w, y), (0, y)])), "#EAF4FF", "#8FB4EA", edge=8)
    p.shape(ImageChops.multiply(p.ell(x + 44 * s, y, 48 * s, 68 * s), p.poly([(0, 0), (p.w, 0), (p.w, y), (0, y)])), "#3E4FA8", "#FFC05A", edge=0)


def rainbow(p, x, y, r, w):
    for k, c in enumerate(["#FF6F86", "#FFA95A", "#FFE066", "#7FE08A", "#6FC0FF", "#B08CFF"]):
        a = [(x + math.cos(t) * (r - k * w), y + math.sin(t) * (r - k * w)) for t in [math.pi + math.pi * i / 40 for i in range(41)]]
        p.shape(p.stroke(a, w + 2), light(c, .18), c, edge=4, hi=.35, lo=.1)


def cloud(p, x, y, s, top="#FFFFFF", bottom="#D9C8F2"):
    k = union(*[p.ell(x + dx * s, y + dy * s, r * s) for dx, dy, r in [(-120, 20, 58), (-60, -26, 78), (30, -44, 94), (115, -4, 68), (175, 26, 44)]], p.rr(x - 175 * s, y + 10 * s, x + 215 * s, y + 70 * s, 32 * s))
    p.shape(k, top, bottom, edge=int(26 * s), hi=.6, lo=.15)


# --- island ------------------------------------------------------------------------------

def island(w, cx, cy, rx, ry, depth, seed, fall=None, top=None):
    """Organic island top with a dripping rim over a chunky cliff, standing in the river."""
    pal = PAL[w]
    p = Pic(S, S)
    rnd = random.Random(seed)
    ph = [rnd.random() * 6.28 for _ in range(3)]

    def rim(dx=0, dy=0, k=1.0):
        out = []
        for i in range(120):
            t = math.tau * i / 120
            r = k * (1 + .07 * math.sin(3 * t + ph[0]) + .05 * math.sin(5 * t + ph[1]) + .02 * math.sin(9 * t + ph[2]))
            out.append((cx + dx + math.cos(t) * rx * r, cy + dy + math.sin(t) * ry * r))
        return out
    top_m = smooth(p.poly(rim()), 8)
    steps = 14
    cliff = union(*[p.poly(rim(0, depth * i / steps, 1 - .16 * (i / steps) ** 1.4)) for i in range(steps + 1)])
    cliff = smooth(cliff, 8)
    if w == 4:  # floating island: rock tapers to a point, no shore
        cliff = smooth(union(*[p.poly(rim(0, depth * 1.35 * i / steps, 1 - .72 * (i / steps) ** 1.5)) for i in range(steps + 1)]), 10)
        p.fill(ImageChops.offset(cliff, 0, 60).filter(blur(40)), (60, 40, 130), .25)
    else:
        foot = p.poly(rim(0, depth, .92))
        p.fill(grow(foot, 44).filter(blur(12)), (20, 30, 90) if w != 2 else (120, 20, 20), .3)
        p.fill(grow(foot, 34).filter(blur(5)), rgb(pal[3]), .38)
        p.fill(grow(foot, 18).filter(blur(4)), rgb(pal[3]), .5)
    p.shape(cliff, light(pal[1], .16), dark(pal[1], .42), edge=26, hi=.15, lo=.5)
    x = 0
    while x < S:  # rock columns
        wd = rnd.randint(34, 70)
        col = p.rr(x, 0, x + wd - 10, S, 16).filter(blur(5))
        p.fill(ImageChops.multiply(col, cliff), light(pal[1], .5) if rnd.random() < .5 else dark(pal[1], .5), .2)
        x += wd
    for _ in range(5):
        a, b = cx + (rnd.random() - .3) * rx * 1.3, cy + ry * .7 + rnd.random() * depth
        p.fill(ImageChops.multiply(p.ell(a, b, 34, 12).filter(blur(4)), cliff), light(pal[1], .6), .28)
    if fall:  # cream, water or lava pouring over the front edge
        fx, fw, a, b = fall
        yt, yb = cy + ry * .45, cy + ry * .96 + depth
        m = smooth(p.poly([(fx - fw * .7, yt), (fx + fw * .7, yt), (fx + fw, yt + 70), (fx + fw * .92, yb), (fx - fw * .92, yb), (fx - fw, yt + 70)]), 14)
        p._late = lambda a=a, b=b: (p.shape(m, light(a, .45), b, edge=20, hi=.5, lo=.25),
                           [p.fill(ImageChops.multiply(p.stroke([(fx + k * fw * .42, yt + 34 + abs(k) * 30), (fx + k * fw * .46, yb - 26)], 12).filter(blur(3)), m), (255, 255, 255), .5) for k in (-1.4, -.4, .6, 1.5)],
                           [p.shape(p.ell(fx + k * fw * .5, yb + 6 - abs(k) * 8, fw * .42, fw * .22), light(a, .6), light(b, .1), edge=9) for k in (-2, 2, -1, 1, 0)])
    # rim drips, then the lit top
    t2 = rgb(top or pal[0])
    drips = [p.ell(cx + math.cos(t) * rx * .95, cy + math.sin(t) * ry * .93 + 8, 34 + rnd.randint(-8, 12), 40 + rnd.randint(-10, 22)) for t in [math.pi * (i + .5) / 13 for i in range(13)]]
    lip = smooth(union(ImageChops.offset(top_m, 0, 20), *drips), 5)
    p.fill(ImageChops.multiply(ImageChops.offset(lip, 0, 16).filter(blur(9)), cliff), (30, 10, 50), .4)
    p.shape(lip, dark(t2, .06), dark(t2, .36), edge=14, hi=.2, lo=.3)
    p.shape(top_m, light(t2, .22), dark(t2, .06), edge=18, hi=.5, lo=.06)
    for _ in range(26):  # mottled ground
        a, r = rnd.random() * 6.28, rnd.random() ** .5 * .8
        p.fill(ImageChops.multiply(p.ell(cx + math.cos(a) * rx * r, cy + math.sin(a) * ry * r, 34, 10).filter(blur(5)), top_m), light(t2, .5) if rnd.random() < .6 else dark(t2, .25), .28)
    if fall:
        p._late()
    return p


def landmark(w):
    if w == 0:
        p = island(0, 270, 620, 440, 150, 170, 3)
        tree(p, 80, 560, 1.15, "#FF9FCB"); house(p, 330, 640, 1.12, "#B5653F", "#FF8CC2")
        lolly(p, 555, 640, 52, 130); flower(p, 180, 700, 1.3); flower(p, 610, 690, 1.1); flower(p, 470, 725, 1.2, "#FFC2DE")
        paste(p, "ui/home/hero_strawberry.png", 105, 700, 165)
    elif w == 1:
        p = island(1, 260, 620, 440, 150, 170, 5)
        crystals(p, 270, 640, 1.5, ["#8C7BFF", "#5CE0FF", "#4FB8FF", "#B07CFF", "#6FF5E0"])
        pine(p, 90, 640, 1.0, "#38B0A4"); crystals(p, 540, 690, .6, ["#FF8CE0", "#8C7BFF", "#B07CFF", "#FF8CE0", "#6FF5E0"])
        paste(p, "ui/home/hero_grapes.png", 420, 720, 160)
    elif w == 2:
        p = island(2, 260, 640, 450, 150, 160, 7)
        volcano(p, 270, 690, 1.2)
        paste(p, "ui/home/hero_orange.png", 560, 720, 150)
    elif w == 3:
        p = island(3, 260, 620, 440, 150, 170, 9)
        pine(p, 90, 600, 1.15, "#4C9CC0", "#CFE4FF"); snowman(p, 300, 700, 1.15); pine(p, 520, 660, .85, "#4C9CC0", "#CFE4FF")
        paste(p, "ui/home/hero_apple.png", 130, 720, 150)
    else:
        p = island(4, 270, 560, 440, 140, 180, 11)
        rainbow(p, 280, 580, 270, 32); cloud(p, 40, 575, .75); cloud(p, 530, 585, .62)
        paste(p, "ui/home/hero_banana.png", 270, 640, 190); flower(p, 420, 650, 1.2, "#FFC2DE"); flower(p, 130, 660, 1.2)
    return p


def falls(w):
    a, b = [("#FF9FD6", "#F065B4"), ("#8FF5FF", "#38A8E8"), ("#FFD35A", "#FF5A26"), ("#E4F4FF", "#8FC0F5"), ("#FFFFFF", "#8FB8FF")][w]
    p = island(w, 170, 380, 380, 130, 380 if w != 4 else 290, 20 + w, (250, 78, a, b), PAL[w][2] if w in (0, 1) else None)
    if w == 0:
        swirl_ball(p, 120, 330, 92, "#FF7FB8", "#FFD3E6"); swirl_ball(p, 400, 360, 60, "#7FD0FF", "#FFFFFF", 1)
        p2 = "themes/sweet/sweet_4.png"
        paste(p, p2, 270, 390, 130)
    elif w == 1:
        crystals(p, 110, 370, 1.05, ["#6FF5E0", "#8C7BFF", "#5CE0FF", "#4FB8FF", "#B07CFF"]); pine(p, 410, 390, .8, "#38B0A4")
        paste(p, "themes/animal/animal_3.png", 265, 390, 125)
    elif w == 2:
        for x, y, s in [(70, 350, 1.0), (400, 390, .8)]:
            p.shape(smooth(p.poly([(x - 80 * s, y + 10), (x - 50 * s, y - 150 * s), (x, y - 220 * s), (x + 44 * s, y - 120 * s), (x + 84 * s, y + 10)]), 8), "#8E5464", "#3E2036", edge=16, hi=.35, lo=.4)
            p.fill(p.stroke([(x - 10 * s, y - 150 * s), (x + 12 * s, y - 90 * s), (x - 8 * s, y - 30 * s)], 9 * s).filter(blur(2)), (255, 170, 60), .95)
        paste(p, "themes/drink/drink_4.png", 235, 395, 105)
    elif w == 3:
        igloo(p, 130, 390, .95); pine(p, 420, 390, .85, "#4C9CC0", "#CFE4FF")
        paste(p, "themes/drink/drink_5.png", 315, 420, 100)
    else:
        tree(p, 90, 360, 1.05, "#FF9AD0"); tree(p, 400, 380, .8, "#8FB4FF")
        paste(p, "ui/home/hero_pineapple.png", 240, 410, 130)
    return p


def grove(w):
    p = island(w, 170, 520, 350, 115, 130, 40 + w)
    if w == 0:
        lolly(p, 120, 520, 92, 180); lolly(p, 330, 540, 60, 110, "#8C6BFF"); flower(p, 230, 580, 1.4); flower(p, 430, 545, 1.1, "#FFC2DE")
        paste(p, "themes/sweet/sweet_3.png", 215, 560, 120)
    elif w == 1:
        for x, y, s, c in [(100, 500, 1.3, "#5CE0FF"), (330, 540, .95, "#B07CFF"), (420, 560, .6, "#6FF5E0")]:  # glowing mushrooms
            p.shape(p.stroke([(x, y), (x, y - 80 * s)], 34 * s), "#F0FFFF", "#A8C8E8", edge=6)
            p.glow(x, y - 100 * s, 120 * s, rgb(c), .4)
            p.shape(ImageChops.multiply(p.ell(x, y - 74 * s, 84 * s, 84 * s), p.poly([(0, 0), (S, 0), (S, y - 66 * s), (0, y - 66 * s)])), light(c, .4), dark(c, .15), edge=int(16 * s), hi=.5)
            for dx, dy in [(-34, 100), (8, 128), (42, 96)]:
                p.fill(p.ell(x + dx * s, y - dy * s, 11 * s), (255, 255, 255), .8)
        paste(p, "themes/animal/animal_2.png", 215, 570, 115)
    elif w == 2:
        p.shape(p.ell(150, 520, 150, 46), "#FFE07A", "#FF5A26", edge=10); p.glow(150, 510, 190, (255, 180, 70), .4)
        for x, y, r in [(110, 512, 16), (180, 528, 22), (220, 508, 12)]:
            p.shape(p.ell(x, y, r, r * .7), "#FFF6C0", "#FFB43E", edge=4)
        paste(p, "themes/animal/animal_4.png", 375, 570, 125)
    elif w == 3:
        for x, h, k in [(60, 210, 44), (150, 300, 54), (240, 190, 42)]:
            q = p.poly([(x - k, 530), (x - 6, 530 - h), (x + 8, 530 - h * .94), (x + k, 530)])
            p.shape(q, "#F2FBFF", "#7FB6F2", edge=12, hi=.6, lo=.3, line="#6E9FE0", lw=3)
        paste(p, "themes/animal/animal_2.png", 370, 575, 120)
    else:
        swirl_ball(p, 110, 450, 88, "#FFB84E", "#FFF0C0"); tree(p, 330, 540, .95, "#A98CFF"); flower(p, 230, 580, 1.4)
        paste(p, "themes/animal/animal_7.png", 215, 570, 125)
    return p


# --- sky scene and thumbnail -------------------------------------------------------------

def sky(p, w, hy):
    pal = PAL[w]
    p.shape(Image.new("L", (p.w, p.h), 255), pal[4], pal[5], edge=0)
    if w in (1, 3):
        for i in range(26):
            r = random.Random(i + w * 50)
            p.star(r.random() * p.w, r.random() * hy * .8, r.randint(6, 18), (255, 255, 255), .7)
    tone = ("#FFFFFF", "#E6D3F4") if w != 2 else ("#B0566A", "#6E2E50")
    for x, y, s in [(.12, .3, .9), (.36, .16, .6), (.9, .2, .8)]:
        cloud(p, p.w * x, hy * y, s * p.w / 1300, *tone)


def head(w):
    """Behind the header: sky, far hills and the world's landmark on the right."""
    p = Pic(1500, 900)
    pal = PAL[w]
    sky(p, w, 520)
    p.shape(smooth(p.poly(g.wave(0, 1500, 440, 46, 1.4, .6 + w, 900)), 6), light(pal[6], .1), pal[6], edge=16, hi=.3, lo=0)
    x, y = 1130, 440
    if w == 0:
        castle(p, x, y, .92, "#F2B8A0", "#FF6FAE")
    elif w == 1:
        crystals(p, x, y + 10, 1.35, ["#8C7BFF", "#5CE0FF", "#4FB8FF", "#B07CFF", "#6FF5E0"])
    elif w == 2:
        volcano(p, x, y + 20, .75)
    elif w == 3:
        castle(p, x, y, .92, "#CFE2FF", "#6F8CF0")
    else:
        rainbow(p, x, y + 20, 270, 32)
    p.shape(smooth(p.poly(g.wave(0, 1500, 500, 40, 1.1, 3.4 + w, 900)), 6), light(pal[7], .1), dark(pal[7], .2), edge=20, hi=.4, lo=0)
    p.save("head_%d" % w, 900)


def thumb(w, isl):
    p = Pic(600, 600)
    sky(p, w, 420)
    p.shape(smooth(p.poly(g.wave(0, 600, 380, 24, 1.2, w, 600)), 5), light(PAL[w][7], .1), dark(PAL[w][7], .25), edge=14, hi=.4, lo=0)
    box = isl.crop((0, 150, 700, 850)).resize((560, 560), Image.LANCZOS)
    p.img.alpha_composite(box, (40, 40))
    p.save("thumb_%d" % w, 220)


def world(w):
    a = landmark(w)
    thumb(w, a.img)
    a.save("isle_%d_0" % w, 560)
    falls(w).save("isle_%d_1" % w, 560)
    grove(w).save("isle_%d_2" % w, 560)
    head(w)


def chest():
    p = Pic(560, 480)
    wood, gold = "#A8482E", "#FFC43A"
    line = dark("#6E2A20", .3)
    p.shape(p.rr(50, 210, 510, 430, 34), light(wood, .1), dark(wood, .35), edge=20, line=line, lw=8, shadow=10)
    lid = smooth(union(p.rr(40, 120, 520, 230, 20), ImageChops.multiply(p.ell(280, 160, 238, 118), p.poly([(0, 0), (560, 0), (560, 170), (0, 170)]))), 8)
    p.shape(lid, light(wood, .3), wood, edge=24, hi=.4, line=line, lw=8)
    for x in (88, 472):
        p.shape(ImageChops.multiply(p.rr(x - 36, 30, x + 36, 436, 14), grow(union(lid, p.rr(50, 210, 510, 430, 34)), 6)), "#FFE27A", "#F09A1E", edge=12, hi=.5, lo=.35)
    p.shape(p.rr(34, 204, 526, 246, 14), "#FFE27A", "#F09A1E", edge=10, hi=.5, lo=.4)
    p.shape(p.rr(214, 178, 346, 318, 26), "#FFE27A", "#F09A1E", edge=14, hi=.5, lo=.4, line="#B8641A", lw=4)
    st = [(280 + math.cos(-1.57 + math.pi / 5 * i) * (50 if i % 2 == 0 else 25), 250 + math.sin(-1.57 + math.pi / 5 * i) * (50 if i % 2 == 0 else 25)) for i in range(10)]
    p.shape(smooth(p.poly(st), 3), "#FFFBE0", "#FFD23A", edge=6, line="#D9861E", lw=4)
    p.save("chest", 200)


if __name__ == "__main__":
    for a in sys.argv[1:] or ["0", "1", "2", "3", "4", "chest"]:
        chest() if a == "chest" else world(int(a))
