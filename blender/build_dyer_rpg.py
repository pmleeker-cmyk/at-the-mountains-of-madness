"""
Prof. Dyer for the RPG (assets/models/char_dyer_rpg.glb).

A realistic MakeHuman body (CC0), shaped, dressed in brown tweed, and given a skeleton.
Run:  python blender/build_dyer_rpg.py [--render folder]      (needs the bpy, numpy and pillow packages)
Sources and license: blender/dyer_rpg_sources/ and docs/CREDITS_ASSETS.md.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mh_figure import *
from dyer_rpg_faces import face, FACES
from mathutils import Matrix, Quaternion
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "_dyer_rpg_tex"); os.makedirs(OUT, exist_ok=True)
RNG = np.random.default_rng(1931)
HEIGHT = 1.78

CHOSEN = "dyer"                       # the face in the game; see dyer_rpg_faces.py

# ---------------------------------------------------------------- textures

def noise(n, cell, seed=0):
    r = np.random.default_rng(seed); g = max(2, n // cell)
    return np.asarray(Image.fromarray((r.random((g, g)) * 255).astype("u1")).resize((n, n), Image.BICUBIC), float) / 255
def fbm(n, cell, seed=0, octaves=4):
    t = 0; a = 1; s = 0
    for k in range(octaves):
        t = t + noise(n, max(2, cell >> k), seed + k) * a; s += a; a *= .55
    return t / s
def tex(name):
    return Image.open(TEX + name).convert("RGB")
def arr(im, n):
    return np.asarray(im.resize((n, n), Image.LANCZOS), float) / 255
def blur(a, r):
    return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).filter(ImageFilter.GaussianBlur(r)), float) / 255
def save(a, name):
    f = os.path.join(OUT, name.replace(".png", ".jpg")); Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype("u1")).save(f, quality=93, subsampling=0); return f
def normal_from(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength; gy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * strength
    n = np.stack([-gx, -gy, np.ones_like(h)], 2); n /= np.linalg.norm(n, axis=2, keepdims=True); return n * .5 + .5

def herringbone(n, stripe=14, rib=5):
    y, x = np.mgrid[0:n, 0:n]
    band = (x // stripe) % 2; d = np.where(band == 0, y + x, y - x) % rib
    twill = np.where(d < rib * .5, 1.0, 0.0)
    return blur(twill, .7)

def raster(size, F, U, uvs, *attrs):
    """Paint per-vertex values into UV space, so that cloth can be painted by where it is on the body."""
    out = [np.zeros((size, size, a.shape[1])) for a in attrs]; hit = np.zeros((size, size), bool)
    for f, u in zip(F, U):
        for t in range(1, len(f) - 1):
            ii = (0, t, t + 1); q = np.array([[uvs[u[i]][0] * size, (1 - uvs[u[i]][1]) * size] for i in ii])
            lo = np.maximum(np.floor(q.min(0)).astype(int) - 1, 0); hi = np.minimum(np.ceil(q.max(0)).astype(int) + 2, size)
            if (hi <= lo).any(): continue
            ys, xs = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]] + .5
            (x0, y0), (x1, y1), (x2, y2) = q; den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
            if abs(den) < 1e-9: continue
            a = ((y1 - y2) * (xs - x2) + (x2 - x1) * (ys - y2)) / den; b = ((y2 - y0) * (xs - x2) + (x0 - x2) * (ys - y2)) / den; c = 1 - a - b
            m = (a > -.05) & (b > -.05) & (c > -.05)
            hit[lo[1]:hi[1], lo[0]:hi[0]] |= m
            for o, at in zip(out, attrs):
                v = a[..., None] * at[f[ii[0]]] + b[..., None] * at[f[ii[1]]] + c[..., None] * at[f[ii[2]]]
                o[lo[1]:hi[1], lo[0]:hi[0]][m] = v[m]
    return out, hit

def uv_island(F, U, uvs, at):
    """The faces of the piece of cloth whose middle is nearest to a point in UV space."""
    par = {}
    def f(a):
        par.setdefault(a, a)
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for u in U:
        for q in u[1:]: par[f(q)] = f(u[0])
    G = {}
    for i, u in enumerate(U): G.setdefault(f(u[0]), []).append(i)
    big = [g for g in G.values() if len(g) > 40]
    return min(big, key=lambda g: np.linalg.norm(np.mean([uvs[q] for i in g for q in U[i]], 0) - np.array(at)))

def suit_textures(F, U, uvs, pos):
    n = 2048; src = arr(tex("outfit_male_elegantsuit01.jpg"), n); lum = src.mean(2)
    (P,), hit = raster(n, F, U, uvs, pos)
    detail = np.clip((lum - blur(lum, 24)) * 5, -.3, .3)
    y, x = np.mgrid[0:n, 0:n] / n
    trousers = (y > .475) & (x < .74)
    weave = herringbone(n); big = fbm(n, 220, 3); fleck = (np.random.default_rng(5).random((n, n)) > .985).astype(float); fleck = blur(fleck, .8) * 2.2
    yarn = fbm(n, 6, 9, 2)
    dark, light = np.array([.125, .083, .052]), np.array([.335, .245, .160])
    t = np.clip(weave * .55 + yarn * .5 - .08, 0, 1)[..., None]
    jacket = dark + (light - dark) * t; jacket += fleck[..., None] * np.array([.16, .10, .04]) * .6
    pane = np.minimum(np.abs((x * n) % 118 - 59), np.abs((y * n) % 142 - 71)) < 1.6          # a quiet overcheck
    jacket = np.where(pane[..., None], jacket * .82 + np.array([.10, .045, .02]) * .4, jacket)
    fd, fl = np.array([.105, .098, .090]), np.array([.230, .215, .195])
    tt = np.clip(yarn * .8 + fbm(n, 40, 21) * .35 - .1, 0, 1)[..., None]; flannel = fd + (fl - fd) * tt
    col = np.where(trousers[..., None], flannel, jacket)
    wear = np.clip((big - .5) * .5, -.12, .12); col *= (1 + wear + detail * .9)[..., None]
    white = lum > .5; white = blur(white.astype(float), 1.2)[..., None]                       # cuffs and shirt
    linen = np.array([.70, .66, .57]) * (.94 + .08 * fbm(n, 4, 30, 2))[..., None]
    col = col * (1 - white) + linen * white
    isl = uv_island(F, U, uvs, (.395, .92)); (_, ), tie_hit = raster(n, [F[i] for i in isl], [U[i] for i in isl], uvs, pos)
    tie = blur(((lum < .5) & tie_hit).astype(float), 1)[..., None]
    silk = np.array([.235, .040, .048]) + np.clip(lum * 1.1 - .12, 0, .30)[..., None] * np.array([.50, .30, .20])
    col = np.where(tie > .5, silk * (.95 + .1 * noise(n, 3, 60))[..., None], col)
    # soft creases: across the elbows, the waist and behind the knees
    X, Y = np.abs(P[..., 0]), P[..., 1]; w = fbm(n, 90, 41); w2 = fbm(n, 46, 47)
    crease = np.sin((Y * 5.2 + X * 2.1) + w * 13) * np.clip(1 - np.abs(X - 3.35) / .75, 0, 1) * (Y > 2)
    crease += .7 * np.sin(Y * 6 + w * 15 + X * 1.5) * np.clip(1 - np.abs(Y - 2.6) / 1.0, 0, 1) * (X < 1.9) * ~trousers
    crease += .8 * np.sin(Y * 5 + w2 * 12) * np.clip(1 - np.abs(Y + 3.6) / .8, 0, 1) * trousers
    crease += .6 * np.sin(Y * 6 + w2 * 10) * np.clip(1 - np.abs(Y + 7.0) / .7, 0, 1) * trousers
    crease = blur(crease * .25 + .5, 5) - .5
    col *= (1 + crease * .55)[..., None]
    h = weave * .10 * ~trousers + yarn * .10 + crease * 9 + detail * .5
    nor = normal_from(h, 1.6)
    return save(col ** (1 / 1.0), "dyer_suit.png"), save(nor, "dyer_suit_n.png")

def shirt_texture(F, U, uvs, pos):
    n = 1024; (P,), hit = raster(n, F, U, uvs, pos); return P, hit

def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def beard_mask(P):
    """How much beard grows at points on the undressed face (metres before scaling; he faces -Y). 0 to 1."""
    x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
    t = np.clip((y + .141) / .066, 0, 1); top = .7475 + .062 * t ** 2.1                           # the cheek line, up to the sideburn
    cheek = 1 - step(top - .004, top + .003, z)
    low = .688 + .030 * np.clip((y + .125) / .055, 0, 1) ** 1.5; neck = step(low - .004, low + .005, z)
    back = 1 - step(-.074, -.067, y)
    full = cheek * neck * back
    mt = .7672 - .22 * np.maximum(0, x - .010); mous = (1 - step(mt - .003, mt + .002, z)) * (1 - step(.034, .040, x)) * step(.744, .748, z) * (y < -.13)
    up = z > .7430; lips = (x / .0300) ** 2 + ((z - .7430) / np.where(up, .0064, .0100)) ** 2; front = y < -.128
    m = np.maximum(full, mous); m = np.where(front, m * step(.92, 1.22, lips), m)
    thin = np.exp(-((x - .020) / .007) ** 2 - ((z - .728) / .006) ** 2) * front                    # lighter beside the soul patch
    return np.clip(m * (1 - .55 * thin), 0, 1)

def skin_textures(mix, beard=None):
    """A mix of the young, middle-aged and old skins, a little weathered, with fine lines in the bump."""
    n = 2048; y, a, b = (arr(tex(f"skin_{k}_caucasian_male.jpg"), n) for k in ("young", "middleage", "old"))
    s = y * mix[0] + a * mix[1] + b * mix[2]; g = s.mean(2, keepdims=True); s = (g + (s - g) * .90) * np.array([.78, .70, .655])
    hi = s.mean(2); hi = hi - blur(hi, 12); s = np.clip(s * (1 + hi[..., None] * .5), 0, 1); s *= (1 + (fbm(n, 60, 71)[..., None] - .5) * np.array([.05, .10, .10]))
    pores = fbm(n, 5, 77, 2) - .5
    if beard is not None:                                            # the shadow of the roots under the strands
        F, U, uvs, P, col = beard; (Q,), hit = raster(n, F, U, uvs, P); m = blur(beard_mask(Q) * hit, 2) * (.92 + .35 * (fbm(n, 5, 81, 2) - .5)); s = s + (np.array(col) - s) * np.clip(m * .92, 0, .95)[..., None]
    return save(s, "dyer_skin.png"), save(normal_from(np.clip(blur(hi + .5, 1.0) - .5, -.07, .07) * 5 + pores * .10, .8), "dyer_skin_n.png")

def tint_hair(name, out, dark, light):
    im = Image.open(TEX + name).convert("RGBA"); a = np.asarray(im, float) / 255; l = a[..., :3].mean(2)
    v = l[a[..., 3] > .5]; lo, hi = np.percentile(v, [2, 98]); t = np.clip((l - lo) / (hi - lo + 1e-6), 0, 1) ** .9
    c = np.array(dark) + (np.array(light) - np.array(dark)) * t[..., None]
    f = os.path.join(OUT, out); Image.fromarray((np.clip(np.dstack([c, a[..., 3]]), 0, 1) * 255).astype("u1")).save(f)
    save(normal_from(np.clip((l - lo) / (hi - lo + 1e-6), 0, 1), .9), out.replace(".png", "_n.png")); return f

# ---------------------------------------------------------------- skeleton

KEEP = {"root", "head", "jaw", "neck01", "neck02", "neck03"} | {f"spine0{i}" for i in range(1, 6)}
for s in ("L", "R"):
    KEEP |= {f"{b}.{s}" for b in ("clavicle", "shoulder01", "upperarm01", "upperarm02", "lowerarm01", "lowerarm02", "wrist", "pelvis",
        "upperleg01", "upperleg02", "lowerleg01", "lowerleg02", "foot", "toe1-1", "eye", "orbicularis03", "orbicularis04")}
    KEEP |= {f"finger{i}-{j}.{s}" for i in range(1, 6) for j in (1, 2, 3)}

def bone_map():
    par = {b["name"]: b["parent"] for b in BM["bones"]}; mp = {}
    for b in par:
        k = b
        if k.startswith("toe"): k = "toe1-1." + k[-1]
        while k not in KEEP: k = par[k]
        mp[b] = k
    return par, mp

def body_weights():
    par, mp = bone_map(); names = sorted(KEEP); ix = {b: i for i, b in enumerate(names)}
    W = np.zeros((BM["vertexCount"], len(names))); col = [ix[mp[b["name"]]] for b in BM["bones"]]; off = BA["wOff"]
    for v in range(BM["vertexCount"]):
        for k in range(int(off[v]), int(off[v + 1])): W[v, col[BA["wBone"][k]]] += BA["wVal"][k]
    return names, W / np.maximum(W.sum(1, keepdims=True), 1e-9)

def limit4(W):
    W = W.copy(); drop = np.argsort(-W, 1)[:, 4:]; np.put_along_axis(W, drop, 0, 1); return W / np.maximum(W.sum(1, keepdims=True), 1e-9)

def armature(p, floor, scale):
    par, mp = bone_map(); J = {k: bl(p[v].mean(0, keepdims=True), floor)[0] * scale for k, v in BM["joints"].items()}
    ar = bpy.data.armatures.new("DyerSkeleton"); ob = bpy.data.objects.new("DyerRig", ar); bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob; bpy.ops.object.mode_set(mode="EDIT")
    for b in BM["bones"]:
        if b["name"] in KEEP:
            e = ar.edit_bones.new(b["name"]); e.head = J[b["head"]]; e.tail = J[b["tail"]]
            if e.length < .004: e.tail = e.head + Vector((0, 0, .01))
    for b in BM["bones"]:
        n = b["name"]
        if n in KEEP and par[n]:
            q = par[n]
            while q not in KEEP: q = par[q]
            if q != n: ar.edit_bones[n].parent = ar.edit_bones[q]
    bpy.ops.object.mode_set(mode="OBJECT"); return ob

def turn(rig, bone, axis, deg):
    pb = rig.pose.bones[bone]; h = pb.head.copy()
    pb.matrix = Matrix.Translation(h) @ Matrix.Rotation(math.radians(deg), 4, Vector(axis)) @ Matrix.Translation(-h) @ pb.matrix
    bpy.context.view_layer.update()

def stance(rig):
    """Arms down, elbows and fingers easy, feet under the hips, shoulders a little rounded."""
    for s, k in (("L", 1), ("R", -1)):
        turn(rig, f"clavicle.{s}", (0, 1, 0), 2 * k); turn(rig, f"shoulder01.{s}", (0, 1, 0), 4 * k); turn(rig, f"shoulder01.{s}", (0, 0, 1), -3 * k)
        turn(rig, f"upperarm01.{s}", (0, 1, 0), 33 * k); turn(rig, f"upperarm01.{s}", (1, 0, 0), 5)
        turn(rig, f"lowerarm01.{s}", (0, 1, 0), 3 * k); turn(rig, f"lowerarm01.{s}", (1, 0, 0), 4)
        roll(rig, f"lowerarm01.{s}", 4 * k); roll(rig, f"lowerarm02.{s}", 8 * k)
        for i in range(2, 6):
            for j, a in ((1, 14 + 4 * i), (2, 24 + 3 * i), (3, 15)): curl(rig, f"finger{i}-{j}.{s}", a, k)
        curl(rig, f"finger1-1.{s}", 10, k); curl(rig, f"finger1-2.{s}", 14, k)
        turn(rig, f"upperleg01.{s}", (0, 1, 0), 7.6 * k); turn(rig, f"foot.{s}", (0, 1, 0), -7.6 * k)
    turn(rig, "spine02", (1, 0, 0), 2.5); turn(rig, "neck01", (1, 0, 0), 2.5); turn(rig, "head", (1, 0, 0), -4)

def roll(rig, bone, deg):
    pb = rig.pose.bones[bone]; turn(rig, bone, (pb.tail - pb.head).normalized(), deg)

def curl(rig, bone, deg, k):
    pb = rig.pose.bones[bone]; d = (pb.tail - pb.head).normalized()
    ax = d.cross(Vector((-k, 0, 0))).normalized()                 # fold toward the thigh
    turn(rig, bone, ax, deg)

# ---------------------------------------------------------------- build

def tube(name, pts, r, mat, closed=False, sides=8):
    cu = bpy.data.curves.new(name, "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 2
    s = cu.splines.new("POLY"); s.points.add(len(pts) - 1); s.use_cyclic_u = closed
    for q, v in zip(s.points, pts): q.co = (*v, 1)
    o = bpy.data.objects.new(name, cu); bpy.context.collection.objects.link(o); cu.materials.append(mat)
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.convert(target="MESH"); o = bpy.context.object; o.select_set(False); return o

def glue(ob, rig, bone):
    g = ob.vertex_groups.new(name=bone); g.add(range(len(ob.data.vertices)), 1, "REPLACE"); ob.parent = rig
    ob.modifiers.new("Armature", "ARMATURE").object = rig

def build(which=CHOSEN):
    f = who = face(which); hair, brows, (dk, lt) = f["hair"], f["brows"], f["tint"]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    W = macro(f["age"], f["muscle"], f["weight"]); W.update({k: v for k, v in f["shape"].items() if k in TM["targets"]})
    for k in f["shape"]:
        if k not in TM["targets"]: print("no such control:", k)
    p = shape(W); names, BW = body_weights(); keep = (BA["regions"] != 255).copy()
    bp = bl(p); hd = [i for i, q in enumerate(faces(BA, keep)[0]) if bp[q].mean(0)[2] > .66]; Fb, Ub = faces(BA, keep)
    root = [x + (y - x) * .18 for x, y in zip(dk, lt)]
    skin, skin_n = skin_textures(f["skin"], ([Fb[i] for i in hd], [Ub[i] for i in hd], BA["uvs"].reshape(-1, 2), bp, root) if f.get("beard") else None)
    hair_png = tint_hair(f"hair_{hair}.png", "dyer_hair.png", dk, lt)
    brow_png = tint_hair(f"eyebrows_{brows}.png", "dyer_brows.png", [x * .8 for x in dk], [x * .55 for x in lt])
    sh = arr(tex("outfit_shoes03.jpg"), 1024); sh = sh.mean(2, keepdims=True); lo, hi = np.percentile(sh, [3, 97]); sh = np.clip((sh - lo) / (hi - lo), 0, 1); shoe_png = save((.10 + .34 * sh) * np.array([1, .52, .30]), "dyer_shoes.png")
    parts = []
    for f in (f"outfit_male_elegantsuit01", "shoes_shoes03", f"hair_{hair}", f"eyebrows_{brows}", "eyelashes_eyelashes01", "eyes_high-poly"):
        m, A, pos, r, w = fit(f"proxies/{f}.pack", p)
        if "deleteVerts" in A and not f.startswith("hair"): keep[A["deleteVerts"]] = False
        fu = faces(A)
        if f == "hair_short01":
            uv = A["uvs"].reshape(-1, 2); ok = [i for i, u in enumerate(fu[1]) if max(uv[x][0] for x in u) < .705 and min(1 - uv[x][1] for x in u) > .07]
            fu = ([fu[0][i] for i in ok], [fu[1][i] for i in ok])
        parts.append([f, A, pos, limit4((BW[r] * np.clip(w, 0, None)[..., None]).sum(1)), fu])
    fl = min(q[2][:, 1].min() for q in parts); top = p[BA["regions"] != 255][:, 1].max(); k = HEIGHT / ((top - fl) * SC)
    suit = parts[0]; s_col, s_nor = suit_textures(*suit[4], suit[1]["uvs"].reshape(-1, 2), suit[2])
    mats = {
        "outfit": material("DyerSuit", s_col, .92, normal=s_nor), "shoes": material("DyerShoes", shoe_png, .40),
        "hair": material("DyerHair", hair_png, .62, alpha=True, normal=hair_png.replace(".png", "_n.jpg")), "eyebrows": material("DyerBrows", brow_png, .8, alpha=True),
        "eyelashes": material("DyerLashes", "eyelashes_eyelashes01.png", .8, alpha=True), "eyes": material("DyerEyes", "eyes_brown.png", .12, alpha=True)}
    mats["hair"].node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = .28
    rig = armature(p, fl, k); obs = {}
    F, U = faces(BA, keep); items = [("body", bl(p, fl) * k, BW, F, U, BA["uvs"].reshape(-1, 2), material("DyerSkin", skin, .52, normal=skin_n))]
    for f, A, pos, w, (F, U) in parts: items.append((f.split("_")[0], bl(pos, fl) * k, w, F, U, A["uvs"].reshape(-1, 2), mats[f.split("_")[0]]))
    for n, pos, w, F, U, uvs, mat in items:
        ob, used = mesh("Dyer_" + n, pos, F, U, uvs, mat); obs[n] = ob; grow = beard_mask(bl(p))[used] if n == "body" else grow; w = limit4(w[used])
        for j, b in enumerate(names):
            nz = np.nonzero(w[:, j] > .001)[0]
            if len(nz):
                g = ob.vertex_groups.new(name=b)
                for v in nz: g.add([int(v)], float(w[v, j]), "REPLACE")
        ob.parent = rig; ob.modifiers.new("Armature", "ARMATURE").object = rig
    widen_trousers(obs["outfit"])
    from mathutils.bvhtree import BVHTree                          # no scalp may show through the hair
    bv = BVHTree.FromPolygons([v.co for v in obs["body"].data.vertices], [q.vertices[:] for q in obs["body"].data.polygons])
    for v in obs["hair"].data.vertices:
        at, no, _, _ = bv.find_nearest(v.co); gap = (v.co - at).dot(no)
        if at.z > HEIGHT - .17 and gap < .0065: v.co += no * (.0065 - gap)
    sub = obs["hair"].modifiers.new("Sub", "SUBSURF"); sub.levels = 1; sub.render_levels = 1
    # stand him up straight, smooth the cloth in that stance, and make it the rest pose
    stance(rig)
    for n, ob in obs.items():
        if n in ("outfit", "body") :
            c = ob.modifiers.new("Smooth", "CORRECTIVE_SMOOTH"); c.iterations = 12 if n == "outfit" else 4; c.factor = .5; c.use_only_smooth = False
        dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); old = ob.data; ob.modifiers.clear(); ob.data = me
    bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="POSE"); bpy.ops.pose.select_all(action="SELECT"); bpy.ops.pose.armature_apply(selected=False); bpy.ops.object.mode_set(mode="OBJECT")
    lo = min(v.co.z for v in obs["shoes"].data.vertices)
    for ob in obs.values():
        for v in ob.data.vertices: v.co.z -= lo
        ob.modifiers.new("Armature", "ARMATURE").object = rig
    if who.get("beard"): beard(rig, obs, grow, dk, lt)
    glasses(rig, obs); satchel(rig, obs)
    return rig, obs

def glasses(rig, obs):
    wire = material("DyerGlasses", None, .28, color=(.30, .215, .10)); wire.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .9
    glass = material("DyerLens", None, .05, color=(.85, .92, .95)); glass.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = .035
    V = np.array([v.co for v in obs["eyes"].data.vertices]); L = V[V[:, 0] > 0]; R = V[V[:, 0] < 0]; cl, cr = L.mean(0), R.mean(0)
    B = np.array([v.co for v in obs["body"].data.vertices]); made = []
    front = min(L[:, 1].min(), R[:, 1].min()) - .0135; rad = .0232
    for c, s in ((cl, 1), (cr, -1)):
        ring = [(c[0] + s * .0015 + rad * math.cos(a), front + .10 * abs(rad * math.cos(a)) * (1 if s * math.cos(a) > 0 else -.4), c[2] - .0035 + rad * .96 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 40, endpoint=False)]
        made.append(tube("Rim", ring, .00105, wire, True))
        me = bpy.data.meshes.new("Lens"); me.from_pydata([(c[0], front - .001, c[2] - .0035)] + ring, [], [(0, i + 1, (i + 1) % 40 + 1) for i in range(40)]); me.materials.append(glass); o = bpy.data.objects.new("Lens", me); bpy.context.collection.objects.link(o); made.append(o)
        near = B[(np.abs(B[:, 2] - c[2]) < .012) & (s * B[:, 0] > 0) & (B[:, 1] > c[1] + .030) & (B[:, 1] < c[1] + .055)]
        ex = s * (np.abs(near[:, 0]).max() if len(near) else .075); a0 = np.array([c[0] + s * (rad + .0015), front + .002, c[2] + .004])
        made.append(tube("Arm", [a0, (ex - s * .001 + s * .002, front + .010, c[2] + .005), (ex + s * .003, c[1] + .050, c[2] + .004), (ex + s * .005, c[1] + .082, c[2] + .001), (ex + s * .004, c[1] + .094, c[2] - .016)], .0009, wire))
    m = (cl + cr) / 2; g = abs(cl[0] - cr[0]) / 2 - rad
    made.append(tube("Bridge", [(m[0] + x * g, front - .001 - .003 * (1 - x * x), m[2] + .002 + .0045 * (1 - x * x)) for x in np.linspace(-1, 1, 9)], .0011, wire))
    for o in made: glue(o, rig, "head")
    join("Dyer_glasses", made, obs)

def strand_texture(dk, lt):
    """Four little locks of hair, side by side."""
    w, h = 128, 256; r = np.random.default_rng(7); out = np.zeros((h, w * 4, 4)); ys = np.arange(h) / h
    for c in range(4):
        for k in range(13):
            x0 = w * (.5 + .36 * r.uniform(-1, 1)); bend = r.uniform(-15, 15); conv = r.uniform(.25, .6); L = r.uniform(.72, .98); wd = r.uniform(3.2, 5.4); sh = r.random() ** 1.3
            for iy in range(h):
                t = ys[iy]
                if t > L: break
                cx = x0 + (w * .5 - x0) * conv * t + bend * t * t; hw = wd * (1 - (t / L) ** 2.2) * .5 + .45; xs = np.arange(max(0, int(cx - 5)), min(w, int(cx + 6)))
                a = np.clip(hw + .5 - np.abs(xs + .5 - cx), 0, 1); col = np.array(dk) + (np.array(lt) - np.array(dk)) * np.clip(sh * .75 + .25 * t - .15 * np.abs(xs + .5 - cx)[:, None] / hw, 0, 1)
                d = out[iy, c * w + xs]; d[:, :3] = d[:, :3] * (1 - a[:, None]) + col * a[:, None]; d[:, 3] = np.maximum(d[:, 3], a); out[iy, c * w + xs] = d
    e = out[..., 3] < .02; out[e, :3] = np.array(dk) * .6 + np.array(lt) * .4
    f = os.path.join(OUT, "dyer_beard.png"); Image.fromarray((np.clip(out, 0, 1) * 255).astype("u1")).save(f); return f

def beard(rig, obs, grow, dk, lt, count=4300):
    """Short locks that follow the jaw. Each takes its bones from the skin it grows on, so it moves when he talks."""
    ob = obs["body"]; me = ob.data; me.update(); V = np.array([v.co for v in me.vertices]); N = np.array([v.normal for v in me.vertices]); r = np.random.default_rng(31)
    tri = [];
    for q in me.polygons:
        i = list(q.vertices)
        if max(grow[i]) > .05: tri += [(i[0], i[k], i[k + 1]) for k in range(1, len(i) - 1)]
    T = np.array(tri); ar = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1); pick = r.choice(len(T), count * 3, p=ar / ar.sum())
    u, v = r.random((2, len(pick))); fl = u + v > 1; u[fl], v[fl] = 1 - u[fl], 1 - v[fl]; B = np.stack([1 - u - v, u, v], 1)
    pos = (V[T[pick]] * B[..., None]).sum(1); nor = (N[T[pick]] * B[..., None]).sum(1); nor /= np.linalg.norm(nor, axis=1, keepdims=True); g = (grow[T[pick]] * B).sum(1)
    ok = np.nonzero(r.random(len(g)) < g ** 1.4)[0][:count]; pts, fcs, uvs, src = [], [], [], []
    eye = np.array([w.co for w in obs["eyes"].data.vertices]).mean(0); lip = eye[2] - .0655 * HEIGHT / 1.7358
    for i in ok:
        P0, n = pos[i], nor[i]; side = np.sign(P0[0]) or 1; mst = abs(P0[0]) < .042 and P0[2] > lip and P0[1] < eye[1] - .008
        flow = np.array([side * (.75 if mst else .10), .10 if mst else .22, -1.0 if not mst else -.62]) + r.normal(0, .16, 3); flow -= n * (flow @ n)
        if np.linalg.norm(flow) < .15: flow = np.array([0, -.6, -.5]) - n * (np.array([0, -.6, -.5]) @ n)
        flow /= np.linalg.norm(flow); chin = np.clip((lip - .012 - P0[2]) / .03, 0, 1) * np.clip(1 - abs(P0[0]) / .05, 0, 1)
        L = (.0085 if mst else .0085 + .0095 * chin) * r.uniform(.8, 1.25) * (.55 + .45 * g[i]); W = r.uniform(.0026, .0040); x = np.cross(flow, n); x = x * math.cos(a := r.normal(0, .35)) + n * math.sin(a)
        lift = .10 + .22 * chin; b0 = len(pts); c = r.integers(4)
        for t, s_ in ((0, .9), (.5, 1), (1, .62)):
            q = P0 - n * .0006 + flow * L * t + n * L * (lift * t + (.22 if t == .5 else .10 if t == 1 else 0)); pts += [tuple(q - x * W * s_ / 2), tuple(q + x * W * s_ / 2)]; src += [i, i]
        for t in (0, 1): fcs.append((b0 + 2 * t, b0 + 2 * t + 1, b0 + 2 * t + 3, b0 + 2 * t + 2)); uvs += [(c / 4, 1 - t / 2), ((c + 1) / 4, 1 - t / 2), ((c + 1) / 4, 1 - (t + 1) / 2), (c / 4, 1 - (t + 1) / 2)]
    bm = bpy.data.meshes.new("Beard"); bm.from_pydata(pts, [], fcs); bm.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(uvs, "f").ravel()); bm.materials.append(material("DyerBeard", strand_texture(dk, lt), .75, alpha=True)); bm.shade_smooth()
    o = bpy.data.objects.new("Dyer_beard", bm); bpy.context.collection.objects.link(o); names = {q.index: q.name for q in ob.vertex_groups}
    for vi, i in enumerate(src):
        acc = {}
        for vv, w in zip(T[pick[i]], B[i]):
            for q in me.vertices[int(vv)].groups: acc[q.group] = acc.get(q.group, 0) + q.weight * w
        for gi, w in sorted(acc.items(), key=lambda kv: -kv[1])[:4]: (o.vertex_groups.get(names[gi]) or o.vertex_groups.new(name=names[gi])).add([vi], w, "REPLACE")
    bm.normals_split_custom_set_from_vertices([tuple(nor[i]) for i in src])                      # lit like the face it grows on
    o.parent = rig; o.modifiers.new("Armature", "ARMATURE").object = rig; obs["beard"] = o

def join(name, made, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in made: o.select_set(True)
    bpy.context.view_layer.objects.active = made[0]; bpy.ops.object.join(); made[0].name = name; obs[name.split("_")[1]] = made[0]

def widen_trousers(ob):
    """1931 trousers are cut full, with a soft break over the shoe."""
    me = ob.data; me.update(); gi = {g.index: g.name for g in ob.vertex_groups}; N = [v.normal.copy() for v in me.vertices]
    for v, n in zip(me.vertices, N):
        g = max(v.groups, key=lambda g: g.weight, default=None)
        if g and gi[g.group].startswith(("upperleg", "lowerleg", "foot")) and v.co.z < .80:
            t = min(1, (.80 - v.co.z) / .35); v.co += Vector((n.x, n.y, 0)) * (.017 * t)

def hull(P):
    P = sorted(map(tuple, P)); cr = lambda o, a, b: (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    def half(Q):
        h = []
        for q in Q:
            while len(h) > 1 and cr(h[-2], h[-1], q) <= 0: h.pop()
            h.append(q)
        return h[:-1]
    return np.array(half(P) + half(P[::-1]))

def leather_texture():
    n = 1024; g = fbm(n, 9, 90, 3); w = fbm(n, 260, 91); c = np.array([.235, .125, .062]) * (.72 + .5 * g + .35 * (w - .5))[..., None]
    return save(c, "dyer_leather.png"), save(normal_from(g * .9, 1.0), "dyer_leather_n.png")

def satchel(rig, obs):
    """A worn field bag at the right hip. The strap follows the jacket from the left shoulder."""
    c, nr = leather_texture(); lea = material("DyerLeather", c, .58, normal=nr); br = material("DyerBrass", None, .32, color=(.62, .44, .17)); br.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .9
    coat = obs["outfit"]; me = coat.data; gi = {g.index: g.name for g in coat.vertex_groups}
    main = [gi[max(v.groups, key=lambda g: g.weight).group] if v.groups else "" for v in me.vertices]
    T = np.array([v.co for v, m in zip(me.vertices, main) if m.startswith(("spine", "clavicle", "shoulder", "neck", "root", "pelvis"))])
    T = T[np.abs(T[:, 0]) < .215]; a, b = np.array([.105, .0, 1.50]), np.array([-.20, .03, .90])       # shoulder to hip
    d = (a - b) / np.linalg.norm(a - b); nrm = np.cross(d, (0, 1, 0)); nrm /= np.linalg.norm(nrm); e = np.cross(nrm, d)
    near = T[np.abs((T - b) @ nrm) < .030]; Q = np.stack([(near - b) @ e, (near - b) @ d], 1); H = hull(Q)
    # an even walk round the hull, pushed out a little
    H = np.vstack([H, H[:1]]); seg = np.linalg.norm(np.diff(H, axis=0), axis=1); s = np.concatenate([[0], np.cumsum(seg)]); u = np.linspace(0, s[-1], 97)[:-1]
    R = np.stack([np.interp(u, s, H[:, 0]), np.interp(u, s, H[:, 1])], 1)
    for _ in range(3): R = (np.roll(R, 1, 0) + 2 * R + np.roll(R, -1, 0)) / 4
    ta = np.roll(R, -1, 0) - np.roll(R, 1, 0); no = np.stack([ta[:, 1], -ta[:, 0]], 1); no /= np.linalg.norm(no, axis=1, keepdims=True)
    if ((R - R.mean(0)) * no).sum() < 0: no = -no
    V = []; Fc = []; n = len(R)
    for off, wd in ((.007, -.017), (.0105, -.015), (.0105, .015), (.007, .017)):
        q = R + no * off; V += [tuple(b + x * e + y * d + nrm * wd) for x, y in q]
    for k in range(3): Fc += [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for i in range(n)]
    st = bpy.data.meshes.new("Strap"); st.from_pydata(V, [], Fc); st.materials.append(lea); strap = bpy.data.objects.new("Strap", st); bpy.context.collection.objects.link(strap)
    uv = st.uv_layers.new(name="UVMap")
    for l in st.loops: uv.data[l.index].uv = ((l.vertex_index % n) / n * 6, (l.vertex_index // n) * .08)
    bpy.context.view_layer.objects.active = strap; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT"); st.shade_smooth()
    from mathutils.kdtree import KDTree
    kd = KDTree(len(me.vertices))
    for v in me.vertices:
        if main[v.index].startswith(("spine", "root", "pelvis", "clavicle", "neck")): kd.insert(v.co, v.index)
    kd.balance()
    for v in st.vertices:
        for g in me.vertices[kd.find(v.co)[1]].groups:
            nm = gi[g.group]; (strap.vertex_groups.get(nm) or strap.vertex_groups.new(name=nm)).add([v.index], g.weight, "REPLACE")
    strap.parent = rig; strap.modifiers.new("Armature", "ARMATURE").object = rig
    made = []
    def box(name, size, at, mat, bev, rot=0):
        bpy.ops.mesh.primitive_cube_add(size=1, location=at); o = bpy.context.object; o.name = name; o.scale = size; o.rotation_euler = (0, rot, 0); bpy.ops.object.transform_apply(location=True, scale=True, rotation=True)
        m = o.modifiers.new("b", "BEVEL"); m.width = bev; m.segments = 3; bpy.ops.object.modifier_apply(modifier="b"); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.cube_project(cube_size=.3); bpy.ops.object.mode_set(mode="OBJECT"); o.data.materials.append(mat); o.data.shade_smooth(); made.append(o); return o
    hx = T[(np.abs(T[:, 2] - .90) < .03)][:, 0].min(); cx, cy, cz = hx - .036, .050, .845
    box("Bag", (.062, .255, .190), (cx, cy, cz), lea, .014); box("Flap", (.070, .263, .125), (cx - .003, cy, cz + .037), lea, .013)
    for dy in (-.065, .065):
        box("Tab", (.008, .024, .150), (cx - .0385, cy + dy, cz + .010), lea, .003); box("Buckle", (.009, .030, .022), (cx - .0405, cy + dy, cz - .030), br, .003)
    for o in made: glue(o, rig, "root")
    join("Dyer_satchel", made + [strap], obs)

def portrait(obs, path, side=1):
    """A picture by lamplight: warm from one side, cool from the other."""
    for o in [o for o in bpy.data.objects if o.type == "LIGHT"]: bpy.data.objects.remove(o)
    w = bpy.data.worlds.new("w"); bpy.context.scene.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.030, .027, .026, 1)
    e = np.array([v.co for v in obs["eyes"].data.vertices]).mean(0); aim = Vector((0, e[1] + .05, e[2] - .045))
    for loc, en, col, sz in (((.85, -1.05, .45), 17, (1, .80, .58), .55), ((-1.0, -.35, .25), 6.5, (.62, .76, 1), .5), ((.5, .9, .7), 16, (1, .82, .62), .35), ((-.1, -1.6, -.1), 3.5, (1, .9, .82), 1.2)):
        l = bpy.data.lights.new("l", "AREA"); l.energy = en; l.color = col; l.size = sz; o = bpy.data.objects.new("l", l); bpy.context.collection.objects.link(o); o.location = aim + Vector(loc); o.rotation_euler = (aim - o.location).to_track_quat("-Z", "Y").to_euler()
    scene(aim + Vector((.30 * side, -1.12, .02)), aim, 112, (640, 760), 40, path)

def cut_out(path):
    """Mark hair, beard, brows, lashes and eyes as cut-out, not see-through, so that they sort correctly in the game."""
    import json, struct
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); rest = b[20 + n:]
    for m in j["materials"]:
        if m["name"] in ("DyerHair", "DyerBeard", "DyerBrows", "DyerLashes", "DyerEyes"): m["alphaMode"] = "MASK"; m["alphaCutoff"] = {"DyerBeard": .35, "DyerHair": .4}.get(m["name"], .3); m["doubleSided"] = m["name"] != "DyerEyes"
        elif m["name"] != "DyerLens": m.pop("alphaMode", None)
    t = json.dumps(j, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
    open(path, "wb").write(b[:8] + struct.pack("<I", 20 + len(t) + len(rest)) + struct.pack("<I", len(t)) + b"JSON" + t + rest)

def export(rig, obs):
    path = os.path.join(HERE, "..", "assets", "models", "char_dyer_rpg.glb"); bpy.ops.object.select_all(action="DESELECT")
    rig.rotation_euler = (0, 0, math.radians(90))                   # the game's figures face +X
    rig.animation_data.action = None; bpy.context.scene.render.fps = 30
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=False, export_optimize_animation_size=True, export_image_format="AUTO", export_apply=False)
    cut_out(path)
    rig.rotation_euler = (0, 0, 0); print("wrote", os.path.normpath(path), os.path.getsize(path) // 1024, "KB")

if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--render") + 1] if "--render" in sys.argv else None
    rig, obs = build(sys.argv[sys.argv.index("--face") + 1] if "--face" in sys.argv else CHOSEN)
    print({n: len(o.data.polygons) for n, o in obs.items()})
    if "--portrait" in sys.argv:
        pth = sys.argv[sys.argv.index("--portrait") + 1]; portrait(obs, pth)
        if "--both" in sys.argv: portrait(obs, pth.replace(".png", "_left.png"), -2.6)
        sys.exit()
    import dyer_rpg_motion as motion
    acts = motion.make_all(rig, sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else None)
    if "--no-export" not in sys.argv: export(rig, obs)
    if out:
        lights(); s = bpy.context.scene; s.render.fps = motion.FPS
        def shot(clip, frame, name, cam, look, lens, res):
            if clip: rig.animation_data.action = acts[clip]; s.frame_set(frame)
            scene(cam, look, lens, res, 16, f"{out}/{name}.png")
        if "idle" in acts:
            shot("idle", 0, "full_x", (1.1, -3.6, 1.45), (0, 0, .92), 62, (620, 1000)); shot("idle", 0, "side_x", (-2.2, -2.9, 1.45), (0, 0, .92), 62, (620, 1000)); shot("idle", 0, "face_x", (.28, -.95, 1.68), (0, -.02, 1.62), 85, (760, 760))
        for c, fr in (("walk", (0, 4, 8, 12, 15, 19, 23, 27)), ("talk", (60, 130)), ("listen", (128,)), ("reach", (20,))):
            for f in fr if c in acts else (): shot(c, f, f"{c}_{f:03d}", (-3.4, -1.6, 1.3) if c == "walk" else (-1.7, -3.1, 1.4), (0, 0, .92), 62, (300, 520))
