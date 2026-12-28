"""O que muda de uma região para outra ao gerar o cenário 3D (relevo, estrada, clareiras).

A disposição (árvores, tendas, caminhos) vem sempre do mapa 2D, em layout/<região>.json.
Aqui fica só o que o mapa 2D não diz: por onde a estrada curva de verdade, onde o chão
sobe, como são os morros em volta e quais cercas e muros completam a paisagem.
Usado por make_hills.py (Python comum) e por bl_region.py (Blender).
"""
import json
import math
import os
import sys

import numpy as np

ROOT = os.path.dirname(os.path.abspath(__file__))


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Line:
    """Caminho desenhado por pontos: cantos arredondados e distância com sinal, em grade."""
    STEP = .25

    def __init__(self, pts, rect, rounds=4):
        p = np.array(pts, float)
        for _ in range(rounds):
            q = np.empty((len(p) * 2 - 2, 2))
            q[0::2], q[1::2] = p[:-1] * .75 + p[1:] * .25, p[:-1] * .25 + p[1:] * .75
            p = np.vstack([p[:1], q, p[-1:]])
        self.p = p
        self.x0, self.z0 = rect[0] - 4, rect[1] - 4
        xs, zs = np.arange(self.x0, rect[2] + 4.01, self.STEP), np.arange(self.z0, rect[3] + 4.01, self.STEP)
        gx, gz = np.meshgrid(xs, zs)
        best = np.full(gx.shape, 1e9)
        sign, ang = np.ones(gx.shape), np.zeros(gx.shape)
        for a, b in zip(p[:-1], p[1:]):
            u = b - a
            n = u @ u
            if n < 1e-9:
                continue
            t = np.clip(((gx - a[0]) * u[0] + (gz - a[1]) * u[1]) / n, 0, 1)
            dx, dz = gx - a[0] - u[0] * t, gz - a[1] - u[1] * t
            d = np.hypot(dx, dz)
            m = d < best
            best[m] = d[m]
            sign[m] = np.sign(u[0] * dz - u[1] * dx)[m]
            ang[m] = math.atan2(u[1], u[0])
        self.d, self.sign, self.ang = best, np.where(sign == 0, 1, sign), ang

    def _at(self, a, x, z):
        u = np.clip((np.asarray(x, float) - self.x0) / self.STEP, 0, a.shape[1] - 1.001)
        v = np.clip((np.asarray(z, float) - self.z0) / self.STEP, 0, a.shape[0] - 1.001)
        i, j = u.astype(int), v.astype(int)
        f, g = u - i, v - j
        return (a[j, i] * (1 - f) + a[j, i + 1] * f) * (1 - g) + (a[j + 1, i] * (1 - f) + a[j + 1, i + 1] * f) * g

    def dist(self, x, z):
        return self._at(self.d, x, z)

    def lat(self, x, z):
        """Distância até o eixo (m), com sinal: negativa de um lado, positiva do outro."""
        return self.dist(x, z) * np.where(self._at(self.sign, x, z) < 0, -1, 1)

    def angle(self, x, z):
        return self._at(self.ang, x, z)


class Paths:
    """Vários caminhos de pé: vale a distância até o mais próximo."""

    def __init__(self, lines):
        self.lines = lines

    def dist(self, x, z):
        return np.minimum.reduce([q.dist(x, z) for q in self.lines])


