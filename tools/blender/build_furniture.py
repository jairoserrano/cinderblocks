"""Genera public/models/furniture.glb y public/thumbs/<id>.webp. Uso: npm run models -- furniture
Coordenadas del juego (Y arriba, frente +Z); al final se pasa a Blender (Z arriba, frente -Y).
Un nodo raíz por mueble; las partes móviles son hijos '<id>__<parte>' con el origen en su bisagra.
El prefijo del color elige material: t: Tint (gris = matiz), u: TintGlow, g: Glow, m: Gloss, a: Glass, w: Water, s: Screen.
Variables de entorno: THUMBS=0 (sin miniaturas) o THUMBS=id,id (solo esas)."""
import bpy, bmesh, math, os, random, re
from mathutils import Matrix, Vector, Euler

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'public', 'models', 'furniture.glb')
THUMBS = os.path.join(ROOT, 'public', 'thumbs')
R = math.radians
RAINBOW = ['#ff5a6e', '#ff9440', '#ffd23f', '#7fdc5a', '#35cfd0', '#4b8dff', '#a06bff']
CATALOG = {}
with open(os.path.join(ROOT, 'src', 'data', 'build.ts'), encoding='utf8') as fh:
    for m in re.finditer(r"^\s*f\('(\w+)', '[^']*', '\w+', \[([\d., ]+)\], '(#\w{6})'(.*)$", fh.read(), re.M):
        CATALOG[m[1]] = ([float(v) for v in m[2].split(',')], m[3], "mount: 'wall'" in m[4])

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
KINDS = {'c': 'Color', 't': 'Tint', 'u': 'TintGlow', 'g': 'Glow', 'm': 'Gloss', 'a': 'Glass', 'w': 'Water', 's': 'Screen'}
MATS = {k: bpy.data.materials.new(n) for k, n in KINDS.items()}
ORDER = list(KINDS)

T, T2, T3 = 't:#ffffff', 't:#dedede', 't:#b4b4b4'
WHITE, CREAM, WOOD, WOOD2, WOODL = '#ffffff', '#fff3df', '#b9793f', '#8a5630', '#e0ae74'
DARK, INK = '#3a3f5c', '#23263a'
METAL, GOLD, MIRROR = 'm:#cfd6e6', 'm:#ffcf3a', 'm:#bfe9ff'
PINK, YELLOW, MINT, BLUE, RED, VIOLET, ORANGE, LEAF, LEAF2 = '#ff6fb5', '#ffd23f', '#2ed3c6', '#3aa0ff', '#ff4d5e', '#8c5bff', '#ff9440', '#3fae52', '#6fd05c'


def lin(h):
    v = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return Vector([c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in v])


def split(c):
    return (c[0], c[2:]) if c[1] == ':' else ('c', c)


class Piece:
    def __init__(self, id, angle=50):
        self.id, self.angle, self.nodes = id, angle, {}
        self.node('')

    def node(self, name, pivot=(0, 0, 0)):
        """Las piezas siguientes van a este nodo, aún en coordenadas del mueble."""
        if name not in self.nodes:
            bm = bmesh.new()
            self.nodes[name] = (bm, bm.loops.layers.float_color.new('Color'), Vector(pivot))
        self.bm, self.col, _ = self.nodes[name]

    def add(self, bm, color, at, rot=(0, 0, 0), shade=.82, top=None):
        kind, color = split(color)
        if top:
            top = split(top)[1]
        ys = [v.co.y for v in bm.verts]
        lo, hi = min(ys), max(ys)
        c1, c0 = lin(top or color), lin(color) * shade
        M = Matrix.Translation(at) @ Euler([R(a) for a in rot], 'ZXY').to_matrix().to_4x4()
        vs = {v: self.bm.verts.new(M @ v.co) for v in bm.verts}
        for f in bm.faces:
            nf = self.bm.faces.new([vs[v] for v in f.verts])
            nf.smooth = True
            nf.material_index = ORDER.index(kind)
            for l, s in zip(nf.loops, f.loops):
                c = c0.lerp(c1, (s.vert.co.y - lo) / max(1e-6, hi - lo))
                l[self.col] = (c.x, c.y, c.z, 1)
        bm.free()

    def box(self, size, at, color, bevel=.02, seg=1, rot=(0, 0, 0), center=False, taper=1, **k):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            t = taper if v.co.y > 0 else 1
            v.co = Vector((v.co.x * size[0] * t, (v.co.y + (0 if center else .5)) * size[1], v.co.z * size[2] * t))
        if bevel:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * .49), segments=seg, profile=.5, affect='EDGES', clamp_overlap=True)
        self.add(bm, color, at, rot, **k)

    def puff(self, size, at, color, seg=3, r=.42, **k):
        """Cojín: caja muy redondeada centrada en at."""
        self.box(size, at, color, bevel=min(size) * r, seg=seg, center=True, **k)

    def loft(self, prof, at, color, n=16, e=2, rot=(0, 0, 0), **k):
        """Anillos (rx, rz, y[, cx, cz]) de superelipse; e=2 círculo, e=5 rectángulo redondeado."""
        bm = bmesh.new()
        rows = []
        for q in prof:
            rx, rz, y = q[:3]
            cx, cz = q[3:] or (0, 0)
            row = []
            for i in range(n):
                a = 2 * math.pi * (i + .5) / n
                c, s = math.cos(a), math.sin(a)
                row.append(bm.verts.new((cx + math.copysign(abs(c) ** (2 / e), c) * rx, y, cz + math.copysign(abs(s) ** (2 / e), s) * rz)))
            rows.append(row)
        for u, v in zip(rows, rows[1:]):
            for i in range(n):
                j = (i + 1) % n
                bm.faces.new((u[i], v[i], v[j], u[j]))
        bm.faces.new(rows[0])
        bm.faces.new(rows[-1][::-1])
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.add(bm, color, at, rot, **k)

    def lathe(self, prof, at, color, n=16, **k):
        self.loft([(r, r, y) for r, y in prof], at, color, n=n, **k)

    def cyl(self, r1, r2, h, at, color, n=12, bevel=0, **k):
        b = min(bevel, h * .45, max(r1, r2) * .9)
        self.lathe([(r1, 0), (r2, h)] if not b else [(max(0, r1 - b), 0), (r1, b), (r2, h - b), (max(0, r2 - b), h)], at, color, n=n, **k)

    def ball(self, r, at, color, scale=(1, 1, 1), sub=2, **k):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
        for v in bm.verts:
            v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
        self.add(bm, color, at, **k)

    def ring(self, rx, rz, t, at, color, n=20, e=2, m=6, **k):
        """Toro: anillo de radio rx,rz y grosor t en el plano XZ."""
        prof = [(rx + math.cos(R(a)) * t, rz + math.cos(R(a)) * t, math.sin(R(a)) * t) for a in range(0, 360, 360 // m)]
        bm = bmesh.new()
        rows = []
        for qx, qz, y in prof:
            row = []
            for i in range(n):
                a = 2 * math.pi * (i + .5) / n
                c, s = math.cos(a), math.sin(a)
                row.append(bm.verts.new((math.copysign(abs(c) ** (2 / e), c) * qx, y, math.copysign(abs(s) ** (2 / e), s) * qz)))
            rows.append(row)
        for u, v in zip(rows, rows[1:] + rows[:1]):
            for i in range(n):
                j = (i + 1) % n
                bm.faces.new((u[i], v[i], v[j], u[j]))
        self.add(bm, color, at, **k)

    def ext(self, pts, depth, at, color, bevel=0, **k):
        """Extruye un polígono XY (antihorario) centrado en Z."""
        bm = bmesh.new()
        a = [bm.verts.new((x, y, -depth / 2)) for x, y in pts]
        b = [bm.verts.new((x, y, depth / 2)) for x, y in pts]
        n = len(pts)
        bm.faces.new(a[::-1])
        bm.faces.new(b)
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        if bevel:
            es = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
            bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=1, profile=.5, affect='EDGES', clamp_overlap=True)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        self.add(bm, color, at, **k)

    def leaf(self, length, width, at, color, rot=(0, 0, 0), bend=50, top=None, seg=4):
        """Hoja arqueada que nace en at y apunta hacia +Z local, con nervio hundido."""
        bm = bmesh.new()
        y = z = 0
        up, dn = [], []
        for i in range(seg + 1):
            t = i / seg
            w = width / 2 * math.sin(math.pi * min(.97, .1 + t * .88)) ** .8
            up.append([bm.verts.new((x, yy, z)) for x, yy in ((-w, y + w * .35), (0, y), (w, y + w * .35))])
            dn.append([bm.verts.new((x, yy - .012, z)) for x, yy in ((-w, y + w * .35), (0, y), (w, y + w * .35))])
            a = R(bend * t)
            y -= math.sin(a) * length / seg
            z += math.cos(a) * length / seg
        for i in range(seg):
            for j in range(2):
                bm.faces.new((up[i][j], up[i + 1][j], up[i + 1][j + 1], up[i][j + 1]))
                bm.faces.new((dn[i][j + 1], dn[i + 1][j + 1], dn[i + 1][j], dn[i][j]))
        self.add(bm, color, at, rot=rot, shade=.8, top=top)

    def tube(self, pts, r, color, n=8, **k):
        """Tubo recto por tramos entre puntos."""
        for a, b in zip(pts, pts[1:]):
            a, b = Vector(a), Vector(b)
            d = b - a
            e = Vector((0, 1, 0)).rotation_difference(d).to_matrix().to_euler('ZXY')
            self.cyl(r, r, d.length, a, color, n=n, rot=[math.degrees(v) for v in e], **{'shade': .95, **k})
        for q in pts[1:-1]:
            self.ball(r * 1.02, q, color, sub=1, shade=.95)

    def done(self):
        size, _, wall = CATALOG[self.id]
        lo, hi, tris, root = Vector((9, 9, 9)), Vector((-9, -9, -9)), 0, None
        for name, (bm, _, pivot) in self.nodes.items():
            for v in bm.verts:
                lo = Vector(map(min, lo, v.co))
                hi = Vector(map(max, hi, v.co))
            bmesh.ops.transform(bm, matrix=Matrix.Rotation(R(90), 4, 'X') @ Matrix.Translation(-pivot), verts=bm.verts)
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
            used = sorted({f.material_index for f in bm.faces})
            for f in bm.faces:
                f.material_index = used.index(f.material_index)
            full = f'{self.id}__{name}' if name else self.id
            me = bpy.data.meshes.new('m_' + full)
            bm.to_mesh(me)
            bm.free()
            me.set_sharp_from_angle(angle=R(self.angle))
            me.color_attributes.active_color_index = 0
            me.color_attributes.render_color_index = 0
            for i in used:
                me.materials.append(MATS[ORDER[i]])
            ob = bpy.data.objects.new(full, me)
            bpy.context.scene.collection.objects.link(ob)
            ob.modifiers.new('wn', 'WEIGHTED_NORMAL').keep_sharp = True
            if root:
                ob.parent = root
                ob.location = (pivot.x, -pivot.z, pivot.y)
            else:
                root = ob
            me.calc_loop_triangles()
            tris += len(me.loop_triangles)
        w, h, d = size
        tol = .012
        bad = lo.x < -w / 2 - tol or hi.x > w / 2 + tol or lo.z < -d / 2 - tol or hi.z > d / 2 + tol or hi.y > h + tol or lo.y < -tol
        small = hi.y < h * .85 or (wall and abs(lo.z + d / 2) > .01)
        print('MUEBLE %-15s tris %5d nodos %d x[%.2f %.2f] y[%.2f %.2f] z[%.2f %.2f]%s' % (self.id, tris, len(self.nodes), lo.x, hi.x, lo.y, hi.y, lo.z, hi.z, ' <<< FUERA' if bad else ' < corto' if small else ''))
        MADE.append(self.id)


MADE = []


def star(r, inner=.52, n=5):
    return [(math.sin(math.pi * i / n) * (r if i % 2 == 0 else r * inner), math.cos(math.pi * i / n) * (r if i % 2 == 0 else r * inner)) for i in range(2 * n)][::-1]


def heart(s, n=18):
    pts = []
    for i in range(n):
        a = 2 * math.pi * (i + .5) / n
        pts.append((-.0625 * 16 * math.sin(a) ** 3 * s, .0625 * (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)) * s))
    return pts


def disc(r, n=14, sx=1, sy=1):
    return [(math.cos(2 * math.pi * i / n) * r * sx, math.sin(2 * math.pi * i / n) * r * sy) for i in range(n)]


def flower(p, at, r, col, rot=(0, 0, 0), eye=YELLOW):
    M = Euler([R(a) for a in rot], 'ZXY').to_matrix()
    for k in range(6):
        q = M @ Vector((math.sin(R(k * 60)) * r * .62, 0, math.cos(R(k * 60)) * r * .62))
        p.ball(r * .42, Vector(at) + q, col, scale=(1, .4, 1), sub=1, rot=rot, shade=.9)
    p.ball(r * .34, Vector(at) + M @ Vector((0, r * .1, 0)), eye, scale=(1, .6, 1), sub=1, rot=rot)


def legs(p, x, z, h, color, w=.07, taper=1.25, y=0):
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((w, h, w), (sx * x, y, sz * z), color, bevel=.012, taper=taper)


# ================================================================ sala
p = Piece('door')
FR = '#fff3df'
for s in (-1, 1):
    p.box((.07, 2, .36), (s * .465, 0, 0), FR, bevel=.015)
    p.box((.1, .16, .4), (s * .448, 0, 0), '#e8d3b4', bevel=.015)
