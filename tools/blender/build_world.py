"""Genera public/models/props.glb (props del mundo). Uso: npm run models -- world
Se modela en coordenadas del juego (Y arriba, frente +Z) y al final se pasa a Blender (Z arriba, frente -Y).
Todo el color va en vértices: un único material, una malla por prop => instanciable en una sola draw call."""
import bpy, bmesh, math, os, random
from mathutils import Matrix, Vector, Euler, noise

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'public', 'models', 'props.glb'))
R = math.radians
RAINBOW = ['#ff5a6e', '#ff9440', '#ffd23f', '#7fdc5a', '#35cfd0', '#4b8dff', '#a06bff']

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
MAT = bpy.data.materials.new('props')


def lin(h):
    v = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return Vector([c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in v])


def mix(a, b, t):
    return '#' + ''.join('%02x' % round(int(a[i:i + 2], 16) * (1 - t) + int(b[i:i + 2], 16) * t) for i in (1, 3, 5))


class Prop:
    def __init__(self, name, angle=50):
        self.name, self.angle = name, angle
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.float_color.new('Color')

    def add(self, bm, color, at, rot=(0, 0, 0), shade=.8, top=None):
        """Copia una pieza: degradado vertical (oclusión falsa) y transformación."""
        ys = [v.co.y for v in bm.verts]
        lo, hi = min(ys), max(ys)
        c1 = lin(top or color)
        c0 = lin(color) * shade
        M = Matrix.Translation(at) @ Euler([R(a) for a in rot], 'ZXY').to_matrix().to_4x4()
        vs = {v: self.bm.verts.new(M @ v.co) for v in bm.verts}
        for f in bm.faces:
            nf = self.bm.faces.new([vs[v] for v in f.verts])
            nf.smooth = True
            for l, s in zip(nf.loops, f.loops):
                c = c0.lerp(c1, (s.vert.co.y - lo) / max(1e-6, hi - lo))
                l[self.col] = (c.x, c.y, c.z, 1)
        bm.free()

    def box(self, size, at, color, bevel=.05, seg=1, rot=(0, 0, 0), center=False, taper=1, **k):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            t = taper if v.co.y > 0 else 1
            v.co = Vector((v.co.x * size[0] * t, (v.co.y + (0 if center else .5)) * size[1], v.co.z * size[2] * t))
        if bevel:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * .49), segments=seg, profile=.5, affect='EDGES', clamp_overlap=True)
        self.add(bm, color, at, rot, **k)

    def puff(self, size, at, color, rot=(0, 0, 0), seg=2, **k):
        self.box(size, at, color, bevel=min(size) * .36, seg=seg, rot=rot, center=True, **k)

    def cyl(self, r1, r2, h, at, color, n=12, bevel=0, rot=(0, 0, 0), **k):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r1, radius2=r2, depth=h)
        bmesh.ops.transform(bm, matrix=Matrix.Translation((0, h / 2, 0)) @ Matrix.Rotation(R(-90), 4, 'X') @ Matrix.Rotation(R(180 / n), 4, 'Z'), verts=bm.verts)
        if bevel:
            es = [e for e in bm.edges if len(e.link_faces) == 2 and any(len(f.verts) > 4 or n <= 4 for f in e.link_faces)]
            bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=2 if bevel > .05 else 1, profile=.5, affect='EDGES', clamp_overlap=True)
        self.add(bm, color, at, rot, **k)

    def ball(self, r, at, color, scale=(1, 1, 1), sub=2, wob=0, rot=(0, 0, 0), cut=None, **k):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
        for v in bm.verts:
            if wob:
                v.co *= 1 + wob * noise.noise(v.co / r * 1.3 + Vector(at) * 3.1)
            v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
            if cut is not None and v.co.y < cut:
                v.co.y = cut
        self.add(bm, color, at, rot, **k)

    def ext(self, pts, depth, at, color, bevel=0, rot=(0, 0, 0), **k):
        """Extruye un polígono XY (antihorario) centrado en Z."""
        bm = bmesh.new()
        a = [bm.verts.new((x, y, -depth / 2)) for x, y in pts]
        b = [bm.verts.new((x, y, depth / 2)) for x, y in pts]
        bm.faces.new(a[::-1])
        bm.faces.new(b)
        for i in range(len(pts)):
            j = (i + 1) % len(pts)
            bm.faces.new((a[i], a[j], b[j], b[i]))
        if bevel:
            es = [e for e in bm.edges if any(len(f.verts) > 4 or len(pts) <= 4 for f in e.link_faces)]
            bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=1, profile=.5, affect='EDGES', clamp_overlap=True)
        self.add(bm, color, at, rot, **k)

    def done(self):
        bm = self.bm
        bmesh.ops.transform(bm, matrix=Matrix.Rotation(R(90), 4, 'X'), verts=bm.verts)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        me.set_sharp_from_angle(angle=R(self.angle))
        me.color_attributes.active_color_index = 0
        me.color_attributes.render_color_index = 0
        me.materials.append(MAT)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        m = ob.modifiers.new('wn', 'WEIGHTED_NORMAL')
        m.keep_sharp = True
        me.calc_loop_triangles()
        lo = [min(v.co[i] for v in me.vertices) for i in range(3)]
        hi = [max(v.co[i] for v in me.vertices) for i in range(3)]
        print('PROP %-15s tris %5d  x[%.2f %.2f] y[%.2f %.2f] z[%.2f %.2f]' % (self.name, len(me.loop_triangles), lo[0], hi[0], lo[2], hi[2], -hi[1], -lo[1]))


def star_pts(r, inner=.52, n=5):
    return [(math.sin(math.pi * i / n) * (r if i % 2 == 0 else r * inner), math.cos(math.pi * i / n) * (r if i % 2 == 0 else r * inner)) for i in range(2 * n)][::-1]


