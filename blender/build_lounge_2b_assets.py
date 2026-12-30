"""
Generates Job 2B high-resolution (1024x1024) PBR textures and sculpted lived-in 1931 props
strictly for the RPG Faculty Lounge (never altering classic action mode or other rooms).

Outputs:
  assets/textures/lounge_2b/*.png  (1024x1024 albedo, normal, roughness maps)
  assets/models/prop_lounge_2b_lived_in.glb  (overcoat, dented cushion, ashtray+cigar,
                                              folded newspaper, askew books, rounded table molding)

Run via:
  blender --background --python blender/build_lounge_2b_assets.py
"""

import math
import os
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_OUT = os.path.join(REPO_ROOT, "assets", "textures", "lounge_2b")
GLB_OUT = os.path.join(REPO_ROOT, "assets", "models", "prop_lounge_2b_lived_in.glb")
os.makedirs(TEX_OUT, exist_ok=True)
os.makedirs(os.path.dirname(GLB_OUT), exist_ok=True)


def G(x, y, z):
    return Vector((float(x), float(-z), float(y)))


def srgb(r, g, b, a=1.0):
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(r), lin(g), lin(b), a)


# ---------------------------------------------------------------------------
# Fast Vectorized Numpy Texture Helpers (1024x1024)
# ---------------------------------------------------------------------------
def _save_png(rel_name, arr, non_color=False):
    h, w, ch = arr.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :ch] = np.clip(arr, 0.0, 1.0)
    img = bpy.data.images.new(rel_name, w, h, alpha=(ch == 4))
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(rgba.ravel())
    path = os.path.join(TEX_OUT, rel_name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return path


def _load_packed(path, non_color=False):
    img = bpy.data.images.load(path)
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    img.pack()
    return img


def _tile_noise(size, cells_y, cells_x, seed):
    rng = np.random.default_rng(seed)
    grid = rng.random((cells_y, cells_x), dtype=np.float32)
    iy = np.arange(size, dtype=np.float32) * (cells_y / float(size))
    ix = np.arange(size, dtype=np.float32) * (cells_x / float(size))
    y0 = np.floor(iy).astype(np.int32) % cells_y
    y1 = (y0 + 1) % cells_y
    x0 = np.floor(ix).astype(np.int32) % cells_x
    x1 = (x0 + 1) % cells_x
    fy = iy - np.floor(iy)
    fx = ix - np.floor(ix)
    fy = fy * fy * (3.0 - 2.0 * fy)
    fx = fx * fx * (3.0 - 2.0 * fx)
    r0 = grid[y0][:, x0] * (1.0 - fx)[None, :] + grid[y0][:, x1] * fx[None, :]
    r1 = grid[y1][:, x0] * (1.0 - fx)[None, :] + grid[y1][:, x1] * fx[None, :]
    return r0 * (1.0 - fy)[:, None] + r1 * fy[:, None]


def _fbm(size, seed, octaves=5, base=4):
    out = np.zeros((size, size), dtype=np.float32)
    amp = 1.0
    tot = 0.0
    for o in range(octaves):
        c = min(size // 2, base * (2 ** o))
        out += _tile_noise(size, c, c, seed + o * 37) * amp
        tot += amp
        amp *= 0.5
    return out / tot


def _normal_from_h(h, strength=2.4):
    dx = np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)
    dy = np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)
    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(h, dtype=np.float32)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    return np.stack([nx * inv_l * 0.5 + 0.5, ny * inv_l * 0.5 + 0.5, nz * inv_l * 0.5 + 0.5], axis=-1)


