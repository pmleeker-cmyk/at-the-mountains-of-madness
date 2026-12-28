"""
The creatures of Chapters V-VIII and the third field companion, built from script:

  * creature_deep_one.glb            Innsmouth Deep One stalker (Ch. V)
  * creature_dunwich_horror.glb      the Dunwich Horror, as the Powder of Ibn-Ghazi reveals it (Ch. VI)
  * creature_voormis.glb             Voormis, the glacial sentinel of Commoriom (Ch. VII)
  * creature_black_stone_entity.glb  the toad-horror of the Black Stone (Ch. VIII)
  * char_wilmarth_field.glb          Prof. Wilmarth dressed for the Vermont hills

Creatures follow build_creatures.py: they face +x, stand on y = 0 at the origin, and every part
that moves is its own node named Rig_*. Each stays under 12,000 triangles. Shapes are broad and
few so the ink outline reads; colour is flat painted texture, never gloss for its own sake.
"""

import math
import random

from build_creatures import _membrane, ring_x
from build_hero_creatures import blob_ring, lumps
from build_rpg_campus import Scholar, _bent_arm, _face_mats, _hanging_arm, _head, _legs_and_trunk, _stand, tex_plaid
from build_rpg_relics_and_companions import _scarf
from northwing_kit import Kit, ellipse, mat, tex_cloth, tex_leather, tex_stone, tex_tweed


def _lerp3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def _claw(k, base, tip, r, material, name="Claw"):
    k.tube([base, _lerp3(base, tip, 0.55), tip], r, material, segs=4, radii=[r, r * 0.7, r * 0.08], name=name)


