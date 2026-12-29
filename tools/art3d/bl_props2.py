"""Objetos das regiões de Belém, Egito, deserto, Galileia e dos interiores.

Mesmas convenções de bl_props.py (origem = "pés" no mapa 2D, frente para +z). O nome de cada
função é o do objeto no mapa 2D: bl_region.py e bl_loose.py a encontram por ele.
"""
import math

import numpy as np

from bl_common import Geo, block, cloth, fbm, lathe, smooth, stone, tube
from bl_props import R, basket, bowl, camp_mats, drystone, firepit, firewood, house, jar, nz, oven, rock_shelter, sack, sacks, tent

PI2 = 2 * math.pi


def ring(r, n=9, y=0.0, x=0.0, z=0.0, k=1.0):
    return [(x + math.cos(a) * r, y, z + math.sin(a) * r * k) for a in np.linspace(0, PI2, n)]


def box(g, x0, x1, y0, y1, z0, z1, layer="plaster", step=.8, rough=.03, seed=0, top="straw", **kw):
    """Volume de tijolo cru ou reboco: faces em grade, com leve ondulação e base suja."""
    def face(fn, w, h):
        nu, nv = max(1, round(w / step)), max(1, round(h / step))
        v = [fn(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]
        p = np.array(v)
        d = np.clip(.75 - (p[:, 1] - y0) * .9, .06, .75)
        m = np.clip(.30 + fbm(p, .8, seed, 3) * .9 + .4 * smooth(.6, 0, p[:, 1] - y0), 0, 1)
        f = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)]
        q = p + np.stack([fbm(p + 9 * k, .9, seed + k, 2) * rough * (0 if k == 1 else 1) for k in range(3)], 1)
        o = dict(kw)
        lay2 = o.pop("layer2", "fieldstone")
        g.add(q, f, layer, lay2, uv=[(i / nu * w, j / nv * h) for j in range(nv + 1) for i in range(nu + 1)], mask=m if layer == "plaster" else 0, dirt=d, **o)
    w, h, d = x1 - x0, y1 - y0, z1 - z0
    face(lambda u, v: (x0 + u * w, y0 + v * h, z1), w, h)
    face(lambda u, v: (x1 - u * w, y0 + v * h, z0), w, h)
    face(lambda u, v: (x1, y0 + v * h, z1 - u * d), d, h)
    face(lambda u, v: (x0, y0 + v * h, z0 + u * d), d, h)
    g.add([(x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0)], [(0, 1, 2, 3)], layer, dirt=.25, **{k: v for k, v in kw.items() if k != "layer2"})
    return g


def door(g, x, z, w=.9, h=1.9, y=0.0):
    """Vão escuro com porta de tábuas e verga."""
    g.add([(x - w / 2, y, z + .02), (x + w / 2, y, z + .02), (x + w / 2, y + h, z + .02), (x - w / 2, y + h, z + .02)], [(0, 1, 2, 3)], "planks", pal="wood_dark", dirt=.4)
    block(g, (x, y + h + .07, z + .02), (w + .36, .15, .16), "wood", rough=.06)
    for s in (-1, 1):
        block(g, (x + s * (w / 2 + .06), y + h / 2, z + .02), (.12, h, .10), "wood", rough=.05)


# ---------------------------------------------------------------- casas

def house_pillar(k=1):
    """Casa de Belém vista da rua: o corpo da casa da aldeia, com um terraço ao lado."""
    g = house(4.6, 3.2, 2.7 + .12 * (k % 3), 20 + k, windows=((1.5,), (-1.5,))[k % 2], ladder=None, canopy=k % 3 == 0)
    return g


def house_courtyard(k=1):
    g = house(4.8, 3.0, 2.75, 40 + k, door_x=(-.8, .7)[k % 2], windows=((1.6,), (-1.7,))[k % 2], canopy=k % 2 == 0)
    pts = [(-2.4 + t * .6, 1.0) for t in range(4)] + [(1.0 + t * .6, 1.0) for t in range(3)]
    g.merge(drystone(pts[:4], .8, 60 + k)).merge(drystone(pts[4:], .8, 70 + k))
    return g


def basalt_house(k=1):
    """Casa de basalto da margem do lago: pedra escura aparente, telhado de barro e palha."""
    g = Geo()
    w, h, d = 4.4, 2.35, 3.2
    box(g, -w / 2, w / 2, -.4, h, -d, 0, "fieldstone", seed=k * 5, rough=.09, pal="goat_black")
    for i in range(30):  # fiadas salientes: a casa é de pedra, não de reboco
        r = R(k * 40 + i)
        x, y = r.uniform(-w / 2 + .1, w / 2 - .1), r.uniform(.1, h - .2)
        if abs(x - .3) > .75 or y > 2.0:
            block(g, (x, y, .02), (r.uniform(.3, .55), r.uniform(.18, .28), .14), "fieldstone", seed=i + k * 40, rough=.25, pal="goat_black" if i % 3 else "ash", n=1)
    door(g, .3, .0, .85, 1.75)
    cloth(g, lambda u, v: ((u - .5) * (w + .5), h + .10 + .10 * math.sin(math.pi * u) + nz(u * 5, v * 4, k, 1, 3) * .05, .25 - v * (d + .4)), 10, 7, "straw", "wood_light", uv_size=(5, 3.4))
    for i in range(7):
        x = -w / 2 + .3 + i * (w - .6) / 6
        tube(g, [(x, h - .02, -.2), (x, h - .02, .34)], .055, "wood", 6, seed=i, wobble=.1)
    return g


def mudbrick_house(k=1):
    """Casa egípcia de tijolo cru: paredes que afinam para cima, janelas altas e teto plano."""
    g = Geo()
    w, h, d = 4.6, 2.9, 3.4
    box(g, -w / 2, w / 2, -.4, h, -d, 0, seed=80 + k, pal="cream")
    box(g, -w / 2 - .1, w / 2 + .1, h, h + .18, -d - .1, .1, seed=81 + k, pal="cream", step=1.2)
    door(g, (-.8, .8)[k % 2], 0)
    for x in (-1.6, 0, 1.6):
        block(g, (x, 2.35, .0), (.34, .30, .06), "wood", pal="char", rough=.04)
    tube(g, [(w / 2 - .5, 0, .35), (w / 2 - .3, h + .4, -.1)], .035, "wood", 5)
    tube(g, [(w / 2 - .95, 0, .35), (w / 2 - .75, h + .4, -.1)], .035, "wood", 5)
    for i in range(7):
        y = .35 + i * .42
        tube(g, [(w / 2 - 1.0 + y * .065, y, .35 - y * .135), (w / 2 - .42 + y * .065, y, .35 - y * .135)], .022, "wood", 4)
    return g


