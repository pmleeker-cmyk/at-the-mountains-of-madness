#!/usr/bin/env python3
"""
Export all Blender 4.0 scenes in blender/scenes/*.blend into crisp, gritty
Godot 4 glTF 2.0 binary (.glb) assets under assets/models/.

Enhancements for stark 1931 Lovecraftian aesthetic (anti-soft / anti-clay):
- Applies angular Edge-Split faceting + subtle craggy stone fracture on
  environments, mountains, ruins, and alcoves so silhouettes look chiseled.
- Overrides washed-out procedural MIX colors with a curated high-contrast
  1931 polar expedition palette (deep olive/navy wool, oiled leather,
  obsidian basalt, bone-grey weathered albino penguin).
"""

import os
import math
import bpy
import bmesh
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCENES_DIR = os.path.join(ROOT, "blender", "scenes")
OUT_DIR = os.path.join(ROOT, "assets", "models")
os.makedirs(OUT_DIR, exist_ok=True)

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

# Curated gritty 1931 PBR overrides: material_substring -> (linear RGBA, roughness, metallic)
PALETTE_OVERRIDES = {
    "DyerParka": ((0.065, 0.085, 0.062, 1.0), 0.94, 0.0),
    "DyerPants": ((0.032, 0.038, 0.044, 1.0), 0.92, 0.0),
    "DyerScarf": ((0.22, 0.038, 0.030, 1.0), 0.95, 0.0),
    "DyerFur": ((0.14, 0.11, 0.085, 1.0), 0.98, 0.0),
    "DanforthParka": ((0.038, 0.052, 0.072, 1.0), 0.94, 0.0),
    "DanforthCoat": ((0.038, 0.052, 0.072, 1.0), 0.94, 0.0),
    "DanforthPants": ((0.028, 0.032, 0.036, 1.0), 0.92, 0.0),
    "DanforthFur": ((0.11, 0.085, 0.062, 1.0), 0.98, 0.0),
    "Ushanka": ((0.09, 0.065, 0.048, 1.0), 0.95, 0.0),
    "Balaclava": ((0.045, 0.048, 0.052, 1.0), 0.95, 0.0),
    "Boot": ((0.035, 0.024, 0.018, 1.0), 0.58, 0.05),
    "Leather": ((0.065, 0.038, 0.022, 1.0), 0.52, 0.04),
    "Brass": ((0.55, 0.36, 0.14, 1.0), 0.34, 0.92),
    "Steel": ((0.42, 0.48, 0.54, 1.0), 0.28, 0.94),
    "Canvas": ((0.20, 0.16, 0.11, 1.0), 0.95, 0.0),
    "Wood": ((0.075, 0.050, 0.032, 1.0), 0.90, 0.0),
    "AntarcticSnow": ((0.58, 0.66, 0.74, 1.0), 0.90, 0.0),
    "MountainSlate": ((0.068, 0.090, 0.112, 1.0), 0.90, 0.04),
    "RuinsBasalt": ((0.062, 0.074, 0.086, 1.0), 0.88, 0.05),
    "DeepWall": ((0.038, 0.046, 0.056, 1.0), 0.90, 0.04),
    "CarvedRelief": ((0.16, 0.19, 0.22, 1.0), 0.80, 0.06),
    "GlacialIce": ((0.28, 0.44, 0.54, 1.0), 0.28, 0.05),
    "WetTar": ((0.012, 0.014, 0.018, 1.0), 0.18, 0.06),
    "PenguinBody": ((0.48, 0.50, 0.49, 1.0), 0.94, 0.0),
    "PenguinBelly": ((0.60, 0.61, 0.58, 1.0), 0.94, 0.0),
    "Albino": ((0.52, 0.54, 0.52, 1.0), 0.94, 0.0),
    "Elder": ((0.11, 0.15, 0.14, 1.0), 0.74, 0.10),
    "SeaWater": ((0.022, 0.075, 0.090, 1.0), 0.18, 0.06),
    "Basalt": ((0.058, 0.070, 0.082, 1.0), 0.88, 0.05),
    "Alcove": ((0.048, 0.056, 0.066, 1.0), 0.90, 0.04),
}


def eval_color_socket(sock, depth=0):
    if depth > 6 or not sock.is_linked:
        val = getattr(sock, "default_value", None)
        if val is None:
            return (0.25, 0.28, 0.30, 1.0)
        if isinstance(val, (int, float)):
            return (float(val), float(val), float(val), 1.0)
        if len(val) >= 3:
            return (float(val[0]), float(val[1]), float(val[2]), float(val[3]) if len(val) > 3 else 1.0)
        return (0.25, 0.28, 0.30, 1.0)

    node = sock.links[0].from_node
    if node.type == "VALTORGB":
        elems = node.color_ramp.elements
        if not elems:
            return (0.25, 0.28, 0.30, 1.0)
        # Bias toward darker stop for stark contrast
        e0 = elems[0].color
        e1 = elems[-1].color
        return (e0[0] * 0.65 + e1[0] * 0.35, e0[1] * 0.65 + e1[1] * 0.35, e0[2] * 0.65 + e1[2] * 0.35, 1.0)
    if node.type == "MIX" and getattr(node, "data_type", "RGBA") == "RGBA":
        a_sock = node.inputs[6] if len(node.inputs) > 6 else node.inputs[1]
        b_sock = node.inputs[7] if len(node.inputs) > 7 else node.inputs[2]
        ca = eval_color_socket(a_sock, depth + 1)
        cb = eval_color_socket(b_sock, depth + 1)
        # Prefer primary cloth/stone base over snow-frost mix
        return tuple(ca[i] * 0.72 + cb[i] * 0.28 for i in range(4))
    if node.type == "MIX_RGB":
        ca = eval_color_socket(node.inputs[1], depth + 1)
        cb = eval_color_socket(node.inputs[2], depth + 1)
        return tuple(ca[i] * 0.72 + cb[i] * 0.28 for i in range(4))
    if node.type == "RGB":
        c = node.outputs[0].default_value
        return (float(c[0]), float(c[1]), float(c[2]), 1.0)
    return (0.14, 0.16, 0.18, 1.0)


