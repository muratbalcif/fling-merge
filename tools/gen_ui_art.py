"""Generates the 3D-style UI illustrations: one scene per game mode and one per adventure world.

Run: python3 tools/gen_ui_art.py   (needs Pillow; run tools/gen_theme_art.py first for the sprites).
Output: assets/ui/modes/<art>.png and assets/ui/worlds/world_<n>.png (512 px, transparent).
Reuses the shaded/glossy painter and the character sprites from gen_theme_art.py.
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(__file__))
from gen_theme_art import Art, S, hexc, dark, light, circ, ell, poly, rrect, union, minus, inter, leaf, star_pts

HERE = os.path.dirname(__file__)
THEMES = os.path.join(HERE, "..", "assets", "themes")
OUT = os.path.join(HERE, "..", "assets", "ui")
SIZE = 512


def sprite(theme, lvl, px):
    im = Image.open(os.path.join(THEMES, theme, "%s_%d.png" % (theme, lvl))).convert("RGBA")
    return im.resize((px, px), Image.LANCZOS)


def put(a, theme, lvl, cx, cy, px, angle=0):
    im = sprite(theme, lvl, px)
    if angle:
        im = im.rotate(angle, resample=Image.BICUBIC, expand=True)
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0))  # soft contact shadow
    sh.putalpha(im.getchannel("A").point(lambda v: v * 0.35))
    sh = Image.composite(Image.new("RGBA", im.size, (40, 10, 60, 255)), sh, sh.getchannel("A"))
    sh = sh.filter(ImageFilter.GaussianBlur(px * 0.05))
    a.img.alpha_composite(sh, (int(cx - im.width / 2 + px * 0.04), int(cy - im.height / 2 + px * 0.08)))
    a.img.alpha_composite(im, (int(cx - im.width / 2), int(cy - im.height / 2)))


def backdrop(a, top, bottom):
    """Rounded glossy tile with a sky gradient: the stage every scene stands on."""
    m = rrect(40, 40, S - 40, S - 40, 170)
    a.solid(m.filter(ImageFilter.MaxFilter(25)), dark(hexc(bottom), 0.45))
    g = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(g)
    t0, t1 = hexc(top), hexc(bottom)
    for y in range(S):
        t = y / S
        d.line((0, y, S, y), fill=tuple(int(t0[i] + (t1[i] - t0[i]) * t) for i in range(3)) + (255,))
    g.putalpha(m)
    a.img.alpha_composite(g)
    gl = inter(ell(90, 60, S - 90, 330), m).filter(ImageFilter.GaussianBlur(30)).point(lambda v: int(v * 0.35))
    a.solid_alpha(gl, (255, 255, 255, 255))
    return m


def hill(a, m, y, col, amp=40, freq=1.0, ph=0.0):
    pts = [(x, y + math.sin(x / S * math.tau * freq + ph) * amp) for x in range(0, S + 16, 16)] + [(S, S), (0, S)]
    a.part(inter(poly(pts), m), hexc(col), outline=False, gloss=False, shade=0.18)


def cloud(a, cx, cy, s):
    m = union(circ(cx, cy, 60 * s), circ(cx + 60 * s, cy + 15 * s, 45 * s), circ(cx - 60 * s, cy + 18 * s, 42 * s))
    a.part(m, (255, 255, 255, 255), outline=False, gloss=False, shade=0.1)


# --- game modes ----------------------------------------------------------------------------

def mode_sling():
    a = Art(); m = backdrop(a, "#FFB3CF", "#FF5F98")
    cloud(a, 300, 230, 1.0); hill(a, m, 800, "#7BD96A", 30)
    wood = hexc("#B06A33")
    a.part(union(rrect(330, 560, 400, 860, 30), poly([(340, 600), (390, 600), (300, 380), (250, 400)]),
                 poly([(345, 600), (395, 600), (480, 400), (430, 380)])), wood, shade=0.35)
    d = a.draw()
    d.line((270, 400, 520, 470), fill=hexc("#5A2D82"), width=16); d.line((455, 400, 520, 470), fill=hexc("#5A2D82"), width=16)
    for i in range(4):  # motion trail
        d.ellipse((560 + i * 50, 330 - i * 50, 600 + i * 50, 370 - i * 50), fill=(255, 255, 255, 180 - i * 40))
    put(a, "fruit", 1, 540, 450, 250)
    put(a, "fruit", 4, 730, 240, 220, -15)
    return a


def mode_rain():
    a = Art(); m = backdrop(a, "#8FD8FF", "#3E8BFF")
    cloud(a, 330, 210, 1.3); cloud(a, 700, 260, 0.9)
    d = a.draw()
    for x, y in [(260, 420), (420, 470), (620, 400), (780, 520), (330, 620)]:
        d.line((x, y, x - 14, y + 60), fill=(255, 255, 255, 150), width=10)
    put(a, "fruit", 2, 360, 470, 210, 10)
    put(a, "fruit", 5, 640, 560, 230, -12)
    put(a, "fruit", 3, 480, 760, 230)
    return a


def mode_board():
    a = Art(); m = backdrop(a, "#A8F0B8", "#34B86A")
    a.part(rrect(170, 190, 854, 874, 70), hexc("#7B63F0"), shade=0.25)
    for i in range(9):
        x, y = 210 + (i % 3) * 210, 230 + (i // 3) * 210
        a.part(rrect(x, y, x + 184, y + 184, 40), hexc("#B9A9FF" if i % 2 else "#9C88FA"), outline=False, gloss=False, shade=0.12)
    for i, l in [(0, 2), (1, 2), (4, 3), (8, 5), (6, 1)]:
        put(a, "fruit", l, 302 + (i % 3) * 210, 322 + (i // 3) * 210, 175)
    a.sparkle(520, 250, 60, hexc("#FFE45C"))
    return a


def mode_target():
    a = Art(); m = backdrop(a, "#FFE3A3", "#FF9A1F")
    for r, col in [(330, "#FFFFFF"), (260, "#FF4F6A"), (190, "#FFFFFF"), (120, "#FF4F6A")]:
        a.part(circ(512, 540, r), hexc(col), outline=r == 330, gloss=r == 330, shade=0.15)
    put(a, "fruit", 4, 512, 520, 230)
    a.sparkle(800, 260, 55, hexc("#FFFFFF")); a.sparkle(240, 300, 40, hexc("#FFFFFF"))
    return a


def mode_belt():
    a = Art(); m = backdrop(a, "#D9C6FF", "#8A5CFF")
    a.part(rrect(110, 600, 914, 720, 60), hexc("#4A3A7A"), shade=0.3)
    for x in range(170, 900, 120):
        a.part(circ(x, 660, 34), hexc("#C9C2E8"), outline=False, shade=0.3)
    d = a.draw()
    for x in (300, 520, 740):
        d.polygon([(x, 790), (x + 50, 815), (x, 840)], fill=(255, 255, 255, 200))
    for x, l in [(260, 1), (500, 3), (740, 2)]:
        put(a, "fruit", l, x, 500, 200)
    return a


def mode_timer():
    a = Art(); m = backdrop(a, "#FFF1A8", "#FFB020")
    d = a.draw()
    for i in range(5):  # speed lines
        y = 330 + i * 90
        d.rounded_rectangle((120, y, 300 - i * 20, y + 22), 11, fill=(255, 255, 255, 170))
    a.part(rrect(470, 170, 570, 240, 20), hexc("#FF4F6A"))
    a.part(circ(540, 540, 280), hexc("#FFFFFF"), shade=0.15)
    a.part(circ(540, 540, 225), hexc("#FFE7F0"), outline=False, gloss=False, shade=0.08)
    d = a.draw()
    d.pieslice((315, 315, 765, 765), -90, 30, fill=hexc("#FF7AA8", 200))
    d.line((540, 540, 540, 360), fill=hexc("#3A1F5C"), width=26)
    d.line((540, 540, 660, 600), fill=hexc("#3A1F5C"), width=26)
    a.part(circ(540, 540, 32), hexc("#FF4F6A"), outline=False)
    put(a, "fruit", 1, 790, 780, 190, -10)
    return a


def mode_relax():
    a = Art(); m = backdrop(a, "#C2F5FF", "#8E9BFF")
    cloud(a, 300, 300, 1.1); cloud(a, 720, 220, 0.8)
    hill(a, m, 820, "#8EE3B5", 25, 0.8)
    for x, y, l, s in [(330, 560, 6, 260), (690, 480, 3, 200), (560, 760, 2, 160)]:
        put(a, "fruit", l, x, y, s)
    for x, y in [(220, 420), (820, 700), (470, 330)]:
        a.sparkle(x, y, 32, (255, 255, 255, 230))
    return a


# --- adventure worlds ----------------------------------------------------------------------

def world(top, bottom, ground, extra):
    def make():
        a = Art(); m = backdrop(a, top, bottom)
        cloud(a, 260, 240, 0.9)
        hill(a, m, 700, ground[0], 50, 1.1)
        hill(a, m, 800, ground[1], 35, 0.7, 1.5)
        extra(a, m)
        return a
    return make


def candy_extra(a, m):
    a.part(rrect(380, 470, 640, 740, 40), hexc("#FFE1F0"))                    # cupcake house
    a.part(union(circ(510, 440, 170), circ(400, 500, 90), circ(620, 500, 90)), hexc("#FF7AB8"))
    a.part(circ(510, 270, 45), hexc("#FF3B5C"))
    a.part(rrect(470, 600, 550, 740, 40), hexc("#B9733A"), outline=False)
    a.part(union(circ(790, 480, 70), rrect(780, 540, 800, 760, 10)), hexc("#7AD7FF"))  # lollipop
    put(a, "sweet", 4, 230, 690, 180)


def crystal_extra(a, m):
    for x, h, col in [(300, 330, "#7FE7FF"), (470, 460, "#B58CFF"), (650, 380, "#7FFFD2"), (790, 280, "#FF9CE6")]:
        a.part(poly([(x - 70, 760), (x, 760 - h), (x + 70, 760)]), hexc(col), shade=0.2)
    put(a, "animal", 3, 230, 720, 170)


def lava_extra(a, m):
    a.part(poly([(260, 800), (480, 330), (560, 330), (780, 800)]), hexc("#8A3B2E"), shade=0.35)
    a.part(union(ell(440, 300, 600, 380), circ(520, 260, 60), circ(470, 220, 40)), hexc("#FF6A2B"))
    a.part(poly([(480, 360), (560, 360), (600, 560), (440, 520)]), hexc("#FFA22B"), outline=False)
    put(a, "drink", 5, 800, 720, 170)


def frozen_extra(a, m):
    a.part(union(circ(512, 600, 170), circ(512, 410, 120)), hexc("#FFFFFF"), shade=0.15)  # snowman
    a.part(poly([(512, 410), (512, 440), (600, 425)]), hexc("#FF8A2B"), outline=False)
    a.face(512, 400, 110)
    for x, y in [(220, 300), (800, 360), (720, 200)]:
        a.sparkle(x, y, 40, (255, 255, 255, 255))
    a.part(circ(780, 260, 60), hexc("#FFE45C"))  # star-planet


def rainbow_extra(a, m):
    d = a.draw()
    for i, col in enumerate(["#FF5D8F", "#FF9A3C", "#FFD23F", "#3EE6C1", "#4DA8FF", "#A779FF"]):
        r = 360 - i * 34
        d.arc((512 - r, 760 - r, 512 + r, 760 + r), 180, 360, fill=hexc(col), width=34)
    a.part(union(circ(512, 300, 80)), hexc("#FFE45C"))
    a.img.alpha_composite(Image.new("RGBA", (S, S), (0, 0, 0, 0)))
    for x, t, l in [(330, "fruit", 6), (690, "sweet", 5)]:
        put(a, t, l, x, 720, 170)


WORLDS = [
    world("#FFC2E0", "#FF7AB8", ("#9BE07A", "#6CC65A"), candy_extra),
    world("#B6F0FF", "#4AA8E8", ("#7FD6A8", "#3FAF80"), crystal_extra),
    world("#FFB36B", "#C9302C", ("#6B2B26", "#4A1E1A"), lava_extra),
    world("#D6E6FF", "#5B6BD6", ("#FFFFFF", "#D8E8FF"), frozen_extra),
    world("#FFE6FA", "#9A7CFF", ("#A7F0C0", "#7ADCA0"), rainbow_extra),
]

MODES = {"sling": mode_sling, "rain": mode_rain, "board": mode_board, "target": mode_target,
         "belt": mode_belt, "timer": mode_timer, "relax": mode_relax}


def save(a, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    a.img.resize((SIZE, SIZE), Image.LANCZOS).save(path)
    print("ok", os.path.relpath(path, OUT))


if __name__ == "__main__":
    for name, fn in MODES.items():
        save(fn(), os.path.join(OUT, "modes", name + ".png"))
    for i, fn in enumerate(WORLDS):
        save(fn(), os.path.join(OUT, "worlds", "world_%d.png" % i))