def prison_house(k=1):
    """Casa do cárcere: muro alto e cego, porta estreita e reforçada."""
    g = Geo()
    box(g, -2.6, 2.6, -.4, 3.5, -4.4, 0, seed=95, pal="wood_light")
    box(g, -2.75, 2.75, 3.5, 3.72, -4.55, .15, seed=96, step=1.3, pal="wood_light")
    door(g, 0, 0, .95, 1.95)
    for y in (.5, 1.1, 1.6):
        block(g, (0, y, .07), (.95, .10, .05), "wood", rough=.05, pal="char")
    for x in (-1.6, 1.6):
        block(g, (x, 2.6, .0), (.45, .20, .06), "wood", pal="char", rough=.04)
    return g


def house_portico(k=1):
    """Casa grande do oficial egípcio: pórtico de colunas pintadas e corpo caiado."""
    g = Geo()
    W, D, H = 11.4, 6.0, 3.6
    box(g, -W / 2, W / 2, -.4, H, -D, -1.9, seed=101, pal="cream")
    box(g, -W / 2 - .15, W / 2 + .15, H, H + .30, -D - .15, .35, seed=102, step=1.5, pal="cream")
    block(g, (0, H - .05, -.80), (W + .26, .14, 2.26), "plaster", rough=.0, pal="cream")   # forro do pórtico
    block(g, (0, H + .34, .28), (W + .4, .12, .20), "ashlar", rough=.02, pal="madder")
    box(g, -W / 2 - .1, W / 2 + .1, -.3, .16, -1.9, .4, "paving", seed=103, step=1.5)
    door(g, 0, -1.9, 1.2, 2.3, .16)
    for x in (-5.1, -3.1, -1.3, 1.3, 3.1, 5.1):
        lathe(g, [(.30, .14), (.31, .28), (.22, .34), (.235, 1.2), (.20, 2.55), (.21, 2.62), (.31, 2.95), (.36, 3.18), (.24, 3.24), (.24, 3.62)], "plaster", 12, (x, 0, .05), pal="cream")
        for y, c in ((2.60, "madder"), (2.70, "indigo"), (2.80, "ochre"), (.36, "indigo")):
            tube(g, ring(.225 if y < 2.75 else .27, 13, y, x, .05), .030, "plaster", 4, pal=c, caps=False)
    for x in (-3, 3):
        block(g, (x, 2.75, -1.88), (.55, .34, .06), "wood", pal="char", rough=.04)
        g.merge(jar(int(x) + 9, 1.1), (x * .75, .16, -1.4))
    return g


def house_on_rock(k=1):
    """Casa sobre a rocha: a gruta embaixo serve de estábulo, a escada sobe por fora."""
    g = Geo()
    for i, (x, z, r) in enumerate(((-1.7, -.9, 1.3), (1.6, -.8, 1.35), (0, -2.2, 1.7), (-2.6, -2.4, 1.4), (2.7, -2.3, 1.4), (-3.0, -1.0, .95), (3.1, -.9, .9))):
        stone(g, (x, .15, z), r, "limestone", seed=330 + i, squash=(1, .82, .85), sub=2, dirt=.15)
    g.add([(-.62, 0, -.05), (.55, 0, -.05), (.50, 1.05, -.12), (0, 1.32, -.14), (-.55, 1.0, -.12)], [(0, 1, 2, 3, 4)], "wood", pal="char")
    h = house(4.6, 3.2, 2.5, 33, windows=(-1.5,), canopy=False)
    g.merge(h, (0, 1.12, -.35))
    return g


def stone_stairs(k=1):
    g = Geo()
    for i in range(6):
        block(g, (0, .10 + i * .19, -i * .30), (1.15, .22, .42), "limestone", .03 * (-1) ** i, seed=i + 350, rough=.12, dirt=.3)
        if i:
            block(g, (0, .05 + i * .095, -i * .30 - .02), (1.1, i * .19, .40), "fieldstone", seed=i + 360, rough=.08, dirt=.5)
    return g


def cave_mouth(k=1):
    return rock_shelter()


def village_gate(k=1):
    """Porta da aldeia: dois pilares de pedra e a verga de madeira."""
    g = Geo()
    for s in (-1, 1):
        for i in range(6):
            block(g, (s * 1.25, .22 + i * .42, -.2), (.78 - i * .015, .44, .70), "limestone", .03 * (-1) ** i, seed=370 + i + s * 9, rough=.12, dirt=.5 if i == 0 else .1)
    block(g, (0, 2.66, -.2), (3.5, .24, .34), "wood", rough=.06)
    for s in (-1, 1):
        d = Geo()
        for i in range(5):
            block(d, (.10 + i * .20, 1.22, 0), (.19, 2.3, .06), "planks", seed=i, rough=.05)
        for y in (.45, 1.9):
            block(d, (.5, y, .05), (1.0, .13, .05), "wood", rough=.05)
        g.merge(d, (s * .86, 0, -.15), math.pi / 2 + (.25 if s > 0 else -.25))
    return g


# ---------------------------------------------------------------- muros (peças por trecho)

def mudbrick_wall(L, h=2.3, seed=0):
    g = Geo()
    box(g, -L / 2, L / 2, -.4, h, -.24, .24, seed=seed, pal="cream", step=1.0)
    box(g, -L / 2 - .02, L / 2 + .02, h, h + .12, -.30, .30, seed=seed + 1, pal="cream", step=1.6)
    box(g, L / 2 - .24, L / 2 + .24, -.4, h + .16, -.33, .33, seed=seed + 2, pal="cream", step=1.0)   # pilar na emenda
    return g


def reed_fence(L, h=1.35, seed=0):
    g = Geo()
    r = R(seed)
    cloth(g, lambda u, v: ((u - .5) * L, v * h * (1 + .04 * math.sin(u * L * 9 + seed)), .03 * math.sin(u * L * 13)), max(4, int(L * 3)), 3, "straw", "wood_light", uv_size=(L * 2, h), dirt=.2)
    for i in range(int(L / .9) + 1):
        x = min(-L / 2 + i * .9, L / 2)
        tube(g, [(x, -.2, .04), (x + r.uniform(-.03, .03), h + .12, .04)], .028, "wood", 5, seed=i)
    for y in (.4, 1.0):
        tube(g, [(-L / 2, y, .05), (L / 2, y + .02, .05)], .018, "straw", 4, caps=False)
    return g


# ---------------------------------------------------------------- acampamento e campo

