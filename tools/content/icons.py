"""Iconos de todas las plataformas, rótulo de la tele e imágenes de las tiendas: python tools/content/icons.py <icono.png> <rotulo.png>

Las dos capturas salen de app/dev/mundo.dart con LIENZO=1536x1536 (icono-N.png) y LIENZO=2048x1152 (rotulo.png).
La del icono es más ancha de lo que se ve: el centro (dos tercios) es el icono y el resto es el margen que Android recorta a su gusto.
"""
import glob, os, sys
from PIL import Image, ImageDraw, ImageFont

app = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'app')
res = os.path.join(app, 'android', 'app', 'src', 'main', 'res')
store = os.path.join(app, 'tienda')
wide, island = (Image.open(p).convert('RGB') for p in sys.argv[1:3])
NAME = 'Cinderblocks'


def cover(im, w, h, cx=.5, cy=.5):
    k = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    x, y = round((im.width - w) * cx), round((im.height - h) * cy)
    return im.crop((x, y, x + w, y + h))


def save(im, *path):
    p = os.path.join(*path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p)


def rounded(im, px, radius=.22, margin=0.):
    """Icono con esquinas redondas y, si hace falta, aire alrededor."""
    n = px * 4
    m = round(n * margin)
    side = n - 2 * m
    mask = Image.new('L', (side, side), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, side - 1, side - 1), side * radius, fill=255)
    out = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    out.paste(im.resize((side, side), Image.LANCZOS), (m, m), mask)
    return out.resize((px, px), Image.LANCZOS)


def poster(w, h, size, y, cy):
    """La isla con el nombre del juego encima."""
    k = 2
    im = cover(island, w * k, h * k, .5, cy)
    font = ImageFont.truetype(os.path.join(app, 'assets', 'fonts', 'Fredoka.ttf'), round(w * k * size))
    try:
        font.set_variation_by_axes([700, 100])
    except OSError:
        pass
    ImageDraw.Draw(im).text((w * k / 2, h * k * y), NAME, font=font, anchor='mm', fill='white', stroke_width=round(w * k * size * .10), stroke_fill='#4b2fc4')
    return im.resize((w, h), Image.LANCZOS)


edge = wide.width // 6
icon = wide.crop((edge, edge, wide.width - edge, wide.height - edge)).resize((1024, 1024), Image.LANCZOS)
save(icon, app, 'icon', 'icon.png')

# Android: el clásico y el adaptable, que cada aparato recorta en círculo o cuadrado
for name, k in dict(mdpi=1, hdpi=1.5, xhdpi=2, xxhdpi=3, xxxhdpi=4).items():
    save(rounded(icon, round(48 * k), .25), res, f'mipmap-{name}', 'ic_launcher.png')
    save(wide.resize((round(108 * k),) * 2, Image.LANCZOS), res, f'mipmap-{name}', 'ic_launcher_fondo.png')
os.makedirs(os.path.join(res, 'mipmap-anydpi-v26'), exist_ok=True)
with open(os.path.join(res, 'mipmap-anydpi-v26', 'ic_launcher.xml'), 'w', encoding='utf-8', newline='\n') as f:
    f.write('<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@mipmap/ic_launcher_fondo"/>\n    <foreground android:drawable="@android:color/transparent"/>\n</adaptive-icon>\n')
save(poster(320, 180, .145, .30, .5), res, 'drawable-xhdpi', 'banner.png')

# iPhone: cuadrado y sin transparencia, lo exige la tienda. Mac: redondeado y con aire. Cada archivo conserva su tamaño.
for p in glob.glob(os.path.join(app, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset', '*.png')):
    icon.resize(Image.open(p).size, Image.LANCZOS).save(p)
for p in glob.glob(os.path.join(app, 'macos', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset', '*.png')):
    rounded(icon, Image.open(p).width, .225, .10).save(p)

# Web y Windows
for p in glob.glob(os.path.join(app, 'web', 'icons', '*.png')) + [os.path.join(app, 'web', 'favicon.png')]:
    px = Image.open(p).width
    (wide.resize((px, px), Image.LANCZOS) if 'maskable' in p else rounded(icon, px)).save(p)
rounded(icon, 256, .18).save(os.path.join(app, 'windows', 'runner', 'resources', 'app_icon.ico'), sizes=[(s, s) for s in (16, 32, 48, 64, 128, 256)])

# Google Play: icono, gráfico de la ficha y rótulo de tele
save(icon.resize((512, 512), Image.LANCZOS), store, 'icono-512.png')
save(poster(1024, 500, .12, .20, .42), store, 'grafico-1024x500.png')
save(poster(1280, 720, .13, .22, .5), store, 'tele-1280x720.png')
print('iconos listos')
