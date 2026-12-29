"""Vegetação da versão 3D a partir de plantas fotografadas (Poly Haven, CC0).

  tools/blender/blender.exe -b --factory-startup --python tools/art3d/bl_plants.py -- <planta...>
  tools/blender/blender.exe -b --factory-startup --python tools/art3d/bl_plants.py -- montar

Primeiro passo (um processo por planta, podem rodar juntos): lê o modelo original,
com até 2 milhões de triângulos, fotografa os raminhos e a planta inteira (cor sem
luz, com a oclusão entre as folhas) e calcula onde ficam as cartas de folhagem e a
madeira simplificada; grava em cache/plants/. "montar" gera assets/3d/nature/nature.glb.
Os atlas saem de make_textures.py foliage impostors.
"""
import glob
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector

import bl_props
from bl_common import ART, L, OUT, Geo, args, bake_vertex_ao, cycles, export, frame, material, reset, smooth

SRC = os.path.join(ART, "cache", "src", "model")
CACHE = os.path.join(ART, "cache", "plants")

# espécie: modelo, objeto, tamanho final (fator), camada da casca, linha do atlas,
# (grupos de folhas, tamanho da carta, cartas por grupo) por nível, triângulos de madeira
PLANTS = {
    "olive_a": dict(src="island_tree_01", scale=.94, bark="olive_trunk", cells=(0, 1, 2, 3), lods=((105, 1.00, 2), (52, 1.42, 1)), wood=(1300, 260), sprigs=(0, 1), r=.50),
    "olive_b": dict(src="island_tree_02", scale=1.08, bark="olive_trunk2", cells=(0, 1, 2, 3), lods=((105, 1.00, 2), (52, 1.42, 1)), wood=(1300, 260), sprigs=(2, 3), r=.50),
    "oak_a": dict(src="tree_small_02", scale=1.0, bark="oak_trunk", cells=(4, 5, 6, 7), lods=((115, .98, 2), (56, 1.40, 1)), wood=(1100, 240), sprigs=(4, 5), r=.46),
    "oak_b": dict(src="searsia_burchellii", ob="large", scale=1.05, bark="bark", cells=(4, 5, 6, 7), lods=((110, 1.02, 2), (54, 1.45, 1)), wood=(700, 160), sprigs=(6, 7), r=.50),
    "bush_a": dict(src="searsia_lucida", ob="_d_", scale=.86, bark="bark", cells=(8,), lods=((20, .62, 2), (9, .95, 1)), wood=(120, 30), sprigs=(8,), r=.40),
    "bush_b": dict(src="searsia_burchellii", ob="small", scale=.62, bark="bark", cells=(9,), lods=((20, .66, 2), (9, 1.0, 1)), wood=(120, 30), sprigs=(9,), r=.48),
    "bush_c": dict(src="othonna_cerarioides", ob="_c", scale=.62, bark="bark", cells=(10,), lods=((18, .46, 2), (8, .70, 1)), wood=(80, 24), sprigs=(10,), r=.36),
    "bush_d": dict(src="wild_rooibos_bush", ob="_a", scale=1.05, bark="bark", cells=(11,), lods=((14, .44, 2), (7, .66, 1)), wood=(60, 20), sprigs=(11,), r=.30),
}
IMPOSTORS = ["olive_a", "olive_b", "oak_a", "oak_b"]
SHRUBS = ["bush_a", "bush_b", "bush_c", "bush_d"]
# tufos: (modelo, objetos, quantos, escala), largura x altura em metros
TUFTS = {
    "t0": ([("grass_medium_01", ("large", "mid"), 9, 1.25), ("grass_medium_01", ("tall",), 5, .95)], .95),
    "t1": ([("grass_medium_01", ("mid", "tall"), 8, 1.35), ("grass_medium_02", ("_c", "_d"), 4, 1.2)], .95),
    "t2": ([("grass_medium_02", ("_c", "_d", "_e"), 6, 1.05), ("grass_medium_01:dry", ("mid", "large"), 5, 1.2)], .95),
    "t3": ([("grass_medium_02:dry", ("_b", "_c", "_d"), 6, 1.15), ("grass_medium_01:dry", ("tall", "mid"), 6, 1.3)], .95),
    "t4": ([("grass_medium_01", ("mid", "large"), 7, 1.0), ("flower_ursinia", ("_c", "_d", "_e"), 9, 2.3)], .95),
    "t5": ([("grass_medium_01", ("mid", "large"), 5, 1.0), ("flower_stinkkruid", ("_c", "_d"), 2, 1.5), ("flower_ursinia", ("_b", "_c", "_d"), 8, 1.9)], .95),
    "t6": ([("grass_medium_01", ("mid",), 6, 1.0), ("flower_heliophila", ("medium",), 2, 1.0)], .95),
    "t7": ([("grass_bermuda_01", ("medium", "seedling", "small"), 90, 1.5), ("grass_medium_02", ("_a", "_b"), 5, .8)], .95),
}


