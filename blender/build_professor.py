"""
Prof. William Dyer in his 1931 Miskatonic tweed and overcoat (char_professor.glb), built from script.
The Campus Hub and the temperate expeditions.

A belted trench overcoat worn open at the chest over the herringbone tweed jacket, waistcoat,
collar and tie; a wool scarf; flannels and weathered brogues; hands with fingers on wrist joints.
His field gear is on him: the leather satchel slung across the chest, Pickman's Lens (the folding
bellows camera) on its neck strap, and a brass pocket lantern on a belt hook.

Faces game +x. Joint nodes for Godot's procedural animation (scripts/world/actors_3d.gd):
  Rig_Torso > Rig_Head, Rig_CoatFront, Rig_CoatBack, Rig_BeltLantern, Rig_FieldCamera
  Rig_Torso > Rig_ArmFront > Rig_ElbowFront > Rig_HandFront > Rig_IcePick,  Rig_ArmBack > Rig_ElbowBack > Rig_HandBack
  Rig_HipFront > Rig_KneeFront, Rig_HipBack > Rig_KneeBack
"Front" limbs are the ones nearer the camera (game +z).

    blender -b --python blender/build_generated.py -- char_professor
"""

import math

import hero_kit as hk
from hero_kit import HERO_UV, Frame
from northwing_kit import Kit, ellipse, limb_rings, mat, tex_cloth, tex_hair

# Jacket silhouette: height -> (front depth, back depth, half width, centre x)
_JACKET = [
    (0.76, 0.124, 0.124, 0.170, 0.000),
    (0.90, 0.120, 0.124, 0.165, 0.000),
    (1.04, 0.110, 0.106, 0.150, 0.004),
    (1.20, 0.124, 0.110, 0.170, 0.008),
    (1.33, 0.118, 0.112, 0.186, 0.004),
    (1.405, 0.094, 0.100, 0.176, -0.004),
    (1.45, 0.064, 0.074, 0.100, -0.008),
]

# Overcoat silhouette, over the jacket: drawn in by its belt, full in the chest, flaring to a knee-length hem
_COAT = [
    (0.455, 0.196, 0.214, 0.240, -0.008),
    (0.600, 0.184, 0.198, 0.228, -0.006),
    (0.800, 0.164, 0.172, 0.208, -0.002),
    (0.950, 0.144, 0.142, 0.186, 0.000),
    (1.005, 0.136, 0.130, 0.176, 0.002),
    (1.060, 0.138, 0.130, 0.178, 0.004),
    (1.200, 0.148, 0.134, 0.194, 0.008),
    (1.330, 0.142, 0.136, 0.208, 0.004),
    (1.405, 0.116, 0.122, 0.198, -0.004),
    (1.455, 0.084, 0.094, 0.120, -0.008),
]
BELT_Y = 1.005
HEM_Y = 0.455


def _rows(rows, y):
    if y <= rows[0][0]:
        return rows[0][1:]
    for i in range(len(rows) - 1):
        y0, y1 = rows[i][0], rows[i + 1][0]
        if y <= y1:
            t = (y - y0) / (y1 - y0)
            t = t * t * (3 - 2 * t)
            return tuple(rows[i][k] + (rows[i + 1][k] - rows[i][k]) * t for k in range(1, 5))
    return rows[-1][1:]


def _body_pt(rows, power, angle_deg, y, scale, fold=0.0):
    front, back, half_w, cx = _rows(rows, y)
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)
    ca = math.copysign(abs(ca) ** power, ca)
    sa = math.copysign(abs(sa) ** power, sa)
    x = (ca * front if ca > 0 else ca * back) * scale
    z = sa * half_w * scale
    if fold != 0.0:
        r = max(1e-5, math.hypot(x, z))
        x += x / r * fold
        z += z / r * fold
    return (cx + x, y, z)


def _torso_pt(angle_deg, y, scale=1.0):
    """Point on the jacket surface. angle 0 = chest front (+x), 90 = camera side (+z)."""
    return _body_pt(_JACKET, 0.82, angle_deg, y, scale)


def _coat_fold(a, y):
    """How far the overcoat's cloth stands off (metres): long folds falling from the belt, creases above it."""
    d = 0.0
    if y < BELT_Y:
        w = min(1.0, (BELT_Y - y) / 0.30)
        d += 0.013 * w * math.sin(6.0 * a + 1.2 * math.sin(2.0 * a + 0.7) + 0.4)
        d += 0.004 * w * math.sin(13.0 * a + 2.0)
    else:
        w = max(0.0, 1.0 - (y - BELT_Y) / 0.14)
        d += 0.006 * w * math.sin(8.0 * a + 1.4 * math.sin(2.0 * a) + 2.1)
        w = max(0.0, 1.0 - abs(y - 1.26) / 0.10)
        d += 0.004 * w * math.sin((y - 1.2) * 48.0 + 9.0 * abs(math.sin(a)))
    return d


def _coat_pt(angle_deg, y, scale=1.0, folds=True):
    """Point on the overcoat. angle 0 = chest front (+x), 90 = camera side (+z)."""
    return _body_pt(_COAT, 0.84, angle_deg, y, scale, _coat_fold(math.radians(angle_deg), y) if folds else 0.0)


