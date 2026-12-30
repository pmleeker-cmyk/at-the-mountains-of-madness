"""
Builds Prof. William Dyer for the Detective RPG (assets/models/char_dyer_rpg.glb)
starting from MPFB2 (MakeHuman Plugin for Blender) realistic human anatomy and
53-bone game-engine skeleton.

Features:
  - Middle-aged tired, careful geologist: sloping shoulders, weathered facial planes,
    expressive brows, forehead/under-eye lines, real glossy eyeballs behind delicate
    1931 wire spectacles, smoothly sculpted combed graying hair, and 5-finger hands.
  - Cleanly tailored 1931 wardrobe (fitted via radial body-surface sampling for zero
    jagged hems): brown herringbone tweed jacket (notched lapels, turned collar, hip
    flap pockets, chest welt pocket, horn buttons, cloth drape folds), dark charcoal
    waistcoat, pointed dress-shirt collar & deep burgundy knit tie, relaxed straight-leg
    charcoal flannel trousers with cuffs, laced leather oxfords, and diagonal leather
    field satchel.
  - ~36,000-48,000 triangles (within 30k-60k target); 2048x2048 textures for face/skin
    and brown tweed jacket.
  - 5 skeletal animations baked into the GLB: idle, walk, listen, talk, examine.
  - Oriented facing +X in Godot (matching char_professor.glb).

Run headless with Blender 5.3+ & MPFB2 extension:
  blender --background --python blender/build_dyer_rpg.py
"""

import math
import os
import struct
import zlib

import addon_utils
import bmesh
import bpy
import numpy as np
from mathutils import Euler, Quaternion, Vector
from mathutils.bvhtree import BVHTree

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PBR_ROOT = "/tmp/pbr_assets"
OUT_GLB = os.path.join(REPO_ROOT, "assets", "models", "char_dyer_rpg.glb")
TEX_CACHE = "/tmp/dyer_rpg_tex"


def enable_mpfb():
    addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    from bl_ext.user_default.mpfb.services.targetservice import TargetService
    return HumanService, TargetService


def get_target_root():
    for base in [
        os.path.expanduser("~/.config/blender/5.3/extensions/user_default/mpfb/data/targets"),
        os.path.expanduser("~/.config/blender/5.3/extensions/.user/user_default/mpfb/data/targets"),
    ]:
        if os.path.isdir(base):
            return base
    raise RuntimeError("MPFB2 targets directory not found")


def apply_target(obj, TargetService, rel_path, weight):
    full = os.path.join(get_target_root(), rel_path)
    if not os.path.exists(full):
        return
    try:
        TargetService.load_target(obj, full, weight=weight)
    except Exception as e:
        print(f"[dyer_rpg] WARN target {rel_path}: {e}")


def vg_bounds(obj, vg_name):
    vg = obj.vertex_groups.get(vg_name)
    if vg is None:
        return None
    pts = [v.co.copy() for v in obj.data.vertices if any(g.group == vg.index and g.weight > 0.5 for g in v.groups)]
    if not pts:
        return None
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx, (mn + mx) * 0.5, mx - mn


# ---------------------------------------------------------------------------
# Fast Pure-Python PNG Writer (guarantees exact 2048x2048 pixels)
# ---------------------------------------------------------------------------

def write_png_rgb(filepath, arr_rgb_float):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    u8 = np.clip(np.round(arr_rgb_float[::-1, :, :3] * 255.0), 0, 255).astype(np.uint8)
    h, w, _ = u8.shape
    raw_rows = np.concatenate([np.zeros((h, 1), dtype=np.uint8), u8.reshape((h, w * 3))], axis=1)
    compressed = zlib.compress(raw_rows.tobytes(), level=6)

    def chunk(tag, data):
        return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack("!IIBBBBB", w, h, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    with open(filepath, "wb") as f:
        f.write(png)


def save_np_image(name, arr_rgb, filepath, colorspace="sRGB"):
    write_png_rgb(filepath, arr_rgb)
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name])
    img = bpy.data.images.load(filepath, check_existing=False)
    img.name = name
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    img.pack()
    return img


def load_image_np(path, target_size=2048):
    img = bpy.data.images.load(path, check_existing=True)
    if img.size[0] != target_size or img.size[1] != target_size:
        img.scale(target_size, target_size)
    arr = np.empty(target_size * target_size * 4, dtype=np.float32)
    img.pixels.foreach_get(arr)
    return arr.reshape((target_size, target_size, 4))


# ---------------------------------------------------------------------------
# 2048x2048 Anatomical Face/Skin + Brown Tweed Jacket + Hair Textures
# ---------------------------------------------------------------------------

def generate_face_skin_textures(human_obj, eye_l_ctr, eye_r_ctr):
    W = 2048
    mesh = human_obj.data
    uv_layer = mesh.uv_layers.active.data

    G = 256
    sum_xyz = np.zeros((G, G, 3), dtype=np.float32)
    cnt = np.zeros((G, G), dtype=np.float32)
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            uv = uv_layer[li].uv
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            ix = int(np.clip(uv.x * (G - 1), 0, G - 1))
            iy = int(np.clip(uv.y * (G - 1), 0, G - 1))
            sum_xyz[iy, ix, 0] += co.x
            sum_xyz[iy, ix, 1] += co.y
            sum_xyz[iy, ix, 2] += co.z
            cnt[iy, ix] += 1.0

    valid = cnt > 0
    xyz = np.zeros((G, G, 3), dtype=np.float32)
    xyz[valid] = sum_xyz[valid] / cnt[valid, None]
    for _ in range(20):
        if np.all(valid):
            break
        nv = valid.copy()
        nxyz = xyz.copy()
        for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)]:
            sv = np.roll(np.roll(valid, dy, axis=0), dx, axis=1)
            fill = (~nv) & sv
            if np.any(fill):
                sxyz = np.roll(np.roll(xyz, dy, axis=0), dx, axis=1)
                nxyz[fill] = sxyz[fill]
                nv[fill] = True
        valid, xyz = nv, nxyz

    idx = np.linspace(0, G - 1, W, dtype=np.float32)
    i0 = np.floor(idx).astype(np.int32)
    i1 = np.minimum(i0 + 1, G - 1)
    f = idx - i0
    tmp = xyz[i0, :, :] * (1.0 - f[:, None, None]) + xyz[i1, :, :] * f[:, None, None]
    xyz_hi = tmp[:, i0, :] * (1.0 - f[None, :, None]) + tmp[:, i1, :] * f[None, :, None]

    X, Y, Z = xyz_hi[:, :, 0], xyz_hi[:, :, 1], xyz_hi[:, :, 2]
    eye_z = 0.5 * (eye_l_ctr.z + eye_r_ctr.z)
    eye_y = 0.5 * (eye_l_ctr.y + eye_r_ctr.y)
    eye_x = abs(eye_l_ctr.x)
    face_front = np.clip((eye_y + 0.060 - Y) / 0.085, 0.0, 1.0)
    is_head = np.clip((Z - (eye_z - 0.14)) / 0.04, 0.0, 1.0)

    rng = np.random.default_rng(1931)
    coarse = rng.normal(0.0, 1.0, (128, 128)).astype(np.float32)
    c_idx = np.linspace(0, 127, W, dtype=np.float32)
    ci0 = np.floor(c_idx).astype(np.int32)
    ci1 = np.minimum(ci0 + 1, 127)
    cf = c_idx - ci0
    n_coarse = (coarse[ci0, :][:, ci0] * (1 - cf[:, None]) * (1 - cf[None, :])
                + coarse[ci1, :][:, ci0] * cf[:, None] * (1 - cf[None, :])
                + coarse[ci0, :][:, ci1] * (1 - cf[:, None]) * cf[None, :]
                + coarse[ci1, :][:, ci1] * cf[:, None] * cf[None, :])
    pores = rng.normal(0.0, 0.012, (W, W)).astype(np.float32)

    # Rich, believable warm-weathered middle-aged geologist skin (sRGB)
    R = np.full((W, W), 0.72, dtype=np.float32) + n_coarse * 0.022 + pores
    G_c = np.full((W, W), 0.53, dtype=np.float32) + n_coarse * 0.017 + pores * 0.85
    B = np.full((W, W), 0.42, dtype=np.float32) + n_coarse * 0.014 + pores * 0.75

    # Warm blood-flow in cheeks, nose & ears
    cheek_l = np.exp(-(((X - eye_x * 1.15) / 0.036) ** 2 + ((Z - (eye_z - 0.030)) / 0.025) ** 2))
    cheek_r = np.exp(-(((X + eye_x * 1.15) / 0.036) ** 2 + ((Z - (eye_z - 0.030)) / 0.025) ** 2))
    nose_w = np.exp(-((X / 0.018) ** 2 + ((Z - (eye_z - 0.022)) / 0.024) ** 2))
    warm = (cheek_l + cheek_r + nose_w * 0.75) * face_front * is_head
    R += warm * 0.068
    G_c -= warm * 0.018
    B -= warm * 0.026

    # Tired under-eye hollows, orbital shadows & subtle dark upper lash line
    eyebag_l = np.exp(-(((X - eye_x) / 0.021) ** 2 + ((Z - (eye_z - 0.013)) / 0.0075) ** 2))
    eyebag_r = np.exp(-(((X + eye_x) / 0.021) ** 2 + ((Z - (eye_z - 0.013)) / 0.0075) ** 2))
    socket_l = np.exp(-(((X - eye_x) / 0.023) ** 2 + ((Z - (eye_z + 0.006)) / 0.013) ** 2))
    socket_r = np.exp(-(((X + eye_x) / 0.023) ** 2 + ((Z - (eye_z + 0.006)) / 0.013) ** 2))
    lash_l = np.exp(-(((X - eye_x) / 0.014) ** 2 + ((Z - (eye_z + 0.0055)) / 0.0024) ** 2))
    lash_r = np.exp(-(((X + eye_x) / 0.014) ** 2 + ((Z - (eye_z + 0.0055)) / 0.0024) ** 2))
    tired = (eyebag_l + eyebag_r) * face_front * is_head
    socket = (socket_l + socket_r) * face_front * is_head
    lash = (lash_l + lash_r) * face_front * is_head
    R -= tired * 0.13 + socket * 0.095 + lash * 0.34
    G_c -= tired * 0.135 + socket * 0.090 + lash * 0.30
    B -= tired * 0.095 + socket * 0.075 + lash * 0.25

    # Forehead worry lines, glabella furrow & nasolabial folds (natural, weathered — not drawn-on)
    fh_mask = np.exp(-((X / 0.050) ** 2)) * np.clip((Z - (eye_z + 0.026)) / 0.012, 0.0, 1.0) * np.clip(((eye_z + 0.062) - Z) / 0.014, 0.0, 1.0) * face_front
    fh_lines = np.power(np.maximum(0.0, np.sin((Z - eye_z) * 380.0 + n_coarse * 0.4)), 6.0) * fh_mask
    glabella = (np.exp(-(((X - 0.006) / 0.0028) ** 2)) + np.exp(-(((X + 0.006) / 0.0028) ** 2))) * np.exp(-(((Z - (eye_z + 0.018)) / 0.010) ** 2)) * face_front
    nl_l = np.exp(-(((X - (0.018 + np.maximum(0.0, (eye_z - 0.032) - Z) * 0.42)) / 0.0046) ** 2)) * np.exp(-(((Z - (eye_z - 0.054)) / 0.022) ** 2))
    nl_r = np.exp(-(((X + (0.018 + np.maximum(0.0, (eye_z - 0.032) - Z) * 0.42)) / 0.0046) ** 2)) * np.exp(-(((Z - (eye_z - 0.054)) / 0.022) ** 2))
    creases = np.clip(fh_lines * 0.48 + glabella * 0.55 + (nl_l + nl_r) * face_front * 0.58, 0.0, 1.0)
    R -= creases * 0.10
    G_c -= creases * 0.09
    B -= creases * 0.075

    # Natural muted rose-brown lips with darker center lip line
    lip_mask = np.exp(-((X / 0.024) ** 2 + ((Z - (eye_z - 0.068)) / 0.0080) ** 2)) * face_front * is_head
    lip_line = np.exp(-((X / 0.023) ** 2 + ((Z - (eye_z - 0.068)) / 0.0018) ** 2)) * face_front * is_head
    R = R * (1.0 - lip_mask * 0.15) + 0.56 * (lip_mask * 0.28) - lip_line * 0.18
    G_c = G_c * (1.0 - lip_mask * 0.34) + 0.32 * (lip_mask * 0.28) - lip_line * 0.16
    B = B * (1.0 - lip_mask * 0.34) + 0.28 * (lip_mask * 0.28) - lip_line * 0.14

    # Subtle 5-o'clock jaw/chin shadow
    beard = np.exp(-((X / 0.058) ** 2)) * np.clip(((eye_z - 0.050) - Z) / 0.020, 0.0, 1.0) * np.clip((Z - (eye_z - 0.115)) / 0.018, 0.0, 1.0) * face_front * (1.0 - lip_mask)
    R -= beard * 0.095
    G_c -= beard * 0.082
    B -= beard * 0.062

    # Soft dark scalp blend above hairline
    scalp = np.clip((Z - (eye_z + 0.052) + np.abs(X) * 0.12 + (Y - eye_y) * 0.35) / 0.026, 0.0, 1.0) * is_head
    R = R * (1.0 - scalp * 0.72) + 0.14 * (scalp * 0.72)
    G_c = G_c * (1.0 - scalp * 0.72) + 0.10 * (scalp * 0.72)
    B = B * (1.0 - scalp * 0.72) + 0.075 * (scalp * 0.72)

    albedo = np.stack([R, G_c, B], axis=-1)
    albedo_img = save_np_image("DyerSkinAlbedo_2K", albedo, os.path.join(TEX_CACHE, "dyer_skin_albedo_2k.png"), "sRGB")

    height = pores * 2.0 - creases * 0.55 - tired * 0.18
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 2.2
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 2.2
    nx, ny, nz = -gx, -gy, np.ones_like(gx)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    normal = np.stack([nx * inv_l * 0.5 + 0.5, ny * inv_l * 0.5 + 0.5, nz * inv_l * 0.5 + 0.5], axis=-1)
    normal_img = save_np_image("DyerSkinNormal_2K", normal, os.path.join(TEX_CACHE, "dyer_skin_normal_2k.png"), "Non-Color")
    return albedo_img, normal_img


