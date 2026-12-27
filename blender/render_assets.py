"""
Blender 4.0 Procedural 2.5D Asset Pipeline for 'At the Mountains of Madness'
---------------------------------------------------------------------------
v2: Telephoto perspective camera (real ground depth), geological stratified
slate & cyclopean masonry PBR shaders, face-on monumental pentagonal Obsidian
Gate, terrifying recessed-socket Shoggoth with Bézier tentacles, and moody
rim-lit sculpted polar explorer (4 walk frames + swing).

Run with:
  blender --background --python blender/render_assets.py
"""

import math
import os
import random
import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT_RENDERS = os.path.join(ROOT, "renders")
OUT_SCENES = os.path.join(ROOT, "scenes")
os.makedirs(OUT_RENDERS, exist_ok=True)
os.makedirs(OUT_SCENES, exist_ok=True)


# ---------------------------------------------------------------------------
# SCENE & CYCLES UTILITIES
# ---------------------------------------------------------------------------
def reset_scene(w=960, h=540, samples=44, transparent=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.03
    sc.cycles.max_bounces = 6
    sc.cycles.diffuse_bounces = 3
    sc.cycles.glossy_bounces = 3
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA" if transparent else "RGB"
    sc.render.film_transparent = transparent

    sc.view_settings.view_transform = "Filmic"
    try:
        sc.view_settings.look = "Filmic - High Contrast"
    except Exception:
        pass
    sc.view_settings.exposure = 0.25

    world = bpy.data.worlds.new("AntarcticWorld")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.012, 0.018, 0.025, 1.0)
        bg.inputs["Strength"].default_value = 0.35
    return sc


