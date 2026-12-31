"""Iconos y rótulo de la tele a partir de dos capturas del juego: python tools/content/icons.py <isla.png> <cara.png>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

app = os.path.join(os.path.dirname(__file__), '..', '..', 'app')
res = os.path.join(app, 'android', 'app', 'src', 'main', 'res')
isla, cara = (Image.open(p).convert('RGB') for p in sys.argv[1:3])

def cover(im, w, h, cx=.5, cy=.5):
    k = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    x, y = round((im.width - w) * cx), round((im.height - h) * cy)
    return im.crop((x, y, x + w, y + h))

banner = cover(isla, 640, 360, .5, .1)
d = ImageDraw.Draw(banner)
font = ImageFont.truetype(os.path.join(app, 'assets', 'fonts', 'Fredoka.ttf'), 118)
try: font.set_variation_by_axes([700, 100])
except OSError: pass
d.text((320, 205), 'Iriblocks', font=font, anchor='mm', fill='white', stroke_width=12, stroke_fill='#4b2fc4')
banner = banner.resize((320, 180), Image.LANCZOS)
banner.save(os.path.join(res, 'drawable-xhdpi', 'banner.png'))

icon = cover(cara, 1024, 1024)
icon.save(os.path.join(app, 'icon', 'icon.png'))
for name, px in dict(mdpi=48, hdpi=72, xhdpi=96, xxhdpi=144, xxxhdpi=192).items():
    im = icon.resize((px * 4, px * 4), Image.LANCZOS)
    mask = Image.new('L', im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, px * 4 - 1, px * 4 - 1), px, fill=255)
    im.putalpha(mask)
    im.resize((px, px), Image.LANCZOS).save(os.path.join(res, f'mipmap-{name}', 'ic_launcher.png'))
ico = os.path.join(app, 'windows', 'runner', 'resources', 'app_icon.ico')
icon.save(ico, sizes=[(s, s) for s in (16, 32, 48, 64, 128, 256)])
print('iconos listos')
