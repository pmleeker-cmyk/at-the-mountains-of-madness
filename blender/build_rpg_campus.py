"""
The Scholarly RPG in the Miskatonic campus hub, built from script.

Three faculty patrons (char_armitage.glb, char_wilmarth.glb, char_pabodie.glb) in the same
sculpted, matte-textured style as char_professor.glb, and five gear / commission props for the
Northwing Study (prop_rpg_*.glb).

Figures face game +x and stand on y = 0, like the Professor. They carry two joints for Godot's
idle motion: Rig_Torso (breathing; the arms and whatever they hold ride on it) > Rig_Head.
Floor props face +z, stand on y = 0 and are centred on x = 0. Wall props are centred on the
origin with their back on z = 0.
"""

import math

import numpy as np
from mathutils import Matrix

from campus_palette import M
from campus_shared import drawer_front, turned_leg
from northwing_kit import (Kit, _fbm, _normal_from_height, _save_image, _tint, ellipse, limb_rings, mat, tex_cloth, tex_hair,
                           tex_leather, tex_tweed)


# ---------------------------------------------------------------------------
# Small vector helpers (game-space tuples)
# ---------------------------------------------------------------------------
def _add(a, b, s=1.0):
    return (a[0] + b[0] * s, a[1] + b[1] * s, a[2] + b[2] * s)


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _norm(a):
    ln = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]) or 1.0
    return (a[0] / ln, a[1] / ln, a[2] / ln)


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def _ring(centre, u, v, a, b, sides=10):
    """Ellipse of radii a (along u) and b (along v) about centre."""
    return [_add(_add(centre, u, math.cos(math.tau * i / sides) * a), v, math.sin(math.tau * i / sides) * b) for i in range(sides)]


def tex_plaid(name, dark, light, line, size=128, seed=71, cells=4):
    """Heavy checked flannel: a two-tone block check in twill, with a thin overcheck line."""
    yy, xx = np.mgrid[0:size, 0:size]
    c = size / cells
    bx = ((xx % c) < c / 2).astype(float)
    by = ((yy % c) < c / 2).astype(float)
    twill = (((xx + yy) % 4) < 2).astype(float)
    soft = _fbm(size, seed, 3, 8)
    h = np.clip((bx + by) * 0.40 + twill * 0.08 + soft * 0.14, 0, 1)
    rgb = _tint(h, dark, light)
    over = ((xx % c) < 2) | ((yy % c) < 2)
    rgb[over] = np.array(line)
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(soft * 0.6 + twill * 0.4, 1.4), True)


# ---------------------------------------------------------------------------
# The scholar: one parametric 1931 gentleman, dressed and posed three ways
# ---------------------------------------------------------------------------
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

# Head and neck as one skin: height -> (front, back, half width, centre x, narrowing toward the chin)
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


class Scholar:
    """Body measurements. width / depth broaden the trunk; hem is where the coat ends; belly rounds the front."""

    def __init__(self, width=1.0, depth=1.0, hem=0.76, belly=0.0, jaw=1.0, open_front=1.0):
        self.w, self.d, self.hem, self.belly, self.jaw = width, depth, hem, belly, jaw
        self.open_front = open_front  # 1 = a jacket worn open; smaller = an overcoat buttoned across
        rows = []
        for (y, front, back, half_w, cx) in _JACKET:
            swell = belly * max(0.0, 1.0 - abs(y - 1.0) / 0.30)
            rows.append((y, front * depth + swell, back * depth, half_w * width, cx))
        if hem < 0.76:
            first = rows[0]
            rows.insert(0, (hem, first[1] * 1.03, first[2] * 1.03, first[3] * 1.06, 0.0))
        self.rows = rows

    def _profile(self, y):
        rows = self.rows
        if y <= rows[0][0]:
            return rows[0][1:]
        for i in range(len(rows) - 1):
            y0, y1 = rows[i][0], rows[i + 1][0]
            if y <= y1:
                t = (y - y0) / (y1 - y0)
                t = t * t * (3 - 2 * t)
                return tuple(rows[i][n] + (rows[i + 1][n] - rows[i][n]) * t for n in range(1, 5))
        return rows[-1][1:]

    def torso(self, angle_deg, y, scale=1.0):
        """Point on the coat. angle 0 = chest front (+x), 90 = his right side (+z)."""
        front, back, half_w, cx = self._profile(y)
        a = math.radians(angle_deg)
        ca, sa = math.cos(a), math.sin(a)
        ca = math.copysign(abs(ca) ** 0.82, ca)
        sa = math.copysign(abs(sa) ** 0.82, sa)
        x = cx + (ca * front if ca > 0 else ca * back) * scale
        return (x, y, sa * half_w * scale)

    def gap(self, y):
        """Half-angle of the open coat front at height y."""
        if y >= 1.04:
            return (7.0 + (40.0 - 7.0) * min(1.0, (y - 1.04) / 0.40)) * self.open_front
        return (7.0 + (17.0 - 7.0) * min(1.0, (1.04 - y) / 0.28)) * self.open_front

    def _head_row(self, y):
        rows = _HEAD
        if y <= rows[0][0]:
            out = rows[0][1:]
        elif y >= rows[-1][0]:
            out = rows[-1][1:]
        else:
            out = rows[-1][1:]
            for i in range(len(rows) - 1):
                y0, y1 = rows[i][0], rows[i + 1][0]
                if y <= y1:
                    t = (y - y0) / (y1 - y0)
                    out = tuple(rows[i][n] + (rows[i + 1][n] - rows[i][n]) * t for n in range(1, 6))
                    break
        front, back, half_w, cx, taper = out
        # the jaw is broader or narrower than the Professor's between the chin and the cheekbone
        jaw = 1.0 + (self.jaw - 1.0) * max(0.0, min(1.0, (1.62 - y) / 0.05)) * max(0.0, min(1.0, (y - 1.505) / 0.02))
        return front, back, half_w * jaw, cx, taper

    def head(self, angle_deg, y, scale=1.0):
        """Point on the head. angle 0 = face (+x), 90 = the ear on his right (+z)."""
        front, back, half_w, cx, taper = self._head_row(y)
        a = math.radians(angle_deg)
        ca, sa = math.cos(a), math.sin(a)
        x = (ca * front if ca > 0 else ca * back) * scale
        z = sa * half_w * (1.0 - taper * max(0.0, ca) ** 1.5) * scale
        return (cx + x, y, z)


def _hand(k, wrist, f, n, skin, curl=0.8, thumb_side=1.0):
    """A hand growing from `wrist` along f, its palm facing n: palm, four curled fingers and a thumb.
    Returns the point in the middle of the grip."""
    f = _norm(f)
    s = _norm(_cross(f, n))
    n = _norm(_cross(s, f))
    rings = []
    for (along, a, b) in [(0.000, 0.026, 0.019), (0.028, 0.031, 0.017), (0.062, 0.039, 0.015), (0.086, 0.036, 0.012)]:
        rings.append(_ring(_add(wrist, f, along), s, n, a, b, 10))
    k.loft(rings, skin, "Palm", smooth=80.0)
    for fi, (off, length) in enumerate([(0.026, 0.060), (0.009, 0.070), (-0.009, 0.066), (-0.026, 0.052)]):
        p = _add(_add(wrist, f, 0.084), s, off)
        path = [p]
        for seg, bend in ((0.42, 0.45), (0.33, 1.15), (0.25, 1.95)):
            ang = curl * bend
            p = _add(_add(p, f, math.cos(ang) * length * seg), n, math.sin(ang) * length * seg)
            path.append(p)
        k.tube(path, 0.0085, skin, segs=6, radii=[0.0092, 0.0086, 0.0076, 0.0062], name="Finger")
    t0 = _add(_add(wrist, f, 0.034), s, 0.030 * thumb_side)
    t1 = _add(_add(_add(t0, f, 0.022), s, 0.018 * thumb_side), n, 0.010)
    t2 = _add(_add(t1, f, 0.022), n, 0.018)
    t3 = _add(_add(t2, f, 0.012), n, 0.016)
    k.tube([t0, t1, t2, t3], 0.011, skin, segs=6, radii=[0.0125, 0.0115, 0.0098, 0.0078], name="Thumb")
    return _add(_add(wrist, f, 0.075), n, 0.030)


def _bent_arm(k, sc, sg, elbow, wrist, cloth, shirt, skin, palm, patch=None, curl=0.8):
    """A sleeve bent at the elbow, from the shoulder to `wrist`, with cuff and hand. sg = +1 for his
    right arm (+z), -1 for his left; elbow and wrist are given for the right arm and mirrored.
    palm: the way the palm faces (mirrored too). Returns (grip point, forearm direction)."""
    z = 0.190 * sc.w
    sh = (-0.004, 1.365, z * 0.94 * sg)
    e = (elbow[0], elbow[1], elbow[2] * sg)
    w = (wrist[0], wrist[1], wrist[2] * sg)
    n = (palm[0], palm[1], palm[2] * sg)
    k.uv_scale = 5.0
    k.sphere(0.060, (-0.004, 1.352, z * 0.92 * sg), cloth, scale=(1.02, 0.70, 1.10), segs=14, rings=9, name="Shoulder")
    # the sleeve head starts inside the shoulder so no rim shows where it leaves the coat
    k.tube([_lerp(sh, e, 0.07), _lerp(sh, e, 0.22), _lerp(sh, e, 0.45), _lerp(sh, e, 0.72), e], 0.055, cloth, segs=12, radii=[0.040, 0.054, 0.057, 0.055, 0.051], name="UpperArm")
    k.sphere(0.052, e, cloth, segs=10, rings=7, name="Elbow")
    k.tube([e, _lerp(e, w, 0.40), _lerp(e, w, 0.80), w], 0.048, cloth, segs=12, radii=[0.051, 0.049, 0.045, 0.041], name="Forearm")
    f = _norm(_sub(w, e))
    if patch is not None:
        k.sphere(0.034, _add(e, (-0.040, 0.0, 0.0)), patch, scale=(0.40, 1.3, 1.05), segs=10, rings=6, name="ElbowPatch")
    k.tube([_add(w, f, -0.010), _add(w, f, 0.022)], 0.036, shirt, segs=12, name="ShirtCuff")
    grip = _hand(k, _add(w, f, 0.020), f, n, skin, curl=curl, thumb_side=sg)
    return grip, f


def _hanging_arm(k, sc, sg, cloth, shirt, skin, horn, patch=None):
    """The Professor's arm at rest by his side."""
    z = 0.190 * sc.w * sg
    k.uv_scale = 5.0
    k.sphere(0.060, (-0.004, 1.352, z * 0.92), cloth, scale=(1.02, 0.70, 1.10), segs=14, rings=9, name="Shoulder")
    k.loft(limb_rings([
        (-0.004, 1.375, z * 0.96, 0.048, 0.044),
        (-0.005, 1.33, z, 0.059, 0.054),
        (-0.006, 1.24, z, 0.057, 0.052),
        (-0.008, 1.12, z, 0.052, 0.049),
    ], 12), cloth, "UpperArm")
    k.sphere(0.051, (-0.008, 1.115, z), cloth, segs=10, rings=7, name="Elbow")
    k.loft(limb_rings([
        (-0.008, 1.13, z, 0.051, 0.048),
        (-0.003, 1.03, z, 0.050, 0.046),
        (0.002, 0.94, z, 0.046, 0.042),
        (0.006, 0.865, z, 0.042, 0.039),
    ], 12), cloth, "Forearm")
    if patch is not None:
        k.sphere(0.034, (-0.050, 1.10, z), patch, scale=(0.35, 1.5, 1.05), segs=10, rings=6, name="ElbowPatch")
    k.lathe([(0.035, 0.838), (0.041, 0.842), (0.041, 0.868), (0.035, 0.872)], (0.006, 0.0, z), shirt, segs=12, name="ShirtCuff")
    for bi in range(2):
        k.sphere(0.008, (-0.036, 0.895 + bi * 0.028, z), horn, segs=6, rings=4, name="SleeveButton")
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
            (fx + 0.001, 0.748 - flen * 0.42, z - sg * curl * 0.35),
            (fx + 0.001, 0.748 - flen * 0.78, z - sg * curl),
            (fx, 0.748 - flen, z - sg * curl * 1.9),
        ], 0.0085, skin, segs=6, radii=[0.0092, 0.0086, 0.0076, 0.0062], name="Finger")
    k.tube([
        (0.040, 0.806, z - sg * 0.004),
        (0.054, 0.782, z - sg * 0.012),
        (0.058, 0.756, z - sg * 0.018),
        (0.055, 0.738, z - sg * 0.022),
    ], 0.011, skin, segs=6, radii=[0.0125, 0.0115, 0.0098, 0.0078], name="Thumb")


