"""Objetos de cenário (origem = "pés" do objeto no mapa 2D; frente para +z/sul)."""
import math

import numpy as np

from bl_common import Geo, block, cloth, fbm, lathe, loft, smooth, stone, tube, vnoise

R = np.random.default_rng


def nz(x, y, z, f=1.0, s=0):
    return float(vnoise([[x, y, z]], f, s)[0])


# ---------------------------------------------------------------- casas

def house(w=4.8, d=4.2, h=2.75, seed=0, door_x=0.0, windows=(), ladder=None, canopy=False, roof_items=True):
    """Casa de pedra e reboco de barro, telhado plano com parapeito e pontas de vigas."""
    g = Geo()
    rng = R(seed)
    r = .16
    # contorno arredondado, percorrido a partir do canto sudoeste para leste
    xs = [-w / 2 + r]
    openings = [(door_x - .5, door_x + .5, -1, 1.92)] + [(x - .24, x + .24, 1.55, 1.98) for x in windows]
    marks = sorted({round(m, 4) for o in openings for m in o[:2]})
    for m in marks + [w / 2 - r]:
        k = max(1, round((m - xs[-1]) / .38))
        xs += list(np.linspace(xs[-1], m, k + 1)[1:])
    per = [(x, 0.0) for x in xs]
    n_front = len(per)

    def corner(cx, cz, a0):
        return [(cx + r * math.cos(a), cz + r * math.sin(a)) for a in np.linspace(a0, a0 - math.pi / 2, 4)[1:-1]]
    per += corner(w / 2 - r, -r, math.pi / 2) + [(w / 2, z) for z in np.linspace(-r, -d + r, max(3, round(d / .5)))]
    per += corner(w / 2 - r, -d + r, 0) + [(x, -d) for x in np.linspace(w / 2 - r, -w / 2 + r, max(3, round(w / .55)))]
    per += corner(-w / 2 + r, -d + r, -math.pi / 2) + [(-w / 2, z) for z in np.linspace(-d + r, -r, max(3, round(d / .5)))]
    per += corner(-w / 2 + r, -r, math.pi)
    per = np.array(per)
    m = len(per)
    nxt, prv = np.roll(per, -1, 0), np.roll(per, 1, 0)
    t = nxt - prv
    out = np.stack([-t[:, 1], t[:, 0]], 1)
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    out *= np.sign(((per - [0, -d / 2]) * out).sum(1, keepdims=True))
    ulen = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([per, per[:1]]), axis=0), axis=1))])

    ys = sorted({-.35, .0, .3, .62, .95, 1.28, 1.55, 1.92, 1.98, 2.25, h - .18})
    prof = [(.07 - .035 * max(y, 0), y) for y in ys] + [(-.045, h - .04), (-.12, h + .02), (-.30, h + .0), (-.37, h - .08), (-.39, h - .42)]
    rings, uvs, vlen = [], [], 0.0
    for i, (o, y) in enumerate(prof):
        if i:
            vlen += math.hypot(o - prof[i - 1][0], y - prof[i - 1][1])
        p = per + out * o
        ring = np.stack([p[:, 0], np.full(m, y), p[:, 1]], 1)
        q = ring + seed * 3.7
        k = .045 if y > 0 else .02
        disp = fbm(q, .8, seed, 3) * k + vnoise(q, 4.0, seed) * .010
        # borda das aberturas quase sem deformação, para portas e caixilhos encaixarem
        near = np.array([min([abs(x - a) + max(0, y - o_[3]) + max(0, o_[2] - y) for o_ in openings for a in o_[:2]] + [9]) if j < n_front else 9 for j, x in enumerate(per[:, 0])])
        disp = disp * np.clip(near / .3, 0, 1)
        ring[:, [0, 2]] += out * disp[:, None]
        if i > len(ys):
            ring[:, 1] += fbm(q, .9, seed + 5, 2) * .05
        rings.append(ring)
        uvs += [(ulen[j], vlen) for j in range(m)]
    v = np.concatenate(rings)
    faces = []
    skipped = lambda x0, x1, y0, y1: any(x0 >= o[0] - 1e-3 and x1 <= o[1] + 1e-3 and y0 >= o[2] - 1e-3 and y1 <= o[3] + 1e-3 for o in openings)
    for i in range(len(rings) - 1):
        for j in range(m):
            if j + 1 < n_front and i < len(ys) - 1 and skipped(per[j][0], per[j + 1][0], ys[i], ys[i + 1]):
                continue
            a, b = i * m + j, i * m + (j + 1) % m
            faces.append((a, b, b + m, a + m))
    # reboco caído: base batida pela chuva, cantos, contorno da porta e manchas
    y = v[:, 1]
    edge = np.minimum(np.abs(np.abs(v[:, 0]) - w / 2), 9) + np.minimum(np.abs(v[:, 2]), np.abs(v[:, 2] + d))
    blot = fbm(v + seed * 11, .75, seed + 3, 3)
    # a chuva castiga mais os fundos e um dos cantos; ali a pedra já aparece alta
    weak = smooth(1.5, .2, np.hypot(v[:, 0] - (w / 2 if seed % 2 else -w / 2), np.maximum(0, -v[:, 2]) * .8)) * smooth(2.1, .5, y + blot * .9)
    mask = smooth(.80, .05, y + blot * .45) * .62 + smooth(.5, .0, edge) * .26 + smooth(.18, .62, blot) * .72 + smooth(h - .5, h - .1, y) * .16 + weak * .42 + np.where(v[:, 2] < -d + .3, .12, 0)
    mask += np.where((np.abs(v[:, 0] - door_x) < .85) & (v[:, 2] > -.4) & (y < 2.2), .16, 0)
    dirt = smooth(.75, 0, y + blot * .3) * .85 + smooth(h - 1.7, h - .5, y) * smooth(-.1, .5, vnoise(v * [6, .25, 6], 1.0, seed)) * .55
    # fuligem e mão suja em volta da porta; sombra úmida sob a verga
    dirt += np.where((np.abs(v[:, 0] - door_x) < .75) & (v[:, 2] > -.4), smooth(2.6, 1.6, y) * .25, 0)
    # u da última coluna fecha o contorno (sem esticar a textura na emenda)
    cols = len(rings)
    v2, uv2, mk, dr = [], [], [], []
    for i in range(cols):
        idx = [i * m + j for j in range(m)] + [i * m]
        v2.append(v[idx])
        uv2 += [(ulen[j], uvs[i * m][1]) for j in range(m + 1)]
        mk.append(mask[idx])
        dr.append(dirt[idx])
    f2 = []
    for (a, b, c, e) in faces:
        i, j = divmod(a, m)
        a2 = i * (m + 1) + j
        f2.append((a2, a2 + 1, a2 + m + 2, a2 + m + 1))
    g.add(np.concatenate(v2), f2, "plaster", "fieldstone", uv=uv2, mask=np.clip(np.concatenate(mk), 0, 1), dirt=np.clip(np.concatenate(dr), 0, 1))

    # laje: barro batido com palha, abaulada
    nx, nzv = 6, 6
    rv, rf = [], []
    for j in range(nzv + 1):
        for i in range(nx + 1):
            x, z = (-w / 2 + .3) + (w - .6) * i / nx, -.3 - (d - .6) * j / nzv
            rv.append((x, h - .40 + .05 * math.sin(math.pi * i / nx) + nz(x, 0, z, .9, seed) * .03, z))
    for j in range(nzv):
        for i in range(nx):
            a = j * (nx + 1) + i
            rf.append((a, a + 1, a + nx + 2, a + nx + 1))
    g.add(rv, rf, "plaster", "straw", mask=np.clip(.35 + fbm(np.array(rv), 1.2, seed + 9, 2) * .7, 0, 1), dirt=.3)

    # vigas do teto aparecendo na fachada e nos fundos, com esteira de junco por cima
    k = int(w / .62)
    for i in range(k):
        x = -w / 2 + .38 + (w - .76) * i / (k - 1) + rng.uniform(-.05, .05)
        y0, rad, e = h - .62 + rng.uniform(-.02, .02), rng.uniform(.052, .078), rng.uniform(.16, .34)
        tube(g, [(x, y0, -.25), (x + rng.uniform(-.02, .02), y0 - .01, e)], [rad, rad * .92], "wood", 7, wobble=.12, seed=i + seed, cap_layer="wood", cap_pal="wood_light")
        tube(g, [(x, y0, -d + .25), (x, y0, -d - e * .8)], [rad, rad * .9], "wood", 5, wobble=.1, seed=i, cap_pal="wood_light")

    # porta de tábuas recuada, umbrais, verga e soleira
    dp, x0, x1 = -.24, door_x - .5, door_x + .5
    rev = [((x0, -.35, .07), (x0, 1.92, .03), (x0, 1.92, dp), (x0, -.35, dp)), ((x1, -.35, dp), (x1, 1.92, dp), (x1, 1.92, .03), (x1, -.35, .07)),
           ((x0, 1.92, .03), (x1, 1.92, .03), (x1, 1.92, dp), (x0, 1.92, dp))]
    for q in rev:
        g.add(q, [(0, 1, 2, 3)], "plaster", "fieldstone", mask=.45, dirt=.4)
    n = 5
    for i in range(n):
        a = x0 + .03 + (x1 - x0 - .06) * i / n
        b = x0 + .03 + (x1 - x0 - .06) * (i + 1) / n - .012
        zf = dp + .05 + rng.uniform(-.012, .012)
        top = 1.90 - rng.uniform(0, .03)
        q = [(a, .03, zf), (b, .03, zf + rng.uniform(-.006, .006)), (b, top, zf), (a, top, zf), (a, .03, dp - .02), (b, .03, dp - .02), (b, top, dp - .02), (a, top, dp - .02)]
        o = rng.uniform(0, 1.5)
        g.add(q, [(0, 1, 2, 3), (1, 5, 6, 2), (4, 0, 3, 7)], "planks", uv=[(p[1] + o, p[0] * 1.3 + o) for p in q], dirt=[.7, .7, .1, .1] * 2)
    for yb in (.45, 1.45):
        block(g, (door_x, yb, dp + .075), (.90, .11, .05), "wood", seed=int(yb * 10) + seed, rough=.04, n=1)
    g.add([(x0, -.3, dp - .03), (x1, -.3, dp - .03), (x1, 1.95, dp - .03), (x0, 1.95, dp - .03)], [(0, 1, 2, 3)], "wood", pal="char")
    block(g, (door_x, 2.02, .02), (1.46, .19, .24), "wood", seed=seed + 1, rough=.07)
    block(g, (door_x + .02, .02, .16), (1.22, .16, .50), "limestone", seed=seed + 2, rough=.14, dirt=.35)
    stone(g, (door_x + .15, -.02, .62), .42, seed=seed + 4, squash=(1.2, .26, .8), dirt=.4)
    for (a, b, y0, y1) in openings[1:]:
        for q in [((a, y0, .02), (a, y1, .02), (a, y1, -.2), (a, y0, -.2)), ((b, y0, -.2), (b, y1, -.2), (b, y1, .02), (b, y0, .02)),
                  ((a, y1, .02), (b, y1, .02), (b, y1, -.2), (a, y1, -.2)), ((a, y0, -.2), (b, y0, -.2), (b, y0, .02), (a, y0, .02))]:
            g.add(q, [(0, 1, 2, 3)], "plaster", mask=.0, dirt=.3)
        g.add([(a, y0, -.19), (b, y0, -.19), (b, y1, -.19), (a, y1, -.19)], [(0, 1, 2, 3)], "wood", pal="char")
        for i in range(3):
            x = a + (b - a) * (i + 1) / 4
            tube(g, [(x, y0 - .01, -.10), (x + .01, y1 + .01, -.10)], .017, "wood", 5, caps=False, seed=i)
        block(g, ((a + b) / 2, y1 + .06, .02), (b - a + .30, .11, .14), "wood", seed=seed + 7, rough=.06, n=1)

    # pedras soltas e entulho no pé das paredes
    for i in range(16):
        s = rng.integers(0, 3)
        x, z = (rng.uniform(-w / 2, w / 2), .12) if s == 0 else ((w / 2 + .12) * (1 if s == 1 else -1), rng.uniform(-d, 0))
        if s == 0 and abs(x - door_x) < .75:
            continue
        stone(g, (x, .0, z), rng.uniform(.05, .15), "limestone", seed=seed * 20 + i, sub=1, dirt=.4)

    if roof_items:
        # rolo de pedra para compactar o telhado, jarros e esteira secando figos
        tube(g, [(-w * .28, h - .22, -d * .62), (-w * .28 + .62, h - .22, -d * .60)], .115, "limestone", 9, wobble=.04, seed=seed)
        g.merge(jar(seed + 3), (w * .30, h - .38, -d * .72), 1.0)
        g.merge(jar(seed + 6, .8), (w * .22, h - .38, -d * .80), 2.0)
    if canopy:
        px, pz = w * .02, -d * .30
        for i, (x, z) in enumerate([(px, pz), (px + 2.3, pz), (px, pz - 1.9), (px + 2.3, pz - 1.9)]):
            tube(g, [(x, h - .45, z), (x + .03, h + .7, z + .02), (x + rng.uniform(-.05, .05), h + 1.55, z)], [.05, .045, .04], "wood", 6, wobble=.15, seed=i)
        for z in (pz, pz - 1.9):
            tube(g, [(px - .3, h + 1.55, z), (px + 2.6, h + 1.52, z)], .042, "wood", 6, wobble=.1, seed=3)
        for i in range(9):
            x = px - .15 + 2.6 * i / 8
            tube(g, [(x, h + 1.62, pz + .35), (x + rng.uniform(-.1, .1), h + 1.60, pz - 2.25)], .024, "wood", 5, wobble=.2, seed=i)
        cloth(g, lambda u, q: (px - .25 + 2.8 * u, h + 1.67 + .05 * nz(u * 6, q * 5, 0, 1, seed) + .02 * math.sin(u * 40), pz + .45 - 2.8 * q), 8, 6, "straw", uv_size=(2.8, 2.8))
    if ladder is not None:
        lx, lean = ladder, .62
        for s in (-.2, .2):
            tube(g, [(lx + s, -.05, lean + .1), (lx + s * .95, h * .5, lean * .52), (lx + s * .85, h + .55, -.02)], [.036, .033, .026], "wood", 6, wobble=.15, seed=int(s * 10) + 5)
        for i in range(8):
            q = (i + .7) / 9
            y0, z0 = q * (h + .5), lean + .1 - q * (lean + .10)
            tube(g, [(lx - .27, y0, z0 + .03), (lx + .27, y0 + rng.uniform(-.02, .02), z0 + .03)], .020, "wood", 5, seed=i)
    return g


