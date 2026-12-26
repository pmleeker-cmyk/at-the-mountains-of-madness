"""
Prop kits for the two Weird Tales expeditions:

    Chapter VII  - glacial Commoriom beneath Mount Voormithadreth (prop_commoriom_*.glb)
    Chapter VIII - the Black Stone of Stregoicavar, Hungarian mountains (prop_stregoicavar_*.glb)

Each prop faces +z (the camera), stands on y = 0 and is centred on x = 0.
The comment on each builder gives its footprint so Godot can keep the walking
lane clear: stand each one with its front face behind the lane.
"""

import math
import random

import numpy as np
from mathutils import Vector

from northwing_kit import Kit, _fbm, _normal_from_height, _save_image, _tile_noise, _tint, mat, tex_stone, tex_wood
from town_kit_shared import M, patch, stone, sweep, tex_leaves

TEX = 128


# ---------------------------------------------------------------------------
# Procedural textures
# ---------------------------------------------------------------------------
def tex_ice(name, deep, pale, vein, size=TEX, seed=3):
    """Glacier ice: cloudy depth with bright healed fractures running through it."""
    cloud = _fbm(size, seed, 4, 3)
    ridged = np.abs(_fbm(size, seed + 11, 3, 4) - 0.5) * 2.0
    crack = np.clip(1.0 - ridged * 9.0, 0, 1) ** 2
    fine = np.clip(1.0 - np.abs(_fbm(size, seed + 23, 3, 8) - 0.5) * 22.0, 0, 1) * 0.5
    rgb = _tint(cloud, deep, pale)
    f = np.clip(crack + fine, 0, 1)[..., None]
    rgb = rgb * (1 - f * 0.42) + np.array(vein)[None, None, :] * f * 0.42
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(cloud * 0.6 - crack * 0.5, 2.2), True)


def tex_strata(name, dark, light, size=TEX, seed=5, beds=9.0):
    """Bedded limestone: bands run along U, broken by joints and weathering."""
    v = np.linspace(0, 1, size, endpoint=False)[:, None]
    warp = _fbm(size, seed, 3, 2)
    band = np.sin((v * beds + warp * 1.3) * math.tau) * 0.5 + 0.5
    thin = np.sin((v * beds * 3.0 + warp * 2.0) * math.tau) * 0.5 + 0.5
    grit = _fbm(size, seed + 9, 4, 16)
    h = np.clip(band * 0.30 + thin * 0.12 + grit * 0.58, 0, 1)
    joints = (_tile_noise(size, 6, seed + 3) > 0.80).astype(float) * (band < 0.25)
    h = np.clip(h - joints * 0.3, 0, 1)
    return _save_image(name, _tint(h, dark, light)), _save_image(name + "_n", _normal_from_height(h, 2.4), True)


def tex_obsidian(name, base, sheen_a, sheen_b, size=TEX, seed=7):
    """Volcanic glass: black, with a thin film of colour where the flow bands catch the light."""
    flow = _fbm(size, seed, 4, 3)
    bands = np.sin((flow * 9.0 + _fbm(size, seed + 5, 3, 2) * 3.0) * math.tau) * 0.5 + 0.5
    film = np.clip((bands - 0.72) * 3.2, 0, 1) * _fbm(size, seed + 13, 3, 4)
    mix = _fbm(size, seed + 19, 2, 2)[..., None]
    sheen = np.array(sheen_a)[None, None, :] * (1 - mix) + np.array(sheen_b)[None, None, :] * mix
    rgb = np.array(base)[None, None, :] * (0.7 + flow[..., None] * 0.6)
    rgb = rgb * (1 - film[..., None]) + sheen * film[..., None]
    # conchoidal ripples for the normal map
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(bands * 0.5 + flow * 0.5, 1.6), True)


def _make(name):
    # --- Chapter VII: Commoriom ---
    if name == "GlacierIce":        # deep turquoise glacier ice, seen through (arches, casings)
        return mat(name, rough=0.16, tex=tex_ice("wt_ice", (0.04, 0.17, 0.26), (0.22, 0.52, 0.60), (0.62, 0.84, 0.90), seed=3), normal_strength=0.9, alpha=0.80)
    if name == "IceCasing":         # clearer ice a carving shows through
        return mat(name, rough=0.10, tex=tex_ice("wt_ice_clear", (0.07, 0.26, 0.38), (0.34, 0.64, 0.72), (0.74, 0.90, 0.94), seed=31), normal_strength=0.8, alpha=0.50)
    if name == "IceTurquoise":      # solid spire ice
        return mat(name, rough=0.20, tex=tex_ice("wt_ice_turq", (0.03, 0.15, 0.24), (0.18, 0.48, 0.56), (0.58, 0.82, 0.88), seed=41), normal_strength=1.0)
    if name == "IceViolet":
        return mat(name, rough=0.20, tex=tex_ice("wt_ice_violet", (0.08, 0.07, 0.25), (0.28, 0.27, 0.58), (0.62, 0.62, 0.88), seed=47), normal_strength=1.0)
    if name == "HyperBasalt":       # prehistoric black-green column stone
        return mat(name, rough=0.72, tex=tex_stone("wt_basalt", (0.045, 0.055, 0.065), (0.19, 0.22, 0.25), size=TEX, seed=53), normal_strength=1.2)
    if name == "IdolStone":         # older, pitted, faintly green
        return mat(name, rough=0.90, tex=tex_stone("wt_idol", (0.07, 0.085, 0.075), (0.27, 0.31, 0.27), size=TEX, seed=59), normal_strength=1.5)
    if name == "WardBronze":
        return mat(name, rough=0.45, metal=0.85, tex=tex_stone("wt_bronze", (0.20, 0.13, 0.06), (0.52, 0.38, 0.17), size=64, seed=61), normal_strength=0.6)
    # --- Chapter VIII: Stregoicavar ---
    if name == "BlackObsidian":
        return mat(name, rough=0.24, tex=tex_obsidian("wt_obsidian", (0.030, 0.028, 0.036), (0.32, 0.12, 0.20), (0.16, 0.14, 0.34), seed=7), normal_strength=0.8)
    if name == "FriezeStone":       # the carved bands: the same stone left matt by the chisel
        return mat(name, rough=0.82, tex=tex_stone("wt_frieze", (0.07, 0.065, 0.08), (0.24, 0.22, 0.27), size=TEX, seed=67), normal_strength=1.3)
    if name == "Limestone":
        return mat(name, rough=0.93, tex=tex_strata("wt_limestone", (0.085, 0.085, 0.10), (0.29, 0.285, 0.29), seed=5), normal_strength=1.3)
    if name == "LimestonePale":
        return mat(name, rough=0.93, tex=tex_strata("wt_limestone_pale", (0.13, 0.13, 0.14), (0.37, 0.36, 0.35), seed=15, beds=6.0), normal_strength=1.2)
    if name == "MagyarMasonry":     # roughly squared grey-brown hill stone in lime mortar
        return mat(name, rough=0.92, tex=tex_stone("wt_masonry", (0.12, 0.115, 0.115), (0.36, 0.34, 0.32), size=TEX, seed=71), normal_strength=1.2)
    if name == "PineBark":
        return mat(name, rough=0.95, tex=tex_wood("wt_pinebark", (0.075, 0.05, 0.04), (0.26, 0.17, 0.12), size=TEX, seed=73, grain=20.0), normal_strength=1.5)
    if name == "PineNeedle":
        return mat(name, rough=0.9, tex=tex_leaves("wt_needle", (0.025, 0.06, 0.045), (0.09, 0.17, 0.10), seed=79))
    if name == "Timber":            # split, part-charred firewood
        return mat(name, rough=0.9, tex=tex_wood("wt_timber", (0.06, 0.045, 0.035), (0.30, 0.21, 0.14), size=TEX, seed=83, grain=18.0), normal_strength=1.1)
    plain = {
        "Frost": ((0.42, 0.54, 0.62), 0.85, 0.0),
        "Snow": ((0.44, 0.56, 0.66), 0.92, 0.0),
        "FrozenBrass": ((0.50, 0.42, 0.24), 0.42, 0.85),
        "Coal": ((0.03, 0.028, 0.03), 0.95, 0.0),
        "Ash": ((0.30, 0.29, 0.28), 0.98, 0.0),
        "Grass": ((0.13, 0.17, 0.09), 0.95, 0.0),
        "DefacedScar": ((0.20, 0.19, 0.22), 0.95, 0.0),
        "DeadWood": ((0.30, 0.285, 0.27), 0.90, 0.0),
    }
    if name in plain:
        color, rough, metal = plain[name]
        return mat(name, color, rough=rough, metal=metal)
    glow = {
        # glowing parts (Godot can animate their energy by material name)
        "GlyphGlow": ((0.08, 0.30, 0.38), 0.35, (0.22, 0.72, 0.90), 0.9, 1.0),
        "ThresholdVeil": ((0.16, 0.12, 0.42), 0.20, (0.34, 0.26, 0.85), 0.55, 0.26),
        "FrozenFlame": ((0.30, 0.52, 0.66), 0.15, (0.30, 0.62, 0.92), 0.6, 1.0),
        "EmberGlow": ((0.55, 0.16, 0.04), 0.60, (1.0, 0.30, 0.05), 1.0, 1.0),
        "FlameGlow": ((0.40, 0.14, 0.03), 0.50, (1.0, 0.46, 0.10), 1.0, 1.0),
        "SeamGlow": ((0.40, 0.05, 0.06), 0.40, (0.95, 0.10, 0.14), 1.2, 1.0),
    }
    color, rough, em, em_s, alpha = glow[name]
    return mat(name, color, rough=rough, emission=em, em_strength=em_s, alpha=alpha)


