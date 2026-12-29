"""
Mesh-building kit for the script-generated Blender assets of Notes from the Northwing.

Every builder speaks GAME space (the way the Godot scene sees things):
    x = right along the hallway,  y = up,  z = toward the camera.
The kit converts to Blender space (z up, -y toward the viewer) so that the
exported .glb needs no rotation or rescale in Godot: one unit is one metre.

Parts are gathered into named groups. Each group becomes one mesh (several
materials) that hangs from an empty "pivot" node, so Godot can animate joints
by turning the node named after the group (Rig_Head, Rig_ArmFront, ...).
"""

import math
import os
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

TEX_DIR = os.path.join(tempfile.gettempdir(), "northwing_kit_tex")
os.makedirs(TEX_DIR, exist_ok=True)


# ---------------------------------------------------------------------------
# Space conversion
# ---------------------------------------------------------------------------
def G(x, y, z):
    """Game-space point -> Blender-space vector."""
    return Vector((x, -z, y))


def _rot_matrix(rot_deg):
    """Game-space Euler degrees (about game x, y, z; applied z, then x, then y) -> Blender 3x3."""
    rx, ry, rz = (math.radians(a) for a in rot_deg)
    m_x = Matrix.Rotation(rx, 3, Vector((1, 0, 0)))
    m_y = Matrix.Rotation(ry, 3, Vector((0, 0, 1)))
    m_z = Matrix.Rotation(rz, 3, Vector((0, -1, 0)))
    return m_y @ m_x @ m_z


def srgb(r, g, b, a=1.0):
    """sRGB colour (as seen on screen) -> linear RGBA for Blender materials."""
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(r), lin(g), lin(b), a)


# ---------------------------------------------------------------------------
# Procedural textures (numpy -> PNG -> packed into the .glb)
# ---------------------------------------------------------------------------
def _save_image(name, rgb, non_color=False):
    """rgb: float array (h, w, 3) in 0..1, sRGB for colour maps. Returns a bpy image."""
    h, w, _ = rgb.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb, 0.0, 1.0)
    img = bpy.data.images.new(name, w, h, alpha=False)
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    # 8-bit images keep the values exactly as given, so the PNG matches rgb
    img.pixels.foreach_set(rgba.ravel())
    path = os.path.join(TEX_DIR, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    out = bpy.data.images.load(path)
    out.name = name
    if non_color:
        out.colorspace_settings.name = "Non-Color"
    out.pack()
    return out


def _tile_noise(size, cells, seed):
    """Smooth tileable value noise, 0..1."""
    rng = np.random.default_rng(seed)
    grid = rng.random((cells, cells))
    idx = np.arange(size) * cells / size
    i0 = np.floor(idx).astype(int) % cells
    i1 = (i0 + 1) % cells
    f = idx - np.floor(idx)
    f = f * f * (3 - 2 * f)
    rows = grid[i0][:, i0] * (1 - f)[None, :] + grid[i0][:, i1] * f[None, :]
    rows2 = grid[i1][:, i0] * (1 - f)[None, :] + grid[i1][:, i1] * f[None, :]
    return rows * (1 - f)[:, None] + rows2 * f[:, None]


def _fbm(size, seed, octaves=4, base=4):
    out = np.zeros((size, size))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        out += _tile_noise(size, base * (2 ** o), seed + o * 17) * amp
        tot += amp
        amp *= 0.5
    return out / tot


def _normal_from_height(height, strength=2.0):
    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    nx, ny, nz = -dx * strength, -dy * strength, np.ones_like(height)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5], axis=-1)


def _tint(height, dark, light):
    d = np.array(dark)[None, None, :]
    l = np.array(light)[None, None, :]
    return d + (l - d) * height[..., None]


def tex_wood(name, dark, light, size=256, seed=3, grain=38.0):
    """Straight-grained hardwood with soft figure. Grain runs along V."""
    u = np.linspace(0, 1, size, endpoint=False)[None, :]
    warp = _fbm(size, seed, 3, 2)
    rings = np.sin((u * grain + warp * 5.5) * math.tau / 2.0) * 0.5 + 0.5
    fine = _fbm(size, seed + 5, 4, 16)
    streak = _tile_noise(size, 64, seed + 9)[:, :1].T.repeat(size, axis=0)
    h = np.clip(rings * 0.55 + fine * 0.25 + streak * 0.20, 0, 1)
    return _save_image(name, _tint(h, dark, light)), _save_image(name + "_n", _normal_from_height(h, 1.2), True)