# ---------------------------------------------------------------- vegetación
def tree(name, leaf, light, trunk='#8a5a3c', extra=None):
    p = Prop(name)
    p.cyl(.34, .24, 2.2, (0, 0, 0), trunk, n=8, shade=.65)
    for a in (20, 140, 260):
        p.box((.26, .34, .55), (math.sin(R(a)) * .3, 0, math.cos(R(a)) * .3), trunk, bevel=.08, rot=(18, a, 0), shade=.65)
    p.cyl(.13, .1, 1.1, (.1, 1.5, 0), trunk, n=6, rot=(0, 0, -50))
    p.puff((2.9, 2.1, 2.8), (0, 3.1, 0), leaf, rot=(4, 15, -3), shade=.6)
    p.puff((1.7, 1.5, 1.7), (1.2, 2.75, .45), leaf, rot=(8, 40, 6), shade=.62, top=light)
    p.puff((1.6, 1.4, 1.6), (-1.15, 2.95, -.4), leaf, rot=(-6, 70, 6), shade=.62, top=light)
    p.puff((2, 1.5, 2), (-.1, 4.2, .1), leaf, rot=(-5, 50, 4), shade=.85, top=light)
    if extra:
        random.seed(5)
        for i in range(12):
            a, h = i * 2.4, 2.5 + (i % 5) * .48
            r = 1.45 if h < 3.7 else .98
            p.ball(.17, (math.sin(a) * r, h, math.cos(a) * r), extra, sub=1)
    p.done()


tree('tree_round', '#4fb848', '#8fe05a', extra='#ff6b6b')
tree('tree_teal', '#1fae96', '#63e2b4')
tree('tree_blossom', '#ff74b4', '#ffa3cf', trunk='#7a5150')

p = Prop('tree_pine')
p.cyl(.3, .24, 1.3, (0, 0, 0), '#80533a', n=8, shade=.65)
for i, (w, h, y) in enumerate([(2.9, 1.7, .95), (2.4, 1.6, 1.95), (1.85, 1.5, 2.9), (1.25, 1.5, 3.8)]):
    p.box((w, h, w), (0, y, 0), '#27a86c', bevel=.16, seg=2, rot=(0, 12 + i * 23, 0), taper=.28, shade=.68, top='#6fdc92')
p.done()

p = Prop('palm')
x = 0
for i in range(7):
    p.cyl(.27 - i * .015, .31 - i * .015, .72, (x, i * .64, 0), '#c08a55' if i % 2 else '#d19c63', n=8, rot=(0, 0, -5 - i * 1.6), shade=.7)
    x += math.sin(R(5 + i * 1.6)) * .64
top = (x, 4.45, 0)
for i in range(8):
    a = i * 45 + (8 if i % 2 else 0)
    r0, y0 = 0, 0
    for j, (ln, tilt, w) in enumerate([(.95, -22, .5), (.95, 12, .62), (.85, 42, .4)]):
        cz, cy = math.cos(R(tilt)) * ln, -math.sin(R(tilt)) * ln
        c = (top[0] + math.sin(R(a)) * (r0 + cz / 2), top[1] + y0 + cy / 2, top[2] + math.cos(R(a)) * (r0 + cz / 2))
        p.box((w, .11, ln * 1.08), c, '#35b45c' if i % 2 else '#4cc95f', bevel=.05, rot=(tilt, a, 0), center=True, shade=.75, top='#93e36a')
        r0 += cz
        y0 += cy
for a in (0, 120, 240):
    p.ball(.2, (top[0] + math.sin(R(a)) * .27, 4.25, math.cos(R(a)) * .27), '#8a5a3c', sub=1)
p.done()

p = Prop('bush')
p.puff((1.3, 1.0, 1.1), (0, .45, 0), '#45b04e', shade=.6, top='#8be060', rot=(0, 10, 0))
p.puff((.9, .75, .9), (.62, .32, .15), '#3da653', shade=.6, top='#7ad65c', rot=(0, 35, 0))
p.puff((.85, .7, .85), (-.6, .32, .1), '#3da653', shade=.6, top='#7ad65c', rot=(0, 60, 0))
for i, a in enumerate((.3, 1.4, 2.6, 3.9, 5.2)):
    p.ball(.09, (math.sin(a) * .55, .72 + (i % 2) * .12, math.cos(a) * .42), '#ffffff' if i % 2 else '#ff8fc4', sub=1)
p.done()

for name, cols in (('flowers_pink', ('#ff6fb5', '#ffa5d2', '#ffffff')), ('flowers_sun', ('#ffd23f', '#ff9440', '#fff2b0')), ('flowers_blue', ('#6b8bff', '#b98cff', '#8fe3ff'))):
    p = Prop(name)
    for i, (x, z, h) in enumerate(((0, .05, .5), (.32, .2, .36), (-.3, .18, .42), (.12, -.3, .38), (-.24, -.22, .3))):
        p.box((.05, h, .05), (x, 0, z), '#3f9f48', bevel=0)
        p.box((.26, .04, .1), (x + .08, h * .3, z), '#56bf52', bevel=0, rot=(0, i * 50, 20))
        c = cols[i % 3]
        for k in range(5):
            a = k * 72 + i * 17
            p.box((.12, .05, .15), (x + math.sin(R(a)) * .105, h, z + math.cos(R(a)) * .105), c, bevel=0, rot=(-18, a, 0), shade=.9)
        p.box((.11, .1, .11), (x, h - .01, z), '#ffd23f' if c != '#ffd23f' else '#a8622c', bevel=.03, rot=(0, 45, 0))
    p.done()

p = Prop('grass_tuft')
for i in range(7):
    a = i * 51
    p.cyl(.06, .008, .34 + (i % 3) * .1, (math.sin(R(a)) * .1, 0, math.cos(R(a)) * .1), '#4aa845', n=4, rot=(18, a, 0), shade=.75, top='#a2e566')
p.done()


