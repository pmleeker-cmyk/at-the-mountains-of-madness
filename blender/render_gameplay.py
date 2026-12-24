"""
Blender 4.0 Cycles Gameplay Asset Pipeline for 'At the Mountains of Madness'
----------------------------------------------------------------------------
Renders 4 new physically-based Cycles props for Features #1 & #2:
  1) prop_alcove.png  — Recessed cyclopean basalt shadow alcove (stealth hiding)
  2) prop_icewall.png — Fractured glacial ice blockage (destructible by Charge/Pick)
  3) prop_flask.png   — Weathered 1931 brass kerosene flask (+Heat/+Battery)
  4) prop_charge.png  — Bundled dynamite blasting charge + brass cap & fuse

Run with:
  blender --background --python blender/render_gameplay.py
"""

import math
import os
import sys
import bpy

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
    make_stratified_rock_mat,
    make_pbr,
)


def render_prop_alcove():
    sc = reset_scene(480, 520, samples=36, transparent=True)
    add_persp_cam(loc=(0, -5.8, 1.35), target=(0, 0.2, 1.3), lens=46.0)

    mat_stone = make_stratified_rock_mat("AlcoveStone", frost_amount=0.36, base_col=(0.032, 0.039, 0.046), rust=0.22)
    mat_void = make_pbr("AlcoveShadow", (0.004, 0.006, 0.009), roughness=0.96, bump_scale=5.0, bump_str=0.08)

    # Pitch-black deep recessed back shadow niche filling full arch from floor to lintel
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.45, 1.26))
    back = bpy.context.active_object
    back.scale = (2.15, 0.22, 2.52)
    back.data.materials.append(mat_void)

    # Left & right tapered cyclopean basalt jamb piers
    for sx in (-1.05, 1.05):
        bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.38, depth=2.55, location=(sx, 0.0, 1.28))
        p = bpy.context.active_object
        p.rotation_euler = (0, sx * -0.05, 0.35 if sx < 0 else -0.35)
        add_displace(p, f"Pier_{sx}", "STUCCI", noise_scale=0.65, strength=0.09, subdiv=1)
        set_smooth(p)
        p.data.materials.append(mat_stone)

    # Angled pentagonal lintel capstone crowning the recess
    for side in (-1, 1):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(side * 0.56, -0.04, 2.52))
        cap = bpy.context.active_object
        cap.scale = (0.82, 0.44, 0.24)
        cap.rotation_euler = (0, side * 0.28, 0)
        add_displace(cap, f"Cap_{side}", "STUCCI", noise_scale=0.7, strength=0.07, subdiv=1)
        set_smooth(cap)
        cap.data.materials.append(mat_stone)

    # Keystone emblem at peak
    bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.28, depth=0.34, location=(0, -0.18, 2.66))
    ks = bpy.context.active_object
    ks.rotation_euler = (math.pi / 2, 0, 0)
    set_smooth(ks)
    ks.data.materials.append(mat_stone)

    # Subtle frost-rim directional lights emphasizing the dark recess
    add_light("AlcKey", "AREA", (-2.6, -3.5, 3.8), target=(0, 0, 1.4), energy=320, color=(0.72, 0.86, 0.96), size=2.2)
    add_light("AlcRim", "AREA", (2.8, -2.2, 2.6), target=(0, 0, 1.4), energy=180, color=(0.55, 0.72, 0.88), size=1.8)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "prop_alcove.blend"))
    sc.render.filepath = os.path.join(OUT_RENDERS, "prop_alcove.png")
    bpy.ops.render.render(write_still=True)


