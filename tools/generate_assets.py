#!/usr/bin/env python3
"""Generate the 64x64 RGBA icon set for Frontier Bastion.

The game loads these PNGs at runtime, so no Godot import step is needed.
Run from the project root: python3 tools/generate_assets.py
"""
import math
from pathlib import Path
from PIL import Image, ImageDraw

S = 4  # draw at 4x and downscale for smoother edges
OUT = Path(__file__).resolve().parent.parent / "assets" / "generated"
OUT.mkdir(parents=True, exist_ok=True)


def canvas():
    img = Image.new("RGBA", (64 * S, 64 * S), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def rect(d, x, y, w, h, fill, outline=None, width=2):
    d.rectangle([x * S, y * S, (x + w) * S, (y + h) * S],
                fill=fill, outline=outline, width=width * S)


def ell(d, x, y, w, h, fill, outline=None, width=2):
    d.ellipse([x * S, y * S, (x + w) * S, (y + h) * S],
              fill=fill, outline=outline, width=width * S)


def poly(d, pts, fill, outline=None, width=2):
    d.polygon([(x * S, y * S) for x, y in pts],
              fill=fill, outline=outline, width=width * S)


def line(d, pts, fill, width=2):
    d.line([(x * S, y * S) for x, y in pts], fill=fill, width=width * S)


def save(img, name):
    img = img.resize((64, 64), Image.LANCZOS)
    img.save(OUT / name)


# ---------------------------------------------------------------- terrain
img, d = canvas()
rect(d, 0, 0, 64, 64, "#5f8b52")
# soft mottling, low contrast so the tile does not read as polka dots
for x, y, r, col in [(12, 16, 9, "#5a854d"), (34, 8, 8, "#6a9660"), (52, 26, 10, "#5a854d"),
                     (16, 44, 8, "#6a9660"), (42, 48, 9, "#5a854d"), (58, 54, 7, "#6a9660"),
                     (28, 34, 7, "#6a9660")]:
    ell(d, x - r, y - r, r * 2, r * 2, col)
# grass blades
for x, y in [(6, 52), (14, 46), (22, 54), (30, 42), (38, 52), (46, 44), (54, 50),
             (10, 24), (20, 18), (32, 26), (44, 16), (56, 30), (26, 58), (48, 58)]:
    line(d, [(x, y), (x + 2, y - 8)], "#3f6b3a", 1)
# small stones
for x, y in [(24, 38), (50, 20), (36, 48), (8, 34)]:
    ell(d, x - 1, y - 1, 2, 2, "#8a8a92")
save(img, "terrain.png")

# ---------------------------------------------------------------- wood
img, d = canvas()
rect(d, 28, 38, 8, 20, "#8a5a3a", "#5a3a22", 2)
ell(d, 16, 18, 32, 28, "#3f8a4a", "#2f5a35", 2)
ell(d, 10, 24, 20, 18, "#4f9a55", "#2f5a35", 2)
ell(d, 34, 24, 20, 18, "#5aa85f", "#2f5a35", 2)
ell(d, 24, 12, 16, 14, "#6fb86a", "#2f5a35", 2)
line(d, [(32, 46), (32, 56)], "#6a4a2a", 2)
save(img, "tree.png")

# ---------------------------------------------------------------- stone
img, d = canvas()
poly(d, [(18, 50), (22, 30), (36, 22), (48, 30), (50, 50), (40, 56), (26, 56)],
     "#9a9aa2", "#5a5a62", 2)
poly(d, [(24, 32), (34, 26), (42, 32), (38, 40), (28, 40)],
     "#b8b8c0", "#7a7a82", 1)
line(d, [(24, 48), (42, 48)], "#7a7a82", 1)
save(img, "rock.png")

# ---------------------------------------------------------------- metal ore
img, d = canvas()
poly(d, [(32, 14), (44, 26), (42, 48), (24, 52), (18, 30)],
     "#8fd0e8", "#3f7a8a", 2)
poly(d, [(32, 18), (38, 28), (34, 44), (26, 38)],
     "#c8ecff", "#6aa8b8", 1)
line(d, [(20, 32), (42, 30)], "#6aa8b8", 1)
line(d, [(24, 48), (40, 42)], "#6aa8b8", 1)
ell(d, 48, 16, 6, 6, "#ffe69b")
save(img, "metal_ore.png")

# ---------------------------------------------------------------- HQ
img, d = canvas()
rect(d, 14, 34, 36, 22, "#d9b56a", "#7a5a3a", 2)
rect(d, 14, 24, 10, 12, "#d9b56a", "#7a5a3a", 2)
rect(d, 27, 18, 10, 18, "#d9b56a", "#7a5a3a", 2)
rect(d, 40, 24, 10, 12, "#d9b56a", "#7a5a3a", 2)
rect(d, 28, 42, 8, 14, "#7a5a3a", "#5a3a22", 1)
line(d, [(32, 12), (32, 24)], "#5a3a22", 2)
poly(d, [(32, 12), (44, 16), (32, 20)], "#d85f62", "#8a3a3a", 1)
line(d, [(18, 40), (46, 40)], "#b08a4a", 1)
save(img, "hq.png")

# ---------------------------------------------------------------- outpost
img, d = canvas()
poly(d, [(14, 54), (32, 20), (50, 54)], "#e08a5a", "#7a4a2a", 2)
line(d, [(32, 20), (32, 54)], "#b06a3a", 1)
line(d, [(22, 44), (42, 44)], "#b06a3a", 1)
line(d, [(32, 12), (32, 22)], "#5a3a22", 2)
poly(d, [(32, 12), (44, 16), (32, 20)], "#d85f62", "#8a3a3a", 1)
save(img, "outpost.png")

# ---------------------------------------------------------------- wood wall
img, d = canvas()
for x in [12, 24, 36]:
    rect(d, x, 18, 10, 38, "#b07a4a", "#6a4a2a", 2)
    line(d, [(x + 5, 22), (x + 5, 52)], "#8a5a3a", 1)
    ell(d, x + 3, 24, 3, 3, "#5a3a22")
    ell(d, x + 3, 48, 3, 3, "#5a3a22")
save(img, "wall_wood.png")

# ---------------------------------------------------------------- stone wall
img, d = canvas()
rect(d, 10, 20, 14, 14, "#9a9aa2", "#5a5a62", 2)
rect(d, 26, 18, 14, 14, "#9a9aa2", "#5a5a62", 2)
rect(d, 42, 22, 12, 14, "#9a9aa2", "#5a5a62", 2)
rect(d, 12, 38, 16, 14, "#9a9aa2", "#5a5a62", 2)
rect(d, 30, 36, 16, 14, "#9a9aa2", "#5a5a62", 2)
rect(d, 48, 40, 8, 14, "#9a9aa2", "#5a5a62", 2)
line(d, [(10, 34), (54, 34)], "#5a5a62", 1)
line(d, [(12, 52), (56, 52)], "#5a5a62", 1)
save(img, "wall_stone.png")

# ---------------------------------------------------------------- arrow tower
img, d = canvas()
rect(d, 22, 30, 20, 26, "#8fd0e8", "#3f7a8a", 2)
poly(d, [(18, 30), (32, 16), (46, 30)], "#5fa8c8", "#3f7a8a", 2)
line(d, [(32, 20), (32, 8)], "#ffe69b", 2)
poly(d, [(32, 8), (38, 14), (26, 14)], "#ffe69b", "#b08a3a", 1)
rect(d, 28, 38, 8, 10, "#3f7a8a", "#2a5a6a", 1)
save(img, "tower_arrow.png")

# ---------------------------------------------------------------- cannon tower
img, d = canvas()
rect(d, 22, 30, 20, 26, "#e08a5a", "#7a4a2a", 2)
poly(d, [(18, 30), (32, 16), (46, 30)], "#c86a3a", "#7a4a2a", 2)
rect(d, 34, 18, 16, 8, "#5a3a22", "#3a2a12", 2)
ell(d, 50, 22, 6, 6, "#5a3a22", "#3a2a12", 1)
rect(d, 28, 38, 8, 10, "#7a4a2a", "#5a3a22", 1)
save(img, "tower_cannon.png")

# ---------------------------------------------------------------- slow tower
img, d = canvas()
rect(d, 22, 30, 20, 26, "#9a8fc0", "#5a4a7a", 2)
poly(d, [(18, 30), (32, 16), (46, 30)], "#7a6aa8", "#5a4a7a", 2)
for a in [0, 60, 120]:
    rad = math.radians(a)
    line(d, [(32, 12), (32 + 10 * math.cos(rad), 12 + 10 * math.sin(rad))], "#c8ecff", 2)
ell(d, 28, 38, 8, 8, "#c8ecff")
save(img, "tower_slow.png")

# ---------------------------------------------------------------- walker
img, d = canvas()
ell(d, 24, 14, 16, 14, "#d85f62", "#8a3a3a", 2)
rect(d, 24, 26, 16, 18, "#b84a4e", "#8a3a3a", 2)
line(d, [(26, 44), (24, 56)], "#8a3a3a", 3)
line(d, [(38, 44), (40, 56)], "#8a3a3a", 3)
ell(d, 28, 18, 4, 4, "#2a1a1a")
ell(d, 34, 18, 4, 4, "#2a1a1a")
save(img, "walker.png")

# ---------------------------------------------------------------- fast
img, d = canvas()
ell(d, 28, 12, 12, 12, "#f0a35a", "#8a5a2a", 2)
poly(d, [(24, 24), (42, 24), (38, 42), (26, 42)], "#e08a4a", "#8a5a2a", 2)
line(d, [(24, 42), (20, 56)], "#8a5a2a", 3)
line(d, [(38, 42), (44, 56)], "#8a5a2a", 3)
line(d, [(10, 30), (20, 30)], "#ffe69b", 2)
line(d, [(8, 38), (18, 38)], "#ffe69b", 2)
save(img, "fast.png")

# ---------------------------------------------------------------- breaker
img, d = canvas()
ell(d, 24, 12, 16, 14, "#8a5a3a", "#5a3a22", 2)
rect(d, 22, 24, 22, 20, "#6a4a2a", "#4a2a12", 2)
rect(d, 42, 18, 14, 8, "#9a9aa2", "#5a5a62", 2)
line(d, [(48, 26), (48, 44)], "#5a3a22", 3)
line(d, [(24, 44), (20, 56)], "#4a2a12", 3)
line(d, [(40, 44), (44, 56)], "#4a2a12", 3)
save(img, "breaker.png")

# ---------------------------------------------------------------- boss
img, d = canvas()
ell(d, 20, 10, 24, 18, "#5a2a3a", "#2a1a22", 2)
rect(d, 18, 26, 28, 24, "#7a3a4a", "#3a1a22", 2)
poly(d, [(14, 12), (20, 4), (24, 14)], "#d85f62", "#8a3a3a", 1)
poly(d, [(50, 12), (44, 4), (40, 14)], "#d85f62", "#8a3a3a", 1)
line(d, [(20, 50), (16, 60)], "#3a1a22", 4)
line(d, [(44, 50), (48, 60)], "#3a1a22", 4)
ell(d, 24, 18, 6, 6, "#ffe69b")
ell(d, 38, 18, 6, 6, "#ffe69b")
line(d, [(26, 34), (38, 34)], "#ffe69b", 2)
save(img, "boss.png")

# ---------------------------------------------------------------- arrow projectile
img, d = canvas()
line(d, [(12, 32), (52, 32)], "#ffe69b", 3)
poly(d, [(52, 32), (40, 24), (40, 40)], "#ffe69b", "#b08a3a", 1)
line(d, [(12, 32), (20, 26)], "#ffe69b", 2)
line(d, [(12, 32), (20, 38)], "#ffe69b", 2)
save(img, "arrow.png")

print(f"Generated {len(list(OUT.glob('*.png')))} PNGs in {OUT}")
