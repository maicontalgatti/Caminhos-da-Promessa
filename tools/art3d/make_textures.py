"""Gera as texturas otimizadas da versão 3D em assets/3d/textures.

  python tools/art3d/make_textures.py [array] [wear] [sky] [foliage] [impostors]

- surface_*: arrays 4x7 (28 materiais) de albedo e de normal XY + rugosidade.
  Um só array para todo o cenário = uma textura vinculada e poucas draw calls.
- sky_*: só a metade superior do panorama (a inferior nunca aparece).
- foliage/impostors: atlas de folhas, capins, flores e árvores distantes, das fotos de bl_plants.py.
- wear: trincas, água escorrida, manchas e pó, comuns a tudo.
"""
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, "cache", "src")
OUT = os.path.normpath(os.path.join(ROOT, "..", "..", "assets", "3d", "textures"))
N = 1024
COLS, ROWS = 4, 7

# ordem = índice da camada no array (ver SurfaceLayers em surface.gdshaderinc)
LAYERS = ["plaster", "fieldstone", "ashlar", "planks", "wood", "paving", "dirt", "grass", "drygrass",
          "gravel", "linen", "goathair", "straw", "terracotta", "wicker", "bark", "limestone", "wool", "skin", "hair",
          "trail", "karst", "sand", "thin", "olive_trunk", "olive_trunk2", "oak_trunk", "crust"]


def load(asset, m, size=N):
    im = Image.open(os.path.join(SRC, "texture", asset, f"{asset}_{m}.jpg"))
    return np.asarray(im.convert("RGB").resize((size, size), Image.LANCZOS), np.float32) / 255.0


def lum(a):
    return a @ np.array([0.299, 0.587, 0.114], np.float32)


def grade(a, mean=None, sat=1.0, contrast=1.0):
    """Ajusta saturação/contraste e leva a média para a cor pedida (material tingível e coerente)."""
    g = lum(a)[..., None]
    a = g + (a - g) * sat
    m = a.reshape(-1, 3).mean(0)
    a = m + (a - m) * contrast
    if mean is not None:
        a = a * (np.array(mean, np.float32) / np.maximum(a.reshape(-1, 3).mean(0), 1e-3))
    return np.clip(a, 0, 1)