def skins_tripod(k=1):
    """Três varas com um odre pendurado."""
    g = Geo()
    for i in range(3):
        a = i * PI2 / 3 + .4
        tube(g, [(math.cos(a) * .52, -.05, math.sin(a) * .52 - .2), (-math.cos(a) * .06, 1.55, -math.sin(a) * .06 - .2)], [.030, .022], "wood", 6, seed=i, wobble=.12)
    lathe(g, [(0, .42), (.13, .46), (.19, .62), (.17, .84), (.09, .98), (.035, 1.06), (.045, 1.12)], "goathair", 11, (0, 0, -.2), pal="wood_dark", squash=.75, bumps=.15, seed=k)
    tube(g, [(0, 1.08, -.2), (0, 1.42, -.2)], .010, "straw", 4, caps=False)
    return g


def cloak_bed(k=1):
    g = Geo()
    cloth(g, lambda u, v: ((u - .5) * .95, .03 + .05 * math.exp(-((u - .5) / .3) ** 2) * (1 + .5 * math.sin(v * 9)) + nz(u * 5, v * 7, k, 1, 2) * .03, (v - .5) * 1.8 - .3), 9, 14, "goathair", "wood_dark", uv_size=(1, 1.8), soil=lambda u, v: .3)
    block(g, (0, .10, -1.02), (.46, .15, .26), "linen", .08, seed=4, rough=.25, pal="cream")
    return g


def cloth_shelter(k=1):
    """Pano esticado em quatro varas: sombra para uma família."""
    g = Geo()
    w, hf, hb = 1.5, 1.75, 1.35
    for i, (x, z, h) in enumerate(((-w, .1, hf), (w, .1, hf), (-w, -1.9, hb), (w, -1.9, hb))):
        tube(g, [(x * 1.02, -.25, z), (x, h + .06, z)], [.040, .030], "wood", 6, seed=i + k, wobble=.15)
    pal = [("cream", 1), ("ochre", .3), ("cream", 1)] if k % 2 else [("wood_light", 1), ("madder", .25), ("wood_light", 1), ("madder", .25), ("wood_light", 1)]
    cloth(g, lambda u, v: ((u - .5) * 2 * (w + .12), hf + (hb - hf) * v - .20 * math.sin(math.pi * u) * math.sin(math.pi * v) + nz(u * 5, v * 4, k, 1, 4) * .03, .2 - 2.2 * v), 16, 9, "linen", stripes=pal, uv_size=(3.1, 2.2), fade=lambda u, v: .4, soil=lambda u, v: .25)
    cloth(g, lambda u, v: ((u - .5) * 1.9, .025 + nz(u * 4, v * 4, 3, 1, 2) * .01, -.2 - 1.5 * v), 6, 5, "straw", uv_size=(1.9, 1.5))
    g.merge(sack(k + 2, .75), (.75, 0, -1.4), 1.0).merge(jar(k + 4, .75), (-.9, 0, -1.45), 2.0)
    return g


def tent_worn(k=1):
    return tent(plain=True)


def bread_stone_fire(k=1):
    g = firepit(k)
    stone(g, (0, .20, -.1), .42, "limestone", seed=401, squash=(1.1, .18, .85), sub=2, pal="ash")
    for x, z in ((-.12, -.16), (.16, -.02)):
        lathe(g, [(0, .02), (.12, .012), (.13, 0)], "straw", 10, (x, .275, z), pal="wood_light", bumps=.1)
    return g


def kneading_bundle(k=1):
    """Gamela com a massa, embrulhada no pano (Êx 12:34)."""
    g = Geo()
    lathe(g, [(0, 0), (.22, 0), (.31, .16), (.33, .20), (.27, .17), (.10, .08)], "wood", 13, pal="wood_light")
    lathe(g, [(.30, .17), (.20, .27), (0, .32)], "linen", 12, pal="cream", bumps=.22, seed=k)
    tube(g, [(-.33, .14, 0), (-.1, .33, .05), (.12, .33, -.05), (.33, .14, 0)], .020, "linen", 5, pal="ochre", caps=False)
    return g


def pithos(k=1):
    g = Geo()
    q = [(0, 0), (.20, 0), (.34, .22), (.44, .55), (.42, .88), (.27, 1.08), (.23, 1.14), (.29, 1.20), (.27, 1.23), (.20, 1.16), (.19, 1.0)]
    lathe(g, q, "terracotta", 16, bumps=.03, seed=k, dirt=[.5 if y < .15 else .12 for _, y in q for _ in range(17)])
    for y in (.52, .84):
        tube(g, ring(.452 if y < .6 else .435, 17, y), .018, "terracotta", 4, caps=False)
    lathe(g, [(.25, 1.21), (.10, 1.25), (0, 1.26)], "wood", 10, pal="wood_light")
    return g


def storage_jars(k=1):
    g = Geo()
    for i, (x, z, s) in enumerate(((-.62, -.2, 1.15), (-.15, -.35, 1.25), (.34, -.2, 1.15), (.1, .12, 1.0), (.75, .1, 1.05))):
        g.merge(jar(i + 3, s, 1.15), (x, 0, z), i * 1.1)
        lathe(g, [(.075 * s, 0), (.06 * s, .05), (0, .065)], "plaster", 8, (x, .625 * s * 1.0, z), pal="wood_light")
    return g


def stone_bench(k=1):
    g = Geo()
    block(g, (0, .42, -.18), (1.5, .16, .46), "limestone", seed=k + 410, rough=.08)
    for x in (-.5, .5):
        block(g, (x, .16, -.18), (.32, .40, .38), "fieldstone", seed=k + int(x * 4) + 415, rough=.14, dirt=.5)
    return g


def oven_plain(k=1):
    return oven()


def sheaf(k=1, pal="none"):
    """Feixe de cevada em pé, amarrado no meio."""
    g = Geo()
    r = R(420 + k)
    lathe(g, [(.17, 0), (.12, .38), (.10, .46), (.16, .72), (.13, .84), (0, .80)], "straw", 11, bumps=.25, seed=k, pal=pal)
    for i in range(34):
        a, q = r.uniform(0, PI2), r.uniform(.03, .13)
        dx, dz = math.cos(a), math.sin(a)
        tip = r.uniform(.14, .30)
        y = r.uniform(.86, 1.02)
        tube(g, [(dx * q, .45, dz * q), (dx * tip, y, dz * tip)], [.007, .012], "straw", 3, caps=False, pal="ochre" if i % 3 else "none")
    tube(g, ring(.115, 11, .43), .020, "straw", 5, caps=False, pal="wood_light")
    return g


