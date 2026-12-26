"""
Materials, procedural textures and building blocks shared by the Innsmouth
(Chapter V) and Dunwich (Chapter VI) prop kits.

Everything is in game space (x right, y up, z toward the camera). Each prop
faces +z, is centred on x = 0 and stands on y = 0. Textures are drawn here with
numpy (no image files are read) and packed into the .glb.
"""

import math
import random

import bmesh
import numpy as np
from mathutils import Vector

from northwing_kit import G, _fbm, _normal_from_height, _save_image, _tile_noise, _tint, mat, tex_brick, tex_stone, tex_wood

TEX = 128


# ---------------------------------------------------------------------------
# Procedural textures
# ---------------------------------------------------------------------------
def tex_weatherwood(name, dark, light, stain, size=TEX, seed=3):
    """Sun-bleached, salt-streaked board. The grain runs along U (boards lie horizontally)."""
    grain = np.tile(_fbm(size, seed, 4, 16)[:, :1], (1, size))
    fine = np.tile(np.random.default_rng(seed).random((size, 1)), (1, size))
    blotch = _fbm(size, seed + 7, 3, 3)
    h = np.clip(grain * 0.55 + fine * 0.20 + blotch * 0.25, 0, 1)
    rgb = _tint(h, dark, light)
    # damp stains where the paint has gone
    damp = np.clip((_fbm(size, seed + 13, 3, 2) - 0.52) * 4.0, 0, 1)[..., None]
    rgb = rgb * (1 - damp * 0.55) + np.array(stain)[None, None, :] * damp * 0.55
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(grain * 0.7 + fine * 0.3, 1.5), True)


def tex_tide(name, deep, mid, foam, size=TEX, seed=5):
    """Dark water with a slow spiral of foam; the edges fade to plain swell so the texture tiles."""
    yy, xx = np.mgrid[0:size, 0:size]
    u = xx / size - 0.5
    v = yy / size - 0.5
    r = np.sqrt(u * u + v * v) + 1e-6
    a = np.arctan2(v, u)
    warp = _fbm(size, seed, 3, 4)
    arms = np.sin(a * 3.0 + np.log(r * 14.0 + 0.2) * 5.0 + warp * 3.0) * 0.5 + 0.5
    arms = np.clip((arms - 0.62) * 3.2, 0, 1)
    fade = np.clip(1.0 - r / 0.48, 0, 1) ** 0.8
    swell = _fbm(size, seed + 9, 4, 4)
    streak = np.clip((_fbm(size, seed + 21, 4, 8) - 0.60) * 4.0, 0, 1)
    f = np.clip(arms * fade * 0.9 + streak * 0.45, 0, 1)
    rgb = _tint(swell, deep, mid)
    rgb = rgb * (1 - f[..., None]) + np.array(foam)[None, None, :] * f[..., None]
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(swell * 0.6 + f * 0.4, 2.2), True)


def tex_leaves(name, dark, light, size=64, seed=9):
    """Mottled mass of small autumn leaves."""
    cells = _tile_noise(size, 16, seed)
    soft = _fbm(size, seed + 3, 3, 4)
    h = np.clip(cells * 0.6 + soft * 0.4, 0, 1)
    return _save_image(name, _tint(h, dark, light)), None


