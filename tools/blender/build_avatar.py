"""Personajes de Cinderblocks -> app/assets/models: avatar.glb (cuerpo y faldas), hair.glb (peinados) y accessories.glb.

Todo se define en coordenadas del juego (Y arriba, frente +Z) y se convierte a Blender al crear la malla. Las formas son
campos de distancia (SDF) mallados con surface nets, simplificados y con normales analíticas, para que queden suaves.
El cuerpo va en metros; la cabeza y lo que lleva encima, en su propia escala (HEAD_S); lo de la espalda, en BACK_S.
Uso: blender -b -P build_avatar.py [-- cuerpo|pelo|accesorios]. Los personajes de la versión web se hicieron con el script de la etiqueta v0.1.
"""
import math
import os
import sys
import bpy
import mathutils
import numpy as np

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'app', 'assets', 'models'))

# ---- Medidas compartidas -------------------------------------------------------------------------------------
HIP_Y, NECK_Y = .767, .500      # cadera sobre el suelo y base de la cabeza sobre la cadera
HEAD_C, HEAD_H, HEAD_S = (0, .31, 0), (.315, .31, .295), .7386
BACK_S, BACK_AT = .68, (0, .045, .022)
EYE = (.126, .251)

# ---- Materiales ----------------------------------------------------------------------------------------------
# nombre: color sRGB, rugosidad, metal, alfa.  Tint / TintDark los recolorea el juego.
MATS = {
    'Skin': ('#f6c9a0', .65, 0, 1), 'Shirt': ('#ffffff', .75, 0, 1), 'Pants': ('#3d5afe', .8, 0, 1),
    'Shoes': ('#ffffff', .55, 0, 1), 'PantsDark': ('#2c40b4', .8, 0, 1), 'Hair': ('#5a3420', .6, 0, 1), 'Face': ('#ffffff', .6, 0, 1), 'Sole': ('#f3efe6', .8, 0, 1),
    'Tint': ('#ff6fb5', .6, 0, 1), 'TintDark': ('#b84d80', .65, 0, 1),
    'Gold': ('#ffc93c', .32, .45, 1), 'White': ('#fbf8f2', .6, 0, 1), 'Dark': ('#2a2b3d', .5, 0, 1),
    'Grey': ('#aab2c4', .4, .3, 1), 'Pink': ('#ff9fc6', .7, 0, 1), 'Red': ('#ff4d5e', .5, 0, 1), 'Blue': ('#5cc8ff', .5, 0, 1),
    'Leaf': ('#4cb862', .7, 0, 1), 'Wood': ('#c98a4b', .6, 0, 1), 'Glass': ('#bfeaff', .08, 0, .22), 'Flame': ('#ffab2e', 1, 0, 1),
}


def srgb(c):
    v = [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in v]


def material(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    col, rough, metal, alpha = MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (*srgb(col), 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    b.inputs['Alpha'].default_value = alpha
    if alpha < 1:
        m.surface_render_method = 'BLENDED'
    m.use_backface_culling = True
    return m


# ---- Escena --------------------------------------------------------------------------------------------------
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def B(p):
    p = np.asarray(p, float)
    return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)


def node(name, parent=None, at=(0, 0, 0), mesh=None):
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    o.location = B(at)
    o.parent = parent
    return o


def build_mesh(name, parts):
    """parts: (verts Nx3, caras, normales Nx3, material, uv por esquina o None)."""
    V, F, N, MI, UV, mats, off, any_uv = [], [], [], [], [], [], 0, False
    for v, f, n, mat, uv in parts:
        if mat not in mats:
            mats.append(mat)
        V.append(v)
        N.append(n)
        F += [tuple(int(i) + off for i in q) for q in f]
        MI += [mats.index(mat)] * len(f)
        UV += uv if uv is not None else [(0, 0)] * sum(len(q) for q in f)
        any_uv |= uv is not None
        off += len(v)
    me = bpy.data.meshes.new(name)
    me.from_pydata(B(np.concatenate(V)).tolist(), [], F)
    for m in mats:
        me.materials.append(material(m))
    me.polygons.foreach_set('material_index', MI)
    me.polygons.foreach_set('use_smooth', [True] * len(F))
    if any_uv:
        me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.asarray(UV, float).ravel())
    me.normals_split_custom_set_from_vertices(B(np.concatenate(N)).tolist())
    return me


# ---- Cara ----------------------------------------------------------------------------------------------------
def face_patch(head=None, n=16, lift=.005):
    """Rejilla que sigue la cara; el juego dibuja encima ojos y boca."""
    head = head or globals()['head']
    w, y0 = .30, -.065
    X, Y = np.meshgrid(np.linspace(-w, w, n + 1), np.linspace(y0, y0 + 2 * w, n + 1))
    Z = np.full(X.shape, .5)
    for _ in range(80):
        Z = np.maximum(Z - head((X, Y, Z)) * .8, 0)
    V = np.stack([X, Y, Z], -1).reshape(-1, 3)
    k = lambda j, i: j * (n + 1) + i
    faces = [(k(j, i), k(j, i + 1), k(j + 1, i + 1), k(j + 1, i)) for j in range(n) for i in range(n) if min(Z[j, i], Z[j, i + 1], Z[j + 1, i + 1], Z[j + 1, i]) > .04]
    N = head_grad(V, head)
    uv = [((V[i][0] + w) / (2 * w), (V[i][1] - y0) / (2 * w)) for f in faces for i in f]
    return V + N * lift, faces, N, 'Face', uv


# ---- SDF -----------------------------------------------------------------------------------------------------
def L(*a):
    return np.sqrt(sum(x * x for x in a))


def smin(a, b, k=.03):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * .25


def smax(a, b, k=.03):
    return -smin(-a, -b, k)


def many(ds, k=.02):
    d = ds[0]
    for e in ds[1:]:
        d = smin(d, e, k)
    return d


def box(p, c, h, r=0.):
    q = [np.abs(p[i] - c[i]) - (h[i] - r) for i in range(3)]
    return L(*[np.maximum(a, 0) for a in q]) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - r


def ball(p, c, r):
    return L(p[0] - c[0], p[1] - c[1], p[2] - c[2]) - r


def ell(p, c, h, rot=None):
    q = [p[i] - c[i] for i in range(3)]
    if rot is not None:
        q = rot_inv(q, rot)
    a = L(*[q[i] / h[i] for i in range(3)])
    b = L(*[q[i] / h[i] ** 2 for i in range(3)])
    return a * (a - 1) / np.maximum(b, 1e-6)


def rot_inv(q, m):
    return [m[0][i] * q[0] + m[1][i] * q[1] + m[2][i] * q[2] for i in range(3)]


def frame(up, fwd=(0, 0, 1)):
    """Matriz con columnas (x, y=up, z~fwd)."""
    y = np.array(up, float)
    y /= np.linalg.norm(y)
    x = np.cross(y, np.array(fwd, float))
    x /= np.linalg.norm(x)
    return np.stack([x, y, np.cross(x, y)], -1)


def cone(p, a, b, ra, rb):
    """Cápsula con radio variable."""
    a, b = np.array(a, float), np.array(b, float)
    ba = b - a
    pa = [p[i] - a[i] for i in range(3)]
    t = np.clip(sum(pa[i] * ba[i] for i in range(3)) / (ba @ ba), 0, 1)
    return L(*[pa[i] - ba[i] * t for i in range(3)]) - (ra + (rb - ra) * t)


def path(p, pts, k=.02):
    """pts: (x, y, z, r)"""
    return many([cone(p, a[:3], b[:3], a[3], b[3]) for a, b in zip(pts, pts[1:])], k)


def cyl(p, c, r, h, axis=1, rr=.01):
    q = [p[i] - c[i] for i in range(3)]
    ax = np.abs(q.pop(axis)) - h + rr
    d = L(*q) - r + rr
    return np.minimum(np.maximum(d, ax), 0) + L(np.maximum(d, 0), np.maximum(ax, 0)) - rr


def poly2(x, y, pts):
    pts = np.array(pts, float)
    d = np.full(x.shape, 1e9)
    s = np.ones(x.shape)
    for i in range(len(pts)):
        a, b = pts[i], pts[i - 1]
        e = b - a
        wx, wy = x - a[0], y - a[1]
        t = np.clip((wx * e[0] + wy * e[1]) / (e @ e), 0, 1)
        d = np.minimum(d, (wx - e[0] * t) ** 2 + (wy - e[1] * t) ** 2)
        c1, c2, c3 = y >= a[1], y < b[1], e[0] * wy > e[1] * wx
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s * np.sqrt(d)


def extr(d2, z, hz, r=.008):
    a, b = d2 + r, np.abs(z) - hz + r
    return np.minimum(np.maximum(a, b), 0) + L(np.maximum(a, 0), np.maximum(b, 0)) - r


def star_pts(c, R, r, n=5, a0=math.pi / 2):
    return [(c[0] + (R if i % 2 == 0 else r) * math.cos(a0 + i * math.pi / n), c[1] + (R if i % 2 == 0 else r) * math.sin(a0 + i * math.pi / n)) for i in range(2 * n)]


def heart_pts(c, s, n=36):
    out = []
    for i in range(n):
        t = 2 * math.pi * i / n
        out.append((c[0] + s * 16 * math.sin(t) ** 3 / 16, c[1] + s * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t) + 2) / 16))
    return out


def bowl(p):
    """Cráneo sin barbilla, para lo que rodea la cabeza."""
    return ell(p, HEAD_C, HEAD_H)


def head(p):
    """Un solo óvalo que se estrecha hacia abajo: mejillas llenas y barbilla pequeña, sin uniones."""
    t = np.clip((HEAD_C[1] - p[1]) / (1.05 * HEAD_H[1]), 0, 1.1)
    y = np.where(p[1] < HEAD_C[1], (p[1] - HEAD_C[1]) / 1.05, p[1] - HEAD_C[1])
    return ell((p[0] / (1 - .40 * t ** 2.7), HEAD_C[1] + y, (p[2] - .30 * HEAD_H[2] * t ** 2) / (1 - .26 * t ** 2)), HEAD_C, HEAD_H) * .85


def head_man(p):
    """Cabeza de hombre: el mismo cráneo, con mandíbula marcada, barbilla corta y redondeada, arco de las cejas y nariz."""
    t = np.clip((HEAD_C[1] - p[1]) / (1.07 * HEAD_H[1]), 0, 1.1)
    y = np.where(p[1] < HEAD_C[1], (p[1] - HEAD_C[1]) / 1.07, p[1] - HEAD_C[1])
    skull = ell((p[0] / (1 - .27 * t ** 3.2), HEAD_C[1] + y, (p[2] - .27 * HEAD_H[2] * t ** 2) / (1 - .20 * t ** 2)), HEAD_C, HEAD_H) * .85
    q = (np.sqrt(p[0] * p[0] + 1e-6), p[1], p[2])
    jaw = many([cone(q, (.196, .150, -.015), (.152, .066, .066), .048, .042), cone(q, (.152, .066, .066), (.020, .030, .176), .042, .042)], .03)
    d = smin(skull, jaw, .075)
    d = smin(d, path(q, [(.030, .338, .272, .016), (.110, .345, .262, .024), (.205, .325, .205, .014)], .02), .035)
    nose = path(p, [(0, .285, .268, .012), (0, .215, .302, .016), (0, .182, .306, .020)], .02)
    return smin(d, nose, .030)


def torso(p):
    """El torso visto desde la escala de los accesorios de la espalda."""
    return body([p[i] * BACK_S + BACK_AT[i] for i in range(3)]) / BACK_S


def grad(f, V, e=.003):
    g = np.stack([f((V[:, 0] + e * (i == 0), V[:, 1] + e * (i == 1), V[:, 2] + e * (i == 2)))
                  - f((V[:, 0] - e * (i == 0), V[:, 1] - e * (i == 1), V[:, 2] - e * (i == 2))) for i in range(3)], -1) / (2 * e)
    return g


def head_grad(V, f=None):
    g = grad(f or head, V)
    return g / np.linalg.norm(g, axis=1, keepdims=True)


BOX = [1.0, 1.2, .75]   # hasta dónde se busca la superficie


def bowl_grad(V):
    g = grad(bowl, V)
    return g / np.linalg.norm(g, axis=1, keepdims=True)


def surface(f, h):
    """Naive surface nets."""
    gs = [np.arange(-lim, lim, .05) for lim in BOX]
    X = np.meshgrid(*gs, indexing='ij')
    near = np.abs(f(X)) < .07
    ax = []
    for i in range(3):
        idx = np.where(near.any(axis=tuple(j for j in range(3) if j != i)))[0]
        ax.append(np.arange(gs[i][idx[0]] - .06, gs[i][idx[-1]] + .06 + h, h) + h * .37)
    D = f(np.meshgrid(*ax, indexing='ij'))
    S = D < 0
    shp = tuple(n - 1 for n in D.shape)
    acc, cnt = np.zeros((*shp, 3)), np.zeros(shp)
    corner = lambda A, o: A[o[0]:shp[0] + o[0], o[1]:shp[1] + o[1], o[2]:shp[2] + o[2]]
    for a in range(3):
        for u in (0, 1):
            for w in (0, 1):
                o = [0, 0, 0]
                o[(a + 1) % 3], o[(a + 2) % 3] = u, w
                o2 = list(o)
                o2[a] = 1
                d0, d1 = corner(D, o), corner(D, o2)
                m = (d0 < 0) != (d1 < 0)
                t = np.where(m, d0 / np.where(m, d0 - d1, 1), 0)
                for i in range(3):
                    acc[..., i] += m * (t if i == a else o[i])
                cnt += m
    act = cnt > 0
    ids = np.full(shp, -1)
    ids[act] = np.arange(act.sum())
    cell = np.argwhere(act)
    V = acc[act] / cnt[act][:, None] + cell
    V = np.stack([ax[i][0] + V[:, i] * h for i in range(3)], -1)
    F = []
    for a in range(3):
        u, w = (a + 1) % 3, (a + 2) % 3
        lo, hi = [slice(None)] * 3, [slice(None)] * 3
        lo[a], hi[a] = slice(0, -1), slice(1, None)
        s0, s1 = S[tuple(lo)], S[tuple(hi)]
        E = np.argwhere(s0 != s1)
        E = E[(E[:, u] > 0) & (E[:, w] > 0) & (E[:, u] < shp[u]) & (E[:, w] < shp[w])]
        q = []
        for du, dw in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
            c = E.copy()
            c[:, u] += du
            c[:, w] += dw
            q.append(ids[tuple(c.T)])
        q = np.stack(q, -1)
        flip = ~s0[tuple(E.T)]
        q[flip] = q[flip][:, ::-1]
        F.append(q)
    return V, np.concatenate(F)


