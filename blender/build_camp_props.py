"""
Lake's Camp hero props for Chapter I (prop_camp_*.glb): the Wrecked Sled, the Specimen Tarp
(the lashed Elder Thing bundle), the Salvaged Field Workbench and the surveyors' Cairn marker.

They replace plain boxes that world_builder.gd used to assemble in code. Each prop faces +z
(the camera), stands on y = 0 and is centred on x = 0, and each keeps inside the footprint of
the boxes it replaces (given on every builder) so lane clearances do not change.

    blender -b --python blender/build_generated.py -- prop_camp
"""

import math
import random

import numpy as np

from northwing_kit import Kit, _fbm, _normal_from_height, _save_image, _tile_noise, _tint, mat, tex_leather, tex_stone, tex_wood
from town_kit_shared import patch, stone, sweep

HERO = 512   # albedo / normal size for the surfaces seen closest (canvas, sled timber)
PROP = 256


# ---------------------------------------------------------------------------
# Textures
# ---------------------------------------------------------------------------
def tex_canvas(name, dark, light, stain, size=HERO, seed=5):
    """Weathered expedition canvas: a tight plain weave, broad sun-fade, damp stains and frost bloom."""
    yy, xx = np.mgrid[0:size, 0:size]
    threads = size // 4
    weave = (np.sin(xx * math.tau * threads / size) * 0.5 + 0.5) * 0.5 + (np.sin(yy * math.tau * threads / size) * 0.5 + 0.5) * 0.5
    slub = np.tile(_tile_noise(size, 64, seed + 3)[:, :1], (1, size)) * 0.5 + np.tile(_tile_noise(size, 64, seed + 4)[:1, :], (size, 1)) * 0.5
    fade = _fbm(size, seed, 4, 3)
    # v5.4 second pass: the weave is now a whisper in the colour (it was strong enough for the game's
    # ink pass to stipple) and the tone is carried by broad baked folds: long creases running on
    # the bias, each with a lit shoulder and a shadowed valley.
    u = xx / size
    v = yy / size
    bend = _fbm(size, seed + 41, 2, 2)
    crease = np.sin((u * 3.0 + v * 2.0 + bend * 0.9) * math.tau) * 0.5 + 0.5
    crease2 = np.sin((u * 1.0 - v * 4.0 + bend * 0.6) * math.tau) * 0.5 + 0.5
    folds = np.clip(crease ** 1.6 * 0.65 + crease2 ** 2.0 * 0.35, 0, 1)
    h = np.clip(weave * 0.05 + slub * 0.10 + fade * 0.37 + folds * 0.48, 0, 1)
    rgb = _tint(h, dark, light)
    damp = np.clip((_fbm(size, seed + 13, 4, 2) - 0.54) * 4.5, 0, 1)[..., None]
    rgb = rgb * (1 - damp * 0.60) + np.array(stain)[None, None, :] * damp * 0.60
    frost = np.clip((_fbm(size, seed + 29, 5, 6) - 0.60) * 5.0, 0, 1)[..., None]
    rgb = rgb * (1 - frost * 0.55) + np.array((0.80, 0.86, 0.90))[None, None, :] * frost * 0.55
    relief = weave * 0.10 + slub * 0.14 + folds * 0.76
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(relief, 5.0), True)


def tex_sled_ash(name, size=HERO, seed=7):
    """Bleached ash sled timber: long open grain, dark checks, and hoar frost caught in the grain."""
    v = np.linspace(0, 1, size, endpoint=False)[None, :]
    warp = _fbm(size, seed, 3, 2)
    grain = np.sin((v * 72.0 + warp * 5.0) * math.pi) * 0.5 + 0.5      # a little broader than before (was 90) and more wandering
    fine = np.tile(np.random.default_rng(seed).random((1, size)), (size, 1))
    checks = np.clip((np.tile(_tile_noise(size, 96, seed + 5)[:1, :], (size, 1)) - 0.80) * 6.0, 0, 1) * np.clip((_fbm(size, seed + 9, 3, 3) - 0.35) * 3.0, 0, 1)
    h = np.clip(grain * 0.20 + fine * 0.14 + _fbm(size, seed + 2, 3, 4) * 0.66 - checks * 0.60, 0, 1)
    rgb = _tint(h, (0.15, 0.105, 0.065), (0.58, 0.47, 0.33))
    frost = np.clip((_fbm(size, seed + 31, 3, 4) - 0.54) * 5.0, 0, 1) * np.clip(h * 1.4, 0, 1)
    rgb = rgb * (1 - frost[..., None] * 0.72) + np.array((0.82, 0.88, 0.92))[None, None, :] * frost[..., None] * 0.62
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(h, 2.2), True)