# ===========================================================================
# Chapter V: the Deep One
# ===========================================================================
def build_deep_one(out_path):
    """An Innsmouth Deep One: a hunched, grey-green amphibian that walks half like a man. Fish-frog
    head with pale bulging eyes that never shut, pulsing gill slits down the neck, a ridged back fin,
    a white belly, and long webbed claws. About 1.65 m as it stoops."""
    k = Kit()
    k.uv_scale = 3.0
    # v5.8 wet / matte separation: back and fins are slick as tar straight out of the harbour
    # (rough 0.14-0.16, a touch metallic for a hard highlight); the pale belly stays soft and matte.
    scale = mat("DeepOneScale", rough=0.14, metal=0.22, tex=tex_leather("deep_one_scale", (0.050, 0.080, 0.066), (0.22, 0.30, 0.24), seed=201), normal_strength=1.7)
    belly = mat("DeepOneBelly", rough=0.62, tex=tex_leather("deep_one_belly", (0.42, 0.46, 0.40), (0.72, 0.76, 0.68), seed=203), normal_strength=0.7)
    fin = mat("DeepOneFin", rough=0.16, metal=0.18, tex=tex_leather("deep_one_fin", (0.030, 0.070, 0.078), (0.13, 0.26, 0.25), seed=205), normal_strength=1.0)
    gill = mat("DeepOneGill", (0.52, 0.070, 0.080), rough=0.22, emission=(0.60, 0.06, 0.07), em_strength=0.5)
    eye = mat("DeepOneEye", (0.70, 0.80, 0.50), rough=0.06, emission=(0.62, 0.84, 0.46), em_strength=2.2)
    pupil = mat("DeepOnePupil", (0.012, 0.014, 0.012), rough=0.2)
    claw = mat("DeepOneClaw", (0.085, 0.080, 0.060), rough=0.40)
    tooth = mat("DeepOneTooth", (0.80, 0.80, 0.66), rough=0.35)
    mouth = mat("DeepOneMouth", (0.050, 0.020, 0.030), rough=0.5)

    # trunk: pelvis low and back, the spine curving up and forward into a heavy stoop
    k.group("Body")
    spine = [(-0.06, 0.70, 0.150, 0.170), (-0.04, 0.82, 0.185, 0.215), (0.00, 0.98, 0.200, 0.235), (0.07, 1.14, 0.205, 0.250), (0.15, 1.28, 0.185, 0.245), (0.22, 1.38, 0.140, 0.180), (0.27, 1.44, 0.105, 0.120)]
    k.loft([ellipse(x, y, 0.0, rx, rz, 14, front=0.03, back=0.05) for (x, y, rx, rz) in spine], scale, "Trunk", smooth=80.0)
    k.sphere(0.19, (0.10, 0.98, 0.0), belly, scale=(0.66, 1.42, 0.92), segs=14, rings=10, name="BellyPlate")
    # back fin: bony rays with membrane between, from the skull down to the tail stump
    rays = []
    for i in range(8):
        t = i / 7.0
        idx = min(len(spine) - 2, int((1.0 - t) * (len(spine) - 1)))
        f = (1.0 - t) * (len(spine) - 1) - idx
        sx = spine[idx][0] + (spine[idx + 1][0] - spine[idx][0]) * f
        sy = spine[idx][1] + (spine[idx + 1][1] - spine[idx][1]) * f
        srx = spine[idx][2] + (spine[idx + 1][2] - spine[idx][2]) * f
        base = (sx - srx - 0.02, sy, 0.0)
        h = 0.10 + 0.13 * math.sin(t * math.pi) + (0.03 if i % 2 == 0 else 0.0)
        tip = (base[0] - h * 0.95, base[1] + h * 0.42, 0.0)
        rays.append((base, tip))
        k.tube([base, tip], 0.012, fin, segs=4, radii=[0.016, 0.003], name="FinRay")
    for i in range(len(rays) - 1):
        _membrane(k, _lerp3(rays[i][0], rays[i + 1][0], 0.5), [rays[i][1], rays[i + 1][1]], fin, "FinWeb", sag=0.20, steps=3)
        _membrane(k, rays[i][1], [rays[i][0], rays[i + 1][0]], fin, "FinWebRoot", sag=0.0, steps=1)
    k.tube([(-0.16, 0.74, 0.0), (-0.30, 0.66, 0.0), (-0.40, 0.52, 0.0)], 0.05, scale, segs=7, radii=[0.085, 0.050, 0.012], name="TailStump")
    rng = random.Random(51)
    for i in range(26):
        a = rng.uniform(1.9, 4.4)
        y = rng.uniform(0.80, 1.34)
        r = 0.21 + (y - 0.8) * 0.03
        k.sphere(rng.uniform(0.018, 0.030), (0.06 + (y - 0.8) * 0.22 + math.cos(a) * r * 0.86, y, math.sin(a) * r * 1.08), scale, scale=(1.0, 0.75, 1.0), segs=5, rings=3, name="Scute")

    # head: broad and flat, all mouth, the eyes set wide on the sides and too large
    k.group("Rig_Head", (0.27, 1.44, 0.0))
    k.sphere(0.17, (0.40, 1.50, 0.0), scale, scale=(1.28, 0.74, 1.06), segs=16, rings=10, deform=lumps(2.0, 0.05), name="Skull")
    k.sphere(0.12, (0.50, 1.47, 0.0), scale, scale=(1.20, 0.52, 1.20), segs=14, rings=8, name="Snout")
    k.box((0.20, 0.012, 0.250), (0.515, 1.448, 0.0), mouth, bevel=0.004, name="MouthSlit")
    for sz in (1, -1):
        k.sphere(0.066, (0.43, 1.565, sz * 0.128), scale, scale=(1.0, 0.9, 0.8), segs=10, rings=6, name="EyeTurret")
        k.sphere(0.050, (0.445, 1.570, sz * 0.146), eye, segs=12, rings=8, name="Eye")
        k.sphere(0.030, (0.455, 1.570, sz * 0.186), pupil, scale=(1.25, 0.55, 0.4), segs=8, rings=5, name="Pupil")
        k.sphere(0.058, (0.435, 1.596, sz * 0.136), scale, scale=(1.0, 0.55, 0.95), segs=8, rings=5, name="EyeLid")
        k.sphere(0.012, (0.622, 1.490, sz * 0.030), mouth, segs=5, rings=3, name="Nostril")
        # three gill slits raked down each side of the neck
        for g in range(3):
            k.box((0.014, 0.110 - g * 0.014, 0.012), (0.325 - g * 0.045, 1.415 - g * 0.012, sz * (0.118 + g * 0.022)), gill, bevel=0.004, rot=(0, sz * 12, -24), name="GillSlit")
            k.box((0.020, 0.118 - g * 0.014, 0.010), (0.312 - g * 0.045, 1.418 - g * 0.012, sz * (0.112 + g * 0.022)), scale, bevel=0.005, rot=(0, sz * 12, -24), name="GillFlap")
        k.tube([(0.30, 1.56, sz * 0.13), (0.20, 1.60, sz * 0.22)], 0.012, fin, segs=4, radii=[0.014, 0.003], name="EarRay")
        k.tube([(0.30, 1.50, sz * 0.15), (0.19, 1.50, sz * 0.25)], 0.012, fin, segs=4, radii=[0.014, 0.003], name="EarRay")
        _membrane(k, (0.31, 1.53, sz * 0.14), [(0.20, 1.60, sz * 0.22), (0.19, 1.50, sz * 0.25)], fin, "EarFin", sag=0.12, steps=3)
    # crest of short rays over the skull
    crest = []
    for i in range(5):
        base = (0.50 - i * 0.065, 1.61 + math.sin(i * 0.8) * 0.012, 0.0)
        tip = (base[0] - 0.045, base[1] + 0.07 + 0.03 * math.sin(i * 1.1 + 0.5), 0.0)
        crest.append((base, tip))
        k.tube([base, tip], 0.008, fin, segs=4, radii=[0.011, 0.002], name="CrestRay")
    for i in range(len(crest) - 1):
        _membrane(k, _lerp3(crest[i][0], crest[i + 1][0], 0.5), [crest[i][1], crest[i + 1][1]], fin, "CrestWeb", sag=0.15, steps=2)
    k.group("Rig_Jaw", (0.36, 1.445, 0.0), parent="Rig_Head")
    k.sphere(0.115, (0.485, 1.425, 0.0), belly, scale=(1.22, 0.36, 1.16), segs=14, rings=6, name="Jaw")
    k.sphere(0.10, (0.37, 1.385, 0.0), belly, scale=(1.0, 0.62, 1.25), segs=12, rings=6, name="ThroatSac")
    for i in range(9):
        a = -1.25 + i * 0.3125
        k.tube([(0.50 + math.cos(a) * 0.115, 1.438, math.sin(a) * 0.115), (0.50 + math.cos(a) * 0.118, 1.470, math.sin(a) * 0.118)], 0.005, tooth, segs=4, radii=[0.0065, 0.0008], name="Tooth")

    # arms: long, hanging forward of the knees, the hands webbed and clawed
    for side, grp in ((1, "Rig_ArmNear"), (-1, "Rig_ArmFar")):
        sh = (0.17, 1.32, side * 0.235)
        k.group(grp, sh)
        el = (0.22, 0.98, side * 0.300)
        wr = (0.40, 0.72, side * 0.290)
        k.sphere(0.085, sh, scale, scale=(1.0, 1.0, 0.9), segs=10, rings=6, name="Shoulder")
        k.tube([sh, el, wr], 0.05, scale, segs=8, radii=[0.074, 0.056, 0.040], name="Arm")
        k.tube([(el[0] - 0.05, el[1] + 0.04, el[2]), (el[0] - 0.15, el[1] + 0.10, el[2])], 0.01, fin, segs=4, radii=[0.014, 0.002], name="ElbowSpur")
        _membrane(k, _lerp3(sh, el, 0.6), [(el[0] - 0.15, el[1] + 0.10, el[2]), _lerp3(el, wr, 0.55)], fin, "ArmFin", sag=0.12, steps=3)
        k.sphere(0.052, (wr[0] + 0.03, wr[1] - 0.03, wr[2]), scale, scale=(1.15, 0.8, 1.1), segs=8, rings=5, name="Palm")
        tips = []
        for f in range(4):
            a = (f - 1.5) * 0.36
            knuckle = (wr[0] + 0.07 + math.cos(a) * 0.02, wr[1] - 0.07, wr[2] + math.sin(a) * 0.055)
            tipf = (wr[0] + 0.12 + math.cos(a) * 0.10, wr[1] - 0.22 + abs(f - 1.5) * 0.02, wr[2] + math.sin(a) * 0.20)
            k.tube([(wr[0] + 0.04, wr[1] - 0.04, wr[2] + math.sin(a) * 0.03), knuckle, tipf], 0.014, scale, segs=5, radii=[0.018, 0.015, 0.009], name="Finger")
            _claw(k, tipf, (tipf[0] + 0.03, tipf[1] - 0.075, tipf[2] + math.sin(a) * 0.02), 0.010, claw)
            tips.append(tipf)
        _membrane(k, (wr[0] + 0.05, wr[1] - 0.05, wr[2]), tips, fin, "HandWeb", sag=0.22, steps=3)

    # legs: bent like a frog's even standing, on long webbed feet
    for side, grp in ((1, "Rig_LegNear"), (-1, "Rig_LegFar")):
        hip = (-0.03, 0.76, side * 0.135)
        k.group(grp, hip)
        knee = (0.19, 0.47, side * 0.185)
        ankle = (-0.07, 0.13, side * 0.165)
        k.sphere(0.125, (0.02, 0.70, side * 0.145), scale, scale=(1.1, 1.05, 0.82), segs=10, rings=7, name="Haunch")
        k.tube([hip, knee], 0.08, scale, segs=8, radii=[0.110, 0.070], name="Thigh")
        k.tube([knee, ankle], 0.05, scale, segs=8, radii=[0.066, 0.040], name="Shank")
        k.sphere(0.066, knee, scale, segs=8, rings=5, name="Knee")
        toes = []
        for f in range(3):
            a = (f - 1) * 0.42
            toe = (0.24 + math.cos(a) * 0.04, 0.022, ankle[2] + math.sin(a) * 0.30 * 0.6 + (f - 1) * 0.02)
            k.tube([ankle, (0.06, 0.05, ankle[2] + (f - 1) * 0.04), toe], 0.02, scale, segs=5, radii=[0.036, 0.024, 0.012], name="Toe")
            _claw(k, toe, (toe[0] + 0.06, 0.006, toe[2]), 0.011, claw, "ToeClaw")
            toes.append(toe)
        _membrane(k, (ankle[0] + 0.03, 0.04, ankle[2]), toes, fin, "FootWeb", sag=0.18, steps=3)
        k.tube([ankle, (ankle[0] - 0.07, 0.03, ankle[2])], 0.02, scale, segs=5, radii=[0.034, 0.012], name="Heel")
    return k.finish(out_path)


