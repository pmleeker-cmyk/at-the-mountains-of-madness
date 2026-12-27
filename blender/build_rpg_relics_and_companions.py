"""
The Scholarly RPG made visible, built from script:

  * eight Curio Vitrine relics (prop_curio_*.glb) for the Northwing Study's glass cabinet
  * five Orne Library study tomes (prop_tome_*.glb) for the reading table
  * three field / companion figures (char_zadok.glb, char_armitage_field.glb, char_pabodie_field.glb)

Curios stand on y = 0, centred, facing +z, no wider than 0.17 m. Each is three nodes so Godot can
dress the cabinet from the save: Body (the velvet plinth, always shown), Relic (shown once the curio
is unlocked) and Spot (a brass museum lamp, shown while the curio is equipped).

Tomes lie flat on y = 0 with the spine on -x and the tail edge toward +z. The bookmark is its own
node, Rig_Ribbon, which Godot lowers through the page block once the tome has been studied.

Figures follow build_rpg_campus.py: they face +x, stand on y = 0 and carry Rig_Torso > Rig_Head.
"""

import math

import numpy as np

from build_rpg_campus import (Scholar, _add, _bent_arm, _face_mats, _hanging_arm, _head, _legs_and_trunk, _lerp, _norm, _stand, tex_plaid)
from campus_palette import M
from northwing_kit import Kit, _fbm, _normal_from_height, _save_image, _tint, mat, tex_cloth, tex_leather, tex_stone, tex_tweed, tex_wood


def tex_stained(name, dark, light, stain, size=128, seed=91, threads=28, amount=0.5):
    """Bookcloth that has been wetted or handled: a fine weave under soft tide-marks of `stain`."""
    yy, xx = np.mgrid[0:size, 0:size]
    weave = (np.sin(xx * math.tau * threads / size) * np.sin(yy * math.tau * threads / size)) * 0.5 + 0.5
    soft = _fbm(size, seed, 3, 6)
    rgb = _tint(np.clip(weave * 0.3 + soft * 0.7, 0, 1), dark, light)
    blot = _fbm(size, seed + 13, 3, 3)
    edge = np.clip(1.0 - np.abs(blot - 0.56) / 0.07, 0, 1) * amount
    fill = np.clip((blot - 0.56) / 0.12, 0, 1) * amount * 0.45
    k = np.clip(edge + fill, 0, 1)[..., None]
    rgb = rgb * (1 - k) + np.array(stain)[None, None, :] * k
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(weave * 0.6 + soft * 0.4, 1.0), True)


# ===========================================================================
# Part 1: the eight Curio Vitrine relics
# ===========================================================================
PLINTH_TOP = 0.030


def _curio(spot_h):
    """Start a curio: the walnut plinth with its velvet pad and brass label, then the Relic group.
    spot_h is how high the museum lamp must stand to clear the relic."""
    k = Kit()
    k.uv_scale = 8.0
    k.box((0.160, 0.014, 0.130), (0.0, 0.007, 0.0), M("Walnut"), bevel=0.003, name="Plinth")
    k.box((0.146, 0.016, 0.116), (0.0, 0.022, 0.0), M("Velvet"), bevel=0.004, name="PlinthPad")
    k.box((0.060, 0.010, 0.002), (0.0, 0.007, 0.066), M("Brass"), bevel=0.0005, name="PlinthLabel")
    # the lamp: a brass stalk from the back of the plinth, bending forward over the relic
    k.group("Spot")
    brass = M("Brass")
    top = PLINTH_TOP + spot_h
    k.lathe([(0.0, 0.0), (0.012, 0.0), (0.013, 0.003), (0.006, 0.007), (0.0, 0.007)], (0.060, 0.014, -0.050), brass, segs=10, name="SpotFoot")
    k.tube([(0.060, 0.018, -0.050), (0.060, top - 0.020, -0.050), (0.052, top + 0.004, -0.040), (0.040, top + 0.010, -0.022)], 0.0028, brass, segs=6, name="SpotStalk")
    k.lathe([(0.0, 0.0), (0.006, 0.0), (0.008, -0.004), (0.016, -0.022), (0.017, -0.024), (0.014, -0.024), (0.006, -0.006), (0.0, -0.004)], (0.036, top + 0.012, -0.016), brass, segs=12,
            rot=(28, 0, 24), name="SpotShade")
    k.sphere(0.0065, (0.030, top - 0.004, -0.008), M("LampGlass"), segs=8, rings=6, name="SpotBulb")
    k.group("Relic")
    return k


def build_curio_pickman_camera(out_path):
    """Pickman's camera: a compact mahogany-and-brass bellows plate camera on its drop bed, with a
    brass flash pan on a turned handle beside it."""
    k = _curio(0.215)
    y0 = PLINTH_TOP
    mah = M("Mahogany")
    brass = M("Brass")
    black = M("BookBlack")
    k.box((0.100, 0.006, 0.105), (-0.018, y0 + 0.011, 0.004), mah, bevel=0.002, name="DropBed")
    for sx in (-1, 1):
        k.box((0.004, 0.004, 0.100), (-0.018 + sx * 0.040, y0 + 0.016, 0.004), brass, bevel=0.001, name="BedRail")
        k.sphere(0.005, (-0.018 + sx * 0.044, y0 + 0.004, 0.044), brass, segs=6, rings=4, name="BedFoot")
    k.box((0.104, 0.112, 0.040), (-0.018, y0 + 0.070, -0.034), mah, bevel=0.005, name="CameraBody")
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.box((0.014, 0.014, 0.043), (-0.018 + sx * 0.046, y0 + 0.070 + sy * 0.050, -0.034), brass, bevel=0.002, name="BodyCorner")
    k.box((0.060, 0.070, 0.004), (-0.018, y0 + 0.070, -0.056), M("Glass"), bevel=0.0, name="GroundGlass")
    k.tube([(-0.050, y0 + 0.128, -0.034), (-0.018, y0 + 0.146, -0.034), (0.014, y0 + 0.128, -0.034)], 0.0035, M("LeatherBrown"), segs=5, name="CarryStrap")
    for i in range(5):
        s = 0.086 - i * 0.008
        k.box((s, s, 0.011), (-0.018, y0 + 0.070, -0.008 + i * 0.011), black, bevel=0.004 if i % 2 == 0 else 0.001, name="Bellows")
    k.box((0.066, 0.070, 0.008), (-0.018, y0 + 0.068, 0.050), mah, bevel=0.003, name="FrontStandard")
    for sx in (-1, 1):
        k.cyl(0.0028, 0.0028, 0.062, (-0.018 + sx * 0.038, y0 + 0.046, 0.050), brass, segs=6, name="StandardStrut")
    k.cyl(0.021, 0.021, 0.006, (-0.018, y0 + 0.068, 0.056), brass, segs=14, rot=(90, 0, 0), name="ShutterPlate")
    k.cyl(0.015, 0.013, 0.020, (-0.018, y0 + 0.068, 0.068), brass, segs=14, rot=(90, 0, 0), name="LensBarrel")
    k.sphere(0.011, (-0.018, y0 + 0.068, 0.077), M("Glass"), scale=(1, 1, 0.35), segs=12, rings=6, name="Lens")
    k.cyl(0.0022, 0.0022, 0.018, (0.004, y0 + 0.082, 0.058), brass, segs=5, rot=(0, 0, 40), name="ShutterLever")
    # the magnesium flash pan
    fx = 0.060
    k.lathe([(0.0, 0.0), (0.010, 0.0), (0.011, 0.004), (0.006, 0.012), (0.0075, 0.050), (0.006, 0.090), (0.0045, 0.110), (0.0, 0.110)], (fx, y0, 0.030), M("Ebony"), segs=10, name="FlashHandle")
    k.cyl(0.004, 0.004, 0.050, (fx, y0 + 0.134, 0.030), brass, segs=6, name="FlashStem")
    k.box((0.030, 0.004, 0.092), (fx, y0 + 0.160, 0.026), brass, bevel=0.001, name="FlashPan")
    k.box((0.004, 0.030, 0.092), (fx + 0.015, y0 + 0.172, 0.026), brass, bevel=0.001, rot=(0, 0, -14), name="FlashReflector")
    k.box((0.018, 0.003, 0.070), (fx - 0.002, y0 + 0.1635, 0.026), M("Wax"), bevel=0.0, name="FlashPowder")
    return k.finish(out_path)