# ---------------------------------------------------------------- cerâmica, cestos, sacos

def jar(seed=0, s=1.0, tall=1.0, layer="terracotta", lid=False):
    """Jarro cananeu: corpo ovoide, base estreita, gargalo curto e duas alças."""
    g = Geo()
    q = [(.02, 0), (.075, .0), (.10, .03), (.155, .14), (.178, .25), (.168, .34), (.115, .42), (.068, .455), (.062, .50), (.084, .535), (.080, .55), (.058, .545), (.050, .48)]
    lathe(g, [(r * s, y * s * tall) for r, y in q], layer, 14, bumps=.03, seed=seed, dirt=[.55 if y < .08 else .12 for _, y in q for _ in range(15)])
    g.add([(math.cos(a) * .054 * s, .485 * s * tall, math.sin(a) * .054 * s) for a in np.linspace(0, 2 * math.pi, 9)[:-1]], [tuple(range(8))[::-1]], layer, pal="char")
    for a in (seed * 1.3, seed * 1.3 + math.pi):
        c, z = math.cos(a), math.sin(a)
        pts = [(c * x * s, y * s * tall, z * x * s) for x, y in [(.066, .49), (.125, .495), (.165, .45), (.166, .36)]]
        tube(g, pts, [.015 * s] * 4, layer, 5, caps=False)
    return g


def bowl(r=.16, h=.09, layer="terracotta", fill=None):
    g = Geo()
    lathe(g, [(.0, 0), (r * .45, 0), (r * .85, h * .55), (r, h), (r * .94, h), (r * .78, h * .55), (r * .5, h * .25)], layer, 12)
    if fill:
        lay, pal = fill
        lathe(g, [(r * .86, h * .72), (r * .5, h * .98), (0, h * 1.08)], lay, 10, pal=pal, bumps=.12)
    return g


def basket(r=.24, h=.22, fill=None, seed=0):
    g = Geo()
    lathe(g, [(0, .0), (r * .72, .0), (r * .82, h * .3), (r * .96, h * .8), (r, h)], "wicker", 14, bumps=.05, seed=seed)
    lathe(g, [(r, h), (r * .92, h * .97), (r * .80, h * .4), (r * .5, h * .25)], "wicker", 14, bumps=.05, seed=seed)
    ring = [(math.cos(a) * r * .97, h, math.sin(a) * r * .97) for a in np.linspace(0, 2 * math.pi, 13)]
    tube(g, ring, .022, "wicker", 5, caps=False)
    if fill == "grain":
        lathe(g, [(r * .90, h * .78), (r * .55, h * 1.02), (0, h * 1.14)], "straw", 12, bumps=.10, seed=seed)
    elif fill:
        heap(g, fill, r * .80, h * .80, seed)
    return g


FRUIT = {"pomegranate": ("fruit_red", .046, 11), "fig": ("purple", .030, 20), "olive": ("olive", .017, 34), "lemon": ("ochre", .034, 14), "onion": ("cream", .036, 14)}