# name: builder -> material. Colours are sRGB as seen on screen.
def _make(name):
    if name == "WeatherWood":       # grey unpainted clapboard
        return mat(name, rough=0.92, tex=tex_weatherwood("kit_weatherwood", (0.15, 0.17, 0.17), (0.40, 0.42, 0.40), (0.07, 0.10, 0.09), seed=3), normal_strength=0.8)
    if name == "FarmWood":          # browner, drier farmhouse board
        return mat(name, rough=0.92, tex=tex_weatherwood("kit_farmwood", (0.16, 0.145, 0.13), (0.38, 0.35, 0.31), (0.09, 0.08, 0.07), seed=17), normal_strength=0.8)
    if name == "TrimWood":          # darker trim, frames and posts
        return mat(name, (0.15, 0.14, 0.13), rough=0.85)
    if name == "DoorOak":           # heavy dark door planks (grain runs up the plank)
        return mat(name, rough=0.62, tex=tex_wood("kit_dooroak", (0.10, 0.07, 0.05), (0.22, 0.155, 0.10), size=TEX, seed=61, grain=26.0), normal_strength=0.9)
    if name == "PilingWood":        # tarred, sea-soaked timber (grain runs up the post)
        return mat(name, rough=0.5, tex=tex_wood("kit_piling", (0.085, 0.075, 0.065), (0.20, 0.17, 0.14), size=TEX, seed=23, grain=30.0), normal_strength=1.0)
    if name == "Shingle":
        return mat(name, rough=0.90, tex=tex_brick("kit_shingle", (0.10, 0.10, 0.11), (0.25, 0.24, 0.23), (0.035, 0.035, 0.04), size=TEX, seed=29, rows=8, cols=6), normal_strength=1.0)
    if name == "FieldStone":        # grey New England granite
        return mat(name, rough=0.92, tex=tex_stone("kit_fieldstone", (0.20, 0.20, 0.20), (0.46, 0.46, 0.44), size=TEX, seed=31), normal_strength=1.0)
    if name == "SeaStone":          # dark wet harbour granite
        return mat(name, rough=0.55, tex=tex_stone("kit_seastone", (0.11, 0.13, 0.14), (0.34, 0.37, 0.37), size=TEX, seed=37), normal_strength=1.0)
    if name == "Monolith":          # older, darker, lichen-warmed standing stone
        return mat(name, rough=0.90, tex=tex_stone("kit_monolith", (0.16, 0.16, 0.17), (0.44, 0.43, 0.39), size=TEX, seed=43), normal_strength=1.2)
    if name == "Bark":
        return mat(name, rough=0.95, tex=tex_wood("kit_bark", (0.085, 0.07, 0.06), (0.23, 0.19, 0.155), size=TEX, seed=47, grain=24.0), normal_strength=1.4)
    if name == "Brick":
        return mat(name, rough=0.90, tex=tex_brick("kit_brick", (0.13, 0.08, 0.07), (0.25, 0.15, 0.13), (0.20, 0.19, 0.18), size=TEX, seed=53, rows=8, cols=4), normal_strength=1.0)
    if name == "TideSurge":
        return mat(name, rough=0.14, tex=tex_tide("kit_tide", (0.012, 0.045, 0.055), (0.05, 0.16, 0.17), (0.62, 0.74, 0.70)), normal_strength=1.2)
    if name == "LeafAmber":
        return mat(name, rough=0.85, tex=tex_leaves("kit_leaf_amber", (0.28, 0.16, 0.05), (0.50, 0.33, 0.10), seed=9))
    if name == "LeafRust":
        return mat(name, rough=0.85, tex=tex_leaves("kit_leaf_rust", (0.18, 0.07, 0.04), (0.38, 0.16, 0.07), seed=19))
    if name == "LeafOchre":
        return mat(name, rough=0.85, tex=tex_leaves("kit_leaf_ochre", (0.25, 0.20, 0.08), (0.46, 0.38, 0.17), seed=27))
    plain = {
        "Brass": ((0.74, 0.56, 0.24), 0.32, 0.9),
        "Verdigris": ((0.20, 0.36, 0.32), 0.75, 0.2),
        "Iron": ((0.085, 0.085, 0.09), 0.50, 0.75),
        "Rust": ((0.24, 0.13, 0.08), 0.85, 0.3),
        "SaltCrust": ((0.44, 0.45, 0.42), 0.95, 0.0),
        "Barnacle": ((0.33, 0.33, 0.29), 0.90, 0.0),
        "Weed": ((0.07, 0.15, 0.09), 0.45, 0.0),
        "Rope": ((0.36, 0.33, 0.26), 0.95, 0.0),
        "DarkGlass": ((0.035, 0.05, 0.06), 0.10, 0.0),
        "Void": ((0.02, 0.02, 0.022), 0.98, 0.0),
        "Moss": ((0.17, 0.26, 0.10), 0.95, 0.0),
        "Lichen": ((0.30, 0.32, 0.26), 0.95, 0.0),
        "Stain": ((0.13, 0.04, 0.035), 0.55, 0.0),
        "Carving": ((0.05, 0.05, 0.055), 0.95, 0.0),
        "FadedPaint": ((0.40, 0.42, 0.38), 0.90, 0.0),
        "Bone": ((0.62, 0.59, 0.50), 0.60, 0.0),
    }
    if name in plain:
        color, rough, metal = plain[name]
        return mat(name, color, rough=rough, metal=metal)
    glow = {
        # glowing parts (Godot can animate their energy by material name)
        "BeaconLens": ((0.85, 0.62, 0.28), 0.20, (1.0, 0.66, 0.24), 1.1),
        "WindowGlow": ((0.10, 0.10, 0.06), 0.30, (0.38, 0.35, 0.15), 1.0),
        "LanternGlow": ((0.85, 0.60, 0.28), 0.30, (1.0, 0.66, 0.26), 1.0),
    }
    color, rough, em, em_s = glow[name]
    return mat(name, color, rough=rough, emission=em, em_strength=em_s)


