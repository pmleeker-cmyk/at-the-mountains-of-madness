"""Movements for the RPG's Prof. Dyer, made by code: idle, walk, listen, talk and reach. He faces -Y; +X is his left."""
import math, bpy
from mathutils import Matrix, Vector
FPS = 30
STRIDE = 1.36                     # metres covered by one walk cycle; the game matches its playing speed to this
WALK_FRAMES = 30
sin, cos, pi = math.sin, math.cos, math.pi

def smooth(t): t = max(0, min(1, t)); return t * t * (3 - 2 * t)
def pulse(t, a, b, c, d): return smooth((t - a) / (b - a)) * (1 - smooth((t - c) / (d - c)))

class Poser:
    def __init__(self, rig):
        self.rig = rig; self.pb = rig.pose.bones; self.rest = {b.name: b.bone.matrix_local.copy() for b in self.pb}
        for b in self.pb: b.rotation_mode = "QUATERNION"
        self.ankle = {s: self.rest[f"foot.{s}"].to_translation() for s in "LR"}
    def clear(self):
        for b in self.pb: b.matrix_basis = Matrix()
        self.up()
    def up(self): bpy.context.view_layer.update()
    def turn(self, bone, axis, deg):
        if abs(deg) < 1e-4: return
        p = self.pb[bone]; h = p.head.copy()
        p.matrix = Matrix.Translation(h) @ Matrix.Rotation(math.radians(deg), 4, Vector(axis)) @ Matrix.Translation(-h) @ p.matrix; self.up()
    def twist(self, bone, deg): p = self.pb[bone]; self.turn(bone, (p.tail - p.head).normalized(), deg)
    def move(self, d): p = self.pb["root"]; p.matrix = Matrix.Translation(Vector(d)) @ p.matrix; self.up()
    def leg(self, s, target, pitch=0.0):
        """Put the ankle at a point, knee forward, and hold the foot at a pitch (degrees, toe down is positive)."""
        P = self.pb; T = Vector(target); ang = lambda v: math.atan2(v.y, -v.z)
        for _ in range(3):
            H, K, A = P[f"upperleg01.{s}"].head.copy(), P[f"lowerleg01.{s}"].head.copy(), P[f"foot.{s}"].head.copy()
            v, w = A - H, T - H
            self.turn(f"upperleg01.{s}", (0, 1, 0), math.degrees(math.atan2(v.x, -v.z) - math.atan2(w.x, -w.z)))
            H, K, A = P[f"upperleg01.{s}"].head.copy(), P[f"lowerleg01.{s}"].head.copy(), P[f"foot.{s}"].head.copy()
            l1, l2 = math.hypot((K - H).y, (K - H).z), math.hypot((A - K).y, (A - K).z); w = T - H
            d = min(math.hypot(w.y, w.z), (l1 + l2) * .9985)
            a1 = math.acos(max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))))
            self.turn(f"upperleg01.{s}", (1, 0, 0), math.degrees(ang(w) - a1 - ang(K - H)))
            K, A = P[f"lowerleg01.{s}"].head.copy(), P[f"foot.{s}"].head.copy()
            self.turn(f"lowerleg01.{s}", (1, 0, 0), math.degrees(ang(T - K) - ang(A - K)))
        f = P[f"foot.{s}"]; m = self.rest[f"foot.{s}"].copy(); m.translation = (0, 0, 0)
        f.matrix = Matrix.Translation(f.head.copy()) @ Matrix.Rotation(math.radians(pitch), 4, "X") @ m; self.up()
    def blink(self, k):
        for s in "LR": self.turn(f"orbicularis03.{s}", (1, 0, 0), 27 * k); self.turn(f"orbicularis04.{s}", (1, 0, 0), -5 * k)
    def look(self, yaw=0, nod=0, tilt=0):
        for b, k in (("neck01", .2), ("neck03", .25), ("head", .55)):
            self.turn(b, (0, 0, 1), yaw * k); self.turn(b, (1, 0, 0), nod * k); self.turn(b, (0, 1, 0), tilt * k)