def apply_gritty_materials(out_name):
    for mat in bpy.data.materials:
        if not mat.use_nodes or not mat.node_tree:
            continue
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not bsdf:
            continue

        bc = bsdf.inputs.get("Base Color")
        rough = bsdf.inputs.get("Roughness")
        metal = bsdf.inputs.get("Metallic")
        norm = bsdf.inputs.get("Normal")

        # Unlink unsupported procedural nodes
        for sock in (bc, rough, norm):
            if sock and sock.is_linked and sock.links[0].from_node.type not in ("TEX_IMAGE", "NORMAL_MAP"):
                col = eval_color_socket(sock) if sock == bc else None
                for lk in list(sock.links):
                    nt.links.remove(lk)
                if sock == bc and col:
                    sock.default_value = col

        # Apply curated stark 1931 overrides
        matched = False
        for key, (rgba, r_val, m_val) in PALETTE_OVERRIDES.items():
            if key.lower() in mat.name.lower():
                if bc:
                    bc.default_value = rgba
                if rough:
                    rough.default_value = r_val
                if metal:
                    metal.default_value = m_val
                matched = True
                break

        # Character-specific fallback for Danforth's coat if named Parka/Coat/Cloth
        if not matched and "danforth" in out_name and any(k in mat.name.lower() for k in ("parka", "coat", "jacket", "cloth")):
            if bc:
                bc.default_value = (0.042, 0.056, 0.078, 1.0)
            if rough:
                rough.default_value = 0.94

        # Ensure emissive materials retain crisp glow color
        em_str = bsdf.inputs.get("Emission Strength")
        em_col = bsdf.inputs.get("Emission Color")
        if em_str and em_str.default_value > 0.01 and em_col and not em_col.is_linked:
            ec = em_col.default_value
            if ec[0] + ec[1] + ec[2] < 0.01 and bc:
                em_col.default_value = bc.default_value


def sharpen_geometry(out_name, is_env):
    """Break soft round clay shading via flat/angular faceting & subtle crag chisel."""
    is_shoggoth = "shoggoth" in out_name
    is_penguin = "penguin" in out_name
    is_char = "char_" in out_name

    for obj in bpy.data.objects:
        if obj.type != "MESH" or not obj.data:
            continue
        mesh = obj.data
        # Keep Shoggoth organic & glossy; harden architecture, mountains, alcove, and gear!
        if is_shoggoth:
            continue

        # Subtle deterministic crag chisel on large rocks/mountains/basalt/alcoves
        if is_env or "alcove" in out_name:
            bm = bmesh.new()
            bm.from_mesh(mesh)
            for v in bm.verts:
                # Deterministic faceted stone micro-chisel
                co = v.co
                n = math.sin(co.x * 3.7 + co.y * 2.3) * math.cos(co.z * 4.1 - co.x * 1.9)
                amp = 0.035 if is_env else 0.025
                v.co.x += n * amp
                v.co.y += math.cos(co.x * 2.9 + co.z * 3.3) * amp
            # Flat-shade every polygon on environments & alcoves for chiseled brutalist stone planes!
            for f in bm.faces:
                f.smooth = False
            bm.to_mesh(mesh)
            bm.free()
            mesh.update()
        elif is_penguin or is_char or "elder_thing" in out_name:
            # Break smooth round silhouettes on penguin & Elder Thing via angular Decimate + flat shading
            if is_penguin and len(mesh.polygons) > 80:
                dec = obj.modifiers.new(name="AngularFacet", type="DECIMATE")
                dec.ratio = 0.16
            elif "elder_thing" in out_name and len(mesh.polygons) > 120:
                dec = obj.modifiers.new(name="AngularFacet", type="DECIMATE")
                dec.ratio = 0.35
            elif is_char and len(mesh.polygons) > 120:
                dec = obj.modifiers.new(name="CrispPoly", type="DECIMATE")
                dec.ratio = 0.42
            bm = bmesh.new()
            bm.from_mesh(mesh)
            for f in bm.faces:
                f.smooth = False
            bm.to_mesh(mesh)
            bm.free()
            mesh.update()


def strip_non_mesh_objects(is_env):
    to_remove = []
    for obj in bpy.data.objects:
        if obj.type in ("CAMERA", "LIGHT"):
            to_remove.append(obj)
            continue
        if is_env and obj.type == "MESH":
            mats = [m.name for m in obj.data.materials if m]
            if any("StormSky" in mn or "Sky" == mn for mn in mats):
                to_remove.append(obj)
    for obj in to_remove:
        bpy.data.objects.remove(obj, do_unlink=True)


def normalize_character_origin(out_name):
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
        apply_gritty_materials(out_name)
        strip_non_mesh_objects(is_env)
        sharpen_geometry(out_name, is_env)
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
