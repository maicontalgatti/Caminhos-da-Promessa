"""Dá a uma região nova os mesmos ajustes de importação da aldeia (compressão, mipmaps).

  python tools/art3d/copy_import.py road      # depois do primeiro --import; rode --import de novo em seguida
"""
import os
import sys

BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "3d"))


def main(folder):
    n = 0
    for f in sorted(os.listdir(os.path.join(BASE, "village"))):
        if not f.endswith(".import"):
            continue
        to = os.path.join(BASE, folder, f.replace("village", folder))
        if not os.path.exists(to):
            print("falta importar:", to)
            continue
        a = open(os.path.join(BASE, "village", f), encoding="utf8").read()
        b = open(to, encoding="utf8").read()
        new = b[:b.index("[params]")] + a[a.index("[params]"):]
        if new != b:
            open(to, "w", encoding="utf8", newline="\n").write(new)
            n += 1
    print(folder + ":", n, "ajustados")


def props2():
    """props2.glb importa como props.glb."""
    a, b = (os.path.join(BASE, "props", n + ".glb.import") for n in ("props", "props2"))
    if os.path.exists(b):
        x, y = open(a, encoding="utf8").read(), open(b, encoding="utf8").read()
        open(b, "w", encoding="utf8", newline="\n").write(y[:y.index("[params]")] + x[x.index("[params]"):])


props2()
def town(folder):
    """O casario ao fundo importa como o cenário fixo da região."""
    a, b = (os.path.join(BASE, folder, folder + n + ".glb.import") for n in ("_static", "_town"))
    if os.path.exists(a) and os.path.exists(b):
        x, y = open(a, encoding="utf8").read(), open(b, encoding="utf8").read()
        open(b, "w", encoding="utf8", newline="\n").write(y[:y.index("[params]")] + x[x.index("[params]"):])


for name in sys.argv[1:]:
    main(name)
    town(name)