def project(f, V, h, n):
    for _ in range(n):
        d = f(tuple(V.T))
        g = grad(f, V)
        s = d[:, None] * g / np.maximum((g * g).sum(1, keepdims=True), .2)
        l = np.linalg.norm(s, axis=1, keepdims=True)
        V = V - s * np.minimum(1, h * .5 / np.maximum(l, 1e-9))
    return V


def solid(f, mat, tris, h=.016, cull=None):
    """Malla un SDF. cull: SDF del cuerpo; se eliminan las caras ocultas en su interior."""
    V, F = surface(f, h)
    V = project(f, V, h, 2)
    if cull:
        F = F[(cull(tuple(V.T)) > -.012)[F].any(1)]
    T = np.concatenate([F[:, [0, 1, 2]], F[:, [0, 2, 3]]])
    me = bpy.data.meshes.new('tmp')
    me.from_pydata(V.tolist(), [], T.tolist())
    o = bpy.data.objects.new('tmp', me)
    bpy.context.collection.objects.link(o)
    if len(T) > tris:
        m = o.modifiers.new('d', 'DECIMATE')
        m.ratio = tris / len(T)
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    V = np.array([v.co[:] for v in ev.vertices])
    F = [tuple(q.vertices) for q in ev.polygons]
    used = np.zeros(len(V), bool)
    used[[i for q in F for i in q]] = True
    remap = np.cumsum(used) - 1
    V = V[used]
    F = [tuple(remap[i] for i in q) for q in F]
    bpy.data.objects.remove(o)
    V = project(f, V, h, 1)
    N = grad(f, V)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    return V, F, N, mat, None


def mirrored(part):
    V, F, N, mat, uv = part
    s = np.array([-1, 1, 1])
    return V * s, [q[::-1] for q in F], N * s, mat, uv


def shifted(part, d):
    return part[0] - np.array(d), *part[1:]


def scaled(part, s):
    return part[0] * s, *part[1:]


# ---- Personaje -----------------------------------------------------------------------------------------------
# Cada parte cuelga recta de su articulación (metros); las poses las pone el juego.
CHEST, WAIST, HIPS = ((0, .297, 0), (.138, .113, .097)), ((0, .156, 0), (.110, .108, .084)), ((0, .027, 0), (.138, .097, .106))
UPPER, FORE, THIGH, SHIN = .202, .181, .346, .421   # largos: hombro-codo, codo-muñeca, cadera-rodilla, rodilla-suelo
BELT = .113                                        # cintura de pantalones y faldas


def sym(p):
    return np.abs(p[0]), p[1], p[2]


def body(p):
    """Torso en metros, desde la cadera."""
    return many([ell(p, *CHEST), ell(p, *WAIST), ell(p, *HIPS), cone(sym(p), (.032, .391, -.005), (.127, .378, -.005), .041, .044)], .058)


def wrapped(part, y0, y1, zc=0.):
    """UV cilíndrica: u = .5 delante y costura detrás. Los triángulos que cruzan la costura se cortan por ella."""
    V, F, N, m, _ = part
    V, N, faces, cuts = list(V), list(N), [], {}

    def cut(a, b):
        k = (min(a, b), max(a, b))
        if k not in cuts:
            t = V[a][0] / (V[a][0] - V[b][0])
            cuts[k] = len(V)
            V.append(V[a] + (V[b] - V[a]) * t)
            N.append(N[a] + (N[b] - N[a]) * t)
        return cuts[k]
    for f in F:
        xs = [V[i][0] for i in f]
        if min(xs) < -1e-6 and max(xs) > 1e-6 and sum(V[i][2] for i in f) / 3 < zc:
            for s in (1, -1):
                q = []
                for a, b in zip(f, (*f[1:], f[0])):
                    if V[a][0] * s >= 0:
                        q.append(a)
                    if (V[a][0] > 0) != (V[b][0] > 0) and abs(V[a][0]) > 1e-9 and abs(V[b][0]) > 1e-9:
                        q.append(cut(a, b))
                faces += [(q[0], q[k], q[k + 1]) for k in range(1, len(q) - 1)]
        else:
            faces.append(tuple(f))
    V, N = np.array(V), np.array(N)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    uv = []
    for f in faces:
        side = 1 if V[list(f), 0].sum() >= 0 else -1
        uv += [(.5 + side * math.atan2(abs(V[i][0]), V[i][2] - zc) / (2 * math.pi), min(1, max(0, (V[i][1] - y0) / (y1 - y0)))) for i in f]
    return V, faces, N, m, uv


def with_uv(part, f):
    V, F, N, m, _ = part
    return V, F, N, m, f(V, F)


def sleeve_uv(V, F):
    """La manga usa la zona lateral del estampado, sin el dibujo del pecho."""
    return [(.77 + .055 * math.sin(math.atan2(V[i][0], V[i][2])), min(1, max(0, (V[i][1] + .30) / .34))) for f in F for i in f]


def arm(p, r=0.):
    return cone(p, (0, 0, 0), (0, -UPPER, 0), .043 + r, .036 + r)


def thigh(p, r=0.):
    return cone(p, (0, 0, 0), (0, -THIGH, 0), .071 + r, .052 + r)


def shin(p, r=0.):
    return smin(cone(p, (0, 0, 0), (0, -SHIN + .086, -.006), .052 + r, .037 + r), ell(p, (0, -.115, -.016), (.050 + r, .115, .050 + r)), .03)


def shoe(p):
    return smax(many([ell(p, (0, -SHIN + .052, .056), (.056, .052, .098)), ell(p, (0, -SHIN + .064, -.008), (.053, .066, .064))], .03), -SHIN - p[1], .006)


def hand(p, s):
    """Mano con el pulgar hacia dentro; s = 1 la izquierda."""
    q = (p[0] * s, p[1], p[2])
    ds = [ell(q, (0, -FORE - .042, .004), (.029, .044, .038))]
    for dz, ln in ((-.023, .046), (-.008, .056), (.008, .058), (.023, .048)):
        ds.append(path(q, [(.002, -FORE - .068, dz + .004, .0125), (.004, -FORE - .068 - ln * .6, dz * 1.05 + .007, .0118), (-.005, -FORE - .068 - ln, dz * 1.05 + .012, .009)], .005))
    ds.append(path(q, [(-.010, -FORE - .022, .028, .0165), (-.020, -FORE - .055, .046, .0135), (-.019, -FORE - .076, .050, .010)], .006))
    return smin(many(ds, .010), cone(q, (0, 0, 0), (0, -FORE, 0), .036, .028), .02)


# ---- Faldas: una versión de pie y otra que cae sobre las piernas al sentarse ---------------------------------
def skirt(p, y0, r1, n, amp, sharp, r0=.119, y1=BELT, out=0., lo=None, flat=.88, ruffle=0.):
    t = np.clip((y1 - p[1]) / (y1 - y0), 0, 1)
    a = np.arctan2(p[0], p[2])
    wave = np.abs(((a * n / (2 * math.pi)) % 1) * 2 - 1) * 2 - 1 if sharp else np.cos(a * n)
    want = r0 + (r1 - r0) * t ** .88 + amp * (.12 + .88 * t) * wave + out
    r = L(p[0], p[2] / (flat + .06 * t))
    d = smax(smax((r - want) * .75, (y0 if lo is None else lo) + ruffle * np.cos(a * n * 2) - p[1], .008), p[1] - y1, .008)
    return smax(d, -np.maximum((r - want + .030 - out) * .75, p[1] - y1 + .03), .008)


def lap(p, reach, w, n, amp, fall=0.):
    """Falda sentada: del talle cae sobre los muslos y, si es larga, por delante de las piernas."""
    t = np.clip(p[2] / reach, 0, 1)
    a = np.arctan2(p[0], p[1] + .03)
    q = sym(p)
    over = cone(q, (.055, .004, 0), (.072, .002, reach), .096, .094)
    side = box(p, (0, -.034, reach * .5), (w * .88 + .0 * t, .050, reach * .5 + .045), .048)
    d = smin(over, side, .06)
    if fall:
        d = smin(d, cone(q, (.050, -.02, reach - .02), (.078, -fall, reach + .03), .092, .112), .05)
        d = smax(d, -fall - p[1], .012)
    d = d - amp * np.cos(a * n) * t
    waist = smax(ell(p, (0, .05, -.002), (.146, .13, .116)), p[1] - BELT, .01)
    return smin(d, waist, .06)


SKIRTS = {
    'skirt_flared': (dict(y0=-.205, r1=.292, n=9, amp=.020, sharp=False), dict(reach=.29, w=.205, n=10, amp=.007)),
    'skirt_pleated': (dict(y0=-.225, r1=.268, n=18, amp=.009, sharp=True), dict(reach=.31, w=.195, n=18, amp=.004)),
    'skirt_long': (dict(y0=-.520, r1=.300, n=11, amp=.017, sharp=False), dict(reach=.37, w=.195, n=9, amp=.007, fall=.30)),
    'skirt_tutu': (dict(y0=-.120, r1=.325, n=16, amp=.016, sharp=False, ruffle=.012), dict(reach=.23, w=.255, n=16, amp=.011)),
}


def build_skirts(root):
    for name, (up, down) in SKIRTS.items():
        stand = [solid(lambda p: skirt(p, **up), 'Pants', 2300 if name == 'skirt_pleated' else 1700, .011)]
        sit = [solid(lambda p: lap(p, **down), 'Pants', 900, .013)]
        if name == 'skirt_pleated':
            y0 = up['y0']
            band = lambda p: smax(skirt(p, **up, out=.004), np.abs(p[1] - y0 - .052) - .016, .004)
            stand.append(solid(band, 'PantsDark', 1500, .009))
        if name == 'skirt_tutu':
            for i, (y, r) in enumerate(((-.075, .285), (-.030, .235))):
                stand.append(solid(lambda p: skirt(p, y0=y, r1=r, n=14 - 2 * i, amp=.016, sharp=False, ruffle=.012), 'PantsDark' if i == 0 else 'Pants', 1200, .012))
        belt = lambda p: smax(np.abs(body(p) - .012) - .010, np.abs(p[1] - BELT + .010) - .017, .006)
        stand.append(solid(belt, 'PantsDark', 420, .009))
        sit.append(solid(belt, 'PantsDark', 420, .009))
        node(name, root, mesh=build_mesh(name, stand))
        node(name + '_sit', root, mesh=build_mesh(name + '_sit', sit))


def build_beards(root):
    """Barbas, sobre la cabeza de hombre. La boca (y = .115) queda siempre libre."""
    q = lambda p: (np.abs(p[0]), p[1], p[2])
    shell = lambda p, th: smax(head_man(p) - th, -(head_man(p) + .02), .006)
    mouth = lambda p, rx=.074, ry=.040: (L(p[0] / rx, (p[1] - .108) / ry) - 1) * ry
    # Borde de arriba de la barba: baja de la patilla a la mejilla y sube al bigote
    turn = lambda p: np.degrees(np.arctan2(np.abs(p[0]), p[2] + .02))
    edge = lambda p, up=0.: (p[1] - np.interp(turn(p), [0, 13, 24, 42, 64, 80, 95], [.150, .152, .086 + up, .062 + up, .088, .150, .215])) * .85
    comb = lambda p, k: .0045 * np.sin(np.arctan2(p[0], p[2] - .02) * k + p[1] * 14)
    front = lambda p: -.012 - p[2]

    def mustache(p, long=.108, r=.0215):
        lobes = path(q(p), [(.008, .158, .312, r), (.050, .152, .300, r), (long * .86, .136, .272, r * .72), (long, .150, .256, .004)], .012)
        return smax(lobes, -(L(p[0], p[1] - .176) - .010), .008)

    def short(p):
        return smax(smax(smax(shell(p, .011) - comb(p, 60) * .5, edge(p), .008), -mouth(p), .010), front(p), .01)

    def goatee(p):
        chin = smax(smax(smax(shell(p, .016), .10 - p[2], .01), L(p[0] / .088, (p[1] - .040) / .105) * .088 - .088, .010), -mouth(p, .066, .036), .010)
        tip = path(p, [(0, .035, .262, .040), (0, -.040, .268, .034), (0, -.105, .262, .006)], .03)
        return smin(smin(chin, tip, .03), mustache(p, .080, .016), .008)

    def full(p):
        base = smax(smax(smax(shell(p, .026) - comb(p, 24), edge(p, .012), .012), -mouth(p, .070, .036), .010), front(p), .01)
        locks = many([strand(q(p), [(x, .075, z), (x * 1.02, -.030, z + .022), (x * .80, y, z + .010)], .052, full=.3) for x, z, y in ((.165, .105, -.130), (.095, .195, -.190), (.022, .228, -.225))], .012)
        d = smin(base, smax(locks, -mouth(p, .072, .050), .012), .02)
        return smin(d, mustache(p, .112, .024), .006)
    for name, f, tris, h in (('beard_mustache', mustache, 420, .0085), ('beard_goatee', goatee, 700, .010), ('beard_short', short, 1100, .010), ('beard_full', full, 1700, .0115)):
        node(name, root, (0, NECK_Y, 0), build_mesh(name, [scaled(shiny(solid(f, 'Hair', tris, h, lambda p: head_man(p) + .004)), HEAD_S)]))


