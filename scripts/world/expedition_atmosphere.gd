class_name ExpeditionAtmosphere
extends Node3D
## Depth and air for the expedition chapters (I-IV): drifting mist in three depth
## layers, shafts of light, near and far snow or dust, soft contact shadows under
## everything that walks, and the red lane that shows where the Shoggoth will lunge.
##
## Never built in Chapter 0 (the campus has its own CampusAmbience).
## Built by WorldBuilder3D.rebuild_world(); advanced by WorldBuilder3D.advance_expedition_air().
##
## Flakes and motes are large, faint and soft on purpose: the ink-outline pass draws a
## black ring round anything small and bright, which turns a crisp flake into a blot.

const LAYERS := [
	# name, z depth, centre height, quad size, opacity, parallax (0 = fixed to the world, 1 = fixed to the camera), drift m/s
	{"name": "FarHaze", "z": -2.45, "y": 2.1, "size": Vector2(46.0, 6.4), "alpha": 0.30, "parallax": 0.35, "drift": 0.10},
	{"name": "MidMist", "z": -0.85, "y": 0.75, "size": Vector2(44.0, 2.1), "alpha": 0.24, "parallax": 0.12, "drift": 0.22},
	{"name": "GroundMist", "z": 1.7, "y": 0.26, "size": Vector2(42.0, 0.85), "alpha": 0.22, "parallax": -0.10, "drift": 0.38},
]
## Mist colour, shaft colour, mote colour for each kind of place.
const PALETTES := {
	"glacier": {"mist": Color(0.80, 0.88, 0.97), "shaft": Color(0.70, 0.82, 0.96), "mote": Color(0.92, 0.96, 1.0), "density": 1.0},
	"ruins": {"mist": Color(0.22, 0.36, 0.44), "shaft": Color(0.42, 0.66, 0.80), "mote": Color(0.62, 0.78, 0.86), "density": 1.0},
	"sea": {"mist": Color(0.16, 0.58, 0.62), "shaft": Color(0.30, 0.86, 0.84), "mote": Color(0.46, 0.96, 0.90), "density": 1.1},
	"rim": {"mist": Color(0.46, 0.32, 0.76), "shaft": Color(0.66, 0.48, 1.0), "mote": Color(0.80, 0.64, 1.0), "density": 0.85},
	"arkham": {"mist": Color(0.36, 0.38, 0.48), "shaft": Color(0.56, 0.64, 0.84), "mote": Color(0.80, 0.78, 0.70), "density": 0.6},
	"innsmouth": {"mist": Color(0.24, 0.42, 0.40), "shaft": Color(0.74, 0.68, 0.46), "mote": Color(0.62, 0.80, 0.76), "density": 0.95},
	"dunwich": {"mist": Color(0.36, 0.34, 0.28), "shaft": Color(0.64, 0.54, 0.86), "mote": Color(0.86, 0.80, 0.64), "density": 0.80},
	"commoriom": {"mist": Color(0.30, 0.46, 0.68), "shaft": Color(0.46, 0.76, 0.98), "mote": Color(0.82, 0.92, 1.0), "density": 0.95},
	"stregoicavar": {"mist": Color(0.34, 0.20, 0.24), "shaft": Color(0.92, 0.50, 0.28), "mote": Color(0.98, 0.66, 0.40), "density": 0.85},
}
const SHAFT_SPACING := 9.5
const SHADOW_FADE_HEIGHT := 2.6 # a jump this high fades the Professor's shadow to nothing
const LUNGE_LANE_REACH := 9.0
const MOTE_ALPHA := 0.032

static var _mist_tex: ImageTexture
static var _shaft_tex: ImageTexture

var mist_layers: Array[Dictionary] = []
var shafts: Array[Dictionary] = []
var contact_shadows: Dictionary = {} # key -> MeshInstance3D
var near_flakes: CPUParticles3D
var motes: CPUParticles3D
var lunge_lane: MeshInstance3D
var palette_key: String = ""
var _time: float = 0.0
var _mist_color: Color = Color.WHITE
var storm_flash_level: float = 0.0
var _storm_flash_age: float = -1.0
var _storm_next_flash: float = 8.5
var _storm_rng := RandomNumberGenerator.new()


## Which palette a place uses.
static func palette_for(chapter: int, indoor: bool) -> String:
	match chapter:
		1:
			return "ruins" if indoor else "glacier"
		2:
			return "sea"
		3:
			return "rim"
		4:
			return "arkham"
		5:
			return "innsmouth"
		6:
			return "dunwich"
		7:
			return "commoriom"
		8:
			return "stregoicavar"
	return ""


