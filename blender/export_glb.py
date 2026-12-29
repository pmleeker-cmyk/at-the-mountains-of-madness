#!/usr/bin/env python3
"""
Export all Blender 4.0.2 scenes in blender/scenes/*.blend into crisp, gritty
Godot 4.8 glTF 2.0 binary (.glb) assets under assets/models/.

v3.5.0 Hero Assets, Living Creatures & 1931 Landmarks:
- Hero Prof. Dyer (char_dyer.glb): sharpened Mignola parka drapery folds & storm
  placket, multi-loop backpack mountaineering rope coil, physical swinging brass
  belt storm-lantern rig (Rig_BeltLantern), and toggleable gleaming forged-steel
  Ice Pick rig (Rig_IcePick) attached to Dyer's right hand.
- The Shoggoth and the Elder Thing are no longer exported from here: both are
  built from script by build_hero_creatures.py (run build_generated.py).
- 1931 Landmarks: wrecked 1931 Antarctic high-wing ski-plane fuselage half-buried
  at Lake's Camp (env_camp.glb) and colossal distant Elder City five-sided
  cyclopean towers silhouetted behind the mountains (env_camp.glb & env_glacier.glb).
"""

import os
import sys
import math
import random
import bpy
import bmesh
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)
import northwing_kit as nk

ROOT = os.path.dirname(SCRIPT_DIR)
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
    # char_dyer.glb is no longer exported from dyer.blend: it is built from script by
    # build_dyer.py (blender -b --python blender/build_generated.py -- char_dyer).
    ("danforth.blend", "char_danforth.glb", False),
    # creature_shoggoth.glb and creature_elder_thing.glb now come from build_hero_creatures.py;
    # exporting the old .blend scenes here would overwrite the new rigs.
    ("creatures.blend", "creature_penguin.glb", False),
]

