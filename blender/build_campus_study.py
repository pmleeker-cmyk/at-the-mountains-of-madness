"""
Sculpted hero furniture for the Professor's Study (prop_campus_*.glb), plus the
door, bookcase and light fittings that all three campus rooms share.

Each prop faces +z (the camera), stands on y = 0 and is centred on x = 0.
The comment on each builder gives its footprint so Godot can keep the walking
lane clear (every front face ends up at z <= -1.2 in the room).
"""

import math
import random

from campus_palette import M
from campus_shared import (banker_lamp, book_row, book_stack, bun_foot, button_tufts, candlestick, cornice,
                           drawer_front, nailheads, open_book, raised_panel, turned_leg)
from northwing_kit import Kit, arch_band, gothic_arch, round_arch


# ---------------------------------------------------------------------------
def build_wingback(out_path):
    """Tufted oxblood wingback armchair with a teacup side table. Footprint 1.55 x 0.86 (x -0.45..1.10, z -0.43..0.43)."""
    k = Kit()
    k.uv_scale = 3.0
    lea = M("LeatherOxblood")
    wal = M("Walnut")
    # frame, seat and loose cushion
    k.box((0.78, 0.20, 0.72), (0.0, 0.27, 0.0), lea, bevel=0.035, name="SeatBase")
    k.box((0.60, 0.13, 0.58), (0.0, 0.435, 0.03), lea, bevel=0.055, segs=3, name="SeatCushion")
    # tall raked back with deep buttoning
    k.box((0.66, 0.86, 0.16), (0.0, 0.83, -0.30), lea, bevel=0.07, segs=3, rot=(-9, 0, 0), name="Back")
    button_tufts(k, -0.26, 0.26, 0.56, 1.18, -0.195, 4, 4, M("Soot"), r=0.013, lean_x=9.0)
    # wings and scrolled arms
    for sx in (-1, 1):
        k.box((0.10, 0.54, 0.30), (sx * 0.345, 0.98, -0.16), lea, bevel=0.045, segs=3, rot=(-9, 0, 0), name="Wing")
        k.cyl(0.085, 0.085, 0.60, (sx * 0.365, 0.565, 0.02), lea, segs=14, rot=(90, 0, 0), bevel=0.02, name="ArmRoll")
        k.box((0.13, 0.26, 0.60), (sx * 0.365, 0.42, 0.02), lea, bevel=0.03, name="ArmPanel")
        k.lathe([(0.0, 0.0), (0.085, 0.0), (0.085, 0.012), (0.06, 0.02), (0.0, 0.024)], (sx * 0.365, 0.565, 0.32), lea, segs=14, rot=(90, 0, 0), name="ArmScroll")
        nailheads(k, [(sx * 0.365 + math.cos(a) * 0.075, 0.565 + math.sin(a) * 0.075, 0.335) for a in [i * math.tau / 10 for i in range(10)]], r=0.007)
        nailheads(k, [(sx * 0.425, 0.20 + 0.05 * i, 0.355) for i in range(5)], r=0.007)
        turned_leg(k, sx * 0.32, 0.29, 0.17, wal, top_r=0.032)
        k.box((0.05, 0.17, 0.05), (sx * 0.32, 0.085, -0.30), wal, bevel=0.012, rot=(8, 0, 0), name="BackLeg")
    nailheads(k, [(-0.36 + 0.06 * i, 0.185, 0.365) for i in range(13)], r=0.007)
    # tripod wine table with porcelain cup, saucer and spoon
    tx = 0.82
    k.lathe([(0.0, 0.60), (0.27, 0.60), (0.28, 0.61), (0.28, 0.625), (0.265, 0.635), (0.0, 0.635)], (tx, 0.0, 0.05), wal, segs=24, name="TableTop")
    k.lathe([(0.0, 0.18), (0.050, 0.18), (0.060, 0.22), (0.030, 0.28), (0.022, 0.40), (0.045, 0.50), (0.030, 0.56), (0.055, 0.60), (0.0, 0.60)], (tx, 0.0, 0.05), wal, segs=14, name="TablePedestal")
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        dx, dz = math.cos(a), math.sin(a)
        k.tube([(tx + dx * 0.03, 0.22, 0.05 + dz * 0.03), (tx + dx * 0.13, 0.15, 0.05 + dz * 0.13), (tx + dx * 0.22, 0.04, 0.05 + dz * 0.22), (tx + dx * 0.25, 0.015, 0.05 + dz * 0.25)], 0.02, wal, segs=6, radii=[0.026, 0.022, 0.018, 0.022], name="TripodFoot")
    china = M("China")
    k.lathe([(0.0, 0.635), (0.07, 0.637), (0.078, 0.645), (0.072, 0.648), (0.03, 0.642), (0.0, 0.642)], (tx - 0.04, 0.0, 0.08), china, segs=16, name="Saucer")
    k.lathe([(0.0, 0.642), (0.022, 0.642), (0.028, 0.652), (0.042, 0.690), (0.040, 0.692), (0.026, 0.655), (0.0, 0.650)], (tx - 0.04, 0.0, 0.08), china, segs=14, name="Teacup")
    k.torus(0.016, 0.004, (tx + 0.008, 0.670, 0.08), china, rot=(90, 0, 0), segs=12, tube=5, name="CupHandle")
    k.cyl(0.034, 0.034, 0.002, (tx - 0.04, 0.684, 0.08), M("Bark"), segs=12, name="Tea")
    k.box((0.085, 0.004, 0.012), (tx - 0.02, 0.650, 0.14), M("Silver"), bevel=0.002, rot=(0, 25, 0), name="Teaspoon")
    book_stack(k, tx + 0.10, 0.635, -0.06, count=2, seed=4, w=0.17, d=0.12)
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_fireplace(out_path):
    """Carved mahogany fireplace with brick chimney breast, iron grate and mantel clock.
    Footprint 2.6 x 0.95 (z -0.40..0.55, hearth slab forward of the surround); 3.0 tall with breast to 5.3."""
    k = Kit()
    k.uv_scale = 2.0
    mah = M("Mahogany")
    wal = M("Walnut")
    stone = M("StoneDark")
    brick = M("Brick")
    brass = M("Brass")
    iron = M("Iron")
    # chimney breast rising to the ceiling, and the stone hearth slab
    k.box((2.30, 5.30, 0.50), (0.0, 2.65, -0.15), brick, bevel=0.01, name="ChimneyBreast")
    k.box((2.60, 0.07, 0.62), (0.0, 0.035, 0.36), stone, bevel=0.015, name="HearthSlab")
    # firebox: splayed brick cheeks, soot back and cast-iron fireback
    k.box((1.16, 1.02, 0.06), (0.0, 0.58, -0.20), M("Soot"), bevel=0.0, name="FireboxBack")
    k.extrude(round_arch(0.34, 0.50, 8, 0.0), 0.03, (0.0, 0.10, -0.16), iron, bevel=0.006, name="Fireback")
    for sx in (-1, 1):
        k.box((0.06, 1.02, 0.36), (sx * 0.56, 0.58, -0.02), M("Soot"), bevel=0.0, rot=(0, -sx * 14, 0), name="FireboxCheek")
    k.box((1.20, 0.05, 0.40), (0.0, 0.095, -0.02), M("Soot"), bevel=0.0, name="FireboxFloor")
    # stone slips framing the opening, with a keystone
    for sx in (-1, 1):
        k.box((0.15, 1.10, 0.10), (sx * 0.655, 0.62, 0.13), stone, bevel=0.012, name="StoneSlip")
    k.box((1.46, 0.15, 0.10), (0.0, 1.245, 0.13), stone, bevel=0.012, name="StoneLintel")
    k.extrude([(-0.07, 0.0), (0.07, 0.0), (0.10, 0.19), (-0.10, 0.19)], 0.12, (0.0, 1.17, 0.14), stone, bevel=0.012, name="Keystone")
    # mahogany surround: plinths, fluted pilasters, capitals
    for sx in (-1, 1):
        x = sx * 0.93
        k.box((0.30, 0.22, 0.20), (x, 0.18, 0.16), mah, bevel=0.015, name="Plinth")
        k.box((0.24, 1.14, 0.14), (x, 0.86, 0.15), mah, bevel=0.012, name="Pilaster")
        for fi in (-1, 0, 1):
            k.cyl(0.018, 0.018, 1.0, (x + fi * 0.065, 0.86, 0.222), wal, segs=8, name="Flute")
        k.box((0.30, 0.07, 0.20), (x, 1.465, 0.16), mah, bevel=0.015, name="Capital")
        # scrolled corbel bracket carrying the mantel shelf (profile drawn side-on)
        k.extrude([(0.0, 0.0), (0.05, 0.02), (0.085, 0.09), (0.11, 0.17), (0.20, 0.22), (0.20, 0.26), (0.0, 0.26)], 0.16, (x, 1.50, 0.20), mah, bevel=0.012, rot=(0, -90, 0), name="Corbel")
        k.cyl(0.035, 0.035, 0.17, (x, 1.585, 0.325), wal, segs=10, rot=(0, 0, 90), name="CorbelScroll")
    # frieze with carved centre tablet and paterae
    k.box((2.10, 0.26, 0.12), (0.0, 1.63, 0.14), mah, bevel=0.012, name="Frieze")
    k.box((0.62, 0.17, 0.03), (0.0, 1.63, 0.21), wal, bevel=0.02, segs=1, name="FriezeTablet")
    k.extrude([(0.0, 0.065), (0.02, 0.022), (0.065, 0.022), (0.03, -0.008), (0.042, -0.055), (0.0, -0.028), (-0.042, -0.055), (-0.03, -0.008), (-0.065, 0.022), (-0.02, 0.022)], 0.014, (0.0, 1.63, 0.232), M("Gilt"), bevel=0.003, name="TabletStar")
    for sx in (-1, 1):
        k.lathe([(0.0, 0.0), (0.06, 0.0), (0.065, 0.008), (0.04, 0.014), (0.03, 0.024), (0.012, 0.03), (0.0, 0.03)], (sx * 0.62, 1.63, 0.20), wal, segs=12, rot=(90, 0, 0), name="Patera")
    # stepped mantel shelf
    k.box((2.36, 0.045, 0.30), (0.0, 1.785, 0.20), mah, bevel=0.012, name="MantelBed")
    k.box((2.50, 0.06, 0.38), (0.0, 1.835, 0.23), mah, bevel=0.018, name="MantelShelf")
    # iron fire basket on cabriole dogs, with split logs on an ember bed
    for i in range(7):
        x = -0.36 + 0.12 * i
        k.tube([(x, 0.34, 0.14), (x, 0.20, 0.16), (x, 0.17, 0.02), (x, 0.17, -0.12)], 0.011, iron, segs=5, name="GrateBar")
    k.tube([(-0.40, 0.34, 0.14), (0.40, 0.34, 0.14)], 0.014, iron, segs=5, name="GrateRail")
    k.tube([(-0.40, 0.17, -0.12), (0.40, 0.17, -0.12)], 0.012, iron, segs=5, name="GrateRailBack")
    for sx in (-1, 1):
        k.tube([(sx * 0.40, 0.12, 0.26), (sx * 0.40, 0.17, 0.16), (sx * 0.40, 0.17, -0.12)], 0.014, iron, segs=5, name="FireDog")
        k.lathe([(0.0, 0.0), (0.03, 0.0), (0.016, 0.05), (0.012, 0.30), (0.03, 0.34), (0.035, 0.38), (0.022, 0.42), (0.0, 0.44)], (sx * 0.40, 0.12, 0.27), brass, segs=10, name="AndironFinial")
    k.box((0.72, 0.05, 0.24), (0.0, 0.195, 0.01), M("Ember"), bevel=0.015, segs=1, name="EmberBed")
    logs = [(-0.10, 0.27, 0.03, 0.66, 0.062, 8, 0), (0.12, 0.29, -0.03, 0.60, 0.056, -11, 0), (0.0, 0.37, 0.0, 0.52, 0.05, 4, 12)]
    for (x, y, z, ln, r, ry, rz) in logs:
        k.cyl(r, r * 0.9, ln, (x, y, z), M("Bark"), segs=9, rot=(0, ry, 90 + rz), name="Log")
    # brass fender and a stand of fire irons
    k.tube([(-0.72, 0.09, 0.30), (-0.72, 0.09, 0.62), (0.72, 0.09, 0.62), (0.72, 0.09, 0.30)], 0.014, brass, segs=6, name="FenderRail")
    for x, z in [(-0.72, 0.62), (0.72, 0.62), (0.0, 0.62), (-0.36, 0.62), (0.36, 0.62)]:
        k.cyl(0.010, 0.010, 0.08, (x, 0.045, z), brass, segs=6, name="FenderPost")
    k.lathe([(0.0, 0.0), (0.09, 0.0), (0.09, 0.02), (0.016, 0.035), (0.012, 0.70), (0.03, 0.72), (0.0, 0.74)], (1.12, 0.07, 0.42), brass, segs=10, name="IronsStand")
    k.cyl(0.006, 0.006, 0.62, (1.07, 0.40, 0.44), iron, segs=5, rot=(0, 0, 5), name="Poker")
    k.cyl(0.006, 0.006, 0.60, (1.17, 0.39, 0.44), iron, segs=5, rot=(0, 0, -5), name="Shovel")
    k.box((0.07, 0.10, 0.012), (1.20, 0.13, 0.44), iron, bevel=0.003, rot=(0, 0, -5), name="ShovelPan")
    # mantel clock in an arched walnut case, flanked by candlesticks
    k.extrude(round_arch(0.13, 0.20, 10, 0.0), 0.12, (0.0, 1.865, 0.18), wal, bevel=0.012, name="MantelClockCase")
    k.box((0.34, 0.03, 0.15), (0.0, 1.88, 0.18), mah, bevel=0.008, name="MantelClockPlinth")
    k.lathe([(0.0, 0.0), (0.085, 0.0), (0.092, 0.006), (0.085, 0.012), (0.0, 0.012)], (0.0, 2.075, 0.24), brass, segs=18, rot=(90, 0, 0), name="MantelClockBezel")
    k.cyl(0.078, 0.078, 0.004, (0.0, 2.075, 0.2535), M("ClockFace"), segs=18, rot=(90, 0, 0), name="MantelClockFace")
    k.box((0.006, 0.055, 0.003), (0.0, 2.098, 0.258), iron, bevel=0.0, name="HandHour")
    k.box((0.005, 0.07, 0.003), (0.024, 2.092, 0.258), iron, bevel=0.0, rot=(0, 0, -50), name="HandMinute")
    for sx in (-1, 1):
        candlestick(k, sx * 0.86, 1.865, 0.20, h=0.24)
    book_stack(k, -0.48, 1.865, 0.20, count=3, seed=9, w=0.22, d=0.16)
    k.lathe([(0.0, 0.0), (0.05, 0.0), (0.07, 0.04), (0.085, 0.12), (0.05, 0.20), (0.035, 0.22), (0.045, 0.25), (0.0, 0.25)], (0.50, 1.865, 0.20), M("China"), segs=14, name="GingerJar")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_desk(out_path):
    """Carved pedestal oak desk with swivel chair behind it and an emerald banker's lamp.
    Footprint 1.9 x 1.50 (desk z -0.45..0.45; chair behind to z -1.05)."""
    k = Kit()
    k.uv_scale = 2.5
    oak = M("Oak")
    wal = M("Walnut")
    brass = M("Brass")
    # top with moulded edge and tooled green leather writing surface
    k.box((1.90, 0.045, 0.90), (0.0, 0.775, 0.0), oak, bevel=0.016, name="DeskTop")
    k.box((1.84, 0.03, 0.86), (0.0, 0.74, 0.0), wal, bevel=0.012, name="DeskTopMould")
    k.box((1.56, 0.006, 0.62), (0.0, 0.80, 0.02), M("LeatherGreen"), bevel=0.002, name="LeatherInset")
    k.box((1.60, 0.004, 0.66), (0.0, 0.7985, 0.02), M("Gilt"), bevel=0.0, name="LeatherGiltLine")
    # two pedestals of three drawers on plinths, and a frieze drawer over the kneehole
    for sx in (-1, 1):
        x = sx * 0.63
        k.box((0.56, 0.62, 0.80), (x, 0.415, 0.0), oak, bevel=0.012, name="Pedestal")
        k.box((0.60, 0.10, 0.84), (x, 0.05, 0.0), wal, bevel=0.016, name="PedestalPlinth")
        for di, (dy, dh) in enumerate([(0.62, 0.15), (0.445, 0.17), (0.235, 0.22)]):
            drawer_front(k, 0.48, dh, (x, dy, 0.405), oak, pull="bail", name="Drawer%d" % di)
        raised_panel(k, 0.62, 0.50, (sx * 0.915, 0.41, 0.0), oak, wal, name="SidePanel")
        for cz in (-1, 1):
            k.box((0.05, 0.62, 0.05), (x + sx * 0.265, 0.415, cz * 0.385), wal, bevel=0.012, name="PedestalPost")
    # (side panels were built facing +z; they are decorative end grain here, kept thin)
    drawer_front(k, 0.62, 0.11, (0.0, 0.675, 0.405), oak, pull="knob", name="FriezeDrawer")
    k.box((0.70, 0.52, 0.03), (0.0, 0.42, -0.36), oak, bevel=0.008, name="ModestyPanel")
    raised_panel(k, 0.56, 0.40, (0.0, 0.42, -0.34), oak, wal, name="ModestyField")
    # on the desk: blotter, open casebook, inkwell and pens, letter tray, books, lamp
    k.box((0.62, 0.008, 0.42), (-0.05, 0.807, 0.10), M("VelvetGreen"), bevel=0.003, name="Blotter")
    for sx in (-1, 1):
        k.box((0.045, 0.012, 0.42), (-0.05 + sx * 0.29, 0.812, 0.10), M("LeatherBrown"), bevel=0.003, name="BlotterEdge")
    open_book(k, -0.05, 0.812, 0.10, w=0.44, d=0.30, cover="BookCalf")
    k.box((0.10, 0.02, 0.10), (0.42, 0.81, 0.22), wal, bevel=0.006, name="InkStand")
    k.lathe([(0.0, 0.0), (0.028, 0.0), (0.032, 0.03), (0.02, 0.045), (0.022, 0.05), (0.0, 0.05)], (0.42, 0.82, 0.22), M("Bakelite"), segs=10, name="Inkwell")
    k.cyl(0.004, 0.002, 0.20, (0.45, 0.90, 0.20), M("Ivory"), segs=5, rot=(20, 0, -26), name="DipPen")
    k.box((0.30, 0.05, 0.22), (-0.66, 0.825, 0.18), wal, bevel=0.008, name="LetterTray")
    k.box((0.27, 0.02, 0.19), (-0.66, 0.855, 0.18), M("Paper"), bevel=0.003, rot=(0, 4, 0), name="Letters")
    book_stack(k, -0.62, 0.80, -0.22, count=4, seed=3, w=0.26, d=0.19)
    k.box((0.20, 0.004, 0.13), (0.26, 0.803, -0.20), M("Paper"), bevel=0.0, rot=(0, -14, 0), name="Telegram")
    k.lathe([(0.0, 0.0), (0.035, 0.0), (0.04, 0.02), (0.0, 0.06)], (0.20, 0.80, 0.30), M("Glass"), segs=10, name="Paperweight")
    banker_lamp(k, 0.66, 0.80, -0.16, scale=1.15)
    # walnut swivel chair behind the desk, turned a little
    cz = -0.80
    k.lathe([(0.0, 0.46), (0.24, 0.46), (0.25, 0.48), (0.25, 0.50), (0.22, 0.52), (0.0, 0.515)], (0.05, 0.0, cz), M("LeatherBrown"), segs=18, name="ChairSeat")
    k.lathe([(0.0, 0.10), (0.035, 0.10), (0.03, 0.30), (0.05, 0.40), (0.06, 0.46), (0.0, 0.46)], (0.05, 0.0, cz), wal, segs=10, name="ChairColumn")
    for i in range(4):
        a = math.tau * i / 4 + 0.6
        dx, dz = math.cos(a), math.sin(a)
        k.tube([(0.05 + dx * 0.03, 0.16, cz + dz * 0.03), (0.05 + dx * 0.18, 0.11, cz + dz * 0.18), (0.05 + dx * 0.28, 0.06, cz + dz * 0.28)], 0.022, wal, segs=6, name="ChairFoot")
        k.sphere(0.028, (0.05 + dx * 0.28, 0.03, cz + dz * 0.28), M("Brass"), segs=8, rings=5, name="Caster")
    rail = [(0.05 + math.cos(a) * 0.25, 0.86, cz + math.sin(a) * 0.25) for a in [math.radians(200 + 140 * i / 8) for i in range(9)]]
    k.tube(rail, 0.026, wal, segs=6, name="ChairBackRail")
    for i in (0, 2, 4, 6, 8):
        p = rail[i]
        k.cyl(0.011, 0.014, 0.36, (p[0], 0.68, p[2]), wal, segs=6, name="ChairSpindle")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_grandfather_clock(out_path):
    """Longcase clock with swan-neck pediment, brass finials and a swinging pendulum (Rig_Pendulum).
    Footprint 0.62 x 0.36 (z -0.18..0.18); 2.75 tall."""
    k = Kit()
    k.uv_scale = 2.5
    mah = M("Mahogany")
    wal = M("Walnut")
    brass = M("Brass")
    # plinth with bracket feet and a fielded panel
    k.box((0.62, 0.10, 0.36), (0.0, 0.05, 0.0), wal, bevel=0.018, name="Feet")
    k.box((0.56, 0.52, 0.32), (0.0, 0.36, 0.0), mah, bevel=0.012, name="Plinth")
    raised_panel(k, 0.40, 0.36, (0.0, 0.36, 0.165), mah, wal, name="PlinthPanel")
    k.box((0.60, 0.05, 0.35), (0.0, 0.645, 0.0), wal, bevel=0.014, name="PlinthMould")
    # trunk: open frame so the pendulum shows behind a glazed door
    for sx in (-1, 1):
        k.box((0.07, 1.10, 0.26), (sx * 0.195, 1.22, 0.0), mah, bevel=0.010, name="TrunkSide")
        k.cyl(0.022, 0.022, 1.06, (sx * 0.225, 1.22, 0.135), wal, segs=8, name="TrunkQuarterColumn")
    k.box((0.46, 1.10, 0.03), (0.0, 1.22, -0.115), M("Soot"), bevel=0.0, name="TrunkBack")
    k.extrude(arch_band(0.125, 0.86, 0.045, 8, 0.0, 0.62), 0.03, (0.0, 0.70, 0.13), mah, bevel=0.006, name="TrunkDoorFrame")
    k.box((0.34, 0.045, 0.03), (0.0, 0.70, 0.13), mah, bevel=0.006, name="TrunkDoorSill")
    k.box((0.54, 0.05, 0.31), (0.0, 1.795, 0.0), wal, bevel=0.014, name="TrunkCollar")
    # hood with turned columns, glazed dial door and swan-neck pediment
    k.box((0.58, 0.56, 0.30), (0.0, 2.10, -0.01), mah, bevel=0.010, name="Hood")
    for sx in (-1, 1):
        k.lathe([(0.0, 0.0), (0.028, 0.0), (0.028, 0.03), (0.018, 0.05), (0.020, 0.45), (0.028, 0.47), (0.028, 0.50), (0.0, 0.50)], (sx * 0.265, 1.85, 0.155), wal, segs=10, name="HoodColumn")
        k.lathe([(0.0, 0.0), (0.03, 0.0), (0.03, 0.02), (0.0, 0.02)], (sx * 0.265, 1.84, 0.155), brass, segs=10, name="ColumnBase")
        k.lathe([(0.0, 0.0), (0.03, 0.0), (0.03, 0.02), (0.0, 0.02)], (sx * 0.265, 2.34, 0.155), brass, segs=10, name="ColumnCap")
    k.box((0.66, 0.06, 0.36), (0.0, 2.41, 0.0), wal, bevel=0.016, name="HoodCornice")
    swan = [(0.0, 0.0), (0.30, 0.0), (0.30, 0.07), (0.25, 0.12), (0.17, 0.20), (0.10, 0.25), (0.06, 0.23), (0.07, 0.17), (0.04, 0.12), (0.0, 0.10)]
    k.extrude(swan, 0.06, (0.0, 2.44, 0.13), mah, bevel=0.008, name="SwanNeckR")
    k.extrude([(-x, y) for (x, y) in reversed(swan)], 0.06, (0.0, 2.44, 0.13), mah, bevel=0.008, name="SwanNeckL")
    for sx in (-1, 1):
        k.lathe([(0.0, 0.0), (0.035, 0.0), (0.04, 0.006), (0.02, 0.014), (0.0, 0.016)], (sx * 0.085, 2.665, 0.165), brass, segs=10, rot=(90, 0, 0), name="SwanRosette")
    for fx, fy in [(-0.27, 2.51), (0.27, 2.51), (0.0, 2.56)]:
        k.box((0.06, 0.05, 0.06), (fx, fy, 0.12), wal, bevel=0.008, name="FinialBlock")
        k.lathe([(0.0, 0.0), (0.02, 0.0), (0.012, 0.02), (0.032, 0.06), (0.026, 0.09), (0.008, 0.12), (0.012, 0.135), (0.0, 0.16)], (fx, fy + 0.025, 0.12), brass, segs=10, name="Finial")
    # brass dial with silvered chapter ring, hands and arch moon disc
    k.extrude(round_arch(0.20, 0.20, 10, 0.0), 0.012, (0.0, 1.88, 0.145), brass, bevel=0.003, name="DialPlate")
    k.cyl(0.165, 0.165, 0.004, (0.0, 2.08, 0.154), M("ClockFace"), segs=24, rot=(90, 0, 0), name="ChapterRing")
    k.cyl(0.07, 0.07, 0.004, (0.0, 2.275, 0.154), M("Silver"), segs=14, rot=(90, 0, 0), name="MoonDisc")
    k.box((0.010, 0.10, 0.004), (0.0, 2.125, 0.160), M("Iron"), bevel=0.0, name="HandHour")
    k.box((0.007, 0.145, 0.004), (0.045, 2.115, 0.162), M("Iron"), bevel=0.0, rot=(0, 0, -52), name="HandMinute")
    k.cyl(0.012, 0.012, 0.008, (0.0, 2.08, 0.164), brass, segs=8, rot=(90, 0, 0), name="HandBoss")
    k.extrude(arch_band(0.20, 0.20, 0.03, 10, 0.0, 0.5), 0.02, (0.0, 1.86, 0.165), wal, bevel=0.005, name="DialDoorFrame")
    k.box((0.46, 0.03, 0.02), (0.0, 1.86, 0.165), wal, bevel=0.005, name="DialDoorSill")
    # weights on chains, and the pendulum on its own pivot so Godot can swing it
    for sx in (-1, 1):
        k.cyl(0.028, 0.028, 0.22, (sx * 0.075, 1.10 + sx * 0.12, -0.04), brass, segs=10, bevel=0.006, name="Weight")
        k.cyl(0.003, 0.003, 0.56 - sx * 0.12, (sx * 0.075, 1.49 + sx * 0.06, -0.04), brass, segs=4, name="WeightChain")
    k.group("Rig_Pendulum", (0.0, 1.76, 0.02))
    k.cyl(0.005, 0.005, 0.86, (0.0, 1.33, 0.02), brass, segs=5, name="PendulumRod")
    k.lathe([(0.0, 0.0), (0.085, 0.0), (0.09, 0.008), (0.07, 0.020), (0.0, 0.026)], (0.0, 0.88, 0.02), brass, segs=18, rot=(90, 0, 0), name="PendulumBob")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_globe(out_path):
    """Floor-standing terrestrial globe with brass meridian in a turned walnut cradle (Rig_Globe spins).
    Footprint 0.80 diameter; 1.25 tall."""
    k = Kit()
    k.uv_scale = 3.0
    wal = M("Walnut")
    brass = M("Brass")
    for i in range(3):
        a = math.tau * i / 3 + math.pi / 2
        dx, dz = math.cos(a), math.sin(a)
        turned_leg(k, dx * 0.27, dz * 0.27, 0.74, wal, top_r=0.034)
        k.tube([(dx * 0.27, 0.22, dz * 0.27), (dx * 0.03, 0.26, dz * 0.03)], 0.016, wal, segs=6, name="Stretcher")
    k.lathe([(0.0, 0.22), (0.05, 0.22), (0.05, 0.25), (0.03, 0.27), (0.03, 0.30), (0.0, 0.30)], (0, 0, 0), wal, segs=12, name="StretcherBoss")
    # horizon ring with brass graduated inlay
    k.lathe([(0.305, 0.74), (0.40, 0.74), (0.405, 0.75), (0.405, 0.775), (0.40, 0.785), (0.305, 0.785)], (0, 0, 0), wal, segs=32, name="HorizonRing")
    k.lathe([(0.33, 0.786), (0.385, 0.786), (0.385, 0.789), (0.33, 0.789)], (0, 0, 0), brass, segs=32, name="HorizonScale")
    # full brass meridian tilted 23.5 degrees with the globe on its axis
    k.torus(0.292, 0.008, (0.0, 0.78, 0.0), brass, rot=(90, 0, 23.5), segs=36, tube=6, name="Meridian")
    k.group("Rig_Globe", (0.0, 0.78, 0.0))
    k.sphere(0.275, (0.0, 0.78, 0.0), M("GlobeMap"), segs=32, rings=18, rot=(0, 0, 23.5), name="Globe", polar_uv=True)
    k.group("Body")
    ax = math.radians(23.5)
    for sgn in (-1, 1):
        k.sphere(0.014, (-math.sin(ax) * 0.292 * sgn, 0.78 + math.cos(ax) * 0.292 * sgn, 0.0), brass, segs=8, rings=5, name="AxisPin")
    k.lathe([(0.0, 0.30), (0.02, 0.30), (0.02, 0.47), (0.04, 0.49), (0.0, 0.50)], (0, 0, 0), brass, segs=10, name="MeridianCradle")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_radio(out_path):
    """1931 cathedral shortwave receiver on a turned side table, with telegraph key and Lake's telegram.
    Footprint 1.20 x 0.66 (z -0.33..0.33); 1.42 tall."""
    k = Kit()
    k.uv_scale = 3.0
    wal = M("Walnut")
    mah = M("Mahogany")
    brass = M("Brass")
    bak = M("Bakelite")
    # side table with a lower shelf
    k.box((1.20, 0.05, 0.66), (0.0, 0.775, 0.0), mah, bevel=0.016, name="TableTop")
    k.box((1.10, 0.09, 0.56), (0.0, 0.71, 0.0), wal, bevel=0.01, name="TableApron")
    k.box((1.02, 0.035, 0.50), (0.0, 0.24, 0.0), mah, bevel=0.012, name="TableShelf")
    for sx in (-1, 1):
        for sz in (-1, 1):
            turned_leg(k, sx * 0.52, sz * 0.26, 0.69, wal, top_r=0.032)
    book_stack(k, -0.20, 0.258, 0.0, count=3, seed=6, w=0.30, d=0.22)
    k.box((0.26, 0.16, 0.18), (0.26, 0.337, 0.0), M("Bakelite"), bevel=0.02, name="DryCellBattery")
    for bx in (0.19, 0.33):
        k.cyl(0.012, 0.012, 0.03, (bx, 0.43, 0.0), brass, segs=8, name="BatteryTerminal")
    # cathedral cabinet: pointed-arch shell, veneered front and stepped base
    rx = -0.22
    k.box((0.50, 0.06, 0.30), (rx, 0.83, -0.02), wal, bevel=0.014, name="RadioBase")
    k.extrude(gothic_arch(0.22, 0.24, 10, 0.0, 0.72), 0.26, (rx, 0.86, -0.02), mah, bevel=0.014, name="RadioShell")
    k.extrude(arch_band(0.185, 0.235, 0.022, 10, 0.0, 0.72), 0.02, (rx, 0.875, 0.118), wal, bevel=0.005, name="RadioFaceMould")
    # speaker grille: cloth behind fretwork
    k.extrude(gothic_arch(0.115, 0.07, 8, 0.0, 0.74), 0.008, (rx, 1.075, 0.114), M("RadioCloth"), bevel=0.0, name="GrilleCloth")
    for fx in (-0.058, 0.0, 0.058):
        k.box((0.010, 0.17 if fx == 0.0 else 0.12, 0.008), (rx + fx, 1.075 + (0.085 if fx == 0.0 else 0.06), 0.122), wal, bevel=0.003, name="Fret")
    k.extrude(arch_band(0.115, 0.07, 0.014, 8, 0.0, 0.74), 0.012, (rx, 1.075, 0.122), wal, bevel=0.003, name="GrilleFrame")
    # glowing dial window with brass bezel, and three knobs
    k.cyl(0.050, 0.050, 0.006, (rx, 0.985, 0.118), M("DialGlow"), segs=18, rot=(90, 0, 0), name="RadioDial")
    k.torus(0.053, 0.007, (rx, 0.985, 0.121), brass, rot=(90, 0, 0), segs=20, tube=6, name="DialBezel")
    k.box((0.004, 0.04, 0.003), (rx + 0.012, 0.992, 0.124), M("Iron"), bevel=0.0, rot=(0, 0, -30), name="DialNeedle")
    for kx in (-0.115, 0.0, 0.115):
        k.lathe([(0.0, 0.0), (0.020, 0.0), (0.022, 0.006), (0.016, 0.018), (0.0, 0.02)], (rx + kx, 0.905, 0.118), bak, segs=10, rot=(90, 0, 0), name="RadioKnob")
    # glowing vacuum tube visible through the rear louvre, aerial lead
    k.lathe([(0.0, 0.0), (0.018, 0.0), (0.022, 0.03), (0.018, 0.07), (0.0, 0.085)], (rx + 0.30, 0.80, -0.14), M("TubeGlow"), segs=10, name="VacuumTube")
    k.cyl(0.024, 0.024, 0.02, (rx + 0.30, 0.80, -0.14), bak, segs=10, name="TubeSocket")
    k.tube([(rx + 0.20, 1.10, -0.14), (rx + 0.26, 1.32, -0.20), (rx + 0.30, 1.42, -0.24)], 0.004, brass, segs=4, name="AerialLead")
    # telegraph key on a walnut board, headphones and the telegram
    kx = 0.34
    k.box((0.20, 0.022, 0.11), (kx, 0.811, 0.12), wal, bevel=0.006, name="KeyBoard")
    k.box((0.15, 0.010, 0.016), (kx + 0.005, 0.852, 0.12), brass, bevel=0.003, rot=(0, 0, 4), name="KeyLever")
    k.cyl(0.010, 0.010, 0.03, (kx - 0.03, 0.835, 0.12), brass, segs=8, name="KeyPivot")
    k.lathe([(0.0, 0.0), (0.018, 0.0), (0.020, 0.008), (0.012, 0.012), (0.0, 0.013)], (kx + 0.075, 0.862, 0.12), bak, segs=10, name="KeyKnob")
    k.box((0.26, 0.004, 0.19), (0.30, 0.802, -0.12), M("Paper"), bevel=0.0, rot=(0, -9, 0), name="LakeTelegram")
    k.box((0.24, 0.004, 0.17), (0.33, 0.806, -0.10), M("Paper"), bevel=0.0, rot=(0, 6, 0), name="TelegramCarbon")
    k.torus(0.075, 0.006, (0.06, 0.86, 0.20), M("Iron"), rot=(0, 0, 90), segs=16, tube=5, arc=180.0, name="HeadphoneBand")
    for sz in (-1, 1):
        k.cyl(0.035, 0.035, 0.022, (0.06, 0.825, 0.20 + sz * 0.075), bak, segs=12, rot=(90, 0, 0), name="HeadphoneCup")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_vitrine(out_path):
    """Built-in glazed curio vitrine with velvet-lined shelves of relics.
    Footprint 1.70 x 0.56 (z -0.28..0.28); 2.45 tall."""
    k = Kit()
    k.uv_scale = 2.5
    mah = M("Mahogany")
    wal = M("Walnut")
    brass = M("Brass")
    k.box((1.70, 0.12, 0.56), (0.0, 0.06, 0.0), wal, bevel=0.018, name="Plinth")
    k.box((1.62, 0.66, 0.52), (0.0, 0.45, 0.0), mah, bevel=0.012, name="BaseCupboard")
    for sx in (-1, 1):
        raised_panel(k, 0.70, 0.52, (sx * 0.38, 0.45, 0.265), mah, wal, name="CupboardDoor")
        k.sphere(0.018, (sx * 0.06, 0.47, 0.285), brass, segs=8, rings=5, name="DoorKnob")
    k.box((1.68, 0.05, 0.56), (0.0, 0.805, 0.0), wal, bevel=0.016, name="WaistMould")
    # glazed upper case: back, sides, shelves, brass-framed doors
    k.box((1.56, 1.36, 0.03), (0.0, 1.51, -0.24), M("VelvetGreen"), bevel=0.0, name="VelvetBack")
    for sx in (-1, 1):
        k.box((0.06, 1.36, 0.50), (sx * 0.78, 1.51, 0.0), mah, bevel=0.010, name="CaseSide")
    k.box((1.62, 0.05, 0.50), (0.0, 2.215, 0.0), mah, bevel=0.010, name="CaseTop")
    for sy in (1.27, 1.72):
        k.box((1.50, 0.022, 0.42), (0.0, sy, -0.02), M("Glass"), bevel=0.0, name="GlassShelf")
        k.box((1.50, 0.012, 0.012), (0.0, sy, 0.19), brass, bevel=0.0, name="ShelfEdge")
    for sx in (-1, 0, 1):
        k.box((0.035, 1.36, 0.035), (sx * 0.765, 1.51, 0.24), brass if sx == 0 else mah, bevel=0.008, name="DoorStile")
    for sy in (0.845, 2.175):
        k.box((1.50, 0.035, 0.035), (0.0, sy, 0.24), mah, bevel=0.008, name="DoorRail")
    for sx in (-1, 1):
        k.box((0.012, 1.30, 0.012), (sx * 0.385, 1.51, 0.245), brass, bevel=0.0, name="Muntin")
        k.box((0.72, 1.30, 0.006), (sx * 0.385, 1.51, 0.238), M("Glass"), bevel=0.0, name="DoorGlass")
    top = cornice(k, 1.66, 2.24, -0.28, 0.56, wal, steps=3, name="Cornice", dentil_material=mah)
    k.extrude([(-0.34, 0.0), (0.34, 0.0), (0.22, 0.10), (0.0, 0.16), (-0.22, 0.10)], 0.05, (0.0, top, 0.20), mah, bevel=0.010, name="Cresting")
    # relics: brass astrolabe, soapstone star, specimen jar, wax-sealed scroll, folio, fossil, compass
    k.torus(0.085, 0.008, (-0.48, 0.955, 0.02), brass, rot=(90, 0, 0), segs=20, tube=6, name="AstrolabeRing")
    k.torus(0.060, 0.006, (-0.48, 0.955, 0.02), brass, rot=(90, 40, 0), segs=18, tube=5, name="AstrolabeRete")
    k.lathe([(0.0, 0.0), (0.05, 0.0), (0.045, 0.012), (0.010, 0.02), (0.008, 0.03), (0.0, 0.03)], (-0.48, 0.83, 0.02), brass, segs=10, name="AstrolabeFoot")
    star = []
    for i in range(10):
        a = math.pi / 2 + math.tau * i / 10
        r = 0.115 if i % 2 == 0 else 0.048
        star.append((math.cos(a) * r, math.sin(a) * r))
    k.extrude(star, 0.045, (0.02, 0.975, 0.0), M("Soapstone"), bevel=0.010, rot=(-12, 0, 0), name="SoapstoneStar")
    k.box((0.16, 0.02, 0.10), (0.02, 0.84, 0.0), wal, bevel=0.005, name="StarStand")
    k.lathe([(0.0, 0.0), (0.06, 0.0), (0.065, 0.02), (0.065, 0.17), (0.04, 0.20), (0.04, 0.225), (0.0, 0.225)], (0.50, 0.83, 0.02), M("Glass"), segs=14, name="SpecimenJar")
    k.sphere(0.04, (0.50, 0.90, 0.02), M("Soapstone"), scale=(0.8, 1.2, 0.8), segs=10, rings=6, name="Specimen")
    k.cyl(0.045, 0.045, 0.02, (0.50, 1.065, 0.02), M("Bakelite"), segs=12, name="JarLid")
    k.cyl(0.03, 0.03, 0.34, (-0.42, 1.31, 0.0), M("Paper"), segs=10, rot=(0, 12, 90), name="Scroll")
    k.sphere(0.022, (-0.42, 1.325, 0.035), M("LeatherOxblood"), scale=(1, 0.6, 1), segs=8, rings=5, name="WaxSeal")
    open_book(k, 0.14, 1.281, 0.0, w=0.36, d=0.24, cover="BookBlack")
    k.sphere(0.07, (0.52, 1.34, 0.0), M("Stone"), scale=(1.1, 0.75, 0.9), segs=12, rings=8, name="Ammonite")
    k.torus(0.04, 0.02, (0.52, 1.345, 0.045), M("StoneDark"), rot=(90, 0, 0), segs=14, tube=6, name="AmmoniteWhorl")
    k.lathe([(0.0, 0.0), (0.06, 0.0), (0.065, 0.01), (0.065, 0.035), (0.0, 0.035)], (-0.46, 1.731, 0.02), brass, segs=16, name="CompassCase")
    k.cyl(0.055, 0.055, 0.004, (-0.46, 1.768, 0.02), M("ClockFace"), segs=16, name="CompassCard")
    k.lathe([(0.0, 0.0), (0.05, 0.0), (0.035, 0.03), (0.07, 0.09), (0.05, 0.17), (0.02, 0.20), (0.03, 0.22), (0.0, 0.22)], (0.04, 1.731, 0.0), M("China"), segs=14, name="CanopicVase")
    book_stack(k, 0.50, 1.731, 0.0, count=3, seed=12, w=0.22, d=0.16)
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_crate(out_path):
    """Iron-strapped Ross Island specimen crate with a faintly glowing lid seam.
    Footprint 1.20 x 0.86 (z -0.43..0.43); 1.05 tall."""
    k = Kit()
    k.uv_scale = 2.0
    wood = M("CrateWood")
    iron = M("Iron")
    # body of horizontal slats with gaps, lid of planks, glowing seam between
    for i in range(4):
        k.box((1.12, 0.165, 0.80), (0.0, 0.10 + i * 0.18, 0.0), wood, bevel=0.010, name="Slat")
    k.box((1.08, 0.025, 0.76), (0.0, 0.775, 0.0), M("CrateSeam"), bevel=0.0, name="GlowSeam")
    for i in range(3):
        k.box((1.18, 0.12, 0.275), (0.0, 0.85, -0.285 + i * 0.285), wood, bevel=0.010, name="LidPlank")
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box((0.09, 0.78, 0.09), (sx * 0.555, 0.39, sz * 0.395), M("Walnut"), bevel=0.010, name="CornerBatten")
        k.box((0.012, 0.80, 0.86), (sx * 0.34, 0.40, 0.0), iron, bevel=0.0, name="IronStrap")
        k.box((0.05, 0.012, 0.88), (sx * 0.34, 0.915, 0.0), iron, bevel=0.003, name="LidStrap")
        for bz in (-0.36, 0.0, 0.36):
            k.sphere(0.012, (sx * 0.34, 0.925, bz), iron, segs=6, rings=4, name="Rivet")
    k.box((0.11, 0.20, 0.02), (0.0, 0.76, 0.412), M("Brass"), bevel=0.005, name="Hasp")
    k.box((0.085, 0.085, 0.035), (0.0, 0.63, 0.425), M("Brass"), bevel=0.012, name="PadlockBody")
    k.torus(0.03, 0.007, (0.0, 0.685, 0.425), iron, rot=(90, 0, 0), segs=12, tube=5, arc=180.0, name="PadlockShackle")
    k.box((0.44, 0.20, 0.004), (-0.26, 0.40, 0.403), M("Paper"), bevel=0.0, rot=(0, 0, -3), name="ShippingLabel")
    for i in range(4):
        k.torus(0.15 - i * 0.012, 0.022, (0.24, 0.935 + i * 0.03, 0.04), M("Rope"), segs=18, tube=6, name="RopeCoil")
    k.cyl(0.007, 0.005, 0.44, (-0.34, 0.95, 0.10), iron, segs=5, rot=(0, 30, 86), name="CrowBar")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_door(out_path):
    """Carved six-panel mahogany door in a moulded architrave with a leaded fanlight and brass sign plate.
    Footprint 2.10 x 0.30 (z -0.15..0.15); 3.62 tall."""
    k = Kit()
    k.uv_scale = 2.0
    mah = M("Mahogany")
    wal = M("Walnut")
    brass = M("Brass")
    # architrave: plinth blocks, reeded jambs, corner blocks and entablature
    for sx in (-1, 1):
        x = sx * 0.92
        k.box((0.26, 0.26, 0.20), (x, 0.13, 0.03), wal, bevel=0.016, name="PlinthBlock")
        k.box((0.22, 2.94, 0.16), (x, 1.73, 0.02), mah, bevel=0.012, name="Jamb")
        for fi in (-1, 0, 1):
            k.cyl(0.016, 0.016, 2.80, (x + fi * 0.055, 1.73, 0.10), wal, segs=8, name="Reed")
        k.box((0.26, 0.26, 0.20), (x, 3.07, 0.03), wal, bevel=0.016, name="CornerBlock")
        k.lathe([(0.0, 0.0), (0.085, 0.0), (0.09, 0.01), (0.05, 0.02), (0.035, 0.035), (0.0, 0.04)], (x, 3.07, 0.13), mah, segs=14, rot=(90, 0, 0), name="CornerRosette")
    k.box((1.62, 0.20, 0.16), (0.0, 3.07, 0.02), mah, bevel=0.012, name="HeadCasing")
    top = cornice(k, 2.06, 3.20, -0.15, 0.30, wal, steps=3, name="Entablature", dentil_material=mah)
    k.extrude([(-0.70, 0.0), (0.70, 0.0), (0.0, 0.30)], 0.08, (0.0, top, 0.08), mah, bevel=0.012, name="Pediment")
    # fanlight over the transom: leaded glass behind radiating iron cames
    k.box((1.62, 0.07, 0.14), (0.0, 2.455, 0.0), wal, bevel=0.012, name="Transom")
    k.box((1.62, 0.48, 0.02), (0.0, 2.73, -0.04), M("LeadedGlass"), bevel=0.0, name="FanlightGlass")
    for i in range(7):
        a = math.pi * (i + 0.5) / 7
        k.box((0.016, 0.62, 0.02), (math.cos(a) * 0.30, 2.50 + math.sin(a) * 0.30, -0.02), M("Iron"), bevel=0.0, rot=(0, 0, math.degrees(a) - 90), name="FanCame")
    k.torus(0.16, 0.012, (0.0, 2.50, -0.02), M("Iron"), rot=(90, 0, 0), segs=14, tube=5, arc=180.0, name="FanHub")
    # door leaf: stiles, rails and six fielded panels
    k.box((1.62, 2.42, 0.07), (0.0, 1.21, -0.03), mah, bevel=0.008, name="DoorLeaf")
    rows = [(2.06, 0.52), (1.34, 0.76), (0.52, 0.70)]
    for (py, ph) in rows:
        for sx in (-1, 1):
            raised_panel(k, 0.62, ph, (sx * 0.37, py, 0.012), mah, wal, depth=0.03, name="DoorPanel")
    k.box((0.07, 0.22, 0.012), (0.66, 1.18, 0.012), brass, bevel=0.004, name="Escutcheon")
    k.lathe([(0.0, 0.0), (0.014, 0.0), (0.014, 0.03), (0.036, 0.045), (0.04, 0.065), (0.025, 0.082), (0.0, 0.085)], (0.66, 1.21, 0.018), brass, segs=14, rot=(90, 0, 0), name="DoorKnob")
    for hy in (0.35, 1.25, 2.15):
        k.cyl(0.012, 0.012, 0.12, (-0.80, hy, 0.02), brass, segs=8, name="Hinge")
    k.box((0.80, 0.16, 0.014), (0.0, 0.14, 0.012), brass, bevel=0.004, name="KickPlate")
    # brass sign plate on the head casing (Godot letters the room name on it)
    k.box((1.20, 0.15, 0.014), (0.0, 3.07, 0.108), brass, bevel=0.005, name="SignPlate")
    for sx in (-1, 1):
        k.sphere(0.010, (sx * 0.56, 3.07, 0.118), M("Iron"), segs=6, rings=4, name="SignScrew")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def _bookcase(k, width, height, depth, shelves, seed, crown=True, base_h=0.16):
    mah = M("Mahogany")
    wal = M("Walnut")
    k.box((width, base_h, depth), (0.0, base_h * 0.5, 0.0), wal, bevel=0.016, name="Plinth")
    k.box((width - 0.06, height - base_h, 0.03), (0.0, base_h + (height - base_h) * 0.5, -depth * 0.5 + 0.03), wal, bevel=0.0, name="BackBoard")
    for sx in (-1, 1):
        k.box((0.07, height - base_h, depth - 0.04), (sx * (width * 0.5 - 0.045), base_h + (height - base_h) * 0.5, 0.0), mah, bevel=0.010, name="Upright")
        k.cyl(0.018, 0.018, height - base_h - 0.10, (sx * (width * 0.5 - 0.045), base_h + (height - base_h) * 0.5, depth * 0.5 - 0.02), wal, segs=8, name="UprightBead")
    inner_w = width - 0.20
    usable = height - base_h - 0.10
    pitch = usable / shelves
    for i in range(shelves + 1):
        y = base_h + pitch * i
        k.box((inner_w + 0.04, 0.035, depth - 0.07), (0.0, y, -0.005), mah, bevel=0.008, name="Shelf")
        if i < shelves:
            book_row(k, -inner_w * 0.5 + 0.01, inner_w * 0.5 - 0.01, y + 0.018, depth * 0.5 - 0.07, depth=depth - 0.14,
                     seed=seed * 31 + i, max_h=min(0.34, pitch - 0.07))
    if crown:
        cornice(k, width - 0.04, height - 0.02, -depth * 0.5, depth, wal, steps=3, name="Crown", dentil_material=mah)