def load(asset, pick=None):
    """Importa e devolve (vértices no eixo do Godot, triângulos, uv por canto, material por face, objeto)."""
    asset, dry = (asset + ":").split(":")[:2]
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=glob.glob(os.path.join(SRC, asset, "*.gltf"))[0])
    obs = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    if pick:
        obs = [o for o in obs if any(p in o.name for p in ((pick,) if isinstance(pick, str) else pick))]
    out = []
    for o in obs:
        me = o.data
        me.calc_loop_triangles()
        n, nt = len(me.vertices), len(me.loop_triangles)
        co, tv, tl, mi = np.empty(n * 3, np.float32), np.empty(nt * 3, np.int32), np.empty(nt * 3, np.int32), np.empty(nt, np.int32)
        me.vertices.foreach_get("co", co)
        me.loop_triangles.foreach_get("vertices", tv)
        me.loop_triangles.foreach_get("loops", tl)
        me.loop_triangles.foreach_get("material_index", mi)
        uv = np.empty(len(me.loops) * 2, np.float32)
        me.uv_layers[0].data.foreach_get("uv", uv)
        m = np.array(o.matrix_world)
        co = co.reshape(-1, 3) @ m[:3, :3].T
        out.append(dict(co=np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1), tri=tv.reshape(-1, 3), uv=uv.reshape(-1, 2)[tl].reshape(-1, 3, 2),
                        mat=mi, mats=[s.material for s in o.material_slots], name=o.name))
    base = os.path.join(SRC, asset)
    for m in {m for d in out for m in d["mats"]}:
        a = os.path.join(base, "alpha.png")
        if not os.path.exists(a) and m.name.split(".")[0].endswith("leaves"):
            a = os.path.join(base, "leaves_alpha.png")
        m["alpha"] = a if os.path.exists(a) else ""
        m["dry"] = os.path.join(base, "dry_diff.png") if dry else ""
        if dry:
            m.name = m.name + "_dry"
    for o in obs:
        o.hide_render = True
    return out


def components(tri, nv):
    """Partes soltas: rótulo por vértice (propagação do menor índice, vetorizada)."""
    lab = np.arange(nv)
    for _ in range(200):
        m = lab[tri].min(1)
        new = lab.copy()
        np.minimum.at(new, tri.ravel(), np.repeat(m, 3))
        new = new[new]
        new = new[new]
        if (new == lab).all():
            break
        lab = new
    return lab


def mesh(d, sel, name):
    """Objeto do Blender só com os triângulos escolhidos."""
    tri = d["tri"][sel]
    used, inv = np.unique(tri, return_inverse=True)
    v = d["co"][used]
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).astype(np.float32).ravel())
    n = len(tri)
    me.loops.add(n * 3)
    me.loops.foreach_set("vertex_index", inv.ravel().astype(np.int32))
    me.polygons.add(n)
    me.polygons.foreach_set("loop_start", np.arange(0, n * 3, 3, dtype=np.int32))
    me.polygons.foreach_set("material_index", d["mat"][sel].astype(np.int32))
    a = me.uv_layers.new(name="UVMap")
    a.data.foreach_set("uv", d["uv"][sel].astype(np.float32).ravel())
    for m in d["mats"]:
        me.materials.append(m)
    me.update(calc_edges=True)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


_done = {}