def noise(seed, lo, hi, size=N, aniso=(1.0, 1.0), power=1.0):
    """Ruído periódico (tileável) por filtro de banda no espectro."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((size, size)))
    ky, kx = np.meshgrid(np.fft.fftfreq(size) * size * aniso[1], np.fft.fftfreq(size) * size * aniso[0], indexing="ij")
    k = np.hypot(kx, ky)
    k[0, 0] = 1
    band = np.exp(-(k / hi) ** 2) * (1 - np.exp(-(k / lo) ** 2)) / k ** power
    r = np.real(np.fft.ifft2(f * band)).astype(np.float32)
    return (r - r.mean()) / (r.std() + 1e-9)


def height_to_nrm(h, strength, rough):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    inv = 1 / np.sqrt(dx * dx + dy * dy + 1)
    r = rough if isinstance(rough, np.ndarray) else np.full_like(h, rough)
    return np.stack([(-dx * inv) * .5 + .5, (dy * inv) * .5 + .5, np.clip(r, 0, 1)], -1)


def packed(asset, rough_gain=1.0, rough_min=0.0, normal_gain=1.0):
    n = load(asset, "nor_gl")
    r = np.clip(load(asset, "Rough")[..., 0] * rough_gain, rough_min, 1)
    xy = np.clip((n[..., :2] - .5) * normal_gain + .5, 0, 1)
    return np.dstack([xy, r])


def crossfade(a, axis, w=0.18):
    """Torna tileável um recorte, dissolvendo a borda no lado oposto."""
    n = a.shape[axis]
    k = int(n * w)
    a = np.moveaxis(a, axis, 0)
    t = np.linspace(0, 1, k, dtype=np.float32).reshape(-1, *([1] * (a.ndim - 1)))
    t = t * t * (3 - 2 * t)
    body = a[k:].copy()
    body[-k:] = body[-k:] * (1 - t) + a[:k] * t
    return np.moveaxis(body, 0, axis)


def resize(a):
    chans = [np.asarray(Image.fromarray(a[..., c]).resize((N, N), Image.LANCZOS)) for c in range(a.shape[2])]
    return np.clip(np.dstack(chans), 0, 1)


def cropped(asset, box):
    out = []
    x0, y0, x1, y1 = [int(v * N) for v in box]
    for a in (load(asset, "Diffuse"), packed(asset)):
        out.append(resize(crossfade(crossfade(a[y0:y1, x0:x1], 0), 1).astype(np.float32)))
    return out


def build_layers():
    L = {}
    L["plaster"] = (grade(load("clay_plaster", "Diffuse"), (.655, .575, .47), .62, 1.35), packed("clay_plaster", 1, .78, 1.25))
    L["fieldstone"] = (grade(load("stone_wall", "Diffuse"), (.56, .52, .45), .65), packed("stone_wall", 1, .7))
    L["ashlar"] = (grade(load("rustic_stone_wall_02", "Diffuse"), (.555, .515, .45), .6), packed("rustic_stone_wall_02", 1, .7))
    L["planks"] = (grade(load("weathered_brown_planks", "Diffuse"), (.385, .315, .25), .72), packed("weathered_brown_planks", 1, .6))
    L["wood"] = (grade(load("rough_wood", "Diffuse"), (.41, .36, .305), .8), packed("rough_wood", 1, .7))
    L["paving"] = (grade(load("stone_pathway", "Diffuse"), (.535, .495, .43), .55), packed("stone_pathway", 1, .62))
    L["dirt"] = (grade(load("dirt_floor", "Diffuse"), (.505, .425, .335), .60), packed("dirt_floor", 1, .82))
    # O gramado de origem tem folhas rosadas de outono: puxa o matiz para oliva seco.
    g = load("leafy_grass", "Diffuse")
    l = lum(g)[..., None]
    olive = l * np.array([1.02, 1.03, .58], np.float32) * 1.05
    L["grass"] = (grade(g * .35 + olive * .65, (.355, .355, .215), .85, 1.1), packed("leafy_grass", 1, .85))
    d = load("withered_grass", "Diffuse")
    L["drygrass"] = (grade(d * np.array([1.0, .98, .72], np.float32), (.505, .455, .32), .85, 1.1), packed("withered_grass", 1, .88))
    L["gravel"] = (grade(load("dry_ground_rocks", "Diffuse"), (.50, .435, .35), .6), packed("dry_ground_rocks", 1, .82))
    lin = lum(load("rough_linen", "Diffuse"))[..., None].repeat(3, 2)
    L["linen"] = (np.clip(grade(lin, (.80, .80, .80), 1, 1.6) * (1 + noise(5, 2, 9)[..., None] * .02), 0, 1), packed("rough_linen", 1, .85))
    L["goathair"] = (grade(load("hessian_380", "Diffuse"), (.78, .74, .68), .3, 1.6), packed("hessian_380", 1, .9, 1.2))
    a, n = cropped("reed_roof_03", (0, .30, 1, 1))
    L["straw"] = (grade(a, (.565, .49, .355), .7, 1.2), n)
    a, n = cropped("tree_bark_03", (.24, 0, .76, 1))
    L["bark"] = (grade(a, (.42, .38, .32), .55, 1.15), n)

    # Terracota: anéis do torno, poros e manchas de queima.
    ring = noise(21, 20, 90, aniso=(24, 1)) * .6 + noise(22, 4, 14, aniso=(10, 1)) * .5
    fine = noise(23, 90, 300)
    h = ring * .5 + fine * .35
    tone = 1 + noise(24, 1.5, 6)[..., None] * np.array([.06, .08, .10], np.float32) + h[..., None] * .035
    L["terracotta"] = (np.clip(np.array([.575, .415, .315], np.float32) * tone, 0, 1), height_to_nrm(h, .22, .80 + noise(25, 3, 20) * .04))

    # Vime: tiras horizontais passando por cima e por baixo de varas verticais.
    v, u = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")
    cols, rows = 16, 32
    cu, cv = u * cols, v * rows
    flip = (np.floor(cu) + np.floor(cv)) % 2
    prof = np.sqrt(np.clip(1 - (2 * (cv % 1) - 1) ** 2, 0, 1)).astype(np.float32)
    bend = np.where(flip > 0, np.sin(np.pi * (cu % 1)), .28 - .2 * np.sin(np.pi * (cu % 1))).astype(np.float32)
    h = prof * (.35 + .65 * bend)
    streak = noise(31, 8, 200, aniso=(.12, 1))
    base = np.array([.62, .47, .29], np.float32) * (.30 + .85 * h + streak * .06)[..., None]
    L["wicker"] = (np.clip(base, 0, 1), height_to_nrm(h, 5.0, .78))

    # calcário do lugar: blocos claros, trincados, com líquen
    L["limestone"] = (grade(load("rock_pitted_mossy", "Diffuse"), (.585, .555, .495), .55, 1.15), packed("rock_pitted_mossy", 1, .8, 1.2))
    # chão: cascalho dos caminhos, calcário aflorado, areia e terra com capim ralo
    L["trail"] = (grade(load("rocky_trail", "Diffuse"), (.50, .445, .37), .6, 1.05), packed("rocky_trail", 1, .82))
    L["karst"] = (grade(load("rocks_ground_06", "Diffuse"), (.55, .515, .45), .55), packed("rocks_ground_06", 1, .82))
    L["sand"] = (grade(load("sandy_gravel_02", "Diffuse"), (.56, .49, .395), .55, 1.1), packed("sandy_gravel_02", 1, .85))
    L["thin"] = (grade(load("grass_path_2", "Diffuse"), (.445, .405, .30), .85, 1.1), packed("grass_path_2", 1, .85))
    for name, asset, mean in (("olive_trunk", "island_tree_01", (.40, .375, .335)), ("olive_trunk2", "island_tree_02", (.40, .375, .335)), ("oak_trunk", "tree_small_02", (.36, .32, .275))):
        pic = lambda m: np.asarray(Image.open(os.path.join(SRC, "model", asset, "textures", f"{asset}_{m}_1k.jpg")).convert("RGB"), np.float32) / 255
        L[name] = (grade(pic("diff"), mean, .6), np.dstack([pic("nor_gl")[..., :2], np.clip(pic("arm")[..., 1], .7, 1)]))
    L["crust"] = (grade(load("worn_cracked_plaster", "Diffuse"), (.60, .54, .45), .5, 1.1), packed("worn_cracked_plaster", 1, .8, 1.2))

    L["wool"] = (grade(load("curly_teddy_natural", "Diffuse"), (.80, .75, .66), .55, 1.8), packed("curly_teddy_natural", 1, .92, 1.3))
    h = noise(51, 50, 200) * .5 + noise(52, 120, 400) * .4
    tone = 1 + noise(53, 3, 20) * .035 + h * .02
    L["skin"] = (np.clip(np.full((N, N, 3), .80, np.float32) * tone[..., None], 0, 1), height_to_nrm(h, .10, .55 + noise(54, 5, 40) * .03))
    h = noise(61, 10, 300, aniso=(1, .04)) + noise(62, 3, 20, aniso=(1, .06)) * .7
    L["hair"] = (np.clip(.62 * (1 + h * .22)[..., None].repeat(3, 2), 0, 1), height_to_nrm(h, .5, .62))
    return L


def do_array():
    L = build_layers()
    sheets = [Image.new("RGB", (COLS * N, ROWS * N)) for _ in range(2)]
    for i, name in enumerate(LAYERS):
        for s, data in zip(sheets, L[name]):
            s.paste(Image.fromarray((np.clip(data, 0, 1) * 255 + .5).astype(np.uint8)), (i % COLS * N, i // COLS * N))
    for s, name, q in zip(sheets, ("surface_albedo", "surface_nrm"), (88, 90)):
        s.save(f"{OUT}/{name}_1k.jpg", quality=q, subsampling=0)
        # cada célula é reduzida sozinha para não vazar cor entre materiais
        small = Image.new("RGB", (COLS * 512, ROWS * 512))
        for i in range(len(LAYERS)):
            x, y = i % COLS, i // COLS
            small.paste(s.crop((x * N, y * N, x * N + N, y * N + N)).resize((512, 512), Image.LANCZOS), (x * 512, y * 512))
        small.save(f"{OUT}/{name}_512.jpg", quality=q, subsampling=0)
    # variação macro (manchas grandes) e máscara de desgaste, compartilhada por tudo
    m = np.dstack([noise(71, 1.2, 6), noise(72, 4, 24), noise(73, 20, 120)]) * .17 + .5
    Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(f"{OUT}/macro.png", optimize=True)


# ------------------------------------------------------------------ céu

def read_hdr(path):
    d = open(path, "rb").read()
    p = d.index(b"\n\n") + 2
    e = d.index(b"\n", p)
    _, h, _, w = d[p:e].split()
    h, w, p = int(h), int(w), e + 1
    out = np.empty((h, 4, w), np.uint8)
    for y in range(h):
        p += 4
        for c in range(4):
            x, row = 0, out[y, c]
            while x < w:
                n = d[p]
                if n > 128:
                    row[x:x + n - 128] = d[p + 1]
                    x += n - 128
                    p += 2
                else:
                    row[x:x + n] = np.frombuffer(d, np.uint8, n, p + 1)
                    x += n
                    p += n + 1
    rgbe = out.transpose(0, 2, 1).astype(np.float32)
    return rgbe[..., :3] * np.exp2(rgbe[..., 3:] - 136)


SKIES = {  # id: (fonte, luminância alvo no horizonte)
    "morning": ("qwantani_morning_puresky", .62), "day": ("kloofendal_48d_partly_cloudy_puresky", .60),
    "evening": ("wasteland_clouds_puresky", .55), "night": ("qwantani_moon_noon_puresky", .10),
}


def do_sky():
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as ex:
        info = dict(ex.map(one_sky, SKIES))
    json.dump(info, open(f"{OUT}/sky_info.json", "w"), indent=1)


def one_sky(name):
    asset, target = SKIES[name]
    a = read_hdr(f"{SRC}/hdri/{asset}/{asset}.hdr")
    h, w, _ = a.shape
    up = a[: h // 2]
    L = up @ np.array([.2126, .7152, .0722], np.float32)
    b = 8  # média em blocos: o sol é a região mais clara, não um pixel isolado
    blocks = np.minimum(L, 1e4).reshape(L.shape[0] // b, b, w // b, b).mean((1, 3))
    y, x = [int(v) * b + b // 2 for v in np.unravel_index(np.argmax(blocks), blocks.shape)]
    up = np.roll(up, w // 2 - x, 1)  # sol no centro do panorama
    ref = np.median(L[int(h * .30):int(h * .46)])
    e = up * (target / ref)
    # curva com ombro suave: preserva o azul e não estoura as nuvens
    lum_ = np.maximum(e.max(-1, keepdims=True), 1e-6)
    e = e / lum_ * np.where(lum_ < .55, lum_, .55 + .45 * (1 - np.exp(-(lum_ - .55) / .45)))
    srgb = np.where(e <= .0031308, e * 12.92, 1.055 * np.maximum(e, 1e-6) ** (1 / 2.4) - .055)
    im = Image.fromarray((np.clip(srgb, 0, 1) * 255 + .5).astype(np.uint8))
    im.save(f"{OUT}/sky_{name}.jpg", quality=86, subsampling=0)
    mean = e.reshape(-1, 3).mean(0)
    hor = e[int(h * .5) - 60:].reshape(-1, 3).mean(0)
    return name, {"sun_elevation": round(90 - (y + .5) / h * 180, 1), "mean": [round(float(v), 3) for v in mean], "horizon": [round(float(v), 3) for v in hor]}


# ------------------------------------------------------------------ folhagem

PLANTS = os.path.join(ROOT, "cache", "plants")


def spread(a, r=24):
    """Leva a cor das folhas para fora do recorte: sem franja clara ou escura nos mips."""
    al = a[..., 3:4] / 255.0
    rgb = a[..., :3] * al
    out, w = rgb.copy(), al.copy()
    for k in (2, 5, 12, r):
        im = lambda x: np.asarray(Image.fromarray(np.clip(x, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(k)), np.float32)
        b, m = im(rgb), im(al.repeat(3, 2) * 255)[..., :1] / 255
        fill = np.clip(1 - w, 0, 1)
        out += b * fill
        w += m * fill
    mean = (rgb.reshape(-1, 3).sum(0) / max(al.sum(), 1))
    c = np.where(w > .02, out / np.maximum(w, .02), mean)
    return np.dstack([np.clip(c, 0, 255), a[..., 3:4]])


def tone(a, mean, sat=1.0, contrast=1.0, keep=None):
    """Leva a cor média da planta para a pedida, sem achatar a variação entre as folhas."""
    al = a[..., 3] > 60
    px = a[..., :3]
    g = lum(px)[..., None]
    b = g + (px - g) * sat
    m = b[al].mean(0)
    b = m + (b - m) * contrast
    b = b * (np.array(mean, np.float32) / np.maximum(b[al].mean(0), 1))
    if keep is not None:
        b = np.where(keep[..., None], px, b)
    return np.dstack([np.clip(b, 0, 255), a[..., 3:4]])


def read(name, size):
    im = Image.open(os.path.join(PLANTS, name + ".png")).convert("RGBA")
    a = np.asarray(im, np.float32)
    al = a[..., 3:4] / 255
    small = lambda x: np.dstack([np.asarray(Image.fromarray(x[..., k]).resize(size, Image.LANCZOS)) for k in range(x.shape[2])])
    p, q = small(a[..., :3] * al), np.clip(small(al), 0, 1)
    return np.dstack([np.clip(p / np.maximum(q, .004), 0, 255), q * 255])


def warm(a):
    """Pixels alaranjados (pétalas), para recolorir."""
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return (r > 120) & (r > g * 1.22) & (g > b * 1.35) & (a[..., 3] > 30)


# célula: (cor média, saturação, contraste). Oliveira puxada para o verde-acinzentado.
SPRIGS = [((103, 107, 74), .62, 1.0)] * 4 + [((72, 84, 46), .80, 1.05), ((76, 88, 48), .80, 1.05), ((74, 74, 46), .9, 1.1), ((78, 77, 48), .9, 1.1),
          ((92, 102, 66), .85, 1.0), ((82, 82, 52), .9, 1.05), ((98, 110, 82), .8, 1.0), ((112, 94, 58), 1.0, 1.15)]
TUFTS = [((92, 98, 50), .85, 1.0), ((106, 106, 58), .85, 1.0), ((146, 130, 82), .95, 1.0), ((156, 134, 88), .95, 1.0),
         ((90, 96, 54), .8, 1.0), ((92, 98, 58), .8, 1.0), ((112, 112, 72), .8, 1.0), ((92, 94, 52), .85, 1.0)]


def do_foliage():
    """Atlas 2048: raminhos (3 linhas de 512 px) e tufos de capim (última linha, 512 x 256)."""
    A = Image.new("RGBA", (2048, 2048), (0, 0, 0, 0))
    paste = lambda a, x, y: A.paste(Image.fromarray(np.clip(spread(a), 0, 255).astype(np.uint8), "RGBA"), (x, y))
    for i, (m, st, ct) in enumerate(SPRIGS):
        paste(tone(read(f"sprig_{i}", (512, 512)), m, st, ct), i % 4 * 512, i // 4 * 512)
    for i, (m, st, ct) in enumerate(TUFTS):
        a = read(f"tuft_{i}", (512, 256))
        w = warm(a)
        petal = np.array([176, 34, 24] if i == 4 else [214, 172, 48], np.float32)
        l = np.clip(lum(a[..., :3]) / 150, .35, 1.25)[..., None]
        a = tone(np.dstack([np.where(w[..., None] & (i in (4, 5)), petal * l, a[..., :3]), a[..., 3]]), m, st, ct, w & (i in (4, 5)))
        paste(a, i % 4 * 512, 1536 + i // 4 * 256)
    A.save(f"{OUT}/foliage.png")
    # versão leve: cada célula reduzida com a mesma cobertura
    A.resize((1024, 1024), Image.LANCZOS).save(f"{OUT}/foliage_512.png")


def do_impostors(S=256):
    """Atlas da vegetação distante, fotografada dos modelos originais: 4 árvores x 2 lados, 4 moitas x 2 lados."""
    sheet = Image.new("RGBA", (4 * S, 4 * S), (0, 0, 0, 0))
    names = ["olive_a", "olive_b", "oak_a", "oak_b"], ["bush_a", "bush_b", "bush_c", "bush_d"]
    look = [((99, 102, 72), .65, .95), ((99, 102, 72), .65, .95), ((78, 86, 54), .8, 1.0), ((78, 77, 52), .9, 1.0)], [((92, 100, 68), .85, 1), ((84, 83, 56), .9, 1), ((96, 106, 80), .8, 1), ((108, 92, 60), 1, 1.05)]
    for g in range(2):
        for i, n in enumerate(names[g]):
            for k in range(2):
                a = tone(read(f"imp_{n}_{k}", (S, S)), *look[g][i])
                sheet.paste(Image.fromarray(np.clip(spread(a, 10), 0, 255).astype(np.uint8), "RGBA"), (i * S, (g * 2 + k) * S))
    sheet.save(os.path.join(OUT, "impostors.png"))


def do_wear():
    """Desgaste compartilhado, repetido a cada 3 m: R trincas, G água escorrida, B manchas e remendos, A pó fino."""
    im = Image.new("L", (N * 2, N * 2), 0)
    d = ImageDraw.Draw(im)
    rng = random.Random(8)

    def crack(x, y, a, ln, w):
        pts = [(x, y)]
        for _ in range(int(ln / 14)):
            a += rng.uniform(-.34, .34) + (.06 if rng.random() < .5 else -.06)
            x += math.cos(a) * 14
            y += math.sin(a) * 14
            pts.append((x, y))
            if w > 1.9 and rng.random() < .045:
                crack(x, y, a + rng.choice([-1, 1]) * rng.uniform(.5, 1.2), ln * rng.uniform(.2, .5), w * .6)
        for ox in (-2 * N, 0, 2 * N):
            for oy in (-2 * N, 0, 2 * N):
                d.line([(p[0] + ox, p[1] + oy) for p in pts], fill=int(min(255, 110 + w * 40)), width=max(1, round(w)))
    for _ in range(13):
        crack(rng.uniform(0, 2 * N), rng.uniform(0, 2 * N), rng.choice([1.57, 1.2, 1.9, .3, 2.8]) + rng.uniform(-.3, .3), rng.uniform(350, 1100), rng.uniform(2, 4.2))
    cr = np.asarray(im.resize((N, N), Image.LANCZOS), np.float32) / 255
    cr = np.clip(cr * (1.0 + .35 * noise(91, 3, 12)), 0, 1)
    run = np.clip(noise(92, 6, 60, aniso=(1, 11)) * .30 + noise(93, 2, 9, aniso=(1, 3)) * .22 + .32, 0, 1)
    blot = np.clip(noise(94, 1.2, 7) * .17 + noise(95, 5, 30) * .09 + .5, 0, 1)
    fine = np.clip(noise(96, 25, 160) * .12 + noise(97, 90, 400) * .10 + .5, 0, 1)
    Image.fromarray((np.dstack([cr, run, blot, fine]) * 255 + .5).astype(np.uint8), "RGBA").save(f"{OUT}/wear.png")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for t in sys.argv[1:] or ["array", "wear", "sky", "foliage", "impostors"]:
        globals()["do_" + t]()
        print("ok", t)
