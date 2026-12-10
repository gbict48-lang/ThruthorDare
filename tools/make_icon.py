"""Generates the 1024x1024 app icon (no alpha, as App Store requires).

Neon Night style: deep purple night, magenta/teal glow, two tilted cards (truth / dare)
and the name "TRUTH or DARE??" in Unbounded Black so it reads at home-screen size.

usage: python tools/make_icon.py <out.png> [fonts_dir]
"""
import sys, os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 1024
out = sys.argv[1]
fonts = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "TruthOrDare", "Resources", "Fonts")
BLACK = os.path.join(fonts, "Unbounded-Black.ttf")

BG_TOP, BG_BOT = (44, 16, 92), (14, 6, 34)
TEAL, RED, MAGENTA, YELLOW, WHITE = (45, 226, 198), (255, 77, 94), (255, 46, 136), (255, 200, 61), (255, 255, 255)


def font(size):
    return ImageFont.truetype(BLACK, size)


# Background: vertical gradient + two colour glows.
img = Image.new("RGB", (S, S))
d = ImageDraw.Draw(img)
for y in range(S):
    t = y / (S - 1)
    d.line([(0, y), (S, y)], fill=tuple(int(BG_TOP[i] + (BG_BOT[i] - BG_TOP[i]) * t) for i in range(3)))
img = img.convert("RGBA")


def glow(box, color, alpha, blur):
    g = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(g).ellipse(box, fill=color + (alpha,))
    img.alpha_composite(g.filter(ImageFilter.GaussianBlur(blur)))


glow((-200, -160, 560, 520), TEAL, 120, 150)
glow((460, -120, 1240, 560), MAGENTA, 150, 150)
glow((160, 560, 900, 1200), RED, 90, 170)


# Two tilted cards in the upper half, peeking behind the title.
def card(color, symbol, angle, center):
    w, h = 300, 410
    c = Image.new("RGBA", (w + 60, h + 60), (0, 0, 0, 0))
    cd = ImageDraw.Draw(c)
    cd.rounded_rectangle((30, 30, 30 + w, 30 + h), radius=46, fill=color + (255,), outline=WHITE + (230,), width=10)
    f = font(210)
    bb = cd.textbbox((0, 0), symbol, font=f)
    cd.text((30 + (w - (bb[2] - bb[0])) / 2 - bb[0], 30 + (h - (bb[3] - bb[1])) / 2 - bb[1] - 10), symbol,
            font=f, fill=(255, 255, 255, 235))
    c = c.rotate(angle, resample=Image.BICUBIC, expand=True)
    sh = Image.new("RGBA", c.size, (0, 0, 0, 0))
    sh.paste((0, 0, 0, 150), mask=c.split()[3])
    sh = sh.filter(ImageFilter.GaussianBlur(22))
    x, y = center[0] - c.size[0] // 2, center[1] - c.size[1] // 2
    img.alpha_composite(sh, (x + 8, y + 22))
    img.alpha_composite(c, (x, y))


card(TEAL, "?", 13, (360, 300))
card(RED, "!", -11, (664, 290))

# Dark band so the title always has contrast over the cards.
mask = Image.new("L", (S, S), 0)
md = ImageDraw.Draw(mask)
for y in range(400, S):
    md.line([(0, y), (S, y)], fill=min(225, int((y - 400) / 140 * 225)))
band = Image.new("RGBA", (S, S), BG_BOT + (255,))
band.putalpha(mask)
img.alpha_composite(band)


def neon_text(text, size, color, cy, glow_color=None, max_w=900):
    f = font(size)
    probe = ImageDraw.Draw(img).textbbox((0, 0), text, font=f)
    while probe[2] - probe[0] > max_w:
        size -= 4
        f = font(size)
        probe = ImageDraw.Draw(img).textbbox((0, 0), text, font=f)
    tw, th = probe[2] - probe[0], probe[3] - probe[1]
    x, y = (S - tw) / 2 - probe[0], cy - th / 2 - probe[1]
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(layer).text((x, y), text, font=f, fill=(glow_color or color) + (255,))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(26)))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(10)))
    t = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(t).text((x, y + 8), text, font=f, fill=(0, 0, 0, 120))
    img.alpha_composite(t.filter(ImageFilter.GaussianBlur(4)))
    ImageDraw.Draw(img).text((x, y), text, font=f, fill=color + (255,))


neon_text("TRUTH", 186, WHITE, 588, glow_color=TEAL)

# "or" pill
pf = font(64)
pd = ImageDraw.Draw(img)
bb = pd.textbbox((0, 0), "or", font=pf)
pw, ph = bb[2] - bb[0] + 70, 92
px, py = (S - pw) / 2, 717 - ph / 2
pd.rounded_rectangle((px, py, px + pw, py + ph), radius=ph / 2, fill=YELLOW + (255,))
pd.text((S / 2 - (bb[2] - bb[0]) / 2 - bb[0], 718 - (bb[3] - bb[1]) / 2 - bb[1]), "or", font=pf, fill=BG_BOT + (255,))

neon_text("DARE??", 186, WHITE, 846, glow_color=MAGENTA)

img.convert("RGB").save(out, "PNG")
print("saved", out)
