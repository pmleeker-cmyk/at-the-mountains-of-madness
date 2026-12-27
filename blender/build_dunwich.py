"""
Autumn Dunwich prop kit for Chapter VI (prop_dunwich_*.glb).

Each prop faces +z (the camera), stands on y = 0 and is centred on x = 0.
The comment on each builder gives its footprint so Godot can keep the walking
lane clear: stand each one with its front face behind the lane.
"""

import math
import random

from mathutils import Vector

from northwing_kit import Kit
from town_kit_shared import M, clapboard, patch, shingle_roof, standing_stone, stone, sweep, window


# ---------------------------------------------------------------------------
def _wall_run(k, x0, x1, top_fn, rng, depth=0.46, z=0.0):
    """Dry-laid field stones from x0 to x1; top_fn(x) gives the wall height there."""
    fs = M("FieldStone")
    y = 0.0
    course = 0
    while True:
        ch = rng.uniform(0.17, 0.25)
        x = x0 + (rng.uniform(-0.12, 0.0) if course % 2 else 0.0)
        placed = False
        while x < x1 - 0.06:
            w = min(rng.uniform(0.26, 0.56), x1 - x)
            if y + ch * 0.75 <= top_fn(x + w * 0.5) and w > 0.10:
                h = ch * rng.uniform(0.86, 1.06)
                stone(k, (x + w * 0.5, y + h * 0.5, z + rng.uniform(-0.03, 0.03)), (w * 1.03, h, depth * rng.uniform(0.86, 1.05)), fs, rng, tilt=3.0)
                placed = True
            x += w
        if not placed:
            break
        y += ch * 0.93
        course += 1


def build_stone_wall(out_path):
    """A run of dry-laid New England field-stone wall with cope stones, moss and drifted leaves.
    Footprint 3.3 x 0.8 (x -1.7..1.6, z -0.3..0.5 with the leaf drift at its foot); 1.16 tall. Segments butt end to end."""
    k = Kit()
    k.uv_scale = 1.8
    rng = random.Random(21)
    _wall_run(k, -1.6, 1.6, lambda x: 0.90 + 0.04 * math.sin(x * 2.2), rng)
    # heavier cope stones laid across the top, one tipped
    x = -1.58
    i = 0
    while x < 1.5:
        w = min(rng.uniform(0.34, 0.52), 1.6 - x)
        tip = 11.0 if i == 4 else rng.uniform(-3, 3)
        k.box((w * 0.98, 0.15, 0.54), (x + w * 0.5, 0.99 + (0.04 if i == 4 else 0.0) + 0.03 * math.sin(x * 2.2), 0.0), M("FieldStone"), bevel=0.05, segs=1,
              rot=(rng.uniform(-3, 3), rng.uniform(-5, 5), tip), name="Cope", smooth=35.0)
        x += w
        i += 1
    for (mx, my, r) in ((-1.1, 1.07, 0.16), (-0.2, 1.08, 0.12), (0.9, 1.06, 0.18), (0.3, 0.55, 0.11), (-0.8, 0.30, 0.10)):
        patch(k, (mx, my, 0.12 if my > 1.0 else 0.24), r, M("Moss"), squash=0.35 if my > 1.0 else 0.9, seed=int(mx * 10), scale_z=0.9 if my > 1.0 else 0.25, name="Moss")
    for (mx, my) in ((1.2, 0.62), (-0.4, 0.80), (0.6, 0.28)):
        patch(k, (mx, my, 0.245), 0.07, M("Lichen"), squash=1.0, seed=int(mx * 7), segs=9, rings=4, scale_x=1.5, scale_z=0.07, name="Lichen")
    for i, (lx, r) in enumerate(((-1.2, 0.26), (-0.3, 0.20), (0.7, 0.30), (1.35, 0.18))):
        patch(k, (lx, 0.02, 0.33), r, M(("LeafAmber", "LeafRust", "LeafOchre")[i % 3]), squash=0.22, seed=i, scale_z=0.55, name="LeafDrift")
    return k.finish(out_path)


