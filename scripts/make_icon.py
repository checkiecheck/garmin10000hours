#!/usr/bin/env python3
"""Genereert resources/drawables/launcher_icon.png (61x61).
Benodigd om te builden; run dit script één keer lokaal, of laat de
GitHub Actions workflow het doen (pip install pillow)."""
from PIL import Image, ImageDraw
import os

SIZE = 61
NAVY, GOLD, BRIGHT, RED = (10, 25, 49, 255), (197, 160, 89, 255), (255, 215, 0, 255), (230, 30, 30, 255)

img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.ellipse([0, 0, SIZE-1, SIZE-1], fill=NAVY)

c = SIZE / 2 - 0.5
# gouden ringen
for r in (12, 20, 28):
    d.ellipse([c-r, c-r, c+r, c+r], outline=GOLD, width=1)
# rode looking-glass-lijn bovenaan
d.line([c, 2, c, 12], fill=RED, width=2)
# ster
r1, r2 = 9, 4
def star(rr):
    return [(c, c-rr), (c+rr*0.4, c-rr*0.2), (c+rr, c), (c+rr*0.4, c+rr*0.2),
            (c, c+rr), (c-rr*0.4, c+rr*0.2), (c-rr, c), (c-rr*0.4, c-rr*0.2)]
d.polygon(star(r1), fill=GOLD)
d.polygon(star(r2), fill=BRIGHT)

out = os.path.join(os.path.dirname(__file__), "..", "resources", "drawables", "launcher_icon.png")
img.save(os.path.normpath(out))
print("Icon geschreven:", os.path.normpath(out))