# ===========================================================================
# Chapter VI: the Dunwich Horror
# ===========================================================================
def build_dunwich_horror(out_path):
    """Wilbur Whateley's twin, as the Powder of Ibn-Ghazi shows it for a few seconds: a towering,
    lopsided heap of grey jelly shot through with violet veins, ropes of grasping limbs with sucking
    mouths, bulging eyes all over it, and on top half a face that is almost a man's. About 4.3 m.
    The jelly is translucent on purpose: Godot fades the whole thing in and out with the dust."""
    k = Kit()
    k.uv_scale = 1.2
    # v5.8 wet / matte separation: glistening jelly (rough 0.12) over a dry, ropy hide (0.78),
    # with the veins and eyes burning harder through both.
    jelly = mat("DunwichJelly", rough=0.12, tex=tex_stone("dunwich_jelly", (0.20, 0.17, 0.25), (0.50, 0.46, 0.58), seed=211), normal_strength=0.9, alpha=0.62)
    hide = mat("DunwichHide", rough=0.78, tex=tex_leather("dunwich_hide", (0.090, 0.072, 0.110), (0.30, 0.25, 0.34), seed=213), normal_strength=1.5)
    vein = mat("DunwichVein", (0.56, 0.22, 0.86), rough=0.25, emission=(0.62, 0.24, 1.0), em_strength=2.8)
    face = mat("DunwichFace", rough=0.66, tex=tex_leather("dunwich_face", (0.50, 0.44, 0.42), (0.80, 0.74, 0.70), seed=215), normal_strength=0.6)
    eye = mat("DunwichEye", (0.96, 0.62, 0.70), rough=0.06, emission=(1.0, 0.40, 0.54), em_strength=3.4)
    pupil = mat("DunwichPupil", (0.02, 0.0, 0.03), rough=0.2)
    maw = mat("DunwichMaw", (0.22, 0.030, 0.090), rough=0.42)
    tooth = mat("DunwichTooth", (0.82, 0.78, 0.66), rough=0.4)
    rng = random.Random(61)

    # the lower heap: wide, slumped to one side, standing on a ring of stump legs
    k.group("Body")
    low = [(0.00, 0.10, 0.0, 1.05, 0.95), (0.05, 0.45, 0.02, 1.30, 1.12), (0.12, 0.90, 0.05, 1.28, 1.08), (0.10, 1.40, 0.04, 1.10, 0.96), (0.02, 1.85, 0.0, 0.94, 0.84), (-0.06, 2.20, -0.02, 0.80, 0.72)]
    k.loft([blob_ring(cx, y, cz, rx, rz, 18, i * 1.3, lobes=5, amp=0.10) for i, (cx, y, cz, rx, rz) in enumerate(low)], jelly, "LowerMass", smooth=80.0)
    for i in range(9):
        a = math.tau * i / 9 + 0.2
        r = 0.86 + 0.10 * math.sin(i * 2.1)
        foot = (math.cos(a) * (r + 0.16), 0.13, math.sin(a) * (r * 0.9 + 0.10))
        k.tube([(math.cos(a) * r * 0.8, 0.62, math.sin(a) * r * 0.72), (math.cos(a) * (r + 0.06), 0.30, math.sin(a) * (r * 0.9 + 0.04)), foot], 0.16, hide, segs=7,
               radii=[0.20, 0.17, 0.21], name="StumpLeg")
        for c in (-0.5, 0.5):
            _claw(k, (foot[0], 0.05, foot[2]), (foot[0] + math.cos(a + c) * 0.24, 0.012, foot[2] + math.sin(a + c) * 0.24), 0.045, tooth, "Hoof")
    # veins climbing the heap
    for i in range(9):
        a0 = math.tau * i / 9 + 0.5
        path = []
        for s in range(9):
            t = s / 8.0
            y = 0.25 + t * 1.85
            idx = min(len(low) - 2, int(t * (len(low) - 1)))
            f = t * (len(low) - 1) - idx
            rx = low[idx][3] + (low[idx + 1][3] - low[idx][3]) * f
            rz = low[idx][4] + (low[idx + 1][4] - low[idx][4]) * f
            a = a0 + math.sin(t * 5.0 + i) * 0.22
            path.append((0.06 + math.cos(a) * rx * 1.02, y, math.sin(a) * rz * 1.02))
        k.tube(path, 0.022, vein, segs=4, radii=[0.034 - 0.024 * (s / 8.0) for s in range(9)], name="Vein")
    # eyes and sucking mouths scattered over the front
    for i in range(7):
        a = rng.uniform(-0.3, 1.9)
        y = rng.uniform(0.55, 1.90)
        r = 1.16 - abs(y - 0.8) * 0.20
        pos = (0.08 + math.cos(a) * r, y, math.sin(a) * r * 0.86)
        er = rng.uniform(0.075, 0.125)
        k.torus(er * 1.15, er * 0.36, pos, hide, rot=(90, 0, 90 - math.degrees(a)), segs=8, tube=4, name="EyeLid")
        k.sphere(er, pos, eye, segs=10, rings=7, name="BodyEye")
        k.sphere(er * 0.42, (pos[0] + math.cos(a) * er * 0.78, y, pos[2] + math.sin(a) * er * 0.78), pupil, segs=6, rings=4, name="BodyPupil")
    for i in range(4):
        a = rng.uniform(0.0, 1.7)
        y = rng.uniform(0.40, 1.50)
        r = 1.20 - abs(y - 0.8) * 0.2
        pos = (0.08 + math.cos(a) * r, y, math.sin(a) * r * 0.86)
        k.torus(0.10, 0.05, pos, maw, rot=(90, 0, 90 - math.degrees(a)), segs=9, tube=5, name="SuckerMouth")

    # the upper mass leans the other way and carries the face
    k.group("Rig_Upper", (-0.06, 2.10, 0.0))
    up = [(-0.06, 2.05, -0.02, 0.78, 0.70), (-0.02, 2.45, 0.02, 0.86, 0.74), (0.10, 2.90, 0.06, 0.80, 0.66), (0.24, 3.35, 0.06, 0.62, 0.54), (0.34, 3.72, 0.04, 0.42, 0.38), (0.38, 3.95, 0.02, 0.20, 0.18)]
    k.loft([blob_ring(cx, y, cz, rx, rz, 16, i * 1.7 + 2.0, lobes=4, amp=0.11) for i, (cx, y, cz, rx, rz) in enumerate(up)], jelly, "UpperMass", smooth=80.0)
    for i in range(6):
        a0 = math.tau * i / 6 + 0.9
        path = []
        for s in range(7):
            t = s / 6.0
            idx = min(len(up) - 2, int(t * (len(up) - 1)))
            f = t * (len(up) - 1) - idx
            cx = up[idx][0] + (up[idx + 1][0] - up[idx][0]) * f
            rx = up[idx][3] + (up[idx + 1][3] - up[idx][3]) * f
            rz = up[idx][4] + (up[idx + 1][4] - up[idx][4]) * f
            a = a0 + math.sin(t * 4.0 + i * 2.0) * 0.25
            path.append((cx + math.cos(a) * rx * 1.02, 2.10 + t * 1.75, math.sin(a) * rz * 1.02))
        k.tube(path, 0.02, vein, segs=4, radii=[0.030 - 0.020 * (s / 6.0) for s in range(7)], name="UpperVein")
    for i in range(3):
        a = (0.2, 1.1, -0.5)[i]
        y = (2.55, 3.00, 3.20)[i]
        pos = (0.06 + math.cos(a) * 0.84, y, math.sin(a) * 0.66)
        k.sphere(0.10, pos, eye, segs=10, rings=7, name="UpperEye")
        k.sphere(0.042, (pos[0] + math.cos(a) * 0.078, y, pos[2] + math.sin(a) * 0.078), pupil, segs=6, rings=4, name="UpperPupil")

    # half a face: one side finished, the other never formed
    k.group("Rig_Face", (0.36, 3.70, 0.0), parent="Rig_Upper")
    k.sphere(0.34, (0.50, 3.78, 0.0), face, scale=(0.72, 1.12, 0.92), segs=16, rings=12, deform=lumps(4.0, 0.07), name="FaceMask")
    k.sphere(0.30, (0.36, 3.74, 0.0), hide, scale=(0.9, 1.25, 1.05), segs=10, rings=7, name="FaceHood")
    k.sphere(0.07, (0.72, 3.90, 0.115), hide, scale=(0.6, 0.8, 1.2), segs=8, rings=5, name="Socket")
    k.sphere(0.052, (0.735, 3.90, 0.115), eye, segs=10, rings=7, name="FaceEye")
    k.sphere(0.022, (0.778, 3.90, 0.118), pupil, segs=6, rings=4, name="FacePupil")
    k.box((0.05, 0.022, 0.15), (0.725, 3.985, 0.115), face, bevel=0.008, rot=(8, 0, -10), name="Brow")
    k.sphere(0.11, (0.70, 3.92, -0.13), jelly, scale=(0.7, 1.2, 1.0), segs=8, rings=6, name="UnformedSide")
    k.tube([(0.725, 3.92, 0.0), (0.775, 3.80, 0.0), (0.745, 3.74, 0.0)], 0.03, face, segs=6, radii=[0.022, 0.036, 0.026], name="Nose")
    k.box((0.06, 0.07, 0.20), (0.715, 3.62, 0.02), maw, bevel=0.02, rot=(0, 0, 8), name="SlackMouth")
    for i in range(5):
        k.tube([(0.735, 3.652, -0.05 + i * 0.035), (0.740, 3.615 - (i % 2) * 0.012, -0.05 + i * 0.035)], 0.008, tooth, segs=4, radii=[0.010, 0.003], name="Tooth")
    for i in range(6):
        z = -0.20 + i * 0.08
        k.tube([(0.60, 3.52, z), (0.68 + rng.uniform(-0.04, 0.06), 3.28 + rng.uniform(-0.1, 0.06), z * 1.3), (0.62 + rng.uniform(-0.05, 0.10), 3.02 + rng.uniform(-0.1, 0.1), z * 1.5)], 0.03, hide, segs=5,
               radii=[0.040, 0.026, 0.006], name="ChinTendril")
    for i in range(7):
        a = -1.4 + i * 0.45
        k.tube([(0.40 + math.cos(a) * 0.05, 4.05, math.sin(a) * 0.22), (0.30 + rng.uniform(-0.1, 0.1), 4.24 + rng.uniform(0.0, 0.14), math.sin(a) * 0.34)], 0.02, hide, segs=4, radii=[0.030, 0.004],
               name="ScalpSpine")

    # the grasping limbs: more on one side than the other, each ending in a sucking mouth ringed with hooks
    limbs = [
        ("Rig_Upper", (0.52, 2.95, 0.46), [(1.15, 3.25, 0.70), (1.75, 2.90, 0.62), (2.10, 2.35, 0.40)], 0.17),
        ("Rig_Upper", (0.60, 2.55, 0.10), [(1.30, 2.60, 0.26), (1.90, 2.15, 0.20), (2.20, 1.60, 0.10)], 0.19),
        ("Rig_Upper", (0.40, 3.20, -0.42), [(0.90, 3.70, -0.80), (1.42, 3.72, -0.96), (1.82, 3.30, -0.86)], 0.14),
        (None, (0.95, 1.55, 0.62), [(1.60, 1.70, 0.86), (2.10, 1.25, 0.86), (2.28, 0.72, 0.70)], 0.18),
        (None, (-0.72, 1.70, 0.52), [(-1.32, 2.10, 0.74), (-1.78, 1.80, 0.70), (-1.96, 1.22, 0.56)], 0.15),
        (None, (0.90, 1.20, -0.66), [(1.50, 1.05, -0.92), (1.92, 0.62, -0.92), (2.16, 0.30, -0.74)], 0.16),
    ]
    for i, (parent, root, ctrl, r0) in enumerate(limbs):
        k.group("Rig_Limb_%d" % i, root, parent=parent)
        pts = [root] + ctrl
        path = []
        for s in range(10):
            t = s / 9.0 * (len(pts) - 1)
            idx = min(len(pts) - 2, int(t))
            path.append(_lerp3(pts[idx], pts[idx + 1], t - idx))
        k.tube(path, r0, hide, segs=7, radii=[r0 * (1.0 - 0.62 * (s / 9.0)) for s in range(10)], name="Limb")
        k.sphere(r0 * 1.15, root, jelly, segs=8, rings=5, name="LimbRoot")
        tip = path[-1]
        d = (tip[0] - path[-2][0], tip[1] - path[-2][1], tip[2] - path[-2][2])
        dl = math.sqrt(d[0] ** 2 + d[1] ** 2 + d[2] ** 2)
        d = (d[0] / dl, d[1] / dl, d[2] / dl)
        k.sphere(r0 * 0.62, tip, maw, segs=8, rings=5, name="LimbMouth")
        for h in range(5):
            a = math.tau * h / 5
            ox, oy, oz = math.cos(a) * r0 * 0.5, math.sin(a) * r0 * 0.5, math.sin(a + 1.3) * r0 * 0.5
            _claw(k, (tip[0] + ox, tip[1] + oy, tip[2] + oz), (tip[0] + d[0] * r0 * 1.5 + ox * 0.5, tip[1] + d[1] * r0 * 1.5 + oy * 0.5, tip[2] + d[2] * r0 * 1.5 + oz * 0.5), r0 * 0.14, tooth, "Hook")
        k.tube([path[2], path[5], path[8]], 0.015, vein, segs=4, radii=[0.022, 0.016, 0.006], name="LimbVein")
    return k.finish(out_path)


