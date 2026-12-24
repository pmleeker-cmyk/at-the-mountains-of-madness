"""
Blender 4.0 Cycles Chapter 2 Pipeline for 'At the Mountains of Madness'
---------------------------------------------------------------------
Renders assets for Chapter 2: The Subterranean Sea + Secret Side Caches:
  1) bg_sea.png        (960x540) — Phosphorescent subterranean ocean & basalt piers
  2) prop_beacon.png   (320x460, alpha) — Ancient five-sided Elder Beacon pedestal
  3) prop_secretwall.png (340x400, alpha) — Cracked basalt masonry cache wall

Run with:
  blender --background --python blender/render_sea.py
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
    make_pbr,
)


def make_emit(name, color, strength=2.2):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.25
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return m


def build_bg_sea():
    sc = reset_scene(960, 540, samples=32, transparent=False)
    add_persp_cam(loc=(0.0, -10.5, 2.2), target=(0.0, 2.0, 2.15), lens=32.0)

    # Dark abyssal cavern world fog
    world = bpy.context.scene.world
    if not world:
        world = bpy.data.worlds.new("SeaWorld")
        bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.015, 0.042, 0.052, 1.0)
        bg.inputs["Strength"].default_value = 1.0

    mat_stone = make_pbr("SeaBasalt", (0.07, 0.09, 0.10), roughness=0.72, coat=0.26, bump_scale=18.0, bump_str=0.45)
    mat_pier = make_pbr("SeaPier", (0.10, 0.13, 0.14), roughness=0.68, coat=0.20, bump_scale=16.0, bump_str=0.40)
    mat_water = make_pbr("SeaWater", (0.03, 0.11, 0.13), roughness=0.14, coat=0.65, bump_scale=28.0, bump_str=0.22)
    mat_glow = make_emit("SeaPhosphor", (0.28, 0.88, 0.86), strength=3.4)
    mat_glow_dim = make_emit("SeaMistGlow", (0.18, 0.62, 0.68), strength=1.8)

    # Foreground wet basalt shoreline walkway matching GROUND_Y
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -3.5, -0.35))
    walk = bpy.context.active_object
    walk.scale = (26.0, 6.2, 1.1)
    add_displace(walk, "WalkDisp", "STUCCI", noise_scale=0.65, strength=0.12, subdiv=2)
    set_smooth(walk)
    walk.data.materials.append(mat_stone)

    # Vast dark mirror-like subterranean sea plane
    bpy.ops.mesh.primitive_plane_add(size=42.0, location=(0.0, 11.0, -0.18))
    water = bpy.context.active_object
    add_displace(water, "WaterRip", "CLOUDS", noise_scale=0.45, strength=0.08, subdiv=3)
    set_smooth(water)
    water.data.materials.append(mat_water)

    # Distant phosphorescent horizon seam reflecting on the black water
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 22.0, 0.35))
    hor = bpy.context.active_object
    hor.scale = (34.0, 0.4, 0.55)
    hor.data.materials.append(mat_glow_dim)

    # Towering five-sided cyclopean piers receding into the cavern sea
    pier_xs = [-6.8, -3.1, 2.8, 6.6]
    for idx, px in enumerate(pier_xs):
        py = 3.2 + (idx % 2) * 3.8
        ph = 9.0 + (idx % 2) * 2.2
        bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.95, depth=ph, location=(px, py, ph * 0.42))
        pier = bpy.context.active_object
        pier.rotation_euler = (0.04 * (idx - 1.5), 0.03 * (-1 if idx % 2 else 1), idx * 0.35)
        add_displace(pier, f"Pier_{idx}", "STUCCI", noise_scale=0.55, strength=0.14, subdiv=1)
        set_smooth(pier)
        pier.data.materials.append(mat_pier)

        # Glowing carved Elder star band on the inner piers
        if abs(px) < 4.5:
            bpy.ops.mesh.primitive_torus_add(major_radius=0.88, minor_radius=0.045, location=(px, py - 0.15, 3.2))
            band = bpy.context.active_object
            band.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
            band.data.materials.append(mat_glow)

    # High vaulted subterranean cavern ceiling + hanging stalactites
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 5.0, 9.8))
    ceil = bpy.context.active_object
    ceil.scale = (28.0, 22.0, 2.4)
    add_displace(ceil, "CeilDisp", "CLOUDS", noise_scale=0.75, strength=0.95, subdiv=3)
    set_smooth(ceil)
    ceil.data.materials.append(mat_stone)

    for i in range(13):
        sx = -9.6 + i * 1.6
        sy = 0.5 + (i % 3) * 2.4
        sh = 1.6 + (i % 4) * 0.55
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.32, radius2=0.03, depth=sh, location=(sx, sy, 8.2 - sh * 0.35))
        st = bpy.context.active_object
        st.rotation_euler = (math.pi, 0.0, i * 0.5)
        set_smooth(st)
        st.data.materials.append(mat_stone)

    add_light("SeaCyanKey", "AREA", (0.0, 9.0, 4.8), target=(0.0, -2.5, 0.8), energy=920, color=(0.38, 0.92, 0.88), size=8.5)
    add_light("SeaRimL", "AREA", (-8.5, 1.5, 5.5), target=(0.0, 2.0, 2.0), energy=420, color=(0.24, 0.68, 0.78), size=4.0)
    add_light("SeaRimR", "AREA", (8.5, 1.5, 5.5), target=(0.0, 2.0, 2.0), energy=420, color=(0.28, 0.74, 0.80), size=4.0)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "sea_biome.blend"))
    sc.render.filepath = os.path.join(OUT_RENDERS, "bg_sea.png")
    bpy.ops.render.render(write_still=True)


def build_prop_beacon():
    sc = reset_scene(320, 460, samples=34, transparent=True)
    add_persp_cam(loc=(0.0, -5.8, 1.65), target=(0.0, 0.0, 1.55), lens=46.0)

    mat_obs = make_pbr("BeaconObsidian", (0.10, 0.12, 0.14), roughness=0.46, coat=0.38, bump_scale=18.0, bump_str=0.32)
    mat_trim = make_pbr("BeaconTrim", (0.20, 0.28, 0.29), roughness=0.42, bump_scale=16.0, bump_str=0.26)
    mat_crystal = make_emit("BeaconCore", (0.42, 0.94, 0.92), strength=3.2)

    # Stepped five-sided base
    bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.92, depth=0.38, location=(0.0, 0.0, 0.20))
    base = bpy.context.active_object
    base.data.materials.append(mat_obs)

    # Tapered five-sided basalt obelisk shaft
    bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.58, depth=2.15, location=(0.0, 0.0, 1.38))
    shaft = bpy.context.active_object
    add_displace(shaft, "BcnShaft", "STUCCI", noise_scale=0.55, strength=0.05, subdiv=1)
    set_smooth(shaft)
    shaft.data.materials.append(mat_obs)

    # Five-pointed cradle arms holding the glowing phosphor prism
    for i in range(5):
        a = i * (2.0 * math.pi / 5.0)
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.14, radius2=0.03, depth=0.82,
                                        location=(math.cos(a) * 0.42, math.sin(a) * 0.42, 2.58))
        arm = bpy.context.active_object
        arm.rotation_euler = (-math.sin(a) * 0.28, math.cos(a) * 0.28, 0.0)
        set_smooth(arm)
        arm.data.materials.append(mat_trim)

    # Central glowing prism core
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.28, location=(0.0, 0.0, 2.74))
    core = bpy.context.active_object
    core.scale = (0.85, 0.85, 1.45)
    core.data.materials.append(mat_crystal)

    add_light("BcnKey", "AREA", (2.4, -3.2, 3.2), target=(0, 0, 1.6), energy=360, color=(0.72, 0.94, 0.92), size=2.2)
    add_light("BcnRim", "AREA", (-2.6, 1.8, 2.8), target=(0, 0, 1.6), energy=300, color=(0.42, 0.78, 0.84), size=2.0)

    sc.render.filepath = os.path.join(OUT_RENDERS, "prop_beacon.png")
    bpy.ops.render.render(write_still=True)


def build_prop_secretwall():
    sc = reset_scene(340, 400, samples=32, transparent=True)
    add_persp_cam(loc=(0.0, -5.2, 1.45), target=(0.0, 0.0, 1.38), lens=46.0)

    mat_rock = make_pbr("SecretRock", (0.14, 0.13, 0.13), roughness=0.82, bump_scale=24.0, bump_str=0.58)
    mat_seam = make_emit("SecretSeam", (0.95, 0.60, 0.26), strength=2.6)

    # Subtle glowing fracture core peeking between cracked basalt slabs
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.08, 1.30))
    seam = bpy.context.active_object
    seam.scale = (1.15, 0.18, 2.05)
    seam.data.materials.append(mat_seam)

    # Irregular stacked basalt blocks leaving narrow glowing cracks between them
    blocks = [
        (-0.55, 0.0, 0.45, 0.95, 0.65, 0.72, 0.05),
        (0.48, 0.0, 0.48, 0.88, 0.65, 0.78, -0.06),
        (-0.46, 0.0, 1.24, 0.92, 0.65, 0.74, -0.04),
        (0.54, 0.0, 1.28, 0.82, 0.65, 0.72, 0.07),
        (-0.34, 0.0, 2.04, 1.05, 0.65, 0.68, 0.06),
        (0.46, 0.0, 2.06, 0.76, 0.65, 0.66, -0.08),
    ]
    for idx, (bx, by, bz, sx, sy, sz, rot) in enumerate(blocks):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bx, by, bz))
        b = bpy.context.active_object
        b.scale = (sx, sy, sz)
        b.rotation_euler = (0.0, rot, 0.02 * (idx - 2))
        add_displace(b, f"SecBlk_{idx}", "STUCCI", noise_scale=0.45, strength=0.07, subdiv=1)
        set_smooth(b)
        b.data.materials.append(mat_rock)

    add_light("SecKey", "AREA", (2.0, -3.5, 2.8), target=(0, 0, 1.3), energy=320, color=(0.95, 0.88, 0.82), size=2.0)
    add_light("SecRim", "AREA", (-2.4, 1.4, 2.6), target=(0, 0, 1.3), energy=220, color=(0.68, 0.78, 0.86), size=2.0)

    sc.render.filepath = os.path.join(OUT_RENDERS, "prop_secretwall.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    build_bg_sea()
    build_prop_beacon()
    build_prop_secretwall()
    print("All Chapter 2 Cycles assets rendered cleanly!")
