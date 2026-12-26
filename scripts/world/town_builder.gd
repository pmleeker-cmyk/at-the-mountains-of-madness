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
			return {"bg": Color(0.030, 0.024, 0.020), "ambient": 0.85, "fog": 0.012, "sun": 0.10, "sun_color": Color(0.90, 0.72, 0.46), "rim": 0.30, "rim_color": Color(0.80, 0.62, 0.40)}
		"dunwich_farm":
			return {"bg": Color(0.022, 0.018, 0.022), "ambient": 0.70, "fog": 0.017, "sun": 0.12, "sun_color": Color(0.70, 0.62, 0.80), "rim": 0.34, "rim_color": Color(0.62, 0.50, 0.74)}
		"dunwich_altar":
			return {"bg": Color(0.085, 0.050, 0.085), "ambient": 0.28, "fog": 0.014, "sun": 0.50, "sun_color": Color(0.90, 0.66, 0.66), "rim": 0.60, "rim_color": Color(0.66, 0.44, 0.82)}
	if ztype.begins_with("innsmouth_"):
		return {"bg": Color(0.030, 0.070, 0.085), "ambient": 0.27, "fog": 0.019, "sun": 0.42, "sun_color": Color(0.62, 0.78, 0.86), "rim": 0.52, "rim_color": Color(0.36, 0.70, 0.72)}
	return {"bg": Color(0.105, 0.068, 0.052), "ambient": 0.30, "fog": 0.013, "sun": 0.58, "sun_color": Color(1.0, 0.76, 0.56), "rim": 0.50, "rim_color": Color(0.70, 0.46, 0.62)}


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
	var sky_top := Color(0.020, 0.045, 0.060) if coastal else Color(0.070, 0.050, 0.085)
	var sky_low := Color(0.110, 0.200, 0.200) if coastal else Color(0.560, 0.300, 0.150)
	var far_col := Color(0.050, 0.095, 0.105) if coastal else Color(0.180, 0.110, 0.095)
	var near_col := Color(0.018, 0.034, 0.040) if coastal else Color(0.060, 0.040, 0.034)
	if ztype == "dunwich_altar":
		sky_top = Color(0.040, 0.026, 0.070)
		sky_low = Color(0.420, 0.180, 0.300)
		far_col = Color(0.130, 0.075, 0.130)
	for x in range(w):
		var u := float(x) / float(w - 1)
		# features taper to the plain sky at both edges so neighbouring zones join without a seam
		var edge := smoothstep(0.0, 0.07, u) * smoothstep(1.0, 0.93, u)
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
			img.fill_rect(Rect2i(wx, wy, 5, 7), Color(0.62, 0.64, 0.30))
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
			img.fill_rect(Rect2i(int(su * float(w)), h - int(sv * float(h)) - 7 - (i % 3) * 2, 3, 8 + (i % 3) * 2), near_col)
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
	return _surface("cobbles", Color(0.34, 0.42, 0.44), 0.36, CampusTextures.flagstone(), Vector2(BAY / 1.6, 9.0), CampusTextures.flagstone_normal(), 0.9)


static func _earth(key: String, color: Color, lift: float = 0.0) -> StandardMaterial3D:
	return _surface(key, color, 0.95, CampusTextures.stone_mottle(), Vector2(5.0, 4.5), CampusTextures.stone_normal(), 0.7, lift)


static func _planks(key: String, color: Color, rough: float, lift: float = 0.0) -> StandardMaterial3D:
	return _surface(key, color, rough, StudyTextures.get_plank_floor_albedo(), Vector2(BAY / 2.0, 7.2), StudyTextures.get_wood_normal(), 0.5, lift)