p.box((1, .07, .36), (0, 1.93, 0), FR, bevel=.015)
p.ext(star(.05), .39, (0, 1.96, 0), GOLD, bevel=.005)
p.box((.86, .015, .36), (0, 0, 0), '#cfa36c', bevel=0)
p.node('leaf', (-.42, 0, 0))
p.box((.84, 1.895, .08), (0, .02, 0), T, bevel=.015)
for s in (-1, 1):
    r = (0, 0 if s > 0 else 180, 0)
    p.box((.62, .62, .02), (0, .16, s * .038), T3, bevel=.008)
    p.box((.52, .52, .035), (0, .21, s * .042), T, bevel=.015)
    p.box((.62, .22, .02), (0, .88, s * .038), T3, bevel=.008)
    p.box((.52, .13, .035), (0, .925, s * .042), T, bevel=.015)
    p.ring(.2, .2, .03, (0, 1.5, s * .045), FR, n=20, rot=(90, 0, 0))
    p.ext(disc(.19, 20), .02, (0, 1.5, s * .038), '#7fd4ff', top='#d9f6ff')
    p.box((.03, .36, .03), (0, 1.32, s * .05), FR, bevel=0)
    p.box((.36, .03, .03), (0, 1.485, s * .05), FR, bevel=0)
    p.cyl(.05, .05, .015, (.33, .99, s * .04), GOLD, n=12, rot=(90 * s, 0, 0))
    p.ball(.042, (.33, .99, s * .09), GOLD, sub=2)
for y in (.3, 1.6):
    p.cyl(.02, .02, .12, (-.42, y, .045), METAL, n=8)
p.done()

p = Piece('sofa')
p.box((1.8, .2, .84), (0, .1, -.02), T2, bevel=.05, seg=2)
p.puff((1.62, .74, .3), (0, .6, -.33), T2, r=.4)
for s in (-1, 1):
    p.puff((.27, .56, .92), (s * .865, .36, .02), T, r=.45)
    p.puff((.76, .23, .7), (s * .375, .375, .08), T, r=.36)
    p.puff((.74, .44, .2), (s * .37, .72, -.22), T, r=.4, rot=(-8, 0, 0))
    p.ball(.025, (s * .37, .72, -.115), T3, sub=1)
    for z in (-.36, .34):
        p.cyl(.045, .06, .13, (s * .82, 0, z), WOOD, n=8)
    p.cyl(.075, .075, .02, (s * .865, .5, .47), T2, n=14, rot=(90, 0, 0))
p.puff((.34, .34, .14), (-.52, .62, -.04), YELLOW, rot=(-18, 18, 8), r=.45)
p.puff((.32, .32, .13), (.55, .61, -.04), WHITE, rot=(-18, -16, -10), r=.45)
p.ext(heart(.09), .02, (.535, .625, .035), PINK, bevel=.005, rot=(-18, -16, -10))
p.done()

p = Piece('armchair')
p.box((.84, .2, .8), (0, .1, 0), T2, bevel=.05, seg=2)
p.puff((.8, .8, .28), (0, .6, -.33), T2, r=.46)
p.puff((.56, .54, .16), (0, .72, -.2), T, r=.45, rot=(-8, 0, 0))
for s in (-1, 1):
    p.puff((.22, .5, .86), (s * .385, .36, .03), T, r=.46)
    p.cyl(.06, .06, .02, (s * .385, .48, .45), T2, n=12, rot=(90, 0, 0))
    for z in (-.34, .34):
        p.cyl(.03, .05, .13, (s * .34, 0, z), WOOD, n=8)
    for y in (.62, .8):
        p.ball(.02, (s * .12, y, -.105 - (y - .62) * .14), T3, sub=1)
p.puff((.56, .2, .66), (0, .385, .1), T, r=.38)
p.puff((.32, .3, .13), (.06, .62, -.03), CREAM, rot=(-16, -10, 6), r=.45)
p.ext(star(.09), .02, (.055, .625, .045), ORANGE, bevel=.005, rot=(-16, -10, 6))
p.done()

p = Piece('coffee_table')
p.loft([(.72, .47, 0), (.75, .5, .025), (.75, .5, .05), (.73, .48, .07)], (0, .43, 0), T, n=32, e=4, shade=.9)
legs(p, .56, .34, .44, T2, w=.08)
p.box((1.1, .035, .66), (0, .15, 0), T2, bevel=.012)
for i, (c, w) in enumerate(((BLUE, .32), (YELLOW, .29), (PINK, .26))):
    p.box((w, .045, .22), (-.28, .185 + i * .045, .06), c, bevel=.008, rot=(0, i * 9 - 6, 0))
    p.box((w - .02, .03, .2), (-.273, .1925 + i * .045, .066), CREAM, bevel=0, rot=(0, i * 9 - 6, 0))
p.lathe([(.09, 0), (.13, .06), (.14, .12), (.12, .12), (.1, .05), (0, .05)], (.26, .185, .08), MINT, n=14)
for i in range(5):
    p.ball(.04, (.26 + math.sin(i * 1.3) * .06, .28, .08 + math.cos(i * 1.3) * .06), RAINBOW[i], sub=1)
p.done()

p = Piece('tv')
p.box((1.96, .36, .46), (0, .08, 0), T, bevel=.025)
p.box((2, .05, .5), (0, .43, 0), T2, bevel=.018)
for s in (-1, 1):
    p.box((.56, .27, .02), (s * .64, .125, .23), T2, bevel=.01)
    p.box((.16, .025, .03), (s * .64, .33, .245), GOLD, bevel=.008)
    for z in (-.16, .16):
        p.cyl(.03, .04, .09, (s * .84, 0, z), WOOD, n=8)
p.box((.62, .28, .02), (0, .12, .225), INK, bevel=.006)
p.box((.34, .07, .16), (-.08, .13, .16), WHITE, bevel=.015)
p.box((.05, .02, .01), (.03, .155, .243), 'c:#35cfd0', bevel=0)
for i, c in enumerate((RED, YELLOW, BLUE, MINT, VIOLET)):
    p.box((.022, .16, .12), (.16 + i * .026, .13, .16), c, bevel=.004)
p.box((.56, .03, .26), (0, .48, 0), DARK, bevel=.012)
p.box((.12, .12, .06), (0, .49, -.03), DARK, bevel=.01)
p.box((1.6, .93, .07), (0, .565, -.02), INK, bevel=.022, seg=2)
p.box((1.5, .82, .012), (0, .625, .012), 's:#ffffff', bevel=0)
p.box((.1, .012, .01), (0, .588, .017), METAL, bevel=0)
for s in (-1, 1):
    p.box((.13, .4, .15), (s * .9, .48, -.02), DARK, bevel=.02)
    for y, r in ((.58, .05), (.74, .035)):
        p.ring(r, r, .008, (s * .9, y, .056), METAL, n=14, m=4, rot=(90, 0, 0))
        p.cyl(r * .7, r * .3, .012, (s * .9, y, .052), '#5b6275', n=12, rot=(90, 0, 0))
p.done()

random.seed(11)
p = Piece('bookshelf')
p.box((.94, 1.9, .04), (0, .05, -.22), T3, bevel=0)
for s in (-1, 1):
    p.box((.06, 1.96, .46), (s * .455, 0, -.01), T, bevel=.012)
p.box((1, .06, .5), (0, 1.94, 0), T2, bevel=.015)
p.box((.9, .1, .42), (0, 0, -.01), T2, bevel=.01)
LV = [.1, .47, .84, 1.21, 1.58]
for y in LV:
    p.box((.86, .035, .42), (0, y - .02, -.01), T, bevel=.006)
COLS = [RED, ORANGE, YELLOW, MINT, BLUE, VIOLET, PINK, '#8ddb4f', '#5b6cf0', '#ffb3d1']


def books(p, x0, x1, y, zc=.0, hmax=.3):
    x = x0
    k = random.randrange(10)
    while x < x1 - .03:
        w, h = random.uniform(.035, .065), random.uniform(.2, hmax)
        w = min(w, x1 - x)
        c = COLS[k % 10]
        p.box((w - .003, h, .26), (x + w / 2, y, zc), c, bevel=.006, shade=.85)
        p.box((w * .99, .02, .262), (x + w / 2, y + h * .7, zc), CREAM if k % 2 else GOLD, bevel=0)
        x += w
        k += 3


books(p, -.42, .1, LV[0], .04)
books(p, -.05, .42, LV[1], .04)
books(p, -.42, -.12, LV[2], .04)
books(p, .16, .42, LV[2], .04)
books(p, -.42, .2, LV[3], .04)
books(p, .05, .42, LV[4], .04)
p.box((.24, .2, .2), (.28, LV[0] + .015, .06), MINT, bevel=.02)  # cesta
p.ball(.08, (.28, LV[0] + .24, .06), PINK, sub=2)
p.cyl(.07, .05, .03, (-.26, LV[1] + .015, .05), GOLD, n=12)  # globo terráqueo
p.ball(.1, (-.26, LV[1] + .16, .05), '#4fb4ff', sub=2)
for a, b, r in ((20, 20, .06), (100, -10, .05), (220, 30, .055), (-40, -30, .045)):
    q = Vector((math.sin(R(a)) * math.cos(R(b)), math.sin(R(b)), math.cos(R(a)) * math.cos(R(b)))) * .07
    p.ball(r, (-.26 + q.x, LV[1] + .16 + q.y, .05 + q.z), LEAF2, sub=1)
p.cyl(.05, .065, .09, (.02, LV[2] + .015, .06), WHITE, n=12)  # maceta
for a in range(0, 360, 60):
    p.leaf(.12, .06, (.02, LV[2] + .1, .06), LEAF, rot=(-60, a, 0), bend=60, top=LEAF2, seg=3)
p.box((.14, .13, .1), (.31, LV[3] + .015, .06), '#9fb0d0', bevel=.02)  # robot
p.box((.11, .09, .09), (.31, LV[3] + .15, .06), '#c7d3ea', bevel=.02)
for s in (-1, 1):
    p.ball(.016, (.31 + s * .025, LV[3] + .2, .105), INK, sub=1)
    p.box((.03, .1, .04), (.31 + s * .09, LV[3] + .03, .06), RED, bevel=.008)
p.ball(.02, (.31, LV[3] + .265, .06), RED, sub=1)
p.ext(star(.12), .04, (-.22, LV[4] + .125, .05), GOLD, bevel=.01)
p.box((.16, .03, .1), (-.22, LV[4] + .015, .05), WOOD2, bevel=.008)
p.done()

p = Piece('fireplace')
p.box((2, .1, 1), (0, 0, 0), T3, bevel=.03)
for s in (-1, 1):
    p.box((.5, 1.12, .72), (s * .7, .09, -.12), T, bevel=.03)
    for i, (y, h) in enumerate(((.18, .16), (.4, .14), (.6, .16), (.82, .14))):
        for j in range(2):
            p.box((.2, h, .04), (s * .7 + (j - .5) * .23 + (.03 if i % 2 else -.03), y, .245), T2 if (i + j) % 2 else T3, bevel=.015)
p.box((1, .36, .72), (0, .85, -.12), T, bevel=.03)
for i in range(5):  # dovelas
    a = (i - 2) * 15
    p.box((.17, .24, .05), (math.sin(R(a)) * .62, .3 + math.cos(R(a)) * .56, .245), T2 if i % 2 else T3, bevel=.015, rot=(0, 0, -a))
p.box((.94, .78, .05), (0, .09, -.42), '#3b3040', bevel=0)
for s in (-1, 1):
    p.box((.02, .78, .6), (s * .455, .09, -.15), '#4a3c4c', bevel=0)
p.box((.92, .02, .62), (0, .09, -.15), '#4a3c4c', bevel=0)
p.box((1.96, .11, .84), (0, 1.2, -.07), WOOD, bevel=.025)
p.box((1.3, .7, .56), (0, 1.3, -.2), T, bevel=.03, taper=.86)
for x, y in ((-.36, 1.42), (.3, 1.5), (-.1, 1.68), (.36, 1.76), (-.38, 1.8)):
    p.box((.22, .1, .04), (x, y, .085 - (y - 1.3) * .07), T2, bevel=.015, rot=(-3, 0, 0))
p.ext(star(.13), .05, (0, 1.6, .09), GOLD, bevel=.012)
for i, (a, y, z) in enumerate(((8, .2, -.1), (-10, .2, -.24), (4, .31, -.17))):  # leña
    p.cyl(.065, .065, .6, (-.3, y, z), WOOD2, n=9, rot=(0, a, -90))
    for s in (-1, 1):
        q = Vector((s * .3 * math.cos(R(a)), 0, -s * .3 * math.sin(R(a))))
        p.cyl(.05, .05, .012, (-.3 + .3 * math.cos(R(a)) + q.x, y, z - .3 * math.sin(R(a)) + q.z), WOODL, n=9, rot=(0, a, -90 * s))
for i in range(7):
    p.box((.025, .09, .025), (-.42 + i * .14, .1, .16), DARK, bevel=0)
p.box((.9, .025, .035), (0, .19, .16), DARK, bevel=.006)
for i, c in enumerate((RED, MINT)):  # medias colgadas
    x = (-.72, .72)[i]
    p.box((.12, .24, .05), (x, .98, .29), c, bevel=.02)
    p.box((.2, .1, .05), (x + .04, .9, .29), c, bevel=.025)
    p.box((.14, .06, .06), (x, 1.18, .29), WHITE, bevel=.02)
