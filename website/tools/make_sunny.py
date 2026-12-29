"""Smooth sunny artwork for the Goldie website. Usage: make_sunny.py <goldie source> <site art folder>"""
import sys, json, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
SRC, OUT = sys.argv[1:3]
W, H = 2400, 1000
r = np.random.default_rng(11)
Y, X = np.mgrid[0:H, 0:W].astype(np.float32)
def noise(s, seed, sy=None):
    g = np.random.default_rng(seed).random((int(H / (sy or s)) + 3, int(W / s) + 3)).astype(np.float32)
    im = Image.fromarray(g).resize((int(g.shape[1] * s), int(g.shape[0] * (sy or s))), Image.BICUBIC)
    return np.asarray(im)[:H, :W]
def fbm(s, seed): return sum(noise(s / 2 ** i, seed + i) / 2 ** (i + 1) for i in range(5)) * 1.03 - .5
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)
smooth = lambda a, b, v: np.clip((v - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / (b - a), 0, 1))
img = np.zeros((H, W, 3), np.float32) + 255; al = np.zeros((H, W), np.float32)
WX, WY = X + fbm(90, 1) * 60 + fbm(22, 5) * 13, Y + fbm(90, 20) * 60 + fbm(22, 30) * 13
def cloud(cx, base, w, h, n, light, shade, op=1.0):
    q = np.random.default_rng(int(cx)); balls = []
    for _ in range(n):
        t = q.uniform(-1, 1); top = h * (1 - abs(t) ** 1.7) * (0.75 + .25 * math.sin(t * 5 + cx)); y = q.uniform(0, 1) ** .8 * top
        balls.append((cx + t * w / 2, base - y, q.uniform(.55, 1.1) * h * (.27 - .1 * y / h)))
    for bx, by, R in sorted(balls, key=lambda b: b[1]):
        x0, x1, y0, y1 = int(max(0, bx - R - 45)), int(min(W, bx + R + 45)), int(max(0, by - R - 45)), int(min(H, by + R + 45))
        if x1 <= x0 or y1 <= y0: continue
        s = np.s_[y0:y1, x0:x1]; dx, dy = (WX[s] - bx) / R, (WY[s] - by) / R; d = np.sqrt(dx * dx + dy * dy)
        a = (1 - smooth(.72, 1.02, d)) * op
        lit = np.clip(.46 - .24 * dx - .5 * dy + .3 * (base - by) / h + (WX[s] - X[s]) / 260, 0, 1); lit = lit * lit * (3 - 2 * lit)
        c = rgb(shade) + (rgb(light) - rgb(shade)) * lit[..., None]
        img[s] = img[s] * (1 - a[..., None]) + c * a[..., None]; al[s] = np.maximum(al[s], 1 - (1 - al[s]) * (1 - a))
cloud(430, 640, 900, 190, 130, 'eef8ff', 'b9dcfa', .9); cloud(1180, 640, 700, 130, 90, 'eef8ff', 'b9dcfa', .9)
cloud(2010, 640, 900, 480, 230, 'ffffff', '9cc6ef'); cloud(120, 655, 520, 240, 120, 'ffffff', 'b2d6f5'); cloud(1500, 655, 420, 130, 70, 'ffffff', 'b7d9f6')
haze = smooth(430, 650, Y) * .55
img = img * (1 - haze[..., None]) + rgb('dff1ff') * haze[..., None]; al = np.maximum(al, haze)
def ground(top, hi, lo, depth, seed, grain=.16):
    a = smooth(0, 2, Y - top); t = np.clip((Y - top) / depth, 0, 1); n = fbm(260, seed) * .9 + noise(120, seed + 3, 9) * .22 - .11 + fbm(30, seed + 7) * grain
    v = np.clip(1 - t * .8 + n, 0, 1)[..., None]; c = rgb(lo) + (rgb(hi) - rgb(lo)) * v
    global img, al
    img = img * (1 - a[..., None]) + c * a[..., None]; al = np.maximum(al, a)
