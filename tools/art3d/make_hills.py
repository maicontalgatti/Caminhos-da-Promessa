"""Colinas da Judeia em volta de uma região: relevo com erosão, estratos de calcário e
cor assada, tudo calculado aqui (sem Blender).

  python tools/art3d/make_hills.py [região]        (padrão: canaan_village)
Grava em cache/hills_<pasta>.npz as alturas (lidas por bl_region.py) e em assets/3d/<pasta>/:
  hills.png    cor do terreno distante + oclusão (alfa), 2048 px para 600 m
  hills_n.png  relevo fino (normal XZ), 1024 px
  hills_sun.png  sombra que as próprias colinas fazem em cada fase do dia (RGBA)
O jogo lê isso com uma ou duas texturas por pixel: sai mais barato do que misturar
materiais na hora e tem erosão, afloramentos e moitas que a mistura não teria.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import regions

ROOT = os.path.dirname(os.path.abspath(__file__))
R = regions.chosen()
OUT = os.path.join(os.environ.get("ART3D_OUT") or os.path.normpath(os.path.join(ROOT, "..", "..", "assets", "3d")), R.folder)
os.makedirs(OUT, exist_ok=True)
SRC = os.path.join(ROOT, "cache", "src", "texture")
W, H = R.W, R.H
CX, CZ, HALF = W / 2, H / 2, 300.0
N = 1024
CELL = 2 * HALF / N
# igual a sky_light.gd e bl_region.py
SUN = {"morning": (.90, .44, 22), "day": (-.42, .91, 48), "evening": (-.93, .36, 15), "night": (.35, .94, 58)}


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def value_noise(x, z, freq, seed):
    rng = np.random.default_rng(seed)
    g = rng.uniform(-1, 1, (256, 256)).astype(np.float32)
    u, v = x * freq + 1000.37, z * freq + 1000.91
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    f, h = u - i, v - j
    f, h = f * f * f * (f * (f * 6 - 15) + 10), h * h * h * (h * (h * 6 - 15) + 10)
    a, b, c, d = g[j & 255, i & 255], g[j & 255, (i + 1) & 255], g[(j + 1) & 255, i & 255], g[(j + 1) & 255, (i + 1) & 255]
    return (a * (1 - f) + b * f) * (1 - h) + (c * (1 - f) + d * f) * h


def fbm(x, z, freq, seed, octs=5, ridged=False):
    seed += R.seed
    r, a, t = 0, 1.0, 0
    for o in range(octs):
        n = value_noise(x, z, freq * 2.03 ** o, seed + o * 7)
        r = r + ((1 - np.abs(n)) * 2 - 1 if ridged else n) * a
        t += a
        a *= .5
    return r / t


def blur(a, r):
    if r < 1:
        return a
    k = np.exp(-np.linspace(-2, 2, 2 * r + 1) ** 2)
    k /= k.sum()
    f = np.fft.rfft
    n = a.shape[0] + 2 * r
    p = np.pad(a, r, mode="edge")
    kk = np.zeros(n)
    kk[:2 * r + 1] = k
    kk = np.roll(kk, -r)
    p = np.fft.irfft(f(p, axis=0) * f(kk)[:, None], n, axis=0)
    p = np.fft.irfft(f(p, axis=1) * f(kk)[None], n, axis=1)
    return p[r:-r, r:-r].astype(np.float32)


def erode(h, hard, drops=120000, steps=56, batch=40000, seed=3):
    """Gotas de chuva que cavam ravinas e depositam embaixo; todas andam juntas, por lote."""
    rng = np.random.default_rng(seed)
    n = h.shape[0]
    flow = np.zeros(n * n, np.float32)
    h = h.astype(np.float64)
    for b in range(drops // batch):
        p = rng.uniform(2, n - 3, (batch, 2))
        d = np.zeros((batch, 2))
        speed, water, sed = np.ones(batch), np.ones(batch), np.zeros(batch)
        delta = np.zeros(n * n)
        alive = np.ones(batch, bool)
        for s in range(steps):
            i = np.clip(p.astype(int), 0, n - 2)
            f = p - i
            k = i[:, 1] * n + i[:, 0]
            H4 = h.ravel()
            a, q, c, e = H4[k], H4[k + 1], H4[k + n], H4[k + n + 1]
            gx = (q - a) * (1 - f[:, 1]) + (e - c) * f[:, 1]
            gz = (c - a) * (1 - f[:, 0]) + (e - q) * f[:, 0]
            y = (a * (1 - f[:, 0]) + q * f[:, 0]) * (1 - f[:, 1]) + (c * (1 - f[:, 0]) + e * f[:, 0]) * f[:, 1]
            d = d * .08 - np.stack([gx, gz], 1) * .92
            ln = np.hypot(d[:, 0], d[:, 1])
            alive &= ln > 1e-5
            d /= np.maximum(ln, 1e-6)[:, None]
            p2 = p + d
            alive &= (p2 > 1).all(1) & (p2 < n - 3).all(1)
            p2 = np.where(alive[:, None], p2, p)
            i2 = p2.astype(int)
            f2 = p2 - i2
            k2 = i2[:, 1] * n + i2[:, 0]
            y2 = (H4[k2] * (1 - f2[:, 0]) + H4[k2 + 1] * f2[:, 0]) * (1 - f2[:, 1]) + (H4[k2 + n] * (1 - f2[:, 0]) + H4[k2 + n + 1] * f2[:, 0]) * f2[:, 1]
            dh = y2 - y
            cap = np.maximum(-dh / CELL, .012) * speed * water * 1.5
            dig = np.where(dh > 0, -np.minimum(dh, sed), np.where(sed > cap, -(sed - cap) * .25, np.minimum((cap - sed) * .30, -dh * .9)))
            dig = dig * alive * np.where(dig > 0, .75 * (1 - hard.ravel()[k] * .85), 1)
            sed += dig
            for kk, w in ((k, (1 - f[:, 0]) * (1 - f[:, 1])), (k + 1, f[:, 0] * (1 - f[:, 1])), (k + n, (1 - f[:, 0]) * f[:, 1]), (k + n + 1, f[:, 0] * f[:, 1])):
                delta -= np.bincount(kk, dig * w, n * n)
            flow += np.bincount(k, water * alive, n * n).astype(np.float32)
            speed = np.sqrt(np.maximum(speed * speed - dh * 3.5, .02))
            water *= .982
            p = p2
        delta = blur(delta.reshape(n, n), 1)
        h += np.clip(delta, -.35, .30)
    return h.astype(np.float32), flow.reshape(n, n)


def horizon(h, sun, soft=.045):
    """1 = o sol chega, 0 = outra colina tapa. Marcha pelo mapa de alturas na direção do sol."""
    x, z, el = sun
    m = math.hypot(x, z)
    dx, dz, tan = x / m, z / m, math.tan(math.radians(el))
    n = h.shape[0]
    jj, ii = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
    worst = np.full_like(h, -9.0)
    dist = 1.5
    while dist * CELL < 260:
        i = np.clip((ii + dx * dist).astype(int), 0, n - 1)
        j = np.clip((jj + dz * dist).astype(int), 0, n - 1)
        worst = np.maximum(worst, (h[j, i] - h) / (dist * CELL))
        dist *= 1.09
    return 1 - smooth(tan - soft, tan + soft, worst)


def tile(asset, meters, x, z, rot=0.0):
    im = np.asarray(Image.open(os.path.join(SRC, asset, asset + "_Diffuse.jpg")).convert("RGB").resize((512, 512), Image.LANCZOS), np.float32) / 255
    c, s = math.cos(rot), math.sin(rot)
    u, v = (x * c + z * s) / meters * 512, (-x * s + z * c) / meters * 512
    a = im[v.astype(int) & 511, u.astype(int) & 511]
    return a / a.reshape(-1, 3).mean(0)


def main():
    ax = CX - HALF + (np.arange(N) + .5) * CELL
    az = CZ - HALF + (np.arange(N) + .5) * CELL
    x, z = np.meshgrid(ax, az)
    x, z = x.astype(np.float32), z.astype(np.float32)
    d = np.hypot(np.maximum(np.maximum(-x, x - W), 0), np.maximum(np.maximum(-z, z - H), 0))
    wx, wz = x + fbm(x, z, .011, 60, 3) * 26, z + fbm(x, z, .011, 70, 3) * 26
    # espinhaços e ombros: morros arredondados, cortados por vales secos
    side = np.where(z < CZ, 1.0, .64)
    side = blur(side.astype(np.float32), 24)
    ridge = fbm(wx, wz, .0062, 11, 3, True)
    lump = fbm(wx, wz, .011, 21, 4)
    base = R.rise[0] * smooth(3, 120, d) + R.rise[1] * smooth(80, 270, d)
    # o vale segue a estrada, que sai reta do mapa e depois serpenteia
    road = R.far_road(x).astype(np.float32)
    valley = smooth(0, 1, (np.abs(z - road) - 3 - d * .05) / (R.open + d * .42))
    h = base * side * (1 + .40 * ridge + .30 * lump) * (.07 + .93 * valley)
    h += fbm(x, z, .05, 33, 4) * 1.3 * smooth(4, 40, d)
    h = np.maximum(h, 0)
    # estratos: bancos duros de calcário a cada poucos metros, com espessura irregular
    warp = h + fbm(x, z, .013, 45, 3) * 2.4
    period = 3.3 + .8 * fbm(x, z, .006, 46, 2)
    ph = warp / period
    f = ph - np.floor(ph)
    hard = smooth(.60, .70, f) * (1 - smooth(.93, 1.0, f))
    step = (np.floor(ph) + smooth(.56, .96, f)) * period - (warp - h)
    k = smooth(10, 30, d) * (.55 + .30 * fbm(x, z, .02, 47, 3)) * smooth(2.0, 6.0, h)
    h = h * (1 - k) + step * k
    h, flow = erode(h, hard * k)
    # perto do mapa o terreno é o do jogo; a erosão entra aos poucos
    fade = smooth(1.5, 14, d)
    h = h * fade
    if R.generic:
        h = h * R.land(x, z)
    gz, gx = np.gradient(h, CELL)
    slope = np.hypot(gx, gz)
    flow_s = np.log1p(blur(flow, 1))
    gully = smooth(np.percentile(flow_s, 72), np.percentile(flow_s, 99), flow_s)
    curv = h - blur(h, 6)
    np.savez(os.path.join(ROOT, "cache", "hills_%s.npz" % R.folder), h=h, x0=CX - HALF, z0=CZ - HALF, cell=CELL, gully=gully.astype(np.float32), slope=slope.astype(np.float32), hard=(hard * k).astype(np.float32))

    # ------------------------------------------------ cor, em 2048
    M = N * 2
    up = lambda a: np.asarray(Image.fromarray(a.astype(np.float32)).resize((M, M), Image.BICUBIC))
    bx = CX - HALF + (np.arange(M) + .5) * CELL / 2
    bz = CZ - HALF + (np.arange(M) + .5) * CELL / 2
    X, Z = np.meshgrid(bx.astype(np.float32), bz.astype(np.float32))
    hh, sl, gu, cu, dd = up(h), up(slope), up(gully), up(curv), up(d)
    n1, n2, n3 = fbm(X, Z, .021, 81, 5), fbm(X, Z, .09, 82, 5), fbm(X, Z, .33, 83, 4)
    north = np.clip(up(-gz) * -1.2, -1, 1)  # encosta voltada ao norte: mais fresca e verde
    moist = np.clip(.53 + .34 * n1 + .45 * gu + .22 * north - .25 * smooth(.25, .7, sl) + .12 * n2 + (R.moist if R.generic else 0), 0, 1)
    soil = np.array([126, 104, 80], np.float32) / 255
    pale = np.array([146, 127, 101], np.float32) / 255
    dry = np.array([131, 117, 78], np.float32) / 255
    green = np.array([86, 92, 52], np.float32) / 255
    rock = np.array([152, 144, 129], np.float32) / 255
    lichen = np.array([104, 101, 92], np.float32) / 255
    t = lambda a: np.clip(a, 0, 1)[..., None]
    col = soil + (pale - soil) * t(.5 + n2 * .8 + smooth(.1, .5, -n1) * .3)
    col = col + (dry - col) * t(smooth(.18, .55, moist + n3 * .22) * .88)
    col = col + (green - col) * t(smooth(.46, .82, moist + n3 * .25) * .85)
    if R.generic:
        # areia do deserto (e das praias), com a rocha avermelhada das serras secas
        sd = np.clip(R.sand(X, Z) + n2 * .25 * (R.sand(X, Z) * (1 - R.sand(X, Z)) * 4), 0, 1)
        dune = np.array([186, 154, 112], np.float32) / 255 + (np.array([160, 128, 92], np.float32) - [186, 154, 112]) / 255 * t(.5 + n1 * .9 + n3 * .3)
        col = col + (dune - col) * t(sd * (1 - .35 * smooth(.5, .8, moist)))
        rock = rock + (np.array([168, 134, 102], np.float32) / 255 - rock) * np.mean(sd > .5)
        lichen = lichen + (np.array([126, 98, 76], np.float32) / 255 - lichen) * np.mean(sd > .5)
        if R.folder in ("egypt", "granaries"):
            # talhões de lavoura na terra preta
            plot = np.sin(X * .11 + np.floor(Z / 17) * 2.3) * np.sin(np.floor(Z / 17) * 1.9 + np.floor(X / 28) * 2.7)
            crop = np.array([88, 104, 50], np.float32) / 255 + (np.array([134, 118, 66], np.float32) - [88, 104, 50]) / 255 * t(.5 + plot * .9)
            col = col + (crop - col) * t((1 - sd) * .75 * smooth(1.0, .82, np.abs(((Z / 17) % 1) * 2 - 1)))
    # pedregal fotografado (dois tamanhos, giros diferentes): grão natural sem repetição visível
    tx = tile("aerial_rocks_01", 21, X, Z, .5) * .55 + tile("grass_path_2", 13, X, Z, 1.9) * .45
    col = col * (1 + (tx - 1) * .75)
    # afloramentos: bancos claros com a fresta escura logo abaixo
    band = np.clip(up(hard * k) * 1.25 + n3 * .30 - .10, 0, 1) * smooth(.24, .46, sl + n2 * .20)
    crag = smooth(.52, .90, sl + n2 * .28 + n3 * .22)
    out = np.clip(smooth(.38, .62, band) + crag, 0, 1)
    kt = tile("rock_pitted_mossy", 9, X, Z, .2)
    rk = (rock + (lichen - rock) * t(.35 + n3 * .9)) * (1 + (kt - 1) * .9)
    col = col + (rk - col) * out[..., None] * .92
    under = np.roll(out, 2, 0) * (1 - out)
    col *= 1 - .30 * under[..., None]
    # leito seco das ravinas: areia lavada e seixo
    wash = smooth(.72, .96, gu) * (1 - smooth(.35, .6, sl))
    col = col + (np.array([148, 133, 110], np.float32) / 255 - col) * wash[..., None] * .55
    # trilhas de rebanho, quase de nível
    tr = np.abs(((hh + n1 * 1.2) / 2.35) % 1 - .5)
    trail = (1 - smooth(.012, .045, tr * np.maximum(sl, .15) * 1.6)) * smooth(.16, .3, sl) * (1 - smooth(.5, .7, sl)) * smooth(.0, .35, n1 + .1) * (1 - out)
    col = col + (np.array([143, 124, 96], np.float32) / 255 - col) * trail[..., None] * .35
    # a estrada continua pelo vale, com beira de cascalho e sulcos
    rd = np.abs(Z - up(road) + n2 * .5)
    on = smooth(1.75, .9, rd + n3 * .7) * smooth(2, 8, (np.abs(X - CX) if R.east else CX - X) - (CX + 4))
    if R.generic:
        on = on * (((X < CX) & ("w" in R.leaves)) | ((X > CX) & ("e" in R.leaves)))
    col = col + (np.array([139, 119, 95], np.float32) / 255 * (1 + (tx - 1) * .5) - col) * on[..., None] * .85
    col *= 1 - .16 * (np.exp(-((rd - .65) / .22) ** 2) * on)[..., None]
    if R.trail_x is not None:
        # a trilha a pé que sobe a serra ao norte
        td = np.abs(X - R.far_trail(Z) + n2 * .4)
        up_ = smooth(.95, .35, td + n3 * .4) * smooth(-3, -9, Z) * smooth(-150, -90, Z)
        col = col + (np.array([150, 131, 104], np.float32) / 255 - col) * up_[..., None] * .8
        on = np.maximum(on, up_)
    # moitas (garrigue): cada uma com sombra própria, juntas onde há umidade e ao pé dos bancos
    rng = np.random.default_rng(12)
    shade, bush = Image.new("L", (M, M), 0), Image.new("L", (M, M), 0)
    ds, db = ImageDraw.Draw(shade), ImageDraw.Draw(bush)
    px = rng.integers(3, M - 3, (230000, 2))
    keep = rng.uniform(0, 1, len(px)) < np.clip((moist + under * .5 - .34) * 1.25, 0, .85)[px[:, 1], px[:, 0]] * smooth(9, 26, dd)[px[:, 1], px[:, 0]] * (1 - out * .8)[px[:, 1], px[:, 0]] * (1 - on)[px[:, 1], px[:, 0]] * (R.scrub if R.generic else 1)
    for (i, j), r, tone in zip(px[keep], rng.gamma(3.0, .62, keep.sum()), rng.integers(120, 255, keep.sum())):
        r = min(float(r), 5.5) + .7
        ds.ellipse([i - r + .6, j - r * .7 + 1.1, i + r + 1.2, j + r + 1.6], fill=200)
        db.ellipse([i - r, j - r, i + r, j + r * .8], fill=int(tone))
    shade = np.asarray(shade.filter(ImageFilter.GaussianBlur(1.0)), np.float32) / 255
    bsh = np.asarray(bush.filter(ImageFilter.GaussianBlur(.55)), np.float32) / 255
    col *= 1 - .42 * shade[..., None]
    leafy = (np.array([66, 74, 44], np.float32) + (np.array([98, 98, 62], np.float32) - [66, 74, 44]) * t(n2 * .9 + .4)) / 255
    col = col + (leafy * (1 + n3[..., None] * .35) - col) * t(bsh * 1.25) * .93
    ao = np.clip(1 + (cu - .1) * .30, .35, 1.0) * (1 - .22 * under) * np.clip(1.06 - gu * .28, 0, 1) * (1 - shade * .15)
    col = np.clip(col * .97, 0, 1)
    img = np.dstack([col, np.clip(ao, 0, 1)])
    Image.fromarray((img * 255 + .5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "hills.png"))
    fine = h + fbm(x, z, .4, 90, 3) * .16 * smooth(4, 20, d)
    gz, gx = np.gradient(fine, CELL)
    inv = 1 / np.sqrt(gx * gx + gz * gz + 1)
    nrm = np.dstack([-gx * inv * .5 + .5, -gz * inv * .5 + .5, np.ones_like(gx)])
    Image.fromarray((np.clip(nrm, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, "hills_n.png"))
    masks = np.dstack([horizon(h, SUN[p]) for p in ("morning", "day", "evening", "night")])
    Image.fromarray((np.clip(masks, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "hills_sun.png"), optimize=True)
    print("altura até %.0f m, inclinação média %.2f, moitas %d, cor média %s" % (h.max(), slope[d > 10].mean(), keep.sum(), np.round(col[dd > 10].mean(0) * 255)))
    # prévia: relevo iluminado com a cor
    el = np.radians(40)
    s = np.clip((-gx * -.5 - gz * .6 * -1 + 1) * inv * .75, 0, 1.4)
    pv = col[::2, ::2] * (s[..., None] * masks[..., 2:3] * .8 + .35)
    Image.fromarray((np.clip(pv, 0, 1) * 255).astype(np.uint8)).save(os.path.join(ROOT, "cache", "hills_%s.jpg" % R.folder), quality=88)


main()
