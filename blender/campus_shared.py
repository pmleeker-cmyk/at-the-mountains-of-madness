"""
Building blocks shared by the campus furniture: turned legs, banker's lamps,
rows of books, drawer fronts, raised panels, button tufting and nailhead trim.

Everything is in game space (x right, y up, z toward the camera). Furniture is
modelled facing +z with its footprint centred on the origin and standing on y=0.
"""

import math
import random

from campus_palette import M

BOOK_MATS = ["BookRed", "BookGreen", "BookNavy", "BookOchre", "BookCalf", "BookBlack"]


def turned_leg(k, x, z, height, material, top_r=0.035, name="Leg", y0=0.0):
    """Lathe-turned furniture leg with a bun foot, vase swell and collar rings."""
    h = height
    prof = [
        (0.0, 0.0), (top_r * 0.80, 0.0), (top_r * 1.05, h * 0.03), (top_r * 0.62, h * 0.09),
        (top_r * 0.70, h * 0.13), (top_r * 0.52, h * 0.20), (top_r * 0.78, h * 0.42),
        (top_r * 1.00, h * 0.60), (top_r * 0.66, h * 0.72), (top_r * 1.08, h * 0.76),
        (top_r * 1.08, h * 0.80), (top_r * 0.80, h * 0.84), (top_r * 1.0, h * 0.88),
        (top_r * 1.0, h), (0.0, h),
    ]
    return k.lathe(prof, (x, y0, z), material, segs=12, name=name)


def bun_foot(k, x, z, r=0.05, h=0.08, material=None, name="BunFoot"):
    prof = [(0.0, 0.0), (r * 0.7, 0.0), (r, h * 0.35), (r * 0.9, h * 0.75), (r * 0.55, h), (0.0, h)]
    return k.lathe(prof, (x, 0.0, z), material or M("Walnut"), segs=12, name=name)


def banker_lamp(k, x, y, z, scale=1.0, lit_group=None):
    """Brass banker's lamp with a curved emerald glass shade. (x, y, z) is the centre of the base."""
    s = scale
    brass = M("Brass")
    k.lathe([(0.0, 0.0), (0.075 * s, 0.0), (0.080 * s, 0.012 * s), (0.050 * s, 0.022 * s), (0.016 * s, 0.040 * s),
             (0.012 * s, 0.070 * s), (0.018 * s, 0.085 * s), (0.010 * s, 0.10 * s), (0.010 * s, 0.25 * s), (0.0, 0.25 * s)],
            (x, y, z), brass, segs=14, name="LampBase")
    # gooseneck arm curving forward over the desk
    arm = []
    for i in range(7):
        a = math.pi * 0.5 * i / 6
        arm.append((x, y + 0.25 * s + math.sin(a) * 0.075 * s, z + (1 - math.cos(a)) * 0.07 * s))
    k.tube(arm, 0.008 * s, brass, segs=6, name="LampArm")
    # trough shade: half cylinder lying along x, open underneath
    shade_y = y + 0.325 * s
    shade_z = z + 0.075 * s
    k.lathe([(0.082 * s, -0.13 * s), (0.088 * s, -0.125 * s), (0.088 * s, 0.125 * s), (0.082 * s, 0.13 * s)],
            (x, shade_y, shade_z), M("BankerGlass"), segs=12, rot=(0, 0, 90), arc=180.0, name="LampShade")
    for sx in (-1, 1):
        k.cyl(0.088 * s, 0.088 * s, 0.006 * s, (x + sx * 0.132 * s, shade_y, shade_z), brass, segs=12, rot=(0, 0, 90), name="ShadeCap")
    k.cyl(0.012 * s, 0.012 * s, 0.20 * s, (x, shade_y - 0.012 * s, shade_z), M("LampGlass"), segs=8, rot=(0, 0, 90), name="LampBulb")
    k.tube([(x + 0.05 * s, shade_y - 0.02 * s, shade_z + 0.03 * s), (x + 0.05 * s, shade_y - 0.12 * s, shade_z + 0.035 * s)], 0.0025 * s, brass, segs=4, name="PullChain")