ground(622 + 22 * np.sin(X / 330 + 1) + 9 * np.sin(X / 120), 'a9d9c0', '7fbfa6', 90, 40)
def trees(xs, base, size, hi, lo, seed):
    q = np.random.default_rng(seed)
    for x in xs:
        b = base(x); S = size * q.uniform(.7, 1.25)
        for _ in range(46):
            bx, by, R = x + q.normal(0, S * .5), b - q.uniform(.1, 1) * S, S * q.uniform(.16, .36)
            x0, x1, y0, y1 = int(max(0, bx - R - 14)), int(min(W, bx + R + 14)), int(by - R - 14), int(by + R + 14)
            if x1 <= x0: continue
            s = np.s_[y0:y1, x0:x1]; dx, dy = (X[s] + (WX[s] - X[s]) * .5 - bx) / R, (Y[s] + (WY[s] - Y[s]) * .5 - by) / R; d = np.hypot(dx, dy)
            a = (1 - smooth(.8, 1.05, d))[..., None]; lit = np.clip(.5 - .25 * dx - .5 * dy, 0, 1)[..., None]
            img[s] = img[s] * (1 - a) + (rgb(lo) + (rgb(hi) - rgb(lo)) * lit) * a; al[s] = np.maximum(al[s], a[..., 0])
h2 = lambda x: 664 + 16 * np.sin(x / 260 + 2.4) + 6 * np.sin(x / 90)
trees(list(range(150, 1050, 62)) + list(range(1750, 2400, 70)), lambda x: h2(x) + 8, 38, '9ed46a', '3f8f55', 3)
ground(h2(X), 'b9e86c', '7cc653', 100, 60)
h3 = lambda x: 728 + 14 * np.sin(x / 380 + .4) + 5 * np.sin(x / 140)
ground(h3(X), 'a4dd55', '4fa53d', 290, 80, .3)
base = Image.fromarray(np.dstack([img, al * 255]).clip(0, 255).astype('uint8'), 'RGBA')

# Goldie's house, in the same light.
S = 3; hs = Image.new('RGBA', (300 * S, 270 * S)); d = ImageDraw.Draw(hs); P = lambda *p: [(x * S, y * S) for x, y in p]
d.polygon(P((40, 110), (200, 110), (200, 250), (40, 250)), '#fff0cf'); d.polygon(P((200, 110), (262, 104), (262, 240), (200, 250)), '#e2c08c')
d.polygon(P((40, 112), (120, 34), (200, 112)), '#fff0cf')
for y in range(134, 250, 24): d.line(P((40, y), (200, y)), '#efd9ac', 2 * S); d.line(P((200, y), (262, y - 7 + (y - 134) * -.02)), '#cfab76', 2 * S)
d.polygon(P((120, 14), (184, 10), (284, 108), (218, 122)), '#c9482f'); d.polygon(P((120, 14), (218, 122), (200, 126), (120, 42)), '#e8643f'); d.polygon(P((120, 14), (22, 122), (40, 126), (120, 42)), '#f58450')
d.pieslice([78 * S, 130 * S, 162 * S, 214 * S], 180, 360, '#54291a'); d.rectangle([78 * S, 171 * S, 162 * S, 250 * S], '#54291a'); d.rounded_rectangle([88 * S, 92 * S, 152 * S, 110 * S], 6 * S, '#8a4a2e')
hs = hs.resize((195, 176), Image.LANCZOS); HX, HY = 1330, 575
sh = Image.new('RGBA', base.size); ImageDraw.Draw(sh).ellipse([HX + 10, HY + 140, HX + 240, HY + 178], (30, 90, 40, 120)); base.alpha_composite(sh.filter(ImageFilter.GaussianBlur(9))); base.alpha_composite(hs, (HX, HY))

