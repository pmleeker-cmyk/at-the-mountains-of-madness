"""
The two hero creatures of the expedition, built from script (no .blend source).

    creature_shoggoth.glb     Shoggoth              Rig_Pseudopod_0..5 > Rig_PseudopodMid_n > Rig_PseudopodTip_n,
                                                    Rig_EyeCluster_0..2, Rig_Segment_0..5, Rig_Bubble_0..7
    creature_elder_thing.glb  Awakened Elder Thing  Rig_HeadStar, Rig_WingLeft, Rig_WingRight (each with
                                                    Rig_WingLeftRib_0..4 / Rig_WingRightRib_0..4), Rig_Tentacles

Unlike the lesser creatures in build_creatures.py, both of these FACE THE CAMERA (game +z): the
Shoggoth chases in either direction and the Elder Thing spreads its wings left and right across
the screen. Godot animates them by turning and scaling the Rig_* nodes (scripts/world/actors_3d.gd).

    blender -b --python blender/build_generated.py -- creature_shoggoth creature_elder_thing
"""

import math
import random

import numpy as np

from northwing_kit import Kit, _fbm, _save_image, mat, tex_leather

SHOGGOTH_PSEUDOPODS = 6
SHOGGOTH_EYE_CLUSTERS = 3
SHOGGOTH_SEGMENTS = 6
SHOGGOTH_BUBBLES = 8
ELDER_WING_RIBS = 5


# ---------------------------------------------------------------------------
# Shared helpers
# ---------------------------------------------------------------------------
def iridescent_pixels(base, gain, seed, size=256, bands=1.0):
    """Oil-on-water sheen as an sRGB array: near-black protoplasm with broad, soft-edged pools of
    teal, violet, bronze and blue. Kept low in contrast so the game's ink outlines do not trace it."""
    flow = _fbm(size, seed, 2, 2)
    warp = _fbm(size, seed + 11, 2, 3)
    phase = (flow * bands * 3.0 + warp * 0.8) % 1.0
    hues = np.array([(0.10, 0.62, 0.56), (0.42, 0.22, 0.72), (0.56, 0.46, 0.16), (0.12, 0.34, 0.70)])
    pos = phase * len(hues)
    i0 = np.floor(pos).astype(int) % len(hues)
    i1 = (i0 + 1) % len(hues)
    f = (pos - np.floor(pos))[..., None]
    f = f * f * (3.0 - 2.0 * f)
    film = hues[i0] * (1.0 - f) + hues[i1] * f
    pool = np.clip((_fbm(size, seed + 23, 3, 3) - 0.44) / 0.16, 0.0, 1.0)
    pool = pool * pool * (3.0 - 2.0 * pool)
    cells = _fbm(size, seed + 31, 2, 20)
    return np.array(base)[None, None, :] * (0.65 + 0.7 * cells[..., None]) + film * pool[..., None] * gain


def tex_iridescent(name, base, gain, seed, size=256, bands=1.0):
    return _save_image(name, iridescent_pixels(base, gain, seed, size, bands)), None


