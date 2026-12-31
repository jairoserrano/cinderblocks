"""Personaje y accesorios de Iriblocks -> public/models/avatar.glb y accessories.glb.

Todo se define en coordenadas del juego (Y arriba, frente +Z, metros) y se convierte a Blender al crear la malla.
El cuerpo son cajas redondeadas paramétricas con UV; los accesorios son campos de distancia (SDF) mallados con
surface nets, simplificados y con normales analíticas (gradiente), para que queden suaves como juguetes.
"""
import math
import os
import bpy
import numpy as np

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'public', 'models'))

# ---- Medidas compartidas -------------------------------------------------------------------------------------
HEAD_C, HEAD_H, HEAD_R = (0, .31, 0), (.32, .31, .285), .15          # local a Head
TORSO_C, TORSO_H, TORSO_R = (0, .28, 0), (.295, .285, .165), .095     # local a Torso
HIP_Y, NECK_Y, SHOULDER = .60, .56, (.392, .47, 0)
EYE = (.125, .275)

# ---- Materiales ----------------------------------------------------------------------------------------------
# nombre: color sRGB, rugosidad, metal, alfa.  Tint / TintDark los recolorea el juego.
MATS = {
    'Skin': ('#f6c9a0', .65, 0, 1), 'Shirt': ('#ffffff', .75, 0, 1), 'Pants': ('#3d5afe', .8, 0, 1),
    'Shoes': ('#ffffff', .55, 0, 1), 'Face': ('#ffffff', .6, 0, 1), 'Sole': ('#f3efe6', .8, 0, 1),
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


# ---- Cajas redondeadas paramétricas (cuerpo) -----------------------------------------------------------------
def rbox(c, h, r, flat=(2, 2, 2), corner=4, deform=None, mat='Skin', uv=None):
    c, h = np.array(c, float), np.array(h, float)
    r = min(r, *(h - 1e-4))
    axes = []
    for i in range(3):
        inner = h[i] - r
        arc = [inner + r * math.tan(math.radians(45 * k / corner)) for k in range(1, corner + 1)]
        mid = list(np.linspace(-inner, inner, flat[i] + 1))
        axes.append([-a for a in reversed(arc)] + mid + arc)
    verts, index, faces = [], {}, []

    def vid(q):
        k = tuple(round(float(x), 6) for x in q)
        if k not in index:
            index[k] = len(verts)
            verts.append(q)
        return index[k]
    for ax in range(3):
        u, w = (ax + 1) % 3, (ax + 2) % 3
        for s in (-1, 1):
            for a in range(len(axes[u]) - 1):
                for b in range(len(axes[w]) - 1):
                    q = []
                    for i, j in ((a, b), (a + 1, b), (a + 1, b + 1), (a, b + 1)):
                        p = np.zeros(3)
                        p[ax], p[u], p[w] = s * h[ax], axes[u][i], axes[w][j]
                        q.append(vid(p))
                    faces.append(q if s > 0 else q[::-1])
    Q = np.array(verts)
    K = np.clip(Q, -(h - r), h - r)
    N = Q - K
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    P = K + N * r + c
    if deform:
        e = 1e-3
        J = np.stack([(deform(P + e * np.eye(3)[i]) - deform(P - e * np.eye(3)[i])) / (2 * e) for i in range(3)], -1)
        N = np.einsum('nji,nj->ni', np.linalg.inv(J), N)
        N /= np.linalg.norm(N, axis=1, keepdims=True)
        P = deform(P)
    uvs = uv(P, faces) if uv else None
    return P, faces, N, mat, uvs


def taper(y0, sx0, sz0, y1, sx1, sz1, cx=0, cz=0):
    def f(p):
        t = np.clip((p[:, 1] - y0) / (y1 - y0), 0, 1)
        q = p.copy()
        q[:, 0] = cx + (p[:, 0] - cx) * (sx0 + (sx1 - sx0) * t)
        q[:, 2] = cz + (p[:, 2] - cz) * (sz0 + (sz1 - sz0) * t)
        return q
    return f


def perimeter_u(x, z):
    """Fracción de perímetro del torso; 0.5 = centro del pecho, crece hacia +X, costura en la espalda."""
    hx, hz = TORSO_H[0], TORSO_H[2]
    k = np.maximum(np.maximum(np.abs(x) / hx, np.abs(z) / hz), 1e-6)
    x, z = x / k, z / k
    total = 4 * (hx + hz)
    ax = np.abs(x)
    s = np.where(z >= hz - 1e-5, ax, np.where(z <= -hz + 1e-5, 2 * hz + 2 * hx - ax, hx + (hz - z)))
    return .5 + np.where(x >= 0, 1, -1) * s / total


def torso_uv(P, faces):
    out = []
    y0, y1 = TORSO_C[1] - TORSO_H[1], TORSO_C[1] + TORSO_H[1]
    for f in faces:
        q = P[f]
        side = 1 if q[:, 0].mean() >= 0 else -1
        u = perimeter_u(np.abs(q[:, 0]) + 1e-7, q[:, 2])
        out += [(.5 + side * (uu - .5), (yy - y0) / (y1 - y0)) for uu, yy in zip(u, q[:, 1])]
    return out


def sleeve_uv(cx):
    """La manga usa la zona lateral del patrón (sin dibujo central) a la misma escala que el torso."""
    def f(P, faces):
        out = []
        for q in (P[f] for f in faces):
            out += [(.77 + .055 * math.sin(math.atan2(p[0] - cx, p[2])), min(1, (p[1] + SHOULDER[1]) / .57)) for p in q]
        return out
    return f


def front_z(x, y):
    """z de la superficie frontal de la cabeza."""
    dx = np.maximum(np.abs(x) - (HEAD_H[0] - HEAD_R), 0)
    dy = np.maximum(np.abs(y - HEAD_C[1]) - (HEAD_H[1] - HEAD_R), 0)
    return HEAD_H[2] - HEAD_R + np.sqrt(np.maximum(HEAD_R ** 2 - dx ** 2 - dy ** 2, 0))


def face_patch():
    n, x0, y0, w = 14, -.25, .055, .50
    V, UVv = [], []
    for j in range(n + 1):
        for i in range(n + 1):
            u, v = i / n, j / n
            x, y = x0 + w * u, y0 + w * v
            V.append((x, y, float(front_z(np.array(x), np.array(y)))))
            UVv.append((u, v))
    V = np.array(V)
    N = head_grad(V)
    faces = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(n) for i in range(n)]
    return V + N * .004, faces, N, 'Face', [UVv[i] for f in faces for i in f]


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


