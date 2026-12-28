"""Interior 3D de uma casa ou tenda a partir do mapa 2D.

  tools/blender/blender.exe -b --factory-startup --python tools/art3d/bl_room.py -- <mapa> [<mapa> ...]
Grava assets/3d/<pasta>/<pasta>_static.glb e <pasta>.json ("interior": true). Paredes e teto têm só a
face de dentro: a câmera de fora enxerga o cômodo e, pelos olhos do viajante, ele é fechado.
A claridade da porta, das janelas e a sombra dos cantos vão assadas em COLOR.r (a luz indireta).
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

import bl_props as P
import bl_props2 as Q
from bl_common import ART, OUT as ASSETS, Geo, args, bake_vertex_ao, block, export, fbm, reset, smooth, tube, vnoise

ROOMS = {"canaan_tent": "tent_in", "canaan_ezer_house": "ezer_in", "canaan_adina_house": "adina_in"}
OUT = os.environ.get("ART3D_OUT") or ASSETS


def panel(g, o, u, v, w, h, layer, step=.45, holes=(), bend=None, uvs=1.0, **kw):
    """Parede plana em grade: o = canto, u e v = direções; a normal é u x v. holes = (u0, u1, v0, v1)."""
    o, u, v = (np.array(a, float) for a in (o, u, v))
    us = sorted({0.0, w, *[x for q in holes for x in q[:2]], *np.linspace(0, w, max(2, round(w / step)) + 1)})
    vs = sorted({0.0, h, *[x for q in holes for x in q[2:]], *np.linspace(0, h, max(2, round(h / step)) + 1)})
    p = np.array([o + u * a + v * b for b in vs for a in us])
    if bend:
        p = np.array([q + bend(q) for q in p])
    k = len(us)
    f = []
    for j in range(len(vs) - 1):
        for i in range(k - 1):
            a, b = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
            if not any(q[0] < a < q[1] and q[2] < b < q[3] for q in holes):
                f.append((j * k + i, j * k + i + 1, (j + 1) * k + i + 1, (j + 1) * k + i))
    g.add(p, f, layer, uv=[(a * uvs, b * uvs) for b in vs for a in us], **{n: (x(p) if callable(x) else x) for n, x in kw.items()})


def build(name):
    reset()
    folder = ROOMS[name]
    lay = json.load(open(os.path.join(ART, "layout", name + ".json"), encoding="utf8"))
    W, H = lay["size"]
    soft = name == "canaan_tent"
    x0, x1, z0, z1 = 1.0, W - 1.0, 2.96, H - 1.62
    top = 2.35 if soft else 2.75
    door = (W / 2 - 1.0, W / 2 + 1.0)
    g = Geo()
    # chão de terra batida, um pouco gasto no caminho da porta
    dirt = lambda p: np.clip(.30 + fbm(p, .7, 3, 3) * .5 - .25 * np.exp(-((p[:, 0] - W / 2) / 1.2) ** 2), .04, .7)
    panel(g, (x0 - .1, 0, z1 + .9), (1, 0, 0), (0, 0, -1), x1 - x0 + .2, z1 + .9 - z0 + .1, "trail" if soft else "dirt", .5, dirt=dirt)
    glow = [(np.array((W / 2, 1.2, z1 + .2)), 1.0, 3.4)]
    if soft:
        def bend(q):
            return np.array([.05 * math.sin(q[2] * 2.3 + q[1]), 0, .05 * math.sin(q[0] * 2.1 + q[1] * 1.4)]) * min(1, q[1] + .3)
        cl = dict(pal="goat_black", dirt=.2, mask=.2)
        panel(g, (x0, 0, z0), (1, 0, 0), (0, 1, 0), x1 - x0, 1.75, "goathair", bend=bend, **cl)
        panel(g, (x0, 0, z1), (0, 0, -1), (0, 1, 0), z1 - z0, 1.75, "goathair", bend=bend, **{**cl, "pal": "wood_dark"})
        panel(g, (x1, 0, z0), (0, 0, 1), (0, 1, 0), z1 - z0, 1.75, "goathair", bend=bend, **{**cl, "pal": "wood_dark"})
        panel(g, (x1, 0, z1), (-1, 0, 0), (0, 1, 0), x1 - x0, 1.75, "goathair", bend=bend, holes=[(x1 - door[1], x1 - door[0], 0, 1.75)], **cl)
        poles = [(p["x"], p["y"]) for p in lay["props"] if p["id"] == "tent_pole"]

        def roof(q):
            e = min(q[0] - x0, x1 - q[0], q[2] - z0, z1 - q[2])
            peak = max([math.exp(-math.hypot(q[0] - a, q[2] - b) / 2.4) for a, b in poles] or [0])
            return np.array([0, 1.75 + .55 * float(smooth(0, 3.2, e)) + .42 * peak + .02 * math.sin(q[0] * 5), 0])
        n = 7
        for i in range(n):   # panos costurados
            a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
            panel(g, (a, 0, z0), (1, 0, 0), (0, 0, 1), b - a, z1 - z0, "goathair", .5, bend=roof, pal="goat_black" if i % 2 else "wood_dark", dirt=.2, mask=.35)
        for i in range(6):   # frestas claras entre os panos do teto, junto às estacas
            glow.append((np.array((x0 + 2 + i * 2.2, 2.0, (z0 + z1) / 2)), .16, 1.6))
    else:
        worn = lambda p: np.clip(.24 + fbm(p, .8, 4, 3) * .9 + .5 * smooth(.7, 0, p[:, 1]), 0, 1)
        low = lambda p: np.clip(.70 - p[:, 1] * .75, .06, .70)
        rough = lambda q: np.array([float(vnoise([[q[2] * 1.3, q[1] * 1.3, 2]], 1, 5)[0]), 0, float(vnoise([[q[0] * 1.3, q[1] * 1.3, 0]], 1, 5)[0])]) * .035
        kw = dict(layer2="fieldstone", mask=worn, dirt=low, bend=rough)
        panel(g, (x0, 0, z0), (1, 0, 0), (0, 1, 0), x1 - x0, top, "plaster", **kw)
        panel(g, (x0, 0, z1), (0, 0, -1), (0, 1, 0), z1 - z0, top, "plaster", **kw)
        panel(g, (x1, 0, z0), (0, 0, 1), (0, 1, 0), z1 - z0, top, "plaster", **kw)
        panel(g, (x1, 0, z1), (-1, 0, 0), (0, 1, 0), x1 - x0, top, "plaster", holes=[(x1 - door[1] + .25, x1 - door[0] - .25, 0, 2.05)], **kw)
        # teto: varas e palha, com as vigas por baixo (só a face que se vê de dentro)
        panel(g, (x0, top, z0), (1, 0, 0), (0, 0, 1), x1 - x0, z1 - z0, "straw", .8, pal="wood_dark", dirt=.35)
        for i in range(int((x1 - x0) / 1.55)):
            x = x0 + .8 + i * 1.55
            for a, u, w in (((x - .08, top - .16, z0), (1, 0, 0), .16),):
                panel(g, a, u, (0, 0, 1), w, z1 - z0, "wood", 1.2, pal="wood_dark")
        for i in range(int((z1 - z0) / .42)):
            panel(g, (x0, top - .03, z0 + .2 + i * .42), (1, 0, 0), (0, 0, 1), x1 - x0, .07, "wood", 2.4)
        # batentes da porta
        for s in (0, 1):
            block(g, (door[s] + (-.25 if s else .25), 1.02, z1), (.12, 2.05, .14), "wood", rough=.05)
        block(g, (W / 2, 2.12, z1), (1.75, .14, .16), "wood", rough=.05)
    # o claro da porta aberta, lá fora
    panel(g, (door[1] + 1.6, -.02, z1 + .8), (-1, 0, 0), (0, 1, 0), door[1] - door[0] + 3.2, 1.72 if soft else 2.6, "linen", .7, pal="cream")
    count = {}
    for p in lay["props"]:
        i, x, z = p["id"], p["x"], p["y"]
        if i.startswith(("room_", "tent_side", "tent_front", "tent_wall")):
            continue
        k = count[i] = count.get(i, 0) + 1
        if i in ("window_light", "wall_tools", "shelf_pots"):
            z = z0 + .02
        o = P.sacks(k * 3) if i == "sacks" else P.jar(k + 1, 1.05) if i == "jar" else P.basket(.27, .25, ("grain", "fig")[k % 2], k) if i == "basket" else (getattr(Q, i, None) or getattr(P, i))(*(() if i == "firewood" else (k,)))
        g.merge(o, (x, 0, z), k * 1.7 if i in ("jar", "basket", "sacks", "pithos") else 0)
        if i == "window_light":
            glow.append((np.array((x, 1.7, z0 + .5)), .95, 2.1))
        if i == "hearth":
            glow.append((np.array((x, .5, z)), .25, 1.2))
    ob = g.to_object("room")

    def lift(k, x, y, z):
        light = np.full(np.shape(k), .40 if soft else .27)
        for at, e, r in glow:
            light = light + e * .62 / (1 + ((x - at[0]) ** 2 + (y - at[1]) ** 2 + (z - at[2]) ** 2) / (r * r))
        # a própria janela e a porta são claras
        near = np.minimum.reduce([np.hypot(np.hypot(x - at[0], (y - at[1] - .2)), z - at[2]) for at, e, r in glow if e > .5])
        out = (z > z1 + .5) & (y > .05)
        for q in lay["props"]:   # o céu visto pela janela
            if q["id"] == "window_light":
                out = out | ((np.abs(x - q["x"]) < .33) & (y > 1.64) & (y < 2.16) & (z > z0 + .03) & (z < z0 + .045))
        light = np.where(out, .85, light)
        return np.where(out, .85, k * np.clip(light, 0, 1) * np.where(near < .6, 1.15, 1))
    bake_vertex_ao([ob], 1.4, 40, floor=.02, lift=lift)
    path = os.path.join(OUT, folder)
    os.makedirs(path, exist_ok=True)
    export([ob], os.path.join(path, folder + "_static.glb"))
    json.dump({"layout_hash": lay["hash"], "interior": True, "tent": soft, "rect": [0, 0, W, H]}, open(os.path.join(path, folder + ".json"), "w", encoding="utf8", newline="\n"), separators=(",", ":"))
    print("interior", name, g.tris(), "tris")


for n in [a for a in args() if a in ROOMS] or list(ROOMS):
    build(n)
