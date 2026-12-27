"""
Shared kit for the two playable Prof. Dyer hero rigs (build_professor.py, build_dyer.py).

Adds to northwing_kit:
  * painted 1024 x 1024 textures in flat Mignola tones with pooled ink shadows, each with a normal
    map and a roughness map (tweed herringbone, oiled canvas, knit wool, fur, worn leather, brass)
  * baked chiaroscuro: every vertex is shaded by how enclosed it is and how far it turns from the
    light, so folds, lapels and the planes of the face carry their own shadow into the game
  * creased sleeves, tufted fur trims, straps laid on a body, and the 1931 field gear both rigs
    wear: Pickman's folding bellows camera, the brass pocket lantern and the ice axe

Everything is in GAME space (x forward, y up, z toward the camera), one unit to the metre.
The hero cloth is mapped at HERO_UV repeats per metre, so one texture spans the whole figure and
row r of the image sits r / size * 2 metres off the ground: snow can be painted on the shoulders.
"""

import math
import random

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import northwing_kit as nk

HERO = 1024
HERO_UV = 0.5  # texture repeats per metre for the painted hero cloth: one repeat is two metres


# ---------------------------------------------------------------------------
# Painted textures
# ---------------------------------------------------------------------------
def _aniso(size, cells_x, cells_y, seed):
    """Tileable value noise with different cell counts across and up, 0..1."""
    rng = np.random.default_rng(seed)
    grid = rng.random((cells_y, cells_x))

    def axis(cells):
        idx = np.arange(size) * cells / size
        i0 = np.floor(idx).astype(int) % cells
        f = idx - np.floor(idx)
        return i0, (i0 + 1) % cells, f * f * (3 - 2 * f)

    x0, x1, fx = axis(cells_x)
    y0, y1, fy = axis(cells_y)
    top = grid[y0][:, x0] * (1 - fx)[None, :] + grid[y0][:, x1] * fx[None, :]
    bot = grid[y1][:, x0] * (1 - fx)[None, :] + grid[y1][:, x1] * fx[None, :]
    return top * (1 - fy)[:, None] + bot * fy[:, None]


def _poster(h, levels=4, soft=0.10):
    """Flat tones with a narrow soft step between them, as brushed gouache rather than a gradient."""
    x = np.clip(h, 0.0, 1.0) * levels
    f = np.floor(x)
    t = np.clip((x - f - 0.5) / soft + 0.5, 0.0, 1.0)
    return np.clip((f + t) / levels, 0.0, 1.0)


