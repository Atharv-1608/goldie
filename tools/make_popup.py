"""Draws the pixel-art pictures of the reminder pop-up: a strip of the welcome window's meadow, by day and by night,
and the glass and bone that stand on its button. Needs numpy and Pillow. Usage: make_popup.py <Resources/look folder>"""
import sys
import numpy as np
from PIL import Image

W, H = 180, 76
Y, X = np.mgrid[0:H, 0:W].astype(float)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - .47
DITHER = np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W]


def colors(text):
    return np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in text.split()], float)


def noise(sx, sy, seed):
    r = np.random.default_rng(seed)
    g = r.random((int(H / sy) + 3, int(W / sx) + 3))
    x, y = X / sx, Y / sy
    i, j = x.astype(int), y.astype(int)
    u, v = x - i, y - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (g[j, i] * (1 - u) + g[j, i + 1] * u) * (1 - v) + (g[j + 1, i] * (1 - u) + g[j + 1, i + 1] * u) * v


def puffs(img, balls, pal, seed, rough=.35):
    """Lit balls joined together: clouds and bushes."""
    best, val = np.full((H, W), -1e9), np.zeros((H, W))
    n = noise(3, 2.4, seed) - .5
    for cx, cy, r in balls:
        dx, dy = (X - cx) / r, (Y - cy) / r
        q = dx * dx + dy * dy + n * rough
        depth = np.sqrt(np.clip(1 - q, 0, 1))
        z = depth * r + cy * .35
        s = (q < 1) & (z > best)
        best[s] = z[s]
        val[s] = (.5 - .5 * (dx * .45 + dy * .8) + .12 * depth)[s]
    m, p = best > -1e8, len(pal)
    k = np.clip(((val + n * rough * .9) * p + DITHER * .5).astype(int), 0, p - 1)
    img[m] = pal[k][m]


def hill(img, top, pal, seed, scale, shade=0):
    n = noise(*scale, seed) * .6 + noise(3, 1.5, seed + 9) * .4
    m = Y >= top
    k = np.clip(((n * 1.05 - .05 - np.clip((Y - top) / 26, 0, 1) * shade) * len(pal) + DITHER * .6).astype(int), 0, len(pal) - 1)
    img[m] = pal[k][m]
    img[m & (Y < top + 1.2)] = pal[-1]