def head(p):
    return box(p, HEAD_C, HEAD_H, HEAD_R)


def torso(p):
    t = np.clip(p[1] / .56, 0, 1)
    return box((p[0] / (.88 + .12 * t), p[1], p[2]), TORSO_C, TORSO_H, TORSO_R)


def grad(f, V, e=.003):
    g = np.stack([f((V[:, 0] + e * (i == 0), V[:, 1] + e * (i == 1), V[:, 2] + e * (i == 2)))
                  - f((V[:, 0] - e * (i == 0), V[:, 1] - e * (i == 1), V[:, 2] - e * (i == 2))) for i in range(3)], -1) / (2 * e)
    return g


def head_grad(V):
    g = grad(head, V)
    return g / np.linalg.norm(g, axis=1, keepdims=True)


def surface(f, h):
    """Naive surface nets."""
    g = np.arange(-1.3, 1.3, .05)
    X = np.meshgrid(g, g, g, indexing='ij')
    near = np.abs(f(X)) < .07
    ax = []
    for i in range(3):
        idx = np.where(near.any(axis=tuple(j for j in range(3) if j != i)))[0]
        ax.append(np.arange(g[idx[0]] - .06, g[idx[-1]] + .06 + h, h) + h * .37)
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


# ---- Personaje -----------------------------------------------------------------------------------------------
def build_avatar():
    reset()
    root = node('Avatar')
    tor = node('Torso', root, (0, HIP_Y, 0), build_mesh('Torso', [
        rbox(TORSO_C, TORSO_H, TORSO_R, (6, 4, 2), 3, taper(0, .88, 1, .56, 1, 1), 'Shirt', torso_uv),
        rbox((0, .02, 0), (.268, .075, .172), .06, (1, 1, 1), 2, None, 'Pants'),
        rbox((0, .565, 0), (.11, .06, .10), .05, (1, 1, 1), 2, None, 'Skin'),
    ]))
    ears = rbox((0, 0, 0), (.035, .062, .048), .03, (1, 1, 1), 2)
    hb = rbox(HEAD_C, HEAD_H, HEAD_R, (1, 1, 1), 5)
    node('Head', tor, (0, NECK_Y, 0), build_mesh('Head', [
        hb, *[(ears[0] + np.array([s * .311, .25, -.01]), *ears[1:]) for s in (-1, 1)], face_patch()]))
    for name, s in (('ArmL', 1), ('ArmR', -1)):
        node(name, tor, (s * SHOULDER[0], SHOULDER[1], 0), build_mesh(name, [
            rbox((0, -.10, 0), (.10, .165, .115), .075, (2, 2, 2), 3, taper(-.26, 1.08, 1.08, .06, .92, .95), 'Shirt', sleeve_uv(0)),
            rbox((0, -.26, 0), (.077, .15, .088), .06, (1, 1, 1), 2),
            rbox((0, -.415, .005), (.088, .085, .10), .065, (1, 1, 1), 3),
            rbox((-s * .055, -.385, .085), (.038, .058, .042), .036, (1, 1, 1), 2),
        ]))
    for name, s in (('LegL', 1), ('LegR', -1)):
        node(name, root, (s * .138, HIP_Y, 0), build_mesh(name, [
            rbox((0, -.215, 0), (.128, .265, .148), .075, (1, 1, 1), 3, taper(-.48, .92, .90, .05, 1, 1), 'Pants'),
            rbox((0, -.43, 0), (.127, .045, .143), .035, (1, 1, 1), 2, None, 'Pants'),
            rbox((0, -.505, .035), (.132, .078, .185), .07, (1, 1, 1), 3, None, 'Shoes'),
            rbox((0, -.573, .037), (.138, .027, .193), .025, (1, 1, 1), 2, None, 'Sole'),
        ]))
    export('avatar')