def flat_material(m, ao, floor):
    """Troca o material por cor pura x oclusão: a luz de verdade vem do jogo."""
    if (m.name, ao) in _done:
        return _done[(m.name, ao)]
    c = m.copy()
    nt = c.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    em, tr, mix, occ, mr, mul = (nt.nodes.new(t) for t in ("ShaderNodeEmission", "ShaderNodeBsdfTransparent", "ShaderNodeMixShader", "ShaderNodeAmbientOcclusion", "ShaderNodeMapRange", "ShaderNodeVectorMath"))
    occ.inputs["Distance"].default_value = ao
    occ.samples = 4
    mr.inputs["To Min"].default_value = floor
    mul.operation = "SCALE"
    col = b.inputs["Base Color"]
    uvn = nt.nodes.new("ShaderNodeUVMap")

    def picture(path, data=False):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(path, check_existing=True)
        if data:
            t.image.colorspace_settings.name = "Non-Color"
        nt.links.new(uvn.outputs[0], t.inputs[0])
        return t.outputs[0]
    if m.get("dry"):
        nt.links.new(picture(m["dry"]), mul.inputs[0])
    elif col.links:
        nt.links.new(col.links[0].from_socket, mul.inputs[0])
    else:
        mul.inputs[0].default_value = col.default_value[:3]
    nt.links.new(occ.outputs["AO"], mr.inputs["Value"])
    nt.links.new(mr.outputs[0], mul.inputs["Scale"])
    nt.links.new(mul.outputs[0], em.inputs[0])
    al = b.inputs["Alpha"]
    if m.get("alpha"):
        nt.links.new(picture(m["alpha"], True), mix.inputs[0])
    elif al.links:
        nt.links.new(al.links[0].from_socket, mix.inputs[0])
    else:
        mix.inputs[0].default_value = 1
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(em.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs[0])
    _done[(m.name, ao)] = c
    return c


def photo(obs, path, center, direction, width, res, ao=.18, floor=.25, samples=48):
    """Foto sem perspectiva de um grupo de objetos (fundo transparente)."""
    sc = cycles(samples)
    sc.cycles.transparent_max_bounces = 64
    sc.cycles.max_bounces = 2
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.color_mode = "RGBA"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = width
    cam.data.clip_end = 100
    d = Vector((direction[0], -direction[2], direction[1])).normalized()
    cam.location = Vector((center[0], -center[2], center[1])) + d * 30
    cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = o not in obs
    for o in obs:
        for i, s in enumerate(o.data.materials):
            o.data.materials[i] = flat_material(s, ao, floor)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)


def kmeans(p, k, seed=1, it=12):
    rng = np.random.default_rng(seed)
    c = p[rng.choice(len(p), k, replace=False)]
    for _ in range(it):
        lab = ((p[:, None] - c[None]) ** 2).sum(-1).argmin(1)
        for i in range(k):
            q = p[lab == i]
            if len(q):
                c[i] = q.mean(0)
    return c, lab