def add_persp_cam(loc=(0, -13.5, 2.45), target=(0, 1.5, 2.05), lens=42.0):
    cam_data = bpy.data.cameras.new("SideCam")
    cam_data.type = "PERSP"
    cam_data.lens = lens
    cam_data.clip_start = 0.1
    cam_data.clip_end = 250.0
    cam_obj = bpy.data.objects.new("SideCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = Vector(loc)
    direction = Vector(target) - Vector(loc)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj
    return cam_obj


def add_light(name, kind, loc, target=None, energy=300, color=(0.8, 0.9, 1.0), size=2.0, spot_deg=60):
    ld = bpy.data.lights.new(name, type=kind)
    ld.energy = energy
    ld.color = color
    if kind == "AREA":
        ld.size = size
    elif kind == "POINT":
        ld.shadow_soft_size = size
    elif kind == "SPOT":
        ld.spot_size = math.radians(spot_deg)
        ld.spot_blend = 0.55
        ld.shadow_soft_size = size
    lo = bpy.data.objects.new(name, ld)
    bpy.context.collection.objects.link(lo)
    lo.location = Vector(loc)
    if target is not None:
        d = Vector(target) - Vector(loc)
        lo.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return lo


def set_smooth(obj):
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True


def add_displace(obj, name="Disp", tex_type="CLOUDS", noise_scale=0.8, strength=0.35, subdiv=3):
    if subdiv > 0:
        sub = obj.modifiers.new(name + "_Sub", type="SUBSURF")
        sub.subdivision_type = "SIMPLE"
        sub.levels = subdiv
        sub.render_levels = subdiv
    tex = bpy.data.textures.new(name + "_Tex", type=tex_type)
    if hasattr(tex, "noise_scale"):
        tex.noise_scale = noise_scale
    if hasattr(tex, "noise_depth"):
        tex.noise_depth = 5
    mod = obj.modifiers.new(name, type="DISPLACE")
    mod.texture = tex
    mod.strength = strength
    return mod


def add_bezier_tentacle(name, pts, rad_start=0.16, rad_end=0.015, mat=None):
    curve_data = bpy.data.curves.new(name, type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = 1.0
    curve_data.bevel_resolution = 4
    curve_data.resolution_u = 10
    sp = curve_data.splines.new("BEZIER")
    sp.bezier_points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        bp = sp.bezier_points[i]
        bp.co = Vector(p)
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
        t = i / max(1, len(pts) - 1)
        bp.radius = rad_start * (1 - t) + rad_end * t
    obj = bpy.data.objects.new(name, curve_data)
    bpy.context.collection.objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj


# ---------------------------------------------------------------------------
# GEOLOGICAL & MATERIAL PBR SHADERS (Stratified Slate, Snow, Wet Tar)
# ---------------------------------------------------------------------------
def make_stratified_rock_mat(name="StratifiedSlate", frost_amount=0.45, base_col=(0.032, 0.038, 0.046), rust=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (0.55, 0.55, 2.2)  # Horizontal geological rock strata!
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

    n_strata = nt.nodes.new("ShaderNodeTexNoise")
    n_strata.inputs["Scale"].default_value = 1.6
    n_strata.inputs["Detail"].default_value = 12.0
    n_strata.inputs["Roughness"].default_value = 0.72
    n_strata.inputs["Distortion"].default_value = 1.1
    nt.links.new(mp.outputs["Vector"], n_strata.inputs["Vector"])

    n_fine = nt.nodes.new("ShaderNodeTexNoise")
    n_fine.inputs["Scale"].default_value = 9.5
    n_fine.inputs["Detail"].default_value = 10.0
    n_fine.inputs["Roughness"].default_value = 0.65
    nt.links.new(tc.outputs["Object"], n_fine.inputs["Vector"])

    # Rock color variation + subtle rust oxidation
    rock_ramp = nt.nodes.new("ShaderNodeValToRGB")
    rock_ramp.color_ramp.elements[0].position = 0.25
    rock_ramp.color_ramp.elements[0].color = (base_col[0] * 0.45, base_col[1] * 0.45, base_col[2] * 0.45, 1.0)
    rock_ramp.color_ramp.elements[1].position = 0.78
    rock_ramp.color_ramp.elements[1].color = (base_col[0] * 2.4 + rust * 0.055, base_col[1] * 2.2 + rust * 0.015, base_col[2] * 2.2, 1.0)
    nt.links.new(n_strata.outputs["Fac"], rock_ramp.inputs["Fac"])

    # Upward-facing snow/frost deposition on rock ledges
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geom.outputs["Normal"], sep.inputs["Vector"])

    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    nt.links.new(sep.outputs["Z"], mul.inputs[0])
    nt.links.new(n_strata.outputs["Fac"], mul.inputs[1])

    frost_ramp = nt.nodes.new("ShaderNodeValToRGB")
    frost_ramp.color_ramp.elements[0].position = max(0.08, 0.56 - frost_amount * 0.48)
    frost_ramp.color_ramp.elements[0].color = (0, 0, 0, 1)
    frost_ramp.color_ramp.elements[1].position = 0.72
    frost_ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
    nt.links.new(mul.outputs["Value"], frost_ramp.inputs["Fac"])

    col_mix = nt.nodes.new("ShaderNodeMix")
    col_mix.data_type = "RGBA"
    nt.links.new(frost_ramp.outputs["Color"], col_mix.inputs["Factor"])
    nt.links.new(rock_ramp.outputs["Color"], col_mix.inputs[6])
    col_mix.inputs[7].default_value = (0.64, 0.72, 0.77, 1.0)
    nt.links.new(col_mix.outputs[2], bsdf.inputs["Base Color"])

    # Damp specular roughness variation
    rmap = nt.nodes.new("ShaderNodeMapRange")
    rmap.inputs["To Min"].default_value = 0.25
    rmap.inputs["To Max"].default_value = 0.82
    nt.links.new(n_fine.outputs["Fac"], rmap.inputs["Value"])
    nt.links.new(rmap.outputs["Result"], bsdf.inputs["Roughness"])
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.35
        bsdf.inputs["Coat Roughness"].default_value = 0.18

    b1 = nt.nodes.new("ShaderNodeBump")
    b1.inputs["Strength"].default_value = 0.85
    b1.inputs["Distance"].default_value = 0.12
    nt.links.new(n_strata.outputs["Fac"], b1.inputs["Height"])

    b2 = nt.nodes.new("ShaderNodeBump")
    b2.inputs["Strength"].default_value = 0.45
    b2.inputs["Distance"].default_value = 0.04
    nt.links.new(n_fine.outputs["Fac"], b2.inputs["Height"])
    nt.links.new(b1.outputs["Normal"], b2.inputs["Normal"])
    nt.links.new(b2.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_snow_mat(name="AntarcticSnow"):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (0.5, 2.2, 1.8)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = 2.0
    n.inputs["Detail"].default_value = 10.0
    n.inputs["Roughness"].default_value = 0.65
    nt.links.new(mp.outputs["Vector"], n.inputs["Vector"])

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.22
    ramp.color_ramp.elements[0].color = (0.28, 0.36, 0.44, 1.0)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = (0.80, 0.85, 0.88, 1.0)
    nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.68
    b = nt.nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = 0.55
    b.inputs["Distance"].default_value = 0.08
    nt.links.new(n.outputs["Fac"], b.inputs["Height"])
    nt.links.new(b.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_pbr(name, color, roughness=0.75, metallic=0.0, coat=0.0, bump_scale=12.0, bump_str=0.35, emission=None, em_str=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    if emission and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = em_str
    if bump_str > 0:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        n = nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = bump_scale
        n.inputs["Detail"].default_value = 9.0
        n.inputs["Roughness"].default_value = 0.68
        nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
        b = nt.nodes.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = bump_str
        b.inputs["Distance"].default_value = 0.04
        nt.links.new(n.outputs["Fac"], b.inputs["Height"])
        nt.links.new(b.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ---------------------------------------------------------------------------
# SCENE 1: ANTARCTIC CAMP & BLACK MOUNTAINS (Real Perspective Snow Valley!)
# ---------------------------------------------------------------------------
def build_camp_scene():
    sc = reset_scene(960, 540, samples=44, transparent=False)
    add_persp_cam(loc=(0, -12.5, 2.35), target=(0, 2.0, 2.05), lens=38.0)

    # Storm cloud sky backdrop
    mat_sky = bpy.data.materials.new("StormSky")
    mat_sky.use_nodes = True
    nt = mat_sky.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, 1.0, 2.4)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = 1.8
    n.inputs["Detail"].default_value = 10.0
    n.inputs["Distortion"].default_value = 1.3
    nt.links.new(mp.outputs["Vector"], n.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (0.025, 0.036, 0.048, 1.0)
    ramp.color_ramp.elements[1].position = 0.80
    ramp.color_ramp.elements[1].color = (0.16, 0.22, 0.27, 1.0)
    nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.05
    bsdf.inputs["Base Color"].default_value = (0.01, 0.015, 0.02, 1.0)

    bpy.ops.mesh.primitive_plane_add(size=65, location=(0, 32, 10), rotation=(math.pi / 2, 0, 0))
    bpy.context.active_object.data.materials.append(mat_sky)

    mat_snow = make_snow_mat()
    mat_rock = make_stratified_rock_mat("MountainSlate", frost_amount=0.58, base_col=(0.026, 0.032, 0.040))
    mat_canvas = make_pbr("Canvas", (0.34, 0.28, 0.20), roughness=0.94, bump_scale=22.0, bump_str=0.5)
    mat_wood = make_pbr("Wood", (0.13, 0.09, 0.06), roughness=0.88, bump_scale=18.0, bump_str=0.45)
    mat_lantern = make_pbr("Lantern", (1.0, 0.62, 0.22), roughness=0.2, emission=(1.0, 0.54, 0.16), em_str=16.0, bump_str=0)

    # Expansive sculpted snow terrain stretching from foreground (-8) back to mountains (+18)
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=96, y_subdivisions=64, size=34, location=(0, 3.0, -0.08))
    ground = bpy.context.active_object
    ground.scale = (1.25, 0.9, 1.0)
    add_displace(ground, "SnowDrift", "CLOUDS", noise_scale=1.9, strength=0.42, subdiv=0)
    set_smooth(ground)
    ground.data.materials.append(mat_snow)

    # Dramatic jagged Black Mountains ridge (stratified slate + heavy frost on peaks)
    rng = random.Random(1931)
    peaks = [(-11, 20, 9.5, 9.5), (-4.5, 16, 7.2, 8.8), (2.5, 19, 9.0, 10.5), (9.5, 17, 8.2, 8.6), (-0.8, 25, 12.0, 12.8)]
    for i, (px, py, pw, ph) in enumerate(peaks):
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=pw, radius2=0.22, depth=ph * 1.8, location=(px, py, ph * 0.42))
        pk = bpy.context.active_object
        pk.rotation_euler = (0, rng.uniform(-0.18, 0.18), rng.uniform(0, 3.14))
        add_displace(pk, f"Pk_{i}", "STUCCI", noise_scale=1.4, strength=1.55, subdiv=3)
        set_smooth(pk)
        pk.data.materials.append(mat_rock)

    # Foreground ice-crusted crags framing the left & right edges
    for bx, by, sx, sz in [(-7.4, -2.2, 2.2, 1.05), (7.6, -1.5, 2.4, 1.2), (-5.2, 2.8, 1.9, 0.95), (6.0, 3.4, 2.0, 1.1)]:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1.0, location=(bx, by, 0.05))
        r = bpy.context.active_object
        r.scale = (sx, 1.2, sz)
        add_displace(r, "Rock", "CLOUDS", noise_scale=0.95, strength=0.52, subdiv=1)
        set_smooth(r)
        r.data.materials.append(mat_rock)

    # Weathered ridge-pole expedition tent with sagging cloth folds & dark open doorway
    tx, ty = -2.4, 1.35
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=2.15, radius2=0.05, depth=2.6, location=(tx, ty, 1.25))
    tent = bpy.context.active_object
    tent.rotation_euler = (0, 0, math.pi / 4)
    tent.scale = (1.15, 1.05, 1.0)
    add_displace(tent, "ClothSag", "CLOUDS", noise_scale=0.65, strength=0.22, subdiv=3)
    set_smooth(tent)
    tent.data.materials.append(mat_canvas)

    # Dark doorway slit + glowing kerosene lantern
    bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.55, radius2=0.02, depth=1.55, location=(tx + 0.05, ty - 1.2, 0.72), rotation=(0.35, 0, 0))
    bpy.context.active_object.data.materials.append(make_pbr("DarkIn", (0.015, 0.012, 0.01), roughness=0.95, bump_str=0))
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.11, depth=0.24, location=(tx + 0.12, ty - 1.35, 0.56))
    bpy.context.active_object.data.materials.append(mat_lantern)
    add_light("TentWarm", "POINT", (tx + 0.12, ty - 1.6, 0.72), energy=260, color=(1.0, 0.52, 0.16), size=0.4)

    # Timber crates & sled half-buried in drifts
    for cx, cy, s, rz in [(2.6, 0.85, 0.42, 0.24), (3.45, 1.35, 0.50, -0.15), (4.35, 0.75, 0.34, 0.42)]:
        bpy.ops.mesh.primitive_cube_add(size=s * 2, location=(cx, cy, s - 0.12))
        cr = bpy.context.active_object
        cr.rotation_euler = (0.04, -0.05, rz)
        cr.modifiers.new("Bev", type="BEVEL").width = 0.05
        cr.data.materials.append(mat_wood)

    # Cold moonlight raking across drifts from top-left
    add_light("PolarKey", "AREA", (-11.0, -7.0, 11.0), target=(0, 2, 1), energy=2400, color=(0.68, 0.82, 0.96), size=6.5)
    add_light("RimSky", "AREA", (10.0, -4.0, 8.0), target=(0, 3, 2), energy=850, color=(0.52, 0.68, 0.86), size=6.0)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "camp.blend"))
    sc.render.filepath = os.path.join(OUT_RENDERS, "bg_camp.png")
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# SCENE 2: ELDER THING BASALT CORRIDOR (Monumental Arches & Real Floor Depth!)
# ---------------------------------------------------------------------------
def build_ruins_scene():
    sc = reset_scene(960, 540, samples=48, transparent=False)
    add_persp_cam(loc=(0, -12.5, 2.35), target=(0, 2.0, 2.15), lens=38.0)

    mat_stone = make_stratified_rock_mat("RuinsBasalt", frost_amount=0.35, base_col=(0.036, 0.042, 0.048), rust=0.25)
    mat_dark = make_stratified_rock_mat("DeepWall", frost_amount=0.18, base_col=(0.020, 0.025, 0.030), rust=0.15)
    mat_carve = make_stratified_rock_mat("CarvedRelief", frost_amount=0.45, base_col=(0.048, 0.054, 0.060), rust=0.32)
    mat_ice = make_pbr("GlacialIce", (0.50, 0.68, 0.78), roughness=0.12, coat=0.9, bump_scale=9.0, bump_str=0.22)

    # Continuous wet cracked stone corridor floor stretching toward the camera!
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=70, y_subdivisions=36, size=24, location=(0, 1.0, -0.05))
    floor = bpy.context.active_object
    floor.scale = (1.1, 0.6, 1.0)
    add_displace(floor, "FloorSlab", "STUCCI", noise_scale=1.1, strength=0.14, subdiv=0)
    set_smooth(floor)
    floor.data.materials.append(mat_stone)

    # Heavy individual foreground flagstones along walking strip
    rng = random.Random(42)
    for ix in range(-8, 9):
        for iy in range(-2, 3):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(ix * 1.15 + rng.uniform(-0.04, 0.04), iy * 1.15 - 0.6, -0.14 + rng.uniform(-0.02, 0.03)))
            sl = bpy.context.active_object
            sl.scale = (0.54, 0.54, 0.14)
            sl.modifiers.new("Bev", type="BEVEL").width = 0.05
            sl.data.materials.append(mat_stone)

    # Colossal back cyclopean basalt wall
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=80, y_subdivisions=44, size=26, location=(0, 3.6, 3.6), rotation=(math.pi / 2, 0, 0))
    wall = bpy.context.active_object
    wall.scale = (1.0, 1.0, 0.55)
    add_displace(wall, "WallRock", "STUCCI", noise_scale=1.2, strength=0.45, subdiv=0)
    set_smooth(wall)
    wall.data.materials.append(mat_dark)

    # Monumental thick fluted basalt piers + deep vaulted ceiling ribs
    for px in (-6.6, -2.2, 2.2, 6.6):
        # Pier base plinth
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(px, 2.2, 0.35))
        pl = bpy.context.active_object
        pl.scale = (0.78, 0.95, 0.45)
        pl.modifiers.new("Bev", type="BEVEL").width = 0.06
        pl.data.materials.append(mat_stone)
        # Main massive pier shaft (planted solidly onto floor plinth)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(px, 2.2, 3.45))
        pil = bpy.context.active_object
        pil.scale = (0.58, 0.82, 6.4)
        add_displace(pil, f"Pil_{px}", "CLOUDS", noise_scale=0.9, strength=0.14, subdiv=3)
        set_smooth(pil)
        pil.data.materials.append(mat_stone)
        # Pointed Gothic-pentagonal vault arches linking piers
        for side in (-1, 1):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(px + side * 1.12, 2.0, 6.1))
            br = bpy.context.active_object
            br.scale = (1.35, 0.65, 0.42)
            br.rotation_euler = (0, side * 0.48, 0)
            add_displace(br, "Arch", "CLOUDS", noise_scale=0.85, strength=0.12, subdiv=2)
            br.data.materials.append(mat_stone)

    # Sculpted biomechanical Elder Thing relief alcoves between piers
    for ax in (-4.4, 0.0, 4.4):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(ax, 3.15, 2.8))
        tab = bpy.context.active_object
        tab.scale = (1.42, 0.25, 2.2)
        add_displace(tab, "Tab", "CLOUDS", noise_scale=0.65, strength=0.08, subdiv=2)
        tab.data.materials.append(mat_carve)

        # Organic carved rib rings & five-pointed star relief
        for k in range(5):
            ang = k * (2 * math.pi / 5) + math.pi / 10
            pts = [
                (ax, 2.95, 3.0),
                (ax + math.cos(ang) * 0.55, 2.82, 3.0 + math.sin(ang) * 0.55),
                (ax + math.cos(ang + 0.18) * 1.05, 2.92, 3.0 + math.sin(ang + 0.18) * 1.05),
            ]
            add_bezier_tentacle(f"Carve_{ax}_{k}", pts, 0.11, 0.035, mat_stone)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.88, minor_radius=0.09, location=(ax, 2.94, 3.0), rotation=(math.pi / 2, 0, 0))
        t = bpy.context.active_object
        add_displace(t, "TRing", "CLOUDS", noise_scale=0.5, strength=0.05, subdiv=1)
        t.data.materials.append(mat_stone)

    # Clustered jagged ceiling icicles
    for i in range(30):
        ix = rng.uniform(-7.8, 7.8)
        ih = rng.uniform(0.5, 1.85)
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.015, radius2=rng.uniform(0.06, 0.14), depth=ih, location=(ix, rng.uniform(0.6, 2.4), 6.8 - ih * 0.5))
        set_smooth(bpy.context.active_object)
        bpy.context.active_object.data.materials.append(mat_ice)

    # Dramatic top-down moody shaft lighting + warm oxidized under-bounce
    add_light("VaultSpot1", "SPOT", (-4.4, -3.5, 7.8), target=(-4.4, 2.5, 1.5), energy=2200, color=(0.66, 0.78, 0.88), size=1.4, spot_deg=55)
    add_light("VaultSpot2", "SPOT", (0.0, -3.5, 7.8), target=(0.0, 2.5, 1.5), energy=2400, color=(0.70, 0.82, 0.90), size=1.4, spot_deg=55)
    add_light("VaultSpot3", "SPOT", (4.4, -3.5, 7.8), target=(4.4, 2.5, 1.5), energy=2200, color=(0.66, 0.78, 0.88), size=1.4, spot_deg=55)
    add_light("FloorFill", "AREA", (0, -5.0, 0.9), target=(0, 2.0, 1.8), energy=240, color=(0.45, 0.56, 0.65), size=8.0)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "ruins.blend"))
    sc.render.filepath = os.path.join(OUT_RENDERS, "bg_ruins.png")
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# SCENE 3: MONUMENTAL FACE-ON PENTAGONAL OBSIDIAN GATE
# ---------------------------------------------------------------------------
def build_gate_scene():
    sc = reset_scene(960, 540, samples=48, transparent=False)
    add_persp_cam(loc=(0, -12.5, 2.35), target=(0, 2.0, 2.15), lens=38.0)

    mat_stone = make_stratified_rock_mat("ObsidianGate", frost_amount=0.32, base_col=(0.032, 0.036, 0.042), rust=0.35)
    mat_cave = make_stratified_rock_mat("CaveRock", frost_amount=0.22, base_col=(0.018, 0.022, 0.026), rust=0.12)
    mat_seam = make_pbr("CrimsonSeam", (0.8, 0.06, 0.04), roughness=0.2, emission=(1.0, 0.12, 0.06), em_str=7.5, bump_str=0)
    mat_ice = make_pbr("Ice", (0.50, 0.68, 0.78), roughness=0.12, coat=0.9, bump_scale=9.0, bump_str=0.22)

    # Wet cavern flagstone floor
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=70, y_subdivisions=36, size=24, location=(0, 1.0, -0.05))
    floor = bpy.context.active_object
    floor.scale = (1.1, 0.6, 1.0)
    add_displace(floor, "FlDisp", "STUCCI", noise_scale=1.1, strength=0.16, subdiv=0)
    set_smooth(floor)
    floor.data.materials.append(mat_stone)

    # Jagged cavern rock wall surrounding the gate
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=72, y_subdivisions=42, size=26, location=(0, 3.8, 3.6), rotation=(math.pi / 2, 0, 0))
    wall = bpy.context.active_object
    wall.scale = (1.0, 1.0, 0.55)
    add_displace(wall, "CavWall", "STUCCI", noise_scale=1.15, strength=0.75, subdiv=0)
    set_smooth(wall)
    wall.data.materials.append(mat_cave)

    # FACE-ON monumental 5-sided Obsidian Gate slab! (rotation X=pi/2, Z=0 faces camera!)
    bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=3.55, depth=0.95, location=(0, 2.55, 2.65), rotation=(math.pi / 2, 0, 0))
    outer = bpy.context.active_object
    add_displace(outer, "GateFrame", "CLOUDS", noise_scale=0.75, strength=0.16, subdiv=3)
    set_smooth(outer)
    outer.data.materials.append(mat_stone)

    # Recessed inner 5-sided split door slab
    bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=2.75, depth=0.6, location=(0, 2.15, 2.65), rotation=(math.pi / 2, 0, 0))
    inner = bpy.context.active_object
    add_displace(inner, "GateDoor", "STUCCI", noise_scale=0.85, strength=0.14, subdiv=3)
    set_smooth(inner)
    inner.data.materials.append(mat_cave)

    # Glowing recessed crimson vertical + radial star seams right on the front face (Y=1.78)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 1.78, 2.55))
    s = bpy.context.active_object
    s.scale = (0.055, 0.05, 2.35)
    s.data.materials.append(mat_seam)

    for k in range(5):
        ang = k * (2 * math.pi / 5) + math.pi / 2
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(math.cos(ang) * 1.1, 1.78, 2.65 + math.sin(ang) * 1.1))
        rs = bpy.context.active_object
        rs.scale = (1.15, 0.05, 0.04)
        rs.rotation_euler = (0, -ang, 0)
        rs.data.materials.append(mat_seam)

    # Flanking jagged cavern boulders & hanging icicles
    rng = random.Random(99)
    for bx, by, scz in [(-5.8, 1.2, 2.6), (5.8, 1.2, 2.8), (-4.4, 1.8, 1.4), (4.6, 1.6, 1.6)]:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1.5, location=(bx, by, scz * 0.5))
        b = bpy.context.active_object
        b.scale = (1.2, 1.0, scz * 0.65)
        add_displace(b, "GBldr", "STUCCI", noise_scale=0.9, strength=0.55, subdiv=1)
        set_smooth(b)
        b.data.materials.append(mat_cave)

    for i in range(24):
        ix = rng.uniform(-7.5, 7.5)
        ih = rng.uniform(0.5, 1.75)
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.015, radius2=0.11, depth=ih, location=(ix, rng.uniform(0.6, 2.4), 6.8 - ih * 0.5))
        bpy.context.active_object.data.materials.append(mat_ice)

    add_light("GateCrimson", "POINT", (0, 0.9, 2.65), energy=360, color=(1.0, 0.14, 0.07), size=0.55)
    add_light("GateKeyL", "SPOT", (-6.2, -4.5, 7.2), target=(-1.5, 2.2, 2.2), energy=2000, color=(0.66, 0.78, 0.88), size=1.6, spot_deg=60)
    add_light("GateKeyR", "SPOT", (6.2, -4.5, 7.2), target=(1.5, 2.2, 2.2), energy=1800, color=(0.64, 0.76, 0.86), size=1.6, spot_deg=60)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "gate.blend"))
    sc.render.filepath = os.path.join(OUT_RENDERS, "bg_gate.png")
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# SPRITE 4: TERRIFYING WET TAR SHOGGOTH (Bézier Tentacles + Recessed Eyes)
# ---------------------------------------------------------------------------
def build_shoggoth_sprite():
    sc = reset_scene(480, 480, samples=48, transparent=True)
    add_persp_cam(loc=(0, -7.8, 1.65), target=(0, 0, 1.48), lens=50.0)

    mat_tar = make_pbr("WetTar", (0.010, 0.012, 0.015), roughness=0.10, coat=0.95, bump_scale=7.5, bump_str=0.95)
    mat_socket = make_pbr("Socket", (0.025, 0.010, 0.010), roughness=0.22, coat=0.8, bump_scale=12.0, bump_str=0.6)
    mat_eye_pale = make_pbr("PaleEye", (0.62, 0.64, 0.58), roughness=0.05, coat=1.0, bump_str=0, emission=(0.45, 0.48, 0.42), em_str=0.35)
    mat_eye_red = make_pbr("RedEye", (0.65, 0.05, 0.03), roughness=0.05, coat=1.0, bump_str=0, emission=(0.95, 0.12, 0.06), em_str=1.8)
    mat_pupil = make_pbr("Pupil", (0.005, 0.005, 0.005), roughness=0.04, coat=1.0, bump_str=0)

    rng = random.Random(1931)
    # Heavily displaced organic wet tar core lobes
    lobes = [
        (0.0, 0.0, 1.45, 1.15), (-0.72, -0.08, 1.05, 0.88), (0.78, -0.10, 1.08, 0.85),
        (0.12, -0.25, 2.08, 0.72), (-0.42, -0.20, 1.98, 0.68), (0.58, 0.08, 0.58, 0.74),
        (-0.82, 0.10, 0.52, 0.72), (0.0, -0.32, 0.76, 0.88),
    ]
    for i, (lx, ly, lz, lr) in enumerate(lobes):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=lr, location=(lx, ly, lz))
        lb = bpy.context.active_object
        add_displace(lb, f"Lb_{i}", "STUCCI", noise_scale=0.48, strength=0.36, subdiv=1)
        set_smooth(lb)
        lb.data.materials.append(mat_tar)

    # 14 organic curved Bézier tentacles curling & dripping around the mass
    for i in range(14):
        ang = -0.3 + (i / 13.0) * (math.pi + 0.6)
        r0 = 0.85
        r1 = rng.uniform(1.45, 1.95)
        r2 = rng.uniform(1.75, 2.35)
        pts = [
            (math.cos(ang) * r0, rng.uniform(-0.2, 0.2), 1.35 + math.sin(ang) * r0 * 0.8),
            (math.cos(ang + 0.18) * r1, rng.uniform(-0.45, 0.1), 1.35 + math.sin(ang + 0.22) * r1 * 0.85),
            (math.cos(ang - 0.12) * r2, rng.uniform(-0.35, 0.2), 1.15 + math.sin(ang - 0.15) * r2 * 0.78),
        ]
        add_bezier_tentacle(f"Tent_{i}", pts, rad_start=rng.uniform(0.14, 0.22), rad_end=0.015, mat=mat_tar)

    # Smaller, unsettling deeply-recessed eyes with fleshy brow rims (NOT cartoonish googly eyes!)
    eyes = [
        (-0.34, -0.96, 1.88, 0.095, False), (0.30, -1.04, 1.68, 0.085, True),
        (-0.74, -0.78, 1.28, 0.085, False), (0.72, -0.82, 1.44, 0.095, False),
        (0.02, -1.16, 1.22, 0.070, True), (-0.16, -0.92, 2.24, 0.075, False),
        (0.42, -0.78, 2.12, 0.068, False), (-0.54, -0.88, 0.88, 0.078, True),
        (0.50, -0.90, 0.90, 0.075, False), (-0.10, -1.08, 1.58, 0.062, False),
        (0.88, -0.62, 1.02, 0.065, True), (-0.88, -0.62, 1.66, 0.070, False),
        (-0.48, -0.95, 1.52, 0.055, False), (0.22, -1.06, 1.98, 0.058, True),
    ]
    for ex, ey, ez, er, is_red in eyes:
        # Fleshy socket eyelid rim
        bpy.ops.mesh.primitive_torus_add(major_radius=er * 1.12, minor_radius=er * 0.45, location=(ex, ey + 0.02, ez), rotation=(math.pi / 2, 0, 0))
        set_smooth(bpy.context.active_object)
        bpy.context.active_object.data.materials.append(mat_socket)
        # Recessed eyeball
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=er, location=(ex, ey, ez))
        set_smooth(bpy.context.active_object)
        bpy.context.active_object.data.materials.append(mat_eye_red if is_red else mat_eye_pale)
        # Tiny pinpoint pupil
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=er * 0.34, location=(ex, ey - er * 0.84, ez))
        bpy.context.active_object.data.materials.append(mat_pupil)

    # Moody grazing rim lighting so wet tar folds gleam dramatically in darkness
    add_light("ShogRimL", "AREA", (-4.2, -2.5, 4.5), target=(0, 0, 1.4), energy=480, color=(0.72, 0.86, 0.96), size=2.0)
    add_light("ShogRimR", "AREA", (4.4, -2.2, 3.8), target=(0, 0, 1.4), energy=520, color=(0.95, 0.32, 0.24), size=1.8)
    add_light("ShogFront", "AREA", (0, -5.5, 2.2), target=(0, 0, 1.4), energy=95, color=(0.55, 0.65, 0.72), size=3.0)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "shoggoth.blend"))
    sc.render.filepath = os.path.join(OUT_RENDERS, "shoggoth.png")
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# SPRITE 5: MOODY RIM-LIT SCULPTED EXPLORER (4 WALK FRAMES + SWING)
# ---------------------------------------------------------------------------
def build_explorer_sprites():
    sc = reset_scene(280, 340, samples=40, transparent=True)
    add_persp_cam(loc=(0.05, -6.2, 1.05), target=(0.02, 0, 0.98), lens=55.0)

    mat_parka = make_pbr("Parka", (0.16, 0.14, 0.10), roughness=0.92, bump_scale=22.0, bump_str=0.65)
    mat_fur = make_pbr("HoodFur", (0.38, 0.33, 0.26), roughness=0.98, bump_scale=34.0, bump_str=0.85)
    mat_pants = make_pbr("Pants", (0.06, 0.06, 0.07), roughness=0.90, bump_scale=18.0, bump_str=0.5)
    mat_leather = make_pbr("Leather", (0.07, 0.045, 0.03), roughness=0.45, coat=0.25, bump_scale=24.0, bump_str=0.35)
    mat_scarf = make_pbr("Scarf", (0.38, 0.06, 0.05), roughness=0.94, bump_scale=28.0, bump_str=0.5)
    mat_steel = make_pbr("Steel", (0.68, 0.76, 0.82), roughness=0.22, metallic=0.95, bump_str=0.12)
    mat_goggles = make_pbr("Goggles", (0.62, 0.88, 0.96), roughness=0.06, coat=1.0, emission=(0.55, 0.82, 0.92), em_str=2.2, bump_str=0)

    def make_sculpt(kind, loc, scale, rot=(0, 0, 0), mat=mat_parka, disp=0.035):
        if kind == "cone":
            bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=1.0, radius2=0.65, depth=2.0, location=loc)
        elif kind == "sphere":
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1.0, location=loc)
        elif kind == "cyl":
            bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=1.0, depth=2.0, location=loc)
        elif kind == "cube":
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
        elif kind == "torus":
            bpy.ops.mesh.primitive_torus_add(major_radius=1.0, minor_radius=0.36, location=loc)
        o = bpy.context.active_object
        o.scale = scale
        o.rotation_euler = rot
        if disp > 0:
            add_displace(o, "Cloth", "CLOUDS", noise_scale=0.55, strength=disp, subdiv=2)
        set_smooth(o)
        o.data.materials.append(mat)
        return o

    # Tapered organic winter parka (wider flared hem, hunched shoulders — zero rigid cylinder!)
    torso = make_sculpt("cone", (0.02, 0, 1.06), (0.28, 0.25, 0.42), rot=(0, 0.08, 0), mat=mat_parka, disp=0.05)
    shoulders = make_sculpt("sphere", (0.02, 0, 1.38), (0.23, 0.24, 0.16), mat=mat_parka, disp=0.035)
    belt = make_sculpt("cyl", (0.02, 0, 0.95), (0.245, 0.225, 0.035), mat=mat_leather, disp=0.01)

    # Compact weathered rucksack + draped climbing rope
    pack = make_sculpt("sphere", (-0.25, 0, 1.18), (0.17, 0.19, 0.28), rot=(0, -0.1, 0), mat=mat_leather, disp=0.04)
    add_bezier_tentacle("RopeLoop", [(-0.34, -0.10, 1.28), (-0.42, -0.12, 1.08), (-0.34, -0.06, 0.92), (-0.28, 0.04, 1.08)], 0.032, 0.032, mat_fur)

    # Deep draped parka hood + shaggy fur rim + shadowed face + glowing goggle lens
    hood = make_sculpt("sphere", (0.06, 0, 1.60), (0.21, 0.20, 0.23), mat=mat_parka, disp=0.03)
    fur = make_sculpt("torus", (0.16, 0, 1.59), (0.16, 0.15, 0.14), rot=(0, math.pi / 2 - 0.12, 0), mat=mat_fur, disp=0.035)
    face = make_sculpt("sphere", (0.14, 0, 1.58), (0.13, 0.13, 0.15), mat=mat_pants, disp=0.0)
    goggle = make_sculpt("cyl", (0.24, -0.04, 1.62), (0.045, 0.045, 0.03), rot=(0, math.pi / 2, 0), mat=mat_goggles, disp=0.0)
    add_bezier_tentacle("ScarfTail", [(-0.08, -0.08, 1.42), (-0.28, -0.06, 1.38), (-0.48, -0.04, 1.30)], 0.06, 0.035, mat_scarf)

    # Tapered legs & boots
    leg_l = make_sculpt("cone", (0, 0.08, 0.42), (0.095, 0.095, 0.34), rot=(math.pi, 0, 0), mat=mat_pants, disp=0.02)
    boot_l = make_sculpt("sphere", (0.06, 0.08, 0.09), (0.14, 0.08, 0.085), mat=mat_leather, disp=0.015)
    boot_l.parent = leg_l
    boot_l.matrix_parent_inverse = leg_l.matrix_world.inverted()

    leg_r = make_sculpt("cone", (0, -0.08, 0.42), (0.095, 0.095, 0.34), rot=(math.pi, 0, 0), mat=mat_pants, disp=0.02)
    boot_r = make_sculpt("sphere", (0.06, -0.08, 0.09), (0.14, 0.08, 0.085), mat=mat_leather, disp=0.015)
    boot_r.parent = leg_r
    boot_r.matrix_parent_inverse = leg_r.matrix_world.inverted()

    # Articulated front arm + curved steel ice pick
    arm_pivot = bpy.data.objects.new("ArmPivot", None)
    bpy.context.collection.objects.link(arm_pivot)
    arm_pivot.location = (0.04, -0.22, 1.32)
    arm = make_sculpt("cone", (0.09, -0.22, 1.08), (0.085, 0.085, 0.25), rot=(math.pi, 0.22, 0), mat=mat_parka, disp=0.025)
    mitten = make_sculpt("sphere", (0.16, -0.22, 0.85), (0.08, 0.075, 0.08), mat=mat_leather, disp=0.015)
    handle = make_sculpt("cyl", (0.34, -0.22, 0.82), (0.022, 0.022, 0.28), rot=(0, math.radians(78), 0), mat=mat_leather, disp=0.0)
    add_bezier_tentacle("PickBlade", [(0.54, -0.22, 0.96), (0.58, -0.22, 0.82), (0.50, -0.22, 0.62)], 0.028, 0.008, mat_steel)
    pick_blade = bpy.context.active_object
    for p in (arm, mitten, handle, pick_blade):
        p.parent = arm_pivot
        p.matrix_parent_inverse = arm_pivot.matrix_world.inverted()

    # Dramatic chiaroscuro rim lighting (looks moody & gritty, not bright plastic!)
    add_light("ExpRimTop", "AREA", (2.6, -2.5, 4.0), target=(0, 0, 1.0), energy=360, color=(0.76, 0.88, 0.98), size=1.8)
    add_light("ExpRimBack", "AREA", (-3.4, -1.5, 3.0), target=(0, 0, 1.0), energy=290, color=(0.95, 0.56, 0.32), size=1.4)
    add_light("ExpFill", "AREA", (0.5, -5.2, 1.4), target=(0, 0, 1.0), energy=65, color=(0.55, 0.66, 0.76), size=2.4)

    poses = [
        ("explorer_0.png",     0.0,   0.0,   0.0,   0.0),
        ("explorer_1.png",     0.34, -0.34,  0.04, -0.18),
        ("explorer_2.png",     0.0,   0.0,   0.0,   0.08),
        ("explorer_3.png",    -0.34,  0.34,  0.04,  0.22),
        ("explorer_swing.png", 0.20, -0.20,  0.02, -1.30),
    ]
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "explorer.blend"))

    for fname, rl, rr, bob, arm_rot in poses:
        leg_l.rotation_euler = (math.pi, rl, 0)
        leg_r.rotation_euler = (math.pi, rr, 0)
        torso.location.z = 1.06 + bob
        shoulders.location.z = 1.38 + bob
        hood.location.z = 1.60 + bob
        fur.location.z = 1.59 + bob
        face.location.z = 1.58 + bob
        goggle.location.z = 1.62 + bob
        arm_pivot.rotation_euler = (0, arm_rot, 0)
        sc.render.filepath = os.path.join(OUT_RENDERS, fname)
        bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# PROP REVIEW RENDERS (v5.4): the real exported .glb beside the code-built boxes it replaced