def build_stone_wall_gap(out_path):
    """The same wall where it has tumbled: a full end, a slumped breach, loose stones and a leaning bar-way post.
    Footprint 3.3 x 0.95 (x -1.7..1.6, z -0.3..0.65); 1.55 tall at the post."""
    k = Kit()
    k.uv_scale = 1.8
    rng = random.Random(33)

    def top(x):
        if x < -0.55:
            return 0.92
        if x < 0.75:
            return max(0.16, 0.92 - (x + 0.55) * 0.72)
        return 0.20 + max(0.0, (x - 1.0)) * 1.05

    _wall_run(k, -1.6, 1.6, top, rng)
    x = -1.58
    while x < -0.62:
        w = min(rng.uniform(0.34, 0.50), -0.58 - x)
        k.box((w * 0.98, 0.15, 0.54), (x + w * 0.5, 1.0, 0.0), M("FieldStone"), bevel=0.05, segs=1, rot=(rng.uniform(-3, 3), rng.uniform(-5, 5), rng.uniform(-3, 3)), name="Cope", smooth=35.0)
        x += w
    # stones that have rolled out of the breach toward the lane side
    for (sx, sz, s) in ((0.15, 0.42, 0.30), (0.55, 0.50, 0.24), (0.95, 0.38, 0.34), (0.42, 0.30, 0.22), (1.25, 0.52, 0.20), (-0.2, 0.46, 0.20)):
        stone(k, (sx, s * 0.36, sz), (s * 1.3, s * 0.72, s), M("FieldStone"), rng, tilt=14.0, name="Tumbled")
    # old chestnut bar-way post with two rail slots and one rail left hanging
    k.box((0.17, 1.55, 0.15), (1.42, 0.775, -0.05), M("TrimWood"), bevel=0.02, segs=1, rot=(0, 0, -6.0), name="BarPost")
    k.box((1.55, 0.085, 0.05), (0.72, 0.74, 0.04), M("FarmWood"), bevel=0.012, segs=1, rot=(0, 0, 27.0), name="FallenRail")
    patch(k, (-1.15, 1.08, 0.1), 0.17, M("Moss"), squash=0.35, seed=3, scale_z=0.9, name="Moss")
    patch(k, (0.3, 0.02, 0.2), 0.34, M("LeafRust"), squash=0.2, seed=4, scale_z=0.8, name="LeafDrift")
    patch(k, (-1.0, 0.02, 0.33), 0.24, M("LeafAmber"), squash=0.22, seed=5, scale_z=0.5, name="LeafDrift")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def _carving(k, x, y, z, s=1.0):
    """Shallow carved sign on a stone face: a spiral over a row of tally notches."""
    car = M("Carving")
    spiral = []
    for i in range(15):
        a = i * 0.62
        r = (0.03 + 0.0125 * i) * s
        spiral.append((x + math.cos(a) * r, y + math.sin(a) * r, z))
    sweep(k, spiral, 0.012 * s, car, segs=4, name="CarvedSpiral")
    for i in range(5):
        nx = x - 0.16 * s + 0.08 * s * i
        k.box((0.022 * s, (0.13 if i % 2 else 0.19) * s, 0.02 * s), (nx, y - 0.38 * s, z), car, bevel=0.0, rot=(0, 0, 10.0 if i == 3 else 0.0), name="CarvedNotch")