def M(name):
    """Fetch a kit material (made on first use, after Kit() has cleared the scene)."""
    return _make(name)


# ---------------------------------------------------------------------------
# Building blocks
# ---------------------------------------------------------------------------
def clapboard(k, x0, x1, y0, y1, z, material, board=0.17, seed=0, half_width=None, missing=0.05, thick=0.028):
    """Lapped horizontal boards on a wall face at depth z, each tilted so its lower edge stands proud.
    half_width(y) may return the half-width of the wall at height y (for gables)."""
    rng = random.Random(seed)
    k.box((x1 - x0, y1 - y0, 0.04), ((x0 + x1) * 0.5, (y0 + y1) * 0.5, z - 0.03), M("Void"), bevel=0.0, name="Sheathing") if half_width is None else None
    n = max(1, int(round((y1 - y0) / board)))
    bh = (y1 - y0) / n
    for i in range(n):
        y = y0 + bh * (i + 0.5)
        a, b = x0, x1
        if half_width is not None:
            hw = half_width(y)
            if hw <= 0.08:
                continue
            a, b = -hw, hw
        if rng.random() < missing:
            continue
        sag = rng.uniform(-0.5, 0.5) if rng.random() < 0.3 else 0.0
        k.box((b - a, bh * 1.12, thick), ((a + b) * 0.5, y, z + thick * 0.5 + rng.uniform(0.0, 0.006)), material, bevel=0.0,
              rot=(-8.0, 0.0, sag), name="Clapboard")


