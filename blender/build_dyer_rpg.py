"""
High-craft skeletal-rigged Prof. William Dyer for Detective RPG mode (assets/models/char_dyer_rpg.glb).

Design targets (Job 2B):
- Built strictly for RPG mode; leaves char_professor.glb and char_dyer.glb untouched for classic action.
- Game space (+X forward, +Y up [0.000 soles to ~1.765 crown], +Z left/camera-near), converted cleanly to
  Blender space (bx = gx, by = -gz, bz = gy) so Godot's glTF importer requires zero root rotation/scale.
- ~42,000 - 50,000 triangles (strictly inside 30k-60k) with smooth Catmull-Clark subdivided anatomical forms:
  * Middle-aged, tired, careful 1931 Miskatonic geologist: gently sloping shoulders, contrapposto idle,
    sharp masculine jaw & chin over recessed neck, prominent brow ridge, deep eye sockets, hooded upper
    eyelids over real eyes (sclera + slate-hazel iris + pupil + cornea) behind tortoiseshell/antique-gold
    spectacles, strong aquiline nose with nostrils, cheekbones, nasolabial folds, sculpted lips/ears,
    layered graying walnut hair locks, and 5-fingered articulated hands.
  * Brown herringbone tweed jacket with flat tailored notched lapels, folded collar, pockets, horn buttons,
    subtle sleeve folds, muted sage waistcoat with watch chain, shirt collar + burgundy knotted tie,
    pleated charcoal-taupe flannel trousers, laced chestnut Oxford brogues, and flat body-hugging
    diagonal-strap worn leather field satchel.
- 1024x1024 / 2048x2048 PBR maps (albedo + normal + roughness) for face/skin and brown herringbone tweed,
  all packed into the GLB.
- Full 27-bone humanoid Armature (Skeleton3D) with explicit per-part continuous smooth vertex skinning
  (zero gaps, zero shoulder kinks, zero seam discontinuities) and 5 NLA animations: idle, walk (1.32 m
  stride cycle), listen, talk, and examine.

Run via:
  blender --background --python blender/build_dyer_rpg.py
"""

import math
import os
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_PATH = os.path.join(REPO_ROOT, "assets", "models", "char_dyer_rpg.glb")
TEX_DIR = os.path.join(tempfile.gettempdir(), "dyer_rpg_tex")
os.makedirs(TEX_DIR, exist_ok=True)

WALK_STRIDE_LEN = 1.32
FPS = 30


# ---------------------------------------------------------------------------
# Coordinate conversion: Game (+X fwd, +Y up, +Z left) -> Blender (+X, -Z, +Y)
# ---------------------------------------------------------------------------
def G(x, y, z):
    return Vector((float(x), float(-z), float(y)))


def G_to_game(v_bl):
    return Vector((v_bl.x, v_bl.z, -v_bl.y))


def srgb(r, g, b, a=1.0):
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(r), lin(g), lin(b), a)