p.box((.2, .24, .03), (-.78, 1.31, .12), GOLD, bevel=.01, rot=(-8, 0, 0))
p.box((.15, .19, .03), (-.78, 1.335, .13), '#aee6ff', bevel=0, rot=(-8, 0, 0))
p.ball(.045, (-.78, 1.41, .135), YELLOW, scale=(1, 1, .3), sub=1)
for x, h in ((.74, .16), (.86, .11)):
    p.cyl(.035, .035, h, (x, 1.31, .1), CREAM, n=10)
    p.ball(.02, (x, 1.33 + h, .1), ORANGE, scale=(1, 1.6, 1), sub=1)
p.node('fire', (0, .22, -.13))
for x, z, h, r, c, c2 in ((0, -.17, .56, .16, 'g:#ff5510', '#ff8a14'), (-.2, -.13, .4, .12, 'g:#ff5510', '#ff8a14'), (.2, -.14, .44, .12, 'g:#ff5510', '#ff8a14'), (-.08, -.03, .36, .1, 'g:#ffa012', '#ffc821'), (.1, -.04, .32, .09, 'g:#ffa012', '#ffc821'), (0, .03, .22, .06, 'g:#fff0a0', '#fffbe0')):
    p.lathe([(r * .5, 0), (r, h * .22), (r * .72, h * .5), (r * .28, h * .8), (0, h)], (x, .24, z), c, n=8, shade=1, top=c2)
p.done()

p = Piece('piano')
p.box((1.48, 1.08, .4), (0, .06, -.29), T, bevel=.025)
p.box((1.5, .05, .46), (0, 1.13, -.27), T2, bevel=.018)
p.box((1.5, .06, .06), (0, 0, -.1), T2, bevel=.01)
p.box((1.46, .08, .36), (0, .6, .05), T, bevel=.02)
for s in (-1, 1):
    p.box((.07, .2, .36), (s * .7, .6, .05), T, bevel=.02)
    p.box((.08, .62, .1), (s * .69, 0, .16), T2, bevel=.018)
    p.cyl(.035, .03, .022, (s * .6, 1.178, -.27), GOLD, n=10)
    p.box((.5, .22, .02), (s * .4, .88, -.085), T3, bevel=.008)
N = 15
kw = 1.31 / N
for i in range(N):
    p.box((kw - .006, .035, .25), (-.655 + kw * (i + .5), .67, .09), 'm:#fffdf6', bevel=.006, shade=.9)
    if i < N - 1 and i % 7 not in (2, 6):
        p.box((kw * .5, .03, .15), (-.655 + kw * (i + 1), .7, .04), 'm:#23263a', bevel=.006)
p.box((1.32, .012, .03), (0, .705, -.035), RED, bevel=0)
p.box((.5, .02, .08), (0, .85, -.06), T2, bevel=.006)
for s in (-1, 1):
    p.box((.2, .25, .012), (s * .102, .865, -.05), WHITE, bevel=0, rot=(-9, 0, 0), shade=.97)
    for k in range(4):
        p.box((.15, .008, .004), (s * .102, .91 + k * .045, -.05 - k * .007), INK, bevel=0, rot=(-9, 0, 0))
        p.ball(.011, (s * .102 + (-.05 + k * .033), .92 + (k * 7 % 4) * .045, -.044 - (k * 7 % 4) * .007), INK, sub=1)
for s in (-1, 0, 1):
    p.box((.045, .015, .1), (s * .08, .06, -.04), GOLD, bevel=.005)
p.cyl(.17, .17, .1, (0, .38, .32), RED, n=20, bevel=.035)
p.cyl(.15, .15, .03, (0, .36, .32), T2, n=16)
p.cyl(.04, .03, .3, (0, .08, .32), GOLD, n=10)
for a in (0, 90, 180, 270):
    p.box((.04, .05, .15), (math.sin(R(a)) * .08, .02, .32 + math.cos(R(a)) * .08), T2, bevel=.01, rot=(0, a, 0))
for i, c in enumerate(('g:#ff6fb5', 'g:#ffd23f', 'g:#2ed3c6')):  # notas que suben al tocar
    x = -.42 + i * .42
    p.node(f'note{i + 1}', (x, .85, .05))
    p.ball(.05, (x, .85, .05), c, scale=(1.2, .85, .7), rot=(0, 0, 20), shade=.9)
    p.box((.018, .2, .018), (x + .045, .86, .05), c, bevel=0, shade=1)
    p.box((.08, .035, .018), (x + .08, 1.03, .05), c, bevel=0, rot=(0, 0, -25), shade=1)
p.done()

p = Piece('floor_lamp')
p.lathe([(.18, 0), (.2, .02), (.19, .05), (.06, .08), (.03, .13)], (0, 0, 0), WOOD, n=20)
p.cyl(.022, .022, 1.3, (0, .1, 0), GOLD, n=10)
p.ball(.045, (0, .75, 0), GOLD, sub=1)
p.ball(.07, (0, 1.5, 0), 'g:#fff3c0', sub=2, shade=1)
p.lathe([(.25, 0), (.18, .4), (.165, .4), (.235, 0)], (0, 1.36, 0), 'u:#ffffff', n=20, shade=.92)
p.lathe([(.252, 0), (.247, .03), (.23, .03), (.23, 0)], (0, 1.355, 0), WHITE, n=20)
p.lathe([(.188, 0), (.183, .025), (.16, .025), (.16, 0)], (0, 1.74, 0), WHITE, n=20)
p.box((.32, .012, .02), (0, 1.74, 0), GOLD, bevel=0)
p.ball(.025, (0, 1.775, 0), GOLD, sub=1)
p.cyl(.005, .005, .2, (.12, 1.17, 0), GOLD, n=5)
p.ball(.018, (.12, 1.16, 0), PINK, sub=1)
p.done()

# ================================================================ dormitorio
p = Piece('bed_single')
for z, h in ((-.94, .86), (.94, .5)):
    for s in (-1, 1):
        p.box((.09, h, .09), (s * .44, 0, z), WOOD, bevel=.015)
        p.ball(.055, (s * .44, h + .04, z), WOODL, sub=2)
    p.box((.84, h - .3, .05), (0, .22, z), WOODL, bevel=.015)
    p.box((.9, .07, .07), (0, h - .1, z), WOOD, bevel=.018)
p.ext(star(.13), .03, (0, .67, -.905), YELLOW, bevel=.008)
for s in (-1, 1):
    p.box((.05, .16, 1.84), (s * .45, .16, 0), WOOD, bevel=.012)
p.puff((.84, .24, 1.8), (0, .37, 0), WHITE, r=.3, shade=.88)
p.puff((.92, .21, 1.24), (0, .41, .28), T, r=.36)
p.puff((.93, .13, .24), (0, .465, -.31), WHITE, r=.45)
for i in range(3):
    for j in range(2 if i % 2 else 1):
        x = (j - .5) * .46 if i % 2 else 0
        p.ext(star(.075), .012, (x, .517, .0 + i * .3), WHITE, rot=(-90, i * 25, 0))
p.puff((.6, .17, .36), (0, .56, -.67), CREAM, r=.46, rot=(12, 0, 0))
p.done()

p = Piece('bed_double')
p.box((1.96, .24, 1.86), (0, .1, .04), WOOD, bevel=.03)
for s in (-1, 1):
    for z in (-.8, .85):
        p.cyl(.05, .06, .11, (s * .86, 0, z), WOOD2, n=8)
p.box((2, 1.1, .1), (0, .08, -.95), T2, bevel=.05, seg=2)
for i in range(4):
    p.puff((.47, .52, .1), (-.72 + i * .48, .84, -.89), T, r=.42)
p.box((2, .06, .12), (0, 1.13, -.94), WOODL, bevel=.02)
p.puff((1.84, .26, 1.8), (0, .37, .02), WHITE, r=.32, shade=.88)
p.puff((1.95, .22, 1.3), (0, .41, .33), T, r=.36)
p.puff((1.96, .13, .28), (0, .47, -.3), WHITE, r=.45)
p.puff((1.97, .13, .36), (0, .475, .62), CREAM, r=.3)
for i in range(5):
    p.ext(heart(.07), .012, (-.72 + i * .36, .545, .62), T, rot=(-90, 0, 0))
for s in (-1, 1):
    p.puff((.78, .19, .4), (s * .46, .57, -.62), CREAM, r=.46, rot=(20, s * 4, 0))
    p.puff((.46, .15, .28), (s * .42, .62, -.45), T, r=.46, rot=(38, -s * 6, 0))
p.done()

p = Piece('bunk_bed')
for s in (-1, 1):
    for z in (-.94, .94):
        p.box((.09, 1.94, .09), (s * .445, 0, z), T, bevel=.016)
        p.ball(.05, (s * .445, 1.95, z), YELLOW, sub=1)
for b, (y, c, c2) in enumerate(((.2, '#35cfd0', WHITE), (1.16, PINK, YELLOW))):
    for s in (-1, 1):
        p.box((.05, .15, 1.82), (s * .455, y, 0), T, bevel=.012)
    p.box((.86, .05, 1.84), (0, y + .02, 0), T3, bevel=0)
    for z in (-.95, .95):
        p.box((.84, .15, .06), (0, y, z), T, bevel=.012)
        p.box((.84, .1, .05), (0, y + .42, z), T2, bevel=.012)
        for x in (-.2, .2):
            p.box((.06, .3, .04), (x, y + .14, z), T2, bevel=.008)
    p.puff((.84, .2, 1.8), (0, y + .17, 0), WHITE, r=.32, shade=.88)
    p.puff((.86, .17, 1.2), (0, y + .205, .28), c, r=.36)
    p.puff((.87, .1, .2), (0, y + .25, -.3), WHITE, r=.45)
    p.puff((.58, .14, .34), (0, y + .32, -.68), CREAM, r=.46, rot=(10, 0, 0))
    for i in range(3):
        p.ext(disc(.06, 12) if b else star(.075), .012, ((i % 2 - .5) * .36, y + .291, -.02 + i * .3), c2, rot=(-90, 0, 0))
for s in (-1, 1):
    p.box((.035, .07, 1.2 if s > 0 else 1.8), (s * .455, 1.62, -.32 if s > 0 else 0), T2, bevel=.012)
    p.box((.035, .27, .05), (s * .455, 1.36, .26 if s > 0 else .3), T2, bevel=.01)
for z in (.38, .8):
    p.box((.045, 1.5, .05), (.475, 0, z), WOODL, bevel=.012)
for i in range(5):
    p.box((.04, .04, .42), (.475, .16 + i * .26, .59), YELLOW, bevel=.012)
p.done()

p = Piece('wardrobe')
p.box((1.42, 1.84, .03), (0, .08, -.225), T3, bevel=0)
for s in (-1, 1):
    p.box((.05, 1.84, .43), (s * .705, .08, -.03), T, bevel=.012)
    for z in (-.18, .14):
        p.ball(.05, (s * .66, .045, z), WOODL, sub=1)
p.box((1.46, .07, .44), (0, .07, -.02), T2, bevel=.012)
p.box((1.5, .07, .5), (0, 1.9, 0), WHITE, bevel=.022)
p.ext([(-.45, 0), (.45, 0), (.3, .03), (0, .045), (-.3, .03)], .06, (0, 1.955, .16), WHITE)
p.box((1.36, .03, .4), (0, 1.62, -.03), T2, bevel=0)
p.cyl(.014, .014, 1.36, (-.68, 1.52, -.04), METAL, n=8, rot=(0, 0, -90))
for i, c in enumerate((RED, YELLOW, MINT, BLUE, VIOLET, PINK, '#8ddb4f')):  # ropa
    x = -.54 + i * .18
    p.box((.08, .03, .3), (x, 1.46, -.04), WOODL, bevel=.01)
    long = i % 3 == 0
    p.box((.11, .8 if long else .52, .3), (x, .66 if long else .94, -.04), c, bevel=.03, shade=.75)
    p.box((.085, .3, .36), (x, 1.12, -.04), c, bevel=.03)
for i, c in enumerate((PINK, WHITE, BLUE)):
    for s in (-1, 1):
        p.box((.075, .06, .2), (-.46 + i * .4 + s * .05, .14, .02), c, bevel=.022)
        p.box((.07, .05, .1), (-.46 + i * .4 + s * .05, .18, -.03), c, bevel=.02)
p.box((.4, .16, .28), (-.38, 1.65, -.04), CREAM, bevel=.02)
p.box((.42, .05, .3), (-.38, 1.77, -.04), ORANGE, bevel=.015)
p.puff((.42, .12, .28), (.3, 1.71, -.04), BLUE)
p.puff((.38, .1, .26), (.3, 1.81, -.04), WHITE)
for s, n in ((-1, 'doorL'), (1, 'doorR')):
    p.node(n, (s * .725, 0, .2))
    p.box((.715, 1.75, .045), (s * .364, .145, .215), T, bevel=.012)
    p.box((.54, .72, .015), (s * .364, 1.02, .238), T3, bevel=.006)
    p.box((.47, .65, .022), (s * .364, 1.055, .238), WHITE, bevel=.008)
    p.box((.54, .56, .015), (s * .364, .27, .238), T3, bevel=.006)
    p.box((.47, .49, .022), (s * .364, .305, .238), WHITE, bevel=.008)
    p.ext(heart(.13), .02, (s * .364, 1.38, .246), T, bevel=.005)
    p.ext(star(.1), .02, (s * .364, .55, .246), T, bevel=.005)
    p.box((.022, .16, .02), (s * .05, .93, .24), GOLD, bevel=.006)