def render_prop_icewall():
    sc = reset_scene(460, 520, samples=36, transparent=True)
    add_persp_cam(loc=(0, -5.6, 1.4), target=(0, 0, 1.35), lens=46.0)

    mat_ice = make_pbr("GlacialWallIce", (0.48, 0.72, 0.84), roughness=0.14, coat=0.95, bump_scale=6.0, bump_str=0.38)
    mat_deep = make_pbr("GlacialCore", (0.16, 0.34, 0.48), roughness=0.22, coat=0.75, bump_scale=8.0, bump_str=0.45)
    mat_rock = make_stratified_rock_mat("WallBaseRock", frost_amount=0.55, base_col=(0.03, 0.04, 0.05), rust=0.05)

    # Jagged cluster of fractured ice monoliths & crystalline shards
    shards = [
        (-0.55, 0.10, 1.05, 0.42, 0.36, 1.15, 0.14, mat_deep),
        (-0.12, -0.08, 1.38, 0.52, 0.44, 1.48, -0.07, mat_ice),
        (0.42, 0.06, 1.18, 0.45, 0.38, 1.26, -0.18, mat_ice),
        (0.05, 0.25, 1.55, 0.48, 0.34, 1.52, 0.05, mat_deep),
        (-0.78, -0.14, 0.65, 0.32, 0.28, 0.72, 0.28, mat_ice),
        (0.76, -0.10, 0.70, 0.34, 0.26, 0.78, -0.26, mat_ice),
    ]
    for i, (x, y, z, sx, sy, sz, rot, mat) in enumerate(shards):
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=sx, radius2=sx * 0.22, depth=sz * 2.0, location=(x, y, z))
        sh = bpy.context.active_object
        sh.scale = (1.0, sy / sx, 1.0)
        sh.rotation_euler = (0.08, rot, i * 0.6)
        add_displace(sh, f"Ice_{i}", "STUCCI", noise_scale=0.55, strength=0.16, subdiv=1)
        sh.data.materials.append(mat)

    # Fallen basalt rubble anchoring the base
    for i, (rx, ry, sc_r) in enumerate([(-0.65, -0.28, 0.34), (0.58, -0.24, 0.30)]):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=sc_r, location=(rx, ry, 0.20))
        rk = bpy.context.active_object
        rk.scale = (1.25, 0.9, 0.68)
        add_displace(rk, f"Rk_{i}", "STUCCI", noise_scale=0.5, strength=0.12, subdiv=0)
        set_smooth(rk)
        rk.data.materials.append(mat_rock)

    add_light("IceKey", "AREA", (-2.8, -3.6, 3.8), target=(0, 0, 1.3), energy=460, color=(0.78, 0.92, 1.0), size=2.4)
    add_light("IceBack", "AREA", (1.6, 2.8, 2.2), target=(0, 0, 1.3), energy=420, color=(0.45, 0.80, 0.98), size=2.0)

    sc.render.filepath = os.path.join(OUT_RENDERS, "prop_icewall.png")
    bpy.ops.render.render(write_still=True)


def make_emit(name, color, strength=2.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.22
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return m


def render_prop_flask():
    sc = reset_scene(340, 340, samples=32, transparent=True)
    add_persp_cam(loc=(0.2, -3.4, 0.95), target=(0, 0, 0.52), lens=50.0)

    mat_brass = make_pbr("WeatheredBrass", (0.56, 0.40, 0.16), roughness=0.34, metallic=0.88, bump_scale=12.0, bump_str=0.12)
    mat_leather = make_pbr("FlaskLeather", (0.14, 0.08, 0.05), roughness=0.72, bump_scale=10.0, bump_str=0.22)
    mat_amber = make_emit("KeroseneGlow", (0.95, 0.54, 0.12), strength=2.4)

    # Flattened canteen/flask body
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.44, depth=0.68, location=(0, 0, 0.42))
    body = bpy.context.active_object
    body.scale = (1.0, 0.52, 1.0)
    set_smooth(body)
    body.data.materials.append(mat_brass)

    # Rounded shoulder dome
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=0.44, location=(0, 0, 0.74))
    sh = bpy.context.active_object
    sh.scale = (1.0, 0.52, 0.48)
    set_smooth(sh)
    sh.data.materials.append(mat_brass)

    # Brass neck & knurled cap
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.11, depth=0.26, location=(0, 0, 0.98))
    nk = bpy.context.active_object
    set_smooth(nk)
    nk.data.materials.append(mat_brass)

    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.14, depth=0.11, location=(0, 0, 1.12))
    cap = bpy.context.active_object
    set_smooth(cap)
    cap.data.materials.append(mat_leather)

    # Leather harness band & glowing amber sight-glass strip
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.455, depth=0.16, location=(0, 0, 0.44))
    band = bpy.context.active_object
    band.scale = (1.0, 0.53, 1.0)
    set_smooth(band)
    band.data.materials.append(mat_leather)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, -0.23, 0.46))
    gl = bpy.context.active_object
    gl.scale = (0.10, 0.04, 0.34)
    gl.data.materials.append(mat_amber)

    add_light("FlKey", "AREA", (-2.2, -2.6, 2.6), target=(0, 0, 0.55), energy=260, color=(1.0, 0.90, 0.76), size=1.8)
    add_light("FlRim", "AREA", (2.0, 1.6, 2.0), target=(0, 0, 0.55), energy=200, color=(0.68, 0.85, 1.0), size=1.5)

    sc.render.filepath = os.path.join(OUT_RENDERS, "prop_flask.png")
    bpy.ops.render.render(write_still=True)


