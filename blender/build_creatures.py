"""
Mythos creature rigs for the expedition chapters, built from script.

    creature_migo.glb        Mi-Go Scout          Rig_Head, Rig_WingNear, Rig_WingFar, Rig_ClawNear, Rig_ClawFar, Rig_Legs, Rig_Abdomen
    creature_polyp.glb       Flying Polyp core    Rig_Core, Rig_VortexA, Rig_VortexB, Rig_VortexC, Rig_Stalks
    creature_jenkin.glb      Brown Jenkin         Rig_Head, Rig_Jaw, Rig_Tail, Rig_ArmNear, Rig_ArmFar, Rig_LegNear, Rig_LegFar
    creature_nightgaunt.glb  Night-Gaunt          Rig_Head, Rig_WingNear, Rig_WingFar, Rig_ArmNear, Rig_ArmFar, Rig_Legs, Rig_Tail

All face game +x; "Near" parts are the ones nearer the camera (game +z).
Godot animates them by turning the Rig_* nodes (see scripts/world/gameplay/mythos_creatures.gd).
"""

import math
import random

from northwing_kit import Kit, ellipse, limb_rings, mat, tex_leather, tex_stone


def ring_x(x, cy, cz, ry, rz, sides=12, flat_bottom=0.0):
    """Ring in the game y-z plane at position x (for bodies that lie along the hallway)."""
    pts = []
    for i in range(sides):
        a = math.tau * i / sides
        y = math.cos(a) * ry
        if y < 0.0:
            y *= (1.0 - flat_bottom)
        pts.append((x, cy + y, cz + math.sin(a) * rz))
    return pts


def _membrane(k, root, tips, material, name, sag=0.12, steps=5):
    """A wing membrane stretched from a root point across finger tips, sagging between them.
    Built as a fan of quads, double-sided by a thin second skin."""
    rings = []
    for layer in (0.006, -0.006):
        ring_root = []
        ring_tip = []
        for i in range(len(tips) - 1):
            a, b = tips[i], tips[i + 1]
            for s in range(steps + (1 if i == len(tips) - 2 else 0)):
                t = s / steps
                droop = math.sin(t * math.pi) * sag
                px = a[0] + (b[0] - a[0]) * t
                py = a[1] + (b[1] - a[1]) * t
                pz = a[2] + (b[2] - a[2]) * t
                # pull the scalloped edge back toward the root
                px += (root[0] - px) * droop
                py += (root[1] - py) * droop
                pz += (root[2] - pz) * droop
                ring_tip.append((px, py, pz + layer))
                ring_root.append((root[0], root[1], root[2] + layer))
        rings.append((ring_root, ring_tip))
    k.loft([rings[0][0], rings[0][1], rings[1][1], rings[1][0]], material, name, cap_start=False, cap_end=False, closed=False, smooth=80.0)


