"""
1931 Miskatonic History Professor hero rig (char_professor.glb), built from script.

Faces game +x. Joint nodes for Godot's procedural animation:
  Rig_Torso > Rig_Head, Rig_ArmFront > Rig_ElbowFront > Rig_IcePick, Rig_ArmBack > Rig_ElbowBack
  Rig_HipFront > Rig_KneeFront, Rig_HipBack > Rig_KneeBack
"Front" limbs are the ones nearer the camera (game +z).
"""

import math

from northwing_kit import Kit, ellipse, limb_rings, mat, tex_cloth, tex_hair, tex_leather, tex_tweed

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


def _profile(y):
    rows = _JACKET
    if y <= rows[0][0]:
        return rows[0][1:]
    for i in range(len(rows) - 1):
        y0, y1 = rows[i][0], rows[i + 1][0]
        if y <= y1:
            t = (y - y0) / (y1 - y0)
            t = t * t * (3 - 2 * t)
            return tuple(rows[i][k] + (rows[i + 1][k] - rows[i][k]) * t for k in range(1, 5))
    return rows[-1][1:]


def _torso_pt(angle_deg, y, scale=1.0):
    """Point on the jacket surface. angle 0 = chest front (+x), 90 = camera side (+z)."""
    front, back, half_w, cx = _profile(y)
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)
    ca = math.copysign(abs(ca) ** 0.82, ca)
    sa = math.copysign(abs(sa) ** 0.82, sa)
    x = cx + (ca * front if ca > 0 else ca * back) * scale
    return (x, y, sa * half_w * scale)


def _gap(y):
    """Half-angle of the open jacket front at height y."""
    if y >= 1.04:
        return 7.0 + (40.0 - 7.0) * min(1.0, (y - 1.04) / 0.40)
    return 7.0 + (17.0 - 7.0) * min(1.0, (1.04 - y) / 0.28)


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