# ---- Pelo ----------------------------------------------------------------------------------------------------
def groove(p, n, amp):
    return amp * np.cos(np.arctan2(p[0], -p[2]) * n) * np.clip(L(p[0], p[2]) * 5 - .5, 0, 1)


def scalp(p, th, yb, n=22, amp=.005, line=.43, wide=.25):
    d = head(p) - th - groove(p, n, amp)
    d = smax(d, -box(p, (0, line - .28, .37), (wide, .28, .25), .13), .035)
    return smax(d, yb - p[1], .04)


def hair_short(p, m):
    a = scalp(p, .05, .17, 18, .006)
    locks = [cone(p, (-.17 + .115 * i, .60 - .012 * i, .20), (-.06 + .11 * i, .455 - .012 * i * i / 3, .30), .075, .035) for i in range(3)]
    locks += [cone(p, (-.18, .57, .20), (-.24, .44, .27), .07, .03)]
    locks += [cone(p, (s * .325, .36, .10), (s * .325, .20, .125), .04, .02) for s in (-1, 1)]
    if m == 'free':
        locks += [cone(p, (.02, .62, -.10), (.10, .74, -.13), .06, .018), cone(p, (-.03, .62, -.12), (-.02, .71, -.18), .05, .015)]
    return many([a, *locks], .025)