def _legs_and_trunk(k, sc, m, pocket_square=True, elbow_room=1.0):
    """Trousers, shoes, waistcoat, shirt, tie and the open coat. Leaves the kit in the Rig_Torso group."""
    k.group("Body")
    k.uv_scale = 5.0
    k.loft([ellipse(0.0, y, 0.0, rx * sc.d, rz * sc.w, 14) for (y, rx, rz) in [(0.74, 0.105, 0.150), (0.84, 0.112, 0.158), (0.96, 0.105, 0.150)]], m["trousers"], "Pelvis")
    for z in (0.088 * sc.w, -0.088 * sc.w):
        k.uv_scale = 5.0
        k.loft(limb_rings([
            (0.000, 0.93, z, 0.092, 0.084),
            (0.004, 0.80, z, 0.090, 0.082),
            (0.008, 0.64, z, 0.080, 0.074),
            (0.010, 0.50, z, 0.072, 0.068),
            (0.004, 0.36, z, 0.068, 0.064),
            (0.000, 0.20, z, 0.068, 0.064),
            (0.004, 0.085, z, 0.074, 0.068),
        ], 12), m["trousers"], "TrouserLeg", cap_start=False, cap_end=False, smooth=80.0)
        k.lathe([(0.074, 0.070), (0.079, 0.074), (0.079, 0.110), (0.074, 0.114)], (0.004, 0.0, z), m["trousers"], segs=14, name="Cuff")
        k.uv_scale = 9.0
        k.loft([
            ellipse(0.058, 0.022, z, 0.136, 0.050, 16),
            ellipse(0.056, 0.050, z, 0.132, 0.049, 16),
            ellipse(0.040, 0.078, z, 0.106, 0.046, 16),
            ellipse(0.012, 0.100, z, 0.068, 0.042, 16),
            ellipse(0.002, 0.118, z, 0.056, 0.040, 16),
        ], m["shoe"], "Shoe", smooth=80.0)
        k.sphere(0.05, (0.146, 0.040, z), m["shoe"], scale=(1.0, 0.62, 0.92), segs=12, rings=8, name="ToeCap")
        k.loft([ellipse(0.058, 0.0, z, 0.136, 0.050, 16), ellipse(0.058, 0.020, z, 0.136, 0.050, 16)], m["sole"], "Sole")
        k.loft([ellipse(-0.042, 0.0, z, 0.036, 0.044, 12), ellipse(-0.042, 0.022, z, 0.036, 0.044, 12)], m["sole"], "Heel")

    k.group("Rig_Torso", (0.0, 0.92, 0.0))
    k.uv_scale = 5.0
    T = sc.torso
    ys = [0.80, 0.86, 0.92, 0.98, 1.04, 1.09, 1.14, 1.19, 1.24, 1.29, 1.34, 1.38, 1.405]
    k.loft([[T(a, y, 0.93) for a in range(0, 360, 20)] for y in ys], m["vest"], "Waistcoat", smooth=80.0)
    bib_ys = [1.17, 1.21, 1.25, 1.29, 1.33, 1.37, 1.41, 1.45]
    bib = []
    for y in bib_ys:
        half = 3.0 + 30.0 * (y - 1.17) / 0.28
        bib.append([T(-half + 2 * half * i / 8, y, 0.962) for i in range(9)])
    k.loft(bib, m["shirt"], "ShirtFront", cap_start=False, cap_end=False, closed=False, smooth=80.0)
    tie_rings = []
    for y, w in zip([1.085, 1.12, 1.22, 1.32, 1.405], [0.0, 5.5, 6.5, 5.5, 3.6]):
        tie_rings.append([T(-w, y, 0.985), T(0.0, y, 1.004), T(w, y, 0.985), T(0.0, y, 0.955)])
    k.loft(tie_rings, m["tie"], "Tie", smooth=30.0)
    k.box((0.030, 0.040, 0.044), (T(0, 1.425, 0.99)[0] + 0.004, 1.428, 0.0), m["tie"], bevel=0.010, name="TieKnot")
    for by in (0.90, 0.97, 1.04, 1.11):
        p = T(0.0, by, 0.94)
        k.sphere(0.010, (p[0] + 0.002, by, 0.0), m["horn"], segs=8, rings=5, name="VestButton")

    # the coat, open at the front
    jys = [0.76, 0.84, 0.92, 1.00, 1.04, 1.10, 1.18, 1.26, 1.34, 1.40, 1.44]
    if sc.hem < 0.76:
        jys = [sc.hem, (sc.hem + 0.76) * 0.5] + jys
    coat = []
    for y in jys:
        g = sc.gap(y)
        coat.append([T(g + (360.0 - 2 * g) * i / 22, y) for i in range(23)])
    k.loft(coat, m["coat"], "Coat", cap_start=False, cap_end=False, closed=False, smooth=80.0)
    for s in (1.0, -1.0):
        rings = []
        for y in jys:
            g = sc.gap(y)
            if y >= 1.06:
                w = 4.0 + 25.0 * (y - 1.06) / 0.38
                if y > 1.39:
                    w *= 0.62
            else:
                w = 4.0
            rings.append([T(s * g, y, 1.045), T(s * (g + w), y, 1.045), T(s * (g + w), y, 0.99), T(s * g, y, 0.94)])
        if s < 0:
            rings = [list(reversed(r)) for r in rings]
        k.loft(rings, m.get("lapel", m["coat"]), "Lapel", smooth=30.0)
    k.lathe([(0.070, 1.432), (0.082, 1.438), (0.080, 1.468), (0.068, 1.474)], (-0.014, 0.0, 0.0), m.get("lapel", m["coat"]), segs=18, rot=(0, -75, 0), arc=210.0, name="CoatCollar")
    k.lathe([(0.054, 1.44), (0.064, 1.446), (0.061, 1.492), (0.052, 1.492)], (-0.004, 0.0, 0.0), m["shirt"], segs=18, name="ShirtCollar")
    pocket_y = 0.93 if sc.hem >= 0.76 else 0.86
    for sz in (1.0, -1.0):
        p = T(90.0 * sz, pocket_y, 1.0)
        k.box((0.120, 0.042, 0.014), (p[0] + 0.02, pocket_y, p[2] + 0.004 * sz), m["coat"], bevel=0.005, name="PocketFlap")
    if pocket_square:
        bp = T(48.0, 1.27, 1.03)
        k.box((0.012, 0.012, 0.060), (bp[0], 1.275, bp[2]), m["shirt"], bevel=0.003, rot=(0, -42, 0), name="PocketSquare")
    for by in (0.98, 1.05):
        p = T(7.0, by, 1.05)
        k.sphere(0.013, (p[0], by, p[2]), m["horn"], scale=(0.6, 1, 1), segs=8, rings=5, name="CoatButton")


def _head(k, sc, m, hair="parted", beard=False, moustache=False, specs="wire", portrait=False):
    """Head, face, hair and spectacles, in the Rig_Head group."""
    k.group("Rig_Head", (-0.004, 1.49, 0.0), parent="Rig_Torso")
    k.uv_scale = 5.0
    H = sc.head
    skin = m["skin"]
    k.loft([[H(360.0 * i / 20, row[0]) for i in range(20)] for row in _HEAD], skin, "Head", smooth=80.0)
    nose = []
    for y, base_x, tip_x, w in [(1.667, 0.094, 0.105, 0.010), (1.645, 0.095, 0.112, 0.011), (1.621, 0.096, 0.123, 0.014), (1.606, 0.096, 0.130, 0.018), (1.597, 0.096, 0.124, 0.019), (1.592, 0.096, 0.108, 0.015)]:
        nose.append([(base_x + (tip_x - base_x) * f, y, w * t) for t, f in ((-1.0, 0.0), (-0.62, 0.74), (0.0, 1.0), (0.62, 0.74), (1.0, 0.0))])
    k.loft(nose, skin, "Nose", smooth=80.0, closed=False, cap_start=False, cap_end=False)
    k.sphere(0.03, (0.078, 1.677, 0.0), skin, scale=(0.62, 0.30, 2.1), segs=12, rings=6, name="Brow")
    for sz in (1.0, -1.0):
        ez = 0.035 * sz if portrait else 0.033 * sz
        if portrait:
            k.sphere(0.0148, (0.089, 1.655, ez), m["sclera"], scale=(0.78, 0.80, 1.18), segs=12, rings=8, name="EyeWhite")
            k.sphere(0.0090, (0.0968, 1.655, ez + 0.003 * sz), m["iris"], scale=(0.62, 1.0, 1.04), segs=10, rings=6, name="Iris")
            k.sphere(0.0056, (0.0996, 1.655, ez + 0.0035 * sz), m["pupil"], scale=(0.62, 1.0, 1.04), segs=8, rings=5, name="Pupil")
            k.sphere(0.0145, (0.0875, 1.6615, ez), skin, scale=(0.74, 0.44, 1.14), segs=12, rings=6, name="EyeLid")
            k.tube([(0.097, 1.6625, 0.019 * sz), (0.1015, 1.6645, 0.035 * sz), (0.090, 1.6605, 0.054 * sz)], 0.0034, m["pupil"], segs=5, name="EyeLash")
            k.sphere(0.0125, (0.087, 1.6445, ez), skin, scale=(0.66, 0.28, 1.08), segs=10, rings=5, name="LowerLid")
            # subtle tired under-eye hollow
            k.sphere(0.0115, (0.088, 1.6395, ez), m["ear_in"], scale=(0.56, 0.18, 1.05), segs=10, rings=5, name="UnderEyeShadow")
            k.tube([(0.101, 1.6765, 0.014 * sz), (0.1055, 1.6815, 0.034 * sz), (0.095, 1.6780, 0.054 * sz), (0.082, 1.6735, 0.064 * sz)], 0.0056, m["hair"], segs=6, radii=[0.0056, 0.0058, 0.0046, 0.0030], name="Eyebrow")
        else:
            k.sphere(0.0125, (0.088, 1.655, ez), m["sclera"], scale=(0.72, 0.74, 1.12), segs=12, rings=8, name="EyeWhite")
            k.sphere(0.0066, (0.0955, 1.655, ez), m["iris"], scale=(0.5, 1.0, 1.0), segs=10, rings=6, name="Iris")
            k.sphere(0.0034, (0.0978, 1.655, ez), m["pupil"], scale=(0.5, 1.0, 1.0), segs=8, rings=5, name="Pupil")
            k.sphere(0.0138, (0.0865, 1.6595, ez), skin, scale=(0.74, 0.52, 1.10), segs=12, rings=6, name="EyeLid")
            k.sphere(0.012, (0.086, 1.646, ez), skin, scale=(0.66, 0.30, 1.06), segs=10, rings=5, name="LowerLid")
            brow_r = 0.0046 if hair == "receding" else 0.0036
            k.tube([(0.100, 1.6755, 0.016 * sz), (0.104, 1.6805, 0.032 * sz), (0.097, 1.6775, 0.051 * sz)], brow_r, m["hair"], segs=5, radii=[brow_r * 0.9, brow_r * 0.85, brow_r * 0.45], name="Eyebrow")
        k.sphere(0.030, (-0.006, 1.633, 0.082 * sz), skin, scale=(0.60, 1.0, 0.26), segs=12, rings=7, rot=(0, -14 * sz, -8), name="Ear")
        k.sphere(0.017, (-0.001, 1.635, 0.0868 * sz), m["ear_in"], scale=(0.60, 1.0, 0.16), segs=8, rings=5, rot=(0, -14 * sz, -8), name="EarHollow")
        k.sphere(0.011, (-0.002, 1.605, 0.081 * sz), skin, scale=(0.8, 1.0, 0.5), segs=8, rings=5, name="EarLobe")
    if portrait:
        k.sphere(0.021, (0.0960, 1.5760, 0.0), m["lip"], scale=(0.50, 0.24, 1.28), segs=12, rings=5, name="UpperLip")
        k.sphere(0.021, (0.0940, 1.5658, 0.0), m["lip"], scale=(0.50, 0.29, 1.14), segs=12, rings=5, name="LowerLip")
        k.tube([(0.080, 1.5712, -0.034), (0.0965, 1.5710, -0.017), (0.1025, 1.5714, 0.0), (0.0965, 1.5710, 0.017), (0.080, 1.5712, 0.034)], 0.0040, m["mouth_line"], segs=6, radii=[0.0030, 0.0040, 0.0042, 0.0040, 0.0030], name="MouthLine")
    else:
        k.sphere(0.02, (0.094, 1.5745, 0.0), m["lip"], scale=(0.46, 0.20, 1.22), segs=12, rings=5, name="UpperLip")
        k.sphere(0.02, (0.092, 1.5665, 0.0), m["lip"], scale=(0.46, 0.26, 1.05), segs=12, rings=5, name="LowerLip")
        k.box((0.008, 0.0024, 0.044), (0.0985, 1.5708, 0.0), m["mouth_line"], bevel=0.001, name="MouthLine")

    # hair: short back and sides on everyone; the top is what tells them apart
    k.uv_scale = 14.0
    for piece, ys, start, lift in (("HairSides", [1.598, 1.618, 1.642, 1.668, 1.690], 106.0, 1.040), ("HairTemples", [1.682, 1.700, 1.716, 1.727], 54.0 if hair != "receding" else 72.0, 1.052)):
        rows = [[H(start + (360.0 - 2 * start) * i / 16, y, 1.006 if (n == 0 and piece == "HairSides") else lift) for i in range(17)] for n, y in enumerate(ys)]
        k.loft(rows, m["hair"], piece, cap_start=False, cap_end=False, closed=False, smooth=80.0)
    top = []
    grow_k = {"parted": 1.0, "receding": 0.55, "cropped": 0.45}[hair]
    for y, grow, fwd in [(1.707, 1.060, 0.0), (1.729, 1.085, 0.004), (1.749, 1.11, 0.006), (1.765, 1.10, 0.004), (1.777, 0.80, 0.0), (1.783, 0.40, -0.004)]:
        ring = []
        for a in range(0, 360, 18):
            g = 1.0 + (grow - 1.0) * grow_k if grow > 1.0 else grow
            if hair == "receding":
                # the hairline has gone back from the brow: over the forehead the hair sinks under the scalp
                front = max(0.0, math.cos(math.radians(a)))
                g = g - (g - 0.90) * min(1.0, front * 1.6) if grow > 1.0 else g
            px, _py, pz = H(a, min(y, 1.735), g)
            ring.append((px + fwd * grow_k, y - (0.006 if hair != "parted" and y > 1.75 else 0.0), pz))
        top.append(ring)
    k.loft(top, m["hair"], "HairTop", cap_start=False, smooth=80.0)
    if hair == "parted":
        k.sphere(0.066, (0.052, 1.741, -0.014), m["hair"], scale=(0.98, 0.46, 1.16), segs=14, rings=8, rot=(0, 0, -16), name="HairFringe")
        k.sphere(0.040, (0.074, 1.723, 0.030), m["hair"], scale=(0.9, 0.5, 0.9), segs=10, rings=6, rot=(0, 0, -24), name="HairSweep")
    elif hair == "cropped":
        k.sphere(0.060, (0.046, 1.735, 0.0), m["hair"], scale=(0.95, 0.36, 1.18), segs=14, rings=8, rot=(0, 0, -14), name="HairFringe")
    if beard:
        # a trimmed full beard from ear to ear under the lip, and the moustache that goes with it
        rows = []
        for y, lift in [(1.497, 1.02), (1.512, 1.10), (1.530, 1.115), (1.548, 1.09), (1.560, 1.04)]:
            rows.append([H(-84.0 + 168.0 * i / 16, y, lift) for i in range(17)])
        k.loft(rows, m["hair"], "Beard", closed=False, smooth=80.0)
        for sz in (1.0, -1.0):
            k.loft([[H(sz * (62.0 + 26.0 * i / 4), y, 1.045) for i in range(5)] for y in (1.552, 1.585, 1.620, 1.655, 1.692)], m["hair"], "SideWhisker", closed=False, smooth=80.0)
    if beard == "long":
        # an old man's beard, left to grow down over his collar
        k.sphere(0.066, (0.070, 1.455, 0.0), m["hair"], scale=(0.62, 1.55, 0.92), segs=12, rings=8, name="BeardLong")
    if beard or moustache:
        r = 0.0075 if moustache else 0.006
        for sz in (1.0, -1.0):
            k.tube([(0.101, 1.5835, 0.001 * sz), (0.100, 1.581, 0.015 * sz), (0.094, 1.574, 0.029 * sz), (0.088, 1.566, 0.036 * sz)], r, m["hair"], segs=6,
                   radii=[r, r * 0.95, r * 0.70, r * 0.35], name="Moustache")

    if not specs:
        return
    # spectacles: thin round rims with temples hooked over the ears
    rim = m["rim"]
    rim_r = 0.0028 if specs == "horn" else 0.0016
    for sz in (1.0, -1.0):
        k.torus(0.0205, rim_r, (0.1065, 1.655, 0.033 * sz), rim, rot=(0, 0, 90), segs=18, tube=5, name="SpecRim")
        k.cyl(0.0197, 0.0197, 0.0010, (0.1065, 1.655, 0.033 * sz), m["lens"], segs=16, rot=(0, 0, 90), name="SpecLens")
        k.tube([(0.1065, 1.659, 0.054 * sz), (0.060, 1.662, 0.082 * sz), (0.000, 1.662, 0.088 * sz), (-0.016, 1.643, 0.086 * sz)], rim_r * 0.9, rim, segs=5, name="SpecTemple")
    k.tube([(0.1075, 1.66, -0.0125), (0.111, 1.664, 0.0), (0.1075, 1.66, 0.0125)], rim_r * 0.95, rim, segs=5, name="SpecBridge")


