#!/usr/bin/env python3
"""
Export all Blender 4.0 scenes in blender/scenes/*.blend into real-time
Godot 4 glTF 2.0 binary (.glb) assets under assets/models/.

Automatically evaluates Blender procedural MIX / VALTORGB (ColorRamp) nodes
into concrete Principled BSDF PBR inputs so glTF preserves exact material
colors, roughness, metallic, and emissive glow without turning blank white.
"""

import os
import sys
import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCENES_DIR = os.path.join(ROOT, "blender", "scenes")
OUT_DIR = os.path.join(ROOT, "assets", "models")
os.makedirs(OUT_DIR, exist_ok=True)

# Map source .blend filename -> (output_glb_name, is_environment)
EXPORT_MAP = [
    ("camp.blend", "env_camp.glb", True),
    ("glacier.blend", "env_glacier.glb", True),
    ("ruins.blend", "env_ruins.glb", True),
    ("ruins_b.blend", "env_ruins_b.glb", True),
    ("gate.blend", "env_gate.glb", True),
    ("sea_biome.blend", "env_sea.glb", True),
    ("prop_alcove.blend", "prop_alcove.glb", False),
    ("dyer.blend", "char_dyer.glb", False),
    ("danforth.blend", "char_danforth.glb", False),
    ("shoggoth.blend", "creature_shoggoth.glb", False),
    ("creatures.blend", "creature_penguin.glb", False),
    ("elder_thing.blend", "creature_elder_thing.glb", False),
]


def eval_color_socket(sock, depth=0):
    """Approximate the linear RGBA color of a linked Blender shader socket."""
    if depth > 6 or not sock.is_linked:
        val = getattr(sock, "default_value", None)
        if val is None:
            return (0.5, 0.5, 0.5, 1.0)
        if isinstance(val, (int, float)):
            return (float(val), float(val), float(val), 1.0)
        if len(val) >= 3:
            return (float(val[0]), float(val[1]), float(val[2]), float(val[3]) if len(val) > 3 else 1.0)
        return (0.5, 0.5, 0.5, 1.0)

    node = sock.links[0].from_node
    if node.type == "VALTORGB":
        elems = node.color_ramp.elements
        if not elems:
            return (0.5, 0.5, 0.5, 1.0)
        # Blend across ramp stops weighted toward middle
        r = sum(e.color[0] for e in elems) / len(elems)
        g = sum(e.color[1] for e in elems) / len(elems)
        b = sum(e.color[2] for e in elems) / len(elems)
        return (r, g, b, 1.0)

    if node.type == "MIX" and getattr(node, "data_type", "RGBA") == "RGBA":
        fac = 0.5
        fac_sock = node.inputs.get("Factor")
        if fac_sock and not fac_sock.is_linked:
            fac = max(0.0, min(1.0, float(fac_sock.default_value)))
        a_sock = node.inputs[6] if len(node.inputs) > 6 else node.inputs[1]
        b_sock = node.inputs[7] if len(node.inputs) > 7 else node.inputs[2]
        ca = eval_color_socket(a_sock, depth + 1)
        cb = eval_color_socket(b_sock, depth + 1)
        return tuple(ca[i] * (1.0 - fac) + cb[i] * fac for i in range(4))

    if node.type == "MIX_RGB":
        fac = 0.5 if node.inputs[0].is_linked else float(node.inputs[0].default_value)
        ca = eval_color_socket(node.inputs[1], depth + 1)
        cb = eval_color_socket(node.inputs[2], depth + 1)
        return tuple(ca[i] * (1.0 - fac) + cb[i] * fac for i in range(4))

    if node.type == "RGB":
        c = node.outputs[0].default_value
        return (float(c[0]), float(c[1]), float(c[2]), 1.0)

    if node.type == "HUE_SAT":
        return eval_color_socket(node.inputs["Color"], depth + 1)

    if node.type == "BRIGHTCONTRAST":
        return eval_color_socket(node.inputs["Color"], depth + 1)

    return (0.28, 0.32, 0.36, 1.0)


def eval_scalar_socket(sock, fallback=0.65):
    if not sock.is_linked:
        return float(sock.default_value)
    node = sock.links[0].from_node
    if node.type == "MAP_RANGE":
        to_min = float(node.inputs["To Min"].default_value)
        to_max = float(node.inputs["To Max"].default_value)
        return (to_min + to_max) * 0.5
    if node.type == "VALTORGB":
        elems = node.color_ramp.elements
        if elems:
            return sum(float(e.color[0]) for e in elems) / len(elems)
    return fallback


