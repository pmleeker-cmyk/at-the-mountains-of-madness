"""
Coastal Innsmouth prop kit for Chapter V (prop_innsmouth_*.glb).

Each prop faces +z (the camera), stands on y = 0 and is centred on x = 0.
The comment on each builder gives its footprint so Godot can keep the walking
lane clear: stand each one with its front face behind the lane.
"""

import math
import random

from northwing_kit import Kit
from town_kit_shared import M, clapboard, patch, shingle_roof, stone, sweep, wave_slab, window


# ---------------------------------------------------------------------------
def build_gambrel_facade(out_path):
    """Sagging gambrel-roofed timber house front, gable end to the street.
    Footprint 5.6 x 1.25 (x -2.8..2.8, z -1.0..0.25); 6.5 tall with the chimney."""
    k = Kit()
    k.uv_scale = 0.9
    wood = M("WeatherWood")
    trim = M("TrimWood")
    rng = random.Random(4)
    half = 2.5
    eave_y, knee_y, ridge_y = 3.55, 5.05, 5.95
    knee_x = 1.55
    # rubble foundation course
    x = -half - 0.05
    while x < half:
        w = rng.uniform(0.38, 0.62)
        w = min(w, half + 0.05 - x)
        if w > 0.12:
            stone(k, (x + w * 0.5, 0.17, -0.02), (w, 0.36, 0.30), M("SeaStone"), rng, tilt=2.0, name="Foundation")
        x += w
    k.box((half * 2, 0.34, 0.6), (0.0, 0.17, -0.45), M("SeaStone"), bevel=0.0, name="FoundationCore")
    # wall body behind the boards (dark, so gaps read as holes), then lapped clapboards
    k.box((half * 2, eave_y - 0.34, 0.5), (0.0, (eave_y + 0.34) * 0.5, -0.33), M("Void"), bevel=0.0, name="WallCore")
    clapboard(k, -half, half, 0.34, eave_y, -0.06, wood, board=0.17, seed=11, missing=0.035)

    def gable_half(y):
        if y <= knee_y:
            return half - 0.04 - (half - knee_x) * (y - eave_y) / (knee_y - eave_y)
        return (knee_x - 0.04) * (ridge_y - y) / (ridge_y - knee_y)

    k.extrude([(-half, eave_y), (half, eave_y), (knee_x, knee_y), (0.0, ridge_y), (-knee_x, knee_y)], 0.5, (0.0, 0.0, -0.33), M("Void"), bevel=0.0, name="GableCore")
    clapboard(k, -half, half, eave_y, ridge_y - 0.1, -0.06, wood, board=0.17, seed=12, half_width=gable_half, missing=0.03)
    # corner boards and a water table
    for sx in (-1, 1):
        k.box((0.14, eave_y - 0.34, 0.07), (sx * (half - 0.05), (eave_y + 0.34) * 0.5, -0.025), trim, bevel=0.008, segs=1, name="CornerBoard")
    k.box((half * 2 + 0.08, 0.10, 0.09), (0.0, 0.40, -0.01), trim, bevel=0.01, segs=1, name="WaterTable")
    k.box((half * 2 + 0.06, 0.09, 0.06), (0.0, eave_y, -0.02), trim, bevel=0.008, segs=1, rot=(0, 0, -0.6), name="EaveBand")
    # gambrel roof: steep lower slopes, shallow upper slopes, overhanging the gable
    roof = [(-half - 0.30, eave_y - 0.20), (-knee_x - 0.06, knee_y + 0.07), (0.0, ridge_y + 0.10), (knee_x + 0.06, knee_y + 0.07), (half + 0.30, eave_y - 0.20)]
    shingle_roof(k, roof, -1.0, 0.25)
    # bargeboards under the roof edge, one slipped
    for i in range(4):
        (xa, ya), (xb, yb) = roof[i], roof[i + 1]
        ln = math.hypot(xb - xa, yb - ya)
        ang = math.degrees(math.atan2(yb - ya, xb - xa))
        nx, ny = -(yb - ya) / ln, (xb - xa) / ln
        slip = -2.2 if i == 3 else 0.0
        k.box((ln, 0.15, 0.035), ((xa + xb) * 0.5 - nx * 0.17, (ya + yb) * 0.5 - ny * 0.17, 0.21), trim, bevel=0.006, segs=1, rot=(0, 0, ang + slip), name="Bargeboard")
    k.box((0.10, 0.42, 0.06), (0.0, ridge_y - 0.20, 0.20), trim, bevel=0.008, segs=1, name="KingPost")
    # windows: two below (one boarded), two above (one with a dim sickly light), an attic light
    window(k, -1.35, 1.62, 0.80, 1.30, -0.03, boarded=True, seed=2, cols=2, rows=3)
    window(k, 1.20, 1.62, 0.80, 1.30, -0.03, shutters=2, seed=3, cols=2, rows=3)
    window(k, -1.10, 4.20, 0.66, 0.92, -0.03, glass="WindowGlow", seed=4, cols=2, rows=2)
    window(k, 0.95, 4.20, 0.66, 0.92, -0.03, shutters=0, seed=5, cols=2, rows=2)
    window(k, 0.0, 5.33, 0.34, 0.34, -0.03, seed=6, cols=2, rows=2)
    # narrow nailed-up side door between the lower windows
    k.box((0.74, 1.95, 0.05), (-0.08, 0.34 + 0.975, 0.0), trim, bevel=0.01, segs=1, name="SideDoor")
    for i in range(4):
        k.box((0.165, 1.86, 0.02), (-0.08 - 0.27 + 0.18 * i, 0.34 + 0.975, 0.03), wood, bevel=0.004, segs=1, name="DoorPlank")
    k.box((0.90, 0.10, 0.08), (-0.08, 2.35, 0.02), trim, bevel=0.01, segs=1, name="DoorHead")
    for yy, rz in ((1.0, 7.0), (1.62, -5.0)):
        k.box((1.0, 0.11, 0.022), (-0.08, yy, 0.06), wood, bevel=0.004, segs=1, rot=(0, 0, rz), name="DoorBar")
    k.box((0.86, 0.12, 0.36), (-0.08, 0.06, 0.07), M("SeaStone"), bevel=0.02, segs=1, name="DoorStep")
    # wrought bracket with a blank, half-fallen shop sign
    sweep(k, [(2.28, 3.05, 0.02), (2.28, 3.05, 0.22)], 0.014, M("Iron"), segs=5, name="SignArm")
    sweep(k, [(2.28, 2.80, 0.03), (2.28, 3.02, 0.20)], 0.010, M("Iron"), segs=5, name="SignBrace")
    k.box((0.62, 0.40, 0.03), (2.02, 2.80, 0.20), trim, bevel=0.006, segs=1, rot=(0, 0, 14.0), name="SignBoard")
    k.cyl(0.12, 0.12, 0.012, (2.02, 2.80, 0.22), M("FadedPaint"), segs=12, rot=(90, 0, 0), name="SignRoundel")
    sweep(k, [(2.28, 3.04, 0.20), (2.30, 2.94, 0.20)], 0.006, M("Rust"), segs=4, name="SignChain")
    # crooked downpipe with rust
    sweep(k, [(-2.42, eave_y - 0.15, 0.08), (-2.40, 2.6, 0.07), (-2.36, 1.5, 0.08), (-2.40, 0.42, 0.07), (-2.30, 0.30, 0.14)], 0.035, M("Rust"), segs=6, name="Downpipe")
    # leaning brick chimney behind the ridge
    k.box((0.52, 1.25, 0.46), (1.05, 5.80, -0.60), M("Brick"), bevel=0.012, segs=1, rot=(0, 0, -3.5), name="Chimney")
    k.box((0.62, 0.10, 0.56), (1.09, 6.44, -0.60), M("Brick"), bevel=0.012, segs=1, rot=(0, 0, -3.5), name="ChimneyCap")
    # salt and weed creeping up from the street
    for i in range(7):
        patch(k, (-2.3 + 0.75 * i + rng.uniform(-0.2, 0.2), 0.40 + rng.uniform(0.0, 0.10), 0.12), rng.uniform(0.14, 0.22), M("Weed"), squash=0.45, seed=i,
              scale_x=1.8, scale_z=0.14, segs=9, name="TideMark")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def _piling(k, x, z, height, r, rng, lean=(0.0, 0.0)):
    """One tarred pile with a salt line, barnacles and weed at the foot and an iron band at the head."""
    wood = M("PilingWood")
    n = 5
    path, radii = [], []
    for i in range(n):
        t = i / (n - 1)
        path.append((x + lean[0] * t + rng.uniform(-0.012, 0.012), height * t, z + lean[1] * t))
        radii.append(r * (1.12 - 0.20 * t))
    sweep(k, path, r, wood, segs=10, radii=radii, name="Pile")
    top = path[-1]
    # weathered, split head
    k.cyl(r * 0.86, r * 0.62, 0.07, (top[0], height + 0.03, top[2]), wood, segs=10, name="PileHead")
    k.cyl(r * 0.99, r * 0.97, 0.06, (top[0] - lean[0] * 0.06, height - 0.16, top[2]), M("Iron"), segs=10, name="PileBand")
    # the tide line: white salt above; below it a grime gradient, from a slick green algae band
    # down through weed and barnacle to black, shining tar at the waterline
    sy = rng.uniform(0.78, 0.95)
    k.cyl(r * 1.10, r * 1.07, 0.05, (x + lean[0] * sy / height, sy, z + lean[1] * sy / height), M("SaltCrust"), segs=10, name="SaltLine")
    ay = sy - 0.13
    k.cyl(r * 1.09, r * 1.085, 0.20, (x + lean[0] * ay / height, ay, z + lean[1] * ay / height), M("Algae"), segs=10, name="AlgaeBand")
    k.cyl(r * 1.13, r * 1.095, 0.34, (x, 0.17, z), M("WetTar"), segs=10, name="TideStain")
    for i in range(13):
        a = rng.uniform(-0.6, math.pi + 0.6)
        # most of the growth crowds up under the tide line
        by = sy - 0.10 - (sy - 0.16) * rng.random() ** 2.2
        rr = r * (1.12 - 0.20 * by / height)
        patch(k, (x + math.cos(a) * rr, by, z + math.sin(a) * rr), rng.uniform(0.028, 0.05), M("Barnacle" if i % 3 else "Weed"), squash=1.0, seed=i, segs=6, rings=3,
              name="Barnacles")


