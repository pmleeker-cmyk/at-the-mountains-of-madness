"""
Look-and-finish helpers for the storefront key art (used by render_storefront.py).

What lives here:
  * the ink-and-flat-colour "toon" material every model is switched to before rendering
    (hard stepped bands, crushed black shadows - the Mignola chiaroscuro look of the game),
  * black ink outlines (Blender's Freestyle line renderer),
  * loading the game's own .glb models,
  * the print finish done after rendering (paper grain, snow flecks, glow, downsample),
  * the title lettering laid over the finished picture.

How the lighting trick works: each light in the scene shines in ONE pure colour channel.
  red channel   = the main cold light (moon / storm window)
  green channel = the warm lamp light (lantern / banker's lamp)
  blue channel  = the accent light (crimson watch-fire / green lamp-shade glow)
The toon material reads how much of each channel reaches a surface and, with hard
thresholds, paints flat bands: ink black -> half tone -> lit colour, then the lamp colour,
then the accent colour on top. Nothing is soft, nothing bounces.
"""

import math
import os

import bpy
import numpy as np
from mathutils import Vector

INK = (8 / 255.0, 10 / 255.0, 13 / 255.0)          # "Abyssal Ink" #080A0D
BONE = (0xD6, 0xD1, 0xC4)                          # "Midsummer Bone" #D6D1C4
AMBER = (0xD4, 0x9B, 0x4B)                         # "Gaslamp Amber" #D49B4B
INK_255 = (8, 10, 13)

# Title fonts, best first. None of the brief's preferred faces (IM Fell English SC, Caslon
# Antique) is installed on the build machine, so the first one found here is used.
# To change the lettering, put your .ttf/.otf path at the top of each list.
FONT_BOLD = [
    "/usr/share/fonts/urw-base35/C059-Bold.otf",
    "/usr/share/fonts/liberation-serif-fonts/LiberationSerif-Bold.ttf",
    "/usr/share/fonts/google-crosextra-caladea-fonts/Caladea-Bold.ttf",
]
FONT_ITALIC = [
    "/usr/share/fonts/urw-base35/C059-Italic.otf",
    "/usr/share/fonts/liberation-serif-fonts/LiberationSerif-Italic.ttf",
    "/usr/share/fonts/google-crosextra-caladea-fonts/Caladea-Italic.ttf",
]


def lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def srgb(r, g, b):
    """sRGB (0..1, as seen on screen) -> linear RGBA for Blender."""
    return (lin(r), lin(g), lin(b), 1.0)


