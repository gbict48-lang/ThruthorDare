"""Turns raw simulator screenshots into App Store marketing images (6.9", 1320x2868).

usage: python tools/frame_screenshots.py <raw_dir> <out_dir> <fonts_dir>
raw_dir contains <lang>/<n>.png (n = 1..6); output goes to <out_dir>/<lang>/<n>.png
"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1320, 2868
BG_TOP, BG_BOT = (44, 16, 92), (14, 6, 34)
COLORS = [(255, 46, 136), (45, 226, 198), (255, 77, 94), (167, 139, 250), (255, 200, 61), (61, 220, 132)]

CAPTIONS = {
    "en": [
        ("The party game", "everyone talks about"),
        ("From chill", "to extreme 🔥"),
        ("Dares matched to", "who's into who"),
        ("Truths that", "reveal everything"),
        ("3 party games", "in 1 app"),
        ("Points, awards", "& one winner"),
    ],
    "nl": [
        ("Het feestspel waar", "iedereen over praat"),
        ("Van chill", "tot extreme 🔥"),
        ("Opdrachten op basis", "van wie op wie valt"),
        ("Vragen die", "alles onthullen"),
        ("3 feestspellen", "in 1 app"),
        ("Punten, awards", "en één winnaar"),
    ],
}


def gradient():
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / (H - 1)
        d.line([(0, y), (W, y)], fill=tuple(int(BG_TOP[i] + (BG_BOT[i] - BG_TOP[i]) * t) for i in range(3)))
    return img.convert("RGBA")


def glow(img, box, color, alpha, blur):
    g = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(g).ellipse(box, fill=color + (alpha,))
    img.alpha_composite(g.filter(ImageFilter.GaussianBlur(blur)))


def fit(draw, text, font_path, size, max_w):
    while True:
        f = ImageFont.truetype(font_path, size)
        bb = draw.textbbox((0, 0), text, font=f)
        if bb[2] - bb[0] <= max_w or size <= 40:
            return f, bb
        size -= 4


def strip_emoji(s):
    # Unbounded has no emoji glyphs; keep captions to plain text.
    return "".join(ch for ch in s if ord(ch) < 0x2000).strip()


def frame(raw, lines, accent, fonts):
    img = gradient()
    glow(img, (-300, -200, 900, 900), accent, 130, 220)
    glow(img, (600, 1700, 1700, 3100), (255, 46, 136), 90, 240)
    d = ImageDraw.Draw(img)
    black = os.path.join(fonts, "Unbounded-Black.ttf")
    y = 150
    for i, line in enumerate(lines):
        text = strip_emoji(line)
        f, bb = fit(d, text, black, 104, W - 140)
        x = (W - (bb[2] - bb[0])) / 2 - bb[0]
        d.text((x, y - bb[1]), text, font=f, fill=(255, 255, 255) if i == 0 else accent)
        y += (bb[3] - bb[1]) + 34

    # Phone: screenshot with rounded corners, bezel and glow.
    shot = Image.open(raw).convert("RGBA")
    sw = 1060
    sh = int(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    radius = 110
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw, sh), radius=radius, fill=255)
    top = y + 70
    x = (W - sw) // 2
    bez = 22
    halo = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(halo).rounded_rectangle((x - bez, top - bez, x + sw + bez, top + sh + bez), radius=radius + bez,
                                           fill=accent + (150,))
    img.alpha_composite(halo.filter(ImageFilter.GaussianBlur(60)))
    ImageDraw.Draw(img).rounded_rectangle((x - bez, top - bez, x + sw + bez, top + sh + bez), radius=radius + bez,
                                          fill=(8, 4, 20, 255), outline=(255, 255, 255, 60), width=4)
    img.paste(shot, (x, top), mask)
    return img.convert("RGB")


def main():
    raw_dir, out_dir, fonts = sys.argv[1:4]
    for lang, caps in CAPTIONS.items():
        src = os.path.join(raw_dir, lang)
        if not os.path.isdir(src):
            continue
        os.makedirs(os.path.join(out_dir, lang), exist_ok=True)
        for n, lines in enumerate(caps, start=1):
            raw = os.path.join(src, f"{n}.png")
            if not os.path.exists(raw):
                print("missing", raw)
                continue
            frame(raw, lines, COLORS[(n - 1) % len(COLORS)], fonts).save(os.path.join(out_dir, lang, f"{n}.png"))
            print("framed", lang, n)


if __name__ == "__main__":
    main()