def build_avatar():
    reset()
    root = node('Avatar')
    n = lambda name, parts, at=(0, 0, 0): node(name, root, at, build_mesh(name, parts))
    n('Torso', [wrapped(solid(lambda p: smax(body(p), .118 - p[1], .008), 'Shirt', 900, .013), .10, .42),
                solid(lambda p: cone(p, (0, .54, -.004), (0, .385, -.004), .038, .043), 'Skin', 160, .013)], (0, HIP_Y, 0))
    n('Hips', [solid(lambda p: smax(ell(p, HIPS[0], tuple(x * 1.07 for x in HIPS[1])), p[1] - BELT, .008), 'Pants', 420, .013),
               solid(lambda p: smax(np.abs(body(p) - .010) - .009, np.abs(p[1] - BELT + .010) - .017, .006), 'PantsDark', 420, .009)])
    # La cabeza se modela en su propia escala, la misma de pelos, sombreros y gafas
    ears = lambda p: ell(sym(p), (.308, .245, -.03), (.030, .055, .042))
    n('Head', [scaled(solid(lambda p: smin(head(p), ears(p), .015), 'Skin', 1500, .018), HEAD_S), scaled(face_patch(), HEAD_S)], (0, NECK_Y, 0))
    neck = lambda p: cone(p, (0, .12, -.010), (0, -.115, -.020), .078, .072)
    n('HeadMan', [scaled(solid(lambda p: smin(smin(head_man(p), ears(p), .015), neck(p), .03), 'Skin', 1900, .017), HEAD_S), scaled(face_patch(head_man, 26, .0065), HEAD_S)], (0, NECK_Y, 0))
    build_beards(root)
    for side, s in (('L', 1), ('R', -1)):
        n('Arm' + side, [with_uv(solid(lambda p: smax(arm(p, .009 + .007 * np.clip(-p[1] / .12, 0, 1)), -.122 - p[1], .010), 'Shirt', 420, .011), sleeve_uv),
                         solid(lambda p: smax(arm(p), p[1] + .095, .006), 'Skin', 260, .012)], (s * .1404, .369, -.004))
        n('Fore' + side, [solid(lambda p: hand(p, s), 'Skin', 900, .0085)], (0, -UPPER, 0))
        node('Leg' + side, root, (s * .0735, HIP_Y, 0))
        node('Shin' + side, root, (0, -THIGH, 0))
    # Piernas: las dos son iguales; una versión con pantalón y otra al aire, con mallas cortas debajo de las faldas
    sole = lambda p: smax(shoe(p) - .004, p[1] + SHIN - .016, .003)
    feet = [solid(shoe, 'Shoes', 620, .010), solid(sole, 'Sole', 260, .008)]
    n('ThighPants', [solid(lambda p: thigh(p, .010), 'Pants', 300, .013)])
    n('ShinPants', [solid(lambda p: smax(cone(p, (0, 0, 0), (0, -SHIN + .075, -.004), .0615, .054), -SHIN + .078 - p[1], .008), 'Pants', 320, .012), *feet])
    n('ThighBare', [solid(lambda p: smax(thigh(p), p[1] + .10, .006), 'Skin', 260, .012), solid(lambda p: smax(thigh(p, .007), -.135 - p[1], .008), 'PantsDark', 260, .012)])
    n('ThighShort', [solid(lambda p: smax(thigh(p), p[1] + .17, .006), 'Skin', 220, .012), solid(lambda p: smax(thigh(p, .016), -.215 - p[1], .008), 'Pants', 300, .012)])
    n('ShinBare', [solid(lambda p: smax(shin(p), -.20 - p[1], .004), 'Skin', 260, .012), solid(lambda p: smax(smax(shin(p, .006), p[1] + .150, .006), -SHIN + .05 - p[1], .006), 'White', 320, .011), *feet])
    build_skirts(root)
    export('avatar')


# ---- Pelo ----------------------------------------------------------------------------------------------------
def on(az, el, s):
    """Punto alrededor de la cabeza: giro (0 = frente, + = su izquierda), altura y separación."""
    a, e = math.radians(az), math.radians(el)
    return HEAD_H[0] * s * math.cos(e) * math.sin(a), HEAD_C[1] + HEAD_H[1] * s * math.sin(e), HEAD_H[2] * s * math.cos(e) * math.cos(a) - .025


def strand(p, pts, r0, k=.014, tip=.006, full=.45):
    """Mechón que sigue una curva y acaba en punta."""
    P = np.array(pts, float)
    n, out = len(P), []
    for i in range(n - 1):
        a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, n - 1)]
        for t in (0, .5):
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(P[-1])
    m = len(out) - 1
    rad = [tip + (r0 - tip) * (1 if i / m < full else 1 - ((i / m - full) / (1 - full)) ** 1.5) for i in range(m + 1)]
    return path(p, [(*q, r) for q, r in zip(out, rad)], k)


def lock(p, pts, r, thin=2.):
    """Mechón plano a los dos lados de la cara."""
    x0 = pts[1][0]
    return strand((x0 + (np.abs(p[0]) - x0) * thin, p[1], p[2]), [(x0 + (x - x0) * thin, y, z) for x, y, z in pts], r) / thin


def crown(p, low=.14):
    """Casco de pelo, abierto en la cara."""
    a = np.arctan2(p[0], -p[2])
    d = ell(p, (0, .318, -.015), (.347, .342, .328)) - .008 * np.cos(a * 13) * np.clip((.62 - p[1]) * 3, 0, 1)
    d = smax(d, -ell(p, (0, .18, .30), (.284, .318, .272)), .04)
    return smax(d, low - p[1], .05)


FRINGE = {  # raíz del flequillo, y mechones: giro, altura de la punta y grosor
    'straight': (0, ((-56, -14, .078), (-37, 5, .075), (-18, 10, .072), (1, 12, .072), (20, 10, .072), (39, 4, .075), (58, -16, .078))),
    'swept': (28, ((-58, -22, .085), (-36, 2, .088), (-13, 9, .086), (10, 15, .080), (33, 6, .082), (58, -18, .085))),
    'parted': (0, ((-60, -20, .086), (-40, 0, .085), (-22, 15, .075), (22, 15, .075), (40, 0, .085), (60, -20, .086))),
}


def fringe(p, kind):
    root, locks = FRINGE[kind]
    ds = []
    for a, tip, r in locks:
        turn = (7 if a < 0 else -5) if kind != 'parted' else (-6 if a < 0 else 6)
        ds.append(strand(p, [on(root + a * .15, 78, .98), on(root * .5 + a * .62, 54, 1.055), on(a, 30, 1.06), on(a + turn, tip, 1.09)], r))
    return many(ds, .014)


def sidelocks(p, y, flick=0., r=.072):
    m = (y + .28) / 2
    return lock(p, [(.255, .50, .0), (.322, .30, .075), (.326, m, .11), (.300 + flick, y, .125)], r)


def nape(p, end=-46, out=1.10, r=.095):
    ds = []
    for i in range(7):
        az, w = 104 + 152 * i / 6, (i % 2) * 2 - 1
        ds.append(strand(p, [on(az, 40, .98), on(az, 5, 1.02), on(az, -24, 1.04), on(az + w * 6, end + 5 * (i % 2), out)], r))
    return many(ds, .014)


def tuft(p):
    return strand(p, [on(20, 80, 1.), on(10, 84, 1.20), on(70, 74, 1.36)], .03, full=.2)


def mane(p, y, n=9, depth=.14, amp=.018, rx=(1.10, 1.15, 1.10, 1.00), rz=(1.10, 1.00, .80), wave=0., spread=.50):
    """Melena: lámina curva por detrás, con mechones anchos que acaban en punta."""
    top = HEAD_C[1]
    t = np.clip((top - p[1]) / (top - y), 0, 1)
    X, Z = .315 * np.interp(t, [0, .3, .7, 1], rx), .295 * np.interp(t, [0, .35, 1], rz)
    z = p[2] + .02
    a = np.arctan2(p[0] / X, -z / Z)
    ripple = wave * np.sin(t * 15 + np.abs(a) * 1.5) * np.clip(t * 3 - .5, 0, 1)
    u = (a * n / math.pi + .5) % 1 * 2 - 1
    s = np.minimum(X, Z)
    bulge = amp * np.sqrt(np.maximum(1 - u * u, 0)) * np.clip(.25 + t * 1.3, 0, 1) + ripple
    out = (L(p[0] / X, z / Z) - 1) * s - bulge
    d = np.maximum(out, -(out + .042))
    hem = y + depth * np.abs(u) ** 1.4 + .13 * (top - y) * (1 - np.cos(a))
    d = smax(d, (hem - p[1]) * .6, .014)
    d = smax(d, (np.abs(a) - (1.62 - spread * t)) * s, .016)
    return smax(d, p[1] - .40, .04) * .8


def tail(p, pts, r, n=5, wave=0.):
    """Coleta: un cuerpo grueso con surcos y varias puntas."""
    P = [np.array(q, float) for q in pts]
    ds = [strand(p, P, r, .03, .010, .55)]
    for i in range(n):
        a = 2 * math.pi * i / n
        d = np.array([math.cos(a), 0, math.sin(a)]) * r * .55
        k = [q + d * w for q, w in zip(P, [.3] + [1.] * (len(P) - 2) + [1.5])]
        k[-1] = k[-1] + np.array([0, .10 * (i % 2) + .03, 0])
        ds.append(strand(p, k, r * .62, .02, .008, .5))
    return many(ds, .018)


def tie(p, c, r, up=(0, 1, 0)):
    l = rot_inv([p[i] - c[i] for i in range(3)], frame(up, (0, .3, 1) if abs(up[2]) < .9 else (0, 1, 0)))
    return L(L(l[0], l[2]) - r, l[1]) - .024


def plait(p, pts, r0, r1):
    """Trenza: nudos alternos a lo largo de una línea."""
    P, ds = np.array(pts, float), []
    n = len(P)
    for i in range(n - 1):
        r = r0 + (r1 - r0) * i / (n - 1)
        for s in (-1, 1):
            c = P[i] + (P[i + 1] - P[i]) * (.25 if s > 0 else .75)
            ds.append(ell(p, (c[0] + s * r * .36, c[1], c[2]), (r * .80, r * .60, r * .82), frame((-s * .75, 1, 0))))
    return many(ds, .008)


def curls(seed, n, keep, size=.070):
    rng, pts = np.random.default_rng(seed), []
    for i in range(n):
        y = 1 - 2 * (i + .5) / n
        a = i * 2.399963
        d = np.array([math.cos(a) * math.sqrt(1 - y * y), y, math.sin(a) * math.sqrt(1 - y * y)])
        c = np.array(HEAD_C) + d * (np.array(HEAD_H) + .035)
        if keep(c):
            pts.append((c, size + .016 * rng.random()))
    return pts


CURLS = curls(4, 170, lambda c: c[1] > .06 and not (c[2] > .05 and c[1] < .47 and abs(c[0]) < .27) and not (c[2] > .13 and c[1] < .42))


def curly(p, extra=()):
    d = crown(p, .10)
    for c, r in [*CURLS, *extra]:
        d = smin(d, ball(p, c, r), .012)
    return d


def spikes(p):
    ds = [cone(p, on(az, el, .78), on(az + 10, min(el + 8, 88), ln), r, .010) for az, el, r, ln in (
        (0, 84, .100, 1.44), (150, 60, .105, 1.54), (-140, 58, .105, 1.52), (78, 58, .092, 1.42), (-82, 56, .092, 1.44), (180, 26, .100, 1.46), (122, 20, .092, 1.42), (-122, 18, .092, 1.42))]
    return many(ds, .02)


def pony_y(m):
    return .47 if m == 'free' else .25


BACK_BRAID = [(0, .10 - .085 * i, -.345 + .010 * min(i, 6), 0)[:3] for i in range(9)]
SIDE_BRAID = [(.330 - .008 * i, .06 - .080 * i, .10 + .012 * i) for i in range(6)]

