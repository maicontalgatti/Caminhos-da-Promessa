"""Gera docs/3d/ASSET_MANIFEST.md a partir de sources.json e dos arquivos de assets/3d.

  python tools/art3d/make_manifest.py
Rode depois de baixar fontes ou refazer arte. Não edite o manifesto à mão.
"""
import glob
import json
import os
import struct

ART = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(ART, "..", ".."))
A3D = os.path.join(ROOT, "assets", "3d")
KIND = {"texture": "Texturas", "model": "Modelos (fotografados ou medidos para gerar a vegetação)", "hdri": "Céus"}
MADE_BY = {
    "nature": "`tools/art3d/bl_plants.py`", "people": "`tools/art3d/bl_people.py`", "props": "`tools/art3d/bl_loose.py`",
    "textures": "`tools/art3d/make_textures.py`",
    **{r: "`tools/art3d/bl_region.py`" for r in ("village", "road", "dothan", "ridge", "hills", "fields", "night", "shore", "sea", "desert", "egypt", "granaries")},
    **{r: "`tools/art3d/bl_room.py`" for r in ("tent_in", "ezer_in", "adina_in")},
}
SPECIAL = {
    "props2.glb": "`tools/art3d/bl_loose2.py`",
    **{k + ".glb": "`tools/art3d/bl_animals.py`" for k in ("dog", "cattle", "cat", "goose")},
    "donkey.glb": "`tools/art3d/bl_animals.py`", "goat.glb": "`tools/art3d/bl_animals.py`", "sheep.glb": "`tools/art3d/bl_animals.py`",
    "hills.png": "`tools/art3d/make_hills.py`", "hills_n.png": "`tools/art3d/make_hills.py`", "hills_sun.png": "`tools/art3d/make_hills.py`",
}


def glb(path):
    b = open(path, "rb").read()
    j = json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]])
    tris = sum(j["accessors"][p["indices"]]["count"] // 3 for m in j["meshes"] for p in m["primitives"])
    out = f"{len(j['meshes'])} malha(s), {tris:,} triângulos".replace(",", ".")
    return out + (f", {len(j['animations'])} animações" if j.get("animations") else "")


def image(path):
    from PIL import Image
    im = Image.open(path)
    return f"{im.size[0]}×{im.size[1]} {im.mode}"


def main():
    src = json.load(open(os.path.join(ART, "sources.json"), encoding="utf8"))
    o = ["# Manifesto de recursos da versão 3D", "",
         "> Gerado por `tools/art3d/make_manifest.py`; não edite à mão.", "",
         "Nenhum arquivo de terceiros entra como veio: as fontes ficam em `tools/art3d/cache/` (fora do Git) e só os",
         "derivados otimizados vão para `assets/3d/`. Todas as fontes são **CC0 1.0** (domínio público, uso e",
         "redistribuição livres, sem exigência de crédito; creditamos mesmo assim). URL e MD5 de cada arquivo:",
         "`tools/art3d/sources.json`.", "", "## Fontes de terceiros", ""]
    for kind, title in KIND.items():
        o += [f"### {title} — [Poly Haven](https://polyhaven.com/license)", "", "| Recurso | Autoria | Uso no jogo | Licença |", "|---|---|---|---|"]
        o += [f"| [{a['id']}]({a['source']}) | {', '.join(a['authors'])} | {a['use']} | {a['license']} |" for a in src if a["kind"] == kind]
        o.append("")
    o += ["### Corpo humano", "", "| Recurso | Autoria | Uso no jogo | Licença |", "|---|---|---|---|",
          "| [Human Base Meshes 1.4.1](https://download.blender.org/demo/asset-bundles/human-base-meshes/) | Blender Studio | forma do corpo, reduzida; roupa, cabelo, esqueleto e animações são do projeto | CC0 1.0 |", "",
          "MD5 do pacote: `19e7538cdc176a2a02795f282a3cecf0`.", "",
          "## Feito para o projeto", "",
          "Casas, tenda, poço, bancas, cercas, cerâmica, animais, relevo, roupas, animações, sombras assadas, shaders e a",
          "montagem das texturas são código deste repositório (`tools/art3d/`, `scripts/view3d/`): arte sob CC BY 4.0, código sob MIT.", "",
          "Ferramenta: Blender 4.5.18 LTS portátil (GPL; só gera a arte, não acompanha o jogo).", "",
          "## Arquivos em `assets/3d/`", "", "| Arquivo | Conteúdo | Tamanho | Gerador |", "|---|---|---|---|"]
    total = 0
    for p in sorted(glob.glob(os.path.join(A3D, "*", "*"))):
        if p.endswith(".import"):
            continue
        size = os.path.getsize(p)
        total += size
        name = os.path.basename(p)
        folder = os.path.basename(os.path.dirname(p))
        what = glb(p) if p.endswith(".glb") else image(p) if p.endswith((".png", ".jpg")) else "dados"
        o.append(f"| `assets/3d/{folder}/{name}` | {what} | {size / 1048576:.1f} MB | {SPECIAL.get(name, MADE_BY[folder])} |")
    o += ["", f"Total: {total / 1048576:.0f} MB. Na placa, as texturas ficam comprimidas (S3TC/BC7), com mipmaps.", "",
          "O panorama do céu tem 4096 px de largura porque cobre 360°: são 11 px por grau, a única textura do jogo acima",
          "de 2048 px visíveis de uma vez. Os arrays `surface_*` são folhas com 28 materiais de 1024 ou 512 px cada.", ""]
    with open(os.path.join(ROOT, "docs", "3d", "ASSET_MANIFEST.md"), "w", encoding="utf8", newline="\n") as f:
        f.write("\n".join(o))
    print(f"{len(src)} fontes, {total / 1048576:.0f} MB em assets/3d")


if __name__ == "__main__":
    main()
