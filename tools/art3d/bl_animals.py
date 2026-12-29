"""Ovelha, cabra, jumento, camelo e outros bichos: corpo em anéis, lã ou pelo por camada, esqueleto e animações.

  tools/blender/blender.exe -b --factory-startup --python tools/art3d/bl_animals.py
Modelados do zero (sem fonte externa). Saída: assets/3d/people/<bicho>.glb com idle, graze, walk, run.
Frente para -y no Blender (+z no Godot), como os personagens.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

from bl_common import L, OUT, args, bake_vertex_ao, export, fbm, material, reset, smooth

# parte -> índice na paleta do personagem (iguais aos de bl_people.py)
PT = {"face": 0, "coat": 1, "belly": 2, "cloth": 3, "mane": 5, "hoof": 6, "nose": 7, "eye": 9}

KINDS = {
    # tronco: (y, z, meia largura, meia altura); medidas de ovelha awassi de cauda gorda, cabra negra e jumento
    "sheep": dict(coat="wool", face="hair", bumps=.055, body=[(.46, .56, .07, .09), (.42, .56, .15, .17), (.28, .56, .20, .21), (.08, .55, .215, .225), (-.12, .56, .205, .215), (-.28, .58, .17, .19), (-.37, .61, .125, .15), (-.43, .635, .075, .10)],
                  neck=[(-.34, .64, .105, .125), (-.43, .73, .080, .092), (-.49, .81, .064, .072)], head=[(-.47, .845, .058, .066), (-.53, .862, .066, .072), (-.60, .845, .054, .058), (-.68, .812, .040, .042), (-.725, .792, .030, .030), (-.735, .787, .004, .004)],
                  legs=(.115, -.27, .31, .52, .034, .021), ear=(.125, .036, -.45), tail="fat", horns=False),
    "goat": dict(coat="goathair", face="hair", bumps=.012, body=[(.42, .60, .05, .07), (.38, .60, .11, .14), (.24, .59, .150, .175), (.06, .57, .160, .190), (-.12, .58, .150, .180), (-.27, .60, .120, .160), (-.34, .635, .09, .13), (-.39, .66, .055, .09)],
                 neck=[(-.32, .68, .075, .10), (-.40, .78, .058, .075), (-.45, .87, .050, .060)], head=[(-.43, .905, .048, .056), (-.49, .920, .056, .062), (-.56, .900, .046, .050), (-.64, .862, .034, .036), (-.685, .842, .026, .026), (-.695, .838, .004, .004)],
                 legs=(.095, -.25, .29, .56, .030, .017), ear=(.15, .032, -.75), tail="up", horns=True),
    "donkey": dict(coat="hair", face="hair", bumps=.006, body=[(.66, .92, .06, .09), (.60, .92, .15, .18), (.42, .90, .205, .235), (.12, .87, .225, .255), (-.18, .88, .210, .245), (-.42, .91, .170, .215), (-.55, .95, .125, .17), (-.63, .97, .07, .11)],
                   neck=[(-.50, .99, .100, .165), (-.64, 1.10, .080, .130), (-.76, 1.21, .068, .100)], head=[(-.735, 1.27, .070, .088), (-.81, 1.29, .080, .098), (-.92, 1.23, .066, .080), (-1.05, 1.14, .050, .060), (-1.13, 1.085, .046, .050), (-1.165, 1.065, .006, .006)],
                   legs=(.135, -.42, .47, .86, .050, .028), ear=(.24, .046, 1.25), tail="long", horns=False),
    # cão de pastor, boi de chifres longos e gato
    "dog": dict(coat="hair", face="hair", bumps=.006, body=[(.33, .47, .04, .06), (.30, .47, .085, .11), (.18, .46, .105, .125), (.02, .45, .120, .150), (-.13, .46, .120, .160), (-.24, .49, .095, .135), (-.30, .52, .07, .10), (-.34, .54, .04, .06)],
                neck=[(-.26, .54, .065, .085), (-.33, .62, .054, .066), (-.38, .69, .048, .054)], head=[(-.36, .725, .050, .054), (-.41, .735, .060, .060), (-.47, .715, .044, .044), (-.525, .698, .031, .031), (-.555, .692, .024, .024), (-.562, .690, .004, .004)],
                legs=(.075, -.18, .24, .44, .026, .015), ear=(.095, .034, .95), tail="curl", horns=False),
    "cattle": dict(coat="hair", face="hair", bumps=.006, body=[(.98, 1.08, .08, .12), (.92, 1.08, .20, .24), (.66, 1.04, .27, .32), (.24, .98, .31, .36), (-.18, .98, .30, .35), (-.50, 1.02, .25, .32), (-.68, 1.08, .18, .25), (-.78, 1.10, .10, .16)],
                   neck=[(-.60, 1.10, .140, .230), (-.78, 1.16, .110, .180), (-.92, 1.22, .095, .130)], head=[(-.90, 1.27, .095, .105), (-.99, 1.28, .110, .120), (-1.10, 1.20, .088, .100), (-1.24, 1.08, .068, .078), (-1.32, 1.01, .068, .066), (-1.355, .985, .008, .008)],
                   legs=(.185, -.56, .72, .96, .066, .038), ear=(.17, .050, .05), tail="long", horns="lyre"),
    "cat": dict(coat="hair", face="hair", bumps=.003, body=[(.19, .235, .02, .03), (.17, .235, .045, .058), (.10, .23, .055, .068), (.01, .225, .056, .068), (-.08, .23, .052, .066), (-.14, .24, .042, .055), (-.17, .25, .03, .04), (-.19, .255, .015, .02)],
                neck=[(-.14, .265, .036, .046), (-.18, .295, .034, .038), (-.215, .325, .034, .036)], head=[(-.195, .335, .030, .032), (-.225, .342, .040, .040), (-.26, .335, .034, .034), (-.285, .325, .021, .021), (-.297, .322, .014, .013), (-.30, .320, .003, .003)],
                legs=(.036, -.11, .13, .215, .015, .010), ear=(.050, .022, 1.15), tail="cat", horns=False),
    # dromedário de carga (uma corcova), só nas cenas dirigidas
    "camel": dict(coat="hair", face="hair", bumps=.014, body=[(.80, 1.34, .06, .09), (.74, 1.34, .17, .22), (.50, 1.37, .25, .29), (.18, 1.36, .30, .35), (-.14, 1.33, .31, .38), (-.44, 1.34, .26, .36), (-.64, 1.37, .17, .27), (-.74, 1.39, .09, .16)],
                  neck=[(-.56, 1.36, .160, .250), (-.82, 1.28, .132, .205), (-1.03, 1.34, .112, .170), (-1.16, 1.52, .098, .140), (-1.21, 1.76, .088, .118), (-1.22, 1.94, .080, .100)], head=[(-1.16, 2.00, .078, .092), (-1.27, 2.03, .098, .112), (-1.42, 1.98, .078, .088), (-1.57, 1.91, .066, .072), (-1.65, 1.88, .062, .062), (-1.68, 1.87, .008, .008)],
                  legs=(.165, -.46, .56, 1.26, .062, .044), ear=(.10, .036, .85), tail="long", horns=False),
}


class M:
    def __init__(self):
        self.v, self.f, self.uv, self.lay, self.part, self.w, self.n = [], [], [], [], [], [], []

    def add(self, v, f, lay, part, w, uv):
        o = len(self.v)
        self.v += [np.asarray(p, float) for p in v]
        # normal suave que atravessa a emenda do anel
        acc = {}
        ks = [tuple(np.round(p, 5)) for p in v]
        for q in f:
            a = np.cross(np.asarray(v[q[1]]) - v[q[0]], np.asarray(v[q[-1]]) - v[q[0]])
            for i in q:
                acc[ks[i]] = acc.get(ks[i], 0) + a
        self.n += [acc.get(k, np.array([0, 0, 1.0])) / (np.linalg.norm(acc.get(k, 1)) + 1e-12) for k in ks]
        self.w += w
        for q in f:
            self.f.append([i + o for i in q])
            self.lay.append(L[lay])
            self.part.append(PT[part])
            self.uv += [uv[i] for i in q]


def rings(m, sec, n, lay, part, wf, bumps=0, seed=0, caps=True, sharp=1.0):
    """Tubo elíptico: sec = [(centro, eixo lateral, eixo vertical, meia largura, meia altura)]."""
    v, uv, d = [], [], 0
    for i, (c, a, b, rx, rz) in enumerate(sec):
        c = np.asarray(c, float)
        if i:
            d += np.linalg.norm(c - np.asarray(sec[i - 1][0]))
        for j in range(n + 1):
            t = 2 * math.pi * (j % n) / n
            p = c + np.asarray(a) * math.cos(t) * rx + np.asarray(b) * math.sin(t) * rz
            if bumps:
                o = p - c
                k = 1 + (fbm([p * 1.0 + seed], 9.0, seed, 3)[0] * bumps * 1.2 + abs(fbm([p + seed], 16.0, seed + 4, 2)[0]) * bumps) / (np.linalg.norm(o) + .02)
                p = c + o * k
            v.append(p)
            uv.append((j / n * 2 * math.pi * max(rx, rz), d))
    k = n + 1
    f = [(i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j) for i in range(len(sec) - 1) for j in range(n)]
    v = np.array(v)
    c0 = v.mean(0)
    if sum(np.dot(np.cross(v[q[1]] - v[q[0]], v[q[3]] - v[q[0]]), v[list(q)].mean(0) - np.asarray(sec[q[0] // k][0])) for q in f) < 0:
        f = [q[::-1] for q in f]
    if caps:
        f2 = [tuple(range(n)), tuple((len(sec) - 1) * k + i for i in range(n))]
        for q, s in ((f2[0], 0), (f2[1], len(sec) - 1)):
            p = v[list(q)]
            out = np.asarray(sec[0][0], float) - np.asarray(sec[1][0], float) if s == 0 else np.asarray(sec[-1][0], float) - np.asarray(sec[-2][0], float)
            f.append(q if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), out) > 0 else q[::-1])
    m.add(v, f, lay, part, [wf(p) for p in v], uv)


def mix(*a):
    d = {}
    for k, w in a:
        if w > .005:
            d[k] = d.get(k, 0) + w
    s = sum(d.values())
    return {k: w / s for k, w in d.items()}


def build(kind):
    c = KINDS[kind]
    reset()
    m = M()
    X, Zu = (1, 0, 0), (0, 0, 1)
    B, N, H = c["body"], c["neck"], c["head"]
    neck0, neck1 = np.array([0, N[0][0], N[0][1]]), np.array([0, H[0][0] + .01, H[0][1] - .02])

    def wbody(p):
        n = smooth(neck0[1] + .10, neck0[1] - .06, p[1]) * smooth(neck0[2] - .12, neck0[2] + .02, p[2])
        return mix(("body", 1 - n), ("neck", n))

    def wneck(p):
        t = np.dot(p - neck0, neck1 - neck0) / np.dot(neck1 - neck0, neck1 - neck0)
        a, b = smooth(-.35, .30, t), smooth(.72, 1.08, t)
        return mix(("body", 1 - a), ("neck", a * (1 - b)), ("head", a * b))
    dirn = lambda L_, i: np.array([0, L_[min(i + 1, len(L_) - 1)][0] - L_[max(i - 1, 0)][0], L_[min(i + 1, len(L_) - 1)][1] - L_[max(i - 1, 0)][1]])
    def sect(L_):
        out = []
        for i, (y, z, rx, rz) in enumerate(L_):
            d = dirn(L_, i)
            d /= np.linalg.norm(d)
            out.append(((0, y, z), X, np.array([0, -d[2], d[1]]) * (-1 if d[1] > 0 else 1) * -1, rx, rz))
        return out
    dense = lambda a: a if kind != "sheep" else [tuple(np.array(a[i]) * (1 - t) + np.array(a[i + 1]) * t) for i in range(len(a) - 1) for t in (0, .5)] + [a[-1]]
    rings(m, sect(dense(B)), 24 if kind == "sheep" else 18, c["coat"], "coat", wbody, c["bumps"], 3)
    rings(m, sect(N), 12, c["coat"], "coat", wneck, c["bumps"] * .7, 7, caps=False)
    rings(m, sect(H), 10, c["face"], "face", lambda p: {"head": 1.0})
    if kind == "sheep":  # topete de lã
        rings(m, [((0, H[0][0] + .035, H[0][1] + .01), X, Zu, .045, .045), ((0, H[0][0] - .01, H[0][1] + .035), X, Zu, .062, .050), ((0, H[1][0] - .012, H[1][1] + .045), X, Zu, .040, .030)], 9, "wool", "coat", lambda p: {"head": 1.0}, .02, 5)
    # focinho, olhos, orelhas
    y, z, rx, rz = H[-2]
    rings(m, [((0, y + .02, z + .002), X, Zu, rx * 1.08, rz * 1.05), ((0, y - .004, z - .003), X, Zu, rx * 1.02, rz * .98), ((0, y - .013, z - .006), X, Zu, .004, .004)], 9, c["face"], "nose", lambda p: {"head": 1.0}, caps=False)
    ey, ez, ex = (H[1][0] + H[2][0]) / 2 - .002, (H[1][1] + H[2][1]) / 2 + H[1][3] * .30, H[1][2] * .90
    er = H[1][3] * .17
    for s in (1, -1):
        rings(m, [((s * (ex - er * .4), ey, ez), (0, 1, 0), Zu, er * 1.1, er), ((s * (ex + er * .25), ey, ez), (0, 1, 0), Zu, er * .7, er * .62), ((s * (ex + er * .45), ey, ez), (0, 1, 0), Zu, .001, .001)], 8, "skin", "eye", lambda p: {"head": 1.0}, caps=False)
        ln, wd, ang = c["ear"]
        b = np.array([s * H[1][2] * .72, H[0][0] - .015, H[0][1] + H[0][3] * .55])
        d = np.array([s * math.cos(ang), .10 if kind not in ("donkey", "dog", "cat") else (.16 if kind == "donkey" else -.05), math.sin(ang)])
        d /= np.linalg.norm(d)
        side = np.array([0, 1, 0]) - d * d[1]
        side /= np.linalg.norm(side)
        up = np.cross(d, side)
        rings(m, [(b + d * ln * t + up * .02 * math.sin(t * 3), side, up, wd * w, wd * .28 * w) for t, w in ((0, .45), (.25, .85), (.55, 1.0), (.82, .62), (1.0, .08))], 8, c["face"], "face", lambda p: {"head": 1.0})
        if c["horns"] == "lyre":
            hb = np.array([s * .055, H[0][0] - .02, H[0][1] + H[0][3] * .75])
            rings(m, [(hb + [s * (.30 * math.sin(t * 2.5) + .02 * t), -.05 * t, .62 * t ** 1.15], X, (0, 1, .1), .036 * (1 - .82 * t), .036 * (1 - .82 * t)) for t in np.linspace(0, 1, 9)], 8, "hair", "hoof", lambda p: {"head": 1.0})
        elif c["horns"]:
            hb = np.array([s * .022, H[0][0] - .005, H[0][1] + H[0][3] * .8])
            rings(m, [(hb + [s * .045 * t ** 1.5, .17 * t ** 1.4, .15 * math.sin(t * 2.1)], X, (0, .5, .8), .016 * (1 - .8 * t), .020 * (1 - .8 * t)) for t in np.linspace(0, 1, 6)], 6, "hair", "hoof", lambda p: {"head": 1.0})
    # cauda
    by, bz = B[0][0], B[0][1]
    if c["tail"] == "fat":
        rings(m, [((0, by - .03, bz + .10), X, (0, .4, .9), .085, .05), ((0, by + .035, bz + .02), X, (0, 1, .3), .125, .050), ((0, by + .045, bz - .10), X, (0, 1, 0), .120, .048), ((0, by + .035, bz - .19), X, (0, 1, 0), .070, .035), ((0, by + .03, bz - .25), X, (0, 1, 0), .022, .016)], 10, "wool", "coat", lambda p: mix(("body", .5), ("tail", .5)), .022, 9)
    elif c["tail"] == "up":
        rings(m, [((0, by - .02, bz + .05), X, Zu, .03, .025), ((0, by + .05, bz + .11), X, (0, -.6, .8), .035, .018), ((0, by + .07, bz + .18), X, (0, -1, 0), .008, .006)], 7, c["coat"], "coat", lambda p: {"tail": 1.0})
    elif c["tail"] == "curl":
        rings(m, [((0, by + .13 * math.sin(t * 1.9) - .02, bz + .02 + .24 * t - .05 * t * t), X, (0, .7, -.7), r, r) for t, r in ((0, .020), (.3, .024), (.6, .030), (.85, .022), (1, .004))], 7, "hair", "coat", lambda p: {"tail": 1.0})
    elif c["tail"] == "cat":
        rings(m, [((0, by + .15 * t - .02 - .05 * t ** 4, bz - .02 + .19 * t * t), X, (0, -.7, .7), r, r) for t, r in ((0, .010), (.25, .009), (.45, .0085), (.65, .008), (.82, .0075), (.94, .007), (1, .002))], 6, "hair", "mane", lambda p: {"tail": 1.0})
    else:
        rings(m, [((0, by - .02, bz + .06), X, Zu, .030, .028), ((0, by + .05, bz - .02), X, (0, 1, .2), .022, .022), ((0, by + .055, bz - .28), X, (0, 1, 0), .017, .017), ((0, by + .05, bz - .36), X, (0, 1, 0), .034, .034), ((0, by + .04, bz - .54), X, (0, 1, 0), .012, .012)], 7, "hair", "mane", lambda p: mix(("tail", 1.0)))
        # crina curta e em pé
        g = []
        for i in range(7 if kind == "donkey" else 0):
            t = i / 6
            p = neck0 * (1 - t) + neck1 * t + [0, .06 * (1 - t) + .045, .10 * (1 - t) + .055]
            g.append((p, X, (0, .55, .83), .016, .040 * (1 - .3 * t)))
        if g:
            rings(m, g, 6, "hair", "mane", wneck)
    # patas: coxa/braço dentro do corpo, jarrete, canela e casco
    lx, fy, by2, top, r0, r1 = c["legs"]
    leg = {}
    for s in (1, -1):
        for front, y0 in ((True, fy), (False, by2)):
            S = ("F" if front else "B") + (".L" if s > 0 else ".R")
            up = np.array([s * lx, y0, top])
            kn = np.array([s * lx * .98, y0 + (-.012 if front else .055) * top / .52, top * (.52 if front else .54)])
            an = np.array([s * lx * .96, y0 + (.004 if front else .022) * top / .52, top * .13])
            ft = np.array([s * lx * .96, an[1] - .012, .0])
            leg[S] = (up, kn, an, ft)
            sec = []
            for t, w in ((0, 2.3 if not front else 1.9), (.4, 1.55), (.8, 1.05), (1.0, 1.0)):
                p = up * (1 - t) + kn * t
                sec.append((p, X, (0, 1, 0), r0 * w * .85, r0 * w * 1.15))
            for t, w in ((.15, .95), (.5, 1.0), (.85, 1.12), (1, 1.18)):
                p = kn * (1 - t) + an * t
                sec.append((p, X, (0, 1, 0), r1 * w, r1 * w * 1.1))
            def wl(p, up=up, kn=kn, an=an, S=S):
                a = smooth(up[2] + .02, up[2] - top * .22, p[2])
                k = smooth(kn[2] + .05 * top, kn[2] - .05 * top, p[2])
                return mix(("body", 1 - a), ("up" + S, a * (1 - k)), ("lo" + S, a * k))
            rings(m, sec, 8, c["face"] if kind != "goat" else c["coat"], "face", wl)
            rings(m, [(an + [0, -.002, -.008], X, (0, 1, 0), r1 * 1.18, r1 * 1.3), ((an + ft) / 2, X, (0, 1, 0), r1 * 1.25, r1 * 1.45), (ft, X, (0, 1, 0), r1 * 1.4, r1 * 1.75)], 8, "hair", "hoof", wl)
    if kind == "camel":  # corcova, manta em volta dela e fardos amarrados dos dois lados
        hump = lambda p: {"body": 1.0}
        rings(m, [((0, .10 + .05 * t, 1.56 + .56 * t), X, (0, 1, 0), .245 * w, .43 * w) for t, w in ((0, 1.0), (.25, .90), (.5, .70), (.75, .46), (.92, .24), (1, .04))], 16, "hair", "coat", hump, .02, 21)
        rings(m, [((0, .11, 1.50 + h), X, (0, 1, 0), .305 * w, .50 * w) for h, w in ((.0, 1.05), (.10, 1.02), (.20, .93), (.215, .84), (.12, .86))], 18, "wool", "cloth", hump, .012, 22, caps=False)
        for s in (1, -1):
            for y, r_, sd in ((-.14, .185, 23), (.33, .175, 24)):
                b = np.array([s * .43, y, 1.24])
                rings(m, [(b + [s * .02 * math.sin(h * 3), 0, h], X, (0, 1, 0), r_ * .80 * w, r_ * 1.20 * w) for h, w in ((-.30, .30), (-.27, .80), (-.12, 1.04), (.06, 1.0), (.20, .82), (.27, .46), (.33, .30))], 11, "linen", "belly", hump, .02, sd + s)
            rings(m, [((s * x, .10, z), (0, 1, 0), (s * .5, 0, 1), .30, .018) for x, z in ((.24, 1.66), (.36, 1.60), (.50, 1.50), (.60, 1.38), (.62, 1.22))], 6, "linen", "nose", hump, caps=False)
    if kind == "donkey":  # manta dobrada e dois cestos de carga
        def saddle(u, v):
            t = (u - .5) * 2.5
            y = -.22 + .56 * v
            rx, rz = .245, .275
            return (math.sin(t) * rx, y, .875 + math.cos(t) * rz + .004 * math.sin(v * 30))
        nu, nv = 14, 6
        v = [saddle(a / nu, b / nv) for b in range(nv + 1) for a in range(nu + 1)]
        f = [(b * (nu + 1) + a, b * (nu + 1) + a + 1, (b + 1) * (nu + 1) + a + 1, (b + 1) * (nu + 1) + a) for b in range(nv) for a in range(nu)]
        q = np.array([v[i] for i in f[nu // 2]])
        if np.cross(q[1] - q[0], q[3] - q[0])[2] < 0:
            f = [x[::-1] for x in f]
        m.add(v, f, "wool", "cloth", [{"body": 1.0}] * len(v), [(p[0], p[1]) for p in v])
        for s in (1, -1):
            b = np.array([s * .32, .05, .60])
            rings(m, [(b + [0, 0, h], X, (0, 1, 0), .105 * w, .20 * w) for h, w in ((0, .80), (.10, .95), (.22, 1.02), (.27, 1.06), (.255, .92), (.18, .85))], 12, "wicker", "nose", lambda p: {"body": 1.0}, caps=False)
            rings(m, [(b + [0, 0, .16], X, (0, 1, 0), .088, .17), (b + [0, 0, .25], X, (0, 1, 0), .070, .14), (b + [0, 0, .275], X, (0, 1, 0), .01, .02)], 10, "linen", "belly", lambda p: {"body": 1.0}, .02, 3, caps=False)

    v = np.array(m.v)
    me = bpy.data.meshes.new(kind)
    me.from_pydata(v.tolist(), [], m.f)
    ids = np.array([i for f in m.f for i in f])
    n = [len(f) for f in m.f]
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([(a, 1 - b) for a, b in m.uv], np.float32).ravel())
    lay = np.repeat(m.lay, n)
    me.uv_layers.new(name="UV2").data.foreach_set("uv", np.stack([lay, 1.0 - lay], 1).astype(np.float32).ravel())
    part = np.repeat(m.part, n)
    me.color_attributes.new("Color", "BYTE_COLOR", "CORNER").data.foreach_set("color", np.stack([np.ones(len(ids)), np.zeros(len(ids)), (part + .35) / 255.0, np.zeros(len(ids))], 1).astype(np.float32).ravel())
    me.polygons.foreach_set("use_smooth", [True] * len(m.f))
    me.normals_split_custom_set_from_vertices(np.array(m.n).tolist())
    ob = bpy.data.objects.new(kind, me)
    bpy.context.scene.collection.objects.link(ob)
    bake_vertex_ao([ob], .35, 32, floor=.25)
    me.materials.append(material("actor"))
    for i, w in enumerate(m.w):
        for b, x in w.items():
            (ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b)).add([i], float(x), "REPLACE")
    arm = bpy.data.objects.new("rig", bpy.data.armatures.new("rig"))
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    def bone(name, h, t, par=None):
        e = arm.data.edit_bones.new(name)
        e.head, e.tail = h, t
        if par:
            e.parent = arm.data.edit_bones[par]
    zc = B[3][1]
    bone("body", (0, B[1][0], zc), (0, neck0[1], zc))
    bone("neck", neck0, neck1, "body")
    bone("head", neck1, (0, H[-2][0], H[-2][1]), "neck")
    bone("tail", (0, by - .02, bz + .06), (0, by + .05, bz - .2), "body")
    for S, (up, kn, an, ft) in leg.items():
        bone("up" + S, up, kn, "body")
        bone("lo" + S, kn, ft, "up" + S)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.parent = arm
    ob.modifiers.new("rig", "ARMATURE").object = arm
    animate(arm, leg, neck0, neck1, H, top, kind)
    print(kind, "tris", sum(len(f) - 2 for f in m.f))
    export([arm], os.path.join(OUT, "people", kind + ".glb"), materials=False, export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_optimize_animation_size=True, export_skins=True)


def animate(arm, leg, n0, n1, H, top, kind):
    AX, AY, AZ = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    rest = {b.name: b.matrix_local.to_3x3() for b in arm.data.bones}
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    arm.animation_data_create()

    def key(frame, rot, off):
        for pb in arm.pose.bones:
            q = Quaternion()
            for ax, deg in rot.get(pb.name, []):
                q = Quaternion(ax, math.radians(deg)) @ q
            r = rest[pb.name]
            pb.rotation_quaternion = (r.inverted() @ q.to_matrix() @ r).to_quaternion()
            pb.keyframe_insert("rotation_quaternion", frame=frame)
        pb = arm.pose.bones["body"]
        pb.location = rest["body"].inverted() @ Vector(off)
        pb.keyframe_insert("location", frame=frame)

    def ik(S, dy, dz, off):
        up, kn, an, ft = leg[S]
        l1, l2 = math.hypot(*(kn - up)[1:]), math.hypot(*(ft - kn)[1:])
        ty, tz = ft[1] + dy - up[1] - off[1], ft[2] + dz - up[2] - off[2]
        d = min(math.hypot(ty, tz), (l1 + l2) * .9995)
        base = math.atan2(ty, -tz)
        c1 = math.acos(max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))))
        c2 = math.acos(max(-1, min(1, (l2 * l2 + d * d - l1 * l1) / (2 * l2 * d))))
        f = 1 if S[0] == "B" else -1        # jarrete dobra para trás, joelho da frente para a frente
        r1, r2 = math.atan2((kn - up)[1], -(kn - up)[2]), math.atan2((ft - kn)[1], -(ft - kn)[2])
        t1, t2 = base + c1 * f, base - c2 * f
        a, b = math.degrees(t1 - r1), math.degrees(t2 - r2)
        return {"up" + S: [(AX, a)], "lo" + S: [(AX, b - a)]}

    def action(name, frames, fn):
        a = bpy.data.actions.new(name)
        arm.animation_data.action = a
        for f in range(frames + 1):
            key(f + 1, *fn(f / frames))
        a.use_fake_user = True

    def gait(D, duty, lift, phase, bob):
        def fn(t):
            off = (0, 0, -.012 * top + bob * math.cos(4 * math.pi * t))
            r = {}
            for S, ph in phase.items():
                p = (t + ph) % 1
                h = D * duty / 2
                if p < duty:
                    y, z = -h + 2 * h * p / duty, 0.0
                else:
                    q = (p - duty) / (1 - duty)
                    y, z = h - 2 * h * q * q * (3 - 2 * q), lift * math.sin(math.pi * q)
                r.update(ik(S, y, z, off))
            s = math.sin(4 * math.pi * t)
            r["body"] = [(AY, 1.6 * math.sin(2 * math.pi * t)), (AZ, 1.6 * math.cos(2 * math.pi * t))]
            r["neck"] = [(AX, 5 * s + 4)]
            r["head"] = [(AX, -3 * s - 2)]
            r["tail"] = [(AZ, 9 * math.sin(2 * math.pi * t))]
            return r, off
        return fn
    action("walk", 28, gait(top * 1.25, .64, top * .13, {"F.L": 0, "B.R": .25 + .5, "F.R": .5, "B.L": .25} if kind != "camel" else {"F.L": 0, "B.L": .12, "F.R": .5, "B.R": .62}, .006 * top))
    action("run", 16, gait(top * 2.0, .42, top * .22, {"F.L": 0, "B.R": .02, "F.R": .5, "B.L": .52}, .035 * top))

    def idle(t):
        w = 2 * math.pi * t
        r = {}
        for S in leg:
            r.update(ik(S, 0, 0, (0, 0, .002 * math.sin(w * 2))))
        r["neck"] = [(AX, 3 * math.sin(w)), (AZ, 10 * math.sin(w))]
        r["head"] = [(AZ, 9 * math.sin(w * 1 + .7)), (AX, 3 * math.sin(3 * w))]
        r["tail"] = [(AZ, 14 * math.sin(6 * w) * max(0, math.sin(w)))]
        return r, (0, 0, .002 * math.sin(w * 2))
    action("idle", 150, idle)
    # pastar: abaixa pescoço e cabeça até o focinho encostar no capim
    vec = n1 - n0
    drop = {"sheep": (78, 26), "goat": (82, 28), "donkey": (82, 22), "dog": (58, 10), "cattle": (76, 24), "cat": (40, 4), "camel": (16, 4)}[kind]

    def graze(t):
        w = 2 * math.pi * t
        r, o = idle(0)
        k = 1 - .10 * max(0, math.sin(w))
        r["neck"] = [(AX, drop[0] * k), (AZ, 7 * math.sin(w))]
        r["head"] = [(AX, -drop[1] * k + 4 * math.sin(w * 8)), (AZ, 5 * math.sin(w * 2))]
        r["tail"] = [(AZ, 12 * math.sin(4 * w))]
        return r, o
    action("graze", 120, graze)
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.rotation_quaternion, pb.location = (1, 0, 0, 0), (0, 0, 0)
    for a in bpy.data.actions:
        t = arm.animation_data.nla_tracks.new()
        t.name = a.name
        st = t.strips.new(a.name, 1, a)
        if not st.action_slot and a.slots:
            st.action_slot = a.slots[0]
        t.mute = True


def preview(kind, path):
    from mathutils import Euler
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "VERTEX"
    sc.render.resolution_x, sc.render.resolution_y = 520, 420
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    k = {"donkey": 1.6, "cattle": 2.0, "cat": .5, "camel": 2.1}.get(kind, 1)
    cam.data.ortho_scale = 1.9 * k
    ob, arm = bpy.data.objects[kind], bpy.data.objects["rig"]
    a = np.empty(len(ob.data.loops) * 4, np.float32)
    ob.data.color_attributes["Color"].data.foreach_get("color", a)
    a = a.reshape(-1, 4)
    tint = np.array([(.18, .11, .07), (.62, .56, .46), (.5, .4, .3), (.4, .12, .08), (0, 0, 0), (.08, .06, .05), (.06, .05, .04), (.15, .10, .08), (0, 0, 0), (.02, .02, .02)])
    col = ob.data.color_attributes.new("prev", "BYTE_COLOR", "CORNER")
    col.data.foreach_set("color", np.c_[tint[np.round(a[:, 2] * 255).astype(int)] * a[:, :1], np.ones(len(a))].astype(np.float32).ravel())
    ob.data.color_attributes.active_color = col
    for i, (ang, act, fr) in enumerate([(90, None, 1), (35, None, 1), (90, "walk", 8), (90, "graze", 30)]):
        arm.animation_data.action = bpy.data.actions[act] if act else None
        if act:
            arm.animation_data.action_slot = bpy.data.actions[act].slots[0]
        sc.frame_set(fr)
        an = math.radians(ang)
        cam.location = (math.sin(an) * 6, -math.cos(an) * 6 - (.12 * k if ang == 90 else 0), .55 * k)
        cam.rotation_euler = Euler((math.pi / 2, 0, an))
        sc.render.filepath = f"{path}/{kind}_{i}.png"
        bpy.ops.render.render(write_still=True)


def goose():
    """Ganso: corpo em gota, pescoço em S, bico e pés; duas pernas que alternam o passo."""
    reset()
    m = M()
    X, Zu = (1, 0, 0), (0, 0, 1)
    body = lambda p: mix(("body", 1 - smooth(-.12, -.20, p[1])), ("neck", smooth(-.12, -.20, p[1])))
    rings(m, [((0, y, z), X, Zu, a, b) for y, z, a, b in ((.36, .42, .012, .008), (.30, .40, .045, .028), (.20, .36, .100, .085), (.06, .32, .135, .125), (-.08, .32, .125, .125), (-.18, .36, .085, .095), (-.23, .41, .055, .060))], 14, "hair", "coat", body)
    rings(m, [((0, y, z), X, (0, .8, .6), a, a) for y, z, a in ((-.19, .39, .060), (-.25, .47, .040), (-.255, .56, .030), (-.235, .65, .027), (-.25, .71, .030))], 9, "hair", "coat", lambda p: mix(("neck", 1 - smooth(.62, .72, p[2])), ("head", smooth(.62, .72, p[2]))), caps=False)
    rings(m, [((0, y, z), X, Zu, a, b) for y, z, a, b in ((-.215, .725, .016, .018), (-.24, .735, .034, .036), (-.28, .732, .032, .033), (-.31, .722, .020, .022))], 9, "hair", "coat", lambda p: {"head": 1.0})
    rings(m, [((0, y, z), X, Zu, a, b) for y, z, a, b in ((-.300, .722, .020, .021), (-.345, .712, .018, .012), (-.385, .704, .013, .006), (-.392, .702, .002, .002))], 8, "skin", "nose", lambda p: {"head": 1.0}, caps=False)
    for s in (1, -1):
        rings(m, [((s * .030, -.268, .745), (0, 1, 0), Zu, .007, .007), ((s * .035, -.268, .745), (0, 1, 0), Zu, .001, .001)], 6, "skin", "eye", lambda p: {"head": 1.0}, caps=False)
        # asa dobrada sobre o corpo
        rings(m, [((s * x, y, z), (0, .2, 1), (1, 0, 0), a, b) for x, y, z, a, b in ((.10, -.13, .36, .03, .012), (.128, -.05, .355, .085, .022), (.130, .08, .36, .080, .022), (.085, .22, .385, .045, .016), (.03, .33, .405, .010, .006))], 8, "hair", "mane", lambda p: {"body": 1.0})
        S = ".L" if s > 0 else ".R"
        rings(m, [((s * .06, .02, .24), X, (0, 1, 0), .034, .040), ((s * .06, .03, .16), X, (0, 1, 0), .014, .015), ((s * .06, .03, .03), X, (0, 1, 0), .010, .011), ((s * .06, .03, .012), X, (0, 1, 0), .012, .013)], 6, "skin", "face", lambda p, S=S: mix(("body", smooth(.18, .24, p[2])), ("upF" + S, 1 - smooth(.18, .24, p[2]))))
        rings(m, [((s * .06, .045, .010), X, Zu, .012, .008), ((s * .06, -.01, .010), X, Zu, .035, .007), ((s * .06, -.055, .007), X, Zu, .046, .004)], 6, "skin", "face", lambda p, S=S: {"upF" + S: 1.0})
    return finish_goose(m)


def finish_goose(m):
    me = bpy.data.meshes.new("goose")
    me.from_pydata(np.array(m.v).tolist(), [], m.f)
    n = [len(f) for f in m.f]
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([(a, 1 - b) for a, b in m.uv], np.float32).ravel())
    lay, part = np.repeat(m.lay, n), np.repeat(m.part, n)
    me.uv_layers.new(name="UV2").data.foreach_set("uv", np.stack([lay, 1.0 - lay], 1).astype(np.float32).ravel())
    k = len(part)
    me.color_attributes.new("Color", "BYTE_COLOR", "CORNER").data.foreach_set("color", np.stack([np.ones(k), np.zeros(k), (part + .35) / 255.0, np.zeros(k)], 1).astype(np.float32).ravel())
    me.polygons.foreach_set("use_smooth", [True] * len(m.f))
    me.normals_split_custom_set_from_vertices(np.array(m.n).tolist())
    ob = bpy.data.objects.new("goose", me)
    bpy.context.scene.collection.objects.link(ob)
    bake_vertex_ao([ob], .25, 32, floor=.25)
    me.materials.append(material("actor"))
    for i, w in enumerate(m.w):
        for b, x in w.items():
            (ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b)).add([i], float(x), "REPLACE")
    arm = bpy.data.objects.new("rig", bpy.data.armatures.new("rig"))
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, h, t, par in (("body", (0, .2, .33), (0, -.15, .33), None), ("neck", (0, -.18, .40), (0, -.24, .66), "body"), ("head", (0, -.24, .69), (0, -.36, .70), "neck"), ("upF.L", (.06, .02, .22), (.06, .03, .02), "body"), ("upF.R", (-.06, .02, .22), (-.06, .03, .02), "body")):
        e = arm.data.edit_bones.new(name)
        e.head, e.tail = h, t
        if par:
            e.parent = arm.data.edit_bones[par]
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.parent = arm
    ob.modifiers.new("rig", "ARMATURE").object = arm
    AX, AY, AZ = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    rest = {b.name: b.matrix_local.to_3x3() for b in arm.data.bones}
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    arm.animation_data_create()

    def action(name, frames, fn):
        a = bpy.data.actions.new(name)
        arm.animation_data.action = a
        for f in range(frames + 1):
            rot = fn(2 * math.pi * f / frames)
            for pb in arm.pose.bones:
                q = Quaternion()
                for ax, deg in rot.get(pb.name, []):
                    q = Quaternion(ax, math.radians(deg)) @ q
                r = rest[pb.name]
                pb.rotation_quaternion = (r.inverted() @ q.to_matrix() @ r).to_quaternion()
                pb.keyframe_insert("rotation_quaternion", frame=f + 1)
        a.use_fake_user = True
    walk = lambda k: lambda w: {"upF.L": [(AX, k * math.sin(w))], "upF.R": [(AX, -k * math.sin(w))], "body": [(AY, 5 * math.sin(w))], "neck": [(AX, 5 * math.sin(2 * w))], "head": [(AX, -5 * math.sin(2 * w))]}
    action("walk", 20, walk(24))
    action("run", 12, walk(34))
    action("idle", 130, lambda w: {"neck": [(AZ, 16 * math.sin(w)), (AX, 4 * math.sin(2 * w))], "head": [(AZ, 22 * math.sin(w + .8))]})
    action("graze", 110, lambda w: {"neck": [(AX, 96 - 14 * max(0, math.sin(w))), (AZ, 8 * math.sin(w))], "head": [(AX, -22 + 7 * math.sin(w * 7))], "body": [(AX, 9)]} | {k: [(AX, -9)] for k in ("upF.L", "upF.R")})
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.rotation_quaternion, pb.location = (1, 0, 0, 0), (0, 0, 0)
    for a in bpy.data.actions:
        t = arm.animation_data.nla_tracks.new()
        t.name = a.name
        st = t.strips.new(a.name, 1, a)
        if not st.action_slot and a.slots:
            st.action_slot = a.slots[0]
        t.mute = True
    print("goose tris", sum(len(f) - 2 for f in m.f))
    export([arm], os.path.join(OUT, "people", "goose.glb"), materials=False, export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_optimize_animation_size=True, export_skins=True)


for k in [a for a in args() if a in KINDS or a == "goose"] or list(KINDS) + ["goose"]:
    if k == "goose":
        goose()
    else:
        build(k)
    if "--preview" in args() and (k in KINDS or k == "goose"):
        preview(k, args()[args().index("--preview") + 1])
