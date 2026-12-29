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
    # montada só pelas camadas do 2D (classe Open)
    generic = False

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


class Nowhere:
    """Trilha que não existe: tudo está longe dela."""

    def dist(self, x, z):
        return np.full(np.shape(x), 99.0) if np.ndim(x) else 99.0


def noise(x, seed=0):
    """Ondulação suave em uma dimensão, para margens e bordas."""
    return .5 * np.sin(x * .37 + seed) + .3 * np.sin(x * .83 + seed * 2.1) + .2 * np.sin(x * 1.71 + seed * .7)


class Open(Region):
    """Região montada pelas camadas pintadas no 2D: caminhos, água, lavoura, rocha, pátio."""
    generic = True
    ground_layers = True
    trail = Nowhere()
    wide = None
    # a estrada pintada nas colinas: "w", "e", os dois ou nenhum lado
    leaves = "we"
    # 0 = campo da Judeia, 1 = areia do deserto
    arid = 0.0
    # mais (ou menos) verde nas colinas
    moist = 0.0
    trees, shrubs, scrub, loose_rocks = 640, 900, 1.0, 46
    # altura da água (m), profundidade, até onde ela aprofunda e largura da praia
    level, deep, run, beach = None, 1.6, 7.0, 5.0
    # elevações: (x, z, altura, raio x, raio z)
    mounds = ()
    # malha do chão de meio em meio metro onde a água é estreita
    fine = False
    # palmeiras ao longe: (x0, z0, x1, z1, quantas)
    palms = ()

    def __init__(self, name):
        super().__init__(name)
        # blocos do terreno: largura múltipla de 4 m e fundo múltiplo de 6 m
        w, h = math.ceil((self.W + 20) / 4) * 4, math.ceil((self.H + 16) / 6) * 6
        x, z = -((w - self.W) // 2), -((h - self.H + 4) // 2)
        self.rect = (x, z, x + w, z + h)

    def road_h(self, x, z): return np.full(np.shape(x), 99.0)
    def road_c(self, x, z): return np.full(np.shape(x), 99.0)
    def road_mask(self, x, z): return np.zeros(np.shape(x))

    def swell(self, x, z):
        h = np.zeros(np.shape(x))
        for cx, cz, y, rx, rz in self.mounds:
            h = h + y * np.exp(-((x - cx) / rx) ** 2 - ((z - cz) / rz) ** 2)
        return h

    def shore(self, x, z):
        """Distância até a margem (m): positiva dentro da água, negativa em terra."""
        return np.full(np.shape(x), -99.0)

    def land(self, x, z):
        """Quanto as colinas de fora valem: 0 onde a água continua."""
        return 1.0 if self.level is None else smooth(2, 40, -self.shore(x, z))

    def deck(self, x, z):
        """Piso por cima do terreno (cais): altura, ou bem baixo onde não há."""
        return np.full(np.shape(x), -99.0)

    def sand(self, x, z):
        return np.full(np.shape(x), float(self.arid))

    def ids(self, *names):
        return [p for p in self.props if p["id"] in names]


class Hills(Open):
    """Colinas de Belém: aldeia no alto ao norte, aprisco, ribeiro e afloramentos."""
    folder = "hills"
    rise, open, seed = (11, 25), 40, 1500
    exits = (22, 22)
    level, deep, run, beach = -.42, .34, .9, 3.2
    fine = True
    mounds = ((12, -3, 2.6, 26, 8), (48, -2, 3.4, 16, 9), (56, 29, 1.6, 6, 5), (9, 39, 1.4, 7, 5), (32, 41, 1.2, 6, 4), (39.5, 17, .5, 8, 6))
    flat = [(29.5, 31, 7.5), (15, 14, 5.0)]
    crossing = 21.6

    def __init__(self, name):
        super().__init__(name)
        rows = [(z, [x for x, c in enumerate(r) if c != "."]) for z, r in enumerate(self.layout["layers"]["Water"])]
        self.zc = np.array([z + .5 for z, r in rows if r])
        self.xc = np.array([np.mean(r) + .5 for z, r in rows if r])

    def shore(self, x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        mid = np.interp(z, self.zc, self.xc) + .22 * np.sin(z * .55)
        d = 1.0 + .22 * np.sin(z * 1.3 + 1) - np.abs(x - mid)
        d = np.minimum(d, np.abs(z - self.crossing) - 1.5)
        # fora do mapa o ribeiro afina e some entre as pedras
        return np.minimum(d, .9 - np.maximum(np.maximum(1 - z, z - self.H + 1), 0) * .16)

    def land(self, x, z):
        return 1.0


class Fields(Open):
    """Campos de Belém na colheita: aldeia murada ao norte, cevada, restolho e a eira."""
    folder = "fields"
    rise, open, seed = (12, 24), 46, 1900
    exits = (19, 21)
    leaves = "w"
    trees, shrubs = 560, 760
    mounds = ((32, -4, 3.0, 60, 8), (58, 12, .7, 7, 6))
    flat = [(56.5, 12.4, 5.0)]


class Night(Open):
    """Campos dos pastores: Belém sobre a rocha ao norte e o aprisco no vale."""
    folder = "night"
    rise, open, seed = (13, 27), 38, 2300
    exits = (26, 24)
    leaves = "w"
    mounds = ((32, -2, 5.2, 70, 11), (58, 41, 1.8, 7, 5), (8, 45, 1.3, 5, 4), (46, 30, .8, 5, 4))
    flat = [(32, 38, 6.5), (13, 34, 4.0)]


class Shore(Open):
    """Margem do lago da Galileia: aldeia de basalto, barcos, redes e a água até as colinas do outro lado."""
    folder = "shore"
    rise, open, seed = (13, 24), 34, 2700
    exits = (12, 12)
    level, deep, run, beach = -.40, 2.4, 11.0, 7.0
    moist = .16
    flat = [(29, 8, 10), (10, 8, 8), (47, 8, 8)]
    trees, shrubs = 420, 640

    def shore(self, x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        far = np.maximum(np.abs(x - 32) - 40, 0)
        line = 25.1 + .32 * noise(x, 1) - .0045 * far ** 1.7
        return z - line

    def deck(self, x, z):
        # cais: sobe da praia e segue plano sobre a água
        x, z = np.asarray(x, float), np.asarray(z, float)
        on = (x > 29.9) & (x < 34.1) & (z > 22.6) & (z < 30.1)
        return np.where(on, self.level + .52 + .0 * z - .30 * smooth(24.4, 22.6, z), -99.0)

    def sand(self, x, z):
        d = self.shore(x, z)
        return .85 * smooth(-9.5, -5.5, d)


class SeaCamp(Open):
    """Acampamento à beira do mar: areia dos dois lados e a água no meio."""
    folder = "sea"
    rise, open, seed = (16, 34), 26, 3100
    exits = (54, 54)
    leaves = ""
    arid, moist, scrub = 1.0, -.32, .25
    level, deep, run, beach = -.45, 2.6, 9.0, 7.0
    trees, shrubs = 0, 170
    mounds = ((32, 69, 3.4, 50, 6), (32, -1, 3.2, 60, 6))
    flat = [(10, 68, 4)]

    def __init__(self, name):
        super().__init__(name)
        self.mounds += tuple((p["x"], p["y"] - .9, .85, 2.6, 1.4) for p in self.ids("dune"))

    def shore(self, x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        far = np.maximum(np.abs(x - 32) - 44, 0)
        n = 18.1 + .30 * noise(x, 2) - .10 * far
        s = 42.0 + .30 * noise(x, 5) + .16 * far
        return np.minimum(z - n, s - z)


class Desert(Open):
    """Deserto de Sim: areia, rocha nua e o acampamento no vale."""
    folder = "desert"
    rise, open, seed = (15, 32), 40, 3500
    exits = (27, 25)
    leaves = "we"
    arid, moist, scrub = 1.0, -.34, .22
    trees, shrubs = 0, 210
    mounds = ((28, -1, 3.0, 50, 6), (6, 42, 2.0, 8, 4), (49, 42, 2.0, 10, 4), (52, 14, 1.3, 5, 5), (5, 20, 1.2, 5, 4))

    def __init__(self, name):
        super().__init__(name)
        self.mounds += tuple((p["x"], p["y"] - .9, .85, 2.6, 1.4) for p in self.ids("dune"))


class Nile(Open):
    """Vale do Nilo: planície cultivada junto ao canal e o deserto ao longe."""
    rise, open, seed = (.6, 26), 70, 3900
    exits = (31, 31)
    leaves = "w"
    moist, scrub = .34, .5
    level, deep, run, beach = -.50, 1.5, 5.0, 2.6
    trees, shrubs, loose_rocks = 46, 260, 8
    bank = 37.0
    flat = [(23, 16, 26), (50, 22, 14)]

    def shore(self, x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        n = self.bank + .22 * noise(x, 3)
        s = self.bank + 19 + 1.2 * np.sin(x * .05) + .3 * noise(x, 8)
        return np.minimum(z - n, s - z)

    def land(self, x, z):
        return smooth(60, 150, np.abs(z - self.bank - 9))

    def sand(self, x, z):
        # longe do canal acaba a terra preta e começa a areia
        return smooth(46, 78, np.abs(z - self.bank - 9) + 5 * np.sin(np.asarray(x) * .03))


class EgyptHouse(Nile):
    folder = "egypt"
    palms = ((-60, -30, 120, -3, 16), (-70, 58, 130, 84, 30), (-60, 4, -4, 34, 7), (68, 4, 120, 34, 7))


class Granaries(Nile):
    folder = "granaries"
    seed = 4300
    palms = ((-60, -34, 120, -3, 18), (-70, 58, 130, 84, 28), (-60, 4, -4, 34, 6), (64, 4, 120, 34, 7))


REGIONS = {"canaan_village": Village, "caravan_road": Caravan, "dothan": Dothan, "hill_path": Ridge,
           "bethlehem_hills": Hills, "bethlehem_fields": Fields, "bethlehem_night": Night, "galilee_shore": Shore,
           "sea_camp": SeaCamp, "sin_desert": Desert, "egypt_house": EgyptHouse, "egypt_granaries": Granaries}


def chosen(argv=None):
    """Região pedida na linha de comando (padrão: a aldeia)."""
    for a in (sys.argv if argv is None else argv):
        if a in REGIONS:
            return REGIONS[a](a)
    return REGIONS["canaan_village"]("canaan_village")
