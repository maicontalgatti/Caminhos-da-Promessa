"""Objetos soltos das regiões de Belém, Egito, deserto, Galileia e dos interiores.

  tools/blender/blender.exe -b --factory-startup --python tools/art3d/bl_loose2.py
Grava assets/3d/props/props2.glb, uma malha por objeto, com o nome do objeto no mapa 2D
(ver PROP_MESH e ITEM_MESH em view3d.gd). Os da Canaã ficam em bl_loose.py.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bl_props as P
import bl_props2 as Q
from bl_common import OUT, bake_vertex_ao, export, reset

NAMES = ("beast_tracks", "brush_gap", "sling_stones", "clay_shard", "sheaf", "sickle", "pithos", "grain_heap", "village_gate", "cloak_bed", "oil_lamp_niche",
         "kneading_bundle", "cloth_shelter", "reeds", "manna_patch", "omer_vessels", "egypt_oven", "flax_bundles", "floor_loom", "garden_pool", "granary_silos",
         "scribe_table", "shaduf", "storage_jars", "empty_baskets", "sack_pile", "potter_wheel", "stand_loom", "saddle_quern",
         "thorn_bundle", "barley_sheaf", "dried_fish", "linen_thread", "sea_shell", "dates", "rope", "papyrus_stalks")

reset()
# o Godot importa nó terminado em "_wheel" como roda de veículo: o torno sai como "potter_table"
loose = {n.replace("potter_wheel", "potter_table"): getattr(Q, n)(1) for n in NAMES}
loose |= {"thorn_bush": P.thorn_bush(3), "firepit_out": P.firepit_out(), "branch_shelter": P.branch_shelter(), "journal": P.journal()}
obs = [g.to_object(k) for k, g in loose.items()]
for o in obs:  # cada um assado sozinho
    for q in obs:
        q.hide_render = q is not o
    bake_vertex_ao([o], .8, 24)
for q in obs:
    q.hide_render = False
export(obs, os.path.join(OUT, "props", "props2.glb"))