def tex_chest_oak(name, size=PROP, seed=19):
    """Tarred oak chest planks: tight straight grain, plank-to-plank tone shifts, worn pale edges of tar."""
    v = np.linspace(0, 1, size, endpoint=False)[None, :]
    warp = _fbm(size, seed, 3, 2)
    grain = np.sin((v * 70.0 + warp * 2.5) * math.pi) * 0.5 + 0.5
    fine = np.tile(np.random.default_rng(seed).random((1, size)), (size, 1))
    plank = np.tile(np.repeat(np.random.default_rng(seed + 1).random(8), size // 8)[None, :], (size, 1))
    wear = np.clip((_fbm(size, seed + 6, 4, 5) - 0.55) * 4.0, 0, 1)
    h = np.clip(grain * 0.22 + fine * 0.08 + plank * 0.38 + _fbm(size, seed + 3, 3, 4) * 0.32, 0, 1)
    rgb = _tint(h, (0.09, 0.06, 0.04), (0.25, 0.165, 0.10))
    rgb = rgb * (1 - wear[..., None] * 0.35) + np.array((0.36, 0.27, 0.18))[None, None, :] * wear[..., None] * 0.35
    seam = (np.arange(size) % (size // 8) < 2)[None, :].repeat(size, axis=0)
    rgb[seam] *= 0.45
    relief = np.where(seam, 0.0, 0.6 + grain * 0.2 + fine * 0.2)
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(relief, 2.0), True)


def tex_basalt(name, size=PROP, seed=41):
    """Cairn basalt: broad dark bedding bands, pale weathered arrises and hoar frost in the hollows.
    No pits or pixel grain: this stone stands a few metres from the lens under an ink outline pass."""
    v = np.linspace(0, 1, size, endpoint=False)[:, None]
    warp = _fbm(size, seed, 2, 2)
    beds = np.sin((v * 3.0 + warp * 2.6) * math.tau) * 0.5 + 0.5
    mott = _fbm(size, seed + 3, 3, 3)
    h = np.clip(beds * 0.16 + mott * 0.84, 0, 1)
    rgb = _tint(h, (0.04, 0.05, 0.065), (0.24, 0.28, 0.33))
    frost = np.clip((_fbm(size, seed + 9, 3, 3) - 0.60) * 5.0, 0, 1)[..., None]
    rgb = rgb * (1 - frost * 0.55) + np.array((0.80, 0.88, 0.93))[None, None, :] * frost * 0.70
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(h, 1.8), True)


def tex_brushed(name, dark, light, size=PROP, seed=3):
    """Hand-worked metal: long file strokes with a few bright nicks."""
    strokes = np.tile(_fbm(size, seed, 4, 48)[:1, :], (size, 1)) * 0.6 + _fbm(size, seed + 4, 3, 6) * 0.4
    nicks = (_tile_noise(size, 80, seed + 8) > 0.90).astype(float)
    h = np.clip(strokes * 0.85 + nicks * 0.35, 0, 1)
    return _save_image(name, _tint(h, dark, light)), _save_image(name + "_n", _normal_from_height(strokes, 1.4), True)


def CM(name):
    """Camp-kit material (made on first use, after Kit() has cleared the scene)."""
    if name == "SledAsh":
        return mat(name, rough=0.82, tex=tex_sled_ash("camp_sled_ash"), normal_strength=1.1)
    if name == "Canvas":         # olive-drab expedition canvas
        return mat(name, rough=0.94, tex=tex_canvas("camp_canvas", (0.13, 0.15, 0.115), (0.42, 0.43, 0.33), (0.06, 0.075, 0.07)), normal_strength=1.2)
    if name == "CanvasPale":     # sun-bleached sailcloth for the cairn pennant bindings and bench apron
        return mat(name, rough=0.94, tex=tex_canvas("camp_canvas_pale", (0.34, 0.33, 0.27), (0.70, 0.68, 0.58), (0.20, 0.19, 0.16), size=PROP, seed=17), normal_strength=1.0)
    if name == "ChestOak":       # tarred field-chest planks
        return mat(name, rough=0.80, tex=tex_chest_oak("camp_chest_oak"), normal_strength=1.0)
    if name == "Hide":           # rawhide lashings and straps
        return mat(name, rough=0.70, tex=tex_leather("camp_hide", (0.13, 0.085, 0.05), (0.36, 0.25, 0.15), size=PROP, seed=23), normal_strength=1.0)
    if name == "Basalt":         # dark cairn slabs
        return mat(name, rough=0.90, tex=tex_basalt("camp_basalt"), normal_strength=1.1)
    if name == "Iron":
        return mat(name, rough=0.48, metal=0.85, tex=tex_brushed("camp_iron", (0.05, 0.055, 0.065), (0.26, 0.28, 0.31), seed=3), normal_strength=0.8)
    if name == "Steel":          # bright worn steel: runner shoes, vice jaws
        return mat(name, rough=0.26, metal=0.95, tex=tex_brushed("camp_steel", (0.34, 0.38, 0.42), (0.84, 0.88, 0.92), seed=11), normal_strength=0.6)
    if name == "Brass":
        return mat(name, rough=0.30, metal=0.92, tex=tex_brushed("camp_brass", (0.36, 0.25, 0.09), (0.90, 0.70, 0.30), seed=13), normal_strength=0.6)
    plain = {
        "Rope": ((0.50, 0.44, 0.31), 0.95, 0.0),
        "Frost": ((0.86, 0.92, 0.96), 0.78, 0.0),
        "Tar": ((0.035, 0.035, 0.04), 0.60, 0.0),
        "ElderHide": ((0.36, 0.42, 0.38), 0.55, 0.0),   # grey-green leathery specimen skin
        "ElderDark": ((0.13, 0.17, 0.16), 0.60, 0.0),
        "Pennant": ((0.74, 0.90, 0.92), 0.90, 0.0),
    }
    color, rough, metal = plain[name]
    return mat(name, color, rough=rough, metal=metal)


def _lashing(k, x, y, z, r, axis="z", turns=3, pitch=0.022, name="Lashing"):
    """A few turns of rope bound round a spar that runs along `axis`, centred at (x, y, z)."""
    pts = []
    steps = turns * 10
    for i in range(steps + 1):
        a = math.tau * i / 10
        d = (i / steps - 0.5) * turns * pitch
        if axis == "z":
            pts.append((x + math.cos(a) * r, y + math.sin(a) * r, z + d))
        elif axis == "x":
            pts.append((x + d, y + math.cos(a) * r, z + math.sin(a) * r))
        else:
            pts.append((x + math.cos(a) * r, y + d, z + math.sin(a) * r))
    return sweep(k, pts, 0.013, CM("Rope"), segs=5, name=name)   # v5.4 second pass: heavier cord (was 0.009), so lashings read in silhouette


def _frost(k, pos, r, seed, squash=0.22, sx=1.0, sz=1.0, name="FrostRim"):
    """A soft mound of drifted snow or hoar frost. Round enough (14 x 7) that it never reads as a flat plate."""
    return patch(k, (pos[0], pos[1] - r * squash * 0.35, pos[2]), r, CM("Frost"), squash=squash * 1.7, seed=seed, scale_x=sx, scale_z=sz, name=name, segs=14, rings=7)


# ---------------------------------------------------------------------------
def build_sled(out_path):
    """The wrecked Nansen sled: pitched nose-down, one runner snapped, the load half spilled.
    Footprint 1.8 x 0.9 (x -0.9..0.9, z -0.45..0.45); 0.82 tall. Replaces a 1.65 x 0.20 x 0.85 box tilted 11 degrees."""
    k = Kit()
    k.uv_scale = 1.6
    ash, rope = CM("SledAsh"), CM("Rope")
    tilt = -11.0
    ca, sa = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))

    def P(x, y, z):
        """Sled-local point -> prop space (pitched about z, lifted clear of the snow)."""
        return (x * ca - y * sa, 0.20 + x * sa + y * ca, z)

    # Runners: long ash skis with an upswept prow. The near one is whole; the far one is snapped mid-length.
    for (rz, whole) in ((0.34, True), (-0.34, False)):
        path, radii = [], []
        for i in range(13):
            t = i / 12
            x = -0.84 + 1.62 * t
            y = -0.05 + (max(0.0, t - 0.74) / 0.26) ** 2 * 0.36
            if not whole and 0.36 < t < 0.52:
                continue
            path.append(P(x, y, rz))
            radii.append(0.034 if t < 0.9 else 0.026)
        if whole:
            sweep(k, path, 0.034, ash, segs=6, name="Runner", radii=radii, smooth=40.0)
        else:
            cut = next(i for i, p in enumerate(path) if p[0] > P(-0.84 + 1.62 * 0.44, 0, 0)[0])
            sweep(k, path[:cut], 0.034, ash, segs=6, name="RunnerBrokenAft", radii=radii[:cut], smooth=40.0)
            fore = [(p[0], p[1] - 0.10 * (1 - j / max(1, len(path) - cut - 1)), p[2] - 0.05) for j, p in enumerate(path[cut:])]
            sweep(k, fore, 0.034, ash, segs=6, name="RunnerBrokenFore", radii=radii[cut:], smooth=40.0)
            # the splintered break: three torn slivers of pale heartwood
            bx, by, bz = path[cut - 1]
            for j, (dx, dy) in enumerate(((0.10, 0.05), (0.13, -0.01), (0.07, -0.05))):
                sweep(k, [(bx, by, bz), (bx + dx, by + dy, bz + 0.02 * (j - 1))], 0.016, ash, segs=4, name="Splinter", radii=[0.016, 0.002])
        # steel runner shoe glinting along the underside of the prow
        shoe = [P(-0.84 + 1.62 * t, -0.085 + (max(0.0, t - 0.74) / 0.26) ** 2 * 0.36, rz) for t in (0.62, 0.72, 0.82, 0.90, 0.97)]
        if whole:
            sweep(k, shoe, 0.012, CM("Steel"), segs=5, name="RunnerShoe")

    # Uprights and cross-bars, lashed (never nailed) the way a Nansen sled is built
    for i, bx in enumerate((-0.62, -0.18, 0.28)):
        for rz in (0.34, -0.34):
            if rz < 0 and i == 1:
                continue    # torn out with the broken runner
            lean = 9.0 if (rz < 0 and i == 2) else 0.0
            a, b = P(bx, -0.03, rz), P(bx + 0.02 * (lean / 9.0), 0.17, rz * 0.97)
            sweep(k, [a, b], 0.020, ash, segs=6, name="Upright")
            _lashing(k, a[0], a[1] + 0.03, rz, 0.040, axis="y", turns=3, name="RunnerLashing")
        a, b = P(bx, 0.17, 0.36), P(bx, 0.17, -0.36)
        sweep(k, [a, b], 0.022, ash, segs=6, name="CrossBar")
        _lashing(k, a[0], a[1], 0.30, 0.030, axis="z", turns=4, name="BarLashing")

    # Deck slats: four long laths, one sprung and cocked up
    for j, sz in enumerate((-0.24, -0.08, 0.08, 0.24)):
        cock = 7.0 if j == 0 else 0.0
        c = P(-0.16, 0.20 + (0.05 if j == 0 else 0.0), sz)
        k.box((1.16, 0.022, 0.085), c, ash, bevel=0.006, segs=1, rot=(0, 0, tilt + cock), name="DeckSlat")

    # Load: a tarred ration crate still lashed on, a spilled fuel tin, and a canvas bedroll
    crate_c = P(-0.36, 0.33, -0.04)
    k.box((0.46, 0.24, 0.40), crate_c, CM("ChestOak"), bevel=0.012, segs=1, rot=(0, 6.0, tilt), name="RationCrate")
    for dx in (-0.14, 0.14):
        c = P(-0.36 + dx, 0.33, -0.04)
        k.box((0.035, 0.25, 0.41), c, CM("Iron"), bevel=0.004, segs=1, rot=(0, 6.0, tilt), name="CrateBand")
    sweep(k, [P(-0.62, 0.20, 0.30), P(-0.50, 0.47, 0.10), P(-0.22, 0.47, -0.12), P(-0.10, 0.20, -0.32)], 0.012, rope, segs=5, name="LoadRope")
    sweep(k, [P(-0.10, 0.20, 0.30), P(-0.24, 0.47, 0.12), P(-0.50, 0.47, -0.14), P(-0.62, 0.20, -0.32)], 0.012, rope, segs=5, name="LoadRope")
    roll = [P(0.20, 0.27, -0.26), P(0.22, 0.28, 0.0), P(0.19, 0.26, 0.26)]
    sweep(k, roll, 0.085, CM("Canvas"), segs=10, name="Bedroll", smooth=60.0)
    for rz in (-0.16, 0.16):
        k.torus(0.088, 0.008, P(0.21, 0.275, rz), CM("Hide"), rot=(90.0, 0, 0), segs=14, tube=5, name="BedrollStrap")
    k.cyl(0.075, 0.075, 0.20, (0.62, 0.085, 0.24), CM("Brass"), segs=10, rot=(0, 0, 82.0), name="FuelTin", bevel=0.01)
    k.cyl(0.02, 0.016, 0.04, (0.73, 0.10, 0.24), CM("Iron"), segs=6, rot=(0, 0, 82.0), name="FuelTinCap")

    # Trailing trace line and a brass harness ring lying in the snow
    sweep(k, [P(0.74, 0.30, 0.34), (0.82, 0.10, 0.38), (0.72, 0.03, 0.42), (0.52, 0.025, 0.40)], 0.011, rope, segs=5, name="TraceLine")
    k.torus(0.05, 0.010, (0.50, 0.03, 0.40), CM("Brass"), segs=14, tube=6, name="HarnessRing")

    # Frost rim: drifted snow banked on the windward side and caught along the deck
    _frost(k, (-0.70, 0.02, 0.10), 0.30, 1, squash=0.30, sx=1.0, sz=1.2)
    _frost(k, (0.10, 0.02, -0.30), 0.34, 2, squash=0.24, sx=1.5, sz=0.6)
    _frost(k, crate_c[:2] + (crate_c[2],), 0.20, 3, squash=0.16, sx=1.1, sz=0.9, name="FrostCap")
    c = P(-0.36, 0.46, -0.04)
    _frost(k, c, 0.19, 4, squash=0.14, sx=1.1, sz=0.95, name="FrostCap")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_specimen_tarp(out_path):
    """Lake's Specimen No. 4 under its tarp: a barrel-bodied bundle lashed in frozen canvas on two
    sledge bearers, one star-shaped head lobe and a wing rib working free of the folds.
    Footprint 1.9 x 0.95 (x -0.95..0.95, z -0.47..0.47); 0.72 tall. Replaces a 1.75 x 0.52 x 0.92 box."""
    k = Kit()
    k.uv_scale = 1.4
    rng = random.Random(4)
    canvas, rope = CM("Canvas"), CM("Rope")

    # two ash bearers under the load
    for bx in (-0.50, 0.46):
        k.box((0.10, 0.07, 0.90), (bx, 0.035, 0.0), CM("SledAsh"), bevel=0.012, segs=1, rot=(0, rng.uniform(-4, 4), 0), name="Bearer")

    # The bundle: a lofted canvas skin over the barrel torso. Deep folds are pressed in where the
    # ropes bite; between them the cloth bellies out; the skirt lies creased on the snow.
    rings = []
    stations = 19
    sides = 22
    rope_x = (-0.50, -0.06, 0.40)
    for i in range(stations):
        t = i / (stations - 1)
        x = -0.90 + 1.78 * t
        bulge = math.sin(math.pi * t) ** 0.55                     # barrel swell, blunt at both ends
        ry = 0.10 + 0.26 * bulge
        rz = 0.16 + 0.27 * bulge
        bite = sum(max(0.0, 1.0 - abs(x - rx) / 0.13) for rx in rope_x)
        ring = []
        for j in range(sides):
            a = math.tau * j / sides
            ca, sa = math.cos(a), math.sin(a)
            fold = 0.020 * math.sin(a * 7.0 + x * 9.0) + 0.012 * math.sin(a * 13.0 - x * 5.0)   # wind-set creases
            belly = 1.0 + fold / max(ry, 0.05) * (1.0 - 0.7 * min(1.0, bite)) - 0.09 * bite
            y = 0.07 + ry + sa * ry * belly
            z = ca * rz * belly
            if sa < -0.25:                                          # skirt: spreads and settles on the ground
                spread = 1.0 + (-sa - 0.25) * 0.55
                z = ca * rz * spread + 0.03 * math.sin(x * 11.0 + j)
                y = max(0.012, 0.07 + ry + sa * ry * 0.92)
            ring.append((x + 0.012 * math.sin(a * 3.0 + i), y, z))
        rings.append(ring)
    k.loft(rings, canvas, name="TarpBundle", smooth=42.0)

    # lashings round the girth, a spine line knotted over the top, and brass grommets along the hem
    for rx in rope_x:
        bulge = math.sin(math.pi * ((rx + 0.90) / 1.78)) ** 0.55
        ry, rz = (0.10 + 0.26 * bulge) * 0.975, (0.16 + 0.27 * bulge) * 0.975
        loop = []
        for j in range(15):
            a = math.pi * (-0.06 + 1.12 * j / 14)
            loop.append((rx, 0.07 + (0.10 + 0.26 * bulge) + math.sin(a) * ry, math.cos(a) * rz))
        sweep(k, loop, 0.014, rope, segs=6, name="GirthRope")
        k.sphere(0.028, (rx + 0.01, 0.07 + (0.10 + 0.26 * bulge) + ry + 0.006, 0.02), rope, segs=8, rings=5, name="Knot")
    spine = [(x, 0.07 + 2.0 * (0.10 + 0.26 * math.sin(math.pi * ((x + 0.90) / 1.78)) ** 0.55) + 0.012, 0.015 * math.sin(x * 6.0)) for x in (-0.62, -0.50, -0.28, -0.06, 0.18, 0.40, 0.54)]
    sweep(k, spine, 0.011, rope, segs=5, name="SpineRope")
    for gx in (-0.66, -0.30, 0.10, 0.52):
        k.torus(0.020, 0.006, (gx, 0.05, 0.43 + 0.02 * math.sin(gx * 9.0)), CM("Brass"), rot=(72.0, 0, 0), segs=10, tube=5, name="Grommet")
    # two iron tent pegs and their guy lines pinning the hem
    for (px, pz) in ((-0.78, 0.44), (0.74, 0.45)):
        k.cyl(0.012, 0.007, 0.20, (px, 0.07, pz), CM("Iron"), segs=5, rot=(18.0, 0, 14.0 if px < 0 else -14.0), name="TentPeg")
        sweep(k, [(px, 0.15, pz), (px * 0.86, 0.20, 0.34)], 0.007, rope, segs=4, name="GuyLine")

    # What the tarp fails to cover: at the +x end the five-lobed head has pushed through the cloth,
    # and one ribbed membranous wing tip lies out across the snow.
    hx = 0.90
    k.sphere(0.115, (hx - 0.05, 0.34, 0.0), CM("ElderDark"), scale=(0.7, 1.0, 1.0), segs=10, rings=6, name="HeadBulb")
    for i in range(5):
        a = math.tau * i / 5 + 0.3
        tip = (hx + 0.035, 0.34 + math.sin(a) * 0.21, math.cos(a) * 0.21)
        mid = (hx + 0.005, 0.34 + math.sin(a) * 0.11, math.cos(a) * 0.11)
        sweep(k, [(hx - 0.05, 0.34, 0.0), mid, tip], 0.03, CM("ElderHide"), segs=5, name="HeadLobe", radii=[0.050, 0.034, 0.008], smooth=50.0)
        k.sphere(0.012, tip, CM("ElderDark"), segs=6, rings=4, name="LobeEye")
    wing = [(0.66, 0.16, 0.30), (0.78, 0.08, 0.42), (0.90, 0.035, 0.46)]
    sweep(k, wing, 0.02, CM("ElderHide"), segs=5, name="WingRib", radii=[0.026, 0.018, 0.006])
    for j, dz in enumerate((-0.10, -0.04)):
        sweep(k, [(0.70, 0.13, 0.33), (0.84 + 0.04 * j, 0.03, 0.46 + dz)], 0.012, CM("ElderDark"), segs=4, name="WingVein", radii=[0.014, 0.004])

    # hoar frost settled along the crown, and wind-banked snow at the foot
    for i, (fx, fr) in enumerate(((-0.42, 0.20), (0.02, 0.24), (0.36, 0.17))):
        bulge = math.sin(math.pi * ((fx + 0.90) / 1.78)) ** 0.55
        _frost(k, (fx, 0.07 + 2.0 * (0.10 + 0.26 * bulge) - 0.008, -0.04), fr, 10 + i, squash=0.10, sx=1.3, sz=0.8, name="FrostCrown")
    _frost(k, (-0.60, 0.02, -0.30), 0.30, 21, squash=0.26, sx=1.4, sz=0.6)
    _frost(k, (0.30, 0.02, 0.40), 0.22, 22, squash=0.20, sx=1.6, sz=0.4)
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_workbench(out_path):
    """Salvaged Field Workbench: a tarred instrument chest with rope beckets, an iron-clad top, a brass
    leg vice with its anvil, a kerosene blowlamp (its nozzle is where Godot stands the flame), and hand tools.
    Footprint 1.3 x 0.8 (x -0.65..0.65, z -0.50..0.30); 1.0 tall. Chest centre z = -0.10; blowlamp nozzle tip at (0.28, 0.92, -0.06)."""
    k = Kit()
    k.uv_scale = 1.6
    oak, iron, brass, steel = CM("ChestOak"), CM("Iron"), CM("Brass"), CM("Steel")
    zc = -0.10

    # chest carcase: planked sides (proud battens), dovetailed corners suggested by iron corner straps
    k.box((1.16, 0.60, 0.70), (0.0, 0.32, zc), oak, bevel=0.014, segs=1, name="Chest")
    for bx in (-0.40, 0.0, 0.40):
        k.box((0.075, 0.56, 0.02), (bx, 0.32, zc + 0.355), oak, bevel=0.006, segs=1, name="Batten")
    for sx in (-1, 1):
        for sy in (0.07, 0.57):
            k.box((0.13, 0.085, 0.72), (sx * 0.525, sy, zc), iron, bevel=0.006, segs=1, name="CornerStrap")
        # rope becket handle through two cleats on each end
        ex = sx * 0.595
        for cz in (zc - 0.13, zc + 0.13):
            k.box((0.035, 0.075, 0.06), (ex, 0.40, cz), oak, bevel=0.008, segs=1, name="Cleat")
        sweep(k, [(ex + sx * 0.012, 0.40, zc - 0.13), (ex + sx * 0.05, 0.31, zc - 0.07), (ex + sx * 0.055, 0.28, zc), (ex + sx * 0.05, 0.31, zc + 0.07), (ex + sx * 0.012, 0.40, zc + 0.13)],
              0.014, CM("Rope"), segs=6, name="Becket")
    k.box((1.20, 0.035, 0.74), (0.0, 0.02, zc), oak, bevel=0.008, segs=1, name="Skid")
    # hasp, staple and a brass maker's plate on the front
    k.box((0.07, 0.15, 0.014), (0.0, 0.53, zc + 0.37), iron, bevel=0.004, segs=1, name="Hasp")
    k.torus(0.022, 0.007, (0.0, 0.47, zc + 0.385), brass, rot=(90.0, 0, 0), segs=10, tube=5, name="Staple")
    k.box((0.20, 0.075, 0.008), (-0.22, 0.44, zc + 0.368), brass, bevel=0.003, segs=1, name="MakersPlate")

    # iron-clad working top with a raised rim and rivets
    k.box((1.24, 0.05, 0.76), (0.0, 0.655, zc), iron, bevel=0.010, segs=1, name="IronTop")
    for (rx, rz) in ((-0.58, 0.34), (0.58, 0.34), (-0.58, -0.34), (0.58, -0.34), (-0.20, 0.34), (0.20, 0.34)):
        k.sphere(0.013, (rx, 0.683, zc + rz), steel, scale=(1, 0.6, 1), segs=7, rings=4, name="Rivet")

    # anvil-vice at the left: a small bick-iron on a stake, and a brass-jawed vice with its screw and tommy bar
    k.cyl(0.085, 0.065, 0.10, (-0.34, 0.73, zc + 0.05), iron, segs=5, name="AnvilStake")
    k.box((0.26, 0.07, 0.11), (-0.34, 0.815, zc + 0.05), steel, bevel=0.012, segs=1, name="AnvilFace")
    k.cyl(0.035, 0.004, 0.14, (-0.50, 0.815, zc + 0.05), steel, segs=6, rot=(0, 0, 90.0), name="AnvilHorn")
    for jz in (0.275, 0.335):
        k.box((0.16, 0.20, 0.035), (-0.34, 0.60, zc + jz + 0.07), iron, bevel=0.006, segs=1, name="ViceJaw")
        k.box((0.16, 0.035, 0.012), (-0.34, 0.69, zc + jz + (0.089 if jz < 0.3 else 0.051)), brass, bevel=0.003, segs=1, name="ViceJawFace")
    k.cyl(0.016, 0.016, 0.17, (-0.34, 0.585, zc + 0.44), steel, segs=8, rot=(90.0, 0, 0), name="ViceScrew")
    sweep(k, [(-0.43, 0.585, zc + 0.52), (-0.25, 0.585, zc + 0.52)], 0.009, steel, segs=5, name="TommyBar")
    for tx in (-0.43, -0.25):
        k.sphere(0.016, (tx, 0.585, zc + 0.52), brass, segs=7, rings=4, name="TommyKnob")

    # kerosene blowlamp at the right: brass tank, pump, burner tube angled up; its nozzle tip is at (0.28, 0.92, -0.06)
    k.cyl(0.092, 0.080, 0.13, (0.28, 0.745, -0.06), brass, segs=12, name="LampTank", bevel=0.012)
    k.cyl(0.080, 0.035, 0.035, (0.28, 0.827, -0.06), brass, segs=12, name="LampShoulder")
    k.cyl(0.026, 0.030, 0.085, (0.28, 0.885, -0.06), iron, segs=8, name="BurnerTube")
    k.torus(0.031, 0.006, (0.28, 0.922, -0.06), steel, segs=10, tube=5, name="NozzleRim")
    sweep(k, [(0.36, 0.76, -0.06), (0.43, 0.78, -0.06), (0.44, 0.84, -0.06), (0.37, 0.86, -0.06), (0.34, 0.83, -0.06)], 0.009, steel, segs=5, name="LampHandle")
    k.cyl(0.011, 0.011, 0.07, (0.21, 0.83, -0.02), steel, segs=6, rot=(0, 0, 30.0), name="PumpRod")
    k.sphere(0.017, (0.193, 0.862, -0.02), brass, segs=7, rings=4, name="PumpKnob")

    # hand tools laid out: a cold chisel, a ball-pein hammer, a coil of solder wire, a folded canvas apron
    k.cyl(0.012, 0.009, 0.20, (0.02, 0.692, zc + 0.20), steel, segs=6, rot=(90.0, 24.0, 0), name="ColdChisel")
    sweep(k, [(-0.02, 0.694, zc - 0.16), (0.20, 0.694, zc - 0.10)], 0.012, CM("SledAsh"), segs=6, name="HammerHaft")
    k.box((0.05, 0.036, 0.11), (0.215, 0.698, zc - 0.096), iron, bevel=0.008, segs=1, rot=(0, -15.0, 0), name="HammerHead")
    k.torus(0.045, 0.010, (0.50, 0.692, zc + 0.20), steel, segs=14, tube=5, name="SolderCoil")
    k.box((0.26, 0.022, 0.20), (0.48, 0.692, zc - 0.20), CM("CanvasPale"), bevel=0.008, segs=1, rot=(0, 8.0, 0), name="ApronFold")
    # the apron's tail hangs over the right end
    k.box((0.20, 0.26, 0.016), (0.628, 0.555, zc - 0.20), CM("CanvasPale"), bevel=0.006, segs=1, rot=(0, 90.0, 0), name="ApronTail")

    _frost(k, (-0.50, 0.02, zc + 0.42), 0.20, 31, squash=0.22, sx=1.4, sz=0.5)
    _frost(k, (0.46, 0.02, zc + 0.42), 0.16, 32, squash=0.20, sx=1.3, sz=0.5)
    _frost(k, (-0.05, 0.682, zc - 0.28), 0.15, 33, squash=0.09, sx=1.8, sz=0.5, name="FrostCap")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_cairn(out_path):
    """Surveyors' windbreak cairn: stacked five-sided basalt slabs, wedged and frost-capped, with a
    lashed ash survey pole. The pennant itself stays in Godot (it glows); the pole top is at (0.22, 2.35, 0.12).
    Footprint 1.7 x 1.2 (x -0.95..0.75, z -0.6..0.6); slabs 1.7 tall, pole 2.35."""
    k = Kit()
    k.uv_scale = 1.0
    rng = random.Random(9)
    bas = CM("Basalt")

    def slab(cx, cz, base_y, h, r_bot, r_top, turn, lean_x, lean_z, sides=5, name="CairnSlab"):
        rings = []
        for li, t in enumerate((0.0, 0.12, 0.55, 0.92, 1.0)):
            r = (r_bot + (r_top - r_bot) * t) * (0.86 if li in (0, 4) else 1.0)
            ring = []
            for s in range(sides):
                a = math.tau * s / sides + math.radians(turn) + rng.uniform(-0.07, 0.07)
                rr = r * rng.uniform(0.90, 1.08)
                ring.append((cx + lean_x * t + math.cos(a) * rr, base_y + h * t + (rng.uniform(-0.03, 0.03) if li == 4 else 0.0), cz + lean_z * t + math.sin(a) * rr * 0.82))
            rings.append(ring)
        return k.loft(rings, bas, name=name, smooth=30.0)

    # the tall main slab and its leaning companion (the two shapes the old prisms made)
    slab(0.0, 0.0, 0.0, 1.66, 0.66, 0.44, 18.0, 0.18, 0.0)
    slab(-0.44, 0.18, 0.0, 1.14, 0.44, 0.26, -24.0, -0.20, 0.08)
    # chock stones wedged at the foot, a capstone, and a small offering stack on the lee side
    for (sx, sz, s) in ((0.46, 0.30, 0.34), (-0.74, -0.14, 0.30), (0.10, 0.46, 0.26), (0.58, -0.26, 0.28), (-0.20, -0.40, 0.24)):
        stone(k, (sx, s * 0.34, sz), (s * 1.35, s * 0.70, s), bas, rng, tilt=12.0, name="ChockStone")
    k.box((0.58, 0.13, 0.46), (0.19, 1.72, 0.0), bas, bevel=0.05, segs=1, rot=(4.0, 22.0, 8.0), name="CapStone", smooth=35.0)
    for i, s in enumerate((0.20, 0.15, 0.10)):
        stone(k, (-0.46 - i * 0.02, 1.20 + sum((0.20, 0.15, 0.10)[:i]) * 0.62 + s * 0.3, 0.20), (s * 1.3, s * 0.62, s), bas, rng, tilt=7.0, name="MarkerStack")

    # ash survey pole, lashed to the main slab at two heights with rawhide, a brass ferrule at the top
    pole = [(0.34, 0.0, 0.12), (0.30, 0.9, 0.12), (0.26, 1.7, 0.12), (0.22, 2.35, 0.12)]
    sweep(k, pole, 0.024, CM("SledAsh"), segs=6, name="SurveyPole", radii=[0.027, 0.025, 0.023, 0.019])
    k.cyl(0.024, 0.016, 0.07, (0.221, 2.33, 0.12), CM("Brass"), segs=8, rot=(0, 0, 3.5), name="PoleFerrule")
    for py in (0.78, 1.42):
        _lashing(k, 0.305 - (py - 0.78) * 0.05, py, 0.12, 0.034, axis="y", turns=5, pitch=0.020, name="PoleLashing")
        sweep(k, [(0.30, py, 0.12), (0.10, py + 0.05, 0.30), (-0.20, py + 0.02, 0.36)], 0.010, CM("Hide"), segs=5, name="PoleThong")
    # a brass survey disc set in the main slab's face, and a chalked bearing arrow
    k.cyl(0.075, 0.075, 0.014, (0.02, 0.96, 0.46), CM("Brass"), segs=10, rot=(84.0, 0, 0), name="SurveyDisc")
    k.cyl(0.020, 0.020, 0.022, (0.02, 0.96, 0.468), CM("Steel"), segs=6, rot=(84.0, 0, 0), name="SurveyDiscBolt")
    # a steel spike shoe on the pole foot and a second brass band below the ferrule: two glints on the dark stack
    k.cyl(0.030, 0.012, 0.10, (0.34, 0.05, 0.12), CM("Steel"), segs=8, name="PoleShoe")
    k.cyl(0.027, 0.026, 0.035, (0.245, 2.02, 0.12), CM("Brass"), segs=8, rot=(0, 0, 3.5), name="PoleBand")

    # frost and banked snow: windward drift, caps on every shelf
    _frost(k, (-0.60, 0.02, 0.30), 0.40, 41, squash=0.30, sx=1.2, sz=0.8)
    _frost(k, (0.50, 0.02, 0.36), 0.30, 42, squash=0.24, sx=1.3, sz=0.6)
    _frost(k, (0.19, 1.79, 0.0), 0.26, 43, squash=0.14, sx=1.1, sz=0.8, name="FrostCap")
    _frost(k, (-0.62, 1.13, 0.24), 0.20, 44, squash=0.14, sx=1.0, sz=0.8, name="FrostCap")
    return k.finish(out_path)
