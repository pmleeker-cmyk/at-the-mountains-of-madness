extends RefCounted
class_name CampusRooms
## Builds the three rooms of Chapter 0 — the Professor's Study, the Orne Memorial
## Library and the Faculty Lounge — from the sculpted prop_campus_*.glb furniture.
##
## Layout rules that keep play unchanged:
##   * every interactive piece stands at its hotspot's x (GameState._campus_hotspots)
##   * everything behind the Professor keeps its front at z <= -1.2, clear of the walking lane
##   * everything in front of him stays under the camera's sight line to his shoes, so it never hides him
##   * the room is a closed box: floor, back wall, both end walls and ceiling, no way to see outdoors

const WALL_Z := -3.3
const FRONT_Z := 6.6
const ROOM_H := 5.7
const SEG := 6.0
const DESK_TOP_Y := 0.7975 # top surface of prop_campus_desk
const LOW_TABLE_TOP_Y := 0.553 # top surface of prop_campus_coffee_table at the Study's 1.25 scale
const MOON_SHAFT_TILT := 26.0 # degrees a moonlight shaft leans out from the wall
const TWILIGHT_TILT := 24.0 # degrees the dusk shaft under a sash window leans out from the wall
const FLOOR_SPECULAR_MAX := 0.15 # polished floors above this threw white glare under the chandeliers
const LANE_CLEAR_Z := -1.2
const FOREGROUND_MAX_H := 0.46

## The three faculty patrons of the Scholarly RPG and the room each keeps to.
const FACULTY_ROOMS: Dictionary = {"armitage": "library", "wilmarth": "lounge", "pabodie": "lounge"}
## The Study's gear and commission pieces: true for the ones that hang on the wall.
const RPG_PROPS: Dictionary = {"commission_board": true, "condenser_lens": false, "ice_pick_rack": true, "darkroom_rack": false, "coat_stand": false}

## The eight Curio Vitrine relics, in the order they stand in the cabinet: four along the front of
## the top shelf, then four on the velvet riser behind them.
const CURIO_SLOTS: Array[String] = ["armitage_seal", "pickman_camera", "ibn_ghazi_phial", "eibon_seal", "pabodie_drill", "munoz_flask", "innsmouth_tiara", "black_stone_shard"]
const CURIO_SHELF_Y := 1.731 # top of the vitrine's upper glass shelf
const CURIO_RISER_H := 0.11
## The five Orne Library study tomes: model, then how far its ribbon drops through the page block once studied.
const TOME_MODELS: Dictionary = {
	"tome_eibon_folio": ["eibon", 0.058],
	"tome_polar_survey": ["polar", 0.042],
	"tome_coast_almanac": ["almanac", 0.020],
	"tome_pabodie_drill": ["drill", 0.024],
	"tome_von_junzt": ["von_junzt", 0.046],
}
const TABLE_TOP_Y := 0.815 # the leather top of prop_campus_reading_table
## Which Study station shows each piece of upgradeable gear (GameState.gear_tiers).
const GEAR_STATIONS: Dictionary = {"condenser_lens": "condenser_lens", "ice_pick_temper": "ice_pick_rack", "silver_plate_stock": "darkroom_rack", "expedition_lining": "coat_stand"}

static var _scenes: Dictionary = {}
static var _serif: Font = null


## Keeps a room's RPG pieces in step with the save: which curios are unlocked and equipped, how far
## each piece of gear has been upgraded, and which tomes have been studied. It watches GameState
## and redresses the room whenever one of those changes; nothing else in the game needs to call it.
class RpgShowcase extends Node3D:
	var curios: Dictionary = {} # curio id -> Node3D (Body plinth, Relic, Spot)
	var curio_halos: Dictionary = {} # curio id -> MeshInstance3D, the warm pool behind an equipped relic
	var spot_light: OmniLight3D = null # one warm museum light shared by the equipped curios
	var stations: Dictionary = {} # gear key -> Node3D with Tier2 / Tier3 parts
	var tomes: Dictionary = {} # tome id -> {"ribbon": Node3D, "rest": Vector3, "drop": float}
	var lit_curios: Array[String] = []
	var _signature: String = "unset"

	func _ready() -> void:
		sync_from_game()

	func _process(_delta: float) -> void:
		if _game_signature() != _signature:
			sync_from_game()

	func _game_signature() -> String:
		return "%s|%s|%s|%s" % [GameState.equipped_curio, GameState.secondary_curio, str(GameState.gear_tiers), str(GameState.tomes_studied.keys())]

	func sync_from_game() -> void:
		_signature = _game_signature()
		var tiers: Dictionary = {}
		for key in stations.keys():
			tiers[key] = GameState.get_gear_tier(String(key))
		var unlocked: Array = GameState.load_archive().get("curios", ["none"]) if not curios.is_empty() else []
		sync(unlocked, GameState.equipped_curio, GameState.secondary_curio, tiers, GameState.tomes_studied)

	## Dresses the room for a given state (the headless tests call this directly).
	func sync(unlocked: Array, primary: String, secondary: String, tiers: Dictionary, studied: Dictionary) -> void:
		lit_curios.clear()
		var lit_at := Vector3.ZERO
		for id in curios.keys():
			var node := curios[id] as Node3D
			var equipped: bool = id == primary or id == secondary
			var relic := node.find_child("Relic", true, false) as Node3D
			var spot := node.find_child("Spot", true, false) as Node3D
			if relic:
				relic.visible = equipped or unlocked.has(id)
			if spot:
				spot.visible = equipped
			if curio_halos.has(id):
				(curio_halos[id] as Node3D).visible = equipped
			if equipped:
				lit_curios.append(String(id))
				lit_at += node.position
		if spot_light:
			spot_light.visible = not lit_curios.is_empty()
			if not lit_curios.is_empty():
				spot_light.position = lit_at / float(lit_curios.size()) + Vector3(0.0, 0.30, 0.26)
		for key in stations.keys():
			var tier := clampi(int(tiers.get(key, 1)), 1, 3)
			for n in [2, 3]:
				var part := (stations[key] as Node3D).find_child("Tier%d" % n, true, false) as Node3D
				if part:
					part.visible = tier >= n
		for id in tomes.keys():
			var t: Dictionary = tomes[id]
			var ribbon := t["ribbon"] as Node3D
			if ribbon == null:
				continue
			var done := studied.has(id)
			ribbon.position = (t["rest"] as Vector3) + (Vector3(0.0, -float(t["drop"]), 0.0) if done else Vector3.ZERO)
			ribbon.rotation.y = 0.30 if done else 0.0


## The calm idle life of one faculty patron: slow breathing, and a head that drifts a little and
## turns to the Professor when he comes near. The body itself never moves, leans or tilts.
class FacultyIdle extends Node3D:
	const BREATH_SEC := 4.6 # one full breath
	const HEAD_TURN_MAX := 0.42 # radians either way: he turns his head, not his shoulders
	const HEAD_TURN_RATE := 1.5 # how quickly the head follows, per second
	const NOTICE_M := 4.5 # how near the Professor must be to be looked at

	var torso: Node3D = null
	var head: Node3D = null
	var phase: float = 0.0
	var head_yaw: float = 0.0
	var notice_chapter: int = 0 # the chapter in which he is there to be walked up to
	var _t: float = 0.0

	func bind(rig: Node3D, seed_v: float) -> void:
		torso = rig.find_child("Rig_Torso", true, false) as Node3D
		head = rig.find_child("Rig_Head", true, false) as Node3D
		phase = seed_v
		advance(0.0) # start mid-breath, so the first frame is no different from any other

	func is_articulated() -> bool:
		return torso != null and head != null

	func _process(delta: float) -> void:
		advance(delta, Vector2(GameState.player_x, GameState.player_z), GameState.chapter == notice_chapter)

	## Moves him on by `delta` seconds. `walker` is where the Professor stands (x along the room,
	## z across it); the headless tests call this directly.
	func advance(delta: float, walker: Vector2 = Vector2.ZERO, walker_here: bool = false) -> void:
		_t += delta
		if torso:
			var breath := sin(_t * TAU / BREATH_SEC + phase)
			torso.scale = Vector3(1.0 + breath * 0.010, 1.0 + breath * 0.006, 1.0 + breath * 0.008)
		if head == null:
			return
		# left alone, his eye wanders slowly about the room on two slow swells that never line up
		var want := 0.11 * sin(_t * 0.23 + phase * 1.7) + 0.06 * sin(_t * 0.41 + phase)
		if walker_here:
			var here: Vector3 = global_position if is_inside_tree() else position
			var yaw: float = global_rotation.y if is_inside_tree() else rotation.y
			var dx := walker.x - here.x
			var dz := walker.y - here.z
			if Vector2(dx, dz).length() < NOTICE_M:
				want = clampf(wrapf(atan2(-dz, dx) - yaw, -PI, PI), -HEAD_TURN_MAX, HEAD_TURN_MAX)
		head_yaw = lerpf(head_yaw, want, clampf(delta * HEAD_TURN_RATE, 0.0, 1.0))
		head.rotation = Vector3(0.0, head_yaw, 0.018 * sin(_t * 0.31 + phase))


# ----------------------------------------------------------------------------
# Small building blocks
# ----------------------------------------------------------------------------

static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, shadows: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, shadows: bool = false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add(parent, bm, mat, pos, rot_deg, shadows)


## Upright picture plane facing the camera (+z); its texture maps 1:1, edge to edge.
static func _quad(parent: Node3D, size: Vector2, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var qm := QuadMesh.new()
	qm.size = size
	return _add(parent, qm, mat, pos, rot_deg)


## Flat picture plane lying on the floor (faces up); its texture maps 1:1, edge to edge.
static func _flat(parent: Node3D, size: Vector2, pos: Vector3, mat: Material, yaw_deg: float = 0.0) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size
	return _add(parent, pm, mat, pos, Vector3(0.0, yaw_deg, 0.0))


static func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 12) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segs
	cm.rings = 1
	return _add(parent, cm, mat, pos, rot_deg)


static func _wood(name: String) -> StandardMaterial3D:
	return CampusMaterials.carpentry(name)


static func _mat(name: String) -> StandardMaterial3D:
	return CampusMaterials.get_named(name)


## Tallest a foreground piece may stand at depth z without rising above the camera's
## line of sight to the Professor's shoes (camera 2.55 m up, 11.4 m out; he walks at z 0.15).
static func foreground_max_height(z: float) -> float:
	return 2.55 - (11.4 - z) * (2.55 / 11.25)