def _gap(y):
    """Half-angle of the open jacket front at height y."""
    if y >= 1.04:
        return 7.0 + (40.0 - 7.0) * min(1.0, (y - 1.04) / 0.40)
    return 7.0 + (17.0 - 7.0) * min(1.0, (1.04 - y) / 0.28)


def _coat_gap(y):
    """Half-angle of the overcoat's open front: closed by the belt, wide lapels above, parted skirt below."""
    if y >= BELT_Y:
        return 3.0 + 47.0 * min(1.0, max(0.0, y - BELT_Y - 0.03) / 0.36) ** 0.85
    return 3.0 + 25.0 * min(1.0, (BELT_Y - y) / 0.50)


# Head and neck as one skin, from inside the collar to the crown.
# height -> (front depth, back depth, half width, centre x, how far the front narrows toward the chin)
_HEAD = [
    (1.440, 0.052, 0.056, 0.057, -0.014, 0.00),
    (1.500, 0.051, 0.056, 0.056, -0.012, 0.00),
    (1.505, 0.054, 0.057, 0.057, -0.008, 0.00),
    (1.521, 0.074, 0.056, 0.057, -0.004, 0.42),
    (1.533, 0.092, 0.060, 0.063, 0.000, 0.46),
    (1.551, 0.103, 0.068, 0.071, 0.000, 0.36),
    (1.575, 0.101, 0.080, 0.076, 0.000, 0.30),
    (1.605, 0.099, 0.092, 0.079, 0.000, 0.22),
    (1.635, 0.098, 0.098, 0.083, 0.000, 0.12),
    (1.665, 0.098, 0.101, 0.080, 0.000, 0.10),
    (1.695, 0.100, 0.102, 0.079, 0.000, 0.08),
    (1.721, 0.094, 0.099, 0.075, 0.000, 0.06),
    (1.741, 0.076, 0.086, 0.064, -0.002, 0.04),
    (1.755, 0.046, 0.058, 0.042, -0.004, 0.00),
    (1.761, 0.016, 0.024, 0.016, -0.006, 0.00),
]


def _head_row(y):
    rows = _HEAD
    if y <= rows[0][0]:
        return rows[0][1:]
    for i in range(len(rows) - 1):
        y0, y1 = rows[i][0], rows[i + 1][0]
        if y <= y1:
            t = (y - y0) / (y1 - y0)
            return tuple(rows[i][k] + (rows[i + 1][k] - rows[i][k]) * t for k in range(1, 6))
    return rows[-1][1:]


def _head_pt(angle_deg, y, scale=1.0):
    """Point on the head. angle 0 = face (+x), 90 = the ear on the camera side (+z)."""
    front, back, half_w, cx, taper = _head_row(y)
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)
    x = (ca * front if ca > 0 else ca * back) * scale
    z = sa * half_w * (1.0 - taper * max(0.0, ca) ** 1.5) * scale
    return (cx + x, y, z)


def _head_ring(y, front, back, half_w, cx, taper, sides=20):
    return [_head_pt(360.0 * i / sides, y) for i in range(sides)]


def build_face(k, skin, lip, mouth_line, sclera, iris, eye, brow_hair, brass, lens, temple_back=True):
    """The head both hero rigs share, so Dyer is the same man in tweed and under the parka hood:
    neck, jaw and skull as one skin, then nose, brow ridge, eyes, lips and spectacles."""
    k.loft([_head_ring(*row) for row in _HEAD], skin, "Head", smooth=80.0)
    # nose: bridge from the brow down to a rounded tip, widening into the nostril wings
    nose = []
    for y, base_x, tip_x, w in [(1.667, 0.094, 0.105, 0.010), (1.645, 0.095, 0.112, 0.011), (1.621, 0.096, 0.123, 0.014), (1.606, 0.096, 0.130, 0.018), (1.597, 0.096, 0.124, 0.019), (1.592, 0.096, 0.108, 0.015)]:
        nose.append([(base_x + (tip_x - base_x) * f, y, w * t) for t, f in ((-1.0, 0.0), (-0.62, 0.74), (0.0, 1.0), (0.62, 0.74), (1.0, 0.0))])
    k.loft(nose, skin, "Nose", smooth=80.0, closed=False, cap_start=False, cap_end=False)
    # the brow ridge over the eyes holds a shadow
    k.sphere(0.03, (0.078, 1.677, 0.0), skin, scale=(0.62, 0.30, 2.1), segs=12, rings=6, name="Brow")
    # eyes: white, dark iris and pupil, with a lid over the top
    for sz in (1.0, -1.0):
        ez = 0.033 * sz
        k.sphere(0.0125, (0.088, 1.655, ez), sclera, scale=(0.72, 0.74, 1.12), segs=8, rings=5, name="EyeWhite")
        k.sphere(0.0066, (0.0955, 1.655, ez), iris, scale=(0.5, 1.0, 1.0), segs=6, rings=4, name="Iris")
        k.sphere(0.0034, (0.0978, 1.655, ez), eye, scale=(0.5, 1.0, 1.0), segs=6, rings=4, name="Pupil")
        k.sphere(0.0138, (0.0865, 1.6595, ez), skin, scale=(0.74, 0.52, 1.10), segs=8, rings=5, name="EyeLid")
        k.sphere(0.012, (0.086, 1.646, ez), skin, scale=(0.66, 0.30, 1.06), segs=8, rings=4, name="LowerLid")
        k.tube([(0.100, 1.6755, 0.016 * sz), (0.104, 1.6805, 0.032 * sz), (0.097, 1.6775, 0.051 * sz)], 0.0036, brow_hair, segs=5, radii=[0.0032, 0.0030, 0.0016], name="Eyebrow")
    # mouth: upper and lower lip with a dark line between
    k.sphere(0.02, (0.094, 1.5745, 0.0), lip, scale=(0.46, 0.20, 1.22), segs=10, rings=5, name="UpperLip")
    k.sphere(0.02, (0.092, 1.5665, 0.0), lip, scale=(0.46, 0.26, 1.05), segs=10, rings=5, name="LowerLip")
    k.box((0.008, 0.0024, 0.044), (0.0985, 1.5708, 0.0), mouth_line, bevel=0.001, segs=1, name="MouthLine")
    # thin wire-framed round spectacles
    for sz in (1.0, -1.0):
        k.torus(0.0205, 0.0016, (0.1065, 1.655, 0.033 * sz), brass, rot=(0, 0, 90), segs=12, tube=4, name="SpecRim")
        k.cyl(0.0197, 0.0197, 0.0010, (0.1065, 1.655, 0.033 * sz), lens, segs=14, rot=(0, 0, 90), name="SpecLens")
        temple = [(0.1065, 1.659, 0.054 * sz), (0.060, 1.662, 0.082 * sz), (0.000, 1.662, 0.088 * sz), (-0.016, 1.643, 0.086 * sz)] if temple_back else [(0.1065, 1.659, 0.054 * sz), (0.060, 1.662, 0.084 * sz), (0.020, 1.662, 0.090 * sz)]
        k.tube(temple, 0.0014, brass, segs=4, name="SpecTemple")
    k.tube([(0.1075, 1.66, -0.0125), (0.111, 1.664, 0.0), (0.1075, 1.66, 0.0125)], 0.0015, brass, segs=4, name="SpecBridge")


