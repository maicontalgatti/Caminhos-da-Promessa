"""Baixa as fontes CC0 usadas pela versão 3D para tools/art3d/cache (fora do Git).

Uso (na raiz do projeto):  python tools/art3d/fetch_assets.py
Grava tools/art3d/sources.json com URL, licença, autor e MD5 de cada arquivo,
que alimenta docs/3d/ASSET_MANIFEST.md. Nada baixado aqui entra no Git: só os
derivados otimizados em assets/3d/.
"""
import hashlib
import json
import os
import urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(ROOT, "cache", "src")
UA = {"User-Agent": "asset-pipeline/1.0"}

# id -> uso no jogo
TEXTURES = {
    "clay_plaster": "reboco de barro das casas e do forno",
    "stone_wall": "pedra bruta sob o reboco",
    "rustic_stone_wall_02": "pedra empilhada (poço, embasamento)",
    "weathered_brown_planks": "tábuas (portas, bancas)",
    "rough_wood": "vigas, postes e cercas",
    "stone_pathway": "calçamento da praça",
    "dirt_floor": "caminhos de terra",
    "leafy_grass": "campo verde",
    "withered_grass": "campo seco",
    "dry_ground_rocks": "solo pedregoso",
    "rough_linen": "linho (roupas, toldos)",
    "hessian_380": "pelo de cabra e sacaria",
    "reed_roof_03": "cobertura de junco e palha",
    "tree_bark_03": "casca das árvores",
    "curly_teddy_natural": "lã das ovelhas",
    "rocky_trail": "cascalho e pedregulho dos caminhos",
    "rock_pitted_mossy": "calcário claro das encostas",
    "rocks_ground_06": "calcário aflorado no chão",
    "sandy_gravel_02": "areia e pó acumulados",
    "grass_path_2": "terra batida com capim ralo",
    "worn_cracked_plaster": "trincas do reboco",
    "aerial_rocks_01": "encosta pedregosa vista de longe",
}
MODELS = {
    "island_tree_01": "oliveira velha (tronco, copa e folhas)",
    "island_tree_02": "oliveira velha (tronco, copa e folhas)",
    "tree_small_02": "carvalho/terebinto (tronco, copa e folhas)",
    "searsia_lucida": "arbusto verde de folha miúda",
    "searsia_burchellii": "arbusto escuro de encosta",
    "wild_rooibos_bush": "moita seca",
    "othonna_cerarioides": "arbusto cinzento",
    "grass_medium_01": "capim verde",
    "grass_medium_02": "capim seco",
    "grass_bermuda_01": "grama rasteira",
    "flower_heliophila": "capim em flor, branco",
    "flower_stinkkruid": "flor amarela",
    "flower_ursinia": "flor usada como papoula (recolorida)",
}
HDRIS = {
    "kloofendal_48d_partly_cloudy_puresky": "céu do dia",
    "qwantani_morning_puresky": "céu da manhã",
    "wasteland_clouds_puresky": "céu da tarde",
    "qwantani_moon_noon_puresky": "céu da noite",
}


def get_json(url):
    return json.load(urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60))


def download(job):
    url, dest, md5 = job
    if os.path.exists(dest) and hashlib.md5(open(dest, "rb").read()).hexdigest() == md5:
        return dest
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    data = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180).read()
    got = hashlib.md5(data).hexdigest()
    if md5 and got != md5:
        raise RuntimeError(f"MD5 diferente em {url}: {got} != {md5}")
    with open(dest, "wb") as f:
        f.write(data)
    return dest


def main():
    jobs, manifest = [], []

    def plan(kind, asset, use):
        info = get_json(f"https://api.polyhaven.com/info/{asset}")
        files = get_json(f"https://api.polyhaven.com/files/{asset}")
        picked = []
        if kind == "texture":
            for m in ("Diffuse", "nor_gl", "Rough", "Displacement"):
                if m in files:
                    picked.append((files[m]["1k"]["jpg"], f"{asset}_{m}.jpg"))
        elif kind == "hdri":
            picked.append((files["hdri"]["4k"]["hdr"], f"{asset}.hdr"))
        else:
            g = files["gltf"]["1k"]["gltf"]
            picked.append((g, os.path.basename(g["url"])))
            picked += [(inc, rel) for rel, inc in g["include"].items()]
            # o glTF vem sem o recorte das folhas; a versão seca do capim também é um mapa à parte
            for key, name in (("Alpha", "alpha.png"), ("leaves_alpha", "leaves_alpha.png"), ("dry_diff", "dry_diff.png")):
                if key in files:
                    picked.append((files[key]["1k"]["png"], name))
        out = []
        for f, name in picked:
            jobs.append((f["url"], os.path.join(CACHE, kind, asset, name), f["md5"]))
            out.append({"file": name, "url": f["url"], "md5": f["md5"]})
        manifest.append({
            "id": asset, "kind": kind, "use": use, "license": "CC0 1.0",
            "source": f"https://polyhaven.com/a/{asset}",
            "authors": sorted(info.get("authors", {})),
            "size_mm": info.get("dimensions"), "files": out,
        })

    todo = ([("texture", k, v) for k, v in TEXTURES.items()] + [("model", k, v) for k, v in MODELS.items()]
            + [("hdri", k, v) for k, v in HDRIS.items()])
    with ThreadPoolExecutor(8) as ex:
        list(ex.map(lambda a: plan(*a), todo))
        paths = list(ex.map(download, jobs))
    manifest.sort(key=lambda m: (m["kind"], m["id"]))
    with open(os.path.join(ROOT, "sources.json"), "w", encoding="utf8", newline="\n") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print(f"{len(paths)} arquivos, {sum(os.path.getsize(p) for p in paths) / 1e6:.0f} MB em cache")


if __name__ == "__main__":
    main()