def curtain(p, th, yb, zcut, amp=.007):
    """Melena que cae recta desde la cabeza; por debajo del cuello solo queda detrás de zcut."""
    y = np.maximum(p[1], .26)
    d = box((p[0], y, p[2]), HEAD_C, HEAD_H, HEAD_R) - th - groove(p, 20, amp)
    d = smax(d, yb - p[1], .05)
    z = zcut + np.clip(p[1] / .10, 0, 1) * (.13 - zcut)
    return smax(d, p[2] - z, .05)


def fringe(p, y=.425, n=5, x=.20, r=.052):
    ds = []
    for i in range(n):
        t = -1 + 2 * i / (n - 1)
        ds.append(cone(p, (t * x * .95, .575, .235), (t * x * 1.12, y + .02 * abs(t), .292 - .045 * t * t), r * 1.2, r * .72))
    return many(ds, .012)


def hair_bob(p, m):
    c = curtain(p, .055 + .028 * np.clip(1 - (p[1] - .02) / .22, 0, 1), .025, .10)
    side = [cone(p, (s * .325, .42, .13), (s * .315, .09, .165), .052, .05) for s in (-1, 1)]
    return many([scalp(p, .05, .1), c, *side, fringe(p)], .022)


def hair_long(p, m):
    side = [path(p, [(s * .315, .46, .14, .055), (s * .345, .22, .165, .064), (s * .325, .02, .205, .064), (s * .285, -.19, .215, .022)]) for s in (-1, 1)]
    tail = [cone(p, (x, .06, -.285), (x * 1.06, -.16 - .03 * math.cos(x * 8), -.305), .055, .035) for x in (-.24, -.12, 0, .12, .24)]
    sweep = [cone(p, (-.05, .60, .22), (.21, .425, .275), .068, .036), cone(p, (-.06, .60, .22), (-.23, .43, .262), .066, .036), cone(p, (.06, .62, .16), (.29, .47, .185), .07, .045)]
    return many([scalp(p, .052, .1), curtain(p, .058, -.11, -.07), *side, *tail, *sweep], .022)


def tail_y(m):
    return .47 if m == 'free' else .27


def hair_ponytail(p, m):
    y = tail_y(m)
    a = scalp(p, .042, .10, 26, .005)
    t = [path(p, [(0, y, -.31, .05), (0, y + .03, -.43, .085), (0, y - .06, -.495, .115), (.01, y - .24, -.505, .11), (.02, y - .42, -.45, .06), (.03, y - .53, -.40, .015)], .03)]
    t.append(path(p, [(-.03, y, -.42, .07), (-.07, y - .18, -.47, .07), (-.075, y - .38, -.42, .014)], .03))
    sweep = [cone(p, (.10, .60, .20), (-.22, .435, .272), .066, .034), cone(p, (.10, .60, .20), (.23, .44, .265), .062, .034)]
    sweep += [cone(p, (s * .325, .40, .13), (s * .325, .13, .155), .034, .014) for s in (-1, 1)]
    return many([a, *t, *sweep], .02)


def tie_ponytail(p, m):
    y = tail_y(m)
    return L(L(p[0], p[1] - y - .008) - .080, p[2] + .372) - .024


def parting(p, back):
    """Raya del pelo: surco que no llega al cuero cabelludo."""
    return smax(L(p[0], np.maximum(-p[2] - back, 0)) - .012, .018 - head(p), .01)


def bun_c(m):
    return (.222, .745, -.02, .128) if m == 'free' else (.30, .10, -.27, .105)


def hair_buns(p, m):
    q = (np.abs(p[0]), p[1], p[2])
    x, y, z, r = bun_c(m)
    ang = np.arctan2(q[1] - y, q[0] - x)
    rad = L(q[0] - x, q[1] - y, q[2] - z)
    bun = rad - r - .007 * np.cos(ang * 3 + rad * 0 + (q[2] - z) * 38)
    part = [cone(q, (.03, .60, .22), (.235, .43, .265), .066, .034), cone(q, (.325, .40, .13), (.32, .06, .175), .036, .016)]
    a = scalp(p, .045, .08, 24, .006)
    a = smax(a, -parting(p, .05), .02)
    return many([a, bun, *part], .014)