class Region:
    folder = ""
    rect = (-10, -10, 70, 50)
    # morros: altura junto ao mapa e ao longe, largura do vale, semente
    rise, open, seed = (15, 27), 34, 0
    # onde a estrada sai do mapa, a oeste e a leste (z)
    exits = (21, 21)
    flat = ()
    trail_x = None
    # a estrada continua para leste, fora do mapa?
    east = True
    # meia largura da terra batida (onde some, onde é cheia)
    wide = (1.75, .55)
    # nascente (x, z) e o rego que sai dela
    spring = channel = None
    # camadas "Rock", "Camp" e "Green" do 2D contam na pintura do chão
    ground_layers = False

    def __init__(self, name):
        self.name = name
        self.layout = json.load(open(os.path.join(ROOT, "layout", name + ".json"), encoding="utf8"))
        self.W, self.H = self.layout["size"]
        self.props = self.layout["props"]

    def far_road(self, x):
        """z da estrada fora do mapa: sai reta e depois serpenteia pelo vale."""
        x = np.asarray(x, float)
        mid = np.interp(x, [0, self.W], self.exits)
        return mid + 13 * np.sin(np.maximum(np.abs(x - self.W / 2) - self.W / 2 - 10, 0) * .017) * np.sign(x - self.W / 2)

    def far_trail(self, z):
        """x da trilha que sobe a serra ao norte, para z < 0."""
        z = np.asarray(z, float)
        return self.trail_x + 11 * np.sin(-z * .043) * smooth(4, 40, -z)

    # dentro do mapa
    def road_h(self, x, z): raise NotImplementedError
    def road_c(self, x, z): raise NotImplementedError
    def road_mask(self, x, z): return np.ones_like(x)
    def road_angle(self, x, z): return np.zeros_like(x)
    def swell(self, x, z): return np.zeros_like(x)


class Village(Region):
    folder = "village"

    def __init__(self, name):
        super().__init__(name)
        houses = [p for p in self.props if p["id"].startswith("house")]
        self.flat = [(30, 21, 5.5), (12.5, 24, 3.4), (25.5, 24, 2.6), (35, 24, 2.6), (30.5, 34.2, 6.4)] + [(p["x"], p["y"] - 1.6, 4.4) for p in houses]

    def road_h(self, x, z):
        return z - 21 - .35 * np.sin(x * .11)

    def road_c(self, x, z):
        return z - (21 + .30 * np.sin(x * .21) + .16 * np.sin(x * .57 + 1))

    def road_mask(self, x, z):
        return 1 - smooth(-.5, 1.5, 4.6 - np.abs(x - 30))


class Caravan(Region):
    """Caminho das Caravanas: a estrada sobe um ombro de serra no meio do trajeto."""
    folder = "road"
    rect = (-10, -10, 74, 44)
    rise, open, seed = (20, 31), 25, 300
    exits = (17, 19)
    trail_x = 24.4
    flat = [(25.6, 16.2, 5.0)]

    def __init__(self, name):
        super().__init__(name)
        self.line = Line([(-14, 17.2), (0, 17), (9, 16.7), (18.5, 17.1), (21.2, 14.2), (25, 12.9), (34, 13.2), (42, 12.8), (44.2, 16.2), (47.5, 19), (56, 18.8), (64, 19), (78, 19.2)], self.rect)
        self.trail = Line([(25.6, 12.6), (25.7, 10), (24.3, 6), (24.1, 3), (24.4, 0), (24.4, -14)], self.rect)

    def road_h(self, x, z):
        return self.line.lat(x, z)

    road_c = road_h

    def road_angle(self, x, z):
        return self.line.angle(x, z)

    def swell(self, x, z):
        # o "trecho alto da estrada": dali se vê o vale dos dois lados
        return 2.5 * np.exp(-((x - 32) / 13.0) ** 2 - ((z - 9.5) / 9.0) ** 2) - .55 * np.exp(-((x - 54) / 12.0) ** 2 - ((z - 27) / 8.0) ** 2)