def at_ease(p, t, sway=1.0):
    """The way he stands: weight on the right leg, left knee loose, breathing. t runs 0..1 over 8 seconds."""
    br = sin(4 * pi * t); sh = sin(2 * pi * t) * sway
    p.move((-.020 - .006 * sh, .004, -.0125 + .0010 * sh)); p.turn("root", (0, 1, 0), 1.6); p.turn("root", (0, 0, 1), -3)
    p.turn("spine04", (0, 1, 0), -1.4); p.turn("spine03", (1, 0, 0), .5 + .35 * br); p.turn("spine02", (1, 0, 0), 1.0 - .8 * br); p.turn("spine02", (0, 1, 0), -1.0)
    p.turn("neck01", (1, 0, 0), .5 * br)
    for s, k in (("L", 1), ("R", -1)):
        p.turn(f"clavicle.{s}", (0, 1, 0), -.9 * br * k); p.turn(f"upperarm01.{s}", (0, 1, 0), .5 * br * k)
    p.turn("upperarm01.L", (1, 0, 0), 2 + .6 * sh); p.turn("lowerarm01.L", (1, 0, 0), -7); p.turn("upperarm01.R", (1, 0, 0), 1 - .5 * sh); p.turn("lowerarm01.R", (1, 0, 0), -3)
    a = p.ankle; p.leg("R", a["R"]); p.leg("L", a["L"] + Vector((.014, -.045, 0)))

def idle(p, t):
    at_ease(p, t); p.look(5 * sin(2 * pi * t + .6), 1.5 * sin(4 * pi * t + 1), 0); p.blink(max(pulse(t, .20, .208, .212, .224), pulse(t, .66, .668, .672, .684)))

def listen(p, t):
    at_ease(p, t, .5); nod = 5 * (pulse(t, .50, .53, .535, .57) + .6 * pulse(t, .58, .61, .615, .65)); p.turn("spine02", (1, 0, 0), 1.5)
    p.look(1.5 * sin(2 * pi * t), 1 + nod, 3.5); p.blink(max(pulse(t, .12, .128, .132, .144), pulse(t, .52, .528, .532, .544), pulse(t, .85, .858, .862, .874)))
    for s, k in (("L", 1),): p.turn(f"lowerarm01.{s}", (1, 0, 0), -6)

def talk(p, t):
    at_ease(p, t, .7); g = .5 + .5 * sin(2 * pi * t - 1.2); q = sin(6 * pi * t)
    p.turn("upperarm01.R", (1, 0, 0), -10 - 7 * g); p.turn("upperarm01.R", (0, 1, 0), 3); p.turn("lowerarm01.R", (1, 0, 0), -52 - 16 * g - 4 * q); p.turn("lowerarm01.R", (0, 0, 1), 14 - 12 * g)
    p.twist("lowerarm02.R", 24 + 20 * g + 6 * q); p.turn("wrist.R", (1, 0, 0), 6 * q)
    p.turn("lowerarm01.L", (1, 0, 0), -6 - 4 * q)
    p.look(4 * sin(2 * pi * t + .4), 2 * sin(6 * pi * t + .5) - 1, 2 * sin(4 * pi * t)); p.turn("spine02", (0, 0, 1), 2 * sin(2 * pi * t))
    m = max(0, .55 * sin(2 * pi * 17 * t) + .45 * sin(2 * pi * 25 * t + .7)) * (1 - pulse(t, .44, .46, .50, .53)) * (1 - pulse(t, .93, .95, .985, .999))
    p.turn("jaw", (1, 0, 0), 6.5 * m); p.blink(max(pulse(t, .30, .308, .312, .324), pulse(t, .47, .478, .482, .494), pulse(t, .80, .808, .812, .824)))

def reach(p, t):
    k = pulse(t, .02, .38, .60, .98); at_ease(p, 0)
    a = p.ankle; p.move((0, -.05 * k, -.035 * k)); p.turn("spine04", (1, 0, 0), 8 * k); p.turn("spine02", (1, 0, 0), 9 * k); p.turn("spine02", (0, 0, 1), 9 * k)
    p.leg("R", a["R"]); p.leg("L", a["L"] + Vector((.014, -.045, 0)))
    p.turn("upperarm01.R", (1, 0, 0), -60 * k); p.turn("lowerarm01.R", (1, 0, 0), -16 * k - 26 * k * (1 - k)); p.twist("lowerarm02.R", 30 * k); p.turn("wrist.R", (1, 0, 0), 10 * k)
    for i in range(2, 6):
        for j in (1, 2): q = p.pb[f"finger{i}-{j}.R"]; d = (q.tail - q.head).normalized(); p.turn(f"finger{i}-{j}.R", d.cross(Vector((1, 0, 0))).normalized() if abs(d.x) < .95 else (1, 0, 0), 0)
    p.turn("upperarm01.L", (1, 0, 0), 8 * k); p.look(-8 * k, 12 * k, 0)

