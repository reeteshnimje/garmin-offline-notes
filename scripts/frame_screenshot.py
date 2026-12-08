"""Composite raw simulator screenshots into the FR265 device frame.

Usage:
    python3 scripts/frame_screenshot.py assets/raw/*.png

Reads assets/frame-template.png + frame-template.json (see
gen_frame_template.py), pastes each raw capture into the display disc
(centre-cropped, scaled, circle-clipped) and writes
assets/screenshot-<stem>.png ready for the store listing.
"""
import json
import os
import sys
from PIL import Image, ImageDraw, ImageOps

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, ".."))
TEMPLATE = os.path.join(ROOT, "assets", "frame-template.png")
GEOM = os.path.join(ROOT, "assets", "frame-template.json")

template = Image.open(TEMPLATE).convert("RGBA")
geom = json.load(open(GEOM))
cx, cy, r = geom["cx"], geom["cy"], geom["r"]

if len(sys.argv) < 2:
    print(__doc__)
    sys.exit(1)

for path in sys.argv[1:]:
    raw = Image.open(path).convert("RGBA")
    side = min(raw.size)
    raw = ImageOps.fit(raw, (side, side), Image.LANCZOS)
    d = int(r * 2 + 2)  # +2px overlap avoids bright edge halos
    raw = raw.resize((d, d), Image.LANCZOS)
    mask = Image.new("L", (d, d), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, d - 1, d - 1], fill=255)
    out = template.copy()
    out.paste(raw, (int(cx - d / 2), int(cy - d / 2)), mask)
    stem = os.path.splitext(os.path.basename(path))[0]
    dest = os.path.join(ROOT, "assets", "screenshot-%s.png" % stem)
    out.save(dest)
    print("wrote", dest)