def W(name):
    """Fetch a Weird Tales kit material (made on first use, after Kit() has cleared the scene)."""
    return _make(name)


# ---------------------------------------------------------------------------
# Building blocks
# ---------------------------------------------------------------------------
def shard(k, base, height, radius, material, seed, lean=(0.0, 0.0), sides=6, name="Shard", squash_z=1.0):
    """A faceted crystal: an irregular prism that tapers to a chisel point. A negative height hangs it (an icicle)."""
    rng = random.Random(seed)
    turn = rng.uniform(0, math.tau)
    jit = [rng.uniform(0.82, 1.12) for _ in range(sides)]
    rings = []
    for (t, f) in ((0.0, 1.0), (0.50, 0.86), (0.82, 0.48), (1.0, 0.05)):
        ring = []
        for i in range(sides):
            a = turn + math.tau * i / sides
            r = radius * f * jit[i]
            ring.append((base[0] + lean[0] * t + math.cos(a) * r, base[1] + height * t, base[2] + lean[1] * t + math.sin(a) * r * squash_z))
        rings.append(ring)
    return k.loft(rings, material, name=name, smooth=22.0)


def glyph(k, kind, x, y, z, s=1.0, roll=0.0, material=None):
    """One incised sign lying on a face that looks toward the camera, turned by roll degrees."""
    g = material or W("GlyphGlow")
    ca, sa = math.cos(math.radians(roll)), math.sin(math.radians(roll))

    def at(dx, dy):
        return (x + (dx * ca - dy * sa) * s, y + (dx * sa + dy * ca) * s, z)

    def bar(dx, dy, ln, ang, w=0.022):
        k.box((ln * s, w * s, 0.016), at(dx, dy), g, bevel=0.0, rot=(0, 0, roll + ang), name="GlyphStroke")

    if kind == 0:
        # the ringed world: an orb with its ring seen edge-on
        k.torus(0.085 * s, 0.013 * s, at(0, 0), g, rot=(90, 0, 0), segs=10, tube=4, name="GlyphOrb")
        bar(0, 0, 0.36, 24.0)
    elif kind == 1:
        bar(-0.07, 0, 0.26, 90.0)
        bar(0.0, 0.02, 0.20, 90.0)
        bar(0.07, 0, 0.26, 90.0)
        bar(0, -0.16, 0.22, 0.0)
    elif kind == 2:
        bar(-0.05, 0.03, 0.20, 58.0)
        bar(0.05, 0.03, 0.20, -58.0)
        bar(0, -0.12, 0.14, 0.0)
    elif kind == 3:
        k.torus(0.06 * s, 0.012 * s, at(0, 0.07), g, rot=(90, 0, 0), segs=8, tube=4, name="GlyphOrb")
        bar(0, -0.07, 0.18, 90.0)
        bar(0, -0.10, 0.14, 0.0)
    else:
        bar(0, 0.06, 0.22, 0.0)
        bar(0, -0.06, 0.22, 0.0)
        bar(0.0, 0.0, 0.16, 62.0)


def course_wall(k, x0, x1, top_fn, rng, material, depth=0.52, z=0.0, hole=None, block=(0.34, 0.70), course=(0.22, 0.30)):
    """Coursed rubble from x0 to x1. top_fn(x) gives the wall height there; hole(x, y) leaves openings."""
    y = 0.0
    n = 0
    while True:
        ch = rng.uniform(*course)
        x = x0 + (rng.uniform(-0.2, 0.0) if n % 2 else 0.0)
        placed = False
        while x < x1 - 0.06:
            w = min(rng.uniform(*block), x1 - x)
            cx = x + w * 0.5
            if w > 0.12 and y + ch * 0.7 <= top_fn(cx) and not (hole and hole(cx, y + ch * 0.5)):
                h = ch * rng.uniform(0.90, 1.04)
                stone(k, (cx, y + h * 0.5, z + rng.uniform(-0.03, 0.03)), (w * 1.02, h, depth * rng.uniform(0.9, 1.05)), material, rng, tilt=2.2, name="WallStone")
                placed = True
            x += w
        if not placed and y > 0.5:
            break
        y += ch * 0.94
        n += 1
        if y > 8.0:
            break


def flame(k, pos, height, radius, seed, name="Flame"):
    """A tongue of fire: a leaning, twisting cone."""
    rng = random.Random(seed)
    lx, lz = rng.uniform(-0.12, 0.12), rng.uniform(-0.06, 0.06)
    rings = []
    for (t, f) in ((0.0, 0.85), (0.25, 1.0), (0.6, 0.62), (0.85, 0.28), (1.0, 0.03)):
        ring = []
        for i in range(6):
            a = math.tau * i / 6 + t * 1.4
            ring.append((pos[0] + lx * t * t * 2.0 + math.cos(a) * radius * f, pos[1] + height * t, pos[2] + lz * t + math.sin(a) * radius * f * 0.8))
        rings.append(ring)
    return k.loft(rings, W("FlameGlow"), name=name, smooth=70.0)


def log(k, a, b, r, rng, name="Log"):
    """A split length of firewood from a to b."""
    return sweep(k, [a, ((a[0] + b[0]) * 0.5 + rng.uniform(-0.01, 0.01), (a[1] + b[1]) * 0.5 + rng.uniform(-0.01, 0.01), (a[2] + b[2]) * 0.5), b], r, W("Timber"), segs=7,
                 radii=[r, r * rng.uniform(0.9, 1.05), r * rng.uniform(0.82, 0.98)], name=name, smooth=50.0)


