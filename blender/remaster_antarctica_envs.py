"""
Remaster of the Chapter I-III Antarctic environment kits.

    blender -b --python blender/remaster_antarctica_envs.py              (all seven)
    blender -b --python blender/remaster_antarctica_envs.py -- camp sea  (only those)

Rebuilds and exports into assets/models/:

    env_camp.glb     Lake's Base Camp
    env_glacier.glb  Ross Shelf Glacier Pass
    env_ruins.glb    Cyclopean Elder Thing ruins (frieze wall)
    env_ruins_b.glb  Cyclopean Elder Thing ruins (colonnade)
    env_gate.glb     Five-Pointed Star Gate
    env_sea.glb      Subterranean Sea Cavern
    prop_alcove.glb  Recessed stealth alcove

Rules every kit keeps, so world_builder.gd needs no layout change:
  * under 12,000 triangles;
  * the bounding box of the kit it replaces, to the millimetre (TARGET_BOUNDS,
    measured from the old .glb files), with the origin and the floor (y = 0 in
    Godot) left where they were;
  * nothing tall in the walking lane (Blender y < -2.35).

Everything here is in BLENDER space: x right, y away from the camera, z up.
The exporter turns that into Godot's x right, y up, z toward the camera.

Surfaces carry 1024 x 1024 painted texture sets (albedo + normal + roughness,
plus emission for the sea-stone veins and their reflections in the water).
Shadow shapes are also painted into vertex colours, which Godot multiplies
into the albedo: deep recesses and the tops of walls fall to ink black.
"""

import math
import os
import random
import sys
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.normpath(os.path.join(HERE, "..", "assets", "models"))
TEX_DIR = os.path.join(tempfile.gettempdir(), "northwing_antarctica_tex")
os.makedirs(TEX_DIR, exist_ok=True)

S = 1024                # texture size
TRI_BUDGET = 12000
LANE_BACK_Y = -2.35     # nothing taller than LANE_MAX_H may stand in front of this line
LANE_MAX_H = 0.60

# Bounding boxes of the kits being replaced (min, max), Blender space.
TARGET_BOUNDS = {
    "env_camp": ((-21.766, -12.331, -7.221), (21.278, 42.019, 25.984)),
    "env_glacier": ((-16.104, -7.623, -7.215), (16.380, 23.939, 21.344)),
    "env_ruins": ((-13.227, -6.221, -9.435), (13.227, 8.221, 16.635)),
    "env_ruins_b": ((-13.828, -6.221, -9.435), (13.828, 8.221, 16.635)),
    "env_gate": ((-13.227, -6.221, -9.435), (13.227, 8.221, 16.635)),
    "env_sea": ((-21.019, -10.013, -0.993), (21.019, 31.989, 11.691)),
    "prop_alcove": ((-1.586, -0.525, -0.001), (1.610, 0.514, 2.990)),
}


def V(x, y, z):
    return Vector((x, y, z))


def lerp(a, b, t):
    return a + (b - a) * t


def sstep(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------------------
# 3D value noise for sculpting (plain Python, a few thousand calls per kit)
# ---------------------------------------------------------------------------
_TAB = np.random.default_rng(7).random(4096).tolist()


def hash3(ix, iy, iz, s=0):
    return _TAB[(ix * 73856093 ^ iy * 19349663 ^ iz * 83492791 ^ s * 2654435761) & 4095]


def n3(x, y, z, s=0):
    ix, iy, iz = math.floor(x), math.floor(y), math.floor(z)
    fx, fy, fz = x - ix, y - iy, z - iz
    fx, fy, fz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)
    out = 0.0
    for dz in (0, 1):
        for dy in (0, 1):
            for dx in (0, 1):
                w = (fx if dx else 1 - fx) * (fy if dy else 1 - fy) * (fz if dz else 1 - fz)
                out += w * hash3(ix + dx, iy + dy, iz + dz, s)
    return out


def f3(x, y, z, s=0, octaves=3):
    out, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        k = 2 ** o
        out += n3(x * k, y * k, z * k, s + o * 13) * amp
        tot += amp
        amp *= 0.5
    return out / tot


# ---------------------------------------------------------------------------
# Texture painting (numpy). Row 0 of every array is the BOTTOM of the image (v = 0).
# ---------------------------------------------------------------------------
def tnoise(cx, cy, seed):
    """Tileable value noise with cx cells across and cy cells up."""
    grid = np.random.default_rng(seed).random((cy, cx))

    def axis(c):
        idx = np.arange(S) * c / S
        i0 = np.floor(idx).astype(int) % c
        f = idx - np.floor(idx)
        return i0, (i0 + 1) % c, f * f * (3 - 2 * f)

    x0, x1, fx = axis(cx)
    y0, y1, fy = axis(cy)
    a = grid[y0][:, x0] * (1 - fx) + grid[y0][:, x1] * fx
    b = grid[y1][:, x0] * (1 - fx) + grid[y1][:, x1] * fx
    return a * (1 - fy)[:, None] + b * fy[:, None]


def fbm(seed, octaves=5, base=4, ax=1, ay=1):
    """ax / ay multiply the cell count on that axis: ax > ay gives streaks that run UP the image."""
    out, amp, tot = np.zeros((S, S)), 1.0, 0.0
    for o in range(octaves):
        cx, cy = base * ax * 2 ** o, base * ay * 2 ** o
        if max(cx, cy) > S // 2:
            break
        out += tnoise(cx, cy, seed + o * 17) * amp
        tot += amp
        amp *= 0.5
    return out / tot


def worley(cells, seed):
    """Tileable cellular noise: distance to the nearest and second nearest point, and a random value per cell."""
    rng = np.random.default_rng(seed)
    px, py, val = rng.random((cells, cells)), rng.random((cells, cells)), rng.random((cells, cells))
    u = (np.arange(S) + 0.5) / S * cells
    X, Y = np.meshgrid(u, u)
    ci, cj = np.floor(X).astype(int), np.floor(Y).astype(int)
    f1, f2, idv = np.full((S, S), 9.0), np.full((S, S), 9.0), np.zeros((S, S))
    for dj in (-1, 0, 1):
        for di in (-1, 0, 1):
            ni, nj = (ci + di) % cells, (cj + dj) % cells
            d = np.hypot(X - (ci + di + px[nj, ni]), Y - (cj + dj + py[nj, ni]))
            near = d < f1
            f2 = np.where(near, f1, np.minimum(f2, d))
            idv = np.where(near, val[nj, ni], idv)
            f1 = np.where(near, d, f1)
    return f1, f2, idv


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def ramp(v, stops):
    """Colour ramp: stops = [(position, (r, g, b)), ...] in sRGB as seen on screen."""
    xs = [p for p, _c in stops]
    return np.stack([np.interp(v, xs, [c[i] for _p, c in stops]) for i in range(3)], axis=-1)


def poster(v, levels, soft=0.3):
    """Break a smooth value into a few flat painted planes with soft brush edges between them."""
    v = np.clip(v, 0.0, 1.0) * levels
    whole = np.floor(v)
    return np.clip((whole + ss(0.5 - soft, 0.5 + soft, v - whole)) / levels, 0.0, 1.0)


def spread(v):
    """Stretch a noise field to use the whole 0..1 range."""
    lo, hi = np.percentile(v, 1.0), np.percentile(v, 99.0)
    return np.clip((v - lo) / (hi - lo), 0.0, 1.0)


def normal_map(h, strength):
    dx = np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)
    dy = np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)
    nx, ny, nz = -dx * strength, -dy * strength, np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5], axis=-1)


def brushwork(rgb, seed):
    """A slow drift of value and of warm/cool, so flat planes still look laid in by hand. Kept gentle:
    the game inks an outline wherever neighbouring pixels differ, so fine grain would turn to scribble."""
    value = fbm(seed + 71, 2, 3)[..., None]
    drift = fbm(seed + 77, 2, 2)[..., None] - 0.5
    rgb = rgb * (0.955 + 0.09 * value)
    return np.clip(rgb * (1.0 + drift * np.array([0.06, 0.0, -0.06])[None, None, :]), 0.0, 1.0)


def mix(a, b, t):
    if t.ndim == 2:
        t = t[..., None]
    return a * (1 - t) + np.asarray(b) * t


def orm(rough, metal=None):
    """Packed map the way glTF wants it: G = roughness, B = metallic (R unused, left white)."""
    return np.stack([np.ones_like(rough), np.clip(rough, 0.04, 1.0), np.zeros_like(rough) if metal is None else np.clip(metal, 0.0, 1.0)], axis=-1)


def plates(cells, seed, joint=0.035):
    """Jointed plates: a flat random tone per plate (0..1) and the joint lines between them (1 on a joint)."""
    f1, f2, idv = worley(cells, seed)
    return idv, 1 - ss(0.0, joint, f2 - f1)


def patches(seed, cover, base=2, octaves=3, edge=0.10):
    """Large patches covering roughly `cover` of the surface (frost, rust, stains). A small edge gives a
    crisp outline the game will ink; a wide one stays an airbrushed glaze."""
    n = spread(fbm(seed, octaves, base))
    cut = np.percentile(n, 100.0 * (1.0 - cover))
    return ss(cut - edge, cut + edge, n)


def paint_basalt(seed=3, wet=False):
    """Frost-glazed basalt: big flat blue-black plates, ink in the few joints, a pale glaze airbrushed over."""
    tone, joint = plates(2, seed, 0.022)
    _tone2, joint2 = plates(5, seed + 3, 0.016)
    swell = fbm(seed + 1, 2, 2)
    level = poster(tone, 3, 0.08)
    if wet:
        rgb = ramp(level, [(0.0, (0.036, 0.060, 0.068)), (0.5, (0.048, 0.078, 0.088)), (1.0, (0.062, 0.098, 0.108))])
    else:
        rgb = ramp(level, [(0.0, (0.066, 0.080, 0.102)), (0.5, (0.082, 0.100, 0.126)), (1.0, (0.100, 0.122, 0.152))])
    ink = np.clip(joint + joint2 * 0.30, 0, 1)
    rgb = mix(rgb, (0.010, 0.012, 0.018), ink * 0.92)
    height = tone * 0.4 + swell * 0.7 - ink * 0.5
    if wet:
        film = patches(seed + 9, 0.45, edge=0.2)
        rough = 0.40 - 0.09 * film + 0.10 * ink
    else:
        frost = patches(seed + 5, 0.30, edge=0.16) * (1 - ink)
        rgb = mix(rgb, (0.30, 0.39, 0.49), frost * 0.62)
        rough = 0.475 - 0.10 * frost + 0.06 * ink         # bare rock ~0.48, glazed frost ~0.38
        height = height + 0.10 * frost
    return {"albedo": brushwork(rgb, seed), "normal": normal_map(height, 5.0), "orm": orm(rough)}


def paint_masonry(seed=23):
    """Elder masonry: dressed basalt in broad quiet tones, a few hairline cracks, rime airbrushed on."""
    _tone, crack = plates(2, seed, 0.012)
    swell = fbm(seed + 1, 2, 2)
    level = poster(spread(fbm(seed + 2, 2, 2)), 3, 0.30)
    rgb = ramp(level, [(0.0, (0.125, 0.150, 0.170)), (0.5, (0.150, 0.180, 0.202)), (1.0, (0.178, 0.212, 0.236))])
    rgb = mix(rgb, (0.012, 0.015, 0.020), crack * 0.75)
    frost = patches(seed + 6, 0.20, base=3, edge=0.16) * (1 - crack)
    rgb = mix(rgb, (0.36, 0.46, 0.55), frost * 0.60)
    rough = 0.47 - 0.10 * frost + 0.05 * crack
    return {"albedo": brushwork(rgb, seed), "normal": normal_map(swell * 0.8 + level * 0.2 - crack * 0.4 + frost * 0.08, 5.0), "orm": orm(rough)}


def paint_snow(seed=31):
    """Wind-scoured snow: three soft planes of blue-white lying in long streaks with the wind (along u)."""
    drift = spread(fbm(seed, 3, 2, ax=1, ay=3))
    level = poster(drift, 3, 0.46)
    rgb = ramp(level, [(0.0, (0.50, 0.60, 0.72)), (0.5, (0.60, 0.69, 0.79)), (1.0, (0.69, 0.77, 0.85))])
    crust = ss(0.55, 0.9, level)             # wind-polished crust is a little glossier than powder
    rough = 0.785 - 0.11 * crust
    return {"albedo": brushwork(rgb, seed), "normal": normal_map(drift, 2.5), "orm": orm(rough)}


def paint_ice(seed=43):
    """Blue-white glacier ice: broad level beds that melt into one another (the cliffs themselves carry
    the hard strata), and a few healed white fractures."""
    v = np.linspace(0, 1, S, endpoint=False)[:, None]
    swell = fbm(seed + 2, 2, 2)
    beds = 0.5 + 0.5 * np.sin((v * 2 + (swell - 0.5) * 0.5) * math.tau)
    rgb = ramp(poster(beds, 3, 0.42), [(0.0, (0.21, 0.42, 0.58)), (0.5, (0.29, 0.51, 0.66)), (1.0, (0.38, 0.60, 0.73))])
    _t, frac = plates(2, seed, 0.012)
    rgb = mix(rgb, (0.72, 0.85, 0.92), frac * 0.8)
    rough = 0.22 + 0.06 * swell + 0.20 * frac
    return {"albedo": brushwork(rgb, seed), "normal": normal_map(beds * 0.25 + swell * 0.8 - frac * 0.3, 4.5), "orm": orm(rough)}


def paint_canvas(seed=53):
    """Weathered expedition canvas: flat khaki panels between stitched seams, soft staining."""
    u = np.linspace(0, 1, S, endpoint=False)[None, :]
    seam = np.exp(-(((u * 4) % 1.0 - 0.5) / 0.010) ** 2) * np.ones((S, 1))
    stain = spread(fbm(seed, 2, 2))
    wrinkle = fbm(seed + 1, 3, 3, ax=3, ay=1)
    rgb = ramp(stain, [(0.0, (0.29, 0.25, 0.175)), (1.0, (0.40, 0.35, 0.255))])
    rgb = mix(rgb, (0.07, 0.06, 0.045), seam * 0.8)
    frost = patches(seed + 4, 0.16, base=2, edge=0.22)
    rgb = mix(rgb, (0.48, 0.52, 0.55), frost * 0.35)
    rough = 0.665 + 0.04 * (stain - 0.5) - 0.05 * frost
    return {"albedo": brushwork(rgb, seed), "normal": normal_map(wrinkle * 0.8 + seam * 0.5, 3.5), "orm": orm(rough)}