def barley_sheaf(k=1):
    """Feixe deitado, do tamanho de um braço."""
    g = Geo()
    s = sheaf(k)
    v = s.verts()
    s.v = [np.stack([v[:, 1] - .45, v[:, 0] + .12, v[:, 2]], 1) * .72]
    return g.merge(s)


def grain_heap(k=1):
    g = Geo()
    lathe(g, [(1.15, -.03), (.85, .16), (.42, .46), (.12, .62), (0, .64)], "straw", 18, bumps=.14, seed=k, pal="ochre")
    lathe(g, [(.6, -.02), (.3, .10), (0, .16)], "straw", 12, (1.3, 0, .4), bumps=.2, seed=k + 1)
    return g


def threshing_sledge(k=1):
    """Trilho de debulhar: pranchas com a frente erguida."""
    g = Geo()
    for i in range(4):
        x = -.33 + i * .22
        block(g, (x, .10, -.1), (.21, .07, 1.35), "planks", seed=i + 430, rough=.06)
        block(g, (x, .20, -.95), (.21, .07, .45), "planks", seed=i + 434, rough=.06, tilt=(-.55, 0))
    for z in (-.55, .3):
        block(g, (0, .16, z), (.92, .07, .12), "wood", rough=.06)
    tube(g, [(0, .3, -1.1), (.1, .12, -1.7), (.25, .03, -2.1)], .016, "straw", 5, caps=False)
    return g


def winnowing_fork(k=1):
    g = Geo()
    tube(g, [(-.45, .05, .15), (.25, .55, -.35), (.62, .85, -.62)], .020, "wood", 6)
    for i in range(5):
        o = (i - 2) * .07
        tube(g, [(.62, .85, -.62), (.76 + o * .4, .98 - abs(o) * .3, -.74 + o), (.95 + o * .4, 1.10, -.84 + o * 1.4)], [.014, .010, .006], "wood", 4, pal="wood_light")
    g.merge(sheaf(5), (.55, 0, -.65))
    return g


def boundary_stone_plain(k=1):
    g = Geo()
    stone(g, (0, .24, -.1), .36, "limestone", seed=440 + k, squash=(.72, 1.15, .55), sub=2, dirt=.25)
    return g


def sickle(k=1):
    g = Geo()
    pts = [(math.cos(a) * .24, .03, math.sin(a) * .24) for a in np.linspace(.2, 3.0, 9)]
    tube(g, pts, [.022, .020, .018, .016, .014, .013, .012, .010, .006], "wood", 5, pal="ash")
    tube(g, [(.235, .03, .05), (.27, .03, -.18)], .024, "wood", 6)
    return g


def clay_shard(k=1):
    g = Geo()
    for i, (x, z, s) in enumerate(((0, 0, .2), (.24, .1, .12), (-.18, .16, .1))):
        block(g, (x, .03, z), (s, .03, s * .8), "terracotta", i, seed=i + 450, rough=.4, tilt=(.15, .1))
    return g


def beast_tracks(k=1):
    g = Geo()
    for i in range(6):
        x, z = -.55 + i * .22, .10 * (-1) ** i
        lathe(g, [(.055, .012), (.02, .006), (0, .004)], "dirt", 7, (x, 0, z), pal="wood_dark")
        for t in range(4):
            a = -.7 + t * .47
            lathe(g, [(.020, .012), (0, .006)], "dirt", 5, (x + .075 * math.cos(a), 0, z + .075 * math.sin(a)), pal="wood_dark")
    return g


def brush_gap(k=1):
    """Falha no aprisco: pedras caídas onde a fera passou."""
    g = Geo()
    r = R(6)
    for i in range(13):
        stone(g, (r.normal(0, .55), .05, r.normal(0, .28)), r.uniform(.12, .24), "limestone", seed=460 + i, sub=1, dirt=.3)
    return g


def thorn_bundle(k=1):
    g = Geo()
    r = R(8)
    for i in range(15):
        a, b = r.uniform(-.16, .16, 2)
        tube(g, [(-.42, .09 + a * .5, b), (0, .12 + a * .3, b * .4), (.44, .12 + r.uniform(-.06, .16), b * 1.8)], [.010, .009, .004], "bark", 3, seed=i, caps=False, pal="wood_dark" if i % 2 else "olive")
    tube(g, [(0, .12 + math.cos(a) * .09, math.sin(a) * .09) for a in np.linspace(0, PI2, 9)], .012, "straw", 4, caps=False)
    return g


def brushwood(k=1):
    return thorn_bundle(k)


def sling_stones(k=1):
    g = Geo()
    r = R(9)
    for i in range(5):  # cinco pedras lisas (1Sm 17:40)
        stone(g, (-.22 + i * .11, .035, r.uniform(-.06, .06)), .055, "limestone", seed=470 + i, squash=(1.1, .8, 1), rough=.05, sub=2)
    return g


def oil_lamp_niche(k=1):
    g = Geo()
    stone(g, (0, .22, -.1), .32, "limestone", seed=480, squash=(1, .9, .8), sub=2, dirt=.2)
    lathe(g, [(0, 0), (.07, .0), (.10, .035), (.085, .05), (.03, .025)], "terracotta", 11, (0, .47, -.1))
    lathe(g, [(.014, 0), (.012, .03), (0, .06)], "linen", 6, (.085, .51, -.1), pal="ochre")
    return g


# ---------------------------------------------------------------- lago

def hull(L=4.6, w=.78, h=.62, n=13, pal="wood_dark"):
    """Casco de tábuas: seções em V arredondado, com proa e popa erguidas."""
    g = Geo()
    def fn(inset):
        def f(u, v):
            t = u * 2 - 1
            half = (w - inset) * (1 - abs(t) ** 2.6) ** .75 + .015
            a = (v - .5) * math.pi
            sheer = h + .34 * abs(t) ** 3
            y = sheer * (1 - math.cos(a) ** .8) + inset * .8 * math.cos(a) + .18 * abs(t) ** 3 * math.cos(a)
            return half * math.sin(a), y, t * L / 2
        return f
    cloth(g, fn(0), n, 10, "planks", pal, uv_size=(L, 2.2), dirt=.2)
    cloth(g, fn(.06), n, 8, "planks", "wood_light", uv_size=(L, 2.2), dirt=.35)
    for s in (-1, 1):
        tube(g, [fn(0)(u, .5 + s * .5) for u in np.linspace(0, 1, 13)], .035, "wood", 5)
    for z in (-1.1, 0, 1.1):
        block(g, (0, h * .70, z), (w * 1.75, .05, .24), "planks", seed=int(z * 3) + 5, rough=.05)
    return g