# ===========================================================================
# Chapter VII: Voormis
# ===========================================================================
def build_voormis(out_path):
    """A Voormis of the caverns under Mount Voormithadreth: a stooped, umber-furred half-man with a
    dog's muzzle and three-toed feet, long arms to its knees, its shoulders and mane crusted with
    rime and hung with icicles. It keeps the ice-arches with a spear of bone and volcanic glass.
    About 2.05 m to the mane; the spear stands a little higher."""
    k = Kit()
    k.uv_scale = 3.0
    fur = mat("VoormisFur", rough=0.95, tex=tex_leather("voormis_fur", (0.095, 0.060, 0.038), (0.30, 0.20, 0.125), seed=221), normal_strength=1.5)
    fur_dark = mat("VoormisFurDark", rough=0.96, tex=tex_leather("voormis_fur_dark", (0.040, 0.028, 0.022), (0.13, 0.09, 0.065), seed=223), normal_strength=1.4)
    skin = mat("VoormisSkin", rough=0.70, tex=tex_leather("voormis_skin", (0.20, 0.15, 0.13), (0.42, 0.33, 0.29), seed=225), normal_strength=0.8)
    rime = mat("VoormisRime", rough=0.55, tex=tex_stone("voormis_rime", (0.62, 0.74, 0.82), (0.93, 0.97, 1.0), seed=227), normal_strength=0.8, emission=(0.55, 0.78, 0.95), em_strength=0.35)
    ice = mat("VoormisIcicle", (0.76, 0.90, 0.98), rough=0.10, alpha=0.72, emission=(0.50, 0.78, 0.95), em_strength=0.4)
    eye = mat("VoormisEye", (0.80, 0.94, 1.0), rough=0.15, emission=(0.62, 0.88, 1.0), em_strength=2.6)
    claw = mat("VoormisClaw", (0.10, 0.09, 0.08), rough=0.4)
    tooth = mat("VoormisTooth", (0.86, 0.82, 0.68), rough=0.35)
    bone = mat("VoormisBone", rough=0.60, tex=tex_stone("voormis_bone", (0.50, 0.46, 0.36), (0.80, 0.76, 0.62), seed=229), normal_strength=0.5)
    glass = mat("VoormisObsidian", (0.025, 0.025, 0.035), rough=0.14)
    sinew = mat("VoormisSinew", (0.30, 0.16, 0.10), rough=0.8)
    rng = random.Random(71)

    k.group("Body")
    spine = [(-0.10, 0.86, 0.19, 0.21), (-0.08, 1.02, 0.22, 0.25), (-0.02, 1.22, 0.25, 0.29), (0.08, 1.44, 0.28, 0.34), (0.17, 1.62, 0.27, 0.35), (0.25, 1.76, 0.20, 0.25), (0.31, 1.84, 0.13, 0.14)]
    k.loft([ellipse(x, y, 0.0, rx, rz, 14, front=0.02, back=0.07) for (x, y, rx, rz) in spine], fur, "Trunk", smooth=80.0)
    # shag over the back, shoulders and loins; every third tuft frosted
    def tuft(base, out, drop, r, m):
        k.tube([base, (base[0] + out[0], base[1] + out[1] - drop, base[2] + out[2])], r, m, segs=4, radii=[r, r * 0.12], name="Tuft")
    for i in range(64):
        t = rng.uniform(0.0, 1.0)
        idx = min(len(spine) - 2, int(t * (len(spine) - 1)))
        f = t * (len(spine) - 1) - idx
        sx = spine[idx][0] + (spine[idx + 1][0] - spine[idx][0]) * f
        sy = spine[idx][1] + (spine[idx + 1][1] - spine[idx][1]) * f
        rx = spine[idx][2] + (spine[idx + 1][2] - spine[idx][2]) * f
        rz = spine[idx][3] + (spine[idx + 1][3] - spine[idx][3]) * f
        a = rng.uniform(1.25, 5.03)
        base = (sx + math.cos(a) * rx * 0.95, sy, math.sin(a) * rz * 0.95)
        frosted = t > 0.55 and i % 3 == 0
        tuft(base, (math.cos(a) * 0.07, 0.0, math.sin(a) * 0.07), rng.uniform(0.10, 0.20), rng.uniform(0.026, 0.040), rime if frosted else (fur_dark if i % 2 else fur))
    for i in range(12):
        a = math.tau * i / 12
        tuft((-0.08 + math.cos(a) * 0.20, 0.90, math.sin(a) * 0.22), (math.cos(a) * 0.05, 0.0, math.sin(a) * 0.05), rng.uniform(0.20, 0.30), 0.040, fur_dark)
    # the rime mantle: a crust of frost across the shoulders, with icicles hanging from its edge
    k.sphere(0.30, (0.10, 1.68, 0.0), rime, scale=(0.95, 0.42, 1.22), segs=14, rings=7, deform=lumps(3.0, 0.10), name="RimeMantle")
    for i in range(11):
        a = 1.3 + i * 0.37
        base = (0.10 + math.cos(a) * 0.27, 1.63, math.sin(a) * 0.35)
        ln = rng.uniform(0.09, 0.22)
        k.tube([base, (base[0], base[1] - ln, base[2])], 0.012, ice, segs=4, radii=[0.016, 0.001], name="Icicle")

    k.group("Rig_Head", (0.30, 1.82, 0.0))
    k.sphere(0.155, (0.40, 1.90, 0.0), fur, scale=(1.08, 0.98, 0.94), segs=14, rings=10, name="Skull")
    k.sphere(0.10, (0.52, 1.86, 0.0), skin, scale=(1.25, 0.72, 0.84), segs=12, rings=8, name="Muzzle")
    k.sphere(0.034, (0.645, 1.875, 0.0), fur_dark, scale=(0.8, 0.7, 1.2), segs=8, rings=5, name="NosePad")
    k.box((0.09, 0.05, 0.25), (0.475, 1.975, 0.0), fur_dark, bevel=0.02, rot=(0, 0, -16), name="BrowRidge")
    for sz in (1, -1):
        k.sphere(0.026, (0.505, 1.940, sz * 0.070), fur_dark, segs=7, rings=5, name="EyeSocket")
        k.sphere(0.014, (0.522, 1.940, sz * 0.072), eye, segs=8, rings=5, name="Eye")
        k.tube([(0.36, 2.00, sz * 0.12), (0.30, 2.09, sz * 0.17)], 0.03, fur_dark, segs=5, radii=[0.040, 0.006], name="Ear")
        k.tube([(0.60, 1.842, sz * 0.045), (0.605, 1.790, sz * 0.048)], 0.008, tooth, segs=4, radii=[0.010, 0.001], name="UpperFang")
    for i in range(9):
        a = -1.6 + i * 0.4
        base = (0.36 + math.cos(a) * 0.02, 2.03, math.sin(a) * 0.12)
        k.tube([base, (base[0] - 0.10 - rng.uniform(0, 0.05), base[1] + 0.05 + rng.uniform(0, 0.05), base[2] * 1.25)], 0.03, rime if i % 2 == 0 else fur_dark, segs=4, radii=[0.040, 0.004], name="Mane")
    k.group("Rig_Jaw", (0.44, 1.83, 0.0), parent="Rig_Head")
    k.sphere(0.085, (0.52, 1.805, 0.0), skin, scale=(1.20, 0.42, 0.80), segs=10, rings=6, name="Jaw")
    for sz in (1, -1):
        k.tube([(0.585, 1.815, sz * 0.040), (0.590, 1.862, sz * 0.043)], 0.008, tooth, segs=4, radii=[0.010, 0.001], name="LowerFang")
    for i in range(7):
        a = -1.2 + i * 0.4
        base = (0.50 + math.cos(a) * 0.02, 1.78, math.sin(a) * 0.06)
        ln = rng.uniform(0.10, 0.20)
        k.tube([base, (base[0] - 0.02, base[1] - ln, base[2] * 1.3)], 0.010, ice if i % 2 == 0 else fur_dark, segs=4, radii=[0.014, 0.001], name="BeardIcicle")

    # arms to the knee; the near hand holds the spear upright
    for side, grp in ((1, "Rig_ArmNear"), (-1, "Rig_ArmFar")):
        sh = (0.16, 1.62, side * 0.34)
        k.group(grp, sh)
        if side == 1:
            el = (0.26, 1.24, 0.42)
            wr = (0.50, 1.10, 0.40)
        else:
            el = (0.18, 1.16, -0.42)
            wr = (0.34, 0.76, -0.40)
        k.sphere(0.125, sh, fur, segs=10, rings=6, name="Shoulder")
        k.sphere(0.115, (sh[0] - 0.01, sh[1] + 0.07, sh[2]), rime, scale=(1.0, 0.5, 1.0), segs=9, rings=5, deform=lumps(side + 5.0, 0.12), name="ShoulderRime")
        k.tube([sh, el, wr], 0.08, fur, segs=8, radii=[0.105, 0.085, 0.066], name="Arm")
        for i in range(7):
            p = _lerp3(sh, el, 0.2 + i * 0.12) if i < 4 else _lerp3(el, wr, (i - 3) * 0.22)
            tuft((p[0] - 0.05, p[1], p[2] + side * 0.04), (-0.03, 0.0, side * 0.03), rng.uniform(0.10, 0.17), 0.030, fur_dark if i % 2 else fur)
        k.torus(0.070, 0.020, _lerp3(el, wr, 0.75), rime, rot=(0, 0, 60 if side == 1 else 20), segs=9, tube=4, name="WristRime")
        k.sphere(0.066, wr, skin, scale=(1.1, 0.9, 1.0), segs=8, rings=5, name="Hand")
        for f in range(4):
            a = (f - 1.5) * 0.30
            if side == 1:
                k.torus(0.036, 0.013, (wr[0] + 0.045, wr[1] - 0.03 + f * 0.022, wr[2]), skin, rot=(0, 0, 0), segs=7, tube=4, arc=250.0, name="Grip")
            else:
                tipf = (wr[0] + 0.05 + math.cos(a) * 0.03, wr[1] - 0.15, wr[2] + math.sin(a) * 0.09)
                k.tube([wr, _lerp3(wr, tipf, 0.6), tipf], 0.014, skin, segs=5, radii=[0.020, 0.016, 0.010], name="Finger")
                _claw(k, tipf, (tipf[0] + 0.015, tipf[1] - 0.06, tipf[2]), 0.010, claw)
        if side == 1:
            sx, sz = wr[0] + 0.050, wr[2]
            k.tube([(sx - 0.02, 0.02, sz), (sx, 1.10, sz), (sx + 0.02, 2.02, sz)], 0.022, bone, segs=6, radii=[0.020, 0.024, 0.018], name="SpearShaft")
            k.sphere(0.036, (sx - 0.02, 0.03, sz), bone, scale=(1.3, 0.8, 1.0), segs=6, rings=4, name="SpearKnuckle")
            k.loft([[(sx + 0.02, 2.00, sz - 0.008), (sx + 0.075, 2.06, sz), (sx + 0.02, 2.00, sz + 0.008), (sx - 0.035, 2.06, sz)],
                    [(sx + 0.022, 2.16, sz - 0.014), (sx + 0.090, 2.18, sz), (sx + 0.022, 2.16, sz + 0.014), (sx - 0.046, 2.18, sz)],
                    [(sx + 0.026, 2.44, sz - 0.002), (sx + 0.030, 2.44, sz), (sx + 0.026, 2.44, sz + 0.002), (sx + 0.022, 2.44, sz)]], glass, "SpearHead", smooth=None)
            k.torus(0.026, 0.010, (sx + 0.02, 2.01, sz), sinew, segs=7, tube=4, name="SpearLashing")
            k.torus(0.026, 0.010, (sx + 0.02, 1.96, sz), sinew, segs=7, tube=4, name="SpearLashing")
            for i in range(3):
                k.tube([(sx + 0.02, 1.95, sz), (sx - 0.03 - i * 0.02, 1.80 - i * 0.03, sz + (i - 1) * 0.03)], 0.006, sinew, segs=3, name="SpearThong")
                k.sphere(0.016, (sx - 0.03 - i * 0.02, 1.78 - i * 0.03, sz + (i - 1) * 0.03), tooth, scale=(0.7, 1.4, 0.7), segs=5, rings=3, name="SpearFetish")

    for side, grp in ((1, "Rig_LegNear"), (-1, "Rig_LegFar")):
        hip = (-0.08, 0.90, side * 0.16)
        k.group(grp, hip)
        knee = (0.14, 0.50, side * 0.21)
        ankle = (-0.04, 0.12, side * 0.19)
        k.tube([hip, knee], 0.11, fur, segs=8, radii=[0.150, 0.100], name="Thigh")
        k.tube([knee, ankle], 0.07, fur, segs=8, radii=[0.092, 0.060], name="Shank")
        k.sphere(0.102, knee, fur, segs=8, rings=5, name="Knee")
        for i in range(7):
            p = _lerp3(hip, knee, 0.15 + i * 0.12) if i < 4 else _lerp3(knee, ankle, (i - 3) * 0.25)
            tuft((p[0] - 0.06, p[1], p[2] + side * 0.03), (-0.03, 0.0, side * 0.02), rng.uniform(0.10, 0.18), 0.034, fur_dark if i % 2 else fur)
        k.sphere(0.075, (ankle[0] + 0.05, 0.065, ankle[2]), skin, scale=(1.5, 0.75, 1.1), segs=8, rings=5, name="Foot")
        for f in range(3):
            a = (f - 1) * 0.40
            toe = (ankle[0] + 0.21 + math.cos(a) * 0.03, 0.028, ankle[2] + math.sin(a) * 0.16)
            k.tube([(ankle[0] + 0.09, 0.05, ankle[2] + math.sin(a) * 0.05), toe], 0.03, skin, segs=5, radii=[0.038, 0.024], name="Toe")
            _claw(k, toe, (toe[0] + 0.07, 0.008, toe[2]), 0.014, claw, "ToeClaw")
        k.torus(0.070, 0.022, (ankle[0], 0.16, ankle[2]), rime, segs=9, tube=4, name="AnkleRime")
    return k.finish(out_path)


