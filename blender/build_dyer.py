"""
Prof. Dyer in his 1931 polar parka (char_dyer.glb), built from script.

The same man as the campus Professor (build_professor.py): the face is laid out from the same head
table, so he is recognisably himself under the hood. Faces game +x.

Joint nodes for Godot's procedural animation (scripts/world/actors_3d.gd):
  Rig_Torso > Rig_Head, Rig_ArmFront > Rig_ElbowFront > Rig_IcePick, Rig_ArmBack > Rig_ElbowBack
  Rig_Torso > Rig_BeltLantern, Rig_FieldCamera
  Rig_HipFront > Rig_KneeFront, Rig_HipBack > Rig_KneeBack
"Front" limbs are the ones nearer the camera (game +z).

    blender -b --python blender/build_generated.py -- char_dyer
"""

import math
import random

import bmesh
import numpy as np

import northwing_kit as nk
from build_professor import _HEAD, _head_pt, _head_ring
from northwing_kit import Kit, ellipse, limb_rings, mat, tex_cloth, tex_leather


def _lerp_rows(rows, y, cols, ease=True):
    if y <= rows[0][0]:
        return rows[0][1:cols + 1]
    for i in range(len(rows) - 1):
        y0, y1 = rows[i][0], rows[i + 1][0]
        if y <= y1:
            t = (y - y0) / (y1 - y0)
            if ease:
                t = t * t * (3 - 2 * t)
            return tuple(rows[i][c] + (rows[i + 1][c] - rows[i][c]) * t for c in range(1, cols + 1))
    return rows[-1][1:cols + 1]


# Parka silhouette: height -> (front depth, back depth, half width, centre x).
# A thigh-length anorak drawn in at the belt, bloused above it and flared below.
_PARKA = [
    (0.690, 0.168, 0.166, 0.200, 0.000),
    (0.800, 0.160, 0.160, 0.194, 0.000),
    (0.930, 0.148, 0.146, 0.184, 0.000),
    (0.975, 0.134, 0.132, 0.172, 0.000),
    (1.000, 0.132, 0.130, 0.170, 0.000),
    (1.040, 0.146, 0.138, 0.182, 0.002),
    (1.150, 0.148, 0.134, 0.186, 0.006),
    (1.280, 0.146, 0.136, 0.192, 0.006),
    (1.360, 0.132, 0.130, 0.194, 0.002),
    (1.420, 0.108, 0.116, 0.176, -0.004),
    (1.465, 0.082, 0.094, 0.118, -0.008),
]
BELT_Y = 0.988


def _fold(a, y):
    """How far the cloth stands off the body (metres) at angle a (radians) and height y."""
    d = 0.0
    # skirt: the belt gathers the cloth into pleats that deepen toward the hem
    if y < BELT_Y:
        w = min(1.0, (BELT_Y - y) / 0.22)
        d += 0.015 * w * math.sin(8.0 * a + 1.1 * math.sin(3.0 * a + 0.7) + 0.6)
        d += 0.006 * w * math.sin(15.0 * a + 2.0)
    else:
        # blouse: short gathers standing up out of the belt, dying away up the chest
        w = max(0.0, 1.0 - (y - BELT_Y) / 0.16)
        d += 0.009 * w * math.sin(9.0 * a + 1.4 * math.sin(2.0 * a) + 2.1)
    # compression creases across the waist and under the arms
    w = max(0.0, 1.0 - abs(y - 1.10) / 0.13)
    d += 0.0055 * w * math.sin((y - 1.0) * 62.0 + 2.4 * math.sin(2.0 * a + 0.5)) * (0.45 + 0.55 * abs(math.sin(a)))
    # pull folds running down from the shoulders across the chest and back
    w = max(0.0, 1.0 - abs(y - 1.27) / 0.10)
    d += 0.0045 * w * math.sin((y - 1.2) * 48.0 + 3.0 * abs(math.sin(a)) * 3.0)
    return d


def _torso_pt(angle_deg, y, scale=1.0, folds=True):
    """Point on the parka. angle 0 = chest front (+x), 90 = camera side (+z)."""
    front, back, half_w, cx = _lerp_rows(_PARKA, y, 4)
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)
    ca = math.copysign(abs(ca) ** 0.85, ca)
    sa = math.copysign(abs(sa) ** 0.85, sa)
    x = (ca * front if ca > 0 else ca * back) * scale
    z = sa * half_w * scale
    if folds:
        d = _fold(a, y)
        r = max(1e-5, math.hypot(x, z))
        x += x / r * d
        z += z / r * d
    return (cx + x, y, z)


# Hood: height -> (front depth, back depth, half width, centre x, half-angle of the face opening)
_HOOD = [
    (1.440, 0.072, 0.098, 0.094, -0.010, 26.0),
    (1.500, 0.086, 0.108, 0.102, -0.008, 40.0),
    (1.545, 0.098, 0.118, 0.110, -0.006, 58.0),
    (1.600, 0.108, 0.126, 0.116, -0.004, 76.0),
    (1.655, 0.112, 0.130, 0.118, -0.004, 80.0),
    (1.700, 0.112, 0.130, 0.114, -0.004, 70.0),
    (1.730, 0.106, 0.123, 0.106, -0.004, 46.0),
    (1.748, 0.099, 0.113, 0.098, -0.005, 0.0),
    (1.770, 0.085, 0.097, 0.083, -0.007, 0.0),
    (1.790, 0.063, 0.073, 0.062, -0.009, 0.0),
    (1.805, 0.036, 0.043, 0.038, -0.011, 0.0),
    (1.813, 0.010, 0.013, 0.012, -0.012, 0.0),
]


def _hood_pt(angle_deg, y, grow=0.0):
    front, back, half_w, cx, _gap = _lerp_rows(_HOOD, y, 5, False)
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)
    x = ca * (front + grow) if ca > 0 else ca * (back + grow)
    # soft folds where the hood slumps on the shoulders
    slump = max(0.0, 1.0 - (y - 1.44) / 0.14)
    ripple = 0.006 * slump * math.sin(7.0 * a + 1.0)
    return (cx + x + ca * ripple, y, sa * (half_w + grow + ripple))


def _hood_gap(y):
    return _lerp_rows(_HOOD, y, 5, False)[4]


