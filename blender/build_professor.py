"""
1931 Miskatonic History Professor hero rig (char_professor.glb), built from script.

Faces game +x. Joint nodes for Godot's procedural animation:
  Rig_Torso > Rig_Head, Rig_ArmFront > Rig_ElbowFront > Rig_IcePick, Rig_ArmBack > Rig_ElbowBack
  Rig_HipFront > Rig_KneeFront, Rig_HipBack > Rig_KneeBack
"Front" limbs are the ones nearer the camera (game +z).
"""

import math

from northwing_kit import Kit, ellipse, limb_rings, mat, tex_cloth, tex_leather, tex_tweed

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


def build(out_path):
    k = Kit()

    tweed = mat("ProfTweed", rough=0.92, tex=tex_tweed("prof_tweed", (0.17, 0.125, 0.095), (0.33, 0.265, 0.20)), normal_strength=0.8)
    vest = mat("ProfWaistcoat", rough=0.86, tex=tex_cloth("prof_vest", (0.105, 0.125, 0.10), (0.19, 0.215, 0.17)))
    shirt = mat("ProfShirt", rough=0.78, tex=tex_cloth("prof_shirt", (0.70, 0.67, 0.60), (0.84, 0.82, 0.76), threads=48))
    tie = mat("ProfTie", rough=0.70, tex=tex_cloth("prof_tie", (0.27, 0.055, 0.065), (0.42, 0.10, 0.10), threads=40))
    flannel = mat("ProfTrousers", rough=0.90, tex=tex_cloth("prof_flannel", (0.135, 0.14, 0.155), (0.235, 0.24, 0.26)))
    shoe = mat("ProfOxford", rough=0.36, tex=tex_leather("prof_oxford", (0.13, 0.065, 0.04), (0.27, 0.14, 0.085)), normal_strength=0.35)
    sole = mat("ProfSole", (0.05, 0.04, 0.035), rough=0.7)
    leather = mat("ProfSatchel", rough=0.55, tex=tex_leather("prof_satchel", (0.20, 0.115, 0.065), (0.36, 0.22, 0.125)))
    skin = mat("ProfSkin", (0.74, 0.55, 0.44), rough=0.62)
    lip = mat("ProfLip", (0.62, 0.40, 0.36), rough=0.6)
    hair = mat("ProfHair", (0.17, 0.11, 0.075), rough=0.48)
    brass = mat("ProfBrass", (0.84, 0.67, 0.32), rough=0.26, metal=0.9)
    lens = mat("ProfLens", (0.72, 0.80, 0.84), rough=0.08, metal=0.3)
    eye = mat("ProfEye", (0.10, 0.075, 0.06), rough=0.25)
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
        ], 12), flannel, "Thigh")
        k.sphere(0.070, (0.010, 0.50, z), flannel, scale=(1.03, 1.0, 0.97), segs=12, rings=8, name="Knee")
        k.group("Rig_Knee" + side, (0.010, 0.50, z), parent=hip)
        k.loft(limb_rings([
            (0.010, 0.52, z, 0.071, 0.067),
            (0.004, 0.36, z, 0.068, 0.064),
            (0.000, 0.20, z, 0.068, 0.064),
            (0.004, 0.085, z, 0.074, 0.068),
        ], 12), flannel, "Shin")
        # turned-up trouser cuff
        k.lathe([(0.074, 0.070), (0.079, 0.074), (0.079, 0.110), (0.074, 0.114)], (0.004, 0.0, z), flannel, segs=14, name="Cuff")
        # leather oxford: upper, toe cap, welted sole and stacked heel
        k.uv_scale = 9.0
        k.loft([
            ellipse(0.058, 0.022, z, 0.136, 0.050, 16),
            ellipse(0.056, 0.050, z, 0.132, 0.049, 16),
            ellipse(0.040, 0.078, z, 0.106, 0.046, 16),
            ellipse(0.012, 0.100, z, 0.068, 0.042, 16),
            ellipse(0.002, 0.118, z, 0.056, 0.040, 16),
        ], shoe, "Oxford", smooth=80.0)
        k.sphere(0.05, (0.146, 0.040, z), shoe, scale=(1.0, 0.62, 0.92), segs=12, rings=8, name="ToeCap")
        k.loft([ellipse(0.062, 0.0, z, 0.142, 0.054, 16), ellipse(0.062, 0.022, z, 0.142, 0.054, 16)], sole, "Sole")
        k.box((0.075, 0.030, 0.090), (-0.045, 0.004, z), sole, bevel=0.006, name="Heel")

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
    # jacket collar round the back of the neck and the shirt collar inside it
    k.lathe([(0.070, 1.432), (0.082, 1.438), (0.080, 1.468), (0.068, 1.474)], (-0.014, 0.0, 0.0), tweed, segs=18, rot=(0, -75, 0), arc=210.0, name="JacketCollar")
    k.lathe([(0.054, 1.44), (0.064, 1.446), (0.061, 1.492), (0.052, 1.492)], (-0.004, 0.0, 0.0), shirt, segs=18, name="ShirtCollar")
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
    for side, z in (("Front", 0.200), ("Back", -0.200)):
        arm = k.group("Rig_Arm" + side, (-0.004, 1.365, z * 0.93), parent=torso)
        k.uv_scale = 5.0
        k.sphere(0.060, (-0.004, 1.352, z * 0.97), tweed, scale=(1.0, 0.95, 0.92), segs=12, rings=8, name="Shoulder")
        k.loft(limb_rings([
            (-0.004, 1.37, z, 0.058, 0.054),
            (-0.006, 1.26, z, 0.056, 0.052),
            (-0.008, 1.12, z, 0.053, 0.050),
        ], 10), tweed, "UpperArm")
        k.sphere(0.052, (-0.008, 1.115, z), tweed, segs=10, rings=7, name="Elbow")
        k.group("Rig_Elbow" + side, (-0.008, 1.115, z), parent=arm)
        k.loft(limb_rings([
            (-0.008, 1.13, z, 0.052, 0.049),
            (-0.002, 1.00, z, 0.049, 0.046),
            (0.006, 0.865, z, 0.044, 0.041),
        ], 10), tweed, "Forearm")
        k.sphere(0.034, (-0.050, 1.10, z), leather, scale=(0.35, 1.5, 1.05), segs=10, rings=6, name="ElbowPatch")
        k.lathe([(0.036, 0.838), (0.042, 0.842), (0.042, 0.868), (0.036, 0.872)], (0.006, 0.0, z), shirt, segs=12, name="ShirtCuff")
        for bi in range(2):
            k.sphere(0.008, (-0.036, 0.895 + bi * 0.028, z), horn, segs=6, rings=4, name="SleeveButton")
        k.sphere(0.036, (0.010, 0.798, z), skin, scale=(0.86, 1.18, 0.50), segs=12, rings=8, name="Hand")
        k.sphere(0.014, (0.034, 0.812, z), skin, scale=(0.85, 1.6, 0.85), segs=8, rings=5, rot=(0, 0, -24), name="Thumb")
        if side == "Front":
            k.group("Rig_IcePick", (0.014, 0.775, z), parent="Rig_ElbowFront")
            k.cyl(0.014, 0.012, 0.56, (0.16, 0.775, z), leather, segs=8, rot=(0, 0, -82), name="PickShaft")
            k.extrude([(-0.02, -0.11), (0.02, -0.10), (0.03, 0.0), (0.012, 0.16), (-0.012, 0.16), (-0.03, 0.0)], 0.02, (0.42, 0.79, z), steel, bevel=0.004, rot=(0, 0, 8), name="PickHead")

    # ---------------------------------------------------------------- head
    k.group("Rig_Head", (-0.004, 1.49, 0.0), parent=torso)
    k.uv_scale = 5.0
    k.cyl(0.046, 0.043, 0.13, (-0.004, 1.52, 0.0), skin, segs=12, name="Neck")

    def _skull(v):
        # v is in Blender space: x forward, y = -game z, z up
        if v.z < 0.0:
            t = min(1.0, -v.z / 0.12)
            v.y *= 1.0 - 0.30 * t          # jaw narrows toward the chin
            v.x = v.x * (1.0 - 0.22 * t) + 0.014 * t   # chin sits slightly forward
        if v.x < 0.0 and v.z > 0.0:
            v.x *= 1.08                    # fuller back of the skull
        return v

    k.sphere(0.108, (0.010, 1.665, 0.0), skin, scale=(1.0, 1.20, 0.84), segs=20, rings=14, name="Skull", deform=_skull)
    # nose, brow ridge, ears, mouth and eyes
    k.loft([
        [(0.100, 1.690, -0.010), (0.100, 1.690, 0.010), (0.092, 1.690, 0.0)],
        [(0.132, 1.640, -0.017), (0.132, 1.640, 0.017), (0.100, 1.640, 0.0)],
        [(0.110, 1.628, -0.014), (0.110, 1.628, 0.014), (0.098, 1.628, 0.0)],
    ], skin, "Nose", smooth=80.0)
    k.sphere(0.03, (0.094, 1.705, 0.0), skin, scale=(0.5, 0.42, 2.1), segs=10, rings=6, name="Brow")
    for sz in (1.0, -1.0):
        k.sphere(0.026, (0.000, 1.662, 0.091 * sz), skin, scale=(0.62, 1.0, 0.30), segs=10, rings=6, name="Ear")
        k.sphere(0.0105, (0.096, 1.682, 0.034 * sz), eye, scale=(0.5, 0.8, 1.0), segs=8, rings=5, name="Eye")
        k.box((0.010, 0.007, 0.036), (0.103, 1.708, 0.034 * sz), hair, bevel=0.002, rot=(0, -12 * sz, 0), name="Eyebrow")
    k.box((0.008, 0.007, 0.040), (0.103, 1.600, 0.0), lip, bevel=0.003, name="Mouth")
    # neat side-parted 1930s hair: cap, swept fringe, and short back and sides
    k.sphere(0.112, (-0.008, 1.700, 0.0), hair, scale=(1.02, 0.86, 0.86), segs=18, rings=10, name="HairCap")
    k.sphere(0.07, (0.050, 1.765, -0.012), hair, scale=(0.95, 0.44, 1.10), segs=12, rings=7, rot=(0, 0, -14), name="HairFringe")
    k.sphere(0.085, (-0.050, 1.650, 0.0), hair, scale=(0.72, 0.95, 0.96), segs=12, rings=8, name="HairBack")
    for sz in (1.0, -1.0):
        k.box((0.030, 0.050, 0.008), (0.022, 1.672, 0.089 * sz), hair, bevel=0.003, name="Sideburn")
    # gold-rimmed round spectacles with temples hooked over the ears
    for sz in (1.0, -1.0):
        k.torus(0.021, 0.0028, (0.110, 1.682, 0.034 * sz), brass, rot=(0, 0, 90), segs=16, tube=6, name="SpecRim")
        k.cyl(0.020, 0.020, 0.0015, (0.110, 1.682, 0.034 * sz), lens, segs=14, rot=(0, 0, 90), name="SpecLens")
        k.tube([(0.110, 1.686, 0.056 * sz), (0.060, 1.690, 0.088 * sz), (0.004, 1.690, 0.096 * sz), (-0.014, 1.672, 0.094 * sz)], 0.0022, brass, segs=5, name="SpecTemple")
    k.tube([(0.111, 1.688, -0.013), (0.114, 1.692, 0.0), (0.111, 1.688, 0.013)], 0.0024, brass, segs=5, name="SpecBridge")

    return k.finish(out_path)