# ===========================================================================
# Chapter VII - Hyperborean Commoriom
# ===========================================================================
def build_ice_arch(out_path):
    """Eibon's Threshold: a six-sided arch of glacier ice, its sill sunk in the floor, cut with Saturnian signs
    that still hold light, and a thin violet veil across the opening.
    Footprint 5.7 x 1.25 (x -2.85..2.85, z -0.55..0.70); 4.45 tall. The opening is 3.4 wide."""
    k = Kit()
    k.uv_scale = 0.8
    rng = random.Random(7)
    ro, ri = 2.70, 1.92
    half_d = 0.36
    cy = ro * math.sin(math.radians(60)) - 0.36      # the bottom side lies part buried: a threshold to step over
    ice = W("GlacierIce")
    # the corners wander a little so the hexagon reads as grown ice, not machined
    jo = [rng.uniform(0.97, 1.05) for _ in range(6)]
    ji = [rng.uniform(0.96, 1.03) for _ in range(6)]
    jz = [rng.uniform(-0.05, 0.05) for _ in range(6)]

    def corner(i, t):
        """Cross-section of the frame at corner i (t blends toward corner i + 1)."""
        a0, a1 = math.radians(60 * i), math.radians(60 * (i + 1))
        i1 = (i + 1) % 6
        def mix(p, q):
            return p + (q - p) * t
        ox = mix(math.cos(a0) * ro * jo[i], math.cos(a1) * ro * jo[i1])
        oy = mix(math.sin(a0) * ro * jo[i], math.sin(a1) * ro * jo[i1])
        ix = mix(math.cos(a0) * ri * ji[i], math.cos(a1) * ri * ji[i1])
        iy = mix(math.sin(a0) * ri * ji[i], math.sin(a1) * ri * ji[i1])
        dz = mix(jz[i], jz[i1])
        bulge = 0.05 * math.sin(t * math.pi)
        return [(ox, cy + oy, half_d + dz + bulge), (ox, cy + oy, -half_d + dz), (ix, cy + iy, -half_d * 0.86 + dz), (ix, cy + iy, half_d * 0.86 + dz + bulge)]

    for i in range(6):
        k.loft([corner(i, t) for t in (0.0, 0.34, 0.67, 1.0)], ice, name="ArchSide", smooth=24.0)
    # signs cut along every side but the buried one
    kind = 0
    rm = (ro + ri) * 0.5
    for i in (0, 1, 2, 5):
        a0, a1 = math.radians(60 * i), math.radians(60 * (i + 1))
        for t in (0.22, 0.5, 0.78):
            gx = (math.cos(a0) + (math.cos(a1) - math.cos(a0)) * t) * rm
            gy = (math.sin(a0) + (math.sin(a1) - math.sin(a0)) * t) * rm
            roll = math.degrees(math.atan2(math.sin(a1) - math.sin(a0), math.cos(a1) - math.cos(a0)))
            if roll > 90.0 or roll < -90.0:
                roll += 180.0
            glyph(k, kind % 5, gx, cy + gy, half_d + 0.085, 1.15, roll)
            kind += 1
    # the keystone sign: the ringed world, larger, at the crown
    k.torus(0.20, 0.022, (0.0, cy + rm * math.sin(math.radians(60)) + 0.02, half_d + 0.10), W("GlyphGlow"), rot=(90, 0, 0), segs=14, tube=5, name="CrownOrb")
    # the veil across the opening
    veil = [(math.cos(math.radians(60 * i)) * ri * 0.985, cy + math.sin(math.radians(60 * i)) * ri * 0.985) for i in range(6)]
    veil = [(x, max(y, 0.02)) for (x, y) in veil]
    k.extrude(veil, 0.03, (0.0, 0.0, -0.05), W("ThresholdVeil"), bevel=0.0, name="Veil")
    # icicles under the crown and upper sides, crystal growths on the shoulders, rubble at the foot
    for j in range(9):
        ix = -1.05 + 2.1 * j / 8 + rng.uniform(-0.06, 0.06)
        top = cy + ri * math.sin(math.radians(60)) * (1.0 if abs(ix) < 0.95 else 0.97) + 0.03
        shard(k, (ix, top, rng.uniform(-0.2, 0.22)), -rng.uniform(0.22, 0.78), rng.uniform(0.045, 0.085), W("IceTurquoise"), 100 + j, sides=5, name="Icicle")
    for (sx, sy, h, r, lx) in ((-2.72, cy + 0.1, 1.25, 0.26, -0.30), (2.74, cy + 0.2, 1.0, 0.22, 0.26), (-1.5, cy + 2.30, 0.9, 0.20, -0.22), (1.62, cy + 2.24, 0.7, 0.17, 0.2)):
        shard(k, (sx, sy, 0.0), h, r, W("IceViolet"), int(sx * 10) + 50, lean=(lx, 0.0), name="Growth")
    for (bx, bz, s) in ((-2.35, 0.36, 0.40), (-1.75, 0.50, 0.28), (1.9, 0.46, 0.34), (2.5, 0.30, 0.30), (0.5, 0.52, 0.2)):
        stone(k, (bx, s * 0.36, bz), (s * 1.3, s * 0.75, s), W("IceTurquoise"), rng, tilt=16.0, name="IceRubble")
    for (px, r) in ((-2.2, 0.5), (2.2, 0.46), (0.0, 0.6)):
        patch(k, (px, 0.02, 0.30), r, W("Snow"), squash=0.16, seed=int(px * 3) + 4, scale_z=0.6, name="SnowDrift")
    return k.finish(out_path)


def build_obsidian_pillar(out_path):
    """A fluted column of black Hyperborean basalt on a six-sided base, banded in brass, with two brass
    sconces frozen solid: their last flames are ice.
    Footprint 1.9 x 1.3 (x -0.95..0.95, z -0.62..0.68); 5.3 tall."""
    k = Kit()
    k.uv_scale = 1.3
    rng = random.Random(11)
    basalt = W("HyperBasalt")
    brass = W("FrozenBrass")
    # six-sided stepped base and its torus moulding
    k.cyl(0.66, 0.62, 0.30, (0.0, 0.15, 0.0), basalt, segs=6, name="BaseStep", smooth=20.0)
    k.cyl(0.56, 0.52, 0.22, (0.0, 0.41, 0.0), basalt, segs=6, rot=(0, 30, 0), name="BaseStep", smooth=20.0)
    k.torus(0.46, 0.07, (0.0, 0.57, 0.0), basalt, segs=18, tube=6, name="BaseTorus")
    # the shaft: twelve flutes, a slight swelling, a chipped neck
    flutes = 12
    rings = []
    levels = ((0.60, 0.43), (1.6, 0.435), (2.9, 0.42), (4.0, 0.395), (4.62, 0.37))
    for (y, r) in levels:
        ring = []
        for i in range(flutes * 2):
            a = math.tau * i / (flutes * 2)
            rr = r * (1.0 if i % 2 == 0 else 0.875)
            ring.append((math.cos(a) * rr, y, math.sin(a) * rr))
        rings.append(ring)
    k.loft(rings, basalt, name="Shaft", smooth=28.0)
    # capital: a necking ring, a swelling echinus and a six-sided abacus
    k.torus(0.40, 0.045, (0.0, 4.64, 0.0), basalt, segs=18, tube=6, name="Necking")
    k.lathe([(0.0, 4.66), (0.38, 4.66), (0.50, 4.80), (0.60, 4.96), (0.0, 4.96)], (0.0, 0.0, 0.0), basalt, segs=18, name="Echinus")
    k.cyl(0.70, 0.72, 0.26, (0.0, 5.09, 0.0), basalt, segs=6, name="Abacus", smooth=20.0)
    patch(k, (0.05, 5.22, 0.0), 0.62, W("Snow"), squash=0.14, seed=3, scale_z=0.9, name="SnowCap")
    # the brass band that carries the sconces, incised with signs
    band_y = 2.55
    k.lathe([(0.445, band_y - 0.11), (0.47, band_y - 0.09), (0.47, band_y + 0.09), (0.445, band_y + 0.11)], (0.0, 0.0, 0.0), brass, segs=24, name="BrassBand")
    for i, gx in enumerate((-0.2, 0.0, 0.2)):
        glyph(k, (i * 2) % 5, gx, band_y, math.sqrt(0.475 ** 2 - gx * gx) + 0.004, 0.42, 0.0)
    for sx in (-1, 1):
        cx = sx * 0.80
        # arm, cup, drip-pan
        sweep(k, [(sx * 0.45, band_y, 0.06), (sx * 0.62, band_y - 0.05, 0.10), (sx * 0.76, band_y + 0.02, 0.12), (cx, band_y + 0.16, 0.12)], 0.028, brass, segs=6, name="SconceArm")
        k.lathe([(0.0, 0.0), (0.05, 0.0), (0.12, 0.06), (0.13, 0.16), (0.115, 0.165), (0.10, 0.07), (0.0, 0.05)], (cx, band_y + 0.16, 0.12), brass, segs=12, name="SconceCup")
        k.lathe([(0.0, 0.0), (0.17, 0.0), (0.175, 0.015), (0.0, 0.02)], (cx, band_y + 0.13, 0.12), brass, segs=12, name="DripPan")
        # the frozen flame and the ice that swallowed the cup
        shard(k, (cx, band_y + 0.26, 0.12), 0.34, 0.075, W("FrozenFlame"), 20 + sx, lean=(sx * 0.03, 0.0), sides=5, name="FrozenFlame")
        k.sphere(0.17, (cx, band_y + 0.20, 0.12), W("IceCasing"), scale=(1.0, 0.8, 1.0), segs=8, rings=5, name="CupIce")
        for j in range(4):
            shard(k, (cx + rng.uniform(-0.13, 0.13), band_y + 0.12, 0.12 + rng.uniform(-0.1, 0.1)), -rng.uniform(0.18, 0.5), rng.uniform(0.022, 0.04), W("IceTurquoise"), 30 + j + sx, sides=4, name="Icicle")
    # frost drifted round the base
    for (px, pz, r) in ((-0.55, 0.36, 0.3), (0.5, 0.40, 0.26), (0.0, 0.48, 0.22)):
        patch(k, (px, 0.02, pz), r, W("Snow"), squash=0.2, seed=int(px * 5) + 2, scale_z=0.6, name="SnowDrift")
    return k.finish(out_path)