static func mist_texture() -> ImageTexture:
	if _mist_tex != null:
		return _mist_tex
	# Soft cloud that tiles left to right and fades out toward its top and bottom edges
	var w := 256
	var h := 64
	var noise := FastNoiseLite.new()
	noise.seed = 1931
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.018
	noise.fractal_octaves = 3
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var v := float(y) / float(h - 1)
		var edge := smoothstep(0.0, 0.42, v) * smoothstep(1.0, 0.62, v)
		for x in range(w):
			var u := float(x) / float(w)
			var a := noise.get_noise_2d(float(x), float(y) * 2.2)
			var b := noise.get_noise_2d(float(x - w), float(y) * 2.2)
			var n := lerpf(a, b, u) * 0.5 + 0.5 # blend the seam so it wraps
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf((n - 0.22) * 1.5, 0.0, 1.0) * edge))
	_mist_tex = ImageTexture.create_from_image(img)
	return _mist_tex


static func shaft_texture() -> ImageTexture:
	if _shaft_tex != null:
		return _shaft_tex
	var w := 32
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var v := float(y) / float(h - 1) # 0 at the top
		var fall := pow(1.0 - v, 1.4)
		for x in range(w):
			var u := absf(float(x) / float(w - 1) - 0.5) * 2.0
			var side := smoothstep(1.0, 0.25, u)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, fall * side))
	_shaft_tex = ImageTexture.create_from_image(img)
	return _shaft_tex


