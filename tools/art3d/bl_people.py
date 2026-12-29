"""Personagens da versão 3D: corpo, roupa, esqueleto e animações.

  tools/blender/blender.exe -b --factory-startup --python tools/art3d/bl_people.py [-- traveler ezer]
Corpo: "Human Base Meshes" da Blender Studio (CC0), reduzido e com as normais do
original. A roupa é construída medindo o corpo por raios (túnica, mangas, faixa,
pano de cabeça, manto, barba, cabelo) e tudo vira uma malha única por personagem:
uma chamada de desenho cada. As cores vêm do jogo (paleta por instância).
Saída: assets/3d/people/<id>.glb com animações idle, walk, run, talk, interact, gather, give, pour e as poses das cenas
(sit, kneel, bow, hand_out, fear).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

from bl_common import ART, L, OUT, args, bake_vertex_ao, export, fbm, material, reset, smooth, vnoise

BUNDLE = os.path.join(ART, "cache", "human", "human-base-meshes-bundle-v1.4.1", "human_base_meshes_bundle.blend")
# partes tingidas pelo jogo (índice na paleta de ActorLook)
P = {n: i for i, n in enumerate(["skin", "tunic", "mantle", "headcloth", "sash", "hair", "leather", "accent", "eye", "iris", "lip", "wood"])}

PEOPLE = {
    "traveler": dict(sex="male", hem=.53, sleeve=.56, head="keffiyeh", beard=0, mantle=False, hair=True, bag=True, seed=1),
    "adina": dict(sex="female", hem=.24, sleeve=.80, head="veil", beard=0, mantle=False, hair=True, seed=2),
    "ezer": dict(sex="male", hem=.28, sleeve=.66, head="keffiyeh", beard=2, mantle=True, hair=True, old=True, seed=3),
    "yaron": dict(sex="male", hem=.22, sleeve=.92, head="turban", beard=1, mantle=True, hair=True, seed=4, girth=1.10),
    "ari": dict(sex="male", hem=.50, sleeve=.46, head="none", beard=0, mantle=False, hair=True, child=True, seed=5),
    "malik": dict(sex="male", hem=.24, sleeve=.80, head="keffiyeh", beard=1, mantle=False, hair=True, seed=6, girth=1.05),
    "ozi": dict(sex="male", hem=.28, sleeve=.74, head="keffiyeh", beard=1, mantle=False, hair=True, bag=True, seed=7),
    "rafi": dict(sex="male", hem=.27, sleeve=.72, head="keffiyeh", beard=2, mantle=False, hair=True, old=True, seed=8),
    "talia": dict(sex="female", hem=.25, sleeve=.76, head="veil", beard=0, mantle=False, hair=True, seed=9, girth=1.05),
    "oren": dict(sex="male", hem=.32, sleeve=.62, head="keffiyeh", beard=1, mantle=False, hair=True, seed=10),
    "naama": dict(sex="female", hem=.27, sleeve=.72, head="veil", beard=0, mantle=False, hair=True, seed=11),
    "lavi": dict(sex="male", hem=.30, sleeve=.70, head="keffiyeh", beard=1, mantle=False, hair=True, bag=True, seed=12, girth=1.08),
    "keren": dict(sex="female", hem=.23, sleeve=.84, head="veil", beard=0, mantle=False, hair=True, old=True, seed=13, girth=1.04),
    # corpos sem pano na cabeça: egípcio de rosto raspado e pastor jovem (as roupas de cada um estão em Actor3D.CAST)
    "hapu": dict(sex="male", hem=.34, sleeve=.48, head="none", beard=0, mantle=False, hair=True, seed=14),
    "shai": dict(sex="male", hem=.40, sleeve=.66, head="none", beard=1, mantle=True, hair=True, seed=15),
}


class Body:
    """Mede a malha original e responde onde fica a superfície."""

    def __init__(self, sex, girth=1.0):
        with bpy.data.libraries.load(BUNDLE) as (src, dst):
            dst.objects = [f"GEO-body_{sex}_realistic"]
        ob = dst.objects[0]
        ob.modifiers.clear()
        me = ob.data
        n = len(me.vertices)
        co = np.empty(n * 3)
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        self.k = co[:, 2].max() / 1.684
        self.f = [list(p.vertices) for p in me.polygons]
        self.co = co
        # braço = o que fica além do maior vão em x, fatia por fatia
        self.arm = np.zeros(n, bool)
        for z in np.arange(.6, 1.42, .02) * self.k:
            idx = np.where((co[:, 2] >= z) & (co[:, 2] < z + .02 * self.k))[0]
            x = np.sort(np.abs(co[idx, 0]))
            if len(x) < 8:
                continue
            g = np.diff(x)
            j = int(np.argmax(g))
            # abaixo do quadril o maior vão pode ser o das pernas: braço só bem afastado do eixo
            if g[j] > .018 and x[j + 1] > (.26 if z < .95 * self.k else .17) * self.k:
                self.arm[idx[np.abs(co[idx, 0]) > (x[j] + x[j + 1]) / 2]] = True
        self.arm |= (np.abs(co[:, 0]) > .178 * self.k + np.maximum(0, 1.34 * self.k - co[:, 2]) * .33) & (co[:, 2] > 1.02 * self.k) & (co[:, 2] < 1.45 * self.k)
        if girth != 1.0:
            w = smooth(.75, .95, co[:, 2]) * smooth(1.42, 1.25, co[:, 2]) * ~self.arm
            co[:, 1] *= 1 + (girth - 1) * 1.6 * w
            co[:, 0] *= 1 + (girth - 1) * w
        self.normals()
        keep = [f for f in self.f if not self.arm[f].any()]
        self.torso = BVHTree.FromPolygons(co.tolist(), keep)
        self.full = BVHTree.FromPolygons(co.tolist(), self.f)
        self.joints()
        self.relax_hands()

    def relax_hands(self):
        """O modelo original tem os dedos abertos e esticados: fecha de leve, como mão em repouso."""
        W, T = self.J["wrist"], self.J["tip"]
        size = np.linalg.norm(T - W)
        d = (T - W) / size
        side = {s: self.arm & (self.co[:, 0] * s > 0) & (((self.co * [s, 1, 1]) - W) @ d > 0) for s in (1, -1)}
        q = self.co[side[1]] - W
        far = q[(q @ d) > .35 * size]
        flat = far - np.outer(far @ d, d)
        n = np.linalg.svd(flat - flat.mean(0), full_matrices=False)[2][1]   # menor espessura = normal da palma
        n = n - d * (n @ d)
        n = n / np.linalg.norm(n) * (-1 if n[0] > 0 else 1)                  # a palma olha para a coxa
        lat = np.cross(d, n)
        knuckle, total = .50 * size, math.radians(66)
        mid = q[np.abs(q @ d - knuckle) < .012]
        h0, l0 = (mid @ n).mean(), (mid @ lat).mean()
        curve = total / (size - knuckle)
        for s, m in side.items():
            q = self.co[m] * [s, 1, 1] - W
            u, h, l = q @ d, q @ n - h0, q @ lat - l0
            a = np.maximum(u - knuckle, 0) * curve
            l = l * (1 - .34 * np.array([smooth(.30, .75, x) for x in u / size]))
            uu = np.minimum(u, knuckle) + np.sin(a) / curve - h * np.sin(a)
            hh = h0 + (1 - np.cos(a)) / curve + h * np.cos(a)
            self.co[m] = (W + np.outer(uu, d) + np.outer(hh, n) + np.outer(l + l0, lat)) * [s, 1, 1]
        self.normals()
        self.full = BVHTree.FromPolygons(self.co.tolist(), self.f)

    def normals(self):
        co, nr = self.co, np.zeros_like(self.co)
        for f in self.f:
            a = np.cross(co[f[1]] - co[f[0]], co[f[-1]] - co[f[0]])
            nr[f] += a
        self.n = nr / (np.linalg.norm(nr, axis=1, keepdims=True) + 1e-12)

    def section(self, z, s=1):
        m = self.arm & (np.abs(self.co[:, 2] - z * self.k) < .018) & (self.co[:, 0] * s > 0)
        return self.co[m].mean(0)

    def joints(self):
        k = self.k
        e, w = self.section(1.115), self.section(.875)
        s = np.array([.172 * k, e[1] * .4 + .004, 1.385 * k])
        tip = self.co[np.argmin(np.where(self.arm & (self.co[:, 0] > 0), self.co[:, 2], 9))]
        J = {"hips": (0, .0, .95 * k), "spine": (0, .0, 1.06 * k), "chest": (0, .01, 1.22 * k), "neck": (0, .015, 1.435 * k), "head": (0, -.012, 1.515 * k), "top": (0, -.012, 1.69 * k)}
        leg = lambda z: self.co[(~self.arm) & (np.abs(self.co[:, 2] - z * k) < .02) & (self.co[:, 0] > .02)].mean(0)
        kn, an = leg(.49), leg(.10)
        J.update({"arm": s, "elbow": e, "wrist": w, "tip": tip, "thigh": (kn[0] * .86, .0, .915 * k), "knee": (kn[0], kn[1] - .004, .49 * k), "ankle": (an[0], an[1] + .0, .085 * k), "toe": (an[0] + .03, -.12, .02)})
        self.J = {a: np.array(b, float) for a, b in J.items()}

    def radius(self, th, z, cy=0.0, full=False, far=.7):
        """Distância do eixo (0, cy) até a pele na direção th (0 = frente, sentido +x)."""
        d = Vector((math.sin(th), -math.cos(th), 0))
        o = Vector((0, cy, z)) + d * far
        h = (self.full if full else self.torso).ray_cast(o, -d, far)
        return far - h[3] if h[0] is not None else None


class Mesh:
    """Acumula a malha do personagem com camada, cor, normal própria e pesos."""

    def __init__(self):
        self.v, self.f, self.uv, self.l, self.p, self.n, self.w, self.mask = [], [], [], [], [], [], [], []
        self.back = {}                                     # vértice do avesso -> vértice da frente

    def add(self, v, f, layer, part, weights, uv=None, n=None, mask=None, double=False):
        o = len(self.v)
        v = np.asarray(v, float)
        self.v += list(v)
        self.w += weights
        self.n += list(n) if n is not None else [None] * len(v)
        self.mask += list(mask) if mask is not None else [0.0] * len(v)
        for q in f:
            q = list(q)
            self.f.append([i + o for i in q])
            self.l.append(L[layer])
            self.p.append(P[part])
            if uv is None:
                p = v[q]
                a = int(np.argmax(np.abs(np.cross(p[1] - p[0], p[-1] - p[0]))))
                c = [(1, 2), (0, 2), (0, 1)][a]
                self.uv += [tuple(v[i][list(c)]) for i in q]
            else:
                self.uv += [tuple(uv[i]) for i in q]
        if double:
            self.add(v - 0, [q[::-1] for q in f], layer, part, weights, uv, None if n is None else -np.asarray(n), mask)


# ---------------------------------------------------------------- pesos

def mixw(*pairs):
    d = {}
    for k, w in pairs:
        if w > .004:
            d[k] = d.get(k, 0) + w
    s = sum(d.values()) or 1
    return {k: w / s for k, w in d.items()}


def w_torso(J, p):
    z = p[2]
    a = smooth(J["spine"][2] - .07, J["spine"][2] + .05, z)
    b = smooth(J["chest"][2] - .07, J["chest"][2] + .06, z)
    c = smooth(J["neck"][2] - .03, J["neck"][2] + .035, z)
    d = smooth(J["head"][2] - .04, J["head"][2] + .012, z)
    return mixw(("hips", 1 - a), ("spine", a * (1 - b)), ("chest", b * (1 - c)), ("neck", c * (1 - d)), ("head", d))


def w_arm(J, p, s, cloth=False):
    S = ".L" if s > 0 else ".R"
    q = np.array([p[0] * s, p[1], p[2]])
    up = J["elbow"] - J["arm"]
    t = np.dot(q - J["arm"], up) / np.dot(up, up)
    fo = J["wrist"] - J["elbow"]
    u = np.dot(q - J["elbow"], fo) / np.dot(fo, fo)
    a = smooth(-.18, .22, t) if not cloth else smooth(-.12, .26, t)
    e = smooth(-.14, .14, u)
    h = smooth(.93, 1.06, u)
    return mixw(("chest", 1 - a), ("arm" + S, a * (1 - e)), ("forearm" + S, a * e * (1 - h)), ("hand" + S, a * h))


def w_leg(J, p):
    s = 1 if p[0] > 0 else -1
    S = ".L" if s > 0 else ".R"
    k = smooth(J["knee"][2] + .06, J["knee"][2] - .06, p[2])
    f = smooth(J["ankle"][2] + .035, J["ankle"][2] - .02, p[2])
    return mixw(("thigh" + S, 1 - k), ("shin" + S, k * (1 - f)), ("foot" + S, f))


def w_skirt(J, p, free=.0):
    """Barra da túnica: segue as duas pernas, com o meio dividido."""
    down = smooth(J["hips"][2] - .02, J["hips"][2] - .34, p[2]) * (1 - free) * .86
    r = smooth(-.13, .13, p[0])
    k = smooth(J["knee"][2] + .10, J["knee"][2] - .16, p[2]) * .60
    return mixw(("hips", 1 - down), ("thigh.L", down * r * (1 - k)), ("thigh.R", down * (1 - r) * (1 - k)), ("shin.L", down * r * k), ("shin.R", down * (1 - r) * k))


# ---------------------------------------------------------------- partes do corpo

def reduce_part(body, keep, tris):
    """Recorta a região e reduz por colapso, com as normais suaves do original."""
    idx = np.where(keep)[0]
    m = -np.ones(len(keep), int)
    m[idx] = np.arange(len(idx))
    f = [[int(m[i]) for i in q] for q in body.f if keep[q].all()]
    me = bpy.data.meshes.new("p")
    me.from_pydata(body.co[idx].tolist(), [], f)
    ob = bpy.data.objects.new("p", me)
    bpy.context.scene.collection.objects.link(ob)
    t = ob.modifiers.new("t", "TRIANGULATE")
    d = ob.modifiers.new("d", "DECIMATE")
    d.ratio = min(1, tris / (sum(len(q) - 2 for q in f)))
    d.use_symmetry = True
    d.symmetry_axis = "X"
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg).to_mesh()
    v = np.empty(len(ev.vertices) * 3)
    ev.vertices.foreach_get("co", v)
    v = v.reshape(-1, 3)
    f = [list(p.vertices) for p in ev.polygons]
    bpy.data.objects.remove(ob)
    nr = []
    for p in v:
        loc, n, i, _ = body.full.find_nearest(Vector(p))
        q = body.f[i]
        w = np.array([1 / (np.linalg.norm(body.co[j] - np.array(loc)) + 1e-5) for j in q])
        a = (body.n[q] * w[:, None]).sum(0)
        nr.append(a / np.linalg.norm(a))
    return v, f, np.array(nr)


def surf(body, x, z, off=.0, back=False):
    """Ponto da pele visto de frente (ou de trás) em (x, z)."""
    y = 1 if back else -1
    h = body.full.ray_cast(Vector((x, y, z)), Vector((0, -y, 0)))
    return np.array(h[0]) + np.array(h[1]) * off


def ring_sheet(m, rows, thetas, fn, layer, part, wfn, closed, uvr=.18, double=False, thick=None):
    """Folha de tecido em volta do corpo: fn(th, i) -> ponto. thetas sem repetir o fim quando fechada."""
    n = len(thetas)
    v, uv, w = [], [], []
    d = np.zeros(n + (1 if closed else 0))
    prev = None
    for i in range(rows):
        ring = [fn(t, i) for t in thetas]
        if closed:
            ring.append(ring[0])
        ring = np.array(ring)
        if prev is not None:
            d += np.linalg.norm(ring - prev, axis=1)
        prev = ring
        for j, p in enumerate(ring):
            v.append(p)
            uv.append((j * (thetas[1] - thetas[0]) * uvr, -d[j]))
            w.append(wfn(p, i / max(1, rows - 1)))
    k = n + (1 if closed else 0)
    f = [(i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j) for i in range(rows - 1) for j in range(k - 1)]
    v = np.array(v)
    # orientação: para fora do eixo do corpo
    a, b, c = v[f[len(f) // 2][0]], v[f[len(f) // 2][1]], v[f[len(f) // 2][2]]
    out = (a + c) / 2
    if np.dot(np.cross(b - a, c - a), [out[0], out[1] + .02, 0]) < 0:
        f = [q[::-1] for q in f]
    nr = smooth_normals(v, f, k if closed else 0, rows)
    m.add(v, f, layer, part, w, uv, nr)
    if double:
        o = len(m.v)
        m.add(v - nr * .007, [q[::-1] for q in f], layer, part, w, uv, -nr, [.55] * len(v))
        m.back.update({o + i: o - len(v) + i for i in range(len(v))})
    return v


def smooth_normals(v, f, wrap=0, rows=0):
    nr = np.zeros_like(v)
    for q in f:
        a = np.cross(v[q[1]] - v[q[0]], v[q[-1]] - v[q[0]])
        for i in q:
            nr[i] += a
    if wrap:
        for i in range(rows):
            s = nr[i * wrap] + nr[i * wrap + wrap - 1]
            nr[i * wrap] = nr[i * wrap + wrap - 1] = s
    return nr / (np.linalg.norm(nr, axis=1, keepdims=True) + 1e-12)


def person(name, c):
    body = Body(c["sex"], c.get("girth", 1.0))
    J, k, co, seed = body.J, body.k, body.co, c["seed"]
    m = Mesh()
    nz = lambda a, b, d, f=1.0, s=0: float(vnoise([[a, b, d]], f, seed * 13 + s)[0])

    # --- pele à mostra
    head = (co[:, 2] > (1.345 + .06 * smooth(.055, .085, np.abs(co[:, 0]))) * k) & ~body.arm & (np.abs(co[:, 0]) < .125)
    v, f, n = reduce_part(body, head, 1450)
    lips = np.exp(-((v[:, 2] - 1.532 * k) / .008) ** 2) * (np.abs(v[:, 0]) < .026) * (v[:, 1] < -.10)
    m.add(v, f, "skin", "skin", [w_torso(J, p) for p in v], n=n, mask=lips * .5)
    cuff = J["elbow"] + (J["wrist"] - J["elbow"]) * (c["sleeve"] * 1.9 - 1.15 if c["sleeve"] > .6 else -.1)
    for s in (1, -1):
        keep = body.arm & (co[:, 0] * s > 0) & (co[:, 2] < cuff[2] + .05)
        v, f, n = reduce_part(body, keep, 440)
        m.add(v, f, "skin", "skin", [w_arm(J, p, s) for p in v], n=n)
        keep = (~body.arm) & (co[:, 2] < c["hem"] * k + .10) & (co[:, 0] * s > 0)
        v, f, n = reduce_part(body, keep, 320)
        m.add(v, f, "skin", "skin", [w_leg(J, p) for p in v], n=n)
        sandal(m, body, s)
    eyes(m, body, c)
    brows(m, body, c)

    # --- túnica: gola, peito, cintura marcada pela faixa e saia com pregas
    waist, hem = 1.03 * k, c["hem"] * k
    zs = list(np.linspace(1.437 * k, 1.36 * k, 4)) + list(np.linspace(1.31 * k, waist + .03, 6)) + [waist] + list(np.linspace(waist - .04, hem, 9))
    th = np.linspace(0, 2 * math.pi, 41)[:-1]
    base = {}
    for z in zs:
        r = np.array([body.radius(t, z) or np.nan for t in th])
        r = np.where(np.isnan(r), np.nanmean(r) if not np.isnan(r).all() else .16, r)
        base[z] = r
    hip = base[zs[11]]
    old = np.zeros(len(th))
    pleats = 9 + seed % 3

    def tunic_r(z, extra=0.0):
        if z > waist - .045:
            r = base[min(base, key=lambda a: abs(a - z))].copy()
            r = np.convolve(np.concatenate([r[-3:], r, r[:3]]), np.ones(7) / 7, "valid") * .55 + r * .45
            loose = .010 + .010 * smooth(waist, waist + .06, z) * smooth(1.36 * k, 1.20 * k, z)
        else:
            t = (waist - z) / (waist - hem)
            ell = np.array([1 / math.sqrt((math.sin(a) / (.195 + .055 * t)) ** 2 + (math.cos(a) / (.140 + .075 * t)) ** 2) for a in th])
            w = float(smooth(-.02, .42, t))
            r = np.maximum(base[waist], hip * .98) * (1 - w) + np.maximum(hip * (1 - .2 * t), ell) * w
            loose = .012 + .012 * t
        return r + loose + extra

    def tunic(tt, i):
        z = zs[i]
        j = int(round(tt / (2 * math.pi) * len(th))) % len(th)
        r = tunic_r(z)[j]
        t = max(0, (waist - z) / (waist - hem))
        fold = math.sin(tt * pleats + 1.6 * math.sin(tt * 2 + seed) + z * 2.2) * (.004 + .024 * t ** .8)
        fold += math.sin(tt * (pleats * 2 + 3) + seed) * .004 * t
        if z > waist:  # rugas diagonais do pano preso pela faixa
            fold += math.sin(tt * 7 + (z - waist) * 26) * .006 * smooth(waist + .26, waist + .02, z)
        r += fold + nz(math.sin(tt) * 2, math.cos(tt) * 2, z * 5) * .005
        if i == len(zs) - 1:
            r -= .004
        dz = nz(math.sin(tt) * 1.5, math.cos(tt) * 1.5, 0, 1, 4) * .018 * t
        if i == 0:
            r = max(.062, r * .86)
            # decote: desce na frente
            dz -= .030 * max(0, math.cos(tt)) ** 2
        return np.array([math.sin(tt) * r, -math.cos(tt) * r, z + dz])
    ring_sheet(m, len(zs), th, tunic, "linen", "tunic", lambda p, t: w_skirt(J, p) if p[2] < J["hips"][2] else w_torso(J, p), True, .2)
    # avesso da barra, para não ver através da saia
    ring_sheet(m, 4, th, lambda tt, i: tunic(tt, len(zs) - 4 + i) * [.985, .985, 1], "linen", "tunic", lambda p, t: w_skirt(J, p), True, .2)
    k0 = len(m.f) - 3 * len(th)
    m.f[k0:] = [q[::-1] for q in m.f[k0:]]
    o = min(min(q) for q in m.f[k0:])
    for i in range(o, len(m.v)):
        m.n[i] = -np.asarray(m.n[i])
        m.mask[i] = .6

    # --- mangas
    for s in (1, -1):
        A, E, W = J["arm"].copy(), J["elbow"], J["wrist"]
        path = [A + [-.050, 0, -.018], A + [-.004, 0, -.008], A + (E - A) * .33, A + (E - A) * .68, E, E + (W - E) * .33, E + (W - E) * .66, W]
        total = np.cumsum([0] + [np.linalg.norm(b - a) for a, b in zip(path[:-1], path[1:])])
        stop = total[-1] * min(.97, c["sleeve"] + .12)
        ts = np.linspace(0, stop, 8)
        rad = np.interp(ts, [0, .06, .22, total[-1]], [.070, .078, .066, .052]) * (1 + .22 * np.linspace(0, 1, 8) ** 2)

        def sleeve(tt, i, s=s, path=path, total=total, ts=ts, rad=rad):
            q = ts[i]
            p = np.array([np.interp(q, total, [a[j] for a in path]) for j in range(3)])
            q2 = np.array([np.interp(min(q + .02, total[-1]), total, [a[j] for a in path]) for j in range(3)])
            q1 = np.array([np.interp(max(q - .02, 0), total, [a[j] for a in path]) for j in range(3)])
            d = (q2 - q1) / np.linalg.norm(q2 - q1)
            a = np.cross([0, 1, 0], d)
            a /= np.linalg.norm(a)
            b = np.cross(d, a)
            dv = a * math.cos(tt) + b * math.sin(tt)
            h = body.full.ray_cast(Vector((p + dv * .16) * [s, 1, 1]), Vector(-dv * [s, 1, 1]), .16)
            skin = .16 - h[3] if h[0] is not None else rad[i] * .75
            r = max(min(skin, .074), .040) + .008 * 1.0 + .020 * (i / 7) ** 1.3 + math.sin(tt * 4 + i * 1.5 + s) * .005 * (i / 7) + nz(math.sin(tt) * 2, i * .9, math.cos(tt) * 2 + s, 1, 7) * .006
            r *= [.70, .88, .97, 1, 1, 1, 1, 1][i]
            p = p + (a * math.cos(tt) + b * math.sin(tt) * .92) * r
            # o pano pende: a boca da manga cai por baixo
            p[2] -= .016 * (i / 7) ** 2 * (1 if math.sin(tt) * b[2] < 0 else 0)
            return p * [s, 1, 1]
        t2 = np.linspace(0, 2 * math.pi, 13)[:-1]
        o = len(m.f)
        fix_tube(m, 8, t2, sleeve, s, J)
    # --- faixa na cintura, com a ponta pendendo
    def sash(tt, i):
        z = waist + [.034, .020, -.002, -.022, -.034][i]
        j = int(round(tt / (2 * math.pi) * len(th))) % len(th)
        r = tunic_r(waist)[j] + [.001, .013, .017, .013, .001][i] + .003 * math.sin(tt * 5 + i * 2.2)
        return np.array([math.sin(tt) * r, -math.cos(tt) * r, z + .008 * math.sin(tt + 1)])
    ring_sheet(m, 5, th[::1], sash, "linen", "sash", lambda p, t: mixw(("hips", .5), ("spine", .5)), True, .2)
    ra = tunic_r(waist)[4] + .022
    strip(m, [np.array([math.sin(.62) * ra + .006 * math.sin(i * 1.7), -math.cos(.62) * (ra + .006 + .012 * i), waist - i * .062]) for i in range(5)], [.030, .034, .036, .038, .040], "sash", lambda p: w_skirt(J, p, .45))

    # --- cabeça
    if c["hair"]:
        hair(m, body, c)
    if c["beard"]:
        beard(m, body, c)
    if c["mantle"]:
        n0 = len(m.v)
        mantle(m, body, c, tunic_r, th)
        push_out(m, n0, ("tunic", "skin"), .020)
    if c["head"] != "none":
        n0 = len(m.v)
        headcloth(m, body, c, tunic_r, th)
        push_out(m, n0, ("tunic", "mantle", "skin", "hair"), .017)
    if c.get("bag"):
        bag(m, body, tunic_r, th)
    return m, body


def push_out(m, n0, inner, gap):
    """Tecido de fora nunca furado pelo de dentro: vértice encoberto sai até a superfície + folga."""
    ids = {P[a] for a in inner}
    f = [q for q, p in zip(m.f, m.p) if p in ids and max(q) < n0]
    tree = BVHTree.FromPolygons([tuple(p) for p in m.v], f)
    for i in range(n0, len(m.v)):
        if i in m.back:            # o avesso acompanha a frente, 7 mm para dentro
            m.v[i] = m.v[m.back[i]] + np.asarray(m.n[i], float) * .007
            continue
        n = np.asarray(m.n[i], float)
        n = n + np.array([0, 0, .25 if n[2] > .2 else 0])
        n /= np.linalg.norm(n) + 1e-9
        p = Vector(m.v[i])
        for _ in range(2):
            h = tree.ray_cast(p - Vector(n) * gap, Vector(n), .07)
            if h[0] is None:
                break
            p = h[0] + Vector(n) * (gap + .001)
        m.v[i] = np.array(p)


def fix_tube(m, rows, th, fn, s, J):
    n0 = len(m.v)
    ring_sheet(m, rows, th, fn, "linen", "tunic", lambda p, t: w_arm(J, p, s, True), True, .075)
    v = np.array(m.v[n0:])
    k = len(th) + 1
    # orientação da manga: para fora do próprio braço, não do corpo
    ctr = v[3 * k:4 * k - 1].mean(0)
    fi = len(m.f) - (rows - 1) * (k - 1)
    q = m.f[fi + 3 * (k - 1)]
    p = np.array([m.v[i] for i in q])
    flip = np.dot(np.cross(p[1] - p[0], p[2] - p[0]), p.mean(0) - ctr) < 0
    if flip:
        m.f[fi:] = [a[::-1] for a in m.f[fi:]]
        L4 = 4
        base = len(m.uv) - (rows - 1) * (k - 1) * L4
        for i in range(base, len(m.uv), L4):
            m.uv[i:i + L4] = m.uv[i:i + L4][::-1]
    nr = smooth_normals(v, [[i - n0 for i in a] for a in m.f[fi:]], k, rows)
    for i, a in enumerate(nr):
        m.n[n0 + i] = a
    # fundo escuro da boca da manga
    last = list(range(n0 + (rows - 1) * k, n0 + rows * k - 1))
    pts = np.array([m.v[i] for i in last])
    c = pts.mean(0)
    inner = c + (pts - c) * .80 + (np.array(m.v[n0 + (rows - 2) * k:n0 + (rows - 1) * k - 1]) - pts) * .7
    vv = np.concatenate([pts, inner])
    kk = len(last)
    fs = [(i, (i + 1) % kk, kk + (i + 1) % kk, kk + i) for i in range(kk)]
    a, b, d = vv[fs[0][0]], vv[fs[0][1]], vv[fs[0][2]]
    if np.dot(np.cross(b - a, d - a), c - a) < 0:
        fs = [q[::-1] for q in fs]
    m.add(vv, fs, "linen", "tunic", [w_arm(J, p, s, True) for p in vv], mask=[.6] * len(vv))


def strip(m, pts, half, part, wfn, layer="linen", side=(1, 0, 0)):
    """Tira de pano com as duas faces."""
    s = np.array(side, float)
    v, uv = [], []
    for i, (p, h) in enumerate(zip(pts, half)):
        v += [p - s * h, p + [0, -.006, 0], p + s * h]
        uv += [(-h, i * .06), (0, i * .06), (h, i * .06)]
    f = [(i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3) for i in range(len(pts) - 1) for j in range(2)]
    v = np.array(v)
    n = smooth_normals(v, f)
    if n[:, 1].mean() > 0:
        f, n = [q[::-1] for q in f], -n
    w = [wfn(p) for p in v]
    m.add(v, f, layer, part, w, uv, n)
    m.add(v + [0, .002, 0], [q[::-1] for q in f], layer, part, w, uv, -n, [.5] * len(v))


def sandal(m, body, s):
    J, co = body.J, body.co
    foot = co[(co[:, 2] < .05) & (co[:, 0] * s > 0) & ~body.arm]
    c = foot[:, :2].mean(0)
    hull = []
    for a in np.linspace(0, 2 * math.pi, 15)[:-1]:
        d = np.array([math.cos(a), math.sin(a)])
        hull.append(c + d * (((foot[:, :2] - c) @ d).max() + .005))
    hull = np.array(hull)
    top, bot = np.c_[hull, np.full(14, .012)], np.c_[hull, np.full(14, -.008)]
    v = np.concatenate([bot, top])
    f = [(i, (i + 1) % 14, 14 + (i + 1) % 14, 14 + i) for i in range(14)] + [tuple(range(14, 28))]
    S = ".L" if s > 0 else ".R"
    m.add(v, f, "goathair", "leather", [{"foot" + S: 1.0}] * 28)
    # tiras sobre o peito do pé e em volta do tornozelo
    an = J["ankle"]
    for z, pitch in ((an[2] + .022, 0), (an[2] - .03, .9)):
        ring = []
        for a in np.linspace(0, 2 * math.pi, 13)[:-1]:
            d = np.array([math.cos(a), math.sin(a), 0])
            o = np.array([an[0] * s, an[1] + (-.02 if pitch else 0), z]) + [0, 0, math.sin(a) * pitch * .045]
            h = body.full.ray_cast(Vector(o + d * .16), Vector(-d), .16)
            ring.append(np.array(h[0]) + d * .004 if h[0] is not None else o + d * .045)
        ring = np.array(ring)
        up = np.array([0, 0, .007])
        c3 = ring.mean(0)
        v = np.concatenate([ring - up, ring + (ring - c3) * .06, ring + up])
        f = [(r * 12 + i, r * 12 + (i + 1) % 12, (r + 1) * 12 + (i + 1) % 12, (r + 1) * 12 + i) for r in range(2) for i in range(12)]
        m.add(v, f, "goathair", "leather", [w_leg(J, p) for p in v])


def eyes(m, body, c):
    for s in (1, -1):
        with bpy.data.libraries.load(BUNDLE) as (src, dst):
            dst.objects = [f"GEO-body_{c['sex']}_realistic.eye.{'L' if s > 0 else 'R'}"]
        e = dst.objects[0]
        q = np.empty(len(e.data.vertices) * 3)
        e.data.vertices.foreach_get("co", q)
        q = q.reshape(-1, 3)
        # posição no espaço do corpo (o vínculo com o pai guarda uma transformação própria)
        ctr = np.array(e.matrix_parent_inverse @ e.matrix_basis @ Vector((q.min(0) + q.max(0)) / 2))
        if abs(ctr[0]) > .1:
            ctr = np.array(e.matrix_basis @ Vector((q.min(0) + q.max(0)) / 2)) - [{"male": -2.2643022537, "female": -1.3400524855}[c["sex"]], 0, 0]
        r = .0122
        v, f, part = [], [], []
        rows = [0, .30, .52, 1.0, 1.55, 2.2]
        for a in rows:
            for b in np.linspace(0, 2 * math.pi, 11)[:-1]:
                v.append(ctr + r * np.array([math.sin(a) * math.cos(b), -math.cos(a), math.sin(a) * math.sin(b)]))
        v = np.array(v)
        n = (v - ctr) / r
        for i in range(len(rows) - 1):
            for j in range(10):
                f.append((i * 10 + j, i * 10 + (j + 1) % 10, (i + 1) * 10 + (j + 1) % 10, (i + 1) * 10 + j))
        w = [{"head": 1.0}] * len(v)
        m.add(v, f[:20], "skin", "iris", w, n=n)
        m.add(v, f[20:], "skin", "eye", w, n=n)
        body.eye = np.array([abs(ctr[0]), ctr[1], ctr[2]])


def brows(m, body, c):
    e = body.eye
    thick = .0042 if c["sex"] == "male" else .0028
    for s in (1, -1):
        v = []
        for i in range(6):
            t = i / 5
            x = s * (e[0] - .017 + .040 * t)
            z = e[2] + .0205 + .0055 * math.sin(t * 2.4) - .003 * t
            h = thick * (1 - .75 * t ** 2)
            for o in (h, 0, -h):
                v.append(surf(body, x, z + o, .0022 if o == 0 else .0004))
        f = [(i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3) for i in range(5) for j in range(2)]
        v = np.array(v)
        a = np.cross(v[f[0][1]] - v[f[0][0]], v[f[0][2]] - v[f[0][0]])
        if a[1] > 0:
            f = [q[::-1] for q in f]
        m.add(v, f, "hair", "hair", [{"head": 1.0}] * len(v))


def head_axis(body):
    h = body.co[(body.co[:, 2] > 1.52 * body.k) & (np.abs(body.co[:, 0]) < .1)]
    return (h[:, 1].min() + .03 + h[:, 1].max()) / 2, h[:, 2].max()


def polar(body, t, phi, c, far=.4):
    """Distância do centro da cabeça até a pele na direção (volta t, elevação phi)."""
    d = Vector((math.sin(t) * math.cos(phi), -math.cos(t) * math.cos(phi), math.sin(phi)))
    h = body.full.ray_cast(Vector(c) + d * far, -d, far)
    return (far - h[3] if h[0] is not None else .10), np.array(d)


def shell(m, body, rows, thetas, off, zfn, layer, part, closed=False, wfn=None, noise=.004, seed=0, double=False, uvr=.10):
    """Casca sobre a cabeça: zfn(th, t) dá a altura, off(th, t) o afastamento da pele."""
    cy, top = head_axis(body)

    c = np.array([0, cy, body.eye[2] + .040])

    def fn(t, i):
        # calota por elevação: do alto (90 graus) até a borda dada por zfn(t, 1)
        q = i / (rows - 1)
        zb = zfn(t, 1)
        lo = math.atan2(zb - c[2], .088)
        phi = math.pi / 2 - (math.pi / 2 - lo) * q
        r, d = polar(body, t, min(phi, 1.5607), c)
        if phi > 1.3:
            r = polar(body, 0, 1.5607, c)[0] * .5 + r * .5
        r = min(r, .118 + .02 * max(0, -math.cos(t) * -1)) if phi < .3 else r
        r += off(t, q) + nz3(d[0] * 4, d[1] * 4, d[2] * 4, seed) * noise
        return c + d * r
    return ring_sheet(m, rows, thetas, fn, layer, part, wfn or (lambda p, t: w_torso(body.J, p)), closed, uvr, double)


def nz3(a, b, c, s=0):
    return float(vnoise([[a, b, c]], 1.0, s)[0])


def hair(m, body, c):
    cy, top = head_axis(body)
    e = body.eye
    full = c["head"] == "none"
    # contorno do cabelo: testa alta, desce pelas têmporas até a nuca
    def low(t):
        a = abs((t + math.pi) % (2 * math.pi) - math.pi)
        if a < .95:
            return e[2] + .062 - .012 * (a / .95) ** 2
        if a < 1.45:
            return e[2] + .050 - (a - .95) / .5 * (.075 if c["sex"] == "male" else .10)
        return e[2] - .025 - smooth(1.45, 2.3, a) * (.065 if c["sex"] == "male" else .13)
    th = np.linspace(0, 2 * math.pi, 27)[:-1]
    shell(m, body, 8, th, lambda t, q: (.013 if full else .003) * (.55 + .45 * math.sin(min(1, (1 - q) * 3) * 1.57)), lambda t, q: top + .001 - (top - low(t)) * q ** 1.25, "hair", "hair", True, noise=.010 if full else .001, seed=c["seed"], uvr=.09)


def beard(m, body, c):
    e, J = body.eye, body.J
    long = c["beard"] == 2
    th = np.linspace(-1.28, 1.28, 17)
    cy, top = head_axis(body)
    v, uv = [], []
    rows = 7
    for i in range(rows):
        q = i / (rows - 1)
        for t in th:
            side = abs(t) / 1.28
            up = e[2] - .050 - .004 * (1 - side) + .042 * smooth(.45, 1.0, side)      # borda de cima: sob o lábio, sobe à costeleta
            dn = e[2] - (.128 if not long else .150) + .055 * side ** 2
            z = up + (dn - up) * q
            zz = max(z, e[2] - .108 + .03 * side)
            r = body.radius(t, zz, cy, True, .4) or .06
            bulge = math.sin(min(1, q * 1.25 + .10) * math.pi) ** .7
            off = .002 + bulge * (.013 if not long else .022) * (1 - .55 * side)
            r = r * (1 - .16 * smooth(.62, 1, q)) + off + nz3(t * 5, z * 60, 1, c["seed"]) * .005 * bulge
            v.append(np.array([math.sin(t) * r, cy - math.cos(t) * r, z]))
            uv.append((t * .09, z))
    # bigode cobre o vão sobre a boca
    k = len(th)
    f = [(a * k + b, a * k + b + 1, (a + 1) * k + b + 1, (a + 1) * k + b) for a in range(rows - 1) for b in range(k - 1)]
    v = np.array(v)
    a = np.cross(v[f[8][1]] - v[f[8][0]], v[f[8][2]] - v[f[8][0]])
    if a[1] > 0:
        f = [q[::-1] for q in f]
    m.add(v, f, "hair", "hair", [{"head": 1.0}] * len(v), uv, smooth_normals(v, f))
    for s in (1, -1):
        w = []
        for i in range(5):
            t = i / 4
            x, z = s * (.002 + .034 * t), e[2] - .0385 - .020 * t ** 1.6
            for o, d in ((.0055, .001), (0, .006), (-.0055, .002)):
                w.append(surf(body, x, z + o * (1 - .4 * t), d))
        w = np.array(w)
        g = [(i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3) for i in range(4) for j in range(2)]
        if np.cross(w[g[0][1]] - w[g[0][0]], w[g[0][2]] - w[g[0][0]])[1] > 0:
            g = [q[::-1] for q in g]
        m.add(w, g, "hair", "hair", [{"head": 1.0}] * len(w))


def headcloth(m, body, c, tunic_r, tth):
    cy, top = head_axis(body)
    e, J, k = body.eye, body.J, body.k
    kind = c["head"]
    band = e[2] + .050
    th = np.linspace(0, 2 * math.pi, 29)[:-1]
    if kind == "turban":
        shell(m, body, 7, th, lambda t, q: .012, lambda t, q: top + .006 - (top - band + .01) * q ** 1.2, "linen", "headcloth", True, seed=3)
        for i in range(3):  # voltas do pano, cruzadas
            zt, tilt = band - .004 + i * .024, .012 * (-1) ** i
            def roll(t, j, zt=zt, tilt=tilt, i=i):
                a = j / 5 * 2 * math.pi
                z0 = zt + tilt * math.cos(t + i) + .012 * (1 - math.cos(t)) * -.8
                r = (body.radius(t, min(z0, top - .03), cy, True, .4) or .08) + .014 + .004 * math.sin(t * 3 + i * 2)
                r += math.cos(a) * .014
                return np.array([math.sin(t) * r, cy - math.cos(t) * r, z0 + math.sin(a) * .0165])
            n0, f0 = len(m.v), len(m.f)
            ring_sheet(m, 6, th, roll, "linen", "headcloth", lambda p, t: {"head": 1.0}, True, .10)
            orient_roll(m, n0, f0, cy, band)
        return
    # pano solto: calota + queda sobre nuca e ombros, aberto no rosto
    open_a = 1.02 if kind == "keffiyeh" else 1.12
    shell(m, body, 7, th, lambda t, q: .0165 + .002 * math.sin(t * 5), lambda t, q: top + .005 - (top - band) * q ** 1.2, "linen", "headcloth", True, seed=5)
    fall = np.linspace(open_a, 2 * math.pi - open_a, 27)
    end = (1.30 if kind == "keffiyeh" else 1.12) * k
    rows = 9

    def drape(t, i):
        q = i / (rows - 1)
        a = abs(t - math.pi) / (math.pi - open_a)          # 0 = nuca, 1 = borda junto ao rosto
        z = band + .004 - (band - end - .10 * a ** 2 * (1 if kind == "keffiyeh" else .4)) * q
        r0 = (body.radius(t, max(z, 1.44 * k), cy, True, .4) or .08) + .012
        neck = smooth(e[2] - .04, 1.45 * k, z)
        r = max(r0, .092 + .012 * math.sin(a * 3)) + neck * (.012 + .02 * (1 - a))
        # pousa nos ombros
        if z < 1.455 * k:
            drop = (1.455 * k - z)
            r += drop * (.95 if a > .25 else .42) * (1 - .35 * a)
        fold = math.sin((t - math.pi) * 6.0 + math.sin(t * 2)) * (.003 + .016 * q)
        r += fold + nz3(math.sin(t) * 2, q * 3, math.cos(t) * 2, c["seed"] + 3) * .008 * q
        if z < 1.42 * k:
            r = max(r, tunic_r(z)[int(round(t / (2 * math.pi) * len(tth))) % len(tth)] + .034 + fold * .5)
        x, y = math.sin(t) * r, cy - math.cos(t) * r
        # nunca atravessa costas e ombros
        h = body.full.ray_cast(Vector((x, y, 1.75)), Vector((0, 0, -1)))
        if h[0] is not None and z < h[0].z + .046 and h[0].z < 1.46 * k:
            z = h[0].z + .046
        return np.array([x, y, z])

    def wd(p, t):
        h = smooth(1.44 * k, 1.50 * k, p[2]) * .85 + .15 * (1 - t)
        return mixw(("head", h), ("neck", (1 - h) * .35), ("chest", (1 - h) * .65))
    ring_sheet(m, rows, fall, drape, "linen", "headcloth", wd, False, .12, True)
    if kind == "keffiyeh":
        for i in range(2):
            def cord(t, j, i=i):
                a = j / 5 * 2 * math.pi
                z0 = band + .004 + i * .013 + .006 * (1 - math.cos(t)) * -1
                r = (body.radius(t, z0, cy, True, .4) or .08) + .016
                return np.array([math.sin(t) * (r + math.cos(a) * .0062), cy - math.cos(t) * (r + math.cos(a) * .0062), z0 + math.sin(a) * .0062])
            n0, f0 = len(m.v), len(m.f)
            ring_sheet(m, 6, th, cord, "goathair", "accent", lambda p, t: {"head": 1.0}, True, .10)
            orient_roll(m, n0, f0, cy, band)
    else:
        def edge(t, j):  # barra tecida na borda do véu
            z = band - .012 + j * .013
            r = (body.radius(t, z, cy, True, .4) or .08) + .0135
            return np.array([math.sin(t) * r, cy - math.cos(t) * r, z])
        ring_sheet(m, 3, np.linspace(-1.12, 1.12, 13), edge, "linen", "accent", lambda p, t: {"head": 1.0}, False, .10)


def orient_roll(m, n0, f0, cy, z0):
    """Rolos em volta da cabeça: normal para fora do próprio rolo."""
    v = np.array(m.v[n0:])
    rows = 6
    k = len(v) // rows
    f = [[i - n0 for i in q] for q in m.f[f0:]]
    ctr = np.array([v[j::k].mean(0) for j in range(k)])
    q = f[0]
    p = v[q]
    if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), p.mean(0) - ctr[q[0] % k]) < 0:
        f = [a[::-1] for a in f]
        m.f[f0:] = [[i + n0 for i in a] for a in f]
    for i in range(len(v)):
        d = v[i] - ctr[i % k]
        m.n[n0 + i] = d / (np.linalg.norm(d) + 1e-9)


def mantle(m, body, c, tunic_r, th):
    """Manto nas costas, preso nos ombros, com pregas que abrem para baixo."""
    J, k = body.J, body.k
    end = (.40 if not c.get("old") else .52) * k
    t0 = 1.18
    ts = np.linspace(t0, 2 * math.pi - t0, 31)
    zs = [1.445, 1.425, 1.39, 1.33, 1.25, 1.12, .98, .82, .66, end / k]

    def fn(t, i):
        z = zs[i] * k
        j = int(round(t / (2 * math.pi) * len(th))) % len(th)
        a = abs(t - math.pi) / (math.pi - t0)
        if i < 3:
            r = [.078, .115, .165][i] + [.0, .030, .040][i] * abs(math.sin(t))
            x, y = math.sin(t) * r, .012 - math.cos(t) * r * .82
            h = body.full.ray_cast(Vector((x, y, 1.75)), Vector((0, 0, -1)))
            return np.array([x, y, max(z, (h[0].z if h[0] is not None and h[0].z < 1.5 * k else z) + .022)])
        q = (i - 3) / (len(zs) - 4)
        r = max(tunic_r(z)[j], .150 + .020 * abs(math.sin(t))) + .030 + .030 * q + (.045 * abs(math.sin(t)) ** 2 * (1 - q * .4))
        r += math.sin((t - math.pi) * 8 + math.sin(t * 3)) * (.006 + .020 * q)
        return np.array([math.sin(t) * r, .012 - math.cos(t) * r, z + .03 * a * q])
    ring_sheet(m, len(zs), ts, fn, "wool" if c.get("old") else "linen", "mantle", lambda p, t: w_torso(J, p) if p[2] > J["hips"][2] else w_skirt(J, p, .55), False, .22, True)


def bag(m, body, tunic_r, th):
    """Alforje a tiracolo do viajante."""
    J, k = body.J, body.k
    pts = []
    for i in range(13):
        q = i / 12
        a = -.35 + q * (math.pi * 2 + .1)
        front = math.cos(a)
        z = 1.20 * k + .215 * k * math.cos(a - .55 - 1.05)
        j = int(round((a % (2 * math.pi)) / (2 * math.pi) * len(th))) % len(th)
        r = tunic_r(min(z, 1.36 * k))[j] + .010
        if z > 1.385 * k:
            r = max(.10, r * .72)
        pts.append(np.array([math.sin(a) * r, -math.cos(a) * r, z + (.012 if z > 1.38 * k else 0)]))
    v, f = [], []
    for i, p in enumerate(pts):
        d = pts[min(i + 1, 12)] - pts[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        o = np.array([p[0], p[1], 0])
        o /= np.linalg.norm(o)
        s = np.cross(d, o)
        for h, e in ((-.017, 0), (0, .005), (.017, 0)):
            v.append(p + s * h + o * e)
    for i in range(12):
        for j in range(2):
            f.append((i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3))
    v = np.array(v)
    if np.dot(np.cross(v[f[0][1]] - v[f[0][0]], v[f[0][2]] - v[f[0][0]]), [v[f[0][0]][0], v[f[0][0]][1], 0]) < 0:
        f = [q[::-1] for q in f]
    m.add(v, f, "goathair", "leather", [w_torso(J, p) for p in v], n=smooth_normals(v, f))
    # bolsa no quadril direito
    c0 = np.array([-.225 * k, .015, .93 * k])
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
    q = np.array([x.co[:] for x in bm.verts])
    f = [[x.index for x in p.verts] for p in bm.faces]
    bm.free()
    q *= 1 - .22 * (np.abs(q[:, [1, 2, 0]]) * 2) ** 3 * [1, .6, .6]
    q = q * [.085, .24, .23]
    q[:, 0] *= 1 + .5 * smooth(.1, -.1, q[:, 2])
    n = smooth_normals(q, f)
    m.add(q + c0, f, "goathair", "leather", [mixw(("hips", .8), ("thigh.R", .2))] * len(q), n=n)
    flap = np.array([[x, y, z] for z, x in ((.118, .02), (.112, -.045), (.05, -.066), (-.01, -.070)) for y in (-.118, 0, .118)])
    ff = [(i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3) for i in range(3) for j in range(2)]
    if np.cross(flap[ff[4][1]] - flap[ff[4][0]], flap[ff[4][2]] - flap[ff[4][0]])[0] > 0:
        ff = [a[::-1] for a in ff]
    m.add(flap + c0, ff, "goathair", "accent", [mixw(("hips", .8), ("thigh.R", .2))] * 12, n=smooth_normals(flap, ff))


# ---------------------------------------------------------------- objeto, esqueleto, animação

BONES = [("hips", None, "hips", "spine"), ("spine", "hips", "spine", "chest"), ("chest", "spine", "chest", "neck"), ("neck", "chest", "neck", "head"), ("head", "neck", "head", "top")]
for S in (".L", ".R"):
    BONES += [("arm" + S, "chest", "arm", "elbow"), ("forearm" + S, "arm" + S, "elbow", "wrist"), ("hand" + S, "forearm" + S, "wrist", "tip"),
              ("thigh" + S, "hips", "thigh", "knee"), ("shin" + S, "thigh" + S, "knee", "ankle"), ("foot" + S, "shin" + S, "ankle", "toe")]


def childlike(p, k):
    """Criança: menor, cabeça proporcionalmente maior, membros mais curtos."""
    p = np.asarray(p, float).copy()
    neck = 1.455 * k
    up = p[..., 2] > neck
    head = np.clip((p[..., 2] - neck) / .05, 0, 1)
    p[..., 2] = np.where(up, neck + (p[..., 2] - neck) * 1.26, p[..., 2])
    s = 1 + .26 * head
    p[..., 0] *= s
    p[..., 1] *= s
    q = p * .70
    q[..., 2] = np.where(p[..., 2] < .9 * k, q[..., 2] * .94, q[..., 2] - .9 * k * .7 * .06)
    return q


def build(name):
    c = PEOPLE[name]
    reset()
    m, body = person(name, c)
    v = np.array(m.v)
    J = {a: b.copy() for a, b in body.J.items()}
    if c.get("child"):
        v = childlike(v, body.k)
        J = {a: childlike(b, body.k) for a, b in J.items()}
    me = bpy.data.meshes.new(name)
    me.from_pydata(v.tolist(), [], m.f)
    uv = me.uv_layers.new(name="UVMap")
    uv.data.foreach_set("uv", np.array([(a, 1 - b) for a, b in m.uv], np.float32).ravel())
    ids = np.array([i for f in m.f for i in f])
    part = np.repeat(m.p, [len(f) for f in m.f])
    lay = np.repeat(m.l, [len(f) for f in m.f])
    u2 = me.uv_layers.new(name="UV2")
    u2.data.foreach_set("uv", np.stack([lay, 1.0 - lay], 1).astype(np.float32).ravel())
    col = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
    mk = np.array(m.mask)[ids]
    col.data.foreach_set("color", np.stack([np.ones(len(ids)), mk, (part + .35) / 255.0, np.zeros(len(ids))], 1).astype(np.float32).ravel())
    me.polygons.foreach_set("use_smooth", [True] * len(m.f))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    vn = np.empty(len(v) * 3)
    me.vertex_normals.foreach_get("vector", vn)
    vn = vn.reshape(-1, 3)
    nr = np.array([vn[i] if a is None else a for i, a in enumerate(m.n)])
    me.normals_split_custom_set_from_vertices(nr.tolist())
    bake_vertex_ao([ob], .35, 40, floor=.22)
    # avesso e dobras internas mais escuros
    a = np.empty(len(ids) * 4, np.float32)
    me.color_attributes["Color"].data.foreach_get("color", a)
    a = a.reshape(-1, 4)
    dark = (mk >= .5) & (part != P["skin"])
    a[dark, 0] *= .55
    eye = np.isin(part, [P['eye'], P['iris']])
    a[eye, 0] = .82
    a[part != P["skin"], 1] = 0
    me.color_attributes["Color"].data.foreach_set("color", a.ravel())
    me.materials.append(material("actor"))
    for i, w in enumerate(m.w):
        for b, x in w.items():
            (ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b)).add([i], x, "REPLACE")
    arm = bpy.data.objects.new("rig", bpy.data.armatures.new("rig"))
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for b, par, h, t in BONES:
        e = arm.data.edit_bones.new(b)
        s = [-1 if b.endswith(".R") else 1, 1, 1]
        e.head, e.tail = J[h] * s, J[t] * s
        if par:
            e.parent = arm.data.edit_bones[par]
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.parent = arm
    ob.modifiers.new("rig", "ARMATURE").object = arm
    animate(arm, J, c)
    print(name, "tris", sum(len(f) - 2 for f in m.f), "verts", len(v))
    export([arm], os.path.join(OUT, "people", name + ".glb"), materials=False, export_animations=True, export_animation_mode="ACTIONS", export_def_bones=False, export_force_sampling=True, export_optimize_animation_size=True, export_skins=True)


X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


class Pose:
    def __init__(self, arm, J):
        self.arm, self.J = arm, J
        self.rest = {b.name: b.matrix_local.to_3x3() for b in arm.data.bones}
        for pb in arm.pose.bones:
            pb.rotation_mode = "QUATERNION"

    def key(self, frame, rot, hips=(0, 0, 0)):
        """rot: osso -> lista de (eixo do mundo, graus), aplicada no referencial do pai."""
        for pb in self.arm.pose.bones:
            q = self.turn(rot.get(pb.name, []))
            r = self.rest[pb.name]
            pb.rotation_quaternion = (r.inverted() @ q.to_matrix() @ r).to_quaternion()
            pb.keyframe_insert("rotation_quaternion", frame=frame)
        pb = self.arm.pose.bones["hips"]
        pb.location = self.rest["hips"].inverted() @ Vector(hips)
        pb.keyframe_insert("location", frame=frame)

    @staticmethod
    def turn(steps):
        """Giro de um osso: lista de (eixo, graus) ou um quaternion já pronto."""
        if isinstance(steps, Quaternion):
            return steps
        q = Quaternion()
        for ax, deg in steps:
            q = Quaternion(ax, math.radians(deg)) @ q
        return q

    def trunk(self, r, hips, point, last="chest"):
        """Onde vai parar um ponto do corpo preso ao tronco, e o giro acumulado até ali."""
        J = self.J
        at, q = Vector(J["hips"]) + Vector(hips), Quaternion()
        prev = Vector(J["hips"])
        for b in ("hips", "spine", "chest", "neck", "head"):
            here = Vector(J[b])
            at = at + q @ (here - prev)
            q = q @ self.turn(r.get(b, []))
            prev = here
            if b == last:
                break
        return at + q @ (Vector(point) - prev), q

    def reach(self, r, hips, S, target, pole=(.45, .30, -1), palm=0.0, bend=0.0):
        """Leva o punho a `target` (mundo; x do lado esquerdo, y para trás): braço e antebraço por
        cinemática inversa. palm = giro do antebraço no próprio eixo; bend = dobra da mão."""
        k = -1 if S == ".R" else 1
        J = {a: Vector((J_[0] * k, J_[1], J_[2])) for a, J_ in self.J.items() if a in ("arm", "elbow", "wrist", "tip")}
        sh, qc = self.trunk(r, hips, J["arm"])
        l1, l2 = (J["elbow"] - J["arm"]).length, (J["wrist"] - J["elbow"]).length
        to = Vector(target) - sh
        d = max(min(to.length, (l1 + l2) * .985), abs(l1 - l2) * 1.05)
        u = to.normalized()
        side = Vector((pole[0] * k, pole[1], pole[2]))
        side = (side - u * side.dot(u)).normalized()
        a = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
        el = sh + u * (l1 * a) + side * (l1 * math.sqrt(max(0, 1 - a * a)))
        wr = sh + u * d
        q1 = (J["elbow"] - J["arm"]).rotation_difference(el - sh)
        q2 = (J["wrist"] - J["elbow"]).rotation_difference(wr - el)
        # sai do giro do braço, para o antebraço não torcer no cotovelo
        fore = q1 @ (J["wrist"] - J["elbow"])
        q2 = fore.rotation_difference(wr - el) @ q1
        ax = (wr - el).normalized()
        q2 = Quaternion(ax, math.radians(palm * .5 * k)) @ q2
        across = (q2 @ Vector((1, 0, 0)))
        q3 = Quaternion(across, math.radians(bend)) @ Quaternion(ax, math.radians(palm * .5 * k)) @ q2
        r["arm" + S] = qc.inverted() @ q1
        r["forearm" + S] = q1.inverted() @ q2
        r["hand" + S] = q2.inverted() @ q3

    def leg(self, S, foot_y, foot_z, hips, pitch=0.0, wide=None, toe=6.0, pelvis=None):
        """Cinemática inversa: coxa, canela e pé para pôr o tornozelo no alvo.
        wide = distância do tornozelo à linha do meio do corpo (o modelo base tem os pés afastados; andando,
        eles pisam quase na mesma linha); toe = graus que a ponta do pé vira para dentro em relação ao
        modelo; pelvis = giro do quadril, que a perna compensa para o pé continuar onde deve."""
        k = -1 if S == ".R" else 1
        J = {a: Vector((self.J[a][0] * k, self.J[a][1], self.J[a][2])) for a in ("thigh", "knee", "ankle")}
        c = Vector(self.J["hips"])
        qh = pelvis or Quaternion()
        hip = c + Vector(hips) + qh @ (J["thigh"] - c)
        x = abs(J["ankle"].x) * .74 if wide is None else wide
        to = Vector((x * k + (hips[0] if wide is None else 0), J["ankle"].y + foot_y, J["ankle"].z + foot_z)) - hip
        l1, l2 = (J["knee"] - J["thigh"]).length, (J["ankle"] - J["knee"]).length
        d = min(to.length, (l1 + l2) * .9995)
        u = to.normalized()
        ahead = Vector((0, -1, 0))                         # o joelho dobra para a frente
        ahead = (ahead - u * ahead.dot(u)).normalized()
        a = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
        knee = u * (l1 * a) + ahead * (l1 * math.sqrt(max(0, 1 - a * a)))
        q1 = (J["knee"] - J["thigh"]).rotation_difference(knee)
        shin = J["ankle"] - J["knee"]
        q2 = (q1 @ shin).rotation_difference(u * d - knee) @ q1
        q3 = Quaternion(X, math.radians(pitch)) @ Quaternion(Z, math.radians(-toe * k))
        return {"thigh" + S: qh.inverted() @ q1, "shin" + S: q1.inverted() @ q2, "foot" + S: q2.inverted() @ q3}


def animate(arm, J, c):
    ps = Pose(arm, J)
    arm.animation_data_create()
    leg = J["thigh"][2] - J["ankle"][2]
    old, fem = bool(c.get("old")), c["sex"] == "female"
    lean = 9 if old else 0
    lower = 13                                             # graus que o braço desce da pose A

    def action(name, frames, fn, loop=True):
        a = bpy.data.actions.new(name)
        arm.animation_data.action = a
        for f in range(frames + 1):
            r, h = fn(f / frames)
            ps.key(f + 1, r, h)
        a.use_fake_user = True

    def arms(sl, sr, bl, br, out=0.0, base=None):
        """s = balanço (graus, + à frente), b = dobra do cotovelo (+ = sentido humano).
        Girar + em X leva para trás o que pende do ombro: por isso o sinal trocado."""
        return {"arm.L": [(Y, lower - out), (X, -sl)], "arm.R": [(Y, -lower + out), (X, -sr)],
                "forearm.L": [(X, -bl)], "forearm.R": [(X, -br)]}

    size = leg / .83

    def gait(D, duty, push, lift, bob, low, swing, elbow, leanf, crouch, wide):
        """Passo com apoio sem deslizar: o pé recua na velocidade do corpo. D = metros por ciclo;
        push/lift = altura do tornozelo ao sair do chão e no recolhimento; low = instante
        (fração do ciclo) em que o quadril está mais baixo: é o que dobra o joelho de apoio."""
        def fn(t):
            hips = [0.014 * math.sin(2 * math.pi * t), 0, -crouch - bob * math.cos(4 * math.pi * (t - low))]
            s = math.cos(2 * math.pi * t)
            r = {"hips": [(Z, 5.5 * s), (Y, 2.4 * math.sin(2 * math.pi * t)), (X, 0)]}
            pelvis = ps.turn(r["hips"])
            for S, ph in ((".L", 0.0), (".R", .5)):
                p = (t + ph) % 1
                half = D * duty / 2
                if p < duty:                               # apoio: calcanhar, pé inteiro, impulso
                    q = p / duty
                    y = -half + 2 * half * q
                    out = smooth(.62, 1.0, q)
                    pitch = -14 * (1 - smooth(0, .16, q)) + 44 * out
                    z = float(push * out + .012 * (1 - smooth(0, .16, q)))
                else:                                      # balanço: o calcanhar sobe atrás, o joelho avança
                    q = (p - duty) / (1 - duty)
                    y = half - 2 * half * (q * q * (3 - 2 * q))
                    z = push * (1 - q) ** 2 + lift * math.sin(math.pi * q ** .66)
                    pitch = 44 * (1 - smooth(0, .62, q)) - 14 * smooth(.62, 1, q)
                r.update(ps.leg(S, y - .02, z, hips, float(pitch), wide * size, 14, pelvis))
            # o tronco compensa o giro do quadril
            r["spine"] = [(X, leanf + lean * .6), (Z, -5.0 * s)]
            r["chest"] = [(Z, -5.5 * s), (X, lean * .6)]
            r["neck"] = [(X, -leanf * .4 - lean * .5), (Z, 3.0 * s)]
            r["head"] = [(X, -leanf * .5 - lean * .3), (Z, 2.0 * s)]
            # braço oposto à perna; dobra mais quando vem à frente
            r.update(arms(-swing * s, swing * s, elbow * (1 - .35 * s), elbow * (1 + .35 * s)))
            # o antebraço dobrado vem para a frente do corpo, não para o lado
            r["forearm.L"].append((Z, -24))
            r["forearm.R"].append((Z, 24))
            return r, hips
        return fn
    D = leg * 1.50
    action("walk", 24, gait(D * (.84 if old else 1), .60, .075 * size, .125 * size, .020 * size, .06, 18 if not old else 10, 11, 2.5, (.024 if not old else .034) * size, .058))
    action("run", 16, gait(leg * 3.0, .36, .10 * size, .34 * size, .035 * size, .20, 32, 66, 10.0, .075 * size, .040))

    def idle(t):
        w = 2 * math.pi * t
        h = [.016 * math.sin(w), .003 * math.sin(w * 2), -.006 + .0022 * math.sin(2 * w)]
        r = {}
        for S, s in ((".L", 1), (".R", -1)):
            r.update(ps.leg(S, -.012 * s, 0, h, wide=J["ankle"][0] * .74))
        b = math.sin(2 * w)
        r["spine"] = [(X, lean + .9 * b), (Y, -1.2 * math.sin(w))]
        r["chest"] = [(X, lean * .5 + 1.1 * b), (Y, .8 * math.sin(w))]
        r["neck"] = [(X, -lean * .9 - 1.0 * b)]
        r["head"] = [(X, -lean * .4), (Z, 6 * math.sin(w + .6)), (Y, 1.2 * math.sin(w * 2 + 1))]
        r.update(arms(2 + 1.4 * b, 1 - 1.4 * b, 7 + 1.5 * b, 9 - 1.5 * b))
        return r, h
    action("idle", 120, idle)

    def talk(t):
        r, h = idle(t)
        w = 2 * math.pi * t
        g = .5 - .5 * math.cos(2 * w)
        g2 = .5 - .5 * math.cos(w)
        r["arm.R"] = [(Y, -lower + 4), (X, -(6 + 16 * g)), (Z, 8 * math.sin(3 * w))]
        r["forearm.R"] = [(X, -(48 + 24 * g + 6 * math.sin(3 * w))), (Z, 12 * math.sin(2 * w))]
        r["hand.R"] = [(X, 10 * math.sin(3 * w)), (Y, 25)]
        r["arm.L"] = [(Y, lower - 2), (X, -(3 + 8 * g2))]
        r["forearm.L"] = [(X, -(20 + 26 * g2))]
        r["head"] = [(X, -lean * .4 + 4 * math.sin(4 * w)), (Z, 5 * math.sin(w * 2)), (Y, 3 * math.sin(w))]
        r["chest"] = [(X, lean * .5), (Z, 4 * math.sin(w))]
        return r, h
    action("talk", 96, talk)

    def interact(t):
        g = float(smooth(0, .38, t) * smooth(1.0, .62, t))
        h = [0, .03 * g, -.05 * g]
        r = {}
        for S, s in ((".L", 1), (".R", -1)):
            r.update(ps.leg(S, (-.10 if s > 0 else .06) * g, 0, h))
        r["spine"] = [(X, lean + 20 * g)]
        r["chest"] = [(X, lean * .5 + 10 * g), (Z, 12 * g)]
        r["neck"] = [(X, -lean * .9 - 4 * g)]
        r["head"] = [(X, -lean * .4 + 2 * g)]
        r.update(arms(2 + 18 * g, 1 + 52 * g, 15 + 14 * g, 18 + 10 * g))
        r["hand.R"] = [(X, 18 * g)]
        return r, h
    action("interact", 30, interact)

    u = J["arm"][2] / 1.40                                 # os alvos das mãos são de um adulto de 1,72 m
    k83 = leg / .83

    def at(x, y, z):
        return Vector((x * u, y * u, z * u))

    def mix(a, b, g):
        return a.lerp(b, float(g))

    def rest_hand(r, h, S):
        """Mão solta ao lado do corpo."""
        k = -1 if S == ".R" else 1
        p, _ = ps.trunk(r, h, Vector((J["arm"][0] * k + .07 * u * k, -.03 * u, J["arm"][2] - .53 * u)))
        return p

    def body(h, spine, chest, neck, head, feet, turn=0.0):
        r = {}
        for S, (y, z, pitch) in zip((".L", ".R"), feet):
            r.update(ps.leg(S, y, z, h, pitch))
        r["spine"] = [(X, lean + spine)]
        r["chest"] = [(X, lean * .5 + chest), (Z, turn)]
        r["neck"] = [(X, -lean * .9 + neck)]
        r["head"] = [(X, -lean * .4 + head)]
        return r

    def kneel(g):
        """Um joelho perto do chão: quadril e pés."""
        return [0, .08 * g * u, -.43 * k83 * g], ((-.24 * g, 0, 0), (.27 * g, .04 * g, 40 * g))

    def gather(t):
        """Abaixa, pega com a mão direita e guarda na bolsa."""
        g = float(smooth(0, .34, t) * smooth(.94, .58, t))
        h, feet = kneel(g)
        r = body(h, 22 * g, 13 * g, -5 * g, 0, feet, 10 * g)
        low = at(-.10, -.46, .09)
        bag = at(-.16, -.20, .98)
        a, b = smooth(.08, .36, t), smooth(.46, .74, t)
        p = mix(mix(rest_hand(r, h, ".R"), low, a), bag, b)
        ps.reach(r, h, ".R", mix(p, rest_hand(r, h, ".R"), smooth(.80, 1, t)), palm=20 * float(a), bend=-14 * float(a))
        knee = at(.13, -.36, .56)
        ps.reach(r, h, ".L", mix(rest_hand(r, h, ".L"), knee, g), palm=10 * g)
        return r, h
    action("gather", 44, gather)

    def give(t):
        """Estende com as duas mãos o que se entrega, ou recebe."""
        g = float(smooth(0, .30, t) * smooth(1, .70, t))
        h = [0, -.02 * g, -.012 * g]
        r = body(h, 6 * g, 5 * g, 0, 2 * g, ((-.08 * g, 0, 0), (.05 * g, 0, 0)))
        for S, k in ((".L", 1), (".R", -1)):
            ps.reach(r, h, S, mix(rest_hand(r, h, S), at(.105 * k, -.47, 1.10), g), palm=-55 * g)
        return r, h
    action("give", 52, give)

    # poses das cenas dirigidas (SceneActor.pose): estados mantidos, em laço, só com a respiração
    def breath(t):
        return math.sin(2 * math.pi * t)

    def sit(t):
        """Sentado no chão, joelhos erguidos e mãos sobre eles."""
        b = breath(t)
        h = [0, .06 * u, -(J["hips"][2] - .17 * k83)]
        r = body(h, 14 + b, 10 + b, -6, 0, ((-.42 * k83, .0, 0), (-.36 * k83, .0, 0)))
        for S, k in ((".L", 1), (".R", -1)):
            ps.reach(r, h, S, at(.15 * k, -.34, .47), (.9, .2, -.6), palm=15, bend=-15)
        return r, h
    action("sit", 60, sit)

    def kneel_down(t):
        """Os dois joelhos no chão, mãos nas coxas, cabeça baixa."""
        b = breath(t)
        h = [0, .02, -.44 * k83]
        r = body(h, 12 + b, 9 + b, 8, 12, ((.40 * k83, .05, 62), (.40 * k83, .05, 62)))
        for S, k in ((".L", 1), (".R", -1)):
            ps.reach(r, h, S, at(.12 * k, -.25, .52), (.9, .3, -.5), palm=20, bend=-10)
        return r, h
    action("kneel", 60, kneel_down)

    def bow(t):
        """Inclinado a fundo, de pé: o rosto para o chão."""
        b = breath(t)
        h = [0, .13 * u, -.05]
        r = body(h, 48 + b, 26 + b, 6, 10, ((-.03, 0, 0), (.03, 0, 0)))
        for S, k in ((".L", 1), (".R", -1)):
            ps.reach(r, h, S, at(.12 * k, -.33, .58), (.8, .3, -.8), palm=20)
        return r, h
    action("bow", 60, bow)

    def hand_out(t):
        """Um braço estendido para a frente e para o alto."""
        b = breath(t)
        h = [0, -.01, -.008]
        r = body(h, -2, -3 + b, -2, -4, ((-.08, 0, 0), (.06, 0, 0)))
        ps.reach(r, h, ".R", at(-.20, -.52, 1.56 + .008 * b), (.6, .1, -1), palm=0, bend=-8)
        ps.reach(r, h, ".L", rest_hand(r, h, ".L"))
        return r, h
    action("hand_out", 60, hand_out)

    def fear(t):
        """Encolhido, um passo atrás, braços diante do rosto."""
        b, q = breath(t), math.sin(10 * math.pi * t)
        h = [.004 * q, .10, -.12 * k83]
        r = body(h, 10, 14 + b, 8, 10, ((-.14, 0, 0), (.26, .02, 18)), 8)
        for S, k in ((".L", 1), (".R", -1)):
            ps.reach(r, h, S, at(.10 * k + .003 * q, -.40 if k > 0 else -.36, 1.48 if k > 0 else 1.40), (1, .1, -.7), palm=-60, bend=20)
        return r, h
    action("fear", 60, fear)

    more = c["seed"] == 1                                  # daqui em diante, só o viajante

    def draw(t):
        """Puxa a corda do poço, mão sobre mão (em laço)."""
        s_ = math.sin(2 * math.pi * t)
        h = [.012 * s_, .01, -.05 + .014 * math.cos(4 * math.pi * t)]
        r = body(h, 7 + 3 * math.cos(4 * math.pi * t), 4, -6, -6, ((-.16, 0, 0), (.16, .015, 12)), 9 * s_)
        for S, k, ph in ((".L", 1, 0), (".R", -1, .5)):
            p = (t + ph) % 1
            if p < .58:                                    # puxa: mão fechada na corda
                q = float(smooth(0, .58, p))
                w = at(.012 * k, -.40 + .05 * q, 1.60 - .56 * q)
            else:                                          # solta e volta a pegar no alto
                q = float(smooth(.58, 1, p))
                w = at((.012 + .13 * math.sin(math.pi * q)) * k, -.35 - .05 * q + .06 * math.sin(math.pi * q), 1.04 + .56 * q)
            ps.reach(r, h, S, w, (.75, .2, -1), palm=0, bend=0)
        return r, h

    def drink(t):
        """Ajoelha, junta água nas mãos e leva à boca."""
        g = float(smooth(0, .22, t) * smooth(1, .84, t))
        up = float(smooth(.40, .56, t) * smooth(.80, .70, t))
        h, feet = kneel(g)
        r = body(h, (30 - 15 * up) * g, (17 - 9 * up) * g, -8 * g + 2 * up, (-2 + 6 * up) * g, feet)
        mouth, _ = ps.trunk(r, h, (0, J["head"][1] - .135 * u, J["head"][2] + .035 * u), "head")
        for S, k in ((".L", 1), (".R", -1)):
            low = at(.045 * k, -.55, .16 + .02 * math.sin(t * 40) * (1 - up))
            top = mouth + at(.045 * k, -.075, -.165)
            p = mix(rest_hand(r, h, S), mix(low, top, up), smooth(.04, .24, t) * smooth(.98, .82, t))
            ps.reach(r, h, S, p, (.9, .1, -1), palm=-80 * g, bend=-10 * g)
        return r, h

    def warm(t):
        """Agachado junto ao fogo, palmas para a brasa (em laço)."""
        w = 2 * math.pi * t
        h, feet = kneel(1.0)
        h = [.010 * math.sin(w), h[1], h[2] + .003 * math.sin(2 * w)]
        r = body(h, 13 + math.sin(2 * w), 8 + math.sin(2 * w), -4, 0, feet, 3 * math.sin(w))
        rub = float(smooth(.52, .60, t) * smooth(.92, .84, t))
        for S, k in ((".L", 1), (".R", -1)):
            open_ = at(.13 * k, -.52, .80 + .012 * math.sin(2 * w + k))
            close = at(.024 * k, -.44 + .035 * k * math.sin(16 * w), .84)
            ps.reach(r, h, S, mix(open_, close, rub), (.8, .1, -1), palm=30 * (1 - rub), bend=-42 * (1 - rub))
        return r, h

    def grind(t):
        """De joelhos, empurra a mó de mão para a frente e puxa (em laço)."""
        q = .5 - .5 * math.cos(2 * math.pi * t)
        h = [0, .02 - .10 * q * u, -.44 * k83]
        r = body(h, 20 + 14 * q, 12 + 8 * q, -8, -4, ((.40 * k83, .05, 62), (.40 * k83, .05, 62)))
        for S, k in ((".L", 1), (".R", -1)):
            ps.reach(r, h, S, at(.095 * k, -.38 - .23 * q, .33 - .03 * q), (.9, .3, -.6), palm=25, bend=-22)
        return r, h

    def work(t):
        """Trabalho à altura da cintura: amassar, girar a roda, passar o fio (em laço)."""
        w = 2 * math.pi * t
        h = [.010 * math.sin(w), .05, -.05]
        r = body(h, 20 + 3 * math.sin(2 * w), 11, -3, 2, ((-.12, 0, 0), (.10, 0, 0)), 5 * math.sin(w))
        for S, k in ((".L", 1), (".R", -1)):
            a = w + (0 if k > 0 else math.pi)
            ps.reach(r, h, S, at((.12 + .035 * math.cos(a)) * k, -.50 - .05 * math.sin(a), .92 + .035 * math.cos(a)), (.8, .2, -1), palm=20, bend=-12)
        return r, h

    def reap(t):
        """A esquerda junta as hastes, a direita passa a foice (em laço)."""
        q = float(smooth(.10, .42, t) * smooth(1, .60, t))
        w = 2 * math.pi * t
        h = [0, .07, -.16 * k83]
        r = body(h, 34, 18, -12, -6, ((-.22, 0, 0), (.20, .03, 24)), -10 + 22 * q)
        ps.reach(r, h, ".L", at(.13 + .05 * math.sin(w), -.56, .52 + .05 * q), (.8, .2, -1), palm=0)
        ps.reach(r, h, ".R", at(-.42 + .44 * q, -.40 - .16 * math.sin(math.pi * q), .36), (.8, .3, -.8), palm=20, bend=0)
        return r, h

    def look(t):
        """Mão em pala sobre os olhos, varrendo o horizonte (em laço)."""
        w = 2 * math.pi * t
        h = [.012 * math.sin(w), 0, -.006]
        r = body(h, 0, -1 + math.sin(2 * w), 0, -2, ((-.03, 0, 0), (.03, 0, 0)), 9 * math.sin(w))
        r["head"].append((Z, 12 * math.sin(w)))
        brow, _ = ps.trunk(r, h, (-.165 * u, J["head"][1] - .135 * u, J["head"][2] + .085 * u), "head")
        ps.reach(r, h, ".R", brow, (1, -.25, -.55), palm=70, bend=0)
        ps.reach(r, h, ".L", rest_hand(r, h, ".L"))
        return r, h
    if more:
        for n, frames, fn in (("draw", 34, draw), ("drink", 92, drink), ("warm", 144, warm), ("grind", 32, grind), ("work", 44, work), ("reap", 42, reap), ("look", 120, look)):
            action(n, frames, fn)

    def pour(t):
        """Despejar um cântaro: ergue com as duas mãos, inclina e devolve (3 s; o jarro é do jogo)."""
        g = float(smooth(0, .17, t) * smooth(1.0, .84, t))
        k = float(smooth(.16, .32, t) * smooth(.86, .72, t))
        h = [0, .025 * g, -.03 * g]
        r = {}
        for S, s in ((".L", 1), (".R", -1)):
            r.update(ps.leg(S, (-.09 if s > 0 else .07) * g, 0, h))
        r["spine"] = [(X, lean + 9 * g + 5 * k)]
        r["chest"] = [(X, lean * .5 + 5 * g)]
        r["neck"] = [(X, -lean * .9 + 4 * g)]
        r["head"] = [(X, -lean * .4 + 8 * g)]
        r.update(arms(2 + 30 * g + 10 * k, 1 + 30 * g + 14 * k, 7 + 38 * g - 8 * k, 9 + 38 * g - 8 * k))
        r["forearm.L"].append((Z, 9 * g))
        r["forearm.R"].append((Z, -9 * g))
        return r, h
    action("pour", 72, pour)
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    # cada ação vira uma trilha, para o exportador levar todas
    for a in bpy.data.actions:
        t = arm.animation_data.nla_tracks.new()
        t.name = a.name
        st = t.strips.new(a.name, 1, a)
        if not st.action_slot and a.slots:
            st.action_slot = a.slots[0]
        t.mute = True


def preview(name, path, shots=None):
    """Foto de revisão: frente, lado, costas e um quadro do passo."""
    from mathutils import Euler
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "VERTEX"
    sc.render.resolution_x, sc.render.resolution_y = 420, 620
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    ob = bpy.data.objects[name]
    arm = bpy.data.objects["rig"]
    col = ob.data.color_attributes.new("prev", "BYTE_COLOR", "CORNER")
    a = np.empty(len(ob.data.loops) * 4, np.float32)
    ob.data.color_attributes["Color"].data.foreach_get("color", a)
    a = a.reshape(-1, 4)
    tint = np.array([(.55, .33, .22), (.36, .28, .19), (.25, .16, .11), (.62, .55, .40), (.10, .17, .30), (.07, .045, .03), (.22, .12, .06), (.45, .14, .08), (.8, .78, .74), (.05, .03, .02), (.4, .15, .12), (.3, .2, .1)])
    q = tint[np.round(a[:, 2] * 255).astype(int)] * a[:, :1]
    col.data.foreach_set("color", np.c_[q, np.ones(len(q))].astype(np.float32).ravel())
    ob.data.color_attributes.active_color = col
    shots = shots or [(0, None, 1, 2.1, .88), (90, None, 1, 2.1, .88), (180, None, 1, 2.1, .88), (35, "walk", 1, 2.1, .88), (90, "walk", 7, 2.1, .88), (90, "run", 5, 2.1, .88), (25, "talk", 30, 2.1, .88), (12, None, 1, .46, 1.56)]
    for i, (ang, act, fr, scale, z) in enumerate(shots):
        arm.animation_data.action = bpy.data.actions[act] if act else None
        if act and bpy.data.actions[act].slots:
            arm.animation_data.action_slot = bpy.data.actions[act].slots[0]
        if not act:
            for pb in arm.pose.bones:
                pb.rotation_quaternion, pb.location = (1, 0, 0, 0), (0, 0, 0)
        sc.frame_set(fr)
        cam.data.ortho_scale = scale
        an = math.radians(ang)
        cam.location = (math.sin(an) * 5, -math.cos(an) * 5, z * (.72 if PEOPLE[name].get("child") else 1))
        cam.rotation_euler = Euler((math.pi / 2, 0, an))
        sc.render.filepath = f"{path}/{name}_{i}.png"
        bpy.ops.render.render(write_still=True)


def strays(name):
    """Vértices que se afastam demais do corpo em algum quadro (peso errado aparece aqui)."""
    ob, arm = bpy.data.objects[name], bpy.data.objects["rig"]
    a = bpy.data.actions["run"]
    arm.animation_data.action = a
    arm.animation_data.action_slot = a.slots[0]
    bpy.context.scene.frame_set(5)
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    for i, (r, q) in enumerate(zip(ob.data.vertices, ev.vertices)):
        w = {ob.vertex_groups[g.group].name: round(g.weight, 2) for g in r.groups}
        if q.co.y > .34 and .4 < q.co.z < 1.2:
            print("solto", i, tuple(round(x, 2) for x in r.co), tuple(round(x, 2) for x in q.co), w)


def gestures(name, path):
    """Folha de revisão dos gestos: cada um em três quadros, de través e de lado."""
    preview(name, path, [(ang, a, max(1, int(f * bpy.data.actions[a].frame_range[1])), 2.0, .85)
            for a in ("sit", "kneel", "bow", "hand_out", "fear", "gather", "give", "draw", "drink", "warm", "grind", "work", "reap", "look") if a in bpy.data.actions for ang in (35, 90) for f in (.15, .42, .65)])


names = [a for a in args() if a in PEOPLE] or list(PEOPLE)
for n in names:
    build(n)
    if "--strays" in args():
        strays(n)
    if "--preview" in args():
        preview(n, args()[args().index("--preview") + 1])
    if "--gestures" in args():
        gestures(n, args()[args().index("--gestures") + 1])