def _step(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _ink(size, seed, cover=0.16, cells=5, stretch=1):
    """Pooled ink: large soft-edged shapes covering about `cover` of the cloth."""
    n = _aniso(size, cells * stretch, cells, seed) * 0.65 + _aniso(size, cells * 3 * stretch, cells * 3, seed + 5) * 0.35
    thr = np.quantile(n, 1.0 - cover)
    return _step(thr - 0.012, thr + 0.012, n)


def _fold_strokes(size, seed, count=26, strength=1.0):
    """Brushed fold shadows: narrow dark strokes running down the cloth, broken along their length."""
    lanes = _aniso(size, count, 2, seed)
    thr = np.quantile(lanes, 0.90)
    stroke = _step(thr, thr + 0.03, lanes)
    broken = _step(0.42, 0.58, _aniso(size, count // 2, 7, seed + 3))
    return stroke * broken * strength


def _rows(size):
    """Height above the ground (metres) of every image row at HERO_UV."""
    return (np.arange(size) / size / HERO_UV)[:, None] * np.ones((1, size))


def _quant(a, steps):
    """Round to a few dozen flat steps: gouache has no gradients, and the PNGs pack several times smaller."""
    return np.round(np.clip(a, 0.0, 1.0) * steps) / steps


def _soften(h):
    """Tileable 3 x 3 blur, so a relief map keeps its folds and weave but not its single-pixel noise."""
    out = np.zeros_like(h)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            out += np.roll(np.roll(h, dy, axis=0), dx, axis=1) * ((2 - abs(dy)) * (2 - abs(dx)))
    return out / 16.0


def _finish(name, albedo, height, rough, bump=1.6, metal=0.0):
    """Save albedo, normal and occlusion-roughness-metal maps. rough is 0..1 per pixel."""
    orm = np.stack([np.ones_like(rough), _quant(np.clip(rough, 0, 1), 24), np.full_like(rough, metal)], axis=-1)
    normal = _quant(nk._normal_from_height(_soften(height), bump), 48)
    return (nk._save_image(name, _quant(albedo, 40)), nk._save_image(name + "_n", normal, True), nk._save_image(name + "_orm", orm, True))


def paint_tweed(name, dark, light, seed=11, size=HERO):
    """Wool herringbone tweed: chevron weave in flat tones, slub flecks, ink pooled in the folds."""
    yy, xx = np.mgrid[0:size, 0:size]
    band = (xx // 8) % 2
    diag = np.where(band == 0, (xx + yy) % 8, (xx - yy) % 8)
    weave = (diag < 4).astype(float)
    soft = nk._fbm(size, seed, 3, 6)
    fleck = (np.random.default_rng(seed).random((size, size)) > 0.985).astype(float)
    tone = _poster(soft * 0.70 + weave * 0.30, 4)
    ink = np.clip(_ink(size, seed + 21, 0.07) * 0.7 + _fold_strokes(size, seed + 31, 30, 0.6), 0, 1)
    rgb = nk._tint(np.clip(tone * 0.80 + weave * 0.20 + fleck * 0.35, 0, 1), dark, light)
    rgb *= (1.0 - ink * 0.55)[..., None]
    return _finish(name, rgb, weave * 0.55 + soft * 0.45 - ink * 0.25, 0.96 - ink * 0.06 - weave * 0.03, 1.5)


def paint_canvas(name, dark, light, seed=23, size=HERO, snow=0.0, snow_heights=()):
    """Heavy oiled canvas: plain coarse weave, rubbed pale along its wear, ink in the folds.
    snow dusts the cloth round the given heights (metres), as it settles on shoulders and a hem."""
    yy, xx = np.mgrid[0:size, 0:size]
    weave = (np.sin(xx * math.tau * 170 / size) * np.sin(yy * math.tau * 170 / size)) * 0.5 + 0.5
    soft = nk._fbm(size, seed, 4, 5)
    wear = _step(0.60, 0.74, _aniso(size, 7, 18, seed + 9))
    tone = _poster(soft * 0.78 + weave * 0.12 + wear * 0.22, 4)
    ink = np.clip(_ink(size, seed + 21, 0.06) * 0.7 + _fold_strokes(size, seed + 31, 28, 0.6), 0, 1)
    rgb = nk._tint(np.clip(tone, 0, 1), dark, light) * (1.0 - ink * 0.55)[..., None]
    rough = 0.97 - wear * 0.10 - ink * 0.05
    height = weave * 0.35 + soft * 0.65 - ink * 0.30
    if snow > 0.0:
        y = _rows(size)
        settle = np.zeros_like(y)
        for (centre, spread) in snow_heights:
            settle = np.maximum(settle, np.exp(-((y - centre) / spread) ** 2))
        grain = nk._fbm(size, seed + 41, 4, 24) * 0.6 + np.random.default_rng(seed + 43).random((size, size)) * 0.4
        dust = _step(0.78 - 0.30 * settle * snow, 0.83 - 0.30 * settle * snow, grain)
        rgb = rgb * (1.0 - dust[..., None]) + np.array((0.90, 0.93, 0.96))[None, None, :] * dust[..., None]
        rough = np.maximum(rough, dust * 0.99)
        height = height + dust * 0.30
    return _finish(name, rgb, height, rough, 1.3)


def paint_knit(name, dark, light, seed=27, size=512, stripe=None, snow=0.0):
    """Knitted wool: rows of V stitches, with an optional pair of stripes across the piece."""
    yy, xx = np.mgrid[0:size, 0:size]
    col = (xx % 16) / 16.0
    row = ((yy + np.abs(col - 0.5) * 16.0) % 12) / 12.0
    stitch = (1.0 - np.abs(col - 0.5) * 2.0) * 0.5 + (np.sin(row * math.pi)) * 0.5
    soft = nk._fbm(size, seed, 3, 5)
    tone = _poster(stitch * 0.5 + soft * 0.5, 3)
    ink = _ink(size, seed + 21, 0.06)
    rgb = nk._tint(tone, dark, light)
    if stripe is not None:
        bandmask = (((yy * 16 // size) % 8) == 0).astype(float)[..., None]
        rgb = rgb * (1.0 - bandmask) + nk._tint(tone, tuple(c * 0.6 for c in stripe), stripe) * bandmask
    rgb *= (1.0 - ink * 0.62)[..., None]
    if snow > 0.0:
        dust = _step(0.80, 0.86, np.random.default_rng(seed + 43).random((size, size)) * 0.5 + nk._fbm(size, seed + 41, 3, 20) * 0.5 + snow * 0.1)
        rgb = rgb * (1.0 - dust[..., None]) + np.array((0.90, 0.93, 0.96))[None, None, :] * dust[..., None]
    return _finish(name, rgb, stitch * 0.8 + soft * 0.2, np.full((size, size), 0.97), 2.0)


def paint_fur(name, dark, light, seed=71, size=HERO, frost=0.0):
    """Shaggy fur in brushed clumps: dark parted roots, pale tips, frost caught on the ends."""
    strands = _aniso(size, 180, 10, seed)
    clump = _aniso(size, 26, 9, seed + 3)
    tuft = nk._fbm(size, seed + 9, 3, 14)
    h = np.clip(strands * 0.30 + clump * 0.40 + tuft * 0.30, 0, 1)
    tone = _poster(h, 4, 0.16)
    roots = _step(0.60, 0.72, 1.0 - clump * 0.6 - tuft * 0.4)
    rgb = nk._tint(tone, dark, light) * (1.0 - roots * 0.60)[..., None]
    if frost > 0.0:
        tips = _step(0.80 - 0.06 * frost, 0.88 - 0.06 * frost, strands * 0.5 + clump * 0.5)
        rgb = rgb * (1.0 - tips[..., None] * 0.7) + np.array((0.92, 0.95, 0.97))[None, None, :] * tips[..., None] * 0.7
    return _finish(name, rgb, tuft * 0.5 + clump * 0.35 + strands * 0.15, np.full((size, size), 0.98), 2.6)


def paint_leather(name, dark, light, seed=31, size=HERO, scuff=0.5):
    """Worn grain leather: creases inked dark, edges and scratches rubbed pale and dry."""
    cells = nk._fbm(size, seed, 2, 40)
    crease = np.abs(nk._fbm(size, seed + 3, 4, 7) - 0.5) * 2.0
    tone = _poster(0.25 + cells * 0.35 + crease * 0.40, 4)
    cracks = _step(0.12, 0.05, crease)
    scratch = _step(0.90, 0.97, np.abs(np.sin((_aniso(size, 5, 40, seed + 13) * 3.0 + _aniso(size, 40, 5, seed + 15) * 0.6) * math.pi * 4.0))) * _step(0.45, 0.65, nk._fbm(size, seed + 17, 2, 5))
    rub = _step(0.62, 0.78, nk._fbm(size, seed + 19, 3, 4)) * scuff
    rgb = nk._tint(np.clip(tone + rub * 0.30, 0, 1), dark, light)
    rgb *= (1.0 - cracks * 0.50)[..., None]
    pale = np.clip(scratch * scuff, 0, 1)[..., None]
    rgb = rgb * (1.0 - pale * 0.55) + np.array(light)[None, None, :] * 1.25 * pale * 0.55
    rough = 0.52 + rub * 0.30 + pale[..., 0] * 0.30 + cracks * 0.20
    return _finish(name, rgb, cells * 0.45 + crease * 0.55 - cracks * 0.4, rough, 2.0)


def paint_brass(name, dark, light, seed=91, size=512):
    """Scuffed brass: bright where it is handled, tarnished brown in the hollows. (No roughness map,
    so the game can still read and set how bright the metal is.)"""
    tarnish = _step(0.46, 0.66, nk._fbm(size, seed, 4, 5))
    scratch = _step(0.93, 0.98, np.abs(np.sin((_aniso(size, 60, 4, seed + 13) * 2.0 + _aniso(size, 4, 30, seed + 15)) * math.pi * 3.0)))
    tone = _poster(1.0 - tarnish * 0.75, 3)
    rgb = nk._tint(tone, dark, light)
    rgb = rgb * (1.0 - scratch[..., None] * 0.35) + np.array((1.0, 0.92, 0.66))[None, None, :] * scratch[..., None] * 0.35
    normal = _quant(nk._normal_from_height(_soften(tarnish * 0.6 + scratch * 0.4), 1.2), 48)
    return (nk._save_image(name, _quant(rgb, 40)), nk._save_image(name + "_n", normal, True))


def paint_skin(name, base, seed=97, size=256):
    """Skin in two flat tones with a warmer flush, so the face is paint rather than plastic."""
    soft = nk._fbm(size, seed, 3, 4)
    tone = _poster(0.55 + (soft - 0.5) * 0.9, 3, 0.2)
    dark = tuple(c * 0.80 for c in base)
    rgb = nk._tint(tone, dark, base)
    return (nk._save_image(name, rgb), None)


def hero_mat(name, tex, rough=1.0, metal=0.0, normal_strength=0.6):
    """Principled material from a painted (albedo, normal[, occlusion-roughness-metal]) set.
    Only the roughness channel is wired: the metal value stays a plain number, so the game can still
    tell cloth from brass by it."""
    m = nk.mat(name, rough=rough, metal=metal, tex=(tex[0], tex[1]), normal_strength=normal_strength)
    if len(tex) > 2 and tex[2] is not None:
        nt = m.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        img = nt.nodes.new("ShaderNodeTexImage")
        img.image = tex[2]
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(img.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    return m


# ---------------------------------------------------------------------------
# Placement
# ---------------------------------------------------------------------------
class Frame:
    """A little local space standing on a body: +x points outward at `angle` degrees round the
    figure (0 = chest front, 90 = camera side), +y is up, +z runs along the body to the left of +x."""

    def __init__(self, origin, angle):
        self.o = origin
        self.angle = angle
        a = math.radians(angle)
        self.d = (math.cos(a), 0.0, math.sin(a))
        self.t = (-math.sin(a), 0.0, math.cos(a))

    def p(self, x, y, z):
        return (self.o[0] + x * self.d[0] + z * self.t[0], self.o[1] + y, self.o[2] + x * self.d[2] + z * self.t[2])

    def rot(self, rx=0.0, rz=0.0, ry=0.0):
        return (rx, -self.angle + ry, rz)


# ---------------------------------------------------------------------------
# Cloth, fur and straps
# ---------------------------------------------------------------------------
def sleeve(points, sides, seed, step=0.030):
    """Rings down a sleeve or trouser leg with creases. points: [(x, y, z, rx, rz, crease), ...] top to bottom."""
    samples = []
    for i in range(len(points) - 1):
        p0, p1 = points[i], points[i + 1]
        steps = max(1, int(round(abs(p0[1] - p1[1]) / step)))
        for s in range(steps):
            t = s / steps
            samples.append(tuple(p0[c] + (p1[c] - p0[c]) * t for c in range(6)))
    samples.append(points[-1])
    rings = []
    for (x, y, z, rx, rz, crease) in samples:
        ring = []
        for i in range(sides):
            a = math.tau * i / sides
            d = crease * (0.0030 * math.sin(y * 96.0 + 2.6 * math.sin(a + seed) + seed) + 0.0040 * math.sin(2.0 * a + y * 31.0 + seed) + 0.0016 * math.sin(5.0 * a - y * 55.0 + seed))
            ring.append((x + math.cos(a) * (rx + d), y, z + math.sin(a) * (rz + d)))
        rings.append(ring)
    return rings


def shag(obj, amp, seed):
    """Rough up a fur trim so its outline is tufted instead of a smooth sausage."""
    rng = random.Random(seed)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    for v in bm.verts:
        c = v.co
        clump = math.sin(c.x * 61.0 + c.z * 37.0) * math.sin(c.y * 53.0 - c.z * 44.0)
        v.co += v.normal * (rng.uniform(-amp * 0.35, amp) + clump * amp * 0.45)
    bm.to_mesh(obj.data)
    bm.free()
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def fur_tube(k, path, radii, material, name, amp, seed, segs=8, closed=False):
    """Fur trim swept along a path. The ring frame turns with the path, so it never pinches."""
    n = len(path)
    rings = []
    prev_o = None
    for i, p in enumerate(path):
        a = path[(i - 1) % n] if (closed or i > 0) else p
        b = path[(i + 1) % n] if (closed or i < n - 1) else p
        t = [b[c] - a[c] for c in range(3)]
        tl = math.sqrt(sum(c * c for c in t)) or 1.0
        t = [c / tl for c in t]
        o = ([0.0, 1.0, 0.0] if abs(t[1]) < 0.9 else [1.0, 0.0, 0.0]) if prev_o is None else prev_o
        dot = sum(o[c] * t[c] for c in range(3))
        o = [o[c] - t[c] * dot for c in range(3)]
        ol = math.sqrt(sum(c * c for c in o)) or 1.0
        o = [c / ol for c in o]
        prev_o = o
        bn = [t[1] * o[2] - t[2] * o[1], t[2] * o[0] - t[0] * o[2], t[0] * o[1] - t[1] * o[0]]
        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        rings.append([tuple(p[c] + (o[c] * math.cos(math.tau * j / segs) + bn[c] * math.sin(math.tau * j / segs)) * r for c in range(3)) for j in range(segs)])
    if closed:
        rings.append(rings[0])
    obj = k.loft(rings, material, name, cap_start=not closed, cap_end=not closed, smooth=80.0)
    return shag(obj, amp, seed)


def smooth_path(pts, passes=2):
    for _ in range(passes):
        out = [pts[0]]
        for i in range(1, len(pts) - 1):
            out.append(tuple((pts[i - 1][c] + 2.0 * pts[i][c] + pts[i + 1][c]) * 0.25 for c in range(3)))
        out.append(pts[-1])
        pts = out
    return pts


def band(k, surface, angles_ys, half_w_deg, outer, inner, material, name, closed=False):
    """A flat strap lying on a body. surface(angle, y, scale) gives a point on the coat."""
    rings = []
    for (a, y) in angles_ys:
        rings.append([surface(a - half_w_deg, y, outer), surface(a + half_w_deg, y, outer), surface(a + half_w_deg, y, inner), surface(a - half_w_deg, y, inner)])
    if closed:
        rings.append(rings[0])
    return k.loft(rings, material, name, smooth=30.0, cap_start=not closed, cap_end=not closed)


def dense(path, per=3):
    """Straight-line subdivision of a list of tuples."""
    out = []
    for i in range(len(path) - 1):
        for s in range(per):
            t = s / per
            out.append(tuple(path[i][c] + (path[i + 1][c] - path[i][c]) * t for c in range(len(path[i]))))
    out.append(path[-1])
    return out


# ---------------------------------------------------------------------------
# 1931 field gear
# ---------------------------------------------------------------------------
def bellows_camera(k, f, leather, bellows, brass, steel, glass, scale=1.0):
    """Pickman's Lens: a folding bellows plate camera. f is a Frame on the chest; the lens looks along +x.
    Body, drop bed, pleated bellows drawn out to a brass lens standard, viewfinder and a flash pan."""
    s = scale
    k.box((0.050 * s, 0.108 * s, 0.140 * s), f.p(0.025 * s, 0.0, 0.0), leather, bevel=0.009, rot=f.rot(), segs=1, name="CameraBody")
    k.box((0.006 * s, 0.092 * s, 0.124 * s), f.p(0.052 * s, 0.0, 0.0), brass, bevel=0.002, rot=f.rot(), segs=1, name="CameraFrontPlate")
    # the drop bed the lens standard rides out on, with its two brass struts
    k.box((0.096 * s, 0.007 * s, 0.116 * s), f.p(0.098 * s, -0.050 * s, 0.0), leather, bevel=0.003, rot=f.rot(), segs=1, name="CameraBed")
    for sz in (1.0, -1.0):
        k.tube([f.p(0.052 * s, 0.020 * s, sz * 0.060 * s), f.p(0.138 * s, -0.046 * s, sz * 0.056 * s)], 0.0026 * s, brass, segs=4, name="CameraStrut")
    # bellows: square pleats that step down toward the lens
    pleats = 5
    rings = []
    for i in range(pleats * 2 + 1):
        t = i / (pleats * 2)
        half_h = (0.042 - 0.014 * t) * s * (1.0 if i % 2 == 0 else 0.84)
        half_w = (0.056 - 0.020 * t) * s * (1.0 if i % 2 == 0 else 0.86)
        x = (0.055 + 0.064 * t) * s
        rings.append([f.p(x, -half_h, -half_w), f.p(x, -half_h, half_w), f.p(x, half_h, half_w), f.p(x, half_h, -half_w)])
    k.loft(rings, bellows, "CameraBellows", cap_start=False, cap_end=False, smooth=20.0)
    # lens standard, brass barrel, shutter ring and the glass
    k.box((0.008 * s, 0.062 * s, 0.076 * s), f.p(0.121 * s, 0.0, 0.0), brass, bevel=0.003, rot=f.rot(), segs=1, name="CameraStandard")
    k.cyl(0.026 * s, 0.023 * s, 0.026 * s, f.p(0.136 * s, 0.0, 0.0), brass, segs=12, rot=f.rot(rz=-90.0), bevel=0.003, name="CameraLens")
    k.torus(0.0245 * s, 0.0036 * s, f.p(0.149 * s, 0.0, 0.0), steel, rot=f.rot(rz=90.0), segs=12, tube=4, name="CameraShutterRing")
    k.cyl(0.018 * s, 0.018 * s, 0.004 * s, f.p(0.150 * s, 0.0, 0.0), glass, segs=12, rot=f.rot(rz=-90.0), name="CameraGlass")
    # brilliant viewfinder on top and the wind knob
    k.box((0.022 * s, 0.020 * s, 0.022 * s), f.p(0.030 * s, 0.064 * s, -0.040 * s), brass, bevel=0.004, rot=f.rot(), segs=1, name="CameraFinder")
    k.cyl(0.010 * s, 0.010 * s, 0.012 * s, f.p(0.022 * s, 0.060 * s, 0.050 * s), brass, segs=8, name="CameraKnob")
    # magnesium flash pan on a stem at the side
    k.cyl(0.0036 * s, 0.0036 * s, 0.070 * s, f.p(0.020 * s, 0.062 * s, 0.078 * s), brass, segs=5, name="FlashStem")
    k.cyl(0.009 * s, 0.034 * s, 0.022 * s, f.p(0.034 * s, 0.100 * s, 0.078 * s), steel, segs=12, rot=f.rot(rz=-90.0), name="FlashDish")


def pocket_lantern(k, pos, brass, flame, size=1.0):
    """Brass pocket lantern hanging from a hook: bail, vented cap, glass chimney in a wire cage, fount.
    pos is where the hook leaves the belt; the lantern hangs below it."""
    s = size
    lx, top, lz = pos
    ly = top - 0.150 * s  # middle of the glass
    k.tube([(lx, top + 0.012, lz - 0.016), (lx, top + 0.020, lz), (lx, top + 0.004, lz + 0.010), (lx, top - 0.030 * s, lz + 0.004), (lx, ly + 0.086 * s, lz)], 0.0042, brass, segs=5, name="LanternHook")
    k.torus(0.034 * s, 0.0034, (lx, ly + 0.062 * s, lz), brass, rot=(90, 0, 0), segs=12, tube=4, arc=180.0, name="LanternBail")
    k.cyl(0.018 * s, 0.011 * s, 0.022 * s, (lx, ly + 0.070 * s, lz), brass, segs=8, name="LanternVent")
    k.cyl(0.038 * s, 0.021 * s, 0.024 * s, (lx, ly + 0.050 * s, lz), brass, segs=10, bevel=0.003, name="LanternCap")
    k.cyl(0.026 * s, 0.023 * s, 0.074 * s, (lx, ly, lz), flame, segs=10, name="LanternGlass")
    k.cyl(0.038 * s, 0.041 * s, 0.028 * s, (lx, ly - 0.049 * s, lz), brass, segs=10, bevel=0.004, name="LanternFount")
    k.cyl(0.006 * s, 0.006 * s, 0.014 * s, (lx + 0.042 * s, ly - 0.046 * s, lz), brass, segs=6, rot=(0, 0, 90), name="LanternFiller")
    for gi in range(4):
        ga = math.radians(45.0 + 90.0 * gi)
        k.tube([(lx + math.cos(ga) * 0.035 * s, ly - 0.038 * s, lz + math.sin(ga) * 0.035 * s), (lx + math.cos(ga) * 0.035 * s, ly, lz + math.sin(ga) * 0.035 * s), (lx + math.cos(ga) * 0.029 * s, ly + 0.040 * s, lz + math.sin(ga) * 0.029 * s)], 0.0026, brass, segs=4, name="LanternCage")
    k.torus(0.035 * s, 0.0026, (lx, ly, lz), brass, segs=12, tube=4, name="LanternGuard")


def ice_axe(k, grip, pitch, z, ash, leather, steel, length=0.68, flip=False, head=1.0, loop=True, bevel=0.004):
    """Ice axe: ash shaft with a leather grip and wrist loop, steel spike and ferrule, pick and adze.
    grip is where the hand holds it; pitch tips the head forward from upright. flip turns the pick to
    point backward (as it hangs at the hip), head scales the steel head, loop adds the wrist loop."""
    hx, hy = grip
    dx, dy = math.sin(math.radians(pitch)), math.cos(math.radians(pitch))
    up = length - 0.20  # the hand grips a fifth of the way up from the spike

    def at(d):
        return (hx + dx * d, hy + dy * d, z)

    k.cyl(0.0145, 0.0165, length, at(up - length * 0.5), ash, segs=8, rot=(0, 0, -pitch), name="PickShaft")
    k.cyl(0.0185, 0.0185, 0.17, at(0.01), leather, segs=8, rot=(0, 0, -pitch), bevel=0.004, name="PickGrip")
    k.cyl(0.0, 0.0150, 0.085, at(-0.20 - 0.040), steel, segs=6, rot=(0, 0, -pitch), name="PickSpike")
    k.cyl(0.0170, 0.0170, 0.030, at(-0.195), steel, segs=8, rot=(0, 0, -pitch), name="PickFerrule")
    head_at = at(up - 0.005)
    fx = -head if flip else head
    k.box((0.050, 0.044, 0.034), head_at, steel, bevel=0.006, rot=(0, 0, -pitch), segs=1, name="PickCollar")
    k.extrude([(x * fx, y * head) for (x, y) in [(-0.015, 0.024), (0.10, 0.026), (0.21, 0.010), (0.295, -0.034), (0.335, -0.090), (0.288, -0.050), (0.205, -0.016), (0.10, -0.006), (-0.015, -0.008)]], 0.020, head_at, steel, bevel=bevel, rot=(0, 0, -pitch), name="PickBlade")
    k.extrude([(x * fx, y * head) for (x, y) in [(0.015, 0.020), (-0.085, 0.016), (-0.115, -0.004), (-0.085, 0.002), (0.015, -0.006)]], 0.062 * head, head_at, steel, bevel=bevel, rot=(0, 0, -pitch), name="PickAdze")
    if not loop:
        return
    k.tube([at(0.10), (hx + dx * 0.06 - dy * 0.05, hy + dy * 0.06 + dx * 0.05, z + 0.012), (hx - dy * 0.06, hy + dx * 0.06, z + 0.012), at(-0.03)], 0.0036, leather, segs=4, name="PickWristLoop")


# ---------------------------------------------------------------------------
# Baked chiaroscuro and the finishing pass
# ---------------------------------------------------------------------------
def bake_shade(k, floor=0.38, reach=0.09, rays=10, seed=7, skip=(), soft=()):
    """Shade every vertex by how enclosed it is (folds, under the lapel, the eye sockets, between the
    arm and the coat) and by how far it turns from a high light. The result is stored as vertex
    colour, which the game multiplies into the painted cloth. Materials named in `skip` (things that
    glow, clear glass) stay unshaded; those in `soft` (skin) are shaded only lightly."""
    objs = [o for group in k.groups.values() for o in group]
    verts, polys = [], []
    for o in objs:
        base = len(verts)
        verts.extend(v.co.copy() for v in o.data.vertices)
        polys.extend(tuple(base + i for i in p.vertices) for p in o.data.polygons)
    tree = BVHTree.FromPolygons(verts, polys, epsilon=0.0)
    rng = random.Random(seed)
    dirs = []
    while len(dirs) < rays:
        d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
        if 0.1 < d.length <= 1.0:
            dirs.append(d.normalized())
    for o in objs:
        me = o.data
        attr = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        lit = any(m is not None and m.name in skip for m in me.materials)
        low = 0.62 if any(m is not None and m.name in soft for m in me.materials) else floor
        vals = []
        for v in me.vertices:
            if lit:
                vals.append(1.0)
                continue
            n = v.normal
            start = v.co + n * 0.004
            open_sky = 0.0
            total = 0.0
            for d in dirs:
                dd = d if d.dot(n) > 0.0 else -d
                w = dd.dot(n)
                total += w
                hit = tree.ray_cast(start, dd, reach)
                if hit[0] is None:
                    open_sky += w
                else:
                    open_sky += w * (hit[3] / reach) ** 2
            ao = open_sky / total if total > 0.0 else 1.0
            sky = 0.80 + 0.20 * max(-0.6, n.z)  # Blender z is up
            vals.append(max(low, min(1.0, (0.30 + 0.70 * ao ** 1.2) * sky + 0.06)))
        flat = []
        for s in vals:
            flat.extend((s, s, s, 1.0))
        attr.data.foreach_set("color", flat)
        me.color_attributes.active_color = attr
        me.color_attributes.render_color_index = list(me.color_attributes).index(attr)


def part_report(k):
    """Triangles by part name, largest first: where a rig's budget is going."""
    counts = {}
    for group in k.groups.values():
        for o in group:
            o.data.calc_loop_triangles()
            key = o.name.rstrip("0123456789.")
            counts[key] = counts.get(key, 0) + len(o.data.loop_triangles)
    return sorted(counts.items(), key=lambda kv: -kv[1])


def finish(k, out_path, budget=18000, unshaded=(), soft=(), report=False):
    """Bake the shading, check the triangle budget and export the .glb with its vertex colours."""
    if report:
        for name, n in part_report(k):
            print(f"    {n:6d}  {name}")
    bake_shade(k, skip=unshaded, soft=soft)
    tris = k.finish(out_path, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True)
    if tris > budget:
        raise RuntimeError(f"{out_path}: {tris} triangles is over the hero budget of {budget}")
    return tris

