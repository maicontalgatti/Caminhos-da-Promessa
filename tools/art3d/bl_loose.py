"""Objetos soltos do cenário 3D: aparecem, somem ou mudam conforme o estado do jogo.

  tools/blender/blender.exe -b --factory-startup --python tools/art3d/bl_loose.py
Grava assets/3d/props/props.glb, uma malha por objeto (nomes usados em view3d.gd).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bl_props as P
from bl_common import OUT, bake_vertex_ao, export, reset

reset()
loose = {"trough": P.trough(), "jar": P.jar(2, 1.05), "wool": P.wool_tuft(), "almonds": P.almonds(), "sack": P.sack(1), "basket": P.basket(.27, .25, "grain", 3),
         "boundary_stone": P.boundary_stone(1), "ashes": P.firepit(2, cold=True), "sacks": P.sacks(4), "cairn": P.cairn(), "fiber": P.plant_fiber(), "wood": P.dry_wood(), "flint": P.flint(), "cistern": P.cistern(), "rock": P.rock(44, .62, True),
         "rock_small": P.rock(61, .33, False), "spring": P.spring_rocks(), "lookout": P.lookout_rock(), "herbs": P.wild_herbs()}
obs = [g.to_object(k) for k, g in loose.items()]
for o in obs:  # cada um assado sozinho sobre um chão
    for q in obs:
        q.hide_render = q is not o
    bake_vertex_ao([o], .8, 32)
for q in obs:
    q.hide_render = False
export(obs, os.path.join(OUT, "props", "props.glb"))
