"""
Storefront key art for Notes from the Northwing - rendered in Blender from the game's own models.

WHAT THIS MAKES (all five files in docs/storefront/):
    steam_main_capsule_616x353.png      Steam main capsule   (title on the left)
    steam_header_capsule_460x215.png    Steam header capsule (two-line title on the left)
    steam_small_capsule_231x87.png      Steam small capsule  (bold title on the left)
    steam_library_hero_3840x1240.png    Steam library hero   (no text)
    itch_cover_630x500.png              itch.io cover        (title at the top)

HOW TO RUN IT (from the project folder, takes a few minutes):
    blender -b -P blender/render_storefront.py

    Useful extras, written after a lone "--":
      -- --only main,itch      make just some of them (names: main, header, small, hero, itch)
      -- --preview             quick small test renders (does NOT touch docs/storefront/)
      -- --work SOME/FOLDER    where the big "master" renders and previews are kept
                               (default: a "northwing_storefront" folder in the system temp folder)
      -- --no-title            leave the lettering off (handy if you want to add your own)

    Running it again always gives the same pictures: nothing in here is random without a fixed seed.

WHAT IS IN THE PICTURES
    Scene 1 "Watch-Fire Ridge" (the three Steam capsules and the hero): Prof. Dyer (char_dyer.glb)
    on a snow ridge with his lantern, head-lamp and folding camera, a drowned Innsmouth house
    (prop_innsmouth_gambrel_facade.glb) and tilted steeple, the standing stones of Dunwich
    (prop_dunwich_monolith.glb), the mountains from env_camp.glb, and the octagonal Black Stone
    with its crimson watch-fire.
    Scene 2 "Northwing Study" (the itch.io cover): the Study desk (prop_campus_desk.glb) with its
    green banker's lamp, the globe, radio and bookcase, an open field journal, the folding camera,
    the red-string corkboard and a rain-streaked gothic window with the Black Stone in the storm.

    Things the game has no model for (the Black Stone, brazier, steeple, folding camera, journal,
    corkboard, gothic window, rocks) are modelled right here in the same chunky style as the other
    build_*.py scripts. They are for these pictures only and are NOT added to the game.

THE LOOK
    EEVEE, flat hard-stepped cel shading with crushed ink shadows (no soft bounce light), black
    Freestyle ink outlines about 1.5-2 px wide at the final size, a little 1931 pulp-paper grain,
    then the lettering. See storefront_kit.py for how, and for which font is used.
"""

import math
import os
import random
import sys
import tempfile

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import storefront_kit as sk                      # noqa: E402
from campus_palette import M                     # noqa: E402
from northwing_kit import Kit, gothic_arch, arch_band   # noqa: E402

ROOT = os.path.dirname(HERE)
MODELS = os.path.join(ROOT, "assets", "models")
OUT_DIR = os.path.join(ROOT, "docs", "storefront")

# name: (scene, file name, final size, how many times bigger the master render is)
OUTPUTS = {
    "main":   (1, "steam_main_capsule_616x353.png", (616, 353), 4),
    "header": (1, "steam_header_capsule_460x215.png", (460, 215), 4),
    "small":  (1, "steam_small_capsule_231x87.png", (231, 87), 6),
    "hero":   (1, "steam_library_hero_3840x1240.png", (3840, 1240), 1),
    "itch":   (2, "itch_cover_630x500.png", (630, 500), 3),
}
INK_PX = 1.7        # outline weight in pixels at the final size (the hero uses HERO_INK_PX)
HERO_INK_PX = 4.0   # the hero is shown huge, so its line is drawn thicker in its own pixels