def plant(name):
    P = PLANTS[name]
    reset()
    _done.clear()
    d = load(P["src"], P.get("ob"))[0]
    co = d["co"] * P["scale"]
    # pé da planta na origem
    low = co[co[:, 1] < co[:, 1].min() + .25]
    co -= [np.median(low[:, 0]), max(co[:, 1].min(), -.3), np.median(low[:, 2])]
    if "bush" not in name:  # endireita a árvore: a copa fica sobre o tronco, que é onde está a colisão
        q = np.median(co[(co[:, 1] > np.percentile(co[:, 1], 40))], 0)
        co[:, [0, 2]] -= np.clip(co[:, 1:2], 0, None) * (q[[0, 2]] / q[1] * .72)
    d["co"] = co
    names = [m.name for m in d["mats"]]
    is_leaf = np.isin(d["mat"], [i for i, n in enumerate(names) if n.endswith(("leaves", "twigs"))])
    ctr = co[d["tri"]].mean(1)
    leaf = ctr[is_leaf]
    rng = np.random.default_rng(7)
    pts = leaf[rng.choice(len(leaf), min(16000, len(leaf)), replace=False)].astype(np.float64)
    mid = np.median(pts, 0)
    top = np.percentile(pts, 98, 0) - np.percentile(pts, 2, 0)
    print(name, "copa", np.round(mid, 2), np.round(top, 2), "faces", len(d["tri"]))
    out = {}
    # --- cartas: onde há folhas de verdade
    for lod, (k, size, per) in enumerate(P["lods"]):
        c, lab = kmeans(pts, k, 3 + lod)
        rows = []
        for i in range(k):
            q = pts[lab == i]
            if len(q) < 4:
                continue
            spread = float(np.sqrt(((q - c[i]) ** 2).sum(1).mean()))
            above = ((pts[:, 1] > c[i][1] + .1) & (np.hypot(pts[:, 0] - c[i][0], pts[:, 2] - c[i][2]) < .55)).mean()
            near = (np.linalg.norm(pts - c[i], axis=1) < .55).mean()
            ao = float(np.clip(math.exp(-above * 7.5) * .78 + .22, .22, 1))
            o = (c[i] - mid) / (top * .5)
            for j in range(per):
                rows.append([*c[i], np.clip(size * (.62 + spread * 1.05), size * .72, size * 1.25), ao, *o, j, near])
        out[f"cards{lod}"] = np.array(rows)
    out["mid"], out["top"] = mid, top
    # --- madeira simplificada, com a textura fotografada do tronco
    w = dict(d)
    wood = ~is_leaf
    key = np.unique(np.round(co * 2500).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    tri = key[d["tri"][wood]]
    lab = components(tri, key.max() + 1)[tri[:, 0]]
    fc = ctr[wood]
    ids, lab = np.unique(lab, return_inverse=True)
    lo, hi = np.full((len(ids), 3), 9e9), np.full((len(ids), 3), -9e9)
    np.minimum.at(lo, lab, fc)
    np.maximum.at(hi, lab, fc)
    diag = np.linalg.norm(hi - lo, axis=1)
    keep = diag[lab] > (.9 if "bush" not in name else .35)
    sel = np.nonzero(wood)[0][keep]
    print(name, "madeira", len(sel), "de", wood.sum(), "partes", len(ids))
    for lod, target in enumerate(P["wood"]):
        ob = mesh(w, sel, f"wood{lod}")
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.remove_doubles(threshold=.0006)
        bpy.ops.object.mode_set(mode="OBJECT")
        md = ob.modifiers.new("d", "DECIMATE")
        md.ratio = min(1.0, target / max(1, len(ob.data.polygons)))
        bpy.ops.object.modifier_apply(modifier="d")
        me = ob.data
        me.calc_loop_triangles()
        nt = len(me.loop_triangles)
        v, tv, tl, mi = np.empty(len(me.vertices) * 3, np.float32), np.empty(nt * 3, np.int32), np.empty(nt * 3, np.int32), np.empty(nt, np.int32)
        me.vertices.foreach_get("co", v)
        me.loop_triangles.foreach_get("vertices", tv)
        me.loop_triangles.foreach_get("loops", tl)
        me.loop_triangles.foreach_get("material_index", mi)
        uv = np.empty(len(me.loops) * 2, np.float32)
        me.uv_layers[0].data.foreach_get("uv", uv)
        v = v.reshape(-1, 3)
        out[f"wv{lod}"], out[f"wt{lod}"], out[f"wu{lod}"] = np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1), tv.reshape(-1, 3), uv.reshape(-1, 2)[tl].reshape(-1, 3, 2)
        trunk = [i for i, n in enumerate(names) if not n.endswith(("branches", "leaves", "twigs"))]
        out[f"wm{lod}"] = np.isin(mi, trunk)
        print(name, "madeira nível", lod, nt)
        bpy.data.objects.remove(ob)
    np.savez(os.path.join(CACHE, name + ".npz"), **out)
    # --- fotos dos raminhos: pedaços reais da copa, com borda irregular
    ly = components(d["tri"], len(co))[d["tri"][:, 0]]
    ids, ly = np.unique(ly, return_inverse=True)
    cnt = np.bincount(ly)
    cc = np.stack([np.bincount(ly, ctr[:, k]) / cnt for k in range(3)], 1)
    ext = np.zeros(len(ids))
    np.maximum.at(ext, ly, np.linalg.norm(ctr - cc[ly], axis=1))
    R = P["r"]
    c, lab = kmeans(pts, 26 if "bush" not in name else 5, 9)
    dens = [(np.linalg.norm(pts - q, axis=1) < R * .7).sum() * (1 + .6 * np.linalg.norm((q - mid) / top)) for q in c]
    order = np.argsort(dens)[::-1]
    picked = []
    for i in order:
        if all(np.linalg.norm(c[i] - q) > R * 1.5 for q in picked):
            picked.append(c[i])
        if len(picked) == len(P["sprigs"]):
            break
    while len(picked) < len(P["sprigs"]):
        picked.append(c[order[len(picked)]])
    for cell, q in zip(P["sprigs"], picked):
        rel = cc - q
        a = np.arctan2(rel[:, 1], np.hypot(rel[:, 0], rel[:, 2]) * np.sign(rel[:, 0] + 1e-6))
        lim = R * (.80 + .16 * np.sin(a * 5 + cell) + .10 * np.sin(a * 11 + cell * 2) + .10 * rng.uniform(-1, 1, len(cc)))
        ok = (np.linalg.norm(rel, axis=1) < lim) & (ext < R * 1.0)
        ob = mesh(d, np.nonzero(ok[ly])[0], f"sprig{cell}")
        v = q - mid
        v[1] *= .3
        photo([ob], os.path.join(CACHE, f"sprig_{cell}.png"), q, v / np.linalg.norm(v), R * 2.0, (640, 640), .16, .30)
        bpy.data.objects.remove(ob)
    # --- planta inteira, de dois lados, para o horizonte
    whole = mesh(d, np.arange(len(d["tri"])), "whole")
    span = 5.4 if "bush" not in name else 1.6
    for k, a in enumerate((.3, 1.9)):
        photo([whole], os.path.join(CACHE, f"imp_{name}_{k}.png"), (0, span * .47, 0), (math.sin(a), .10, math.cos(a)), span, (512, 512), .5 if "bush" not in name else .25, .22, 32)
    print("ok", name)