def book_row(k, x0, x1, y, z_front, depth=0.22, seed=0, max_h=0.30, lean_last=True, gap_chance=0.12):
    """Fill a shelf from x0 to x1 with varied leather-bound books standing on height y."""
    rng = random.Random(seed)
    x = x0
    while x < x1 - 0.03:
        w = rng.uniform(0.028, 0.062)
        if x + w > x1:
            break
        if rng.random() < gap_chance:
            # a short stack lying flat instead of a standing book
            sw = min(rng.uniform(0.16, 0.22), x1 - x)
            if sw > 0.12:
                yy = y
                for _ in range(rng.randint(1, 3)):
                    th = rng.uniform(0.028, 0.05)
                    k.box((sw - rng.uniform(0.0, 0.03), th, depth * rng.uniform(0.80, 0.98)), (x + sw * 0.5, yy + th * 0.5, z_front - depth * 0.5),
                          M(rng.choice(BOOK_MATS)), bevel=0.004, segs=1, name="BookFlat")
                    yy += th
                x += sw + 0.006
                continue
        h = rng.uniform(max_h * 0.66, max_h)
        d = depth * rng.uniform(0.78, 0.98)
        lean = 0.0
        if lean_last and x + w * 2.4 > x1 and rng.random() < 0.6:
            lean = 9.0
        m = M(rng.choice(BOOK_MATS))
        k.box((w, h, d), (x + w * 0.5 + (0.012 if lean else 0.0), y + h * 0.5, z_front - d * 0.5 - rng.uniform(0.0, 0.015)), m, bevel=0.004, segs=1, rot=(0, 0, -lean), name="Book")
        if rng.random() < 0.45:
            # gilt title band on the spine
            k.box((w * 0.86, 0.012, 0.004), (x + w * 0.5, y + h * rng.uniform(0.62, 0.82), z_front - rng.uniform(0.0, 0.004) + 0.001), M("Gilt"), bevel=0.0, name="SpineBand")
        x += w + 0.002


def book_stack(k, x, y, z, count=3, seed=0, w=0.24, d=0.17):
    rng = random.Random(seed)
    yy = y
    for _ in range(count):
        th = rng.uniform(0.03, 0.055)
        k.box((w * rng.uniform(0.82, 1.0), th, d * rng.uniform(0.85, 1.0)), (x + rng.uniform(-0.012, 0.012), yy + th * 0.5, z),
              M(rng.choice(BOOK_MATS)), bevel=0.005, segs=1, rot=(0, rng.uniform(-14, 14), 0), name="StackBook")
        yy += th
    return yy


def open_book(k, x, y, z, w=0.42, d=0.28, tilt=0.0, cover="BookRed"):
    """Open folio lying on a surface (tilt = slope in degrees about x, for lecterns)."""
    k.box((w, 0.018, d), (x, y + 0.009, z), M(cover), bevel=0.004, segs=1, rot=(tilt, 0, 0), name="FolioCover")
    for sx in (-1, 1):
        k.box((w * 0.47, 0.022, d * 0.92), (x + sx * w * 0.245, y + 0.026, z), M("Paper"), bevel=0.006, rot=(tilt, 0, -4.0 * sx), name="FolioPages")


def raised_panel(k, w, h, pos, material, frame_material=None, depth=0.02, name="Panel"):
    """Fielded panel on the front (z+) face at pos: a recess frame with a raised bevelled centre."""
    x, y, z = pos
    fm = frame_material or material
    rail = min(w, h) * 0.13
    k.box((w, rail, depth), (x, y + h * 0.5 - rail * 0.5, z), fm, bevel=0.004, name=name + "RailT")
    k.box((w, rail, depth), (x, y - h * 0.5 + rail * 0.5, z), fm, bevel=0.004, name=name + "RailB")
    k.box((rail, h - rail * 2, depth), (x - w * 0.5 + rail * 0.5, y, z), fm, bevel=0.004, name=name + "StileL")
    k.box((rail, h - rail * 2, depth), (x + w * 0.5 - rail * 0.5, y, z), fm, bevel=0.004, name=name + "StileR")
    k.box((w - rail * 2.6, h - rail * 2.6, depth * 0.9), (x, y, z - depth * 0.15), material, bevel=min(0.02, rail * 0.45), segs=1, name=name + "Field")