def mushroom(name, s, cap, light):
    p = Prop(name)
    p.cyl(.24 * s, .17 * s, .62 * s, (0, 0, 0), '#fff0d8', n=10, bevel=.04 * s, shade=.75)
    p.ball(.62 * s, (0, .58 * s, 0), cap, scale=(1, .78, 1), cut=0, shade=.8, top=light)
    p.cyl(.5 * s, .58 * s, .06 * s, (0, .54 * s, 0), '#ffe3c4', n=16)
    for a, e, r in ((0, 40, .12), (75, 28, .09), (140, 45, .11), (215, 30, .12), (290, 42, .1), (30, 78, .13)):
        q = Vector((math.sin(R(a)) * math.cos(R(e)), math.sin(R(e)) * .78, math.cos(R(a)) * math.cos(R(e)))) * .61 * s
        p.ball(r * s, (q.x, .58 * s + q.y, q.z), '#ffffff', scale=(1, .45, 1), sub=1, rot=(90 - e, a, 0), shade=.95)
    p.done()


mushroom('mushroom', .8, '#ff5a5a', '#ff8a70')
mushroom('mushroom_big', 2, '#8c5bff', '#d68cff')

# ---------------------------------------------------------------- rocas y cristales
for name, size, col in (('rock_a', (1.7, 1.15, 1.4), '#9a9bb8'), ('rock_b', (1.0, .8, 1.1), '#aaa4c2')):
    p = Prop(name, angle=20)
    p.box(size, (0, -.08, 0), col, bevel=.24, rot=(0, 12, 3), taper=.72, shade=.6, top='#cdcbe0')
    p.box([s * .55 for s in size], (size[0] * .52, -.05, size[2] * .2), col, bevel=.14, rot=(0, 50, -5), taper=.7, shade=.6, top='#c3c0d8')
    p.box((size[0] * .5, .07, size[2] * .42), (-.05, size[1] - .13, 0), '#7fcf62', bevel=.03, rot=(0, 20, 3), shade=.9)
    p.done()


def crystal(name, items, base):
    """Blanco grisáceo: el tinte llega por instancia, así un solo prop da todos los colores."""
    p = Prop(name, angle=10)
    for x, z, r, h, tx, tz in items:
        p.cyl(r * .72, r, h * .68, (x, -.05, z), '#d9d9ee', n=6, rot=(tx, 0, tz), shade=.55, top='#ffffff')
        M = Euler((R(tx), 0, R(tz)), 'ZXY').to_matrix()
        q = M @ Vector((0, h * .68, 0))
        p.cyl(r, .02, h * .32, (x + q.x, q.y - .05, z + q.z), '#f0f0ff', n=6, rot=(tx, 0, tz), shade=.9, top='#ffffff')
    for i in range(base):
        a = i * 2.4
        p.box((.4, .22, .36), (math.sin(a) * items[0][2] * 1.5, -.05, math.cos(a) * items[0][2] * 1.5), '#8f88b8', bevel=.08, rot=(0, i * 40, 0))
    p.done()


crystal('crystal', [(0, 0, .3, 1.7, 0, 3), (.38, .1, .2, 1.05, 8, -24), (-.36, .12, .18, .95, 10, 26), (.05, .36, .15, .7, 30, -5), (-.05, -.34, .18, .85, -26, 6)], 4)
crystal('crystal_big', [(0, 0, .95, 6.2, 0, 3), (1.15, .3, .6, 3.8, 6, -17), (-1.1, .25, .55, 3.4, 8, 18), (.2, 1.15, .42, 2.3, 24, -4), (-.3, -1.05, .5, 3, -18, 6)], 6)

# ---------------------------------------------------------------- casas (frente +Z)
WOOD, WOOD2 = '#a8703f', '#8a5630'


def window(p, x, y, z, w=1.1, h=1.1, frame='#ffffff', box=None, side=0):
    """side: giro Y de la fachada; x,z en el plano de esa fachada."""
    def at(u, v, d):
        a = R(side)
        return (math.cos(a) * u + math.sin(a) * d, v, -math.sin(a) * u + math.cos(a) * d)
    r = (0, side, 0)
    p.box((w + .24, h + .24, .14), at(x, y - .12, z), frame, bevel=.03, rot=r, shade=.92)
    p.box((w, h, .1), at(x, y, z + .05), '#5fc3f2', bevel=0, rot=r, shade=.85, top='#c9f3ff')
    p.box((.08, h, .1), at(x, y, z + .08), frame, bevel=0, rot=r)
    p.box((w, .08, .1), at(x, y + h / 2, z + .08), frame, bevel=0, rot=r)
    p.box((w + .4, .1, .24), at(x, y - .2, z + .06), frame, bevel=.03, rot=r)
    if box:
        p.box((w + .2, .26, .32), at(x, y - .46, z + .2), WOOD, bevel=.04, rot=r)
        for i in range(4):
            u = x - w / 2 + .12 + i * (w - .24) / 3
            p.box((.26, .22, .26), at(u, y - .24, z + .22), '#4fb848', bevel=.07, rot=r)
            p.box((.17, .15, .17), at(u, y - .08, z + .24), box if i % 2 else '#ffffff', bevel=.05, rot=(0, side + 30, 0))


def door(p, x, z, col, w=1.3, h=2.1, frame='#ffffff'):
    p.box((w + .3, h + .15, .16), (x, .2, z), frame, bevel=.04, shade=.9)
    p.box((w, h, .12), (x, .2, z + .07), col, bevel=.03)
    for dy in (.25, 1.15):
        p.box((w * .66, h * .32, .06), (x, .2 + dy, z + .12), mix(col, '#ffffff', .25), bevel=.02)
    p.ball(.08, (x + w * .36, 1.2, z + .2), '#ffd23f', sub=1)
    p.box((w + .9, .2, .8), (x, 0, z + .3), '#d9d2e6', bevel=.05)


def walls(p, w, h, d, col, trim):
    p.box((w + .3, .4, d + .3), (0, 0, 0), '#b9b2cc', bevel=.06)
    p.box((w, h, d), (0, 0, 0), col, bevel=.05, shade=.82)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((.3, h, .3), (sx * (w / 2 - .06), 0, sz * (d / 2 - .06)), trim, bevel=.05, shade=.85)