def build_monolith(out_path):
    """One ancient Sentinel Hill standing stone, leaning, carved and lichened, with a smaller fallen companion.
    Footprint 2.15 x 1.0 (x -0.8..1.35, z -0.45..0.6); 3.55 tall."""
    k = Kit()
    k.uv_scale = 1.1
    standing_stone(k, 0.0, 0.0, 3.5, 1.15, 0.72, seed=5, lean=(0.16, -0.05))
    _carving(k, 0.06, 2.05, 0.335, 1.0)
    for (lx, ly, lz, r) in ((-0.30, 1.2, 0.33, 0.13), (0.34, 0.7, 0.33, 0.12)):
        patch(k, (lx, ly, lz), r, M("Lichen"), squash=1.0, seed=int(ly * 10), segs=9, rings=4, scale_x=1.5, scale_z=0.07, name="Lichen")
    patch(k, (-0.25, 0.10, 0.36), 0.26, M("Moss"), squash=0.7, seed=2, scale_z=0.4, name="Moss")
    # a broken stub lying beside it
    rng = random.Random(9)
    stone(k, (0.98, 0.17, 0.18), (0.72, 0.36, 0.44), M("Monolith"), rng, tilt=7.0, name="FallenStub")
    stone(k, (-0.60, 0.10, 0.34), (0.30, 0.20, 0.26), M("Monolith"), rng, tilt=12.0, name="Chip")
    patch(k, (0.55, 0.02, 0.40), 0.30, M("LeafOchre"), squash=0.2, seed=6, scale_z=0.6, name="LeafDrift")
    return k.finish(out_path)