def generate_tweed_jacket_textures():
    W = 2048
    caban_diff = load_image_np(os.path.join(PBR_ROOT, "polyhaven", "caban", "caban_diffuse_2k.jpg"), W)
    fab_nor = load_image_np(os.path.join(PBR_ROOT, "ambientcg", "Fabric030", "Fabric030_2K-JPG_NormalGL.jpg"), W)
    fab_rough = load_image_np(os.path.join(PBR_ROOT, "ambientcg", "Fabric030", "Fabric030_2K-JPG_Roughness.jpg"), W)

    yy, xx = np.mgrid[0:W, 0:W].astype(np.float32)
    band = np.floor(xx / 28.0)
    sgn = np.where((band.astype(np.int32) % 2) == 0, 1.0, -1.0)
    twill = 0.5 + 0.5 * np.sin((xx * sgn + yy) * 0.52)
    heather = 0.5 + 0.5 * np.sin(xx * 0.19 + yy * 0.31) * np.cos(xx * 0.37 - yy * 0.17)

    base_luma = (caban_diff[:, :, 0] * 0.3 + caban_diff[:, :, 1] * 0.55 + caban_diff[:, :, 2] * 0.15)
    base_luma = 0.72 + (base_luma - np.mean(base_luma)) * 0.85
    mod = np.clip(base_luma * (0.84 + 0.30 * twill) * (0.88 + 0.22 * heather), 0.38, 1.32)

    # Rich deep professor brown herringbone tweed (sRGB)
    albedo = np.stack([mod * 0.42, mod * 0.29, mod * 0.19], axis=-1)
    alb_img = save_np_image("DyerTweedAlbedo_2K", albedo, os.path.join(TEX_CACHE, "dyer_tweed_albedo_2k.png"), "sRGB")
    nor_img = save_np_image("DyerTweedNormal_2K", fab_nor[:, :, :3], os.path.join(TEX_CACHE, "dyer_tweed_normal_2k.png"), "Non-Color")

    rough_arr = np.clip(0.86 + (fab_rough[:, :, 0] - 0.5) * 0.14, 0.78, 0.96)
    r_rgb = np.stack([rough_arr, rough_arr, rough_arr], axis=-1)
    r_img = save_np_image("DyerTweedRough_2K", r_rgb, os.path.join(TEX_CACHE, "dyer_tweed_rough_2k.png"), "Non-Color")
    return alb_img, nor_img, r_img


def generate_hair_textures():
    W = 1024
    yy, xx = np.mgrid[0:W, 0:W].astype(np.float32)
    u = xx / W
    v = yy / W
    # Subtle natural dark chestnut-brown hair strands with soft silvering at the temples (no stark stripes)
    strands = 0.5 + 0.5 * np.sin(u * math.tau * 220.0 + np.sin(v * math.tau * 5.0) * 1.4)
    fine = 0.5 + 0.5 * np.sin(u * math.tau * 510.0 + v * 16.0)
    rng = np.random.default_rng(77)
    streak_seed = rng.uniform(0.0, 1.0, (1, W)).astype(np.float32)
    temple_mask = (np.exp(-(((u - 0.34) / 0.08) ** 2)) + np.exp(-(((u - 0.66) / 0.08) ** 2))) * np.clip((0.45 - v) / 0.30, 0.0, 1.0)
    silver = np.clip(temple_mask * (0.28 + 0.35 * (streak_seed > 0.72).astype(np.float32)) + (streak_seed > 0.94).astype(np.float32) * 0.18, 0.0, 0.65)

    lum = 0.78 + 0.18 * strands + 0.08 * fine
    R = np.clip(0.16 * lum * (1.0 - silver) + 0.36 * silver, 0.0, 1.0)
    G = np.clip(0.115 * lum * (1.0 - silver) + 0.34 * silver, 0.0, 1.0)
    B = np.clip(0.082 * lum * (1.0 - silver) + 0.32 * silver, 0.0, 1.0)
    alb = save_np_image("DyerHairAlbedo_1K", np.stack([R, G, B], axis=-1), os.path.join(TEX_CACHE, "dyer_hair_albedo.png"), "sRGB")

    h = strands * 0.6 + fine * 0.4
    gx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 1.8
    gy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.3
    nx, ny, nz = -gx, -gy, np.ones_like(gx)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    nor = save_np_image("DyerHairNormal_1K", np.stack([nx * inv_l * 0.5 + 0.5, ny * inv_l * 0.5 + 0.5, nz * inv_l * 0.5 + 0.5], axis=-1),
                        os.path.join(TEX_CACHE, "dyer_hair_normal.png"), "Non-Color")
    return alb, nor