def gable(p, w, h, d, rise, col, col2, wallcol, over=.45):
    """Cumbrera a lo largo de X; tejas en hileras escalonadas."""
    hd = d / 2 + over
    ang = math.degrees(math.atan2(rise, d / 2))
    p.ext([(-d / 2, 0), (d / 2, 0), (0, rise)], w - .1, (0, h - .02, 0), wallcol, rot=(0, 90, 0), shade=.95)
    L = math.hypot(hd, rise * hd / (d / 2))
    n = 5
    for s in (-1, 1):
        for i in range(n):
            t = (i + .5) / n
            c = (0, h + rise - math.sin(R(ang)) * L * t + .1, s * math.cos(R(ang)) * L * t)
            p.box((w + 2 * over + (.06 if i % 2 else 0), .17, L / n + .12), c, col if i % 2 else col2, bevel=.05, rot=(s * (ang - 5), 0, 0), center=True, shade=.85)
    p.box((w + 2 * over + .1, .26, .42), (0, h + rise + .02, 0), mix(col, '#ffffff', .35), bevel=.08)


# Casa 1: tejado a dos aguas coral
p = Prop('house_gable')
walls(p, 6, 3.1, 5, '#fff0d2', WOOD)
gable(p, 6, 3.1, 5, 2.1, '#ff6a5c', '#ff8570', '#ffe2b0')
door(p, 0, 2.5, '#35b8b0')
window(p, -1.95, 1.25, 2.5, box='#ff6fb5')
window(p, 1.95, 1.25, 2.5, box='#ffd23f')
window(p, 0, 1.3, 3, side=90, box='#ff6fb5')
window(p, 0, 1.3, 3, side=-90, box='#ff6fb5')
window(p, 0, 1.3, 2.5, w=1.6, side=180)
p.box((.8, 1.9, .8), (-1.9, 4.1, -1), '#e4a07a', bevel=.05)
p.box((1, .22, 1), (-1.9, 5.95, -1), '#fff0d2', bevel=.05)
p.done()

# Casa 2: torre violeta con tejado piramidal
p = Prop('house_tower')
walls(p, 5, 4.4, 5, '#d9c8ff', '#ffffff')
p.box((5.2, .2, 5.2), (0, 2.6, 0), '#ffffff', bevel=.05)
for i, (w, y) in enumerate([(6.1, 4.3), (5, 5.05), (3.9, 5.8), (2.8, 6.55), (1.7, 7.3)]):
    p.box((w, .86, w), (0, y, 0), '#5b6cf0' if i % 2 else '#7a83ff', bevel=.08, taper=.8, shade=.8)
p.cyl(.07, .05, 1.1, (0, 8.1, 0), '#ffd23f', n=6)
p.ext(star_pts(.42), .16, (0, 9.4, 0), '#ffd23f', bevel=.03)
door(p, 0, 2.5, '#ff6fb5')
window(p, -1.6, 1.2, 2.5, w=.85)
window(p, 1.6, 1.2, 2.5, w=.85)
window(p, 0, 3.05, 2.5, w=1.4, h=.9, box='#ffd23f')
for s in (90, -90, 180):
    window(p, 0, 1.2, 2.5, side=s)
    window(p, 0, 3.05, 2.5, side=s, h=.9)
p.done()

# Casa 3: cúpula redondeada (casa seta) menta
p = Prop('house_dome')
walls(p, 5.6, 2.9, 5, '#c9f5df', '#ffffff')
p.box((6.7, 1.3, 6.1), (0, 2.8, 0), '#ff8ac0', bevel=.5, seg=3, taper=.93, shade=.72)
p.box((5.7, 1.2, 5.1), (0, 3.8, 0), '#ff9ccb', bevel=.5, seg=3, taper=.8, shade=.9)
p.box((3.8, .9, 3.4), (0, 4.75, 0), '#ffb2d8', bevel=.4, seg=3, taper=.75, shade=.92)
for x, y, z, s in ((-2.2, 3.1, 3.02, .7), (.3, 3.4, 3.0, .5), (2.3, 3.0, 3.02, .75)):
    p.box((s, s, .1), (x, y, z), '#fff5fa', bevel=.045, rot=(-5, 0, 0))
for x, z, s in ((3.32, -1.2, .8), (3.32, 1.4, .6), (-3.32, 0.2, .9)):
    p.box((.1, s, s), (x, 3.1, z), '#fff5fa', bevel=.045)
door(p, -1.2, 2.5, '#8c5bff')
window(p, 1.4, 1.2, 2.5, w=1.6, box='#ffd23f')
for s in (90, -90):
    window(p, 0, 1.2, 2.8, side=s)
window(p, 0, 1.2, 2.5, side=180, w=1.6)
p.done()

# Tienda: azotea, toldo a rayas y letrero con estrella
p = Prop('shop')
walls(p, 6.4, 3.4, 5, '#ffd98a', '#ffffff')
p.box((6.9, .45, 5.5), (0, 3.35, 0), '#2ec4b6', bevel=.08)
p.box((6.1, .12, 4.7), (0, 3.72, 0), '#c8f0e6', bevel=0)
for i in range(8):
    p.box((.8, .14, 1.5), (-2.8 + i * .8, 2.72, 3.12), '#ff5a6e' if i % 2 else '#ffffff', bevel=.03, rot=(22, 0, 0), center=True, shade=.92)
    p.box((.8, .3, .08), (-2.8 + i * .8, 2.2, 3.82), '#ff5a6e' if i % 2 else '#ffffff', bevel=.03)
p.box((3.4, 1.3, .3), (0, 3.95, 2.3), '#5b6cf0', bevel=.1)
p.ext(star_pts(.48), .14, (0, 4.6, 2.5), '#ffd23f', bevel=.03)
for x in (-1.15, 1.15):
    p.ext(star_pts(.27), .1, (x, 4.6, 2.48), '#ffffff', bevel=.02)
door(p, 2, 2.5, '#ff8a3d')
window(p, -1.1, .85, 2.5, w=3, h=1.4)
for i, c in enumerate(('#ff6fb5', '#ffd23f', '#7fdc5a', '#4b8dff')):
    p.box((.42, .4, .3), (-2.2 + i * .74, .82, 2.62), c, bevel=.08)
