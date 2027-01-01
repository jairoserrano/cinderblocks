"""Genera public/models/dragon.glb: Tizón, dragón de guerra. Cuerpo, dos alas y sus brasas por separado. Uso: npm run models -- dragon
Dos patas y las alas por brazos; cuello largo, corona de cuernos y alas rasgadas. Las brasas (ojos, garganta y grietas) van
en blanco: el juego las enciende en rojo cuando ataca y en verde cuando es amigo."""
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
OUT = os.path.join(HERE, '..', '..', 'public', 'models', 'dragon.glb')


class Figure:
    """Suma piezas de un color y las guarda como mallas con el color en los vértices."""
    def __init__(self, name, detail, size):
        self.name, self.detail, self.size, self.groups = name, detail, size, {}

    def add(self, f, col, tris=5000, h=.013, line=True, group=None):
        V, F, N, _, _ = solid(f, 'x', max(60, int(tris * self.detail)), h * 1.25)
        self.put(group(V) if group else self.group(V), V, F, N, srgb(col))

    def put(self, name, V, F, N, col, uv=None):
        self.groups.setdefault(name, []).append((V * self.size, F, N, col, uv))

    def halves(self, group, left, right):
        """Reparte un grupo simétrico en sus dos lados."""
        for side, name in ((1, left), (-1, right)):
            for V, F, N, col, uv in self.groups[group]:
                keep = [f for f in F if np.mean([V[k][0] for k in f]) * side > 0]
                used = sorted({k for f in keep for k in f})
                at = {k: i for i, k in enumerate(used)}
                self.groups.setdefault(name, []).append((V[used], [tuple(at[k] for k in f) for f in keep], N[used], col, uv))
        del self.groups[group]

    def done(self, pivots={}):
        for name, parts in self.groups.items():
            at = np.array(pivots.get(name, (0, 0, 0))) * self.size
            V, N, F, C, UV, off = [], [], [], [], [], 0
            for v, f, n, c, uv in parts:
                V.append(v - at)
                N.append(n)
                F += [tuple(int(i) + off for i in q) for q in f]
                k = sum(len(q) for q in f)
                # Un color para toda la pieza, o uno por vértice
                C += [(*c, 1)] * k if np.ndim(c) == 1 else [(*c[i], 1) for q in f for i in q]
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


def at_path(pts, t):
    """Punto y radio de un camino, con t de 0 a 1 repartido por tramos."""
    t = min(max(t, 0), 1) * (len(pts) - 1)
    i = min(int(t), len(pts) - 2)
    a, b = np.array(pts[i], float), np.array(pts[i + 1], float)
    return a + (b - a) * (t - i)


def slit(p, at, n, up, h, d=0., dx=0., dy=0.):
    """Ojo rasgado: un óvalo aplastado, inclinado hacia el hocico, que mira hacia [n]."""
    q = sym(p)
    n = np.array(n, float)
    at = np.array(at) + n / np.linalg.norm(n) * d
    l = rot_inv([q[i] - at[i] for i in range(3)], frame(up, n))
    return ell((l[0] - dx, l[1] - dy, l[2]), (0, 0, 0), h)


def export():
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT), export_format='GLB', export_yup=True, export_apply=True, export_normals=True,
                              export_texcoords=True, export_materials='EXPORT', export_vertex_color='ACTIVE', export_all_vertex_colors=False,
                              export_animations=False, export_skins=False, export_morph=False)
    print('OK', round(os.path.getsize(OUT) / 1e6, 2), 'MB')


reset()
MAT = bpy.data.materials.new('pintado')
BOX[:] = [2.35, 1.55, 1.75]
WHITE = (3.5 / 4, 1 - 2.5 / 3)   # casilla blanca de la hoja de los gatitos
c = Figure('tizon', .5, 1)
c.group = lambda V: 'tizon'
wing = lambda V: 'alas'
glow = lambda V: 'tizon_brasas'
SKIN, PLATE, HORN, TIP, WING, WING2, BONE, MAW, DARK = '#4f4c69', '#a84843', '#d9c7ad', '#6d5a52', '#b81c38', '#7a1632', '#3b3950', '#4a0d1c', '#15131d'
NECK = [(0, .02, .16, .235), (0, .24, .38, .180), (0, .47, .47, .148), (0, .68, .52, .135), (0, .82, .66, .135)]
TAIL = [(0, -.10, -.24, .185), (0, -.16, -.54, .135), (.04, -.15, -.83, .098), (.12, -.07, -1.09, .070), (.19, .04, -1.32, .047), (.20, .17, -1.52, .026)]