## Town Square: wet cobbles under three sagging gambrel house fronts, with the town's roofs behind.
static func _build_square(root: Node3D) -> void:
	_backdrop(root, "innsmouth_square")
	_ground(root, _cobbles())
	_place(root, "prop_innsmouth_gambrel_facade", Vector3(-5.1, 0.0, -3.3))
	_place(root, "prop_innsmouth_gambrel_facade", Vector3(0.9, 0.0, -3.9), 0.0, 1.08, true)
	_place(root, "prop_innsmouth_gambrel_facade", Vector3(6.3, 0.0, -3.1), 0.0, 0.92)
	# a low kerb of sea-stone along the house fronts
	_box(root, Vector3(BAY, 0.14, 0.5), Vector3(0.0, 0.07, -2.55), _earth("kerb", Color(0.20, 0.24, 0.24)), "Kerb")
	_glow(root, Vector3(-5.1, 3.2, -2.2), Color(0.72, 0.76, 0.36), 0.55, 5.0)


## Gilman House, upper floor: a dingy papered corridor with three bolted room doors.
static func _build_gilman(root: Node3D) -> void:
	_ground(root, _planks("gilman_floor", Color(0.36, 0.27, 0.20), 0.62, 0.22))
	var wall_z := -2.6
	var paper := _surface("gilman_paper", Color(0.62, 0.58, 0.44), 0.94, CampusTextures.damask("gilman", Color(0.20, 0.22, 0.15), Color(0.28, 0.27, 0.16)), Vector2(BAY / 1.4, 5.4 / 1.4), null, 0.5, 0.22)
	var qm := QuadMesh.new()
	qm.size = Vector2(BAY + 0.02, 5.4)
	_mesh(root, qm, paper, Vector3(0.0, 2.7, wall_z), Vector3.ZERO, "CorridorWall")
	var dark := _planks("gilman_trim", Color(0.16, 0.11, 0.08), 0.7, 0.30)
	_box(root, Vector3(BAY, 1.05, 0.08), Vector3(0.0, 0.525, wall_z + 0.04), dark, "Wainscot")
	_box(root, Vector3(BAY, 0.10, 0.14), Vector3(0.0, 1.10, wall_z + 0.07), dark, "DadoRail")
	_box(root, Vector3(BAY, 0.30, 0.22), Vector3(0.0, 5.25, wall_z + 0.11), dark, "Cornice")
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
	_ground(root, _planks("wharf_deck", Color(0.30, 0.33, 0.31), 0.72))
	_sea(root, 0.02, -5.3)
	_place(root, "prop_innsmouth_wharf_pilings", Vector3(-5.2, 0.0, -2.5))
	_place(root, "prop_innsmouth_wharf_pilings", Vector3(0.6, 0.0, -2.9), 0.0, 1.0, true)
	_place(root, "prop_innsmouth_wharf_pilings", Vector3(5.6, 0.0, -2.4), 0.0, 0.9)
	# the wharf's back edge: a heavy stringer the piles stand against
	_box(root, Vector3(BAY, 0.22, 0.30), Vector3(0.0, 0.11, -3.55), _planks("wharf_stringer", Color(0.12, 0.11, 0.10), 0.85), "Stringer")


## Devil's Reef sea-wall: granite blocks holding back a high tide, and the brass signal lamp.
static func _build_reef(root: Node3D) -> void:
	_backdrop(root, "innsmouth_reef")
	_ground(root, _cobbles())
	var granite := _surface("seawall", Color(0.24, 0.27, 0.27), 0.74, CampusTextures.stone_mottle(), Vector2(1.6, 1.0), CampusTextures.stone_normal(), 0.9)
	for i in range(8):
		var bx := -7.0 + 2.0 * float(i)
		var bh := 1.05 + 0.12 * _hash(float(i), 12.0)
		_box(root, Vector3(1.96, bh, 0.95), Vector3(bx, bh * 0.5, -2.7 - 0.05 * _hash(float(i), 13.0)), granite, "SeaWall")
		_box(root, Vector3(2.02, 0.16, 1.08), Vector3(bx, bh + 0.08, -2.7), granite, "SeaWallCope")
	_sea(root, 0.55, -5.4)
	_place(root, "prop_innsmouth_reef_beacon", Vector3(4.4, 0.0, -1.85))
	_glow(root, Vector3(4.4, 2.2, -1.5), Color(1.0, 0.80, 0.42), 1.1, 6.0)