def heap(g, kind, r, y, seed=0):
    """Monte de frutas: esferas de poucos lados sobre uma cúpula, sem bolas flutuando."""
    pal, fr, n = FRUIT[kind]
    lathe(g, [(r, y - .03), (r * .7, y + fr * .4), (0, y + fr * 1.1)], "terracotta", 8, pal=pal, ao=.45)
    rng = R(seed + 5)
    for i in range(n):
        a, q = i * 2.399 + rng.uniform(-.2, .2), math.sqrt((i + .5) / n) * r * .92
        yy = y + fr * .5 + (1 - (q / r) ** 2) * fr * 1.3
        segs, prof = 6, [(0, -1), (.75, -.62), (1, .05), (.72, .66), (0, .95 if kind != "pomegranate" else 1.15)]
        lathe(g, [(b * fr, c * fr) for b, c in prof], "terracotta", segs, (math.cos(a) * q, yy, math.sin(a) * q), pal=pal, seed=i)


def sack(seed=0, s=1.0, lean=0.0):
    g = Geo()
    q = [(.0, 0), (.20, .0), (.27, .07), (.285, .20), (.25, .36), (.15, .47), (.055, .52), (.06, .55), (.12, .62), (.10, .63), (.03, .57)]
    lathe(g, [(r * s, y * s) for r, y in q], "linen", 13, pal="wood_light", bumps=.17, seed=seed, squash=.85, dirt=[.6 if y < .1 else .1 for _, y in q for _ in range(14)])
    tube(g, [(math.cos(a) * .062 * s, .525 * s, math.sin(a) * .055 * s) for a in np.linspace(0, 2 * math.pi, 9)], .013 * s, "straw", 4, caps=False)
    if lean:
        for v in g.v:
            v[:, 0] += v[:, 1] * lean
    return g


def sacks(seed=0):
    g = Geo()
    g.merge(sack(seed), (-.20, 0, -.05), .4).merge(sack(seed + 1, .92, -.10), (.28, 0, .02), 2.0).merge(sack(seed + 2, .8, .12), (.05, 0, -.40), 1.0)
    # saco aberto com grão: conta o que se guarda aqui
    lathe(g, [(0, 0), (.17, 0), (.22, .08), (.21, .22), (.235, .27), (.20, .285), (.17, .22)], "linen", 12, (-.02, 0, .30), pal="wood_light", bumps=.12, seed=9, dirt=.35)
    lathe(g, [(.19, .22), (.10, .265), (0, .285)], "straw", 10, (-.02, 0, .30), bumps=.1)
    return g


def pots(seed=0):
    g = Geo()
    g.merge(jar(1, 1.15), (-.45, 0, -.06), .3).merge(jar(2, .95), (.02, 0, -.16), 1.1).merge(jar(5, 1.25, .9), (.48, 0, -.02), 2.0)
    g.merge(bowl(.17, .10), (-.12, 0, .16)).merge(bowl(.13, .08), (.20, .0, .22))
    for i in range(3):
        g.merge(bowl(.15 - i * .012, .07), (.36, i * .038, .26), i)
    return g


# ---------------------------------------------------------------- água e fogo

def well(seed=0):
    """Poço de pedra com sulcos de corda na borda, forquilhas e balde de couro."""
    g = Geo()
    rng = R(7)
    cz, rad = -.30, .74
    for row in range(3):
        n = 13
        for i in range(n):
            a = 2 * math.pi * (i + row * .5 + rng.uniform(-.08, .08)) / n
            y = .13 + row * .235
            size = (.37 + rng.uniform(-.03, .04), .235 + rng.uniform(-.02, .02), .29 + rng.uniform(-.03, .03))
            block(g, (math.cos(a) * rad, y, cz + math.sin(a) * rad), size, "limestone", -a + math.pi / 2, seed=row * 20 + i, rough=.17, dirt=.55 if row == 0 else .1, tilt=(rng.uniform(-.04, .04), rng.uniform(-.04, .04)))
    n = 10
    for i in range(n):
        a = 2 * math.pi * (i + rng.uniform(-.06, .06)) / n
        block(g, (math.cos(a) * (rad + .01), .74, cz + math.sin(a) * (rad + .01)), (.50, .12, .42), "limestone", -a + math.pi / 2, seed=90 + i, rough=.12)
    lathe(g, [(rad - .13, .78), (rad - .15, .0), (rad - .16, -.55)], "fieldstone", 14, (0, 0, cz), ao=.35, dirt=.5)
    # inverte para dentro
    f = g.f[-28:]
    g.f[-28:] = [q[::-1] for q in f]
    lathe(g, [(rad - .12, -.02), (0, -.02)], "skin", 14, (0, 0, cz), pal="water")
    for s in (-1, 1):
        x = s * .92
        tube(g, [(x, -.2, cz), (x - s * .02, .9, cz + .02), (x - s * .05, 1.72, cz)], [.085, .07, .062], "wood", 8, wobble=.18, seed=s + 2, dirt=.2)
        for q in (-1, 1):
            tube(g, [(x - s * .05, 1.66, cz), (x - s * .05 + q * .03, 1.95, cz + q * .11)], [.05, .032], "wood", 6, wobble=.15, seed=s + q + 4, cap_pal="wood_light")
    tube(g, [(-1.12, 1.80, cz + .01), (0, 1.77, cz), (1.10, 1.81, cz - .01)], [.055, .062, .05], "wood", 8, wobble=.13, seed=3, cap_pal="wood_light")
    ring = [(.0, 1.77 + .072 * math.cos(a), cz + .072 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 9)]
    for i in range(5):
        tube(g, [(p[0] + .05 * i - .1, p[1], p[2]) for p in ring], .013, "straw", 4, caps=False)
    tube(g, [(.11, 1.71, cz + .05), (.12, 1.3, cz + .06), (.13, 1.06, cz + .07)], .012, "straw", 4, caps=False)
    lathe(g, [(0, .80), (.09, .80), (.125, .88), (.135, 1.02), (.125, 1.03), (.11, .92), (0, .88)], "goathair", 10, (.13, 0, cz + .07), pal="wood_dark", bumps=.12, seed=3)
    tube(g, [(.0, 1.02, cz + .07), (.13, 1.10, cz + .07), (.26, 1.02, cz + .07)], .010, "straw", 4, caps=False)
    # lajes gastas e úmidas em volta
    for i in range(15):
        a = 2 * math.pi * i / 15 + rng.uniform(-.1, .1)
        q = rad + .52 + rng.uniform(-.06, .22)
        stone(g, (math.cos(a) * q, -.02, cz + math.sin(a) * q * .9), rng.uniform(.24, .36), "limestone", seed=200 + i, squash=(1.1, .20, .9), sub=1, dirt=.4)
    g.merge(jar(4, 1.05), (-.98, 0, .34), 1.2)
    return g


def trough(full=False):
    """Bebedouro talhado num bloco de calcário."""
    g = Geo()
    w, d, h, t = .82, .34, .40, .10
    n = 6
    def ring(x, z, y, k):
        pts = []
        for i in range(4 * n):
            s, q = divmod(i, n)
            u = q / n * 2 - 1
            p = [(u * x, -z), (x, u * z), (-u * x, z), (-x, -u * z)][s]
            c = .90 if abs(u) > .99 else 1.0
            v = nz(p[0] * 3, y * 4, p[1] * 3, 1, k) * .028
            pts.append((p[0] * c + v, y + (nz(p[0], 0, p[1], 2, 8) * .02 if y > .2 else 0), p[1] * c + v))
        return pts[::-1]
    rings = [ring(w, d, -.12, 1), ring(w * 1.02, d * 1.02, .10, 1), ring(w * 1.0, d, .30, 1), ring(w * .985, d * .97, h, 1), ring(w - t, d - t, h - .01, 2), ring(w - t * 1.4, d - t * 1.3, .16, 2)]
    v, f = loft(rings, True, (False, False))
    c = len(v) - 4 * n
    f.append(tuple(range(c, c + 4 * n)))
    g.add(v, f, "limestone", dirt=np.where(v[:, 1] < .08, .6, .12), outward=True)
    if full:
        q = [(p[0], .335, p[2]) for p in ring(w - t * 1.05, d - t * 1.05, .3, 2)]
        g.add(q, [tuple(range(len(q)))], "skin", pal="water")
    for i, (x, z, r) in enumerate([(-.95, .1, .16), (.92, -.12, .19), (.55, .42, .10), (-.4, .45, .08), (.98, .25, .09)]):
        stone(g, (x, .0, z), r, "limestone", seed=60 + i, sub=1, dirt=.4)
    return g


def firepit_out(seed=0):
    return firepit(seed)