def build_wharf_pilings(out_path):
    """Cluster of salt-crusted wharf piles carrying a stub of decking, with a mooring post and rope.
    Footprint 3.9 x 1.25 (x -1.95..1.95, z -0.72..0.53); tallest pile 3.4."""
    k = Kit()
    k.uv_scale = 1.6
    rng = random.Random(8)
    wood = M("PilingWood")
    piles = [(-1.55, -0.30, 2.42, 0.16, (0.03, 0.0)), (-0.45, 0.22, 2.42, 0.17, (-0.02, 0.01)), (0.75, -0.32, 2.42, 0.16, (0.02, 0.0)),
             (1.62, 0.10, 3.30, 0.19, (0.10, -0.02)), (-0.95, -0.46, 1.55, 0.14, (-0.09, 0.0))]
    for (x, z, h, r, lean) in piles:
        _piling(k, x, z, h, r, rng, lean)
    # cap beam, joists and a stub of plank decking on the three matching piles
    k.box((2.95, 0.20, 0.22), (-0.40, 2.52, -0.12), wood, bevel=0.02, segs=1, rot=(0, 0, -0.8), name="CapBeam")
    for jx in (-1.6, -0.4, 0.8):
        k.box((0.14, 0.16, 1.15), (jx, 2.70, -0.10), wood, bevel=0.015, segs=1, name="Joist")
    for i in range(9):
        if i == 6:
            continue
        px = -1.80 + 0.335 * i
        k.box((0.30, 0.055, rng.uniform(1.05, 1.25)), (px, 2.81 + rng.uniform(-0.006, 0.006), -0.10), M("WeatherWood"), bevel=0.008, segs=1,
              rot=(rng.uniform(-1, 1), rng.uniform(-2.5, 2.5), 0), name="DeckPlank")
    # diagonal sway braces, bolted
    for (xa, ya, xb, yb, zz) in ((-1.55, 0.95, -0.45, 2.20, -0.06), (0.75, 2.15, -0.45, 1.05, -0.02)):
        ln = math.hypot(xb - xa, yb - ya)
        k.box((ln + 0.3, 0.13, 0.07), ((xa + xb) * 0.5, (ya + yb) * 0.5, zz), wood, bevel=0.012, segs=1, rot=(0, 0, math.degrees(math.atan2(yb - ya, xb - xa))), name="SwayBrace")
        for (bx, by) in ((xa, ya), (xb, yb)):
            k.cyl(0.035, 0.03, 0.05, (bx, by, zz + 0.05), M("Rust"), segs=6, rot=(90, 0, 0), name="BraceBolt")
    # mooring rope turned round the tall pile and sagging to the short one, with an iron ring
    for i in range(3):
        k.torus(0.20, 0.028, (1.69, 2.42 + 0.06 * i, 0.09), M("Rope"), segs=12, tube=5, rot=(rng.uniform(-4, 4), 0, rng.uniform(-4, 4)), name="RopeTurn")
    rope = []
    for i in range(9):
        t = i / 8
        rope.append((1.50 - 2.52 * t, 2.42 - 0.90 * t - math.sin(t * math.pi) * 0.75, 0.22 - 0.5 * t))
    sweep(k, rope, 0.024, M("Rope"), segs=5, name="MooringRope")
    k.torus(0.07, 0.014, (1.84, 1.62, 0.10), M("Rust"), segs=10, tube=4, rot=(0, 90, 0), name="MooringRing")
    # hanging weed and a crust of salt along the beam
    for i in range(5):
        hx = -1.7 + 0.62 * i
        sweep(k, [(hx, 2.44, 0.0), (hx + 0.02, 2.22, 0.02), (hx - 0.02, 2.05 - 0.05 * (i % 2), 0.01)], 0.02, M("Weed"), segs=4, radii=[0.03, 0.02, 0.006], name="HangingWeed")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