# ---------------------------------------------------------------------------
# Mi-Go Scout
# ---------------------------------------------------------------------------
def build_migo(out_path):
    """Pinkish crustacean-fungoid flier, about 1.7 m long, hanging in the air with its limbs trailing.
    Origin is the centre of the thorax (it hovers; Godot sets the height)."""
    k = Kit()
    k.uv_scale = 2.5
    shell = mat("MigoShell", rough=0.46, tex=tex_leather("migo_shell", (0.30, 0.19, 0.21), (0.60, 0.42, 0.42), seed=71), normal_strength=0.9)
    under = mat("MigoUnder", rough=0.62, tex=tex_leather("migo_under", (0.40, 0.30, 0.29), (0.66, 0.54, 0.50), seed=72), normal_strength=0.6)
    fungus = mat("MigoFungus", rough=0.74, tex=tex_stone("migo_fungus", (0.34, 0.22, 0.27), (0.66, 0.50, 0.54), seed=73), normal_strength=1.0)
    wing = mat("MigoWing", (0.44, 0.36, 0.44), rough=0.38, alpha=0.58)
    vein = mat("MigoVein", (0.36, 0.17, 0.22), rough=0.5)
    claw = mat("MigoClaw", (0.19, 0.10, 0.11), rough=0.30)
    glow = mat("MigoGlow", (0.55, 1.0, 0.75), rough=0.4, emission=(0.45, 1.0, 0.70), em_strength=3.2)

    # thorax: three overlapping carapace segments, humped on top
    k.group("Body")
    segs = [(-0.16, 0.20, 0.17), (0.10, 0.23, 0.19), (0.36, 0.19, 0.16)]
    for i, (cx, ry, rz) in enumerate(segs):
        k.loft([
            ring_x(cx - 0.20, 0.0, 0.0, ry * 0.55, rz * 0.60, 14, 0.25),
            ring_x(cx - 0.12, 0.01, 0.0, ry * 0.92, rz * 0.94, 14, 0.25),
            ring_x(cx, 0.02, 0.0, ry, rz, 14, 0.25),
            ring_x(cx + 0.12, 0.01, 0.0, ry * 0.90, rz * 0.92, 14, 0.25),
            ring_x(cx + 0.19, 0.0, 0.0, ry * 0.50, rz * 0.56, 14, 0.25),
        ], shell, "Carapace%d" % i, smooth=70.0)
        # ridge of dorsal knobs along each plate
        for kx in (-0.08, 0.0, 0.08):
            k.sphere(0.028, (cx + kx, ry * 0.98, 0.0), shell, scale=(1.2, 0.8, 1.0), segs=8, rings=6, name="DorsalKnob")
    k.loft([ring_x(x, -0.06, 0.0, r * 0.55, r, 10) for (x, r) in [(-0.30, 0.09), (-0.05, 0.13), (0.25, 0.13), (0.48, 0.08)]], under, "Belly", smooth=70.0)

    # tapering segmented abdomen that curls under behind
    k.group("Rig_Abdomen", (-0.34, 0.0, 0.0))
    pts = []
    for i in range(7):
        t = i / 6.0
        ang = t * 1.35
        pts.append((-0.34 - math.sin(ang) * 0.62, -0.02 - (1 - math.cos(ang)) * 0.52, 0.0, 0.17 * (1 - t * 0.78)))
    for i in range(6):
        (x0, y0, z0, r0), (x1, y1, z1, r1) = pts[i], pts[i + 1]
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        ang = math.degrees(math.atan2(y1 - y0, x1 - x0))
        k.sphere(1.0, (mx, my, 0.0), shell if i % 2 == 0 else under, scale=(0.085, (r0 + r1) * 0.55, (r0 + r1) * 0.50), segs=12, rings=8, rot=(0, 0, ang + 90), name="AbdomenSeg")
    k.cyl(0.03, 0.004, 0.16, (pts[-1][0] + 0.02, pts[-1][1] - 0.06, 0.0), claw, segs=8, rot=(0, 0, 150), name="TailSpike")

    # head: a convoluted ellipsoid covered in short antennae, with no face at all
    k.group("Rig_Head", (0.52, 0.04, 0.0))
    k.loft([ring_x(x, 0.03, 0.0, r, r, 10) for (x, r) in [(0.50, 0.075), (0.58, 0.060), (0.64, 0.070)]], under, "Neck", smooth=70.0)
    rng = random.Random(7)

    def brain(v):
        # deep meandering folds
        f = math.sin(v.x * 34.0 + math.sin(v.z * 22.0) * 1.6) * math.sin(v.y * 30.0 + v.x * 9.0)
        return v * (1.0 + 0.20 * f)

    k.sphere(0.20, (0.80, 0.07, 0.0), fungus, scale=(1.12, 0.92, 0.95), segs=40, rings=26, name="Head", deform=brain)
    for i in range(26):
        a = rng.uniform(0, math.tau)
        b = rng.uniform(-0.5, 1.2)
        d = (math.cos(b) * math.cos(a) * 1.12, math.sin(b) * 0.92, math.cos(b) * math.sin(a) * 0.95)
        base = (0.80 + d[0] * 0.17, 0.07 + d[1] * 0.17, d[2] * 0.17)
        ln = rng.uniform(0.07, 0.17)
        tip = (base[0] + d[0] * ln + 0.03, base[1] + d[1] * ln + 0.02, base[2] + d[2] * ln)
        k.tube([base, ((base[0] + tip[0]) / 2, (base[1] + tip[1]) / 2 + 0.015, (base[2] + tip[2]) / 2), tip], 0.008, vein, segs=5, radii=[0.010, 0.007, 0.004], name="Antenna")
        if i % 4 == 0:
            k.sphere(0.012, tip, glow, segs=6, rings=4, name="AntennaTip")

    # wings: two ribbed membranes rising from the shoulders
    for side, grp in ((1, "Rig_WingNear"), (-1, "Rig_WingFar")):
        root = (0.10, 0.20, side * 0.10)
        k.group(grp, root)
        tips = [
            (0.62, 0.52, side * 0.42),
            (0.30, 0.98, side * 0.78),
            (-0.22, 1.02, side * 0.86),
            (-0.66, 0.62, side * 0.62),
            (-0.60, 0.16, side * 0.30),
        ]
        _membrane(k, root, tips, wing, "Membrane", sag=0.16)
        for tp in tips:
            mid = ((root[0] + tp[0]) / 2, (root[1] + tp[1]) / 2 + 0.03, (root[2] + tp[2]) / 2)
            k.tube([root, mid, tp], 0.012, vein, segs=5, radii=[0.020, 0.012, 0.005], name="WingRib")

    # great pincer arms held forward
    for side, grp in ((1, "Rig_ClawNear"), (-1, "Rig_ClawFar")):
        sh = (0.36, -0.06, side * 0.15)
        k.group(grp, sh)
        el = (0.60, -0.26, side * 0.25)
        wr = (0.90, -0.14, side * 0.22)
        k.tube([sh, el], 0.034, shell, segs=8, radii=[0.040, 0.030], name="UpperArm")
        k.sphere(0.040, el, shell, segs=10, rings=6, name="Elbow")
        k.tube([el, wr], 0.030, shell, segs=8, radii=[0.030, 0.038], name="Forearm")
        k.sphere(0.058, (wr[0] + 0.03, wr[1], wr[2]), shell, scale=(1.3, 0.9, 0.8), segs=10, rings=6, name="Palm")
        for sgn in (1, -1):
            k.tube([(wr[0] + 0.05, wr[1] + sgn * 0.03, wr[2]), (wr[0] + 0.17, wr[1] + sgn * 0.085, wr[2]), (wr[0] + 0.28, wr[1] + sgn * 0.02, wr[2])],
                   0.02, claw, segs=6, radii=[0.030, 0.022, 0.004], name="Pincer")

    # three pairs of jointed legs trailing beneath
    k.group("Rig_Legs", (0.05, -0.10, 0.0))
    for i, lx in enumerate((0.26, 0.04, -0.18)):
        for side in (1, -1):
            hip = (lx, -0.10, side * 0.13)
            knee = (lx - 0.10, -0.34, side * (0.27 + i * 0.02))
            foot = (lx - 0.30, -0.66 - i * 0.03, side * 0.20)
            k.tube([hip, knee], 0.024, shell, segs=6, radii=[0.028, 0.020], name="Thigh")
            k.sphere(0.026, knee, shell, segs=8, rings=5, name="Knee")
            k.tube([knee, foot], 0.016, under, segs=6, radii=[0.020, 0.009], name="Shin")
            k.cyl(0.012, 0.002, 0.07, (foot[0] - 0.02, foot[1] - 0.03, foot[2]), claw, segs=6, rot=(0, 0, 150), name="Toe")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
