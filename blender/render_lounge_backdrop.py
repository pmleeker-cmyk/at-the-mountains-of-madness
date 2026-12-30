"""
Renders the Faculty Lounge Cycles backdrops (explore + mercer talk cameras)
from the Godot-exported room GLTF using CC0 scanned 2K PBR materials from
Poly Haven and ambientCG, with hand-layered wear (scuffed boards, cracked
leather, hearth soot, worn rug path) and rich warm firelight vs cool
October morning window light.

Usage:
  # Fast 540p preview to iterate on look:
  blender --background --python blender/render_lounge_backdrop.py -- --preview

  # Full 2160p wide (5184x2160, 2.4:1 > 21:9) production renders:
  blender --background --python blender/render_lounge_backdrop.py
"""

import argparse
import json
import math
import os
import sys
import urllib.request
import zipfile

import bpy
from mathutils import Vector

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PBR_ROOT = "/tmp/pbr_assets"
DEFAULT_GLB = "/tmp/lounge_room_export.glb"
OUT_DIR = os.path.join(REPO_ROOT, "assets", "textures")

# Exact camera definitions matching scripts/rpg/rpg_study_stage.gd (Godot coordinates)
CAMERAS = {
    "explore": {
        "pos": (6.35, 3.00, 5.75),
        "look_at": (10.28, 0.72, 0.24),
        "fov": 35.0,
        "out": os.path.join(OUT_DIR, "rpg_lounge_backdrop_explore.webp"),
    },
    "mercer": {
        "pos": (13.15, 2.58, 4.15),
        "look_at": (12.25, 1.05, -2.10),
        "fov": 38.0,
        "out": os.path.join(OUT_DIR, "rpg_lounge_backdrop_mercer.webp"),
    },
}


def godot_to_blender(v):
    """Converts Godot (x, y, z) to Blender (x, -z, y) matching glTF import."""
    return Vector((v[0], -v[2], v[1]))


def ensure_pbr_assets():
    """Downloads CC0 2K PBR maps from Poly Haven & ambientCG if not already cached."""
    def fetch_json(url):
        req = urllib.request.Request(url, headers={"User-Agent": "NotesFromTheNorthwing/1.0"})
        with urllib.request.urlopen(req, timeout=20) as r:
            return json.loads(r.read().decode())

    def download(url, dest):
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        if os.path.exists(dest) and os.path.getsize(dest) > 1000:
            return
        req = urllib.request.Request(url, headers={"User-Agent": "NotesFromTheNorthwing/1.0"})
        with urllib.request.urlopen(req, timeout=60) as r, open(dest, "wb") as f:
            f.write(r.read())

    ph_assets = [
        "herringbone_parquet", "dark_wooden_planks", "american_walnut_veneer",
        "dark_wood", "large_sandstone_blocks_01", "brown_leather",
        "leather_red_02", "caban", "metal_plate_02",
    ]
    for aid in ph_assets:
        d = os.path.join(PBR_ROOT, "polyhaven", aid)
        if os.path.isdir(d) and len(os.listdir(d)) >= 3:
            continue
        files = fetch_json(f"https://api.polyhaven.com/files/{aid}")
        for mk in ["Diffuse", "Rough", "nor_gl", "Metal", "AO", "arm"]:
            if mk in files and "2k" in files[mk]:
                fd = files[mk]["2k"]
                ext = "jpg" if "jpg" in fd else ("png" if "png" in fd else None)
                if ext:
                    download(fd[ext]["url"], os.path.join(d, f"{aid}_{mk.lower()}_2k.{ext}"))

    for aid in ["Metal048A", "Carpet016", "Fabric030", "Fabric085"]:
        outd = os.path.join(PBR_ROOT, "ambientcg", aid)
        if os.path.isdir(outd) and len(os.listdir(outd)) >= 3:
            continue
        data = fetch_json(f"https://ambientcg.com/api/v2/full_json?id={aid}&include=downloadData")
        for a in data.get("foundAssets", []):
            dls = a.get("downloadFolders", {}).get("default", {}).get("downloadFiletypeCategories", {}).get("zip", {}).get("downloads", [])
            for item in dls:
                if item.get("attribute") == "2K-JPG":
                    zp = os.path.join(PBR_ROOT, "ambientcg", f"{aid}_2K-JPG.zip")
                    download(item["downloadLink"], zp)
                    os.makedirs(outd, exist_ok=True)
                    with zipfile.ZipFile(zp) as zf:
                        zf.extractall(outd)
                    break


_IMG_CACHE = {}