p.done()

p = Piece('nightstand')
legs(p, .19, .18, .1, WOODL, w=.05)
p.box((.47, .38, .45), (0, .08, -.01), T, bevel=.02)
p.box((.5, .045, .5), (0, .455, 0), T2, bevel=.016)
p.box((.4, .15, .025), (0, .28, .215), WHITE, bevel=.012)
p.ball(.024, (0, .355, .235), GOLD, sub=2)
p.box((.4, .15, .012), (0, .1, .212), T3, bevel=0)
p.box((.26, .035, .03), (-.03, .105, .215), PINK, bevel=.006)
p.box((.22, .035, .03), (-.03, .14, .215), BLUE, bevel=.006)
p.box((.24, .03, .03), (-.02, .175, .215), YELLOW, bevel=.006)
p.done()

p = Piece('desk')
p.box((1.5, .055, .5), (0, .745, 0), WOODL, bevel=.018)
p.box((.42, .66, .44), (.5, .09, -.01), T, bevel=.018)
for i, c in enumerate((PINK, YELLOW, MINT)):
    p.box((.36, .185, .025), (.5, .115 + i * .205, .215), c, bevel=.012)
    p.box((.12, .022, .025), (.5, .2 + i * .205, .232), WHITE, bevel=.008)
for x in (.35, .65):
    for z in (-.16, .14):
        p.cyl(.025, .03, .1, (x, 0, z), WOOD, n=8)
for z in (-.19, .19):
    p.box((.06, .75, .06), (-.69, 0, z), T, bevel=.012)
p.box((.05, .05, .34), (-.69, .12, 0), T2, bevel=.01)
p.box((1, .3, .03), (-.2, .45, -.21), T2, bevel=.008)
p.box((.92, .035, .3), (-.2, .53, -.06), T2, bevel=.008)
p.box((.3, .04, .22), (-.42, .565, -.05), BLUE, bevel=.008, rot=(0, 6, 0))
p.box((.26, .035, .2), (-.42, .605, -.05), ORANGE, bevel=.008, rot=(0, -5, 0))
p.box((.24, .08, .2), (.0, .565, -.05), VIOLET, bevel=.015)
p.lathe([(.09, 0), (.12, .26), (.1, .26), (.08, .02), (0, .02)], (-.5, 0, .0), MINT, n=14)
p.ball(.065, (-.5, .24, .02), WHITE, sub=1)
p.ball(.055, (-.45, .23, -.04), CREAM, sub=1)
p.done()

p = Piece('computer')
p.box((.22, .02, .13), (0, 0, -.13), T2, bevel=.008)
p.box((.05, .12, .03), (0, .01, -.16), T2, bevel=.008)
p.box((.5, .36, .05), (0, .125, -.13), T, bevel=.018, seg=2)
p.box((.45, .28, .008), (0, .18, -.105), 's:#eeeeee', bevel=0)
p.ext(star(.015), .006, (0, .152, -.103), GOLD)
for s in (-1, 1):  # orejitas
    p.ext([(-.045, 0), (.045, 0), (0, .06)], .03, (s * .17, .475 - .04, -.13), T, bevel=.006)
p.box((.36, .022, .13), (-.05, 0, .07), WHITE, bevel=.008)
for r in range(3):
    for i in range(9):
        p.box((.03, .012, .028), (-.202 + i * .038, .02, .035 + r * .036), RAINBOW[i % 7], bevel=.003)
p.puff((.055, .03, .085), (.2, .015, .08), T, r=.45)
p.box((.1, .004, .13), (.2, 0, .075), PINK, bevel=0)
p.done()

p = Piece('vanity')
for sx in (-1, 1):
    for z in (-.19, .19):
        p.box((.045, .5, .045), (sx * .44, 0, z), WHITE, bevel=.01, taper=1.4)
p.box((.96, .2, .46), (0, .5, 0), T, bevel=.02)
p.box((1, .045, .5), (0, .695, 0), WHITE, bevel=.016)
for s in (-1, 1):
    p.box((.42, .13, .02), (s * .235, .535, .225), T2, bevel=.01)
    p.ext(heart(.028), .025, (s * .235, .6, .24), GOLD, bevel=.005)
p.box((.5, .06, .08), (0, .735, -.19), T, bevel=.015)
p.loft([(.4, .42, 0), (.42, .44, .02), (.42, .44, .05), (.4, .42, .07)], (0, 1.155, -.235), T, n=28, e=2.4, rot=(90, 0, 0), shade=.9)
p.loft([(.33, .35, 0), (.33, .35, .012)], (0, 1.155, -.17), MIRROR, n=28, e=2.4, rot=(90, 0, 0), shade=1)
for x, w in ((-.1, .05), (-.02, .025)):
    p.box((w, .34, .004), (x, 1.17, -.156), 'm:#f2fdff', bevel=0, rot=(0, 0, -28), center=True, shade=1)
for i in range(11):
    a = R(-125 + i * 25)
    p.ball(.026, (math.sin(a) * .375, 1.155 + math.cos(a) * .395, -.155), '#fff3b8', sub=1, shade=1)
p.cyl(.035, .03, .09, (-.38, .74, .02), VIOLET, n=10, bevel=.01)
p.ball(.024, (-.38, .85, .02), GOLD, sub=1)
p.cyl(.03, .03, .06, (-.28, .74, .06), MINT, n=8)
p.cyl(.012, .012, .035, (-.28, .8, .06), WHITE, n=6)
p.cyl(.02, .02, .05, (.4, .74, .0), GOLD, n=8)
p.cyl(.015, .01, .035, (.4, .79, .0), RED, n=8)
p.puff((.08, .025, .11), (.28, .755, .1), PINK, r=.45, rot=(0, 30, 0))
p.box((.022, .015, .12), (.335, .745, .185), PINK, bevel=.005, rot=(0, 30, 0))
p.done()

p = Piece('toy_box')
for s in (-1, 1):
    p.box((.96, .38, .04), (0, .04, s * .21), T, bevel=.012)
    p.box((.04, .38, .42), (s * .465, .04, 0), T, bevel=.012)
    for z in (-.2, .2):
        p.box((.07, .43, .07), (s * .455, 0, z), YELLOW, bevel=.015)
    p.box((.02, .04, .16), (s * .49, .27, 0), WHITE, bevel=.008)
p.box((.92, .03, .42), (0, .05, 0), T3, bevel=0)
p.ext(star(.13), .025, (0, .21, .236), YELLOW, bevel=.008)
for s in (-1, 1):
    p.ext(disc(.065, 14), .02, (s * .28, .22, .234), WHITE, bevel=.006)
p.ball(.115, (-.28, .32, .03), BLUE, sub=2)
p.ring(.115, .115, .012, (-.28, .32, .03), WHITE, n=16, rot=(25, 0, 20))
p.box((.13, .13, .13), (.0, .27, .08), ORANGE, bevel=.015, rot=(12, 30, 8))
p.box((.12, .12, .12), (.13, .25, -.07), MINT, bevel=.015, rot=(0, 15, 14))
p.ball(.09, (.3, .33, .04), '#c98a4b', sub=2)
for s in (-1, 1):
    p.ball(.035, (.3 + s * .065, .405, .03), '#c98a4b', sub=1)
    p.ball(.013, (.3 + s * .033, .35, .12), INK, sub=1)
p.ball(.035, (.3, .315, .12), CREAM, scale=(1.2, .9, .8), sub=1)
p.box((.8, .16, .36), (0, .08, 0), VIOLET, bevel=.03)
p.node('lid', (0, .42, -.235))
p.box((1, .06, .5), (0, .42, 0), WHITE, bevel=.018)
p.loft([(.48, .235, 0), (.47, .22, .05), (.42, .16, .1), (.3, .07, .125)], (0, .47, 0), T, n=24, e=5)
p.box((.1, .08, .03), (0, .4, .235), GOLD, bevel=.01)
p.done()

p = Piece('teddy')
p.ball(.16, (0, .18, -.02), T, scale=(1, 1.08, .92))
p.ball(.1, (0, .17, .06), '#ffe6c2', scale=(1, 1.1, .7))
p.ball(.145, (0, .42, .0), T, scale=(1.08, .95, .95))
p.ball(.07, (0, .385, .105), '#ffe6c2', scale=(1.15, .85, .8))
p.ball(.024, (0, .412, .158), INK, scale=(1.3, .9, .8), sub=1)
p.box((.006, .025, .005), (0, .373, .162), INK, bevel=0)
for s in (-1, 1):
    p.ball(.058, (s * .115, .535, -.01), T, scale=(1, 1, .7))
    p.ball(.036, (s * .115, .535, .022), '#ffb9cf', scale=(1, 1, .5), sub=1)
    p.ball(.019, (s * .06, .45, .118), INK, sub=2)
    p.ball(.007, (s * .06 + .006, .457, .135), WHITE, sub=1, shade=1)
    p.ball(.022, (s * .1, .405, .1), '#ff9dbb', scale=(1, .7, .5), sub=1)
    p.ball(.062, (s * .17, .23, .05), T, scale=(.85, 1.55, .85), rot=(-35, 0, s * 38))
    p.ball(.075, (s * .115, .07, .14), T, scale=(.9, .9, 1.35), rot=(0, s * 20, 0))
    p.ball(.045, (s * .15, .075, .235), '#ffe6c2', scale=(1, 1, .3), sub=1, rot=(0, s * 20, 0))
    p.box((.075, .055, .03), (s * .045, .285, .135), RED, bevel=.014, rot=(0, 0, s * 16), center=True)
p.ball(.02, (0, .285, .15), '#ff8a96', sub=1)
p.done()

# ================================================================ cocina
p = Piece('table')
p.loft([(.97, .47, 0), (1, .5, .03), (1, .5, .065), (.985, .485, .08)], (0, .71, 0), T, n=36, e=7, shade=.9)
p.box((1.74, .1, .76), (0, .63, 0), T2, bevel=.012)
for sx in (-1, 1):
    for sz in (-1, 1):
        p.lathe([(.035, 0), (.045, .05), (.04, .12), (.06, .3), (.045, .5), (.06, .56), (.06, .68)], (sx * .82, 0, sz * .34), T, n=12)
for i in range(7):
    p.box((.06, .012, 1.012), (-.18 + i * .06, .789, 0), WHITE if i % 2 else MINT, bevel=0, shade=1)
    for s in (-1, 1):
        p.box((.06, .16, .012), (-.18 + i * .06, .64, s * .505), WHITE if i % 2 else MINT, bevel=0)
p.done()

p = Piece('chair')
for s in (-1, 1):
    p.box((.05, .44, .05), (s * .2, 0, .2), T, bevel=.012, taper=1.2)
    p.box((.05, .98, .05), (s * .2, 0, -.205), T, bevel=.012, rot=(-1.5, 0, 0))
    p.box((.03, .03, .36), (s * .2, .18, 0), T2, bevel=.008)
p.box((.47, .05, .46), (0, .42, 0), T, bevel=.018)
p.puff((.41, .055, .4), (0, .475, .02), CREAM, r=.45, seg=2)
p.box((.4, .16, .04), (0, .82, -.225), T, bevel=.018)
p.box((.36, .06, .035), (0, .58, -.215), T, bevel=.012)
for x in (-.1, 0, .1):
    p.box((.035, .2, .025), (x, .63, -.218), T2, bevel=.008)
p.ext(heart(.05), .02, (0, .9, -.2), WHITE, bevel=.005)
p.done()


def cabinet(p, doors=True):
    p.box((.94, .1, .4), (0, 0, -.03), DARK, bevel=.008)
    p.box((1, .77, .44), (0, .09, -.03), T, bevel=.014)
    if doors:
        for s in (-1, 1):
            p.box((.44, .5, .025), (s * .235, .12, .195), T2, bevel=.01)
            p.box((.33, .39, .025), (s * .235, .175, .203), T, bevel=.012)
            p.box((.02, .12, .025), (s * .05, .44, .222), GOLD, bevel=.007)


p = Piece('counter')
cabinet(p)
p.box((1, .05, .5), (0, .85, 0), WOODL, bevel=.014)
p.box((1, .1, .03), (0, .9, -.235), WHITE, bevel=.008)
for s in (-1, 1):
    p.box((.44, .17, .025), (s * .235, .655, .195), T2, bevel=.01)
    p.ball(.02, (s * .235, .74, .217), GOLD, sub=1)
p.box((.2, .22, .012), (.32, .28, .24), WHITE, bevel=.004)
p.box((.2, .04, .013), (.32, .33, .2405), RED, bevel=0)
p.box((.24, .02, .03), (.32, .49, .232), METAL, bevel=.006)
p.done()

p = Piece('sink_kitchen')
cabinet(p)
for x, w in ((-.415, .17), (.36, .28)):
    p.box((w, .05, .5), (x, .85, 0), 'm:#eef2fa', bevel=0)
p.box((.55, .05, .1), (-.055, .85, .2), 'm:#eef2fa', bevel=0)
p.box((.55, .05, .12), (-.055, .85, -.19), 'm:#eef2fa', bevel=0)
p.box((.55, .012, .28), (-.055, .872, .01), '#93a0b8', bevel=0)
p.ring(.275, .14, .012, (-.055, .9, .01), METAL, n=24, e=6)
p.cyl(.03, .03, .006, (-.055, .884, .01), DARK, n=10)
p.box((1, .1, .03), (0, .9, -.235), WHITE, bevel=.008)
p.box((.9, .16, .025), (0, .66, .195), T2, bevel=.01)
p.cyl(.035, .03, .03, (-.055, .9, -.17), METAL, n=10)
p.tube([(-.055, .92, -.17), (-.055, .985, -.17), (-.055, .985, -.02)], .016, METAL)
for s in (-1, 1):
    p.cyl(.022, .026, .04, (-.055 + s * .1, .9, -.17), RED if s < 0 else BLUE, n=8)