def tie_buns(p, m):
    q = (np.abs(p[0]), p[1], p[2])
    x, y, z, r = bun_c(m)
    c, up = ((x - .022, y - .085, z), (.38, .92, 0)) if m == 'free' else ((x - .045, y + .035, z + .065), (.55, -.3, -.75))
    l = rot_inv([q[i] - c[i] for i in range(3)], frame(up, (0, .3, 1)))
    return L(L(l[0], l[2]) - r * .80, l[1]) - .024


def curls():
    rng = np.random.default_rng(4)
    pts = []
    n = 200
    for i in range(n):
        y = 1 - 2 * (i + .5) / n
        a = i * 2.399963
        d = np.array([math.cos(a) * math.sqrt(1 - y * y), y, math.sin(a) * math.sqrt(1 - y * y)])
        k = np.clip(d * 1.6 * np.array(HEAD_H), -(np.array(HEAD_H) - .1), np.array(HEAD_H) - .1)
        c = np.array(HEAD_C) + k + d * .135
        if c[2] > .07 and c[1] < .47 and abs(c[0]) < .27 or c[1] < .06 or (c[2] > .15 and c[1] < .40):
            continue
        pts.append((c, .068 + .016 * rng.random()))
    return pts


CURLS = curls()


def hair_curly(p, m):
    d = scalp(p, .04, .09, 1, 0)
    for c, r in CURLS:
        d = smin(d, ball(p, c, r), .012)
    return d


def hair_spiky(p, m):
    d = scalp(p, .045, .13, 16, .006)
    S = [((0, .60, .15), (.05, .82, .24), .13), ((-.17, .59, .12), (-.27, .79, .19), .12), ((.17, .59, .12), (.29, .77, .17), .12),
         ((0, .62, -.02), (0, .86, -.07), .14), ((-.21, .57, -.03), (-.42, .72, -.08), .13), ((.21, .57, -.03), (.42, .72, -.08), .13),
         ((0, .58, -.19), (0, .76, -.36), .14), ((-.19, .52, -.19), (-.36, .60, -.37), .13), ((.19, .52, -.19), (.36, .60, -.37), .13),
         ((-.13, .38, -.23), (-.20, .33, -.46), .14), ((.13, .38, -.23), (.20, .33, -.46), .14), ((0, .27, -.24), (0, .16, -.45), .13), ((-.19, .22, -.21), (-.27, .10, -.38), .11), ((.19, .22, -.21), (.27, .10, -.38), .11),
         ((-.28, .36, -.09), (-.46, .33, -.19), .12), ((.28, .36, -.09), (.46, .33, -.19), .12),
         ((-.10, .57, .20), (-.10, .42, .335), .058), ((.02, .57, .20), (.05, .41, .335), .058), ((.14, .56, .20), (.19, .43, .30), .055), ((-.18, .55, .19), (-.24, .43, .27), .05)]
    return many([d, *[cone(p, a, b, r, .010) for a, b, r in S], *[cone(p, (s * .325, .38, .10), (s * .33, .17, .15), .045, .010) for s in (-1, 1)]], .035)


BRAID = [(.335 - .012 * i, .10 - .078 * i, .175 + .016 * i, .064 - .003 * i) for i in range(5)]


def hair_braids(p, m):
    q = (np.abs(p[0]), p[1], p[2])
    a = smax(scalp(p, .045, .08, 24, .006), -parting(p, .28), .02)
    ds = [a, cone(q, (.03, .60, .22), (.235, .43, .268), .066, .036), cone(q, (.32, .40, .13), (.34, .14, .16), .05, .05)]
    for i, (x, y, z, r) in enumerate(BRAID):
        for s in (-1, 1):
            ds.append(ell(q, (x + s * .024, y + s * .016, z + .006 * s), (r * .82, r * .62, r * .85), frame((-s * .75, 1, 0))))
    x, y, z, r = BRAID[-1]
    ds.append(cone(q, (x - .012, y - .085, z + .008), (x - .02, y - .15, z + .012), .046, .012))
    return many(ds, .008)


