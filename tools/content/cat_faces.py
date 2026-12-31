"""Dibuja las caras de los gatitos: ojos grandes de anime, hocico y bigotes. Uso: python tools/content/cat_faces.py
Deja app/assets/textures/cats.webp, una hoja de 4 × 3 casillas en el orden de kittens.dart; la última es blanca."""
from PIL import Image, ImageDraw, ImageFilter
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'app', 'assets', 'textures', 'cats.webp')
FACES = {}
K, N = 3, 1000
hx = lambda c, a=255: (*[int(c[i:i + 2], 16) for i in (1, 3, 5)], a)
mix = lambda a, b, t: tuple(int(x + (y - x) * t) for x, y in zip(a, b))


def cat(name, deep, bright, glow, line='#3a1c2c', muzzle='#ffffff', mood='happy', mark=None, blush='#ff8fa3', nose='#ff7f9c'):
    im = Image.new('RGBA', (N * K, N * K), (*hx(muzzle)[:3], 0))
    soft = Image.new('RGBA', im.size, (*hx(blush)[:3], 0))
    d = ImageDraw.Draw(soft)
    E = lambda dr, x, y, a, b, c: dr.ellipse([(x - a) * K, (y - b) * K, (x + a) * K, (y + b) * K], fill=c)
    for s in (-1, 1):
        E(d, 500 + s * 330, 640, 70, 38, hx(blush, 190))
    soft = soft.filter(ImageFilter.GaussianBlur(16 * K))
    d = ImageDraw.Draw(im)
    if muzzle:
        E(d, 455, 690, 95, 70, hx(muzzle)); E(d, 545, 690, 95, 70, hx(muzzle))
    im = Image.alpha_composite(im, soft)
    d = ImageDraw.Draw(im)
    ln = hx(line)
    for s in (-1, 1):
        cx, cy = 500 + s * 215, 500
        if mood == 'wink' and s > 0 or mood == 'closed':
            d.arc([(cx - 95) * K, (cy - 60) * K, (cx + 95) * K, (cy + 90) * K], 200, 340, fill=ln, width=20 * K)
            continue
        E(d, cx, cy, 104, 134, ln)
        E(d, cx, cy + 6, 90, 118, hx('#ffffff'))
        eye = Image.new('RGBA', im.size, (0, 0, 0, 0))
        e = ImageDraw.Draw(eye)
        for y in range(-118, 119):
            t = (y + 118) / 236
            c = mix(hx(deep), hx(bright), min(1, t * 1.6)) if t < .62 else mix(hx(bright), hx(glow), (t - .62) / .38)
            w = 84 * max(0, 1 - (y / 114) ** 2) ** .5
            e.rectangle([(cx - w) * K, (cy + 8 + y) * K, (cx + w) * K, (cy + 9 + y) * K], fill=c)
        im.alpha_composite(eye)
        d = ImageDraw.Draw(im)
        E(d, cx, cy + 2, 34, 66, mix(hx(deep), (12, 6, 20, 255), .7))
        E(d, cx, cy + 82, 44, 24, hx(glow))
        E(d, cx - 32, cy - 48, 34, 42, (255, 255, 255, 255)); E(d, cx + 38, cy + 44, 16, 20, (255, 255, 255, 255))
        d.arc([(cx - 112) * K, (cy - 142) * K, (cx + 112) * K, (cy + 130) * K], 195, 345, fill=ln, width=26 * K)
        for a in (0, 1):
            d.polygon([((cx + s * (92 + 6 * a)) * K, (cy - 70 + 34 * a) * K), ((cx + s * (142 - 4 * a)) * K, (cy - 92 + 44 * a) * K), ((cx + s * (102 + 2 * a)) * K, (cy - 40 + 34 * a) * K)], fill=ln)
        if mood == 'brave':
            d.line([((cx - s * 80) * K, (cy - 160) * K), ((cx + s * 80) * K, (cy - 196) * K)], fill=ln, width=16 * K)
        for i in range(2):
            d.line([((500 + s * 330) * K, (690 + i * 34) * K), ((500 + s * 460) * K, (676 + i * 56) * K)], fill=ln, width=7 * K)
    d.polygon([(474 * K, 634 * K), (526 * K, 634 * K), (500 * K, 660 * K)], fill=hx(nose))
    for s in (-1, 1):
        d.arc([(500 + min(0, s * 52)) * K, 650 * K, (500 + max(0, s * 52)) * K, 706 * K], 0, 180, fill=ln, width=10 * K)
    if mood in ('happy', 'wink'):
        d.pieslice([470 * K, 660 * K, 530 * K, 752 * K], 0, 180, fill=hx('#e8506e'))
    if mark:
        mark(d)
    FACES[name] = im