static func model_path(model: String) -> String:
	return "res://assets/models/prop_campus_%s.glb" % model


## Places one sculpted model, swaps in the shared materials and grounds it with a soft contact shadow.
static func prop(parent: Node3D, model: String, pos: Vector3, yaw_deg: float = 0.0, shadow: Vector2 = Vector2.ZERO, scl: float = 1.0) -> Node3D:
	if not _scenes.has(model):
		_scenes[model] = load(model_path(model)) as PackedScene
	var scene: PackedScene = _scenes[model]
	if scene == null:
		push_warning("Campus model missing: %s" % model)
		return Node3D.new()
	var inst := scene.instantiate() as Node3D
	inst.name = "Campus_" + model
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3.ONE * scl
	inst.set_meta("campus_model", model)
	parent.add_child(inst)
	CampusMaterials.apply_to(inst)
	if shadow != Vector2.ZERO:
		_contact_shadow(parent, Vector3(pos.x, 0.0, pos.z), shadow, yaw_deg)
	return inst


static func _contact_shadow(parent: Node3D, pos: Vector3, size: Vector2, yaw_deg: float = 0.0, strength: float = 0.62) -> void:
	var mat := CampusMaterials.overlay("shadow_%d" % int(strength * 100.0), CampusTextures.soft_blob(), Color(0.0, 0.0, 0.0, strength))
	var sh := _flat(parent, size * 1.5, Vector3(pos.x, 0.022, pos.z), mat, yaw_deg)
	sh.name = "ContactShadow"


static func faculty_path(who: String) -> String:
	return "res://assets/models/char_%s.glb" % who


static func rpg_path(model: String) -> String:
	return "res://assets/models/prop_rpg_%s.glb" % model


static func curio_path(id: String) -> String:
	return "res://assets/models/prop_curio_%s.glb" % id


static func tome_path(model: String) -> String:
	return "res://assets/models/prop_tome_%s.glb" % model


## Places one small sculpted show-piece (a curio or a tome), tagged so the tests can find it.
static func _showpiece(parent: Node3D, path: String, pos: Vector3, yaw_deg: float, tag: String, id: String) -> Node3D:
	if not _scenes.has(path):
		_scenes[path] = load(path) as PackedScene
	var scene: PackedScene = _scenes[path]
	if scene == null:
		push_warning("Show-piece missing: %s" % path)
		return null
	var inst := scene.instantiate() as Node3D
	inst.name = "%s_%s" % [tag.capitalize().replace(" ", ""), id]
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.set_meta(tag, id)
	parent.add_child(inst)
	CampusMaterials.apply_to(inst)
	return inst


## Where curio slot `i` stands inside a vitrine whose model origin is `vitrine`.
static func curio_slot_position(vitrine: Vector3, i: int) -> Vector3:
	var front := i < 4
	var xs: Array = [-0.47, -0.11, 0.25, 0.61] if front else [-0.61, -0.25, 0.11, 0.47]
	return vitrine + Vector3(float(xs[i % 4]), CURIO_SHELF_Y + (0.0 if front else CURIO_RISER_H), 0.075 if front else -0.115)


## The Curio Vitrine's top shelf: eight velvet plinths, a relic on each one that is unlocked, and
## a brass lamp and warm pool of light for the two that are equipped.
static func _curio_display(root: Node3D, show: RpgShowcase, vitrine: Vector3) -> void:
	_box(root, Vector3(1.44, CURIO_RISER_H, 0.17), vitrine + Vector3(0.0, CURIO_SHELF_Y + CURIO_RISER_H * 0.5, -0.115), _mat("VelvetGreen")).set_meta("campus_part", "CurioRiser")
	var halo_mat := CampusMaterials.overlay("curio_pool", CampusTextures.soft_blob(), Color(1.0, 0.72, 0.36, 0.34), true)
	for i in range(CURIO_SLOTS.size()):
		var id := CURIO_SLOTS[i]
		var pos := curio_slot_position(vitrine, i)
		var node := _showpiece(root, curio_path(id), pos, 0.0, "curio", id)
		if node == null:
			continue
		show.curios[id] = node
		var pool := _quad(root, Vector2(0.36, 0.36), pos + Vector3(0.0, 0.13, -0.070), halo_mat)
		pool.name = "CurioPool"
		pool.set_meta("campus_part", "CurioPool")
		show.curio_halos[id] = pool
	var spot := _light(root, vitrine + Vector3(0.0, CURIO_SHELF_Y + 0.30, 0.30), Color(1.0, 0.78, 0.48), 0.95, 1.5)
	spot.name = "CurioSpotLight"
	show.spot_light = spot


## The five study tomes laid out on the Orne Library's reading table, each in a pool of lamplight.
static func _tome_display(root: Node3D, show: RpgShowcase, table: Vector3) -> void:
	var lay: Dictionary = {
		"tome_eibon_folio": [Vector3(-0.36, 0.0, -0.27), 8.0, Vector2(0.30, 0.40)],
		"tome_von_junzt": [Vector3(0.34, 0.0, -0.28), -9.0, Vector2(0.25, 0.37)],
		"tome_polar_survey": [Vector3(-0.83, 0.0, 0.27), 14.0, Vector2(0.26, 0.33)],
		"tome_coast_almanac": [Vector3(0.75, 0.0, 0.30), -13.0, Vector2(0.15, 0.23)],
		"tome_pabodie_drill": [Vector3(1.10, 0.0, 0.31), 6.0, Vector2(0.215, 0.29)],
	}
	var pool_mat := CampusMaterials.overlay("tome_pool", CampusTextures.soft_blob(), Color(1.0, 0.80, 0.46, 0.20), true)
	for id in TOME_MODELS.keys():
		var info: Array = TOME_MODELS[id]
		var spot: Array = lay[id]
		var pos: Vector3 = table + (spot[0] as Vector3) + Vector3(0.0, TABLE_TOP_Y, 0.0)
		var node := _showpiece(root, tome_path(String(info[0])), pos, float(spot[1]), "tome", String(id))
		if node == null:
			continue
		var ribbon := node.find_child("Rig_Ribbon", true, false) as Node3D
		show.tomes[id] = {"ribbon": ribbon, "rest": ribbon.position if ribbon else Vector3.ZERO, "drop": float(info[1])}
		var size: Vector2 = spot[2]
		var pool := _flat(root, size + Vector2(0.26, 0.26), Vector3(pos.x, TABLE_TOP_Y + 0.004, pos.z), pool_mat, float(spot[1]))
		pool.name = "TomeLampPool"
		pool.set_meta("campus_part", "TomeLampPool")


## One of the faculty patrons, standing behind the walking lane and turned to face it.
## The sculpted figures face +x, so a yaw of -90 looks straight out at the lane.
static func _faculty(parent: Node3D, who: String, pos: Vector3, yaw_deg: float = -90.0) -> FacultyIdle:
	var npc := FacultyIdle.new()
	npc.name = "Faculty_" + who
	npc.set_meta("campus_faculty", who)
	npc.position = pos
	npc.rotation_degrees.y = yaw_deg
	parent.add_child(npc)
	var key := "char_" + who
	if not _scenes.has(key):
		_scenes[key] = load(faculty_path(who)) as PackedScene
	var scene: PackedScene = _scenes[key]
	if scene == null:
		push_warning("Faculty model missing: %s" % who)
		return npc
	var rig := scene.instantiate() as Node3D
	rig.name = "Rig"
	Actors3D.apply_companion_clean_ink(rig)
	npc.add_child(rig)
	npc.bind(rig, pos.x * 1.3 + 0.7)
	_contact_shadow(parent, Vector3(pos.x, 0.0, pos.z + 0.04), Vector2(0.52, 0.42), 0.0)
	return npc


## One of the Study's gear and commission pieces. Wall pieces hang with their back on the wall;
## the rest stand on the floor over a contact shadow.
static func _rpg_prop(parent: Node3D, model: String, pos: Vector3, yaw_deg: float = 0.0, shadow: Vector2 = Vector2.ZERO) -> Node3D:
	var key := "rpg_" + model
	if not _scenes.has(key):
		_scenes[key] = load(rpg_path(model)) as PackedScene
	var scene: PackedScene = _scenes[key]
	if scene == null:
		push_warning("RPG prop missing: %s" % model)
		return Node3D.new()
	var inst := scene.instantiate() as Node3D
	inst.name = "Rpg_" + model
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.set_meta("rpg_prop", model)
	parent.add_child(inst)
	CampusMaterials.apply_to(inst)
	if shadow != Vector2.ZERO:
		_contact_shadow(parent, Vector3(pos.x, 0.0, pos.z), shadow, yaw_deg)
	return inst


## Shade laid over a seam: black, full along the quad's top edge and gone by its bottom edge.
static func _shade(strength: float) -> StandardMaterial3D:
	return CampusMaterials.overlay("shade_%d" % int(strength * 100.0), CampusTextures.edge_fade(), Color(0.0, 0.0, 0.0, strength))


## Cool moonlight slanting in through a window and down to the floor in front of it.
static func _moon_shaft(parent: Node3D, pos: Vector3, size: Vector2) -> void:
	var mat := CampusMaterials.overlay("moon_shaft", CampusTextures.light_shaft(), Color(0.52, 0.66, 1.0, 0.19), true)
	var shaft := _quad(parent, size, pos, mat, Vector3(-MOON_SHAFT_TILT, 0.0, 0.0))
	shaft.name = "MoonShaft"
	shaft.set_meta("campus_part", "MoonShaft")


## Lamplight thrown back off a surface: a warm additive pool lying flat on a desk top or the floor
## (no light is added, so the eight-light budget is untouched).
static func _bounce(parent: Node3D, pos: Vector3, size: Vector2, tint: Color) -> void:
	var mat := CampusMaterials.overlay("bounce_%s" % tint.to_html(), CampusTextures.soft_blob(), tint, true)
	var b := _flat(parent, size, pos, mat)
	b.name = "LampBounce"
	b.set_meta("campus_part", "LampBounce")


