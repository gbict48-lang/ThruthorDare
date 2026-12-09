"""Generates the 1024x1024 app icon (no alpha, as App Store requires)."""
import sys, math
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 1024
out = sys.argv[1]

# Diagonal gradient: hot pink -> purple -> deep blue
img = Image.new("RGB", (S, S))
px = img.load()
stops = [(0.0, (255, 60, 172)), (0.55, (120, 75, 160)), (1.0, (30, 20, 70))]
def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))
for y in range(S):
    for x in range(S):
        t = (x * 0.35 + y * 0.65) / S
        for i in range(len(stops) - 1):
            if stops[i][0] <= t <= stops[i + 1][0]:
                tt = (t - stops[i][0]) / (stops[i + 1][0] - stops[i][0])
                px[x, y] = lerp(stops[i][1], stops[i + 1][1], tt)
                break

# Soft glow
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse((180, 140, 844, 804), fill=(255, 120, 200, 110))
glow = glow.filter(ImageFilter.GaussianBlur(120))
img = Image.alpha_composite(img.convert("RGBA"), glow)

# Two playing cards: blue "T" (truth) tilted left, red "D" (dare) tilted right
def card(color, letter, angle, offset):
    w, h = 400, 560
    c = Image.new("RGBA", (w + 80, h + 80), (0, 0, 0, 0))
    d = ImageDraw.Draw(c)
    d.rounded_rectangle((40, 40, 40 + w, 40 + h), radius=60, fill=color, outline=(255, 255, 255, 235), width=14)
    font = None
    for name in ["arialbd.ttf", "Arial Bold.ttf", "DejaVuSans-Bold.ttf"]:
        try:
            font = ImageFont.truetype(name, 330); break
        except OSError:
            pass
    font = font or ImageFont.load_default()
    bbox = d.textbbox((0, 0), letter, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    d.text((40 + (w - tw) / 2 - bbox[0], 40 + (h - th) / 2 - bbox[1]), letter, font=font, fill=(255, 255, 255, 255))
    c = c.rotate(angle, resample=Image.BICUBIC, expand=True)
    shadow = Image.new("RGBA", c.size, (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 140), mask=c.split()[3])
    shadow = shadow.filter(ImageFilter.GaussianBlur(24))
    x = (S - c.size[0]) // 2 + offset[0]
    y = (S - c.size[1]) // 2 + offset[1]
    img.alpha_composite(shadow, (x + 10, y + 26))
    img.alpha_composite(c, (x, y))

card((40, 170, 240, 255), "T", 14, (-150, 10))
card((240, 40, 90, 255), "D", -12, (150, -10))

# Question marks badge
d = ImageDraw.Draw(img)
d.ellipse((392, 700, 632, 940), fill=(255, 210, 60, 255), outline=(255, 255, 255, 255), width=12)
try:
    qf = ImageFont.truetype("arialbd.ttf", 150)
except OSError:
    qf = ImageFont.load_default()
bb = d.textbbox((0, 0), "??", font=qf)
d.text((512 - (bb[2] - bb[0]) / 2 - bb[0], 820 - (bb[3] - bb[1]) / 2 - bb[1]), "??", font=qf, fill=(60, 10, 60, 255))

img.convert("RGB").save(out, "PNG")
print("saved", out)