def build_curio_armitage_seal(out_path):
    """Dr. Armitage's seal: the Orne Library's brass wax stamp with a turned ebony grip, standing on a
    green marble base beside one red impression of itself."""
    k = _curio(0.190)
    y0 = PLINTH_TOP
    brass = M("Brass")
    marble = mat("CurioGreenMarble", rough=0.42, tex=tex_stone("curio_green_marble", (0.035, 0.12, 0.075), (0.15, 0.30, 0.19), seed=43), normal_strength=0.25)
    wax = mat("CurioSealWax", (0.50, 0.060, 0.050), rough=0.50)
    k.uv_scale = 14.0
    k.lathe([(0.0, 0.0), (0.052, 0.0), (0.055, 0.004), (0.055, 0.020), (0.050, 0.026), (0.044, 0.028), (0.0, 0.028)], (-0.014, y0, -0.004), marble, segs=20, name="MarbleBase")
    k.lathe([(0.0, 0.0), (0.030, 0.0), (0.031, 0.003), (0.031, 0.012), (0.024, 0.017), (0.014, 0.021), (0.010, 0.030), (0.013, 0.036), (0.013, 0.040), (0.0, 0.040)],
            (-0.014, y0 + 0.028, -0.004), brass, segs=18, name="SealHead")
    k.lathe([(0.0, 0.0), (0.010, 0.0), (0.016, 0.012), (0.020, 0.034), (0.018, 0.058), (0.012, 0.074), (0.014, 0.082), (0.017, 0.092), (0.013, 0.104), (0.0, 0.108)],
            (-0.014, y0 + 0.068, -0.004), M("Ebony"), segs=14, name="SealGrip")
    k.torus(0.0135, 0.0022, (-0.014, y0 + 0.146, -0.004), brass, segs=14, tube=5, name="GripBand")
    # the engraving shows on the rim of the head: a ring of fine lettering blocks
    for i in range(16):
        a = math.tau * i / 16
        k.box((0.0045, 0.006, 0.002), (-0.014 + math.cos(a) * 0.0315, y0 + 0.036, -0.004 + math.sin(a) * 0.0315), M("Gilt"), bevel=0.0, rot=(0, -math.degrees(a) + 90, 0), name="Engraving")
    # one impression on a card, to show what the seal says
    k.box((0.060, 0.002, 0.044), (0.044, y0 + 0.001, 0.036), M("Ivory"), bevel=0.0005, rot=(0, -16, 0), name="ImpressionCard")
    k.lathe([(0.0, 0.0), (0.015, 0.0), (0.017, 0.002), (0.014, 0.0045), (0.011, 0.0045), (0.011, 0.003), (0.0, 0.003)], (0.044, y0 + 0.002, 0.036), wax, segs=14, name="Impression")
    k.torus(0.0065, 0.0012, (0.044, y0 + 0.0055, 0.036), wax, segs=10, tube=4, name="ImpressionDevice")
    return k.finish(out_path)


def build_curio_pabodie_drill(out_path):
    """Pabodie's drill: a miniature chrome-steel rotary core bit, fluted and crowned with cutting teeth,
    standing in a brass collar on an oak block."""
    k = _curio(0.230)
    y0 = PLINTH_TOP
    brass = M("Brass")
    chrome = mat("CurioChromeSteel", (0.84, 0.86, 0.89), rough=0.16, metal=1.0)
    k.box((0.120, 0.034, 0.084), (0.0, y0 + 0.017, 0.0), M("Oak"), bevel=0.006, name="OakBlock")
    k.box((0.064, 0.014, 0.002), (0.0, y0 + 0.016, 0.043), brass, bevel=0.0005, name="BlockPlate")
    k.lathe([(0.0, 0.0), (0.032, 0.0), (0.034, 0.004), (0.028, 0.010), (0.026, 0.018), (0.0, 0.018)], (0.0, y0 + 0.034, 0.0), brass, segs=16, name="Collar")
    base = y0 + 0.052
    k.lathe([(0.0, 0.0), (0.0205, 0.0), (0.0205, 0.128), (0.0235, 0.134), (0.0235, 0.150), (0.0170, 0.150), (0.0170, 0.010), (0.0, 0.010)], (0.0, base, 0.0), chrome, segs=18, name="CoreBarrel")
    # two helical flutes wound up the barrel, and the crown of teeth
    for start in (0.0, math.pi):
        path = []
        for i in range(25):
            t = i / 24.0
            a = start + t * math.tau * 2.25
            path.append((math.cos(a) * 0.0215, base + 0.006 + t * 0.122, math.sin(a) * 0.0215))
        k.tube(path, 0.0030, chrome, segs=5, name="Flute")
    for i in range(10):
        a = math.tau * i / 10
        k.box((0.0075, 0.014, 0.0070), (math.cos(a) * 0.0205, base + 0.156, math.sin(a) * 0.0205), chrome, bevel=0.001, rot=(0, -math.degrees(a), 12), name="Tooth")
    k.cyl(0.0125, 0.0115, 0.052, (0.0, base + 0.138, 0.0), M("StoneDark"), segs=10, name="CoreSample")
    # a short length of the core it cut, laid on the block
    k.cyl(0.0115, 0.0115, 0.052, (0.040, y0 + 0.0455, 0.022), M("Stone"), segs=10, rot=(0, 24, 90), name="LooseCore")
    return k.finish(out_path)


def build_curio_munoz_flask(out_path):
    """Dr. Muñoz's flask: a tarnished pewter vacuum flask with a glass sight-window in its jacket, a
    brass stopper on a chain and a leather carrying strap."""
    k = _curio(0.250)
    y0 = PLINTH_TOP
    brass = M("Brass")
    pewter = mat("CurioPewter", rough=0.58, metal=0.55, tex=tex_stone("curio_pewter", (0.25, 0.26, 0.27), (0.50, 0.51, 0.50), seed=47), normal_strength=0.35)
    k.uv_scale = 14.0
    k.lathe([(0.0, 0.0), (0.036, 0.0), (0.039, 0.005), (0.039, 0.052), (0.0365, 0.056), (0.0365, 0.104), (0.039, 0.108), (0.039, 0.140), (0.034, 0.152), (0.022, 0.162), (0.018, 0.176),
             (0.020, 0.180), (0.020, 0.186), (0.0, 0.186)], (-0.010, y0, 0.0), pewter, segs=20, name="FlaskJacket")
    k.lathe([(0.0372, 0.058), (0.0385, 0.060), (0.0385, 0.100), (0.0372, 0.102)], (-0.010, y0, 0.0), M("Glass"), segs=20, name="SightGlass")
    k.lathe([(0.0, 0.060), (0.031, 0.060), (0.031, 0.088), (0.0, 0.088)], (-0.010, y0, 0.0), mat("CurioCoolant", (0.42, 0.66, 0.70), rough=0.15, alpha=0.75), segs=14, name="Coolant")
    for by in (0.054, 0.106):
        k.torus(0.0395, 0.0022, (-0.010, y0 + by, 0.0), brass, segs=20, tube=5, name="JacketBand")
    k.lathe([(0.0, 0.0), (0.017, 0.0), (0.017, 0.008), (0.021, 0.010), (0.021, 0.022), (0.014, 0.028), (0.006, 0.030), (0.0, 0.030)], (-0.010, y0 + 0.186, 0.0), brass, segs=14, name="Stopper")
    k.torus(0.0075, 0.0018, (-0.010, y0 + 0.222, 0.0), brass, rot=(90, 0, 0), segs=10, tube=4, name="StopperRing")
    chain = [(-0.010 + 0.0075, y0 + 0.222, 0.0), (0.020, y0 + 0.205, 0.006), (0.034, y0 + 0.170, 0.010), (0.031, y0 + 0.150, 0.006), (0.029, y0 + 0.140, 0.0)]
    k.tube(chain, 0.0013, brass, segs=4, name="StopperChain")
    k.tube([(-0.049, y0 + 0.140, 0.0), (-0.066, y0 + 0.120, 0.0), (-0.070, y0 + 0.080, 0.0), (-0.060, y0 + 0.040, 0.0), (-0.049, y0 + 0.020, 0.0)], 0.0042, M("LeatherBrown"), segs=6, name="CarryStrap")
    k.box((0.030, 0.020, 0.002), (-0.010, y0 + 0.126, 0.0392), M("Ivory"), bevel=0.0, name="DispensaryLabel")
    k.lathe([(0.0, 0.0), (0.018, 0.0), (0.019, 0.003), (0.021, 0.030), (0.022, 0.032), (0.019, 0.032), (0.017, 0.004), (0.0, 0.004)], (0.050, y0, 0.030), pewter, segs=14, name="Cup")
    return k.finish(out_path)