## Cold dusk coming in at a window: a faint blue-grey shaft leaning out from the glass and a pool
## of it on the floor below, both behind the walking lane. It is the cool half of the room's
## warm-against-cool contrast.
static func _twilight_spill(parent: Node3D, x: float, sill_y: float, w: float, h: float) -> void:
	var shaft_mat := CampusMaterials.overlay("twilight_shaft", CampusTextures.light_shaft(), Color(0.46, 0.62, 0.96, 0.18), true)
	var reach := minf(1.9, LANE_CLEAR_Z - (WALL_Z + 0.12) - 0.05)
	var shaft_len := (sill_y + h * 0.55) / cos(deg_to_rad(TWILIGHT_TILT))
	var shaft := _quad(parent, Vector2(w * 1.05, shaft_len), Vector3(x, (sill_y + h * 0.55) * 0.5, WALL_Z + 0.12 + reach * 0.5), shaft_mat, Vector3(-TWILIGHT_TILT, 0.0, 0.0))
	shaft.name = "TwilightShaft"
	shaft.set_meta("campus_part", "TwilightShaft")
	var pool_mat := CampusMaterials.overlay("twilight_pool", CampusTextures.soft_blob(), Color(0.40, 0.56, 0.92, 0.32), true)
	var pool := _flat(parent, Vector2(w + 1.6, reach), Vector3(x, 0.0185, WALL_Z + 0.12 + reach * 0.5), pool_mat)
	pool.name = "TwilightPool"
	pool.set_meta("campus_part", "TwilightPool")


static func _halo(parent: Node3D, amb: CampusAmbience, pos: Vector3, size: float, tint: Color, fire: bool = false) -> void:
	var key := "halo_%s" % tint.to_html()
	var mat := CampusMaterials.overlay(key, CampusTextures.soft_blob(), tint, true)
	var h := _quad(parent, Vector2(size, size), pos, mat)
	h.name = "Halo"
	amb.halos.append({"node": h, "scale": Vector3.ONE, "seed": pos.x * 3.1 + pos.y, "fire": fire})


static func _light(parent: Node3D, pos: Vector3, color: Color, energy: float, rng: float, shadows: bool = false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.15
	l.position = pos
	l.shadow_enabled = shadows
	if shadows:
		l.shadow_bias = 0.06
		l.shadow_blur = 2.0
	parent.add_child(l)
	return l


static func _serif_font() -> Font:
	if _serif == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Georgia", "Times New Roman", "Liberation Serif", "DejaVu Serif", "Noto Serif", "serif"])
		sf.font_weight = 600
		_serif = sf
	return _serif


## A painted signboard with gilt letters big enough to read from the walking lane.
static var _sign_board_mat: StandardMaterial3D
static var _sign_frame_mat: StandardMaterial3D


static func _sign(parent: Node3D, x: float, y: float, text: String, letter_h: float = 0.20) -> Label3D:
	var board_w := maxf(1.7, float(text.length()) * letter_h * 0.80 + 0.45)
	var z := WALL_Z + 0.10
	# The board is dead matte and its frame a satin brass: polished, both threw a specular wash
	# across the lettering from some camera positions.
	if _sign_board_mat == null:
		_sign_board_mat = StandardMaterial3D.new()
		_sign_board_mat.albedo_color = Color(0.036, 0.028, 0.024)
		_sign_board_mat.roughness = 0.96
		_sign_board_mat.metallic_specular = 0.03
		_sign_frame_mat = _mat("Gilt").duplicate() as StandardMaterial3D
		_sign_frame_mat.roughness = 0.62
		_sign_frame_mat.metallic_specular = 0.30
		_sign_frame_mat.normal_enabled = false
	_box(parent, Vector3(board_w, letter_h + 0.26, 0.06), Vector3(x, y, z), _sign_board_mat)
	_box(parent, Vector3(board_w + 0.08, 0.035, 0.08), Vector3(x, y + (letter_h + 0.26) * 0.5, z), _sign_frame_mat)
	_box(parent, Vector3(board_w + 0.08, 0.035, 0.08), Vector3(x, y - (letter_h + 0.26) * 0.5, z), _sign_frame_mat)
	for sx in [-1.0, 1.0]:
		_box(parent, Vector3(0.035, letter_h + 0.26, 0.08), Vector3(x + sx * (board_w * 0.5 + 0.022), y, z), _sign_frame_mat)
	var lbl := Label3D.new()
	lbl.name = "RoomSign"
	lbl.set_meta("campus_part", "RoomSign")
	lbl.text = text
	lbl.font = _serif_font()
	lbl.font_size = 64
	lbl.pixel_size = letter_h / 46.0
	lbl.modulate = Color(0.86, 0.70, 0.37) # a shade under the glow pass's bright-pass knee, so the letters do not bloom
	lbl.outline_size = 6
	lbl.outline_modulate = Color(0.06, 0.035, 0.02)
	lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	lbl.position = Vector3(x, y, z + 0.04)
	parent.add_child(lbl)
	return lbl


## Carved door (with fanlight) under a signboard naming where it leads.
static func _door(parent: Node3D, x: float, sign_text: String, sign_dx: float = 0.0) -> Node3D:
	var d := prop(parent, "door", Vector3(x, 0.0, WALL_Z + 0.15))
	_sign(parent, x + sign_dx, 4.12, sign_text, 0.19 if sign_text.length() <= 12 else 0.155)
	return d


## Brightness of the night outside when no lightning is playing.
const VIEW_GLOW := 0.85


## One light of a window, back to front: the night view of Arkham, a swaying oak bough, drifting
## mist, the lead cames with their condensation, and rain running down the outside of the glass.
## Each is one QuadMesh the size of the light, with a texture drawn for that shape and mapped 1:1.
static func _window_layers(parent: Node3D, amb: CampusAmbience, size: Vector2, pos: Vector3, diamond: bool) -> void:
	var aspect := size.x / size.y
	var variant := int(absf(roundf(pos.x * 2.0))) % 4
	var vkey := "%d_%d" % [variant, int(round(aspect * 100.0))]
	var glass := CampusMaterials.picture("arkham_" + vkey, WindowViews.arkham_night(variant, aspect), 0.25, VIEW_GLOW)
	_quad(parent, size, pos, glass).set_meta("campus_part", "WindowGlass")
	amb.add_window_view(glass, VIEW_GLOW)

	var oak := CampusMaterials.overlay("oak_" + vkey, WindowViews.oak_branches(variant, aspect), Color.WHITE)
	oak.render_priority = 1
	var bough := _quad(parent, size, pos + Vector3(0.0, 0.0, 0.003), oak)
	bough.set_meta("campus_part", "WindowBranches")
	amb.branches.append({"node": bough, "seed": pos.x * 1.7})

	var mist := CampusMaterials.overlay("window_mist", WindowViews.mist(), Color(1.0, 1.0, 1.0, 0.42)).duplicate() as StandardMaterial3D
	mist.render_priority = 2
	mist.uv1_offset = Vector3(fposmod(pos.x * 0.23, 1.0), 0.0, 0.0)
	_quad(parent, size, pos + Vector3(0.0, 0.0, 0.006), mist).set_meta("campus_part", "WindowMist")
	amb.mist_materials.append(mist)

	var lead := CampusMaterials.overlay("lead_%d_%d_%s" % [int(round(size.x * 100.0)), int(round(size.y * 100.0)), "d" if diamond else "s"], WindowViews.leading(size, diamond), Color.WHITE)
	lead.render_priority = 3
	_quad(parent, size, pos + Vector3(0.0, 0.0, 0.009), lead).set_meta("campus_part", "WindowLeading")

	var rain := CampusMaterials.overlay("rain_src", CampusTextures.rain_streaks(), Color(0.86, 0.92, 1.0, 0.55)).duplicate() as StandardMaterial3D
	rain.render_priority = 4
	rain.uv1_scale = Vector3(maxf(1.0, roundf(size.x / 0.9)), maxf(1.0, roundf(size.y / 1.8)), 1.0)
	rain.uv1_offset = Vector3(0.0, fposmod(pos.x * 0.37, 1.0), 0.0)
	_quad(parent, size, pos + Vector3(0.0, 0.0, 0.012), rain).set_meta("campus_part", "WindowRain")
	amb.rain_materials.append(rain)


## A small tracery light: cloud only, behind diamond cames.
static func _sky_light(parent: Node3D, amb: CampusAmbience, size: Vector2, pos: Vector3) -> void:
	var aspect := size.x / size.y
	var glass := CampusMaterials.picture("arkham_sky_%d" % int(round(aspect * 100.0)), WindowViews.arkham_night(1, aspect, true), 0.25, VIEW_GLOW)
	_quad(parent, size, pos, glass).set_meta("campus_part", "WindowSky")
	amb.add_window_view(glass, VIEW_GLOW)
	var lead := CampusMaterials.overlay("lead_%d_%d_d" % [int(round(size.x * 100.0)), int(round(size.y * 100.0))], WindowViews.leading(size, true), Color.WHITE)
	lead.render_priority = 3
	_quad(parent, size, pos + Vector3(0.0, 0.0, 0.009), lead)


## Leaded window on the back wall with rain running down the outside of the glass.
static func _window(parent: Node3D, amb: CampusAmbience, x: float, sill_y: float, w: float, h: float, frame: Material, curtains: bool, drape: String = "Velvet", diamond: bool = false) -> void:
	var cy := sill_y + h * 0.5
	var z := WALL_Z + 0.03
	_window_layers(parent, amb, Vector2(w, h), Vector3(x, cy, z), diamond)
	_twilight_spill(parent, x, sill_y, w, h)
	# frame: jambs, head, deep sill and one mullion
	for sx in [-1.0, 1.0]:
		_box(parent, Vector3(0.14, h + 0.20, 0.16), Vector3(x + sx * (w * 0.5 + 0.07), cy, z + 0.05), frame)
	_box(parent, Vector3(w + 0.40, 0.14, 0.18), Vector3(x, sill_y + h + 0.07, z + 0.06), frame)
	_box(parent, Vector3(w + 0.50, 0.10, 0.30), Vector3(x, sill_y - 0.05, z + 0.10), frame)
	if w > 1.2:
		_box(parent, Vector3(0.07, h, 0.08), Vector3(x, cy, z + 0.04), frame)
	_box(parent, Vector3(w, 0.06, 0.08), Vector3(x, sill_y + h * 0.62, z + 0.04), frame)
	if curtains:
		var velvet := _mat(drape)
		for sx in [-1.0, 1.0]:
			for fi in range(4):
				_cyl(parent, 0.085, h + 0.75, Vector3(x + sx * (w * 0.5 + 0.20 + float(fi) * 0.105), cy - 0.10, z + 0.16 + 0.03 * float(fi % 2)), velvet, Vector3.ZERO, 8)
			_box(parent, Vector3(0.50, 0.06, 0.20), Vector3(x + sx * (w * 0.5 + 0.36), sill_y + 0.55, z + 0.20), _mat("Gilt"))
		_cyl(parent, 0.028, w + 1.5, Vector3(x, sill_y + h + 0.36, z + 0.20), _mat("Brass"), Vector3(0.0, 0.0, 90.0), 8)
		for sx in [-1.0, 1.0]:
			var ball := SphereMesh.new()
			ball.radius = 0.06
			ball.height = 0.12
			_add(parent, ball, _mat("Brass"), Vector3(x + sx * (w * 0.5 + 0.78), sill_y + h + 0.36, z + 0.20))


## Flames, rising sparks and a flickering light in a firebox whose floor centre is `pos`.
static func _fire(parent: Node3D, amb: CampusAmbience, pos: Vector3, width: float, energy: float, rng: float) -> void:
	var flame_mat := CampusMaterials.overlay("flame", CampusTextures.flame(), Color(1.0, 0.92, 0.80, 0.92), true)
	var n := 5
	for i in range(n):
		var t := (float(i) / float(n - 1)) - 0.5
		var fh := width * (0.62 - absf(t) * 0.42)
		var q := QuadMesh.new()
		q.size = Vector2(width * 0.34, fh)
		q.center_offset = Vector3(0.0, fh * 0.5, 0.0)
		var f := _add(parent, q, flame_mat, pos + Vector3(t * width * 0.72, 0.16, 0.02 + 0.03 * float(i % 2)))
		f.name = "Flame"
		amb.flames.append({"node": f, "scale": Vector3.ONE, "seed": float(i) * 1.9 + pos.x})
	var light := _light(parent, pos + Vector3(0.0, 0.70, 1.45), Color(1.0, 0.58, 0.26), energy, rng)
	light.name = "FireLight"
	amb.fire_lights.append({"light": light, "base": energy, "seed": pos.x})
	_halo(parent, amb, pos + Vector3(0.0, 0.45, 0.30), width * 2.6, Color(1.0, 0.50, 0.18, 0.20), true)

	var sparks := CPUParticles3D.new()
	sparks.name = "Embers"
	sparks.set_meta("campus_part", "Embers")
	sparks.amount = 16
	sparks.lifetime = 1.7
	sparks.preprocess = 1.7
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(width * 0.32, 0.03, 0.06)
	sparks.direction = Vector3(0.0, 1.0, 0.0)
	sparks.spread = 22.0
	sparks.gravity = Vector3(0.0, 0.45, 0.0)
	sparks.initial_velocity_min = 0.35
	sparks.initial_velocity_max = 0.95
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.2
	var sq := QuadMesh.new()
	sq.size = Vector2(0.03, 0.03)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(1.0, 0.62, 0.22)
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sq.material = sm
	sparks.mesh = sq
	sparks.position = pos + Vector3(0.0, 0.35, 0.05)
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sparks)