# ---------------------------------------------------------------------------
# Small modelling helpers (Blender space: x right, y away from camera, z up)
# ---------------------------------------------------------------------------
def _mesh_obj(name, bm, mats):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def rock(name, center, size, seed, mats, points=22, flat_top=None, snow_dot=0.55, jag=1.0):
    """A chunky faceted boulder (convex hull of random points). Upward faces get mats[1] (snow)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    for _ in range(points):
        v = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
        if v.length > 1.0:
            v.normalize()
        v *= rng.uniform(1.0 - 0.35 * jag, 1.0)
        z = v.z * size[2]
        if flat_top is not None:
            z = min(z, flat_top)
        bm.verts.new((center[0] + v.x * size[0], center[1] + v.y * size[1], center[2] + z))
    bmesh.ops.convex_hull(bm, input=list(bm.verts))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = False
        f.material_index = 1 if (len(mats) > 1 and f.normal.z > snow_dot) else 0
    return _mesh_obj(name, bm, mats)


def peak(name, center, radius, height, seed, mats, sides=7, snow_from=0.55):
    """A jagged mountain / islet: a crooked cone whose upper part carries snow."""
    rng = random.Random(seed)
    bm = bmesh.new()
    rings = []
    levels = [(0.0, 1.0), (0.35, 0.72), (0.62, 0.42), (0.84, 0.18)]
    for (t, rr) in levels:
        ring = []
        for i in range(sides):
            a = math.tau * (i + rng.uniform(-0.25, 0.25)) / sides
            r = radius * rr * rng.uniform(0.75, 1.15)
            ring.append(bm.verts.new((center[0] + math.cos(a) * r, center[1] + math.sin(a) * r, center[2] + height * t * rng.uniform(0.9, 1.1))))
        rings.append(ring)
    tip = bm.verts.new((center[0] + rng.uniform(-0.1, 0.1) * radius, center[1], center[2] + height))
    for k in range(len(rings) - 1):
        for i in range(sides):
            j = (i + 1) % sides
            f = bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
            f.material_index = 1 if (len(mats) > 1 and levels[k][0] >= snow_from and (i + seed) % 3 != 0) else 0
    for i in range(sides):
        f = bm.faces.new((rings[-1][i], rings[-1][(i + 1) % sides], tip))
        f.material_index = 1 if len(mats) > 1 and (i + seed) % 4 != 0 else 0
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) == 4 and (f.index + seed) % 2 == 0])
    return _mesh_obj(name, bm, mats)


def quad_plane(name, corners, material):
    bm = bmesh.new()
    bm.faces.new([bm.verts.new(c) for c in corners])
    return _mesh_obj(name, bm, [material])


def kit_part(k, name, builder, **place):
    """Model something with the game's kit (game space, y up) and hang it under one empty."""
    k.group(name)
    builder(k)
    objs = list(k.groups[name])
    return sk.group_objects(name, objs, **place)