def build(out_path):
    k = Kit()

    tweed = mat("ProfTweed", rough=0.92, tex=tex_tweed("prof_tweed", (0.17, 0.125, 0.095), (0.33, 0.265, 0.20), size=512), normal_strength=0.65)
    vest = mat("ProfWaistcoat", rough=0.86, tex=tex_cloth("prof_vest", (0.105, 0.125, 0.10), (0.19, 0.215, 0.17), size=256, threads=20))
    shirt = mat("ProfShirt", rough=0.78, tex=tex_cloth("prof_shirt", (0.70, 0.67, 0.60), (0.84, 0.82, 0.76), threads=36))
    tie = mat("ProfTie", rough=0.70, tex=tex_cloth("prof_tie", (0.27, 0.055, 0.065), (0.42, 0.10, 0.10), threads=28))
    flannel = mat("ProfTrousers", rough=0.90, tex=tex_cloth("prof_flannel", (0.135, 0.14, 0.155), (0.235, 0.24, 0.26), size=256, threads=20))
    shoe = mat("ProfOxford", rough=0.52, tex=tex_leather("prof_oxford", (0.13, 0.065, 0.04), (0.27, 0.14, 0.085)), normal_strength=0.35)
    sole = mat("ProfSole", (0.042, 0.032, 0.026), rough=0.95)
    leather = mat("ProfSatchel", rough=0.62, tex=tex_leather("prof_satchel", (0.20, 0.115, 0.065), (0.36, 0.22, 0.125)))
    skin = mat("ProfSkin", (0.62, 0.43, 0.34), rough=0.78)
    lip = mat("ProfLip", (0.38, 0.19, 0.17), rough=0.68)
    brow_hair = mat("ProfBrow", (0.04, 0.025, 0.018), rough=0.78)
    hair = mat("ProfHair", rough=0.56, tex=tex_hair("prof_hair", (0.095, 0.062, 0.042), (0.19, 0.13, 0.088)), normal_strength=0.45)
    brass = mat("ProfBrass", (0.84, 0.67, 0.32), rough=0.26, metal=0.9)
    lens = mat("ProfLens", (0.80, 0.88, 0.90), rough=0.06, alpha=0.08)
    eye = mat("ProfEye", (0.012, 0.010, 0.010), rough=0.18)
    sclera = mat("ProfEyeWhite", (0.96, 0.95, 0.92), rough=0.30)
    iris = mat("ProfIris", (0.06, 0.038, 0.022), rough=0.24)
    ear_in = mat("ProfEarHollow", (0.44, 0.28, 0.22), rough=0.74)
    mouth_line = mat("ProfMouthLine", (0.09, 0.032, 0.030), rough=0.70)
    horn = mat("ProfButton", (0.16, 0.11, 0.07), rough=0.4)
    steel = mat("ProfSteel", (0.76, 0.80, 0.84), rough=0.3, metal=0.85)

    # ---------------------------------------------------------------- pelvis
    k.group("Body")
    k.uv_scale = 5.0
    k.loft([ellipse(0.0, y, 0.0, rx, rz, 14) for (y, rx, rz) in [(0.74, 0.105, 0.150), (0.84, 0.112, 0.158), (0.96, 0.105, 0.150)]], flannel, "Pelvis")
    k.lathe([(0.118, 0.905), (0.122, 0.915), (0.122, 0.945), (0.118, 0.955)], (0.0, 0.0, 0.0), leather, segs=18, name="Belt")

    # ---------------------------------------------------------------- legs
    for side, z in (("Front", 0.088), ("Back", -0.088)):
        hip = k.group("Rig_Hip" + side, (0.0, 0.90, z))
        k.uv_scale = 5.0
        k.loft(limb_rings([
            (0.000, 0.93, z, 0.092, 0.084),
            (0.004, 0.80, z, 0.090, 0.082),
            (0.008, 0.64, z, 0.080, 0.074),
            (0.010, 0.50, z, 0.072, 0.068),
        ], 12), flannel, "Thigh", cap_start=False, cap_end=False, smooth=80.0)
        k.sphere(0.065, (0.010, 0.50, z), flannel, scale=(1.03, 1.0, 0.97), segs=12, rings=8, name="Knee")
        k.group("Rig_Knee" + side, (0.010, 0.50, z), parent=hip)
        k.loft(limb_rings([
            (0.010, 0.505, z, 0.072, 0.068),
            (0.004, 0.36, z, 0.068, 0.064),
            (0.000, 0.20, z, 0.068, 0.064),
            (0.004, 0.085, z, 0.074, 0.068),
        ], 12), flannel, "Shin", cap_start=False, cap_end=False, smooth=80.0)
        # turned-up trouser cuff
        k.lathe([(0.074, 0.070), (0.079, 0.074), (0.079, 0.110), (0.074, 0.114)], (0.004, 0.0, z), flannel, segs=14, name="Cuff")
        # leather oxford: upper, toe cap, flush rounded sole and tucked heel (no flat protruding plate)
        k.uv_scale = 9.0
        k.loft([
            ellipse(0.058, 0.018, z, 0.136, 0.050, 16),
            ellipse(0.056, 0.048, z, 0.132, 0.049, 16),
            ellipse(0.040, 0.078, z, 0.106, 0.046, 16),
            ellipse(0.012, 0.100, z, 0.068, 0.042, 16),
            ellipse(0.002, 0.118, z, 0.056, 0.040, 16),
        ], shoe, "Oxford", smooth=80.0)
        k.sphere(0.05, (0.146, 0.040, z), shoe, scale=(1.0, 0.62, 0.92), segs=12, rings=8, name="ToeCap")
        k.loft([ellipse(0.058, 0.0, z, 0.130, 0.047, 16), ellipse(0.058, 0.020, z, 0.132, 0.048, 16)], sole, "Sole", smooth=60.0)
        k.loft([ellipse(-0.030, 0.0, z, 0.040, 0.042, 12), ellipse(-0.030, 0.020, z, 0.041, 0.043, 12)], sole, "Heel", smooth=60.0)

    # ---------------------------------------------------------------- torso
    torso = k.group("Rig_Torso", (0.0, 0.92, 0.0))
    k.uv_scale = 5.0
    ys = [0.80, 0.86, 0.92, 0.98, 1.04, 1.09, 1.14, 1.19, 1.24, 1.29, 1.34, 1.38, 1.405]
    k.loft([[_torso_pt(a, y, 0.93) for a in range(0, 360, 20)] for y in ys], vest, "Waistcoat", smooth=80.0)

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
    for by in (0.90, 0.97, 1.04, 1.11):
        p = _torso_pt(0.0, by, 0.94)
        k.sphere(0.010, (p[0] + 0.002, by, 0.0), horn, segs=8, rings=5, name="VestButton")

    # tweed jacket, open at the front
    jys = [0.76, 0.84, 0.92, 1.00, 1.04, 1.10, 1.18, 1.26, 1.34, 1.40, 1.44]
    jacket = []
    for y in jys:
        g = _gap(y)
        jacket.append([_torso_pt(g + (360.0 - 2 * g) * i / 22, y) for i in range(23)])
    k.loft(jacket, tweed, "Jacket", cap_start=False, cap_end=False, closed=False, smooth=80.0)
    # facing strip gives the open front edge real thickness, widening into notched lapels
    for s in (1.0, -1.0):
        rings = []
        for y in jys:
            g = _gap(y)
            if y >= 1.06:
                w = 4.0 + 25.0 * (y - 1.06) / 0.38
                if y > 1.39:
                    w *= 0.62
            else:
                w = 4.0
            rings.append([_torso_pt(s * g, y, 1.045), _torso_pt(s * (g + w), y, 1.045), _torso_pt(s * (g + w), y, 0.99), _torso_pt(s * g, y, 0.94)])
        if s < 0:
            rings = [list(reversed(r)) for r in rings]
        k.loft(rings, tweed, "Lapel", smooth=30.0)
    # jacket collar neatly enclosing the back of the neck, with shirt collar tucked completely inside
    k.lathe([(0.068, 1.428), (0.084, 1.438), (0.082, 1.484), (0.064, 1.492)], (-0.012, 0.0, 0.0), tweed, segs=22, rot=(0, -60, 0), arc=240.0, name="JacketCollar")
    k.lathe([(0.048, 1.436), (0.056, 1.442), (0.055, 1.476), (0.046, 1.476)], (-0.004, 0.0, 0.0), shirt, segs=18, name="ShirtCollar")
    # flap pockets, breast pocket with folded square, and two horn buttons
    for sz in (1.0, -1.0):
        p = _torso_pt(90.0 * sz, 0.93, 1.0)
        k.box((0.120, 0.042, 0.014), (p[0] + 0.02, 0.93, p[2] + 0.004 * sz), tweed, bevel=0.005, name="PocketFlap")
    bp = _torso_pt(48.0, 1.27, 1.03)
    k.box((0.012, 0.012, 0.060), (bp[0], 1.275, bp[2]), shirt, bevel=0.003, rot=(0, -42, 0), name="PocketSquare")
    for by in (0.98, 1.05):
        p = _torso_pt(7.0, by, 1.05)
        k.sphere(0.013, (p[0], by, p[2]), horn, scale=(0.6, 1, 1), segs=8, rings=5, name="JacketButton")
    # cross-body leather satchel resting on the back hip
    k.uv_scale = 6.0
    strap = [_torso_pt(a, 1.40 - 0.50 * i / 10, 1.06) for i, a in enumerate([160, 175, 190, 205, 220, 235, 248, 258, 265, 270, 272])]
    strap += [_torso_pt(a, 0.92 + 0.48 * i / 8, 1.06) for i, a in enumerate([300, 330, 0, 30, 60, 90, 115, 135, 150])]
    k.tube(strap, 0.011, leather, segs=6, name="SatchelStrap", closed=True)
    k.box((0.22, 0.19, 0.070), (-0.015, 0.86, -0.200), leather, bevel=0.022, name="Satchel")
    k.box((0.23, 0.10, 0.012), (-0.015, 0.915, -0.238), leather, bevel=0.005, name="SatchelFlap")
    k.box((0.030, 0.040, 0.012), (-0.015, 0.865, -0.244), brass, bevel=0.004, name="SatchelBuckle")

    # ---------------------------------------------------------------- arms
    for side, z in (("Front", 0.190), ("Back", -0.190)):
        sgn = 1.0 if z > 0 else -1.0
        arm = k.group("Rig_Arm" + side, (-0.004, 1.365, z * 0.93), parent=torso)
        k.uv_scale = 5.0
        # sloping shoulder: a flattened cap that runs into the jacket instead of a ball on its side
        k.sphere(0.060, (-0.004, 1.352, z * 0.92), tweed, scale=(1.02, 0.70, 1.10), segs=14, rings=9, name="Shoulder")
        k.loft(limb_rings([
            (-0.004, 1.375, z * 0.96, 0.048, 0.044),
            (-0.005, 1.33, z, 0.059, 0.054),
            (-0.006, 1.24, z, 0.057, 0.052),
            (-0.008, 1.12, z, 0.052, 0.049),
        ], 12), tweed, "UpperArm")
        k.sphere(0.051, (-0.008, 1.115, z), tweed, segs=10, rings=7, name="Elbow")
        k.group("Rig_Elbow" + side, (-0.008, 1.115, z), parent=arm)
        k.loft(limb_rings([
            (-0.008, 1.13, z, 0.051, 0.048),
            (-0.003, 1.03, z, 0.050, 0.046),
            (0.002, 0.94, z, 0.046, 0.042),
            (0.006, 0.865, z, 0.042, 0.039),
        ], 12), tweed, "Forearm")
        k.sphere(0.034, (-0.050, 1.10, z), leather, scale=(0.35, 1.5, 1.05), segs=10, rings=6, name="ElbowPatch")
        k.lathe([(0.035, 0.838), (0.041, 0.842), (0.041, 0.868), (0.035, 0.872)], (0.006, 0.0, z), shirt, segs=12, name="ShirtCuff")
        for bi in range(2):
            k.sphere(0.008, (-0.036, 0.895 + bi * 0.028, z), horn, segs=6, rings=4, name="SleeveButton")
        # hand at rest: wrist, palm turned to the thigh, four loosely curled fingers and a thumb
        k.loft(limb_rings([
            (0.006, 0.850, z, 0.026, 0.019),
            (0.008, 0.822, z, 0.030, 0.017),
            (0.012, 0.790, z, 0.039, 0.016),
            (0.014, 0.752, z, 0.038, 0.014),
            (0.014, 0.738, z, 0.030, 0.011),
        ], 10), skin, "Palm", smooth=80.0)
        for fi, (fx, flen) in enumerate([(0.040, 0.060), (0.022, 0.070), (0.003, 0.066), (-0.014, 0.052)]):
            curl = 0.010 + 0.004 * fi
            k.tube([
                (fx, 0.748, z),
                (fx + 0.001, 0.748 - flen * 0.42, z - sgn * curl * 0.35),
                (fx + 0.001, 0.748 - flen * 0.78, z - sgn * curl),
                (fx, 0.748 - flen, z - sgn * curl * 1.9),
            ], 0.0085, skin, segs=6, radii=[0.0092, 0.0086, 0.0076, 0.0062], name="Finger")
        k.tube([
            (0.040, 0.806, z - sgn * 0.004),
            (0.054, 0.782, z - sgn * 0.012),
            (0.058, 0.756, z - sgn * 0.018),
            (0.055, 0.738, z - sgn * 0.022),
        ], 0.011, skin, segs=6, radii=[0.0125, 0.0115, 0.0098, 0.0078], name="Thumb")
        if side == "Front":
            k.group("Rig_IcePick", (0.014, 0.775, z), parent="Rig_ElbowFront")
            k.cyl(0.014, 0.012, 0.56, (0.16, 0.775, z), leather, segs=8, rot=(0, 0, -82), name="PickShaft")
            k.extrude([(-0.02, -0.11), (0.02, -0.10), (0.03, 0.0), (0.012, 0.16), (-0.012, 0.16), (-0.03, 0.0)], 0.02, (0.42, 0.79, z), steel, bevel=0.004, rot=(0, 0, 8), name="PickHead")

    # ---------------------------------------------------------------- head
    k.group("Rig_Head", (-0.004, 1.49, 0.0), parent=torso)
    k.uv_scale = 5.0
    # neck, jaw and skull are one skin: a short neck seated in the collar that widens under the jaw
    k.loft([_head_ring(*row) for row in _HEAD], skin, "Head", smooth=80.0)

    # nose: bridge from the brow down to a rounded tip, widening into the nostril wings
    nose = []
    for y, base_x, tip_x, w in [(1.667, 0.094, 0.105, 0.010), (1.645, 0.095, 0.112, 0.011), (1.621, 0.096, 0.123, 0.014), (1.606, 0.096, 0.130, 0.018), (1.597, 0.096, 0.124, 0.019), (1.592, 0.096, 0.108, 0.015)]:
        nose.append([(base_x + (tip_x - base_x) * f, y, w * t) for t, f in ((-1.0, 0.0), (-0.62, 0.74), (0.0, 1.0), (0.62, 0.74), (1.0, 0.0))])
    k.loft(nose, skin, "Nose", smooth=80.0, closed=False, cap_start=False, cap_end=False)
    # brow ridge over the eyes, cheekbones and chin give the face planes for light to catch
    k.sphere(0.03, (0.078, 1.677, 0.0), skin, scale=(0.62, 0.30, 2.1), segs=12, rings=6, name="Brow")
    # eyes: white, dark iris and pupil, with a crisp upper lash and sculpted lids
    for sz in (1.0, -1.0):
        ez = 0.036 * sz
        k.sphere(0.0155, (0.090, 1.655, ez), sclera, scale=(0.80, 0.82, 1.24), segs=12, rings=8, name="EyeWhite")
        k.sphere(0.0098, (0.0975, 1.655, ez + 0.004 * sz), iris, scale=(0.65, 1.0, 1.05), segs=10, rings=6, name="Iris")
        k.sphere(0.0062, (0.1005, 1.655, ez + 0.005 * sz), eye, scale=(0.65, 1.0, 1.05), segs=8, rings=5, name="Pupil")
        k.sphere(0.0148, (0.0885, 1.6615, ez), skin, scale=(0.74, 0.44, 1.16), segs=12, rings=6, name="EyeLid")
        k.tube([(0.098, 1.6625, 0.020 * sz), (0.1025, 1.6645, 0.036 * sz), (0.091, 1.6605, 0.056 * sz)], 0.0036, eye, segs=5, name="EyeLash")
        k.sphere(0.012, (0.0875, 1.6445, ez), skin, scale=(0.66, 0.26, 1.08), segs=10, rings=5, name="LowerLid")
        k.tube([(0.102, 1.6765, 0.014 * sz), (0.107, 1.6825, 0.034 * sz), (0.096, 1.6795, 0.056 * sz), (0.082, 1.6745, 0.066 * sz)], 0.0066, brow_hair, segs=6, radii=[0.0064, 0.0066, 0.0054, 0.0034], name="Eyebrow")
        # ear: rim, hollow and lobe
        k.sphere(0.030, (-0.006, 1.633, 0.082 * sz), skin, scale=(0.60, 1.0, 0.26), segs=12, rings=7, rot=(0, -14 * sz, -8), name="Ear")
        k.sphere(0.017, (-0.001, 1.635, 0.0868 * sz), ear_in, scale=(0.60, 1.0, 0.16), segs=8, rings=5, rot=(0, -14 * sz, -8), name="EarHollow")
        k.sphere(0.011, (-0.002, 1.605, 0.081 * sz), skin, scale=(0.8, 1.0, 0.5), segs=8, rings=5, name="EarLobe")
    # mouth: upper and lower lip with a crisp curved dark line wrapping cleanly to the profile corner
    k.sphere(0.022, (0.0965, 1.5760, 0.0), lip, scale=(0.52, 0.25, 1.32), segs=12, rings=5, name="UpperLip")
    k.sphere(0.022, (0.0945, 1.5655, 0.0), lip, scale=(0.52, 0.30, 1.18), segs=12, rings=5, name="LowerLip")
    k.tube([(0.080, 1.5712, -0.036), (0.097, 1.5712, -0.018), (0.1035, 1.5715, 0.0), (0.097, 1.5712, 0.018), (0.080, 1.5712, 0.036)], 0.0042, mouth_line, segs=6, radii=[0.0032, 0.0042, 0.0044, 0.0042, 0.0032], name="MouthLine")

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
    # thin wire-framed round spectacles with temples hooked over the ears
    for sz in (1.0, -1.0):
        k.torus(0.0205, 0.0016, (0.1065, 1.655, 0.033 * sz), brass, rot=(0, 0, 90), segs=18, tube=5, name="SpecRim")
        k.cyl(0.0197, 0.0197, 0.0010, (0.1065, 1.655, 0.033 * sz), lens, segs=16, rot=(0, 0, 90), name="SpecLens")
        k.tube([(0.1065, 1.659, 0.054 * sz), (0.060, 1.662, 0.082 * sz), (0.000, 1.662, 0.088 * sz), (-0.016, 1.643, 0.086 * sz)], 0.0014, brass, segs=5, name="SpecTemple")
    k.tube([(0.1075, 1.66, -0.0125), (0.111, 1.664, 0.0), (0.1075, 1.66, 0.0125)], 0.0015, brass, segs=5, name="SpecBridge")

    return k.finish(out_path)