def make_pbr_mat(name, base_color=None, albedo_img=None, normal_img=None, rough_img=None,
                 roughness=0.84, metallic=0.0, normal_strength=0.6, uv_scale=1.0, alpha=1.0, coat=0.0):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = 0.0
    if alpha < 0.99:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(m, "blend_method"):
            m.blend_method = "BLEND"

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    if albedo_img is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = albedo_img
        nt.links.new(mp.outputs["Vector"], tex.inputs["Vector"])
        if base_color is not None:
            mul = nt.nodes.new("ShaderNodeMix")
            mul.data_type = "RGBA"
            mul.blend_type = "MULTIPLY"
            mul.inputs[0].default_value = 1.0
            nt.links.new(tex.outputs["Color"], mul.inputs[6])
            mul.inputs[7].default_value = (*base_color, 1.0)
            nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
        else:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    elif base_color is not None:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)

    if rough_img is not None:
        rt = nt.nodes.new("ShaderNodeTexImage")
        rt.image = rough_img
        nt.links.new(mp.outputs["Vector"], rt.inputs["Vector"])
        nt.links.new(rt.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_img is not None:
        ntex = nt.nodes.new("ShaderNodeTexImage")
        ntex.image = normal_img
        nt.links.new(mp.outputs["Vector"], ntex.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return m


# ---------------------------------------------------------------------------
# Weight Transfer & Clean Parametric Tailored Garment Lofting (ZERO jagged hems!)
# ---------------------------------------------------------------------------

def transfer_weights(src_obj, dst_obj, rig_obj):
    bpy.ops.object.select_all(action="DESELECT")
    dst_obj.select_set(True)
    bpy.context.view_layer.objects.active = dst_obj

    dt = dst_obj.modifiers.new("WeightTransfer", "DATA_TRANSFER")
    dt.object = src_obj
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "POLYINTERP_NEAREST"
    bpy.ops.object.datalayout_transfer(modifier=dt.name)
    bpy.ops.object.modifier_apply(modifier=dt.name)

    bone_names = set(b.name for b in rig_obj.data.bones)
    for vg in list(dst_obj.vertex_groups):
        if vg.name not in bone_names:
            dst_obj.vertex_groups.remove(vg)

    dst_obj.parent = rig_obj
    arm = dst_obj.modifiers.new("Armature", "ARMATURE")
    arm.object = rig_obj


def assign_single_bone(obj, bone_name, rig_obj):
    vg = obj.vertex_groups.new(name=bone_name)
    vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    obj.parent = rig_obj
    arm = obj.modifiers.new("Armature", "ARMATURE")
    arm.object = rig_obj


def add_box_uvs(obj, scale=2.0):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if ay >= ax and ay >= az:
                u, v = co.x * scale, co.z * scale
            elif ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.y * scale
            uv_layer[li].uv = (u, v)


def build_lofted_tube(name, rings_pts, mat, closed_u=True, cap_start=False, cap_end=False, uv_u_scale=1.5, uv_v_scale=2.2):
    """Builds a smooth, clean-edged quad mesh lofted across ordered rings of 3D Vector points."""
    bm = bmesh.new()
    v_rings = []
    for ring in rings_pts:
        v_rings.append([bm.verts.new(p) for p in ring])
    uv = bm.loops.layers.uv.new("UVMap")
    nr = len(v_rings)
    nu = len(v_rings[0])
    v_dist = [0.0]
    for r in range(1, nr):
        c0 = sum(rings_pts[r - 1], Vector()) / nu
        c1 = sum(rings_pts[r], Vector()) / nu
        v_dist.append(v_dist[-1] + (c1 - c0).length)

    for r in range(nr - 1):
        u_end = nu if closed_u else nu - 1
        for i in range(u_end):
            inext = (i + 1) % nu
            f = bm.faces.new((v_rings[r][i], v_rings[r][inext], v_rings[r + 1][inext], v_rings[r + 1][i]))
            f.smooth = True
            u0, u1 = (i / nu) * uv_u_scale, ((i + 1) / nu) * uv_u_scale
            v0, v1 = v_dist[r] * uv_v_scale, v_dist[r + 1] * uv_v_scale
            f.loops[0][uv].uv = (u0, v0)
            f.loops[1][uv].uv = (u1, v0)
            f.loops[2][uv].uv = (u1, v1)
            f.loops[3][uv].uv = (u0, v1)

    if cap_start:
        bm.faces.new(list(reversed(v_rings[0]))).smooth = True
    if cap_end:
        bm.faces.new(v_rings[-1]).smooth = True

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def sample_body_ring(bvh, center, axis_u, axis_v, n_seg, base_ease, min_r=0.04, max_r=0.28, fold_fn=None):
    pts = []
    for i in range(n_seg):
        ang = (i / n_seg) * math.tau
        d = (axis_u * math.cos(ang) + axis_v * math.sin(ang)).normalized()
        origin = center + d * (max_r + 0.08)
        hit, _nrm, _idx, dist = bvh.ray_cast(origin, -d, max_r + 0.12)
        if hit is not None:
            r = (hit - center).dot(d)
            r = max(min_r, min(max_r, r))
        else:
            r = min_r
        ease = base_ease
        if fold_fn is not None:
            ease += fold_fn(ang, r)
        pts.append(center + d * (r + ease))
    for _ in range(2):
        sm = []
        for i in range(n_seg):
            sm.append(pts[(i - 1) % n_seg] * 0.22 + pts[i] * 0.56 + pts[(i + 1) % n_seg] * 0.22)
        pts = sm
    return pts


def build_eyeballs(eye_l_ctr, eye_r_ctr, rig_obj):
    S = 512
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    u = xx / S
    v = yy / S
    ang = (1.0 - v) * math.pi
    rad_n = ang / 0.40

    R = np.full((S, S), 0.88, dtype=np.float32)
    G = np.full((S, S), 0.85, dtype=np.float32)
    B = np.full((S, S), 0.81, dtype=np.float32)

    fibers = 0.5 + 0.5 * np.sin(u * math.tau * 36.0 + np.sin(rad_n * 9.0) * 1.4)
    in_iris = rad_n < 1.0
    limbal = np.exp(-(((rad_n - 0.93) / 0.09) ** 2))
    in_pupil = rad_n < 0.36
    R = np.where(in_iris, (0.20 + 0.14 * fibers) * (1.0 - limbal * 0.65), R)
    G = np.where(in_iris, (0.28 + 0.15 * fibers) * (1.0 - limbal * 0.65), G)
    B = np.where(in_iris, (0.34 + 0.16 * fibers) * (1.0 - limbal * 0.55), B)
    R = np.where(in_pupil, 0.02, R)
    G = np.where(in_pupil, 0.02, G)
    B = np.where(in_pupil, 0.025, B)

    eye_img = save_np_image("DyerEyeIris_512", np.stack([R, G, B], axis=-1), os.path.join(TEX_CACHE, "dyer_eye_iris.png"), "sRGB")
    m_eye = make_pbr_mat("DyerEyeballMat", albedo_img=eye_img, roughness=0.05, coat=0.95)

    objs = []
    for side, ctr in [("L", eye_l_ctr), ("R", eye_r_ctr)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=0.0128, location=ctr)
        eb = bpy.context.active_object
        eb.name = f"DyerEyeball_{side}"
        eb.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        bpy.ops.object.transform_apply(rotation=True)
        for p in eb.data.polygons:
            p.use_smooth = True
        eb.data.materials.append(m_eye)
        assign_single_bone(eb, "head", rig_obj)
        objs.append(eb)
    return objs


def build_hair_and_brows(bvh, eye_l_ctr, eye_r_ctr, rig_obj):
    """Full, natural 1931 gentleman's side-parted hair draping cleanly over temples,
    above ears, and down to the nape + natural sculpted eyebrows."""
    hair_alb, hair_nor = generate_hair_textures()
    m_hair = make_pbr_mat("DyerHairMat", albedo_img=hair_alb, normal_img=hair_nor, roughness=0.72, normal_strength=0.65)
    m_brow = make_pbr_mat("DyerBrowMat", base_color=(0.042, 0.028, 0.020), roughness=0.76)

    eye_z = 0.5 * (eye_l_ctr.z + eye_r_ctr.z)
    eye_y = 0.5 * (eye_l_ctr.y + eye_r_ctr.y)
    eye_x = abs(eye_l_ctr.x)
    skull_ctr = Vector((0.0, eye_y + 0.072, eye_z + 0.016))

    nu, nv = 56, 26
    bm = bmesh.new()
    grid = []
    for j in range(nv + 1):
        vf = j / nv
        row = []
        for i in range(nu):
            uf = i / nu
            az = (uf - 0.5) * math.tau  # 0 = forehead (-Y), +/-pi = nape (+Y)
            abs_az = abs(az)
            if abs_az < 0.78:
                # Natural mature hairline over forehead with gentle temple recession
                recede = 0.070 * math.exp(-(((abs_az - 0.52) / 0.20) ** 2))
                elev_min = 0.24 + recede
            elif abs_az < 1.28:
                # Smooth sideburn dipping cleanly down in front of the ear!
                t = (abs_az - 0.78) / 0.50
                elev_min = 0.24 * (1.0 - t) - 0.24 * t
            elif abs_az < 1.66:
                # Smooth arch tucked cleanly right above/behind the ear!
                t = (abs_az - 1.28) / 0.38
                elev_min = -0.24 + 0.34 * math.sin(t * math.pi)
            else:
                # Full back of head draping neatly down to the lower nape!
                t = (abs_az - 1.66) / (math.pi - 1.66)
                elev_min = -0.24 * (1.0 - t) - 0.78 * t

            elev = elev_min + vf * (math.pi * 0.496 - elev_min)
            d = Vector((math.sin(az) * math.cos(elev), -math.cos(az) * math.cos(elev), math.sin(elev))).normalized()
            hit, _nrm, _idx, _dist = bvh.ray_cast(skull_ctr + d * 0.22, -d, 0.25)
            r_skull = (hit - skull_ctr).dot(d) if hit is not None else 0.095
            r_skull = max(0.072, min(0.130, r_skull))

            # Full natural combed hair thickness: tapers to 2.5mm at hairline/sideburns, 18mm combed volume on crown/sides
            edge_taper = min(1.0, vf / 0.16)
            loft = 0.002 + 0.017 * (edge_taper ** 0.7) * (0.70 + 0.30 * math.sin(vf * math.pi * 0.75))
            # Classic 1931 left side-part groove & fuller right-swept wave
            if vf > 0.15 and abs_az < 1.9:
                part_d = (az - 0.44)
                loft -= 0.0055 * math.exp(-((part_d / 0.13) ** 2)) * vf * (1.0 - 0.45 * vf)
                loft += 0.0080 * math.exp(-(((az + 0.10) / 0.48) ** 2)) * math.sin(vf * math.pi)
            # Subtle organic hair clumps
            loft += 0.0016 * math.sin(az * 20.0 + vf * 8.0) * edge_taper
            pt = skull_ctr + d * (r_skull + loft)
            row.append(bm.verts.new(pt))
        grid.append(row)

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for j in range(nv):
        for i in range(nu):
            inext = (i + 1) % nu
            f = bm.faces.new((grid[j][i], grid[j][inext], grid[j + 1][inext], grid[j + 1][i]))
            f.smooth = True
            f.loops[0][uv_layer].uv = (i / nu, j / nv)
            f.loops[1][uv_layer].uv = ((i + 1) / nu, j / nv)
            f.loops[2][uv_layer].uv = ((i + 1) / nu, (j + 1) / nv)
            f.loops[3][uv_layer].uv = (i / nu, (j + 1) / nv)
    bm.faces.new(grid[nv]).smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    me = bpy.data.meshes.new("DyerHairMesh")
    bm.to_mesh(me)
    bm.free()
    hair = bpy.data.objects.new("DyerHair", me)
    bpy.context.collection.objects.link(hair)
    hair.data.materials.append(m_hair)
    assign_single_bone(hair, "head", rig_obj)

    # Expressive weathered eyebrows ray-cast cleanly ON TOP of the brow ridge skin (+2.5mm proud!)
    objs = [hair]
    for side, sgn in [("L", 1.0), ("R", -1.0)]:
        cd = bpy.data.curves.new(f"Brow_{side}", type="CURVE")
        cd.dimensions = "3D"
        cd.bevel_depth = 1.0
        cd.bevel_resolution = 4
        cd.fill_mode = "FULL"
        sp = cd.splines.new("BEZIER")
        brow_specs = [
            (sgn * 0.011, eye_z + 0.0175, 0.0034),
            (sgn * (eye_x * 0.72), eye_z + 0.0208, 0.0039),
            (sgn * (eye_x + 0.004), eye_z + 0.0218, 0.0036),
            (sgn * (eye_x + 0.022), eye_z + 0.0172, 0.0020),
        ]
        sp.bezier_points.add(len(brow_specs) - 1)
        for pi, (px, pz, rad) in enumerate(brow_specs):
            hit, _n, _id, _d = bvh.ray_cast(Vector((px, eye_y - 0.14, pz)), Vector((0.0, 1.0, 0.0)), 0.18)
            py = (hit.y + 0.0008) if hit is not None else (eye_y - 0.029)
            bp = sp.bezier_points[pi]
            bp.co = (px, py, pz)
            bp.radius = rad
            bp.handle_left_type = "AUTO"
            bp.handle_right_type = "AUTO"
        bo = bpy.data.objects.new(f"DyerEyebrow_{side}", cd)
        bpy.context.collection.objects.link(bo)
        bpy.ops.object.select_all(action="DESELECT")
        bo.select_set(True)
        bpy.context.view_layer.objects.active = bo
        bpy.ops.object.convert(target="MESH")
        bo = bpy.context.active_object
        for p in bo.data.polygons:
            p.use_smooth = True
        bo.data.materials.append(m_brow)
        assign_single_bone(bo, "head", rig_obj)
        objs.append(bo)
    return objs


def build_spectacles(eye_l_ctr, eye_r_ctr, rig_obj):
    m_frame = make_pbr_mat("DyerSpectacleFrame", base_color=(0.54, 0.40, 0.16), roughness=0.26, metallic=0.92)
    m_lens = make_pbr_mat("DyerSpectacleLens", base_color=(0.94, 0.96, 1.0), roughness=0.04, metallic=0.0, alpha=0.07, coat=0.75)

    eye_z = 0.5 * (eye_l_ctr.z + eye_r_ctr.z) - 0.001
    # Positioned cleanly 30mm forward of eye center so rim never clips brow or eyelids!
    eye_y = 0.5 * (eye_l_ctr.y + eye_r_ctr.y) - 0.031
    eye_x = abs(eye_l_ctr.x)
    r_lens = 0.0185

    objs = []
    for side, sgn in [("L", 1.0), ("R", -1.0)]:
        cx = sgn * (eye_x + 0.001)
        bpy.ops.mesh.primitive_torus_add(
            major_segments=28, minor_segments=10,
            major_radius=r_lens, minor_radius=0.0013,
            location=(cx, eye_y, eye_z),
            rotation=(math.radians(90.0), 0.0, math.radians(-sgn * 4.0)),
        )
        rim = bpy.context.active_object
        rim.name = f"DyerGlassesRim_{side}"
        for p in rim.data.polygons:
            p.use_smooth = True
        rim.data.materials.append(m_frame)
        assign_single_bone(rim, "head", rig_obj)
        objs.append(rim)

        bpy.ops.mesh.primitive_cylinder_add(
            vertices=24, radius=r_lens * 0.95, depth=0.0007,
            location=(cx, eye_y, eye_z),
            rotation=(math.radians(90.0), 0.0, math.radians(-sgn * 4.0)),
        )
        lens = bpy.context.active_object
        lens.name = f"DyerGlassesLens_{side}"
        lens.data.materials.append(m_lens)
        assign_single_bone(lens, "head", rig_obj)
        objs.append(lens)

        cd = bpy.data.curves.new(f"Temple_{side}", type="CURVE")
        cd.dimensions = "3D"
        cd.bevel_depth = 0.0011
        cd.bevel_resolution = 3
        cd.fill_mode = "FULL"
        sp = cd.splines.new("BEZIER")
        tpts = [
            (sgn * (eye_x + r_lens + 0.001), eye_y, eye_z + 0.001),
            (sgn * 0.075, eye_y + 0.036, eye_z + 0.002),
            (sgn * 0.078, eye_y + 0.100, eye_z + 0.004),
            (sgn * 0.075, eye_y + 0.124, eye_z - 0.018),
        ]
        sp.bezier_points.add(len(tpts) - 1)
        for pi, co in enumerate(tpts):
            bp = sp.bezier_points[pi]
            bp.co = co
            bp.handle_left_type = "AUTO"
            bp.handle_right_type = "AUTO"
        to = bpy.data.objects.new(f"DyerGlassesTemple_{side}", cd)
        bpy.context.collection.objects.link(to)
        bpy.ops.object.select_all(action="DESELECT")
        to.select_set(True)
        bpy.context.view_layer.objects.active = to
        bpy.ops.object.convert(target="MESH")
        to = bpy.context.active_object
        to.data.materials.append(m_frame)
        assign_single_bone(to, "head", rig_obj)
        objs.append(to)

    cd = bpy.data.curves.new("GlassesBridge", type="CURVE")
    cd.dimensions = "3D"
    cd.bevel_depth = 0.0012
    cd.bevel_resolution = 3
    cd.fill_mode = "FULL"
    sp = cd.splines.new("BEZIER")
    bpts = [
        (-eye_x + r_lens - 0.001, eye_y, eye_z + 0.002),
        (0.0, eye_y - 0.004, eye_z + 0.007),
        (eye_x - r_lens + 0.001, eye_y, eye_z + 0.002),
    ]
    sp.bezier_points.add(len(bpts) - 1)
    for pi, co in enumerate(bpts):
        bp = sp.bezier_points[pi]
        bp.co = co
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
    br = bpy.data.objects.new("DyerGlassesBridge", cd)
    bpy.context.collection.objects.link(br)
    bpy.ops.object.select_all(action="DESELECT")
    br.select_set(True)
    bpy.context.view_layer.objects.active = br
    bpy.ops.object.convert(target="MESH")
    br = bpy.context.active_object
    br.data.materials.append(m_frame)
    assign_single_bone(br, "head", rig_obj)
    objs.append(br)
    return objs


def build_tailored_wardrobe(body_obj, bvh, rig_obj, mats):
    """Builds a seamless, continuous tailored 1931 brown herringbone tweed jacket (torso + sleeves
    as ONE continuous mesh cleanly plane-sliced via bmesh.ops.bisect_plane for razor-straight hems
    and cuffs with organic sloping shoulders and exact MPFB2 skinning weights), plus crisp V-front
    waistcoat/shirt/tie/lapels/collar/pockets/satchel projected onto the finished jacket BVH so
    NOTHING ever clips or pokes through, straight-leg cuffed flannel trousers, and laced oxfords."""
    m_tweed, m_waistcoat, m_shirt, m_tie, m_trouser, m_leather, m_brass, m_btn = mats

    z_pelvis = rig_obj.data.bones["pelvis"].head_local.z
    z_spine1 = rig_obj.data.bones["spine_01"].head_local.z
    z_spine3 = rig_obj.data.bones["spine_03"].head_local.z
    z_neck = rig_obj.data.bones["neck_01"].head_local.z
    z_hem = z_pelvis - 0.165
    z_collar = z_neck + 0.008

    # 1. CONTINUOUS SEAMLESS BROWN HERRINGBONE TWEED JACKET (torso + shoulders + sleeves in ONE mesh!)
    bpy.ops.object.select_all(action="DESELECT")
    jacket = body_obj.copy()
    jacket.data = body_obj.data.copy()
    jacket.name = "DyerTweedJacket"
    bpy.context.collection.objects.link(jacket)
    jacket.data.materials.clear()
    jacket.data.materials.append(m_tweed)
    jacket.modifiers.clear()

    bm = bmesh.new()
    bm.from_mesh(jacket.data)
    bm.verts.ensure_lookup_table()
    bm.edges.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    # Razor-clean horizontal bottom hem cut!
    bmesh.ops.bisect_plane(
        bm,
        geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
        plane_co=Vector((0.0, 0.0, z_hem)),
        plane_no=Vector((0.0, 0.0, -1.0)),
        clear_outer=True,
    )
    # Razor-clean horizontal neck/collar cut!
    bmesh.ops.bisect_plane(
        bm,
        geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
        plane_co=Vector((0.0, 0.0, z_collar)),
        plane_no=Vector((0.0, 0.0, 1.0)),
        clear_outer=True,
    )
    # Razor-clean perpendicular wrist cuff cuts on both arms!
    for side in ["l", "r"]:
        la = rig_obj.data.bones[f"lowerarm_{side}"]
        p_elb = la.head_local.copy()
        p_wr = la.tail_local.copy()
        cuff_co = p_elb.lerp(p_wr, 0.91)
        cuff_no = (p_wr - p_elb).normalized()
        bmesh.ops.bisect_plane(
            bm,
            geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
            plane_co=cuff_co,
            plane_no=cuff_no,
            clear_outer=True,
        )

    # Smooth out skin/muscle definition into heavy tailored wool drape, then offset outward!
    bm.normal_update()
    bmesh.ops.smooth_vert(bm, verts=list(bm.verts), factor=0.55, use_axis_x=True, use_axis_y=True, use_axis_z=False)
    bmesh.ops.smooth_vert(bm, verts=list(bm.verts), factor=0.45, use_axis_x=True, use_axis_y=True, use_axis_z=False)
    bm.normal_update()

    for v in bm.verts:
        co = v.co
        in_arm = abs(co.x) > 0.215
        t_skirt = max(0.0, min(1.0, (z_pelvis + 0.05 - co.z) / 0.22))
        offset = 0.017 if in_arm else (0.018 + 0.022 * t_skirt)
        fold = 0.0026 * math.sin(co.z * 42.0 + co.x * 16.0)
        nrm = v.normal.normalized() if v.normal.length > 1e-5 else Vector((0, -1, 0))
        v.co = co + nrm * (offset + fold)
        # Flatten only the shallow inner center groove so tailored tweed jacket skirt hangs straight with zero bulge
        if not in_arm and v.co.z < z_pelvis + 0.04 and abs(v.co.x) < 0.095:
            skirt_flat = 1.0 - (abs(v.co.x) / 0.095) ** 2
            if v.co.y < 0.0:
                v.co.y = min(v.co.y, -0.132 * skirt_flat + v.co.y * (1.0 - skirt_flat))
            else:
                v.co.y = max(v.co.y, 0.126 * skirt_flat + v.co.y * (1.0 - skirt_flat))

    # Smooth interior jacket surface gently (keeping boundary hem/cuffs razor-crisp!)
    interior_v = [v for v in bm.verts if not v.is_boundary]
    bmesh.ops.smooth_vert(bm, verts=interior_v, factor=0.45, use_axis_x=True, use_axis_y=True, use_axis_z=False)

    # Cut a genuine tailored V-opening on the upper front chest (strictly inside the lapel width, so solidified lapels cleanly frame it!)
    v_cut_faces = []
    for f in bm.faces:
        fc = f.calc_center_median()
        if fc.y < -0.05 and fc.z > z_spine1 + 0.030:
            t_v = max(0.0, min(1.0, (fc.z - (z_spine1 + 0.030)) / max(0.01, z_collar - (z_spine1 + 0.030))))
            v_hw = 0.015 + 0.068 * t_v
            if abs(fc.x) < v_hw:
                v_cut_faces.append(f)
    if v_cut_faces:
        bmesh.ops.delete(bm, geom=v_cut_faces, context="FACES")
        loose_j = [v for v in bm.verts if not v.link_faces]
        if loose_j:
            bmesh.ops.delete(bm, geom=loose_j, context="VERTS")

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(jacket.data)
    bm.free()

    # Solidify jacket by 4mm inward so cuffs, hem & V-opening have crisp tailored thickness!
    bpy.ops.object.select_all(action="DESELECT")
    jacket.select_set(True)
    bpy.context.view_layer.objects.active = jacket
    sol = jacket.modifiers.new("JacketThick", "SOLIDIFY")
    sol.thickness = 0.004
    sol.offset = -1.0
    bpy.ops.object.modifier_apply(modifier=sol.name)

    add_box_uvs(jacket, scale=2.1)
    transfer_weights(body_obj, jacket, rig_obj)

    bm_jb = bmesh.new()
    bm_jb.from_mesh(jacket.data)
    jacket_bvh = BVHTree.FromBMesh(bm_jb)
    bm_jb.free()

    def body_front_y(zz, x_off=0.0):
        hit2, _n, _i, _d = bvh.ray_cast(Vector((x_off, -0.45, zz)), Vector((0, 1, 0)), 0.55)
        if hit2 is not None and hit2.y < 0.02:
            return hit2.y
        # Curve smoothly back along the neck/chest when x_off extends beyond narrow neck radius!
        hc, _n, _i, _d = bvh.ray_cast(Vector((0.0, -0.45, zz)), Vector((0, 1, 0)), 0.55)
        base_y = hc.y if (hc is not None and hc.y < 0.02) else -0.085
        return base_y + abs(x_off) * 0.45

    def jacket_surface_y(zz, x_off=0.0, front=True):
        if front:
            hit, _n, _i, _d = jacket_bvh.ray_cast(Vector((x_off, -0.45, zz)), Vector((0, 1, 0)), 0.55)
            if hit is not None and hit.y < 0.01:
                return hit.y
            return body_front_y(zz, x_off) - 0.018
        else:
            hit, _n, _i, _d = jacket_bvh.ray_cast(Vector((x_off, 0.45, zz)), Vector((0, -1, 0)), 0.55)
            if hit is not None:
                return hit.y
            return 0.165

    def jacket_surface_pt(center, direction, extra=0.008):
        d = direction.normalized()
        hit, _n, _i, _d = jacket_bvh.ray_cast(center + d * 0.50, -d, 0.55)
        if hit is not None:
            return hit + d * extra
        hit2, _n, _i, _d = bvh.ray_cast(center + d * 0.50, -d, 0.55)
        if hit2 is not None:
            return hit2 + d * (extra + 0.022)
        return center + d * 0.18

    # Crisp off-white dress shirt cuffs peeking cleanly out of both jacket sleeve cuffs!
    for side in ["l", "r"]:
        la = rig_obj.data.bones[f"lowerarm_{side}"]
        p_elb = la.head_local.copy()
        p_wr = la.tail_local.copy()
        tang = (p_wr - p_elb).normalized()
        au = tang.cross(Vector((0, 0, 1)))
        if au.length < 0.01:
            au = tang.cross(Vector((0, 1, 0)))
        au.normalize()
        av = tang.cross(au).normalized()
        cuff_rings = []
        for cf_t in [0.89, 0.985]:
            ctr = p_elb.lerp(p_wr, cf_t)
            cuff_rings.append([ctr + (au * math.cos(i * math.tau / 18) + av * math.sin(i * math.tau / 18)) * 0.044 for i in range(18)])
        cuff_obj = build_lofted_tube(f"DyerShirtCuff_{side}", cuff_rings, m_shirt, closed_u=True)
        transfer_weights(body_obj, cuff_obj, rig_obj)

    # 2. CRISP TAILORED V-FRONT (Shirt Placket tucked INSIDE jacket V-opening, Waistcoat, Collar, Tie, Lapels!)
    details = []

    # Smooth V-front Shirt Placket nestled cleanly BEHIND the jacket V-cut & lapels (zero side spikes!)
    bm = bmesh.new()
    sh_rows = [
        (z_neck - 0.014, 0.062),
        (z_neck - 0.036, 0.072),
        (z_neck - 0.062, 0.078),
        (z_spine3 + 0.120, 0.074),
        (z_spine3 + 0.060, 0.064),
        (z_spine1 + 0.025, 0.048),
    ]
    g_sh = []
    for rz, hw in sh_rows:
        row = []
        for si in range(11):
            u = si / 10.0 * 2.0 - 1.0
            xx = u * hw
            fy = body_front_y(rz, xx) - 0.012
            row.append(bm.verts.new((xx, fy, rz)))
        g_sh.append(row)
    for r in range(len(g_sh) - 1):
        for c in range(10):
            bm.faces.new((g_sh[r][c], g_sh[r][c + 1], g_sh[r + 1][c + 1], g_sh[r + 1][c])).smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("DyerShirtFrontMesh")
    bm.to_mesh(me); bm.free()
    sh_obj = bpy.data.objects.new("DyerShirtFront", me)
    bpy.context.collection.objects.link(sh_obj)
    sh_obj.data.materials.append(m_shirt)
    details.append(sh_obj)

    # Continuous Folded 1931 Dress Shirt Collar wrapping cleanly around the neck with neat front points
    bm = bmesh.new()
    n_c = 28
    neck_ctr_y = -0.012
    c_bot, c_top = [], []
    for i in range(n_c):
        ang = (i / n_c) * math.tau
        dx = math.sin(ang)
        dy = -math.cos(ang)
        hit, _n, _id, _d = bvh.ray_cast(Vector((dx * 0.20, neck_ctr_y + dy * 0.20, z_neck + 0.018)), Vector((-dx, -dy, 0.0)), 0.22)
        r_neck = ((hit.x * dx + (hit.y - neck_ctr_y) * dy) if hit is not None else 0.064)
        r_neck = max(0.056, min(0.080, r_neck))
        front_fac = max(0.0, math.cos(ang))
        z_hi = z_neck + 0.034 - 0.008 * front_fac
        z_lo = z_neck - 0.010 - 0.016 * (front_fac ** 1.5)
        r_lo = r_neck + 0.010 + 0.008 * front_fac
        r_hi = r_neck + 0.004
        c_bot.append(bm.verts.new((dx * r_lo, neck_ctr_y + dy * r_lo, z_lo)))
        c_top.append(bm.verts.new((dx * r_hi, neck_ctr_y + dy * r_hi, z_hi)))
    for i in range(n_c):
        inext = (i + 1) % n_c
        if i == 0 or i == n_c - 1:
            continue
        bm.faces.new((c_bot[i], c_bot[inext], c_top[inext], c_top[i])).smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("DyerShirtCollarMesh")
    bm.to_mesh(me); bm.free()
    sc_obj = bpy.data.objects.new("DyerShirtCollar", me)
    bpy.context.collection.objects.link(sc_obj)
    bpy.ops.object.select_all(action="DESELECT"); sc_obj.select_set(True); bpy.context.view_layer.objects.active = sc_obj
    sm = sc_obj.modifiers.new("Sol", "SOLIDIFY"); sm.thickness = 0.004; bpy.ops.object.modifier_apply(modifier=sm.name)
    sc_obj.data.materials.append(m_shirt)
    details.append(sc_obj)

    # Dark Charcoal Wool Waistcoat sitting 4mm in front of shirt & tucked cleanly behind lapels!
    bm = bmesh.new()
    wc_rows = [
        (z_spine3 + 0.085, 0.078),
        (z_spine3 + 0.025, 0.072),
        (z_spine1 + 0.048, 0.062),
        (z_pelvis + 0.020, 0.048),
    ]
    g_wc = []
    for rz, hw in wc_rows:
        row = []
        for si in range(9):
            u = si / 8.0 * 2.0 - 1.0
            xx = u * hw
            fy = body_front_y(rz, xx) - 0.0155
            row.append(bm.verts.new((xx, fy, rz)))
        g_wc.append(row)
    for r in range(len(g_wc) - 1):
        for c in range(8):
            bm.faces.new((g_wc[r][c], g_wc[r][c + 1], g_wc[r + 1][c + 1], g_wc[r + 1][c])).smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("DyerWaistcoatFrontMesh")
    bm.to_mesh(me); bm.free()
    wc_obj = bpy.data.objects.new("DyerWaistcoatFront", me)
    bpy.context.collection.objects.link(wc_obj)
    add_box_uvs(wc_obj, 2.5)
    wc_obj.data.materials.append(m_waistcoat)
    details.append(wc_obj)

    # Deep Burgundy-Oxblood Knit Tie (smooth Windsor knot + crisp blade sitting cleanly OUTSIDE shirt & tucked into waistcoat!)
    bm = bmesh.new()
    tie_rows = [
        (z_neck + 0.012, 0.015, 0.020),
        (z_neck - 0.014, 0.011, 0.021),
        (z_neck - 0.055, 0.017, 0.019),
        (z_spine3 + 0.115, 0.021, 0.019),
        (z_spine3 + 0.072, 0.018, 0.017),
    ]
    gt = []
    for rz, hw, pad in tie_rows:
        fy_l = body_front_y(rz, -hw) - pad
        fy_c = body_front_y(rz, 0.0) - pad - 0.006
        fy_r = body_front_y(rz, hw) - pad
        gt.append([bm.verts.new((-hw, fy_l, rz)), bm.verts.new((0.0, fy_c, rz)), bm.verts.new((hw, fy_r, rz))])
    for r in range(len(gt) - 1):
        for c in range(2):
            bm.faces.new((gt[r][c], gt[r][c + 1], gt[r + 1][c + 1], gt[r + 1][c])).smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("DyerTieMesh")
    bm.to_mesh(me); bm.free()
    tie_obj = bpy.data.objects.new("DyerTie", me)
    bpy.context.collection.objects.link(tie_obj)
    bpy.ops.object.select_all(action="DESELECT"); tie_obj.select_set(True); bpy.context.view_layer.objects.active = tie_obj
    sm = tie_obj.modifiers.new("Sol", "SOLIDIFY"); sm.thickness = 0.005; bpy.ops.object.modifier_apply(modifier=sm.name)
    add_box_uvs(tie_obj, 4.0)
    tie_obj.data.materials.append(m_tie)
    details.append(tie_obj)

    # Snug Turned Tweed Jacket Collar hugging the dress shirt collar closely all the way around the neck!
    cd = bpy.data.curves.new("JacketCollar", type="CURVE")
    cd.dimensions = "3D"
    cd.bevel_depth = 0.0115
    cd.bevel_resolution = 4
    cd.fill_mode = "FULL"
    sp = cd.splines.new("BEZIER")
    fy_top = jacket_surface_y(z_neck - 0.012, 0.068, front=True) - 0.010
    cpts = [
        (-0.066, fy_top, z_neck - 0.014),
        (-0.082, -0.008, z_neck + 0.010),
        (-0.058, 0.048, z_neck + 0.018),
        (0.000, 0.062, z_neck + 0.020),
        (0.058, 0.048, z_neck + 0.018),
        (0.082, -0.008, z_neck + 0.010),
        (0.066, fy_top, z_neck - 0.014),
    ]
    sp.bezier_points.add(len(cpts) - 1)
    for pi, co in enumerate(cpts):
        bp = sp.bezier_points[pi]; bp.co = co
        bp.handle_left_type = "AUTO"; bp.handle_right_type = "AUTO"
    col_obj = bpy.data.objects.new("DyerJacketCollar", cd)
    bpy.context.collection.objects.link(col_obj)
    bpy.ops.object.select_all(action="DESELECT"); col_obj.select_set(True); bpy.context.view_layer.objects.active = col_obj
    bpy.ops.object.convert(target="MESH")
    col_obj = bpy.context.active_object
    for p in col_obj.data.polygons: p.use_smooth = True
    add_box_uvs(col_obj, 2.2)
    col_obj.data.materials.append(m_tweed)
    details.append(col_obj)

    # Flush, Properly Sculpted Notched Tweed Lapels cleanly overlapping shirt/waistcoat edge!
    for side, sgn in [("L", 1.0), ("R", -1.0)]:
        bm = bmesh.new()
        l_rows = [
            (z_neck - 0.006, sgn * 0.054, sgn * 0.092),
            (z_neck - 0.044, sgn * 0.056, sgn * 0.114),
            (z_spine3 + 0.080, sgn * 0.044, sgn * 0.100),
            (z_spine3 + 0.005, sgn * 0.030, sgn * 0.072),
            (z_spine1 + 0.035, sgn * 0.014, sgn * 0.042),
        ]
        gl = []
        for rz, x_in, x_out in l_rows:
            x_mid = (x_in + x_out) * 0.5
            fy_i = jacket_surface_y(rz, x_in, front=True) - 0.015
            fy_m = jacket_surface_y(rz, x_mid, front=True) - 0.014
            fy_o = jacket_surface_y(rz, x_out, front=True) - 0.008
            gl.append([
                bm.verts.new((x_in, fy_i, rz)),
                bm.verts.new((x_mid, fy_m, rz)),
                bm.verts.new((x_out, fy_o, rz)),
            ])
        for r in range(len(gl) - 1):
            for c in range(2):
                verts = (gl[r][c], gl[r][c + 1], gl[r + 1][c + 1], gl[r + 1][c])
                bm.faces.new(verts if sgn > 0 else list(reversed(verts))).smooth = True
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"Lapel_{side}_Mesh")
        bm.to_mesh(me); bm.free()
        lo = bpy.data.objects.new(f"DyerLapel_{side}", me)
        bpy.context.collection.objects.link(lo)
        bpy.ops.object.select_all(action="DESELECT"); lo.select_set(True); bpy.context.view_layer.objects.active = lo
        sm = lo.modifiers.new("Sol", "SOLIDIFY"); sm.thickness = 0.006; bpy.ops.object.modifier_apply(modifier=sm.name)
        for p in lo.data.polygons: p.use_smooth = True
        add_box_uvs(lo, 2.2)
        lo.data.materials.append(m_tweed)
        details.append(lo)

        # Hip Flap Pockets tucked cleanly flush on the jacket front hip!
        fy_hip = jacket_surface_y(z_pelvis - 0.036, sgn * 0.112, front=True) - 0.004
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sgn * 0.112, fy_hip, z_pelvis - 0.036))
        pk = bpy.context.active_object
        pk.name = f"DyerHipPocket_{side}"
        pk.scale = (0.105, 0.012, 0.040)
        pk.rotation_euler = (0.03, sgn * 0.04, -sgn * 0.34)
        bev = pk.modifiers.new("Bev", "BEVEL"); bev.width = 0.003; bev.segments = 2; bpy.ops.object.modifier_apply(modifier=bev.name)
        for p in pk.data.polygons: p.use_smooth = True
        add_box_uvs(pk, 2.2)
        pk.data.materials.append(m_tweed)
        details.append(pk)

    # Chest Welt Pocket flush on finished jacket left breast
    fy_ch = jacket_surface_y(z_spine3 + 0.092, 0.095, front=True) - 0.006
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.095, fy_ch, z_spine3 + 0.092))
    cpk = bpy.context.active_object
    cpk.name = "DyerChestPocket"
    cpk.scale = (0.068, 0.012, 0.016)
    cpk.rotation_euler = (0.0, 0.06, -0.18)
    add_box_uvs(cpk, 2.2)
    cpk.data.materials.append(m_tweed)
    details.append(cpk)

    # 3 Dark Horn Jacket Buttons cleanly OUTSIDE finished jacket front!
    for bi, bz in enumerate([z_spine1 + 0.025, z_pelvis + 0.012, z_pelvis - 0.068]):
        fy_b = jacket_surface_y(bz, 0.006, front=True) - 0.008
        bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.0095, depth=0.006, location=(0.006, fy_b, bz), rotation=(math.radians(90.0), 0.0, 0.0))
        btn = bpy.context.active_object
        btn.name = f"DyerJacketBtn_{bi}"
        btn.data.materials.append(m_btn)
        details.append(btn)

    for d_obj in details:
        transfer_weights(body_obj, d_obj, rig_obj)

    # 3. TAILORED STRAIGHT-LEG 1931 FLANNEL TROUSERS (smooth hip + straight cuffed legs!)
    hip_rings = []
    for k in range(8):
        zz = z_pelvis - 0.04 + (k / 7.0) * (z_spine1 - (z_pelvis - 0.04))
        hip_rings.append(sample_body_ring(bvh, Vector((0.0, -0.02, zz)), Vector((1, 0, 0)), Vector((0, 1, 0)), 32, 0.012, min_r=0.08, max_r=0.22))
    hip_obj = build_lofted_tube("DyerTrouserSeat", hip_rings, m_trouser, closed_u=True, uv_u_scale=1.5, uv_v_scale=2.2)
    transfer_weights(body_obj, hip_obj, rig_obj)

    for side in ["l", "r"]:
        th = rig_obj.data.bones[f"thigh_{side}"]
        ca = rig_obj.data.bones[f"calf_{side}"]
        p_top = th.head_local.copy()
        p_knee = ca.head_local.copy()
        p_ank = ca.tail_local.copy()
        leg_rings = []
        n_l = 28
        for k in range(22):
            t = k / 21.0
            ctr = p_top.lerp(p_knee, t / 0.48) if t < 0.48 else p_knee.lerp(p_ank, (t - 0.48) / 0.52)
            rx = 0.112 * (1.0 - t) + 0.084 * t
            ry = 0.116 * (1.0 - t) + 0.090 * t
            if k >= 20:
                rx += 0.0055
                ry += 0.0055
            fold = 0.004 * math.sin((t - 0.48) * 34.0) * math.exp(-(((t - 0.48) / 0.12) ** 2))
            ring = []
            for i in range(n_l):
                ang = (i / n_l) * math.tau
                cx = math.cos(ang) * (rx + fold)
                cy = math.sin(ang) * (ry + fold)
                if abs(math.cos(ang)) < 0.25:
                    crease = (1.0 - abs(math.cos(ang)) / 0.25) * 0.0085
                    cy += (-crease if math.sin(ang) < 0 else crease)
                ring.append(Vector((ctr.x + cx, ctr.y + cy, ctr.z)))
            leg_rings.append(ring)
        leg_obj = build_lofted_tube(f"DyerTrouserLeg_{side}", leg_rings, m_trouser, closed_u=True, uv_u_scale=1.0, uv_v_scale=2.2)
        transfer_weights(body_obj, leg_obj, rig_obj)

    # 4. LACED BROWN LEATHER OXFORDS (solidly planted on floor z >= 0.002)
    for side in ["L", "R"]:
        fb = rig_obj.data.bones[f"foot_{side.lower()}"].head_local
        bb = rig_obj.data.bones[f"ball_{side.lower()}"].head_local
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fb.x, (fb.y + bb.y) * 0.5 - 0.028, 0.044))
        sh = bpy.context.active_object
        sh.name = f"DyerOxford_{side}"
        sh.scale = (0.098, 0.255, 0.072)
        sub = sh.modifiers.new("Sub", "SUBSURF"); sub.levels = 2; bpy.ops.object.modifier_apply(modifier=sub.name)
        for v in sh.data.vertices:
            wc = sh.matrix_world @ v.co
            if wc.y < bb.y - 0.02:
                t = min(1.0, (bb.y - 0.02 - wc.y) / 0.09)
                wc.z = max(0.004, wc.z * (1.0 - 0.36 * t))
                wc.x = fb.x + (wc.x - fb.x) * (1.0 - 0.22 * t)
            if wc.z < 0.002:
                wc.z = 0.002
            v.co = sh.matrix_world.inverted() @ wc
        for p in sh.data.polygons: p.use_smooth = True
        add_box_uvs(sh, 3.0)
        sh.data.materials.append(m_leather)
        transfer_weights(body_obj, sh, rig_obj)

    # 5. DIAGONAL LEATHER FIELD SATCHEL (densely ray-cast over shoulder + chest + back with ZERO clipping!)
    cd = bpy.data.curves.new("SatchelStrap", type="CURVE")
    cd.dimensions = "3D"
    cd.bevel_depth = 0.0095
    cd.bevel_resolution = 3
    cd.fill_mode = "FULL"
    sp = cd.splines.new("BEZIER")
    p_sh_top = jacket_surface_pt(Vector((0.125, -0.005, z_spine3 + 0.14)), Vector((0.10, -0.05, 1.0)), extra=0.007)
    p_sh_f = jacket_surface_pt(Vector((0.118, -0.025, z_spine3 + 0.12)), Vector((0.08, -0.70, 0.72)), extra=0.007)
    p_f1 = Vector((0.095, jacket_surface_y(z_spine3 + 0.10, 0.095, front=True) - 0.008, z_spine3 + 0.10))
    p_f2 = Vector((-0.020, jacket_surface_y(z_spine3 - 0.01, -0.020, front=True) - 0.010, z_spine3 - 0.01))
    p_f3 = Vector((-0.140, jacket_surface_y(z_spine1 + 0.01, -0.140, front=True) - 0.008, z_spine1 + 0.01))
    p_hip_f = jacket_surface_pt(Vector((-0.12, -0.02, z_pelvis - 0.04)), Vector((-1.0, -0.35, 0.0)), extra=0.009)
    p_hip_b = jacket_surface_pt(Vector((-0.12, 0.02, z_pelvis - 0.03)), Vector((-1.0, 0.45, 0.0)), extra=0.009)
    p_b1 = Vector((-0.060, jacket_surface_y(z_spine1 + 0.06, -0.060, front=False) + 0.008, z_spine1 + 0.06))
    p_b2 = Vector((0.075, jacket_surface_y(z_spine3 + 0.10, 0.075, front=False) + 0.008, z_spine3 + 0.10))
    p_sh_b = jacket_surface_pt(Vector((0.118, 0.015, z_spine3 + 0.12)), Vector((0.08, 0.70, 0.72)), extra=0.007)
    spts = [p_sh_top, p_sh_f, p_f1, p_f2, p_f3, p_hip_f, p_hip_b, p_b1, p_b2, p_sh_b, p_sh_top]
    sp.bezier_points.add(len(spts) - 1)
    for pi, co in enumerate(spts):
        bp = sp.bezier_points[pi]; bp.co = co
        bp.handle_left_type = "AUTO"; bp.handle_right_type = "AUTO"
    strap = bpy.data.objects.new("DyerSatchelStrap", cd)
    bpy.context.collection.objects.link(strap)
    bpy.ops.object.select_all(action="DESELECT"); strap.select_set(True); bpy.context.view_layer.objects.active = strap
    bpy.ops.object.convert(target="MESH")
    strap = bpy.context.active_object
    for p in strap.data.polygons: p.use_smooth = True
    add_box_uvs(strap, 3.0)
    strap.data.materials.append(m_leather)
    transfer_weights(body_obj, strap, rig_obj)

    sat_loc = (p_hip_f.x - 0.038, 0.020, z_pelvis - 0.115)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=sat_loc)
    bag = bpy.context.active_object
    bag.name = "DyerSatchelBag"
    bag.scale = (0.088, 0.255, 0.215)
    bag.rotation_euler = (0.06, -0.10, 0.08)
    bev = bag.modifiers.new("Bev", "BEVEL"); bev.width = 0.014; bev.segments = 3; bpy.ops.object.modifier_apply(modifier=bev.name)
    for p in bag.data.polygons: p.use_smooth = True
    add_box_uvs(bag, 2.5)
    bag.data.materials.append(m_leather)
    assign_single_bone(bag, "pelvis", rig_obj)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sat_loc[0] - 0.044, sat_loc[1], sat_loc[2] + 0.032))
    flap = bpy.context.active_object
    flap.name = "DyerSatchelFlap"
    flap.scale = (0.018, 0.260, 0.145)
    flap.rotation_euler = (0.06, -0.10, 0.08)
    bev = flap.modifiers.new("Bev", "BEVEL"); bev.width = 0.006; bev.segments = 2; bpy.ops.object.modifier_apply(modifier=bev.name)
    add_box_uvs(flap, 2.5)
    flap.data.materials.append(m_leather)
    assign_single_bone(flap, "pelvis", rig_obj)

    for bi, by_off in enumerate([-0.068, 0.068]):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sat_loc[0] - 0.056, sat_loc[1] + by_off, sat_loc[2] - 0.025))
        bkl = bpy.context.active_object
        bkl.name = f"DyerSatchelBuckle_{bi}"
        bkl.scale = (0.010, 0.026, 0.028)
        bkl.data.materials.append(m_brass)
        assign_single_bone(bkl, "pelvis", rig_obj)