def foot_path(ph):
    """Where the ankle is, from its resting place, and the pitch of the foot: heel, flat, push off, swing."""
    ph %= 1; ST = .60; front = -STRIDE * ST * .47; h = .085
    def planted(q):
        y = front + STRIDE * q; th = -20 * (1 - smooth(q / .10)) + 46 * smooth((q - .34) / (ST - .34)) ** 1.25
        piv = -.135 if th > 0 else .045; r = math.radians(th); oy, oz = -piv, h                     # pivot on the ball, or on the heel
        return y + piv + oy * cos(r) - oz * sin(r), oy * sin(r) + oz * cos(r) - h, th
    if ph <= ST: return planted(ph)
    a, b = planted(ST), planted(0); u = (ph - ST) / (1 - ST); e = smooth(u) * .8 + u * .2
    return a[0] + (b[0] - a[0]) * e, a[1] * (1 - smooth(u * 1.5)) + b[1] * smooth(u) + .055 * sin(pi * min(1, u * 1.05)) ** 1.3, a[2] + (b[2] - a[2]) * smooth(u * 1.12)

def walk(p, t):
    c = 2 * pi * t; a = p.ankle                                     # the left heel lands at t = 0
    p.move((.016 * sin(c - .3), -.01, -.034 - .015 * cos(2 * c - .7))); p.turn("root", (1, 0, 0), 2); p.turn("root", (0, 0, 1), -5.5 * cos(c)); p.turn("root", (0, 1, 0), 1.8 * sin(c))
    p.turn("spine04", (0, 1, 0), -1.4 * sin(c)); p.turn("spine03", (0, 0, 1), 5 * cos(c)); p.turn("spine02", (0, 0, 1), 5.5 * cos(c)); p.turn("spine02", (1, 0, 0), 2)
    for s, k in (("L", 1), ("R", -1)):
        y, z, th = foot_path(t if s == "L" else t + .5); p.leg(s, a[s] + Vector((-.022 * k, y, z)), th)
        sw = cos(c - .25) * k                                       # the arm swings against the leg on its own side
        p.turn(f"upperarm01.{s}", (1, 0, 0), 2 + 17 * sw); p.turn(f"lowerarm01.{s}", (1, 0, 0), -13 + 8 * sw); p.turn(f"upperarm01.{s}", (0, 1, 0), -1.5 * k)
    p.look(-4 * cos(c) * .4, -2 + 1.0 * sin(2 * c), 0)

CLIPS = {"idle": (idle, 240, 4, True), "walk": (walk, WALK_FRAMES, 1, True), "listen": (listen, 240, 4, True), "talk": (talk, 240, 2, True), "reach": (reach, 42, 2, False)}

def make_all(rig, only=None):
    p = Poser(rig); hidden = []
    for o in bpy.data.objects:
        for m in getattr(o, "modifiers", []): m.show_viewport = False; hidden.append(m)
    rig.animation_data_create(); acts = {}
    for name, (fn, n, step, loop) in CLIPS.items():
        if only and name not in only: continue
        act = bpy.data.actions.new(name); act.use_fake_user = True; rig.animation_data.action = act; last = {}
        frames = list(range(0, n + 1, step))
        if name != "walk" and step > 1:                              # blinks are quick, so key them finely
            frames = sorted(set(frames) | {f for f in range(0, n + 1) if name in ("idle", "listen", "talk") and f % 2 == 0})
        for f in frames:
            p.clear(); fn(p, (f % n if loop else f) / n)
            for b in p.pb:
                q = b.rotation_quaternion.copy()
                if b.name in last and last[b.name].dot(q) < 0: q.negate(); b.rotation_quaternion = q
                last[b.name] = q; b.keyframe_insert("rotation_quaternion", frame=f)
                if b.name == "root": b.keyframe_insert("location", frame=f)
        acts[name] = act; print("movement", name, n / FPS, "s", len(frames), "keys")
    p.clear()
    for m in hidden: m.show_viewport = True
    return acts