def _face_mats(p, skin, lip, hair_dark, hair_light, iris, rim, rim_metal=True):
    return {
        "skin": mat(p + "Skin", skin, rough=0.62),
        "lip": mat(p + "Lip", lip, rough=0.6),
        "hair": mat(p + "Hair", rough=0.50, tex=tex_hair(p.lower() + "_hair", hair_dark, hair_light), normal_strength=0.45),
        "sclera": mat(p + "EyeWhite", (0.86, 0.84, 0.80), rough=0.35),
        "iris": mat(p + "Iris", iris, rough=0.3),
        "pupil": mat(p + "Eye", (0.03, 0.025, 0.02), rough=0.2),
        "ear_in": mat(p + "EarHollow", (skin[0] * 0.76, skin[1] * 0.70, skin[2] * 0.68), rough=0.7),
        "mouth_line": mat(p + "MouthLine", (0.26, 0.13, 0.12), rough=0.7),
        "rim": mat(p + "Rim", rim, rough=0.28 if rim_metal else 0.40, metal=0.9 if rim_metal else 0.0),
        "lens": mat(p + "Lens", (0.80, 0.88, 0.90), rough=0.06, alpha=0.10),
        "horn": mat(p + "Button", (0.16, 0.11, 0.07), rough=0.4),
        "sole": mat(p + "Sole", (0.05, 0.04, 0.035), rough=0.7),
    }


def _stand(k, height):
    """Scale the finished figure about the floor so he stands `height` tall to the top of his hair."""
    top = 0.0
    for objs in k.groups.values():
        for o in objs:
            for v in o.data.vertices:
                top = max(top, v.co.z)
    s = height / top
    for objs in k.groups.values():
        for o in objs:
            o.data.transform(Matrix.Scale(s, 4))
    for name, (pivot, parent) in list(k.pivots.items()):
        k.pivots[name] = ((pivot[0] * s, pivot[1] * s, pivot[2] * s), parent)


# ---------------------------------------------------------------------------
def build_armitage(out_path):
    """Dr. Henry Armitage, Head Librarian (age 74): silver-haired and bearded with fine gold wire
    spectacles, in a dark three-piece wool suit with brass fob chain, holding a leather-bound folio
    (with a pale yellow customs tag tucked in the pages) pressed firmly under his left arm and his
    ash walking cane in his right hand. Portrait-grade finish matching Scene 1. 1.765 m."""
    k = Kit()
    sc = Scholar(width=0.98, depth=1.00, belly=0.006, jaw=0.98)
    m = _face_mats(
        "Armitage",
        skin=(0.74, 0.59, 0.50),
        lip=(0.54, 0.36, 0.33),
        hair_dark=(0.62, 0.62, 0.60),
        hair_light=(0.90, 0.90, 0.88),
        iris=(0.24, 0.32, 0.38),
        rim=(0.82, 0.68, 0.36),
    )
    m["coat"] = mat("ArmitageSuit", rough=0.90, tex=tex_cloth("armitage_suit", (0.068, 0.070, 0.084), (0.145, 0.148, 0.168), threads=40), normal_strength=0.72)
    m["lapel"] = mat("ArmitageLapel", rough=0.88, tex=tex_cloth("armitage_lapel", (0.060, 0.062, 0.076), (0.135, 0.138, 0.158), threads=40), normal_strength=0.70)
    m["vest"] = mat("ArmitageWaistcoat", rough=0.88, tex=tex_cloth("armitage_vest", (0.082, 0.084, 0.098), (0.165, 0.168, 0.186), threads=44))
    m["trousers"] = mat("ArmitageTrousers", rough=0.91, tex=tex_cloth("armitage_trousers", (0.064, 0.066, 0.080), (0.138, 0.140, 0.158), threads=40))
    m["shirt"] = mat("ArmitageShirt", rough=0.80, tex=tex_cloth("armitage_shirt", (0.74, 0.72, 0.66), (0.88, 0.86, 0.82), threads=48))
    m["tie"] = mat("ArmitageTie", rough=0.74, tex=tex_cloth("armitage_tie", (0.16, 0.08, 0.10), (0.28, 0.14, 0.17), threads=40))
    m["shoe"] = mat("ArmitageShoe", rough=0.40, tex=tex_leather("armitage_shoe", (0.040, 0.034, 0.030), (0.12, 0.10, 0.09)), normal_strength=0.36)
    brass = mat("ArmitageBrass", (0.84, 0.67, 0.32), rough=0.28, metal=0.9)
    folio = mat("ArmitageFolio", rough=0.60, tex=tex_leather("armitage_folio", (0.22, 0.075, 0.055), (0.40, 0.16, 0.10)), normal_strength=0.45)
    pages = mat("ArmitagePages", (0.82, 0.76, 0.62), rough=0.90)
    yellow_tag = mat("ArmitageCustomsTag", (0.86, 0.74, 0.28), rough=0.88)
    ash_wood = mat("ArmitageCaneWood", rough=0.48, tex=tex_leather("armitage_ash", (0.24, 0.15, 0.09), (0.44, 0.29, 0.17)), normal_strength=0.30)

    _legs_and_trunk(k, sc, m)
    # Brass fob chain looped across the waistcoat with its seal hanging at center
    chain = []
    for i in range(13):
        t = i / 12.0
        chain.append(sc.torso(-34.0 + 64.0 * t, 1.045 - 0.034 * math.sin(math.pi * t), 0.960))
    k.tube(chain, 0.0036, brass, segs=5, name="FobChain")
    mid = sc.torso(-2.0, 1.011, 0.965)
    k.tube([mid, (mid[0] + 0.004, mid[1] - 0.030, mid[2])], 0.0026, brass, segs=5, name="FobDrop")
    k.sphere(0.011, (mid[0] + 0.006, mid[1] - 0.040, mid[2]), brass, scale=(0.45, 1.0, 1.0), segs=10, rings=6, name="FobSeal")

    # Left arm (sg = -1.0): bent against his ribs, pressing the bound folio firmly under his left arm
    _bent_arm(k, sc, -1.0, (-0.055, 1.095, 0.235), (0.125, 1.040, 0.230), m["coat"], m["shirt"], m["skin"], (0.05, 0.35, -1.0), curl=0.85)
    k.uv_scale = 7.0
    # Folio tucked under left arm (z around -0.205, running fore-and-aft along X, upright along Y)
    fx, fy, fz = 0.035, 1.075, -0.205
    k.box((0.275, 0.335, 0.052), (fx, fy, fz), folio, bevel=0.007, rot=(6.0, 4.0, -5.0), name="Folio")
    k.box((0.264, 0.320, 0.038), (fx + 0.005, fy, fz), pages, bevel=0.003, rot=(6.0, 4.0, -5.0), name="FolioPages")
    k.box((0.036, 0.340, 0.056), (fx - 0.124, fy + 0.010, fz), folio, bevel=0.007, rot=(6.0, 4.0, -5.0), name="FolioSpine")
    for cx in (-0.115, 0.115):
        for cy in (-0.145, 0.145):
            k.box((0.042, 0.042, 0.056), (fx + cx, fy + cy, fz), brass, bevel=0.004, rot=(6.0, 4.0, -5.0), name="FolioCorner")
    k.box((0.022, 0.052, 0.058), (fx + 0.132, fy, fz), brass, bevel=0.003, rot=(6.0, 4.0, -5.0), name="FolioClasp")
    # Small pale yellow customs tag peeking cleanly from the upper front edge of the folio
    k.box((0.055, 0.088, 0.004), (fx + 0.075, fy + 0.175, fz - 0.004), yellow_tag, bevel=0.001, rot=(8.0, 12.0, -14.0), name="CustomsTag")

    # Right arm (sg = +1.0): holding his slim ash-wood walking cane resting lightly on the floor
    grip_r, _fr = _bent_arm(k, sc, 1.0, (-0.040, 1.115, 0.215), (0.095, 0.905, 0.228), m["coat"], m["shirt"], m["skin"], (-0.25, -0.35, -1.0), curl=1.15)
    cx_top, cy_top, cz_top = grip_r[0] + 0.008, grip_r[1] + 0.008, grip_r[2] - 0.004
    cx_bot, cz_bot = cx_top + 0.048, cz_top + 0.020
    k.tube([(cx_bot, 0.012, cz_bot), (cx_top, cy_top, cz_top)], 0.0115, ash_wood, segs=10, radii=[0.0095, 0.0125], name="CaneShaft")
    k.cyl(0.010, 0.010, 0.028, (cx_bot, 0.014, cz_bot), brass, segs=10, name="CaneFerrule")
    # Classic curved crook handle passing squarely through the right hand
    k.tube([
        (cx_top, cy_top - 0.006, cz_top),
        (cx_top - 0.008, cy_top + 0.030, cz_top),
        (cx_top - 0.044, cy_top + 0.042, cz_top),
        (cx_top - 0.082, cy_top + 0.028, cz_top),
        (cx_top - 0.098, cy_top + 0.002, cz_top),
    ], 0.0125, ash_wood, segs=8, name="CaneCrook")
    k.cyl(0.0135, 0.0135, 0.016, (cx_top, cy_top - 0.028, cz_top), brass, segs=10, name="CaneCollar")

    _head(k, sc, m, hair="receding", beard=True, specs="wire", portrait=True)
    _stand(k, 1.765)
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_wilmarth(out_path):
    """Prof. Albert N. Wilmarth, Literature & Folklore: lean, in a green-brown tweed jacket with leather
    elbow patches over a wool vest and tie, a briar pipe in his right hand and folded field
    correspondence held up in his left. 1.81 m."""
    k = Kit()
    sc = Scholar(width=0.96, depth=0.95, jaw=0.95)
    m = _face_mats("Wilmarth", (0.75, 0.57, 0.46), (0.62, 0.41, 0.37), (0.16, 0.085, 0.045), (0.34, 0.20, 0.11), (0.22, 0.26, 0.16), (0.10, 0.07, 0.05), rim_metal=False)
    m["coat"] = mat("WilmarthTweed", rough=0.93, tex=tex_tweed("wilmarth_tweed", (0.135, 0.130, 0.075), (0.31, 0.29, 0.17), seed=17), normal_strength=0.8)
    m["vest"] = mat("WilmarthVest", rough=0.90, tex=tex_cloth("wilmarth_vest", (0.25, 0.165, 0.065), (0.40, 0.28, 0.12), threads=24))
    m["trousers"] = mat("WilmarthTrousers", rough=0.91, tex=tex_cloth("wilmarth_trousers", (0.15, 0.125, 0.10), (0.26, 0.225, 0.185)))
    m["shirt"] = mat("WilmarthShirt", rough=0.80, tex=tex_cloth("wilmarth_shirt", (0.66, 0.66, 0.62), (0.82, 0.82, 0.78), threads=48))
    m["tie"] = mat("WilmarthTie", rough=0.74, tex=tex_cloth("wilmarth_tie", (0.07, 0.17, 0.12), (0.14, 0.29, 0.20), threads=40))
    m["shoe"] = mat("WilmarthShoe", rough=0.40, tex=tex_leather("wilmarth_shoe", (0.14, 0.075, 0.045), (0.29, 0.16, 0.095)), normal_strength=0.35)
    patch = mat("WilmarthPatch", rough=0.60, tex=tex_leather("wilmarth_patch", (0.20, 0.115, 0.065), (0.36, 0.22, 0.125)))
    briar = mat("WilmarthBriar", (0.30, 0.13, 0.07), rough=0.42)
    stem = mat("WilmarthPipeStem", (0.04, 0.035, 0.03), rough=0.35)
    ember = mat("WilmarthPipeAsh", (0.10, 0.09, 0.085), rough=0.95)
    paper = mat("WilmarthLetter", (0.84, 0.79, 0.65), rough=0.92)
    ink = mat("WilmarthInk", (0.16, 0.15, 0.20), rough=0.9)
    wax = mat("WilmarthSeal", (0.10, 0.36, 0.17), rough=0.5)

    _legs_and_trunk(k, sc, m)

    # right hand: the briar, held at the chest between puffs
    grip, _f = _bent_arm(k, sc, 1.0, (-0.030, 1.100, 0.222), (0.128, 1.290, 0.150), m["coat"], m["shirt"], m["skin"], (-0.30, 0.10, -1.0), patch=patch, curl=1.0)
    bowl = _add(grip, (0.012, 0.022, -0.004))
    k.lathe([(0.0, -0.022), (0.013, -0.022), (0.019, -0.010), (0.020, 0.014), (0.017, 0.020), (0.013, 0.020), (0.013, 0.010), (0.0, 0.010)], bowl, briar, segs=12, name="PipeBowl")
    k.cyl(0.0125, 0.0125, 0.003, _add(bowl, (0.0, 0.011, 0.0)), ember, segs=10, name="PipeAsh")
    shank = _add(bowl, (-0.010, -0.014, -0.006))
    k.tube([shank, _add(shank, (-0.030, 0.012, -0.012)), _add(shank, (-0.064, 0.036, -0.026)), _add(shank, (-0.092, 0.060, -0.036))], 0.006, briar, segs=7,
           radii=[0.0075, 0.0065, 0.0052, 0.0042], name="PipeShank")
    tip = _add(shank, (-0.092, 0.060, -0.036))
    k.tube([tip, _add(tip, (-0.030, 0.022, -0.010)), _add(tip, (-0.052, 0.034, -0.016))], 0.004, stem, segs=6, radii=[0.0042, 0.0036, 0.0046], name="PipeStem")

    # left hand: Akeley's letters, folded in three and held up where the lamplight falls on them
    grip, _f = _bent_arm(k, sc, -1.0, (-0.040, 1.100, 0.222), (0.165, 1.185, 0.150), m["coat"], m["shirt"], m["skin"], (0.20, 1.0, 0.30), patch=patch, curl=1.1)
    lc = _add(grip, (0.012, 0.085, 0.006))
    k.uv_scale = 6.0
    for i, (dx, tilt, yaw) in enumerate([(0.0, 14.0, -8.0), (0.007, 17.0, -3.0), (0.014, 11.0, -12.0)]):
        k.box((0.004, 0.215 - i * 0.012, 0.118 - i * 0.006), (lc[0] - dx, lc[1] + i * 0.006, lc[2] + i * 0.004), paper, bevel=0.001, rot=(0, yaw, tilt), name="Letter")
    for row in range(6):
        k.box((0.0012, 0.0040, 0.080 - (row % 3) * 0.012), (lc[0] + 0.0028 + (0.050 - row * 0.018) * math.sin(math.radians(-14.0)), lc[1] + 0.050 - row * 0.018, lc[2] - 0.006),
              ink, bevel=0.0, rot=(0, -8.0, 14.0), name="LetterLines")
    k.lathe([(0.0, 0.0), (0.011, 0.0), (0.012, 0.002), (0.007, 0.004), (0.0, 0.0045)], (lc[0] + 0.004 + 0.070 * math.sin(math.radians(14.0)), lc[1] - 0.074, lc[2] + 0.020), wax, segs=10,
            rot=(0, 0, -76), name="LetterSeal")

    _head(k, sc, m, hair="parted", specs="horn")
    _stand(k, 1.810)
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_pabodie(out_path):
    """Prof. Frank H. Pabodie, Engineering: thick-set and moustached, in a heavy checked flannel work-coat
    over a waistcoat, drafting calipers in the breast pocket, and rolled blue-line drill blueprints
    carried in the crook of his left arm. 1.83 m."""
    k = Kit()
    sc = Scholar(width=1.09, depth=1.10, hem=0.60, belly=0.022, jaw=1.07)
    m = _face_mats("Pabodie", (0.74, 0.52, 0.42), (0.60, 0.38, 0.34), (0.21, 0.17, 0.13), (0.42, 0.37, 0.31), (0.16, 0.20, 0.26), (0.62, 0.64, 0.66))
    m["coat"] = mat("PabodieFlannel", rough=0.95, tex=tex_plaid("pabodie_flannel", (0.105, 0.085, 0.070), (0.30, 0.215, 0.145), (0.34, 0.10, 0.07)), normal_strength=0.8)
    m["lapel"] = mat("PabodieCollar", rough=0.94, tex=tex_cloth("pabodie_collar", (0.13, 0.10, 0.075), (0.23, 0.18, 0.13), threads=20))
    m["vest"] = mat("PabodieWaistcoat", rough=0.90, tex=tex_cloth("pabodie_vest", (0.115, 0.115, 0.115), (0.215, 0.215, 0.21), threads=36))
    m["trousers"] = mat("PabodieTrousers", rough=0.93, tex=tex_cloth("pabodie_trousers", (0.115, 0.095, 0.075), (0.215, 0.185, 0.15), threads=24))
    m["shirt"] = mat("PabodieShirt", rough=0.82, tex=tex_cloth("pabodie_shirt", (0.55, 0.60, 0.66), (0.72, 0.77, 0.82), threads=48))
    m["tie"] = mat("PabodieTie", rough=0.76, tex=tex_cloth("pabodie_tie", (0.24, 0.075, 0.05), (0.38, 0.14, 0.09), threads=40))
    m["shoe"] = mat("PabodieBoot", rough=0.52, tex=tex_leather("pabodie_boot", (0.10, 0.055, 0.035), (0.23, 0.13, 0.08)), normal_strength=0.4)
    steel = mat("PabodieSteel", (0.74, 0.77, 0.80), rough=0.32, metal=0.85)
    brass = mat("PabodieBrass", (0.84, 0.67, 0.32), rough=0.30, metal=0.9)
    blue = mat("PabodieBlueprint", (0.115, 0.235, 0.47), rough=0.88)
    paper = mat("PabodiePaper", (0.86, 0.87, 0.84), rough=0.9)

    _legs_and_trunk(k, sc, m, pocket_square=False)
    # breast pocket on the right of his chest, with the calipers standing out of it
    T = sc.torso
    pk = T(58.0, 1.255, 1.035)
    k.box((0.014, 0.014, 0.078), (pk[0], 1.262, pk[2]), m["lapel"], bevel=0.003, rot=(0, -50, 0), name="BreastPocketWelt")
    for i, (lean, dz) in enumerate([(7.0, -0.010), (-7.0, 0.010)]):
        k.box((0.0040, 0.118, 0.0075), (pk[0] + 0.004, 1.305, pk[2] + dz * 0.6), steel, bevel=0.001, rot=(lean, -50, 0), name="CaliperLeg")
    k.cyl(0.0085, 0.0085, 0.010, (pk[0] + 0.005, 1.364, pk[2]), brass, segs=10, rot=(0, -50, 90), name="CaliperHinge")
    k.cyl(0.0034, 0.0034, 0.020, (pk[0] + 0.005, 1.380, pk[2]), brass, segs=6, name="CaliperStem")

    _hanging_arm(k, sc, 1.0, m["coat"], m["shirt"], m["skin"], m["horn"])
    # left arm bent to carry three rolled blue-line sheets against the shoulder
    grip, _f = _bent_arm(k, sc, -1.0, (-0.045, 1.105, 0.242), (0.165, 1.030, 0.218), m["coat"], m["shirt"], m["skin"], (-0.45, 1.0, 0.25), curl=1.15)
    k.uv_scale = 6.0
    base = _add(grip, (0.004, -0.060, 0.0))
    for i, (ox, oz, length, r, lean_x, lean_z) in enumerate([(0.0, 0.0, 0.70, 0.028, -0.21, -0.02), (0.030, 0.034, 0.62, 0.023, -0.17, 0.03), (-0.026, 0.030, 0.66, 0.021, -0.25, 0.05)]):
        a = _add(base, (ox, -0.03 * i, oz))
        d = _norm((lean_x, 1.0, lean_z))
        b = _add(a, d, length)
        k.tube([a, _lerp(a, b, 0.5), b], r, blue, segs=10, name="BlueprintRoll")
        k.tube([_add(a, d, -0.006), _lerp(a, b, 0.5), _add(b, d, 0.006)], r * 0.80, paper, segs=10, name="BlueprintCore")
        k.tube([_lerp(a, b, 0.30), _lerp(a, b, 0.315)], r + 0.0015, paper, segs=10, name="BlueprintBand")

    _head(k, sc, m, hair="cropped", moustache=True, specs="steel")
    _stand(k, 1.830)
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_gedney(out_path):
    """Arthur Gedney, graduate student: slight, gentle and tired, in a damp dark-slate wool overcoat
    with an unbuttoned collar and thin knitted driving gloves, clutching Dyer's glacial strata
    volume (with a pale ribbon bookmark) carefully before him in both hands. 1.75 m."""
    k = Kit()
    sc = Scholar(width=0.93, depth=0.94, hem=0.50, belly=0.0, jaw=0.92, open_front=0.55)
    m = _face_mats(
        "Gedney",
        skin=(0.60, 0.44, 0.36),
        lip=(0.40, 0.21, 0.19),
        hair_dark=(0.11, 0.080, 0.060),
        hair_light=(0.24, 0.175, 0.132),
        iris=(0.11, 0.16, 0.21),
        rim=(0.5, 0.5, 0.5),
    )
    # Damp wool overcoat (slightly cooler/darker charcoal-slate with subtle rain-dampened sheen)
    m["coat"] = mat("GedneyOvercoat", rough=0.76, tex=tex_cloth("gedney_overcoat", (0.068, 0.078, 0.092), (0.145, 0.158, 0.178), threads=34), normal_strength=0.80)
    m["lapel"] = mat("GedneyOvercoatLapel", rough=0.80, tex=tex_cloth("gedney_lapel", (0.060, 0.070, 0.084), (0.135, 0.148, 0.168), threads=34), normal_strength=0.80)
    m["vest"] = mat("GedneySweater", rough=0.94, tex=tex_cloth("gedney_sweater", (0.16, 0.145, 0.125), (0.26, 0.235, 0.205), threads=22))
    m["trousers"] = mat("GedneyTrousers", rough=0.92, tex=tex_cloth("gedney_trousers", (0.10, 0.098, 0.095), (0.19, 0.18, 0.17), threads=34))
    m["shirt"] = mat("GedneyShirt", rough=0.82, tex=tex_cloth("gedney_shirt", (0.64, 0.62, 0.57), (0.78, 0.76, 0.71), threads=48))
    m["tie"] = mat("GedneyTie", rough=0.78, tex=tex_cloth("gedney_tie", (0.15, 0.11, 0.10), (0.24, 0.17, 0.15), threads=38))
    m["shoe"] = mat("GedneyShoe", rough=0.40, tex=tex_leather("gedney_shoe", (0.075, 0.048, 0.035), (0.17, 0.11, 0.078)), normal_strength=0.38)
    glove = mat("GedneyGlove", rough=0.95, tex=tex_cloth("gedney_glove", (0.21, 0.19, 0.165), (0.34, 0.31, 0.27), threads=18), normal_strength=0.70)
    book_cover = mat("GedneyBookCover", rough=0.70, tex=tex_cloth("gedney_book", (0.09, 0.17, 0.15), (0.16, 0.26, 0.23), threads=30))
    pages = mat("GedneyBookPages", (0.78, 0.73, 0.60), rough=0.92)
    ribbon = mat("GedneyRibbon", (0.28, 0.23, 0.18), rough=0.96)
    gilt = mat("GedneyBookGilt", (0.80, 0.65, 0.34), rough=0.30, metal=0.88)

    _legs_and_trunk(k, sc, m, pocket_square=False)

    # Both gloved hands hold Dyer's glacial strata volume carefully against his chest
    for sg in (1.0, -1.0):
        _bent_arm(k, sc, sg, (-0.085, 1.125, 0.210), (0.118, 1.055, 0.155), m["coat"], m["shirt"], glove, (0.12, 0.14, -1.0), curl=0.92)
        # Subtle knitted glove wrist cuff centered cleanly at the wrist joint
        k.lathe([(0.031, -0.018), (0.037, -0.012), (0.037, 0.012), (0.031, 0.018)], (0.118, 1.055, 0.155 * sg), glove, segs=12, rot=(0, 0, -52), name="GloveCuff")
    k.uv_scale = 7.0
    k.box((0.044, 0.275, 0.210), (0.222, 1.095, 0.0), book_cover, bevel=0.006, rot=(0, 0, 11), name="StrataBook")
    k.box((0.032, 0.262, 0.202), (0.226, 1.095, 0.0), pages, bevel=0.003, rot=(0, 0, 11), name="StrataPages")
    k.box((0.048, 0.278, 0.030), (0.220, 1.095, 0.0), book_cover, bevel=0.006, rot=(0, 0, 11), name="StrataSpine")
    k.box((0.004, 0.036, 0.105), (0.248 - 0.055 * math.sin(math.radians(11.0)), 1.150, 0.0), gilt, bevel=0.001, rot=(0, 0, 11), name="StrataTitle")
    # Dull aged cloth bookmark ribbon hanging softly just below the page block
    k.tube([(0.232, 0.968, 0.022), (0.235, 0.946, 0.024), (0.233, 0.922, 0.028)], 0.0032, ribbon, segs=6, name="PageRibbon")

    _head(k, sc, m, hair="parted", beard=False, moustache=False, specs=None, portrait=True)
    _stand(k, 1.750)
    return k.finish(out_path)