## Osborn's General Store: a clapboard store front on a dirt road, field walls and an old elm.
static func _build_store(root: Node3D) -> void:
	_backdrop(root, "dunwich_store")
	_ground(root, _earth("dunwich_road", Color(0.27, 0.23, 0.18)))
	_place(root, "prop_innsmouth_gambrel_facade", Vector3(-1.6, 0.0, -3.6), 0.0, 1.05)
	_place(root, "prop_dunwich_elm", Vector3(5.6, 0.0, -4.6), 0.0, 0.95)
	_place(root, "prop_dunwich_stone_wall", Vector3(-6.3, 0.0, -2.2))
	_place(root, "prop_dunwich_stone_wall_gap", Vector3(3.6, 0.0, -2.3))
	_place(root, "prop_dunwich_stone_wall", Vector3(6.9, 0.0, -2.2), 0.0, 1.0, true)
	_glow(root, Vector3(-1.6, 2.6, -2.4), Color(1.0, 0.72, 0.36), 0.7, 5.5)


## Whateley Farmhouse by night: the sagging porch and its lantern against the black barn wall.
static func _build_farm(root: Node3D) -> void:
	_ground(root, _earth("farmyard", Color(0.22, 0.19, 0.15), 0.20))
	var boards := _surface("barn_boards", Color(0.30, 0.24, 0.20), 0.92, StudyTextures.get_crate_wood_albedo(), Vector2(BAY / 2.0, 3.0), StudyTextures.get_wood_normal(), 0.6, 0.26)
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
	var post := _planks("barn_post", Color(0.13, 0.10, 0.08), 0.85)
	for px in [-7.0, -3.6, 3.6, 7.0]:
		_box(root, Vector3(0.30, 6.4, 0.30), Vector3(float(px), 3.2, -4.1), post, "BarnPost")
	_box(root, Vector3(BAY, 0.34, 0.34), Vector3(0.0, 6.3, -4.1), post, "EavesBeam")
	_place(root, "prop_dunwich_whateley_porch", Vector3(0.0, 0.0, -2.75))
	_place(root, "prop_dunwich_stone_wall_gap", Vector3(-6.2, 0.0, -2.3), 0.0, 1.0, true)
	_place(root, "prop_dunwich_stone_wall", Vector3(6.2, 0.0, -2.3))
	_glow(root, Vector3(1.4, 2.3, -1.9), Color(1.0, 0.70, 0.34), 2.2, 8.5)


## Cold Spring Glen: a leaf-strewn hollow under old elms, with a tumbled wall across it.
static func _build_glen(root: Node3D) -> void:
	_backdrop(root, "dunwich_glen")
	_ground(root, _earth("glen_floor", Color(0.23, 0.19, 0.13)))
	_place(root, "prop_dunwich_elm", Vector3(-5.2, 0.0, -4.3))
	_place(root, "prop_dunwich_elm", Vector3(4.9, 0.0, -5.0), 0.0, 1.1, true)
	_place(root, "prop_dunwich_stone_wall", Vector3(-4.9, 0.0, -2.3))
	_place(root, "prop_dunwich_stone_wall_gap", Vector3(-1.6, 0.0, -2.3))
	_place(root, "prop_dunwich_stone_wall", Vector3(4.6, 0.0, -2.4), 0.0, 1.0, true)
	_place(root, "prop_dunwich_monolith", Vector3(1.6, 0.0, -3.6), 0.0, 0.6)


## Sentinel Hill: the ring of standing stones round the altar, on the bare crown of the hill.
static func _build_altar(root: Node3D) -> void:
	_backdrop(root, "dunwich_altar")
	_ground(root, _earth("hill_crown", Color(0.20, 0.17, 0.12)))
	_place(root, "prop_dunwich_altar_ring", Vector3(-0.4, 0.0, -3.3))
	_place(root, "prop_dunwich_monolith", Vector3(-6.6, 0.0, -2.2))
	_place(root, "prop_dunwich_monolith", Vector3(6.5, 0.0, -2.4), 0.0, 0.9, true)
	_glow(root, Vector3(-0.4, 1.8, -2.6), Color(0.70, 0.42, 0.90), 0.8, 6.0)
