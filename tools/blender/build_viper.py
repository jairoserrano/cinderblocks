"""Genera public/models/viper.glb: Sisi, la víbora gigante. Cabeza con capucha, sus brasas y un anillo de cuerpo que se repite.
Uso: npm run models -- viper. Va en la misma medida que su cuello: de lado a lado de la capucha, unas 4 unidades."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, 'build_dragon.py')
code = open(SRC, encoding='utf-8').read()
exec(compile(code[:code.index('\nreset()\n')], SRC, 'exec'))
OUT = os.path.join(HERE, '..', '..', 'public', 'models', 'viper.glb')

reset()
MAT = bpy.data.materials.new('pintado')
BOX[:] = [2.40, 2.60, 2.60]
WHITE = (3.5 / 4, 1 - 2.5 / 3)
c = Figure('vibora', .5, 1)
c.group = lambda V: 'vibora_cabeza'
glow = lambda V: 'vibora_brasas'
SKIN, SKIN2, HOOD, PLATE, BONE, TIP, MAW, DARK = '#4d3678', '#33204f', '#6f3cab', '#8d7aa8', '#e0d2b8', '#7a6474', '#571030', '#120a1c'


def hood(p):
    """Capucha abierta: una vela que arropa la nuca, con el borde en picos."""
    x, y, z = np.abs(p[0]), p[1] + .28, p[2]
    r, a = np.hypot(x / 1.95, y / 1.72), np.arctan2(y, x)
    lim = 1 + .055 * np.cos(a * 11) - .10 * np.clip(-np.sin(a), 0, 1)
    curve = -.62 + .66 * np.clip(x / 1.95, 0, 1.2) ** 2
    return smax((r - lim) * 1.2, np.abs(z - curve) - (.17 - .11 * np.clip(r, 0, 1)), .06) * .7


def skull(p):
    """Cabeza de flecha: ancha atrás, ceja de hueso y hocico corto."""
    q = sym(p)
    top = many([ell(p, (0, .66, .22), (.70, .46, .68)), ell(q, (.50, .50, .10), (.36, .27, .52)), path(p, [(0, .64, .60, .42), (0, .56, 1.12, .30), (0, .50, 1.50, .19)], .15)], .20)
    brow = path(q, [(.20, .86, 1.12, .07), (.46, .98, .78, .13), (.74, 1.02, .34, .15), (.92, 1.18, -.10, .05)], .08)
    return smin(top, brow, .12)


def jaw(p):
    q = sym(p)
    j = many([path(p, [(0, .06, .00, .24), (0, -.16, .70, .19), (0, -.36, 1.16, .12)], .10), path(q, [(.44, .30, -.02, .13), (.30, -.06, .52, .12), (.13, -.32, 1.10, .09)], .06), cone(p, (0, -.36, 1.12), (0, -.60, 1.10), .09, .015)], .09)
    return smax(j, -ell(p, (0, .14, .98), (.20, .34, .74)), .05)


hide = lambda p: many([skull(p), jaw(p), path(p, [(0, .40, -.36, .42), (0, -.30, -.56, .48), (0, -.95, -.52, .80)], .2)], .10)
c.add(hood, HOOD, 5200, .045)
c.add(lambda p: smax(hood(p) - .03, ell(p, (0, -.28, .1), (1.52, 1.34, 1.2)), .04), SKIN2, 2200, .045, False)
c.add(hide, SKIN, 12000, .042)
# Garganta a placas
many_max = lambda a, b, d: smax(smax(a, b, .05), d, .05)
step = lambda p: np.abs(((p[1] * 4.6) % 1) - .5)
c.add(lambda p: smax(smax(hide(p) - .035, many_max(np.abs(p[0]) - .34 - np.clip(-p[1] - .3, 0, .6) * .3, -.05 - p[2], p[1] + .16 + p[2] * .42), .03), .055 - step(p) * .42, .025), PLATE, 2200, .036, False)
# Boca y colmillos enormes
c.add(lambda p: many([path(p, [(0, .20, .10, .30), (0, .08, .60, .20), (0, -.10, 1.02, .10)], .1), ell(sym(p), (.26, .22, .26), (.13, .24, .34)), ell(p, (0, .36, 1.00), (.22, .10, .50))], .08), MAW, 1000, .032, False)
FANG = [(.17, .40, 1.40, .085), (.185, .20, 1.44, .070), (.175, -.02, 1.40, .045), (.150, -.22, 1.30, .008)]
c.add(lambda p: many([path(sym(p), FANG, .03)] + [cone(sym(p), (x, .33 - (1.3 - z) * .06, z), (x, .33 - (1.3 - z) * .06 - l, z + .03), .045, .008) for x, z, l in ((.27, 1.10, .16), (.33, .90, .13), (.38, .70, .10))]
                         + [cone(sym(p), (x, y, z), (x, y + l, z + .04), .042, .008) for x, y, z, l in ((.09, -.24, 1.20, .24), (.17, -.14, 1.00, .15), (.21, -.02, .80, .12))], .01), BONE, 2000, .024)
# Lengua partida
c.add(lambda p: many([path(p, [(0, .08, .90, .055), (0, .00, 1.40, .048), (0, .06, 1.78, .040)], .02), path(sym(p), [(0, .06, 1.76, .040), (.10, .10, 1.98, .026), (.17, .02, 2.18, .006)], .02)], .02), '#d2264f', 900, .022, False)
# Cuernos y espinas
c.add(lambda p: many([path(sym(p), [(.60, 1.00, .22, .17), (.84, 1.28, -.10, .13), (1.02, 1.66, -.40, .08), (1.04, 2.06, -.62, .012)], .05), path(sym(p), [(.80, .70, .10, .12), (1.10, .80, -.14, .08), (1.34, 1.02, -.34, .010)], .04),
                               path(sym(p), [(.62, .24, .30, .10), (.88, .10, .14, .065), (1.08, .10, -.08, .010)], .03)], .04), BONE, 2400, .036)
c.add(lambda p: many([cone(p, (0, 1.02 - i * .03, .52 - i * .34), (0, 1.38 + .10 * math.sin(i * 1.2) - i * .02, .26 - i * .40), .12, .010) for i in range(4)] + [cone(sym(p), (.045, .74, 1.36), (.075, .92, 1.24), .055, .010)], .03), TIP, 1200, .034)
# Ojos y marcas de la capucha
EYE_AT, EYE_N, EYE_UP = (.445, .760, .850), (.72, .14, .68), (-.20, 1, .34)
c.add(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.30, .175, .14)), DARK, 500, .024, False)
c.add(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.25, .135, .13), .04), '#ffffff', 500, .020, False, group=glow)
c.add(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.034, .125, .115), .075), DARK, 300, .014, False)


def hood_back(p):
    """Negativo por delante de la vela: las marcas solo se ven de frente."""
    return -.62 + .66 * np.clip(np.abs(p[0]) / 1.95, 0, 1.2) ** 2 - p[2]


def marks(p):
    """Dos ojos falsos y tres filos en la capucha: se encienden con los de verdad."""
    q = sym(p)
    x, y = q[0], q[1] + .28
    u, v = (x - 1.22) * .92 + (y + .02) * .38, -(x - 1.22) * .38 + (y + .02) * .92
    lens = np.maximum(np.hypot(u, v + .30) - .46, np.hypot(u, v - .30) - .46)
    ring = np.maximum(lens, -(lens + .070))
    pupil = np.hypot(u / .55, v) - .075
    cuts = [((.86, -.84), (1.34, -.66)), ((.74, -1.12), (1.14, -.98)), ((1.42, .74), (.98, 1.00)), ((1.18, 1.06), (.78, 1.24))]
    d = np.minimum(ring, pupil)
    for a, b in cuts:
        t = np.clip(((x - a[0]) * (b[0] - a[0]) + (y - a[1]) * (b[1] - a[1])) / ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2), 0, 1)
        d = np.minimum(d, np.hypot(x - a[0] - t * (b[0] - a[0]), y - a[1] - t * (b[1] - a[1])) - .050 * np.sin(np.clip(t * .9 + .1, 0, 1) * math.pi) - .004)
    return smax(smax(d, np.abs(hood(p)) - .045, .01), hood_back(p), .01) * .7


c.add(marks, '#ffffff', 2200, .026, False, group=glow)

# Un anillo de cuerpo: escamas arriba, placas abajo y una espina echada hacia atrás. Se repite decenas de veces: pocos triángulos.
c.group = lambda V: 'vibora_anillo'
ring = lambda p: ell(p, (0, 0, 0), (1.0, .93, 1.0))
c.add(ring, SKIN, 340, .075)
c.add(lambda p: smax(ell(p, (0, .10, -.05), (.80, .96, .98)), .10 - p[1], .05), SKIN2, 200, .07)
c.add(lambda p: smax(ell(p, (0, -.10, .02), (.74, .92, 1.08)), p[1] + .30, .05), PLATE, 180, .07)
c.add(lambda p: many([cone(p, (0, .80, .10), (0, 1.42, -.62), .26, .02), cone(sym(p), (.62, .52, .06), (1.06, .84, -.52), .17, .02)], .02), TIP, 200, .055)
c.done()
export()