## Slow golden dust hanging in the lamplight.
static func _dust(parent: Node3D, room_len: float) -> void:
	var dust := CPUParticles3D.new()
	dust.name = "DustMotes"
	dust.set_meta("campus_part", "DustMotes")
	dust.amount = 54
	dust.lifetime = 11.0
	dust.preprocess = 11.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(room_len * 0.5, 1.9, 2.0)
	dust.direction = Vector3(1.0, 0.2, 0.0)
	dust.spread = 180.0
	dust.gravity = Vector3(0.012, -0.010, 0.0)
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.07
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.86, 0.60, 0.0))
	grad.add_point(0.25, Color(1.0, 0.86, 0.60, 0.30))
	grad.add_point(0.75, Color(1.0, 0.86, 0.60, 0.30))
	grad.set_color(grad.get_point_count() - 1, Color(1.0, 0.86, 0.60, 0.0))
	dust.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.022, 0.022)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	dust.mesh = q
	dust.position = Vector3(room_len * 0.5, 2.5, 0.2)
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(dust)


static func _chandelier(parent: Node3D, amb: CampusAmbience, x: float, z: float, energy: float, shadows: bool) -> void:
	prop(parent, "chandelier", Vector3(x, ROOM_H - 0.04, z))
	var l := _light(parent, Vector3(x, 4.25, z + 0.35), Color(1.0, 0.86, 0.66), energy, 11.5, shadows)
	l.name = "ChandelierLight"
	amb.lamp_lights.append({"light": l, "base": energy, "seed": x})
	_halo(parent, amb, Vector3(x, 4.78, z + 0.62), 2.3, Color(1.0, 0.78, 0.44, 0.16))


static func _sconce(parent: Node3D, amb: CampusAmbience, x: float, y: float) -> void:
	prop(parent, "sconce", Vector3(x, y, WALL_Z + 0.02))
	_halo(parent, amb, Vector3(x, y + 0.14, WALL_Z + 0.36), 1.25, Color(1.0, 0.76, 0.42, 0.20))


static func _portrait(parent: Node3D, x: float, y: float, variant: int) -> void:
	prop(parent, "portrait_frame", Vector3(x, y, WALL_Z + 0.07))
	_quad(parent, Vector2(0.80, 1.10), Vector3(x, y, WALL_Z + 0.092), CampusMaterials.picture("portrait_%d" % variant, CampusTextures.portrait(variant), 0.62)).set_meta("campus_part", "PortraitCanvas")


## A framed picture from WallArt, drawn for exactly this size and mapped 1:1 onto its quad.
static func _hang(parent: Node3D, pos: Vector3, size: Vector2, key: String, tex: Texture2D, frame: Material, part: String) -> void:
	_box(parent, Vector3(size.x + 0.16, size.y + 0.16, 0.05), Vector3(pos.x, pos.y, pos.z), frame)
	_quad(parent, size, Vector3(pos.x, pos.y, pos.z + 0.03), CampusMaterials.picture("art_" + key, tex, 0.88, 0.0, Color(0.60, 0.55, 0.46))).set_meta("campus_part", part)


## A paper pinned to the cork, a little crooked, with a brass pin through its top edge.
static func _pinned(parent: Node3D, size: Vector2, pos: Vector3, key: String, tex: Texture2D, tilt_deg: float, part: String) -> void:
	_quad(parent, size, pos, CampusMaterials.picture("art_" + key, tex, 0.93, 0.0, Color(0.70, 0.66, 0.57)), Vector3(0.0, 0.0, tilt_deg)).set_meta("campus_part", part)
	var pin := SphereMesh.new()
	pin.radius = 0.011
	pin.height = 0.022
	_add(parent, pin, _mat("Brass"), pos + Vector3(-sin(deg_to_rad(tilt_deg)) * size.y * 0.44, cos(deg_to_rad(tilt_deg)) * size.y * 0.44, 0.008))


## A framed flat picture (map, chart, cork board).
static func _framed(parent: Node3D, pos: Vector3, size: Vector2, picture: Material, frame: Material) -> void:
	_box(parent, Vector3(size.x + 0.16, size.y + 0.16, 0.05), Vector3(pos.x, pos.y, pos.z), frame)
	_quad(parent, size, Vector3(pos.x, pos.y, pos.z + 0.03), picture)


## A loose pile of closed books for the foreground (never taller than FOREGROUND_MAX_H).
static func _book_pile(parent: Node3D, pos: Vector3, count: int, seed_v: int) -> void:
	var names := ["BookRed", "BookGreen", "BookNavy", "BookOchre", "BookCalf", "BookBlack"]
	var y := 0.0
	for i in range(count):
		var th := 0.045 + float((seed_v * 7 + i * 13) % 5) * 0.008
		var bw := 0.30 - float((seed_v + i * 3) % 4) * 0.02
		if y + th > FOREGROUND_MAX_H:
			break
		_box(parent, Vector3(bw, th, bw * 0.72), Vector3(pos.x + float((i * 5 + seed_v) % 3 - 1) * 0.012, pos.y + y + th * 0.5, pos.z), _mat(names[(seed_v + i * 5) % names.size()]),
			Vector3(0.0, float((seed_v * 11 + i * 23) % 40) - 20.0, 0.0), true)
		_box(parent, Vector3(bw - 0.02, th - 0.012, 0.005), Vector3(pos.x, pos.y + y + th * 0.5, pos.z + bw * 0.36), _mat("Paper"), Vector3(0.0, float((seed_v * 11 + i * 23) % 40) - 20.0, 0.0))
		y += th
	_contact_shadow(parent, Vector3(pos.x, 0.0, pos.z), Vector2(0.42, 0.34), 0.0, 0.5)


# ----------------------------------------------------------------------------
# The room shell
# ----------------------------------------------------------------------------