def build_altar_ring(out_path):
    """Sentinel Hill's crown: a ring of seven standing stones round a table-like altar slab.
    The ring is flattened front to back so it sits behind the lane.
    Footprint 7.8 x 3.35 (x -3.3..4.45 with the fallen stone on the right, z -1.75..1.6); tallest stone 3.0.
    The altar slab top is at y = 0.98."""
    k = Kit()
    k.uv_scale = 1.1
    rng = random.Random(13)
    rx, rz = 3.05, 1.50
    n = 7
    for i in range(n):
        a = math.tau * (i + 0.5) / n + math.pi * 0.5
        x, z = math.cos(a) * rx, math.sin(a) * rz
        back = (1.0 - math.sin(a)) * 0.5          # 0 at the camera side, 1 at the back
        h = 1.55 + 1.5 * back + rng.uniform(-0.15, 0.15)
        w = rng.uniform(0.62, 0.86)
        if i == 5:
            # one stone has fallen outward and lies half buried
            k.box((1.9, 0.46, 0.62), (x + 0.5, 0.30, z), M("Monolith"), bevel=0.14, segs=1, rot=(4, 12, 5), name="FallenStone", smooth=35.0)
            continue
        standing_stone(k, x, z, h, w, w * 0.62, seed=40 + i, lean=(rng.uniform(-0.14, 0.14), rng.uniform(-0.06, 0.02)), sides=6, name="RingStone")
        if back > 0.55:
            _carving(k, x + 0.02, h * 0.60, z + w * 0.31, 0.62)
        patch(k, (x + rng.uniform(-0.1, 0.1), h * rng.uniform(0.3, 0.8), z + w * 0.30), 0.09, M("Lichen"), squash=1.0, seed=i, segs=9, rings=4, scale_x=1.5, scale_z=0.07, name="Lichen")
    # the altar: a great slab on two squat bearers, with a dark old stain and a few bones
    for sx in (-1, 1):
        stone(k, (sx * 0.62, 0.39, -0.25), (0.44, 0.78, 0.74), M("Monolith"), rng, tilt=2.0, name="AltarBearer")
    k.box((2.05, 0.22, 1.05), (0.0, 0.87, -0.25), M("Monolith"), bevel=0.07, segs=1, rot=(0, -2, 1.2), name="AltarSlab", smooth=35.0)
    k.lathe([(0.0, 0.0), (0.33, 0.0), (0.36, 0.004), (0.0, 0.006)], (0.12, 0.982, -0.20), M("Stain"), segs=11, name="AltarStain")
    k.box((0.05, 0.42, 0.012), (0.30, 0.78, 0.285), M("Stain"), bevel=0.0, name="StainRun")
    bone = M("Bone")
    sweep(k, [(-0.62, 1.00, -0.10), (-0.34, 1.005, -0.02)], 0.016, bone, segs=5, radii=[0.022, 0.014], name="Bone")
    sweep(k, [(-0.55, 1.00, -0.34), (-0.30, 1.003, -0.42)], 0.014, bone, segs=5, radii=[0.013, 0.020], name="Bone")
    k.sphere(0.085, (0.62, 1.055, -0.38), bone, scale=(1.0, 0.86, 1.15), segs=8, rings=6, name="Skull")
    # trampled leaves drifted against the stones
    for i, (lx, lz, r) in enumerate(((-2.4, 1.0, 0.34), (1.9, 1.25, 0.30), (0.2, 0.55, 0.38), (-1.1, -1.5, 0.3), (2.6, -0.6, 0.3))):
        patch(k, (lx, 0.02, lz), r, M(("LeafAmber", "LeafRust", "LeafOchre")[i % 3]), squash=0.18, seed=i, scale_z=0.7, name="LeafDrift")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def _limb(k, start, direction, length, r0, depth, rng, tips, flat=0.45):
    """Grow one crooked limb and its forks. direction is a game-space unit vector; flat squeezes growth front to back."""
    bark = M("Bark")
    n = 4 if depth < 2 else 3
    p = Vector(start)
    d = Vector(direction).normalized()
    path, radii = [tuple(p)], [r0]
    for i in range(n):
        # elms kink: each segment turns, and limbs lift again after drooping
        d = Vector((d.x + rng.uniform(-0.42, 0.42), d.y + rng.uniform(-0.25, 0.42), d.z + rng.uniform(-0.42, 0.42) * flat)).normalized()
        p = p + d * (length / n)
        path.append(tuple(p))
        radii.append(r0 * (1.0 - 0.62 * (i + 1) / n))
    sweep(k, path, r0, bark, segs=7 if depth == 0 else (5 if depth == 1 else 4), radii=radii, name="Limb")
    if depth >= 3 or radii[-1] < 0.022:
        tips.append(tuple(p))
        return
    forks = 2 if depth > 0 else 3
    for f in range(forks):
        spread = rng.uniform(0.45, 0.95) * (1 if f % 2 == 0 else -1)
        nd = Vector((d.x + spread, d.y + rng.uniform(-0.15, 0.35), d.z + rng.uniform(-0.7, 0.7) * flat)).normalized()
        _limb(k, tuple(p), tuple(nd), length * rng.uniform(0.62, 0.80), radii[-1] * 0.92, depth + 1, rng, tips, flat)
    # a twiggy spur part-way along
    mid = Vector(path[max(1, n // 2)])
    sd = Vector((rng.uniform(-1, 1), rng.uniform(0.1, 0.9), rng.uniform(-1, 1) * flat)).normalized()
    _limb(k, tuple(mid), tuple(sd), length * 0.42, radii[max(1, n // 2)] * 0.5, max(depth + 1, 2), rng, tips, flat)


def build_elm(out_path):
    """Gnarled old elm in late autumn: a thick, leaning, hollowed trunk, crooked boughs, thinning amber and rust leaf masses.
    Footprint 7.25 x 3.1 at the crown (x -2.9..4.35, z -1.75..1.35), roots 2.5 across; 7.6 tall."""
    k = Kit()
    k.uv_scale = 2.0
    rng = random.Random(77)
    bark = M("Bark")
    # trunk: buttressed foot, a lean, a burl and a fork at 2.3 m
    trunk = [(0.0, 0.0, 0.0), (0.02, 0.30, 0.0), (0.12, 0.85, 0.03), (-0.02, 1.45, 0.0), (0.14, 1.95, -0.02), (0.20, 2.30, -0.02)]
    sweep(k, trunk, 0.5, bark, segs=11, radii=[0.66, 0.50, 0.44, 0.42, 0.40, 0.34], name="Trunk", smooth=60.0)
    k.sphere(0.37, (0.20, 2.28, -0.02), bark, scale=(1.0, 0.8, 0.95), segs=10, rings=6, name="Crotch")
    for i in range(7):
        a = math.tau * i / 7 + 0.4
        dx, dz = math.cos(a), math.sin(a) * 0.7
        sweep(k, [(dx * 0.22, 0.70, dz * 0.22), (dx * 0.52, 0.26, dz * 0.52), (dx * 0.92, 0.08, dz * 0.92), (dx * 1.25, 0.04, dz * 1.25)], 0.1, bark, segs=6,
              radii=[0.19, 0.16, 0.085, 0.035], name="RootFlare")
    k.sphere(0.27, (-0.24, 1.22, 0.24), bark, scale=(1.0, 0.85, 0.8), segs=8, rings=6, name="Burl")
    k.sphere(0.15, (0.14, 0.95, 0.40), M("Void"), scale=(0.75, 1.4, 0.3), segs=8, rings=5, name="Hollow")
    # a snapped-off dead bough
    sweep(k, [(0.12, 1.65, 0.05), (0.62, 1.92, 0.16), (1.02, 1.98, 0.20)], 0.08, bark, segs=6, radii=[0.15, 0.11, 0.09], name="DeadStub")
    tips = []
    _limb(k, trunk[-1], (-0.66, 0.70, 0.08), 2.35, 0.29, 0, rng, tips)
    _limb(k, trunk[-1], (0.60, 0.76, -0.10), 2.5, 0.30, 0, rng, tips)
    _limb(k, trunk[-1], (0.05, 1.0, 0.12), 2.0, 0.24, 0, rng, tips)
    # leaf masses at some of the twig ends, each a huddle of soft clumps; many twigs are already bare
    mats = ("LeafAmber", "LeafRust", "LeafOchre", "LeafAmber")
    for i, t in enumerate(tips):
        if rng.random() < 0.34:
            continue
        for c in range(3):
            r = rng.uniform(0.26, 0.42) * (1.0 if c == 0 else 0.75)
            ph = rng.uniform(0, 6.0)

            def ragged(v, ph=ph, r=r):
                f = 1.0 + 0.13 * math.sin(v.x * 5.0 / r + ph) * math.sin(v.y * 4.0 / r + ph * 1.3) + 0.08 * math.sin(v.z * 6.0 / r + ph)
                return v * f
            off = (0.0, 0.0, 0.0) if c == 0 else (rng.uniform(-0.45, 0.45), rng.uniform(-0.26, 0.14), rng.uniform(-0.22, 0.22))
            k.sphere(r, (t[0] + off[0], t[1] + 0.05 + off[1], t[2] * 0.8 + off[2]), M(mats[(i + c) % 4]), scale=(1.4, 0.62, 0.9), segs=7, rings=4,
                     rot=(0, rng.uniform(0, 90), rng.uniform(-18, 18)), deform=ragged, name="LeafMass")
    # leaves fallen round the roots
    for i, (lx, lz, r) in enumerate(((-1.2, 0.6, 0.42), (1.1, 0.7, 0.36), (0.1, 1.0, 0.30), (-1.9, 0.1, 0.26), (2.0, 0.2, 0.3))):
        patch(k, (lx, 0.02, lz), r, M(mats[(i + 1) % 4]), squash=0.16, seed=i, scale_z=0.7, segs=9, name="LeafDrift")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_whateley_porch(out_path):
    """Clapboard front of the Whateley farmhouse with its sagging shed-roofed porch, boarded door and lantern.
    Footprint 5.4 x 2.4 (x -2.7..2.7, z -1.0..1.4, the two steps being the front 0.5); 3.8 tall."""
    k = Kit()
    k.uv_scale = 0.9
    wood = M("FarmWood")
    trim = M("TrimWood")
    rng = random.Random(15)
    half = 2.35
    wall_z = -0.55
    # house wall with lapped boards, on a field-stone footing
    k.box((half * 2, 3.3, 0.40), (0.0, 0.30 + 1.65, wall_z - 0.24), M("Void"), bevel=0.0, name="WallCore")
    clapboard(k, -half, half, 0.50, 3.60, wall_z, wood, board=0.165, seed=31, missing=0.02)
    for sx in (-1, 1):
        k.box((0.13, 3.1, 0.07), (sx * (half - 0.05), 2.05, wall_z + 0.03), trim, bevel=0.008, segs=1, name="CornerBoard")
    x = -half
    while x < half - 0.05:
        w = min(rng.uniform(0.40, 0.66), half - x)
        stone(k, (x + w * 0.5, 0.25, wall_z - 0.02), (w, 0.52, 0.34), M("FieldStone"), rng, tilt=2.5, name="Footing")
        x += w
    # a crooked field-stone chimney climbing the wall at the far end, each course slipped a little
    # further out of true; it stops under the eave, so the prop is no taller or wider than before
    cy, course = 0.0, 0
    while cy < 3.52:
        ch = rng.uniform(0.24, 0.34)
        t = cy / 3.5
        cw = 0.62 - 0.16 * t                       # the stack narrows as it climbs
        cxm = 1.93 - 0.10 * t + 0.05 * math.sin(course * 1.9)   # and wanders
        split = rng.uniform(0.38, 0.62) if course % 2 else 1.0
        if split < 1.0:
            stone(k, (cxm - cw * (1 - split) * 0.5, cy + ch * 0.5, wall_z + 0.13), (cw * split, ch + 0.02, 0.36), M("FieldStone"), rng, tilt=3.5, name="ChimneyStone")
            stone(k, (cxm + cw * split * 0.5, cy + ch * 0.5, wall_z + 0.12), (cw * (1 - split), ch + 0.02, 0.34), M("FieldStone"), rng, tilt=3.5, name="ChimneyStone")
        else:
            stone(k, (cxm, cy + ch * 0.5, wall_z + 0.13), (cw, ch + 0.02, 0.36), M("FieldStone"), rng, tilt=3.0, name="ChimneyStone")
        cy += ch
        course += 1
    patch(k, (1.80, 1.05, wall_z + 0.31), 0.13, M("Moss"), squash=1.0, seed=41, segs=8, rings=4, scale_x=1.4, scale_z=0.10, name="ChimneyMoss")
    patch(k, (2.02, 2.30, wall_z + 0.30), 0.10, M("Lichen"), squash=1.0, seed=42, segs=8, rings=4, scale_x=1.3, scale_z=0.08, name="ChimneyLichen")
    # door, nailed shut with planks, and a boarded window with a dim light in one corner
    k.box((0.92, 2.02, 0.05), (-0.75, 0.60 + 1.01, wall_z + 0.03), trim, bevel=0.01, segs=1, name="Door")
    for i in range(5):
        k.box((0.165, 1.94, 0.02), (-0.75 - 0.35 + 0.175 * i, 0.60 + 1.01, wall_z + 0.06), wood, bevel=0.004, segs=1, name="DoorPlank")
    k.box((1.10, 0.10, 0.08), (-0.75, 2.68, wall_z + 0.05), trim, bevel=0.01, segs=1, name="DoorHead")
    for sx in (-1, 1):
        k.box((0.09, 2.04, 0.08), (-0.75 + sx * 0.505, 1.61, wall_z + 0.05), trim, bevel=0.01, segs=1, name="DoorJamb")
    for (yy, rz) in ((1.15, 8.0), (1.75, -6.0), (2.25, 4.0)):
        k.box((1.24, 0.12, 0.024), (-0.75, yy, wall_z + 0.105), M("WeatherWood"), bevel=0.004, segs=1, rot=(0, 0, rz), name="DoorBar")
    k.sphere(0.03, (-0.42, 1.55, wall_z + 0.09), M("Iron"), segs=6, rings=4, name="DoorKnob")
    window(k, 1.05, 1.95, 0.86, 1.20, wall_z + 0.01, glass="WindowGlow", boarded=True, seed=7, cols=2, rows=3)
    # porch floor on stone piers, boards running front to back
    deck_y = 0.58
    for px in (-2.2, -0.75, 0.75, 2.2):
        stone(k, (px, 0.24, 0.52), (0.34, 0.48, 0.34), M("FieldStone"), rng, tilt=3.0, name="Pier")
    k.box((half * 2 + 0.1, 0.13, 0.09), (0.0, deck_y - 0.11, 0.80), trim, bevel=0.012, segs=1, rot=(0, 0, -0.5), name="RimJoist")
    k.box((half * 2, 0.12, 1.2), (0.0, deck_y - 0.11, 0.15), M("Void"), bevel=0.0, name="DeckShadow")
    nb = 26
    for i in range(nb):
        if i in (9, 19):
            continue
        bx = -half + (half * 2) * (i + 0.5) / nb
        k.box((half * 2 / nb * 0.94, 0.045, 1.40 + rng.uniform(-0.03, 0.05)), (bx, deck_y - 0.022 + rng.uniform(-0.006, 0.006), 0.16), wood, bevel=0.006, segs=1,
              rot=(rng.uniform(-0.6, 0.6), 0, 0), name="DeckBoard")
    # two worn steps down toward the lane
    for i, (sy, sz) in enumerate(((0.38, 1.00), (0.19, 1.24))):
        k.box((1.30, 0.05, 0.27), (-0.75, sy, sz), wood, bevel=0.008, segs=1, rot=(0, 0, 1.5 if i else -1.0), name="StepTread")
        for sx in (-1, 1):
            k.box((0.05, sy - 0.02, 0.24), (-0.75 + sx * 0.60, (sy - 0.02) * 0.5, sz), trim, bevel=0.006, segs=1, name="StepString")
    # four square posts with braces, one out of plumb; a rail with gaps in its balusters
    post_x = (-2.25, -1.50, 0.0, 2.25)
    roof_front_y = 2.72
    for i, px in enumerate(post_x):
        lean = -3.2 if i == 3 else (1.2 if i == 0 else 0.0)
        k.box((0.12, roof_front_y - deck_y, 0.12), (px, (roof_front_y + deck_y) * 0.5, 0.74), trim, bevel=0.014, segs=1, rot=(0, 0, lean), name="Post")
        k.box((0.17, 0.06, 0.17), (px + math.sin(math.radians(-lean)) * 1.0, roof_front_y - 0.10, 0.74), trim, bevel=0.01, segs=1, name="PostCap")
        for sx in (-1, 1):
            if (i == 0 and sx < 0) or (i == 3 and sx > 0) or (i == 1 and sx > 0) or (i == 2 and sx < 0):
                continue
            k.box((0.40, 0.05, 0.05), (px + sx * 0.16, roof_front_y - 0.26, 0.74), trim, bevel=0.008, segs=1, rot=(0, 0, sx * 45.0), name="Bracket")
    for (xa, xb, sag) in ((-2.25, -1.50, 0.0), (0.0, 2.25, -1.6)):
        k.box((xb - xa, 0.07, 0.06), ((xa + xb) * 0.5, deck_y + 0.86, 0.74), trim, bevel=0.01, segs=1, rot=(0, 0, sag), name="HandRail")
        k.box((xb - xa, 0.05, 0.05), ((xa + xb) * 0.5, deck_y + 0.12, 0.74), trim, bevel=0.008, segs=1, name="FootRail")
        nbal = int((xb - xa) / 0.17)
        for j in range(1, nbal):
            if rng.random() < 0.24:
                continue
            bxp = xa + (xb - xa) * j / nbal
            k.box((0.035, 0.72, 0.035), (bxp, deck_y + 0.49 + sag * 0.012 * (j - nbal * 0.5), 0.74), wood, bevel=0.0, rot=(0, 0, rng.uniform(-3, 3)), name="Baluster")
    # shed roof falling to the front, sagging in the middle, over a fascia
    k.box((half * 2 + 0.3, 0.14, 0.07), (0.0, roof_front_y, 0.80), trim, bevel=0.012, segs=1, rot=(0, 0, -0.6), name="Fascia")
    for i in range(3):
        xa = -half - 0.25 + (half * 2 + 0.5) / 3 * i
        xb = xa + (half * 2 + 0.5) / 3
        dip = (0.0, -0.07, -0.02)[i]
        k.box((xb - xa + 0.02, 0.07, 1.75), ((xa + xb) * 0.5, 3.03 + dip, 0.18), M("Shingle"), bevel=0.012, segs=1, rot=(16.5, 0, (1.2, 0.0, -1.6)[i]), name="PorchRoof")
    k.box((half * 2 + 0.2, 0.10, 0.08), (0.0, 3.30, wall_z + 0.06), trim, bevel=0.01, segs=1, name="Ledger")
    for rx_ in (-2.3, -1.15, 0.0, 1.15, 2.3):
        k.box((0.06, 0.10, 1.45), (rx_, 2.96, 0.12), trim, bevel=0.006, segs=1, rot=(16.5, 0, 0), name="Rafter")
    # the eave of the house roof above, so the wall does not end in a bare edge
    shingle_roof(k, [(-half - 0.3, 3.80), (half + 0.3, 3.74)], wall_z - 0.45, wall_z + 0.40, thick=0.08)
    k.box((half * 2 + 0.5, 0.13, 0.05), (0.0, 3.66, wall_z + 0.38), trim, bevel=0.01, segs=1, rot=(0, 0, -0.6), name="EaveFascia")
    # storm lantern hung from the fascia by the door, and a split-bottom chair
    lx, ly, lz = -1.50, 2.25, 0.86
    sweep(k, [(lx, roof_front_y - 0.06, 0.84), (lx, ly + 0.20, lz)], 0.006, M("Iron"), segs=4, name="LanternHook")
    k.lathe([(0.0, 0.0), (0.07, 0.0), (0.075, 0.02), (0.06, 0.035), (0.0, 0.035)], (lx, ly - 0.02, lz), M("Iron"), segs=10, name="LanternBase")
    k.lathe([(0.0, 0.035), (0.05, 0.035), (0.062, 0.10), (0.05, 0.165), (0.0, 0.165)], (lx, ly - 0.02, lz), M("LanternGlow"), segs=10, name="LanternGlobe")
    k.lathe([(0.0, 0.165), (0.065, 0.165), (0.05, 0.20), (0.02, 0.225), (0.0, 0.23)], (lx, ly - 0.02, lz), M("Iron"), segs=10, name="LanternCap")
    cx, cz = 1.16, 0.18   # v5.4: moved 0.39 m left to clear the chimney foot
    for sx in (-1, 1):
        for sz in (-1, 1):
            hgt = 1.02 if sz < 0 else 0.46
            k.box((0.04, hgt, 0.04), (cx + sx * 0.19, deck_y + hgt * 0.5, cz + sz * 0.17), trim, bevel=0.006, segs=1, name="ChairLeg")
    k.box((0.44, 0.035, 0.40), (cx, deck_y + 0.46, cz), wood, bevel=0.01, segs=1, name="ChairSeat")
    for yy in (0.70, 0.88):
        k.box((0.40, 0.07, 0.022), (cx, deck_y + yy, cz - 0.17), wood, bevel=0.006, segs=1, name="ChairSlat")
    # leaves blown onto the boards and against the footing
    for i, (px, py, pz, r) in enumerate(((0.6, deck_y, 0.45, 0.2), (-1.9, deck_y, 0.1, 0.16), (2.0, 0.02, 1.0, 0.34), (0.6, 0.02, 1.05, 0.28), (-2.2, 0.02, 0.95, 0.24))):
        patch(k, (px, py + 0.01, pz), r, M(("LeafAmber", "LeafRust", "LeafOchre")[i % 3]), squash=0.14, seed=i, scale_z=0.7, name="LeafDrift")
    return k.finish(out_path)
