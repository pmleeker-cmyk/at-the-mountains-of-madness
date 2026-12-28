"""
Modular 3D expedition architecture & prop kits (kit_*.glb) replacing raw
BoxMesh/PrismMesh slabs in scripts/world/world_builder.gd:
  - kit_expedition_crate.glb   (0.96 x 0.68 x 0.72, sits on y=0)
  - kit_cyclopean_catwalk.glb  (1.00 x 0.26 x 1.50 unit span, top at y=0)
  - kit_ice_shelf.glb          (1.00 x 0.28 x 1.52 unit span, top at y=0)
  - kit_basalt_arch.glb        (1.00 x 1.00 x 1.42 unit lintel, bottom at y=0)

Run:
    blender -b --python blender/build_generated.py -- kit_
"""

import math
import random

import numpy as np

from northwing_kit import Kit, _fbm, _normal_from_height, _save_image, _tint, mat, tex_stone
from town_kit_shared import patch, stone, sweep, wave_slab

TEX = 256


def tex_crate_pine(name, size=TEX, seed=29):
    """Weathered 1931 Miskatonic pine slats with frost dust and dark plank grooves."""
    v = np.linspace(0, 1, size, endpoint=False)[None, :]
    warp = _fbm(size, seed, 3, 2)
    grain = np.sin((v * 76.0 + warp * 2.8) * math.pi) * 0.5 + 0.5
    fine = np.tile(np.random.default_rng(seed).random((1, size)), (size, 1))
    plank = np.tile(np.repeat(np.random.default_rng(seed + 2).random(6), size // 6 + 1)[:size][None, :], (size, 1))
    h = np.clip(grain * 0.22 + fine * 0.20 + plank * 0.28 + _fbm(size, seed + 5, 4, 6) * 0.30, 0, 1)
    rgb = _tint(h, (0.14, 0.095, 0.058), (0.36, 0.26, 0.16))
    seam = (np.arange(size) % max(1, size // 6) < 2)[None, :].repeat(size, axis=0)
    rgb[seam] *= 0.42
    frost = np.clip((_fbm(size, seed + 17, 4, 5) - 0.62) * 4.5, 0, 1)[..., None]
    rgb = rgb * (1.0 - frost * 0.45) + np.array((0.76, 0.84, 0.90))[None, None, :] * frost * 0.45
    relief = np.where(seam, 0.0, 0.55 + grain * 0.25 + fine * 0.20)
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(relief, 2.2), True)


def tex_cyclopean_basalt(name, size=TEX, seed=53):
    """Carved five-sided Antarctic basalt: deep slate stone, chiselled seams & subtle mineral flecks."""
    base = _fbm(size, seed, 4, 4)
    detail = _fbm(size, seed + 7, 4, 14)
    h = np.clip(base * 0.62 + detail * 0.38, 0, 1)
    rgb = _tint(h, (0.045, 0.056, 0.072), (0.14, 0.17, 0.21))
    # Horizontal dressed-course tooling seams
    seam = (np.arange(size) % (size // 4) < 2)[:, None].repeat(size, axis=1)
    rgb[seam] *= 0.45
    relief = np.where(seam, 0.0, h)
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(relief, 2.4), True)


def tex_glacial_ice(name, size=TEX, seed=71):
    """Layered glacial blue ice with internal fracture strata and matte frost crust."""
    base = _fbm(size, seed, 4, 3)
    veins = np.abs(_fbm(size, seed + 11, 4, 9) - 0.5) * 2.0
    crack = np.clip((0.12 - veins) * 8.0, 0, 1)
    h = np.clip(base * 0.68 + veins * 0.32, 0, 1)
    rgb = _tint(h, (0.16, 0.32, 0.46), (0.44, 0.66, 0.80))
    rgb = rgb * (1.0 - crack[..., None] * 0.55) + np.array((0.72, 0.88, 0.96))[None, None, :] * crack[..., None] * 0.55
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(h - crack * 0.4, 1.8), True)


def tex_metal(name, dark, light, size=128, seed=13):
    strokes = np.tile(_fbm(size, seed, 3, 28)[:1, :], (size, 1)) * 0.65 + _fbm(size, seed + 3, 3, 6) * 0.35
    return _save_image(name, _tint(strokes, dark, light)), _save_image(name + "_n", _normal_from_height(strokes, 1.2), True)


def KM(name):
    if name == "Pine":
        return mat(name, rough=0.84, tex=tex_crate_pine("kit_crate_pine"), normal_strength=1.0)
    if name == "Basalt":
        return mat(name, rough=0.86, metal=0.10, tex=tex_cyclopean_basalt("kit_cyclopean_basalt"), normal_strength=1.1)
    if name == "BasaltDark":
        return mat(name, rough=0.92, metal=0.06, tex=tex_stone("kit_basalt_dark", (0.025, 0.032, 0.044), (0.085, 0.105, 0.13), size=TEX, seed=61), normal_strength=1.0)
    if name == "GlacialIce":
        return mat(name, rough=0.34, metal=0.05, tex=tex_glacial_ice("kit_glacial_ice"), normal_strength=0.95, emission=(0.14, 0.36, 0.50), em_strength=0.18)
    if name == "SnowCap":
        # Calibrated cool glacial snow (0.64-0.78) so Forward+ shadows & lantern pools never clip white
        return mat(name, (0.66, 0.75, 0.84), rough=0.92, metal=0.0)
    if name == "Iron":
        return mat(name, rough=0.46, metal=0.86, tex=tex_metal("kit_iron", (0.06, 0.065, 0.075), (0.24, 0.26, 0.29), seed=13), normal_strength=0.7)
    if name == "Brass":
        return mat(name, rough=0.30, metal=0.92, tex=tex_metal("kit_brass", (0.38, 0.26, 0.10), (0.88, 0.68, 0.30), seed=19), normal_strength=0.6)
    if name == "Stencil":
        return mat(name, (0.76, 0.72, 0.60), rough=0.92, metal=0.0)
    if name == "Rope":
        return mat(name, (0.48, 0.42, 0.30), rough=0.95, metal=0.0)
    if name == "TarredOak":
        return mat(name, rough=0.42, metal=0.04, tex=tex_stone("kit_tarred_oak", (0.048, 0.062, 0.058), (0.145, 0.175, 0.165), size=TEX, seed=173), normal_strength=1.05)
    if name == "Fieldstone":
        return mat(name, rough=0.88, metal=0.04, tex=tex_stone("kit_fieldstone", (0.095, 0.092, 0.082), (0.255, 0.242, 0.215), size=TEX, seed=191), normal_strength=1.15)
    if name == "FieldstoneMoss":
        return mat(name, rough=0.90, metal=0.02, tex=tex_stone("kit_fieldstone_moss", (0.068, 0.088, 0.062), (0.175, 0.205, 0.145), size=TEX, seed=197), normal_strength=1.0)
    if name == "Walnut":
        return mat(name, rough=0.38, metal=0.06, tex=tex_stone("kit_walnut", (0.095, 0.055, 0.032), (0.245, 0.150, 0.092), size=TEX, seed=211), normal_strength=0.85)
    if name == "LeatherBook":
        return mat(name, (0.28, 0.11, 0.09), rough=0.62, metal=0.04)
    # --- v5.8 apparatus kits: strong rough/gloss separation so Forward+ specular and the ink pass read them ---
    if name == "Mahogany":
        return mat(name, rough=0.34, metal=0.04, tex=tex_stone("kit_mahogany", (0.105, 0.040, 0.026), (0.300, 0.125, 0.070), size=TEX, seed=223), normal_strength=0.7)
    if name == "Obsidian":       # volcanic glass: near-black and slick
        return mat(name, rough=0.16, metal=0.30, tex=tex_stone("kit_obsidian", (0.018, 0.014, 0.030), (0.085, 0.065, 0.125), size=TEX, seed=227), normal_strength=0.6)
    if name == "Bronze":
        return mat(name, rough=0.44, metal=0.88, tex=tex_metal("kit_bronze", (0.20, 0.13, 0.07), (0.56, 0.40, 0.22), seed=29), normal_strength=0.7)
    if name == "Titanium":       # the Great Race's pale brushed alloy
        return mat(name, rough=0.26, metal=0.90, tex=tex_metal("kit_titanium", (0.36, 0.41, 0.45), (0.78, 0.84, 0.88), seed=31), normal_strength=0.6)
    if name == "CastIron":       # naval casting: dark and rough beside the polished brass
        return mat(name, rough=0.74, metal=0.70, tex=tex_metal("kit_cast_iron", (0.035, 0.040, 0.048), (0.15, 0.165, 0.185), seed=37), normal_strength=1.0)
    if name == "CyanGlow":
        return mat(name, (0.30, 0.80, 0.86), rough=0.30, metal=0.0, emission=(0.42, 0.92, 0.96), em_strength=1.6)
    if name == "VioletGlow":
        return mat(name, (0.56, 0.32, 0.90), rough=0.24, metal=0.10, emission=(0.74, 0.44, 1.0), em_strength=1.5)
    if name == "Glass":          # specimen vials
        return mat(name, (0.62, 0.80, 0.80), rough=0.08, metal=0.0, emission=(0.30, 0.62, 0.58), em_strength=0.6)
    if name == "Ore":            # the Marsh refinery's pale gold alloy
        return mat(name, (0.80, 0.70, 0.28), rough=0.22, metal=0.90, emission=(0.54, 0.92, 0.78), em_strength=1.3)
    if name == "RadiumDial":     # luminous instrument face: keeps the apparatus findable in the dark
        return mat(name, (0.66, 0.92, 0.80), rough=0.40, metal=0.0, emission=(0.46, 0.95, 0.80), em_strength=1.5)
    if name == "Ivory":          # dial faces and vernier scales
        return mat(name, (0.80, 0.76, 0.62), rough=0.55, metal=0.0)
    return mat(name, (0.2, 0.2, 0.2), rough=0.85)


# ---------------------------------------------------------------------------
# 1. Miskatonic 1931 Supply Crate (0.96 x 0.68 x 0.72, base at y=0)
# ---------------------------------------------------------------------------
def build_expedition_crate(out_path):
    k = Kit()
    pine = KM("Pine")
    iron = KM("Iron")
    brass = KM("Brass")
    stencil = KM("Stencil")
    rope = KM("Rope")

    # Recessed core body
    k.box((0.88, 0.60, 0.64), (0.0, 0.34, 0.0), pine, bevel=0.008, name="CrateCore")

    # Four thick corner posts + top/bottom perimeter frame rails (creates deep SSAO pockets)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            k.box((0.085, 0.68, 0.085), (sx * 0.435, 0.34, sz * 0.315), pine, bevel=0.010, name="CornerPost")
    for sy in (0.045, 0.635):
        for sz in (-1.0, 1.0):
            k.box((0.95, 0.085, 0.075), (0.0, sy, sz * 0.32), pine, bevel=0.009, name="FrontRail")
        for sx in (-1.0, 1.0):
            k.box((0.075, 0.085, 0.71), (sx * 0.44, sy, 0.0), pine, bevel=0.009, name="SideRail")

    # Planked lid slats + slight pry gap
    for i, lz in enumerate((-0.22, 0.0, 0.22)):
        k.box((0.96, 0.045, 0.205), (0.0, 0.658, lz), pine, bevel=0.008, name=f"LidPlank_{i}")

    # Diagonal cross-brace on front & back faces
    for sz in (-1.0, 1.0):
        k.box((0.92, 0.075, 0.045), (0.0, 0.34, sz * 0.335), pine, bevel=0.006, rot=(0.0, 0.0, 31.0 * sz), name="DiagBrace")

    # Forged iron strapping bands & brass corner cleats with rivet studs
    for sx in (-0.34, 0.34):
        k.box((0.042, 0.692, 0.734), (sx, 0.342, 0.0), iron, bevel=0.004, name="IronBand")
    k.box((0.975, 0.055, 0.734), (0.0, 0.50, 0.0), iron, bevel=0.004, name="MidBand")
    for sx in (-1.0, 1.0):
        for sy in (0.06, 0.62):
            for sz in (-1.0, 1.0):
                k.box((0.095, 0.095, 0.095), (sx * 0.435, sy, sz * 0.315), brass, bevel=0.006, name="BrassCleat")

    # Front faded expedition manifest plate & side rope carry handles
    k.box((0.28, 0.14, 0.012), (0.0, 0.35, 0.352), stencil, bevel=0.002, name="StencilPlate")
    for sx in (-1.0, 1.0):
        pts = [
            (sx * 0.48, 0.42, -0.14),
            (sx * 0.525, 0.33, -0.07),
            (sx * 0.525, 0.33, 0.07),
            (sx * 0.48, 0.42, 0.14),
        ]
        sweep(k, pts, 0.016, rope, segs=6, name="RopeHandle")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 2. Carved Cyclopean Catwalk Unit (1.0 x 0.26 x 1.50, top strictly at y=0)
# ---------------------------------------------------------------------------
def build_cyclopean_catwalk(out_path):
    k = Kit()
    basalt = KM("Basalt")
    dark = KM("BasaltDark")
    brass = KM("Brass")

    # Main carved stone deck with dressed paver slabs along the top (y=-0.06..0.0)
    k.box((1.0, 0.16, 1.46), (0.0, -0.14, 0.0), basalt, bevel=0.012, name="CatwalkCore")
    for i, px in enumerate((-0.25, 0.25)):
        k.box((0.485, 0.068, 1.50), (px, -0.034, 0.0), basalt, bevel=0.010, name=f"TopPaver_{i}")

    # Recessed soffit coffer beams underneath (creates crisp SSAO cavities)
    k.box((1.0, 0.065, 1.24), (0.0, -0.228, 0.0), dark, bevel=0.008, name="SoffitBase")
    for bx in (-0.36, 0.0, 0.36):
        k.box((0.12, 0.085, 1.38), (bx, -0.218, 0.0), basalt, bevel=0.008, name="SoffitRib")

    # Five-sided carved relief bosses along the front frieze
    for fx in (-0.30, 0.30):
        k.cyl(0.062, 0.048, 0.055, (fx, -0.135, 0.742), basalt, segs=5, rot=(90.0, 0.0, 18.0), name="FriezeBoss")
        k.cyl(0.026, 0.020, 0.062, (fx, -0.135, 0.752), brass, segs=5, rot=(90.0, 0.0, 18.0), name="FriezeStud")

    # Stepped lower lip molding along the front
    k.box((1.0, 0.045, 0.095), (0.0, -0.238, 0.705), dark, bevel=0.006, name="LowerMolding")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 3. Sculpted Glacial Ice Shelf Unit (1.0 x 0.28 x 1.52, top strictly at y=0)
# ---------------------------------------------------------------------------
def build_ice_shelf(out_path):
    k = Kit()
    ice = KM("GlacialIce")
    snow = KM("SnowCap")
    rng = random.Random(71)

    # Multi-layered fractured glacial ice shelf body (y=-0.28..-0.05)
    k.box((1.0, 0.18, 1.48), (0.0, -0.155, 0.0), ice, bevel=0.018, segs=1, name="IceDeckCore")
    # Faceted protruding crystalline shelf strata on front & underside for 3D depth+normal silhouettes
    for i, fx in enumerate((-0.34, 0.0, 0.34)):
        h_var = 0.13 + (i % 2) * 0.04
        z_off = 0.71 + (0.03 if i == 1 else 0.0)
        k.box((0.35, h_var, 0.14), (fx, -0.15 - (i % 2) * 0.02, z_off), ice, bevel=0.022, segs=1, rot=(4.0 * (i - 1), 0.0, (i - 1) * 3.0), name=f"IceFacet_{i}")
    # Sculpted jagged underside ribs
    for bx in (-0.28, 0.24):
        k.cyl(0.18, 0.09, 0.12, (bx, -0.25, 0.15 * (1.0 if bx > 0 else -1.0)), ice, segs=5, rot=(0.0, rng.uniform(0, 45), 180.0), name="IceKeel")

    # Soft wind-drifted cool snow crust on top (y=-0.06..0.0, rolled front lip)
    k.box((1.02, 0.068, 1.54), (0.0, -0.034, 0.0), snow, bevel=0.022, segs=2, name="SnowCrust")
    for idx, sx in enumerate((-0.26, 0.22)):
        patch(k, (sx, -0.005, 0.35 if idx == 0 else -0.25), 0.26, snow, squash=0.14, seed=80 + idx, scale_x=1.45, scale_z=0.95, name=f"SnowDrift_{idx}")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 4. Cyclopean Basalt Crawl-Arch Lintel Unit (1.0 x 1.0 x 1.42, bottom at y=0)
# ---------------------------------------------------------------------------
def build_basalt_arch(out_path):
    k = Kit()
    basalt = KM("Basalt")
    dark = KM("BasaltDark")
    brass = KM("Brass")

    # Massive five-sided cyclopean masonry lintel body (y=0.0..1.0)
    k.box((1.0, 0.94, 1.38), (0.0, 0.49, 0.0), basalt, bevel=0.018, name="LintelCore")

    # Stepped upper crown cornice & lower beveled soffit throat (y=0.0..0.12)
    k.box((1.02, 0.14, 1.50), (0.0, 0.93, 0.02), dark, bevel=0.015, name="CrownCornice")
    k.box((1.02, 0.11, 1.46), (0.0, 0.055, 0.0), dark, bevel=0.014, name="SoffitThroat")

    # Carved voussoir stone blocks along the front face (catches SSAO and 3D normal creases)
    for i, vx in enumerate((-0.34, 0.0, 0.34)):
        vh = 0.56 if i == 1 else 0.48
        k.box((0.29, vh, 0.10), (vx, 0.48, 0.695), basalt, bevel=0.016, name=f"Voussoir_{i}")
    # Central five-pointed Elder keystone medallion on the lintel face
    k.cyl(0.14, 0.11, 0.08, (0.0, 0.48, 0.745), dark, segs=5, rot=(90.0, 0.0, 18.0), name="KeystoneRing")
    k.cyl(0.065, 0.050, 0.095, (0.0, 0.48, 0.755), brass, segs=5, rot=(90.0, 0.0, 54.0), name="KeystoneSeal")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 5. Sculpted Wind-Carved Glacier Snow Ground Tile (8.0 x 4.4, lane at y=0)
# ---------------------------------------------------------------------------
def build_tile_glacier_snow(out_path):
    k = Kit()
    snow = KM("SnowCap")
    ice = KM("GlacialIce")
    dark = KM("BasaltDark")

    # Organic wind-carved rear snowdrift bank & low lateral snow mounds (no flat rectangular
    # foreground slab, so zero straight horizontal ink seam ever appears across the walk lane).
    rng = random.Random(91)
    for i, sx in enumerate((-3.4, -2.1, -0.7, 0.8, 2.2, 3.5)):
        # Sculpted billowing rear snowdrifts rising gently behind the props & glacier cliff base
        patch(k, (sx, 0.02, -1.65 - (i % 2) * 0.25), 0.72 + (i % 3) * 0.14, snow, squash=0.28, seed=90 + i, scale_x=1.85, scale_z=0.95, name=f"RearDrift_{i}")
        if i % 2 == 0:
            # Half-buried glacial ice ribs and wind-scoured basalt scree peeking from the rear bank
            stone(k, (sx + 0.35, 0.05, -1.92), (0.56, 0.24, 0.38), ice if i % 4 == 0 else dark, rng, tilt=10.0, name=f"IceOutcrop_{i}")

    # Subtle low snow-crust pillows along the outer rear margin (z = -1.05..-1.25, clear of walk lane)
    for j, mx in enumerate((-2.8, -0.4, 2.0)):
        patch(k, (mx, -0.01, -1.18 + (j % 2) * 0.10), 0.42, snow, squash=0.14, seed=115 + j, scale_x=2.1, scale_z=0.72, name=f"LaneDrift_{j}")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 6. Cracked Five-Sided Cyclopean Flagstone Floor Tile (8.0 x 4.2, top y=0)
# ---------------------------------------------------------------------------
def build_tile_cyclopean_flagstone(out_path):
    k = Kit()
    basalt = KM("Basalt")
    dark = KM("BasaltDark")
    rng = random.Random(107)

    # Dark recessed mortar bed underneath the flagstones (catches SSAO cleanly)
    k.box((8.0, 0.08, 4.10), (0.0, -0.048, 0.0), dark, bevel=0.004, name="MortarBed")

    # Dressed bevelled basalt flagstones arranged in staggered courses with crisp mortar seams
    rows = [(-1.42, 0.92), (-0.48, 0.90), (0.48, 0.90), (1.42, 0.92)]
    for r_i, (rz, rd) in enumerate(rows):
        n_cols = 5 if r_i % 2 == 0 else 6
        cw = 8.0 / n_cols
        for c_i in range(n_cols):
            cx = -4.0 + (c_i + 0.5) * cw
            gap_x = 0.055
            gap_z = 0.050
            # Tiny deterministic height/tilt variation outside the central lane for tactile stone relief
            lift = rng.uniform(-0.004, 0.006) if abs(rz) < 0.8 else rng.uniform(-0.008, 0.016)
            tilt_x = rng.uniform(-0.8, 0.8) if abs(rz) < 0.8 else rng.uniform(-2.2, 2.2)
            tilt_z = rng.uniform(-0.6, 0.6) if abs(rz) < 0.8 else rng.uniform(-1.8, 1.8)
            mat_use = basalt if (r_i + c_i) % 3 != 0 else dark
            k.box((cw - gap_x, 0.064, rd - gap_z), (cx, -0.018 + lift, rz), mat_use, bevel=0.014, segs=1, rot=(tilt_x, 0.0, tilt_z), name=f"Paver_{r_i}_{c_i}")

    # Broken five-sided curb rubble along the far rear edge (z = -1.92)
    for idx, rx in enumerate((-3.0, -0.8, 1.6, 3.3)):
        stone(k, (rx, 0.045, -1.92), (0.52, 0.16, 0.36), basalt, rng, tilt=8.0, name=f"CurbStone_{idx}")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 7. Sculpted Foreground Cover Plinth (replaces plain BoxMesh in DepthCoverProps)
# ---------------------------------------------------------------------------
def build_fg_cover_basalt(out_path):
    k = Kit()
    basalt = KM("Basalt")
    dark = KM("BasaltDark")
    snow = KM("SnowCap")
    rng = random.Random(131)

    # Stepped, weathered cyclopean cover plinth (~1.32 wide x 0.90 tall x 0.46 deep, base at y=0)
    k.box((1.34, 0.16, 0.48), (0.0, 0.08, 0.0), dark, bevel=0.018, name="CoverPlinthBase")
    k.box((1.18, 0.56, 0.40), (0.0, 0.44, 0.0), basalt, bevel=0.022, name="CoverPlinthBody")
    # Broken stepped crown slabs + angled companion boulder for an organic Mignola silhouette
    k.box((0.76, 0.18, 0.44), (-0.22, 0.80, 0.0), basalt, bevel=0.024, rot=(0.0, 0.0, 2.5), name="CoverCapLeft")
    k.box((0.46, 0.12, 0.40), (0.36, 0.74, 0.0), dark, bevel=0.020, rot=(0.0, 0.0, -5.0), name="CoverCapRight")
    stone(k, (-0.54, 0.24, 0.10), (0.42, 0.48, 0.34), dark, rng, tilt=11.0, name="CoverShoulderL")
    stone(k, (0.56, 0.20, -0.06), (0.38, 0.40, 0.32), basalt, rng, tilt=14.0, name="CoverShoulderR")
    # Subtle frost dusting on the top shoulder
    patch(k, (-0.22, 0.88, 0.02), 0.26, snow, squash=0.14, seed=133, scale_x=1.5, scale_z=0.75, name="CoverFrost")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 8. Sculpted Overhead Foreground Framing Silhouette (replaces plain BoxMesh bar)
# ---------------------------------------------------------------------------
def build_fg_silhouette_arch(out_path):
    k = Kit()
    sil = mat("FgSilhouetteInk", (0.018, 0.022, 0.030), rough=0.98, metal=0.0)
    rng = random.Random(149)

    # Broken overhanging cyclopean rib beam with hanging jagged icicle/stone teeth
    k.box((2.75, 0.36, 0.30), (0.0, 0.08, 0.0), sil, bevel=0.028, segs=1, name="OverhangBeam")
    for i, tx in enumerate((-1.05, -0.45, 0.18, 0.78, 1.18)):
        th = 0.28 + (i % 3) * 0.14
        k.cyl(0.14, 0.02, th, (tx, -0.10 - th * 0.45, 0.0), sil, segs=5, rot=(0.0, rng.uniform(0, 45), 180.0 + (i - 2) * 3.0), name=f"SilhouetteTooth_{i}")
    stone(k, (-1.15, 0.02, 0.0), (0.55, 0.46, 0.34), sil, rng, tilt=9.0, name="SilhouetteBossL")
    stone(k, (1.12, 0.04, 0.0), (0.48, 0.42, 0.32), sil, rng, tilt=11.0, name="SilhouetteBossR")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 9. Chapter V Innsmouth Wharf Cover (Bollard Piling, Rope Coil & Crate, y=0)
# ---------------------------------------------------------------------------
def build_fg_cover_wharf(out_path):
    k = Kit()
    oak = KM("TarredOak")
    pine = KM("Pine")
    iron = KM("Iron")
    rope = KM("Rope")

    # Rain-slicked tarred wharf piling bollard on the left (y=0..1.04)
    k.cyl(0.16, 0.14, 1.02, (-0.36, 0.51, 0.04), oak, segs=8, rot=(0.0, 0.0, 2.0), name="WharfPiling")
    k.cyl(0.175, 0.165, 0.07, (-0.36, 0.96, 0.04), iron, segs=8, name="PilingIronRing")
    k.cyl(0.15, 0.12, 0.06, (-0.36, 1.03, 0.04), oak, segs=8, name="PilingCrown")

    # Coiled hemp hawser rope loops slung around the bollard neck
    for r_i, ry in enumerate((0.68, 0.74, 0.80)):
        pts = [
            (-0.36 + 0.175 * math.cos(a), ry + 0.01 * math.sin(a * 2.0), 0.04 + 0.175 * math.sin(a))
            for a in [t * math.tau / 10.0 for t in range(11)]
        ]
        sweep(k, pts, 0.024, rope, segs=6, name=f"HawserLoop_{r_i}")

    # Salt-stained banded maritime crate tucked beside the piling (x=+0.18, y=0..0.74)
    k.box((0.76, 0.68, 0.42), (0.18, 0.34, -0.02), pine, bevel=0.014, name="WharfCrateBody")
    k.box((0.80, 0.07, 0.46), (0.18, 0.70, -0.02), oak, bevel=0.010, name="WharfCrateLid")
    for sx in (-0.14, 0.50):
        k.box((0.055, 0.72, 0.45), (sx, 0.36, -0.02), iron, bevel=0.005, name="WharfStrap")
    # Heavy cast-iron mooring cleat bolted atop the crate/dock timber
    k.box((0.26, 0.05, 0.09), (0.18, 0.76, 0.06), iron, bevel=0.008, name="MooringCleat")
    k.box((0.10, 0.06, 0.07), (0.18, 0.73, 0.06), iron, bevel=0.006, name="MooringStem")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 10. Chapter VI/VIII New England Dry-Stone Field Wall Cover (base at y=0)
# ---------------------------------------------------------------------------
def build_fg_cover_fieldstone(out_path):
    k = Kit()
    granite = KM("Fieldstone")
    moss = KM("FieldstoneMoss")
    oak = KM("TarredOak")
    rng = random.Random(223)

    # Recessed dark rubble core so no daylight leaks through stone crevices
    k.box((1.42, 0.64, 0.28), (-0.04, 0.32, 0.0), moss, bevel=0.014, name="WallCore")

    # Lower course of irregular chiseled fieldstone boulders (y=0.18)
    for i, bx in enumerate((-0.62, -0.26, 0.12, 0.48)):
        mat_use = granite if i % 2 == 0 else moss
        stone(k, (bx, 0.20, 0.03 * (1 if i % 2 == 0 else -1)), (0.42, 0.36, 0.36), mat_use, rng, tilt=9.0, name=f"LowerStone_{i}")

    # Upper course & flat weathered coping slabs (y=0.52..0.78)
    for i, bx in enumerate((-0.46, -0.06, 0.34)):
        mat_use = moss if i == 1 else granite
        stone(k, (bx, 0.52, 0.02 * (-1 if i % 2 == 0 else 1)), (0.44, 0.30, 0.34), mat_use, rng, tilt=7.0, name=f"UpperStone_{i}")
    k.box((0.68, 0.11, 0.42), (-0.34, 0.74, 0.0), granite, bevel=0.022, rot=(0.0, 0.0, 2.2), name="CopingSlabL")
    k.box((0.52, 0.10, 0.40), (0.28, 0.71, 0.0), moss, bevel=0.020, rot=(0.0, 0.0, -3.4), name="CopingSlabR")

    # Weathered cedar fence post & broken rail stub leaning at the right corner
    k.box((0.12, 0.96, 0.12), (0.64, 0.48, -0.04), oak, bevel=0.012, rot=(0.0, 0.0, -5.5), name="FencePost")
    k.box((0.44, 0.07, 0.06), (0.44, 0.78, -0.08), oak, bevel=0.008, rot=(0.0, 0.0, -7.0), name="FenceRail")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 11. Chapter IV Miskatonic Walnut Archive Chest & Folios Cover (base at y=0)
# ---------------------------------------------------------------------------
def build_fg_cover_library(out_path):
    k = Kit()
    walnut = KM("Walnut")
    brass = KM("Brass")
    book = KM("LeatherBook")
    stencil = KM("Stencil")

    # Stepped carved walnut archive chest (1.26 x 0.72 x 0.42, base at y=0)
    k.box((1.30, 0.10, 0.46), (0.0, 0.05, 0.0), walnut, bevel=0.012, name="ChestPlinth")
    k.box((1.20, 0.56, 0.40), (0.0, 0.38, 0.0), walnut, bevel=0.016, name="ChestBody")
    k.box((1.28, 0.08, 0.46), (0.0, 0.70, 0.0), walnut, bevel=0.014, name="ChestCornice")

    # Recessed walnut face panels & brass corner clasps / escutcheon plate
    for px in (-0.32, 0.32):
        k.box((0.46, 0.38, 0.04), (px, 0.38, 0.195), walnut, bevel=0.010, name="ChestPanel")
    for cx in (-0.59, 0.59):
        for cy in (0.14, 0.62):
            k.box((0.06, 0.08, 0.43), (cx, cy, 0.0), brass, bevel=0.005, name="BrassClasp")
    k.box((0.12, 0.14, 0.03), (0.0, 0.52, 0.205), brass, bevel=0.006, name="LockPlate")

    # Stacked leather-bound Miskatonic folios & parchment sheaves on top (y=0.74..0.94)
    k.box((0.42, 0.085, 0.30), (-0.28, 0.785, 0.02), book, bevel=0.008, rot=(0.0, 6.0, 0.0), name="FolioBottom")
    k.box((0.36, 0.070, 0.26), (-0.24, 0.862, 0.01), stencil, bevel=0.006, rot=(0.0, -9.0, 0.0), name="FolioParchment")
    k.box((0.32, 0.065, 0.24), (-0.26, 0.928, 0.02), book, bevel=0.008, rot=(0.0, 4.0, 0.0), name="FolioTop")
    k.cyl(0.055, 0.070, 0.14, (0.34, 0.81, 0.02), brass, segs=8, name="BrassBookend")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 12. Sculpted Cyclopean Catwalk Corbel Bracket (top at y=0, height 0.92m)
# ---------------------------------------------------------------------------
def build_catwalk_corbel(out_path):
    k = Kit()
    basalt = KM("Basalt")
    dark = KM("BasaltDark")
    brass = KM("Brass")

    # Three stepped cantilevered stone consoles tapering cleanly from deck soffit down to wall
    k.box((0.44, 0.22, 0.56), (0.0, -0.11, 0.0), basalt, bevel=0.016, name="CorbelCrown")
    k.box((0.34, 0.28, 0.42), (0.0, -0.35, -0.05), dark, bevel=0.014, name="CorbelMid")
    k.box((0.24, 0.30, 0.28), (0.0, -0.63, -0.10), basalt, bevel=0.014, name="CorbelLower")
    k.cyl(0.11, 0.04, 0.18, (0.0, -0.84, -0.13), dark, segs=5, rot=(0.0, 18.0, 0.0), name="CorbelTail")

    # Carved pentagonal keystone medallion + riveted brass anchor strap
    k.cyl(0.105, 0.085, 0.06, (0.0, -0.22, 0.26), dark, segs=5, rot=(90.0, 0.0, 18.0), name="CorbelBoss")
    k.cyl(0.045, 0.036, 0.072, (0.0, -0.22, 0.27), brass, segs=5, rot=(90.0, 0.0, 54.0), name="CorbelStud")
    k.box((0.37, 0.045, 0.45), (0.0, -0.24, -0.04), brass, bevel=0.004, name="CorbelStrap")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 13. Sculpted Fluted Five-Sided Catwalk Pillar (unit height y=0.0..1.0)
# ---------------------------------------------------------------------------
def build_catwalk_pillar(out_path):
    k = Kit()
    basalt = KM("Basalt")
    dark = KM("BasaltDark")
    brass = KM("Brass")

    # Stepped pentagonal base plinth (y=0.0..0.12)
    k.cyl(0.24, 0.22, 0.07, (0.0, 0.035, 0.0), dark, segs=5, name="PillarPlinthBase")
    k.cyl(0.20, 0.18, 0.055, (0.0, 0.095, 0.0), basalt, segs=5, name="PillarPlinthStep")

    # Fluted core shaft + 5 raised stone buttress ribs (y=0.12..0.88)
    k.cyl(0.145, 0.135, 0.76, (0.0, 0.50, 0.0), dark, segs=5, name="PillarShaftCore")
    for i in range(5):
        ang = i * math.tau / 5.0
        rx = 0.135 * math.cos(ang)
        rz = 0.135 * math.sin(ang)
        k.box((0.055, 0.72, 0.055), (rx, 0.50, rz), basalt, bevel=0.008, rot=(0.0, math.degrees(-ang), 0.0), name=f"PillarRib_{i}")

    # Brass necking band & stepped beveled capital (y=0.86..1.0)
    k.cyl(0.175, 0.175, 0.035, (0.0, 0.875, 0.0), brass, segs=5, name="PillarNeckRing")
    k.cyl(0.23, 0.18, 0.11, (0.0, 0.945, 0.0), basalt, segs=5, name="PillarCapital")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 14. 1931 Cast-Iron Potbelly Antarctic Expedition Stove (base at y=0)
# ---------------------------------------------------------------------------
def build_camp_stove(out_path):
    k = Kit()
    iron = KM("Iron")
    dark = KM("BasaltDark")
    brass = KM("Brass")

    # Heavy circular hearth base plate & 4 flared cast-iron claw feet (y=0..0.14)
    k.cyl(0.42, 0.40, 0.04, (0.0, 0.02, 0.0), dark, segs=10, name="HearthPlate")
    for i in range(4):
        ang = math.radians(45.0 + i * 90.0)
        k.box((0.08, 0.13, 0.12), (0.28 * math.cos(ang), 0.09, 0.28 * math.sin(ang)), iron, bevel=0.010, rot=(0.0, -45.0 - i * 90.0, 14.0), name=f"StoveFoot_{i}")

    # Lower ash-box cylinder, bulging ribbed potbelly firebox, & flanged cooktop (y=0.14..0.84)
    k.cyl(0.32, 0.34, 0.18, (0.0, 0.23, 0.0), iron, segs=10, name="AshBase")
    k.cyl(0.36, 0.38, 0.26, (0.0, 0.44, 0.0), iron, segs=10, name="BellyLower")
    k.cyl(0.38, 0.30, 0.22, (0.0, 0.67, 0.0), iron, segs=10, name="BellyUpper")
    # Decorative cast-iron heat-radiating belly ribs
    for ry in (0.31, 0.56, 0.77):
        r_rad = 0.395 if ry == 0.56 else 0.345
        k.cyl(r_rad, r_rad, 0.032, (0.0, ry, 0.0), brass if ry == 0.56 else dark, segs=10, name="BellyRing")
    k.cyl(0.34, 0.32, 0.055, (0.0, 0.805, 0.0), iron, segs=10, name="CooktopRim")

    # Front cast-iron firebox doorframe (leaves open window around y=0.42, z=+0.34 for glowing ember core)
    k.box((0.36, 0.045, 0.07), (0.0, 0.54, 0.34), iron, bevel=0.006, name="FireboxTop")
    k.box((0.36, 0.045, 0.07), (0.0, 0.30, 0.34), iron, bevel=0.006, name="FireboxBot")
    for sx in (-0.16, 0.16):
        k.box((0.05, 0.28, 0.07), (sx, 0.42, 0.34), iron, bevel=0.006, name="FireboxJamb")
    # Vertical iron grate bars across the open firebox window + brass latch handle
    for gx in (-0.07, 0.0, 0.07):
        k.box((0.020, 0.22, 0.025), (gx, 0.42, 0.365), dark, bevel=0.003, name="FireboxGrateBar")
    k.box((0.06, 0.04, 0.05), (0.19, 0.42, 0.37), brass, bevel=0.005, name="DoorLatch")

    # Brass expedition tea kettle resting on the cooktop (+x side)
    k.cyl(0.115, 0.095, 0.13, (0.13, 0.895, 0.05), brass, segs=10, name="KettleBody")
    k.cyl(0.065, 0.055, 0.035, (0.13, 0.975, 0.05), iron, segs=8, name="KettleLid")

    # Tall riveted stovepipe flue with damper collar & chimney cap (-x rear side, y=0.80..2.18)
    k.cyl(0.105, 0.090, 0.12, (-0.09, 0.86, -0.06), iron, segs=10, name="FlueCollar")
    k.cyl(0.082, 0.076, 1.24, (-0.09, 1.50, -0.06), iron, segs=10, name="FluePipe")
    for fy in (1.15, 1.62, 2.02):
        k.cyl(0.092, 0.092, 0.035, (-0.09, fy, -0.06), brass if fy == 1.15 else dark, segs=10, name="FlueBand")
    k.cyl(0.14, 0.04, 0.09, (-0.09, 2.15, -0.06), iron, segs=8, name="FlueCap")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 15. Carved Cyclopean Mural Architrave Frame (open center at z=-1.26)
# ---------------------------------------------------------------------------
def build_mural_frame(out_path):
    k = Kit()
    basalt = KM("Basalt")
    dark = KM("BasaltDark")
    brass = KM("Brass")

    # Stepped carved altar sill at bottom (y=0.32..0.56)
    k.box((2.52, 0.22, 0.34), (0.0, 0.43, 0.0), dark, bevel=0.018, name="MuralSillBase")
    k.box((2.32, 0.10, 0.28), (0.0, 0.56, 0.02), basalt, bevel=0.014, name="MuralSillCap")

    # Flanking fluted five-sided basalt jamb piers (x=+/-1.14, y=0.56..3.12)
    for sx in (-1.14, 1.14):
        k.box((0.24, 2.58, 0.26), (sx, 1.84, 0.0), basalt, bevel=0.018, name="MuralJamb")
        k.box((0.30, 0.14, 0.32), (sx, 3.08, 0.02), dark, bevel=0.014, name="MuralJambCap")
        # Brass surveyor mounting clasps along the outer edge
        for cy in (1.15, 2.52):
            k.box((0.28, 0.08, 0.29), (sx, cy, 0.01), brass, bevel=0.006, name="MuralClasp")

    # Stepped pentagonal architrave crown lintel & central Elder keystone boss (y=3.14..3.42)
    k.box((2.56, 0.20, 0.30), (0.0, 3.20, 0.02), basalt, bevel=0.018, name="MuralLintel")
    k.box((2.70, 0.11, 0.36), (0.0, 3.35, 0.04), dark, bevel=0.016, name="MuralCornice")
    k.cyl(0.18, 0.14, 0.10, (0.0, 3.22, 0.16), dark, segs=5, rot=(90.0, 0.0, 18.0), name="MuralKeystone")
    k.cyl(0.075, 0.060, 0.12, (0.0, 3.22, 0.17), brass, segs=5, rot=(90.0, 0.0, 54.0), name="MuralKeySeal")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 16. Bulkhead Counterweight Lever Pedestal (base at y=0, LeverArm pivots y=1.08)
# ---------------------------------------------------------------------------
def build_bulkhead_lever(out_path):
    k = Kit()
    basalt = KM("Basalt")
    dark = KM("BasaltDark")
    iron = KM("Iron")
    brass = KM("Brass")

    # Stepped pentagonal stone anchor plinth (y=0..0.72)
    k.cyl(0.38, 0.34, 0.16, (0.0, 0.08, 0.0), dark, segs=5, name="LeverPlinthBase")
    k.cyl(0.30, 0.24, 0.56, (0.0, 0.44, 0.0), basalt, segs=5, name="LeverPedestal")
    k.cyl(0.28, 0.26, 0.08, (0.0, 0.74, 0.0), dark, segs=5, name="LeverCap")

    # Heavy cast-iron notched gear quadrant housing & brass bearing axle (y=0.78..1.04)
    k.box((0.46, 0.22, 0.26), (0.0, 0.88, 0.02), iron, bevel=0.014, name="GearHousing")
    for sx in (-0.22, 0.22):
        k.cyl(0.12, 0.12, 0.05, (sx, 0.94, 0.02), brass, segs=8, rot=(0.0, 0.0, 90.0), name="AxleFlange")
    # Slotted brass quadrant arch flanking the lever throw
    k.box((0.50, 0.06, 0.06), (0.0, 0.99, 0.13), brass, bevel=0.008, name="QuadrantFront")
    k.box((0.50, 0.06, 0.06), (0.0, 0.99, -0.09), brass, bevel=0.008, name="QuadrantRear")
    # Front riveted brass instruction plate
    k.box((0.22, 0.14, 0.03), (0.0, 0.52, 0.25), brass, bevel=0.005, name="LeverPlaque")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 17. Chapter II Subterranean Sea Elder Beacon Obelisk (base y=0, crystal y=3.35)
# ---------------------------------------------------------------------------
def build_sea_beacon(out_path):
    k = Kit()
    basalt = KM("Basalt")
    dark = KM("BasaltDark")
    brass = KM("Brass")
    ice = KM("GlacialIce")

    # Three-tiered cyclopean pentagonal dais (y=0..0.52)
    k.cyl(0.84, 0.76, 0.18, (0.0, 0.09, 0.0), dark, segs=5, name="BeaconDais0")
    k.cyl(0.68, 0.58, 0.20, (0.0, 0.28, 0.0), basalt, segs=5, name="BeaconDais1")
    k.cyl(0.54, 0.48, 0.16, (0.0, 0.46, 0.0), dark, segs=5, name="BeaconDais2")

    # Tapered five-sided obsidian obelisk shaft with 5 fluted corner buttresses (y=0.52..2.92)
    k.cyl(0.42, 0.21, 2.40, (0.0, 1.72, 0.0), dark, segs=5, name="BeaconShaft")
    for i in range(5):
        ang = i * math.tau / 5.0
        bx = 0.30 * math.cos(ang)
        bz = 0.30 * math.sin(ang)
        k.box((0.085, 2.24, 0.085), (bx, 1.66, bz), basalt, bevel=0.010, rot=(0.0, math.degrees(-ang), 0.0), name=f"BeaconButtress_{i}")

    # Twin recessed brass & glacial-cyan containment rings around the obelisk waist
    for ry, rad in ((1.22, 0.38), (2.18, 0.30), (2.86, 0.26)):
        k.cyl(rad, rad, 0.055, (0.0, ry, 0.0), brass if ry != 2.18 else ice, segs=5, name="BeaconRing")

    # Five angled obsidian & brass cradle prongs embracing the floating beacon crystal (y=2.90..3.42)
    for i in range(5):
        ang = i * math.tau / 5.0 + math.radians(36.0)
        px = 0.32 * math.cos(ang)
        pz = 0.32 * math.sin(ang)
        k.box((0.075, 0.58, 0.075), (px, 3.16, pz), basalt, bevel=0.010, rot=(math.degrees(0.28 * math.sin(ang)), math.degrees(-ang), math.degrees(-0.28 * math.cos(ang))), name=f"BeaconProng_{i}")

    return k.finish(out_path)


# ---------------------------------------------------------------------------
# 18. Crumbling Five-Sided Basalt Masonry Stair Steps (unit 1.0 x 1.0 x 0.84, y=0..1)
# ---------------------------------------------------------------------------
def build_stair_steps(out_path):
    k = Kit()
    basalt = KM("Basalt")
    dark = KM("BasaltDark")
    rng = random.Random(257)

    # Three stepped overlapping dressed basalt treads (unit span x=-0.5..+0.5, y=0..1.0)
    treads = 3
    for i in range(treads):
        frac = (i + 1) / float(treads)
        sx = -0.5 + (i + 0.5) / float(treads)
        tw = 1.0 / float(treads) + 0.04
        # Recessed dark mortar riser body
        k.box((tw - 0.02, frac - 0.06, 0.74), (sx, (frac - 0.06) * 0.5, 0.0), dark, bevel=0.008, name=f"StairRiser_{i}")
        # Overhanging beveled flagstone tread nosing
        k.box((tw + 0.02, 0.075, 0.84), (sx, frac - 0.038, 0.02), basalt, bevel=0.014, rot=(0.0, 0.0, rng.uniform(-1.0, 1.0)), name=f"StairTread_{i}")
        # Corner rubble detail along the lower rear cheek
        if i < 2:
            stone(k, (sx - 0.08, frac * 0.35, 0.36), (0.14, 0.14, 0.14), dark, rng, tilt=10.0, name=f"StairRubble_{i}")

    return k.finish(out_path)





# ---------------------------------------------------------------------------
# v5.8 - the six apparatus kits (each one merged node, base on y = 0, front toward +z)
# ---------------------------------------------------------------------------
def _penta_tier(k, r_bot, r_top, h, y, material, name, turn=18.0):
    """One five-sided tier standing with a flat face toward the camera."""
    return k.cyl(r_bot, r_top, h, (0.0, y + h * 0.5, 0.0), material, segs=5, rot=(0.0, turn, 0.0), name=name, smooth=20.0)


def build_apparatus_zann_pipe(out_path):
    """Erich Zann's acoustic reed apparatus: stepped five-sided basalt plinth, walnut soundboard,
    five graduated brass reed pipes with flared bells and cyan harmonic collars. 0.74 wide, 1.72 tall."""
    k = Kit()
    dark, basalt, walnut, brass, glow, iron = KM("BasaltDark"), KM("Basalt"), KM("Walnut"), KM("Brass"), KM("CyanGlow"), KM("Iron")
    _penta_tier(k, 0.37, 0.35, 0.10, 0.00, dark, "PlinthFoot")
    _penta_tier(k, 0.31, 0.27, 0.50, 0.10, basalt, "PlinthShaft")
    _penta_tier(k, 0.33, 0.31, 0.07, 0.60, dark, "PlinthCap")
    k.cyl(0.275, 0.275, 0.02, (0.0, 0.36, 0.0), brass, segs=5, rot=(0.0, 18.0, 0.0), name="PlinthBand", smooth=20.0)
    # walnut soundboard wedge, raked back like a lectern, with a brass wind-chest rail
    k.box((0.56, 0.06, 0.34), (0.0, 0.72, 0.01), walnut, bevel=0.012, segs=1, rot=(-10.0, 0.0, 0.0), name="Soundboard")
    k.box((0.50, 0.07, 0.10), (0.0, 0.79, -0.02), brass, bevel=0.010, segs=1, name="WindChest")
    k.box((0.07, 0.05, 0.05), (0.31, 0.78, -0.02), iron, bevel=0.006, segs=1, name="BellowsNipple")
    # five graduated reed pipes: foot, body, cyan collar, flared bell
    for i in range(5):
        x = -0.20 + 0.10 * i
        ln = 0.36 + 0.105 * i
        k.cyl(0.020, 0.026, 0.05, (x, 0.845, -0.02), brass, segs=8, name="ReedFoot")
        k.cyl(0.026, 0.024, ln, (x, 0.87 + ln * 0.5, -0.02), brass, segs=8, name="ReedPipe")
        k.cyl(0.031, 0.031, 0.022, (x, 0.87 + ln * 0.62, -0.02), glow, segs=8, name="HarmonicCollar")
        k.cyl(0.024, 0.046, 0.06, (x, 0.87 + ln + 0.03, -0.02), brass, segs=8, name="ReedBell")
    # tuning slide bar tying the pipes, and two stop-knobs on the board
    k.box((0.48, 0.018, 0.018), (0.0, 1.07, 0.012), iron, bevel=0.0, segs=1, rot=(0.0, 0.0, 12.0), name="TuningBar")
    for sx in (-0.16, 0.16):
        k.cyl(0.022, 0.016, 0.05, (sx, 0.765, 0.13), brass, segs=6, rot=(80.0, 0.0, 0.0), name="StopKnob")
    return k.finish(out_path)


def build_apparatus_gilman_sextant(out_path):
    """Walter Gilman's sextant: brass-shod mahogany surveyor's tripod, geared vernier hub, a
    five-sided brass arc and sighting tube. Feet 0.62 across, 1.36 tall."""
    k = Kit()
    wood, brass, iron, ivory, glow = KM("Mahogany"), KM("Brass"), KM("Iron"), KM("Ivory"), KM("VioletGlow")
    head = (0.0, 0.86, 0.0)
    for i in range(3):
        a = math.radians(90.0 + 120.0 * i)
        fx, fz = 0.31 * math.cos(a), 0.27 * math.sin(a)
        sweep(k, [(fx, 0.05, fz), (fx * 0.55, 0.45, fz * 0.55), (fx * 0.12, 0.84, fz * 0.12)], 0.022, wood, segs=5, radii=[0.020, 0.024, 0.018], name="TripodLeg")
        k.cyl(0.006, 0.024, 0.07, (fx * 1.03, 0.035, fz * 1.03), brass, segs=5, name="LegShoe")
        k.cyl(0.027, 0.027, 0.03, (fx * 0.55, 0.45, fz * 0.55), brass, segs=6, name="LegClamp")
    k.cyl(0.075, 0.060, 0.07, head, brass, segs=8, name="TripodHead")
    k.cyl(0.030, 0.030, 0.14, (0.0, 0.96, 0.0), iron, segs=6, name="Pillar")
    # geared vernier hub facing the camera, with an ivory dial
    hub = (0.0, 1.05, 0.03)
    k.cyl(0.085, 0.085, 0.035, hub, brass, segs=12, rot=(90.0, 0.0, 0.0), name="VernierHub")
    for i in range(10):
        a = math.tau * i / 10
        k.box((0.022, 0.022, 0.03), (hub[0] + 0.092 * math.cos(a), hub[1] + 0.092 * math.sin(a), hub[2]), iron, bevel=0.0, segs=1, rot=(0.0, 0.0, math.degrees(a)), name="GearTooth")
    k.cyl(0.055, 0.055, 0.012, (hub[0], hub[1], hub[2] + 0.022), glow, segs=10, rot=(90.0, 0.0, 0.0), name="VernierDial")
    # the five-sided arc: an open brass pentagon frame, each limb a flat bar, corners pinned
    R = 0.25
    cx, cy, cz = 0.0, 1.07, 0.06
    pts = [(cx + R * math.cos(math.radians(90 + 72 * i)), cy + R * math.sin(math.radians(90 + 72 * i))) for i in range(5)]
    for i in range(5):
        (xa, ya), (xb, yb) = pts[i], pts[(i + 1) % 5]
        ln = math.hypot(xb - xa, yb - ya)
        k.box((ln + 0.02, 0.030, 0.014), ((xa + xb) * 0.5, (ya + yb) * 0.5, cz), brass, bevel=0.0, segs=1, rot=(0.0, 0.0, math.degrees(math.atan2(yb - ya, xb - xa))), name="ArcLimb")
        k.cyl(0.020, 0.020, 0.022, (xa, ya, cz), glow, segs=6, rot=(90.0, 0.0, 0.0), name="ArcPin")
    # index arm from the hub to the lower limb, and the sighting tube across the top
    k.box((0.016, 0.27, 0.010), (0.05, 0.95, cz + 0.012), iron, bevel=0.0, segs=1, rot=(0.0, 0.0, -11.0), name="IndexArm")
    k.cyl(0.020, 0.024, 0.30, (-0.03, 1.19, cz + 0.03), brass, segs=8, rot=(0.0, 0.0, 78.0), name="SightingTube")
    k.cyl(0.030, 0.030, 0.03, (0.115, 1.22, cz + 0.03), iron, segs=8, rot=(0.0, 0.0, 78.0), name="Eyepiece")
    k.box((0.05, 0.06, 0.012), (-0.16, 1.14, cz + 0.03), glow, bevel=0.0, segs=1, rot=(0.0, 0.0, 12.0), name="HorizonGlass")
    return k.finish(out_path)


def build_apparatus_yith_scroll(out_path):
    """Peaslee's Yithian scroll-case: a carved dark basalt cradle with riveted bronze straps holding
    a seven-sided brushed-alloy cylinder with glowing cyan glyph bands. 0.66 wide, 0.62 tall."""
    k = Kit()
    dark, basalt, bronze, alloy, glow = KM("BasaltDark"), KM("Basalt"), KM("Bronze"), KM("Titanium"), KM("CyanGlow")
    k.box((0.64, 0.10, 0.42), (0.0, 0.05, 0.04), dark, bevel=0.016, segs=1, name="CradleFoot")
    k.box((0.52, 0.12, 0.34), (0.0, 0.16, 0.04), basalt, bevel=0.014, segs=1, name="CradleBody")
    # two saddle cheeks with a V cut for the cylinder to lie in
    for sx in (-0.21, 0.21):
        k.extrude([(-0.17, 0.0), (0.17, 0.0), (0.19, 0.20), (0.10, 0.20), (0.0, 0.07), (-0.10, 0.20), (-0.19, 0.20)], 0.07, (sx, 0.22, 0.06), dark,
                  bevel=0.006, rot=(0.0, 90.0, 0.0), name="SaddleCheek")
    # the seven-sided cylinder lying along x
    cyl_c = (0.0, 0.43, 0.06)
    k.cyl(0.135, 0.135, 0.56, cyl_c, alloy, segs=7, rot=(0.0, 0.0, 90.0), name="ScrollCylinder", smooth=20.0)
    for ex in (-0.29, 0.29):
        k.cyl(0.150, 0.150, 0.035, (ex, cyl_c[1], cyl_c[2]), alloy, segs=7, rot=(0.0, 0.0, 90.0), name="EndCap", smooth=20.0)
        k.cyl(0.050, 0.030, 0.03, (ex * 1.08, cyl_c[1], cyl_c[2]), glow, segs=7, rot=(0.0, 0.0, 90.0), name="EndSeal", smooth=20.0)
    for gx in (-0.15, 0.0, 0.15):
        k.cyl(0.141, 0.141, 0.030, (gx, cyl_c[1], cyl_c[2]), glow, segs=7, rot=(0.0, 0.0, 90.0), name="GlyphBand", smooth=20.0)
    # riveted bronze straps over the cylinder, bolted down to the cheeks
    for sx in (-0.075, 0.075):
        k.torus(0.150, 0.014, (sx, cyl_c[1], cyl_c[2]), bronze, rot=(0.0, 0.0, 90.0), segs=10, tube=4, arc=200.0, name="Strap")
        for sz in (-0.10, 0.22):
            k.cyl(0.016, 0.012, 0.02, (sx, 0.385, sz), bronze, segs=5, name="StrapRivet")
    k.box((0.20, 0.07, 0.014), (0.0, 0.15, 0.215), bronze, bevel=0.004, segs=1, name="CataloguePlate")
    return k.finish(out_path)


def build_apparatus_u29_hydrophone(out_path):
    """U-29 hydrophone station: bolted naval cast-iron stanchion, riveted brass depth gauge, a flared
    listening horn and a spoked brass azimuth handwheel. 0.72 wide, 1.42 tall."""
    k = Kit()
    cast, brass, iron, ivory, glow, dial = KM("CastIron"), KM("Brass"), KM("Iron"), KM("Ivory"), KM("CyanGlow"), KM("RadiumDial")
    k.cyl(0.26, 0.24, 0.06, (0.0, 0.03, 0.0), cast, segs=8, name="DeckFlange")
    for i in range(6):
        a = math.tau * i / 6 + 0.3
        k.cyl(0.026, 0.022, 0.035, (0.20 * math.cos(a), 0.075, 0.20 * math.sin(a)), iron, segs=6, name="FlangeBolt")
    k.cyl(0.15, 0.11, 0.66, (0.0, 0.39, 0.0), cast, segs=8, name="Stanchion")
    k.cyl(0.125, 0.125, 0.035, (0.0, 0.42, 0.0), brass, segs=8, name="StanchionBand")
    k.box((0.30, 0.24, 0.24), (0.0, 0.84, 0.0), cast, bevel=0.016, segs=1, name="GearBox")
    # riveted brass depth gauge on the gear box face
    k.cyl(0.105, 0.105, 0.04, (-0.02, 0.86, 0.13), brass, segs=12, rot=(90.0, 0.0, 0.0), name="GaugeBezel")
    k.cyl(0.085, 0.085, 0.012, (-0.02, 0.86, 0.153), dial, segs=12, rot=(90.0, 0.0, 0.0), name="GaugeFace")
    k.box((0.010, 0.075, 0.006), (-0.005, 0.885, 0.162), iron, bevel=0.0, segs=1, rot=(0.0, 0.0, -28.0), name="GaugeNeedle")
    for i in range(4):
        a = math.tau * i / 4 + 0.78
        k.cyl(0.010, 0.008, 0.012, (-0.02 + 0.096 * math.cos(a), 0.86 + 0.096 * math.sin(a), 0.152), iron, segs=5, rot=(90.0, 0.0, 0.0), name="GaugeRivet")
    # the listening horn: a throat rising from the box and flaring toward the sea (frame left)
    k.lathe([(0.0, 0.0), (0.030, 0.0), (0.034, 0.16), (0.060, 0.28), (0.130, 0.38), (0.150, 0.40), (0.0, 0.34)], (-0.10, 1.00, -0.02), brass, segs=10,
            rot=(0.0, 0.0, 52.0), name="ListeningHorn")
    k.cyl(0.042, 0.042, 0.03, (-0.10, 1.00, -0.02), iron, segs=8, rot=(0.0, 0.0, 52.0), name="HornCollar")
    # spoked azimuth handwheel on the right-hand shaft
    wc = (0.24, 0.88, 0.02)
    k.cyl(0.028, 0.028, 0.14, (0.19, wc[1], wc[2]), iron, segs=6, rot=(0.0, 0.0, 90.0), name="WheelShaft")
    k.torus(0.155, 0.016, wc, brass, rot=(0.0, 0.0, 90.0), segs=14, tube=5, name="WheelRim")
    for i in range(5):
        a = math.tau * i / 5
        k.box((0.012, 0.15, 0.012), (wc[0], wc[1] + 0.075 * math.sin(a), wc[2] + 0.075 * math.cos(a)), brass, bevel=0.0, segs=1, rot=(-math.degrees(a) + 90.0, 0.0, 0.0), name="WheelSpoke")
    k.cyl(0.036, 0.030, 0.04, (wc[0] + 0.01, wc[1], wc[2]), brass, segs=8, rot=(0.0, 0.0, 90.0), name="WheelBoss")
    k.cyl(0.016, 0.016, 0.07, (wc[0] + 0.035, wc[1] + 0.155, wc[2]), ivory, segs=6, rot=(0.0, 0.0, 90.0), name="WheelGrip")
    return k.finish(out_path)


def build_apparatus_geology_assay(out_path):
    """Miskatonic field assay table, 1931: mahogany table, brass analytical balance with hung pans,
    specimen vials and a faceted ore sample. 0.84 wide, 1.12 tall."""
    k = Kit()
    wood, brass, iron, glass, ore, ivory = KM("Mahogany"), KM("Brass"), KM("Iron"), KM("Glass"), KM("Ore"), KM("Ivory")
    top_y = 0.56
    k.box((0.84, 0.045, 0.48), (0.0, top_y - 0.022, 0.02), wood, bevel=0.010, segs=1, name="TableTop")
    k.box((0.76, 0.09, 0.40), (0.0, top_y - 0.09, 0.02), wood, bevel=0.006, segs=1, name="Apron")
    for sx in (-0.35, 0.35):
        for sz in (-0.15, 0.19):
            k.cyl(0.020, 0.030, top_y - 0.13, (sx, (top_y - 0.13) * 0.5, sz), wood, segs=5, name="TableLeg")
            k.cyl(0.024, 0.018, 0.035, (sx, 0.018, sz), brass, segs=5, name="LegFerrule")
    k.box((0.70, 0.022, 0.022), (0.0, 0.16, 0.19), wood, bevel=0.0, segs=1, name="Stretcher")
    k.box((0.16, 0.05, 0.012), (0.0, top_y - 0.09, 0.225), brass, bevel=0.003, segs=1, name="DrawerPull")
    # balance: turned column, knife-edge beam, two hung pans, a pointer and ivory scale
    k.cyl(0.075, 0.060, 0.03, (0.0, top_y + 0.015, 0.02), brass, segs=8, name="BalanceBase")
    k.cyl(0.014, 0.012, 0.38, (0.0, top_y + 0.22, 0.02), brass, segs=6, name="BalanceColumn")
    beam_y = top_y + 0.41
    k.box((0.52, 0.020, 0.018), (0.0, beam_y, 0.02), brass, bevel=0.0, segs=1, rot=(0.0, 0.0, -5.0), name="BalanceBeam")
    k.cyl(0.022, 0.006, 0.05, (0.0, beam_y + 0.02, 0.02), iron, segs=5, name="KnifeEdge")
    k.box((0.008, 0.20, 0.006), (0.0, beam_y - 0.11, 0.034), iron, bevel=0.0, segs=1, name="Pointer")
    k.box((0.09, 0.022, 0.006), (0.0, top_y + 0.20, 0.036), ivory, bevel=0.0, segs=1, name="PointerScale")
    for sgn in (-1.0, 1.0):
        ex = sgn * 0.25
        ey = beam_y - sgn * 0.022
        pan_y = ey - 0.20
        for (dx, dz) in ((-0.045, 0.0), (0.045, 0.0), (0.0, 0.05)):
            sweep(k, [(ex, ey, 0.02), (ex + dx, pan_y, 0.02 + dz)], 0.003, iron, segs=3, name="PanChain")
        k.lathe([(0.0, 0.0), (0.060, 0.0), (0.072, 0.022), (0.066, 0.022), (0.0, 0.008)], (ex, pan_y - 0.012, 0.02), brass, segs=8, name="Pan")
    # the faceted ore sample in the low pan, weights in the other, vials racked at the back
    k.cyl(0.050, 0.012, 0.085, (0.25, beam_y - 0.022 - 0.17, 0.02), ore, segs=5, rot=(8.0, 20.0, -6.0), name="OreSample", smooth=10.0)
    for i, r in enumerate((0.020, 0.015)):
        k.cyl(r, r * 0.9, r * 1.6, (-0.265 + i * 0.035, beam_y + 0.022 - 0.20 + r * 0.8, 0.02), iron, segs=6, name="Weight")
    k.box((0.26, 0.03, 0.06), (-0.24, top_y + 0.06, -0.14), wood, bevel=0.0, segs=1, name="VialRack")
    for i in range(4):
        vx = -0.33 + 0.06 * i
        k.cyl(0.016, 0.016, 0.12, (vx, top_y + 0.07, -0.14), glass, segs=6, name="Vial")
        k.cyl(0.012, 0.014, 0.02, (vx, top_y + 0.14, -0.14), iron, segs=5, name="VialCork")
    k.box((0.13, 0.10, 0.012), (0.27, top_y + 0.006, 0.14), ivory, bevel=0.0, segs=1, rot=(0.0, 16.0, 0.0), name="AssayLedger")
    return k.finish(out_path)


def build_astral_pylon(out_path):
    """Chapter III astral survey pylon: three-tier obsidian pentagonal dais, fluted obelisk with brass
    and violet resonance rings, and twin curved obsidian tuning-fork horns that cradle the crystal
    (the crystal itself stays in Godot at y = 2.48 so it can turn). Dais 1.5 across, horns to 3.0."""
    k = Kit()
    obs, dark, brass, glow = KM("Obsidian"), KM("BasaltDark"), KM("Brass"), KM("VioletGlow")
    _penta_tier(k, 0.76, 0.72, 0.14, 0.00, dark, "DaisLow")
    _penta_tier(k, 0.62, 0.58, 0.13, 0.14, obs, "DaisMid")
    _penta_tier(k, 0.48, 0.44, 0.12, 0.27, dark, "DaisHigh")
    k.cyl(0.455, 0.455, 0.022, (0.0, 0.40, 0.0), brass, segs=5, rot=(0.0, 18.0, 0.0), name="DaisInlay", smooth=20.0)
    # fluted five-sided obelisk: a tapering core with a raised rib on each face
    _penta_tier(k, 0.34, 0.19, 1.62, 0.39, obs, "ObeliskCore")
    for i in range(5):
        a = math.radians(90.0 + 72.0 * i + 18.0 - 90.0)
        rb, rt = 0.300, 0.172
        sweep(k, [(rb * math.cos(a), 0.44, rb * math.sin(a)), (rt * math.cos(a), 1.96, rt * math.sin(a))], 0.03, dark, segs=4, radii=[0.034, 0.020], name="Flute")
    for (ry, rr, m) in ((0.78, 0.315, brass), (1.20, 0.262, glow), (1.62, 0.212, brass), (1.98, 0.196, glow)):
        k.torus(rr, 0.022, (0.0, ry, 0.0), m, segs=10, tube=4, name="ResonanceRing")
    _penta_tier(k, 0.24, 0.21, 0.07, 2.01, dark, "ObeliskCap")
    # twin horns: each sweeps out, up and back in, like the tines of a tuning fork round the crystal
    for sgn in (-1.0, 1.0):
        pts = [(sgn * 0.10, 2.06, 0.0), (sgn * 0.30, 2.16, 0.0), (sgn * 0.42, 2.42, 0.0), (sgn * 0.40, 2.70, 0.0), (sgn * 0.27, 2.90, 0.0), (sgn * 0.15, 3.00, 0.0)]
        sweep(k, pts, 0.05, obs, segs=5, radii=[0.075, 0.070, 0.060, 0.048, 0.034, 0.012], name="ForkHorn")
        k.torus(0.070, 0.014, (sgn * 0.42, 2.42, 0.0), brass, rot=(0.0, 0.0, 0.0), segs=8, tube=4, name="HornBand")
        k.cyl(0.020, 0.008, 0.07, (sgn * 0.345, 2.48, 0.0), glow, segs=5, rot=(0.0, 0.0, sgn * 90.0), name="CrystalPin")
    return k.finish(out_path)