## Floor, back wall, end walls, wainscot and beamed ceiling for a room `room_len` long.
## style keys: floor (Texture2D), floor_tile (m), floor_rough, wall (Texture2D, or null for dressed stone),
## wall_tile (m), wood (wainscot timber), trim (darker timber), wainscot_h.
static func _shell(root: Node3D, room_len: float, style: Dictionary) -> void:
	var x0 := -2.0
	var segs := int(ceil((room_len + 4.0) / SEG))
	var depth := FRONT_Z - WALL_Z
	var mid_z := (FRONT_Z + WALL_Z) * 0.5
	var floor_tile: float = style["floor_tile"]
	var floor_mat := CampusMaterials.tiled("floor_" + String(style["key"]), style["floor"], Vector2(SEG / floor_tile, depth / floor_tile), float(style["floor_rough"]), StudyTextures.get_wood_normal() if bool(style.get("floor_wood", true)) else CampusTextures.flagstone_normal(), 0.22 if bool(style.get("floor_wood", true)) else 0.70)
	floor_mat.metallic_specular = minf(floor_mat.metallic_specular, FLOOR_SPECULAR_MAX)
	var wall_mat: Material
	if style.get("wall") != null:
		var wt: float = style["wall_tile"]
		wall_mat = CampusMaterials.tiled("wall_" + String(style["key"]), style["wall"], Vector2(SEG / wt, ROOM_H / wt), 0.90)
	else:
		wall_mat = CampusMaterials.masonry("Stone")
	var wood := _wood(String(style["wood"]))
	var trim := _wood(String(style["trim"]))
	var wh: float = style["wainscot_h"]
	var ceil_mat := _wood("Walnut")

	for i in range(segs):
		var cx := x0 + SEG * (float(i) + 0.5)
		# floor and ceiling
		_flat(root, Vector2(SEG, depth), Vector3(cx, 0.0, mid_z), floor_mat).set_meta("campus_part", "Floor")
		var cp := PlaneMesh.new()
		cp.size = Vector2(SEG, depth)
		_add(root, cp, ceil_mat, Vector3(cx, ROOM_H, mid_z), Vector3(180.0, 0.0, 0.0)).set_meta("campus_part", "Ceiling")
		# back wall
		_quad(root, Vector2(SEG, ROOM_H), Vector3(cx, ROOM_H * 0.5, WALL_Z), wall_mat).set_meta("campus_part", "BackWall")
		# depth at the seams: shade on the floor along the skirting, and on the wall under the crown moulding
		_flat(root, Vector2(SEG, 1.50), Vector3(cx, 0.016, WALL_Z + 0.10 + 0.75), _shade(0.55)).set_meta("campus_part", "SeamShadowFloor")
		_quad(root, Vector2(SEG, 1.30), Vector3(cx, ROOM_H - 0.32 - 0.65, WALL_Z + 0.012), _shade(0.42)).set_meta("campus_part", "SeamShadowCrown")
		# wainscot: skirting, panelled dado, moulded cap
		_box(root, Vector3(SEG, 0.20, 0.10), Vector3(cx, 0.10, WALL_Z + 0.05), trim)
		_box(root, Vector3(SEG, wh - 0.20, 0.05), Vector3(cx, 0.20 + (wh - 0.20) * 0.5, WALL_Z + 0.025), wood)
		_box(root, Vector3(SEG, 0.09, 0.12), Vector3(cx, wh, WALL_Z + 0.06), trim)
		for p in range(4):
			var px := cx - SEG * 0.5 + 0.75 + float(p) * 1.5
			_box(root, Vector3(1.22, wh - 0.52, 0.03), Vector3(px, 0.24 + (wh - 0.24) * 0.5, WALL_Z + 0.06), trim)
			_box(root, Vector3(1.06, wh - 0.68, 0.03), Vector3(px, 0.24 + (wh - 0.24) * 0.5, WALL_Z + 0.075), wood)
		# crown moulding and two ceiling beams per bay
		_box(root, Vector3(SEG, 0.22, 0.20), Vector3(cx, ROOM_H - 0.11, WALL_Z + 0.10), trim)
		_box(root, Vector3(SEG, 0.10, 0.32), Vector3(cx, ROOM_H - 0.27, WALL_Z + 0.07), wood)
		for bx in [-1.5, 1.5]:
			_box(root, Vector3(0.30, 0.30, depth), Vector3(cx + bx, ROOM_H - 0.15, mid_z), trim)

	# end walls close the box so nothing outside the room can ever be seen
	var end_mat: Material = wall_mat
	if style.get("wall") != null:
		var wt2: float = style["wall_tile"]
		end_mat = CampusMaterials.tiled("endwall_" + String(style["key"]), style["wall"], Vector2(depth / wt2, ROOM_H / wt2), 0.90)
	for side in [-1.0, 1.0]:
		var ex: float = -0.9 if side < 0.0 else room_len + 0.9
		var yaw := 90.0 if side < 0.0 else -90.0
		_quad(root, Vector2(depth, ROOM_H), Vector3(ex, ROOM_H * 0.5, mid_z), end_mat, Vector3(0.0, yaw, 0.0)).set_meta("campus_part", "EndWall")
		var inx: float = ex - side * 0.03
		_box(root, Vector3(0.06, wh - 0.20, depth), Vector3(inx, 0.20 + (wh - 0.20) * 0.5, mid_z), wood)
		_box(root, Vector3(0.12, 0.20, depth), Vector3(inx - side * 0.03, 0.10, mid_z), trim)
		_box(root, Vector3(0.14, 0.09, depth), Vector3(inx - side * 0.04, wh, mid_z), trim)
		_box(root, Vector3(0.22, 0.22, depth), Vector3(inx - side * 0.08, ROOM_H - 0.11, mid_z), trim)
		# the corner itself falls into shade, on the back wall and across the floor
		_quad(root, Vector2(ROOM_H, 1.70), Vector3(ex - side * 0.85, ROOM_H * 0.5, WALL_Z + 0.014), _shade(0.50), Vector3(0.0, 0.0, 90.0 * -side)).set_meta("campus_part", "SeamShadowCorner")
		_flat(root, Vector2(depth, 1.70), Vector3(ex - side * 0.85, 0.017, mid_z), _shade(0.40), 90.0 * -side).set_meta("campus_part", "SeamShadowCorner")
		# corner post where the end wall meets the back wall
		_box(root, Vector3(0.26, ROOM_H, 0.26), Vector3(ex - side * 0.13, ROOM_H * 0.5, WALL_Z + 0.13), trim)


# ----------------------------------------------------------------------------
# Rooms
# ----------------------------------------------------------------------------

## The wool runner under the walking lane, laid exactly where GameState says footsteps fall on rug.
static func _runner(root: Node3D, room: String, mat: Material) -> void:
	var info: Dictionary = GameState.CAMPUS_ROOMS[room]
	var x0: float = info["rug_x0"]
	var x1: float = info["rug_x1"]
	var rug := _flat(root, Vector2(x1 - x0, 2.25), Vector3((x0 + x1) * 0.5, 0.010, 0.05), mat)
	rug.set_meta("campus_part", "RugRunner")


static func build_room(room: String) -> Node3D:
	var root := Node3D.new()
	root.name = "CampusRoom_" + room
	root.set_meta("campus_room", room)
	var amb := CampusAmbience.new()
	amb.name = "Ambience"
	root.add_child(amb)
	match room:
		"library":
			_build_library(root, amb)
		"lounge":
			_build_lounge(root, amb)
		_:
			_build_study(root, amb)
	_dust(root, float(GameState.CAMPUS_ROOMS[room if GameState.CAMPUS_ROOMS.has(room) else "study"]["len"]))
	return root


static func _hot_x(kind: String, fallback: float, to_room: String = "") -> float:
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == kind and (to_room == "" or String(h.get("to", "")) == to_room):
			return float(h["x"])
	return fallback