def firepit(seed=0, cold=False):
    """`cold`: só o que sobrou de um pouso antigo, sem panela nem armação."""
    g = Geo()
    rng = R(3)
    for i in range(11):
        a = 2 * math.pi * i / 11 + rng.uniform(-.1, .1)
        stone(g, (math.cos(a) * .40, .04, -.12 + math.sin(a) * .36), rng.uniform(.10, .15), "limestone", seed=300 + i, sub=2, mask=.0, dirt=.3)
    lathe(g, [(.40, -.01), (.25, .035), (0, .06)], "gravel", 12, (0, 0, -.12), pal="ash", bumps=.15)
    for i, a in enumerate((.3, 1.5, 2.6, 4.1, 5.2)):
        x, z = math.cos(a), math.sin(a)
        tube(g, [(x * .36, .05, -.12 + z * .32), (x * .02, .17 + i * .012, -.12 + z * .02)], [.042, .030], "bark", 6, pal="char", wobble=.2, seed=i, cap_pal="ash")
    if cold:
        lathe(g, [(.62, -.02), (.40, .012), (0, .02)], "gravel", 12, (.05, 0, .02), pal="ash", bumps=.3, seed=4)
        return g
    for s in (-1, 1):
        tube(g, [(s * .56, -.1, -.12), (s * .54, .70, -.12)], [.030, .024], "wood", 6, wobble=.15, seed=s + 5)
    tube(g, [(-.64, .70, -.11), (.64, .71, -.12)], .022, "wood", 6, wobble=.1, seed=8)
    lathe(g, [(0, .34), (.10, .35), (.15, .43), (.14, .52), (.105, .56), (.12, .585), (.10, .58), (.09, .54)], "terracotta", 12, (.03, 0, -.12), pal="wood_dark", bumps=.03)
    tube(g, [(-.09, .57, -.12), (.03, .70, -.12), (.15, .57, -.12)], .009, "straw", 4, caps=False)
    return g


def firewood(seed=0):
    g = Geo()
    rng = R(11)
    y = .06
    for row, n in enumerate((6, 5, 4, 2)):
        for i in range(n):
            x = (i - (n - 1) / 2) * .135 + rng.uniform(-.02, .02)
            r = rng.uniform(.045, .066)
            tube(g, [(x, y, -.42 + rng.uniform(-.05, .05)), (x + rng.uniform(-.03, .03), y + .01, .22 + rng.uniform(-.05, .05))], [r, r * .93], "bark", 7, wobble=.12, seed=row * 9 + i, cap_layer="wood", cap_pal="wood_light")
        y += .105
    for s in (-1, 1):
        tube(g, [(s * .47, -.1, -.1), (s * .46, .48, -.1)], .025, "wood", 5, seed=s + 3)
    return g


def oven(seed=0):
    """Tabun: forno de barro com fuligem na boca e base de pedras."""
    g = Geo()
    n = 14
    prof = [(.50, -.1), (.52, .05), (.50, .25), (.42, .46), (.28, .60), (.16, .655), (.135, .70), (.105, .69), (.09, .60)]
    rings, uv, k, dr = [], [], [], []
    for r, y in prof:
        ring = []
        for j in range(n + 1):
            a = 2 * math.pi * (j % n) / n + .22
            q = r * (1 + nz(math.cos(a), y * 2, math.sin(a), 1.6, 4) * .05)
            ring.append((math.cos(a) * q, y, -.32 + math.sin(a) * q * .95))
            uv.append((a * .5, y))
            front = max(0, math.sin(a)) ** 3
            k.append(.25 + .5 * nz(math.cos(a) * 2, y * 3, math.sin(a) * 2, 1, 6))
            dr.append(min(1, front * (1.1 if y > .2 else .5) + (.8 if y > .6 else .15)))
        rings.append(ring)
    v, f = loft(rings, closed=False)
    f = [q for q in f if not (all(v[i][2] > .06 for i in q) and all(-.21 < v[i][0] < .21 for i in q) and all(v[i][1] < .47 for i in q))]
    g.add(v, f, "plaster", "straw", uv=uv, mask=np.clip(k, 0, .55), dirt=dr, outward=True)
    lathe(g, [(.40, -.05), (.40, .30), (.25, .48), (0, .55)], "plaster", 10, (0, 0, -.36), pal="char", ao=.3)
    g.f[-30:] = [q[::-1] for q in g.f[-30:]]
    lathe(g, [(.2, .02), (.1, .05), (0, .06)], "gravel", 8, (0, 0, -.12), pal="ash")
    for i in range(12):
        a = math.pi * 2 * i / 12
        if .9 < a < 2.2:
            continue
        stone(g, (math.cos(a) * .56, .02, -.32 + math.sin(a) * .54), .13, "limestone", seed=400 + i, sub=1, dirt=.4)
    stone(g, (.0, -.02, .28), .30, "limestone", seed=431, squash=(1.3, .2, .8), dirt=.4)
    return g


# ---------------------------------------------------------------- tecido e madeira

def stall(kind, seed=0):
    """Banca de tábuas com toldo de lã listrada, desbotada e com barriga."""
    g = Geo()
    rng = R(20 + seed)
    w, z0, z1, hf, hb = 1.32, .0, -1.55, 1.98, 2.30
    for x in (-w, w):
        tube(g, [(x, -.25, z0), (x + rng.uniform(-.02, .02), 1.1, z0 + .01), (x, hf + .06, z0)], [.052, .047, .040], "wood", 7, wobble=.14, seed=int(x * 5) + 9, dirt=.2)
        tube(g, [(x, -.25, z1), (x + rng.uniform(-.02, .02), 1.2, z1), (x, hb + .06, z1)], [.052, .046, .040], "wood", 7, wobble=.14, seed=int(x * 7) + 4, dirt=.2)
        tube(g, [(x, hf, z0 + .05), (x, hb, z1 - .05)], .033, "wood", 6, wobble=.1, seed=2)
    for z, y in ((z0, hf), (z1, hb)):
        tube(g, [(-w - .16, y + .02, z), (w + .16, y + .02, z)], .036, "wood", 6, wobble=.1, seed=6)
    # tampo: tábuas grossas desiguais sobre cavaletes
    for i in range(4):
        block(g, (rng.uniform(-.03, .03), .80 + rng.uniform(-.006, .006), z0 - .10 - i * .215), (2.52 + rng.uniform(-.08, .08), .05, .20), "planks", seed=seed * 9 + i, rough=.045, n=1, dirt=.1)
    for x in (-.95, .95):
        for z in (-.12, -.70):
            tube(g, [(x, -.1, z), (x, .78, z)], .04, "wood", 6, wobble=.14, seed=int(x * 3 + z * 9))
        tube(g, [(x, .72, -.02), (x, .72, -.82)], .035, "wood", 6, seed=1)
    a, b = ("madder", "cream") if kind == "produce" else ("indigo", "cream")
    band = [(a, 1.25), (b, .8), (a, .35), (b, .7), (a, 1.3), (b, 1.0), (a, .4), (b, .75), (a, 1.2), (b, .85), (a, .35), (b, .9), (a, 1.15)]
    ties = (0.0, .27, .52, .76, 1.0)
    def top(u, v):
        x = -w - .14 + (2 * w + .28) * u
        z = z0 + .24 - (z0 + .24 - z1 + .14) * v
        y = hf + .05 + (hb - hf) * v
        # o pano cede entre as varas e puxa rugas a partir de cada amarra
        sag = (.19 + .05 * nz(seed, 0, 0, 1, 4)) * math.sin(math.pi * u) ** .8 * math.sin(math.pi * min(1, max(0, (v - .06) / .88)))
        t = min(ties, key=lambda q: abs(q - u))
        e = min(v, 1 - v)
        pull = math.exp(-e * 7) * math.sin(min(1, abs(u - t) * 9) * math.pi) * .055
        crease = .016 * math.sin((u - t) * 95 / (1 + e * 6)) * math.exp(-abs(u - t) * 9) + .010 * math.sin(u * 47 + v * 5 + 2 * nz(u * 3, v * 3, seed, 1, 6))
        return x + .02 * math.sin(v * 9 + u * 4), y - sag - pull + crease + nz(u * 5, v * 4, seed, 1, 3) * .022, z + (.05 * math.sin(u * math.pi * 4) ** 2 if v < .02 else 0)
    worn = lambda u, v: .30 + .55 * math.sin(math.pi * v) * (.7 + .5 * nz(u * 6, v * 5, seed, 1, 9))
    grime = lambda u, v: .16 + .5 * max(0, nz(u * 4, v * 3, seed, 1, 12)) + .35 * math.exp(-min(v, 1 - v) * 12)
    cloth(g, top, 40, 11, "linen", stripes=band, uv_size=(2.9, 2.0), fade=worn, soil=grime)
    def fringe(u, v):
        x, y, z = top(u, 0)
        t = min(ties, key=lambda q: abs(q - u))
        cut = .19 + .07 * nz(u * 9, 0, seed, 1, 8) + .05 * abs(math.sin(u * 26)) + .05 * min(1, abs(u - t) * 8)
        return x + .012 * math.sin(u * 60) * v, y - v * cut, z + (.045 * math.sin(u * 34 + seed) + .02 * math.sin(u * 71)) * v + .02
    cloth(g, fringe, 40, 3, "linen", stripes=band, uv_size=(2.9, .3), fade=lambda u, v: .35 + .3 * nz(u * 7, v, seed, 1, 2), soil=lambda u, v: .25 + .55 * v)
    # remendo costurado e pontas de corda nas amarras
    cloth(g, lambda u, v: (lambda p: (p[0], p[1] + .008, p[2]))(top(.60 + .12 * u, .34 + .20 * v)), 4, 4, "linen", b if kind == "produce" else "wood_light", uv_size=(.35, .4), soil=lambda u, v: .3, fade=lambda u, v: .2)
    for t in ties:
        for v0, yy, zz in ((0, hf, z0), (1, hb, z1)):
            p = np.array(top(t, v0))
            q = np.array((p[0], yy, zz))
            tube(g, [p, q + [.03, -.03, .03], q + [-.02, .035, -.03], q + [.015, -.05, .02], q + [.02, -.19 - .05 * nz(t * 9, v0, seed, 1, 1), .03]], .006, "straw", 3, caps=False)
    if kind == "produce":
        for i, (x, z, f, r) in enumerate([(-1.0, -.28, "pomegranate", .20), (-.52, -.30, "fig", .19), (-.06, -.24, "olive", .18), (.40, -.32, "lemon", .18), (.88, -.26, "onion", .20), (-.76, -.68, "grain", .19)]):
            g.merge(basket(r, .13, f, i), (x, .825, z), i)
        for i in range(5):  # pães chatos empilhados
            lathe(g, [(0, 0), (.13, .0), (.14, .012), (.12, .026), (0, .03)], "terracotta", 10, (.10 + rng.uniform(-.01, .01), .83 + i * .026, -.70), pal="ochre", bumps=.1, seed=i)
        g.merge(jar(8, .72), (.62, .825, -.70), .5).merge(jar(9, .66), (.90, .825, -.66), 1.7)
        g.merge(basket(.27, .26, "fig", 5), (-.72, 0, .28)).merge(sack(6, .85), (.98, 0, -1.1))
    else:
        for i, (x, cols) in enumerate([(-.92, ["indigo", "cream", "indigo"]), (-.42, ["ochre", "madder", "cream", "ochre"]), (.10, ["madder", "madder"]), (.60, ["cream", "green_dye", "cream"]), (1.0, ["indigo", "ochre"])]):
            for k, c in enumerate(cols):
                block(g, (x, .855 + k * .062, -.36 + rng.uniform(-.02, .02)), (.40 + rng.uniform(-.03, .03), .066, .46), "linen", rng.uniform(-.06, .06), seed=i * 5 + k, rough=.10, pal=c)
        for x, c, ln in ((-.85, "madder", 1.0), (-.10, "ochre", .85), (.70, "indigo", 1.05)):
            cloth(g, lambda u, v, x=x, ln=ln: (x + .52 * u * (1 - .10 * math.sin(v * 3)), 2.22 - ln * v * (1 + .05 * math.sin(u * 9 + x)) - .03 * math.sin(math.pi * u * 2) ** 2, z1 + .05 + (.05 * math.sin(u * 17 + x) + .02 * math.sin(u * 37 + v * 4)) * (.35 + v)), 16, 6, "linen", c, uv_size=(.5, 1), fade=lambda u, v: .15 + .3 * v, soil=lambda u, v: .1 + .3 * v)
        g.merge(basket(.26, .30, None, 5), (.98, 0, .22))
        for i, c in enumerate(("madder", "ochre", "indigo")):
            stone(g, (.92 + i * .07, .27, .20 + (i % 2) * .09), .085, "wool", seed=i, sub=1, pal=c, rough=.1)
    return g


