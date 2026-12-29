"""Cenário 3D de uma região a partir da disposição do mapa 2D.

  tools/blender/blender.exe -b --factory-startup --python tools/art3d/bl_region.py -- [região] [--keep-ground | --town]
Lê tools/art3d/layout/<região>.json (gerado por export_layout.gd) e regions.py, e grava em
assets/3d/<pasta>/: <pasta>_static.glb (cenário fixo unido por célula, com a luz
indireta e o sol das quatro fases assados por vértice), terrain.glb, control.png
(terra, calçamento, secura, oclusão), ground.png (cor de cada ponto do chão + cascalho),
relief.png (sulcos, pegadas e erosão), sun_mask.png e <pasta>.json (alturas, árvores,
moitas, capim). Com --town grava só o casario ao fundo (<pasta>_town.glb), depois do resto. As colinas vêm de make_hills.py, que precisa rodar antes. Os objetos soltos
(que dependem do estado do jogo) são de bl_loose.py.
"""
import base64
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np

import bl_props as P
import bl_props2 as P2
import regions
from bl_common import ART, OUT as ASSETS, Geo, bake_vertex_ao, bake_vertex_sun, block, cloth, cycles, export, fbm, lathe, reset, smooth, stone, tube, vnoise
import bl_plants

R = regions.chosen()
OUT = os.environ.get("ART3D_OUT") or ASSETS
LAYOUT = R.layout
W, H = R.W, R.H
VILLAGE = R.folder == "village"
OPEN = R.generic
# área coberta pelo mapa de controle e pelo mapa de alturas (m)
X0, Z0, X1, Z1 = R.rect
PX = 20
CELL = 12.0

HILLS = np.load(os.path.join(ART, "cache", "hills_%s.npz" % R.folder))

props = LAYOUT["props"]
# largura (meia) e fundo do que é casa: o capim e as pedrinhas não nascem dentro
FOOT = {"house_small": (2.6, 4.4), "house_wide": (3.4, 4.6), "house_pillar": (2.5, 3.5), "house_courtyard": (2.7, 3.3), "basalt_house": (2.4, 3.5), "mudbrick_house": (2.5, 3.7),
        "prison_house": (2.9, 4.7), "house_portico": (6.0, 6.3), "house_on_rock": (3.6, 3.8), "granary_silos": (2.5, 2.4)}
houses = [p for p in props if p["id"] in FOOT]


def tiles(name):
    if name not in LAYOUT["layers"]:
        return np.zeros((H, W))
    return np.array([[c != "." for c in r] for r in LAYOUT["layers"][name]], float)


def blur(a, r):
    k = np.exp(-np.linspace(-2, 2, 2 * r + 1) ** 2)
    k /= k.sum()
    a = np.apply_along_axis(lambda m: np.convolve(np.pad(m, r, mode="edge"), k, "valid"), 0, a)
    return np.apply_along_axis(lambda m: np.convolve(np.pad(m, r, mode="edge"), k, "valid"), 1, a)


# ---------------------------------------------------------------- alturas

def outside(x, z):
    """Distância até a borda do mapa jogável (0 dentro)."""
    dx = np.maximum(np.maximum(-x, x - W), 0)
    dz = np.maximum(np.maximum(-z, z - H), 0)
    return np.hypot(dx, dz)


FLAT = R.flat


def height(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float))
    sh = x.shape
    x, z = x.ravel(), z.ravel()
    p = np.stack([x, x * 0, z], 1)
    h = fbm(p, .055, 3 + R.seed, 3) * .42 + fbm(p, .22, 9 + R.seed, 2) * .10
    keep = np.ones_like(h)
    for fx, fz, r in FLAT:
        keep = np.minimum(keep, smooth(r * .72, r * 1.35, np.hypot(x - fx, z - fz)))
    h *= keep
    road = smooth(1.1, 2.6, np.abs(R.road_h(x, z)))
    h = h * (.35 + .65 * road) - (1 - road) * .06 + R.swell(x, z)
    h = h + hills("h", x, z)
    if OPEN and R.level is not None:
        # a praia desce até a linha d'água e o fundo segue descendo
        d = R.shore(x, z)
        near = smooth(-R.beach, -.4, d)
        h = h * (1 - near) + (R.level + .10) * near
        h = np.where(d > -.4, R.level + .10 - (R.deep + .10) * smooth(-.4, R.run, d), h)
    return h.reshape(sh)


def hills(key, x, z):
    """Amostra bilinear de um campo de make_hills.py."""
    a = HILLS[key]
    n = a.shape[0]
    u = np.clip((np.asarray(x, float) - HILLS["x0"]) / HILLS["cell"] - .5, 0, n - 1.001)
    v = np.clip((np.asarray(z, float) - HILLS["z0"]) / HILLS["cell"] - .5, 0, n - 1.001)
    i, j = u.astype(int), v.astype(int)
    f, g = u - i, v - j
    return (a[j, i] * (1 - f) + a[j, i + 1] * f) * (1 - g) + (a[j + 1, i] * (1 - f) + a[j + 1, i + 1] * f) * g


RIM = 262
# o chão jogável sai em 4 x 3 blocos
BW, BH = (X1 - X0) // 4, (Z1 - Z0) // 3


def grid_lines():
    """Linhas da malha do terreno: 2 m perto do mapa, até 7,5 m nas colinas."""
    ring, step = [0.0], 2.0
    while ring[-1] < RIM:
        ring.append(min(ring[-1] + step, RIM))
        step = min(step * 1.10, 7.5)
    ring = np.array(ring)
    return ([X0 - ring[::-1], np.arange(X0, X1 + 1, 2.0), X1 + ring], [Z0 - ring[::-1], np.arange(Z0, Z1 + 1, 2.0), Z1 + ring])


def hm(x, z):
    """Altura na malha desenhada (a grade larga das colinas corta os morros)."""
    if X0 < x < X1 and Z0 < z < Z1:
        return h1(x, z)
    ex, ez = (np.unique(np.concatenate(a)) for a in grid_lines())
    i, j = int(np.clip(np.searchsorted(ex, x) - 1, 0, len(ex) - 2)), int(np.clip(np.searchsorted(ez, z) - 1, 0, len(ez) - 2))
    gx, gz = np.meshgrid(ex[i:i + 2], ez[j:j + 2])
    y = height(gx, gz)
    u, v = (x - ex[i]) / (ex[i + 1] - ex[i]), (z - ez[j]) / (ez[j + 1] - ez[j])
    return float(np.minimum((y[0, 0] * (1 - u) + y[0, 1] * u) * (1 - v) + (y[1, 0] * (1 - u) + y[1, 1] * u) * v, y.max())) - .12


def h1(x, z):
    return float(height(np.array([x]), np.array([z]))[0])


# ---------------------------------------------------------------- mapa de controle