def build_curio_innsmouth_tiara(out_path):
    """The Innsmouth tiara: pale greenish gold worked into a high, lopsided crest of marine forms no
    jeweller would choose, displayed on a black velvet stand."""
    k = _curio(0.250)
    y0 = PLINTH_TOP
    gold = mat("CurioPaleGold", (0.74, 0.78, 0.50), rough=0.32, metal=0.92)
    pearl = mat("CurioSeaPearl", (0.78, 0.84, 0.80), rough=0.28)
    velvet = mat("CurioBlackVelvet", rough=0.97, tex=tex_cloth("curio_black_velvet", (0.018, 0.018, 0.022), (0.060, 0.060, 0.070), threads=40, seed=53))
    k.uv_scale = 12.0
    k.lathe([(0.0, 0.0), (0.044, 0.0), (0.047, 0.004), (0.030, 0.012), (0.016, 0.022), (0.014, 0.050), (0.030, 0.064), (0.046, 0.082), (0.050, 0.108), (0.044, 0.132), (0.026, 0.146),
             (0.0, 0.150)], (0.0, y0, -0.004), velvet, segs=18, name="VelvetStand")
    cy = y0 + 0.118
    r = 0.053
    # the band: elliptical, too large for a human head, canted back
    band = []
    for i in range(25):
        a = math.radians(-125.0 + 250.0 * i / 24)
        band.append((math.sin(a) * r * 1.12, cy - 0.016 * math.cos(a) + 0.006, -0.004 + math.cos(a) * r))
    k.tube(band, 0.0042, gold, segs=6, name="TiaraBand")
    k.tube([(p[0] * 1.03, p[1] + 0.010, -0.004 + (p[2] + 0.004) * 1.03) for p in band], 0.0022, gold, segs=5, name="TiaraUpperBand")
    # the crest: uneven spires leaning one way, joined by wave tracery, with sea pearls where they meet
    spires = [(-96, 0.020, 0.0), (-70, 0.034, -4.0), (-46, 0.052, 6.0), (-22, 0.090, 10.0), (4, 0.118, -3.0), (26, 0.070, -14.0), (50, 0.096, -8.0), (74, 0.040, 9.0), (98, 0.026, 4.0)]
    tips = []
    for (deg, h, lean) in spires:
        a = math.radians(deg)
        bx, bz = math.sin(a) * r * 1.14, -0.004 + math.cos(a) * r * 1.02
        by = cy - 0.016 * math.cos(a) + 0.016
        tx = bx + math.sin(math.radians(lean)) * h + math.sin(a) * 0.004
        tip = (tx, by + h, bz + 0.004)
        tips.append(tip)
        k.tube([(bx, by, bz), _lerp((bx, by, bz), tip, 0.55), tip], 0.003, gold, segs=5, radii=[0.0036, 0.0026, 0.0006], name="Spire")
        k.sphere(0.0048, (bx, by, bz), pearl, segs=8, rings=6, name="Pearl")
    for i in range(len(tips) - 1):
        a, b = tips[i], tips[i + 1]
        lo = min(a[1], b[1])
        mid = ((a[0] + b[0]) * 0.5, lo - 0.014, (a[2] + b[2]) * 0.5 + 0.004)
        k.tube([_lerp(a, mid, 0.35), mid, _lerp(b, mid, 0.35)], 0.0016, gold, segs=4, name="WaveTracery")
    # a five-armed device off-centre on the front, and a small crouching figure beside it
    for i in range(5):
        a = math.tau * i / 5 + 0.3
        k.tube([(0.012, cy + 0.030, r + 0.002), (0.012 + math.cos(a) * 0.013, cy + 0.030 + math.sin(a) * 0.013, r + 0.004)], 0.0016, gold, segs=4, name="StarDevice")
    k.sphere(0.0065, (-0.018, cy + 0.026, r - 0.002), gold, scale=(1.0, 1.3, 0.6), segs=8, rings=6, name="Figure")
    return k.finish(out_path)


def build_curio_ibn_ghazi_phial(out_path):
    """The powder of Ibn-Ghazi: a faceted amber apothecary phial, stoppered and tied with a parchment
    tag, two thirds full of pale mineral dust, in a brass ring stand."""
    k = _curio(0.215)
    y0 = PLINTH_TOP
    brass = M("Brass")
    amber = mat("CurioAmberGlass", (0.84, 0.47, 0.10), rough=0.10, alpha=0.52)
    dust = mat("CurioMineralDust", rough=0.95, tex=tex_stone("curio_mineral_dust", (0.66, 0.64, 0.55), (0.88, 0.87, 0.80), seed=59))
    k.uv_scale = 16.0
    k.lathe([(0.0, 0.0), (0.030, 0.0), (0.032, 0.003), (0.026, 0.008), (0.0, 0.008)], (0.0, y0, 0.0), brass, segs=14, name="StandFoot")
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        k.tube([(math.cos(a) * 0.024, y0 + 0.008, math.sin(a) * 0.024), (math.cos(a) * 0.030, y0 + 0.040, math.sin(a) * 0.030), (math.cos(a) * 0.0285, y0 + 0.062, math.sin(a) * 0.0285)], 0.0022,
               brass, segs=5, name="StandArm")
    k.torus(0.0285, 0.0024, (0.0, y0 + 0.062, 0.0), brass, segs=16, tube=5, name="StandRing")
    base = y0 + 0.018
    k.lathe([(0.0, 0.0), (0.020, 0.0), (0.027, 0.012), (0.0275, 0.082), (0.022, 0.100), (0.0105, 0.108), (0.0100, 0.128), (0.0135, 0.132), (0.0135, 0.138), (0.0, 0.138)], (0.0, base, 0.0), amber,
            segs=6, smooth=None, name="Phial")
    k.lathe([(0.0, 0.004), (0.017, 0.004), (0.0235, 0.014), (0.0240, 0.058), (0.018, 0.064), (0.0, 0.068)], (0.0, base, 0.0), dust, segs=6, smooth=None, name="Dust")
    k.lathe([(0.0, 0.0), (0.0090, 0.0), (0.0105, 0.010), (0.0125, 0.012), (0.0125, 0.020), (0.0070, 0.026), (0.0, 0.026)], (0.0, base + 0.130, 0.0), brass, segs=10, name="Stopper")
    k.torus(0.0118, 0.0014, (0.0, base + 0.118, 0.0), M("Rope"), segs=12, tube=4, name="TagString")
    k.tube([(0.0118, base + 0.118, 0.0), (0.030, base + 0.100, 0.012), (0.040, base + 0.070, 0.020)], 0.0009, M("Rope"), segs=4, name="TagCord")
    k.box((0.030, 0.044, 0.0015), (0.044, base + 0.050, 0.022), M("Paper"), bevel=0.0, rot=(0, -28, 12), name="ParchmentTag")
    # a pinch of the powder spilt in a watch-glass
    k.lathe([(0.0, 0.0015), (0.016, 0.0030), (0.019, 0.0060), (0.018, 0.0060), (0.015, 0.0040), (0.0, 0.0030)], (-0.048, y0, 0.034), M("Glass"), segs=14, name="WatchGlass")
    k.sphere(0.010, (-0.048, y0 + 0.0040, 0.034), dust, scale=(1.0, 0.28, 1.0), segs=8, rings=5, name="SpiltDust")
    return k.finish(out_path)


def build_curio_eibon_seal(out_path):
    """The seal of Eibon: a hexagonal signet medallion of clear glacial quartz, cut with a three-limbed
    sign, hanging by its ring in a brass cradle."""
    k = _curio(0.220)
    y0 = PLINTH_TOP
    brass = M("Brass")
    quartz = mat("CurioGlacialQuartz", (0.74, 0.90, 0.96), rough=0.07, alpha=0.50, emission=(0.45, 0.72, 0.86), em_strength=0.35)
    cut = mat("CurioQuartzIntaglio", (0.90, 0.97, 1.0), rough=0.30, emission=(0.60, 0.84, 0.95), em_strength=0.5)
    k.lathe([(0.0, 0.0), (0.040, 0.0), (0.043, 0.004), (0.030, 0.012), (0.012, 0.018), (0.0, 0.018)], (0.0, y0, 0.0), brass, segs=16, name="CradleFoot")
    cy = y0 + 0.098
    for sx in (-1, 1):
        k.tube([(sx * 0.010, y0 + 0.016, 0.0), (sx * 0.046, y0 + 0.040, 0.0), (sx * 0.058, cy, 0.0), (sx * 0.048, cy + 0.058, 0.0), (sx * 0.018, cy + 0.078, 0.0)], 0.0034, brass, segs=6,
               name="CradleArm")
        k.sphere(0.0058, (sx * 0.018, cy + 0.078, 0.0), brass, segs=8, rings=6, name="CradleFinial")
    k.tube([(-0.018, cy + 0.078, 0.0), (0.0, cy + 0.072, 0.0), (0.018, cy + 0.078, 0.0)], 0.0020, brass, segs=5, name="CradleBar")
    k.torus(0.0085, 0.0020, (0.0, cy + 0.062, 0.0), brass, rot=(90, 0, 0), segs=12, tube=5, name="Bail")
    # the medallion: a hexagonal slab with a bevelled face on each side, in a thin brass bezel
    r = 0.046
    k.lathe([(0.0, -0.0080), (r * 0.72, -0.0080), (r, -0.0035), (r, 0.0035), (r * 0.72, 0.0080), (0.0, 0.0080)], (0.0, cy, 0.0), quartz, segs=6, rot=(90, 0, 0), smooth=None, name="Medallion")
    k.lathe([(r * 1.01, -0.0040), (r * 1.05, -0.0030), (r * 1.05, 0.0030), (r * 1.01, 0.0040)], (0.0, cy, 0.0), brass, segs=6, rot=(90, 0, 0), smooth=None, name="Bezel")
    for i in range(3):
        a = math.tau * i / 3 + math.pi / 2
        end = (math.cos(a) * 0.026, cy + math.sin(a) * 0.026, 0.0086)
        k.tube([(0.0, cy, 0.0086), end], 0.0016, cut, segs=4, name="Intaglio")
        k.torus(0.0050, 0.0011, end, cut, rot=(90, 0, 0), segs=8, tube=4, name="IntaglioLoop")
    k.torus(0.0185, 0.0011, (0.0, cy, 0.0086), cut, rot=(90, 0, 0), segs=6, tube=4, name="IntaglioHex")
    # the gold ring it was struck to be worn on, laid at the foot
    k.torus(0.0105, 0.0026, (0.046, y0 + 0.0030, 0.040), M("Gilt"), segs=14, tube=6, name="SignetRing")
    k.cyl(0.0075, 0.0075, 0.0040, (0.046, y0 + 0.0040, 0.0505), quartz, segs=6, rot=(90, 0, 0), name="RingStone")
    return k.finish(out_path)