# ===========================================================================
# Chapter VIII: the toad-horror of the Black Stone
# ===========================================================================
def build_black_stone_entity(out_path):
    """The thing the Black Stone was raised to: a bloated, squatting toad-shape as big as a wagon,
    hide scaled like a serpent's, a crown of crooked horns, a mouth as wide as its head, and a
    throat that swells as it breathes. It sits hunched, forelimbs planted. About 3.1 m to the horns."""
    k = Kit()
    k.uv_scale = 1.6
    hide = mat("ToadHide", rough=0.42, tex=tex_leather("toad_hide", (0.030, 0.045, 0.040), (0.15, 0.19, 0.15), seed=231), normal_strength=1.7)
    belly = mat("ToadBelly", rough=0.48, tex=tex_leather("toad_belly", (0.24, 0.22, 0.15), (0.55, 0.50, 0.36), seed=233), normal_strength=0.9)
    wart = mat("ToadWart", rough=0.50, tex=tex_stone("toad_wart", (0.050, 0.065, 0.045), (0.22, 0.25, 0.16), seed=235), normal_strength=1.0)
    horn = mat("ToadHorn", rough=0.45, tex=tex_stone("toad_horn", (0.060, 0.050, 0.040), (0.34, 0.30, 0.22), seed=237), normal_strength=0.6)
    eye = mat("ToadEye", (0.98, 0.80, 0.22), rough=0.12, emission=(1.0, 0.66, 0.12), em_strength=2.8)
    pupil = mat("ToadPupil", (0.02, 0.01, 0.0), rough=0.2)
    maw = mat("ToadMaw", (0.30, 0.040, 0.050), rough=0.40, emission=(0.50, 0.04, 0.04), em_strength=0.5)
    tooth = mat("ToadTooth", (0.84, 0.80, 0.64), rough=0.35)
    claw = mat("ToadClaw", (0.07, 0.065, 0.05), rough=0.4)
    rng = random.Random(81)

    # the bloated body, highest over the shoulders, sagging onto the ground behind
    k.group("Body")
    spine = [(-1.30, 0.42, 0.34, 0.42), (-1.00, 0.72, 0.70, 0.92), (-0.50, 0.98, 0.98, 1.22), (0.05, 1.18, 1.10, 1.25), (0.52, 1.36, 0.98, 1.08), (0.86, 1.50, 0.74, 0.84), (1.06, 1.60, 0.50, 0.58)]
    k.loft([ring_x(x, y, 0.0, ry, rz, 18, 0.20) for (x, y, ry, rz) in spine], hide, "Trunk", smooth=80.0)
    k.sphere(0.95, (0.18, 0.82, 0.0), belly, scale=(1.16, 0.80, 1.14), segs=16, rings=10, name="Belly")
    # ranks of scutes down the back, and warts over the flanks
    for i in range(9):
        t = i / 8.0
        idx = min(len(spine) - 2, int(t * (len(spine) - 1)))
        f = t * (len(spine) - 1) - idx
        sx = spine[idx][0] + (spine[idx + 1][0] - spine[idx][0]) * f
        sy = spine[idx][1] + (spine[idx + 1][1] - spine[idx][1]) * f
        ry = spine[idx][2] + (spine[idx + 1][2] - spine[idx][2]) * f
        rz = spine[idx][3] + (spine[idx + 1][3] - spine[idx][3]) * f
        for sz in (-0.55, 0.0, 0.55):
            top = sy + ry * math.cos(sz * 0.9)
            h = 0.16 + 0.10 * math.sin(t * math.pi) - abs(sz) * 0.10
            k.tube([(sx, top - 0.05, rz * sz * 0.95), (sx - 0.10, top + h, rz * sz * 1.0)], 0.07, horn, segs=5, radii=[0.090 - abs(sz) * 0.04, 0.008], name="Scute")
    for i in range(46):
        t = rng.uniform(0.08, 0.95)
        idx = min(len(spine) - 2, int(t * (len(spine) - 1)))
        f = t * (len(spine) - 1) - idx
        sx = spine[idx][0] + (spine[idx + 1][0] - spine[idx][0]) * f
        sy = spine[idx][1] + (spine[idx + 1][1] - spine[idx][1]) * f
        ry = spine[idx][2] + (spine[idx + 1][2] - spine[idx][2]) * f
        rz = spine[idx][3] + (spine[idx + 1][3] - spine[idx][3]) * f
        a = rng.choice((-1, 1)) * rng.uniform(0.5, 1.65)
        k.sphere(rng.uniform(0.045, 0.095), (sx, sy + math.cos(a) * ry * 0.97, math.sin(a) * rz * 0.97), wart, scale=(1.0, 0.7, 1.0), segs=6, rings=4, name="Wart")

    # head: low and enormously wide, with a crown of horns
    k.group("Rig_Head", (0.95, 1.55, 0.0))
    k.sphere(0.60, (1.32, 1.72, 0.0), hide, scale=(1.05, 0.62, 1.26), segs=18, rings=10, deform=lumps(6.0, 0.05), name="Skull")
    k.sphere(0.50, (1.56, 1.62, 0.0), hide, scale=(0.92, 0.42, 1.30), segs=16, rings=8, name="UpperLip")
    for sz in (1, -1):
        k.sphere(0.20, (1.36, 2.02, sz * 0.40), hide, scale=(1.0, 0.86, 0.9), segs=10, rings=7, name="EyeTurret")
        k.sphere(0.145, (1.44, 2.05, sz * 0.44), eye, segs=12, rings=8, name="Eye")
        k.sphere(0.07, (1.560, 2.06, sz * 0.475), pupil, scale=(0.35, 0.30, 1.5), segs=7, rings=5, rot=(0, sz * -20, 0), name="Pupil")
        k.sphere(0.03, (1.96, 1.70, sz * 0.13), pupil, segs=5, rings=3, name="Nostril")
        # the great horns: out, up and back in a crooked sweep
        b = (1.10, 2.00, sz * 0.52)
        k.tube([b, (0.98, 2.42, sz * 0.86), (0.70, 2.86, sz * 1.02), (0.42, 3.10, sz * 0.90)], 0.12, horn, segs=7, radii=[0.150, 0.118, 0.070, 0.010], name="GreatHorn")
        k.tube([(1.34, 2.14, sz * 0.22), (1.30, 2.48, sz * 0.30), (1.18, 2.72, sz * 0.26)], 0.06, horn, segs=6, radii=[0.078, 0.050, 0.008], name="BrowHorn")
        for h in range(3):
            k.tube([(1.50 + h * 0.14, 1.52, sz * (0.62 - h * 0.08)), (1.56 + h * 0.15, 1.36 - h * 0.02, sz * (0.74 - h * 0.08))], 0.03, horn, segs=5, radii=[0.044, 0.004], name="JowlSpine")
    for i in range(4):
        k.tube([(0.98 - i * 0.14, 2.03 - i * 0.04, 0.0), (0.88 - i * 0.14, 2.30 - i * 0.07, 0.0)], 0.04, horn, segs=5, radii=[0.060, 0.006], name="NapeHorn")
    for i in range(13):
        a = -1.32 + i * 0.22
        k.tube([(1.55 + math.cos(a) * 0.44, 1.50, math.sin(a) * 0.62), (1.56 + math.cos(a) * 0.45, 1.36 - (i % 2) * 0.04, math.sin(a) * 0.63)], 0.02, tooth, segs=4, radii=[0.030, 0.003], name="UpperTooth")
    k.group("Rig_Jaw", (1.10, 1.46, 0.0), parent="Rig_Head")
    k.sphere(0.50, (1.52, 1.34, 0.0), belly, scale=(0.94, 0.30, 1.26), segs=16, rings=7, name="Jaw")
    k.sphere(0.40, (1.50, 1.42, 0.0), maw, scale=(0.96, 0.16, 1.24), segs=12, rings=5, name="Gullet")
    k.tube([(1.50, 1.44, 0.0), (1.84, 1.46, 0.05), (2.02, 1.38, 0.10)], 0.07, maw, segs=6, radii=[0.10, 0.07, 0.03], name="Tongue")
    for i in range(11):
        a = -1.25 + i * 0.25
        k.tube([(1.52 + math.cos(a) * 0.44, 1.40, math.sin(a) * 0.60), (1.53 + math.cos(a) * 0.45, 1.53 + (i % 2) * 0.03, math.sin(a) * 0.61)], 0.02, tooth, segs=4, radii=[0.028, 0.003], name="LowerTooth")
    for i in range(6):
        z = -0.45 + i * 0.18
        k.tube([(1.62, 1.22, z), (1.72 + rng.uniform(-0.05, 0.08), 0.98, z * 1.2), (1.66 + rng.uniform(-0.05, 0.12), 0.74 + rng.uniform(-0.05, 0.1), z * 1.3)], 0.03, hide, segs=5, radii=[0.045, 0.030, 0.006],
               name="Barbel")
    k.group("Rig_Throat", (1.05, 1.20, 0.0))
    k.sphere(0.46, (1.16, 0.98, 0.0), belly, scale=(0.95, 0.84, 1.20), segs=14, rings=9, name="ThroatSac")

    # forelimbs planted ahead of the belly, hands splayed, claws dug in
    for side, grp in ((1, "Rig_ArmNear"), (-1, "Rig_ArmFar")):
        sh = (0.70, 1.20, side * 0.86)
        k.group(grp, sh)
        el = (0.84, 0.66, side * 1.20)
        wr = (1.22, 0.16, side * 1.06)
        k.sphere(0.30, sh, hide, scale=(1.0, 1.0, 0.8), segs=10, rings=7, name="Shoulder")
        k.tube([sh, el, wr], 0.18, hide, segs=8, radii=[0.250, 0.180, 0.130], name="Foreleg")
        k.tube([(el[0] - 0.08, el[1] + 0.02, el[2]), (el[0] - 0.36, el[1] + 0.14, el[2] + side * 0.10)], 0.05, horn, segs=5, radii=[0.075, 0.006], name="ElbowSpike")
        k.sphere(0.16, (wr[0] + 0.05, 0.11, wr[2]), hide, scale=(1.2, 0.6, 1.2), segs=8, rings=5, name="Palm")
        for f in range(4):
            a = (f - 1.5) * 0.42 + side * 0.2
            tipf = (wr[0] + 0.14 + math.cos(a) * 0.36, 0.05, wr[2] + math.sin(a) * 0.36)
            k.tube([(wr[0] + 0.08, 0.12, wr[2] + math.sin(a) * 0.08), (wr[0] + 0.12 + math.cos(a) * 0.2, 0.16, wr[2] + math.sin(a) * 0.2), tipf], 0.05, hide, segs=5, radii=[0.064, 0.052, 0.034], name="Finger")
            _claw(k, tipf, (tipf[0] + math.cos(a) * 0.16, 0.0, tipf[2] + math.sin(a) * 0.16), 0.034, claw)
    # hind legs folded high beside the body
    for side, grp in ((1, "Rig_LegNear"), (-1, "Rig_LegFar")):
        hip = (-0.70, 0.90, side * 0.98)
        k.group(grp, hip)
        knee = (0.08, 1.02, side * 1.46)
        ankle = (-0.74, 0.16, side * 1.42)
        k.sphere(0.46, (-0.52, 0.86, side * 1.02), hide, scale=(1.15, 0.95, 0.70), segs=12, rings=8, name="Haunch")
        k.tube([hip, knee], 0.24, hide, segs=8, radii=[0.34, 0.20], name="Thigh")
        k.tube([knee, ankle], 0.16, hide, segs=8, radii=[0.20, 0.14], name="Shank")
        k.sphere(0.21, knee, wart, segs=8, rings=5, name="Knee")
        for f in range(4):
            a = (f - 1.5) * 0.36
            toe = (-0.10 + math.cos(a) * 0.10, 0.05, ankle[2] + side * 0.05 + math.sin(a) * 0.40)
            k.tube([ankle, (-0.46, 0.12, ankle[2] + math.sin(a) * 0.16), toe], 0.06, hide, segs=5, radii=[0.110, 0.066, 0.040], name="Toe")
            _claw(k, toe, (toe[0] + 0.17, 0.0, toe[2]), 0.036, claw, "ToeClaw")
    return k.finish(out_path)


