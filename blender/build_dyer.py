"""
Prof. William Dyer in his 1931 polar parka (char_dyer.glb), built from script.
The Antarctic chapters (I-III and VII).

A heavy fur-trimmed canvas parka belted over windproof trousers, hood up over a knitted helmet,
snow goggles pushed up onto the hood, a knit scarf with a free tail, gauntlet mittens and tall
laced boots in strapped crampons. His field gear is on him: the brass carbide lamp on his brow fed
by a hose from the generator on his chest strap, the ice axe hanging at his hip (and in his hand
when he swings it), a coiled climbing rope, the leather expedition pack with its bedroll, the belt
storm-lantern and Pickman's Lens on its neck strap.

The same man as the campus Professor (build_professor.py): the face comes from the same builder,
so he is recognisably himself under the hood. Faces game +x.

Joint nodes for Godot's procedural animation (scripts/world/actors_3d.gd):
  Rig_Torso > Rig_Head, Rig_ScarfTail, Rig_BeltLantern, Rig_FieldCamera, Rig_IcePickHip
  Rig_Torso > Rig_ArmFront > Rig_ElbowFront > Rig_HandFront > Rig_IcePick,  Rig_ArmBack > Rig_ElbowBack > Rig_HandBack
  Rig_HipFront > Rig_KneeFront, Rig_HipBack > Rig_KneeBack
"Front" limbs are the ones nearer the camera (game +z).

    blender -b --python blender/build_generated.py -- char_dyer
"""

import math

import hero_kit as hk
from build_professor import _head_pt, build_face
from hero_kit import HERO_UV, Frame
from northwing_kit import Kit, ellipse, limb_rings, mat, tex_cloth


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


