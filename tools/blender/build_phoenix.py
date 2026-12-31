"""Genera public/models/phoenix.glb: Alba, el fénix. Cuerpo, dos alas y sus brasas por separado. Uso: npm run models -- phoenix
Rapaz de carbón y fuego: pico de gancho, ceño, garras largas y plumas como cuchillas. Las brasas (ojos, grietas y filos) van en blanco."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, 'build_dragon.py')
code = open(SRC, encoding='utf-8').read()
exec(compile(code[:code.index('\nreset()\n')], SRC, 'exec'))
OUT = os.path.join(HERE, '..', '..', 'public', 'models', 'phoenix.glb')

reset()
MAT = bpy.data.materials.new('pintado')
BOX[:] = [2.20, 1.55, 2.25]
WHITE = (3.5 / 4, 1 - 2.5 / 3)
c = Figure('fenix', .5, 1)
c.group = lambda V: 'fenix'
wing = lambda V: 'alas'
glow = lambda V: 'fenix_brasas'
COAL, WINE, BLOOD, FLAME, GOLD, BEAK, BEAK2, DARK = '#56303f', '#8c1a33', '#d32433', '#ff6a1a', '#ffc23a', '#4a3b40', '#2b2228', '#150a12'
NECK = [(0, .10, .22, .195), (0, .30, .36, .150), (0, .50, .40, .128), (0, .66, .44, .125)]


def skull(p):
    """Cabeza de águila: baja y alargada, con una ceja que baja hasta el pico."""
    q = sym(p)
    top = many([ell(p, (0, .755, .48), (.148, .132, .185)), ell(p, (0, .735, .61), (.098, .090, .120))], .05)
    return smin(top, path(q, [(.040, .800, .700, .022), (.100, .835, .590, .036), (.155, .855, .440, .036), (.190, .895, .300, .010)], .02), .03)


def trunk(p):
    return many([ell(p, (0, -.03, .02), (.235, .245, .350)), ell(p, (0, .03, .20), (.215, .225, .220)), path(p, NECK, .06), cone(p, (0, -.02, -.22), (0, .02, -.52), .165, .070)], .09)


def talons(p):
    """Muslos con pluma y garras abiertas, listas para agarrar."""
    q = sym(p)
    return many([ell(q, (.135, -.200, .03), (.095, .150, .110)), cone(q, (.145, -.270, .04), (.165, -.400, .10), .058, .036)], .04)


hide = lambda p: many([trunk(p), skull(p), talons(p)], .05)
c.add(hide, COAL, 9000, .0145)


def ruff(p, rows, r, k=.02):
    """Collares de plumas afiladas que caen hacia fuera."""
    d = []
    for y, z, rad, l, n, turn in rows:
        for a in np.linspace(-2.3, 2.3, n) + turn:
            s, o = math.sin(a), math.cos(a)
            d.append(cone(p, (s * rad, y, z + o * rad), (s * (rad + l * .62), y - l, z + o * (rad + l * .55)), r, .004))
    return many(d, k)


c.add(lambda p: ruff(p, [(.44, .385, .105, .130, 9, 0), (.30, .330, .130, .150, 9, .2)], .038), BLOOD, 3000, .0125)
c.add(lambda p: ruff(p, [(.16, .240, .175, .165, 11, 0), (.05, .200, .195, .160, 11, .2)], .040), WINE, 3000, .0125)
c.add(lambda p: many([cone(sym(p), (.055 + .045 * i, .560 - .02 * i, .500 - .03 * i), (.075 + .075 * i, .425 - .03 * i, .545 - .05 * i), .026, .004) for i in range(3)], .01), FLAME, 700, .0110)
# Pico de gancho, entreabierto
c.add(lambda p: many([path(p, [(0, .738, .655, .078), (0, .742, .760, .058), (0, .705, .850, .036), (0, .625, .882, .006)], .02)], .01), BEAK, 1000, .0100)
c.add(lambda p: many([path(p, [(0, .675, .640, .052), (0, .640, .745, .034), (0, .628, .805, .006)], .02)], .01), BEAK2, 500, .0095)
c.add(lambda p: ell(p, (0, .690, .700), (.034, .020, .080)), '#8f1226', 200, .008, False)
# Penacho de llamas echadas hacia atrás
CREST = [(0, .875, .47, 0, 1.33, .02, .050), (.055, .870, .43, .11, 1.22, -.04, .044), (.105, .845, .38, .235, 1.08, -.09, .040), (.125, .790, .34, .315, .905, -.08, .036)]


def flame(p, x, y, z, X, Y, Z, r, k=1.):
    """Una lengua de fuego: sube, se dobla hacia atrás y acaba en punta."""
    m1, m2 = (x + (X - x) * .30, y + (Y - y) * .46, z + (Z - z) * .16), (x + (X - x) * .62, y + (Y - y) * .80, z + (Z - z) * .50)
    return path(p, [(x, y, z, r * .8 * k), (*m1, r * k), (*m2, r * .62 * k), (X, Y, Z, .004)], .015)


c.add(lambda p: many([flame(sym(p), *f) for f in CREST] + [flame(p, *CREST[0])], .012), BLOOD, 2200, .0125)
c.add(lambda p: many([flame(sym(p), x * 1.0, y + .02, z + .035, X * .92, Y - .16, Z + .16, r * .62) for x, y, z, X, Y, Z, r in CREST], .01), FLAME, 1200, .0110)


# Cola: siete cuchillas de fuego
def plume(k):
    s, far = k / 3, 1 - abs(k) * .07
    return [(s * .08, .02, -.44), (s * .30, .08 - abs(s) * .03, -.86 * (.5 + far / 2)), (s * .60, -.04 - abs(s) * .06, -1.36 * far), (s * .78, .06 - abs(s) * .08, -2.06 * far)]


def blade(p, k, wide, tall, cut=1.):
    a = plume(k)
    pts = [(*a[0], .050 * wide), (*a[1], .082 * wide), (*[(a[1][i] + a[2][i] * 2) / 3 for i in range(3)], .080 * wide), (*[a[2][i] + (a[3][i] - a[2][i]) * .45 * cut for i in range(3)], .050 * wide), (*[a[2][i] + (a[3][i] - a[2][i]) * cut for i in range(3)], .004)]
    q = (p[0], p[1], p[2])
    base = path(q, pts, .03)
    mid = np.interp(-p[2], [-a[0][2], -a[1][2], -a[2][2], -a[3][2]], [a[0][1], a[1][1], a[2][1], a[3][1]])
    return smax(base, np.abs(p[1] - mid) - tall, .02)


c.add(lambda p: many([blade(p, k, 1.25, .026) for k in range(-3, 4)], .008), BLOOD, 5000, .0155)
c.add(lambda p: many([blade(p, k, .72, .036, .72) for k in range(-3, 4)], .006), FLAME, 2600, .0145)
c.add(lambda p: many([cone(p, (s * .10, .06, -.36), (s * .34, .13, -.86), .066, .006) for s in (-1, -.33, .33, 1)], .02), WINE, 1100, .0135)
# Garras
CLAWS = [(-.060, .125), (0, .150), (.060, .125), (0, -.085)]
c.add(lambda p: many([cone(sym(p), (.165, -.400, .10), (.165 + dx, -.450, .10 + dz), .034, .024) for dx, dz in CLAWS], .012), BEAK, 1000, .0110)
c.add(lambda p: many([path(sym(p), [(.165 + dx, -.445, .10 + dz, .025), (.165 + dx * 1.25, -.470, .10 + dz * 1.45, .018), (.165 + dx * 1.3, -.545, .10 + dz * 1.62, .003)], .008) for dx, dz in CLAWS], .004), DARK, 1100, .0100)

# Alas: brazo de carbón y tres capas de cuchillas, las de fuera con la punta ardiendo
SH, EL, WR = (.17, .12, .06), (.60, .56, -.06), (1.08, .80, -.06)
FAN = [((1.08, .80), (2.06, 1.16)), ((1.07, .78), (2.12, .84)), ((1.04, .76), (2.04, .50)), ((.97, .72), (1.84, .18)), ((.86, .67), (1.56, -.10)), ((.73, .60), (1.24, -.28)), ((.58, .50), (.94, -.38)), ((.42, .36), (.66, -.38)), ((.29, .22), (.42, -.32))]


def zw(x, y):
    return .04 - .14 * np.clip((x - .17) / .5, 0, 1) - .10 * np.clip((x - 1.1) / 1., 0, 1) - .05 * np.clip((.6 - y) / .8, 0, 1)


def feathers(p, t0, t1, r0, r1, thick, lift, tip=.004):
    """Cada pluma es ancha a dos tercios y acaba en punta."""
    q = sym(p)
    d = None
    for i, (a, b) in enumerate(FAN):
        ax, ay = a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0
        bx, by = a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1
        t = np.clip(((q[0] - ax) * (bx - ax) + (q[1] - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
        r = np.where(t < .62, r0 + (r1 - r0) * t / .62, tip + (r1 - tip) * np.sqrt(np.maximum(1 - (t - .62) / .38, 0)))
        flat = np.hypot(q[0] - ax - t * (bx - ax), q[1] - ay - t * (by - ay)) - r
        f = smax(flat, np.abs(q[2] - zw(q[0], q[1]) - lift - (i % 2) * .012) - thick, .010)
        d = f if d is None else np.minimum(d, f)
    return d * .75


c.add(lambda p: feathers(p, 0, 1, .070, .094, .013, 0), BLOOD, 6400, .0150, group=wing)
c.add(lambda p: feathers(p, .70, .985, .050, .046, .018, 0), FLAME, 2200, .0140, group=wing)
c.add(lambda p: feathers(p, 0, .60, .074, .086, .022, .004), WINE, 3400, .0145, group=wing)
c.add(lambda p: feathers(p, 0, .34, .074, .080, .032, .008), COAL, 2400, .0140, group=wing)
z = lambda t: (t[0], t[1], float(zw(t[0], t[1])))
c.add(lambda p: many([cone(sym(p), SH, z(EL), .092, .070), cone(sym(p), z(EL), z(WR), .070, .052), ell(sym(p), z(WR), (.068, .060, .050))], .03), COAL, 1700, .0135, group=wing)
c.add(lambda p: many([cone(sym(p), z(WR), (1.15, .98, .02), .040, .004), cone(sym(p), z(EL), (.55, .74, -.02), .036, .004)], .004), DARK, 300, .0110, False, group=wing)

# Ojos rasgados bajo la ceja
EYE_AT, EYE_N, EYE_UP = (.104, .772, .585), (.80, .10, .55), (-.14, 1, .40)
c.add(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.068, .044, .034)), DARK, 400, .0075, False)
c.add(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.055, .032, .032), .010), '#ffffff', 400, .0060, False, group=glow)
c.add(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.0125, .021, .028), .0185, .006), DARK, 200, .005, False)


def cracks(p):
    q = sym(p)
    lines = [[(.02, .34), (-.05, .27), (-.03, .20), (-.12, .13), (-.09, .05), (-.15, -.03)], [(-.03, .20), (.05, .14), (.03, .06)], [(-.09, .05), (-.02, -.02), (-.05, -.12), (.01, -.20)], [(.66, .46), (.61, .42), (.60, .46), (.53, .41)]]
    d = None
    for l in lines:
        for i, (a, b) in enumerate(zip(l, l[1:])):
            t = np.clip(((q[1] - a[0]) * (b[0] - a[0]) + (q[2] - a[1]) * (b[1] - a[1])) / ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2), 0, 1)
            e = np.hypot(q[1] - a[0] - t * (b[0] - a[0]), q[2] - a[1] - t * (b[1] - a[1])) - (.013 * (1 - .65 * (i + t) / (len(l) - 1)) + .002)
            d = e if d is None else np.minimum(d, e)
    return smax(smax(d, np.abs(trunk(p)) - .008, .003), .07 - q[0], .003) * .8


c.add(cracks, '#ffffff', 1500, .0080, False, group=glow)
c.halves('alas', 'pluma_L', 'pluma_R')
c.done({'pluma_L': SH, 'pluma_R': (-SH[0], *SH[1:])})
export()