def window(k, x, y, w, h, z, glass="DarkGlass", boarded=False, shutters=0, seed=0, cols=2, rows=2):
    """Sash window on a wall face at depth z; (x, y) is its centre.
    shutters: 0 none, 1 both hanging true, 2 one hanging askew and one missing."""
    rng = random.Random(seed)
    trim = M("TrimWood")
    k.box((w, h, 0.02), (x, y, z + 0.035), M(glass), bevel=0.0, name="WindowGlass")
    f = 0.07
    k.box((w + f * 2, f, 0.07), (x, y + h * 0.5 + f * 0.5, z + 0.05), trim, bevel=0.008, segs=1, name="WindowHead")
    k.box((w + f * 3, f * 0.8, 0.11), (x, y - h * 0.5 - f * 0.4, z + 0.065), trim, bevel=0.008, segs=1, name="WindowSill")
    for sx in (-1, 1):
        k.box((f, h, 0.07), (x + sx * (w * 0.5 + f * 0.5), y, z + 0.05), trim, bevel=0.008, segs=1, name="WindowJamb")
    for c in range(1, cols):
        k.box((0.025, h, 0.03), (x - w * 0.5 + w * c / cols, y, z + 0.05), trim, bevel=0.0, name="Mullion")
    for r in range(1, rows):
        k.box((w, 0.03, 0.03), (x, y - h * 0.5 + h * r / rows, z + 0.055), trim, bevel=0.0, name="Transom")
    if boarded:
        for i in range(3):
            yy = y - h * 0.32 + h * 0.32 * i
            k.box((w + f * 2.6, 0.12, 0.022), (x + rng.uniform(-0.03, 0.03), yy, z + 0.10), M("WeatherWood"), bevel=0.004, segs=1,
                  rot=(0, 0, rng.uniform(-9, 9)), name="NailedBoard")
    if shutters:
        sw = w * 0.5
        for sx in (-1, 1):
            if shutters == 2 and sx == 1:
                continue
            tilt = -11.0 if (shutters == 2 and sx == -1) else 0.0
            sxp = x + sx * (w * 0.5 + f + sw * 0.5 + 0.01)
            syp = y - (0.10 if tilt else 0.0)
            k.box((sw, h, 0.03), (sxp, syp, z + 0.05), M("TrimWood"), bevel=0.006, segs=1, rot=(0, 0, tilt), name="Shutter")
            for j in range(5):
                k.box((sw * 0.78, 0.022, 0.012), (sxp + math.sin(math.radians(-tilt)) * (j - 2) * h * 0.17, syp + math.cos(math.radians(tilt)) * (j - 2) * h * 0.17, z + 0.07),
                      M("WeatherWood"), bevel=0.0, rot=(0, 0, tilt), name="ShutterSlat")


def shingle_roof(k, pts, z_back, z_front, thick=0.09):
    """Roof slabs following the polyline pts [(x, y), ...] (the roof's upper surface), running from z_back to z_front."""
    depth = z_front - z_back
    zc = (z_front + z_back) * 0.5
    for i in range(len(pts) - 1):
        (xa, ya), (xb, yb) = pts[i], pts[i + 1]
        ln = math.hypot(xb - xa, yb - ya)
        ang = math.degrees(math.atan2(yb - ya, xb - xa))
        nx, ny = -(yb - ya) / ln, (xb - xa) / ln
        if ny < 0:
            nx, ny = -nx, -ny
        k.box((ln + 0.06, thick, depth), ((xa + xb) * 0.5 - nx * thick * 0.5, (ya + yb) * 0.5 - ny * thick * 0.5, zc), M("Shingle"), bevel=0.012, segs=1,
              rot=(0, 0, ang), name="RoofSlab")