def build_curio_black_stone_shard(out_path):
    """A shard of the Black Stone: a chipped length of the octagonal obsidian monolith, its faces cut
    with worn toad and serpent glyphs, gripped in brass prongs."""
    k = _curio(0.240)
    y0 = PLINTH_TOP
    brass = M("Brass")
    obsidian = mat("CurioObsidian", rough=0.24, tex=tex_stone("curio_obsidian", (0.012, 0.012, 0.016), (0.085, 0.085, 0.105), seed=61), normal_strength=0.5)
    glyph = mat("CurioGlyph", (0.40, 0.42, 0.40), rough=0.85)
    k.uv_scale = 14.0
    k.lathe([(0.0, 0.0), (0.040, 0.0), (0.042, 0.004), (0.030, 0.010), (0.0, 0.010)], (0.0, y0, 0.0), brass, segs=8, name="ProngFoot")
    for i in range(4):
        a = math.tau * i / 4 + math.pi / 4
        k.tube([(math.cos(a) * 0.026, y0 + 0.008, math.sin(a) * 0.026), (math.cos(a) * 0.042, y0 + 0.030, math.sin(a) * 0.042), (math.cos(a) * 0.036, y0 + 0.058, math.sin(a) * 0.036)], 0.0028,
               brass, segs=5, name="Prong")
    # the shard: eight-sided, leaning a little, broken off unevenly at the top
    r = 0.034
    rings = []
    lean = 0.10
    heights = [0.0, 0.050, 0.100, 0.140]
    for h in heights:
        rings.append([(math.cos(math.tau * i / 8 + 0.39) * r * (1.0 - h * 0.6) + h * lean, y0 + 0.014 + h, math.sin(math.tau * i / 8 + 0.39) * r * (1.0 - h * 0.6)) for i in range(8)])
    broken = [0.176, 0.150, 0.158, 0.186, 0.168, 0.146, 0.152, 0.172]
    rings.append([(math.cos(math.tau * i / 8 + 0.39) * r * 0.86 + 0.16 * lean, y0 + 0.014 + broken[i], math.sin(math.tau * i / 8 + 0.39) * r * 0.86) for i in range(8)])
    k.loft(rings, obsidian, "Shard", smooth=None)
    k.sphere(0.014, (0.026, y0 + 0.090, 0.022), obsidian, scale=(1.0, 1.6, 0.5), segs=6, rings=4, name="ChipScar")
    # glyphs on the two faces turned to the viewer: a squatting toad, a coiled serpent, and worn strokes
    for face, kind in ((1, "toad"), (0, "serpent"), (2, "strokes")):
        a = math.tau * (face + 0.5) / 8 + 0.39
        nx, nz = math.cos(a), math.sin(a)
        tx, tz = -nz, nx
        def at(u, v, out=0.0008, h=0.0):
            shrink = 1.0 - v * 0.6
            rr = r * shrink * math.cos(math.pi / 8) + out
            return (nx * rr + tx * u * shrink + v * lean, y0 + 0.014 + v, nz * rr + tz * u * shrink)
        if kind == "toad":
            pts = [at(-0.008, 0.050), at(-0.010, 0.064), at(-0.004, 0.074), at(0.004, 0.074), (at(0.010, 0.064)), at(0.008, 0.050), at(-0.008, 0.050)]
            k.tube(pts, 0.0011, glyph, segs=4, name="GlyphToad")
            for u in (-0.004, 0.004):
                k.sphere(0.0016, at(u, 0.068, 0.0012), glyph, segs=5, rings=4, name="GlyphEye")
            k.tube([at(-0.009, 0.050), at(-0.012, 0.042)], 0.0010, glyph, segs=4, name="GlyphLeg")
            k.tube([at(0.009, 0.050), at(0.012, 0.042)], 0.0010, glyph, segs=4, name="GlyphLeg")
        elif kind == "serpent":
            pts = [at(math.sin(t * 5.2) * 0.008 * (1.0 - t * 0.3), 0.030 + t * 0.085) for t in [i / 12.0 for i in range(13)]]
            k.tube(pts, 0.0011, glyph, segs=4, name="GlyphSerpent")
            k.sphere(0.0022, pts[-1], glyph, scale=(1.4, 1.0, 1.0), segs=5, rings=4, name="GlyphHead")
        else:
            for j in range(5):
                k.tube([at(-0.006, 0.030 + j * 0.020), at(0.005, 0.036 + j * 0.020)], 0.0009, glyph, segs=4, name="GlyphStroke")
    k.sphere(0.008, (-0.046, y0 + 0.0050, 0.036), obsidian, scale=(1.3, 0.6, 0.9), segs=6, rings=4, name="LooseFlake")
    return k.finish(out_path)


# ===========================================================================
# Part 2: the five Orne Library study tomes
# ===========================================================================
# id -> (width along x, length along z, thickness); Godot reads the thickness to know how far the ribbon drops
TOME_SIZES = {
    "eibon": (0.300, 0.400, 0.086),
    "polar": (0.260, 0.330, 0.062),
    "almanac": (0.150, 0.230, 0.036),
    "drill": (0.215, 0.290, 0.042),
    "von_junzt": (0.250, 0.370, 0.070),
}


def _tome(k, name, cover, spine, ribbon_rgb, pages="Paper", bands=4, board=0.007, plate=True):
    """A closed book lying flat: two boards, the page block, a rounded spine with raised bands, a brass
    bookplate on the upper board, and the bookmark ribbon as its own node. Returns (kit, w, d, t).
    The kit must exist before any material is made: starting a kit clears the scene."""
    w, d, t = TOME_SIZES[name]
    k.uv_scale = 7.0
    k.box((w, board, d), (0.0, board * 0.5, 0.0), cover, bevel=0.003, name="LowerBoard")
    k.box((w, board, d), (0.0, t - board * 0.5, 0.0), cover, bevel=0.003, name="UpperBoard")
    k.box((w - 0.016, t - board * 2.0, d - 0.014), (0.004, t * 0.5, 0.0), M(pages), bevel=0.002, name="PageBlock")
    k.box((0.016, t, d), (-w * 0.5 + 0.004, t * 0.5, 0.0), spine, bevel=0.006, name="Spine")
    for i in range(bands):
        z = -d * 0.5 + d * (i + 0.7) / (bands + 0.4)
        k.box((0.020, t + 0.003, 0.011), (-w * 0.5 + 0.003, t * 0.5, z), spine, bevel=0.004, name="SpineBand")
    if plate:
        k.box((w * 0.30, 0.0022, d * 0.115), (0.010, t + 0.0010, d * 0.30), M("Brass"), bevel=0.0008, name="Bookplate")
        for sx in (-1, 1):
            k.sphere(0.0022, (0.010 + sx * w * 0.128, t + 0.0022, d * 0.30), M("Brass"), segs=5, rings=4, name="PlatePin")
    ribbon = mat("TomeRibbon" + name.title().replace("_", ""), ribbon_rgb, rough=0.55)
    # the ribbon leaves the page block at the tail edge, just under the upper board, and hangs over it
    ry = t - board - 0.004
    k.group("Rig_Ribbon", (w * 0.12, ry, d * 0.5 - 0.007))
    k.box((0.013, 0.0016, 0.052), (w * 0.12, ry, d * 0.5 + 0.016), ribbon, bevel=0.0, name="RibbonTongue")
    k.box((0.013, 0.0016, 0.034), (w * 0.12, ry - 0.010, d * 0.5 + 0.050), ribbon, bevel=0.0, rot=(42, 0, 0), name="RibbonFall")
    k.extrude([(-0.0065, 0.0), (0.0065, 0.0), (0.0065, -0.020), (0.0, -0.012), (-0.0065, -0.020)], 0.0016, (w * 0.12, ry - 0.021, d * 0.5 + 0.0625), ribbon, bevel=0.0, rot=(-70, 0, 0),
              name="RibbonTail")
    k.group("Body")
    return k, w, d, t