def mat_self_lit(name, tex, rough, metal, glow):
    """A textured material whose own colours also shine faintly in the dark (the texture drives
    the emission too), so the sheen stays readable where no lamp reaches."""
    m = mat(name, rough=rough, metal=metal, tex=tex)
    nt = m.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == "BSDF_PRINCIPLED")
    img = next(nd for nd in nt.nodes if nd.type == "TEX_IMAGE" and nd.image == tex[0])
    nt.links.new(img.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = glow
    return m


def smooth_path(ctrl, count):
    """Catmull-Rom curve through the control points, resampled to `count` points."""
    pts = [ctrl[0]] + list(ctrl) + [ctrl[-1]]
    out = []
    spans = len(ctrl) - 1
    for s in range(count):
        u = s / (count - 1) * spans
        i = min(int(u), spans - 1)
        t = u - i
        p0, p1, p2, p3 = pts[i], pts[i + 1], pts[i + 2], pts[i + 3]
        out.append(tuple(
            0.5 * ((2 * p1[a]) + (-p0[a] + p2[a]) * t + (2 * p0[a] - 5 * p1[a] + 4 * p2[a] - p3[a]) * t * t + (-p0[a] + 3 * p1[a] - 3 * p2[a] + p3[a]) * t * t * t)
            for a in range(3)))
    return out


def lumps(seed, amp):
    """Deform for k.sphere: soft irregular swellings so no two lobes are alike."""
    a, b, c = seed * 1.7 + 0.3, seed * 0.9 + 1.1, seed * 2.3 + 0.7

    def f(v):
        w = math.sin(v.x * 5.1 + a) * math.cos(v.z * 4.7 - v.y * 3.8 + b) + 0.5 * math.sin(v.y * 9.0 + c) * math.sin(v.x * 7.0 - c)
        return v * (1.0 + amp * w)
    return f


def blob_ring(cx, y, cz, rx, rz, sides, k, lobes=5, amp=0.14):
    """Horizontal ring with rolling folds, for the Shoggoth's heaped core."""
    pts = []
    for i in range(sides):
        a = math.tau * i / sides
        fold = 1.0 + amp * math.sin(a * lobes + k * 0.8) + amp * 0.5 * math.cos(a * 3.0 - k)
        pts.append((cx + math.cos(a) * rx * fold, y, cz + math.sin(a) * rz * fold))
    return pts


def _eye(k, pos, r, orb, rim, pupil, rim_segs=7, name="Eye"):
    """One lidless eye staring at the camera (+z): fleshy socket ring, glowing orb, slit pupil."""
    x, y, z = pos
    k.torus(r * 1.12, r * 0.38, (x, y, z - r * 0.25), rim, rot=(90, 0, 0), segs=rim_segs, tube=3, name=name + "Rim")
    k.sphere(r, pos, orb, segs=8, rings=5, name=name + "Orb")
    k.sphere(r * 0.5, (x, y, z + r * 0.62), pupil, scale=(0.42, 1.5, 0.7), segs=5, rings=3, name=name + "Pupil")


# ---------------------------------------------------------------------------
# Shoggoth
# ---------------------------------------------------------------------------
def build_shoggoth(out_path):
    """A heaped column of black iridescent protoplasm, about 3.2 m wide and 2.5 m high before Godot
    squashes it to 0.78 height. It stands on the floor at the origin and faces the camera.
    Eye clusters turn about their own centres; each pseudopod is a three-joint whip."""
    k = Kit()
    k.uv_scale = 0.9
    # v5.8 wet / matte separation: the heaped body is slick tar (rough 0.10), the crest above it a
    # duller, thicker skin (0.52), so the lamp draws a hard wet highlight low and a soft one high.
    slick = mat_self_lit("ShogProtoplasm", tex_iridescent("shog_protoplasm", (0.022, 0.025, 0.038), 0.42, seed=121), 0.10, 0.34, 1.2)
    crest = mat_self_lit("ShogCrest", tex_iridescent("shog_crest", (0.060, 0.048, 0.080), 0.40, seed=127, bands=1.3), 0.52, 0.08, 1.2)
    film = mat_self_lit("ShogBubble", tex_iridescent("shog_bubble", (0.10, 0.13, 0.16), 0.60, seed=131, bands=1.6), 0.06, 0.36, 1.7)
    socket = mat("ShogSocket", (0.30, 0.07, 0.08), rough=0.34)
    eye_red = mat("ShogEye", (0.95, 0.10, 0.05), rough=0.06, emission=(1.0, 0.08, 0.03), em_strength=2.6)
    eye_pale = mat("ShogEyePale", (0.62, 0.84, 0.34), rough=0.08, emission=(0.50, 0.90, 0.26), em_strength=1.7)
    pupil = mat("ShogPupil", (0.01, 0.01, 0.015), rough=0.08)
    rng = random.Random(29)

    # --- the core: a slumped heap spreading into a skirt on the floor -------------------------
    k.group("Body")
    core = [
        (0.00, 0.00, 0.015, 1.58, 1.22, 0.20),
        (0.00, 0.02, 0.16, 1.50, 1.20, 0.16),
        (0.02, 0.04, 0.48, 1.40, 1.16, 0.14),
        (-0.04, 0.08, 0.98, 1.26, 1.08, 0.14),
        (0.05, 0.10, 1.52, 1.10, 0.96, 0.13),
        (-0.02, 0.06, 2.02, 0.84, 0.74, 0.12),
        (0.00, 0.02, 2.36, 0.46, 0.40, 0.10),
    ]
    k.loft([blob_ring(cx, y, cz, rx, rz, 20, i, amp=amp) for i, (cx, cz, y, rx, rz, amp) in enumerate(core)], slick, "CoreMass", smooth=80.0)

    # --- body segments: great lobes that swell and sink in turn -------------------------------
    segments = [
        ((-0.80, 0.82, 0.16), (0.76, 0.70, 0.64)),
        ((0.82, 0.88, 0.14), (0.74, 0.72, 0.62)),
        ((-0.54, 1.66, 0.22), (0.60, 0.62, 0.54)),
        ((0.58, 1.60, 0.20), (0.58, 0.60, 0.52)),
        ((0.02, 0.62, 0.40), (0.80, 0.56, 0.60)),
        ((0.04, 2.12, 0.06), (0.52, 0.46, 0.46)),
    ]
    assert len(segments) == SHOGGOTH_SEGMENTS
    for i, (c, sc) in enumerate(segments):
        k.group("Rig_Segment_%d" % i, c)
        k.sphere(1.0, c, slick if i % 2 == 0 else crest, scale=sc, segs=12, rings=8, name="Lobe", deform=lumps(i, 0.13))
        # "temporary eyes forming and unforming": a few small ones ride each lobe
        for e in range(2 if i < 5 else 1):
            a = rng.uniform(-0.9, 0.9)
            b = rng.uniform(-0.5, 0.7)
            d = (math.sin(a) * math.cos(b), math.sin(b), math.cos(a) * math.cos(b))
            p = (c[0] + d[0] * sc[0] * 0.97, c[1] + d[1] * sc[1] * 0.97, c[2] + d[2] * sc[2] * 0.97)
            r = rng.uniform(0.045, 0.070)
            k.torus(r * 1.15, r * 0.36, (p[0], p[1], p[2] - r * 0.3), socket, rot=(90, 0, 0), segs=6, tube=3, name="SpotRim")
            k.sphere(r, p, eye_pale if (i + e) % 3 == 0 else eye_red, segs=7, rings=4, name="SpotEye")

    # --- bubbles: blisters of film that swell and burst ---------------------------------------
    bubbles = [
        (-1.18, 1.34, 0.30, 0.19), (1.22, 1.38, 0.26, 0.17), (-0.30, 2.40, 0.22, 0.16), (0.50, 2.20, 0.30, 0.14),
        (-0.86, 0.34, 0.86, 0.20), (0.92, 0.30, 0.82, 0.18), (0.10, 1.02, 0.98, 0.15), (-1.40, 0.62, 0.10, 0.16),
    ]
    assert len(bubbles) == SHOGGOTH_BUBBLES
    for i, (bx, by, bz, br) in enumerate(bubbles):
        # the joint sits just under the skin, so a swelling bubble grows outward
        ln = math.sqrt(bx * bx + (by - 1.0) ** 2 + bz * bz)
        inward = (-bx / ln * br * 0.7, -(by - 1.0) / ln * br * 0.7, -bz / ln * br * 0.7)
        k.group("Rig_Bubble_%d" % i, (bx + inward[0], by + inward[1], bz + inward[2]))
        k.sphere(br, (bx, by, bz), film, scale=(1.0, 1.1, 1.0), segs=8, rings=6, name="Bubble")
        for s in range(2):
            a = rng.uniform(0, math.tau)
            sr = br * rng.uniform(0.36, 0.52)
            k.sphere(sr, (bx + math.cos(a) * br * 0.95, by + math.sin(a) * br * 0.80, bz + rng.uniform(-0.2, 0.5) * br), film, segs=6, rings=4, name="Froth")

    # --- three eye clusters that turn to watch the Professor ----------------------------------
    clusters = [
        ((0.00, 1.88, 0.80), [(0.00, 0.02, 0.22, 0.130, True), (-0.19, -0.09, 0.17, 0.084, True), (0.19, -0.07, 0.17, 0.088, True), (0.02, 0.18, 0.16, 0.070, False), (-0.14, 0.14, 0.13, 0.050, True)]),
        ((-0.52, 1.32, 0.82), [(-0.04, 0.00, 0.20, 0.112, True), (0.14, 0.09, 0.16, 0.078, True), (-0.17, -0.10, 0.14, 0.072, False), (0.06, -0.14, 0.15, 0.052, True)]),
        ((0.52, 1.32, 0.82), [(0.04, 0.00, 0.20, 0.112, True), (-0.14, 0.09, 0.16, 0.078, True), (0.17, -0.10, 0.14, 0.072, False), (-0.06, -0.14, 0.15, 0.052, True)]),
    ]
    assert len(clusters) == SHOGGOTH_EYE_CLUSTERS
    for i, (c, eyes) in enumerate(clusters):
        k.group("Rig_EyeCluster_%d" % i, c)
        k.sphere(0.27, (c[0], c[1], c[2] - 0.04), crest, scale=(1.05, 0.92, 0.66), segs=12, rings=8, name="Mound", deform=lumps(i + 9, 0.08))
        for (dx, dy, dz, r, crimson) in eyes:
            _eye(k, (c[0] + dx * 1.15, c[1] + dy * 1.15, c[2] + dz), r * 1.22, eye_red if crimson else eye_pale, socket, pupil)

    # --- six pseudopods, each a three-joint whip ----------------------------------------------
    # Rest pose: 0-3 reach out to the sides (upper and lower pair), 4-5 reach out and toward the camera.
    # Indices 0, 1, 4 are on the left (-x) and 2, 3, 5 on the right, as actors_3d.gd expects.
    pods = [
        (0, (-0.78, 1.76, 0.22), [(-0.45, 0.24, 0.10), (-0.98, 0.52, 0.18), (-1.45, 0.78, 0.14), (-1.80, 0.66, 0.08), (-1.98, 0.38, 0.04)]),
        (1, (-0.92, 0.96, 0.28), [(-0.52, 0.08, 0.14), (-1.08, 0.20, 0.22), (-1.56, 0.38, 0.18), (-1.84, 0.30, 0.10), (-1.92, 0.06, 0.06)]),
        (2, (0.78, 1.76, 0.22), [(0.45, 0.20, 0.10), (0.96, 0.50, 0.18), (1.40, 0.82, 0.14), (1.74, 0.78, 0.08), (1.94, 0.52, 0.04)]),
        (3, (0.92, 0.96, 0.28), [(0.52, 0.10, 0.14), (1.06, 0.16, 0.22), (1.54, 0.30, 0.18), (1.86, 0.26, 0.10), (1.96, 0.02, 0.06)]),
        (4, (-0.46, 1.32, 0.52), [(-0.36, 0.16, 0.34), (-0.76, 0.38, 0.54), (-1.12, 0.62, 0.48), (-1.34, 0.84, 0.36), (-1.36, 1.06, 0.26)]),
        (5, (0.46, 1.32, 0.52), [(0.36, 0.14, 0.34), (0.74, 0.40, 0.54), (1.08, 0.66, 0.48), (1.28, 0.90, 0.36), (1.26, 1.10, 0.26)]),
    ]
    assert len(pods) == SHOGGOTH_PSEUDOPODS
    n = 13
    for idx, base, offs in pods:
        path = smooth_path([base] + [(base[0] + o[0], base[1] + o[1], base[2] + o[2]) for o in offs], n)
        radii = []
        for s in range(n):
            t = s / (n - 1)
            # thick and bulging at the root, drawn out to a whip at the tip
            radii.append(0.235 * (1.0 - t) ** 1.25 + 0.016 + 0.022 * math.sin(t * 15.0 + idx) * (1.0 - t))
        cuts = [(0, 4, "Rig_Pseudopod_%d" % idx, None), (4, 8, "Rig_PseudopodMid_%d" % idx, "Rig_Pseudopod_%d" % idx), (8, 12, "Rig_PseudopodTip_%d" % idx, "Rig_PseudopodMid_%d" % idx)]
        for part, (a, b, grp, parent) in enumerate(cuts):
            k.group(grp, path[a], parent=parent)
            k.tube(path[a:b + 1], 0.05, slick, segs=6, radii=radii[a:b + 1], name="Pseudopod")
            # a swollen knuckle hides the joint when the whip bends
            k.sphere(radii[a] * 1.12, path[a], crest if part else slick, segs=7, rings=4, name="Knuckle")
            if part == 1:
                m = path[a + 2]
                k.sphere(0.050, (m[0], m[1], m[2] + radii[a + 2] * 0.9), eye_red, segs=7, rings=4, name="PodEye")
            if part == 2:
                tip = path[b]
                k.sphere(0.034, tip, film, segs=6, rings=4, name="TipDrop")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
# Awakened Elder Thing
# ---------------------------------------------------------------------------
def build_elder_thing(out_path):
    """Lovecraft's Old One: a ribbed, five-ridged barrel torso about 1.6 m tall, a starfish head
    fringed with prismatic cilia on a bulbous neck, fan wings folded down the flanks, branching
    arms at the waist, and five muscular paddle-tipped limbs below. About 3.1 m to the eye-tips.
    It stands on the floor at the origin, facing the camera; left wing at -x, right wing at +x."""
    k = Kit()
    k.uv_scale = 1.6
    hide_tex = tex_leather("elder_hide", (0.15, 0.19, 0.19), (0.38, 0.44, 0.42), seed=141)
    hide = mat("ElderHide", rough=0.80, tex=(hide_tex[0], None))
    neck = mat("ElderNeck", (0.50, 0.53, 0.50), rough=0.74)
    gill = mat("ElderGill", (0.16, 0.19, 0.19), rough=0.6)
    head_tex = tex_leather("elder_head", (0.34, 0.31, 0.17), (0.64, 0.58, 0.34), seed=143)
    head = mat("ElderHead", rough=0.72, tex=(head_tex[0], None))
    tube_y = mat("ElderEyeStalk", (0.66, 0.60, 0.36), rough=0.6)
    iris = mat("ElderEye", (0.92, 0.14, 0.07), rough=0.08, emission=(1.0, 0.14, 0.05), em_strength=2.0)
    red = mat("ElderRedTube", (0.42, 0.17, 0.15), rough=0.6)
    tooth = mat("ElderTooth", (0.92, 0.90, 0.80), rough=0.4)
    # v5.8 crystalline iridescence: the membranes are a thin glassy film (self-lit, so the game's
    # actor matte pass leaves their gloss alone) between matte folds and struts.
    wing = mat_self_lit("ElderWing", tex_iridescent("elder_wing", (0.21, 0.35, 0.36), 0.26, seed=151, bands=0.8), 0.16, 0.42, 0.45)
    wing_dark = mat("ElderWingFold", (0.16, 0.25, 0.27), rough=0.86)
    strut = mat("ElderWingStrut", (0.58, 0.63, 0.59), rough=0.66)
    arm = mat("ElderArm", (0.36, 0.41, 0.39), rough=0.7)
    foot_tex = tex_leather("elder_foot", (0.15, 0.23, 0.18), (0.34, 0.46, 0.36), seed=147)
    foot = mat("ElderFoot", rough=0.78, tex=(foot_tex[0], None))
    cilia = [
        mat("ElderCiliaRose", (0.95, 0.45, 0.80), rough=0.3, emission=(0.95, 0.35, 0.75), em_strength=1.2),
        mat("ElderCiliaCyan", (0.45, 0.92, 0.95), rough=0.3, emission=(0.35, 0.90, 0.95), em_strength=1.2),
        mat("ElderCiliaGold", (0.98, 0.84, 0.40), rough=0.3, emission=(0.98, 0.80, 0.30), em_strength=1.2),
    ]
    rng = random.Random(53)
    ridge_at = [math.radians(90.0 + 72.0 * i) for i in range(5)]   # one ridge faces the camera
    furrow_at = [a + math.radians(36.0) for a in ridge_at]

    # --- barrel torso: five bulging ridges, ringed with ribs ----------------------------------
    k.group("Body")
    y0, y1 = 0.80, 2.36
    rings = []
    count = 21
    for i in range(count):
        t = i / (count - 1)
        r = 0.17 + 0.33 * math.sin(math.pi * t) ** 0.55
        if 0 < i < count - 1:
            r *= 1.05 if i % 2 == 1 else 0.95            # the ribbing
        ring = []
        sides = 30
        for s in range(sides):
            a = math.tau * s / sides
            ridge = 0.5 + 0.5 * math.cos(5.0 * (a - math.radians(90.0)))
            f = 0.74 + 0.38 * ridge
            ring.append((math.cos(a) * r * f, y0 + (y1 - y0) * t, math.sin(a) * r * f))
        rings.append(ring)
    k.loft(rings, hide, "Torso", smooth=80.0)

    def torso_r(y, a):
        t = (y - y0) / (y1 - y0)
        ridge = 0.5 + 0.5 * math.cos(5.0 * (a - math.radians(90.0)))
        return (0.17 + 0.33 * math.sin(math.pi * t) ** 0.55) * (0.74 + 0.38 * ridge)

    # bulbous necks above and below, lighter grey; the upper one has gills
    k.sphere(0.185, (0.0, 2.40, 0.0), neck, scale=(1.0, 0.72, 1.0), segs=16, rings=8, name="NeckBulb")
    for i in range(10):
        a = math.tau * i / 10
        k.box((0.010, 0.070, 0.04), (math.cos(a) * 0.178, 2.40, math.sin(a) * 0.178), gill, bevel=0.0, rot=(0, -math.degrees(a), 0), name="Gill", segs=1)

    # --- branching arms at the waist, one system on each ridge --------------------------------
    for i, a in enumerate(ridge_at):
        ca, sa = math.cos(a), math.sin(a)
        y = 1.60
        r0 = torso_r(y, a) * 0.96
        root = (ca * r0, y, sa * r0)
        knot = (ca * (r0 + 0.20), y - 0.03, sa * (r0 + 0.20))
        k.tube([root, knot], 0.03, arm, segs=6, radii=[0.052, 0.036], name="ArmStalk")
        k.sphere(0.042, knot, arm, segs=6, rings=4, name="ArmKnot")
        for b in range(5):
            spread = (b - 2) * 0.40
            lift = (0.06, -0.14, 0.12, -0.20, -0.02)[b]
            dx, dz = math.cos(a + spread), math.sin(a + spread)
            mid = (knot[0] + dx * 0.13, knot[1] + lift * 0.4, knot[2] + dz * 0.13)
            end = (knot[0] + dx * 0.24, knot[1] + lift + math.sin(i + b) * 0.04, knot[2] + dz * 0.24)
            k.tube([knot, mid, end], 0.012, arm, segs=4, radii=[0.024, 0.017, 0.010], name="ArmBranch")
            tipp = (end[0] + dx * 0.08, end[1] + lift * 0.5, end[2] + dz * 0.08)
            k.tube([end, tipp], 0.005, arm, segs=3, radii=[0.009, 0.003], name="ArmTendril")

    # --- the starfish head ----------------------------------------------------------------------
    hy = 2.50
    k.group("Rig_HeadStar", (0.0, 2.48, 0.0))
    k.sphere(0.29, (0.0, hy + 0.05, 0.0), head, scale=(1.0, 0.56, 1.0), segs=18, rings=10, name="HeadCore", deform=lumps(3, 0.05))
    k.box((0.18, 0.02, 0.024), (0.0, hy + 0.21, 0.0), gill, bevel=0.004, name="CrownSlit", segs=1)
    tilt = math.radians(12.0)
    for i in range(5):
        a = ridge_at[i]
        ca, sa = math.cos(a), math.sin(a)

        def along(d, up=0.0, a=a, ca=ca, sa=sa):
            return (ca * d * math.cos(tilt), hy + 0.04 + d * math.sin(tilt) + up, sa * d * math.cos(tilt))

        # thick, puffy point of the star, curling up a little at the end
        k.tube([along(0.08), along(0.30, 0.00), along(0.52, 0.03), along(0.70, 0.10)], 0.1, head, segs=8, radii=[0.185, 0.160, 0.105, 0.050], name="StarPoint")
        # a yellowish tube with a red-irised glassy eye at its end
        e0, e1 = along(0.70, 0.10), along(0.78, 0.17)
        k.tube([e0, e1], 0.02, tube_y, segs=6, radii=[0.030, 0.024], name="EyeTube")
        k.sphere(0.042, e1, tube_y, segs=7, rings=4, name="EyeLid")
        k.sphere(0.032, (e1[0] + ca * 0.020, e1[1] + 0.010, e1[2] + sa * 0.020), iris, segs=6, rings=4, name="EyeGlobe")
        # between the points: a longer reddish tube ending in a toothed sac
        b = furrow_at[i]
        cb, sb = math.cos(b), math.sin(b)
        m0 = (cb * 0.17, hy + 0.10, sb * 0.17)
        m1 = (cb * 0.27, hy + 0.19, sb * 0.27)
        m2 = (cb * 0.33, hy + 0.27, sb * 0.33)
        k.tube([m0, m1, m2], 0.02, red, segs=6, radii=[0.030, 0.022, 0.018], name="MouthTube")
        k.sphere(0.036, m2, red, scale=(1.0, 1.25, 1.0), segs=6, rings=4, name="MouthSac")
        k.cyl(0.018, 0.011, 0.012, (m2[0], m2[1] + 0.044, m2[2]), tooth, segs=5, name="Teeth")
        # wiry prismatic cilia along the top of each point
        for c in range(9):
            d = 0.10 + c * 0.062
            side = (c % 3 - 1) * 0.045 * (1.0 - c / 12.0)
            p = along(d, 0.10 - c * 0.006)
            p = (p[0] - sa * side, p[1], p[2] + ca * side)
            ln = rng.uniform(0.07, 0.12)
            q = (p[0] + ca * 0.03 + rng.uniform(-0.02, 0.02), p[1] + ln, p[2] + sa * 0.03 + rng.uniform(-0.02, 0.02))
            k.tube([p, q], 0.004, cilia[(c + i) % 3], segs=3, radii=[0.006, 0.002], name="Cilium")
    for c in range(14):
        a = rng.uniform(0, math.tau)
        d = rng.uniform(0.03, 0.15)
        p = (math.cos(a) * d, hy + 0.19, math.sin(a) * d)
        q = (p[0] * 1.25, p[1] + rng.uniform(0.07, 0.12), p[2] * 1.25)
        k.tube([p, q], 0.004, cilia[c % 3], segs=3, radii=[0.006, 0.002], name="Cilium")

    # --- fan wings, folded down the flanks; each rib is its own joint so the fan can open -----
    lengths = [1.02, 1.24, 1.36, 1.30, 1.12]
    fold_from, fold_step = -82.0, 4.0        # degrees from +x for the right wing's rib 0, and between ribs
    leaf_width = 14.5                        # each rib carries half of the membrane on either side
    for side, grp in ((-1, "Rig_WingLeft"), (1, "Rig_WingRight")):
        root = (side * 0.40, 1.95, -0.10)
        k.group(grp, root)
        k.sphere(0.075, root, strut, scale=(1.0, 1.0, 0.8), segs=10, rings=6, name="WingShoulder")
        k.tube([(side * 0.20, 2.02, -0.04), root], 0.04, strut, segs=6, radii=[0.050, 0.045], name="WingRoot")

        def polar(deg, r, z, side=side, root=root):
            ang = math.radians(deg)
            return (root[0] + side * math.cos(ang) * r, root[1] + math.sin(ang) * r, z)

        for i in range(ELDER_WING_RIBS):
            k.group("%sRib_%d" % (grp, i), root, parent=grp)
            deg = fold_from + i * fold_step
            z = root[2] - i * 0.014
            ln = lengths[i]
            # tubular, glandular rib of lighter grey with an orifice at the tip
            k.tube([polar(deg, 0.0, z), polar(deg + 1.5, ln * 0.5, z), polar(deg, ln, z)], 0.02, strut, segs=6, radii=[0.036, 0.026, 0.011], name="WingRib")
            for g in (0.34, 0.68):
                k.sphere(0.032 - g * 0.014, polar(deg + 0.8, ln * g, z), strut, segs=5, rings=3, name="WingGland")
            k.sphere(0.014, polar(deg, ln + 0.008, z), gill, segs=5, rings=3, name="WingOrifice")
            # membrane leaves toward the neighbouring ribs, with a serrated outer edge
            for toward, lz, material in ((1, 0.004, wing), (-1, -0.004, wing_dark)):
                j = i + toward
                if j < 0 or j >= ELDER_WING_RIBS:
                    continue
                far = (ln + lengths[j]) * 0.5 * 0.86
                steps = 4
                inner, outer = [], []
                for s in range(steps + 1):
                    u = s / steps
                    d = deg + toward * leaf_width * u
                    edge = ln + (far - ln) * u - math.sin(u * math.pi) * 0.05 + (0.035 if s % 2 == 1 else 0.0)
                    inner.append(polar(d, 0.10, z + lz))
                    outer.append(polar(d, edge, z + lz))
                k.loft([inner, outer], material, "WingLeaf", cap_start=False, cap_end=False, closed=False, smooth=80.0)

    # --- below: five muscular limbs with paddle tips, and reddish tubes between them ----------
    k.group("Rig_Tentacles", (0.0, 0.72, 0.0))
    k.sphere(0.19, (0.0, 0.76, 0.0), neck, scale=(1.0, 0.70, 1.0), segs=16, rings=8, name="LowerBulb")
    for i in range(5):
        a = furrow_at[i] + math.radians(18.0)
        ca, sa = math.cos(a), math.sin(a)
        ctrl = [(ca * 0.10, 0.70, sa * 0.10), (ca * 0.36, 0.56, sa * 0.36), (ca * 0.58, 0.30, sa * 0.58), (ca * 0.72, 0.10, sa * 0.72), (ca * 0.92, 0.045, sa * 0.92)]
        path = smooth_path(ctrl, 8)
        k.tube(path, 0.08, foot, segs=8, radii=[0.105, 0.108, 0.100, 0.090, 0.078, 0.064, 0.050, 0.038], name="Limb")
        # five-veined triangular paddle lying on the floor
        tip = path[-1]
        ring = []
        for (d, w, h) in ((0.0, 0.035, 0.030), (0.16, 0.125, 0.016), (0.27, 0.012, 0.008)):
            cx, cz = tip[0] + ca * d, tip[2] + sa * d
            ring.append([(cx - sa * w, 0.012, cz + ca * w), (cx - sa * w, 0.012 + h, cz + ca * w), (cx + sa * w, 0.012 + h, cz - ca * w), (cx + sa * w, 0.012, cz - ca * w)])
        k.loft(ring, foot, "Paddle", smooth=40.0)
        for v in (-0.6, 0.0, 0.6):
            k.tube([(tip[0], 0.036, tip[2]), (tip[0] + ca * 0.20 - sa * v * 0.10, 0.030, tip[2] + sa * 0.20 + ca * v * 0.10)], 0.005, arm, segs=3, radii=[0.007, 0.003], name="PaddleVein")
        b = a + math.radians(36.0)
        cb, sb = math.cos(b), math.sin(b)
        k.tube([(cb * 0.10, 0.70, sb * 0.10), (cb * 0.26, 0.52, sb * 0.26), (cb * 0.34, 0.26, sb * 0.34)], 0.02, red, segs=6, radii=[0.040, 0.028, 0.012], name="LowerTube")
    return k.finish(out_path)