# ===========================================================================
# Northwing Study: gear and commission props
# ===========================================================================
SEALS = {
    "Armitage": (0.52, 0.065, 0.055),   # oxblood, the Library
    "Pabodie": (0.095, 0.21, 0.47),     # engineer's blue
    "Wilmarth": (0.085, 0.34, 0.155),   # folklore green
}


def _seal_mat(who):
    return mat("RpgSeal" + who, SEALS[who], rough=0.50)


def build_commission_board(out_path):
    """Faculty commission board (wall piece): a mahogany frame holding a green baize board with three
    commissions under wax seals (oxblood for Armitage, blue for Pabodie, green for Wilmarth), over
    three rows of faculty pigeonholes. 1.30 wide, 1.46 tall, 0.15 deep; back on z = 0, centred on y = 0."""
    k = Kit()
    k.uv_scale = 3.0
    mah = M("Mahogany")
    wal = M("Walnut")
    brass = M("Brass")
    paper = M("Paper")
    W, H = 1.30, 1.46
    top, bot = H * 0.5, -H * 0.5
    k.box((W - 0.04, H - 0.04, 0.030), (0.0, 0.0, 0.015), wal, bevel=0.004, name="BackBoard")
    # frame: stiles, rails and a moulded cornice
    for sx in (-1, 1):
        k.box((0.075, H, 0.150), (sx * (W * 0.5 - 0.0375), 0.0, 0.075), mah, bevel=0.012, name="Stile")
    k.box((W, 0.075, 0.150), (0.0, top - 0.0375, 0.075), mah, bevel=0.012, name="TopRail")
    k.box((W, 0.075, 0.150), (0.0, bot + 0.0375, 0.075), mah, bevel=0.012, name="BottomRail")
    k.box((W + 0.10, 0.045, 0.185), (0.0, top + 0.020, 0.0925), mah, bevel=0.014, name="Cornice")
    k.box((W + 0.04, 0.030, 0.165), (0.0, top - 0.012, 0.0825), wal, bevel=0.008, name="CorniceBed")
    k.box((W + 0.06, 0.035, 0.170), (0.0, bot - 0.010, 0.085), mah, bevel=0.012, name="Apron")
    mid_y = 0.02  # the rail between the baize board above and the pigeonholes below
    k.box((W - 0.15, 0.055, 0.140), (0.0, mid_y, 0.070), mah, bevel=0.010, name="MidRail")

    # ---- the commission board: baize, a brass title plate, three sealed commissions
    board_h = top - 0.075 - (mid_y + 0.0275)
    board_cy = mid_y + 0.0275 + board_h * 0.5
    k.box((W - 0.15, board_h, 0.012), (0.0, board_cy, 0.040), M("Baize"), bevel=0.0, name="Baize")
    k.box((0.52, 0.060, 0.008), (0.0, top - 0.075 - 0.050, 0.050), brass, bevel=0.003, name="TitlePlate")
    for i, who in enumerate(("Armitage", "Pabodie", "Wilmarth")):
        x = (i - 1) * 0.36
        tilt = (-3.0, 2.0, -1.5)[i]
        cy = board_cy - 0.050
        k.box((0.250, 0.330, 0.004), (x, cy, 0.050), paper, bevel=0.001, rot=(0, 0, tilt), name="Commission")
        k.box((0.250, 0.060, 0.003), (x, cy + 0.100, 0.0535), M("Ivory"), bevel=0.001, rot=(0, 0, tilt), name="CommissionFold")
        for row in range(4):
            k.box((0.170 - (row % 2) * 0.03, 0.0065, 0.0012), (x - 0.01, cy + 0.040 - row * 0.034, 0.0528), M("BookBlack"), bevel=0.0, rot=(0, 0, tilt), name="CommissionLines")
        # the patron's seal over two ribbon tails, and the brass pin the paper hangs from
        sm = _seal_mat(who)
        for rx, rrot in ((-0.022, 12.0), (0.020, -9.0)):
            k.box((0.030, 0.105, 0.0025), (x + 0.060 + rx, cy - 0.165, 0.0545), sm, bevel=0.0008, rot=(0, 0, rrot + tilt), name="SealRibbon")
        k.lathe([(0.0, 0.0), (0.036, 0.0), (0.040, 0.004), (0.031, 0.010), (0.022, 0.0115), (0.022, 0.008), (0.0, 0.008)], (x + 0.060, cy - 0.108, 0.0540), sm, segs=14,
                rot=(90, 0, 0), name="WaxSeal")
        k.sphere(0.010, (x, cy + 0.150, 0.058), brass, scale=(1, 1, 0.6), segs=8, rings=5, name="Pin")
        k.box((0.150, 0.030, 0.006), (x, mid_y + 0.0275 + 0.034, 0.049), brass, bevel=0.002, name="NamePlate")

    # ---- the pigeonholes: three rows of five, some with post waiting in them
    hole_top = mid_y - 0.0275
    hole_bot = bot + 0.075
    hole_h = hole_top - hole_bot
    inner_w = W - 0.15
    k.box((inner_w, hole_h, 0.006), (0.0, (hole_top + hole_bot) * 0.5, 0.034), M("Soot"), bevel=0.0, name="HoleBack")
    rows, cols = 3, 5
    for r in range(1, rows):
        k.box((inner_w, 0.014, 0.110), (0.0, hole_bot + hole_h * r / rows, 0.085), mah, bevel=0.003, name="Shelf")
    for c in range(1, cols):
        k.box((0.014, hole_h, 0.110), (-inner_w * 0.5 + inner_w * c / cols, (hole_top + hole_bot) * 0.5, 0.085), mah, bevel=0.003, name="Divider")
    cw, rh = inner_w / cols, hole_h / rows
    fill = {(0, 0): "letters", (0, 2): "roll", (0, 3): "letters", (1, 1): "letters", (1, 3): "roll", (1, 4): "letters", (2, 0): "roll", (2, 2): "letters", (2, 4): "letters"}
    seal_of = {(0, 0): "Armitage", (1, 1): "Pabodie", (2, 2): "Wilmarth", (1, 4): "Armitage", (0, 3): "Wilmarth", (2, 4): "Pabodie"}
    for r in range(rows):
        for c in range(cols):
            cx = -inner_w * 0.5 + cw * (c + 0.5)
            floor_y = hole_top - rh * (r + 1) + 0.008
            k.box((cw * 0.42, 0.016, 0.004), (cx, floor_y + rh - 0.034, 0.142), brass, bevel=0.001, name="HoleLabel")
            kind = fill.get((r, c))
            if kind == "letters":
                for j in range(3):
                    k.box((cw * 0.62, 0.006, 0.120), (cx + (j - 1) * 0.008, floor_y + 0.006 + j * 0.0075, 0.092 + j * 0.006), paper if j != 1 else M("Ivory"), bevel=0.001,
                          rot=(0, (j - 1) * 5.0, 0), name="HoleLetter")
                if (r, c) in seal_of:
                    k.lathe([(0.0, 0.0), (0.015, 0.0), (0.017, 0.002), (0.011, 0.005), (0.0, 0.005)], (cx + 0.02, floor_y + 0.030, 0.118), _seal_mat(seal_of[(r, c)]), segs=10, name="HoleSeal")
            elif kind == "roll":
                k.cyl(0.021, 0.021, 0.130, (cx - 0.02, floor_y + 0.022, 0.092), paper, segs=10, rot=(90, 0, 0), name="HoleRoll")
                k.cyl(0.0225, 0.0225, 0.014, (cx - 0.02, floor_y + 0.022, 0.118), _seal_mat(("Pabodie", "Armitage", "Wilmarth")[r]), segs=10, rot=(90, 0, 0), name="RollBand")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_condenser_lens(out_path):
    """Optical workbench: a narrow oak bench with one drawer, carrying a brass stand with three ground
    condenser lenses in ring mounts, the carbide lamp they were cut for, a jeweller's loupe, a
    fitted lens case and a chamois. Footprint 0.86 x 0.46 (z -0.23..0.23); 1.37 tall."""
    k = Kit()
    k.uv_scale = 3.0
    oak = M("Oak")
    brass = M("Brass")
    glass = M("Glass")
    top_y = 0.86
    k.box((0.86, 0.040, 0.46), (0.0, top_y - 0.020, 0.0), oak, bevel=0.010, name="BenchTop")
    k.box((0.76, 0.110, 0.38), (0.0, top_y - 0.095, 0.0), oak, bevel=0.006, name="Apron")
    drawer_front(k, 0.40, 0.080, (0.0, top_y - 0.095, 0.196), M("Walnut"), pull="knob", name="Drawer")
    for sx in (-1, 1):
        for sz in (-1, 1):
            turned_leg(k, sx * 0.36, sz * 0.17, top_y - 0.15, oak, top_r=0.030, name="Leg")
        k.box((0.030, 0.030, 0.34), (sx * 0.36, 0.16, 0.0), oak, bevel=0.006, name="SideStretcher")
    k.box((0.72, 0.028, 0.030), (0.0, 0.16, 0.0), oak, bevel=0.006, name="Stretcher")
    k.box((0.80, 0.004, 0.40), (0.0, top_y + 0.002, 0.0), M("Baize"), bevel=0.0, name="BenchCloth")

    # the brass optical stand: a rail on two feet, three lenses of falling size riding on it
    y0 = top_y + 0.004
    k.uv_scale = 6.0
    for sx in (-1, 1):
        k.lathe([(0.0, 0.0), (0.048, 0.0), (0.052, 0.008), (0.030, 0.018), (0.014, 0.030), (0.012, 0.060), (0.0, 0.060)], (sx * 0.20 - 0.08, y0, -0.06), brass, segs=14, name="RailFoot")
    k.box((0.50, 0.016, 0.026), (-0.08, y0 + 0.064, -0.06), brass, bevel=0.004, name="Rail")
    for i, (x, r, post) in enumerate([(-0.25, 0.092, 0.150), (-0.08, 0.070, 0.135), (0.07, 0.050, 0.115)]):
        k.box((0.040, 0.030, 0.040), (x, y0 + 0.076, -0.06), brass, bevel=0.005, name="Carriage")
        k.sphere(0.008, (x, y0 + 0.076, -0.036), brass, segs=8, rings=5, name="ClampScrew")
        k.cyl(0.0065, 0.0065, post, (x, y0 + 0.090 + post * 0.5, -0.06), brass, segs=8, name="Post")
        cy = y0 + 0.090 + post + r
        k.torus(r, 0.0075, (x, cy, -0.06), brass, rot=(90, 0, 0), segs=24, tube=7, name="LensRing")
        k.sphere(r * 0.985, (x, cy, -0.06), glass, scale=(1.0, 1.0, 0.16), segs=20, rings=10, name="CondenserLens")
        k.sphere(0.0065, (x, cy + r + 0.008, -0.06), brass, segs=8, rings=5, name="RingScrew")
    # the carbide lamp: water tank over the generator, reflector turned to the lenses
    lx, lz = 0.27, -0.07
    k.lathe([(0.0, 0.0), (0.046, 0.0), (0.050, 0.008), (0.050, 0.070), (0.044, 0.078), (0.040, 0.086), (0.044, 0.094), (0.044, 0.150), (0.036, 0.162), (0.012, 0.168), (0.010, 0.182), (0.0, 0.184)],
            (lx, y0, lz), brass, segs=16, name="CarbideLamp")
    k.cyl(0.012, 0.012, 0.012, (lx, y0 + 0.176, lz), M("Iron"), segs=8, name="WaterValve")
    k.lathe([(0.0, 0.0), (0.016, 0.0), (0.030, 0.014), (0.056, 0.034), (0.060, 0.040), (0.054, 0.040), (0.028, 0.020), (0.0, 0.008)], (lx - 0.046, y0 + 0.120, lz), M("Silver"), segs=16,
            rot=(0, 0, 90), name="Reflector")
    k.tube([(lx + 0.046, y0 + 0.060, lz), (lx + 0.072, y0 + 0.090, lz), (lx + 0.046, y0 + 0.130, lz)], 0.006, brass, segs=6, name="LampHandle")
    # jeweller's loupe, the fitted case with two spare lenses, and a chamois
    k.lathe([(0.0, 0.0), (0.024, 0.0), (0.026, 0.004), (0.020, 0.032), (0.016, 0.034), (0.016, 0.030), (0.0, 0.030)], (-0.30, y0, 0.11), M("Bakelite"), segs=14, name="Loupe")
    k.cyl(0.0155, 0.0155, 0.003, (-0.30, y0 + 0.033, 0.11), glass, segs=12, name="LoupeGlass")
    k.box((0.200, 0.036, 0.120), (0.02, y0 + 0.018, 0.12), M("LeatherBrown"), bevel=0.006, rot=(0, -8, 0), name="LensCase")
    k.box((0.184, 0.006, 0.104), (0.02, y0 + 0.037, 0.12), M("Velvet"), bevel=0.001, rot=(0, -8, 0), name="CaseLining")
    k.box((0.200, 0.120, 0.012), (0.012, y0 + 0.088, 0.058), M("LeatherBrown"), bevel=0.004, rot=(-14, -8, 0), name="CaseLid")
    for dx, r in ((-0.045, 0.034), (0.045, 0.028)):
        k.sphere(r, (0.02 + dx, y0 + 0.043, 0.12 + dx * 0.14), glass, scale=(1.0, 0.22, 1.0), segs=14, rings=8, name="SpareLens")
        k.torus(r, 0.003, (0.02 + dx, y0 + 0.042, 0.12 + dx * 0.14), brass, segs=16, tube=5, name="SpareRim")
    k.box((0.150, 0.006, 0.110), (0.27, y0 + 0.003, 0.12), M("RadioCloth"), bevel=0.002, rot=(0, 18, 0), name="Chamois")
    # gear tiers II and III (Godot shows each group once the Carbide Condenser Lens reaches that tier):
    # a further ground element in its own mount, standing in front of the rail
    for tier, x, r, post in ((2, -0.165, 0.046, 0.060), (3, 0.005, 0.038, 0.045)):
        k.group("Tier%d" % tier)
        k.lathe([(0.0, 0.0), (0.030, 0.0), (0.033, 0.006), (0.014, 0.014), (0.0075, 0.022), (0.0, 0.022)], (x, y0, 0.005), brass, segs=12, name="TierFoot")
        k.cyl(0.0060, 0.0060, post, (x, y0 + 0.020 + post * 0.5, 0.005), brass, segs=8, name="TierPost")
        cy = y0 + 0.020 + post + r
        k.torus(r, 0.0070, (x, cy, 0.005), brass, rot=(90, 0, 0), segs=20, tube=6, name="TierLensRing")
        k.sphere(r * 0.985, (x, cy, 0.005), glass, scale=(1.0, 1.0, 0.18), segs=16, rings=8, name="TierLens")
        k.sphere(0.0060, (x, cy + r + 0.007, 0.005), brass, segs=8, rings=5, name="TierRingScrew")
        if tier == 3:
            # the finished train gets a polished brass hood on the lamp's reflector
            k.lathe([(0.062, 0.0), (0.066, 0.002), (0.066, 0.030), (0.062, 0.032)], (lx - 0.086, y0 + 0.120, lz), brass, segs=16, rot=(0, 0, 90), name="TierLampHood")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_ice_pick_rack(out_path):
    """Oak wall rack (wall piece) holding Pabodie's tempered-steel ice pick on two brass hooks, with a
    whetstone on the ledge beneath and a pair of calipers on a peg. 1.06 wide, 0.56 tall, 0.14 deep;
    back on z = 0, centred on y = 0."""
    k = Kit()
    k.uv_scale = 3.0
    oak = M("Oak")
    brass = M("Brass")
    steel = M("Silver")
    k.box((1.00, 0.44, 0.030), (0.0, 0.04, 0.015), oak, bevel=0.010, name="BackBoard")
    k.box((1.06, 0.050, 0.050), (0.0, 0.275, 0.025), M("Walnut"), bevel=0.010, name="TopMoulding")
    k.box((1.06, 0.030, 0.140), (0.0, -0.195, 0.070), oak, bevel=0.008, name="Ledge")
    for sx in (-1, 1):
        k.extrude([(0.0, 0.0), (0.0, -0.085), (0.020, -0.085), (0.100, -0.012), (0.100, 0.0)], 0.024, (sx * 0.44, -0.210, 0.012), M("Walnut"), bevel=0.004, rot=(0, -90, 0), name="LedgeBracket")
        k.sphere(0.012, (sx * 0.46, 0.215, 0.032), brass, scale=(1, 1, 0.5), segs=8, rings=5, name="WallScrew")
    k.box((0.30, 0.040, 0.004), (0.0, 0.215, 0.032), brass, bevel=0.002, name="NamePlate")
    # the pick lies across two hooks: ash shaft, steel head with pick and adze, a spike at the foot
    py, pz = 0.085, 0.072
    for hx in (-0.25, 0.22):
        k.tube([(hx, py + 0.030, 0.030), (hx, py - 0.004, 0.046), (hx, py - 0.030, pz), (hx, py - 0.012, pz + 0.034), (hx, py + 0.018, pz + 0.036)], 0.0075, brass, segs=6, name="Hook")
        k.cyl(0.020, 0.020, 0.006, (hx, py + 0.030, 0.033), brass, segs=10, rot=(90, 0, 0), name="HookRose")
    k.cyl(0.017, 0.015, 0.74, (0.0, py, pz), M("CrateWood"), segs=10, rot=(0, 0, 90), name="PickShaft")
    k.cyl(0.019, 0.019, 0.050, (0.345, py, pz), steel, segs=10, rot=(0, 0, 90), name="HeadFerrule")
    k.extrude([(-0.150, -0.004), (-0.060, 0.022), (0.0, 0.026), (0.060, 0.024), (0.118, 0.040), (0.126, -0.030), (0.060, -0.016), (0.0, -0.020), (-0.060, -0.016)], 0.020,
              (0.385, py, pz), steel, bevel=0.004, rot=(0, 0, 90), name="PickHead")
    k.cyl(0.017, 0.012, 0.045, (-0.392, py, pz), steel, segs=10, rot=(0, 0, 90), name="SpikeFerrule")
    k.cyl(0.011, 0.001, 0.085, (-0.455, py, pz), steel, segs=8, rot=(0, 0, 90), name="Spike")
    k.torus(0.050, 0.006, (-0.14, py - 0.045, pz + 0.004), M("LeatherBrown"), rot=(90, 0, 0), segs=16, tube=6, name="WristLoop")
    # whetstone in its oiled box on the ledge, and calipers hanging from a peg
    k.box((0.230, 0.034, 0.075), (-0.24, -0.163, 0.072), M("Walnut"), bevel=0.005, rot=(0, 5, 0), name="StoneBox")
    k.box((0.200, 0.022, 0.052), (-0.24, -0.140, 0.072), M("StoneDark"), bevel=0.004, rot=(0, 5, 0), name="Whetstone")
    k.cyl(0.024, 0.020, 0.050, (-0.03, -0.155, 0.085), brass, segs=12, name="OilCan")
    k.tube([(-0.03, -0.130, 0.085), (-0.03, -0.100, 0.085), (0.010, -0.080, 0.090)], 0.004, brass, segs=5, radii=[0.006, 0.004, 0.002], name="OilSpout")
    cx, cy = 0.33, -0.045
    k.cyl(0.006, 0.006, 0.050, (cx, cy + 0.010, 0.045), brass, segs=6, rot=(90, 0, 0), name="Peg")
    for lean in (11.0, -11.0):
        off = math.sin(math.radians(lean)) * 0.060
        k.box((0.009, 0.130, 0.005), (cx + off, cy - 0.058, 0.058), steel, bevel=0.0015, rot=(0, 0, lean), name="CaliperLeg")
    k.cyl(0.013, 0.013, 0.010, (cx, cy + 0.004, 0.058), brass, segs=10, rot=(90, 0, 0), name="CaliperHinge")
    k.tube([(cx - 0.020, cy - 0.050, 0.060), (cx, cy - 0.060, 0.062), (cx + 0.020, cy - 0.050, 0.060)], 0.002, brass, segs=4, name="CaliperArc")
    # gear tiers II and III (shown as the Tempered Ice Pick is upgraded): a bright tempered edge laid along
    # the pick and adze, then a second polish, a brass collar and a spare point on the ledge
    bright = mat("RpgTemperedSteel", (0.93, 0.95, 0.98), rough=0.10, metal=1.0)
    k.group("Tier2")
    k.box((0.0040, 0.150, 0.0235), (0.385 + 0.012, py - 0.078, pz), bright, bevel=0.001, rot=(0, 0, -8), name="TierPickEdge")
    k.box((0.0040, 0.085, 0.0235), (0.385 - 0.030, py + 0.078, pz), bright, bevel=0.001, rot=(0, 0, 4), name="TierAdzeEdge")
    k.group("Tier3")
    k.box((0.090, 0.0050, 0.0245), (0.385, py + 0.120, pz), bright, bevel=0.001, name="TierAdzeLip")
    k.cyl(0.0205, 0.0205, 0.014, (0.300, py, pz), brass, segs=12, rot=(0, 0, 90), name="TierCollar")
    k.cyl(0.011, 0.001, 0.110, (0.14, -0.168, 0.105), bright, segs=8, rot=(0, 20, 90), name="TierSparePoint")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_darkroom_rack(out_path):
    """Darkroom drying stand: an oak stand with a line of clipped glass negatives drying between two
    uprights, a grooved rack of plates on the shelf below, and an enamel tray under an amber
    safelight on the top. Footprint 0.82 x 0.44 (z -0.22..0.22); 1.56 tall."""
    k = Kit()
    k.uv_scale = 3.0
    oak = M("Oak")
    brass = M("Brass")
    neg = mat("RpgNegative", (0.115, 0.095, 0.080), rough=0.16, alpha=0.78)
    amber = mat("RpgSafelight", (1.0, 0.56, 0.12), rough=0.30, emission=(1.0, 0.50, 0.08), em_strength=1.6)
    top_y = 0.84
    k.box((0.82, 0.036, 0.44), (0.0, top_y - 0.018, 0.0), oak, bevel=0.008, name="StandTop")
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box((0.045, top_y - 0.036, 0.045), (sx * 0.365, (top_y - 0.036) * 0.5, sz * 0.175), oak, bevel=0.008, name="StandLeg")
        k.box((0.030, 0.050, 0.31), (sx * 0.365, top_y - 0.075, 0.0), oak, bevel=0.005, name="SideRail")
    for sz in (-1, 1):
        k.box((0.69, 0.050, 0.030), (0.0, top_y - 0.075, sz * 0.175), oak, bevel=0.005, name="FrontRail")
    shelf_y = 0.30
    k.box((0.74, 0.024, 0.38), (0.0, shelf_y, 0.0), oak, bevel=0.005, name="Shelf")
    # grooved plate rack on the shelf: glass negatives standing on edge, drying
    k.box((0.50, 0.030, 0.24), (-0.06, shelf_y + 0.027, 0.02), M("Walnut"), bevel=0.004, name="RackBase")
    for sz in (-1, 1):
        k.box((0.50, 0.150, 0.016), (-0.06, shelf_y + 0.105, 0.02 + sz * 0.112), M("Walnut"), bevel=0.003, name="RackSide")
    for i in range(9):
        k.box((0.004, 0.170, 0.205), (-0.27 + i * 0.052, shelf_y + 0.127, 0.02), neg, bevel=0.0, rot=(0, 0, -6.0 if i % 3 == 0 else 0.0), name="RackPlate")
    k.cyl(0.050, 0.044, 0.150, (0.28, shelf_y + 0.087, 0.03), M("Bakelite"), segs=12, name="FixerBottle")
    k.cyl(0.020, 0.020, 0.040, (0.28, shelf_y + 0.180, 0.03), M("Bakelite"), segs=8, name="BottleNeck")
    k.box((0.070, 0.050, 0.002), (0.28, shelf_y + 0.090, 0.079), M("Paper"), bevel=0.0, name="BottleLabel")
    # two uprights and the line between them, four negatives pegged up by a corner clip
    line_y = top_y + 0.66
    for sx in (-1, 1):
        k.box((0.030, 0.70, 0.030), (sx * 0.385, top_y + 0.35, -0.16), oak, bevel=0.006, name="Upright")
        k.sphere(0.022, (sx * 0.385, top_y + 0.715, -0.16), oak, segs=10, rings=6, name="UprightFinial")
    k.box((0.80, 0.026, 0.026), (0.0, top_y + 0.60, -0.16), oak, bevel=0.005, name="TopBar")
    k.tube([(-0.385, line_y - 0.010, -0.145), (-0.19, line_y - 0.026, -0.140), (0.0, line_y - 0.031, -0.138), (0.19, line_y - 0.026, -0.140), (0.385, line_y - 0.010, -0.145)], 0.0022,
           M("Rope"), segs=4, name="DryingLine")
    for i, x in enumerate((-0.27, -0.09, 0.09, 0.27)):
        sag = 0.012 + 0.018 * (1.0 - abs(x) / 0.385)
        tilt = (3.0, -2.0, 1.5, -3.5)[i]
        k.box((0.012, 0.040, 0.016), (x, line_y - sag - 0.012, -0.138), M("CrateWood"), bevel=0.002, name="Peg")
        k.box((0.130, 0.170, 0.003), (x, line_y - sag - 0.110, -0.138), neg, bevel=0.0, rot=(0, 0, tilt), name="HangingNegative")
        k.box((0.096, 0.130, 0.0015), (x, line_y - sag - 0.110, -0.1362), mat("RpgEmulsion", (0.30, 0.27, 0.23), rough=0.35, alpha=0.55), bevel=0.0, rot=(0, 0, tilt), name="NegativeImage")
    # enamel developing tray and the amber safelight standing over it
    k.uv_scale = 6.0
    k.box((0.340, 0.012, 0.250), (-0.15, top_y + 0.006, 0.05), M("China"), bevel=0.003, name="TrayFloor")
    for sx in (-1, 1):
        k.box((0.014, 0.046, 0.262), (-0.15 + sx * 0.170, top_y + 0.023, 0.05), M("China"), bevel=0.004, rot=(0, 0, -12.0 * sx), name="TrayWall")
    for sz in (-1, 1):
        k.box((0.340, 0.046, 0.014), (-0.15, top_y + 0.023, 0.05 + sz * 0.125), M("China"), bevel=0.004, rot=(12.0 * sz, 0, 0), name="TrayWall")
    k.box((0.300, 0.004, 0.215), (-0.15, top_y + 0.026, 0.05), mat("RpgDeveloper", (0.20, 0.13, 0.05), rough=0.08, alpha=0.70), bevel=0.0, name="Developer")
    k.box((0.120, 0.003, 0.160), (-0.17, top_y + 0.030, 0.05), neg, bevel=0.0, rot=(0, 14, 0), name="TrayPlate")
    k.tube([(-0.02, top_y + 0.045, 0.14), (0.01, top_y + 0.050, 0.16)], 0.004, M("CrateWood"), segs=5, name="TongsRest")
    sx0, sz0 = 0.22, 0.02
    k.lathe([(0.0, 0.0), (0.070, 0.0), (0.074, 0.010), (0.040, 0.024), (0.018, 0.034), (0.016, 0.110), (0.0, 0.110)], (sx0, top_y, sz0), M("Iron"), segs=14, name="SafelightBase")
    k.box((0.150, 0.170, 0.110), (sx0, top_y + 0.195, sz0), M("Bakelite"), bevel=0.012, name="SafelightHousing")
    k.box((0.112, 0.128, 0.008), (sx0, top_y + 0.195, sz0 + 0.056), amber, bevel=0.002, name="SafelightGlass")
    k.box((0.132, 0.148, 0.006), (sx0, top_y + 0.195, sz0 + 0.053), brass, bevel=0.003, name="SafelightBezel")
    k.cyl(0.030, 0.022, 0.030, (sx0, top_y + 0.295, sz0), M("Bakelite"), segs=10, name="SafelightVent")
    # gear tiers II and III (shown as the High-Speed Silver Plates are upgraded): more plates in the
    # grooved rack, then an opened carton of fresh silver plates behind the tray
    silver = mat("RpgSilverPlate", (0.80, 0.82, 0.84), rough=0.22, metal=0.85)
    k.group("Tier2")
    for i in range(8):
        k.box((0.004, 0.170, 0.205), (-0.244 + i * 0.052, shelf_y + 0.127, 0.02), silver if i % 2 == 0 else neg, bevel=0.0, name="TierRackPlate")
    k.group("Tier3")
    k.box((0.170, 0.070, 0.110), (-0.15, top_y + 0.035, -0.135), M("CrateWood"), bevel=0.004, name="TierPlateCarton")
    k.box((0.176, 0.012, 0.050), (-0.15, top_y + 0.078, -0.165), M("CrateWood"), bevel=0.003, rot=(-28, 0, 0), name="TierCartonLid")
    for i in range(7):
        k.box((0.0045, 0.086, 0.094), (-0.213 + i * 0.021, top_y + 0.058, -0.135), silver, bevel=0.0, name="TierFreshPlate")
    k.box((0.090, 0.034, 0.002), (-0.15, top_y + 0.036, -0.079), M("Paper"), bevel=0.0, name="TierCartonLabel")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_coat_stand(out_path):
    """Turned mahogany coat stand on four scrolled feet, a waxed oilskin expedition coat hanging from
    one hook by its collar and a long wool scarf thrown over another. Footprint 0.62 x 0.56; 1.90 tall."""
    k = Kit()
    k.uv_scale = 3.0
    mah = M("Mahogany")
    brass = M("Brass")
    oilskin = mat("RpgOilskin", rough=0.62, tex=tex_leather("rpg_oilskin", (0.150, 0.130, 0.060), (0.300, 0.265, 0.135), seed=77), normal_strength=0.5)
    lining = mat("RpgCoatLining", rough=0.92, tex=tex_plaid("rpg_coat_lining", (0.17, 0.10, 0.07), (0.36, 0.24, 0.15), (0.10, 0.12, 0.10), seed=81))
    scarf = mat("RpgScarf", rough=0.96, tex=tex_cloth("rpg_scarf", (0.27, 0.075, 0.065), (0.47, 0.17, 0.13), threads=14, seed=83), normal_strength=0.9)
    horn = mat("RpgToggle", (0.72, 0.64, 0.46), rough=0.5)

    post = [(0.0, 0.0), (0.060, 0.0), (0.066, 0.020), (0.050, 0.050), (0.034, 0.075), (0.030, 0.110), (0.046, 0.150), (0.050, 0.200), (0.032, 0.260), (0.026, 0.330),
            (0.030, 0.700), (0.040, 0.760), (0.028, 0.800), (0.026, 1.200), (0.036, 1.250), (0.026, 1.290), (0.024, 1.620), (0.036, 1.660), (0.042, 1.700),
            (0.028, 1.730), (0.022, 1.760), (0.040, 1.800), (0.046, 1.840), (0.030, 1.880), (0.008, 1.900), (0.0, 1.900)]
    k.lathe(post, (0.0, 0.0, 0.0), mah, segs=16, name="Post")
    for i in range(4):
        a = math.tau * i / 4 + math.pi / 4
        dx, dz = math.cos(a), math.sin(a)
        k.tube([(dx * 0.030, 0.230, dz * 0.030), (dx * 0.120, 0.170, dz * 0.120), (dx * 0.210, 0.070, dz * 0.210), (dx * 0.270, 0.030, dz * 0.270)], 0.024, mah, segs=8,
               radii=[0.026, 0.026, 0.022, 0.020], name="Foot")
        k.sphere(0.030, (dx * 0.275, 0.030, dz * 0.275), mah, scale=(1.0, 1.0, 1.0), segs=10, rings=7, name="FootPad")
        # a hook: out from the post, curling up to a turned knob
        k.tube([(dx * 0.026, 1.680, dz * 0.026), (dx * 0.090, 1.690, dz * 0.090), (dx * 0.140, 1.730, dz * 0.140), (dx * 0.150, 1.790, dz * 0.150)], 0.011, brass, segs=6,
               radii=[0.012, 0.011, 0.010, 0.009], name="Hook")
        k.sphere(0.017, (dx * 0.150, 1.800, dz * 0.150), brass, segs=8, rings=6, name="HookKnob")

    # the oilskin: hung by the collar loop, falling in heavy folds; we see its back and one turned-out front edge
    k.uv_scale = 4.0
    cz = 0.150
    rings = []
    for y, rx, rz, ripple in [(1.745, 0.050, 0.035, 0.0), (1.700, 0.110, 0.055, 0.02), (1.640, 0.200, 0.075, 0.03), (1.560, 0.225, 0.085, 0.05), (1.300, 0.218, 0.090, 0.09),
                              (1.000, 0.236, 0.096, 0.13), (0.700, 0.262, 0.104, 0.17), (0.520, 0.276, 0.108, 0.20)]:
        ring = []
        for i in range(28):
            a = math.tau * i / 28
            fold = 1.0 + ripple * math.sin(a * 6.0 + y * 3.0) * (0.5 + 0.5 * abs(math.cos(a)))
            ring.append((math.cos(a) * rx * fold, y, cz + math.sin(a) * rz * fold))
        rings.append(ring)
    k.loft(rings, oilskin, "OilskinCoat", smooth=80.0, cap_start=True, cap_end=False)
    k.loft([[(p[0] * 0.96, p[1] + 0.004, cz + (p[2] - cz) * 0.90) for p in rings[-1]], [(p[0] * 0.90, p[1] + 0.050, cz + (p[2] - cz) * 0.84) for p in rings[-1]]], lining, "CoatHemLining",
           cap_start=False, cap_end=True, smooth=80.0)
    k.lathe([(0.052, 1.730), (0.074, 1.738), (0.086, 1.770), (0.070, 1.778), (0.056, 1.752)], (0.0, 0.0, cz - 0.005), oilskin, segs=14, name="CoatCollar")
    k.torus(0.026, 0.005, (0.0, 1.785, cz - 0.045), M("LeatherBrown"), rot=(0, 0, 90), segs=12, tube=5, name="CollarLoop")
    for sx in (-1, 1):
        k.tube([(sx * 0.200, 1.615, cz), (sx * 0.250, 1.480, cz + 0.010), (sx * 0.268, 1.200, cz + 0.018), (sx * 0.276, 0.960, cz + 0.022)], 0.058, oilskin, segs=10,
               radii=[0.050, 0.062, 0.058, 0.054], name="CoatSleeve")
        k.tube([(sx * 0.276, 0.985, cz + 0.022), (sx * 0.277, 0.945, cz + 0.022)], 0.058, lining, segs=10, name="SleeveCuff")
    # the front of the coat faces us: a storm flap down the middle with horn toggles, and a belt left hanging
    k.box((0.085, 1.020, 0.010), (0.012, 1.110, cz + 0.094), oilskin, bevel=0.004, rot=(-2.4, 0, 0), name="StormFlap")
    for i in range(5):
        k.cyl(0.011, 0.011, 0.036, (0.012, 1.520 - i * 0.200, cz + 0.092 + i * 0.008), horn, segs=8, rot=(0, 0, 90), name="Toggle")
    for sx in (-1, 1):
        k.box((0.130, 0.150, 0.010), (sx * 0.130, 0.930, cz + 0.094), oilskin, bevel=0.005, rot=(-3, 0, 0), name="CoatPocket")
        k.box((0.140, 0.050, 0.012), (sx * 0.130, 1.000, cz + 0.096), oilskin, bevel=0.005, rot=(-3, 0, 0), name="PocketFlap")
    k.tube([(-0.226, 1.220, cz + 0.030), (-0.240, 1.000, cz + 0.060), (-0.232, 0.800, cz + 0.085)], 0.014, oilskin, segs=6, name="BeltEnd")
    k.box((0.040, 0.050, 0.010), (-0.232, 0.780, cz + 0.088), brass, bevel=0.003, name="BeltBuckle")

    # the scarf: over the back hook and round the collar, both ends hanging, fringed
    k.uv_scale = 9.0
    path_l = [(0.070, 1.800, cz - 0.020), (0.120, 1.770, cz + 0.050), (0.150, 1.660, cz + 0.098), (0.140, 1.400, cz + 0.112), (0.150, 1.150, cz + 0.122), (0.142, 1.010, cz + 0.128)]
    path_r = [(0.070, 1.800, cz - 0.020), (0.000, 1.815, cz - 0.060), (-0.085, 1.790, cz - 0.020), (-0.135, 1.700, cz + 0.070), (-0.120, 1.480, cz + 0.108), (-0.128, 1.290, cz + 0.116)]
    for path in (path_l, path_r):
        rr = []
        for i, p in enumerate(path):
            wide = 0.030 + 0.034 * min(1.0, i / 2.0)
            rr.append([(p[0] + math.cos(math.tau * j / 8) * wide, p[1], p[2] + math.sin(math.tau * j / 8) * 0.014) for j in range(8)])
        k.loft(rr, scarf, "Scarf", smooth=80.0)
        end = path[-1]
        for j in range(7):
            k.box((0.006, 0.050, 0.005), (end[0] - 0.054 + j * 0.018, end[1] - 0.026, end[2]), scarf, bevel=0.0, name="ScarfFringe")
    # gear tiers II and III (shown as the Oilskin Coat Lining is upgraded): the wool lining buttoned in and
    # turned out at the front edge and cuffs, then a shearling collar and cuffs over it
    fleece = mat("RpgShearling", rough=0.98, tex=tex_cloth("rpg_shearling", (0.56, 0.50, 0.38), (0.80, 0.75, 0.62), threads=9, seed=87), normal_strength=1.0)
    k.uv_scale = 6.0
    k.group("Tier2")
    k.box((0.034, 0.960, 0.012), (-0.046, 1.100, cz + 0.096), lining, bevel=0.004, rot=(-2.4, 0, 0), name="TierLiningEdge")
    for sx in (-1, 1):
        k.tube([(sx * 0.2765, 0.990, cz + 0.022), (sx * 0.2775, 0.935, cz + 0.022)], 0.0615, lining, segs=10, name="TierLiningCuff")
    k.group("Tier3")
    k.lathe([(0.050, 1.722), (0.086, 1.726), (0.102, 1.752), (0.098, 1.786), (0.072, 1.796), (0.054, 1.770)], (0.0, 0.0, cz - 0.005), fleece, segs=14, name="TierFurCollar")
    for sx in (-1, 1):
        k.tube([(sx * 0.2760, 1.020, cz + 0.022), (sx * 0.2775, 0.950, cz + 0.022)], 0.068, fleece, segs=10, name="TierFurCuff")
    return k.finish(out_path)