p.cyl(.03, .024, .075, (.3, .9, -.16), '#8ddb4f', n=10, bevel=.008)
p.box((.1, .035, .065), (.42, .9, -.14), YELLOW, bevel=.01)
for i in range(3):
    p.box((.012, .03, .2), (.3 + i * .05, .9, .07), METAL, bevel=0)
p.box((.2, .008, .2), (.35, .9, .07), METAL, bevel=0)
p.node('water', (-.055, .88, -.02))
p.cyl(.02, .014, .09, (-.055, .885, -.02), 'w:#a6e6ff', n=8, shade=1)
p.cyl(.09, .05, .008, (-.055, .884, -.0), 'w:#c8f2ff', n=12, shade=1)
p.done()

p = Piece('stove')
p.box((.94, .08, .4), (0, 0, -.03), DARK, bevel=.008)
p.box((1, .8, .44), (0, .07, -.03), T, bevel=.018)
p.box((1, .035, .49), (0, .855, -.005), DARK, bevel=.012)
p.box((.92, .012, .42), (0, .884, 0), 'm:#23263a', bevel=.004)
for x in (-.24, .24):
    for z, r in ((-.1, .075), (.1, .09)):
        p.ring(r, r, .01, (x, .897, z), 'g:#ff6a3a', n=18, m=4, shade=1)
        p.ring(r * .5, r * .5, .01, (x, .897, z), 'g:#ff6a3a', n=14, m=4, shade=1)
        p.ring(r * 1.25, r * 1.25, .006, (x, .896, z), METAL, n=18, m=4)
p.box((1, .11, .04), (0, .885, -.225), T, bevel=.012)
p.box((.2, .06, .01), (0, .91, -.203), 'g:#59e6c0', bevel=0, shade=1)
for i in range(5):
    x = -.38 + i * .19
    p.cyl(.036, .03, .03, (x, .785, .188), METAL if i != 2 else RED, n=12, rot=(90, 0, 0))
    p.box((.01, .04, .01), (x, .778, .214), INK, bevel=0)
p.box((.84, .5, .03), (0, .2, .195), T2, bevel=.014)
p.box((.6, .3, .02), (0, .26, .208), 'g:#6b4038', bevel=.008, top='#a05a38')
for y in (.34, .44):
    p.box((.56, .008, .008), (0, y, .22), METAL, bevel=0)
p.box((.7, .03, .03), (0, .63, .234), METAL, bevel=.01)
p.box((.84, .08, .025), (0, .1, .195), T2, bevel=.01)
p.box((.24, .27, .014), (.18, .39, .243), WHITE, bevel=.004)
for y in (.42, .47):
    p.box((.241, .022, .012), (.18, y, .2445), PINK, bevel=0)
p.done()

p = Piece('fridge')
p.box((.94, .05, .4), (0, 0, -.03), DARK, bevel=.008)
p.box((.98, 1.92, .04), (0, .04, -.225), T, bevel=.015)
for s in (-1, 1):
    p.box((.05, 1.92, .42), (s * .465, .04, -.035), T, bevel=.018)
for y, h in ((.04, .06), (1.33, .05), (1.9, .06)):
    p.box((.97, h, .42), (0, y, -.035), T, bevel=.015)
p.box((.88, 1.82, .012), (0, .09, -.2), 'g:#dff4ff', bevel=0, shade=.95)
for y in (.5, .9):
    p.box((.88, .02, .34), (0, y, -.04), METAL, bevel=0)
p.box((.84, .2, .3), (0, .1, -.04), '#c9ecff', bevel=.015)
for i, c in enumerate((RED, '#8ddb4f', ORANGE, RED)):
    p.ball(.06, (-.27 + i * .18, .33, .02), c, sub=1)
p.box((.12, .26, .12), (-.32, .52, -.02), WHITE, bevel=.012)
p.box((.121, .07, .121), (-.32, .6, -.02), BLUE, bevel=0)
p.cyl(.05, .05, .2, (-.15, .52, -.02), ORANGE, n=10, bevel=.015)
p.ext([(-.11, 0), (.11, 0), (.11, .13)], .16, (.16, .52, -.02), YELLOW, bevel=.008)
p.cyl(.06, .05, .13, (.35, .52, 0), RED, n=10, bevel=.01)
p.lathe([(.14, 0), (.15, .02), (.0, .02)], (-.22, .92, -.02), WHITE, n=16)
p.cyl(.11, .11, .1, (-.22, .94, -.02), PINK, n=16, bevel=.02)
p.ball(.025, (-.22, 1.06, -.02), RED, sub=1)
for i, c in enumerate((MINT, YELLOW, VIOLET)):
    p.cyl(.042, .042, .14, (.08 + i * .13, .92, -.02), c, n=10, bevel=.012)
for i, c in enumerate(('#ffb3d1', '#fff0b0', '#b8f0d0')):
    p.cyl(.07, .085, .13, (-.25 + i * .25, 1.385, -.02), c, n=12)
    p.ball(.075, (-.25 + i * .25, 1.52, -.02), c, sub=1)
for n, y, h in (('doorB', .1, 1.23), ('doorT', 1.36, .55)):
    p.node(n, (-.485, 0, .18))
    p.box((.97, h, .055), (0, y, .207), T, bevel=.022, seg=2)
    p.box((.035, min(.34, h * .55), .012), (.4, y + (h - .42 if h > 1 else .08), .24), METAL, bevel=.005)
    p.box((.84, h - .12, .01), (0, y + .06, .176), WHITE, bevel=0)
    if h > 1:
        p.box((.2, .24, .006), (-.14, .88, .237), WHITE, bevel=0, rot=(0, 0, 5))
        p.ball(.045, (-.17, 1.03, .24), YELLOW, scale=(1, 1, .1), sub=1)
        p.box((.14, .05, .004), (-.14, .92, .2415), LEAF2, bevel=0, rot=(0, 0, 5))
        p.ext(heart(.04), .01, (.1, 1.12, .24), RED)
        p.ext(star(.045), .01, (.2, .98, .24), YELLOW)
    else:
        p.ext(disc(.035, 10), .01, (-.3, 1.55, .24), MINT)
        p.ext(star(.045), .01, (-.18, 1.7, .24), PINK)
p.done()

p = Piece('cake')
p.lathe([(.12, 0), (.1, .02), (.05, .04), (.24, .055), (.25, .075), (0, .07)], (0, 0, 0), WHITE, n=24)
p.cyl(.2, .2, .13, (0, .07, 0), '#ffe2a8', n=24)
p.cyl(.206, .2, .06, (0, .145, 0), T, n=24, bevel=.018)
p.cyl(.202, .202, .015, (0, .115, 0), RED, n=24)
for i in range(12):
    a = R(i * 30)
    p.box((.05, .05 + (i * 5 % 3) * .02, .02), (math.sin(a) * .196, .15 - (i * 5 % 3) * .02, math.cos(a) * .196), T, bevel=.01, rot=(0, i * 30, 0), shade=.95)
    p.ball(.025, (math.sin(a) * .195, .085, math.cos(a) * .195), WHITE, sub=1)
p.cyl(.115, .115, .09, (0, .2, 0), WHITE, n=20, bevel=.018)
for i in range(6):
    a = R(i * 60 + 15)
    p.ball(.028, (math.sin(a) * .155, .222, math.cos(a) * .155), RED, scale=(1, 1.1, 1), sub=1)
    p.ball(.02, (math.sin(a) * .1, .29, math.cos(a) * .1), T, sub=1)
for i, c in enumerate((BLUE, YELLOW, MINT)):
    a = R(i * 120)
    x, z = math.sin(a) * .045, math.cos(a) * .045
    p.cyl(.01, .01, .07, (x, .285, z), c, n=6)
    p.ball(.012, (x, .372, z), '#ffb02e', scale=(1, 1.7, 1), sub=1, shade=1, top='#fff0a0')
p.done()

p = Piece('fruit_bowl')
p.lathe([(.1, 0), (.09, .025), (.17, .07), (.23, .14), (.24, .15), (.215, .145), (.15, .08), (0, .06)], (0, 0, 0), T, n=24)
p.ring(.232, .232, .008, (0, .148, 0), GOLD, n=24, m=4)
for x, y, z, c, r in ((-.1, .16, .06, RED, .075), (.08, .16, .09, ORANGE, .075), (.02, .15, -.1, '#8ddb4f', .07)):
    p.ball(r, (x, y, z), c, scale=(1, .93, 1))
    p.cyl(.005, .005, .03, (x, y + r * .85, z), WOOD2, n=5)
p.leaf(.05, .03, (-.1, .235, .06), LEAF, rot=(-10, 60, 0), seg=2)
for k in range(2):
    for i in range(5):
        a = -65 + i * 32
        q = (.03 + k * .035, .115 + math.cos(R(a)) * .13, -.03 + math.sin(R(a)) * .13)
        p.box((.036, .078, .036), q, '#ffdf4a' if i < 4 else '#b9913a', bevel=.013, rot=(a + 90, 0, 0), center=True, shade=.95)
for i, (x, y, z) in enumerate(((0, 0, 0), (.04, .005, .01), (-.01, .005, .04), (.03, .0, .045), (.015, .04, .02), (.05, .035, .04), (-.02, -.03, .02), (.05, -.03, .03))):
    p.ball(.026, (-.14 + x * .9, .18 + y, -.09 + z), VIOLET, sub=1, top='#b98cff')
p.done()

# ================================================================ baño
p = Piece('toilet')
WC = 'm:#ffffff'
p.loft([(.13, .17, 0, 0, -.02), (.12, .16, .04, 0, -.02), (.1, .13, .16, 0, -.03), (.17, .19, .3, 0, .04), (.19, .205, .37, 0, .04), (.19, .205, .4, 0, .04)], (0, 0, 0), WC, n=22, e=2.4, shade=.86)
p.loft([(.2, .208, 0), (.205, .21, .015), (.2, .208, .04), (.13, .14, .04), (.125, .135, .01)], (0, .4, .04), T, n=22, e=2.4)
p.loft([(.125, .135, 0), (.125, .135, .02)], (0, .4, .04), '#9adcf5', n=20, e=2.4)
p.loft([(.195, .2, 0), (.2, .205, .015), (.19, .195, .03)], (0, .635, -.105), T, n=22, e=2.4, rot=(84, 0, 0))
p.ext(heart(.07), .012, (0, .65, -.067), PINK, bevel=.003, rot=(-6, 0, 0))
p.box((.44, .5, .11), (0, .42, -.19), WC, bevel=.025, seg=2, shade=.9)
p.box((.48, .045, .13), (0, .91, -.18), WC, bevel=.018)
p.cyl(.03, .03, .02, (0, .955, -.18), METAL, n=12)
p.box((.07, .02, .02), (-.15, .82, -.125), METAL, bevel=.006)
p.done()

p = Piece('bathtub')
for sx in (-1, 1):
    for z in (-.74, .74):
        p.ball(.075, (sx * .33, .06, z), GOLD, scale=(1, .8, 1.1), sub=2)
p.loft([(.3, .78, .08), (.4, .9, .16), (.46, .96, .4), (.48, .98, .58), (.5, 1, .6), (.5, 1, .64), (.48, .98, .66), (.43, .93, .66), (.41, .91, .62), (.36, .84, .24), (.3, .76, .2)], (0, 0, 0), T, n=32, e=4, shade=.85)
p.loft([(.4, .9, 0), (.4, .9, .01)], (0, .5, 0), 'w:#7fdcff', n=32, e=4, shade=1)
random.seed(4)
for i in range(26):
    a = i * 2.399
    r = .55 + .4 * random.random()
    p.ball(random.uniform(.05, .1), (math.sin(a) * .33 * r, .515, math.cos(a) * .36 * r + .46), WHITE, scale=(1, .75, 1), sub=1, shade=.92)
p.puff((.44, .13, .2), (0, .62, -.84), PINK, r=.45, rot=(-20, 0, 0))
p.box((.07, .04, .12), (0, .655, .92), GOLD, bevel=.012)
p.box((.05, .035, .06), (0, .635, .85), GOLD, bevel=.01)
for s in (-1, 1):
    p.cyl(.03, .035, .035, (s * .13, .655, .94), GOLD, n=8, bevel=.008)
p.ball(.06, (.2, .535, -.02), YELLOW, scale=(1, .8, 1.25))  # patito
p.ball(.042, (.2, .605, .03), YELLOW)
p.box((.03, .014, .035), (.2, .595, .072), ORANGE, bevel=.004)
for s in (-1, 1):
    p.ball(.008, (.2 + s * .022, .617, .064), INK, sub=1)
p.done()

p = Piece('shower')
p.box((1, .07, 1), (0, 0, 0), 'm:#ffffff', bevel=.02)
p.box((.86, .012, .86), (0, .063, 0), '#cfeefc', bevel=0)
p.cyl(.05, .05, .01, (0, .073, 0), METAL, n=12)
p.box((1, 2.03, .05), (0, .06, -.475), WHITE, bevel=.01)
for i in range(5):
    for j in range(10):
        p.box((.18, .18, .02), (-.384 + i * .192, .09 + j * .198, -.445), T if (i * 3 + j * 2) % 5 else T3, bevel=.008, shade=.92)