def build_toad_idol(out_path):
    """A worn monolith in the shape of a squatting toad-thing on a plinth, its left side and lap still
    locked in blue glacier ice.
    Footprint 3.7 x 2.3 (x -2.05..1.65, z -1.05..1.25); 3.35 tall."""
    k = Kit()
    k.uv_scale = 0.9
    rng = random.Random(23)
    st = W("IdolStone")

    def worn(amount, ph):
        def f(v):
            n = math.sin(v.x * 5.3 + ph) * math.sin(v.y * 4.7 + ph * 1.7) * math.sin(v.z * 6.1 + ph * 0.6)
            return v * (1.0 + amount * n)
        return f

    k.box((2.7, 0.50, 1.80), (0.0, 0.25, -0.05), st, bevel=0.09, segs=1, rot=(0, 0, 0.8), name="Plinth", smooth=35.0)
    # body, belly and haunches
    k.sphere(1.0, (0.0, 1.42, -0.20), st, scale=(1.22, 0.98, 0.95), segs=14, rings=9, deform=worn(0.05, 0.3), name="Body")
    k.sphere(0.80, (0.0, 1.12, 0.22), st, scale=(1.18, 0.86, 0.80), segs=14, rings=8, deform=worn(0.05, 1.1), name="Belly")
    for sx in (-1, 1):
        k.sphere(0.64, (sx * 0.98, 1.02, -0.05), st, scale=(0.78, 0.96, 1.15), segs=12, rings=8, deform=worn(0.06, 2.0 + sx), name="Haunch")
        k.sphere(0.36, (sx * 1.02, 0.62, 0.62), st, scale=(0.80, 0.42, 1.15), segs=10, rings=6, name="HindFoot")
        # foreleg planted between the knees, and its three blunt toes
        sweep(k, [(sx * 0.52, 1.72, 0.30), (sx * 0.60, 1.20, 0.58), (sx * 0.56, 0.62, 0.74)], 0.24, st, segs=8, radii=[0.27, 0.22, 0.20], name="Foreleg", smooth=70.0)
        for tx in (-0.15, 0.0, 0.15):
            k.sphere(0.095, (sx * 0.56 + tx, 0.57, 0.90 - abs(tx) * 0.25), st, scale=(0.85, 0.7, 1.4), segs=7, rings=5, name="Toe")
    # the broad, sleepy head sunk between the shoulders
    hx, hy, hz = 0.0, 2.38, 0.10
    k.sphere(0.74, (hx, hy, hz), st, scale=(1.36, 0.74, 1.0), segs=16, rings=10, deform=worn(0.04, 3.3), name="Head")
    k.sphere(0.52, (0.0, 2.02, 0.42), st, scale=(1.5, 0.5, 0.8), segs=12, rings=6, name="Dewlap")
    # mouth: a long downturned cut following the head's curve
    mouth = []
    for i in range(11):
        mx = -0.84 + 1.68 * i / 10
        mz = hz + 0.74 * math.sqrt(max(0.02, 1.0 - (mx / 1.006) ** 2 - 0.04)) + 0.005
        mouth.append((mx, hy - 0.10 - 0.07 * (mx / 0.84) ** 2, mz))
    sweep(k, mouth, 0.03, M("Carving"), segs=4, radii=[0.012] + [0.034] * 9 + [0.012], name="Mouth")
    for sx in (-1, 1):
        k.sphere(0.21, (sx * 0.50, hy + 0.36, hz + 0.42), st, scale=(1.0, 0.72, 0.9), segs=10, rings=7, name="EyeBulge")
        k.box((0.30, 0.03, 0.03), (sx * 0.50, hy + 0.33, hz + 0.615), M("Carving"), bevel=0.0, rot=(0, sx * 14.0, -sx * 7.0), name="EyeSlit")
        k.sphere(0.035, (sx * 0.10, hy + 0.06, hz + 0.745), M("Carving"), segs=6, rings=4, name="Nostril")
    # short bat-like ears: the right is whole, the left broke off long ago under the ice
    k.extrude([(-0.17, 0.0), (0.17, 0.0), (0.10, 0.34), (0.0, 0.46)], 0.16, (0.74, hy + 0.36, hz - 0.10), st, bevel=0.03, rot=(0, -20, -24), name="Ear", smooth=40.0)
    k.extrude([(-0.16, 0.0), (0.16, 0.0), (0.06, 0.14), (-0.08, 0.10)], 0.16, (-0.74, hy + 0.36, hz - 0.10), st, bevel=0.03, rot=(0, 20, 24), name="EarStump", smooth=40.0)
    # the worshippers' signs along the plinth front
    for i in range(6):
        glyph(k, (i * 3) % 5, -0.05 + 0.24 * i, 0.26, 0.862, 0.62, 0.0, M("Carving"))
    # glacier ice: a casing over the left side and lap, with free-standing crystals around it
    casing = W("IceCasing")
    for (cx_, cz_, h, r, lx, lz) in ((-1.55, 0.25, 3.05, 0.62, 0.34, -0.1), (-0.95, 0.80, 2.15, 0.58, 0.22, -0.16), (-1.85, -0.45, 2.35, 0.50, 0.20, 0.05),
                                     (-0.30, 0.98, 1.45, 0.50, 0.10, -0.12), (-1.15, -0.75, 3.30, 0.46, 0.42, 0.10), (0.35, 1.02, 0.85, 0.36, -0.06, -0.08)):
        shard(k, (cx_, -0.02, cz_), h, r, casing, int(cx_ * 10 + cz_ * 7) + 90, lean=(lx, lz), name="IceCasing")
    for (cx_, cz_, h, r) in ((-1.95, 0.60, 1.15, 0.22), (1.38, 0.78, 0.85, 0.20), (1.52, -0.3, 1.5, 0.24)):
        shard(k, (cx_, 0.0, cz_), h, r, W("IceTurquoise"), int(cx_ * 9) + 70, lean=(rng.uniform(-0.2, 0.2), 0.0), name="Crystal")
    for (px, pz, r) in ((0.9, 0.95, 0.42), (-0.6, 1.02, 0.36), (1.4, 0.2, 0.3)):
        patch(k, (px, 0.02, pz), r, W("Snow"), squash=0.18, seed=int(px * 5) + 1, scale_z=0.6, name="SnowDrift")
    patch(k, (0.30, 2.93, 0.0), 0.5, W("Snow"), squash=0.16, seed=9, scale_z=0.8, name="SnowCap")
    return k.finish(out_path)