def set_world_sky(build_nodes):
    """World that the CAMERA sees as a painted sky but that lights nothing (no ambient bounce)."""
    sc = bpy.context.scene
    w = bpy.data.worlds.new("Sky")
    w.use_nodes = True
    sc.world = w
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    lp = nt.nodes.new("ShaderNodeLightPath")
    mix = nt.nodes.new("ShaderNodeMixShader")
    dark = nt.nodes.new("ShaderNodeBackground")
    dark.inputs["Color"].default_value = (0, 0, 0, 1)
    sky = nt.nodes.new("ShaderNodeBackground")
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs[0])
    nt.links.new(dark.outputs[0], mix.inputs[1])
    nt.links.new(sky.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    col = build_nodes(nt)
    nt.links.new(col, sky.inputs["Color"])


def banded_sky(nt, bands, noise_scale=(2.2, 2.2, 9.0), noise_amp=0.30, tilt=0.0, detail=3.0):
    """Stepped sky: flat colour bands by height, torn into cloud shapes by stretched noise.
    bands: [(position 0..1, sRGB colour), ...] from the horizon up."""
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = noise_scale
    mp.inputs["Rotation"].default_value = (0.0, tilt, 0.0)
    nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"])
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 1.0
    nz.inputs["Detail"].default_value = detail
    nz.inputs["Roughness"].default_value = 0.55
    nt.links.new(mp.outputs["Vector"], nz.inputs["Vector"])
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY_ADD"
    nt.links.new(nz.outputs["Fac"], mul.inputs[0])
    mul.inputs[1].default_value = noise_amp
    nt.links.new(sep.outputs["Z"], mul.inputs[2])
    sub = nt.nodes.new("ShaderNodeMath")
    sub.operation = "SUBTRACT"
    nt.links.new(mul.outputs[0], sub.inputs[0])
    sub.inputs[1].default_value = noise_amp * 0.5
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    els = ramp.color_ramp.elements
    els[0].position, els[0].color = bands[0][0], sk.srgb(*bands[0][1])
    els[1].position, els[1].color = bands[1][0], sk.srgb(*bands[1][1])
    for (p, c) in bands[2:]:
        e = els.new(p)
        e.color = sk.srgb(*c)
    nt.links.new(sub.outputs[0], ramp.inputs["Fac"])
    return ramp.outputs["Color"]


# ---------------------------------------------------------------------------
# Props modelled for the shots (game space inside the builders: x right, y up, z toward camera)
# ---------------------------------------------------------------------------
def build_folding_camera(k):
    """1920s folding bellows camera, bed dropped open, lens standard pulled forward (+x)."""
    leather = sk.flat_material("CamLeather", (0.16, 0.10, 0.07))
    bellows = sk.flat_material("CamBellows", (0.30, 0.10, 0.08))
    brass = sk.flat_material("CamBrass", (0.80, 0.62, 0.28))
    steel = sk.flat_material("CamSteel", (0.55, 0.58, 0.60))
    glass = sk.flat_material("CamLens", (0.10, 0.16, 0.22))
    # body (film box) standing upright, back toward -x
    k.box((0.050, 0.200, 0.110), (0.0, 0.100, 0.0), leather, bevel=0.010, name="CamBody")
    k.box((0.012, 0.176, 0.090), (-0.030, 0.100, 0.0), brass, bevel=0.003, name="CamBackFrame")
    # dropped bed (the door the lens rides out on)
    k.box((0.180, 0.012, 0.104), (0.110, 0.012, 0.0), leather, bevel=0.004, name="CamBed")
    for z in (-0.036, 0.036):
        k.box((0.170, 0.006, 0.006), (0.112, 0.022, z), steel, bevel=0.001, name="CamRail")
    # pleated bellows: stacked frames shrinking toward the lens
    n = 7
    for i in range(n):
        t = i / (n - 1)
        s = 0.150 - 0.070 * t
        big = i % 2 == 0
        k.box((0.016, s * (1.0 if big else 0.86), s * 0.62 * (1.0 if big else 0.84)), (0.034 + 0.017 * i, 0.105, 0.0), bellows, bevel=0.002, segs=1, name="CamPleat")
    # lens standard, shutter and lens
    k.box((0.010, 0.110, 0.074), (0.160, 0.100, 0.0), steel, bevel=0.003, name="CamStandard")
    k.cyl(0.034, 0.034, 0.016, (0.172, 0.105, 0.0), brass, segs=16, rot=(0, 0, 90), bevel=0.003, name="CamShutter")
    k.cyl(0.022, 0.020, 0.018, (0.186, 0.105, 0.0), leather, segs=14, rot=(0, 0, 90), name="CamBarrel")
    k.cyl(0.016, 0.016, 0.004, (0.196, 0.105, 0.0), glass, segs=14, rot=(0, 0, 90), name="CamGlass")
    # struts, viewfinder, winding key
    for z in (-0.050, 0.050):
        k.tube([(0.028, 0.060, z), (0.150, 0.026, z)], 0.0035, steel, segs=5, name="CamStrut")
    k.box((0.022, 0.022, 0.022), (0.150, 0.172, 0.022), brass, bevel=0.003, name="CamFinder")
    k.cyl(0.012, 0.012, 0.010, (0.0, 0.206, 0.030), brass, segs=10, name="CamKey")
    # carrying strap
    k.tube([(-0.005, 0.195, -0.058), (-0.01, 0.26, -0.075), (-0.01, 0.30, 0.0), (-0.01, 0.26, 0.075), (-0.005, 0.195, 0.058)], 0.006, leather, segs=5, name="CamStrap")


def build_steeple(k):
    """A weather-boarded Innsmouth church steeple with a stub of its nave. Stands on y=0."""
    board = sk.flat_material("SteepleBoard", (0.42, 0.44, 0.42))
    trim = sk.flat_material("SteepleTrim", (0.60, 0.62, 0.58))
    roof = sk.flat_material("SteepleShingle", (0.13, 0.15, 0.17))
    void = sk.flat_material("SteepleVoid", (0.02, 0.025, 0.03), emit=True)
    # nave stub
    k.box((7.0, 5.0, 4.6), (4.6, 2.5, 0.0), board, bevel=0.05, name="Nave")
    k.extrude([(-2.7, 0.0), (0.0, 2.7), (2.7, 0.0)], 7.4, (4.6, 5.0, 0.0), roof, bevel=0.04, rot=(0, 90, 0), name="NaveRoof")
    for x in (2.6, 4.4, 6.2):
        k.extrude(gothic_arch(0.36, 1.5, steps=5), 0.2, (x, 1.6, 2.32), void, bevel=0.0, name="NaveWindow")
    # tower
    k.box((3.0, 9.0, 3.0), (0.0, 4.5, 0.0), board, bevel=0.05, name="Tower")
    k.box((3.3, 0.35, 3.3), (0.0, 9.0, 0.0), trim, bevel=0.04, name="TowerCornice")
    k.extrude(gothic_arch(0.55, 1.8, steps=6), 0.2, (0.0, 0.0, 1.52), void, bevel=0.0, name="TowerDoor")
    k.cyl(0.42, 0.42, 0.2, (0.0, 6.4, 1.52), void, segs=12, rot=(90, 0, 0), name="TowerRose")
    # belfry with louvred openings
    k.box((2.4, 2.6, 2.4), (0.0, 10.4, 0.0), board, bevel=0.04, name="Belfry")
    for (dx, dz, ry) in ((0, 1.22, 0), (1.22, 0, 90), (0, -1.22, 0), (-1.22, 0, 90)):
        k.extrude(gothic_arch(0.42, 1.0, steps=5), 0.12, (dx, 9.55, dz), void, bevel=0.0, rot=(0, ry, 0), name="BelfryOpening")
    k.box((2.8, 0.3, 2.8), (0.0, 11.75, 0.0), trim, bevel=0.04, name="BelfryCornice")
    # spire and cross
    k.cyl(1.62, 0.04, 8.2, (0.0, 16.0, 0.0), roof, segs=4, rot=(0, 45, 0), smooth=None, name="Spire")
    k.box((0.12, 1.5, 0.12), (0.0, 20.6, 0.0), trim, bevel=0.01, name="CrossPost")
    k.box((0.80, 0.12, 0.12), (0.0, 20.9, 0.0), trim, bevel=0.01, name="CrossBar")


def build_black_stone(k):
    """The octagonal Black Stone of Stregoicavar: a tapering eight-sided monolith. Stands on y=0."""
    stone = sk.flat_material("BlackStone", (0.20, 0.23, 0.27))
    band = sk.flat_material("BlackStoneBand", (0.045, 0.05, 0.06))
    k.cyl(3.5, 3.3, 1.2, (0.0, 0.6, 0.0), stone, segs=8, rot=(0, 22.5, 0), smooth=None, name="StonePlinth")
    k.cyl(2.75, 2.0, 22.0, (0.0, 12.2, 0.0), stone, segs=8, rot=(0, 22.5, 0), smooth=None, name="StoneShaft")
    k.cyl(2.0, 0.0, 3.4, (0.0, 24.9, 0.0), stone, segs=8, rot=(0, 22.5, 0), smooth=None, name="StoneCap")
    for (y, r) in ((5.0, 2.66), (15.5, 2.36)):
        k.cyl(r, r - 0.03, 0.5, (0.0, y, 0.0), band, segs=8, rot=(0, 22.5, 0), smooth=None, name="StoneBand")


def build_brazier(k):
    """Iron watch-fire brazier on three legs, heaped with flame. Stands on y=0, about 5 m tall."""
    iron = sk.flat_material("BrazierIron", (0.06, 0.06, 0.065))
    fire_dark = sk.flat_material("FireCrimson", (0.80, 0.10, 0.07), emit=True)
    fire_mid = sk.flat_material("FireScarlet", (0.96, 0.24, 0.10), emit=True)
    fire_hot = sk.flat_material("FireAmber", (1.0, 0.62, 0.22), emit=True)
    k.lathe([(0.0, 1.5), (0.6, 1.5), (1.5, 2.1), (1.75, 2.6), (1.6, 2.6), (0.0, 2.2)], (0, 0, 0), iron, segs=10, smooth=None, name="BrazierBowl")
    for i in range(3):
        a = math.tau * i / 3 + 0.4
        k.tube([(math.cos(a) * 1.7, 0.0, math.sin(a) * 1.7), (math.cos(a) * 0.9, 1.7, math.sin(a) * 0.9)], 0.12, iron, segs=5, name="BrazierLeg")
    # tongues of flame: crooked cones, dark outside, hot core
    rng = random.Random(8)
    for i in range(7):
        a = math.tau * i / 7
        r = 0.85
        h = rng.uniform(1.8, 3.4)
        k.cyl(0.55, 0.0, h, (math.cos(a) * r, 2.5 + h * 0.5, math.sin(a) * r), fire_dark, segs=5, rot=(rng.uniform(-14, 14), rng.uniform(0, 90), rng.uniform(-14, 14)), smooth=None, name="FlameOuter")
    for i in range(4):
        a = math.tau * i / 4 + 0.6
        h = rng.uniform(1.6, 2.6)
        k.cyl(0.5, 0.0, h, (math.cos(a) * 0.4, 2.5 + h * 0.5, math.sin(a) * 0.4 + 0.5), fire_mid, segs=5, rot=(rng.uniform(-8, 8), 0, rng.uniform(-8, 8)), smooth=None, name="FlameMid")
    k.cyl(0.42, 0.0, 1.5, (0.0, 3.1, 1.0), fire_hot, segs=5, smooth=None, name="FlameCore")


# ---------------------------------------------------------------------------
# Scene 1 - Watch-Fire Ridge
# ---------------------------------------------------------------------------
STONE_AT = Vector((30.0, 92.0, -3.0))     # foot of the Black Stone
FIGURE_AT = Vector((0.0, 0.0, 0.0))


def pose_dyer(root, nodes):
    """Stand Prof. Dyer on the ridge: lantern raised in the near hand, folding camera in the other."""
    def turn(name, x=0.0, y=0.0, z=0.0):
        o = nodes.get(name)
        if o is None:
            return
        o.rotation_mode = "XYZ"
        o.rotation_euler = (math.radians(x), math.radians(y), math.radians(z))

    turn("Rig_ArmFront", y=-48.0, x=-12.0)       # near arm lifted forward and a little out
    turn("Rig_ElbowFront", y=-34.0)
    turn("Rig_ArmBack", y=-16.0, x=8.0)
    turn("Rig_ElbowBack", y=-30.0)
    turn("Rig_HipFront", y=-14.0)                 # a braced stride
    turn("Rig_KneeFront", y=16.0)
    turn("Rig_HipBack", y=12.0)
    turn("Rig_KneeBack", y=6.0)
    turn("Rig_Head", z=-8.0, y=-4.0)
    bpy.context.view_layer.update()
    # the ice axe leaves his hand; the belt lantern goes there instead, hanging plumb
    pick = nodes.get("Rig_IcePick")
    lantern = nodes.get("Rig_BeltLantern")
    hand = pick.matrix_world.translation.copy() if pick else None
    if pick:
        for o in sk.descendants(pick):
            o.hide_render = True
    cam = nodes.get("Rig_FieldCamera")
    if cam:
        for o in sk.descendants(cam):
            o.hide_render = True
    return hand, lantern


def build_scene_1():
    k = Kit()                                  # fresh empty file + the game's modelling kit
    sc = sk.setup_render()
    look = sk.Look(
        key_mid=(0.27, 0.40, 0.47), key_lit=(0.80, 0.93, 1.00), t_mid=0.05, t_lit=0.42,
        warm=(1.00, 0.66, 0.30), warm_hot=(1.00, 0.88, 0.58), t_warm=0.10, t_warm_hot=0.75,
        accent=(0.60, 0.06, 0.05), accent_hot=(0.93, 0.17, 0.09), t_acc=0.10, t_acc_hot=0.70,
        fog=(0.12, 0.23, 0.28),
    )
    snow = sk.flat_material("RidgeSnow", (0.86, 0.90, 0.90))
    basalt = sk.flat_material("RidgeBasalt", (0.30, 0.36, 0.40))
    black = sk.flat_material("CliffInk", sk.INK, emit=True)
    isle = sk.flat_material("IsleRock", (0.16, 0.19, 0.22))
    sea = sk.flat_material("SeaInk", (0.045, 0.085, 0.105), emit=True)
    foam = sk.flat_material("SeaFoam", (0.42, 0.58, 0.60), emit=True)
    foam_dim = sk.flat_material("SeaFoamDim", (0.10, 0.19, 0.23), emit=True)

    # --- the ridge under his boots ------------------------------------------------------
    ridge = [
        rock("RidgeSlab", (0.1, 0.3, -1.1), (1.9, 1.8, 3.2), 3, [basalt, snow], flat_top=1.1, points=40),
        rock("RidgeStepR", (1.9, 0.5, -2.2), (1.2, 1.4, 1.6), 5, [basalt, snow], points=18),
        rock("RidgeStepR2", (2.9, 1.6, -3.6), (1.4, 1.6, 1.7), 9, [basalt, snow], points=18),
        rock("RidgeFront", (1.7, -1.0, -1.1), (0.9, 0.7, 1.3), 12, [basalt, snow], points=16),
        rock("RidgeFrontL", (-1.5, -1.2, -0.75), (0.9, 0.8, 1.4), 14, [basalt, snow], points=16),
        rock("RidgeBackL", (-1.7, 0.5, -0.55), (0.9, 1.2, 1.5), 21, [basalt, snow], points=16),
        rock("RidgeHighL", (-2.4, 0.9, 0.7), (0.8, 1.1, 1.3), 23, [basalt, snow], points=14),
        rock("RidgeTopL", (-2.9, 1.3, 2.2), (0.8, 1.1, 1.0), 27, [basalt, snow], points=14),
        # drifted snow lying on the rock
        rock("DriftA", (0.2, 0.1, 0.0), (1.5, 1.1, 0.10), 51, [snow], points=18),
        rock("DriftB", (-1.1, 0.3, 0.12), (0.7, 0.8, 0.22), 53, [snow], points=14),
        rock("DriftC", (1.25, -0.5, -0.20), (0.6, 0.5, 0.20), 55, [snow], points=12),
        rock("DriftD", (1.7, -1.0, 0.12), (0.6, 0.45, 0.14), 57, [snow], points=12),
        rock("DriftE", (-1.5, -1.2, 0.55), (0.6, 0.5, 0.16), 59, [snow], points=12),
    ]
    # --- the black cliff that swallows the left of the frame --------------------------------
    cliff = [
        rock("CliffA", (-6.2, 1.6, 1.0), (4.3, 3.0, 9.0), 31, [black], points=26),
        rock("CliffB", (-5.6, 1.0, 5.2), (4.6, 3.0, 4.0), 33, [black], points=20),
        rock("CliffC", (-30.0, 2.0, 0.0), (20.0, 6.0, 16.0), 35, [black], points=12),
        rock("CliffD", (-5.2, -0.6, -3.0), (3.4, 2.0, 3.0), 37, [black], points=18),
    ]
    # a flat black cut-out close to the lens: the hard-edged shadow shape the title sits on
    edge = [(1.75, -0.42), (1.52, -0.50), (1.44, -0.63), (1.22, -0.66), (1.12, -0.80), (0.86, -0.75), (0.72, -0.92),
            (0.52, -0.87), (0.36, -1.02), (0.10, -1.00)]
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((-9.0, -3.0, 0.10)), bm.verts.new((-9.0, -3.0, 1.75))] + [bm.verts.new((x, -3.0, z)) for (z, x) in edge])
    cliff.append(_mesh_obj("CliffCutOut", bm, [black]))
    sk.move_to(cliff, "NoInk")

    # --- sea ---------------------------------------------------------------------------------
    sea_z = -6.5
    quad_plane("Sea", [(-600, -40, sea_z), (900, -40, sea_z), (900, 900, sea_z), (-600, 900, sea_z)], sea)
    rng = random.Random(4)
    crests = []
    for i in range(150):
        y = rng.uniform(1.0, 1.0) * (6.0 + (rng.random() ** 1.6) * 150.0)
        x = rng.uniform(-6.0, 8.0 + y * 0.9)
        ln = rng.uniform(0.8, 2.6) * (1.0 + y * 0.035)
        wd = ln * rng.uniform(0.10, 0.22)
        near = y < 45
        m = foam if (near and rng.random() < 0.55) else foam_dim
        skew = rng.uniform(-0.3, 0.3) * wd
        crests.append(quad_plane("Crest", [(x - ln, y + skew, sea_z + 0.03), (x - ln * 0.2, y - wd, sea_z + 0.03), (x + ln, y - skew, sea_z + 0.03), (x + ln * 0.3, y + wd, sea_z + 0.03)], m))
    sk.move_to(crests, "NoInk")

    # --- Prof. Dyer (the game's own model) -----------------------------------------------
    dyer, dn = sk.load_glb(MODELS, "char_dyer", loc=FIGURE_AT, rot_z=-38.0)
    hand, lantern = pose_dyer(dyer, dn)
    lantern_at = None
    if hand is not None and lantern is not None:
        s = 1.9
        wm = lantern.matrix_world.copy()
        lantern.parent = None
        # hang the lantern from the hand: its bail sits ~0.08 m above the lantern node origin
        lantern.matrix_world = Matrix.Translation(hand + Vector((0.02, -0.02, -0.03))) @ Matrix.Rotation(math.radians(-38.0), 4, "Z") @ Matrix.Scale(s, 4)
        lantern_at = hand + Vector((0.02, -0.02, -0.03 - 0.10 * s))
    camera_prop = kit_part(k, "FoldingCamera", build_folding_camera)
    back_hand = None
    eb = dn.get("Rig_ElbowBack")
    if eb is not None:
        bpy.context.view_layer.update()
        back_hand = eb.matrix_world @ Vector((0.0, 0.0, -0.33))
    if back_hand is not None:
        camera_prop.location = back_hand + Vector((0.05, -0.04, -0.36))
        camera_prop.rotation_euler = (0.0, 0.0, math.radians(-62.0))
        camera_prop.scale = (1.2, 1.2, 1.2)

    # --- drowned Innsmouth: tilted steeple (modelled) + the game's gambrel house ---------------
    kit_part(k, "Steeple", build_steeple, loc=(8.8, 50.0, sea_z - 7.5), rot=(4.0, 12.0, 28.0), scale=1.0, fog=0.10)
    sk.load_glb(MODELS, "prop_innsmouth_gambrel_facade", loc=(19.0, 60.0, sea_z - 6.2), scale=1.7, fog=0.14,
                rot=(math.radians(-6.0), math.radians(9.0), math.radians(-24.0)))

    # --- the Black Stone on its islet, the watch-fire, the ring of standing stones ---------
    sx, sy, sz = STONE_AT
    kit_part(k, "BlackStone", build_black_stone, loc=(sx, sy, sz), rot=(0, 0, 8.0), scale=1.0, fog=0.0)
    kit_part(k, "Brazier", build_brazier, loc=(sx - 7.0, sy - 6.0, sz - 0.4), rot=(0, 0, 0), scale=1.7)
    islet = [
        rock("IsletA", (sx, sy, sz - 5.0), (17.0, 12.0, 6.5), 41, [isle], points=26),
        rock("IsletB", (sx - 14.0, sy - 4.0, sz - 6.0), (10.0, 8.0, 4.4), 43, [isle], points=18),
        rock("IsletC", (sx + 15.0, sy - 2.0, sz - 5.5), (11.0, 9.0, 4.6), 45, [isle], points=18),
        rock("IsletD", (sx - 5.0, sy - 9.0, sz - 4.6), (7.0, 5.0, 3.6), 47, [isle], points=16),
    ]
    for o in islet:
        o["nw_fog"] = 0.12
    for i, (dx, dy, s, rz) in enumerate([(7.0, -10.0, 2.4, 20.0), (12.5, -8.5, 2.3, 200.0), (19.5, -3.0, 2.8, 100.0), (-13.0, 2.0, 2.2, 300.0)]):
        sk.load_glb(MODELS, "prop_dunwich_monolith", loc=(sx + dx, sy + dy, sz - 2.6), rot_z=rz, scale=s, fog=0.10)

    # --- the mountains (the game's own range from Lake's Camp), far off in the murk ------------
    mount, mn = sk.load_glb(MODELS, "env_camp", loc=(140.0, 330.0, sea_z - 6.0), rot_z=0.0, scale=5.0, fog=0.80)
    peaks = [
        peak("PeakA", (-36.0, 210.0, sea_z), 46.0, 40.0, 2, [isle, snow]),
        peak("PeakB", (150.0, 230.0, sea_z), 52.0, 48.0, 5, [isle, snow]),
        peak("PeakC", (8.0, 250.0, sea_z), 40.0, 30.0, 7, [isle, snow]),
        peak("PeakD", (230.0, 260.0, sea_z), 60.0, 38.0, 11, [isle, snow]),
        peak("PeakE", (-110.0, 240.0, sea_z), 60.0, 52.0, 13, [isle, snow]),
        peak("PeakF", (75.0, 215.0, sea_z), 34.0, 26.0, 17, [isle, snow]),
    ]
    for o in peaks:
        o["nw_fog"] = 0.68
    sk.move_to(peaks + [o for o in sk.descendants(mount) if o.type == "MESH"], "NoInk")

    # --- light: one cold moon, the lantern, the watch-fire ------------------------------------
    sk.add_light("SUN", "key", (14.0, -9.0, 13.0), 3.2, target=(0, 0, 1.0), name="Moon")
    if lantern_at is not None:
        sk.add_light("POINT", "warm", lantern_at + Vector((0.0, -0.12, 0.05)), 7.0, name="LanternLight", shadow=True)
    fire = Vector((sx - 7.0, sy - 6.0, sz + 5.0))
    sk.add_light("POINT", "accent", fire + Vector((0.5, -1.5, 0.5)), 1500.0, name="WatchFire", shadow=False)

    set_world_sky(lambda nt: banded_sky(nt, [
        (0.00, (0.30, 0.44, 0.46)),
        (0.055, (0.20, 0.33, 0.37)),
        (0.10, (0.12, 0.22, 0.27)),
        (0.145, (0.06, 0.115, 0.15)),
        (0.19, sk.INK),
    ], noise_scale=(3.0, 3.0, 24.0), noise_amp=0.13, tilt=0.10))

    sk.toonify_all(look, overrides={
        "AntarcticSnow": (0.80, 0.86, 0.88), "SkiPlane_SnowDrift": (0.80, 0.86, 0.88),
        "MountainSlate": (0.16, 0.19, 0.22),
        "DyerLanternFlame": ("emit", (1.0, 0.80, 0.42)),
        "DyerHeadlampGlass": ("emit", (0.93, 0.97, 1.0)),
        "WindowGlow": ("emit", (0.16, 0.30, 0.30)),
    })
    sk.setup_ink(4.0)
    cam = sk.add_camera((-0.30, -5.85, 0.95), (-0.30, 0.0, 0.95), lens=50.0)
    return cam