def build(out_path, report=False):
    k = Kit()

    canvas = hk.hero_mat("DyerParka", hk.paint_canvas("dyer_parka", (0.150, 0.195, 0.135), (0.345, 0.400, 0.290), seed=23, snow=1.0, snow_heights=((1.46, 0.05), (1.81, 0.04), (0.70, 0.03))), normal_strength=0.45)
    fur = hk.hero_mat("DyerFur", hk.paint_fur("dyer_fur", (0.34, 0.245, 0.150), (0.70, 0.57, 0.40), frost=1.0), normal_strength=0.5)
    leather = hk.hero_mat("DyerLeather", hk.paint_leather("dyer_leather", (0.165, 0.095, 0.055), (0.40, 0.26, 0.15), seed=39, scuff=0.8), normal_strength=0.5)
    pack = hk.hero_mat("DyerRucksack", hk.paint_leather("dyer_rucksack", (0.25, 0.170, 0.095), (0.52, 0.39, 0.235), seed=41, scuff=1.0), normal_strength=0.55)
    boot = hk.hero_mat("DyerBoot", hk.paint_leather("dyer_boot", (0.070, 0.040, 0.026), (0.235, 0.135, 0.085), seed=33, size=512, scuff=0.9), normal_strength=0.5)
    mitten = hk.hero_mat("DyerMitten", hk.paint_leather("dyer_mitten", (0.22, 0.130, 0.070), (0.49, 0.33, 0.19), seed=37, size=512, scuff=0.7), normal_strength=0.45)
    wool = hk.hero_mat("DyerScarf", hk.paint_knit("dyer_scarf", (0.30, 0.045, 0.040), (0.56, 0.12, 0.09), seed=27, snow=1.0), normal_strength=0.7)
    cap = hk.hero_mat("DyerWoolCap", hk.paint_knit("dyer_cap", (0.085, 0.09, 0.10), (0.20, 0.21, 0.225), seed=29, size=256), normal_strength=0.8)
    brass = mat("DyerBrass", rough=0.28, metal=0.9, tex=hk.paint_brass("dyer_brass", (0.42, 0.29, 0.12), (0.86, 0.68, 0.32)), normal_strength=0.4)
    lining = mat("DyerHoodLining", rough=0.95, tex=tex_cloth("dyer_lining", (0.26, 0.21, 0.15), (0.46, 0.40, 0.30), seed=25))
    pants = mat("DyerTrousers", rough=0.92, tex=tex_cloth("dyer_trousers", (0.115, 0.13, 0.155), (0.215, 0.23, 0.26), size=256, seed=33, threads=44))
    rope = mat("DyerRope", rough=0.93, tex=tex_cloth("dyer_rope", (0.56, 0.48, 0.33), (0.80, 0.72, 0.54), seed=43, threads=24), normal_strength=0.5)
    blanket = mat("DyerBedroll", rough=0.96, tex=tex_cloth("dyer_bedroll", (0.30, 0.25, 0.20), (0.52, 0.45, 0.38), seed=45, threads=16), normal_strength=0.5)
    skin = mat("DyerSkin", rough=0.62, tex=hk.paint_skin("dyer_skin", (0.80, 0.585, 0.475), seed=99))
    sole = mat("DyerSole", (0.05, 0.045, 0.04), rough=0.8)
    lip = mat("DyerLip", (0.62, 0.40, 0.36), rough=0.6)
    brow_hair = mat("DyerBrow", (0.15, 0.10, 0.07), rough=0.6)
    eye = mat("DyerPupil", (0.03, 0.025, 0.02), rough=0.2)
    sclera = mat("DyerEyeWhite", (0.86, 0.84, 0.80), rough=0.35)
    iris = mat("DyerIris", (0.20, 0.13, 0.075), rough=0.3)
    mouth_line = mat("DyerMouthLine", (0.26, 0.13, 0.12), rough=0.7)
    lens = mat("DyerLens", (0.80, 0.88, 0.90), rough=0.06, alpha=0.10)
    horn = mat("DyerToggle", (0.17, 0.11, 0.07), rough=0.45)
    steel = mat("DyerSteel", (0.78, 0.83, 0.88), rough=0.22, metal=0.9)
    ash = mat("DyerAshWood", (0.50, 0.38, 0.24), rough=0.75)
    rubber = mat("DyerHose", (0.055, 0.05, 0.05), rough=0.6)
    bellows = mat("DyerBellows", (0.075, 0.065, 0.065), rough=0.85)
    smoked = mat("DyerGoggleGlass", (0.10, 0.20, 0.17), rough=0.08, metal=0.4)
    cam_glass = mat("DyerCameraGlass", (0.30, 0.42, 0.50), rough=0.05, metal=0.3)
    flame = mat("DyerLanternFlame", (1.0, 0.80, 0.42), rough=0.2, emission=(1.0, 0.72, 0.30), em_strength=6.0)
    lamp_glass = mat("DyerHeadlampGlass", (0.95, 0.97, 1.0), rough=0.1, emission=(0.92, 0.96, 1.0), em_strength=4.0)

    def on_coat(a, y, sc):
        return _torso_pt(a, y, sc, False)

    # ---------------------------------------------------------------- legs
    k.group("Body")
    k.uv_scale = 6.0
    k.loft([ellipse(0.0, y, 0.0, rx, rz, 12) for (y, rx, rz) in [(0.70, 0.112, 0.160), (0.82, 0.118, 0.166), (0.94, 0.110, 0.156)]], pants, "Seat")
    for side, z, seed in (("Front", 0.092, 0.3), ("Back", -0.092, 2.1)):
        hip = k.group("Rig_Hip" + side, (0.0, 0.90, z))
        k.uv_scale = 6.0
        # windproof trousers: loose in the thigh, creased behind the knee, bloused over the boot top
        k.loft(hk.sleeve([
            (0.000, 0.93, z, 0.098, 0.090, 0.2),
            (0.004, 0.80, z, 0.097, 0.089, 0.5),
            (0.008, 0.64, z, 0.089, 0.082, 0.7),
            (0.010, 0.50, z, 0.082, 0.077, 1.0),
        ], 10, seed, step=0.065), pants, "Thigh", smooth=80.0)
        k.sphere(0.079, (0.012, 0.50, z), pants, scale=(1.04, 1.0, 0.97), segs=8, rings=5, name="Knee")
        k.group("Rig_Knee" + side, (0.010, 0.50, z), parent=hip)
        k.loft(hk.sleeve([
            (0.010, 0.52, z, 0.081, 0.076, 1.0),
            (0.006, 0.44, z, 0.079, 0.074, 0.8),
            (0.004, 0.37, z, 0.084, 0.079, 1.3),
            (0.004, 0.335, z, 0.088, 0.083, 1.2),
            (0.004, 0.305, z, 0.074, 0.070, 0.4),
        ], 12, seed + 0.9, step=0.035), pants, "Shin", smooth=80.0)
        # tall laced boot with a fur cuff, toe cap, welted sole and heel, standing on its crampon
        k.uv_scale = 3.0
        k.loft(limb_rings([
            (0.004, 0.330, z, 0.075, 0.070),
            (0.002, 0.240, z, 0.070, 0.065),
            (0.002, 0.150, z, 0.066, 0.061),
            (0.008, 0.112, z, 0.072, 0.060),
        ], 12), boot, "BootShaft", smooth=80.0)
        k.loft([
            ellipse(0.062, 0.030, z, 0.150, 0.060, 14),
            ellipse(0.060, 0.064, z, 0.146, 0.059, 14),
            ellipse(0.046, 0.094, z, 0.120, 0.057, 14),
            ellipse(0.016, 0.118, z, 0.080, 0.056, 14),
            ellipse(0.006, 0.134, z, 0.070, 0.058, 14),
        ], boot, "BootFoot", smooth=80.0)
        k.sphere(0.058, (0.158, 0.054, z), boot, scale=(1.0, 0.66, 0.96), segs=8, rings=5, name="BootToe")
        k.loft([ellipse(0.066, 0.006, z, 0.160, 0.066, 14), ellipse(0.066, 0.032, z, 0.160, 0.066, 14)], sole, "BootSole")
        k.box((0.088, 0.034, 0.112), (-0.050, 0.023, z), sole, bevel=0.006, segs=1, name="BootHeel")
        for li in range(4):
            ly = 0.152 + li * 0.046
            lx = 0.070 - li * 0.0012
            k.tube([(lx - 0.006, ly, z - 0.030), (lx + 0.003, ly + 0.008, z), (lx - 0.006, ly, z + 0.030)], 0.0042, leather, segs=4, name="BootLace")
        # crampon: a steel frame under the sole with ten points, two of them raking forward, strapped over the boot
        k.tube([(0.066 + math.cos(math.tau * i / 12) * 0.162, 0.016, z + math.sin(math.tau * i / 12) * 0.068) for i in range(12)], 0.0062, steel, segs=3, closed=True, name="CramponFrame")
        for (px, pz) in ((0.170, 0.046), (0.170, -0.046), (0.070, 0.066), (0.070, -0.066), (-0.030, 0.058), (-0.030, -0.058), (-0.082, 0.030), (-0.082, -0.030)):
            k.cyl(0.0, 0.010, 0.022, (px, 0.011, z + pz), steel, segs=4, name="CramponPoint")
        for pz in (0.022, -0.022):
            k.cyl(0.0, 0.010, 0.050, (0.243, 0.012, z + pz), steel, segs=4, rot=(0, 0, 68.0), name="CramponFrontPoint")
        k.tube([(0.120, 0.018, z - 0.066), (0.118, 0.070, z - 0.050), (0.116, 0.092, z), (0.118, 0.070, z + 0.050), (0.120, 0.018, z + 0.066)], 0.0068, leather, segs=4, name="CramponToeStrap")
        k.tube([(-0.030, 0.018, z - 0.062), (0.000, 0.090, z - 0.062), (0.050, 0.124, z - 0.040), (0.066, 0.128, z), (0.050, 0.124, z + 0.040), (0.000, 0.090, z + 0.062), (-0.030, 0.018, z + 0.062)], 0.0068, leather, segs=4, name="CramponAnkleStrap")
        k.torus(0.011, 0.003, (0.068, 0.130, z), brass, rot=(0, 0, 60.0), segs=6, tube=3, name="CramponRing")
        k.uv_scale = HERO_UV * 4.0
        hk.fur_tube(k, [(0.004 + math.cos(math.tau * i / 14) * 0.078, 0.336, z + math.sin(math.tau * i / 14) * 0.073) for i in range(14)], 0.023, fur, "BootFur", 0.011, 11 + int(z * 100), segs=6, closed=True)

    # ---------------------------------------------------------------- torso
    torso = k.group("Rig_Torso", (0.0, 0.92, 0.0))
    k.uv_scale = HERO_UV
    # the pleated skirt needs more points round it than the bloused body above the belt
    skirt_ys = [0.690, 0.705, 0.745, 0.800, 0.860, 0.915, 0.955, 0.985, 1.000]
    k.loft([[_torso_pt(a, y) for a in (i * 7.5 for i in range(48))] for y in skirt_ys], canvas, "ParkaSkirt", cap_end=False, smooth=80.0)
    body_ys = [1.000, 1.022, 1.05, 1.085, 1.12, 1.155, 1.19, 1.23, 1.27, 1.31, 1.35, 1.39, 1.425, 1.445, 1.465]
    k.loft([[_torso_pt(a, y) for a in range(0, 360, 12)] for y in body_ys], canvas, "Parka", cap_start=False, smooth=80.0)
    # the hem is turned up and trimmed, so the skirt ends in a thick edge instead of a knife line
    k.uv_scale = HERO_UV * 4.0
    hk.fur_tube(k, [_torso_pt(a, 0.700, 1.012) for a in range(0, 360, 12)], 0.018, fur, "HemFur", 0.011, 5, segs=6, closed=True)
    k.uv_scale = HERO_UV

    # shoulder yoke: a second layer of canvas over the shoulders, its edge standing off the coat
    yoke = []
    for n, y in enumerate([1.262, 1.275, 1.31, 1.39, 1.455]):
        ring = []
        for i in range(36):
            a = 10.0 * i
            wave = 0.016 * math.sin(math.radians(a) * 4.0 + 0.6) if n < 2 else 0.0
            sc = 1.050 if n == 1 else (1.030 if n == 0 else 1.045 - 0.012 * (n - 2) / 2.0)
            ring.append(_torso_pt(a, y + wave, sc, folds=False))
        yoke.append(ring)
    k.loft(yoke, canvas, "Yoke", cap_start=False, cap_end=False, smooth=80.0)

    # storm placket down the front with horn toggles and leather loops
    placket = []
    for y in [0.705 + 0.0725 * i for i in range(11)]:
        placket.append([_torso_pt(-6.0, y, 1.035), _torso_pt(0.0, y, 1.062), _torso_pt(6.0, y, 1.035), _torso_pt(0.0, y, 1.0)])
    k.loft(placket, canvas, "Placket", smooth=30.0)
    for ty in (0.80, 0.90, 1.09, 1.20, 1.31, 1.40):
        p = _torso_pt(0.0, ty, 1.07)
        k.cyl(0.0085, 0.0085, 0.044, (p[0] + 0.004, ty, 0.0), horn, segs=6, rot=(90, 0, 0), name="Toggle")
        k.tube([_torso_pt(13.0, ty, 1.045), (p[0] + 0.008, ty + 0.004, 0.012), (p[0] + 0.008, ty - 0.004, 0.012), _torso_pt(13.0, ty - 0.008, 1.045)], 0.0032, leather, segs=3, name="ToggleLoop")

    # leather belt drawing the parka in, with a brass buckle, a pouch and the frog the ice axe hangs in
    k.uv_scale = 3.0
    belt = []
    for y, sc in [(BELT_Y - 0.024, 1.035), (BELT_Y - 0.020, 1.075), (BELT_Y + 0.020, 1.075), (BELT_Y + 0.024, 1.035)]:
        belt.append([(p[0], y, p[2]) for p in [_torso_pt(a, BELT_Y, sc, folds=False) for a in range(0, 360, 12)]])
    k.loft(belt, leather, "Belt", smooth=50.0)
    bp = _torso_pt(0.0, BELT_Y, 1.10, folds=False)
    k.box((0.014, 0.058, 0.060), (bp[0] + 0.004, BELT_Y, 0.0), brass, bevel=0.006, segs=1, name="BeltBuckle")
    pf = Frame(_torso_pt(-52.0, BELT_Y - 0.040, 1.06, folds=False), -52.0)
    k.box((0.058, 0.090, 0.074), pf.p(0.026, -0.005, 0.0), leather, bevel=0.012, rot=pf.rot(), segs=1, name="BeltPouch")
    k.box((0.064, 0.036, 0.080), pf.p(0.028, 0.028, 0.0), leather, bevel=0.008, rot=pf.rot(), segs=1, name="PouchFlap")
    k.sphere(0.008, pf.p(0.062, 0.012, 0.0), brass, segs=6, rings=4, name="PouchStud")
    # big patch pockets on the skirt
    k.uv_scale = HERO_UV
    for pa in (62.0, -62.0):
        pk = []
        for y in (0.775, 0.80, 0.86, 0.905, 0.925):
            sc = 1.050 if 0.78 < y < 0.92 else 1.01
            pk.append([_torso_pt(pa - 19.0 + 38.0 * i / 6, y, sc if 0 < i < 6 else 1.005) for i in range(7)])
        k.loft(pk, canvas, "SkirtPocket", cap_start=False, cap_end=False, closed=False, smooth=60.0)
        fl = []
        for y in (0.895, 0.915, 0.94):
            fl.append([_torso_pt(pa - 21.0 + 42.0 * i / 6, y, 1.075 if y < 0.93 else 1.02) for i in range(7)])
        k.loft(fl, canvas, "PocketFlap", cap_start=False, cap_end=False, closed=False, smooth=60.0)
        k.sphere(0.009, _torso_pt(pa, 0.905, 1.09), horn, segs=6, rings=4, name="PocketButton")

    # knit scarf wound twice round the neck inside the hood
    k.uv_scale = 5.0
    for (sy, sr, tilt) in [(1.468, 0.080, 6.0), (1.498, 0.074, -7.0)]:
        k.torus(sr, 0.021, (0.004, sy, 0.0), wool, rot=(tilt, 0, tilt * 0.6), segs=12, tube=6, name="ScarfWrap")

    # leather expedition pack on the back: sack, flap with two billets, side pocket, shoulder straps
    k.uv_scale = 4.0
    sack = []
    for y, depth, half in [(1.005, 0.085, 0.118), (1.03, 0.118, 0.136), (1.12, 0.132, 0.142), (1.24, 0.126, 0.138), (1.33, 0.106, 0.128), (1.365, 0.070, 0.110)]:
        bx = _torso_pt(180.0, y, 1.0, folds=False)[0] + 0.012
        ring = []
        for i in range(14):
            a = math.tau * i / 14
            ca, sa = math.cos(a), math.sin(a)
            ca = math.copysign(abs(ca) ** 0.55, ca)
            sa = math.copysign(abs(sa) ** 0.55, sa)
            ring.append((bx - depth * 0.5 + ca * depth * 0.5, y, sa * half))
        sack.append(ring)
    k.loft(sack, pack, "Rucksack", smooth=70.0)
    back_x = _torso_pt(180.0, 1.2, 1.0, folds=False)[0]
    k.box((0.030, 0.150, 0.250), (back_x - 0.128, 1.275, 0.0), pack, bevel=0.012, rot=(0, 0, -8), segs=1, name="RucksackFlap")
    for sz in (0.062, -0.062):
        k.box((0.010, 0.170, 0.026), (back_x - 0.146, 1.262, sz), leather, bevel=0.004, rot=(0, 0, -8), segs=1, name="FlapStrap")
        k.box((0.012, 0.030, 0.034), (back_x - 0.142, 1.190, sz), brass, bevel=0.004, segs=1, name="FlapBuckle")
    k.box((0.050, 0.100, 0.130), (back_x - 0.150, 1.085, 0.0), pack, bevel=0.014, segs=1, name="RucksackPocket")
    k.box((0.054, 0.036, 0.138), (back_x - 0.152, 1.130, 0.0), pack, bevel=0.008, segs=1, name="RucksackPocketFlap")
    # shoulder straps: over the shoulder, down the chest and back under the arm
    for sgn in (1.0, -1.0):
        path = [(sgn * 150.0, 1.36), (sgn * 138.0, 1.425), (sgn * 90.0, 1.452), (sgn * 52.0, 1.425), (sgn * 44.0, 1.36), (sgn * 46.0, 1.28), (sgn * 56.0, 1.20), (sgn * 78.0, 1.13), (sgn * 112.0, 1.09), (sgn * 148.0, 1.07)]
        rings = []
        for (a, y) in hk.dense(path, 2):
            w = 4.6 if y < 1.40 else 7.5
            lo, hi = (a - w, a + w) if sgn > 0 else (a + w, a - w)
            rings.append([on_coat(lo, y, 1.085), on_coat(hi, y, 1.085), on_coat(hi, y, 1.045), on_coat(lo, y, 1.045)])
        k.loft(rings, leather, "ShoulderStrap", smooth=30.0)
    k.box((0.012, 0.030, 0.034), on_coat(-46.0, 1.27, 1.10), brass, bevel=0.004, rot=(0, 46.0, 0), segs=1, name="StrapBuckle")
    # bedroll strapped across the top of the pack
    k.uv_scale = 10.0
    k.cyl(0.058, 0.058, 0.36, (back_x - 0.070, 1.418, 0.0), blanket, segs=12, rot=(90, 0, 0), bevel=0.016, name="Bedroll")
    for sz in (0.105, -0.105):
        k.torus(0.061, 0.0065, (back_x - 0.070, 1.418, sz), leather, rot=(90, 0, 0), segs=12, tube=4, name="BedrollStrap")
    # climbing rope coiled and lashed to the camera side of the pack
    # (a few thick turns: in the game he is about ninety pixels tall, and thin loops ink over to a black blot)
    k.uv_scale = 30.0
    for i in range(3):
        rr = 0.086 + 0.006 * (i % 2)
        k.torus(rr, 0.0175, (back_x - 0.086 - 0.004 * i, 1.165 + 0.004 * i, 0.150 + 0.027 * i), rope, rot=(90 + 5 * (i - 1), 0, 4 * (i % 2)), segs=14, tube=5, name="RopeCoil")
    k.box((0.026, 0.050, 0.100), (back_x - 0.086, 1.252, 0.178), leather, bevel=0.006, segs=1, name="RopeStrap")
    k.box((0.026, 0.050, 0.100), (back_x - 0.086, 1.078, 0.178), leather, bevel=0.006, segs=1, name="RopeStrap")

    # carbide generator on the camera-side chest strap: brass water-and-carbide canister with its
    # valve wheel, feeding the lamp on his brow through a rubber hose
    k.uv_scale = 4.0
    gf = Frame(on_coat(46.0, 1.295, 1.085), 46.0)
    k.cyl(0.028, 0.028, 0.082, gf.p(0.028, 0.0, 0.0), brass, segs=10, bevel=0.005, name="CarbideGenerator")
    k.cyl(0.030, 0.030, 0.010, gf.p(0.028, 0.012, 0.0), brass, segs=10, name="GeneratorBand")
    k.cyl(0.012, 0.016, 0.018, gf.p(0.028, 0.050, 0.0), brass, segs=8, name="GeneratorCap")
    k.torus(0.014, 0.003, gf.p(0.028, 0.064, 0.0), steel, segs=8, tube=4, name="GeneratorValve")
    k.box((0.012, 0.050, 0.040), gf.p(0.004, 0.0, 0.0), leather, bevel=0.003, rot=gf.rot(), segs=1, name="GeneratorCradle")

    # ---------------------------------------------------------------- knit scarf tail, free to blow about
    tp = _torso_pt(15.0, 1.462, 1.05)
    k.group("Rig_ScarfTail", tp, parent=torso)
    k.uv_scale = 5.0
    tail = []
    for y, w, lift in [(1.47, 0.030, 0.0), (1.42, 0.036, 0.010), (1.35, 0.040, 0.006), (1.28, 0.042, 0.010), (1.215, 0.045, 0.006)]:
        c = _torso_pt(15.0, y, 1.065)
        cx = c[0] + lift
        tail.append([(cx - 0.004, y, c[2] - w), (cx + 0.010, y, c[2] - w * 0.3), (cx + 0.006, y, c[2] + w * 0.4), (cx - 0.006, y, c[2] + w), (cx - 0.014, y, c[2])])
    k.loft(tail, wool, "ScarfEnd", smooth=60.0)
    for fi in range(6):
        c = _torso_pt(15.0, 1.215, 1.065)
        fz = c[2] - 0.038 + fi * 0.0152
        k.tube([(c[0] + 0.002, 1.218, fz), (c[0] + 0.004, 1.184, fz + 0.002 * (fi % 2))], 0.004, wool, segs=4, name="ScarfFringe")

    # ---------------------------------------------------------------- arms
    for side, z, seed in (("Front", 0.222, 0.8), ("Back", -0.222, 3.3)):
        sgn = 1.0 if z > 0 else -1.0
        arm = k.group("Rig_Arm" + side, (-0.004, 1.385, z * 0.90), parent=torso)
        k.uv_scale = HERO_UV
        # sloping shoulder: the sleeve head runs into the yoke rather than sitting on it like a ball
        k.sphere(0.070, (-0.004, 1.372, z * 0.90), canvas, scale=(1.04, 0.72, 1.08), segs=10, rings=6, name="Shoulder")
        k.loft(hk.sleeve([
            (-0.004, 1.400, z * 0.94, 0.056, 0.050, 0.0),
            (-0.005, 1.350, z, 0.067, 0.061, 0.3),
            (-0.006, 1.240, z, 0.066, 0.060, 0.55),
            (-0.008, 1.115, z, 0.062, 0.058, 1.3),
        ], 12, seed, step=0.042), canvas, "UpperArm", smooth=80.0)
        k.sphere(0.061, (-0.008, 1.112, z), canvas, scale=(1.0, 1.0, 0.96), segs=8, rings=5, name="Elbow")
        elbow = k.group("Rig_Elbow" + side, (-0.008, 1.115, z), parent=arm)
        # the forearm hangs a little forward of the elbow, as an arm at rest does
        k.loft(hk.sleeve([
            (-0.008, 1.130, z, 0.061, 0.057, 1.5),
            (0.006, 1.040, z, 0.061, 0.056, 0.9),
            (0.024, 0.950, z, 0.059, 0.055, 1.2),
            (0.036, 0.900, z, 0.055, 0.052, 0.5),
        ], 12, seed + 1.7, step=0.042), canvas, "Forearm", smooth=80.0)
        # gauntlet: a flared fur-topped cuff over the sleeve, closed by a strap at the wrist
        k.uv_scale = 3.0
        k.loft(limb_rings([
            (0.030, 0.952, z, 0.069, 0.064),
            (0.034, 0.915, z, 0.064, 0.059),
            (0.042, 0.872, z, 0.049, 0.043),
            (0.045, 0.856, z, 0.046, 0.039),
        ], 12), mitten, "Gauntlet", smooth=80.0, cap_end=False)
        k.lathe([(0.046, 0.858), (0.051, 0.861), (0.051, 0.877), (0.046, 0.880)], (0.043, 0.0, z), leather, segs=12, name="WristStrap")
        k.box((0.012, 0.022, 0.020), (0.043, 0.869, z + sgn * 0.049), brass, bevel=0.003, segs=1, name="WristBuckle")
        k.uv_scale = HERO_UV * 4.0
        hk.fur_tube(k, [(0.030 + math.cos(math.tau * i / 14) * 0.066, 0.952, z + math.sin(math.tau * i / 14) * 0.061) for i in range(14)], 0.020, fur, "MittenFur", 0.010, 21 + int(sgn), segs=6, closed=True)
        # the insulated mitt itself turns on the wrist: quilted back, separate thumb
        k.group("Rig_Hand" + side, (0.045, 0.860, z), parent=elbow)
        k.uv_scale = 3.0
        k.loft(limb_rings([
            (0.045, 0.866, z, 0.044, 0.036),
            (0.046, 0.852, z, 0.045, 0.037),
            (0.052, 0.815, z, 0.050, 0.035),
            (0.060, 0.772, z, 0.053, 0.033),
            (0.065, 0.735, z, 0.049, 0.030),
            (0.068, 0.708, z, 0.038, 0.025),
            (0.069, 0.693, z, 0.020, 0.014),
        ], 12), mitten, "Mitten", smooth=80.0)
        k.tube([
            (0.086, 0.842, z - sgn * 0.004),
            (0.106, 0.812, z - sgn * 0.010),
            (0.115, 0.778, z - sgn * 0.014),
            (0.114, 0.752, z - sgn * 0.016),
        ], 0.017, mitten, segs=7, radii=[0.0185, 0.0180, 0.0160, 0.0120], name="MittenThumb")
        for qi in range(3):
            qy = 0.812 - qi * 0.036
            qx = 0.053 + qi * 0.006
            k.tube([(qx - 0.030, qy, z + sgn * 0.030), (qx, qy - 0.004, z + sgn * 0.0372), (qx + 0.032, qy, z + sgn * 0.028)], 0.0038, mitten, segs=4, name="MittenQuilt")
        if side == "Front":
            # the ice axe as he swings it: in the near hand only while it is in use
            k.group("Rig_IcePick", (0.062, 0.775, z), parent="Rig_HandFront")
            hk.ice_axe(k, (0.062, 0.775), 66.0, z + 0.002, ash, leather, steel)

    # ---------------------------------------------------------------- the ice axe at rest, hung from the belt
    # It hangs head-up in a leather frog on the camera-side hip, pick turned back, spike trailing behind him.
    k.group("Rig_IcePickHip", (-0.070, BELT_Y, 0.205), parent=torso)
    k.uv_scale = 3.0
    hip_pitch = 13.0
    hip_len = 0.54
    hip_grip = (-0.066 - math.sin(math.radians(hip_pitch)) * (hip_len - 0.205), 1.012 - math.cos(math.radians(hip_pitch)) * (hip_len - 0.205))
    hk.ice_axe(k, hip_grip, hip_pitch, 0.212, ash, leather, steel, length=hip_len, flip=True, head=0.74, loop=False, bevel=0.0)
    k.box((0.060, 0.074, 0.014), (-0.074, BELT_Y - 0.030, 0.203), leather, bevel=0.004, segs=1, rot=(0, 0, -hip_pitch), name="AxeFrog")
    k.tube([(-0.086, BELT_Y - 0.060, 0.196), (-0.090, BELT_Y - 0.056, 0.232), (-0.070, BELT_Y - 0.052, 0.236), (-0.062, BELT_Y - 0.056, 0.196)], 0.0052, leather, segs=4, name="AxeFrogLoop")
    k.sphere(0.007, (-0.074, BELT_Y - 0.012, 0.212), brass, segs=6, rings=4, name="AxeFrogStud")

    # ---------------------------------------------------------------- head
    k.group("Rig_Head", (-0.004, 1.49, 0.0), parent=torso)
    k.uv_scale = 5.0
    # neck, jaw and skull are one skin, as on the campus Professor: the same man under the hood
    build_face(k, skin, lip, mouth_line, sclera, iris, eye, brow_hair, brass, lens, temple_back=False)

    # knitted wool helmet under the hood: covers the crown, ears and nape and frames the face
    k.uv_scale = 14.0
    helmet = []
    for y in [1.500, 1.540, 1.590, 1.645, 1.690, 1.716, 1.738, 1.756, 1.768, 1.774]:
        # the face opening: wide at the cheeks, closing over the forehead
        if y < 1.70:
            g = 50.0 + 14.0 * min(1.0, (y - 1.50) / 0.10)
        else:
            g = max(0.0, 64.0 * (1.0 - (y - 1.70) / 0.022))
        grow = 1.075 if y < 1.74 else 1.10
        helmet.append([_head_pt(g + (360.0 - 2.0 * g) * i / 14, min(y, 1.742), grow)[:1] + (y,) + _head_pt(g + (360.0 - 2.0 * g) * i / 14, min(y, 1.742), grow)[2:] for i in range(15)])
    k.loft(helmet, cap, "WoolHelmet", cap_start=False, closed=False, smooth=80.0)

    # the hood: canvas outside, blanket lining inside, and a deep fur ruff round the face
    k.uv_scale = HERO_UV
    hood_ys = [1.440, 1.480, 1.525, 1.575, 1.628, 1.675, 1.712, 1.740, 1.762, 1.780, 1.796, 1.807, 1.813]
    for layer, grow, material, cols, ys in (("Hood", 0.0, canvas, 20, hood_ys), ("HoodLining", -0.007, lining, 14, hood_ys[::2])):
        rows = []
        for y in ys:
            g = _hood_gap(y)
            rows.append([_hood_pt(g + (360.0 - 2.0 * g) * i / cols, y, grow) for i in range(cols + 1)])
        k.loft(rows, material, layer, cap_start=False, closed=False, smooth=80.0)
    k.uv_scale = HERO_UV * 4.0
    edge_ys = [1.455 + (1.748 - 1.455) * i / 16 for i in range(17)]
    ruff = [_hood_pt(_hood_gap(y), y, 0.004) for y in edge_ys] + [_hood_pt(-_hood_gap(y), y, 0.004) for y in reversed(edge_ys[:-1])]
    ruff = hk.smooth_path(ruff, 3)
    radii = [0.017 + 0.014 * min(1.0, i / 5.0, (len(ruff) - 1 - i) / 5.0) for i in range(len(ruff))]
    hk.fur_tube(k, ruff, radii, fur, "HoodRuff", 0.015, 3, segs=7)

    # brass carbide lamp on his brow, where the game's lamp beam starts: reflector, burner glass,
    # striker wheel, and the hose that runs back over the hood and down to the generator
    k.uv_scale = 4.0
    k.tube([_hood_pt(a, 1.757 + 0.011 * math.cos(math.radians(a)), 0.004) for a in range(0, 360, 30)], 0.007, leather, segs=4, name="LampStrap", closed=True)
    lp = _hood_pt(0.0, 1.770, 0.0)
    k.box((0.020, 0.050, 0.056), (lp[0] + 0.006, 1.768, 0.0), leather, bevel=0.005, segs=1, name="LampPlate")
    k.cyl(0.030, 0.021, 0.040, (lp[0] + 0.030, 1.770, 0.0), brass, segs=12, rot=(0, 0, -90), bevel=0.004, name="LampHousing")
    k.cyl(0.0255, 0.0255, 0.006, (lp[0] + 0.050, 1.770, 0.0), lamp_glass, segs=12, rot=(0, 0, 90), name="LampLens")
    k.torus(0.0265, 0.004, (lp[0] + 0.050, 1.770, 0.0), brass, rot=(0, 0, 90), segs=12, tube=4, name="LampBezel")
    k.cyl(0.007, 0.007, 0.012, (lp[0] + 0.030, 1.800, 0.014), steel, segs=6, rot=(90, 0, 0), name="LampStriker")
    k.group("Rig_Torso")
    hose = [(lp[0] + 0.016, 1.792, 0.018)] + [_hood_pt(a, y, 0.010) for (a, y) in [(38.0, 1.782), (72.0, 1.750), (100.0, 1.690), (112.0, 1.600), (108.0, 1.520)]] + [on_coat(78.0, 1.452, 1.10), on_coat(56.0, 1.410, 1.12), gf.p(0.028, 0.070, 0.0)]
    k.tube(hk.smooth_path(hk.dense(hose, 2), 2), 0.0062, rubber, segs=5, name="LampHose")

    # snow goggles pushed up onto the hood above the lamp: leather cups, brass rims, smoked glass
    k.group("Rig_Head")
    tilt = 58.0  # degrees the lenses look up from straight ahead
    ux, uy = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
    for sz in (0.037, -0.037):
        gc = (0.020, 1.816, sz)
        k.cyl(0.027, 0.024, 0.022, gc, leather, segs=10, rot=(0, 0, tilt - 90.0), name="GoggleCup")
        k.torus(0.0245, 0.0034, (gc[0] + ux * 0.012, gc[1] + uy * 0.012, sz), brass, rot=(0, 0, tilt + 90.0), segs=10, tube=3, name="GoggleRim")
        k.cyl(0.0215, 0.0215, 0.004, (gc[0] + ux * 0.012, gc[1] + uy * 0.012, sz), smoked, segs=10, rot=(0, 0, tilt - 90.0), name="GoggleGlass")
    k.box((0.012, 0.012, 0.030), (0.022, 1.820, 0.0), leather, bevel=0.003, segs=1, rot=(0, 0, tilt), name="GoggleBridge")
    k.tube([_hood_pt(a, 1.770 + 0.034 * math.cos(math.radians(a)), 0.005) for a in range(30, 331, 25)], 0.0075, leather, segs=5, name="GoggleStrap")

    # ---------------------------------------------------------------- belt storm-lantern
    lp2 = on_coat(118.0, BELT_Y, 1.10)
    k.group("Rig_BeltLantern", (lp2[0], BELT_Y - 0.012, lp2[2]), parent=torso)
    k.uv_scale = 4.0
    hk.pocket_lantern(k, (lp2[0] - 0.050, BELT_Y - 0.012, lp2[2] + 0.004), brass, flame)

    # ---------------------------------------------------------------- Pickman's Lens on the chest
    cf = Frame(on_coat(22.0, 1.130, 1.05), 22.0)
    k.group("Rig_FieldCamera", cf.p(0.0, 0.050, 0.0), parent=torso)
    k.uv_scale = 4.0
    hk.bellows_camera(k, cf, leather, bellows, brass, steel, cam_glass, scale=0.84)
    # its strap round the neck stays on the coat
    k.group("Rig_Torso")
    k.uv_scale = 3.0
    hk.band(k, on_coat, hk.dense([(36.0, 1.17), (46.0, 1.30), (66.0, 1.40), (120.0, 1.452), (180.0, 1.44), (240.0, 1.452), (306.0, 1.40), (338.0, 1.30), (10.0, 1.185)], 2), 1.6, 1.105, 1.085, leather, "CameraStrap")

    return hk.finish(k, out_path, unshaded=("DyerLanternFlame", "DyerHeadlampGlass", "DyerLens"), soft=("DyerSkin", "DyerLip", "DyerEyeWhite"), report=report)