static func _build_study(root: Node3D, amb: CampusAmbience) -> void:
	var room_len: float = GameState.CAMPUS_ROOMS["study"]["len"]
	_shell(root, room_len, {
		"key": "study", "floor": StudyTextures.get_plank_floor_albedo(), "floor_tile": 2.0, "floor_rough": 0.62,
		"wall": CampusTextures.damask("study", Color(0.105, 0.165, 0.130), Color(0.150, 0.225, 0.170)), "wall_tile": 1.2,
		"wood": "Walnut", "trim": "Mahogany", "wainscot_h": 1.40,
	})
	var x_hearth := _hot_x("campus_faculty_hearth", 3.6)
	var x_vitrine := _hot_x("museum_cabinet", 7.2)
	var x_door_lib := _hot_x("campus_door", 10.2, "library")
	var x_desk := _hot_x("casebook_desk", 13.4)
	var x_radio := _hot_x("lead_antarctica", 16.0)
	var x_pin := _hot_x("campus_noticeboard", 18.4)
	var x_crate := _hot_x("lead_arkham_blackout", 20.6)
	var x_gate := _hot_x("campus_gate", 22.6)

	# Carpets: a long runner under the walking lane and two room carpets toward the camera
	var runner := CampusMaterials.rug("rug_study_runner", CampusTextures.rug("study", Color(0.215, 0.062, 0.058), Color(0.062, 0.078, 0.135), Color(0.40, 0.29, 0.14), Color(0.56, 0.50, 0.39)))
	_runner(root, "study", runner)
	var carpet := CampusMaterials.rug("rug_study_carpet", CampusTextures.rug("study_sq", Color(0.062, 0.078, 0.135), Color(0.215, 0.062, 0.058), Color(0.40, 0.29, 0.14), Color(0.56, 0.50, 0.39), false))
	_flat(root, Vector2(5.4, 3.8), Vector3(6.2, 0.010, 3.75), carpet).set_meta("campus_part", "RugCarpet")
	_flat(root, Vector2(5.4, 3.8), Vector3(18.6, 0.010, 3.75), carpet).set_meta("campus_part", "RugCarpet")

	# Left end: bookcase, the carved fireplace and the wingback drawn up to it
	prop(root, "bookcase", Vector3(1.20, 0.0, WALL_Z + 0.24), 0.0, Vector2(1.9, 0.7))
	prop(root, "fireplace", Vector3(x_hearth, 0.0, WALL_Z + 0.42), 0.0, Vector2(2.8, 1.2))
	_fire(root, amb, Vector3(x_hearth, 0.20, WALL_Z + 0.44), 0.86, 2.1, 8.5)
	prop(root, "wingback", Vector3(x_hearth + 2.05, 0.0, -2.18), -32.0, Vector2(1.5, 1.1))
	# Dyer & Pabodie's canvas field pack by the hearth
	_box(root, Vector3(0.52, 0.42, 0.30), Vector3(x_hearth - 1.52, 0.21, -2.10), _mat("Canvas"), Vector3(0.0, 14.0, 0.0), true)
	_box(root, Vector3(0.56, 0.10, 0.34), Vector3(x_hearth - 1.52, 0.45, -2.10), _mat("LeatherBrown"), Vector3(0.0, 14.0, 0.0))
	_cyl(root, 0.045, 0.46, Vector3(x_hearth - 1.20, 0.23, -2.02), _mat("Brass"))
	_contact_shadow(root, Vector3(x_hearth - 1.45, 0.0, -2.08), Vector2(0.8, 0.5))

	# Curio vitrine, longcase clock (swinging pendulum) and the door to the Library
	prop(root, "vitrine", Vector3(x_vitrine, 0.0, WALL_Z + 0.30), 0.0, Vector2(1.8, 0.8))
	# Lake's two lithograph plates above it: the strata, and what was found in them
	_hang(root, Vector3(x_vitrine - 0.40, 3.28, WALL_Z + 0.05), Vector2(0.55, 0.75), "strata_0", WallArt.strata_plate(0, 0.55 / 0.75), _wood("Walnut"), "PlateStrata")
	_hang(root, Vector3(x_vitrine + 0.40, 3.28, WALL_Z + 0.05), Vector2(0.55, 0.75), "strata_1", WallArt.strata_plate(1, 0.55 / 0.75), _wood("Walnut"), "PlateStrata")
	var clock := prop(root, "grandfather_clock", Vector3(8.62, 0.0, WALL_Z + 0.22), 0.0, Vector2(0.8, 0.6))
	var pend := clock.find_child("Rig_Pendulum", true, false) as Node3D
	if pend:
		amb.pendulums.append(pend)
	_quad(clock, Vector2(0.32, 0.32), Vector3(0.0, 2.08, 0.1575), CampusMaterials.picture("clock_dial", StudyTextures.get_clock_face_albedo(), 0.6)).set_meta("campus_part", "ClockDial")
	_door(root, x_door_lib, "ORNE LIBRARY")

	# The desk: casebook, banker's lamp, swivel chair; bookcase and Arkham map behind
	prop(root, "bookcase", Vector3(x_desk - 1.05, 0.0, WALL_Z + 0.24), 0.0, Vector2(1.9, 0.7))
	prop(root, "desk", Vector3(x_desk, 0.0, -1.72), 0.0, Vector2(2.1, 1.3))
	# the morning's post, under seal, in a brass tray at the desk's near corner
	prop(root, "mail_tray", Vector3(x_desk - 0.58, DESK_TOP_Y, -1.72 + 0.14), -9.0)
	var lamp_pos := Vector3(x_desk + 0.66, 1.22, -1.72 - 0.16)
	# the bulb is warm tungsten; only the glass shade (the halo) is green
	var dl := _light(root, lamp_pos + Vector3(0.0, 0.05, 0.30), Color(1.0, 0.84, 0.56), 1.40, 3.6)
	dl.name = "BankerLampLight"
	amb.lamp_lights.append({"light": dl, "base": 1.40, "seed": 4.0})
	_bounce(root, Vector3(x_desk + 0.50, DESK_TOP_Y + 0.004, -1.72), Vector2(1.25, 0.80), Color(1.0, 0.74, 0.36, 0.34))
	_bounce(root, Vector3(x_desk + 0.30, 0.0185, -2.05), Vector2(3.2, 1.65), Color(1.0, 0.64, 0.28, 0.29))
	_halo(root, amb, lamp_pos + Vector3(0.0, 0.0, 0.22), 0.95, Color(0.40, 0.95, 0.55, 0.22))
	_hang(root, Vector3(x_desk + 0.63, 3.05, WALL_Z + 0.05), Vector2(1.00, 0.71), "antarctica", WallArt.antarctica_map(1.55 / 1.10), _wood("Walnut"), "MapAntarctica")
	_sconce(root, amb, x_desk - 0.42, 3.35)
	prop(root, "globe", Vector3(x_desk + 1.52, 0.0, -2.45), 20.0, Vector2(0.9, 0.9))

	# Shortwave set and Lake's telegram beneath the rain-streaked window
	_window(root, amb, x_radio, 1.62, 1.70, 2.75, _wood("Mahogany"), true)
	prop(root, "radio", Vector3(x_radio, 0.0, WALL_Z + 0.42), 0.0, Vector2(1.3, 0.8))
	var dial_pos := Vector3(x_radio - 0.22, 0.985, WALL_Z + 0.42 + 0.13)
	var rl := _light(root, dial_pos + Vector3(0.0, 0.0, 0.35), Color(1.0, 0.70, 0.30), 0.55, 2.2)
	rl.name = "RadioDialLight"
	amb.lamp_lights.append({"light": rl, "base": 0.55, "seed": 9.0})
	_halo(root, amb, dial_pos + Vector3(0.0, 0.0, 0.05), 0.42, Color(1.0, 0.68, 0.28, 0.34))

	# Pinboard with the Gazette, photographs and the camera kit on a low table
	_framed(root, Vector3(x_pin, 2.45, WALL_Z + 0.05), Vector2(1.60, 1.15), CampusMaterials.picture("cork", StudyTextures.get_cork_albedo(), 0.95), _wood("Walnut"))
	var pz := WALL_Z + 0.095
	_pinned(root, Vector2(0.44, 0.58), Vector3(x_pin - 0.48, 2.52, pz), "advertiser", WallArt.newspaper(0.44 / 0.58), 3.0, "PinnedAdvertiser")
	_pinned(root, Vector2(0.44, 0.34), Vector3(x_pin + 0.10, 2.70, pz), "telegram", WallArt.telegram(0.44 / 0.34), -4.0, "PinnedTelegram")
	_pinned(root, Vector2(0.40, 0.30), Vector3(x_pin + 0.52, 2.30, pz), "photo", WallArt.expedition_photo(0.40 / 0.30), 5.0, "PinnedPhoto")
	_pinned(root, Vector2(0.46, 0.33), Vector3(x_pin + 0.02, 2.20, pz), "arkham_valley", WallArt.arkham_valley_map(0.46 / 0.33), -2.0, "PinnedArkhamMap")
	# the telegram came under seal
	_quad(root, Vector2(0.075, 0.075), Vector3(x_pin + 0.27, 2.585, pz + 0.004), CampusMaterials.overlay("wax_seal", WallArt.wax_seal(), Color.WHITE)).set_meta("campus_part", "WaxSeal")
	prop(root, "coffee_table", Vector3(x_pin, 0.0, WALL_Z + 0.40), 0.0, Vector2(1.3, 0.7), 1.25)
	# a brass armillary sphere on the low table under the pinboard
	prop(root, "armillary", Vector3(x_pin - 0.02, LOW_TABLE_TOP_Y, WALL_Z + 0.31), 20.0)
	_box(root, Vector3(0.26, 0.20, 0.18), Vector3(x_pin + 0.36, 0.67, WALL_Z + 0.34), _mat("LeatherBrown"), Vector3(0.0, -16.0, 0.0), true)
	_cyl(root, 0.055, 0.07, Vector3(x_pin + 0.37, 0.67, WALL_Z + 0.46), _mat("Brass"), Vector3(90.0, -16.0, 0.0))

	# The humming crate and the way out
	prop(root, "crate", Vector3(x_crate, 0.0, -2.35), -8.0, Vector2(1.4, 1.1))
	var cl := _light(root, Vector3(x_crate, 0.95, -1.75), Color(0.60, 0.46, 1.0), 0.60, 2.6)
	cl.name = "CrateSeamLight"
	amb.lamp_lights.append({"light": cl, "base": 0.60, "seed": 2.0})
	_door(root, x_gate, "THE QUADRANGLE")
	_sconce(root, amb, x_gate - 1.42, 2.75)

	# The Scholarly RPG's working corner, all of it against the walls and clear of the walking floor:
	# the faculty commission board beside the Quadrangle door, with the optical bench under it
	var show := RpgShowcase.new()
	show.name = "RpgShowcase"
	var x_board := x_gate + 1.84
	_rpg_prop(root, "commission_board", Vector3(x_board, 2.38, WALL_Z + 0.004))
	show.stations["condenser_lens"] = _rpg_prop(root, "condenser_lens", Vector3(x_board, 0.0, WALL_Z + 0.36), 0.0, Vector2(1.0, 0.6))
	# Pabodie's ice pick racked on the wall above the crate
	show.stations["ice_pick_temper"] = _rpg_prop(root, "ice_pick_rack", Vector3(x_crate - 0.32, 2.32, WALL_Z + 0.004))
	# the oilskin and scarf on their stand by the window curtain
	show.stations["expedition_lining"] = _rpg_prop(root, "coat_stand", Vector3(x_radio + 1.14, 0.0, WALL_Z + 0.40), 0.0, Vector2(0.7, 0.6))
	# the darkroom drying stand in the dim corner past the bookcase, its safelight glowing amber
	var x_dark := -0.30
	show.stations["silver_plate_stock"] = _rpg_prop(root, "darkroom_rack", Vector3(x_dark, 0.0, WALL_Z + 0.40), 0.0, Vector2(1.0, 0.6))
	# the Curio Vitrine's top shelf: the eight Special Collections relics, the equipped pair lit
	# (the Study's eighth and last light is the one museum lamp they share)
	_curio_display(root, show, Vector3(x_vitrine, 0.0, WALL_Z + 0.30))
	root.add_child(show)
	# (a glow only: the Study is already at its limit of eight lights)
	_halo(root, amb, Vector3(x_dark + 0.22, 1.035, WALL_Z + 0.50), 0.46, Color(1.0, 0.50, 0.12, 0.26))

	# Brass chandeliers
	_chandelier(root, amb, 5.6, -0.9, 1.45, false)
	_chandelier(root, amb, 12.4, -0.9, 1.55, true)
	_chandelier(root, amb, 19.2, -0.9, 1.45, false)

	# Low foreground pieces: a footstool on the near carpet, books left on the floor
	prop(root, "ottoman", Vector3(5.2, 0.0, 3.10), 12.0, Vector2(0.9, 0.7))
	_book_pile(root, Vector3(6.4, 0.0, 2.85), 5, 3)
	prop(root, "coffee_table", Vector3(18.3, 0.0, 3.30), -6.0, Vector2(1.4, 0.8))
	_book_pile(root, Vector3(20.2, 0.0, 2.90), 4, 8)