def _smoothstep(e0, e1, x):
    t = np.clip((x - e0) / max(1e-6, e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _hash_grid(ix, iy, seed):
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 1442695041) & 0x7fffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
    n = (n ^ (n >> 16)) & 0xffff
    return n.astype(np.float32) / 65535.0


def generate_textures(size=1024):
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    u = xx / float(size)
    v = yy / float(size)

    # 1. Polished Walnut Herringbone Floor (1024x1024)
    cols = 8.0
    col_f = u * cols
    col_i = np.floor(col_f).astype(np.int32)
    col_u = col_f - col_i
    even = (col_i & 1) == 0
    slant_v = v * (cols * 0.5) + np.where(even, col_u, 1.0 - col_u) * 0.5
    plank_i = np.floor(slant_v).astype(np.int32)
    plank_v = slant_v - plank_i

    seam_u = _smoothstep(0.0, 0.024, np.minimum(col_u, 1.0 - col_u))
    seam_v = _smoothstep(0.0, 0.036, np.minimum(plank_v, 1.0 - plank_v))
    seam = seam_u * seam_v

    pid1 = _hash_grid(col_i, plank_i, 71)
    pid2 = _hash_grid(col_i + 17, plank_i + 31, 97)
    warp = _fbm(size, 103, octaves=3, base=6) * 2.1
    grain = np.sin((plank_v * 15.0 + pid2 * 8.0 + warp) * math.tau) * 0.5 + 0.5
    fine_grain = _tile_noise(size, 128, 32, 131)
    wear = _fbm(size, 149, octaves=3, base=4)

    tone = 0.48 + pid1 * 0.34 + grain * 0.14 + fine_grain * 0.08 - (1.0 - seam) * 0.38
    albedo = np.stack([
        np.clip(tone * 0.325 * (0.93 + pid2 * 0.14), 0.02, 1.0),
        np.clip(tone * 0.210 * (0.93 + pid2 * 0.12), 0.015, 1.0),
        np.clip(tone * 0.132 * (0.91 + pid2 * 0.10), 0.01, 1.0),
    ], axis=-1)
    h_wood = seam * (0.72 + grain * 0.18 + fine_grain * 0.10)
    # Satin waxed walnut (0.31..0.46) catching soft warm firelight, matte crevices (0.84)
    r_wood = 0.84 * (1.0 - seam) + np.clip(0.32 + (1.0 - wear) * 0.12 + (1.0 - grain) * 0.05, 0.28, 0.50) * seam
    _save_png("walnut_herringbone_albedo", albedo)
    _save_png("walnut_herringbone_normal", _normal_from_h(h_wood, 2.5), True)
    _save_png("walnut_herringbone_rough", np.stack([r_wood, r_wood, r_wood], axis=-1), True)

    # 2. Fine-Weave Antique Worn Persian Rug (1024x1024)
    dx = np.abs(u - 0.5) * 2.0
    dy = np.abs(v - 0.5) * 2.0
    edge_d = np.maximum(dx, dy)
    knot_u = np.sin(u * math.tau * 220.0) * 0.5 + 0.5
    knot_v = np.sin(v * math.tau * 260.0) * 0.5 + 0.5
    knot = knot_u * 0.55 + knot_v * 0.45
    wear_n = _fbm(size, 211, octaves=4, base=4)
    uneven = _fbm(size, 223, octaves=3, base=10)
    ed = edge_d + (uneven - 0.5) * 0.016

    c_field = np.array([0.235, 0.098, 0.072], dtype=np.float32)
    c_navy  = np.array([0.082, 0.098, 0.135], dtype=np.float32)
    c_ochre = np.array([0.375, 0.285, 0.168], dtype=np.float32)
    c_ivory = np.array([0.455, 0.405, 0.325], dtype=np.float32)
    c_sage  = np.array([0.145, 0.180, 0.142], dtype=np.float32)

    rug = np.broadcast_to(c_field, (size, size, 3)).copy()
    floral = np.sin(u * 26.0 * math.tau) * np.sin(v * 26.0 * math.tau) + 0.45 * np.cos((u + v) * 18.0 * math.tau)
    med = np.sqrt((dx / 0.74) ** 2 * 1.12 + (dy / 0.74) ** 2 * 1.12)

    # Fine Herati botanical lattice across the field
    m_och = (ed <= 0.74) & (floral > 0.60)
    m_nav = (ed <= 0.74) & (floral < -0.66)
    m_sag = (ed <= 0.74) & (np.abs(floral) < 0.06)
    rug[m_och] = rug[m_och] * 0.48 + c_ochre * 0.52
    rug[m_nav] = rug[m_nav] * 0.42 + c_navy * 0.58
    rug[m_sag] = rug[m_sag] * 0.55 + c_sage * 0.45

    # Restrained central antique medallion
    m_med_ring = (med >= 0.34) & (med < 0.40)
    m_med_in = med < 0.34
    m_med_core = med < 0.16
    rug[m_med_ring] = c_ochre * 0.68 + c_ivory * 0.32
    rug[m_med_in] = c_navy * 0.78 + c_field * 0.22
    rug[m_med_in & (floral > 0.42)] = c_ochre
    rug[m_med_core] = c_field
    rug[m_med_core & (floral > 0.15)] = c_ochre * 0.72 + c_ivory * 0.28

    # Guard stripe & ornate floral outer border
    m_guard = (ed > 0.74) & (ed <= 0.80)
    bead = np.sin((u + v) * 42.0 * math.tau) > 0.0
    rug[m_guard] = c_navy
    rug[m_guard & bead] = c_ivory * 0.48 + c_ochre * 0.52

    m_bord = (ed > 0.80) & (ed <= 0.94)
    b_motif = np.sin((u + v) * 14.0 * math.tau) * np.cos((u - v) * 14.0 * math.tau)
    rug[m_bord] = c_navy
    rug[m_bord & ((ed > 0.916) | (ed < 0.822))] = c_ochre * 0.70 + c_ivory * 0.30
    rug[m_bord & (b_motif > 0.32)] = c_ochre
    rug[m_bord & (b_motif < -0.45)] = c_field * 0.78 + c_ivory * 0.22
    rug[m_bord & (np.abs(b_motif) < 0.10)] = c_sage

    # Worn outer selvedge
    rug[ed > 0.94] = c_navy * 0.72 + c_ochre * 0.28

    # Subtle worn-in fading from foot traffic & age (never crisp bright pixels)
    center_wear = np.clip(1.0 - np.sqrt(dx * dx + dy * dy) * 0.88, 0.0, 1.0) * 0.30
    edge_wear = _smoothstep(0.86, 0.99, edge_d) * 0.28
    fade = np.clip(center_wear + edge_wear + (wear_n - 0.45) * 0.24, 0.0, 0.48)
    warp_tint = np.array([0.27, 0.22, 0.175], dtype=np.float32)[None, None, :]
    rug = rug * (1.0 - fade[..., None]) + warp_tint * fade[..., None]
    rug *= (0.87 + knot[..., None] * 0.22 + (uneven[..., None] - 0.5) * 0.07)

    h_rug = knot * 0.50 + uneven * 0.35 + (1.0 - fade) * 0.15
    r_rug = np.clip(0.93 + (1.0 - knot) * 0.05, 0.88, 0.99)
    _save_png("antique_rug_albedo", rug)
    _save_png("antique_rug_normal", _normal_from_h(h_rug, 2.0), True)
    _save_png("antique_rug_rough", np.stack([r_rug, r_rug, r_rug], axis=-1), True)

    # 3. Cracked Aged Club Leather (Oxblood & Warm Cognac, 1024x1024)
    for lname, base_c, seed in [
        ("cracked_leather_oxblood", np.array([0.245, 0.095, 0.065], dtype=np.float32), 307),
        ("cracked_leather_cognac",  np.array([0.265, 0.145, 0.082], dtype=np.float32), 359),
    ]:
        pebble = _tile_noise(size, 96, 96, seed)
        c1 = np.abs(_fbm(size, seed + 11, octaves=4, base=8) - 0.5) * 2.0
        c2 = np.abs(_fbm(size, seed + 29, octaves=4, base=12) - 0.5) * 2.0
        crack = _smoothstep(0.0, 0.10, np.minimum(c1, c2))
        wear_l = _fbm(size, seed + 43, octaves=3, base=4)
        rubbed = base_c * np.array([1.42, 1.28, 1.08], dtype=np.float32)
        col_l = base_c[None, None, :] * (1.0 - wear_l[..., None] * 0.45) + rubbed[None, None, :] * (wear_l[..., None] * 0.45)
        col_l = col_l * (0.42 + 0.58 * crack[..., None]) * (0.93 + pebble[..., None] * 0.14)
        h_l = crack * 0.62 + pebble * 0.28 + wear_l * 0.10
        r_l = 0.78 * (1.0 - crack) + np.clip(0.46 - wear_l * 0.14 + (1.0 - pebble) * 0.06, 0.30, 0.64) * crack
        _save_png(lname + "_albedo", col_l)
        _save_png(lname + "_normal", _normal_from_h(h_l, 3.0), True)
        _save_png(lname + "_rough", np.stack([r_l, r_l, r_l], axis=-1), True)

    # 4. Dressed Hearth Limestone (1024x1024)
    rows, cols_s = 6.0, 3.0
    rf = v * rows
    ri = np.floor(rf).astype(np.int32)
    rv = rf - ri
    cf = u * cols_s + np.where((ri & 1) == 1, 0.5, 0.0)
    ci = np.floor(cf).astype(np.int32)
    cu = cf - ci
    mortar = _smoothstep(0.0, 0.024, np.minimum(cu, 1.0 - cu)) * _smoothstep(0.0, 0.042, np.minimum(rv, 1.0 - rv))
    bvar = _hash_grid(ci, ri, 401)
    pit = _fbm(size, 419, octaves=5, base=12)
    broad_s = _fbm(size, 433, octaves=3, base=4)
    chisel = np.sin((u * 48.0 + v * 14.0 + broad_s * 2.2) * math.tau) * 0.5 + 0.5
    st = 0.70 + bvar * 0.24 + (pit - 0.5) * 0.18 + (broad_s - 0.5) * 0.14
    stone_col = np.stack([
        0.19 * (1.0 - mortar) + np.clip(st * 0.49, 0.08, 0.70) * mortar,
        0.17 * (1.0 - mortar) + np.clip(st * 0.42, 0.07, 0.62) * mortar,
        0.14 * (1.0 - mortar) + np.clip(st * 0.33, 0.06, 0.52) * mortar,
    ], axis=-1)
    h_st = mortar * (0.68 + pit * 0.22 + chisel * 0.10)
    r_st = 0.96 * (1.0 - mortar) + np.clip(0.76 + (1.0 - pit) * 0.15, 0.66, 0.94) * mortar
    _save_png("hearth_limestone_albedo", stone_col)
    _save_png("hearth_limestone_normal", _normal_from_h(h_st, 3.2), True)
    _save_png("hearth_limestone_rough", np.stack([r_st, r_st, r_st], axis=-1), True)

    # 5. Hand-Rubbed Mahogany Paneling (1024x1024)
    mwarp = _fbm(size, 503, octaves=4, base=4) * 2.4
    mrings = np.sin((u * 28.0 + mwarp) * math.tau) * 0.5 + 0.5
    mpores = _tile_noise(size, 128, 32, 521)
    mbroad = _fbm(size, 541, octaves=3, base=4)
    hm = mrings * 0.55 + mpores * 0.22 + mbroad * 0.23
    mah = np.stack([0.140 + hm * 0.145, 0.068 + hm * 0.074, 0.044 + hm * 0.045], axis=-1)
    rm = np.clip(0.42 + (1.0 - mrings) * 0.14 + (1.0 - mbroad) * 0.08, 0.34, 0.66)
    _save_png("mahogany_panel_albedo", mah)
    _save_png("mahogany_panel_normal", _normal_from_h(hm, 2.0), True)
    _save_png("mahogany_panel_rough", np.stack([rm, rm, rm], axis=-1), True)

    # 6. Warm Antique Damask Wallcovering (1024x1024)
    sx = np.sin(u * 4.0 * math.tau)
    sy = np.sin(v * 4.0 * math.tau)
    d1 = np.sin((u + v) * 8.0 * math.tau) * np.sin((u - v) * 8.0 * math.tau)
    motif = _smoothstep(0.06, 0.56, sx * sy * 0.65 + d1 * 0.45)
    plaster = _fbm(size, 601, octaves=4, base=8)
    weave_w = np.sin(u * 180.0 * math.tau) * 0.5 + 0.5
    dam = np.stack([
        (0.165 + motif * 0.065) * (0.90 + plaster * 0.20),
        (0.115 + motif * 0.048) * (0.90 + plaster * 0.20),
        (0.072 + motif * 0.028) * (0.90 + plaster * 0.20),
    ], axis=-1)
    h_dam = motif * 0.52 + weave_w * 0.20 + plaster * 0.28
    r_dam = 0.90 - motif * 0.18
    _save_png("damask_wall_albedo", dam)
    _save_png("damask_wall_normal", _normal_from_h(h_dam, 1.5), True)
    _save_png("damask_wall_rough", np.stack([r_dam, r_dam, r_dam], axis=-1), True)

    # 7. Tarnished Antique Brass (1024x1024)
    brush = _tile_noise(size, 256, 16, 701)
    patina = _fbm(size, 719, octaves=4, base=6)
    br = np.stack([
        0.46 + brush * 0.16 + patina * 0.14,
        0.34 + brush * 0.12 + patina * 0.10,
        0.15 + brush * 0.06 + patina * 0.05,
    ], axis=-1)
    r_br = np.clip(0.26 + (1.0 - patina) * 0.28 + (1.0 - brush) * 0.08, 0.20, 0.62)
    _save_png("tarnished_brass_albedo", br)
    _save_png("tarnished_brass_normal", _normal_from_h(brush * 0.5 + patina * 0.5, 1.6), True)
    _save_png("tarnished_brass_rough", np.stack([r_br, r_br, r_br], axis=-1), True)

    # 8. Unreadable 1931 Folded Broadsheet Newspaper (1024x1024 — strictly abstract ink-wash bars, ZERO readable text!)
    paper_n = _fbm(size, 809, octaves=4, base=8)
    paper = np.stack([
        0.78 - paper_n * 0.10,
        0.72 - paper_n * 0.10,
        0.60 - paper_n * 0.09,
    ], axis=-1)
    # Four column bands with blurred horizontal ink-line bars (looks authentically typeset at distance, zero letters)
    in_margin = (u > 0.06) & (u < 0.94) & (v > 0.06) & (v < 0.94)
    col_mask = ((np.floor((u - 0.06) / 0.22) % 1.0) >= 0.0) & (((u - 0.06) % 0.22) < 0.19)
    # Masthead rule & solid dark abstract masthead bar at top
    mast = in_margin & (v > 0.84) & (v < 0.91) & (u > 0.14) & (u < 0.86)
    rule = in_margin & ((np.abs(v - 0.82) < 0.004) | (np.abs(v - 0.805) < 0.002))
    # Abstract body text stripes broken by noise so it looks like ink-printed paragraphs
    line_stripes = (np.sin(v * 115.0 * math.tau) > 0.15) & (paper_n > 0.28)
    photo_box = in_margin & (u > 0.50) & (u < 0.91) & (v > 0.44) & (v < 0.76)
    ink = np.zeros((size, size), dtype=np.float32)
    ink[in_margin & col_mask & (v < 0.78) & line_stripes] = 0.42
    ink[mast] = 0.62 * (0.65 + 0.35 * np.sin(u[mast] * 95.0))
    ink[rule] = 0.68
    ink[photo_box] = 0.32 + 0.34 * _fbm(size, 823, octaves=3, base=6)[photo_box]
    # Center fold crease shadow
    fold_sh = np.exp(-((v - 0.50) / 0.015) ** 2) * 0.22
    paper = paper * (1.0 - ink[..., None] * 0.72) * (1.0 - fold_sh[..., None])
    news_path = _save_png("folded_newspaper_albedo", paper)
    return news_path


# ---------------------------------------------------------------------------
# Sculpted Lived-In 1931 Lounge Props GLB (prop_lounge_2b_lived_in.glb)
# ---------------------------------------------------------------------------
def _make_mat(name, color, rough=0.75, metal=0.0, alpha=1.0, img_path=None, norm_path=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if img_path:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = _load_packed(img_path, False)
        nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = srgb(*color, alpha)
    if norm_path:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = _load_packed(norm_path, True)
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = 0.65
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = "BLEND"
    return m


def _link_bm(name, bm, mats, subd=1):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for mt in mats:
        mesh.materials.append(mt)
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if subd > 0:
        mod = obj.modifiers.new("Subsurf", "SUBSURF")
        mod.levels = subd
        mod.render_levels = subd
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.modifier_apply(modifier=mod.name)
        obj.select_set(False)
    return obj


def _grid_cloth(bm, nu, nv, pos_fn, mat_idx=0, uv_layer=None, thick=0.012):
    """Builds a double-sided solidified draped cloth sheet from parametric game-space pos_fn(u, v)."""
    top = []
    bot = []
    for iv in range(nv):
        v = iv / float(nv - 1)
        tr = []
        br = []
        for iu in range(nu):
            u = iu / float(nu - 1)
            p = Vector(pos_fn(u, v))
            tr.append(bm.verts.new(G(p.x, p.y, p.z)))
            br.append(bm.verts.new(G(p.x, p.y - thick, p.z)))
        top.append(tr)
        bot.append(br)
    for iv in range(nv - 1):
        for iu in range(nu - 1):
            u0, u1 = iu / float(nu - 1), (iu + 1) / float(nu - 1)
            v0, v1 = iv / float(nv - 1), (iv + 1) / float(nv - 1)
            f1 = bm.faces.new((top[iv][iu], top[iv][iu + 1], top[iv + 1][iu + 1], top[iv + 1][iu]))
            f2 = bm.faces.new((bot[iv][iu], bot[iv + 1][iu], bot[iv + 1][iu + 1], bot[iv][iu + 1]))
            for f in (f1, f2):
                f.material_index = mat_idx
                f.smooth = True
                if uv_layer:
                    f.loops[0][uv_layer].uv = (u0, v0)
                    f.loops[1][uv_layer].uv = (u1, v0)
                    f.loops[2][uv_layer].uv = (u1, v1)
                    f.loops[3][uv_layer].uv = (u0, v1)
    # Stitch perimeter edges cleanly
    for iu in range(nu - 1):
        for row_idx, flip in [(0, False), (nv - 1, True)]:
            vs = (top[row_idx][iu], bot[row_idx][iu], bot[row_idx][iu + 1], top[row_idx][iu + 1])
            if flip:
                vs = tuple(reversed(vs))
            f = bm.faces.new(vs)
            f.material_index = mat_idx
            f.smooth = True
    for iv in range(nv - 1):
        for col_idx, flip in [(0, True), (nu - 1, False)]:
            vs = (top[iv][col_idx], bot[iv][col_idx], bot[iv + 1][col_idx], top[iv + 1][col_idx])
            if flip:
                vs = tuple(reversed(vs))
            f = bm.faces.new(vs)
            f.material_index = mat_idx
            f.smooth = True


def build_lived_in_glb(news_path):
    m_coat = _make_mat("LoungeOvercoatWool", (0.135, 0.140, 0.152), rough=0.92)
    m_coat_lining = _make_mat("LoungeOvercoatLining", (0.24, 0.15, 0.10), rough=0.72)
    m_leather = _make_mat(
        "LoungeDentedLeather", (0.24, 0.10, 0.068), rough=0.44,
        img_path=os.path.join(TEX_OUT, "cracked_leather_oxblood_albedo.png"),
        norm_path=os.path.join(TEX_OUT, "cracked_leather_oxblood_normal.png"),
    )
    m_brass = _make_mat(
        "LoungeAshtrayBrass", (0.62, 0.46, 0.20), rough=0.34, metal=0.84,
        img_path=os.path.join(TEX_OUT, "tarnished_brass_albedo.png"),
        norm_path=os.path.join(TEX_OUT, "tarnished_brass_normal.png"),
    )
    m_amber = _make_mat("LoungeAshtrayAmberGlass", (0.58, 0.26, 0.06), rough=0.14, alpha=0.84)
    m_cigar = _make_mat("LoungeCigar", (0.24, 0.13, 0.06), rough=0.86)
    m_ash = _make_mat("LoungeCigarAsh", (0.68, 0.64, 0.60), rough=0.96)
    m_news = _make_mat("LoungeFoldedNewspaper", (0.80, 0.74, 0.62), rough=0.88, img_path=news_path)
    m_book_a = _make_mat("LoungeBookMaroon", (0.26, 0.085, 0.075), rough=0.78)
    m_book_b = _make_mat("LoungeBookForest", (0.095, 0.175, 0.125), rough=0.80)
    m_book_c = _make_mat("LoungeBookNavy", (0.105, 0.135, 0.210), rough=0.80)
    m_pages = _make_mat("LoungeBookPages", (0.76, 0.70, 0.56), rough=0.92)
    m_mahog = _make_mat(
        "LoungeRoundedMahogany", (0.22, 0.11, 0.068), rough=0.44,
        img_path=os.path.join(TEX_OUT, "mahogany_panel_albedo.png"),
        norm_path=os.path.join(TEX_OUT, "mahogany_panel_normal.png"),
    )

    # 1. Overcoat draped naturally over a wingback chair arm (origin at arm crest)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    def coat_fn(u, v):
        # u across arm (-0.28 inside seat .. 0 crest .. +0.34 hanging outside arm)
        # v along arm length (-0.24 front .. +0.26 back)
        s = (u - 0.45) * 2.0  # -0.9 .. +1.1
        y = 0.04 * math.exp(-s * s * 3.8) - 0.44 * (s * s) * (0.85 if s > 0 else 0.58)
        x = s * 0.26 + math.sin(v * math.pi * 3.0) * 0.018 * abs(s)
        z = (v - 0.5) * 0.54 + math.sin(u * math.pi * 2.0) * 0.015
        # Soft organic wool fold ripples hanging downward
        fold = math.sin(v * math.pi * 5.0 + u * 2.2) * 0.016 * min(1.0, abs(s) * 1.4)
        return (x + fold * 0.6, y + fold * 0.4, z)
    _grid_cloth(bm, 18, 16, coat_fn, mat_idx=0, uv_layer=uv, thick=0.016)
    _link_bm("CoatOverChair", bm, [m_coat, m_coat_lining], subd=1)

    # 2. Indented / rumpled oxblood leather seat cushion (origin at bottom center)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(G(0.0, 0.065, 0.0)) @ Matrix.Diagonal((0.52, 0.50, 0.13, 1.0)))
    bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=6, use_grid_fill=True)
    for v in bm.verts:
        gx, gy, gz = v.co.x, v.co.z, -v.co.y
        # Round outer corners into a plush leather pillow
        r2 = (gx / 0.26) ** 2 + (gz / 0.25) ** 2
        if gy > 0.04:
            # Natural rounded dome minus a realistic off-center sit-dent in the middle!
            dome = 0.032 * max(0.0, 1.0 - r2 * 0.65)
            dent = 0.044 * math.exp(-(((gx - 0.02) / 0.145) ** 2 + ((gz + 0.02) / 0.135) ** 2))
            creases = 0.0045 * math.sin(math.atan2(gz, gx) * 7.0) * math.exp(-((math.sqrt(r2) - 0.55) / 0.25) ** 2)
            gy += dome - dent + creases
        # Soft edge rounding
        edge_round = 1.0 - 0.08 * max(0.0, r2 - 0.75)
        v.co = G(gx * edge_round, max(0.0, gy), gz * edge_round)
    for f in bm.faces:
        f.material_index = 0
        f.smooth = True
        for lp in f.loops:
            lp[uv].uv = (lp.vert.co.x * 2.0 + 0.5, lp.vert.co.y * 2.0 + 0.5)
    _link_bm("CushionDent", bm, [m_leather], subd=1)

    # 3. Cut-amber glass & brass club ashtray with resting cigar stub (origin at bottom center)
    bm = bmesh.new()
    # Outer beveled hexagonal/round brass dish + inner amber glass well
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16, radius1=0.072, radius2=0.084, depth=0.028,
                          matrix=Matrix.Translation(G(0.0, 0.014, 0.0)))
    for f in bm.faces:
        f.material_index = 0
    tmp_well = bmesh.new()
    bmesh.ops.create_cone(tmp_well, cap_ends=True, cap_tris=False, segments=16, radius1=0.056, radius2=0.068, depth=0.016,
                          matrix=Matrix.Translation(G(0.0, 0.024, 0.0)))
    vmap = {v.index: bm.verts.new(v.co) for v in tmp_well.verts}
    for f in tmp_well.faces:
        nf = bm.faces.new([vmap[v.index] for v in f.verts])
        nf.material_index = 1
    tmp_well.free()
    # Resting half-smoked cigar stub tilted in ashtray groove + gray ash tip
    c_rot = Matrix.Rotation(math.radians(24.0), 4, Vector((0, 0, 1))) @ Matrix.Rotation(math.radians(82.0), 4, Vector((0, 1, 0)))
    tmp_c = bmesh.new()
    bmesh.ops.create_cone(tmp_c, cap_ends=True, cap_tris=False, segments=10, radius1=0.0085, radius2=0.0090, depth=0.095,
                          matrix=Matrix.Translation(G(0.018, 0.036, 0.012)) @ c_rot)
    vmap = {v.index: bm.verts.new(v.co) for v in tmp_c.verts}
    for f in tmp_c.faces:
        nf = bm.faces.new([vmap[v.index] for v in f.verts])
        nf.material_index = 2
    tmp_c.free()
    tmp_a = bmesh.new()
    bmesh.ops.create_icosphere(tmp_a, subdivisions=2, radius=0.0092,
                               matrix=Matrix.Translation(G(-0.026, 0.030, -0.008)))
    vmap = {v.index: bm.verts.new(v.co) for v in tmp_a.verts}
    for f in tmp_a.faces:
        nf = bm.faces.new([vmap[v.index] for v in f.verts])
        nf.material_index = 3
    tmp_a.free()
    _link_bm("AshtrayCigar", bm, [m_brass, m_amber, m_cigar, m_ash], subd=1)

    # 4. Softly folded 1931 broadsheet newspaper (zero readable words!)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    def news_fn(u, v):
        x = (u - 0.5) * 0.34
        z = (v - 0.5) * 0.25
        # Soft folded arch & gently curled corner
        arch = 0.016 * math.sin(u * math.pi) * (0.6 + 0.4 * v)
        curl = 0.014 * max(0.0, (u - 0.65) * (v - 0.55)) * 4.0
        return (x, 0.006 + arch + curl, z)
    _grid_cloth(bm, 12, 10, news_fn, mat_idx=0, uv_layer=uv, thick=0.005)
    _link_bm("FoldedNewspaper", bm, [m_news], subd=1)

    # 5. Asymmetric lived-in hardcover books (out of line, one leaning gently!)
    bm = bmesh.new()
    books = [
        ((0.23, 0.034, 0.165), ( 0.00, 0.017,  0.00), (0,  11, 0), 0),
        ((0.21, 0.028, 0.155), (-0.015, 0.048,  0.012), (0, -19, 0), 1),
        ((0.195, 0.026, 0.145), ( 0.018, 0.075, -0.008), (0,  28, 0), 2),
        # Fourth book leaning casually against the stack edge
        ((0.21, 0.026, 0.150), ( 0.165, 0.052,  0.022), (0,  -8, 22), 0),
    ]
    for (sx, sy, sz), (cx, cy, cz), (rx, ry, rz), mi in books:
        tmp = bmesh.new()
        m_rot = (Matrix.Rotation(math.radians(ry), 4, Vector((0, 0, 1)))
                 @ Matrix.Rotation(math.radians(rx), 4, Vector((1, 0, 0)))
                 @ Matrix.Rotation(math.radians(rz), 4, Vector((0, -1, 0))))
        bmesh.ops.create_cube(tmp, size=1.0, matrix=Matrix.Translation(G(cx, cy, cz)) @ m_rot @ Matrix.Diagonal((sx, sz, sy, 1.0)))
        bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=0.004, segments=2, affect="EDGES", clamp_overlap=True)
        vmap = {v.index: bm.verts.new(v.co) for v in tmp.verts}
        for f in tmp.faces:
            nf = bm.faces.new([vmap[v.index] for v in f.verts])
            # Fore-edge & top/bottom page block in cream paper
            nf.material_index = 3 if (abs(f.normal.z) < 0.5 and f.normal.x > 0.6) else mi
            nf.smooth = True
        tmp.free()
    _link_bm("AskewBooks", bm, [m_book_a, m_book_b, m_book_c, m_pages], subd=0)

    # 6. Bullnose-beveled mahogany tabletop molding for foreground coffee table (rounds off hard slab edges!)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(G(0.0, 0.0, 0.0)) @ Matrix.Diagonal((1.38, 0.78, 0.056, 1.0)))
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.022, segments=4, affect="EDGES", clamp_overlap=True)
    for f in bm.faces:
        f.material_index = 0
        f.smooth = True
        for lp in f.loops:
            lp[uv].uv = (lp.vert.co.x * 0.9 + 0.5, lp.vert.co.y * 0.9 + 0.5)
    _link_bm("RoundedFgTableTop", bm, [m_mahog], subd=0)

    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
        export_draco_mesh_compression_enable=False,
    )
    print(f"[OK] prop_lounge_2b_lived_in.glb -> {os.path.getsize(GLB_OUT) / 1024.0:.1f} KB")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    print("[build_lounge_2b_assets] Generating 1024x1024 Lounge PBR texture sets...")
    news_path = generate_textures(1024)
    print("[build_lounge_2b_assets] Building sculpted lived-in 1931 Lounge props...")
    build_lived_in_glb(news_path)


if __name__ == "__main__":
    main()
