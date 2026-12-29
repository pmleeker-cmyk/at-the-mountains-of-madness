class_name WeirdTalesScenery
extends RefCounted
## Scenery for the two Weird Tales expeditions: glacial Commoriom beneath Mount Voormithadreth
## (Chapter VII) and the Black Stone of Stregoicavar in the Hungarian mountains (Chapter VIII).
## Each 16 m zone gets its own ground, a painted distance (or a painted cavern wall indoors) and
## sculpted props from the prop_commoriom_* / prop_stregoicavar_* kits.
##
## A zone is recognised by its archetype key, not its type. Everything stands behind the walking
## lane (front faces at z <= PROP_FRONT_Z) and nothing here is solid: platforms, hotspots, hazards
## and cover are built elsewhere and are left untouched.

const BAY := 16.0
const PROP_FRONT_Z := -1.45 # nothing built here comes nearer the camera than this
const BACKDROP_Z := -7.4
const BACKDROP_H := 9.6
const WALL_Z := -5.6
const WALL_H := 7.2
const GROUND_Y := 0.004

const COMMORIOM: Array[String] = ["commoriom_rim", "eibon_vault", "voormithadreth"]
const STREGOICAVAR: Array[String] = ["stregoicavar_path", "monolith_shelf", "black_stone_summit"]

## Peaks of four-coned Voormithadreth: where along the picture, how high, how wide at the foot.
const CONES := [[0.33, 0.74, 0.20], [0.46, 0.93, 0.22], [0.585, 0.83, 0.20], [0.70, 0.68, 0.19]]

static var _scenes: Dictionary = {}
static var _tex: Dictionary = {}
static var _mats: Dictionary = {}


static func handles(key: String) -> bool:
	return key in COMMORIOM or key in STREGOICAVAR


## The scenery key of a zone in the given chapter, or "" where this builder has nothing to say.
static func key_for(zone: Dictionary, chapter: int) -> String:
	if chapter != 7 and chapter != 8:
		return ""
	var arch: Variant = zone.get("archetype", null)
	if not (arch is Dictionary):
		return ""
	var key := String((arch as Dictionary).get("key", ""))
	if (chapter == 7 and key in COMMORIOM) or (chapter == 8 and key in STREGOICAVAR):
		return key
	return ""


## Snow on the open glacier, nothing under the ice or on a midsummer mountain.
static func weather_for(key: String, indoor: bool) -> String:
	return "snow" if (key == "commoriom_rim" and not indoor) else ""


## Sky colour, ambient energy, fog density, sun and rim light for a zone.
static func mood(key: String) -> Dictionary:
	match key:
		"commoriom_rim":
			return {"bg": Color(0.020, 0.052, 0.090), "ambient": 0.21, "fog": 0.014, "sun": 0.30, "sun_color": Color(0.56, 0.82, 0.96), "rim": 0.50, "rim_color": Color(0.46, 0.42, 0.92)}
		"eibon_vault":
			return {"bg": Color(0.012, 0.018, 0.040), "ambient": 0.36, "fog": 0.013, "sun": 0.08, "sun_color": Color(0.50, 0.74, 0.92), "rim": 0.34, "rim_color": Color(0.42, 0.36, 0.86)}
		"voormithadreth":
			return {"bg": Color(0.016, 0.014, 0.042), "ambient": 0.34, "fog": 0.015, "sun": 0.08, "sun_color": Color(0.48, 0.66, 0.92), "rim": 0.38, "rim_color": Color(0.50, 0.34, 0.86)}
		"stregoicavar_path":
			return {"bg": Color(0.110, 0.058, 0.064), "ambient": 0.21, "fog": 0.012, "sun": 0.42, "sun_color": Color(1.0, 0.60, 0.46), "rim": 0.40, "rim_color": Color(0.50, 0.46, 0.72)}
		"monolith_shelf":
			return {"bg": Color(0.085, 0.048, 0.066), "ambient": 0.19, "fog": 0.014, "sun": 0.34, "sun_color": Color(0.96, 0.54, 0.46), "rim": 0.42, "rim_color": Color(0.50, 0.44, 0.76)}
	return {"bg": Color(0.074, 0.034, 0.060), "ambient": 0.18, "fog": 0.013, "sun": 0.30, "sun_color": Color(0.94, 0.48, 0.48), "rim": 0.50, "rim_color": Color(0.56, 0.40, 0.82)}


## Colour of the deep ground under each chapter (seen only at the very edges).
static func bedrock_color(chapter: int) -> Color:
	return Color(0.040, 0.062, 0.085) if chapter == 7 else Color(0.070, 0.052, 0.050)


static func _hash(a: float, b: float) -> float:
	var v: float = sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - floorf(v)


static func _scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		_scenes[model] = load("res://assets/models/%s.glb" % model) as PackedScene
	return _scenes[model]


