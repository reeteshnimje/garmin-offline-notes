"""Generate Connect IQ Store listing icons (500x500 + 128x128).

Design language matches the app: near-black rounded tile, white note
sheet with folded corner and amber text lines, green check badge with a
soft cyan glow. Rendered 4x supersampled, downscaled with Lanczos.
"""
import math
import os
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
SS = 4          # supersample factor
S = 500 * SS    # working canvas: 2000x2000

BG_TOP = (26, 32, 44)     # 0x1A202C
BG_BOT = (9, 12, 18)      # 0x090C12
SHEET = (250, 251, 253, 255)
FOLD = (176, 182, 194, 255)
AMBER = (232, 163, 61, 255)
GREEN = (55, 200, 113, 255)
GREEN_DARK = (14, 42, 24, 255)
CYAN = (108, 200, 232, 255)

img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)

# ---- tile with vertical gradient -------------------------------------------
tile_r = 110 * SS
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], radius=tile_r, fill=255)

grad = Image.new("RGBA", (S, S))
gd = ImageDraw.Draw(grad)
for y in range(S):
    t = y / (S - 1)
    c = tuple(int(BG_TOP[i] + (BG_BOT[i] - BG_TOP[i]) * t) for i in range(3)) + (255,)
    gd.line([(0, y), (S, y)], fill=c)
img.paste(grad, (0, 0), mask)

# subtle cyan sheen top-left
sheen = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(sheen).ellipse([-S * 0.4, -S * 0.5, S * 0.9, S * 0.45], fill=(38, 74, 92, 70))
sheen = sheen.filter(ImageFilter.GaussianBlur(S * 0.08))
img.paste(sheen, (0, 0), Image.composite(sheen.split()[3], Image.new("L", (S, S), 0), mask))

# ---- note sheet -------------------------------------------------------------
sheet_w, sheet_h = 270 * SS, 340 * SS
sx, sy = (S - sheet_w) // 2, (S - sheet_h) // 2 - 20 * SS
fold = 58 * SS

# drop shadow under the sheet
sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(sh).rounded_rectangle([sx + 10 * SS, sy + 16 * SS, sx + sheet_w + 10 * SS, sy + sheet_h + 16 * SS],
                                     radius=14 * SS, fill=(0, 0, 0, 110))
sh = sh.filter(ImageFilter.GaussianBlur(10 * SS))
img.alpha_composite(sh)

draw.rounded_rectangle([sx, sy, sx + sheet_w, sy + sheet_h], radius=16 * SS, fill=SHEET)
# folded corner: cut + flap
draw.polygon([(sx + sheet_w - fold, sy), (sx + sheet_w, sy), (sx + sheet_w, sy + fold)], fill=(20, 24, 31, 255))
draw.polygon([(sx + sheet_w - fold, sy), (sx + sheet_w, sy + fold), (sx + sheet_w - fold, sy + fold)], fill=FOLD)

# amber text lines
line_h = 12 * SS
for i, ly in enumerate([92, 138, 250]):
    w = sheet_w - 56 * SS if i < 2 else sheet_w - 110 * SS
    draw.rounded_rectangle([sx + 34 * SS, sy + ly * SS, sx + 34 * SS + w, sy + ly * SS + line_h],
                           radius=line_h // 2, fill=AMBER)

# ---- green check badge with glow -------------------------------------------
badge_cx, badge_cy = sx + sheet_w - 30 * SS, sy + sheet_h - 30 * SS
badge_r = 62 * SS

glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse([badge_cx - badge_r - 20 * SS, badge_cy - badge_r - 20 * SS,
                              badge_cx + badge_r + 20 * SS, badge_cy + badge_r + 20 * SS],
                             fill=CYAN[:3] + (120,))
glow = glow.filter(ImageFilter.GaussianBlur(18 * SS))
img.alpha_composite(glow)

draw.ellipse([badge_cx - badge_r, badge_cy - badge_r, badge_cx + badge_r, badge_cy + badge_r], fill=GREEN)
# white check
pts = [(badge_cx - 26 * SS, badge_cy + 2 * SS),
       (badge_cx - 8 * SS, badge_cy + 22 * SS),
       (badge_cx + 28 * SS, badge_cy - 20 * SS)]
draw.line(pts, fill=(255, 255, 255, 255), width=16 * SS, joint="curve")
for p in (pts[0], pts[2]):
    draw.ellipse([p[0] - 8 * SS, p[1] - 8 * SS, p[0] + 8 * SS, p[1] + 8 * SS], fill=(255, 255, 255, 255))

# ---- export -----------------------------------------------------------------
os.makedirs(OUT_DIR, exist_ok=True)
img_500 = img.resize((500, 500), Image.LANCZOS)
img_500.save(os.path.join(OUT_DIR, "500x500icon.png"))
img.resize((128, 128), Image.LANCZOS).save(os.path.join(OUT_DIR, "128x128icon.png"))
print("wrote 500x500icon.png and 128x128icon.png")
