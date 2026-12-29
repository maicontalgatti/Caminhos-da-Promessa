"""Peças das cenas dirigidas e o cajado de quem anda com um.

  tools/blender/blender -b --factory-startup --python tools/art3d/bl_scene.py
Grava assets/3d/props/scene.glb, uma malha por peça. Origem no chão, frente para +z.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bl_common import OUT, Geo, bake_vertex_ao, cloth, export, lathe, reset, tube
from bl_props2 import hull


def staff():
    """Cajado de pastor: vara de oliveira pouco torta, engrossada no alto."""
    g = Geo()
    pts = [(0, 0, 0), (.012, .30, .006), (-.008, .62, .010), (.010, .95, -.006), (-.004, 1.28, .004), (.006, 1.52, .0), (.012, 1.60, .004)]
    tube(g, pts, [.013, .015, .0155, .016, .0175, .021, .014], "wood", 7, wobble=.16, seed=5, cap_pal="wood_light")
    return g


def boat(bare=False):
    """Barco de pesca com cinco vultos iguais, sem rosto (ADR-036: ninguém é identificado). Linha d'água em y = 0."""
    g = Geo()
    g.merge(hull(5.0, .88, .70), (0, -.36, 0), 0)
    for i, (x, z) in enumerate(((.26, 1.45), (-.24, .80), (.25, .30), (-.26, -.75), (.10, -1.55))):
        h = .74 + .05 * (i % 3)
        lathe(g, [(.0, .0), (.25, .02), (.24, .20), (.21, .40), (.19, .52), (.09, .60), (.0, .61)], "linen", 9, (x, .02, z), pal="char", squash=.85, bumps=.03, seed=i + 40)
        lathe(g, [(.0, h - .19), (.085, h - .16), (.115, h - .06), (.105, h + .04), (.06, h + .11), (.0, h + .125)], "linen", 8, (x, .02, z + .03), pal="char", bumps=.02, seed=i + 60)
    tube(g, [(0, -.1, .05), (0, 3.4, .05)], [.06, .04], "wood", 6)
    if bare:   # vela recolhida na verga
        tube(g, [(-1.25, 2.75, .10), (1.25, 2.75, .10)], .035, "wood", 5)
        tube(g, [(-1.15, 2.70, .13), (-.4, 2.66, .15), (.4, 2.66, .15), (1.15, 2.70, .13)], [.05, .10, .10, .05], "linen", 7, "cream", wobble=.25, seed=3)
    else:      # vela quadrada, enchida para a proa
        tube(g, [(-1.35, 3.22, .10), (1.35, 3.22, .10)], .035, "wood", 5)
        cloth(g, lambda u, v: ((u - .5) * 2.55, 3.2 - v * 2.15, .12 + .42 * math.sin(math.pi * u) * math.sin(math.pi * (.12 + .8 * v))), 9, 8, "linen", "cream", uv_size=(2.6, 2.2))
        for s in (-1, 1):
            tube(g, [(s * 1.27, 1.06, .18), (s * .70, .42, -1.3)], .010, "wood", 4)
    return g


reset()
obs = [g.to_object(n) for n, g in {"staff": staff(), "boat_sail": boat(), "boat_bare": boat(True)}.items()]
for o in obs:
    for q in obs:
        q.hide_render = q is not o
    bake_vertex_ao([o], .4, 24)
for q in obs:
    q.hide_render = False
export(obs, os.path.join(OUT, "props", "scene.glb"))