def build_bookcase(out_path):
    """Floor-to-ceiling mahogany bookcase packed with leather volumes. Footprint 1.80 x 0.44; 4.50 tall."""
    k = Kit()
    k.uv_scale = 2.5
    _bookcase(k, 1.80, 4.36, 0.44, 9, seed=1)
    return k.finish(out_path)


def build_stack_lower(out_path):
    """Lower-tier library bookstack. Footprint 2.00 x 0.48; 2.72 tall (fits beneath the mezzanine)."""
    k = Kit()
    k.uv_scale = 2.5
    _bookcase(k, 2.00, 2.66, 0.48, 6, seed=5, crown=False)
    return k.finish(out_path)


def build_stack_upper(out_path):
    """Upper-tier library bookstack standing on the mezzanine. Footprint 2.00 x 0.40; 2.20 tall."""
    k = Kit()
    k.uv_scale = 2.5
    _bookcase(k, 2.00, 2.06, 0.40, 5, seed=9, base_h=0.08)
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_chandelier(out_path):
    """Six-arm brass chandelier with frosted glass shades, hanging from y = 0 down to -1.25."""
    k = Kit()
    k.uv_scale = 4.0
    brass = M("Brass")
    k.lathe([(0.0, 0.0), (0.09, 0.0), (0.10, -0.02), (0.05, -0.05), (0.0, -0.05)], (0, 0, 0), brass, segs=14, name="CeilingRose")
    k.cyl(0.010, 0.010, 0.55, (0.0, -0.32, 0.0), M("Iron"), segs=6, name="DropRod")
    k.lathe([(0.0, -0.58), (0.025, -0.58), (0.06, -0.66), (0.085, -0.78), (0.05, -0.88), (0.03, -0.98), (0.06, -1.04), (0.045, -1.10), (0.012, -1.16), (0.02, -1.20), (0.0, -1.24)], (0, 0, 0), brass, segs=16, name="Stem")
    for i in range(6):
        a = math.tau * i / 6
        dx, dz = math.cos(a), math.sin(a)
        arm = [(dx * 0.06, -0.92, dz * 0.06), (dx * 0.22, -1.02, dz * 0.22), (dx * 0.40, -1.00, dz * 0.40), (dx * 0.50, -0.92, dz * 0.50), (dx * 0.52, -0.84, dz * 0.52)]
        k.tube(arm, 0.011, brass, segs=6, name="Arm")
        k.lathe([(0.0, 0.0), (0.045, 0.0), (0.05, 0.008), (0.02, 0.02), (0.022, 0.04), (0.0, 0.04)], (dx * 0.52, -0.84, dz * 0.52), brass, segs=10, name="DripPan")
        k.lathe([(0.0, 0.0), (0.03, 0.0), (0.062, 0.05), (0.07, 0.10), (0.058, 0.15), (0.03, 0.17), (0.0, 0.175)], (dx * 0.52, -0.80, dz * 0.52), M("LampGlass"), segs=12, name="Shade")
    return k.finish(out_path)


def build_sconce(out_path):
    """Brass wall sconce with a frosted globe; back plate at z = 0, projecting 0.24 toward the camera."""
    k = Kit()
    k.uv_scale = 4.0
    brass = M("Brass")
    k.extrude([(-0.05, -0.16), (0.05, -0.16), (0.065, 0.0), (0.05, 0.14), (0.0, 0.20), (-0.05, 0.14), (-0.065, 0.0)], 0.02, (0.0, 0.0, 0.01), brass, bevel=0.005, name="BackPlate")
    k.tube([(0.0, -0.06, 0.02), (0.0, -0.10, 0.10), (0.0, -0.06, 0.18), (0.0, 0.02, 0.20)], 0.010, brass, segs=6, name="Arm")
    k.lathe([(0.0, 0.0), (0.05, 0.0), (0.055, 0.008), (0.025, 0.02), (0.0, 0.02)], (0.0, 0.02, 0.20), brass, segs=10, name="Gallery")
    k.lathe([(0.0, 0.0), (0.035, 0.0), (0.075, 0.06), (0.085, 0.12), (0.07, 0.18), (0.035, 0.21), (0.0, 0.215)], (0.0, 0.04, 0.20), M("LampGlass"), segs=14, name="Globe")
    return k.finish(out_path)