def tie_braids(p, m):
    q = (np.abs(p[0]), p[1], p[2])
    x, y, z, r = BRAID[-1]
    return L(L(q[0] - x + .01, q[2] - z - .006) - .036, q[1] - y + .052) - .019


def hat_limit(d, p, m):
    """Versiones del pelo para llevar algo encima: 'band' (diademas), 'cover' (gorros), 'helmet'."""
    if m == 'free':
        return d
    if m == 'helmet':
        return smax(smax(d, head(p) - .06, .02), -.005 - p[1], .02)
    th, y = (.055, .44) if m == 'band' else (.024, .425)
    return smax(d, smin(head(p) - th, p[1] - y, .05), .02)


HAIR = {'hair_short': (hair_short,), 'hair_bob': (hair_bob,), 'hair_long': (hair_long,), 'hair_ponytail': (hair_ponytail, tie_ponytail),
        'hair_buns': (hair_buns, tie_buns), 'hair_curly': (hair_curly,), 'hair_spiky': (hair_spiky,), 'hair_braids': (hair_braids, tie_braids)}


def build_hair():
    for name, fs in HAIR.items():
        top = node(name)
        for m in ('free', 'band', 'cover', 'helmet'):
            parts = [solid(lambda p: hat_limit(fs[0](p, m), p, m), 'Tint', 2800 if len(fs) == 1 else 2550, .017, head)]
            if len(fs) > 1 and m != 'helmet':
                parts.append(solid(lambda p: fs[1](p, m), 'White', 400, .012, head))
            node(f'{name}_{m}', top, mesh=build_mesh(f'{name}_{m}', parts))


# ---- Sombreros -----------------------------------------------------------------------------------------------
YB = .415   # borde inferior de los sombreros que cubren la coronilla


def dome(p, th, y=YB, lift=0.):
    q = (p[0], np.where(p[1] > .45, .45 + (p[1] - .45) / (1 + lift), p[1]), p[2])
    return smax(head(q) - th, y - p[1], .02)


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
    E = ((.205, .615, .0), (.285, .865, .01), .115, .05, 1.35)
    return [solid(headband, 'TintDark', 700, .013, head), solid(lambda p: ear(q(p), *E)[0], 'Tint', 1100, .012, head),
            solid(lambda p: ear(q(p), *E)[1], 'Pink', 500, .010, head)]