# ===========================================================================
# Job 2: Dr. Evelyn Mercer & Faculty Lounge period props
# ===========================================================================

def _build_gladstone_satchel(k, cx, cy, cz, black_leather, brass, ledger_blue=None, pages=None, open_ledger=False, yaw_deg=0.0):
    """Builds a 1931 black leather physician's Gladstone medical satchel centred at (cx, cy, cz)
    with its bottom at y = cy. When open_ledger=True, a corner of a blue ship's ledger pokes past
    the unlatched brass clasp."""
    k.uv_scale = 8.0
    # Rounded trapezoidal Gladstone body (wide base tapering neatly up to the hinged brass mouth)
    rows = [
        (0.000, 0.172, 0.082),
        (0.025, 0.178, 0.086),
        (0.095, 0.172, 0.082),
        (0.165, 0.156, 0.062),
        (0.206, 0.146, 0.036),
        (0.218, 0.142, 0.022),
    ]
    rings = []
    for dy, rx, rz in rows:
        ring = []
        for i in range(16):
            a = math.tau * i / 16.0
            ca, sa = math.cos(a), math.sin(a)
            ca = math.copysign(abs(ca) ** 0.72, ca)
            sa = math.copysign(abs(sa) ** 0.72, sa)
            ring.append((cx + ca * rx, cy + dy, cz + sa * rz))
        rings.append(ring)
    k.loft(rings, black_leather, "SatchelBody", smooth=65.0)
    # Hinged brass mouth bar & twin brass clasps along top ridge
    k.box((0.296, 0.018, 0.044), (cx, cy + 0.220, cz), brass, bevel=0.004, name="SatchelBrassFrame")
    k.box((0.030, 0.026, 0.050), (cx, cy + 0.222, cz), brass, bevel=0.004, name="SatchelCenterClasp")
    for sx in (-1.0, 1.0):
        k.box((0.024, 0.022, 0.048), (cx + sx * 0.092, cy + 0.220, cz), brass, bevel=0.003, name="SatchelSideClasp")
        # Stitched vertical reinforcement straps & brass base studs
        k.box((0.022, 0.208, 0.168), (cx + sx * 0.092, cy + 0.108, cz), black_leather, bevel=0.003, name="SatchelStrap")
        for sz in (-0.062, 0.062):
            k.cyl(0.009, 0.009, 0.008, (cx + sx * 0.115, cy + 0.004, cz + sz), brass, segs=8, name="SatchelFoot")
    # Arched black leather doctor's grip handle over the top frame
    k.tube([
        (cx - 0.072, cy + 0.224, cz),
        (cx - 0.066, cy + 0.266, cz),
        (cx - 0.030, cy + 0.284, cz),
        (cx + 0.030, cy + 0.284, cz),
        (cx + 0.066, cy + 0.266, cz),
        (cx + 0.072, cy + 0.224, cz),
    ], 0.010, black_leather, segs=8, name="SatchelHandle")
    for sx in (-0.072, 0.072):
        k.torus(0.012, 0.003, (cx + sx, cy + 0.226, cz), brass, rot=(0, 90, 0), segs=10, tube=5, name="SatchelHandleRing")
    # Optional blue ship's-ledger corner poking past the brass clasp (Scene 2)
    if open_ledger and ledger_blue is not None and pages is not None:
        k.box((0.125, 0.115, 0.016), (cx + 0.042, cy + 0.246, cz + 0.014), ledger_blue, bevel=0.003, rot=(10.0, -8.0, -24.0), name="ShipLedgerCover")
        k.box((0.118, 0.108, 0.010), (cx + 0.042, cy + 0.246, cz + 0.014), pages, bevel=0.002, rot=(10.0, -8.0, -24.0), name="ShipLedgerPages")


