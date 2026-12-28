"""Geometria comum aos construtores do Blender (cenário, folhagem, personagens).

Tudo é modelado nas coordenadas do Godot (x leste, y cima, z sul, metros) e
convertido só ao criar o objeto. Atributos por vértice lidos pelos shaders:
  UV   metros (o shader divide pelo tamanho real de cada material)
  UV2  (camada A, camada B) do array de materiais
  COR  r = oclusão ambiente, g = mistura A->B (desgaste), b = paleta/255, a = sujeira
"""
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ART = os.path.join(ROOT, "tools", "art3d")
OUT = os.path.join(ROOT, "assets", "3d")

L = {n: i for i, n in enumerate([
    "plaster", "fieldstone", "ashlar", "planks", "wood", "paving", "dirt", "grass", "drygrass", "gravel",
    "linen", "goathair", "straw", "terracotta", "wicker", "bark", "limestone", "wool", "skin", "hair",
    "trail", "karst", "sand", "thin", "olive_trunk", "olive_trunk2", "oak_trunk", "crust"])}
# índices da paleta de tingimento (cores em scripts/view3d/surface_materials.gd)
PAL = {n: i for i, n in enumerate([
    "none", "cream", "madder", "indigo", "goat_black", "char", "wood_dark", "wood_light", "olive", "purple",
    "ochre", "ash", "fruit_red", "papyrus", "green_dye", "water"])}


def args():
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# --------------------------------------------------------------- ruído

def _hash(ix, iy, iz, seed):
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + iz.astype(np.int64) * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF).astype(np.float64) / 32767.5 - 1


def vnoise(p, freq=1.0, seed=0):
    """Ruído de valor em [-1, 1]; p = (n, 3)."""
    q = np.asarray(p, np.float64).reshape(-1, 3) * freq
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    r = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                r = r + w * _hash(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
    return r


def fbm(p, freq=1.0, seed=0, octaves=4):
    r, a, t = 0, 1.0, 0
    for o in range(octaves):
        r = r + vnoise(p, freq * 2 ** o, seed + o * 17) * a
        t += a
        a *= .5
    return r / t


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# --------------------------------------------------------------- acumulador

class Geo:
    """Junta peças com atributos por canto e vira um único objeto."""

    def __init__(self):
        self.v, self.f, self.uv, self.l2, self.col, self.flat = [], [], [], [], [], []
        self.n = 0

    def add(self, verts, faces, layer, layer2=None, pal="none", mask=0.0, dirt=0.0, uv=None, uvs=1.0, rot=0.0,
            double=False, flat=False, ao=1.0, outward=False):
        """uv: None = projeção de caixa em metros; ou lista (por vértice) de (u, v)."""
        if double:  # avesso com vértices próprios: faces gêmeas sobre os mesmos vértices seriam descartadas
            # e afastadas 3 mm, senão uma face escurece a outra no assamento da oclusão
            vv = np.asarray(verts, np.float64).reshape(-1, 3)
            nr = np.zeros_like(vv)
            for f in faces:
                nr[list(f)] += np.cross(vv[f[1]] - vv[f[0]], vv[f[-1]] - vv[f[0]])
            nr /= np.linalg.norm(nr, axis=1, keepdims=True) + 1e-12
            for q, k in ((faces, .003), ([f[::-1] for f in faces], -.003)):
                self.add(vv + nr * k, q, layer, layer2, pal, mask, dirt, uv, uvs, rot, False, flat, ao)
            return self
        v = np.asarray(verts, np.float64).reshape(-1, 3)
        k = len(v)
        if outward:  # peça maciça: garante as faces viradas para fora
            c = v.mean(0)
            if sum(np.dot(np.cross(v[f[1]] - v[f[0]], v[f[-1]] - v[f[0]]), v[list(f)].mean(0) - c) for f in faces) < 0:
                faces = [f[::-1] for f in faces]
        layer = L[layer] if isinstance(layer, str) else layer
        layer2 = layer if layer2 is None else (L[layer2] if isinstance(layer2, str) else layer2)
        mask = np.broadcast_to(np.asarray(mask, np.float64), (k,))
        dirt = np.broadcast_to(np.asarray(dirt, np.float64), (k,))
        ao = np.broadcast_to(np.asarray(ao, np.float64), (k,))
        # +0,35: o importador do Godot trunca a cor de vértice em 8 bits e perderia um índice
        pal = (np.broadcast_to(np.asarray(PAL[pal] if isinstance(pal, str) else pal, np.float64), (k,)) + .35) / 255.0
        ca, sa = math.cos(rot), math.sin(rot)
        self.v.append(v)
        for face in faces:
            face = list(face)
            self.f.append([i + self.n for i in face])
            self.flat.append(flat)
            if uv is None:
                p = v[face]
                nrm = np.cross(p[1] - p[0], p[-1] - p[0])
                a = int(np.argmax(np.abs(nrm)))
                q = p[:, [2, 1]] if a == 0 else (p[:, [0, 2]] if a == 1 else p[:, [0, 1]])
                q = q * uvs
                q = np.stack([q[:, 0] * ca - q[:, 1] * sa, q[:, 0] * sa + q[:, 1] * ca], 1)
            else:
                q = np.asarray([uv[i] for i in face], np.float64) * uvs
            for j, i in enumerate(face):
                self.uv.append((q[j, 0], q[j, 1]))
                self.l2.append((layer, layer2))
                self.col.append((ao[i], mask[i], pal[i], dirt[i]))
        self.n += k
        return self

    def merge(self, o, pos=(0, 0, 0), yaw=0.0, scale=1.0):
        if not o.v:
            return self
        v = np.concatenate(o.v) * scale
        c, s = math.cos(yaw), math.sin(yaw)
        w = np.stack([v[:, 0] * c + v[:, 2] * s, v[:, 1], -v[:, 0] * s + v[:, 2] * c], 1) + np.asarray(pos, np.float64)
        self.v.append(w)
        self.f += [[i + self.n for i in f] for f in o.f]
        self.uv += o.uv
        self.l2 += o.l2
        self.col += o.col
        self.flat += o.flat
        self.n += len(w)
        return self

    def verts(self):
        return np.concatenate(self.v)

    def tris(self):
        return sum(len(f) - 2 for f in self.f)

    def to_object(self, name, sharp=40.0, collection=None):
        v = self.verts()
        me = bpy.data.meshes.new(name)
        me.from_pydata(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).tolist(), [], self.f)
        # Exportação glTF inverte V: guarda 1 - v para o jogo ler metros positivos.
        a = me.uv_layers.new(name="UVMap")
        a.data.foreach_set("uv", np.asarray([(u, 1 - w) for u, w in self.uv], np.float32).ravel())
        b = me.uv_layers.new(name="UV2")
        b.data.foreach_set("uv", np.asarray([(x, 1 - y) for x, y in self.l2], np.float32).ravel())
        c = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
        c.data.foreach_set("color", np.asarray(self.col, np.float32).ravel())
        me.polygons.foreach_set("use_smooth", [not x for x in self.flat])
        me.validate(clean_customdata=False)
        me.set_sharp_from_angle(angle=math.radians(sharp))
        ob = bpy.data.objects.new(name, me)
        (collection or bpy.context.scene.collection).objects.link(ob)
        return ob