def _tex_fur(name, dark, light, size=256, seed=71):
    """Shaggy fur: clumped strands running down, dark between the tufts and pale at their frosted
    tips, so the trim reads as fur from the play camera and not as one flat band."""
    strands = np.tile(nk._fbm(size, seed, 4, 48)[0:1, :], (size, 1))
    clump = nk._fbm(size, seed + 3, 3, 6)
    fine = np.random.default_rng(seed).random((size, size))
    tuft = nk._fbm(size, seed + 9, 3, 20)
    h = np.clip(strands * 0.26 + clump * 0.26 + tuft * 0.34 + fine * 0.14, 0, 1)
    h = np.clip((h - 0.5) * 1.55 + 0.5, 0, 1)          # v5.8: push the tufts apart
    px = nk._tint(h, dark, light)[..., :3]
    tip = np.clip((tuft * 0.6 + strands * 0.4 - 0.60) / 0.14, 0, 1)[..., None]
    px = px * (1.0 - tip * 0.55) + np.array((0.90, 0.88, 0.82))[None, None, :] * tip * 0.55   # rime on the tips
    return nk._save_image(name, px), nk._save_image(name + "_n", nk._normal_from_height(tuft * 0.5 + clump * 0.2 + strands * 0.3, 4.2), True)


def _tex_worn_leather(name, dark, light, scuff, size=256, seed=39):
    """Harness leather after a season on the ice: creased grain, edges and high spots rubbed pale,
    dark where oil and soot have worked in."""
    cells = nk._fbm(size, seed, 2, 24)
    crease = np.abs(nk._fbm(size, seed + 3, 4, 6) - 0.5) * 2.0
    h = np.clip(cells * 0.45 + crease * 0.55, 0, 1)
    px = nk._tint(h, dark, light)[..., :3]
    rub = np.clip((nk._fbm(size, seed + 7, 3, 5) * 0.6 + cells * 0.4 - 0.56) / 0.10, 0, 1)[..., None]
    px = px * (1.0 - rub * 0.60) + np.array(scuff)[None, None, :] * rub * 0.60
    grime = np.clip((0.40 - nk._fbm(size, seed + 11, 2, 3)) / 0.12, 0, 1)[..., None]
    px = px * (1.0 - grime * 0.45)
    cut = (np.abs(nk._fbm(size, seed + 13, 2, 40) - 0.5) < 0.012)[..., None]     # knife-fine cracks
    px = np.where(cut, px * 0.45, px)
    return nk._save_image(name, px), nk._save_image(name + "_n", nk._normal_from_height(h + rub[..., 0] * 0.25, 3.0), True)


def _shag(obj, amp, seed):
    """Rough up a fur trim so its outline is tufted instead of a smooth sausage."""
    rng = random.Random(seed)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    for v in bm.verts:
        c = v.co
        clump = math.sin(c.x * 61.0 + c.z * 37.0) * math.sin(c.y * 53.0 - c.z * 44.0)
        v.co += v.normal * (rng.uniform(-amp * 0.35, amp) + clump * amp * 0.45)
    bm.to_mesh(obj.data)
    bm.free()
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def _fur_tube(k, path, radii, material, name, amp, seed, segs=12, closed=False):
    """Fur trim swept along a path. The ring frame turns with the path, so it never pinches."""
    n = len(path)
    rings = []
    prev_o = None
    for i, p in enumerate(path):
        a = path[(i - 1) % n] if (closed or i > 0) else p
        b = path[(i + 1) % n] if (closed or i < n - 1) else p
        t = [b[c] - a[c] for c in range(3)]
        tl = math.sqrt(sum(c * c for c in t)) or 1.0
        t = [c / tl for c in t]
        if prev_o is None:
            o = [0.0, 1.0, 0.0] if abs(t[1]) < 0.9 else [1.0, 0.0, 0.0]
        else:
            o = prev_o
        dot = sum(o[c] * t[c] for c in range(3))
        o = [o[c] - t[c] * dot for c in range(3)]
        ol = math.sqrt(sum(c * c for c in o)) or 1.0
        o = [c / ol for c in o]
        prev_o = o
        bn = [t[1] * o[2] - t[2] * o[1], t[2] * o[0] - t[0] * o[2], t[0] * o[1] - t[1] * o[0]]
        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        rings.append([tuple(p[c] + (o[c] * math.cos(math.tau * j / segs) + bn[c] * math.sin(math.tau * j / segs)) * r for c in range(3)) for j in range(segs)])
    if closed:
        rings.append(rings[0])
    obj = k.loft(rings, material, name, cap_start=not closed, cap_end=not closed, smooth=80.0)
    return _shag(obj, amp, seed)


def _smooth_path(pts, passes=2):
    for _ in range(passes):
        out = [pts[0]]
        for i in range(1, len(pts) - 1):
            out.append(tuple((pts[i - 1][c] + 2.0 * pts[i][c] + pts[i + 1][c]) * 0.25 for c in range(3)))
        out.append(pts[-1])
        pts = out
    return pts


def _sleeve(points, sides, seed):
    """Rings down a sleeve or trouser leg with creases. points: [(x, y, z, rx, rz, crease), ...] top to bottom."""
    rings = []
    samples = []
    for i in range(len(points) - 1):
        p0, p1 = points[i], points[i + 1]
        steps = max(2, int(abs(p0[1] - p1[1]) / 0.018))
        for s in range(steps):
            t = s / steps
            samples.append(tuple(p0[c] + (p1[c] - p0[c]) * t for c in range(6)))
    samples.append(points[-1])
    for (x, y, z, rx, rz, crease) in samples:
        ring = []
        for i in range(sides):
            a = math.tau * i / sides
            d = crease * (0.0026 * math.sin(y * 96.0 + 2.6 * math.sin(a + seed) + seed) + 0.0036 * math.sin(2.0 * a + y * 31.0 + seed) + 0.0016 * math.sin(5.0 * a - y * 55.0 + seed))
            ring.append((x + math.cos(a) * (rx + d), y, z + math.sin(a) * (rz + d)))
        rings.append(ring)
    return rings


def _band(k, angles_ys, half_w_deg, outer, inner, material, name):
    """A flat strap lying on the parka along a list of (angle, height) points."""
    rings = []
    for (a, y) in angles_ys:
        rings.append([_torso_pt(a - half_w_deg, y, outer), _torso_pt(a + half_w_deg, y, outer), _torso_pt(a + half_w_deg, y, inner), _torso_pt(a - half_w_deg, y, inner)])
    return k.loft(rings, material, name, smooth=30.0)