## Stand one kit model in the bay. `mirror` flips it left to right so repeats do not look stamped.
static func _place(root: Node3D, model: String, pos: Vector3, scl: float = 1.0, mirror: bool = false, yaw_deg: float = 0.0) -> Node3D:
	var scene := _scene(model)
	if scene == null:
		push_warning("Weird Tales model missing: %s" % model)
		return null
	var inst := scene.instantiate() as Node3D
	inst.name = "Weird_" + model
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3(-scl if mirror else scl, scl, scl)
	inst.set_meta("weird_model", model)
	root.add_child(inst)
	return inst


static func _surface(key: String, color: Color, rough: float, tex: Texture2D = null, tiles: Vector2 = Vector2.ONE, normal: Texture2D = null, normal_scale: float = 0.5, lift: float = 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = tex
	m.roughness = rough
	m.metallic_specular = 0.34 if rough < 0.5 else 0.10
	m.uv1_scale = Vector3(tiles.x, tiles.y, 1.0)
	if normal != null:
		m.normal_enabled = true
		m.normal_texture = normal
		m.normal_scale = normal_scale
	if lift > 0.0:
		# surfaces under the ice carry a little light of their own, so a vault reads where the braziers do not reach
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
		mi.set_meta("weird_part", part)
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
	l.set_meta("weird_part", "Glow")
	root.add_child(l)


## A few sparks climbing off a fire.
static func _sparks(root: Node3D, pos: Vector3, color: Color, amount: int = 12) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.2
	p.preprocess = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22
	p.direction = Vector3(0.15, 1.0, 0.0)
	p.spread = 16.0
	p.gravity = Vector3(0.25, 0.35, 0.0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.1
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = m
	p.mesh = qm
	p.position = pos
	p.set_meta("weird_part", "Sparks")
	root.add_child(p)


# ----------------------------------------------------------------------------
# Painted distances
# ----------------------------------------------------------------------------

static func _hills(u: float, base: float, rise: float, seed_value: float) -> float:
	return base + rise * (0.5 + 0.30 * sin(u * 5.1 + seed_value) + 0.14 * sin(u * 11.7 + seed_value * 2.3) + 0.06 * sin(u * 27.0 + seed_value * 0.7))


## A sharper, broken ridge line for the Carpathian crests.
static func _crest(u: float, base: float, rise: float, seed_value: float) -> float:
	var saw := absf(fmod(u * 7.0 + seed_value, 1.0) - 0.5) * 2.0
	var saw2 := absf(fmod(u * 17.0 + seed_value * 1.7, 1.0) - 0.5) * 2.0
	return base + rise * (0.45 + 0.30 * sin(u * 4.3 + seed_value) + 0.22 * (1.0 - saw) + 0.08 * (1.0 - saw2))


## Height of four-coned Voormithadreth at u (0 where there is no mountain). `zoom` widens it about u = 0.5.
static func _voormithadreth(u: float, zoom: float = 1.0) -> float:
	var uu := 0.5 + (u - 0.5) / zoom
	var best := 0.0
	for cone in CONES:
		var d := absf(uu - float(cone[0]))
		var peak := float(cone[1])
		var h := peak - (d / float(cone[2])) * peak * 0.92
		# each cone is a dead volcano: its tip is a shallow crater, not a point
		h = minf(h, peak - 0.035 + d * 0.9)
		best = maxf(best, h)
	# broad shoulders that the cones stand on
	best = maxf(best, 0.34 - absf(uu - 0.52) * 0.72)
	return maxf(best, 0.0)


## Aurora brightness (0..1) at a point of sky.
static func _aurora(u: float, v: float) -> float:
	var fold := sin(u * 9.0 + sin(v * 5.0 + u * 3.0) * 1.6)
	var curtain := pow(maxf(0.0, fold), 3.0)
	var ray := 0.65 + 0.35 * sin(u * 140.0 + sin(u * 23.0) * 4.0)
	var band := smoothstep(0.46, 0.66, v) * smoothstep(1.0, 0.80, v)
	return curtain * ray * band


static func _night_sky(u: float, v: float, x: int, y: int, edge: float, top: Color, low: Color, aurora_a: Color, aurora_b: Color, aurora_gain: float) -> Color:
	var c := low.lerp(top, pow(clampf((v - 0.14) / 0.86, 0.0, 1.0), 0.62))
	if aurora_gain > 0.0:
		var a := _aurora(u, v) * edge * aurora_gain
		c = c.lerp(aurora_a.lerp(aurora_b, clampf((v - 0.5) * 2.4, 0.0, 1.0)), clampf(a, 0.0, 0.8))
	if edge > 0.5 and v > 0.40 and _hash(float(x), float(y)) > 0.9962:
		c = c.lerp(Color(0.92, 0.94, 1.0), 0.7)
	return c


## The far distance behind one outdoor zone, painted once and kept.
static func backdrop(key: String) -> ImageTexture:
	if _tex.has(key):
		return _tex[key]
	var w := 512
	var h := 300
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var glacial := key in COMMORIOM
	var sky_top := Color(0.012, 0.020, 0.062) if glacial else Color(0.046, 0.042, 0.086)
	var sky_low := Color(0.050, 0.230, 0.290) if glacial else Color(0.560, 0.170, 0.120)
	var far_col := Color(0.050, 0.075, 0.160) if glacial else Color(0.230, 0.110, 0.150)
	var mid_col := Color(0.035, 0.105, 0.150) if glacial else Color(0.120, 0.066, 0.100)
	var near_col := Color(0.020, 0.050, 0.075) if glacial else Color(0.040, 0.028, 0.044)
	if key == "black_stone_summit":
		sky_top = Color(0.030, 0.026, 0.070)
		sky_low = Color(0.440, 0.110, 0.130)
	elif key == "monolith_shelf":
		sky_low = Color(0.500, 0.150, 0.125)
	for x in range(w):
		var u := float(x) / float(w - 1)
		# features taper to the plain sky at both edges so neighbouring zones join without a seam
		var edge := smoothstep(0.0, 0.07, u) * smoothstep(1.0, 0.93, u)
		var far_h := 0.0
		var mid_h := 0.0
		var near_h := 0.0
		match key:
			"commoriom_rim":
				far_h = _voormithadreth(u)
				mid_h = _hills(u, 0.20, 0.10, 3.0)
				# the glacier front: a broken wall of seracs
				near_h = 0.11 + 0.07 * _hash(floorf(u * 46.0), 5.0) + 0.03 * _hash(floorf(u * 140.0), 6.0)
			"stregoicavar_path":
				far_h = _crest(u, 0.36, 0.22, 1.2)
				mid_h = _crest(u + 0.21, 0.24, 0.18, 4.1)
				near_h = _hills(u, 0.10, 0.12, 6.4)
			"monolith_shelf":
				far_h = _crest(u, 0.30, 0.20, 2.7)
				# cliffs close in on both hands and fall away in the middle
				mid_h = 0.16 + 0.42 * pow(absf(u - 0.5) * 2.0, 1.7) + 0.05 * (_hash(floorf(u * 38.0), 8.0) - 0.5)
				near_h = _hills(u, 0.08, 0.09, 1.9)
			_:
				# the summit: the world drops away, only far crests stand against the afterglow
				far_h = _crest(u, 0.13, 0.11, 5.5)
				mid_h = _crest(u + 0.4, 0.07, 0.09, 8.3)
				near_h = _hills(u, 0.03, 0.05, 2.2)
		far_h *= edge
		mid_h *= edge
		near_h *= edge
		for y in range(h):
			var v := 1.0 - float(y) / float(h - 1) # 0 at the bottom, 1 at the top
			var c: Color
			if glacial:
				c = _night_sky(u, v, x, y, edge, sky_top, sky_low, Color(0.16, 0.78, 0.66), Color(0.46, 0.30, 0.86), 0.75)
			else:
				c = _night_sky(u, v, x, y, edge, sky_top, sky_low, Color.BLACK, Color.BLACK, 0.0)
				# a last amber seam along the horizon, and long bars of cloud lit from below
				c = c.lerp(Color(0.86, 0.44, 0.20), clampf(1.0 - v / 0.30, 0.0, 1.0) * 0.55)
				var bar := sin(v * 46.0 + sin(u * 6.0) * 1.4) * sin(u * 4.0 + v * 9.0)
				if bar > 0.55 and v > 0.34 and v < 0.74:
					c = c.lerp(Color(0.30, 0.10, 0.14), (bar - 0.55) * 1.5 * edge)
				if key == "black_stone_summit":
					# a swollen red moon low over the crests
					var md := Vector2((u - 0.24) * float(w) / float(h), v - 0.46).length()
					c = c.lerp(Color(0.86, 0.30, 0.20), clampf((0.075 - md) / 0.012, 0.0, 1.0) * 0.9)
					c = c.lerp(Color(0.70, 0.22, 0.18), clampf(1.0 - md / 0.26, 0.0, 1.0) * 0.22)
			if v < far_h:
				c = far_col.lerp(far_col.darkened(0.40), clampf((far_h - v) / 0.30, 0.0, 1.0))
				if glacial:
					# snow on the crater rims and in the gullies under them
					var snow := clampf(1.0 - (far_h - v) / 0.10, 0.0, 1.0) * (0.55 + 0.45 * sin(u * 180.0 + v * 40.0))
					c = c.lerp(Color(0.30, 0.42, 0.60), snow * 0.7)
			if v < mid_h:
				c = mid_col.lerp(mid_col.darkened(0.35), clampf((mid_h - v) / 0.20, 0.0, 1.0))
			if v < near_h:
				c = near_col
				if glacial:
					c = c.lerp(Color(0.10, 0.30, 0.36), clampf(1.0 - (near_h - v) / 0.025, 0.0, 1.0) * 0.8)
			img.set_pixel(x, y, c)
	if key == "stregoicavar_path":
		# pines along the nearer ridge, and the few lamps of Stregoicavar far down the valley
		_paint_pines(img, 15, 0.10, 0.12, 6.4, near_col)
		for i in range(6):
			var lu := 0.30 + 0.20 * _hash(float(i), 41.0)
			var lx := int(lu * float(w))
			var ly := h - int((0.165 + 0.035 * _hash(float(i), 42.0)) * float(h))
			img.fill_rect(Rect2i(lx, ly, 2, 2), Color(0.95, 0.62, 0.26))
	elif key == "monolith_shelf":
		_paint_pines(img, 9, 0.08, 0.09, 1.9, near_col)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex[key] = tex
	return tex


static func _paint_pines(img: Image, count: int, base: float, rise: float, seed_value: float, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for i in range(count):
		var tu := 0.09 + 0.82 * _hash(float(i), seed_value + 30.0)
		var edge := smoothstep(0.0, 0.07, tu) * smoothstep(1.0, 0.93, tu)
		var tx := int(tu * float(w))
		var ty := h - int(_hills(tu, base, rise, seed_value) * edge * float(h))
		var th := 12 + int(_hash(float(i), seed_value + 31.0) * 14.0)
		img.fill_rect(Rect2i(tx, ty - th, 1, th + 2), col)
		# tiers dragged to one side by the wind
		for b in range(5):
			var by := ty - th + 2 + b * (th / 6)
			var reach := 2 + b
			img.fill_rect(Rect2i(tx - reach / 3, by, reach + reach / 3, 2), col)


## The rock (or masonry) wall at the back of an indoor zone, painted once and kept.
static func cavern_wall(key: String) -> ImageTexture:
	var tkey := "wall_" + key
	if _tex.has(tkey):
		return _tex[tkey]
	var w := 512
	var h := 232
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var aspect := float(w) / float(h)
	for x in range(w):
		var u := float(x) / float(w - 1)
		var edge := smoothstep(0.0, 0.06, u) * smoothstep(1.0, 0.94, u)
		for y in range(h):
			var v := 1.0 - float(y) / float(h - 1)
			var grain := _hash(float(x), float(y))
			var c: Color
			if key == "eibon_vault":
				# great courses of black Hyperborean stone, frost creeping up from the floor
				var row := floorf(v * 7.0)
				var bu := u * 9.0 + (0.5 if int(row) % 2 == 1 else 0.0)
				var shade := 0.75 + 0.5 * _hash(floorf(bu), row)
				c = Color(0.040, 0.046, 0.066) * shade
				var joint := minf(fmod(v * 7.0, 1.0), fmod(bu, 1.0) * 0.6)
				if joint < 0.045:
					c = c.darkened(0.6)
				# a band of signs at head height, and veins of blue ice through the joints
				if v > 0.335 and v < 0.385 and int(u * 64.0) % 3 != 0 and _hash(floorf(u * 64.0), floorf(v * 40.0)) > 0.35:
					c = c.lerp(Color(0.16, 0.50, 0.60), 0.55 * edge)
				var vein := absf(sin(u * 21.0 + sin(v * 9.0) * 2.2) * sin(v * 13.0 + u * 5.0))
				if vein < 0.035:
					c = c.lerp(Color(0.10, 0.36, 0.46), 0.6 * edge)
				c = c.lerp(Color(0.16, 0.26, 0.34), clampf(1.0 - v / (0.16 + 0.05 * sin(u * 40.0)), 0.0, 1.0) * 0.7)
			else:
				# living rock under the mountain, split by a tall six-sided cave mouth
				var rock := 0.7 + 0.3 * sin(u * 33.0 + sin(v * 14.0) * 3.0) * sin(v * 19.0 + u * 7.0)
				c = Color(0.050, 0.044, 0.078) * (0.8 + 0.4 * rock)
				var du := absf(u - 0.5) * aspect
				var top_v := 0.94 - maxf(0.0, du - 0.26) * 1.15
				var inside := du < 0.62 and v < top_v and v > -1.0
				if inside:
					var mh := _voormithadreth(u, 0.55) * 0.92
					var sky := _night_sky(u, v, x, y, 1.0, Color(0.014, 0.022, 0.070), Color(0.050, 0.240, 0.300), Color(0.16, 0.78, 0.66), Color(0.46, 0.30, 0.86), 0.9)
					c = sky
					if v < mh:
						c = Color(0.045, 0.060, 0.135).lerp(Color(0.020, 0.028, 0.065), clampf((mh - v) / 0.35, 0.0, 1.0))
						var snow := clampf(1.0 - (mh - v) / 0.09, 0.0, 1.0) * (0.55 + 0.45 * sin(u * 150.0 + v * 40.0))
						c = c.lerp(Color(0.30, 0.42, 0.60), snow * 0.7)
					# the lip of the opening is rimmed with ice
					var lip := minf(0.62 - du, top_v - v)
					c = c.lerp(Color(0.14, 0.40, 0.48), clampf(1.0 - lip / 0.028, 0.0, 1.0) * 0.85)
				c = c.lerp(Color(0.14, 0.22, 0.32), clampf(1.0 - v / (0.12 + 0.04 * sin(u * 37.0)), 0.0, 1.0) * (0.0 if inside and v > 0.02 else 0.7))
			var n := (grain - 0.5) * 0.02
			img.set_pixel(x, y, Color(c.r + n, c.g + n, c.b + n))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex[tkey] = tex
	return tex


static func _backdrop(root: Node3D, key: String) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = backdrop(key)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = false
	var qm := QuadMesh.new()
	qm.size = Vector2(BAY + 0.02, BACKDROP_H)
	_mesh(root, qm, m, Vector3(0.0, BACKDROP_H * 0.5 - 0.3, BACKDROP_Z), Vector3.ZERO, "Backdrop")


## Back wall and roof of a zone under the ice.
static func _cavern(root: Node3D, key: String) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = cavern_wall(key)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = false
	var qm := QuadMesh.new()
	qm.size = Vector2(BAY + 0.02, WALL_H)
	_mesh(root, qm, m, Vector3(0.0, WALL_H * 0.5 - 0.2, WALL_Z), Vector3.ZERO, "CavernWall")
	var cm := PlaneMesh.new()
	cm.size = Vector2(BAY + 0.02, 11.0)
	_mesh(root, cm, _surface("vault_roof", Color(0.030, 0.040, 0.062), 0.95), Vector3(0.0, WALL_H - 0.2, -0.2), Vector3(180.0, 0.0, 0.0), "Ceiling")


# ----------------------------------------------------------------------------
# Zones
# ----------------------------------------------------------------------------

## The scenery for one zone, centred on cx. `index` is the zone's place in the chapter.
static func build_bay(cx: float, key: String, index: int) -> Node3D:
	var root := Node3D.new()
	root.name = "WeirdBay_%s" % key
	root.position = Vector3(cx, 0.0, 0.0)
	root.set_meta("weird_zone", key)
	root.set_meta("zone_index", index)
	match key:
		"commoriom_rim":
			_build_rim(root)
		"eibon_vault":
			_build_vault(root)
		"voormithadreth":
			_build_threshold(root)
		"stregoicavar_path":
			_build_path(root)
		"monolith_shelf":
			_build_shelf(root)
		"black_stone_summit":
			_build_summit(root)
	return root


static func _firn() -> StandardMaterial3D:
	return _surface("firn", Color(0.30, 0.44, 0.54), 0.58, CampusTextures.stone_mottle(), Vector2(5.0, 4.5), CampusTextures.stone_normal(), 0.8)


static func _obsidian_floor(key: String, color: Color) -> StandardMaterial3D:
	var m := _surface(key, color, 0.90, CampusTextures.flagstone(), Vector2(BAY / 2.0, 7.2), CampusTextures.flagstone_normal(), 0.75, 0.02)
	m.metallic_specular = 0.08
	return m


static func _turf(key: String, color: Color) -> StandardMaterial3D:
	return _surface(key, color, 0.95, CampusTextures.stone_mottle(), Vector2(5.0, 4.5), CampusTextures.stone_normal(), 0.7)


static func _brazier(root: Node3D, x: float, z: float) -> void:
	_place(root, "prop_commoriom_brazier", Vector3(x, 0.0, z))
	_glow(root, Vector3(x, 1.7, z + 0.5), Color(1.0, 0.66, 0.30), 1.15, 6.0)
	_sparks(root, Vector3(x, 1.6, z), Color(1.0, 0.62, 0.22, 0.9), 8)


static func _watch_fire(root: Node3D, x: float, z: float, mirror: bool = false) -> void:
	_place(root, "prop_stregoicavar_watch_fire", Vector3(x, 0.0, z), 1.0, mirror)
	_glow(root, Vector3(x, 1.5, z + 0.7), Color(1.0, 0.52, 0.20), 2.2, 8.0)
	_sparks(root, Vector3(x, 1.7, z), Color(1.0, 0.50, 0.16, 0.9), 16)


static func _cyl(root: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, part: String = "", rot_deg: Vector3 = Vector3.ZERO, segs: int = 8) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	return _mesh(root, cm, mat, pos, rot_deg, part)


## Commoriom signature 1: half-buried Saturnian bronze armillary astrolabe jutting from the ice.
static func _saturnian_astrolabe(root: Node3D, x: float, z: float) -> void:
	var bronze := _surface("commoriom_bronze", Color(0.66, 0.52, 0.26), 0.34)
	bronze.metallic = 0.84
	var base := _surface("commoriom_obs_base", Color(0.08, 0.11, 0.19), 0.65)
	_cyl(root, 0.38, 0.48, 0.34, Vector3(x, 0.17, z), base, "SaturnianAstrolabe", Vector3.ZERO, 6)
	for r_i in range(2):
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42 if r_i == 0 else 0.30
		tm.outer_radius = 0.50 if r_i == 0 else 0.36
		tm.rings = 14
		tm.ring_segments = 6
		_mesh(root, tm, bronze, Vector3(x, 0.78, z), Vector3(68.0 if r_i == 0 else 28.0, float(r_i) * 52.0, 18.0), "SaturnianAstrolabe")


## Commoriom signature 2: carved Hyperborean obsidian rune stele with recessed frost channel.
static func _obsidian_rune_stele(root: Node3D, x: float, z: float) -> void:
	var obs := _surface("commoriom_stele_obs", Color(0.07, 0.10, 0.18), 0.56, CampusTextures.stone_mottle(), Vector2(1.5, 2.5), CampusTextures.stone_normal(), 0.9)
	var frost := _surface("commoriom_frost_inlay", Color(0.46, 0.72, 0.96), 0.28, null, Vector2.ONE, null, 0.5, 1.35)
	_box(root, Vector3(0.62, 1.95, 0.26), Vector3(x, 0.97, z), obs, "ObsidianStele", Vector3(0.0, 8.0, -4.0))
	_box(root, Vector3(0.10, 1.25, 0.28), Vector3(x, 1.05, z + 0.02), frost, "ObsidianStele", Vector3(0.0, 8.0, -4.0))


## Commoriom signature 3: banked glacial firn pressure drift & frost shards.
static func _glacial_pressure_shards(root: Node3D, x: float, z: float) -> void:
	var ice := _surface("commoriom_shard_ice", Color(0.32, 0.50, 0.68), 0.44)
	for i in range(3):
		_cyl(root, 0.04, 0.24 - float(i) * 0.03, 0.85 + float(i) * 0.28, Vector3(x + float(i - 1) * 0.36, 0.45, z - float(i % 2) * 0.18), ice, "GlacialShards", Vector3(6.0, float(i * 22), float(i - 1) * 16.0), 5)


## Commoriom signature 4: toppled bronze-collared Hyperborean temple column drum.
static func _fallen_temple_drum(root: Node3D, x: float, z: float) -> void:
	var stone := _surface("commoriom_drum_stone", Color(0.11, 0.15, 0.24), 0.76, CampusTextures.stone_mottle(), Vector2(2.0, 1.0), CampusTextures.stone_normal(), 0.8)
	var bronze := _surface("commoriom_bronze_band", Color(0.62, 0.48, 0.24), 0.38)
	bronze.metallic = 0.80
	_cyl(root, 0.34, 0.34, 1.25, Vector3(x, 0.32, z), stone, "FallenColumnDrum", Vector3(0.0, 14.0, 90.0), 8)
	_cyl(root, 0.36, 0.36, 0.12, Vector3(x - 0.38, 0.32, z + 0.08), bronze, "FallenColumnDrum", Vector3(0.0, 14.0, 90.0), 8)


## Stregoicavar signature 1: weathered crooked Hungarian mountain timber wayside cross in scree.
static func _wayside_cross(root: Node3D, x: float, z: float) -> void:
	var oak := _surface("stregoicavar_cross_wood", Color(0.24, 0.15, 0.12), 0.94, StudyTextures.get_crate_wood_albedo(), Vector2(1.0, 2.0), StudyTextures.get_wood_normal(), 0.7)
	var slate := _turf("stregoicavar_cairn_slate", Color(0.19, 0.15, 0.17))
	_cyl(root, 0.34, 0.56, 0.44, Vector3(x, 0.22, z), slate, "WaysideCross", Vector3.ZERO, 6)
	_box(root, Vector3(0.15, 2.45, 0.13), Vector3(x, 1.38, z), oak, "WaysideCross", Vector3(0.0, 6.0, -7.0))
	_box(root, Vector3(1.05, 0.14, 0.11), Vector3(x - 0.06, 2.08, z + 0.02), oak, "WaysideCross", Vector3(0.0, 6.0, -5.0))


## Stregoicavar signature 2: charred Turkish keep oak siege timbers & iron-banded ash keg.
static func _charred_siege_timbers(root: Node3D, x: float, z: float) -> void:
	var char_wood := _surface("stregoicavar_charred_oak", Color(0.14, 0.09, 0.09), 0.95)
	var iron := _surface("stregoicavar_forged_iron", Color(0.12, 0.11, 0.12), 0.46)
	iron.metallic = 0.82
	_box(root, Vector3(1.85, 0.24, 0.24), Vector3(x, 0.22, z), char_wood, "CharredTimbers", Vector3(0.0, -12.0, 14.0))
	_box(root, Vector3(1.40, 0.20, 0.20), Vector3(x + 0.30, 0.36, z - 0.16), char_wood, "CharredTimbers", Vector3(0.0, 16.0, -18.0))
	_cyl(root, 0.24, 0.22, 0.58, Vector3(x - 0.65, 0.29, z - 0.06), char_wood, "AshKeg", Vector3.ZERO, 8)
	_cyl(root, 0.255, 0.255, 0.06, Vector3(x - 0.65, 0.44, z - 0.06), iron, "AshKeg", Vector3.ZERO, 8)


## Stregoicavar signature 3: stacked bedded Carpathian slate cairn & cracked stone boundary slab.
static func _carpathian_slate_cairn(root: Node3D, x: float, z: float) -> void:
	var slate := _turf("stregoicavar_slate_slab", Color(0.22, 0.16, 0.18))
	for i in range(4):
		var w := 0.92 - float(i) * 0.16
		_box(root, Vector3(w, 0.22, 0.46), Vector3(x + float(i % 2) * 0.08, 0.11 + float(i) * 0.20, z), slate, "SlateCairn", Vector3(0.0, float(i * 15), float((i % 2) * 6 - 3)))
	_box(root, Vector3(0.42, 1.15, 0.20), Vector3(x + 0.78, 0.56, z - 0.08), slate, "BoundaryStone", Vector3(0.0, -8.0, 9.0))


## Stregoicavar signature 4: forged-iron watch-fire tripod cresset throwing a hot orange focal pool.
static func _iron_fire_tripod(root: Node3D, x: float, z: float) -> void:
	var iron := _surface("stregoicavar_tripod_iron", Color(0.11, 0.10, 0.11), 0.45)
	iron.metallic = 0.85
	var ember := _surface("stregoicavar_tripod_ember", Color(1.0, 0.42, 0.16), 0.30, null, Vector2.ONE, null, 0.5, 2.4)
	for i in range(3):
		var a := float(i) * TAU / 3.0 + 0.4
		_cyl(root, 0.035, 0.045, 1.55, Vector3(x + cos(a) * 0.24, 0.74, z + sin(a) * 0.24), iron, "IronFireTripod", Vector3(sin(a) * 14.0, 0.0, -cos(a) * 14.0), 6)
	_cyl(root, 0.34, 0.18, 0.36, Vector3(x, 1.48, z), iron, "IronFireTripod", Vector3.ZERO, 8)
	_cyl(root, 0.26, 0.20, 0.20, Vector3(x, 1.62, z), ember, "IronFireEmber", Vector3.ZERO, 8)
	_glow(root, Vector3(x, 1.85, z + 0.90), Color(1.0, 0.50, 0.20), 2.8, 8.5)
	_sparks(root, Vector3(x, 1.72, z), Color(1.0, 0.52, 0.18, 0.9), 10)


## Glacial Rim of Commoriom: blue firn under the aurora, column stumps of the drowned city standing
## out of the ice, and four-coned Voormithadreth across the whole sky.
static func _build_rim(root: Node3D) -> void:
	_backdrop(root, "commoriom_rim")
	_ground(root, _firn())
	_place(root, "prop_commoriom_glacier_spire", Vector3(-6.3, 0.0, -4.7))
	_place(root, "prop_commoriom_glacier_spire", Vector3(1.0, 0.0, -5.3), 1.12, true)
	_place(root, "prop_commoriom_glacier_spire", Vector3(6.6, 0.0, -4.3), 0.82)
	_place(root, "prop_commoriom_obsidian_pillar", Vector3(-2.3, 0.0, -3.1))
	_place(root, "prop_commoriom_obsidian_pillar", Vector3(4.4, -1.5, -3.4), 0.95, true) # sunk to its band in the ice
	_brazier(root, -6.0, -2.3)
	_saturnian_astrolabe(root, -0.6, -2.15)
	_glacial_pressure_shards(root, 2.8, -2.05)
	_fallen_temple_drum(root, -4.1, -2.25)
	# a pressure ridge of ice along the back of the lane
	var ridge := _surface("rim_ridge", Color(0.20, 0.36, 0.46), 0.40, CampusTextures.stone_mottle(), Vector2(8.0, 0.6), CampusTextures.stone_normal(), 0.9)
	_box(root, Vector3(BAY, 0.30, 0.9), Vector3(0.0, 0.10, -6.3), ridge, "IceRidge")


## Vault of the Book of Eibon: a black-floored gallery under the glacier, its colonnade still
## standing, the Saturnian arches lit from within and ward-braziers burning between them.
static func _build_vault(root: Node3D) -> void:
	_cavern(root, "eibon_vault")
	_ground(root, _obsidian_floor("vault_floor", Color(0.085, 0.100, 0.150)))
	_place(root, "prop_commoriom_ice_arch", Vector3(-5.4, 0.0, -2.5))
	_place(root, "prop_commoriom_ice_arch", Vector3(5.1, 0.0, -4.3), 1.12, true)
	for px in [-1.9, 1.6, 7.3]:
		_place(root, "prop_commoriom_obsidian_pillar", Vector3(float(px), 0.0, -3.5), 1.0, float(px) > 0.0)
	_place(root, "prop_commoriom_glacier_spire", Vector3(-7.4, 0.0, -4.6), 0.62)
	_brazier(root, -0.2, -2.3)
	_brazier(root, 4.9, -2.3)
	# Signature Commoriom props behind the walk lane + warm focal contrast
	_saturnian_astrolabe(root, -2.8, -2.15)
	_obsidian_rune_stele(root, 2.2, -2.20)
	_fallen_temple_drum(root, -6.0, -2.10)
	_glacial_pressure_shards(root, 6.4, -2.20)
	_glow(root, Vector3(-0.2, 2.1, -1.6), Color(1.0, 0.68, 0.30), 2.2, 8.0)
	_glow(root, Vector3(-5.4, 2.4, -1.9), Color(0.36, 0.62, 1.0), 1.3, 6.5)
	_glow(root, Vector3(5.1, 2.8, -3.4), Color(0.46, 0.38, 1.0), 1.0, 6.0)


## Threshold of Mount Voormithadreth: the toad-idol in its ice, Eibon's last arch, and the cave
## mouth through which the mountain's four dead cones stand against the aurora.
static func _build_threshold(root: Node3D) -> void:
	_cavern(root, "voormithadreth")
	_ground(root, _obsidian_floor("threshold_floor", Color(0.068, 0.064, 0.105)))
	_place(root, "prop_commoriom_toad_idol", Vector3(-4.3, 0.0, -3.3), 1.12)
	_place(root, "prop_commoriom_ice_arch", Vector3(5.0, 0.0, -2.6), 1.06)
	_place(root, "prop_commoriom_obsidian_pillar", Vector3(-7.3, 0.0, -3.0))
	_place(root, "prop_commoriom_obsidian_pillar", Vector3(1.2, 0.0, -3.2), 1.0, true)
	_place(root, "prop_commoriom_glacier_spire", Vector3(-0.9, 0.0, -4.7), 0.56)
	_place(root, "prop_commoriom_glacier_spire", Vector3(7.6, 0.0, -4.6), 0.66, true)
	_brazier(root, -1.3, -2.3)
	_brazier(root, 2.4, -2.3)
	_obsidian_rune_stele(root, -2.8, -2.15)
	_saturnian_astrolabe(root, 0.4, -2.15)
	_glow(root, Vector3(-4.3, 2.6, -2.0), Color(0.34, 0.70, 0.86), 0.85, 6.0)
	_glow(root, Vector3(5.0, 2.5, -1.9), Color(0.46, 0.38, 1.0), 0.85, 6.2)


## Stregoicavar footpath: a goat track under the pines, past the wall of a keep the Turks burned.
static func _build_path(root: Node3D) -> void:
	_backdrop(root, "stregoicavar_path")
	_ground(root, _turf("path_turf", Color(0.24, 0.19, 0.17)))
	_place(root, "prop_stregoicavar_pine", Vector3(-6.9, 0.0, -4.3))
	_place(root, "prop_stregoicavar_ruin_wall", Vector3(-0.9, 0.0, -2.7))
	_place(root, "prop_stregoicavar_pine", Vector3(3.2, 0.0, -5.0), 1.12)
	_place(root, "prop_stregoicavar_crag", Vector3(6.3, 0.0, -3.3), 0.85, true)
	_wayside_cross(root, -4.2, -2.15)
	_charred_siege_timbers(root, 2.4, -2.10)
	_iron_fire_tripod(root, 0.2, -2.05)


## Monolith fracture shelf: bedded limestone crags, a watch-fire on the ledge and one bent pine.
static func _build_shelf(root: Node3D) -> void:
	_backdrop(root, "monolith_shelf")
	_ground(root, _turf("shelf_rock", Color(0.21, 0.18, 0.19)))
	_place(root, "prop_stregoicavar_crag", Vector3(-5.2, 0.0, -3.2), 1.18)
	_place(root, "prop_stregoicavar_crag", Vector3(5.6, 0.0, -3.7), 1.36, true)
	_place(root, "prop_stregoicavar_pine", Vector3(0.6, 0.0, -5.2), 0.9)
	_place(root, "prop_stregoicavar_ruin_wall", Vector3(-7.6, 0.0, -5.0), 0.8, true)
	_watch_fire(root, -0.9, -2.8)
	# Signature Stregoicavar props behind the lane + warm watch-fire tripod focal pool
	_wayside_cross(root, -3.2, -2.10)
	_charred_siege_timbers(root, 1.8, -2.15)
	_carpathian_slate_cairn(root, 4.4, -2.15)
	_iron_fire_tripod(root, -0.8, -2.00)


## The Black Stone summit: the octagonal monolith alone against the afterglow, watch-fires and
## the last stones of a ring-wall around it.
static func _build_summit(root: Node3D) -> void:
	_backdrop(root, "black_stone_summit")
	_ground(root, _turf("summit_turf", Color(0.20, 0.15, 0.17)))
	_place(root, "prop_stregoicavar_black_stone", Vector3(3.4, 0.0, -3.3), 1.22)
	_place(root, "prop_stregoicavar_ruin_wall", Vector3(-4.6, 0.0, -3.4), 0.9, true)
	_place(root, "prop_stregoicavar_pine", Vector3(-7.6, 0.0, -5.2), 0.72)
	_place(root, "prop_stregoicavar_crag", Vector3(7.5, 0.0, -5.2), 0.62)
	_watch_fire(root, -1.0, -2.8, true)
	_watch_fire(root, 7.0, -2.9)
	_carpathian_slate_cairn(root, -2.8, -2.15)
	_wayside_cross(root, -6.2, -2.20)
	# the fracture's light on the ground before the Stone
	_glow(root, Vector3(3.5, 2.4, -1.7), Color(0.95, 0.16, 0.20), 1.8, 7.0)