for s in (90, -90):
    window(p, 0, 1.3, 3.2, side=s, w=1.6)
window(p, 0, 1.3, 2.5, side=180, w=1.6)
p.done()

# Puesto de mercado
p = Prop('stall')
p.box((2.6, .95, 1.1), (0, 0, 0), WOOD, bevel=.05)
p.box((2.8, .12, 1.3), (0, .92, 0), '#e0b070', bevel=.04)
for x in (-1.25, 1.25):
    for z in (-.5, .5):
        p.box((.12, 2.4, .12), (x, 0, z), '#ffffff', bevel=.02)
for i in range(6):
    c = RAINBOW[i]
    p.box((.5, .1, 1.05), (-1.25 + i * .5, 2.5, .45), c, bevel=.02, rot=(20, 0, 0), center=True, shade=.95)
    p.box((.5, .1, 1.05), (-1.25 + i * .5, 2.5, -.45), c, bevel=.02, rot=(-20, 0, 0), center=True, shade=.95)
for i, c in enumerate(('#ff5a5a', '#ffb03a', '#8ddb4f')):
    p.box((.72, .22, .8), (-.85 + i * .85, 1.03, 0), WOOD2, bevel=.03)
    for k in range(5):
        p.ball(.15, (-1.05 + i * .85 + (k % 3) * .2, 1.3 + (k > 2) * .1, -.15 + (k > 2) * .22), c, sub=1)
p.done()

# ---------------------------------------------------------------- plaza
p = Prop('fountain')
STONE = '#e6def5'
p.cyl(3, 3, .5, (0, 0, 0), STONE, n=8, bevel=.06, shade=.75)
for i in range(8):  # borde
    a = i * 45
    p.box((2.52, .2, .55), (math.sin(R(a)) * 2.58, .45, math.cos(R(a)) * 2.58), mix(RAINBOW[i % 7], '#ffffff', .25), bevel=.06, rot=(0, a, 0))
p.cyl(2.45, 2.45, .06, (0, .5, 0), '#3fc6ee', n=8, top='#7be4ff')
p.cyl(.6, .42, 1.5, (0, .4, 0), STONE, n=8, bevel=.05)
p.cyl(.6, 1.55, .5, (0, 1.65, 0), STONE, n=8, bevel=.06, shade=.7)
p.cyl(1.35, 1.35, .05, (0, 2.12, 0), '#58d3f5', n=8, top='#8feaff')
p.cyl(.34, .24, .8, (0, 2.1, 0), STONE, n=8, bevel=.04)
p.ext(star_pts(.62), .3, (0, 3.42, 0), '#ffd23f', bevel=.07, shade=.9)
p.done()

p = Prop('arch', angle=35)
r = 5.0
for i, c in enumerate(RAINBOW):
    ro, ri = r - i * .27, r - (i + 1) * .27
    n = 28
    pts = [(ro, 0)] + [(math.cos(math.pi * k / n) * ro, 1.5 + math.sin(math.pi * k / n) * ro) for k in range(n + 1)] + [(-ro, 0), (-ri, 0)]
    pts += [(math.cos(math.pi * k / n) * ri, 1.5 + math.sin(math.pi * k / n) * ri) for k in range(n, -1, -1)] + [(ri, 0)]
    p.ext(pts, 1.3 - abs(i - 3) * .12, (0, 0, 0), c, shade=.92)
for s in (-1, 1):
    p.box((2.5, .75, 1.9), (s * 4.05, 0, 0), '#f4eeff', bevel=.1, seg=2, shade=.8)
    p.puff((1.2, .8, .9), (s * 4.75, .95, .55), '#ffffff', shade=.88)
    p.puff((1, .7, .9), (s * 3.6, .9, .6), '#ffffff', shade=.88, rot=(0, 20, 0))
    p.puff((1.3, .8, .9), (s * 4.2, .95, -.6), '#ffffff', shade=.88)
p.done()

p = Prop('lamp')
p.box((.5, .25, .5), (0, 0, 0), '#4a4f7a', bevel=.05)
p.cyl(.09, .07, 2.7, (0, .2, 0), '#5a6092', n=8)
p.box((.62, .1, .62), (0, 2.85, 0), '#4a4f7a', bevel=.03)
p.box((.46, .6, .46), (0, 2.95, 0), '#ffe28a', bevel=.05, shade=1, top='#fff6cf')
for x in (-.24, .24):
    for z in (-.24, .24):
        p.box((.06, .6, .06), (x, 2.95, z), '#4a4f7a', bevel=0)
p.box((.74, .28, .74), (0, 3.52, 0), '#ff6fb5', bevel=.05, taper=.4)
p.done()

p = Prop('bench')
for x in (-.75, .75):
    p.box((.14, .42, .55), (x, 0, 0), '#5a6092', bevel=.03)
    p.box((.12, .6, .1), (x, .42, -.27), '#5a6092', bevel=.03, rot=(-8, 0, 0))
for i in range(3):
    p.box((2, .08, .18), (0, .42, -.2 + i * .2), ('#ff9440', '#ffd23f', '#35cfd0')[i], bevel=.025)
for i in range(2):
    p.box((2, .2, .08), (0, .62 + i * .25, -.29 - i * .035), ('#ff6fb5', '#a06bff')[i], bevel=.025, rot=(-8, 0, 0))
p.done()

p = Prop('fence')
for x in (-.75, 0, .75):
    p.box((.2, .85, .12), (x, 0, 0), '#ffffff', bevel=.03, shade=.8)
    p.ext([(-.1, 0), (.1, 0), (0, .13)], .12, (x, .84, 0), '#ffffff')
for y in (.25, .6):
    p.box((1.5, .12, .07), (0, y, -.04), '#f3eefc', bevel=.02)
p.done()

# Señal: tablero liso; el texto lo pinta World.ts sobre la cara +Z
p = Prop('sign')
p.box((.18, 1.22, .18), (0, 0, .1), WOOD2, bevel=.03)
p.ext([(-1.15, 0), (.95, 0), (1.35, .36), (.95, .72), (-1.15, .72)], .14, (0, 1.2, .1), '#ffe9b8', bevel=.03, shade=.95)
p.box((.24, .1, .24), (0, 1.9, .1), '#ff6fb5', bevel=.03)
p.done()