def tent(seed=0, plain=False):
    """Tenda beduína de pelo de cabra: panos longos sobre três filas de estacas.
    `plain`: pouso de estrada, com a carga dos viajantes no lugar da mobília."""
    g = Geo()
    hw, zf, zb = 2.35, .15, -2.75
    poles = [(-1.25, .0), (1.25, .0), (-1.25, -1.35), (1.25, -1.35)]
    def y_top(x, z):
        v = (zf - z) / (zf - zb)
        ridge = 1.66 + .40 * math.exp(-((v - .47) / .28) ** 2) - .55 * smooth(.62, 1.0, v) - .05 * smooth(.2, 0, v)
        sag = .11 * (1 - math.exp(-(min(abs(x - 1.25), abs(x + 1.25)) / .55) ** 2))
        side = .52 * smooth(1.45, 2.35, abs(x))
        return ridge - sag - side
    def roof(u, v):
        x, z = -hw + 2 * hw * u, zf - (zf - zb) * v
        z += .10 * math.sin(u * math.pi * 3) * (1 - v) * .6
        # costura entre os panos (cinco faixas) e rugas que saem das estacas
        seam = abs((u * 5 + .5) % 1 - .5)
        rug = sum(.022 * math.sin(math.atan2(z - pz, x - px) * 9 + px) * math.exp(-math.hypot(x - px, z - pz) * 1.6) for px, pz in poles)
        return x, y_top(x, z) + nz(x * 2, z * 2, 0, 1, 5) * .03 + rug + .018 * math.exp(-(seam / .03) ** 2) - .022 * math.sin(min(1, seam * 2) * math.pi), z
    sunny = lambda u, v: .25 + .45 * smooth(.75, .25, abs(v - .45)) * (.7 + .6 * nz(u * 7, v * 5, 3, 1, 2))
    cloth(g, roof, 40, 16, "goathair", stripes=[("goat_black", 1), ("wood_dark", .92), ("goat_black", 1.05), ("goat_black", 1), ("wood_dark", 1.03)], uv_size=(4.7, 3.0), fade=sunny, soil=lambda u, v: .20 + .45 * max(0, nz(u * 6, v * 4, 1, 1, 7)) + .3 * smooth(.7, 1, v))
    def back(u, v):
        x, y, z = roof(u, 1)
        return x, y * (1 - v) - .06 * v, z - .10 * v + (.055 * math.sin(u * 33) + .03 * math.sin(u * 71 + v * 3)) * (.2 + .8 * v)
    cloth(g, back, 34, 6, "goathair", "goat_black", uv_size=(4.7, 1.1), fade=lambda u, v: .25, soil=lambda u, v: .2 + .75 * v * v)
    for s in (0, 1):
        def side(u, v, s=s):
            x, y, z = roof(s, u)
            q = (1 if s else -1)
            return x + q * .10 * v + (.045 * math.sin(u * 23) + .02 * math.sin(u * 53 + v * 4)) * (.2 + .8 * v), y * (1 - v) - .06 * v, z
        cloth(g, side, 22, 6, "goathair", "wood_dark" if s else "goat_black", uv_size=(3, 1.2), fade=lambda u, v: .3, soil=lambda u, v: .2 + .75 * v * v)
    # divisória interna listrada separa os dois ambientes
    cloth(g, lambda u, v: (.25 + .05 * math.sin(u * 20), (y_top(.25, -.1 - 2.3 * u) - .04) * (1 - v), -.1 - 2.3 * u), 10, 4, "linen", stripes=[("madder", 1), ("cream", .4), ("goat_black", .5), ("cream", .4), ("ochre", .3), ("cream", .4), ("goat_black", .5), ("madder", 1)], uv_size=(2.4, 1.5), dirt=.3)
    for i, (x, z) in enumerate(poles):
        tube(g, [(x, -.2, z + .03), (x + .02, 1.0, z), (x, y_top(x, z) + .06, z)], [.045, .04, .034], "wood", 7, wobble=.12, seed=i)
    for x, z, ex, ez in ((-1.25, .15, -1.6, 1.55), (1.25, .15, 1.65, 1.5), (-2.3, -.2, -3.35, .35), (2.3, -.2, 3.3, .4), (-2.3, -2.4, -3.2, -3.1), (2.3, -2.4, 3.25, -3.1)):
        a = np.array((x, y_top(min(max(x, -hw), hw), min(z, zf)) - .02, z))
        b = np.array((ex, .05, ez))
        tube(g, [a, (a + b) / 2 - [0, .05, 0], b], .010, "straw", 4, caps=False)
        tube(g, [b + [0, .12, 0], b - [0, .2, 0]], [.026, .018], "wood", 5, seed=int(ex * 3))
    if plain:
        cloth(g, lambda u, v: (-1.9 + 1.9 * u, .025 + .008 * math.sin(u * 30), -.3 - 1.9 * v), 6, 5, "straw", uv_size=(1.9, 1.9))
        cloth(g, lambda u, v: (.5 + 1.3 * u, .03 + .01 * math.sin(u * 11 + v * 7), -.5 - 1.6 * v), 12, 5, "linen", stripes=[("ochre", 1.2), ("cream", .4), ("goat_black", .4), ("cream", .4), ("ochre", 1.2)], uv_size=(1.3, 1.6), soil=lambda u, v: .35)
        g.merge(sacks(5), (-1.35, 0, -1.9), .4).merge(jar(3, .95), (-.55, 0, -2.0), 1).merge(basket(.24, .2, "grain", 2), (-1.9, 0, -.9)).merge(sack(6, .95), (1.55, 0, -2.1), 1.1)
        return g
    # interior: esteira, tapete, almofadas, mó e jarros
    cloth(g, lambda u, v: (-2.0 + 2.1 * u, .025 + .008 * math.sin(u * 30), -.25 - 2.0 * v), 6, 5, "straw", uv_size=(2.1, 2))
    cloth(g, lambda u, v: (.45 + 1.5 * u, .03 + .01 * math.sin(u * 11 + v * 7), -.35 - 1.8 * v), 14, 5, "linen", stripes=[("madder", 1.2), ("cream", .3), ("indigo", .6), ("ochre", .25), ("madder", 1.4), ("cream", .3), ("indigo", .6), ("cream", .3), ("madder", 1.2)], uv_size=(1.5, 1.8), fade=lambda u, v: .25 + .3 * nz(u * 4, v * 4, 0, 1, 1), soil=lambda u, v: .25 + .35 * nz(u * 3, v * 3, 5, 1, 1))
    for i, (x, z, c) in enumerate(((.75, -2.0, "ochre"), (1.25, -2.05, "madder"), (1.72, -1.95, "cream"))):
        block(g, (x, .16, z), (.46, .22, .30), "linen", .1 * i, seed=i + 40, rough=.28, pal=c)
    stone(g, (-1.1, .06, -.6), .25, "limestone", seed=77, squash=(1.2, .45, .7))
    stone(g, (-1.08, .19, -.6), .09, "limestone", seed=78, squash=(1.5, .8, .8))
    g.merge(jar(3, 1.0), (-1.8, 0, -1.8), 1).merge(jar(6, .8), (-1.45, 0, -2.05), 2).merge(basket(.22, .2, "grain", 2), (-.75, 0, -1.7)).merge(sack(3, .9), (-.2, 0, -2.1))
    return g