class Dothan(Region):
    """Pastos de Dotã: vale largo, acampamento ao norte, curral e a cisterna seca a leste."""
    folder = "dothan"
    rect = (-10, -10, 74, 50)
    rise, open, seed = (12, 27), 52, 700
    exits = (19, 17)
    east = False
    trail_x = 13.2
    flat = [(15.6, 5.4, 4.2), (30, 6.6, 5.2), (49.4, 14.6, 3.4), (35.5, 27, 7.4)]

    def __init__(self, name):
        super().__init__(name)
        # no mapa 2D estes sacos ocupam o mesmo ponto do marco da trilha da serra
        # (do_ridge_trail); em 3D os dois se atravessariam, então vão para baixo do toldo
        for p in self.props:
            if p["id"] == "sacks" and p["x"] < 20:
                p["x"], p["y"] = 14.7, 6.0
        self.line = Line([(-14, 19.2), (0, 19), (10, 18.8), (20.5, 19.1), (23.8, 17.2), (24.1, 13), (24, 9.4), (26.5, 8.1), (31, 8.3), (35.5, 8.0)], self.rect)
        self.trail = Paths([Line(p, self.rect) for p in (
            [(24.2, 9.5), (22, 8.2), (17, 8.0), (13.6, 8.1), (13.2, 6), (12.6, 3), (13.2, 0), (13.2, -14)],
            [(24, 14.2), (28, 15.1), (36, 14.7), (43, 15.2), (48.2, 15.6)],
            [(33, 15), (34.6, 18.5), (35.4, 22.8)])])

    def road_h(self, x, z):
        return self.line.lat(x, z)

    road_c = road_h

    def road_angle(self, x, z):
        return self.line.angle(x, z)

    def road_mask(self, x, z):
        # os sulcos de carroça somem ao chegar no acampamento
        return smooth(35, 30, x)

    def swell(self, x, z):
        return 2.1 * np.exp(-((x - 5.0) / 6.0) ** 2 - ((z - 9.5) / 5.0) ** 2) + .5 * np.exp(-((x - 52) / 10.0) ** 2 - ((z - 30) / 9.0) ** 2)


class Ridge(Region):
    """Trilha da serra: sobe do vale até a nascente, segue pela encosta e passa pelo alto da serra."""
    folder = "ridge"
    rect = (-10, -10, 66, 50)
    # os morros em volta começam baixos: do alto se veem os dois vales
    rise, open, seed = (8, 26), 46, 1100
    exits = (31, 11)
    wide = (1.30, .35)
    spring = (19, 18.55)
    ground_layers = True
    flat = [(19, 18.9, 3.4), (23, 27.6, 4.6), (41, 9.2, 2.8), (47, 25.4, 2.8)]
    # patamares na encosta: nascente, pouso, alto da serra e abrigo de pedra
    shelves = [(19, 19.4, 3.8), (23, 27.6, 4.4), (41, 9.6, 3.2), (47, 25.4, 2.8)]

    def __init__(self, name):
        super().__init__(name)
        self.line = Line([(-14, 31.2), (0, 31), (8, 31), (12.6, 30.4), (13.2, 26), (12.8, 22.4), (15.5, 21), (21, 21.1), (27, 20.8), (30, 19.6), (29.8, 14), (30.8, 11.2), (35, 10.8), (42, 11.1), (56, 11), (70, 11.2)], self.rect)
        self.trail = Paths([self.line, Line([(23.8, 21), (24.2, 23.5), (23.6, 27.2)], self.rect)])
        self.channel = Line([(19.2, 19.1), (19.5, 20.1), (18.4, 21.6), (17.2, 24.5), (17.6, 28.5), (16.2, 33)], self.rect)

    def road_h(self, x, z):
        return self.line.lat(x, z)

    road_c = road_h

    def road_angle(self, x, z):
        return self.line.angle(x, z)

    def road_mask(self, x, z):
        # trilha de pé e de casco: sem sulco de carroça
        return np.zeros_like(x)

    def swell(self, x, z):
        def raw(x, z):
            return 5.6 * np.exp(-((x - 42) / 17.0) ** 2 - ((z - 7) / 12.0) ** 2) + 2.6 * np.exp(-((x - 18) / 12.0) ** 2 - ((z - 16) / 10.0) ** 2)
        s = raw(x, z)
        for cx, cz, r in self.shelves:
            k = 1 - smooth(r * .7, r * 1.7, np.hypot(x - cx, z - cz))
            s = s * (1 - k) + raw(cx, cz) * k
        return s


REGIONS = {"canaan_village": Village, "caravan_road": Caravan, "dothan": Dothan, "hill_path": Ridge}


def chosen(argv=None):
    """Região pedida na linha de comando (padrão: a aldeia)."""
    for a in (sys.argv if argv is None else argv):
        if a in REGIONS:
            return REGIONS[a](a)
    return REGIONS["canaan_village"]("canaan_village")