def build_glacier_spire(out_path):
    """A jagged stand of sub-glacial ice spires, turquoise shading to violet, for the middle and far distance.
    Footprint 4.3 x 1.9 (x -2.2..2.1, z -0.95..0.95); 6.8 tall."""
    k = Kit()
    k.uv_scale = 0.6
    rng = random.Random(31)
    spires = (
        # x, z, height, radius, lean x, material
        (0.10, -0.10, 6.8, 0.78, 0.35, "IceTurquoise"),
        (-0.95, 0.10, 4.7, 0.60, -0.50, "IceViolet"),
        (1.05, -0.20, 5.3, 0.56, 0.62, "IceViolet"),
        (-1.70, -0.25, 2.9, 0.44, -0.55, "IceTurquoise"),
        (1.72, 0.20, 2.5, 0.40, 0.42, "IceTurquoise"),
        (-0.40, 0.48, 2.7, 0.42, -0.12, "IceTurquoise"),
        (0.62, 0.50, 1.9, 0.36, 0.22, "IceViolet"),
        (0.20, -0.62, 4.1, 0.46, -0.20, "IceViolet"),
    )
    for i, (x, z, h, r, lx, m) in enumerate(spires):
        shard(k, (x, -0.05, z), h, r, W(m), 200 + i, lean=(lx, rng.uniform(-0.12, 0.12)), sides=6 if r > 0.5 else 5, name="Spire")
    for (bx, bz, s) in ((-1.45, 0.62, 0.42), (1.3, 0.66, 0.36), (0.0, 0.78, 0.30), (-2.0, 0.2, 0.26)):
        stone(k, (bx, s * 0.34, bz), (s * 1.4, s * 0.72, s), W("IceTurquoise"), rng, tilt=18.0, name="IceRubble")
    for (px, r) in ((-1.0, 0.6), (0.9, 0.55), (0.0, 0.5)):
        patch(k, (px, 0.02, 0.55), r, W("Snow"), squash=0.15, seed=int(px * 3) + 7, scale_z=0.6, name="SnowDrift")
    return k.finish(out_path)


def build_brazier(out_path):
    """A Hyperborean ward-brazier: a deep bronze basin on three clawed legs, hung with ward plaques, its embers alive.
    Footprint 1.3 x 1.2 (x -0.65..0.65, z -0.6..0.6); 1.85 tall to the tip of the flame; the basin rim is at 1.2."""
    k = Kit()
    k.uv_scale = 2.4
    rng = random.Random(41)
    bz_ = W("WardBronze")
    rim_y = 1.20
    for i in range(3):
        a = math.tau * i / 3 + math.pi / 2          # one leg toward the camera
        ca, sa = math.cos(a), math.sin(a)
        sweep(k, [(ca * 0.56, 0.03, sa * 0.56), (ca * 0.44, 0.26, sa * 0.44), (ca * 0.22, 0.62, sa * 0.22), (ca * 0.24, 0.84, sa * 0.24), (ca * 0.40, 1.02, sa * 0.40)], 0.035, bz_, segs=6,
              radii=[0.05, 0.040, 0.032, 0.034, 0.045], name="Leg")
        k.sphere(0.075, (ca * 0.58, 0.05, sa * 0.58), bz_, scale=(1.0, 0.65, 1.0), segs=7, rings=5, name="Claw")
        # ward plaque hanging on a link below the rim
        b = a + math.tau / 6
        px, pz = math.cos(b) * 0.50, math.sin(b) * 0.50
        sweep(k, [(px, rim_y - 0.03, pz), (px, rim_y - 0.20, pz)], 0.008, M("Iron"), segs=4, name="PlaqueLink")
        k.cyl(0.085, 0.085, 0.014, (px, rim_y - 0.29, pz), bz_, segs=6, rot=(90, math.degrees(math.atan2(px, pz)), 0), name="WardPlaque", smooth=20.0)
    k.torus(0.235, 0.022, (0.0, 0.66, 0.0), bz_, segs=14, tube=5, name="LegCollar")
    # basin: a deep bowl with a rolled rim and a hollow for the fire
    k.lathe([(0.0, 0.80), (0.16, 0.80), (0.36, 0.90), (0.50, 1.06), (0.54, rim_y), (0.50, rim_y + 0.01), (0.46, 1.08), (0.30, 0.98), (0.0, 0.96)], (0.0, 0.0, 0.0), bz_, segs=18, name="Basin")
    k.torus(0.525, 0.032, (0.0, rim_y, 0.0), bz_, segs=18, tube=6, name="Rim")
    for i, gx in enumerate((-0.2, 0.0, 0.2)):
        glyph(k, (i * 2 + 1) % 5, gx, 1.05, math.sqrt(0.47 ** 2 - gx * gx) + 0.012, 0.42, 0.0)
    # the fire bed: black coals, a glowing heart, a few low flames
    k.lathe([(0.0, 1.085), (0.45, 1.085), (0.0, 1.10)], (0.0, 0.0, 0.0), W("Coal"), segs=12, name="CoalBed")
    for i in range(11):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.0, 0.34)
        glow = i % 3 != 0
        stone(k, (math.cos(a) * r, 1.13 + (0.34 - r) * 0.18, math.sin(a) * r), (0.13, 0.10, 0.12), W("EmberGlow") if glow else W("Coal"), rng, tilt=30.0, name="Ember" if glow else "CoalLump")
    flame(k, (0.0, 1.17, 0.0), 0.68, 0.14, 1)
    flame(k, (-0.16, 1.14, 0.06), 0.40, 0.09, 2)
    flame(k, (0.15, 1.14, -0.04), 0.34, 0.08, 3)
    return k.finish(out_path)


# ===========================================================================
# Chapter VIII - Stregoicavar
# ===========================================================================
def _oct_r(apothem, a):
    """Distance from the axis to the surface of an eight-sided column (one flat faces +z) at angle a."""
    step = math.tau / 8
    local = (a - math.pi / 2 + step / 2) % step - step / 2
    return apothem / math.cos(local)