def boat_beached(k=1):
    g = Geo()
    b = hull()
    g.merge(b, (0, .05, -.4), math.pi / 2 + .25)
    for x in (-.9, .9):
        tube(g, [(x, .06, -1.2), (x + .1, .06, .5)], .07, "wood", 6)
    tube(g, [(-1.1, .55, -.1), (1.5, .8, -.5)], .025, "wood", 5)
    return g


def boat_moored(k=1):
    g = Geo()
    g.merge(hull(5.0, .85, .66), (0, -.38, 0), .3 * (-1) ** k + math.pi / 2)
    tube(g, [(0, 0, 0), (0, 3.3, 0)], [.06, .04], "wood", 6)
    tube(g, [(-1.2, 1.35, .05), (1.2, 1.35, .05)], .035, "wood", 5)
    for i in range(7):
        x = -1.05 + i * .35
        stone(g, (x, 1.24, .06), .17, "linen", seed=490 + i, squash=(1.2, .7, .8), sub=1, pal="cream", rough=.2)
    return g


def boat_far(k=1):
    """Barquinho no lago, de vela aberta (Mc 4:36 fala de outros barcos)."""
    g = Geo()
    g.merge(hull(5.0, .85, .66, 9), (0, -.36, 0), math.pi / 2 + .5 * (-1) ** k)
    tube(g, [(0, 0, 0), (0, 3.6, 0)], [.06, .04], "wood", 5)
    c, s = math.cos(.4), math.sin(.4)
    cloth(g, lambda u, v: ((u - .5) * 2.7 * c, 3.4 - v * 2.4, (u - .5) * 2.7 * s + .35 * math.sin(math.pi * u) * math.sin(math.pi * v)), 7, 6, "linen", "cream", uv_size=(2.7, 2.4))
    tube(g, [(-1.4 * c, 3.42, -1.4 * s), (1.4 * c, 3.42, 1.4 * s)], .035, "wood", 5)
    return g


def net(g, fn, nu, nv, r=.007, pal="wood_light"):
    """Rede de pesca: fios em losango sobre fn(u, v)."""
    for s in (1, -1):
        for i in range(-nv, nu + 1):
            pts = [fn((i + (j if s > 0 else nv - j)) / nu, j / nv) for j in range(nv + 1) if 0 <= i + (j if s > 0 else nv - j) <= nu]
            if len(pts) > 1:
                tube(g, pts, r, "straw", 3, caps=False, pal=pal)


def net_rack(k=1):
    g = Geo()
    for x in (-1.25, 1.25):
        for z in (-.35, .25):
            tube(g, [(x + z * .2, -.1, z), (x, 1.6, -.05)], .034, "wood", 6, seed=int(x * 3))
    tube(g, [(-1.5, 1.55, -.05), (1.5, 1.58, -.05)], .034, "wood", 6)
    net(g, lambda u, v: ((u - .5) * 2.4, 1.55 - v * (1.25 + .18 * math.sin(u * 7)), .02 + .22 * v * v + .05 * math.sin(u * 12)), 20, 10)
    return g


def net_heap(k=1):
    g = Geo()
    lathe(g, [(.62, 0), (.48, .15), (.22, .26), (0, .29)], "wicker", 13, bumps=.35, seed=k, pal="wood_light")
    net(g, lambda u, v: (math.cos(u * PI2) * (.66 - .5 * v), .03 + .28 * v ** .7 + .03 * math.sin(u * 25), math.sin(u * PI2) * (.66 - .5 * v)), 18, 5, .008)
    for i in range(7):
        stone(g, (math.cos(i * .9) * .66, .03, math.sin(i * .9) * .62), .045, "limestone", seed=i + 500, sub=1)
    return g


def mooring_stone(k=1):
    """Pedra furada de amarrar barco."""
    g = Geo()
    stone(g, (0, .26, 0), .34, "fieldstone", seed=510 + k, squash=(.8, 1.1, .6), sub=2, pal="ash")
    tube(g, [(math.cos(a) * .11, .42 + math.sin(a) * .11, .21) for a in np.linspace(0, PI2, 11)], .026, "straw", 5, caps=False)
    return g


def fish(g, x, y, z, s=1.0, a=0.0, pal="ash"):
    c, q = math.cos(a), math.sin(a)
    f = Geo()
    tube(f, [(-.11 * s, 0, 0), (-.05 * s, 0, 0), (.02 * s, 0, 0), (.09 * s, 0, 0)], [.010 * s, .030 * s, .026 * s, .006 * s], "skin", 6, pal=pal)
    f.add([(.08 * s, 0, 0), (.135 * s, .035 * s, 0), (.135 * s, -.035 * s, 0)], [(0, 1, 2)], "skin", pal=pal, double=True)
    g.merge(f, (x, y, z), a)


def fish_basket(k=1):
    g = basket(.30, .24, None, k)
    r = R(k)
    for i in range(14):
        fish(g, r.uniform(-.15, .15), .16 + i * .008, r.uniform(-.15, .15), 1.1, r.uniform(0, 6))
    return g


def dried_fish(k=1):
    g = Geo()
    for i in range(3):
        fish(g, .02 * i, .035 + .02 * i, -.07 + i * .07, 1.4, .15 * i, "wood_light")
    return g


def sea_shell(k=1):
    g = Geo()
    pts = [(math.cos(a) * .012 * (12 - a), .05 + a * .004, math.sin(a) * .012 * (12 - a) * .8) for a in np.linspace(0, 10, 18)]
    tube(g, pts, [.055 * (1 - i / 20) for i in range(18)], "skin", 7, pal="cream")
    return g


def reeds(k=1, pal=("green_dye", "olive", "ochre"), h=1.7, plume=False):
    g = Geo()
    r = R(520 + k)
    for i in range(44):
        x, z = r.normal(0, .48), r.normal(0, .26)
        a, b = r.uniform(-.22, .22, 2)
        y = h * r.uniform(.6, 1.1)
        c = pal[i % len(pal)]
        if i % 2 or plume:
            tube(g, [(x, -.35, z), (x + a * .3, y * .6, z + b * .3), (x + a, y, z + b)], [.013, .010, .006], "straw", 3, caps=False, pal=c)
        else:
            w = .022
            g.add([(x - w, -.3, z), (x + w, -.3, z), (x + a * 2.2, y * .85, z + b * 2.2)], [(0, 1, 2)], "straw", pal=c, uv=[(0, 0), (.05, 0), (.02, 1)], double=True)
        if plume:
            for t in range(9):
                q = t * .7
                g.add([(x + a, y, z + b), (x + a + .02, y, z + b + .01), (x + a + math.cos(q) * .24, y + .10 + .07 * math.sin(t * 2.0), z + b + math.sin(q) * .24)], [(0, 1, 2)], "straw", pal="green_dye", uv=[(0, 0), (.02, 0), (.01, .2)], double=True)
        elif i % 5 == 1:
            tube(g, [(x + a * .95, y * .93, z + b * .95), (x + a * 1.05, y + .16, z + b * 1.05)], [.026, .018], "straw", 5, pal="wood_dark")
    return g


