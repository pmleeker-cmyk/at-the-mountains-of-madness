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


def _loft_rings(name, rings, mat, cap_bottom=True, cap_top=True):
    """Build a crisp flat-shaded angular lofted mesh from a list of (center, rx, ry, z_tilt) or vertex rings."""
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
        f.smooth = False
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def _make_ellipse_ring(cx, cy, cz, rx, ry, sides=8, pinch_front=0.0, flatten_back=0.0, z_slope=0.0):
    pts = []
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
        pts.append((cx + px, cy + py, pz))
    return pts


def _parent_to_pivot(pivot, objs):
    bpy.context.view_layer.update()
    inv = pivot.matrix_world.inverted()
    for o in objs:
        o.parent = pivot
        o.matrix_parent_inverse = inv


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

    # 1. Hunched, forward-leaning muscular torso with keeled sternum & tail counterweight
    torso_specs = [
        (-0.28, 0.0, 0.24, 0.24, 0.22, 0.02, 0.10, -0.18),  # low tail/rump base
        (-0.08, 0.0, 0.44, 0.40, 0.35, 0.06, 0.05, -0.08),  # broad heavy hips
        ( 0.02, 0.0, 0.76, 0.46, 0.39, 0.12, 0.06,  0.00),  # lower belly / chest
        ( 0.06, 0.0, 1.12, 0.48, 0.40, 0.16, 0.08,  0.08),  # protruding keeled sternum
        ( 0.00, 0.0, 1.48, 0.43, 0.37, 0.08, 0.14,  0.16),  # hunched upper shoulders
        ( 0.08, 0.0, 1.72, 0.28, 0.25, 0.04, 0.10,  0.12),  # thick hunched neck base
    ]
    torso_rings = [_make_ellipse_ring(*s[:5], sides=8, pinch_front=s[5], flatten_back=s[6], z_slope=s[7]) for s in torso_specs]
    _loft_rings("Penguin_Torso", torso_rings, mat_plumage)

    # Angular dark-ash dorsal mantle draped over the hunched spine & shoulders
    mantle_specs = [
        (-0.34, 0.0, 0.22, 0.20, 0.20, -0.06, 0.0, -0.22),
        (-0.20, 0.0, 0.56, 0.32, 0.34, -0.10, 0.0, -0.08),
        (-0.14, 0.0, 1.02, 0.34, 0.38, -0.12, 0.0,  0.04),
        (-0.16, 0.0, 1.48, 0.33, 0.36, -0.08, 0.0,  0.14),
        (-0.02, 0.0, 1.74, 0.23, 0.25, -0.04, 0.0,  0.10),
    ]
    mantle_rings = [_make_ellipse_ring(*s[:5], sides=8, pinch_front=s[5], flatten_back=s[6], z_slope=s[7]) for s in mantle_specs]
    _loft_rings("Penguin_Mantle", mantle_rings, mat_mantle)

    # Stiff angular tail-brace pointing down-back
    tail_rings = [
        _make_ellipse_ring(-0.24, 0.0, 0.34, 0.18, 0.16, sides=6),
        _make_ellipse_ring(-0.44, 0.0, 0.18, 0.12, 0.11, sides=6),
        _make_ellipse_ring(-0.56, 0.0, 0.08, 0.05, 0.04, sides=6),
    ]
    _loft_rings("Penguin_Tail", tail_rings, mat_mantle)

    # 2. Articulated Head & Craned Neck (Rig_Head)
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

    # Heavy bony brow ridge over sunken eyeless sockets
    brow_rings = [
        _make_ellipse_ring(0.32, 0.0, 2.16, 0.18, 0.25, sides=6),
        _make_ellipse_ring(0.36, 0.0, 2.23, 0.15, 0.23, sides=6),
    ]
    head_parts.append(_loft_rings("Penguin_Brow", brow_rings, mat_mantle))

    # Recessed black hollow sockets + tiny vestigial blind milky eyes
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

    # Wicked two-part hooked prehistoric beak (slightly open in a silent shriek)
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

    # 3. Articulated Swept-Back Angular Flippers (Rig_FlipperFront, Rig_FlipperBack)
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

    # 4. Articulated Heavy Legs & Splayed Three-Toed Webbed Feet (Rig_FootFront, Rig_FootBack)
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

        # Three forward-splayed webbed toes
        for ti, (tx, ty) in enumerate(((0.34, -0.10), (0.38, 0.0), (0.34, 0.10))):
            toe_rings = [
                _make_ellipse_ring(sx + 0.04, sy + ty * 0.3, 0.07, 0.05, 0.045, sides=5),
                _make_ellipse_ring(sx + tx * 0.6, sy + ty * 0.75, 0.045, 0.04, 0.035, sides=5),
                _make_ellipse_ring(sx + tx, sy + ty, 0.025, 0.02, 0.018, sides=5),
            ]
            parts.append(_loft_rings(f"Toe_{side}_{ti}", toe_rings, mat_feet))
        # Flat webbing wedge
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
    rig_lantern = None
    if is_danforth:
        rig_lantern = _mk("Rig_Lantern", (0.44, -0.22, 0.89))

    buckets = {
        "hip_f": [],
        "hip_b": [],
        "arm_f": [],
        "arm_b": [],
        "head": [],
        "lantern": [],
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

    # Distant jagged obsidian sea-stacks rising out of the subterranean ocean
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

    # Broken sunken cyclopean viaduct span connecting mid sea-stacks
    arch_rings = [
        _make_ellipse_ring(-8.5, 19.5, 4.4, 0.7, 0.8, sides=5),
        _make_ellipse_ring(-3.0, 19.5, 5.1, 0.6, 0.7, sides=5),
        _make_ellipse_ring( 3.2, 19.5, 4.3, 0.7, 0.8, sides=5),
    ]
    _loft_rings("SeaViaductSpan", arch_rings, mat_stack)

    # Irregular low-slung phosphorescent reef-vent mist mounds (broken behind stacks — no flat laser bar!)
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
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        return (0.0, 0.0, 0.0)
    min_x, max_x = 1e9, -1e9
    min_y, max_y = 1e9, -1e9
    min_z = 1e9
    for o in meshes:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            min_x = min(min_x, w.x); max_x = max(max_x, w.x)
            min_y = min(min_y, w.y); max_y = max(max_y, w.y)
            min_z = min(min_z, w.z)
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
    for src_name, out_name, is_env in EXPORT_MAP:
        src_path = os.path.join(SCENES_DIR, src_name)
        if not os.path.exists(src_path):
            print(f"[SKIP] Missing {src_path}")
            continue
        bpy.ops.wm.open_mainfile(filepath=src_path)
        if "penguin" in out_name:
            build_sculpted_penguin()
        else:
            apply_gritty_materials(out_name)
            strip_non_mesh_objects(is_env)
            if "env_sea" in out_name:
                upgrade_sea_biome()
            sharpen_geometry(out_name, is_env)
        if not is_env:
            offset = normalize_character_origin(out_name)
            if "char_" in out_name:
                rig_explorer_joints(out_name, offset)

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