def tex_tweed(name, dark, light, size=256, seed=11):
    """Herringbone tweed weave with clean, broad woven bands (scales cleanly to 512 px without fine noise)."""
    yy, xx = np.mgrid[0:size, 0:size]
    band_w = max(16, size // 16)
    period = max(8, size // 32)
    band = (xx // band_w) % 2
    diag = np.where(band == 0, (xx + yy) % period, (xx - yy) % period)
    # Soft anti-aliased chevron edge so 512 px reads as crisp woven cloth rather than noisy shimmer
    t = diag / float(period)
    weave = np.clip(np.sin(t * math.tau) * 0.5 + 0.5, 0.0, 1.0)
    slub = _tile_noise(size, 24, seed + 5)
    soft = _fbm(size, seed, 3, 4)
    h = np.clip(weave * 0.42 + soft * 0.44 + slub * 0.14, 0, 1)
    return _save_image(name, _tint(h, dark, light)), _save_image(name + "_n", _normal_from_height(weave * 0.55 + soft * 0.45, 1.25), True)


def tex_cloth(name, dark, light, size=128, seed=21, threads=32):
    """Plain woven cloth with broad tonal folds and clean low-frequency grain."""
    yy, xx = np.mgrid[0:size, 0:size]
    weave = (np.sin(xx * math.tau * threads / size) * np.sin(yy * math.tau * threads / size)) * 0.5 + 0.5
    broad = _fbm(size, seed, 3, 4)
    panel = _tile_noise(size, 12, seed + 7)
    h = np.clip(weave * 0.22 + broad * 0.58 + panel * 0.20, 0, 1)
    return _save_image(name, _tint(h, dark, light)), _save_image(name + "_n", _normal_from_height(weave * 0.45 + broad * 0.55, 0.75), True)


def tex_leather(name, dark, light, size=256, seed=31):
    """Creased grain leather."""
    cells = _fbm(size, seed, 2, 24)
    crease = np.abs(_fbm(size, seed + 3, 4, 6) - 0.5) * 2.0
    h = np.clip(cells * 0.5 + crease * 0.5, 0, 1)
    return _save_image(name, _tint(h, dark, light)), _save_image(name + "_n", _normal_from_height(h, 2.2), True)


def tex_hair(name, dark, light, size=128, seed=61):
    """Combed hair: fine strands running one way, with a soft sheen band across them."""
    strands = np.tile(_fbm(size, seed, 4, 32)[0:1, :], (size, 1))
    fine = np.tile(np.random.default_rng(seed).random((1, size)), (size, 1))
    soft = _fbm(size, seed + 5, 2, 4)
    h = np.clip(strands * 0.55 + fine * 0.25 + soft * 0.20, 0, 1)
    return _save_image(name, _tint(h, dark, light)), _save_image(name + "_n", _normal_from_height(strands * 0.6 + fine * 0.4, 1.4), True)


def tex_stone(name, dark, light, size=256, seed=41):
    """Dressed limestone / granite with soft mottling and pits."""
    mott = _fbm(size, seed, 5, 4)
    pits = (_tile_noise(size, 96, seed + 7) > 0.86).astype(float)
    h = np.clip(mott * 0.9 - pits * 0.25 + 0.08, 0, 1)
    return _save_image(name, _tint(h, dark, light)), _save_image(name + "_n", _normal_from_height(h, 2.6), True)


def tex_brick(name, brick_dark, brick_light, mortar, size=256, seed=51, rows=8, cols=4):
    yy, xx = np.mgrid[0:size, 0:size]
    rh, cw = size / rows, size / cols
    row = (yy // rh).astype(int)
    xs = (xx + (row % 2) * cw * 0.5) % size
    col = (xs // cw).astype(int)
    in_y = (yy % rh) / rh
    in_x = (xs % cw) / cw
    is_mortar = (in_y < 0.10) | (in_x < 0.05)
    rng = np.random.default_rng(seed)
    shade = rng.random((rows, cols + 1))[row % rows, col % (cols + 1)]
    grit = _fbm(size, seed, 4, 16)
    h = np.clip(shade * 0.6 + grit * 0.4, 0, 1)
    rgb = _tint(h, brick_dark, brick_light)
    rgb[is_mortar] = np.array(mortar) * (0.85 + grit[is_mortar][:, None] * 0.3)
    height = np.where(is_mortar, 0.0, 0.7 + grit * 0.3)
    return _save_image(name, rgb), _save_image(name + "_n", _normal_from_height(height, 2.4), True)


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------
_MATS = {}


def mat(name, color=(0.5, 0.5, 0.5), rough=0.8, metal=0.0, emission=None, em_strength=0.0, tex=None, normal_strength=0.6, alpha=1.0):
    """Create (or fetch) a Principled material. color is sRGB as seen on screen.
    tex: (albedo_image, normal_image) from a tex_* helper; the colour then comes from the image."""
    if name in _MATS:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = srgb(*color)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emission and em_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = srgb(*emission)
        bsdf.inputs["Emission Strength"].default_value = em_strength
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = "BLEND" if hasattr(m, "blend_method") else m.blend_method
    if tex:
        albedo, normal = tex
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = albedo
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
        if normal is not None:
            nn = nt.nodes.new("ShaderNodeTexImage")
            nn.image = normal
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = normal_strength
            nt.links.new(nn.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    _MATS[name] = m
    return m


# ---------------------------------------------------------------------------
# Scene / groups
# ---------------------------------------------------------------------------
class Kit:
    def __init__(self):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        _MATS.clear()
        self.groups = {}      # name -> list of mesh objects
        self.pivots = {}      # name -> (game position, parent name or None)
        self.order = []
        self.current = None
        self.uv_scale = 1.0   # texture repeats per metre for box-projected UVs
        self.group("Body")

    # -- groups / joints ----------------------------------------------------
    def group(self, name, pivot=(0.0, 0.0, 0.0), parent=None):
        """Start (or return to) a group. pivot is the joint position in game space."""
        if name not in self.groups:
            self.groups[name] = []
            self.pivots[name] = (pivot, parent)
            self.order.append(name)
        self.current = name
        return name

    def _register(self, obj, material, smooth_angle, uv):
        if material is not None:
            obj.data.materials.append(material)
        me = obj.data
        if smooth_angle is None:
            for p in me.polygons:
                p.use_smooth = False
        else:
            for p in me.polygons:
                p.use_smooth = True
            if hasattr(me, "set_sharp_from_angle"):
                me.set_sharp_from_angle(angle=math.radians(smooth_angle))
            else:
                me.use_auto_smooth = True
                me.auto_smooth_angle = math.radians(smooth_angle)
        if uv:
            self._box_uv(obj)
        self.groups[self.current].append(obj)
        return obj

    def _new_obj(self, name, bm):
        me = bpy.data.meshes.new(name)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        return obj

    def _box_uv(self, obj):
        """World-scaled box projection: textures tile evenly with no stretching on any face."""
        me = obj.data
        uvl = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
        s = self.uv_scale
        for poly in me.polygons:
            n = poly.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            for li in poly.loop_indices:
                co = me.vertices[me.loops[li].vertex_index].co
                if ax == 0:
                    uv = (co.y * s, co.z * s)
                elif ax == 1:
                    uv = (co.x * s, co.z * s)
                else:
                    uv = (co.x * s, co.y * s)
                uvl.data[li].uv = uv

    def _place(self, bm, pos, rot):
        m = Matrix.Translation(G(*pos)) @ _rot_matrix(rot).to_4x4()
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)

    # -- primitives (all sizes / positions in game space) --------------------
    def box(self, size, pos, material, bevel=0.012, rot=(0, 0, 0), name="Box", segs=2, smooth=50.0):
        """Beveled box. size = (x width, y height, z depth)."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector((size[0], size[2], size[1])), verts=bm.verts)
        b = min(bevel, min(size) * 0.45)
        if b > 0.0005:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=segs, profile=0.5, affect="EDGES")
        self._place(bm, pos, rot)
        obj = self._new_obj(name, bm)
        return self._weighted(self._register(obj, material, smooth, True))

    def cyl(self, r_bot, r_top, h, pos, material, segs=20, rot=(0, 0, 0), name="Cyl", bevel=0.0, smooth=40.0):
        """Cylinder / cone standing along game y, centred on pos."""
        prof = [(0.0, -h * 0.5), (r_bot, -h * 0.5), (r_top, h * 0.5), (0.0, h * 0.5)]
        if bevel > 0.0:
            prof = [(0.0, -h * 0.5), (r_bot - bevel, -h * 0.5), (r_bot, -h * 0.5 + bevel),
                    (r_top, h * 0.5 - bevel), (r_top - bevel, h * 0.5), (0.0, h * 0.5)]
        return self.lathe(prof, pos, material, segs=segs, rot=rot, name=name, smooth=smooth)

    def lathe(self, profile, pos, material, segs=24, rot=(0, 0, 0), name="Lathe", smooth=40.0, arc=360.0):
        """Revolve a profile [(radius, y), ...] about the game y axis. Radius 0 points close the ends."""
        bm = bmesh.new()
        full = arc >= 359.9
        steps = segs if full else segs + 1
        rings = []
        for (r, y) in profile:
            if r <= 1e-6:
                rings.append([bm.verts.new(Vector((0.0, 0.0, y)))])
            else:
                ring = []
                for i in range(steps):
                    a = math.radians(arc) * i / segs
                    ring.append(bm.verts.new(Vector((math.cos(a) * r, math.sin(a) * r, y))))
                rings.append(ring)
        for k in range(len(rings) - 1):
            a, b = rings[k], rings[k + 1]
            n = steps if full else steps - 1
            for i in range(n):
                j = (i + 1) % steps
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    bm.faces.new((a[0], b[j], b[i]))
                elif len(b) == 1:
                    bm.faces.new((a[i], a[j], b[0]))
                else:
                    bm.faces.new((a[i], a[j], b[j], b[i]))
        self._place(bm, pos, rot)
        obj = self._new_obj(name, bm)
        return self._register(obj, material, smooth, True)

    def sphere(self, radius, pos, material, scale=(1, 1, 1), segs=20, rings=12, rot=(0, 0, 0), name="Sphere", deform=None, polar_uv=False):
        """UV sphere. scale is (x, y, z) in game space. deform(v) may move each local vertex (Blender space)."""
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
        bmesh.ops.scale(bm, vec=Vector((scale[0], scale[2], scale[1])), verts=bm.verts)
        if deform:
            for v in bm.verts:
                v.co = deform(v.co.copy())
        uv_layer = None
        if polar_uv:
            # equirectangular UVs (u around the axis, v pole to pole) for map / dial textures
            uv_layer = bm.loops.layers.uv.new("UVMap")
            for f in bm.faces:
                us = []
                for lp in f.loops:
                    c = lp.vert.co
                    r = max(1e-6, math.sqrt(c.x * c.x + c.y * c.y + c.z * c.z))
                    us.append((math.atan2(c.y, c.x) / math.tau + 0.5, math.acos(max(-1.0, min(1.0, c.z / r))) / math.pi))
                wrap = max(u for u, _ in us) - min(u for u, _ in us) > 0.5
                for lp, (u, v) in zip(f.loops, us):
                    lp[uv_layer].uv = (u + 1.0 if (wrap and u < 0.5) else u, 1.0 - v)
        self._place(bm, pos, rot)
        obj = self._new_obj(name, bm)
        return self._register(obj, material, 80.0, not polar_uv)

    def torus(self, major, minor, pos, material, rot=(0, 0, 0), segs=28, tube=10, name="Torus", arc=360.0):
        """Ring lying flat in the game x-z plane (axis = game y) before rot."""
        prof = []
        bm = bmesh.new()
        full = arc >= 359.9
        steps = segs if full else segs + 1
        rings = []
        for i in range(steps):
            a = math.radians(arc) * i / segs
            ring = []
            for j in range(tube):
                b = math.tau * j / tube
                r = major + math.cos(b) * minor
                ring.append(bm.verts.new(Vector((math.cos(a) * r, math.sin(a) * r, math.sin(b) * minor))))
            rings.append(ring)
        n = steps if full else steps - 1
        for i in range(n):
            a, b = rings[i], rings[(i + 1) % steps]
            for j in range(tube):
                k = (j + 1) % tube
                bm.faces.new((a[j], b[j], b[k], a[k]))
        self._place(bm, pos, rot)
        obj = self._new_obj(name, bm)
        return self._register(obj, material, 80.0, True)

    def loft(self, rings, material, name="Loft", cap_start=True, cap_end=True, smooth=60.0, subdiv=0, closed=True):
        """Skin a list of rings (each a list of game-space points, same count)."""
        bm = bmesh.new()
        vr = [[bm.verts.new(G(*p)) for p in ring] for ring in rings]
        n = len(vr[0])
        for k in range(len(vr) - 1):
            a, b = vr[k], vr[k + 1]
            for i in range(n if closed else n - 1):
                j = (i + 1) % n
                bm.faces.new((a[i], a[j], b[j], b[i]))
        if cap_start and n >= 3:
            bm.faces.new(list(reversed(vr[0])))
        if cap_end and n >= 3:
            bm.faces.new(vr[-1])
        if subdiv > 0:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=subdiv, use_grid_fill=True, smooth=1.0)
        obj = self._new_obj(name, bm)
        return self._register(obj, material, smooth, True)

    def extrude(self, outline, depth, pos, material, bevel=0.008, rot=(0, 0, 0), name="Extrude", smooth=50.0):
        """Flat shape drawn in the game x-y plane [(x, y), ...], given thickness `depth` along game z."""
        bm = bmesh.new()
        front = [bm.verts.new(Vector((x, -depth * 0.5, y))) for (x, y) in outline]
        back = [bm.verts.new(Vector((x, depth * 0.5, y))) for (x, y) in outline]
        n = len(outline)
        bm.faces.new(front)
        bm.faces.new(list(reversed(back)))
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((front[i], back[i], back[j], front[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel > 0.0005:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, profile=0.5, affect="EDGES")
        self._place(bm, pos, rot)
        obj = self._new_obj(name, bm)
        return self._weighted(self._register(obj, material, smooth, True))

    def tube(self, path, radius, material, segs=8, name="Tube", closed=False, radii=None):
        """Round tube swept along a list of game-space points (wrought iron, piping, lamp arms)."""
        pts = [G(*p) for p in path]
        bm = bmesh.new()
        rings = []
        up_hint = Vector((0, 0, 1))
        n = len(pts)
        for i, p in enumerate(pts):
            if closed:
                t = (pts[(i + 1) % n] - pts[i - 1]).normalized()
            else:
                t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
            side = t.cross(up_hint)
            if side.length < 1e-4:
                side = t.cross(Vector((1, 0, 0)))
            side.normalize()
            up = side.cross(t).normalized()
            r = radii[i] if radii else radius
            rings.append([bm.verts.new(p + (side * math.cos(math.tau * j / segs) + up * math.sin(math.tau * j / segs)) * r) for j in range(segs)])
        cnt = n if closed else n - 1
        for i in range(cnt):
            a, b = rings[i], rings[(i + 1) % n]
            for j in range(segs):
                k = (j + 1) % segs
                bm.faces.new((a[j], b[j], b[k], a[k]))
        if not closed:
            bm.faces.new(list(reversed(rings[0])))
            bm.faces.new(rings[-1])
        obj = self._new_obj(name, bm)
        return self._register(obj, material, 80.0, True)

    def _weighted(self, obj):
        """Keep big flat faces flat while beveled edges catch a soft highlight."""
        mod = obj.modifiers.new("WN", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
        mod.weight = 100
        bpy.context.view_layer.objects.active = obj
        with bpy.context.temp_override(object=obj, active_object=obj, selected_objects=[obj]):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        return obj

    def subsurf(self, obj, levels=1):
        mod = obj.modifiers.new("SS", "SUBSURF")
        mod.levels = levels
        with bpy.context.temp_override(object=obj, active_object=obj, selected_objects=[obj]):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        for p in obj.data.polygons:
            p.use_smooth = True
        self._box_uv(obj)
        return obj

    # -- finish ---------------------------------------------------------------
    def finish(self, out_path):
        """Join each group into one mesh under its pivot empty, then export the .glb."""
        empties = {}
        for name in self.order:
            pivot, parent = self.pivots[name]
            e = bpy.data.objects.new(name, None)
            e.location = G(*pivot)
            bpy.context.scene.collection.objects.link(e)
            empties[name] = e
        bpy.context.view_layer.update()
        for name in self.order:
            _pivot, parent = self.pivots[name]
            if parent:
                e = empties[name]
                world = e.matrix_world.copy()
                e.parent = empties[parent]
                e.matrix_world = world
        bpy.context.view_layer.update()
        tris = 0
        for name in self.order:
            objs = self.groups[name]
            if not objs:
                continue
            for o in bpy.context.scene.objects:
                o.select_set(False)
            for o in objs:
                o.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            if len(objs) > 1:
                with bpy.context.temp_override(active_object=objs[0], object=objs[0], selected_objects=objs, selected_editable_objects=objs):
                    bpy.ops.object.join()
            merged = objs[0]
            merged.name = name + "_Mesh"
            merged.data.name = name + "_Mesh"
            world = merged.matrix_world.copy()
            merged.parent = empties[name]
            merged.matrix_world = world
            merged.data.calc_loop_triangles()
            tris += len(merged.data.loop_triangles)
        bpy.context.view_layer.update()
        bpy.ops.export_scene.gltf(
            filepath=out_path,
            export_format="GLB",
            export_yup=True,
            export_apply=True,
            export_materials="EXPORT",
            export_cameras=False,
            export_lights=False,
            export_draco_mesh_compression_enable=False,
        )
        kb = os.path.getsize(out_path) / 1024.0
        print(f"[OK] generated -> {os.path.basename(out_path):34s} ({kb:7.1f} KB, {tris} tris, {len(self.order)} nodes)")
        return tris


# ---------------------------------------------------------------------------
# Ring helpers for sculpted lofts
# ---------------------------------------------------------------------------
def ellipse(cx, cy, cz, rx, rz, sides=12, front=0.0, back=0.0, squash=1.0):
    """Horizontal ellipse (game x-z plane) at height cy.
    front / back bulge the +x / -x half (chest, belly, seat); squash < 1 squares the shape off."""
    pts = []
    for i in range(sides):
        a = math.tau * i / sides
        ca, sa = math.cos(a), math.sin(a)
        if squash != 1.0:
            ca = math.copysign(abs(ca) ** squash, ca)
            sa = math.copysign(abs(sa) ** squash, sa)
        x = ca * rx
        if ca > 0:
            x += ca * ca * front
        else:
            x -= ca * ca * back
        pts.append((cx + x, cy, cz + sa * rz))
    return pts


def limb_rings(points, sides=10):
    """Rings along a limb. points: [(x, y, z, radius_x, radius_z), ...] from top to bottom."""
    return [ellipse(x, y, z, rx, rz, sides) for (x, y, z, rx, rz) in points]


# ---------------------------------------------------------------------------
# Outline helpers for extruded architecture
# ---------------------------------------------------------------------------
def gothic_arch(half_w, spring_y, steps=10, base_y=0.0, sharp=1.0):
    """Outline of a two-centred pointed (lancet) opening, from bottom-left round to bottom-right.
    half_w: half the opening width; spring_y: height where the curve starts;
    sharp: 1.0 = equilateral arch, larger = taller and more pointed."""
    r = 2.0 * half_w * sharp
    pts = [(-half_w, base_y), (-half_w, spring_y)]
    # left arc is centred to the right of the opening, and the other way round
    cx_l = -half_w + r
    left = []
    apex_a = math.acos((r - half_w) / r)
    for i in range(1, steps + 1):
        a = apex_a * i / steps
        left.append((cx_l - math.cos(a) * r, spring_y + math.sin(a) * r))
    pts += left
    for (x, y) in reversed(left[:-1]):
        pts.append((-x, y))
    pts += [(half_w, spring_y), (half_w, base_y)]
    return pts


def arch_band(half_w, spring_y, thickness, steps=10, base_y=0.0, sharp=1.0):
    """Closed outline of an arch-shaped frame (legs and pointed head) of given thickness."""
    inner = gothic_arch(half_w, spring_y, steps, base_y, sharp)
    outer = gothic_arch(half_w + thickness, spring_y, steps, base_y, sharp)
    return outer + list(reversed(inner))


def round_arch(half_w, spring_y, steps=10, base_y=0.0):
    """Outline of a round-headed opening."""
    pts = [(-half_w, base_y)]
    for i in range(steps + 1):
        a = math.pi - math.pi * i / steps
        pts.append((math.cos(a) * half_w, spring_y + math.sin(a) * half_w))
    pts.append((half_w, base_y))
    return pts