def boundary_stone(seed=0):
    g = Geo()
    n, rings = 10, []
    for y, w, d in ((-.2, .27, .17), (.1, .265, .165), (.5, .25, .15), (.85, .225, .14), (1.02, .16, .11), (1.09, .05, .05)):
        rings.append([(math.cos(a) * w * (1 + nz(math.cos(a) * 2, y * 2, math.sin(a) * 2, 1, seed) * .13) + y * .03, y, -.12 + math.sin(a) * d * (1 + nz(math.cos(a) * 2, y * 3, math.sin(a), 1, seed + 2) * .16)) for a in np.linspace(0, 2 * math.pi, n + 1)[:-1]][::-1])
    v, f = loft(rings, True, (False, True))
    g.add(v, f, "limestone", dirt=np.clip(.7 - v[:, 1] * 1.6, .05, .7), outward=True)
    for i in range(5):
        a = i * 1.26 + seed
        stone(g, (math.cos(a) * .34, .0, -.12 + math.sin(a) * .26), .12, "limestone", seed=seed * 7 + i, sub=1, dirt=.4)
    return g


def journal(seed=0):
    """Rolo de papiro aberto sobre uma pedra baixa coberta de pano."""
    g = Geo()
    stone(g, (0, .12, -.16), .40, "limestone", seed=51, squash=(1.15, .72, .85), sub=2, dirt=.3)
    top = .335
    cloth(g, lambda u, v: ((u - .5) * .74, top + .02 - .5 * max(0, abs(u - .5) - .36) - .9 * max(0, abs(v - .5) - .33) + nz(u * 5, v * 5, 1, 1, 2) * .012, -.17 + (v - .5) * .56), 9, 8, "linen", "indigo", uv_size=(.7, .5))
    cloth(g, lambda u, v: ((u - .5) * .40, top + .045 + .035 * (abs(u - .5) * 2) ** 4, -.17 + (v - .5) * .27), 10, 2, "linen", "papyrus", uv_size=(.5, .3))
    for s in (-1, 1):
        tube(g, [(s * .205, top + .075, -.33), (s * .205, top + .075, -.01)], .030, "linen", 9, pal="papyrus")
        tube(g, [(s * .205, top + .075, -.38), (s * .205, top + .075, .04)], .011, "wood", 6)
    return g


def fence_run(pts, seed=0, gate=None):
    """Cerca rústica do curral: estacas tortas, varas amarradas e galhos espinhosos."""
    g = Geo()
    rng = R(seed + 60)
    pts = [np.array(p, float) for p in pts]
    for i, p in enumerate(pts):
        h = rng.uniform(.95, 1.18)
        t = rng.uniform(-.06, .06, 2)
        tube(g, [(p[0], -.25, p[1]), (p[0] + t[0] * .5, h * .5, p[1] + t[1] * .5), (p[0] + t[0], h, p[1] + t[1])], [.058, .052, .040], "wood", 6, wobble=.22, seed=seed * 31 + i, dirt=.25, cap_pal="wood_light")
    for lvl, y in enumerate((.30, .60, .88)):
        i = 0
        while i < len(pts) - 1:
            k = min(len(pts) - 1, i + int(rng.integers(2, 4)))
            a, b = pts[i], pts[k]
            d = (b - a) / (np.linalg.norm(b - a) + 1e-9)
            n = np.array([-d[1], d[0]]) * (.05 if lvl % 2 else -.05)
            a2, b2 = a - d * rng.uniform(.08, .22) + n, b + d * rng.uniform(.08, .22) + n
            m = (a2 + b2) / 2 + n * rng.uniform(-.4, .6)
            r = rng.uniform(.026, .040)
            tube(g, [(a2[0], y + rng.uniform(-.05, .05), a2[1]), (m[0], y + rng.uniform(-.05, .02), m[1]), (b2[0], y + rng.uniform(-.05, .05), b2[1])], [r, r * .95, r * .7], "wood", 5, wobble=.2, seed=seed + i * 3 + lvl, cap_pal="wood_light")
            i = k
    for p in pts[::2]:
        for y in (.30, .60, .88):
            ring = [(p[0] + math.cos(a) * .075, y + .02 * math.sin(a * 2), p[1] + math.sin(a) * .075) for a in np.linspace(0, 2 * math.pi, 7)]
            tube(g, ring, .012, "straw", 3, caps=False)
    return g