# ---------------------------------------------------------------------------
# Procedural High-Res PBR Texture Generators (1024 / 2048 px)
# ---------------------------------------------------------------------------
def _save_img(name, arr, non_color=False):
    h, w, ch = arr.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :ch] = np.clip(arr, 0.0, 1.0)
    img = bpy.data.images.new(name, w, h, alpha=(ch == 4))
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(rgba.ravel())
    path = os.path.join(TEX_DIR, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    out = bpy.data.images.load(path)
    out.name = name
    if non_color:
        out.colorspace_settings.name = "Non-Color"
    out.pack()
    return out


def _tile_noise(h, w, cells_y, cells_x, seed):
    rng = np.random.default_rng(seed)
    grid = rng.random((cells_y, cells_x), dtype=np.float32)
    iy = np.arange(h, dtype=np.float32) * (cells_y / float(h))
    ix = np.arange(w, dtype=np.float32) * (cells_x / float(w))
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
        out += _tile_noise(size, size, c, c, seed + o * 31) * amp
        tot += amp
        amp *= 0.5
    return out / tot


def _normal_from_height(height, strength=2.0):
    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(height, dtype=np.float32)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    return np.stack([nx * inv_l * 0.5 + 0.5, ny * inv_l * 0.5 + 0.5, nz * inv_l * 0.5 + 0.5], axis=-1)


def _gauss2d(u, v, u0, v0, su, sv):
    du = (u - u0) / su
    dv = (v - v0) / sv
    return np.exp(-0.5 * (du * du + dv * dv))


def make_face_textures(size=1024):
    """Painterly 1931 weathered middle-aged geologist skin map (calibrated for AgX 1.50 firelight:
    rich matte ochre-umber flesh that NEVER blows out to white/peach!).
    u = 0.5 -> face centerline (+X), u = 0.25 -> right ear (-Z), u = 0.75 -> left ear (+Z).
    v = 0.0 -> base of neck (y=1.425), v = 1.0 -> crown (y=1.758)."""
    v_lin = np.linspace(0.0, 1.0, size, dtype=np.float32)[:, None]
    u_lin = np.linspace(0.0, 1.0, size, dtype=np.float32)[None, :]
    u = np.broadcast_to(u_lin, (size, size))
    v = np.broadcast_to(v_lin, (size, size))

    broad = _fbm(size, 101, octaves=4, base=6)
    pores = _fbm(size, 137, octaves=3, base=96)
    micro = _tile_noise(size, size, 256, 256, 151)

    # Grounded, painterly warm-umber/ochre complexion (no neon peach / no firelight blowout!)
    base_r = 0.495 + (broad - 0.5) * 0.048 + (pores - 0.5) * 0.018
    base_g = 0.348 + (broad - 0.5) * 0.038 + (pores - 0.5) * 0.015
    base_b = 0.268 + (broad - 0.5) * 0.032 + (pores - 0.5) * 0.012

    # Warm blood-flow zones across cheekbones, nose bridge, and ears
    cheeks = _gauss2d(u, v, 0.415, 0.525, 0.050, 0.052) + _gauss2d(u, v, 0.585, 0.525, 0.050, 0.052)
    nose_warm = _gauss2d(u, v, 0.50, 0.555, 0.024, 0.068)
    ears_warm = _gauss2d(u, v, 0.255, 0.555, 0.045, 0.072) + _gauss2d(u, v, 0.745, 0.555, 0.045, 0.072)
    warm_zone = np.clip(cheeks * 0.50 + nose_warm * 0.48 + ears_warm * 0.42, 0.0, 1.0)
    base_r += warm_zone * 0.058
    base_g -= warm_zone * 0.006
    base_b -= warm_zone * 0.024

    # Deep tired middle-aged orbital sockets & under-eye hollows (eyes near v=0.618, u=0.442 / 0.558)
    eye_sock_l = _gauss2d(u, v, 0.558, 0.618, 0.034, 0.036)
    eye_sock_r = _gauss2d(u, v, 0.442, 0.618, 0.034, 0.036)
    under_eye = _gauss2d(u, v, 0.556, 0.576, 0.032, 0.022) + _gauss2d(u, v, 0.444, 0.576, 0.032, 0.022)
    sock_shade = np.clip((eye_sock_l + eye_sock_r) * 0.62 + under_eye * 0.75, 0.0, 1.0)
    base_r -= sock_shade * 0.125
    base_g -= sock_shade * 0.105
    base_b -= sock_shade * 0.072

    # Defined sub-cheekbone hollow + weathered 5-o'clock jaw/chin shadow (gives crisp adult male plane separation!)
    cheek_sh = _gauss2d(u, v, 0.405, 0.445, 0.042, 0.048) + _gauss2d(u, v, 0.595, 0.445, 0.042, 0.048)
    jaw_mask = (
        _gauss2d(u, v, 0.50, 0.355, 0.088, 0.068)
        + _gauss2d(u, v, 0.415, 0.405, 0.056, 0.058)
        + _gauss2d(u, v, 0.585, 0.405, 0.056, 0.058)
    )
    jaw_mask = np.clip(jaw_mask, 0.0, 1.0) * (0.72 + 0.28 * micro)
    base_r -= jaw_mask * 0.068 + cheek_sh * 0.048
    base_g -= jaw_mask * 0.052 + cheek_sh * 0.042
    base_b -= jaw_mask * 0.036 + cheek_sh * 0.034

    # Strong ambient-occlusion shadow directly beneath the chin and across the throat/neck!
    neck_sh = np.clip(1.0 - (v - 0.04) / 0.26, 0.0, 1.0)
    chin_under = _gauss2d(u, v, 0.50, 0.265, 0.105, 0.052)
    neck_shade = np.clip(neck_sh * 0.42 + chin_under * 0.72, 0.0, 1.0)
    base_r -= neck_shade * 0.125
    base_g -= neck_shade * 0.105
    base_b -= neck_shade * 0.085

    # Natural weathered male lips & crisp mouth line (v ~ 0.425)
    upper_lip = _gauss2d(u, v, 0.50, 0.436, 0.036, 0.011)
    lower_lip = _gauss2d(u, v, 0.50, 0.414, 0.033, 0.012)
    lip_seam = _gauss2d(u, v, 0.50, 0.425, 0.040, 0.0042)
    under_lip_sh = _gauss2d(u, v, 0.50, 0.394, 0.028, 0.011)
    lip_mask = np.clip(upper_lip + lower_lip, 0.0, 1.0)
    base_r = base_r * (1.0 - lip_mask * 0.42) + 0.38 * (lip_mask * 0.42)
    base_g = base_g * (1.0 - lip_mask * 0.56) + 0.18 * (lip_mask * 0.56)
    base_b = base_b * (1.0 - lip_mask * 0.54) + 0.15 * (lip_mask * 0.54)
    base_r -= lip_seam * 0.16 + under_lip_sh * 0.07
    base_g -= lip_seam * 0.13 + under_lip_sh * 0.06
    base_b -= lip_seam * 0.11 + under_lip_sh * 0.05

    # Forehead worry creases, glabella frown lines, crow's feet, nasolabial folds & nostril shadows
    forehead_mask = _gauss2d(u, v, 0.50, 0.74, 0.088, 0.046)
    w_lines = np.clip(np.sin((v - 0.70) * 215.0) * 0.5 + 0.5, 0.0, 1.0) ** 5.0 * forehead_mask
    glabella = _gauss2d(u, v, 0.491, 0.678, 0.0038, 0.024) + _gauss2d(u, v, 0.509, 0.678, 0.0038, 0.024)
    nl_l = np.exp(-0.5 * (((u - (0.528 + (0.52 - v) * 0.24)) / 0.0075) ** 2)) * np.exp(-0.5 * (((v - 0.468) / 0.050) ** 2))
    nl_r = np.exp(-0.5 * (((u - (0.472 - (0.52 - v) * 0.24)) / 0.0075) ** 2)) * np.exp(-0.5 * (((v - 0.468) / 0.050) ** 2))
    cf_l = _gauss2d(u, v, 0.598, 0.618, 0.015, 0.018) * (np.sin((v - 0.618) * 340.0) * 0.5 + 0.5) ** 3
    cf_r = _gauss2d(u, v, 0.402, 0.618, 0.015, 0.018) * (np.sin((v - 0.618) * 340.0) * 0.5 + 0.5) ** 3
    nostrils = _gauss2d(u, v, 0.486, 0.502, 0.0085, 0.0085) + _gauss2d(u, v, 0.514, 0.502, 0.0085, 0.0085)
    nose_side_sh = (
        _gauss2d(u, v, 0.475, 0.555, 0.010, 0.048) + _gauss2d(u, v, 0.525, 0.555, 0.010, 0.048)
    )

    creases = np.clip(
        w_lines * 0.44 + glabella * 0.60 + (nl_l + nl_r) * 0.55 + (cf_l + cf_r) * 0.38 + nostrils * 0.85 + nose_side_sh * 0.34,
        0.0, 1.0
    )
    base_r -= creases * 0.13
    base_g -= creases * 0.11
    base_b -= creases * 0.09

    # Brow shadow directly under sculpted eyebrows
    brows = np.clip(_gauss2d(u, v, 0.552, 0.676, 0.032, 0.009) + _gauss2d(u, v, 0.448, 0.676, 0.032, 0.009), 0.0, 1.0)
    base_r -= brows * 0.14
    base_g -= brows * 0.12
    base_b -= brows * 0.09

    # Scalp hairline tint under hair cap
    back_hair = np.clip((np.abs(u - 0.5) - 0.22) / 0.07, 0.0, 1.0) * np.clip((v - 0.38) / 0.14, 0.0, 1.0)
    top_hair = np.clip((v - 0.80) / 0.06, 0.0, 1.0)
    scalp = np.clip(np.maximum(back_hair, top_hair), 0.0, 1.0)
    base_r = base_r * (1.0 - scalp) + 0.125 * scalp
    base_g = base_g * (1.0 - scalp) + 0.088 * scalp
    base_b = base_b * (1.0 - scalp) + 0.064 * scalp

    albedo = np.stack([base_r, base_g, base_b], axis=-1)
    height = pores * 0.18 + micro * 0.08 - creases * 0.58 - lip_seam * 0.70 + lip_mask * 0.20
    normal = _normal_from_height(height, strength=3.4)
    t_zone = np.clip(_gauss2d(u, v, 0.50, 0.54, 0.020, 0.055) + _gauss2d(u, v, 0.50, 0.74, 0.070, 0.040) * 0.55, 0.0, 1.0)
    rough = np.clip(0.76 - t_zone * 0.10 + jaw_mask * 0.06 + (pores - 0.5) * 0.05, 0.60, 0.88)
    return (
        _save_img("dyer_rpg_face_albedo", albedo),
        _save_img("dyer_rpg_face_normal", normal, non_color=True),
        _save_img("dyer_rpg_face_rough", np.stack([rough, rough, rough], axis=-1), non_color=True),
    )


def make_tweed_textures(size=1024):
    """Rich 1931 deep brown herringbone tweed with woven heather flecks & matte wool roughness."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    col_w = 24.0
    period = 12.0
    col = (np.floor(xx / col_w).astype(np.int32)) % 2
    diag = np.where(col == 0, (xx + yy) % period, (xx - yy) % period)
    chevron = np.sin(diag * (math.tau / period)) * 0.5 + 0.5
    cross_yarn = np.sin(xx * (math.tau / 4.0)) * 0.5 + 0.5
    warp_yarn = np.sin(yy * (math.tau / 4.0)) * 0.5 + 0.5
    weave = chevron * 0.58 + cross_yarn * 0.22 + warp_yarn * 0.20

    broad = _fbm(size, 211, octaves=4, base=6)
    slub = _fbm(size, 223, octaves=3, base=48)
    fleck_n = _tile_noise(size, size, 256, 256, 239)
    warm_fleck = np.clip((fleck_n - 0.84) / 0.16, 0.0, 1.0)
    dark_fleck = np.clip((0.14 - fleck_n) / 0.14, 0.0, 1.0)

    h = np.clip(weave * 0.44 + broad * 0.40 + slub * 0.16, 0.0, 1.0)
    r = 0.155 + h * 0.165 + warm_fleck * 0.12 - dark_fleck * 0.07
    g = 0.110 + h * 0.122 + warm_fleck * 0.065 - dark_fleck * 0.055
    b = 0.078 + h * 0.088 + warm_fleck * 0.025 - dark_fleck * 0.040

    albedo = np.stack([r, g, b], axis=-1)
    normal = _normal_from_height(weave * 0.65 + slub * 0.35, strength=2.6)
    rough = np.clip(0.92 - weave * 0.04 + (broad - 0.5) * 0.05, 0.85, 0.97)
    return (
        _save_img("dyer_rpg_tweed_albedo", albedo),
        _save_img("dyer_rpg_tweed_normal", normal, non_color=True),
        _save_img("dyer_rpg_tweed_rough", np.stack([rough, rough, rough], axis=-1), non_color=True),
    )


def make_leather_textures(name, dark, light, size=512, seed=311, base_rough=0.52):
    cells = _fbm(size, seed, octaves=4, base=24)
    creases = np.abs(_fbm(size, seed + 17, octaves=4, base=6) - 0.5) * 2.0
    broad = _fbm(size, seed + 29, octaves=3, base=4)
    h = np.clip(cells * 0.40 + creases * 0.42 + broad * 0.18, 0.0, 1.0)
    d = np.array(dark, dtype=np.float32)[None, None, :]
    l = np.array(light, dtype=np.float32)[None, None, :]
    albedo = d + (l - d) * h[..., None]
    normal = _normal_from_height(h, strength=2.6)
    rough = np.clip(base_rough + (0.5 - creases) * 0.18 + (0.5 - broad) * 0.10, 0.32, 0.82)
    return (
        _save_img(name + "_albedo", albedo),
        _save_img(name + "_normal", normal, non_color=True),
        _save_img(name + "_rough", np.stack([rough, rough, rough], axis=-1), non_color=True),
    )


def make_cloth_textures(name, dark, light, size=512, seed=401, threads=64, base_rough=0.88):
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    weave = (np.sin(xx * (math.tau * threads / size)) * np.sin(yy * (math.tau * threads / size))) * 0.5 + 0.5
    twill = np.sin((xx + yy * 1.5) * (math.tau * (threads * 0.5) / size)) * 0.5 + 0.5
    broad = _fbm(size, seed, octaves=4, base=6)
    h = np.clip(twill * 0.30 + weave * 0.18 + broad * 0.52, 0.0, 1.0)
    d = np.array(dark, dtype=np.float32)[None, None, :]
    l = np.array(light, dtype=np.float32)[None, None, :]
    albedo = d + (l - d) * h[..., None]
    normal = _normal_from_height(twill * 0.55 + weave * 0.45, strength=1.5)
    rough = np.clip(base_rough + (broad - 0.5) * 0.08, 0.74, 0.96)
    return (
        _save_img(name + "_albedo", albedo),
        _save_img(name + "_normal", normal, non_color=True),
        _save_img(name + "_rough", np.stack([rough, rough, rough], axis=-1), non_color=True),
    )


def make_hair_textures(size=512):
    v = np.linspace(0.0, 1.0, size, dtype=np.float32)[:, None]
    strands = _tile_noise(size, size, 16, 192, 509)
    fine_strands = _tile_noise(size, size, 32, 256, 521)
    clump = _fbm(size, 541, octaves=3, base=8)
    h = np.clip(strands * 0.45 + fine_strands * 0.30 + clump * 0.25, 0.0, 1.0)

    temple_zone = np.clip(1.0 - v / 0.38, 0.0, 1.0)
    silver_strand = np.clip((fine_strands - 0.68) / 0.32, 0.0, 1.0) * (0.14 + 0.58 * temple_zone)

    r = (0.075 + h * 0.095) * (1.0 - silver_strand) + 0.38 * silver_strand
    g = (0.050 + h * 0.068) * (1.0 - silver_strand) + 0.36 * silver_strand
    b = (0.036 + h * 0.048) * (1.0 - silver_strand) + 0.34 * silver_strand

    albedo = np.stack([r, g, b], axis=-1)
    normal = _normal_from_height(strands * 0.6 + fine_strands * 0.4, strength=2.4)
    rough = np.clip(0.62 + (1.0 - h) * 0.16, 0.48, 0.82)
    return (
        _save_img("dyer_rpg_hair_albedo", albedo),
        _save_img("dyer_rpg_hair_normal", normal, non_color=True),
        _save_img("dyer_rpg_hair_rough", np.stack([rough, rough, rough], axis=-1), non_color=True),
    )


def make_eye_texture(size=512):
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    nx = (xx / (size - 1.0)) * 2.0 - 1.0
    ny = (yy / (size - 1.0)) * 2.0 - 1.0
    r = np.sqrt(nx * nx + ny * ny)
    ang = np.arctan2(ny, nx)

    # Restrained warm-ivory sclera (never glowing bright white!) + top eyelid cast shadow
    top_sh = np.clip((ny - 0.12) / 0.55, 0.0, 1.0) * 0.28
    sc_r = (0.70 - np.clip((r - 0.36) * 0.35, 0.0, 0.24)) * (1.0 - top_sh)
    sc_g = (0.67 - np.clip((r - 0.36) * 0.36, 0.0, 0.24)) * (1.0 - top_sh)
    sc_b = (0.63 - np.clip((r - 0.36) * 0.34, 0.0, 0.22)) * (1.0 - top_sh)

    fibers = np.sin(ang * 42.0 + np.sin(ang * 9.0) * 1.4) * 0.5 + 0.5
    fibers2 = np.sin(ang * 19.0 - r * 14.0) * 0.5 + 0.5
    iris_f = fibers * 0.6 + fibers2 * 0.4
    iris_r = 0.13 + iris_f * 0.11 + np.exp(-((r - 0.15) / 0.05) ** 2) * 0.08
    iris_g = 0.17 + iris_f * 0.12 + np.exp(-((r - 0.15) / 0.05) ** 2) * 0.05
    iris_b = 0.18 + iris_f * 0.11

    limbal = np.exp(-((r - 0.33) / 0.032) ** 2)
    iris_r *= (1.0 - limbal * 0.65)
    iris_g *= (1.0 - limbal * 0.65)
    iris_b *= (1.0 - limbal * 0.60)

    in_iris = np.clip((0.35 - r) / 0.024, 0.0, 1.0)
    in_pupil = np.clip((0.14 - r) / 0.018, 0.0, 1.0)

    cr = sc_r * (1.0 - in_iris) + iris_r * in_iris
    cg = sc_g * (1.0 - in_iris) + iris_g * in_iris
    cb = sc_b * (1.0 - in_iris) + iris_b * in_iris

    cr = cr * (1.0 - in_pupil) + 0.015 * in_pupil
    cg = cg * (1.0 - in_pupil) + 0.015 * in_pupil
    cb = cb * (1.0 - in_pupil) + 0.018 * in_pupil

    return _save_img("dyer_rpg_eye_albedo", np.stack([cr, cg, cb], axis=-1))


# ---------------------------------------------------------------------------
# Blender Material Builder
# ---------------------------------------------------------------------------
def make_pbr_mat(name, base_color=None, rough=0.75, metal=0.0, spec=0.26,
                 albedo_img=None, normal_img=None, rough_img=None,
                 normal_strength=0.65, alpha=1.0, uv_scale=(1.0, 1.0)):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec

    mapping = None
    if uv_scale != (1.0, 1.0):
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mapping = nt.nodes.new("ShaderNodeMapping")
        mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
        nt.links.new(tc.outputs["UV"], mapping.inputs["Vector"])

    if albedo_img is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = albedo_img
        if mapping:
            nt.links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    elif base_color is not None:
        bsdf.inputs["Base Color"].default_value = srgb(*base_color, alpha)

    if rough_img is not None:
        rtex = nt.nodes.new("ShaderNodeTexImage")
        rtex.image = rough_img
        if mapping:
            nt.links.new(mapping.outputs["Vector"], rtex.inputs["Vector"])
        nt.links.new(rtex.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_img is not None:
        ntex = nt.nodes.new("ShaderNodeTexImage")
        ntex.image = normal_img
        if mapping:
            nt.links.new(mapping.outputs["Vector"], ntex.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = "BLEND"
    return m


# ---------------------------------------------------------------------------
# Clean Quad Geometry Builders
# ---------------------------------------------------------------------------
def _make_obj(name, bm, mat_list, subd_levels=0, smooth=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for mt in mat_list:
        mesh.materials.append(mt)
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if subd_levels > 0:
        mod = obj.modifiers.new("Subsurf", "SUBSURF")
        mod.levels = subd_levels
        mod.render_levels = subd_levels
        mod.boundary_smooth = "PRESERVE_CORNERS"
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.modifier_apply(modifier=mod.name)
        obj.select_set(False)
    return obj


def _add_loft_bm(bm, rings, mat_idx=0, cap_start=False, cap_end=False, closed_u=True,
                 uv_layer=None, u_range=(0.0, 1.0), v_range=(0.0, 1.0)):
    n_v = len(rings)
    n_u = len(rings[0])
    v_grid = [[bm.verts.new(G(*p)) for p in ring] for ring in rings]
    u_steps = n_u if closed_u else (n_u - 1)
    for vi in range(n_v - 1):
        v0 = v_range[0] + (v_range[1] - v_range[0]) * (vi / max(1, n_v - 1))
        v1 = v_range[0] + (v_range[1] - v_range[0]) * ((vi + 1) / max(1, n_v - 1))
        for ui in range(u_steps):
            un = (ui + 1) % n_u
            u0 = u_range[0] + (u_range[1] - u_range[0]) * (ui / float(u_steps))
            u1 = u_range[0] + (u_range[1] - u_range[0]) * ((ui + 1) / float(u_steps))
            try:
                f = bm.faces.new((v_grid[vi][ui], v_grid[vi][un], v_grid[vi + 1][un], v_grid[vi + 1][ui]))
                f.material_index = mat_idx
                f.smooth = True
                if uv_layer is not None:
                    f.loops[0][uv_layer].uv = (u0, v0)
                    f.loops[1][uv_layer].uv = (u1, v0)
                    f.loops[2][uv_layer].uv = (u1, v1)
                    f.loops[3][uv_layer].uv = (u0, v1)
            except ValueError:
                pass
    if cap_start and closed_u:
        cv = bm.verts.new(sum((v.co for v in v_grid[0]), Vector()) / n_u)
        for ui in range(n_u):
            try:
                f = bm.faces.new((cv, v_grid[0][(ui + 1) % n_u], v_grid[0][ui]))
                f.material_index = mat_idx
                f.smooth = True
                if uv_layer is not None:
                    for lp in f.loops:
                        lp[uv_layer].uv = (0.5, v_range[0])
            except ValueError:
                pass
    if cap_end and closed_u:
        cv = bm.verts.new(sum((v.co for v in v_grid[-1]), Vector()) / n_u)
        for ui in range(n_u):
            try:
                f = bm.faces.new((cv, v_grid[-1][ui], v_grid[-1][(ui + 1) % n_u]))
                f.material_index = mat_idx
                f.smooth = True
                if uv_layer is not None:
                    for lp in f.loops:
                        lp[uv_layer].uv = (0.5, v_range[1])
            except ValueError:
                pass


def _add_tube_bm(bm, path_pts, radii, segs=10, mat_idx=0, cap_start=True, cap_end=True, uv_layer=None, uv_tile=(1.0, 1.0)):
    n = len(path_pts)
    pts = [Vector(p) for p in path_pts]
    rings = []
    for i in range(n):
        if i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.92 else Vector((1, 0, 0))
        u_ax = t.cross(ref).normalized()
        v_ax = t.cross(u_ax).normalized()
        if isinstance(radii, (int, float)):
            ra, rb = radii, radii
        elif isinstance(radii, tuple) and len(radii) == 2 and isinstance(radii[0], (int, float)):
            ra, rb = radii
        else:
            rad = radii[i]
            ra, rb = (rad, rad) if isinstance(rad, (int, float)) else rad
        ring = []
        for s in range(segs):
            a = math.tau * s / segs
            p = pts[i] + u_ax * (math.cos(a) * ra) + v_ax * (math.sin(a) * rb)
            ring.append((p.x, p.y, p.z))
        rings.append(ring)
    _add_loft_bm(bm, rings, mat_idx=mat_idx, cap_start=cap_start, cap_end=cap_end,
                 closed_u=True, uv_layer=uv_layer, u_range=(0.0, uv_tile[0]), v_range=(0.0, uv_tile[1]))


def _add_flat_ribbon(bm, inner_pts, outer_pts, thick=0.005, mat_idx=0, uv_layer=None, uv_tile=(0.5, 1.4)):
    """Builds a crisp, tailored flat cloth/leather strip (e.g., flat suit lapel, collar, satchel belt)
    between matching lists of game-space inner_pts and outer_pts, extruded slightly along its outward normal."""
    n = len(inner_pts)
    in_v = [Vector(p) for p in inner_pts]
    out_v = [Vector(p) for p in outer_pts]
    front_in, front_out, back_in, back_out = [], [], [], []
    for i in range(n):
        t = (in_v[min(n - 1, i + 1)] - in_v[max(0, i - 1)]).normalized()
        across = (out_v[i] - in_v[i]).normalized()
        nrm = across.cross(t)
        if nrm.length < 1e-5:
            nrm = Vector((1, 0, 0))
        else:
            nrm.normalize()
        # Ensure normal points outward from torso center (0, y, 0)
        radial = Vector((in_v[i].x, 0.0, in_v[i].z))
        if radial.dot(nrm) < 0.0:
            nrm = -nrm
        front_in.append(bm.verts.new(G(*(in_v[i] + nrm * (thick * 0.5)))))
        front_out.append(bm.verts.new(G(*(out_v[i] + nrm * (thick * 0.5)))))
        back_in.append(bm.verts.new(G(*(in_v[i] - nrm * (thick * 0.5)))))
        back_out.append(bm.verts.new(G(*(out_v[i] - nrm * (thick * 0.5)))))
    for i in range(n - 1):
        v0 = uv_tile[1] * (i / float(n - 1))
        v1 = uv_tile[1] * ((i + 1) / float(n - 1))
        quads = [
            (front_in[i], front_out[i], front_out[i + 1], front_in[i + 1]),
            (back_out[i], back_in[i], back_in[i + 1], back_out[i + 1]),
            (front_out[i], back_out[i], back_out[i + 1], front_out[i + 1]),
            (back_in[i], front_in[i], front_in[i + 1], back_in[i + 1]),
        ]
        for q in quads:
            try:
                f = bm.faces.new(q)
                f.material_index = mat_idx
                f.smooth = True
                if uv_layer:
                    f.loops[0][uv_layer].uv = (0.0, v0)
                    f.loops[1][uv_layer].uv = (uv_tile[0], v0)
                    f.loops[2][uv_layer].uv = (uv_tile[0], v1)
                    f.loops[3][uv_layer].uv = (0.0, v1)
            except ValueError:
                pass
    # Cap both ends
    for end_q in [(front_in[0], back_in[0], back_out[0], front_out[0]),
                  (front_out[-1], back_out[-1], back_in[-1], front_in[-1])]:
        try:
            f = bm.faces.new(end_q)
            f.material_index = mat_idx
            f.smooth = True
        except ValueError:
            pass


def _append_box(bm, size, center, mat_idx=0, rot_deg=(0, 0, 0), bevel=0.0, segs=2, uv_layer=None, uv_scale=2.5):
    tmp = bmesh.new()
    sx, sy, sz = size
    cx, cy, cz = center
    rx, ry, rz = [math.radians(a) for a in rot_deg]
    m_x = Matrix.Rotation(rx, 4, Vector((1, 0, 0)))
    m_y = Matrix.Rotation(ry, 4, Vector((0, 0, 1)))
    m_z = Matrix.Rotation(rz, 4, Vector((0, -1, 0)))
    m_rot = m_y @ m_x @ m_z
    m_scl = Matrix.Diagonal((sx, sz, sy, 1.0))
    bmesh.ops.create_cube(tmp, size=1.0, matrix=Matrix.Translation(G(cx, cy, cz)) @ m_rot @ m_scl)
    if bevel > 0.0:
        bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=bevel, segments=segs, affect="EDGES", clamp_overlap=True)
    vmap = {v.index: bm.verts.new(v.co) for v in tmp.verts}
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v.index] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = True
        if uv_layer is not None:
            n = nf.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for lp in nf.loops:
                co = lp.vert.co
                if az >= ax and az >= ay:
                    lp[uv_layer].uv = (co.x * uv_scale, co.y * uv_scale)
                elif ax >= ay:
                    lp[uv_layer].uv = (co.y * uv_scale, co.z * uv_scale)
                else:
                    lp[uv_layer].uv = (co.x * uv_scale, co.z * uv_scale)
    tmp.free()


def _append_uv_sphere(bm, radius, center, mat_idx=0, u_segs=16, v_segs=12, scale=(1.0, 1.0, 1.0),
                      rot_deg=(0, 0, 0), uv_layer=None, eye_uv=False):
    tmp = bmesh.new()
    rx, ry, rz = [math.radians(a) for a in rot_deg]
    m_x = Matrix.Rotation(rx, 4, Vector((1, 0, 0)))
    m_y = Matrix.Rotation(ry, 4, Vector((0, 0, 1)))
    m_z = Matrix.Rotation(rz, 4, Vector((0, -1, 0)))
    m_rot = m_y @ m_x @ m_z
    m_scl = Matrix.Diagonal((scale[0], scale[2], scale[1], 1.0))
    m_tr = Matrix.Translation(G(*center))
    bmesh.ops.create_uvsphere(tmp, u_segments=u_segs, v_segments=v_segs, radius=radius)
    vmap = {}
    local_cos = {}
    for v in tmp.verts:
        local_cos[v.index] = v.co.copy()
        vmap[v.index] = bm.verts.new(m_tr @ m_rot @ m_scl @ v.co)
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v.index] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = True
        if uv_layer is not None:
            for lp in nf.loops:
                orig_idx = [k for k, mv in vmap.items() if mv == lp.vert][0]
                lc = local_cos[orig_idx]
                if eye_uv:
                    u_c = 0.5 + (-lc.y / max(1e-5, radius)) * 0.48
                    v_c = 0.5 + (lc.z / max(1e-5, radius)) * 0.48
                    if lc.x < 0.0:
                        u_c, v_c = 0.05, 0.05
                    lp[uv_layer].uv = (u_c, v_c)
                else:
                    ang = math.atan2(lc.y, lc.x)
                    lp[uv_layer].uv = (ang / math.tau + 0.5, lc.z / (2.0 * radius) + 0.5)
    tmp.free()


# ---------------------------------------------------------------------------
# Anatomical Portrait Head, Hooded Eyes, Layered Hair & Spectacles
# ---------------------------------------------------------------------------
def build_head_part(mat_list, idx_skin, idx_eye, idx_cornea, idx_hair, idx_brow, idx_tortoise, idx_brass, idx_lens):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    n_u = 40
    n_v = 34
    y_min, y_max = 1.425, 1.758

    # Adult male skull & recessed neck profile:
    # Notice the CRISP submental under-jaw step between vf=0.25 (throat) and vf=0.31 (chin & jawline)!
    profile_keys = [
        (0.00, 0.048, 0.056, 0.056, -0.018, 0.00),  # neck base inside shirt collar
        (0.16, 0.045, 0.055, 0.053, -0.017, 0.00),  # mid throat (slim & recessed!)
        (0.24, 0.046, 0.055, 0.054, -0.016, 0.04),  # top of throat directly beneath jaw
        (0.29, 0.088, 0.060, 0.068, -0.004, 0.34),  # sharp submental step -> chin underside!
        (0.34, 0.104, 0.066, 0.075,  0.001, 0.34),  # masculine chin & jaw corner
        (0.42, 0.103, 0.076, 0.080,  0.001, 0.28),  # mouth / lower cheek
        (0.50, 0.101, 0.086, 0.084,  0.001, 0.20),  # mid cheek / nose base
        (0.57, 0.100, 0.094, 0.086,  0.001, 0.14),  # zygomatic cheekbone
        (0.63, 0.096, 0.099, 0.085,  0.000, 0.10),  # eye line
        (0.70, 0.102, 0.102, 0.083,  0.000, 0.09),  # prominent brow ridge
        (0.79, 0.098, 0.102, 0.081, -0.001, 0.08),  # forehead
        (0.88, 0.085, 0.096, 0.074, -0.003, 0.05),  # upper cranium
        (0.95, 0.054, 0.066, 0.050, -0.005, 0.02),
        (1.00, 0.015, 0.020, 0.015, -0.006, 0.00),
    ]

    def interp_prof(vf):
        for i in range(len(profile_keys) - 1):
            k0, k1 = profile_keys[i], profile_keys[i + 1]
            if vf <= k1[0]:
                t = (vf - k0[0]) / max(1e-5, k1[0] - k0[0])
                t = t * t * (3.0 - 2.0 * t)
                return [k0[j] + (k1[j] - k0[j]) * t for j in range(1, 6)]
        return list(profile_keys[-1][1:])

    def g1(val, center, sigma):
        d = (val - center) / sigma
        return math.exp(-0.5 * d * d)

    rings = []
    for vi in range(n_v):
        vf = vi / float(n_v - 1)
        y = y_min + (y_max - y_min) * vf
        front_x, back_x, half_w, cx, taper = interp_prof(vf)
        ring = []
        for ui in range(n_u):
            uf = ui / float(n_u)
            ang = (uf - 0.5) * math.tau
            ca = math.cos(ang)
            sa = math.sin(ang)

            rx = front_x if ca >= 0.0 else back_x
            # Square off the front-lower jawline subtly (masculine jaw angle)
            sq_ca = math.copysign(abs(ca) ** 0.90, ca) if (ca > 0.0 and 0.30 < vf < 0.48) else ca
            x = cx + sq_ca * rx
            z = sa * half_w * (1.0 - taper * (max(0.0, ca) ** 1.40))

            if ca > 0.12:
                du = uf - 0.5
                adu = abs(du)

                # 1. Strong thoughtful brow ridge & subtle glabella furrow
                brow_ridge = g1(vf, 0.682, 0.025) * g1(adu, 0.044, 0.044)
                glabella = g1(vf, 0.668, 0.016) * g1(adu, 0.0, 0.011)
                x += brow_ridge * 0.0115 - glabella * 0.0038

                # 2. Deep orbital sockets (eyes centered at vf=0.618, adu=0.055)
                eye_sock = g1(vf, 0.618, 0.034) * g1(adu, 0.055, 0.028)
                x -= eye_sock * 0.0185

                # 3. Pronounced HOODED upper eyelid (droops calmly over top of eye -> thoughtful, never startled!)
                up_lid = g1(vf, 0.635, 0.011) * g1(adu, 0.055, 0.023)
                lo_lid = g1(vf, 0.594, 0.009) * g1(adu, 0.055, 0.021)
                x += up_lid * 0.0105 + lo_lid * 0.0055

                # 4. Prominent aquiline scholar's nose (crisp ridge, tip, undercut septum, nostril wings)
                if 0.465 <= vf <= 0.675:
                    nose_t = (vf - 0.495) / 0.165
                    if 0.0 <= nose_t <= 1.0:
                        bridge = math.sin(min(1.0, max(0.0, 1.0 - nose_t)) * math.pi * 0.66)
                        nw = 0.013 + (1.0 - nose_t) * 0.009
                        x += g1(adu, 0.0, nw) * bridge * 0.031
                    # Defined nasal tip & slight undercut beneath
                    x += g1(vf, 0.518, 0.018) * g1(adu, 0.0, 0.015) * 0.014
                    x -= g1(vf, 0.484, 0.010) * g1(adu, 0.0, 0.018) * 0.005
                    # Alar nostril wings & subtle nostril recesses
                    alar = g1(vf, 0.510, 0.013) * g1(adu, 0.023, 0.010)
                    x += alar * 0.0105
                    z += math.copysign(alar * 0.0055, sa)
                    x -= g1(vf, 0.498, 0.007) * g1(adu, 0.014, 0.006) * 0.006

                # 5. Defined cheekbones, tired hollow beneath cheeks, and nasolabial fold
                cheekbone = g1(vf, 0.556, 0.030) * g1(adu, 0.092, 0.034)
                x += cheekbone * 0.0080
                z += math.copysign(cheekbone * 0.0075, sa)
                cheek_hollow = g1(vf, 0.455, 0.044) * g1(adu, 0.098, 0.034)
                z -= math.copysign(cheek_hollow * 0.0062, sa)
                nl_u = 0.028 + max(0.0, 0.52 - vf) * 0.24
                x -= g1(adu, nl_u, 0.008) * g1(vf, 0.468, 0.046) * 0.0040

                # 6. Philtrum, sculpted lips, mouth parting crease, defined masculine chin
                x -= g1(vf, 0.468, 0.018) * g1(adu, 0.0, 0.007) * 0.0032
                x += g1(vf, 0.436, 0.011) * g1(adu, 0.0, 0.035) * 0.0090
                x += g1(vf, 0.414, 0.012) * g1(adu, 0.0, 0.031) * 0.0086
                x -= g1(vf, 0.425, 0.0045) * g1(adu, 0.0, 0.038) * 0.0072
                x -= g1(vf, 0.382, 0.013) * g1(adu, 0.0, 0.030) * 0.0055
                x += g1(vf, 0.342, 0.026) * g1(adu, 0.0, 0.035) * 0.0105

                # 7. Subtle jaw corner & neck tendons
                jaw_corner = g1(vf, 0.385, 0.032) * g1(adu, 0.165, 0.035)
                z += math.copysign(jaw_corner * 0.0065, sa)
                x += g1(vf, 0.165, 0.022) * g1(adu, 0.0, 0.015) * 0.0036

            temple = g1(vf, 0.69, 0.045) * g1(abs(abs(ang) - 1.15), 0.0, 0.24)
            z -= math.copysign(temple * 0.0050, sa)
            ring.append((x, y, z))
        rings.append(ring)

    _add_loft_bm(bm, rings, mat_idx=idx_skin, cap_start=True, cap_end=True,
                 closed_u=True, uv_layer=uv, u_range=(0.0, 1.0), v_range=(0.0, 1.0))

    # Sculpted Ears
    for side in (-1.0, 1.0):
        ear_pts, ear_rads = [], []
        for i in range(11):
            t = i / 10.0
            a = -1.25 + t * 3.85
            ex = -0.010 - math.cos(a) * 0.016 - (0.004 if t > 0.7 else 0.0)
            ey = 1.612 + math.sin(a) * 0.027
            ez = side * (0.083 + (0.009 * math.sin(t * math.pi)) - (0.003 if t > 0.8 else 0.0))
            ear_pts.append((ex, ey, ez))
            ear_rads.append((0.0052, 0.0040) if t < 0.8 else (0.0066, 0.0042))
        _add_tube_bm(bm, ear_pts, ear_rads, segs=8, mat_idx=idx_skin, uv_layer=uv)
        _append_uv_sphere(bm, 0.015, (-0.013, 1.608, side * 0.084), mat_idx=idx_skin,
                          u_segs=8, v_segs=6, scale=(0.85, 1.30, 0.38), uv_layer=uv)

    # Real Multi-Part Eyes seated deep inside hooded sockets (calm, attentive gaze!)
    for side in (-1.0, 1.0):
        eye_c = (0.0785, 1.628, side * 0.0325)
        _append_uv_sphere(bm, 0.0114, eye_c, mat_idx=idx_eye, u_segs=16, v_segs=12, uv_layer=uv, eye_uv=True)
        _append_uv_sphere(bm, 0.0118, (eye_c[0] + 0.0004, eye_c[1], eye_c[2]), mat_idx=idx_cornea, u_segs=12, v_segs=8, uv_layer=uv)
        # Sculpted upper eyelid hood + dark eyelash line draping smoothly across the top 25% of the eye
        hood_pts = [
            (0.0855, 1.6325, side * 0.0210),
            (0.0915, 1.6350, side * 0.0325),
            (0.0845, 1.6310, side * 0.0440),
        ]
        _add_tube_bm(bm, hood_pts, [(0.0024, 0.0032), (0.0030, 0.0040), (0.0024, 0.0032)], segs=6, mat_idx=idx_skin, uv_layer=uv)
        lash_pts = [
            (0.0875, 1.6312, side * 0.0220),
            (0.0924, 1.6332, side * 0.0325),
            (0.0865, 1.6300, side * 0.0430),
        ]
        _add_tube_bm(bm, lash_pts, [0.0012, 0.0016, 0.0012], segs=6, mat_idx=idx_brow, uv_layer=uv)

    # Expressive Middle-Aged Eyebrows (slightly lowered & serious)
    for side in (-1.0, 1.0):
        brow_pts = [
            (0.1040, 1.648, side * 0.012),
            (0.1035, 1.652, side * 0.026),
            (0.0975, 1.652, side * 0.041),
            (0.0875, 1.647, side * 0.052),
        ]
        _add_tube_bm(bm, brow_pts, [(0.0038, 0.0044), (0.0036, 0.0042), (0.0031, 0.0035), (0.0020, 0.0024)],
                     segs=8, mat_idx=idx_brow, uv_layer=uv)

    # Layered Volumetric 1931 Scholar Hair (neatly side-parted dark walnut with graying temples)
    h_rows = [
        (1.522, -0.022, 0.068, 0.068, -0.008),
        (1.565, -0.016, 0.086, 0.080, -0.006),
        (1.612, -0.005, 0.102, 0.088, -0.005),
        (1.660,  0.028, 0.109, 0.091, -0.004),
        (1.700,  0.078, 0.111, 0.090, -0.004),
        (1.732,  0.097, 0.108, 0.086, -0.003),
        (1.755,  0.084, 0.094, 0.074, -0.004),
        (1.771,  0.052, 0.064, 0.048, -0.005),
        (1.778,  0.018, 0.024, 0.018, -0.006),
    ]
    h_segs = 24
    h_rings = []
    for row_i, (hy, fx, bx, hw, cx) in enumerate(h_rows):
        ring = []
        for s in range(h_segs):
            a = math.tau * s / h_segs
            ca, sa = math.cos(a), math.sin(a)
            if hy < 1.692 and ca > 0.0:
                rx = max(0.0, fx) * (1.0 - ca * 0.55)
                x = cx + min(fx, ca * rx)
            else:
                rx = fx if ca > 0.0 else bx
                wave = math.sin(a * 6.0 + row_i * 0.5) * 0.0026 + math.sin(a * 11.0) * 0.0012
                part_dip = -0.0042 * math.exp(-((a - 0.62) / 0.16) ** 2) if hy > 1.708 else 0.0
                x = cx + ca * (rx + wave + part_dip)
            z = sa * (hw + math.sin(a * 5.0 + row_i * 0.4) * 0.0022)
            ring.append((x, hy, z))
        h_rings.append(ring)
    _add_loft_bm(bm, h_rings, mat_idx=idx_hair, cap_start=True, cap_end=True, closed_u=True,
                 uv_layer=uv, u_range=(0.0, 2.0), v_range=(0.0, 1.0))

    swept_locks = [
        ([(0.056, 1.742, 0.048), (0.080, 1.735, 0.018), (0.084, 1.727, -0.016), (0.074, 1.714, -0.050), (0.048, 1.693, -0.076)],
         [(0.008, 0.009), (0.010, 0.011), (0.010, 0.011), (0.009, 0.009), (0.007, 0.007)]),
        ([(0.044, 1.752, 0.056), (0.072, 1.747, 0.022), (0.079, 1.739, -0.018), (0.064, 1.724, -0.056)],
         [(0.008, 0.008), (0.010, 0.010), (0.009, 0.010), (0.007, 0.007)]),
        ([(0.054, 1.722, 0.056), (0.046, 1.700, 0.076), (0.026, 1.668, 0.086), (0.010, 1.635, 0.084)],
         [(0.008, 0.007), (0.010, 0.008), (0.008, 0.007), (0.006, 0.005)]),
        ([(0.024, 1.658, 0.083), (0.022, 1.634, 0.083), (0.019, 1.612, 0.080)],
         [(0.006, 0.004), (0.006, 0.004), (0.005, 0.003)]),
        ([(0.024, 1.658, -0.083), (0.022, 1.634, -0.083), (0.019, 1.612, -0.080)],
         [(0.006, 0.004), (0.006, 0.004), (0.005, 0.003)]),
    ]
    for pts, rads in swept_locks:
        _add_tube_bm(bm, pts, rads, segs=8, mat_idx=idx_hair, uv_layer=uv)

    # 1931 Tortoiseshell & Antique-Gold Spectacles seated closer to the brow/nose bridge
    glass_x = 0.109
    glass_y = 1.628
    rim_r = 0.0176
    for side in (-1.0, 1.0):
        zc = side * 0.0325
        rim_pts = []
        for s in range(18):
            a = math.tau * s / 18
            ry_o = math.sin(a) * rim_r * 0.90
            rz_o = math.cos(a) * rim_r * 1.04
            rx_o = -abs(rz_o) * 0.14
            rim_pts.append((glass_x + rx_o, glass_y + ry_o, zc + rz_o))
        rim_pts.append(rim_pts[0])
        _add_tube_bm(bm, rim_pts, 0.0019, segs=6, mat_idx=idx_tortoise, cap_start=False, cap_end=False, uv_layer=uv)
        arm_pts = [
            (glass_x - 0.002, glass_y + 0.003, zc + side * (rim_r * 1.04)),
            (0.068, glass_y + 0.004, side * 0.078),
            (0.014, glass_y + 0.006, side * 0.086),
            (-0.018, glass_y + 0.004, side * 0.086),
            (-0.032, glass_y - 0.016, side * 0.082),
        ]
        _add_tube_bm(bm, arm_pts, 0.0013, segs=6, mat_idx=idx_brass, uv_layer=uv)
        _append_uv_sphere(bm, rim_r * 0.93, (glass_x - 0.001, glass_y, zc), mat_idx=idx_lens,
                          u_segs=12, v_segs=8, scale=(0.06, 0.88, 1.00), uv_layer=uv)

    bridge_pts = [
        (glass_x - 0.001, glass_y + 0.003, -0.014),
        (glass_x + 0.004, glass_y + 0.0085, 0.0),
        (glass_x - 0.001, glass_y + 0.003,  0.014),
    ]
    _add_tube_bm(bm, bridge_pts, 0.0014, segs=6, mat_idx=idx_brass, uv_layer=uv)

    return _make_obj("Dyer_Head", bm, mat_list, subd_levels=1, smooth=True)


# ---------------------------------------------------------------------------
# Tailored Body Parts Built Cleanly by Anatomical Region (Zero Weight Seams!)
# ---------------------------------------------------------------------------
_JACKET_ROWS = [
    (0.755, 0.130, 0.132, 0.178, -0.004, 15.0),  # hem
    (0.840, 0.126, 0.130, 0.173, -0.002, 11.0),
    (0.930, 0.122, 0.124, 0.165,  0.000,  7.5),
    (1.020, 0.116, 0.112, 0.156,  0.004,  5.0),  # waist button
    (1.120, 0.125, 0.114, 0.166,  0.007, 14.0),  # chest V opens
    (1.225, 0.132, 0.118, 0.178,  0.007, 23.0),
    (1.315, 0.125, 0.120, 0.186,  0.002, 31.0),  # upper chest
    (1.375, 0.105, 0.111, 0.182, -0.004, 37.0),  # naturally sloped middle-aged shoulder covering sleeve head
    (1.418, 0.078, 0.090, 0.132, -0.010, 42.0),  # smooth trapezius slope
    (1.454, 0.056, 0.070, 0.080, -0.014, 46.0),  # collar base
]


def _jacket_surface_pt(y, angle_rad, radial_scale=1.0):
    rows = _JACKET_ROWS
    if y <= rows[0][0]:
        fx, bx, hw, cx, gap = rows[0][1:]
    elif y >= rows[-1][0]:
        fx, bx, hw, cx, gap = rows[-1][1:]
    else:
        fx, bx, hw, cx, gap = rows[-1][1:]
        for i in range(len(rows) - 1):
            if y <= rows[i + 1][0]:
                t = (y - rows[i][0]) / (rows[i + 1][0] - rows[i][0])
                t = t * t * (3.0 - 2.0 * t)
                fx = rows[i][1] + (rows[i + 1][1] - rows[i][1]) * t
                bx = rows[i][2] + (rows[i + 1][2] - rows[i][2]) * t
                hw = rows[i][3] + (rows[i + 1][3] - rows[i][3]) * t
                cx = rows[i][4] + (rows[i + 1][4] - rows[i][4]) * t
                gap = rows[i][5] + (rows[i + 1][5] - rows[i][5]) * t
                break
    ca, sa = math.cos(angle_rad), math.sin(angle_rad)
    sca = math.copysign(abs(ca) ** 0.85, ca)
    ssa = math.copysign(abs(sa) ** 0.85, sa)
    rx = fx if ca > 0.0 else bx
    return (cx + sca * rx * radial_scale, y, ssa * hw * radial_scale)


def build_torso_part(mat_list, idx_tweed, idx_vest, idx_shirt, idx_tie, idx_button, idx_pocket_sq, idx_brass):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # 1. Tweed Jacket Shell
    n_u_j = 30
    j_rings = []
    for jy, fx, bx, hw, cx, gap_deg in _JACKET_ROWS:
        ring = []
        a_start = math.radians(gap_deg)
        a_end = math.tau - math.radians(gap_deg)
        for ui in range(n_u_j):
            a = a_start + (a_end - a_start) * (ui / float(n_u_j - 1))
            ca, sa = math.cos(a), math.sin(a)
            sca = math.copysign(abs(ca) ** 0.85, ca)
            ssa = math.copysign(abs(sa) ** 0.85, sa)
            fold = 0.0028 * math.sin(jy * 34.0 + a * 3.0) * math.exp(-((jy - 1.02) / 0.14) ** 2)
            back_vent = -0.0042 * math.exp(-((a - math.pi) / 0.10) ** 2) if jy < 0.96 else 0.0
            rx = fx if ca > 0.0 else bx
            ring.append((cx + sca * (rx + fold + back_vent), jy, ssa * (hw + fold * 0.5)))
        j_rings.append(ring)

    _add_loft_bm(bm, j_rings, mat_idx=idx_tweed, closed_u=False, uv_layer=uv, u_range=(0.0, 2.2), v_range=(0.0, 1.8))
    hem_out = j_rings[0]
    hem_in = [(p[0] * 0.92, p[1] + 0.014, p[2] * 0.92) for p in hem_out]
    _add_loft_bm(bm, [hem_out, hem_in], mat_idx=idx_tweed, closed_u=False, uv_layer=uv, u_range=(0.0, 2.0), v_range=(0.0, 0.12))

    # 2. TRUE FLAT TAILORED NOTCHED LAPELS & FLAT FOLDED COLLAR (continuous join, zero blunt tips!)
    for side in (-1.0, 1.0):
        l_ys     = [1.035, 1.115, 1.200, 1.285, 1.345, 1.365, 1.405, 1.442, 1.464]
        l_ang_in = [6.0,   13.5,  21.0,  27.5,  32.5,  34.5,  38.5,  42.0,  46.0]
        # Crisp notched lapel peak at y=1.345, notch at y=1.365, smoothly tapering into collar at y=1.464
        l_ang_w  = [6.0,   15.0,  24.0,  29.0,  31.0,  18.5,  17.5,  13.5,  9.0]
        in_pts, out_pts = [], []
        for idx_l, (yv, ain, aw) in enumerate(zip(l_ys, l_ang_in, l_ang_w)):
            a_i = side * math.radians(ain)
            a_o = side * math.radians(ain + aw)
            if idx_l == len(l_ys) - 1:
                in_pts.append((-0.012 + math.cos(a_i) * 0.060, 1.468, math.sin(a_i) * 0.062))
                out_pts.append((-0.012 + math.cos(a_o) * 0.078, 1.444, math.sin(a_o) * 0.080))
            else:
                in_pts.append(_jacket_surface_pt(yv, a_i, 1.016))
                out_pts.append(_jacket_surface_pt(yv, a_o, 1.028))
        _add_flat_ribbon(bm, in_pts, out_pts, thick=0.0052, mat_idx=idx_tweed, uv_layer=uv, uv_tile=(0.35, 1.2))

    # Flat folded back collar hugging the shirt collar cleanly and meeting the lapels with zero gap
    c_in, c_out = [], []
    for i in range(15):
        a = math.radians(44.0 + i * (272.0 / 14.0))
        p_top = (-0.012 + math.cos(a) * 0.060, 1.470, math.sin(a) * 0.062)
        p_fold = (-0.012 + math.cos(a) * 0.078, 1.440, math.sin(a) * 0.080)
        c_in.append(p_top)
        c_out.append(p_fold)
    _add_flat_ribbon(bm, c_in, c_out, thick=0.0052, mat_idx=idx_tweed, uv_layer=uv, uv_tile=(0.25, 0.9))

    # Pockets, pocket square & horn buttons
    for side in (-1.0, 1.0):
        _append_box(bm, (0.082, 0.040, 0.012), (0.070, 0.915, side * 0.156), mat_idx=idx_tweed,
                    rot_deg=(0, side * 26.0, -5.0), bevel=0.004, segs=2, uv_layer=uv, uv_scale=2.2)
    _append_box(bm, (0.064, 0.018, 0.010), (0.104, 1.248, 0.114), mat_idx=idx_tweed,
                rot_deg=(0, 32.0, -4.0), bevel=0.003, segs=1, uv_layer=uv, uv_scale=2.2)
    _append_box(bm, (0.036, 0.012, 0.005), (0.106, 1.260, 0.114), mat_idx=idx_pocket_sq,
                rot_deg=(0, 32.0, 6.0), bevel=0.002, segs=1, uv_layer=uv)
    for by in (1.030, 0.948):
        _append_uv_sphere(bm, 0.0095, (0.125, by, 0.005), mat_idx=idx_button, u_segs=8, v_segs=6,
                          scale=(0.45, 1.0, 1.0), uv_layer=uv)

    # 3. Waistcoat, Watch Chain, Shirt Collar & Knotted Burgundy Tie
    v_rings = []
    for vy, fx, bx, hw, cx in [(0.91, 0.112, 0.104, 0.146, 0.002), (1.02, 0.113, 0.105, 0.146, 0.005),
                               (1.14, 0.122, 0.108, 0.154, 0.007), (1.26, 0.123, 0.110, 0.158, 0.005),
                               (1.365, 0.098, 0.102, 0.140, -0.003), (1.430, 0.064, 0.070, 0.084, -0.010)]:
        ring = [(cx + math.cos(math.tau * s / 22) * (fx if math.cos(math.tau * s / 22) > 0 else bx),
                 vy, math.sin(math.tau * s / 22) * hw) for s in range(22)]
        v_rings.append(ring)
    _add_loft_bm(bm, v_rings, mat_idx=idx_vest, cap_start=True, cap_end=True, uv_layer=uv, u_range=(0.0, 1.6), v_range=(0.0, 1.2))
    for by in (1.22, 1.15, 1.08, 1.01):
        _append_uv_sphere(bm, 0.006, (0.124, by, 0.0), mat_idx=idx_button, u_segs=8, v_segs=6, scale=(0.5, 1.0, 1.0), uv_layer=uv)
    _add_tube_bm(bm, [(0.121, 1.065, 0.004), (0.120, 1.034, 0.044), (0.112, 1.030, 0.082), (0.096, 1.046, 0.110)],
                 0.0024, segs=6, mat_idx=idx_brass, uv_layer=uv)

    sh_rings = []
    for sy, fx, hw, cx in [(1.24, 0.124, 0.066, 0.004), (1.35, 0.104, 0.064, -0.003),
                           (1.425, 0.068, 0.058, -0.011), (1.468, 0.056, 0.056, -0.014)]:
        sh_rings.append([(cx + math.cos(math.tau * s / 16) * fx, sy, math.sin(math.tau * s / 16) * hw) for s in range(16)])
    _add_loft_bm(bm, sh_rings, mat_idx=idx_shirt, cap_start=True, cap_end=True, uv_layer=uv)
    for side in (-1.0, 1.0):
        _add_flat_ribbon(
            bm,
            [(0.042, 1.468, side * 0.016), (0.056, 1.454, side * 0.030), (0.064, 1.434, side * 0.036)],
            [(0.044, 1.448, side * 0.014), (0.060, 1.430, side * 0.026), (0.072, 1.412, side * 0.034)],
            thick=0.0035, mat_idx=idx_shirt, uv_layer=uv
        )
    _append_uv_sphere(bm, 0.014, (0.061, 1.434, 0.0), mat_idx=idx_tie, u_segs=8, v_segs=6, scale=(0.75, 1.10, 0.90), uv_layer=uv)
    _add_tube_bm(bm, [(0.064, 1.424, 0.0), (0.094, 1.372, 0.0), (0.116, 1.310, 0.0), (0.125, 1.245, 0.0)],
                 [(0.006, 0.013), (0.006, 0.017), (0.005, 0.022), (0.004, 0.024)], segs=8, mat_idx=idx_tie, uv_layer=uv)

    return _make_obj("Dyer_Torso", bm, mat_list, subd_levels=1, smooth=True)


def build_arm_part(side, name, mat_list, idx_tweed, idx_shirt, idx_skin, idx_button):
    """Builds one seamless sloped sleeve + cuff + 5-fingered hand. Separated cleanly per arm so skinning
    has ZERO seam confusion with the torso jacket!"""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Sleeve head tapers smoothly INSIDE the tailored jacket shoulder (zero protruding shoulder cap shelf!)
    sl_spec = [
        (-0.005, 1.384, side * 0.112, 0.032, 0.024),  # deep inside torso shoulder (zero external cap!)
        (-0.005, 1.366, side * 0.148, 0.050, 0.038),  # flush inside jacket deltoid curve
        (-0.006, 1.326, side * 0.174, 0.053, 0.044),  # smooth deltoid transition
        (-0.008, 1.272, side * 0.186, 0.052, 0.046),  # upper bicep
        (-0.010, 1.205, side * 0.193, 0.050, 0.046),  # mid upper arm
        (-0.012, 1.132, side * 0.195, 0.049, 0.045),  # above elbow
        (-0.010, 1.075, side * 0.195, 0.049, 0.044),  # elbow joint
        ( 0.000, 1.015, side * 0.194, 0.047, 0.043),  # upper forearm
        ( 0.012, 0.945, side * 0.192, 0.044, 0.041),  # mid forearm
        ( 0.022, 0.880, side * 0.190, 0.042, 0.039),  # lower forearm
        ( 0.028, 0.832, side * 0.188, 0.040, 0.038),  # tweed cuff
    ]
    sl_rings = []
    for idx_r, (sx, sy, sz, rx, rz) in enumerate(sl_spec):
        ring = []
        for s in range(16):
            a = math.tau * s / 16
            crease = 0.0024 * math.sin(a * 3.0 + idx_r * 1.1) if idx_r in (4, 5, 6) else 0.0
            ring.append((sx + math.cos(a) * (rx + crease), sy, sz + math.sin(a) * (rz + crease)))
        sl_rings.append(ring)
    _add_loft_bm(bm, sl_rings, mat_idx=idx_tweed, cap_start=True, cap_end=True, uv_layer=uv, u_range=(0.0, 1.0), v_range=(0.0, 1.6))

    for bi in range(2):
        _append_uv_sphere(bm, 0.0048, (0.022 - bi * 0.004, 0.848 + bi * 0.018, side * 0.226),
                          mat_idx=idx_button, u_segs=6, v_segs=5, uv_layer=uv)

    _add_tube_bm(bm, [(0.027, 0.842, side * 0.188), (0.030, 0.816, side * 0.188)],
                 [(0.034, 0.030), (0.033, 0.029)], segs=12, mat_idx=idx_shirt, uv_layer=uv)

    # Sculpted Hand with 5 Articulated Fingers
    wx, wy, wz = 0.031, 0.812, side * 0.187
    palm_rows = [
        (wx,         wy,         wz,                0.027, 0.020),
        (wx + 0.004, wy - 0.024, wz - side * 0.002, 0.035, 0.017),
        (wx + 0.008, wy - 0.056, wz - side * 0.004, 0.040, 0.015),
        (wx + 0.009, wy - 0.082, wz - side * 0.006, 0.039, 0.013),
    ]
    palm_rings = [[(px + math.cos(math.tau * s / 14) * rx, py, pz + math.sin(math.tau * s / 14) * rz) for s in range(14)]
                  for (px, py, pz, rx, rz) in palm_rows]
    _add_loft_bm(bm, palm_rings, mat_idx=idx_skin, cap_start=True, cap_end=True, uv_layer=uv, u_range=(0.30, 0.40), v_range=(0.45, 0.55))

    finger_specs = [(+0.029, 0.072, 0.0085), (+0.010, 0.080, 0.0088), (-0.010, 0.074, 0.0082), (-0.027, 0.058, 0.0072)]
    for fi, (fx_off, flen, frad) in enumerate(finger_specs):
        curl_in = -side * (0.010 + fi * 0.003)
        f_pts = [
            (wx + 0.009 + fx_off, wy - 0.080,               wz - side * 0.006),
            (wx + 0.011 + fx_off, wy - 0.080 - flen * 0.42, wz - side * 0.006 + curl_in * 0.45),
            (wx + 0.009 + fx_off, wy - 0.080 - flen * 0.78, wz - side * 0.006 + curl_in * 1.05),
            (wx + 0.005 + fx_off, wy - 0.080 - flen * 1.00, wz - side * 0.006 + curl_in * 1.55),
        ]
        _add_tube_bm(bm, f_pts, [frad * 1.05, frad * 0.94, frad * 0.82, frad * 0.64], segs=7,
                     mat_idx=idx_skin, uv_layer=uv, uv_tile=(0.06, 0.06))
        _append_uv_sphere(bm, frad * 1.04, f_pts[0], mat_idx=idx_skin, u_segs=6, v_segs=5, uv_layer=uv)

    th_pts = [
        (wx + 0.025, wy - 0.032, wz - side * 0.006),
        (wx + 0.043, wy - 0.056, wz - side * 0.014),
        (wx + 0.049, wy - 0.082, wz - side * 0.022),
        (wx + 0.045, wy - 0.100, wz - side * 0.026),
    ]
    _add_tube_bm(bm, th_pts, [0.012, 0.0105, 0.0090, 0.0072], segs=7, mat_idx=idx_skin, uv_layer=uv, uv_tile=(0.06, 0.06))

    return _make_obj(name, bm, mat_list, subd_levels=1, smooth=True)


def build_legs_part(mat_list, idx_flannel, idx_shoe, idx_sole):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    pel_rings = [[(cx + math.cos(math.tau * s / 18) * rx, py, math.sin(math.tau * s / 18) * rz) for s in range(18)]
                 for py, rx, rz, cx in [(0.78, 0.116, 0.162, -0.004), (0.86, 0.120, 0.165, -0.002), (0.96, 0.116, 0.156, 0.002)]]
    _add_loft_bm(bm, pel_rings, mat_idx=idx_flannel, cap_start=True, cap_end=True, uv_layer=uv, u_range=(0.0, 1.4), v_range=(0.0, 0.6))

    for side in (-1.0, 1.0):
        lz = side * 0.092
        leg_spec = [
            (0.000, 0.915, lz, 0.094, 0.082),
            (0.002, 0.815, lz, 0.088, 0.078),
            (0.004, 0.700, lz, 0.080, 0.074),
            (0.005, 0.585, lz, 0.074, 0.068),
            (0.007, 0.535, lz, 0.073, 0.067),
            (0.008, 0.490, lz, 0.072, 0.066),
            (0.005, 0.445, lz, 0.070, 0.065),
            (0.002, 0.395, lz, 0.068, 0.064),
            (-0.002, 0.285, lz, 0.065, 0.062),
            (-0.002, 0.175, lz, 0.061, 0.058),
            (0.002, 0.095, lz, 0.062, 0.059),
            (0.004, 0.070, lz, 0.064, 0.060),
        ]
        leg_rings = []
        for idx_l, (lx, ly, lzc, rx, rz) in enumerate(leg_spec):
            ring = []
            for s in range(16):
                a = math.tau * s / 16
                ca, sa = math.cos(a), math.sin(a)
                crease_p = 0.0040 * (abs(ca) ** 5.0)
                ring.append((lx + ca * (rx + crease_p), ly, lzc + sa * rz))
            leg_rings.append(ring)
        _add_loft_bm(bm, leg_rings, mat_idx=idx_flannel, cap_start=True, cap_end=True, uv_layer=uv, u_range=(0.0, 1.0), v_range=(0.0, 2.0))

        shoe_rings = [
            [(-0.062, max(0.015, 0.024 + math.sin(math.tau * s / 14) * 0.018 + 0.018), lz + math.cos(math.tau * s / 14) * 0.036) for s in range(14)],
            [(-0.042, max(0.015, 0.048 + math.sin(math.tau * s / 14) * 0.036), lz + math.cos(math.tau * s / 14) * 0.044) for s in range(14)],
            [( 0.005, max(0.015, 0.056 + math.sin(math.tau * s / 14) * 0.042), lz + math.cos(math.tau * s / 14) * 0.048) for s in range(14)],
            [( 0.058, max(0.015, 0.046 + math.sin(math.tau * s / 14) * 0.032), lz + math.cos(math.tau * s / 14) * 0.049) for s in range(14)],
            [( 0.118, max(0.015, 0.035 + math.sin(math.tau * s / 14) * 0.022), lz + math.cos(math.tau * s / 14) * 0.044) for s in range(14)],
            [( 0.162, max(0.015, 0.028 + math.sin(math.tau * s / 14) * 0.015), lz + math.cos(math.tau * s / 14) * 0.032) for s in range(14)],
            [( 0.178, max(0.015, 0.024 + math.sin(math.tau * s / 14) * 0.008), lz + math.cos(math.tau * s / 14) * 0.016) for s in range(14)],
        ]
        _add_loft_bm(bm, shoe_rings, mat_idx=idx_shoe, cap_start=True, cap_end=True, uv_layer=uv)
        _append_box(bm, (0.070, 0.020, 0.080), (-0.028, 0.010, lz), mat_idx=idx_sole, bevel=0.004, segs=2, uv_layer=uv)
        _append_box(bm, (0.234, 0.015, 0.092), ( 0.062, 0.0095, lz), mat_idx=idx_sole, bevel=0.004, segs=2, uv_layer=uv)
        for li in range(3):
            lx = 0.042 + li * 0.016
            ly = 0.076 - li * 0.007
            _add_tube_bm(bm, [(lx, ly, lz - 0.018), (lx + 0.002, ly + 0.004, lz), (lx, ly, lz + 0.018)], 0.0026, segs=6, mat_idx=idx_sole, uv_layer=uv)

    return _make_obj("Dyer_Legs", bm, mat_list, subd_levels=1, smooth=True)


def build_satchel_part(mat_list, idx_leather, idx_brass):
    """Builds Dyer's worn leather field satchel + FLAT body-hugging leather cross-body strap
    computed directly on _jacket_surface_pt so it NEVER sticks out like a broomstick!"""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Flat cross-body strap conforming snugly along front & back of the tweed jacket from right shoulder to left hip!
    f_in, f_out, b_in, b_out = [], [], [], []
    strap_samples = [
        (1.418, -68.0),
        (1.360, -48.0),
        (1.275, -24.0),
        (1.180,  +4.0),
        (1.080, +32.0),
        (0.980, +58.0),
        (0.885, +78.0),
        (0.825, +88.0),
    ]
    for yv, ang_deg in strap_samples:
        a1 = math.radians(ang_deg - 6.5)
        a2 = math.radians(ang_deg + 6.5)
        f_in.append(_jacket_surface_pt(yv, a1, 1.035))
        f_out.append(_jacket_surface_pt(yv, a2, 1.035))
        # Mirror across back of torso
        ba1 = math.radians(-180.0 - ang_deg - 6.5)
        ba2 = math.radians(-180.0 - ang_deg + 6.5)
        b_in.append(_jacket_surface_pt(yv, ba1, 1.035))
        b_out.append(_jacket_surface_pt(yv, ba2, 1.035))
    _add_flat_ribbon(bm, f_in, f_out, thick=0.0055, mat_idx=idx_leather, uv_layer=uv, uv_tile=(0.4, 2.2))
    _add_flat_ribbon(bm, b_in, b_out, thick=0.0055, mat_idx=idx_leather, uv_layer=uv, uv_tile=(0.4, 2.2))

    # Brass chest buckle riding flush on the front strap
    bp = _jacket_surface_pt(1.225, math.radians(-10.0), 1.055)
    _append_box(bm, (0.010, 0.028, 0.036), bp, mat_idx=idx_brass, rot_deg=(28.0, 10.0, 0.0), bevel=0.002, segs=1, uv_layer=uv)

    # Gusseted worn chestnut leather satchel tucked naturally at left hip (z = +0.202)
    sc = (-0.012, 0.770, 0.204)
    _append_box(bm, (0.245, 0.200, 0.078), sc, mat_idx=idx_leather, rot_deg=(-3.0, 3.0, 2.0), bevel=0.016, segs=2, uv_layer=uv, uv_scale=2.2)
    _append_box(bm, (0.252, 0.122, 0.086), (sc[0], sc[1] + 0.046, sc[2] + 0.003), mat_idx=idx_leather, rot_deg=(-3.0, 3.0, 2.0), bevel=0.014, segs=2, uv_layer=uv, uv_scale=2.2)
    for bx_off in (-0.068, 0.068):
        _append_box(bm, (0.022, 0.175, 0.010), (sc[0] + bx_off, sc[1] + 0.008, sc[2] + 0.044), mat_idx=idx_leather, rot_deg=(-3.0, 3.0, 2.0), bevel=0.002, segs=1, uv_layer=uv)
        _append_box(bm, (0.028, 0.024, 0.013), (sc[0] + bx_off, sc[1] - 0.028, sc[2] + 0.047), mat_idx=idx_brass, rot_deg=(-3.0, 3.0, 2.0), bevel=0.002, segs=1, uv_layer=uv)
    for bx_off in (-0.122, 0.122):
        _append_uv_sphere(bm, 0.012, (sc[0] + bx_off, sc[1] + 0.078, sc[2]), mat_idx=idx_brass, u_segs=8, v_segs=6, scale=(0.6, 1.0, 1.0), uv_layer=uv)

    return _make_obj("Dyer_Satchel", bm, mat_list, subd_levels=1, smooth=True)


# ---------------------------------------------------------------------------
# Armature + Clean Per-Part Continuous Skinning
# ---------------------------------------------------------------------------
BONE_DEFS = [
    ("Root",        None,          (0.000, 0.000,  0.000), (0.000, 0.220,  0.000)),
    ("Pelvis",      "Root",        (0.000, 0.940,  0.000), (0.000, 1.075,  0.000)),
    ("Spine",       "Pelvis",      (0.000, 1.075,  0.000), (0.004, 1.245,  0.000)),
    ("Chest",       "Spine",       (0.004, 1.245,  0.000), (-0.004, 1.430, 0.000)),
    ("Neck",        "Chest",       (-0.004, 1.430, 0.000), (-0.004, 1.530, 0.000)),
    ("Head",        "Neck",        (-0.004, 1.530, 0.000), (-0.004, 1.760, 0.000)),

    ("Clavicle.L",  "Chest",       (0.000, 1.375,  0.035), (-0.005, 1.348,  0.172)),
    ("UpperArm.L",  "Clavicle.L",  (-0.005, 1.348, 0.172), (-0.010, 1.075,  0.196)),
    ("Forearm.L",   "UpperArm.L",  (-0.010, 1.075, 0.196), ( 0.031, 0.812,  0.187)),
    ("Hand.L",      "Forearm.L",   ( 0.031, 0.812, 0.187), ( 0.038, 0.720,  0.181)),
    ("Fingers.L",   "Hand.L",      ( 0.038, 0.720, 0.181), ( 0.036, 0.650,  0.170)),

    ("Clavicle.R",  "Chest",       (0.000, 1.375, -0.035), (-0.005, 1.348, -0.172)),
    ("UpperArm.R",  "Clavicle.R",  (-0.005, 1.348,-0.172), (-0.010, 1.075, -0.196)),
    ("Forearm.R",   "UpperArm.R",  (-0.010, 1.075,-0.196), ( 0.031, 0.812, -0.187)),
    ("Hand.R",      "Forearm.R",   ( 0.031, 0.812,-0.187), ( 0.038, 0.720, -0.181)),
    ("Fingers.R",   "Hand.R",      ( 0.038, 0.720,-0.181), ( 0.036, 0.650, -0.170)),

    ("Thigh.L",     "Pelvis",      (0.000, 0.915,  0.092), ( 0.006, 0.490,  0.092)),
    ("Shin.L",      "Thigh.L",     (0.006, 0.490,  0.092), ( 0.000, 0.078,  0.092)),
    ("Foot.L",      "Shin.L",      (0.000, 0.078,  0.092), ( 0.118, 0.024,  0.092)),
    ("Toe.L",       "Foot.L",      (0.118, 0.024,  0.092), ( 0.180, 0.022,  0.092)),

    ("Thigh.R",     "Pelvis",      (0.000, 0.915, -0.092), ( 0.006, 0.490, -0.092)),
    ("Shin.R",      "Thigh.R",     (0.006, 0.490, -0.092), ( 0.000, 0.078, -0.092)),
    ("Foot.R",      "Shin.R",      (0.000, 0.078, -0.092), ( 0.118, 0.024, -0.092)),
    ("Toe.R",       "Foot.R",      (0.118, 0.024, -0.092), ( 0.180, 0.022, -0.092)),

    ("CoatTail.L",  "Pelvis",      (0.000, 0.920,  0.145), ( 0.000, 0.755,  0.170)),
    ("CoatTail.R",  "Pelvis",      (0.000, 0.920, -0.145), ( 0.000, 0.755, -0.170)),
    ("Satchel",     "Pelvis",      (-0.012, 0.870, 0.198), (-0.012, 0.680,  0.206)),
]


def build_armature():
    arm_data = bpy.data.armatures.new("DyerRpgArmature")
    arm_obj = bpy.data.objects.new("DyerRpgRig", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    ebones = {}
    for name, parent, head_g, tail_g in BONE_DEFS:
        eb = arm_data.edit_bones.new(name)
        eb.head = G(*head_g)
        eb.tail = G(*tail_g)
        eb.align_roll(Vector((1.0, 0.0, 0.0)))
        if parent is not None:
            eb.parent = ebones[parent]
            if (eb.head - ebones[parent].tail).length < 0.002:
                eb.use_connect = True
        ebones[name] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def _smoothstep(e0, e1, x):
    if abs(e1 - e0) < 1e-6:
        return 1.0 if x >= e1 else 0.0
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def skin_part(obj, arm_obj, role):
    """Smooth, continuous, role-specific vertex skinning (ZERO sleeve/torso seam kinks!)."""
    obj.parent = arm_obj
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj
    vgroups = {name: obj.vertex_groups.new(name=name) for name, _, _, _ in BONE_DEFS}

    for v in obj.data.vertices:
        gp = G_to_game(v.co)
        x, y, z = gp.x, gp.y, gp.z
        w = {}
        if role == "head":
            if y < 1.455:
                t_n = _smoothstep(1.422, 1.458, y)
                w["Chest"] = 1.0 - t_n
                w["Neck"] = t_n
            elif y < 1.532:
                t_h = _smoothstep(1.472, 1.530, y)
                w["Neck"] = 1.0 - t_h
                w["Head"] = t_h
            else:
                w["Head"] = 1.0
        elif role == "torso":
            if y >= 1.425:
                t_n = _smoothstep(1.425, 1.468, y)
                w["Chest"] = 1.0 - t_n
                w["Neck"] = t_n
            elif y >= 1.185:
                t_c = _smoothstep(1.165, 1.280, y)
                w["Spine"] = 1.0 - t_c
                w["Chest"] = t_c
            elif y >= 0.995:
                t_s = _smoothstep(0.990, 1.125, y)
                w["Pelvis"] = 1.0 - t_s
                w["Spine"] = t_s
            else:
                t_hem = _smoothstep(0.985, 0.765, y)
                t_lr = _smoothstep(-0.04, 0.04, z)
                w["Pelvis"] = 1.0 - t_hem * 0.76
                w["CoatTail.L"] = t_hem * 0.46 * t_lr
                w["CoatTail.R"] = t_hem * 0.46 * (1.0 - t_lr)
                w["Thigh.L"] = t_hem * 0.30 * t_lr
                w["Thigh.R"] = t_hem * 0.30 * (1.0 - t_lr)
        elif role in ("arm_l", "arm_r"):
            s = "L" if role == "arm_l" else "R"
            az = abs(z)
            # C1-continuous shoulder-to-bicep-to-forearm-to-hand-to-fingers blending (ZERO step cliff!)
            t_arm = _smoothstep(1.388, 1.255, y)
            t_clav = (1.0 - t_arm) * _smoothstep(0.110, 0.168, az)
            w_chest = max(0.0, 1.0 - t_arm - t_clav)
            t_el = _smoothstep(1.125, 1.025, y)
            t_wr = _smoothstep(0.838, 0.786, y)
            t_fg = _smoothstep(0.752, 0.712, y)

            w_upper = t_arm * (1.0 - t_el)
            w_fore  = t_arm * t_el * (1.0 - t_wr)
            w_hand  = t_arm * t_el * t_wr * (1.0 - t_fg)
            w_fing  = t_arm * t_el * t_wr * t_fg

            w["Chest"] = w_chest
            w["Clavicle." + s] = t_clav
            w["UpperArm." + s] = w_upper
            w["Forearm." + s] = w_fore
            w["Hand." + s] = w_hand
            w["Fingers." + s] = w_fing
        elif role == "legs":
            s = "L" if z >= 0.0 else "R"
            if y >= 0.855:
                t_p = _smoothstep(0.855, 0.935, y)
                t_lr = _smoothstep(-0.025, 0.025, z)
                w["Pelvis"] = t_p
                w["Thigh.L"] = (1.0 - t_p) * t_lr
                w["Thigh.R"] = (1.0 - t_p) * (1.0 - t_lr)
            elif y >= 0.445:
                t_k = _smoothstep(0.535, 0.445, y)
                w["Thigh." + s] = 1.0 - t_k
                w["Shin." + s] = t_k
            elif y >= 0.055:
                t_a = _smoothstep(0.115, 0.055, y)
                w["Shin." + s] = 1.0 - t_a
                w["Foot." + s] = t_a
            else:
                t_toe = _smoothstep(0.095, 0.138, x)
                w["Foot." + s] = 1.0 - t_toe
                w["Toe." + s] = t_toe
        elif role == "satchel":
            if y >= 0.915:
                t_c = _smoothstep(1.02, 1.24, y)
                w["Chest"] = t_c
                w["Spine"] = 1.0 - t_c
            else:
                t_s = _smoothstep(0.915, 0.845, y)
                w["Satchel"] = 0.76 * t_s + 0.24
                w["Pelvis"] = 1.0 - w["Satchel"]

        items = sorted([(k, val) for k, val in w.items() if val > 1e-4], key=lambda kv: -kv[1])[:4]
        tot = sum(val for _, val in items)
        if tot <= 1e-6:
            items = [("Pelvis", 1.0)]
            tot = 1.0
        for bname, val in items:
            vgroups[bname].add([v.index], val / tot, "REPLACE")


# ---------------------------------------------------------------------------
# Procedural Skeletal Animations (idle, walk, listen, talk, examine)
# ---------------------------------------------------------------------------
def _set_bone_game_rot(pb, rx_deg=0.0, ry_deg=0.0, rz_deg=0.0, loc_game=None):
    mx = Matrix.Rotation(math.radians(rx_deg), 3, Vector((1, 0, 0)))
    my = Matrix.Rotation(math.radians(ry_deg), 3, Vector((0, 0, 1)))
    mz = Matrix.Rotation(math.radians(rz_deg), 3, Vector((0, -1, 0)))
    r_bl = my @ mx @ mz
    b_mat = pb.bone.matrix_local.to_3x3()
    r_local = b_mat.inverted() @ r_bl @ b_mat
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = r_local.to_quaternion()
    pb.location = (b_mat.inverted() @ G(*loc_game)) if loc_game is not None else Vector((0.0, 0.0, 0.0))


def _bake_action(arm_obj, name, n_frames, pose_fn):
    act = bpy.data.actions.new(name=name)
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = act
    for f in range(n_frames + 1):
        t = float(f) / float(n_frames)
        for pb in arm_obj.pose.bones:
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
            pb.location = (0.0, 0.0, 0.0)
        pose_fn(arm_obj.pose.bones, t)
        frame_num = f + 1
        for pb in arm_obj.pose.bones:
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame_num)
            if pb.name in ("Root", "Pelvis"):
                pb.keyframe_insert(data_path="location", frame=frame_num)
    for fcu in act.fcurves:
        for kp in fcu.keyframe_points:
            kp.interpolation = "LINEAR"
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 1, act)
    strip.name = name
    arm_obj.animation_data.action = None
    return act


def build_animations(arm_obj):
    def pose_idle(pb, t):
        ph = t * math.tau
        breath = math.sin(ph)
        shift = math.sin(ph * 0.5)
        _set_bone_game_rot(pb["Pelvis"], rx_deg=1.8 + shift * 0.7, ry_deg=-2.8 + shift * 1.0, rz_deg=-0.8,
                           loc_game=(0.0, -0.007 + breath * 0.002, -0.010 + shift * 0.004))
        _set_bone_game_rot(pb["Spine"], rx_deg=-1.5 - shift * 0.5, ry_deg=2.2, rz_deg=-2.0 + breath * 0.8)
        _set_bone_game_rot(pb["Chest"], rx_deg=-0.6, ry_deg=1.2, rz_deg=-1.6 + breath * 1.4)
        _set_bone_game_rot(pb["Neck"], rz_deg=2.2 - breath * 0.5)
        _set_bone_game_rot(pb["Head"], rx_deg=1.2 + math.sin(ph + 0.8) * 0.9,
                           ry_deg=math.sin(ph) * 2.5, rz_deg=1.4 + math.sin(ph * 2.0) * 0.6)
        _set_bone_game_rot(pb["Clavicle.L"], rx_deg=-2.0 + breath * 1.0)
        _set_bone_game_rot(pb["Clavicle.R"], rx_deg=2.0 - breath * 1.0)
        _set_bone_game_rot(pb["UpperArm.L"], rx_deg=2.5, rz_deg=-2.5 + breath * 0.7)
        _set_bone_game_rot(pb["Forearm.L"], rz_deg=12.5 + breath * 1.0)
        _set_bone_game_rot(pb["Hand.L"], rx_deg=-3.0, rz_deg=3.0)
        _set_bone_game_rot(pb["Fingers.L"], rx_deg=-12.0)
        _set_bone_game_rot(pb["UpperArm.R"], rx_deg=-2.5, rz_deg=2.0 - breath * 0.7)
        _set_bone_game_rot(pb["Forearm.R"], rz_deg=10.0 - breath * 0.7)
        _set_bone_game_rot(pb["Hand.R"], rx_deg=3.0, rz_deg=2.0)
        _set_bone_game_rot(pb["Fingers.R"], rx_deg=10.0)
        _set_bone_game_rot(pb["Thigh.R"], rx_deg=-1.0, rz_deg=-2.5)
        _set_bone_game_rot(pb["Shin.R"], rz_deg=2.0)
        _set_bone_game_rot(pb["Thigh.L"], rx_deg=1.5, ry_deg=3.5, rz_deg=6.0)
        _set_bone_game_rot(pb["Shin.L"], rz_deg=-8.5)
        _set_bone_game_rot(pb["Foot.L"], rz_deg=2.5)
        _set_bone_game_rot(pb["Satchel"], rx_deg=0.8 + shift * 0.8, rz_deg=-1.0)

    def pose_walk(pb, t):
        ph = t * math.tau
        c = math.cos(ph)
        dbl = math.cos(2.0 * ph)
        pel_y = -0.024 + dbl * 0.018
        _set_bone_game_rot(pb["Pelvis"], rx_deg=c * 2.8, ry_deg=c * 6.5, rz_deg=-4.5,
                           loc_game=(0.0, pel_y, -c * 0.015))
        _set_bone_game_rot(pb["Spine"], rx_deg=-c * 1.8, ry_deg=-c * 4.5, rz_deg=-2.5)
        _set_bone_game_rot(pb["Chest"], rx_deg=-c * 1.2, ry_deg=-c * 5.5, rz_deg=-1.5)
        _set_bone_game_rot(pb["Neck"], ry_deg=c * 2.5, rz_deg=4.0)
        _set_bone_game_rot(pb["Head"], ry_deg=c * 1.5, rz_deg=2.8 - dbl * 0.8)
        arm_amp = 23.0
        _set_bone_game_rot(pb["Clavicle.L"], rx_deg=-1.5, ry_deg=-c * 2.5)
        _set_bone_game_rot(pb["Clavicle.R"], rx_deg=1.5, ry_deg=-c * 2.5)
        _set_bone_game_rot(pb["UpperArm.L"], rx_deg=2.5, rz_deg=-c * arm_amp)
        _set_bone_game_rot(pb["Forearm.L"], rz_deg=14.0 + max(0.0, -c) * 18.0)
        _set_bone_game_rot(pb["Hand.L"], rx_deg=-3.0, rz_deg=4.0)
        _set_bone_game_rot(pb["Fingers.L"], rx_deg=-14.0)
        _set_bone_game_rot(pb["UpperArm.R"], rx_deg=-2.5, rz_deg=c * arm_amp)
        _set_bone_game_rot(pb["Forearm.R"], rz_deg=14.0 + max(0.0, c) * 18.0)
        _set_bone_game_rot(pb["Hand.R"], rx_deg=3.0, rz_deg=4.0)
        _set_bone_game_rot(pb["Fingers.R"], rx_deg=14.0)

        def leg_angles(phase_rad):
            cp = math.cos(phase_rad)
            sp = math.sin(phase_rad)
            thigh = cp * 26.0 + 1.5
            swing_bend = (max(0.0, -sp) ** 1.15) * 48.0
            stance_cushion = max(0.0, cp) * 7.5
            knee = -(swing_bend + stance_cushion)
            foot = cp * 10.0 - max(0.0, -cp) * 13.0 + max(0.0, -sp) * 15.0
            toe = max(0.0, -cp) * 18.0
            return thigh, knee, foot, toe

        th_l, kn_l, ft_l, to_l = leg_angles(ph)
        th_r, kn_r, ft_r, to_r = leg_angles(ph + math.pi)
        _set_bone_game_rot(pb["Thigh.L"], rz_deg=th_l)
        _set_bone_game_rot(pb["Shin.L"], rz_deg=kn_l)
        _set_bone_game_rot(pb["Foot.L"], rz_deg=ft_l)
        _set_bone_game_rot(pb["Toe.L"], rz_deg=to_l)
        _set_bone_game_rot(pb["Thigh.R"], rz_deg=th_r)
        _set_bone_game_rot(pb["Shin.R"], rz_deg=kn_r)
        _set_bone_game_rot(pb["Foot.R"], rz_deg=ft_r)
        _set_bone_game_rot(pb["Toe.R"], rz_deg=to_r)
        _set_bone_game_rot(pb["CoatTail.L"], rz_deg=th_l * 0.36 - 3.0)
        _set_bone_game_rot(pb["CoatTail.R"], rz_deg=th_r * 0.36 - 3.0)
        _set_bone_game_rot(pb["Satchel"], rx_deg=2.2 + c * 2.8, rz_deg=-c * 7.5 - 2.0)

    def pose_listen(pb, t):
        ph = t * math.tau
        breath = math.sin(ph)
        nod = math.sin(ph * 2.0 - 0.6) * max(0.0, math.sin(ph))
        _set_bone_game_rot(pb["Pelvis"], rx_deg=1.8, ry_deg=-4.0, rz_deg=-0.5, loc_game=(0.0, -0.007 + breath * 0.002, -0.009))
        _set_bone_game_rot(pb["Spine"], rx_deg=-1.4, ry_deg=3.2, rz_deg=-1.4 + breath * 0.7)
        _set_bone_game_rot(pb["Chest"], rx_deg=-0.5, ry_deg=2.2, rz_deg=-1.0 + breath * 1.2)
        _set_bone_game_rot(pb["Neck"], rz_deg=1.8)
        _set_bone_game_rot(pb["Head"], rx_deg=3.5 + math.sin(ph) * 1.1, ry_deg=-2.0 + math.sin(ph * 0.5) * 1.5, rz_deg=-1.5 - nod * 4.5)
        _set_bone_game_rot(pb["Clavicle.L"], rx_deg=-1.8 + breath * 0.9)
        _set_bone_game_rot(pb["Clavicle.R"], rx_deg=1.8 - breath * 0.9)
        _set_bone_game_rot(pb["UpperArm.L"], rx_deg=4.0, rz_deg=5.5 + breath * 0.7)
        _set_bone_game_rot(pb["Forearm.L"], rx_deg=-6.0, rz_deg=26.0 + breath * 1.0)
        _set_bone_game_rot(pb["Hand.L"], rx_deg=-8.0, rz_deg=5.0)
        _set_bone_game_rot(pb["Fingers.L"], rx_deg=-16.0)
        _set_bone_game_rot(pb["UpperArm.R"], rx_deg=-2.5, rz_deg=3.0)
        _set_bone_game_rot(pb["Forearm.R"], rz_deg=14.0 + breath * 0.8)
        _set_bone_game_rot(pb["Hand.R"], rx_deg=4.0, rz_deg=3.0)
        _set_bone_game_rot(pb["Fingers.R"], rx_deg=12.0)
        _set_bone_game_rot(pb["Thigh.R"], rx_deg=-1.0, rz_deg=-2.0)
        _set_bone_game_rot(pb["Shin.R"], rz_deg=2.0)
        _set_bone_game_rot(pb["Thigh.L"], rx_deg=1.5, ry_deg=4.0, rz_deg=5.8)
        _set_bone_game_rot(pb["Shin.L"], rz_deg=-8.2)
        _set_bone_game_rot(pb["Foot.L"], rz_deg=2.4)

    def pose_talk(pb, t):
        ph = t * math.tau
        g1 = math.sin(ph)
        g2 = math.sin(ph * 2.0 + 0.5)
        emph = 0.5 + 0.5 * math.sin(ph - 0.4)
        _set_bone_game_rot(pb["Pelvis"], rx_deg=1.4, ry_deg=-2.4 + g1 * 1.4, rz_deg=-1.4, loc_game=(0.005, -0.007, -0.006))
        _set_bone_game_rot(pb["Spine"], rx_deg=-1.0, ry_deg=2.0 + g1 * 2.0, rz_deg=-3.0 - emph * 1.6)
        _set_bone_game_rot(pb["Chest"], rx_deg=-0.5, ry_deg=1.4 + g1 * 2.6, rz_deg=-1.8 - emph * 1.4)
        _set_bone_game_rot(pb["Neck"], rz_deg=3.2)
        _set_bone_game_rot(pb["Head"], rx_deg=g1 * 2.6, ry_deg=g2 * 2.4, rz_deg=2.2 + g2 * 2.6)
        _set_bone_game_rot(pb["Clavicle.L"], rx_deg=-1.4 + emph * 1.0)
        _set_bone_game_rot(pb["Clavicle.R"], rx_deg=1.4 - emph * 1.5)
        _set_bone_game_rot(pb["UpperArm.R"], rx_deg=-6.0 - emph * 3.5, ry_deg=-5.0, rz_deg=15.0 + g1 * 8.5)
        _set_bone_game_rot(pb["Forearm.R"], rx_deg=10.0, ry_deg=12.0 + g2 * 7.0, rz_deg=46.0 + g2 * 13.0)
        _set_bone_game_rot(pb["Hand.R"], rx_deg=14.0 + g1 * 9.0, rz_deg=9.0 + g2 * 7.0)
        _set_bone_game_rot(pb["Fingers.R"], rx_deg=8.0 + g2 * 5.0)
        _set_bone_game_rot(pb["UpperArm.L"], rx_deg=4.0, rz_deg=6.5 - g1 * 4.0)
        _set_bone_game_rot(pb["Forearm.L"], rx_deg=-5.0, rz_deg=26.0 - g2 * 7.5)
        _set_bone_game_rot(pb["Hand.L"], rx_deg=-8.0, rz_deg=5.0)
        _set_bone_game_rot(pb["Fingers.L"], rx_deg=-12.0)
        _set_bone_game_rot(pb["Thigh.R"], rx_deg=-1.0, rz_deg=-2.4)
        _set_bone_game_rot(pb["Shin.R"], rz_deg=2.4)
        _set_bone_game_rot(pb["Thigh.L"], rx_deg=1.4, ry_deg=3.2, rz_deg=5.4)
        _set_bone_game_rot(pb["Shin.L"], rz_deg=-7.8)
        _set_bone_game_rot(pb["Foot.L"], rz_deg=2.4)

    def pose_examine(pb, t):
        if t < 0.35:
            reach = _smoothstep(0.0, 0.35, t)
        elif t < 0.70:
            reach = 1.0 - 0.05 * math.sin((t - 0.35) / 0.35 * math.pi)
        else:
            reach = 1.0 - _smoothstep(0.70, 1.0, t)
        _set_bone_game_rot(pb["Pelvis"], rx_deg=1.4, ry_deg=-5.5 * reach, rz_deg=-4.8 * reach, loc_game=(0.042 * reach, -0.020 * reach, -0.008))
        _set_bone_game_rot(pb["Spine"], ry_deg=3.8 * reach, rz_deg=-9.0 * reach)
        _set_bone_game_rot(pb["Chest"], ry_deg=5.5 * reach, rz_deg=-7.2 * reach)
        _set_bone_game_rot(pb["Neck"], rz_deg=7.5 * reach)
        _set_bone_game_rot(pb["Head"], rx_deg=2.2 * reach, ry_deg=-3.8 * reach, rz_deg=-4.8 * reach)
        _set_bone_game_rot(pb["Clavicle.R"], rx_deg=-1.8 * reach, ry_deg=7.5 * reach)
        _set_bone_game_rot(pb["UpperArm.R"], rx_deg=-5.5 * reach, ry_deg=-7.5 * reach, rz_deg=52.0 * reach)
        _set_bone_game_rot(pb["Forearm.R"], rx_deg=7.5 * reach, rz_deg=14.0 + 25.0 * reach)
        _set_bone_game_rot(pb["Hand.R"], rx_deg=7.5 * reach, rz_deg=11.0 * reach)
        _set_bone_game_rot(pb["Fingers.R"], rx_deg=6.0)
        _set_bone_game_rot(pb["UpperArm.L"], rx_deg=3.5, rz_deg=-9.5 * reach)
        _set_bone_game_rot(pb["Forearm.L"], rz_deg=15.0 + 9.5 * reach)
        _set_bone_game_rot(pb["Fingers.L"], rx_deg=-14.0)
        _set_bone_game_rot(pb["Thigh.L"], rz_deg=5.5 + 9.5 * reach)
        _set_bone_game_rot(pb["Shin.L"], rz_deg=-7.5 - 11.5 * reach)
        _set_bone_game_rot(pb["Foot.L"], rz_deg=2.0 + 2.8 * reach)
        _set_bone_game_rot(pb["Thigh.R"], rz_deg=-2.0 - 5.5 * reach)
        _set_bone_game_rot(pb["Shin.R"], rz_deg=2.0 + 3.8 * reach)
        _set_bone_game_rot(pb["Satchel"], rz_deg=-7.5 * reach)

    _bake_action(arm_obj, "idle",    60, pose_idle)
    _bake_action(arm_obj, "walk",    30, pose_walk)
    _bake_action(arm_obj, "listen",  60, pose_listen)
    _bake_action(arm_obj, "talk",    60, pose_talk)
    _bake_action(arm_obj, "examine", 48, pose_examine)


# ---------------------------------------------------------------------------
# Main Build & GLB Export
# ---------------------------------------------------------------------------
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS

    print("[build_dyer_rpg] Generating 1024px/512px painterly PBR textures...")
    face_a, face_n, face_r = make_face_textures(1024)
    tweed_a, tweed_n, tweed_r = make_tweed_textures(1024)
    hair_a, hair_n, hair_r = make_hair_textures(512)
    eye_a = make_eye_texture(512)
    vest_a, vest_n, vest_r = make_cloth_textures("dyer_rpg_vest", (0.105, 0.128, 0.098), (0.190, 0.218, 0.172), 512, 411, 64, 0.88)
    shirt_a, shirt_n, shirt_r = make_cloth_textures("dyer_rpg_shirt", (0.72, 0.68, 0.60), (0.84, 0.80, 0.72), 512, 421, 96, 0.80)
    tie_a, tie_n, tie_r = make_cloth_textures("dyer_rpg_tie", (0.24, 0.058, 0.055), (0.39, 0.102, 0.088), 512, 431, 64, 0.76)
    flan_a, flan_n, flan_r = make_cloth_textures("dyer_rpg_flannel", (0.135, 0.135, 0.145), (0.225, 0.222, 0.232), 512, 441, 64, 0.90)
    shoe_a, shoe_n, shoe_r = make_leather_textures("dyer_rpg_oxford", (0.11, 0.055, 0.032), (0.22, 0.120, 0.072), 512, 321, 0.48)
    sat_a, sat_n, sat_r = make_leather_textures("dyer_rpg_satchel", (0.18, 0.100, 0.054), (0.33, 0.198, 0.112), 512, 337, 0.58)

    mat_skin = make_pbr_mat("DyerSkin", rough=0.74, spec=0.22, albedo_img=face_a, normal_img=face_n, rough_img=face_r, normal_strength=0.60)
    mat_eye = make_pbr_mat("DyerEye", rough=0.16, spec=0.55, albedo_img=eye_a)
    mat_cornea = make_pbr_mat("DyerCornea", base_color=(0.95, 0.98, 1.0), rough=0.05, spec=0.80, alpha=0.10)
    mat_hair = make_pbr_mat("DyerHair", rough=0.64, spec=0.22, albedo_img=hair_a, normal_img=hair_n, rough_img=hair_r, normal_strength=0.65)
    mat_brow = make_pbr_mat("DyerBrow", base_color=(0.075, 0.050, 0.035), rough=0.82, spec=0.14)
    mat_tortoise = make_pbr_mat("DyerTortoiseshell", base_color=(0.13, 0.065, 0.028), rough=0.28, spec=0.50)
    mat_brass = make_pbr_mat("DyerBrass", base_color=(0.72, 0.55, 0.25), rough=0.34, metal=0.86, spec=0.50)
    mat_lens = make_pbr_mat("DyerLens", base_color=(0.86, 0.92, 0.95), rough=0.06, spec=0.72, alpha=0.10)

    mat_tweed = make_pbr_mat("DyerTweed", rough=0.92, spec=0.14, albedo_img=tweed_a, normal_img=tweed_n, rough_img=tweed_r, normal_strength=0.72)
    mat_vest = make_pbr_mat("DyerWaistcoat", rough=0.90, spec=0.14, albedo_img=vest_a, normal_img=vest_n, rough_img=vest_r, normal_strength=0.45)
    mat_shirt = make_pbr_mat("DyerShirt", rough=0.80, spec=0.16, albedo_img=shirt_a, normal_img=shirt_n, rough_img=shirt_r, normal_strength=0.30)
    mat_tie = make_pbr_mat("DyerTie", rough=0.76, spec=0.18, albedo_img=tie_a, normal_img=tie_n, rough_img=tie_r, normal_strength=0.35)
    mat_flannel = make_pbr_mat("DyerTrousers", rough=0.92, spec=0.12, albedo_img=flan_a, normal_img=flan_n, rough_img=flan_r, normal_strength=0.45)
    mat_shoe = make_pbr_mat("DyerOxford", rough=0.48, spec=0.36, albedo_img=shoe_a, normal_img=shoe_n, rough_img=shoe_r, normal_strength=0.48)
    mat_sole = make_pbr_mat("DyerSole", base_color=(0.050, 0.038, 0.030), rough=0.94, spec=0.10)
    mat_satchel = make_pbr_mat("DyerSatchelLeather", rough=0.58, spec=0.32, albedo_img=sat_a, normal_img=sat_n, rough_img=sat_r, normal_strength=0.60)
    mat_button = make_pbr_mat("DyerButton", base_color=(0.10, 0.068, 0.045), rough=0.42, spec=0.40)
    mat_pocket_sq = make_pbr_mat("DyerPocketSquare", base_color=(0.76, 0.72, 0.64), rough=0.84, spec=0.12)

    head_mats = [mat_skin, mat_eye, mat_cornea, mat_hair, mat_brow, mat_tortoise, mat_brass, mat_lens]
    torso_mats = [mat_tweed, mat_vest, mat_shirt, mat_tie, mat_button, mat_pocket_sq, mat_brass]
    arm_mats = [mat_tweed, mat_shirt, mat_skin, mat_button]
    leg_mats = [mat_flannel, mat_shoe, mat_sole]
    sat_mats = [mat_satchel, mat_brass]

    print("[build_dyer_rpg] Sculpting head, tailored torso, arms, legs & body-hugging satchel...")
    head_obj = build_head_part(head_mats, 0, 1, 2, 3, 4, 5, 6, 7)
    torso_obj = build_torso_part(torso_mats, 0, 1, 2, 3, 4, 5, 6)
    arm_l_obj = build_arm_part(+1.0, "Dyer_ArmL", arm_mats, 0, 1, 2, 3)
    arm_r_obj = build_arm_part(-1.0, "Dyer_ArmR", arm_mats, 0, 1, 2, 3)
    legs_obj = build_legs_part(leg_mats, 0, 1, 2)
    sat_obj = build_satchel_part(sat_mats, 0, 1)

    print("[build_dyer_rpg] Building Armature and applying clean per-part continuous skinning...")
    arm_obj = build_armature()
    skin_part(head_obj, arm_obj, "head")
    skin_part(torso_obj, arm_obj, "torso")
    skin_part(arm_l_obj, arm_obj, "arm_l")
    skin_part(arm_r_obj, arm_obj, "arm_r")
    skin_part(legs_obj, arm_obj, "legs")
    skin_part(sat_obj, arm_obj, "satchel")

    print("[build_dyer_rpg] Baking 5 NLA animations (idle, walk, listen, talk, examine)...")
    build_animations(arm_obj)

    parts = [head_obj, torso_obj, arm_l_obj, arm_r_obj, legs_obj, sat_obj]
    total_tris = 0
    min_y, max_y = 999.0, -999.0
    for obj in parts:
        obj.data.calc_loop_triangles()
        total_tris += len(obj.data.loop_triangles)
        for v in obj.data.vertices:
            gy = G_to_game(v.co).y
            min_y = min(min_y, gy)
            max_y = max(max_y, gy)

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_skins=True,
        export_all_influences=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
        export_draco_mesh_compression_enable=False,
    )
    kb = os.path.getsize(OUT_PATH) / 1024.0
    print(f"[OK] char_dyer_rpg.glb -> {kb:.1f} KB, {total_tris} tris, height [{min_y:.4f}..{max_y:.4f}] m, {len(BONE_DEFS)} bones, 5 anims")


if __name__ == "__main__":
    main()
