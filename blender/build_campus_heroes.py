"""
Small sculpted hero props that dress the campus rooms (prop_campus_*.glb).

Each prop faces +z (the camera), stands on y = 0 and is centred on x = 0.
"""

import math

from campus_palette import M
from northwing_kit import Kit


# ---------------------------------------------------------------------------
def build_mail_tray(out_path):
    """Brass correspondence tray for the Study desk: a galleried tray on ball feet holding three
    envelopes under red wax seals, with a paper knife laid across it.
    Footprint 0.36 x 0.26 (z -0.13..0.13); 0.11 tall."""
    k = Kit()
    k.uv_scale = 6.0
    brass = M("Brass")
    paper = M("Paper")
    k.box((0.36, 0.008, 0.26), (0.0, 0.022, 0.0), brass, bevel=0.003, name="TrayBase")
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.sphere(0.011, (sx * 0.160, 0.011, sz * 0.110), brass, segs=8, rings=6, name="BallFoot")
            k.cyl(0.005, 0.005, 0.046, (sx * 0.172, 0.049, sz * 0.122), brass, segs=6, name="CornerPost")
            k.sphere(0.008, (sx * 0.172, 0.078, sz * 0.122), brass, segs=8, rings=6, name="Finial")
    # the gallery: a rail round the top on a row of slender balusters, open at the front
    rail = [(-0.172, 0.070, 0.122), (-0.172, 0.070, -0.122), (0.172, 0.070, -0.122), (0.172, 0.070, 0.122)]
    k.tube(rail, 0.0045, brass, segs=6, name="GalleryRail")
    for i in range(1, 8):
        k.cyl(0.0028, 0.0028, 0.044, (-0.172 + 0.043 * i, 0.048, -0.122), brass, segs=5, name="Baluster")
    for i in range(1, 5):
        for sx in (-1, 1):
            k.cyl(0.0028, 0.0028, 0.044, (sx * 0.172, 0.048, -0.122 + 0.049 * i), brass, segs=5, name="Baluster")
    # three letters, each a little askew on the one below
    letters = [(-0.012, 0.030, 0.004, 7.0), (0.016, 0.036, -0.008, -11.0), (-0.004, 0.042, 0.010, 3.0)]
    for i, (lx, ly, lz, yaw) in enumerate(letters):
        k.box((0.250, 0.005, 0.160), (lx, ly, lz), paper, bevel=0.0015, rot=(0, yaw, 0), name="Envelope")
        ca, sa = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        # the flap's two creases meet at the seal
        for sx in (-1, 1):
            ex, ez = sx * 0.060, -0.038
            k.box((0.135, 0.0012, 0.003), (lx + ex * ca + ez * sa, ly + 0.0032, lz - ex * sa + ez * ca), M("Ivory"), bevel=0.0,
                  rot=(0, yaw - sx * 31.0, 0), name="FlapCrease")
        k.lathe([(0.0, 0.0), (0.017, 0.0), (0.019, 0.002), (0.012, 0.0045), (0.0, 0.005)], (lx, ly + 0.0026, lz), M("BookRed"), segs=10,
                name="WaxSeal")
    # a postcard propped against the back rail, and a silver paper knife with an ebony handle
    k.box((0.150, 0.100, 0.003), (0.085, 0.074, -0.108), M("Ivory"), bevel=0.001, rot=(-14, 0, 4), name="Postcard")
    k.box((0.150, 0.003, 0.016), (-0.035, 0.050, 0.070), M("Silver"), bevel=0.001, rot=(0, 24, 0), name="KnifeBlade")
    k.cyl(0.007, 0.006, 0.075, (0.062, 0.050, 0.026), M("Ebony"), segs=8, rot=(0, 24, 90), name="KnifeHandle")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_armillary(out_path):
    """Brass armillary sphere on a turned ebony stand: horizon ring on four scrolled arms, meridian,
    equator, tropics and a tilted ecliptic band round a small Earth on its polar axis.
    Footprint 0.42 x 0.42; 0.58 tall."""
    k = Kit()
    k.uv_scale = 5.0
    brass = M("Brass")
    gilt = M("Gilt")
    stand = [(0.0, 0.0), (0.120, 0.0), (0.126, 0.010), (0.112, 0.024), (0.060, 0.034), (0.034, 0.050), (0.026, 0.078),
             (0.040, 0.096), (0.042, 0.112), (0.022, 0.128), (0.018, 0.170), (0.030, 0.186), (0.024, 0.200), (0.0, 0.204)]
    k.lathe(stand, (0.0, 0.0, 0.0), M("Ebony"), segs=18, name="Stand")
    k.torus(0.118, 0.006, (0.0, 0.012, 0.0), brass, segs=20, tube=6, name="FootRing")
    cy = 0.385  # centre of the sphere
    r = 0.170
    # four scrolled arms carry the horizon ring
    for i in range(4):
        a = math.tau * i / 4 + math.pi / 4
        dx, dz = math.cos(a), math.sin(a)
        arm = [(dx * 0.018, 0.196, dz * 0.018), (dx * 0.090, 0.215, dz * 0.090), (dx * 0.165, 0.290, dz * 0.165), (dx * (r + 0.020), cy, dz * (r + 0.020))]
        k.tube(arm, 0.006, brass, segs=6, name="Arm")
    k.torus(r + 0.020, 0.0085, (0.0, cy, 0.0), brass, segs=32, tube=8, name="HorizonRing")
    # the sphere of rings, tipped to Arkham's latitude and turned a little to the camera
    tilt = (0.0, 24.0, 47.0)
    k.torus(r, 0.0065, (0.0, cy, 0.0), brass, rot=(90.0, tilt[1], tilt[2]), segs=32, tube=8, name="Meridian")
    k.torus(r, 0.0055, (0.0, cy, 0.0), brass, rot=(0.0, tilt[1], tilt[2]), segs=32, tube=8, name="Equator")
    k.torus(r * 0.996, 0.0085, (0.0, cy, 0.0), gilt, rot=(23.4, tilt[1], tilt[2]), segs=32, tube=6, name="Ecliptic")
    ca, sa = math.cos(math.radians(tilt[2])), math.sin(math.radians(tilt[2]))
    cyaw, syaw = math.cos(math.radians(tilt[1])), math.sin(math.radians(tilt[1]))
    # the axis the rings turn on: "up" for the tilted sphere
    ax = (-sa * cyaw, ca, sa * syaw)
    for sign, lat in ((1, 23.4), (-1, 23.4), (1, 66.6), (-1, 66.6)):
        off = math.sin(math.radians(lat)) * r * sign
        rr = math.cos(math.radians(lat)) * r
        k.torus(rr, 0.0045, (ax[0] * off, cy + ax[1] * off, ax[2] * off), brass, rot=(0.0, tilt[1], tilt[2]), segs=24, tube=6, name="Parallel")
    k.cyl(0.004, 0.004, r * 2.16, (0.0, cy, 0.0), brass, segs=6, rot=(0.0, tilt[1], tilt[2]), name="PolarAxis")
    for sign in (1, -1):
        k.sphere(0.011, (ax[0] * r * 1.08 * sign, cy + ax[1] * r * 1.08 * sign, ax[2] * r * 1.08 * sign), brass, segs=8, rings=6, name="PoleFinial")
    k.sphere(0.034, (0.0, cy, 0.0), M("GlobeMap"), segs=14, rings=10, name="Earth")
    return k.finish(out_path)