def build_tome_eibon(out_path):
    """The Book of Eibon in Gaspard du Nord's Norman-French: a heavy calf folio with iron corner bosses
    and two iron clasps across the fore-edge."""
    k = Kit()
    cover = mat("TomeEibonCalf", rough=0.72, tex=tex_leather("tome_eibon_calf", (0.105, 0.055, 0.030), (0.25, 0.14, 0.075), seed=33), normal_strength=0.8)
    spine = mat("TomeEibonSpine", rough=0.70, tex=tex_leather("tome_eibon_spine", (0.075, 0.040, 0.024), (0.19, 0.105, 0.058), seed=35), normal_strength=0.8)
    k, w, d, t = _tome(k, "eibon", cover, spine, (0.52, 0.07, 0.06), pages="Ivory", bands=5, board=0.010)
    iron = M("Iron")
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box((0.046, 0.004, 0.046), (sx * (w * 0.5 - 0.023), t + 0.0015, sz * (d * 0.5 - 0.023)), iron, bevel=0.001, name="CornerPlate")
            k.sphere(0.0095, (sx * (w * 0.5 - 0.024), t + 0.004, sz * (d * 0.5 - 0.024)), iron, scale=(1, 0.7, 1), segs=8, rings=5, name="CornerBoss")
    k.sphere(0.014, (0.006, t + 0.004, -0.030), iron, scale=(1, 0.6, 1), segs=10, rings=6, name="CentreBoss")
    for i in range(8):
        a = math.tau * i / 8
        k.box((0.004, 0.0025, 0.030), (0.006 + math.cos(a) * 0.030, t + 0.0012, -0.030 + math.sin(a) * 0.030), iron, bevel=0.0, rot=(0, -math.degrees(a) + 90, 0), name="BossRay")
    for sz in (-0.115, 0.115):
        k.box((0.090, 0.004, 0.022), (w * 0.5 - 0.045, t + 0.0018, sz), iron, bevel=0.001, name="ClaspStrap")
        k.box((0.005, t * 0.74, 0.022), (w * 0.5 + 0.0015, t * 0.60, sz), iron, bevel=0.001, name="ClaspFall")
        k.box((0.012, 0.014, 0.028), (w * 0.5 + 0.003, t * 0.22, sz), iron, bevel=0.002, name="ClaspCatch")
    return k.finish(out_path)


def build_tome_polar(out_path):
    """The polar survival compendium: a canvas-bound survey binder with a leather spine and strap,
    folded charts pushed in between its leaves."""
    k = Kit()
    cover = mat("TomePolarCanvas", rough=0.95, tex=tex_stained("tome_polar_canvas", (0.36, 0.33, 0.24), (0.56, 0.52, 0.40), (0.26, 0.24, 0.19), seed=37, threads=18, amount=0.35), normal_strength=0.9)
    spine = mat("TomePolarSpine", rough=0.66, tex=tex_leather("tome_polar_spine", (0.16, 0.090, 0.050), (0.31, 0.19, 0.105), seed=39))
    chart = mat("TomePolarChart", (0.70, 0.76, 0.78), rough=0.92)
    k, w, d, t = _tome(k, "polar", cover, spine, (0.80, 0.52, 0.10), bands=3, board=0.006)
    # folded charts standing proud of the fore-edge and the tail
    k.box((0.090, 0.006, 0.210), (w * 0.5 - 0.020, t * 0.52, -0.030), chart, bevel=0.001, rot=(0, 3, 0), name="FoldedChart")
    k.box((0.110, 0.005, 0.150), (w * 0.5 - 0.034, t * 0.34, 0.050), M("Paper"), bevel=0.001, rot=(0, -4, 0), name="FoldedChart")
    k.box((0.120, 0.004, 0.070), (-0.030, t * 0.66, -d * 0.5 + 0.014), chart, bevel=0.001, rot=(0, 2, 0), name="ChartTab")
    for i in range(3):
        k.box((0.0012, 0.0062, 0.150 - i * 0.03), (w * 0.5 + 0.0245, t * 0.52, -0.030), M("BookNavy"), bevel=0.0, name="ChartFoldLine")
        break
    # the strap round the middle with its brass roller buckle
    k.box((w + 0.006, 0.003, 0.026), (0.0, t + 0.0012, -0.020), spine, bevel=0.001, name="Strap")
    k.box((0.003, t + 0.004, 0.026), (w * 0.5 + 0.002, t * 0.5, -0.020), spine, bevel=0.001, name="StrapFall")
    k.torus(0.0125, 0.0022, (0.060, t + 0.0038, -0.020), M("Brass"), segs=4, tube=5, rot=(0, 45, 0), name="Buckle")
    k.box((0.004, 0.003, 0.026), (0.060, t + 0.004, -0.020), M("Brass"), bevel=0.0, name="BuckleTongue")
    k.box((0.150, 0.0016, 0.050), (0.0, t + 0.0006, -0.110), M("Ivory"), bevel=0.0, name="TitleLabel")
    return k.finish(out_path)


def build_tome_almanac(out_path):
    """The 1846 Newburyport & Innsmouth tidal almanac: a small blue-cloth volume, salt-stained and a
    little sprung, with a paper label and a tide table slipped inside."""
    k = Kit()
    cover = mat("TomeAlmanacCloth", rough=0.93, tex=tex_stained("tome_almanac_cloth", (0.075, 0.135, 0.26), (0.15, 0.25, 0.42), (0.66, 0.70, 0.72), seed=41, threads=30, amount=0.62), normal_strength=0.8)
    k, w, d, t = _tome(k, "almanac", cover, cover, (0.86, 0.84, 0.74), bands=0, board=0.004)
    k.box((0.090, 0.0014, 0.062), (0.004, t + 0.0005, -0.050), M("Paper"), bevel=0.0, name="TitleLabel")
    for i in range(3):
        k.box((0.062 - i * 0.012, 0.0006, 0.0050), (0.004, t + 0.0014, -0.066 + i * 0.014), M("BookBlack"), bevel=0.0, name="TitleLine")
    # the upper board has sprung with the damp, and a folded tide table shows at the fore-edge
    k.box((w * 0.60, 0.0030, d - 0.010), (w * 0.17, t + 0.0022, 0.0), cover, bevel=0.001, rot=(0, 0, 3.2), name="SprungBoard")
    k.box((0.050, 0.0030, 0.110), (w * 0.5 - 0.012, t * 0.55, 0.020), M("Ivory"), bevel=0.0005, rot=(0, -5, 0), name="TideTable")
    return k.finish(out_path)


def build_tome_drill(out_path):
    """Pabodie's rotary core-drill and blasting manual: a workshop copy in grey-green cloth, thumbed
    with grease, a blue-line sheet folded into it and a pair of brass dividers left on top."""
    k = Kit()
    cover = mat("TomeDrillCloth", rough=0.90, tex=tex_stained("tome_drill_cloth", (0.20, 0.25, 0.21), (0.34, 0.40, 0.34), (0.055, 0.050, 0.045), seed=45, threads=24, amount=0.70), normal_strength=0.8)
    spine = mat("TomeDrillSpine", rough=0.80, tex=tex_cloth("tome_drill_spine", (0.070, 0.070, 0.065), (0.15, 0.15, 0.14), threads=24, seed=49))
    blue = mat("TomeDrillBlueprint", (0.115, 0.235, 0.47), rough=0.88)
    k, w, d, t = _tome(k, "drill", cover, spine, (0.10, 0.22, 0.48), bands=0, board=0.005)
    k.box((0.120, 0.0014, 0.044), (0.006, t + 0.0005, -0.085), M("Ivory"), bevel=0.0, name="TitleLabel")
    k.box((0.100, 0.0040, 0.140), (w * 0.5 - 0.022, t * 0.50, -0.040), blue, bevel=0.0008, rot=(0, 4, 0), name="BlueLineSheet")
    k.box((0.0012, 0.0050, 0.120), (w * 0.5 + 0.0275, t * 0.50, -0.043), M("Paper"), bevel=0.0, rot=(0, 4, 0), name="SheetEdge")
    # brass dividers lying open across the cover
    brass = M("Brass")
    hx, hz = -0.050, 0.050
    for lean in (-13.0, 15.0):
        a = math.radians(lean + 60.0)
        ex, ez = hx + math.cos(a) * 0.150, hz - math.sin(a) * 0.150
        k.tube([(hx, t + 0.0050, hz), (hx + (ex - hx) * 0.7, t + 0.0045, hz + (ez - hz) * 0.7), (ex, t + 0.0030, ez)], 0.0030, brass, segs=6, radii=[0.0034, 0.0028, 0.0004], name="DividerLeg")
    k.cyl(0.0085, 0.0085, 0.0070, (hx, t + 0.0052, hz), brass, segs=12, name="DividerHinge")
    k.cyl(0.0034, 0.0034, 0.024, (hx - 0.012, t + 0.0052, hz + 0.014), brass, segs=6, rot=(90, 40, 0), name="DividerGrip")
    return k.finish(out_path)