def moon(d):
    d.ellipse([440 * K, 190 * K, 560 * K, 310 * K], fill=hx('#ffe27a')); d.ellipse([470 * K, 176 * K, 580 * K, 286 * K], fill=hx('#4a4c9c'))


def dots(d):
    for x, y, r in ((500, 235, 24), (440, 275, 13), (560, 275, 13)):
        d.polygon([((x + (r if i % 2 == 0 else r * .42) * __import__('math').cos(i * .7854 - 1.5708)) * K, (y + (r if i % 2 == 0 else r * .42) * __import__('math').sin(i * .7854 - 1.5708)) * K) for i in range(8)], fill=hx('#fff4b0'))


def gem(d):
    d.polygon([(500 * K, 180 * K), (545 * K, 245 * K), (500 * K, 320 * K), (455 * K, 245 * K)], fill=hx('#a86bff')); d.polygon([(500 * K, 180 * K), (545 * K, 245 * K), (500 * K, 250 * K)], fill=hx('#d9b8ff'))


cat('gotin', '#0b4a9c', '#2f9cf0', '#a9f0ff', mood='happy')
cat('brasita', '#8a1f12', '#ff7a1f', '#ffe27a', mood='brave', muzzle='#fff1dc')
cat('copo', '#2b5fae', '#7cc4ff', '#e6fbff', mood='closed', nose='#7fb8ee', blush='#a9c8ff')
cat('trebol', '#1f6b2f', '#4cc04e', '#d9ff9c', mood='wink', muzzle='#f6ffe4')
cat('nimbo', '#4a2f9c', '#8a6cf0', '#ffe27a', mood='brave', muzzle='#f3eeff')
cat('lucero', '#8a5a00', '#ffc531', '#fff4b0', line='#1b1838', muzzle='#6a6cc0', mood='happy', mark=dots, blush='#ff8fc0', nose='#ffb0c8')
cat('cuarzo', '#7a1f8a', '#e05ad0', '#ffc9f4', mood='happy', mark=gem)
cat('iris', '#1f5fc0', '#30c8c0', '#fff0a0', mood='happy')
cat('luna', '#1d3f9c', '#6fa8ff', '#e6f6ff', line='#1b1838', muzzle='#8478c4', mood='happy', blush='#ff8fc0', nose='#ffb0c8')
cat('momo', '#8a3a12', '#f59a2e', '#ffe89a', mood='happy', nose='#ff8f8f')
SIDE = 256
sheet = Image.new('RGBA', (SIDE * 4, SIDE * 3), (255, 255, 255, 0))
for i, name in enumerate(('momo', 'gotin', 'cuarzo', 'brasita', 'trebol', 'nimbo', 'copo', 'lucero', 'luna', 'iris')):
    side = round(SIDE * .96)
    sheet.paste(FACES[name].resize((side, side), Image.LANCZOS), (i % 4 * SIDE + (SIDE - side) // 2, i // 4 * SIDE + (SIDE - side) // 2))
sheet.paste((255, 255, 255, 255), (3 * SIDE, 2 * SIDE, 4 * SIDE, 3 * SIDE))
sheet.save(OUT, quality=92, method=6, exact=True)
print(sheet.size, os.path.getsize(OUT))