# Curated gritty 1931 PBR overrides: material_substring -> (linear RGBA, roughness, metallic)
PALETTE_OVERRIDES = {
    "DyerParka": ((0.065, 0.085, 0.062, 1.0), 0.94, 0.0),
    "DyerPants": ((0.032, 0.038, 0.044, 1.0), 0.92, 0.0),
    "DyerScarf": ((0.24, 0.040, 0.032, 1.0), 0.95, 0.0),
    "DyerFur": ((0.15, 0.115, 0.088, 1.0), 0.98, 0.0),
    "DanforthParka": ((0.038, 0.052, 0.072, 1.0), 0.94, 0.0),
    "DanforthCoat": ((0.038, 0.052, 0.072, 1.0), 0.94, 0.0),
    "DanforthPants": ((0.028, 0.032, 0.036, 1.0), 0.92, 0.0),
    "DanforthFur": ((0.11, 0.085, 0.062, 1.0), 0.98, 0.0),
    "Ushanka": ((0.09, 0.065, 0.048, 1.0), 0.95, 0.0),
    "Balaclava": ((0.045, 0.048, 0.052, 1.0), 0.95, 0.0),
    "Boot": ((0.035, 0.024, 0.018, 1.0), 0.58, 0.05),
    "Leather": ((0.068, 0.040, 0.023, 1.0), 0.52, 0.04),
    "Brass": ((0.58, 0.39, 0.15, 1.0), 0.32, 0.92),
    "Steel": ((0.52, 0.59, 0.66, 1.0), 0.22, 0.95),
    "Canvas": ((0.20, 0.16, 0.11, 1.0), 0.95, 0.0),
    "Wood": ((0.082, 0.054, 0.034, 1.0), 0.88, 0.0),
    "AntarcticSnow": ((0.58, 0.66, 0.74, 1.0), 0.90, 0.0),
    "MountainSlate": ((0.068, 0.090, 0.112, 1.0), 0.90, 0.04),
    "RuinsBasalt": ((0.062, 0.074, 0.086, 1.0), 0.88, 0.05),
    "DeepWall": ((0.038, 0.046, 0.056, 1.0), 0.90, 0.04),
    "CarvedRelief": ((0.16, 0.19, 0.22, 1.0), 0.80, 0.06),
    "GlacialIce": ((0.28, 0.44, 0.54, 1.0), 0.28, 0.05),
    "WetTar": ((0.012, 0.014, 0.018, 1.0), 0.16, 0.08),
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
        e0 = elems[0].color
        e1 = elems[-1].color
        return (e0[0] * 0.65 + e1[0] * 0.35, e0[1] * 0.65 + e1[1] * 0.35, e0[2] * 0.65 + e1[2] * 0.35, 1.0)
    if node.type == "MIX" and getattr(node, "data_type", "RGBA") == "RGBA":
        a_sock = node.inputs[6] if len(node.inputs) > 6 else node.inputs[1]
        b_sock = node.inputs[7] if len(node.inputs) > 7 else node.inputs[2]
        ca = eval_color_socket(a_sock, depth + 1)
        cb = eval_color_socket(b_sock, depth + 1)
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

        for sock in (bc, rough, norm):
            if sock and sock.is_linked and sock.links[0].from_node.type not in ("TEX_IMAGE", "NORMAL_MAP"):
                col = eval_color_socket(sock) if sock == bc else None
                for lk in list(sock.links):
                    nt.links.remove(lk)
                if sock == bc and col:
                    sock.default_value = col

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

        if not matched and "danforth" in out_name and any(k in mat.name.lower() for k in ("parka", "coat", "jacket", "cloth")):
            if bc:
                bc.default_value = (0.042, 0.056, 0.078, 1.0)
            if rough:
                rough.default_value = 0.94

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
        if obj.name.startswith(("SkiPlane_", "ElderCity_", "IcePick_", "BeltLantern_", "BackpackRope_", "ParkaFold_")):
            # Bespoke v3.5.0 hero meshes already have crisp flat-faceted normals
            continue
        mesh = obj.data
        if is_shoggoth:
            continue

        if is_env or "alcove" in out_name:
            bm = bmesh.new()
            bm.from_mesh(mesh)
            for v in bm.verts:
                co = v.co
                n = math.sin(co.x * 3.7 + co.y * 2.3) * math.cos(co.z * 4.1 - co.x * 1.9)
                amp = 0.035 if is_env else 0.025
                v.co.x += n * amp
                v.co.y += math.cos(co.x * 2.9 + co.z * 3.3) * amp
            for f in bm.faces:
                f.smooth = False
            bm.to_mesh(mesh)
            bm.free()
            mesh.update()
        elif is_penguin or is_char or "elder_thing" in out_name:
            if is_penguin and len(mesh.polygons) > 80:
                dec = obj.modifiers.new(name="AngularFacet", type="DECIMATE")
                dec.ratio = 0.16
            elif "elder_thing" in out_name and len(mesh.polygons) > 120:
                dec = obj.modifiers.new(name="AngularFacet", type="DECIMATE")
                dec.ratio = 0.35
            elif is_char and len(mesh.polygons) > 120:
                dec = obj.modifiers.new(name="CrispPoly", type="DECIMATE")
                dec.ratio = 0.44
            bm = bmesh.new()
            bm.from_mesh(mesh)
            if obj.name == "ParkaBody" and "dyer" in out_name:
                # Carve deep Mignola-esque vertical & waist-cinch drapery folds into Dyer's parka
                for v in bm.verts:
                    ang = math.atan2(v.co.y, v.co.x)
                    hem_w = max(0.0, min(1.0, (0.98 - v.co.z) / 0.34))
                    chest_w = max(0.0, 1.0 - abs(v.co.z - 1.16) / 0.22)
                    pleat = math.sin(ang * 7.0 + v.co.z * 4.5) * 0.018 * hem_w
                    cinch = -0.014 * max(0.0, 1.0 - abs(v.co.z - 0.94) / 0.07)
                    crease = math.cos(ang * 5.0 - v.co.z * 6.0) * 0.011 * chest_w
                    rad = max(0.001, math.hypot(v.co.x, v.co.y))
                    delta_r = pleat + cinch + crease
                    v.co.x += (v.co.x / rad) * delta_r
                    v.co.y += (v.co.y / rad) * delta_r
                bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            for f in bm.faces:
                f.smooth = False
            bm.to_mesh(mesh)
            bm.free()
            mesh.update()


def _make_mat(name, rgba, roughness=0.9, metallic=0.0, emission=None, em_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission and em_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = emission
            bsdf.inputs["Emission Strength"].default_value = em_strength
    return mat


def _loft_rings(name, rings, mat, cap_bottom=True, cap_top=True, smooth=False):
    """Build a crisp lofted mesh from a list of vertex rings."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    vert_rings = []
    for ring in rings:
        vring = [bm.verts.new(Vector(p)) for p in ring]
        vert_rings.append(vring)
    n = len(vert_rings[0])
    for r in range(len(vert_rings) - 1):
        r0 = vert_rings[r]
        r1 = vert_rings[r + 1]
        for i in range(n):
            ni = (i + 1) % n
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    if cap_bottom and len(vert_rings[0]) >= 3:
        bm.faces.new(list(reversed(vert_rings[0])))
    if cap_top and len(vert_rings[-1]) >= 3:
        bm.faces.new(vert_rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = smooth
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def _add_faceted_box(name, center, size, mat, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    for p in obj.data.polygons:
        p.use_smooth = False
    obj.data.materials.append(mat)
    return obj


def _add_faceted_cyl(name, center, r1, r2, depth, verts, mat, rot=(0.0, 0.0, 0.0), smooth=False):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=center, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    for p in obj.data.polygons:
        p.use_smooth = smooth
    obj.data.materials.append(mat)
    return obj


def _make_ellipse_ring(cx, cy, cz, rx, ry, sides=8, pinch_front=0.0, flatten_back=0.0, z_slope=0.0, rot_z=0.0):
    pts = []
    cz_c, cz_s = math.cos(rot_z), math.sin(rot_z)
    for i in range(sides):
        ang = (i / sides) * math.tau
        ca = math.cos(ang)
        sa = math.sin(ang)
        px = ca * rx
        py = sa * ry
        if ca > 0.0 and pinch_front != 0.0:
            px += ca * ca * pinch_front
        if ca < 0.0 and flatten_back != 0.0:
            px *= (1.0 - flatten_back * (-ca))
        pz = cz + px * z_slope
        rx_p = px * cz_c - py * cz_s
        ry_p = px * cz_s + py * cz_c
        pts.append((cx + rx_p, cy + ry_p, pz))
    return pts


def _parent_to_pivot(pivot, objs):
    bpy.context.view_layer.update()
    inv = pivot.matrix_world.inverted()
    for o in objs:
        o.parent = pivot
        o.matrix_parent_inverse = inv


# ---------------------------------------------------------------------------
# v3.5.0 HERO PROF. DYER UPGRADE (Parka Folds, Rope Coil, Belt Lantern & Pick)
# ---------------------------------------------------------------------------
def upgrade_hero_dyer():
    """Upgrade Dyer with sharp Mignola parka folds, prominent rope coil, physical belt storm-lantern, and toggleable gleaming Ice Pick."""
    # Remove legacy always-visible tiny axe & small single rope loop
    for old_name in ("AxeShaft", "AxePick", "Rope"):
        old_obj = bpy.data.objects.get(old_name)
        if old_obj:
            bpy.data.objects.remove(old_obj, do_unlink=True)

    mat_parka = _make_mat("DyerParkaHero", (0.068, 0.088, 0.064, 1.0), 0.93, 0.0)
    mat_leather = _make_mat("DyerLeatherHero", (0.068, 0.040, 0.022, 1.0), 0.50, 0.05)
    mat_rope = _make_mat("MountaineeringRope", (0.36, 0.29, 0.19, 1.0), 0.92, 0.0)
    mat_brass = _make_mat("AntiqueBrassHero", (0.66, 0.46, 0.17, 1.0), 0.28, 0.94)
    mat_amber = _make_mat(
        "BeltLanternFlame",
        (1.0, 0.68, 0.24, 1.0),
        0.14,
        0.0,
        emission=(1.0, 0.58, 0.18, 1.0),
        em_strength=7.5,
    )
    mat_ash = _make_mat("IcePickAshWood", (0.16, 0.10, 0.055, 1.0), 0.80, 0.0)
    mat_steel = _make_mat(
        "GleamingPickSteel",
        (0.76, 0.84, 0.92, 1.0),
        0.16,
        0.96,
        emission=(0.38, 0.56, 0.72, 1.0),
        em_strength=0.35,
    )

    # 1. Crisp angular Mignola storm-placket lapel, cross-chest strap, & flared hem pleats
    _add_faceted_box("ParkaFold_Placket", (0.185, -0.03, 1.12), (0.036, 0.075, 0.44), mat_parka, rot=(0.0, 0.08, 0.0))
    for bz in (0.99, 1.11, 1.23, 1.34):
        _add_faceted_cyl(f"ParkaFold_Toggle_{int(bz*100)}", (0.205, -0.03, bz), 0.012, 0.010, 0.038, 5, mat_brass, rot=(math.pi * 0.5, 0.0, 0.0))
    _add_faceted_box("ParkaFold_CrossStrap", (0.01, -0.01, 1.16), (0.37, 0.40, 0.042), mat_leather, rot=(0.24, 0.08, -0.18))

    for idx, ang in enumerate((-1.95, -1.25, -0.55, 1.15, 2.25)):
        hx = math.cos(ang) * 0.215
        hy = math.sin(ang) * 0.215
        _add_faceted_cyl(
            f"ParkaFold_Pleat_{idx}",
            (hx, hy, 0.75),
            0.036,
            0.016,
            0.27,
            5,
            mat_parka,
            rot=(-math.sin(ang) * 0.14, math.cos(ang) * 0.14, ang),
        )

    # 2. Prominent Multi-Turn Backpack Mountaineering Rope Coil + Leather Cinch Straps
    for loop_idx in range(4):
        y_off = -0.145 - loop_idx * 0.020
        rx = 0.125 + (loop_idx % 2) * 0.008
        rz = 0.165 + (loop_idx % 2) * 0.008
        bpy.ops.mesh.primitive_torus_add(
            major_radius=1.0,
            minor_radius=0.14,
            major_segments=14,
            minor_segments=6,
            location=(-0.235, y_off, 1.185),
            rotation=(math.pi * 0.5, 0.10, 0.08),
        )
        tor = bpy.context.active_object
        tor.name = f"BackpackRope_Coil_{loop_idx}"
        tor.scale = (rx, rz, 0.15)
        for p in tor.data.polygons:
            p.use_smooth = False
        tor.data.materials.append(mat_rope)

    _add_faceted_box("BackpackRope_StrapTop", (-0.235, -0.175, 1.335), (0.045, 0.095, 0.035), mat_leather)
    _add_faceted_box("BackpackRope_StrapBot", (-0.235, -0.175, 1.030), (0.045, 0.095, 0.035), mat_leather)
    _add_faceted_cyl("BackpackRope_BrassRing", (-0.235, -0.220, 1.010), 0.026, 0.026, 0.012, 6, mat_brass)

    # 3. Physical Swinging Brass Belt Storm-Lantern meshes (grouped under Rig_BeltLantern in rig_explorer_joints)
    lx, ly, lz = -0.115, -0.235, 0.805
    _add_faceted_cyl("BeltLantern_Hook", (lx, ly + 0.02, lz + 0.115), 0.010, 0.008, 0.065, 5, mat_brass, rot=(0.25, 0.0, 0.0))
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.048,
        minor_radius=0.007,
        major_segments=10,
        minor_segments=5,
        location=(lx, ly, lz + 0.072),
        rotation=(math.pi * 0.5, 0.0, 0.0),
    )
    bail = bpy.context.active_object
    bail.name = "BeltLantern_Bail"
    for p in bail.data.polygons:
        p.use_smooth = False
    bail.data.materials.append(mat_brass)

    _add_faceted_cyl("BeltLantern_Vent", (lx, ly, lz + 0.078), 0.026, 0.016, 0.035, 6, mat_brass)
    _add_faceted_cyl("BeltLantern_Cap", (lx, ly, lz + 0.052), 0.058, 0.036, 0.028, 6, mat_brass)
    _add_faceted_cyl("BeltLantern_Core", (lx, ly, lz), 0.040, 0.036, 0.088, 6, mat_amber)
    _add_faceted_cyl("BeltLantern_Base", (lx, ly, lz - 0.054), 0.054, 0.060, 0.030, 6, mat_brass)
    for g_idx in range(4):
        ga = g_idx * (math.pi * 0.5) + math.pi * 0.25
        _add_faceted_cyl(
            f"BeltLantern_Cage_{g_idx}",
            (lx + math.cos(ga) * 0.048, ly + math.sin(ga) * 0.048, lz),
            0.005,
            0.005,
            0.095,
            4,
            mat_brass,
        )

    # 4. Toggleable Gleaming Tempered-Steel 1931 Ice Pick in Dyer's Right Hand (Mitten_Front ~ 0.244, -0.220, 0.786)
    hx, hy, hz = 0.244, -0.220, 0.786
    shaft_pitch = math.radians(66.0)  # Tilted briskly forward-and-up from right fist
    dir_x = math.sin(shaft_pitch)
    dir_z = math.cos(shaft_pitch)

    # Ash shaft + leather grip + bottom steel spike ferrule
    shaft_mid = (hx + dir_x * 0.20, hy, hz + dir_z * 0.20)
    _add_faceted_cyl("IcePick_Shaft", shaft_mid, 0.021, 0.019, 0.68, 6, mat_ash, rot=(0.0, shaft_pitch, 0.0))
    grip_mid = (hx + dir_x * 0.02, hy, hz + dir_z * 0.02)
    _add_faceted_cyl("IcePick_Grip", grip_mid, 0.025, 0.024, 0.19, 6, mat_leather, rot=(0.0, shaft_pitch, 0.0))
    butt_pos = (hx - dir_x * 0.17, hy, hz - dir_z * 0.17)
    _add_faceted_cyl("IcePick_Spike", butt_pos, 0.018, 0.003, 0.09, 5, mat_steel, rot=(0.0, shaft_pitch + math.pi, 0.0))

    # Forged steel head collar + gleaming curved pick spike + rear adze blade
    head_pos = Vector((hx + dir_x * 0.52, hy, hz + dir_z * 0.52))
    _add_faceted_box("IcePick_Collar", head_pos, (0.075, 0.052, 0.068), mat_steel, rot=(0.0, shaft_pitch, 0.0))

    perp = Vector((dir_z, 0.0, -dir_x)).normalized()  # Downward-forward strike vector
    shaft_v = Vector((dir_x, 0.0, dir_z)).normalized()
    blade_rings = []
    blade_profile = [
        (0.02,  0.00, 0.024, 0.018),
        (0.11, -0.01, 0.022, 0.015),
        (0.22, -0.05, 0.016, 0.011),
        (0.31, -0.11, 0.008, 0.006),
        (0.36, -0.16, 0.002, 0.002),
    ]
    for along_p, along_s, rw, rt in blade_profile:
        c = head_pos + perp * along_p + shaft_v * along_s
        ring = [
            (c.x - shaft_v.x * rw, c.y - rt, c.z - shaft_v.z * rw),
            (c.x + shaft_v.x * rw, c.y - rt * 0.4, c.z + shaft_v.z * rw),
            (c.x + shaft_v.x * rw, c.y + rt * 0.4, c.z + shaft_v.z * rw),
            (c.x - shaft_v.x * rw, c.y + rt, c.z - shaft_v.z * rw),
        ]
        blade_rings.append(ring)
    _loft_rings("IcePick_Blade", blade_rings, mat_steel)

    adze_pos = head_pos - perp * 0.085 + shaft_v * 0.01
    _add_faceted_box("IcePick_Adze", adze_pos, (0.12, 0.058, 0.022), mat_steel, rot=(0.0, shaft_pitch + math.pi * 0.5, 0.0))

    # 5. 1931 Folding Bellows Geological Camera & Brass Magnesium Flash Pan (parented to Rig_FieldCamera)
    cam_x, cam_y, cam_z = 0.21, -0.14, 1.12
    _add_faceted_box("FieldCamera_Case", (cam_x, cam_y, cam_z), (0.085, 0.135, 0.105), mat_leather)
    _add_faceted_box("FieldCamera_Bellows", (cam_x + 0.055, cam_y, cam_z), (0.065, 0.092, 0.075), mat_parka)
    _add_faceted_cyl("FieldCamera_Lens", (cam_x + 0.096, cam_y, cam_z), 0.028, 0.024, 0.032, 7, mat_brass, rot=(0.0, math.pi * 0.5, 0.0))
    _add_faceted_cyl("FieldCamera_FlashDish", (cam_x + 0.045, cam_y - 0.065, cam_z + 0.095), 0.052, 0.016, 0.028, 8, mat_steel, rot=(0.0, math.pi * 0.5, 0.0))


# ---------------------------------------------------------------------------
# v3.5.0 LIVING SHOGGOTH (Articulated Pseudopods & Tracking Crimson Eye-Clusters)
# ---------------------------------------------------------------------------
def build_living_shoggoth():
    """Re-sculpt Shoggoth with glossy ridged obsidian-tar core, 6 reaching pseudopod pivots, and 3 tracking crimson eye-clusters."""
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)

    mat_tar = _make_mat("WetTar", (0.012, 0.014, 0.018, 1.0), 0.14, 0.08)
    mat_crest = _make_mat("TarCrest", (0.024, 0.022, 0.030, 1.0), 0.20, 0.10)
    mat_socket = _make_mat("FleshSocket", (0.045, 0.010, 0.012, 1.0), 0.26, 0.04)
    mat_eye_red = _make_mat(
        "CrimsonEye",
        (0.88, 0.08, 0.05, 1.0),
        0.06,
        0.0,
        emission=(1.0, 0.16, 0.08, 1.0),
        em_strength=4.2,
    )
    mat_eye_amber = _make_mat(
        "PaleProtoplasmEye",
        (0.76, 0.42, 0.26, 1.0),
        0.08,
        0.0,
        emission=(0.88, 0.34, 0.16, 1.0),
        em_strength=1.8,
    )
    mat_pupil = _make_mat("ObsidianPupil", (0.004, 0.004, 0.006, 1.0), 0.04, 0.10)

    # 1. Surging Multi-Lobed Obsidian-Tar Core Body (grounded cleanly from z=0.0 to z=2.55)
    core_specs = [
        ( 0.00,  0.00, 0.04, 1.32, 1.08),
        ( 0.02, -0.04, 0.42, 1.44, 1.18),
        (-0.04, -0.08, 0.96, 1.30, 1.10),
        ( 0.05, -0.10, 1.52, 1.14, 0.98),
        (-0.02, -0.06, 2.04, 0.86, 0.76),
        ( 0.00,  0.00, 2.42, 0.44, 0.38),
    ]
    core_rings = []
    for r_idx, (cx, cy, cz, rx, ry) in enumerate(core_specs):
        pts = []
        sides = 14
        for i in range(sides):
            ang = (i / sides) * math.tau
            fold = 1.0 + 0.14 * math.sin(ang * 5.0 + r_idx * 0.8) + 0.07 * math.cos(ang * 3.0 - r_idx)
            pts.append((cx + math.cos(ang) * rx * fold, cy + math.sin(ang) * ry * fold, cz))
        core_rings.append(pts)
    _loft_rings("Shoggoth_CoreMass", core_rings, mat_tar, smooth=True)

    # Secondary surging shoulder/flank tar billows & dorsal spines for dramatic silhouette
    flank_lobes = [
        (-0.78, -0.14, 0.82, 0.74, 0.62, 0.68),
        ( 0.80, -0.12, 0.86, 0.72, 0.60, 0.70),
        (-0.54, -0.22, 1.66, 0.58, 0.52, 0.62),
        ( 0.56, -0.20, 1.62, 0.56, 0.50, 0.60),
        ( 0.00, -0.34, 0.64, 0.76, 0.58, 0.54),
    ]
    for idx, (lx, ly, lz, sx, sy, sz) in enumerate(flank_lobes):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=(lx, ly, lz))
        lb = bpy.context.active_object
        lb.name = f"Shoggoth_Lobe_{idx}"
        lb.scale = (sx, sy, sz)
        bm = bmesh.new()
        bm.from_mesh(lb.data)
        for v in bm.verts:
            w = math.sin(v.co.x * 5.1 + idx) * math.cos(v.co.z * 4.7 - v.co.y * 3.8)
            v.co += v.normal * (w * 0.14)
        for f in bm.faces:
            f.smooth = True
        bm.to_mesh(lb.data)
        bm.free()
        lb.data.materials.append(mat_tar if idx % 2 == 0 else mat_crest)

    # 2. Six Articulated Reaching Pseudopod Pivots (Rig_Pseudopod_0..5)
    # Left & Right, Upper & Lower + Sweeping Fore-Tentacles so it reaches toward Dyer in any direction or elevation!
    pseudopod_defs = [
        # (idx, base_pos, tip_offsets)
        (0, (-0.78, -0.22, 1.76), [(-0.45, -0.10, 0.24), (-0.98, -0.18, 0.52), (-1.45, -0.14, 0.78), (-1.78, -0.08, 0.64)]),
        (1, (-0.92, -0.28, 0.96), [(-0.52, -0.14, 0.08), (-1.08, -0.22, 0.20), (-1.58, -0.18, 0.36), (-1.88, -0.10, 0.22)]),
        (2, ( 0.78, -0.22, 1.76), [( 0.45, -0.10, 0.24), ( 0.98, -0.18, 0.52), ( 1.45, -0.14, 0.78), ( 1.78, -0.08, 0.64)]),
        (3, ( 0.92, -0.28, 0.96), [( 0.52, -0.14, 0.08), ( 1.08, -0.22, 0.20), ( 1.58, -0.18, 0.36), ( 1.88, -0.10, 0.22)]),
        (4, (-0.46, -0.52, 1.32), [(-0.36, -0.34, 0.16), (-0.76, -0.54, 0.38), (-1.12, -0.48, 0.62), (-1.32, -0.36, 0.84)]),
        (5, ( 0.46, -0.52, 1.32), [( 0.36, -0.34, 0.16), ( 0.76, -0.54, 0.38), ( 1.12, -0.48, 0.62), ( 1.32, -0.36, 0.84)]),
    ]
    radii_steps = [0.24, 0.18, 0.12, 0.065, 0.022]
    for p_idx, base, offs in pseudopod_defs:
        piv = bpy.data.objects.new(f"Rig_Pseudopod_{p_idx}", None)
        piv.location = base
        bpy.context.collection.objects.link(piv)

        pts = [base] + [(base[0] + ox, base[1] + oy, base[2] + oz) for (ox, oy, oz) in offs]
        arm_rings = []
        for s_i, (px, py, pz) in enumerate(pts):
            rad = radii_steps[s_i]
            arm_rings.append(_make_ellipse_ring(px, py, pz, rad, rad * 0.88, sides=7))
        arm_obj = _loft_rings(f"Pseudopod_Arm_{p_idx}", arm_rings, mat_tar, smooth=True)

        # Barbed tar claw-hook & sensory mini-eye near pseudopod joint
        mid_pt = pts[2]
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.055, location=(mid_pt[0], mid_pt[1] - 0.09, mid_pt[2]))
        peye = bpy.context.active_object
        peye.name = f"Pseudopod_Eye_{p_idx}"
        peye.data.materials.append(mat_eye_red)
        _parent_to_pivot(piv, [arm_obj, peye])

    # 3. Three Articulated Tracking Crimson Eye-Clusters (Rig_EyeCluster_0..2)
    # Facing -Y in Blender (+Z toward camera in Godot) so rotating Y (yaw) & X (pitch) aims eyes directly at Dyer!
    cluster_defs = [
        # (idx, pivot_pos, sub_eyes: [(dx, dy, dz, radius, is_crimson)])
        (0, ( 0.00, -0.78, 1.88), [
            ( 0.00, -0.22,  0.02, 0.125, True),
            (-0.18, -0.17, -0.09, 0.082, True),
            ( 0.18, -0.17, -0.07, 0.085, True),
            ( 0.02, -0.16,  0.17, 0.068, False),
        ]),
        (1, (-0.52, -0.80, 1.32), [
            (-0.04, -0.20,  0.00, 0.110, True),
            ( 0.13, -0.16,  0.09, 0.076, True),
            (-0.16, -0.14, -0.10, 0.070, False),
        ]),
        (2, ( 0.52, -0.80, 1.32), [
            ( 0.04, -0.20,  0.00, 0.110, True),
            (-0.13, -0.16,  0.09, 0.076, True),
            ( 0.16, -0.14, -0.10, 0.070, False),
        ]),
    ]
    for c_idx, c_pos, sub_eyes in cluster_defs:
        piv = bpy.data.objects.new(f"Rig_EyeCluster_{c_idx}", None)
        piv.location = c_pos
        bpy.context.collection.objects.link(piv)
        c_parts = []

        # Protruding fleshy tar stalk mound anchoring the eye-cluster
        stalk_rings = [
            _make_ellipse_ring(c_pos[0], c_pos[1] + 0.10, c_pos[2], 0.28, 0.18, sides=8),
            _make_ellipse_ring(c_pos[0], c_pos[1] - 0.08, c_pos[2], 0.24, 0.16, sides=8),
            _make_ellipse_ring(c_pos[0], c_pos[1] - 0.18, c_pos[2], 0.16, 0.12, sides=8),
        ]
        c_parts.append(_loft_rings(f"EyeCluster_Stalk_{c_idx}", stalk_rings, mat_crest, smooth=True))

        for e_i, (edx, edy, edz, er, is_crim) in enumerate(sub_eyes):
            ex, ey, ez = c_pos[0] + edx, c_pos[1] + edy, c_pos[2] + edz
            bpy.ops.mesh.primitive_torus_add(
                major_radius=er * 1.10,
                minor_radius=er * 0.36,
                major_segments=12,
                minor_segments=6,
                location=(ex, ey + 0.02, ez),
                rotation=(math.pi * 0.5, 0.0, 0.0),
            )
            rim = bpy.context.active_object
            rim.name = f"EyeCluster_Rim_{c_idx}_{e_i}"
            c_parts.append(rim)
            rim.data.materials.append(mat_socket)

            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=er, location=(ex, ey, ez))
            orb = bpy.context.active_object
            orb.name = f"EyeCluster_Orb_{c_idx}_{e_i}"
            for p in orb.data.polygons:
                p.use_smooth = True
            orb.data.materials.append(mat_eye_red if is_crim else mat_eye_amber)
            c_parts.append(orb)

            # Vertical predatory obsidian slit pupil
            _add_faceted_box(
                f"EyeCluster_Pupil_{c_idx}_{e_i}",
                (ex, ey - er * 0.88, ez),
                (er * 0.26, er * 0.24, er * 0.92),
                mat_pupil,
            )
            c_parts.append(bpy.context.active_object)

        _parent_to_pivot(piv, c_parts)

    # Ambient secondary body eyes studding the flanks so every angle gleams with crimson eyes
    flank_eyes = [
        (-0.98, -0.45, 1.48, 0.075),
        ( 0.98, -0.45, 1.48, 0.075),
        ( 0.00, -0.96, 0.82, 0.090),
        (-0.36, -0.68, 2.22, 0.068),
        ( 0.36, -0.68, 2.22, 0.068),
    ]
    for f_i, (fx, fy, fz, fr) in enumerate(flank_eyes):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=fr, location=(fx, fy, fz))
        fo = bpy.context.active_object
        fo.name = f"Shoggoth_FlankEye_{f_i}"
        fo.data.materials.append(mat_eye_red if f_i % 2 == 0 else mat_eye_amber)


# ---------------------------------------------------------------------------
# v3.5.0 1931 LANDMARKS (Wrecked Antarctic Ski-Plane & Elder City Skyline)
# ---------------------------------------------------------------------------
def _add_distant_elder_city_towers(y_dist=25.5, scale_mul=1.0):
    """Sculpt colossal five-sided Elder City cyclopean towers, stepped ziggurats, & broken sky-bridges behind the mountains."""
    mat_tower = _make_mat("ElderCity_Obsidian", (0.024, 0.032, 0.044, 1.0), 0.88, 0.08)
    mat_slit = _make_mat(
        "ElderCity_Slit",
        (0.14, 0.36, 0.44, 1.0),
        0.45,
        0.0,
        emission=(0.20, 0.56, 0.68, 1.0),
        em_strength=0.65,
    )

    # (x, y, base_r, height, tiers)
    towers = [
        (-13.8, y_dist + 2.5, 2.1 * scale_mul, 16.8 * scale_mul, 3),
        ( -6.4, y_dist + 1.2, 2.5 * scale_mul, 20.5 * scale_mul, 4),
        (  0.4, y_dist + 3.2, 2.9 * scale_mul, 23.2 * scale_mul, 4),
        (  6.8, y_dist + 1.5, 2.4 * scale_mul, 19.4 * scale_mul, 3),
        ( 13.6, y_dist + 2.8, 2.0 * scale_mul, 16.2 * scale_mul, 3),
    ]
    for t_idx, (tx, ty, br, th, tiers) in enumerate(towers):
        rings = []
        for k in range(tiers + 1):
            frac = k / tiers
            z0 = -1.5 + frac * th * 0.82
            rad = br * (1.0 - frac * 0.56)
            rings.append(_make_ellipse_ring(tx, ty, z0, rad, rad * 0.88, sides=5, rot_z=t_idx * 0.35))
            if k < tiers:
                z1 = -1.5 + (frac + 0.84 / tiers) * th * 0.82
                rings.append(_make_ellipse_ring(tx, ty, z1, rad * 0.92, rad * 0.82, sides=5, rot_z=t_idx * 0.35))
        # Five-pointed crown spire
        rings.append(_make_ellipse_ring(tx, ty, th, br * 0.06, br * 0.06, sides=5, rot_z=t_idx * 0.35))
        _loft_rings(f"ElderCity_Tower_{t_idx}", rings, mat_tower)

        # Vertical recessed cyclopean slit on central megastructures
        if t_idx in (1, 2, 3):
            _add_faceted_box(
                f"ElderCity_Slit_{t_idx}",
                (tx, ty - br * 0.72, th * 0.58),
                (0.16 * scale_mul, 0.14 * scale_mul, th * 0.22),
                mat_slit,
            )

    # Broken high cyclopean sky-bridge viaduct spans linking the monolithic spires
    for b_idx, (x0, x1, bz) in enumerate(((-6.2, -0.4, 13.6 * scale_mul), (0.8, 6.5, 12.4 * scale_mul))):
        mid_x = (x0 + x1) * 0.5
        span = abs(x1 - x0)
        _add_faceted_box(
            f"ElderCity_BridgeL_{b_idx}",
            (x0 + span * 0.20, y_dist + 2.0, bz),
            (span * 0.36, 0.75 * scale_mul, 0.65 * scale_mul),
            mat_tower,
            rot=(0.0, -0.08, 0.0),
        )
        _add_faceted_box(
            f"ElderCity_BridgeR_{b_idx}",
            (x1 - span * 0.18, y_dist + 2.0, bz - 0.25),
            (span * 0.32, 0.75 * scale_mul, 0.62 * scale_mul),
            mat_tower,
            rot=(0.0, 0.11, 0.0),
        )


def _apply_box_uv(obj, scale=0.85):
    """Assign clean cubic/box-projected UVs to any mesh so procedural image textures map without stretching."""
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv_layer = me.uv_layers.active.data
    for poly in me.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                u, w = v.x * scale, v.y * scale
            elif ax >= ay:
                u, w = v.y * scale, v.z * scale
            else:
                u, w = v.x * scale, v.z * scale
            uv_layer[li].uv = (u, w)


def _make_textured_mat(name, tex_pair, rough=0.72, metal=0.0, normal_strength=0.65):
    """Create a Principled BSDF material wired to a packed (albedo, normal) image pair."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    albedo, normal = tex_pair
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = albedo
    nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    if normal is not None:
        nn = nt.nodes.new("ShaderNodeTexImage")
        nn.image = normal
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = normal_strength
        nt.links.new(nn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def _tex_corrugated_duralumin(name="skiplane_duralumin", size=512, seed=71):
    """1931 polar corrugated duralumin skin: crisp ribs, riveted seams, and dark frost/oil streaks."""
    yy, xx = np.mgrid[0:size, 0:size]
    # Corrugated metal ribs along U + riveted panel seams along V
    ribs = np.sin(xx * math.tau * 36.0 / size) * 0.5 + 0.5
    seam_v = ((yy % (size // 4)) < 3).astype(float)
    seam_u = ((xx % (size // 2)) < 2).astype(float)
    seams = np.clip(seam_v + seam_u * 0.7, 0.0, 1.0)
    rivet_y = ((yy % (size // 4)) >= 5) & ((yy % (size // 4)) <= 8)
    rivet_x = (xx % 16) < 3
    rivets = (rivet_y & rivet_x).astype(float)
    weather = nk._fbm(size, seed, octaves=4, base=4)
    streaks = nk._tile_noise(size, 32, seed + 13)[:, :1].repeat(size, axis=1)
    h = np.clip(ribs * 0.42 + weather * 0.34 + streaks * 0.14 - seams * 0.48 + rivets * 0.22, 0.0, 1.0)
    # Cool steel-slate aluminum (sRGB) that never washes out into white under snow lighting
    rgb = nk._tint(h, (0.20, 0.24, 0.29), (0.50, 0.56, 0.62))
    # Subtle dark oil grime along panel seams
    rgb = rgb * (1.0 - seams[..., None] * 0.38)
    return nk._save_image(name, rgb), nk._save_image(name + "_n", nk._normal_from_height(h, 2.2), True)


def _tex_weathered_crimson(name="skiplane_crimson", size=512, seed=83):
    """Deep Miskatonic oxblood-crimson expedition paint with chipped metal edges & polar frost wear (zero pastel pink)."""
    yy, xx = np.mgrid[0:size, 0:size]
    ribs = np.sin(xx * math.tau * 36.0 / size) * 0.5 + 0.5
    weather = nk._fbm(size, seed, octaves=4, base=6)
    chips = (nk._fbm(size, seed + 19, octaves=3, base=12) > 0.76).astype(float)
    seam_v = ((yy % (size // 4)) < 3).astype(float)
    h = np.clip(ribs * 0.38 + weather * 0.42 - seam_v * 0.45 + chips * 0.12, 0.0, 1.0)
    # Rich dark oxblood-crimson (stays deep red even under strong polar fill light)
    rgb = nk._tint(h, (0.14, 0.028, 0.024), (0.34, 0.068, 0.056))
    # Chipped paint exposes brushed aluminum steel underneath
    metal_col = np.array([0.36, 0.40, 0.45])[None, None, :]
    rgb = rgb * (1.0 - chips[..., None] * 0.65) + metal_col * (chips[..., None] * 0.65)
    rgb = rgb * (1.0 - seam_v[..., None] * 0.40)
    return nk._save_image(name, rgb), nk._save_image(name + "_n", nk._normal_from_height(h, 1.9), True)


def _tex_polar_canvas(name="camp_polar_canvas", size=512, seed=97):
    """Heavy stitched 1931 polar expedition tent canvas with broad creases and snow-dusted lower hem."""
    yy, xx = np.mgrid[0:size, 0:size]
    weave = (np.sin(xx * math.tau * 48.0 / size) * np.sin(yy * math.tau * 48.0 / size)) * 0.5 + 0.5
    folds = nk._fbm(size, seed, octaves=4, base=4)
    seam = ((xx % (size // 4)) < 3).astype(float)
    h = np.clip(weave * 0.18 + folds * 0.68 - seam * 0.35 + 0.08, 0.0, 1.0)
    rgb = nk._tint(h, (0.32, 0.27, 0.20), (0.58, 0.52, 0.42))
    rgb = rgb * (1.0 - seam[..., None] * 0.26)
    return nk._save_image(name, rgb), nk._save_image(name + "_n", nk._normal_from_height(h, 1.35), True)


def _tex_expedition_crate(name="camp_crate_wood", size=512, seed=109):
    """Slatted pine expedition supply crate planks with dark gaps and stencil weathering."""
    yy, xx = np.mgrid[0:size, 0:size]
    plank_h = size // 6
    plank_idx = yy // plank_h
    gap = ((yy % plank_h) < 4).astype(float)
    rng = np.random.default_rng(seed)
    plank_var = rng.uniform(0.84, 1.12, size=8)[plank_idx % 8]
    grain = np.sin((yy * 0.42 + nk._fbm(size, seed, 3, 4) * 9.0)) * 0.5 + 0.5
    grit = nk._fbm(size, seed + 11, 3, 12)
    h = np.clip((grain * 0.45 + grit * 0.35 + 0.15) * plank_var - gap * 0.72, 0.0, 1.0)
    rgb = nk._tint(h, (0.16, 0.105, 0.062), (0.38, 0.265, 0.165))
    rgb = rgb * (1.0 - gap[..., None] * 0.65)
    return nk._save_image(name, rgb), nk._save_image(name + "_n", nk._normal_from_height(h, 2.3), True)


def _upgrade_camp_tent_and_crates(mat_canvas, mat_crate, mat_iron, mat_wood_dark):
    """Upgrade camp.blend's flat canvas cone tent and grey cubes into detailed 1931 polar expedition props."""
    tent_obj = bpy.data.objects.get("Cone.005")
    if tent_obj and tent_obj.type == "MESH":
        tent_obj.data.materials.clear()
        tent_obj.data.materials.append(mat_canvas)
        _apply_box_uv(tent_obj, scale=0.65)
        tx, ty, tz = tent_obj.location.x, tent_obj.location.y, tent_obj.location.z
        # Apex timber finial pole protruding cleanly from tent peak
        pole = _add_faceted_cyl("CampTent_ApexPole", (tx, ty, tz + 1.38), 0.055, 0.040, 0.46, 6, mat_wood_dark)
        _apply_box_uv(pole, 1.0)
        # Stitched timber entrance A-frame posts flanking the tent doorway
        for side_i, sx in enumerate((-0.44, 0.44)):
            post = _add_faceted_cyl(
                f"CampTent_DoorPost_{side_i}",
                (tx + sx * 0.78, ty - 1.18, 0.76),
                0.048,
                0.044,
                1.56,
                6,
                mat_wood_dark,
                rot=(0.14, sx * 0.46, 0.0),
            )
            _apply_box_uv(post, 1.0)
        # Tensioned guy-ropes & iron snow stakes anchoring the polar tent against katabatic wind
        rope_anchors = [
            ((tx - 1.45, ty - 0.35, 1.18), (tx - 2.65, ty - 0.65, 0.05)),
            ((tx + 1.45, ty - 0.35, 1.18), (tx + 2.55, ty - 0.55, 0.05)),
            ((tx - 1.25, ty + 0.95, 1.22), (tx - 2.35, ty + 1.55, 0.05)),
            ((tx + 1.25, ty + 0.95, 1.22), (tx + 2.35, ty + 1.55, 0.05)),
        ]
        for r_i, (p0, p1) in enumerate(rope_anchors):
            v0, v1 = Vector(p0), Vector(p1)
            mid = (v0 + v1) * 0.5
            diff = v1 - v0
            length = diff.length
            quat = Vector((0, 0, 1)).rotation_difference(diff.normalized())
            eul = quat.to_euler()
            _add_faceted_cyl(
                f"CampTent_GuyRope_{r_i}",
                tuple(mid),
                0.016,
                0.016,
                length,
                4,
                mat_iron,
                rot=(eul.x, eul.y, eul.z),
            )
            _add_faceted_cyl(
                f"CampTent_Stake_{r_i}",
                (p1[0], p1[1], 0.14),
                0.032,
                0.022,
                0.34,
                5,
                mat_wood_dark,
                rot=(0.0, 0.18 if r_i % 2 == 0 else -0.18, 0.0),
            )

    # Upgrade the three camp supply crates (Cube, Cube.001, Cube.002) with timber planks + framed slats + iron straps
    for c_idx, cname in enumerate(("Cube", "Cube.001", "Cube.002")):
        cobj = bpy.data.objects.get(cname)
        if not cobj or cobj.type != "MESH":
            continue
        cobj.data.materials.clear()
        cobj.data.materials.append(mat_crate)
        _apply_box_uv(cobj, scale=1.2)
        cx, cy, cz = cobj.location.x, cobj.location.y, cobj.location.z
        dx, dy, dz = cobj.dimensions.x, cobj.dimensions.y, cobj.dimensions.z
        # Outer timber edge frame battens (top/bottom rails + corner posts + diagonal brace)
        rail_t = 0.065
        for z_sgn in (-1.0, 1.0):
            rz = cz + z_sgn * (dz * 0.5 - rail_t * 0.45)
            b1 = _add_faceted_box(f"CampCrate_RailY_{c_idx}_{int(z_sgn+1)}", (cx, cy - dy * 0.5 - 0.012, rz), (dx + 0.04, rail_t, rail_t), mat_wood_dark)
            _apply_box_uv(b1, 1.2)
            b2 = _add_faceted_box(f"CampCrate_RailX_{c_idx}_{int(z_sgn+1)}", (cx + dx * 0.5 + 0.012, cy, rz), (rail_t, dy + 0.04, rail_t), mat_wood_dark)
            _apply_box_uv(b2, 1.2)
        for x_sgn in (-1.0, 1.0):
            rx = cx + x_sgn * (dx * 0.5 - rail_t * 0.45)
            p1 = _add_faceted_box(f"CampCrate_PostF_{c_idx}_{int(x_sgn+1)}", (rx, cy - dy * 0.5 - 0.012, cz), (rail_t, rail_t, dz + 0.02), mat_wood_dark)
            _apply_box_uv(p1, 1.2)
        # Diagonal front plank brace
        diag_len = math.hypot(dx - rail_t * 1.4, dz - rail_t * 1.4)
        diag_ang = math.atan2(dz - rail_t * 1.4, dx - rail_t * 1.4)
        d_brace = _add_faceted_box(
            f"CampCrate_Diag_{c_idx}",
            (cx, cy - dy * 0.5 - 0.015, cz),
            (diag_len, 0.045, 0.062),
            mat_wood_dark,
            rot=(0.0, -diag_ang if c_idx % 2 == 0 else diag_ang, 0.0),
        )
        _apply_box_uv(d_brace, 1.2)
        # Riveted dark iron strapping bands around the crate
        for s_sgn in (-0.28, 0.28):
            _add_faceted_box(
                f"CampCrate_IronStrap_{c_idx}_{int((s_sgn + 1) * 10)}",
                (cx + dx * s_sgn, cy, cz),
                (0.045, dy + 0.055, dz + 0.055),
                mat_iron,
            )


def upgrade_camp_landmarks():
    """Rebuild Lake's Camp with a detailed 1931 polar ski-plane wreck, weathered timber crates, stitched tent, and distant Elder City towers."""
    mat_alu = _make_textured_mat("SkiPlane_Duralumin", _tex_corrugated_duralumin(), rough=0.46, metal=0.68, normal_strength=0.72)
    mat_stripe = _make_textured_mat("SkiPlane_MiskatonicRed", _tex_weathered_crimson(), rough=0.62, metal=0.14, normal_strength=0.58)
    mat_dark_metal = _make_mat("SkiPlane_EngineIron", (0.048, 0.054, 0.062, 1.0), 0.44, 0.86)
    mat_brass_trim = _make_mat("SkiPlane_BrassFrame", (0.34, 0.23, 0.09, 1.0), 0.36, 0.82)
    mat_glass = _make_mat("SkiPlane_CockpitGlass", (0.032, 0.058, 0.078, 1.0), 0.16, 0.28)
    mat_wood = _make_textured_mat(
        "SkiPlane_HickorySki",
        nk.tex_wood("skiplane_hickory", (0.14, 0.09, 0.055), (0.32, 0.21, 0.12), size=512, seed=43, grain=28.0),
        rough=0.78,
        metal=0.0,
        normal_strength=0.60,
    )
    mat_snow = _make_mat("SkiPlane_SnowDrift", (0.58, 0.66, 0.74, 1.0), 0.90, 0.0)
    mat_canvas = _make_textured_mat("CampTent_Canvas", _tex_polar_canvas(), rough=0.92, metal=0.0, normal_strength=0.55)
    mat_crate = _make_textured_mat("CampCrate_Timber", _tex_expedition_crate(), rough=0.84, metal=0.0, normal_strength=0.75)
    mat_wood_dark = _make_textured_mat(
        "CampCrate_Battens",
        nk.tex_wood("camp_battens", (0.09, 0.06, 0.035), (0.20, 0.135, 0.08), size=256, seed=67, grain=22.0),
        rough=0.86,
        metal=0.0,
        normal_strength=0.55,
    )

    # Upgrade existing camp.blend tent & supply crates so zero flat untextured cubes remain in view
    _upgrade_camp_tent_and_crates(mat_canvas, mat_crate, mat_dark_metal, mat_wood_dark)

    # Position the 1931 polar monoplane wreck in the open snow clearing so nose/radial engine, cabin windows,
    # airfoil wing, and tail fin form an unobstructed hero silhouette behind Dyer and the camp tent.
    piv = bpy.data.objects.new("SkiPlane_WreckRoot", None)
    piv.location = (2.25, 3.85, 0.74)
    piv.rotation_euler = (math.radians(11.0), math.radians(-11.0), math.radians(-16.0))
    bpy.context.collection.objects.link(piv)
    parts = []

    # 1. Rounded-top Corrugated 1931 Polar Monoplane Fuselage (8-point cross-section, Fairchild 71 / Fokker Universal)
    fuse_specs = [
        (-2.55, 0.0, 0.06, 0.44, 0.44),  # engine firewall
        (-1.80, 0.0, 0.10, 0.64, 0.68),  # cockpit forward
        (-0.85, 0.0, 0.14, 0.76, 0.84),  # cabin forward
        ( 0.65, 0.0, 0.14, 0.70, 0.78),  # cabin aft
        ( 2.25, 0.0, 0.18, 0.42, 0.50),  # aft tail boom
        ( 3.65, 0.0, 0.24, 0.17, 0.26),  # empennage post
    ]
    fuse_rings = []
    for fx, fy, fz, ry, rz in fuse_specs:
        ring = [
            (fx, fy - ry * 0.82, fz - rz * 0.76),
            (fx, fy - ry * 1.02, fz - rz * 0.18),
            (fx, fy - ry * 1.02, fz + rz * 0.48),
            (fx, fy - ry * 0.62, fz + rz * 0.96),
            (fx, fy + ry * 0.62, fz + rz * 0.96),
            (fx, fy + ry * 1.02, fz + rz * 0.48),
            (fx, fy + ry * 1.02, fz - rz * 0.18),
            (fx, fy + ry * 0.82, fz - rz * 0.76),
        ]
        fuse_rings.append(ring)
    fuse_obj = _loft_rings("SkiPlane_Fuselage", fuse_rings, mat_alu)
    _apply_box_uv(fuse_obj, 0.55)
    parts.append(fuse_obj)

    # Flush weathered Miskatonic oxblood-crimson cheatline & aft identification band (follows fuselage taper!)
    band_rings = []
    for fx, ry, rz in ((0.45, 0.73, 0.20), (1.35, 0.61, 0.17), (1.95, 0.50, 0.15)):
        band_rings.append([
            (fx, -ry * 1.03, 0.02 - rz),
            (fx, -ry * 1.04, 0.14 + rz),
            (fx,  ry * 1.04, 0.14 + rz),
            (fx,  ry * 1.03, 0.02 - rz),
        ])
    band_obj = _loft_rings("SkiPlane_Stripe", band_rings, mat_stripe)
    _apply_box_uv(band_obj, 0.6)
    parts.append(band_obj)

    # Framed 3-pane cockpit windshield with dark brass/steel mullions
    cockpit_gl = _add_faceted_box("SkiPlane_Cockpit", (-1.38, 0.0, 0.62), (0.86, 1.12, 0.44), mat_glass, rot=(0.0, 0.30, 0.0))
    parts.append(cockpit_gl)
    for m_i, my in enumerate((-0.44, -0.14, 0.14, 0.44)):
        parts.append(_add_faceted_box(
            f"SkiPlane_WindshieldMullion_{m_i}",
            (-1.44, my, 0.66),
            (0.06, 0.045, 0.50),
            mat_dark_metal,
            rot=(0.0, 0.32, 0.0),
        ))

    # Three recessed framed polar cabin windows along BOTH flanks of the fuselage
    for side_tag, sy in (("Front", -0.74), ("Back", 0.74)):
        for w_i, wx in enumerate((-0.52, 0.12, 0.74)):
            taper_y = sy * (1.0 - max(0.0, wx) * 0.10)
            parts.append(_add_faceted_box(
                f"SkiPlane_CabinWinFrame_{side_tag}_{w_i}",
                (wx, taper_y, 0.36),
                (0.42, 0.07, 0.34),
                mat_brass_trim,
            ))
            parts.append(_add_faceted_box(
                f"SkiPlane_CabinWin_{side_tag}_{w_i}",
                (wx, taper_y + (-0.018 if sy < 0 else 0.018), 0.36),
                (0.34, 0.06, 0.25),
                mat_glass,
            ))

    # 2. Detailed 9-Cylinder Wright Whirlwind Radial Engine + Exhaust Collector Ring + Bent 3-Blade Prop
    parts.append(_add_faceted_cyl("SkiPlane_EngineCore", (-2.72, 0.0, 0.06), 0.36, 0.34, 0.42, 10, mat_dark_metal, rot=(0.0, math.pi * 0.5, 0.0)))
    parts.append(_add_faceted_cyl("SkiPlane_CowlingRing", (-2.54, 0.0, 0.06), 0.48, 0.46, 0.24, 12, mat_stripe, rot=(0.0, math.pi * 0.5, 0.0)))
    for c_i in range(9):
        ca = c_i * (math.tau / 9.0) + 0.15
        cy = math.cos(ca) * 0.42
        cz = 0.06 + math.sin(ca) * 0.42
        parts.append(_add_faceted_cyl(
            f"SkiPlane_RadialCyl_{c_i}",
            (-2.74, cy, cz),
            0.095,
            0.082,
            0.34,
            6,
            mat_dark_metal,
            rot=(math.pi * 0.5 - ca, 0.0, 0.0),
        ))
        # Valve rocker cap
        parts.append(_add_faceted_box(
            f"SkiPlane_RockerCap_{c_i}",
            (-2.74, math.cos(ca) * 0.58, 0.06 + math.sin(ca) * 0.58),
            (0.11, 0.09, 0.08),
            mat_alu,
            rot=(ca, 0.0, 0.0),
        ))
    # Twin exhaust stack pipes sweeping aft from the radial manifold
    for ex_i, ey in enumerate((-0.44, 0.44)):
        parts.append(_add_faceted_cyl(
            f"SkiPlane_ExhaustPipe_{ex_i}",
            (-2.05, ey * 1.18, -0.18),
            0.055,
            0.048,
            1.28,
            6,
            mat_dark_metal,
            rot=(0.0, math.pi * 0.48, 0.0),
        ))
    parts.append(_add_faceted_cyl("SkiPlane_Spinner", (-3.02, 0.0, 0.06), 0.14, 0.04, 0.28, 8, mat_alu, rot=(0.0, -math.pi * 0.5, 0.0)))
    for b_i in range(3):
        ba = b_i * (math.tau / 3.0) + 0.42
        by = math.cos(ba) * 0.58
        bz = 0.06 + math.sin(ba) * 0.58
        bend = 0.36 if b_i == 2 else (0.14 if b_i == 1 else 0.04)
        parts.append(_add_faceted_box(
            f"SkiPlane_PropBlade_{b_i}",
            (-3.06 + bend * 0.22, by, bz),
            (0.045, 1.16, 0.14),
            mat_dark_metal,
            rot=(ba, bend, 0.0),
        ))

    # 3. Lofted Airfoil High Braced Antarctic Wing with Structural Ribs, Oxblood Wingtips & V-Struts
    wing_y_stations = (-3.95, -2.95, -1.60, 0.0, 1.60, 2.95, 3.65)
    wing_rings = []
    for wy in wing_y_stations:
        taper = 1.0 - (abs(wy) / 4.4) * 0.22
        chord = 1.64 * taper
        thick = 0.22 * taper
        cx_w = -0.38 + abs(wy) * 0.04
        cz_w = 1.02 + wy * 0.035  # subtle canted dihedral/impact tilt
        wing_rings.append([
            (cx_w - chord * 0.52, wy, cz_w - thick * 0.12),  # leading edge nose
            (cx_w - chord * 0.24, wy, cz_w + thick * 0.55),  # upper camber peak
            (cx_w + chord * 0.16, wy, cz_w + thick * 0.36),  # upper aft
            (cx_w + chord * 0.52, wy, cz_w - thick * 0.04),  # trailing edge
            (cx_w + chord * 0.12, wy, cz_w - thick * 0.32),  # lower aft
            (cx_w - chord * 0.26, wy, cz_w - thick * 0.36),  # lower forward
        ])
    wing_obj = _loft_rings("SkiPlane_WingMain", wing_rings, mat_alu)
    _apply_box_uv(wing_obj, 0.50)
    parts.append(wing_obj)

    # Flush dark weathered oxblood-crimson wingtip panels (no chunky neon slab!)
    for tip_tag, y0, y1 in (("Port", -3.98, -3.12), ("Stbd", 3.00, 3.68)):
        t_rings = []
        for wy in (y0, y1):
            taper = 1.0 - (abs(wy) / 4.4) * 0.22
            chord = 1.66 * taper
            thick = 0.24 * taper
            cx_w = -0.38 + abs(wy) * 0.04
            cz_w = 1.02 + wy * 0.035
            t_rings.append([
                (cx_w - chord * 0.52, wy, cz_w - thick * 0.12),
                (cx_w - chord * 0.24, wy, cz_w + thick * 0.56),
                (cx_w + chord * 0.16, wy, cz_w + thick * 0.37),
                (cx_w + chord * 0.52, wy, cz_w - thick * 0.04),
                (cx_w + chord * 0.12, wy, cz_w - thick * 0.33),
                (cx_w - chord * 0.26, wy, cz_w - thick * 0.37),
            ])
        tip_obj = _loft_rings(f"SkiPlane_WingTipRed_{tip_tag}", t_rings, mat_stripe)
        _apply_box_uv(tip_obj, 0.55)
        parts.append(tip_obj)

    # Dual steel V-struts under both wing roots
    for s_sgn in (-1.0, 1.0):
        for dx_s, tag_s in ((-0.42, "F"), (0.34, "A")):
            parts.append(_add_faceted_cyl(
                f"SkiPlane_Strut_{int(s_sgn + 2)}_{tag_s}",
                (-0.35 + dx_s, s_sgn * 1.48, 0.42),
                0.042,
                0.038,
                1.82,
                5,
                mat_dark_metal,
                rot=(s_sgn * 0.72, dx_s * 0.22, 0.0),
            ))

    # 4. Shaped Vertical Tail Fin & Rudder + Braced Horizontal Stabilizer
    tail_rings = [
        [(2.55, -0.07, 0.32), (3.78, -0.06, 0.26), (3.78, 0.06, 0.26), (2.55, 0.07, 0.32)],
        [(2.92, -0.055, 1.08), (3.84, -0.05, 1.02), (3.84, 0.05, 1.02), (2.92, 0.055, 1.08)],
        [(3.28, -0.04, 1.72), (3.78, -0.035, 1.62), (3.78, 0.035, 1.62), (3.28, 0.04, 1.72)],
    ]
    tail_obj = _loft_rings("SkiPlane_TailFin", tail_rings, mat_alu)
    _apply_box_uv(tail_obj, 0.65)
    parts.append(tail_obj)
    rudder_stripe = _add_faceted_box("SkiPlane_RudderStripe", (3.68, 0.0, 0.98), (0.28, 0.115, 1.16), mat_stripe)
    _apply_box_uv(rudder_stripe, 0.65)
    parts.append(rudder_stripe)
    hstab = _add_faceted_box("SkiPlane_HorizStab", (3.38, 0.0, 0.38), (0.78, 2.55, 0.095), mat_alu)
    _apply_box_uv(hstab, 0.55)
    parts.append(hstab)

    # 5. Planked Hickory & Steel Polar Landing Skis + Tripod Struts
    for k_i, ky in enumerate((-0.94, 0.94)):
        ski = _add_faceted_box(f"SkiPlane_Ski_{k_i}", (-0.52, ky, -0.78), (2.55, 0.34, 0.095), mat_wood, rot=(0.0, -0.14, 0.0))
        _apply_box_uv(ski, 0.9)
        parts.append(ski)
        # Upturned polar ski toe tip
        ski_tip = _add_faceted_box(f"SkiPlane_SkiTip_{k_i}", (-1.82, ky, -0.82), (0.42, 0.33, 0.085), mat_wood, rot=(0.0, 0.42, 0.0))
        _apply_box_uv(ski_tip, 0.9)
        parts.append(ski_tip)
        parts.append(_add_faceted_cyl(f"SkiPlane_GearLeg_{k_i}", (-0.52, ky * 0.66, -0.34), 0.052, 0.048, 0.98, 6, mat_dark_metal, rot=(ky * 0.36, 0.0, 0.0)))
        parts.append(_add_faceted_cyl(f"SkiPlane_GearBrace_{k_i}", (-0.98, ky * 0.62, -0.44), 0.036, 0.036, 1.12, 5, mat_dark_metal, rot=(ky * 0.28, 0.48, 0.0)))

    bpy.context.view_layer.update()
    for p in parts:
        p.parent = piv

    # Sculpted wind-carved snowbank drift piled around the nose & starboard ski
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=(1.1, 4.4, 0.02))
    drift = bpy.context.active_object
    drift.name = "SkiPlane_NoseSnowbank"
    drift.scale = (2.1, 1.5, 0.62)
    for poly in drift.data.polygons:
        poly.use_smooth = False
    drift.data.materials.append(mat_snow)

    # Colossal distant Elder City cyclopean towers rising behind the Camp's Black Mountains
    _add_distant_elder_city_towers(y_dist=28.5, scale_mul=1.12)


def upgrade_glacier_landmarks():
    """Add colossal distant Elder City five-sided cyclopean towers & sky-bridges silhouetted behind the glacier peaks."""
    _add_distant_elder_city_towers(y_dist=18.5, scale_mul=0.92)


def build_sculpted_penguin():
    """Replace primitive egg penguin with an angular, hunched 6-foot blind albino penguin with articulated joints."""
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)

    mat_plumage = _make_mat("AlbinoPlumage", (0.56, 0.57, 0.54, 1.0), 0.94, 0.0)
    mat_mantle = _make_mat("AlbinoBack", (0.34, 0.37, 0.39, 1.0), 0.92, 0.0)
    mat_beak = _make_mat("PaleBeak", (0.48, 0.41, 0.31, 1.0), 0.72, 0.04)
    mat_socket = _make_mat("EyeSocket", (0.015, 0.018, 0.022, 1.0), 0.92, 0.0)
    mat_blind = _make_mat("BlindMilkyEye", (0.68, 0.72, 0.70, 1.0), 0.25, 0.0)
    mat_feet = _make_mat("PaleFeet", (0.32, 0.27, 0.23, 1.0), 0.88, 0.0)

    torso_specs = [
        (-0.28, 0.0, 0.24, 0.24, 0.22, 0.02, 0.10, -0.18),
        (-0.08, 0.0, 0.44, 0.40, 0.35, 0.06, 0.05, -0.08),
        ( 0.02, 0.0, 0.76, 0.46, 0.39, 0.12, 0.06,  0.00),
        ( 0.06, 0.0, 1.12, 0.48, 0.40, 0.16, 0.08,  0.08),
        ( 0.00, 0.0, 1.48, 0.43, 0.37, 0.08, 0.14,  0.16),
        ( 0.08, 0.0, 1.72, 0.28, 0.25, 0.04, 0.10,  0.12),
    ]
    torso_rings = [_make_ellipse_ring(*s[:5], sides=8, pinch_front=s[5], flatten_back=s[6], z_slope=s[7]) for s in torso_specs]
    _loft_rings("Penguin_Torso", torso_rings, mat_plumage)

    mantle_specs = [
        (-0.34, 0.0, 0.22, 0.20, 0.20, -0.06, 0.0, -0.22),
        (-0.20, 0.0, 0.56, 0.32, 0.34, -0.10, 0.0, -0.08),
        (-0.14, 0.0, 1.02, 0.34, 0.38, -0.12, 0.0,  0.04),
        (-0.16, 0.0, 1.48, 0.33, 0.36, -0.08, 0.0,  0.14),
        (-0.02, 0.0, 1.74, 0.23, 0.25, -0.04, 0.0,  0.10),
    ]
    mantle_rings = [_make_ellipse_ring(*s[:5], sides=8, pinch_front=s[5], flatten_back=s[6], z_slope=s[7]) for s in mantle_specs]
    _loft_rings("Penguin_Mantle", mantle_rings, mat_mantle)

    tail_rings = [
        _make_ellipse_ring(-0.24, 0.0, 0.34, 0.18, 0.16, sides=6),
        _make_ellipse_ring(-0.44, 0.0, 0.18, 0.12, 0.11, sides=6),
        _make_ellipse_ring(-0.56, 0.0, 0.08, 0.05, 0.04, sides=6),
    ]
    _loft_rings("Penguin_Tail", tail_rings, mat_mantle)

    rig_head = bpy.data.objects.new("Rig_Head", None)
    rig_head.location = (0.08, 0.0, 1.68)
    bpy.context.collection.objects.link(rig_head)
    head_parts = []

    neck_rings = [
        _make_ellipse_ring(0.08, 0.0, 1.66, 0.24, 0.22, sides=8),
        _make_ellipse_ring(0.18, 0.0, 1.86, 0.20, 0.19, sides=8, z_slope=0.14),
        _make_ellipse_ring(0.24, 0.0, 2.02, 0.26, 0.23, sides=8, pinch_front=0.06, z_slope=0.10),
        _make_ellipse_ring(0.20, 0.0, 2.22, 0.25, 0.22, sides=8, pinch_front=0.08, flatten_back=0.18),
        _make_ellipse_ring(0.16, 0.0, 2.34, 0.15, 0.14, sides=8),
    ]
    head_parts.append(_loft_rings("Penguin_Skull", neck_rings, mat_plumage))

    brow_rings = [
        _make_ellipse_ring(0.32, 0.0, 2.16, 0.18, 0.25, sides=6),
        _make_ellipse_ring(0.36, 0.0, 2.23, 0.15, 0.23, sides=6),
    ]
    head_parts.append(_loft_rings("Penguin_Brow", brow_rings, mat_mantle))

    for side, sy in (("Front", -0.17), ("Back", 0.17)):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.065, location=(0.35, sy, 2.11))
        sock = bpy.context.active_object
        sock.name = f"EyeSocket_{side}"
        sock.scale = (0.9, 0.65, 0.85)
        sock.data.materials.append(mat_socket)
        head_parts.append(sock)

        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.032, location=(0.38, sy * 1.06, 2.11))
        orb = bpy.context.active_object
        orb.name = f"BlindEye_{side}"
        orb.data.materials.append(mat_blind)
        head_parts.append(orb)

    beak_u_rings = [
        _make_ellipse_ring(0.42, 0.0, 2.09, 0.08, 0.10, sides=5),
        _make_ellipse_ring(0.66, 0.0, 2.06, 0.055, 0.065, sides=5),
        _make_ellipse_ring(0.86, 0.0, 1.98, 0.025, 0.032, sides=5),
        _make_ellipse_ring(0.94, 0.0, 1.88, 0.008, 0.010, sides=5),
    ]
    head_parts.append(_loft_rings("Beak_Upper", beak_u_rings, mat_beak))

    beak_l_rings = [
        _make_ellipse_ring(0.40, 0.0, 1.98, 0.06, 0.08, sides=5),
        _make_ellipse_ring(0.62, 0.0, 1.93, 0.04, 0.05, sides=5),
        _make_ellipse_ring(0.78, 0.0, 1.89, 0.015, 0.018, sides=5),
    ]
    head_parts.append(_loft_rings("Beak_Lower", beak_l_rings, mat_beak))
    _parent_to_pivot(rig_head, head_parts)

    for side, sy in (("Front", -0.36), ("Back", 0.36)):
        sgn = -1.0 if sy < 0 else 1.0
        piv = bpy.data.objects.new(f"Rig_Flipper{side}", None)
        piv.location = (0.04, sy, 1.44)
        bpy.context.collection.objects.link(piv)
        fl_rings = [
            _make_ellipse_ring( 0.04, sy,             1.44, 0.14, 0.06, sides=6),
            _make_ellipse_ring(-0.04, sy + sgn * 0.12, 1.12, 0.16, 0.045, sides=6),
            _make_ellipse_ring(-0.14, sy + sgn * 0.16, 0.78, 0.12, 0.032, sides=6),
            _make_ellipse_ring(-0.26, sy + sgn * 0.14, 0.48, 0.05, 0.016, sides=6),
        ]
        fl_obj = _loft_rings(f"Flipper_{side}", fl_rings, mat_mantle)
        _parent_to_pivot(piv, [fl_obj])

    for side, sy, sx in (("Front", -0.20, 0.06), ("Back", 0.20, -0.06)):
        piv = bpy.data.objects.new(f"Rig_Foot{side}", None)
        piv.location = (sx, sy, 0.36)
        bpy.context.collection.objects.link(piv)
        parts = []
        leg_rings = [
            _make_ellipse_ring(sx, sy, 0.36, 0.12, 0.11, sides=6),
            _make_ellipse_ring(sx + 0.03, sy, 0.10, 0.09, 0.09, sides=6),
        ]
        parts.append(_loft_rings(f"Ankle_{side}", leg_rings, mat_feet))

        for ti, (tx, ty) in enumerate(((0.34, -0.10), (0.38, 0.0), (0.34, 0.10))):
            toe_rings = [
                _make_ellipse_ring(sx + 0.04, sy + ty * 0.3, 0.07, 0.05, 0.045, sides=5),
                _make_ellipse_ring(sx + tx * 0.6, sy + ty * 0.75, 0.045, 0.04, 0.035, sides=5),
                _make_ellipse_ring(sx + tx, sy + ty, 0.025, 0.02, 0.018, sides=5),
            ]
            parts.append(_loft_rings(f"Toe_{side}_{ti}", toe_rings, mat_feet))
        web_rings = [
            _make_ellipse_ring(sx + 0.16, sy, 0.025, 0.14, 0.13, sides=6),
            _make_ellipse_ring(sx + 0.16, sy, 0.055, 0.12, 0.11, sides=6),
        ]
        parts.append(_loft_rings(f"Web_{side}", web_rings, mat_feet))
        _parent_to_pivot(piv, parts)


def rig_explorer_joints(out_name, origin_offset):
    """Group named explorer meshes under clean anatomical Empty joint pivots for Godot 4 procedural articulation."""
    dx, dy, dz = origin_offset
    is_danforth = "danforth" in out_name
    is_dyer = "dyer" in out_name

    def _mk(name, loc):
        e = bpy.data.objects.new(name, None)
        e.location = (loc[0] + dx, loc[1] + dy, loc[2] + dz)
        bpy.context.collection.objects.link(e)
        return e

    rig_hip_f = _mk("Rig_HipFront", (0.0, -0.07, 0.78))
    rig_hip_b = _mk("Rig_HipBack", (0.0, 0.07, 0.78))
    rig_arm_f = _mk("Rig_ArmFront", (0.05, -0.20, 1.36))
    rig_arm_b = _mk("Rig_ArmBack", (0.05, 0.20, 1.36))
    rig_head = _mk("Rig_Head", (0.08, 0.0, 1.48))
    rig_lantern = _mk("Rig_Lantern", (0.44, -0.22, 0.89)) if is_danforth else None
    rig_belt_lantern = _mk("Rig_BeltLantern", (-0.115, -0.215, 0.925)) if is_dyer else None
    rig_ice_pick = _mk("Rig_IcePick", (0.244, -0.220, 0.786)) if is_dyer else None
    rig_field_cam = _mk("Rig_FieldCamera", (0.210, -0.140, 1.120)) if is_dyer else None

    buckets = {
        "hip_f": [],
        "hip_b": [],
        "arm_f": [],
        "arm_b": [],
        "head": [],
        "lantern": [],
        "belt_lantern": [],
        "ice_pick": [],
        "field_cam": [],
    }

    for obj in list(bpy.data.objects):
        if obj.type != "MESH":
            continue
        n = obj.name
        if n in ("Leg_Front", "BootCuff_Front", "BootSole_Front", "BootVamp_Front"):
            buckets["hip_f"].append(obj)
        elif n in ("Leg_Back", "BootCuff_Back", "BootSole_Back", "BootVamp_Back"):
            buckets["hip_b"].append(obj)
        elif is_danforth and n in ("Bail", "LBase", "LCap", "LCore"):
            buckets["lantern"].append(obj)
        elif is_dyer and n.startswith("BeltLantern_"):
            buckets["belt_lantern"].append(obj)
        elif is_dyer and n.startswith("IcePick_"):
            buckets["ice_pick"].append(obj)
        elif is_dyer and n.startswith("FieldCamera_"):
            buckets["field_cam"].append(obj)
        elif n in ("Arm_Front", "ShoulderCap_Front", "Cuff_Front", "Mitten_Front", "AxePick", "AxeShaft"):
            buckets["arm_f"].append(obj)
        elif n in ("Arm_Back", "ShoulderCap_Back", "Cuff_Back", "Mitten_Back"):
            buckets["arm_b"].append(obj)
        elif n in ("Face", "Hood", "LampHousing", "LampLens", "CapCrown", "CapBrim", "EarF") or n.startswith(("Fur_", "GGlass_", "GRim_")):
            buckets["head"].append(obj)

    _parent_to_pivot(rig_hip_f, buckets["hip_f"])
    _parent_to_pivot(rig_hip_b, buckets["hip_b"])
    _parent_to_pivot(rig_arm_f, buckets["arm_f"])
    _parent_to_pivot(rig_arm_b, buckets["arm_b"])
    _parent_to_pivot(rig_head, buckets["head"])
    if rig_lantern:
        _parent_to_pivot(rig_lantern, buckets["lantern"])
        _parent_to_pivot(rig_arm_f, [rig_lantern])
    if rig_belt_lantern:
        _parent_to_pivot(rig_belt_lantern, buckets["belt_lantern"])
    if rig_ice_pick:
        _parent_to_pivot(rig_ice_pick, buckets["ice_pick"])
        _parent_to_pivot(rig_arm_f, [rig_ice_pick])
    if rig_field_cam:
        _parent_to_pivot(rig_field_cam, buckets["field_cam"])


def upgrade_elder_thing():
    """Add ribbed fan-wing struts and equatorial grasping cilia arms to the Awakened Elder Thing."""
    mat_rib = _make_mat("ElderWingStrut", (0.08, 0.14, 0.15, 1.0), 0.72, 0.08)
    mat_cilia = _make_mat(
        "ElderPrismaticCilia",
        (0.14, 0.30, 0.34, 1.0),
        0.52,
        0.10,
        emission=(0.18, 0.56, 0.64, 1.0),
        em_strength=0.65,
    )
    for obj in list(bpy.data.objects):
        if obj.type == "CURVE":
            bpy.ops.object.select_all(action="DESELECT")
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.convert(target="MESH")

    for side_tag, sgn in (("L", -1.0), ("R", 1.0)):
        for r_i, pitch in enumerate((-0.38, -0.05, 0.30)):
            wx = sgn * 0.84
            wz = 1.62 + r_i * 0.34
            _add_faceted_cyl(
                f"ElderWingRib_{side_tag}_{r_i}",
                (wx, 0.10, wz),
                0.032,
                0.012,
                0.98,
                5,
                mat_rib,
                rot=(0.0, sgn * (math.pi * 0.48 + pitch), 0.0),
            )
        for c_i, cz in enumerate((1.38, 1.66)):
            c_rings = [
                _make_ellipse_ring(sgn * 0.42, -0.18, cz, 0.055, 0.050, sides=5),
                _make_ellipse_ring(sgn * 0.74, -0.34, cz - 0.06, 0.038, 0.035, sides=5),
                _make_ellipse_ring(sgn * 0.98, -0.44, cz + 0.08, 0.020, 0.018, sides=5),
            ]
            _loft_rings(f"ElderCilia_{side_tag}_{c_i}", c_rings, mat_cilia)


def rig_elder_thing_joints(origin_offset):
    """Group Elder Thing wings, 5-pointed star head, and lower tentacles under articulated pivots for flight & Shoggoth clashes."""
    dx, dy, dz = origin_offset

    def _mk(name, loc):
        e = bpy.data.objects.new(name, None)
        e.location = (loc[0] + dx, loc[1] + dy, loc[2] + dz)
        bpy.context.collection.objects.link(e)
        return e

    rig_wing_l = _mk("Rig_WingLeft", (-0.36, 0.08, 1.92))
    rig_wing_r = _mk("Rig_WingRight", (0.36, 0.08, 1.92))
    rig_head = _mk("Rig_HeadStar", (0.0, 0.0, 2.48))
    rig_tent = _mk("Rig_Tentacles", (0.0, 0.0, 0.72))

    wing_l, wing_r, head_b, tent_b = [], [], [], []
    for obj in list(bpy.data.objects):
        if obj.type != "MESH":
            continue
        n = obj.name
        if n in ("Cone.005", "Cone.006") or n.startswith("ElderWingRib_L_"):
            wing_l.append(obj)
        elif n in ("Cone.007", "Cone.008") or n.startswith("ElderWingRib_R_"):
            wing_r.append(obj)
        elif n in ("Cone", "Cone.001", "Cone.002", "Cone.003", "Cone.004", "Sphere.006", "Sphere.007", "Sphere.008", "Sphere.009", "Sphere.010", "Sphere.011"):
            head_b.append(obj)
        elif n.startswith("ElderFoot_"):
            tent_b.append(obj)

    _parent_to_pivot(rig_wing_l, wing_l)
    _parent_to_pivot(rig_wing_r, wing_r)
    _parent_to_pivot(rig_head, head_b)
    _parent_to_pivot(rig_tent, tent_b)


def upgrade_sea_biome():
    """Replace the flat cyan horizon bar (Cube.001) with jagged cyclopean sea-stacks, distant arches, & broken thermal glow."""
    for obj in list(bpy.data.objects):
        if obj.type != "MESH":
            continue
        mats = [m.name for m in obj.data.materials if m]
        if "SeaMistGlow" in mats or obj.name == "Cube.001":
            bpy.data.objects.remove(obj, do_unlink=True)

    mat_stack = _make_mat("SeaBasaltStack", (0.022, 0.034, 0.044, 1.0), 0.90, 0.05)
    mat_glow = _make_mat(
        "SeaVentMist",
        (0.08, 0.34, 0.40, 1.0),
        0.85,
        0.0,
        emission=(0.14, 0.56, 0.64, 1.0),
        em_strength=0.95,
    )

    stacks = [
        (-13.5, 16.5, 8.2, 2.2, 1.8),
        ( -8.2, 21.0, 10.5, 2.8, 2.2),
        ( -2.8, 15.0, 5.4, 1.6, 1.4),
        (  3.4, 20.5, 9.6, 2.6, 2.0),
        (  9.5, 16.0, 7.2, 2.0, 1.7),
        ( 14.5, 22.0, 11.2, 3.0, 2.4),
    ]
    for idx, (sx, sy, sh, rx, ry) in enumerate(stacks):
        rings = [
            _make_ellipse_ring(sx, sy, -0.4, rx, ry, sides=5),
            _make_ellipse_ring(sx + (idx % 2 - 0.5) * 0.5, sy, sh * 0.45, rx * 0.72, ry * 0.68, sides=5),
            _make_ellipse_ring(sx - (idx % 2 - 0.5) * 0.4, sy, sh * 0.82, rx * 0.36, ry * 0.32, sides=5),
            _make_ellipse_ring(sx, sy, sh, rx * 0.08, ry * 0.08, sides=5),
        ]
        _loft_rings(f"SeaStack_{idx}", rings, mat_stack)

    arch_rings = [
        _make_ellipse_ring(-8.5, 19.5, 4.4, 0.7, 0.8, sides=5),
        _make_ellipse_ring(-3.0, 19.5, 5.1, 0.6, 0.7, sides=5),
        _make_ellipse_ring( 3.2, 19.5, 4.3, 0.7, 0.8, sides=5),
    ]
    _loft_rings("SeaViaductSpan", arch_rings, mat_stack)

    vents = [
        (-10.8, 23.5, 3.8, 0.75),
        ( -5.2, 24.5, 4.4, 1.05),
        (  0.6, 23.0, 3.6, 0.68),
        (  6.4, 24.8, 4.8, 0.95),
        ( 12.2, 23.8, 3.5, 0.72),
    ]
    for idx, (vx, vy, vw, vh) in enumerate(vents):
        rings = [
            _make_ellipse_ring(vx, vy, -0.25, vw, 0.9, sides=6),
            _make_ellipse_ring(vx, vy, vh * 0.55, vw * 0.68, 0.6, sides=6),
            _make_ellipse_ring(vx, vy, vh, vw * 0.24, 0.25, sides=6),
        ]
        _loft_rings(f"ThermalMist_{idx}", rings, mat_glow)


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
    # Exclude extended weapons/pseudopods/wings from X/Y origin centering so spine stays at X=0!
    core_meshes = [
        o for o in bpy.data.objects
        if o.type == "MESH" and not o.name.startswith(("IcePick_", "BeltLantern_", "BackpackRope_", "FieldCamera_", "Pseudopod_", "ElderWingRib_", "ElderCilia_", "Cone.005", "Cone.006", "Cone.007", "Cone.008"))
    ]
    all_meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not all_meshes:
        return (0.0, 0.0, 0.0)
    ref_meshes = core_meshes if core_meshes else all_meshes
    min_x, max_x = 1e9, -1e9
    min_y, max_y = 1e9, -1e9
    min_z = 1e9
    for o in ref_meshes:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            min_x = min(min_x, w.x); max_x = max(max_x, w.x)
            min_y = min(min_y, w.y); max_y = max(max_y, w.y)
    for o in all_meshes:
        if o.name.startswith(("IcePick_", "BeltLantern_", "FieldCamera_", "Pseudopod_")):
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            min_z = min(min_z, w.z)
    if min_z > 1e8:
        min_z = 0.0
    dx = -(min_x + max_x) * 0.5
    dy = -(min_y + max_y) * 0.5
    dz = 0.0 if "elder_thing" in out_name else -min_z
    for o in bpy.data.objects:
        if o.parent is None:
            o.location.x += dx
            o.location.y += dy
            o.location.z += dz
    return (dx, dy, dz)


def export_all():
    targets = []
    if "--" in sys.argv:
        targets = [a.strip() for a in sys.argv[sys.argv.index("--") + 1:] if a.strip()]
    for src_name, out_name, is_env in EXPORT_MAP:
        if targets and not any(t in out_name or t in src_name for t in targets):
            continue
        src_path = os.path.join(SCENES_DIR, src_name)
        if not os.path.exists(src_path):
            print(f"[SKIP] Missing {src_path}")
            continue
        bpy.ops.wm.open_mainfile(filepath=src_path)
        if "penguin" in out_name:
            build_sculpted_penguin()
        elif "shoggoth" in out_name:
            build_living_shoggoth()
        else:
            apply_gritty_materials(out_name)
            strip_non_mesh_objects(is_env)
            if "char_dyer" in out_name:
                upgrade_hero_dyer()
            elif "elder_thing" in out_name:
                upgrade_elder_thing()
            elif "env_camp" in out_name:
                upgrade_camp_landmarks()
            elif "env_glacier" in out_name:
                upgrade_glacier_landmarks()
            elif "env_sea" in out_name:
                upgrade_sea_biome()
            sharpen_geometry(out_name, is_env)
        if not is_env:
            offset = normalize_character_origin(out_name)
            if "char_" in out_name:
                rig_explorer_joints(out_name, offset)
            elif "elder_thing" in out_name:
                rig_elder_thing_joints(offset)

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