for s in (-1, 1):
    p.box((.014, 1.88, .82), (s * .485, .07, -.03), 'a:#cdf1ff', bevel=0, shade=1)
    p.box((.035, 1.93, .035), (s * .48, .06, .4), METAL, bevel=.008)
    p.box((.035, .035, .88), (s * .48, 1.96, -.02), METAL, bevel=.008)
p.tube([(0, .95, -.41), (0, 2.12, -.41), (0, 2.16, -.05)], .022, METAL)
p.lathe([(.16, 0), (.17, .02), (.05, .06), (.03, .08)], (0, 2.06, -.05), METAL, n=20)
p.box((.24, .05, .06), (0, .95, -.41), METAL, bevel=.012)
for s in (-1, 1):
    p.cyl(.03, .035, .05, (s * .1, .975, -.4), RED if s < 0 else BLUE, n=10, rot=(90, 0, 0))
p.box((.3, .02, .13), (.3, 1.3, -.38), METAL, bevel=.006)
for i, c in enumerate((PINK, YELLOW, '#8ddb4f')):
    p.cyl(.032, .032, .13, (.21 + i * .085, 1.32, -.38), c, n=10, bevel=.01)
    p.cyl(.014, .014, .03, (.21 + i * .085, 1.45, -.38), WHITE, n=6)
p.puff((.2, .2, .1), (-.32, 1.25, -.38), YELLOW, r=.4)
p.node('water', (0, .07, -.05))
random.seed(2)
for i in range(22):
    a, r = i * 2.4, .03 + .135 * math.sqrt(i / 22)
    x, z = math.sin(a) * r, math.cos(a) * r
    p.cyl(.008, .006, 1.99, (x * 1.25, .075, -.05 + z * 1.25), 'w:#a6e6ff', n=4, shade=1)
for a, r in ((0, .1), (120, .16), (240, .13)):
    p.cyl(r, r * .9, .006, (math.sin(R(a)) * .16, .076, -.05 + math.cos(R(a)) * .16), 'w:#d6f6ff', n=14, shade=1)
p.done()

p = Piece('sink_bath')
p.lathe([(.14, 0), (.13, .04), (.075, .1), (.07, .5), (.12, .68)], (0, 0, -.04), WC, n=18, shade=.86)
p.loft([(.12, .12, 0, 0, -.03), (.2, .2, .08), (.245, .245, .16), (.25, .25, .185), (.24, .24, .2), (.195, .175, .2, 0, .02), (.15, .13, .12, 0, .02), (0, 0, .11, 0, .02)], (0, .65, 0), T, n=28, e=3, shade=.85)
p.loft([(.165, .145, 0), (.165, .145, .008)], (0, .79, .02), 'w:#9fe4ff', n=22, e=2.6, shade=1)
p.cyl(.03, .025, .03, (0, .85, -.2), METAL, n=10)
p.tube([(0, .86, -.2), (0, .975, -.2), (0, .975, -.07), (0, .955, -.06)], .017, METAL)
for s in (-1, 1):
    p.cyl(.022, .026, .035, (s * .09, .85, -.2), RED if s < 0 else BLUE, n=8)
p.cyl(.03, .034, .06, (.19, .85, -.12), PINK, n=10)
for a, c in ((14, MINT), (-12, YELLOW)):
    p.box((.01, .13, .01), (.19, .86, -.12), c, bevel=0, rot=(0, 0, a))
p.puff((.075, .035, .05), (-.195, .865, -.1), '#ffb3d1', r=.45)
p.node('water', (0, .8, -.06))
p.cyl(.018, .012, .16, (0, .795, -.06), 'w:#a6e6ff', n=8, shade=1)
p.cyl(.07, .04, .008, (0, .799, -.05), 'w:#d6f6ff', n=12, shade=1)
p.done()

p = Piece('mirror')
Z = -.25
p.loft([(.24, .47, 0), (.25, .48, .015), (.24, .47, .045), (.2, .43, .055)], (0, .49, Z), T, n=30, e=2.3, rot=(90, 0, 0), shade=.9)
p.loft([(.198, .428, 0), (.198, .428, .01)], (0, .49, Z + .05), MIRROR, n=30, e=2.3, rot=(90, 0, 0), shade=1)
for x, w in ((-.05, .06), (.035, .025)):
    p.box((w, .5, .003), (x, .5, Z + .061), 'm:#f4fdff', bevel=0, rot=(0, 0, -25), center=True, shade=1)
p.ext(heart(.05), .03, (0, .945, Z + .055), PINK, bevel=.008)
for s in (-1, 1):
    p.ball(.02, (s * .085, .915, Z + .05), WHITE, sub=1)
    p.ball(.02, (s * .1, .06, Z + .05), WHITE, sub=1)
p.ball(.028, (0, .03, Z + .05), PINK, sub=1)
p.done()

# ================================================================ decoración
p = Piece('rug_round')
for i in range(40):
    p.box((.05, .014, .1), (math.sin(R(i * 9)) * .945, 0, math.cos(R(i * 9)) * .945), WHITE, bevel=0, rot=(0, i * 9, 0))
for i, (r, c) in enumerate(((.94, T2), (.82, WHITE), (.7, T), (.44, WHITE), (.32, T2))):
    p.cyl(r, r - .01, .02, (0, .003 + i * .005, 0), c, n=40, shade=.96)
for i in range(8):
    a = R(i * 45)
    p.ext(star(.09), .008, (math.sin(a) * .57, .037, math.cos(a) * .57), WHITE, rot=(-90, i * 45, 0), shade=1)
p.ext(heart(.2), .01, (0, .045, .02), WHITE, rot=(-90, 0, 0), shade=1)
p.done()

p = Piece('rug_rect')
for s in (-1, 1):
    for i in range(24):
        p.box((.1, .014, .035), (s * .945, 0, -.69 + i * .06), CREAM, bevel=0)
p.box((1.82, .025, 1.5), (0, .003, 0), T, bevel=.008, shade=.95)
p.box((1.66, .02, 1.34), (0, .012, 0), WHITE, bevel=0)
p.box((1.56, .02, 1.24), (0, .016, 0), T2, bevel=0)
for s in (-1, 1):
    for i in range(6):  # zigzag
        for k in (-1, 1):
            p.box((.17, .004, .05), (-.65 + i * .26 + k * .065, .036, s * .44), YELLOW, bevel=0, rot=(0, k * 40, 0), shade=1)
    p.box((1.56, .004, .035), (0, .036, s * .27), WHITE, bevel=0, shade=1)
for i in range(5):
    q = [(0, -.17), (.14, 0), (0, .17), (-.14, 0)]
    p.ext(q, .006, (-.6 + i * .3, .038, 0), WHITE, rot=(-90, 0, 0), shade=1)
    p.ext([(x * .5, y * .5) for x, y in q], .006, (-.6 + i * .3, .042, 0), PINK if i % 2 else YELLOW, rot=(-90, 0, 0), shade=1)
p.done()

p = Piece('plant')
p.lathe([(.13, 0), (.15, .02), (.19, .26), (.205, .27), (.205, .32), (.175, .32), (.165, .27), (0, .27)], (0, 0, 0), T, n=20)
for i in range(10):
    p.ball(.02, (math.sin(R(i * 36)) * .172, .15, math.cos(R(i * 36)) * .172), PINK if i % 2 else MINT, sub=1)
p.cyl(.165, .165, .02, (0, .275, 0), '#6b4630', n=16)
for i in range(11):
    a = i * 137.5
    t = i / 10
    ln, up = .27 - .07 * t, .3 + .42 * t
    p.cyl(.01, .008, up - .24, (0, .27, 0), LEAF, n=5, rot=(6 * (1 - t), a, 0))
    b = Vector((math.sin(R(a)), 0, math.cos(R(a)))) * (up - .24) * math.sin(R(6 * (1 - t)))
    p.leaf(ln, .15, (b.x, up, b.z), LEAF if i % 2 else '#2f9a55', rot=(-52 - 28 * t, a, 0), bend=105 - 45 * t, top=LEAF2, seg=5)
p.done()

p = Piece('painting')
Z = -.25
p.box((1, 1, .03), (0, 0, Z + .015), T2, bevel=.01)
for s in (-1, 1):
    p.box((.09, 1, .07), (s * .455, 0, Z + .035), T, bevel=.02)
    p.box((.84, .09, .07), (0, .455 + s * .455, Z + .035), T, bevel=.02)
    for t in (-1, 1):
        p.ball(.05, (s * .445, .5 + t * .445, Z + .055), T, sub=1, scale=(1, 1, .5))
F = Z + .032
p.box((.84, .5, .006), (0, .42, F), '#ffd9a8', bevel=0, shade=1, top='#7fd0ff')
p.box((.84, .22, .008), (0, .2, F), '#3aa0e8', bevel=0, shade=1, top='#6fd6f0')
for i, c in enumerate(RAINBOW[:6]):
    ro, ri = .33 - i * .022, .33 - (i + 1) * .022
    pts = [(math.cos(math.pi * k / 12) * ro, math.sin(math.pi * k / 12) * ro) for k in range(13)] + [(math.cos(math.pi * k / 12) * ri, math.sin(math.pi * k / 12) * ri) for k in range(12, -1, -1)]
    p.ext(pts, .006, (.03, .42, F + .003), c, shade=1)
p.ext(disc(.075, 16), .008, (-.26, .78, F + .004), YELLOW, shade=1)
p.ext([(-.42, 0), (.42, 0), (.42, .1), (.2, .16), (0, .11), (-.2, .2), (-.42, .15)], .01, (0, .09, F + .004), LEAF, shade=.9, top='#8ddb4f')
p.box((.17, .13, .012), (-.2, .25, F + .006), '#fff0d2', bevel=0)
p.ext([(-.12, 0), (.12, 0), (0, .11)], .014, (-.2, .38, F + .007), RED)
p.box((.045, .08, .014), (-.2, .25, F + .008), BLUE, bevel=0)
p.box((.025, .1, .012), (.2, .22, F + .006), WOOD2, bevel=0)
p.ext(disc(.075, 10), .014, (.2, .36, F + .006), PINK)
for x, y in ((.2, .75), (.27, .77), (.32, .75)):
    p.ext(disc(.045, 10), .008, (x, y, F + .005), WHITE, shade=1)
p.done()

p = Piece('clock')
p.loft([(.225, .225, 0), (.235, .235, .02), (.23, .23, .06), (.205, .205, .075), (.195, .195, .05)], (0, .235, Z), T, n=32, rot=(90, 0, 0), shade=.9)
p.cyl(.2, .2, .01, (0, .235, Z + .045), WHITE, n=32, rot=(90, 0, 0), shade=1)
for i in range(12):
    a = R(i * 30)
    big = i % 3 == 0
    p.box((.016 if big else .01, .04 if big else .022, .008), (math.sin(a) * .165, .235 + math.cos(a) * .165, Z + .057), RAINBOW[i % 7] if not big else INK, bevel=0, rot=(0, 0, -i * 30), center=True)
for s in (-1, 1):  # orejitas de gato
    p.ext([(-.065, -.03), (.065, -.03), (s * .025, .085)], .04, (s * .15, .41, Z + .03), T, bevel=.008)
    p.ball(.016, (s * .06, .275, Z + .058), INK, scale=(1, 1.3, .4), sub=1)
    p.ball(.02, (s * .1, .225, Z + .057), '#ffb3d1', scale=(1.2, .8, .3), sub=1)
for n, w, l, c, z in (('hour', .02, .09, INK, .066), ('minute', .014, .14, VIOLET, .072)):
    p.node(n, (0, .235, Z + z))
    p.box((w, l + .02, .005), (0, .215, Z + z), c, bevel=0)
    if n == 'minute':
        p.cyl(.018, .014, .01, (0, .235, Z + z), GOLD, n=12, rot=(90, 0, 0))
p.done()

p = Piece('table_lamp')
p.lathe([(.09, 0), (.1, .015), (.08, .035), (.05, .05), (.085, .11), (.095, .16), (.06, .23), (.025, .26), (.02, .31)], (0, 0, 0), WHITE, n=20)
p.ring(.094, .094, .009, (0, .15, 0), GOLD, n=20, m=4)
for i in range(5):
    p.ext(heart(.022), .01, (math.sin(R(i * 72)) * .093, .115, math.cos(R(i * 72)) * .093), PINK, rot=(0, i * 72, 0))
p.ball(.05, (0, .4, 0), 'g:#fff3c0', sub=2, shade=1)
p.lathe([(.225, 0), (.2, .1), (.13, .26), (.115, .26), (.185, .1), (.21, 0)], (0, .3, 0), 'u:#ffffff', n=20, shade=.92)
p.ring(.218, .218, .009, (0, .302, 0), WHITE, n=20, m=4)
p.ring(.123, .123, .008, (0, .56, 0), WHITE, n=18, m=4)
p.box((.23, .008, .012), (0, .555, 0), GOLD, bevel=0)
p.ball(.02, (0, .58, 0), GOLD, sub=1)
p.done()