# ---------------------------------------------------------------------------
MODELS_DIR = os.path.join(os.path.dirname(ROOT), "assets", "models")

# What world_builder.gd used to assemble for each prop: (size x,y,z in game space, centre, z-rotation deg, sRGB colour, metallic)
OLD_BOXES = {
    "prop_camp_sled": [((1.65, 0.20, 0.85), (0.0, 0.22, 0.0), -11.0, (0.22, 0.15, 0.10), 0.0)],
    "prop_camp_specimen_tarp": [((1.75, 0.52, 0.92), (0.0, 0.26, 0.0), 3.0, (0.22, 0.25, 0.22), 0.0)],
    "prop_camp_workbench": [((1.18, 0.64, 0.72), (0.0, 0.32, -0.10), 0.0, (0.20, 0.14, 0.09), 0.0),
                            ((1.24, 0.07, 0.76), (0.0, 0.67, -0.10), 0.0, (0.11, 0.12, 0.14), 0.82),
                            ((0.28, 0.26, 0.28), (-0.34, 0.82, -0.05), 0.0, (0.16, 0.18, 0.20), 0.88),
                            ((0.18, 0.24, 0.18), (0.28, 0.81, -0.06), 0.0, (0.76, 0.56, 0.22), 0.88)],
    "prop_camp_cairn": [((1.20, 1.65, 1.10), (0.0, 0.82, 0.0), 7.0, (0.08, 0.10, 0.12), 0.05),
                        ((0.78, 1.15, 0.70), (-0.42, 0.58, 0.18), -12.0, (0.11, 0.14, 0.17), 0.04),
                        ((0.05, 2.35, 0.05), (0.22, 1.18, 0.12), -6.0, (0.28, 0.20, 0.12), 0.0)],
}