def drystone(pts, h, seed=0, hfun=None):
    """Muro de pedra seca (terraço): corpo em loft irregular e pedras soltas no topo."""
    g = Geo()
    rng = R(seed + 70)
    pts = np.array(pts, float)
    d = np.gradient(pts, axis=0)
    n = np.stack([-d[:, 1], d[:, 0]], 1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    base = np.array([hfun(x, z) if hfun else 0 for x, z in pts])
    tops = h * (1 + .22 * vnoise(np.stack([s, s * 0, s * 0], 1), .35, seed) + .08 * vnoise(np.stack([s, s * 0, s * 0], 1), 1.6, seed + 1))
    prof = [(-.34, -.35), (-.30, .35), (-.24, .92), (-.12, 1.0), (.12, 1.0), (.24, .92), (.30, .35), (.34, -.35)]
    v, uv, m = [], [], len(prof)
    for i in range(len(pts)):
        q = 0
        for k, (o, y) in enumerate(prof):
            yy = base[i] + (y * tops[i] if y > 0 else y)
            j = nz(s[i] * 1.0, k * .7, seed, 1.3, seed) * .07
            v.append((pts[i, 0] + n[i, 0] * (o + j), yy + (j * .6 if y > .5 else 0), pts[i, 1] + n[i, 1] * (o + j)))
            if k:
                q += math.hypot(prof[k][0] - prof[k - 1][0], (prof[k][1] - prof[k - 1][1]) * h)
            uv.append((s[i], q))
    f = [(i * m + k, i * m + k + 1, (i + 1) * m + k + 1, (i + 1) * m + k) for i in range(len(pts) - 1) for k in range(m - 1)]
    f += [tuple(range(m)), tuple(range(len(v) - m, len(v)))[::-1]]
    v = np.array(v)
    g.add(v, [q[::-1] for q in f], "ashlar", "fieldstone", uv=uv, mask=np.clip(.5 + fbm(v, .4, seed, 2) * 1.4, 0, 1), dirt=np.clip(.8 - (v[:, 1] - np.repeat(base, m)) * 1.6, .05, .8), outward=True)
    for i in range(int(s[-1] * .8)):
        q = rng.uniform(.2, s[-1] - .2)
        k = min(int(np.searchsorted(s, q)) - 1, len(pts) - 2)
        t = (q - s[k]) / (s[k + 1] - s[k])
        p = pts[k] * (1 - t) + pts[k + 1] * t
        on = rng.random() < .62
        o = rng.uniform(-.14, .14) if on else rng.choice([-1, 1]) * rng.uniform(.38, .75)
        y = base[k] * (1 - t) + base[k + 1] * t + (tops[k] * .99 if on else 0)
        stone(g, (p[0] + n[k, 0] * o, y + .02, p[1] + n[k, 1] * o), rng.uniform(.10, .20), "limestone", seed=seed * 50 + i, sub=1, dirt=.1 if on else .4)
    return g


def rock(seed=0, r=.55, big=True):
    g = Geo()
    stone(g, (0, r * .16, -.1), r, "limestone", seed=seed, squash=(1.15, .72, .9), sub=2, dirt=.0)
    v = g.verts()
    if big:
        stone(g, (r * .95, .02, .12), r * .42, "limestone", seed=seed + 1, sub=2, dirt=.2)
        stone(g, (-r * .7, .0, .32), r * .28, "limestone", seed=seed + 2, sub=1, dirt=.3)
    return g


def rock_crest(seed=0):
    """Afloramento da crista: bancos de calcário empilhados em degraus, com blocos caídos."""
    g = Geo()
    rng = R(500 + seed)
    y = -.12
    for i, (r, h, n) in enumerate(((.98, .50, 2), (.82, .46, 2), (.66, .42, 1))):
        for k in range(n):
            x = (k - (n - 1) / 2) * r * 1.15 + rng.uniform(-.14, .14) + (.22 if seed % 2 else -.22) * i
            stone(g, (x, y + r * h * .45, -.62 - .10 * i + rng.uniform(-.06, .06)), r, "limestone", seed=520 + seed * 11 + i * 3 + k, squash=(1.08, h, .72), sub=2, rough=.42, dirt=.30 if i == 0 else .05)
        y += r * h * .92
    for i in range(6):
        a = rng.uniform(0, 6.28)
        stone(g, (math.cos(a) * rng.uniform(1.1, 1.6), .0, -.5 + math.sin(a) * rng.uniform(.6, .85)), rng.uniform(.10, .26), "limestone", seed=560 + seed * 7 + i, squash=(1.1, .7, .9), sub=1, dirt=.35)
    return g


def rock_shelter(seed=0):
    """Abrigo sob a rocha: laje larga em balanço, paredão ao fundo e sinais de quem já dormiu ali."""
    g = Geo()
    # cada pedra é levada à altura pedida (base, topo): a laje apoia no paredão, sem fresta
    def slab(x, z, r, sq, low, high, seed, sub=2):
        q = Geo()
        stone(q, (0, 0, 0), r, "limestone", seed=seed, squash=sq, sub=sub, rough=.38, dirt=.12)
        v = q.v[0]
        a, b = v[:, 1].min(), v[:, 1].max()
        v[:, 1] = low + (v[:, 1] - a) / (b - a) * (high - low)
        g.merge(q, (x, 0, z))
    for i, (x, z, r, sq, top) in enumerate(((-1.25, -2.55, 1.35, (.95, 1, .62), 2.75), (.05, -2.75, 1.45, (1.0, 1, .62), 2.90), (1.35, -2.52, 1.35, (.95, 1, .62), 2.70),
                                            (-1.95, -1.80, 1.05, (.58, 1, .95), 2.45), (2.00, -1.78, 1.05, (.58, 1, .92), 2.50))):
        slab(x, z, r, sq, -.25, top, 610 + i)
    slab(0, -1.55, 2.75, (1.06, .3, .74), 1.98, 2.92, 623, 3)
    slab(-.35, -2.15, 1.85, (1.08, .3, .72), 2.62, 3.30, 627)
    slab(.95, -2.6, 1.25, (1.1, .3, .75), 2.55, 3.12, 629)
    for i, (x, z, r) in enumerate(((-2.2, -.6, .26), (2.25, -.75, .30), (2.0, .05, .16), (-1.9, .15, .13))):
        stone(g, (x, .02, z), r, "limestone", seed=640 + i, sub=1, dirt=.4)
    lathe(g, [(.42, -.01), (.22, .025), (0, .035)], "gravel", 10, (.75, 0, -1.15), pal="ash", bumps=.25, seed=3)
    lathe(g, [(.72, -.02), (.50, .05), (0, .07)], "straw", 12, (-.65, 0, -1.25), bumps=.25, seed=6, squash=.62)
    return g


def branch_shelter(seed=0):
    """Cabana de galhos do pouso: esteios tortos, varas e cobertura de ramos ainda verdes."""
    g = Geo()
    rng = R(41)
    w, z0, z1, hf, hb = 1.22, -.10, -1.45, 1.98, 1.78
    for i, (x, z, h) in enumerate(((-w, z0, hf), (w, z0, hf), (-w, z1, hb), (w, z1, hb))):
        tube(g, [(x, -.3, z), (x + rng.uniform(-.05, .05), h * .5, z + rng.uniform(-.04, .04)), (x, h, z)], [.066, .056, .046], "wood", 7, wobble=.20, seed=70 + i, dirt=.2, cap_pal="wood_light")
    for z, h in ((z0, hf), (z1, hb)):
        tube(g, [(-w - .22, h, z), (0, h - .03, z), (w + .22, h + .01, z)], .042, "wood", 6, wobble=.16, seed=int(h * 9))
    for i in range(7):
        x = -w + i * w / 3 + rng.uniform(-.05, .05)
        tube(g, [(x, hf + .06, z0 + .28), (x + rng.uniform(-.06, .06), hb + .06, z1 - .25)], .026, "bark", 5, wobble=.2, seed=80 + i, cap_pal="wood_light")
    # miolo da cobertura e, por cima, ramos soltos que passam da beira
    y = lambda x, z: hb + .09 + (hf - hb) * (z - z1) / (z0 - z1)
    cloth(g, lambda u, v: ((u - .5) * 2 * (w + .20), y(0, z1 - .22 + v * (z0 - z1 + .46)) + .06 + .17 * min(1, 5 * min(u, 1 - u)) * min(1, 4 * min(v, 1 - v)) + nz(u * 9, v * 7, 2, 1, 3) * .07, z1 - .22 + v * (z0 - z1 + .46)), 22, 14, "straw", "green_dye", uv_size=(2.8, 1.8), fade=lambda u, v: .2 + .3 * nz(u * 5, v * 5, 1, 1, 8))
    for i in range(210):
        x, z = rng.uniform(-w - .22, w + .22), rng.uniform(z1 - .24, z0 + .28)
        if i % 5 < 3:   # a beira, de onde os ramos pendem
            x, z = ((-w - .22, z), (w + .22, z), (x, z0 + .30), (x, z1 - .26))[i % 4]
        a, s, t = rng.uniform(0, 6.28), rng.uniform(.22, .48), rng.uniform(.04, .075)
        dx, dz = math.cos(a), math.sin(a)
        q = y(x, z) + rng.uniform(.12, .20)
        tip = q - (rng.uniform(-.03, .05) if i % 3 else rng.uniform(.05, .30))
        g.add([(x - dz * t, q, z + dx * t), (x + dz * t, q, z - dx * t), (x + dx * s, tip, z + dz * s)], [(0, 1, 2)], "straw", pal=("green_dye", "green_dye", "olive", "green_dye", "none")[i % 5], uv=[(0, 0), (.1, 0), (.05, s)], double=True)
    # banco de tronco rachado
    block(g, (0, .36, -.62), (1.25, .10, .30), "planks", seed=9, rough=.10, dirt=.1)
    for x in (-.42, .42):
        stone(g, (x, .10, -.62), .19, "limestone", seed=int(x * 9) + 90, sub=1, squash=(1, .9, .9), dirt=.35)
    return g


def camp_mats(seed=0):
    """Duas esteiras de dormir, uma com a manta dobrada."""
    g = Geo()
    for i, (x, layer, pal, yaw) in enumerate(((-.52, "straw", "none", .06), (.50, "goathair", "wood_light", -.09))):
        m = Geo()
        cloth(m, lambda u, v: ((u - .5) * .78, .022 + .006 * math.sin(v * 34) + .03 * max(0, abs(v - .5) - .44) * 9 + nz(u * 4, v * 6, i, 1, 2) * .008, (v - .5) * 1.75), 6, 12, layer, pal, uv_size=(.8, 1.75), soil=lambda u, v: .30 + .3 * nz(u * 3, v * 4, i, 1, 5))
        block(m, (0, .085, -.70), (.44, .13, .24), "linen", .05, seed=14 + i, rough=.25, pal=("cream", "madder")[i])
        g.merge(m, (x, 0, -.62), yaw)
    block(g, (.52, .075, -.12), (.60, .09, .40), "linen", -.12, seed=21, rough=.16, pal="indigo")
    return g


def thorn_bush(seed=0):
    """Moita de espinhos: varas secas arqueadas saindo da mesma cepa, com farpas."""
    g = Geo()
    rng = R(900 + seed)
    for i in range(17):
        a, reach, h = i * 2.4 + rng.uniform(-.3, .3), rng.uniform(.28, .62), rng.uniform(.28, .66)
        dx, dz = math.cos(a), math.sin(a)
        pts = [(dx * .05, -.05, dz * .05), (dx * reach * .45, h * .72, dz * reach * .45), (dx * reach, h * rng.uniform(.75, 1.05), dz * reach)]
        tube(g, pts, [.015, .010, .004], "bark", 3, seed=seed * 20 + i, caps=False, pal="wood_dark" if i % 3 else "olive")
        for k in range(4):
            t = .35 + .16 * k
            p = np.array(pts[1]) * (1 - t) + np.array(pts[2]) * t
            b = a + rng.choice([-1, 1]) * rng.uniform(.7, 1.4)
            s = rng.uniform(.10, .20)
            q = p + [math.cos(b) * s, rng.uniform(.0, .12), math.sin(b) * s]
            g.add([p + [0, .007, 0], p - [0, .007, 0], q], [(0, 1, 2)], "bark", pal="wood_dark" if k % 2 else "olive", uv=[(0, 0), (.03, 0), (.01, s)], double=True)
    return g


def spring_rocks(seed=0):
    """Nascente: a água sai por uma fresta entre as pedras e enche uma poça rasa."""
    g = Geo()
    for i, (x, z, r, sq) in enumerate(((-1.22, -.72, .46, (1, .80, .85)), (-.55, -1.08, .60, (1, .92, .75)), (.42, -1.12, .66, (1, .98, .72)), (1.20, -.74, .50, (1, .78, .85)),
                                       (-.05, -1.42, .62, (1.2, 1.15, .7)))):
        stone(g, (x, r * sq[1] * .36, z), r, "limestone", seed=660 + i, squash=sq, sub=2, rough=.40, dirt=.22)
    # fundo da poça; a água é do jogo (scripts/view3d/spring3d.gd)
    rim = [(math.cos(a) * 1.02 * (1 + .07 * math.sin(a * 3 + 1)), .030, -.36 + math.sin(a) * .56 * (1 + .06 * math.sin(a * 4))) for a in np.linspace(0, 2 * math.pi, 25)[:-1]]
    g.add(rim, [tuple(range(len(rim)))[::-1]], "gravel", pal="wood_dark", dirt=.5)
    r = R(66)
    for i in range(17):
        a = i / 17 * 2 * math.pi
        if 1.15 < a < 1.55:   # por aqui a água passa para o rego
            continue
        stone(g, (math.cos(a) * 1.08, .015, -.36 + math.sin(a) * .62), float(r.uniform(.10, .19)), "limestone", seed=680 + i, squash=(1.2, .62, .9), sub=1, dirt=.35)
    for i in range(26):
        s = -1 if i % 2 else 1
        x, z, h = s * r.uniform(.98, 1.32), r.uniform(-.55, .22), r.uniform(.22, .50)
        b = r.uniform(-.13, .13, 2)
        g.add([(x - .012, 0, z), (x + .012, 0, z), (x + b[0], h, z + b[1])], [(0, 1, 2)], "straw", pal="green_dye" if i % 3 else "olive", uv=[(0, 0), (.03, 0), (.01, h)], double=True)
    return g


def lookout_rock(seed=0):
    """Laje larga do alto da serra, em dois degraus baixos, boa para subir e olhar longe."""
    g = Geo()
    stone(g, (-.10, .12, -.72), 1.58, "limestone", seed=701, squash=(1.02, .24, .56), sub=3, rough=.30, dirt=.18)
    stone(g, (-.50, .42, -.86), 1.02, "limestone", seed=704, squash=(1.05, .27, .58), sub=2, rough=.32, dirt=.05)
    stone(g, (1.05, .22, -.62), .72, "limestone", seed=707, squash=(1.05, .42, .75), sub=2, rough=.34, dirt=.12)
    for i, (x, z, r) in enumerate(((-1.55, -.2, .20), (1.65, -.15, .17), (.45, .10, .12), (-.7, .12, .10))):
        stone(g, (x, .0, z), r, "limestone", seed=710 + i, sub=1, dirt=.4)
    return g


# ---------------------------------------------------------------- itens no chão

def wild_herbs():
    """Pé de ervas do campo: folhas finas e miolos claros."""
    g = Geo()
    rng = R(33)
    for i in range(30):
        a, h, s = i * 2.4, rng.uniform(.13, .27), rng.uniform(.04, .13)
        x, z = math.cos(a), math.sin(a)
        t = .013
        m = (x * s * .5, h * .62, z * s * .5)
        g.add([(-z * t * .5, 0, x * t * .5), (z * t * .5, 0, -x * t * .5), (m[0] + z * t, m[1], m[2] - x * t), (m[0] - z * t, m[1], m[2] + x * t), (x * s, h, z * s)], [(0, 1, 2, 3), (3, 2, 4)], "straw", pal="green_dye" if i % 4 else "olive", uv=[(0, 0), (.02, 0), (.03, .1), (0, .1), (.01, .2)], double=True)
        if i % 5 == 0:
            stone(g, (x * s, h, z * s), .017, "wool", seed=i, sub=1, pal="cream")
    return g


def wool_tuft():
    g = Geo()
    for i, (x, z, r) in enumerate(((0, 0, .11), (.09, .03, .08), (-.08, .05, .075), (.02, -.08, .07))):
        stone(g, (x, r * .5, z), r, "wool", seed=i, squash=(1.1, .75, 1), sub=2, rough=.5)
    return g


def almonds():
    g = Geo()
    cloth(g, lambda u, v: ((u - .5) * .42, .012 + .03 * (abs(u - .5) + abs(v - .5)) ** 2 + nz(u * 5, v * 5, 0, 1, 1) * .008, (v - .5) * .38), 6, 6, "linen", "cream", uv_size=(.4, .4))
    rng = R(4)
    for i in range(22):
        a, q = i * 2.4, math.sqrt(i / 22) * .13
        lathe(g, [(0, -.016), (.013, -.006), (.015, .004), (0, .02)], "terracotta", 5, (math.cos(a) * q, .035 + (.13 - q) * .22, math.sin(a) * q), pal="wood_light")
    return g


def clay_jar():
    return jar(2, 1.0)


def cairn(seed=0):
    """Marco de trilha: pedras empilhadas por quem passa."""
    g = Geo()
    rng = R(12 + seed)
    y = -.06
    for i, r in enumerate((.36, .30, .25, .20, .155, .11, .075)):
        n = 3 if i < 2 else 1
        for k in range(n):
            a = 2.1 * k + i
            o = r * .62 if n > 1 else rng.uniform(-.02, .02)
            stone(g, (math.cos(a) * o, y + r * .42, -.12 + math.sin(a) * o), r * (.80 if n > 1 else 1), "limestone", seed=90 + i * 5 + k, squash=(1.15, .58, .95), sub=2, dirt=.35 if i == 0 else .05)
        y += r * .60
    for i in range(6):
        a = i * 1.1
        stone(g, (math.cos(a) * .52, .0, -.12 + math.sin(a) * .42), rng.uniform(.06, .12), "limestone", seed=140 + i, sub=1, dirt=.4)
    return g


def plant_fiber():
    """Feixe de fibra vegetal amarrado."""
    g = Geo()
    rng = R(8)
    for i in range(34):
        a, q = i * 2.4, math.sqrt(i / 34) * .055
        y, z = .06 + math.sin(a) * q, math.cos(a) * q
        s, b = rng.uniform(.24, .36), rng.uniform(-.05, .05)
        tube(g, [(-s, y + abs(b) * .3 - .02, z * 1.9 + b), (0, y, z), (s, y - .02, z * 2.2 - b)], .0065, "straw", 3, pal="green_dye" if i % 3 == 0 else "none", caps=False)
    tube(g, [(.02, .06 + math.sin(a) * .066, math.cos(a) * .066) for a in np.linspace(0, 2 * math.pi, 9)], .011, "bark", 4, caps=False)
    return g


def dry_wood():
    """Galhos secos para o fogo."""
    g = Geo()
    rng = R(21)
    for i in range(7):
        a, s = rng.uniform(-.45, .45), rng.uniform(.26, .42)
        x, z, y = rng.uniform(-.06, .06), (i % 4 - 1.5) * .07, .03 + (i // 4) * .05
        c, d = math.cos(a) * s, math.sin(a) * s
        tube(g, [(x - c, y, z - d), (x + c * .1, y + .025, z + .02), (x + c, y + .01, z + d)], [.022, .019, .011], "bark", 5, wobble=.25, seed=i)
        if i % 2:
            tube(g, [(x + c * .3, y + .02, z + d * .3), (x + c * .5, y + .10, z + d * .5 + .09)], [.010, .005], "bark", 4, seed=i + 9)
    return g


def flint():
    """Lascas de sílex."""
    g = Geo()
    for i, (x, z, r) in enumerate(((0, 0, .095), (.13, .05, .06), (-.11, .07, .055), (.03, -.12, .045))):
        stone(g, (x, r * .35, z), r, "limestone", seed=170 + i, squash=(1.3, .62, .85), sub=1, rough=.55, pal="ash", dirt=.0)
    return g


def cistern(seed=0):
    """Cisterna cavada na rocha, seca: boca de laje irregular e o escuro lá embaixo."""
    g = Geo()
    rng = R(31 + seed)
    lathe(g, [(1.02, -.10), (.98, .16), (.86, .27), (.66, .30), (.55, .24), (.50, .10), (.47, .035)], "limestone", 22, (0, 0, -.35), bumps=.10, seed=5, squash=.72, dirt=.25)
    lathe(g, [(.49, .06), (.25, .045), (0, .04)], "limestone", 18, (0, 0, -.35), pal="char", squash=.72)
    for i in range(13):
        a = i * .483 + rng.uniform(-.1, .1)
        q = rng.uniform(.96, 1.16)
        stone(g, (math.cos(a) * q, .02, -.35 + math.sin(a) * q * .74), rng.uniform(.10, .24), "limestone", seed=300 + i, squash=(1.2, .6, .9), sub=2, dirt=.35)
    # a corda velha e gasta de quem tirava água
    tube(g, [(.62, .31, -.10), (.75, .20, .10), (.92, .05, .30), (1.15, .015, .34), (1.22, .015, .20)], .013, "straw", 4, caps=False)
    return g