def render_prop_charge():
    sc = reset_scene(340, 340, samples=32, transparent=True)
    add_persp_cam(loc=(0.25, -3.2, 0.92), target=(0, 0, 0.40), lens=50.0)

    mat_red = make_pbr("DynamiteWax", (0.64, 0.11, 0.08), roughness=0.46, bump_scale=10.0, bump_str=0.16)
    mat_tape = make_pbr("BlackTape", (0.04, 0.045, 0.05), roughness=0.68, bump_scale=14.0, bump_str=0.18)
    mat_brass = make_pbr("CapBrass", (0.72, 0.56, 0.22), roughness=0.28, metallic=0.92)
    mat_fuse = make_emit("SparkFuse", (1.0, 0.58, 0.18), strength=3.0)

    # 3 bundled dynamite sticks angled slightly for clear silhouette
    offsets = [(-0.13, 0.0, 0.34), (0.13, 0.0, 0.34), (0.0, -0.10, 0.54)]
    for x, y, z in offsets:
        bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.125, depth=1.05, location=(x, y, z))
        st = bpy.context.active_object
        st.rotation_euler = (0.0, math.pi * 0.44, 0.18)
        set_smooth(st)
        st.data.materials.append(mat_red)

    # Two black friction-tape wraps
    for tx in (-0.26, 0.26):
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.27, depth=0.13, location=(tx, -0.03, 0.42))
        tp = bpy.context.active_object
        tp.rotation_euler = (0.0, math.pi * 0.44, 0.18)
        set_smooth(tp)
        tp.data.materials.append(mat_tape)

    # Brass detonator cap + glowing fuse tip
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.055, depth=0.22, location=(0.56, -0.04, 0.58))
    bc = bpy.context.active_object
    bc.rotation_euler = (0.0, math.pi * 0.38, 0.18)
    set_smooth(bc)
    bc.data.materials.append(mat_brass)

    # Attached coiled fuse cord emerging from brass detonator cap
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.028, depth=0.32, location=(0.68, -0.05, 0.62))
    sp = bpy.context.active_object
    sp.rotation_euler = (0.15, math.pi * 0.34, 0.22)
    set_smooth(sp)
    sp.data.materials.append(mat_fuse)

    add_light("ChKey", "AREA", (-2.0, -2.6, 2.5), target=(0, 0, 0.42), energy=260, color=(1.0, 0.90, 0.80), size=1.8)
    add_light("ChRim", "AREA", (2.2, 1.5, 1.8), target=(0, 0, 0.42), energy=210, color=(0.68, 0.86, 1.0), size=1.5)

    sc.render.filepath = os.path.join(OUT_RENDERS, "prop_charge.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    if os.environ.get("ONLY_FIX") == "1":
        render_prop_alcove()
        render_prop_charge()
    else:
        render_prop_alcove()
        render_prop_icewall()
        render_prop_flask()
        render_prop_charge()
    print("All gameplay Cycles props rendered successfully!")