# Cada peinado: la parte fija (según lo que haya encima), los adornos y la melena que se mueve sola.
HAIR = {
    'hair_short': dict(top=lambda p, m: many([crown(p, .16), fringe(p, 'swept'), sidelocks(p, .10, r=.050), nape(p)] + ([tuft(p)] if m == 'free' else []), .014)),
    'hair_bob': dict(top=lambda p, m: many([crown(p), fringe(p, 'straight'), sidelocks(p, -.09, -.03), mane(p, -.16, 9, .06, .014, (1.10, 1.18, 1.18, 1.02), (1.10, 1.04, .92), spread=.05)], .014)),
    'hair_long': dict(top=lambda p, m: many([crown(p), fringe(p, 'swept'), sidelocks(p, -.22)], .014), mane=lambda p: mane(p, -.34)),
    'hair_waist': dict(top=lambda p, m: many([crown(p), fringe(p, 'straight'), sidelocks(p, -.36)], .014), mane=lambda p: mane(p, -.66, 9, .12, .015)),
    'hair_wavy': dict(top=lambda p, m: many([crown(p), fringe(p, 'parted'), sidelocks(p, -.30, .05)], .014),
                      mane=lambda p: mane(p, -.58, 7, .18, .024, (1.10, 1.22, 1.26, 1.20), (1.10, 1.08, .95), .014)),
    'hair_ponytail': dict(top=lambda p, m: many([crown(p, .10), fringe(p, 'swept'), sidelocks(p, .02, r=.050)], .014), pivot=lambda m: (0, pony_y(m), -.33),
                          mane=lambda p: tail(p, [(0, .47, -.30), (0, .50, -.42), (0, .36, -.50), (0, .10, -.47), (0, -.10, -.42)], .085),
                          tie=lambda p, m: tie(p, (0, pony_y(m) + .010, -.350), .062, (0, .25, -1))),
    'hair_highpony': dict(top=lambda p, m: many([crown(p, .10), fringe(p, 'straight'), sidelocks(p, -.14)], .014), pivot=lambda m: (0, .64 if m == 'free' else .25, -.20 if m == 'free' else -.33),
                          mane=lambda p: tail(p, [(0, .64, -.17), (0, .77, -.30), (0, .66, -.46), (0, .30, -.50), (0, -.08, -.46), (0, -.42, -.40)], .098, 6),
                          tie=lambda p, m: tie(p, (0, .665, -.195), .070, (0, .9, -.75)) if m == 'free' else tie(p, (0, .26, -.350), .062, (0, .25, -1))),
    'hair_twintails': dict(top=lambda p, m: many([crown(p, .10), fringe(p, 'straight'), sidelocks(p, -.10)], .014), pivot=lambda m: (0, .42 if m == 'free' else .20, -.10),
                           mane=lambda p: tail((np.abs(p[0]), p[1], p[2]), [(.27, .42, -.10), (.40, .46, -.13), (.47, .30, -.15), (.48, -.04, -.14), (.43, -.40, -.10)], .088),
                           tie=lambda p, m: tie((np.abs(p[0]), p[1], p[2]), (.335, .435 if m == 'free' else .215, -.115), .060, (1, .25, -.2))),
    'hair_buns': dict(top=lambda p, m: many([crown(p, .10), fringe(p, 'parted'), sidelocks(p, .02, r=.050), bun(p, m)], .012), tie=lambda p, m: bun_tie(p, m)),
    'hair_curly': dict(top=lambda p, m: curly(p)),
    'hair_spiky': dict(top=lambda p, m: many([crown(p, .16), fringe(p, 'swept'), sidelocks(p, .12, .03, r=.050), nape(p, -44, 1.22), spikes(p)], .014)),
    'hair_braids': dict(top=lambda p, m: many([crown(p, .10), fringe(p, 'parted'), nape(p, -30, 1.0), plait((np.abs(p[0]), p[1], p[2]), SIDE_BRAID, .066, .046),
                                              strand((np.abs(p[0]), p[1], p[2]), [(.31, .30, .04), (.335, .16, .08), (.325, .04, .10)], .05, full=.9),
                                              cone((np.abs(p[0]), p[1], p[2]), (.288, -.37, .162), (.280, -.45, .165), .044, .012)], .010),
                        tie=lambda p, m: tie((np.abs(p[0]), p[1], p[2]), (.290, -.345, .160), .034)),
    'hair_braid': dict(top=lambda p, m: many([crown(p, .06), fringe(p, 'parted'), sidelocks(p, -.12), nape(p, -34, 1.0)], .014), pivot=lambda m: (0, .12, -.30),
                       mane=lambda p: many([plait(p, BACK_BRAID, .098, .066), cone(p, (0, -.60, -.285), (0, -.72, -.275), .056, .012)], .010), mane_tie=lambda p: tie(p, (0, -.585, -.285), .046)),
}


def bun_c(m):
    return (.225, .650, -.03, .118) if m == 'free' else (.27, .11, -.23, .105)


def bun(p, m):
    q, (x, y, z, r) = (np.abs(p[0]), p[1], p[2]), bun_c(m)
    rad = L(q[0] - x, q[1] - y, q[2] - z)
    return rad - r - .007 * np.cos(np.arctan2(q[1] - y, q[0] - x) * 3 + (q[2] - z) * 38)


def bun_tie(p, m):
    q, (x, y, z, r) = (np.abs(p[0]), p[1], p[2]), bun_c(m)
    d = np.array([x, y - HEAD_C[1], z])
    d /= np.linalg.norm(d)
    return tie(q, tuple(np.array([x, y, z]) - d * r * .72), r * .72, tuple(d))


HAIRLINE = ([0, 30, 52, 68, 78, 86, 96, 112, 140, 180], [.475, .465, .430, .360, .215, .205, .310, .205, .105, .070])


def shaved(p, th, k):
    """Pelo corto pegado a la cabeza, con su línea: frente, patilla, hueco de la oreja y nuca."""
    a = np.arctan2(p[0], p[2])
    line = np.interp(np.degrees(np.abs(a)), *HAIRLINE)
    return smax(np.minimum(bowl(p), head(p)) - th - .0022 * np.cos(a * k), (line - p[1]) * .7, .012)


def crop(p):
    """Corte de barbería: lados rapados y arriba mechones cortos y revueltos, peinados hacia delante."""
    ds = [shaved(p, .013, 60)]
    for el, n, half, l in ((88, 4, 180, 30), (72, 10, 175, 30), (56, 13, 140, 24), (44, 9, 62, 12)):
        for i in range(n):
            az = -half + 2 * half * (i + .5) / n
            j = (i * 7 + int(el)) % 5 - 2
            ds.append(strand(p, [on(az * .92, el + 8, .97), on(az + 2 * j, el - l * .30, 1.075 + .012 * (i % 2)), on(az + 10 + 5 * j, el - l, 1.115 + .03 * (i % 3))], .056, full=.25))
    return many(ds, .006)


def quiff(p):
    """Tupé: el pelo sube desde la frente y cae hacia atrás y a un lado; los lados, cortos."""
    ds = [shaved(p, .022, 44)]
    for i, (az, h) in enumerate(((-58, 1.06), (-42, 1.12), (-27, 1.15), (-12, 1.20), (3, 1.21), (18, 1.22), (33, 1.16), (47, 1.10), (60, 1.05))):
        w = .018 * (i % 2)
        ds.append(strand(p, [on(az, 38, .98), on(az + 2, 52, h + w), on(az + 12, 74, h - .03 + w), on(az + 22, 104, 1.07 + w), on(az + 26, 138, 1.055 + w * 1.5), on(az + 28, 158, 1.07)], .055, full=.62))
    return many(ds, .006)


HAIR['hair_crop'] = dict(top=lambda p, m: crop(p))
HAIR['hair_quiff'] = dict(top=lambda p, m: quiff(p))


def hat_limit(d, p, m):
    """Versiones del pelo para llevar algo encima: 'band' (diademas), 'cover' (gorros), 'helmet'."""
    if m == 'free':
        return d
    if m == 'helmet':
        return smax(smax(d, bowl(p) - .06, .02), -.005 - p[1], .02)
    th, y = (.050, .47) if m == 'band' else (.024, .425)
    return smax(d, smin(head(p) - th, p[1] - y, .05), .02)


def shiny(part):
    """El brillo del pelo está dibujado: u = giro, v = altura en la cabeza."""
    return wrapped(part, .05, .70, -.02)


def build_hair():
    reset()
    whole = lambda p: np.minimum(head(p), ball(p, (0, .30, 0), .22))
    for name, h in HAIR.items():
        top = node(name)
        for m in ('free', 'band', 'cover', 'helmet'):
            parts = [shiny(solid(lambda p: hat_limit(h['top'](p, m), p, m), 'Hair', 3000 if name in ('hair_curly', 'hair_braids', 'hair_crop', 'hair_quiff') else 2300, .017, whole))]
            if 'tie' in h and m != 'helmet':
                parts.append(solid(lambda p: h['tie'](p, m), 'White', 260, .013, whole))
            node(f'{name}_{m}', top, mesh=build_mesh(f'{name}_{m}', [scaled(q, HEAD_S) for q in parts]))
        if 'mane' not in h:
            continue
        piv = h['pivot']('free') if 'pivot' in h else (0, .32, -.18)
        parts = [shiny(solid(h['mane'], 'Hair', 2300, .018))]
        if 'mane_tie' in h:
            parts.append(solid(h['mane_tie'], 'White', 200, .013))
        node(f'{name}_mane', top, [x * HEAD_S for x in piv], build_mesh(f'{name}_mane', [scaled(shifted(q, piv), HEAD_S) for q in parts]))
        # Con sombrero, la coleta nace más abajo
        low = h['pivot']('cover') if 'pivot' in h else piv
        if low != piv:
            node(f'{name}_low', top, [x * HEAD_S for x in low])
    export('hair')


# ---- Sombreros -----------------------------------------------------------------------------------------------
YB = .415   # borde inferior de los sombreros que cubren la coronilla


def dome(p, th, y=YB, lift=0.):
    q = (p[0], np.where(p[1] > .45, .45 + (p[1] - .45) / (1 + lift), p[1]), p[2])
    return smax(bowl(q) - th, y - p[1], .02)


def band_y(p, y0, y1, th, k=.015):
    return smax(smax(head(p) - th, y0 - p[1], k), p[1] - y1, k)


def headband(p, th=.068, w=.028, z=.0):
    return smax(smax(head(p) - th, np.abs(p[2] - z) - w, .015), .20 - p[1], .02)


def hat_cap():
    def seams(p):
        a = np.arctan2(p[0], p[2])
        return .004 * np.exp(-(np.sin(a * 3) / .10) ** 2) * np.clip(L(p[0], p[2]) * 8 - .3, 0, 1)
    star = star_pts((0, .535), .066, .030)

    def brim(p):
        y = p[1] - (.455 - .55 * p[0] ** 2 - .10 * np.clip(p[2] - .28, 0, 1))
        d2 = (L(p[0] / .285, np.maximum(p[2] - .22, 0) / .37) - 1) * .285
        return smax(smax(d2, np.abs(y) - .015, .018), .15 - p[2], .01)
    return [solid(lambda p: dome(p, .062, lift=.12) + seams(p), 'Tint', 1300, .016, head),
            solid(brim, 'TintDark', 600, .012, head),
            solid(lambda p: ell(p, (0, .70, 0), (.045, .03, .045)), 'TintDark', 160, .009),
            solid(lambda p: smax(extr(poly2(p[0], p[1], star), p[2] - .33, .06, .006), np.abs(head(p) - .066) - .014, .006), 'White', 400, .007)]


def hat_beanie():
    def cuff(p):
        a = np.arctan2(p[0] / .32, p[2] / .285)
        return band_y(p, YB - .015, .525, .088 + .007 * np.cos(a * 34), .035)

    def knit(p):
        a = np.arctan2(p[0], p[2])
        return dome(p, .062 + .006 * np.cos(a * 16) * np.clip(L(p[0], p[2]) * 6 - .3, 0, 1), .47, .30)
    rng = np.random.default_rng(2)
    tuft = rng.normal(size=(34, 3))
    tuft = tuft / np.linalg.norm(tuft, axis=1, keepdims=True) * .075 + np.array([0, .80, 0])
    return [solid(cuff, 'TintDark', 1100, .014, head), solid(knit, 'Tint', 1100, .016, head),
            solid(lambda p: many([ball(p, (0, .80, 0), .08), *[ball(p, c, .036) for c in tuft]], .008), 'White', 700, .013)]


def hat_crown():
    N = 6

    def ring(p):
        a = np.arctan2(p[0], p[2])
        r = L(p[0], p[2])
        saw = np.abs(((a / (2 * math.pi) * N) % 1) - .5) * 2        # 1 en las puntas (frente incluido)
        top = .665 + .155 * saw ** 1.15
        R = .245 + .10 * (p[1] - .58)
        return smax(smax(smax(np.abs(r - R) - .018, (p[1] - top) * .75, .012), .585 - p[1], .012), -1 + 0 * r)

    def pos(i, y, R, off=0):
        a = 2 * math.pi * (i + off) / N
        return (math.sin(a) * R, y, math.cos(a) * R)
    rim = lambda p: L(L(p[0], p[2]) - .247, p[1] - .592) - .024
    beads = lambda p: many([ball(p, pos(i, .825, .27), .030) for i in range(N)], .001)
    gems = lambda p: many([ell(p, pos(i, .672, .268), (.034, .040, .034)) for i in range(N)], .001)
    return [solid(ring, 'Gold', 1100, .010), solid(rim, 'Gold', 450, .012), solid(beads, 'Gold', 480, .011), solid(gems, 'Tint', 480, .011),
            solid(lambda p: smax(ell(p, (0, .60, 0), (.235, .10, .235)), .55 - p[1]), 'TintDark', 250, .02)]


def ear(p, base, tip, w, d, curve=1.6):
    """Oreja: sección elíptica que se estrecha hacia la punta. Devuelve (exterior, interior)."""
    base, tip = np.array(base, float), np.array(tip, float)
    H = np.linalg.norm(tip - base)
    l = rot_inv([p[i] - base[i] for i in range(3)], frame(tip - base))
    t = np.clip(l[1] / H, 0, 1)
    prof = np.maximum(1 - t ** curve, 0) ** .75
    e = lambda x, z, ww, dd: L(x / ww, z / dd)
    out = smax((e(l[0], l[2], w, d) - prof - .02) * d * .8, np.abs(l[1] - H * .5) - H * .52, .02)
    t2 = np.clip((l[1] - H * .08) / (H * .78), 0, 1)
    inn = smax((e(l[0], l[2] - d * .55, w * .62, d * .62) - np.maximum(1 - t2 ** curve, 0) ** .75) * d * .5, np.abs(l[1] - H * .47) - H * .40, .012)
    return out, inn


def hat_cat():
    q = lambda p: (np.abs(p[0]), p[1], p[2])
    E = ((.200, .555, .0), (.285, .835, .01), .115, .05, 1.35)
    return [solid(headband, 'TintDark', 700, .013, head), solid(lambda p: ear(q(p), *E)[0], 'Tint', 1100, .012, head),
            solid(lambda p: ear(q(p), *E)[1], 'Pink', 500, .010, head)]