## Adapts the Study built by _build_study() for Detective RPG Scene 1:
## deepens the floor and side walls forward so the fixed angled camera never sees
## white edges or missing walls, tones down the supernatural crate glow for Case One,
## places Whitmore's cream stationery on the oak desk, and stages Arthur Gedney at
## the hallway doorway (initially hidden until the evening ends).
static func enhance_study_for_rpg(root: Node3D) -> Dictionary:
	var room_len: float = GameState.CAMPUS_ROOMS["study"]["len"]
	var extra_front := 4.4 # extends FRONT_Z from 6.6 to 11.0
	var ext_mid_z := FRONT_Z + extra_front * 0.5
	var floor_tile := 2.0
	var floor_mat := CampusMaterials.tiled(
		"floor_study_rpg_ext",
		StudyTextures.get_plank_floor_albedo(),
		Vector2(SEG / floor_tile, extra_front / floor_tile),
		0.62,
		StudyTextures.get_wood_normal(),
		0.22
	)
	floor_mat.metallic_specular = minf(floor_mat.metallic_specular, FLOOR_SPECULAR_MAX)
	var wall_tex := CampusTextures.damask("study", Color(0.105, 0.165, 0.130), Color(0.150, 0.225, 0.170))
	var end_ext_mat := CampusMaterials.tiled("endwall_study_rpg_ext", wall_tex, Vector2(extra_front / 1.2, ROOM_H / 1.2), 0.90)
	var front_wall_mat := CampusMaterials.tiled("frontwall_study_rpg", wall_tex, Vector2((room_len + 4.0) / 1.2, ROOM_H / 1.2), 0.90)
	var wood := _wood("Walnut")
	var trim := _wood("Mahogany")
	var ceil_mat := _wood("Walnut")
	var wh := 1.40

	var segs := int(ceil((room_len + 4.0) / SEG))
	for i in range(segs):
		var cx := -2.0 + SEG * (float(i) + 0.5)
		_flat(root, Vector2(SEG, extra_front), Vector3(cx, 0.0, ext_mid_z), floor_mat).set_meta("campus_part", "Floor")
		var cp := PlaneMesh.new()
		cp.size = Vector2(SEG, extra_front)
		_add(root, cp, ceil_mat, Vector3(cx, ROOM_H, ext_mid_z), Vector3(180.0, 0.0, 0.0)).set_meta("campus_part", "Ceiling")
	for side in [-1.0, 1.0]:
		var ex: float = -0.9 if side < 0.0 else room_len + 0.9
		var yaw := 90.0 if side < 0.0 else -90.0
		_quad(root, Vector2(extra_front, ROOM_H), Vector3(ex, ROOM_H * 0.5, ext_mid_z), end_ext_mat, Vector3(0.0, yaw, 0.0)).set_meta("campus_part", "EndWall")
		var inx: float = ex - side * 0.03
		_box(root, Vector3(0.06, wh - 0.20, extra_front), Vector3(inx, 0.20 + (wh - 0.20) * 0.5, ext_mid_z), wood)
		_box(root, Vector3(0.12, 0.20, extra_front), Vector3(inx - side * 0.03, 0.10, ext_mid_z), trim)
		_box(root, Vector3(0.14, 0.09, extra_front), Vector3(inx - side * 0.04, wh, ext_mid_z), trim)
	# Seal the far front wall behind the camera so no void can ever appear in any angle
	var fz := FRONT_Z + extra_front
	_quad(root, Vector2(room_len + 4.0, ROOM_H), Vector3(room_len * 0.5, ROOM_H * 0.5, fz), front_wall_mat, Vector3(0.0, 180.0, 0.0)).set_meta("campus_part", "FrontWall")

	# Tone down the supernatural violet crate glow: in Case One Scene 1 this is Lake's strapped trunk.
	var crate_light := root.find_child("CrateSeamLight", true, false) as OmniLight3D
	if crate_light:
		crate_light.light_color = Color(0.95, 0.78, 0.52)
		crate_light.light_energy = 0.25

	# Whitmore's open cream stationery resting on the left side of Dyer's oak desk.
	var x_desk := 13.4
	var letter_mat := CampusMaterials.picture("whitmore_letter_sheet", CampusTextures.printed_page("letter", false), 0.90)
	var letter := _quad(root, Vector2(0.32, 0.24), Vector3(x_desk - 0.72, DESK_TOP_Y + 0.008, -1.52), letter_mat, Vector3(-90.0, 10.0, 0.0))
	letter.name = "WhitmoreLetter"
	letter.set_meta("rpg_prop", "whitmore_letter")

	# Arthur Gedney staged just inside the hallway doorway (left door, x = 10.2), facing Dyer at the desk.
	# Hidden until Whitmore's letter ends the evening (S1-110), then exits at S1-280.
	var gedney_pos := Vector3(10.72, 0.0, -1.65)
	var gedney_npc := _faculty(root, "gedney", gedney_pos, -42.0)
	gedney_npc.name = "RpgNpc_gedney"
	gedney_npc.visible = false

	# Soft warm doorway spill light that turns on when Gedney arrives so his coat, gloves,
	# book, and tired expression read clearly in the doorway.
	var door_light := _light(root, Vector3(11.15, 2.05, -1.05), Color(1.0, 0.84, 0.62), 1.45, 4.6, false)
	door_light.name = "GedneyDoorLight"
	door_light.visible = false

	return {
		"gedney": gedney_npc,
		"door_light": door_light,
	}


static func _build_library(root: Node3D, amb: CampusAmbience) -> void:
	var room_len: float = GameState.CAMPUS_ROOMS["library"]["len"]
	_shell(root, room_len, {
		"key": "library", "floor": CampusTextures.flagstone(), "floor_tile": 3.0, "floor_rough": 0.80, "floor_wood": false,
		"wall": null, "wall_tile": 1.2, "wood": "Oak", "trim": "Walnut", "wainscot_h": 1.05,
	})
	var x_door_lounge := _hot_x("campus_door", 1.9, "lounge")
	var x_cage := _hot_x("campus_restricted_cage", 4.6)
	var x_lectern := _hot_x("campus_armitage_lectern", 7.7)
	var x_stacks := _hot_x("campus_stacks", 12.4)
	var x_table := _hot_x("campus_peaslee_archive", 17.2)
	var x_catalog := _hot_x("campus_card_catalog", 21.4)
	var x_door_study := _hot_x("campus_door", 24.6, "study")
	var stone := CampusMaterials.masonry("Stone")
	var stone_dark := CampusMaterials.masonry("StoneDark")

	# Dressed-stone string courses and wall piers between the bays
	for i in range(int(ceil((room_len + 4.0) / SEG))):
		var cx := -2.0 + SEG * (float(i) + 0.5)
		_box(root, Vector3(SEG, 0.16, 0.10), Vector3(cx, 4.55, WALL_Z + 0.05), stone_dark)
		_box(root, Vector3(SEG, 0.10, 0.07), Vector3(cx, 1.22, WALL_Z + 0.035), stone_dark)
	for px in [15.0, 19.0, 23.0, 26.6]:
		_box(root, Vector3(0.44, ROOM_H - 0.3, 0.30), Vector3(px, (ROOM_H - 0.3) * 0.5, WALL_Z + 0.15), stone)
		_box(root, Vector3(0.58, 0.20, 0.40), Vector3(px, 4.55, WALL_Z + 0.18), stone_dark)
		_box(root, Vector3(0.58, 0.26, 0.40), Vector3(px, 0.13, WALL_Z + 0.18), stone_dark)

	# Long green-and-gold runner down the lane, and a carpet under the reading side
	var runner := CampusMaterials.rug("rug_library_runner", CampusTextures.rug("library", Color(0.055, 0.125, 0.090), Color(0.20, 0.062, 0.056), Color(0.42, 0.31, 0.15), Color(0.56, 0.51, 0.40)))
	_runner(root, "library", runner)
	var carpet := CampusMaterials.rug("rug_library_carpet", CampusTextures.rug("library_sq", Color(0.20, 0.062, 0.056), Color(0.055, 0.125, 0.090), Color(0.42, 0.31, 0.15), Color(0.56, 0.51, 0.40), false))
	_flat(root, Vector2(5.4, 3.8), Vector3(19.0, 0.010, 3.75), carpet).set_meta("campus_part", "RugCarpet")

	# Door to the Faculty Lounge
	_door(root, x_door_lounge, "FACULTY LOUNGE", -0.22)

	# Multi-tier stacks: three bays of iron mezzanine with upper stacks, lower stacks beneath
	var mezz_z := WALL_Z + 0.60
	for mx in [4.9, 8.9, 12.9]:
		prop(root, "mezzanine", Vector3(mx, 0.0, mezz_z))
	for ux in [3.9, 5.9, 7.9, 9.9, 11.9, 13.9]:
		prop(root, "stack_upper", Vector3(ux, 2.90, WALL_Z + 0.24))
	for lx in [3.6, 5.6]:
		prop(root, "stack_lower", Vector3(lx, 0.0, WALL_Z + 0.26))
	prop(root, "stack_lower", Vector3(7.9, 0.0, WALL_Z + 0.26))
	for lx in [x_stacks - 1.0, x_stacks + 1.0]:
		prop(root, "stack_lower", Vector3(lx, 0.0, WALL_Z + 0.26), 0.0, Vector2(2.1, 0.7))
	# slender iron columns carry the front of the gallery
	for cxp in [2.92, 6.9, 10.9, 14.88]:
		_cyl(root, 0.055, 2.76, Vector3(cxp, 1.38, mezz_z + 0.50), _mat("Iron"), Vector3.ZERO, 10)
		_cyl(root, 0.10, 0.10, Vector3(cxp, 0.05, mezz_z + 0.50), _mat("Iron"), Vector3.ZERO, 10)
		_cyl(root, 0.09, 0.12, Vector3(cxp, 2.70, mezz_z + 0.50), _mat("Iron"), Vector3.ZERO, 10)
	prop(root, "spiral_stair", Vector3(9.55, 0.0, -2.12), 0.0, Vector2(1.7, 1.5))
	# the rolling ladder, left leaning on its rail against the open stacks
	prop(root, "library_ladder", Vector3(x_stacks + 1.45, 0.0, WALL_Z + 1.12), 0.0, Vector2(0.6, 0.4))

	# The Restricted Stacks: Armitage's cage across the first bay, the Necronomicon on its stand inside
	prop(root, "cage_gate", Vector3(x_cage, 0.0, mezz_z + 0.56))
	_sign(root, x_cage, 3.30, "RESTRICTED", 0.17).position.z = mezz_z + 0.66
	_box(root, Vector3(0.50, 0.92, 0.42), Vector3(x_cage - 0.2, 0.46, WALL_Z + 0.72), stone_dark, Vector3.ZERO, true)
	_box(root, Vector3(0.58, 0.06, 0.50), Vector3(x_cage - 0.2, 0.95, WALL_Z + 0.72), _mat("Velvet"))
	_box(root, Vector3(0.44, 0.10, 0.34), Vector3(x_cage - 0.2, 1.03, WALL_Z + 0.72), _mat("BookBlack"), Vector3(0.0, 8.0, 0.0))
	_box(root, Vector3(0.10, 0.11, 0.05), Vector3(x_cage - 0.02, 1.03, WALL_Z + 0.88), _mat("Brass"), Vector3(0.0, 8.0, 0.0))
	var cage_l := _light(root, Vector3(x_cage, 2.35, WALL_Z + 1.0), Color(1.0, 0.62, 0.30), 0.95, 4.2)
	cage_l.name = "CageBulbLight"
	amb.lamp_lights.append({"light": cage_l, "base": 0.95, "seed": 6.0})
	_cyl(root, 0.006, 0.42, Vector3(x_cage, 2.62, WALL_Z + 0.85), _mat("Iron"), Vector3.ZERO, 5)
	var bulb := SphereMesh.new()
	bulb.radius = 0.06
	bulb.height = 0.12
	_add(root, bulb, _mat("LampGlass"), Vector3(x_cage, 2.38, WALL_Z + 0.85))
	_halo(root, amb, Vector3(x_cage, 2.38, WALL_Z + 0.95), 0.9, Color(1.0, 0.70, 0.36, 0.22))

	# Dr. Armitage's lectern stands out in front of the stacks
	prop(root, "lectern", Vector3(x_lectern, 0.0, -1.72), 0.0, Vector2(0.9, 0.8))
	var ll := _light(root, Vector3(x_lectern - 0.18, 1.62, -1.45), Color(0.84, 0.95, 0.70), 0.85, 3.0)
	ll.name = "LecternLampLight"
	amb.lamp_lights.append({"light": ll, "base": 0.85, "seed": 7.0})
	_halo(root, amb, Vector3(x_lectern - 0.18, 1.58, -1.55), 0.6, Color(0.40, 0.95, 0.55, 0.22))

	# Dr. Armitage himself keeps the lectern, a folio in his hands, half turned to it
	_faculty(root, "armitage", Vector3(x_lectern - 0.95, 0.0, -1.80), -78.0)

	# Two arched reading alcoves with rain on their lancets; Peaslee's archive table before the first
	for ax in [x_table - 0.3, x_catalog - 0.5]:
		var az := WALL_Z + 0.36
		prop(root, "alcove", Vector3(ax, 0.0, az))
		var gz := az - 0.19
		for sx in [-0.46, 0.46]:
			_window_layers(root, amb, Vector2(0.70, 1.62), Vector3(ax + sx, 1.83, gz), true)
			# the tracery lights above each lancet see only cloud
			_sky_light(root, amb, Vector2(0.48, 0.44), Vector3(ax + sx, 2.84, gz))
			_sky_light(root, amb, Vector2(0.24, 0.26), Vector3(ax + sx, 3.17, gz))
		_sky_light(root, amb, Vector2(0.32, 0.32), Vector3(ax, 3.62, gz))
		# moonlight through the pair of lancets, slanting down to the flags
		_moon_shaft(root, Vector3(ax, 1.72, gz + 0.86), Vector2(1.75, 3.50))
	prop(root, "reading_table", Vector3(x_table, 0.0, -1.76), 0.0, Vector2(3.0, 1.5))
	var show := RpgShowcase.new()
	show.name = "RpgShowcase"
	_tome_display(root, show, Vector3(x_table, 0.0, -1.76))
	root.add_child(show)
	var tl := _light(root, Vector3(x_table, 1.45, -1.45), Color(1.0, 0.85, 0.58), 1.40, 4.4)
	tl.name = "ReadingLampLight"
	amb.lamp_lights.append({"light": tl, "base": 1.40, "seed": 3.0})
	_bounce(root, Vector3(x_table, TABLE_TOP_Y + 0.004, -1.76), Vector2(2.5, 1.0), Color(1.0, 0.74, 0.36, 0.26))
	_bounce(root, Vector3(x_table, 0.0185, -2.0), Vector2(4.2, 1.6), Color(1.0, 0.64, 0.28, 0.27))
	for sx in [-0.70, 0.70]:
		_halo(root, amb, Vector3(x_table + sx, 1.20, -1.62), 0.95, Color(0.40, 0.95, 0.55, 0.22))

	# Brass card catalogue by the door back to the Study
	prop(root, "card_catalog", Vector3(x_catalog, 0.0, -2.22), 0.0, Vector2(1.7, 0.8))
	_halo(root, amb, Vector3(x_catalog - 0.48, 1.84, -2.10), 0.8, Color(0.40, 0.95, 0.55, 0.22))
	_door(root, x_door_study, "PROFESSOR'S STUDY")

	# Light: three chandeliers down the nave
	_chandelier(root, amb, 6.0, -0.6, 1.70, false)
	_chandelier(root, amb, 13.6, -0.6, 1.95, true)
	_chandelier(root, amb, 21.2, -0.6, 1.80, false)

	# Low foreground: a kick-stool and returned books waiting to be shelved
	prop(root, "ottoman", Vector3(20.3, 0.0, 3.05), -10.0, Vector2(0.9, 0.7))
	_book_pile(root, Vector3(18.2, 0.0, 2.90), 6, 5)
	_book_pile(root, Vector3(8.6, 0.0, 2.80), 5, 11)
	_book_pile(root, Vector3(9.2, 0.0, 3.25), 3, 2)


