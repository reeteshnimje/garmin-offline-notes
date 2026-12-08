"""Extract a clean FR265 device-frame template from a previous framed
store screenshot (garmin-pranayama/assets/screenshot-home.png).

Finds the display circle (the screen disc inside the near-black bezel),
erases the previous app's content (fills the disc with black), and writes:
  assets/frame-template.png   -- the reusable device frame
  assets/frame-template.json  -- {"cx": .., "cy": .., "r": ..}

Run once; frame_screenshot.py then composites raw simulator captures into
this template.
"""
import json
import math
import os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, ".."))
SRC = os.path.abspath(os.path.join(ROOT, "..", "garmin-pranayama", "assets", "screenshot-home.png"))
OUT_IMG = os.path.join(ROOT, "assets", "frame-template.png")
OUT_JSON = os.path.join(ROOT, "assets", "frame-template.json")

img = Image.open(SRC).convert("RGBA")
W, H = img.size
px = img.load()

def val(x, y):
    p = px[x, y]
    return (p[0] + p[1] + p[2]) / 3.0, p[3]

def opaque(x, y):
    # The background of the render is opaque white — only count non-white
    # pixels (watch body) so background rows don't win the span scan.
    p = px[x, y]
    return p[3] > 200 and (p[0] + p[1] + p[2]) / 3.0 < 240

# --- 1. Watch head equator: the row whose opaque span is widest -------------
best_row, best_span, best_mid = 0, 0, W / 2
for y in range(0, H, 2):
    minx, maxx = None, None
    for x in range(0, W, 2):
        if opaque(x, y):
            if minx is None:
                minx = x
            maxx = x
    if minx is not None:
        span = maxx - minx
        if span > best_span:
            best_span = span
            best_row = y
            best_mid = (minx + maxx) / 2
cy = best_row
cx = best_mid

# --- 2. Screen edge: from (cx, cy), march outward; the screen edge is the
#        last dark (<=25) sample before a sustained bright run (the bezel,
#        ~100px thick vs ~40-55px content strokes).
def screen_radius(dx, dy):
    x, y = float(cx), float(cy)
    last_dark = 0.0
    run = 0
    while 0 <= int(x) < W and 0 <= int(y) < H:
        v, a = val(int(x), int(y))
        if a < 200:
            break
        if v <= 25:
            last_dark = math.hypot(x - cx, y - cy)
            run = 0
        else:
            run += 1
            if run >= 8:  # 8 * 8px step = 64px sustained bright -> bezel
                break
        x += dx * 8
        y += dy * 8
    return last_dark

r_r = screen_radius(1, 0)
r_l = screen_radius(-1, 0)
r_d = screen_radius(0, 1)
r_u = screen_radius(0, -1)
r = (r_r + r_l + r_d + r_u) / 4
cx += (r_r - r_l) / 4
cy += (r_d - r_u) / 4

# --- 3. Erase the disc with pure black --------------------------------------
draw = ImageDraw.Draw(img)
draw.ellipse([cx - r - 4, cy - r - 4, cx + r + 4, cy + r + 4], fill=(0, 0, 0, 255))

img.save(OUT_IMG)
with open(OUT_JSON, "w") as f:
    json.dump({"cx": cx, "cy": cy, "r": r}, f, indent=1)

print("frame:", OUT_IMG)
print("circle:", json.dumps({"cx": round(cx, 1), "cy": round(cy, 1), "r": round(r, 1)}))