def control():
    """Devolve (controle, cor do chão + cascalho, relevo fino em metros, umidade)."""
    w, hh = (X1 - X0) * PX, (Z1 - Z0) * PX
    x = X0 + (np.arange(w) + .5) / PX
    z = Z0 + (np.arange(hh) + .5) / PX
    gx, gz = np.meshgrid(x, z)
    p = np.stack([gx.ravel(), np.zeros(gx.size), gz.ravel()], 1)
    N = lambda f, s, o: fbm(p, f, s + R.seed, o).reshape(gx.shape)
    n1, n2, n3, n4 = N(.55, 4, 4), N(2.3, 8, 3), N(.16, 14, 3), N(6.5, 19, 2)

    def field(t, soft, warp=.62, pad="edge"):
        """Camada de blocos do 2D -> campo suave com beira irregular, estendida para fora do mapa."""
        up = np.kron(np.pad(t, ((-Z0, Z1 - H), (-X0, X1 - W)), mode=pad), np.ones((4, 4)))
        up = blur(up, max(1, int(soft * 4)))
        u = np.clip((gx - X0 + (n1 + n3 * .7) * warp + n2 * .12) * 4 - .5, 0, up.shape[1] - 1.001)
        v = np.clip((gz - Z0 + (np.roll(n1, 377, 1) + np.roll(n3, 611, 1) * .7) * warp + np.roll(n2, 91, 0) * .12) * 4 - .5, 0, up.shape[0] - 1.001)
        i, j = u.astype(int), v.astype(int)
        fu, fv = u - i, v - j
        return (up[j, i] * (1 - fu) + up[j, i + 1] * fu) * (1 - fv) + (up[j + 1, i] * (1 - fu) + up[j + 1, i + 1] * fu) * fv
    paths, dry = field(tiles("Paths"), .95, .80), field(tiles("DryGrass"), 2.2, 2.4, "reflect")
    plaza = field(tiles("Plaza"), .55) if "Plaza" in LAYOUT["layers"] else np.zeros_like(gx)
    lat = R.road_c(gx, gz)
    trail = np.zeros_like(gx)
    if not VILLAGE and not OPEN:
        # aqui a estrada curva de verdade; os blocos do 2D só alargam os cantos
        paths = np.maximum(paths * .45, smooth(*R.wide, np.abs(lat) + n3 * .35))
        trail = smooth(.80, .22, R.trail.dist(gx, gz) + n1 * .22 + n2 * .10)
    # a beira do caminho se perde no campo ao longo de quase um metro
    dirt = np.maximum(smooth(.12, .74, paths + n2 * .13 + n1 * .12), trail * .9)
    onroad = smooth(1.7, .9, np.abs(lat)) * R.road_mask(gx, gz)
    # capim que resiste entre os sulcos
    mid = np.exp(-((lat - .06 * n1) / .26) ** 2) * onroad
    dirt *= 1 - .62 * mid * smooth(-.25, .35, n1 + n2 * .3)
    trod = np.zeros_like(gx)
    soot, damp, near = np.zeros_like(gx), np.zeros_like(gx), np.zeros_like(gx)
    for q in props:
        i = q["id"]
        zz = q["y"] - (1.7 if i.startswith("house") else .4 if not i.startswith("tent") else 1.3)
        d = np.hypot(gx - q["x"], gz - zz)
        r = {"house_small": 3.6, "house_wide": 4.2, "tent": 3.3, "tent_plain": 3.0, "stall_produce": 2.5, "stall_textiles": 2.5, "well": 2.6, "oven": 1.5, "firepit": 1.7,
             "journal": 1.0, "boundary_stone": .7, "firewood": 1.0, "pots": 1.2, "sacks": .9,
             "firepit_out": 1.8, "branch_shelter": 2.1, "camp_mats": 1.4, "rock_shelter": 2.5}.get(i)
        if r:
            trod = np.maximum(trod, smooth(r * 1.10, r * .50, d + n1 * .95 + n2 * .25))
        if i in ("firepit", "firepit_out", "oven"):
            soot = np.maximum(soot, smooth(1.3, .15, np.hypot(gx - q["x"], gz - q["y"] + (-.35 if i == "oven" else .1)) + n1 * .5 + n2 * .2))
        if i == "well":
            damp = np.maximum(damp, smooth(2.1, .7, d + n1 * .8 + n2 * .25))
        if i.startswith("tree"):
            near = np.maximum(near, smooth(2.6, .3, np.hypot(gx - q["x"], gz - q["y"]) + n1 * .6))
    layer = {}
    if OPEN:
        for q in props:
            i, r = q["id"], TROD.get(q["id"])
            if i in FOOT:
                r, dz = FOOT[i][0] + 1.1, FOOT[i][1] / 2
            else:
                dz = .4
            if r:
                trod = np.maximum(trod, smooth(r * 1.10, r * .50, np.hypot(gx - q["x"], gz - q["y"] + dz) + n1 * .95 + n2 * .25))
            if i in ("hearth", "bread_stone_fire", "oven_plain", "egypt_oven"):
                soot = np.maximum(soot, smooth(1.3, .15, np.hypot(gx - q["x"], gz - q["y"] + .2) + n1 * .5 + n2 * .2))
        for k, soft, warp in (("Village", 1.1, .9), ("Soil", .9, .7), ("Barley", .35, .35), ("Stubble", .5, .5), ("Threshing", .7, .5), ("Fold", .5, .3), ("Floors", .4, .25)):
            layer[k] = np.clip(field(tiles(k), soft, warp), 0, 1) if k in LAYOUT["layers"] else np.zeros_like(gx)
        yard = np.clip(np.maximum(layer["Floors"], layer["Threshing"]), 0, 1)
        trod = np.maximum(trod, smooth(.35, .7, yard + n1 * .12))
        trod = np.maximum(trod, layer["Village"] * (.62 + .5 * n1))
        trod = np.maximum(trod, smooth(.25, .7, layer["Soil"] + n1 * .2) * .97)
        trod = np.maximum(trod, layer["Barley"] * .74 + layer["Stubble"] * (.50 + .4 * n1))
    # curral pisoteado, com um corredor até o bebedouro
    pen = np.zeros_like(gx)
    if VILLAGE or R.folder == "dothan":
        px, pz, pw, ph = (30.5, 34.3, 4.6, 3.2) if VILLAGE else (35.5, 26.8, 4.6, 3.6)
        fx = np.maximum(np.abs(gx - px) - pw, 0)
        fz = np.maximum(np.abs(gz - pz) - ph, 0)
        pen = smooth(1.6, .0, np.hypot(fx, fz) + n1 * 1.1 + n2 * .3)
    if OPEN:
        pen = smooth(.3, .8, layer["Fold"] + n1 * .15)
    trod = np.maximum(trod, .95 * pen * (.66 + .55 * n1))
    crag = np.zeros_like(gx)
    if R.ground_layers:
        # pouso pisado e o lajedo onde a rocha aflora
        trod = np.maximum(trod, .95 * smooth(.25, .75, field(tiles("Camp"), 1.1) + n1 * .3))
        crag = smooth(.30, .80, field(tiles("Rock"), 1.3, 1.1) + n1 * .35 + n2 * .15)
        trod = np.maximum(trod, crag * (.46 + .5 * n2))
        near = np.maximum(near, .9 * field(tiles("Green"), 1.8 if not OPEN else 1.0, 1.2 if not OPEN else .7, "edge"))
    sand = np.zeros_like(gx)
    if OPEN:
        sand = np.clip(R.sand(gx, gz), 0, 1)
        trod = np.maximum(trod, sand * (1 - near))
        if R.level is not None:
            d = R.shore(gx, gz) + n1 * .25 + n2 * .08
            damp = np.maximum(damp, smooth(-1.5, -.2, d))
            trod = np.maximum(trod, smooth(-1.1, -.1, d))
        if R.folder in ("egypt", "granaries"):
            trod *= 1 - near * .92
    if R.spring:
        damp = np.maximum(damp, smooth(2.3, .9, np.hypot(gx - R.spring[0], (gz - R.spring[1]) * 1.25) + n1 * .6 + n2 * .2))
    arid = sand
    # clareiras de terra nua pelo campo e o pisado rente às cercas e muros
    bare = smooth(.20, .46, n3 * .8 + n1 * .30 + n2 * .10) * .72
    dirt = np.clip(np.maximum(np.maximum(dirt, trod * .97), bare * (1 - near)), 0, 1)
    if OPEN and R.folder in ("egypt", "granaries"):
        dirt *= 1 - near * .85 * (1 - smooth(-.9, -.2, R.shore(gx, gz)))
    pave = np.clip(smooth(.40, .68, plaza + n2 * .18 + n4 * .05), 0, 1)
    # umidade: junto ao poço, à sombra das árvores e nas baixadas o capim é verde
    wet = np.clip(.34 + n3 * .85 + n1 * .35 + near * .42 + damp * .8 + (smooth(6, 0, np.abs(gz - 24.5) + np.abs(gx - 20) * .4) * .12 if VILLAGE else 0) - dry * .85 + (R.moist * 1.4 * (1 - arid) if OPEN else 0), 0, 1)
    dryness = np.clip(.90 - wet * 1.20 + n2 * .16 + (dirt * (1 - dirt)) * .9, 0, 1)
    dirt = np.clip(dirt * (1 - pave), 0, 1)

    # ------------------------------------------------ relevo fino (m)
    micro = n2 * .010 + n4 * .004 + n1 * .02
    soft_road = onroad * smooth(.25, .7, dirt + mid * .5)
    for off, deep in ((.68, .060), (.98, .022)):
        e = np.abs(lat - .05 * n1) - off
        micro -= np.exp(-(e / .10) ** 2) * deep * soft_road * (.75 + .6 * n1)
        micro += np.exp(-((np.abs(e) - .20) / .08) ** 2) * deep * .34 * soft_road
    # trilha funda no meio dos caminhos de pé
    foot = smooth(.62, 1.0, blur(paths[::4, ::4], 3).repeat(4, 0).repeat(4, 1)[:hh, :w]) * (1 - onroad)
    foot = np.maximum(foot, trail * .8)
    micro -= foot * .035
    if R.channel:
        # rego da nascente: fundo e úmido em cima, seco e raso morro abaixo
        q = R.channel.dist(gx, gz) + n2 * .07
        run = smooth(R.spring[1] + 14, R.spring[1] + 1, gz)
        micro -= np.exp(-(q / .17) ** 2) * .085 * run
        micro += np.exp(-((q - .38) / .10) ** 2) * .024 * run
        damp = np.maximum(damp, smooth(.42, .12, q) * smooth(R.spring[1] + 4.5, R.spring[1] + 1.2, gz))
    # pegadas e cascos
    turn = R.road_angle(gx, gz)
    r = np.random.default_rng(31)
    print_ = np.zeros_like(gx)
    want = np.maximum(dirt * .8, pen)
    for _ in range(9000):
        i, j = int(r.integers(8, w - 8)), int(r.integers(8, hh - 8))
        if r.random() > want[j, i] * .8:
            continue
        a = r.uniform(0, 3.14) if pen[j, i] > .5 or onroad[j, i] < .3 else r.normal(0, .3) + turn[j, i]
        L_, B_ = (2.3, 1.1) if r.random() < .55 else (1.2, 1.0)
        yy, xx = np.mgrid[-5:6, -5:6]
        u, v = xx * math.cos(a) + yy * math.sin(a), -xx * math.sin(a) + yy * math.cos(a)
        g = np.exp(-((u / L_) ** 2 + (v / B_) ** 2))
        ring = np.exp(-(((np.hypot(u / L_, v / B_)) - 1.7) / .5) ** 2)
        print_[j - 5:j + 6, i - 5:i + 6] += (-g * .022 + ring * .006) * r.uniform(.5, 1)
    micro += print_ * (1 - pave)
    # regos de chuva atravessando os caminhos e descendo o campo
    rill = 1 - np.abs(fbm(np.stack([gx.ravel() * .35 + n1.ravel() * 1.2, np.zeros(gx.size), gz.ravel() + n3.ravel() * 2], 1), .55, 51, 3).reshape(gx.shape)) * 2
    micro -= smooth(.80, 1.0, rill) * .035 * (1 - pave) * smooth(.1, .5, dirt)

    # ------------------------------------------------ cascalho e cor
    edge = np.clip(dirt * (1 - dirt) * 4, 0, 1)
    gravel = np.clip(smooth(.05, .42, n1 * .55 + n3 * .55 + n2 * .25) * .75 * smooth(.15, .6, dirt) + edge * smooth(-.15, .35, n2 + n1 * .5) * .55 + smooth(.86, 1.0, rill) * .7 * dirt
                     - onroad * np.exp(-((np.abs(lat) - .68) / .16) ** 2) * .8 + crag * .55, 0, 1) * (1 - pen * .7)
    sand = smooth(.05, .40, -n1 * .5 - n3 * .5 + n2 * .1) * dirt
    c = np.ones(gx.shape + (3,))
    def dye(k, rgb):
        nonlocal c
        c = c * (1 + (np.array(rgb) - 1) * np.clip(k, 0, 1)[..., None])
    dye(.5 + n3 * 1.1 + n1 * .5, (1.12, 1.10, 1.06))
    dye(.5 - n3 * .9 - n2 * .5, (.84, .84, .85))
    dye(sand, (1.13, 1.11, 1.06))                 # pó claro acumulado
    dye(foot * .8 + soft_road * .35, (.95, .94, .93))
    dye(smooth(-.012, -.045, micro - blur(micro, 6)), (.74, .72, .70))   # fundo dos sulcos
    dye(smooth(.006, .02, micro - blur(micro, 6)), (1.10, 1.10, 1.08))
    dye(crag * (.6 + n1 * .5), (1.16, 1.15, 1.12))   # lajedo claro
    dye(soot, (.40, .39, .40))
    dye(damp * (1 - pave * .3), (.72, .72, .74))
    dye(pen * smooth(-.1, .5, n1 + n2 * .4), (.78, .72, .64))            # esterco e palha pisada
    dye(near * .7, (.84, .83, .78))                # folhas caídas
    dye(edge * .5, (.93, .92, .88))
    if OPEN:
        dye(arid * (.86 + n1 * .3), (1.52, 1.30, 1.06))        # areia
        dye(layer["Soil"] * (1 - layer["Floors"]) * (.8 + n1 * .4), (.80, .74, .68))   # terra preta do Nilo
        dye(layer["Floors"], (1.34, 1.22, 1.02))         # terreiro varrido
        dye(layer["Threshing"], (1.42, 1.28, .98))       # palha moída na eira
        dye(np.maximum(layer["Barley"], layer["Stubble"] * .8), (1.24, 1.10, .78))
        if R.level is not None:
            dye(smooth(.2, 2.5, R.shore(gx, gz)), (.62, .68, .66))
    # terra trazida para cima das lajes da praça, pelas beiras
    dye(pave * smooth(.95, .45, plaza) * .8 + pave * smooth(.1, .5, n1 + n2 * .3) * .6, (.90, .84, .76))
    d = np.gradient(micro, 1 / PX)
    inv = 1 / np.sqrt(d[1] ** 2 + d[0] ** 2 + 1)
    relief = np.stack([-d[1] * inv * .5 + .5, -d[0] * inv * .5 + .5, np.clip(.5 + micro * 6, 0, 1)], -1)
    return np.stack([dirt, pave, dryness], -1), np.dstack([np.clip(c * .5, 0, 1), gravel]), relief, wet