def hat_bunny():
    A = ((-.135, .605, 0), (-.215, 1.12, -.02), .088, .045, 3.)
    B1 = ((.135, .605, 0), (.20, .93, 0), .088, .045, 6.)

    def folded(p, i):
        up = ear(p, *B1)[i]
        l = rot_inv([p[0] - .205, p[1] - .895, p[2] - .012], frame((.80, -.60, .25), (.25, .15, 1)))
        t = np.clip(l[1] / .23, 0, 1)
        prof = np.maximum(1 - t ** 3, 0) ** .75
        if i == 0:
            return smin(up, smax((L(l[0] / .088, l[2] / .042) - prof) * .034, np.abs(l[1] - .10) - .135, .02), .05)
        return smax(up, p[1] - .84, .01)
    return [solid(headband, 'TintDark', 650, .013, head),
            solid(lambda p: ear(p, *A)[0], 'Tint', 700, .013, head), solid(lambda p: folded(p, 0), 'Tint', 850, .013, head),
            solid(lambda p: ear(p, *A)[1], 'Pink', 350, .010, head), solid(lambda p: folded(p, 1), 'Pink', 250, .010, head)]


def hat_wizard():
    def brim(p):
        r = L(p[0], p[2] * 1.06)
        a = np.arctan2(p[0], p[2])
        y = p[1] - (.44 + .10 * np.clip(r - .33, 0, 1) * np.cos(2 * a) * 1.2 + .015 * np.sin(3 * a) * np.clip(r * 3 - 1, 0, 1))
        return smax(r - .53, np.abs(y) - .017, .022)
    C = [(0, .50, 0, .30), (.005, .66, -.01, .235), (.02, .82, -.03, .165), (.055, .97, -.055, .105), (.12, 1.08, -.07, .062), (.195, 1.115, -.07, .022)]

    def body(p):
        d = smin(path(p, C, .05), head(p) - .056, .07)
        return smax(d + .005 * np.cos(p[1] * 42 + p[0] * 14) * np.clip(p[1] * 3 - 1.7, 0, 1), .43 - p[1], .02)

    def ribbon(p):
        return smax(np.maximum(body(p) - .012, .468 - p[1]), p[1] - .545, .012)

    def on(p, x, y, s, a0=1.57, front=1):
        return smax(extr(poly2(p[0] * front, p[1], star_pts((x, y), s, s * .46, 5, a0)), p[2] - front * .2, .2, .004), np.abs(body(p) - .003) - .013, .005)
    stars = lambda p: many([on(p, -.09, .655, .055), on(p, .105, .75, .042, 1.9), on(p, -.02, .85, .036, 1.3), on(p, .06, .68, .06, 1.8, -1)], .001)
    buckle = lambda p: smax(np.abs(box(p, (0, .507, .37), (.062, .052, .2), .012)) - .012, np.abs(body(p) - .016) - .014, .006)
    return [solid(body, 'Tint', 1050, .018, head), solid(brim, 'Tint', 700, .016, head), solid(ribbon, 'TintDark', 420, .013, body),
            solid(stars, 'Gold', 520, .008), solid(buckle, 'Gold', 260, .008)]


def hat_headphones():
    q = lambda p: (np.abs(p[0]), p[1], p[2])
    band = lambda p: smax(smax(np.abs(head(p) - .080) - .018, np.abs(p[2]) - .042, .02), .34 - p[1], .02)
    pad = lambda p: smax(smax(head(p) - .080, np.abs(p[2]) - .056, .02), .575 - p[1], .02)
    cup = lambda p: cyl(q(p), (.405, .265, 0), .125, .040, 0, .028)
    cush = lambda p: cyl(q(p), (.355, .265, 0), .118, .045, 0, .035)
    ring = lambda p: L(L(p[1] - .265, p[2]) - .070, np.abs(p[0]) - .443) - .013
    mic = lambda p: smin(path(p, [(.41, .19, .08, .013), (.40, .10, .20, .013), (.33, .07, .30, .013), (.24, .075, .335, .013)], .01), ell(p, (.215, .078, .34), (.042, .028, .028)), .01)
    return [solid(band, 'Tint', 700, .012, head), solid(pad, 'Dark', 250, .012, head), solid(cup, 'Tint', 700, .012), solid(cush, 'Dark', 450, .013, head),
            solid(ring, 'White', 420, .010), solid(mic, 'Dark', 400, .010)]


def hat_helmet():
    win = lambda p, g=0.: box(p, (0, .305, .42), (.275 + g, .215 + g, .34), .13)
    shell = lambda p: smax(smax(smax(bowl(p) - .150, .112 - bowl(p), .012), -win(p), .02), -.035 - p[1], .02)
    rim = lambda p: smax(np.abs(win(p, .008)) - .022, np.abs(bowl(p) - .146) - .024, .022)
    collar = lambda p: smax(np.abs(L(p[0] / 1.05, p[2]) - .285) - .042, np.abs(p[1] + .035) - .040, .025)
    pods = lambda p: cyl((np.abs(p[0]), p[1], p[2]), (.480, .29, -.03), .105, .045, 0, .03)
    dots = lambda p: cyl((np.abs(p[0]), p[1], p[2]), (.525, .29, -.03), .055, .022, 0, .015)
    ant = lambda p: many([cone(p, (.485, .36, -.03), (.50, .74, -.05), .014, .011), cone(p, (.485, .36, -.03), (.487, .42, -.034), .03, .02)], .01)
    bulb = lambda p: ball(p, (.50, .76, -.05), .036)
    stripe = lambda p: smax(smax(bowl(p) - .163, .128 - bowl(p), .004), smax(np.abs(p[0]) - .055, .56 - p[1], .01), .008)
    # Gruesa para que la malla salga lisa: solo se conserva la cara de fuera
    visor = lambda p: smax(np.abs(bowl(p) - .110) - .022, win(p, .004), .004)
    v = solid(visor, 'Glass', 1000, .010)
    keep = [i for i, f in enumerate(v[1]) if v[2][list(f)].mean(0) @ (bowl_grad(v[0][list(f)]).mean(0)) > .5]   # solo la cara exterior
    v = (v[0], [v[1][i] for i in keep], *v[2:])
    return [solid(shell, 'Tint', 1300, .016), solid(rim, 'Grey', 550, .013), solid(collar, 'Grey', 420, .016), solid(pods, 'Grey', 300, .016),
            solid(dots, 'Red', 180, .012), solid(ant, 'Grey', 120, .010), solid(bulb, 'Red', 100, .013), solid(stripe, 'Red', 180, .010), v]


def hat_pirate():
    top = lambda x: .60 + .27 * np.exp(-(x / .21) ** 2) - .05 * np.clip(np.abs(x) - .25, 0, 1)
    zf = lambda x: .385 - .95 * x * x

    def flap(p, off=0., th=.022):
        z = np.abs(p[2]) - zf(p[0]) - .10 * np.clip(p[1] - .45, 0, 1)
        d = smax(np.abs(z) * .75 - th, (p[1] - top(p[0]) - off) * .75, .015)
        d = smax(d, YB - p[1], .015)
        return smax(d, np.abs(p[0]) - .585, .02)
    floor = lambda p: smax(smax((np.abs(p[2]) - zf(p[0])) * .75, np.abs(p[1] - .435) - .02, .01), np.abs(p[0]) - .585, .02)
    body = lambda p: many([flap(p), dome(p, .058, lift=.25), floor(p)], .015)

    def trim(p):
        z = np.abs(p[2]) - zf(p[0]) - .10 * np.clip(p[1] - .45, 0, 1)
        return smax(L((p[1] - top(p[0])) * .75, z * .75) - .024, np.abs(p[0]) - .58, .02)
    Z = lambda p: p[2] - (zf(p[0]) + .10 * np.clip(p[1] - .45, 0, 1))
    skull2 = lambda p: smin(L(p[0], p[1] - .675) - .072, extr(np.abs(p[0]) - .038, p[1] - .605, .030, .012), .012)
    bones = lambda p: np.minimum(cone((p[0], p[1], 0 * p[0]), (-.125, .54, 0), (.125, .625, 0), .015, .015), cone((p[0], p[1], 0 * p[0]), (.125, .54, 0), (-.125, .625, 0), .015, .015))
    ends = lambda p: L(np.abs(p[0]) - .128, np.minimum(np.abs(p[1] - .54), np.abs(p[1] - .625))) - .023
    skull = lambda p: extr(np.minimum(np.minimum(skull2(p), bones(p)), ends(p)), Z(p) - .025, .018, .010)
    eyes = lambda p: many([ell(p, (s * .028, .672, .435), (.019, .022, .035)) for s in (-1, 1)] + [ell(p, (0, .635, .435), (.009, .010, .03))], .001)
    return [solid(body, 'Tint', 1500, .016, head), solid(trim, 'Gold', 650, .013), solid(skull, 'White', 620, .009, body), solid(eyes, 'Dark', 180, .007)]


def hat_flowers():
    y0 = .475

    def around(a):
        d = np.array([math.sin(a), 0, math.cos(a)])
        y = y0 + .02 * math.cos(a)
        t = 0.
        for _ in range(40):
            q = d * t
            t += max(.0005, (.050 - float(head((np.array(q[0]), np.array(y), np.array(q[2]))))) * .8)
        return np.array([d[0] * t, y, d[2] * t]), d
    vine = lambda p: L(head(p) - .054, p[1] - y0 - .02 * p[2] / .3 - .008 * np.sin(np.arctan2(p[0], p[2]) * 12)) - .02
    petals = {'Tint': [], 'White': []}
    centers, leaves = [], []
    for i in range(10):
        a = 2 * math.pi * i / 10
        c, d = around(a)
        big = 1.12 if i % 2 == 0 else .86
        fr = frame((0, 1, 0), d) if abs(d[1]) < .9 else None
        fr = frame(np.array([0, 1, 0]) + 0 * d, d)
        # inclina la flor un poco hacia arriba
        n = d + np.array([0, .35, 0])
        n /= np.linalg.norm(n)
        fr = frame(np.cross(n, np.cross([0, 1, 0], n)), n)
        for k in range(5):
            b = 2 * math.pi * k / 5
            v = fr @ np.array([math.sin(b), math.cos(b), .18])
            petals['Tint' if i % 2 == 0 else 'White'].append((c + n * .022 + v * .045 * big, frame(v, n), np.array([.036, .042, .016]) * big))
        centers.append((c + n * .036, .026 * big))
        c2, d2 = around(a + math.pi / 10)
        leaves.append((c2 + np.array([0, .035, 0]), frame((.4 * d2[2], 1, -.4 * d2[0]), d2), (.026, .055, .012)))
        leaves.append((c2 - np.array([0, .032, 0]), frame((.5 * d2[2], -1, -.5 * d2[0]), d2), (.022, .045, .012)))
    ells = lambda L_: (lambda p: many([ell(p, c, h, f) for c, f, h in L_], .001))
    return [solid(vine, 'Leaf', 420, .014, head), solid(ells(leaves), 'Leaf', 600, .012, head),
            solid(ells(petals['Tint']), 'Tint', 1000, .010, head), solid(ells(petals['White']), 'White', 800, .009, head),
            solid(lambda p: many([ball(p, c, r) for c, r in centers], .001), 'Gold', 420, .011)]


def hat_unicorn():
    a, b = np.array([0, .60, .17]), np.array([0, .99, .30])
    H = np.linalg.norm(b - a)
    fr = frame(b - a)

    def horn(p):
        l = rot_inv([p[i] - a[i] for i in range(3)], fr)
        t = np.clip(l[1] / H, 0, 1)
        r = L(l[0], l[2])
        tw = np.arctan2(l[0], l[2])
        R = .068 * (1 - t) + .008 + .007 * np.cos(tw - l[1] * 70) * (1 - t * .8)
        return smax((r - R) * .75, np.abs(l[1] - H / 2) - H / 2, .015)
    q = lambda p: (np.abs(p[0]), p[1], p[2])
    E = ((.195, .57, 0), (.265, .81, .01), .072, .045, 1.8)
    base = lambda p: ell(p, (0, .675, .165), (.10, .045, .095))
    locks = lambda k: (lambda p: many([cone(p, u, v, .05, .022) for u, v in k], .02))
    pk = [((-.05, .72, .10), (-.17, .655, .27)), ((-.05, .73, .02), (-.16, .72, -.13))]
    bl = [((.05, .72, .10), (.17, .655, .27)), ((.05, .73, .02), (.16, .72, -.13))]
    return [solid(headband, 'TintDark', 550, .013, head), solid(horn, 'Gold', 900, .009), solid(lambda p: ear(q(p), *E)[0], 'Tint', 500, .012, head),
            solid(lambda p: ear(q(p), *E)[1], 'Pink', 260, .009, head), solid(locks(pk), 'Pink', 300, .014, head), solid(locks(bl), 'Blue', 300, .014, head),
            solid(base, 'White', 160, .014, head)]


# Los de la tienda (core/catalog/packs.dart)
def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def on_bowl(a, y, off=0.):
    """Punto sobre el cráneo con rumbo a y altura y, y su normal."""
    d = np.array([math.sin(a), 0, math.cos(a)])
    t = 0.
    for _ in range(40):
        t += max(.0005, (off - float(bowl((np.array(d[0] * t), np.array(y), np.array(d[2] * t))))) * .8)
    q = np.array([d[0] * t, y, d[2] * t])
    n = np.array([(q[i] - HEAD_C[i]) / HEAD_H[i] ** 2 for i in range(3)])
    return q, n / np.linalg.norm(n)


def hat_builder():
    ridge = lambda p: smax(dome(p, .088, lift=.10), np.minimum(np.abs(p[0]) - .040, np.abs(np.abs(p[0]) - .135) - .016), .012)

    def brim(p):
        y = p[1] - (.440 - .30 * np.clip(p[2] - .26, 0, 1) * .5)
        return smax((L(p[0] / .405, (p[2] - .055) / .455) - 1) * .40, np.abs(y) - .015, .018)
    badge = lambda p: smax(cyl(p, (0, .575, .36), .058, .08, 2, .01), np.abs(bowl(p) - .092) - .012, .006)
    return [solid(lambda p: dome(p, .066, lift=.10), 'Tint', 1000, .016, head), solid(ridge, 'TintDark', 700, .012, head), solid(brim, 'Tint', 600, .013, head),
            solid(badge, 'White', 200, .008)]