def build_tome_von_junzt(out_path):
    """Von Junzt's Unausprechlichen Kulten, Düsseldorf 1839: a tall quarto in black leather, blind-tooled
    with a double frame, shut with an iron hasp."""
    k = Kit()
    cover = mat("TomeVonJunztLeather", rough=0.60, tex=tex_leather("tome_von_junzt_leather", (0.016, 0.015, 0.018), (0.085, 0.080, 0.090), seed=51), normal_strength=0.9)
    k, w, d, t = _tome(k, "von_junzt", cover, cover, (0.48, 0.05, 0.06), pages="Ivory", bands=5, board=0.008)
    iron = M("Iron")
    for inset, th in ((0.022, 0.0040), (0.036, 0.0022)):
        for sx in (-1, 1):
            k.box((th, 0.0020, d - inset * 2.0), (0.004 + sx * (w * 0.5 - inset - 0.004), t + 0.0006, 0.0), cover, bevel=0.0006, name="ToolingStile")
        for sz in (-1, 1):
            k.box((w - inset * 2.0 - 0.008, 0.0020, th), (0.004, t + 0.0006, sz * (d * 0.5 - inset)), cover, bevel=0.0006, name="ToolingRail")
    # the hasp across the fore-edge, and its lock plate on the upper board
    k.box((0.070, 0.0040, 0.030), (w * 0.5 - 0.035, t + 0.0018, 0.0), iron, bevel=0.001, name="HaspStrap")
    k.box((0.005, t * 0.80, 0.030), (w * 0.5 + 0.0015, t * 0.56, 0.0), iron, bevel=0.001, name="HaspFall")
    k.box((0.040, 0.0050, 0.046), (w * 0.5 - 0.086, t + 0.0022, 0.0), iron, bevel=0.0015, name="LockPlate")
    k.cyl(0.0050, 0.0050, 0.0030, (w * 0.5 - 0.086, t + 0.0050, 0.0), M("Soot"), segs=8, name="Keyhole")
    return k.finish(out_path)


# ===========================================================================
# Part 3: three field / companion figures
# ===========================================================================
def _scarf(k, sc, cloth, tail_side=1.0, tail_len=0.30):
    """A wool scarf wound once round the collar, one end hanging down the chest."""
    k.uv_scale = 9.0
    k.lathe([(0.060, 1.438), (0.086, 1.446), (0.094, 1.476), (0.086, 1.506), (0.064, 1.512), (0.056, 1.488)], (-0.006, 0.0, 0.0), cloth, segs=16, name="ScarfWrap")
    top = sc.torso(10.0 * tail_side, 1.44, 1.07)
    rings = []
    for i in range(6):
        t = i / 5.0
        y = 1.46 - tail_len * t
        p = sc.torso(11.0 * tail_side, max(y, sc.hem + 0.02), 1.085)
        cx = p[0] + 0.006
        rings.append([(cx - 0.008, y, p[2] - 0.040), (cx + 0.006, y, p[2] - 0.040), (cx + 0.008, y, p[2] + 0.040), (cx - 0.006, y, p[2] + 0.040)])
    k.loft(rings, cloth, "ScarfEnd", smooth=40.0)
    end = rings[-1]
    for j in range(6):
        k.box((0.005, 0.040, 0.005), (end[1][0], end[0][1] - 0.020, end[0][2] + 0.006 + j * 0.0136), cloth, bevel=0.0, name="ScarfFringe")
    return top


def build_zadok(out_path):
    """Old Zadok Allen of Innsmouth, ninety-six: a small, weathered fisherman in a yellow-ochre oilskin
    slicker and sou'wester, his white beard down over his collar, a brass harbour lantern in one hand
    and a bottle in the other. 1.70 m to the crown of the hat."""
    k = Kit()
    sc = Scholar(width=0.97, depth=0.99, hem=0.47, belly=0.006, jaw=0.96, open_front=0.42)
    m = _face_mats("Zadok", (0.68, 0.47, 0.38), (0.52, 0.34, 0.31), (0.66, 0.66, 0.64), (0.93, 0.93, 0.91), (0.34, 0.42, 0.44), (0.5, 0.5, 0.5))
    slicker = mat("ZadokSlicker", rough=0.74, tex=tex_leather("zadok_slicker", (0.40, 0.29, 0.065), (0.66, 0.52, 0.155), seed=63), normal_strength=0.6)
    m["coat"] = slicker
    m["vest"] = mat("ZadokJersey", rough=0.96, tex=tex_cloth("zadok_jersey", (0.055, 0.075, 0.115), (0.13, 0.165, 0.22), threads=12, seed=65), normal_strength=1.0)
    m["shirt"] = mat("ZadokShirt", rough=0.92, tex=tex_cloth("zadok_shirt", (0.34, 0.33, 0.30), (0.52, 0.51, 0.46), threads=30, seed=67))
    m["tie"] = mat("ZadokKerchief", rough=0.90, tex=tex_cloth("zadok_kerchief", (0.30, 0.060, 0.050), (0.47, 0.13, 0.10), threads=30, seed=69))
    m["trousers"] = mat("ZadokTrousers", rough=0.94, tex=tex_cloth("zadok_trousers", (0.085, 0.080, 0.070), (0.17, 0.165, 0.145), threads=18, seed=71))
    m["shoe"] = mat("ZadokSeaBoot", rough=0.62, tex=tex_leather("zadok_sea_boot", (0.020, 0.020, 0.022), (0.085, 0.085, 0.09), seed=73), normal_strength=0.4)
    brass = mat("ZadokBrass", (0.80, 0.63, 0.30), rough=0.34, metal=0.9)
    glow = mat("ZadokLanternGlow", (1.0, 0.72, 0.30), rough=0.25, emission=(1.0, 0.62, 0.20), em_strength=2.6)
    bottle = mat("ZadokBottle", (0.10, 0.20, 0.10), rough=0.14, alpha=0.82)

    _legs_and_trunk(k, sc, m, pocket_square=False)
    # tall sea boots over the trouser legs
    k.group("Body")
    for z in (0.088 * sc.w, -0.088 * sc.w):
        k.lathe([(0.076, 0.110), (0.082, 0.120), (0.086, 0.300), (0.090, 0.440), (0.086, 0.450), (0.080, 0.440)], (0.004, 0.0, z), m["shoe"], segs=14, name="SeaBootLeg")
    k.group("Rig_Torso")
    # storm collar turned up, and brass clips down the front
    k.lathe([(0.072, 1.430), (0.094, 1.440), (0.098, 1.500), (0.090, 1.512), (0.078, 1.500)], (-0.012, 0.0, 0.0), slicker, segs=16, rot=(0, -90, 0), arc=250.0, name="StormCollar")
    for by in (0.70, 0.86, 1.02, 1.18):
        p = sc.torso(sc.gap(by) + 3.0, by, 1.052)
        k.box((0.010, 0.022, 0.030), (p[0], by, p[2]), brass, bevel=0.002, name="SlickerClip")

    # right hand: the harbour lantern, carried low by its bail
    grip, _f = _bent_arm(k, sc, 1.0, (-0.035, 1.105, 0.228), (0.175, 1.010, 0.212), slicker, m["vest"], m["skin"], (0.0, -1.0, 0.0), curl=1.25)
    lx, ly, lz = grip[0] + 0.010, grip[1] - 0.045, grip[2]
    k.uv_scale = 10.0
    k.tube([(lx, ly + 0.012, lz - 0.050), (lx, ly + 0.040, lz - 0.026), (lx, ly + 0.048, lz), (lx, ly + 0.040, lz + 0.026), (lx, ly + 0.012, lz + 0.050)], 0.0030, brass, segs=5, name="LanternBail")
    top = ly + 0.012
    k.lathe([(0.0, 0.0), (0.012, 0.0), (0.016, -0.006), (0.030, -0.018), (0.052, -0.030), (0.054, -0.036), (0.046, -0.040), (0.0, -0.040)], (lx, top, lz), brass, segs=14, name="LanternCap")
    k.lathe([(0.040, -0.040), (0.044, -0.044), (0.046, -0.130), (0.040, -0.134)], (lx, top, lz), glow, segs=14, name="LanternGlass")
    for i in range(4):
        a = math.tau * i / 4 + math.pi / 4
        k.cyl(0.0024, 0.0024, 0.100, (lx + math.cos(a) * 0.049, top - 0.087, lz + math.sin(a) * 0.049), brass, segs=5, name="LanternGuard")
    for gy in (-0.064, -0.110):
        k.torus(0.049, 0.0022, (lx, top + gy, lz), brass, segs=16, tube=4, name="LanternGuardRing")
    k.lathe([(0.0, -0.134), (0.048, -0.134), (0.056, -0.142), (0.058, -0.172), (0.050, -0.180), (0.0, -0.180)], (lx, top, lz), brass, segs=14, name="LanternFont")
    # left hand at his side, round the neck of a bottle
    _hanging_arm(k, sc, -1.0, slicker, m["vest"], m["skin"], m["horn"])
    bz = -0.190 * sc.w + 0.026
    k.lathe([(0.0, 0.0), (0.030, 0.0), (0.033, 0.006), (0.033, 0.120), (0.022, 0.150), (0.012, 0.166), (0.012, 0.206), (0.015, 0.210), (0.015, 0.218), (0.0, 0.218)], (0.030, 0.540, bz), bottle,
            segs=12, name="Bottle")
    k.cyl(0.0105, 0.0105, 0.016, (0.030, 0.764, bz), mat("ZadokCork", (0.56, 0.42, 0.26), rough=0.9), segs=8, name="BottleCork")
    k.box((0.040, 0.050, 0.002), (0.030 + 0.033, 0.600, bz), mat("ZadokLabel", (0.78, 0.72, 0.56), rough=0.9), bevel=0.0, rot=(0, 90, 0), name="BottleLabel")

    _head(k, sc, m, hair="receding", beard="long", specs=None)
    # the sou'wester: a round crown, the brim short in front and long down the back of the neck
    k.uv_scale = 8.0
    k.sphere(0.102, (-0.006, 1.722, 0.0), slicker, scale=(1.04, 0.80, 0.90), segs=16, rings=10, name="SouwesterCrown")
    inner, outer = [], []
    for i in range(24):
        a = math.tau * i / 24
        ca, sa = math.cos(a), math.sin(a)
        back = max(0.0, -ca)
        reach = 0.060 + 0.070 * back ** 1.5 + 0.012 * (1.0 - abs(ca))
        inner.append((-0.006 + ca * 0.100, 1.716 + 0.004 * ca, sa * 0.088))
        outer.append((-0.006 + ca * (0.100 + reach), 1.700 - 0.090 * back ** 1.4 - 0.010 * (1.0 - abs(ca)), sa * (0.088 + reach * 0.86)))
    k.loft([inner, outer], slicker, "SouwesterBrim", cap_start=False, cap_end=False, smooth=80.0)
    k.loft([[(p[0], p[1] - 0.006, p[2]) for p in outer], [(p[0], p[1] - 0.006, p[2]) for p in inner]], m["trousers"], "SouwesterBrimUnder", cap_start=False, cap_end=False, smooth=80.0)
    k.tube([(0.030, 1.690, 0.082), (0.050, 1.560, 0.080), (0.074, 1.500, 0.040)], 0.0022, m["trousers"], segs=4, name="ChinTie")
    _stand(k, 1.700)
    return k.finish(out_path)


