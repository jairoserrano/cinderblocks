"""Genera public/models/cats.glb: los gatitos de la aventura, cuerpo y cola por separado. Uso: npm run models -- cats
Las caras van en assets/textures/cats.webp (tools/content/cat_faces.py), una casilla por gatito y la última en blanco."""
import json, math, os, sys
import bpy
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, 'build_avatar.py')
code = open(SRC, encoding='utf-8').read()
g = {'__file__': SRC, '__name__': 'sdf'}
exec(compile(code[:code.index('# ---- Personaje ---')], SRC, 'exec'), g)
globals().update({k: v for k, v in g.items() if not k.startswith('__')})
sym = lambda p: (np.abs(p[0]), p[1], p[2])
OUT = os.path.join(HERE, '..', '..', 'public', 'models', 'cats.glb')


class Figure:
    """Suma piezas de un color y las guarda como mallas con el color en los vértices."""
    def __init__(self, name, detail, size):
        self.name, self.detail, self.size, self.groups = name, detail, size, {}

    def add(self, f, col, tris=5000, h=.013, line=True, group=None):
        V, F, N, _, _ = solid(f, 'x', max(60, int(tris * self.detail)), h * 1.25)
        self.put(group(V) if group else self.group(V), V, F, N, srgb(col))

    def put(self, name, V, F, N, col, uv=None):
        self.groups.setdefault(name, []).append((V * self.size, F, N, col, uv))

    def done(self, pivots={}):
        for name, parts in self.groups.items():
            at = np.array(pivots.get(name, (0, 0, 0))) * self.size
            V, N, F, C, UV, off = [], [], [], [], [], 0
            for v, f, n, c, uv in parts:
                V.append(v - at)
                N.append(n)
                F += [tuple(int(i) + off for i in q) for q in f]
                k = sum(len(q) for q in f)
                C += [(*c, 1)] * k
                UV += uv or [WHITE] * k
                off += len(v)
            me = bpy.data.meshes.new(name)
            me.from_pydata(B(np.concatenate(V)).tolist(), [], F)
            me.materials.append(MAT)
            a = me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER')
            a.data.foreach_set('color', np.asarray(C, float).ravel())
            me.color_attributes.active_color_index = me.color_attributes.render_color_index = 0
            me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.asarray(UV, float).ravel())
            me.polygons.foreach_set('use_smooth', [True] * len(F))
            me.normals_split_custom_set_from_vertices(B(np.concatenate(N)).tolist())
            o = bpy.data.objects.new(name, me)
            bpy.context.scene.collection.objects.link(o)
            o.location = B(at)
            print('PIEZA %-16s %5d triángulos' % (name, sum(len(q) - 2 for q in F)), flush=True)


def export():
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT), export_format='GLB', export_yup=True, export_apply=True, export_normals=True,
                              export_texcoords=True, export_materials='EXPORT', export_vertex_color='ACTIVE', export_all_vertex_colors=False,
                              export_animations=False, export_skins=False, export_morph=False)
    print('OK', round(os.path.getsize(OUT) / 1e6, 2), 'MB')


reset()
MAT = bpy.data.materials.new('pintado')
BOX[:] = [.80, 1.30, .72]
CATS = ['momo', 'gotin', 'cuarzo', 'brasita', 'trebol', 'nimbo', 'copo', 'lucero', 'luna', 'iris']
COLS, ROWS = 4, 3