p = Piece('fish_tank')
p.box((1, .1, .5), (0, 0, 0), T, bevel=.02)
p.box((1, .07, .5), (0, .73, 0), T, bevel=.02)
p.box((.94, .012, .44), (0, .722, 0), 'g:#fff6d8', bevel=0, shade=1)
p.box((.96, .63, .46), (0, .1, 0), 'a:#a8e6ff', bevel=0, shade=1)
p.box((.95, .6, .01), (0, .11, -.222), '#2f8fd8', bevel=0, shade=.75, top='#7fdcff')
p.box((.94, .05, .44), (0, .1, 0), '#f0cd86', bevel=.01, top='#ffe6ab')
random.seed(7)
for i in range(16):
    p.ball(random.uniform(.018, .034), (random.uniform(-.43, .43), .155, random.uniform(.05, .19)), COLS[i % 10], sub=1, scale=(1, .7, 1))
for i, x in enumerate((-.4, -.33, .4, .32, .02)):
    for k in range(4 + i % 2):
        p.leaf(.12, .05, (x, .15 + k * .08, -.12 + (i % 2) * .05), LEAF if i % 2 else '#1fae96', rot=(-68, k * 100 + i * 40, 0), bend=40, top=LEAF2, seg=2)
p.box((.1, .2, .1), (.17, .14, -.1), '#ffb3d1', bevel=.01)  # castillo
p.box((.22, .11, .1), (.17, .14, -.09), '#ffb3d1', bevel=.01)
for x in (.09, .25):
    p.cyl(.035, .035, .19, (x, .14, -.08), '#ffc9df', n=10)
    p.cyl(.047, .0, .07, (x, .33, -.08), VIOLET, n=10)
p.cyl(.055, 0, .09, (.17, .34, -.1), VIOLET, n=10)
p.box((.05, .07, .01), (.17, .14, -.038), INK, bevel=0)


def fish(p, at, c, c2, s):
    """Nada hacia +X local."""
    x, y, z = at
    p.ball(.05 * s, at, c, scale=(1.35, .95, .55), top=c2)
    p.ext([(0, 0), (-.06 * s, .045 * s), (-.045 * s, 0), (-.06 * s, -.045 * s)][::-1], .014 * s, (x - .055 * s, y, z), c2, bevel=0)
    p.ext([(-.03 * s, 0), (.025 * s, 0), (-.02 * s, .035 * s)], .01 * s, (x, y + .04 * s, z), c2)
    p.box((.014 * s, .08 * s, .057 * s), (x + .012 * s, y - .04 * s, z), WHITE, bevel=.005)
    for t in (-1, 1):
        p.ball(.011 * s, (x + .042 * s, y + .012 * s, z + t * .02 * s), INK, sub=1)


for i, (at, c, c2, s) in enumerate((((-.2, .5, .05), '#ff7a2e', '#ffb03a', 1.25), ((.15, .58, .0), PINK, '#ffb3d1', 1), ((.05, .36, .1), '#5b6cf0', YELLOW, .95))):
    p.node(f'fish{i + 1}', at)
    fish(p, at, c, c2, s)
p.node('bubbles', (.36, .2, .08))
for i in range(6):
    p.ball(.012 + (i % 3) * .004, (.36 + math.sin(i * 2) * .02, .2 + i * .045, .08 + math.cos(i * 2) * .02), WHITE, sub=1, shade=1)
p.done()

# ================================================================ exterior
p = Piece('garden_bench')
for s in (-1, 1):
    for z in (-.18, .19):
        p.box((.07, .44, .07), (s * .62, 0, z), DARK, bevel=.014)
    p.box((.07, .06, .46), (s * .62, .39, 0), DARK, bevel=.014)
    p.box((.07, .58, .06), (s * .62, .4, -.165), DARK, bevel=.014, rot=(-5, 0, 0))
    p.box((.07, .05, .4), (s * .7, .64, .02), DARK, bevel=.016)
    p.box((.05, .22, .05), (s * .7, .43, .18), DARK, bevel=.012)
    p.ball(.035, (s * .7, .665, .21), YELLOW, sub=1)
for i in range(3):
    p.box((1.5, .045, .135), (0, .445, -.13 + i * .15), T if i != 1 else T2, bevel=.014)
for i in range(3):
    p.box((1.5, .115, .04), (0, .57 + i * .14, -.147 - i * .012), T if i != 1 else T2, bevel=.014, rot=(-5, 0, 0))
for x, r in ((-.3, .045), (0, .06), (.3, .045)):
    flower(p, (x, .765, -.128), r, WHITE if x else PINK, rot=(85, 0, 0))
p.done()

p = Piece('mailbox')
p.box((.1, .74, .1), (0, 0, -.02), WHITE, bevel=.015)
p.box((.34, .05, .36), (0, .72, 0), WOODL, bevel=.014)
p.box((.05, .22, .05), (0, .53, .06), WOODL, bevel=.01, rot=(35, 0, 0))
arc = [(-.17, 0), (.17, 0)] + [(math.cos(math.pi * k / 10) * .17, .2 + math.sin(math.pi * k / 10) * .19) for k in range(11)]
p.ext(arc, .42, (0, .77, -.02), T, bevel=.012)
p.ext([(x * .88, .012 + y * .93) for x, y in arc], .02, (0, .77, .2), T2, bevel=.006)
p.box((.07, .025, .03), (0, 1.07, .215), GOLD, bevel=.008)
p.ext(heart(.075), .015, (0, .9, .215), WHITE, bevel=.004)
p.box((.018, .22, .03), (.185, .9, .04), YELLOW, bevel=.005)
p.box((.018, .08, .12), (.185, 1.05, .085), YELLOW, bevel=.005)
p.ball(.022, (.18, .91, .04), GOLD, sub=1)
for i in range(8):
    a = i * 45
    p.leaf(.13, .05, (math.sin(R(a)) * .05, .01, -.02 + math.cos(R(a)) * .05), LEAF, rot=(-60, a, 0), bend=70, top=LEAF2, seg=3)
for i, c in enumerate((PINK, YELLOW, WHITE)):
    a = R(30 + i * 120)
    q = (math.sin(a) * .13, .0, math.cos(a) * .13)
    p.cyl(.007, .007, .16 + i * .03, q, LEAF, n=5)
    flower(p, (q[0], .17 + i * .03, q[2]), .045, c, rot=(20, 30 + i * 120, 0), eye=YELLOW if c != YELLOW else ORANGE)
p.done()

p = Piece('flower_pot')
p.lathe([(.12, 0), (.13, .015), (.175, .2), (.2, .21), (.205, .27), (.175, .27), (.165, .23), (0, .23)], (0, 0, 0), T, n=20)
for i in range(9):
    p.box((.035, .035, .012), (math.sin(R(i * 40)) * .16, .1, math.cos(R(i * 40)) * .16), WHITE, bevel=.004, rot=(-14, i * 40, 45))
p.cyl(.17, .17, .015, (0, .232, 0), '#6b4630', n=16)
for i, (x, z, h, c) in enumerate(((0, 0, .32, PINK), (.1, .05, .22, YELLOW), (-.1, .06, .24, WHITE), (.03, -.11, .26, VIOLET), (-.09, -.07, .2, ORANGE), (.0, .12, .15, '#ff8fc4'))):
    p.cyl(.009, .009, h, (x, .235, z), LEAF, n=5)
    flower(p, (x * 1.1, .24 + h, z * 1.1), .07, c, rot=(18 if z > 0 else 8, math.degrees(math.atan2(x, z + .01)), 0), eye=YELLOW if c != YELLOW else '#a8622c')
for i in range(9):
    p.leaf(.14, .06, (math.sin(R(i * 40)) * .05, .24, math.cos(R(i * 40)) * .05), LEAF, rot=(-45 + i % 3 * 8, i * 40, 0), bend=85, top=LEAF2, seg=3)
p.done()

p = Piece('fence')
for i in range(4):
    x = -.375 + i * .25
    p.ext([(-.085, 0), (.085, 0), (.085, .84), (.05, .92), (0, .985), (-.05, .92), (-.085, .84)], .055, (x, 0, .02), T, bevel=.01, shade=.78)
    for y in (.27, .67):
        p.ball(.014, (x, y, .05), METAL, sub=1)
for y in (.22, .62):
    p.box((1, .1, .05), (0, y, -.03), T2, bevel=0)
p.done()

p = Piece('swing')
for s in (-1, 1):
    for z in (-1, 1):
        a = Vector((s * .94, 0, z * .45))
        b = Vector((s * .8, 2.1, 0))
        p.tube([a, b], .05, WHITE, n=10, shade=.85)
        p.cyl(.07, .07, .05, (a.x * .98, 0, a.z * .95), YELLOW, n=10)
    p.tube([(s * .893, .7, -.3), (s * .893, .7, .3)], .032, YELLOW)
    p.ball(.085, (s * .8, 2.1, 0), YELLOW, sub=2)
p.tube([(-.8, 2.1, 0), (.8, 2.1, 0)], .055, T, n=12)
for i in range(6):
    p.cyl(.058, .058, .1, (-.62 + i * .23, 2.1, 0), WHITE, n=12, rot=(0, 0, -90))
p.node('seat', (0, 2.1, 0))
for s in (-1, 1):
    p.ring(.07, .07, .014, (s * .3, 2.1, 0), METAL, n=14, m=5, rot=(0, 0, 90))
    p.cyl(.014, .014, 1.56, (s * .3, .48, 0), '#e8c07a', n=6)
    for y in (.9, 1.02):
        p.ball(.03, (s * .3, y, 0), PINK if y < 1 else WHITE, sub=1)
p.box((.74, .055, .3), (0, .44, 0), T, bevel=.022, seg=2)
for s in (-1, 1):
    p.box((.06, .058, .302), (s * .3, .439, 0), WHITE, bevel=.015)
p.done()

p = Piece('dog_house')
p.box((.96, .07, 1.44), (0, 0, 0), WOOD2, bevel=.018)
for s in (-1, 1):
    for i in range(4):
        p.box((.05, .145, 1.2), (s * .39, .06 + i * .145, -.02), CREAM if i % 2 else '#ffe6c4', bevel=.012)
p.box((.78, .58, .05), (0, .06, -.6), CREAM, bevel=.012)
p.ext([(-.39, 0), (.39, 0), (0, .47)], .05, (0, .63, -.6), CREAM)
op = [(.2, 0), (.2, .28)] + [(math.cos(math.pi * k / 8) * .2, .28 + math.sin(math.pi * k / 8) * .2) for k in range(1, 8)] + [(-.2, .28), (-.2, 0)]
p.ext([(.4, 0), (.4, .58), (0, 1.05), (-.4, .58), (-.4, 0)] + op[::-1], .05, (0, .06, .57), CREAM)
for i in range(9):
    a = math.pi * (i / 8)
    p.box((.075, .05, .07), (math.cos(a) * .225, .34 + math.sin(a) * .225, .58), WHITE, bevel=.012, rot=(0, 0, math.degrees(a) - 90), center=True)
for s in (-1, 1):
    p.box((.05, .28, .07), (s * .225, .06, .58), WHITE, bevel=.012)
    a = math.degrees(math.atan2(.5, .43))
    for i in range(4):
        t = (i + .5) / 4
        p.box((.2, .055, 1.44), (s * .5 * (1 - t) * .93, .585 + t * .52, 0), T if i % 2 else T2, bevel=.015, rot=(0, 0, -s * (a - 6)), center=True)
p.box((.12, .07, 1.48), (0, 1.12, 0), WHITE, bevel=.022)
p.box((.26, .05, .03), (0, .73, .605), WHITE, bevel=.012, center=True)  # hueso
for s in (-1, 1):
    for t in (-1, 1):
        p.ball(.036, (s * .13, .73 + t * .025, .605), WHITE, scale=(1, 1, .5), sub=1)
FUR = '#e0a25c'
p.puff((.3, .2, .5), (0, .17, .28), FUR, r=.45)  # perrito asomado
p.ball(.14, (0, .3, .5), FUR, scale=(1.05, .92, .9))
p.ball(.075, (0, .265, .61), CREAM, scale=(1.1, .8, .9))
p.ball(.026, (0, .295, .675), INK, scale=(1.3, .9, .8), sub=1)
p.box((.035, .05, .02), (.012, .195, .66), '#ff8fa8', bevel=.008)
for s in (-1, 1):
    p.ball(.018, (s * .055, .34, .61), INK, sub=1)
    p.ball(.006, (s * .055 + .005, .347, .626), WHITE, sub=1)
    p.puff((.06, .16, .08), (s * .15, .3, .5), WOOD2, r=.45, rot=(0, 0, s * 14))
    p.puff((.09, .06, .16), (s * .09, .1, .63), CREAM, r=.45)
p.lathe([(.1, 0), (.085, .06), (.07, .06), (.06, .03), (0, .03)], (.36, .07, .62), RED, n=14)
for i in range(5):
    p.ball(.02, (.36 + math.sin(i * 1.3) * .035, .125, .62 + math.cos(i * 1.3) * .035), WOOD, sub=1)
p.done()