def load_img(path, colorspace="sRGB"):
    key = (path, colorspace)
    if key in _IMG_CACHE and _IMG_CACHE[key].name in bpy.data.images:
        return _IMG_CACHE[key]
    img = bpy.data.images.load(path, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    _IMG_CACHE[key] = img
    return img


def ph_path(aid, kind):
    p = os.path.join(PBR_ROOT, "polyhaven", aid, f"{aid}_{kind}_2k.jpg")
    if os.path.exists(p):
        return p
    p2 = p.replace(".jpg", ".png")
    return p2 if os.path.exists(p2) else None


def acg_path(aid, suffix):
    p = os.path.join(PBR_ROOT, "ambientcg", aid, f"{aid}_2K-JPG_{suffix}.jpg")
    return p if os.path.exists(p) else None


def add_bevel_normal(nt, bsdf, normal_socket=None, bevel_radius=0.012):
    # Connect scanned 2K normal maps directly (our sculpted meshes already carry geometric bevels;
    # avoiding per-hit ray-traced ShaderNodeBevel makes 5184x2160 CPU Cycles ~5x faster with crisp detail!)
    if normal_socket is not None:
        nt.links.new(normal_socket, bsdf.inputs["Normal"])
    return None


def make_pbr_tex_nodes(nt, scale=(1.0, 1.0, 1.0), use_object_box=True):
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = scale
    if use_object_box:
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    else:
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
    return tc, mp


def img_node(nt, path, vec_out, colorspace="sRGB", box_blend=0.2, use_box=True):
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = load_img(path, colorspace)
    if use_box:
        n.projection = "BOX"
        n.projection_blend = box_blend
    nt.links.new(vec_out, n.inputs["Vector"])
    return n


# ---------------------------------------------------------------------------
# Hand-crafted Cycles Shader Builders (Scanned 2K PBR + Hand-Layered Wear)
# ---------------------------------------------------------------------------

def build_floor_material():
    """Scanned herringbone parquet with hand-layered walking scuffs and fire-reflecting polish variation."""
    m = bpy.data.materials.new("Cycles_LoungeFloor")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # World-space XY mapping so every floor tile aligns seamlessly with zero seams
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (0.48, 0.48, 0.48)
    nt.links.new(geom.outputs["Position"], mp.inputs["Vector"])

    diff = img_node(nt, ph_path("herringbone_parquet", "diffuse"), mp.outputs["Vector"], "sRGB", use_box=False)
    rough = img_node(nt, ph_path("herringbone_parquet", "rough"), mp.outputs["Vector"], "Non-Color", use_box=False)
    nor = img_node(nt, ph_path("herringbone_parquet", "nor_gl"), mp.outputs["Vector"], "Non-Color", use_box=False)

    # Rich warm dark oak stain (linear-calibrated so boards read deep & polished under firelight)
    mul_f = nt.nodes.new("ShaderNodeMix")
    mul_f.data_type = "RGBA"
    mul_f.blend_type = "MULTIPLY"
    mul_f.inputs[0].default_value = 1.0
    nt.links.new(diff.outputs["Color"], mul_f.inputs[6])
    mul_f.inputs[7].default_value = (0.48, 0.30, 0.18, 1.0)

    # Hand-added wear: subtle scuffing along walking corridor + uneven grain polish
    noise_wear = nt.nodes.new("ShaderNodeTexNoise")
    noise_wear.inputs["Scale"].default_value = 0.65
    noise_wear.inputs["Detail"].default_value = 3.0
    noise_wear.inputs["Roughness"].default_value = 0.65
    nt.links.new(geom.outputs["Position"], noise_wear.inputs["Vector"])

    noise_scuff = nt.nodes.new("ShaderNodeTexNoise")
    noise_scuff.inputs["Scale"].default_value = 3.8
    noise_scuff.inputs["Detail"].default_value = 10.0
    noise_scuff.inputs["Roughness"].default_value = 0.72
    nt.links.new(geom.outputs["Position"], noise_scuff.inputs["Vector"])

    # Mix slight warm worn wood tone where scuffed
    mix_col = nt.nodes.new("ShaderNodeMix")
    mix_col.data_type = "RGBA"
    mix_col.blend_type = "MIX"
    nt.links.new(noise_wear.outputs["Fac"], mix_col.inputs[0])
    nt.links.new(mul_f.outputs[2], mix_col.inputs[6])
    scuff_mul = nt.nodes.new("ShaderNodeMix")
    scuff_mul.data_type = "RGBA"
    scuff_mul.blend_type = "MULTIPLY"
    scuff_mul.inputs[0].default_value = 1.0
    nt.links.new(diff.outputs["Color"], scuff_mul.inputs[6])
    scuff_mul.inputs[7].default_value = (0.64, 0.46, 0.30, 1.0)
    nt.links.new(scuff_mul.outputs[2], mix_col.inputs[7])
    nt.links.new(mix_col.outputs[2], bsdf.inputs["Base Color"])

    # Uneven waxed polish roughness (0.14 on glossy boards to 0.48 on scuffed patches!)
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = 0.15
    mr.inputs["From Max"].default_value = 0.85
    mr.inputs["To Min"].default_value = 0.14
    mr.inputs["To Max"].default_value = 0.44
    nt.links.new(rough.outputs["Color"], mr.inputs["Value"])

    # Add scuff roughness lift
    mr_s = nt.nodes.new("ShaderNodeMapRange")
    mr_s.inputs["From Min"].default_value = 0.45
    mr_s.inputs["From Max"].default_value = 0.82
    mr_s.inputs["To Min"].default_value = 0.0
    mr_s.inputs["To Max"].default_value = 0.18
    nt.links.new(noise_scuff.outputs["Fac"], mr_s.inputs["Value"])

    add_r = nt.nodes.new("ShaderNodeMath")
    add_r.operation = "ADD"
    add_r.use_clamp = True
    nt.links.new(mr.outputs["Result"], add_r.inputs[0])
    nt.links.new(mr_s.outputs["Result"], add_r.inputs[1])
    nt.links.new(add_r.outputs["Value"], bsdf.inputs["Roughness"])

    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.42
        bsdf.inputs["Coat Roughness"].default_value = 0.18

    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.58
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def build_hearth_stone_material(dark_variant=False):
    """Scanned dressed sandstone blocks with hand-layered hearth soot rising over the firebox arch."""
    m = bpy.data.materials.new("Cycles_HearthStoneDark" if dark_variant else "Cycles_HearthStone")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (0.55, 0.55, 0.55)
    nt.links.new(geom.outputs["Position"], mp.inputs["Vector"])

    diff = img_node(nt, ph_path("large_sandstone_blocks_01", "diffuse"), mp.outputs["Vector"], "sRGB", 0.25, True)
    rough = img_node(nt, ph_path("large_sandstone_blocks_01", "rough"), mp.outputs["Vector"], "Non-Color", 0.25, True)
    nor = img_node(nt, ph_path("large_sandstone_blocks_01", "nor_gl"), mp.outputs["Vector"], "Non-Color", 0.25, True)

    hsv = nt.nodes.new("ShaderNodeHueSaturation")
    hsv.inputs["Saturation"].default_value = 0.68
    hsv.inputs["Value"].default_value = 0.26 if dark_variant else 0.38
    nt.links.new(diff.outputs["Color"], hsv.inputs["Color"])

    # Hand-added wear: soft soot plume rising from firebox arch (x=11.0, y_bl=2.38, z_bl=1.40)
    sub = nt.nodes.new("ShaderNodeVectorMath")
    sub.operation = "SUBTRACT"
    sub.inputs[1].default_value = (11.0, 2.38, 1.38)
    nt.links.new(geom.outputs["Position"], sub.inputs[0])

    sc = nt.nodes.new("ShaderNodeVectorMath")
    sc.operation = "MULTIPLY"
    sc.inputs[1].default_value = (1.10, 0.90, 1.25)
    nt.links.new(sub.outputs["Vector"], sc.inputs[0])

    vlen = nt.nodes.new("ShaderNodeVectorMath")
    vlen.operation = "LENGTH"
    nt.links.new(sc.outputs["Vector"], vlen.inputs[0])

    snoise = nt.nodes.new("ShaderNodeTexNoise")
    snoise.inputs["Scale"].default_value = 2.8
    snoise.inputs["Detail"].default_value = 3.0
    nt.links.new(geom.outputs["Position"], snoise.inputs["Vector"])

    smul = nt.nodes.new("ShaderNodeMath")
    smul.operation = "MULTIPLY_ADD"
    smul.inputs[1].default_value = 0.52
    nt.links.new(snoise.outputs["Fac"], smul.inputs[0])
    nt.links.new(vlen.outputs["Value"], smul.inputs[2])

    soot_mr = nt.nodes.new("ShaderNodeMapRange")
    soot_mr.inputs["From Min"].default_value = 0.45
    soot_mr.inputs["From Max"].default_value = 1.65
    soot_mr.inputs["To Min"].default_value = 0.80
    soot_mr.inputs["To Max"].default_value = 0.0
    soot_mr.clamp = True
    nt.links.new(smul.outputs["Value"], soot_mr.inputs["Value"])

    mix_soot = nt.nodes.new("ShaderNodeMix")
    mix_soot.data_type = "RGBA"
    nt.links.new(soot_mr.outputs["Result"], mix_soot.inputs[0])
    nt.links.new(hsv.outputs["Color"], mix_soot.inputs[6])
    mix_soot.inputs[7].default_value = (0.018, 0.014, 0.012, 1.0)
    nt.links.new(mix_soot.outputs[2], bsdf.inputs["Base Color"])

    mr_r = nt.nodes.new("ShaderNodeMapRange")
    mr_r.inputs["To Min"].default_value = 0.68
    mr_r.inputs["To Max"].default_value = 0.94
    nt.links.new(rough.outputs["Color"], mr_r.inputs["Value"])
    nt.links.new(mr_r.outputs["Result"], bsdf.inputs["Roughness"])

    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.68
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    add_bevel_normal(nt, bsdf, nmap.outputs["Normal"], bevel_radius=0.012)
    return m


def build_leather_material(variant="oxblood"):
    """Scanned brown/oxblood leather with hand-layered seat patina and fine crackle wear."""
    m = bpy.data.materials.new(f"Cycles_Leather_{variant}")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (2.4, 2.4, 2.4)
    nt.links.new(geom.outputs["Position"], mp.inputs["Vector"])

    diff = img_node(nt, ph_path("brown_leather", "diffuse"), mp.outputs["Vector"], "sRGB", 0.25, True)
    rough = img_node(nt, ph_path("leather_red_02", "rough"), mp.outputs["Vector"], "Non-Color", 0.25, True)
    nor = img_node(nt, ph_path("leather_red_02", "nor_gl"), mp.outputs["Vector"], "Non-Color", 0.25, True)

    tint = (0.48, 0.14, 0.095) if variant == "oxblood" else ((0.38, 0.18, 0.095) if variant == "chestnut" else (0.22, 0.095, 0.072))
    mul_t = nt.nodes.new("ShaderNodeMix")
    mul_t.data_type = "RGBA"
    mul_t.blend_type = "MULTIPLY"
    mul_t.inputs[0].default_value = 1.0
    nt.links.new(diff.outputs["Color"], mul_t.inputs[6])
    mul_t.inputs[7].default_value = (*tint, 1.0)

    sep_n = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geom.outputs["Normal"], sep_n.inputs["Vector"])
    wear_n = nt.nodes.new("ShaderNodeTexNoise")
    wear_n.inputs["Scale"].default_value = 4.5
    wear_n.inputs["Detail"].default_value = 3.0
    nt.links.new(geom.outputs["Position"], wear_n.inputs["Vector"])

    up_mr = nt.nodes.new("ShaderNodeMapRange")
    up_mr.inputs["From Min"].default_value = 0.25
    up_mr.inputs["From Max"].default_value = 0.85
    up_mr.clamp = True
    nt.links.new(sep_n.outputs["Z"], up_mr.inputs["Value"])

    wear_fac = nt.nodes.new("ShaderNodeMath")
    wear_fac.operation = "MULTIPLY"
    nt.links.new(up_mr.outputs["Result"], wear_fac.inputs[0])
    nt.links.new(wear_n.outputs["Fac"], wear_fac.inputs[1])

    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = 34.0
    nt.links.new(geom.outputs["Position"], vor.inputs["Vector"])
    crack_mr = nt.nodes.new("ShaderNodeMapRange")
    crack_mr.inputs["From Min"].default_value = 0.0
    crack_mr.inputs["From Max"].default_value = 0.08
    crack_mr.inputs["To Min"].default_value = 1.0
    crack_mr.inputs["To Max"].default_value = 0.0
    crack_mr.clamp = True
    nt.links.new(vor.outputs["Distance"], crack_mr.inputs["Value"])

    mix_patina = nt.nodes.new("ShaderNodeMix")
    mix_patina.data_type = "RGBA"
    nt.links.new(wear_fac.outputs["Value"], mix_patina.inputs[0])
    nt.links.new(mul_t.outputs[2], mix_patina.inputs[6])
    mix_patina.inputs[7].default_value = (tint[0] * 1.40, tint[1] * 1.32, tint[2] * 1.20, 1.0)

    mix_cr = nt.nodes.new("ShaderNodeMix")
    mix_cr.data_type = "RGBA"
    cr_scale = nt.nodes.new("ShaderNodeMath")
    cr_scale.operation = "MULTIPLY"
    nt.links.new(crack_mr.outputs["Result"], cr_scale.inputs[0])
    nt.links.new(wear_fac.outputs["Value"], cr_scale.inputs[1])
    nt.links.new(cr_scale.outputs["Value"], mix_cr.inputs[0])
    nt.links.new(mix_patina.outputs[2], mix_cr.inputs[6])
    mix_cr.inputs[7].default_value = (0.025, 0.012, 0.008, 1.0)
    nt.links.new(mix_cr.outputs[2], bsdf.inputs["Base Color"])

    mr_r = nt.nodes.new("ShaderNodeMapRange")
    mr_r.inputs["To Min"].default_value = 0.28
    mr_r.inputs["To Max"].default_value = 0.52
    nt.links.new(rough.outputs["Color"], mr_r.inputs["Value"])
    nt.links.new(mr_r.outputs["Result"], bsdf.inputs["Roughness"])
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.20
        bsdf.inputs["Coat Roughness"].default_value = 0.30

    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.65
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.18
    bump.inputs["Distance"].default_value = 0.003
    nt.links.new(crack_mr.outputs["Result"], bump.inputs["Height"])
    nt.links.new(nmap.outputs["Normal"], bump.inputs["Normal"])
    add_bevel_normal(nt, bsdf, bump.outputs["Normal"], bevel_radius=0.010)
    return m