# per output: (lens mm, shift_x, shift_y)   shift is in frame widths: +x moves the view right
SCENE_1_CAMS = {
    "main":   (50.0, 0.0, 0.0),
    "header": (62.0, -0.060, 0.0),
    "small":  (70.0, -0.130, 0.020),
    "hero":   (50.0, -0.200, 0.0),
}


def finish_scene_1(name, master_path, size, with_title=True):
    a = sk.load(master_path)
    h, w = a.shape[:2]
    # (fully ink left of, untouched right of) as fractions of the width
    left = {"main": (0.22, 0.34), "header": (0.22, 0.36), "small": (0.24, 0.42), "hero": (0.40, 0.52)}[name]
    seed = {"main": 11, "header": 12, "small": 13, "hero": 14}[name]
    a = sk.glow(a, threshold=0.72, radius=h * 0.022, strength=0.30, tint=(1.0, 0.62, 0.30))
    a = sk.snow_flecks(a, seed, count={"main": 110, "header": 90, "small": 40, "hero": 150}[name], x_range=(left[1], 1.0),
                       length=0.012, slant=-0.5, alpha=0.75)
    a = sk.fade_left(a, *left)
    if (w, h) != tuple(size):
        a = sk.downsample(a, size)
    a = sk.paper_grain(a, seed, strength=0.018 if name != "hero" else 0.014)
    a = sk.floor_ink(a)
    if with_title and name != "hero":
        a = TITLES[name](a)
    return a