# ===========================================================================
# The third field companion
# ===========================================================================
def build_wilmarth_field(out_path):
    """Prof. Albert N. Wilmarth as he went up to Akeley's farm: a long green-brown Vermont tweed
    overcoat buttoned to the chin, a wool muffler, a tweed cap, his field satchel of letters and
    cylinder records on its strap, and an electric torch in his hand. 1.84 m to the cap."""
    k = Kit()
    sc = Scholar(width=1.02, depth=1.03, hem=0.46, jaw=0.95, open_front=0.36)
    m = _face_mats("WilmarthField", (0.75, 0.57, 0.46), (0.62, 0.41, 0.37), (0.16, 0.085, 0.045), (0.34, 0.20, 0.11), (0.22, 0.26, 0.16), (0.10, 0.07, 0.05), rim_metal=False)
    coat = mat("WilmarthFieldOvercoat", rough=0.95, tex=tex_tweed("wilmarth_field_overcoat", (0.105, 0.105, 0.060), (0.27, 0.26, 0.155), seed=241), normal_strength=0.9)
    m["coat"] = coat
    m["vest"] = mat("WilmarthFieldVest", rough=0.90, tex=tex_cloth("wilmarth_field_vest", (0.25, 0.165, 0.065), (0.40, 0.28, 0.12), threads=24, seed=243))
    m["trousers"] = mat("WilmarthFieldTrousers", rough=0.92, tex=tex_cloth("wilmarth_field_trousers", (0.13, 0.11, 0.09), (0.24, 0.21, 0.17), threads=28, seed=245))
    m["shirt"] = mat("WilmarthFieldShirt", rough=0.80, tex=tex_cloth("wilmarth_field_shirt", (0.66, 0.66, 0.62), (0.82, 0.82, 0.78), threads=48, seed=247))
    m["tie"] = mat("WilmarthFieldTie", rough=0.74, tex=tex_cloth("wilmarth_field_tie", (0.07, 0.17, 0.12), (0.14, 0.29, 0.20), threads=40, seed=249))
    m["shoe"] = mat("WilmarthFieldBoot", rough=0.50, tex=tex_leather("wilmarth_field_boot", (0.11, 0.060, 0.035), (0.25, 0.14, 0.085), seed=251), normal_strength=0.4)
    scarf = mat("WilmarthFieldScarf", rough=0.96, tex=tex_plaid("wilmarth_field_scarf", (0.055, 0.13, 0.085), (0.15, 0.30, 0.20), (0.66, 0.56, 0.30), seed=253), normal_strength=0.9)
    cap = mat("WilmarthFieldCap", rough=0.95, tex=tex_tweed("wilmarth_field_cap", (0.085, 0.080, 0.055), (0.22, 0.21, 0.14), seed=255), normal_strength=0.9)
    leather = mat("WilmarthFieldSatchel", rough=0.58, tex=tex_leather("wilmarth_field_satchel", (0.17, 0.095, 0.050), (0.33, 0.20, 0.11), seed=257))
    brass = mat("WilmarthFieldBrass", (0.84, 0.67, 0.32), rough=0.30, metal=0.9)
    nickel = mat("WilmarthFieldTorch", (0.62, 0.64, 0.66), rough=0.32, metal=0.85)
    glow = mat("WilmarthFieldTorchGlass", (1.0, 0.92, 0.70), rough=0.2, emission=(1.0, 0.86, 0.56), em_strength=2.4)
    paper = mat("WilmarthFieldLetter", (0.84, 0.79, 0.65), rough=0.92)

    _legs_and_trunk(k, sc, m, pocket_square=False)
    # one row of horn buttons down the lapped front
    for by in (0.74, 0.94, 1.14, 1.32):
        p = sc.torso(sc.gap(by) + 4.0, by, 1.055)
        k.sphere(0.014, (p[0], by, p[2]), m["horn"], scale=(0.55, 1, 1), segs=6, rings=4, name="CoatButton")
    _scarf(k, sc, scarf, tail_side=1.0, tail_len=0.30)
    # the satchel on its cross strap, on the left hip, a sheaf of Akeley's letters showing under the flap
    k.uv_scale = 6.0
    strap = [sc.torso(a, 1.41 - 0.52 * i / 10, 1.07) for i, a in enumerate([160, 175, 190, 205, 220, 235, 248, 258, 265, 270, 272])]
    strap += [sc.torso(a, 0.90 + 0.50 * i / 8, 1.07) for i, a in enumerate([300, 330, 0, 30, 60, 90, 115, 135, 150])]
    k.tube(strap, 0.012, leather, segs=5, name="SatchelStrap", closed=True)
    sz = -0.215 * sc.w
    k.box((0.26, 0.22, 0.085), (-0.010, 0.835, sz), leather, bevel=0.022, name="Satchel")
    k.box((0.27, 0.12, 0.012), (-0.010, 0.905, sz - 0.046), leather, bevel=0.005, name="SatchelFlap")
    k.box((0.030, 0.034, 0.012), (-0.010, 0.835, sz - 0.054), brass, bevel=0.004, name="SatchelClasp")
    k.box((0.16, 0.050, 0.030), (0.020, 0.962, sz + 0.012), paper, bevel=0.003, rot=(0, 0, 6), name="Letters")

    # right hand: an electric torch, held low and pointing ahead
    grip, _f = _bent_arm(k, sc, 1.0, (-0.030, 1.105, 0.232), (0.165, 1.020, 0.205), coat, m["shirt"], m["skin"], (0.0, -1.0, 0.0), curl=1.2)
    tx, ty, tz = grip[0] - 0.02, grip[1] - 0.012, grip[2]
    k.cyl(0.017, 0.017, 0.15, (tx + 0.03, ty, tz), nickel, segs=10, rot=(0, 0, 90), name="TorchBarrel")
    k.cyl(0.028, 0.019, 0.045, (tx + 0.125, ty, tz), nickel, segs=10, rot=(0, 0, 90), name="TorchHead")
    k.cyl(0.024, 0.024, 0.006, (tx + 0.150, ty, tz), glow, segs=10, rot=(0, 0, 90), name="TorchGlass")
    k.box((0.022, 0.006, 0.010), (tx + 0.02, ty + 0.019, tz), brass, bevel=0.002, name="TorchSwitch")
    _hanging_arm(k, sc, -1.0, coat, m["shirt"], m["skin"], m["horn"])

    _head(k, sc, m, hair="parted", specs="horn")
    # tweed flat cap: a low crown pulled forward over a short stiff peak
    k.uv_scale = 9.0
    k.sphere(0.106, (0.004, 1.752, 0.0), cap, scale=(1.14, 0.46, 0.96), segs=14, rings=7, name="CapCrown")
    k.lathe([(0.094, 1.722), (0.100, 1.728), (0.100, 1.748), (0.094, 1.754)], (-0.004, 0.0, 0.0), cap, segs=14, name="CapBand")
    k.sphere(0.062, (0.118, 1.730, 0.0), cap, scale=(0.95, 0.14, 1.28), segs=10, rings=4, name="CapPeak")
    k.sphere(0.010, (0.004, 1.802, 0.0), cap, scale=(1, 0.6, 1), segs=6, rings=3, name="CapButton")
    _stand(k, 1.840)
    return k.finish(out_path)