def scene(night):
    def pick(day, dark):
        return colors(dark if night else day)
    r = np.random.default_rng(5)
    sky = pick('2F72D6 3A82E0 4793EA 5BA6F2 7ABBF7', '141B46 1C2558 28306B 3B3B7C 594A8B')
    img = sky[np.clip((Y / 62 * 5 + DITHER * .28).astype(int), 0, 4)]
    if night:
        for _ in range(34):
            x, y = r.integers(0, W), r.integers(2, 44)
            if x > 104 or y < 5:
                img[y, x] = [235, 232, 255]
        img[(X - 164) ** 2 + (Y - 13) ** 2 < 40] = [255, 240, 200]
        img[(X - 162) ** 2 + (Y - 11) ** 2 < 24] = [255, 249, 226]
    far = pick('86C2F5 97CDF8 A9D8FA BCE3FC', '3A3C78 454585 525093 6460A2')
    near = pick('8FC4EA ABD6F2 C6E7F8 E0F4FC F8FDFF', '4B4886 625A9A 7D6FAD 9C88BE C2A6CC')
    puffs(img, [(30, 52, 9), (46, 48, 10), (62, 53, 9), (170, 40, 12)], far, 11)
    puffs(img, [(112, 50, 9), (122, 42, 10), (133, 33, 10), (144, 26, 9), (152, 34, 10), (162, 44, 10), (140, 44, 14),
                (174, 50, 9), (127, 34, 6), (138, 22, 5)], near, 12)
    puffs(img, [(2, 50, 8), (12, 48, 7), (21, 52, 6)], near, 13)
    hill(img, 53 + 2 * np.sin(X / 25 + 1), pick('5E9FA0 6BAEA2 7ABDA4', '2A3563 303E6B 384873'), 1, (9, 3))
    puffs(img, [(x, 55 + 1.5 * np.sin(x), 4 + 1.6 * np.sin(x * 7)) for x in range(0, 78, 6)],
          pick('2F6B52 3D8257 54995A 74B25F', '16264B 1C3154 24405C 31545F'), 3, .5)
    hill(img, 56 + 2 * np.sin(X / 34 + 2.4), pick('58A04D 6DB551 86C757 A0D662', '1F4153 27505A 316060 3F7366'), 4, (14, 3))

    # Goldie's house.
    c = pick('C9482F E5603A F58450 7A3B26 FFE9C4 E8C894 4A2417', '6B3050 84405A A05A66 43233F A98CA0 8A6F90 25162F')
    ox, oy = 68, 29

    def box(x0, y0, x1, y1, color):
        img[oy + y0:oy + y1, ox + x0:ox + x1] = color
    box(3, 12, 25, 31, c[4])
    box(20, 12, 25, 31, c[5])
    for j in range(16, 31, 5):
        box(3, j, 25, j + 1, c[5])
    for i in range(14):
        box(13 - i, i, 15 + i, i + 1, c[1])
        box(13 - i, i, 16 - i, i + 1, c[2])
        box(13 + i, i, 15 + i, i + 1, c[0])
        if i > 4:
            box(18 - i, i, 10 + i, i + 1, c[4])
    dx, dy = X - ox - 12.5, Y - oy - 20
    img[(dx ** 2 + dy ** 2 < 30) | ((abs(dx) < 5.4) & (dy > -1) & (Y < oy + 31))] = c[6]
    box(10, 11, 17, 13, c[3])

    hill(img, 61 + 1.5 * np.sin(X / 30 + .4), pick('2F7B49 3E8F49 55A54A 74BC4E 97D158', '14304A 193B50 214A56 2C5B5B 3B6F60'),
         7, (17, 4), .5)
    tufts = pick('B5E265 256B45 97D158', '4E8468 10283F 3B6F60')
    for _ in range(46):
        x, y = r.integers(2, W - 3), r.integers(64, H - 2)
        img[y, x] = img[y - 1, x] = img[y, x + 1] = tufts[r.integers(0, 3)]
    petals = pick('FFFFFF FFD23F FF7A59 F7A8D8', 'C9C3EA E0B45E B8607A A97BB8')
    for x, y, f in ((8, 67, 0), (20, 71, 2), (31, 66, 3), (43, 72, 0), (57, 67, 2), (104, 70, 0), (111, 65, 3), (175, 66, 0), (67, 73, 1)):
        for a, b in ((0, -1), (0, 1), (1, 0), (-1, 0)):
            img[y + b, x + a] = petals[f]
        img[y, x] = petals[2 if f == 1 else 1]
    # His ball.
    bx, by = 96, 67
    ball = (X - bx) ** 2 + (Y - by) ** 2 < 14
    img[ball] = pick('C8E23A', '8FA05A')[0]
    img[ball & ((X - bx + 1) ** 2 + (Y - by + 1) ** 2 < 5)] = pick('E4F56B', 'AABB6E')[0]
    img[ball & (abs(np.hypot(X - bx - 4, Y - by - 1) - 3) < .5)] = pick('FFFFFF', 'D5D0E0')[0]
    return Image.fromarray(img.astype('uint8'))


GLASS = """
oooooooo
o......o
owwwwwwo
obbbbhbo
obbbbhbo
obbbbhbo
obbbbbbo
.obbbbo.
.oooooo."""
BONE = """
.cc......cc.
cccc....cccc
cccccccccccc
.cccccccccc.
cssssssssssc
cccs....cccs
.cs......cs."""
INKS = {'o': 'DFF1FB', 'w': 'E9F8FF', 'b': '6FBDEC', 'h': 'C4E8FB', 'c': 'FFF3D9', 's': 'DCC497'}


def sprite(text):
    """With a dark edge, so it also shows in front of a white cloud."""
    rows = text.strip().split('\n')
    im = Image.new('RGBA', (len(rows[0]) + 2, len(rows) + 2))
    cells = {(x + 1, y + 1): c for y, row in enumerate(rows) for x, c in enumerate(row) if c in INKS}
    for x, y in cells:
        for a, b in ((0, -1), (0, 1), (1, 0), (-1, 0)):
            im.putpixel((x + a, y + b), (29, 52, 97, 255))
    for spot, c in cells.items():
        im.putpixel(spot, tuple(int(v) for v in colors(INKS[c])[0]) + (255,))
    return im


out = sys.argv[1]
for night, name in ((False, 'day'), (True, 'night')):
    scene(night).save(f'{out}/popup-{name}.png', optimize=True)
sprite(GLASS).save(f'{out}/popup-glass.png')
sprite(BONE).save(f'{out}/popup-bone.png')
