class_name TownBuilder
extends RefCounted
## Scenery for the two New England expeditions: decaying coastal Innsmouth (Chapter V) and
## autumn Dunwich (Chapter VI). Each 16 m zone gets its own ground, a painted backdrop for the
## far distance, and sculpted props from the prop_innsmouth_* / prop_dunwich_* kits.
##
## Everything stands behind the walking lane (front faces at z <= PROP_FRONT_Z) and nothing here
## is solid: platforms, hotspots, hazards and cover are built elsewhere and are left untouched.

const BAY := 16.0
const PROP_FRONT_Z := -1.2 # nothing built here comes nearer the camera than this
const BACKDROP_Z := -7.4
const BACKDROP_H := 9.6
const GROUND_Y := 0.004

const ZONES: Array[String] = [
	"innsmouth_square", "innsmouth_gilman", "innsmouth_wharf", "innsmouth_reef",
	"dunwich_store", "dunwich_farm", "dunwich_glen", "dunwich_altar",
]

static var _scenes: Dictionary = {}
static var _tex: Dictionary = {}
static var _mats: Dictionary = {}


static func handles(ztype: String) -> bool:
	return ztype in ZONES


## Rain for Innsmouth, falling leaves for Dunwich, nothing under a roof.
static func weather_for(chapter: int, indoor: bool) -> String:
	if indoor:
		return ""
	if chapter == 5:
		return "rain"
	if chapter == 6:
		return "leaves"
	return ""


## Sky colour, ambient energy, fog density, sun energy and sun colour for a town zone.
static func mood(ztype: String) -> Dictionary:
	match ztype:
		"innsmouth_gilman":
			return {"bg": Color(0.030, 0.024, 0.020), "ambient": 0.62, "fog": 0.012, "sun": 0.08, "sun_color": Color(0.90, 0.72, 0.46), "rim": 0.26, "rim_color": Color(0.80, 0.62, 0.40)}
		"dunwich_farm":
			return {"bg": Color(0.022, 0.018, 0.022), "ambient": 0.54, "fog": 0.017, "sun": 0.10, "sun_color": Color(0.70, 0.62, 0.80), "rim": 0.28, "rim_color": Color(0.62, 0.50, 0.74)}
		"dunwich_altar":
			return {"bg": Color(0.085, 0.050, 0.085), "ambient": 0.20, "fog": 0.014, "sun": 0.38, "sun_color": Color(0.90, 0.66, 0.66), "rim": 0.48, "rim_color": Color(0.66, 0.44, 0.82)}
	if ztype.begins_with("innsmouth_"):
		return {"bg": Color(0.030, 0.056, 0.084), "ambient": 0.19, "fog": 0.019, "sun": 0.30, "sun_color": Color(0.64, 0.74, 0.88), "rim": 0.42, "rim_color": Color(0.36, 0.58, 0.76)}
	return {"bg": Color(0.105, 0.068, 0.052), "ambient": 0.21, "fog": 0.013, "sun": 0.44, "sun_color": Color(1.0, 0.76, 0.56), "rim": 0.40, "rim_color": Color(0.70, 0.46, 0.62)}


## Colour of the deep ground under a town chapter (seen only at the very edges).
static func bedrock_color(chapter: int) -> Color:
	return Color(0.045, 0.060, 0.062) if chapter == 5 else Color(0.075, 0.058, 0.042)


static func _hash(a: float, b: float) -> float:
	var v: float = sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - floorf(v)


static func _scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		_scenes[model] = load("res://assets/models/%s.glb" % model) as PackedScene
	return _scenes[model]


## Stand one kit model in the bay. `mirror` flips it left to right so repeats do not look stamped.
static func _place(root: Node3D, model: String, pos: Vector3, yaw_deg: float = 0.0, scl: float = 1.0, mirror: bool = false) -> Node3D:
	var scene := _scene(model)
	if scene == null:
		push_warning("Town model missing: %s" % model)
		return null
	var inst := scene.instantiate() as Node3D
	inst.name = "Town_" + model
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3(-scl if mirror else scl, scl, scl)
	inst.set_meta("town_model", model)
	root.add_child(inst)
	return inst