def papyrus_reeds(k=1):
    return reeds(k + 5, ("green_dye", "green_dye", "olive"), 2.0, True)


# ---------------------------------------------------------------- Egito

def date_palm(k=1, far=False):
    """Tamareira: estipe com as marcas das folhas caídas, coroa de palmas e cachos."""
    g = Geo()
    r = R(540 + k)
    h, bend = r.uniform(4.6, 6.2), r.uniform(-.5, .5)
    n = 4 if far else 11
    pts = [(bend * (t / (n - 1)) ** 2, -.3 + t / (n - 1) * (h + .3), .2 * math.sin(t * .5)) for t in range(n)]
    tube(g, pts, [.24 - .09 * t / (n - 1) + (.022 * (t % 2) if not far else 0) for t in range(n)], "bark", 5 if far else 8, pal="wood_dark", wobble=.12, seed=k)
    top = np.array(pts[-1])
    m = 11 if far else 24
    for i in range(m):
        a = i * 2.399
        lift = (.95 - 1.5 * i / m)
        L = r.uniform(1.9, 2.5)
        dx, dz = math.cos(a), math.sin(a)
        rib = [top + [dx * L * t, L * (lift * t - .95 * t * t), dz * L * t] for t in np.linspace(0, 1, 4 if far else 6)]
        side = np.array([-dz, 0, dx])
        for s in (-1, 1):  # cada metade da palma pende um pouco para o seu lado, recortada em folíolos
            v, f, uv = [], [], []
            for j in range(len(rib) - 1):
                p, q = rib[j], rib[j + 1]
                u = (j + .5) / (len(rib) - 1)
                w = .46 * math.sin(math.pi * min(1, .16 + u * .86)) + .05
                cuts = 1 if far else 3
                for c in range(cuts):
                    b0, b1 = p + (q - p) * c / cuts, p + (q - p) * (c + (.95 if far else .72)) / cuts
                    tip = (b0 + b1) / 2 + (q - p) * .55 + side * s * w + [0, -.16 * w - .06, 0]
                    o = len(v)
                    v += [b0, b1, tip]
                    f.append((o, o + 1, o + 2))
                    uv += [(0, 0), (.12, 0), (.06, w)]
            g.add(v, f, "straw", pal="green_dye" if i % 6 else "olive", uv=uv, double=not far, dirt=.0)
            if far:
                g.add(v, [q[::-1] for q in f], "straw", pal="olive", uv=uv)
        if not far:
            tube(g, rib, [.022, .018, .014, .011, .008, .004], "straw", 3, caps=False, pal="olive")
    if not far:
        for i in range(4):
            a = i * 1.7 + k
            c = top + [math.cos(a) * .38, -.42, math.sin(a) * .38]
            tube(g, [top, c], .014, "straw", 4, caps=False, pal="ochre")
            for j in range(9):
                stone(g, c + r.normal(0, .07, 3) - [0, .1, 0], .040, "terracotta", seed=j, sub=0, pal="ochre" if j % 2 else "madder")
    return g


def granary_silos(k=1):
    """Dois silos de tijolo cru em cúpula, com a boca no alto e a portinhola embaixo."""
    g = Geo()
    for i, x in enumerate((-1.15, 1.15)):
        lathe(g, [(1.12, -.3), (1.14, .2), (1.12, 1.2), (1.02, 1.9), (.80, 2.5), (.46, 2.92), (.22, 3.05), (.20, 3.12), (0, 3.12)], "plaster", 20, (x, 0, -1.1), pal="cream", bumps=.025, seed=k * 2 + i, dirt=[.6 if j < 1 else .12 for j in range(9) for _ in range(21)])
        block(g, (x, .45, .03), (.52, .55, .10), "wood", rough=.05, pal="wood_dark")
        block(g, (x, .78, .05), (.70, .10, .14), "wood", rough=.05)
    lathe(g, [(.42, 0), (.25, .12), (0, .20)], "straw", 12, (-1.1, 0, .45), pal="ochre", bumps=.2, seed=k)
    return g


def saddle_quern(k=1):
    """Mó de sela: a pedra comprida e a de mão, com a farinha em volta."""
    g = Geo()
    cloth(g, lambda u, v: ((u - .5) * 1.1, .015, (v - .5) * .95 - .1), 5, 4, "straw", uv_size=(1.1, .95))
    stone(g, (0, .12, -.15), .34, "limestone", seed=560, squash=(.72, .42, 1.15), sub=2, rough=.15)
    stone(g, (0, .28, -.12), .15, "fieldstone", seed=561, squash=(1.5, .6, .6), sub=2, rough=.12, pal="ash")
    lathe(g, [(.20, .02), (.10, .05), (0, .06)], "linen", 10, (0, 0, -.62), pal="cream", bumps=.2)
    g.merge(bowl(.13, .08, fill=("straw", "ochre")), (.42, 0, .1))
    return g


def scribe_table(k=1):
    g = Geo()
    block(g, (0, .42, -.2), (1.15, .06, .58), "planks", rough=.03)
    for x in (-.5, .5):
        for z in (-.42, .02):
            block(g, (x, .20, z), (.07, .42, .07), "wood", rough=.04)
    cloth(g, lambda u, v: ((u - .5) * .55, .458 + .03 * (abs(u - .5) * 2) ** 4, -.2 + (v - .5) * .30), 8, 2, "linen", "papyrus", uv_size=(.5, .3))
    for x in (-.40, .42):
        tube(g, [(x, .485, -.36), (x, .485, -.06)], .028, "linen", 8, pal="papyrus")
    block(g, (.30, .465, .0), (.24, .02, .06), "planks", rough=.03, pal="wood_light")
    tube(g, [(.22, .49, .02), (.40, .485, -.02)], .006, "straw", 4)
    g.merge(jar(3, .55), (.75, 0, -.1))
    return g