# Grass and flowers, back to front.
GREEN = ['5cb043', '74c447', '8ed64e', 'a9e55e', '479a3c', '66b944', 'c3ee74']
def blades(size, count, y0, y1, grow, seed, flowers):
    q = np.random.default_rng(seed); K = 2; L = Image.new('RGBA', (size[0] * K, size[1] * K)); d = ImageDraw.Draw(L)
    things = sorted([(y0 + (y1 - y0) * q.random() ** .8, 0) for _ in range(count)] + [(y0 + (y1 - y0) * (.06 + .94 * q.random()), 1) for _ in range(flowers)])
    for y, flower in things:
        x, t = q.uniform(0, size[0]), (y - y0) / (y1 - y0); ln = grow[0] + (grow[1] - grow[0]) * t
        if not flower:
            lean = q.normal(.12, .3) * ln; hgt = ln * q.uniform(.6, 1.2); w = max(1.0, ln * .085)
            c = '#' + GREEN[q.integers(0, 7)]
            d.polygon([((x - w) * K, y * K), ((x + w) * K, y * K), ((x + lean * .4 + w * .6) * K, (y - hgt * .6) * K), ((x + lean) * K, (y - hgt) * K), ((x + lean * .4 - w * .6) * K, (y - hgt * .6) * K)], c)
        else:
            R = 1.6 + 6.5 * t * (grow[1] / 34); cy = y - ln * .9; pet, mid = [('#ffffff', '#ffd23f'), ('#ffffff', '#ffd23f'), ('#ffdf57', '#f5a623'), ('#ffb3d1', '#ffe58a'), ('#ff8f6b', '#ffe58a')][q.integers(0, 5)]
            d.line([(x * K, y * K), (x * K, cy * K)], '#479a3c', max(1, int(R * .35 * K)))
            for a in range(6):
                px, py = x + math.cos(a * 1.047) * R * .75, cy + math.sin(a * 1.047) * R * .62; d.ellipse([(px - R * .5) * K, (py - R * .45) * K, (px + R * .5) * K, (py + R * .45) * K], pet)
            d.ellipse([(x - R * .4) * K, (cy - R * .36) * K, (x + R * .4) * K, (cy + R * .36) * K], mid)
    return L.resize(size, Image.LANCZOS)
g = np.asarray(blades((W, H), 30000, 742, 1010, (5, 24), 5, 330), float).copy(); g[..., 3] *= .8
base.alpha_composite(Image.fromarray(g.astype('uint8'), 'RGBA')); base.save(f'{OUT}/meadow.webp', quality=82, alpha_quality=80, method=6)
blades((W, 90), 2600, 62, 96, (30, 46), 9, 46).save(f'{OUT}/grass.webp', quality=80, alpha_quality=80, method=6)

# Goldie, straight from the app's pictures.
COUNT, STEP, w = dict(walk=39, sit=89, start=6, turn=8, lie=89), dict(walk=1, sit=3, start=1, turn=1, lie=4), 540
hgt = round(525 * w / 840); frames, data = [], {}
def load(p, i, w, hgt):
    a = np.asarray(Image.open(f'{SRC}/Resources/dog/{p}-{i:02d}.png').convert('RGBA'), float); k = a[..., 3:] / 255
    q = np.asarray(Image.fromarray(np.dstack([a[..., :3] * k, a[..., 3:]]).round().astype('uint8'), 'RGBA').resize((w, hgt), Image.LANCZOS), float)
    c = np.clip(q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0, 255)
    if p == 'turn': # Two faint green edges are left over in these pictures.
        m = c[..., 1] > c[..., 0]; c[..., 1][m] = c[..., 0][m] * .8; c[..., 2][m] = np.minimum(c[..., 2][m], c[..., 0][m] * .6)
    return Image.fromarray(np.dstack([c, q[..., 3]]).astype('uint8'), 'RGBA')
for p, n in COUNT.items():
    for i in range(0, n, STEP[p]):
        im = load(p, i, w, hgt); b = im.getchannel('A').point(lambda v: 255 * (v > 8)).getbbox(); frames.append((p, im.crop(b), b))
x = y = row = 0; at = {}
for p, im, b in sorted(frames, key=lambda f: -f[1].height):
    if x + im.width > w * 8: x, y, row = 0, y + row + 2, 0
    at[id(im)] = (x, y); row = max(row, im.height); x += im.width + 2
S = Image.new('RGBA', (w * 8, y + row))
for p, im, b in frames: S.paste(im, at[id(im)]); data.setdefault(p, []).append([*at[id(im)], im.width, im.height, b[0], b[1]])
S.save(f'{OUT}/goldie.webp', quality=72, alpha_quality=70, method=6); print('dog', S.size)
load('sit', 75, w, hgt).save(f'{OUT}/first.webp', quality=80, method=6)
big = load('sit', 75, 840, 525); big.crop(big.getchannel('A').getbbox()).save(f'{OUT}/sitting.webp', quality=84, method=6)
open(f'{OUT}/frames.js', 'w').write('const FRAMES = ' + json.dumps(dict(w=w, h=hgt, step=STEP, at=data), separators=(',', ':')) + ';\n')