def build_mercer(out_path):
    """Dr. Evelyn Mercer, Miskatonic University's chief physician: crisp, upright and unsentimental,
    in a plain tailored dark charcoal-navy wool suit (fitted belted jacket over crisp ivory blouse,
    mid-calf A-line skirt, neat low-heeled oxfords), dark chestnut hair pinned in a tidy 1931 chignon
    bun, and her black leather Gladstone medical satchel in her right hand (Rig_Satchel).
    Distinct silhouette unlike any male scholar. Portrait-grade finish matching Scene 1. 1.69 m."""
    k = Kit()
    sc = Scholar(width=0.86, depth=0.88, hem=0.72, belly=0.0, jaw=0.86, open_front=0.68)
    m = _face_mats(
        "Mercer",
        skin=(0.74, 0.58, 0.50),
        lip=(0.56, 0.31, 0.30),
        hair_dark=(0.095, 0.062, 0.048),
        hair_light=(0.22, 0.145, 0.105),
        iris=(0.14, 0.22, 0.24),
        rim=(0.75, 0.75, 0.75),
    )
    suit = mat("MercerSuit", rough=0.88, tex=tex_cloth("mercer_suit", (0.062, 0.068, 0.088), (0.140, 0.150, 0.185), threads=44), normal_strength=0.68)
    lapel = mat("MercerLapel", rough=0.84, tex=tex_cloth("mercer_lapel", (0.052, 0.058, 0.076), (0.125, 0.135, 0.168), threads=44), normal_strength=0.66)
    blouse = mat("MercerBlouse", rough=0.78, tex=tex_cloth("mercer_blouse", (0.76, 0.74, 0.68), (0.90, 0.88, 0.83), threads=52))
    ribbon = mat("MercerNeckBow", rough=0.72, tex=tex_cloth("mercer_bow", (0.07, 0.08, 0.11), (0.15, 0.16, 0.21), threads=46))
    stocking = mat("MercerStocking", rough=0.84, tex=tex_cloth("mercer_stocking", (0.28, 0.23, 0.20), (0.40, 0.33, 0.28), threads=52))
    shoe = mat("MercerShoe", rough=0.36, tex=tex_leather("mercer_shoe", (0.032, 0.030, 0.032), (0.10, 0.095, 0.10)), normal_strength=0.32)
    satchel_leather = mat("MercerSatchelLeather", rough=0.40, tex=tex_leather("mercer_satchel", (0.030, 0.030, 0.034), (0.105, 0.105, 0.118)), normal_strength=0.48)
    brass = mat("MercerBrass", (0.84, 0.67, 0.32), rough=0.28, metal=0.9)
    m["coat"] = suit
    m["lapel"] = lapel
    m["shirt"] = blouse
    m["shoe"] = shoe

    # --- Lower Body: Mid-calf tailored A-line skirt, slender lower legs, low-heeled oxford pumps ---
    k.group("Body")
    k.uv_scale = 5.5
    # Crisp 1931 mid-calf A-line skirt (distinctive flared silhouette from waist y=0.98 down to y=0.36)
    skirt_rows = [
        (0.36, 0.165, 0.215, -0.002),
        (0.48, 0.154, 0.200, -0.002),
        (0.62, 0.140, 0.184, -0.001),
        (0.76, 0.128, 0.168, 0.000),
        (0.88, 0.112, 0.148, 0.002),
        (0.98, 0.094, 0.124, 0.004),
    ]
    skirt_rings = []
    for y, rx, rz, cx in skirt_rows:
        ring = []
        for i in range(20):
            a = math.tau * i / 20.0
            ca, sa = math.cos(a), math.sin(a)
            # Subtle box-pleat modulation near hem for authentic tailored wool drape
            pleat = 1.0 + 0.024 * math.cos(a * 6.0) * max(0.0, (0.82 - y) / 0.46)
            ring.append((cx + ca * rx * pleat, y, sa * rz * pleat))
        skirt_rings.append(ring)
    k.loft(skirt_rings, suit, "Skirt", cap_start=False, cap_end=False, smooth=80.0)
    # Dark inner skirt shadow plate so viewing from any low angle never sees hollow space
    k.loft([ellipse(-0.002, 0.37, 0.0, 0.156, 0.204, 16), ellipse(-0.002, 0.44, 0.0, 0.146, 0.190, 16)], m["sole"], "SkirtLining", cap_start=True, cap_end=False)

    # Slender lower calves, ankles, and neat 1931 low-heeled women's oxford pumps
    for z in (0.068, -0.068):
        k.uv_scale = 6.0
        k.loft(limb_rings([
            (0.000, 0.42, z, 0.048, 0.045),
            (0.000, 0.30, z, 0.046, 0.043),
            (-0.002, 0.18, z, 0.036, 0.034),
            (0.000, 0.095, z, 0.031, 0.029),
        ], 12), stocking, "LowerLeg", cap_start=False, cap_end=False, smooth=80.0)
        k.uv_scale = 9.0
        k.loft([
            ellipse(0.052, 0.022, z, 0.118, 0.040, 16),
            ellipse(0.048, 0.046, z, 0.112, 0.039, 16),
            ellipse(0.032, 0.072, z, 0.088, 0.036, 16),
            ellipse(0.006, 0.092, z, 0.050, 0.033, 16),
        ], shoe, "Shoe", smooth=80.0)
        k.sphere(0.040, (0.128, 0.036, z), shoe, scale=(1.0, 0.60, 0.88), segs=12, rings=8, name="ToeCap")
        k.loft([ellipse(0.052, 0.0, z, 0.118, 0.040, 16), ellipse(0.052, 0.018, z, 0.118, 0.040, 16)], m["sole"], "Sole")
        k.loft([ellipse(-0.036, 0.0, z, 0.024, 0.028, 12), ellipse(-0.036, 0.034, z, 0.026, 0.030, 12)], shoe, "LowHeel")

    # --- Torso: Fitted cinched 1931 women's suit jacket over crisp ivory blouse ---
    k.group("Rig_Torso", (0.0, 0.94, 0.0))
    k.uv_scale = 5.5
    # Sculpted feminine tailored jacket profile: flared peplum hem -> cinched waist -> structured bust & crisp shoulders
    mercer_jacket_rows = [
        (0.73, 0.124, 0.128, 0.168, -0.002),
        (0.84, 0.112, 0.116, 0.152, 0.000),
        (0.96, 0.092, 0.098, 0.124, 0.004),   # cinched waist
        (1.06, 0.100, 0.098, 0.130, 0.006),
        (1.18, 0.122, 0.100, 0.148, 0.010),   # tailored bust
        (1.29, 0.108, 0.102, 0.160, 0.004),
        (1.37, 0.086, 0.092, 0.158, -0.002),  # crisp upright shoulders
        (1.43, 0.058, 0.068, 0.088, -0.006),
    ]

    def M_torso(angle_deg, y, scale=1.0):
        rows = mercer_jacket_rows
        if y <= rows[0][0]:
            front, back, half_w, cx = rows[0][1:]
        elif y >= rows[-1][0]:
            front, back, half_w, cx = rows[-1][1:]
        else:
            front, back, half_w, cx = rows[-1][1:]
            for i in range(len(rows) - 1):
                y0, y1 = rows[i][0], rows[i + 1][0]
                if y <= y1:
                    t = (y - y0) / (y1 - y0)
                    t = t * t * (3.0 - 2.0 * t)
                    front = rows[i][1] + (rows[i + 1][1] - rows[i][1]) * t
                    back = rows[i][2] + (rows[i + 1][2] - rows[i][2]) * t
                    half_w = rows[i][3] + (rows[i + 1][3] - rows[i][3]) * t
                    cx = rows[i][4] + (rows[i + 1][4] - rows[i][4]) * t
                    break
        a = math.radians(angle_deg)
        ca, sa = math.cos(a), math.sin(a)
        ca = math.copysign(abs(ca) ** 0.84, ca)
        sa = math.copysign(abs(sa) ** 0.84, sa)
        x = cx + (ca * front if ca > 0 else ca * back) * scale
        return (x, y, sa * half_w * scale)

    # Ivory blouse under-front (clean V neckline)
    blouse_ys = [1.06, 1.14, 1.22, 1.30, 1.37, 1.43]
    blouse_rings = []
    for y in blouse_ys:
        half = 6.0 + 28.0 * max(0.0, (y - 1.06) / 0.37)
        blouse_rings.append([M_torso(-half + 2.0 * half * i / 8, y, 0.965) for i in range(9)])
    k.loft(blouse_rings, blouse, "BlouseFront", cap_start=False, cap_end=False, closed=False, smooth=80.0)

    # Crisp dark silk neck bow / collar tie at throat
    throat = M_torso(0.0, 1.40, 0.99)
    k.box((0.022, 0.028, 0.036), (throat[0] + 0.005, 1.405, 0.0), ribbon, bevel=0.006, name="NeckBowKnot")
    for sz in (-1.0, 1.0):
        k.box((0.014, 0.026, 0.044), (throat[0] + 0.002, 1.398, 0.032 * sz), ribbon, bevel=0.004, rot=(14 * sz, 0, 0), name="NeckBowLoop")

    # Tailored suit jacket shell (buttoned cleanly at waist, opening into crisp V-lapels above y=1.10)
    jys = [0.73, 0.80, 0.88, 0.96, 1.04, 1.12, 1.20, 1.29, 1.37, 1.425]
    coat_rings = []
    for y in jys:
        g = 3.0 if y <= 1.08 else 3.0 + 31.0 * min(1.0, (y - 1.08) / 0.34)
        coat_rings.append([M_torso(g + (360.0 - 2.0 * g) * i / 22, y) for i in range(23)])
    k.loft(coat_rings, suit, "SuitJacket", cap_start=False, cap_end=False, closed=False, smooth=80.0)

    # Narrow tailored waist belt with subtle brass buckle
    belt_ring0 = [M_torso(a, 0.942, 1.035) for a in range(0, 360, 18)]
    belt_ring1 = [M_torso(a, 0.976, 1.035) for a in range(0, 360, 18)]
    k.loft([belt_ring0, belt_ring1], lapel, "WaistBelt", smooth=50.0)
    bp = M_torso(0.0, 0.959, 1.055)
    k.box((0.012, 0.038, 0.044), (bp[0], 0.959, 0.0), brass, bevel=0.003, name="BeltBuckle")

    # Crisp notched lapels & collar + subtle brass medical lapel pin
    for s in (1.0, -1.0):
        lrings = []
        for y in jys:
            if y < 1.06:
                continue
            g = 3.0 + 31.0 * min(1.0, (y - 1.08) / 0.34)
            w = 5.0 + 22.0 * (y - 1.06) / 0.36
            if y > 1.38:
                w *= 0.60
            lrings.append([M_torso(s * g, y, 1.045), M_torso(s * (g + w), y, 1.045), M_torso(s * (g + w), y, 0.99), M_torso(s * g, y, 0.95)])
        if s < 0:
            lrings = [list(reversed(r)) for r in lrings]
        k.loft(lrings, lapel, "Lapel", smooth=30.0)
    k.lathe([(0.060, 1.414), (0.070, 1.420), (0.068, 1.448), (0.058, 1.454)], (-0.016, 0.0, 0.0), lapel, segs=18, rot=(0, -75, 0), arc=195.0, name="JacketCollar")
    k.lathe([(0.048, 1.428), (0.056, 1.434), (0.054, 1.464), (0.046, 1.466)], (-0.004, 0.0, 0.0), blouse, segs=18, name="BlouseCollar")
    # Small brass medical pin on her left lapel
    pin_p = M_torso(-26.0, 1.245, 1.065)
    k.sphere(0.0085, (pin_p[0], 1.245, pin_p[2]), brass, scale=(0.45, 1.0, 1.0), segs=8, rings=5, name="MedicalLapelPin")
    for by in (0.99, 1.06):
        p = M_torso(2.0, by, 1.05)
        k.sphere(0.010, (p[0], by, p[2]), m["horn"], scale=(0.55, 1.0, 1.0), segs=8, rings=5, name="JacketButton")

    # Left arm (sg = -1.0): poised upright bend resting crisply in front of her waist (slimmer tailored sleeve)
    sc_arm = Scholar(width=0.79, depth=0.84, hem=0.72, belly=0.0, jaw=0.86, open_front=0.68)
    _bent_arm(k, sc_arm, -1.0, (-0.028, 1.115, 0.186), (0.118, 1.045, 0.088), suit, blouse, m["skin"], (0.05, 0.25, -1.0), curl=0.68)
    # Right arm (sg = +1.0): straight and steady by her right side, gripping her black medical satchel
    _hanging_arm(k, sc_arm, 1.0, suit, blouse, m["skin"], m["horn"])

    # Black leather Gladstone medical satchel held cleanly in her right hand (own child group Rig_Satchel!)
    k.group("Rig_Satchel", (0.014, 0.720, 0.190 * sc_arm.w), parent="Rig_Torso")
    _build_gladstone_satchel(k, 0.016, 0.452, 0.190 * sc_arm.w + 0.018, satchel_leather, brass)

    # --- Head: Portrait-grade face + distinctive 1931 coiled chignon bun at the back ---
    k.group("Rig_Head", (-0.004, 1.48, 0.0), parent="Rig_Torso")
    k.uv_scale = 5.0
    H = sc.head
    skin = m["skin"]
    k.loft([[H(360.0 * i / 20, row[0]) for i in range(20)] for row in _HEAD], skin, "Head", smooth=80.0)
    nose = []
    for y, base_x, tip_x, w in [(1.665, 0.092, 0.102, 0.009), (1.644, 0.093, 0.109, 0.010), (1.620, 0.094, 0.118, 0.012), (1.606, 0.094, 0.123, 0.014), (1.598, 0.094, 0.117, 0.014), (1.593, 0.094, 0.105, 0.011)]:
        nose.append([(base_x + (tip_x - base_x) * f, y, w * t) for t, f in ((-1.0, 0.0), (-0.62, 0.74), (0.0, 1.0), (0.62, 0.74), (1.0, 0.0))])
    k.loft(nose, skin, "Nose", smooth=80.0, closed=False, cap_start=False, cap_end=False)
    for sz in (1.0, -1.0):
        ez = 0.032 * sz
        k.sphere(0.0140, (0.088, 1.655, ez), m["sclera"], scale=(0.76, 0.78, 1.14), segs=12, rings=8, name="EyeWhite")
        k.sphere(0.0086, (0.0955, 1.655, ez + 0.0025 * sz), m["iris"], scale=(0.62, 1.0, 1.02), segs=10, rings=6, name="Iris")
        k.sphere(0.0052, (0.0982, 1.655, ez + 0.003 * sz), m["pupil"], scale=(0.62, 1.0, 1.02), segs=8, rings=5, name="Pupil")
        k.sphere(0.0138, (0.0865, 1.6615, ez), skin, scale=(0.72, 0.42, 1.12), segs=12, rings=6, name="EyeLid")
        k.tube([(0.095, 1.6625, 0.017 * sz), (0.0995, 1.6645, 0.032 * sz), (0.089, 1.6605, 0.049 * sz)], 0.0032, m["pupil"], segs=5, name="EyeLash")
        k.sphere(0.0115, (0.086, 1.645, ez), skin, scale=(0.64, 0.26, 1.05), segs=10, rings=5, name="LowerLid")
        # Crisp composed arched eyebrows
        k.tube([(0.099, 1.6765, 0.013 * sz), (0.103, 1.6820, 0.031 * sz), (0.094, 1.6790, 0.049 * sz), (0.081, 1.6745, 0.058 * sz)], 0.0044, m["hair"], segs=6, radii=[0.0044, 0.0042, 0.0034, 0.0022], name="Eyebrow")
        k.sphere(0.025, (-0.006, 1.633, 0.075 * sz), skin, scale=(0.56, 0.92, 0.24), segs=12, rings=7, rot=(0, -14 * sz, -8), name="Ear")
    k.sphere(0.019, (0.0945, 1.5765, 0.0), m["lip"], scale=(0.48, 0.24, 1.24), segs=12, rings=5, name="UpperLip")
    k.sphere(0.019, (0.0928, 1.5665, 0.0), m["lip"], scale=(0.48, 0.28, 1.12), segs=12, rings=5, name="LowerLip")
    k.tube([(0.080, 1.5718, -0.030), (0.095, 1.5716, -0.015), (0.1005, 1.5720, 0.0), (0.095, 1.5716, 0.015), (0.080, 1.5718, 0.030)], 0.0034, m["mouth_line"], segs=6, radii=[0.0026, 0.0034, 0.0036, 0.0034, 0.0026], name="MouthLine")

    # 1931 neatly waved hair swept smoothly back into a prominent sculptural chignon bun at the back!
    k.uv_scale = 14.0
    for piece, ys, start, lift in (
        ("HairSides", [1.585, 1.615, 1.648, 1.678, 1.705], 88.0, 1.075),
        ("HairTemples", [1.682, 1.706, 1.724, 1.738], 46.0, 1.080),
    ):
        rows = [[H(start + (360.0 - 2.0 * start) * i / 16, y, 1.03 if (n == 0 and piece == "HairSides") else lift) for i in range(17)] for n, y in enumerate(ys)]
        k.loft(rows, m["hair"], piece, cap_start=False, cap_end=False, closed=False, smooth=80.0)
    top = []
    for y, grow, fwd in [(1.706, 1.085, 0.0), (1.729, 1.115, 0.004), (1.749, 1.135, 0.004), (1.766, 1.10, 0.0), (1.778, 0.80, -0.004), (1.784, 0.40, -0.006)]:
        ring = []
        for a in range(0, 360, 18):
            px, _py, pz = H(a, min(y, 1.735), grow)
            ring.append((px + fwd, y, pz))
        top.append(ring)
    k.loft(top, m["hair"], "HairTop", cap_start=False, smooth=80.0)
    # Soft 1931 side-parted waves framing temples & coiled chignon bun at the occiput (unmistakable silhouette!)
    k.sphere(0.056, (0.044, 1.742, -0.018), m["hair"], scale=(0.95, 0.42, 1.18), segs=14, rings=8, rot=(0, 0, -14), name="HairWaveLeft")
    k.sphere(0.048, (0.052, 1.732, 0.032), m["hair"], scale=(0.90, 0.40, 1.08), segs=12, rings=7, rot=(0, 0, -20), name="HairWaveRight")
    for sz in (-1.0, 1.0):
        k.sphere(0.044, (-0.012, 1.635, 0.072 * sz), m["hair"], scale=(1.12, 1.08, 0.48), segs=12, rings=7, name="HairSideRoll")
    # Prominent sculptural chignon bun + coiled hair braid ring + brass hairpin at back of head
    k.sphere(0.062, (-0.122, 1.612, 0.0), m["hair"], scale=(0.86, 0.92, 1.08), segs=16, rings=10, name="ChignonBun")
    k.torus(0.054, 0.018, (-0.112, 1.612, 0.0), m["hair"], rot=(0, 90, 0), segs=16, tube=8, name="ChignonCoil")
    k.cyl(0.0035, 0.0035, 0.135, (-0.116, 1.622, 0.0), brass, segs=8, rot=(74, 0, 0), name="HairPin")

    _stand(k, 1.690)
    return k.finish(out_path)