# Flying Polyp vortex core
# ---------------------------------------------------------------------------
def build_polyp(out_path):
    """A half-seen polypous mass inside its own whirlwind. The core is about 1.1 m across and
    floats with its centre at the origin; three rings of torn air turn about it."""
    k = Kit()
    k.uv_scale = 2.0
    flesh = mat("PolypFlesh", rough=0.34, tex=tex_stone("polyp_flesh", (0.16, 0.20, 0.24), (0.44, 0.52, 0.56), seed=81), normal_strength=1.2, alpha=0.74)
    dark = mat("PolypDark", (0.07, 0.09, 0.12), rough=0.30, alpha=0.86)
    eye = mat("PolypEye", (0.80, 0.92, 1.0), rough=0.2, emission=(0.62, 0.85, 1.0), em_strength=2.6)
    wind = mat("PolypWind", (0.76, 0.86, 0.92), rough=0.6, alpha=0.16, emission=(0.55, 0.70, 0.80), em_strength=0.4)
    grit = mat("PolypGrit", (0.62, 0.70, 0.76), rough=0.7, alpha=0.8)
    rng = random.Random(11)

    k.group("Rig_Core", (0.0, 0.0, 0.0))

    def lumpy(v):
        f = math.sin(v.x * 11.0 + 1.3) * math.sin(v.y * 9.0 + 0.4) * math.sin(v.z * 10.0 + 2.1)
        g = math.sin(v.x * 23.0) * math.sin(v.z * 19.0 + v.y * 7.0)
        return v * (1.0 + 0.22 * f + 0.07 * g)

    k.sphere(0.46, (0.0, 0.0, 0.0), flesh, scale=(1.0, 1.12, 0.92), segs=30, rings=20, name="CoreMass", deform=lumpy)
    # budding lobes, each with a dim eye-spot that opens and closes at will
    for i in range(9):
        a = rng.uniform(0, math.tau)
        b = rng.uniform(-0.9, 1.1)
        d = (math.cos(b) * math.cos(a), math.sin(b), math.cos(b) * math.sin(a))
        r = rng.uniform(0.13, 0.22)
        c = (d[0] * 0.42, d[1] * 0.46, d[2] * 0.38)
        k.sphere(r, c, flesh, scale=(1.0, rng.uniform(0.85, 1.2), 1.0), segs=14, rings=10, name="Lobe", deform=lumpy)
        if i % 2 == 0:
            ec = (c[0] + d[0] * r * 0.82, c[1] + d[1] * r * 0.82, c[2] + d[2] * r * 0.82)
            k.sphere(r * 0.30, ec, dark, segs=10, rings=6, name="EyePit")
            k.sphere(r * 0.15, (ec[0] + d[0] * r * 0.2, ec[1] + d[1] * r * 0.2, ec[2] + d[2] * r * 0.2), eye, segs=8, rings=5, name="EyeGleam")

    # hanging stalks that feel for the ground
    k.group("Rig_Stalks", (0.0, -0.30, 0.0))
    for i in range(7):
        a = math.tau * i / 7 + rng.uniform(-0.2, 0.2)
        r0 = rng.uniform(0.10, 0.26)
        ln = rng.uniform(0.55, 0.95)
        path = []
        for s in range(6):
            t = s / 5.0
            sway = math.sin(t * 3.0 + i) * 0.10 * t
            path.append((math.cos(a) * (r0 + sway + t * 0.10), -0.30 - t * ln, math.sin(a) * (r0 + sway + t * 0.10)))
        k.tube(path, 0.03, flesh, segs=7, radii=[0.060, 0.050, 0.040, 0.030, 0.022, 0.010], name="Stalk")
        k.sphere(0.028, path[-1], dark, segs=8, rings=5, name="StalkTip")

    # the whirlwind: three tilted bands of torn air, each carrying grit and ice
    bands = [("Rig_VortexA", 0.86, 0.10, 0.0, 12.0), ("Rig_VortexB", 1.16, -0.28, 28.0, -9.0), ("Rig_VortexC", 0.66, 0.44, -18.0, 16.0)]
    for name, radius, y, tilt_x, tilt_z in bands:
        k.group(name, (0.0, y, 0.0))
        for arc_i in range(3):
            start = arc_i * 120.0 + rng.uniform(-12, 12)
            k.torus(radius, 0.012 + 0.007 * arc_i, (0.0, y, 0.0), wind, rot=(tilt_x, start, tilt_z), segs=14, tube=6, name="WindBand", arc=rng.uniform(62.0, 96.0))
        for g in range(10):
            a = rng.uniform(0, math.tau)
            rr = radius + rng.uniform(-0.07, 0.07)
            p = (math.cos(a) * rr, y + rng.uniform(-0.10, 0.10), math.sin(a) * rr)
            s = rng.uniform(0.016, 0.042)
            k.box((s, s * rng.uniform(0.6, 1.4), s), p, grit, bevel=0.0, rot=(rng.uniform(0, 90), rng.uniform(0, 90), 0), name="Grit", segs=1)
    return k.finish(out_path)