# ---------------------------------------------------------------- cenário fixo

class Scenery:
    def __init__(self):
        self.cells = {}

    def put(self, g, x, z, yaw=0.0, scale=1.0, y=None):
        k = (int(x // CELL), int(z // CELL))
        self.cells.setdefault(k, Geo()).merge(g, (x, h1(x, z) if y is None else y, z), yaw, scale)


def build_static(ground, gravel):
    v = Scenery()
    n = {}
    for p in props:
        i, x, z = p["id"], p["x"], p["y"]
        k = n[i] = n.get(i, 0) + 1
        if OPEN and place_open(v, i, x, z, k):
            continue
        s = int(x * 7 + z * 13)
        if i == "house_small":
            first = k == 1
            v.put(P.house(4.8, 4.2 if first else 3.15, 2.75 if first else 2.6, 3 if first else 8, windows=(-1.55,) if first else (1.5,), ladder=1.75 if first else None, canopy=False), x, z)
        elif i == "house_wide":
            v.put(P.house(6.4, 4.4, 2.95, 5, windows=(-2.1, 2.0), ladder=-1.25, canopy=True), x, z)
        elif i == "well":
            v.put(P.well(), x, z)
        elif i == "tent":
            v.put(P.tent(), x, z)
        elif i == "tent_plain":
            v.put(P.tent(plain=True), x, z)
        elif i.startswith("stall"):
            v.put(P.stall(i[6:], 1 if "prod" in i else 2), x, z)
        elif i in ("oven", "pots", "firepit", "firewood", "journal", "firepit_out", "branch_shelter", "camp_mats", "rock_shelter"):
            v.put(getattr(P, i)(), x, z)
        elif i == "sacks":
            v.put(P.sacks(k * 3), x, z, .2 * k)
        elif i == "jar":
            v.put(P.jar(k, 1.05 + .12 * (k % 3), .95 + .08 * (k % 2)), x, z, k * 1.7)
        elif i == "basket":
            v.put(P.basket(.27, .26, ("fig", "olive")[k % 2], k), x, z, k)
        elif i == "boundary_stone":
            v.put(P.boundary_stone(k), x, z, .15 * (-1) ** k)
        elif i == "rock_crest":
            v.put(P.rock_crest(k), x, z, .12 * (-1) ** k, .92 + .06 * (k % 4), h1(x, z - .5) - .06)
        elif i == "thorn_bush":
            v.put(P.thorn_bush(k), x, z, k * 1.9, .85 + .1 * (k % 4))
        elif i == "terrace_wall":
            split(v, P.drystone([(x - 1.5 + t * .5, z - .22 + .05 * math.sin(t * 1.3 + k)) for t in range(7)], .72, 50 + k, h1))
            for e in (-1, 1):   # pedras de amarração fecham as pontas
                ends = Geo()
                for j, (dz, y, s_) in enumerate(((-.17, .10, .29), (.17, .12, .27), (0, .42, .27), (.05, .66, .20))):
                    stone(ends, (0, y, dz), s_, "limestone", seed=760 + k * 9 + j + (4 if e > 0 else 0), squash=(.85, .85, 1), sub=2, dirt=.3 if j < 2 else .1)
                v.put(ends, x + e * 1.5, z - .22)
    if VILLAGE:
        fold(v)
    elif R.folder == "dothan":
        dothan_fold(v)
    if R.ground_layers:
        outcrops(v)
    if OPEN:
        long_walls(v)
        extras(v)
    else:
        walls(v)
    pebbles(v, ground, gravel)
    return v


# pisado em volta de cada peça (raio em m)
TROD = {"tent_worn": 3.1, "cloth_shelter": 2.2, "bread_stone_fire": 1.6, "firepit": 1.7, "skins_tripod": 1.0, "threshing_sledge": 1.5, "stone_bench": 1.2, "oven_plain": 1.5, "net_rack": 1.7, "fish_basket": .8,
        "storage_jars": 1.2, "saddle_quern": 1.1, "crowd_group_a": 2.2, "crowd_group_b": 2.0, "scribe_table": 1.4, "cave_mouth": 2.6}
# quem fica na altura da água
AFLOAT = ("boat_moored", "boat_far")
# peças que variam de um lugar para outro: giro e escala
LOOSE_YAW = {"sheaf": 1.7, "pithos": 1.3, "boundary_stone_plain": 2.1, "net_heap": 1.1, "fish_basket": 2.3, "reeds": 1.9, "papyrus_reeds": 1.4, "date_palm": 2.4, "mooring_stone": .6}


def place_open(v, i, x, z, k):
    """Peças de bl_props2.py, achadas pelo nome do objeto no 2D. Devolve se cuidou da peça."""
    if i.startswith("crowd_group"):
        return True   # gente de verdade: view3d.gd
    if i in ("dune", "tamarisk", "bush", "rock_big", "rock_small") or "_wall" in i or "fence" in i or (i.startswith("tree") and i != "tree_date_palm"):
        return i != "terrace_wall"
    name = {"tree_date_palm": "date_palm", "tent_worn": "tent_worn"}.get(i, i)
    fn = getattr(P2, name, None)
    if fn is None or name in ("jar", "basket", "sacks", "rock_shelter", "firepit"):
        return False
    y = R.level if i in AFLOAT else None
    if i in ("reeds", "papyrus_reeds") and R.level is not None:
        y = max(h1(x, z), R.level - .55)
    v.put(fn(k), x, z, k * LOOSE_YAW[name] if name in LOOSE_YAW else 0.0, 1.0, y)
    return True


def long_walls(v):
    """Muros do 2D, um bloco por metro, unidos em trechos contínuos."""
    kinds = {}
    for p in props:
        for end in ("_h", "_v"):
            if p["id"].endswith(end) and ("wall" in p["id"] or "fence" in p["id"]):
                kinds.setdefault((p["id"][:-2], end), []).append((p["x"], p["y"]))
    seed = 0
    for (kind, end), pts in sorted(kinds.items()):
        a = 0 if end == "_h" else 1
        pts.sort(key=lambda q: (round(q[1 - a], 2), q[a]))
        run = [pts[0]]
        for q in pts[1:] + [(1e9, 1e9)]:
            if abs(q[1 - a] - run[-1][1 - a]) < .1 and q[a] - run[-1][a] < 1.2:
                run.append(q)
                continue
            seed += 1
            if end == "_h":
                p0, p1 = (run[0][0] - .5, run[0][1] - .25), (run[-1][0] + .5, run[0][1] - .25)
            else:
                p0, p1 = (run[0][0], run[0][1] - 1.0), (run[0][0], run[-1][1])
            wall(v, kind, p0, p1, seed)
            run = [q]


def wall(v, kind, a, b, seed):
    L_ = math.hypot(b[0] - a[0], b[1] - a[1])
    if kind in ("stone_wall", "fold_wall", "basalt_wall"):
        k = max(2, int(L_ / .75) + 1)
        pts = [(a[0] + (b[0] - a[0]) * t + .05 * math.sin(t * 9 + seed), a[1] + (b[1] - a[1]) * t + .05 * math.sin(t * 11 + seed * 2)) for t in np.linspace(0, 1, k)]
        g = P.drystone(pts, {"stone_wall": 1.15, "fold_wall": 1.0, "basalt_wall": .95}[kind], 90 + seed, h1)
        if kind == "basalt_wall":
            from bl_common import PAL
            dark = (PAL["ash"] + .35) / 255
            g.col = [(c[0], c[1], dark, c[3]) for c in g.col]
        split(v, g)
        if kind == "fold_wall":   # galhos de espinho por cima, contra as feras
            for t in np.arange(.6, L_ - .3, 1.25):
                x, z = a[0] + (b[0] - a[0]) * t / L_, a[1] + (b[1] - a[1]) * t / L_
                v.put(P.thorn_bush(int(t * 3) + seed), x, z, t * 2.1, .72, h1(x, z) + .92)
        return
    fn = P2.mudbrick_wall if "mudbrick" in kind else P2.reed_fence
    parts = max(1, round(L_ / 6))
    yaw = math.atan2(-(b[1] - a[1]), b[0] - a[0])
    for i in range(parts):
        t = (i + .5) / parts
        x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        v.put(fn(L_ / parts + .02, seed=seed * 7 + i), x, z, yaw)


def extras(v):
    """O que cada paisagem pede e o 2D só desenha no chão."""
    t = tiles("Jetty")
    if t.any():
        zs, xs = np.nonzero(t)
        x0, x1, z0, z1 = xs.min() + .05, xs.max() + .95, zs.min(), zs.max() + 1
        for i, z in enumerate(np.arange(z0 + .12, z1, .245)):
            y = float(R.deck(np.array([x0 + 1]), np.array([z]))[0]) - .045
            g = Geo()
            block(g, (0, 0, 0), (x1 - x0 + .12 * math.sin(i * 2.3), .075, .225), "planks", 0, seed=i, rough=.05, dirt=.15, tilt=(0, .006 * math.sin(i * 1.7)))
            v.put(g, (x0 + x1) / 2, z, 0, 1, y)
        for z in np.arange(z0 + 1.2, z1, 1.6):
            for x in (x0 + .08, x1 - .08):
                g = Geo()
                tube(g, [(0, -2.6, 0), (.01, .1, 0), (0, .62, 0)], [.10, .095, .085], "wood", 7, wobble=.12, seed=int(z * 3 + x), dirt=.3, cap_pal="wood_light")
                v.put(g, x, z, 0, 1, R.level + .42)
    if R.folder == "hills":
        # passagem de lajes sobre o ribeiro
        for i in range(9):
            x = float(np.interp(21.5, R.zc, R.xc)) - 2.0 + i % 5 * 1.0
            g = Geo()
            stone(g, (0, 0, 0), .62, "limestone", seed=820 + i, squash=(1.0, .13, .8), sub=2, rough=.12, dirt=.2)
            z = 21.0 + (i // 5) * 1.05 + .15 * math.sin(i * 2)
            v.put(g, x, z, i * .8, 1, h1(x, z) - .015)
        r = np.random.default_rng(14)
        for i in range(120):   # seixos nas duas margens
            z = r.uniform(-8, H + 8)
            x = float(np.interp(z, R.zc, R.xc)) + r.choice([-1, 1]) * r.uniform(.8, 1.7)
            g = Geo()
            stone(g, (0, 0, 0), float(np.clip(r.gamma(4, .045), .07, .42)), "limestone", seed=840 + i, sub=1, dirt=.3)
            v.put(g, x, z, r.uniform(0, 6), 1, h1(x, z))
        for i in range(7):
            z = (2, 7, 12.5, 26, 31, 37, 42)[i]
            x = float(np.interp(z, R.zc, R.xc)) + (-1) ** i * 1.2
            v.put(P2.reeds(i + 2, h=1.05), x, z, i, 1)
    r = np.random.default_rng(23)
    for x0, z0, x1, z1, n in R.palms:
        for i in range(n):
            x, z = r.uniform(x0, x1), r.uniform(z0, z1)
            if not drowned(x, z):
                v.put(P2.date_palm(i, far=True), x, z, r.uniform(0, 6), float(r.uniform(.85, 1.25)), hm(x, z))


def fold(v):
    """Curral da aldeia, com o portão que o 2D deixa livre, e sinais de uso ao pé das casas."""
    f = P.fence_run([(29.0 - i * 1.17, 30.75) for i in range(3)] + [(25.5, 30.78)] + [(25.5 + .05 * math.sin(i), 30.75 + i * 1.0) for i in range(1, 7)] + [(25.5, 37.75)]
                    + [(25.5 + i * 1.11, 37.77 + .05 * math.sin(i * 2)) for i in range(1, 9)] + [(35.5, 37.75)] + [(35.5 + .05 * math.sin(i), 37.75 - i * 1.0) for i in range(1, 7)] + [(35.5, 30.75), (34.0, 30.78), (32.5, 30.72), (31.0, 30.75)], 2)
    hz = f.verts()
    ky = height(hz[:, 0], hz[:, 2])
    o = 0
    for a in f.v:
        a[:, 1] += ky[o:o + len(a)]
        o += len(a)
    split(v, f)
    gate = P.fence_run([(0, 0), (.85, .02), (1.75, 0)], 9)
    v.put(gate, 29.05, 30.55, 1.95)
    v.put(straw(), 32.6, 35.2)
    v.put(debris(4), 41.2, 10.15)
    v.put(debris(9), 13.5, 27.0)


def follow(v, f):
    """Assenta uma peça comprida no relevo e a distribui pelas células."""
    hz = f.verts()
    ky = height(hz[:, 0], hz[:, 2])
    o = 0
    for a in f.v:
        a[:, 1] += ky[o:o + len(a)]
        o += len(a)
    split(v, f)


def dothan_fold(v):
    """Curral de Dotã: cerca com a porteira ao norte, onde o 2D deixa passar."""
    w = lambda i: .06 * math.sin(i * 1.7)
    x0, x1, z0, z1 = 30.5, 40.5, 22.8, 30.8
    f = P.fence_run([(34.0 - i * 1.166, z0 + w(i)) for i in range(4)] + [(x0 + w(i), z0 + i) for i in range(1, 8)] + [(x0 + i * 1.111, z1 + w(i + 3)) for i in range(0, 10)]
                    + [(x1 + w(i + 5), z1 - i) for i in range(1, 8)] + [(x1 - i * 1.125, z0 + w(i + 2)) for i in range(0, 5)], 6)
    follow(v, f)
    v.put(P.fence_run([(0, 0), (.9, .02), (1.8, 0)], 12), 34.05, 22.6, 1.75)
    v.put(straw(), 37.8, 28.4)


def outcrops(v):
    """Lajes baixas de calcário onde o 2D pinta rocha: rentes ao chão, porque se anda por cima."""
    t = tiles("Rock")
    r = np.random.default_rng(57)
    n = tries = 0
    while n < 210 and tries < 6000:
        tries += 1
        x, z = r.uniform(.5, W - .5), r.uniform(.5, H - .5)
        if not t[int(z), int(x)] or R.trail.dist(x, z) < 1.7 or min(math.hypot(x - p["x"], z - p["y"]) for p in props) < 1.0 or drowned(x, z) or any(abs(x - p["x"]) < FOOT[p["id"]][0] and -FOOT[p["id"]][1] < z - p["y"] < .1 for p in houses):
            continue
        s = float(np.clip(r.gamma(5, .085), .16, .85))
        g = Geo()
        stone(g, (0, .0, 0), s, "limestone", seed=700 + n, squash=(1.35, .20 if s > .4 else .32, .95), sub=2 if s > .45 else 1, rough=.45, dirt=.25)
        low = min(h1(x + dx * s, z + dz * s) for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1), (0, 0)))
        v.put(g, x, z, r.uniform(0, 6.28), 1.0, low - .02)
        n += 1


def walls(v):
    """Muros de pedra seca fora da área jogável: terraços e beira da estrada."""
    if VILLAGE:
        runs = (([(-9 + t * 3.1, -1.6 - .8 * math.sin(t * .8)) for t in range(12)], .85), ([(29 + t * 3.2, -1.9 + .7 * math.sin(t * .7 + 1)) for t in range(12)], .95),
                ([(-1.4 + .4 * math.sin(t), 3 + t * 2.1) for t in range(8)], .8), ([(61.4 + .5 * math.sin(t), 2 + t * 2.1) for t in range(8)], .85),
                ([(-1.5 - .3 * math.sin(t), 24.4 + t * 2.0) for t in range(8)], .75), ([(61.5 + .4 * math.sin(t), 24.2 + t * 2.0) for t in range(8)], .8),
                ([(-6 + t * 2.9, 41.5 + .6 * math.sin(t * .9)) for t in range(11)], .7), ([(36 + t * 2.9, 41.6 + .7 * math.sin(t * .8 + 2)) for t in range(10)], .8))
    elif R.folder == "dothan":
        runs = (([(20 + t * 3.0, -2.8 - .7 * math.sin(t * .7)) for t in range(14)], .7), ([(66.0 + .6 * math.sin(t), 6 + t * 2.3) for t in range(9)], .8),
                ([(6 + t * 3.1, 42.4 + .7 * math.sin(t * .8)) for t in range(16)], .7))
    elif R.folder == "ridge":
        # restos de terraço na encosta sul e a oeste da subida
        runs = (([(20 + t * 2.9, 43.4 + .7 * math.sin(t * .8)) for t in range(9)], .7), ([(-3.4 + .5 * math.sin(t), 12 + t * 2.2) for t in range(7)], .75),
                ([(59.2 + .5 * math.sin(t), 17 + t * 2.3) for t in range(8)], .75))
    else:
        # terraços abandonados: trechos curtos, sem fechar a passagem de ninguém
        runs = (([(-8 + t * 2.9, -2.6 - .7 * math.sin(t * .7)) for t in range(10)], .75), ([(33 + t * 3.0, -3.0 + .8 * math.sin(t * .6 + 1)) for t in range(12)], .85),
                ([(4 + t * 3.1, 37.0 + .7 * math.sin(t * .8)) for t in range(9)], .7), ([(41 + t * 2.8, 36.6 + .6 * math.sin(t * .9 + 2)) for t in range(9)], .75))
    for i, (pts, h) in enumerate(runs):
        fine = []
        for a, b in zip(pts[:-1], pts[1:]):
            for t in np.linspace(0, 1, 5)[:-1]:
                fine.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        split(v, P.drystone(fine, h, 30 + i, h1))


def pebbles(v, ctrl, gravel):
    """Pedrinhas nas beiras dos caminhos, ao pé dos muros e das árvores, em grupos."""
    r = np.random.default_rng(41)
    n = 0
    while n < 620:
        x, z = r.uniform(X0 + 2, X1 - 2), r.uniform(Z0 + 2, Z1 - 2)
        i, j = int((x - X0) * PX), int((z - Z0) * PX)
        k = ctrl[j, i, 0]
        if drowned(x, z) or OPEN and tiles("Floors").any() and r.random() < .7 or ctrl[j, i, 1] > .2 or r.random() > .10 + 1.4 * k * (1 - k) * 2 + gravel[j, i] * .5 or any(abs(x - p["x"]) < FOOT[p["id"]][0] + .2 and -FOOT[p["id"]][1] < z - p["y"] < .1 for p in houses):
            continue
        g = Geo()
        for _ in range(int(r.integers(1, 5))):
            q = r.normal(0, .22, 2)
            stone(g, (q[0], -.006, q[1]), float(r.gamma(3, .013)) + .018, "limestone", seed=int(r.integers(999)), sub=0 if r.random() < .8 else 1, squash=(1, .62, .85), dirt=.35)
            n += 1
        v.put(g, x, z, r.uniform(0, 6))


def split(v, g):
    """Distribui uma peça comprida pelas células, face a face."""
    pos = g.verts()
    o = 0
    for i, f in enumerate(g.f):
        c = pos[f].mean(0)
        cell = v.cells.setdefault((int(c[0] // CELL), int(c[2] // CELL)), Geo())
        base = cell.n
        cell.v.append(pos[f])
        cell.f.append([base + j for j in range(len(f))])
        cell.n += len(f)
        cell.uv += g.uv[o:o + len(f)]
        cell.l2 += g.l2[o:o + len(f)]
        cell.col += g.col[o:o + len(f)]
        cell.flat.append(g.flat[i])
        o += len(f)


def straw():
    """Palha espalhada no curral."""
    g = Geo()
    lathe(g, [(.95, -.03), (.70, .10), (.35, .24), (0, .30)], "straw", 12, bumps=.28, seed=3, squash=.8)
    r = np.random.default_rng(5)
    for i in range(26):
        a, d = r.uniform(0, 6.28), r.uniform(.8, 1.9)
        x, z, b = math.cos(a) * d, math.sin(a) * d, r.uniform(0, 3.14)
        tube(g, [(x, .012, z), (x + math.cos(b) * .3, .02, z + math.sin(b) * .3)], .008, "straw", 3, caps=False)
    return g


def debris(seed):
    """Cacos de cerâmica, gravetos e pedrinhas: sinais de uso ao pé das casas."""
    g = Geo()
    r = np.random.default_rng(seed)
    for i in range(16):
        x, z = r.normal(0, .55, 2)
        k = i % 3
        if k == 0:
            block(g, (x, .012, z), (r.uniform(.05, .11), .014, r.uniform(.04, .08)), "terracotta", r.uniform(0, 6), seed=i, rough=.3, n=1, tilt=(r.uniform(-.2, .2), 0))
        elif k == 1:
            a = r.uniform(0, 6)
            tube(g, [(x, .012, z), (x + math.cos(a) * .16, .02, z + math.sin(a) * .16)], .009, "bark", 4, seed=i)
        else:
            stone(g, (x, .0, z), r.uniform(.03, .07), "limestone", seed=i + 40, sub=1)
    return g


# ---------------------------------------------------------------- terreno

def water_object():
    """Superfície da água, só onde há água. COR.r = profundidade / 3 m."""
    ex, ez = (np.unique(np.concatenate(a)) for a in grid_lines())
    st = .5 if R.fine else 1.0
    if R.fine:   # ribeiro: só dentro da área detalhada
        ex, ez = np.array([]), np.array([])
    ex = np.unique(np.concatenate([ex, np.arange(X0, X1 + st, st)]))
    ez = np.unique(np.concatenate([ez, np.arange(Z0, Z1 + st, st)]))
    gx, gz = np.meshgrid(ex, ez)
    d = R.shore(gx, gz)
    deep = np.clip((R.level - height(gx, gz)) / 3, 0, 1)
    k = len(ex)
    hot = np.maximum.reduce([d[:-1, :-1], d[1:, :-1], d[:-1, 1:], d[1:, 1:]]) > -.9
    ids, v, f, c = {}, [], [], []
    def at(j, i):
        if (j, i) not in ids:
            ids[(j, i)] = len(v)
            v.append((gx[j, i], R.level, gz[j, i]))
            c.append(deep[j, i])
        return ids[(j, i)]
    for j, i in zip(*np.nonzero(hot)):
        f.append((at(j, i), at(j + 1, i), at(j + 1, i + 1), at(j, i + 1)))
    g = Geo()
    g.add(v, f, 0, uv=[(p[0], p[2]) for p in v])
    g.col = [(c[i], 0 if R.fine else 1, 0, 1) for q in g.f for i in q]
    print("água:", len(f), "quadros")
    return g.to_object("water", sharp=180)


def terrain_objects():
    """Malha em blocos. COR.b = 1 nas serras do fundo (só silhueta e neblina)."""
    obs = []

    def surface(gx, y, gz, name, far=0.0, wrap=False):
        rows, k = gx.shape
        v = np.stack([gx, y, gz], -1).reshape(-1, 3)
        f = [(j * k + i, (j + 1) * k + i, (j + 1) * k + i + 1, j * k + i + 1) for j in range(rows - 1) for i in range(k - 1)]
        dx, dz = np.gradient(v.reshape(rows, k, 3), axis=1), np.gradient(v.reshape(rows, k, 3), axis=0)
        nrm = np.cross(dz, dx).reshape(-1, 3)
        nrm *= np.sign(nrm[:, 1:2])
        nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
        g = Geo()
        if np.cross(v[f[0][1]] - v[f[0][0]], v[f[0][3]] - v[f[0][0]])[1] < 0:
            f = [q[::-1] for q in f]
        g.add(v, f, 0, uv=np.stack([v[:, 0], v[:, 2]], 1))
        g.col = [(1, 0, far, 1)] * len(g.col)
        ob = g.to_object(name, sharp=180)
        ob.data.normals_split_custom_set_from_vertices(np.stack([nrm[:, 0], -nrm[:, 2], nrm[:, 1]], 1).tolist())
        obs.append(ob)

    def grid(xs, zs, name, half=False):
        gx, gz = np.meshgrid(xs, zs)
        y = height(gx, gz)
        if half:   # na beira do bloco a malha é a do vizinho, de metro em metro
            for e in (y[0], y[-1], y[:, 0], y[:, -1]):
                e[1:-1:2] = (e[:-2:2] + e[2::2]) / 2
        surface(gx, y, gz, name)
    for j in range(3):
        for i in range(4):
            bx, bz = X0 + i * BW, Z0 + j * BH
            half = OPEN and R.fine and (R.shore(*np.meshgrid(np.arange(bx, bx + BW + 1), np.arange(bz, bz + BH + 1))) > -.5).any()
            st = .5 if half else 1.0
            grid(np.arange(bx, bx + BW + st, st), np.arange(bz, bz + BH + st, st), f"in_{i}_{j}", half)
    ex, ez = grid_lines()
    cut = lambda a: [a[:len(a) // 2 + 1], a[len(a) // 2:]]
    xs, zs = cut(ex[0]) + [ex[1]] + cut(ex[2]), cut(ez[0]) + [ez[1]] + cut(ez[2])
    for j in range(5):
        for i in range(5):
            if i == 2 and j == 2:
                continue
            grid(xs[i], zs[j], f"out_{i}_{j}")
    if OPEN and R.level is not None:
        obs.append(water_object())
    # duas fileiras de serras, cada vez mais azuis: dão a profundidade do vale
    for k, (r0, r1, top, seed) in enumerate(((285, 430, 78, 5), (440, 590, 150, 9))):
        a = np.linspace(0, 2 * math.pi, 133)
        q = np.linspace(0, 1, 7)
        A, Q = np.meshgrid(a, q)
        dist = r0 + (r1 - r0) * Q
        ca, sa = np.cos(A), np.sin(A)
        m = fbm(np.stack([ca.ravel() * 4.2, Q.ravel() * .8, sa.ravel() * 4.2], 1), 1.0, seed + R.seed, 4).reshape(A.shape)
        n = 1 - np.abs(fbm(np.stack([ca.ravel() * 9, Q.ravel() * 1.6, sa.ravel() * 9], 1), 1.0, seed + 3 + R.seed, 3).reshape(A.shape)) * 1.6
        low = 1 - .72 * np.exp(-(sa / .13) ** 2)  # o vale continua aberto a leste e oeste
        y = -4 + top * smooth(0, .72, Q) * (.62 + .42 * m + .20 * n) * low
        y[-1] *= .8
        surface(CX + ca * dist, y, CZ + sa * dist, f"far_{k}", 1.0)
    return obs


CX, CZ = W / 2, H / 2


# direção até o sol/lua em cada fase: (x leste, z sul, elevação em graus). Igual a sky_light.gd.
SUN = {"morning": (.90, .44, 22), "day": (-.42, .91, 48), "evening": (-.93, .36, 15), "night": (.35, .94, 58)}


def bake_ground(ctrl, leaf_objs):
    """Oclusão e sombra do sol no chão, assadas em imagem: devolve (oclusão, sombra das 4 fases)."""
    st = .5 if OPEN and R.fine else 1.0
    xs, zs = np.arange(X0, X1 + .1, st), np.arange(Z0, Z1 + .1, st)
    gx, gz = np.meshgrid(xs, zs)
    v = np.stack([gx, height(gx, gz), gz], -1).reshape(-1, 3)
    k = len(xs)
    g = Geo()
    g.add(v, [(j * k + i, (j + 1) * k + i, (j + 1) * k + i + 1, j * k + i + 1) for j in range(len(zs) - 1) for i in range(k - 1)], 0,
          uv=[((x - X0) / (X1 - X0), 1 - (z - Z0) / (Z1 - Z0)) for x, _, z in v])
    ob = g.to_object("ground", sharp=180)
    ob.data.uv_layers["UVMap"].data.foreach_set("uv", np.asarray([(u, w) for u, w in g.uv], np.float32).ravel())
    ob.data.uv_layers.active = ob.data.uv_layers["UVMap"]
    img = bpy.data.images.new("ao", ctrl.shape[1], ctrl.shape[0], float_buffer=True)
    m = bpy.data.materials.new("bake")
    m.use_nodes = True
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    m.node_tree.nodes.active = t
    ob.data.materials.append(m)
    sc = cycles(20)
    sc.world.light_settings.distance = 3.2
    sc.render.bake.margin = 2
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type="AO", target="IMAGE_TEXTURES")
    a = np.empty(ctrl.shape[0] * ctrl.shape[1] * 4, np.float32)
    img.pixels.foreach_get(a)
    ao = blur(np.clip(a.reshape(ctrl.shape[0], ctrl.shape[1], 4)[..., 0], 0, 1), 2)
    # segundo passe curto: a sombra de contato que prende cada objeto no chão
    sc.world.light_settings.distance = .55
    bpy.ops.object.bake(type="AO", target="IMAGE_TEXTURES")
    img.pixels.foreach_get(a)
    ao = ao * (.45 + .55 * blur(np.clip(a.reshape(ctrl.shape[0], ctrl.shape[1], 4)[..., 0], 0, 1), 1))
    # folhas recortadas de verdade: a sombra das copas fica rendada
    leaf = bpy.data.materials.new("leaf")
    leaf.use_nodes = True
    nt = leaf.node_tree
    tx, tr, df, mx = (nt.nodes.new(x) for x in ("ShaderNodeTexImage", "ShaderNodeBsdfTransparent", "ShaderNodeBsdfDiffuse", "ShaderNodeMixShader"))
    tx.image = bpy.data.images.load(os.path.join(ASSETS, "textures", "foliage.png"))
    nt.links.new(tx.outputs[1], mx.inputs[0])
    nt.links.new(tr.outputs[0], mx.inputs[1])
    nt.links.new(df.outputs[0], mx.inputs[2])
    nt.links.new(mx.outputs[0], nt.nodes["Material Output"].inputs[0])
    for o in leaf_objs:
        o.data.materials.append(leaf)
    lamp = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    bpy.context.scene.collection.objects.link(lamp)
    lamp.data.energy = 1
    lamp.data.angle = math.radians(1.6)
    sc.cycles.samples = 12
    sc.cycles.transparent_max_bounces = 24
    sc.render.bake.use_pass_direct, sc.render.bake.use_pass_indirect, sc.render.bake.use_pass_color = True, False, False
    masks = []
    from mathutils import Vector
    for k in ("morning", "day", "evening", "night"):
        x, z, el = SUN[k]
        n = math.hypot(x, z)
        d = Vector((x / n * math.cos(math.radians(el)), -z / n * math.cos(math.radians(el)), math.sin(math.radians(el))))
        lamp.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        bpy.ops.object.bake(type="DIFFUSE", target="IMAGE_TEXTURES")
        img.pixels.foreach_get(a)
        m = a.reshape(ctrl.shape[0], ctrl.shape[1], 4)[..., 0]
        lo, hi = np.percentile(m, 2), np.percentile(m, 95)
        masks.append(blur(np.clip((m - lo) / (hi - lo), 0, 1), 1))
    bpy.data.objects.remove(lamp)
    bpy.data.objects.remove(ob)
    return ao, np.stack(masks, -1)


# ---------------------------------------------------------------- vegetação

def on_trail(x, z, wide):
    return R.trail_x is not None and z < 1 and abs(x - float(R.far_trail(z))) < wide


def drowned(x, z):
    """Dentro da água ou na beira dela."""
    return OPEN and R.level is not None and float(R.shore(np.array([x]), np.array([z]))[0]) > -1.2


def dry_at(x, z):
    return float(R.sand(np.array([x]), np.array([z]))[0]) if OPEN else 0.0


def crops(ctrl, r):
    """Lavoura em pé, restolho e o verde das hortas, em fileiras."""
    out = {}
    shore = lambda x, z: R.level is not None and float(R.shore(np.array([x]), np.array([z]))[0]) > -.5
    for name, kind, gap, along, size in (("Barley", "barley", .42, .34, 1.75), ("Stubble", "stubble", .55, .42, .50), ("Green", "crop", .50, .42, 1.05)):
        if name == "Green" and R.folder not in ("egypt", "granaries"):
            continue
        t = tiles(name)
        rows = []
        for z in np.arange(gap / 2, H, gap):
            for x in np.arange(.1, W, along):
                x_, z_ = x + r.normal(0, .06), z + r.normal(0, .035) + .06 * math.sin(x * .7)
                if not (0 <= x_ < W and 0 <= z_ < H) or not t[int(z_), int(x_)]:
                    continue
                if r.random() < .06 or shore(x_, z_) or min((math.hypot(x_ - p["x"], z_ - p["y"] + .1) for p in props), default=9) < .45:
                    continue
                rows.append((x_, z_, r.uniform(-.35, .35) + (3.14159 if r.random() < .5 else 0), size * r.uniform(.82, 1.14)))
        if rows:
            out[kind] = rows
    return out


def vegetation(ctrl, wet):
    r = np.random.default_rng(77)
    trees, bushes, rocks, shrubs = [], [], [], []
    age = lambda: float(np.clip(r.normal(1.0, .15), .70, 1.34))
    for p in props:
        i, x, z = p["id"], p["x"], p["y"]
        yaw = round(float(r.uniform(0, 6.283)), 3)
        if i == "tree_date_palm":
            continue   # malha do cenário (bl_props2.date_palm)
        if i == "tamarisk":
            bushes.append([f"bush_{'ab'[int(r.integers(2))]}", x, z, yaw, round(float(r.uniform(2.0, 2.6)), 3)])
        elif i.startswith("tree"):
            sp = ["olive_a", "olive_b"] if "olive" in i else ["oak_a", "oak_b", "oak_b"]
            trees.append([sp[int(r.integers(len(sp)))], x, z, yaw, round(age() * {"tree_sycamore": 1.35, "tree_acacia": .82}.get(i, 1), 3)])
        elif i == "bush":
            bushes.append([f"bush_{'abcd'[int(r.integers(4))]}", x, z, yaw, round(float(r.uniform(.85, 1.35)), 3)])
        elif i in ("rock_big", "rock_small"):
            rocks.append([f"{i}_{int(r.integers(3))}", x, z, yaw, round(float(r.uniform(.85, 1.1)), 3)])
    # nas colinas: bosque nas ravinas e encostas frescas, olival plantado nos terraços baixos
    n = tries = 0
    while n < (R.trees if OPEN else 640) and tries < 60000:
        tries += 1
        x, z = r.uniform(CX - 180, CX + 180), r.uniform(CZ - 190, CZ + 180)
        d = float(outside(np.array([x]), np.array([z]))[0])
        road = float(R.far_road(x))
        if d < 3 or abs(z - road) < 4.5 + d * .02 or on_trail(x, z, 2.2) or drowned(x, z):
            continue
        gully, slope = float(hills("gully", x, z)), float(hills("slope", x, z))
        if slope > .85:
            continue
        cl = float(fbm([[x, 0, z]], .032, 90, 3)[0])
        k = .10 + .95 * gully + 1.5 * max(0, cl) + (.25 if z > CZ + 1 else 0)
        k *= math.exp(-d / 95)
        orch = d < 48 and slope < .34 and float(vnoise([[x, 0, z]], .022, 95)[0]) > .15
        if r.random() > (.75 if orch else k):
            continue
        if orch:
            x, z = round(x / 5.2) * 5.2 + r.uniform(-.8, .8), round(z / 5.2) * 5.2 + r.uniform(-.8, .8)
        if min([99] + [math.hypot(x - t[1], z - t[2]) for t in trees]) < (3.4 if orch else 1.9) or outside(np.array([x]), np.array([z]))[0] < 2.5:
            continue
        trees.append([("olive_a", "olive_b")[n % 2] if orch or r.random() < .12 else ("oak_a", "oak_b", "oak_b")[int(r.integers(3))], round(x, 2), round(z, 2), round(float(r.uniform(0, 6.283)), 3), round(float(np.clip(r.normal(1.02, .24), .55, 1.6)), 3)])
        n += 1
    # moitas: algumas de verdade perto da borda, o resto como fotos ao longe
    n = tries = 0
    while n < (R.shrubs if OPEN else 900) and tries < 40000:
        tries += 1
        x, z = CX + r.normal(0, 62), CZ + r.normal(0, 55)
        d = float(outside(np.array([x]), np.array([z]))[0])
        if d < 1.0 or d > 125 or abs(z - float(R.far_road(x))) < 3.2 + d * .03 or on_trail(x, z, 1.4) or drowned(x, z):
            continue
        gully, cl = float(hills("gully", x, z)), float(fbm([[x, 0, z]], .09, 99, 3)[0])
        if r.random() > (.16 + .5 * gully + 1.3 * max(0, cl)) * (1 - .55 * dry_at(x, z)):
            continue
        row = [f"bush_{'aabbbccdd'[int(r.integers(9))]}", round(x, 2), round(z, 2), round(float(r.uniform(0, 6.283)), 3), round(float(np.clip(r.gamma(6, .19), .5, 2.1)), 3)]
        (bushes if d < 5.5 else shrubs).append(row)
        n += 1
    for _ in range(R.loose_rocks if OPEN else 46):
        x, z = r.uniform(X0 + 1, X1 - 1), r.uniform(Z0 + 1, Z1 - 1)
        d = float(outside(np.array([x]), np.array([z]))[0])
        if d > 1.2 and abs(z - float(R.far_road(x))) > 2.6 and not on_trail(x, z, 1.4) and not drowned(x, z):
            s_ = float(r.uniform(.7, 1.5))
            rocks.append([f"rock_{'big' if s_ > 1.05 else 'small'}_{int(r.integers(3))}", round(x, 2), round(z, 2), round(float(r.uniform(0, 6.283)), 3), round(s_, 3)])
    # capim: verde onde há umidade, palha no seco, ralo na terra batida; junta-se nas beiras,
    # ao pé de pedras, muros e cercas, e nunca nasce no calçamento
    solid = [(p["x"] - w, p["x"] + w, p["y"] - d, p["y"] + .1) for p in houses for w, d in [FOOT[p["id"]]]]
    solid += [(p["x"] - 2.5, p["x"] + 2.5, p["y"] - 2.8, p["y"] + .2) for p in props if p["id"].startswith("tent")] if not VILLAGE else [(10.0, 15.0, 22.2, 25.2)]
    if R.ground_layers:
        half = {"rock_shelter": (2.2, 2.9), "camp_mats": (1.0, 1.6), "rock_crest": (1.3, 1.3)}
        solid += [(p["x"] - half[p["id"]][0], p["x"] + half[p["id"]][0], p["y"] - half[p["id"]][1], p["y"] + .1) for p in props if p["id"] in half]
        if R.spring:
            solid.append((R.spring[0] - 1.2, R.spring[0] + 1.2, R.spring[1] - .8, R.spring[1] + .6))
    shelter = [(q[1], q[2], .9) for q in rocks + bushes]
    if VILLAGE:
        shelter += [(25.5, 30.8 + i, .5) for i in range(8)] + [(35.5, 30.8 + i, .5) for i in range(8)] + [(25.5 + i, 37.8, .5) for i in range(11)]
    sx, sz = np.array([q[0] for q in shelter]), np.array([q[1] for q in shelter])
    grass = {k: [] for k in ("grass", "grass_dry", "poppy", "yellow", "white")}
    N = 62000
    xs, zs, u = r.uniform(X0 + .5, X1 - .5, N), r.uniform(Z0 + .5, Z1 - .5, N), r.uniform(0, 1, N)
    q = np.stack([xs, xs * 0, zs], 1)
    clump, fine, fl, kind = fbm(q, .38, 60, 3), fbm(q, 1.6, 61, 2), fbm(q, .10, 64, 2), r.uniform(0, 1, N)
    for i in range(N):
        x, z = xs[i], zs[i]
        iy, ix = int((z - Z0) * PX), int((x - X0) * PX)
        c = ctrl[iy, ix]
        m = wet[iy, ix]
        near = float(np.exp(-((sx - x) ** 2 + (sz - z) ** 2) / .5).max())
        edge = c[0] * (1 - c[0]) * 4
        dens = max(0, 1 - c[0] * 1.22) * (1 - min(1, c[1] * 1.7)) * np.clip(.16 + 1.7 * (clump[i] + .10) + fine[i] * .5 + m * .25, .03, 1)
        dens = max(dens, near * .6 * (1 - c[1])) + edge * .16 * (1 - c[1])
        if u[i] > dens * 1.15 or any(a < x < b and e < z < f for a, b, e, f in solid):
            continue
        if fl[i] > .16 and m > .30 and kind[i] < .20 and c[0] < .4:
            k = ("poppy", "yellow", "white")[int(vnoise([[x, 0, z]], .16, 71)[0] * 1.5 + 1.5) % 3]
        else:
            k = "grass" if kind[i] < smooth(.70, .36, c[2]) * .92 + .06 else "grass_dry"
        size = .40 + .62 * np.clip(.35 + clump[i] * 1.2 + near * .3, 0, 1) * r.uniform(.6, 1.25)
        grass[k].append((x, z, r.uniform(0, 6.283), size * (1 - .35 * c[0])))
    if OPEN:
        lay = [tiles(k) for k in ("Barley", "Stubble", "Threshing", "Floors", "Jetty")]
        keep = lambda q: not (0 <= q[0] < W and 0 <= q[1] < H and any(t[int(q[1]), int(q[0])] for t in lay))
        for k in grass:
            grass[k] = [q for q in grass[k] if keep(q) and (R.level is None or float(R.shore(np.array([q[0]]), np.array([q[1]]))[0]) < -.6)]
        grass.update(crops(ctrl, r))
    return trees, bushes, rocks, grass, shrubs


UNIT = 800 if X1 - X0 <= 81 else 700


def pack(rows):
    """[(x, z, giro, escala)] em uint16: 1/UNIT m a partir do canto da região."""
    a = np.array(rows, float).reshape(-1, 4)
    np.random.default_rng(1).shuffle(a)
    q = np.stack([(a[:, 0] - X0) * UNIT, (a[:, 1] - Z0) * UNIT, a[:, 2] / 6.2832 * 65535, a[:, 3] * 20000], 1)
    return base64.b64encode(np.clip(q, 0, 65535).astype("<u2").tobytes()).decode()


def main():
    reset()
    ctrl, tint, relief, wet = control()
    v = build_static(ctrl, tint[..., 3])
    trees, bushes, rocks, grass, shrubs = vegetation(ctrl, wet)
    for n, x, z, yaw, sc in rocks:
        i = int(n[-1])
        v.put(P.rock(30 + i * 7, .62, True) if "big" in n else P.rock(61 + i * 5, .33, False), x, z, yaw, sc)
    statics = []
    for (i, j), g in sorted(v.cells.items()):
        ob = g.to_object(f"cell_{i}_{j}".replace("-", "m"))
        statics.append(ob)
    print("cenário:", sum(g.tris() for g in v.cells.values()), "tris em", len(statics), "células")
    # copas e arbustos só para a oclusão e a sombra (nível médio), apagados depois
    lib, big, stems = {}, {}, {}
    for n, x, z, yaw, s in trees + bushes:
        if X0 - 2 < x < X1 + 2 and Z0 - 2 < z < Z1 + 2:
            if n not in lib:
                lib[n] = bl_plants.geometry(n, 1)
            c = (int(x // 20), int(z // 20))
            stems.setdefault(c, Geo()).merge(lib[n][0], (x, h1(x, z), z), yaw, s)
            big.setdefault(c, Geo()).merge(lib[n][1], (x, h1(x, z), z), yaw, s)
    leaf_objs = [g.to_object(f"occ_{i}") for i, g in enumerate(big.values())]
    temp = leaf_objs + [g.to_object(f"stem_{i}") for i, g in enumerate(stems.values())]
    # o assamento do chão é a parte lenta: reaproveitado com "-- --keep-ground" quando só os objetos mudam
    cache = os.path.join(ART, "cache", "ground_%s.npz" % R.folder)
    if "--keep-ground" in sys.argv and os.path.exists(cache):
        z = np.load(cache)
        ao, sun = z["ao"], z["sun"]
    else:
        ao, sun = bake_ground(ctrl, leaf_objs)
        np.savez(cache, ao=ao, sun=sun)
    ground = terrain_objects()

    def lift(k, x, y, z):
        # o pano da tenda e dos toldos deixa passar um pouco de luz para dentro
        for t in props:
            if t["id"].startswith("tent"):
                inside = (np.abs(x - t["x"]) < 2.6) & (z > t["y"] - 3.1) & (z < t["y"] + .5) & (y < 2.2 + max(0, h1(t["x"], t["y"])))
                k = np.where(inside, np.maximum(k * 1.15, .20) + .10, k)
        for q in props:
            if q["id"].startswith("stall"):
                under = (np.abs(x - q["x"]) < 1.7) & (z > q["y"] - 1.9) & (z < q["y"] + .5) & (y < 2.4)
                k = np.where(under, k + .10, k)
        return k
    bake_vertex_ao(statics, 1.6, 20, floor=.06, sky=True, lift=lift)
    bake_vertex_sun(statics, list(SUN.values()))
    for o in temp:
        bpy.data.objects.remove(o)
    out = os.path.join(OUT, R.folder)
    export(statics, os.path.join(out, R.folder + "_static.glb"))
    from bl_common import material
    for o in ground:
        o.data.materials.clear()
        o.data.materials.append(material("water" if o.name.startswith("water") else "terrain"))
    export(ground, os.path.join(out, "terrain.glb"))
    # mapas do chão: Blender grava de baixo para cima
    for name, px in (("control", np.concatenate([ctrl[::-1], ao[..., None]], -1)), ("ground", tint[::-1]), ("relief", np.dstack([relief, np.ones(relief.shape[:2])])[::-1]), ("sun_mask", sun)):
        img = bpy.data.images.new(name, ctrl.shape[1], ctrl.shape[0], alpha=name != "relief")
        img.colorspace_settings.name = "Non-Color"
        img.alpha_mode = "CHANNEL_PACKED"
        img.pixels.foreach_set(px.astype(np.float32).ravel())
        img.filepath_raw = os.path.join(out, name + ".png")
        img.file_format = "PNG"
        img.save()
    hx, hz = np.meshgrid(np.arange(X0, X1 + .01, .5), np.arange(Z0, Z1 + .01, .5))
    hh = height(hx, hz)
    if OPEN:
        hh = np.maximum(hh, R.deck(hx, hz))
    lo, hi = float(hh.min()), float(hh.max())
    place = lambda rows: [[t[0], t[1], round(hm(t[1], t[2]), 2), *t[2:]] for t in rows]
    extra = {"water": R.level} if OPEN and R.level is not None else {}
    data = {**extra, "layout_hash": LAYOUT["hash"], "unit": UNIT, "rect": [X0, Z0, X1, Z1], "hills": [float(HILLS["x0"]), float(HILLS["z0"]), float(HILLS["cell"]) * HILLS["h"].shape[0]],
            "height": {"step": .5, "w": hx.shape[1], "h": hx.shape[0], "min": lo, "max": hi, "data": base64.b64encode(((hh - lo) / (hi - lo) * 65535).astype("<u2").tobytes()).decode()},
            "trees": place(trees), "bushes": place(bushes), "shrubs": place(shrubs),
            "grass": {k: pack(x) for k, x in grass.items() if x}}
    json.dump(data, open(os.path.join(out, R.folder + ".json"), "w", encoding="utf8", newline="\n"), separators=(",", ":"))
    print("árvores", len(trees), "arbustos", len(bushes), "moitas", len(shrubs), "pedras", len(rocks), "capim", {k: len(x) for k, x in grass.items()}, "terreno tris", sum(len(o.data.polygons) * 2 for o in ground))


# ---------------------------------------------------------------- casario ao fundo

# pasta -> (estilo, centro x, centro z, meia largura, meio fundo, casas). Belém é um povoado
# pequeno; as casas egípcias ficam na beira do deserto, fora da terra que o rio alaga.
TOWNS = {"hills": ("judea", 14, -27, 30, 13, 20), "fields": ("judea", 34, -62, 34, 20, 26), "night": ("judea", 30, -60, 34, 20, 26),
         "egypt": ("egypt", 24, -44, 58, 20, 90), "granaries": ("egypt", 34, -46, 50, 18, 74)}


def far_house(style, w, d, h, r, tone):
    """Casa vista de longe: paredes, parapeito, terraço rebaixado, porta e janelas. Sem interior."""
    g = Geo()
    wall = "fieldstone" if style == "judea" and tone < .4 else "plaster"
    pal = "cream" if tone > .88 else "none"
    foot, t, lip = 3.2, .26, .45

    def box(x, z, y0, y1, w, d, lean=.0):
        a = np.array([[-w / 2, 0], [w / 2, 0], [w / 2, -d], [-w / 2, -d]]) + [x, z]
        c = a.mean(0)
        up = c + (a - c) * (1 - lean)
        inn = c + (up - c) * [1 - 2 * t / w, 1 - 2 * t / d]
        v = [(*q, y) for ring, y in ((a, y0), (up, y1), (inn, y1), (inn, y1 - lip)) for q in ring]
        v = [(x_, y, z_) for x_, z_, y in v]
        f = [(k * 4 + i, k * 4 + (i + 1) % 4, (k + 1) * 4 + (i + 1) % 4, (k + 1) * 4 + i) for k in range(3) for i in range(4)]
        # cada face com vértices próprios: canto vivo e luz assada sem vazar
        for q in f:
            g.add([v[i] for i in q], [(0, 1, 2, 3)], wall, pal=pal, dirt=.25)
        g.add(v[12:16], [(0, 1, 2, 3)], "dirt", dirt=.35)

    def hole(x, y0, y1, hw, z=.03):
        g.add([(x - hw, y0, z), (x + hw, y0, z), (x + hw, y1, z), (x - hw, y1, z)], [(0, 1, 2, 3)], "wood", pal="char", ao=.35)
    box(0, 0, -foot, h, w, d, .03 if style == "egypt" else .015)
    hole(r.uniform(-w * .22, w * .22), -.1, 1.85, .45, .02)
    for x in (-w * .36, w * .36):
        if r.random() < .7:
            hole(x, h * .60, h * .60 + .45, .20, .0 if style == "egypt" else .02)
    if r.random() < (.30 if style == "egypt" else .12):   # um cômodo no terraço
        k = r.uniform(.42, .6)
        box(-w * (1 - k) / 2 * (1 if r.random() < .5 else -1), -d * .35, h - .5, h + 2.1, w * k, d * .6)
    if r.random() < .45:   # pátio murado na frente
        a = r.uniform(2.0, 3.2)
        for x0, x1, z0, z1 in ((-w / 2, -w / 2 + .3, 0, a), (w / 2 - .3, w / 2, 0, a), (-w / 2, -.7, a - .3, a), (.7, w / 2, a - .3, a)):
            block(g, ((x0 + x1) / 2, .1, (z0 + z1) / 2), (x1 - x0, 2.4, z1 - z0), wall, pal=pal, n=1, rough=0, dirt=.3)
    return g


def town():
    """Grava <pasta>_town.glb: o casario distante, uma malha só, sem colisão. O mapa jogável vem do 2D."""
    reset()
    style, cx, cz, hw, hd, want = TOWNS[R.folder]
    r = np.random.default_rng(R.seed + 71)
    data = json.load(open(os.path.join(OUT, R.folder, R.folder + ".json"), encoding="utf8"))
    green = np.array([[t[1], t[3]] for t in data["trees"]], float).reshape(-1, 2)
    spots = []
    if style == "egypt":   # quadras retas com ruas de través, algumas falhas
        for j, z in enumerate(np.arange(cz + hd, cz - hd, -8.6)):
            for i, x in enumerate(np.arange(cx - hw, cx + hw, 6.3)):
                spots.append((x + (i // 4) * 2.6 - hw * .1, z - (j // 2) * 2.2, r.normal(0, .02)))
    else:                  # povoado que cresceu na encosta, casas voltadas para o vale
        for _ in range(4000):
            q = r.normal(0, .48, 2)
            spots.append((cx + q[0] * hw, cz + q[1] * hd, r.normal(0, .22)))
    whole, put = Geo(), []
    order = sorted(spots, key=lambda q: math.hypot((q[0] - cx) / hw, (q[1] - cz) / hd) + r.uniform(0, .35)) if style == "egypt" else spots
    for x, z, yaw in order:
        if len(put) >= want:
            break
        w, d = (r.uniform(4.6, 5.9), r.uniform(5.2, 7.2)) if style == "egypt" else (r.uniform(4.2, 5.6), r.uniform(3.6, 4.8))
        if z > Z0 - 3 or drowned(x, z) or on_trail(x, z, 3.0) or abs(z - float(R.far_road(x))) < 6:
            continue
        ys = [hm(x + a * w / 2, z + b) for a in (-1, 1) for b in (0, -d)]
        if max(ys) - min(ys) > (2.0 if style == "egypt" else 2.8):
            continue
        gap = 0 if style == "egypt" else 5.6
        if any(math.hypot(x - a, (z - b) * 1.05) < gap for a, b in put):
            continue
        if len(green) and np.min(np.hypot(green[:, 0] - x, green[:, 1] - z + d / 2)) < (1.8 if style == "egypt" else 3.2):
            continue
        whole.merge(far_house(style, w, d, r.uniform(2.6, 3.3), r, r.random()), (x, max(ys) - .1, z), yaw, 1)
        put.append((x, z))
    ob = whole.to_object("town", sharp=30)
    bake_vertex_ao([ob], 3.0, 24, floor=.10, sky=True)
    bake_vertex_sun([ob], list(SUN.values()))
    print("casario:", len(put), "casas,", whole.tris(), "tris")
    export([ob], os.path.join(OUT, R.folder, R.folder + "_town.glb"))


if "--town" in sys.argv:
    town()
else:
    main()