def build_hand(k, skin, z, sgn, wrist=(0.006, 0.850), reach=1.0):
    """A hand at rest below the wrist: palm turned to the thigh, four curled fingers with knuckles, a thumb."""
    wx, wy = wrist
    k.loft(limb_rings([
        (wx, wy, z, 0.026, 0.019),
        (wx + 0.002, wy - 0.028, z, 0.030, 0.017),
        (wx + 0.006, wy - 0.060, z, 0.039, 0.016),
        (wx + 0.008, wy - 0.098, z, 0.038, 0.014),
        (wx + 0.008, wy - 0.112, z, 0.030, 0.011),
    ], 10), skin, "Palm", smooth=80.0)
    ky = wy - 0.102
    for fi, (fx, flen) in enumerate([(0.034, 0.060), (0.016, 0.070), (-0.003, 0.066), (-0.020, 0.052)]):
        curl = (0.010 + 0.004 * fi) * reach
        k.tube([
            (wx + fx, ky, z),
            (wx + fx + 0.001, ky - flen * 0.40, z - sgn * curl * 0.30),
            (wx + fx + 0.001, ky - flen * 0.44, z - sgn * curl * 0.36),
            (wx + fx + 0.001, ky - flen * 0.74, z - sgn * curl * 0.95),
            (wx + fx + 0.001, ky - flen * 0.78, z - sgn * curl * 1.05),
            (wx + fx, ky - flen, z - sgn * curl * 1.9),
        ], 0.0085, skin, segs=6, radii=[0.0094, 0.0086, 0.0092, 0.0078, 0.0082, 0.0060], name="Finger")
    k.tube([
        (wx + 0.034, wy - 0.044, z - sgn * 0.004),
        (wx + 0.048, wy - 0.068, z - sgn * 0.012),
        (wx + 0.052, wy - 0.094, z - sgn * 0.018),
        (wx + 0.049, wy - 0.112, z - sgn * 0.022),
    ], 0.011, skin, segs=6, radii=[0.0125, 0.0115, 0.0098, 0.0078], name="Thumb")


