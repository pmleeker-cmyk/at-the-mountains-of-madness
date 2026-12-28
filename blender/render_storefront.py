"""
Storefront key art for Notes from the Northwing - rendered in Blender from the game's own models.

WHAT THIS MAKES (all five files in docs/storefront/):
    steam_main_capsule_616x353.png      Steam main capsule   (title on the left)
    steam_header_capsule_460x215.png    Steam header capsule (two-line title on the left)
    steam_small_capsule_231x87.png      Steam small capsule  (bold title on the left)
    steam_library_hero_3840x1240.png    Steam library hero   (no text)
    itch_cover_630x500.png              itch.io cover        (title at the top)

HOW TO RUN IT (from the project folder; needs Blender 5.x; takes about a minute):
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
    green banker's lamp, the globe and bookcase, an open field journal, the folding camera,
    the red-string corkboard and a rain-streaked gothic window with the Black Stone in the storm.

    Scene 3 "Carbide Beam" (v5.4; a second full set, file names starting carbide_beam_, including
    Steam's tall 374x448 capsule): three planes of depth. Near, a black ice arch
    (prop_commoriom_ice_arch.glb) with Lake's sled, cairn and specimen bundle (prop_camp_*.glb);
    in the middle Prof. Dyer (char_dyer.glb), his carbide headlamp cutting a beam through cold
    blue fog; far off the Elder city (env_glacier.glb, env_ruins.glb) under the range
    (env_camp.glb). Amber only at the camp, glacial cyan everywhere else. The title sits on ink
    at the left of the wide capsules and across the top of the tall ones.
      -- --only beam_main,beam_header,beam_small,beam_hero,beam_vertical,beam_itch

    Things the game has no model for (the Black Stone, brazier, steeple, folding camera, journal,
    corkboard, gothic window, rocks) are modelled right here in the same chunky style as the other
    build_*.py scripts. They are for these pictures only and are NOT added to the game.

THE LOOK
    EEVEE, flat hard-stepped cel shading with crushed ink shadows (no soft bounce light), black
    Freestyle ink outlines about 1.5-2 px wide at the final size, a little 1931 pulp-paper grain,
    then the lettering. See storefront_kit.py for how it is done.

THE LETTERING
    The brief asks for IM Fell English SC or Caslon Antique. Neither was installed when these were
    made, so the title uses C059 Bold (a Century Schoolbook face). To swap it, put the path of your
    font file first in FONT_BOLD and FONT_ITALIC near the top of storefront_kit.py and run again.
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
    "main":   (1, "steam_main_capsule_616x353.png", (616, 353), 6),      # master 3696 x 2118
    "header": (1, "steam_header_capsule_460x215.png", (460, 215), 6),    # master 2760 x 1290
    "small":  (1, "steam_small_capsule_231x87.png", (231, 87), 8),       # master 1848 x 696
    "hero":   (1, "steam_library_hero_3840x1240.png", (3840, 1240), 1.5),  # master 5760 x 1860
    "itch":   (2, "itch_cover_630x500.png", (630, 500), 4),              # master 2520 x 2000
    # v5.4 Scene 3 "Carbide Beam": the same five store sizes plus Steam's tall capsule, as a second set
    "beam_main":     (3, "carbide_beam_steam_main_capsule_616x353.png", (616, 353), 6),
    "beam_header":   (3, "carbide_beam_steam_header_capsule_460x215.png", (460, 215), 6),
    "beam_small":    (3, "carbide_beam_steam_small_capsule_231x87.png", (231, 87), 8),
    "beam_hero":     (3, "carbide_beam_steam_library_hero_3840x1240.png", (3840, 1240), 1.5),
    "beam_vertical": (3, "carbide_beam_steam_vertical_capsule_374x448.png", (374, 448), 6),
    "beam_itch":     (3, "carbide_beam_itch_cover_630x500.png", (630, 500), 4),
}
# outline weight in pixels at the final size (the hero is shown huge, so its line is thicker in its own pixels)
INK_PX = {"main": 1.7, "header": 1.5, "small": 1.1, "hero": 4.0, "itch": 1.7,
          "beam_main": 1.7, "beam_header": 1.5, "beam_small": 1.1, "beam_hero": 4.0, "beam_vertical": 1.7, "beam_itch": 1.7}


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
    "header": (62.0, -0.120, 0.0),
    "small":  (66.0, -0.200, 0.020),
    "hero":   (50.0, -0.500, 0.0),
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
# Scene 2 - the Northwing Study
# ---------------------------------------------------------------------------
WIN_X = -0.42          # window centre (Blender x)
WALL_Y = 2.0           # inner face of the back wall (Blender y)
WIN_HALF, WIN_SILL, WIN_SPRING = 0.72, 0.52, 1.25


def build_study_wall(k):
    """Back wall with a pointed window opening, stone frame, Y-tracery and diamond leading.
    Drawn around the window centre line; the room side of the wall is game z = 0."""
    stone = M("StoneDark")
    trim = M("Stone")
    lead = sk.flat_material("WindowLead", sk.INK, emit=True)
    arch = gothic_arch(WIN_HALF, WIN_SPRING, steps=10, base_y=WIN_SILL)
    outline = [(-4.2, 0.0), (-4.2, 5.0), (4.6, 5.0), (4.6, 0.0), (WIN_HALF, 0.0)] + list(reversed(arch)) + [(-WIN_HALF, 0.0)]
    k.extrude(outline, 0.45, (0.0, 0.0, -0.225), stone, bevel=0.0, name="BackWall")
    k.box((WIN_HALF * 2 + 0.02, WIN_SILL, 0.45), (0.0, WIN_SILL * 0.5, -0.225), stone, bevel=0.0, name="WallUnderSill")
    # dressed-stone frame, sill and tracery
    k.extrude(arch_band(WIN_HALF, WIN_SPRING, 0.13, steps=10, base_y=WIN_SILL), 0.30, (0.0, 0.0, -0.10), trim, bevel=0.012, name="WindowFrame")
    k.box((WIN_HALF * 2 + 0.46, 0.09, 0.24), (0.0, WIN_SILL - 0.045, 0.02), trim, bevel=0.015, name="WindowSill")
    k.box((0.07, WIN_SPRING + 0.62 - WIN_SILL, 0.14), (0.0, (WIN_SPRING + 0.62 + WIN_SILL) * 0.5, -0.16), trim, bevel=0.01, name="Mullion")
    for sx in (-1, 1):
        k.extrude(arch_band(WIN_HALF * 0.5 - 0.035, WIN_SPRING - 0.05, 0.05, steps=7, base_y=WIN_SILL), 0.14,
                  (sx * WIN_HALF * 0.5, 0.0, -0.16), trim, bevel=0.006, name="Lancet")
    # diamond leading: thin black bars criss-crossing behind the tracery
    span = WIN_HALF * 2 + 2.6
    i = -span
    while i < span:
        for ang in (58.0, -58.0):
            k.box((0.011, 4.2, 0.010), (i, 1.5, -0.23), lead, bevel=0.0, rot=(0, 0, ang), name="Leading")
        i += 0.33
    # a few proud blocks so the lamp picks masonry out of the dark
    rng = random.Random(19)
    for row in range(14):
        y = 0.18 + row * 0.33
        for col in range(-12, 13):
            x = col * 0.62 + (0.31 if row % 2 else 0.0)
            if rng.random() > 0.40:
                continue
            if abs(x) < WIN_HALF + 0.50 and y < WIN_SPRING + 1.75:
                continue
            k.box((0.58, 0.29, 0.03), (x, y, 0.008), stone, bevel=0.008, segs=1, name="Block")
    # corbels and the springing of the vault ribs
    for sx in (-1, 1):
        cx = sx * 1.62 + (0.0 if sx < 0 else 0.25)
        k.cyl(0.05, 0.17, 0.26, (cx, 1.86, 0.12), trim, segs=8, smooth=None, name="Corbel")
        k.box((0.36, 0.07, 0.30), (cx, 2.02, 0.12), trim, bevel=0.012, name="CorbelCap")
        rib = []
        for j in range(9):
            t = j / 8.0
            a = math.radians(90.0 * t * 0.92)
            rib.append((cx - sx * (1.0 - math.cos(a)) * 2.3, 2.05 + math.sin(a) * 2.6, 0.12 + t * 0.9))
        k.tube(rib, 0.07, trim, segs=6, name="VaultRib")
        rib2 = []
        for j in range(9):
            t = j / 8.0
            a = math.radians(90.0 * t * 0.80)
            rib2.append((cx + sx * (1.0 - math.cos(a)) * 2.2, 2.05 + math.sin(a) * 2.6, 0.12 + t * 0.6))
        k.tube(rib2, 0.07, trim, segs=6, name="VaultRibOuter")


def build_journal(k):
    """Open field journal: leather cover, two page blocks lifting from the gutter, ink notes and sketches."""
    cover = M("LeatherBrown")
    paper = M("Paper")
    ink = sk.flat_material("JournalInk", (0.10, 0.08, 0.07), emit=True)
    red = sk.flat_material("JournalRed", (0.62, 0.10, 0.08), emit=True)
    k.box((0.50, 0.012, 0.34), (0.0, 0.006, 0.0), cover, bevel=0.004, name="JournalCover")
    for sx in (-1, 1):
        k.box((0.235, 0.020, 0.32), (sx * 0.120, 0.024, 0.0), paper, bevel=0.006, rot=(0, 0, sx * 5.0), name="JournalPage")
    rng = random.Random(31)
    # left page: lines of handwriting
    for i in range(9):
        w = rng.uniform(0.10, 0.19)
        z = -0.125 + i * 0.030
        k.box((w, 0.002, 0.005), (-0.203 + w * 0.5, 0.0365, z), ink, bevel=0.0, rot=(0, 0, -5.0), name="JournalLine")
    # right page: a sketch of the eight-sided stone, a circled star, and three short notes
    cx, cz = 0.085, -0.045
    pts = [(cx + math.cos(math.tau * i / 8) * 0.036, 0.040, cz + math.sin(math.tau * i / 8) * 0.036) for i in range(8)]
    k.tube(pts, 0.0022, ink, segs=4, closed=True, name="SketchOctagon")
    k.tube([(cx - 0.02, 0.040, cz + 0.02), (cx, 0.040, cz - 0.026), (cx + 0.02, 0.040, cz + 0.02)], 0.0020, ink, segs=4, closed=True, name="SketchTriangle")
    sx2, sz2 = 0.165, 0.060
    star = [(sx2 + math.cos(math.tau * (i * 2 % 5) / 5 - 1.57) * 0.034, 0.044, sz2 + math.sin(math.tau * (i * 2 % 5) / 5 - 1.57) * 0.034) for i in range(5)]
    k.tube(star, 0.0020, red, segs=4, closed=True, name="SketchStar")
    k.torus(0.040, 0.0020, (sx2, 0.044, sz2), red, segs=18, tube=4, name="SketchRing")
    for i in range(3):
        w = rng.uniform(0.05, 0.09)
        k.box((w, 0.002, 0.005), (0.030 + w * 0.5, 0.036 + 0.004, 0.045 + i * 0.028), ink, bevel=0.0, rot=(0, 0, 5.0), name="JournalNote")
    # ribbon marker
    k.box((0.012, 0.002, 0.10), (0.01, 0.036, 0.20), red, bevel=0.0, rot=(0, 12, 0), name="Ribbon")


def build_desk_clutter(k):
    """Loose photographs, a note sheet and a brass magnifying glass. Lies on y = 0."""
    paper = M("Paper")
    photo = sk.flat_material("PhotoSepia", (0.36, 0.29, 0.21))
    brass = M("Brass")
    glass = sk.flat_material("LensGlass", (0.55, 0.66, 0.68))
    k.box((0.20, 0.003, 0.15), (0.0, 0.002, 0.0), paper, bevel=0.0, rot=(0, 14, 0), name="NoteSheet")
    k.box((0.16, 0.003, 0.12), (0.07, 0.005, 0.05), paper, bevel=0.0, rot=(0, -9, 0), name="NoteSheet2")
    k.box((0.10, 0.003, 0.075), (0.065, 0.008, 0.05), photo, bevel=0.0, rot=(0, -9, 0), name="Photo")
    k.torus(0.045, 0.006, (-0.02, 0.014, 0.0), brass, segs=18, tube=6, name="MagnifierRim")
    k.cyl(0.043, 0.043, 0.004, (-0.02, 0.012, 0.0), glass, segs=18, name="MagnifierLens")
    k.cyl(0.009, 0.007, 0.11, (-0.105, 0.014, 0.055), M("Walnut"), segs=8, rot=(90, 58, 0), name="MagnifierHandle")


def build_corkboard(k):
    """Red-string corkboard on a studio easel. Faces +z (the viewer); stands on y = 0."""
    oak = M("Oak")
    wal = M("Walnut")
    cork = sk.flat_material("Cork", (0.52, 0.37, 0.22))
    paper = M("Paper")
    sepia = sk.flat_material("PhotoSepia2", (0.34, 0.28, 0.21))
    chart = sk.flat_material("ChartGreen", (0.46, 0.50, 0.38))
    string = sk.flat_material("RedString", (0.78, 0.10, 0.08), emit=True)
    pin = sk.flat_material("PinBrass", (0.86, 0.70, 0.32))
    bw, bh, by = 1.16, 0.90, 1.50                 # board width, height, centre height
    lean = -7.0
    k.box((bw, bh, 0.03), (0.0, by, 0.0), cork, bevel=0.004, rot=(lean, 0, 0), name="CorkPanel")
    for (w, h, x, y) in ((bw + 0.08, 0.06, 0.0, bh * 0.5), (bw + 0.08, 0.06, 0.0, -bh * 0.5), (0.06, bh + 0.08, -bw * 0.5, 0.0), (0.06, bh + 0.08, bw * 0.5, 0.0)):
        k.box((w, h, 0.05), (x, by + y, 0.012), oak, bevel=0.008, rot=(lean, 0, 0), name="CorkFrame")
    # easel
    for sx in (-1, 1):
        k.box((0.05, 2.15, 0.05), (sx * 0.36, 1.05, -0.06), wal, bevel=0.008, rot=(lean, 0, sx * -4.0), name="EaselLeg")
    k.box((0.05, 2.15, 0.05), (0.0, 1.02, -0.46), wal, bevel=0.008, rot=(14.0, 0, 0), name="EaselBackLeg")
    k.box((0.92, 0.05, 0.10), (0.0, by - bh * 0.5 - 0.06, 0.05), wal, bevel=0.008, name="EaselLedge")
    k.box((0.10, 0.20, 0.05), (0.0, by + bh * 0.5 + 0.12, -0.02), wal, bevel=0.008, name="EaselClamp")
    # pinned evidence: (x, y, w, h, material, tilt)
    items = [
        (-0.30, 0.16, 0.36, 0.30, chart, -3.0), (0.30, 0.24, 0.20, 0.25, sepia, 5.0), (0.42, -0.14, 0.22, 0.17, paper, -6.0),
        (-0.42, -0.24, 0.20, 0.15, sepia, 7.0), (0.04, -0.22, 0.24, 0.18, paper, 2.0), (0.06, 0.28, 0.16, 0.12, paper, -8.0),
        (-0.10, -0.02, 0.15, 0.19, sepia, -4.0),
    ]
    zf = 0.022
    pins = []
    for (x, y, w, h, m, tilt) in items:
        k.box((w, h, 0.004), (x, by + y, zf - y * 0.123), m, bevel=0.0, rot=(lean, 0, tilt), name="Pinned")
        if m is sepia:
            k.box((w * 0.78, h * 0.70, 0.004), (x, by + y + h * 0.04, zf + 0.004 - y * 0.123), paper, bevel=0.0, rot=(lean, 0, tilt), name="PhotoFace")
        pins.append((x, y + h * 0.40))
    # the red string: a five-point figure through the pins plus two long leads
    order = [0, 2, 3, 1, 4, 0, 5, 2, 6, 3]
    path = [pins[i] for i in order]
    for (p0, p1) in zip(path[:-1], path[1:]):
        k.tube([(p0[0], by + p0[1], zf + 0.014 - p0[1] * 0.123), (p1[0], by + p1[1], zf + 0.014 - p1[1] * 0.123)], 0.006, string, segs=4, name="String")
    for (x, y) in pins:
        k.sphere(0.013, (x, by + y, zf + 0.016 - y * 0.123), pin, segs=8, rings=5, name="Pin")


def _material_centroid(root, mat_prefix):
    """World-space centre of every face that uses a material (e.g. the lamp bulb inside the desk model)."""
    tot, n = Vector((0, 0, 0)), 0
    bpy.context.view_layer.update()
    for o in sk.descendants(root):
        if o.type != "MESH":
            continue
        idx = [i for i, m in enumerate(o.data.materials) if m and m.name.split(".")[0] == mat_prefix]
        for p in o.data.polygons:
            if p.material_index in idx:
                tot += o.matrix_world @ p.center
                n += 1
    return tot / n if n else None


def build_scene_2():
    k = Kit()
    sc = sk.setup_render()
    look = sk.Look(
        key_mid=(0.25, 0.23, 0.40), key_lit=(0.76, 0.76, 1.00), t_mid=0.05, t_lit=0.42,
        warm=(1.00, 0.72, 0.36), warm_hot=(1.00, 0.93, 0.66), t_warm=0.05, t_warm_hot=0.70,
        # the "accent" here is the dim green-grey glow that comes through the lamp's glass shade
        accent=(0.13, 0.19, 0.15), accent_hot=(0.20, 0.36, 0.25), t_acc=0.05, t_acc_hot=0.45, accent_under=True,
        fog=(0.36, 0.31, 0.55),
    )
    # --- the room -------------------------------------------------------------------------
    floor = sk.flat_material("StudyFloor", (0.17, 0.10, 0.06))
    quad_plane("Floor", [(-6, -5, 0), (6, -5, 0), (6, WALL_Y, 0), (-6, WALL_Y, 0)], floor)
    kit_part(k, "StudyWall", build_study_wall, loc=(WIN_X, WALL_Y, 0.0))
    # --- the game's own Study furniture ----------------------------------------------------
    desk, _dn = sk.load_glb(MODELS, "prop_campus_desk")
    desk.scale = (-1.0, 1.0, 1.0)             # mirrored so the banker's lamp sits on the left
    sk.load_glb(MODELS, "prop_campus_bookcase", loc=(-2.35, 1.72, 0.0))
    sk.load_glb(MODELS, "prop_campus_globe", loc=(-1.72, 0.55, 0.0), rot_z=20.0)
    # --- things modelled for this picture ------------------------------------------------------
    top = 0.80
    kit_part(k, "FieldJournal", build_journal, loc=(0.02, -0.10, top + 0.045), rot=(0, 0, -6.0), scale=1.0)
    kit_part(k, "FoldingCameraDesk", build_folding_camera, loc=(0.62, -0.08, top + 0.012), rot=(0, 0, -128.0), scale=1.25)
    kit_part(k, "DeskClutter", build_desk_clutter, loc=(-0.34, -0.30, top + 0.012), rot=(0, 0, 8.0), scale=1.0)
    kit_part(k, "Corkboard", build_corkboard, loc=(1.50, 1.30, 0.0), rot=(0, 0, -22.0), scale=0.92)

    # --- the storm outside ---------------------------------------------------------------------
    crag = sk.flat_material("StormCrag", (0.20, 0.19, 0.30))
    snow = sk.flat_material("StormSnow", (0.78, 0.78, 0.92))
    ox, oy = -1.9, 120.0                        # where the Black Stone stands, seen through the right-hand light
    kit_part(k, "BlackStoneFar", build_black_stone, loc=(ox, oy, -6.0), rot=(0, 0, 8.0), scale=0.70)
    outside = [
        peak("StormPeakA", (ox + 1.0, oy + 4.0, -40.0), 30.0, 35.0, 3, [crag, snow], snow_from=0.3),
        peak("StormPeakB", (ox - 30.0, oy + 40.0, -40.0), 34.0, 52.0, 6, [crag, snow], snow_from=0.5),
        peak("StormPeakC", (ox + 28.0, oy + 50.0, -40.0), 36.0, 46.0, 8, [crag, snow], snow_from=0.5),
        peak("StormPeakD", (ox - 16.0, oy - 30.0, -40.0), 20.0, 24.0, 12, [crag, snow], snow_from=0.6),
    ]
    for o, f in zip(outside, (0.30, 0.62, 0.62, 0.12)):
        o["nw_fog"] = f
    sk.move_to(outside[1:3], "NoInk")
    # lightning: two forked bolts, far behind the peaks
    bolt = sk.flat_material("Lightning", (0.90, 0.86, 1.0), emit=True)
    bolts = []
    rng = random.Random(77)
    for (bx, top_z, width) in ((-30.0, 46.0, 0.60), (6.0, 44.0, 0.42)):
        x, z = bx, top_z
        pts = [(x, z)]
        while z > -12.0:
            z -= rng.uniform(5.0, 9.0)
            x += rng.uniform(-5.0, 5.0)
            pts.append((x, z))
        bm = bmesh.new()
        for (p0, p1) in zip(pts[:-1], pts[1:]):
            bm.faces.new([bm.verts.new((p0[0] - width, oy + 60.0, p0[1])), bm.verts.new((p0[0] + width, oy + 60.0, p0[1])),
                          bm.verts.new((p1[0] + width * 0.8, oy + 60.0, p1[1])), bm.verts.new((p1[0] - width * 0.8, oy + 60.0, p1[1]))])
        mid = pts[len(pts) // 2]
        bm.faces.new([bm.verts.new((mid[0] - width * 0.5, oy + 60.0, mid[1])), bm.verts.new((mid[0] + width * 0.5, oy + 60.0, mid[1])),
                      bm.verts.new((mid[0] + 7.0, oy + 60.0, mid[1] - 11.0))])
        bolts.append(_mesh_obj("Bolt", bm, [bolt]))
    # rain streaking down just outside the glass
    rain_m = sk.flat_material("Rain", (0.74, 0.72, 0.92), emit=True)
    bm = bmesh.new()
    for _ in range(46):
        x = WIN_X + rng.uniform(-WIN_HALF, WIN_HALF + 0.2)
        z = rng.uniform(WIN_SILL, 2.7)
        ln = rng.uniform(0.10, 0.26)
        y = WALL_Y + 0.6
        bm.faces.new([bm.verts.new((x, y, z)), bm.verts.new((x + 0.007, y, z)), bm.verts.new((x + 0.007 - ln * 0.28, y, z - ln)), bm.verts.new((x - ln * 0.28, y, z - ln))])
    bolts.append(_mesh_obj("RainStreaks", bm, [rain_m]))
    sk.move_to(bolts, "NoInk")
    lead = [o for o in bpy.data.objects if o.name.startswith("Leading") or o.name.startswith("String")]
    sk.move_to(lead, "NoInk")
    for o in lead + bolts:
        o.visible_shadow = False

    # --- light: storm through the window, the banker's lamp, the hearth glow off to the right ----
    sk.add_light("SUN", "key", (WIN_X - 1.6, WALL_Y + 6.0, 5.2), 3.2, target=(WIN_X + 0.1, 0.0, 0.8), name="StormLight")
    bulb = _material_centroid(desk, "LampGlass")
    if bulb is not None:
        sk.add_light("POINT", "warm", bulb + Vector((0.0, -0.02, -0.035)), 9.0, name="BankerLamp")
        sk.add_light("POINT", "accent", bulb + Vector((0.0, 0.0, 0.22)), 14.0, name="ShadeGlow")
    # a small glow held close to the corkboard, so it lights the board and not the wall behind it
    sk.add_light("POINT", "warm", (1.24, 0.65, 1.40), 3.4, name="BoardGlow")
    sk.add_light("SPOT", "warm", (3.2, -1.8, 2.6), 90.0, target=(0.75, 0.05, 0.9), spot_deg=26.0, name="HearthGlowDesk")

    set_world_sky(lambda nt: banded_sky(nt, [
        (0.00, (0.60, 0.55, 0.82)),
        (0.045, (0.44, 0.38, 0.66)),
        (0.095, (0.30, 0.25, 0.50)),
        (0.15, (0.19, 0.16, 0.34)),
    ], noise_scale=(4.0, 4.0, 30.0), noise_amp=0.11, tilt=0.25))

    sk.toonify_all(look, overrides={
        "BankerGlass": ("emit", (0.13, 0.62, 0.34)),
        "LampGlass": ("emit", (1.0, 0.90, 0.62)),
        "DialGlow": ("emit", (0.98, 0.74, 0.34)),
        "TubeGlow": ("emit", (1.0, 0.56, 0.20)),
        "Glass": (0.55, 0.66, 0.68),
    })
    sk.setup_ink(4.0)
    cam = sk.add_camera((0.0, -2.4, 1.65), (0.0, 2.0, 1.36), lens=28.0)
    return cam


SCENE_2_CAMS = {"itch": (28.0, 0.0, 0.0)}


def finish_scene_2(name, master_path, size, with_title=True):
    a = sk.load(master_path)
    h, w = a.shape[:2]
    a = sk.glow(a, threshold=0.70, radius=h * 0.020, strength=0.22, tint=(0.55, 1.0, 0.60))
    a = sk.fade_top(a, 0.02, 0.24, amount=0.9)
    if (w, h) != tuple(size):
        a = sk.downsample(a, size)
    a = sk.paper_grain(a, 21, strength=0.018)
    a = sk.floor_ink(a)
    if with_title:
        a = TITLES[name](a)
    return a


# ---------------------------------------------------------------------------
# Scene 3 - "Carbide Beam" (v5.4): three planes of depth on the ice
#   near:   a black ice arch and Lake's wrecked sled and cairn, close to the lens (the frame)
#   middle: Prof. Dyer on a snow rise, his carbide headlamp cutting a beam through cold blue fog
#   far:    the five-sided towers of the Elder city under the mountains
# Every model is one of the game's own .glb files; only the snow rise, the fog sheets, the beam
# and the black title cliff are made here. Warm amber lives in the camp light, glacial cyan in the rest.
# ---------------------------------------------------------------------------
BEAM_YAW = 40.0        # where Dyer looks, degrees round from "frame right" toward "away from the lens"


def haze_material(name, color, alpha):
    """A flat, unlit, see-through colour: fog sheets and the lamp beam. Left alone by toonify_all."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    mix = nt.nodes.new("ShaderNodeMixShader")
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = sk.srgb(*color)
    mix.inputs[0].default_value = alpha
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(em.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    if hasattr(m, "surface_render_method"):
        m.surface_render_method = "BLENDED"
    m.use_backface_culling = False
    m["nw_done"] = True
    return m


def beam_cone(name, apex, direction, length, r0, r1, material, sides=14):
    """A long thin cone of light from `apex` along `direction`."""
    d = Vector(direction).normalized()
    side = d.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(d).normalized()
    bm = bmesh.new()
    near, far = [], []
    for i in range(sides):
        a = math.tau * i / sides
        off = side * math.cos(a) + up * math.sin(a)
        near.append(bm.verts.new(Vector(apex) + off * r0))
        far.append(bm.verts.new(Vector(apex) + d * length + off * r1))
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new([near[i], near[j], far[j], far[i]])
    return _mesh_obj(name, bm, [material])


def build_scene_3():
    k = Kit()
    sk.setup_render()
    look = sk.Look(
        key_mid=(0.20, 0.36, 0.46), key_lit=(0.74, 0.94, 1.00), t_mid=0.05, t_lit=0.42,
        warm=(1.00, 0.62, 0.24), warm_hot=(1.00, 0.86, 0.52), t_warm=0.08, t_warm_hot=0.70,
        fog=(0.13, 0.30, 0.40),
    )
    snow = sk.flat_material("BeamSnow", (0.80, 0.90, 0.94))
    basalt = sk.flat_material("BeamBasalt", (0.24, 0.32, 0.38))
    black = sk.flat_material("BeamInk", sk.INK, emit=True)
    far_rock = sk.flat_material("BeamFarRock", (0.14, 0.20, 0.25))

    # --- middle plane: the snow rise and Prof. Dyer ------------------------------------------
    quad_plane("Snowfield", [(-900, -30, -1.6), (900, -30, -1.6), (900, 900, -1.6), (-900, 900, -1.6)], snow)
    rise = [
        rock("RiseSlab", (0.4, 0.4, -1.2), (3.4, 2.6, 2.6), 3, [basalt, snow], flat_top=1.2, points=40),
        rock("RiseStepL", (-2.6, 0.8, -1.5), (2.2, 2.0, 1.6), 5, [basalt, snow], points=20),
        rock("RiseStepR", (3.6, 1.4, -1.7), (2.4, 2.2, 1.5), 9, [basalt, snow], points=20),
        rock("RiseDrift", (0.3, 0.1, 0.0), (2.4, 1.6, 0.10), 51, [snow], points=18),
        rock("RiseFar", (9.0, 22.0, -1.4), (9.0, 6.0, 2.4), 61, [basalt, snow], points=22),
        rock("RiseFarL", (-12.0, 30.0, -1.4), (10.0, 7.0, 3.0), 63, [basalt, snow], points=22),
    ]
    rise[-1]["nw_fog"] = 0.30
    rise[-2]["nw_fog"] = 0.22
    dyer, dn = sk.load_glb(MODELS, "char_dyer", loc=FIGURE_AT, rot_z=BEAM_YAW)
    for nm, (rx, ry, rz) in {"Rig_ArmFront": (-8.0, -22.0, 0.0), "Rig_ElbowFront": (0.0, -30.0, 0.0), "Rig_ArmBack": (6.0, 14.0, 0.0),
                             "Rig_HipFront": (0.0, -12.0, 0.0), "Rig_KneeFront": (0.0, 14.0, 0.0), "Rig_HipBack": (0.0, 10.0, 0.0),
                             "Rig_Head": (0.0, -6.0, 0.0)}.items():
        o = dn.get(nm)
        if o is not None:
            o.rotation_mode = "XYZ"
            o.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
    bpy.context.view_layer.update()
    head = dn.get("Rig_Head")
    yaw = math.radians(BEAM_YAW)
    aim = Vector((math.cos(yaw), math.sin(yaw), 0.075))
    lamp_at = (head.matrix_world.translation if head is not None else Vector((0, 0, 1.6))) + Vector((0.0, 0.0, 0.16)) + aim * 0.20
    # the carbide beam: three nested cones, so its edge falls off in hard steps like the rest of the ink
    beams = []
    # (BEAM_YAW keeps the point it vanishes toward outside even the widest frame, where the cones would show end-on as discs)
    for i, (r1, alpha) in enumerate(((44.0, 0.10), (27.0, 0.14), (13.0, 0.22))):
        beams.append(beam_cone("CarbideBeam%d" % i, lamp_at, aim, 900.0, 0.05, r1, haze_material("BeamLight%d" % i, (0.72, 0.95, 1.0), alpha)))
    # --- near plane: the frame -----------------------------------------------------------------
    arch, _an = sk.load_glb(MODELS, "prop_commoriom_ice_arch", loc=(0.9, -5.6, -0.75), rot_z=4.0, scale=0.80)
    # in the game a violet veil hangs in this arch; here it is an open frame to look through
    clear = haze_material("ArchOpen", (0.0, 0.0, 0.0), 0.0)
    for o in sk.descendants(arch):
        if o.type == "MESH":
            for slot in o.material_slots:
                if slot.material is not None and slot.material.name.split(".")[0] == "ThresholdVeil":
                    slot.material = clear
    sk.load_glb(MODELS, "prop_camp_sled", loc=(2.0, -3.6, -0.62), rot_z=-158.0, scale=1.0)
    sk.load_glb(MODELS, "prop_camp_cairn", loc=(3.0, -2.6, -0.66), rot_z=160.0, scale=0.95)
    sk.load_glb(MODELS, "prop_camp_specimen_tarp", loc=(-0.9, -3.5, -0.66), rot_z=24.0, scale=1.0)
    frame = [
        rock("FrameFloor", (0.5, -4.4, -1.62), (7.5, 2.6, 1.0), 71, [black], points=26),
        rock("FrameLeft", (-7.6, -4.6, 1.0), (4.2, 2.4, 9.0), 31, [black], points=26),
        rock("FrameLeftFar", (-32.0, -4.0, 0.0), (21.0, 5.0, 16.0), 35, [black], points=12),
        rock("FrameRight", (9.4, -5.0, 1.0), (3.2, 2.2, 9.0), 37, [black], points=22),
        rock("FrameRightFar", (34.0, -4.0, 0.0), (21.0, 5.0, 16.0), 39, [black], points=12),
    ]
    sk.move_to(frame, "NoInk")

    # --- far plane: the Elder city and the range (the game's own glacier, ruins and camp sets) ---
    sk.load_glb(MODELS, "env_glacier", loc=(46.0, 150.0, -9.0), rot_z=-14.0, scale=4.6, fog=0.46)
    sk.load_glb(MODELS, "env_ruins", loc=(-34.0, 190.0, -6.0), rot_z=10.0, scale=4.2, fog=0.60)
    mount, _mn = sk.load_glb(MODELS, "env_camp", loc=(120.0, 420.0, -8.0), rot_z=0.0, scale=6.0, fog=0.82)
    peaks = [
        peak("PeakA", (-150.0, 330.0, -2.0), 80.0, 92.0, 2, [far_rock, snow]),
        peak("PeakB", (230.0, 350.0, -2.0), 90.0, 110.0, 5, [far_rock, snow]),
        peak("PeakC", (30.0, 380.0, -2.0), 70.0, 78.0, 7, [far_rock, snow]),
        peak("PeakD", (-330.0, 360.0, -2.0), 110.0, 120.0, 13, [far_rock, snow]),
        peak("PeakE", (400.0, 380.0, -2.0), 110.0, 96.0, 17, [far_rock, snow]),
    ]
    for o in peaks:
        o["nw_fog"] = 0.74
    # cold blue fog lying in sheets between the planes
    sheets = []
    for i, (y, top, alpha) in enumerate(((16.0, 2.4, 0.16), (48.0, 7.0, 0.22), (110.0, 16.0, 0.26), (250.0, 34.0, 0.30))):
        sheets.append(quad_plane("FogSheet%d" % i, [(-900, y, -2.0), (900, y, -2.0), (900, y, top), (-900, y, top)],
                                 haze_material("FogSheetMat%d" % i, (0.20, 0.42, 0.54), alpha)))
    sk.move_to(peaks + sheets + beams + [o for o in sk.descendants(mount) if o.type == "MESH"], "NoInk")

    # --- light: a glacial moon from behind and to the right, amber from the camp at his back ----
    sk.add_light("SUN", "key", (16.0, -3.0, 12.0), 3.2, target=(0, 0, 1.0), name="Moon")
    sk.add_light("POINT", "warm", (2.5, -3.0, 0.1), 26.0, name="CampLamp", shadow=True)
    sk.add_light("POINT", "warm", (-0.7, -2.9, 0.0), 8.0, name="CampLampL", shadow=False)
    belt = dn.get("Rig_BeltLantern")
    if belt is not None:
        sk.add_light("POINT", "warm", belt.matrix_world.translation + Vector((-0.10, -0.30, 0.0)), 1.1, name="BeltLantern", shadow=False)

    set_world_sky(lambda nt: banded_sky(nt, [
        (0.00, (0.34, 0.56, 0.62)),
        (0.05, (0.20, 0.40, 0.50)),
        (0.10, (0.11, 0.25, 0.34)),
        (0.16, (0.05, 0.12, 0.18)),
        (0.24, sk.INK),
    ], noise_scale=(3.0, 3.0, 24.0), noise_amp=0.13, tilt=-0.08))

    sk.toonify_all(look, overrides={
        "AntarcticSnow": (0.80, 0.90, 0.94), "SkiPlane_SnowDrift": (0.80, 0.90, 0.94),
        "MountainSlate": (0.14, 0.20, 0.25),
        "DyerLanternFlame": ("emit", (1.0, 0.80, 0.42)),
        "DyerHeadlampGlass": ("emit", (0.93, 0.98, 1.0)),
        # the arch stands against the light: near-black ice with only its edges catching the moon
        "GlacierIce": (0.10, 0.17, 0.21), "IceViolet": (0.07, 0.12, 0.16), "IceTurquoise": (0.14, 0.27, 0.31),
        "GlyphGlow": ("emit", (0.16, 0.36, 0.42)),
    })
    sk.setup_ink(4.0)
    cam = sk.add_camera((0.4, -10.5, 0.9), (0.4, 0.0, 1.5), lens=40.0)
    return cam


SCENE_3_CAMS = {
    "beam_main":     (47.0, -0.100, 0.03),
    "beam_header":   (60.0, -0.180, 0.03),
    "beam_small":    (84.0, -0.260, 0.06),    # second pass: much tighter, so Dyer and the beam still read at 231 px
    "beam_hero":     (40.0, 0.0, 0.0),
    "beam_vertical": (30.0, 0.0, 0.06),
    "beam_itch":     (32.0, 0.0, 0.05),
}


def finish_scene_3(name, master_path, size, with_title=True):
    a = sk.load(master_path)
    h, w = a.shape[:2]
    kind = name[5:]
    seed = {"main": 31, "header": 32, "small": 33, "hero": 34, "vertical": 35, "itch": 36}[kind]
    # graded like the game since PR #126 (shadow toe, two-ring glow, highlight shoulder), then one warm
    # halo of its own round the camp lamp so the amber holds against all that cyan
    a = sk.noir_grade(a, shadow_detail=0.80, bloom_threshold=0.64, bloom_radius=1.0)
    a = sk.glow(a, threshold=0.55, radius=h * 0.030, strength=0.22, tint=(1.0, 0.62, 0.26))
    a = sk.snow_flecks(a, seed, count={"main": 120, "header": 90, "small": 40, "hero": 170, "vertical": 110, "itch": 120}[kind],
                       x_range=(0.30, 1.0) if kind in ("main", "header", "small") else (0.0, 1.0), length=0.012, slant=0.5, alpha=0.70)
    # the title's safe ground: ink at the left of the wide capsules, ink across the top of the tall ones
    if kind in ("main", "header", "small"):
        a = sk.fade_left(a, *{"main": (0.20, 0.36), "header": (0.22, 0.40), "small": (0.26, 0.46)}[kind])
    elif kind in ("vertical", "itch"):
        a = sk.fade_top(a, 0.04, 0.30, amount=0.92)
    if (w, h) != tuple(size):
        a = sk.downsample(a, size)
    a = sk.paper_grain(a, seed, strength=0.018 if kind != "hero" else 0.014)
    a = sk.floor_ink(a)
    if with_title and kind in TITLES:
        a = TITLES[kind](a)
    elif with_title and kind == "vertical":
        a = title_vertical(a)
    return a


def title_vertical(a):
    t = sk.Titler(a)
    cx = 187
    big = _fit(t, "NORTHWING", sk.FONT_BOLD, 250, 1.0)
    small = _fit(t, "NOTES FROM THE", sk.FONT_BOLD, 150, 1.6, start=30)
    t.text((cx, 44), "NOTES FROM THE", small, fill=sk.AMBER, stroke=1, tracking=1.6, anchor="m")
    t.text((cx, 84), "NORTHWING", big, tracking=1.0, anchor="m")
    t.rule(cx - 125, cx + 125, 100)
    return t.array()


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

    for scene_no, builder in ((1, build_scene_1), (2, build_scene_2), (3, build_scene_3)):
        names = [n for n in wanted if OUTPUTS[n][0] == scene_no]
        if not names:
            continue
        cam = builder()
        for name in names:
            _scene, fname, size, ss = OUTPUTS[name]
            ink = INK_PX[name] * ss
            if preview:
                # previews are rendered at about a quarter of the pixels, then shown at final size
                pv = 0.34 if not name.endswith("hero") else 0.2223
                mw, mh = int(size[0] * ss * pv), int(size[1] * ss * pv)
                ink *= pv
            else:
                mw, mh = int(size[0] * ss), int(size[1] * ss)
            lens, shx, shy = {1: SCENE_1_CAMS, 2: SCENE_2_CAMS, 3: SCENE_3_CAMS}[scene_no][name]
            cam.data.lens = lens
            cam.data.shift_x = shx
            cam.data.shift_y = shy
            sk.set_ink_width(ink)
            master = sk.render_to(os.path.join(work, "master_" + name + ".png"), mw, mh)
            final_size = size if not (preview and name.endswith("hero")) else (mw, mh)
            fin = {1: finish_scene_1, 2: finish_scene_2, 3: finish_scene_3}[scene_no](name, master, final_size, with_title)
            path = os.path.join(out_dir, fname)
            sk.save(fin, path)
            print(f"[OK] {name:6s} -> {path}  (master {mw}x{mh}, ink {ink:.1f}px, font {sk.font_name()})")



if __name__ == "__main__":
    main()