def hexcol(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


# ---------------------------------------------------------------------------
# Toon material
# ---------------------------------------------------------------------------
class Look:
    """The colours and thresholds of one scene's lighting."""

    def __init__(self, **kw):
        self.ink = INK
        self.key_mid = (0.30, 0.42, 0.50)     # multiplies the surface colour in half tone
        self.key_lit = (0.86, 0.95, 1.00)     # multiplies the surface colour in full light
        self.t_mid = 0.06                     # red-channel level where half tone starts
        self.t_lit = 0.45                     # ... and where full light starts
        self.warm = (1.00, 0.72, 0.36)        # lamp light colour
        self.warm_hot = (1.00, 0.90, 0.62)
        self.t_warm = 0.10
        self.t_warm_hot = 0.80
        self.accent = (0.62, 0.07, 0.06)      # accent light colour (dim band)
        self.accent_hot = (0.95, 0.20, 0.10)  # accent light colour (bright band)
        self.t_acc = 0.10
        self.t_acc_hot = 0.70
        self.fog = (0.10, 0.17, 0.21)         # distance haze colour (objects opt in with nw_fog)
        self.accent_under = False             # True: the lamp colour is painted over the accent, not under it
        for k, v in kw.items():
            setattr(self, k, v)


def _toon_group(look):
    """One shared node group: surface colour in, flat stepped shading out."""
    g = bpy.data.node_groups.new("NW_Toon", "ShaderNodeTree")
    g.interface.new_socket("Base", in_out="INPUT", socket_type="NodeSocketColor")
    g.interface.new_socket("Shader", in_out="OUTPUT", socket_type="NodeSocketShader")
    N, L = g.nodes, g.links
    gin, gout = N.new("NodeGroupInput"), N.new("NodeGroupOutput")
    diff = N.new("ShaderNodeBsdfDiffuse")
    diff.inputs["Color"].default_value = (1, 1, 1, 1)
    s2r = N.new("ShaderNodeShaderToRGB")
    L.new(diff.outputs[0], s2r.inputs[0])
    sep = N.new("ShaderNodeSeparateColor")
    L.new(s2r.outputs["Color"], sep.inputs[0])

    def step(chan, thr):
        m = N.new("ShaderNodeMath")
        m.operation = "GREATER_THAN"
        L.new(sep.outputs[chan], m.inputs[0])
        m.inputs[1].default_value = thr
        return m.outputs[0]

    def tinted(tint, lift=0.0):
        """Base colour (optionally lifted toward white) times a light tint."""
        src = gin.outputs["Base"]
        if lift > 0.0:
            lf = N.new("ShaderNodeMix")
            lf.data_type = "RGBA"
            lf.inputs["Factor"].default_value = lift
            L.new(src, lf.inputs["A"])
            lf.inputs["B"].default_value = (1, 1, 1, 1)
            src = lf.outputs["Result"]
        mx = N.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        mx.blend_type = "MULTIPLY"
        mx.inputs["Factor"].default_value = 1.0
        L.new(src, mx.inputs["A"])
        mx.inputs["B"].default_value = srgb(*tint)
        return mx.outputs["Result"]

    def over(under, fac, top):
        mx = N.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        L.new(fac, mx.inputs["Factor"])
        if isinstance(under, tuple):
            mx.inputs["A"].default_value = under
        else:
            L.new(under, mx.inputs["A"])
        if isinstance(top, tuple):
            mx.inputs["B"].default_value = top
        else:
            L.new(top, mx.inputs["B"])
        return mx.outputs["Result"]

    c = over(srgb(*look.ink), step(0, look.t_mid), tinted(look.key_mid))
    c = over(c, step(0, look.t_lit), tinted(look.key_lit))
    def warm_layers(c):
        c = over(c, step(1, look.t_warm), tinted(look.warm, 0.12))
        return over(c, step(1, look.t_warm_hot), tinted(look.warm_hot, 0.35))

    def accent_layers(c):
        c = over(c, step(2, look.t_acc), tinted(look.accent, 0.55))
        return over(c, step(2, look.t_acc_hot), tinted(look.accent_hot, 0.75))

    c = warm_layers(accent_layers(c)) if look.accent_under else accent_layers(warm_layers(c))
    # per-object distance haze: obj["nw_fog"] = 0..1
    att = N.new("ShaderNodeAttribute")
    att.attribute_type = "OBJECT"
    att.attribute_name = "nw_fog"
    c = over(c, att.outputs["Fac"], srgb(*look.fog))
    em = N.new("ShaderNodeEmission")
    L.new(c, em.inputs["Color"])
    L.new(em.outputs[0], gout.inputs["Shader"])
    return g


def _image_average(img):
    try:
        w, h = img.size
        if w == 0 or h == 0:
            return None
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(-1, 4)[:: max(1, (w * h) // 4096)]
        return tuple(float(v) for v in px[:, :3].mean(axis=0)) + (1.0,)   # already linear
    except Exception:
        return None


def flat_material(name, color, emit=False):
    """A new material that is either toon-shaded (emit=False) or a flat unlit colour."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m["nw_flat"] = [float(c) for c in srgb(*color)]
    m["nw_emit"] = bool(emit)
    return m


def toonify_all(look, overrides=None):
    """Swap every material in the file for the flat stepped look.

    overrides: {material name (prefix before any .001): sRGB colour or ("emit", sRGB colour)}
    Materials that glow in the game (lantern flames, lamp glass) stay flat and unlit.
    """
    overrides = overrides or {}
    group = _toon_group(look)
    for m in bpy.data.materials:
        if not m.use_nodes or m.get("nw_done"):
            continue
        nt = m.node_tree
        base, emit = (0.5, 0.5, 0.5, 1.0), False
        key = m.name.split(".")[0]
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is not None:
            sock = bsdf.inputs["Base Color"]
            base = tuple(sock.default_value)
            if sock.is_linked:
                node = sock.links[0].from_node
                if node.type == "TEX_IMAGE" and node.image is not None:
                    base = _image_average(node.image) or base
            es = bsdf.inputs["Emission Strength"]
            ec = bsdf.inputs["Emission Color"]
            if es.default_value > 0.5 and max(ec.default_value[:3]) > 0.02:
                emit = True
                base = tuple(ec.default_value)
        if "nw_flat" in m:
            base = tuple(m["nw_flat"])
            emit = bool(m["nw_emit"])
        if key in overrides:
            ov = overrides[key]
            if isinstance(ov[0], str):
                emit, base = True, srgb(*ov[1])
            else:
                emit, base = False, srgb(*ov)
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        if emit:
            em = nt.nodes.new("ShaderNodeEmission")
            em.inputs["Color"].default_value = base
            nt.links.new(em.outputs[0], out.inputs["Surface"])
        else:
            gn = nt.nodes.new("ShaderNodeGroup")
            gn.node_tree = group
            gn.inputs["Base"].default_value = base
            nt.links.new(gn.outputs[0], out.inputs["Surface"])
        if hasattr(m, "surface_render_method"):
            m.surface_render_method = "DITHERED"
        m.use_backface_culling = False
        m["nw_done"] = True


# ---------------------------------------------------------------------------
# Scene plumbing
# ---------------------------------------------------------------------------
def setup_render(samples=32):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    ee = sc.eevee
    ee.taa_render_samples = samples
    for attr, val in (("use_raytracing", False), ("use_gtao", False), ("use_shadows", True),
                      ("use_volumetric_shadows", False), ("shadow_ray_count", 1), ("shadow_step_count", 6)):
        if hasattr(ee, attr):
            try:
                setattr(ee, attr, val)
            except Exception:
                pass
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.display_settings.display_device = "sRGB"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    sc.render.image_settings.compression = 30
    sc.render.film_transparent = False
    sc.render.use_file_extension = True
    return sc


def setup_ink(width_px, crease_deg=140.0, material_lines=True):
    """Black ink outlines: silhouettes, open edges, sharp creases, colour boundaries."""
    sc = bpy.context.scene
    sc.render.use_freestyle = True
    sc.render.line_thickness_mode = "ABSOLUTE"
    sc.render.line_thickness = 1.0
    vl = bpy.context.view_layer
    fs = vl.freestyle_settings
    fs.crease_angle = math.radians(crease_deg)
    fs.use_smoothness = True
    for ls in list(fs.linesets):
        fs.linesets.remove(ls)
    ls = fs.linesets.new("Ink")
    ls.select_silhouette = True
    ls.select_border = True
    ls.select_crease = True
    ls.select_external_contour = True
    ls.select_material_boundary = material_lines
    ls.select_edge_mark = False
    noink = bpy.data.collections.get("NoInk")
    if noink is not None:
        ls.select_by_collection = True
        ls.collection = noink
        ls.collection_negation = "EXCLUSIVE"
    st = ls.linestyle
    st.color = tuple(lin(c) for c in INK)
    st.thickness = width_px
    st.thickness_position = "CENTER"
    return st


def set_ink_width(width_px):
    for ls in bpy.context.view_layer.freestyle_settings.linesets:
        ls.linestyle.thickness = width_px


def collection(name):
    c = bpy.data.collections.get(name)
    if c is None:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
    return c


def move_to(objs, coll_name):
    c = collection(coll_name)
    for o in objs:
        for old in list(o.users_collection):
            old.objects.unlink(o)
        c.objects.link(o)


def descendants(root):
    out = []
    stack = [root]
    while stack:
        o = stack.pop()
        out.append(o)
        stack.extend(o.children)
    return out


def load_glb(models_dir, name, loc=(0, 0, 0), rot_z=0.0, scale=1.0, fog=0.0, rot=None):
    """Import one of the game's .glb models under a new empty; returns (root, {node name: object})."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(models_dir, name + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    root = bpy.data.objects.new("GLB_" + name, None)
    bpy.context.scene.collection.objects.link(root)
    for o in new:
        if o.parent is None:
            o.parent = root
        if fog > 0.0:
            o["nw_fog"] = fog
    root.location = loc
    root.rotation_euler = rot if rot is not None else (0.0, 0.0, math.radians(rot_z))
    root.scale = (scale, scale, scale)
    return root, {o.name.split(".")[0]: o for o in new}


def group_objects(name, objs, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0, fog=0.0):
    """Hang loose objects (e.g. freshly modelled kit parts) under one empty and place it."""
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    for o in objs:
        o.parent = root
        if fog > 0.0:
            o["nw_fog"] = fog
    root.location = loc
    root.rotation_euler = tuple(math.radians(a) for a in rot)
    root.scale = (scale, scale, scale) if not isinstance(scale, tuple) else scale
    return root


def add_light(kind, channel, loc, power, target=None, radius=0.0, spot_deg=60.0, name="L", shadow=True):
    """A light that shines in one pure channel: 'key' (red), 'warm' (green) or 'accent' (blue)."""
    col = {"key": (1, 0, 0), "warm": (0, 1, 0), "accent": (0, 0, 1)}[channel]
    d = bpy.data.lights.new(name, kind)
    d.color = col
    d.energy = power
    d.use_shadow = shadow
    if kind == "SUN":
        d.angle = 0.0
    else:
        d.shadow_soft_size = radius
    if kind == "SPOT":
        d.spot_size = math.radians(spot_deg)
        d.spot_blend = 0.0
    o = bpy.data.objects.new(name, d)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    if target is not None:
        o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


def add_camera(loc, target, lens=50.0, roll=0.0):
    cam = bpy.data.cameras.new("Cam")
    cam.lens = lens
    cam.sensor_fit = "VERTICAL"
    cam.sensor_height = 24.0
    cam.clip_start = 0.05
    cam.clip_end = 2000.0
    o = bpy.data.objects.new("Cam", cam)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    o.rotation_euler.rotate_axis("Z", math.radians(roll))
    bpy.context.scene.camera = o
    return o


def render_to(path, width, height):
    sc = bpy.context.scene
    sc.render.resolution_x = int(width)
    sc.render.resolution_y = int(height)
    sc.render.resolution_percentage = 100
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


# ---------------------------------------------------------------------------
# Print finish (done on the rendered picture with Pillow / numpy)
# ---------------------------------------------------------------------------
def _np(img):
    return np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0


def _img(arr):
    from PIL import Image
    return Image.fromarray((np.clip(arr, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGB")


def glow(arr, threshold=0.80, radius=18, strength=0.35, tint=(1.0, 0.7, 0.4)):
    """Soft halo round the few brightest warm shapes (flames, lamp glass)."""
    from PIL import ImageFilter
    lum = arr @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    warm = np.clip((arr[..., 0] - arr[..., 2]) * 2.5, 0, 1)
    mask = np.clip((lum - threshold) / max(1e-3, 1 - threshold), 0, 1) * warm
    halo = _np(_img(np.repeat(mask[..., None], 3, axis=2)).filter(ImageFilter.GaussianBlur(radius)))
    return arr + halo * np.array(tint, dtype=np.float32) * strength


def noir_grade(arr, shadow_detail=0.80, bloom_threshold=0.64, bloom_radius=1.0, bloom_strength=0.34, tint=(0.80, 0.94, 1.0)):
    """The game's own post-process grade (assets/shaders/antarctic_noir.gdshader, PR #126), in numpy,
    so key art and screenshots sit side by side: a shadow toe that opens the darks without lifting
    solid ink, a bright-passed two-ring glow screened over the picture, and a soft highlight shoulder.
    Parameter names and defaults follow the shader's uniforms; bloom_radius 1.0 is about 1% of the height."""
    from PIL import ImageFilter
    h = arr.shape[0]
    lum = arr @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    # toe: most lift a little above black, none at black itself
    toe = (shadow_detail * 0.55) * lum * np.clip(1.0 - lum / 0.45, 0, 1) ** 2
    arr = arr * (1.0 + (toe / np.maximum(lum, 1e-4))[..., None])
    # two-ring glow from everything above the bright-pass threshold
    lum = arr @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    bright = np.clip((lum - bloom_threshold) / max(1e-3, 1.0 - bloom_threshold), 0, 1)[..., None] * arr
    r = max(1.0, h * 0.010 * bloom_radius)
    near = _np(_img(np.clip(bright, 0, 1)).filter(ImageFilter.GaussianBlur(r)))
    far = _np(_img(np.clip(bright, 0, 1)).filter(ImageFilter.GaussianBlur(r * 2.6)))
    halo = np.clip((near * 0.6 + far * 0.4) * np.array(tint, dtype=np.float32) * bloom_strength, 0, 1)
    arr = 1.0 - (1.0 - np.clip(arr, 0, 1)) * (1.0 - halo)
    # shoulder: roll the top of the range off instead of clipping it
    knee = 0.86
    over = np.maximum(arr - knee, 0.0)
    return np.minimum(arr, knee) + (1.0 - knee) * (1.0 - np.exp(-over / 0.10))


def snow_flecks(arr, seed, count, x_range=(0.0, 1.0), length=0.012, slant=-0.55, alpha=0.85, mask=None):
    """Wind-driven snow drawn as short slanted white dashes. x_range in 0..1 of the width."""
    from PIL import Image, ImageDraw
    h, w = arr.shape[:2]
    rng = np.random.default_rng(seed)
    layer = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(layer)
    for _ in range(count):
        x = rng.uniform(x_range[0], x_range[1]) * w
        y = rng.uniform(0, 1) * h
        near = rng.random() ** 2.2
        ln = h * length * (0.5 + near * 1.6)
        wd = max(1, int(round(h * 0.0016 * (0.6 + near * 2.2))))
        d.line([(x, y), (x + ln * slant, y + ln)], fill=int(255 * (0.55 + 0.45 * near)), width=wd)
    a = np.asarray(layer, dtype=np.float32)[..., None] / 255.0 * alpha
    if mask is not None:
        a = a * mask[..., None]
    snow = np.array([0.86, 0.90, 0.90], dtype=np.float32)
    return arr * (1 - a) + snow * a


def fade_left(arr, start, end, ink=INK):
    """Fade to ink toward the left: fully black left of `start`, untouched right of `end` (0..1)."""
    h, w = arr.shape[:2]
    x = np.linspace(0, 1, w, dtype=np.float32)
    t = np.clip((x - start) / max(1e-6, end - start), 0, 1)
    t = t * t * (3 - 2 * t)
    return arr * t[None, :, None] + np.array(ink, dtype=np.float32) * (1 - t[None, :, None])


def fade_top(arr, start, end, ink=INK, amount=1.0):
    h, w = arr.shape[:2]
    y = np.linspace(0, 1, h, dtype=np.float32)
    t = np.clip((y - start) / max(1e-6, end - start), 0, 1)
    t = 1 - (1 - t * t * (3 - 2 * t)) * amount
    return arr * t[:, None, None] + np.array(ink, dtype=np.float32) * (1 - t[:, None, None])


def paper_grain(arr, seed, strength=0.035):
    """Subtle 1931 pulp-print paper: fine speckle plus soft fibre mottling. Deterministic."""
    from PIL import Image, ImageFilter
    h, w = arr.shape[:2]
    rng = np.random.default_rng(seed)
    fine = rng.normal(0.0, 1.0, (h, w)).astype(np.float32)
    coarse = rng.normal(0.0, 1.0, (max(2, h // 6), max(2, w // 6))).astype(np.float32)
    coarse = np.asarray(Image.fromarray(coarse, "F").resize((w, h), Image.BICUBIC))
    n = fine * 0.8 + coarse * 0.4
    lum = arr @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    # ink solids stay solid; grain shows mostly in the printed mid and light tones
    amt = strength * (0.25 + 0.75 * np.clip(lum * 2.2, 0, 1))
    return arr + (n * amt)[..., None]


def floor_ink(arr, ink=INK):
    """Nothing prints darker than the ink colour (keeps the blacks at #080A0D, not #000000)."""
    return np.maximum(arr, np.array(ink, dtype=np.float32)[None, None, :] * 0.999)


def downsample(arr, size):
    from PIL import Image
    return _np(_img(arr).resize(size, Image.LANCZOS))


def load(path):
    from PIL import Image
    return _np(Image.open(path))


def save(arr, path):
    _img(arr).save(path, optimize=True)


# ---------------------------------------------------------------------------
# Title lettering
# ---------------------------------------------------------------------------
def font(paths, size):
    from PIL import ImageFont
    for p in paths:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    raise RuntimeError("No title font found - edit FONT_BOLD / FONT_ITALIC in storefront_kit.py")


def font_name(paths=None):
    for p in (paths or FONT_BOLD):
        if os.path.exists(p):
            return os.path.basename(p)
    return "none"


class Titler:
    """Draws letterpress title lines on a finished picture (PIL image), at final size."""

    def __init__(self, arr):
        from PIL import ImageDraw
        self.img = _img(arr)
        self.d = ImageDraw.Draw(self.img)

    def width(self, text, fnt, tracking=0.0):
        return sum(self.d.textlength(ch, font=fnt) for ch in text) + tracking * (len(text) - 1)

    def text(self, xy, text, fnt, fill=BONE, stroke=2, tracking=0.0, anchor="l"):
        """Baseline-anchored text with letter spacing and an ink stroke. anchor: l / m / r."""
        x, y = xy
        w = self.width(text, fnt, tracking)
        if anchor == "m":
            x -= w / 2.0
        elif anchor == "r":
            x -= w
        # stroke pass first for the whole line, so one letter's stroke never covers its neighbour
        for with_fill in (False, True):
            cx = x
            for ch in text:
                if with_fill:
                    self.d.text((cx, y), ch, font=fnt, fill=fill, anchor="ls")
                elif stroke > 0:
                    self.d.text((cx, y), ch, font=fnt, fill=INK_255, anchor="ls", stroke_width=stroke, stroke_fill=INK_255)
                cx += self.d.textlength(ch, font=fnt) + tracking
        return w

    def rule(self, x0, x1, y, color=AMBER, weight=1):
        self.d.line([(x0, y), (x1, y)], fill=color, width=weight)

    def array(self):
        return _np(self.img)