_SEG = {"a": (0, 1, 1, 0), "g": (0, 0, 1, 0), "d": (0, -1, 1, 0), "f": (-0.5, 0.5, 0, 1), "b": (0.5, 0.5, 0, 1), "e": (-0.5, -0.5, 0, 1), "c": (0.5, -0.5, 0, 1)}
_DIGITS = {"2": "abged", "0": "abcdef", "4": "fgbc"}


def _digit(k, ch, x, y, z, w=0.05, h=0.09):
    for s in _DIGITS[ch]:
        ox, oy, horiz, vert = _SEG[s]
        size = (w * 0.9, 0.013, 0.006) if horiz else (0.013, h * 0.5, 0.006)
        k.box(size, (x + ox * w, y + oy * h * 0.5, z), M("Iron"), bevel=0.0, name="Numeral")


def build_gilman_door(out_path):
    """Heavy bolted lodging-house door (Gilman House, Room 204) in its frame, with a transom light.
    Footprint 1.62 x 0.34 (x -0.81..0.81, z -0.14..0.20); 2.84 tall."""
    k = Kit()
    k.uv_scale = 1.4
    trim = M("TrimWood")
    wood = M("DoorOak")
    iron = M("Iron")
    brass = M("Brass")
    # stone threshold and the frame
    k.box((1.62, 0.07, 0.34), (0.0, 0.035, 0.03), M("SeaStone"), bevel=0.012, segs=1, name="Threshold")
    for sx in (-1, 1):
        k.box((0.16, 2.70, 0.22), (sx * 0.70, 0.07 + 1.35, -0.02), trim, bevel=0.014, segs=1, name="Jamb")
        k.box((0.05, 2.62, 0.04), (sx * 0.60, 0.07 + 1.31, 0.10), wood, bevel=0.008, segs=1, name="JambBead")
    k.box((1.62, 0.14, 0.26), (0.0, 2.77, -0.01), trim, bevel=0.016, segs=1, name="Lintel")
    k.box((1.24, 0.09, 0.20), (0.0, 2.235, -0.02), trim, bevel=0.012, segs=1, name="TransomBar")
    # transom: three dusty panes with a dim lamp behind
    k.box((1.24, 0.42, 0.02), (0.0, 2.49, -0.04), M("WindowGlow"), bevel=0.0, name="TransomGlass")
    for tx in (-0.21, 0.21):
        k.box((0.03, 0.42, 0.04), (tx, 2.49, -0.02), trim, bevel=0.0, name="TransomMullion")
    # the leaf: six thick planks, three iron straps with strap hinges on the left
    k.box((1.22, 2.10, 0.05), (0.0, 0.07 + 1.06, -0.04), M("Void"), bevel=0.0, name="LeafBack")
    for i in range(6):
        px = -0.51 + 0.204 * i
        k.box((0.196, 2.10, 0.06), (px, 0.07 + 1.06, 0.0), wood, bevel=0.012, segs=1, name="Plank")
    for sy in (0.42, 1.14, 1.88):
        k.box((1.16, 0.085, 0.016), (-0.02, sy, 0.036), iron, bevel=0.004, segs=1, name="Strap")
        k.extrude([(0.0, -0.065), (0.10, -0.03), (0.10, 0.03), (0.0, 0.065), (-0.06, 0.0)], 0.014, (0.56, sy, 0.040), iron, bevel=0.003, name="StrapTip")
        k.cyl(0.030, 0.030, 0.17, (-0.61, sy, 0.05), iron, segs=8, name="HingeKnuckle")
        for i in range(6):
            k.sphere(0.017, (-0.48 + 0.20 * i, sy, 0.046), iron, scale=(1, 1, 0.6), segs=6, rings=4, name="StrapStud")
    # two heavy slide bolts shot into keepers on the right jamb
    for by in (0.80, 1.56):
        k.box((0.36, 0.13, 0.014), (0.36, by, 0.036), iron, bevel=0.004, segs=1, name="BoltPlate")
        for bx in (0.24, 0.47):
            k.box((0.045, 0.10, 0.045), (bx, by, 0.055), iron, bevel=0.008, segs=1, name="BoltGuide")
        k.cyl(0.021, 0.021, 0.50, (0.44, by, 0.058), M("Rust"), segs=8, rot=(0, 0, 90), name="BoltBar")
        k.cyl(0.012, 0.012, 0.085, (0.33, by, 0.095), iron, segs=6, rot=(90, 0, 0), name="BoltHandle")
        k.sphere(0.022, (0.33, by, 0.14), iron, segs=6, rings=4, name="BoltKnob")
        k.box((0.07, 0.13, 0.06), (0.665, by, 0.10), iron, bevel=0.008, segs=1, name="BoltKeeper")
    # brass knob with escutcheon and keyhole, and the room number
    k.box((0.085, 0.26, 0.010), (0.44, 1.14, 0.049), brass, bevel=0.004, segs=1, name="Escutcheon")
    k.lathe([(0.0, 0.0), (0.016, 0.0), (0.016, 0.035), (0.036, 0.05), (0.038, 0.07), (0.022, 0.085), (0.0, 0.088)], (0.44, 1.20, 0.05), brass, segs=10, rot=(90, 0, 0), name="Knob")
    k.box((0.012, 0.035, 0.004), (0.44, 1.07, 0.056), M("Void"), bevel=0.0, name="Keyhole")
    k.extrude([(-0.135, -0.07), (0.135, -0.07), (0.15, 0.0), (0.135, 0.07), (-0.135, 0.07), (-0.15, 0.0)], 0.010, (0.0, 1.70, 0.036), brass, bevel=0.003, name="NumberPlate")
    for i, ch in enumerate("204"):
        _digit(k, ch, -0.082 + 0.082 * i, 1.70, 0.044)
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_reef_beacon(out_path):
    """Brass harbour signal lamp on a granite sea-wall block (Devil's Reef).
    Footprint 1.30 x 0.92 (x -0.65..0.65, z -0.45..0.48); 2.6 tall. The lit part is the material "BeaconLens"."""
    k = Kit()
    k.uv_scale = 1.6
    brass = M("Brass")
    verd = M("Verdigris")
    iron = M("Iron")
    rng = random.Random(6)
    # two courses of wet granite, cramped together with iron
    for (sx, w) in ((-0.33, 0.63), (0.32, 0.65)):
        k.box((w, 0.42, 0.88), (sx, 0.21, 0.0), M("SeaStone"), bevel=0.04, segs=1, rot=(0, rng.uniform(-1.5, 1.5), 0), name="WallBlock", smooth=35.0)
    k.box((1.02, 0.34, 0.74), (0.0, 0.59, 0.0), M("SeaStone"), bevel=0.05, segs=1, name="CapBlock")
    k.box((0.24, 0.03, 0.06), (0.0, 0.435, 0.445), M("Rust"), bevel=0.006, segs=1, name="IronCramp")
    for i in range(6):
        patch(k, (-0.5 + 0.2 * i, rng.uniform(0.06, 0.3), 0.445), rng.uniform(0.035, 0.06), M("Barnacle" if i % 2 else "Weed"), squash=1.0, seed=i, segs=6, rings=3,
              scale_z=0.4, name="Crust")
    # brass pedestal: flanged foot, fluted column, verdigris collars
    y0 = 0.76
    k.lathe([(0.0, 0.0), (0.26, 0.0), (0.27, 0.03), (0.20, 0.06), (0.12, 0.10), (0.085, 0.16), (0.075, 0.48), (0.10, 0.52), (0.075, 0.56), (0.07, 0.74), (0.12, 0.80), (0.17, 0.83), (0.0, 0.83)],
            (0.0, y0, 0.0), brass, segs=16, name="Pedestal")
    for cy in (0.11, 0.52, 0.79):
        k.torus(0.105 if cy != 0.11 else 0.14, 0.014, (0.0, y0 + cy, 0.0), verd, segs=14, tube=5, name="Collar")
    for i in range(4):
        a = math.tau * i / 4 + 0.6
        k.cyl(0.022, 0.018, 0.035, (math.cos(a) * 0.215, y0 + 0.045, math.sin(a) * 0.215), iron, segs=6, name="FootBolt")
    # lamp: gallery, ribbed lens, cage bars, vented cowl and finial
    ly = y0 + 0.83
    k.lathe([(0.0, 0.0), (0.25, 0.0), (0.27, 0.02), (0.27, 0.05), (0.22, 0.07), (0.0, 0.07)], (0.0, ly, 0.0), brass, segs=16, name="Gallery")
    lens = [(0.0, 0.07)]
    for i in range(7):
        yy = 0.07 + 0.065 * i
        bulge = 0.19 + 0.035 * math.sin(math.pi * (i + 0.5) / 7)
        lens += [(bulge - 0.02, yy), (bulge, yy + 0.032)]
    lens += [(0.17, 0.525), (0.0, 0.525)]
    k.lathe(lens, (0.0, ly, 0.0), M("BeaconLens"), segs=16, name="Lens")
    for i in range(6):
        a = math.tau * i / 6 + 0.26
        dx, dz = math.cos(a), math.sin(a)
        sweep(k, [(dx * 0.25, ly + 0.05, dz * 0.25), (dx * 0.265, ly + 0.30, dz * 0.265), (dx * 0.25, ly + 0.55, dz * 0.25)], 0.011, brass, segs=5, name="CageBar")
    k.torus(0.262, 0.010, (0.0, ly + 0.30, 0.0), brass, segs=16, tube=5, name="CageRing")
    k.lathe([(0.0, 0.525), (0.27, 0.525), (0.29, 0.55), (0.27, 0.58), (0.20, 0.66), (0.12, 0.74), (0.10, 0.78), (0.14, 0.80), (0.15, 0.83), (0.07, 0.88), (0.0, 0.89)],
            (0.0, ly, 0.0), brass, segs=16, name="Cowl")
    k.torus(0.20, 0.012, (0.0, ly + 0.665, 0.0), verd, segs=14, tube=5, name="CowlStain")
    k.lathe([(0.0, 0.0), (0.02, 0.0), (0.014, 0.04), (0.04, 0.075), (0.03, 0.105), (0.0, 0.125)], (0.0, ly + 0.885, 0.0), brass, segs=10, name="Finial")
    # signalling shutter lever with a pull chain, and a carrying bail
    sweep(k, [(0.26, ly + 0.035, 0.05), (0.40, ly + 0.06, 0.07), (0.50, ly + 0.16, 0.07)], 0.013, iron, segs=5, name="ShutterLever")
    k.sphere(0.03, (0.50, ly + 0.16, 0.07), brass, segs=7, rings=5, name="LeverKnob")
    chain = [(0.50, ly + 0.13, 0.07), (0.515, ly - 0.15, 0.08), (0.50, ly - 0.42, 0.075)]
    sweep(k, chain, 0.007, iron, segs=4, name="PullChain")
    k.torus(0.03, 0.007, (0.50, ly - 0.45, 0.075), brass, segs=8, tube=4, rot=(90, 0, 0), name="PullRing")
    bail = []
    for i in range(9):
        a = math.pi * i / 8
        bail.append((math.cos(a) * 0.30, ly + 0.60 + math.sin(a) * 0.36, -0.02))
    sweep(k, bail, 0.010, iron, segs=5, name="Bail")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_tide_surge(out_path):
    """Dark swirling surge of tide water: a slab of swell 8 x 4 m with a foam eddy, about 0.3 deep.
    Footprint 8.0 x 4.0 (x -4..4, z -2..2). Godot raises it with the tide and can scroll the material "TideSurge"."""
    k = Kit()
    k.uv_scale = 0.25

    def height(x, z):
        swell = 0.16 + 0.055 * math.sin(x * 1.25 + z * 0.8) + 0.035 * math.sin(x * 2.9 - z * 2.1 + 1.3) + 0.02 * math.sin(z * 4.3 + x * 0.4)
        # a shallow whirlpool dimple with a raised rim, off centre
        r = math.hypot((x + 0.6) * 0.8, z - 0.1)
        eddy = -0.10 * math.exp(-(r * r) / 0.35) + 0.045 * math.exp(-((r - 0.95) ** 2) / 0.10)
        # the surge front: a low rolling lip along the camera side
        lip = 0.085 * math.exp(-((z - 1.45) ** 2) / 0.10)
        return swell + eddy + lip

    wave_slab(k, 8.0, 4.0, M("TideSurge"), height, nx=36, nz=14, name="TideSurge")
    return k.finish(out_path)