def build_wood_material(name, asset_id, tint=(0.24, 0.12, 0.06), rough_range=(0.28, 0.48), coat=0.28, scale=0.85):
    """Scanned walnut/mahogany wood with rich deep linear stain, satin polish, and edge bevels."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (scale, scale, scale)
    nt.links.new(geom.outputs["Position"], mp.inputs["Vector"])

    diff = img_node(nt, ph_path(asset_id, "diffuse"), mp.outputs["Vector"], "sRGB", 0.2, True)
    rough = img_node(nt, ph_path(asset_id, "rough"), mp.outputs["Vector"], "Non-Color", 0.2, True)
    nor = img_node(nt, ph_path(asset_id, "nor_gl"), mp.outputs["Vector"], "Non-Color", 0.2, True)

    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    nt.links.new(diff.outputs["Color"], mul.inputs[6])
    mul.inputs[7].default_value = (*tint, 1.0)
    nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])

    mr_r = nt.nodes.new("ShaderNodeMapRange")
    mr_r.inputs["To Min"].default_value = rough_range[0]
    mr_r.inputs["To Max"].default_value = rough_range[1]
    nt.links.new(rough.outputs["Color"], mr_r.inputs["Value"])
    nt.links.new(mr_r.outputs["Result"], bsdf.inputs["Roughness"])
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.24

    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.45
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    add_bevel_normal(nt, bsdf, nmap.outputs["Normal"], bevel_radius=0.010)
    return m


def build_rug_material(name, is_border=False):
    """Deep, quiet, finely woven 1931 club wool rug (linear-calibrated) with woven border motif and worn walking path."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (18.0, 12.0, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    diff = img_node(nt, acg_path("Carpet016", "Color"), mp.outputs["Vector"], "sRGB", use_box=False)
    rough = img_node(nt, acg_path("Carpet016", "Roughness"), mp.outputs["Vector"], "Non-Color", use_box=False)
    nor = img_node(nt, acg_path("Carpet016", "NormalGL"), mp.outputs["Vector"], "Non-Color", use_box=False)

    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["UV"], sep.inputs["Vector"])

    # Fine rich woven wool damask noise (no wide diagonal stripes!)
    wave1 = nt.nodes.new("ShaderNodeTexNoise")
    wave1.inputs["Scale"].default_value = 28.0
    wave1.inputs["Detail"].default_value = 4.0
    wave1.inputs["Roughness"].default_value = 0.65
    nt.links.new(tc.outputs["UV"], wave1.inputs["Vector"])

    # Deep linear colors so firelight brings out rich oxblood-burgundy wool & midnight navy border!
    base_col_a = (0.018, 0.028, 0.056, 1.0) if is_border else (0.088, 0.022, 0.018, 1.0)
    base_col_b = (0.030, 0.038, 0.064, 1.0) if is_border else (0.056, 0.015, 0.012, 1.0)
    pat_mix = nt.nodes.new("ShaderNodeMix")
    pat_mix.data_type = "RGBA"
    nt.links.new(wave1.outputs["Fac"], pat_mix.inputs[0])
    pat_mix.inputs[6].default_value = base_col_a
    pat_mix.inputs[7].default_value = base_col_b

    # Multiply with scanned Carpet016 fine wool fiber texture
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    nt.links.new(diff.outputs["Color"], mul.inputs[6])
    nt.links.new(pat_mix.outputs[2], mul.inputs[7])

    # Hand-added wear: subtle faded worn walking path across the center of the hearth rug
    sub_c = nt.nodes.new("ShaderNodeMath")
    sub_c.operation = "SUBTRACT"
    sub_c.inputs[1].default_value = 0.5
    nt.links.new(sep.outputs["Y"], sub_c.inputs[0])
    ab = nt.nodes.new("ShaderNodeMath")
    ab.operation = "ABSOLUTE"
    nt.links.new(sub_c.outputs["Value"], ab.inputs[0])

    wn = nt.nodes.new("ShaderNodeTexNoise")
    wn.inputs["Scale"].default_value = 4.2
    wn.inputs["Detail"].default_value = 3.0
    nt.links.new(tc.outputs["UV"], wn.inputs["Vector"])

    wear_mr = nt.nodes.new("ShaderNodeMapRange")
    wear_mr.inputs["From Min"].default_value = 0.04
    wear_mr.inputs["From Max"].default_value = 0.34
    wear_mr.inputs["To Min"].default_value = 0.34 if not is_border else 0.08
    wear_mr.inputs["To Max"].default_value = 0.0
    wear_mr.clamp = True
    nt.links.new(ab.outputs["Value"], wear_mr.inputs["Value"])

    wf = nt.nodes.new("ShaderNodeMath")
    wf.operation = "MULTIPLY"
    nt.links.new(wear_mr.outputs["Result"], wf.inputs[0])
    nt.links.new(wn.outputs["Fac"], wf.inputs[1])

    mix_w = nt.nodes.new("ShaderNodeMix")
    mix_w.data_type = "RGBA"
    nt.links.new(wf.outputs["Value"], mix_w.inputs[0])
    nt.links.new(mul.outputs[2], mix_w.inputs[6])
    mix_w.inputs[7].default_value = (0.095, 0.068, 0.048, 1.0)
    nt.links.new(mix_w.outputs[2], bsdf.inputs["Base Color"])

    mr_r = nt.nodes.new("ShaderNodeMapRange")
    mr_r.inputs["To Min"].default_value = 0.95
    mr_r.inputs["To Max"].default_value = 0.99
    nt.links.new(rough.outputs["Color"], mr_r.inputs["Value"])
    nt.links.new(mr_r.outputs["Result"], bsdf.inputs["Roughness"])
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = 0.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.03

    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 1.15
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    add_bevel_normal(nt, bsdf, nmap.outputs["Normal"], bevel_radius=0.005)
    return m