# ================================================================ premios
p = Piece('shell_lamp')
p.lathe([(.2, 0), (.215, .02), (.2, .06), (.12, .09), (0, .1)], (0, 0, 0), '#f3d596', n=20)
p.ext(star(.075, .45), .025, (.13, .085, .13), ORANGE, bevel=.008, rot=(-72, 30, 0))
p.ball(.03, (-.13, .09, .13), 'm:#ffffff', sub=2)
p.ball(.02, (-.07, .08, .17), 'm:#ffe6f2', sub=1)
prof = []  # caracola: conos encajados que giran y menguan
y, r = .1, .2
for i in range(7):
    a = i * 70
    h = r * .82
    cx, cz = math.sin(R(a)) * r * .06, math.cos(R(a)) * r * .06
    p.loft([(r * .55, r * .55, 0), (r * .95, r * .95, h * .3), (r, r, h * .5), (r * .82, r * .82, h * .8), (r * .5, r * .5, h * 1.1)], (cx, y, cz), 'u:#ffffff' if i % 2 == 0 else 'u:#ffe3ee', n=18, rot=(5, a, 0), shade=.85)
    if i < 5:
        for k in range(6):
            b = R(a + k * 60)
            p.ball(r * .13, (cx + math.sin(b) * r * .97, y + h * .52, cz + math.cos(b) * r * .97), WHITE, sub=1, scale=(1, 1.2, 1))
    y += h * .72
    r *= .81
p.cyl(r * .75, .008, .8 - y, (0, y, 0), 'u:#ffffff', n=8)
p.loft([(.085, .14, 0), (.1, .155, .015), (.085, .14, .03)], (.03, .215, .16), WHITE, n=18, rot=(78, 8, -15), shade=.95)
p.loft([(.07, .12, 0), (.075, .125, .02), (.05, .1, .035)], (.032, .22, .175), 'g:#fff0d0', n=18, rot=(78, 8, -15), shade=1, top='#ffd9a8')
p.done()

p = Piece('mushroom_stool')
p.lathe([(.15, 0), (.17, .03), (.12, .12), (.1, .24), (.13, .36)], (0, 0, 0), CREAM, n=18, shade=.8)
p.lathe([(.12, .33), (.23, .34), (.25, .37), (.245, .42), (.21, .5), (.14, .545), (0, .56)], (0, 0, 0), T, n=24)
p.lathe([(.12, .326), (.225, .336), (0, .335)], (0, 0, 0), '#ffe3c4', n=24)
for a, rr, s in ((20, .2, .042), (85, .205, .034), (150, .195, .045), (215, .21, .034), (285, .2, .042), (50, .1, .03), (190, .1, .036), (310, .09, .028)):
    y = .492 if rr > .15 else .546
    p.ball(s, (math.sin(R(a)) * rr, y - (.02 if rr > .15 else 0), math.cos(R(a)) * rr), WHITE, scale=(1, .4, 1), sub=2, rot=(42 if rr > .15 else 14, a, 0), shade=.95)
for i in range(6):
    p.leaf(.1, .045, (math.sin(R(i * 60)) * .15, .01, math.cos(R(i * 60)) * .15), LEAF, rot=(-65, i * 60, 0), bend=60, top=LEAF2, seg=3)
for s in (-1, 1):
    p.ball(.014, (s * .04, .22, .102), INK, scale=(1, 1.3, .6), sub=1)
    p.ball(.016, (s * .07, .19, .092), '#ff9dbb', scale=(1.2, .8, .5), sub=1)
p.done()

p = Piece('crystal_ball')
p.lathe([(.18, 0), (.2, .02), (.19, .05), (.12, .08), (.1, .11), (.15, .16), (.16, .19), (.13, .19), (0, .14)], (0, 0, 0), '#5a3aa8', n=20)
p.ring(.192, .192, .012, (0, .035, 0), GOLD, n=20, m=5)
p.ring(.158, .158, .012, (0, .18, 0), GOLD, n=20, m=5)
for i in range(6):
    p.ext(star(.03), .012, (math.sin(R(i * 60)) * .118, .1, math.cos(R(i * 60)) * .118), GOLD, rot=(0, i * 60, 0))
p.ball(.185, (0, .345, 0), 'u:#e8e8ff', sub=3, shade=.62)
p.ball(.05, (-.075, .43, .125), 'm:#ffffff', scale=(1.2, .8, .4), sub=2, rot=(-35, -30, 20), shade=1)
p.ball(.018, (.02, .465, .135), 'm:#ffffff', scale=(1, 1, .4), sub=1, rot=(-40, 0, 0), shade=1)
p.ext([(math.cos(R(a)) * .075, math.sin(R(a)) * .075) for a in range(50, 311, 20)] + [(.02 + math.cos(R(a)) * .055, math.sin(R(a)) * .055) for a in range(300, 59, -24)], .02, (.03, .33, .182), 'g:#fff3b0', shade=1)
p.node('orbit', (0, .345, 0))
for i in range(5):
    a = R(i * 72)
    p.ext(star(.032 if i % 2 else .024), .012, (math.sin(a) * .215, .345 + math.sin(a * 2) * .09, math.cos(a) * .215), 'g:#ffd23f', rot=(0, i * 72, 0), shade=1)
p.done()

p = Piece('cloud_bed')
C1 = '#ffffff'
random.seed(9)
for i in range(18):
    a = R(i * 20 + 5)
    x = math.copysign(abs(math.sin(a)) ** .55, math.sin(a)) * .8
    z = math.copysign(abs(math.cos(a)) ** .55, math.cos(a)) * .8
    s = .36 + (i % 3) * .035
    p.ball(s / 2, (x, s * .46, z), C1, scale=(1.05, .92, 1.05), sub=2, shade=.8)
p.box((1.5, .3, 1.5), (0, .02, 0), C1, bevel=.1)
p.puff((1.66, .26, 1.72), (0, .36, 0), WHITE, r=.45, shade=.9)
p.puff((1.7, .2, 1.18), (0, .41, .26), T, r=.45)
p.puff((1.71, .13, .26), (0, .455, -.32), WHITE, r=.46)
for i, (x, z) in enumerate(((-.5, .05), (.1, .1), (.55, .35), (-.2, .45), (-.6, .6), (.3, .65))):
    if i % 2:
        p.ext(star(.09), .014, (x, .512, z), YELLOW, rot=(-90, i * 20, 0), shade=1)
    else:
        for dx, dz, rr in ((-.07, 0, .06), (.06, .01, .065), (0, -.04, .07)):
            p.ext(disc(rr, 12), .014, (x + dx, .512, z + dz), WHITE, rot=(-90, 0, 0), shade=1)
for i, c in enumerate(RAINBOW[:6]):  # cabecero arcoíris
    ro, ri = .8 - i * .07, .8 - (i + 1) * .07
    pts = [(math.cos(math.pi * k / 20) * ro, math.sin(math.pi * k / 20) * ro) for k in range(21)] + [(math.cos(math.pi * k / 20) * ri, math.sin(math.pi * k / 20) * ri) for k in range(20, -1, -1)]
    p.ext(pts, .1 - abs(i - 2.5) * .008, (0, .19, -.9), c, bevel=.008, shade=.92)
for s in (-1, 1):
    p.ball(.17, (s * .62, .42, -.83), C1, scale=(1.3, .9, .9), shade=.88)
    p.ball(.13, (s * .82, .36, -.82), C1, scale=(1.2, .9, 1), shade=.88)
    p.puff((.62, .18, .36), (s * .36, .56, -.6), CREAM, r=.48, rot=(16, 0, 0))
p.done()

p = Piece('star_trophy')
p.box((.42, .1, .42), (0, 0, 0), WOOD2, bevel=.018)
p.box((.34, .1, .34), (0, .095, 0), '#5a3aa8', bevel=.015)
p.box((.2, .055, .01), (0, .12, .17), GOLD, bevel=.004)
p.lathe([(.12, .19), (.13, .21), (.05, .25), (.035, .32), (.06, .37), (.035, .42), (.09, .47), (.1, .5), (0, .5)], (0, 0, 0), GOLD, n=18)
p.ext(star(.245, .5), .12, (0, .735, 0), T, bevel=.022, shade=.86)
for z in (-1, 1):
    for s in (-1, 1):
        p.ball(.02, (s * .055, .755, z * .061), INK, scale=(1, 1.4, .4), sub=1)
        p.ball(.024, (s * .095, .715, z * .06), '#ff9dbb', scale=(1.2, .8, .3), sub=1)
    for k in (-1, 0, 1):
        p.box((.022, .011, .008), (k * .017, .7 + abs(k) * .006, z * .062), INK, bevel=.003, rot=(0, 0, k * 32), center=True)
for i in range(4):
    a = R(45 + i * 90)
    p.ext(star(.05), .03, (math.sin(a) * .16, .245, math.cos(a) * .16), GOLD, bevel=.008, rot=(0, 45 + i * 90, 0))
p.done()

# ================================================================ exportar
missing, extra = set(CATALOG) - set(MADE), set(MADE) - set(CATALOG)
if missing or extra:
    raise SystemExit(f'No coincide con build.ts. Faltan: {missing} Sobran: {extra}')
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_normals=True,
                          export_texcoords=False, export_materials='EXPORT', export_vertex_color='ACTIVE', export_all_vertex_colors=False,
                          export_animations=False, export_skins=False, export_morph=False)
print('OK', OUT, len(MADE), 'muebles', round(os.path.getsize(OUT) / 1e6, 2), 'MB')

# ================================================================ miniaturas
want = os.environ.get('THUMBS', '')
if want == '0':
    raise SystemExit(0)
sc = bpy.context.scene
sc.render.engine = 'BLENDER_EEVEE'
sc.eevee.taa_render_samples = 40
sc.render.resolution_x = sc.render.resolution_y = 192
sc.render.film_transparent = True
sc.render.image_settings.file_format = 'WEBP'
sc.render.image_settings.color_mode = 'RGBA'
sc.render.image_settings.quality = 88
sc.view_settings.view_transform = 'Standard'
world = bpy.data.worlds.new('w')
sc.world = world
world.use_nodes = True
world.node_tree.nodes['Background'].inputs[0].default_value = (.86, .92, 1, 1)
world.node_tree.nodes['Background'].inputs[1].default_value = .62
for kind, (rx, ry, rz), e in (('key', (48, 0, 38), 2.5), ('rim', (60, 0, 215), 1.0)):
    l = bpy.data.objects.new(kind, bpy.data.lights.new(kind, 'SUN'))
    l.data.energy = e
    l.data.angle = .15
    l.rotation_euler = [R(v) for v in (rx, ry, rz)]
    sc.collection.objects.link(l)
TINTS = []
for k, mat in MATS.items():
    mat.use_nodes = True
    nt = mat.node_tree
    b = nt.nodes['Principled BSDF']
    vc = nt.nodes.new('ShaderNodeVertexColor')
    vc.layer_name = 'Color'
    b.inputs['Roughness'].default_value = .45 if k in 'ma' else .65
    out = vc.outputs[0]
    if k in 'tu':
        mul = nt.nodes.new('ShaderNodeMix')
        mul.data_type, mul.blend_type = 'RGBA', 'MULTIPLY'
        mul.inputs[0].default_value = 1
        nt.links.new(out, mul.inputs[6])
        TINTS.append(mul.inputs[7])
        out = mul.outputs[2]
    if k == 's':
        out = None
        tc, sep, ramp = (nt.nodes.new('ShaderNode' + n) for n in ('TexCoord', 'SeparateXYZ', 'ValToRGB'))
        nt.links.new(tc.outputs['Generated'], sep.inputs[0])
        nt.links.new(sep.outputs[2], ramp.inputs[0])  # franjas: colina, mar y cielo
        ramp.color_ramp.interpolation = 'CONSTANT'
        for i, (at, c) in enumerate(((.0, '#3fae52'), (.55, '#6fd05c'), (.62, '#ffb3d1'), (.72, '#ffd9a8'), (.82, '#8fdcff'))):
            e = ramp.color_ramp.elements[0] if i == 0 else ramp.color_ramp.elements.new(at)
            e.position, e.color = at, (*lin(c), 1)
        ramp.color_ramp.elements.remove(ramp.color_ramp.elements[-1])
        nt.links.new(ramp.outputs[0], b.inputs['Emission Color'])
        b.inputs['Base Color'].default_value = (0, 0, 0, 1)
        b.inputs['Emission Strength'].default_value = 1
    if out:
        nt.links.new(out, b.inputs['Base Color'])
    if k in 'ug':
        nt.links.new(out, b.inputs['Emission Color'])
        b.inputs['Emission Strength'].default_value = .35
    if k in 'aw':
        b.inputs['Alpha'].default_value = .22 if k == 'a' else .55
        mat.surface_render_method = 'BLENDED'
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
cam.data.type = 'ORTHO'
sc.collection.objects.link(cam)
sc.camera = cam
roots = [o for o in sc.objects if o.type == 'MESH']
os.makedirs(THUMBS, exist_ok=True)
for id in MADE:
    if want and id not in want.split(','):
        continue
    for s in TINTS:
        s.default_value = (*lin(CATALOG[id][1]), 1)
    pts = []
    for o in roots:
        own = o.name == id or o.name.startswith(id + '__')
        o.hide_render = not own or '__note' in o.name
        if own and not o.hide_render:
            pts += [o.matrix_basis @ v.co for v in o.data.vertices]
    tilt = 38 if id.startswith('rug') else 68
    yaw = 18 if CATALOG[id][2] else 32
    cam.rotation_euler = Euler((R(tilt), 0, R(yaw)), 'XYZ')
    M = cam.rotation_euler.to_matrix()
    q = [M.transposed() @ v for v in pts]
    lo, hi = [min(v[i] for v in q) for i in range(3)], [max(v[i] for v in q) for i in range(3)]
    cam.data.ortho_scale = max(hi[0] - lo[0], hi[1] - lo[1]) * 1.07
    cam.location = M @ Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, hi[2] + 5))
    sc.render.filepath = os.path.join(THUMBS, id + '.webp')
    bpy.ops.render.render(write_still=True)
print('OK miniaturas')
