"""Puts every cutout on one shared canvas so poses line up. Usage: make_sprites.py <cutouts> <out>"""
import sys
from PIL import Image

W, H, FEET, OUT = 1120, 700, 684, 0.75
# name: (file, scale, x on canvas of the cutout's left edge)
SHIFT = -50  # original side-view picture x -> canvas x
FRONT = 0.705
POSES = {
    "stand": ("stand", 1, 215 + SHIFT),
    "walk1": ("walk1-v2", 1, 126 + SHIFT),
    "walk2": ("walk2", 1, 130 + SHIFT),
    "sitSide": ("sit-side", 1, 162 + SHIFT),
    "sitFront": ("sit-front", FRONT, 560 - (430 - 227) * FRONT),
    "happy": ("happy", FRONT, 560 - (430 - 227) * FRONT),
    "sleep": ("sleep", 1, 64 + SHIFT),
}
for pose, (name, scale, left) in POSES.items():
    im = Image.open(f"{sys.argv[1]}/{name}.png").convert("RGBa")
    im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
    canvas = Image.new("RGBa", (W, H))
    canvas.paste(im, (round(left), FEET - im.height))
    canvas.resize((round(W * OUT), round(H * OUT)), Image.LANCZOS).convert("RGBA").save(f"{sys.argv[2]}/{pose}.png")