def flax_bundles(k=1):
    g = Geo()
    for i, (x, z, y) in enumerate(((-.35, 0, 0), (.05, .05, 0), (.42, -.04, 0), (-.14, .02, .24), (.26, 0, .24))):
        tube(g, [(x, .13 + y, -.55 + z), (x, .12 + y, 0 + z), (x + .02, .14 + y, .55 + z)], [.15, .085, .16], "straw", 9, pal="olive" if i % 2 else "none", wobble=.2, seed=i)
        tube(g, [(x + math.cos(a) * .09, .12 + y + math.sin(a) * .09, z) for a in np.linspace(0, PI2, 9)], .012, "straw", 4, caps=False, pal="wood_light")
    return g


def egypt_oven(k=1):
    g = Geo()
    lathe(g, [(.46, 0), (.44, .35), (.34, .72), (.26, .86), (.22, .86), (.28, .6)], "terracotta", 14, bumps=.05, seed=k, pal="wood_light")
    lathe(g, [(.23, .70), (0, .70)], "wood", 10, pal="char")
    g.add([(-.14, .03, .455), (.14, .03, .455), (.12, .25, .455), (-.12, .25, .455)], [(0, 1, 2, 3)], "wood", pal="char")
    for i in range(4):
        lathe(g, [(.10, 0), (.05, .12), (0, .15)], "straw", 8, (.62, .02, -.2 + i * .19), pal="wood_light")
    return g


def garden_pool(k=1):
    """Tanque do jardim (a água é do jogo): borda de pedra e lótus."""
    g = Geo()
    w, d = 2.6, 1.5
    for s in (-1, 1):
        for i in range(5):
            block(g, (-w + .52 + i * 1.04, .08, s * d), (1.02, .24, .34), "limestone", seed=i + 570 + s, rough=.05)
        for i in range(3):
            block(g, (s * w, .08, -d + .55 + i * .95), (.34, .24, .92), "limestone", seed=i + 580 + s, rough=.05)
    r = R(4)
    for i in range(11):
        x, z = r.uniform(-2.1, 2.1), r.uniform(-1.1, 1.1)
        lathe(g, [(.20, 0), (0, .012)], "straw", 9, (x, .105, z), pal="green_dye")
        if i % 3 == 0:
            for j in range(6):
                a = j * PI2 / 6
                g.add([(x, .12, z), (x + math.cos(a) * .05, .16, z + math.sin(a) * .05), (x + math.cos(a) * .11, .24, z + math.sin(a) * .11)], [(0, 1, 2)], "linen", pal="cream", uv=[(0, 0), (.05, 0), (0, .1)], double=True)
    return g


def shaduf(k=1):
    """Balancim de tirar água: vara, contrapeso de barro e balde."""
    g = Geo()
    for x in (-.42, .42):
        tube(g, [(x, -.2, 0), (x * .9, 1.75, 0)], .065, "wood", 7, seed=int(x * 5))
    tube(g, [(-.55, 1.72, 0), (.55, 1.72, 0)], .05, "wood", 6)
    a, b = np.array((0, 1.05, -1.5)), np.array((0, 2.65, 2.0))
    tube(g, [a, (a + b) / 2 + [0, .05, 0], b], [.055, .045, .030], "wood", 6)
    stone(g, a, .28, "plaster", seed=590, squash=(1, 1, 1), sub=2, rough=.15, pal="wood_light")
    tube(g, [b, (0, .85, 2.0)], .012, "straw", 4, caps=False)
    lathe(g, [(0, .42), (.13, .43), (.18, .62), (.17, .64), (.12, .48)], "goathair", 10, (0, 0, 2.0), pal="wood_dark")
    return g


def sack_pile(k=1):
    g = sacks(k)
    return g.merge(sack(8, .9), (.05, .38, -.12), 1.4)


def barley_sack(k=1):
    return sack(k)


def empty_baskets(k=1):
    g = Geo()
    g.merge(basket(.28, .24, None, 1), (-.3, 0, 0)).merge(basket(.24, .2, None, 2), (.28, 0, .1)).merge(basket(.26, .22, None, 3), (0, 0, -.38))
    return g


def papyrus_stalks(k=1):
    g = Geo()
    r = R(3)
    for i in range(13):
        a, b = r.uniform(-.06, .06, 2)
        tube(g, [(-.45, .06 + abs(a), b), (.5, .07 + abs(b), a)], .014, "straw", 4, pal="green_dye" if i % 3 else "olive")
    tube(g, [(0, .06 + math.cos(q) * .07, math.sin(q) * .08) for q in np.linspace(0, PI2, 9)], .010, "straw", 4, caps=False)
    return g


def dates(k=1):
    g = Geo()
    r = R(5)
    tube(g, [(-.2, .05, 0), (.02, .09, 0)], .012, "straw", 4, pal="ochre")
    for i in range(22):
        stone(g, (r.uniform(-.02, .24), .04 + r.uniform(0, .07), r.normal(0, .06)), .030, "terracotta", seed=i, sub=1, squash=(1.3, .8, .8), rough=.1, pal="madder" if i % 3 else "ochre")
    return g


def journal(k=1):
    from bl_props import journal as j
    return j()


# ---------------------------------------------------------------- deserto

def manna_patch(k=1):
    """Flocos finos no chão, como geada (Êx 16:14)."""
    g = Geo()
    r = R(600)
    for i in range(90):
        a, d = r.uniform(0, PI2), abs(r.normal(0, .5))
        s = r.uniform(.012, .034)
        x, z = math.cos(a) * d, math.sin(a) * d
        g.add([(x + math.cos(q) * s, .012 + (.010 if j % 2 else 0), z + math.sin(q) * s) for j, q in enumerate(np.linspace(0, PI2, 6)[:-1])][::-1], [(0, 1, 2, 3, 4)], "linen", pal="cream")
    return g


def omer_vessels(k=1):
    g = Geo()
    for i, x in enumerate((-.42, -.05, .34)):
        g.merge(bowl(.17 - i * .015, .15, fill=("linen", "cream")), (x, 0, .06 * (-1) ** i))
    return g


def rope(k=1):
    g = Geo()
    pts = [(math.cos(a) * (.15 + .012 * math.sin(a * .7)), .025 + a * .0035, math.sin(a) * .15) for a in np.linspace(0, 22, 70)]
    return tube(g, pts, .017, "straw", 4, pal="wood_light")


def linen_thread(k=1):
    g = Geo()
    tube(g, [(-.13, .05, 0), (.13, .05, 0)], .012, "wood", 5)
    tube(g, [(-.08, .05, 0), (0, .05, 0), (.08, .05, 0)], [.035, .055, .035], "linen", 9, pal="cream")
    return g


# ---------------------------------------------------------------- interiores