def tufts(names):
    for name in names:
        reset()
        _done.clear()
        rng = np.random.default_rng(int(name[1:]) + 3)
        parts, width = TUFTS[name]
        obs = []
        for asset, pick, n, sc in parts:
            src = load(asset, pick)
            for i in range(n):
                d = dict(src[int(rng.integers(len(src)))])
                a, s = rng.uniform(0, 6.283), sc * rng.uniform(.75, 1.2)
                c, q = math.cos(a), math.sin(a)
                v = d["co"] - [np.median(d["co"][:, 0]), 0, np.median(d["co"][:, 2])]
                r = rng.normal(0, 1, 2) * [width * .20, width * .11]
                r[0] = np.clip(r[0], -width * .33, width * .33)
                d["co"] = np.stack([v[:, 0] * c + v[:, 2] * q, v[:, 1], -v[:, 0] * q + v[:, 2] * c], 1) * s + [r[0], -.005, r[1]]
                obs.append(mesh(d, np.arange(len(d["tri"])), f"{asset}_{i}"))
        photo(obs, os.path.join(CACHE, f"tuft_{name[1:]}.png"), (0, width * .25, 0), (0, .16, 1), width, (1024, 512), .06, .28, 64)
        print("ok", name)


# ---------------------------------------------------------------- montagem

class Leaves(Geo):
    """Cartas de folhagem. UV2 = centro da carta (x, y); COR = (oclusão, variação, centro z, 1):
    o shader encolhe a carta inteira perto da câmera, sem granulado."""

    def __init__(self):
        super().__init__()
        self.nr = []

    def card(self, c, n, size, cell, roll, ctr, rad, ao, var, bend=.16):
        n = n / np.linalg.norm(n)
        up = np.array([0, 1.0, 0])
        r = np.cross(up, n)
        r = r / (np.linalg.norm(r) + 1e-6)
        u = np.cross(n, r)
        ca, sa = math.cos(roll), math.sin(roll)
        r, u = r * ca + u * sa, u * ca - r * sa
        h = size * .5
        u0, v0 = cell % 4 * .25 + .003, cell // 4 * .25 + .003
        u1, v1 = u0 + .244, v0 + .244
        if var > .5:
            u0, u1 = u1, u0
        pts = np.array([c - r * h - u * h - n * bend * size, c - u * h, c + r * h - u * h - n * bend * size,
                        c - r * h + u * h - n * bend * size, c + u * h, c + r * h + u * h - n * bend * size])
        um = (u0 + u1) / 2
        uv = [(u0, v1), (um, v1), (u1, v1), (u0, v0), (um, v0), (u1, v0)]
        k = self.n
        self.v.append(pts)
        nr = (pts - ctr) / rad + n * .35 + [0, .30, 0]
        self.nr.append(nr / np.linalg.norm(nr, axis=1, keepdims=True))
        for f in ((0, 1, 4, 3), (1, 2, 5, 4)):
            self.f.append([i + k for i in f])
            self.flat.append(False)
            for i in f:
                self.uv.append(uv[i])
                self.l2.append((c[0], c[1]))
                self.col.append((ao, var, np.clip((c[2] + 4) / 8, 0, 1), 1))
        self.n += 6

    def to_object(self, name, **kw):
        ob = super().to_object(name, sharp=180)
        n = np.concatenate(self.nr)
        ob.data.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1).tolist())
        return ob