def build_armitage_field(out_path):
    """Dr. Henry Armitage dressed for the field: a heavy dark ulster buttoned across, a wool scarf, a
    grey homburg, his spectacles, a leather satchel on its strap, and the brass-capped phial of
    Ibn-Ghazi's powder held ready. 1.86 m to the crown of the hat."""
    k = Kit()
    sc = Scholar(width=1.06, depth=1.08, hem=0.44, belly=0.010, open_front=0.34)
    m = _face_mats("ArmitageField", (0.76, 0.60, 0.51), (0.60, 0.42, 0.39), (0.56, 0.56, 0.55), (0.86, 0.86, 0.84), (0.30, 0.38, 0.44), (0.80, 0.66, 0.36))
    ulster = mat("ArmitageFieldUlster", rough=0.95, tex=tex_tweed("armitage_field_ulster", (0.050, 0.048, 0.050), (0.150, 0.140, 0.135), seed=75), normal_strength=0.9)
    m["coat"] = ulster
    m["vest"] = mat("ArmitageFieldWaistcoat", rough=0.90, tex=tex_cloth("armitage_field_vest", (0.070, 0.072, 0.085), (0.150, 0.152, 0.170), threads=44, seed=77))
    m["trousers"] = mat("ArmitageFieldTrousers", rough=0.92, tex=tex_cloth("armitage_field_trousers", (0.058, 0.060, 0.072), (0.128, 0.130, 0.148), threads=40, seed=79))
    m["shirt"] = mat("ArmitageFieldShirt", rough=0.80, tex=tex_cloth("armitage_field_shirt", (0.72, 0.70, 0.64), (0.86, 0.85, 0.80), threads=48, seed=81))
    m["tie"] = mat("ArmitageFieldTie", rough=0.74, tex=tex_cloth("armitage_field_tie", (0.10, 0.12, 0.22), (0.19, 0.22, 0.36), threads=40, seed=83))
    m["shoe"] = mat("ArmitageFieldBoot", rough=0.50, tex=tex_leather("armitage_field_boot", (0.040, 0.030, 0.026), (0.13, 0.10, 0.085), seed=85), normal_strength=0.4)
    scarf = mat("ArmitageFieldScarf", rough=0.96, tex=tex_plaid("armitage_field_scarf", (0.20, 0.055, 0.055), (0.42, 0.15, 0.12), (0.62, 0.58, 0.46), seed=87), normal_strength=0.9)
    felt = mat("ArmitageFieldHomburg", rough=0.94, tex=tex_cloth("armitage_field_homburg", (0.16, 0.16, 0.165), (0.29, 0.29, 0.295), threads=50, seed=89))
    leather = mat("ArmitageFieldSatchel", rough=0.58, tex=tex_leather("armitage_field_satchel", (0.20, 0.115, 0.065), (0.36, 0.22, 0.125), seed=91))
    brass = mat("ArmitageFieldBrass", (0.84, 0.67, 0.32), rough=0.30, metal=0.9)
    amber = mat("ArmitageFieldPhial", (0.84, 0.47, 0.10), rough=0.10, alpha=0.60)
    dust = mat("ArmitageFieldPowder", (0.84, 0.82, 0.72), rough=0.95)

    _legs_and_trunk(k, sc, m, pocket_square=False)
    # the ulster's half-belt and a double row of horn buttons
    for by in (0.72, 0.90, 1.08):
        for side in (-1.0, 1.0):
            p = sc.torso(side * 13.0, by, 1.055)
            k.sphere(0.014, (p[0], by, p[2]), m["horn"], scale=(0.55, 1, 1), segs=8, rings=5, name="UlsterButton")
    belt = [sc.torso(110.0 + 140.0 * i / 10, 1.035, 1.035) for i in range(11)]
    k.tube(belt, 0.016, ulster, segs=6, name="HalfBelt")
    _scarf(k, sc, scarf, tail_side=-1.0, tail_len=0.34)
    # satchel on a cross strap, resting on his left hip
    k.uv_scale = 6.0
    strap = [sc.torso(a, 1.41 - 0.52 * i / 10, 1.07) for i, a in enumerate([160, 175, 190, 205, 220, 235, 248, 258, 265, 270, 272])]
    strap += [sc.torso(a, 0.90 + 0.50 * i / 8, 1.07) for i, a in enumerate([300, 330, 0, 30, 60, 90, 115, 135, 150])]
    k.tube(strap, 0.012, leather, segs=6, name="SatchelStrap", closed=True)
    sz = -0.215 * sc.w
    k.box((0.25, 0.21, 0.080), (-0.010, 0.840, sz), leather, bevel=0.022, name="Satchel")
    k.box((0.26, 0.11, 0.012), (-0.010, 0.905, sz - 0.043), leather, bevel=0.005, name="SatchelFlap")
    for bx in (-0.070, 0.050):
        k.box((0.024, 0.060, 0.010), (bx, 0.845, sz - 0.050), leather, bevel=0.003, name="SatchelBillet")
        k.box((0.030, 0.030, 0.012), (bx, 0.820, sz - 0.052), brass, bevel=0.004, name="SatchelBuckle")

    # right hand: the phial, held up and a little forward, thumb on the stopper
    grip, _f = _bent_arm(k, sc, 1.0, (-0.030, 1.105, 0.238), (0.150, 1.215, 0.170), ulster, m["shirt"], m["skin"], (-0.25, 0.25, -1.0), curl=1.05)
    px, py, pz = grip[0] + 0.014, grip[1] - 0.010, grip[2] - 0.004
    k.lathe([(0.0, 0.0), (0.016, 0.0), (0.020, 0.008), (0.020, 0.064), (0.016, 0.076), (0.009, 0.082), (0.009, 0.094), (0.0, 0.094)], (px, py, pz), amber, segs=6, smooth=None, name="Phial")
    k.lathe([(0.0, 0.004), (0.014, 0.004), (0.017, 0.010), (0.017, 0.046), (0.0, 0.050)], (px, py, pz), dust, segs=6, smooth=None, name="PhialPowder")
    k.lathe([(0.0, 0.0), (0.0085, 0.0), (0.0110, 0.008), (0.0110, 0.018), (0.0060, 0.024), (0.0, 0.024)], (px, py + 0.092, pz), brass, segs=10, name="PhialCap")
    _hanging_arm(k, sc, -1.0, ulster, m["shirt"], m["skin"], m["horn"])

    _head(k, sc, m, hair="receding", beard=True, specs="wire")
    # homburg: a creased crown with a bound, curled brim and a dark band
    k.uv_scale = 9.0
    k.lathe([(0.094, 1.722), (0.098, 1.730), (0.096, 1.790), (0.088, 1.826), (0.060, 1.846), (0.030, 1.836), (0.0, 1.822)], (-0.006, 0.0, 0.0), felt, segs=18, name="HomburgCrown")
    k.lathe([(0.097, 1.730), (0.100, 1.732), (0.100, 1.760), (0.097, 1.762)], (-0.006, 0.0, 0.0), m["trousers"], segs=18, name="HomburgBand")
    k.lathe([(0.094, 1.722), (0.130, 1.716), (0.152, 1.722), (0.160, 1.736), (0.154, 1.742), (0.146, 1.732), (0.128, 1.726), (0.094, 1.730)], (-0.006, 0.0, 0.0), felt, segs=20, name="HomburgBrim")
    _stand(k, 1.860)
    return k.finish(out_path)


