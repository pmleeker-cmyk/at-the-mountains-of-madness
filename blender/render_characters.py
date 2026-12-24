"""
Blender 4.0 Cycles Character Pipeline v2 — Prof. Dyer & Danforth
----------------------------------------------------------------
Seamless, organic, zero-ball-joint 1930s Antarctic researchers:
- Continuous lofted heavy parka mesh (collar -> shoulders -> belted waist ->
  flared mid-thigh hem) with cloth wrinkle displacement & upward snow frost
- Continuous curved trouser legs & coat sleeves (smooth Bézier tubes from
  exact posed Hip->Knee->Ankle and Shoulder->Elbow->Wrist coordinates —
  zero mannequin spheres, zero waist separation!)
- 44-tuft shaggy fur hood trim (Dyer) & sheepskin ushanka + collar (Danforth)
- Twin brass glacier goggles, strapped headlamp, ice axe, strapped frame pack
- Gravity-hanging glowing brass storm lantern for Danforth
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT_RENDERS = os.path.join(ROOT, "renders")
OUT_SCENES = os.path.join(ROOT, "scenes")
os.makedirs(OUT_RENDERS, exist_ok=True)
os.makedirs(OUT_SCENES, exist_ok=True)


def reset_char_scene(w=360, h=440, samples=52):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.025
    sc.cycles.max_bounces = 6
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.film_transparent = True

    sc.view_settings.view_transform = "Filmic"
    try:
        sc.view_settings.look = "Filmic - High Contrast"
    except Exception:
        pass
    sc.view_settings.exposure = 0.20

    world = bpy.data.worlds.new("CharWorld")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.025, 0.036, 0.048, 1.0)
        bg.inputs["Strength"].default_value = 0.45

    cam_d = bpy.data.cameras.new("CharCam")
    cam_d.type = "PERSP"
    cam_d.lens = 75.0
    cam = bpy.data.objects.new("CharCam", cam_d)
    bpy.context.collection.objects.link(cam)
    loc = Vector((0.82, -5.65, 1.02))
    target = Vector((0.02, 0.0, 0.92))
    cam.location = loc
    cam.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam

    def light(name, kind, lloc, tgt, energy, col, size=1.4):
        ld = bpy.data.lights.new(name, type=kind)
        ld.energy = energy
        ld.color = col
        if kind == "AREA":
            ld.size = size
        elif kind == "POINT":
            ld.shadow_soft_size = size
        lo = bpy.data.objects.new(name, ld)
        bpy.context.collection.objects.link(lo)
        lo.location = Vector(lloc)
        if tgt is not None:
            lo.rotation_euler = (Vector(tgt) - Vector(lloc)).to_track_quat("-Z", "Y").to_euler()
        return lo

    # Moody gritty 3-point polar lighting (deep fabric folds, crisp frost rim!)
    light("KeyCold", "AREA", (2.6, -3.5, 3.8), (0, 0, 0.95), 360, (0.76, 0.88, 1.0), 1.6)
    light("RimBack", "AREA", (-3.2, 1.6, 3.1), (0, 0, 1.0), 620, (0.86, 0.93, 1.0), 1.1)
    light("FillWarm", "AREA", (1.4, -3.8, 0.3), (0, 0, 0.85), 75, (0.85, 0.56, 0.34), 2.0)
    return sc


def make_frost_cloth_mat(name, base_col, frost_strength=0.45, weave_scale=46.0, roughness=0.92):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    n_fold = nt.nodes.new("ShaderNodeTexNoise")
    n_fold.inputs["Scale"].default_value = 7.5
    n_fold.inputs["Detail"].default_value = 10.0
    n_fold.inputs["Roughness"].default_value = 0.72
    nt.links.new(tc.outputs["Object"], n_fold.inputs["Vector"])

    n_weave = nt.nodes.new("ShaderNodeTexNoise")
    n_weave.inputs["Scale"].default_value = weave_scale
    n_weave.inputs["Detail"].default_value = 8.0
    nt.links.new(tc.outputs["Object"], n_weave.inputs["Vector"])

    cloth_ramp = nt.nodes.new("ShaderNodeValToRGB")
    cloth_ramp.color_ramp.elements[0].position = 0.25
    cloth_ramp.color_ramp.elements[0].color = (base_col[0]*0.42, base_col[1]*0.42, base_col[2]*0.42, 1.0)
    cloth_ramp.color_ramp.elements[1].position = 0.78
    cloth_ramp.color_ramp.elements[1].color = (base_col[0]*1.32, base_col[1]*1.32, base_col[2]*1.32, 1.0)
    nt.links.new(n_fold.outputs["Fac"], cloth_ramp.inputs["Fac"])

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geom.outputs["Normal"], sep.inputs["Vector"])

    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    nt.links.new(sep.outputs["Z"], mul.inputs[0])
    nt.links.new(n_fold.outputs["Fac"], mul.inputs[1])

    fr = nt.nodes.new("ShaderNodeValToRGB")
    fr.color_ramp.elements[0].position = max(0.10, 0.58 - frost_strength * 0.44)
    fr.color_ramp.elements[0].color = (0, 0, 0, 1)
    fr.color_ramp.elements[1].position = 0.76
    fr.color_ramp.elements[1].color = (1, 1, 1, 1)
    nt.links.new(mul.outputs["Value"], fr.inputs["Fac"])

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(fr.outputs["Color"], mix.inputs["Factor"])
    nt.links.new(cloth_ramp.outputs["Color"], mix.inputs[6])
    mix.inputs[7].default_value = (0.68, 0.75, 0.80, 1.0)
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])

    bsdf.inputs["Roughness"].default_value = roughness
    b1 = nt.nodes.new("ShaderNodeBump")
    b1.inputs["Strength"].default_value = 0.65
    b1.inputs["Distance"].default_value = 0.028
    nt.links.new(n_fold.outputs["Fac"], b1.inputs["Height"])

    b2 = nt.nodes.new("ShaderNodeBump")
    b2.inputs["Strength"].default_value = 0.38
    b2.inputs["Distance"].default_value = 0.008
    nt.links.new(n_weave.outputs["Fac"], b2.inputs["Height"])
    nt.links.new(b1.outputs["Normal"], b2.inputs["Normal"])
    nt.links.new(b2.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_metal_mat(name, col, roughness=0.28, metallic=0.92, emission=None, em_str=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*col, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def set_smooth(obj):
    if obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = True


def add_disp(obj, strength=0.02, scale=0.45, subdiv=1):
    if subdiv > 0:
        s = obj.modifiers.new("Sub", type="SUBSURF")
        s.levels = subdiv
        s.render_levels = subdiv
    tex = bpy.data.textures.new("DispTex", type="CLOUDS")
    tex.noise_scale = scale
    tex.noise_depth = 4
    d = obj.modifiers.new("Disp", type="DISPLACE")
    d.texture = tex
    d.strength = strength


def add_smooth_limb(name, pts, radii, mat, disp=0.015):
    """Build ONE seamless, continuous curved cloth limb mesh (zero ball joints!)."""
    cd = bpy.data.curves.new(name, type="CURVE")
    cd.dimensions = "3D"
    cd.bevel_depth = 1.0
    cd.bevel_resolution = 6
    cd.resolution_u = 10
    cd.use_fill_caps = True
    sp = cd.splines.new("BEZIER")
    sp.bezier_points.add(len(pts) - 1)
    for i, (p, r) in enumerate(zip(pts, radii)):
        bp = sp.bezier_points[i]
        bp.co = Vector(p)
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
        bp.radius = r
    o = bpy.data.objects.new(name, cd)
    bpy.context.collection.objects.link(o)
    # Convert curve to mesh so cloth displacement wrinkles deform the limb organically!
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.convert(target="MESH")
    o = bpy.context.active_object
    o.select_set(False)
    if disp > 0:
        add_disp(o, strength=disp, scale=0.38, subdiv=1)
    set_smooth(o)
    o.data.materials.append(mat)
    return o


def build_lofted_parka(name, rings, mat, disp=0.024):
    """Build ONE single continuous sculpted winter parka from flared hem -> belted waist -> broad shoulders -> collar."""
    bm = bmesh.new()
    segs = 22
    ring_verts = []
    for cx, cy, cz, rx, ry, lean_a in rings:
        ca, sa = math.cos(lean_a), math.sin(lean_a)
        vs = []
        for s in range(segs):
            th = (s / segs) * math.pi * 2
            lx = math.cos(th) * rx
            ly = math.sin(th) * ry
            # Subtle vertical coat drapery pleats along the hem
            pleat = 1.0 + (0.045 * math.sin(th * 6.0) if cz < 0.90 else 0.0)
            lx *= pleat
            ly *= pleat
            # Rotate local X around Y by lean angle
            wx = cx + lx * ca
            wz = cz - lx * sa
            wy = cy + ly
            vs.append(bm.verts.new((wx, wy, wz)))
        ring_verts.append(vs)

    for r in range(len(ring_verts) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((ring_verts[r][s], ring_verts[r][sn], ring_verts[r+1][sn], ring_verts[r+1][s]))
    # Cap bottom & top
    bm.faces.new(list(reversed(ring_verts[0])))
    bm.faces.new(ring_verts[-1])

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    add_disp(obj, strength=disp, scale=0.42, subdiv=2)
    set_smooth(obj)
    obj.data.materials.append(mat)
    return obj


def add_part(kind, name, loc, scale, mat, rot=(0, 0, 0), disp=0.0, subdiv=1):
    if kind == "sphere":
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1.0, location=loc)
    elif kind == "cube":
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    elif kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=1.0, depth=2.0, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    o.rotation_euler = rot
    if kind == "cube":
        bev = o.modifiers.new("Bev", type="BEVEL")
        bev.width = 0.08
        bev.segments = 2
    if disp > 0:
        add_disp(o, strength=disp, scale=0.38, subdiv=subdiv)
    set_smooth(o)
    o.data.materials.append(mat)
    return o


def add_tube(name, p0, p1, r0, r1, mat):
    v0, v1 = Vector(p0), Vector(p1)
    mid = (v0 + v1) * 0.5
    diff = v1 - v0
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=r0, radius2=r1, depth=diff.length, location=mid)
    o = bpy.context.active_object
    o.name = name
    o.rotation_euler = diff.to_track_quat("Z", "Y").to_euler()
    set_smooth(o)
    o.data.materials.append(mat)
    return o


# ---------------------------------------------------------------------------
# RENDER ONE SEAMLESS POSED CHARACTER FRAME (ZERO BALL JOINTS, ZERO GAPS!)
# ---------------------------------------------------------------------------
def build_posed_character(is_danforth, pose, save_blend_path=None):
    sc = reset_char_scene(360, 440, samples=52)

    bob, lean, hf, kf, hb, kb, sf, ef, sb, eb = pose

    if not is_danforth:
        mat_coat = make_frost_cloth_mat("DyerParka", (0.17, 0.16, 0.10), frost_strength=0.60)
        mat_trim = make_frost_cloth_mat("DyerFur", (0.42, 0.36, 0.27), frost_strength=0.72, weave_scale=80.0, roughness=0.98)
        mat_pants = make_frost_cloth_mat("DyerPants", (0.065, 0.07, 0.068), frost_strength=0.45)
        mat_scarf = make_frost_cloth_mat("DyerScarf", (0.36, 0.055, 0.048), frost_strength=0.25)
    else:
        mat_coat = make_frost_cloth_mat("DanCoat", (0.055, 0.075, 0.105), frost_strength=0.55)
        mat_trim = make_frost_cloth_mat("DanSheepskin", (0.38, 0.33, 0.27), frost_strength=0.65, weave_scale=75.0, roughness=0.98)
        mat_pants = make_frost_cloth_mat("DanPants", (0.05, 0.055, 0.065), frost_strength=0.42)
        mat_scarf = make_frost_cloth_mat("DanScarf", (0.38, 0.26, 0.11), frost_strength=0.30)

    mat_leather = make_frost_cloth_mat("Leather", (0.09, 0.052, 0.030), frost_strength=0.32, weave_scale=28.0, roughness=0.52)
    mat_boot = make_frost_cloth_mat("Boot", (0.05, 0.032, 0.020), frost_strength=0.52, weave_scale=24.0, roughness=0.56)
    mat_face = make_frost_cloth_mat("Balaclava", (0.028, 0.030, 0.034), frost_strength=0.18)
    mat_brass = make_metal_mat("Brass", (0.64, 0.46, 0.20), roughness=0.34, metallic=0.92)
    mat_steel = make_metal_mat("Steel", (0.66, 0.72, 0.78), roughness=0.24, metallic=0.95)
    mat_glass = make_metal_mat("GoggleGlass", (0.10, 0.18, 0.22), roughness=0.05, metallic=0.25)
    mat_lamp = make_metal_mat("LampGlow", (0.95, 0.98, 1.0), roughness=0.1, metallic=0.0, emission=(0.92, 0.97, 1.0), em_str=10.0)
    mat_flame = make_metal_mat("LanternFlame", (1.0, 0.62, 0.20), roughness=0.1, metallic=0.0, emission=(1.0, 0.54, 0.14), em_str=16.0)

    # Helper to transform local torso point (with lean forward around pelvis Z=0.88)
    pelvis = Vector((0.0, 0.0, 0.88 + bob))
    def T(lx, ly, lz):
        """Transform local point relative to standing ground (pelvis at 0,0,0.88) with torso lean."""
        dx = lx
        dz = lz - 0.88
        cl, sl = math.cos(lean), math.sin(lean)
        wx = pelvis.x + dx * cl + dz * sl
        wz = pelvis.z - dx * sl + dz * cl
        return Vector((wx, ly, wz))

    # --- 1) SEAMLESS CONTINUOUS HEAVY WINTER PARKA (mid-thigh hem -> belted waist -> shoulders -> collar) ---
    parka_rings = [
        (*T(-0.01, 0, 0.63), 0.25, 0.25, lean * 0.35),   # Flared lower coat hem covering hips cleanly!
        (*T( 0.00, 0, 0.77), 0.22, 0.225, lean * 0.55),  # Upper hip drape
        (*T( 0.00, 0, 0.94), 0.165, 0.185, lean * 0.85), # Cinched belted waist
        (*T( 0.02, 0, 1.15), 0.185, 0.215, lean),        # Broad winter chest
        (*T( 0.02, 0, 1.36), 0.175, 0.235, lean),        # Broad hunched shoulders
        (*T( 0.03, 0, 1.46), 0.115, 0.135, lean),        # Neck / collar
    ]
    build_lofted_parka("ParkaBody", parka_rings, mat_coat, disp=0.024)

    # Heavy leather belt & brass buckle + front storm flap + coat pockets
    add_part("cyl", "Belt", T(0.0, 0, 0.94), (0.194, 0.212, 0.028), mat_leather, rot=(0, lean * 0.85, 0))
    add_part("cube", "Buckle", T(0.194, 0, 0.94), (0.032, 0.062, 0.056), mat_brass, rot=(0, lean * 0.85, 0))
    add_part("cube", "PocketF", T(0.12, -0.155, 0.79), (0.07, 0.08, 0.12), mat_coat, rot=(0, lean * 0.55, 0), disp=0.008)

    # --- 2) CONTINUOUS JOINTED LEGS & LACED WINTER BOOTS (ZERO BALL JOINTS!) ---
    def build_leg(side_name, y_off, hip_a, knee_a):
        hip = Vector((pelvis.x, y_off, pelvis.z - 0.10))
        thigh_len = 0.36
        shin_len = 0.38
        # Forward leg swing: negative hip_a swings leg forward (+X), positive knee_a bends knee backward (-X)
        knee = hip + Vector((-math.sin(hip_a) * thigh_len, 0, -math.cos(hip_a) * thigh_len))
        shin_a = hip_a + knee_a
        ankle = knee + Vector((-math.sin(shin_a) * shin_len, 0, -math.cos(shin_a) * shin_len))
        # Subtle mid-points for natural cloth hang
        mid_t = hip.lerp(knee, 0.52)
        mid_s = knee.lerp(ankle, 0.52)
        add_smooth_limb(f"Leg_{side_name}", [hip, mid_t, knee, mid_s, ankle], [0.086, 0.082, 0.076, 0.068, 0.060], mat_pants, disp=0.013)
        # Detailed winter snow boot aligned with shin angle
        foot_rot = (0, shin_a * 0.45, 0)
        add_part("cyl", f"BootCuff_{side_name}", ankle + Vector((0, 0, 0.05)), (0.066, 0.064, 0.07), mat_boot, rot=foot_rot)
        foot_pos = ankle + Vector((0.055, 0, -0.025))
        add_part("sphere", f"BootVamp_{side_name}", foot_pos, (0.125, 0.064, 0.054), mat_boot, rot=foot_rot, disp=0.008)
        add_part("cube", f"BootSole_{side_name}", foot_pos + Vector((0, 0, -0.042)), (0.24, 0.13, 0.036), mat_face, rot=foot_rot)

    build_leg("Front", -0.074, hf, kf)
    build_leg("Back",   0.074, hb, kb)

    # --- 3) CONTINUOUS CURVED ARMS + FUR CUFFS + MITTENS + GEAR ---
    def build_arm(side_name, y_off, sh_a, el_a):
        sh = T(0.01, y_off, 1.35)
        add_part("sphere", f"ShoulderCap_{side_name}", sh + Vector((0, 0.02 * (-1 if y_off > 0 else 1), 0.01)), (0.088, 0.084, 0.088), mat_coat, disp=0.014)
        u_len, f_len = 0.29, 0.27
        a1 = lean + sh_a
        el = sh + Vector((-math.sin(a1) * u_len, 0, -math.cos(a1) * u_len))
        a2 = a1 + el_a
        wr = el + Vector((-math.sin(a2) * f_len, 0, -math.cos(a2) * f_len))
        add_smooth_limb(f"Arm_{side_name}", [sh, sh.lerp(el, 0.5), el, el.lerp(wr, 0.5), wr], [0.082, 0.074, 0.066, 0.058, 0.052], mat_coat, disp=0.014)
        add_part("sphere", f"Cuff_{side_name}", wr, (0.060, 0.060, 0.038), mat_trim, rot=(0, a2, 0), disp=0.01)
        hand = wr + Vector((-math.sin(a2) * 0.05, 0, -math.cos(a2) * 0.05))
        add_part("sphere", f"Mitten_{side_name}", hand, (0.062, 0.052, 0.068), mat_leather, rot=(0, a2, 0), disp=0.008)
        return hand, a2

    hand_f, arm_a = build_arm("Front", -0.22, sf, ef)
    build_arm("Back", 0.22, sb, eb)

    # Hand tool: Dyer's curved steel Ice Axe vs Danforth's gravity-hanging Brass Lantern!
    if not is_danforth:
        axe_dir = Vector((math.cos(arm_a + 0.15), 0, -math.sin(arm_a + 0.15))).normalized()
        p_butt = hand_f - axe_dir * 0.10
        p_head = hand_f + axe_dir * 0.48
        add_tube("AxeShaft", p_butt, p_head, 0.018, 0.016, mat_leather)
        # Curved steel ice-axe pick perpendicular to shaft
        perp = Vector((axe_dir.z, 0, -axe_dir.x)).normalized()
        pick_pts = [p_head - perp * 0.08, p_head + perp * 0.04, p_head + perp * 0.22 - axe_dir * 0.08]
        add_smooth_limb("AxePick", pick_pts, [0.022, 0.018, 0.005], mat_steel, disp=0.0)
    else:
        # Danforth's storm lantern hangs STRAIGHT DOWN vertically by gravity!
        lx, ly, lz = hand_f.x + 0.02, hand_f.y, hand_f.z - 0.17
        add_tube("Bail", hand_f, (lx, ly, lz + 0.09), 0.008, 0.008, mat_brass)
        add_part("cyl", "LCap", (lx, ly, lz + 0.085), (0.062, 0.062, 0.022), mat_brass)
        add_part("cyl", "LBase", (lx, ly, lz - 0.085), (0.068, 0.068, 0.024), mat_brass)
        add_part("cyl", "LCore", (lx, ly, lz), (0.042, 0.042, 0.068), mat_flame)
        ld = bpy.data.lights.new("DanLant", type="POINT")
        ld.energy = 32; ld.color = (1.0, 0.56, 0.18); ld.shadow_soft_size = 0.10
        lo = bpy.data.objects.new("DanLant", ld)
        bpy.context.collection.objects.link(lo)
        lo.location = Vector((lx + 0.03, ly - 0.08, lz))

    # --- 4) HEAD, HOOD / USHANKA, TWIN BRASS GOGGLES & BACKPACK ---
    head_c = T(0.05, 0, 1.59)
    add_part("sphere", "ScarfNeck", T(0.03, 0, 1.46), (0.135, 0.145, 0.068), mat_scarf, disp=0.015)
    add_smooth_limb("ScarfTail", [T(-0.04, -0.07, 1.44), T(-0.22, -0.08, 1.38), T(-0.38, -0.06, 1.29)], [0.042, 0.034, 0.018], mat_scarf, disp=0.008)
    add_part("sphere", "Face", T(0.10, 0, 1.59), (0.105, 0.098, 0.12), mat_face, disp=0.005)

    if not is_danforth:
        add_part("sphere", "Hood", T(0.02, 0, 1.61), (0.165, 0.16, 0.18), mat_coat, rot=(0, lean - 0.1, 0), disp=0.024, subdiv=2)
        rng = random.Random(1931)
        for i in range(44):
            ang = (i / 44.0) * math.pi * 2
            p0 = T(0.14 + rng.uniform(-0.012, 0.012), math.cos(ang)*0.125, 1.60 + math.sin(ang)*0.14)
            p1 = T(0.175 + rng.uniform(-0.01, 0.02), math.cos(ang)*0.165, 1.60 + math.sin(ang)*0.18)
            add_tube(f"Fur_{i}", p0, p1, 0.025, 0.004, mat_trim)
        add_part("cyl", "LampHousing", T(0.19, 0, 1.70), (0.040, 0.040, 0.034), mat_brass, rot=(0, math.pi/2 + lean, 0))
        add_part("cyl", "LampLens", T(0.22, 0, 1.70), (0.030, 0.030, 0.01), mat_lamp, rot=(0, math.pi/2 + lean, 0))

        # Frame rucksack + bedroll + coiled rope
        add_part("cube", "Pack", T(-0.22, 0, 1.18), (0.20, 0.28, 0.36), mat_leather, rot=(0, lean - 0.05, 0), disp=0.016)
        add_part("cyl", "Bedroll", T(-0.21, 0, 1.43), (0.072, 0.072, 0.18), mat_trim, rot=(math.pi/2, 0, 0), disp=0.012)
        add_smooth_limb("Rope", [T(-0.24, -0.16, 1.24), T(-0.33, -0.17, 1.12), T(-0.24, -0.15, 0.99), T(-0.17, -0.16, 1.12), T(-0.24, -0.16, 1.24)], [0.021]*5, mat_trim, disp=0.005)
    else:
        add_part("sphere", "CapCrown", T(0.05, 0, 1.65), (0.138, 0.132, 0.12), mat_coat, disp=0.015)
        add_part("sphere", "CapBrim", T(0.12, 0, 1.67), (0.088, 0.148, 0.065), mat_trim, disp=0.018)
        add_part("sphere", "EarF", T(0.06, -0.125, 1.56), (0.065, 0.035, 0.095), mat_trim, disp=0.012)
        add_part("sphere", "Sheepskin", T(0.02, 0, 1.44), (0.185, 0.195, 0.088), mat_trim, disp=0.024, subdiv=2)
        # Field satchel & wooden survey tripod
        add_part("cube", "Satchel", T(-0.21, -0.04, 1.06), (0.14, 0.24, 0.24), mat_leather, rot=(0, lean - 0.1, 0), disp=0.014)
        add_tube("Tripod1", T(-0.30, 0.06, 0.85), T(-0.14, 0.08, 1.62), 0.022, 0.018, mat_leather)
        add_tube("Tripod2", T(-0.26, -0.02, 0.84), T(-0.12, 0.04, 1.61), 0.022, 0.018, mat_leather)
        add_part("cyl", "Transit", T(-0.13, 0.06, 1.64), (0.052, 0.052, 0.048), mat_brass)

    # Twin brass-rimmed glacier goggles
    for side in (-0.044, 0.044):
        add_part("cyl", f"GRim_{side}", T(0.19, side, 1.61), (0.032, 0.032, 0.018), mat_brass, rot=(0, math.pi/2 + lean, 0))
        add_part("cyl", f"GGlass_{side}", T(0.205, side, 1.61), (0.024, 0.024, 0.008), mat_glass, rot=(0, math.pi/2 + lean, 0))

    if save_blend_path:
        bpy.ops.wm.save_as_mainfile(filepath=save_blend_path)
    return sc


def render_all():
    only_new = os.environ.get("ONLY_NEW") == "1"
    dyer_poses = [
        ("dyer_idle.png",   ( 0.00, 0.08,  0.04, 0.08, -0.06, 0.10, -0.18, -0.45,  0.14, -0.32)),
        ("dyer_walk_0.png", (-0.02, 0.14, -0.42, 0.18,  0.36, 0.26,  0.16, -0.46, -0.30, -0.35)),
        ("dyer_walk_1.png", ( 0.02, 0.12, -0.14, 0.10,  0.10, 0.56,  0.00, -0.42, -0.08, -0.30)),
        ("dyer_walk_2.png", ( 0.02, 0.11,  0.12, 0.12, -0.22, 0.34, -0.20, -0.40,  0.18, -0.36)),
        ("dyer_walk_3.png", (-0.02, 0.14,  0.36, 0.26, -0.42, 0.18, -0.32, -0.46,  0.26, -0.38)),
        ("dyer_walk_4.png", ( 0.02, 0.12,  0.10, 0.56, -0.14, 0.10, -0.12, -0.42,  0.06, -0.32)),
        ("dyer_walk_5.png", ( 0.02, 0.11, -0.22, 0.34,  0.12, 0.12,  0.06, -0.44, -0.16, -0.30)),
        ("dyer_swing.png",  (-0.02, 0.22, -0.30, 0.24,  0.28, 0.24, -1.42, -0.22,  0.42, -0.52)),
        ("dyer_dash.png",   (-0.05, 0.34, -0.48, 0.44,  0.48, 0.62,  0.38, -0.74, -0.44, -0.68)),
        ("dyer_sneak.png",  (-0.14, 0.36, -0.56, 0.88,  0.24, 0.68, -0.12, -0.82,  0.18, -0.65)),
        ("dyer_throw.png",  (-0.02, 0.28, -0.36, 0.22,  0.34, 0.30, -1.18, -0.12,  0.55, -0.50)),
        ("dyer_hurt.png",   (-0.04,-0.24, -0.24, 0.34,  0.26, 0.22, -0.62, -0.78, -0.45, -0.65)),
    ]
    for i, (fname, pose) in enumerate(dyer_poses):
        if only_new and fname not in ("dyer_sneak.png", "dyer_throw.png", "dyer_hurt.png"):
            continue
        sc = build_posed_character(False, pose, save_blend_path=os.path.join(OUT_SCENES, "dyer.blend") if i == 0 else None)
        sc.render.filepath = os.path.join(OUT_RENDERS, fname)
        bpy.ops.render.render(write_still=True)

    if only_new:
        return

    dan_poses = [
        ("danforth_idle.png",   ( 0.00, 0.06,  0.04, 0.08, -0.06, 0.10, -0.52, -0.48,  0.14, -0.26)),
        ("danforth_walk_0.png", (-0.02, 0.10, -0.36, 0.18,  0.32, 0.24, -0.48, -0.52, -0.20, -0.28)),
        ("danforth_walk_1.png", ( 0.02, 0.08,  0.04, 0.12, -0.10, 0.46, -0.55, -0.46,  0.04, -0.26)),
        ("danforth_walk_2.png", (-0.02, 0.10,  0.32, 0.24, -0.36, 0.18, -0.50, -0.50,  0.22, -0.32)),
        ("danforth_walk_3.png", ( 0.02, 0.08, -0.10, 0.46,  0.04, 0.12, -0.56, -0.44, -0.04, -0.28)),
    ]
    for i, (fname, pose) in enumerate(dan_poses):
        sc = build_posed_character(True, pose, save_blend_path=os.path.join(OUT_SCENES, "danforth.blend") if i == 0 else None)
        sc.render.filepath = os.path.join(OUT_RENDERS, fname)
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    render_all()
    print("=== ALL V2 SEAMLESS CHARACTER CYCLES RENDERS COMPLETE ===")