def build(out_path):
    k = Kit()

    canvas = mat("DyerParka", rough=0.93, tex=tex_cloth("dyer_parka", (0.245, 0.290, 0.210), (0.335, 0.380, 0.285), size=512, seed=23, threads=22), normal_strength=0.28)
    lining = mat("DyerHoodLining", rough=0.95, tex=tex_cloth("dyer_lining", (0.33, 0.28, 0.21), (0.48, 0.42, 0.32), seed=25))
    fur = mat("DyerFur", rough=0.97, tex=_tex_fur("dyer_fur", (0.27, 0.19, 0.12), (0.74, 0.62, 0.45)), normal_strength=0.9)
    wool = mat("DyerScarf", rough=0.95, tex=tex_cloth("dyer_scarf", (0.34, 0.055, 0.050), (0.52, 0.11, 0.09), seed=27, threads=18), normal_strength=0.5)
    cap = mat("DyerWoolCap", rough=0.95, tex=tex_cloth("dyer_cap", (0.10, 0.105, 0.115), (0.19, 0.20, 0.215), seed=29, threads=20), normal_strength=0.9)
    pants = mat("DyerTrousers", rough=0.92, tex=tex_cloth("dyer_trousers", (0.150, 0.165, 0.190), (0.215, 0.23, 0.26), size=512, seed=33, threads=22))
    boot = mat("DyerBoot", rough=0.50, tex=tex_leather("dyer_boot", (0.105, 0.060, 0.038), (0.235, 0.135, 0.085)), normal_strength=0.5)
    sole = mat("DyerSole", (0.05, 0.045, 0.04), rough=0.8)
    mitten = mat("DyerMitten", rough=0.62, tex=tex_leather("dyer_mitten", (0.27, 0.165, 0.09), (0.47, 0.32, 0.19), seed=37), normal_strength=0.4)
    leather = mat("DyerLeather", rough=0.62, tex=_tex_worn_leather("dyer_leather", (0.17, 0.095, 0.055), (0.36, 0.22, 0.12), (0.62, 0.46, 0.29)), normal_strength=0.9)
    pack = mat("DyerRucksack", rough=0.94, tex=tex_cloth("dyer_rucksack", (0.34, 0.29, 0.20), (0.50, 0.44, 0.32), size=512, seed=41, threads=22), normal_strength=0.35)
    rope = mat("DyerRope", rough=0.93, tex=tex_cloth("dyer_rope", (0.62, 0.55, 0.40), (0.80, 0.72, 0.54), seed=43, threads=24), normal_strength=0.5)
    blanket = mat("DyerBedroll", rough=0.96, tex=tex_cloth("dyer_bedroll", (0.36, 0.30, 0.25), (0.52, 0.45, 0.38), seed=45, threads=16), normal_strength=0.5)
    skin = mat("DyerSkin", (0.62, 0.43, 0.34), rough=0.76)
    lip = mat("DyerLip", (0.44, 0.24, 0.21), rough=0.68)
    brow_hair = mat("DyerBrow", (0.055, 0.036, 0.024), rough=0.65)
    eye = mat("DyerPupil", (0.015, 0.012, 0.01), rough=0.2)
    sclera = mat("DyerEyeWhite", (0.94, 0.92, 0.88), rough=0.35)
    iris = mat("DyerIris", (0.09, 0.055, 0.03), rough=0.28)
    mouth_line = mat("DyerMouthLine", (0.13, 0.05, 0.045), rough=0.72)
    brass = mat("DyerBrass", (0.92, 0.71, 0.30), rough=0.20, metal=1.0)   # v5.8: cleaner, brighter - the one polished thing he carries
    lens = mat("DyerLens", (0.80, 0.88, 0.90), rough=0.06, alpha=0.10)
    horn = mat("DyerToggle", (0.20, 0.13, 0.08), rough=0.45)
    steel = mat("DyerSteel", (0.78, 0.83, 0.88), rough=0.22, metal=0.9)
    ash = mat("DyerAshWood", (0.50, 0.38, 0.24), rough=0.75)
    flame = mat("DyerLanternFlame", (1.0, 0.80, 0.42), rough=0.2, emission=(1.0, 0.72, 0.30), em_strength=6.0)
    lamp_glass = mat("DyerHeadlampGlass", (0.95, 0.97, 1.0), rough=0.1, emission=(0.92, 0.96, 1.0), em_strength=4.0)

    # ---------------------------------------------------------------- legs
    k.group("Body")
    k.uv_scale = 6.0
    k.loft([ellipse(0.0, y, 0.0, rx, rz, 14) for (y, rx, rz) in [(0.70, 0.112, 0.160), (0.82, 0.118, 0.166), (0.94, 0.110, 0.156)]], pants, "Seat")
    for side, z, seed in (("Front", 0.092, 0.3), ("Back", -0.092, 2.1)):
        hip = k.group("Rig_Hip" + side, (0.0, 0.90, z))
        k.uv_scale = 6.0
        # windproof trousers: loose in the thigh, creased behind the knee, bloused over the boot top
        k.loft(_sleeve([
            (0.000, 0.93, z, 0.098, 0.090, 0.2),
            (0.004, 0.80, z, 0.097, 0.089, 0.5),
            (0.008, 0.64, z, 0.089, 0.082, 0.7),
            (0.010, 0.50, z, 0.082, 0.077, 1.0),
        ], 14, seed), pants, "Thigh", smooth=80.0)
        k.sphere(0.079, (0.012, 0.50, z), pants, scale=(1.04, 1.0, 0.97), segs=12, rings=8, name="Knee")
        k.group("Rig_Knee" + side, (0.010, 0.50, z), parent=hip)
        k.loft(_sleeve([
            (0.010, 0.52, z, 0.081, 0.076, 1.0),
            (0.006, 0.44, z, 0.079, 0.074, 0.8),
            (0.004, 0.37, z, 0.084, 0.079, 1.3),
            (0.004, 0.335, z, 0.088, 0.083, 1.2),
            (0.004, 0.305, z, 0.074, 0.070, 0.4),
        ], 14, seed + 0.9), pants, "Shin", smooth=80.0)
        # tall laced boot with a fur cuff, toe cap, welted sole and heel
        k.uv_scale = 9.0
        k.loft(limb_rings([
            (0.004, 0.330, z, 0.075, 0.070),
            (0.002, 0.240, z, 0.070, 0.065),
            (0.002, 0.150, z, 0.066, 0.061),
            (0.008, 0.110, z, 0.072, 0.060),
        ], 14), boot, "BootShaft", smooth=80.0)
        k.loft([
            ellipse(0.062, 0.026, z, 0.150, 0.060, 16),
            ellipse(0.060, 0.060, z, 0.146, 0.059, 16),
            ellipse(0.046, 0.092, z, 0.120, 0.057, 16),
            ellipse(0.016, 0.116, z, 0.080, 0.056, 16),
            ellipse(0.006, 0.132, z, 0.070, 0.058, 16),
        ], boot, "BootFoot", smooth=80.0)
        k.sphere(0.058, (0.158, 0.050, z), boot, scale=(1.0, 0.66, 0.96), segs=12, rings=8, name="BootToe")
        k.loft([ellipse(0.066, 0.0, z, 0.160, 0.066, 16), ellipse(0.066, 0.028, z, 0.160, 0.066, 16)], sole, "BootSole")
        k.box((0.088, 0.036, 0.112), (-0.050, 0.018, z), sole, bevel=0.006, name="BootHeel")
        for li in range(5):
            ly = 0.150 + li * 0.036
            lx = 0.070 - li * 0.0012
            k.tube([(lx - 0.006, ly, z - 0.030), (lx + 0.003, ly + 0.008, z), (lx - 0.006, ly, z + 0.030)], 0.0042, leather, segs=5, name="BootLace")
        k.uv_scale = 14.0
        _fur_tube(k, [(0.004 + math.cos(math.tau * i / 26) * 0.078, 0.336, z + math.sin(math.tau * i / 26) * 0.073) for i in range(26)], 0.023, fur, "BootFur", 0.011, 11 + int(z * 100), segs=10, closed=True)

    # ---------------------------------------------------------------- torso
    torso = k.group("Rig_Torso", (0.0, 0.92, 0.0))
    k.uv_scale = 6.0
    ys = [0.690 + 0.0155 * i for i in range(51)]  # 0.690 .. 1.465
    k.loft([[_torso_pt(a, y) for a in range(0, 360, 6)] for y in ys], canvas, "Parka", smooth=80.0)
    # the hem is turned up and trimmed, so the skirt ends in a thick edge instead of a knife line
    k.uv_scale = 14.0
    hem = [_torso_pt(a, 0.700, 1.012) for a in range(0, 360, 6)]
    _fur_tube(k, hem, 0.018, fur, "HemFur", 0.010, 5, segs=10, closed=True)
    k.uv_scale = 6.0

    # shoulder yoke: a second layer of canvas over the shoulders, its edge standing off the coat
    yoke_ys = [1.262, 1.275, 1.30, 1.34, 1.38, 1.42, 1.455]
    yoke = []
    for n, y in enumerate(yoke_ys):
        ring = []
        for i in range(60):
            a = 6.0 * i
            wave = 0.016 * math.sin(math.radians(a) * 4.0 + 0.6) if n < 2 else 0.0
            s = 1.050 if n == 1 else (1.030 if n == 0 else 1.045 - 0.012 * (n - 2) / 4.0)
            p = _torso_pt(a, y + wave, s, folds=False)
            ring.append(p)
        yoke.append(ring)
    k.loft(yoke, canvas, "Yoke", cap_start=False, cap_end=False, smooth=80.0)

    # storm placket down the front with horn toggles and leather loops
    placket = []
    for y in [0.705 + 0.05 * i for i in range(15)] + [1.43]:
        placket.append([_torso_pt(-6.0, y, 1.035), _torso_pt(0.0, y, 1.062), _torso_pt(6.0, y, 1.035), _torso_pt(0.0, y, 1.0)])
    k.loft(placket, canvas, "Placket", smooth=30.0)
    for ty in (0.80, 0.90, 1.09, 1.19, 1.29, 1.38):
        p = _torso_pt(0.0, ty, 1.07)
        k.cyl(0.0085, 0.0085, 0.044, (p[0] + 0.004, ty, 0.0), horn, segs=8, rot=(90, 0, 0), bevel=0.003, name="Toggle")
        k.tube([_torso_pt(13.0, ty, 1.045), (p[0] + 0.008, ty + 0.004, 0.012), (p[0] + 0.008, ty - 0.004, 0.012), _torso_pt(13.0, ty - 0.008, 1.045)], 0.0032, leather, segs=5, name="ToggleLoop")

    # leather belt drawing the parka in, with a brass buckle and two pouches
    k.uv_scale = 8.0
    belt = []
    for y, s in [(BELT_Y - 0.024, 1.035), (BELT_Y - 0.020, 1.075), (BELT_Y + 0.020, 1.075), (BELT_Y + 0.024, 1.035)]:
        belt.append([_torso_pt(a, BELT_Y, s, folds=False)[:1] + (y,) + _torso_pt(a, BELT_Y, s, folds=False)[2:] for a in range(0, 360, 10)])
    k.loft(belt, leather, "Belt", smooth=50.0)
    bp = _torso_pt(0.0, BELT_Y, 1.10, folds=False)
    k.box((0.014, 0.058, 0.060), (bp[0] + 0.004, BELT_Y, 0.0), brass, bevel=0.006, name="BeltBuckle")
    for pa in (48.0, -52.0):
        pp = _torso_pt(pa, BELT_Y - 0.035, 1.13, folds=False)
        k.box((0.058, 0.090, 0.074), (pp[0], BELT_Y - 0.045, pp[2]), leather, bevel=0.012, rot=(0, -pa, 0), name="BeltPouch")
        k.box((0.064, 0.036, 0.080), (pp[0], BELT_Y - 0.012, pp[2]), leather, bevel=0.008, rot=(0, -pa, 0), name="PouchFlap")
        pb = _torso_pt(pa, BELT_Y - 0.035, 1.31, folds=False)
        k.sphere(0.008, (pb[0], BELT_Y - 0.030, pb[2]), brass, segs=8, rings=5, name="PouchStud")
    # big patch pockets on the skirt
    k.uv_scale = 6.0
    for pa in (62.0, -62.0):
        pk = []
        for y in (0.775, 0.80, 0.86, 0.905, 0.925):
            s = 1.050 if 0.78 < y < 0.92 else 1.01
            pk.append([_torso_pt(pa - 19.0 + 38.0 * i / 6, y, s if 0 < i < 6 else 1.005) for i in range(7)])
        k.loft(pk, canvas, "SkirtPocket", cap_start=False, cap_end=False, closed=False, smooth=60.0)
        fl = []
        for y in (0.895, 0.915, 0.94):
            fl.append([_torso_pt(pa - 21.0 + 42.0 * i / 6, y, 1.075 if y < 0.93 else 1.02) for i in range(7)])
        k.loft(fl, canvas, "PocketFlap", cap_start=False, cap_end=False, closed=False, smooth=60.0)
        ps = _torso_pt(pa, 0.905, 1.09)
        k.sphere(0.009, ps, horn, segs=8, rings=5, name="PocketButton")

    # wool scarf wound twice round the neck inside the hood, one end tucked down the chest
    k.uv_scale = 10.0
    for n, (sy, sr, tilt) in enumerate([(1.468, 0.080, 6.0), (1.498, 0.074, -7.0)]):
        k.torus(sr, 0.021, (0.004, sy, 0.0), wool, rot=(tilt, 0, tilt * 0.6), segs=22, tube=9, name="ScarfWrap")
    tail = []
    for y, w, lift in [(1.47, 0.030, 0.0), (1.42, 0.036, 0.010), (1.35, 0.040, 0.006), (1.28, 0.042, 0.008), (1.225, 0.044, 0.004)]:
        c = _torso_pt(17.0, y, 1.065)
        cx = c[0] + lift
        tail.append([(cx - 0.004, y, c[2] - w), (cx + 0.010, y, c[2] - w * 0.3), (cx + 0.006, y, c[2] + w * 0.4), (cx - 0.006, y, c[2] + w), (cx - 0.014, y, c[2])])
    k.loft(tail, wool, "ScarfEnd", smooth=60.0)
    for fi in range(6):
        c = _torso_pt(17.0, 1.225, 1.065)
        fz = c[2] - 0.036 + fi * 0.0145
        k.tube([(c[0] + 0.002, 1.228, fz), (c[0] + 0.004, 1.196, fz + 0.002 * (fi % 2))], 0.004, wool, segs=4, name="ScarfFringe")

    # rucksack on the back: canvas sack, flap, straps, bedroll across the top and the coiled rope
    k.uv_scale = 7.0
    sack = []
    for y, depth, half in [(1.005, 0.085, 0.118), (1.03, 0.118, 0.136), (1.12, 0.132, 0.142), (1.24, 0.126, 0.138), (1.33, 0.106, 0.128), (1.365, 0.070, 0.110)]:
        bx = _torso_pt(180.0, y, 1.0, folds=False)[0] + 0.012
        ring = []
        for i in range(16):
            a = math.tau * i / 16
            ca, sa = math.cos(a), math.sin(a)
            ca = math.copysign(abs(ca) ** 0.55, ca)
            sa = math.copysign(abs(sa) ** 0.55, sa)
            ring.append((bx - depth * 0.5 + ca * depth * 0.5, y, sa * half))
        sack.append(ring)
    k.loft(sack, pack, "Rucksack", smooth=70.0)
    back_x = _torso_pt(180.0, 1.2, 1.0, folds=False)[0]
    k.box((0.030, 0.150, 0.250), (back_x - 0.128, 1.275, 0.0), pack, bevel=0.012, rot=(0, 0, -8), name="RucksackFlap")
    for sz in (0.062, -0.062):
        k.box((0.010, 0.170, 0.026), (back_x - 0.146, 1.262, sz), leather, bevel=0.004, rot=(0, 0, -8), name="FlapStrap")
        k.box((0.012, 0.030, 0.034), (back_x - 0.142, 1.190, sz), brass, bevel=0.004, name="FlapBuckle")
    k.box((0.050, 0.100, 0.130), (back_x - 0.150, 1.085, 0.0), pack, bevel=0.014, name="RucksackPocket")
    k.box((0.054, 0.036, 0.138), (back_x - 0.152, 1.130, 0.0), pack, bevel=0.008, name="RucksackPocketFlap")
    # shoulder straps: over the shoulder, down the chest and back under the arm
    for sgn in (1.0, -1.0):
        path = [(sgn * 150.0, 1.36), (sgn * 138.0, 1.425), (sgn * 90.0, 1.452), (sgn * 52.0, 1.425), (sgn * 44.0, 1.36), (sgn * 46.0, 1.28), (sgn * 56.0, 1.20), (sgn * 78.0, 1.13), (sgn * 112.0, 1.09), (sgn * 148.0, 1.07)]
        dense = []
        for i in range(len(path) - 1):
            for s in range(3):
                t = s / 3.0
                dense.append((path[i][0] + (path[i + 1][0] - path[i][0]) * t, path[i][1] + (path[i + 1][1] - path[i][1]) * t))
        dense.append(path[-1])
        rings = []
        for (a, y) in dense:
            w = 4.6 if y < 1.40 else 7.5
            lo, hi = (a - w, a + w) if sgn > 0 else (a + w, a - w)
            rings.append([_torso_pt(lo, y, 1.085, False), _torso_pt(hi, y, 1.085, False), _torso_pt(hi, y, 1.045, False), _torso_pt(lo, y, 1.045, False)])
        k.loft(rings, leather, "ShoulderStrap", smooth=30.0)
        sb = _torso_pt(sgn * 46.0, 1.27, 1.10, False)
        k.box((0.012, 0.030, 0.034), sb, brass, bevel=0.004, rot=(0, -sgn * 46.0, 0), name="StrapBuckle")
    # bedroll strapped across the top of the sack
    k.uv_scale = 10.0
    k.cyl(0.058, 0.058, 0.36, (back_x - 0.070, 1.418, 0.0), blanket, segs=16, rot=(90, 0, 0), bevel=0.016, name="Bedroll")
    for i in range(5):
        k.torus(0.0585, 0.0035, (back_x - 0.070, 1.418, -0.150 + i * 0.075), blanket, rot=(90, 0, 0), segs=16, tube=5, name="BedrollFold")
    for sz in (0.105, -0.105):
        k.torus(0.061, 0.0065, (back_x - 0.070, 1.418, sz), leather, rot=(90, 0, 0), segs=16, tube=6, name="BedrollStrap")
    # mountaineering rope coiled on the camera side of the sack
    k.uv_scale = 30.0
    # (a few thick turns: in the game he is about ninety pixels tall, and thin loops ink over to a black blot)
    for i in range(3):
        rr = 0.128 + 0.007 * (i % 2)
        k.torus(rr, 0.0185, (back_x - 0.092 - 0.005 * i, 1.170 + 0.004 * i, 0.150 + 0.030 * i), rope, rot=(90 + 5 * (i - 1), 0, 4 * (i % 2)), segs=26, tube=8, name="RopeCoil")
    k.box((0.030, 0.050, 0.110), (back_x - 0.092, 1.300, 0.175), leather, bevel=0.006, name="RopeStrap")

    # ---------------------------------------------------------------- arms
    for side, z, seed in (("Front", 0.222, 0.8), ("Back", -0.222, 3.3)):
        sgn = 1.0 if z > 0 else -1.0
        arm = k.group("Rig_Arm" + side, (-0.004, 1.385, z * 0.90), parent=torso)
        k.uv_scale = 6.0
        # sloping shoulder: the sleeve head runs into the yoke rather than sitting on it like a ball
        k.sphere(0.070, (-0.004, 1.372, z * 0.90), canvas, scale=(1.04, 0.72, 1.08), segs=16, rings=10, name="Shoulder")
        k.loft(_sleeve([
            (-0.004, 1.400, z * 0.94, 0.056, 0.050, 0.0),
            (-0.005, 1.350, z, 0.067, 0.061, 0.3),
            (-0.006, 1.240, z, 0.066, 0.060, 0.55),
            (-0.008, 1.115, z, 0.062, 0.058, 1.3),
        ], 14, seed), canvas, "UpperArm", smooth=80.0)
        k.sphere(0.061, (-0.008, 1.112, z), canvas, scale=(1.0, 1.0, 0.96), segs=12, rings=8, name="Elbow")
        k.group("Rig_Elbow" + side, (-0.008, 1.115, z), parent=arm)
        # the forearm hangs a little forward of the elbow, as an arm at rest does
        k.loft(_sleeve([
            (-0.008, 1.130, z, 0.061, 0.057, 1.5),
            (0.006, 1.040, z, 0.061, 0.056, 0.9),
            (0.024, 0.950, z, 0.059, 0.055, 1.2),
            (0.036, 0.900, z, 0.055, 0.052, 0.5),
        ], 14, seed + 1.7), canvas, "Forearm", smooth=80.0)
        # gauntlet mitten: flared fur-topped cuff over the sleeve, wrist strap, mitt and separate thumb
        k.uv_scale = 9.0
        k.loft(limb_rings([
            (0.030, 0.952, z, 0.069, 0.064),
            (0.034, 0.915, z, 0.064, 0.059),
            (0.042, 0.872, z, 0.049, 0.043),
            (0.046, 0.852, z, 0.045, 0.037),
            (0.052, 0.815, z, 0.050, 0.035),
            (0.060, 0.772, z, 0.053, 0.033),
            (0.065, 0.735, z, 0.049, 0.030),
            (0.068, 0.708, z, 0.038, 0.025),
            (0.069, 0.693, z, 0.020, 0.014),
        ], 14), mitten, "Mitten", smooth=80.0)
        k.tube([
            (0.086, 0.842, z - sgn * 0.004),
            (0.106, 0.812, z - sgn * 0.010),
            (0.115, 0.778, z - sgn * 0.014),
            (0.114, 0.752, z - sgn * 0.016),
        ], 0.017, mitten, segs=8, radii=[0.0185, 0.0180, 0.0160, 0.0120], name="MittenThumb")
        k.lathe([(0.046, 0.858), (0.051, 0.861), (0.051, 0.877), (0.046, 0.880)], (0.043, 0.0, z), leather, segs=14, name="WristStrap")
        k.box((0.012, 0.022, 0.020), (0.043, 0.869, z + sgn * 0.049), brass, bevel=0.003, name="WristBuckle")
        k.uv_scale = 14.0
        _fur_tube(k, [(0.030 + math.cos(math.tau * i / 24) * 0.066, 0.952, z + math.sin(math.tau * i / 24) * 0.061) for i in range(24)], 0.020, fur, "MittenFur", 0.010, 21 + int(sgn), segs=10, closed=True)
        if side == "Front":
            # ice axe carried in the near hand: ash shaft, leather grip, steel spike, pick and adze
            hx, hy = 0.062, 0.775
            pitch = 66.0
            dx, dy = math.sin(math.radians(pitch)), math.cos(math.radians(pitch))
            k.group("Rig_IcePick", (hx, hy, z), parent="Rig_ElbowFront")
            pz = z + 0.002
            k.uv_scale = 8.0
            k.cyl(0.0145, 0.0165, 0.68, (hx + dx * 0.20, hy + dy * 0.20, pz), ash, segs=10, rot=(0, 0, -pitch), name="PickShaft")
            k.cyl(0.0185, 0.0185, 0.17, (hx + dx * 0.01, hy + dy * 0.01, pz), leather, segs=10, rot=(0, 0, -pitch), bevel=0.004, name="PickGrip")
            k.cyl(0.0, 0.0150, 0.085, (hx - dx * 0.182, hy - dy * 0.182, pz), steel, segs=8, rot=(0, 0, -pitch), name="PickSpike")
            k.cyl(0.0170, 0.0170, 0.030, (hx - dx * 0.135, hy - dy * 0.135, pz), steel, segs=10, rot=(0, 0, -pitch), name="PickFerrule")
            head = (hx + dx * 0.535, hy + dy * 0.535, pz)
            k.box((0.050, 0.044, 0.034), head, steel, bevel=0.006, rot=(0, 0, -pitch), name="PickCollar")
            k.extrude([(-0.015, 0.024), (0.10, 0.026), (0.21, 0.010), (0.295, -0.034), (0.335, -0.090), (0.288, -0.050), (0.205, -0.016), (0.10, -0.006), (-0.015, -0.008)], 0.020, head, steel, bevel=0.004, rot=(0, 0, -pitch), name="PickBlade")
            k.extrude([(0.015, 0.020), (-0.085, 0.016), (-0.115, -0.004), (-0.085, 0.002), (0.015, -0.006)], 0.062, head, steel, bevel=0.004, rot=(0, 0, -pitch), name="PickAdze")

    # ---------------------------------------------------------------- head
    k.group("Rig_Head", (-0.004, 1.49, 0.0), parent=torso)
    k.uv_scale = 5.0
    # neck, jaw and skull are one skin, as on the campus Professor: the same man under the hood
    k.loft([_head_ring(*row) for row in _HEAD], skin, "Head", smooth=80.0)
    nose = []
    for y, base_x, tip_x, w in [(1.667, 0.094, 0.105, 0.010), (1.645, 0.095, 0.112, 0.011), (1.621, 0.096, 0.123, 0.014), (1.606, 0.096, 0.130, 0.018), (1.597, 0.096, 0.124, 0.019), (1.592, 0.096, 0.108, 0.015)]:
        nose.append([(base_x + (tip_x - base_x) * f, y, w * t) for t, f in ((-1.0, 0.0), (-0.62, 0.74), (0.0, 1.0), (0.62, 0.74), (1.0, 0.0))])
    k.loft(nose, skin, "Nose", smooth=80.0, closed=False, cap_start=False, cap_end=False)
    k.sphere(0.03, (0.078, 1.677, 0.0), skin, scale=(0.62, 0.30, 2.1), segs=12, rings=6, name="Brow")
    for sz in (1.0, -1.0):
        ez = 0.036 * sz
        k.sphere(0.0155, (0.090, 1.655, ez), sclera, scale=(0.80, 0.82, 1.24), segs=12, rings=8, name="EyeWhite")
        k.sphere(0.0098, (0.0975, 1.655, ez + 0.004 * sz), iris, scale=(0.65, 1.0, 1.05), segs=10, rings=6, name="Iris")
        k.sphere(0.0062, (0.1005, 1.655, ez + 0.005 * sz), eye, scale=(0.65, 1.0, 1.05), segs=8, rings=5, name="Pupil")
        k.sphere(0.0148, (0.0885, 1.6615, ez), skin, scale=(0.74, 0.44, 1.16), segs=12, rings=6, name="EyeLid")
        k.tube([(0.098, 1.6625, 0.020 * sz), (0.1025, 1.6645, 0.036 * sz), (0.091, 1.6605, 0.056 * sz)], 0.0036, eye, segs=5, name="EyeLash")
        k.sphere(0.012, (0.0875, 1.6445, ez), skin, scale=(0.66, 0.26, 1.08), segs=10, rings=5, name="LowerLid")
        k.tube([(0.102, 1.6765, 0.014 * sz), (0.107, 1.6825, 0.034 * sz), (0.096, 1.6795, 0.056 * sz), (0.082, 1.6745, 0.066 * sz)], 0.0066, brow_hair, segs=6, radii=[0.0064, 0.0066, 0.0054, 0.0034], name="Eyebrow")
    k.sphere(0.022, (0.0965, 1.5760, 0.0), lip, scale=(0.52, 0.25, 1.32), segs=12, rings=5, name="UpperLip")
    k.sphere(0.022, (0.0945, 1.5655, 0.0), lip, scale=(0.52, 0.30, 1.18), segs=12, rings=5, name="LowerLip")
    k.tube([(0.080, 1.5712, -0.036), (0.097, 1.5712, -0.018), (0.1035, 1.5715, 0.0), (0.097, 1.5712, 0.018), (0.080, 1.5712, 0.036)], 0.0042, mouth_line, segs=6, radii=[0.0032, 0.0042, 0.0044, 0.0042, 0.0032], name="MouthLine")
    # his own wire spectacles
    for sz in (1.0, -1.0):
        k.torus(0.0205, 0.0016, (0.1065, 1.655, 0.033 * sz), brass, rot=(0, 0, 90), segs=18, tube=5, name="SpecRim")
        k.cyl(0.0197, 0.0197, 0.0010, (0.1065, 1.655, 0.033 * sz), lens, segs=16, rot=(0, 0, 90), name="SpecLens")
        k.tube([(0.1065, 1.659, 0.054 * sz), (0.060, 1.662, 0.084 * sz), (0.020, 1.662, 0.090 * sz)], 0.0014, brass, segs=5, name="SpecTemple")
    k.tube([(0.1075, 1.66, -0.0125), (0.111, 1.664, 0.0), (0.1075, 1.66, 0.0125)], 0.0015, brass, segs=5, name="SpecBridge")

    # knitted wool helmet under the hood: covers the crown, ears and nape and frames the face
    k.uv_scale = 14.0
    helmet = []
    for y in [1.500, 1.530, 1.565, 1.605, 1.645, 1.685, 1.712, 1.732, 1.752, 1.766, 1.774]:
        # the face opening: wide at the cheeks, closing over the forehead
        if y < 1.70:
            g = 50.0 + 14.0 * min(1.0, (y - 1.50) / 0.10)
        else:
            g = max(0.0, 64.0 * (1.0 - (y - 1.70) / 0.022))
        grow = 1.075 if y < 1.74 else 1.10
        helmet.append([_head_pt(g + (360.0 - 2.0 * g) * i / 24, min(y, 1.742), grow)[:1] + (y,) + _head_pt(g + (360.0 - 2.0 * g) * i / 24, min(y, 1.742), grow)[2:] for i in range(25)])
    k.loft(helmet, cap, "WoolHelmet", cap_start=False, closed=False, smooth=80.0)

    # the hood: canvas outside, blanket lining inside, and a deep fur ruff round the face
    k.uv_scale = 6.0
    hood_ys = [1.440, 1.470, 1.500, 1.522, 1.545, 1.572, 1.600, 1.628, 1.655, 1.678, 1.700, 1.715, 1.730, 1.740, 1.748, 1.759, 1.770, 1.780, 1.790, 1.798, 1.805, 1.810, 1.813]
    for layer, grow, material in (("Hood", 0.0, canvas), ("HoodLining", -0.007, lining)):
        rows = []
        for y in hood_ys:
            g = _hood_gap(y)
            rows.append([_hood_pt(g + (360.0 - 2.0 * g) * i / 32, y, grow) for i in range(33)])
        k.loft(rows, material, layer, cap_start=False, closed=False, smooth=80.0)
    # seam over the crown from brow to nape
    k.tube([_hood_pt(a, y, 0.002) for (a, y) in [(0.0, 1.770), (0.0, 1.790), (0.0, 1.805), (0.0, 1.8125), (180.0, 1.8125), (180.0, 1.805), (180.0, 1.790), (180.0, 1.76), (180.0, 1.68), (180.0, 1.58), (180.0, 1.48)]], 0.0045, canvas, segs=5, name="HoodSeam")
    k.uv_scale = 14.0
    edge_ys = [1.455 + (1.748 - 1.455) * i / 36 for i in range(37)]
    ruff = [_hood_pt(_hood_gap(y), y, 0.004) for y in edge_ys] + [_hood_pt(-_hood_gap(y), y, 0.004) for y in reversed(edge_ys[:-1])]
    ruff = _smooth_path(ruff, 4)
    radii = [0.017 + 0.015 * min(1.0, i / 8.0, (len(ruff) - 1 - i) / 8.0) for i in range(len(ruff))]
    _fur_tube(k, ruff, radii, fur, "HoodRuff", 0.015, 3, segs=12)

    # electric headlamp on a strap over the hood, where the game's lamp beam starts
    k.uv_scale = 8.0
    strap = [_hood_pt(a, 1.757 + 0.011 * math.cos(math.radians(a)), 0.004) for a in range(0, 360, 15)]
    k.tube(strap, 0.007, leather, segs=6, name="LampStrap", closed=True)
    lp = _hood_pt(0.0, 1.770, 0.0)
    k.box((0.020, 0.050, 0.056), (lp[0] + 0.006, 1.768, 0.0), leather, bevel=0.005, name="LampPlate")
    k.cyl(0.030, 0.024, 0.040, (lp[0] + 0.030, 1.770, 0.0), brass, segs=14, rot=(0, 0, 90), bevel=0.004, name="LampHousing")
    k.cyl(0.0255, 0.0255, 0.006, (lp[0] + 0.050, 1.770, 0.0), lamp_glass, segs=14, rot=(0, 0, 90), name="LampLens")
    k.torus(0.0265, 0.004, (lp[0] + 0.050, 1.770, 0.0), brass, rot=(0, 0, 90), segs=14, tube=5, name="LampBezel")
    # v5.8 brass accents: a cooling collar, the carbide water-valve on top, and the strap buckles at the temples
    k.torus(0.0300, 0.0032, (lp[0] + 0.026, 1.770, 0.0), brass, rot=(0, 0, 90), segs=14, tube=4, name="LampCollar")
    k.cyl(0.006, 0.006, 0.020, (lp[0] + 0.030, 1.804, 0.0), brass, segs=6, name="LampValveStem")
    k.cyl(0.011, 0.011, 0.005, (lp[0] + 0.030, 1.815, 0.0), brass, segs=8, name="LampValveWheel")
    for sa in (78.0, -78.0):
        bp2 = _hood_pt(sa, 1.757 + 0.011 * math.cos(math.radians(sa)), 0.010)
        k.box((0.022, 0.020, 0.008), bp2, brass, bevel=0.002, rot=(0, -sa, 0), name="LampStrapBuckle")

    # ---------------------------------------------------------------- belt storm-lantern
    lant = (-0.118, BELT_Y - 0.012, 0.212)
    k.group("Rig_BeltLantern", lant, parent=torso)
    k.uv_scale = 8.0
    lx, lz = lant[0], lant[2] + 0.012
    ly = 0.830
    k.tube([(lx, lant[1] + 0.012, lz - 0.020), (lx, lant[1] - 0.004, lz - 0.006), (lx, lant[1] - 0.030, lz), (lx, ly + 0.085, lz)], 0.0045, brass, segs=5, name="LanternHook")
    k.torus(0.036, 0.0036, (lx, ly + 0.066, lz), brass, rot=(90, 0, 0), segs=14, tube=5, arc=180.0, name="LanternBail")
    k.cyl(0.020, 0.012, 0.022, (lx, ly + 0.070, lz), brass, segs=10, name="LanternVent")
    k.cyl(0.040, 0.022, 0.024, (lx, ly + 0.050, lz), brass, segs=12, bevel=0.003, name="LanternCap")
    k.cyl(0.027, 0.024, 0.074, (lx, ly, lz), flame, segs=12, name="LanternGlass")
    k.cyl(0.040, 0.043, 0.026, (lx, ly - 0.048, lz), brass, segs=12, bevel=0.004, name="LanternFount")
    for gi in range(4):
        ga = math.radians(45.0 + 90.0 * gi)
        k.tube([(lx + math.cos(ga) * 0.036, ly - 0.038, lz + math.sin(ga) * 0.036), (lx + math.cos(ga) * 0.036, ly, lz + math.sin(ga) * 0.036), (lx + math.cos(ga) * 0.030, ly + 0.040, lz + math.sin(ga) * 0.030)], 0.0026, brass, segs=4, name="LanternCage")
    k.torus(0.036, 0.0026, (lx, ly, lz), brass, segs=14, tube=4, name="LanternGuard")

    # ---------------------------------------------------------------- folding field camera on the chest
    cp = _torso_pt(24.0, 1.150, 1.0, folds=False)
    k.group("Rig_FieldCamera", (cp[0] - 0.01, 1.205, cp[2]), parent=torso)
    cx, cy, cz = cp[0] + 0.050, 1.140, cp[2] + 0.010
    k.box((0.060, 0.104, 0.136), (cx, cy, cz), leather, bevel=0.010, rot=(0, -20, 0), name="CameraCase")
    fx, fz = math.cos(math.radians(20.0)), math.sin(math.radians(20.0))
    k.box((0.040, 0.074, 0.092), (cx + fx * 0.046, cy, cz + fz * 0.046), cap, bevel=0.006, rot=(0, -20, 0), name="CameraBellows")
    for bi in range(3):
        k.box((0.004, 0.082, 0.100), (cx + fx * (0.034 + bi * 0.012), cy, cz + fz * (0.034 + bi * 0.012)), leather, bevel=0.001, rot=(0, -20, 0), name="BellowsPleat")
    k.cyl(0.024, 0.021, 0.026, (cx + fx * 0.076, cy, cz + fz * 0.076), brass, segs=12, rot=(0, -20, 90), bevel=0.003, name="CameraLens")
    k.cyl(0.016, 0.016, 0.004, (cx + fx * 0.090, cy, cz + fz * 0.090), lens, segs=12, rot=(0, -20, 90), name="CameraGlass")
    k.cyl(0.008, 0.030, 0.020, (cx + fx * 0.030, cy + 0.074, cz + fz * 0.030 + 0.046), steel, segs=14, rot=(0, -20, 90), name="FlashDish")
    k.cyl(0.004, 0.004, 0.044, (cx + fx * 0.016, cy + 0.058, cz + fz * 0.016 + 0.046), brass, segs=6, name="FlashStem")
    # v5.8 brass accents: lens-board ring, the four case corners and a shutter release
    k.torus(0.0265, 0.0032, (cx + fx * 0.066, cy, cz + fz * 0.066), brass, rot=(0, -20, 90), segs=12, tube=4, name="CameraLensRing")
    rx_, rz_ = -fz, fx      # the case's own sideways axis
    for sy in (-0.046, 0.046):
        for ss in (-0.062, 0.062):
            k.box((0.064, 0.014, 0.014), (cx + rx_ * ss, cy + sy, cz + rz_ * ss), brass, bevel=0.003, rot=(0, -20, 0), name="CameraCorner")
    k.cyl(0.005, 0.005, 0.016, (cx + fx * 0.010 - rx_ * 0.050, cy + 0.058, cz + fz * 0.010 - rz_ * 0.050), brass, segs=6, name="ShutterRelease")
    # its strap round the neck stays on the coat
    k.group("Rig_Torso")
    k.tube([_torso_pt(a, y, 1.05, False) for (a, y) in [(40.0, 1.19), (48.0, 1.30), (66.0, 1.40), (120.0, 1.452), (180.0, 1.44), (240.0, 1.452), (306.0, 1.40), (338.0, 1.30), (6.0, 1.21)]], 0.0055, leather, segs=5, name="CameraStrap")

    return k.finish(out_path)