def build_pabodie_field(out_path):
    """Prof. Frank H. Pabodie in his polar survey rig: a hide expedition coat lined and collared in
    shearling, a leather cap with snow goggles pushed up on it, brass survey calipers in one hand and
    a brass-bound core sample case in the other. 1.87 m to the top of the cap."""
    k = Kit()
    sc = Scholar(width=1.14, depth=1.15, hem=0.56, belly=0.024, jaw=1.07, open_front=0.55)
    m = _face_mats("PabodieField", (0.76, 0.50, 0.41), (0.60, 0.38, 0.34), (0.21, 0.17, 0.13), (0.42, 0.37, 0.31), (0.16, 0.20, 0.26), (0.62, 0.64, 0.66))
    hide = mat("PabodieFieldHide", rough=0.88, tex=tex_leather("pabodie_field_hide", (0.21, 0.135, 0.070), (0.40, 0.28, 0.155), seed=93), normal_strength=0.8)
    fleece = mat("PabodieFieldShearling", rough=0.98, tex=tex_cloth("pabodie_field_shearling", (0.58, 0.52, 0.40), (0.84, 0.79, 0.66), threads=9, seed=95), normal_strength=1.0)
    m["coat"] = hide
    m["lapel"] = fleece
    m["vest"] = mat("PabodieFieldJersey", rough=0.96, tex=tex_cloth("pabodie_field_jersey", (0.16, 0.17, 0.15), (0.29, 0.30, 0.27), threads=12, seed=97), normal_strength=1.0)
    m["shirt"] = mat("PabodieFieldFlannel", rough=0.94, tex=tex_plaid("pabodie_field_flannel", (0.105, 0.085, 0.070), (0.30, 0.215, 0.145), (0.34, 0.10, 0.07), seed=99))
    m["tie"] = m["vest"]
    m["trousers"] = mat("PabodieFieldTrousers", rough=0.95, tex=tex_cloth("pabodie_field_trousers", (0.13, 0.115, 0.085), (0.25, 0.225, 0.175), threads=16, seed=101), normal_strength=0.9)
    m["shoe"] = mat("PabodieFieldBoot", rough=0.66, tex=tex_leather("pabodie_field_boot", (0.085, 0.050, 0.030), (0.21, 0.125, 0.075), seed=103), normal_strength=0.5)
    cap = mat("PabodieFieldCap", rough=0.70, tex=tex_leather("pabodie_field_cap", (0.115, 0.070, 0.040), (0.25, 0.16, 0.090), seed=105))
    brass = mat("PabodieFieldBrass", (0.84, 0.67, 0.32), rough=0.30, metal=0.9)
    steel = mat("PabodieFieldSteel", (0.74, 0.77, 0.80), rough=0.32, metal=0.85)
    smoked = mat("PabodieFieldGoggleGlass", (0.10, 0.17, 0.13), rough=0.10, alpha=0.86)
    case_wood = mat("PabodieFieldCoreCase", rough=0.72, tex=tex_wood("pabodie_field_core_case", (0.20, 0.125, 0.065), (0.40, 0.27, 0.15), seed=107))

    _legs_and_trunk(k, sc, m, pocket_square=False)
    # felt-lined boots laced to the calf, with a fleece turn-over
    k.group("Body")
    for z in (0.088 * sc.w, -0.088 * sc.w):
        k.lathe([(0.078, 0.105), (0.084, 0.115), (0.088, 0.300), (0.090, 0.380), (0.084, 0.386)], (0.004, 0.0, z), m["shoe"], segs=14, name="BootLeg")
        k.lathe([(0.086, 0.372), (0.098, 0.378), (0.100, 0.412), (0.090, 0.420), (0.082, 0.408)], (0.004, 0.0, z), fleece, segs=14, name="BootCuff")
    k.group("Rig_Torso")
    # the shearling collar, a belt, and wooden toggles
    k.uv_scale = 6.0
    k.lathe([(0.068, 1.420), (0.100, 1.430), (0.116, 1.462), (0.112, 1.500), (0.088, 1.516), (0.070, 1.496)], (-0.010, 0.0, 0.0), fleece, segs=18, name="ShearlingCollar")
    belt = [sc.torso(sc.gap(0.98) + (360.0 - 2 * sc.gap(0.98)) * i / 24, 0.98, 1.035) for i in range(25)]
    k.tube(belt, 0.017, case_wood if False else m["shoe"], segs=6, name="CoatBelt")
    p = sc.torso(sc.gap(0.98) + 6.0, 0.98, 1.06)
    k.box((0.012, 0.050, 0.044), (p[0], 0.98, p[2]), brass, bevel=0.004, name="BeltBuckle")
    for by in (0.74, 1.14, 1.28):
        p = sc.torso(sc.gap(by) + 5.0, by, 1.06)
        k.cyl(0.008, 0.008, 0.044, (p[0], by, p[2]), mat("PabodieFieldToggle", (0.74, 0.66, 0.48), rough=0.5), segs=8, rot=(90, 0, 0), name="CoatToggle")

    # right hand: the big brass survey calipers, held up and open
    grip, _f = _bent_arm(k, sc, 1.0, (-0.040, 1.105, 0.250), (0.170, 1.130, 0.215), hide, fleece, m["skin"], (0.0, 0.30, -1.0), curl=1.1)
    hx, hy, hz = grip[0] + 0.020, grip[1] + 0.150, grip[2] - 0.010
    for lean in (-0.060, 0.060):
        k.tube([(hx, hy, hz), (hx + 0.010, hy - 0.110, hz + lean * 0.9), (hx + 0.016, hy - 0.200, hz + lean * 1.1), (hx + 0.012, hy - 0.270, hz + lean * 0.45)], 0.0050, brass, segs=6,
               radii=[0.0060, 0.0056, 0.0046, 0.0012], name="CaliperLeg")
    k.cyl(0.016, 0.016, 0.014, (hx, hy, hz), brass, segs=12, rot=(0, 0, 90), name="CaliperHinge")
    k.cyl(0.0050, 0.0050, 0.034, (hx, hy + 0.026, hz), steel, segs=6, name="CaliperStem")
    k.tube([(hx + 0.012, hy - 0.130, hz - 0.060), (hx + 0.014, hy - 0.150, hz), (hx + 0.012, hy - 0.130, hz + 0.060)], 0.0026, steel, segs=5, name="CaliperArc")
    # left hand: the core sample case, carried by its handle
    _hanging_arm(k, sc, -1.0, hide, fleece, m["skin"], m["horn"])
    cz = -0.190 * sc.w - 0.006
    k.uv_scale = 6.0
    k.tube([(-0.040, 0.640, cz), (-0.034, 0.700, cz), (0.014, 0.722, cz), (0.062, 0.700, cz), (0.068, 0.640, cz)], 0.0065, m["shoe"], segs=6, name="CaseHandle")
    k.box((0.400, 0.170, 0.110), (0.014, 0.555, cz), case_wood, bevel=0.008, name="CoreCase")
    k.box((0.404, 0.010, 0.114), (0.014, 0.596, cz), brass, bevel=0.002, name="CaseLidBand")
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.box((0.034, 0.034, 0.116), (0.014 + sx * 0.186, 0.555 + sy * 0.071, cz), brass, bevel=0.004, name="CaseCorner")
        k.box((0.022, 0.034, 0.008), (0.014 + sx * 0.090, 0.596, cz - 0.058), brass, bevel=0.003, name="CaseLatch")
    k.box((0.120, 0.050, 0.003), (0.014, 0.540, cz - 0.0565), mat("PabodieFieldCaseLabel", (0.80, 0.74, 0.58), rough=0.9), bevel=0.0, name="CaseLabel")

    _head(k, sc, m, hair="cropped", moustache=True, specs=None)
    # leather cap with fleece band and ear flaps, and the snow goggles pushed up on the brow
    k.uv_scale = 9.0
    k.sphere(0.103, (-0.008, 1.716, 0.0), cap, scale=(1.02, 0.86, 0.90), segs=16, rings=10, name="CapCrown")
    k.lathe([(0.098, 1.692), (0.110, 1.698), (0.112, 1.728), (0.102, 1.738), (0.094, 1.722)], (-0.008, 0.0, 0.0), fleece, segs=18, name="CapBand")
    for sz in (1.0, -1.0):
        k.box((0.070, 0.090, 0.016), (-0.014, 1.650, sz * 0.094), cap, bevel=0.007, rot=(4 * sz, 0, 0), name="EarFlap")
        k.box((0.062, 0.080, 0.008), (-0.014, 1.650, sz * 0.086), fleece, bevel=0.003, rot=(4 * sz, 0, 0), name="EarFlapLining")
        gz = 0.036 * sz
        k.cyl(0.026, 0.026, 0.016, (0.104, 1.722, gz), steel, segs=12, rot=(0, -12 * sz, 78), name="GoggleCup")
        k.cyl(0.021, 0.021, 0.004, (0.113, 1.724, gz * 1.04), smoked, segs=12, rot=(0, -12 * sz, 78), name="GoggleGlass")
    k.box((0.010, 0.010, 0.022), (0.108, 1.722, 0.0), m["shoe"], bevel=0.003, name="GoggleBridge")
    k.torus(0.111, 0.006, (-0.008, 1.724, 0.0), m["shoe"], segs=20, tube=5, name="GoggleStrap")
    _stand(k, 1.870)
    return k.finish(out_path)
