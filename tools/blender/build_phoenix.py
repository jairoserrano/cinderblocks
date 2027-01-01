"""Genera public/models/phoenix.glb: Alba, el fénix. Cuerpo, dos alas, la cola y sus brasas por separado. Uso: npm run models -- phoenix
Ave de leyenda: cuello de cisne, cabeza de águila, plumas una a una que pasan de granate a oro y una cola larguísima de ojos de
fuego. Las plumas son hojas de cuatro caras a lo largo de una curva; el color cambia por vértice. Las brasas van en blanco."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, 'build_dragon.py')
code = open(SRC, encoding='utf-8').read()
exec(compile(code[:code.index('\nreset()\n')], SRC, 'exec'))
OUT = os.path.join(HERE, '..', '..', 'public', 'models', 'phoenix.glb')

reset()
MAT = bpy.data.materials.new('pintado')
BOX[:] = [1.0, 1.55, 1.3]
WHITE = (3.5 / 4, 1 - 2.5 / 3)
c = Figure('fenix', 1, 1)
c.group = lambda V: 'fenix'
NIGHT, WINE, BLOOD, SCARLET, FLAME, GOLD, PALE = '#2a0c1c', '#5c0f26', '#9c1530', '#d8262c', '#ff6a1a', '#ffb52e', '#ffe9a3'
rng = np.random.default_rng(7)
UP = np.array((0, 1., 0))


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def ramp(t, *stops):
    """Color entre paradas (posición, color) para cada t."""
    at = [s[0] for s in stops]
    rgb = np.array([srgb(s[1]) for s in stops])
    return np.stack([np.interp(t, at, rgb[:, i]) for i in range(3)], -1)


def curve(P, t):
    """Bézier de tres o cuatro puntos: posición y dirección."""
    P = np.array(P, float)
    if len(P) == 3:
        return (1 - t) ** 2 * P[0] + 2 * t * (1 - t) * P[1] + t * t * P[2], 2 * (1 - t) * (P[1] - P[0]) + 2 * t * (P[2] - P[1])
    s = 1 - t
    return s ** 3 * P[0] + 3 * s * s * t * P[1] + 3 * s * t * t * P[2] + t ** 3 * P[3], 3 * s * s * (P[1] - P[0]) + 6 * s * t * (P[2] - P[1]) + 3 * t * t * (P[3] - P[2])


LEAF = ([0, .12, .35, .62, .84, 1], [.35, .72, 1, .92, .52, 0])      # pluma ancha con punta
BLADE = ([0, .10, .30, .60, .85, 1], [.45, .80, 1, .88, .50, 0])     # remera
THREAD = ([0, .10, .55, .70, .84, .94, 1], [.5, .42, .30, .45, 1, .55, 0])   # hilo que acaba en gota


def feather(group, P, up, wide, mid, edge, n=6, thick=.010, shape=LEAF, lead=1., droop=0., flip=False):
    """Hoja de cuatro caras: lomo, dos filos y envés. [mid] y [edge] dan el color del centro y del filo; [lead] estrecha un filo."""
    ts = np.linspace(0, 1, n + 1)
    V, N, C, F = [], [], [], []
    cm, ce = mid(ts), edge(ts)
    for i, t in enumerate(ts):
        p, d = curve(P, t)
        d = unit(d)
        side = unit(np.cross(d, up))
        nn = np.cross(side, d)
        w = wide * np.interp(t, *shape)
        h = thick * (1 - t) ** .5
        if i == n:
            V.append(p); N.append(d); C.append(ce[i])
            continue
        for q, m, col in ((p + nn * h, nn, cm[i]), (p + side * w * lead - nn * droop * w, side * .75 + nn * .5, ce[i]),
                          (p - nn * h, -nn, cm[i] * .8), (p - side * w - nn * droop * w, nn * .5 - side * .75, ce[i])):
            V.append(q); N.append(unit(m)); C.append(col)
    for i in range(n - 1):
        a, b = i * 4, i * 4 + 4
        F += [(a + k, b + k, b + (k + 1) % 4, a + (k + 1) % 4) for k in range(4)]
    a, e = (n - 1) * 4, n * 4
    F += [(a + k, e, a + (k + 1) % 4) for k in range(4)]
    put(group, V, N, C, F, flip)


def put(group, V, N, C, F, flip=False):
    V, N, C = np.array(V, float), np.array(N, float), np.array(C, float)
    # El sentido de las caras sale de sus normales
    q = F[0]
    out = np.cross(V[q[1]] - V[q[0]], V[q[2]] - V[q[0]]) @ N[list(q)].sum(0) > 0
    F = F if out else [tuple(reversed(f)) for f in F]
    c.put(group, V, F, N, C)
    if flip:
        k = np.array((-1, 1, 1.))
        c.put(flip, V * k, [tuple(reversed(f)) for f in F], N * k, C)


def skin(f, col, tris, h, group='fenix'):
    """Superficie suave con el color según dónde cae cada vértice."""
    V, F, N, _, _ = solid(f, 'x', tris, h)
    c.put(group, V, F, N, col(V) if callable(col) else srgb(col))


def orb(group, o, r, m, col, n=8, k=4):
    """Óvalo suelto de radios [r] orientado por las columnas de [m]."""
    V, N, F = [], [], []
    for j in range(k + 1):
        for i in range(n):
            a, b = 2 * math.pi * i / n, math.pi * j / k
            d = np.array((math.sin(b) * math.cos(a), math.cos(b), math.sin(b) * math.sin(a)))
            V.append(o + m @ (d * r)); N.append(unit(m @ (d / np.array(r))))
    for j in range(k):
        for i in range(n):
            a, b = j * n + i, j * n + (i + 1) % n
            F += [q for q in ((a, b, b + n), (a, b + n, a + n)) if not (j == 0 and q == (a, b, b + n)) and not (j == k - 1 and q == (a, b + n, a + n))]
    V, N = np.array(V), np.array(N)
    q = F[0]
    if np.cross(V[q[1]] - V[q[0]], V[q[2]] - V[q[0]]) @ N[list(q)].sum(0) < 0:
        F = [tuple(reversed(f)) for f in F]
    c.put(group, V, F, N, srgb(col))


flat = lambda *stops: (lambda t: ramp(t, *stops))

# ---- Cuerpo ----
NECK = [(0, .06, .18, .176), (0, .21, .345, .134), (0, .37, .405, .098), (0, .53, .350, .076), (0, .68, .275, .068), (0, .800, .330, .076)]


def skull(p):
    """Cabeza de águila: frente plana, ceja que se echa sobre el ojo y mejilla que se afila hacia el pico."""
    q = sym(p)
    top = many([ell(p, (0, .850, .400), (.098, .090, .135)), ell(p, (0, .836, .520), (.058, .058, .110))], .05)
    brow = path(q, [(.018, .886, .600, .012), (.058, .906, .520, .026), (.100, .926, .410, .026), (.136, .985, .290, .004)], .014)
    return smin(top, brow, .016)


def trunk(p):
    return many([ell(p, (0, -.02, .02), (.172, .185, .320)), ell(p, (0, .04, .17), (.160, .185, .185)), path(p, NECK, .05), cone(p, (0, -.01, -.20), (0, .055, -.46), .125, .050)], .08)


def legs(p):
    q = sym(p)
    return many([ell(q, (.100, -.185, .02), (.072, .150, .092)), cone(q, (.108, -.300, .03), (.118, -.430, .075), .030, .021)], .03)


hide = lambda p: many([trunk(p), skull(p), legs(p)], .035)
skin(hide, lambda V: ramp(V[:, 1] + V[:, 2] * .25, (-.42, '#c98a2e'), (-.30, '#8a4a24'), (-.22, WINE), (.0, BLOOD), (.45, WINE), (.80, WINE), (1.02, BLOOD)), 3400, .020)
# Pico: nace del ancho de la cara y baja en gancho
gold_beak = lambda V: ramp(V[:, 2], (.57, '#d9962c'), (.63, '#8a5426'), (.70, '#3a2020'), (.78, '#140b10'))
skin(lambda p: path(p, [(0, .832, .575, .044), (0, .838, .650, .037), (0, .822, .725, .025), (0, .768, .770, .012), (0, .722, .768, .002)], .025), gold_beak, 460, .0110)
skin(lambda p: path(p, [(0, .792, .545, .030), (0, .776, .640, .019), (0, .770, .700, .003)], .015), gold_beak, 240, .0105)
# Garras
TOES = [(-.045, .115), (0, .140), (.045, .115), (0, -.085)]
skin(lambda p: many([path(sym(p), [(.118, -.430, .075, .023), (.118 + dx, -.462, .075 + dz * .75, .019), (.118 + dx * 1.25, -.470, .075 + dz, .017)], .012) for dx, dz in TOES], .012), '#d99a2b', 700, .0125)
skin(lambda p: many([path(sym(p), [(.118 + dx * 1.25, -.462, .075 + dz, .015), (.118 + dx * 1.45, -.470, .075 + dz * 1.35, .010), (.118 + dx * 1.5, -.525, .075 + dz * 1.5, .002)], .006) for dx, dz in TOES], .004), '#1d1014', 420, .0115)


# ---- Plumaje de cuello, pecho y vientre: hileras de plumas pequeñas pegadas a la piel ----
def on_skin(o, d, far=.45):
    """Desde dentro, avanza por [d] hasta salir de la piel."""
    t = 0.
    for _ in range(40):
        e = float(trunk(tuple(np.array([x]) for x in o + d * t))[0])
        t -= e * .9
        if abs(e) < .0008 or t > far:
            break
    return o + d * t


AXIS = [np.array(q[:3]) for q in reversed(NECK)] + [np.array((0, -.02, .06)), np.array((0, -.01, -.14))]
LEN = np.cumsum([0] + [np.linalg.norm(b - a) for a, b in zip(AXIS, AXIS[1:])])
ROWS = 24
for j in range(ROWS):
    s = (j + .6) / ROWS * LEN[-1]
    i = min(int(np.searchsorted(LEN, s, 'right') - 1), len(AXIS) - 2)
    o = AXIS[i] + (AXIS[i + 1] - AXIS[i]) * (s - LEN[i]) / (LEN[i + 1] - LEN[i])
    prev, nxt = AXIS[max(i - 1, 0)], AXIS[min(i + 2, len(AXIS) - 1)]
    along = unit(unit(AXIS[i + 1] - AXIS[i]) * 2 + unit(nxt - AXIS[i]) + unit(AXIS[i + 1] - prev))
    k = j / (ROWS - 1)
    x, y = np.array((1., 0, 0)), unit(np.cross(along, (1., 0, 0)))
    y = y if y[2] > 0 or abs(y[2]) < .2 and y[1] < 0 else -y          # hacia delante o hacia abajo
    count = int(9 + 8 * min(1, k * 1.5))
    for m in range(count):
        a = 2 * math.pi * (m + .5 * (j % 2)) / count
        d = x * math.sin(a) + y * math.cos(a)
        base = on_skin(o, d)
        belly = max(0, math.cos(a))
        size = .070 + .060 * min(1, k * 1.6)
        n = unit(d - along * (d @ along))
        P = [base - n * .006, base + along * size * .75 + n * .020, base + along * size * 1.65 + n * (.014 + .016 * belly)]
        if belly > .35 and .42 < k < .92:
            mid, rim = (WINE, SCARLET, GOLD), (SCARLET, FLAME, PALE)
        elif belly > -.2:
            mid, rim = (NIGHT, WINE, SCARLET), (BLOOD, SCARLET, GOLD)
        else:
            mid, rim = (NIGHT, WINE, BLOOD), (WINE, BLOOD, FLAME)
        feather('fenix', P, n, size * .34, flat((0, mid[0]), (.6, mid[1]), (1, mid[2])), flat((0, rim[0]), (.6, rim[1]), (1, rim[2])), n=3, thick=.008)
# Calzas de plumas largas en los muslos
for s in (1, -1):
    for a in np.linspace(0, 2 * math.pi, 9, endpoint=False):
        d = np.array((math.sin(a), 0, math.cos(a)))
        b = np.array((s * .102, -.20, .02)) + d * (.060, 0, .078)
        feather('fenix', [b, b + (0, -.08, 0) + d * .022, b + (0, -.185, -.03) + d * .012], d, .034, flat((0, WINE), (1, SCARLET)), flat((0, BLOOD), (1, FLAME)), n=3, thick=.007)

# Crin de fuego: cae por la nuca pegada al cuello y se abre en los hombros
for i in range(12):
    t = i / 11
    p0, d0 = curve([(0, .900, .300), (0, .70, .15), (0, .46, .30), (0, .20, .06)], t)
    d0 = unit(d0)
    for s in (-1, 0, 1):
        l = .25 + .10 * math.sin(math.pi * t)
        out = unit((s * .75, .35, -1))
        P = [p0 + (s * .034, 0, 0), p0 + (s * .05, 0, 0) + d0 * l * .45 + out * .075, p0 + (s * .085, 0, 0) + d0 * l * .80 + out * (.15 + .05 * (i % 2)) + (0, .045, 0)]
        feather('fenix', P, unit(out + UP * .3), .034, flat((0, WINE), (.5, BLOOD), (1, FLAME)), flat((0, BLOOD), (.55, FLAME), (1, GOLD)), n=5, thick=.010)

# Corona: llamas que nacen de la frente y se echan hacia atrás, la del centro la más larga
CREST = [(0, .30, .56, .058), (.022, .235, .54, .052), (.044, .165, .49, .046), (.064, .095, .42, .040), (.078, .030, .34, .034)]
for x, tall, back, wide in CREST:
    for s in ((1, -1) if x else (1,)):
        b = np.array((s * x, .925 - x * .45, .455 - x * 1.0))
        P = [b, b + (s * x * .5, tall * .95, -back * .12), b + (s * x * 1.6, tall * 1.05, -back * .62), b + (s * x * 2.6, tall * .92 + .10, -back)]
        up = unit((s * (.25 + x * 9), 1, .25))
        feather('fenix', P, up, wide, flat((0, WINE), (.35, BLOOD), (.7, SCARLET), (1, GOLD)), flat((0, SCARLET), (.45, FLAME), (1, PALE)), n=8, thick=.013, shape=([0, .15, .4, .7, 1], [.45, .8, 1, .62, 0]))
        Q = [b + (0, .012, .004), b + (s * x * .5, tall * .60, -back * .10), b + (s * x * 1.3, tall * .80, -back * .46)]
        feather('fenix_brasas', Q, up, wide * .22, lambda t: np.ones((len(t), 3)), lambda t: np.ones((len(t), 3)), n=4, thick=.019)

# ---- Cola: hilos larguísimos con barbas y un ojo de fuego en la punta, y plumas cortas que tapan el arranque ----
ROOT = (0, .055, -.36)   # la cola gira aquí
TAIL = [(0, 3.05, .12), (.17, 2.88, .08), (-.17, 2.88, .08), (.38, 2.58, .02), (-.38, 2.58, .02), (.64, 2.18, -.03), (-.64, 2.18, -.03)]
VANE = ([0, .10, .35, .62, .78, .90, 1], [.40, .55, .62, .78, 1.0, .72, .10])
for x, far, lift in TAIL:
    s = 1 if x >= 0 else -1
    b = np.array((x * .12, .055, -.36))
    P = [b, (x * .55, .40 + lift, -.36 - (far - .36) * .34), (x * 1.10, -.40 + lift, -.36 - (far - .36) * .70), (x * 1.55, .06 + lift, -far)]
    feather('estela', P, UP, .098, flat((0, NIGHT), (.35, WINE), (.65, BLOOD), (.85, SCARLET), (1, FLAME)), flat((0, WINE), (.35, SCARLET), (.65, FLAME), (1, GOLD)), n=18, thick=.016, shape=VANE)
    # Barbas sueltas que salen del filo, como lenguas pequeñas
    for i in range(11):
        t = .16 + .70 * i / 10
        p, d = curve(P, t)
        d = unit(d)
        side = unit(np.cross(d, UP))
        w = .098 * np.interp(t, *VANE)
        l = .20 + .07 * math.sin(math.pi * t)
        for k in (1, -1):
            e = side * k
            Q = [p + e * w * .45, p + e * w * 1.15 + d * l * .55, p + e * (w * 1.25 + .035) + d * l * 1.15 + UP * .02]
            feather('estela', Q, UP, .024, flat((0, BLOOD), (1, FLAME)), flat((0, SCARLET), (.5, FLAME), (1, PALE)), n=3, thick=.007)
    # El ojo de fuego, dentro de la pluma
    q, d = curve(P, .80)
    d = unit(d)
    side = unit(np.cross(d, UP))
    m = np.stack([side, d, np.cross(side, d)], -1)
    orb('estela', q, (.070, .118, .024), m, GOLD, 10)
    orb('estela', q + d * .012, (.054, .092, .029), m, NIGHT, 10)
    orb('estela_brasas', q + d * .022, (.032, .058, .034), m, '#ffffff', 8)
    # Punta: la pluma se parte en tres llamas que se rizan hacia arriba
    q, d = curve(P, .955)
    d = unit(d)
    side = unit(np.cross(d, UP))
    for a, l, w in ((0, .46, .050), (.34, .34, .042), (-.34, .34, .042)):
        e = d * math.cos(a) + side * math.sin(a)
        Q = [q - d * .03, q + e * l * .45 - UP * .05, q + e * l * .90 - UP * .03, q + e * l * 1.25 + UP * .10]
        feather('estela', Q, UP, w, flat((0, SCARLET), (.5, FLAME), (1, PALE)), flat((0, FLAME), (.5, GOLD), (1, PALE)), n=6, thick=.013)
for i, a in enumerate(np.linspace(-1, 1, 9)):
    l = .78 - .22 * abs(a)
    b = np.array((a * .07, .075 - abs(a) * .03, -.34))
    e = unit((a * .75, 0, -1))
    feather('fenix', [b, b + e * l * .5 + (0, .13, 0), b + e * l + (0, -.05, 0)], UP, .062, flat((0, WINE), (.6, BLOOD), (1, FLAME)), flat((0, BLOOD), (.6, SCARLET), (1, GOLD)), n=5, thick=.013)

# ---- Alas ----
SH = np.array((.115, .115, .10))
TILT = .55                                                             # cuánto se echan hacia atrás las plumas
DOWN = np.array((0, -math.cos(TILT), -math.sin(TILT)))
BACK = np.array((0, math.sin(TILT), -math.cos(TILT)))                  # cara de arriba del ala


def at(u, v, w=0.):
    """Punto del ala: [u] hacia fuera, [v] hacia arriba y [w] por encima; se curva hacia delante en la punta."""
    bend = .10 * max(0, u - .7) ** 1.5 - .05 * math.sin(min(1, u / .8) * math.pi)
    return SH + np.array((u, 0, 0)) - DOWN * v + BACK * (w - bend)


ARM = [(0, 0), (.40, .36), (.84, .60), (1.06, .74)]


def arm(t):
    """Punto del brazo, con t de 0 (hombro) a 3 (punta de la mano)."""
    i = min(int(t), 2)
    return tuple(np.array(ARM[i]) + (np.array(ARM[i + 1]) - np.array(ARM[i])) * (t - i))


def quill(t, ang, l, wide, w, mid, edge, bend=.10, n=6, thick=.011, shape=BLADE, lead=1.):
    u, v = arm(t)
    e, k = np.array((math.cos(ang), math.sin(ang))), np.array((-math.sin(ang), math.cos(ang)))
    a, b, z = np.array((u, v)), np.array((u, v)) + e * l * .55 - k * l * bend * .35, np.array((u, v)) + e * l + k * l * bend
    feather('pluma_L', [at(*a, w), at(*b, w + .015), at(*z, w - .01)], BACK, wide, mid, edge, n=n, thick=thick, shape=shape, lead=lead, flip='pluma_R')


# Remeras: diez en la mano, doce en el brazo; la punta arde
for i in range(10):
    t = i / 9
    quill(3 - t * 1.0, math.radians(50 - 100 * t ** .92), 1.22 - .10 * abs(t - .25) - .30 * t, .062 + .012 * t, .000 + .004 * (i % 2), flat((0, NIGHT), (.30, WINE), (.55, BLOOD), (.78, SCARLET), (1, GOLD)),
          flat((0, WINE), (.40, SCARLET), (.72, FLAME), (1, PALE)), bend=.13, n=7, lead=.72)
for i in range(12):
    t = i / 11
    quill(2 - t * 1.75, math.radians(-54 - 40 * t), .84 - .30 * t, .068, .003 + .004 * (i % 2), flat((0, NIGHT), (.35, WINE), (.70, BLOOD), (1, FLAME)), flat((0, WINE), (.45, SCARLET), (.80, FLAME), (1, GOLD)), bend=.09, n=6)
# Coberteras en tres capas, cada una más corta y más clara
for i in range(19):
    t = i / 18
    quill(2.95 - t * 2.75, math.radians(44 - 138 * t ** .85), (.56 - .22 * t) * (1 - .18 * (i % 2)), .058, .024, flat((0, WINE), (.6, BLOOD), (1, SCARLET)), flat((0, BLOOD), (.6, SCARLET), (1, FLAME)), n=4, thick=.012, shape=LEAF)
for i in range(20):
    t = i / 19
    quill(2.9 - t * 2.75, math.radians(38 - 132 * t ** .85), .335 - .11 * t, .050, .044, flat((0, BLOOD), (.6, SCARLET), (1, FLAME)), flat((0, SCARLET), (1, GOLD)), n=4, thick=.012, shape=LEAF)
for i in range(22):
    t = i / 21
    quill(2.85 - t * 2.75, math.radians(30 - 124 * t ** .85), .185, .040, .062, flat((0, WINE), (.5, BLOOD), (1, SCARLET)), flat((0, BLOOD), (1, FLAME)), n=3, thick=.012, shape=LEAF)
# Brazo, con un filo de plumas apretadas por delante
bones = [at(*arm(t), .030) for t in (0, 1, 2, 3)]
radii = (.070, .054, .042, .016)
for g, k in (('pluma_L', 1), ('pluma_R', -1)):
    skin(lambda p: many([cone((p[0] * k, p[1], p[2]), a, b, ra, rb) for a, b, ra, rb in zip(bones, bones[1:], radii, radii[1:])], .03), lambda V: ramp(np.abs(V[:, 0]), (.1, BLOOD), (.6, SCARLET), (1.15, FLAME)), 420, .022, g)
# Plumas menudas que cubren el brazo por delante
for i in range(17):
    t = 2.75 * i / 16
    b = at(*arm(t), .030)
    r = np.interp(t, [0, 1, 2, 3], radii)
    e = unit(at(*arm(min(2.99, t + .15)), .030) - at(*arm(max(0, t - .15)), .030))
    for j in range(5):
        a = math.radians(-70 + 50 * j + 12 * (i % 2))
        d = unit(-DOWN * math.sin(a) - BACK * math.cos(a))
        feather('pluma_L', [b + d * r * .9, b + d * r * 1.22 + e * .05 + DOWN * .02, b + d * r * 1.12 + e * .12 + DOWN * .055], d, .036, flat((0, WINE), (.6, BLOOD), (1, SCARLET)), flat((0, BLOOD), (.6, SCARLET), (1, GOLD)), n=2, thick=.008,
                shape=([0, .5, 1], [.7, 1, 0]), flip='pluma_R')
for i in range(26):
    t = 2.95 * i / 25
    u, v = arm(t)
    u2, v2 = arm(min(3, t + .02)) if t < 2.9 else arm(3)
    b = at(u, v, .030)
    r = np.interp(t, [0, 1, 2, 3], radii)
    out = -DOWN
    e = unit(at(*arm(min(2.99, t + .1)), .030) - at(*arm(max(0, t - .1)), .030))
    feather('pluma_L', [b + out * r * .7 - e * .03, b + out * r * 1.25 + e * .03, b + out * r * 1.15 + e * .115], unit(out + BACK * .4), .034, flat((0, BLOOD), (1, FLAME)), flat((0, SCARLET), (1, GOLD)), n=3, thick=.009, flip='pluma_R')

# ---- Cara: ojos rasgados y el trazo oscuro que baja por la mejilla, como en las aves de los templos ----
EYE_AT, EYE_N, EYE_UP = (.076, .866, .478), (.88, .10, .42), (-.10, 1, .42)
skin(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.050, .027, .024)), NIGHT, 260, .0062)
skin(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.038, .0175, .021), .0075), '#ffffff', 200, .0045, 'fenix_brasas')
skin(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.0070, .0145, .018), .0140, .004), NIGHT, 90, .0040)
for s in (1, -1):
    b = np.array((s * .088, .850, .440))
    feather('fenix', [b, b + (s * .024, -.030, -.060), b + (s * .010, -.150, -.105)], unit((s, .1, .2)), .018, flat((0, NIGHT), (1, NIGHT)), flat((0, NIGHT), (1, WINE)), n=4, thick=.006)
    # Penacho de la ceja
    b = np.array((s * .096, .926, .400))
    feather('fenix', [b, b + (s * .060, .020, -.110), b + (s * .110, .110, -.260)], unit((s * .5, 1, .1)), .030, flat((0, SCARLET), (1, GOLD)), flat((0, FLAME), (1, PALE)), n=4, thick=.008)

# Gorguera de brasas: una uve de plumas encendidas en el pecho
for i in range(-5, 6):
    a = i * .30
    base = on_skin(np.array((0, .16 + abs(i) * .034, .26)), unit((math.sin(a), -.10, math.cos(a))))
    n = unit((math.sin(a), .05, math.cos(a)))
    b = base + n * .018
    feather('fenix_brasas', [b, b + (0, -.075, 0) + n * .030, b + (0, -.175, 0) + n * .026], n, .019, lambda t: np.ones((len(t), 3)), lambda t: np.ones((len(t), 3)), n=3, thick=.008)

c.done({'estela': ROOT, 'estela_brasas': ROOT, 'pluma_L': tuple(SH), 'pluma_R': (-SH[0], SH[1], SH[2])})
export()
