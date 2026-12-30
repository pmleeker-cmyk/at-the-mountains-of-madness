"""
Builds sculpted lived-in Faculty Lounge props and smaller, thicker woven wool rugs
for Detective RPG Job 2B:
  - assets/models/prop_rpg_lounge_rug_hearth.glb
  - assets/models/prop_rpg_lounge_rug_fg.glb
  - assets/models/prop_rpg_lounge_coat.glb
  - assets/models/prop_rpg_lounge_ashtray.glb
  - assets/models/prop_rpg_lounge_folded_paper.glb
  - assets/models/prop_rpg_lounge_cushion_dent.glb
  - assets/models/prop_rpg_lounge_books_crooked.glb

Run headless with Blender 5.3+:
  blender --background --python blender/build_lounge_lived_in.py
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models")


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_color, roughness=0.75, metallic=0.0, coat=0.0):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = coat
    return m


def export_glb(filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
    )
    print(f"[lounge_lived_in] Exported {filepath} ({os.path.getsize(filepath)} bytes)")


def add_box_uvs(obj, scale=1.0):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            uv_layer[li].uv = (u, v)


def build_thick_rug(name, width, depth, thickness, mat_main, mat_border, mat_fringe, out_path):
    """Sculpted woven wool rug with beveled thickness, subtle organic floor ripple, and short-end fringe.
    Lies on z=0 in Blender (y=0 in Godot)."""
    reset_scene()
    m_main = make_mat(mat_main, (0.20, 0.11, 0.085), roughness=0.94)
    m_border = make_mat(mat_border, (0.09, 0.105, 0.145), roughness=0.95)
    m_fringe = make_mat(mat_fringe, (0.44, 0.39, 0.31), roughness=0.96)

    # Main thick body with fine grid for gentle organic ripple + beveled edges
    bm = bmesh.new()
    nx, ny = 36, 24
    verts_top = []
    verts_bot = []
    for j in range(ny + 1):
        v = j / ny
        y = (v - 0.5) * depth
        row_t, row_b = [], []
        for i in range(nx + 1):
            u = i / nx
            x = (u - 0.5) * width
            # Taper thickness gently at outer edges for soft woven binding
            ex = min(u, 1.0 - u) * width
            ey = min(v, 1.0 - v) * depth
            edge_d = min(ex, ey)
            t_local = thickness * (0.35 + 0.65 * min(1.0, edge_d / 0.06))
            # Subtle organic floor settle ripple (1-2 mm)
            ripple = 0.0018 * math.sin(u * math.tau * 2.3 + 0.7) * math.cos(v * math.tau * 1.7)
            row_t.append(bm.verts.new((x, y, t_local + max(0.0, ripple))))
            row_b.append(bm.verts.new((x, y, 0.0)))
        verts_top.append(row_t)
        verts_bot.append(row_b)

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for j in range(ny):
        for i in range(nx):
            f = bm.faces.new((verts_top[j][i], verts_top[j][i + 1], verts_top[j + 1][i + 1], verts_top[j + 1][i]))
            f.smooth = True
            # Assign border material index 1 along outer 10% rim
            u_c = (i + 0.5) / nx
            v_c = (j + 0.5) / ny
            is_border = (u_c < 0.09 or u_c > 0.91 or v_c < 0.11 or v_c > 0.89)
            f.material_index = 1 if is_border else 0
            for loop in f.loops:
                co = loop.vert.co
                loop[uv_layer].uv = ((co.x / width) + 0.5, (co.y / depth) + 0.5)

    # Perimeter side walls so real thickness is visible at low camera angle
    for i in range(nx):
        for row_idx, rev in [(0, False), (ny, True)]:
            a, b, c, d = verts_bot[row_idx][i], verts_bot[row_idx][i + 1], verts_top[row_idx][i + 1], verts_top[row_idx][i]
            f = bm.faces.new((a, d, c, b) if rev else (a, b, c, d))
            f.material_index = 1
    for j in range(ny):
        for col_idx, rev in [(0, True), (nx, False)]:
            a, b, c, d = verts_bot[j][col_idx], verts_bot[j + 1][col_idx], verts_top[j + 1][col_idx], verts_top[j][col_idx]
            f = bm.faces.new((a, d, c, b) if rev else (a, b, c, d))
            f.material_index = 1

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(m_main)
    obj.data.materials.append(m_border)

    # Short-end woven fringe strands along -X and +X edges (uneven slightly organic lengths)
    rng = random.Random(42 if width > 3.0 else 99)
    bm_f = bmesh.new()
    n_fringe = int(depth / 0.048)
    for side in (-1.0, 1.0):
        x_base = side * (width * 0.5)
        for k in range(n_fringe):
            fy = -depth * 0.47 + (k + 0.5) * (depth * 0.94 / n_fringe) + rng.uniform(-0.006, 0.006)
            flen = rng.uniform(0.055, 0.085)
            fw = 0.008
            skew = rng.uniform(-0.012, 0.012)
            v0 = bm_f.verts.new((x_base, fy - fw, 0.005))
            v1 = bm_f.verts.new((x_base, fy + fw, 0.005))
            v2 = bm_f.verts.new((x_base + side * flen, fy + fw + skew, 0.002))
            v3 = bm_f.verts.new((x_base + side * flen, fy - fw + skew, 0.002))
            bm_f.faces.new((v0, v1, v2, v3) if side > 0 else (v0, v3, v2, v1))
    fmesh = bpy.data.meshes.new(name + "_FringeMesh")
    bm_f.to_mesh(fmesh)
    bm_f.free()
    fobj = bpy.data.objects.new(name + "_Fringe", fmesh)
    bpy.context.collection.objects.link(fobj)
    fobj.data.materials.append(m_fringe)

    export_glb(out_path)


def build_draped_coat(out_path):
    """Heavy dark wool 1931 overcoat draped naturally over a wingback chair arm & back corner.
    Origin at the top contact point on the chair arm so placement is exact."""
    reset_scene()
    m_wool = make_mat("LoungeCoatWool", (0.11, 0.115, 0.13), roughness=0.92)
    m_lining = make_mat("LoungeCoatLining", (0.24, 0.15, 0.11), roughness=0.68)
    m_btn = make_mat("LoungeCoatButton", (0.14, 0.10, 0.07), roughness=0.42)

    # Draped body cloth sheet sculpted with natural hanging gravity folds over the chair arm
    bm = bmesh.new()
    nu, nv = 28, 22
    grid = []
    for j in range(nv + 1):
        v = j / nv  # 0 = inner seat side, 0.42 = over arm crest, 1.0 = hanging outer side
        row = []
        for i in range(nu + 1):
            u = i / nu  # along arm length (front to back)
            # Profile wraps smoothly up over rounded arm crest and hangs down outside
            theta = (v - 0.42) * math.pi * 1.15
            if v < 0.42:
                # Inside seat side draping down softly onto cushion
                t = (0.42 - v) / 0.42
                x = -0.09 - 0.17 * t
                z = 0.02 - 0.24 * (t ** 1.35)
            else:
                # Wrapping over arm and cascading down outer side
                t = (v - 0.42) / 0.58
                if t < 0.30:
                    ang = (t / 0.30) * (math.pi * 0.5)
                    x = -0.09 + 0.18 * math.sin(ang)
                    z = 0.02 - 0.08 * (1.0 - math.cos(ang))
                else:
                    td = (t - 0.30) / 0.70
                    x = 0.09 + 0.045 * td + 0.015 * math.sin(u * math.tau * 2.5 + td * 2.0)
                    z = -0.06 - 0.46 * td
            y = (u - 0.5) * 0.58 * (1.0 - 0.18 * abs(v - 0.42))
            # Natural cloth drape pleats
            pleat = 0.016 * math.sin(u * math.tau * 3.5 + v * 1.8) * (0.3 + 0.7 * abs(v - 0.42))
            pleat += 0.008 * math.cos(u * math.tau * 6.0 - v * 2.5)
            x += pleat
            z += 0.010 * math.sin(u * math.pi)
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for j in range(nv):
        for i in range(nu):
            f = bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
            f.smooth = True
            for loop in f.loops:
                loop[uv_layer].uv = (i / nu, j / nv)

    mesh = bpy.data.meshes.new("DrapedCoatMesh")
    bm.to_mesh(mesh)
    bm.free()
    coat = bpy.data.objects.new("LoungeDrapedCoat", mesh)
    bpy.context.collection.objects.link(coat)
    coat.data.materials.append(m_wool)

    # Give cloth real wool thickness via Solidify + Subdivision
    sol = coat.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = 0.014
    sol.offset = 0.0
    sub = coat.modifiers.new("Subsurf", "SUBSURF")
    sub.levels = 1
    sub.render_levels = 1

    # Draped sleeve falling slightly forward off the front of the arm
    curve_data = bpy.data.curves.new("SleeveCurve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = 0.062
    curve_data.bevel_resolution = 5
    curve_data.fill_mode = "FULL"
    sp = curve_data.splines.new("BEZIER")
    pts = [
        (0.02, 0.14, 0.025, 0.95),
        (0.11, 0.24, -0.06, 0.92),
        (0.14, 0.27, -0.24, 0.85),
        (0.12, 0.23, -0.44, 0.78),
    ]
    sp.bezier_points.add(len(pts) - 1)
    for idx, (px, py, pz, rad) in enumerate(pts):
        bp = sp.bezier_points[idx]
        bp.co = (px, py, pz)
        bp.radius = rad
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
    sleeve = bpy.data.objects.new("LoungeCoatSleeve", curve_data)
    bpy.context.collection.objects.link(sleeve)
    bpy.context.view_layer.objects.active = sleeve
    sleeve.select_set(True)
    bpy.ops.object.convert(target="MESH")
    sleeve = bpy.context.active_object
    sleeve.scale = (0.72, 1.0, 1.0)  # flattened natural cloth sleeve
    sleeve.data.materials.append(m_wool)
    for p in sleeve.data.polygons:
        p.use_smooth = True
    add_box_uvs(sleeve, 2.0)

    # Folded lapel & collar resting across the top of the arm
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.03, -0.14, 0.035))
    collar = bpy.context.active_object
    collar.name = "LoungeCoatCollar"
    collar.scale = (0.16, 0.22, 0.032)
    collar.rotation_euler = (0.15, 0.22, -0.35)
    csub = collar.modifiers.new("Sub", "SUBSURF")
    csub.levels = 2
    collar.data.materials.append(m_lining)
    for p in collar.data.polygons:
        p.use_smooth = True

    # Two dark horn coat buttons visible on the hanging front
    for bi, (bx, by, bz) in enumerate([(0.125, -0.05, -0.16), (0.135, -0.04, -0.27)]):
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.013, depth=0.006, location=(bx, by, bz), rotation=(0.0, 1.48, 0.1))
        btn = bpy.context.active_object
        btn.name = f"CoatButton_{bi}"
        btn.data.materials.append(m_btn)

    export_glb(out_path)


def build_ashtray(out_path):
    """Heavy 1931 octagonal club brass & dark amber-glass ashtray with rested pipe."""
    reset_scene()
    m_brass = make_mat("LoungeAshtrayBrass", (0.58, 0.44, 0.20), roughness=0.34, metallic=0.88)
    m_ash = make_mat("LoungeAshtrayAsh", (0.28, 0.27, 0.26), roughness=0.95)
    m_briar = make_mat("LoungePipeWood", (0.22, 0.10, 0.05), roughness=0.38, coat=0.3)
    m_stem = make_mat("LoungePipeStem", (0.04, 0.04, 0.045), roughness=0.28)

    # Octagonal heavy brass bowl
    bm = bmesh.new()
    segs = 8
    r_out = 0.072
    r_in = 0.052
    h = 0.026
    rings = [
        (r_out * 0.92, 0.0),
        (r_out, 0.006),
        (r_out * 0.97, h),
        (r_in, h),
        (r_in * 0.88, 0.007),
    ]
    ring_verts = []
    for rad, zz in rings:
        rv = []
        for k in range(segs):
            a = k * math.tau / segs + math.pi / 8
            # Subtle cigar rest notch on alternating rim edges
            z_off = -0.005 if (zz == h and k % 2 == 0) else 0.0
            rv.append(bm.verts.new((math.cos(a) * rad, math.sin(a) * rad, zz + z_off)))
        ring_verts.append(rv)
    for ri in range(len(ring_verts) - 1):
        for k in range(segs):
            kn = (k + 1) % segs
            bm.faces.new((ring_verts[ri][k], ring_verts[ri][kn], ring_verts[ri + 1][kn], ring_verts[ri + 1][k]))
    bm.faces.new(list(reversed(ring_verts[0])))
    bm.faces.new(ring_verts[-1])
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.0025, segments=2, affect="EDGES")
    mesh = bpy.data.meshes.new("AshtrayMesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("LoungeAshtray", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(m_brass)
    for p in obj.data.polygons:
        p.use_smooth = True
    add_box_uvs(obj, 6.0)

    # Small pile of cold gray ash in bowl
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=0.026, location=(0.005, -0.004, 0.008))
    ash = bpy.context.active_object
    ash.name = "AshtrayAsh"
    ash.scale = (1.1, 0.85, 0.22)
    ash.data.materials.append(m_ash)

    # Briar tobacco pipe resting diagonally across the ashtray rim
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.014, depth=0.036, location=(0.012, -0.010, 0.026), rotation=(0.15, 0.12, 0.0))
    bowl = bpy.context.active_object
    bowl.name = "PipeBowl"
    bowl.data.materials.append(m_briar)
    for p in bowl.data.polygons:
        p.use_smooth = True

    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.005, depth=0.105, location=(-0.032, 0.018, 0.026), rotation=(0.0, 1.52, -0.58))
    stem = bpy.context.active_object
    stem.name = "PipeStem"
    stem.data.materials.append(m_stem)
    for p in stem.data.polygons:
        p.use_smooth = True

    export_glb(out_path)


def build_folded_paper(out_path):
    """Softly creased, folded 1931 newspaper with curved pages and ZERO readable text."""
    reset_scene()
    m_paper = make_mat("LoungeFoldedPaper", (0.76, 0.71, 0.61), roughness=0.90)
    m_print = make_mat("LoungeFoldedPrint", (0.48, 0.45, 0.40), roughness=0.92)

    bm = bmesh.new()
    nx, ny = 18, 12
    w, d = 0.34, 0.25
    # Create 3 softly stacked curved sheets (folded broadsheet look)
    for layer in range(3):
        z0 = layer * 0.0055
        grid = []
        for j in range(ny + 1):
            v = j / ny
            y = (v - 0.5) * d
            row = []
            for i in range(nx + 1):
                u = i / nx
                x = (u - 0.5) * w
                # Spine fold along u=0, slight curl lift at open right edge u=1
                arch = 0.012 * math.sin(u * math.pi) * (0.4 + 0.35 * layer)
                edge_lift = 0.006 * (u ** 2.4) * (layer * 0.6)
                crease = 0.002 * math.sin(v * math.pi * 2.0 + layer)
                row.append(bm.verts.new((x + layer * 0.004, y - layer * 0.003, z0 + arch + edge_lift + crease + 0.002)))
            grid.append(row)
        uv = bm.loops.layers.uv.verify()
        for j in range(ny):
            for i in range(nx):
                f = bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
                f.smooth = True
                # Top sheet gets subtle non-text column block shading
                u_c, v_c = (i + 0.5) / nx, (j + 0.5) / ny
                if layer == 2 and (0.10 < u_c < 0.88) and ((0.14 < v_c < 0.42) or (0.54 < v_c < 0.84)) and (abs(u_c - 0.49) > 0.04):
                    f.material_index = 1
                else:
                    f.material_index = 0
                for loop in f.loops:
                    loop[uv].uv = (i / nx, j / ny)

    mesh = bpy.data.meshes.new("FoldedPaperMesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("LoungeFoldedPaper", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(m_paper)
    obj.data.materials.append(m_print)
    sol = obj.modifiers.new("Solid", "SOLIDIFY")
    sol.thickness = 0.002
    export_glb(out_path)


def build_dented_cushion(out_path):
    """Worn leather throw cushion / seat pad with a realistic lived-in depression & radial creases."""
    reset_scene()
    m_lea = make_mat("LoungeDentedLeather", (0.24, 0.11, 0.075), roughness=0.46)

    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=24, y_segments=24, size=0.28)
    # Extrude into a plump pillow shape, then sculpt a realistic sit-dent off-center!
    top_verts = list(bm.verts)
    mesh = bpy.data.meshes.new("DentedCushionMesh")
    bm.free()

    # Build closed rounded cushion via parametric pillow surface with organic dent
    bm = bmesh.new()
    nu, nv = 28, 28
    w, d, h = 0.54, 0.52, 0.135
    verts_top, verts_bot = [], []
    for j in range(nv + 1):
        v = j / nv
        y = (v - 0.5) * d
        ny_s = (v - 0.5) * 2.0
        rt, rb = [], []
        for i in range(nu + 1):
            u = i / nu
            x = (u - 0.5) * w
            nx_s = (u - 0.5) * 2.0
            # Pillow dome profile
            dome = max(0.0, 1.0 - nx_s * nx_s) * max(0.0, 1.0 - ny_s * ny_s)
            dome = dome ** 0.38
            # Off-center sit dent (someone just sat here!)
            dx = (u - 0.46) / 0.24
            dy = (v - 0.52) / 0.26
            r2 = dx * dx + dy * dy
            dent = -0.044 * math.exp(-r2 * 1.45)
            # Subtle radial leather wrinkles around the dent
            ang = math.atan2(dy, dx)
            wrinkle = 0.0045 * math.sin(ang * 5.0 + 0.6) * math.exp(-((math.sqrt(r2) - 0.75) ** 2) * 3.5)
            zt = 0.018 + (h - 0.018) * dome + dent + wrinkle
            zb = 0.004 + 0.014 * (1.0 - dome)
            rt.append(bm.verts.new((x, y, max(zb + 0.008, zt))))
            rb.append(bm.verts.new((x, y, zb)))
        verts_top.append(rt)
        verts_bot.append(rb)

    uv = bm.loops.layers.uv.new("UVMap")
    for j in range(nv):
        for i in range(nu):
            ft = bm.faces.new((verts_top[j][i], verts_top[j][i + 1], verts_top[j + 1][i + 1], verts_top[j + 1][i]))
            ft.smooth = True
            for loop in ft.loops:
                loop[uv].uv = (i / nu, j / nv)
            fb = bm.faces.new((verts_bot[j][i], verts_bot[j + 1][i], verts_bot[j + 1][i + 1], verts_bot[j][i + 1]))
            fb.smooth = True
    # Stitch rim
    for i in range(nu):
        bm.faces.new((verts_bot[0][i], verts_bot[0][i + 1], verts_top[0][i + 1], verts_top[0][i])).smooth = True
        bm.faces.new((verts_bot[nv][i + 1], verts_bot[nv][i], verts_top[nv][i], verts_top[nv][i + 1])).smooth = True
    for j in range(nv):
        bm.faces.new((verts_bot[j + 1][0], verts_bot[j][0], verts_top[j][0], verts_top[j + 1][0])).smooth = True
        bm.faces.new((verts_bot[j][nu], verts_bot[j + 1][nu], verts_top[j + 1][nu], verts_top[j][nu])).smooth = True

    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("LoungeDentedCushion", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(m_lea)
    export_glb(out_path)


def build_crooked_books(out_path):
    """Organic cluster of books out of line: uneven stack + one book cocked askew + one leaning."""
    reset_scene()
    mats = [
        make_mat("LoungeBookBurgundy", (0.28, 0.08, 0.075), roughness=0.72),
        make_mat("LoungeBookForest", (0.09, 0.17, 0.11), roughness=0.76),
        make_mat("LoungeBookNavy", (0.08, 0.11, 0.19), roughness=0.74),
        make_mat("LoungeBookOchre", (0.34, 0.24, 0.11), roughness=0.70),
    ]
    m_pages = make_mat("LoungeBookPages", (0.74, 0.68, 0.56), roughness=0.88)

    # Stacked unevenly (x, y, z_bot, w, d, h, rot_z_deg, rot_x_deg, mat_idx)
    specs = [
        (0.00, 0.00, 0.000, 0.24, 0.17, 0.036, 11.0, 0.0, 0),
        (0.015, -0.012, 0.036, 0.22, 0.16, 0.030, -19.0, 0.0, 1),
        (-0.018, 0.014, 0.066, 0.20, 0.15, 0.026, 28.0, 0.0, 2),
        # Leaning open-ish / propped volume against the side
        (0.165, 0.025, 0.052, 0.19, 0.14, 0.028, -8.0, 24.0, 3),
    ]
    for idx, (bx, by, zb, bw, bd, bh, rz, rx, mi) in enumerate(specs):
        # Cover + spine shell
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bx, by, zb + bh * 0.5))
        bk = bpy.context.active_object
        bk.name = f"CrookedBook_{idx}"
        bk.scale = (bw, bd, bh)
        bk.rotation_euler = (math.radians(rx), 0.0, math.radians(rz))
        bev = bk.modifiers.new("Bevel", "BEVEL")
        bev.width = 0.004
        bev.segments = 2
        bk.data.materials.append(mats[mi])
        add_box_uvs(bk, 3.0)

        # Slightly recessed cream page block on 3 sides
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bx + 0.004 * math.cos(math.radians(rz)), by + 0.004 * math.sin(math.radians(rz)), zb + bh * 0.5))
        pg = bpy.context.active_object
        pg.name = f"CrookedBookPages_{idx}"
        pg.scale = (bw * 0.96, bd * 0.95, bh * 0.78)
        pg.rotation_euler = (math.radians(rx), 0.0, math.radians(rz))
        pg.data.materials.append(m_pages)

    export_glb(out_path)


def main():
    build_thick_rug(
        "LoungeRugHearth", 3.35, 2.05, 0.018,
        "LoungeRugWoolMain", "LoungeRugWoolBorder", "LoungeRugFringe",
        os.path.join(OUT_DIR, "prop_rpg_lounge_rug_hearth.glb"),
    )
    build_thick_rug(
        "LoungeRugFg", 2.75, 1.95, 0.018,
        "LoungeRugFgMain", "LoungeRugFgBorder", "LoungeRugFgFringe",
        os.path.join(OUT_DIR, "prop_rpg_lounge_rug_fg.glb"),
    )
    build_draped_coat(os.path.join(OUT_DIR, "prop_rpg_lounge_coat.glb"))
    build_ashtray(os.path.join(OUT_DIR, "prop_rpg_lounge_ashtray.glb"))
    build_folded_paper(os.path.join(OUT_DIR, "prop_rpg_lounge_folded_paper.glb"))
    build_dented_cushion(os.path.join(OUT_DIR, "prop_rpg_lounge_cushion_dent.glb"))
    build_crooked_books(os.path.join(OUT_DIR, "prop_rpg_lounge_books_crooked.glb"))


if __name__ == "__main__":
    main()
