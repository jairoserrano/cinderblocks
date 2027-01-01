"""Genera los jefes de los mundos en public/models: mono.glb, loba.glb, pez.glb y bruja.glb. Uso: npm run models -- beasts [-- mono loba…]
Cada uno va en piezas que giran sobre su articulación (cabeza, brazos, patas, cola…); lo que arde (ojos, cristales, farol) va aparte,
en blanco, con el nombre de su pieza y «_brasas». El suelo está en y = -PIES. El pelo son mechones: hojas de cuatro caras."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
code = open(os.path.join(HERE, 'build_dragon.py'), encoding='utf-8').read()
exec(compile(code[:code.index('\nreset()\n')], 'build_dragon.py', 'exec'))
WHITE = (3.5 / 4, 1 - 2.5 / 3)
code = open(os.path.join(HERE, 'build_phoenix.py'), encoding='utf-8').read()
exec(compile(code[code.index('\nrng = '):code.index('\n# ---- Cuerpo ----')], 'build_phoenix.py', 'exec'))
GLOW = '#ffffff'
many_max = lambda a, b, d: smax(smax(a, b, .01), d, .01)
TUFT = ([0, .25, .6, 1], [.8, 1, .62, 0])
RAG = ([0, .3, .62, .80, .92, 1], [.8, .95, 1, .62, .75, .10])
glow_t = lambda t: np.ones((len(t), 3))


def shaded(low, high, y0, y1, side=0.):
    """Color según la altura; [side] aclara lo que mira hacia delante."""
    return lambda V: ramp(V[:, 1] + V[:, 2] * side, (y0, low), (y1, high))


def tufts(group, f, gap, flow, size, colors, where=None, lift=.35, wide=.30, n=3, thick=.012, h=.03, shape=TUFT, flip=False, seed=1):
    """Cubre [f] de mechones separados [gap]. [flow](v) dice hacia dónde caen y [colors](v) da (raíz, punta, filo)."""
    V, _, N, _, _ = solid(f, 'x', 5000, h)
    dice = np.random.default_rng(seed)
    kept = []
    for i in dice.permutation(len(V)):
        v = V[i]
        if where is not None and not where(v, N[i]) or flip and v[0] < 0:
            continue
        if kept and np.min(np.linalg.norm(np.array([V[k] for k in kept]) - v, axis=1)) < gap:
            continue
        kept.append(i)
    for i in kept:
        v, m = V[i], unit(N[i])
        d = np.asarray(flow(v), float) + dice.normal(0, .12, 3)
        d = unit(d - m * (d @ m))
        s = (size(v) if callable(size) else size) * dice.uniform(.8, 1.2)
        root, tip, rim = colors(v)
        P = [v - m * .012, v + d * s * .5 + m * s * lift, v + d * s + m * s * lift * .75]
        feather(group, P, m, s * wide, flat((0, root), (1, tip)), flat((0, root), (.5, tip), (1, rim)), n=n, thick=thick, shape=shape, flip=flip)
    return len(kept)


def shard(group, a, b, r, low, high, sides=5, twist=.3):
    """Cristal: prisma que crece hasta medio camino y acaba en punta, con caras planas."""
    a, b = np.array(a, float), np.array(b, float)
    d = unit(b - a)
    x = unit(np.cross(d, (.3, .1, 1.)))
    y = np.cross(d, x)
    ring = lambda o, k, s: [o + (x * math.cos(2 * math.pi * i / sides + s) + y * math.sin(2 * math.pi * i / sides + s)) * k for i in range(sides)]
    A, M = ring(a, r * .72, 0), ring(a + (b - a) * .58, r, twist * .4)
    V, N, C, F = [], [], [], []
    for i in range(sides):
        j = (i + 1) % sides
        for pts, cols in (((A[i], A[j], M[j], M[i]), (low, low, high, high)), ((M[i], M[j], b), (high, high, GLOW if high != GLOW else high))):
            n = unit(np.cross(pts[1] - pts[0], pts[2] - pts[0]))
            n = n if n @ (sum(pts) / len(pts) - (a + b) / 2) > 0 else -n
            k = len(V)
            V += pts; N += [n] * len(pts); C += [srgb(q) for q in cols]
            f = tuple(range(k, k + len(pts)))
            F.append(f if np.cross(pts[1] - pts[0], pts[2] - pts[0]) @ n > 0 else tuple(reversed(f)))
    c.put(group, np.array(V), F, np.array(N), np.array(C, float))


def on(f, o, d, far=1.6):
    """Punto de la superficie de [f] saliendo de [o] hacia [d]."""
    o, d = np.array(o, float), unit(d)
    t = far
    for _ in range(60):
        e = float(f(tuple(np.array([x]) for x in o + d * t))[0])
        if abs(e) < .001:
            break
        t -= e * .8
    return o + d * t


def grow(group, k, o):
    """Agranda una pieza ya hecha alrededor de [o]."""
    o = np.array(o, float)
    for g_ in (group, group + '_brasas'):
        if g_ in c.groups:
            c.groups[g_] = [((V - o) * k + o, F, N, C, uv) for V, F, N, C, uv in c.groups[g_]]


def begin(name, box):
    global c, OUT
    reset()
    globals()['MAT'] = bpy.data.materials.new('pintado')
    BOX[:] = box
    c = Figure(name, 1, 1)
    globals()['OUT'] = os.path.join(HERE, '..', '..', 'public', 'models', name + '.glb')


def eyes(group, at, n, up, r, dark, pupil=True, slant=.85, deep=1.):
    """Cuenca oscura, brillo y pupila de los dos ojos."""
    a, b = r
    skin(lambda p: slit(p, at, n, up, (a * 1.40, b * 1.55, a * .62)), dark, 260, a * .11, group)
    skin(lambda p: slit(p, at, n, up, (a, b, a * .56), a * .20 * deep), GLOW, 260, a * .09, group + '_brasas')
    if pupil:
        skin(lambda p: slit(p, at, n, up, (a * .16, b * .9, a * .50), a * .36 * deep), dark, 90, a * .07, group)


# ---- Mandrok, el rey mono ----
def mono():
    begin('mono', [1.35, 1.35, 1.35])
    BLACK, FUR, FUR2, RUST, AMBER, STRAW = '#14110f', '#241f1c', '#3d322a', '#8a4318', '#d9822b', '#f1c56a'
    HIDE, BLUE, ICE, RED, RED2, BONE, TIP, MAW, MOSS, LEAF_ = '#2c2624', '#27509c', '#6f9be0', '#c8141f', '#7d0a16', '#eadbb8', '#a8854d', '#4a0912', '#3f5d25', '#6f9a37'

    def torso(p):
        q = sym(p)
        return many([ell(p, (0, .28, .02), (.50, .46, .40)), ell(q, (.36, .46, .02), (.30, .30, .30)), ell(p, (0, -.22, -.18), (.36, .36, .34)), ell(p, (0, .50, -.14), (.42, .34, .32)), ell(p, (0, .55, .26), (.24, .24, .22))], .16)

    skin(torso, shaded(BLACK, FUR, -.5, .6), 2600, .030, 'mono_cuerpo')
    # Pecho desnudo, a losas
    skin(lambda p: smax(torso(p) - .014, many([ell(sym(p), (.15, .30, .40), (.175, .15, .20)), ell(p, (0, .04, .36), (.17, .22, .18))], .03), .03), shaded(HIDE, '#57463e', -.1, .5), 900, .020, 'mono_cuerpo')
    down = lambda v: (v[0] * .4, -1, -.35)
    fur = lambda v: (BLACK, FUR2, RUST if v[1] > .35 else FUR2)
    tufts('mono_cuerpo', torso, .098, down, .24, fur, where=lambda v, n: not (v[2] > .22 and abs(v[0]) < .30 and v[1] < .50), lift=.30, wide=.34, seed=2)
    # Manto de fuego sobre los hombros
    tufts('mono_cuerpo', lambda p: many([ell(p, (0, .66, .04), (.44, .22, .34)), ell(sym(p), (.36, .56, .02), (.26, .22, .28))], .1), .085, lambda v: (v[0] * 1.3, -.8, -.5 + v[2]), lambda v: .34, lambda v: (RUST, AMBER, STRAW), where=lambda v, n: n[1] > -.35, lift=.42, wide=.27, n=4, seed=3)
    # Musgo y hojas en la espalda: lleva siglos quieto en su trono
    tufts('mono_cuerpo', lambda p: ell(p, (0, .46, -.30), (.36, .34, .24)), .115, lambda v: (v[0], -.7, -.4), .19, lambda v: (MOSS, LEAF_, '#a9cf52'), where=lambda v, n: n[2] < -.25, lift=.55, wide=.42, shape=LEAF, seed=4)
    # Collar de colmillos
    cord = [np.array((math.sin(a) * .40, .40 - .22 * math.cos(a) ** 2, .10 + math.cos(a) * .42)) for a in np.linspace(-1.25, 1.25, 11)]
    skin(lambda p: path(p, [(*q, .018) for q in cord], .01), '#6b4a2a', 500, .013, 'mono_cuerpo')
    skin(lambda p: many([cone(p, q, q + np.array((q[0] * .12, -.17 - .05 * (i % 2), .045)), .036, .005) for i, q in enumerate(cord)], .004), lambda V: ramp(V[:, 1], (.0, BONE), (.35, TIP)), 1000, .013, 'mono_cuerpo')

    # Cabeza: hocico largo a costillas, nariz roja, cejas de roca y melena
    def head(p):
        q = sym(p)
        return many([ell(p, (0, .82, .30), (.235, .235, .235)), ell(p, (0, .72, .52), (.150, .120, .230)), ell(q, (.150, .80, .36), (.115, .130, .160))], .07)

    def brow(p):
        q = sym(p)
        return path(q, [(0, .905, .555, .044), (.095, .935, .550, .056), (.185, .965, .470, .050), (.240, .930, .360, .030)], .03)

    skin(lambda p: smin(head(p), brow(p), .03), lambda V: ramp(V[:, 1], (.6, '#3a302c'), (.86, '#2b2423'), (1.0, BLACK)), 2200, .017, 'mono_cabeza')
    # Costillas azules del hocico y la nariz roja
    def ribs(p, off):
        q = sym(p)
        s = q[1] + q[0] * .55 - q[2] * .10                      # bajan hacia la mejilla
        band = np.abs(((s * 21 + off) % 1) - .5) / 21 - .0135
        zone = many_max(.036 - q[0], q[0] - .150, smax(smax(.655 - q[1], q[1] - .868, .01), .445 - q[2], .01))
        return smax(smax(np.abs(head(p) - .004) - .013, band, .008), zone, .012) * .8
    skin(lambda p: ribs(p, 0), BLUE, 1300, .0095, 'mono_cabeza')
    skin(lambda p: ribs(p, .5), ICE, 1300, .0095, 'mono_cabeza')
    skin(lambda p: many([path(p, [(0, .895, .565, .026), (0, .840, .665, .034), (0, .785, .750, .044)], .015), ell(sym(p), (.042, .768, .752), (.042, .034, .034))], .015), lambda V: ramp(V[:, 2], (.55, RED2), (.72, RED)), 700, .011, 'mono_cabeza')
    skin(lambda p: ell(sym(p), (.034, .757, .784), (.017, .015, .012)), BLACK, 120, .006, 'mono_cabeza')
    # Mandíbula abierta, encías y cuatro colmillos como dagas
    def jaw(p):
        q = sym(p)
        j = many([path(q, [(.150, .68, .34, .070), (.120, .555, .52, .055), (.055, .505, .665, .045)], .04), ell(p, (0, .500, .655), (.090, .045, .060))], .04)
        return smax(j, -ell(p, (0, .64, .56), (.080, .12, .19)), .02)
    skin(jaw, lambda V: ramp(V[:, 2], (.35, '#2b2423'), (.7, '#5a3b36')), 900, .014, 'mono_cabeza')
    skin(lambda p: many([ell(p, (0, .630, .50), (.105, .075, .150)), ell(p, (0, .672, .640), (.100, .030, .090))], .03), MAW, 400, .014, 'mono_cabeza')
    skin(lambda p: path(p, [(0, .575, .46, .045), (0, .560, .60, .040), (0, .585, .68, .020)], .02), '#b3283a', 240, .012, 'mono_cabeza')
    skin(lambda p: many([cone(sym(p), (.078, .672, .690), (.092, .470, .735), .030, .004), cone(sym(p), (.074, .535, .668), (.082, .690, .712), .025, .004)]
                        + [cone(sym(p), (x, .665, .735 - x * .4), (x, .615, .740 - x * .4), .016, .009) for x in (.016, .046)] + [cone(sym(p), (x, .540, .705 - x * .3), (x, .580, .712 - x * .3), .014, .008) for x in (.015, .043)]
                        + [cone(sym(p), (.100, .672, z), (.102, .628, z), .018, .008) for z in (.62, .56, .50)], .004), lambda V: ramp(np.abs(V[:, 1] - .59), (.02, BONE), (.10, '#cbb486')), 1300, .010, 'mono_cabeza')
    eyes('mono_cabeza', (.092, .872, .555), (.42, -.02, 1), (-.30, 1, 0), (.050, .026), BLACK)
    # Orejas
    skin(lambda p: smax(ell(sym(p), (.250, .84, .27), (.040, .075, .060)), -ell(sym(p), (.275, .84, .285), (.030, .052, .040)), .01), '#4a3a36', 300, .012, 'mono_cabeza')
    # Melena que rodea la cara, y barba
    for ring, r, back, l in ((26, .235, .30, .30), (24, .215, .16, .42), (20, .19, .04, .50)):
        for i in range(ring):
            a = 2 * math.pi * (i + .5 * (ring % 4 == 0)) / ring
            up = math.cos(a)
            if up < -.72:
                continue
            o = np.array((math.sin(a) * r * 1.02, .825 + up * r * 1.02, back))
            d = unit((math.sin(a), up + .15, -.35))
            s = l * (1 + .30 * max(0, up)) * (1 + .18 * math.sin(i * 2.4))
            feather('mono_cabeza', [o, o + d * s * .55 + (0, .02, -.02), o + d * s + (0, -.10 * (1 - max(0, up)), -.10)], unit((math.sin(a) * .3, up * .3, 1)), .070, flat((0, BLACK), (.4, RUST), (1, AMBER)), flat((0, RUST), (.5, AMBER), (1, STRAW)), n=4, thick=.020, shape=TUFT)
    for i in range(-3, 4):
        o = np.array((i * .032, .485 + abs(i) * .012, .635 - abs(i) * .035))
        feather('mono_cabeza', [o, o + (i * .012, -.10, .035), o + (i * .020, -.26 + abs(i) * .03, -.02)], (0, .2, 1), .036, flat((0, AMBER), (1, STRAW)), flat((0, STRAW), (1, '#fff1c4')), n=4, thick=.014)
    # Corona de astas y ramas
    skin(lambda p: many([path(sym(p), [(.10, 1.02, .30, .038), (.20, 1.20, .24, .032), (.23, 1.38, .12, .022), (.20, 1.55, .06, .005)], .02), path(sym(p), [(.21, 1.24, .22, .024), (.33, 1.34, .24, .016), (.40, 1.46, .20, .004)], .012), path(sym(p), [(.10, 1.10, .29, .024), (.08, 1.24, .36, .016), (.09, 1.36, .37, .004)], .012)], .015),
         lambda V: ramp(V[:, 1], (1.0, '#4a3524'), (1.5, BONE)), 1500, .014, 'mono_cabeza')

    # Brazos: hombro, antebrazo enorme y nudillos que llegan al suelo
    SHO, ELB, WRI = (.60, .50, .06), (.86, -.02, .10), (.84, -.58, .34)
    arm = lambda p: many([ell(p, SHO, (.23, .25, .24)), cone(p, SHO, ELB, .185, .150), ell(p, ELB, (.165, .165, .165)), cone(p, ELB, WRI, .165, .130), ell(p, (.850, -.27, .20), (.185, .27, .195))], .08)
    def fist(p):
        return many([ell(p, (.83, -.74, .40), (.150, .125, .135))] + [path(p, [(.725 + .070 * i, -.70, .50, .046), (.725 + .070 * i, -.80, .525, .046), (.735 + .066 * i, -.86, .44, .036)], .02) for i in range(4)] + [path(p, [(.70, -.70, .36, .044), (.665, -.79, .42, .034)], .02)], .025)
    for g_, k in (('mono_brazo_L', 1), ('mono_brazo_R', -1)):
        m = lambda f: (lambda p: f((p[0] * k, p[1], p[2])))
        skin(m(arm), shaded(BLACK, FUR, -.5, .5), 1300, .024, g_)
        skin(m(fist), shaded('#1c1716', '#5a4640', -.88, -.6), 1000, .017, g_)
        skin(m(lambda p: many([cone(p, (.727 + .068 * i, -.84, .455), (.735 + .066 * i, -.895, .53), .022, .004) for i in range(4)], .004)), BONE, 300, .010, g_)
        # Liana enroscada en el antebrazo
        skin(m(lambda p: path(p, [(.85 + math.cos(t * 4.4) * .178, -.10 - t * .13, .16 + t * .045 + math.sin(t * 4.4) * .185, .020) for t in np.linspace(0, 3.4, 17)], .01)), MOSS, 800, .013, g_)
    tufts('mono_brazo_L', arm, .092, lambda v: (.25, -1, -.25 if v[1] > 0 else -.55), lambda v: .22 + .10 * (v[1] < .1), lambda v: (BLACK, FUR2, RUST if v[1] < -.05 or v[1] > .55 else '#54402f'), where=lambda v, n: v[1] > -.52, lift=.34, wide=.33, flip='mono_brazo_R', seed=5)
    # Patas cortas
    leg = lambda p: many([ell(p, (.28, -.40, -.12), (.200, .26, .24)), cone(p, (.32, -.52, -.02), (.34, -.78, -.12), .135, .085), ell(p, (.35, -.84, .02), (.105, .058, .185))], .06)
    for g_, k in (('mono_pierna_L', 1), ('mono_pierna_R', -1)):
        skin(lambda p: leg((p[0] * k, p[1], p[2])), shaded('#4a3a34', FUR, -.88, -.6), 900, .024, g_)
    tufts('mono_pierna_L', leg, .105, lambda v: (.2, -1, -.3), .19, lambda v: (BLACK, FUR2, '#54402f'), where=lambda v, n: v[1] > -.68, lift=.32, wide=.34, flip='mono_pierna_R', seed=6)
    pivots = {'mono_cabeza': (0, .66, .22), 'mono_brazo_L': SHO, 'mono_brazo_R': (-SHO[0], *SHO[1:]), 'mono_pierna_L': (.28, -.30, -.12), 'mono_pierna_R': (-.28, -.30, -.12)}
    c.done({**pivots, 'mono_cabeza_brasas': pivots['mono_cabeza']})
    export()


# ---- Ventisca, la loba de hielo ----
def loba():
    begin('loba', [1.0, 1.35, 1.75])
    INK, SLATE, STEEL, SNOW, WHITE_, CYAN, DEEP, BONE, MAW = '#131a2b', '#34466a', '#7f97bd', '#dbe7f6', '#ffffff', '#8fe4ff', '#3a86c8', '#f1f4f2', '#3c0d24'

    def torso(p):
        q = sym(p)
        return many([ell(p, (0, .16, .42), (.270, .335, .360)), ell(p, (0, .17, -.05), (.225, .250, .400)), ell(p, (0, .19, -.50), (.225, .255, .280)), ell(q, (.150, .20, .46), (.170, .280, .230)), path(p, [(0, .30, .58, .230), (0, .52, .80, .175), (0, .66, .92, .150)], .1)], .12)

    pale = lambda V: np.clip((V[:, 2:3] - .52) / .16, 0, 1)   # la garganta, clara: se ve al aullar
    skin(torso, lambda V: ramp(V[:, 1], (-.2, '#c9d8ec'), (.05, STEEL), (.35, SLATE), (.7, INK)) * (1 - pale(V)) + ramp(V[:, 1], (0, SNOW), (1, SNOW)) * pale(V), 2800, .026, 'loba_cuerpo')
    back = lambda v: (v[0] * .3, -.35, -1)
    coat = lambda v: (INK, SLATE, STEEL) if v[1] > .30 else ((SLATE, STEEL, SNOW) if v[1] > .08 else (STEEL, SNOW, WHITE_))
    tufts('loba_cuerpo', torso, .082, back, .21, coat, where=lambda v, n: v[2] < .45, lift=.26, wide=.34, seed=2)
    # Gorguera espesa alrededor del cuello
    tufts('loba_cuerpo', lambda p: many([ell(p, (0, .30, .56), (.330, .400, .260)), ell(p, (0, .54, .74), (.235, .280, .220))], .1), .078, lambda v: (v[0] * .8, -.55, -1), lambda v: .36, lambda v: (STEEL, SNOW, WHITE_) if v[1] < .52 else (INK, SLATE, SNOW), lift=.42, wide=.24, n=4, where=lambda v, n: v[2] < .86, seed=3)
    # Pechera: cae recta por delante
    tufts('loba_cuerpo', lambda p: many([ell(p, (0, .24, .60), (.215, .33, .24)), ell(p, (0, .50, .80), (.150, .20, .15))], .1), .080, lambda v: (v[0] * .5, -1, .1), .30, lambda v: (STEEL, SNOW, WHITE_), lift=.30, wide=.27, n=4, where=lambda v, n: n[2] > .35, seed=9)
    # Púas de hielo por el lomo
    dice = np.random.default_rng(8)
    for i, z in enumerate(np.linspace(.62, -.66, 9)):
        h = .52 * math.sin(math.pi * (.22 + .66 * i / 8)) + .06
        y = .44 - .06 * abs(i - 2) * .3 + (.10 if z > .5 else 0)
        for x, k in ((0, 1), (.085, .62), (-.085, .62)):
            a = (x, y - .10, z)
            b = (x * 2.6 + dice.normal(0, .02), y + h * k, z - h * k * .72)
            shard('loba_cuerpo', a, b, .058 * (.7 + .5 * k), DEEP, CYAN)
            if k == 1:
                shard('loba_cuerpo_brasas', (x, y - .02, z - .05), (x, y + h * .66, z - h * .50), .030, GLOW, GLOW)
    # Hombreras de hielo
    for s in (1, -1):
        for j, (dy, dz, l) in enumerate(((.10, .02, .34), (.0, -.09, .26), (-.10, .06, .22))):
            shard('loba_cuerpo', (s * .24, .30 + dy, .50 + dz), (s * (.42 + .05 * j), .50 + dy + l * .4, .34 + dz - l * .5), .055, DEEP, CYAN)

    # Cabeza: frente ancha, hocico fruncido y la boca abierta
    def head(p):
        q = sym(p)
        return many([ell(p, (0, .785, .985), (.165, .150, .175)), path(p, [(0, .775, 1.05, .125), (0, .752, 1.21, .096), (0, .742, 1.355, .074)], .05), ell(q, (.108, .750, .985), (.070, .085, .110))], .05)
    brow = lambda p: path(sym(p), [(.020, .848, 1.180, .022), (.070, .902, 1.105, .036), (.138, .945, .985, .030)], .02)
    wrinkle = lambda p: many([path(sym(p), [(.012, .815 - .010 * i, 1.19 + .055 * i, .012), (.052, .806 - .012 * i, 1.18 + .055 * i, .014), (.078, .772 - .010 * i, 1.165 + .055 * i, .008)], .01) for i in range(4)], .008)
    face = lambda V: ramp(V[:, 1] - np.abs(V[:, 0]) * .35, (.66, SNOW), (.735, STEEL), (.80, SLATE), (.88, INK))
    skin(lambda p: many([head(p), brow(p), wrinkle(p)], .018), face, 3000, .0125, 'loba_cabeza')
    skin(lambda p: many([ell(p, (0, .785, 1.418), (.046, .026, .026)), ell(p, (0, .755, 1.424), (.016, .034, .014))], .01), '#0b0f1a', 220, .008, 'loba_cabeza')
    def jaw(p):
        q = sym(p)
        j = path(p, [(0, .665, 1.00, .092), (0, .580, 1.17, .058), (0, .535, 1.335, .040)], .05)
        return smax(j, -ell(p, (0, .665, 1.23), (.046, .090, .190)), .02)
    skin(jaw, lambda V: ramp(V[:, 1], (.50, WHITE_), (.60, STEEL)), 900, .0125, 'loba_cabeza')
    skin(lambda p: many([path(p, [(0, .672, 1.05, .062), (0, .620, 1.18, .040)], .03), ell(p, (0, .698, 1.27), (.044, .016, .150))], .02), MAW, 420, .010, 'loba_cabeza')
    skin(lambda p: path(p, [(0, .630, 1.10, .028), (0, .595, 1.26, .028), (0, .560, 1.385, .022), (0, .500, 1.420, .010)], .02), '#d0506f', 300, .009, 'loba_cabeza')
    UP_ = [(.020, 1.425, .040, .009), (.040, 1.385, .115, .017), (.050, 1.325, .046, .012), (.058, 1.265, .056, .013), (.066, 1.205, .062, .014), (.074, 1.140, .044, .012)]
    LOW = [(.016, 1.350, .030, .008), (.033, 1.318, .092, .015), (.040, 1.262, .040, .011), (.047, 1.205, .046, .012), (.055, 1.150, .040, .011)]
    skin(lambda p: many([cone(sym(p), (x, .694 + (1.42 - z) * .02, z), (x, .694 - l, z + .010), r, .002) for x, z, l, r in UP_] + [cone(sym(p), (x, .560 + (1.35 - z) * .30, z), (x * 1.04, .560 + (1.35 - z) * .30 + l, z + .012), r, .002) for x, z, l, r in LOW], .003), BONE, 1700, .0075, 'loba_cabeza')
    eyes('loba_cabeza', (.080, .842, 1.118), (.66, .12, .75), (-.70, 1, .20), (.052, .0175), '#070a14')
    # Pelo corto por la cara, y una cicatriz que le cruza el ojo
    near_eye = lambda v: math.hypot(abs(v[0]) - .085, v[1] - .845, v[2] - 1.12) < .070
    tufts('loba_cabeza', head, .040, lambda v: (v[0] * 1.2, .12 if v[1] > .8 else -.35, -1), lambda v: .085 if v[2] < 1.08 else .060, lambda v: (INK, SLATE, STEEL) if v[1] - abs(v[0]) * .35 > .81 else ((SLATE, STEEL, SNOW) if v[1] - abs(v[0]) * .35 > .725 else (STEEL, SNOW, WHITE_)),
          where=lambda v, n: v[2] < 1.30 and v[1] > .665 and not near_eye(v), lift=.22, wide=.40, thick=.007, h=.018, seed=7)
    skin(lambda p: path(p, [(.052, .945, 1.105, .003), (.082, .880, 1.140, .010), (.100, .800, 1.140, .010), (.106, .735, 1.105, .003)], .006), '#c2566e', 160, .0065, 'loba_cabeza')
    # Orejas echadas atrás, una rasgada
    skin(lambda p: smax(cone(sym(p), (.105, .885, .930), (.175, 1.130, .800), .066, .008), -cone(sym(p), (.118, .900, .965), (.180, 1.110, .835), .042, .004), .01), lambda V: ramp(V[:, 1], (.88, SLATE), (1.12, INK)), 600, .012, 'loba_cabeza')
    # Mejillas y nuca de pelo largo
    for s in (1, -1):
        for i in range(9):
            t = i / 8
            o = np.array((s * (.135 + .02 * math.sin(t * 3)), .84 - .22 * t, .98 - .05 * t))
            d = unit((s * .75, -.25 - .3 * t, -1))
            l = .24 + .06 * math.sin(i * 2)
            feather('loba_cabeza', [o, o + d * l * .5 + (s * .035, 0, 0), o + d * l], unit((s, .1, .5)), .046, flat((0, SLATE), (1, SNOW)), flat((0, STEEL), (1, WHITE_)), n=3, thick=.014, shape=TUFT)
    for i in range(7):
        o = np.array(((i - 3) * .042, .925 - abs(i - 3) * .012, .93))
        feather('loba_cabeza', [o, o + (0, .07, -.12), o + ((i - 3) * .02, .03, -.27)], (0, 1, .2), .048, flat((0, INK), (1, SLATE)), flat((0, SLATE), (1, SNOW)), n=3, thick=.014, shape=TUFT)
    # Corona de carámbanos en la frente
    for x, l, k in ((0, .24, 1), (.052, .17, .8), (-.052, .17, .8), (.098, .11, .65), (-.098, .11, .65)):
        shard('loba_cabeza', (x, .900 - abs(x) * .2, 1.03), (x * 1.9, .915 + l, .95 - l * .4), .022 * k + .008, DEEP, CYAN)
    # Vaho helado en la garganta
    skin(lambda p: ell(p, (0, .660, 1.115), (.036, .030, .050)), GLOW, 120, .010, 'loba_cabeza_brasas')

    # Patas: delanteras rectas, traseras con corvejón
    front = lambda p: many([ell(p, (.185, .02, .46), (.115, .235, .150)), cone(p, (.195, -.12, .46), (.200, -.42, .48), .088, .060), cone(p, (.200, -.42, .48), (.200, -.735, .46), .060, .052), ell(p, (.202, -.800, .520), (.080, .058, .120))], .05)
    rear = lambda p: many([ell(p, (.175, .02, -.50), (.120, .265, .215)), cone(p, (.190, -.15, -.40), (.200, -.38, -.62), .105, .052), cone(p, (.200, -.38, -.62), (.202, -.735, -.56), .050, .046), ell(p, (.204, -.800, -.500), (.076, .056, .115))], .05)
    claws = lambda z: (lambda p: many([cone(p, (.150 + .036 * i, -.815, z + .085), (.146 + .038 * i, -.848, z + .165), .016, .003) for i in range(4)], .004))
    for n_, f, z in (('delante', front, .52), ('detras', rear, -.50)):
        for g_, k in ((f'loba_{n_}_L', 1), (f'loba_{n_}_R', -1)):
            skin(lambda p: f((p[0] * k, p[1], p[2])), lambda V: ramp(V[:, 1], (-.85, WHITE_), (-.45, SNOW), (-.05, STEEL), (.2, SLATE)), 1000, .019, g_)
            skin(lambda p: claws(z)((p[0] * k, p[1], p[2])), '#1a2338', 240, .009, g_)
        tufts(f'loba_{n_}_L', f, .085, lambda v: (.25, -1, -.55), .17, lambda v: (STEEL, SNOW, WHITE_) if v[1] < -.1 else (SLATE, STEEL, SNOW), where=lambda v, n: v[1] > -.62, lift=.28, wide=.34, flip=f'loba_{n_}_R', seed=5)
    # Cola: una pluma de nieve
    ROOT = (0, .28, -.72)
    line = [ROOT, (0, .42, -1.02), (0, .20, -1.36), (0, .34, -1.66)]
    skin(lambda p: path(p, [(*ROOT, .075), (0, .355, -.96, .070), (0, .320, -1.22, .060), (0, .300, -1.46, .030)], .05), SLATE, 400, .02, 'loba_cola')
    for i in range(16):
        t = i / 15
        o, d = curve(line, t * .82)
        d = unit(d)
        for j in range(7):
            a = 2 * math.pi * (j + .5 * (i % 2)) / 7
            e = unit(np.array((math.sin(a), math.cos(a), 0)))
            l = (.24 + .16 * math.sin(math.pi * min(1, t + .1))) * (1.1 if j % 2 else .9)
            feather('loba_cola', [o + e * .035, o + e * .11 + d * l * .5, o + e * (.10 + .03 * math.sin(i)) + d * l], e, .062, flat((0, SLATE if t < .6 else STEEL), (1, SNOW)), flat((0, STEEL), (1, WHITE_)), n=3, thick=.014, shape=TUFT)
    legs = {f'loba_delante_{s}': (k * .185, .06, .46) for s, k in (('L', 1), ('R', -1))} | {f'loba_detras_{s}': (k * .175, .06, -.50) for s, k in (('L', 1), ('R', -1))}
    HEAD = (0, .66, .90)
    grow('loba_cabeza', 1.28, HEAD)
    c.done({'loba_cabeza': HEAD, 'loba_cabeza_brasas': HEAD, 'loba_cola': ROOT, **legs})
    export()


# ---- Tragamar, el pez del abismo ----
def pez():
    begin('pez', [1.0, 1.35, 1.75])
    INK, DEEP, SEA, FOAM, BELLY, FIN, FIN2, BONE, MAW, SCAR = '#080c16', '#132038', '#1f4360', '#5f9fae', '#7f9a90', '#5c1440', '#c23562', '#e9f0dc', '#4d0b26', '#2d5468'

    lumps = lambda p: .016 * np.sin(p[0] * 19 + 1) * np.sin(p[1] * 17) * np.sin(p[2] * 15 + 2)
    whole = lambda p: many([ell(p, (0, .10, .12), (.500, .560, .600)), ell(p, (0, .08, -.45), (.330, .370, .520)), path(p, [(0, .08, -.80, .200), (0, .10, -1.12, .110)], .1), ell(sym(p), (.330, .02, .32), (.220, .330, .330))], .14) + lumps(p)
    gape = lambda p: many([ell(p, (0, -.20, .78), (.390, .360, .620)), ell(p, (0, .02, .86), (.370, .200, .300))], .08)
    # La boca le parte la cara
    body = lambda p: smax(whole(p), -gape(p), .03)

    def tone(V):
        k = V[:, 1] + .05 * np.sin(V[:, 2] * 17 + V[:, 0] * 9) + .03 * np.sin(V[:, 2] * 41 + V[:, 1] * 33)
        col = ramp(k, (-.42, BELLY), (-.22, SCAR), (.00, DEEP), (.30, INK))
        inner = np.clip(1.4 - np.abs(gape(tuple(V.T))) / .025, 0, 1)[:, None]
        return col * (1 - inner) + srgb('#1c0410') * inner
    skin(body, tone, 5200, .026, 'pez_cuerpo')
    skin(lambda p: smax(many([ell(p, (0, -.16, .30), (.36, .30, .30))], .05), body(p) + .02, .02), MAW, 500, .03, 'pez_cuerpo')
    # Labio de arriba y dientes como agujas, desiguales
    LIP = [np.array((math.sin(a) * .385, .135 - .055 * math.cos(a * 2), .60 + math.cos(a) * .115 - abs(math.sin(a)) * .10)) for a in np.linspace(-1.45, 1.45, 13)]
    skin(lambda p: path(p, [(*q, .038) for q in LIP], .03), lambda V: ramp(V[:, 2], (.4, SEA), (.7, SCAR)), 900, .018, 'pez_cuerpo')
    dice = np.random.default_rng(3)
    for i, q in enumerate(LIP[1:-1]):
        l = .17 + .20 * (i % 2) + dice.uniform(-.02, .05)
        skin(lambda p: cone(p, q, q + np.array((-q[0] * .10, -l, .05)), .026, .003), lambda V: ramp(V[:, 1], (-.25, '#ffffff'), (.12, '#a9b58f')), 90, .011, 'pez_cuerpo')
    # Mandíbula aparte: se abre al morder
    def jaw(p):
        q = sym(p)
        j = many([path(p, [(math.sin(a) * .43, -.42 - .05 * math.cos(a), .42 + math.cos(a) * .42, .085) for a in np.linspace(-1.75, 1.75, 11)], .05), ell(p, (0, -.47, .42), (.36, .075, .40)), path(q, [(.40, -.38, .30, .10), (.42, -.12, .16, .085)], .05)], .05)
        return j
    skin(jaw, lambda V: ramp(V[:, 1], (-.56, BELLY), (-.40, SCAR), (-.15, SEA)), 1700, .022, 'pez_boca')
    skin(lambda p: ell(p, (0, -.405, .42), (.33, .040, .36)), MAW, 300, .022, 'pez_boca')
    skin(lambda p: path(p, [(0, -.37, .30, .075), (0, -.34, .55, .065), (0, -.30, .72, .030)], .04), '#a8325c', 300, .018, 'pez_boca')
    for i, a in enumerate(np.linspace(-1.35, 1.35, 12)):
        q = np.array((math.sin(a) * .43, -.40, .42 + math.cos(a) * .42))
        l = .20 + .22 * ((i + 1) % 2) + dice.uniform(-.03, .05)
        skin(lambda p: cone(p, q, q + np.array((-q[0] * .14, l, -.02)), .028, .003), lambda V: ramp(V[:, 1], (-.38, '#a9b58f'), (-.05, '#ffffff')), 90, .011, 'pez_boca')
    # Señuelo: caña con espinas y su farol
    ROD = [(0, .60, .28, .040), (0, .92, .44, .030), (0, 1.12, .76, .022), (0, 1.06, 1.08, .017), (0, .86, 1.24, .014)]
    skin(lambda p: path(p, ROD, .03), DEEP, 500, .013, 'pez_cuerpo')
    skin(lambda p: ell(p, (0, .76, 1.26), (.095, .110, .095)), GLOW, 360, .015, 'pez_cuerpo_brasas')
    for a in np.linspace(0, 2 * math.pi, 7, endpoint=False):
        o = np.array((math.sin(a) * .06, .68, 1.26 + math.cos(a) * .06))
        feather('pez_cuerpo', [o, o + (math.sin(a) * .06, -.10, math.cos(a) * .06), o + (math.sin(a) * .02, -.24, math.cos(a) * .02)], (math.sin(a), 0, math.cos(a)), .020, flat((0, FIN), (1, FIN2)), flat((0, FIN2), (1, '#ffc2d8')), n=3, thick=.006)
    # Tres pares de ojos hundidos, bajo una ceja de hueso
    MID = (0, .10, .12)
    for d, r in (((.58, .40, .80), (.082, .050)), ((.80, .22, .60), (.044, .030)), ((.52, .66, .62), (.038, .026))):
        at_, n = on(whole, MID, d), (d[0], d[1] * .6, d[2])
        up = (-.55, 1, 0)
        skin(lambda p: slit(p, at_, n, up, (r[0] * 1.45, r[1] * 1.7, r[0] * .5)), INK, 240, r[0] * .16, 'pez_cuerpo')
        skin(lambda p: slit(p, at_, n, up, (r[0], r[1], r[0] * .5), r[0] * .22), GLOW, 200, r[0] * .12, 'pez_cuerpo_brasas')
        skin(lambda p: slit(p, at_, n, up, (r[0] * .16, r[1] * .9, r[0] * .5), r[0] * .34), INK, 80, r[0] * .10, 'pez_cuerpo')
    ridge_ = [on(whole, MID, d) for d in ((.20, .50, .90), (.44, .60, .80), (.66, .62, .62), (.90, .50, .34))]
    skin(lambda p: path(sym(p), [(*q, r) for q, r in zip(ridge_, (.026, .052, .050, .014))], .03), INK, 600, .017, 'pez_cuerpo')
    skin(lambda p: many([cone(sym(p), q, q + unit(q - np.array(MID)) * .16 + (0, .06, -.05), .032, .003) for q in ridge_[1:3]], .004), BONE, 160, .012, 'pez_cuerpo')
    # Púas por todo el lomo y barbas de alga
    tufts('pez_cuerpo', body, .125, lambda v: (v[0] * .4, .3, -1), .13, lambda v: (INK, SEA, FOAM), where=lambda v, n: v[1] > -.05 and v[2] < .62 and abs(v[0]) > .07, lift=.85, wide=.17, thick=.016, h=.04, seed=4)
    # Costurones y luces a lo largo del costado
    for i in range(7):
        z = .05 - i * .17
        w = float(np.interp(z, [-1.1, -.8, -.45, 0, .2], [.10, .20, .32, .50, .52]))
        skin(lambda p: ell(sym(p), (w * .985, .02 + .03 * math.sin(i * 1.7), z), (.030, .030, .034)), GLOW, 80, .011, 'pez_cuerpo_brasas')

    def fan(group, base, tips, web, spine, tear=.22, flip=False, up=(1, 0, 0)):
        """Aleta de espinas unidas por piel rota."""
        base, tips = [np.array(b, float) for b in base], [np.array(t, float) for t in tips]
        for (a0, t0), (a1, t1) in zip(zip(base, tips), zip(base[1:], tips[1:])):
            m0, m1 = (t0 - a0), (t1 - a1)
            pts = [a0, a0 + m0 * .55, t0 - m0 * .06, (a0 + a1) / 2 + (m0 + m1) / 2 * (1 - tear), t1 - m1 * .06, a1 + m1 * .55, a1]
            n = unit(np.cross(pts[1] - pts[0], pts[-1] - pts[0]))
            for sgn in (1, -1):
                off = n * .006 * sgn
                V = np.array([q + off for q in pts])
                cols = np.array([srgb(web[0]), srgb(web[1]), srgb(web[2]), srgb(web[2]), srgb(web[2]), srgb(web[1]), srgb(web[0])])
                F = [(0, 1, 5, 6), (1, 2, 3), (1, 3, 5), (3, 4, 5)]
                put(group, V, [n * sgn] * 7, cols, F)
                if flip:
                    k = np.array((-1, 1, 1.))
                    put(flip, V * k, [n * sgn * k] * 7, cols, [tuple(reversed(f)) for f in F])
        for b, t in zip(base, tips):
            P = [b, (b + t) / 2 + unit(t - b) * .0, t]
            feather(group, P, unit(np.cross(t - b, (.2, .3, 1))), .020, flat((0, spine[0]), (1, spine[1])), flat((0, spine[0]), (1, spine[1])), n=4, thick=.018, shape=([0, 1], [1, .15]), flip=flip)

    web, spine = (DEEP, FIN, FIN2), (INK, BONE)
    zs = np.linspace(.30, -.95, 9)
    fan('pez_cuerpo', [(0, float(np.interp(z, [-1.0, -.6, -.2, .3], [.20, .38, .55, .62])), z) for z in zs], [(0, float(np.interp(z, [-1.0, -.6, -.2, .3], [.20, .38, .55, .62])) + .60 * math.sin(math.pi * (.18 + .72 * i / 8)), z - .26) for i, z in enumerate(zs)], web, spine)
    fan('pez_cuerpo', [(0, -.20 + .04 * i, -.45 - .12 * i) for i in range(5)], [(0, -.56 + .05 * i, -.62 - .16 * i) for i in range(5)], web, spine)
    # Pectorales (hacen de alas) y cola
    SH = (.46, -.02, -.04)
    a = [math.radians(d) for d in (38, 16, -6, -28, -50, -72)]
    fan('pez_aleta_L', [(.46, .06 - .035 * i, -.02 - .035 * i) for i in range(6)], [(.46 + math.cos(k) * (1.02 - .08 * i), .02 + math.sin(k) * (.92 - .06 * i), -.18 - .10 * i) for i, k in enumerate(a)], web, spine, flip='pez_aleta_R')
    ROOT = (0, .10, -1.05)
    a = [math.radians(d) for d in (62, 40, 18, -4, -26, -48, -66)]
    fan('pez_cola', [(0, .10 + .035 * (3 - i), -1.08) for i in range(7)], [(0, .10 + math.sin(k) * (.74 if i not in (3,) else .5), -1.12 - math.cos(k) * (.62 - .10 * (i == 3))) for i, k in enumerate(a)], web, spine)
    for i, a_ in enumerate(np.linspace(-1.3, 1.3, 11)):
        o = np.array((math.sin(a_) * .40, -.50, .40 + math.cos(a_) * .40))
        l = .26 + .12 * math.sin(i * 2.1)
        feather('pez_boca', [o, o + (.02 * math.sin(i), -l * .5, .03), o + (.05 * math.sin(i * 2), -l, -.05)], (math.sin(a_), 0, math.cos(a_)), .030, flat((0, INK), (1, SEA)), flat((0, SEA), (1, FOAM)), n=4, thick=.008)
    J = (0, -.14, .10)
    c.done({'pez_boca': J, 'pez_aleta_L': SH, 'pez_aleta_R': (-SH[0], *SH[1:]), 'pez_cola': ROOT})
    export()


# ---- La bruja de la cueva, y su escoba ----
def bruja():
    begin('bruja', [1.35, 1.75, 1.35])
    INK, NIGHT_, PLUM, VIOLET, LILAC, SKIN, SKIN2, SICK, HAIR, HAIR2, BONE, MAW, GOLD_ = '#0b0812', '#191226', '#2f1b45', '#5a2f7d', '#9a63c9', '#8fa98a', '#5c7462', '#c3d6a4', '#a9adb8', '#e4e6ee', '#e8dcb4', '#26060f', '#b98a35'

    def torso(p):
        q = sym(p)
        return many([path(p, [(0, -.10, -.02, .150), (0, .20, .00, .165), (0, .46, -.03, .200), (0, .62, .02, .150)], .08), ell(q, (.190, .53, -.02), (.130, .110, .120)), path(p, [(0, .62, .02, .085), (0, .76, .12, .070), (0, .86, .20, .070)], .05)], .06)

    skin(torso, shaded(INK, PLUM, -.1, .6), 1500, .020, 'bruja_cuerpo')
    # Corsé con costillas y broche
    skin(lambda p: many([path(sym(p), [(.012, .10 + .085 * i, .185, .013), (.090, .12 + .085 * i, .155, .015), (.165, .17 + .085 * i, .055, .008)], .01) for i in range(4)], .008), BONE, 900, .0105, 'bruja_cuerpo')
    skin(lambda p: ell(p, (0, .545, .175), (.045, .055, .030)), GLOW, 160, .010, 'bruja_cuerpo_brasas')
    # Cuello de plumas de cuervo
    for r, n, l, y in ((.17, 22, .34, .66), (.20, 24, .44, .58)):
        for i in range(n):
            a_ = 2 * math.pi * i / n
            d = np.array((math.sin(a_), 0, math.cos(a_)))
            if d[2] > .80:
                continue
            o = np.array((d[0] * r, y, d[2] * r * .8))
            s = l * (1 - .28 * max(0, d[2])) * (1 + .12 * math.sin(i * 3.1))
            feather('bruja_cuerpo', [o, o + d * s * .55 + (0, .17, 0), o + d * s * 1.05 + (0, .10 - .20 * (y < .6), 0)], unit(d * .5 + UP), .058, flat((0, INK), (.7, NIGHT_), (1, VIOLET)), flat((0, NIGHT_), (1, LILAC)), n=4, thick=.012, shape=LEAF)

    # Cabeza: cara larga y hundida, nariz de gancho y barbilla afilada, echada hacia delante
    def head(p):
        q = sym(p)
        h_ = many([ell(p, (0, 1.00, .235), (.150, .185, .165)), ell(p, (0, .885, .315), (.090, .125, .095)), cone(p, (0, .830, .360), (0, .720, .470), .050, .012), ell(q, (.092, .955, .318), (.040, .030, .040))], .04)
        return smax(h_, -ell(q, (.092, .885, .372), (.034, .048, .040)), .025)
    nose = lambda p: path(p, [(0, 1.015, .372, .024), (0, .985, .440, .031), (0, .935, .520, .028), (0, .870, .545, .017), (0, .835, .528, .005)], .02)
    brow = lambda p: path(sym(p), [(.014, 1.030, .390, .018), (.064, 1.062, .378, .026), (.128, 1.100, .305, .016)], .015)
    skin(lambda p: many([head(p), nose(p), brow(p)], .018), lambda V: ramp(V[:, 1] + V[:, 2] * .3, (.86, SKIN2), (1.00, SKIN), (1.08, SICK), (1.20, SKIN)), 3400, .0115, 'bruja_cabeza')
    skin(lambda p: many([ell(p, (.022, .930, .548), (.014, .014, .012)), ell(p, (-.070, .800, .400), (.012, .012, .010))], .002), '#7a3b46', 120, .006, 'bruja_cabeza')
    # Sonrisa enorme, de oreja a oreja, con dientes torcidos
    SMILE = [(0, .845, .425), (.050, .858, .408), (.096, .892, .358), (.122, .940, .290)]
    skin(lambda p: path(sym(p), [(*q, r) for q, r in zip(SMILE, (.030, .028, .020, .006))], .012), MAW, 460, .0075, 'bruja_cabeza')
    teeth = [(.010, .862, .446, .034), (.034, .866, .440, .026), (.056, .874, .424, .032), (.076, .886, .402, .022), (.094, .902, .376, .024)]
    skin(lambda p: many([cone(sym(p), (x, y, z), (x * 1.02, y - l, z + .004), .0105, .003) for x, y, z, l in teeth] + [cone(sym(p), (x + .012, y - .042, z), (x + .012, y - .042 + l * .7, z + .003), .0095, .003) for x, y, z, l in teeth[:4]], .002), '#d8cf9a', 700, .0058, 'bruja_cabeza')
    eyes('bruja_cabeza', (.062, .998, .385), (.40, .05, 1), (-.34, 1, 0), (.040, .021), INK)
    # Ojeras
    skin(lambda p: path(sym(p), [(.030, .962, .398, .010), (.070, .950, .384, .013), (.108, .972, .340, .007)], .01), '#4b4a5e', 220, .0070, 'bruja_cabeza')
    # Greñas
    dice = np.random.default_rng(5)
    for i in range(46):
        a_ = math.radians(62 + 236 * i / 45)
        d = np.array((math.sin(a_), 0, math.cos(a_)))
        o = np.array((0, 1.04 + dice.uniform(-.03, .05), .215)) + d * (.150, 0, .150)
        l = dice.uniform(.70, 1.15) * (1 if abs(math.cos(a_)) < .75 or d[2] < 0 else .7)
        w = dice.normal(0, .05, 2)
        P = [o, o + d * .10 + (w[0], -l * .30, w[1]), o + d * .20 + (w[1], -l * .66, -.05 + w[0]), o + d * .13 + (w[0] * 2, -l, -.06 + w[1])]
        feather('bruja_cabeza', P, d, .030, flat((0, '#6d7080'), (1, HAIR)), flat((0, HAIR), (1, HAIR2)), n=7, thick=.010, shape=([0, .2, .6, .85, 1], [.8, 1, .8, .5, 0]))
    # Sombrero torcido y roto: ala ancha, cono que se dobla dos veces, hebilla y una vela
    skin(lambda p: smax(np.abs(p[1] - 1.125 - .10 * np.hypot(p[0], p[2] - .19) ** 2 * 1.6 + .045 * np.sin(np.arctan2(p[0], p[2] - .19) * 3 + .6) * np.hypot(p[0], p[2] - .19) / .4) - .012,
                        np.hypot(p[0], p[2] - .19) - .455 - .030 * np.sin(np.arctan2(p[0], p[2] - .19) * 9) - .018 * np.sin(np.arctan2(p[0], p[2] - .19) * 17), .012) * .75, lambda V: ramp(np.hypot(V[:, 0], V[:, 2] - .19), (.15, INK), (.38, PLUM), (.47, VIOLET)), 2200, .0165, 'bruja_cabeza')
    skin(lambda p: many([path(p, [(0, 1.13, .19, .190), (.005, 1.27, .165, .150), (.03, 1.41, .105, .105), (.07, 1.53, .02, .072), (.06, 1.62, -.10, .048), (-.02, 1.66, -.21, .030), (-.09, 1.61, -.29, .008)], .05)]
                        + [path(p, [(math.sin(t) * (.165 - .03 * k), 1.235 + .10 * k + .012 * math.sin(t * 3), .170 - .035 * k + math.cos(t) * (.165 - .03 * k), .016) for t in np.linspace(0, 6.28, 13)], .012) for k in range(3)], .02), lambda V: ramp(V[:, 1], (1.12, INK), (1.35, NIGHT_), (1.62, VIOLET)), 2200, .017, 'bruja_cabeza')
    skin(lambda p: path(p, [(math.sin(t) * .188, 1.158, .188 + math.cos(t) * .188, .022) for t in np.linspace(0, 6.28, 17)], .01), VIOLET, 600, .012, 'bruja_cabeza')
    skin(lambda p: smax(box(p, (0, 1.165, .385), (.050, .042, .014), .008), -box(p, (0, 1.165, .39), (.028, .020, .03), .004), .004), GOLD_, 260, .008, 'bruja_cabeza')

    # Brazos de araña: largos, con codo, y dedos como ramas
    SHO, ELB, WRI = (.27, .54, .00), (.66, .30, .10), (.96, .58, .42)
    bone = lambda p: many([cone(p, SHO, ELB, .060, .036), ell(p, ELB, (.046, .046, .046)), cone(p, ELB, WRI, .036, .026)], .02)
    FING = [((.90, .72, .46), (.90, .92, .52), (.86, 1.06, .60), (.83, 1.10, .68)), ((.97, .74, .48), (1.00, .97, .56), (.98, 1.11, .66), (.96, 1.13, .75)), ((1.04, .70, .48), (1.12, .90, .57), (1.13, 1.02, .68), (1.12, 1.02, .77)), ((1.07, .62, .48), (1.19, .74, .58), (1.22, .82, .69), (1.22, .80, .78)), ((.92, .56, .52), (.88, .55, .66), (.90, .62, .76), (.93, .66, .82))]
    hand = lambda p: many([ell(p, (.985, .640, .450), (.060, .070, .036))] + [path(p, [(*f[0], .021), (*f[1], .017), (*f[2], .012)], .012) for f in FING], .015)
    for g_, k in (('bruja_brazo_L', 1), ('bruja_brazo_R', -1)):
        m = lambda f: (lambda p: f((p[0] * k, p[1], p[2])))
        skin(m(lambda p: smin(bone(p), hand(p), .02)), lambda V: ramp(V[:, 1], (.3, SKIN2), (.7, SKIN), (1.0, SICK)), 2000, .0125, g_)
        skin(m(lambda p: many([cone(p, f[2], f[3], .0125, .002) for f in FING], .002)), INK, 460, .0080, g_)
    # Mangas en jirones
    for i in range(15):
        t = i / 14
        o = np.array(SHO) + (np.array(ELB) - np.array(SHO)) * min(1, t * 1.55) + (np.array(WRI) - np.array(ELB)) * max(0, t * 1.55 - 1)
        for a_ in (-.9, 0, .9):
            d = np.array((math.sin(a_) * .3, -1, math.cos(a_) * .5 - .4))
            l = .34 + .26 * t + .08 * math.sin(i * 2.7 + a_)
            feather('bruja_brazo_L', [o + (0, .040, 0), o + d * .05 + (0, -l * .5, -.03), o + d * .08 + (.02 * math.sin(i), -l, .02)], unit((math.sin(a_), .1, math.cos(a_))), .075, flat((0, NIGHT_), (.6, PLUM), (1, VIOLET)), flat((0, PLUM), (1, LILAC)), n=4, thick=.010, shape=RAG, flip='bruja_brazo_R')

    # Túnica: jirones en tres capas que se afinan hasta desaparecer (no tiene pies)
    WAIST = (0, .05, 0)
    for layer, (r, l, n, w, cols) in enumerate(((.145, 1.45, 15, .105, (INK, NIGHT_, PLUM)), (.170, 1.20, 17, .095, (NIGHT_, PLUM, VIOLET)), (.190, .80, 19, .085, (PLUM, VIOLET, LILAC)))):
        for i in range(n):
            a_ = 2 * math.pi * (i + layer * .37) / n
            d = np.array((math.sin(a_), 0, math.cos(a_)))
            s = l * (1 + .14 * math.sin(i * 2.3 + layer))
            o = np.array((d[0] * r, .08 - .02 * layer, d[2] * r))
            P = [o, o + d * .16 + (0, -s * .34, 0), o + d * .24 + (0, -s * .72, -.06), o + d * .10 + (0, -s, -.16)]
            feather('bruja_tunica', P, d, w, flat((0, cols[0]), (.6, cols[1]), (1, cols[2])), flat((0, cols[1]), (1, cols[2])), n=8, thick=.012, shape=RAG)
    skin(lambda p: path(p, [(math.sin(t) * .175, .045, math.cos(t) * .175, .026) for t in np.linspace(0, 6.28, 15)], .01), GOLD_, 500, .013, 'bruja_cuerpo')
    # Frascos y una calavera de ratón en el cinturón
    skin(lambda p: many([ell(p, (.13, -.045, .165), (.034, .042, .034)), ell(p, (-.165, -.050, .115), (.030, .048, .030))], .002), GLOW, 240, .010, 'bruja_cuerpo_brasas')
    skin(lambda p: smax(many([ell(p, (-.02, -.045, .205), (.042, .038, .040)), ell(p, (-.02, -.065, .245), (.020, .016, .030))], .02), -ell(p, (abs(0) - .02 + np.sign(p[0] + .02) * .017, -.040, .240), (.010, .011, .014)), .003), BONE, 300, .0075, 'bruja_cuerpo')

    # Escoba para volar: palo nudoso, ramas atadas y un farol
    stick = [(0, .02, 1.02, .030), (.02, .05, .72, .034), (-.01, .00, .36, .040), (.01, .01, 0, .040), (0, -.02, -.42, .042)]
    skin(lambda p: many([path(p, stick, .03), cone(p, (.02, .06, .70), (.06, .16, .80), .018, .006), path(p, [(0, .02, 1.00, .028), (0, .12, 1.12, .022), (0, .10, 1.20, .008)], .02)], .015), lambda V: ramp(V[:, 2], (-.4, '#4a2f1c'), (1.1, '#8a5a30')), 900, .014, 'escoba')
    for i in range(34):
        a_, r = 2.399 * i, .016 * i ** .5
        o = np.array((math.sin(a_) * r, math.cos(a_) * r - .02, -.40))
        d = np.array((math.sin(a_), math.cos(a_), 0)) * (.05 + r * 1.5)
        feather('escoba', [o, o + d * 1.1 + (0, 0, -.32), o + d * .95 + (0, -.03, -.62 - .12 * math.sin(i * 1.9))], unit(d + (0, .02, .01)), .026, flat((0, '#7a4f22'), (1, '#d9a24a')), flat((0, '#a06c2e'), (1, '#f3cf7e')), n=4, thick=.012, shape=([0, .5, 1], [.6, 1, 0]))
    skin(lambda p: many([path(p, [(math.sin(t) * .085, math.cos(t) * .085 - .02, z, .013) for t in np.linspace(0, 6.28, 11)], .008) for z in (-.46, -.52)], .006), VIOLET, 500, .010, 'escoba')
    skin(lambda p: many([box(p, (0, -.16, 1.10), (.040, .008, .040), .004), box(p, (0, -.03, 1.10), (.034, .008, .034), .004), path(p, [(0, .10, 1.17, .008), (0, .02, 1.12, .008), (0, -.03, 1.10, .008)], .004)] + [cyl((p[0], p[1], p[2]), (sx * .032, -.095, 1.10 + sz * .032), .005, .065, 1, .002) for sx in (1, -1) for sz in (1, -1)], .003), GOLD_, 500, .0075, 'escoba')
    skin(lambda p: ell(p, (0, -.10, 1.10), (.024, .045, .024)), GLOW, 140, .0085, 'escoba_brasas')
    skin(lambda p: smax(np.abs(np.hypot(p[0], p[1] - .0) - .052) - .010, np.abs(p[2] - .02) - .17, .01), PLUM, 400, .012, 'escoba')
    NECK_ = (0, .80, .14)
    c.done({'bruja_cabeza': NECK_, 'bruja_cabeza_brasas': NECK_, 'bruja_brazo_L': SHO, 'bruja_brazo_R': (-SHO[0], *SHO[1:]), 'bruja_tunica': WAIST})
    export()


which = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
for name, f in (('mono', mono), ('loba', loba), ('pez', pez), ('bruja', bruja)):
    if not which or name in which:
        f()
