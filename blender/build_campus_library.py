"""
Sculpted hero furniture for the Orne Memorial Library (prop_campus_*.glb).

Each prop faces +z (the camera), stands on y = 0 and is centred on x = 0.
"""

import math
import random

from campus_palette import M
from campus_shared import (banker_lamp, book_row, book_stack, bun_foot, candlestick, cornice, drawer_front,
                           open_book, raised_panel, turned_leg)
from northwing_kit import Kit, arch_band, gothic_arch


# ---------------------------------------------------------------------------
def build_alcove(out_path):
    """Arched Gothic reading alcove: clustered stone piers, moulded pointed arch, twin-lancet window
    tracery and a cushioned window seat. Footprint 3.30 x 0.70 (z -0.35..0.35); 4.75 tall.
    The window openings are left empty so Godot can put rain-streaked glass behind them."""
    k = Kit()
    k.uv_scale = 1.5
    stone = M("Stone")
    dark = M("StoneDark")
    oak = M("Oak")
    # clustered piers on moulded bases with carved capitals
    for sx in (-1, 1):
        x = sx * 1.42
        k.box((0.46, 0.30, 0.56), (x, 0.15, 0.0), dark, bevel=0.03, name="PierBase")
        k.box((0.30, 2.55, 0.40), (x, 1.575, -0.02), stone, bevel=0.02, name="PierCore")
        for (dx, dz) in [(-0.13, 0.17), (0.13, 0.17), (0.0, 0.22)]:
            k.cyl(0.055, 0.055, 2.50, (x + dx, 1.55, dz), stone, segs=10, name="PierShaft")
            k.lathe([(0.0, 0.0), (0.075, 0.0), (0.08, 0.03), (0.06, 0.05), (0.0, 0.05)], (x + dx, 0.30, dz), dark, segs=10, name="ShaftBase")
        k.box((0.50, 0.10, 0.58), (x, 2.90, 0.0), dark, bevel=0.03, name="Capital")
        k.box((0.42, 0.10, 0.52), (x, 2.80, 0.0), stone, bevel=0.04, segs=3, name="CapitalBell")
    # moulded pointed arch in three receding orders
    for i, (hw, th, zz, m) in enumerate([(1.22, 0.24, 0.20, stone), (1.10, 0.14, 0.10, dark), (1.00, 0.12, 0.0, stone)]):
        k.extrude(arch_band(hw, 0.0, th, 14, 0.0, 0.80), 0.16, (0.0, 2.95, zz), m, bevel=0.02, name="ArchOrder%d" % i)
    k.lathe([(0.0, 0.0), (0.11, 0.0), (0.13, 0.03), (0.08, 0.08), (0.0, 0.10)], (0.0, 4.60, 0.30), dark, segs=12, rot=(90, 0, 0), name="ArchBoss")
    # wall panel behind the arch with twin lancets and a quatrefoil above
    wall = [(-1.02, 0.95), (-1.02, 2.95)] + gothic_arch(1.00, 0.0, 14, 0.0, 0.80)[2:-2]
    wall = [(-1.00, 0.95)] + [(x, y + 2.95) for (x, y) in gothic_arch(1.00, 0.0, 14, 0.0, 0.80)[1:-1]] + [(1.00, 0.95)]
    for sx in (-1, 1):
        k.extrude(arch_band(0.34, 1.55, 0.085, 10, 0.0, 0.70), 0.14, (sx * 0.46, 1.02, -0.12), stone, bevel=0.015, name="LancetFrame")
        k.box((0.85, 0.10, 0.20), (sx * 0.46, 0.99, -0.10), dark, bevel=0.02, name="LancetSill")
    k.box((0.12, 2.10, 0.14), (0.0, 2.05, -0.12), stone, bevel=0.015, name="Mullion")
    k.torus(0.20, 0.045, (0.0, 3.62, -0.12), stone, rot=(90, 0, 0), segs=20, tube=8, name="Oculus")
    for i in range(4):
        a = math.tau * i / 4 + math.pi / 4
        k.torus(0.075, 0.022, (math.cos(a) * 0.085, 3.62 + math.sin(a) * 0.085, -0.12), dark, rot=(90, 0, 0), segs=12, tube=6, name="QuatrefoilLobe")
    # spandrel masonry closing the wall round the windows
    k.box((2.04, 0.92, 0.12), (0.0, 0.50, -0.14), dark, bevel=0.01, name="Dado")
    # oak window seat with fielded front, velvet cushion and a reader's lamp
    k.box((2.30, 0.46, 0.52), (0.0, 0.23, 0.08), oak, bevel=0.015, name="SeatBox")
    for sx in (-1, 0, 1):
        raised_panel(k, 0.66, 0.32, (sx * 0.74, 0.23, 0.345), oak, M("Walnut"), name="SeatPanel")
    k.box((2.20, 0.10, 0.46), (0.0, 0.51, 0.08), M("Velvet"), bevel=0.04, segs=3, name="SeatCushion")
    k.box((0.36, 0.34, 0.14), (-0.86, 0.72, -0.02), M("VelvetGreen"), bevel=0.05, segs=3, rot=(-18, 20, 0), name="Bolster")
    book_stack(k, 0.72, 0.56, 0.10, count=4, seed=21, w=0.26, d=0.19)
    open_book(k, 0.18, 0.56, 0.14, w=0.36, d=0.25, cover="BookNavy")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_cage_gate(out_path):
    """Wrought-iron Restricted Stacks cage: barred screen, scrollwork, spear finials and a locked gate
    under an arched sign bar. Footprint 3.40 x 0.16 (z -0.08..0.08); 3.35 tall."""
    k = Kit()
    k.uv_scale = 3.0
    iron = M("Iron")
    brass = M("Brass")
    w, h = 3.40, 2.60
    # frame posts with ball caps
    for x in (-1.70, -0.62, 0.62, 1.70):
        k.box((0.085, h + 0.20, 0.085), (x, (h + 0.20) * 0.5, 0.0), iron, bevel=0.012, name="Post")
        k.lathe([(0.0, 0.0), (0.06, 0.0), (0.05, 0.03), (0.03, 0.05), (0.055, 0.10), (0.03, 0.15), (0.0, 0.17)], (x, h + 0.20, 0.0), iron, segs=10, name="PostCap")
    for y in (0.16, 1.30, h):
        k.box((w, 0.05, 0.05), (0.0, y, 0.0), iron, bevel=0.008, name="Rail")
    # vertical bars with spear points above the top rail
    n = 26
    for i in range(n):
        x = -1.64 + 3.28 * i / (n - 1)
        if min(abs(x - px) for px in (-1.70, -0.62, 0.62, 1.70)) < 0.07:
            continue
        k.cyl(0.011, 0.011, h - 0.10, (x, 0.16 + (h - 0.10) * 0.5, 0.0), iron, segs=6, name="Bar")
        k.lathe([(0.0, 0.0), (0.013, 0.0), (0.024, 0.04), (0.0, 0.14)], (x, h + 0.02, 0.0), iron, segs=6, name="Spear")
    # C-scrolls between the rails
    def scroll(cx, cy, r, flip):
        pts = []
        for j in range(15):
            a = math.pi * 1.5 * j / 14
            rr = r * (1.0 - 0.55 * j / 14)
            pts.append((cx + flip * (math.cos(a) * rr - r * 0.4), cy + math.sin(a) * rr, 0.0))
        k.tube(pts, 0.009, iron, segs=5, name="Scroll")
    for cx in (-1.44, -0.88, 0.88, 1.44):
        for cy, fl in ((0.44, 1), (0.98, -1)):
            scroll(cx, cy, 0.13, fl)
    # the gate leaf: heavier frame, lock box, ring handle and chain
    k.extrude(arch_band(0.50, h - 0.42, 0.06, 10, 0.0, 0.62), 0.06, (0.0, 0.10, 0.03), iron, bevel=0.008, name="GateFrame")
    k.box((1.12, 0.06, 0.06), (0.0, 0.13, 0.03), iron, bevel=0.008, name="GateSill")
    k.box((0.22, 0.30, 0.09), (0.40, 1.30, 0.07), iron, bevel=0.012, name="LockBox")
    k.box((0.13, 0.20, 0.012), (0.40, 1.30, 0.122), brass, bevel=0.004, name="LockPlate")
    k.cyl(0.012, 0.012, 0.02, (0.40, 1.27, 0.13), M("Soot"), segs=8, rot=(90, 0, 0), name="Keyhole")
    k.torus(0.05, 0.008, (0.40, 1.42, 0.135), brass, rot=(90, 0, 0), segs=14, tube=5, name="RingHandle")
    chain = [(0.56, 1.36 - 0.02 * math.sin(i * 0.9), 0.09 + 0.012 * math.cos(i * 1.7)) for i in range(2)]
    for i in range(7):
        k.torus(0.022, 0.006, (0.50 + i * 0.035, 1.20 - 0.012 * abs(3 - i), 0.10), iron, rot=(90 if i % 2 else 0, 0, 90), segs=8, tube=4, name="ChainLink")
    k.box((0.10, 0.12, 0.045), (0.64, 1.10, 0.10), brass, bevel=0.012, name="Padlock")
    # arched overthrow carrying the brass sign plate, with a lantern bracket
    arc = [(-0.62 + 1.24 * i / 12, h + 0.20 + math.sin(math.pi * i / 12) * 0.42, 0.0) for i in range(13)]
    k.tube(arc, 0.022, iron, segs=6, name="Overthrow")
    arc2 = [(-0.50 + 1.00 * i / 12, h + 0.20 + math.sin(math.pi * i / 12) * 0.20, 0.0) for i in range(13)]
    k.tube(arc2, 0.012, iron, segs=5, name="OverthrowInner")
    k.box((0.96, 0.16, 0.02), (0.0, h + 0.16, 0.02), brass, bevel=0.005, name="SignPlate")
    k.lathe([(0.0, 0.0), (0.03, 0.0), (0.05, 0.05), (0.02, 0.12), (0.0, 0.16)], (0.0, h + 0.62, 0.0), iron, segs=8, name="OverthrowFinial")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_card_catalog(out_path):
    """Oak card-catalogue cabinet of thirty brass-labelled drawers on a turned stand, one drawer pulled open.
    Footprint 1.50 x 0.56 (z -0.28..0.28); 1.62 tall."""
    k = Kit()
    k.uv_scale = 2.5
    oak = M("Oak")
    wal = M("Walnut")
    # stand
    k.box((1.50, 0.07, 0.56), (0.0, 0.535, 0.0), oak, bevel=0.016, name="StandTop")
    k.box((1.40, 0.10, 0.48), (0.0, 0.45, 0.0), oak, bevel=0.010, name="StandApron")
    for sx in (-1, 1):
        for sz in (-1, 1):
            turned_leg(k, sx * 0.66, sz * 0.21, 0.42, wal, top_r=0.036)
    k.box((1.32, 0.03, 0.40), (0.0, 0.14, 0.0), oak, bevel=0.010, name="StandShelf")
    book_stack(k, -0.30, 0.155, 0.0, count=3, seed=44, w=0.34, d=0.24)
    # drawer case
    k.box((1.44, 0.88, 0.50), (0.0, 1.01, -0.01), oak, bevel=0.012, name="Case")
    k.box((1.50, 0.045, 0.56), (0.0, 1.47, 0.0), wal, bevel=0.016, name="CaseTop")
    cols, rows = 6, 5
    dw, dh = 1.36 / cols, 0.80 / rows
    for r in range(rows):
        for c in range(cols):
            x = -0.68 + dw * (c + 0.5)
            y = 0.61 + dh * (r + 0.5)
            pulled = 0.20 if (r == 3 and c == 4) else 0.0
            drawer_front(k, dw - 0.018, dh - 0.018, (x, y, 0.245 + pulled), oak, pull="label", name="CardDrawer")
            if pulled:
                k.box((dw - 0.03, dh - 0.03, pulled), (x, y, 0.245 + pulled * 0.5), oak, bevel=0.004, name="DrawerBody")
                k.box((dw - 0.05, 0.012, pulled - 0.03), (x, y + dh * 0.40, 0.25 + pulled * 0.5), M("Paper"), bevel=0.0, name="IndexCards")
    # on top: brass reading lamp, card tray, ink stamp and ledger
    banker_lamp(k, -0.48, 1.4925, -0.08, scale=1.0)
    k.box((0.24, 0.06, 0.16), (0.30, 1.52, 0.04), wal, bevel=0.008, name="CardTray")
    for i in range(8):
        k.box((0.20, 0.07, 0.004), (0.30, 1.535, -0.02 + i * 0.015), M("Paper"), bevel=0.0, rot=(-8, 0, 0), name="CallSlip")
    k.lathe([(0.0, 0.0), (0.03, 0.0), (0.03, 0.02), (0.012, 0.03), (0.012, 0.07), (0.024, 0.09), (0.0, 0.10)], (0.02, 1.4925, 0.10), wal, segs=10, name="DateStamp")
    open_book(k, 0.0, 1.4925, -0.10, w=0.34, d=0.22, cover="BookGreen")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_reading_table(out_path):
    """Grand oak library table on carved trestles with twin green banker's lamps, open folios and two chairs.
    Footprint 2.80 x 1.30 (table z -0.50..0.50; chairs behind to z -0.95); 1.25 tall."""
    k = Kit()
    k.uv_scale = 2.0
    oak = M("Oak")
    wal = M("Walnut")
    k.box((2.80, 0.07, 1.00), (0.0, 0.775, 0.0), oak, bevel=0.018, name="TableTop")
    k.box((2.60, 0.10, 0.86), (0.0, 0.70, 0.0), wal, bevel=0.012, name="Apron")
    k.box((2.30, 0.006, 0.60), (0.0, 0.812, 0.0), M("LeatherGreen"), bevel=0.002, name="LeatherInset")
    # carved trestle ends: lyre-shaped slab on a sledge foot, joined by a stretcher
    lyre = [(-0.30, 0.0), (0.30, 0.0), (0.22, 0.10), (0.12, 0.24), (0.15, 0.40), (0.26, 0.56), (0.30, 0.65), (-0.30, 0.65), (-0.26, 0.56), (-0.15, 0.40), (-0.12, 0.24), (-0.22, 0.10)]
    for sx in (-1, 1):
        k.extrude(lyre, 0.09, (sx * 1.08, 0.06, 0.0), oak, bevel=0.016, rot=(0, 90, 0), name="Trestle")
        k.box((0.14, 0.07, 0.92), (sx * 1.08, 0.035, 0.0), wal, bevel=0.02, name="SledgeFoot")
        k.lathe([(0.0, 0.0), (0.06, 0.0), (0.07, 0.01), (0.04, 0.02), (0.0, 0.024)], (sx * 1.128, 0.42, 0.0), wal, segs=12, rot=(0, 0, -90 * sx), name="TrestleRosette")
    k.box((2.10, 0.09, 0.06), (0.0, 0.26, 0.0), oak, bevel=0.012, name="Stretcher")
    # twin lamps, an open atlas, a stacked Peaslee archive box, loose folios and a magnifier
    banker_lamp(k, -0.70, 0.81, -0.10, scale=1.2)
    banker_lamp(k, 0.70, 0.81, -0.10, scale=1.2)
    open_book(k, -0.10, 0.815, 0.12, w=0.56, d=0.38, cover="BookBlack")
    book_stack(k, 1.08, 0.81, 0.06, count=4, seed=31, w=0.30, d=0.22)
    k.box((0.42, 0.20, 0.30), (-1.10, 0.91, 0.02), M("CrateWood"), bevel=0.012, name="ArchiveBox")
    k.box((0.20, 0.07, 0.004), (-1.10, 0.93, 0.172), M("Paper"), bevel=0.0, name="ArchiveLabel")
    k.box((0.44, 0.03, 0.32), (-1.10, 1.02, 0.02), M("CrateWood"), bevel=0.008, rot=(0, 9, 0), name="ArchiveLid")
    for i, (px, pz, ry) in enumerate([(0.42, 0.22, 14), (0.50, 0.14, -8), (-0.58, 0.26, 22)]):
        k.box((0.24, 0.004, 0.32), (px, 0.814 + i * 0.004, pz), M("Paper"), bevel=0.0, rot=(0, ry, 0), name="Manuscript")
    k.torus(0.05, 0.006, (0.30, 0.822, 0.30), M("Brass"), segs=16, tube=5, name="MagnifierRim")
    k.cyl(0.046, 0.046, 0.004, (0.30, 0.822, 0.30), M("Glass"), segs=14, name="MagnifierLens")
    k.cyl(0.008, 0.008, 0.13, (0.39, 0.822, 0.34), wal, segs=6, rot=(0, -66, 90), name="MagnifierHandle")
    # two library chairs pushed in on the far side
    for cx in (-0.62, 0.62):
        cz = -0.66
        k.box((0.48, 0.05, 0.44), (cx, 0.47, cz), M("LeatherBrown"), bevel=0.016, name="ChairSeat")
        for sx in (-1, 1):
            turned_leg(k, cx + sx * 0.20, cz + 0.18, 0.445, wal, top_r=0.026)
            k.box((0.045, 1.16, 0.045), (cx + sx * 0.20, 0.58, cz - 0.20), wal, bevel=0.010, rot=(-5, 0, 0), name="ChairBackPost")
        k.box((0.46, 0.10, 0.04), (cx, 1.10, cz - 0.245), wal, bevel=0.014, rot=(-5, 0, 0), name="ChairCrest")
        k.box((0.36, 0.34, 0.03), (cx, 0.80, cz - 0.225), M("LeatherBrown"), bevel=0.012, rot=(-5, 0, 0), name="ChairBackPad")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_lectern(out_path):
    """Dr. Armitage's locked lectern: octagonal Gothic oak column with a sloped desk, chained and
    clasped folio, and a brass reading lamp. Footprint 0.80 x 0.66 (z -0.33..0.33); 1.62 tall."""
    k = Kit()
    k.uv_scale = 2.5
    oak = M("Oak")
    wal = M("Walnut")
    brass = M("Brass")
    k.lathe([(0.0, 0.0), (0.36, 0.0), (0.37, 0.03), (0.30, 0.07), (0.24, 0.09), (0.24, 0.12), (0.16, 0.16), (0.0, 0.16)], (0, 0, 0), wal, segs=8, name="SteppedBase")
    k.lathe([(0.0, 0.16), (0.12, 0.16), (0.11, 0.22), (0.085, 0.28), (0.085, 0.84), (0.11, 0.90), (0.16, 0.95), (0.17, 1.00), (0.0, 1.00)], (0, 0, 0), oak, segs=8, name="Column")
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        k.extrude(gothic_arch(0.022, 0.34, 4, 0.0, 0.8), 0.01, (math.sin(a) * 0.083, 0.34, math.cos(a) * 0.083), wal, bevel=0.0, rot=(0, math.degrees(a), 0), name="TraceryPanel")
    # sloped book desk with a retaining ledge and brass corner straps
    k.box((0.80, 0.045, 0.60), (0.0, 1.10, 0.0), oak, bevel=0.012, rot=(24, 0, 0), name="Desk")
    k.box((0.80, 0.06, 0.04), (0.0, 0.995, 0.275), wal, bevel=0.010, rot=(24, 0, 0), name="Ledge")
    k.box((0.72, 0.16, 0.36), (0.0, 1.02, -0.02), wal, bevel=0.016, name="DeskBox")
    # the locked folio: thick tome with brass clasps, corner bosses, chain and padlock
    sl = math.radians(24)
    def on_desk(px, d, lift):
        # point on the slope: px across, d down the slope from centre, lift above the board
        return (px, 1.10 + lift * math.cos(sl) - d * math.sin(sl), d * math.cos(sl) + lift * math.sin(sl))
    k.box((0.50, 0.085, 0.38), on_desk(0.0, 0.03, 0.068), M("BookBlack"), bevel=0.012, rot=(24, 0, 0), name="LockedFolio")
    k.box((0.46, 0.07, 0.36), on_desk(0.006, 0.03, 0.068), M("Paper"), bevel=0.004, rot=(24, 0, 0), name="FolioPageBlock")
    for cx in (-1, 1):
        for cd in (-1, 1):
            k.box((0.07, 0.012, 0.07), on_desk(cx * 0.215, 0.03 + cd * 0.155, 0.114), brass, bevel=0.004, rot=(24, 0, 0), name="CornerBoss")
    for cd in (-0.09, 0.15):
        k.box((0.09, 0.10, 0.03), on_desk(0.255, cd, 0.068), brass, bevel=0.006, rot=(24, 0, 0), name="Clasp")
    k.lathe([(0.0, 0.0), (0.05, 0.0), (0.055, 0.008), (0.03, 0.016), (0.0, 0.02)], on_desk(0.0, 0.03, 0.112), brass, segs=5, rot=(24 + 0, 0, 0), name="CoverStar")
    k.box((0.07, 0.085, 0.035), on_desk(0.34, 0.20, 0.06), brass, bevel=0.010, rot=(24, 0, 0), name="Padlock")
    for i in range(9):
        t = i / 8
        p = on_desk(0.34 - 0.02 * t, 0.24 + 0.02 * t, 0.03)
        k.torus(0.018, 0.005, (p[0] + 0.04 * t, p[1] - 0.50 * t * t, p[2] + 0.05), M("Iron"), rot=(90 if i % 2 else 0, 0, 90), segs=8, tube=4, name="ChainLink")
    # brass reading lamp on a gooseneck, and a ribbon marker
    k.tube([(-0.34, 1.20, -0.26), (-0.34, 1.48, -0.26), (-0.30, 1.58, -0.20), (-0.20, 1.60, -0.10)], 0.009, brass, segs=6, name="LampNeck")
    k.lathe([(0.0, 0.0), (0.03, 0.0), (0.075, -0.06), (0.07, -0.065), (0.02, -0.01), (0.0, -0.01)], (-0.18, 1.60, -0.08), M("BankerGlass"), segs=12, rot=(30, 0, -20), name="LampHood")
    k.sphere(0.018, (-0.175, 1.575, -0.07), M("LampGlass"), segs=8, rings=5, name="LampBulb")
    k.box((0.02, 0.22, 0.004), on_desk(-0.08, 0.26, 0.0), M("Velvet"), bevel=0.0, rot=(24, 0, 0), name="Ribbon")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_mezzanine(out_path):
    """One 4 m bay of the wrought-iron mezzanine balcony: timber deck on scrolled iron brackets with a
    brass-capped balustrade. Spans x -2..2; deck top at y = 2.90, railing to 3.86; depth z -0.55..0.55."""
    k = Kit()
    k.uv_scale = 2.0
    iron = M("Iron")
    oak = M("Oak")
    k.box((4.0, 0.07, 1.10), (0.0, 2.865, 0.0), oak, bevel=0.012, name="Deck")
    k.box((4.0, 0.16, 0.06), (0.0, 2.76, 0.52), iron, bevel=0.012, name="FasciaBeam")
    for i in range(8):
        x = -1.75 + 0.5 * i
        k.lathe([(0.0, 0.0), (0.034, 0.0), (0.04, 0.006), (0.02, 0.014), (0.0, 0.016)], (x, 2.76, 0.552), M("Brass"), segs=8, rot=(90, 0, 0), name="FasciaRosette")
    # scrolled cantilever brackets
    for x in (-1.96, 0.0, 1.96):
        k.extrude([(0.0, 0.0), (0.06, 0.0), (0.16, 0.30), (0.40, 0.52), (0.95, 0.60), (0.95, 0.68), (0.0, 0.68)], 0.06, (x, 2.15, -0.45), iron, bevel=0.010, rot=(0, -90, 0), name="Bracket")
        k.torus(0.12, 0.014, (x, 2.50, -0.12), iron, rot=(0, 0, 90), segs=14, tube=5, name="BracketRing")
    # balustrade: newels, top and bottom rails, twisted balusters with collars
    for x in (-1.97, 0.0, 1.97):
        k.box((0.07, 0.98, 0.07), (x, 3.39, 0.49), iron, bevel=0.012, name="Newel")
        k.sphere(0.05, (x, 3.92, 0.49), M("Brass"), segs=10, rings=6, name="NewelBall")
    k.box((4.0, 0.035, 0.035), (0.0, 3.00, 0.49), iron, bevel=0.006, name="BottomRail")
    k.box((4.0, 0.055, 0.075), (0.0, 3.86, 0.49), M("Walnut"), bevel=0.018, name="HandRail")
    for i in range(27):
        x = -1.87 + 3.74 * i / 26
        if abs(x) < 0.07:
            continue
        k.cyl(0.010, 0.010, 0.84, (x, 3.43, 0.49), iron, segs=6, name="Baluster")
        if i % 2 == 0:
            k.sphere(0.022, (x, 3.43, 0.49), iron, scale=(1, 1.5, 1), segs=6, rings=4, name="BalusterKnop")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_spiral_stair(out_path):
    """Cast-iron spiral stair rising 2.90 m to the mezzanine: central column, pierced treads and a helical
    handrail. Footprint 1.70 diameter."""
    k = Kit()
    k.uv_scale = 3.0
    iron = M("Iron")
    steps = 15
    rise = 2.90 / steps
    turn = math.radians(300)
    k.lathe([(0.0, 0.0), (0.16, 0.0), (0.16, 0.05), (0.09, 0.10), (0.065, 0.14), (0.065, 3.80), (0.10, 3.86), (0.06, 3.94), (0.0, 3.98)], (0, 0, 0), iron, segs=12, name="CentreColumn")
    rail = []
    for i in range(steps + 1):
        a0 = math.radians(200) - turn * i / steps
        y = rise * (i + 1)
        if i < steps:
            a1 = a0 - turn / steps
            tread = [(math.cos(a0) * 0.07, math.sin(a0) * 0.07), (math.cos(a0) * 0.82, math.sin(a0) * 0.82),
                     (math.cos(a1 - 0.06) * 0.82, math.sin(a1 - 0.06) * 0.82), (math.cos(a1 - 0.06) * 0.07, math.sin(a1 - 0.06) * 0.07)]
            # tread outline is in the horizontal plane: draw it in x-y then lay it flat
            k.extrude(tread, 0.03, (0.0, y, 0.0), iron, bevel=0.006, rot=(-90, 0, 0), name="Tread")
            k.cyl(0.010, 0.010, 0.92, (math.cos(a0 - 0.5 * turn / steps) * 0.78, y + 0.46, -math.sin(a0 - 0.5 * turn / steps) * 0.78), iron, segs=5, name="StairBaluster")
        rail.append((math.cos(a0) * 0.78, y + 0.92 - rise * 0.5, -math.sin(a0) * 0.78))
    k.tube(rail, 0.022, M("Walnut"), segs=6, name="HandRail")
    return k.finish(out_path)
