"""
Blender 4.0 Cycles Polish Asset Pipeline for 'At the Mountains of Madness'
---------------------------------------------------------------------------
Renders:
  1) Seamless alternate backdrops: bg_glacier.png (open ridge, no tents) & bg_ruins_b.png (leaning obelisk hall)
  2) Foreground 2.5D parallax silhouettes: fg_arch.png & fg_ice.png
  3) Real 3D props & hazards replacing all 2D canvas placeholders:
     prop_pickaxe.png, prop_specimen.png, prop_crate.png, prop_tendril_0/1.png, prop_icicle.png
  4) 4-frame cyclic animated wet tarry Shoggoth: shoggoth_0..3.png

Run with:
  blender --background --python blender/render_polish.py
"""

import math
import os
import random
import sys
import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
if ROOT not in sys.path:
    sys.path.insert(0, ROOT)

from render_assets import (
    OUT_RENDERS,
    OUT_SCENES,
    reset_scene,
    add_persp_cam,
    add_light,
    set_smooth,
    add_displace,
    add_bezier_tentacle,
    make_stratified_rock_mat,
    make_snow_mat,
    make_pbr,
)


# ---------------------------------------------------------------------------
# 1. OPEN GLACIAL RIDGE BACKDROP (Outdoor non-camp zones: ridge/wreck/specimen)
# ---------------------------------------------------------------------------
def build_glacier_scene():
    sc = reset_scene(960, 540, samples=40, transparent=False)
    add_persp_cam(loc=(0, -13.5, 2.45), target=(0, 1.5, 2.05), lens=42.0)

    mat_snow = make_snow_mat("GlacierSnow")
    mat_rock = make_stratified_rock_mat("GlacierBasalt", frost_amount=0.52, base_col=(0.028, 0.036, 0.046), rust=0.06)
    mat_ice = make_pbr("BlueIce", (0.36, 0.56, 0.68), roughness=0.14, coat=0.9, bump_scale=7.0, bump_str=0.35)

    # Wind-carved snowfield floor (matching bg_camp horizon & floor level!)
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=70, y_subdivisions=36, size=28, location=(0, 1.5, -0.05))
    ground = bpy.context.active_object
    ground.scale = (1.15, 0.65, 1.0)
    add_displace(ground, "SnowDrift", "CLOUDS", noise_scale=1.6, strength=0.32, subdiv=0)
    set_smooth(ground)
    ground.data.materials.append(mat_snow)

    # Distant towering jagged Mountains of Madness peaks (rough stratified basalt ridges!)
    peaks = [
        (-8.4, 8.6, 8.2, 4.4), (-3.8, 9.8, 9.8, 5.2), (1.0, 10.6, 11.2, 5.4),
        (5.6, 9.2, 9.0, 4.6), (9.4, 8.4, 7.8, 4.2),
    ]
    for i, (px, py, ph, pr) in enumerate(peaks):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=pr, location=(px, py, ph * 0.25))
        pk = bpy.context.active_object
        pk.scale = (1.15, 0.72, ph / pr * 0.85)
        pk.rotation_euler = (0.04, (i - 2) * 0.08, i * 0.7)
        add_displace(pk, f"Pk_{i}", "STUCCI", noise_scale=0.85, strength=1.25, subdiv=1)
        set_smooth(pk)
        pk.data.materials.append(mat_rock)

    # Low rugged frost-dusted rock outcrops & broken basalt slabs (no smooth cones!)
    for i, (ix, iy, sx, sz, tilt) in enumerate([(-5.2, 3.8, 1.5, 1.15, 0.22), (1.6, 4.4, 1.8, 0.95, -0.18), (6.0, 3.6, 1.4, 1.25, -0.26)]):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1.0, location=(ix, iy, sz * 0.35))
        sr = bpy.context.active_object
        sr.scale = (sx, 0.85, sz)
        sr.rotation_euler = (0.12, tilt, i * 0.9)
        add_displace(sr, f"Outcrop_{i}", "STUCCI", noise_scale=0.55, strength=0.42, subdiv=1)
        set_smooth(sr)
        sr.data.materials.append(mat_rock)

    add_light("MoonKey", "SPOT", (-6.0, -7.0, 9.5), target=(0, 3.0, 1.5), energy=2600, color=(0.68, 0.80, 0.92), size=2.6, spot_deg=72)
    add_light("SkyRim", "AREA", (4.5, -5.0, 7.2), target=(0, 2.5, 2.0), energy=560, color=(0.54, 0.68, 0.82), size=7.5)
    add_light("SnowBounce", "AREA", (0, -6.5, 1.1), target=(0, 2.5, 1.8), energy=170, color=(0.46, 0.58, 0.70), size=9.0)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "glacier.blend"))
    sc.render.filepath = os.path.join(OUT_RENDERS, "bg_glacier.png")
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# 2. ALTERNATE CYCLOPEAN RUINS HALL (Leaning pentagonal monoliths & vaults)
# ---------------------------------------------------------------------------
def build_ruins_b_scene():
    sc = reset_scene(960, 540, samples=40, transparent=False)
    add_persp_cam(loc=(0, -13.5, 2.45), target=(0, 1.5, 2.05), lens=42.0)

    mat_stone = make_stratified_rock_mat("RuinsBStone", frost_amount=0.38, base_col=(0.026, 0.032, 0.038), rust=0.28)
    mat_dark = make_stratified_rock_mat("RuinsBDark", frost_amount=0.18, base_col=(0.015, 0.019, 0.024), rust=0.15)
    mat_ice = make_pbr("RuinsBIce", (0.50, 0.68, 0.78), roughness=0.12, coat=0.9, bump_scale=9.0, bump_str=0.22)

    bpy.ops.mesh.primitive_grid_add(x_subdivisions=70, y_subdivisions=36, size=24, location=(0, 1.0, -0.05))
    fl = bpy.context.active_object
    fl.scale = (1.15, 0.6, 1.0)
    add_displace(fl, "FlB", "STUCCI", noise_scale=1.1, strength=0.18, subdiv=0)
    set_smooth(fl)
    fl.data.materials.append(mat_stone)

    bpy.ops.mesh.primitive_grid_add(x_subdivisions=72, y_subdivisions=42, size=26, location=(0, 3.8, 3.6), rotation=(math.pi / 2, 0, 0))
    wl = bpy.context.active_object
    wl.scale = (1.05, 1.0, 0.55)
    add_displace(wl, "WlB", "STUCCI", noise_scale=1.05, strength=0.58, subdiv=0)
    set_smooth(wl)
    wl.data.materials.append(mat_dark)

    # Leaning pentagonal broken monoliths + recessed carved bas-relief niches
    for i, (px, tilt, h) in enumerate([(-5.2, 0.14, 6.2), (-1.4, -0.08, 6.8), (2.4, 0.11, 5.4), (5.8, -0.15, 6.5)]):
        bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.68, depth=h, location=(px, 2.2, h * 0.45))
        ob = bpy.context.active_object
        ob.rotation_euler = (0, tilt, i * 0.4)
        add_displace(ob, f"Ob_{i}", "STUCCI", noise_scale=0.65, strength=0.14, subdiv=2)
        set_smooth(ob)
        ob.data.materials.append(mat_stone)

    # Central broken five-pointed recessed relief slab
    bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=1.55, depth=0.45, location=(0.5, 3.25, 2.75), rotation=(math.pi / 2, 0, 0.18))
    sl = bpy.context.active_object
    add_displace(sl, "ReliefB", "CLOUDS", noise_scale=0.55, strength=0.12, subdiv=2)
    set_smooth(sl)
    sl.data.materials.append(mat_stone)

    # Fallen rubble blocks along the back wall
    rng = random.Random(404)
    for rx, ry, rs in [(-3.2, 2.0, 0.72), (0.2, 2.2, 0.55), (3.9, 1.9, 0.85)]:
        bpy.ops.mesh.primitive_cube_add(size=rs, location=(rx, ry, rs * 0.42))
        rb = bpy.context.active_object
        rb.rotation_euler = (0.15, 0.28, rng.uniform(0, 3))
        add_displace(rb, "Rb", "STUCCI", noise_scale=0.6, strength=0.16, subdiv=2)
        set_smooth(rb)
        rb.data.materials.append(mat_stone)

    for i in range(28):
        ix = rng.uniform(-7.8, 7.8)
        ih = rng.uniform(0.55, 1.9)
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.015, radius2=rng.uniform(0.06, 0.13), depth=ih, location=(ix, rng.uniform(0.6, 2.4), 6.8 - ih * 0.5))
        set_smooth(bpy.context.active_object)
        bpy.context.active_object.data.materials.append(mat_ice)

    add_light("VaultB1", "SPOT", (-3.8, -3.5, 7.8), target=(-3.0, 2.4, 1.6), energy=2200, color=(0.64, 0.78, 0.88), size=1.5, spot_deg=58)
    add_light("VaultB2", "SPOT", (1.2, -3.5, 7.8), target=(0.8, 2.4, 1.8), energy=2400, color=(0.68, 0.80, 0.88), size=1.5, spot_deg=56)
    add_light("VaultB3", "SPOT", (5.2, -3.5, 7.8), target=(4.5, 2.4, 1.6), energy=1900, color=(0.62, 0.76, 0.86), size=1.5, spot_deg=58)
    add_light("FloorFillB", "AREA", (0, -5.0, 0.9), target=(0, 2.0, 1.8), energy=220, color=(0.45, 0.56, 0.65), size=8.0)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "ruins_b.blend"))
    sc.render.filepath = os.path.join(OUT_RENDERS, "bg_ruins_b.png")
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# 3. FOREGROUND 2.5D PARALLAX SILHOUETTES (fg_arch & fg_ice)
# ---------------------------------------------------------------------------
def build_foreground_silhouettes():
    # A) Dark jagged basalt foreground archway pillar
    sc = reset_scene(320, 540, samples=32, transparent=True)
    add_persp_cam(loc=(0, -8.5, 2.5), target=(0, 0, 2.5), lens=45.0)
    mat_fg = make_stratified_rock_mat("FgBasalt", frost_amount=0.22, base_col=(0.008, 0.011, 0.015), rust=0.05)

    bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.72, depth=7.2, location=(0, 0, 2.6))
    p = bpy.context.active_object
    p.scale = (0.9, 0.75, 1.0)
    p.rotation_euler = (0, 0.04, 0.3)
    add_displace(p, "FgDisp", "STUCCI", noise_scale=0.65, strength=0.26, subdiv=3)
    set_smooth(p)
    p.data.materials.append(mat_fg)

    # Jutting arch corbel at top
    bpy.ops.mesh.primitive_cube_add(size=1.4, location=(0.55, 0, 5.1))
    cb = bpy.context.active_object
    cb.scale = (1.1, 0.7, 0.85)
    cb.rotation_euler = (0, -0.35, 0)
    add_displace(cb, "CbDisp", "STUCCI", noise_scale=0.55, strength=0.22, subdiv=2)
    set_smooth(cb)
    cb.data.materials.append(mat_fg)

    add_light("FgRim", "AREA", (2.5, 1.8, 3.8), target=(0, 0, 2.5), energy=260, color=(0.55, 0.72, 0.86), size=3.5)
    add_light("FgFill", "AREA", (-2.0, -4.0, 2.5), target=(0, 0, 2.5), energy=38, color=(0.35, 0.45, 0.55), size=4.0)
    sc.render.filepath = os.path.join(OUT_RENDERS, "fg_arch.png")
    bpy.ops.render.render(write_still=True)

    # B) Dark frost-rimmed foreground jagged ice crag
    sc = reset_scene(340, 240, samples=32, transparent=True)
    add_persp_cam(loc=(0, -6.5, 0.9), target=(0, 0, 0.85), lens=45.0)
    mat_crag = make_stratified_rock_mat("FgIceCrag", frost_amount=0.55, base_col=(0.012, 0.018, 0.025), rust=0.0)
    for ix, iz, ir, ih, tilt in [(-0.8, 0.55, 0.95, 1.6, 0.3), (0.2, 0.75, 1.1, 2.2, -0.18), (1.1, 0.45, 0.85, 1.35, -0.35)]:
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=ir, radius2=0.12, depth=ih, location=(ix, 0, iz))
        cr = bpy.context.active_object
        cr.rotation_euler = (0.08, tilt, ix)
        add_displace(cr, "CrDisp", "CLOUDS", noise_scale=0.55, strength=0.22, subdiv=2)
        set_smooth(cr)
        cr.data.materials.append(mat_crag)
    add_light("IceRim", "AREA", (0, 2.0, 3.5), target=(0, 0, 0.8), energy=280, color=(0.62, 0.80, 0.95), size=4.0)
    add_light("IceFill", "AREA", (-2.0, -4.5, 1.8), target=(0, 0, 0.8), energy=45, color=(0.40, 0.52, 0.65), size=4.0)
    sc.render.filepath = os.path.join(OUT_RENDERS, "fg_ice.png")
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# 4. 3D CYCLES PROPS & HAZARDS (Replacing every flat 2D canvas placeholder!)
# ---------------------------------------------------------------------------
def build_props_and_hazards():
    # Shared prop camera + moody studio lights helper
    def prop_setup(w, h, cam_loc=(0, -4.6, 0.72), target=(0, 0, 0.55), lens=50.0, samples=38):
        sc = reset_scene(w, h, samples=samples, transparent=True)
        add_persp_cam(loc=cam_loc, target=target, lens=lens)
        add_light("PKey", "AREA", (-2.2, -3.0, 3.2), target=target, energy=260, color=(0.82, 0.90, 1.0), size=2.2)
        add_light("PRim", "AREA", (2.4, 1.6, 2.4), target=target, energy=190, color=(0.58, 0.78, 0.94), size=2.0)
        add_light("PFill", "AREA", (0.5, -3.2, 0.6), target=target, energy=55, color=(0.75, 0.68, 0.58), size=2.5)
        return sc

    # A) prop_pickaxe.png — Wrecked wooden sled runner + upright steel Ice Pick driven into snow!
    sc = prop_setup(300, 240, cam_loc=(0, -4.2, 0.65), target=(0, 0, 0.52))
    mat_snow = make_snow_mat("PropSnow")
    mat_wood = make_pbr("SledWood", (0.12, 0.075, 0.045), roughness=0.78, bump_scale=18.0, bump_str=0.45)
    mat_steel = make_pbr("AxeSteel", (0.68, 0.74, 0.80), roughness=0.22, metallic=0.94, bump_scale=22.0, bump_str=0.12)
    mat_rope = make_pbr("Rope", (0.42, 0.36, 0.26), roughness=0.92, bump_scale=24.0, bump_str=0.35)

    # Snow mound base
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1.0, location=(0, 0, 0.02))
    sm = bpy.context.active_object; sm.scale = (1.15, 0.75, 0.22)
    add_displace(sm, "SM", "CLOUDS", 0.55, 0.08, 1); set_smooth(sm); sm.data.materials.append(mat_snow)

    # Splintered wooden sled beams
    for loc, scl, rot in [
        ((-0.25, 0.12, 0.22), (1.35, 0.10, 0.08), (0.05, 0.18, 0.22)),
        ((-0.15, -0.08, 0.18), (1.10, 0.09, 0.07), (-0.08, -0.14, -0.18)),
        ((-0.55, 0.02, 0.32), (0.45, 0.08, 0.08), (0.2, 0.65, 0.1)),
    ]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
        b = bpy.context.active_object; b.scale = scl; b.rotation_euler = rot
        set_smooth(b); b.data.materials.append(mat_wood)

    # Coiled expedition rope
    bpy.ops.mesh.primitive_torus_add(major_radius=0.22, minor_radius=0.045, location=(-0.48, -0.16, 0.22), rotation=(1.1, 0.2, 0.1))
    bpy.context.active_object.data.materials.append(mat_rope)

    # Upright wooden-handled steel Ice Pick driven into the ice!
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.036, depth=1.18, location=(0.24, -0.05, 0.66), rotation=(0.05, -0.26, 0))
    sh = bpy.context.active_object; set_smooth(sh); sh.data.materials.append(mat_wood)
    pick_pts = [(0.16, -0.05, 1.18), (0.39, -0.05, 1.24), (0.64, -0.05, 1.14), (0.78, -0.05, 0.96)]
    add_bezier_tentacle("PickBlade", pick_pts, rad_start=0.042, rad_end=0.008, mat=mat_steel)
    add_bezier_tentacle("PickAdze", [(0.38, -0.05, 1.23), (0.14, -0.05, 1.28), (0.04, -0.05, 1.25)], rad_start=0.045, rad_end=0.018, mat=mat_steel)

    sc.render.filepath = os.path.join(OUT_RENDERS, "prop_pickaxe.png")
    bpy.ops.render.render(write_still=True)

    # B) prop_specimen.png — Torn frost-stiffened canvas tarp over dark five-fold Elder Thing specimen!
    sc = prop_setup(320, 220, cam_loc=(0, -4.4, 0.85), target=(0, 0, 0.42))
    mat_tarp = make_pbr("CanvasTarp", (0.24, 0.23, 0.17), roughness=0.92, bump_scale=16.0, bump_str=0.35)
    mat_elder = make_stratified_rock_mat("ElderFossil", frost_amount=0.42, base_col=(0.032, 0.044, 0.040), rust=0.18)
    mat_tent = make_pbr("ElderTip", (0.08, 0.10, 0.09), roughness=0.45, coat=0.4, bump_scale=14.0, bump_str=0.4)

    # Ridged barrel-shaped Elder Thing torso lying in snow
    bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.36, depth=1.35, location=(0.15, 0, 0.36), rotation=(0, math.pi / 2 - 0.12, 0.15))
    eb = bpy.context.active_object
    add_displace(eb, "EB", "STUCCI", 0.45, 0.09, 2); set_smooth(eb); eb.data.materials.append(mat_elder)

    # Five-pointed star head & folded leathery wings emerging from beneath the tarp
    for k in range(5):
        ang = k * (2 * math.pi / 5)
        add_bezier_tentacle(
            f"StarArm_{k}",
            [(0.82, 0, 0.42), (0.98, math.cos(ang) * 0.18, 0.44 + math.sin(ang) * 0.22), (1.10, math.cos(ang) * 0.28, 0.40 + math.sin(ang) * 0.30)],
            rad_start=0.075, rad_end=0.018, mat=mat_tent
        )

    # Draped frost-covered canvas tarp pulled half back over left end
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=24, y_subdivisions=18, size=1.6, location=(-0.38, 0, 0.56))
    tp = bpy.context.active_object; tp.scale = (0.85, 0.65, 1.0); tp.rotation_euler = (0.38, 0.28, -0.1)
    add_displace(tp, "TarpFold", "CLOUDS", 0.72, 0.22, 1); set_smooth(tp); tp.data.materials.append(mat_tarp)

    sc.render.filepath = os.path.join(OUT_RENDERS, "prop_specimen.png")
    bpy.ops.render.render(write_still=True)

    # C) prop_crate.png — Iron-banded wooden expedition supply crate + crimson flare sticks
    sc = prop_setup(240, 220, cam_loc=(0, -3.6, 0.78), target=(0, 0, 0.42))
    mat_wood = make_pbr("CrateWood", (0.14, 0.088, 0.052), roughness=0.82, bump_scale=20.0, bump_str=0.48)
    mat_iron = make_pbr("CrateIron", (0.09, 0.10, 0.11), roughness=0.45, metallic=0.85, bump_scale=16.0, bump_str=0.2)
    mat_flare = make_pbr("FlareRed", (0.68, 0.08, 0.06), roughness=0.35, emission=(0.95, 0.15, 0.08), em_str=1.6)

    bpy.ops.mesh.primitive_cube_add(size=0.88, location=(0, 0, 0.44), rotation=(0, 0, 0.28))
    cr = bpy.context.active_object
    bev = cr.modifiers.new("B", type="BEVEL"); bev.width = 0.04; bev.segments = 2
    set_smooth(cr); cr.data.materials.append(mat_wood)

    # Iron corner bands
    for z in (0.16, 0.72):
        bpy.ops.mesh.primitive_cube_add(size=0.91, location=(0, 0, z), rotation=(0, 0, 0.28))
        bd = bpy.context.active_object; bd.scale = (1.0, 1.0, 0.09); bd.data.materials.append(mat_iron)

    # Two crimson flares resting on top of crate
    for fx, fy, rotz in [(0.08, -0.05, 0.65), (-0.06, 0.04, 0.35)]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.045, depth=0.44, location=(fx, fy, 0.93), rotation=(math.pi / 2, 0, rotz))
        fl = bpy.context.active_object; set_smooth(fl); fl.data.materials.append(mat_flare)

    sc.render.filepath = os.path.join(OUT_RENDERS, "prop_crate.png")
    bpy.ops.render.render(write_still=True)

    # D) prop_tendril_0.png & prop_tendril_1.png — Wet glistening tarry Shoggoth floor tendrils!
    for fidx, sway in enumerate([-0.24, 0.26]):
        sc = prop_setup(220, 320, cam_loc=(0, -4.4, 0.95), target=(0, 0, 0.92), samples=36)
        mat_tar = make_pbr("TenTar", (0.010, 0.012, 0.015), roughness=0.09, coat=0.96, bump_scale=9.0, bump_str=0.85)
        mat_eye = make_pbr("TenEye", (0.85, 0.08, 0.04), roughness=0.05, coat=1.0, emission=(1.0, 0.14, 0.06), em_str=3.5)

        pts = [
            (0.0, 0.0, 0.0),
            (sway * 0.45, -0.08, 0.55),
            (sway * 1.15, -0.14, 1.15),
            (sway * 0.55, -0.06, 1.65),
            (-sway * 0.35, 0.0, 2.02),
        ]
        add_bezier_tentacle("MainTendril", pts, rad_start=0.22, rad_end=0.032, mat=mat_tar)
        # Secondary curling whip offshoot
        sub_pts = [
            (sway * 0.5, -0.05, 0.65),
            (sway * 0.5 - 0.38, -0.12, 1.05),
            (sway * 0.5 - 0.52, -0.08, 1.42),
        ]
        add_bezier_tentacle("SubTendril", sub_pts, rad_start=0.10, rad_end=0.015, mat=mat_tar)
        # Organic wet protoplasm base mound
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=0.42, location=(0, 0, 0.12))
        bm = bpy.context.active_object; bm.scale = (1.15, 0.85, 0.48)
        add_displace(bm, "BM", "STUCCI", 0.4, 0.14, 1); set_smooth(bm); bm.data.materials.append(mat_tar)
        # Tiny glistening crimson eyes near the tip
        for ex, ez, er in [(sway * 0.85, 1.45, 0.048), (sway * 0.42 - 0.04, 1.72, 0.036)]:
            bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=er, location=(ex, -0.15, ez))
            bpy.context.active_object.data.materials.append(mat_eye)

        sc.render.filepath = os.path.join(OUT_RENDERS, f"prop_tendril_{fidx}.png")
        bpy.ops.render.render(write_still=True)

    # E) prop_icicle.png — Jagged translucent blue-white ceiling icicle spear
    sc = prop_setup(140, 280, cam_loc=(0, -3.8, 0.0), target=(0, 0, 0.0), samples=32)
    mat_ic = make_pbr("SpearIce", (0.58, 0.78, 0.88), roughness=0.09, coat=0.98, bump_scale=10.0, bump_str=0.25, emission=(0.25, 0.42, 0.52), em_str=0.22)
    bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=0.02, radius2=0.28, depth=2.1, location=(0, 0, 0.0))
    ic = bpy.context.active_object
    add_displace(ic, "IcDisp", "CLOUDS", 0.55, 0.08, 2); set_smooth(ic); ic.data.materials.append(mat_ic)
    for ox, oz, oh in [(-0.18, 0.45, 0.85), (0.16, 0.55, 0.72)]:
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.012, radius2=0.11, depth=oh, location=(ox, -0.05, oz))
        s = bpy.context.active_object; set_smooth(s); s.data.materials.append(mat_ic)
    sc.render.filepath = os.path.join(OUT_RENDERS, "prop_icicle.png")
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# 5. 4-FRAME ANIMATED CYCLES SHOGGOTH (Writhing tentacles & shifting eyes!)
# ---------------------------------------------------------------------------
def build_animated_shoggoth():
    for frame in range(4):
        phase = (frame / 4.0) * math.pi * 2.0
        sc = reset_scene(480, 480, samples=42, transparent=True)
        add_persp_cam(loc=(0, -7.8, 1.65), target=(0, 0, 1.48), lens=50.0)

        mat_tar = make_pbr("WetTar", (0.010, 0.012, 0.015), roughness=0.10, coat=0.95, bump_scale=7.5, bump_str=0.95)
        mat_socket = make_pbr("Socket", (0.025, 0.010, 0.010), roughness=0.22, coat=0.8, bump_scale=12.0, bump_str=0.6)
        mat_eye_pale = make_pbr("PaleEye", (0.62, 0.64, 0.58), roughness=0.05, coat=1.0, bump_str=0, emission=(0.45, 0.48, 0.42), em_str=0.35)
        mat_eye_red = make_pbr("RedEye", (0.65, 0.05, 0.03), roughness=0.05, coat=1.0, bump_str=0, emission=(0.95, 0.12, 0.06), em_str=2.0)
        mat_pupil = make_pbr("Pupil", (0.005, 0.005, 0.005), roughness=0.04, coat=1.0, bump_str=0)

        # Undulating protoplasmic core lobes
        base_lobes = [
            (0.0, 0.0, 1.45, 1.15), (-0.72, -0.08, 1.05, 0.88), (0.78, -0.10, 1.08, 0.85),
            (0.12, -0.25, 2.08, 0.72), (-0.42, -0.20, 1.98, 0.68), (0.58, 0.08, 0.58, 0.74),
            (-0.82, 0.10, 0.52, 0.72), (0.0, -0.32, 0.76, 0.88),
        ]
        for i, (lx, ly, lz, lr) in enumerate(base_lobes):
            dx = math.sin(phase + i * 1.1) * 0.09
            dz = math.cos(phase + i * 0.9) * 0.08
            dr = lr * (1.0 + math.sin(phase + i * 1.4) * 0.07)
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=dr, location=(lx + dx, ly, lz + dz))
            lb = bpy.context.active_object
            add_displace(lb, f"Lb_{i}", "STUCCI", noise_scale=0.48, strength=0.36, subdiv=1)
            set_smooth(lb)
            lb.data.materials.append(mat_tar)

        # 14 writhing animated curved Bézier tentacles!
        rng = random.Random(1931)
        for i in range(14):
            ang = (i / 14.0) * math.pi * 2.0
            sx = math.cos(ang) * 0.95
            sz = 1.35 + math.sin(ang) * 0.82
            w1 = math.sin(phase + i * 0.85) * 0.28
            w2 = math.cos(phase + i * 0.85) * 0.26
            r_mid = 1.45 + rng.uniform(0.1, 0.35)
            r_tip = 2.05 + rng.uniform(0.15, 0.45)
            pts = [
                (sx * 0.8, rng.uniform(-0.2, 0.2), sz),
                (math.cos(ang + w1 * 0.45) * r_mid, rng.uniform(-0.35, 0.15), 1.35 + math.sin(ang + w1 * 0.45) * r_mid * 0.82),
                (math.cos(ang - w2 * 0.55) * r_tip, rng.uniform(-0.45, 0.10), 1.35 + math.sin(ang - w2 * 0.55) * r_tip * 0.82),
            ]
            add_bezier_tentacle(f"ShTen_{i}", pts, rad_start=0.16, rad_end=0.018, mat=mat_tar)

        # Recessed blinking / shifting eyes embedded in wet flesh sockets
        eyes = [
            (-0.42, -0.95, 1.62, 0.11, True), (0.38, -0.92, 1.54, 0.10, True),
            (-0.08, -1.04, 1.24, 0.12, True), (-0.74, -0.78, 1.16, 0.08, False),
            (0.66, -0.80, 1.12, 0.08, False), (0.14, -0.84, 1.98, 0.09, False),
            (-0.26, -0.94, 0.86, 0.08, True), (0.44, -0.84, 0.80, 0.07, False),
            (-0.48, -0.82, 1.96, 0.07, False),
        ]
        for i, (ex, ey, ez, er, is_red) in enumerate(eyes):
            blink = 0.45 + 0.55 * (0.5 + 0.5 * math.sin(phase + i * 1.35))
            bpy.ops.mesh.primitive_torus_add(major_radius=er * 1.18, minor_radius=er * 0.34, location=(ex, ey, ez), rotation=(math.pi / 2, 0, 0))
            sk = bpy.context.active_object; sk.scale = (1.0, 1.0, blink); set_smooth(sk); sk.data.materials.append(mat_socket)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=er * 0.92, location=(ex, ey + 0.02, ez))
            eyo = bpy.context.active_object; eyo.scale = (1.0, 1.0, blink); set_smooth(eyo)
            eyo.data.materials.append(mat_eye_red if is_red else mat_eye_pale)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=er * 0.38, location=(ex + math.sin(phase + i) * 0.015, ey - er * 0.72, ez))
            bpy.context.active_object.data.materials.append(mat_pupil)

        add_light("ShKey", "AREA", (-3.0, -4.5, 4.2), target=(0, 0, 1.4), energy=260, color=(0.75, 0.88, 1.0), size=2.4)
        add_light("ShRim", "AREA", (3.5, 2.5, 3.6), target=(0, 0, 1.5), energy=360, color=(0.55, 0.78, 0.95), size=2.6)
        add_light("ShUnder", "POINT", (0, -2.5, 0.6), energy=75, color=(1.0, 0.22, 0.14), size=0.6)

        if frame == 0:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "shoggoth.blend"))
        sc.render.filepath = os.path.join(OUT_RENDERS, f"shoggoth_{frame}.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    build_glacier_scene()
    build_ruins_b_scene()
    build_foreground_silhouettes()
    build_props_and_hazards()
    build_animated_shoggoth()
    print("=== ALL POLISH CYCLES ASSETS COMPLETE ===")