def hat_explorer():
    def brim(p):
        r = L(p[0], p[2] * 1.04)
        return smax(r - .55, np.abs(p[1] - (.470 - .34 * np.clip(r - .30, 0, 1))) - .016, .02)
    leaf = lambda p: many([ell(p, (.335, .60, .10), (.018, .105, .050), frame((.10, 1, -.25), (1, 0, 0))), ell(p, (.350, .58, .16), (.016, .075, .038), frame((.10, 1, .55), (1, 0, 0)))], .006)
    knob = lambda p: ell(p, (0, .725, 0), (.05, .03, .05))
    return [solid(lambda p: dome(p, .060, lift=.20), 'Tint', 1000, .016, head), solid(lambda p: band_y(p, .455, .535, .078), 'TintDark', 600, .012, head),
            solid(brim, 'Tint', 750, .015, head), solid(knob, 'TintDark', 140, .010), solid(leaf, 'Leaf', 240, .009)]


def hat_aviator():
    q = lambda p: (np.abs(p[0]), p[1], p[2])
    seam = lambda p: smax(dome(p, .070), np.minimum(np.abs(p[0]) - .013, np.abs(p[2] + .02) - .013), .008)
    z = lambda p: p[2] - (.355 - .70 * np.clip(p[0] - .10, -.1, 1) ** 2)
    ring = lambda p: L(L(q(p)[0] - .118, p[1] - .545) - .088, z(q(p))) - .024
    lens = lambda p: smax(L(q(p)[0] - .118, p[1] - .545) - .085, np.abs(z(q(p)) + .004) - .012, .008)
    gl = lambda p: many([cone((q(p)[0], p[1], p[2]), (.150 + i * .03, .52 + i * .012, .372), (.165 + i * .03, .575 + i * .004, .372), .007, .007) for i in range(2)], .001)
    fur = lambda p: band_y(p, YB - .02, .455, .082, .03)
    return [solid(lambda p: dome(p, .058), 'Tint', 1000, .016, head), solid(seam, 'TintDark', 420, .010, head), solid(fur, 'White', 550, .014, head),
            solid(lambda p: band_y(p, .515, .575, .074), 'Dark', 420, .012, head), solid(ring, 'Gold', 700, .010), solid(lens, 'Blue', 260, .010), solid(gl, 'White', 80, .006)]


def hat_knight():
    band = lambda p: band_y(p, YB - .01, .475, .080, .018)
    crest = lambda p: smax(dome(p, .092), np.abs(p[0]) - .026, .012)
    visor = lambda p: smax(smax(smax(dome(p, .098), .505 - p[1] + .10 * p[2], .012), p[1] - .655, .012), .02 - p[2], .02)
    slits = lambda p: smax(smax(np.abs(dome(p, .100)) - .012, np.minimum(np.abs(p[1] - .555), np.abs(p[1] - .605)) - .010, .006), np.maximum(np.abs(p[0]) - .16, .1 - p[2]), .008)
    plume = lambda p: many([ell(p, c, h) for c, h in (((0, .77, -.02), (.045, .085, .070)), ((0, .84, -.09), (.055, .095, .085)), ((0, .82, -.20), (.055, .090, .085)), ((0, .72, -.29), (.050, .085, .070)), ((0, .61, -.35), (.040, .075, .055)))], .035)
    bolts = lambda p: ball((np.abs(p[0]), p[1], p[2]), (.392, .535, .02), .040)
    return [solid(lambda p: dome(p, .064), 'Tint', 1000, .016, head), solid(band, 'Gold', 600, .012, head), solid(crest, 'Gold', 380, .011, head), solid(visor, 'Tint', 700, .013, head),
            solid(slits, 'Dark', 260, .008, head), solid(plume, 'Red', 620, .014), solid(bolts, 'Gold', 160, .011)]


def hat_horns():
    q = lambda p: (np.abs(p[0]), p[1], p[2])
    H = [(.185, .555, .02, .072), (.275, .675, .035, .058), (.325, .800, .025, .041), (.300, .915, -.005, .024), (.245, .985, -.03, .006)]

    def horn(p):
        return path(q(p), H, .02) + .006 * np.cos(p[1] * 70) * np.clip((.90 - p[1]) * 6, 0, 1)
    fire = lambda p: many([cone(p, (0, .650, .155), (.0, .84, .13), .058, .008), cone(p, (-.05, .650, .15), (-.085, .77, .14), .040, .006), cone(p, (.05, .650, .15), (.085, .77, .14), .040, .006)], .02)
    core = lambda p: cone(p, (0, .650, .185), (0, .765, .165), .040, .006)
    return [solid(headband, 'Dark', 700, .013, head), solid(horn, 'Tint', 1000, .011, head), solid(fire, 'Flame', 420, .011, head), solid(core, 'Gold', 140, .010, head)]


def hat_mushroom():
    C, R_ = (0, .47, -.01), (.52, .37, .50)
    cap = lambda p: smax(ell(p, C, R_), .452 - p[1] - .05 * np.clip(L(p[0], p[2]) - .32, 0, 1), .035)
    under = lambda p: smax(L(p[0], p[2]) - .475, np.abs(p[1] - .452) - .022 - .006 * np.cos(np.arctan2(p[0], p[2]) * 22), .015)
    dots = []
    for a, e, r in ((.25, 34, .080), (-.75, 28, .062), (1.25, 30, .070), (2.2, 40, .078), (3.3, 28, .066), (-1.75, 42, .072), (-2.6, 24, .055), (.7, 66, .062), (-.35, 74, .050)):
        e = math.radians(e)
        v = np.array([math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)])
        c = np.array(C) + v / np.linalg.norm(v / np.array(R_))
        n = (c - np.array(C)) / np.array(R_) ** 2
        n /= np.linalg.norm(n)
        dots.append((c, frame(n, (0, .3, 1) if abs(n[2]) < .9 else (1, 0, 0)), (r, .020, r)))
    return [solid(cap, 'Tint', 1400, .018, head), solid(under, 'White', 500, .014, head), solid(lambda p: many([ell(p, c, h, f) for c, f, h in dots], .001), 'White', 800, .011)]


# ---- Gafas ---------------------------------------------------------------------------------------------------
GZ = .296


def temples(q, r=.012, y=None):
    y = y or EYE[1] + .03
    return path(q, [(.215, y, GZ, r), (.250, y, .292, r), (.293, y, .247, r), (.333, y, .165, r), (.338, y - .005, -.02, r), (.336, y - .05, -.07, r)], .012)


def glasses(d2, y=None, frame_w=.014, lens='Glass', depth=.017):
    q = lambda p: (np.abs(p[0]), p[1], p[2])
    fr = lambda p: extr(np.abs(d2(q(p)) - frame_w * .5) - frame_w, p[2] - GZ, depth, .008)
    bridge = lambda p: path(q(p), [(.0, EYE[1] + .035, GZ + .004, .012), (.045, EYE[1] + .025, GZ, .012)], .01)
    le = lambda p: extr(d2(q(p)) - .002, p[2] - GZ, .006, .003)
    return [solid(lambda p: many([fr(p), bridge(p)], .012), 'Tint', 1300, .0075), solid(lambda p: temples(q(p), y=y), 'Tint', 450, .010), solid(le, lens, 420, .0065)]


def build_glasses():
    ex, ey = EYE
    r = glasses(lambda q: L(q[0] - ex, q[1] - ey) - .100)
    s = glasses(lambda q: poly2(q[0], q[1], star_pts((ex + .008, ey), .128, .070)) - .010, y=ey + .04)
    h = glasses(lambda q: poly2(q[0], q[1], heart_pts((ex + .003, ey - .005), .098)) - .004, y=ey + .04)
    lens = lambda q: extr(np.abs(q[0] - .128) - .105, q[1] - (ey - .005), .068, .045)
    # las de sol: rectángulo ancho y opaco con brillo
    d = lens
    g = glasses(d, y=ey + .035, frame_w=.013, lens='Dark', depth=.018)
    glint = lambda p: many([extr(np.abs(p[0] - x + (p[1] - ey) * .55) - w, p[1] - ey, .038, .004) for x, w in ((-.155, .011), (-.125, .005), (.095, .011), (.125, .005))], .001)
    g.append(solid(lambda p: extr(glint(p), p[2] - GZ - .006, .003, .002), 'White', 160, .005))
    # las de la tienda: visor de videojuegos y máscara de bucear
    wrap = lambda th, w, z0, hh: (lambda p: smax(smax(np.abs(head(p) - th) - w, np.abs(p[1] - .258) - hh, .022), z0 - p[2], .02))
    v = [solid(wrap(.034, .016, -.03, .066), 'Dark', 800, .011, head), solid(wrap(.050, .010, .09, .040), 'Tint', 500, .009, head),
         solid(lambda p: smax(wrap(.062, .004, .1, .034)(p), np.abs(p[0] + .13 + (p[1] - .258) * .6) - .014, .004), 'White', 90, .006)]
    mask = lambda p: extr(np.abs(p[0]) - .225, p[1] - .262, .105, .075)
    m = [solid(lambda p: extr(np.abs(mask(p) - .012) - .020, p[2] - .272, .052, .014), 'Tint', 1000, .010, head),
         solid(lambda p: extr(mask(p) - .004, p[2] - .312, .006, .003), 'Glass', 360, .008),
         solid(lambda p: band_y((p[0], p[1], np.minimum(p[2], .2)), .235, .285, .030) + 10 * np.clip(p[2] - .19, 0, 1), 'Dark', 420, .011, head),
         solid(lambda p: path(p, [(.285, .115, .245, .022), (.375, .150, .130, .022), (.402, .300, .060, .022), (.405, .660, .020, .022)], .02), 'Tint', 420, .011),
         solid(lambda p: many([cyl(p, (.405, .655, .02), .031, .030, 1, .008), cyl(p, (.405, .715, .018), .024, .030, 1, .008)], .002), 'Red', 200, .010)]
    for n, parts in (('round', r), ('star', s), ('shades', g), ('heart', h), ('visor', v), ('dive', m)):
        node('glasses_' + n, mesh=build_mesh('glasses_' + n, parts))


# ---- Espalda -------------------------------------------------------------------------------------------------
def strap(p, x=.175, w=.030, y0=.12):
    q = np.abs(p[0]) - x
    return smax(smax(torso(p) - .020, np.abs(q) - w, .012), y0 - p[1], .012)


def back_backpack():
    body = lambda p: box(p, (0, .235, -.265), (.205, .215, .115), .075)
    flap = lambda p: smax(smax(box(p, (0, .25, -.272), (.217, .222, .125), .08), .295 - p[1] + .25 * p[0] ** 2, .02), -box(p, (0, .235, -.265), (.200, .21, .110), .07), .01)
    pocket = lambda p: box(p, (0, .125, -.375), (.135, .085, .048), .035)
    sides = lambda p: box((np.abs(p[0]), p[1], p[2]), (.215, .12, -.26), (.040, .080, .070), .03)
    handle = lambda p: L(L(p[0], p[1] - .475) - .048, p[2] + .235) - .014
    buckle = lambda p: many([box(p, (0, .285, -.402), (.028, .038, .014), .010), box(p, (0, .165, -.426), (.05, .010, .010), .008)], .001)
    return [solid(body, 'Tint', 550, .018), solid(flap, 'TintDark', 550, .014, body), solid(pocket, 'Tint', 350, .014, body), solid(sides, 'TintDark', 350, .015, body),
            solid(handle, 'Dark', 180, .010), solid(buckle, 'Gold', 220, .008), solid(strap, 'TintDark', 700, .014, torso)]


def back_jetpack():
    q = lambda p: (np.abs(p[0]), p[1], p[2])
    X, Z = .118, -.275
    tank = lambda p: smin(cyl(q(p), (X, .25, Z), .098, .165, 1, .03), ell(q(p), (X, .40, Z), (.092, .02, .092)), .02)
    nose = lambda p: smax(ell(q(p), (X, .41, Z), (.099, .155, .099)), .405 - p[1], .008)
    bands = lambda p: smin(cyl(q(p), (X, .31, Z), .105, .016, 1, .008), cyl(q(p), (X, .15, Z), .105, .016, 1, .008), .001)

    def nozz(p):
        r = L(np.abs(p[0]) - X, p[2] - Z)
        R = .060 + .55 * np.clip(.09 - p[1], 0, .10)
        return smax(smax((r - R) * .85, np.abs(p[1] - .045) - .055, .01), -(L(r / .085, (p[1] + .02) / .05) - 1) * .05, .01)
    fins = lambda p: extr(poly2(np.abs(p[0]), p[1], [(.19, .27), (.33, .10), (.33, .03), (.19, .11)]) - .008, p[2] - Z, .016, .012)
    mid = lambda p: box(p, (0, .25, -.23), (.07, .12, .07), .025)
    lamp = lambda p: ell(p, (0, .29, -.30), (.03, .03, .016))
    flame = lambda p: many([cone(q(p), (X, -.035, Z), (X, -.21, Z), .060, .008)], .001)
    fl2 = lambda p: cone(q(p), (X, -.03, Z), (X, -.12, Z), .04, .006)
    top = node('back_jetpack')
    node('back_jetpack_body', top, mesh=build_mesh('jet', [solid(tank, 'Tint', 700, .015), solid(nose, 'White', 420, .015), solid(bands, 'Gold', 400, .010), solid(nozz, 'Dark', 450, .012),
         solid(fins, 'Tint', 240, .010), solid(mid, 'Grey', 180, .015), solid(lamp, 'Blue', 60, .010), solid(strap, 'Dark', 520, .014, torso)]))
    node('back_jetpack_flame', top, (0, -.02, 0), build_mesh('flame', [shifted(solid(flame, 'Flame', 260, .012), (0, -.02, 0))]))