# --------------------------------------------------------------- peças

def loft(rings, closed=True, caps=(False, False)):
    """Une anéis de mesmo número de pontos; devolve verts, faces."""
    m = len(rings[0])
    v = np.concatenate([np.asarray(r, np.float64) for r in rings])
    f = []
    for i in range(len(rings) - 1):
        for j in range(m if closed else m - 1):
            a, b = i * m + j, i * m + (j + 1) % m
            f.append((a, b, b + m, a + m))
    if caps[0]:
        f.append(tuple(range(m))[::-1])
    if caps[1]:
        f.append(tuple(range((len(rings) - 1) * m, len(rings) * m)))
    return v, f


def frame(d):
    d = d / (np.linalg.norm(d) + 1e-9)
    up = np.array([0, 1.0, 0]) if abs(d[1]) < .9 else np.array([1.0, 0, 0])
    a = np.cross(up, d)
    a /= np.linalg.norm(a)
    return a, np.cross(d, a)


def tube(g, pts, radii, layer, sides=6, pal="none", caps=True, wobble=0.0, seed=0, uvw=1.0, cap_layer=None, cap_pal=None, **kw):
    """Galho, viga ou corda ao longo de pts, com UV em metros (v ao longo do eixo)."""
    pts = [np.asarray(p, np.float64) for p in pts]
    radii = [radii] * len(pts) if np.isscalar(radii) else radii
    rings, uv, d = [], [], 0.0
    a = None
    for i, p in enumerate(pts):
        t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        if a is None:
            a, b = frame(t)
        else:
            t = t / (np.linalg.norm(t) + 1e-9)
            a = a - t * np.dot(a, t)
            a /= np.linalg.norm(a) + 1e-9
            b = np.cross(t, a)
        if i:
            d += np.linalg.norm(p - pts[i - 1])
        ring = []
        for j in range(sides + 1):
            an = 2 * math.pi * (j % sides) / sides
            r = radii[i]
            if wobble:
                r *= 1 + wobble * float(vnoise([[math.cos(an) * 1.3 + seed, math.sin(an) * 1.3, d * 2.2]], 1.0, seed)[0])
            ring.append(p + a * math.cos(an) * r + b * math.sin(an) * r)
            uv.append((j / sides * max(2 * math.pi * radii[i], .12) * uvw, d))
        rings.append(ring)
    v, f = loft(rings, closed=False)
    g.add(v, f, layer, pal=pal, uv=uv, **kw)
    if caps:
        for ring, rev in ((rings[0], True), (rings[-1], False)):
            c = np.asarray(ring[:-1])
            face = tuple(range(sides))
            kw2 = {k: x for k, x in kw.items() if k not in ("mask", "dirt")}
            g.add(c, [face[::-1] if rev else face], cap_layer or layer, pal=cap_pal or pal, **kw2)
    return g