# ---------------------------------------------------------------------------
# Brown Jenkin
# ---------------------------------------------------------------------------
def build_jenkin(out_path):
    """A large long-haired rat with a bearded, evilly human face and tiny human hands.
    About 0.62 m nose to rump and 0.30 m at the shoulder; stands on the floor at the origin."""
    k = Kit()
    k.uv_scale = 5.0
    fur = mat("JenkinFur", rough=0.94, tex=tex_leather("jenkin_fur", (0.13, 0.085, 0.055), (0.34, 0.24, 0.16), seed=91), normal_strength=1.4)
    fur_dark = mat("JenkinFurDark", (0.10, 0.07, 0.05), rough=0.96)
    skin = mat("JenkinSkin", rough=0.62, tex=tex_leather("jenkin_skin", (0.40, 0.34, 0.30), (0.66, 0.60, 0.54), seed=92), normal_strength=0.5)
    tail = mat("JenkinTail", (0.52, 0.36, 0.32), rough=0.56)
    tooth = mat("JenkinTooth", (0.84, 0.78, 0.60), rough=0.35)
    eye = mat("JenkinEye", (1.0, 0.72, 0.30), rough=0.2, emission=(1.0, 0.62, 0.20), em_strength=2.4)
    rng = random.Random(13)

    # hunched body, highest over the haunches
    k.group("Body")
    spine = [(-0.26, 0.17, 0.055, 0.060), (-0.20, 0.20, 0.105, 0.105), (-0.08, 0.215, 0.125, 0.120), (0.06, 0.20, 0.110, 0.105), (0.17, 0.19, 0.085, 0.085), (0.24, 0.20, 0.060, 0.062)]
    k.loft([ring_x(x, y, 0.0, ry, rz, 14, 0.15) for (x, y, ry, rz) in spine], fur, "Trunk", smooth=75.0)
    # shaggy tufts along the back and flanks
    for i in range(34):
        t = rng.uniform(0.05, 0.95)
        idx = min(len(spine) - 2, int(t * (len(spine) - 1)))
        f = t * (len(spine) - 1) - idx
        x = spine[idx][0] + (spine[idx + 1][0] - spine[idx][0]) * f
        y = spine[idx][1] + (spine[idx + 1][1] - spine[idx][1]) * f
        ry = spine[idx][2] + (spine[idx + 1][2] - spine[idx][2]) * f
        rz = spine[idx][3] + (spine[idx + 1][3] - spine[idx][3]) * f
        a = rng.uniform(-1.9, 1.9)
        base = (x, y + math.cos(a) * ry * 0.92, math.sin(a) * rz * 0.92)
        tip = (base[0] - rng.uniform(0.04, 0.08), base[1] + math.cos(a) * 0.02 - 0.012, base[2] + math.sin(a) * 0.035)
        k.tube([base, tip], 0.01, fur_dark if i % 3 == 0 else fur, segs=4, radii=[0.016, 0.002], name="Tuft")

    # head: a small old man's face on a rat's skull
    k.group("Rig_Head", (0.24, 0.21, 0.0))
    k.sphere(0.078, (0.30, 0.225, 0.0), fur, scale=(1.05, 0.95, 0.92), segs=16, rings=12, name="Skull")
    k.sphere(0.058, (0.345, 0.212, 0.0), skin, scale=(0.95, 1.0, 0.86), segs=16, rings=12, name="Face")
    k.cyl(0.018, 0.010, 0.05, (0.398, 0.208, 0.0), skin, segs=8, rot=(0, 0, -100), name="Nose")
    k.sphere(0.010, (0.424, 0.203, 0.0), fur_dark, segs=6, rings=4, name="NoseTip")
    for sz in (1, -1):
        k.sphere(0.016, (0.378, 0.238, sz * 0.030), fur_dark, segs=8, rings=5, name="EyeSocket")
        k.sphere(0.006, (0.390, 0.238, sz * 0.031), eye, segs=8, rings=5, name="Eye")
        k.box((0.040, 0.010, 0.014), (0.376, 0.256, sz * 0.030), fur_dark, bevel=0.003, rot=(0, 0, -14), name="Brow")
        # round, almost human ears
        k.lathe([(0.0, 0.0), (0.017, 0.003), (0.021, 0.009), (0.017, 0.013), (0.0, 0.010)], (0.262, 0.282, sz * 0.056), skin, segs=10, rot=(90, 0, sz * -20), name="Ear")
        # whiskers
        for w in range(3):
            k.tube([(0.405, 0.200, sz * 0.012), (0.44, 0.205 - w * 0.012, sz * (0.07 + w * 0.012))], 0.0015, tooth, segs=3, name="Whisker")
    k.group("Rig_Jaw", (0.33, 0.185, 0.0), parent="Rig_Head")
    k.sphere(0.040, (0.358, 0.180, 0.0), skin, scale=(1.0, 0.55, 0.8), segs=12, rings=8, name="Jaw")
    for sz in (0.008, -0.008):
        k.box((0.007, 0.028, 0.010), (0.392, 0.184, sz), tooth, bevel=0.002, name="Incisor")
    for i in range(9):
        a = -1.2 + i * 0.3
        k.tube([(0.352, 0.166, math.sin(a) * 0.028), (0.348 + rng.uniform(-0.01, 0.02), 0.085 + rng.uniform(0, 0.03), math.sin(a) * 0.045)], 0.004, fur_dark, segs=4, radii=[0.010, 0.001], name="Beard")
    k.group("Rig_Head")

    # forelimbs ending in tiny human hands
    for side, grp in ((1, "Rig_ArmNear"), (-1, "Rig_ArmFar")):
        sh = (0.17, 0.15, side * 0.075)
        k.group(grp, sh)
        el = (0.16, 0.075, side * 0.085)
        wr = (0.215, 0.022, side * 0.085)
        k.tube([sh, el, wr], 0.018, fur, segs=6, radii=[0.026, 0.018, 0.012], name="Foreleg")
        k.sphere(0.017, (wr[0] + 0.012, 0.014, wr[2]), skin, scale=(1.3, 0.6, 1.0), segs=8, rings=5, name="Palm")
        for f in range(4):
            fz = wr[2] + (f - 1.5) * 0.008
            k.tube([(wr[0] + 0.022, 0.014, fz), (wr[0] + 0.045, 0.012, fz + (f - 1.5) * 0.003), (wr[0] + 0.058, 0.004, fz + (f - 1.5) * 0.004)], 0.004, skin, segs=4, radii=[0.0045, 0.004, 0.003], name="Finger")
        k.tube([(wr[0] + 0.012, 0.016, wr[2] + side * 0.014), (wr[0] + 0.030, 0.012, wr[2] + side * 0.026)], 0.004, skin, segs=4, name="Thumb")

    # powerful hind legs
    for side, grp in ((1, "Rig_LegNear"), (-1, "Rig_LegFar")):
        hip = (-0.14, 0.15, side * 0.09)
        k.group(grp, hip)
        k.sphere(0.075, (-0.13, 0.12, side * 0.10), fur, scale=(1.1, 1.0, 0.7), segs=12, rings=8, name="Haunch")
        knee = (-0.06, 0.07, side * 0.11)
        heel = (-0.15, 0.03, side * 0.11)
        toe = (-0.03, 0.012, side * 0.11)
        k.tube([knee, heel], 0.016, fur, segs=6, radii=[0.022, 0.012], name="Shank")
        k.tube([heel, toe], 0.012, skin, segs=6, radii=[0.012, 0.014], name="Foot")
        for f in range(3):
            k.cyl(0.004, 0.001, 0.03, (toe[0] + 0.02, 0.010, toe[2] + (f - 1) * 0.010), tooth, segs=4, rot=(0, 0, -95), name="ToeClaw")

    # long naked tail, ringed like a rat's
    k.group("Rig_Tail", (-0.26, 0.15, 0.0))
    path = []
    radii = []
    for i in range(12):
        t = i / 11.0
        path.append((-0.26 - t * 0.50, 0.15 - math.sin(t * math.pi * 0.9) * 0.10 + t * t * 0.10, math.sin(t * 5.0) * 0.06))
        radii.append(0.020 * (1 - t) + 0.003)
    k.tube(path, 0.01, tail, segs=8, radii=radii, name="Tail")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