def back_wings():
    """Un ala (izquierda, +X) con plumas en tres filas; la otra es el reflejo."""
    root = np.array([.05, .33, -.20])
    rows = ([], [], [])
    for i in range(7):          # plumas largas
        a = math.radians(62 - 21 * i)
        l = .82 - .075 * i
        s = root + np.array([.10 + .018 * (6 - i) * .6, .05 - .012 * i, 0])
        rows[0].append((s, s + np.array([math.cos(a) * l * .82, math.sin(a) * l * .78, -.05 - .008 * i]), .074, .044, -.003 * i))
    for i in range(6):
        a = math.radians(66 - 23 * i)
        l = .52 - .042 * i
        s = root + np.array([.08, .05 - .012 * i, -.022])
        rows[1].append((s, s + np.array([math.cos(a) * l * .82, math.sin(a) * l * .8, -.045]), .066, .044, 0))
    for i in range(5):
        a = math.radians(70 - 27 * i)
        s = root + np.array([.05, .04 - .012 * i, -.042])
        rows[2].append((s, s + np.array([math.cos(a) * .27, math.sin(a) * .26, -.03]), .060, .044, 0))

    def feathers(row):
        def f(p):
            ds = []
            for a, b, ra, rb, dz in row:
                q = (p[0], p[1], a[2] + (p[2] - a[2]) + 0)
                t = np.clip(((q[0] - a[0]) * (b[0] - a[0]) + (q[1] - a[1]) * (b[1] - a[1])) / ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2), 0, 1)
                d2 = L(q[0] - a[0] - (b[0] - a[0]) * t, q[1] - a[1] - (b[1] - a[1]) * t)
                R = ra * (.55 + .85 * np.sin(np.clip(t, 0, 1) * 2.4)) * (1 - .35 * t)
                z = q[2] - (a[2] + (b[2] - a[2]) * t) - dz * 1.5
                ds.append((L(d2 / R, z / .017) - 1) * .017)
            return many(ds, .004)
        return f
    bone = lambda p: path(p, [(*(root + [-.03, -.02, .01]), .035), (*(root + [.09, .07, -.015]), .045), (*(root + [.17, .22, -.035]), .032)], .03)
    parts = [solid(feathers(rows[0]), 'Tint', 800, .010), solid(feathers(rows[1]), 'Tint', 480, .010), solid(feathers(rows[2]), 'White', 280, .011), solid(bone, 'Tint', 100, .014)]
    pair('back_wings', parts, root)


def pair(name, parts, root):
    top = node(name)
    piv = np.array([.02, root[1], -.17])
    parts = [shifted(p, piv) for p in parts]
    node(name + '_L', top, piv, build_mesh(name + '_L', parts))
    node(name + '_R', top, piv * [-1, 1, 1], build_mesh(name + '_R', [mirrored(p) for p in parts]))


def back_dragon():
    root = np.array([.05, .33, -.19])
    elbow, wrist = np.array([.22, .56, -.24]), np.array([.40, .72, -.27])
    tips = [np.array(t) for t in ((.80, .66, -.30), (.70, .34, -.30), (.47, .12, -.27), (.20, .10, -.23))]
    zs = lambda p: -.19 - .30 * np.clip(p[0], 0, .27) - .06 * np.clip(p[0] - .27, 0, 1)

    outline = [tuple(root[:2] - [0, .03]), tuple(root[:2] + [0, .03]), tuple(elbow[:2]), tuple(wrist[:2])]
    for i, t in enumerate(tips):
        outline.append(tuple(t[:2]))
        n = tips[i + 1][:2] if i < 3 else root[:2] - [0, .03]
        c = (t[:2] + n) / 2 + (wrist[:2] * .5 + root[:2] * .5 - (t[:2] + n) / 2) * .30
        for k in (.25, .5, .75):
            outline.append(tuple((1 - k) ** 2 * t[:2] + 2 * k * (1 - k) * c + k * k * n))
    mem = lambda p: extr(poly2(p[0], p[1], outline), p[2] - zs(p), .012, .008)
    Z = lambda v, r: (v[0], v[1], float(zs((np.array(v[0]),))), r)
    ds = [[Z(root, .040), Z(elbow, .036), Z(wrist, .034)]] + [[Z(wrist, .026), Z((wrist * .45 + t * .55) + np.array([0, .025, 0]), .021), Z(t, .010)] for t in tips[:3]]
    ds.append([Z(elbow, .026), Z((elbow * .5 + tips[3] * .5) + np.array([.015, 0, 0]), .020), Z(tips[3], .010)])
    bones = lambda p: many([path(p, d, .015) for d in ds], .015)
    claw = lambda p: cone(p, Z(wrist, 0)[:3], (wrist[0] + .03, wrist[1] + .115, Z(wrist, 0)[2]), .030, .006)
    pair('back_dragon', [solid(mem, 'TintDark', 520, .011), solid(bones, 'Tint', 940, .012), solid(claw, 'White', 60, .010)], root)


def back_cape():
    def cloth(p):
        t = np.clip((.50 - p[1]) / .86, 0, 1)
        w = .235 + .135 * t ** .8
        z = p[2] - (-.185 - .035 * np.minimum(t * 5, 1) - .10 * t + .024 * t ** .7 * np.cos(p[0] * 34) + .16 * np.clip(np.abs(p[0]) - .16, 0, 1) * (1 - t))
        lo = -.36 + .02 * np.cos(p[0] * 34)
        return smax(smax(smax(np.abs(z) * .8 - .013, np.abs(p[0]) - w, .015), lo - p[1], .015), p[1] - .505, .015)
    hem = lambda p: smax(cloth(p) - .006, p[1] + .305 - .02 * np.cos(p[0] * 34), .008)

    def collar(p):
        d = np.abs(torso((p[0], np.minimum(p[1], .47), p[2])) + 0 - .022) - .016
        r = np.abs(L(p[0] / 1.12, p[2] * 1.12) - (.185 + .25 * (p[1] - .53))) - .016
        up = smax(smax(r, np.abs(p[1] - .56) - .045 - .05 * np.clip(-p[2] * 3, 0, 1), .018), p[2] - .12 + 0 * d, .02)
        return up
    chain = lambda p: path((np.abs(p[0]), p[1], p[2]), [(.19, .535, .09, .018), (.10, .495, .172, .016), (0, .47, .182, .016)], .01)
    clasp = lambda p: ell(p, (0, .468, .188), (.042, .042, .022))
    piv = (0, .50, -.18)
    top = node('back_cape')
    node('back_cape_collar', top, mesh=build_mesh('collar', [solid(collar, 'TintDark', 600, .013), solid(chain, 'Gold', 240, .010), solid(clasp, 'Gold', 120, .010)]))
    node('back_cape_cloth', top, piv, build_mesh('cloth', [shifted(solid(cloth, 'Tint', 1300, .013), piv), shifted(solid(hem, 'Gold', 700, .012), piv)]))


def back_guitar():
    u = np.array([math.sin(math.radians(-38)), math.cos(math.radians(-38)), 0])   # hacia el mástil (hombro derecho)
    c = np.array([.06, .18, -.245])
    fr = np.stack([np.array([u[1], -u[0], 0]), u, np.array([0, 0, 1.])], -1)
    loc = lambda p: rot_inv([p[i] - c[i] for i in range(3)], fr)    # z local negativo = hacia fuera de la espalda
    P2 = [(-.10, -.20), (.10, -.20), (.175, -.12), (.165, -.02), (.125, .03), (.155, .10), (.185, .175), (.135, .17), (.075, .095), (.03, .08), (-.03, .08), (-.09, .11), (-.16, .20), (-.20, .18), (-.165, .09), (-.13, .03), (-.17, -.03), (-.175, -.12)]
    wrap = lambda g: (lambda p: g(loc(p)))
    body = wrap(lambda l: extr(poly2(l[0], l[1], P2) - .012, l[2], .038, .018))
    guard = wrap(lambda l: extr(poly2(l[0], l[1], [(-.075, -.13), (.085, -.15), (.115, -.09), (.07, .04), (.10, .11), (.05, .055), (-.05, .055), (-.10, .10), (-.085, .0)]) - .006, l[2] + .040, .008, .004))
    neck = wrap(lambda l: box(l, (0, .30, -.040), (.027, .27, .020), .010))
    hd = wrap(lambda l: extr(poly2(l[0], l[1], [(-.03, .55), (.03, .55), (.055, .60), (.05, .72), (-.005, .75), (-.045, .66)]) - .006, l[2] + .038, .018, .008))
    pegs = wrap(lambda l: many([ball(l, (.070, .60 + .045 * i, -.038), .016) for i in range(3)] + [ball(l, (-.055 + .012 * i, .635 + .045 * i, -.038), .016) for i in range(3)], .001))
    pick = wrap(lambda l: many([box(l, (0, y, -.050), (.042, .013, .009), .006) for y in (-.02, -.075)] + [box(l, (0, -.135, -.052), (.046, .012, .012), .006)], .001))
    strings = wrap(lambda l: many([box(l, (x, .25, -.064), (.0028, .39, .003), .002) for x in (-.015, 0, .015)], .001))
    dots = wrap(lambda l: many([ell(l, (0, y, -.060), (.008, .008, .003)) for y in (.16, .26, .36, .46)], .001))

    def band(p):
        d = (p[0] * u[0] + (p[1] - .27) * u[1])
        # la correa cruza el pecho siguiendo el mástil
        n = p[0] * u[1] - (p[1] - .27) * u[0]
        return smax(torso(p) - .017, np.abs(n) - .030 + 0 * d, .012)
    return [solid(body, 'Tint', 700, .012), solid(guard, 'White', 260, .009, body), solid(neck, 'Wood', 160, .011), solid(hd, 'Dark', 220, .010), solid(pegs, 'Gold', 300, .009),
            solid(pick, 'Dark', 240, .008), solid(strings, 'Grey', 120, .0035), solid(dots, 'White', 60, .004), solid(band, 'Dark', 700, .013, torso)]


# De la tienda
def slung(c, deg):
    """Ejes de algo que cruza la espalda en diagonal: x a lo ancho, y a lo largo, z hacia el cuerpo."""
    u = np.array([math.sin(math.radians(deg)), math.cos(math.radians(deg)), 0])
    fr = np.stack([np.array([u[1], -u[0], 0]), u, np.array([0, 0, 1.])], -1)

    def belt(p):
        return smax(torso(p) - .017, np.abs(p[0] * u[1] - (p[1] - .27) * u[0]) - .028, .012)
    return (lambda g: (lambda p: g(rot_inv([p[i] - c[i] for i in range(3)], fr)))), solid(belt, 'Dark', 650, .013, torso)


def back_surf():
    at, belt = slung((0, .24, -.265), -24)
    w = lambda l: .185 * np.maximum(1 - np.abs(np.clip(l[1] / .70, -1, 1)) ** 2.4, 0) ** .8
    board = lambda g, h, z=0.: (lambda l: smax((np.abs(l[0]) - w(l) + g) * .8, np.abs(l[2] + z - .05 * l[1] ** 2) - h, .014))
    stripe = lambda l: smax(board(.010, .010, .024)(l), np.abs(np.abs(l[0]) - .045) - .016, .004)
    wave = lambda l: smax(board(.004, .009, .024)(l), l[1] + .22 + .05 * np.sin(l[0] * 24), .006)
    fin = lambda l: extr(poly2(l[1], l[2], [(-.60, -.01), (-.42, -.01), (-.56, -.13), (-.62, -.14)]), l[0], .012, .005)
    return [solid(at(board(0, .024)), 'Tint', 900, .013), solid(at(stripe), 'White', 260, .008), solid(at(wave), 'TintDark', 300, .009), solid(at(fin), 'Dark', 120, .008), belt]


def back_turtle():
    C, H = (0, .225, -.165), (.265, .305, .215)
    shell = lambda p: smax(ell(p, C, H), p[2] + .150, .03)
    plates = []
    for x, y, r in ((0, 0, .098), (0, .165, .074), (0, -.165, .074), (.145, .085, .074), (-.145, .085, .074), (.145, -.085, .074), (-.145, -.085, .074)):
        z = -math.sqrt(max(0, 1 - (x / H[0]) ** 2 - (y / H[1]) ** 2)) * H[2]
        n = np.array([x / H[0] ** 2, y / H[1] ** 2, z / H[2] ** 2])
        n /= np.linalg.norm(n)
        plates.append((np.array(C) + [x, y, z], frame(n, (0, 1, 0)), (r, .022, r)))
    rim = lambda p: L((L(p[0] / H[0], (p[1] - C[1]) / H[1]) - 1.02) * .28, p[2] + .160) - .030
    return [solid(shell, 'Tint', 650, .016), solid(lambda p: many([ell(p, c, h, f) for c, f, h in plates], .001), 'TintDark', 700, .011), solid(rim, 'Gold', 600, .012), solid(strap, 'TintDark', 650, .014, torso)]


def back_book():
    cover = lambda p: np.minimum(np.minimum(box(p, (0, .25, -.205), (.215, .265, .014), .010), box(p, (0, .25, -.345), (.215, .265, .014), .010)), box(p, (-.205, .25, -.275), (.018, .265, .084), .012))
    pages = lambda p: box(p, (.008, .25, -.275), (.190, .242, .060), .008) + .0025 * np.cos(p[2] * 330)
    star = lambda p: extr(poly2(p[0], p[1], star_pts((.01, .27), .105, .050)), p[2] + .360, .010, .005)
    corner = lambda p: smax(box((np.abs(p[0] - .005), np.abs(p[1] - .25), p[2]), (.185, .235, -.350), (.040, .040, .014), .006), .36 - np.abs(p[0] - .005) - np.abs(p[1] - .25), .004)
    mark = lambda p: box(p, (.09, -.045, -.275), (.026, .070, .006), .004)
    return [solid(cover, 'Tint', 700, .012), solid(pages, 'White', 300, .013), solid(star, 'Gold', 180, .008), solid(corner, 'Gold', 200, .008), solid(mark, 'Red', 60, .008), solid(strap, 'TintDark', 650, .014, torso)]