def lathe(g, prof, layer, segs=16, pos=(0, 0, 0), pal="none", squash=1.0, bumps=0.0, seed=0, **kw):
    """Peça de torno: prof = [(raio, altura), ...]."""
    rings, uv, d = [], [], 0.0
    rmax = max(r for r, _ in prof)
    for i, (r, y) in enumerate(prof):
        if i:
            d += math.hypot(r - prof[i - 1][0], y - prof[i - 1][1])
        ring = []
        for j in range(segs + 1):
            a = 2 * math.pi * (j % segs) / segs
            k = 1 + (bumps * float(vnoise([[math.cos(a) * 1.2 + seed * 3.1, y * 2.5, math.sin(a) * 1.2]], 1.4, seed)[0]) if bumps else 0)
            ring.append((pos[0] + math.cos(a) * r * k, pos[1] + y, pos[2] - math.sin(a) * r * k * squash))
            uv.append((j / segs * 2 * math.pi * rmax, d))
        rings.append(ring)
    v, f = loft(rings, closed=False)
    f = [q for q in f if len({tuple(np.round(v[i], 6)) for i in q}) > 2]
    return g.add(v, f, layer, pal=pal, uv=uv, **kw)


def block(g, c, size, layer, yaw=0.0, seed=0, rough=.12, pal="none", tilt=(0, 0), n=2, **kw):
    """Pedra ou tábua: caixa com cantos gastos e faces irregulares."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(.14, .035 / max(min(size), .05)) if rough < .05 else .13, segments=1, affect="EDGES", profile=.6)
    if n > 1:
        bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .5], cuts=1, use_grid_fill=True)
    v = np.array([x.co[:] for x in bm.verts])
    f = [[x.index for x in p.verts] for p in bm.faces]
    bm.free()
    v = v[:, [0, 2, 1]] * [1, 1, -1]
    if rough:
        v = v + np.stack([vnoise(v + seed * 7.7, 1.7, seed + k) for k in range(3)], 1) * rough * .5
    v = v * np.asarray(size)
    cx, sx, cz, sz = math.cos(tilt[0]), math.sin(tilt[0]), math.cos(tilt[1]), math.sin(tilt[1])
    v = np.stack([v[:, 0], v[:, 1] * cx - v[:, 2] * sx, v[:, 1] * sx + v[:, 2] * cx], 1)
    v = np.stack([v[:, 0] * cz - v[:, 1] * sz, v[:, 0] * sz + v[:, 1] * cz, v[:, 2]], 1)
    c0, s0 = math.cos(yaw), math.sin(yaw)
    w = np.stack([v[:, 0] * c0 + v[:, 2] * s0, v[:, 1], -v[:, 0] * s0 + v[:, 2] * c0], 1) + np.asarray(c)
    # UV da peça antes da rotação e com deslocamento próprio: pedras vizinhas não repetem o desenho.
    uv_off = np.array([seed * .377 % 3, seed * .619 % 3])
    for face in f:
        p = v[face]
        nr = np.abs(np.cross(p[1] - p[0], p[-1] - p[0]))
        a = int(np.argmax(nr))
        q = (p[:, [2, 1]] if a == 0 else (p[:, [0, 2]] if a == 1 else p[:, [0, 1]])) + uv_off
        g.add(w[face], [tuple(range(len(face)))], layer, pal=pal, uv=q, **{k: (x[face] if isinstance(x, np.ndarray) else x) for k, x in kw.items()})
    return g


def weld(ob, dist=1e-4):
    """Funde vértices coincidentes (peças feitas face a face) mantendo UV e cor por canto."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=dist)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.set_sharp_from_angle(angle=math.radians(40))


