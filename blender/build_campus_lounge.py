"""
Sculpted hero furniture for the Faculty Lounge (prop_campus_*.glb).

Each prop faces +z (the camera), stands on y = 0 and is centred on x = 0.
"""

import math
import random

from campus_palette import M
from campus_shared import (banker_lamp, book_stack, bun_foot, button_tufts, candlestick, cornice, drawer_front,
                           nailheads, open_book, raised_panel, turned_leg)
from northwing_kit import Kit, arch_band, gothic_arch, round_arch


# ---------------------------------------------------------------------------
def build_chesterfield(out_path):
    """Deep-buttoned Chesterfield sofa in oxblood leather with rolled arms, nailhead trim and bun feet.
    Footprint 2.20 x 0.92 (z -0.46..0.46); 0.80 tall."""
    k = Kit()
    k.uv_scale = 3.0
    lea = M("LeatherOxblood")
    k.box((2.20, 0.22, 0.88), (0.0, 0.25, 0.0), lea, bevel=0.035, name="Frame")
    # three loose seat cushions
    for i in (-1, 0, 1):
        k.box((0.585, 0.14, 0.60), (i * 0.59, 0.42, 0.08), lea, bevel=0.055, segs=3, name="SeatCushion")
    # the back and arms share one height and roll over outward
    k.box((2.00, 0.48, 0.16), (0.0, 0.55, -0.30), lea, bevel=0.05, segs=3, rot=(-6, 0, 0), name="Back")
    k.cyl(0.105, 0.105, 2.20, (0.0, 0.735, -0.345), lea, segs=14, rot=(0, 0, 90), bevel=0.03, name="BackRoll")
    button_tufts(k, -0.92, 0.92, 0.40, 0.72, -0.205, 9, 3, M("Soot"), r=0.014, lean_x=6.0)
    for sx in (-1, 1):
        k.box((0.18, 0.44, 0.74), (sx * 1.00, 0.52, 0.03), lea, bevel=0.05, segs=3, name="ArmPanel")
        k.cyl(0.105, 0.105, 0.84, (sx * 1.03, 0.735, 0.03), lea, segs=14, rot=(90, 0, 0), bevel=0.03, name="ArmRoll")
        k.lathe([(0.0, 0.0), (0.105, 0.0), (0.105, 0.012), (0.075, 0.022), (0.03, 0.03), (0.0, 0.03)], (sx * 1.03, 0.735, 0.45), lea, segs=14, rot=(90, 0, 0), name="ArmScroll")
        nailheads(k, [(sx * 1.03 + math.cos(a) * 0.092, 0.735 + math.sin(a) * 0.092, 0.468) for a in [i * math.tau / 12 for i in range(12)]], r=0.008)
        nailheads(k, [(sx * 1.085, 0.18 + 0.055 * i, 0.447) for i in range(8)], r=0.008)
        for sz in (-1, 1):
            bun_foot(k, sx * 0.98, sz * 0.34, r=0.055, h=0.14)
    bun_foot(k, 0.0, 0.34, r=0.055, h=0.14)
    nailheads(k, [(-1.02 + 0.068 * i, 0.165, 0.447) for i in range(31)], r=0.008)
    # a folded newspaper and tweed throw left on the seat
    k.box((0.34, 0.02, 0.26), (0.56, 0.50, 0.12), M("Paper"), bevel=0.004, rot=(0, 16, 0), name="FoldedNewspaper")
    k.box((0.46, 0.05, 0.30), (-0.66, 0.78, -0.33), M("VelvetGreen"), bevel=0.02, segs=1, rot=(-8, 0, 3), name="Throw")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def _chess_piece(k, x, y, z, kind, material):
    profs = {
        "pawn": [(0.0, 0.0), (0.016, 0.0), (0.017, 0.006), (0.008, 0.016), (0.007, 0.03), (0.012, 0.034), (0.011, 0.045), (0.0, 0.052)],
        "rook": [(0.0, 0.0), (0.018, 0.0), (0.019, 0.006), (0.011, 0.016), (0.011, 0.045), (0.016, 0.05), (0.016, 0.062), (0.0, 0.062)],
        "bishop": [(0.0, 0.0), (0.018, 0.0), (0.019, 0.006), (0.009, 0.018), (0.008, 0.045), (0.014, 0.05), (0.011, 0.068), (0.004, 0.078), (0.0, 0.082)],
        "king": [(0.0, 0.0), (0.02, 0.0), (0.021, 0.006), (0.010, 0.02), (0.009, 0.06), (0.016, 0.066), (0.013, 0.085), (0.004, 0.09), (0.006, 0.10), (0.0, 0.104)],
    }
    k.lathe(profs[kind], (x, y, z), material, segs=8, name="Chess_" + kind)


