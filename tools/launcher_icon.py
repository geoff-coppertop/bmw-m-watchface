#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.8"
# dependencies = ["pillow"]
# ///
"""Write resources/drawables/launcher_icon.png: the face badge's three stripes and the M on black.

    uv run tools/launcher_icon.py [size]     # default 65, the Venu X1's launcher icon size

Colours come from source/Theme.mc and the geometry matches source/Logo.mc and the badge on the dial.
Pillow is installed by uv on first run.
"""
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
size = int(sys.argv[1]) if len(sys.argv) > 1 else 65

theme = (ROOT / "source" / "Theme.mc").read_text()
consts = dict(re.findall(r"const (\w+)\s*=\s*(0x[0-9A-Fa-f]+)\s*;", theme))
col = lambda n: "#%06X" % int(consts[n], 0)

S = 8                                           # supersample, then shrink for smooth edges
img = Image.new("RGB", (size * S, size * S), col("BLACK"))
d = ImageDraw.Draw(img)
k = (size - 8) / 266 * S                        # the badge spans 266 logo units (Logo.WIDTH); leave a 4 px margin
left, top = 4 * S, (size * S - 99 * k) / 2
P = lambda pts: [(left + (x - 9) * k, top + y * k) for x, y in pts]
for xt, c in ((66, "BLUE"), (102, "NAVY"), (138, "RED")):          # Logo.stripeTop: they touch
    d.polygon(P([(xt, 0), (xt + 36, 0), (xt + 36 - 57, 99), (xt - 57, 99)]), fill=col(c))
M = [(117, 99), (174, 0), (212.5, 0), (212.5, 40), (237, 0), (275, 0), (275, 99),
     (239.5, 99), (239.5, 58), (214.5, 99), (181.5, 99), (181.5, 58), (156.5, 99)]       # Logo.mPoints
d.polygon(P(M), fill=col("WHITE"))
out = ROOT / "resources" / "drawables" / "launcher_icon.png"
img.resize((size, size), Image.LANCZOS).save(out)
print("wrote", out, "(%dx%d)" % (size, size))