def paint_rust(seed=61):
    """Rusted iron: flat orange scale in crisp-edged blotches over dark plate, bare metal where it has worn."""
    rust = patches(seed, 0.62, base=3, edge=0.04)
    deep = patches(seed + 3, 0.45, base=4, edge=0.15)
    swell = fbm(seed + 2, 2, 3)
    iron = ramp(swell, [(0.0, (0.055, 0.060, 0.070)), (1.0, (0.095, 0.102, 0.115))])
    scale = mix(np.array([0.36, 0.17, 0.07])[None, None, :] * np.ones((S, S, 1)), (0.22, 0.09, 0.04), deep)
    rgb = mix(iron, scale, rust)
    rough = 0.45 + 0.31 * rust
    return {"albedo": brushwork(rgb, seed), "normal": normal_map(rust * 0.5 + deep * 0.2 + swell * 0.4, 4.0), "orm": orm(rough, 0.90 - 0.78 * rust)}


def paint_timber(seed=67):
    """Grey sledge timber: planks of slightly different tone, dark joints, a few long grain lines, frost."""
    v = np.linspace(0, 1, S, endpoint=False)[:, None]
    plank = np.random.default_rng(seed).random(4)[np.floor(v * 4).astype(int) % 4] * np.ones((1, S))
    seam = np.exp(-(((v * 4) % 1.0 - 0.5) / 0.010) ** 2) * np.ones((1, S))
    grain = fbm(seed, 3, 2, ax=1, ay=16)
    line = ss(0.93, 0.97, 1 - np.abs(2 * grain - 1))
    rgb = ramp(poster(plank, 3, 0.05), [(0.0, (0.15, 0.11, 0.075)), (0.5, (0.20, 0.15, 0.10)), (1.0, (0.26, 0.20, 0.14))])
    rgb = mix(rgb, (0.035, 0.025, 0.018), np.clip(seam + line * 0.55, 0, 1) * 0.85)
    frost = patches(seed + 5, 0.18, base=2, edge=0.2)
    rgb = mix(rgb, (0.46, 0.52, 0.58), frost * 0.5)
    rough = 0.71 - 0.07 * frost
    return {"albedo": brushwork(rgb, seed), "normal": normal_map(grain * 0.6 - seam * 0.5 - line * 0.2, 4.0), "orm": orm(rough)}


VEIN_GREEN, VEIN_CYAN = np.array([0.18, 0.95, 0.50]), np.array([0.15, 0.80, 0.95])


def paint_seastone(seed=83):
    """Wet cavern basalt threaded with thin bioluminescent mineral veins (emission map)."""
    out = paint_basalt(seed, wet=True)
    ridge = 1 - np.abs(2 * fbm(seed + 20, 2, 3) - 1)
    vein = ss(0.972, 0.994, ridge)
    where = patches(seed + 22, 0.30, edge=0.08)                     # veins only run through some of the rock
    vein = np.clip(vein, 0, 1) * where
    halo = ss(0.90, 0.99, ridge) * where * 0.12
    hue = fbm(seed + 23, 2, 3)[..., None]
    colour = VEIN_GREEN[None, None, :] * (1 - hue) + VEIN_CYAN[None, None, :] * hue
    out["emit"] = np.clip(colour * (vein * 0.9 + halo)[..., None], 0, 1)
    out["albedo"] = np.clip(out["albedo"] * (1 - 0.5 * vein[..., None]) + colour * 0.25 * vein[..., None], 0, 1)
    out["orm"][..., 1] = np.clip(out["orm"][..., 1] - 0.08 * vein, 0.04, 1.0)
    return out


# Where the glowing pillars stand over the water, filled in by build_sea: (u, v, width, strength, hue 0..1)
WATER_GLOWS = []


def paint_water(seed=97):
    """Black cavern water, mapped ONCE over the whole plane, with the veins' light smeared toward the viewer."""
    rip = fbm(seed, 3, 5, ax=1, ay=5)
    rip2 = fbm(seed + 1, 2, 16, ax=1, ay=3)
    rgb = ramp(rip, [(0.0, (0.006, 0.020, 0.026)), (1.0, (0.016, 0.046, 0.054))])
    U = np.linspace(0, 1, S, endpoint=False)[None, :] * np.ones((S, 1))
    Vv = np.linspace(0, 1, S, endpoint=False)[:, None] * np.ones((1, S))
    shimmer = ss(0.38, 0.62, fbm(seed + 2, 3, 6, ax=1, ay=10))      # broken horizontal bands
    emit = np.zeros((S, S, 3))
    for (u0, v0, width, strength, hue) in WATER_GLOWS:
        wobble = (rip2 - 0.5) * width * 1.2
        across = np.exp(-(((U - u0 + wobble) / width) ** 2))
        toward = np.where(Vv < v0, np.exp(-(v0 - Vv) / 0.14), np.exp(-((Vv - v0) / 0.01) ** 2))
        colour = VEIN_GREEN * (1 - hue) + VEIN_CYAN * hue
        emit += colour[None, None, :] * (across * toward * shimmer * strength)[..., None]
    emit = np.clip(emit * 0.55, 0, 0.6)
    rgb = np.clip(rgb + emit * 0.2, 0, 1)
    return {"albedo": rgb, "normal": normal_map(rip * 0.7 + rip2 * 0.3, 2.0), "orm": orm(0.24 + 0.08 * rip), "emit": emit}


PAINTERS = {
    "ant_basalt": paint_basalt, "ant_masonry": paint_masonry, "ant_snow": paint_snow, "ant_ice": paint_ice,
    "ant_canvas": paint_canvas, "ant_rust": paint_rust, "ant_timber": paint_timber,
    "ant_seastone": paint_seastone, "ant_water": paint_water,
}
# What the brief asks the average roughness of each surface to be (checked when the set is painted).
ROUGH_RANGE = {
    "ant_basalt": (0.38, 0.48), "ant_masonry": (0.38, 0.48), "ant_snow": (0.72, 0.78),
    "ant_canvas": (0.62, 0.68), "ant_rust": (0.62, 0.68), "ant_timber": (0.62, 0.72),
}
_PAINTED = {}       # set name -> {map name: file path}


def texture_set(name):
    """Paint a set once per run, save it as JPEG, and load its images into the current scene."""
    if name not in _PAINTED:
        maps = PAINTERS[name]()
        mean_rough = float(maps["orm"][..., 1].mean())
        lo, hi = ROUGH_RANGE.get(name, (0.0, 1.0))
        assert lo <= mean_rough <= hi, f"{name}: mean roughness {mean_rough:.3f} outside {lo}-{hi}"
        print(f"[tex] {name:14s} mean roughness {mean_rough:.3f}, mean albedo {maps['albedo'].mean():.3f}")
        paths = {}
        for key, arr in maps.items():
            rgba = np.ones((S, S, 4), dtype=np.float32)
            rgba[..., :3] = np.clip(arr, 0.0, 1.0)
            img = bpy.data.images.new(f"{name}_{key}_src", S, S, alpha=False)
            if key != "albedo" and key != "emit":
                img.colorspace_settings.name = "Non-Color"
            img.pixels.foreach_set(rgba.ravel())
            path = os.path.join(TEX_DIR, f"{name}_{key}.jpg")
            img.filepath_raw = path
            img.file_format = "JPEG"
            img.save(quality=90)
            bpy.data.images.remove(img)
            paths[key] = path
        _PAINTED[name] = paths
    images = {}
    for key, path in _PAINTED[name].items():
        iname = f"{name}_{key}"
        img = bpy.data.images.get(iname)
        if img is None:
            img = bpy.data.images.load(path)
            img.name = iname
            if key != "albedo" and key != "emit":
                img.colorspace_settings.name = "Non-Color"
        images[key] = img
    return images


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------
# name -> (texture set, texture repeats per metre, normal strength, metal?, emission strength)
PBR = {
    "FrostBasalt": ("ant_basalt", 0.26, 1.0, False, 0.0),
    "MountainSlate": ("ant_basalt", 0.07, 1.0, False, 0.0),
    "ElderMasonry": ("ant_masonry", 0.30, 1.0, False, 0.0),
    "ElderPaving": ("ant_masonry", 0.17, 0.8, False, 0.0),
    "ScouredSnow": ("ant_snow", 0.16, 0.8, False, 0.0),
    "SnowCap": ("ant_snow", 0.05, 0.6, False, 0.0),
    "FrostRime": ("ant_snow", 0.55, 0.7, False, 0.0),
    "SeracIce": ("ant_ice", 0.15, 1.0, False, 0.0),
    "TentCanvas": ("ant_canvas", 0.45, 0.9, False, 0.0),
    "RustedIron": ("ant_rust", 0.80, 1.0, True, 0.0),
    "SledgeTimber": ("ant_timber", 0.85, 1.0, False, 0.0),
    "AlcoveStone": ("ant_masonry", 0.55, 1.0, False, 0.0),
    "SeaBasalt": ("ant_seastone", 0.20, 1.0, False, 0.0),      # same stone, veins dark
    "SeaVeinStone": ("ant_seastone", 0.20, 1.0, False, 1.0),   # veins lit
    "SeaWater": ("ant_water", 0.0, 0.7, False, 1.0),           # 0 = mapped once, by explicit UVs
}
# name -> (sRGB colour, roughness, metallic, emission colour or None, emission strength, double sided)
FLAT = {
    "ElderCity_Obsidian": ((0.02, 0.03, 0.04), 0.88, 0.08, None, 0.0, False),
    "ElderCity_Slit": ((0.14, 0.36, 0.44), 0.45, 0.0, (0.13, 0.36, 0.44), 1.0, False),
    "TentDark": ((0.010, 0.010, 0.012), 0.95, 0.0, None, 0.0, False),
    "Lantern": ((1.0, 0.62, 0.22), 0.20, 0.0, (1.0, 0.54, 0.16), 1.0, False),
    "Rope": ((0.30, 0.25, 0.17), 0.90, 0.0, None, 0.0, False),
    "Pennant": ((0.48, 0.09, 0.07), 0.68, 0.0, None, 0.0, True),
    "MarkerFlag": ((0.03, 0.03, 0.035), 0.80, 0.0, None, 0.0, True),
    "SkiPlane_Duralumin": ((0.34, 0.38, 0.42), 0.44, 0.78, None, 0.0, False),
    "SkiPlane_EngineIron": ((0.07, 0.08, 0.09), 0.48, 0.85, None, 0.0, False),
    "SkiPlane_MiskatonicRed": ((0.48, 0.09, 0.07), 0.68, 0.08, None, 0.0, False),
    "CrimsonSeam": ((0.80, 0.06, 0.04), 0.20, 0.0, (1.0, 0.12, 0.06), 1.0, False),
    "SeaVentMist": ((0.08, 0.34, 0.40), 0.85, 0.0, (0.13, 0.53, 0.61), 1.0, False),
    "AlcoveShadow": ((0.004, 0.005, 0.006), 1.0, 0.0, None, 0.0, False),
}


def _lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def uv_scale(name):
    return PBR[name][1] if name in PBR else 1.0