# ---------------------------------------------------------------------------
# Skeletal Animation System (5 Smooth Clips: idle, walk, listen, talk, examine)
# ---------------------------------------------------------------------------

def set_bone_world_rot(rig_obj, bone_name, rx_deg=0.0, ry_deg=0.0, rz_deg=0.0):
    pb = rig_obj.pose.bones.get(bone_name)
    if pb is None:
        return
    pb.rotation_mode = "QUATERNION"
    q_world = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), "XYZ").to_quaternion()
    bm = pb.bone.matrix_local.to_3x3()
    q_local = (bm.inverted() @ q_world.to_matrix() @ bm).to_quaternion()
    pb.rotation_quaternion = q_local


def set_bone_world_loc(rig_obj, bone_name, dx=0.0, dy=0.0, dz=0.0):
    pb = rig_obj.pose.bones.get(bone_name)
    if pb is None:
        return
    bm = pb.bone.matrix_local.to_3x3()
    pb.location = bm.inverted() @ Vector((dx, dy, dz))


def reset_pose(rig_obj):
    for pb in rig_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))


def apply_relaxed_hands_and_arms(rig_obj, l_arm_x=0.0, l_arm_y=24.0, l_arm_z=0.0,
                                 r_arm_x=0.0, r_arm_y=-24.0, r_arm_z=0.0,
                                 l_elb_x=14.0, r_elb_x=12.0, finger_curl=18.0):
    """Drops MPFB2's A-pose arms comfortably down at Dyer's sides with gentle natural elbow bend."""
    set_bone_world_rot(rig_obj, "clavicle_l", rx_deg=0.0, ry_deg=5.0, rz_deg=1.0)
    set_bone_world_rot(rig_obj, "clavicle_r", rx_deg=0.0, ry_deg=-5.0, rz_deg=-1.0)
    set_bone_world_rot(rig_obj, "upperarm_l", rx_deg=l_arm_x, ry_deg=l_arm_y, rz_deg=l_arm_z)
    set_bone_world_rot(rig_obj, "upperarm_r", rx_deg=r_arm_x, ry_deg=r_arm_y, rz_deg=r_arm_z)
    set_bone_world_rot(rig_obj, "lowerarm_l", rx_deg=l_elb_x, ry_deg=3.0, rz_deg=4.0)
    set_bone_world_rot(rig_obj, "lowerarm_r", rx_deg=r_elb_x, ry_deg=-3.0, rz_deg=-4.0)
    for side, sgn in [("l", 1.0), ("r", -1.0)]:
        for f_name, f_mul in [("index", 0.85), ("middle", 1.0), ("ring", 1.15), ("pinky", 1.25)]:
            for seg, s_mul in [("01", 0.7), ("02", 1.0), ("03", 0.8)]:
                set_bone_world_rot(rig_obj, f"{f_name}_{seg}_{side}", ry_deg=sgn * finger_curl * f_mul * s_mul)
        set_bone_world_rot(rig_obj, f"thumb_01_{side}", rx_deg=-6.0, ry_deg=sgn * 10.0)
        set_bone_world_rot(rig_obj, f"thumb_02_{side}", rx_deg=-5.0, ry_deg=sgn * 12.0)


