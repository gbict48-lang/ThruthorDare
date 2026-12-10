"""App Store product page header (3840x1646 and 5244x2950).

Title and icon in the centre (survives cropping in every orientation), tilted phones
with real screenshots on both sides.

usage: python tools/make_header.py <raw_dir_for_lang> <icon.png> <fonts_dir> <out_prefix> <lang>
"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

raw_dir, icon_path, fonts, out_prefix, lang = sys.argv[1:6]
BLACK = os.path.join(fonts, "Unbounded-Black.ttf")
BOLD = os.path.join(fonts, "DMSans-Bold.ttf")
BG_TOP, BG_BOT = (44, 16, 92), (14, 6, 34)
TEAL, MAGENTA, RED, YELLOW = (45, 226, 198), (255, 46, 136), (255, 77, 94), (255, 200, 61)
TAG = {
    "en": "The party game everyone talks about",
    "nl": "Het feestspel waar iedereen over praat",
}[lang]
SUB = {
    "en": "Chill  ·  Party  ·  Flirty  ·  Spicy  ·  Extreme",
    "nl": "Chill  ·  Party  ·  Flirty  ·  Spicy  ·  Extreme",
}[lang]


def phone(path, height):
    shot = Image.open(path).convert("RGBA")
    w = int(shot.width * height / shot.height)
    shot = shot.resize((w, height), Image.LANCZOS)
    r = int(w * 0.12)
    bez = int(w * 0.025)
    out = Image.new("RGBA", (w + 2 * bez, height + 2 * bez), (0, 0, 0, 0))
    d = ImageDraw.Draw(out)
    d.rounded_rectangle((0, 0, out.width - 1, out.height - 1), radius=r + bez, fill=(8, 4, 20, 255),
                        outline=(255, 255, 255, 70), width=max(3, bez // 4))
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w, height), radius=r, fill=255)
    out.paste(shot, (bez, bez), mask)
    return out


def make(W, H, out):
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / (H - 1)
        d.line([(0, y), (W, y)], fill=tuple(int(BG_TOP[i] + (BG_BOT[i] - BG_TOP[i]) * t) for i in range(3)))
    img = img.convert("RGBA")

    def glow(box, color, alpha, blur):
        g = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(g).ellipse(box, fill=color + (alpha,))
        img.alpha_composite(g.filter(ImageFilter.GaussianBlur(blur)))

    u = H / 1646
    glow((-W * 0.1, -H * 0.3, W * 0.4, H * 1.0), TEAL, 110, int(260 * u))
    glow((W * 0.6, -H * 0.3, W * 1.1, H * 1.0), MAGENTA, 140, int(260 * u))
    glow((W * 0.3, H * 0.5, W * 0.7, H * 1.4), RED, 80, int(300 * u))

    # Phones: two on each side, tilted outwards.
    ph = int(min(H * 0.86, W * 0.36))
    specs = [("3.png", -9, 0.185, 0.57), ("6.png", 8, 0.045, 0.64), ("4.png", 9, 0.815, 0.57), ("2.png", -8, 0.955, 0.64)]
    for name, angle, cx, cy in [specs[1], specs[3], specs[0], specs[2]]:
        p = phone(os.path.join(raw_dir, name), ph).rotate(angle, resample=Image.BICUBIC, expand=True)
        sh = Image.new("RGBA", p.size, (0, 0, 0, 0))
        sh.paste((0, 0, 0, 170), mask=p.split()[3])
        sh = sh.filter(ImageFilter.GaussianBlur(int(40 * u)))
        x, y = int(W * cx - p.width / 2), int(H * cy - p.height / 2)
        img.alpha_composite(sh, (x + int(14 * u), y + int(30 * u)))
        img.alpha_composite(p, (x, y))

    # Centre: icon, name, tagline.
    icon = Image.open(icon_path).convert("RGBA")
    isz = int(H * 0.30)
    icon = icon.resize((isz, isz), Image.LANCZOS)
    m = Image.new("L", (isz, isz), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, isz, isz), radius=int(isz * 0.225), fill=255)
    halo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ix, iy = (W - isz) // 2, int(H * 0.12)
    ImageDraw.Draw(halo).rounded_rectangle((ix, iy, ix + isz, iy + isz), radius=int(isz * 0.225), fill=MAGENTA + (170,))
    img.alpha_composite(halo.filter(ImageFilter.GaussianBlur(int(60 * u))))
    img.paste(icon, (ix, iy), m)

    d = ImageDraw.Draw(img)

    def centered(text, font_path, size, y, color, max_w, glow_color=None):
        while True:
            f = ImageFont.truetype(font_path, size)
            bb = d.textbbox((0, 0), text, font=f)
            if bb[2] - bb[0] <= max_w:
                break
            size -= 4
        x = (W - (bb[2] - bb[0])) / 2 - bb[0]
        if glow_color:
            layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            ImageDraw.Draw(layer).text((x, y - bb[1]), text, font=f, fill=glow_color + (255,))
            img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(int(30 * u))))
        ImageDraw.Draw(img).text((x, y - bb[1]), text, font=f, fill=color)
        return y + (bb[3] - bb[1])

    y = iy + isz + int(60 * u)
    y = centered("TRUTH or DARE??", BLACK, int(150 * u), y, (255, 255, 255), W * 0.38, MAGENTA)
    y = centered(TAG, BLACK, int(64 * u), y + int(46 * u), YELLOW, W * 0.38)
    centered(SUB, BOLD, int(46 * u), y + int(40 * u), (233, 228, 250), W * 0.36)

    img.convert("RGB").save(out, "PNG")
    print("saved", out, (W, H))


make(3840, 1646, f"{out_prefix}-3840x1646.png")
make(5244, 2950, f"{out_prefix}-5244x2950.png")