# Night-Gaunt
# ---------------------------------------------------------------------------
def build_nightgaunt(out_path):
    """Lean, rubbery-black and faceless, with inward-curving horns, bat wings and a barbed tail.
    Drawn in its gliding pose, body sloped forward; about 2 m long. Origin at the hips."""
    k = Kit()
    k.uv_scale = 2.0
    hide = mat("GauntHide", rough=0.66, tex=tex_leather("gaunt_hide", (0.035, 0.040, 0.055), (0.13, 0.14, 0.18), seed=101), normal_strength=0.8)
    wing = mat("GauntWing", (0.07, 0.075, 0.10), rough=0.72)
    horn = mat("GauntHorn", (0.11, 0.11, 0.13), rough=0.45)

    def lean(p, ang=-38.0):
        """Tilt an upright figure forward about the hips (so it glides head-first toward +x)."""
        a = math.radians(ang)
        x, y, z = p
        return (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a), z)

    def lring(cx, cy, rx, rz, sides=12):
        return [lean(p) for p in ellipse(cx, cy, 0.0, rx, rz, sides)]

    # torso: narrow waist, deep ribbed chest, sloping shoulders
    k.group("Body")
    torso = [(0.0, -0.04, 0.085, 0.120), (0.0, 0.08, 0.075, 0.105), (0.01, 0.24, 0.070, 0.095), (0.03, 0.40, 0.105, 0.135), (0.04, 0.54, 0.118, 0.165), (0.03, 0.64, 0.090, 0.150), (0.02, 0.70, 0.050, 0.070)]
    k.loft([lring(cx, cy, rx, rz, 14) for (cx, cy, rx, rz) in torso], hide, "Torso", smooth=75.0)
    for i in range(4):
        y = 0.34 + i * 0.065
        for sz in (1, -1):
            k.tube([lean((0.10, y, sz * 0.03)), lean((0.085, y - 0.012, sz * 0.10)), lean((0.02, y - 0.02, sz * 0.145))], 0.008, hide, segs=5, name="Rib")
    for i in range(6):
        k.sphere(0.022, lean((-0.075, 0.14 + i * 0.09, 0.0)), hide, scale=(0.9, 1.0, 0.9), segs=8, rings=5, name="Vertebra")

    # head: smooth and featureless where a face should be, crowned by two horns that curve toward each other
    k.group("Rig_Head", lean((0.02, 0.70, 0.0)))
    k.loft([lring(0.02, 0.69, 0.042, 0.046, 10), lring(0.03, 0.78, 0.036, 0.040, 10)], hide, "Neck", smooth=70.0)

    def blank(v):
        return v

    hc = lean((0.05, 0.88, 0.0))
    k.sphere(0.105, hc, hide, scale=(1.05, 1.22, 0.88), segs=22, rings=16, rot=(0, 0, -38), name="Skull", deform=blank)
    for sz in (1, -1):
        base = lean((0.03, 0.96, sz * 0.060))
        mid = lean((0.02, 1.10, sz * 0.105))
        top = lean((0.05, 1.21, sz * 0.070))
        tip = lean((0.07, 1.25, sz * 0.022))
        k.tube([base, mid, top, tip], 0.02, horn, segs=7, radii=[0.028, 0.022, 0.013, 0.003], name="Horn")
        # pointed ears swept back
        k.cyl(0.022, 0.002, 0.11, lean((-0.02, 0.93, sz * 0.092)), hide, segs=6, rot=(sz * 28, 0, -38 + 24), name="Ear")

    # arms: long, hanging forward with hooked paws ready to clutch
    for side, grp in ((1, "Rig_ArmNear"), (-1, "Rig_ArmFar")):
        sh = lean((0.04, 0.60, side * 0.17))
        k.group(grp, sh)
        el = lean((0.20, 0.34, side * 0.21))
        wr = lean((0.36, 0.10, side * 0.17))
        k.sphere(0.052, sh, hide, segs=10, rings=7, name="Shoulder")
        k.tube([sh, el], 0.03, hide, segs=8, radii=[0.040, 0.028], name="UpperArm")
        k.sphere(0.030, el, hide, segs=8, rings=5, name="Elbow")
        k.tube([el, wr], 0.024, hide, segs=8, radii=[0.027, 0.020], name="Forearm")
        k.sphere(0.034, wr, hide, scale=(1.2, 0.8, 1.0), segs=8, rings=5, name="Paw")
        for f in range(4):
            fz = (f - 1.5) * 0.017
            k.tube([wr, (wr[0] + 0.06, wr[1] - 0.05, wr[2] + fz), (wr[0] + 0.07, wr[1] - 0.13, wr[2] + fz * 1.2), (wr[0] + 0.03, wr[1] - 0.18, wr[2] + fz)],
                   0.008, horn, segs=5, radii=[0.012, 0.010, 0.007, 0.001], name="Talon")

    # legs: trailing behind, thin and hoofless
    k.group("Rig_Legs", (0.0, 0.0, 0.0))
    for side in (1, -1):
        hip = lean((0.0, 0.0, side * 0.075))
        knee = lean((0.10, -0.40, side * 0.085))
        ankle = lean((-0.04, -0.80, side * 0.080))
        toe = lean((0.08, -0.92, side * 0.080))
        k.tube([hip, knee], 0.04, hide, segs=8, radii=[0.060, 0.036], name="Thigh")
        k.sphere(0.038, knee, hide, segs=8, rings=5, name="Knee")
        k.tube([knee, ankle], 0.028, hide, segs=8, radii=[0.034, 0.020], name="Shin")
        k.tube([ankle, toe], 0.02, hide, segs=6, radii=[0.022, 0.008], name="Foot")
        for f in (-1, 1):
            k.cyl(0.007, 0.001, 0.07, (toe[0] + 0.02, toe[1] - 0.02, toe[2] + f * 0.014), horn, segs=5, rot=(0, 0, -150), name="FootClaw")

    # barbed tail lashing behind
    k.group("Rig_Tail", lean((-0.07, 0.0, 0.0)))
    path = []
    radii = []
    for i in range(12):
        t = i / 11.0
        p = lean((-0.07 - t * 0.20 - math.sin(t * 3.0) * 0.12, -t * 1.15, math.sin(t * 4.2) * 0.10))
        path.append(p)
        radii.append(0.030 * (1 - t) + 0.006)
    k.tube(path, 0.02, hide, segs=7, radii=radii, name="Tail")
    end = path[-1]
    k.cyl(0.036, 0.0, 0.12, (end[0] - 0.04, end[1] - 0.03, end[2]), horn, segs=4, rot=(0, 0, 128), name="Barb")
    for sgn in (1, -1):
        k.cyl(0.014, 0.0, 0.08, (end[0] + 0.005, end[1] + sgn * 0.02 + 0.01, end[2] + sgn * 0.03), horn, segs=4, rot=(sgn * 60, 0, 60), name="BarbHook")

    # bat wings: an arm and four long fingers with membrane between, spread wide in the glide
    for side, grp in ((1, "Rig_WingNear"), (-1, "Rig_WingFar")):
        root = lean((-0.05, 0.56, side * 0.11))
        k.group(grp, root)
        wrist = (root[0] - 0.10, root[1] + 0.46, side * 0.74)
        k.tube([root, ((root[0] + wrist[0]) / 2 - 0.05, (root[1] + wrist[1]) / 2 + 0.07, side * 0.40), wrist], 0.03, hide, segs=7, radii=[0.036, 0.028, 0.020], name="WingArm")
        k.cyl(0.012, 0.001, 0.10, (wrist[0] + 0.04, wrist[1] + 0.05, wrist[2]), horn, segs=5, rot=(0, 0, -30), name="WingThumb")
        tips = [
            (wrist[0] + 0.30, wrist[1] + 0.02, side * 1.02),
            (wrist[0] - 0.12, wrist[1] + 0.10, side * 1.58),
            (wrist[0] - 0.62, wrist[1] - 0.18, side * 1.36),
            (wrist[0] - 0.90, wrist[1] - 0.52, side * 0.84),
            (root[0] - 0.72, root[1] - 0.50, side * 0.14),
        ]
        for tp in tips[:-1]:
            k.tube([wrist, ((wrist[0] + tp[0]) / 2, (wrist[1] + tp[1]) / 2 + 0.03, (wrist[2] + tp[2]) / 2), tp], 0.012, hide, segs=5, radii=[0.018, 0.012, 0.004], name="WingFinger")
        _membrane(k, wrist, tips, wing, "Membrane", sag=0.20)
        # inner panel from shoulder to the trailing edge
        _membrane(k, root, [wrist, tips[-2], tips[-1]], wing, "InnerMembrane", sag=0.10)
    return k.finish(out_path)