def cell(i, u, v):
    """Casilla de la hoja de caras; (0, 0) abajo a la izquierda."""
    return (i % COLS + .02 + u * .96) / COLS, 1 - (i // COLS + 1 - .02 - v * .96) / ROWS


WHITE = cell(11, .5, .5)


def frm(p):
    q = sym(p)
    head = smin(ell(p, (0, .60, .06), (.300, .250, .250)), ell(q, (.12, .535, .15), (.155, .125, .130)), .08)
    trunk = many([ell(p, (0, .26, -.02), (.175, .200, .165)), ell(q, (.135, .11, .0), (.105, .110, .135))], .06)
    legs = many([cone(q, (.075, .22, .09), (.082, .05, .145), .062, .058), ell(q, (.084, .038, .175), (.060, .042, .074)), ell(q, (.175, .038, .115), (.058, .040, .082))], .03)
    return smin(smin(trunk, legs, .03), head, .05)


def ears(p, g=0., z=0., k=1.8, tall=.965):
    q = sym(p)
    return cone((q[0], q[1], (q[2] - .02 - z) * k), (.175, .745, 0), (.262, tall, 0), .100 - g, .012 - g * .2) / k ** .5


def tail(p, pts=((.0, .10, -.14, .045), (.10, .09, -.30, .050), (.30, .16, -.36, .055), (.40, .32, -.33, .060), (.36, .47, -.28, .052))):
    return path(p, pts, .05)


def leaf(p, a, b, w, thin=.016):
    """Hoja u oreja plana de a hasta b."""
    a, b = np.array(a, float), np.array(b, float)
    up = b - a
    n = np.linalg.norm(up)
    q = rot_inv([p[i] - (a[i] + b[i]) / 2 for i in range(3)], frame(up))
    w_ = w * (1 - .35 * np.clip(q[1] / (n / 2), -1, 1))
    return ell((q[0] / np.maximum(w_ / w, .3), q[1], q[2]), (0, 0, 0), (w, n / 2, thin))


def over(f, region, d=.004, k=.012):
    return lambda p: smax(f(p) - d, region(p), k)


def flat_star(p, c, R, r, z=.02, n=5):
    return extr(poly2(p[0] - c[0], p[1] - c[1], star_pts((0, 0), R, r, n)), p[2] - c[2], z, .006)


def base(c, col, belly='#ffffff', inner='#ffb0c4', ear=None, socks=None, tl=tail, ear_f=ears, tail_col=None):
    c.add(lambda p: smin(frm(p), ear_f(p), .03) if ear is None else frm(p), col, 5200)
    if ear:
        c.add(ear_f, ear, 900)
    if inner:
        c.add(lambda p: ears(p, .034, .040, 2.2, .900), inner, 500, .010, False)
    if tl:
        c.add(tl, tail_col or col, 1600)
    if belly:
        c.add(over(frm, lambda p: ell(p, (0, .27, .17), (.115, .150, .13))), belly, 900, .011, False)
    if socks:
        c.add(over(frm, lambda p: np.maximum(p[1] - .085 - .012 * np.cos(p[0] * 60), -p[2] - .02)), socks, 1400, .011, False)


def gotin(c):
    def fins(p):
        q = sym(p)
        return many([leaf(q, (.20, .70, .02), (.20 + .28 * math.cos(a), .72 + .30 * math.sin(a), -.02), .062, .020) for a in (.25, .85, 1.45)], .03)
    base(c, '#62bdf6', '#f2fcff', None, '#3a93e8', None, None, fins)
    c.add(lambda p: path(p, ((0, .10, -.14, .05), (.12, .10, -.30, .060), (.30, .20, -.36, .070), (.40, .38, -.34, .085), (.36, .55, -.30, .060), (.27, .60, -.28, .028), (.24, .53, -.28, .016)), .05), '#62bdf6', 1700)
    c.add(lambda p: smax(path(p, ((.30, .20, -.36, .070), (.40, .38, -.34, .085), (.36, .55, -.30, .060), (.27, .60, -.28, .028), (.24, .53, -.28, .016)), .05) - .004, .40 - p[1] + .03 * np.sin(p[0] * 40), .01), '#e9fbff', 700, .011, False)
    c.add(lambda p: many([ell(p, (0, .895, .03), (.052, .050, .052)), cone(p, (0, .90, .03), (0, .985, .03), .040, .008)], .02), '#c6f3ff', 500)


def flame(p, x, y, z, s):
    lobes = [cone(p, (x, y, z), (x + .02 * s, y + .20 * s, z - .02), .062 * s, .010), cone(p, (x - .06 * s, y, z), (x - .12 * s, y + .12 * s, z), .046 * s, .008), cone(p, (x + .06 * s, y, z), (x + .125 * s, y + .135 * s, z), .046 * s, .008)]
    return many(lobes, .03)


def brasita(c):
    base(c, '#ff8c42', '#fff0d2', '#ffd9a0', None, '#6a2f3a')
    c.add(lambda p: smax(ears(p) - .004, .855 - p[1], .01), '#6a2f3a', 500, .010, False)
    c.add(lambda p: flame(p, 0, .845, .06, 1.25), '#ff4f2e', 900)
    c.add(lambda p: flame(p, 0, .838, .095, .80), '#ffd23f', 600, .010, False)
    for y in (.20, .33):
        c.add(lambda p, y=y: smax(tail(p) - .004, np.abs(p[1] - y - .2 * (p[0] - .35)) - .026, .008), '#6a2f3a', 400, .010, False)
    c.add(lambda p: smax(tail(p) - .004, .42 - p[1], .008), '#ffd23f', 400, .010, False)
    c.add(lambda p: path(p, [(.185 * math.sin(a), .415, .02 + .165 * math.cos(a), .020) for a in np.linspace(0, 2 * math.pi, 15)], .01), '#6a2f3a', 700)
    c.add(lambda p: ell(p, (0, .375, .205), (.036, .040, .026)), '#ffd23f', 300)


def copo(c):
    puff = lambda p: many([ball(p, (.30 + .07 * math.cos(a), .24 + .085 * math.sin(a), -.30), .085) for a in np.linspace(0, 5.2, 6)] + [ball(p, (.30, .24, -.29), .10), cone(p, (.0, .10, -.14), (.24, .18, -.28), .045, .05)], .03)
    base(c, '#eef7ff', None, '#a9cdfb', None, '#a9d2fb', puff)
    c.add(lambda p: many([ball(p, (.165 * math.sin(a), .385 - .035 * math.cos(a), .03 + .155 * math.cos(a)), .062) for a in np.linspace(0, 2 * math.pi, 13)[:-1]], .03), '#ffffff', 1500)
    for x, h, z, t in ((0, .20, .04, 0), (-.10, .13, .04, -.35), (.10, .13, .04, .35), (0, .13, -.10, 0)):
        c.add(lambda p, x=x, h=h, z=z, t=t: cone((p[0], p[1], p[2]), (x, .82, z), (x + t * h, .84 + h, z), .046, .006), '#7fd0ff', 260, .010)


def trebol(c):
    lf = lambda p: leaf(sym(p), (.155, .745, .02), (.330, 1.03, .02), .100, .024)
    base(c, '#93d86b', '#f7ffe0', None, '#4fae4e', None, None, lf)
    c.add(lambda p: smax(leaf(sym(p), (.155, .745, .02), (.330, 1.03, .02), .100, .030), np.abs((sym(p)[0] - .155) * .85 - (p[1] - .745) * .52) - .007, .004), '#d6f7a0', 400, .009, False)
    c.add(lambda p: path(p, ((0, .10, -.14, .030), (.14, .08, -.30, .030), (.33, .16, -.34, .028), (.40, .32, -.30, .024), (.34, .42, -.28, .020)), .04), '#4fae4e', 1000)
    c.add(lambda p: many([leaf(p, (.34, .42, -.28), (.34 + .19 * math.cos(a), .42 + .19 * math.sin(a), -.26), .075, .022) for a in (.2, 1.35, 2.5)], .01), '#7bcf5a', 900)
    c.add(lambda p: many([ell(p, (.075 * math.cos(a), .865 + .015 * math.sin(a), .10 + .075 * math.sin(a)), (.055, .030, .055)) for a in np.linspace(.3, .3 + 2 * math.pi, 6)[:-1]], .012), '#ff9fcf', 800)
    c.add(lambda p: ell(p, (0, .888, .10), (.036, .026, .036)), '#ffe066', 300)


def nimbo(c):
    puff = lambda p: many([ball(p, (.34 + .10 * math.cos(a), .26 + .085 * math.sin(a), -.28), .085) for a in np.linspace(0, 5.2, 6)] + [ball(p, (.34, .26, -.27), .10), cone(p, (.0, .10, -.14), (.26, .20, -.27), .045, .05)], .03)
    base(c, '#a996ea', None, '#ffd2ea', None, None, puff, ears, '#f4f0ff')
    c.add(lambda p: many([ball(p, (x, y, z), r) for x, y, z, r in ((0, .40, .12, .085), (-.12, .38, .08, .08), (.12, .38, .08, .08), (-.17, .29, -.02, .085), (.17, .29, -.02, .085), (0, .30, .15, .09), (-.09, .25, .13, .075), (.09, .25, .13, .075), (0, .33, -.15, .11), (-.10, .20, -.12, .09), (.10, .20, -.12, .09))], .03), '#f4f0ff', 2200)
    c.add(lambda p: many([ball(p, (x, y, .05), r) for x, y, r in ((0, .87, .085), (-.10, .85, .065), (.10, .85, .065), (.03, .93, .055))], .03), '#f4f0ff', 900)
    bolt = [(-.028, .062), (.026, .062), (.006, .012), (.036, .012), (-.022, -.070), (-.004, -.012), (-.036, -.012)]
    c.add(lambda p: extr(poly2(p[0], p[1] - .335, bolt), p[2] - .238, .014, .005), '#ffd23f', 300, .007)


def lucero(c):
    base(c, '#4a4c9c', '#6a6cc0', '#ffb8dc', None, None, None)
    def crescent(p):
        d = np.maximum(L(p[0] - .37, p[1] - .36) - .175, .135 - L(p[0] - .37 + .075, p[1] - .36 - .055))
        return smin(extr(d, p[2] + .28, .035, .02), path(p, ((0, .10, -.14, .040), (.16, .10, -.28, .040), (.30, .19, -.29, .035)), .03), .03)
    c.add(crescent, '#ffe27a', 1400)
    q = [(-.225, .70, .15), (.235, .66, .14), (-.13, .30, .125), (.155, .17, .10), (-.17, .15, .09), (.10, .80, .10)]
    for x, y, z in q:
        c.add(lambda p, x=x, y=y, z=z: smax(frm(p) - .006, L(p[0] - x, p[1] - y, (p[2] - z) * .4) - .026, .004), '#ffe27a', 200, .008, False)
    c.add(lambda p: path(p, [(.185 * math.sin(a), .415, .02 + .165 * math.cos(a), .018) for a in np.linspace(0, 2 * math.pi, 15)], .01), '#ffe27a', 700)
    c.add(lambda p: flat_star(p, (0, .372, .205), .060, .030, .016), '#fff4b0', 400, .008)


def cuarzo(c):
    base(c, '#ffb3dc', '#fff2fa', '#ffd9ee', None, '#c98af0')
    for x, y, z, tx, ty, tz, r in ((0, .84, .03, 0, 1.06, .0, .055), (-.10, .82, .03, -.19, .97, 0, .042), (.10, .82, .03, .19, .97, 0, .042)):
        c.add(lambda p, a=(x, y, z), b=(tx, ty, tz), r=r: np.maximum(cone(p, a, b, r, r * .82), many([], 0) if False else (p[1] - b[1]) + 1.1 * np.abs(p[0] - b[0]) + 1.1 * np.abs(p[2] - b[2])), '#b07cff', 260, .009)
    for x, y, z, dx, dy, r in ((.36, .47, -.28, .02, .17, .050), (.40, .40, -.30, .15, .10, .038), (.33, .44, -.29, -.12, .12, .036)):
        c.add(lambda p, a=(x, y, z), b=(x + dx, y + dy, z), r=r: cone(p, a, b, r, .010), '#b07cff', 260, .009)


def iris(c):
    base(c, '#fffaf4', None, '#ffc6da', None, None, None)
    cols = ['#ff5a6e', '#ff9a3d', '#ffd83d', '#66d95a', '#36cfe0', '#4f8bff', '#a86bff']
    for i, k in enumerate(cols):
        r = .43 - i * .042
        arc = [(.02 + .30 + r * math.cos(a), .20 + r * math.sin(a), -.26, .025) for a in np.linspace(math.pi * .98, math.pi * .10, 12)]
        c.add(lambda p, arc=arc: path(p, arc, .004), k, 700, .010, i in (0, 6))
    c.add(lambda p: many([ball(p, (.60 + .06 * math.cos(a), .24 + .05 * math.sin(a), -.24), .062) for a in np.linspace(0, 5, 5)], .03), '#ffffff', 600)
    def wing(p):
        q = sym(p)
        return many([leaf(q, (.15, .36, -.12), (.15 + .30 * math.cos(a), .36 + .27 * math.sin(a), -.20), .062, .022) for a in (.25, .70, 1.15)], .02)
    c.add(wing, '#ffffff', 1200)
    c.add(lambda p: path(p, [(.185 * math.sin(a), .415, .02 + .165 * math.cos(a), .018) for a in np.linspace(0, 2 * math.pi, 15)], .01), '#ffc93c', 700)
    c.add(lambda p: flat_star(p, (0, .375, .205), .066, .032, .016), '#ffc93c', 400, .008)
    c.add(lambda p: extr(poly2(p[0], p[1] - .90, star_pts((0, 0), .085, .040)), p[2] - .10, .020, .008), '#ffd83d', 400, .008)


def collar(c, col):
    c.add(lambda p: path(p, [(.185 * math.sin(a), .415, .02 + .165 * math.cos(a), .019) for a in np.linspace(0, 2 * math.pi, 15)], .01), col, 700)


def luna(c):
    """Hermana de Lucero: noche violeta, plata y luna llena."""
    fur, silver = '#54429c', '#e6ecff'
    base(c, fur, '#8478c4', '#ffb8dc', None, silver, None)
    c.add(lambda p: tail(p, ((.0, .10, -.14, .045), (.10, .09, -.30, .048), (.30, .15, -.36, .050), (.42, .30, -.33, .046), (.40, .42, -.29, .040))), fur, 1300)
    moon = lambda p: ball(p, (.37, .54, -.27), .135)
    c.add(moon, '#fff3c4', 900)
    for x, y, r in ((.325, .575, .030), (.405, .60, .020), (.40, .505, .036), (.33, .485, .017)):
        c.add(lambda p, x=x, y=y, r=r: smax(moon(p) - .004, np.maximum(L(p[0] - x, p[1] - y) - r, -.27 - p[2]), .004), '#e2cf94', 200, .007, False)
    for x, y, z in ((.225, .71, .15), (-.24, .655, .14), (.12, .31, .125), (-.155, .19, .10), (.17, .16, .09), (.04, .80, .20)):
        c.add(lambda p, x=x, y=y, z=z: smax(frm(p) - .006, L(p[0] - x, p[1] - y, (p[2] - z) * .4) - .023, .004), silver, 200, .008, False)
    collar(c, silver)
    c.add(lambda p: ell(p, (0, .368, .208), (.052, .052, .024)), '#fff3c4', 400, .008)
    c.add(lambda p: flat_star(p, (-.125, .768, .215), .062, .029, .016), silver, 400, .008)


def momo(c):
    """Blanca con pintas del naranja de Brasita."""
    fur, spot = '#fffaf3', '#ff8c42'
    base(c, fur, None, '#ffb8c6')
    hide = lambda p: smin(frm(p), ears(p), .03)
    wav = lambda p: .012 * np.sin(p[0] * 34 + p[1] * 21) + .010 * np.sin(p[1] * 37 - p[2] * 25)
    spots = lambda p: np.minimum.reduce([ell(p, a, b) for a, b in (((.215, .800, .02), (.165, .205, .27)), ((-.285, .60, .05), (.085, .105, .16)), ((-.075, .845, .03), (.075, .060, .13)), ((.185, .235, -.03), (.095, .105, .15)), ((-.165, .20, .03), (.075, .085, .13)), ((-.02, .36, -.19), (.15, .13, .12)))]) + wav(p)
    c.add(over(hide, spots, .004, .008), spot, 3400, .010, False)
    c.add(over(frm, lambda p: np.maximum(np.maximum(p[1] - .085 - .012 * np.cos(p[0] * 60), -p[2] - .02), np.abs(p[0] - .085) - .07)), spot, 600, .010, False)
    c.add(lambda p: smax(tail(p) - .004, np.abs(p[1] - .235 - .2 * (p[0] - .35)) - .040, .008), spot, 400, .010, False)
    c.add(lambda p: smax(tail(p) - .004, .405 - p[1], .008), spot, 400, .010, False)
    collar(c, '#ff5f8a')
    c.add(lambda p: smax(many([ell(p, (-.020, .362, .212), (.042, .046, .030)), ell(p, (.020, .362, .212), (.042, .046, .030))], .006), -10 + p[1], .001), '#ffab7d', 400, .008)
    c.add(lambda p: leaf(p, (.004, .405, .220), (.075, .440, .222), .022, .012), '#4fae4e', 260, .008)



for i, name in enumerate(CATS):
    c = Figure(name, .36, .78)
    c.group = lambda V, name=name: name + '_cola' if V[:, 2].mean() < -.20 and V[:, 2].max() < .0 else name
    globals()[name](c)
    # La cara: una rejilla pegada al frente, con el dibujo recortado
    w, yc, n = .30, .605, 15
    q = np.linspace(-1, 1, n)
    X, Y = np.meshgrid(q * w, yc + q * w, indexing='ij')
    Z = np.full(X.shape, .6)
    for _ in range(60):
        Z = np.maximum(Z - frm((X, Y, Z)) * .8, 0)
    V = np.stack([X, Y, Z], -1).reshape(-1, 3)
    N = grad(frm, V)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    V = V + N * .012
    ix = lambda i, j: i * n + j
    F = [(ix(a, b), ix(a + 1, b), ix(a + 1, b + 1), ix(a, b + 1)) for a in range(n - 1) for b in range(n - 1) if min(Z[a, b], Z[a + 1, b], Z[a + 1, b + 1], Z[a, b + 1]) > .09]
    uv = [cell(i, ((V[k][0] / w) + 1) / 2, ((V[k][1] - yc) / w + 1) / 2) for f in F for k in f]
    c.put(name, V, F, N, (1, 1, 1), uv)
    c.done({name + '_cola': (0, .11, -.13)})
export()