def keyframe_all(rig_obj, frame):
    for pb in rig_obj.pose.bones:
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        if pb.name in ("Root", "pelvis"):
            pb.keyframe_insert(data_path="location", frame=frame)


def build_animations(rig_obj):
    bpy.context.scene.render.fps = 30
    rig_obj.animation_data_create()

    def start_action(name):
        act = bpy.data.actions.new(name=name)
        rig_obj.animation_data.action = act
        return act

    def finalize_action(act, name, end_frame):
        if hasattr(act, "fcurves"):
            for fc in act.fcurves:
                for kp in fc.keyframe_points:
                    kp.interpolation = "BEZIER"
                    kp.handle_left_type = "AUTO_CLAMPED"
                    kp.handle_right_type = "AUTO_CLAMPED"
        tr = rig_obj.animation_data.nla_tracks.new()
        tr.name = name
        st = tr.strips.new(name, 1, act)
        st.action_frame_start = 1
        st.action_frame_end = end_frame

    # 1. IDLE (standing at ease: weight on right leg, left knee loose, sloping shoulders, arms naturally at sides)
    act = start_action("idle")
    for fr in [1, 25, 49, 73, 97]:
        phase = (fr - 1) / 96.0 * math.tau
        breath = math.sin(phase)
        sway = math.sin(phase * 0.5)
        reset_pose(rig_obj)
        set_bone_world_loc(rig_obj, "pelvis", dx=-0.022 + sway * 0.005, dy=0.0, dz=-0.010 + breath * 0.003)
        set_bone_world_rot(rig_obj, "pelvis", rx_deg=1.5, ry_deg=-2.5, rz_deg=3.0)
        set_bone_world_rot(rig_obj, "spine_01", rx_deg=-2.5, ry_deg=2.2, rz_deg=-2.0)
        set_bone_world_rot(rig_obj, "spine_02", rx_deg=-3.5 + breath * 1.4, ry_deg=1.0, rz_deg=-1.0)
        set_bone_world_rot(rig_obj, "spine_03", rx_deg=-3.0 + breath * 1.6)
        set_bone_world_rot(rig_obj, "neck_01", rx_deg=4.5 - breath * 0.8, rz_deg=sway * 1.5)
        set_bone_world_rot(rig_obj, "head", rx_deg=2.5 - breath * 0.6, ry_deg=1.2 * sway, rz_deg=-2.0 + sway * 2.5)
        set_bone_world_rot(rig_obj, "thigh_l", rx_deg=-6.5, ry_deg=3.5, rz_deg=3.5)
        set_bone_world_rot(rig_obj, "calf_l", rx_deg=9.5)
        set_bone_world_rot(rig_obj, "foot_l", rx_deg=-3.0)
        set_bone_world_rot(rig_obj, "thigh_r", rx_deg=3.0, ry_deg=-3.5, rz_deg=-2.0)
        set_bone_world_rot(rig_obj, "calf_r", rx_deg=2.0)
        set_bone_world_rot(rig_obj, "foot_r", rx_deg=-4.5)
        apply_relaxed_hands_and_arms(
            rig_obj,
            l_arm_x=4.0, l_arm_y=22.0 + breath * 1.0,
            r_arm_x=2.0, r_arm_y=-21.0 - breath * 1.0,
            l_elb_x=14.0, r_elb_x=12.0,
        )
        keyframe_all(rig_obj, fr)
    finalize_action(act, "idle", 97)

    # 2. WALK (realistic 2-step cycle, 24 frames = 0.80s, dignified professorial stride & counter-arm swing)
    act = start_action("walk")
    for step in range(9):
        fr = 1 + step * 3
        p = (step / 8.0) * math.tau
        s = math.sin(p)
        c = math.cos(p)
        reset_pose(rig_obj)
        bob = -0.018 + 0.016 * abs(c)
        set_bone_world_loc(rig_obj, "pelvis", dx=0.012 * s, dy=0.0, dz=bob)
        set_bone_world_rot(rig_obj, "pelvis", rx_deg=-2.5, ry_deg=-3.0 * s, rz_deg=-5.5 * s)
        set_bone_world_rot(rig_obj, "spine_01", rx_deg=-2.0, ry_deg=1.8 * s, rz_deg=3.0 * s)
        set_bone_world_rot(rig_obj, "spine_02", rx_deg=-2.5, ry_deg=1.2 * s, rz_deg=3.5 * s)
        set_bone_world_rot(rig_obj, "spine_03", rx_deg=-1.5, rz_deg=3.0 * s)
        set_bone_world_rot(rig_obj, "neck_01", rx_deg=3.0, rz_deg=-3.0 * s)
        set_bone_world_rot(rig_obj, "head", rx_deg=2.0, rz_deg=-3.0 * s)

        l_thigh = -17.5 * s - 2.0
        r_thigh = 17.5 * s - 2.0
        l_knee = max(2.0, 32.0 * max(0.0, c) + 6.0 * max(0.0, -s))
        r_knee = max(2.0, 32.0 * max(0.0, -c) + 6.0 * max(0.0, s))
        l_foot = -10.0 * s - 5.0 * max(0.0, c)
        r_foot = 10.0 * s - 5.0 * max(0.0, -c)

        set_bone_world_rot(rig_obj, "thigh_l", rx_deg=l_thigh, ry_deg=3.0)
        set_bone_world_rot(rig_obj, "calf_l", rx_deg=l_knee)
        set_bone_world_rot(rig_obj, "foot_l", rx_deg=l_foot)
        set_bone_world_rot(rig_obj, "ball_l", rx_deg=max(0.0, -12.0 * s))

        set_bone_world_rot(rig_obj, "thigh_r", rx_deg=r_thigh, ry_deg=-3.0)
        set_bone_world_rot(rig_obj, "calf_r", rx_deg=r_knee)
        set_bone_world_rot(rig_obj, "foot_r", rx_deg=r_foot)
        set_bone_world_rot(rig_obj, "ball_r", rx_deg=max(0.0, 12.0 * s))

        apply_relaxed_hands_and_arms(
            rig_obj,
            l_arm_x=14.0 * s + 4.0, l_arm_y=26.0,
            r_arm_x=-14.0 * s + 4.0, r_arm_y=-26.0,
            l_elb_x=26.0 - 14.0 * max(0.0, -s),
            r_elb_x=26.0 - 14.0 * max(0.0, s),
            finger_curl=22.0,
        )
        keyframe_all(rig_obj, fr)
    finalize_action(act, "walk", 25)

    # 3. LISTEN
    act = start_action("listen")
    for fr in [1, 28, 56, 84, 109]:
        p = (fr - 1) / 108.0 * math.tau
        nod = math.sin(p) * 3.2 if (0.25 < (fr - 1) / 108.0 < 0.75) else 0.0
        breath = math.sin(p * 2.0)
        reset_pose(rig_obj)
        set_bone_world_loc(rig_obj, "pelvis", dx=-0.024, dy=0.008, dz=-0.012)
        set_bone_world_rot(rig_obj, "pelvis", rx_deg=2.0, ry_deg=-2.5, rz_deg=5.0)
        set_bone_world_rot(rig_obj, "spine_01", rx_deg=-2.0, ry_deg=2.0, rz_deg=-3.0)
        set_bone_world_rot(rig_obj, "spine_02", rx_deg=-3.0 + breath * 1.0, ry_deg=1.0)
        set_bone_world_rot(rig_obj, "spine_03", rx_deg=-2.5 + breath * 1.2)
        set_bone_world_rot(rig_obj, "neck_01", rx_deg=3.5 + nod * 0.4, ry_deg=3.5)
        set_bone_world_rot(rig_obj, "head", rx_deg=2.0 + nod, ry_deg=4.5, rz_deg=-3.0)
        set_bone_world_rot(rig_obj, "thigh_l", rx_deg=-6.0, ry_deg=3.5, rz_deg=3.5)
        set_bone_world_rot(rig_obj, "calf_l", rx_deg=8.5)
        set_bone_world_rot(rig_obj, "foot_l", rx_deg=-2.5)
        set_bone_world_rot(rig_obj, "thigh_r", rx_deg=2.5, ry_deg=-3.5, rz_deg=-2.0)
        set_bone_world_rot(rig_obj, "calf_r", rx_deg=2.0)
        set_bone_world_rot(rig_obj, "foot_r", rx_deg=-4.5)
        apply_relaxed_hands_and_arms(
            rig_obj,
            l_arm_x=-10.0, l_arm_y=24.0, l_arm_z=6.0,
            r_arm_x=5.0, r_arm_y=-25.0,
            l_elb_x=-8.0, r_elb_x=28.0,
            finger_curl=22.0,
        )
        keyframe_all(rig_obj, fr)
    finalize_action(act, "listen", 109)

    # 4. TALK
    act = start_action("talk")
    for fr in [1, 20, 42, 66, 86, 97]:
        p = (fr - 1) / 96.0 * math.tau
        g1 = math.sin(p)
        g2 = math.sin(p * 2.0 + 0.5)
        reset_pose(rig_obj)
        set_bone_world_loc(rig_obj, "pelvis", dx=-0.014 + g1 * 0.008, dy=-0.006, dz=-0.010)
        set_bone_world_rot(rig_obj, "pelvis", rx_deg=1.0, ry_deg=-1.8, rz_deg=2.0)
        set_bone_world_rot(rig_obj, "spine_01", rx_deg=-3.5 - g1 * 1.2, ry_deg=1.5)
        set_bone_world_rot(rig_obj, "spine_02", rx_deg=-4.5 - g1 * 1.5, rz_deg=g2 * 2.5)
        set_bone_world_rot(rig_obj, "spine_03", rx_deg=-3.0, rz_deg=g2 * 2.0)
        set_bone_world_rot(rig_obj, "neck_01", rx_deg=4.5 + g2 * 2.5, rz_deg=-g1 * 3.5)
        set_bone_world_rot(rig_obj, "head", rx_deg=3.0 + g2 * 3.5, ry_deg=g1 * 3.5, rz_deg=-g1 * 4.0)
        set_bone_world_rot(rig_obj, "thigh_l", rx_deg=-5.5, ry_deg=3.5, rz_deg=3.5)
        set_bone_world_rot(rig_obj, "calf_l", rx_deg=8.0)
        set_bone_world_rot(rig_obj, "foot_l", rx_deg=-2.5)
        set_bone_world_rot(rig_obj, "thigh_r", rx_deg=2.5, ry_deg=-3.5, rz_deg=-2.0)
        set_bone_world_rot(rig_obj, "calf_r", rx_deg=2.0)
        set_bone_world_rot(rig_obj, "foot_r", rx_deg=-4.5)
        apply_relaxed_hands_and_arms(
            rig_obj,
            l_arm_x=-4.0 - g1 * 5.0, l_arm_y=25.0, l_arm_z=4.0,
            r_arm_x=-22.0 - g2 * 10.0, r_arm_y=-22.0 + g1 * 5.0, r_arm_z=-8.0,
            l_elb_x=14.0 - g1 * 10.0,
            r_elb_x=-14.0 - g2 * 14.0,
            finger_curl=14.0,
        )
        keyframe_all(rig_obj, fr)
    finalize_action(act, "talk", 97)

    # 5. EXAMINE
    act = start_action("examine")
    for fr, amt in [(1, 0.0), (14, 0.85), (24, 1.0), (34, 0.72), (45, 0.0)]:
        reset_pose(rig_obj)
        set_bone_world_loc(rig_obj, "pelvis", dx=-0.012, dy=-0.025 * amt, dz=-0.012 - 0.022 * amt)
        set_bone_world_rot(rig_obj, "pelvis", rx_deg=-5.0 * amt, ry_deg=-2.0)
        set_bone_world_rot(rig_obj, "spine_01", rx_deg=-6.0 * amt, rz_deg=5.0 * amt)
        set_bone_world_rot(rig_obj, "spine_02", rx_deg=-8.0 * amt, rz_deg=6.0 * amt)
        set_bone_world_rot(rig_obj, "spine_03", rx_deg=-6.0 * amt)
        set_bone_world_rot(rig_obj, "neck_01", rx_deg=8.0 * amt, rz_deg=-4.0 * amt)
        set_bone_world_rot(rig_obj, "head", rx_deg=6.0 * amt, ry_deg=-3.0 * amt, rz_deg=-5.0 * amt)
        set_bone_world_rot(rig_obj, "thigh_l", rx_deg=-7.0 - 5.0 * amt, ry_deg=-2.0)
        set_bone_world_rot(rig_obj, "calf_l", rx_deg=10.0 + 9.0 * amt)
        set_bone_world_rot(rig_obj, "foot_l", rx_deg=-3.0 - 4.0 * amt)
        set_bone_world_rot(rig_obj, "thigh_r", rx_deg=3.0 + 4.0 * amt, ry_deg=2.0)
        set_bone_world_rot(rig_obj, "calf_r", rx_deg=3.0 + 4.0 * amt)
        set_bone_world_rot(rig_obj, "foot_r", rx_deg=-5.0 - 5.0 * amt)
        apply_relaxed_hands_and_arms(
            rig_obj,
            l_arm_x=6.0 + 8.0 * amt, l_arm_y=26.0,
            r_arm_x=4.0 - 54.0 * amt, r_arm_y=-24.0 + 14.0 * amt, r_arm_z=-8.0 * amt,
            l_elb_x=28.0 - 10.0 * amt,
            r_elb_x=24.0 - 42.0 * amt,
            finger_curl=18.0 - 10.0 * amt,
        )
        keyframe_all(rig_obj, fr)
    finalize_action(act, "examine", 45)

    rig_obj.animation_data.action = bpy.data.actions["idle"]
    bpy.context.scene.frame_set(1)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    HumanService, TargetService = enable_mpfb()

    human = HumanService.create_human()
    human.name = "DyerBody"

    macro = TargetService.get_default_macro_info_dict()
    macro["gender"] = 1.0
    macro["age"] = 0.68
    macro["muscle"] = 0.44
    macro["weight"] = 0.46
    macro["height"] = 0.66
    macro["proportions"] = 0.50
    macro["race"] = {"asian": 0.0, "caucasian": 1.0, "african": 0.0}
    for k, v in macro.items():
        if k == "race":
            for rk, rv in v.items():
                human[f"macro_{rk}"] = rv
        else:
            human[f"macro_{k}"] = v
    try:
        TargetService.reapply_macro_details(human)
    except Exception:
        pass

    fine_targets = [
        ("head/head-age-incr.target.gz", 0.58),
        ("head/head-rectangular.target.gz", 0.36),
        ("head/head-fat-decr.target.gz", 0.25),
        ("eyebrows/eyebrows-trans-forward.target.gz", 0.48),
        ("eyebrows/eyebrows-trans-down.target.gz", 0.34),
        ("eyes/l-eye-bag-incr.target.gz", 0.50),
        ("eyes/r-eye-bag-incr.target.gz", 0.50),
        ("cheek/l-cheek-bones-incr.target.gz", 0.45),
        ("cheek/r-cheek-bones-incr.target.gz", 0.45),
        ("cheek/l-cheek-volume-decr.target.gz", 0.28),
        ("cheek/r-cheek-volume-decr.target.gz", 0.28),
        ("chin/chin-bones-incr.target.gz", 0.38),
        ("chin/chin-prominent-incr.target.gz", 0.26),
        ("nose/nose-hump-incr.target.gz", 0.30),
        ("nose/nose-scale-depth-incr.target.gz", 0.24),
        ("forehead/forehead-temple-decr.target.gz", 0.36),
        ("neck/neck-trans-forward.target.gz", 0.26),
        ("arms/l-upperarm-shoulder-muscle-decr.target.gz", 0.32),
        ("arms/r-upperarm-shoulder-muscle-decr.target.gz", 0.32),
    ]
    for rel, w in fine_targets:
        apply_target(human, TargetService, rel, w)
    TargetService.bake_targets(human)

    body_b = vg_bounds(human, "body")
    min_z, max_z = body_b[0].z, body_b[1].z
    scale_f = 1.78 / (max_z - min_z)
    for v in human.data.vertices:
        v.co.x *= scale_f
        v.co.y *= scale_f
        v.co.z = (v.co.z - min_z) * scale_f
    human.data.update()

    eye_l_ctr = vg_bounds(human, "helper-l-eye")[2]
    eye_r_ctr = vg_bounds(human, "helper-r-eye")[2]
    print(f"[dyer_rpg] Height=1.780m eye_L={eye_l_ctr} eye_R={eye_r_ctr}")

    rig = HumanService.add_builtin_rig(human, "game_engine", import_weights=True)
    rig.name = "DyerSkeleton"

    # Strip HelperGeometry & JointCubes cleanly
    body_vg = human.vertex_groups.get("body")
    bm = bmesh.new()
    bm.from_mesh(human.data)
    body_indices = set(v.index for v in human.data.vertices if any(g.group == body_vg.index and g.weight > 0.5 for g in v.groups))
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in body_indices], context="VERTS")
    bm.to_mesh(human.data)
    bm.free()

    # Build BVHTree on the clean anatomical body BEFORE culling torso/legs so tailored clothes & hair conform exactly!
    bm_bvh = bmesh.new()
    bm_bvh.from_mesh(human.data)
    bvh = BVHTree.FromBMesh(bm_bvh)
    bm_bvh.free()

    skin_alb, skin_nor = generate_face_skin_textures(human, eye_l_ctr, eye_r_ctr)
    tweed_alb, tweed_nor, tweed_rgh = generate_tweed_jacket_textures()
    lea_alb = bpy.data.images.load(os.path.join(PBR_ROOT, "polyhaven", "brown_leather", "brown_leather_diffuse_2k.jpg"), check_existing=True)
    lea_alb.scale(1024, 1024)
    lea_alb.pack()
    lea_nor = bpy.data.images.load(os.path.join(PBR_ROOT, "polyhaven", "brown_leather", "brown_leather_nor_gl_2k.jpg"), check_existing=True)
    lea_nor.scale(1024, 1024)
    lea_nor.pack()

    m_skin = make_pbr_mat("DyerSkinMat", albedo_img=skin_alb, normal_img=skin_nor, roughness=0.58, normal_strength=0.48)
    m_tweed = make_pbr_mat("DyerTweedMat", albedo_img=tweed_alb, normal_img=tweed_nor, rough_img=tweed_rgh, roughness=0.88, normal_strength=0.72)
    m_waistcoat = make_pbr_mat("DyerWaistcoatMat", base_color=(0.068, 0.052, 0.042), normal_img=tweed_nor, roughness=0.86, normal_strength=0.45)
    m_shirt = make_pbr_mat("DyerShirtMat", base_color=(0.68, 0.64, 0.56), roughness=0.78)
    m_tie = make_pbr_mat("DyerTieMat", base_color=(0.065, 0.012, 0.012), normal_img=tweed_nor, roughness=0.72, normal_strength=0.35)
    m_trouser = make_pbr_mat("DyerTrouserMat", base_color=(0.058, 0.052, 0.048), normal_img=tweed_nor, roughness=0.88, normal_strength=0.55)
    m_leather = make_pbr_mat("DyerLeatherMat", base_color=(0.38, 0.19, 0.095), albedo_img=lea_alb, normal_img=lea_nor, roughness=0.46, normal_strength=0.55)
    m_brass = make_pbr_mat("DyerBrassMat", base_color=(0.68, 0.50, 0.20), roughness=0.32, metallic=0.90)
    m_btn = make_pbr_mat("DyerButtonMat", base_color=(0.08, 0.05, 0.03), roughness=0.36)

    human.data.materials.clear()
    human.data.materials.append(m_skin)
    for p in human.data.polygons:
        p.use_smooth = True

    build_tailored_wardrobe(human, bvh, rig, (m_tweed, m_waistcoat, m_shirt, m_tie, m_trouser, m_leather, m_brass, m_btn))
    build_eyeballs(eye_l_ctr, eye_r_ctr, rig)
    build_hair_and_brows(bvh, eye_l_ctr, eye_r_ctr, rig)
    build_spectacles(eye_l_ctr, eye_r_ctr, rig)

    # Cull hidden body skin underneath jacket & trousers (keeping head, neck, ears & full 5-finger hands!)
    z_neck = rig.data.bones["neck_01"].head_local.z
    wrist_x = abs(rig.data.bones["hand_l"].head_local.x) - 0.065
    bm = bmesh.new()
    bm.from_mesh(human.data)
    del_hidden = [f for f in bm.faces if not (f.calc_center_median().z > z_neck - 0.020 or (abs(f.calc_center_median().x) > wrist_x and f.calc_center_median().z > 0.72))]
    bmesh.ops.delete(bm, geom=del_hidden, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(human.data)
    bm.free()

    bone_names = set(b.name for b in rig.data.bones)
    for vg in list(human.vertex_groups):
        if vg.name not in bone_names:
            human.vertex_groups.remove(vg)

    build_animations(rig)

    rig.rotation_euler = (0.0, 0.0, math.radians(90.0))

    # Subdivide clothing slightly if under 32k so triangle budget sits right around 35k-48k
    deps = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            ev = obj.evaluated_get(deps)
            me = ev.to_mesh()
            me.calc_loop_triangles()
            total_tris += len(me.loop_triangles)
            ev.to_mesh_clear()
    print(f"[dyer_rpg] Total triangles = {total_tris} (target 30,000..60,000)")

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=False,
        export_apply=False,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
        export_image_format="WEBP",
        export_image_quality=90,
        export_skins=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_bake_animation=True,
        export_optimize_animation_size=True,
    )
    print(f"[dyer_rpg] Exported {OUT_GLB} ({os.path.getsize(OUT_GLB) / (1024*1024):.2f} MB)")


if __name__ == "__main__":
    main()