def stone(g, c, r, layer="limestone", seed=0, squash=(1, .7, 1), sub=2, rough=.35, pal="none", mask=0.0, layer2=None, dirt=0.0):
    """Pedra natural: icosfera facetada por ruído, achatada na base."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    v = np.array([x.co[:] for x in bm.verts])
    f = [[x.index for x in p.verts] for p in bm.faces]
    bm.free()
    rng = np.random.default_rng(seed + 991)
    # cortes por planos: dá faces quebradas de calcário, e não uma bola
    for _ in range(9):
        n = rng.normal(size=3)
        n /= np.linalg.norm(n)
        h = rng.uniform(.62, .92)
        over = np.maximum(v @ n - h, 0)
        v -= over[:, None] * n * .92
    v = v * (1 + fbm(v + seed * 5.3, 1.6, seed, 3)[:, None] * rough * .5)
    v = v * np.asarray(squash) * r
    v[:, 1] = np.maximum(v[:, 1], -r * squash[1] * .45)
    return g.add(v + np.asarray(c), f, layer, layer2, pal=pal, uvs=1.0, rot=seed * .7, mask=mask, dirt=dirt)


def cloth(g, fn, nu, nv, layer="linen", pal="none", stripes=None, uv_size=(1, 1), dirt=0.0, fade=None, soil=None, **kw):
    """Tecido dado por fn(u, v) -> (x, y, z); stripes = lista de cores por faixa em u, ou de
    (cor, largura). fade(u, v) = desbotado do sol; soil(u, v) = poeira."""
    def patch(u0, u1, k, color):
        us, vs = np.linspace(u0, u1, k + 1), np.linspace(0, 1, nv + 1)
        v = [fn(a, b) for b in vs for a in us]
        uv = [(a * uv_size[0], b * uv_size[1]) for b in vs for a in us]
        if fade:
            kw["mask"] = [min(1, max(0, fade(a, b))) for b in vs for a in us]
        dirt_ = [min(1, max(0, soil(a, b))) for b in vs for a in us] if soil else dirt
        f = [(j * (k + 1) + i, j * (k + 1) + i + 1, (j + 1) * (k + 1) + i + 1, (j + 1) * (k + 1) + i) for j in range(nv) for i in range(k)]
        g.add(v, f, layer, pal=color, uv=uv, double=True, dirt=dirt_, **kw)
    if stripes:
        if isinstance(stripes[0], str):
            stripes = [(c, 1) for c in stripes]
        t, total = 0.0, sum(w for _, w in stripes)
        for c, w in stripes:
            patch(t / total, (t + w) / total, max(1, round(nu * w / total)), c)
            t += w
    else:
        patch(0, 1, nu, pal)
    return g


# --------------------------------------------------------------- bake e exportação

def cycles(samples=16):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
    return sc


def _bake(ob, kind, samples, filt=None):
    """Um passe do Cycles gravado por canto; devolve só o canal vermelho."""
    me = ob.data
    t = me.color_attributes.new("BK", "FLOAT_COLOR", "CORNER")
    me.color_attributes.active_color = t
    bpy.context.scene.cycles.samples = samples
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type=kind, target="VERTEX_COLORS", **({"pass_filter": filt} if filt else {}))
    a = np.empty(len(me.loops) * 4, np.float32)
    me.color_attributes["BK"].data.foreach_get("color", a)
    me.color_attributes.remove(me.color_attributes["BK"])
    me.color_attributes.active_color = me.color_attributes["Color"]
    return np.nan_to_num(a.reshape(-1, 4)[:, 0])


def _even(ob, k):
    """Média entre cantos no mesmo ponto e com a mesma direção: tira o granulado do assamento."""
    me = ob.data
    n = len(me.loops)
    vi, co, nr = np.empty(n, np.int32), np.empty(len(me.vertices) * 3, np.float32), np.empty(n * 3, np.float32)
    me.loops.foreach_get("vertex_index", vi)
    me.vertices.foreach_get("co", co)
    me.corner_normals.foreach_get("vector", nr)
    key = np.concatenate([np.round(co.reshape(-1, 3)[vi] * 500), np.round(nr.reshape(-1, 3) * 2.4)], 1).astype(np.int32)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.ravel()
    k = k.reshape(n, -1)
    cnt = np.bincount(inv)
    return np.stack([(np.bincount(inv, k[:, c]) / cnt)[inv] for c in range(k.shape[1])], 1)


def bake_vertex_ao(obs, distance=2.2, samples=48, strength=1.0, floor=.12, sky=False, lift=None):
    """Luz ambiente gravada no canal R da cor de vértice.

    sky=False: oclusão simples (objetos soltos). sky=True: céu branco com dois rebotes entre
    as superfícies, dividido pelo que uma face igual receberia ao ar livre: é a iluminação
    indireta de verdade (o chão claro ilumina o beiral e o fundo da tenda)."""
    sc = cycles(samples)
    sc.world.light_settings.distance = distance
    mat = bpy.data.materials.new("ao")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.42, .42, .42, 1)
    mat.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0
    if sky:
        sc.world.use_nodes = True
        sc.world.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
        sc.cycles.max_bounces = sc.cycles.diffuse_bounces = 2
        for o in bpy.data.objects:  # o que só ocupa espaço também rebate luz
            if o.type == "MESH" and not o.data.materials:
                o.data.materials.append(mat)
    for ob in obs:
        me = ob.data
        me.materials.clear()
        me.materials.append(mat)
        n = len(me.loops)
        keep = np.empty(n * 4, np.float32)
        me.color_attributes["Color"].data.foreach_get("color", keep)
        keep = keep.reshape(-1, 4)
        if sky:
            k = _bake(ob, "DIFFUSE", samples, {"DIRECT", "INDIRECT"})
            nr = np.empty(n * 3, np.float32)
            me.corner_normals.foreach_get("vector", nr)
            up = nr.reshape(-1, 3)[:, 2] * .5 + .5
            k = _even(ob, np.clip(k / (up + (1 - up) * .42), 0, 1.15))[:, 0]
        else:
            k = np.clip(_bake(ob, "AO", samples), 0, 1)
        if lift:
            vi, co = np.empty(n, np.int32), np.empty(len(me.vertices) * 3, np.float32)
            me.loops.foreach_get("vertex_index", vi)
            me.vertices.foreach_get("co", co)
            c = co.reshape(-1, 3)[vi]
            k = lift(k, c[:, 0], c[:, 2], -c[:, 1])
        keep[:, 0] *= floor + (1 - floor) * (1 - strength * (1 - np.clip(k, 0, 1)))
        me.color_attributes["Color"].data.foreach_set("color", np.clip(keep, 0, 1).ravel())
        me.materials.clear()
    if sky:
        sc.world.use_nodes = False


def bake_vertex_sun(obs, suns, samples=10):
    """Sol e lua por vértice, uma fase em cada componente de UV3/UV4 (CUSTOM0 no Godot):
    o quanto cada canto recebe, já com a sombra dos vizinhos. suns = [(x, z, elevação)] x 4."""
    from mathutils import Vector
    sc = cycles(samples)
    lamp = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sc.collection.objects.link(lamp)
    lamp.data.energy = math.pi
    lamp.data.angle = math.radians(1.2)
    mat = bpy.data.materials.new("white")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0
    for ob in obs:
        ob.data.materials.clear()
        ob.data.materials.append(mat)
    res = {ob.name: [] for ob in obs}
    for x, z, el in suns:
        n = math.hypot(x, z)
        e = math.radians(el)
        d = Vector((x / n * math.cos(e), -z / n * math.cos(e), math.sin(e)))
        lamp.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        for ob in obs:
            res[ob.name].append(_bake(ob, "DIFFUSE", samples, {"DIRECT"}))
    bpy.data.objects.remove(lamp)
    for ob in obs:
        k = np.clip(_even(ob, np.stack(res[ob.name], 1)), 0, 1)
        for name, a, b in (("UV3", 0, 1), ("UV4", 2, 3)):
            uv = ob.data.uv_layers.new(name=name)
            uv.data.foreach_set("uv", np.stack([k[:, a], 1 - k[:, b]], 1).astype(np.float32).ravel())
        ob.data.uv_layers.active = ob.data.uv_layers["UVMap"]
        ob.data.materials.clear()


def export(obs, path, materials=True, **kw):
    """GLB com um material nomeado por superfície ("surface", "foliage"...)."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
        for c in ob.children_recursive:
            c.select_set(True)
        if ob.type == "MESH" and materials and not ob.data.materials:
            ob.data.materials.append(material("surface"))
    opts = dict(export_format="GLB", use_selection=True, export_yup=True, export_apply=False, export_normals=True,
                export_tangents=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                export_materials="EXPORT", export_image_format="NONE", export_animations=False, export_extras=False)
    opts.update(kw)
    bpy.ops.export_scene.gltf(filepath=path, **opts)
    print("glb", os.path.relpath(path, ROOT), f"{os.path.getsize(path) / 1024:.0f} KB")


def material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
    return m