def build_mercer_satchel(out_path):
    """Floor-standing black leather medical satchel for Scene 2, resting beside the hearth fender
    with a blue ship's-ledger corner poking past the brass clasp. Grounded at y = 0."""
    k = Kit()
    k.group("Body")
    black_leather = mat("MercerSatchelLeather", rough=0.40, tex=tex_leather("mercer_satchel_prop", (0.032, 0.032, 0.036), (0.115, 0.115, 0.130)), normal_strength=0.48)
    brass = mat("MercerBrass", (0.84, 0.67, 0.32), rough=0.28, metal=0.9)
    ledger_blue = mat("ShipLedgerBlue", rough=0.72, tex=tex_cloth("ship_ledger_blue", (0.09, 0.16, 0.30), (0.18, 0.29, 0.50), threads=34))
    pages = mat("ShipLedgerPages", (0.84, 0.79, 0.66), rough=0.92)
    _build_gladstone_satchel(k, 0.0, 0.0, 0.0, black_leather, brass, ledger_blue, pages, open_ledger=True)
    return k.finish(out_path)


def build_newspaper_stick(out_path):
    """1931 faculty-club wooden newspaper reading rod holding a folded Arkham Advertiser broadsheet.
    Grounded at y = 0 so it can rest neatly on a side table or coffee table."""
    k = Kit()
    k.group("Body")
    wood = M("Walnut")
    brass = M("Brass")
    news = mat("LoungeNewsprint", (0.80, 0.76, 0.65), rough=0.94)
    ink = mat("LoungeNewsInk", (0.18, 0.16, 0.14), rough=0.95)
    # Turned wooden newspaper stick spine running along X (length 0.68 m)
    k.cyl(0.011, 0.011, 0.68, (0.0, 0.014, 0.0), wood, segs=12, rot=(0, 0, 90), name="NewsStickRod")
    k.cyl(0.014, 0.012, 0.12, (-0.32, 0.014, 0.0), wood, segs=12, rot=(0, 0, 90), name="NewsStickHandle")
    k.cyl(0.013, 0.013, 0.022, (0.34, 0.014, 0.0), brass, segs=12, rot=(0, 0, 90), name="NewsStickFerrule")
    k.torus(0.016, 0.003, (-0.388, 0.014, 0.0), brass, rot=(0, 0, 0), segs=12, tube=5, name="NewsStickHook")
    for cx in (-0.18, 0.02, 0.22):
        k.cyl(0.013, 0.013, 0.012, (cx, 0.014, 0.0), brass, segs=10, rot=(0, 0, 90), name="NewsStickClip")
    # Folded newsprint broadsheet clamped along the rod, gently draped onto the tabletop
    k.box((0.46, 0.010, 0.30), (0.04, 0.007, 0.155), news, bevel=0.002, rot=(1.5, 0, 0), name="NewsSheetTop")
    k.box((0.45, 0.008, 0.29), (0.042, 0.003, 0.158), news, bevel=0.001, rot=(0.5, 1.5, 0), name="NewsSheetUnder")
    # Masthead bar and text column blocks so it reads clearly as a printed broadsheet
    k.box((0.38, 0.002, 0.032), (0.04, 0.013, 0.055), ink, bevel=0.0, name="NewsMasthead")
    for ci in range(3):
        k.box((0.11, 0.002, 0.16), (-0.09 + ci * 0.13, 0.013, 0.18), ink, bevel=0.0, name="NewsColumn")
    return k.finish(out_path)