def material(name):
    m = bpy.data.materials.get(name)
    if m is not None:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    if name in FLAT:
        colour, rough, metal, em, em_s, two_sided = FLAT[name]
        bsdf.inputs["Base Color"].default_value = (*[_lin(c) for c in colour], 1.0)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if em:
            bsdf.inputs["Emission Color"].default_value = (*[_lin(c) for c in em], 1.0)
            bsdf.inputs["Emission Strength"].default_value = em_s
        m.use_backface_culling = not two_sided
        return m
    set_name, _uv, n_strength, metal, em_s = PBR[name]
    img = texture_set(set_name)

    def tex(image):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = image
        return node

    nt.links.new(tex(img["albedo"]).outputs["Color"], bsdf.inputs["Base Color"])
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex(img["orm"]).outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    if metal:
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = n_strength
    nt.links.new(tex(img["normal"]).outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if em_s > 0.0 and "emit" in img:
        nt.links.new(tex(img["emit"]).outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = em_s
    return m


# ---------------------------------------------------------------------------
# Parts: every sculpting helper returns a small bmesh that a Part swallows
# ---------------------------------------------------------------------------
class Part:
    """One exported mesh node. Collects geometry with materials, UVs and painted shadow."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.col = self.bm.loops.layers.float_color.new("Col")
        self.mats = []
        self._n = 0

    def _slot(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def add(self, tmp, mat, shade=1.0, smooth=False, closed=True, hint=None, top=None, top_n=0.55, ao=0.0, shadefn=None, keep_uv=False):
        """tmp: bmesh to merge in (freed afterwards).
        closed: a solid, so normals can be worked out; otherwise hint is the way the surface should face.
        top: material for faces that look up (snow and rime settle there).  ao: darken toward the ground.
        shadefn(co) -> 0..1 painted shadow.  keep_uv: tmp already carries explicit 0..1 UVs."""
        if closed:
            bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
        tmp.normal_update()
        if not closed and hint is not None:
            avg = Vector((0, 0, 0))
            for f in tmp.faces:
                avg += f.normal * f.calc_area()
            if avg.dot(Vector(hint)) < 0:
                bmesh.ops.reverse_faces(tmp, faces=tmp.faces[:])
                tmp.normal_update()
        self._n += 1
        rnd = random.Random(hash((self.name, self._n)) & 0xFFFF)
        off_u, off_v = rnd.random(), rnd.random()
        sh_layer = tmp.verts.layers.float.get("sh")
        src_uv = tmp.loops.layers.uv.active if keep_uv else None
        vmap = {}
        for f in tmp.faces:
            verts = []
            for v in f.verts:
                if v.index not in vmap or vmap[v.index] is None:
                    vmap[v.index] = self.bm.verts.new(v.co)
                verts.append(vmap[v.index])
            try:
                nf = self.bm.faces.new(verts)
            except ValueError:
                continue
            n = f.normal
            mname = top if (top and n.z > top_n) else mat
            nf.material_index = self._slot(mname)
            nf.smooth = smooth
            s = uv_scale(mname)
            axis = max(range(3), key=lambda i: abs(n[i]))
            for src, dst in zip(f.loops, nf.loops):
                co = src.vert.co
                if src_uv is not None:
                    dst[self.uv].uv = src[src_uv].uv
                elif axis == 0:
                    dst[self.uv].uv = (co.y * s + off_u, co.z * s + off_v)
                elif axis == 1:
                    dst[self.uv].uv = (co.x * s + off_u, co.z * s + off_v)
                else:
                    dst[self.uv].uv = (co.x * s + off_u, co.y * s + off_v)
                k = shade
                if sh_layer is not None:
                    k *= src.vert[sh_layer]
                if shadefn is not None:
                    k *= shadefn(co)
                if ao > 0.0:
                    k *= lerp(1.0 - ao, 1.0, sstep(0.0, 0.7, co.z))
                if mname in ("FrostRime", "ScouredSnow", "SnowCap"):
                    k = max(k, 0.55)        # settled snow never goes fully black
                dst[self.col] = (k, k, k, 1.0)
        tmp.free()


def new_bm(verts, faces):
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in verts]
    for f in faces:
        try:
            bm.faces.new([vs[i] for i in f])
        except ValueError:
            pass
    bm.verts.index_update()
    return bm


def xf(bm, loc=(0, 0, 0), rz=0.0, rx=0.0, ry=0.0, scale=(1, 1, 1)):
    m = (Matrix.Translation(Vector(loc)) @ Matrix.Rotation(math.radians(rz), 4, "Z") @ Matrix.Rotation(math.radians(ry), 4, "Y")
         @ Matrix.Rotation(math.radians(rx), 4, "X") @ Matrix.Diagonal((*scale, 1.0)))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts[:])
    bm.verts.index_update()
    return bm


def g_hexa(corners, bevel=0.05, drop=None):
    """A block from 8 corners (bottom four, then the top four above them). drop: delete faces looking that way."""
    bm = new_bm([Vector(c) for c in corners], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect="EDGES", profile=0.5)
    if drop is not None:
        bm.normal_update()
        d = Vector(drop)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.dot(d) > 0.9], context="FACES")
    bm.verts.index_update()
    return bm


def box_corners(x0, x1, y0, y1, z0, z1, taper_x=0.0, taper_y=0.0, shift=(0.0, 0.0)):
    """Corners for g_hexa: a box whose top is pulled in by taper and slid by shift."""
    sx, sy = shift
    return [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
            (x0 + taper_x + sx, y0 + taper_y + sy, z1), (x1 - taper_x + sx, y0 + taper_y + sy, z1),
            (x1 - taper_x + sx, y1 - taper_y + sy, z1), (x0 + taper_x + sx, y1 - taper_y + sy, z1)]


def g_block(x0, x1, y0, y1, z0, z1, bevel=0.05, taper_x=0.0, taper_y=0.0, shift=(0.0, 0.0), jit=0.0, rnd=None, drop=None):
    c = box_corners(x0, x1, y0, y1, z0, z1, taper_x, taper_y, shift)
    if jit > 0.0 and rnd is not None:
        c = [(x + rnd.uniform(-jit, jit), y + rnd.uniform(-jit, jit), z + (rnd.uniform(-jit, jit) if i >= 4 else 0.0)) for i, (x, y, z) in enumerate(c)]
    return g_hexa(c, bevel, drop)


def g_beam(p0, p1, w, h=None):
    """A square timber or iron member from p0 to p1."""
    p0, p1 = Vector(p0), Vector(p1)
    h = w if h is None else h
    d = (p1 - p0).normalized()
    side = d.cross(Vector((0, 0, 1)))
    if side.length < 1e-4:
        side = Vector((1, 0, 0))
    side.normalize()
    up = side.cross(d).normalized()
    a, b = side * (w * 0.5), up * (h * 0.5)
    return new_bm([p0 - a - b, p0 + a - b, p0 + a + b, p0 - a + b, p1 - a - b, p1 + a - b, p1 + a + b, p1 - a + b],
                  [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])


def g_tube(path, r, sides=3):
    """Thin open-ended tube (ropes, guy-lines, pipes)."""
    pts = [Vector(p) for p in path]
    verts, faces = [], []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(Vector((0, 0, 1)))
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        up = side.cross(d)
        for k in range(sides):
            a = math.tau * k / sides
            verts.append(p + (side * math.cos(a) + up * math.sin(a)) * r)
    for i in range(len(pts) - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    return new_bm(verts, faces)


def g_sheet(rows, wrap=False):
    """Quad sheet through rows of points (terrain, cliffs, canvas, vaults)."""
    n = len(rows[0])
    verts = [p for row in rows for p in row]
    faces = []
    for r in range(len(rows) - 1):
        for c in range(n if wrap else n - 1):
            a, b = r * n + c, r * n + (c + 1) % n
            faces.append((a, b, b + n, a + n))
    return new_bm(verts, faces)


def g_grid(x0, x1, nx, y0, y1, ny, zfn):
    return g_sheet([[V(lerp(x0, x1, i / nx), lerp(y0, y1, j / ny), zfn(lerp(x0, x1, i / nx), lerp(y0, y1, j / ny))) for i in range(nx + 1)] for j in range(ny + 1)])


def ngon(cx, cy, r, sides, rot=0.0):
    return [(cx + r * math.cos(math.radians(rot) + math.tau * k / sides), cy + r * math.sin(math.radians(rot) + math.tau * k / sides)) for k in range(sides)]


def g_prism(poly, z0, z1, top_scale=1.0, shift=(0.0, 0.0), tilt=(0.0, 0.0), cap_bottom=False):
    """Upright prism on a 2D outline. tilt slopes the top face (rise per metre in x and y)."""
    n = len(poly)
    cx, cy = sum(p[0] for p in poly) / n, sum(p[1] for p in poly) / n
    verts = [V(x, y, z0) for x, y in poly]
    for x, y in poly:
        tx, ty = cx + (x - cx) * top_scale + shift[0], cy + (y - cy) * top_scale + shift[1]
        verts.append(V(tx, ty, z1 + (tx - cx) * tilt[0] + (ty - cy) * tilt[1]))
    faces = [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)]
    faces.append(tuple(range(n, 2 * n)))
    if cap_bottom:
        faces.append(tuple(reversed(range(n))))
    return new_bm(verts, faces)


def g_spike(cx, cy, z, r, length, sides=5, rnd=None, lean=(0.0, 0.0)):
    """Icicle or stalactite hanging from (cx, cy, z); a negative length makes it stand (stalagmite)."""
    rnd = rnd or random.Random(0)
    rot = rnd.uniform(0, 360)
    verts = [V(x, y, z) for x, y in ngon(cx, cy, r, sides, rot)]
    mid = [(cx + lean[0] * 0.45 + (x - cx) * 0.52 * rnd.uniform(0.8, 1.2), cy + lean[1] * 0.45 + (y - cy) * 0.52 * rnd.uniform(0.8, 1.2)) for x, y in ngon(cx, cy, r, sides, rot + 20)]
    verts += [V(x, y, z - length * 0.45) for x, y in mid]
    verts.append(V(cx + lean[0], cy + lean[1], z - length))
    faces = [(k, (k + 1) % sides, sides + (k + 1) % sides, sides + k) for k in range(sides)]
    faces += [(sides + k, sides + (k + 1) % sides, 2 * sides) for k in range(sides)]
    return new_bm(verts, faces)


def g_rock(c, radii, seed, sub=2, amp=0.32):
    """Angular boulder: a coarse sphere pushed around by noise. Left faceted on purpose."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    for v in bm.verts:
        d = v.co.normalized()
        k = 1.0 + amp * (f3(d.x * 1.6 + seed, d.y * 1.6 - seed, d.z * 1.6, seed) - 0.5) * 2.0
        v.co = Vector((c[0] + d.x * radii[0] * k, c[1] + d.y * radii[1] * k, c[2] + d.z * radii[2] * k))
    bm.verts.index_update()
    return bm


def pent(cx, cz, r, rot=90.0):
    """Five points in the x/z (wall) plane, apex up."""
    return [(cx + r * math.cos(math.radians(rot) + math.tau * k / 5), cz + r * math.sin(math.radians(rot) + math.tau * k / 5)) for k in range(5)]


def g_star(cx, cz, y0, radius, inner=0.40, peak=0.20, rim=0.05, rot=90.0):
    """Five-pointed star carved in relief on a wall facing the camera (-y). Each ray is ridged to a centre peak."""
    verts = [V(cx, y0 - peak, cz)]
    outline, base = [], []
    for k in range(10):
        r = radius if k % 2 == 0 else radius * inner
        a = math.radians(rot) + math.tau * k / 10
        outline.append(V(cx + r * math.cos(a), y0 - rim, cz + r * math.sin(a)))
        base.append(V(cx + (r + rim) * math.cos(a), y0, cz + (r + rim) * math.sin(a)))
    verts += outline + base
    faces = []
    for k in range(10):
        n = (k + 1) % 10
        faces.append((0, 1 + k, 1 + n))
        faces.append((1 + k, 11 + k, 11 + n, 1 + n))
    bm = new_bm(verts, faces)
    sh = bm.verts.layers.float.new("sh")
    for v in bm.verts:
        v[sh] = 1.0
    bm.verts.ensure_lookup_table()
    for k in range(1, 10, 2):
        bm.verts[1 + k][sh] = 0.40      # the valleys between the rays are painted dark
        bm.verts[11 + k][sh] = 0.30
    return bm


def g_pent_recess(cx, cz, y0, r_out, r_in, depth, border=0.16, proud=0.07, rot=90.0, part="all"):
    """Pentagonal panel sunk into a wall: raised rim, sloped reveal, shadowed floor."""
    rings = [(r_out + border, y0), (r_out + border * 0.45, y0 - proud), (r_out, y0 - proud), (r_in, y0 + depth)]
    verts = [V(x, y, z) for r, y in rings for x, z in pent(cx, cz, r, rot)]
    verts.append(V(cx, y0 + depth, cz))
    faces = []
    for i in range(3):          # part: "rim" = the raised border only, "well" = the reveal and floor only
        if (part == "rim" and i == 2) or (part == "well" and i < 2):
            continue
        for k in range(5):
            a, b = i * 5 + k, i * 5 + (k + 1) % 5
            faces.append((a, b, b + 5, a + 5))
    if part != "rim":
        faces += [(15 + k, 15 + (k + 1) % 5, 20) for k in range(5)]
    bm = new_bm(verts, faces)
    sh = bm.verts.layers.float.new("sh")
    for v in bm.verts:
        v[sh] = lerp(1.0, 0.16, sstep(y0 - 0.01, y0 + depth, v.co.y))
    return bm


def g_drum(r, h, flutes=8, broken=0.0, rnd=None, cap_top=True, cap_bottom=False):
    """One fluted column drum standing on z = 0 at the origin. broken > 0 shears and chews the top."""
    rnd = rnd or random.Random(0)
    n = flutes * 2
    phase = rnd.uniform(0, math.tau)
    verts, faces = [], []
    levels = [(0.0, 0.93), (0.07, 1.0), (h - 0.07, 1.0), (h, 0.93)]
    for li, (z, k) in enumerate(levels):
        for i in range(n):
            a = math.tau * i / n
            rr = r * k * (1.0 if i % 2 == 0 else 0.84)
            zz = z
            if broken > 0.0 and li >= 2:
                zz = z - h * broken * (0.5 + 0.5 * math.sin(a + phase)) - rnd.uniform(0, 0.12 * broken * h)
            verts.append(V(rr * math.cos(a), rr * math.sin(a), max(zz, 0.1)))
    for li in range(3):
        for i in range(n):
            a, b = li * n + i, li * n + (i + 1) % n
            faces.append((a, b, b + n, a + n))
    if cap_top:
        top = len(verts)
        verts.append(V(0, 0, sum(v.z for v in verts[3 * n:4 * n]) / n - (0.15 * h * broken)))
        faces += [(3 * n + i, 3 * n + (i + 1) % n, top) for i in range(n)]
    if cap_bottom:
        bot = len(verts)
        verts.append(V(0, 0, 0))
        faces += [((i + 1) % n, i, bot) for i in range(n)]
    return new_bm(verts, faces)


def g_drift(cx, cy, length, width, height, rz=0.0, seed=0):
    """Snowdrift: a blunt windward nose and a long lee tail (wind blows toward +x)."""
    rings, segs = 4, 10
    rows = []
    for j in range(rings + 1):
        rho = 1.0 - j / rings
        row = []
        for i in range(segs):
            a = math.tau * i / segs
            stretch = 1.0 + 0.9 * max(0.0, math.cos(a))
            wob = 1.0 + 0.18 * (n3(math.cos(a) * 2 + seed, math.sin(a) * 2, seed * 0.7, seed) - 0.5)
            row.append(V(math.cos(a) * rho * length * 0.5 * stretch * wob, math.sin(a) * rho * width * 0.5 * wob, height * (1 - rho * rho) ** 0.8 - 0.03))
        rows.append(row)
    bm = g_sheet(rows, wrap=True)
    return xf(bm, loc=(cx, cy, 0.0), rz=rz)


def g_sastruga(cx, cy, length, width, height, rz=0.0, rnd=None):
    """Wind-carved snow ridge: gentle windward slope, sharp crest, undercut lee lip."""
    rnd = rnd or random.Random(0)
    rows, stations = [], 7
    for i in range(stations):
        t = i / (stations - 1)
        k = math.sin(t * math.pi) ** 0.6 * rnd.uniform(0.7, 1.0)
        x = (t - 0.5) * length
        w = width * (0.35 + 0.65 * k)
        rows.append([V(x, -w * 0.5, -0.02), V(x + rnd.uniform(-0.05, 0.05), w * 0.12, height * k + 0.01), V(x, w * 0.30, height * k * 0.55), V(x, w * 0.24, -0.02)])
    return xf(g_sheet(rows), loc=(cx, cy, 0.0), rz=rz)


def g_peak(cx, cy, r, z0, z1, seed, sides=11, rings=7):
    """A mountain of madness: a ragged, ribbed pinnacle."""
    verts, faces = [], []
    for j in range(rings):
        t = j / rings
        ox = (f3(t * 2.0, seed, 0.3, seed) - 0.5) * r * 0.5 * t
        oy = (f3(t * 2.0, seed, 5.1, seed + 3) - 0.5) * r * 0.3 * t
        for i in range(sides):
            a = math.tau * i / sides
            rib = 0.22 * math.sin(a * 3 + seed) + 0.14 * math.sin(a * 5 + seed * 2.3)
            rr = r * (1 - t) ** 0.85 * (1.0 + rib * (0.4 + t) + 0.30 * (f3(math.cos(a) * 1.5 + seed, math.sin(a) * 1.5, t * 3, seed) - 0.5))
            jag = (hash3(i, j, seed, 5) - 0.5) * (z1 - z0) * 0.07 if j else 0.0
            verts.append(V(cx + ox + rr * math.cos(a), cy + oy + rr * math.sin(a) * 0.8, z0 + (z1 - z0) * t ** 0.9 + jag))
    for j in range(rings - 1):
        for i in range(sides):
            a, b = j * sides + i, j * sides + (i + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    apex = len(verts)
    verts.append(V(cx + (f3(seed, 1.0, 0.3, seed) - 0.5) * r * 0.4, cy, z1))
    faces += [((rings - 1) * sides + i, (rings - 1) * sides + (i + 1) % sides, apex) for i in range(sides)]
    return new_bm(verts, faces)


def g_ridge(x0, x1, y0, ncol, strata, crest, seed, setback=0.38, wander=0.7, z_bottom=-1.0):
    """Stratified cliff facing the camera: level beds stepping back, each ledge wide enough to hold snow,
    under a jagged crest line. crest(x) -> height of the top at x."""
    steps = [0.0]
    for k in range(strata):
        steps.append(steps[-1] + setback * (0.35 + 1.3 * hash3(k, seed, 1, 9)))
    rows = []
    for k in range(strata):
        for end in (0, 1):
            t = (k + end * 0.94) / strata
            row = []
            for i in range(ncol + 1):
                x = lerp(x0, x1, i / ncol)
                z = lerp(z_bottom, crest(x), t)
                y = y0 + steps[k] + end * 0.10 + wander * (f3(x * 0.30, k * 0.6, seed * 1.3, seed) - 0.5) * 2.0
                xj = x + (0.30 * (hash3(i, k, seed, 3) - 0.5) if 0 < i < ncol else 0.0)
                row.append(V(xj, y, z))
            rows.append(row)
    rows.append([V(p.x, p.y + 1.4, p.z - 0.5) for p in rows[-1]])      # the crest has a back to it
    return g_sheet(rows)


def jagged(base, amp, seed, freq=0.22):
    """A crest line of sharp teeth and sudden notches."""
    def fn(x):
        a = (1 - abs(2 * n3(x * freq, seed, 0.5, seed) - 1)) ** 1.5
        b = (1 - abs(2 * n3(x * freq * 2.7, seed, 3.5, seed + 1) - 1)) ** 2.0
        notch = 0.22 if n3(x * freq * 4.1, seed, 7.5, seed + 2) > 0.64 else 0.0
        return base + amp * max(0.0, 0.65 * a + 0.35 * b - notch)
    return fn


# ---------------------------------------------------------------------------
# A bay: parts -> objects -> exact bounds -> .glb
# ---------------------------------------------------------------------------
class Bay:
    def __init__(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.name = name
        self.parts = {}

    def part(self, name):
        if name not in self.parts:
            self.parts[name] = Part(name)
        return self.parts[name]

    def finish(self):
        lo_t, hi_t = (Vector(v) for v in TARGET_BOUNDS[self.name])
        objs, tris = [], 0
        for p in self.parts.values():
            if not p.bm.faces:
                continue
            me = bpy.data.meshes.new(p.name)
            p.bm.to_mesh(me)
            p.bm.free()
            for m in p.mats:
                me.materials.append(material(m))
            me.color_attributes.active_color = me.color_attributes["Col"]
            me.color_attributes.render_color_index = me.color_attributes.find("Col")
            obj = bpy.data.objects.new(p.name, me)
            bpy.context.scene.collection.objects.link(obj)
            objs.append(obj)
        # Fit the old bounding box exactly. Each axis is stretched separately on either side of the
        # origin, so the origin and the floor (z = 0) do not move. The factors should all be near 1.
        lo = Vector((min(v.co[i] for o in objs for v in o.data.vertices) for i in range(3)))
        hi = Vector((max(v.co[i] for o in objs for v in o.data.vertices) for i in range(3)))
        neg, pos = [1.0] * 3, [1.0] * 3
        for i in range(3):
            if abs(lo_t[i]) > 0.01:
                neg[i] = lo_t[i] / lo[i]
            else:       # the old kit started on the origin plane here: trim anything that pokes through it
                assert abs(lo[i] - lo_t[i]) < 0.1, f"{self.name}: axis {i} should start at {lo_t[i]}, starts at {lo[i]:.3f}"
                for o in objs:
                    for v in o.data.vertices:
                        v.co[i] = max(v.co[i], lo_t[i])
            pos[i] = hi_t[i] / hi[i]
            for k in (neg[i], pos[i]):
                assert 0.90 <= k <= 1.11, f"{self.name}: axis {i} would need a {k:.3f}x stretch to fit; fix the layout instead"
        for o in objs:
            for v in o.data.vertices:
                v.co = Vector((v.co[i] * (pos[i] if v.co[i] >= 0.0 else neg[i]) for i in range(3)))
            o.data.update()
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
            # the walking lane stays clear
            xs = [v.co.x for v in o.data.vertices]
            ys = [v.co.y for v in o.data.vertices]
            zs = [v.co.z for v in o.data.vertices]
            if self.name != "prop_alcove" and max(xs) - min(xs) < 10.0 and max(zs) > LANE_MAX_H and min(zs) < 0.5:
                assert min(ys) >= LANE_BACK_Y, f"{self.name}/{o.name} stands in the walking lane (front edge y = {min(ys):.2f})"
        assert tris < TRI_BUDGET, f"{self.name}: {tris} triangles is over the {TRI_BUDGET} budget"
        out = os.path.join(OUT_DIR, self.name + ".glb")
        want = dict(filepath=out, export_format="GLB", export_yup=True, export_apply=True, export_materials="EXPORT",
                    export_cameras=False, export_lights=False, export_draco_mesh_compression_enable=False,
                    export_image_format="JPEG", export_image_quality=90, export_jpeg_quality=90,
                    export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True,
                    export_tangents=False, export_animations=False)
        known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
        bpy.ops.export_scene.gltf(**{k: v for k, v in want.items() if k in known})
        stretch = ", ".join(f"{a:.3f}/{b:.3f}" for a, b in zip(neg, pos))
        print(f"[OK] {self.name + '.glb':18s} {tris:6d} tris, {len(objs):2d} nodes, {os.path.getsize(out) / 1048576.0:5.2f} MB, fit -/+ per axis: {stretch}")
        return tris


# ---------------------------------------------------------------------------
# Shared set pieces
# ---------------------------------------------------------------------------
def build_elder_city(bay, y0, k):
    """The far city on the horizon: five-sided towers, bridges between them, lit slits. k scales its height."""
    city = bay.part("ElderCity_Towers")
    slits = bay.part("ElderCity_Slits")
    towers = [(-13.6, 2.1, 18.8, 0.6), (-6.4, 2.6, 23.0, -1.0), (0.1, 2.8, 26.0, 0.4), (6.8, 2.3, 21.7, -1.1), (13.7, 1.85, 18.1, 0.5)]
    for i, (x, r, h, dy) in enumerate(towers):
        h *= k
        y = y0 + dy
        z = -1.5
        for tier, (frac, rr) in enumerate(((0.46, 1.0), (0.26, 0.78), (0.16, 0.56))):
            z1 = z + (h + 1.5) * frac
            city.add(g_prism(ngon(x, y, r * rr, 5, 90 + i * 17), z, z1, top_scale=0.90), "ElderCity_Obsidian")
            z = z1
        city.add(g_prism(ngon(x, y, r * 0.5, 5, 90 + i * 17), z, -1.5 + (h + 1.5), top_scale=0.04), "ElderCity_Obsidian")
        if i in (1, 2, 3):
            zs = h * 0.47
            slits.add(g_block(x - 0.09, x + 0.09, y - r - 0.12, y - r + 0.3, zs, zs + h * 0.22, bevel=0.0), "ElderCity_Slit")
    for (xa, xb, z) in ((-5.0, -1.4, 15.2), (1.6, 5.6, 13.8), (-12.2, -8.0, 10.5), (8.4, 12.4, 9.8)):
        city.add(g_block(xa, xb, y0 - 0.4, y0 + 0.4, z * k, z * k + 0.9 * k, bevel=0.0, shift=(0.0, 0.0)), "ElderCity_Obsidian")


def build_wall(part, rnd, x0, x1, y_back, opening=None, proud=0.16, z_top=16.64, z_bottom=-9.435):
    """Cyclopean wall of beveled trapezoidal blocks in level courses. The joints lean, no two blocks match,
    and the courses grow toward the top. opening: (x0, x1, z0, z1) left clear for a gate or panel,
    its z range must fall on course lines. The wall fades to black overhead."""
    courses = [0.85, 0.85, 1.35, 1.35, 1.20, 1.30, 1.50, 2.20, 3.00, 3.04]
    gap = 0.035

    def shade(co):
        return lerp(1.0, 0.25, sstep(5.2, 10.0, co.z)) * lerp(0.62, 1.0, sstep(0.0, 0.9, co.z))

    # the black behind the joints, which also carries the wall down and up to the old bounds
    part.add(new_bm([V(x0, y_back, z_bottom), V(x1, y_back, z_bottom), V(x1, y_back, z_top), V(x0, y_back, z_top)], [(0, 1, 2, 3)]),
             "ElderMasonry", shade=0.03, closed=False, hint=(0, -1, 0))
    z = 0.0
    for ci, ch in enumerate(courses):
        z1 = z + ch
        spans = [(x0, x1)]
        if opening and z < opening[3] - 0.01 and z1 > opening[2] + 0.01:
            spans = [(x0, opening[0]), (opening[1], x1)]
        for (sx0, sx1) in spans:
            x, lean_prev = sx0, 0.0
            while x < sx1 - 0.05:
                w = rnd.uniform(1.6, 3.0) * (1.0 + 0.10 * ci)
                xn = x + w
                lean = rnd.uniform(-0.20, 0.20) * min(1.0, ch)
                if xn > sx1 - 1.1:
                    xn, lean = sx1, 0.0
                yf = y_back - 0.55 - rnd.uniform(0.0, proud)
                lean_y = rnd.uniform(-0.03, 0.05)
                corners = [(x + gap, yf, z + gap), (xn - gap, yf, z + gap), (xn - gap, y_back, z + gap), (x + gap, y_back, z + gap),
                           (x + lean_prev + gap, yf + lean_y, z1 - gap), (xn + lean - gap, yf + lean_y, z1 - gap),
                           (xn + lean - gap, y_back, z1 - gap), (x + lean_prev + gap, y_back, z1 - gap)]
                tone = rnd.uniform(0.46, 0.66)
                part.add(g_hexa(corners, bevel=0.07 if z < 8.0 else 0.0, drop=(0, 1, 0)), "ElderMasonry", shade=tone, shadefn=shade,
                         top="FrostRime" if z1 < 6.0 else None, top_n=0.8)
                x, lean_prev = xn, lean
        z = z1


def build_frieze(part, cx, cz, y_wall, radius, seams=None):
    """A star-relief panel: pentagonal recess, ridged five-pointed star, centre boss."""
    depth = 0.34
    # the raised border is rimed with frost, so the panel reads as a pale pentagon in the dark
    part.add(g_pent_recess(cx, cz, y_wall, radius * 1.42, radius * 1.22, depth, part="rim"), "FrostRime", closed=False, hint=(0, -1, 0), shade=0.8)
    part.add(g_pent_recess(cx, cz, y_wall, radius * 1.42, radius * 1.22, depth, part="well"), "ElderMasonry", closed=False, hint=(0, -1, 0))
    part.add(g_star(cx, cz, y_wall + depth, radius, inner=0.40, peak=depth + 0.12), "ElderMasonry", closed=False, hint=(0, -1, 0))
    boss = g_prism(ngon(0, 0, radius * 0.16, 5, 90), 0.0, 0.10, top_scale=0.6)
    part.add(xf(boss, loc=(cx, y_wall - 0.10, cz), rx=90), "ElderMasonry")
    if seams is not None:
        for k in range(5):
            a = math.radians(90) + math.tau * k / 5
            tip = V(cx + radius * 0.92 * math.cos(a), y_wall + depth - 0.07, cz + radius * 0.92 * math.sin(a))
            seams.add(g_beam(V(cx, y_wall - 0.13, cz), tip, 0.035), "CrimsonSeam")


def build_icicles(part, rnd, spots, mat="SeracIce"):
    for (x, y, z, length) in spots:
        part.add(g_spike(x, y, z, rnd.uniform(0.045, 0.085), length, 5, rnd), mat, closed=False, hint=None, shade=1.0)


def build_column(part, rnd, x, y, r, heights, broken_top=0.0, lean=0.0):
    """Fluted monolith column of stacked drums, each a shade and a twist off its neighbour."""
    z = -0.05
    for i, h in enumerate(heights):
        last = i == len(heights) - 1
        bm = g_drum(r * (1.0 - 0.025 * i), h, 8, broken_top if last else 0.0, rnd, cap_top=True)
        xf(bm, loc=(x + rnd.uniform(-0.04, 0.04), y + rnd.uniform(-0.04, 0.04), z), rz=rnd.uniform(0, 45), ry=lean)
        part.add(bm, "ElderMasonry", shade=rnd.uniform(0.75, 1.0), closed=False, hint=None, ao=0.4 if i == 0 else 0.0,
                 top="FrostRime" if last else None, top_n=0.75, shadefn=lambda co: lerp(1.0, 0.35, sstep(4.6, 8.5, co.z)))
        z += h * (1.0 - (broken_top * 0.5 if last else 0.0))
    return z


def lying_drum(part, rnd, x, y, r, length, rz):
    bm = g_drum(r, length, 8, 0.35, rnd, cap_top=True, cap_bottom=True)
    xf(bm, loc=(x, y, r * 0.86), rz=rz, ry=90)
    part.add(bm, "ElderMasonry", shade=rnd.uniform(0.8, 1.0), closed=False, hint=None, top="FrostRime", top_n=0.8, ao=0.45)


def paved_floor(bay, x_half, rnd_seed):
    """Elder paving: flat in the walking lane, heaved a little behind it, dark at the foot of the wall."""
    def z(x, y):
        return -0.02 - 0.05 * n3(x * 0.5, y * 0.5, 1.0, rnd_seed) * sstep(-2.6, -1.0, y)
    bay.part("Floor_Paving").add(g_grid(-x_half, x_half, 22, -6.221, 8.221, 10, z), "ElderPaving", closed=False, hint=(0, 0, 1),
                                 shade=0.62, shadefn=lambda co: lerp(1.0, 0.5, sstep(0.5, 3.2, co.y)))


# ---------------------------------------------------------------------------
# env_camp.glb - Lake's Base Camp
# ---------------------------------------------------------------------------
def ridge_tent(bay, name, cx, cy, length, depth, height, rz, rnd, door=True):
    """Ribbed ridge tent: canvas pulled over a row of frames, sagging between them, with guy-lines to pegs."""
    part = bay.part(name)
    bays, wall = 4, 0.55
    prof = [(-depth / 2, 0.0), (-depth / 2 + 0.05, wall), (-depth * 0.24, wall + (height - wall) * 0.56), (0.0, height),
            (depth * 0.24, wall + (height - wall) * 0.56), (depth / 2 - 0.05, wall), (depth / 2, 0.0)]
    rows = []
    stations = bays * 2 + 1
    for s in range(stations):
        x = -length / 2 + length * s / (stations - 1)
        rib = s % 2 == 0
        row = []
        for pi, (py, pz) in enumerate(prof):
            sag = 0.0 if rib else (0.10 if pi in (2, 4) else 0.05 if pi in (1, 5) else 0.03)
            sign = -1 if py < 0 else (1 if py > 0 else 0)
            row.append(V(x, py - sign * sag, pz - (sag * 0.7 if pi == 3 else sag * 0.4) + (0.025 if rib else 0.0)))
        rows.append(row)
    bm = g_sheet(rows)
    sh = bm.verts.layers.float.new("sh")
    for i, v in enumerate(bm.verts):
        v[sh] = 1.0 if (i // len(prof)) % 2 == 0 else 0.62       # the sagging panels sit in shadow between lit ribs
    tr = dict(loc=(cx, cy, -0.04), rz=rz)
    part.add(xf(bm, **tr), "TentCanvas", closed=False, hint=(0, 0, 1), ao=0.35)
    for end in (-1, 1):
        gable = new_bm([V(end * length / 2, py, pz) for py, pz in prof], [tuple(range(len(prof)))])
        part.add(xf(gable, **tr), "TentCanvas", closed=False, hint=(end * math.cos(math.radians(rz)), end * math.sin(math.radians(rz)), 0), shade=0.7, ao=0.35)
    if door:
        dx = length * 0.12
        flap = new_bm([V(dx - 0.42, -depth / 2 - 0.02, 0.0), V(dx + 0.42, -depth / 2 - 0.02, 0.0), V(dx, -depth * 0.30, 1.42)], [(0, 1, 2)])
        part.add(xf(flap, **tr), "TentDark", closed=False, hint=(0, -1, 0.3))
        fold = new_bm([V(dx + 0.42, -depth / 2 - 0.03, 0.0), V(dx + 0.80, -depth / 2 - 0.10, 0.0), V(dx + 0.06, -depth * 0.31, 1.36)], [(0, 1, 2)])
        part.add(xf(fold, **tr), "TentCanvas", closed=False, hint=(0, -1, 0.3), shade=1.0)
    # ridge pole ends, guy-lines and pegs
    part.add(xf(g_beam(V(-length / 2 - 0.22, 0, height + 0.01), V(length / 2 + 0.22, 0, height + 0.01), 0.05), **tr), "SledgeTimber")
    for s in range(0, stations, 2):
        x = -length / 2 + length * s / (stations - 1)
        for side in (-1, 1):
            a, b = V(x, side * (depth / 2 - 0.05), wall), V(x + rnd.uniform(-0.1, 0.1), side * (depth / 2 + 0.95), 0.0)
            part.add(xf(g_tube([a, b], 0.017, 3), **tr), "Rope", closed=False)
            part.add(xf(g_beam(b + V(0, -side * 0.05, -0.05), b + V(0, side * 0.06, 0.16), 0.04), **tr), "SledgeTimber")
    for end in (-1, 1):
        a, b = V(end * length / 2, 0, height), V(end * (length / 2 + 1.5), 0, 0.0)
        part.add(xf(g_tube([a, b], 0.017, 3), **tr), "Rope", closed=False)
    return part


def pyramid_tent(bay, name, cx, cy, r, h, rnd):
    """Polar pyramid tent: four poles crossing above the apex, canvas drawn in between the ribs."""
    part = bay.part(name)
    n = 16
    rows = []
    for (t, k) in ((0.0, 1.0), (0.5, 0.52), (0.93, 0.07)):
        row = []
        for i in range(n):
            a = math.tau * i / n + math.pi / 8
            pull = 1.0 if i % 2 == 0 else 0.88
            row.append(V(cx + r * k * pull * math.cos(a), cy + r * k * pull * math.sin(a), h * t - 0.04))
        rows.append(row)
    bm = g_sheet(rows, wrap=True)
    sh = bm.verts.layers.float.new("sh")
    for i, v in enumerate(bm.verts):
        v[sh] = 1.0 if i % 2 == 0 else 0.6
    part.add(bm, "TentCanvas", closed=False, hint=None, ao=0.35)
    for i in range(4):
        a = math.tau * i / 4 + math.pi / 8
        part.add(g_beam(V(cx + r * math.cos(a), cy + r * math.sin(a), 0.0), V(cx - 0.16 * r * math.cos(a), cy - 0.16 * r * math.sin(a), h * 1.12), 0.05), "SledgeTimber")
    for i in range(0, n, 4):
        a = math.tau * (i + 2) / n + math.pi / 8
        p = V(cx + r * 0.6 * math.cos(a), cy + r * 0.6 * math.sin(a), h * 0.42)
        q = V(cx + (r + 1.0) * math.cos(a), cy + (r + 1.0) * math.sin(a), 0.0)
        part.add(g_tube([p, q], 0.017, 3), "Rope", closed=False)
    part.add(new_bm([V(cx - 0.36, cy - r * 0.93, 0.0), V(cx + 0.36, cy - r * 0.93, 0.0), V(cx, cy - r * 0.60, 1.15)], [(0, 1, 2)]), "TentDark", closed=False, hint=(0, -1, 0.3))


def sledge(bay, name, cx, cy, rz, rnd, loaded=True):
    """Nansen-pattern timber sledge: upswept runners, uprights, cross-bars, slat deck, lashed load."""
    part = bay.part(name)
    tr = dict(loc=(cx, cy, 0.0), rz=rz)
    L, W, deck = 2.7, 0.62, 0.30
    side_pts = [(-L / 2, 0.02), (L * 0.28, 0.02), (L * 0.42, 0.14), (L / 2, 0.42)]
    for side in (-1, 1):
        y = side * W / 2
        for (xa, za), (xb, zb) in zip(side_pts, side_pts[1:]):
            part.add(xf(g_beam(V(xa, y, za), V(xb, y, zb), 0.05, 0.08), **tr), "SledgeTimber", ao=0.4)
        for x in (-1.1, -0.45, 0.2, 0.75):
            part.add(xf(g_beam(V(x, y, 0.05), V(x, y, deck), 0.04), **tr), "SledgeTimber", ao=0.4)
        part.add(xf(g_beam(V(-L / 2, y, deck), V(L * 0.36, y, deck), 0.045), **tr), "SledgeTimber")
        part.add(xf(g_beam(V(L * 0.36, y, deck), V(L / 2, y, 0.42), 0.04), **tr), "SledgeTimber")
    for x in (-1.1, -0.45, 0.2, 0.75):
        part.add(xf(g_beam(V(x, -W / 2, deck), V(x, W / 2, deck), 0.04), **tr), "SledgeTimber")
    part.add(xf(g_beam(V(L / 2, -W / 2, 0.42), V(L / 2, W / 2, 0.42), 0.04), **tr), "SledgeTimber")
    for yy in (-0.2, 0.0, 0.2):
        part.add(xf(g_beam(V(-L / 2, yy, deck + 0.035), V(L * 0.34, yy, deck + 0.035), 0.13, 0.022), **tr), "SledgeTimber")
    if loaded:
        z = deck + 0.05
        part.add(xf(g_block(-1.15, -0.35, -0.27, 0.27, z, z + 0.42, bevel=0.02, jit=0.012, rnd=rnd), **tr), "SledgeTimber", shade=0.9)
        part.add(xf(g_block(-0.28, 0.72, -0.30, 0.30, z, z + 0.52, bevel=0.09, taper_x=0.10, taper_y=0.07, jit=0.03, rnd=rnd), **tr), "TentCanvas", top="FrostRime", top_n=0.9)
        for x in (-0.75, 0.05, 0.5):
            top = z + (0.43 if x < -0.3 else 0.54)
            part.add(xf(g_tube([V(x, -0.33, deck), V(x, -0.30, top), V(x, 0.30, top), V(x, 0.33, deck)], 0.016, 3), **tr), "Rope", closed=False)
    return part


def derrick(bay, cx, cy, rnd):
    """The Pabodie drill: a rusted lattice derrick, crown block, drill string, and its winch."""
    part = bay.part("Pabodie_Derrick")
    H, base, top, levels = 7.6, 1.25, 0.32, 5

    def leg(i, t):
        sx, sy = ((-1, -1), (1, -1), (1, 1), (-1, 1))[i]
        half = lerp(base, top, t)
        return V(cx + sx * half, cy + sy * half, H * t)

    shade = lambda co: lerp(1.0, 0.55, sstep(5.0, 8.0, co.z))
    for i in range(4):
        part.add(g_beam(leg(i, 0.0) - V(0, 0, 0.1), leg(i, 1.0), 0.10), "RustedIron", ao=0.35, shadefn=shade)
    for lv in range(1, levels + 1):
        t0, t1 = (lv - 1) / levels, lv / levels
        for i in range(4):
            j = (i + 1) % 4
            part.add(g_beam(leg(i, t1), leg(j, t1), 0.06), "RustedIron", shadefn=shade)
            a, b = (leg(i, t0), leg(j, t1)) if (lv + i) % 2 == 0 else (leg(j, t0), leg(i, t1))
            part.add(g_beam(a, b, 0.045), "RustedIron", shadefn=shade)
    part.add(g_block(cx - 0.42, cx + 0.42, cy - 0.42, cy + 0.42, H, H + 0.22, bevel=0.03), "RustedIron", top="FrostRime", top_n=0.9, shade=0.7)
    part.add(xf(g_prism(ngon(0, 0, 0.24, 8), -0.07, 0.07, cap_bottom=True), loc=(cx, cy, H + 0.42), rx=90), "RustedIron", shade=0.7)
    part.add(g_tube([V(cx, cy, H + 0.3), V(cx, cy, -0.1)], 0.055, 6), "RustedIron", closed=False)          # drill string
    part.add(g_prism(ngon(cx, cy, 0.20, 6), 0.0, 0.5, top_scale=0.7), "RustedIron", ao=0.4)                # bore collar
    # winch and engine housing on skids beside the tower
    wx = cx - 1.9
    part.add(g_block(wx - 0.55, wx + 0.55, cy - 0.40, cy + 0.40, 0.10, 0.78, bevel=0.04), "RustedIron", ao=0.4, top="FrostRime", top_n=0.9)
    part.add(xf(g_prism(ngon(0, 0, 0.30, 8), -0.34, 0.34, cap_bottom=True), loc=(wx + 0.9, cy, 0.42), ry=90, rz=90), "RustedIron", ao=0.3)
    for yy in (-0.36, 0.36):
        part.add(g_beam(V(wx - 0.8, cy + yy, 0.05), V(wx + 1.3, cy + yy, 0.05), 0.09), "SledgeTimber", ao=0.4)
    part.add(g_tube([V(wx + 0.9, cy, 0.7), V(cx, cy, H + 0.42)], 0.014, 3), "Rope", closed=False)           # hoist cable
    return part


def pennant(bay, cx, cy, height, length, rnd):
    """Wind-whipped expedition pennant on a bamboo staff, snapping toward +x."""
    part = bay.part("Pennant_Staff")
    part.add(g_tube([V(cx, cy, -0.1), V(cx + 0.03, cy, height * 0.5), V(cx + 0.10, cy, height)], 0.028, 5), "SledgeTimber", closed=False, ao=0.3)
    for (a, b) in ((V(cx - 1.3, cy + 0.4, 0), 0.62), (V(cx + 0.9, cy + 0.9, 0), 0.62)):
        part.add(g_tube([a, V(cx + 0.06, cy, height * b)], 0.012, 3), "Rope", closed=False)
    flag = bay.part("Pennant_Flag")
    n, rows = 9, [[], []]
    for i in range(n + 1):
        t = i / n
        wave = math.sin(t * 9.5 + 0.6) * 0.16 * t + math.sin(t * 21.0) * 0.04 * t
        droop = -0.22 * t * t
        half = 0.36 * (1.0 - t) + 0.015
        x = cx + 0.10 + t * length
        rows[0].append(V(x, cy + wave, height - 0.06 + droop + half * 0.25))
        rows[1].append(V(x, cy + wave * 1.25 + 0.03 * t, height - 0.06 + droop - half * 1.75))
    bm = g_sheet(rows)
    sh = bm.verts.layers.float.new("sh")
    for i, v in enumerate(bm.verts):
        v[sh] = 0.55 + 0.45 * (0.5 + 0.5 * math.sin((i % (n + 1)) / n * 9.5 + 2.2))     # light and shade ride the folds
    flag.add(bm, "Pennant", closed=False, hint=(0, -1, 0))


def marker_flag(bay, x, y, h, rnd):
    part = bay.part("Trail_Markers")
    part.add(g_tube([V(x, y, -0.05), V(x + rnd.uniform(-0.08, 0.08), y, h)], 0.014, 3), "SledgeTimber", closed=False)
    part.add(new_bm([V(x, y, h), V(x + 0.34, y + 0.05, h - 0.08), V(x + 0.02, y, h - 0.24)], [(0, 1, 2)]), "MarkerFlag", closed=False, hint=(0, -1, 0))


def ski_plane_wreck(bay):
    """The wrecked Dornier ski-plane behind the tents, nose down in a drift (kept from the first camp)."""
    part = bay.part("SkiPlane_Wreck")
    rings = []
    for (x, z, r) in ((-1.7, 0.15, 0.38), (-0.9, 0.42, 0.62), (0.9, 0.95, 0.62), (2.9, 1.55, 0.42), (4.7, 2.15, 0.16)):
        rings.append([V(x, 3.2 + math.cos(math.tau * k / 8) * r, z + math.sin(math.tau * k / 8) * r * 1.05) for k in range(8)])
    part.add(g_sheet(rings, wrap=True), "SkiPlane_Duralumin", closed=False, hint=None, ao=0.3)
    part.add(new_bm(rings[0], [tuple(range(8))]), "SkiPlane_EngineIron", closed=False, hint=(-1, 0, 0))
    part.add(new_bm(rings[-1], [tuple(range(8))]), "SkiPlane_Duralumin", closed=False, hint=(1, 0, 0))
    part.add(g_hexa([(-0.7, -0.5, 0.25), (0.9, -0.5, 0.35), (1.3, 6.7, 2.45), (-0.4, 6.7, 2.35),
                     (-0.7, -0.5, 0.37), (0.9, -0.5, 0.47), (1.3, 6.7, 2.57), (-0.4, 6.7, 2.47)], bevel=0.03), "SkiPlane_Duralumin")       # the wing, one tip in the snow
    part.add(g_hexa([(-0.95, -0.72, 0.20), (0.35, -0.72, 0.28), (0.45, 0.55, 0.62), (-0.9, 0.55, 0.55),
                     (-0.95, -0.72, 0.34), (0.35, -0.72, 0.42), (0.45, 0.55, 0.76), (-0.9, 0.55, 0.69)], bevel=0.02), "SkiPlane_MiskatonicRed")
    part.add(g_hexa([(3.3, 3.12, 1.6), (4.7, 3.12, 2.1), (4.7, 3.28, 2.1), (3.3, 3.28, 1.6),
                     (4.05, 3.14, 3.05), (4.65, 3.14, 3.14), (4.65, 3.26, 3.14), (4.05, 3.26, 3.05)], bevel=0.0), "SkiPlane_Duralumin")       # fin
    part.add(g_block(4.0, 4.55, 3.10, 3.30, 2.35, 2.75, bevel=0.0), "SkiPlane_MiskatonicRed")
    part.add(g_block(3.6, 4.8, 1.9, 4.5, 1.72, 1.80, bevel=0.0, shift=(0.1, 0.0)), "SkiPlane_Duralumin")                                       # tailplane
    part.add(g_block(1.0, 2.5, 2.52, 2.60, 0.72, 1.20, bevel=0.0, shift=(0.25, 0.0)), "SkiPlane_MiskatonicRed")                                 # fuselage stripe
    for k in range(3):
        a = math.tau * k / 3 + 0.4
        part.add(g_beam(V(-1.82, 3.2, 0.12), V(-1.88, 3.2 + math.cos(a) * 1.05, 0.12 + math.sin(a) * 1.05), 0.16, 0.03), "SkiPlane_EngineIron")
    part.add(g_beam(V(-0.4, 2.6, 0.02), V(1.9, 2.7, 0.05), 0.34, 0.05), "SledgeTimber")                                                          # ski
    part.add(g_beam(V(0.5, 2.7, 0.05), V(0.4, 3.0, 0.6), 0.07), "SkiPlane_EngineIron")
    bay.part("Snowdrifts").add(g_drift(-1.2, 3.6, 3.6, 2.6, 0.75, rz=25, seed=5), "ScouredSnow", smooth=True, closed=False, hint=(0, 0, 1))


def build_camp(bay):
    rnd = random.Random(1931)

    def gz(x, y):
        back = sstep(4.5, 15.0, y)
        lane = 1.0 - sstep(-2.3, -1.2, y)
        behind = back * (0.15 + 1.3 * f3(x * 0.09, y * 0.09, 3.3, 7)) + (1 - lane) * 0.05 * (f3(x * 0.25, y * 0.25, 0.0, 5) - 0.5)
        return behind * (1 - lane) - lane * (0.02 + 0.03 * n3(x * 0.4, y * 0.4, 1.7, 9))

    bay.part("Ground_Snow").add(g_grid(-21.278, 21.278, 38, -12.331, 18.33, 24, gz), "ScouredSnow", smooth=True, closed=False, hint=(0, 0, 1))

    peaks = bay.part("Mountains")
    for i, (x, y, r, z0, z1) in enumerate(((-10.9, 19.75, 10.0, -6.1, 13.7), (-4.7, 16.0, 9.4, -5.6, 12.6), (2.25, 19.1, 12.4, -6.4, 15.3),
                                            (9.5, 17.0, 9.0, -5.85, 12.74), (-0.75, 29.6, 15.5, -7.22, 17.3))):
        peaks.add(g_peak(x, y, r, z0, z1, 11 + i * 7, sides=12, rings=8), "MountainSlate", closed=False, hint=None, top="SnowCap", top_n=0.42,
                  shade=0.78 if i == 4 else 1.0)
    for i, (x, y, r, z1) in enumerate(((-16.5, 13.0, 3.6, 6.2), (15.6, 13.5, 4.2, 7.4), (-7.5, 12.0, 2.8, 5.0), (5.2, 11.5, 3.0, 5.6), (18.6, 17.0, 3.0, 8.5))):
        peaks.add(g_peak(x, y, r, -2.0, z1, 50 + i * 5, sides=8, rings=5), "MountainSlate", closed=False, hint=None, top="SnowCap", top_n=0.42)
    build_elder_city(bay, 30.9, 1.0)

    ski_plane_wreck(bay)
    ridge_tent(bay, "Tent_Main", -4.6, 1.25, 4.6, 3.0, 2.45, 4.0, rnd)
    lamp = bay.part("Tent_Lantern")
    lamp.add(g_beam(V(-2.9, -0.5, -0.05), V(-2.9, -0.5, 1.35), 0.04), "SledgeTimber", ao=0.3)
    lamp.add(g_beam(V(-2.9, -0.5, 1.32), V(-3.2, -0.5, 1.32), 0.03), "SledgeTimber")
    lamp.add(g_prism(ngon(-3.2, -0.5, 0.075, 6), 0.98, 1.24, top_scale=0.7, cap_bottom=True), "Lantern")
    pyramid_tent(bay, "Tent_Polar", -10.2, 3.7, 1.55, 2.5, rnd)
    ridge_tent(bay, "Tent_Stores", 13.9, 4.4, 3.4, 2.4, 1.9, -12.0, rnd, door=False)

    sledge(bay, "Sledge_Loaded", 3.5, 0.35, 11.0, rnd, loaded=True)
    sledge(bay, "Sledge_Empty", -8.4, -0.75, -17.0, rnd, loaded=False)
    stores = bay.part("Stores")
    for (x, y, w, h, rz) in ((5.6, 1.1, 0.62, 0.50, 14), (6.25, 0.55, 0.52, 0.42, -22), (5.75, 1.05, 0.46, 0.40, 31)):
        z0 = 0.50 if rz == 31 else -0.03
        stores.add(xf(g_block(-w / 2, w / 2, -w * 0.38, w * 0.38, 0.0, h, bevel=0.02), loc=(x, y, z0), rz=rz), "SledgeTimber", ao=0.4 if z0 < 0.1 else 0.0, top="FrostRime", top_n=0.9)
    for (x, y) in ((6.9, 1.45), (7.35, 1.05)):
        stores.add(g_prism(ngon(x, y, 0.27, 10), -0.03, 0.80, cap_bottom=False), "RustedIron", ao=0.4, top="FrostRime", top_n=0.9)       # fuel drums
    derrick(bay, 9.0, 3.3, rnd)
    pennant(bay, -1.2, -0.35, 4.3, 1.9, rnd)
    for (x, y, h) in ((1.4, -1.6, 1.25), (-6.3, -1.9, 1.1), (11.6, -1.2, 1.3), (-13.2, -0.4, 1.2), (16.5, 0.6, 1.25)):
        marker_flag(bay, x, y, h, rnd)

    drifts = bay.part("Snowdrifts")
    for i, (x, y, L, W, H, rz) in enumerate(((-1.6, 0.6, 2.6, 1.6, 0.42, 8), (5.3, -0.2, 2.2, 1.3, 0.34, -6), (-11.0, 1.8, 3.0, 1.8, 0.50, 12),
                                              (11.2, 2.0, 2.8, 1.9, 0.52, 5), (-6.9, 3.4, 2.4, 1.5, 0.45, -10), (15.6, 3.2, 3.4, 2.0, 0.55, 9),
                                              (0.9, -1.5, 2.0, 1.0, 0.22, 3), (-15.5, 2.6, 3.6, 2.2, 0.6, -4), (7.4, -1.3, 2.4, 1.1, 0.24, -8))):
        drifts.add(g_drift(x, y, L, W, H, rz, seed=i + 1), "ScouredSnow", smooth=True, closed=False, hint=(0, 0, 1))
    rocks = bay.part("Outcrops")
    for i, (x, y, r) in enumerate(((-13.8, 4.6, 1.3), (17.4, 5.2, 1.5), (3.2, 6.9, 1.1), (-18.5, 1.8, 1.0))):
        rocks.add(g_rock((x, y, r * 0.30), (r * 1.2, r * 0.8, r * 0.75), 20 + i, sub=2), "FrostBasalt", top="FrostRime", top_n=0.6, ao=0.3)


# ---------------------------------------------------------------------------
# env_glacier.glb - Ross Shelf Glacier Pass
# ---------------------------------------------------------------------------
def serac(part, rnd, cx, cy, count, size):
    """A cluster of fractured, leaning ice blocks."""
    for i in range(count):
        w, d, h = size * rnd.uniform(0.5, 0.9), size * rnd.uniform(0.45, 0.75), size * rnd.uniform(1.0, 2.1)
        x, y = cx + rnd.uniform(-size, size) * 0.8, cy + rnd.uniform(-0.4, 0.5) * size
        bm = g_block(-w / 2, w / 2, -d / 2, d / 2, -0.3, h, bevel=0.07, taper_x=w * rnd.uniform(0.05, 0.3), taper_y=d * rnd.uniform(0.05, 0.25),
                     shift=(rnd.uniform(-0.3, 0.3) * w, rnd.uniform(0.0, 0.2) * d), jit=0.10 * size, rnd=rnd)
        xf(bm, loc=(x, max(y, LANE_BACK_Y + d * 0.75 + 0.5), 0.0), rz=rnd.uniform(-30, 30), ry=rnd.uniform(-9, 9))
        part.add(bm, "SeracIce", shade=rnd.uniform(0.75, 1.0), top="ScouredSnow", top_n=0.72, ao=0.35)


def build_glacier(bay):
    rnd = random.Random(1930)

    def gz(x, y):
        lane = 1.0 - sstep(-2.3, -1.2, y)
        behind = sstep(1.0, 9.0, y) * (0.1 + 0.5 * f3(x * 0.12, y * 0.12, 2.0, 3)) + 0.06 * (f3(x * 0.3, y * 0.3, 0, 4) - 0.5)
        return behind * (1 - lane) - lane * (0.02 + 0.03 * n3(x * 0.4, y * 0.4, 2.7, 8))

    bay.part("Ground_Snow").add(g_grid(-16.104, 16.104, 30, -7.623, 10.62, 16, gz), "ScouredSnow", smooth=True, closed=False, hint=(0, 0, 1))

    far = bay.part("Ridge_Far")
    far.add(g_ridge(-16.1, 16.38, 11.5, 22, 5, jagged(8.4, 5.0, 3, 0.16), 3, setback=0.75, wander=1.2, z_bottom=-7.215), "FrostBasalt",
            closed=False, hint=(0, -1, 0.2), top="ScouredSnow", top_n=0.5, shade=0.5)
    mid = bay.part("Ridge_Mid")
    mid.add(g_ridge(-16.1, 16.38, 7.0, 26, 4, jagged(3.4, 3.6, 8, 0.22), 8, setback=0.55, wander=0.9, z_bottom=-1.5), "SeracIce",
            closed=False, hint=(0, -1, 0.2), top="ScouredSnow", top_n=0.5, shade=0.72, shadefn=lambda co: lerp(0.6, 1.0, sstep(0.0, 2.5, co.z)))
    near = bay.part("Ridge_Near")
    near.add(g_ridge(-16.1, 16.38, 4.3, 30, 3, jagged(0.9, 2.2, 15, 0.30), 15, setback=0.36, wander=0.6, z_bottom=-0.6), "SeracIce",
             closed=False, hint=(0, -1, 0.2), top="ScouredSnow", top_n=0.5, shadefn=lambda co: lerp(0.55, 1.0, sstep(0.0, 1.6, co.z)))

    seracs = bay.part("Seracs")
    for (x, y, n, size) in ((-9.4, 1.3, 4, 1.25), (6.9, 0.9, 4, 1.15), (12.8, 2.2, 3, 1.5), (-13.9, 0.4, 3, 1.0), (-2.2, 2.9, 3, 1.3)):
        serac(seracs, rnd, x, y, n, size)

    rocks = bay.part("Basalt_Outcrops")
    for i, (x, y, r, sub) in enumerate(((-5.3, 2.6, 1.7, 3), (1.6, 3.4, 1.9, 3), (9.4, 3.0, 1.5, 3), (-11.9, 3.3, 1.2, 2), (4.4, 1.0, 0.8, 2), (14.6, 0.2, 0.7, 2), (-7.2, 0.3, 0.6, 2))):
        rocks.add(g_rock((x, y, r * 0.42), (r, r * 0.72, r * 1.05), 30 + i * 3, sub=sub, amp=0.42), "FrostBasalt", top="ScouredSnow", top_n=0.55, ao=0.4)

    banks = bay.part("Sastrugi")
    for i in range(14):
        x = -13.6 + i * 2.1 + rnd.uniform(-0.5, 0.5)
        y = rnd.choice((-1.6, -0.6, 0.5, 1.6)) + rnd.uniform(-0.3, 0.3)
        banks.add(g_sastruga(x, y, rnd.uniform(2.2, 3.8), rnd.uniform(0.7, 1.2), rnd.uniform(0.26, 0.5), rz=rnd.uniform(-9, 9), rnd=rnd),
                  "ScouredSnow", closed=False, hint=(0, 0, 1))
    for i, (x, y, L, W, H) in enumerate(((-4.0, 0.0, 3.0, 1.6, 0.4), (8.9, 1.5, 2.6, 1.6, 0.45), (-12.0, 1.9, 2.8, 1.7, 0.5), (2.6, 2.0, 2.6, 1.5, 0.42))):
        banks.add(g_drift(x, y, L, W, H, rnd.uniform(-8, 8), seed=40 + i), "ScouredSnow", smooth=True, closed=False, hint=(0, 0, 1))
    build_elder_city(bay, 20.75, 0.8215)


# ---------------------------------------------------------------------------
# env_ruins.glb / env_ruins_b.glb - Cyclopean Elder Thing ruins
# ---------------------------------------------------------------------------
def architrave(part, rnd, x0, x1, y0, y1, z0, z1, stones):
    """Frost-rimmed architrave: long beveled lintel stones, rime on top, icicles beneath."""
    w = (x1 - x0) / stones
    for i in range(stones):
        a, b = x0 + i * w + 0.03, x0 + (i + 1) * w - 0.03
        part.add(g_block(a, b, y0 - rnd.uniform(0, 0.08), y1, z0, z1, bevel=0.08, jit=0.02, rnd=rnd), "ElderMasonry", shade=rnd.uniform(0.8, 1.0),
                 top="FrostRime", top_n=0.7, shadefn=lambda co: lerp(0.5, 1.0, sstep(z0, z1, co.z)))
    part.add(g_block(x0 - 0.1, x1 + 0.1, y0 - 0.16, y1, z1, z1 + 0.22, bevel=0.05), "ElderMasonry", top="FrostRime", top_n=0.7)         # cornice


def rubble(part, rnd, spots, seed):
    for i, (x, y, r) in enumerate(spots):
        part.add(g_rock((x, y, r * 0.35), (r, r * 0.8, r * 0.7), seed + i, sub=2, amp=0.4), "ElderMasonry", top="FrostRime", top_n=0.7, ao=0.45, shade=0.9)


def frost_dust(bay, spots, seed):
    part = bay.part("Frost_Dust")
    for i, (x, y, L, W, H) in enumerate(spots):
        part.add(g_drift(x, y, L, W, H, 0.0, seed=seed + i), "FrostRime", smooth=True, closed=False, hint=(0, 0, 1))


def build_ruins(bay):
    rnd = random.Random(1908)
    y_wall = 3.72
    paved_floor(bay, 13.227, 3)
    wall = bay.part("Wall_Courses")
    # three frieze panels are let into the wall; the courses stop either side of each
    centres = (-4.4, 0.0, 4.4)
    face = y_wall - 0.60
    # each panel is 2.9 m wide, between the 1.7 m and 4.4 m course lines
    for (a, b, panel) in ((-13.03, -5.85, False), (-5.85, -2.95, True), (-2.95, -1.45, False), (-1.45, 1.45, True),
                          (1.45, 2.95, False), (2.95, 5.85, True), (5.85, 13.03, False)):
        build_wall(wall, rnd, a, b, y_wall, opening=(a, b, 1.7, 4.4) if panel else None)

    friezes = bay.part("Star_Friezes")
    for cx in centres:
        # the slab the star is cut from, set back in its opening
        friezes.add(g_block(cx - 1.42, cx + 1.42, face + 0.18, y_wall, 1.73, 4.37, bevel=0.05, drop=(0, 1, 0)), "ElderMasonry", shade=0.8,
                    shadefn=lambda co: lerp(0.55, 1.0, sstep(1.7, 3.0, co.z)))
        build_frieze(friezes, cx, 3.05, face + 0.18, 0.78)

    arch = bay.part("Architrave")
    for x in (-11.4, -6.6, -2.2, 2.2, 6.6, 11.4):       # pilasters carrying it
        arch.add(g_block(x - 0.55, x + 0.55, 2.55, 3.2, -0.05, 5.0, bevel=0.07, taper_x=0.12, taper_y=0.05), "ElderMasonry", ao=0.4, shade=rnd.uniform(0.8, 1.0))
        arch.add(g_block(x - 0.72, x + 0.72, 2.45, 3.2, 4.72, 5.0, bevel=0.05), "ElderMasonry", shade=0.9)
    architrave(arch, rnd, -12.2, 12.2, 2.42, 3.25, 5.0, 5.85, 5)
    stars = bay.part("Star_Band")
    for i in range(11):
        stars.add(g_star(-10.0 + i * 2.0, 5.42, 2.36, 0.30, inner=0.42, peak=0.09, rim=0.02), "ElderMasonry", closed=False, hint=(0, -1, 0))
    ice = bay.part("Icicles")
    build_icicles(ice, rnd, [(rnd.uniform(-12, 12), rnd.uniform(2.40, 2.6), 5.0, rnd.uniform(0.3, 1.1)) for _ in range(26)])

    drums = bay.part("Fallen_Drums")
    build_column(drums, rnd, -8.3, 0.9, 0.78, [0.95, 0.9], broken_top=0.45)
    build_column(drums, rnd, 7.6, 1.2, 0.72, [1.0, 0.95, 0.8], broken_top=0.55)
    build_column(drums, rnd, -0.2, 1.6, 0.62, [0.7], broken_top=0.5)
    lying_drum(drums, rnd, 2.9, -0.5, 0.36, 1.25, 28)
    lying_drum(drums, rnd, -4.9, -0.9, 0.33, 0.95, -52)
    lying_drum(drums, rnd, 10.6, 0.2, 0.34, 1.1, 75)
    rubble(bay.part("Rubble"), rnd, ((-6.4, 1.6, 0.55), (4.9, 1.9, 0.6), (-11.2, 0.9, 0.5), (0.9, 0.2, 0.3), (9.2, -1.2, 0.28), (-2.6, -1.6, 0.25)), 60)
    # glacier ice has broken in through the far left corner
    serac(bay.part("Ice_Intrusion"), rnd, -11.6, 1.9, 3, 1.1)
    frost_dust(bay, ((-9.6, 2.2, 3.0, 1.4, 0.22), (3.4, 2.3, 3.4, 1.2, 0.2), (8.9, 2.1, 2.6, 1.3, 0.24), (-3.0, 2.2, 2.4, 1.2, 0.18)), 70)


def build_ruins_b(bay):
    rnd = random.Random(1909)
    y_wall = 3.96
    paved_floor(bay, 13.828, 5)
    wall = bay.part("Wall_Courses")
    build_wall(wall, rnd, -13.68, -1.45, y_wall)
    build_wall(wall, rnd, -1.45, 2.45, y_wall, opening=(-1.45, 2.45, 1.7, 5.6))
    build_wall(wall, rnd, 2.45, 13.68, y_wall)
    face = y_wall - 0.60
    friezes = bay.part("Star_Friezes")
    friezes.add(g_block(-1.42, 2.42, face + 0.2, y_wall, 1.73, 5.57, bevel=0.06, drop=(0, 1, 0)), "ElderMasonry", shade=0.8,
                shadefn=lambda co: lerp(0.5, 1.0, sstep(1.7, 3.4, co.z)))
    build_frieze(friezes, 0.5, 3.6, face + 0.2, 1.12)
    for i, x in enumerate((-10.5, -8.3, 8.6, 10.8)):
        friezes.add(g_star(x, 3.0, face - 0.17, 0.42, inner=0.42, peak=0.10, rim=0.02), "ElderMasonry", closed=False, hint=(0, -1, 0))

    cols = bay.part("Colonnade")
    tops = []
    for (x, y, hs, broken) in ((-5.2, 2.2, [1.5, 1.45, 1.5, 1.45], 0.0), (-1.4, 2.25, [1.5, 1.5, 1.45, 1.45], 0.0),
                               (2.4, 2.2, [1.5, 1.45, 1.4], 0.5), (5.75, 2.2, [1.5, 1.5, 1.45, 1.35], 0.3)):
        tops.append(build_column(cols, rnd, x, y, 0.95, hs, broken_top=broken))
        cols.add(g_block(x - 1.25, x + 1.25, y - 1.2, y + 1.2, -0.06, 0.26, bevel=0.06, taper_x=0.1, taper_y=0.1), "ElderMasonry", ao=0.5, shade=0.85)     # plinth
    arch = bay.part("Architrave")
    for x in (-5.2, -1.4):      # capitals
        arch.add(g_block(x - 1.2, x + 1.2, 1.1, 3.3, 5.82, 6.12, bevel=0.07, taper_x=-0.1, taper_y=-0.08), "ElderMasonry", shade=0.6)
    architrave(arch, rnd, -6.5, -0.1, 1.2, 3.2, 6.12, 6.85, 2)
    build_icicles(bay.part("Icicles"), rnd, [(rnd.uniform(-6.3, -0.3), rnd.uniform(1.2, 1.5), 6.12, rnd.uniform(0.35, 1.3)) for _ in range(16)])
    # the other half of the architrave has come down and leans on the broken column
    fallen = g_block(-1.6, 1.6, -0.5, 0.5, -0.36, 0.36, bevel=0.08, jit=0.04, rnd=rnd)
    arch.add(xf(fallen, loc=(4.0, 1.35, 1.55), ry=-38, rz=6), "ElderMasonry", top="FrostRime", top_n=0.75, ao=0.4)

    drums = bay.part("Fallen_Drums")
    lying_drum(drums, rnd, 8.9, 0.6, 0.72, 1.4, 20)
    lying_drum(drums, rnd, -8.6, 0.2, 0.7, 1.2, -35)
    lying_drum(drums, rnd, 0.8, -0.3, 0.42, 0.9, 64)
    build_column(drums, rnd, 11.4, 1.6, 0.8, [1.2], broken_top=0.6)
    build_column(drums, rnd, -11.6, 1.9, 0.8, [1.3, 1.1], broken_top=0.5)
    rubble(bay.part("Rubble"), rnd, ((7.0, 1.4, 0.5), (-3.3, 0.3, 0.32), (3.3, -1.0, 0.3), (-9.9, 1.9, 0.45), (10.0, -1.4, 0.26)), 80)
    frost_dust(bay, ((-3.3, 2.6, 3.0, 1.3, 0.2), (7.8, 2.6, 3.0, 1.2, 0.22), (-10.4, 2.8, 2.6, 1.0, 0.2), (0.6, 2.6, 2.2, 0.9, 0.16)), 90)


# ---------------------------------------------------------------------------
# env_gate.glb - Five-Pointed Star Gate
# ---------------------------------------------------------------------------
def build_gate(bay):
    rnd = random.Random(1907)
    y_wall = 4.01
    paved_floor(bay, 13.227, 7)
    wall = bay.part("Wall_Courses")
    build_wall(wall, rnd, -13.03, -3.9, y_wall)
    build_wall(wall, rnd, -3.9, 3.9, y_wall, opening=(-3.9, 3.9, 0.0, 6.9))
    build_wall(wall, rnd, 3.9, 13.03, y_wall)

    # The archway: a pentagon of ten cyclopean stones, apex up, base on the threshold.
    cz, R, r_in, y_front, y_back = 2.87, 3.55, 2.52, 2.05, 3.06
    gate = bay.part("Gate_Arch")
    outer, inner = pent(0.0, cz, R), pent(0.0, cz, r_in)
    for k in range(5):
        n = (k + 1) % 5
        om = ((outer[k][0] + outer[n][0]) / 2, (outer[k][1] + outer[n][1]) / 2)
        im = ((inner[k][0] + inner[n][0]) / 2, (inner[k][1] + inner[n][1]) / 2)
        for (oa, ob, ia, ib) in ((outer[k], om, inner[k], im), (om, outer[n], im, inner[n])):
            proud = rnd.uniform(0.0, 0.10)
            pts = [ia, ib, ob, oa]
            c = V(sum(p[0] for p in pts) / 4, 0, sum(p[1] for p in pts) / 4)
            quad = [V(lerp(p[0], c.x, 0.018), 0, lerp(p[1], c.z, 0.018)) for p in pts]
            corners = [(q.x, y_front - proud, q.z) for q in quad] + [(q.x, y_back, q.z) for q in quad]
            gate.add(g_hexa(corners, bevel=0.09), "ElderMasonry", shade=rnd.uniform(0.78, 1.0), top="FrostRime", top_n=0.6,
                     shadefn=lambda co: lerp(0.55, 1.0, sstep(0.0, 1.2, co.z)))
    # The seal: stepped pentagonal recesses falling back to the star.
    seal = bay.part("Star_Seal")
    y_seal = y_front + 0.30
    seal.add(g_pent_recess(0.0, cz, y_seal, r_in * 0.98, r_in * 0.86, 0.28, border=0.12, proud=0.0), "ElderMasonry", closed=False, hint=(0, -1, 0))
    seal.add(g_pent_recess(0.0, cz, y_seal + 0.28, r_in * 0.84, r_in * 0.74, 0.26, border=0.05, proud=0.05), "ElderMasonry", closed=False, hint=(0, -1, 0), shade=0.55)
    seams = bay.part("Seal_Seams")
    y_floor = y_seal + 0.54
    seal.add(g_star(0.0, cz, y_floor, r_in * 0.70, inner=0.40, peak=0.50, rim=0.10), "ElderMasonry", closed=False, hint=(0, -1, 0))
    seal.add(xf(g_prism(ngon(0, 0, 0.36, 5, 90), 0.0, 0.14, top_scale=0.55), loc=(0.0, y_floor - 0.48, cz), rx=90), "ElderMasonry")
    for k in range(5):
        a = math.radians(90) + math.tau * k / 5
        tip = V(r_in * 0.66 * math.cos(a), y_floor - 0.11, cz + r_in * 0.66 * math.sin(a))
        seams.add(g_beam(V(0.0, y_floor - 0.52, cz), tip, 0.04), "CrimsonSeam")
        a2 = a + math.tau / 10
        seal.add(g_star(r_in * 0.55 * math.cos(a2), cz + r_in * 0.55 * math.sin(a2), y_floor, 0.20, inner=0.42, peak=0.07, rim=0.02), "ElderMasonry",
                 closed=False, hint=(0, -1, 0), shade=0.8)

    # Pylons either side, each with its own small star, and the lintel course they carry.
    pyl = bay.part("Pylons")
    for side in (-1, 1):
        x = side * 5.3
        pyl.add(g_block(x - 1.0, x + 1.0, 1.7, 3.3, -0.05, 2.9, bevel=0.09, taper_x=0.10, taper_y=0.05), "ElderMasonry", ao=0.4, shade=0.95)
        pyl.add(g_block(x - 0.88, x + 0.88, 1.76, 3.3, 2.94, 5.4, bevel=0.09, taper_x=0.12, taper_y=0.05), "ElderMasonry", shade=0.85)
        pyl.add(g_block(x - 1.1, x + 1.1, 1.6, 3.3, 5.44, 5.9, bevel=0.07), "ElderMasonry", top="FrostRime", top_n=0.7, shade=0.8)
        pyl.add(g_star(x, 4.2, 1.80, 0.5, inner=0.42, peak=0.12, rim=0.03), "ElderMasonry", closed=False, hint=(0, -1, 0))
    architrave(pyl, rnd, -6.6, 6.6, 1.75, 3.2, 6.5, 7.25, 3)

    # Stepped basalt threshold rising to the gate.
    steps = bay.part("Threshold_Steps")
    for i, (half, y0) in enumerate(((4.6, 0.25), (4.0, 0.85), (3.4, 1.45))):
        z0, z1 = i * 0.17 - 0.04, (i + 1) * 0.17
        thirds = [-half, -half * 0.3 + rnd.uniform(-0.3, 0.3), half * 0.35 + rnd.uniform(-0.3, 0.3), half]
        for a, b in zip(thirds, thirds[1:]):
            steps.add(g_block(a + 0.02, b - 0.02, y0, 2.2, z0, z1, bevel=0.035, jit=0.012, rnd=rnd), "FrostBasalt", shade=rnd.uniform(0.8, 1.0),
                      top=None, shadefn=lambda co: lerp(1.0, 0.6, sstep(1.2, 2.2, co.y)))
    ice = bay.part("Icicles")
    spots = []
    for _ in range(18):       # under the two upper stones of the arch
        x = rnd.uniform(-2.0, 2.0)
        spots.append((x, rnd.uniform(y_front + 0.05, y_front + 0.25), cz + r_in / math.cos(math.radians(36)) - abs(x) * math.tan(math.radians(36)) * 1.0 - 0.02, rnd.uniform(0.3, 1.0)))
    for _ in range(18):       # under the lintel
        spots.append((rnd.uniform(-6.4, 6.4), rnd.uniform(1.75, 2.0), 6.5, rnd.uniform(0.3, 1.2)))
    build_icicles(ice, rnd, spots)

    boulders = bay.part("Boulders")
    for i, (x, y, r) in enumerate(((-7.6, 0.6, 1.25), (7.4, 0.7, 1.35), (-9.9, 2.0, 1.5), (10.2, 1.9, 1.4), (-6.2, -0.9, 0.45), (5.9, -1.1, 0.4))):
        boulders.add(g_rock((x, y, r * 0.42), (r, r * 0.8, r * 0.95), 100 + i * 3, sub=3 if r > 1 else 2, amp=0.4), "FrostBasalt", top="FrostRime", top_n=0.6, ao=0.45)
    frost_dust(bay, ((-4.4, 1.2, 2.4, 1.2, 0.2), (4.3, 1.3, 2.2, 1.1, 0.2), (-10.6, 2.9, 2.6, 1.0, 0.2), (10.2, 2.8, 2.6, 1.0, 0.2)), 110)


# ---------------------------------------------------------------------------
# env_sea.glb - Subterranean Sea Cavern
# ---------------------------------------------------------------------------
SEA_X0, SEA_X1, SEA_Y0, SEA_Y1 = -21.019, 21.019, -10.013, 31.989


def basalt_pillar(part, rnd, cx, cy, R, top, stubs=7, lit=True, shade=1.0, glow=0.0):
    """Columnar basalt: a bundle of six-sided columns of ragged height, with broken stubs round its foot."""
    mat = "SeaVeinStone" if lit else "SeaBasalt"
    fade = lambda co: lerp(1.0, 0.30, sstep(top * 0.55, top, co.z)) * lerp(0.75, 1.0, sstep(0.0, 1.5, co.z))
    part.add(g_prism(ngon(cx, cy, R * 0.52, 6, rnd.uniform(0, 60)), -0.99, top, top_scale=0.92), mat, shade=shade, shadefn=fade)
    for k in range(6):
        a = math.tau * k / 6 + rnd.uniform(-0.2, 0.2)
        h = top * rnd.choice((1.0, 1.0, 0.92, 0.78, 0.55))
        part.add(g_prism(ngon(cx + R * 0.60 * math.cos(a), cy + R * 0.60 * math.sin(a), R * rnd.uniform(0.36, 0.44), 6, rnd.uniform(0, 60)), -0.99, h,
                         top_scale=0.94, tilt=(rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.25))), mat, shade=shade * rnd.uniform(0.7, 1.0), shadefn=fade)
    for k in range(stubs):
        a = math.tau * k / stubs + rnd.uniform(-0.3, 0.3)
        d = R * rnd.uniform(1.05, 1.5)
        part.add(g_prism(ngon(cx + d * math.cos(a), cy + d * math.sin(a), R * rnd.uniform(0.26, 0.36), 6, rnd.uniform(0, 60)), -0.99, rnd.uniform(0.2, 2.4),
                         tilt=(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3))), mat, shade=shade * rnd.uniform(0.7, 1.0))
    if glow > 0.0:
        WATER_GLOWS.append(((cx - SEA_X0) / (SEA_X1 - SEA_X0), (cy - R - SEA_Y0) / (SEA_Y1 - SEA_Y0), R * 1.3 / (SEA_X1 - SEA_X0), glow, rnd.random()))


def build_sea(bay):
    rnd = random.Random(1906)
    WATER_GLOWS.clear()

    # The shore the lane runs along, and a causeway of column tops stepping down into the water behind it.
    shore = bay.part("Shore_Basalt")
    shore.add(g_block(-13.49, 13.80, -6.79, -1.55, -0.93, 0.0, bevel=0.0), "SeaBasalt")
    r = 0.44
    for row, y in enumerate((-1.95, -1.19, -0.43)):
        x = -13.49 + r + (0.38 if row % 2 else 0.0)
        while x < 13.80 - r:
            h = (0.02, 0.10, 0.02)[row] + rnd.uniform(0.0, (0.07, 0.30, 0.46)[row]) - (0.0, 0.05, 0.35)[row] * rnd.random()
            shore.add(g_prism(ngon(x, y, r, 6, 30), -0.93, h, top_scale=0.97, tilt=(rnd.uniform(-0.06, 0.06), rnd.uniform(-0.06, 0.06))),
                      "SeaBasalt", shade=rnd.uniform(0.62, 1.0))
            x += r * 1.74

    # Towering pillars that carry the roof, veined with cold light near the waterline.
    pillars = bay.part("Pillars")
    for (x, y, R, top, glow) in ((-6.8, 3.26, 1.05, 9.4, 0.9), (-3.1, 7.08, 1.30, 10.6, 0.7), (2.76, 3.25, 1.30, 9.4, 1.0), (6.55, 7.06, 1.45, 10.6, 0.7),
                                 (-12.6, 5.6, 1.2, 10.2, 0.5), (12.4, 4.4, 1.15, 9.8, 0.5)):
        basalt_pillar(pillars, rnd, x, y, R, top, glow=glow)
    stacks = bay.part("SeaStacks")
    for (x, y, R, top) in ((-13.3, 16.5, 2.0, 8.2), (-7.9, 21.0, 2.5, 10.5), (-2.7, 15.0, 1.45, 5.4), (3.7, 20.5, 2.3, 9.6), (9.7, 16.0, 1.8, 7.2), (14.8, 22.0, 2.7, 11.2)):
        basalt_pillar(stacks, rnd, x, y, R, top, stubs=4, shade=0.6, glow=0.35)
    stacks.add(g_block(-9.06, 3.89, 18.7, 20.28, 4.3, 5.1, bevel=0.12), "SeaBasalt", shade=0.5)        # the Elder viaduct between two stacks
    for x in (-6.5, -2.6, 1.3):
        stacks.add(g_block(x - 0.5, x + 0.5, 18.9, 20.1, -0.9, 4.3, bevel=0.0, taper_x=0.12), "SeaBasalt", shade=0.42)

    # The vault: a low rock roof sagging toward the back, hung with stalactites.
    def vz(x, y):
        return 9.1 + 0.9 * (f3(x * 0.16, y * 0.16, 4.0, 6) - 0.5) * 2.0 - 1.5 * sstep(6.0, 19.0, y) - 1.0 * sstep(9.0, 17.0, abs(x)) - 0.5 * sstep(-3.0, -8.8, y)

    vault = bay.part("Vault")
    dark = lambda co: lerp(0.9, 0.22, sstep(7.0, 9.6, co.z))
    vault.add(g_grid(-16.99, 16.53, 22, -8.81, 19.08, 14, vz), "SeaBasalt", closed=False, hint=(0, 0, -1), shadefn=dark)
    vault.add(new_bm([V(-16.99, -8.81, 11.691), V(16.53, -8.81, 11.691), V(16.53, 19.08, 11.691), V(-16.99, 19.08, 11.691)], [(0, 1, 2, 3)]), "SeaBasalt",
              closed=False, hint=(0, 0, 1), shade=0.1)
    lip = [[V(lerp(-16.99, 16.53, i / 22), -8.81, vz(lerp(-16.99, 16.53, i / 22), -8.81)) for i in range(23)], [V(lerp(-16.99, 16.53, i / 22), -8.81, 11.691) for i in range(23)]]
    vault.add(g_sheet(lip), "SeaBasalt", closed=False, hint=(0, -1, 0), shade=0.15)
    tites = bay.part("Stalactites")
    for i in range(30):
        x, y = rnd.uniform(-15.5, 15.5), rnd.uniform(-1.0, 16.0)
        big = rnd.random() < 0.25
        length = rnd.uniform(2.2, 3.8) if big else rnd.uniform(0.8, 2.2)
        tites.add(g_spike(x, y, vz(x, y) + 0.25, rnd.uniform(0.42, 0.62) if big else rnd.uniform(0.2, 0.36), length, 6, rnd, lean=(rnd.uniform(-0.15, 0.15), rnd.uniform(-0.15, 0.15))),
                  "SeaVeinStone" if i % 3 == 0 else "SeaBasalt", closed=False, hint=None, shadefn=lambda co: lerp(1.0, 0.25, sstep(6.5, 9.0, co.z)))
    for i in range(7):        # a few stalagmites break the water
        x, y = rnd.uniform(-15, 15), rnd.uniform(1.0, 12.0)
        tites.add(g_spike(x, y, -0.5, rnd.uniform(0.3, 0.5), -rnd.uniform(1.2, 2.6), 6, rnd), "SeaBasalt", closed=False, hint=None, shade=0.8)

    mist = bay.part("ThermalMist")
    for i, (x, y, w, h) in enumerate(((-10.8, 23.5, 7.6, 1.0), (-5.2, 24.5, 8.8, 1.3), (0.6, 23.0, 7.2, 0.93), (6.4, 24.8, 9.6, 1.2), (12.2, 23.8, 7.0, 0.97))):
        mist.add(g_drift(x, y, w * 0.6, 1.6, h, 0.0, seed=120 + i), "SeaVentMist", smooth=True, closed=False, hint=(0, 0, 1))

    # Dark water, mapped once so the painted reflections lie under the pillars that cast them.
    water = g_grid(SEA_X0, SEA_X1, 4, SEA_Y0, SEA_Y1, 4, lambda x, y: -0.2)
    uv = water.loops.layers.uv.new("UVMap")
    for f in water.faces:
        for lp in f.loops:
            lp[uv].uv = ((lp.vert.co.x - SEA_X0) / (SEA_X1 - SEA_X0), (lp.vert.co.y - SEA_Y0) / (SEA_Y1 - SEA_Y0))
    bay.part("Water").add(water, "SeaWater", closed=False, hint=(0, 0, 1), keep_uv=True)


# ---------------------------------------------------------------------------
# prop_alcove.glb - Recessed stealth alcove
# ---------------------------------------------------------------------------
def build_alcove(bay):
    rnd = random.Random(1905)
    stone = bay.part("Alcove_Stone")
    y_f, y_b = -0.525, 0.514
    # jambs: two stacked monoliths each side, leaning in toward the lintel
    for side in (-1, 1):
        x_out, x_in = (-1.586, -0.98) if side < 0 else (1.61, 0.98)
        lo, hi = min(x_out, x_in), max(x_out, x_in)
        lean = -side * 0.10
        stone.add(g_block(lo, hi, y_f, 0.45, 0.0, 1.22, bevel=0.06, shift=(lean * 0.5, 0.0), taper_y=0.02), "AlcoveStone", ao=0.45)
        stone.add(g_block(lo + lean * 0.5 + 0.02, hi + lean * 0.5 - 0.02, y_f + 0.05, 0.45, 1.25, 2.34, bevel=0.06, shift=(lean * 0.5, 0.0)), "AlcoveStone", shade=0.86)
    # lintel stones and a five-sided keystone bearing a small star
    stone.add(g_block(-1.55, -0.03, y_f, 0.30, 2.36, 2.80, bevel=0.07, taper_x=0.03), "AlcoveStone", top="FrostRime", top_n=0.7, shade=0.95)
    stone.add(g_block(0.03, 1.57, y_f, 0.30, 2.36, 2.80, bevel=0.07, taper_x=0.03), "AlcoveStone", top="FrostRime", top_n=0.7, shade=0.88)
    key = g_prism([(x, z) for x, z in pent(0.0, 0.0, 0.30)], 0.0, 0.36, top_scale=0.86)
    stone.add(xf(key, loc=(0.0, -0.10, 2.69), rx=90), "AlcoveStone", top="FrostRime", top_n=0.7)
    stone.add(g_star(0.0, 2.69, -0.47, 0.17, inner=0.42, peak=0.05, rim=0.012), "AlcoveStone", closed=False, hint=(0, -1, 0))
    stone.add(g_block(-1.2, 1.2, y_f + 0.02, 0.3, 0.0, 0.07, bevel=0.025), "AlcoveStone", shade=0.7)       # sill
    # the niche: two reveals stepping back, each darker, to a black back wall
    def frame(half_bottom, half_top, z_top, y):
        return [V(-half_bottom, y, 0.07), V(-half_top, y, z_top), V(half_top, y, z_top), V(half_bottom, y, 0.07)]
    f0, f1, f2 = frame(0.98, 0.86, 2.36, -0.10), frame(0.84, 0.72, 2.22, 0.20), frame(0.70, 0.60, 2.08, y_b - 0.03)
    for a, b, s0, s1 in ((f0, f1, 0.55, 0.22), (f1, f2, 0.20, 0.05)):
        bm = g_sheet([a, b])
        sh = bm.verts.layers.float.new("sh")
        for i, v in enumerate(bm.verts):
            v[sh] = s0 if i < 4 else s1
        stone.add(bm, "AlcoveStone", closed=False, hint=(0, -1, 0))
    shadow = bay.part("Alcove_Shadow")
    shadow.add(new_bm(f2, [(0, 1, 2, 3)]), "AlcoveShadow", closed=False, hint=(0, -1, 0))
    shadow.add(new_bm([V(-1.09, y_b, 0.03), V(1.09, y_b, 0.03), V(1.09, y_b, 2.55), V(-1.09, y_b, 2.55)], [(0, 1, 2, 3)]), "AlcoveShadow", closed=False, hint=(0, -1, 0))
    # frost dust on the sill and icicles under the lintel
    frost = bay.part("Alcove_Frost")
    for i, (x, w) in enumerate(((-0.86, 0.55), (0.9, 0.5), (0.1, 0.4))):
        frost.add(g_drift(x, -0.25, w, 0.34, 0.09, 0.0, seed=130 + i), "FrostRime", smooth=True, closed=False, hint=(0, 0, 1))
    for x in (-0.7, -0.38, 0.22, 0.55, 0.78):
        frost.add(g_spike(x, rnd.uniform(-0.42, -0.2), 2.37, 0.035, rnd.uniform(0.12, 0.34), 4, rnd), "FrostRime", closed=False, hint=None)


KITS = {
    "camp": ("env_camp", build_camp), "glacier": ("env_glacier", build_glacier), "ruins": ("env_ruins", build_ruins),
    "ruins_b": ("env_ruins_b", build_ruins_b), "gate": ("env_gate", build_gate), "sea": ("env_sea", build_sea),
    "alcove": ("prop_alcove", build_alcove),
}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = args or list(KITS)
    for key in names:
        out_name, builder = KITS[key]
        bay = Bay(out_name)
        builder(bay)
        bay.finish()


if __name__ == "__main__":
    main()