# ---------------------------------------------------------------- playa
p = Prop('umbrella')
p.cyl(.06, .06, 2.6, (0, 0, 0), '#ffffff', n=8)
for i in range(8):  # gajos de color
    bm = bmesh.new()
    a0, a1 = R(i * 45 - 22.5), R(i * 45 + 22.5)
    ring = lambda r, y: [bm.verts.new((math.sin(a) * r, y, math.cos(a) * r)) for a in (a0, a1)]
    t = bm.verts.new((0, .75, 0)); m = ring(1.05, .5); e = ring(1.75, 0); d = ring(1.72, -.18)
    u = bm.verts.new((0, .6, 0))
    for f in ((t, m[0], m[1]), (m[0], e[0], e[1], m[1]), (e[0], d[0], d[1], e[1]), (u, d[1], d[0])):
        bm.faces.new(f)
    p.add(bm, '#ff5a8a' if i % 2 else '#ffffff', (0, 2.2, 0), shade=.85)
p.ball(.1, (0, 2.97, 0), '#ffd23f', sub=1)
p.done()

p = Prop('towel')
for i in range(6):
    p.box((1.1, .035, .36), (0, 0, -.9 + i * .36), ('#35cfd0', '#ffffff')[i % 2], bevel=0, shade=.95)
p.box((.8, .18, .4), (0, .03, -.85), '#ffd23f', bevel=.08, seg=2)
p.done()

p = Prop('ball')
for i in range(6):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=.4)
    bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(R(-90), 3, 'X'))
    kill = [f for f in bm.faces if not (i * 60 <= math.degrees(math.atan2(f.calc_center_median().x, f.calc_center_median().z)) % 360 < i * 60 + 60)]
    bmesh.ops.delete(bm, geom=kill, context='FACES')
    p.add(bm, ('#ff5a6e', '#ffffff', '#ffd23f', '#ffffff', '#4b8dff', '#ffffff')[i], (0, .4, 0), shade=.85)
p.done()

p = Prop('sandcastle')
SAND = '#f0cd86'
p.box((1.6, .45, 1.6), (0, 0, 0), SAND, bevel=.06, shade=.75)
for x in (-.65, .65):
    for z in (-.65, .65):
        p.cyl(.28, .24, .85, (x, 0, z), SAND, n=8, shade=.75, top='#ffe6ab')
        p.cyl(.3, .02, .34, (x, .85, z), '#ff8a6b', n=8)
p.box((.75, .95, .75), (0, 0, 0), SAND, bevel=.05, shade=.75, top='#ffe6ab')
p.cyl(.02, .02, .6, (0, .9, 0), '#ffffff', n=5)
p.ext([(0, 0), (.36, .13), (0, .26)], .03, (.01, 1.22, 0), '#a06bff')
p.box((.24, .34, .06), (0, .05, .81), '#b98a4c', bevel=.02)
p.done()

# Muelle: módulo de 3 x 6 m, tablero de 0 a 0.2 y pilotes hacia abajo
p = Prop('dock')
for i in range(12):
    p.box((3, .16, .46), (0, .04, -2.75 + i * .5), ('#c98f58', '#d79f66', '#bf8450')[i * 7 % 3], bevel=.025, shade=.85)
for x in (-1.2, 1.2):
    p.box((.2, .2, 6), (x, -.16, 0), WOOD2, bevel=0)
for x in (-1.42, 1.42):
    for z in (-2.6, .4):
        p.cyl(.15, .15, 3.6, (x, -3, z), WOOD2, n=8, shade=.6)
        p.cyl(.18, .16, .1, (x, .6, z), '#ffffff', n=8)
p.done()

# Puente de la parcela: 16 m en X, tablero (4 m) con la cara superior a y=0
p = Prop('bridge')
for i in range(32):
    p.box((.47, .17, 4), (-7.75 + i * .5, -.17, 0), ('#d79f66', '#c98f58', '#e0ac74')[i * 7 % 3], bevel=.03, shade=.85)
bow = [(-6.6 + 13.2 * k / 16, -.62 - .0 + .42 * math.sin(math.pi * k / 16)) for k in range(17)]
for z in (-1.7, 1.7):
    p.ext([(-6.6, -.95)] + [(x, y - .3) for x, y in bow[1:-1]] + [(6.6, -.95), (6.6, -.17), (-6.6, -.17)], .22, (0, 0, z), WOOD2, shade=.7)
for x in (-3.9, 0, 3.9):
    for z in (-1.7, 1.7):
        p.cyl(.2, .17, 3.4, (x, -3.6, z), WOOD2, n=8, shade=.55)
    p.box((.24, .22, 3.6), (x, -.75, 0), WOOD2, bevel=.04, shade=.7)
RAIL = lambda x: .72 + .38 * math.cos(x / 6.6 * math.pi / 2)
for z in (-1.84, 1.84):
    top = [(-6.6 + 13.2 * k / 18, RAIL(-6.6 + 13.2 * k / 18)) for k in range(19)]
    p.ext([(x, y) for x, y in top] + [(x, y + .13) for x, y in top[::-1]], .2, (0, 0, z), '#fff6ea', bevel=.03, shade=.9)
    p.ext([(x, y - .38) for x, y in top] + [(x, y - .3) for x, y in top[::-1]], .1, (0, 0, z), '#fff6ea', shade=.85)
    for k in range(1, 12):
        x = -6.6 + 13.2 * k / 12
        p.box((.15, RAIL(x) + .04, .15), (x, -.02, z), '#fff6ea', bevel=.03, shade=.75)
    for k in range(12):  # corazoncitos de color entre los postes
        x = -6.05 + 1.1 * k
        p.box((.2, .2, .08), (x, RAIL(x) - .52, z), RAINBOW[k % 7], bevel=.05, rot=(0, 0, 45))
    for s in (-1, 1):
        p.box((.42, 1.25, .42), (s * 6.8, -.1, z), '#a06bff', bevel=.07, seg=2, shade=.7, top='#c79bff')
        p.box((.54, .12, .54), (s * 6.8, 1.13, z), '#fff6ea', bevel=.04)
        p.puff((.62, .4, .62), (s * 6.8, 1.4, z), '#3fae4a', shade=.75, top='#7fd957')
        for j in range(6):
            a = j * 1.047
            p.ball(.1, (s * 6.8 + math.sin(a) * .27, 1.5 + (j % 2) * .1, z + math.cos(a) * .27), ('#ff6fb5', '#ffd23f', '#ffffff')[j % 3], sub=1)
