"""Genera public/models/adventure.glb: objetos de los mundos de la aventura. Uso: npm run models -- adventure
Mismas reglas que build_world.py: color en vértices, una malla por objeto, blanco lo que el juego tiñe."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
code = open(os.path.join(HERE, 'build_world.py'), encoding='utf-8').read()
exec(compile(code[:code.index('# ---------------------------------------------------------------- vegetación')], 'build_world.py', 'exec'))
OUT = os.path.abspath(os.path.join(HERE, '..', '..', 'public', 'models', 'adventure.glb'))


def tube(p, pts, color, n=6, top=None, shade=.8):
    """Tubo por una lista de (x, y, z, radio)."""
    bm = bmesh.new()
    rows = []
    for i, (x, y, z, r) in enumerate(pts):
        a, b = Vector(pts[max(0, i - 1)][:3]), Vector(pts[min(len(pts) - 1, i + 1)][:3])
        d = (b - a).normalized()
        u = d.cross(Vector((0, 0, 1)) if abs(d.z) < .9 else Vector((1, 0, 0))).normalized()
        w = d.cross(u)
        rows.append([bm.verts.new(Vector((x, y, z)) + (u * math.cos(k * 2 * math.pi / n) + w * math.sin(k * 2 * math.pi / n)) * r) for k in range(n)])
    for s, t in zip(rows, rows[1:]):
        for k in range(n):
            bm.faces.new((s[k], t[k], t[(k + 1) % n], s[(k + 1) % n]))
    bm.faces.new(rows[-1])
    bm.faces.new(rows[0][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add(bm, color, (0, 0, 0), shade=shade, top=top)


# ---------------------------------------------------------------- común
p = Prop('arco_reto')
for x in (-1, 1):
    p.cyl(.34, .28, .35, (x * 1.45, 0, 0), '#6a5a9c', n=10, bevel=.06)
    p.cyl(.17, .15, 2.4, (x * 1.45, .3, 0), '#ffffff', n=10, shade=.85)
pts = [(math.cos(a) * 1.45, 2.65 + math.sin(a) * 1.15, 0, .16) for a in [math.pi * k / 14 for k in range(15)]]
tube(p, pts, '#ffffff', 8, shade=.9)
p.ext(star_pts(.52), .22, (0, 3.86, 0), '#ffd23f', bevel=.05, top='#fff0a0')
p.done()

p = Prop('escalon', angle=40)
p.box((1, .42, 1), (0, -.42, 0), '#ffffff', bevel=.07, seg=2, shade=.86)
p.box((.82, .24, .82), (0, -.62, 0), '#b9b4d6', bevel=.05, shade=.75)
p.box((.74, .03, .74), (0, -.012, 0), '#ffffff', bevel=.012, top='#ffffff', shade=1.1)
p.done()

p = Prop('escalon_fragil', angle=30)
for x, z, w, d in ((-.26, -.25, .46, .48), (.25, -.27, .48, .44), (-.24, .26, .50, .46), (.27, .24, .44, .50)):
    p.box((w, .30, d), (x, -.30, z), '#ffffff', bevel=.05, shade=.8)
p.box((.5, .16, .5), (0, -.42, 0), '#9a94b8', bevel=.04, shade=.7)
p.done()

p = Prop('escalon_rebote', angle=60)
p.ball(.56, (0, -.42, 0), '#ffffff', (1, .78, 1), sub=2, cut=-.02, shade=.75)
p.cyl(.50, .56, .12, (0, -.50, 0), '#ffffff', n=16, bevel=.04, shade=.9)
p.cyl(.20, .20, .03, (0, .0, 0), '#ffd23f', n=12)
p.done()

p = Prop('escalon_meta', angle=40)
p.box((1, .34, 1), (0, -.42, 0), '#ffffff', bevel=.06, seg=2, shade=.86)
p.box((.80, .10, .80), (0, -.09, 0), '#ffd23f', bevel=.03, top='#ffe88a')
p.box((.7, .2, .7), (0, -.60, 0), '#b9b4d6', bevel=.05, shade=.75)
p.done()

p = Prop('chispa', angle=20)
p.ball(.24, (0, 0, 0), '#ffffff', (1, 1.35, 1), sub=1, shade=1)
p.done()

p = Prop('corazon', angle=60)
for x in (-.055, .055):
    p.ball(.075, (x, .03, 0), '#ff5f8a', (1, 1, .7), sub=1, shade=1, top='#ff9ab8')
p.cyl(.115, .0, .14, (0, .02, 0), '#ff5f8a', n=8, rot=(180, 0, 0), shade=1)
p.done()

p = Prop('farol')
p.cyl(.30, .24, .25, (0, 0, 0), '#5c4a63', n=8, bevel=.05)
p.cyl(.09, .07, 1.5, (0, .2, 0), '#5c4a63', n=8)
p.box((.46, .52, .46), (0, 1.62, 0), '#ffffff', bevel=.08, seg=2)
p.box((.60, .12, .60), (0, 2.12, 0), '#5c4a63', bevel=.05, taper=.7)
p.box((.54, .09, .54), (0, 1.55, 0), '#5c4a63', bevel=.03)
p.done()

p = Prop('brote')
p.cyl(.16, .10, .55, (0, 0, 0), '#4fae4e', n=8)
for a in (40, 160, 280):
    p.ball(.34, (math.sin(R(a)) * .32, .34, math.cos(R(a)) * .32), '#7bcf5a', (1, .22, .62), sub=1, rot=(-18, a, 0), top='#c6f58a')
p.ball(.62, (0, .52, 0), '#ff9fcf', (1, .34, 1), sub=2, top='#ffd0ea')
p.ball(.24, (0, .66, 0), '#ffe066', (1, .4, 1), sub=1)
p.done()

# ---------------------------------------------------------------- arrecife


def coral(name, seed, spread, w, n0=3):
    p = Prop(name, angle=60)
    r = random.Random(seed)

    def grow(q, d, w, n):
        e = q + d
        tube(p, [(*q, w), (*((q + e) / 2), w * .92), (*e, w * .8)], '#ffffff', 6, shade=.62 + .12 * (n0 - n))
        p.ball(w * .86, tuple(e), '#ffffff', sub=1, shade=.9)
        if n:
            for k in range(3 if n == n0 else 2):
                a = r.uniform(0, 6.28) + k * 2.1
                grow(e, d * .78 + Vector((math.cos(a) * spread, r.uniform(-.02, .06), math.sin(a) * spread)), w * .8, n - 1)
    grow(Vector((0, 0, 0)), Vector((0, .42, 0)), .14, n0 - 1)
    p.done()


coral('coral_a', 11, .20, .12)
p = Prop('coral_b', angle=60)      # coral cerebro con tubos
p.ball(.48, (0, .20, 0), '#ffffff', (1, .82, 1), sub=2, wob=.10, cut=-.24, shade=.6)
for i, (x, z, h) in enumerate(((.16, .05, 1.15), (-.14, .14, .92), (0, -.18, 1.35), (-.24, -.12, .74))):
    p.cyl(.12, .16, h, (x, .1, z), '#ffffff', n=8, rot=(z * 40, 0, -x * 40), shade=.6)
    p.cyl(.10, .10, .02, (x * 1.0 + x * .55 * h, .1 + h * .985, z + z * .55 * h), '#8a6a9c', n=8)
p.done()

p = Prop('anemone', angle=70)
p.cyl(.30, .24, .30, (0, 0, 0), '#d8b0c8', n=10, bevel=.04, shade=.7)
for i in range(13):
    a, q = i * 2.4, .05 + .19 * math.sqrt(i / 13)
    x, z = math.cos(a) * q, math.sin(a) * q
    tube(p, [(x, .24, z, .05), (x * 1.7, .48, z * 1.7, .045), (x * 2.3, .66, z * 2.3, .05)], '#ffffff', 5, shade=.7)
    p.ball(.062, (x * 2.3, .68, z * 2.3), '#fff3d0', sub=1, shade=1)
p.done()

p = Prop('seaweed', angle=70)
for i, (x, z, h, c) in enumerate(((0, 0, 1.6, '#2fae7a'), (.16, .10, 1.15, '#48c98a'), (-.15, .06, 1.3, '#38b884'), (.02, -.16, .9, '#5cd89a'))):
    for s in range(5):
        y = h * s / 5
        p.box((.15 * (1 - s * .11), h / 5 + .05, .035), (x + math.sin(s * 1.3 + i) * .07, y, z), c, bevel=.012, rot=(0, i * 50, math.cos(s * 1.3 + i) * 15), shade=.7 + s * .07, top=mix(c, '#c8ffc0', s * .12))
p.done()

p = Prop('shell', angle=50)
for i in range(7):
    a = -60 + i * 20
    p.ball(.10, (math.sin(R(a)) * .24, .10 + math.cos(R(a)) * .22, 0), '#ffffff', (.78, 1.9, .62), sub=1, rot=(0, 0, -a), shade=.72)
p.box((.22, .10, .12), (0, 0, 0), '#ffe6d0', bevel=.03)
p.done()


def spiral(name, h, r0, turns, color, top, n=20, rows=34):
    """Caracola: cono con vueltas."""
    p = Prop(name, angle=70)
    bm = bmesh.new()
    ring = []
    for j in range(rows + 1):
        t = j / rows
        for_row = []
        for k in range(n):
            a = 2 * math.pi * k / n
            q = (t * turns - k / n) % 1
            r = (r0 * (1 - t) ** .85 + .15) * (1 + .16 * (1 - (2 * q - 1) ** 2))
            for_row.append(bm.verts.new((math.sin(a) * r, t * h, math.cos(a) * r)))
        ring.append(for_row)
    for s, u in zip(ring, ring[1:]):
        for k in range(n):
            bm.faces.new((s[k], s[(k + 1) % n], u[(k + 1) % n], u[k]))
    bm.faces.new(ring[-1])
    p.add(bm, color, (0, 0, 0), shade=.85, top=top)
    return p


p = spiral('caracola', 15, 4.0, 5.2, '#ff9fb8', '#fff1dc')
p.ball(1.55, (0, 1.2, 3.35), '#7a3a6a', (1, 1.15, .5), sub=2)
tube(p, [(math.sin(a) * 1.75, 1.2 + math.cos(a) * 2.0, 3.55 + .1 * math.cos(a), .30) for a in [k * 2 * math.pi / 16 for k in range(17)]], '#fff1dc', 7)
for x, z, s in ((4.2, 2.2, 1), (-4.3, 1.4, .8), (3.4, -3.2, .7)):
    p.ball(s, (x, .1, z), '#ffd0c0', (1.2, .6, 1), sub=2, cut=-.2)
p.done()

p = Prop('medusa', angle=70)
p.ball(.9, (0, .3, 0), '#ffffff', (1, .74, 1), sub=2, cut=-.06, shade=.7)
for i in range(7):
    a = i * 2 * math.pi / 7
    x, z = math.cos(a), math.sin(a)
    tube(p, [(x * .58, .28, z * .58, .09), (x * .66, -.25, z * .66, .07), (x * .50, -.75, z * .50, .055), (x * .62, -1.25, z * .62, .02)], '#ffffff', 5, shade=.8)
p.done()

p = Prop('pez', angle=60)
p.ball(.34, (0, 0, 0), '#ffffff', (.52, .82, 1.15), sub=2, shade=.75)
p.ext([(0, 0), (.30, .24), (.24, 0), (.30, -.24)], .06, (0, 0, -.32), '#ffffff', bevel=.02, rot=(0, 90, 0), shade=.8)
p.ext([(-.16, 0), (.12, 0), (-.06, .22)], .05, (0, .24, 0), '#ffffff', bevel=.015, rot=(0, 90, 0), shade=.8)
for x in (-.135, .135):
    p.ball(.055, (x, .07, .24), '#23263a', sub=1, shade=1)
p.done()

# ---------------------------------------------------------------- volcán
p = Prop('basalto', angle=30)
for i, (x, z, h, r) in enumerate(((0, 0, 1.6, .42), (.62, .22, 1.05, .38), (-.55, .34, .8, .38), (.12, -.66, 1.2, .36), (-.52, -.42, .5, .36), (.55, -.5, .42, .32))):
    p.cyl(r, r, h + .3, (x, -.3, z), ['#6b4f78', '#5c4368', '#76587f'][i % 3], n=6, bevel=.05, top='#a5809a', shade=.62)
p.done()

p = Prop('arbol_brasa', angle=50)
tube(p, [(0, -.1, 0, .30), (.06, .9, .02, .20), (-.05, 1.8, -.04, .15), (.04, 2.5, 0, .10)], '#4a3548', 7, shade=.7)
for a, y, l in ((20, 1.3, 1.0), (150, 1.6, .95), (265, 1.45, 1.05)):
    s, c = math.sin(R(a)), math.cos(R(a))
    tube(p, [(0, y, 0, .10), (s * l * .6, y + .45, c * l * .6, .075), (s * l, y + .95, c * l, .05)], '#4a3548', 5, shade=.75)
    p.ball(.52, (s * l * 1.05, y + 1.2, c * l * 1.05), '#ff7a2e', (1, .78, 1), sub=1, wob=.12, top='#ffd257', shade=.7)
p.ball(.74, (0, 3.0, 0), '#ff6a2a', (1, .8, 1), sub=2, wob=.10, top='#ffd860', shade=.7)
p.done()

p = Prop('llama', angle=80)
for r, h, x, z, c, t in ((.30, 1.15, 0, 0, '#ff5a1e', '#ffb02e'), (.20, .80, .24, .06, '#ff6a22', '#ffb84a'), (.19, .72, -.22, .10, '#ff6a22', '#ffb84a'), (.17, .62, .02, -.22, '#ff5a1e', '#ffb84a')):
    tube(p, [(x, -.05, z, r * .8), (x * 1.1, h * .28, z * 1.1, r), (x * 1.3 + .04, h * .62, z * 1.3, r * .58), (x * 1.5, h, z * 1.5, .012)], c, 7, top=t, shade=1)
tube(p, [(0, 0, .16, .14), (0, .28, .20, .17), (.03, .52, .18, .10), (0, .78, .16, .01)], '#ffe27a', 7, top='#fff6c0', shade=1)
p.done()

p = Prop('brasa_paso', angle=40)        # roca colgante con la punta al rojo
p.cyl(.30, .88, .75, (0, -.75, 0), '#5a4166', n=8, bevel=.06, shade=.7)
p.cyl(.02, .30, .55, (0, -1.28, 0), '#ff7a2e', n=7, shade=1)
for a in (30, 150, 270):
    p.cyl(.01, .15, .45, (math.sin(R(a)) * .55, -.95, math.cos(R(a)) * .55), '#ffb03d', n=5, shade=1)
p.done()

# ---------------------------------------------------------------- selva
p = Prop('habichuela', angle=70)
for q, (c, t, turn) in enumerate((('#3a9a48', '#8fdc5a', 0), ('#4bab4e', '#b2ec68', math.pi))):
    pts = []
    for i in range(23):
        t_ = i / 22
        a, r = t_ * 9.5 + turn, 1.55 * (1 - t_ * .72)
        pts.append((math.cos(a) * r, -.3 + t_ * 30, math.sin(a) * r, 1.0 * (1 - t_ * .62)))
    tube(p, pts, c, 8, top=t, shade=.65)
for i in range(13):
    y, a = 3 + i * 2.05, i * 2.4
    s, c, k = math.sin(a), math.cos(a), 1.75 - i * .06
    p.ball(k, (s * (2.3 + k * .6), y, c * (2.3 + k * .6)), '#4cb552', (.62, .09, 1.05), sub=2, rot=(-20, math.degrees(a), 0), top='#a8e860', shade=.8)
p.ball(1.5, (0, 30.2, 0), '#ff9fcf', (1, .42, 1), sub=2, top='#ffd6ec')
p.ball(.6, (0, 30.8, 0), '#ffe066', (1, .5, 1), sub=1)
p.done()

for name, col, light in (('flor_a', '#ff7fb8', '#ffc2de'), ('flor_b', '#ffad3d', '#ffe09a'), ('flor_c', '#a987ff', '#dccbff')):
    p = Prop(name, angle=70)
    tube(p, [(0, -.1, 0, .17), (.10, 1.4, .05, .14), (-.03, 2.8, 0, .12), (.05, 3.9, .12, .11)], '#43a24a', 7, top='#8ad660', shade=.7)
    for a, y in ((40, 1.0), (215, 1.7)):
        p.ball(.72, (math.sin(R(a)) * .72, y, math.cos(R(a)) * .72), '#4fb653', (.52, .09, 1), sub=1, rot=(-26, a, 0), top='#a6e868')
    for i in range(7):
        a = i * 2 * math.pi / 7
        p.ball(.60, (math.sin(a) * .74 + .05, 3.98 + .10 * math.cos(a), math.cos(a) * .74 + .12), col, (.62, .15, 1), sub=1, rot=(-14, math.degrees(a), 0), top=light, shade=.8)
    p.ball(.42, (.05, 4.05, .12), '#ffd84a', (1, .52, 1), sub=2, top='#fff0a0')
    p.done()

p = Prop('hojon', angle=70)
for i, (a, l, t) in enumerate(((0, 1.25, 34), (75, 1.05, 48), (150, 1.3, 30), (225, 1.0, 52), (295, 1.2, 38))):
    s, c = math.sin(R(a)), math.cos(R(a))
    p.ball(l * .62, (s * l * .52, l * .50, c * l * .52), ['#3fae4a', '#55bd52', '#35a05a'][i % 3], (.52, .08, 1), sub=2, rot=(-t, a, 0), top='#b0ec6c', shade=.62)
p.done()

p = Prop('hoja_paso', angle=70)         # tallo con dos hojas bajo el escalón
tube(p, [(0, -.45, 0, .20), (.10, -1.1, .06, .15), (-.06, -1.9, -.03, .10), (.10, -2.6, .05, .02)], '#43a24a', 7, shade=.8)
for a in (50, 175, 290):
    p.ball(.78, (math.sin(R(a)) * .72, -.72, math.cos(R(a)) * .72), '#4fb653', (.55, .09, 1), sub=1, rot=(24, a, 0), top='#a6e868', shade=.7)
p.done()

# ---------------------------------------------------------------- cumbre
p = Prop('pino_nevado', angle=45)
p.cyl(.20, .15, .7, (0, -.1, 0), '#7d5a4c', n=8)
for i, (y, r, h) in enumerate(((.5, 1.12, 1.15), (1.25, .90, 1.05), (1.95, .66, .95))):
    p.cyl(r, .10, h, (0, y, 0), ['#3f8f94', '#479ca0', '#52a9ab'][i], n=9, bevel=.05, shade=.62)
    p.cyl(r * .80, .07, h * .78, (0, y + h * .28, 0), '#f2f8ff', n=9, bevel=.05, shade=.86, top='#ffffff')
p.done()

p = Prop('iglu', angle=60)
p.ball(1.6, (0, 0, 0), '#e2efff', (1, .92, 1), sub=3, cut=0, shade=.78, top='#ffffff')
for y, r in ((.45, 1.565), (.90, 1.32)):
    tube(p, [(math.sin(a) * r, y, math.cos(a) * r, .035) for a in [k * 2 * math.pi / 20 for k in range(21)]], '#a9c6ee', 4)
p.cyl(.66, .66, 1.0, (0, .32, 1.2), '#d6e6fb', n=14, rot=(90, 0, 0), bevel=.05)
p.cyl(.48, .48, .06, (0, .32, 2.19), '#4a6ac0', n=14, rot=(90, 0, 0))
p.done()

p = Prop('muneco', angle=60)
p.ball(.52, (0, .42, 0), '#f4f9ff', (1, .92, 1), sub=2, cut=-.42, shade=.78)
p.ball(.38, (0, 1.12, 0), '#fafcff', sub=2, shade=.85)
p.cyl(.40, .38, .13, (0, .80, 0), '#ff6f91', n=12, bevel=.04)
p.box((.14, .42, .08), (.18, .48, .40), '#ff6f91', bevel=.03, rot=(8, 0, -8))
p.cyl(.07, .01, .32, (0, 1.12, .34), '#ff9a3d', n=7, rot=(90, 0, 0))
for x in (-.13, .13):
    p.ball(.045, (x, 1.24, .335), '#23263a', sub=1)
p.cyl(.34, .34, .05, (0, 1.42, 0), '#5a4fcf', n=12)
p.cyl(.24, .22, .32, (0, 1.45, 0), '#6c5ff0', n=12, bevel=.03)
for s in (-1, 1):
    tube(p, [(s * .42, .78, 0, .035), (s * .78, 1.02, .05, .03), (s * .95, 1.22, .05, .02)], '#7d5a4c', 5)
p.done()

p = Prop('carambano', angle=50)
for x, z, r, l in ((0, 0, .30, 1.5), (.45, .22, .20, 1.0), (-.42, .30, .20, .85), (.20, -.46, .19, .95), (-.40, -.36, .17, 1.1), (.62, -.25, .13, .6)):
    p.cyl(.012, r, l, (x, -.5 - l, z), '#ffffff', n=6, shade=.8)
p.done()

p = Prop('placa', angle=30)
p.cyl(.98, 1.0, .16, (0, -.16, 0), '#bfe9ff', n=10, bevel=.05, top='#f4fcff', shade=.8)
p.done()

# ---------------------------------------------------------------- luna
p = Prop('observatorio', angle=50)
p.cyl(3.5, 3.1, 1.2, (0, -.2, 0), '#6a5cc0', n=20, bevel=.15, top='#9a8cf0', shade=.7)
p.cyl(2.5, 2.2, 6.2, (0, 1.0, 0), '#e6defc', n=20, bevel=.12, shade=.72)
for y, r in ((2.6, 2.46), (5.2, 2.32)):
    p.cyl(r, r, .35, (0, y, 0), '#ffd86a', n=20, bevel=.08)
p.cyl(2.9, 2.9, .5, (0, 7.1, 0), '#6a5cc0', n=20, bevel=.12)
p.ball(2.65, (0, 7.5, 0), '#8c7cf0', (1, 1, 1), sub=3, cut=0, top='#cfc4ff', shade=.8)
p.box((.9, 2.6, .5), (0, 7.7, 2.05), '#3a2f7a', bevel=.1, rot=(-32, 0, 0))
p.cyl(.52, .62, 3.4, (0, 8.6, .9), '#ffd86a', n=12, bevel=.06, rot=(48, 0, 0))
p.box((1.3, 2.1, .3), (0, 1.0, 2.42), '#5a4ca8', bevel=.12, seg=2)
for a in (90, 180, 270):
    p.cyl(.45, .45, .2, (math.sin(R(a)) * 2.3, 4.2, math.cos(R(a)) * 2.3), '#ffe89a', n=14, rot=(90, a, 0), bevel=.04)
for tilt, r in ((22, 4.4), (-28, 5.1)):
    tube(p, [(math.sin(a) * r, 9.2 + math.cos(a) * math.sin(R(tilt)) * r, math.cos(a) * math.cos(R(tilt)) * r, .10) for a in [k * 2 * math.pi / 28 for k in range(29)]], '#ffe27a', 5, shade=1)
p.done()

p = Prop('estrella_suelo', angle=40)
p.ext(star_pts(.62), .30, (0, .52, 0), '#ffe27a', bevel=.09, top='#fff6c8', rot=(-14, 0, 10))
p.done()

p = Prop('arbol_luna', angle=50)
tube(p, [(0, -.1, 0, .26), (.10, .9, 0, .18), (-.02, 1.8, .05, .14), (.12, 2.5, 0, .10)], '#8d7fd6', 7, shade=.75)
for x, y, z, r in ((0, 3.0, 0, .92), (.72, 2.5, .3, .60), (-.68, 2.6, -.2, .64), (.05, 2.5, -.7, .52)):
    p.ball(r, (x, y, z), '#ffffff', (1, .82, 1), sub=2, wob=.06, shade=.66)
p.done()

p = Prop('media_luna', angle=50)
moon = [(math.cos(a) * 1.0, math.sin(a) * 1.0) for a in [math.pi * (1.08 + .84 * k / 12) for k in range(13)]] + [(math.cos(a) * .86, math.sin(a) * .70 - .02) for a in [math.pi * (1.92 - .84 * k / 12) for k in range(13)]]
p.ext([(x, y * 1.25) for x, y in moon], .34, (0, -.42, 0), '#ffffff', bevel=.05, shade=.85)
p.ball(.16, (0, -1.98, 0), '#ffffff', sub=1)
p.done()

# ---------------------------------------------------------------- nido
p = Prop('nido', angle=60)
rr = random.Random(5)
for k in range(46):
    a, y = k * 2.399, .10 + (k % 6) * .15
    if math.cos(a) > .90:               # hueco para entrar
        continue
    r, l = 3.75 + rr.uniform(-.25, .35) + (k % 6) * .05, rr.uniform(1.5, 2.6)
    p.cyl(.13, .09, l, (math.sin(a) * r - math.cos(a) * l / 2, y, math.cos(a) * r + math.sin(a) * l / 2), ['#8a6a58', '#a07c62', '#735646'][k % 3], n=5, rot=(90, math.degrees(a) + 90 + rr.uniform(-14, 14), 0), shade=.75)
p.cyl(3.6, 3.7, .12, (0, 0, 0), '#cdb79c', n=20, top='#e2cfb0')
for a, c in ((150, '#ff8fb4'), (200, '#8fd0ff'), (250, '#ffe08a')):   # sus tesoros: juguetes perdidos
    p.ball(.30, (math.sin(R(a)) * 2.7, .36, math.cos(R(a)) * 2.7), c, sub=2)
p.done()

p = Prop('pua', angle=50)
tube(p, [(0, -.4, 0, .62), (.18, 1.4, 0, .46), (.10, 2.8, 0, .24), (-.12, 4.0, 0, .02)], '#57507e', 6, top='#a79cda', shade=.6)
tube(p, [(.6, -.3, .3, .32), (.85, .8, .4, .22), (.80, 1.7, .4, .02)], '#4c4670', 6, top='#978cc8', shade=.65)
p.done()

p = Prop('humo_paso', angle=70)
for x, y, z, r in ((0, -.75, 0, .62), (.52, -.62, .2, .42), (-.50, -.66, .16, .44), (.08, -.60, -.52, .42), (.1, -1.25, .05, .36), (-.05, -1.62, 0, .20)):
    p.ball(r, (x, y, z), '#ffffff', (1, .85, 1), sub=1, shade=.7)
p.done()

# ---------------------------------------------------------------- portales
p = Prop('portal_marco', angle=45)
ring = [(math.cos(a) * 1.55, 1.95 + math.sin(a) * 1.85, 0, .25) for a in [math.pi * (-.18 + 1.36 * k / 24) for k in range(25)]]
tube(p, ring, '#b9aedd', 8, top='#efe9ff', shade=.62)
for x in (-1, 1):
    p.box((.95, .55, 1.0), (x * 1.55, 0, 0), '#9d90c8', bevel=.10, seg=2, shade=.75, top='#cfc6ee')
    p.box((.62, .62, .72), (x * 1.56, .5, 0), '#b9aedd', bevel=.09, seg=2)
p.box((2.6, .16, 1.2), (0, 0, 0), '#8d80ba', bevel=.05, top='#c3b8e6')
p.ext(star_pts(.46), .34, (0, 3.95, 0), '#ffd23f', bevel=.07, top='#fff0a0')
p.done()

p = Prop('portal_gemas', angle=30)
for a in (18, 54, 126, 162, -6, 186):
    x, y = math.cos(R(a)) * 1.55, 1.95 + math.sin(R(a)) * 1.85
    for z in (-1, 1):
        p.ball(.14, (x, y, z * .22), '#ffffff', (1, 1, .7), sub=1, shade=1)
p.done()

# ---------------------------------------------------------------- el equipo, a la medida del personaje
STEEL, GOLD, RUBY = '#eef2ff', '#ffc93a', '#ff5f8a'


def blade(p, k, up, at=(0, 0, 0)):
    """Hoja con canto: a lo largo de +Z, o de +Y si [up]."""
    pts = [(-.052, 0), (-.060, .10), (-.044, .56), (0, .72), (.044, .56), (.060, .10), (.052, 0)]
    p.ext([(x * k, y * k) for x, y in pts], .030 * k, at, '#ffffff', bevel=.010 * k, top='#ffffff', shade=.95, rot=(0, 0, 0) if up else (90, 0, 0))


def hilt(p, k, up, guard=True, grip=True, at=(0, 0, 0)):
    x, y, z = at
    r = (0, 0, 0) if up else (90, 0, 0)

    def spot(d):
        return (x, y + d * k, z) if up else (x, y, z + d * k)
    if grip:
        p.cyl(.026 * k, .026 * k, .19 * k, spot(-.10), '#7a4fd0', n=8, rot=r)
        p.ball(.040 * k, spot(-.12), GOLD, sub=1)
    if guard:
        for s in (-1, 1):
            q = spot(.105)
            p.ball(.052 * k, (q[0] + s * .085 * k, q[1], q[2]), GOLD, (1.7, .75, .75), sub=1, top='#ffe88a')
        p.ball(.050 * k, spot(.105), RUBY, (1, 1, 1), sub=1, top='#ffb0c8')


p = Prop('eq_puno', angle=45)
hilt(p, 1, False)
p.done()
p = Prop('eq_hoja', angle=25)
blade(p, 1, False, (0, 0, .12))
p.done()


def shield(p, k, rim=True, heart=True, star=True, at=(0, 0, 0)):
    """Escudo redondo mirando a +Z."""
    x, y, z = at
    if rim:
        pts = [(x + math.cos(a) * .245 * k, y + math.sin(a) * .245 * k, z, .030 * k) for a in [k_ * 2 * math.pi / 20 for k_ in range(21)]]
        tube(p, pts, GOLD, 6, top='#ffe88a', shade=.8)
    if heart:
        p.ball(.235 * k, (x, y, z), '#ff7a2e', (1, 1, .26), sub=2, top='#ffb04a', shade=.8)
        p.ball(.165 * k, (x, y, z + .022 * k), '#d9452c', (1, 1, .30), sub=2, top='#ff6a3a', shade=.85)
    if star:
        p.ext([(a * .24 * k, b * .24 * k) for a, b in star_pts(1)], .05 * k, (x, y, z + .072 * k), '#ffe27a', bevel=.012 * k, top='#fff6c8')


p = Prop('eq_escudo', angle=45)
shield(p, 1)
p.done()

p = Prop('eq_peto', angle=50)
p.ball(.205, (0, .315, 0), '#ffffff', (1, .80, .66), sub=3, wob=0, shade=.80)
p.cyl(.150, .165, .055, (0, .115, 0), GOLD, n=16, bevel=.012)
pts = [(math.cos(a) * .115, .455, math.sin(a) * .082, .018) for a in [k * 2 * math.pi / 16 for k in range(17)]]
tube(p, pts, GOLD, 5)
p.ext([(a * .072, b * .072) for a, b in star_pts(1)], .03, (0, .325, .134), GOLD, bevel=.006, top='#fff0a0')
p.done()

p = Prop('eq_hombro', angle=50)          # simétrica: vale para los dos lados
p.ball(.098, (0, .012, 0), '#ffffff', (1, .82, 1.05), sub=2, cut=-.02, shade=.8)
pts = [(math.cos(a) * .096, -.012, math.sin(a) * .100, .013) for a in [k * 2 * math.pi / 14 for k in range(15)]]
tube(p, pts, GOLD, 5)
p.done()

p = Prop('eq_bota', angle=50)
p.cyl(.078, .086, .20, (0, -.29, -.006), '#ffffff', n=12, bevel=.012, shade=.8)
p.cyl(.092, .092, .032, (0, -.105, -.006), GOLD, n=12, bevel=.010)
p.done()

p = Prop('eq_muneca', angle=50)
p.cyl(.050, .058, .11, (0, -.215, 0), '#ffffff', n=10, bevel=.010, shade=.8)
p.cyl(.061, .061, .022, (0, -.112, 0), GOLD, n=10, bevel=.007)
p.done()

# ---------------------------------------------------------------- pedazos que guardan los retos (en grande, de pie, centrados)
p = Prop('espada_puno', angle=45)
hilt(p, 3.2, True, guard=False, at=(0, .05, 0))
p.done()
p = Prop('espada_guarda', angle=45)
hilt(p, 3.4, True, grip=False, at=(0, -.35, 0))
p.done()
p = Prop('espada_hoja', angle=25)
blade(p, 1.7, True, (0, -.6, 0))
p.done()
for name, kw in (('escudo_aro', dict(heart=False, star=False)), ('escudo_centro', dict(rim=False, star=False)), ('escudo_estrella', dict(rim=False, heart=False))):
    p = Prop(name, angle=45)
    shield(p, 2.4 if name != 'escudo_estrella' else 4.0, at=(0, 0, 0 if name != 'escudo_estrella' else -.29), **kw)
    p.done()
for name, liquid in (('frasco_a', '#6fe0ff'), ('frasco_b', '#8fe85a'), ('frasco_c', '#9a6bff')):
    p = Prop(name, angle=50)
    p.ball(.36, (0, -.08, 0), liquid, (1, .95, 1), sub=2, top=mix(liquid, '#ffffff', .5), shade=.8)
    p.cyl(.13, .11, .28, (0, .20, 0), '#e8f4ff', n=10)
    p.cyl(.16, .16, .07, (0, .44, 0), '#e8f4ff', n=10, bevel=.02)
    p.cyl(.11, .13, .16, (0, .48, 0), '#c08a5a', n=8, bevel=.02)
    p.done()

# ---------------------------------------------------------------- cueva de la armadura
p = Prop('cueva', angle=55)
for x, y, z, r, c in ((-4.7, 1.0, 1.4, 2.1, '#6d5078'), (4.7, .9, 1.2, 2.2, '#644a70'), (-4.6, 1.2, -2.2, 2.2, '#5e4569'), (4.6, 1.3, -2.3, 2.2, '#6d5078'), (0, 1.6, -5.4, 2.5, '#5a4266'),
                      (-3.6, 3.6, -.6, 1.6, '#74567e'), (3.6, 3.7, -.9, 1.7, '#6a4e76'), (-1.7, 5.6, -1.0, 1.9, '#74567e'), (1.8, 5.7, -1.2, 2.0, '#6a4e76'), (0, 6.2, -2.0, 2.3, '#7c5e86'),
                      # la boca, hecha de piedras: tapa los cantos de las paredes
                      (-2.95, .5, 3.1, .85, '#74567e'), (-2.85, 1.8, 3.1, .75, '#644a70'), (-2.6, 3.0, 3.1, .80, '#7c5e86'), (-1.6, 3.95, 3.1, .85, '#6d5078'), (-.2, 4.35, 3.1, .95, '#806189'),
                      (1.3, 4.1, 3.1, .85, '#6a4e76'), (2.4, 3.3, 3.1, .85, '#74567e'), (2.85, 2.1, 3.1, .75, '#5e4569'), (2.95, .7, 3.1, .85, '#7c5e86')):
    p.ball(r, (x, y, z), c, (1, 1, 1), sub=2, wob=.16, shade=.62, top=mix(c, '#c9a0b8', .45))
for (sx, sy, sz), at, c in (((.3, 3.8, 6.4), (-2.6, 0, 0), '#3b2a4a'), ((.3, 3.8, 6.4), (2.6, 0, 0), '#3b2a4a'), ((5.2, 3.8, .3), (0, 0, -3.2), '#33243f'), ((5.4, .3, 6.4), (0, 3.7, 0), '#2c1f38'), ((5.2, .06, 6.6), (0, 0, .2), '#4c3858')):
    p.box((sx, sy, sz), at, c, shade=.8)
p.cyl(.95, .80, .5, (0, 0, -1.9), '#8a76a8', n=8, bevel=.06, top='#c3b2dc')
for x, z, l, r in ((-1.9, 2.7, 1.1, .24), (-1.1, 2.9, .7, .18), (1.4, 2.8, .95, .22), (2.1, 2.6, .6, .18), (.3, 3.0, .5, .14), (-1.6, -.6, .8, .2), (1.7, -1.4, 1.0, .22)):
    p.cyl(.02, r, l, (x, 3.8 - l, z), '#6a5080', n=6)
p.done()

p = Prop('cueva_luz', angle=20)
for x, z, h, a in ((-2.0, 1.9, 1.1, 14), (-2.2, 1.5, .7, 28), (2.1, 2.2, .9, -16), (2.2, -.4, 1.2, -12), (-2.1, -1.4, 1.0, 18), (1.9, -2.6, .8, -20), (-1.6, -2.7, 1.3, 10), (3.3, 3.3, 1.5, -14), (-3.4, 3.2, 1.8, 12), (-3.9, 2.9, 1.0, 30)):
    p.cyl(.17, .13, h * .75, (x, -.05, z), '#a45cff', n=6, rot=(0, 0, -a), shade=.7, top='#e0b0ff')
    p.cyl(.01, .17, h * .35, (x + math.sin(R(a)) * h * .74, -.05 + math.cos(R(a)) * h * .74, z), '#e0b0ff', n=6, rot=(0, 0, -a), shade=1)
tube(p, [(math.cos(a) * 1.02, .06, -1.9 + math.sin(a) * 1.02, .05) for a in [k * 2 * math.pi / 20 for k in range(21)]], '#c78bff', 5, shade=1)
p.done()

p = Prop('armadura', angle=50)           # en su percha, sobre la piedra
p.cyl(.30, .24, .10, (0, 0, 0), '#6a5080', n=8, bevel=.03)
p.cyl(.05, .05, .9, (0, .05, 0), '#6a5080', n=6)
p.ball(.42, (0, 1.05, 0), '#8f7bd0', (1, .92, .66), sub=3, shade=.7, top='#d9ccff')
p.cyl(.31, .34, .12, (0, .62, 0), GOLD, n=16, bevel=.03)
p.cyl(.20, .17, .10, (0, 1.36, 0), GOLD, n=14, bevel=.03, top='#3b2a4a')
p.ext([(a * .15, b * .15) for a, b in star_pts(1)], .06, (0, 1.08, .27), GOLD, bevel=.012, top='#fff0a0')
for s in (-1, 1):
    p.ball(.19, (s * .47, 1.10, 0), '#8f7bd0', (.9, .95, 1.05), sub=2, cut=-.05, shade=.75, top='#d9ccff')
p.done()

# ---------------------------------------------------------------- casa de Malva
p = Prop('casa_bruja', angle=55)
p.cyl(2.25, 1.85, 3.1, (0, -.1, -2.6), '#f3e2d0', n=18, bevel=.12, shade=.72, top='#fff4e4')
p.ball(3.5, (0, 2.75, -2.6), '#7a4fc8', (1, .62, 1), sub=3, wob=.03, cut=-.12, shade=.62, top='#b18cff')
for a, h, r in ((10, .62, .55), (70, .78, .42), (130, .55, .50), (200, .70, .46), (265, .50, .52), (320, .84, .36), (40, .28, .34), (170, .25, .38), (290, .22, .34)):
    k = math.sqrt(max(0, 1 - h * h)) * 3.42
    p.ball(r, (math.sin(R(a)) * k, 2.75 + h * 3.42 * .62, -2.6 + math.cos(R(a)) * k), '#fff3ff', (1, .5, 1), sub=1)
p.box((1.15, 1.95, .22), (0, -.05, -.38), '#8a5a3c', bevel=.10, seg=2, shade=.8)
p.cyl(.58, .58, .22, (0, 1.88, -.49), '#8a5a3c', n=16, rot=(90, 0, 0))
p.ball(.07, (.36, .95, -.24), GOLD, sub=1)
p.cyl(.52, .52, .12, (1.35, 1.75, -1.12), '#6a4a3a', n=14, rot=(90, 40, 0), bevel=.03)
p.cyl(.34, .30, 1.5, (1.5, 4.0, -3.3), '#8d80ba', n=8, bevel=.05)
p.cyl(.44, .44, .22, (1.5, 5.4, -3.3), '#6d5f9c', n=8, bevel=.05)
# caldero
p.ball(.80, (2.3, .72, 1.5), '#3a3450', (1, .86, 1), sub=3, cut=-.62, shade=.6)
tube(p, [(2.3 + math.cos(a) * .66, 1.14, 1.5 + math.sin(a) * .66, .10) for a in [k * 2 * math.pi / 18 for k in range(19)]], '#57507a', 6)
for a in (30, 150, 270):
    p.cyl(.09, .07, .35, (2.3 + math.cos(R(a)) * .5, 0, 1.5 + math.sin(R(a)) * .5), '#3a3450', n=6)
tube(p, [(2.55, 1.0, 1.55, .04), (2.8, 1.7, 1.75, .04), (3.0, 2.25, 1.9, .05)], '#a07c62', 6)
# escoba y cartel
tube(p, [(-2.5, .1, -.7, .05), (-2.0, 2.1, -1.0, .045)], '#a07c62', 6)
p.cyl(.30, .10, .62, (-2.62, .02, -.63), '#e0b060', n=8, rot=(0, 0, -14))
p.box((.12, 1.3, .12), (-2.6, 0, 1.6), '#8a5a3c', bevel=.02)
p.box((1.0, .55, .12), (-2.6, 1.1, 1.62), '#a9744c', bevel=.05)
p.done()

p = Prop('casa_bruja_luz', angle=40)
p.cyl(.64, .64, .05, (2.3, 1.13, 1.5), '#8cff9a', n=16, shade=1, top='#d8ffb0')
for x, y, z, r in ((2.1, 1.25, 1.6, .13), (2.5, 1.30, 1.4, .10), (2.35, 1.5, 1.7, .08), (2.2, 1.75, 1.35, .06)):
    p.ball(r, (x, y, z), '#c6ff9a', sub=1, shade=1)
p.cyl(.40, .40, .06, (1.42, 1.75, -1.03), '#ffe89a', n=14, rot=(90, 40, 0), shade=1)
p.cyl(.30, .30, .04, (0, 1.55, -.29), '#ffe89a', n=14, rot=(90, 0, 0), shade=1)
p.ext([(math.cos(a) * .17, math.sin(a) * .17) for a in [math.pi * (.3 + 1.4 * k / 10) for k in range(11)]] + [(math.cos(a) * .15 + .07, math.sin(a) * .13) for a in [math.pi * (1.6 - 1.2 * k / 8) for k in range(9)]], .05, (-2.6, 1.37, 1.70), '#ffe89a', bevel=.008, shade=1)
p.done()

# ---------------------------------------------------------------- la selva de verdad: árboles altísimos, lianas, helechos y ruinas
BARK, BARK2, MOSS = '#6b4a38', '#8a6448', '#5f9a3a'


def leaf(p, at, yaw, tilt, l, w, color, top, bend=.35, n=4, shade=.7):
    """Hoja larga que sube y cae: una tira doblada con su nervio hundido, con cara y envés."""
    bm = bmesh.new()
    s, c = math.sin(yaw), math.cos(yaw)
    for back in (False, True):
        x, y, a, rows = 0, 0, tilt, []
        for i in range(n + 1):
            t = i / n
            k = w * math.sin(math.pi * min(1, .12 + t * .88)) ** .8 if i < n else .01
            rows.append([bm.verts.new((at[0] + s * x + c * k * q, at[1] + y + (0 if q else -.22 * k), at[2] + c * x - s * k * q)) for q in (-1, 0, 1)])
            x += math.cos(a) * l / n
            y += math.sin(a) * l / n
            a -= bend * (1 + t)
        for u, v in zip(rows, rows[1:]):
            for q in (0, 1):
                f = (u[q], u[q + 1], v[q + 1], v[q])
                bm.faces.new(f[::-1] if back else f)
    p.add(bm, color, (0, 0, 0), shade=shade, top=top)


def vine(p, x, y, z, l, r=.045, color='#4f8a36', leaves=3):
    tube(p, [(x, y, z, r), (x + .10, y - l * .4, z + .06, r * .9), (x - .05, y - l * .75, z, r * .8), (x + .04, y - l, z + .03, r * .5)], color, 4, shade=.8)
    for i in range(leaves):
        t = (i + .6) / leaves
        p.ball(.16, (x + .07 * (-1) ** i, y - l * t, z), '#5fb040', (1, .4, .7), sub=1, rot=(30, i * 80, 0), top='#9fdc5c')


def crown(p, at, r, seed, dark='#2f7a34', light='#86cf4a', n=6, flat=.46):
    """Copa ancha y plana, hecha de varias nubes de hojas."""
    p.ball(r * .72, at, dark, (1.1, flat, 1.1), sub=2, wob=.22, top=light, shade=.5)
    for i in range(n):
        a = i * 2 * math.pi / n + seed
        k = r * (.42 + .10 * math.sin(i * 2.3 + seed))
        p.ball(k, (at[0] + math.sin(a) * r * .72, at[1] - r * .10 + .16 * r * math.sin(i * 1.7 + seed), at[2] + math.cos(a) * r * .72), mix(dark, '#3f9440', .5 * (i % 2)), (1.1, flat * 1.1, 1.1), sub=1, wob=.24, top=light, shade=.5)


p = Prop('ceiba', angle=70)
tube(p, [(0, -.4, 0, 2.5), (.05, 2.2, 0, 1.75), (-.1, 6, .1, 1.45), (.15, 11, -.1, 1.25), (0, 17, 0, 1.05), (0, 20.5, 0, .7)], BARK, 14, top=BARK2, shade=.55)
for i in range(9):                       # raíces como tablas
    a = i * 2 * math.pi / 9 + .15 * math.sin(i * 3)
    s, c, l = math.sin(a), math.cos(a), 3.5 + .8 * math.sin(i * 2.1)
    tube(p, [(s * 1.0, 4.4 + (i % 3) * .7, c * 1.0, .42), (s * 1.9, 2.0, c * 1.9, .46), (s * 2.7, .75, c * 2.7, .40), (s * l, -.15, c * l, .26)], BARK, 6, top=BARK2, shade=.55)
for i in range(4):                       # musgo y hongos en el tronco
    a = i * 1.7 + .4
    p.ball(.75, (math.sin(a) * 1.55, 2.6 + i * 1.9, math.cos(a) * 1.55), MOSS, (1, .5, .55), sub=1, wob=.2, rot=(0, math.degrees(a), 0), top='#9ccf58')
for i, (y, r, a) in enumerate(((12.5, 3.4, .4), (14.2, 3.8, 2.3), (15.6, 3.6, 4.3), (17.6, 3.2, 1.3), (18.4, 3.4, 3.4), (18.2, 3.0, 5.4))):
    s, c, d = math.sin(a), math.cos(a), 4.4 - i * .12
    tube(p, [(0, y - 2.4, 0, .50), (s * d * .55, y - .9, c * d * .55, .34), (s * d, y, c * d, .18)], BARK, 6, top=BARK2, shade=.6)
    crown(p, (s * d, y + .5, c * d), r, i * 1.3)
    for k in range(2):
        b = a + (k - .5) * .9
        vine(p, math.sin(b) * (d + r * .55), y + .1, math.cos(b) * (d + r * .55), 5.5 + (i * 3 + k * 5) % 4, .07, leaves=5)
crown(p, (0, 21.2, 0), 4.6, .5, n=8)
p.done()

for name, h, r, bow in (('arbol_selva_a', 6.6, 2.5, .5), ('arbol_selva_b', 5.0, 2.0, -.4)):
    p = Prop(name, angle=70)
    tube(p, [(0, -.3, 0, .46), (bow * .3, h * .33, .06, .27), (bow * .1, h * .7, -.05, .22), (bow * .5, h, 0, .15)], BARK, 7, top=BARK2, shade=.55)
    for i in range(5):
        a = i * 2 * math.pi / 5 + .3
        tube(p, [(math.sin(a) * .12, 1.15, math.cos(a) * .12, .16), (math.sin(a) * .50, .42, math.cos(a) * .50, .15), (math.sin(a) * 1.0, -.15, math.cos(a) * 1.0, .09)], BARK, 4, top=BARK2, shade=.55)
    crown(p, (bow * .5, h + .2, 0), r, h, n=5)
    crown(p, (bow * .5 - .9, h - 1.2, .8), r * .55, h + 1, n=3)
    for i in range(3):
        a = i * 2.2 + h
        vine(p, bow * .5 + math.sin(a) * r * .72, h - .1, math.cos(a) * r * .72, h * (.42 + .13 * i), leaves=3)
    p.done()

p = Prop('palma_selva', angle=70)
tube(p, [(0, -.2, 0, .26), (.18, 1.4, 0, .17), (.10, 3.0, .08, .15), (-.10, 4.3, .10, .13)], '#8a6a48', 7, top='#a98a5c', shade=.6)
for i in range(9):
    leaf(p, (-.10, 4.25, .10), i * 2 * math.pi / 9, .85 - .5 * (i % 2), 2.3, .34, '#2f8a3a', '#8fd84e', bend=.42, n=5)
for i in range(3):
    p.ball(.17, (-.1 + .2 * math.sin(i * 2.1), 4.05, .1 + .2 * math.cos(i * 2.1)), '#c9803a', sub=1)
p.done()

p = Prop('helecho', angle=80)
for i in range(9):
    leaf(p, (0, 0, 0), i * 2 * math.pi / 9 + .2 * (i % 2), 1.15 - .32 * (i % 3), 1.05 + .15 * (i % 2), .17, '#2c7a34', '#8fdc55', bend=.40, n=4)
p.done()

p = Prop('monstera', angle=80)
for i in range(7):
    a, l = i * 2 * math.pi / 7 + .4 * (i % 2), .75 + .35 * (i % 3)
    s, c = math.sin(a), math.cos(a)
    tube(p, [(0, -.05, 0, .045), (s * .25, l * .8, c * .25, .04), (s * .5, l * 1.15, c * .5, .03)], '#3f8a3c', 4)
    leaf(p, (s * .45, l * 1.12, c * .45), a, .25, 1.15, .52, '#1f6e3a', '#5fc04c', bend=.30, n=4)
p.done()

p = Prop('bambu', angle=50)
for i in range(5):
    a, d, h = i * 2.4, .16 + .14 * i, 3.4 + 1.5 * math.sin(i * 1.9)
    x, z, lx = math.sin(a) * d, math.cos(a) * d, math.sin(a) * .28
    tube(p, [(x, -.1, z, .085), (x + lx * .4, h * .5, z, .08), (x + lx, h, z + .1, .045)], '#7fae3e', 6, top='#c5dc6a', shade=.7)
    for k in range(1, 4):
        t = k / 4
        p.cyl(.10, .10, .05, (x + lx * t * .85, h * t, z + .1 * t), '#5a8a32', n=5)
    for k in range(3):
        leaf(p, (x + lx, h * (.72 + .13 * k), z + .08), a + k * 2.2, .5, .85, .10, '#3f9a3c', '#a5e060', bend=.35, n=3)
p.done()

p = Prop('tronco_caido', angle=60)
tube(p, [(-1.9, .36, 0, .46), (-.6, .40, .10, .42), (.8, .36, -.05, .38), (1.9, .32, .05, .34)], BARK, 9, top=BARK2, shade=.55)
for x in (-1.93, 1.93):
    p.cyl(.26, .26, .05, (x, .34, 0), '#c49a6a', n=9, rot=(0, 0, 90))
for x, z, r in ((-1.1, .1, .5), (.1, -.1, .58), (1.0, .05, .44)):
    p.ball(r, (x, .62, z), MOSS, (1, .38, .75), sub=1, wob=.25, top='#a5d85c')
for x, z, k in ((-.5, .40, .16), (-.25, .44, .12), (1.3, .36, .15)):
    p.cyl(.05, .04, .22, (x, .5, z), '#f3e2d0', n=5)
    p.ball(k, (x, .74, z), '#ff8a4a', (1, .55, 1), sub=1, cut=-.02, top='#ffd08a')
p.done()

OLD, OLD2 = '#8a8f7c', '#b4b89c'
p = Prop('ruina', angle=40)
for i, (w, y, dx) in enumerate(((1.25, 0, 0), (1.05, .62, .05), (1.0, 1.24, -.05), (.96, 1.86, .06))):
    p.box((w, .60, w), (dx, y, 0), OLD, bevel=.08, rot=(0, i * 9, 0), shade=.6, top=OLD2)
p.box((.9, .5, .7), (.95, -.08, .7), OLD, bevel=.09, rot=(8, 34, 14), shade=.6, top=OLD2)
p.box((.5, .4, .5), (-.9, -.05, .5), OLD, bevel=.08, rot=(0, 20, 0), shade=.6, top=OLD2)
p.ball(.62, (0, 2.46, 0), MOSS, (1, .28, 1), sub=1, wob=.25, top='#a5d85c')
vine(p, .55, 2.4, .3, 1.7, .04)
vine(p, -.40, 2.4, .5, 1.2, .04)
p.done()


def mono_piedra(p, y, k, z=0):
    """Cara de mono tallada en piedra, que mira a +z."""
    p.box((1.5 * k, 1.25 * k, 1.2 * k), (0, y, z), OLD, bevel=.2 * k, seg=2, shade=.6, top=OLD2)
    p.box((1.55 * k, .28 * k, .34 * k), (0, y + .84 * k, z + .56 * k), OLD, bevel=.08 * k, shade=.6, top=OLD2)
    p.ball(.52 * k, (0, y + .34 * k, z + .55 * k), OLD, (1.15, .78, .8), sub=2, shade=.6, top=OLD2)
    p.box((.78 * k, .20 * k, .2 * k), (0, y + .16 * k, z + .90 * k), '#2c2a30', bevel=.03 * k)
    for x in (-.27, .27):
        p.cyl(.075 * k, .012 * k, .26 * k, (x * k, y + .10 * k, z + .99 * k), '#efe6cf', n=5)
        p.cyl(.012 * k, .06 * k, .17 * k, (x * .5 * k, y + .17 * k, z + .99 * k), '#efe6cf', n=5)
    for x in (-1, 1):
        p.ball(.30 * k, (x * .82 * k, y + .68 * k, z), OLD, (.45, 1, 1), sub=1, shade=.6, top=OLD2)


p = Prop('totem', angle=45)
p.box((1.3, .35, 1.3), (0, -.1, 0), OLD, bevel=.08, shade=.6, top=OLD2)
mono_piedra(p, .2, .85)
mono_piedra(p, 1.3, .75)
p.ball(.55, (0, 2.28, 0), MOSS, (1.1, .28, 1), sub=1, wob=.25, top='#a5d85c')
vine(p, .5, 2.2, -.2, 1.6, .04)
p.done()
p = Prop('totem_luz', angle=30)
for y, k in ((.2, .85), (1.3, .75)):
    for x in (-.32, .32):
        p.ball(.105 * k, (x * k, y + .72 * k, .66 * k), '#ffb52e', (1.3, .8, .6), sub=1, shade=1, top='#fff0a0')
p.done()

p = Prop('trono_mono', angle=45)          # el templo del rey mono; su frente mira a la arena
for i, (w, d) in enumerate(((9.4, 6.2), (7.8, 5.0), (6.2, 3.8))):
    p.box((w, .62, d), (0, i * .6 - .1, -.5 * i), OLD, bevel=.09, shade=.6, top=OLD2)
for i in range(6):
    p.box((2.4, .30 * (i + 1), .42), (0, -.05, 3.55 - i * .42), OLD2, bevel=.04, shade=.65, top='#ccceb4')
for x in (-3.6, 3.6):
    for i in range(6):
        p.box((.92, .62, .92), (x + .05 * (-1) ** i, .5 + i * .62, -1.0), OLD, bevel=.08, rot=(0, i * 7, 0), shade=.6, top=OLD2)
    p.ball(.55, (x, 4.3, -1.0), MOSS, (1.1, .4, 1.1), sub=1, wob=.25, top='#a5d85c')
    vine(p, x + .45, 4.1, -.6, 2.6, .05, leaves=4)
p.box((8.6, .7, 1.2), (0, 4.2, -1.0), OLD, bevel=.1, shade=.6, top=OLD2)
mono_piedra(p, 4.5, 2.1, -1.0)
p.box((3.0, 3.0, .7), (0, 1.6, -2.0), OLD, bevel=.12, shade=.55, top=OLD2)
p.box((2.6, .7, 1.6), (0, 1.6, -1.2), OLD, bevel=.1, shade=.6, top=OLD2)
for i in range(5):
    vine(p, -3.2 + i * 1.6, 4.3, -.35, 1.2 + (i * 7 % 4) * .35, .05, leaves=3)
for x in (-2.6, 2.6):
    p.cyl(.34, .55, .8, (x, .5, 1.5), '#5b5a66', n=8, bevel=.05)
p.done()
p = Prop('trono_mono_luz', angle=60)
for x in (-.67, .67):
    p.ball(.24, (x, 4.5 + .72 * 2.1, -1.0 + .66 * 2.1), '#ffb52e', (1.3, .8, .6), sub=2, shade=1, top='#fff0a0')
for x in (-2.6, 2.6):
    tube(p, [(x, 1.2, 1.5, .34), (x + .05, 1.6, 1.5, .40), (x - .05, 2.1, 1.5, .22), (x + .1, 2.7, 1.5, .02)], '#ff8a2e', 7, top='#fff0a0', shade=1)
p.done()

# ---------------------------------------------------------------- arenas de los jefes: abiertas por delante y por detrás
SPOTS = (50, 90, 130, -50, -90, -130)
p = Prop('arena_coral', angle=60)         # costillas de un pez que ya no está
for k, d in enumerate(SPOTS):
    a = R(d)
    s, c = math.sin(a), math.cos(a)
    tube(p, [(s * 9.6, -.4, c * 9.6, .50), (s * 10.0, 2.2, c * 10.0, .42), (s * 8.9, 4.3, c * 8.9, .30), (s * 6.9, 5.4, c * 6.9, .06)], '#e8dcc4', 7, top='#fffaf0', shade=.6)
    p.ball(.75, (s * 9.6, .0, c * 9.6), ['#ff6f95', '#a98bff', '#38cfc4'][k % 3], (1, .7, 1), sub=1, wob=.3, shade=.6, top='#ffd3de')
p.done()
p = Prop('arena_brasa', angle=40)
p.cyl(8.6, 8.8, .10, (0, -.05, 0), '#4a3346', n=28, bevel=.03, top='#5c4056')
for k, d in enumerate(SPOTS):
    a = R(d)
    s, c = math.sin(a), math.cos(a)
    for q, (h, r, o) in enumerate(((3.6, .62, 0), (2.2, .48, .16), (1.7, .42, -.15))):
        s2, c2 = math.sin(a + o), math.cos(a + o)
        p.cyl(r, .02, h, (s2 * 9.6, -.3, c2 * 9.6), '#2e2238', n=5, rot=(-16 * c2, 0, 16 * s2), shade=.7, top='#7a4c68')
p.done()
p = Prop('arena_brasa_luz', angle=40)     # grietas al rojo
for i in range(7):
    a = i * 2 * math.pi / 7 + .2
    pts = [(math.sin(a + .16 * math.sin(k * 2.3 + i)) * (1.2 + k * 1.35), .075, math.cos(a + .16 * math.sin(k * 2.3 + i)) * (1.2 + k * 1.35), .10 - .012 * k) for k in range(6)]
    tube(p, pts, '#ff6a1e', 4, top='#ffd257', shade=1)
p.done()
p = Prop('arena_hielo', angle=25)
for k, d in enumerate(SPOTS):
    a = R(d)
    for q, (h, r, o, t) in enumerate(((4.2, .75, 0, 10), (2.6, .52, .17, 22), (1.9, .45, -.16, 26))):
        s2, c2 = math.sin(a + o), math.cos(a + o)
        p.cyl(r, r * .8, h * .6, (s2 * 10, -.4, c2 * 10), '#8fc4ee', n=6, rot=(t * c2, 0, -t * s2), shade=.7, top='#d9f2ff')
        x, y, z = s2 * (10 + h * .6 * math.sin(R(t))), -.4 + h * .6 * math.cos(R(t)), c2 * (10 + h * .6 * math.sin(R(t)))
        p.cyl(r * .8, .02, h * .5, (x, y, z), '#c6e8ff', n=6, rot=(t * c2, 0, -t * s2), shade=.9, top='#ffffff')
p.done()

# ---------------------------------------------------------------- la cueva de la bruja: por fuera, una cara; por dentro, su casa
ROCK, ROCK2, DARK = '#3b3350', '#66598a', '#1e1828'
MW, MH = .36, 5.4                          # medio ángulo y alto de la boca


def shell(p, r, h, color, top, inward, seed, wob, shade):
    bm = bmesh.new()
    n, m, rows = 44, 11, []
    for j in range(m + 1):
        t = j / m * math.pi / 2
        row = []
        for i in range(n):
            a = (i + .5) * 2 * math.pi / n - math.pi
            k = r * math.cos(t) ** .72 if j < m else 0
            q = 1 + wob * noise.noise(Vector((math.sin(a) * 2.1, j * .55, math.cos(a) * 2.1 + seed)))
            row.append(bm.verts.new((math.sin(a) * k * q, -.4 + (h + .4) * math.sin(t) * (1 + (q - 1) * .5), math.cos(a) * k * q)))
        rows.append(row)
    for j in range(m):
        for i in range(n):
            a = (i + 1) * 2 * math.pi / n - math.pi
            if abs(a) < MW and rows[j][i].co.y < MH - .9:
                continue
            f = (rows[j][i], rows[j][(i + 1) % n], rows[j + 1][(i + 1) % n], rows[j + 1][i])
            bm.faces.new(f[::-1] if inward else f)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.001)
    p.add(bm, color, (0, 0, 0), shade=shade, top=top)


p = Prop('guarida', angle=48)
shell(p, 16, 13.5, ROCK, ROCK2, False, 1, .20, .5)
for k in range(13):                        # el marco de la boca
    t = math.pi * k / 12
    x, y = math.cos(t) * 5.3, max(.2, math.sin(t) * (MH + .2))
    for z, r in ((14.6, 1.35), (13.0, 1.15)):
        p.ball(r + .16 * math.sin(k * 2.1), (x, y, z - .10 * abs(x)), mix(ROCK, ROCK2, .3 * (k % 3)), sub=2, wob=.22, shade=.55, top=ROCK2)
for x in (-5.3, 5.3):
    for y, z, q in ((4.9, 14.4, 1.35), (4.7, 12.6, 1.3), (5.6, 13.4, 1.2)):
        p.ball(q, (x, y, z), ROCK, sub=2, wob=.22, shade=.55, top=ROCK2)
for i, (x, l) in enumerate(((-3.6, 1.5), (-2.5, 2.2), (-1.3, 1.5), (-.2, 1.9), (1.0, 1.45), (2.2, 2.3), (3.4, 1.6))):   # colmillos de piedra
    p.cyl(.03, .48, l, (x, 5.35 - l - .05 * x * x, 14.8), '#d8cbb0', n=6, shade=.75, top='#8a7c86')
for x, l in ((-4.0, 1.7), (-3.2, 1.0), (4.1, 1.8), (3.2, 1.0)):
    p.cyl(.45, .03, l, (x, -.1, 15.0), '#a89a98', n=6, shade=.7, top='#efe4c8')
for x in (-1, 1):                          # cuencas y cejas
    p.ball(1.75, (x * 4.0, 8.3, 11.7), DARK, (1.15, .72, .7), sub=2, rot=(0, x * 18, x * 20), shade=.8)
    p.ball(1.5, (x * 4.2, 9.75, 11.7), ROCK, (1.75, .55, .9), sub=2, wob=.2, rot=(0, x * 18, x * 24), shade=.6, top=ROCK2)
p.ball(1.3, (0, 7.2, 13.5), ROCK, (.8, 1.2, .9), sub=2, wob=.2, shade=.6, top=ROCK2)
for i in range(11):                        # cuernos de roca y árboles secos encima
    a, y = i * 2 * math.pi / 11 + .5, 9.8 + 2.2 * math.sin(i * 1.7)
    if abs((a + math.pi) % (2 * math.pi) - math.pi) < .5: continue
    k = 16 * math.cos(math.asin(min(.98, y / 13.5))) ** .72 * .95
    p.cyl(.75, .03, 2.6 + 1.3 * (i % 3), (math.sin(a) * k, y - .8, math.cos(a) * k), ROCK, n=5, rot=(26 * math.cos(a), 0, -26 * math.sin(a)), shade=.6, top=ROCK2)
for x, z, h in ((-6.5, 6.2, 5.0), (7.0, 4.5, 4.2), (0, -5.5, 5.6)):
    y = 10.0
    tube(p, [(x, y - 1.5, z, .38), (x + .3, y + h * .4, z, .24), (x - .2, y + h * .75, z, .14), (x + .4, y + h, z, .03)], '#2c2433', 6, shade=.8)
    for b in range(4):
        a, q = b * 1.7 + x, y + h * (.35 + .13 * b)
        tube(p, [(x + .1, q, z, .12), (x + math.sin(a) * 1.0, q + .5, z + math.cos(a) * 1.0, .07), (x + math.sin(a) * 1.7, q + .4, z + math.cos(a) * 1.7, .02)], '#2c2433', 4, shade=.8)
p.done()

p = Prop('guarida_dentro', angle=48)       # lleva algo de luz propia: ahí no llega el sol
shell(p, 12.6, 10.6, '#4a3a68', '#2a2140', True, 5, .10, .62)
p.cyl(12.9, 12.9, .06, (0, -.02, 0), '#4c4068', n=36, shade=1, top='#5a4c78')
for i in range(46):                        # losas viejas, cada una de un tono
    a, d = i * 2.39996, 1.75 * math.sqrt(i + .6)
    p.cyl(.98, .92, .03, (math.sin(a) * d, .005, math.cos(a) * d), ['#655688', '#54466f', '#5f4f80', '#4d4168'][i * 7 % 4], n=6, rot=(0, i * 23, 0), shade=1, top=['#6e5e94', '#5c4d7a', '#675789', '#564972'][i * 7 % 4])
for i in range(26):                        # estalactitas dentro
    a, d = i * 2.4, 3.0 + (i * 37 % 80) / 10
    y, l = 10.6 * math.sqrt(max(.02, 1 - (d / 12.8) ** 2)) + .2, .8 + (i * 29 % 17) / 10
    p.cyl(.02, .18 + .10 * (i % 3), l, (math.sin(a) * d, y - l, math.cos(a) * d), '#5a4c74', n=5, shade=1.1, top='#42365a')
for d, r, h in ((62, 11.2, 2.4), (100, 11.4, 1.7), (-70, 11.2, 2.0), (-112, 11.3, 2.7), (150, 11.0, 1.6), (-148, 11.0, 2.0)):
    a = R(d)
    for o, q in ((0, 1), (.09, .6), (-.10, .5)):
        p.cyl(.55 * q + .1, .03, h * q, (math.sin(a + o) * r, -.05, math.cos(a + o) * r), '#5a4c74', n=6, shade=.7, top='#8a78a8')
# su rincón, al fondo (-z): caldero, estantes con frascos, jaulas y telarañas
p.cyl(1.9, 1.6, .5, (0, -.05, -8.6), '#5a4c74', n=10, bevel=.1, top='#7a6a96')
p.ball(1.35, (0, 1.35, -8.6), '#2c2838', (1, .86, 1), sub=3, cut=-1.0, shade=.7, top='#5a5474')
tube(p, [(math.cos(a) * 1.12, 2.05, -8.6 + math.sin(a) * 1.12, .15) for a in [k * 2 * math.pi / 20 for k in range(21)]], '#4a4460', 6)
for s in (-1, 1):
    for y in (1.2, 2.6, 4.0):
        p.box((3.4, .14, .7), (s * 5.4, y, -9.6), '#5b4234', bevel=.03, rot=(0, s * -28, 0))
        for i in range(5):
            u = -1.35 + i * .66
            x, z = s * 5.4 + math.cos(R(s * -28)) * u, -9.6 - math.sin(R(s * -28)) * u
            c = ['#7a9a4a', '#8a4a9a', '#4a8a9a', '#a07040', '#9a3a4a'][(i + int(y) + (s > 0)) % 5]
            p.cyl(.17, .14, .42 + .12 * (i % 3), (x, y + .13, z), c, n=8, bevel=.03, shade=.7, top='#d8d0c0')
for x, z, l in ((-6.6, -3.6, 4.4), (6.9, -2.4, 3.8), (-5.0, 5.0, 5.0)):      # jaulas vacías
    tube(p, [(x, 9.0, z, .035), (x, l + 1.5, z, .035)], '#1e1a26', 4)
    p.cyl(.75, .75, .10, (x, l, z), '#1e1a26', n=10)
    p.cyl(.70, .10, .5, (x, l + 1.1, z), '#1e1a26', n=10)
    for i in range(8):
        a = i * math.pi / 4
        p.cyl(.03, .03, 1.1, (x + math.sin(a) * .68, l, z + math.cos(a) * .68), '#3a3448', n=4)
for x, z, y, k in ((-7.6, 6.6, 5.6, 1), (7.9, 6.2, 5.2, -1)):
    for i in range(6):
        a = R(200 + i * 28)
        tube(p, [(x, y, z, .02), (x + math.cos(a) * 2.6 * k, y + math.sin(a) * 2.2, z - .3, .015)], '#cfc8dc', 3, shade=1)
    for q in (.8, 1.5, 2.2):
        tube(p, [(x + math.cos(R(200 + i * 28)) * q * k * (1 - .06 * (i % 2)), y + math.sin(R(200 + i * 28)) * q * .85, z - .3 * q / 2.6, .014) for i in range(6)], '#cfc8dc', 3, shade=1)
p.done()

p = Prop('guarida_luz', angle=40)
for x in (-1, 1):                          # los ojos de la cueva
    p.ball(1.0, (x * 4.0, 8.15, 13.0), '#8cff5a', (1.15, .5, .42), sub=2, rot=(0, x * 18, x * 20), shade=1, top='#e6ffb0')
p.cyl(1.05, 1.05, .06, (0, 2.0, -8.6), '#5cff6a', n=18, shade=1, top='#d8ffb0')
WEB = [i * 360 / 10 + 18 for i in range(10)]   # una telaraña de luz en el suelo: hilos y vueltas que cuelgan
for d in WEB:
    a = R(d)
    tube(p, [(math.sin(a) * .5, .07, math.cos(a) * .5, .035), (math.sin(a) * 6.6, .07, math.cos(a) * 6.6, .06)], '#4be86a', 4, shade=1)
for q, w in ((1.3, .035), (2.6, .045), (4.1, .05), (5.8, .07)):
    pts = []
    for d in WEB + [WEB[0] + 360]:
        for o, k in ((0, 1), (12, .90), (24, .90)):
            a = R(d + o)
            pts.append((math.sin(a) * q * k, .07, math.cos(a) * q * k, w))
    tube(p, pts[:-2], '#5cff6a', 4, shade=1)
for i, d in enumerate(WEB):                # velas alrededor, sin tapar la entrada
    if abs((d + 180) % 360 - 180) < 40: continue
    x, z = math.sin(R(d)) * 7.2, math.cos(R(d)) * 7.2
    p.cyl(.16, .14, .55 + .2 * (i % 3), (x, .02, z), '#e8dcc4', n=8, shade=1, top='#fff6dc')
    p.ball(.12, (x, .75 + .2 * (i % 3), z), '#ffb52e', (1, 1.7, 1), sub=1, shade=1, top='#fff6c0')
for d in (38, -38, 92, -92, 152, -152):    # antorchas de fuego verde por la pared
    x, z = math.sin(R(d)) * 11.7, math.cos(R(d)) * 11.7
    for q, (r, up) in enumerate(((.42, 0), (.30, .42), (.16, .82))):
        p.ball(r, (x * (1 - .004 * q), 3.7 + up, z * (1 - .004 * q)), ['#3fdc5a', '#8cff5a', '#e6ffb0'][q], (1, 1.35, 1), sub=1, wob=.12, shade=1)
for x, y, z, r in ((-.4, 2.25, -8.4, .22), (.3, 2.35, -8.8, .18), (.1, 2.8, -8.5, .13), (-.2, 3.2, -8.7, .09)):
    p.ball(r, (x, y, z), '#a8ff8a', sub=1, shade=1)
for d, r, k, c in ((55, 10.6, 1, '#7dff9a'), (75, 11.2, .7, '#b48cff'), (108, 10.8, 1.1, '#7dff9a'), (128, 10.5, .7, '#b48cff'), (-52, 10.7, .9, '#b48cff'), (-82, 11.2, 1.1, '#7dff9a'), (-100, 10.7, .7, '#b48cff'), (-130, 10.6, 1, '#7dff9a'), (35, 10.9, .8, '#b48cff'), (-36, 10.9, .8, '#7dff9a')):
    x, z = math.sin(R(d)) * r, math.cos(R(d)) * r
    p.cyl(.10 * k, .07 * k, .55 * k, (x, -.05, z), mix(c, '#ffffff', .5), n=6, shade=1)
    p.ball(.36 * k, (x, .55 * k, z), c, (1, .62, 1), sub=1, cut=-.03, shade=1, top='#ffffff')
for s in (-1, 1):                          # velas entre los frascos
    for i in range(3):
        p.cyl(.06, .02, .22, (s * (4.4 + i * .9), 4.62, -10.0 + i * .5), '#ffb52e', n=5, shade=1, top='#fff6c0')
p.done()

# ---------------------------------------------------------------- la muralla, el refugio y la batalla
STONE, STONE2, MORTAR = '#c9c0e6', '#b3a7da', '#8d80ba'
# ---------------------------------------------------------------- la tienda de Don Caracol: el frente (+z) es su cara
SKIN, SKIN2, SHELL, SHELL2 = '#ffc9a3', '#ffe3cc', '#b58cf0', '#7fd6d0'
p = Prop('tienda', angle=60)
p.ball(.78, (0, .30, .1), SKIN, (1.0, .46, 2.45), sub=3, cut=-.30, top=SKIN2, shade=.72)              # el pie
for i in range(9):                                                                                 # volante del borde
    t = -1.45 + i * .40
    w = .80 * math.sqrt(max(.05, 1 - (t / 1.95) ** 2))
    for sx in (-1, 1):
        p.ball(.20, (sx * w, .12, .1 + t), SKIN2, (.8, .5, 1.1), sub=1, shade=.85)
tube(p, [(0, .45, 1.15, .44), (0, .95, 1.45, .40), (0, 1.45, 1.55, .42)], SKIN, 12, top=SKIN2, shade=.8)  # cuello
p.ball(.56, (0, 1.78, 1.62), SKIN, (1.05, .92, .95), sub=3, top=SKIN2, shade=.86)                     # cabeza
for sx in (-1, 1):
    tube(p, [(sx * .24, 2.15, 1.58, .085), (sx * .34, 2.50, 1.62, .07), (sx * .40, 2.74, 1.66, .07)], SKIN, 8, shade=.9)
    p.ball(.215, (sx * .41, 2.86, 1.68), '#ffffff', (1, 1.08, 1), sub=2, shade=.96)
    p.ball(.135, (sx * .405, 2.86, 1.80), '#3a2a5e', (.9, 1.12, .75), sub=2, shade=1)
    p.ball(.05, (sx * .405 + .05, 2.92, 1.895), '#ffffff', sub=1, shade=1)
    p.ball(.10, (sx * .36, 1.68, 2.03), '#ff9a9a', (1, .62, .4), sub=1, shade=1)                      # mofletes
tube(p, [(-.20, 1.66, 2.10, .024), (-.10, 1.59, 2.145, .028), (0, 1.565, 2.155, .028), (.10, 1.59, 2.145, .028), (.20, 1.66, 2.10, .024)], '#8a3b52', 6, shade=1)
for sx in (-1, 1):                                                                                 # bigote de tendero
    tube(p, [(0, 1.745, 2.15, .055), (sx * .15, 1.72, 2.15, .062), (sx * .29, 1.755, 2.09, .042), (sx * .37, 1.85, 2.02, .012)], '#8c5a3c', 7, shade=.95)
p.cyl(.30, .30, .05, (.02, 2.215, 1.50), '#7a4fd0', n=16, bevel=.015, rot=(-6, 0, 6))                 # bombín
p.cyl(.20, .18, .26, (.02, 2.25, 1.50), '#7a4fd0', n=16, bevel=.05, rot=(-6, 0, 6))
p.cyl(.206, .204, .06, (.02, 2.255, 1.50), '#ffd23f', n=16, rot=(-6, 0, 6))
# concha: rueda de lado con la espiral a la vista
p.cyl(1.32, 1.32, .92, (-.46, 1.62, -.45), SHELL, n=26, bevel=.20, rot=(0, 0, -90), shade=.78, top='#d9bcff')
for sx in (-1, 1):
    pts = []
    for k in range(34):
        a, r = k * .37, 1.10 * (1 - k / 36)
        pts.append((sx * (.47 + .16 * (k / 33)), 1.62 + math.sin(a) * r, -.45 + math.cos(a) * r, .125 * (1 - k / 44)))
    tube(p, pts, SHELL2, 7, top='#c5fff4', shade=.88)
    p.ball(.16, (sx * .64, 1.62, -.45), '#ffd23f', (.6, 1, 1), sub=2)
# toldo a rayas y mostrador a cada lado
for sx in (-1, 1):
    for i in range(6):
        p.box((.95, .07, .40), (sx * 1.02, 2.62, -1.45 + i * .40), '#ff5a7e' if i % 2 else '#ffffff', bevel=.02, rot=(0, 0, -sx * 24), center=True, shade=.95)
        p.box((.05, .20, .40), (sx * 1.45, 2.30, -1.45 + i * .40), '#ff5a7e' if i % 2 else '#ffffff', bevel=.02, center=True, shade=.95)
    for z in (-1.55, .50):
        p.cyl(.045, .045, 2.36, (sx * 1.40, 0, z), '#ffffff', n=8, shade=.85)
    p.box((.52, .10, 2.10), (sx * 1.18, .92, -.52), '#e0b070', bevel=.03)
    p.box((.10, .55, 2.00), (sx * 1.36, .40, -.52), '#c98a4b', bevel=.03)
# lo que vende
p.cyl(.24, .24, .04, (1.18, 1.03, -1.15), '#ffd98a', n=14, bevel=.01)
p.ball(.15, (1.18, 1.06, -1.15), '#ffd98a', (1, .85, 1), sub=2, cut=0)
p.box((.30, .38, .10), (1.16, 1.03, -.55), '#ff6fb5', bevel=.03, rot=(-14, -90, 0))
p.ball(.17, (1.18, 1.16, .10), '#5ec8ff', (1, .8, 1), sub=2, cut=-.09)
p.cyl(.17, .12, .20, (-1.18, 1.02, -1.15), '#8ddb4f', n=12, bevel=.03)
p.ball(.16, (-1.18, 1.17, -.55), '#ffb03a', sub=2)
p.box((.32, .24, .32), (-1.18, 1.02, .10), '#7a4fd0', bevel=.05)
p.box((.06, .25, .34), (-1.18, 1.02, .10), '#ffd23f', bevel=.01)
# letrero: una moneda enorme
p.cyl(.05, .05, .75, (0, 2.85, -.45), '#c98a4b', n=8)
p.cyl(.44, .44, .12, (0, 3.86, -.51), '#ffc42e', n=22, bevel=.04, rot=(90, 0, 0), top='#ffe27a')
p.ext(star_pts(.25), .17, (0, 3.86, -.45), '#fff3b8', bevel=.02)
p.done()

p = Prop('moneda', angle=40)
p.cyl(.30, .30, .09, (0, 0, -.045), '#ffc42e', n=18, bevel=.025, rot=(90, 0, 0), top='#ffe27a', shade=1)
p.ext(star_pts(.17), .125, (0, 0, 0), '#fff3b8', bevel=.012)
p.done()

p = Prop('muralla', angle=45)            # su frente (+z) mira a la plaza; hunde los pies un metro
p.box((10.0, 4.2, 1.15), (0, -1.0, 0), STONE2, bevel=.08, shade=.62, top='#e6dffa')
random_rows = [(-4.1, .15, 1.5), (-2.6, .15, 1.2), (2.6, .15, 1.4), (4.1, .15, 1.3), (-3.5, .95, 1.6), (3.3, .95, 1.6), (-4.3, 1.75, 1.0), (-2.7, 1.75, 1.5), (2.5, 1.75, 1.2), (4.0, 1.75, 1.5), (-3.6, 2.5, 1.3), (3.4, 2.5, 1.4)]
for x, y, w in random_rows:
    p.box((w, .62, 1.36), (x, y, 0), STONE if int(x * 10) % 2 else '#d8d0f2', bevel=.10, seg=2, shade=.78)
for i in range(7):
    if i != 3:
        p.box((.86, .80, 1.42), (-4.5 + i * 1.5, 3.1, 0), STONE, bevel=.10, seg=2, shade=.82, top='#f1ecff')
p.cyl(1.95, 1.62, 5.6, (0, -1.0, 0), STONE2, n=14, bevel=.12, shade=.60, top='#d8d0f2')
for k in range(3):
    for a in range(5):
        t = a * 72 + k * 36 + 18
        r = 1.79 - k * .10
        p.box((1.0, .58, .30), (math.sin(R(t)) * r, .35 + k * 1.35, math.cos(R(t)) * r), '#d8d0f2' if (a + k) % 2 else STONE, bevel=.09, seg=2, rot=(0, t, 0), shade=.85)
p.cyl(2.0, 2.0, .42, (0, 4.45, 0), STONE, n=14, bevel=.10, top='#f1ecff')
for a in range(8):
    p.box((.62, .62, .46), (math.sin(R(a * 45)) * 1.70, 4.85, math.cos(R(a * 45)) * 1.70), STONE, bevel=.09, seg=2, rot=(0, a * 45, 0), top='#f1ecff')
p.cyl(.62, .40, .62, (0, 4.85, 0), GOLD, n=10, bevel=.06, top='#fff0a0')
p.box((1.0, 1.5, .10), (0, .55, 1.72), '#8a5a3c', bevel=.04, seg=2)
p.cyl(.50, .50, .10, (0, 2.05, 1.67), '#8a5a3c', n=14, rot=(90, 0, 0))
p.done()

p = Prop('muralla_color', angle=30)      # lo que cada torre tiñe con su color del arcoíris
p.ball(.62, (0, 6.35, 0), '#ffffff', (.86, 1.45, .86), sub=1, shade=.9)
for s in (-1, 1):
    p.box((1.05, 1.75, .07), (s * 3.45, 1.0, .74), '#ffffff', bevel=.02, shade=.8)
    p.ext([(-.525, .28), (.525, .28), (0, -.28)], .07, (s * 3.45, .75, .74), '#ffffff', shade=.8)
p.cyl(.36, .36, .10, (0, 3.35, 1.66), '#ffffff', n=16, rot=(90, 0, 0), shade=1)
p.done()

p = Prop('cimiento', angle=45)           # dónde irá cada tramo: piedras apiladas, estacas y cuerda
for i, (x, z, w, h) in enumerate(((-4.2, .1, 1.2, .34), (-3.0, -.2, .9, .26), (-1.9, .15, 1.0, .40), (1.9, -.1, 1.1, .34), (3.0, .2, .9, .28), (4.1, -.1, 1.2, .38), (-3.6, .75, .7, .22), (3.6, .8, .7, .24))):
    p.box((w, h, .8), (x, -.04, z), STONE if i % 2 else '#d8d0f2', bevel=.09, seg=2, rot=(0, i * 23 % 40 - 20, 0), shade=.8)
for a in range(9):
    t = a * 40
    p.box((.95, .30, .48), (math.sin(R(t)) * 1.62, -.03, math.cos(R(t)) * 1.62), STONE if a % 2 else '#d8d0f2', bevel=.08, seg=2, rot=(0, t, 0), shade=.8)
for x in (-5.0, 5.0):
    p.cyl(.09, .07, 1.2, (x, -.1, .6), '#a9744c', n=7)
    p.ball(.12, (x, 1.14, .6), GOLD, sub=1)
p.box((.9, .5, .6), (.1, -.02, .2), '#a9744c', bevel=.04, shade=.8)
p.box((.12, .75, .12), (.25, .4, .2), '#8a5a3c', bevel=.02, rot=(0, 0, -24))
p.box((.46, .26, .26), (.55, 1.02, .2), '#8f8ca8', bevel=.04, rot=(0, 0, -24))
p.done()

p = Prop('arco_cupula', angle=60)        # una costilla de la cúpula: de la torre al centro, sobre la plaza
rib = [(0, 6.6 + 12.4 * math.sin(k / 22 * math.pi / 2), 24 - 24 * math.cos(k / 22 * math.pi / 2), .24 - .10 * k / 22) for k in range(23)]
tube(p, rib, '#ffffff', 5, shade=1)
p.done()

p = Prop('refugio', angle=55)            # madriguera con puerta redonda; el frente mira a la plaza
p.ball(3.7, (0, -.5, -1.0), '#7fcf6a', (1, .86, .92), sub=3, wob=.03, cut=-.10, shade=.60, top='#b4ec8c')
p.cyl(1.72, 1.72, 1.5, (0, 1.38, .86), '#c9c0e6', n=22, bevel=.10, rot=(90, 0, 0), shade=.8)
p.cyl(1.36, 1.36, 1.62, (0, 1.38, .86), '#5a3a2c', n=22, rot=(90, 0, 0), shade=.55)
p.box((3.6, .35, 1.6), (0, -.18, 2.0), '#d8d0f2', bevel=.08, seg=2)
for a in range(-60, 61, 30):
    p.box((.62, .40, .34), (math.sin(R(a)) * 1.72, 1.38 - .2 + math.cos(R(a)) * 1.72, 2.36), '#f1ecff', bevel=.08, seg=2, rot=(0, 0, -a))
for s in (-1, 1):
    p.cyl(.62, .62, .26, (s * 2.35, 1.45, 1.35), '#a9744c', n=16, rot=(90, s * 34, 0), bevel=.05)
    p.ball(.52, (s * 2.5, .1, 2.0), '#66bb55', (1, .8, .9), sub=2, wob=.08, top='#a5e082')
for x, y, z, k in ((-1.9, 2.0, .2, '#ff8fb8'), (1.7, 2.25, -.2, '#ffd23f'), (-.6, 2.72, -.6, '#ffffff'), (.9, 2.62, -1.2, '#ff8fb8'), (2.5, 1.35, -.6, '#8fd0ff'), (-2.6, 1.2, -.5, '#ffd23f')):
    p.ball(.17, (x, y, z), k, (1, .7, 1), sub=1)
p.cyl(.30, .26, 1.0, (-1.3, 2.2, -1.3), '#b3a7da', n=8, bevel=.05)
for s in (-1, 1):                        # el marco de la campana
    p.box((.22, 2.6, .22), (3.9 + s * .75, 0, 1.6), '#a9744c', bevel=.04)
p.box((2.2, .24, .30), (3.9, 2.55, 1.6), '#8a5a3c', bevel=.06)
p.ext([(-1.3, 0), (1.3, 0), (0, .62)], .9, (3.9, 2.76, 1.6), '#ff7aa8', bevel=.05)
p.done()

p = Prop('refugio_luz', angle=40)
for s in (-1, 1):
    p.cyl(.46, .46, .06, (s * 2.42, 1.45, 1.52), '#ffe89a', n=14, rot=(90, s * 34, 0), shade=1)
p.done()

p = Prop('refugio_puerta', angle=40)     # rueda: se abre girando
p.cyl(1.34, 1.34, .20, (0, 0, -.10), '#e2674a', n=22, bevel=.05, rot=(90, 0, 0), shade=.85)
for x in (-.72, 0, .72):
    p.box((.07, 2 * math.sqrt(1.28 ** 2 - x * x), .04), (x, -math.sqrt(1.28 ** 2 - x * x), .12), '#b84a34', bevel=.01)
p.ext(star_pts(.42), .08, (0, .05, .15), GOLD, bevel=.02, top='#fff0a0')
p.ball(.10, (.95, 0, .16), GOLD, sub=1)
p.done()

p = Prop('campana', angle=60)            # cuelga del origen
p.cyl(.10, .10, .16, (0, -.14, 0), GOLD, n=8)
p.cyl(.30, .20, .34, (0, -.46, 0), GOLD, n=18, shade=.85, top='#fff0a0')
p.cyl(.46, .30, .42, (0, -.86, 0), GOLD, n=18, shade=.75)
p.cyl(.50, .46, .10, (0, -.94, 0), '#ffe88a', n=18, bevel=.03)
p.ball(.12, (0, -.98, 0), '#c98a2a', sub=1)
p.done()

p = Prop('patito', angle=60)
p.ball(.26, (0, .22, 0), '#ffd83f', (1, .78, 1.22), sub=2, shade=.85, top='#ffec8a')
p.ball(.19, (0, .52, .16), '#ffd83f', sub=2, shade=.9, top='#ffec8a')
p.ball(.09, (0, .49, .35), '#ff8a3d', (1.1, .5, 1), sub=1)
p.cyl(.09, .01, .20, (0, .28, -.30), '#ffd83f', n=6, rot=(-50, 0, 0))
for s in (-1, 1):
    p.ball(.032, (s * .08, .57, .32), '#23263a', sub=1, shade=1)
    p.ball(.12, (s * .24, .25, -.02), '#ffc62a', (.4, .7, 1.2), sub=1)
p.done()

p = Prop('pluma', angle=50)              # la que deja caer el fénix
p.ext([(0, -.62), (.10, -.30), (.20, .05), (.17, .38), (0, .66), (-.13, .36), (-.17, .04), (-.09, -.30)], .05, (0, .7, 0), '#ff4f86', bevel=.02, top='#ff9ab8')
p.ext([(0, .30), (.13, .40), (0, .66), (-.10, .40)], .08, (0, .7, 0), '#2fd6d0', bevel=.02)
p.cyl(.020, .012, 1.3, (0, -.12, .03), '#ffe88a', n=5)
p.done()

p = Prop('sombra', angle=70)             # la nube que trae los ojos
for x, y, z, r in ((0, 0, 0, 3.0), (-2.9, .2, .1, 2.5), (2.9, .1, 0, 2.5), (-5.2, -.3, .1, 1.8), (5.2, -.4, .2, 1.8), (-1.6, 1.7, 0, 2.0), (1.8, 1.8, .1, 2.0), (0, -1.6, .1, 2.1), (-3.4, -1.3, 0, 1.6), (3.5, -1.4, .1, 1.6), (-7.0, -.9, 0, 1.0), (7.0, -1.0, 0, 1.0)):
    p.ball(r, (x, y, z), '#3a2160', (1, .8, .42), sub=2, wob=.10, shade=.55, top='#6a4aa0')
p.done()

p = Prop('ojos_vibora', angle=60)        # dos ojos en la sombra: nada más se ve de ella
for s in (-1, 1):
    p.ball(1.0, (s * 1.7, 0, 0), '#ffffff', (1.15, .60, .30), sub=3, rot=(0, 0, s * 20), shade=1)
    p.ball(.52, (s * 1.7, 0, .16), '#3a1060', (.26, 1.0, .40), sub=2, rot=(0, 0, s * 8), shade=1)
p.done()

# ---------------------------------------------------------------- el final
for name, k in (('nota_a', 0), ('nota_b', 1), ('nota_c', 2)):    # la nana, en tres trozos
    p = Prop(name, angle=60)
    for x in ((0,), (-.22, .22), (0,))[k]:
        p.ball(.17, (x - .06, .20, 0), GOLD, (1.25, .85, .8), sub=2, rot=(0, 0, 24), top='#fff0a0')
        p.cyl(.035, .035, .82, (x + .10, .22, 0), '#ffe88a', n=7)
    if k == 0:
        tube(p, [(.10, 1.02, 0, .05), (.26, .90, 0, .045), (.34, .72, 0, .03), (.28, .58, 0, .01)], '#c9a8ff', 6, shade=1)
    if k == 1:
        p.box((.52, .13, .08), (.10, .95, 0), '#ff9ad0', bevel=.03, rot=(0, 0, 8))
    if k == 2:
        p.ext([(math.cos(a) * .20, math.sin(a) * .20) for a in [math.pi * (.35 + 1.5 * i / 12) for i in range(13)]] + [(math.cos(a) * .15 + .07, math.sin(a) * .15) for a in [math.pi * (1.80 - 1.4 * i / 12) for i in range(13)]], .10, (.16, 1.12, 0), '#bfe4ff', bevel=.02, shade=1)
    p.done()

p = Prop('espejo_marco', angle=50)
tube(p, [(math.sin(a) * .42, .62 + math.cos(a) * .50, 0, .075) for a in [i * 2 * math.pi / 20 for i in range(21)]], '#8fd6ff', 7, top='#e9faff', shade=.85)
for a in range(0, 360, 60):
    p.ball(.09, (math.sin(R(a)) * .47, .62 + math.cos(R(a)) * .55, .03), '#c9b8ff', (.8, 1.5, .8), sub=0)
p.done()
p = Prop('espejo_cristal', angle=20)
p.ball(.46, (0, .62, 0), '#d6f6ff', (.88, 1.08, .16), sub=2, shade=.95, top='#ffffff')
p.box((.07, .46, .02), (-.12, .44, .08), '#ffffff', bevel=.01, rot=(0, 0, -22), shade=1)
p.done()
p = Prop('espejo_mango', angle=50)
p.cyl(.09, .07, .72, (0, .10, 0), '#8fd6ff', n=8, bevel=.02, top='#e9faff')
p.ball(.13, (0, .06, 0), '#c9b8ff', (.9, 1.2, .9), sub=0)
p.cyl(.16, .11, .12, (0, .78, 0), '#e9faff', n=8, bevel=.03)
p.done()

p = Prop('osito', angle=60)
p.ball(.27, (0, .27, 0), '#c98f5e', (1, 1.05, .86), sub=2, shade=.8)
p.ball(.18, (0, .24, .13), '#f2d3a6', (1, 1.05, .7), sub=2)
p.ball(.24, (0, .66, .03), '#c98f5e', (1.06, .95, .92), sub=2, shade=.85)
p.ball(.11, (0, .60, .21), '#f2d3a6', (1.15, .85, .8), sub=2)
p.ball(.04, (0, .64, .30), '#3a2433', (1.3, .9, .8), sub=1)
for s in (-1, 1):
    p.ball(.09, (s * .19, .86, .01), '#c98f5e', (1, 1, .6), sub=2)
    p.ball(.05, (s * .19, .86, .05), '#f2b8c0', (1, 1, .5), sub=1)
    p.ball(.033, (s * .09, .70, .235), '#23263a', sub=1, shade=1)
    p.ball(.10, (s * .27, .38, .07), '#c98f5e', (.9, 1.4, .9), sub=2, rot=(0, 0, s * 34))
    p.ball(.12, (s * .17, .08, .17), '#c98f5e', (.9, .9, 1.4), sub=2)
p.box((.16, .16, .03), (.13, .30, .235), '#ff8fb4', bevel=.02, rot=(0, 20, 12))
p.done()
p = Prop('mantita', angle=60)
for i, c in enumerate(('#8fb8ff', '#ffe08a', '#ff9ab8', '#a7e59a')):
    p.box((.80 - i * .03, .10, .60 - i * .03), (.01 * i, i * .095, 0), c, bevel=.045, seg=2, rot=(0, i * 3 - 4, 0), shade=.86)
p.box((.24, .03, .24), (.10, .395, .04), '#ffffff', bevel=.01, rot=(0, 18, 0))
p.ext(star_pts(.10), .03, (.10, .43, .04), GOLD, rot=(-90, 18, 0))
for x in (-.36, -.22, -.08, .06, .20, .34):
    p.box((.03, .02, .10), (x, .03, .33), '#ffffff', bevel=.005)
p.done()
p = Prop('cascabel', angle=60)
p.ball(.30, (0, .32, 0), GOLD, sub=3, shade=.8, top='#fff0a0')
p.cyl(.305, .305, .06, (0, .29, 0), '#ffe88a', n=24, bevel=.02)
p.box((.34, .05, .10), (0, .10, .22), '#5a3a2c', bevel=.02, rot=(-38, 0, 0))
p.ball(.06, (-.15, .12, .20), '#5a3a2c', sub=1)
p.ball(.06, (.15, .12, .20), '#5a3a2c', sub=1)
tube(p, [(0, .60, 0, .03), (.09, .70, 0, .03), (0, .78, 0, .03), (-.09, .70, 0, .03), (0, .60, 0, .03)], '#ff7aa8', 6)
for s in (-1, 1):
    p.ball(.12, (s * .15, .66, 0), '#ff7aa8', (1.3, .8, .5), sub=1, rot=(0, 0, s * 24))
p.done()

p = Prop('corro', angle=50)             # piedras en círculo y una luna en el suelo
p.cyl(3.3, 3.45, .14, (0, -.04, 0), '#cfc4ff', n=32, bevel=.05, top='#e6defc')
p.cyl(2.5, 2.5, .03, (0, .10, 0), '#8c7cf0', n=32, shade=1)
moon = [(math.cos(a) * 1.7, math.sin(a) * 1.7) for a in [math.pi * (.30 + 1.4 * k / 16) for k in range(17)]] + [(math.cos(a) * 1.35 + .62, math.sin(a) * 1.35) for a in [math.pi * (1.70 - 1.4 * k / 16) for k in range(17)]]
p.ext(moon, .05, (-.1, .135, 0), '#ffe89a', rot=(-90, 0, 0), shade=1)
p.ext(star_pts(.42), .05, (.95, .135, 0), '#ffe89a', rot=(-90, 0, 0), shade=1)
for k, d in enumerate((48, 78, 108, 138, -48, -78, -108, -138)):   # abierto por delante, de donde viene Alba, y por detrás, para la cámara
    a = R(d)
    h = .92 + (k * 37 % 5) * .07            # bajas: la cámara mira por encima durante la pelea
    p.box((.95, h, .62), (math.sin(a) * 6.3, -.12, math.cos(a) * 6.3), ['#9a8cf0', '#a99cf2', '#8c7ce0'][k % 3], bevel=.16, seg=2, rot=(0, math.degrees(a), 4 - k * 17 % 9), shade=.62, top='#d9d0ff')
    p.ext(star_pts(.20), .06, (math.sin(a) * 5.96, h * .62, math.cos(a) * 5.96), '#ffe89a', rot=(0, math.degrees(a) + 180, 0), shade=1)
p.done()

p = Prop('aros', angle=60)               # la jaula de la víbora: tres aros que giran
for tilt, r, c in ((0, 1.35, '#c98aff'), (62, 1.42, '#a05cff'), (-58, 1.28, '#e0b0ff')):
    pts = []
    for i in range(33):
        a = i * 2 * math.pi / 32
        v = Vector((math.sin(a) * r, 0, math.cos(a) * r))
        v.rotate(Euler((R(tilt), R(tilt * .6), 0)))
        pts.append((v.x, v.y + 1.0, v.z, .055))
    tube(p, pts, c, 6, shade=1)
p.done()

p = Prop('aro_vuelo', angle=60)
tube(p, [(math.sin(a) * 2.7, math.cos(a) * 2.7, 0, .20) for a in [i * 2 * math.pi / 32 for i in range(33)]], '#ffffff', 8, shade=1)
for a in range(0, 360, 45):
    p.ext(star_pts(.34), .16, (math.sin(R(a)) * 2.7, math.cos(R(a)) * 2.7, .12), '#fff6c8', rot=(0, 0, -a), shade=1)
p.done()

os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_normals=True,
                          export_texcoords=False, export_materials='EXPORT', export_vertex_color='ACTIVE', export_all_vertex_colors=False,
                          export_animations=False, export_skins=False, export_morph=False)
print('OK', OUT, round(os.path.getsize(OUT) / 1e6, 2), 'MB')