def skull(p):
    """Cuña larga: cráneo bajo, cejas de hueso y hocico con dos bultos en la nariz."""
    q = sym(p)
    top = many([ell(p, (0, .865, .76), (.150, .122, .190)), path(p, [(0, .855, .84, .112), (0, .838, 1.02, .082), (0, .826, 1.21, .058), (0, .806, 1.30, .034)], .05),
                cone(q, (.030, .880, 1.10), (.046, .868, 1.235), .018, .030), cone(q, (.052, .885, 1.20), (.066, .925, 1.13), .016, .004)], .035)
    brow = path(q, [(.050, .935, 1.045, .024), (.112, .965, .900, .040), (.170, .985, .740, .046), (.205, 1.02, .600, .020)], .02)
    cheek = many([ell(q, (.128, .815, .770), (.070, .085, .125)), cone(q, (.150, .800, .740), (.225, .775, .560), .050, .012)], .03)
    return smin(smin(top, brow, .035), cheek, .04)


def jaw(p):
    """Abierta de par en par."""
    q = sym(p)
    j = path(p, [(0, .745, .730, .105), (0, .660, .880, .074), (0, .588, 1.020, .056), (0, .545, 1.130, .040)], .04)
    j = smax(j, -ell(p, (0, .720, 1.02), (.050, .100, .200)), .02)
    return many([j, cone(q, (.105, .715, .720), (.190, .610, .570), .040, .008), cone(p, (0, .545, 1.10), (0, .455, 1.09), .032, .006)], .03)


def trunk(p):
    q = sym(p)
    t = many([ell(p, (0, -.03, .12), (.255, .262, .265)), ell(p, (0, -.07, -.15), (.205, .215, .270)), path(p, NECK, .08), path(p, TAIL, .06)], .10)
    legs = many([ell(q, (.225, -.230, -.090), (.120, .200, .180)), cone(q, (.262, -.340, .040), (.285, -.535, -.090), .078, .050), cone(q, (.285, -.535, -.090), (.292, -.655, .050), .050, .046)], .04)
    toes = many([cone(q, (.292, -.655, .050), (.292 + dx, -.672, z), .042, .030) for dx, z in ((-.075, .165), (0, .200), (.075, .165))] + [cone(q, (.290, -.640, .02), (.290, -.668, -.115), .036, .022)], .02)
    shoulders = ell(q, (.195, .115, .02), (.115, .115, .150))
    return many([t, smin(legs, toes, .02), shoulders], .06)


hide = lambda p: smin(smin(trunk(p), skull(p), .06), jaw(p), .015)
c.add(hide, SKIN, 15000, .0145)
# Boca: por dentro, lengua partida y dos filas de dientes
c.add(lambda p: smax(many([path(p, [(0, .745, .800, .070), (0, .690, .930, .050), (0, .640, 1.04, .034)], .03), ell(p, (0, .775, 1.00), (.066, .024, .190))], .03), -ell(p, (0, .725, 1.10), (.030, .030, .140)), .01), MAW, 900, .010, False)
c.add(lambda p: many([path(p, [(0, .715, .860, .030), (0, .668, 1.02, .028), (0, .672, 1.13, .020)], .02), cone(sym(p), (.004, .672, 1.12), (.034, .700, 1.21), .015, .004)], .01), '#c22a45', 500, .008, False)
UPPER = [(.016, 1.292, .050, .014), (.042, 1.235, .105, .020), (.054, 1.165, .048, .014), (.064, 1.100, .082, .018), (.075, 1.025, .046, .014), (.086, .955, .060, .015), (.096, .885, .036, .013)]
c.add(lambda p: many([cone(sym(p), (x, .792 - (1.26 - z) * .035, z), (x * 1.02, .792 - (1.26 - z) * .035 - l, z + .012), r, .003) for x, z, l, r in UPPER], .003), HORN, 1500, .0085)
LOWER = [(.020, 1.130, .076, .016), (.044, 1.070, .050, .014), (.053, 1.005, .066, .015), (.062, .940, .040, .013), (.072, .880, .048, .013)]
c.add(lambda p: many([cone(sym(p), (x, .590 + (1.13 - z) * .47, z), (x * 1.05, .590 + (1.13 - z) * .47 + l, z + .016), r, .003) for x, z, l, r in LOWER], .003), HORN, 1100, .0085)
# Corona de cuernos: dos grandes hacia atrás y arriba, y dos pares más
HORNS = [[(.095, .955, .660, .058), (.165, 1.070, .500, .050), (.235, 1.165, .300, .040), (.285, 1.300, .110, .026), (.300, 1.450, .000, .006)],
         [(.150, .900, .660, .040), (.265, .960, .500, .031), (.365, 1.000, .320, .020), (.430, 1.070, .170, .005)],
         [(.150, .820, .660, .032), (.255, .815, .500, .023), (.335, .840, .350, .005)]]