def drawer_front(k, w, h, pos, material, pull="bail", name="Drawer"):
    """Drawer front with a brass pull on the z+ face."""
    x, y, z = pos
    k.box((w, h, 0.024), (x, y, z), material, bevel=0.008, name=name)
    brass = M("Brass")
    if pull == "bail":
        k.box((w * 0.34, 0.014, 0.006), (x, y + 0.004, z + 0.014), brass, bevel=0.002, name=name + "Plate")
        k.tube([(x - w * 0.12, y + 0.004, z + 0.018), (x - w * 0.12, y - 0.018, z + 0.03), (x + w * 0.12, y - 0.018, z + 0.03), (x + w * 0.12, y + 0.004, z + 0.018)], 0.0045, brass, segs=5, name=name + "Bail")
    elif pull == "knob":
        k.lathe([(0.0, 0.0), (0.008, 0.0), (0.008, 0.012), (0.017, 0.02), (0.014, 0.032), (0.0, 0.034)], (x, y, z + 0.012), brass, segs=10, rot=(90, 0, 0), name=name + "Knob")
    elif pull == "label":
        # card-catalogue label holder with a finger pull beneath
        k.box((w * 0.52, h * 0.30, 0.004), (x, y + h * 0.12, z + 0.014), brass, bevel=0.001, name=name + "LabelFrame")
        k.box((w * 0.44, h * 0.20, 0.002), (x, y + h * 0.12, z + 0.0165), M("Paper"), bevel=0.0, name=name + "Label")
        k.tube([(x - w * 0.10, y - h * 0.22, z + 0.012), (x - w * 0.08, y - h * 0.30, z + 0.028), (x + w * 0.08, y - h * 0.30, z + 0.028), (x + w * 0.10, y - h * 0.22, z + 0.012)], 0.004, brass, segs=5, name=name + "Pull")


def button_tufts(k, x0, x1, y0, y1, z, cols, rows, material, r=0.012, lean_x=0.0):
    """Diamond-pattern deep buttons on an upholstered face spanning x0..x1, y0..y1 (face toward z+).
    lean_x: the face's backward tilt in degrees (buttons follow the slope)."""
    slope = math.tan(math.radians(lean_x))
    for r_i in range(rows):
        n = cols if r_i % 2 == 0 else cols - 1
        y = y0 + (y1 - y0) * (r_i + 0.5) / rows
        for c_i in range(n):
            off = 0.5 if r_i % 2 == 0 else 1.0
            x = x0 + (x1 - x0) * (c_i + off) / cols
            k.sphere(r, (x, y, z - (y - y0) * slope), material, scale=(1, 1, 0.5), segs=8, rings=5, name="Tuft")


def nailheads(k, points, r=0.008):
    """Brass upholstery nails at the given game-space points."""
    for p in points:
        k.sphere(r, p, M("Brass"), scale=(1, 1, 1), segs=6, rings=4, name="Nail")


def candlestick(k, x, y, z, h=0.22, lit=True):
    brass = M("Brass")
    k.lathe([(0.0, 0.0), (0.045, 0.0), (0.05, 0.01), (0.02, 0.03), (0.012, h * 0.45), (0.022, h * 0.55), (0.012, h * 0.65), (0.014, h * 0.9), (0.028, h), (0.0, h)],
            (x, y, z), brass, segs=12, name="Candlestick")
    k.cyl(0.011, 0.010, 0.11, (x, y + h + 0.055, z), M("Wax"), segs=8, name="Candle")
    if lit:
        k.sphere(0.012, (x, y + h + 0.125, z), M("CandleFlame"), scale=(0.8, 1.8, 0.8), segs=8, rings=5, name="CandleFlame")


def cornice(k, w, y, z_back, depth, material, steps=3, step=0.03, name="Cornice", dentils=True, dentil_material=None):
    """Stepped crown moulding across width w whose back edge sits at z_back; returns the top y."""
    yy = y
    for i in range(steps):
        d = depth + step * (i + 1)
        th = 0.035 + 0.012 * i
        k.box((w + step * 2 * (i + 1), th, d), (0.0, yy + th * 0.5, z_back + d * 0.5), material, bevel=0.010, name=name)
        yy += th
    if dentils:
        n = max(4, int(w / 0.09))
        for i in range(n):
            x = -w * 0.5 + w * (i + 0.5) / n
            k.box((w / n * 0.5, 0.03, 0.03), (x, y - 0.018, z_back + depth + 0.018), dentil_material or material, bevel=0.004, segs=1, name="Dentil")
    return yy