static func _surface(key: String, color: Color, rough: float, tex: Texture2D = null, tiles: Vector2 = Vector2.ONE, normal: Texture2D = null, normal_scale: float = 0.5, lift: float = 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = tex
	m.roughness = rough
	m.metallic_specular = 0.30 if rough < 0.5 else 0.10
	m.uv1_scale = Vector3(tiles.x, tiles.y, 1.0)
	if normal != null:
		m.normal_enabled = true
		m.normal_texture = normal
		m.normal_scale = normal_scale
	if lift > 0.0:
		# indoor surfaces carry a little light of their own, so a corridor reads even where the lamps do not reach
		m.emission_enabled = true
		m.emission = color
		m.emission_texture = tex
		m.emission_energy_multiplier = lift
	_mats[key] = m
	return m


static func _mesh(root: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, part: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if part != "":
		mi.set_meta("town_part", part)
	root.add_child(mi)
	return mi


static func _box(root: Node3D, size: Vector3, pos: Vector3, mat: Material, part: String = "", rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mesh(root, bm, mat, pos, rot_deg, part)


static func _ground(root: Node3D, mat: Material) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(BAY + 0.02, 14.4)
	_mesh(root, pm, mat, Vector3(0.0, GROUND_Y, -0.4), Vector3.ZERO, "Ground")


static func _glow(root: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.position = pos
	l.set_meta("town_part", "Glow")
	root.add_child(l)


## A soft round blob, white fading to nothing: the mask for puddles, grime, halos and light pools.
static func _blob() -> ImageTexture:
	if _tex.has("_blob"):
		return _tex["_blob"]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		for x in range(n):
			var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 31.5
			# a ragged rim, so no two patches read as the same perfect disc
			d += 0.10 * sin(atan2(float(y) - 31.5, float(x) - 31.5) * 5.0) * d
			var a := smoothstep(1.0, 0.35, d)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex["_blob"] = tex
	return tex


## Standing water or slime lying flat on the ground: dark, with a hard wet shine. Not solid.
static func _wet_patch(root: Node3D, x: float, z: float, size: Vector2, color: Color, rough: float, part: String, yaw_deg: float = 0.0) -> void:
	var key := "wet_%s_%.2f" % [color.to_html(), rough]
	var m: StandardMaterial3D = _mats.get(key)
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_color = color
		m.albedo_texture = _blob()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = rough
		m.metallic_specular = 1.0
		m.metallic = 0.35
		_mats[key] = m
	var pm := PlaneMesh.new()
	pm.size = size
	_mesh(root, pm, m, Vector3(x, GROUND_Y + 0.010, z), Vector3(0.0, yaw_deg, 0.0), part)


## Soft alpha-feathered ground shadow/transition strip straddling a bay join so
## adjacent floor surfaces blend without a sharp diagonal edge in Forward+.
static func _seam_blend(root: Node3D, x: float, color: Color, width: float = 3.4) -> void:
	var key := "seam_%s" % color.to_html()
	var m: StandardMaterial3D = _mats.get(key)
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_color = color
		m.albedo_texture = _blob()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.96
		m.metallic_specular = 0.04
		_mats[key] = m
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, 9.6)
	_mesh(root, pm, m, Vector3(x, GROUND_Y + 0.012, 0.0), Vector3.ZERO, "SeamBlend")


## A soft additive glow painted in the air or on the ground. It lights nothing and costs no light.
static func _halo(root: Node3D, pos: Vector3, size: Vector2, color: Color, part: String, flat: bool = false) -> void:
	var key := "halo_%s" % color.to_html()
	var m: StandardMaterial3D = _mats.get(key)
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_color = color
		m.albedo_texture = _blob()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
		_mats[key] = m
	if flat:
		var pm := PlaneMesh.new()
		pm.size = size
		_mesh(root, pm, m, pos, Vector3.ZERO, part)
	else:
		var qm := QuadMesh.new()
		qm.size = size
		_mesh(root, qm, m, pos, Vector3.ZERO, part)


## Fallen leaves, bright on dark: a tiling scatter of amber, rust and ochre over the bare earth.
static func leaf_litter() -> ImageTexture:
	if _tex.has("_litter"):
		return _tex["_litter"]
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.30, 0.16, 0.06, 0.0))
	var tones: Array[Color] = [Color(0.86, 0.50, 0.11), Color(0.66, 0.20, 0.07), Color(0.80, 0.64, 0.20), Color(0.42, 0.19, 0.07)]
	for i in range(1500):
		var fi := float(i)
		var cx := _hash(fi, 1.0) * float(n)
		var cy := _hash(fi, 2.0) * float(n)
		# leaves drift into windrows instead of lying evenly
		if 0.5 + 0.5 * sin(cx * 0.0491 + sin(cy * 0.0736) * 2.0) < 0.25 + _hash(fi, 3.0) * 0.75:
			continue
		var ang := _hash(fi, 4.0) * PI
		var ln := 3.6 + _hash(fi, 5.0) * 4.0
		var wd := ln * (0.42 + 0.2 * _hash(fi, 6.0))
		var col: Color = tones[int(_hash(fi, 7.0) * 3.999)]
		col = col.darkened(_hash(fi, 8.0) * 0.45) # older leaves have gone dark and wet
		var ca := cos(ang)
		var sa := sin(ang)
		var r := int(ceil(ln)) + 1
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var u := (float(dx) * ca + float(dy) * sa) / ln
				var v := (-float(dx) * sa + float(dy) * ca) / wd
				var d := u * u + v * v
				if d <= 1.0:
					# a dark midrib down each leaf
					var c := col.darkened(0.22) if absf(v) < 0.14 else col
					c.a = 1.0
					img.set_pixel(posmod(int(cx) + dx, n), posmod(int(cy) + dy, n), c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex["_litter"] = tex
	return tex


static func _litter(root: Node3D, z0: float, z1: float, tiles_x: float) -> void:
	var m: StandardMaterial3D = _mats.get("leaf_litter")
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_texture = leaf_litter()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA # blended, so far drifts soften into a russet wash instead of speckling
		m.roughness = 0.88
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true # so the scatter runs on unbroken from one zone into the next
		m.uv1_scale = Vector3.ONE * (1.0 / 4.6)
		_mats["leaf_litter"] = m
	var pm := PlaneMesh.new()
	pm.size = Vector2(BAY + 0.02, absf(z1 - z0))
	_mesh(root, pm, m, Vector3(0.0, GROUND_Y + 0.008, (z0 + z1) * 0.5), Vector3.ZERO, "LeafLitter")


## The pale dusk caught in the mist behind a standing stone, so its outline is cut clear of the hill.
static func _stone_rim(root: Node3D, stone: Node3D, color: Color) -> void:
	if stone == null:
		return
	var sc := absf(stone.scale.y)
	_halo(root, stone.position + Vector3(0.12 * signf(stone.scale.x), 2.0 * sc, -0.75), Vector2(3.6, 5.6) * sc, color, "StoneRim")


# ----------------------------------------------------------------------------
# Painted backdrops
# ----------------------------------------------------------------------------

## Height (0..1 up the picture) of a row of sagging gambrel roofs at u, for a street of `count` houses.
static func _roofline(u: float, count: int, base: float, rise: float, seed_value: float) -> float:
	var f := u * float(count)
	var i := floorf(f)
	var t := f - i
	var tall := base + rise * (0.35 + 0.65 * _hash(i, seed_value))
	var sag := (_hash(i, seed_value + 3.0) - 0.5) * 0.02
	# gambrel: steep lower slopes, shallow upper slopes, a gap of sky between houses
	var d := absf(t - 0.5) * 2.0
	if d > 0.86:
		return base * 0.55
	var roof := tall - maxf(0.0, d - 0.42) * rise * 0.95 - minf(d, 0.42) * rise * 0.28
	return roof + sag * (1.0 - d)


static func _hills(u: float, base: float, rise: float, seed_value: float) -> float:
	return base + rise * (0.5 + 0.30 * sin(u * 5.1 + seed_value) + 0.14 * sin(u * 11.7 + seed_value * 2.3) + 0.06 * sin(u * 27.0 + seed_value * 0.7))


## The far distance behind one zone, painted once and kept.
static func backdrop(ztype: String) -> ImageTexture:
	if _tex.has(ztype):
		return _tex[ztype]
	var w := 512
	var h := 300
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var coastal := ztype.begins_with("innsmouth_")
	var sky_top_base := Color(0.020, 0.045, 0.060) if coastal else Color(0.070, 0.050, 0.085)
	var sky_low_base := Color(0.110, 0.200, 0.200) if coastal else Color(0.560, 0.300, 0.150)
	var far_col_base := Color(0.050, 0.095, 0.105) if coastal else Color(0.180, 0.110, 0.095)
	var near_col := Color(0.018, 0.034, 0.040) if coastal else Color(0.060, 0.040, 0.034)
	var altar_sky_top := Color(0.040, 0.026, 0.070)
	var altar_sky_low := Color(0.420, 0.180, 0.300)
	var altar_far_col := Color(0.130, 0.075, 0.130)
	for x in range(w):
		var u := float(x) / float(w - 1)
		# features taper to the plain sky at both edges so neighbouring zones join without a seam
		var edge := smoothstep(0.0, 0.07, u) * smoothstep(1.0, 0.93, u)
		# Sentinel Hill's bruised violet sky blooms smoothly across the central crown and blends
		# symmetrically back to Dunwich's autumn-dusk sky at both edges (zero vertical seam)
		var altar_blend := smoothstep(0.0, 0.24, u) * smoothstep(1.0, 0.76, u) if ztype == "dunwich_altar" else 0.0
		var sky_top := sky_top_base.lerp(altar_sky_top, altar_blend)
		var sky_low := sky_low_base.lerp(altar_sky_low, altar_blend)
		var far_col := far_col_base.lerp(altar_far_col, altar_blend)
		var far_h := 0.0
		var near_h := 0.0
		var sea_h := 0.0
		match ztype:
			"innsmouth_square":
				far_h = _roofline(u, 9, 0.30, 0.16, 2.0)
				near_h = _roofline(u + 0.031, 5, 0.22, 0.24, 7.0)
				# the Esoteric Order's steeple
				var sd := absf(u - 0.71)
				if sd < 0.030:
					far_h = maxf(far_h, 0.74 - sd * 9.0)
			"innsmouth_wharf":
				sea_h = 0.30
				far_h = 0.30 + 0.05 * maxf(0.0, sin(u * 9.0 + 1.0)) * maxf(0.0, sin(u * 3.0)) # warehouses along the far shore
				near_h = 0.0
			"innsmouth_reef":
				sea_h = 0.34
				# Devil's Reef: a long black line of rock a mile and a half out
				far_h = 0.34 + 0.035 * maxf(0.0, 1.0 - absf(u - 0.56) * 4.2) * (0.55 + 0.45 * _hash(floorf(u * 60.0), 4.0))
			"dunwich_store":
				far_h = _hills(u, 0.34, 0.20, 1.0)
				near_h = _hills(u, 0.20, 0.14, 4.0)
			"dunwich_glen":
				far_h = _hills(u, 0.42, 0.26, 2.6)
				near_h = _hills(u, 0.28, 0.20, 6.1) + 0.03 * _hash(floorf(u * 90.0), 9.0) # a ragged wooded slope
			"dunwich_altar":
				far_h = _hills(u, 0.22, 0.14, 5.0)
				near_h = 0.10 + 0.30 * maxf(0.0, 1.0 - pow(absf(u - 0.5) * 1.9, 2.0)) # the round crown of Sentinel Hill
			_:
				pass
		far_h *= edge if sea_h == 0.0 else 1.0
		near_h *= edge
		for y in range(h):
			var v := 1.0 - float(y) / float(h - 1) # 0 at the bottom, 1 at the top
			var c := sky_low.lerp(sky_top, pow(clampf((v - 0.16) / 0.84, 0.0, 1.0), 0.62))
			# torn cloud
			var cloud := sin(u * 13.0 + v * 6.0) * sin(u * 5.0 - v * 17.0 + 1.3)
			if cloud > 0.35 and v > 0.45:
				c = c.lerp(sky_top.lightened(0.10), (cloud - 0.35) * 0.9)
			if not coastal and v > 0.55 and _hash(float(x), float(y)) > 0.9965:
				c = c.lerp(Color(0.95, 0.90, 0.80), 0.75) # the first stars over the hills
			if coastal and ztype != "innsmouth_square":
				# a low moon behind the murk
				var md := Vector2((u - 0.30) * float(w) / float(h), v - 0.70).length()
				c = c.lerp(Color(0.62, 0.74, 0.70), clampf(1.0 - md / 0.20, 0.0, 1.0) * 0.55)
			if v < far_h:
				c = far_col.lerp(far_col.darkened(0.35), clampf((far_h - v) / 0.25, 0.0, 1.0))
			if sea_h > 0.0 and v < sea_h:
				var swell := 0.5 + 0.5 * sin(u * 70.0 + v * 260.0 + sin(v * 40.0) * 3.0)
				c = Color(0.020, 0.060, 0.070).lerp(Color(0.090, 0.190, 0.190), swell * clampf(v / sea_h, 0.0, 1.0) * 0.55)
				var moon_path := clampf(1.0 - absf(u - 0.30) * 9.0, 0.0, 1.0) * swell
				c = c.lerp(Color(0.50, 0.66, 0.62), moon_path * 0.45)
			if v < near_h:
				c = near_col
			img.set_pixel(x, y, c)
	# a few lit windows in the nearer houses, and bare trees on the nearer hills
	if ztype == "innsmouth_square":
		for i in range(7):
			var wx := int(_hash(float(i), 21.0) * float(w - 40)) + 20
			var wy := h - int((0.10 + _hash(float(i), 22.0) * 0.14) * float(h))
			# gaslight, warm against the sea-green murk (it was a sickly yellow-green)
			img.fill_rect(Rect2i(wx - 1, wy - 1, 7, 9), Color(0.30, 0.20, 0.10))
			img.fill_rect(Rect2i(wx, wy, 5, 7), Color(0.98, 0.64, 0.26))
	elif ztype == "innsmouth_wharf":
		# a few lamps still burning in the warehouses across the harbour, each trailing on the black water
		for i in range(6):
			var hu := 0.10 + 0.80 * _hash(float(i), 41.0)
			var hx := int(hu * float(w))
			var hy := h - int((0.305 + 0.03 * _hash(float(i), 42.0)) * float(h))
			img.fill_rect(Rect2i(hx, hy, 3, 3), Color(1.0, 0.66, 0.28))
			for t in range(16):
				if t % 3 == 2:
					continue
				var trail := img.get_pixel(hx + 1, hy + 6 + t)
				img.fill_rect(Rect2i(hx + (t % 2), hy + 6 + t, 2, 1), trail.lerp(Color(0.90, 0.52, 0.20), 0.55 * (1.0 - float(t) / 16.0)))
	elif ztype in ["dunwich_store", "dunwich_glen"]:
		for i in range(9):
			var tu := 0.08 + 0.84 * _hash(float(i), 31.0)
			var base_v := _hills(tu, 0.20 if ztype == "dunwich_store" else 0.28, 0.14 if ztype == "dunwich_store" else 0.20, 4.0 if ztype == "dunwich_store" else 6.1)
			var tx := int(tu * float(w))
			var ty := h - int(base_v * float(h))
			var th := 14 + int(_hash(float(i), 32.0) * 16.0)
			img.fill_rect(Rect2i(tx, ty - th, 2, th), near_col)
			for b in range(5):
				var by := ty - th + 2 + b * 3
				var reach := 3 + int(_hash(float(i), float(b)) * 6.0)
				img.fill_rect(Rect2i(tx - reach, by - (b % 2), reach * 2, 1), near_col)
	elif ztype == "dunwich_altar":
		# the stones on the crown, tiny against the sky
		for i in range(7):
			var su := 0.39 + 0.035 * float(i)
			var sv := 0.10 + 0.30 * maxf(0.0, 1.0 - pow(absf(su - 0.5) * 1.9, 2.0))
			var sx0 := int(su * float(w))
			var sy0 := h - int(sv * float(h)) - 7 - (i % 3) * 2
			img.fill_rect(Rect2i(sx0, sy0, 3, 8 + (i % 3) * 2), near_col)
			# a hair of dusk light down the sunward edge of each far stone, so the ring reads against the sky
			img.fill_rect(Rect2i(sx0 + 3, sy0, 1, 8 + (i % 3) * 2), Color(0.66, 0.34, 0.44))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex[ztype] = tex
	return tex


static func _backdrop(root: Node3D, ztype: String) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = backdrop(ztype)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = false
	var qm := QuadMesh.new()
	qm.size = Vector2(BAY + 0.02, BACKDROP_H)
	_mesh(root, qm, m, Vector3(0.0, BACKDROP_H * 0.5 - 0.3, BACKDROP_Z), Vector3.ZERO, "Backdrop")


# ----------------------------------------------------------------------------
# Zones
# ----------------------------------------------------------------------------

## The scenery for one zone, centred on cx. `index` is the zone's place in the chapter.
static func build_bay(cx: float, ztype: String, index: int) -> Node3D:
	var root := Node3D.new()
	root.name = "TownBay_%s" % ztype
	root.position = Vector3(cx, 0.0, 0.0)
	root.set_meta("town_zone", ztype)
	root.set_meta("zone_index", index)
	match ztype:
		"innsmouth_square":
			_build_square(root)
		"innsmouth_gilman":
			_build_gilman(root)
		"innsmouth_wharf":
			_build_wharf(root)
		"innsmouth_reef":
			_build_reef(root)
		"dunwich_store":
			_build_store(root)
		"dunwich_farm":
			_build_farm(root)
		"dunwich_glen":
			_build_glen(root)
		"dunwich_altar":
			_build_altar(root)
	return root


static func _cobbles() -> StandardMaterial3D:
	# v5.4: darker and far slicker (roughness was 0.36), so every lamp and the sky's last light lie on the stones
	var m := _surface("cobbles", Color(0.28, 0.36, 0.38), 0.18, CampusTextures.flagstone(), Vector2(BAY / 1.6, 9.0), CampusTextures.flagstone_normal(), 1.15)
	m.metallic_specular = 0.78
	return m


## A crooked field-stone chimney: courses that slip further out of true as they climb. Stands behind
## a house front (never in the lane) and is not solid.
static func _crooked_chimney(root: Node3D, base: Vector3, height: float, lean: float) -> void:
	var stone := _earth("chimney_stone", Color(0.30, 0.27, 0.25))
	var y := 0.0
	var i := 0
	while y < height:
		var fi := float(i)
		var ch := 0.34 + 0.16 * _hash(fi, 81.0)
		var t := y / height
		var w := 0.86 - 0.26 * t
		var off := lean * t * t + 0.07 * sin(fi * 2.3)
		_box(root, Vector3(w, ch + 0.02, 0.62 - 0.14 * t), base + Vector3(off, y + ch * 0.5, 0.0), stone, "CrookedChimney", Vector3(0.0, 9.0 * (_hash(fi, 82.0) - 0.5), lean * 14.0 * t + 5.0 * (_hash(fi, 83.0) - 0.5)))
		y += ch
		i += 1
	_box(root, Vector3(0.74, 0.12, 0.66), base + Vector3(lean + 0.03, height + 0.05, 0.0), stone, "CrookedChimney", Vector3(0.0, 0.0, lean * 16.0))


## Rain standing in the worn hollows of the paving.
static func _puddles(root: Node3D, seed_value: float, count: int) -> void:
	for i in range(count):
		var fi := float(i)
		var px := -7.2 + 14.4 * (fi + 0.2 + 0.6 * _hash(fi, seed_value)) / float(count)
		var pz := -2.1 + 4.6 * _hash(fi, seed_value + 1.0)
		_wet_patch(root, px, pz, Vector2(1.2 + 1.1 * _hash(fi, seed_value + 2.0), 0.5 + 0.5 * _hash(fi, seed_value + 3.0)), Color(0.060, 0.095, 0.105, 0.55), 0.03, "Puddle", 40.0 * (_hash(fi, seed_value + 4.0) - 0.5))


## The warm spill of a lit window or lamp: a halo in the wet air and a pool on the ground below it.
static func _gaslight(root: Node3D, pos: Vector3, ground_z: float, strength: float = 1.0) -> void:
	_halo(root, pos, Vector2(2.6, 2.6), Color(1.0, 0.62, 0.26, 0.30 * strength), "GasHalo")
	_halo(root, Vector3(pos.x, GROUND_Y + 0.016, ground_z), Vector2(4.2, 2.4), Color(1.0, 0.56, 0.22, 0.20 * strength), "GasPool", true)


static func _earth(key: String, color: Color, lift: float = 0.0) -> StandardMaterial3D:
	return _surface(key, color, 0.95, CampusTextures.stone_mottle(), Vector2(5.0, 4.5), CampusTextures.stone_normal(), 0.7, lift)


static func _planks(key: String, color: Color, rough: float, lift: float = 0.0) -> StandardMaterial3D:
	return _surface(key, color, rough, StudyTextures.get_plank_floor_albedo(), Vector2(BAY / 2.0, 7.2), StudyTextures.get_wood_normal(), 0.5, lift)


static func _cyl(root: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, part: String = "", rot_deg: Vector3 = Vector3.ZERO, segs: int = 8) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	return _mesh(root, cm, mat, pos, rot_deg, part)


## Innsmouth signature 1: rotting tarred wharf mooring bollard wrapped in hemp hawser rope.
static func _wharf_bollard(root: Node3D, x: float, z: float) -> void:
	var tar := _planks("innsmouth_tar_post", Color(0.14, 0.17, 0.16), 0.92)
	var hemp := _surface("innsmouth_hemp", Color(0.50, 0.42, 0.27), 0.95)
	_cyl(root, 0.16, 0.19, 0.84, Vector3(x, 0.42, z), tar, "WharfBollard", Vector3(0.0, 0.0, 4.0))
	_cyl(root, 0.20, 0.19, 0.12, Vector3(x, 0.84, z), tar, "WharfBollard")
	for ry in [0.28, 0.42, 0.56]:
		_cyl(root, 0.21, 0.21, 0.07, Vector3(x, float(ry), z), hemp, "MooringRope")


## Innsmouth signature 2: weathered wooden slat lobster pots & brine keg.
static func _lobster_trap_stack(root: Node3D, x: float, z: float) -> void:
	var slat := _planks("innsmouth_trap_wood", Color(0.24, 0.28, 0.24), 0.92)
	var iron := _surface("innsmouth_rust_iron", Color(0.14, 0.15, 0.14), 0.55)
	_box(root, Vector3(0.92, 0.42, 0.56), Vector3(x, 0.21, z), slat, "LobsterTrap", Vector3(0.0, 8.0, 0.0))
	_box(root, Vector3(0.76, 0.36, 0.48), Vector3(x + 0.06, 0.60, z - 0.04), slat, "LobsterTrap", Vector3(0.0, -11.0, 2.0))
	_cyl(root, 0.24, 0.24, 0.62, Vector3(x + 0.68, 0.31, z - 0.06), slat, "BrineKeg")
	_cyl(root, 0.255, 0.255, 0.05, Vector3(x + 0.68, 0.46, z - 0.06), iron, "BrineKeg")


## Innsmouth signature 3: tilted cast-iron harbor gas streetlamp throwing a warm focal pool.
static func _harbor_streetlamp(root: Node3D, x: float, z: float) -> void:
	var iron := _surface("innsmouth_lamp_iron", Color(0.10, 0.13, 0.14), 0.42)
	var glass := _surface("innsmouth_lamp_glass", Color(1.0, 0.78, 0.38), 0.20, null, Vector2.ONE, null, 0.5, 2.4)
	_cyl(root, 0.12, 0.16, 0.60, Vector3(x, 0.30, z), iron, "HarborLamp")
	_cyl(root, 0.055, 0.08, 2.45, Vector3(x + 0.04, 1.80, z), iron, "HarborLamp", Vector3(0.0, 0.0, -3.5))
	_box(root, Vector3(0.32, 0.42, 0.32), Vector3(x + 0.10, 3.16, z), glass, "HarborLampGlass")
	_cyl(root, 0.04, 0.28, 0.22, Vector3(x + 0.10, 3.48, z), iron, "HarborLamp")
	_glow(root, Vector3(x + 0.10, 3.05, z + 0.85), Color(1.0, 0.72, 0.34), 2.8, 8.5)
	_gaslight(root, Vector3(x + 0.10, 3.15, z + 0.15), z + 0.65, 1.15)


## Innsmouth signature 4: barnacle-crusted broken wooden dory skiff prow & rusted anchor.
static func _broken_dory_prow(root: Node3D, x: float, z: float) -> void:
	var hull := _planks("innsmouth_dory_hull", Color(0.22, 0.29, 0.27), 0.88)
	var rot := _surface("innsmouth_barnacle", Color(0.11, 0.22, 0.15), 0.68)
	_box(root, Vector3(1.65, 0.48, 0.68), Vector3(x, 0.28, z), hull, "BrokenDory", Vector3(4.0, -14.0, 12.0))
	_box(root, Vector3(0.95, 0.34, 0.50), Vector3(x + 0.85, 0.42, z - 0.10), rot, "BrokenDory", Vector3(0.0, -14.0, 22.0))


## Dunwich signature 1: dry-laid New England fieldstone cairn & mossy granite milestone.
static func _fieldstone_cairn(root: Node3D, x: float, z: float) -> void:
	var st := _earth("dunwich_cairn_stone", Color(0.29, 0.26, 0.22))
	var moss := _surface("dunwich_moss", Color(0.22, 0.28, 0.16), 0.94)
	for i in range(4):
		var w := 0.82 - float(i) * 0.14
		_box(root, Vector3(w, 0.24, 0.54 - float(i) * 0.06), Vector3(x + float((i % 2) * 2 - 1) * 0.04, 0.12 + float(i) * 0.22, z), st, "FieldstoneCairn", Vector3(0.0, float(i * 12), float((i % 2) * 4 - 2)))
	_box(root, Vector3(0.42, 0.84, 0.20), Vector3(x + 0.82, 0.42, z - 0.04), st, "GraniteMilestone", Vector3(0.0, 6.0, -5.0))
	_box(root, Vector3(0.44, 0.10, 0.22), Vector3(x + 0.80, 0.84, z - 0.04), moss, "GraniteMilestone")


## Dunwich signature 2: weathered split-rail pasture fence & leaning wooden cartwheel.
static func _split_rail_and_wheel(root: Node3D, x: float, z: float) -> void:
	var oak := _planks("dunwich_rail_oak", Color(0.30, 0.21, 0.13), 0.93)
	for px in [-1.15, 0.0, 1.15]:
		_box(root, Vector3(0.13, 1.12, 0.13), Vector3(x + float(px), 0.56, z), oak, "SplitRailFence", Vector3(0.0, 0.0, float(px) * 2.5))
	for ry in [0.46, 0.86]:
		_box(root, Vector3(2.55, 0.10, 0.09), Vector3(x, float(ry), z + 0.05), oak, "SplitRailFence", Vector3(0.0, 0.0, 1.5 if ry > 0.6 else -1.5))
	# Leaning timber cartwheel rim + spokes
	var wheel_pos := Vector3(x + 0.65, 0.48, z + 0.18)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.36
	tm.outer_radius = 0.46
	tm.rings = 12
	tm.ring_segments = 6
	_mesh(root, tm, oak, wheel_pos, Vector3(76.0, 14.0, 0.0), "CartWheel")
	for sp_i in range(4):
		_box(root, Vector3(0.84, 0.05, 0.05), wheel_pos, oak, "CartWheel", Vector3(0.0, 14.0, float(sp_i) * 45.0))


## Dunwich signature 3: autumn harvest corn-stook & crooked farm lantern post throwing a warm focal pool.
static func _harvest_stook_lantern(root: Node3D, x: float, z: float) -> void:
	var straw := _surface("dunwich_straw", Color(0.56, 0.42, 0.18), 0.95)
	var post := _planks("dunwich_lantern_post", Color(0.22, 0.15, 0.09), 0.92)
	var bulb := _surface("dunwich_lantern_bulb", Color(1.0, 0.72, 0.30), 0.22, null, Vector2.ONE, null, 0.5, 2.3)
	_cyl(root, 0.18, 0.66, 1.55, Vector3(x - 0.55, 0.77, z - 0.12), straw, "HarvestStook")
	_box(root, Vector3(0.12, 2.35, 0.12), Vector3(x + 0.35, 1.17, z), post, "FarmLanternPost", Vector3(0.0, 0.0, -4.0))
	_box(root, Vector3(0.56, 0.09, 0.09), Vector3(x + 0.56, 2.26, z), post, "FarmLanternPost")
	_box(root, Vector3(0.22, 0.30, 0.22), Vector3(x + 0.74, 2.04, z), bulb, "FarmLanternGlass")
	_glow(root, Vector3(x + 0.74, 2.00, z + 0.85), Color(1.0, 0.68, 0.30), 2.7, 8.5)
	_gaslight(root, Vector3(x + 0.74, 2.04, z + 0.12), z + 0.65, 1.05)


## Dunwich signature 4: crooked New England crossroads timber signpost.
static func _crossroads_signpost(root: Node3D, x: float, z: float) -> void:
	var wood := _planks("dunwich_sign_wood", Color(0.32, 0.23, 0.15), 0.92)
	_box(root, Vector3(0.13, 2.45, 0.13), Vector3(x, 1.22, z), wood, "CrossroadsSign", Vector3(0.0, 0.0, 5.0))
	_box(root, Vector3(0.95, 0.22, 0.06), Vector3(x + 0.32, 2.12, z + 0.06), wood, "CrossroadsSign", Vector3(0.0, 8.0, -4.0))
	_box(root, Vector3(0.84, 0.20, 0.06), Vector3(x - 0.26, 1.80, z + 0.06), wood, "CrossroadsSign", Vector3(0.0, -10.0, 6.0))


## Town Square: wet cobbles under three sagging gambrel house fronts, with the town's roofs behind.
static func _build_square(root: Node3D) -> void:
	_backdrop(root, "innsmouth_square")
	_ground(root, _cobbles())
	_place(root, "prop_innsmouth_gambrel_facade", Vector3(-5.1, 0.0, -3.3))
	_place(root, "prop_innsmouth_gambrel_facade", Vector3(0.9, 0.0, -3.9), 0.0, 1.08, true)
	_place(root, "prop_innsmouth_gambrel_facade", Vector3(6.3, 0.0, -3.1), 0.0, 0.92)
	# a low kerb of sea-stone along the house fronts
	_box(root, Vector3(BAY, 0.14, 0.5), Vector3(0.0, 0.07, -2.55), _earth("kerb", Color(0.20, 0.24, 0.24)), "Kerb")
	_harbor_streetlamp(root, -2.1, -1.85)
	_lobster_trap_stack(root, 3.6, -2.05)
	_wharf_bollard(root, -6.2, -1.80)
	_puddles(root, 51.0, 5)
	_halo(root, Vector3(-1.0, GROUND_Y + 0.02, 1.0), Vector2(12.0, 3.2), Color(0.34, 0.74, 0.70, 0.07), "CobbleSheen", true)
	# slime and weed where the kerb never dries
	for i in range(6):
		_wet_patch(root, -6.9 + 2.7 * float(i) + _hash(float(i), 55.0), -2.18, Vector2(2.2, 0.55), Color(0.05, 0.13, 0.08, 0.78), 0.22, "KerbSlime")
	# gaslight behind each house's one lit upper window (the kit's WindowGlow pane), warm against the green fog
	_glow(root, Vector3(-5.1, 3.2, -2.2), Color(1.0, 0.70, 0.34), 0.85, 5.5)
	_gaslight(root, Vector3(-6.2, 4.2, -3.25), -2.0)
	_gaslight(root, Vector3(0.9 + 1.10 * 1.08, 4.2 * 1.08, -3.85), -2.1, 0.8)
	_gaslight(root, Vector3(6.3 - 1.10 * 0.92, 4.2 * 0.92, -3.05), -1.9, 0.9)
	_seam_blend(root, 7.85, Color(0.07, 0.08, 0.08, 0.86), 3.6)


## Gilman House, upper floor: a dingy papered corridor with three bolted room doors.
static func _build_gilman(root: Node3D) -> void:
	_ground(root, _planks("gilman_floor", Color(0.21, 0.18, 0.15), 0.82, 0.0))
	var wall_z := -2.6
	var paper := _surface("gilman_paper", Color(0.46, 0.43, 0.34), 0.94, CampusTextures.damask("gilman", Color(0.16, 0.18, 0.13), Color(0.22, 0.21, 0.14)), Vector2(BAY / 1.4, 5.4 / 1.4), null, 0.5, 0.06)
	var qm := QuadMesh.new()
	qm.size = Vector2(BAY + 0.02, 5.4)
	_mesh(root, qm, paper, Vector3(0.0, 2.7, wall_z), Vector3.ZERO, "CorridorWall")
	var dark := _planks("gilman_trim", Color(0.14, 0.10, 0.08), 0.78, 0.08)
	_box(root, Vector3(BAY, 1.05, 0.08), Vector3(0.0, 0.525, wall_z + 0.04), dark, "Wainscot")
	_box(root, Vector3(BAY, 0.10, 0.14), Vector3(0.0, 1.10, wall_z + 0.07), dark, "DadoRail")
	_box(root, Vector3(BAY, 0.30, 0.22), Vector3(0.0, 5.25, wall_z + 0.11), dark, "Cornice")
	# Architectural timber doorway pilasters at both corridor ends so the indoor/outdoor join reads as a building corner.
	for ex in [-7.82, 7.82]:
		_box(root, Vector3(0.48, 5.45, 1.25), Vector3(float(ex), 2.72, wall_z + 0.45), dark, "CorridorCorner")
		_seam_blend(root, float(ex), Color(0.07, 0.075, 0.075, 0.88), 3.6)
	# a sagging ceiling above, so no sky shows indoors
	var cm := PlaneMesh.new()
	cm.size = Vector2(BAY + 0.02, 10.0)
	_mesh(root, cm, _surface("gilman_ceiling", Color(0.10, 0.085, 0.07), 0.95), Vector3(0.0, 5.4, 1.0), Vector3(180.0, 0.0, 0.0), "Ceiling")
	for bx in [-6.0, -2.0, 2.0, 6.0]:
		_box(root, Vector3(0.26, 0.26, 9.0), Vector3(float(bx), 5.25, 1.2), dark, "CeilingBeam")
	for dx in [-5.4, 0.0, 5.4]:
		_place(root, "prop_innsmouth_gilman_door", Vector3(float(dx), 0.0, wall_z + 0.16))
	# one gas bracket still burns between the doors
	_glow(root, Vector3(-2.7, 2.6, wall_z + 0.9), Color(1.0, 0.74, 0.38), 1.9, 7.5)
	_glow(root, Vector3(2.7, 2.6, wall_z + 0.9), Color(1.0, 0.74, 0.38), 1.4, 7.0)


static func _sea(root: Node3D, y: float, z: float) -> void:
	for sx in [-4.0, 4.0]:
		var slab := _place(root, "prop_innsmouth_tide_surge", Vector3(float(sx), y, z), 0.0, 1.0, float(sx) > 0.0)
		if slab:
			slab.set_meta("town_part", "Sea")


## Esoteric Order Wharf: grey decking over black water, pile clusters and the far shore's warehouses.
static func _build_wharf(root: Node3D) -> void:
	_backdrop(root, "innsmouth_wharf")
	_ground(root, _planks("wharf_deck", Color(0.24, 0.27, 0.26), 0.66))
	_sea(root, 0.02, -5.3)
	_place(root, "prop_innsmouth_wharf_pilings", Vector3(-5.2, 0.0, -2.5))
	_place(root, "prop_innsmouth_wharf_pilings", Vector3(0.6, 0.0, -2.9), 0.0, 1.0, true)
	_place(root, "prop_innsmouth_wharf_pilings", Vector3(5.6, 0.0, -2.4), 0.0, 0.9)
	# Signature wharf objects (behind walk lane): bollards, lobster traps, streetlamp & broken dory prow
	_wharf_bollard(root, -3.4, -1.75)
	_harbor_streetlamp(root, -1.2, -1.95)
	_lobster_trap_stack(root, 2.4, -1.95)
	_broken_dory_prow(root, -6.1, -2.35)
	# the wharf's back edge: a heavy stringer the piles stand against
	_box(root, Vector3(BAY, 0.22, 0.30), Vector3(0.0, 0.11, -3.55), _planks("wharf_stringer", Color(0.12, 0.11, 0.10), 0.85), "Stringer")
	# green slime and black wet round the foot of every pile cluster, and rain lying on the boards
	for gx in [-5.2, 0.6, 5.6]:
		_wet_patch(root, float(gx), -2.35, Vector2(4.6, 1.9), Color(0.045, 0.12, 0.075, 0.80), 0.20, "PileGrime")
		# the gradient runs on out of the piles: a thinner, greener film reaching toward the lane
		_wet_patch(root, float(gx) - 0.3, -1.45, Vector2(5.4, 2.0), Color(0.07, 0.22, 0.13, 0.42), 0.16, "PileGrime")
		_wet_patch(root, float(gx) + 0.5, -1.75, Vector2(2.6, 0.9), Color(0.02, 0.03, 0.03, 0.70), 0.06, "PileGrime")
	_puddles(root, 61.0, 4)
	# salt-slick boards: the moon's cold light lying in a long streak down the wet deck
	_halo(root, Vector3(1.2, GROUND_Y + 0.02, 0.9), Vector2(12.0, 3.4), Color(0.34, 0.74, 0.70, 0.11), "DeckSheen", true)
	_seam_blend(root, -7.85, Color(0.07, 0.08, 0.08, 0.86), 3.6)


## Devil's Reef sea-wall: granite blocks holding back a high tide, and the brass signal lamp.
static func _build_reef(root: Node3D) -> void:
	_backdrop(root, "innsmouth_reef")
	_ground(root, _cobbles())
	var granite := _surface("seawall", Color(0.19, 0.23, 0.23), 0.34, CampusTextures.stone_mottle(), Vector2(1.6, 1.0), CampusTextures.stone_normal(), 0.9)
	for i in range(8):
		var bx := -7.0 + 2.0 * float(i)
		var bh := 1.05 + 0.12 * _hash(float(i), 12.0)
		_box(root, Vector3(1.96, bh, 0.95), Vector3(bx, bh * 0.5, -2.7 - 0.05 * _hash(float(i), 13.0)), granite, "SeaWall")
		_box(root, Vector3(2.02, 0.16, 1.08), Vector3(bx, bh + 0.08, -2.7), granite, "SeaWallCope")
	_sea(root, 0.55, -5.4)
	_place(root, "prop_innsmouth_reef_beacon", Vector3(4.4, 0.0, -1.85))
	_wharf_bollard(root, -4.2, -1.80)
	_broken_dory_prow(root, -1.2, -2.05)
	_glow(root, Vector3(4.4, 2.2, -1.5), Color(1.0, 0.76, 0.38), 2.2, 8.0)
	_puddles(root, 71.0, 5)
	for i in range(5):
		_wet_patch(root, -6.4 + 3.2 * float(i), -2.12, Vector2(2.6, 0.6), Color(0.05, 0.13, 0.08, 0.78), 0.22, "WallSlime")
	_gaslight(root, Vector3(4.4, 2.15, -1.7), -1.2, 1.1)


## Osborn's General Store: a clapboard store front on a dirt road, field walls and an old elm.
static func _build_store(root: Node3D) -> void:
	_backdrop(root, "dunwich_store")
	_ground(root, _earth("dunwich_road", Color(0.185, 0.152, 0.112)))
	_litter(root, -6.6, -0.9, 5.0)
	_place(root, "prop_innsmouth_gambrel_facade", Vector3(-1.6, 0.0, -3.6), 0.0, 1.05)
	_place(root, "prop_dunwich_elm", Vector3(5.6, 0.0, -4.6), 0.0, 0.95)
	_place(root, "prop_dunwich_stone_wall", Vector3(-6.3, 0.0, -2.2))
	_place(root, "prop_dunwich_stone_wall_gap", Vector3(3.6, 0.0, -2.3))
	_place(root, "prop_dunwich_stone_wall", Vector3(6.9, 0.0, -2.2), 0.0, 1.0, true)
	_harvest_stook_lantern(root, 0.6, -2.15)
	_crossroads_signpost(root, -4.2, -1.95)
	_glow(root, Vector3(-1.6, 2.6, -2.4), Color(1.0, 0.72, 0.36), 1.4, 7.0)
	_gaslight(root, Vector3(-1.6 - 1.10 * 1.05, 4.2 * 1.05, -3.55), -2.2, 0.8)
	# Dunwich builds in field stone: a leaning stack against the store's far gable, and a ruined one up the road
	_crooked_chimney(root, Vector3(-4.62, 0.0, -4.0), 6.6, 0.42)
	_crooked_chimney(root, Vector3(7.3, 0.0, -5.6), 3.4, -0.5)
	_seam_blend(root, 7.85, Color(0.08, 0.065, 0.048, 0.82), 3.6)


## Whateley Farmhouse by night: the sagging porch and its lantern against the black barn wall.
static func _build_farm(root: Node3D) -> void:
	_ground(root, _earth("farmyard", Color(0.175, 0.145, 0.105), 0.0))
	_litter(root, -6.4, 1.6, 6.0)
	_gaslight(root, Vector3(-1.5, 2.3, -1.85), -1.3, 1.0) # the porch's storm lantern
	var boards := _surface("barn_boards", Color(0.24, 0.19, 0.15), 0.94, StudyTextures.get_crate_wood_albedo(), Vector2(BAY / 2.0, 3.0), StudyTextures.get_wood_normal(), 0.6, 0.08)
	var qm := QuadMesh.new()
	qm.size = Vector2(BAY + 0.02, 6.4)
	_mesh(root, qm, boards, Vector3(0.0, 3.2, -4.3), Vector3.ZERO, "BarnWall")
	# black sky above the eaves
	var sky := QuadMesh.new()
	sky.size = Vector2(BAY + 0.02, 4.0)
	var night := StandardMaterial3D.new()
	night.albedo_color = Color(0.018, 0.016, 0.026)
	night.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh(root, sky, night, Vector3(0.0, 8.2, -4.4), Vector3.ZERO, "NightSky")
	var post := _planks("barn_post", Color(0.12, 0.095, 0.075), 0.88)
	for px in [-7.85, -3.6, 3.6, 7.85]:
		var corner := absf(float(px)) > 7.0
		_box(root, Vector3(0.56 if corner else 0.30, 6.4, 1.55 if corner else 0.30), Vector3(float(px), 3.2, -3.65 if corner else -4.1), post, "BarnPost")
	_box(root, Vector3(BAY, 0.34, 0.34), Vector3(0.0, 6.3, -4.1), post, "EavesBeam")
	_place(root, "prop_dunwich_whateley_porch", Vector3(0.0, 0.0, -2.75))
	_place(root, "prop_dunwich_stone_wall_gap", Vector3(-6.2, 0.0, -2.3), 0.0, 1.0, true)
	_place(root, "prop_dunwich_stone_wall", Vector3(6.2, 0.0, -2.3))
	_split_rail_and_wheel(root, -4.2, -2.05)
	_glow(root, Vector3(1.4, 2.3, -1.9), Color(1.0, 0.70, 0.34), 2.4, 8.5)
	_seam_blend(root, -7.85, Color(0.08, 0.065, 0.048, 0.82), 3.6)
	_seam_blend(root, 7.85, Color(0.08, 0.065, 0.048, 0.82), 3.6)


## Cold Spring Glen: a leaf-strewn hollow under old elms, with a tumbled wall across it.
static func _build_glen(root: Node3D) -> void:
	_backdrop(root, "dunwich_glen")
	_ground(root, _earth("glen_floor", Color(0.172, 0.142, 0.102)))
	_litter(root, -6.6, 2.4, 5.0)
	_place(root, "prop_dunwich_elm", Vector3(-5.2, 0.0, -4.3))
	_place(root, "prop_dunwich_elm", Vector3(4.9, 0.0, -5.0), 0.0, 1.1, true)
	_place(root, "prop_dunwich_stone_wall", Vector3(-4.9, 0.0, -2.3))
	_place(root, "prop_dunwich_stone_wall_gap", Vector3(-1.6, 0.0, -2.3))
	_place(root, "prop_dunwich_stone_wall", Vector3(4.6, 0.0, -2.4), 0.0, 1.0, true)
	# Signature Dunwich rural props behind the lane + warm autumn focal lantern
	_fieldstone_cairn(root, -3.4, -1.95)
	_harvest_stook_lantern(root, -0.4, -2.05)
	_split_rail_and_wheel(root, 2.8, -2.05)
	_crossroads_signpost(root, -6.4, -1.95)
	_stone_rim(root, _place(root, "prop_dunwich_monolith", Vector3(1.6, 0.0, -3.6), 0.0, 0.6), Color(1.0, 0.60, 0.34, 0.26))
	_seam_blend(root, -7.85, Color(0.08, 0.065, 0.048, 0.82), 3.6)


## Sentinel Hill: the ring of standing stones round the altar, on the bare crown of the hill.
static func _build_altar(root: Node3D) -> void:
	_backdrop(root, "dunwich_altar")
	_ground(root, _earth("hill_crown", Color(0.20, 0.17, 0.12)))
	_place(root, "prop_dunwich_altar_ring", Vector3(-0.4, 0.0, -3.3))
	_fieldstone_cairn(root, -4.0, -1.95)
	_crossroads_signpost(root, 4.0, -1.95)
	# the hill's own violet-rose dusk caught in the mist behind each stone, cutting its outline clear
	_stone_rim(root, _place(root, "prop_dunwich_monolith", Vector3(-6.6, 0.0, -2.2)), Color(0.92, 0.50, 0.66, 0.22))
	_stone_rim(root, _place(root, "prop_dunwich_monolith", Vector3(6.5, 0.0, -2.4), 0.0, 0.9, true), Color(0.92, 0.50, 0.66, 0.22))
	_halo(root, Vector3(-0.4, 1.9, -4.9), Vector2(10.5, 5.2), Color(0.86, 0.46, 0.70, 0.20), "StoneRim")
	_litter(root, -1.6, 0.6, 5.0)
	_glow(root, Vector3(-0.4, 1.8, -2.4), Color(0.86, 0.56, 0.98), 1.8, 7.5)