# ---------------------------------------------------------------------------
# Lettering
# ---------------------------------------------------------------------------
def _fit(t, text, paths, width, tracking=0.0, start=80):
    """Largest font size at which `text` is no wider than `width` pixels."""
    size = start
    while size > 6:
        f = sk.font(paths, size)
        if t.width(text, f, tracking) <= width:
            return f
        size -= 1
    return sk.font(paths, 6)


def title_main(a):
    t = sk.Titler(a)
    x0, wide = 24, 196
    big = _fit(t, "NORTHWING", sk.FONT_BOLD, wide, 0.5)
    small = _fit(t, "FROM THE", sk.FONT_BOLD, 96, 1.2, start=30)
    sub = sk.font(sk.FONT_ITALIC, 13)
    t.rule(x0, x0 + wide, 104)
    t.text((x0, 143), "NOTES", big, tracking=0.5)
    t.text((x0 + 1, 164), "FROM THE", small, fill=sk.AMBER, stroke=1, tracking=1.2)
    t.text((x0, 200), "NORTHWING", big, tracking=0.5)
    t.rule(x0, x0 + wide, 217)
    t.text((x0 + 1, 240), "Miskatonic University \u00b7 1931", sub, stroke=1, tracking=0.2)
    return t.array()


def title_header(a):
    t = sk.Titler(a)
    x0, wide = 18, 196
    big = _fit(t, "THE NORTHWING", sk.FONT_BOLD, wide, 0.3)
    small = _fit(t, "NOTES FROM", sk.FONT_BOLD, 104, 1.4, start=30)
    t.rule(x0, x0 + wide, 68)
    t.text((x0 + 1, 92), "NOTES FROM", small, fill=sk.AMBER, stroke=1, tracking=1.4)
    t.text((x0, 122), "THE NORTHWING", big, tracking=0.3)
    t.rule(x0, x0 + wide, 136)
    return t.array()