def hat_bunny():
    A = ((-.135, .64, 0), (-.215, 1.12, -.02), .088, .045, 3.)
    B1 = ((.135, .64, 0), (.20, .93, 0), .088, .045, 6.)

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
    shell = lambda p: smax(smax(smax(head(p) - .150, .112 - head(p), .012), -win(p), .02), -.035 - p[1], .02)
    rim = lambda p: smax(np.abs(win(p, .008)) - .022, np.abs(head(p) - .146) - .024, .022)
    collar = lambda p: smax(np.abs(box(p, (0, -.02, 0), (.355, .30, .325), .17)) - .035, np.abs(p[1] + .025) - .038, .025)
    pods = lambda p: cyl((np.abs(p[0]), p[1], p[2]), (.485, .29, -.03), .105, .045, 0, .03)
    dots = lambda p: cyl((np.abs(p[0]), p[1], p[2]), (.525, .29, -.03), .055, .022, 0, .015)
    ant = lambda p: many([cone(p, (.485, .36, -.03), (.50, .74, -.05), .014, .011), cone(p, (.485, .36, -.03), (.487, .42, -.034), .03, .02)], .01)
    bulb = lambda p: ball(p, (.50, .76, -.05), .036)
    stripe = lambda p: smax(smax(head(p) - .163, .128 - head(p), .004), smax(np.abs(p[0]) - .055, .56 - p[1], .01), .008)
    visor = lambda p: smax(np.abs(head(p) - .128) - .005, win(p, .004), .004)
    v = solid(visor, 'Glass', 1000, .010)
    keep = [i for i, f in enumerate(v[1]) if v[2][list(f)].mean(0) @ (head_grad(v[0][list(f)]).mean(0)) > .5]   # solo la cara exterior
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
    E = ((.20, .62, 0), (.265, .83, .01), .072, .045, 1.8)
    base = lambda p: ell(p, (0, .675, .165), (.10, .045, .095))
    locks = lambda k: (lambda p: many([cone(p, u, v, .05, .022) for u, v in k], .02))
    pk = [((-.05, .72, .10), (-.17, .655, .27)), ((-.05, .73, .02), (-.16, .72, -.13))]
    bl = [((.05, .72, .10), (.17, .655, .27)), ((.05, .73, .02), (.16, .72, -.13))]
    return [solid(headband, 'TintDark', 550, .013, head), solid(horn, 'Gold', 900, .009), solid(lambda p: ear(q(p), *E)[0], 'Tint', 500, .012, head),
            solid(lambda p: ear(q(p), *E)[1], 'Pink', 260, .009, head), solid(locks(pk), 'Pink', 300, .014, head), solid(locks(bl), 'Blue', 300, .014, head),
            solid(base, 'White', 160, .014, head)]


# ---- Gafas ---------------------------------------------------------------------------------------------------
GZ = .318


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
    r = glasses(lambda q: L(q[0] - ex, q[1] - ey) - .092)
    s = glasses(lambda q: poly2(q[0], q[1], star_pts((ex + .008, ey), .128, .070)) - .010, y=ey + .04)
    h = glasses(lambda q: poly2(q[0], q[1], heart_pts((ex + .003, ey - .005), .098)) - .004, y=ey + .04)
    lens = lambda q: extr(np.abs(q[0] - .128) - .105, q[1] - (ey - .005), .068, .045)
    # las de sol: rectángulo ancho y opaco con brillo
    d = lens
    g = glasses(d, y=ey + .035, frame_w=.013, lens='Dark', depth=.018)
    glint = lambda p: many([extr(np.abs(p[0] - x + (p[1] - ey) * .55) - w, p[1] - ey, .038, .004) for x, w in ((-.155, .011), (-.125, .005), (.095, .011), (.125, .005))], .001)
    g.append(solid(lambda p: extr(glint(p), p[2] - GZ - .006, .003, .002), 'White', 160, .005))
    for n, parts in (('round', r), ('star', s), ('shades', g), ('heart', h)):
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


def build_accessories():
    reset()
    build_hair()
    for f in (hat_cap, hat_beanie, hat_crown, hat_cat, hat_bunny, hat_wizard, hat_headphones, hat_helmet, hat_pirate, hat_flowers, hat_unicorn):
        node(f.__name__, mesh=build_mesh(f.__name__, f()))
    build_glasses()
    back_wings()
    back_dragon()
    back_cape()
    back_jetpack()
    for f in (back_backpack, back_guitar):
        node(f.__name__, mesh=build_mesh(f.__name__, f()))
    export('accessories')


def export(name):
    for o in bpy.data.objects:
        if o.parent is None:
            t = sum(len(m.data.loop_triangles) for m in [o, *o.children_recursive] if m.type == 'MESH' and (m.data.calc_loop_triangles() or True))
            print(f'  {o.name}: {t} tris')
    os.makedirs(OUT, exist_ok=True)
    f = os.path.join(OUT, name + '.glb')
    bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', export_yup=True, export_apply=False, export_animations=False, export_materials='EXPORT')
    print(f'>> {f}  {os.path.getsize(f) / 1024:.0f} KB')


build_avatar()
build_accessories()