def woven_rug(k=1):
    g = Geo()
    cloth(g, lambda u, v: ((u - .5) * 2.8, .022 + nz(u * 5, v * 4, k, 1, 2) * .008, (v - .5) * 1.9 - .4), 20, 6, "linen", stripes=[("madder", 1.2), ("cream", .3), ("indigo", .6), ("ochre", .25), ("madder", 1.4), ("cream", .3), ("indigo", .6), ("cream", .3), ("madder", 1.2)], uv_size=(2.8, 1.9), soil=lambda u, v: .3)
    return g


def sleep_mats(k=1):
    return camp_mats()


def hearth(k=1):
    return firepit(k)


def tent_pole(k=1):
    g = Geo()
    return tube(g, [(0, -.1, 0), (.02, 1.3, 0), (0, 2.75, 0)], [.075, .065, .055], "wood", 9, wobble=.12, seed=k)


def wall_tools(k=1):
    """Ferramentas penduradas na parede dos fundos."""
    g = Geo()
    tube(g, [(-.7, 1.65, .06), (.7, 1.65, .06)], .025, "wood", 5)
    tube(g, [(-.5, 1.62, .09), (-.48, .75, .10)], .022, "wood", 6)
    block(g, (-.48, .72, .11), (.24, .09, .05), "wood", pal="ash", rough=.08)
    tube(g, [(0, 1.62, .09), (.02, .95, .10)], .018, "wood", 6)
    tube(g, [(.02 + math.cos(a) * .14, .84 + math.sin(a) * .14, .10) for a in np.linspace(1.4, 4.4, 8)], .014, "wood", 5, pal="ash")
    tube(g, [(.45 + math.cos(a) * .15, 1.44 + math.sin(a) * .17, .08) for a in np.linspace(0, PI2, 13)], .022, "straw", 5, caps=False, pal="wood_light")
    return g


def shelf_pots(k=1):
    g = Geo()
    for y in (.75, 1.35):
        block(g, (0, y, .16), (1.9, .06, .36), "planks", rough=.04)
        for x in (-.85, .85):
            tube(g, [(x, y - .28, .02), (x, y - .03, .28)], .026, "wood", 5)
        for i in range(4):
            x = -.66 + i * .44
            if (i + int(y * 10)) % 3:
                g.merge(jar(i + k * 3, .62), (x, y + .03, .17), i)
            else:
                g.merge(bowl(.14, .09), (x, y + .03, .17)).merge(bowl(.13, .09), (x, y + .075, .17))
    return g


def clay_heap(k=1):
    g = Geo()
    lathe(g, [(.62, -.02), (.50, .22), (.26, .42), (0, .47)], "terracotta", 14, bumps=.35, seed=k, pal="wood_dark")
    g.merge(bowl(.2, .14), (.75, 0, .25))
    return g


def wool_baskets(k=1):
    g = Geo()
    r = R(2)
    for i, x in enumerate((-.42, .30)):
        g.merge(basket(.30, .26, None, i), (x, 0, .06 * i))
        for j in range(9):
            stone(g, (x + r.uniform(-.14, .14), .24 + r.uniform(0, .10), .06 * i + r.uniform(-.14, .14)), .10, "wool", seed=j + i * 9, sub=1, rough=.3, pal=("cream", "madder", "indigo")[(j + i) % 3] if i else "cream")
    return g


def stand_loom(k=1):
    """Tear vertical com pesos de barro."""
    g = Geo()
    for x in (-.85, .85):
        tube(g, [(x, 0, -.05), (x, 2.05, -.28)], .045, "wood", 7, seed=int(x * 9))
    for y, z in ((2.0, -.27), (.55, -.11)):
        tube(g, [(-.98, y, z), (.98, y, z)], .035, "wood", 6)
    cloth(g, lambda u, v: ((u - .5) * 1.4, 1.97 - v * .85, -.24 + v * .10), 12, 4, "linen", stripes=[("madder", 1), ("cream", .4), ("indigo", 1), ("ochre", .3), ("madder", 1)], uv_size=(1.4, .85))
    for i in range(22):
        x = -.69 + i * 1.38 / 21
        tube(g, [(x, 1.13, -.14), (x, .30, -.06 + .05 * (i % 2))], .004, "linen", 3, caps=False, pal="cream")
        if i % 2 == 0:
            lathe(g, [(0, 0), (.035, .02), (.028, .09), (0, .10)], "terracotta", 7, (x, .22, -.06))
    return g


def floor_loom(k=1):
    g = Geo()
    for x in (-.55, .55):
        for z in (-1.1, .8):
            tube(g, [(x, -.1, z), (x, .26, z)], .035, "wood", 6)
    for z in (-1.1, .8):
        tube(g, [(-.7, .20, z), (.7, .20, z)], .035, "wood", 6)
    cloth(g, lambda u, v: ((u - .5) * .9, .21, .78 - v * .95), 6, 5, "linen", "cream", uv_size=(.9, .95))
    for i in range(18):
        x = -.44 + i * .88 / 17
        tube(g, [(x, .21, -.17), (x, .21, -1.1)], .004, "linen", 3, caps=False, pal="cream")
    tube(g, [(-.62, .25, -.25), (.62, .25, -.25)], .022, "wood", 5)
    return g


def potter_wheel(k=1):
    g = Geo()
    lathe(g, [(.36, 0), (.36, .10), (.10, .12), (.08, .42), (.30, .44), (.31, .50), (0, .505)], "limestone", 18)
    lathe(g, [(.13, 0), (.17, .12), (.13, .25), (.09, .30), (.11, .34), (.09, .33), (.06, .2)], "terracotta", 14, (0, .50, 0), pal="wood_dark")
    block(g, (0, .24, .72), (.55, .10, .30), "planks", rough=.05)
    for x in (-.2, .2):
        block(g, (x, .10, .72), (.08, .22, .26), "wood", rough=.05)
    g.merge(bowl(.13, .10), (.55, 0, .2))
    return g


def window_light(k=1):
    """Janela no alto da parede dos fundos (o clarão é do material)."""
    g = Geo()
    g.add([(-.32, 1.65, .02), (.32, 1.65, .02), (.32, 2.15, .02), (-.32, 2.15, .02)], [(0, 1, 2, 3)], "linen", pal="cream")
    for x in (-.36, .36):
        block(g, (x, 1.9, .03), (.09, .62, .10), "wood", rough=.04)
    for y in (1.6, 2.2):
        block(g, (0, y, .03), (.82, .09, .10), "wood", rough=.04)
    for x in (-.11, .11):
        tube(g, [(x, 1.65, .05), (x, 2.15, .05)], .018, "wood", 5)
    return g