func _overlay_mat(tex: Texture2D, color: Color, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_texture = tex
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	m.texture_repeat = true
	return m


func build() -> void:
	name = "ExpeditionAtmosphere"
	var first_zone: Dictionary = GameState.get_current_zone()
	palette_key = palette_for(GameState.chapter, bool(first_zone.get("indoor", false)))
	var pal: Dictionary = PALETTES[palette_key]
	_mist_color = pal["mist"]

	# 1. Mist in three depths: behind the scenery, behind the Professor, and low across his boots
	for spec in LAYERS:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = spec["size"]
		var mat := _overlay_mat(mist_texture(), Color(_mist_color.r, _mist_color.g, _mist_color.b, float(spec["alpha"])), false)
		mat.uv1_scale = Vector3(2.0, 1.0, 1.0)
		q.material = mat
		mi.mesh = q
		mi.name = String(spec["name"])
		var layer_z := float(spec["z"])
		if palette_key == "glacier" and String(spec["name"]) == "FarHaze":
			layer_z = -6.8
		mi.position = Vector3(GameState.player_x, float(spec["y"]), layer_z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mist_layers.append({"node": mi, "mat": mat, "spec": spec})

	# 2. Shafts of light falling through the roof, the cavern vault or the hall windows
	var x := 5.0
	var idx := 0
	while x < GameState.world_len - 3.0:
		var zone: Dictionary = first_zone
		for z in GameState.zones:
			if x >= float(z["x0"]) and x < float(z["x1"]):
				zone = z
				break
		var key := palette_for(GameState.chapter, bool(zone.get("indoor", false)))
		if key != "glacier":
			var sm := MeshInstance3D.new()
			var sq := QuadMesh.new()
			var wide := 1.3 + 0.5 * sin(float(idx) * 2.3)
			sq.size = Vector2(wide, 5.6)
			var col: Color = PALETTES[key]["shaft"]
			var smat := _overlay_mat(shaft_texture(), Color(col.r, col.g, col.b, 0.0), true)
			sq.material = smat
			sm.mesh = sq
			sm.name = "LightShaft"
			sm.position = Vector3(x + sin(float(idx) * 1.7) * 1.6, 2.8, -1.75)
			sm.rotation_degrees.z = 9.0 + 5.0 * sin(float(idx) * 0.9)
			sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(sm)
			shafts.append({"node": sm, "mat": smat, "seed": float(idx) * 1.37, "base": 0.20 + 0.06 * sin(float(idx) * 3.1)})
		x += SHAFT_SPACING
		idx += 1

	# 3. Big soft flakes close to the camera (outdoors) and slow motes in the still air (indoors)
	var start_outdoors := palette_key in ["glacier", "rim"]
	near_flakes = CPUParticles3D.new()
	near_flakes.name = "NearFlakes"
	near_flakes.amount = 46
	near_flakes.lifetime = 2.6
	near_flakes.preprocess = 2.6
	near_flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	near_flakes.emission_box_extents = Vector3(13.0, 0.4, 1.4)
	near_flakes.direction = Vector3(-0.8, -1.0, 0.0)
	near_flakes.spread = 12.0
	near_flakes.initial_velocity_min = 2.6
	near_flakes.initial_velocity_max = 4.4
	near_flakes.gravity = Vector3(-1.6, -1.4, 0.0)
	near_flakes.scale_amount_min = 0.6
	near_flakes.scale_amount_max = 1.5
	var fq := QuadMesh.new()
	fq.size = Vector2(0.34, 0.34)
	var fm := _overlay_mat(CampusTextures.soft_blob(), Color(0.95, 0.97, 1.0, 0.13), false)
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fq.material = fm
	near_flakes.mesh = fq
	near_flakes.position = Vector3(GameState.player_x, 6.4, 3.4)
	near_flakes.emitting = start_outdoors
	near_flakes.visible = start_outdoors
	add_child(near_flakes)

	motes = CPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 36
	motes.lifetime = 6.0
	motes.preprocess = 6.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(12.0, 2.0, 1.6)
	motes.direction = Vector3(0.3, 1.0, 0.0)
	motes.spread = 60.0
	motes.initial_velocity_min = 0.05
	motes.initial_velocity_max = 0.22
	motes.gravity = Vector3(0.0, 0.02, 0.0)
	motes.scale_amount_min = 0.5
	motes.scale_amount_max = 1.2
	var mq := QuadMesh.new()
	mq.size = Vector2(0.28, 0.28)
	var mote_col: Color = pal["mote"]
	var mm := _overlay_mat(CampusTextures.soft_blob(), Color(mote_col.r, mote_col.g, mote_col.b, MOTE_ALPHA), true)
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mq.material = mm
	motes.mesh = mq
	motes.position = Vector3(GameState.player_x, 2.2, 0.6)
	motes.emitting = not start_outdoors
	motes.visible = not start_outdoors
	add_child(motes)

	# 4. The lane the Shoggoth will lunge down, drawn while it coils
	lunge_lane = MeshInstance3D.new()
	var lp := PlaneMesh.new()
	lp.size = Vector2(1.0, 0.85)
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lmat.albedo_texture = CampusTextures.soft_blob()
	lmat.albedo_color = Color(WorldBuilder3D.COL_DANGER.r, WorldBuilder3D.COL_DANGER.g, WorldBuilder3D.COL_DANGER.b, 0.0)
	lp.material = lmat
	lunge_lane.mesh = lp
	lunge_lane.name = "LungeLane"
	lunge_lane.visible = false
	lunge_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lunge_lane)


func _shadow(key: String) -> MeshInstance3D:
	if contact_shadows.has(key) and is_instance_valid(contact_shadows[key]):
		return contact_shadows[key]
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	pm.material = _overlay_mat(CampusTextures.soft_blob(), Color(0.0, 0.0, 0.0, 0.5), false)
	mi.mesh = pm
	mi.name = "ContactShadow_" + key
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	contact_shadows[key] = mi
	return mi


## The floor or deck directly under a point: the highest platform at or below y, else the ground.
static func surface_below(x: float, y: float) -> float:
	var best := 0.0
	for plat in GameState.platforms:
		var py: float = float(plat["y"])
		if x >= float(plat["x0"]) - 0.2 and x <= float(plat["x1"]) + 0.2 and py <= y + 0.15 and py > best:
			best = py
	return best


func _place_shadow(key: String, x: float, y: float, z: float, width: float, strength: float) -> void:
	var mi := _shadow(key)
	var ground := surface_below(x, y)
	var lift := clampf((y - ground) / SHADOW_FADE_HEIGHT, 0.0, 1.0)
	mi.visible = strength > 0.01
	mi.position = Vector3(x, ground + 0.035, z)
	var s := width * (1.0 + lift * 0.7)
	mi.scale = Vector3(s, 1.0, s * 0.55)
	((mi.mesh as PlaneMesh).material as StandardMaterial3D).albedo_color.a = 0.9 * strength * (1.0 - lift * 0.8)


## Per-frame update. `seen` lists [key, x, y, z, width] for the other things that walk or fly.
func advance(delta: float, indoor: bool, cam_x: float, seen: Array) -> void:
	_time += delta
	var key := palette_for(GameState.chapter, indoor)
	if key == "":
		return
	palette_key = key
	var pal: Dictionary = PALETTES[key]
	_mist_color = _mist_color.lerp(pal["mist"], clampf(delta * 1.6, 0.0, 1.0))
	var density: float = float(pal["density"]) * (1.0 + GameState.gust_intensity * 0.5)

	# Distant storm lightning in Arkham Blackout (Ch. IV) and Dunwich (Ch. VI)
	if GameState.chapter in [4, 6]:
		if _storm_flash_age >= 0.0:
			_storm_flash_age += delta
			if _storm_flash_age >= CampusAmbience.LIGHTNING_SEC:
				_storm_flash_age = -1.0
		elif _time >= _storm_next_flash:
			_storm_flash_age = 0.0
			_storm_next_flash = _time + _storm_rng.randf_range(10.0, 22.0)
		storm_flash_level = CampusAmbience.lightning_shape(_storm_flash_age)
	else:
		storm_flash_level = 0.0
		_storm_flash_age = -1.0
	var flash_col := _mist_color.lerp(Color(0.84, 0.90, 1.0), storm_flash_level * 0.45)

	for layer in mist_layers:
		var spec: Dictionary = layer["spec"]
		var node := layer["node"] as MeshInstance3D
		var mat := layer["mat"] as StandardMaterial3D
		var size: Vector2 = spec["size"]
		node.position.x = cam_x
		var layer_name := String(spec["name"])
		var gust_mul := 4.4 if layer_name == "GroundMist" else (3.0 if layer_name == "MidMist" else 2.0)
		var world_shift := cam_x * (1.0 - float(spec["parallax"])) + _time * float(spec["drift"]) * (1.0 + GameState.gust_intensity * gust_mul)
		mat.uv1_offset = Vector3(fposmod(world_shift / size.x * 2.0, 1.0), 0.0, 0.0)
		var breathe_y := sin(_time * (0.45 if layer_name == "FarHaze" else 0.72) + float(spec["z"])) * 0.06
		node.position.y = float(spec["y"]) + breathe_y
		mat.albedo_color = Color(flash_col.r, flash_col.g, flash_col.b, minf(0.95, float(spec["alpha"]) * density * (1.0 + storm_flash_level * 0.65)))

	for sh in shafts:
		var smat := sh["mat"] as StandardMaterial3D
		var pulse := 0.75 + 0.25 * sin(_time * 0.6 + float(sh["seed"]))
		smat.albedo_color.a = minf(0.95, float(sh["base"]) * pulse * (1.0 + storm_flash_level * 0.85))

	var outdoors := key in ["glacier", "rim"]
	near_flakes.emitting = outdoors
	near_flakes.visible = outdoors
	near_flakes.position.x = cam_x + 4.0
	near_flakes.gravity = Vector3(-1.6 - GameState.gust_intensity * 9.0, -1.4, 0.0)
	motes.emitting = not outdoors
	motes.visible = not outdoors
	motes.position.x = cam_x
	var mote_col: Color = pal["mote"]
	((motes.mesh as QuadMesh).material as StandardMaterial3D).albedo_color = Color(mote_col.r, mote_col.g, mote_col.b, MOTE_ALPHA)
	# spores rise off the black sea; dust elsewhere only hangs
	motes.gravity = Vector3(0.0, 0.16 if key == "sea" else 0.02, 0.0)

	# contact shadows
	_place_shadow("player", GameState.player_x, GameState.player_y, 0.15, 1.5, 1.0)
	var live := {"player": true}
	for entry in seen:
		var k := String(entry[0])
		live[k] = true
		_place_shadow(k, float(entry[1]), float(entry[2]), float(entry[3]), float(entry[4]), 1.0)
	for k in contact_shadows.keys():
		if not live.has(k) and is_instance_valid(contact_shadows[k]):
			(contact_shadows[k] as MeshInstance3D).visible = false

	# the Shoggoth's lunge lane
	var coiling := GameState.chapter in [1, 2, 3, 4] and GameState.shoggoth_windup > 0.0 and GameState.shoggoth_stun <= 0.0
	lunge_lane.visible = coiling
	if coiling:
		var dir := signf(GameState.player_x - GameState.shoggoth_x)
		if dir == 0.0:
			dir = 1.0
		var reach := minf(LUNGE_LANE_REACH, absf(GameState.player_x - GameState.shoggoth_x) + 2.5)
		lunge_lane.position = Vector3(GameState.shoggoth_x + dir * reach * 0.5, 0.045, 0.15)
		lunge_lane.scale = Vector3(reach, 1.0, 1.0)
		var lm := (lunge_lane.mesh as PlaneMesh).material as StandardMaterial3D
		lm.albedo_color.a = 0.30 + 0.30 * absf(sin(_time * 14.0))