p.done()

# Barca: suelo interior a y=.25, borda a y=.75. Proa hacia +Z
p = Prop('boat')
W = '#ffffff'
hull = [(-1.1, -2.2), (1.1, -2.2), (1.15, .9), (.7, 1.9), (0, 2.6), (-.7, 1.9), (-1.15, .9)]
n = len(hull)
for i in range(n):
    (x0, z0), (x1, z1) = hull[i], hull[(i + 1) % n]
    L, a = math.hypot(x1 - x0, z1 - z0), math.degrees(math.atan2(x1 - x0, z1 - z0))
    c = ((x0 + x1) / 2, 0, (z0 + z1) / 2)
    p.box((.14, .5, L + .1), c, '#ff5a6e', bevel=.03, rot=(0, a, 0), shade=.8)
    p.box((.2, .16, L + .14), (c[0], .5, c[2]), W, bevel=.03, rot=(0, a, 0))
    p.box((.12, .5, L), (c[0] * .93, -.4, c[2] * .95), '#5b6cf0', bevel=0, rot=(0, a, 0))
p.ext([(x, -z) for x, z in hull][::-1], .12, (0, .19, 0), '#d79f66', rot=(-90, 0, 0))
p.box((2.1, .12, .5), (0, .45, -1.5), '#c98f58', bevel=.03)
p.cyl(.08, .06, 4.2, (0, .2, .6), WOOD2, n=8)
for i in range(6):  # vela arcoíris por franjas
    y0, y1 = 1 + i * .5, 1.5 + i * .5
    f = lambda y: 1.9 * (1 - (y - 1) / 3.1)
    p.ext([(0, y0), (f(y0), y0), (f(y1), y1), (0, y1)], .05, (0, 0, .5), RAINBOW[i], rot=(0, 90, 0), shade=.95)
p.done()

# ---------------------------------------------------------------- Torre de Nubes
# Plataforma 3x3, tapa a y=.6; blanca para teñir por instancia
p = Prop('platform')
p.box((3, .34, 3), (0, .26, 0), '#ffffff', bevel=.07, shade=.9)
p.box((2.5, .08, 2.5), (0, .53, 0), '#dcdcec', bevel=0, shade=1)
p.box((2.3, .3, 2.3), (0, 0, 0), '#b9b9d0', bevel=.08, shade=.7)
p.done()

# Nube 3.4x3.4, tapa plana a y=.8
p = Prop('cloud_platform')
p.box((3.4, .5, 3.4), (0, .3, 0), '#ffffff', bevel=.16, seg=2, shade=.93)
for i, (x, z, s) in enumerate([(-1.35, 1.35, 1.1), (0, 1.5, 1.3), (1.35, 1.3, 1.1), (1.5, 0, 1.25), (1.35, -1.35, 1.1), (0, -1.5, 1.25), (-1.35, -1.3, 1.15), (-1.5, 0, 1.3)]):
    p.puff((s, .74, s), (x, .34, z), '#ffffff', rot=(0, i * 31, 0), shade=.72, seg=2)
p.puff((2.4, .8, 2.4), (0, .3, 0), '#eef0ff', shade=.7)
p.done()

# Trampolín 2x2, tapa a y=.35
p = Prop('bounce_pad')
p.box((2, .26, 2), (0, 0, 0), '#5a4bd8', bevel=.07, shade=.75)
p.cyl(.88, .8, .1, (0, .25, 0), '#ffffff', n=20)
p.cyl(.74, .74, .03, (0, .33, 0), '#ff5fae', n=20, shade=1)
for y in (0, .3):
    p.ext([(-.36, -.28 + y - .06), (0, .06 + y - .06), (.36, -.28 + y - .06), (.36, -.1 + y - .06), (0, .24 + y - .06), (-.36, -.1 + y - .06)], .02, (0, .365, .06), '#ffffff', rot=(-90, 0, 0), shade=1)
p.done()

# Torre 5x5, 25.6 m, con azotea de 8x8
p = Prop('tower')
H = 3.4
for i in range(7):
    c = RAINBOW[i]
    p.box((5, H, 5), (0, i * H, 0), mix(c, '#ffffff', .3), bevel=.12, shade=.85)
    p.box((5.3, .35, 5.3), (0, i * H, 0), '#ffffff', bevel=.08, shade=.85)
    for s in range(4):
        a = s * 90 + 0
        w = (math.sin(R(a)) * 2.5, i * H + 1.2, math.cos(R(a)) * 2.5)
        p.box((1.3, 1.5, .16), w, '#ffffff', bevel=.05, rot=(0, a, 0))
        p.box((1, 1.2, .16), (w[0] * 1.015, w[1] + .15, w[2] * 1.015), '#6fd0ff', bevel=0, rot=(0, a, 0), top='#d9f6ff')
p.box((6, .6, 6), (0, 23.8, 0), '#e9e2fa', bevel=.1, shade=.75)
p.box((8, 1.2, 8), (0, 24.4, 0), '#ffffff', bevel=.12, seg=2, shade=.78)
for i in range(12):
    a = i * 30
    m = 4 / max(abs(math.sin(R(a))), abs(math.cos(R(a)))) * .98
    p.puff((2.1, 1.1, 2.1), (math.sin(R(a)) * m, 24.75, math.cos(R(a)) * m), '#ffffff', rot=(0, a, 0), shade=.72)
p.done()