c.add(lambda p: many([path(sym(p), h, .02) for h in HORNS], .015), HORN, 2600, .0125)
c.add(lambda p: many([cone(sym(p), HORNS[0][3][:3], HORNS[0][4][:3], .0275, .0075), cone(sym(p), HORNS[1][2][:3], HORNS[1][3][:3], .0215, .0065)], .003), TIP, 500, .0105)


def ridge():
    """Espinas del cuello a la cola. Entre los hombros no hay: ahí se monta."""
    out = [((0, .985 - .01 * i, .74 - .12 * i), (0, 1.075 + .015 * i, .62 - .14 * i), .026) for i in range(2)]
    for t in np.linspace(.98, .16, 9):
        x, y, z, r = at_path(NECK, t)
        back, up = (-.82, .57) if t > .55 else (-.62, .78)
        k = .13 + .05 * math.sin(t * math.pi)
        out.append(((x, y + up * r * .75, z + back * r * .75), (x, y + up * (r + k) - .02, z + back * (r + k) - .05), .036))
    for t in np.linspace(.02, .93, 13):
        x, y, z, r = at_path(TAIL, t)
        k = .125 * (1 - t) + .045
        out.append(((x, y + r * .70, z), (x, y + r + k, z - k * .85), .034 * (1 - t) + .012))
    return out


SPIKES = ridge()
c.add(lambda p: many([cone(p, a, b, r, .004) for a, b, r in SPIKES], .01), TIP, 3000, .0125)
# La punta de la cola: tres cuchillas
c.add(lambda p: many([cone(p, TAIL[-1][:3], (.20 + dx, .17 + dy, -1.52 + dz), .036, .004) for dx, dy, dz in ((0, .15, -.20), (-.17, .05, -.12), (.17, .05, -.12))], .02), HORN, 700, .0115)
# Panza a placas, del cuello a la cola
def belly(p):
    """Franja del vientre: estrecha en el cuello, ancha en el pecho."""
    y = np.clip(p[1], -.4, .8)
    mid = np.interp(y, [-.4, -.1, .02, .24, .47, .68, .8], [.02, .10, .20, .40, .49, .55, .66])
    wide = np.interp(y, [-.35, -.1, .1, .3, .6, .8], [.07, .135, .125, .082, .066, .055])
    return smax(np.abs(p[0]) - wide, mid - p[2], .02)


step = lambda p: np.abs((((p[1] * .92 - p[2] * .30) * 13) % 1) - .5)
c.add(lambda p: smax(smax(trunk(p) - .012, belly(p), .010), .020 - step(p) * .15, .008), PLATE, 4200, .0120, False)
# Garras
c.add(lambda p: many([cone(sym(p), (.292 + dx, -.668, z), (.292 + dx * 1.35, -.708, z + .115), .030, .004) for dx, z in ((-.075, .165), (0, .200), (.075, .165))] + [cone(sym(p), (.290, -.665, -.115), (.290, -.705, -.195), .023, .004)], .004), HORN, 1200, .0105)
# Hombreras de escamas
c.add(lambda p: many([cone(sym(p), (.235, .175 - .075 * i, .085 - .02 * i), (.345, .235 - .085 * i, -.035 - .02 * i), .046, .006) for i in range(3)], .01), BONE, 900, .0125)

# Alas: brazo largo, cuatro dedos y la piel rota entre ellos
SH, EL, WR = (.17, .16, -.02), (.66, .74, -.24), (1.16, 1.03, -.20)
TIPS = [(2.20, .92, -.36), (2.08, .26, -.42), (1.62, -.24, -.40), (1.02, -.40, -.32)]


def zw(x, y):
    return -.02 - .24 * np.clip((x - .17) / .6, 0, 1) - .10 * np.clip((x - 1.2) / 1., 0, 1) - .06 * np.clip((.6 - y) / .9, 0, 1)


def outline(depth, jag):
    pts = [SH[:2], EL[:2], WR[:2]]
    ends = TIPS + [(.30, -.22)]
    for a, b in zip(ends, ends[1:]):
        pts.append(a[:2])
        for u, k in ((.18, .30), (.32, .72), (.40, .60), (.52, 1.), (.66, .66), (.74, .82), (.88, .22)):
            m = np.array([a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u])
            pts.append(tuple(m + (np.array(WR[:2]) - m) * (depth * k + jag * (.5 if int(u * 100) % 4 == 0 else -.2))))
    return pts + [(.30, -.22), (.17, -.10)]