def geometry(name, lod):
    """(madeira, folhas) de uma planta já processada."""
    P, z = PLANTS[name], np.load(os.path.join(CACHE, name + ".npz"))
    wood, leaves = Geo(), Leaves()
    v, t, uv, trunk = z[f"wv{lod}"].astype(np.float64), z[f"wt{lod}"], z[f"wu{lod}"], z[f"wm{lod}"]
    mid, top = z["mid"], z["top"]
    ao = np.clip(smooth(-.05, .5, v[:, 1]) * .5 + .5, 0, 1) * np.where(v[:, 1] > mid[1] - top[1] * .35, .58, 1.0)
    for sel, own in ((trunk, P["bark"] != "bark"), (~trunk, False)):
        if not sel.any():
            continue
        tt = t[sel]
        used, inv = np.unique(tt, return_inverse=True)
        if own:  # UV original do tronco: um vértice por canto
            q = uv[sel].reshape(-1, 2)
            wood.add(v[tt.ravel()], np.arange(len(tt) * 3).reshape(-1, 3).tolist(), P["bark"], uv=np.stack([q[:, 0], 1 - q[:, 1]], 1).tolist(), ao=ao[tt.ravel()], dirt=(1 - smooth(0, .35, v[tt.ravel(), 1])) * .6)
        else:
            wood.add(v[used], inv.reshape(-1, 3).tolist(), "bark", ao=ao[used], uvs=1.0)
    rng = np.random.default_rng(5 + lod)
    for r in z[f"cards{lod}"]:
        c, size, a, o, j = r[:3], r[3], r[4], r[5:8], int(r[8])
        d = o * [1, .55, 1] + rng.normal(size=3) * [.45, .20, .45]
        if j:  # segunda carta do grupo, atravessada
            d = np.array([d[2], d[1] * .6, -d[0]]) + rng.normal(size=3) * .2
        c = c + rng.normal(size=3) * size * .07
        leaves.card(c, d + 1e-3, size * rng.uniform(.9, 1.12), int(rng.choice(P["cells"])), rng.uniform(-.45, .45), mid - [0, top[1] * .22, 0], top * .5, float(np.clip(a * rng.uniform(.9, 1.1), .2, 1)), float(rng.uniform(0, 1)))
    return wood, leaves


def join(wood, leaves, name):
    from bl_common import weld
    a, b = wood.to_object(name + "_w"), leaves.to_object(name)
    weld(a)
    a.data.materials.append(material("surface"))
    b.data.materials.append(material("foliage"))
    bpy.ops.object.select_all(action="DESELECT")
    a.select_set(True)
    b.select_set(True)
    bpy.context.view_layer.objects.active = b
    bpy.ops.object.join()
    b.name = b.data.name = name
    return b


def assemble():
    reset()
    obs = []
    for name in PLANTS:
        for lod in (0, 1):
            w, l = geometry(name, lod)
            obs.append(join(w, l, f"{name}_{lod}"))
            print(f"{name}_{lod}", "tris", w.tris() + l.tris(), "madeira", w.tris())
    rocks = []
    for i in range(3):
        rocks.append(bl_props.rock(30 + i * 7, .62, True).to_object(f"rock_big_{i}"))
        rocks.append(bl_props.rock(61 + i * 5, .33, False).to_object(f"rock_small_{i}"))
    bake_vertex_ao(rocks, 1.0, 16)
    export(obs + rocks, os.path.join(OUT, "nature", "nature.glb"))


if __name__ == "__main__":
    os.makedirs(CACHE, exist_ok=True)
    for a in args():
        if a == "montar":
            assemble()
        elif a.startswith("t") and a[1:].isdigit():
            tufts([a])
        else:
            plant(a)
