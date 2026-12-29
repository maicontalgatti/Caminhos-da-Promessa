"""Peças das cenas dirigidas e o cajado de quem anda com um.

  tools/blender/blender -b --factory-startup --python tools/art3d/bl_scene.py
Grava assets/3d/props/scene.glb, uma malha por peça. Origem no chão, frente para +z.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bl_common import OUT, Geo, bake_vertex_ao, export, reset, tube


def staff():
    """Cajado de pastor: vara de oliveira pouco torta, engrossada no alto."""
    g = Geo()
    pts = [(0, 0, 0), (.012, .30, .006), (-.008, .62, .010), (.010, .95, -.006), (-.004, 1.28, .004), (.006, 1.52, .0), (.012, 1.60, .004)]
    tube(g, pts, [.013, .015, .0155, .016, .0175, .021, .014], "wood", 7, wobble=.16, seed=5, cap_pal="wood_light")
    return g


reset()
obs = [g.to_object(n) for n, g in {"staff": staff()}.items()]
for o in obs:
    for q in obs:
        q.hide_render = q is not o
    bake_vertex_ao([o], .4, 24)
for q in obs:
    q.hide_render = False
export(obs, os.path.join(OUT, "props", "scene.glb"))