def sweep(k, path, radius, material, segs=8, name="Tube", radii=None, smooth=80.0):
    """Round tube along game-space points. Unlike Kit.tube the cross-section is carried along the
    path without twisting, so near-vertical posts, trunks and ropes keep their roundness."""
    pts = [G(*p) for p in path]
    n = len(pts)
    bm = bmesh.new()
    rings = []
    normal = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        if normal is None:
            normal = t.cross(Vector((0, 0, 1)))
            if normal.length < 0.2:
                normal = t.cross(Vector((1, 0, 0)))
        else:
            normal = normal - t * normal.dot(t)
        normal.normalize()
        side = t.cross(normal).normalized()
        r = radii[i] if radii else radius
        rings.append([bm.verts.new(p + (normal * math.cos(math.tau * j / segs) + side * math.sin(math.tau * j / segs)) * r) for j in range(segs)])
    for i in range(n - 1):
        a, b = rings[i], rings[i + 1]
        for j in range(segs):
            jj = (j + 1) % segs
            bm.faces.new((a[j], b[j], b[jj], a[jj]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    obj = k._new_obj(name, bm)
    return k._register(obj, material, smooth, True)


def stone(k, pos, size, material, rng, tilt=6.0, name="Stone"):
    """One rough field stone: a heavily chamfered block, slightly turned."""
    b = min(size) * rng.uniform(0.22, 0.36)
    return k.box(size, pos, material, bevel=b, segs=1, rot=(rng.uniform(-tilt, tilt), rng.uniform(-tilt * 2, tilt * 2), rng.uniform(-tilt, tilt)), name=name, smooth=35.0)


def standing_stone(k, x, z, height, width, depth, seed, lean=(0.0, 0.0), material=None, sides=7, name="Monolith"):
    """Rough-hewn menhir: an irregular tapering column with a broken top. lean = (x, z) drift of the top in metres."""
    rng = random.Random(seed)
    levels = 7
    offs = [(rng.uniform(0.80, 1.12), rng.uniform(-0.3, 0.3)) for _ in range(sides)]
    rings = []
    for li in range(levels):
        t = li / (levels - 1)
        taper = 1.0 - 0.34 * t ** 1.6
        if li == 0:
            taper = 1.08
        y = height * t
        if li == levels - 1:
            taper *= 0.55
        ring = []
        for si in range(sides):
            a = math.tau * si / sides + offs[si][1] * 0.35
            rr = offs[si][0] * (1.0 + rng.uniform(-0.07, 0.07))
            top_chip = (rng.uniform(-0.10, 0.04) * height * 0.5) if li == levels - 1 else 0.0
            ring.append((x + lean[0] * t + math.cos(a) * width * 0.5 * rr * taper, max(0.0, y + top_chip), z + lean[1] * t + math.sin(a) * depth * 0.5 * rr * taper))
        rings.append(ring)
    return k.loft(rings, material or M("Monolith"), name=name, smooth=38.0)


def patch(k, pos, r, material, squash=0.25, seed=0, name="Patch", segs=7, rings=4, scale_x=1.0, scale_z=1.0):
    """Low lump (moss, lichen, barnacle crust, leaf pile) lying on or against a surface."""
    rng = random.Random(seed)
    ph = rng.uniform(0, 6.0)

    def lump(v):
        f = 1.0 + 0.22 * math.sin(v.x * 23.0 / max(r, 0.01) * 0.2 + ph) * math.cos(v.y * 19.0 / max(r, 0.01) * 0.2 + ph * 1.7)
        # never dips below the ground the prop stands on
        return Vector((v.x * f, v.y * f, max(v.z, -pos[1])))
    return k.sphere(r, pos, material, scale=(scale_x, squash, scale_z), segs=segs, rings=rings, deform=lump, name=name)


def wave_slab(k, width, depth, material, height_fn, nx=32, nz=12, name="Water"):
    """Closed slab whose top follows height_fn(x, z) and whose underside is flat on y = 0."""
    bm = bmesh.new()
    top, bot = [], []
    for iz in range(nz + 1):
        z = -depth * 0.5 + depth * iz / nz
        rt, rb = [], []
        for ix in range(nx + 1):
            x = -width * 0.5 + width * ix / nx
            rt.append(bm.verts.new(G(x, max(0.02, height_fn(x, z)), z)))
            rb.append(bm.verts.new(G(x, 0.0, z)))
        top.append(rt)
        bot.append(rb)
    for iz in range(nz):
        for ix in range(nx):
            bm.faces.new((top[iz][ix], top[iz][ix + 1], top[iz + 1][ix + 1], top[iz + 1][ix]))
    bm.faces.new([bot[0][ix] for ix in range(nx + 1)] + [bot[nz][ix] for ix in range(nx, -1, -1)])
    for ix in range(nx):
        bm.faces.new((top[0][ix], bot[0][ix], bot[0][ix + 1], top[0][ix + 1]))
        bm.faces.new((top[nz][ix], top[nz][ix + 1], bot[nz][ix + 1], bot[nz][ix]))
    for iz in range(nz):
        bm.faces.new((top[iz][0], top[iz + 1][0], bot[iz + 1][0], bot[iz][0]))
        bm.faces.new((top[iz][nx], bot[iz][nx], bot[iz + 1][nx], top[iz + 1][nx]))
    obj = k._new_obj(name, bm)
    return k._register(obj, material, 60.0, True)