def build_chess_table(out_path):
    """Carved pedestal games table with an inlaid chessboard mid-game, flanked by two club chairs,
    with the Arkham Advertiser on a reading stand. Footprint 2.50 x 1.00 (z -0.50..0.50); 1.10 tall."""
    k = Kit()
    k.uv_scale = 3.0
    mah = M("Mahogany")
    wal = M("Walnut")
    # pedestal table
    k.box((0.86, 0.05, 0.86), (0.0, 0.735, 0.0), mah, bevel=0.016, name="TableTop")
    k.box((0.74, 0.07, 0.74), (0.0, 0.675, 0.0), wal, bevel=0.012, name="TableFrieze")
    drawer_front(k, 0.30, 0.05, (0.0, 0.675, 0.372), mah, pull="knob", name="GamesDrawer")
    k.lathe([(0.0, 0.10), (0.10, 0.10), (0.11, 0.14), (0.06, 0.20), (0.045, 0.30), (0.085, 0.44), (0.07, 0.54), (0.05, 0.60), (0.10, 0.64), (0.0, 0.64)], (0, 0, 0), mah, segs=14, name="Pedestal")
    for i in range(4):
        a = math.tau * i / 4 + math.pi / 4
        dx, dz = math.cos(a), math.sin(a)
        k.tube([(dx * 0.05, 0.16, dz * 0.05), (dx * 0.20, 0.13, dz * 0.20), (dx * 0.34, 0.05, dz * 0.34), (dx * 0.40, 0.03, dz * 0.40)], 0.03, mah, segs=6, radii=[0.04, 0.034, 0.028, 0.034], name="ClawFoot")
        k.sphere(0.034, (dx * 0.40, 0.034, dz * 0.40), M("Brass"), segs=8, rings=5, name="BrassCaster")
    # inlaid board and a game in progress
    sq = 0.058
    for r in range(8):
        for c in range(8):
            k.box((sq, 0.006, sq), (-sq * 3.5 + c * sq, 0.763, -sq * 3.5 + r * sq), M("Ivory") if (r + c) % 2 == 0 else M("Ebony"), bevel=0.0, name="Square")
    k.box((sq * 8 + 0.04, 0.004, sq * 8 + 0.04), (0.0, 0.7615, 0.0), M("Brass"), bevel=0.0, name="BoardBorder")
    rng = random.Random(7)
    layout = [("king", 4, 0, 0), ("rook", 0, 0, 0), ("rook", 5, 0, 0), ("bishop", 2, 1, 0), ("pawn", 0, 1, 0), ("pawn", 1, 2, 0), ("pawn", 5, 1, 0), ("pawn", 6, 2, 0), ("pawn", 3, 3, 0),
              ("king", 6, 7, 1), ("rook", 3, 7, 1), ("bishop", 5, 5, 1), ("pawn", 5, 6, 1), ("pawn", 6, 6, 1), ("pawn", 7, 5, 1), ("pawn", 2, 5, 1), ("pawn", 4, 4, 1)]
    for (kind, c, r, side) in layout:
        _chess_piece(k, -sq * 3.5 + c * sq, 0.766, -sq * 3.5 + r * sq, kind, M("Ivory") if side == 0 else M("Ebony"))
    for i, (kind, side) in enumerate([("pawn", 1), ("pawn", 1), ("bishop", 0), ("pawn", 0)]):
        _chess_piece(k, 0.33 if side else -0.33, 0.762, -0.16 + i * 0.045, kind, M("Ebony") if side else M("Ivory"))
    # two leather club chairs angled toward the board
    for sx in (-1, 1):
        cx = sx * 0.92
        ry = -sx * 62
        ca, sa = math.cos(math.radians(ry)), math.sin(math.radians(ry))

        def loc(lx, ly, lz):
            return (cx + lx * ca + lz * sa, ly, -lx * sa + lz * ca)
        lea = M("LeatherBrown")
        k.box((0.62, 0.20, 0.60), loc(0, 0.26, 0), lea, bevel=0.035, rot=(0, ry, 0), name="ClubSeat")
        k.box((0.50, 0.11, 0.48), loc(0, 0.415, 0.03), lea, bevel=0.05, segs=3, rot=(0, ry, 0), name="ClubCushion")
        k.box((0.62, 0.50, 0.14), loc(0, 0.58, -0.25), lea, bevel=0.06, segs=3, rot=(-8, ry, 0), name="ClubBack")
        for ax in (-1, 1):
            k.box((0.12, 0.30, 0.56), loc(ax * 0.27, 0.46, 0.0), lea, bevel=0.05, segs=3, rot=(0, ry, 0), name="ClubArm")
            for az in (-1, 1):
                p = loc(ax * 0.25, 0.0, az * 0.23)
                bun_foot(k, p[0], p[2], r=0.04, h=0.16)
    # newspaper reading stand at the back with the Arkham Advertiser draped over its rail
    nx = 0.0
    for sx in (-1, 1):
        turned_leg(k, nx + sx * 0.30, -0.42, 1.05, wal, top_r=0.024)
    k.cyl(0.014, 0.014, 0.66, (nx, 1.02, -0.42), M("Brass"), segs=8, rot=(0, 0, 90), name="PaperRail")
    k.box((0.52, 0.42, 0.012), (nx, 0.80, -0.405), M("Paper"), bevel=0.003, rot=(4, 0, 0), name="ArkhamAdvertiser")
    k.box((0.52, 0.30, 0.012), (nx, 0.87, -0.44), M("Paper"), bevel=0.003, rot=(-4, 0, 0), name="AdvertiserBackFold")
    k.box((0.46, 0.05, 0.004), (nx, 0.95, -0.396), M("Soot"), bevel=0.0, rot=(4, 0, 0), name="Masthead")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_hearth(out_path):
    """Grand stone-and-mahogany Faculty Lounge hearth: coursed ashlar chimney breast, arched firebox with
    voussoirs, heavy mantel beam on stone corbels, carved overmantel crest, log basket and fire irons.
    Footprint 3.60 x 1.10 (z -0.45..0.65); 5.3 tall."""
    k = Kit()
    k.uv_scale = 1.5
    stone = M("Stone")
    dark = M("StoneDark")
    mah = M("Mahogany")
    iron = M("Iron")
    brass = M("Brass")
    rng = random.Random(3)
    # chimney breast core, faced with individually cut ashlar blocks
    k.box((3.10, 5.30, 0.50), (0.0, 2.65, -0.18), dark, bevel=0.0, name="BreastCore")
    y = 0.0
    row = 0
    while y < 5.28:
        h = rng.choice([0.26, 0.30, 0.34])
        if y + h > 5.30:
            h = 5.30 - y
        x = -1.60 + (0.0 if row % 2 == 0 else -0.28)
        while x < 1.60:
            w = rng.uniform(0.46, 0.74)
            x0, x1 = max(x, -1.60), min(x + w, 1.60)
            cx, bw = (x0 + x1) * 0.5, x1 - x0
            # leave the firebox opening clear
            in_opening = (abs(cx) < 0.86 + bw * 0.5) and y < 1.52
            if bw > 0.12 and not in_opening:
                k.box((bw - 0.012, h - 0.012, 0.10 + rng.uniform(0.0, 0.02)), (cx, y + h * 0.5, 0.10), stone if rng.random() < 0.72 else dark, bevel=0.014, segs=1, name="Ashlar")
            x += w
        y += h
        row += 1
    # arched firebox: jambs, radiating voussoirs and a keystone
    for sx in (-1, 1):
        k.box((0.30, 0.86, 0.26), (sx * 0.86, 0.43, 0.20), stone, bevel=0.02, name="Jamb")
        k.box((0.36, 0.08, 0.30), (sx * 0.86, 0.90, 0.20), dark, bevel=0.02, name="Impost")
    n_v = 9
    for i in range(n_v):
        a = math.pi * (i + 0.5) / n_v
        r = 0.86
        k.box((0.30, 0.33, 0.26), (math.cos(a) * r, 0.94 + math.sin(a) * r * 0.62, 0.20), dark if i == n_v // 2 else stone, bevel=0.02, rot=(0, 0, math.degrees(a) - 90), name="Voussoir")
    k.extrude([(-0.11, 0.0), (0.11, 0.0), (0.16, 0.36), (-0.16, 0.36)], 0.32, (0.0, 1.30, 0.22), dark, bevel=0.02, name="Keystone")
    k.box((1.44, 1.44, 0.06), (0.0, 0.72, -0.22), M("Soot"), bevel=0.0, name="FireboxBack")
    for sx in (-1, 1):
        k.box((0.06, 1.44, 0.46), (sx * 0.72, 0.72, 0.0), M("Soot"), bevel=0.0, rot=(0, -sx * 10, 0), name="FireboxCheek")
    k.box((1.50, 0.06, 0.50), (0.0, 0.10, 0.0), M("Soot"), bevel=0.0, name="FireboxFloor")
    k.box((3.60, 0.10, 0.80), (0.0, 0.05, 0.42), dark, bevel=0.02, name="HearthStone")
    # heavy mantel beam on stone corbels, with a moulded shelf
    for sx in (-1, 1):
        k.extrude([(0.0, 0.0), (0.10, 0.03), (0.20, 0.14), (0.34, 0.24), (0.34, 0.34), (0.0, 0.34)], 0.22, (sx * 1.30, 1.74, 0.14), stone, bevel=0.02, rot=(0, -90, 0), name="StoneCorbel")
    k.box((3.30, 0.24, 0.46), (0.0, 2.20, 0.30), mah, bevel=0.022, name="MantelBeam")
    k.box((3.44, 0.06, 0.54), (0.0, 2.35, 0.33), M("Walnut"), bevel=0.018, name="MantelShelf")
    for i in range(15):
        k.box((0.10, 0.07, 0.03), (-1.40 + 0.20 * i, 2.20, 0.545), M("Walnut"), bevel=0.008, segs=1, name="BeamDentil")
    # overmantel: carved panel with the university crest shield and laurel bosses
    k.box((1.90, 1.50, 0.07), (0.0, 3.30, 0.13), mah, bevel=0.016, name="OvermantelPanel")
    raised_panel(k, 1.70, 1.30, (0.0, 3.30, 0.17), mah, M("Walnut"), depth=0.03, name="OvermantelField")
    shield = [(-0.26, 0.30), (0.26, 0.30), (0.26, -0.04), (0.18, -0.24), (0.0, -0.36), (-0.18, -0.24), (-0.26, -0.04)]
    k.extrude(shield, 0.05, (0.0, 3.34, 0.215), M("Gilt"), bevel=0.012, name="CrestShield")
    k.extrude([(x * 0.80, y * 0.80) for (x, y) in shield], 0.03, (0.0, 3.34, 0.245), M("LeatherOxblood"), bevel=0.008, name="CrestField")
    k.box((0.34, 0.035, 0.02), (0.0, 3.36, 0.268), M("Gilt"), bevel=0.004, rot=(0, 0, 0), name="CrestBar")
    k.box((0.035, 0.34, 0.02), (0.0, 3.33, 0.268), M("Gilt"), bevel=0.004, name="CrestPale")
    for sx in (-1, 1):
        k.lathe([(0.0, 0.0), (0.09, 0.0), (0.10, 0.012), (0.06, 0.03), (0.04, 0.05), (0.0, 0.055)], (sx * 0.62, 3.34, 0.20), M("Walnut"), segs=12, rot=(90, 0, 0), name="LaurelBoss")
    cornice(k, 2.00, 4.07, 0.09, 0.10, M("Walnut"), steps=3, name="OvermantelCornice", dentil_material=mah)
    # iron fire basket with big logs on an ember bed
    for i in range(9):
        x = -0.52 + 0.13 * i
        k.tube([(x, 0.44, 0.22), (x, 0.26, 0.24), (x, 0.22, 0.04), (x, 0.22, -0.14)], 0.013, iron, segs=5, name="GrateBar")
    k.tube([(-0.56, 0.44, 0.22), (0.56, 0.44, 0.22)], 0.016, iron, segs=5, name="GrateRail")
    for sx in (-1, 1):
        k.lathe([(0.0, 0.0), (0.04, 0.0), (0.02, 0.06), (0.016, 0.44), (0.04, 0.50), (0.05, 0.56), (0.03, 0.62), (0.0, 0.66)], (sx * 0.58, 0.13, 0.30), brass, segs=10, name="Andiron")
    k.box((0.98, 0.07, 0.30), (0.0, 0.245, 0.04), M("Ember"), bevel=0.02, segs=1, name="EmberBed")
    for (x, yy, z, ln, r, ry, rz) in [(-0.14, 0.34, 0.07, 0.92, 0.085, 6, 0), (0.16, 0.36, -0.02, 0.84, 0.075, -9, 0), (0.02, 0.47, 0.03, 0.74, 0.07, 3, 10), (-0.06, 0.56, 0.0, 0.52, 0.055, -14, -8)]:
        k.cyl(r, r * 0.9, ln, (x, yy, z), M("Bark"), segs=9, rot=(0, ry, 90 + rz), name="Log")
    # log basket, fire irons and brass fender
    k.lathe([(0.0, 0.0), (0.20, 0.0), (0.24, 0.10), (0.27, 0.30), (0.28, 0.34), (0.25, 0.34), (0.22, 0.10), (0.0, 0.03)], (1.46, 0.10, 0.50), M("Rope"), segs=14, name="LogBasket")
    for i, (dx, dz, ry) in enumerate([(-0.06, 0.0, 12), (0.07, 0.03, -20), (0.0, -0.06, 40)]):
        k.cyl(0.05, 0.045, 0.46, (1.46 + dx, 0.36 + i * 0.02, 0.50 + dz), M("Bark"), segs=8, rot=(72, ry, 0), name="BasketLog")
    k.lathe([(0.0, 0.0), (0.10, 0.0), (0.10, 0.02), (0.018, 0.04), (0.014, 0.82), (0.04, 0.85), (0.0, 0.88)], (-1.46, 0.10, 0.50), brass, segs=10, name="IronsStand")
    for i, rz in enumerate((6, -6, 0)):
        k.cyl(0.007, 0.007, 0.70, (-1.46 + (i - 1) * 0.07, 0.48, 0.53), iron, segs=5, rot=(0, 0, rz), name="FireIron")
    k.tube([(-1.02, 0.14, 0.45), (-1.02, 0.14, 0.78), (1.02, 0.14, 0.78), (1.02, 0.14, 0.45)], 0.016, brass, segs=6, name="Fender")
    for x in (-1.02, -0.51, 0.0, 0.51, 1.02):
        k.cyl(0.011, 0.011, 0.08, (x, 0.10, 0.78), brass, segs=6, name="FenderPost")
    # on the mantel: candelabra, a carriage clock, trophies and framed photograph
    for sx in (-1, 1):
        candlestick(k, sx * 1.42, 2.38, 0.34, h=0.30)
        candlestick(k, sx * 1.22, 2.38, 0.34, h=0.22)
    k.box((0.22, 0.26, 0.14), (0.0, 2.51, 0.32), brass, bevel=0.016, name="CarriageClock")
    k.cyl(0.075, 0.075, 0.006, (0.0, 2.52, 0.392), M("ClockFace"), segs=16, rot=(90, 0, 0), name="CarriageClockFace")
    k.tube([(-0.06, 2.64, 0.32), (-0.04, 2.70, 0.32), (0.04, 2.70, 0.32), (0.06, 2.64, 0.32)], 0.008, brass, segs=5, name="ClockHandle")
    k.lathe([(0.0, 0.0), (0.06, 0.0), (0.035, 0.03), (0.02, 0.10), (0.07, 0.20), (0.085, 0.30), (0.08, 0.31), (0.0, 0.22)], (0.66, 2.38, 0.32), M("Silver"), segs=14, name="RowingTrophy")
    k.box((0.24, 0.30, 0.025), (-0.66, 2.54, 0.30), M("Gilt"), bevel=0.008, rot=(-10, 0, 0), name="PhotoFrame")
    k.box((0.18, 0.24, 0.006), (-0.66, 2.54, 0.316), M("Canvas"), bevel=0.0, rot=(-10, 0, 0), name="Photo")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_sideboard(out_path):
    """Mahogany sideboard dressed as the faculty tea-and-coffee bar: brass gallery rail, silver urn with
    spigot, teapot, stacked cups and saucers, cake stand and tray. Footprint 2.20 x 0.60 (z -0.30..0.30); 1.55 tall."""
    k = Kit()
    k.uv_scale = 2.5
    mah = M("Mahogany")
    wal = M("Walnut")
    brass = M("Brass")
    silver = M("Silver")
    china = M("China")
    for sx in (-1, 1):
        for sz in (-1, 1):
            turned_leg(k, sx * 1.02, sz * 0.24, 0.24, wal, top_r=0.04)
    k.box((2.14, 0.66, 0.56), (0.0, 0.57, 0.0), mah, bevel=0.012, name="Carcase")
    k.box((2.20, 0.05, 0.60), (0.0, 0.925, 0.0), wal, bevel=0.016, name="Top")
    k.box((2.16, 0.04, 0.58), (0.0, 0.255, 0.0), wal, bevel=0.012, name="BaseMould")
    for sx in (-1, 1):
        raised_panel(k, 0.56, 0.52, (sx * 0.74, 0.56, 0.285), mah, wal, name="CupboardDoor")
        k.sphere(0.018, (sx * 0.50, 0.58, 0.305), brass, segs=8, rings=5, name="DoorKnob")
    for i, dy in enumerate((0.78, 0.60, 0.40)):
        drawer_front(k, 0.84, 0.16 if i < 2 else 0.20, (0.0, dy, 0.285), mah, pull="bail", name="Drawer%d" % i)
    # brass gallery rail round the back and sides
    for x in [-1.06 + 0.265 * i for i in range(9)]:
        k.cyl(0.008, 0.008, 0.12, (x, 1.01, -0.27), brass, segs=6, name="GalleryPost")
    k.tube([(-1.06, 1.07, 0.10), (-1.06, 1.07, -0.27), (1.06, 1.07, -0.27), (1.06, 1.07, 0.10)], 0.009, brass, segs=6, name="GalleryRail")
    # silver coffee urn with spigot and ebony handles
    ux = -0.66
    k.lathe([(0.0, 0.0), (0.09, 0.0), (0.10, 0.012), (0.04, 0.04), (0.035, 0.07), (0.10, 0.11), (0.125, 0.22), (0.11, 0.34), (0.06, 0.39), (0.07, 0.41), (0.03, 0.44), (0.02, 0.47), (0.03, 0.49), (0.0, 0.50)], (ux, 0.95, -0.02), silver, segs=18, name="CoffeeUrn")
    k.tube([(ux, 1.10, 0.10), (ux, 1.09, 0.17), (ux, 1.06, 0.19)], 0.010, silver, segs=6, name="UrnSpigot")
    k.box((0.012, 0.035, 0.012), (ux, 1.12, 0.165), M("Ebony"), bevel=0.003, name="SpigotTap")
    for sx in (-1, 1):
        k.torus(0.035, 0.007, (ux + sx * 0.135, 1.20, -0.02), M("Ebony"), rot=(90, 0, 0), segs=12, tube=5, name="UrnHandle")
    # china teapot, milk jug and sugar bowl on a silver tray
    k.lathe([(0.0, 0.0), (0.30, 0.0), (0.32, 0.012), (0.31, 0.02), (0.0, 0.014)], (0.10, 0.95, 0.02), silver, segs=24, name="TrayRound")
    tx = 0.02
    k.lathe([(0.0, 0.0), (0.05, 0.0), (0.085, 0.045), (0.09, 0.09), (0.065, 0.135), (0.035, 0.145), (0.04, 0.155), (0.012, 0.17), (0.016, 0.185), (0.0, 0.19)], (tx, 0.965, 0.02), china, segs=16, name="Teapot")
    k.tube([(tx + 0.08, 1.02, 0.02), (tx + 0.13, 1.05, 0.02), (tx + 0.155, 1.10, 0.02)], 0.012, china, segs=6, radii=[0.016, 0.011, 0.008], name="TeapotSpout")
    k.torus(0.038, 0.008, (tx - 0.095, 1.045, 0.02), china, rot=(90, 0, 0), segs=12, tube=5, arc=230.0, name="TeapotHandle")
    k.lathe([(0.0, 0.0), (0.03, 0.0), (0.045, 0.03), (0.04, 0.075), (0.045, 0.085), (0.0, 0.03)], (tx + 0.20, 0.965, 0.11), china, segs=12, name="MilkJug")
    k.lathe([(0.0, 0.0), (0.03, 0.0), (0.05, 0.03), (0.05, 0.06), (0.02, 0.075), (0.0, 0.09)], (tx + 0.20, 0.965, -0.08), china, segs=12, name="SugarBowl")
    # stacked cups and saucers, cake stand with shortbread, spoons
    for i in range(3):
        cx = 0.56 + i * 0.16
        for j in range(2 if i != 1 else 3):
            yy = 0.95 + j * 0.022
            k.lathe([(0.0, 0.0), (0.065, 0.002), (0.072, 0.010), (0.066, 0.013), (0.03, 0.008), (0.0, 0.008)], (cx, yy, 0.08), china, segs=14, name="Saucer")
        yy = 0.95 + (2 if i != 1 else 3) * 0.022 - 0.012
        k.lathe([(0.0, 0.0), (0.022, 0.0), (0.028, 0.01), (0.04, 0.05), (0.038, 0.052), (0.026, 0.014), (0.0, 0.01)], (cx, yy, 0.08), china, segs=12, name="Cup")
        k.torus(0.015, 0.004, (cx + 0.045, yy + 0.03, 0.08), china, rot=(90, 0, 0), segs=10, tube=4, name="CupHandle")
    k.lathe([(0.0, 0.0), (0.07, 0.0), (0.05, 0.02), (0.014, 0.04), (0.014, 0.13), (0.14, 0.15), (0.15, 0.16), (0.0, 0.155)], (0.74, 0.95, -0.14), silver, segs=18, name="CakeStand")
    for i in range(6):
        a = math.tau * i / 6
        k.box((0.06, 0.016, 0.035), (0.74 + math.cos(a) * 0.075, 1.118, -0.14 + math.sin(a) * 0.075), M("Oak"), bevel=0.004, segs=1, rot=(0, math.degrees(-a), 0), name="Shortbread")
    for i in range(4):
        k.box((0.09, 0.004, 0.012), (0.44, 0.955, -0.02 + i * 0.03), silver, bevel=0.002, rot=(0, 10, 0), name="Teaspoon")
    # spirit lamp kettle and a decanter with two glasses at the far end
    k.lathe([(0.0, 0.0), (0.05, 0.0), (0.075, 0.07), (0.07, 0.11), (0.03, 0.14), (0.025, 0.21), (0.035, 0.22), (0.0, 0.23)], (-0.24, 0.95, -0.14), M("Glass"), segs=14, name="Decanter")
    k.cyl(0.045, 0.06, 0.08, (-0.24, 0.99, -0.14), M("TubeGlow"), segs=12, name="Sherry")
    for dx in (-0.12, 0.0):
        k.lathe([(0.0, 0.0), (0.03, 0.0), (0.006, 0.01), (0.006, 0.06), (0.03, 0.08), (0.032, 0.13), (0.03, 0.13), (0.0, 0.07)], (-0.40 + dx, 0.95, 0.10), M("Glass"), segs=10, name="SherryGlass")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_gramophone(out_path):
    """Antique brass-horn gramophone on a record cabinet; the record spins on Rig_Record.
    Footprint 0.90 x 0.62 (z -0.31..0.31); 1.95 tall."""
    k = Kit()
    k.uv_scale = 3.0
    mah = M("Mahogany")
    wal = M("Walnut")
    brass = M("Brass")
    # record cabinet with a slatted door and upright discs showing
    for sx in (-1, 1):
        for sz in (-1, 1):
            turned_leg(k, sx * 0.34, sz * 0.24, 0.20, wal, top_r=0.034)
    k.box((0.80, 0.64, 0.58), (0.0, 0.52, 0.0), mah, bevel=0.012, name="Cabinet")
    k.box((0.86, 0.05, 0.62), (0.0, 0.865, 0.0), wal, bevel=0.016, name="CabinetTop")
    k.box((0.62, 0.46, 0.02), (0.0, 0.52, 0.285), M("Soot"), bevel=0.0, name="RecordBay")
    rng = random.Random(5)
    for i in range(16):
        k.box((0.012, rng.uniform(0.36, 0.42), 0.30), (-0.27 + i * 0.036, 0.50, 0.14), M("Paper") if i % 3 else M("BookRed"), bevel=0.0, name="RecordSleeve")
    for sx in (-1, 1):
        k.box((0.05, 0.50, 0.03), (sx * 0.335, 0.52, 0.295), wal, bevel=0.008, name="BayStile")
    # gramophone case with corner columns, crank and turntable
    k.box((0.50, 0.20, 0.50), (0.0, 0.99, 0.0), M("Oak"), bevel=0.012, name="PlayerCase")
    k.box((0.54, 0.03, 0.54), (0.0, 1.105, 0.0), wal, bevel=0.012, name="PlayerLid")
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.cyl(0.020, 0.020, 0.18, (sx * 0.235, 0.99, sz * 0.235), wal, segs=8, name="CaseColumn")
    k.tube([(0.25, 1.00, 0.06), (0.36, 1.00, 0.06), (0.36, 0.92, 0.06), (0.40, 0.92, 0.06)], 0.009, brass, segs=6, name="Crank")
    k.cyl(0.016, 0.016, 0.07, (0.435, 0.92, 0.06), M("Ebony"), segs=8, rot=(0, 0, 90), name="CrankKnob")
    k.lathe([(0.0, 1.12), (0.165, 1.12), (0.17, 1.13), (0.165, 1.14), (0.0, 1.14)], (0, 0, 0), M("VelvetGreen"), segs=24, name="Turntable")
    k.group("Rig_Record", (0.0, 1.14, 0.0))
    k.lathe([(0.0, 1.142), (0.155, 1.142), (0.155, 1.148), (0.0, 1.148)], (0, 0, 0), M("Shellac"), segs=28, name="Record")
    k.lathe([(0.0, 1.149), (0.052, 1.149), (0.052, 1.151), (0.0, 1.151)], (0, 0, 0), M("BookRed"), segs=18, name="RecordLabel")
    k.box((0.03, 0.002, 0.008), (0.03, 1.152, 0.0), M("Gilt"), bevel=0.0, name="LabelMark")
    k.group("Body")
    k.cyl(0.006, 0.006, 0.02, (0.0, 1.158, 0.0), brass, segs=8, name="Spindle")
    # tone arm, sound box and the back bracket that carries the horn
    k.tube([(-0.20, 1.14, -0.20), (-0.20, 1.26, -0.20), (-0.16, 1.30, -0.16)], 0.016, brass, segs=6, name="HornBracket")
    k.tube([(-0.16, 1.30, -0.16), (-0.06, 1.26, -0.06), (0.06, 1.20, 0.06)], 0.012, brass, segs=6, radii=[0.016, 0.012, 0.009], name="ToneArm")
    k.cyl(0.032, 0.032, 0.014, (0.07, 1.18, 0.07), brass, segs=12, rot=(90, 45, 0), name="SoundBox")
    # morning-glory horn sweeping up and out toward the room
    horn = []
    n = 12
    for i in range(n + 1):
        t = i / n
        horn.append((0.014 + 0.36 * (t ** 2.4), 0.90 * t))
    horn_prof = [(r, y) for (r, y) in horn] + [(r - 0.006, y) for (r, y) in reversed(horn)]
    k.lathe(horn_prof, (-0.16, 1.30, -0.16), brass, segs=20, rot=(38, -38, 0), name="Horn")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_portrait_frame(out_path):
    """Carved gilt portrait frame, 1.10 x 1.40, with corner rosettes and a top cartouche. The picture
    surface (material Canvas, 0.80 x 1.10) is centred on the origin facing +z; Godot paints the sitter."""
    k = Kit()
    k.uv_scale = 4.0
    gilt = M("Gilt")
    w, h = 1.10, 1.40
    for (sz, pos) in [((w, 0.15, 0.07), (0.0, h * 0.5 - 0.075, 0.0)), ((w, 0.15, 0.07), (0.0, -h * 0.5 + 0.075, 0.0)),
                      ((0.15, h - 0.30, 0.07), (-w * 0.5 + 0.075, 0.0, 0.0)), ((0.15, h - 0.30, 0.07), (w * 0.5 - 0.075, 0.0, 0.0))]:
        k.box(sz, pos, gilt, bevel=0.03, segs=3, name="FrameMould")
    for (sz, pos) in [((w - 0.24, 0.035, 0.03), (0.0, h * 0.5 - 0.14, 0.03)), ((w - 0.24, 0.035, 0.03), (0.0, -h * 0.5 + 0.14, 0.03)),
                      ((0.035, h - 0.28, 0.03), (-w * 0.5 + 0.14, 0.0, 0.03)), ((0.035, h - 0.28, 0.03), (w * 0.5 - 0.14, 0.0, 0.03))]:
        k.box(sz, pos, M("Brass"), bevel=0.012, name="InnerBead")
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.lathe([(0.0, 0.0), (0.09, 0.0), (0.095, 0.012), (0.06, 0.03), (0.035, 0.05), (0.0, 0.058)], (sx * (w * 0.5 - 0.075), sy * (h * 0.5 - 0.075), 0.03), gilt, segs=12, rot=(90, 0, 0), name="CornerRosette")
    k.extrude([(-0.22, 0.0), (0.22, 0.0), (0.16, 0.08), (0.07, 0.10), (0.0, 0.17), (-0.07, 0.10), (-0.16, 0.08)], 0.05, (0.0, h * 0.5 - 0.02, 0.02), gilt, bevel=0.012, name="Cartouche")
    k.box((0.34, 0.07, 0.012), (0.0, -h * 0.5 + 0.075, 0.042), M("Brass"), bevel=0.004, name="NamePlate")
    k.box((0.82, 1.12, 0.01), (0.0, 0.0, 0.0), M("Canvas"), bevel=0.0, name="Canvas")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_coffee_table(out_path):
    """Low walnut coffee table with books, pipe stand and ashtray. Footprint 1.20 x 0.60; 0.46 tall."""
    k = Kit()
    k.uv_scale = 3.0
    wal = M("Walnut")
    k.box((1.20, 0.045, 0.60), (0.0, 0.42, 0.0), wal, bevel=0.016, name="Top")
    k.box((1.08, 0.07, 0.50), (0.0, 0.365, 0.0), M("Mahogany"), bevel=0.010, name="Apron")
    k.box((1.00, 0.025, 0.42), (0.0, 0.13, 0.0), wal, bevel=0.008, name="Shelf")
    for sx in (-1, 1):
        for sz in (-1, 1):
            turned_leg(k, sx * 0.52, sz * 0.23, 0.40, wal, top_r=0.03)
    book_stack(k, -0.30, 0.4425, 0.02, count=3, seed=71, w=0.28, d=0.20)
    k.lathe([(0.0, 0.0), (0.07, 0.0), (0.085, 0.02), (0.075, 0.03), (0.05, 0.012), (0.0, 0.012)], (0.30, 0.4425, 0.06), M("Brass"), segs=14, name="Ashtray")
    k.cyl(0.006, 0.006, 0.13, (0.33, 0.475, 0.06), M("Walnut"), segs=5, rot=(0, 30, 80), name="PipeStem")
    k.lathe([(0.0, 0.0), (0.018, 0.0), (0.022, 0.03), (0.018, 0.035), (0.0, 0.035)], (0.395, 0.455, 0.025), M("Walnut"), segs=8, name="PipeBowl")
    k.box((0.36, 0.006, 0.26), (0.02, 0.4455, -0.12), M("Paper"), bevel=0.0, rot=(0, -12, 0), name="Journal")
    book_stack(k, 0.10, 0.1425, 0.0, count=2, seed=72, w=0.30, d=0.22)
    return k.finish(out_path)


def build_ottoman(out_path):
    """Buttoned leather footstool on bun feet. Footprint 0.70 x 0.50; 0.42 tall."""
    k = Kit()
    k.uv_scale = 3.0
    lea = M("LeatherOxblood")
    k.box((0.70, 0.18, 0.50), (0.0, 0.23, 0.0), lea, bevel=0.03, name="Base")
    k.box((0.66, 0.12, 0.46), (0.0, 0.36, 0.0), lea, bevel=0.055, segs=3, name="Pad")
    for r in range(2):
        for c in range(3):
            k.sphere(0.013, (-0.20 + c * 0.20, 0.418, -0.10 + r * 0.20), M("Soot"), scale=(1, 0.5, 1), segs=8, rings=5, name="Tuft")
    for sx in (-1, 1):
        for sz in (-1, 1):
            bun_foot(k, sx * 0.29, sz * 0.19, r=0.04, h=0.14)
    nailheads(k, [(-0.32 + 0.064 * i, 0.15, 0.252) for i in range(11)], r=0.007)
    return k.finish(out_path)
