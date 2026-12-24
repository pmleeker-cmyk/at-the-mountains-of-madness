"""
Blender 4.0 Cycles Creature Pipeline for 'At the Mountains of Madness'
----------------------------------------------------------------------
Renders two iconic Lovecraftian entities (2 animation frames each):
  1) Giant Blind Albino Penguin: penguin_0.png, penguin_1.png
     - Tall, eerie 6-foot pale ivory bird from the subterranean tunnels
     - Blank milky blind eyes, long curved beak, thick webbed feet, vestigial flippers
  2) Awakened Elder Thing: elder_0.png, elder_1.png
     - 5-fold radial barrel torso, ridged dark olive-slate barky flesh
     - Five-pointed star head with radial cilia/prisms & 5 ribbed membrane wings

Run with:
  blender --background --python blender/render_creatures.py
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
    add_bezier_tentacle,
    make_pbr,
)


def make_emit_mat(name, color, strength=1.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.25
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return m


def build_penguin(frame=0):
    sc = reset_scene(420, 500, samples=34, transparent=True)
    # Facing right (+X) in side-3/4 view matching Dyer/Danforth
    add_persp_cam(loc=(0.2, -5.6, 1.38), target=(0.0, 0.0, 1.24), lens=48.0)

    mat_plumage = make_pbr("AlbinoPlumage", (0.58, 0.60, 0.57), roughness=0.86, coat=0.14, bump_scale=38.0, bump_str=0.68)
    mat_back = make_pbr("AlbinoBack", (0.28, 0.32, 0.34), roughness=0.80, coat=0.18, bump_scale=34.0, bump_str=0.62)
    mat_beak = make_pbr("PaleBeak", (0.26, 0.21, 0.19), roughness=0.42, coat=0.22, bump_scale=18.0, bump_str=0.35)
    mat_socket = make_pbr("EyeSocket", (0.16, 0.14, 0.15), roughness=0.78, bump_scale=24.0, bump_str=0.30)
    mat_eye = make_emit_mat("BlindMilkyEye", (0.82, 0.88, 0.85), strength=0.95)
    mat_feet = make_pbr("PaleFeet", (0.30, 0.25, 0.24), roughness=0.72, bump_scale=20.0, bump_str=0.38)

    waddle = 0.06 if frame == 0 else -0.06
    step = 0.14 if frame == 0 else -0.14

    # Heavy pear-shaped torso lowered so legs anchor cleanly
    bpy.ops.mesh.primitive_uv_sphere_add(segments=30, ring_count=20, radius=0.58, location=(0.0, 0.0, 1.06))
    body = bpy.context.active_object
    body.scale = (0.88, 0.80, 1.50)
    body.rotation_euler = (0.0, 0.09 + waddle * 0.4, 0.0)
    add_displace(body, "PengBody", "STUCCI", noise_scale=0.38, strength=0.075, subdiv=0)
    set_smooth(body)
    body.data.materials.append(mat_plumage)

    # Darker slate-gray dorsal mantle for gaunt Lovecraftian silhouette
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=0.56, location=(-0.16, 0.04, 1.12))
    back = bpy.context.active_object
    back.scale = (0.76, 0.72, 1.46)
    back.rotation_euler = (0.0, 0.11 + waddle * 0.4, 0.0)
    add_displace(back, "PengBack", "CLOUDS", noise_scale=0.42, strength=0.055, subdiv=0)
    set_smooth(back)
    back.data.materials.append(mat_back)

    # Mottled frost-caked chest ruff for extra gritty silhouette break
    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.38, location=(0.14, 0.0, 1.66))
    ruff = bpy.context.active_object
    ruff.scale = (0.72, 0.78, 0.52)
    add_displace(ruff, "PengRuff", "STUCCI", noise_scale=0.28, strength=0.06, subdiv=0)
    set_smooth(ruff)
    ruff.data.materials.append(mat_plumage)

    # Small hunched head leaning forward (blind listening posture)
    head_z = 2.02 + (0.02 if frame == 0 else -0.02)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=18, radius=0.31, location=(0.16, 0.0, head_z))
    head = bpy.context.active_object
    head.scale = (1.14, 0.90, 0.92)
    head.rotation_euler = (0.0, 0.22 + waddle * 0.3, 0.0)
    add_displace(head, "PengHead", "CLOUDS", noise_scale=0.34, strength=0.032, subdiv=0)
    set_smooth(head)
    head.data.materials.append(mat_plumage)

    # Subtle weathered brow ridge casting shadow over the blind sockets
    for sy in (-0.17, 0.17):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.082, location=(0.28, sy, head_z + 0.12))
        brow = bpy.context.active_object
        brow.scale = (1.45, 0.75, 0.42)
        set_smooth(brow)
        brow.data.materials.append(mat_back)

    # Long gaunt hooked Antarctic beak with slight ridge displacement
    bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=0.098, radius2=0.014, depth=0.58, location=(0.61, 0.0, head_z - 0.05))
    beak = bpy.context.active_object
    beak.rotation_euler = (0.0, math.pi * 0.58, 0.0)
    add_displace(beak, "PengBeak", "CLOUDS", noise_scale=0.30, strength=0.018, subdiv=0)
    set_smooth(beak)
    beak.data.materials.append(mat_beak)

    # Sunken dark-rimmed sockets + blank milky blind eyes
    for sy in (-0.19, 0.19):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.075, location=(0.28, sy * 0.98, head_z + 0.05))
        sock = bpy.context.active_object
        set_smooth(sock)
        sock.data.materials.append(mat_socket)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.042, location=(0.32, sy, head_z + 0.05))
        eye = bpy.context.active_object
        set_smooth(eye)
        eye.data.materials.append(mat_eye)

    # Long drooping vestigial flippers angled clear of torso
    for side, sy in enumerate((-0.48, 0.48)):
        ang = (-0.42 if frame == 0 else -0.16) if side == 0 else (-0.16 if frame == 0 else -0.42)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.04 + (0.08 if side == 0 else -0.06), sy, 1.18))
        fl = bpy.context.active_object
        fl.scale = (0.16, 0.06, 0.72)
        fl.rotation_euler = (0.16 if side == 0 else -0.16, ang, 0.0)
        mod = fl.modifiers.new("Sub", "SUBSURF")
        mod.levels = 2
        mod.render_levels = 2
        set_smooth(fl)
        fl.data.materials.append(mat_back)

    # Short sturdy legs connecting torso solidly to webbed feet
    for side, sy in enumerate((-0.18, 0.18)):
        fx = step if side == 0 else -step
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.095, depth=0.40, location=(0.02 + fx * 0.5, sy, 0.28))
        leg = bpy.context.active_object
        leg.rotation_euler = (0.0, fx * -0.9, 0.0)
        set_smooth(leg)
        leg.data.materials.append(mat_back)

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.12 + fx, sy, 0.09))
        ft = bpy.context.active_object
        ft.scale = (0.30, 0.14, 0.10)
        ft.rotation_euler = (0.0, 0.0, 0.08 if side == 0 else -0.08)
        mod = ft.modifiers.new("Sub", "SUBSURF")
        mod.levels = 1
        mod.render_levels = 1
        set_smooth(ft)
        ft.data.materials.append(mat_feet)

    # Cool subterranean rim lighting so the albino silhouette glows softly against dark basalt
    add_light("PengKey", "AREA", (2.6, -3.4, 3.2), target=(0, 0, 1.25), energy=340, color=(0.86, 0.92, 0.96), size=2.4)
    add_light("PengRim", "AREA", (-3.2, 1.6, 2.8), target=(0, 0, 1.3), energy=300, color=(0.56, 0.76, 0.90), size=2.2)

    if frame == 0:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "creatures.blend"))
    sc.render.filepath = os.path.join(OUT_RENDERS, f"penguin_{frame}.png")
    bpy.ops.render.render(write_still=True)


def build_elder_thing(frame=0):
    sc = reset_scene(480, 520, samples=38, transparent=True)
    add_persp_cam(loc=(0.0, -6.4, 1.62), target=(0.0, 0.0, 1.50), lens=46.0)

    mat_bark = make_pbr("ElderBark", (0.12, 0.17, 0.14), roughness=0.66, coat=0.22, bump_scale=16.0, bump_str=0.45)
    mat_wing = make_pbr("ElderWing", (0.09, 0.13, 0.13), roughness=0.58, coat=0.28, bump_scale=12.0, bump_str=0.38)
    mat_ridge = make_pbr("ElderRidge", (0.20, 0.27, 0.22), roughness=0.60, bump_scale=18.0, bump_str=0.32)
    mat_eye = make_emit_mat("ElderEye", (0.48, 0.88, 0.90), strength=2.6)

    wing_spread = 0.24 if frame == 0 else 0.58
    bob = 0.0 if frame == 0 else 0.10

    # 5-fold ridged barrel torso (wider in center, tapering at neck & base)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=18, radius=0.66, location=(0.0, 0.0, 1.56 + bob))
    torso = bpy.context.active_object
    torso.scale = (0.76, 0.76, 1.54)
    add_displace(torso, "ElderTorso", "STUCCI", noise_scale=0.50, strength=0.11, subdiv=1)
    set_smooth(torso)
    torso.data.materials.append(mat_bark)

    # 5 tapered organic longitudinal ribs blended right into the barrel
    for i in range(5):
        ang = i * (2.0 * math.pi / 5.0)
        rx = math.cos(ang) * 0.36
        ry = math.sin(ang) * 0.36
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=14, radius=0.22, location=(rx, ry, 1.56 + bob))
        rib = bpy.context.active_object
        rib.scale = (0.72, 0.72, 4.45)
        add_displace(rib, f"Rib_{i}", "STUCCI", noise_scale=0.45, strength=0.05, subdiv=0)
        set_smooth(rib)
        rib.data.materials.append(mat_ridge)

    # Five-pointed star head crowning the neck
    head_z = 2.66 + bob
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.28, location=(0.0, 0.0, head_z))
    hcore = bpy.context.active_object
    set_smooth(hcore)
    hcore.data.materials.append(mat_bark)

    for i in range(5):
        ang = i * (2.0 * math.pi / 5.0) + math.pi * 0.5
        px = math.cos(ang) * 0.42
        pz = head_z + math.sin(ang) * 0.34
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.15, radius2=0.035, depth=0.64, location=(px * 0.76, -0.05, pz))
        arm = bpy.context.active_object
        arm.rotation_euler = (0.0, math.pi * 0.5 - ang, 0.0)
        set_smooth(arm)
        arm.data.materials.append(mat_ridge)
        # Tiny pale cyan sensory eye-prism on each point
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.044, location=(px * 1.15, -0.14, pz + math.sin(ang) * 0.14))
        ey = bpy.context.active_object
        set_smooth(ey)
        ey.data.materials.append(mat_eye)

    # Iconic fan-folded leathery wings spreading cleanly from the upper barrel ribs
    for side in (-1, 1):
        for w_idx, z_off in enumerate((-0.06, 0.22)):
            bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.56, radius2=0.10, depth=1.70,
                                            location=(side * (0.64 + wing_spread * 0.52), 0.10 * w_idx + 0.08, 1.88 + z_off + bob))
            wg = bpy.context.active_object
            wg.scale = (1.0, 0.16, 1.0)
            wg.rotation_euler = (0.06 * side, side * (0.76 + wing_spread * 0.52 + w_idx * 0.16), 0.0)
            add_displace(wg, f"Wg_{side}_{w_idx}", "CLOUDS", noise_scale=0.65, strength=0.04, subdiv=0)
            set_smooth(wg)
            wg.data.materials.append(mat_wing)

    # 5 grasping lower starfish pseudopods/tendrils
    for i in range(5):
        ang = i * (2.0 * math.pi / 5.0)
        sx = math.cos(ang) * 0.30
        sy = math.sin(ang) * 0.24
        sway = 0.16 if frame == 0 else -0.16
        pts = [
            (sx, sy, 0.78 + bob),
            (sx * 1.55 + sway * 0.4, sy * 1.3, 0.38 + bob * 0.5),
            (sx * 2.1 - sway * 0.3, sy * 1.4, 0.06),
        ]
        add_bezier_tentacle(f"ElderFoot_{i}", pts, rad_start=0.11, rad_end=0.025, mat=mat_bark)

    add_light("EldKey", "AREA", (-2.8, -3.6, 3.6), target=(0, 0, 1.6), energy=380, color=(0.74, 0.88, 0.86), size=2.6)
    add_light("EldRim", "AREA", (3.2, 2.2, 2.8), target=(0, 0, 1.6), energy=340, color=(0.40, 0.74, 0.80), size=2.4)

    if frame == 0:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_SCENES, "elder_thing.blend"))
    sc.render.filepath = os.path.join(OUT_RENDERS, f"elder_{frame}.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    if os.environ.get("ONLY_ELDER") != "1":
        build_penguin(0)
        build_penguin(1)
    if os.environ.get("ONLY_PENGUIN") != "1":
        build_elder_thing(0)
        build_elder_thing(1)
    print("All requested creature Cycles sprites rendered cleanly!")