def _review_stage(height):
    """Snow floor, cold key from the upper left, warm lamp fill from the lower right: the game's two-light chiaroscuro."""
    sc = reset_scene(w=960, h=720, samples=48)
    sc.view_settings.exposure = 0.6
    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0, 0, 0))
    bpy.context.active_object.data.materials.append(make_pbr("ReviewSnow", (0.55, 0.62, 0.70), roughness=0.9, bump_str=0.0))
    span = max(1.4, height)
    add_persp_cam(loc=(span * 1.05, -span * 2.9, span * 0.95), target=(0, 0, height * 0.42), lens=58.0)
    add_light("Key", "AREA", (-3.0, -2.5, 4.2), target=(0, 0, 0.4), energy=520, color=(0.62, 0.80, 1.0), size=2.2)
    add_light("Lamp", "POINT", (1.9, -1.9, 0.75), energy=95, color=(1.0, 0.66, 0.30), size=0.12)
    add_light("Rim", "AREA", (1.5, 3.2, 2.4), target=(0, 0, 0.5), energy=240, color=(0.50, 0.72, 1.0), size=1.5)
    return sc


def render_prop_reviews(names, out_dir=None):
    """For each prop name (file stem in assets/models): <name>_before.png (old boxes) and <name>_after.png (the .glb)."""
    out_dir = out_dir or OUT_RENDERS
    os.makedirs(out_dir, exist_ok=True)
    for name in names:
        boxes = OLD_BOXES.get(name, [])
        height = max([c[1] + s[1] * 0.5 for (s, c, _r, _col, _m) in boxes] or [1.6])
        for stage in ("before", "after"):
            if stage == "before" and not boxes:
                continue
            sc = _review_stage(height)
            if stage == "before":
                for i, (size, centre, rz, col, metal) in enumerate(boxes):
                    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(centre[0], -centre[2], centre[1]))
                    ob = bpy.context.active_object
                    ob.scale = (size[0], size[2], size[1])
                    ob.rotation_euler = (0.0, -math.radians(rz), 0.0)
                    lin = tuple(c ** 2.2 for c in col)
                    ob.data.materials.append(make_pbr("Old%d" % i, lin, roughness=0.88 if metal < 0.5 else 0.4, metallic=metal, bump_str=0.0))
            else:
                bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS_DIR, name + ".glb"))
            sc.render.filepath = os.path.join(out_dir, "%s_%s.png" % (name, stage))
            bpy.ops.render.render(write_still=True)
            print("[RENDER] %s" % sc.render.filepath)


if __name__ == "__main__":
    import sys
    _argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if _argv and _argv[0] == "props":
        # blender -b --python blender/render_assets.py -- props <out_dir> prop_camp_sled ...
        # Renders review stills only; the legacy scene builders below (which rewrite blender/scenes/*.blend) do not run.
        render_prop_reviews(_argv[2:], _argv[1])
        sys.exit(0)
    build_camp_scene()
    build_ruins_scene()
    build_gate_scene()
    build_shoggoth_sprite()
    build_explorer_sprites()
    print("=== ALL V2 BLENDER CYCLES RENDERS COMPLETE ===")
