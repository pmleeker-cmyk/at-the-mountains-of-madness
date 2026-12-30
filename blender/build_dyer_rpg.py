"""
Prof. Dyer for the RPG (assets/models/char_dyer_rpg.glb).

A realistic MakeHuman body (CC0), shaped, dressed in brown tweed, and given a skeleton.
Run:  python blender/build_dyer_rpg.py [--render folder]      (needs the bpy, numpy and pillow packages)
Sources and license: blender/dyer_rpg_sources/ and docs/CREDITS_ASSETS.md.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mh_figure import *
from mathutils import Matrix, Quaternion
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "_dyer_rpg_tex"); os.makedirs(OUT, exist_ok=True)
RNG = np.random.default_rng(1931)
HEIGHT = 1.78

FACE = {
    "head/head-age-incr": .35, "head/head-rectangular": .45, "head/head-oval": .15, "head/head-fat-decr": .45,
    "head/head-scale-vert-incr": .18, "forehead/forehead-scale-vert-incr": .35, "forehead/forehead-temple-decr": .3,
    "eyebrows/eyebrows-trans-down": .25, "eyebrows/eyebrows-trans-forward": .45, "eyebrows/eyebrows-angle-up": .2,
    "nose/nose-hump-incr": .45, "nose/nose-scale-vert-incr": .3, "nose/nose-scale-depth-incr": .3, "nose/nose-width2-decr": .2,
    "nose/nose-point-down": .25, "mouth/mouth-scale-horiz-incr": .1, "mouth/mouth-upperlip-volume-decr": .5,
    "mouth/mouth-lowerlip-volume-decr": .35, "mouth/mouth-laugh-lines-in": .7, "mouth/mouth-angles-down": .2,
    "chin/chin-width-decr": .1, "chin/chin-jaw-drop-incr": .15, "chin/chin-prominent-incr": .2, "chin/chin-bones-incr": .15,
    "neck/neck-double-incr": .15, "neck/neck-scale-horiz-decr": .2,
    "torso/torso-vshape-decr": .35, "torso/torso-scale-depth-incr": .1, "stomach/stomach-tone-decr": .5,
}
for side in "lr":
    FACE.update({f"cheek/{side}-cheek-bones-incr": .45, f"cheek/{side}-cheek-volume-decr": .5, f"cheek/{side}-cheek-inner-decr": .25,
        f"eyes/{side}-eye-bag-incr": .55, f"eyes/{side}-eye-eyefold-angle-down": .4, f"eyes/{side}-eye-height2-decr": .25,
        f"eyes/{side}-eye-corner2-down": .3, f"eyes/{side}-eye-push2-in": .2, f"ears/{side}-ear-scale-incr": .2})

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
    f = os.path.join(OUT, name); Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype("u1")).save(f); return f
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

def skin_textures():
    n = 2048; a = arr(tex("skin_middleage_caucasian_male.jpg"), n); b = arr(tex("skin_old_caucasian_male.jpg"), n)
    s = a * .35 + b * .65; g = s.mean(2, keepdims=True); s = g + (s - g) * .82; s = s * np.array([.90, .84, .80])
    hi = b.mean(2); hi = hi - blur(hi, 14); s = np.clip(s * (1 + hi[..., None] * 1.6), 0, 1)
    pores = fbm(n, 5, 77, 2) - .5
    return save(s, "dyer_skin.png"), save(normal_from(np.clip(hi, -.12, .12) * 9 + pores * .18, 1.1), "dyer_skin_n.png")

def tint_hair(name, out, dark, light):
    im = Image.open(TEX + name).convert("RGBA"); a = np.asarray(im, float) / 255; l = a[..., :3].mean(2)
    v = l[a[..., 3] > .5]; lo, hi = np.percentile(v, [2, 98]); t = np.clip((l - lo) / (hi - lo + 1e-6), 0, 1) ** .9
    c = np.array(dark) + (np.array(light) - np.array(dark)) * t[..., None]
    f = os.path.join(OUT, out); Image.fromarray((np.clip(np.dstack([c, a[..., 3]]), 0, 1) * 255).astype("u1")).save(f); return f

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
        turn(rig, f"clavicle.{s}", (0, 1, 0), 3 * k); turn(rig, f"shoulder01.{s}", (0, 1, 0), 7 * k); turn(rig, f"shoulder01.{s}", (0, 0, 1), -5 * k)
        turn(rig, f"upperarm01.{s}", (0, 1, 0), 33 * k); turn(rig, f"upperarm01.{s}", (1, 0, 0), 3)
        turn(rig, f"lowerarm01.{s}", (1, 0, 0), -14); turn(rig, f"lowerarm01.{s}", (0, 1, 0), 4 * k); turn(rig, f"lowerarm02.{s}", (0, 0, 1), -28 * k)
        turn(rig, f"wrist.{s}", (0, 1, 0), 4 * k)
        for i in range(2, 6):
            for j, a in ((1, 14 + 3 * i), (2, 20 + 2 * i), (3, 12)): curl(rig, f"finger{i}-{j}.{s}", a, k)
        turn(rig, f"upperleg01.{s}", (0, 1, 0), 4.6 * k); turn(rig, f"foot.{s}", (0, 1, 0), -4.6 * k)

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

def build(hair="short01", brows="eyebrow006"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    W = macro(.72, .42, .40); W.update({k: v for k, v in FACE.items() if k in TM["targets"]})
    for k in FACE:
        if k not in TM["targets"]: print("no such control:", k)
    p = shape(W); names, BW = body_weights(); keep = (BA["regions"] != 255).copy()
    skin, skin_n = skin_textures()
    hair_png = tint_hair(f"hair_{hair}.png", "dyer_hair.png", (.030, .022, .017), (.235, .185, .145))
    brow_png = tint_hair(f"eyebrows_{brows}.png", "dyer_brows.png", (.05, .035, .025), (.14, .10, .075))
    parts = []
    for f in (f"outfit_male_elegantsuit01", "shoes_shoes03", f"hair_{hair}", f"eyebrows_{brows}", "eyelashes_eyelashes01", "eyes_high-poly"):
        m, A, pos, r, w = fit(f"proxies/{f}.pack", p)
        if "deleteVerts" in A and not f.startswith("hair"): keep[A["deleteVerts"]] = False
        parts.append([f, A, pos, limit4((BW[r] * np.clip(w, 0, None)[..., None]).sum(1)), faces(A)])
    fl = min(q[2][:, 1].min() for q in parts); top = p[BA["regions"] != 255][:, 1].max(); k = HEIGHT / ((top - fl) * SC)
    suit = parts[0]; s_col, s_nor = suit_textures(*suit[4], suit[1]["uvs"].reshape(-1, 2), suit[2])
    mats = {
        "outfit": material("DyerSuit", s_col, .92, normal=s_nor), "shoes": material("DyerShoes", "outfit_shoes03.jpg", .42),
        "hair": material("DyerHair", hair_png, .55, alpha=True), "eyebrows": material("DyerBrows", brow_png, .8, alpha=True),
        "eyelashes": material("DyerLashes", "eyelashes_eyelashes01.png", .8, alpha=True), "eyes": material("DyerEyes", "eyes_brown.png", .12, alpha=True)}
    rig = armature(p, fl, k); obs = {}
    F, U = faces(BA, keep); items = [("body", bl(p, fl) * k, BW, F, U, BA["uvs"].reshape(-1, 2), material("DyerSkin", skin, .52, normal=skin_n))]
    for f, A, pos, w, (F, U) in parts: items.append((f.split("_")[0], bl(pos, fl) * k, w, F, U, A["uvs"].reshape(-1, 2), mats[f.split("_")[0]]))
    for n, pos, w, F, U, uvs, mat in items:
        ob, used = mesh("Dyer_" + n, pos, F, U, uvs, mat); obs[n] = ob; w = limit4(w[used])
        for j, b in enumerate(names):
            nz = np.nonzero(w[:, j] > .001)[0]
            if len(nz):
                g = ob.vertex_groups.new(name=b)
                for v in nz: g.add([int(v)], float(w[v, j]), "REPLACE")
        ob.parent = rig; ob.modifiers.new("Armature", "ARMATURE").object = rig
    # stand him up straight, smooth the cloth in that stance, and make it the rest pose
    stance(rig)
    for n, ob in obs.items():
        if n in ("outfit", "body"):
            c = ob.modifiers.new("Smooth", "CORRECTIVE_SMOOTH"); c.iterations = 12 if n == "outfit" else 4; c.factor = .5; c.use_only_smooth = False
        dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); old = ob.data; ob.modifiers.clear(); ob.data = me
    bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="POSE"); bpy.ops.pose.select_all(action="SELECT"); bpy.ops.pose.armature_apply(selected=False); bpy.ops.object.mode_set(mode="OBJECT")
    lo = min(v.co.z for v in obs["shoes"].data.vertices)
    for ob in obs.values(): ob.modifiers.new("Armature", "ARMATURE").object = rig
    glasses(rig, obs); satchel(rig, obs)
    return rig, obs

def glasses(rig, obs):
    wire = material("DyerGlasses", None, .28, color=(.30, .215, .10)); wire.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .9
    glass = material("DyerLens", None, .05, color=(.85, .92, .95)); glass.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = .10
    V = np.array([v.co for v in obs["eyes"].data.vertices]); L = V[V[:, 0] > 0]; R = V[V[:, 0] < 0]; cl, cr = L.mean(0), R.mean(0)
    B = np.array([v.co for v in obs["body"].data.vertices]); made = []
    front = min(L[:, 1].min(), R[:, 1].min()) - .0135; rad = .0215
    for c, s in ((cl, 1), (cr, -1)):
        ring = [(c[0] + s * .0015 + rad * math.cos(a), front + .10 * abs(rad * math.cos(a)) * (1 if s * math.cos(a) > 0 else -.4), c[2] - .0035 + rad * .96 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 40, endpoint=False)]
        made.append(tube("Rim", ring, .00105, wire, True))
        me = bpy.data.meshes.new("Lens"); me.from_pydata([(c[0], front - .001, c[2] - .0035)] + ring, [], [(0, i + 1, (i + 1) % 40 + 1) for i in range(40)]); me.materials.append(glass); o = bpy.data.objects.new("Lens", me); bpy.context.collection.objects.link(o); made.append(o)
        near = B[(np.abs(B[:, 2] - c[2]) < .012) & (s * B[:, 0] > 0) & (B[:, 1] > c[1] + .065) & (B[:, 1] < c[1] + .085)]
        ex = s * (np.abs(near[:, 0]).max() if len(near) else .075); a0 = np.array([c[0] + s * (rad + .0015), front + .002, c[2] + .004])
        made.append(tube("Arm", [a0, (ex * 1.0, front + .012, c[2] + .005), (ex * 1.02, c[1] + .055, c[2] + .004), (ex * .99, c[1] + .088, c[2] + .001), (ex * .97, c[1] + .100, c[2] - .016)], .0009, wire))
    m = (cl + cr) / 2; g = abs(cl[0] - cr[0]) / 2 - rad
    made.append(tube("Bridge", [(m[0] + x * g, front - .001 - .003 * (1 - x * x), m[2] + .002 + .0045 * (1 - x * x)) for x in np.linspace(-1, 1, 9)], .0011, wire))
    for o in made: glue(o, rig, "head")
    join("Dyer_glasses", made, obs)

def join(name, made, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in made: o.select_set(True)
    bpy.context.view_layer.objects.active = made[0]; bpy.ops.object.join(); made[0].name = name; obs[name.split("_")[1]] = made[0]

def satchel(rig, obs):
    pass

if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--render") + 1] if "--render" in sys.argv else None
    rig, obs = build(*(sys.argv[sys.argv.index("--hair") + 1:][:1] if "--hair" in sys.argv else ()))
    print({n: len(o.data.polygons) for n, o in obs.items()})
    if out:
        lights(); tag = sys.argv[sys.argv.index("--hair") + 1] if "--hair" in sys.argv else "x"
        scene((1.1, -3.6, 1.45), (0, 0, .92), 62, (620, 1000), 24, f"{out}/full_{tag}.png")
        scene((.28, -.95, 1.68), (0, -.02, 1.63), 85, (760, 760), 32, f"{out}/face_{tag}.png")