def build(out_path, report=False):
    k = Kit()

    tweed = hk.hero_mat("ProfTweed", hk.paint_tweed("prof_tweed", (0.15, 0.105, 0.075), (0.36, 0.275, 0.195)), normal_strength=0.7)
    coat = hk.hero_mat("ProfOvercoat", hk.paint_canvas("prof_overcoat", (0.185, 0.165, 0.120), (0.40, 0.36, 0.265), seed=53), normal_strength=0.55)
    leather = hk.hero_mat("ProfSatchel", hk.paint_leather("prof_satchel", (0.17, 0.090, 0.050), (0.40, 0.235, 0.130), seed=31, scuff=0.8), normal_strength=0.6)
    shoe = hk.hero_mat("ProfOxford", hk.paint_leather("prof_oxford", (0.085, 0.045, 0.030), (0.27, 0.145, 0.085), seed=35, size=512, scuff=1.0), normal_strength=0.45)
    scarf = hk.hero_mat("ProfScarf", hk.paint_knit("prof_scarf", (0.50, 0.44, 0.33), (0.80, 0.74, 0.60), seed=57, stripe=(0.36, 0.10, 0.09)), normal_strength=0.7)
    brass = mat("ProfBrass", rough=0.30, metal=0.9, tex=hk.paint_brass("prof_brass", (0.42, 0.29, 0.12), (0.86, 0.68, 0.32)), normal_strength=0.4)
    vest = mat("ProfWaistcoat", rough=0.86, tex=tex_cloth("prof_vest", (0.085, 0.105, 0.085), (0.19, 0.215, 0.17)))
    shirt = mat("ProfShirt", rough=0.78, tex=tex_cloth("prof_shirt", (0.70, 0.67, 0.60), (0.84, 0.82, 0.76), threads=48))
    tie = mat("ProfTie", rough=0.70, tex=tex_cloth("prof_tie", (0.27, 0.055, 0.065), (0.42, 0.10, 0.10), threads=40))
    flannel = mat("ProfTrousers", rough=0.90, tex=tex_cloth("prof_flannel", (0.115, 0.12, 0.135), (0.235, 0.24, 0.26)))
    hair = mat("ProfHair", rough=0.46, tex=tex_hair("prof_hair", (0.075, 0.048, 0.032), (0.19, 0.13, 0.088)), normal_strength=0.45)
    skin = mat("ProfSkin", rough=0.62, tex=hk.paint_skin("prof_skin", (0.78, 0.58, 0.46)))
    sole = mat("ProfSole", (0.05, 0.04, 0.035), rough=0.7)
    lip = mat("ProfLip", (0.62, 0.40, 0.36), rough=0.6)
    lens = mat("ProfLens", (0.80, 0.88, 0.90), rough=0.06, alpha=0.10)
    eye = mat("ProfEye", (0.03, 0.025, 0.02), rough=0.2)
    sclera = mat("ProfEyeWhite", (0.86, 0.84, 0.80), rough=0.35)
    iris = mat("ProfIris", (0.20, 0.13, 0.075), rough=0.3)
    ear_in = mat("ProfEarHollow", (0.56, 0.38, 0.30), rough=0.7)
    mouth_line = mat("ProfMouthLine", (0.26, 0.13, 0.12), rough=0.7)
    horn = mat("ProfButton", (0.13, 0.09, 0.06), rough=0.4)
    steel = mat("ProfSteel", (0.76, 0.80, 0.84), rough=0.3, metal=0.85)
    ash = mat("ProfAshWood", (0.50, 0.38, 0.24), rough=0.75)
    bellows = mat("ProfBellows", (0.075, 0.065, 0.065), rough=0.85)
    cam_glass = mat("ProfCameraGlass", (0.30, 0.42, 0.50), rough=0.05, metal=0.3)
    flame = mat("ProfLanternFlame", (1.0, 0.80, 0.42), rough=0.2, emission=(1.0, 0.72, 0.30), em_strength=5.0)

    # ---------------------------------------------------------------- pelvis
    k.group("Body")
    k.uv_scale = 5.0
    k.loft([ellipse(0.0, y, 0.0, rx, rz, 12) for (y, rx, rz) in [(0.74, 0.105, 0.150), (0.84, 0.112, 0.158), (0.96, 0.105, 0.150)]], flannel, "Pelvis")

    # ---------------------------------------------------------------- legs
    for side, z in (("Front", 0.088), ("Back", -0.088)):
        hip = k.group("Rig_Hip" + side, (0.0, 0.90, z))
        k.uv_scale = 5.0
        k.loft(limb_rings([
            (0.000, 0.93, z, 0.092, 0.084),
            (0.004, 0.80, z, 0.090, 0.082),
            (0.008, 0.64, z, 0.080, 0.074),
            (0.010, 0.50, z, 0.072, 0.068),
        ], 12), flannel, "Thigh")
        k.sphere(0.070, (0.010, 0.50, z), flannel, scale=(1.03, 1.0, 0.97), segs=10, rings=6, name="Knee")
        k.group("Rig_Knee" + side, (0.010, 0.50, z), parent=hip)
        # the shin breaks once over the instep, as a creased flannel leg does
        k.loft(hk.sleeve([
            (0.010, 0.52, z, 0.071, 0.067, 0.3),
            (0.004, 0.36, z, 0.068, 0.064, 0.5),
            (0.000, 0.20, z, 0.068, 0.064, 0.9),
            (0.006, 0.150, z, 0.075, 0.068, 1.4),
            (0.004, 0.085, z, 0.074, 0.068, 0.6),
        ], 12, 0.4 + z * 9.0, step=0.05), flannel, "Shin", smooth=80.0)
        # turned-up trouser cuff
        k.lathe([(0.074, 0.070), (0.079, 0.074), (0.079, 0.110), (0.074, 0.114)], (0.004, 0.0, z), flannel, segs=14, name="Cuff")
        # weathered wingtip brogue: upper, punched toe cap, laced throat, welt, sole and stacked heel
        k.uv_scale = 3.0
        k.loft([
            ellipse(0.058, 0.022, z, 0.136, 0.050, 16),
            ellipse(0.056, 0.050, z, 0.132, 0.049, 16),
            ellipse(0.040, 0.078, z, 0.106, 0.046, 16),
            ellipse(0.012, 0.100, z, 0.068, 0.042, 16),
            ellipse(0.002, 0.118, z, 0.056, 0.040, 16),
        ], shoe, "Brogue", smooth=80.0)
        k.sphere(0.05, (0.146, 0.040, z), shoe, scale=(1.0, 0.62, 0.92), segs=10, rings=6, name="ToeCap")
        k.tube([(0.118, 0.026, z - 0.047), (0.132, 0.058, z - 0.030), (0.150, 0.070, z), (0.132, 0.058, z + 0.030), (0.118, 0.026, z + 0.047)], 0.0048, sole, segs=5, name="WingtipSeam")
        for li in range(3):
            lx = 0.096 - li * 0.026
            ly = 0.079 + li * 0.012
            k.tube([(lx, ly - 0.006, z - 0.020), (lx + 0.004, ly + 0.004, z), (lx, ly - 0.006, z + 0.020)], 0.0034, sole, segs=4, name="Lace")
        k.loft([ellipse(0.062, 0.014, z, 0.146, 0.057, 16), ellipse(0.062, 0.024, z, 0.146, 0.057, 16)], shoe, "Welt")
        k.loft([ellipse(0.062, 0.0, z, 0.142, 0.054, 16), ellipse(0.062, 0.016, z, 0.142, 0.054, 16)], sole, "Sole")
        k.box((0.075, 0.030, 0.090), (-0.045, 0.015, z), sole, bevel=0.006, segs=1, name="Heel")

    # ---------------------------------------------------------------- torso
    torso = k.group("Rig_Torso", (0.0, 0.92, 0.0))
    k.uv_scale = 5.0
    ys = [0.80, 0.90, 1.00, 1.09, 1.19, 1.29, 1.36, 1.405]
    k.loft([[_torso_pt(a, y, 0.93) for a in range(0, 360, 24)] for y in ys], vest, "Waistcoat", smooth=80.0)

    # shirt front showing in the waistcoat's V, then the tie over it
    bib_ys = [1.17, 1.21, 1.25, 1.29, 1.33, 1.37, 1.41, 1.45]
    bib = []
    for y in bib_ys:
        half = 3.0 + 30.0 * (y - 1.17) / 0.28
        bib.append([_torso_pt(-half + 2 * half * i / 8, y, 0.962) for i in range(9)])
    k.loft(bib, shirt, "ShirtFront", cap_start=False, cap_end=False, closed=False, smooth=80.0)
    tie_ys = [1.085, 1.12, 1.22, 1.32, 1.405]
    tie_w = [0.0, 5.5, 6.5, 5.5, 3.6]
    tie_rings = []
    for y, w in zip(tie_ys, tie_w):
        tie_rings.append([_torso_pt(-w, y, 0.985), _torso_pt(0.0, y, 1.004), _torso_pt(w, y, 0.985), _torso_pt(0.0, y, 0.955)])
    k.loft(tie_rings, tie, "Tie", smooth=30.0)
    k.box((0.030, 0.040, 0.044), (_torso_pt(0, 1.425, 0.99)[0] + 0.004, 1.428, 0.0), tie, bevel=0.010, name="TieKnot")
    for by in (1.04, 1.11):
        p = _torso_pt(0.0, by, 0.94)
        k.sphere(0.010, (p[0] + 0.002, by, 0.0), horn, segs=8, rings=5, name="VestButton")

    # tweed jacket under the overcoat: its fronts and notched lapels show in the coat's open chest
    k.uv_scale = HERO_UV
    jys = [0.96, 1.04, 1.10, 1.18, 1.26, 1.34, 1.40, 1.44]
    for s in (1.0, -1.0):
        front = []
        rings = []
        for y in jys:
            g = _gap(y)
            row = [_torso_pt(s * (g + (112.0 - g) * i / 7), y) for i in range(8)]
            front.append(row if s > 0 else list(reversed(row)))
            if y >= 1.06:
                w = 4.0 + 25.0 * (y - 1.06) / 0.38
                if y > 1.39:
                    w *= 0.62
            else:
                w = 4.0
            ring = [_torso_pt(s * g, y, 1.045), _torso_pt(s * (g + w), y, 1.045), _torso_pt(s * (g + w), y, 0.99), _torso_pt(s * g, y, 0.94)]
            rings.append(ring if s > 0 else list(reversed(ring)))
        k.loft(front, tweed, "Jacket", cap_start=False, cap_end=False, closed=False, smooth=80.0)
        k.loft(rings, tweed, "Lapel", smooth=30.0)
    k.lathe([(0.054, 1.44), (0.064, 1.446), (0.061, 1.492), (0.052, 1.492)], (-0.004, 0.0, 0.0), shirt, segs=16, name="ShirtCollar")
    bp = _torso_pt(42.0, 1.27, 1.03)
    k.box((0.012, 0.012, 0.050), (bp[0], 1.275, bp[2]), shirt, bevel=0.003, rot=(0, -38, 0), segs=1, name="PocketSquare")
    for by in (1.05, 1.12):
        p = _torso_pt(7.0, by, 1.05)
        k.sphere(0.012, (p[0], by, p[2]), horn, scale=(0.6, 1, 1), segs=8, rings=5, name="JacketButton")

    # the overcoat above the belt: a shell with real thickness, open in a deep V over the tweed
    def shell(angles_for, ys, name, inner=0.962):
        rings = []
        for y in ys:
            angs = angles_for(y)
            rings.append([_coat_pt(a, y) for a in angs] + [_coat_pt(a, y, inner) for a in reversed(angs)])
        return k.loft(rings, coat, name, smooth=70.0)

    upper_ys = [0.985, 1.02, 1.06, 1.11, 1.16, 1.21, 1.26, 1.31, 1.36, 1.405, 1.435, 1.455]
    shell(lambda y: [_coat_gap(y) + (360.0 - 2.0 * _coat_gap(y)) * i / 22 for i in range(23)], upper_ys, "Overcoat")
    # broad storm lapels folded back off the open front, and a collar standing at the back of the neck
    for s in (1.0, -1.0):
        rings = []
        for y in [1.05, 1.10, 1.16, 1.22, 1.28, 1.34, 1.385, 1.42, 1.45]:
            g = _coat_gap(y)
            w = 6.0 + 30.0 * min(1.0, (y - 1.05) / 0.30)
            if y > 1.39:
                w *= 0.70  # the notch
            ring = [_coat_pt(s * (g - 1.0), y, 1.012, False), _coat_pt(s * (g + w), y, 1.060, False), _coat_pt(s * (g + w), y, 1.020, False), _coat_pt(s * (g - 1.0), y, 0.975, False)]
            rings.append(ring if s > 0 else list(reversed(ring)))
        k.loft(rings, coat, "CoatLapel", smooth=30.0)
    collar = []
    for (y, sc, lean) in [(1.425, 1.05, 0.0), (1.46, 1.12, -0.004), (1.495, 1.17, -0.010), (1.500, 1.12, -0.010), (1.46, 1.05, -0.004), (1.43, 1.0, 0.0)]:
        collar.append([(p[0] + lean, y, p[2]) for p in [_coat_pt(a, 1.44, sc, False) for a in range(62, 299, 14)]])
    k.loft(collar, coat, "CoatCollar", closed=False, cap_start=False, cap_end=False, smooth=60.0)
    # shoulder straps buttoned at the collar, and the buttons of a double-breasted front
    for sz in (1.0, -1.0):
        k.box((0.046, 0.010, 0.100), (-0.004, 1.418, sz * 0.158), coat, bevel=0.004, rot=(-12.0 * sz, 0, 0), segs=1, name="Epaulette")
        k.sphere(0.010, (-0.004, 1.428, sz * 0.120), horn, scale=(1, 0.6, 1), segs=8, rings=5, name="EpauletteButton")
        for by in (1.07, 1.16):
            p = _coat_pt(sz * (_coat_gap(by) + 9.0 + (by - 1.07) * 60.0), by, 1.055, False)
            k.sphere(0.014, p, horn, scale=(0.6, 1, 1), segs=6, rings=4, rot=(0, -sz * 20.0, 0), name="CoatButton")

    # the belt that draws the coat in, its brass buckle, and the free end hanging from the keeper
    k.uv_scale = 3.0
    belt = []
    for y, sc in [(BELT_Y - 0.026, 1.020), (BELT_Y - 0.022, 1.058), (BELT_Y + 0.022, 1.058), (BELT_Y + 0.026, 1.020)]:
        belt.append([(p[0], y, p[2]) for p in [_coat_pt(a, BELT_Y, sc, False) for a in range(0, 360, 12)]])
    k.loft(belt, coat, "CoatBelt", smooth=50.0)
    bp = _coat_pt(0.0, BELT_Y, 1.085, False)
    k.box((0.012, 0.062, 0.056), (bp[0] + 0.004, BELT_Y, 0.0), brass, bevel=0.005, segs=1, name="BeltBuckle")
    k.loft([[_coat_pt(-13.0, y, 1.085 + lift, False), _coat_pt(-7.0, y, 1.10 + lift, False), _coat_pt(-7.0, y, 1.075 + lift, False), _coat_pt(-13.0, y, 1.06 + lift, False)] for (y, lift) in [(1.00, 0.0), (0.94, 0.012), (0.88, 0.02), (0.83, 0.012)]], coat, "BeltEnd", smooth=30.0)

    # wool scarf: wound once round the neck inside the collar, both ends lying down the chest
    k.uv_scale = 4.0
    k.torus(0.070, 0.022, (-0.002, 1.462, 0.0), scarf, rot=(5.0, 0, -8.0), segs=18, tube=8, name="ScarfWrap")
    for (ang, y_end, seed) in ((15.0, 1.105, 0.0), (-13.0, 1.165, 1.7)):
        tail = []
        for i in range(7):
            y = 1.455 + (y_end - 1.455) * i / 6
            a = ang + 2.0 * math.sin(i * 1.1 + seed)
            lift = 1.050 + 0.012 * math.sin(i * 1.7 + seed)
            w = 5.0 + 2.6 * min(1.0, i / 3.0)
            tail.append([_torso_pt(a - w, y, lift - 0.02), _torso_pt(a - w * 0.3, y, lift + 0.016), _torso_pt(a + w * 0.4, y, lift + 0.010), _torso_pt(a + w, y, lift - 0.02), _torso_pt(a, y, lift - 0.035)])
        k.loft(tail, scarf, "ScarfEnd", smooth=60.0)
        for fi in range(5):
            c = _torso_pt(ang - 4.5 + fi * 2.3, y_end, 1.05)
            k.tube([c, (c[0] + 0.002, y_end - 0.030, c[2] + 0.002 * (fi % 2))], 0.0036, scarf, segs=4, name="ScarfFringe")

    # the leather satchel slung across the chest: strap over the far shoulder, bag on the near hip
    k.uv_scale = 3.0
    strap = [(292.0, 1.445), (318.0, 1.40), (338.0, 1.31), (0.0, 1.215), (24.0, 1.13), (50.0, 1.06), (78.0, 1.02), (100.0, 1.00), (124.0, 1.02), (156.0, 1.10), (188.0, 1.22), (222.0, 1.34), (258.0, 1.425)]
    hk.band(k, lambda a, y, sc: _coat_pt(a, y, sc, False), hk.dense(strap, 2), 2.6, 1.092, 1.062, leather, "SatchelStrap", closed=True)
    sb = Frame(_coat_pt(338.0, 1.31, 1.10, False), 338.0)
    k.box((0.010, 0.034, 0.040), sb.p(0.0, 0.0, 0.0), brass, bevel=0.003, rot=sb.rot(rz=0.0, rx=38.0), segs=1, name="StrapBuckle")
    sf = Frame(_coat_pt(114.0, 0.905, 1.0, False), 114.0)
    k.box((0.064, 0.170, 0.220), sf.p(0.038, -0.010, 0.0), leather, bevel=0.018, rot=sf.rot(), name="Satchel")
    k.box((0.012, 0.104, 0.228), sf.p(0.074, 0.030, 0.0), leather, bevel=0.006, rot=sf.rot(), name="SatchelFlap")
    k.box((0.072, 0.026, 0.226), sf.p(0.038, 0.078, 0.0), leather, bevel=0.010, rot=sf.rot(), name="SatchelLid")
    for sz in (0.062, -0.062):
        k.box((0.010, 0.128, 0.024), sf.p(0.082, 0.008, sz), leather, bevel=0.003, rot=sf.rot(), segs=1, name="SatchelBillet")
        k.box((0.012, 0.026, 0.032), sf.p(0.088, -0.034, sz), brass, bevel=0.003, rot=sf.rot(), segs=1, name="SatchelBuckle")
    k.box((0.026, 0.080, 0.044), sf.p(0.038, 0.044, 0.122), leather, bevel=0.006, rot=sf.rot(), segs=1, name="SatchelLug")
    # a rolled survey chart tucked under the flap
    k.cyl(0.014, 0.014, 0.25, sf.p(0.034, 0.100, 0.0), shirt, segs=8, rot=sf.rot(rx=90.0), name="RolledChart")

    # ---------------------------------------------------------------- overcoat skirt
    # Three panels on their own joints, so the hem swings with the stride instead of the legs
    # walking through it: two fronts that part over the thighs and the back with its fall of folds.
    skirt_ys = [1.000, 0.94, 0.86, 0.76, 0.66, 0.56, 0.49, HEM_Y]
    k.group("Rig_CoatFront", (0.060, 0.985, 0.0), parent=torso)
    k.uv_scale = HERO_UV
    for s in (1.0, -1.0):
        shell(lambda y, s=s: [s * (_coat_gap(y) + (100.0 - _coat_gap(y)) * i / 8) for i in (range(9) if s > 0 else range(8, -1, -1))], skirt_ys, "CoatSkirtFront")
        p = _coat_pt(s * 62.0, 0.86, 1.03, False)
        k.box((0.012, 0.050, 0.130), p, coat, bevel=0.004, rot=(0, -s * 62.0, 0), segs=1, name="CoatPocketFlap")
    k.group("Rig_CoatBack", (-0.060, 0.985, 0.0), parent=torso)
    shell(lambda y: [100.0 + 160.0 * i / 14 for i in range(15)], skirt_ys, "CoatSkirtBack")

    # ---------------------------------------------------------------- arms
    for side, z in (("Front", 0.198), ("Back", -0.198)):
        sgn = 1.0 if z > 0 else -1.0
        k.group("Rig_Torso")
        arm = k.group("Rig_Arm" + side, (-0.004, 1.365, z * 0.93), parent=torso)
        k.uv_scale = HERO_UV
        # sloping shoulder: a flattened cap that runs into the coat instead of a ball on its side
        k.sphere(0.064, (-0.004, 1.354, z * 0.92), coat, scale=(1.02, 0.70, 1.10), segs=12, rings=6, name="Shoulder")
        k.loft(hk.sleeve([
            (-0.004, 1.380, z * 0.96, 0.052, 0.048, 0.0),
            (-0.005, 1.33, z, 0.064, 0.058, 0.3),
            (-0.006, 1.24, z, 0.062, 0.056, 0.5),
            (-0.008, 1.12, z, 0.057, 0.053, 1.2),
        ], 12, 0.8 + sgn), coat, "UpperArm", smooth=80.0)
        k.sphere(0.056, (-0.008, 1.115, z), coat, segs=10, rings=7, name="Elbow")
        elbow = k.group("Rig_Elbow" + side, (-0.008, 1.115, z), parent=arm)
        k.loft(hk.sleeve([
            (-0.008, 1.13, z, 0.056, 0.052, 1.3),
            (-0.003, 1.03, z, 0.055, 0.050, 0.8),
            (0.002, 0.94, z, 0.052, 0.047, 1.0),
            (0.006, 0.885, z, 0.050, 0.046, 0.3),
        ], 12, 2.5 + sgn), coat, "Forearm", smooth=80.0)
        # buttoned cuff strap, then the tweed and shirt cuffs showing below the coat sleeve
        k.lathe([(0.051, 0.895), (0.056, 0.899), (0.056, 0.925), (0.051, 0.929)], (0.005, 0.0, z), coat, segs=12, name="CuffStrap")
        k.sphere(0.009, (-0.046, 0.912, z), horn, scale=(0.6, 1, 1), segs=6, rings=4, name="CuffButton")
        k.lathe([(0.030, 0.862), (0.045, 0.866), (0.045, 0.890), (0.030, 0.894)], (0.006, 0.0, z), tweed, segs=12, name="TweedCuff")
        k.uv_scale = 5.0
        k.lathe([(0.026, 0.838), (0.039, 0.842), (0.039, 0.866), (0.026, 0.870)], (0.006, 0.0, z), shirt, segs=12, name="ShirtCuff")
        # the hand turns on its own wrist joint
        k.group("Rig_Hand" + side, (0.006, 0.850, z), parent=elbow)
        build_hand(k, skin, z, sgn)
        if side == "Front":
            k.group("Rig_IcePick", (0.014, 0.775, z), parent="Rig_HandFront")
            k.uv_scale = 3.0
            hk.ice_axe(k, (0.014, 0.775), 82.0, z + 0.002, ash, leather, steel, length=0.62)

    # ---------------------------------------------------------------- head
    k.group("Rig_Head", (-0.004, 1.49, 0.0), parent=torso)
    k.uv_scale = 5.0
    build_face(k, skin, lip, mouth_line, sclera, iris, eye, hair, brass, lens)
    for sz in (1.0, -1.0):
        # ear: rim, hollow and lobe
        k.sphere(0.030, (-0.006, 1.633, 0.082 * sz), skin, scale=(0.60, 1.0, 0.26), segs=10, rings=6, rot=(0, -14 * sz, -8), name="Ear")
        k.sphere(0.017, (-0.001, 1.635, 0.0868 * sz), ear_in, scale=(0.60, 1.0, 0.16), segs=8, rings=5, rot=(0, -14 * sz, -8), name="EarHollow")
        k.sphere(0.011, (-0.002, 1.605, 0.081 * sz), skin, scale=(0.8, 1.0, 0.5), segs=8, rings=5, name="EarLobe")

    # neat side-parted 1930s hair in layers: short back and sides, a fuller top, and a swept fringe
    k.uv_scale = 14.0
    for piece, ys, start, lift in (("HairSides", [1.598, 1.618, 1.642, 1.668, 1.690], 106.0, 1.040), ("HairTemples", [1.682, 1.700, 1.716, 1.727], 54.0, 1.052)):
        # the hairline runs behind the ear, then forward over it to the temple
        # the lowest row is cut close to the skin, so the hair tapers into the nape instead of ending in a ledge
        rows = [[_head_pt(start + (360.0 - 2 * start) * i / 16, y, 1.006 if (n == 0 and piece == "HairSides") else lift) for i in range(17)] for n, y in enumerate(ys)]
        k.loft(rows, hair, piece, cap_start=False, cap_end=False, closed=False, smooth=80.0)
    top = []
    for y, grow, fwd in [(1.707, 1.060, 0.0), (1.729, 1.085, 0.004), (1.749, 1.11, 0.006), (1.765, 1.10, 0.004), (1.777, 0.80, 0.0), (1.783, 0.40, -0.004)]:
        top.append([(px + fwd, y, pz) for (px, _py, pz) in [_head_pt(a, min(y, 1.735), grow) for a in range(0, 360, 18)]])
    k.loft(top, hair, "HairTop", cap_start=False, smooth=80.0)
    k.sphere(0.066, (0.052, 1.741, -0.014), hair, scale=(0.98, 0.46, 1.16), segs=14, rings=8, rot=(0, 0, -16), name="HairFringe")
    k.sphere(0.040, (0.074, 1.723, 0.030), hair, scale=(0.9, 0.5, 0.9), segs=10, rings=6, rot=(0, 0, -24), name="HairSweep")

    # ---------------------------------------------------------------- brass pocket lantern on its belt hook
    lp = _coat_pt(58.0, BELT_Y, 1.10, False)
    k.group("Rig_BeltLantern", (lp[0], BELT_Y + 0.004, lp[2]), parent=torso)
    k.uv_scale = 4.0
    hk.pocket_lantern(k, (lp[0] + 0.012, BELT_Y, lp[2] + 0.014), brass, flame, size=0.82)

    # ---------------------------------------------------------------- Pickman's Lens on its neck strap
    cf = Frame(_coat_pt(4.0, 1.150, 1.03, False), 4.0)
    k.group("Rig_FieldCamera", cf.p(0.0, 0.050, 0.0), parent=torso)
    k.uv_scale = 4.0
    hk.bellows_camera(k, cf, leather, bellows, brass, steel, cam_glass, scale=0.84)
    # the strap stays on the coat: up from the camera's lugs, over both shoulders and round the collar
    k.group("Rig_Torso")
    k.uv_scale = 3.0
    hk.band(k, lambda a, y, sc: _coat_pt(a, y, sc, False), hk.dense([(22.0, 1.19), (38.0, 1.30), (64.0, 1.405), (120.0, 1.452), (180.0, 1.445), (240.0, 1.452), (296.0, 1.405), (322.0, 1.30), (338.0, 1.19)], 2), 1.7, 1.100, 1.078, leather, "CameraStrap")

    return hk.finish(k, out_path, unshaded=("ProfLanternFlame", "ProfLens"), soft=("ProfSkin", "ProfLip", "ProfEyeWhite"), report=report)