static func _build_lounge(root: Node3D, amb: CampusAmbience) -> void:
	var room_len: float = GameState.CAMPUS_ROOMS["lounge"]["len"]
	_shell(root, room_len, {
		"key": "lounge", "floor": CampusTextures.parquet(), "floor_tile": 2.0, "floor_rough": 0.58,
		"wall": CampusTextures.damask("lounge", Color(0.185, 0.130, 0.080), Color(0.245, 0.175, 0.105)), "wall_tile": 1.2,
		"wood": "Mahogany", "trim": "Walnut", "wainscot_h": 1.50,
	})
	var x_portraits := _hot_x("campus_portraits", 2.6)
	var x_gram := _hot_x("campus_gramophone", 4.9)
	var x_sofa := _hot_x("campus_dispatches", 7.6)
	var x_hearth := _hot_x("campus_lounge_hearth", 11.0)
	var x_chess := _hot_x("campus_chess_nook", 15.4)
	var x_side := _hot_x("campus_tea_sideboard", 18.9)
	var x_door := _hot_x("campus_door", 22.1, "library")

	# Carpets
	var runner := CampusMaterials.rug("rug_lounge_runner", CampusTextures.rug("lounge", Color(0.062, 0.082, 0.145), Color(0.235, 0.090, 0.055), Color(0.42, 0.31, 0.15), Color(0.57, 0.52, 0.41)))
	_runner(root, "lounge", runner)
	var carpet := CampusMaterials.rug("rug_lounge_carpet", CampusTextures.rug("lounge_sq", Color(0.235, 0.090, 0.055), Color(0.062, 0.082, 0.145), Color(0.42, 0.31, 0.15), Color(0.57, 0.52, 0.41), false))
	_flat(root, Vector2(6.0, 4.2), Vector3(x_hearth, 0.010, 3.85), carpet).set_meta("campus_part", "RugCarpet")

	# Framed faculty portraits
	for i in range(3):
		_portrait(root, x_portraits - 1.25 + float(i) * 1.25, 3.05, i)
	_sconce(root, amb, x_portraits - 1.90, 3.0)
	prop(root, "ottoman", Vector3(x_portraits - 0.6, 0.0, WALL_Z + 0.40), 0.0, Vector2(0.9, 0.7))

	# Brass gramophone (the record turns while it plays)
	var gram := prop(root, "gramophone", Vector3(x_gram, 0.0, WALL_Z + 0.40), 0.0, Vector2(1.0, 0.8))
	var rec := gram.find_child("Rig_Record", true, false) as Node3D
	if rec:
		amb.records.append(rec)

	# Chesterfield under the window, colleagues' dispatches on the low table before it
	_window(root, amb, x_sofa, 1.72, 2.30, 2.60, _wood("Walnut"), true, "VelvetGreen")
	prop(root, "chesterfield", Vector3(x_sofa, 0.0, WALL_Z + 0.55), 0.0, Vector2(2.4, 1.1))
	prop(root, "coffee_table", Vector3(x_sofa, 0.0, -1.58), 0.0, Vector2(1.3, 0.7))
	_quad(root, Vector2(0.34, 0.24), Vector3(x_sofa + 0.28, 0.452, -1.50), CampusMaterials.picture("letter", CampusTextures.printed_page("letter", false), 0.92), Vector3(-90.0, 12.0, 0.0))

	# The grand stone hearth
	prop(root, "hearth", Vector3(x_hearth, 0.0, WALL_Z + 0.46), 0.0, Vector2(3.8, 1.4))
	_fire(root, amb, Vector3(x_hearth, 0.26, WALL_Z + 0.50), 1.15, 2.5, 10.5)
	_bounce(root, Vector3(x_hearth, 0.0185, WALL_Z + 1.20), Vector2(4.4, 1.8), Color(1.0, 0.50, 0.19, 0.30))

	# Chess and newspaper nook by the second window
	_window(root, amb, x_chess, 1.72, 1.50, 2.60, _wood("Walnut"), true, "VelvetGreen")
	prop(root, "chess_table", Vector3(x_chess, 0.0, -1.92), 0.0, Vector2(2.6, 1.2))
	_quad(root, Vector2(0.50, 0.40), Vector3(x_chess, 0.80, -1.92 - 0.395), CampusMaterials.picture("gazette", CampusTextures.printed_page("gazette", true), 0.92), Vector3(4.0, 0.0, 0.0))

	# Mahogany sideboard: the tea and coffee bar, under a framed chart
	prop(root, "sideboard", Vector3(x_side, 0.0, WALL_Z + 0.34), 0.0, Vector2(2.3, 0.8))
	_hang(root, Vector3(x_side, 3.05, WALL_Z + 0.05), Vector2(1.69, 1.20), "antarctica", WallArt.antarctica_map(1.55 / 1.10), _mat("Gilt"), "MapAntarctica")
	_sconce(root, amb, x_side - 1.35, 3.0)
	_sconce(root, amb, x_side + 1.35, 3.0)

	# Door to the Orne Library
	_door(root, x_door, "ORNE LIBRARY")

	# Two of the faculty are in: Wilmarth by the hearth with his pipe and Akeley's letters,
	# and Pabodie at the sideboard under the Antarctic chart with the drill blueprints
	_faculty(root, "wilmarth", Vector3(x_hearth + 2.28, 0.0, -1.92), -102.0)
	_faculty(root, "pabodie", Vector3(x_side + 1.72, 0.0, -2.05), -100.0)

	_chandelier(root, amb, 4.6, -0.9, 1.70, false)
	_chandelier(root, amb, 13.4, -0.9, 1.85, true)
	_chandelier(root, amb, 20.4, -0.9, 1.70, false)

	# Foreground: a low table and footstool on the hearth carpet, the day's papers on the floor
	prop(root, "coffee_table", Vector3(x_hearth + 0.2, 0.0, 3.30), 4.0, Vector2(1.4, 0.8))
	prop(root, "ottoman", Vector3(x_hearth - 1.9, 0.0, 2.95), 14.0, Vector2(0.9, 0.7))
	prop(root, "ottoman", Vector3(x_hearth + 2.3, 0.0, 3.05), -10.0, Vector2(0.9, 0.7))
	_book_pile(root, Vector3(4.2, 0.0, 2.85), 4, 6)
	_book_pile(root, Vector3(18.4, 0.0, 2.95), 5, 9)