def title_small(a):
    t = sk.Titler(a)
    x0, wide = 8, 124
    big = _fit(t, "NORTHWING", sk.FONT_BOLD, wide, 0.2)
    small = _fit(t, "NOTES FROM THE", sk.FONT_BOLD, 96, 0.5, start=20)
    t.text((x0, 33), "NOTES FROM THE", small, fill=sk.AMBER, stroke=1, tracking=0.5)
    t.text((x0, 58), "NORTHWING", big, stroke=1, tracking=0.2)
    t.rule(x0, x0 + wide, 66)
    return t.array()


def title_itch(a):
    t = sk.Titler(a)
    cx = 315
    big = _fit(t, "NORTHWING", sk.FONT_BOLD, 236, 1.0)
    small = _fit(t, "NOTES FROM THE", sk.FONT_BOLD, 150, 1.6, start=30)
    t.text((cx, 40), "NOTES FROM THE", small, fill=sk.AMBER, stroke=1, tracking=1.6, anchor="m")
    t.text((cx, 76), "NORTHWING", big, tracking=1.0, anchor="m")
    t.rule(cx - 118, cx + 118, 90)
    return t.array()


TITLES = {"main": title_main, "header": title_header, "small": title_small, "itch": title_itch}


# ---------------------------------------------------------------------------
# Driver
# ---------------------------------------------------------------------------
def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = None
    preview = "--preview" in argv
    with_title = "--no-title" not in argv
    work = os.path.join(tempfile.gettempdir(), "northwing_storefront")
    if "--only" in argv:
        only = [s.strip() for s in argv[argv.index("--only") + 1].split(",")]
    if "--work" in argv:
        work = os.path.abspath(argv[argv.index("--work") + 1])
    os.makedirs(work, exist_ok=True)
    out_dir = os.path.join(work, "preview") if preview else OUT_DIR
    os.makedirs(out_dir, exist_ok=True)
    wanted = [n for n in OUTPUTS if only is None or n in only]

    for scene_no, builder in ((1, build_scene_1), (2, build_scene_2)):
        names = [n for n in wanted if OUTPUTS[n][0] == scene_no]
        if not names:
            continue
        cam = builder()
        for name in names:
            _scene, fname, size, ss = OUTPUTS[name]
            ink = HERO_INK_PX if name == "hero" else INK_PX * ss
            if preview:
                # previews are rendered at about a quarter of the pixels, then shown at final size
                pv = 0.5 if name != "hero" else 0.3334
                mw, mh = int(size[0] * ss * pv), int(size[1] * ss * pv)
                ink *= pv
            else:
                mw, mh = size[0] * ss, size[1] * ss
            lens, shx, shy = (SCENE_1_CAMS if scene_no == 1 else SCENE_2_CAMS)[name]
            cam.data.lens = lens
            cam.data.shift_x = shx
            cam.data.shift_y = shy
            sk.set_ink_width(ink)
            master = sk.render_to(os.path.join(work, "master_" + name + ".png"), mw, mh)
            final_size = size if not (preview and name == "hero") else (mw, mh)
            fin = (finish_scene_1 if scene_no == 1 else finish_scene_2)(name, master, final_size, with_title)
            path = os.path.join(out_dir, fname)
            sk.save(fin, path)
            print(f"[OK] {name:6s} -> {path}  (master {mw}x{mh}, ink {ink:.1f}px, font {sk.font_name()})")


def build_scene_2():
    raise NotImplementedError


SCENE_2_CAMS = {}


def finish_scene_2(name, master_path, size, with_title=True):
    raise NotImplementedError


if __name__ == "__main__":
    main()
