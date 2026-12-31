#!/usr/bin/env python3
"""Genereert resources/fonts/mini.png + mini.fnt (BMFont, tekstformaat).

Mini-bitmapfont, bewust kleiner dan het systeem-FONT_XTINY; bedoeld voor
de captions (100k/10k/1k/100u). Wordt in CI gegenereerd vóór monkeyc,
net als het launcher-icon (zie .github/workflows/build.yml).
"""
from PIL import Image, ImageDraw, ImageFont
import os

SIZE = 8                 # fontgrootte in px (digits ~6px hoog)
LINE_HEIGHT = 11
BASELINE = 9
TEXTURE_W, TEXTURE_H = 128, 32
CHARS = "0123456789ku:. "
OUT_DIR = os.path.join("resources", "fonts")

TTF_CANDIDATES = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]

font = None
for p in TTF_CANDIDATES:
    if os.path.exists(p):
        font = ImageFont.truetype(p, SIZE)
        break
if font is None:
    raise SystemExit("Geen geschikte TTF gevonden op dit systeem")

os.makedirs(OUT_DIR, exist_ok=True)
img = Image.new("RGBA", (TEXTURE_W, TEXTURE_H), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

entries = []   # (id, x, y, w, h, xoffset, yoffset, xadvance)
x = 0
for ch in CHARS:
    adv = max(1, round(font.getlength(ch)))
    if ch == " ":
        entries.append((ord(ch), 0, 0, 0, 0, 0, 0, adv))
        continue
    x0, y0, x1, y1 = d.textbbox((0, BASELINE), ch, font=font, anchor="ls")
    w, h = x1 - x0, y1 - y0
    if w == 0 or h == 0:
        entries.append((ord(ch), 0, 0, 0, 0, 0, 0, adv))
        continue
    if x + w > TEXTURE_W:
        raise SystemExit("Texture te klein voor alle glyphs")
    # teken zo dat de glyph-linkerbovenhoek exact op (x, y0) valt
    d.text((x - x0, BASELINE), ch, font=font, fill=(255, 255, 255, 255), anchor="ls")
    entries.append((ord(ch), x, y0, w, h, x0, y0, adv))
    x += w + 1

img.save(os.path.join(OUT_DIR, "mini.png"))

lines = [
    'info face="mini" size=%d bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0' % SIZE,
    "common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4" % (LINE_HEIGHT, BASELINE, TEXTURE_W, TEXTURE_H),
    'page id=0 file="mini.png"',
    "chars count=%d" % len(entries),
]
for cid, gx, gy, gw, gh, xoff, yoff, adv in entries:
    lines.append(
        "char id=%d x=%d y=%d width=%d height=%d xoffset=%d yoffset=%d xadvance=%d page=0 chnl=15"
        % (cid, gx, gy, gw, gh, xoff, yoff, adv)
    )
with open(os.path.join(OUT_DIR, "mini.fnt"), "w", encoding="ascii") as f:
    f.write("\n".join(lines) + "\n")
print("mini.fnt + mini.png weggeschreven in", OUT_DIR)