p = Prop('star', angle=15)
bm = bmesh.new()  # estrella facetada: cresta central en cada punta
pts = star_pts(.5, .5)
rim = [[bm.verts.new((x, y, z)) for x, y in pts] for z in (.06, -.06)]
for k, s in enumerate((1, -1)):
    c = bm.verts.new((0, 0, .2 * s))
    for i in range(10):
        t = (rim[k][i], rim[k][(i + 1) % 10], c)
        bm.faces.new(t if s > 0 else t[::-1])
for i in range(10):
    j = (i + 1) % 10
    bm.faces.new((rim[1][i], rim[1][j], rim[0][j], rim[0][i]))
p.add(bm, '#ffb800', (0, .5, 0), shade=.85, top='#ffd21f')
p.done()

# Bandera blanca teñible (se colorea al activarla)
p = Prop('flag')
p.cyl(.3, .24, .14, (0, 0, 0), '#d9d2e6', n=8)
p.cyl(.05, .05, 2.6, (0, .1, 0), '#ffffff', n=8)
p.ball(.11, (0, 2.75, 0), '#ffffff', sub=1)
p.ext([(0, 0), (.45, .06), (.8, -.03), (1.15, .05), (.95, .42), (1.15, .8), (.8, .72), (.45, .81), (0, .75)], .06, (.04, 1.8, 0), '#ffffff', shade=.95)
p.done()

p = Prop('trophy')
G, G2 = '#ffc328', '#ffe67a'
p.box((1.5, .4, 1.5), (0, 0, 0), '#8c5bff', bevel=.07)
p.box((1.1, .35, 1.1), (0, .38, 0), '#b18cff', bevel=.06)
p.cyl(.42, .16, .45, (0, .72, 0), G, n=16, top=G2)
p.cyl(.13, .13, .35, (0, 1.1, 0), G, n=12)
p.cyl(.22, .78, .95, (0, 1.4, 0), G, n=20, shade=.75, top=G2)
p.cyl(.84, .84, .13, (0, 2.32, 0), G2, n=20, bevel=.03)
for s in (-1, 1):
    pts = []
    for k in range(9):
        a = R(-70 + k * 20)
        pts.append((.7 + math.cos(a) * .48, 1.85 + math.sin(a) * .4))
    for a, b in zip(pts, pts[1:]):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        p.box((.13, L + .06, .13), (s * (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0), G2, bevel=.03, center=True, rot=(0, 0, -s * math.degrees(math.atan2(b[0] - a[0], b[1] - a[1]))))
p.ext(star_pts(.3), .12, (0, 1.95, .7), '#ffffff', bevel=.02)
p.done()

# ---------------------------------------------------------------- fondo
for name, puffs in (('cloud_a', [(0, 0, 0, 7, 3, 4), (-4, -.4, .3, 4.5, 2, 3.4), (4, -.4, -.2, 5, 2.2, 3.4), (1.4, 1.3, 0, 4, 2.6, 3)]),
                    ('cloud_b', [(0, 0, 0, 5, 2.4, 3.4), (-2.8, -.3, 0, 3.4, 1.6, 2.6), (2.9, -.2, .2, 4, 1.8, 2.8)])):
    p = Prop(name)
    for i, (x, y, z, w, h, d) in enumerate(puffs):
        p.puff((w, h, d), (x, y + 1.6, z), '#ffffff', rot=(0, i * 9 - 8, 0), shade=.82)
    p.done()

p = Prop('islet', angle=30)
p.box((20, 5, 15), (0, -3, 0), '#a58fd0', bevel=1, taper=.8, shade=.7, top='#c9a6dc')
p.box((16.6, .9, 12.6), (0, 1.7, 0), '#6fcf5e', bevel=.35, seg=2, taper=.96)
p.box((8, 5, 7), (-2, 2, -1), '#b79ade', bevel=.6, taper=.75, rot=(0, 14, 0), shade=.75)
p.box((6.4, .8, 5.6), (-2, 6.8, -1), '#83db68', bevel=.3, rot=(0, 14, 0), seg=2)
for i, (x, z, y, s) in enumerate([(5, 2, 2.4, 1.3), (6, -2.5, 2.4, 1), (-6, 3.8, 2.4, 1.1), (-2.5, -.6, 7.4, 1.2), (2.8, 4, 2.4, .9)]):
    p.cyl(.3 * s, .25 * s, 1.8 * s, (x, y, z), '#80533a', n=6)
    p.box((3 * s, 4.4 * s, 3 * s), (x, y + 1.2 * s, z), '#2aa06a' if i % 2 else '#ff9ccb', bevel=.5 * s, seg=2, taper=.35, rot=(0, i * 25, 0), shade=.65)
p.done()

p = Prop('balloon')
n = 14
for i in range(n):
    bm = bmesh.new()
    a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
    prof = [(.55, 0), (1.7, 1.5), (2.6, 3.1), (2.85, 4.5), (2.4, 5.9), (1.3, 6.8)]
    rows = [[bm.verts.new((math.sin(a) * r, y, math.cos(a) * r)) for a in (a0, a1)] for r, y in prof]
    t = bm.verts.new((0, 7.1, 0))
    for u, v in zip(rows, rows[1:]):
        bm.faces.new((u[0], u[1], v[1], v[0]))
    bm.faces.new((rows[-1][0], rows[-1][1], t))
    p.add(bm, RAINBOW[i % 7], (0, 2.6, 0), shade=.85)
p.box((1.3, .95, 1.3), (0, 0, 0), '#b98050', bevel=.08, shade=.75)
p.box((1.45, .14, 1.45), (0, .92, 0), '#ffe9b8', bevel=.05)
for x in (-.55, .55):
    for z in (-.55, .55):
        p.box((.05, 1.8, .05), (x, .95, z), '#ffffff', bevel=0)
p.done()

os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_normals=True,
                          export_texcoords=False, export_materials='EXPORT', export_vertex_color='ACTIVE', export_all_vertex_colors=False,
                          export_animations=False, export_skins=False, export_morph=False)
print('OK', OUT, round(os.path.getsize(OUT) / 1e6, 2), 'MB')