def build_black_stone(out_path):
    """The Black Stone: an eight-sided shaft of volcanic glass sixteen feet high on a rough footing, ringed by
    three carved bands of toads and serpents, with a red-lit fracture climbing its north face.
    Footprint 2.7 x 2.5 (x -1.35..1.35, z -1.25..1.25); 5.3 tall. The fracture runs up the face toward the camera."""
    k = Kit()
    k.uv_scale = 0.7
    rng = random.Random(8)
    obs = W("BlackObsidian")
    y0, y1 = 0.36, 5.24
    ap0, ap1 = 0.62, 0.50

    def ap(y):
        return ap0 + (ap1 - ap0) * (y - y0) / (y1 - y0)

    def ring(y, a, grow=0.0):
        rr = (a + grow) / math.cos(math.pi / 8)
        return [(math.cos(math.pi / 8 + math.tau * i / 8) * rr, y, math.sin(math.pi / 8 + math.tau * i / 8) * rr) for i in range(8)]

    k.loft([ring(y0, ap0), ring(2.0, ap(2.0)), ring(3.6, ap(3.6)), ring(y1 - 0.14, ap(y1 - 0.14)), ring(y1, ap1 * 0.72)], obs, name="Shaft", smooth=20.0)
    # footing: two rough courses of mountain stone, the lower one half sunk
    for (r, h, y, n) in ((1.18, 0.22, 0.10, 11), (0.92, 0.22, 0.27, 9)):
        for i in range(n):
            a = math.tau * (i + rng.uniform(-0.15, 0.15)) / n
            w = math.tau * r / n
            stone(k, (math.cos(a) * r * 0.86, y, math.sin(a) * r * 0.86), (w * 1.05, h, r * 0.42), W("Limestone"), rng, tilt=4.0, name="Footing").rotation_euler = (0, 0, 0)
    k.cyl(0.90, 0.86, 0.36, (0.0, 0.18, 0.0), W("Limestone"), segs=8, rot=(0, 22.5, 0), name="FootingCore", smooth=25.0)
    # three carved bands
    relief = W("FriezeStone")
    for bi, by in enumerate((1.34, 2.72, 4.10)):
        a_ = ap(by)
        k.loft([ring(by - 0.21, a_, 0.012), ring(by - 0.19, a_, 0.03), ring(by + 0.19, a_, 0.03), ring(by + 0.21, a_, 0.012)], relief, name="FriezeBand", smooth=25.0, cap_start=False, cap_end=False)
        # the serpent winds right round the stone
        path = []
        steps = 40
        for i in range(steps + 1):
            a = math.tau * i / steps
            rr = _oct_r(a_ + 0.045, a)
            path.append((math.cos(a) * rr, by + 0.10 * math.sin(a * 6.0 + bi * 1.3), math.sin(a) * rr))
        k.tube(path[:-1], 0.030, relief, segs=4, name="Serpent", closed=True)
        # a squatting toad on each face, between the serpent's coils
        for f in (-2, -1, 0, 1, 2):
            a = math.pi / 2 + math.tau * f / 8
            rr = a_ + 0.05
            tx, tz = math.cos(a) * rr, math.sin(a) * rr
            yaw = math.degrees(math.atan2(tx, tz))
            ty = by - 0.085 * math.sin(a * 6.0 + bi * 1.3 + 0.2)
            k.sphere(0.075, (tx, ty, tz), relief, scale=(1.25, 0.82, 0.55), segs=8, rings=5, rot=(0, yaw, 0), name="FriezeToad")
            for ex in (-1, 1):
                k.sphere(0.022, (tx + math.cos(a + math.pi / 2) * ex * 0.045 + math.cos(a) * 0.022, ty + 0.05, tz + math.sin(a + math.pi / 2) * ex * 0.045 + math.sin(a) * 0.022), relief, segs=5, rings=4, name="FriezeToadEye")
    # characters cut between the bands on the camera-side faces; the lowest ten feet were hacked at long ago
    for f in (-1, 0, 1):
        a = math.pi / 2 - f * math.tau / 8
        yaw = math.degrees(f * math.tau / 8)
        row = 0
        for gy in (0.78, 1.82, 2.18, 3.18, 3.56, 4.56):
            a_ = ap(gy) + 0.006
            for c in (-1, 0, 1):
                off = c * 0.13
                gx = math.cos(a) * a_ + math.cos(a - math.pi / 2) * off
                gz = math.sin(a) * a_ + math.sin(a - math.pi / 2) * off
                defaced = gy < 3.0 and rng.random() < 0.55
                if f == 0 and gy < 3.4 and c >= 0:
                    continue        # the fracture has taken these
                if defaced:
                    k.box((0.11, 0.13, 0.008), (gx, gy + rng.uniform(-0.02, 0.02), gz), W("DefacedScar"), bevel=0.0, rot=(0, yaw, rng.uniform(-30, 30)), name="Defaced")
                else:
                    kd = (row + c + f) % 5
                    for (dx, dy, ln, ang) in (((0, 0.03, 0.10, 0.0), (0, -0.03, 0.10, 0.0), (0, 0, 0.09, 62.0)), ((-0.03, 0, 0.12, 90.0), (0.03, 0, 0.12, 90.0), (0, -0.07, 0.10, 0.0)),
                                              ((-0.025, 0.015, 0.10, 58.0), (0.025, 0.015, 0.10, -58.0)), ((0, 0, 0.13, 90.0), (0, 0.04, 0.08, 0.0)), ((0, 0, 0.12, 30.0), (0, 0, 0.12, -30.0)))[kd]:
                        px = gx + math.cos(a - math.pi / 2) * dx
                        pz = gz + math.sin(a - math.pi / 2) * dx
                        k.box((ln, 0.014, 0.008), (px, gy + dy, pz), W("DefacedScar"), bevel=0.0, rot=(0, yaw, ang), name="Character")
            row += 1
    # the northern fracture: a dark split with fire in it, forking near the top
    seam = [(0.10, 0.40), (0.16, 0.86), (0.07, 1.16), (0.20, 1.62), (0.11, 2.02), (0.24, 2.46), (0.15, 2.94), (0.27, 3.30), (0.19, 3.62)]

    def on_face(x, y, lift):
        return (x, y, ap(y) + lift)
    sweep(k, [on_face(x, y, 0.004) for (x, y) in seam], 0.04, M("Void"), segs=4, radii=[0.065, 0.06, 0.055, 0.055, 0.05, 0.045, 0.04, 0.03, 0.012], name="FractureGap")
    sweep(k, [on_face(x, y, 0.034) for (x, y) in seam], 0.016, W("SeamGlow"), segs=4, radii=[0.022, 0.020, 0.018, 0.018, 0.016, 0.014, 0.012, 0.009, 0.004], name="FractureSeam")
    for branch in ([(0.20, 1.62), (0.34, 1.86), (0.38, 2.10)], [(0.11, 2.02), (-0.05, 2.20), (-0.10, 2.44)], [(0.07, 1.16), (-0.09, 1.02)]):
        sweep(k, [on_face(x, y, 0.004) for (x, y) in branch], 0.02, M("Void"), segs=4, radii=[0.035, 0.022, 0.008][:len(branch)], name="FractureGap")
        sweep(k, [on_face(x, y, 0.024) for (x, y) in branch], 0.008, W("SeamGlow"), segs=4, radii=[0.011, 0.007, 0.003][:len(branch)], name="FractureSeam")
    # shed flakes of glass at the foot of the fracture, coarse summit grass round the footing
    for (sx, sz, s) in ((0.30, 1.02, 0.16), (0.02, 1.12, 0.11), (0.55, 0.92, 0.09)):
        stone(k, (sx, s * 0.3, sz), (s * 1.5, s * 0.6, s), obs, rng, tilt=25.0, name="Flake")
    for (gx, gz, r) in ((-0.95, 0.72, 0.26), (0.92, 0.70, 0.22), (-0.3, 1.05, 0.18), (1.15, -0.2, 0.2), (-1.15, -0.1, 0.22)):
        patch(k, (gx, 0.02, gz), r, W("Grass"), squash=0.30, seed=int(gx * 10), name="Tussock")
    return k.finish(out_path)


def _pine_branch(k, start, reach, rise, r0, rng, pads, z_drift=0.0):
    """One wind-dragged bough: it leaves the trunk, sags, then lifts at the tip. Needle pads sit along its outer half."""
    n = 4
    path, radii = [start], [r0]
    for i in range(1, n + 1):
        t = i / n
        sag = -0.22 * math.sin(t * math.pi) * abs(reach) * 0.35
        path.append((start[0] + reach * t + rng.uniform(-0.05, 0.05), start[1] + rise * t * t + sag + rng.uniform(-0.04, 0.04), start[2] + z_drift * t + rng.uniform(-0.05, 0.05)))
        radii.append(r0 * (1.0 - 0.78 * t))
    sweep(k, path, r0, W("PineBark"), segs=5, radii=radii, name="Bough")
    for t_i in (2, 3, 4):
        p = path[t_i]
        pads.append((p[0], p[1] + 0.06, p[2], abs(reach) * (0.20 + 0.05 * t_i)))