def back_hammer():
    at, belt = slung((.02, .22, -.265), -36)
    handle = lambda l: cyl(l, (0, 0, 0), .028, .56, 1, .012)
    top = lambda l: box(l, (0, .54, 0), (.215, .098, .092), .026)
    rings = lambda l: many([box(l, (s * .150, .54, 0), (.024, .108, .102), .018) for s in (-1, 1)] + [cyl(l, (0, -.53, 0), .042, .045, 1, .014), cyl(l, (0, .41, 0), .042, .030, 1, .012)], .001)
    return [solid(at(handle), 'Wood', 260, .011), solid(at(top), 'Grey', 420, .013), solid(at(rings), 'Tint', 700, .010), belt]


def back_net():
    at, belt = slung((.02, .22, -.255), -34)
    pole = lambda l: cyl(l, (0, -.06, 0), .019, .56, 1, .008)
    ring = lambda l: L(L(l[0], l[1] - .665) - .170, l[2]) - .016
    net = lambda l: smax(np.abs(L(l[0], l[1] - .665, l[2] * .62) - .165) - .007, l[2], .006)
    q = lambda l: (np.abs(l[0] - .02), l[1], l[2])
    fly = lambda l: many([ell(q(l), (.045, .74, -.285), (.046, .040, .010)), ell(q(l), (.036, .685, -.285), (.032, .030, .010))], .008)
    bug = lambda l: ell(l, (.02, .712, -.292), (.011, .050, .012))
    return [solid(at(pole), 'Wood', 200, .009), solid(at(ring), 'Tint', 420, .010), solid(at(net), 'Glass', 700, .012), solid(at(fly), 'Blue', 360, .008), solid(at(bug), 'Dark', 80, .006),
            solid(at(lambda l: cyl(l, (0, .47, 0), .030, .035, 1, .010)), 'Gold', 120, .009), belt]


def back_broom():
    at, belt = slung((.02, .22, -.265), 34)
    pole = lambda l: cyl(l, (0, -.10, 0), .024, .58, 1, .010)

    def straw(l):
        t = np.clip((l[1] - .44) / .40, 0, 1)
        r = .045 + .135 * np.sin(t * 2.1) ** .9
        a = np.arctan2(l[0], l[2])
        return smax((L(l[0], l[2] * 1.45) - r - .008 * np.cos(a * 13)) * .7, np.abs(l[1] - .64) - .205 + .018 * np.cos(a * 7), .015)
    tie = lambda l: many([L(L(l[0], l[2] * 1.2) - .060, l[1] - .475) - .020, L(L(l[0], l[2] * 1.2) - .066, l[1] - .515) - .016], .004)
    star = lambda l: extr(poly2(l[0], l[1], star_pts((0, .50), .062, .029)), l[2] + .080, .010, .005)
    return [solid(at(pole), 'Wood', 220, .010), solid(at(straw), 'Gold', 900, .012), solid(at(tie), 'Tint', 460, .009), solid(at(star), 'White', 140, .007), belt]


def back_fire():
    root = np.array([.05, .33, -.19])

    def flames(tips, z):
        def f(p):
            q = (p[0], p[1], (p[2] - z + .16 * np.clip(p[0], 0, 1)) * 3.2)
            ds = []
            for (x, y), w in tips:
                m = (root[0] * .45 + x * .55 + .02, root[1] * .45 + y * .55 + .07)
                ds.append(path(q, [(root[0], root[1], 0, .030), (m[0], m[1], 0, w), (x, y, 0, .006)], .03))
            return many(ds, .02) * .5
        return f
    out = [((.36, .95), .085), ((.66, .84), .090), ((.80, .56), .085), ((.70, .28), .075), ((.44, .08), .062)]
    mid = [((.33, .83), .056), ((.57, .74), .062), ((.68, .53), .058), ((.59, .31), .050)]
    ins = [((.28, .70), .034), ((.46, .62), .038), ((.52, .48), .034)]
    pair('back_fire', [solid(flames(out, -.200), 'Tint', 900, .013), solid(flames(mid, -.215), 'Flame', 620, .012), solid(flames(ins, -.232), 'Gold', 380, .010)], root)


def hat_tiara():
    """Diadema fina con una luna y dos estrellas."""
    band = lambda p: smax(np.abs(head(p) - .066) - .012, np.abs(p[1] - .500 - .14 * np.clip(p[2], -.4, .4) - .02 * np.cos(p[0] * 9)) - .016, .008)
    c = (0, .655, .345)
    moon = lambda p: smax(cyl(p, c, .098, .018, 2, .010), -cyl(p, (.040, .690, .345), .074, .060, 2, .004), .006)
    gem = lambda p: ell(p, (.022, .668, .350), (.026, .034, .022))
    star = lambda p: many([ell(sym(p), (.165, .600, .325), (.012, .046, .016)), ell(sym(p), (.165, .600, .325), (.042, .012, .016)), ell(sym(p), (.265, .552, .262), (.010, .034, .014)), ell(sym(p), (.265, .552, .262), (.030, .010, .014))], .012)
    return [solid(band, 'Tint', 700, .009, head), solid(moon, 'Gold', 420, .008), solid(gem, 'Blue', 120, .008), solid(star, 'White', 420, .007)]


def hat_earmuffs():
    band = lambda p: smax(smax(np.abs(head(p) - .076) - .014, np.abs(p[2]) - .036, .02), .30 - p[1], .02)
    fluff = lambda p: ell(sym(p), (.405, .255, 0), (.070, .135, .135)) + .008 * np.sin(p[1] * 62) * np.sin(p[2] * 62)
    core = lambda p: cyl(sym(p), (.462, .255, 0), .058, .016, 0, .012)
    flake = lambda p: many([ell(p, (0, .682, 0), h) for h in ((.034, .034, .060), (.034, .060, .034))], .02)
    return [solid(band, 'White', 520, .012, head), solid(fluff, 'Tint', 1300, .012), solid(core, 'White', 260, .010), solid(flake, 'Blue', 160, .010)]


def hat_dragon():
    """Capucha de dragoncito: cuernos, orejas y púas."""
    hood = lambda p: smax(dome(p, .066), -ell(p, (0, .28, .50), (.36, .30, .30)), .03)
    horn = lambda p: path(sym(p), [(.185, .600, .02, .056), (.250, .720, -.02, .044), (.262, .830, -.10, .012)], .02)
    ear = lambda p: many([cone(sym(p), (.330, .520, -.02), (.500, .600, -.10), .046, .008), cone(sym(p), (.330, .490, -.02), (.490, .490, -.12), .040, .008)], .03)
    spikes = lambda p: many([cone(p, (0, .655 - .14 * k * k * .28, .10 - .165 * k), (0, .755 - .15 * k * k * .28 - .02 * k, .04 - .19 * k), .052, .008) for k in range(4)], .015)
    nose = lambda p: ell(sym(p), (.045, .520, .428), (.014, .010, .012))
    eye = lambda p: ell(sym(p), (.135, .575, .345), (.050, .056, .030))
    pup = lambda p: ell(sym(p), (.137, .575, .368), (.018, .038, .016))
    return [solid(hood, 'Tint', 1100, .016, head), solid(horn, 'White', 420, .011), solid(ear, 'TintDark', 420, .011), solid(spikes, 'TintDark', 420, .012),
            solid(eye, 'White', 240, .009), solid(pup, 'Dark', 140, .008), solid(nose, 'Dark', 80, .007)]


def back_moon():
    """Alas de mariposa hechas de noche: dos pétalos por lado y estrellas."""
    root = np.array([.05, .33, -.19])
    z = lambda p: p[2] + .20 + .16 * np.clip(p[0], 0, 1)
    up = lambda p, g=0.: ell((p[0], p[1], z(p)), (.385, .600, 0), (.330 - g, .245 - g, .020 - g * .1), None) + .0
    low = lambda p, g=0.: ell((p[0], p[1], z(p)), (.300, .165, 0), (.235 - g, .185 - g, .020 - g * .1), None)
    wings = lambda p: many([up(p), low(p), cone((p[0], p[1], z(p)), (.05, .33, 0), (.24, .46, 0), .030, .030)], .03)
    inner = lambda p: many([ell((p[0], p[1], z(p) - .004), (.400, .610, 0), (.235, .165, .025)), ell((p[0], p[1], z(p) - .004), (.310, .165, 0), (.155, .118, .025))], .001)
    st = lambda p: many([ell((p[0], p[1], z(p) - .008), (x, y, 0), h) for x, y, s in ((.40, .64, 1.2), (.56, .56, .8), (.26, .55, .7), (.31, .17, 1.0), (.41, .12, .6)) for h in ((.012 * s, .048 * s, .030), (.048 * s, .012 * s, .030))], .008)
    pair('back_moon', [solid(wings, 'Tint', 900, .012), solid(inner, 'TintDark', 520, .011), solid(st, 'Gold', 520, .008)], root)


def back_skis():
    parts = []
    for s in (-1, 1):
        at, belt = slung((s * .02, .24, -.250 - .035 * (s > 0)), s * 22)
        ski = lambda l: smax(smax(np.abs(l[0]) - .048 * np.clip((.80 - l[1]) * 6, 0, 1) - .004, np.abs(l[2] + .10 * np.clip(l[1] - .52, 0, 1) ** 1.4 * 2.2) - .013, .008), np.abs(l[1]) - .74, .02)
        stripe = lambda l: smax(smax(np.abs(l[0]) - .020, np.abs(l[2] + .016) - .004, .003), np.abs(l[1]) - .46, .01)
        bind = lambda l: smax(np.abs(l[0]) - .052, smax(np.abs(l[1] + .06) - .070, np.abs(l[2] + .026) - .016, .008), .008)
        parts += [solid(at(ski), 'Tint', 420, .011), solid(at(stripe), 'White', 160, .008), solid(at(bind), 'Dark', 140, .010)]
    return parts + [belt]


def back_teddy():
    """Un osito abrazado a la espalda."""
    C = (0, .22, -.245)
    fur = lambda p: many([ell(p, C, (.150, .165, .115)), ell(p, (0, .455, -.250), (.140, .125, .120)), ell(sym(p), (.112, .560, -.250), (.050, .052, .030)),
                          path(sym(p), [(.120, .300, -.235, .046), (.205, .345, -.140, .044), (.215, .360, -.050, .040)], .02),
                          path(sym(p), [(.095, .110, -.230, .052), (.185, .085, -.150, .050), (.200, .100, -.060, .044)], .02)], .025)
    snout = lambda p: ell(p, (0, .430, -.350), (.062, .046, .038))
    patch = lambda p: many([ell(sym(p), (.112, .560, -.268), (.028, .030, .020)), ell(p, (0, .215, -.330), (.085, .100, .040))], .002)
    face = lambda p: many([ell(p, (0, .446, -.390), (.020, .014, .010)), ell(sym(p), (.052, .482, -.352), (.013, .016, .012))], .001)
    bow = lambda p: many([ell(sym(p), (.050, .345, -.352), (.046, .030, .020)), ell(p, (0, .345, -.358), (.018, .018, .016))], .006)
    return [solid(fur, 'Tint', 1500, .013), solid(snout, 'White', 200, .010), solid(patch, 'White', 260, .010), solid(face, 'Dark', 160, .007), solid(bow, 'Gold', 220, .009)]


def build_accessories():
    reset()
    for f in (hat_cap, hat_beanie, hat_crown, hat_cat, hat_bunny, hat_wizard, hat_headphones, hat_helmet, hat_pirate, hat_flowers, hat_unicorn,
              hat_builder, hat_explorer, hat_aviator, hat_knight, hat_horns, hat_mushroom, hat_tiara, hat_earmuffs, hat_dragon):
        node(f.__name__, mesh=build_mesh(f.__name__, f()))
    build_glasses()
    resize(HEAD_S)
    before = set(bpy.data.objects)
    back_wings()
    back_dragon()
    back_fire()
    back_moon()
    back_cape()
    back_jetpack()
    for f in (back_backpack, back_guitar, back_surf, back_turtle, back_book, back_hammer, back_net, back_broom, back_skis, back_teddy):
        node(f.__name__, mesh=build_mesh(f.__name__, f()))
    resize(BACK_S, BACK_AT, before)
    export('accessories')


def resize(s, at=(0, 0, 0), skip=()):
    """Pasa a metros lo modelado en otra escala: la malla queda ya al tamaño del juego."""
    at = B(np.array(at, float))
    for o in bpy.data.objects:
        if o in skip:
            continue
        moves = o.name.endswith(('_cloth', '_L', '_R', '_flame'))
        o.location = [c * s + (d if moves else 0) for c, d in zip(o.location, at)]
        if o.type == 'MESH':
            o.data.transform(mathutils.Matrix.Translation((0, 0, 0) if moves else at) @ mathutils.Matrix.Scale(s, 4))


def export(name):
    for o in bpy.data.objects:
        if o.parent is None:
            t = sum(len(m.data.loop_triangles) for m in [o, *o.children_recursive] if m.type == 'MESH' and (m.data.calc_loop_triangles() or True))
            print(f'  {o.name}: {t} tris')
    os.makedirs(OUT, exist_ok=True)
    f = os.path.join(OUT, name + '.glb')
    bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', export_yup=True, export_apply=False, export_animations=False, export_materials='EXPORT')
    print(f'>> {f}  {os.path.getsize(f) / 1024:.0f} KB')


JOBS = {'cuerpo': build_avatar, 'pelo': build_hair, 'accesorios': build_accessories}
if __name__ == '__main__':
    wanted = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else JOBS
    for job in wanted:
        JOBS[job]()