# ---------------------------------------------------------------------------
def build_library_ladder(out_path):
    """Rolling library ladder: oak stiles and nine rungs leaning back to a brass rail, with brass hooks
    and rollers at the top and iron-tyred wheels at the foot. Stands on z = 0 at its feet and leans
    back to z = -0.62 at the rail. Footprint 0.52 x 0.70; 2.62 tall."""
    k = Kit()
    k.uv_scale = 3.0
    oak = M("Oak")
    brass = M("Brass")
    height = 2.50
    lean_z = -0.56
    length = math.hypot(height, lean_z)
    pitch = math.degrees(math.atan2(-lean_z, height))  # stiles lean back from the vertical by this much
    half_w = 0.215
    for sx in (-1, 1):
        k.box((0.045, length, 0.075), (sx * half_w, 0.06 + height * 0.5, lean_z * 0.5), oak, bevel=0.010, rot=(-pitch, 0, 0), name="Stile")
        # foot wheel in a brass fork
        k.cyl(0.050, 0.050, 0.022, (sx * half_w, 0.050, 0.030), M("Iron"), segs=14, rot=(0, 0, 90), name="FootWheel")
        k.cyl(0.016, 0.016, 0.034, (sx * half_w, 0.050, 0.030), brass, segs=8, rot=(0, 0, 90), name="WheelHub")
        k.box((0.060, 0.090, 0.012), (sx * half_w, 0.085, 0.072), brass, bevel=0.003, rot=(-pitch, 0, 0), name="WheelFork")
        # hook and roller that ride the rail
        top_y = 0.06 + height
        hook = [(sx * half_w, top_y - 0.10, lean_z + 0.050), (sx * half_w, top_y + 0.045, lean_z + 0.020), (sx * half_w, top_y + 0.070, lean_z - 0.040),
                (sx * half_w, top_y + 0.020, lean_z - 0.075)]
        k.tube(hook, 0.011, brass, segs=6, name="RailHook")
        k.cyl(0.026, 0.026, 0.030, (sx * half_w, top_y + 0.012, lean_z - 0.040), brass, segs=12, rot=(0, 0, 90), name="RailRoller")
    for i in range(9):
        t = (i + 0.8) / 9.6
        k.box((half_w * 2.0, 0.026, 0.085), (0.0, 0.06 + height * t, lean_z * t + 0.006), oak, bevel=0.008, name="Rung")
        # brass tread strip on the nose of each rung
        k.box((half_w * 2.0 - 0.05, 0.004, 0.018), (0.0, 0.06 + height * t + 0.014, lean_z * t + 0.040), brass, bevel=0.001, name="TreadStrip")
    # iron tie rods under the second and seventh rungs
    for i in (1, 6):
        t = (i + 0.8) / 9.6
        k.cyl(0.005, 0.005, half_w * 2.0 + 0.07, (0.0, 0.06 + height * t - 0.030, lean_z * t - 0.010), M("Iron"), segs=6, rot=(0, 0, 90), name="TieRod")
    # the length of rail it hangs from, on two wall brackets
    k.cyl(0.014, 0.014, 0.90, (0.0, 0.06 + height + 0.012, lean_z - 0.040), brass, segs=10, rot=(0, 0, 90), name="Rail")
    for sx in (-1, 1):
        k.sphere(0.019, (sx * 0.45, 0.06 + height + 0.012, lean_z - 0.040), brass, segs=8, rings=6, name="RailEnd")
        k.tube([(sx * 0.38, 0.06 + height + 0.012, lean_z - 0.040), (sx * 0.38, 0.06 + height - 0.020, lean_z - 0.075), (sx * 0.38, 0.06 + height - 0.020, lean_z - 0.120)],
               0.008, brass, segs=6, name="RailBracket")
    return k.finish(out_path)