def build_brass_material(name="Cycles_Brass", dark=False):
    """Scanned brushed Metal048A tinted to warm aged 1931 brass with AO crevice tarnish."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (2.5, 2.5, 2.5)
    nt.links.new(geom.outputs["Position"], mp.inputs["Vector"])

    rough = img_node(nt, acg_path("Metal048A", "Roughness"), mp.outputs["Vector"], "Non-Color", 0.2, True)
    nor = img_node(nt, acg_path("Metal048A", "NormalGL"), mp.outputs["Vector"], "Non-Color", 0.2, True)

    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 1
    ao.inputs["Distance"].default_value = 0.12
    mix_col = nt.nodes.new("ShaderNodeMix")
    mix_col.data_type = "RGBA"
    nt.links.new(ao.outputs["AO"], mix_col.inputs[0])
    mix_col.inputs[6].default_value = (0.12, 0.075, 0.03, 1.0)
    mix_col.inputs[7].default_value = (0.52, 0.36, 0.15, 1.0) if dark else (0.76, 0.56, 0.24, 1.0)
    nt.links.new(mix_col.outputs[2], bsdf.inputs["Base Color"])

    bsdf.inputs["Metallic"].default_value = 0.88 if dark else 0.94
    mr_r = nt.nodes.new("ShaderNodeMapRange")
    mr_r.inputs["To Min"].default_value = 0.24 if not dark else 0.36
    mr_r.inputs["To Max"].default_value = 0.46 if not dark else 0.62
    nt.links.new(rough.outputs["Color"], mr_r.inputs["Value"])
    nt.links.new(mr_r.outputs["Result"], bsdf.inputs["Roughness"])

    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.35
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    add_bevel_normal(nt, bsdf, nmap.outputs["Normal"], bevel_radius=0.006)
    return m


def build_iron_material():
    m = bpy.data.materials.new("Cycles_WroughtIron")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (2.0, 2.0, 2.0)
    nt.links.new(geom.outputs["Position"], mp.inputs["Vector"])
    rough = img_node(nt, ph_path("metal_plate_02", "rough"), mp.outputs["Vector"], "Non-Color", 0.2, True)
    nor = img_node(nt, ph_path("metal_plate_02", "nor_gl"), mp.outputs["Vector"], "Non-Color", 0.2, True)

    bsdf.inputs["Base Color"].default_value = (0.055, 0.052, 0.050, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.85
    mr_r = nt.nodes.new("ShaderNodeMapRange")
    mr_r.inputs["To Min"].default_value = 0.42
    mr_r.inputs["To Max"].default_value = 0.68
    nt.links.new(rough.outputs["Color"], mr_r.inputs["Value"])
    nt.links.new(mr_r.outputs["Result"], bsdf.inputs["Roughness"])

    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.45
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    add_bevel_normal(nt, bsdf, nmap.outputs["Normal"], bevel_radius=0.005)
    return m


def build_fabric_material(name, tint, asset="caban", scale=3.5, sheen=0.45, rough_range=(0.82, 0.96)):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (scale, scale, scale)
    nt.links.new(geom.outputs["Position"], mp.inputs["Vector"])

    if asset == "caban":
        diff_p = ph_path("caban", "diffuse")
        rough_p = ph_path("caban", "rough")
        nor_p = ph_path("caban", "nor_gl")
    else:
        diff_p = acg_path(asset, "Color")
        rough_p = acg_path(asset, "Roughness")
        nor_p = acg_path(asset, "NormalGL")

    diff = img_node(nt, diff_p, mp.outputs["Vector"], "sRGB", 0.25, True)
    rough = img_node(nt, rough_p, mp.outputs["Vector"], "Non-Color", 0.25, True)
    nor = img_node(nt, nor_p, mp.outputs["Vector"], "Non-Color", 0.25, True)

    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    nt.links.new(diff.outputs["Color"], mul.inputs[6])
    mul.inputs[7].default_value = (*tint, 1.0)
    nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])

    mr_r = nt.nodes.new("ShaderNodeMapRange")
    mr_r.inputs["To Min"].default_value = rough_range[0]
    mr_r.inputs["To Max"].default_value = rough_range[1]
    nt.links.new(rough.outputs["Color"], mr_r.inputs["Value"])
    nt.links.new(mr_r.outputs["Result"], bsdf.inputs["Roughness"])
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = 0.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.08

    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.58
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    add_bevel_normal(nt, bsdf, nmap.outputs["Normal"], bevel_radius=0.008)
    return m


def build_wall_damask_material():
    """Rich dark sepia-umber embossed wall panels with subtle Fabric085 micro-grain."""
    m = bpy.data.materials.new("Cycles_WallDamask")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.6, 1.6, 1.6)
    nt.links.new(geom.outputs["Position"], mp.inputs["Vector"])

    diff = img_node(nt, acg_path("Fabric085", "Color"), mp.outputs["Vector"], "sRGB", 0.2, True)
    nor = img_node(nt, acg_path("Fabric085", "NormalGL"), mp.outputs["Vector"], "Non-Color", 0.2, True)

    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    nt.links.new(diff.outputs["Color"], mul.inputs[6])
    mul.inputs[7].default_value = (0.20, 0.135, 0.082, 1.0)
    nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.86

    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.34
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    add_bevel_normal(nt, bsdf, nmap.outputs["Normal"], bevel_radius=0.010)
    return m


def upgrade_existing_picture_material(mat, is_window=False):
    """Preserves exported portrait/window/map image texture while enhancing shading for Cycles."""
    if mat is None or not mat.use_nodes:
        return
    nt = mat.node_tree
    bsdf = None
    tex_node = None
    for n in nt.nodes:
        if n.type == "BSDF_PRINCIPLED":
            bsdf = n
        elif n.type == "TEX_IMAGE" and n.image is not None:
            tex_node = n
    if is_window and tex_node is not None:
        out = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"), None)
        if out is None:
            return
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Strength"].default_value = 1.65
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        nt.links.new(tex_node.outputs["Color"], mix.inputs[6])
        mix.inputs[7].default_value = (0.84, 0.92, 1.0, 1.0)
        nt.links.new(mix.outputs[2], em.inputs["Color"])
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    elif bsdf is not None:
        bsdf.inputs["Roughness"].default_value = 0.32
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = 0.35
            bsdf.inputs["Coat Roughness"].default_value = 0.22
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = 0.0
        add_bevel_normal(nt, bsdf, None, bevel_radius=0.005)


def enhance_materials():
    """Replaces room materials with scanned 2K PBR + hand-added wear shaders."""
    # Remove any stray Godot ContactShadow quads if present
    for obj in list(bpy.data.objects):
        if "contactshadow" in obj.name.lower():
            bpy.data.objects.remove(obj, do_unlink=True)

    m_floor = build_floor_material()
    m_stone = build_hearth_stone_material(dark_variant=False)
    m_stone_dark = build_hearth_stone_material(dark_variant=True)
    m_lea_ox = build_leather_material("oxblood")
    m_lea_ch = build_leather_material("chestnut")
    m_lea_dk = build_leather_material("dark")
    m_mahog = build_wood_material("Cycles_Mahogany", "dark_wood", tint=(0.40, 0.16, 0.085), rough_range=(0.26, 0.46), coat=0.28, scale=0.80)
    m_walnut = build_wood_material("Cycles_Walnut", "american_walnut_veneer", tint=(0.42, 0.23, 0.115), rough_range=(0.24, 0.44), coat=0.30, scale=0.95)
    m_planks = build_wood_material("Cycles_DarkPlanks", "dark_wooden_planks", tint=(0.32, 0.17, 0.09), rough_range=(0.45, 0.72), coat=0.08, scale=0.75)
    m_rug_main = build_rug_material("Cycles_RugMain", is_border=False)
    m_rug_border = build_rug_material("Cycles_RugBorder", is_border=True)
    m_rug_fringe = build_fabric_material("Cycles_RugFringe", (0.20, 0.16, 0.11), asset="Carpet016", scale=12.0, sheen=0.2, rough_range=(0.90, 0.98))
    m_brass = build_brass_material("Cycles_Brass", dark=False)
    m_gilt = build_brass_material("Cycles_Gilt", dark=True)
    m_iron = build_iron_material()
    m_velvet = build_fabric_material("Cycles_VelvetGreen", (0.036, 0.125, 0.068), asset="Fabric085", scale=2.6, sheen=0.75, rough_range=(0.76, 0.92))
    m_coat = build_fabric_material("Cycles_CoatWool", (0.085, 0.098, 0.128), asset="caban", scale=4.2, sheen=0.42, rough_range=(0.82, 0.95))
    m_wall = build_wall_damask_material()

    m_coal = bpy.data.materials.new("Cycles_CoalGlow")
    m_coal.use_nodes = True
    bsdf_c = m_coal.node_tree.nodes.get("Principled BSDF")
    bsdf_c.inputs["Base Color"].default_value = (0.04, 0.012, 0.006, 1.0)
    bsdf_c.inputs["Roughness"].default_value = 0.94
    if "Emission Color" in bsdf_c.inputs:
        bsdf_c.inputs["Emission Color"].default_value = (1.0, 0.28, 0.03, 1.0)
        bsdf_c.inputs["Emission Strength"].default_value = 8.0

    m_soot = bpy.data.materials.new("Cycles_FireboxSoot")
    m_soot.use_nodes = True
    bsdf_s = m_soot.node_tree.nodes.get("Principled BSDF")
    bsdf_s.inputs["Base Color"].default_value = (0.008, 0.006, 0.005, 1.0)
    bsdf_s.inputs["Roughness"].default_value = 0.98

    m_sconce_glass = bpy.data.materials.new("Cycles_SconceGlass")
    m_sconce_glass.use_nodes = True
    bsdf_g = m_sconce_glass.node_tree.nodes.get("Principled BSDF")
    bsdf_g.inputs["Base Color"].default_value = (1.0, 0.90, 0.68, 1.0)
    bsdf_g.inputs["Roughness"].default_value = 0.25
    if "Emission Color" in bsdf_g.inputs:
        bsdf_g.inputs["Emission Color"].default_value = (1.0, 0.72, 0.34, 1.0)
        bsdf_g.inputs["Emission Strength"].default_value = 4.5

    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        oname = obj.name.lower()
        if any(k in oname for k in ["coat", "cushion", "folded", "ashtray", "pipe", "cup", "saucer", "rug", "chair", "chesterfield", "wingback", "ottoman"]):
            for p in obj.data.polygons:
                p.use_smooth = True

        if "windowglass" in oname:
            for s in obj.material_slots:
                upgrade_existing_picture_material(s.material, is_window=True)
            obj.visible_shadow = False
            continue
        if "portrait" in oname and "frame" not in oname:
            for s in obj.material_slots:
                upgrade_existing_picture_material(s.material, is_window=False)
            continue
        if "mapantarctica" in oname or "antarctica" in oname:
            for s in obj.material_slots:
                upgrade_existing_picture_material(s.material, is_window=False)
            continue

        if oname.startswith("floor_") or ("floor" in oname and "firebox" not in oname):
            obj.data.materials.clear()
            obj.data.materials.append(m_floor)
            continue

        if any(k in oname for k in ["backwall", "endwall", "frontwall"]):
            for i, s in enumerate(obj.material_slots):
                obj.material_slots[i].material = m_wall
            continue

        for i, s in enumerate(obj.material_slots):
            if s.material is None:
                continue
            mname = s.material.name.lower()
            if "coal" in oname or "ember" in mname:
                obj.material_slots[i].material = m_coal
            elif "loungerugwoolborder" in mname or "loungerugfgborder" in mname:
                obj.material_slots[i].material = m_rug_border
            elif "loungerugwoolmain" in mname or "loungerugfgmain" in mname:
                obj.material_slots[i].material = m_rug_main
            elif "loungerugfringe" in mname or "loungerugfgfringe" in mname:
                obj.material_slots[i].material = m_rug_fringe
            elif "firebox" in oname or mname == "soot":
                obj.material_slots[i].material = m_soot
            elif "stonedark" in mname or "hearthstone" in oname or "keystone" in oname:
                obj.material_slots[i].material = m_stone_dark
            elif "stone" in mname or "ashlar" in oname or "voussoir" in oname or "jamb" in oname or "corbel" in oname:
                obj.material_slots[i].material = m_stone
            elif "loungecoatwool" in mname:
                obj.material_slots[i].material = m_coat
            elif "velvet" in mname or "curtain" in oname:
                obj.material_slots[i].material = m_velvet
            elif "dentedleather" in mname or "leatheroxblood" in mname or "leatherbrown" in mname or mname in ("material_74", "material_78"):
                if "leatherbrown" in mname or "club" in oname or "chess" in oname or "material_74" in mname:
                    obj.material_slots[i].material = m_lea_ch if "23" in oname else m_lea_ox
                elif mname == "material_78":
                    obj.material_slots[i].material = m_lea_dk
                else:
                    obj.material_slots[i].material = m_lea_ox
            elif "leather" in mname:
                obj.material_slots[i].material = m_lea_dk
            elif "rpglitsconceglass" in mname or "lampglass" in mname or "globe" in oname:
                obj.material_slots[i].material = m_sconce_glass
            elif "ashtraybrass" in mname or "brass" in mname or "fender" in oname or "andiron" in oname or "candlestick" in oname:
                obj.material_slots[i].material = m_brass
            elif "gilt" in mname or "frame" in oname:
                obj.material_slots[i].material = m_gilt
            elif "iron" in mname or "grate" in oname:
                obj.material_slots[i].material = m_iron
            elif "walnut" in mname or "oak" in mname or "table" in oname or "mantelshelf" in oname:
                obj.material_slots[i].material = m_walnut
            elif "mahogany" in mname or "shellac" in mname or "wood" in mname or "wainscot" in oname or "sideboard" in oname or "door" in oname:
                obj.material_slots[i].material = m_mahog
            elif "bark" in mname or "log" in oname:
                obj.material_slots[i].material = m_planks
            else:
                if s.material.use_nodes:
                    nt = s.material.node_tree
                    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
                    if bsdf is not None and not bsdf.inputs["Normal"].is_linked:
                        add_bevel_normal(nt, bsdf, None, bevel_radius=0.005)


def add_area_light(name, pos_godot, look_godot, color, energy, size_x, size_y, spread_deg=120.0):
    ld = bpy.data.lights.new(name=name, type="AREA")
    ld.color = color
    ld.energy = energy
    ld.shape = "RECTANGLE"
    ld.size = size_x
    ld.size_y = size_y
    if hasattr(ld, "spread"):
        ld.spread = math.radians(spread_deg)
    obj = bpy.data.objects.new(name=name, object_data=ld)
    bpy.context.collection.objects.link(obj)
    p = godot_to_blender(pos_godot)
    t = godot_to_blender(look_godot)
    obj.location = p
    obj.rotation_euler = (t - p).to_track_quat("-Z", "Y").to_euler()
    return obj


def add_point_light(name, pos_godot, color, energy, radius=0.18):
    ld = bpy.data.lights.new(name=name, type="POINT")
    ld.color = color
    ld.energy = energy
    ld.shadow_soft_size = radius
    obj = bpy.data.objects.new(name=name, object_data=ld)
    bpy.context.collection.objects.link(obj)
    obj.location = godot_to_blender(pos_godot)
    return obj


def setup_lighting():
    world = bpy.data.worlds.new("LoungeWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.012, 0.016, 0.024, 1.0)
        bg.inputs["Strength"].default_value = 0.24

    # 1. Strong warm firelight inside hearth firebox (rich golden pools & shadows AWAY from fire)
    add_area_light(
        "FireKeyArea",
        pos_godot=(11.0, 0.78, -2.30),
        look_godot=(11.0, 0.18, 2.60),
        color=(1.0, 0.39, 0.10),
        energy=720.0,
        size_x=1.05,
        size_y=0.62,
        spread_deg=138.0,
    )
    add_point_light(
        "FireCoalCore",
        pos_godot=(11.0, 0.42, -2.42),
        color=(1.0, 0.28, 0.05),
        energy=190.0,
        radius=0.22,
    )
    # Soft warm bounce lifting the stone mantel carvings & former Dean oil portrait
    add_area_light(
        "FireMantelBounce",
        pos_godot=(11.6, 1.25, -1.25),
        look_godot=(13.2, 1.92, -2.90),
        color=(1.0, 0.62, 0.30),
        energy=92.0,
        size_x=1.4,
        size_y=0.85,
        spread_deg=120.0,
    )

    # 2. Pale cool October morning light through BOTH leaded windows
    add_area_light(
        "WindowLeftCool",
        pos_godot=(7.6, 2.85, -2.62),
        look_godot=(9.3, 0.15, 1.75),
        color=(0.52, 0.71, 1.0),
        energy=380.0,
        size_x=1.95,
        size_y=2.15,
        spread_deg=76.0,
    )
    add_area_light(
        "WindowRightCool",
        pos_godot=(15.4, 2.85, -2.62),
        look_godot=(14.1, 0.15, 1.55),
        color=(0.52, 0.71, 1.0),
        energy=270.0,
        size_x=1.35,
        size_y=2.15,
        spread_deg=74.0,
    )

    # 3. Moody practical sconce & chandelier warmth so dark corners hold visible architectural shape
    add_point_light("SconceSideL", (17.55, 3.00, -2.55), (1.0, 0.64, 0.28), 58.0, 0.18)
    add_point_light("SconceSideR", (20.25, 3.00, -2.55), (1.0, 0.64, 0.28), 52.0, 0.18)
    add_point_light("ChandelierSoft", (13.40, 3.65, -0.90), (1.0, 0.72, 0.42), 55.0, 0.45)

    # 4. Very gentle broad front fill so dark foreground silhouettes read cleanly without flattening shadows
    add_area_light(
        "FrontSoftFill",
        pos_godot=(8.5, 3.10, 5.40),
        look_godot=(11.5, 0.75, -1.00),
        color=(0.82, 0.79, 0.76),
        energy=38.0,
        size_x=4.5,
        size_y=2.5,
        spread_deg=140.0,
    )


def configure_cycles(preview=False):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
        scene.cycles.denoising_input_passes = "RGB_ALBEDO_NORMAL"
    except Exception:
        pass
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.035 if preview else 0.045
    scene.cycles.samples = 40 if preview else 16
    scene.cycles.max_bounces = 3
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 1
    scene.cycles.transmission_bounces = 2
    scene.cycles.transparent_max_bounces = 4
    scene.cycles.sample_clamp_direct = 10.0
    scene.cycles.sample_clamp_indirect = 4.0

    # 2160p high, 2.4:1 wide (wider than 21:9 = 2.333 and 2560x1080 = 2.370)
    if preview:
        scene.render.resolution_x = 1296
        scene.render.resolution_y = 540
    else:
        scene.render.resolution_x = 5184
        scene.render.resolution_y = 2160
    scene.render.resolution_percentage = 100

    # AgX with Medium High Contrast for painterly 1931 magazine-illustration roll-off
    scene.view_settings.view_transform = "AgX"
    for look_cand in ["AgX - Medium High Contrast", "AgX - High Contrast", "None"]:
        try:
            scene.view_settings.look = look_cand
            break
        except Exception:
            continue
    scene.view_settings.exposure = 0.25
    scene.view_settings.gamma = 1.0

    scene.render.image_settings.file_format = "WEBP"
    scene.render.image_settings.quality = 94
    scene.render.image_settings.color_mode = "RGB"


def make_camera(name, cfg):
    cd = bpy.data.cameras.new(name=name)
    cd.type = "PERSP"
    cd.sensor_fit = "VERTICAL"
    cd.sensor_height = 24.0
    cd.lens = cd.sensor_height / (2.0 * math.tan(math.radians(cfg["fov"]) * 0.5))
    cd.clip_start = 0.05
    cd.clip_end = 200.0
    cd.dof.use_dof = False

    cam = bpy.data.objects.new(name=name, object_data=cd)
    bpy.context.collection.objects.link(cam)
    p = godot_to_blender(cfg["pos"])
    t = godot_to_blender(cfg["look_at"])
    cam.location = p
    cam.rotation_euler = (t - p).to_track_quat("-Z", "Y").to_euler()
    return cam


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--glb", default=DEFAULT_GLB)
    ap.add_argument("--preview", action="store_true")
    ap.add_argument("--cam", choices=["all", "explore", "mercer"], default="all")
    ap.add_argument("--out-dir", default=None)
    args = ap.parse_args(argv)

    ensure_pbr_assets()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=args.glb)

    enhance_materials()
    setup_lighting()
    configure_cycles(preview=args.preview)

    out_dir = args.out_dir or (os.path.join("/tmp", "lounge_preview") if args.preview else OUT_DIR)
    os.makedirs(out_dir, exist_ok=True)

    targets = ["explore", "mercer"] if args.cam == "all" else [args.cam]
    for cname in targets:
        cfg = CAMERAS[cname]
        cam = make_camera(f"Cam_{cname}", cfg)
        bpy.context.scene.camera = cam
        ext = ".png" if args.preview else ".webp"
        if args.preview:
            bpy.context.scene.render.image_settings.file_format = "PNG"
        else:
            bpy.context.scene.render.image_settings.file_format = "WEBP"
            bpy.context.scene.render.image_settings.quality = 94
        out_path = os.path.join(out_dir, f"rpg_lounge_backdrop_{cname}{ext}")
        bpy.context.scene.render.filepath = out_path
        print(f"[render_lounge] Rendering {cname} ({bpy.context.scene.render.resolution_x}x{bpy.context.scene.render.resolution_y}) -> {out_path}")
        bpy.ops.render.render(write_still=True)
        print(f"[render_lounge] Done {out_path} ({os.path.getsize(out_path)} bytes)")


if __name__ == "__main__":
    main()