def build_pine(out_path):
    """A Carpathian mountain pine twisted by a lifetime of ridge wind: a corkscrewed leaning trunk, every bough
    dragged the same way, flat dark pads of needles and a dead silver top. It grips a split rock.
    Footprint 5.6 x 2.1 (x -1.3..4.3, z -1.05..1.05); 6.6 tall."""
    k = Kit()
    k.uv_scale = 1.6
    rng = random.Random(55)
    bark = W("PineBark")
    trunk = [(0.0, 0.0, 0.0), (0.08, 0.50, 0.03), (-0.10, 1.15, -0.02), (0.14, 1.85, 0.04), (0.10, 2.60, -0.03), (0.42, 3.35, 0.02), (0.52, 4.10, -0.02), (0.95, 4.80, 0.02), (1.22, 5.40, 0.0), (1.62, 5.85, 0.0)]
    radii = [0.40, 0.30, 0.27, 0.25, 0.22, 0.20, 0.17, 0.13, 0.09, 0.05]
    sweep(k, trunk, 0.3, bark, segs=9, radii=radii, name="Trunk", smooth=60.0)
    # the dead top: a bare silver spike and one snapped bough on the windward side
    sweep(k, [trunk[-1], (1.80, 6.25, 0.02), (1.86, 6.58, 0.0)], 0.04, W("DeadWood"), segs=5, radii=[0.05, 0.03, 0.008], name="DeadTop")
    sweep(k, [trunk[4], (-0.35, 2.95, 0.05), (-0.72, 3.02, 0.08)], 0.05, W("DeadWood"), segs=5, radii=[0.075, 0.05, 0.03], name="Snag")
    sweep(k, [trunk[6], (0.20, 4.42, -0.04), (-0.02, 4.62, -0.06)], 0.04, W("DeadWood"), segs=5, radii=[0.055, 0.035, 0.012], name="Snag")
    # roots clawed over a split boulder
    stone(k, (-0.25, 0.20, 0.10), (1.25, 0.46, 0.95), W("Limestone"), rng, tilt=5.0, name="RootRock")
    stone(k, (0.72, 0.15, 0.25), (0.75, 0.34, 0.70), W("Limestone"), rng, tilt=8.0, name="RootRock")
    for i in range(6):
        a = math.tau * i / 6 + 0.5
        dx, dz = math.cos(a), math.sin(a) * 0.75
        sweep(k, [(dx * 0.16, 0.55, dz * 0.16), (dx * 0.42, 0.44, dz * 0.42), (dx * 0.78, 0.22, dz * 0.78), (dx * 1.02, 0.03, dz * 1.02)], 0.07, bark, segs=5, radii=[0.14, 0.11, 0.07, 0.03], name="Root")
    # boughs: all dragged downwind (+x); the short windward ones are mostly dead
    pads = []
    for (ti, reach, rise, r0, zd) in ((3, 1.9, 0.30, 0.10, 0.35), (4, 2.5, 0.42, 0.11, -0.40), (5, 2.3, 0.36, 0.10, 0.45), (6, 2.7, 0.40, 0.095, -0.30),
                                      (7, 2.2, 0.38, 0.08, 0.30), (8, 1.9, 0.30, 0.065, -0.25), (9, 1.4, 0.16, 0.045, 0.10), (5, -0.9, 0.22, 0.06, -0.2), (7, -0.7, 0.20, 0.05, 0.2)):
        _pine_branch(k, trunk[ti], reach, rise, r0, rng, pads, zd)
    needle = W("PineNeedle")
    for i, (px, py, pz, s) in enumerate(pads):
        s = max(0.26, min(0.62, s))
        ph = rng.uniform(0, 6.0)

        def ragged(v, ph=ph, s=s):
            f = 1.0 + 0.16 * math.sin(v.x * 7.0 / s + ph) * math.sin(v.y * 6.0 / s + ph * 1.3)
            return Vector((v.x * f, v.y * f, v.z))
        k.sphere(s, (px + rng.uniform(-0.08, 0.14), py, pz), needle, scale=(1.5, 0.30, 1.0), segs=8, rings=4, rot=(rng.uniform(-6, 6), rng.uniform(0, 90), rng.uniform(-10, 4)), deform=ragged, name="NeedlePad")
        if i % 2 == 0:
            k.sphere(s * 0.6, (px + s * 0.5, py + 0.16, pz + rng.uniform(-0.2, 0.2)), needle, scale=(1.4, 0.34, 1.0), segs=7, rings=4, rot=(0, rng.uniform(0, 90), rng.uniform(-8, 8)), name="NeedlePad")
    for (gx, gz, r) in ((-0.95, 0.5, 0.24), (1.25, 0.6, 0.2), (0.3, 0.85, 0.18)):
        patch(k, (gx, 0.02, gz), r, W("Grass"), squash=0.32, seed=int(gx * 10), name="Tussock")
    return k.finish(out_path)


def build_ruin_wall(out_path):
    """A crumbled medieval Magyar hillside wall with a round-headed gateway that has lost its right half:
    the left springing and crown still hang over a broken pier. Loophole, fallen voussoirs, moss.
    Footprint 6.3 x 1.25 (x -3.15..3.15, z -0.40..0.85); 3.45 tall."""
    k = Kit()
    k.uv_scale = 1.3
    rng = random.Random(19)
    ms = W("MagyarMasonry")
    ax, ay, ar = 1.0, 1.9, 0.80       # arch centre and radius; the opening is x 0.2..1.8

    def top(x):
        if x < -2.2:
            return 1.05 + (x + 3.05) * 1.7
        if x < 0.2:
            return 3.05 + 0.10 * math.sin(x * 3.0) - (0.45 if -1.25 < x < -0.85 else 0.0)
        if x < 1.15:
            return 3.0 - max(0.0, x - 0.7) * 1.1
        if x < 1.8:
            return 0.0
        if x < 2.35:
            return 1.72
        return max(0.34, 1.15 - (x - 2.35) * 1.15)

    def hole(x, y):
        if 0.2 < x < 1.8 and y < ay:
            return True
        if y >= ay and math.hypot(x - ax, y - ay) < ar + 0.34:
            return True
        return -1.82 < x < -1.58 and 1.45 < y < 2.25      # an arrow loop

    course_wall(k, -3.05, 3.05, top, rng, ms, depth=0.56, hole=hole)
    # the arch ring: voussoirs from the left springing over the crown, then nothing
    for i, ang in enumerate(range(176, 58, -17)):
        a = math.radians(ang)
        big = 0.42 if ang == 91 else 0.36
        k.box((0.255, big, 0.64), (ax + math.cos(a) * (ar + big * 0.5), ay + math.sin(a) * (ar + big * 0.5), 0.02), W("LimestonePale"), bevel=0.03, segs=1,
              rot=(rng.uniform(-1.5, 1.5), 0, ang - 90.0 + rng.uniform(-2, 2)), name="Voussoir", smooth=35.0)
    # dressed jambs and an impost block on the standing side
    for j in range(6):
        k.box((0.30, 0.31, 0.62), (0.07, 0.16 + 0.315 * j, 0.02), W("LimestonePale"), bevel=0.03, segs=1, rot=(0, rng.uniform(-3, 3), 0), name="Jamb", smooth=35.0)
    k.box((0.44, 0.13, 0.70), (0.06, 1.90, 0.03), W("LimestonePale"), bevel=0.03, segs=1, name="Impost", smooth=35.0)
    for j in range(5):
        k.box((0.30, 0.31, 0.62), (1.95, 0.16 + 0.315 * j, 0.02), W("LimestonePale"), bevel=0.03, segs=1, rot=(0, rng.uniform(-4, 4), rng.uniform(-1.5, 1.5)), name="Jamb", smooth=35.0)
    # a worn worked sill for the arrow loop
    k.box((0.50, 0.10, 0.60), (-1.70, 1.40, 0.02), W("LimestonePale"), bevel=0.02, segs=1, name="LoopSill", smooth=35.0)
    k.box((0.50, 0.12, 0.60), (-1.70, 2.31, 0.02), W("LimestonePale"), bevel=0.02, segs=1, name="LoopHead", smooth=35.0)
    # what fell: voussoirs and wall stones lying in and before the gateway
    for (sx, sz, s, m) in ((1.25, 0.42, 0.34, "LimestonePale"), (1.62, 0.62, 0.30, "LimestonePale"), (0.80, 0.56, 0.26, "MagyarMasonry"), (2.30, 0.52, 0.32, "MagyarMasonry"),
                           (2.75, 0.44, 0.24, "MagyarMasonry"), (1.45, 0.08, 0.36, "MagyarMasonry"), (0.95, 0.12, 0.28, "LimestonePale"), (-2.75, 0.46, 0.26, "MagyarMasonry"), (2.05, 0.66, 0.2, "LimestonePale")):
        stone(k, (sx, s * 0.36, sz), (s * 1.35, s * 0.72, s), W(m), rng, tilt=16.0, name="Fallen")
    # moss on the tops, grass along the foot, ivy stems up the left face
    for (mx, r) in ((-1.55, 0.2), (-0.55, 0.22), (0.45, 0.18), (2.05, 0.16)):
        patch(k, (mx, top(mx) + 0.03, 0.0), r, M("Moss"), squash=0.4, seed=int(mx * 10), scale_z=1.1, name="Moss")
    for (mx, my, r) in ((-2.3, 1.0, 0.14), (-0.9, 1.6, 0.12), (-0.3, 0.6, 0.15), (2.1, 0.9, 0.11)):
        patch(k, (mx, my, 0.285), r, M("Lichen"), squash=1.0, seed=int(my * 10), segs=8, rings=4, scale_x=1.4, scale_z=0.08, name="Lichen")
    ivy = [(-0.55, 0.0, 0.30), (-0.62, 0.7, 0.30), (-0.45, 1.4, 0.31), (-0.60, 2.1, 0.30), (-0.40, 2.75, 0.30)]
    sweep(k, ivy, 0.02, W("PineBark"), segs=4, radii=[0.028, 0.022, 0.018, 0.014, 0.008], name="IvyStem")
    for n_ in range(16):
        iy = 0.5 + 2.4 * n_ / 15
        ix = -0.52 + 0.10 * math.sin(iy * 4.5) + rng.uniform(-0.30, 0.30)
        patch(k, (ix, iy, 0.295), rng.uniform(0.08, 0.14), W("PineNeedle"), squash=rng.uniform(0.7, 1.1), seed=n_, segs=6, rings=4, scale_x=1.2, scale_z=0.22, name="Ivy")
    for (gx, r) in ((-2.4, 0.26), (-1.0, 0.22), (0.5, 0.2), (2.9, 0.22)):
        patch(k, (gx, 0.02, 0.36), r, W("Grass"), squash=0.34, seed=int(gx * 10), scale_z=0.6, name="Tussock")
    return k.finish(out_path)