EDGE = outline(.27, .05)
HOLES = [(1.62, .50, .050, .105, .5), (1.40, .14, .036, .080, -.3), (1.02, .02, .030, .085, .1), (1.86, .66, .028, .060, 1.1), (1.20, .30, .022, .050, .3)]


def sheet(p, pts, thick, holes=True):
    q = sym(p)
    d = poly2(q[0], q[1], pts)
    if holes:
        for x, y, a, b, r in HOLES:
            u, v = q[0] - x, q[1] - y
            u, v = u * math.cos(r) + v * math.sin(r), -u * math.sin(r) + v * math.cos(r)
            d = np.maximum(d, -(np.sqrt((u / a) ** 2 + (v / b) ** 2) - 1) * min(a, b))
    return smax(d, np.abs(q[2] - zw(q[0], q[1])) - thick, .008) * .8


c.add(lambda p: sheet(p, EDGE, .012), WING, 6400, .0145, group=wing)
# Más oscura hacia el cuerpo, como quemada
c.add(lambda p: sheet(p, [SH[:2], EL[:2], WR[:2], (1.30, .44), (.98, .10), (.60, -.04), (.17, -.08)], .0165, False), WING2, 2000, .0145, False, group=wing)


def bones(p):
    q = sym(p)
    z = lambda t: (t[0], t[1], float(zw(t[0], t[1])))
    d = [cone(q, SH, z(EL), .082, .056), cone(q, z(EL), z(WR), .056, .048), ell(q, z(EL), (.072, .072, .062))]
    return many(d + [cone(q, z(WR), z(t), .038, .008) for t in TIPS] + [cone(q, z(EL), (.42, -.10, float(zw(.42, -.10))), .034, .008)], .02)


c.add(bones, BONE, 3600, .0140, group=wing)
z = lambda t: (t[0], t[1], float(zw(t[0], t[1])))
c.add(lambda p: many([path(sym(p), [(*z(WR), .046), (1.20, 1.18, -.13, .034), (1.13, 1.30, -.04, .005)], .01), cone(sym(p), z(EL), (.60, .90, -.34), .044, .005)] + [cone(sym(p), z(t), (t[0] * 1.045, t[1] - .035, float(zw(t[0], t[1])) + .01), .016, .003) for t in TIPS], .004), HORN, 1100, .0110, group=wing)

# Ojos rasgados bajo la ceja: la cuenca, el brillo y la pupila
EYE_AT, EYE_N, EYE_UP = (.112, .905, .880), (.80, .16, .52), (-.18, 1, .34)
c.add(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.078, .046, .036)), DARK, 400, .008, False)
c.add(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.064, .034, .034), .010), '#ffffff', 400, .0065, False, group=glow)
c.add(lambda p: slit(p, EYE_AT, EYE_N, EYE_UP, (.0095, .031, .030), .0185), DARK, 200, .005, False)
# Garganta encendida y grietas de brasa por el cuello y el pecho
c.add(lambda p: ell(p, (0, .745, .815), (.050, .040, .060)), '#ffffff', 200, .008, False, group=glow)


def cracks(p):
    """Rayos que se parten; la distancia se mide de lado, así siguen la piel."""
    q = sym(p)
    lines = [[(.30, .42), (.235, .375), (.22, .43), (.13, .35), (.09, .375), (.00, .27), (-.05, .285), (-.13, .19)], [(.13, .35), (.115, .25), (.05, .20), (.06, .12)], [(.00, .27), (-.045, .17), (-.02, .09)],
             [(.56, .53), (.50, .475), (.47, .52), (.39, .44)], [(.50, .475), (.46, .42)], [(-.08, .02), (-.03, -.06), (-.07, -.12), (-.02, -.20)], [(-.03, -.06), (.04, -.08)]]
    d = None
    for l in lines:
        for i, (a, b) in enumerate(zip(l, l[1:])):
            t = np.clip(((q[1] - a[0]) * (b[0] - a[0]) + (q[2] - a[1]) * (b[1] - a[1])) / ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2), 0, 1)
            wide = .0135 * (1 - .65 * (i + t) / (len(l) - 1)) + .002
            e = np.hypot(q[1] - a[0] - t * (b[0] - a[0]), q[2] - a[1] - t * (b[1] - a[1])) - wide
            d = e if d is None else np.minimum(d, e)
    return smax(smax(d, np.abs(trunk(p)) - .008, .003), .09 - q[0], .003) * .8


c.add(cracks, '#ffffff', 1800, .0080, False, group=glow)

c.halves('alas', 'ala_L', 'ala_R')
c.done({'ala_L': SH, 'ala_R': (-SH[0], *SH[1:])})
export()