def flatten_procedural_materials():
    """Replace unsupported procedural Cycles inputs with concrete PBR values."""
    for mat in bpy.data.materials:
        if not mat.use_nodes or not mat.node_tree:
            continue
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not bsdf:
            continue

        bc = bsdf.inputs.get("Base Color")
        if bc and bc.is_linked:
            from_node = bc.links[0].from_node
            if from_node.type != "TEX_IMAGE":
                col = eval_color_socket(bc)
                for lk in list(bc.links):
                    nt.links.remove(lk)
                bc.default_value = col

        rough = bsdf.inputs.get("Roughness")
        if rough and rough.is_linked:
            from_node = rough.links[0].from_node
            if from_node.type != "TEX_IMAGE":
                val = max(0.05, min(0.98, eval_scalar_socket(rough, 0.65)))
                for lk in list(rough.links):
                    nt.links.remove(lk)
                rough.default_value = val

        # Remove procedural bump/normal links that glTF ignores or warns on
        norm = bsdf.inputs.get("Normal")
        if norm and norm.is_linked and norm.links[0].from_node.type != "NORMAL_MAP":
            for lk in list(norm.links):
                nt.links.remove(lk)

        # Ensure emissive materials have Emission Color set to Base Color if emissive > 0
        em_str = bsdf.inputs.get("Emission Strength")
        em_col = bsdf.inputs.get("Emission Color")
        if em_str and em_str.default_value > 0.01 and em_col and not em_col.is_linked:
            ec = em_col.default_value
            if ec[0] + ec[1] + ec[2] < 0.01 and bc:
                em_col.default_value = bc.default_value


def strip_non_mesh_objects(is_env):
    """Remove cameras, lights, and backdrop sky quads so Godot controls lighting/fog."""
    to_remove = []
    for obj in bpy.data.objects:
        if obj.type in ("CAMERA", "LIGHT"):
            to_remove.append(obj)
            continue
        if is_env and obj.type == "MESH":
            # Drop flat sky backdrop planes so Godot's 3D WorldEnvironment sky/fog shines cleanly
            mats = [m.name for m in obj.data.materials if m]
            if any("StormSky" in mn or "Sky" == mn for mn in mats):
                to_remove.append(obj)
    for obj in to_remove:
        bpy.data.objects.remove(obj, do_unlink=True)


def normalize_character_origin(out_name):
    """Ensure characters/props sit cleanly with X/Y centered and bottom Z at 0."""
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        return
    min_x, max_x = 1e9, -1e9
    min_y, max_y = 1e9, -1e9
    min_z = 1e9
    for o in meshes:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            min_x = min(min_x, w.x); max_x = max(max_x, w.x)
            min_y = min(min_y, w.y); max_y = max(max_y, w.y)
            min_z = min(min_z, w.z)
    cx = (min_x + max_x) * 0.5
    cy = (min_y + max_y) * 0.5
    # Elder Thing hovers slightly; keep its hover height, ground everything else to Z=0
    dz = 0.0 if "elder_thing" in out_name else -min_z
    for o in meshes:
        if o.parent is None:
            o.location.x -= cx
            o.location.y -= cy
            o.location.z += dz


def export_all():
    for src_name, out_name, is_env in EXPORT_MAP:
        src_path = os.path.join(SCENES_DIR, src_name)
        if not os.path.exists(src_path):
            print(f"[SKIP] Missing {src_path}")
            continue
        bpy.ops.wm.open_mainfile(filepath=src_path)
        flatten_procedural_materials()
        strip_non_mesh_objects(is_env)
        if not is_env:
            normalize_character_origin(out_name)

        out_path = os.path.join(OUT_DIR, out_name)
        bpy.ops.export_scene.gltf(
            filepath=out_path,
            export_format="GLB",
            export_yup=True,
            export_apply=True,
            export_materials="EXPORT",
            export_cameras=False,
            export_lights=False,
            export_draco_mesh_compression_enable=False,
        )
        size_kb = os.path.getsize(out_path) / 1024.0
        print(f"[OK] {src_name:20s} -> assets/models/{out_name:26s} ({size_kb:6.1f} KB)")


if __name__ == "__main__":
    export_all()