def build_watch_fire(out_path):
    """A ridge watch-fire: split timber stacked crosswise inside four iron stakes and a hoop, on a ring of
    stones, burned down to a bed of glowing coals. Spare logs and a poker lie beside it.
    Footprint 3.0 x 2.0 (x -1.2..1.8, z -1.0..1.0); 2.0 tall to the flame tips."""
    k = Kit()
    k.uv_scale = 2.0
    rng = random.Random(29)
    # hearth ring and ash bed
    for i in range(11):
        a = math.tau * i / 11
        stone(k, (math.cos(a) * 0.95, 0.12, math.sin(a) * 0.86), (0.42, 0.26, 0.34), W("Limestone"), rng, tilt=8.0, name="HearthStone").rotation_euler = (0, 0, 0)
    k.lathe([(0.0, 0.03), (0.86, 0.03), (0.80, 0.07), (0.0, 0.10)], (0.0, 0.0, 0.0), W("Ash"), segs=12, name="AshBed")
    # the stack: four tiers laid crosswise, shrinking as they rise
    for tier in range(4):
        y = 0.20 + tier * 0.21
        half = 0.62 - tier * 0.07
        off = 0.40 - tier * 0.06
        for s in (-1, 1):
            if tier % 2 == 0:
                log(k, (-half, y, s * off), (half, y + rng.uniform(-0.02, 0.02), s * off + rng.uniform(-0.05, 0.05)), 0.10, rng)
            else:
                log(k, (s * off, y, -half), (s * off + rng.uniform(-0.05, 0.05), y + rng.uniform(-0.02, 0.02), half), 0.10, rng)
    # a few uprights leaned into the middle, burned through at the top
    for i in range(5):
        a = math.tau * i / 5 + 0.3
        log(k, (math.cos(a) * 0.34, 0.95, math.sin(a) * 0.30), (math.cos(a) * 0.06, 1.55 + rng.uniform(-0.1, 0.1), math.sin(a) * 0.06), 0.065, rng, name="Upright")
    # iron: four stakes, a hoop to hold the stack, and a hook for the signal kettle
    iron = M("Iron")
    for sx in (-1, 1):
        for sz in (-1, 1):
            sweep(k, [(sx * 0.70, 0.0, sz * 0.62), (sx * 0.69, 0.8, sz * 0.61), (sx * 0.72, 1.42, sz * 0.63)], 0.022, iron, segs=5, radii=[0.026, 0.022, 0.012], name="Stake")
    hoop = [(math.cos(math.tau * i / 16) * 0.72 * (1.0 if i % 4 else 1.36), 1.06, math.sin(math.tau * i / 16) * 0.64 * (1.0 if i % 4 else 1.36)) for i in range(16)]
    hoop = [(max(-0.71, min(0.71, x)), y, max(-0.63, min(0.63, z))) for (x, y, z) in hoop]
    k.tube(hoop, 0.018, iron, segs=5, name="Hoop", closed=True)
    # the coals: a glowing heart under and through the stack
    for i in range(16):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.0, 0.50)
        glow = i % 4 != 0
        stone(k, (math.cos(a) * r, 0.14 + rng.uniform(0.0, 0.10), math.sin(a) * r), (0.16, 0.12, 0.15), W("EmberGlow") if glow else W("Coal"), rng, tilt=30.0, name="Coal" if glow else "CoalLump")
    k.sphere(0.30, (0.0, 0.62, 0.0), W("EmberGlow"), scale=(1.0, 0.9, 0.9), segs=8, rings=5, name="Heart")
    flame(k, (0.0, 0.95, 0.0), 1.02, 0.20, 11)
    flame(k, (-0.26, 0.86, 0.12), 0.62, 0.13, 12)
    flame(k, (0.24, 0.90, -0.10), 0.70, 0.12, 13)
    flame(k, (0.05, 0.62, 0.42), 0.40, 0.09, 14)
    # the woodpile and poker
    for (lx, ly, lz) in ((1.38, 0.10, 0.10), (1.56, 0.10, 0.16), (1.47, 0.27, 0.13)):
        log(k, (lx, ly, lz - 0.55), (lx + rng.uniform(-0.04, 0.04), ly, lz + 0.50), 0.095, rng, name="SpareLog")
    sweep(k, [(-1.15, 0.03, 0.55), (-0.70, 0.30, 0.20), (-0.52, 0.42, 0.06)], 0.012, iron, segs=4, name="Poker")
    return k.finish(out_path)


def build_crag(out_path):
    """A stratified outcrop of dark mountain limestone: tilted beds stepping up to a broken crest, with
    scree at its foot and grass on the ledges.
    Footprint 5.6 x 2.2 (x -2.8..2.8, z -1.2..1.0); 3.4 tall."""
    k = Kit()
    k.uv_scale = 0.75
    rng = random.Random(37)
    dip = math.tan(math.radians(13.0))     # the beds rise to the right
    y = -0.25
    beds = 8
    for b in range(beds):
        t = b / (beds - 1)
        thick = rng.uniform(0.34, 0.56)
        rx = 2.75 - 1.35 * t ** 1.15
        rz = 1.02 - 0.50 * t
        cx = 0.55 * t + rng.uniform(-0.12, 0.12) + 0.2
        cz = -0.12 - 0.22 * t
        n = 9
        jit = [rng.uniform(0.80, 1.08) for _ in range(n)]
        turn = rng.uniform(0, 1.0)

        def footprint(yy, shrink):
            pts = []
            for i in range(n):
                a = turn + math.tau * i / n
                px = cx + math.cos(a) * rx * jit[i] * shrink
                pz = cz + math.sin(a) * rz * jit[i] * shrink
                pts.append((px, max(-0.3, yy + px * dip), pz))
            return pts
        mat_name = "LimestonePale" if b in (2, 5) else "Limestone"
        k.loft([footprint(y, 1.0), footprint(y + thick * 0.5, 1.03), footprint(y + thick, 0.95)], W(mat_name), name="Bed", smooth=24.0)
        if 0 < b < beds - 1 and b % 2 == 1:
            patch(k, (cx - rx * 0.55, y + thick + (cx - rx * 0.55) * dip + 0.02, cz + rz * 0.5), 0.26, W("Grass"), squash=0.36, seed=b, name="LedgeGrass")
        y += thick * 0.93
    # a broken tooth on the crest, scree and a tussock or two at the foot
    stone(k, (1.15, y + 1.15 * dip + 0.2, -0.3), (0.7, 0.62, 0.5), W("Limestone"), rng, tilt=12.0, name="CrestTooth")
    for (sx, sz, s) in ((-1.9, 0.82, 0.34), (-0.9, 0.92, 0.26), (0.2, 0.88, 0.40), (1.3, 0.84, 0.24), (2.2, 0.72, 0.32), (-2.5, 0.5, 0.22), (0.9, 0.95, 0.18)):
        stone(k, (sx, s * 0.34, sz), (s * 1.4, s * 0.7, s), W("Limestone" if rng.random() < 0.7 else "LimestonePale"), rng, tilt=18.0, name="Scree")
    for (gx, gz, r) in ((-1.4, 0.9, 0.22), (1.8, 0.86, 0.2), (2.6, 0.3, 0.2)):
        patch(k, (gx, 0.02, gz), r, W("Grass"), squash=0.34, seed=int(gx * 10), name="Tussock")
    return k.finish(out_path)