def build_coffee_cup(out_path):
    """Bone-china saucer, porcelain coffee cup with dark coffee inside, and a small silver spoon
    left behind by faculty in the Lounge. Grounded at y = 0."""
    k = Kit()
    k.group("Body")
    china = mat("LoungePorcelain", (0.88, 0.85, 0.78), rough=0.18)
    gilt = mat("LoungeCupGilt", (0.82, 0.66, 0.30), rough=0.26, metal=0.90)
    coffee = mat("LoungeCoffee", (0.06, 0.032, 0.018), rough=0.12)
    silver = mat("LoungeSpoon", (0.76, 0.78, 0.80), rough=0.22, metal=0.92)
    # Saucer
    k.lathe([
        (0.0, 0.002), (0.044, 0.002), (0.068, 0.010), (0.078, 0.017),
        (0.074, 0.019), (0.062, 0.012), (0.040, 0.006), (0.0, 0.006),
    ], (0.0, 0.0, 0.0), china, segs=18, name="Saucer")
    # Cup body
    k.lathe([
        (0.0, 0.008), (0.028, 0.008), (0.038, 0.026), (0.044, 0.056),
        (0.046, 0.076), (0.042, 0.076), (0.038, 0.052), (0.026, 0.016), (0.0, 0.016),
    ], (0.0, 0.0, 0.0), china, segs=18, name="Cup")
    # Delicate gold rim band
    k.torus(0.045, 0.0018, (0.0, 0.075, 0.0), gilt, rot=(90, 0, 0), segs=18, tube=5, name="CupGiltRim")
    # Cup handle
    k.tube([
        (0.042, 0.062, 0.0), (0.062, 0.060, 0.0), (0.066, 0.042, 0.0), (0.056, 0.026, 0.0), (0.036, 0.024, 0.0),
    ], 0.0045, china, segs=8, name="CupHandle")
    # Coffee liquid inside
    k.cyl(0.039, 0.039, 0.003, (0.0, 0.058, 0.0), coffee, segs=16, name="CoffeeSurface")
    # Small silver spoon resting across the saucer rim
    k.tube([(-0.062, 0.016, 0.038), (0.002, 0.012, 0.046), (0.052, 0.015, 0.052)], 0.0026, silver, segs=6, name="SpoonHandle")
    k.sphere(0.012, (0.060, 0.016, 0.053), silver, scale=(1.2, 0.25, 0.72), segs=10, rings=5, name="SpoonBowl")
    return k.finish(out_path)

