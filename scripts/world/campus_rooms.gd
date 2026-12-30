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
const LOUNGE_SHADOW_LAYER := 1 << 6
const LOUNGE_RENDER_ASPECT := 5184.0 / 2160.0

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
	var rpg_speaker_role: String = "" # "", "self" (speaking), or "listener" (attentive to Dyer)
	var _t: float = 0.0

	func bind(rig: Node3D, seed_v: float) -> void:
		torso = rig.find_child("Rig_Torso", true, false) as Node3D
		head = rig.find_child("Rig_Head", true, false) as Node3D
		phase = seed_v
		advance(0.0) # start mid-breath, so the first frame is no different from any other

	func is_articulated() -> bool:
		return torso != null and head != null

	func set_rpg_speaker_role(role: String) -> void:
		rpg_speaker_role = role

	func _process(delta: float) -> void:
		advance(delta, Vector2(GameState.player_x, GameState.player_z), GameState.chapter == notice_chapter)

	## Moves him on by `delta` seconds. `walker` is where the Professor stands (x along the room,
	## z across it); the headless tests call this directly.
	func advance(delta: float, walker: Vector2 = Vector2.ZERO, walker_here: bool = false) -> void:
		_t += delta
		if torso:
			var breath := sin(_t * TAU / BREATH_SEC + phase)
			var shift := sin(_t * 0.52 + phase * 0.7) * 0.016
			var talk_lean := 0.022 if rpg_speaker_role == "self" else 0.0
			torso.scale = Vector3(1.0 + breath * 0.011, 1.0 + breath * 0.007, 1.0 + breath * 0.009)
			torso.rotation.z = lerpf(torso.rotation.z, shift + talk_lean, clampf(delta * 3.0, 0.0, 1.0))
			torso.rotation.x = lerpf(torso.rotation.x, sin(_t * 0.37 + phase) * 0.012, clampf(delta * 3.0, 0.0, 1.0))
		if head == null:
			return
		# left alone, his eye wanders slowly about the room on two slow swells that never line up
		var want := 0.11 * sin(_t * 0.23 + phase * 1.7) + 0.06 * sin(_t * 0.41 + phase)
		var want_pitch := 0.018 * sin(_t * 0.31 + phase)
		if walker_here:
			var here: Vector3 = global_position if is_inside_tree() else position
			var yaw: float = global_rotation.y if is_inside_tree() else rotation.y
			var dx := walker.x - here.x
			var dz := walker.y - here.z
			var reach := NOTICE_M * (1.8 if rpg_speaker_role != "" else 1.0)
			if Vector2(dx, dz).length() < reach:
				want = clampf(wrapf(atan2(-dz, dx) - yaw, -PI, PI), -HEAD_TURN_MAX, HEAD_TURN_MAX)
			if rpg_speaker_role == "self":
				want_pitch = 0.032 * sin(_t * 2.1 + phase)
			elif rpg_speaker_role == "listener":
				want_pitch = -0.018 + 0.012 * sin(_t * 0.9 + phase)
		head_yaw = lerpf(head_yaw, want, clampf(delta * (2.6 if rpg_speaker_role != "" else HEAD_TURN_RATE), 0.0, 1.0))
		head.rotation = Vector3(0.0, head_yaw, lerpf(head.rotation.z, want_pitch, clampf(delta * 4.0, 0.0, 1.0)))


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
	var grp := Node3D.new()
	grp.name = "RoomSignGroup_" + text.to_lower().replace(" ", "_")
	parent.add_child(grp)
	_box(grp, Vector3(board_w, letter_h + 0.26, 0.06), Vector3(x, y, z), _sign_board_mat)
	_box(grp, Vector3(board_w + 0.08, 0.035, 0.08), Vector3(x, y + (letter_h + 0.26) * 0.5, z), _sign_frame_mat)
	_box(grp, Vector3(board_w + 0.08, 0.035, 0.08), Vector3(x, y - (letter_h + 0.26) * 0.5, z), _sign_frame_mat)
	for sx in [-1.0, 1.0]:
		_box(grp, Vector3(0.035, letter_h + 0.26, 0.08), Vector3(x + sx * (board_w * 0.5 + 0.022), y, z), _sign_frame_mat)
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
	grp.add_child(lbl)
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


## Enables shadow casting on opaque meshes inside a prop or character hierarchy.
static func _enable_shadows_recursive(node: Node, enabled: bool = true) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var is_trans := false
		if mi.material_override is BaseMaterial3D:
			is_trans = (mi.material_override as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		elif mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var sm := mi.mesh.surface_get_material(s) as BaseMaterial3D
				if sm != null and sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					is_trans = true
					break
		if not is_trans:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_enable_shadows_recursive(child, enabled)


## Builds a localized, soft circular Gaussian dust emitter for a single light zone (lamp or window).
static func _make_rpg_dust_zone(parent: Node3D, node_name: String, pos: Vector3, extents: Vector3, tint: Color, count: int) -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.name = node_name
	dust.set_meta("rpg_high_only", true)
	dust.amount = count
	dust.lifetime = 8.5
	dust.preprocess = 8.5
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = extents
	dust.direction = Vector3(0.25, 0.45, 0.1)
	dust.spread = 180.0
	dust.gravity = Vector3(0.008, -0.006, 0.0)
	dust.initial_velocity_min = 0.012
	dust.initial_velocity_max = 0.036
	dust.scale_amount_min = 0.45
	dust.scale_amount_max = 1.15
	var grad := Gradient.new()
	grad.set_color(0, Color(tint.r, tint.g, tint.b, 0.0))
	grad.add_point(0.28, Color(tint.r, tint.g, tint.b, tint.a))
	grad.add_point(0.72, Color(tint.r, tint.g, tint.b, tint.a))
	grad.set_color(grad.get_point_count() - 1, Color(tint.r, tint.g, tint.b, 0.0))
	dust.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.026, 0.026)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = CampusTextures.soft_mote()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	dust.mesh = q
	dust.position = pos
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(dust)
	return dust


## Cuts a real opening in the Study's back wall at x_door and builds an open mahogany
## hallway doorway with a recessed 1931 corridor behind it and the paneled door leaf swung wide inward.
static func _build_rpg_open_hallway_door(root: Node3D, x_door: float, satin_wood: StandardMaterial3D, satin_trim: StandardMaterial3D, wall_tex: Texture2D) -> Node3D:
	var open_w := 1.32
	var open_h := 2.46
	var transom_h := 0.50
	var total_h := open_h + transom_h
	var x_l := x_door - open_w * 0.5 # 9.54
	var x_r := x_door + open_w * 0.5 # 10.86

	# 1. Hide the closed door prop at x_door and split/replace the two back-wall segments spanning it
	for child in root.get_children():
		if not (child is Node3D):
			continue
		var n := child as Node3D
		if String(n.get_meta("campus_model", "")) == "door" and absf(n.position.x - x_door) < 0.8:
			n.visible = false
			continue
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var part := String(mi.get_meta("campus_part", ""))
			if part == "BackWall" and (absf(mi.position.x - 7.0) < 0.5 or absf(mi.position.x - 13.0) < 0.5):
				mi.visible = false
				continue
			if part == "SeamShadowFloor" and absf(mi.position.x - 10.2) < 4.0 and mi.position.z < -2.0:
				continue
			# Hide continuous wainscot horizontal strips on the two segments spanning x_door, and any dado panel overlapping x_door
			if mi.mesh is BoxMesh and absf(mi.position.z - WALL_Z) < 0.16 and mi.position.y <= 1.48:
				var bs := (mi.mesh as BoxMesh).size
				if bs.x > 5.0 and (absf(mi.position.x - 7.0) < 0.5 or absf(mi.position.x - 13.0) < 0.5):
					mi.visible = false
				elif mi.position.x + bs.x * 0.5 > x_l - 0.08 and mi.position.x - bs.x * 0.5 < x_r + 0.08:
					mi.visible = false

	# Rebuild the exact back-wall & satin wainscot spans left of x_l (4.0..9.54), right of x_r (10.86..16.0), and above total_h
	var wh := 1.40
	var spans := [[4.0, x_l, "l"], [x_r, 16.0, "r"]]
	for sp in spans:
		var a := float(sp[0])
		var b := float(sp[1])
		var w := b - a
		var cx := (a + b) * 0.5
		var wmat := CampusMaterials.tiled("backwall_rpg_door_" + String(sp[2]), wall_tex, Vector2(w / 1.2, ROOM_H / 1.2), 0.92)
		_quad(root, Vector2(w, ROOM_H), Vector3(cx, ROOM_H * 0.5, WALL_Z), wmat).set_meta("campus_part", "BackWall")
		_box(root, Vector3(w, 0.20, 0.10), Vector3(cx, 0.10, WALL_Z + 0.05), satin_trim)
		_box(root, Vector3(w, wh - 0.20, 0.05), Vector3(cx, 0.20 + (wh - 0.20) * 0.5, WALL_Z + 0.025), satin_wood)
		_box(root, Vector3(w, 0.09, 0.12), Vector3(cx, wh, WALL_Z + 0.06), satin_trim)
	var head_h := ROOM_H - total_h
	var hmat := CampusMaterials.tiled("backwall_rpg_door_head", wall_tex, Vector2(open_w / 1.2, head_h / 1.2), 0.92)
	_quad(root, Vector2(open_w, head_h), Vector3(x_door, total_h + head_h * 0.5, WALL_Z), hmat).set_meta("campus_part", "BackWall")

	# 2. Construct the open doorway node: hallway recess + architrave + transom + swung-open mahogany door leaf
	var holder := Node3D.new()
	holder.name = "RpgOpenHallDoor"
	holder.set_meta("rpg_open_door", true)
	root.add_child(holder)

	var hall_depth := 2.35
	var hall_w := 1.76
	var hall_h := total_h + 0.25
	var hall_mid_z := WALL_Z - hall_depth * 0.5
	var hall_wall := StandardMaterial3D.new()
	hall_wall.albedo_color = Color(0.18, 0.21, 0.185)
	hall_wall.roughness = 0.94
	hall_wall.metallic_specular = 0.04
	var hall_floor := StandardMaterial3D.new()
	hall_floor.albedo_texture = StudyTextures.get_plank_floor_albedo()
	hall_floor.albedo_color = Color(0.58, 0.48, 0.38)
	hall_floor.roughness = 0.72
	hall_floor.metallic_specular = 0.08
	hall_floor.uv1_scale = Vector3(1.0, 1.2, 1.0)
	var hall_ceil := StandardMaterial3D.new()
	hall_ceil.albedo_color = Color(0.14, 0.11, 0.09)
	hall_ceil.roughness = 0.92
	var quiet_bronze := StandardMaterial3D.new()
	quiet_bronze.albedo_color = Color(0.13, 0.10, 0.075)
	quiet_bronze.metallic = 0.18
	quiet_bronze.roughness = 0.80
	quiet_bronze.metallic_specular = 0.12

	# Recessed hallway box (floor, ceiling, left/right paneled walls, far corridor wall)
	_flat(holder, Vector2(hall_w, hall_depth), Vector3(x_door, 0.002, hall_mid_z), hall_floor)
	var hcp := PlaneMesh.new()
	hcp.size = Vector2(hall_w, hall_depth)
	_add(holder, hcp, hall_ceil, Vector3(x_door, hall_h, hall_mid_z), Vector3(180.0, 0.0, 0.0))
	_quad(holder, Vector2(hall_depth, hall_h), Vector3(x_door - hall_w * 0.5, hall_h * 0.5, hall_mid_z), hall_wall, Vector3(0.0, 90.0, 0.0))
	_quad(holder, Vector2(hall_depth, hall_h), Vector3(x_door + hall_w * 0.5, hall_h * 0.5, hall_mid_z), hall_wall, Vector3(0.0, -90.0, 0.0))
	_quad(holder, Vector2(hall_w, hall_h), Vector3(x_door, hall_h * 0.5, WALL_Z - hall_depth), hall_wall)
	# Hallway wainscoting on side and far walls for unmistakable architectural depth
	_box(holder, Vector3(0.06, 1.25, hall_depth), Vector3(x_door - hall_w * 0.5 + 0.03, 0.625, hall_mid_z), satin_wood)
	_box(holder, Vector3(0.06, 1.25, hall_depth), Vector3(x_door + hall_w * 0.5 - 0.03, 0.625, hall_mid_z), satin_wood)
	_box(holder, Vector3(hall_w, 1.25, 0.06), Vector3(x_door, 0.625, WALL_Z - hall_depth + 0.03), satin_wood)
	_box(holder, Vector3(hall_w, 0.07, 0.09), Vector3(x_door, 1.28, WALL_Z - hall_depth + 0.04), satin_trim)

	# Warm corridor sconce illuminating the recessed hallway so the opening reads as a lit hall
	var sconce_mat := StandardMaterial3D.new()
	sconce_mat.albedo_color = Color(0.98, 0.80, 0.46)
	sconce_mat.emission_enabled = true
	sconce_mat.emission = Color(1.0, 0.74, 0.34)
	sconce_mat.emission_energy_multiplier = 2.0
	var sb := SphereMesh.new()
	sb.radius = 0.06
	sb.height = 0.12
	_add(holder, sb, sconce_mat, Vector3(x_door - 0.16, 2.04, WALL_Z - hall_depth + 0.15))
	_box(holder, Vector3(0.08, 0.20, 0.04), Vector3(x_door - 0.16, 1.94, WALL_Z - hall_depth + 0.08), quiet_bronze)
	var hall_light := _light(holder, Vector3(x_door - 0.06, 2.12, WALL_Z - hall_depth + 0.95), Color(1.0, 0.78, 0.44), 3.0, 6.2, false)
	hall_light.name = "RpgHallwaySconceLight"
	hall_light.omni_attenuation = 1.05

	# Doorway architrave frame (jambs, transom bar, top cornice, quiet aged-bronze threshold strip)
	for sx in [-1.0, 1.0]:
		_box(holder, Vector3(0.14, total_h + 0.08, 0.22), Vector3(x_door + sx * (open_w * 0.5 + 0.05), (total_h + 0.08) * 0.5, WALL_Z + 0.06), satin_trim, Vector3.ZERO, true)
	_box(holder, Vector3(open_w + 0.28, 0.11, 0.24), Vector3(x_door, open_h + 0.04, WALL_Z + 0.06), satin_trim, Vector3.ZERO, true)
	_box(holder, Vector3(open_w + 0.36, 0.15, 0.28), Vector3(x_door, total_h + 0.05, WALL_Z + 0.08), satin_trim, Vector3.ZERO, true)
	_box(holder, Vector3(open_w + 0.04, 0.018, 0.24), Vector3(x_door, 0.009, WALL_Z + 0.04), quiet_bronze)

	# Glazed fanlight transom above the doorway
	var trans_glass := StandardMaterial3D.new()
	trans_glass.albedo_color = Color(0.22, 0.26, 0.30, 0.36)
	trans_glass.roughness = 0.14
	trans_glass.metallic_specular = 0.55
	trans_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_quad(holder, Vector2(open_w - 0.06, transom_h - 0.10), Vector3(x_door, open_h + 0.09 + (transom_h - 0.10) * 0.5, WALL_Z + 0.04), trans_glass)
	for spoke_deg in [-52.0, -26.0, 0.0, 26.0, 52.0]:
		_box(holder, Vector3(0.022, transom_h - 0.10, 0.03), Vector3(x_door + sin(deg_to_rad(spoke_deg)) * 0.38, open_h + 0.26, WALL_Z + 0.05), satin_trim, Vector3(0.0, 0.0, -spoke_deg * 0.65))

	# Swung-open heavy paneled mahogany door leaf (hinged on left jamb, swung 104 deg inward into Study)
	var leaf_pivot := Node3D.new()
	leaf_pivot.name = "RpgOpenDoorLeaf"
	leaf_pivot.position = Vector3(x_l + 0.02, 0.0, WALL_Z + 0.12)
	leaf_pivot.rotation_degrees = Vector3(0.0, -104.0, 0.0) # swings wide inward toward near-left so opening is unmistakable!
	holder.add_child(leaf_pivot)
	var leaf_w := 1.24
	var leaf_h := 2.40
	var leaf_t := 0.068
	_box(leaf_pivot, Vector3(leaf_w, leaf_h, leaf_t), Vector3(leaf_w * 0.5, leaf_h * 0.5, 0.0), satin_trim, Vector3.ZERO, true)
	# Recessed mahogany panels on both faces of the open door leaf
	for py in [0.58, 1.68]:
		var ph := 0.78 if py < 1.0 else 0.96
		for px in [0.34, 0.90]:
			_box(leaf_pivot, Vector3(0.40, ph, leaf_t + 0.024), Vector3(px, py, 0.0), satin_wood, Vector3.ZERO, true)
	# Quiet aged-bronze kickplate, hinges, and brass doorknob on both sides
	_box(leaf_pivot, Vector3(leaf_w - 0.06, 0.16, leaf_t + 0.010), Vector3(leaf_w * 0.5, 0.10, 0.0), quiet_bronze)
	for hy in [0.38, 1.22, 2.04]:
		_cyl(leaf_pivot, 0.016, 0.12, Vector3(0.01, hy, leaf_t * 0.5 + 0.01), quiet_bronze, Vector3.ZERO, 8)
	var knob_m := SphereMesh.new()
	knob_m.radius = 0.038
	knob_m.height = 0.076
	for side_z in [-1.0, 1.0]:
		_box(leaf_pivot, Vector3(0.06, 0.22, 0.012), Vector3(leaf_w - 0.12, 1.02, side_z * (leaf_t * 0.5 + 0.008)), quiet_bronze)
		_add(leaf_pivot, knob_m, _mat("Brass"), Vector3(leaf_w - 0.12, 1.02, side_z * (leaf_t * 0.5 + 0.065)))
	return holder


## Builds a 1931 ribbed cast-iron steam radiator with a brass valve wheel and subtle rising heat shimmer.
static func _build_rpg_radiator(root: Node3D, amb: CampusAmbience, pos: Vector3) -> Node3D:
	var rad := Node3D.new()
	rad.name = "RpgStudyRadiator"
	rad.position = pos
	root.add_child(rad)

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.11, 0.10, 0.095)
	iron_mat.metallic = 0.72
	iron_mat.roughness = 0.48
	iron_mat.metallic_specular = 0.45

	var ribs := 9
	var rib_gap := 0.075
	var start_x := -float(ribs - 1) * rib_gap * 0.5
	for i in range(ribs):
		var rx := start_x + float(i) * rib_gap
		_box(rad, Vector3(0.042, 0.66, 0.16), Vector3(rx, 0.42, 0.0), iron_mat, Vector3.ZERO, true)
		_cyl(rad, 0.022, 0.66, Vector3(rx, 0.42, 0.072), iron_mat, Vector3.ZERO, 8)
	# Top and bottom tie pipes + cast feet
	_cyl(rad, 0.026, float(ribs) * rib_gap + 0.06, Vector3(0.0, 0.70, 0.0), iron_mat, Vector3(0.0, 0.0, 90.0), 8)
	_cyl(rad, 0.026, float(ribs) * rib_gap + 0.06, Vector3(0.0, 0.14, 0.0), iron_mat, Vector3(0.0, 0.0, 90.0), 8)
	for fx in [start_x + 0.02, -start_x - 0.02]:
		_box(rad, Vector3(0.06, 0.12, 0.20), Vector3(fx, 0.06, 0.0), iron_mat)
	# Brass steam inlet pipe & valve wheel on the left side
	_cyl(rad, 0.016, 0.24, Vector3(start_x - 0.09, 0.12, 0.0), _mat("Brass"), Vector3.ZERO, 8)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.028
	wheel.outer_radius = 0.044
	_add(rad, wheel, _mat("Brass"), Vector3(start_x - 0.09, 0.26, 0.0))

	# Subtle warm rising heat shimmer wisps above the radiator (High setting; hidden on Low)
	if amb != null:
		var shimmer_mat := CampusMaterials.overlay("rpg_rad_shimmer", CampusTextures.soft_blob(), Color(1.0, 0.80, 0.56, 0.024), true)
		for wi in range(3):
			var wx := (float(wi) - 1.0) * 0.20
			var by := 0.94 + float(wi % 2) * 0.07
			var wisp := _quad(rad, Vector2(0.18, 0.56), Vector3(wx, by, 0.04), shimmer_mat)
			wisp.name = "RpgRadiatorShimmer_%d" % wi
			wisp.set_meta("rpg_high_only", true)
			amb.shimmer_nodes.append({"node": wisp, "base_y": by, "seed": float(wi) * 2.1 + 0.7})
	_contact_shadow(rad, Vector3(0.0, 0.0, 0.02), Vector2(0.86, 0.36), 0.0, 0.68)
	return rad


## Adapts the Study built by _build_study() for Detective RPG Scene 1:
## - Fixes composition (hides cut-off ORNE LIBRARY sign, adds dark foreground armchair/table/bookcase)
## - Builds a real open hallway doorway behind the visitor with recessed corridor depth & swung-open leaf
## - Establishes warm green desk lamp (main key) vs cool rain-blue window (secondary) with dark corners
## - Replaces room-wide square dust with localized soft circular dust near lamp & window + moving rain floor shadow
## - Adds living details (visible swinging grandfather clock, cast-iron radiator shimmer, gentle lamp flicker)
## - Quiets rugs, removes violet trunk seam glow, softens wainscot top specular, and differentiates materials
static func enhance_study_for_rpg(root: Node3D) -> Dictionary:
	var amb := root.find_child("Ambience", false, false) as CampusAmbience
	var room_len: float = GameState.CAMPUS_ROOMS["study"]["len"]
	var extra_front := 4.4 # extends FRONT_Z from 6.6 to 11.0
	var ext_mid_z := FRONT_Z + extra_front * 0.5
	var floor_tile := 2.0

	# Hand-waxed oak floor material (warm readable oak planks so dark furniture and figures separate cleanly)
	var floor_rpg_mat := CampusMaterials.tiled(
		"floor_study_rpg_main",
		StudyTextures.get_plank_floor_albedo(),
		Vector2(SEG / floor_tile, (FRONT_Z - WALL_Z) / floor_tile),
		0.66,
		StudyTextures.get_wood_normal(),
		0.26
	)
	floor_rpg_mat.albedo_color = Color(1.06, 1.00, 0.94)
	floor_rpg_mat.metallic_specular = 0.09

	var floor_ext_mat := CampusMaterials.tiled(
		"floor_study_rpg_ext",
		StudyTextures.get_plank_floor_albedo(),
		Vector2(SEG / floor_tile, extra_front / floor_tile),
		0.66,
		StudyTextures.get_wood_normal(),
		0.26
	)
	floor_ext_mat.albedo_color = Color(1.06, 1.00, 0.94)
	floor_ext_mat.metallic_specular = 0.09

	# Rubbed satin wainscot & trim (eliminates the hard white specular line on top of the wainscot!)
	var satin_wood := _wood("Walnut").duplicate() as StandardMaterial3D
	satin_wood.roughness = 0.76
	satin_wood.metallic_specular = 0.08
	satin_wood.albedo_color = satin_wood.albedo_color.darkened(0.06)
	var satin_trim := _wood("Mahogany").duplicate() as StandardMaterial3D
	satin_trim.roughness = 0.74
	satin_trim.metallic_specular = 0.09
	satin_trim.albedo_color = satin_trim.albedo_color.darkened(0.04)

	# Quiet heirloom rugs (deep oxblood/indigo/antique-ochre wool — readable weave without crushing into near-black)
	var quiet_runner_mat := CampusMaterials.rug("rug_study_rpg_runner", CampusTextures.rpg_study_rug("runner", true))
	quiet_runner_mat.albedo_color = Color(1.32, 1.28, 1.22)
	quiet_runner_mat.roughness = 0.98
	quiet_runner_mat.metallic_specular = 0.02
	var quiet_carpet_mat := CampusMaterials.rug("rug_study_rpg_carpet", CampusTextures.rpg_study_rug("carpet", false))
	quiet_carpet_mat.albedo_color = Color(1.32, 1.28, 1.22)
	quiet_carpet_mat.roughness = 0.98
	quiet_carpet_mat.metallic_specular = 0.02

	var wall_tex := CampusTextures.damask("study", Color(0.105, 0.165, 0.130), Color(0.150, 0.225, 0.170))
	var end_ext_mat := CampusMaterials.tiled("endwall_study_rpg_ext", wall_tex, Vector2(extra_front / 1.2, ROOM_H / 1.2), 0.92)
	var front_wall_mat := CampusMaterials.tiled("frontwall_study_rpg", wall_tex, Vector2((room_len + 4.0) / 1.2, ROOM_H / 1.2), 0.92)
	var ceil_mat := satin_wood
	var wh := 1.40

	# Extend floor, walls, and ceiling forward so the angled camera never sees outside the room
	var segs := int(ceil((room_len + 4.0) / SEG))
	for i in range(segs):
		var cx := -2.0 + SEG * (float(i) + 0.5)
		_flat(root, Vector2(SEG, extra_front), Vector3(cx, 0.0, ext_mid_z), floor_ext_mat).set_meta("campus_part", "Floor")
		var cp := PlaneMesh.new()
		cp.size = Vector2(SEG, extra_front)
		_add(root, cp, ceil_mat, Vector3(cx, ROOM_H, ext_mid_z), Vector3(180.0, 0.0, 0.0)).set_meta("campus_part", "Ceiling")
	for side in [-1.0, 1.0]:
		var ex: float = -0.9 if side < 0.0 else room_len + 0.9
		var yaw := 90.0 if side < 0.0 else -90.0
		_quad(root, Vector2(extra_front, ROOM_H), Vector3(ex, ROOM_H * 0.5, ext_mid_z), end_ext_mat, Vector3(0.0, yaw, 0.0)).set_meta("campus_part", "EndWall")
		var inx: float = ex - side * 0.03
		_box(root, Vector3(0.06, wh - 0.20, extra_front), Vector3(inx, 0.20 + (wh - 0.20) * 0.5, ext_mid_z), satin_wood)
		_box(root, Vector3(0.12, 0.20, extra_front), Vector3(inx - side * 0.03, 0.10, ext_mid_z), satin_trim)
		_box(root, Vector3(0.14, 0.09, extra_front), Vector3(inx - side * 0.04, wh, ext_mid_z), satin_trim)
	var fz := FRONT_Z + extra_front
	_quad(root, Vector2(room_len + 4.0, ROOM_H), Vector3(room_len * 0.5, ROOM_H * 0.5, fz), front_wall_mat, Vector3(0.0, 180.0, 0.0)).set_meta("campus_part", "FrontWall")

	# Pass 1: Restyle existing Study shell, quiet rugs, soften wainscot specular, hide classic-only clutter & square dust
	var orne_sign := root.find_child("RoomSignGroup_orne_library", false, false) as Node3D
	if orne_sign:
		orne_sign.visible = false
	var old_dust := root.find_child("DustMotes", false, false) as Node3D
	if old_dust:
		old_dust.visible = false
		if old_dust is CPUParticles3D:
			(old_dust as CPUParticles3D).emitting = false
	var old_show := root.find_child("RpgShowcase", false, false) as Node3D
	if old_show:
		old_show.visible = false

	for child in root.get_children():
		if not (child is Node3D):
			continue
		var n := child as Node3D
		var part := String(n.get_meta("campus_part", ""))
		var model := String(n.get_meta("campus_model", ""))
		var rpg_p := String(n.get_meta("rpg_prop", ""))

		# Hide classic action upgrade props (coat stand, ice pick rack, commission board, condenser lens)
		if rpg_p in ["coat_stand", "ice_pick_rack", "commission_board", "condenser_lens", "darkroom_rack"]:
			n.visible = false
			continue
		# Hide the old small right-side foreground coffee table (we replace it with a richer dark foreground corner)
		if model == "coffee_table" and n.position.z > 2.0 and n.position.x > 15.0:
			n.visible = false
			continue

		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if part == "Floor" and mi.position.z < FRONT_Z:
				mi.material_override = floor_rpg_mat
			elif part == "RugRunner":
				mi.material_override = quiet_runner_mat
			elif part == "RugCarpet":
				mi.material_override = quiet_carpet_mat
			elif part == "LampBounce":
				# Remove flat additive whiteout decals; real SpotLight3D + SSIL carries the warm bounce naturally
				mi.visible = false
			elif part == "TwilightShaft":
				mi.set_meta("rpg_high_only", true)
				if mi.material_override is StandardMaterial3D:
					var sm := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
					sm.albedo_color = Color(0.36, 0.56, 0.94, 0.14)
					mi.material_override = sm
			elif part == "TwilightPool":
				if mi.material_override is StandardMaterial3D:
					var pm := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
					pm.albedo_color = Color(0.32, 0.50, 0.88, 0.22)
					mi.material_override = pm
			elif mi.mesh is BoxMesh and mi.position.y <= 1.50 and (absf(mi.position.z - WALL_Z) < 0.20 or absf(mi.position.x + 0.9) < 0.25 or absf(mi.position.x - (room_len + 0.9)) < 0.25):
				# Soften wainscot cap rail and wall dado panels to satin wood (kills white specular streak)
				if mi.material_override == _wood("Mahogany"):
					mi.material_override = satin_trim
				elif mi.material_override == _wood("Walnut"):
					mi.material_override = satin_wood
			elif String(n.name).begins_with("Halo") and n.position.y > 4.0:
				# Dim chandelier halos so corners drop into real darkness
				n.visible = false

		# Enable real shadow casting on key furniture and differentiate hero materials
		if model in ["desk", "bookcase", "globe", "crate", "radio", "wingback", "coffee_table"]:
			_enable_shadows_recursive(n, true)

		# Remove the purple/violet seam glow AND make metal straps dark wrought iron (not reflective blue) on Lake's trunk
		if model == "crate":
			var seam_dark := StandardMaterial3D.new()
			seam_dark.albedo_color = Color(0.055, 0.044, 0.036)
			seam_dark.roughness = 0.88
			seam_dark.metallic = 0.0
			seam_dark.metallic_specular = 0.08
			seam_dark.emission_enabled = false
			var trunk_iron := StandardMaterial3D.new()
			trunk_iron.resource_name = "TrunkWroughtIron"
			trunk_iron.albedo_color = Color(0.072, 0.066, 0.062)
			trunk_iron.metallic = 0.22
			trunk_iron.roughness = 0.78
			trunk_iron.metallic_specular = 0.14
			trunk_iron.emission_enabled = false
			for cm_v in n.find_children("*", "MeshInstance3D", true, false):
				var cm := cm_v as MeshInstance3D
				if cm.mesh == null:
					continue
				for s in range(cm.mesh.get_surface_count()):
					var surf_mat := cm.get_active_material(s)
					var sname: String = (cm.mesh as ArrayMesh).surface_get_name(s) if cm.mesh is ArrayMesh else ""
					var mname: String = surf_mat.resource_name if surf_mat != null else ""
					if sname.contains("CrateSeam") or mname.contains("CrateSeam") or (surf_mat is StandardMaterial3D and (surf_mat as StandardMaterial3D).emission_enabled):
						cm.set_surface_override_material(s, seam_dark)
					elif mname.contains("Iron") or sname.contains("Iron") or (surf_mat is StandardMaterial3D and (surf_mat as StandardMaterial3D).metallic > 0.5 and not mname.contains("Brass") and not sname.contains("Brass")):
						cm.set_surface_override_material(s, trunk_iron)

		# Material differentiation on Dyer's oak desk: warm satin wood, emerald banker's shade, matte leather blotter, polished brass, matte paper
		if model == "desk":
			for dm_v in n.find_children("*", "MeshInstance3D", true, false):
				var dm := dm_v as MeshInstance3D
				if dm.mesh == null:
					continue
				for s in range(dm.mesh.get_surface_count()):
					var cur_m := dm.get_active_material(s) as StandardMaterial3D
					if cur_m == null:
						continue
					var rname := cur_m.resource_name
					if rname.contains("LampGreen") or rname.contains("GreenGlass") or rname.contains("Shade"):
						var shade_m := cur_m.duplicate() as StandardMaterial3D
						shade_m.albedo_color = Color(0.07, 0.40, 0.17)
						shade_m.roughness = 0.12
						shade_m.metallic_specular = 0.72
						shade_m.emission_enabled = true
						shade_m.emission = Color(0.14, 0.58, 0.24)
						shade_m.emission_energy_multiplier = 0.65
						dm.set_surface_override_material(s, shade_m)
					elif rname.contains("Leather") or rname.contains("Velvet") or rname.contains("Blotter") or rname.contains("Felt") or cur_m.albedo_color.g > cur_m.albedo_color.r * 1.25:
						# Matte dark hunter-green leather desk blotter (never emissive!)
						var blot_m := cur_m.duplicate() as StandardMaterial3D
						blot_m.albedo_color = Color(0.055, 0.135, 0.082)
						blot_m.roughness = 0.86
						blot_m.metallic_specular = 0.06
						blot_m.emission_enabled = false
						dm.set_surface_override_material(s, blot_m)
					elif rname.contains("Brass") or rname.contains("Gilt"):
						var br_m := cur_m.duplicate() as StandardMaterial3D
						br_m.metallic = 0.88
						br_m.roughness = 0.24
						dm.set_surface_override_material(s, br_m)
					elif rname.contains("Oak") or rname.contains("Walnut") or rname.contains("Mahogany"):
						var wk_m := cur_m.duplicate() as StandardMaterial3D
						wk_m.roughness = 0.42
						wk_m.metallic_specular = 0.22
						dm.set_surface_override_material(s, wk_m)
					elif rname.contains("Paper") or rname.contains("Parchment"):
						var pp_m := cur_m.duplicate() as StandardMaterial3D
						pp_m.roughness = 0.94
						pp_m.metallic_specular = 0.03
						dm.set_surface_override_material(s, pp_m)

		# Make wall lamp (sconce) globes visibly glow warm amber rather than looking gray and unlit
		if model == "sconce":
			var lit_globe := StandardMaterial3D.new()
			lit_globe.resource_name = "RpgLitSconceGlass"
			lit_globe.albedo_color = Color(1.0, 0.92, 0.72)
			lit_globe.roughness = 0.24
			lit_globe.metallic_specular = 0.25
			lit_globe.emission_enabled = true
			lit_globe.emission = Color(1.0, 0.80, 0.44)
			lit_globe.emission_energy_multiplier = 2.6
			for sm_v in n.find_children("*", "MeshInstance3D", true, false):
				var smi := sm_v as MeshInstance3D
				if smi.mesh == null:
					continue
				for s in range(smi.mesh.get_surface_count()):
					var surf_m := smi.get_active_material(s)
					var mname := surf_m.resource_name if surf_m != null else ""
					var sname := (smi.mesh as ArrayMesh).surface_get_name(s) if smi.mesh is ArrayMesh else ""
					if smi.name.contains("Globe") or mname.contains("LampGlass") or sname.contains("LampGlass") or mname.contains("Glass"):
						smi.set_surface_override_material(s, lit_globe)

		# Replace blotchy brass plates on the door beside Lake's trunk with the quiet aged bronze used on the hall door
		if model == "door" and n.visible:
			var door_bronze := StandardMaterial3D.new()
			door_bronze.resource_name = "RpgDoorQuietBronze"
			door_bronze.albedo_color = Color(0.13, 0.10, 0.075)
			door_bronze.metallic = 0.18
			door_bronze.roughness = 0.80
			door_bronze.metallic_specular = 0.12
			for dm_v in n.find_children("*", "MeshInstance3D", true, false):
				var dmi := dm_v as MeshInstance3D
				if dmi.mesh == null:
					continue
				for s in range(dmi.mesh.get_surface_count()):
					var surf_m := dmi.get_active_material(s)
					var mname := surf_m.resource_name if surf_m != null else ""
					var sname := (dmi.mesh as ArrayMesh).surface_get_name(s) if dmi.mesh is ArrayMesh else ""
					if mname.contains("Brass") or sname.contains("Brass") or mname.contains("Gilt") or sname.contains("Gilt") or dmi.name.contains("KickPlate") or dmi.name.contains("SignPlate") or dmi.name.contains("Escutcheon"):
						dmi.set_surface_override_material(s, door_bronze)

	# Pass 2: Tune ceiling lights for readable walls/floor while keeping corners darker than the desk; extinguish CrateSeamLight
	var crate_light := root.find_child("CrateSeamLight", true, false) as OmniLight3D
	if crate_light:
		crate_light.visible = false
		crate_light.light_energy = 0.0
	var old_banker := root.find_child("BankerLampLight", true, false) as OmniLight3D
	if old_banker:
		old_banker.visible = false
		old_banker.light_energy = 0.0
	if amb != null:
		var kept_lamps: Array[Dictionary] = []
		for entry in amb.lamp_lights:
			var l := entry.get("light", null) as OmniLight3D
			if not is_instance_valid(l):
				continue
			if l.name == "CrateSeamLight" or l.name == "BankerLampLight":
				continue
			if l.name == "ChandelierLight":
				var is_right_ch := l.position.x > 16.0
				var ch_energy := 0.62 if is_right_ch else 0.44
				l.light_energy = ch_energy
				l.omni_range = 14.0 if is_right_ch else 12.0
				l.shadow_enabled = false
				entry["base"] = ch_energy
			elif l.name == "RadioDialLight":
				l.light_energy = 0.34
				entry["base"] = 0.34
			kept_lamps.append(entry)
		amb.lamp_lights = kept_lamps
	for l_v in root.find_children("*", "OmniLight3D", true, false):
		var ol := l_v as OmniLight3D
		if ol.name == "ChandelierLight":
			var is_right_ch := ol.position.x > 16.0
			ol.light_energy = 0.62 if is_right_ch else 0.44
			ol.omni_range = 14.0 if is_right_ch else 12.0
			ol.shadow_enabled = false
		elif ol.name == "CurioSpotLight":
			ol.light_energy = 0.28
		elif ol.name == "FireLight":
			ol.light_energy = 0.72

	# Pass 3: Build the genuine OPEN hallway doorway behind the visitor (x = 10.2)
	var open_door := _build_rpg_open_hallway_door(root, 10.2, satin_wood, satin_trim, wall_tex)

	# Pass 4: Main Warm Key (Green Desk Lamp Spot + Soft Warm Bounce), Cool Secondary (Rain-Blue Window), & Trunk Wall Sconce
	var x_desk := 13.4
	var desk_spot := SpotLight3D.new()
	desk_spot.name = "RpgDeskLampSpot"
	desk_spot.position = Vector3(x_desk + 0.62, 1.50, -1.78)
	desk_spot.light_color = Color(1.0, 0.78, 0.42)
	desk_spot.light_energy = 5.4
	desk_spot.spot_range = 9.0
	desk_spot.spot_attenuation = 1.08
	desk_spot.spot_angle = 76.0
	desk_spot.spot_angle_attenuation = 1.20
	desk_spot.shadow_enabled = true
	desk_spot.shadow_bias = 0.04
	desk_spot.shadow_blur = 2.2
	desk_spot.light_volumetric_fog_energy = 1.5
	root.add_child(desk_spot)
	desk_spot.look_at(Vector3(x_desk - 0.05, 0.15, -0.45), Vector3.UP)

	# Warm under-shade bounce illuminating Dyer's coat, books, and the oak desk gently without blowing out faces
	var desk_bounce := _light(root, Vector3(x_desk + 0.50, 1.28, -1.35), Color(1.0, 0.80, 0.46), 2.15, 7.6, false)
	desk_bounce.name = "RpgDeskLampBounce"
	desk_bounce.omni_attenuation = 1.20
	desk_bounce.light_volumetric_fog_energy = 0.75

	# Cool storm-blue secondary light slanting through the rain-streaked window
	var win_spot := SpotLight3D.new()
	win_spot.name = "RpgWindowSpot"
	win_spot.position = Vector3(16.0, 3.05, -2.68)
	win_spot.light_color = Color(0.46, 0.68, 0.98)
	win_spot.light_energy = 4.0
	win_spot.spot_range = 10.5
	win_spot.spot_attenuation = 1.05
	win_spot.spot_angle = 56.0
	win_spot.spot_angle_attenuation = 1.35
	win_spot.shadow_enabled = true
	win_spot.shadow_bias = 0.04
	win_spot.shadow_blur = 2.6
	win_spot.light_volumetric_fog_energy = 1.8
	win_spot.set_meta("rpg_high_shadow", true)
	root.add_child(win_spot)
	win_spot.look_at(Vector3(15.85, 0.0, 1.25), Vector3.UP)

	# Motivated warm wall sconce light right beside Lake's shipping trunk (existing sconce sits at x = 21.18, y = 2.75)
	var trunk_sconce := _light(root, Vector3(21.18, 2.55, -2.05), Color(1.0, 0.78, 0.46), 2.9, 7.8, false)
	trunk_sconce.name = "RpgTrunkSconceLight"
	trunk_sconce.omni_attenuation = 1.15
	trunk_sconce.light_volumetric_fog_energy = 0.60

	# Soft warm floor bounce lifting the oak planks behind the dark foreground chair/table/bookcase so they read as a crisp dark silhouette
	var fg_floor_fill := _light(root, Vector3(16.9, 1.85, 1.35), Color(0.96, 0.82, 0.60), 1.45, 7.0, false)
	fg_floor_fill.name = "RpgForegroundFloorFill"
	fg_floor_fill.omni_attenuation = 1.25
	fg_floor_fill.light_volumetric_fog_energy = 0.25
	fg_floor_fill.set_meta("rpg_high_energy", 1.45)
	fg_floor_fill.set_meta("rpg_low_energy", 2.25)

	# Low-quality indirect bounce stand-in (off on High where SSIL handles warm indirect bounce; on Low compensates for disabled SSIL)
	var low_bounce := _light(root, Vector3(14.0, 3.10, 0.65), Color(0.94, 0.82, 0.64), 0.0, 18.0, false)
	low_bounce.name = "RpgLowBounceFill"
	low_bounce.omni_attenuation = 0.90
	low_bounce.light_volumetric_fog_energy = 0.0
	low_bounce.set_meta("rpg_high_energy", 0.0)
	low_bounce.set_meta("rpg_low_energy", 1.65)

	if amb != null:
		amb.spot_lamp_lights.append({"light": desk_spot, "base": 5.4, "seed": 2.3, "flicker": 0.040})
		amb.spot_lamp_lights.append({"light": desk_bounce, "base": 2.15, "seed": 5.1, "flicker": 0.028})
		amb.spot_lamp_lights.append({"light": trunk_sconce, "base": 2.9, "seed": 8.4, "flicker": 0.026})

	# Pass 5: Air & Life — soft localized circular dust, moving rain floor shadow, visible grandfather clock, cast-iron radiator
	_make_rpg_dust_zone(root, "RpgLampDust", Vector3(x_desk + 0.45, 1.38, -1.55), Vector3(0.95, 0.55, 0.85), Color(1.0, 0.84, 0.52, 0.24), 18)
	_make_rpg_dust_zone(root, "RpgWindowDust", Vector3(16.0, 2.05, -1.80), Vector3(1.10, 1.10, 0.95), Color(0.62, 0.78, 1.0, 0.20), 22)

	# Animated rain-streaked shadow moving across the floor beneath the window
	var rain_sh_mat := StandardMaterial3D.new()
	rain_sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_sh_mat.albedo_texture = CampusTextures.rain_floor_shadow()
	rain_sh_mat.albedo_color = Color(0.06, 0.12, 0.24, 0.50)
	rain_sh_mat.uv1_scale = Vector3(2.2, 2.0, 1.0)
	rain_sh_mat.disable_receive_shadows = true
	var rain_sh := _flat(root, Vector2(2.4, 2.6), Vector3(16.0, 0.020, -1.05), rain_sh_mat)
	rain_sh.name = "RpgWindowRainShadow"
	if amb != null:
		amb.rain_shadow_materials.append(rain_sh_mat)

	# Visible longcase grandfather clock right beside the window (where coat stand was hidden), swinging its brass pendulum
	var study_clock := prop(root, "grandfather_clock", Vector3(17.52, 0.0, WALL_Z + 0.28), -6.0, Vector2(0.85, 0.65))
	study_clock.name = "RpgStudyClock"
	_enable_shadows_recursive(study_clock, true)
	var study_pend := study_clock.find_child("Rig_Pendulum", true, false) as Node3D
	if study_pend and amb != null:
		amb.pendulums.append(study_pend)
		# Gleaming brass pendulum bob so the swing reads cleanly from the Study camera
		var bob_m := CylinderMesh.new()
		bob_m.top_radius = 0.062
		bob_m.bottom_radius = 0.062
		bob_m.height = 0.022
		var brass_bob := _mat("Brass").duplicate() as StandardMaterial3D
		brass_bob.metallic = 0.90
		brass_bob.roughness = 0.20
		brass_bob.emission_enabled = true
		brass_bob.emission = Color(0.55, 0.42, 0.16)
		brass_bob.emission_energy_multiplier = 0.22
		_add(study_pend, bob_m, brass_bob, Vector3(0.0, -0.58, 0.02), Vector3(90.0, 0.0, 0.0))
	_quad(study_clock, Vector2(0.32, 0.32), Vector3(0.0, 2.08, 0.1575), CampusMaterials.picture("clock_dial_rpg", StudyTextures.get_clock_face_albedo(), 0.55)).set_meta("campus_part", "ClockDial")

	# Ribbed 1931 cast-iron steam radiator tucked beside the window with rising heat shimmer
	_build_rpg_radiator(root, amb, Vector3(16.78, 0.0, WALL_Z + 0.24))

	# Pass 6: Dark foreground reading corner anchoring the close right edge (dark silhouette against lighter oak floor, clear of walkable zone z <= 1.15)
	var fg_leather := StandardMaterial3D.new()
	fg_leather.albedo_color = Color(0.165, 0.092, 0.070)
	fg_leather.roughness = 0.48
	fg_leather.metallic_specular = 0.22
	fg_leather.normal_enabled = true
	fg_leather.normal_texture = CampusTextures.fine_normal()
	fg_leather.normal_scale = 0.45

	var fg_chair := prop(root, "wingback", Vector3(16.10, 0.0, 3.05), -142.0, Vector2(1.5, 1.2), 1.08)
	fg_chair.name = "RpgFgWingback"
	_enable_shadows_recursive(fg_chair, true)
	for cm_v in fg_chair.find_children("*", "MeshInstance3D", true, false):
		var cmi := cm_v as MeshInstance3D
		if cmi.mesh != null:
			for s in range(cmi.mesh.get_surface_count()):
				var sm := cmi.get_active_material(s) as StandardMaterial3D
				if sm != null and (sm.resource_name.contains("Leather") or sm.resource_name.contains("Velvet")):
					cmi.set_surface_override_material(s, fg_leather)

	var fg_table := prop(root, "coffee_table", Vector3(17.80, 0.0, 2.75), -18.0, Vector2(1.3, 0.85), 1.05)
	fg_table.name = "RpgFgSideTable"
	_enable_shadows_recursive(fg_table, true)
	_book_pile(root, Vector3(17.75, LOW_TABLE_TOP_Y * 1.05, 2.72), 4, 11)

	var fg_case := prop(root, "bookcase", Vector3(19.45, 0.0, 3.30), -114.0, Vector2(1.8, 0.85), 1.02)
	fg_case.name = "RpgFgBookcase"
	_enable_shadows_recursive(fg_case, true)

	# Pass 7: Whitmore's open cream stationery resting on the left side of Dyer's oak desk
	var letter_mat := CampusMaterials.picture("whitmore_letter_sheet", CampusTextures.printed_page("letter", false), 0.94)
	letter_mat.metallic_specular = 0.03
	var letter := _quad(root, Vector2(0.32, 0.24), Vector3(x_desk - 0.72, DESK_TOP_Y + 0.008, -1.52), letter_mat, Vector3(-90.0, 10.0, 0.0))
	letter.name = "WhitmoreLetter"
	letter.set_meta("rpg_prop", "whitmore_letter")

	# Pass 8: Arthur Gedney staged just inside the OPEN hallway doorway (x = 10.2), with grounded foot shadow & shadows ON
	var gedney_pos := Vector3(10.72, 0.0, -1.72)
	var gedney_npc := _faculty(root, "gedney", gedney_pos, -40.0)
	gedney_npc.name = "RpgNpc_gedney"
	gedney_npc.visible = false
	_enable_shadows_recursive(gedney_npc, true)
	# Hide the detached static contact shadow placed by _faculty() and attach an owned grounded foot shadow directly to Gedney
	for child in root.get_children():
		if child is MeshInstance3D and child.name == "ContactShadow" and child.position.distance_to(Vector3(gedney_pos.x, 0.022, gedney_pos.z + 0.04)) < 0.25:
			child.visible = false
	var g_shadow_mat := CampusMaterials.overlay("rpg_gedney_foot_shadow", CampusTextures.soft_blob(), Color(0.0, 0.0, 0.0, 0.82))
	var g_shadow := _flat(gedney_npc, Vector2(0.92, 0.72), Vector3(0.0, 0.022, 0.0), g_shadow_mat)
	g_shadow.name = "RpgGedneyShadow"

	# Gentle warm doorway modeling light when Gedney arrives (soft energy so his eyes & mouth read crisply without blowing out)
	var door_light := _light(root, Vector3(11.35, 2.02, -0.92), Color(1.0, 0.84, 0.62), 0.95, 4.4, false)
	door_light.name = "GedneyDoorLight"
	door_light.omni_attenuation = 1.45
	door_light.visible = false

	return {
		"gedney": gedney_npc,
		"door_light": door_light,
		"open_door": open_door,
		"desk_spot": desk_spot,
		"window_spot": win_spot,
		"trunk_sconce": trunk_sconce,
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


## Shared helper: extends a room shell forward by extra_front so the angled RPG camera never sees outside.
static func _extend_rpg_room_shell(root: Node3D, room_len: float, floor_mat: Material, wall_mat: Material, end_mat: Material, wood: Material, trim: Material, wh: float, extra_front: float = 4.6) -> void:
	var ext_mid_z := FRONT_Z + extra_front * 0.5
	var segs := int(ceil((room_len + 4.0) / SEG))
	for i in range(segs):
		var cx := -2.0 + SEG * (float(i) + 0.5)
		_flat(root, Vector2(SEG, extra_front), Vector3(cx, 0.0, ext_mid_z), floor_mat).set_meta("campus_part", "Floor")
		var cp := PlaneMesh.new()
		cp.size = Vector2(SEG, extra_front)
		_add(root, cp, wood, Vector3(cx, ROOM_H, ext_mid_z), Vector3(180.0, 0.0, 0.0)).set_meta("campus_part", "Ceiling")
	for side in [-1.0, 1.0]:
		var ex: float = -0.9 if side < 0.0 else room_len + 0.9
		var yaw := 90.0 if side < 0.0 else -90.0
		_quad(root, Vector2(extra_front, ROOM_H), Vector3(ex, ROOM_H * 0.5, ext_mid_z), end_mat, Vector3(0.0, yaw, 0.0)).set_meta("campus_part", "EndWall")
		var inx: float = ex - side * 0.03
		_box(root, Vector3(0.06, wh - 0.20, extra_front), Vector3(inx, 0.20 + (wh - 0.20) * 0.5, ext_mid_z), wood)
		_box(root, Vector3(0.12, 0.20, extra_front), Vector3(inx - side * 0.03, 0.10, ext_mid_z), trim)
		_box(root, Vector3(0.14, 0.09, extra_front), Vector3(inx - side * 0.04, wh, ext_mid_z), trim)
	var fz := FRONT_Z + extra_front
	_quad(root, Vector2(room_len + 4.0, ROOM_H), Vector3(room_len * 0.5, ROOM_H * 0.5, fz), wall_mat, Vector3(0.0, 180.0, 0.0)).set_meta("campus_part", "FrontWall")


## Shared helper: makes sconce globes visibly glow warm amber instead of dull gray.
static func _light_sconce_globes(node: Node3D, energy: float = 2.4) -> void:
	var lit_globe := StandardMaterial3D.new()
	lit_globe.resource_name = "RpgLitSconceGlass"
	lit_globe.albedo_color = Color(1.0, 0.92, 0.72)
	lit_globe.roughness = 0.24
	lit_globe.metallic_specular = 0.25
	lit_globe.emission_enabled = true
	lit_globe.emission = Color(1.0, 0.80, 0.44)
	lit_globe.emission_energy_multiplier = energy
	for sm_v in node.find_children("*", "MeshInstance3D", true, false):
		var smi := sm_v as MeshInstance3D
		if smi.mesh == null:
			continue
		for s in range(smi.mesh.get_surface_count()):
			var surf_m := smi.get_active_material(s)
			var mname := surf_m.resource_name if surf_m != null else ""
			var sname := (smi.mesh as ArrayMesh).surface_get_name(s) if smi.mesh is ArrayMesh else ""
			if smi.name.contains("Globe") or mname.contains("LampGlass") or sname.contains("LampGlass") or mname.contains("Glass"):
				smi.set_surface_override_material(s, lit_globe)


## Adapts the Faculty Lounge built by _build_lounge() for Detective RPG Scene 2 (October 13, 1931, morning):
## - Main light: low glowing coal fire in the grand stone hearth (warm & slightly stuffy)
## - Secondary light: pale cool October morning sun slanting through the tall leaded windows
## - Period details: tufted leather wingback chairs, portrait of a former dean above the hearth,
##   porcelain coffee cups left behind (with curling steam), and a 1931 newspaper on a stick
## - Character: Dr. Evelyn Mercer upright beside her leather chair, black medical satchel resting by the fender
static func enhance_lounge_for_rpg(root: Node3D) -> Dictionary:
	var amb := root.find_child("Ambience", false, false) as CampusAmbience
	var room_len: float = GameState.CAMPUS_ROOMS["lounge"]["len"]
	var extra_front := 4.6
	var floor_tile := 2.0

	# Warm waxed parquet floor (readable value separation against dark leather chairs & figures)
	var floor_rpg_mat := CampusMaterials.tiled(
		"floor_lounge_rpg_main",
		CampusTextures.parquet(),
		Vector2(SEG / floor_tile, (FRONT_Z - WALL_Z) / floor_tile),
		0.60,
		StudyTextures.get_wood_normal(),
		0.24
	)
	floor_rpg_mat.albedo_color = Color(1.08, 1.00, 0.90)
	floor_rpg_mat.metallic_specular = 0.10

	var floor_ext_mat := CampusMaterials.tiled(
		"floor_lounge_rpg_ext",
		CampusTextures.parquet(),
		Vector2(SEG / floor_tile, extra_front / floor_tile),
		0.60,
		StudyTextures.get_wood_normal(),
		0.24
	)
	floor_ext_mat.albedo_color = Color(1.08, 1.00, 0.90)
	floor_ext_mat.metallic_specular = 0.10

	# Rubbed satin mahogany wainscot & walnut trim (no harsh specular lines)
	var satin_wood := _wood("Mahogany").duplicate() as StandardMaterial3D
	satin_wood.roughness = 0.74
	satin_wood.metallic_specular = 0.08
	var satin_trim := _wood("Walnut").duplicate() as StandardMaterial3D
	satin_trim.roughness = 0.76
	satin_trim.metallic_specular = 0.08

	var wall_tex := CampusTextures.damask("lounge", Color(0.185, 0.130, 0.080), Color(0.245, 0.175, 0.105))
	var end_ext_mat := CampusMaterials.tiled("endwall_lounge_rpg_ext", wall_tex, Vector2(extra_front / 1.2, ROOM_H / 1.2), 0.92)
	var front_wall_mat := CampusMaterials.tiled("frontwall_lounge_rpg", wall_tex, Vector2((room_len + 4.0) / 1.2, ROOM_H / 1.2), 0.92)
	_extend_rpg_room_shell(root, room_len, floor_ext_mat, front_wall_mat, end_ext_mat, satin_wood, satin_trim, 1.50, extra_front)

	# Quiet aged warm-ochre/navy club rugs (low enough value that Mercer & Dyer silhouettes read in one glance)
	var quiet_runner_mat := CampusMaterials.rug("rug_lounge_rpg_runner", CampusTextures.rug("lounge_rpg", Color(0.075, 0.095, 0.145), Color(0.24, 0.098, 0.064), Color(0.38, 0.28, 0.15), Color(0.45, 0.39, 0.30)))
	quiet_runner_mat.albedo_color = Color(0.84, 0.80, 0.74)
	quiet_runner_mat.roughness = 0.98
	quiet_runner_mat.metallic_specular = 0.02
	var quiet_carpet_mat := CampusMaterials.rug("rug_lounge_rpg_carpet", CampusTextures.rug("lounge_rpg_sq", Color(0.24, 0.098, 0.064), Color(0.075, 0.095, 0.145), Color(0.38, 0.28, 0.15), Color(0.45, 0.39, 0.30), false))
	quiet_carpet_mat.albedo_color = Color(0.84, 0.80, 0.74)
	quiet_carpet_mat.roughness = 0.98
	quiet_carpet_mat.metallic_specular = 0.02

	# Hide classic-only NPCs, square dust, and room signs; disable lightning/rain for crisp October morning
	for hide_name in ["Faculty_wilmarth", "Faculty_pabodie", "DustMotes", "RoomSignGroup_orne_library"]:
		var hn := root.find_child(hide_name, false, false) as Node3D
		if hn != null:
			hn.visible = false
			if hn is CPUParticles3D:
				(hn as CPUParticles3D).emitting = false
	if amb != null:
		amb.window_views.clear()
		amb.rain_materials.clear()

	# Pass 1: Restyle shell, swap windows to pale October morning sky, quiet classic flames into a low coal fire
	var morning_glass_idx := 0
	for child in root.get_children():
		if not (child is Node3D):
			continue
		var n := child as Node3D
		var part := String(n.get_meta("campus_part", ""))
		var model := String(n.get_meta("campus_model", ""))

		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if part == "Floor" and mi.position.z < FRONT_Z:
				mi.material_override = floor_rpg_mat
			elif part == "RugRunner":
				mi.visible = false
			elif part == "RugCarpet":
				mi.visible = false
			elif part == "WindowGlass":
				var qm := mi.mesh as QuadMesh
				var asp := (qm.size.x / maxf(0.1, qm.size.y)) if qm != null else 0.85
				var mtex := WindowViews.arkham_day("morning", morning_glass_idx, asp, false)
				morning_glass_idx += 1
				mi.material_override = CampusMaterials.picture("arkham_morn_%d" % morning_glass_idx, mtex, 0.25, 1.35)
			elif part == "WindowRain":
				mi.visible = false
			elif part == "WindowMist":
				if mi.material_override is StandardMaterial3D:
					var mm := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
					mm.albedo_color = Color(0.92, 0.95, 1.0, 0.16)
					mi.material_override = mm
			elif part == "TwilightShaft":
				mi.set_meta("rpg_high_only", true)
				if mi.material_override is StandardMaterial3D:
					var sm := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
					sm.albedo_color = Color(0.76, 0.86, 1.0, 0.20)
					mi.material_override = sm
			elif part == "TwilightPool":
				if mi.material_override is StandardMaterial3D:
					var pm := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
					pm.albedo_color = Color(0.72, 0.82, 0.98, 0.24)
					mi.material_override = pm
			elif part == "LampBounce":
				mi.visible = false
			elif String(n.name).begins_with("Flame"):
				# Lower flames into a steady, glowing low coal fire
				n.scale = Vector3(0.85, 0.52, 1.0)
			elif String(n.name).begins_with("Halo") and n.position.y > 4.0:
				n.visible = false
			elif mi.mesh is QuadMesh and mi.position.distance_to(Vector3(7.88, 0.452, -1.50)) < 0.25:
				# Hide classic action-game printed letter quad so no unintended readable text appears in RPG lounge
				mi.visible = false
			elif mi.mesh is QuadMesh and mi.position.distance_to(Vector3(15.4, 0.80, -2.315)) < 0.25:
				# Hide classic action-game gazette text quad in chess nook
				mi.visible = false
			elif mi.mesh is BoxMesh and mi.position.x > 16.5 and mi.position.y < 0.45 and mi.position.z > 1.8:
				# Move lone right-side floor book pile off the bare floor (restacked onto foreground coffee table below)
				mi.visible = false
			elif mi.mesh is BoxMesh and mi.position.y <= 1.60 and (absf(mi.position.z - WALL_Z) < 0.20 or absf(mi.position.x + 0.9) < 0.25 or absf(mi.position.x - (room_len + 0.9)) < 0.25):
				if mi.material_override == _wood("Mahogany"):
					mi.material_override = satin_wood
				elif mi.material_override == _wood("Walnut"):
					mi.material_override = satin_trim

		if model in ["chesterfield", "hearth", "chess_table", "sideboard", "coffee_table", "ottoman", "gramophone"]:
			_enable_shadows_recursive(n, true)
		if model == "chesterfield":
			# Hide the blocky built-in paper and the center seat cushion so our sculpted dented leather cushion sits flush
			for cch in n.find_children("*", "MeshInstance3D", true, false):
				var cmi := cch as MeshInstance3D
				if cmi.name.contains("FoldedNewspaper"):
					cmi.visible = false
		if model == "sconce":
			_light_sconce_globes(n, 2.2)

	# Replace square fire spark quads with soft round glowing embers
	_soften_fire_embers(root)

	# Keep flame ambience bases scaled to low coal fire
	if amb != null:
		for fl in amb.flames:
			fl["scale"] = Vector3(0.85, 0.52, 1.0)
		for l_entry in amb.lamp_lights:
			var l := l_entry.get("light", null) as OmniLight3D
			if is_instance_valid(l) and l.name == "ChandelierLight":
				l.light_energy = 0.58
				l.omni_range = 14.0
				l.shadow_enabled = false
				l_entry["base"] = 0.58
		for f_entry in amb.fire_lights:
			var flt := f_entry.get("light", null) as OmniLight3D
			if is_instance_valid(flt):
				flt.light_color = Color(1.0, 0.56, 0.22)
				flt.light_energy = 3.2
				flt.omni_range = 11.5
				f_entry["base"] = 3.2

	var x_hearth := 11.0
	# Glowing coal ember bed tucked low inside the hearth grate
	var coal_mat := StandardMaterial3D.new()
	coal_mat.albedo_color = Color(0.14, 0.05, 0.02)
	coal_mat.roughness = 0.92
	coal_mat.emission_enabled = true
	coal_mat.emission = Color(1.0, 0.34, 0.06)
	coal_mat.emission_energy_multiplier = 2.8
	for ci in range(7):
		var cx := x_hearth - 0.38 + float(ci) * 0.125
		var cr := 0.065 + float(ci % 3) * 0.015
		var cs := SphereMesh.new()
		cs.radius = cr
		cs.height = cr * 1.4
		var coal_mi := _add(root, cs, coal_mat, Vector3(cx, 0.29 + float(ci % 2) * 0.02, WALL_Z + 0.50))
		coal_mi.name = "RpgCoalEmber_%d" % ci

	# Smaller, quieter woven wool rugs with real beveled thickness & fringe, exposing fire-reflecting floorboards
	var rug_hearth := _rpg_prop(root, "lounge_rug_hearth", Vector3(10.85, 0.002, -0.45), 0.0)
	rug_hearth.name = "RpgLoungeRugHearth"
	var rug_fg := _rpg_prop(root, "lounge_rug_fg", Vector3(11.35, 0.002, 3.22), 2.5)
	rug_fg.name = "RpgLoungeRugFg"

	# Dim, serious 19th-century oil portrait of a former dean hung cleanly in full camera view beside the hearth
	var dean_frame := prop(root, "portrait_frame", Vector3(13.56, 1.94, WALL_Z + 0.06), 0.0, Vector2.ZERO, 0.76)
	dean_frame.name = "RpgDeanPortraitFrame"
	for fm_v in dean_frame.find_children("*", "MeshInstance3D", true, false):
		var fm := fm_v as MeshInstance3D
		if fm.mesh == null:
			continue
		for s in range(fm.mesh.get_surface_count()):
			var fmat := fm.get_active_material(s) as StandardMaterial3D
			if fmat != null and (fmat.resource_name.contains("Gilt") or fmat.resource_name.contains("Brass")):
				var aged_gilt := fmat.duplicate() as StandardMaterial3D
				aged_gilt.albedo_color = Color(0.38, 0.26, 0.11)
				aged_gilt.roughness = 0.58
				aged_gilt.metallic = 0.34
				aged_gilt.metallic_specular = 0.12
				fm.set_surface_override_material(s, aged_gilt)
	var dean_oil_mat := CampusMaterials.picture("portrait_dean_oil_rpg", CampusTextures.dean_oil_portrait(), 0.78)
	dean_oil_mat.metallic_specular = 0.04
	var dean_canvas := _quad(root, Vector2(0.62, 0.84), Vector3(13.56, 1.94, WALL_Z + 0.095), dean_oil_mat)
	dean_canvas.name = "RpgDeanPortrait"
	dean_canvas.set_meta("campus_part", "PortraitCanvas")
	# Place tidy books on the foreground coffee table instead of bare floor
	_book_pile(root, Vector3(11.68, 0.442, 3.34), 3, 9)

	# Tufted leather wingback chairs drawn around the coal fire (rich worn oxblood/chestnut leather)
	var worn_leather := StandardMaterial3D.new()
	worn_leather.albedo_color = Color(0.24, 0.105, 0.072)
	worn_leather.roughness = 0.44
	worn_leather.metallic_specular = 0.24
	worn_leather.normal_enabled = true
	worn_leather.normal_texture = CampusTextures.fine_normal()
	worn_leather.normal_scale = 0.48
	var dark_leather := worn_leather.duplicate() as StandardMaterial3D
	dark_leather.albedo_color = Color(0.16, 0.088, 0.065)

	var chair_l := prop(root, "wingback", Vector3(8.55, 0.0, -1.78), 38.0, Vector2(1.5, 1.2), 1.04)
	chair_l.name = "RpgLoungeChairLeft"
	var chair_r := prop(root, "wingback", Vector3(13.20, 0.0, -1.78), -38.0, Vector2(1.5, 1.2), 1.04)
	chair_r.name = "RpgLoungeChairRight"
	var fg_chair := prop(root, "wingback", Vector3(14.10, 0.0, 2.95), -145.0, Vector2(1.5, 1.2), 1.06)
	fg_chair.name = "RpgLoungeFgChair"
	for ch_node in [chair_l, chair_r, fg_chair]:
		_enable_shadows_recursive(ch_node, true)
		var lmat := dark_leather if ch_node == fg_chair else worn_leather
		for cm_v in ch_node.find_children("*", "MeshInstance3D", true, false):
			var cmi := cm_v as MeshInstance3D
			if cmi.mesh != null:
				for s in range(cmi.mesh.get_surface_count()):
					var sm := cmi.get_active_material(s) as StandardMaterial3D
					if sm != null and (sm.resource_name.contains("Leather") or sm.resource_name.contains("Velvet")):
						cmi.set_surface_override_material(s, lmat)

	# Lived-in details: dark wool overcoat draped over right wingback arm, dented leather cushion on Chesterfield,
	# heavy brass club ashtray & pipe, creased folded broadsheets (no readable text), and crooked book clusters.
	var draped_coat := _rpg_prop(chair_r, "lounge_coat", Vector3(-0.365, 0.652, 0.02), 180.0)
	draped_coat.name = "RpgLoungeDrapedCoat"
	var dented_cushion := _rpg_prop(root, "lounge_cushion_dent", Vector3(7.58, 0.445, WALL_Z + 0.63), 5.0)
	dented_cushion.name = "RpgLoungeDentedCushion"
	var ashtray_sofa := _rpg_prop(root, "lounge_ashtray", Vector3(7.16, 0.442, -1.52), 27.0)
	ashtray_sofa.name = "RpgLoungeAshtraySofa"
	var ashtray_hearth := _rpg_prop(root, "lounge_ashtray", Vector3(12.22, 0.376, -1.32), -44.0)
	ashtray_hearth.name = "RpgLoungeAshtrayHearth"
	var folded_sofa := _rpg_prop(root, "lounge_folded_paper", Vector3(7.84, 0.442, -1.61), -18.0)
	folded_sofa.name = "RpgLoungeFoldedPaperSofa"
	var folded_fg := _rpg_prop(root, "lounge_folded_paper", Vector3(10.86, 0.442, 3.20), 16.0)
	folded_fg.name = "RpgLoungeFoldedPaperFg"
	var books_sofa := _rpg_prop(root, "lounge_books_crooked", Vector3(7.46, 0.442, -1.66), 13.0)
	books_sofa.name = "RpgLoungeBooksCrookedSofa"
	var books_side := _rpg_prop(root, "lounge_books_crooked", Vector3(18.22, 0.92, WALL_Z + 0.42), -14.0)
	books_side.name = "RpgLoungeBooksCrookedSide"

	# Low tea table beside the right leather chair (holds Dyer's cooling coffee cup + curling steam + ashtray)
	var hearth_table := prop(root, "coffee_table", Vector3(12.25, 0.0, -1.48), -12.0, Vector2(1.1, 0.65), 0.85)
	hearth_table.name = "RpgLoungeTeaTable"
	_enable_shadows_recursive(hearth_table, true)

	# Cups left behind & 1931 newspaper on a stick (sculpted Blender props, unevenly placed)
	var cup_hearth := _rpg_prop(root, "coffee_cup", Vector3(12.02, 0.376, -1.46), 24.0)
	cup_hearth.name = "RpgLoungeCupHearth"
	var news_hearth := _rpg_prop(root, "newspaper_stick", Vector3(12.46, 0.376, -1.53), -26.0)
	news_hearth.name = "RpgLoungeNewspaperStickHearth"
	var cup_sofa := _rpg_prop(root, "coffee_cup", Vector3(7.38, 0.442, -1.42), -38.0)
	cup_sofa.name = "RpgLoungeCupSofa"
	var cup_fg := _rpg_prop(root, "coffee_cup", Vector3(11.38, 0.442, 3.18), 65.0)
	cup_fg.name = "RpgLoungeCupFg"

	# Subtle curling steam above Dyer's cooling coffee cup on the hearth tea table (living detail!)
	if amb != null:
		var steam_mat := CampusMaterials.overlay("rpg_coffee_steam", CampusTextures.soft_blob(), Color(0.95, 0.92, 0.86, 0.055), true)
		for wi in range(2):
			var by := 0.56 + float(wi) * 0.10
			var wisp := _quad(root, Vector2(0.11, 0.28), Vector3(12.02 + float(wi) * 0.02, by, -1.46), steam_mat)
			wisp.name = "RpgCoffeeSteam_%d" % wi
			wisp.set_meta("rpg_high_only", true)
			amb.shimmer_nodes.append({"node": wisp, "base_y": by, "seed": 1.3 + float(wi) * 2.4})

	var char_light_mask: int = 1 | Actors3D.DYER_LIGHT_LAYER

	# Main Light: Low coal fire warm SpotLight3D matching Blender FireKey (warm orange fire side on Dyer & Mercer, falling off far from fire)
	var fire_spot := SpotLight3D.new()
	fire_spot.name = "RpgLoungeFireSpot"
	fire_spot.position = Vector3(x_hearth, 0.92, -2.18)
	fire_spot.light_color = Color(1.0, 0.56, 0.22)
	fire_spot.light_energy = 7.6
	fire_spot.spot_range = 10.2
	fire_spot.spot_attenuation = 1.25
	fire_spot.spot_angle = 78.0
	fire_spot.spot_angle_attenuation = 1.15
	fire_spot.shadow_enabled = true
	fire_spot.shadow_bias = 0.04
	fire_spot.shadow_blur = 2.6
	fire_spot.light_volumetric_fog_energy = 0.0
	fire_spot.light_cull_mask = char_light_mask
	root.add_child(fire_spot)
	fire_spot.look_at(Vector3(x_hearth - 0.10, 0.72, 1.35), Vector3.UP)

	# Secondary Cool Light: Pale October morning sun slanting from both leaded windows (cool blue-white on window side of Dyer & Mercer)
	var sun_spot_l := SpotLight3D.new()
	sun_spot_l.name = "RpgLoungeSunSpotLeft"
	sun_spot_l.position = Vector3(7.6, 3.15, -2.65)
	sun_spot_l.light_color = Color(0.66, 0.80, 1.0)
	sun_spot_l.light_energy = 4.6
	sun_spot_l.spot_range = 12.5
	sun_spot_l.spot_attenuation = 1.10
	sun_spot_l.spot_angle = 66.0
	sun_spot_l.spot_angle_attenuation = 1.20
	sun_spot_l.shadow_enabled = true
	sun_spot_l.shadow_bias = 0.04
	sun_spot_l.shadow_blur = 2.6
	sun_spot_l.light_volumetric_fog_energy = 0.0
	sun_spot_l.light_cull_mask = char_light_mask
	sun_spot_l.set_meta("rpg_high_shadow", true)
	root.add_child(sun_spot_l)
	sun_spot_l.look_at(Vector3(8.6, 0.85, 1.55), Vector3.UP)

	var sun_spot_r := SpotLight3D.new()
	sun_spot_r.name = "RpgLoungeSunSpotRight"
	sun_spot_r.position = Vector3(15.4, 3.15, -2.65)
	sun_spot_r.light_color = Color(0.66, 0.80, 1.0)
	sun_spot_r.light_energy = 3.6
	sun_spot_r.spot_range = 11.5
	sun_spot_r.spot_attenuation = 1.15
	sun_spot_r.spot_angle = 62.0
	sun_spot_r.spot_angle_attenuation = 1.20
	sun_spot_r.shadow_enabled = false
	sun_spot_r.light_volumetric_fog_energy = 0.0
	sun_spot_r.light_cull_mask = char_light_mask
	root.add_child(sun_spot_r)
	sun_spot_r.look_at(Vector3(14.2, 0.85, 1.45), Vector3.UP)

	# Soft warm hearth bounce fill on Dyer & Mercer (brighter near fire, dimmer far from fire)
	var hearth_fill := _light(root, Vector3(11.0, 1.85, -0.55), Color(1.0, 0.72, 0.44), 1.45, 7.8, false)
	hearth_fill.name = "RpgLoungeHearthFill"
	hearth_fill.omni_attenuation = 1.35
	hearth_fill.light_cull_mask = char_light_mask
	hearth_fill.set_meta("rpg_high_energy", 1.45)
	hearth_fill.set_meta("rpg_low_energy", 1.65)

	# Subtle cool-neutral front fill matching Blender FrontSoftFill so characters read cleanly everywhere without flattening fire contrast
	var front_fill := _light(root, Vector3(8.5, 2.95, 5.20), Color(0.84, 0.82, 0.80), 0.72, 16.0, false)
	front_fill.name = "RpgLoungeFrontFill"
	front_fill.omni_attenuation = 0.90
	front_fill.light_cull_mask = char_light_mask
	front_fill.set_meta("rpg_high_energy", 0.72)
	front_fill.set_meta("rpg_low_energy", 0.82)

	# Low-quality indirect bounce stand-in (0 on High; compensated on Low)
	var low_bounce := _light(root, Vector3(11.0, 3.20, 1.20), Color(0.95, 0.84, 0.68), 0.0, 18.0, false)
	low_bounce.name = "RpgLowBounceFill"
	low_bounce.omni_attenuation = 0.88
	low_bounce.light_volumetric_fog_energy = 0.0
	low_bounce.light_cull_mask = 1
	low_bounce.set_meta("rpg_high_energy", 0.0)
	low_bounce.set_meta("rpg_low_energy", 1.45)

	if amb != null:
		amb.spot_lamp_lights.append({"light": fire_spot, "base": 7.6, "seed": 3.7, "flicker": 0.075})

	# Faint air you can see: pale morning dust in the October sunbeam & faint coal-warm motes near hearth
	_make_rpg_dust_zone(root, "RpgLoungeSunDust", Vector3(8.2, 2.10, -1.45), Vector3(1.4, 1.1, 1.1), Color(0.84, 0.90, 1.0, 0.18), 22)
	_make_rpg_dust_zone(root, "RpgLoungeCoalSmoke", Vector3(x_hearth, 1.55, -1.65), Vector3(1.2, 0.8, 0.8), Color(1.0, 0.78, 0.54, 0.15), 16)

	# Dr. Evelyn Mercer standing crisp & upright beside her leather chair, facing Dyer
	var mercer_pos := RpgStudyStage.npc_position("lounge", "mercer")
	var mercer_npc := _faculty(root, "mercer", mercer_pos, -28.0)
	mercer_npc.name = "RpgNpc_mercer"
	_enable_shadows_recursive(mercer_npc, true)
	# Hide handheld satchel in Scene 2 because her satchel rests against the hearth fender beside her ankle
	var held_satchel := mercer_npc.find_child("Rig_Satchel", true, false) as Node3D
	if held_satchel != null:
		held_satchel.visible = false
	for child in root.get_children():
		if child is MeshInstance3D and child.name == "ContactShadow" and child.position.distance_to(Vector3(mercer_pos.x, 0.022, mercer_pos.z + 0.04)) < 0.25:
			child.visible = false
	# Soft dark contact shadow under EACH of Mercer's shoes (above 0.018 hearth rug thickness)
	var m_shoe_mat := CampusMaterials.overlay("rpg_mercer_foot_shadow", CampusTextures.soft_blob(), Color(0.0, 0.0, 0.0, 0.88))
	m_shoe_mat.render_priority = 2
	var m_shadow := _flat(mercer_npc, Vector2(0.32, 0.24), Vector3(-0.08, 0.023, 0.11), m_shoe_mat)
	m_shadow.name = "RpgMercerShadow"
	var m_shadow_r := _flat(mercer_npc, Vector2(0.32, 0.24), Vector3(0.08, 0.023, -0.11), m_shoe_mat)
	m_shadow_r.name = "RpgMercerShadowR"

	# Mercer's black medical satchel resting solidly on the floor beside the hearth fender (clear of both Mercer & Dyer silhouettes)
	var floor_satchel := _rpg_prop(root, "mercer_satchel", Vector3(10.30, 0.0, -1.68), 18.0, Vector2(0.60, 0.42))
	floor_satchel.name = "RpgMercerSatchel"
	_enable_shadows_recursive(floor_satchel, true)
	var s_shadow_mat := CampusMaterials.overlay("rpg_satchel_floor_shadow", CampusTextures.soft_blob(), Color(0.0, 0.0, 0.0, 0.86))
	s_shadow_mat.render_priority = 2
	_flat(floor_satchel, Vector2(0.66, 0.44), Vector3(0.0, 0.023, 0.0), s_shadow_mat)

	# Gentle warm modeling light for Dr. Mercer so her face & tailored dark suit read with natural firelight warmth
	var mercer_light := _light(root, Vector3(10.20, 1.85, -0.55), Color(1.0, 0.72, 0.42), 0.78, 4.2, false)
	mercer_light.name = "MercerPortraitLight"
	mercer_light.omni_attenuation = 1.45
	mercer_light.light_cull_mask = 1

	var backdrop_fx := setup_lounge_blender_backdrop(root, mercer_npc, floor_satchel)
	var out: Dictionary = {
		"npc": mercer_npc,
		"satchel": floor_satchel,
		"npc_light": mercer_light,
		"fire_spot": fire_spot,
		"sun_spot": sun_spot_l,
	}
	for k in backdrop_fx.keys():
		out[k] = backdrop_fx[k]
	return out


## Exact View-Projection matrix for a fixed Cycles render camera (vertical FOV, wide render aspect)
## so the Cycles room backdrop stays pixel-locked to the real 3D Faculty Lounge at 16:9, 16:10, and 21:9.
static func compute_render_cam_vp(pos: Vector3, look_at_pt: Vector3, fov_deg: float, aspect: float = LOUNGE_RENDER_ASPECT) -> Projection:
	var cam_xf := Transform3D(Basis.IDENTITY, pos).looking_at(look_at_pt, Vector3.UP)
	var proj := Projection.create_perspective(fov_deg, aspect, 0.05, 200.0)
	return proj * Projection(cam_xf.affine_inverse())


static func _set_layers_recursive(node: Node, layer_mask: int) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).layers = layer_mask
	for ch in node.get_children():
		_set_layers_recursive(ch, layer_mask)


static func _disable_shadows_only_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_disable_shadows_only_recursive(ch)


static func _apply_lounge_backdrop_recursive(node: Node, proj_mat: ShaderMaterial) -> void:
	var nm := String(node.name)
	# Never overwrite live characters or shadow catcher
	if nm in ["RpgNpc_mercer", "RpgMercerSatchel", "RpgLoungeShadowCatcher"]:
		return
	# Keep live flames/sparks/dust/steam/embers materials intact, but NEVER let them cast shadows onto the shadow catcher!
	if nm in ["RpgLoungeSunDust", "RpgLoungeCoalSmoke", "Embers"] or nm.begins_with("Flame") or nm.begins_with("Halo") or nm.begins_with("RpgCoalEmber") or nm.begins_with("RpgCoffeeSteam"):
		_disable_shadows_only_recursive(node)
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var part := String(mi.get_meta("campus_part", ""))
		if nm.begins_with("ContactShadow"):
			mi.visible = false
			return
		if part in ["TwilightShaft", "TwilightPool", "WindowMist"]:
			if mi.has_meta("rpg_high_only"):
				mi.remove_meta("rpg_high_only")
			mi.visible = false
			return
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if nm == "RpgDeanPortrait":
			# Preserve material_override (StandardMaterial3D w/ portrait texture) for compatibility while projecting Cycles render via overlay
			mi.material_overlay = proj_mat
		else:
			mi.material_override = proj_mat
	for ch in node.get_children():
		_apply_lounge_backdrop_recursive(ch, proj_mat)


## Projects the Cycles-rendered Faculty Lounge onto the real 3D room, adds the dynamic firelight
## shadow catcher for Dyer & Mercer, and builds the High-only planar floor reflection SubViewport.
static func setup_lounge_blender_backdrop(root: Node3D, mercer_npc: Node3D, floor_satchel: Node3D) -> Dictionary:
	var tex_explore: Texture2D = load("res://assets/textures/rpg_lounge_backdrop_explore.webp") as Texture2D
	var tex_mercer: Texture2D = load("res://assets/textures/rpg_lounge_backdrop_mercer.webp") as Texture2D
	var proj_shader: Shader = load("res://assets/shaders/lounge_backdrop_proj.gdshader") as Shader
	var shadow_shader: Shader = load("res://assets/shaders/lounge_shadow_catcher.gdshader") as Shader
	if proj_shader == null or tex_explore == null:
		return {}

	var proj_mat := ShaderMaterial.new()
	proj_mat.shader = proj_shader
	proj_mat.set_shader_parameter("backdrop_tex", tex_explore)
	proj_mat.set_shader_parameter("fire_flicker", 0.0)
	proj_mat.set_shader_parameter("reflection_strength", 0.0)
	var init_cam := RpgStudyStage.camera_for_room_and_focus("lounge", "explore")
	var init_vp := compute_render_cam_vp(init_cam["pos"] as Vector3, init_cam["look_at"] as Vector3, float(init_cam["fov"]))
	proj_mat.set_shader_parameter("render_cam_vp", init_vp)

	_apply_lounge_backdrop_recursive(root, proj_mat)

	# Ensure Dr. Mercer & her floor satchel cast dynamic firelight shadows onto the shadow catcher plane
	# (kept on layer 1 so the shadow catcher's isolated LOUNGE_SHADOW_LAYER light never brightens them)
	if mercer_npc != null and is_instance_valid(mercer_npc):
		_set_layers_recursive(mercer_npc, 1)
		_enable_shadows_recursive(mercer_npc, true)
		for sn in ["RpgMercerShadow", "RpgMercerShadowR"]:
			var ms := mercer_npc.find_child(sn, true, false) as MeshInstance3D
			if ms != null:
				ms.layers = 1
				ms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if floor_satchel != null and is_instance_valid(floor_satchel):
		_set_layers_recursive(floor_satchel, 1)
		_enable_shadows_recursive(floor_satchel, true)

	# Dynamic firelight shadow catcher on the floor (above the 0.018 hearth rug; receives moving shadows from Dyer & Mercer only)
	var shadow_catcher: MeshInstance3D = null
	var shadow_spot: SpotLight3D = null
	if shadow_shader != null:
		var sc_mat := ShaderMaterial.new()
		sc_mat.shader = shadow_shader
		sc_mat.set_shader_parameter("shadow_strength", 0.62)
		sc_mat.render_priority = 1
		var sc_mesh := PlaneMesh.new()
		sc_mesh.size = Vector2(14.5, 6.2)
		shadow_catcher = MeshInstance3D.new()
		shadow_catcher.name = "RpgLoungeShadowCatcher"
		shadow_catcher.mesh = sc_mesh
		shadow_catcher.material_override = sc_mat
		shadow_catcher.position = Vector3(11.4, 0.022, 0.90)
		shadow_catcher.layers = LOUNGE_SHADOW_LAYER
		shadow_catcher.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(shadow_catcher)

		shadow_spot = SpotLight3D.new()
		shadow_spot.name = "RpgLoungeCharShadowSpot"
		shadow_spot.transform = Transform3D(Basis.IDENTITY, Vector3(11.0, 1.78, -3.60)).looking_at(Vector3(11.0, 0.0, 0.90), Vector3.UP)
		shadow_spot.light_color = Color(0.0, 1.0, 0.0) # pure-green tag recognized exclusively by lounge_shadow_catcher.gdshader
		shadow_spot.light_energy = 1.0
		shadow_spot.spot_range = 18.0
		shadow_spot.spot_attenuation = 0.0001
		shadow_spot.spot_angle = 78.0
		shadow_spot.spot_angle_attenuation = 0.0001
		shadow_spot.shadow_enabled = true
		shadow_spot.shadow_bias = 0.012
		shadow_spot.shadow_normal_bias = 0.0
		shadow_spot.shadow_blur = 2.2
		shadow_spot.light_volumetric_fog_energy = 0.0
		shadow_spot.light_cull_mask = LOUNGE_SHADOW_LAYER
		shadow_spot.shadow_caster_mask = 1 | Actors3D.DYER_LIGHT_LAYER
		root.add_child(shadow_spot)

	# Faint planar reflection of Prof. Dyer in the exposed polished herringbone floorboards (High only)
	var refl_vp := SubViewport.new()
	refl_vp.name = "RpgLoungeReflViewport"
	refl_vp.size = Vector2i(480, 270)
	refl_vp.transparent_bg = true
	refl_vp.own_world_3d = false
	refl_vp.handle_input_locally = false
	refl_vp.gui_disable_input = true
	refl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(refl_vp)

	var refl_cam := Camera3D.new()
	refl_cam.name = "RpgLoungeReflCam"
	refl_cam.cull_mask = Actors3D.DYER_LIGHT_LAYER
	refl_cam.near = 0.05
	refl_cam.far = 60.0
	refl_cam.fov = float(init_cam["fov"])
	refl_vp.add_child(refl_cam)
	var p0 := init_cam["pos"] as Vector3
	var t0 := init_cam["look_at"] as Vector3
	refl_cam.transform = Transform3D(Basis.IDENTITY, Vector3(p0.x, -p0.y, p0.z)).looking_at(Vector3(t0.x, -t0.y, t0.z), Vector3.UP)
	proj_mat.set_shader_parameter("dyer_refl_tex", refl_vp.get_texture())

	return {
		"backdrop_proj_mat": proj_mat,
		"backdrop_tex_explore": tex_explore,
		"backdrop_tex_mercer": tex_mercer if tex_mercer != null else tex_explore,
		"backdrop_refl_vp": refl_vp,
		"backdrop_refl_cam": refl_cam,
		"backdrop_shadow_catcher": shadow_catcher,
		"backdrop_shadow_spot": shadow_spot,
		"backdrop_focus": "explore",
	}


## Switches the Cycles Faculty Lounge backdrop & mirrored reflection camera atomically on camera cut/fade.
static func set_lounge_backdrop_camera(lounge_fx: Dictionary, focus_key: String, cam_pos: Vector3, look_at_pt: Vector3, fov_deg: float) -> void:
	if lounge_fx.is_empty():
		return
	var proj_mat := lounge_fx.get("backdrop_proj_mat", null) as ShaderMaterial
	if proj_mat == null:
		return
	var is_mercer := (focus_key == "mercer")
	var tex: Texture2D = (lounge_fx.get("backdrop_tex_mercer", null) if is_mercer else lounge_fx.get("backdrop_tex_explore", null)) as Texture2D
	if tex != null:
		proj_mat.set_shader_parameter("backdrop_tex", tex)
	var vp := compute_render_cam_vp(cam_pos, look_at_pt, fov_deg)
	proj_mat.set_shader_parameter("render_cam_vp", vp)
	lounge_fx["backdrop_focus"] = "mercer" if is_mercer else "explore"

	var refl_cam := lounge_fx.get("backdrop_refl_cam", null) as Camera3D
	if refl_cam != null and is_instance_valid(refl_cam):
		refl_cam.fov = fov_deg
		refl_cam.transform = Transform3D(Basis.IDENTITY, Vector3(cam_pos.x, -cam_pos.y, cam_pos.z)).looking_at(Vector3(look_at_pt.x, -look_at_pt.y, look_at_pt.z), Vector3.UP)


## Updates live slow warm hearth flicker and High/Low floor reflection state on the Cycles lounge backdrop.
static func update_lounge_backdrop_live(lounge_fx: Dictionary, time_sec: float, is_low: bool) -> void:
	if lounge_fx.is_empty():
		return
	var proj_mat := lounge_fx.get("backdrop_proj_mat", null) as ShaderMaterial
	if proj_mat != null:
		var flicker := 0.0 if is_low else (0.045 * sin(time_sec * 1.85) + 0.032 * sin(time_sec * 3.10 + 1.4) + 0.020 * sin(time_sec * 4.70 + 2.9))
		proj_mat.set_shader_parameter("fire_flicker", flicker)
		proj_mat.set_shader_parameter("reflection_strength", 0.0 if is_low else 0.22)
	var refl_vp := lounge_fx.get("backdrop_refl_vp", null) as SubViewport
	if refl_vp != null and is_instance_valid(refl_vp):
		refl_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if is_low else SubViewport.UPDATE_ALWAYS


## Adapts the Orne Library built by _build_library() for Detective RPG Scene 3 (October 13, 1931, afternoon):
## - Matches northwing-2-talk-to-armitage.jpg & VISUAL_STANDARD.md
## - Tall arched Gothic lancet windows pouring warm golden afternoon light + drifting gold dust
## - Iron mezzanine railings, restricted cage, spiral staircase, long oak reading table, dark towering stacks behind
## - Quiet lofty atmosphere that feels larger than the player
## - Character: upgraded 74-year-old Dr. Henry Armitage with folio pressed under his left arm & ash cane
static func enhance_library_for_rpg(root: Node3D) -> Dictionary:
	var amb := root.find_child("Ambience", false, false) as CampusAmbience
	var room_len: float = GameState.CAMPUS_ROOMS["library"]["len"]
	var extra_front := 4.8
	var floor_tile := 3.0

	# Worn cool limestone flagstone floor (differentiated roughness & subtle stone grain)
	var floor_rpg_mat := CampusMaterials.tiled(
		"floor_library_rpg_main",
		CampusTextures.flagstone(),
		Vector2(SEG / floor_tile, (FRONT_Z - WALL_Z) / floor_tile),
		0.76,
		CampusTextures.flagstone_normal(),
		0.65
	)
	floor_rpg_mat.albedo_color = Color(1.04, 1.02, 0.98)
	floor_rpg_mat.metallic_specular = 0.08

	var floor_ext_mat := CampusMaterials.tiled(
		"floor_library_rpg_ext",
		CampusTextures.flagstone(),
		Vector2(SEG / floor_tile, extra_front / floor_tile),
		0.76,
		CampusTextures.flagstone_normal(),
		0.65
	)
	floor_ext_mat.albedo_color = Color(1.04, 1.02, 0.98)
	floor_ext_mat.metallic_specular = 0.08

	var satin_wood := _wood("Oak").duplicate() as StandardMaterial3D
	satin_wood.roughness = 0.76
	satin_wood.metallic_specular = 0.08
	var satin_trim := _wood("Walnut").duplicate() as StandardMaterial3D
	satin_trim.roughness = 0.76
	satin_trim.metallic_specular = 0.08
	var stone_mat := CampusMaterials.masonry("Stone")
	_extend_rpg_room_shell(root, room_len, floor_ext_mat, stone_mat, stone_mat, satin_wood, satin_trim, 1.05, extra_front)

	# Rich aged emerald/crimson/gold library runner echoing northwing-2-talk-to-armitage.jpg
	var quiet_runner_mat := CampusMaterials.rug("rug_lib_rpg_runner", CampusTextures.rug("lib_rpg", Color(0.060, 0.135, 0.095), Color(0.22, 0.070, 0.060), Color(0.38, 0.29, 0.14), Color(0.46, 0.41, 0.32)))
	quiet_runner_mat.albedo_color = Color(0.84, 0.82, 0.76)
	quiet_runner_mat.roughness = 0.98
	quiet_runner_mat.metallic_specular = 0.02

	# Hide classic Armitage (replaced by RPG-staged Armitage), classic RpgShowcase tomes, square dust, and cut-off signs
	for hide_name in ["Faculty_armitage", "RpgShowcase", "DustMotes", "RoomSignGroup_faculty_lounge", "RoomSignGroup_professor's_study"]:
		var hn := root.find_child(hide_name, false, false) as Node3D
		if hn != null:
			hn.visible = false
			if hn is CPUParticles3D:
				(hn as CPUParticles3D).emitting = false
	if amb != null:
		amb.window_views.clear()
		amb.rain_materials.clear()
		for h_entry in amb.halos:
			var hn_h := h_entry.get("node", null) as Node3D
			if is_instance_valid(hn_h):
				hn_h.visible = false
		amb.halos.clear()

	# Pass 1: Restyle floor, rugs, afternoon arched lancet windows (real 3D panes inside pointed stone), golden sun shafts,
	# matte library wood/iron (zero white edges), and real 3D emerald half-cylinder banker's lamps (zero offset smears).
	var aft_glass_idx := 0
	var alcove_positions: Array[Vector3] = []
	var reading_table_node: Node3D = null
	var card_catalog_node: Node3D = null
	for child in root.get_children():
		if not (child is Node3D):
			continue
		var n := child as Node3D
		var part := String(n.get_meta("campus_part", ""))
		var model := String(n.get_meta("campus_model", ""))

		if model == "alcove":
			alcove_positions.append(n.position)
		elif model == "reading_table":
			reading_table_node = n
		elif model == "card_catalog":
			card_catalog_node = n

		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if part == "Floor" and mi.position.z < FRONT_Z:
				mi.material_override = floor_rpg_mat
			elif part == "RugRunner":
				mi.material_override = quiet_runner_mat
			elif part == "WindowGlass":
				# Seat lower lancet pane flush inside the stone jambs (z = WALL_Z + 0.215, width 0.65m <= 0.68m opening)
				var qm := (mi.mesh as QuadMesh).duplicate() as QuadMesh if mi.mesh is QuadMesh else QuadMesh.new()
				qm.size = Vector2(0.65, 1.61)
				mi.mesh = qm
				mi.position.z = WALL_Z + 0.215
				var asp := qm.size.x / maxf(0.1, qm.size.y)
				var atex := WindowViews.arkham_day("afternoon", aft_glass_idx, asp, false)
				aft_glass_idx += 1
				mi.material_override = CampusMaterials.picture("arkham_aft_%d" % aft_glass_idx, atex, 0.22, 1.45)
			elif part == "WindowBranches":
				var qmb := (mi.mesh as QuadMesh).duplicate() as QuadMesh if mi.mesh is QuadMesh else QuadMesh.new()
				qmb.size = Vector2(0.65, 1.61)
				mi.mesh = qmb
				mi.position.z = WALL_Z + 0.218
			elif part == "WindowLeading":
				var qml := (mi.mesh as QuadMesh).duplicate() as QuadMesh if mi.mesh is QuadMesh else QuadMesh.new()
				qml.size = Vector2(0.65, 1.61)
				mi.mesh = qml
				mi.position.z = WALL_Z + 0.224
			elif part == "WindowSky":
				# Hide all rectangular WindowSky quads; replaced below by real 3D pointed lancet & circular oculus panes
				mi.visible = false
			elif part == "WindowRain":
				mi.visible = false
			elif part == "WindowMist":
				mi.visible = false
			elif part == "" and mi.mesh is QuadMesh and mi.position.y > 2.55 and absf(mi.position.z - (WALL_Z + 0.179)) < 0.04:
				# Hide unmasked square leading overlay quads over Gothic sky tracery
				mi.visible = false
			elif part == "MoonShaft":
				# Transform cool moon shafts into warm golden October afternoon sunbeams!
				mi.set_meta("rpg_high_only", true)
				if mi.material_override is StandardMaterial3D:
					var gm := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
					gm.albedo_color = Color(1.0, 0.84, 0.44, 0.26)
					mi.material_override = gm
			elif part == "LampBounce":
				mi.visible = false
			elif String(n.name).begins_with("Halo"):
				# Hide ALL offset floating halo smear billboards in Library
				n.visible = false

		if model in ["lectern", "spiral_stair", "reading_table", "cage_gate", "mezzanine", "stack_lower", "stack_upper", "card_catalog", "ottoman", "library_ladder"]:
			_enable_shadows_recursive(n, true)
		if model in ["mezzanine", "stack_lower", "stack_upper", "library_ladder", "lectern", "reading_table", "card_catalog", "spiral_stair"]:
			# Dull specular reflection on shelf fronts, gallery floor edge, and dark iron so zero edges flash white
			var darken := 0.82 if model in ["mezzanine", "stack_lower", "stack_upper"] else 0.92
			_matte_library_furniture(n, darken)
		if model == "lectern":
			# Crisp warm emerald glass glow directly on the lectern lamp shade
			for dm_v in n.find_children("*", "MeshInstance3D", true, false):
				var dm := dm_v as MeshInstance3D
				if dm.mesh == null:
					continue
				for s in range(dm.mesh.get_surface_count()):
					var cur_m := dm.get_active_material(s) as StandardMaterial3D
					if cur_m != null and (cur_m.resource_name.contains("BankerGlass") or cur_m.resource_name.contains("LampGreen") or cur_m.resource_name.contains("GreenGlass") or cur_m.resource_name.contains("Shade")):
						var shade_m := cur_m.duplicate() as StandardMaterial3D
						shade_m.albedo_color = Color(0.06, 0.46, 0.18)
						shade_m.roughness = 0.24
						shade_m.metallic = 0.0
						shade_m.metallic_specular = 0.16
						shade_m.emission_enabled = true
						shade_m.emission = Color(0.10, 0.72, 0.26)
						shade_m.emission_energy_multiplier = 1.45
						dm.set_surface_override_material(s, shade_m)

	# Build real 3D Gothic pointed lancet arch & circular oculus panes strictly inside each alcove's stone reveal
	_build_library_gothic_panes(root, alcove_positions)

	# Rebuild the 3 Library desk banker's lamps (2 on reading_table, 1 on card_catalog) with full glowing green glass
	# half-cylinder shades over warm incandescent bulbs (replacing the GLB's backward cable-reel lamp heads).
	if reading_table_node != null:
		_rebuild_library_banker_lamps(reading_table_node, [
			{"name": "ReadingLampLeft", "cx": -0.70, "stem_y": 0.95, "stem_z": -0.10, "shade_y": 1.19, "shade_z": -0.015, "length": 0.34, "radius": 0.105, "cut_y": 1.02, "cut_r": 0.22},
			{"name": "ReadingLampRight", "cx": 0.70, "stem_y": 0.95, "stem_z": -0.10, "shade_y": 1.19, "shade_z": -0.015, "length": 0.34, "radius": 0.105, "cut_y": 1.02, "cut_r": 0.22},
		])
	if card_catalog_node != null:
		_rebuild_library_banker_lamps(card_catalog_node, [
			{"name": "CatalogLamp", "cx": -0.48, "stem_y": 1.60, "stem_z": -0.08, "shade_y": 1.81, "shade_z": -0.010, "length": 0.28, "radius": 0.088, "cut_y": 1.66, "cut_r": 0.20},
		])

	# Tune ceiling chandeliers down so tall afternoon windows + banker's lamps dominate while dark stacks tower behind
	if amb != null:
		for l_entry in amb.lamp_lights:
			var l := l_entry.get("light", null) as OmniLight3D
			if not is_instance_valid(l):
				continue
			if l.name == "ChandelierLight":
				l.light_energy = 0.48
				l.omni_range = 15.0
				l.shadow_enabled = false
				l_entry["base"] = 0.48
			elif l.name == "LecternLampLight":
				l.light_color = Color(1.0, 0.84, 0.52)
				l.light_energy = 1.45
				l.omni_range = 5.5
				l_entry["base"] = 1.45
			elif l.name == "ReadingLampLight":
				l.light_color = Color(1.0, 0.82, 0.48)
				l.light_energy = 1.85
				l.omni_range = 6.5
				l_entry["base"] = 1.85

	# Open January wireless bulletin ledger on the long oak reading table
	var bulletin_mat := CampusMaterials.picture("lib_wireless_ledger", CampusTextures.printed_page("letter", false), 0.92)
	bulletin_mat.metallic_specular = 0.03
	var ledger_cover := _mat("BookNavy")
	_box(root, Vector3(0.54, 0.028, 0.36), Vector3(16.65, TABLE_TOP_Y + 0.014, -1.62), ledger_cover, Vector3(0.0, -8.0, 0.0), true)
	_quad(root, Vector2(0.48, 0.32), Vector3(16.65, TABLE_TOP_Y + 0.032, -1.62), bulletin_mat, Vector3(-90.0, -8.0, 0.0))

	# Cast-iron steam radiator tucked beside the stone pier (Scene 3 description: radiators clank softly)
	_build_rpg_radiator(root, amb, Vector3(14.35, 0.0, WALL_Z + 0.28))

	# Foreground reading-room anchor (low oak book table & stacked folios near camera front-right, clear of z <= 1.15)
	var fg_table := prop(root, "coffee_table", Vector3(15.20, 0.0, 3.25), -14.0, Vector2(1.4, 0.8), 1.10)
	fg_table.name = "RpgLibFgTable"
	_enable_shadows_recursive(fg_table, true)
	_matte_library_furniture(fg_table, 0.90)
	_book_pile(root, Vector3(15.05, LOW_TABLE_TOP_Y * 0.88, 3.20), 5, 13)
	_book_pile(root, Vector3(14.42, 0.0, 3.22), 4, 7)

	# Main Light: Warm golden October afternoon sun pouring through the tall arched Gothic lancet windows
	var sun_spot := SpotLight3D.new()
	sun_spot.name = "RpgLibrarySunSpot"
	sun_spot.position = Vector3(16.85, 4.15, -2.55)
	sun_spot.light_color = Color(1.0, 0.84, 0.50)
	sun_spot.light_energy = 5.8
	sun_spot.spot_range = 15.0
	sun_spot.spot_attenuation = 0.95
	sun_spot.spot_angle = 66.0
	sun_spot.spot_angle_attenuation = 1.22
	sun_spot.shadow_enabled = true
	sun_spot.shadow_bias = 0.04
	sun_spot.shadow_blur = 2.4
	sun_spot.light_volumetric_fog_energy = 2.4
	root.add_child(sun_spot)
	sun_spot.look_at(Vector3(15.40, 0.0, 1.35), Vector3.UP)

	# Secondary Warm Lectern Key framing Armitage, the iron rail, and Dyer in the left nave
	var lectern_spot := SpotLight3D.new()
	lectern_spot.name = "RpgLibraryLecternSpot"
	lectern_spot.position = Vector3(9.45, 3.15, -1.35)
	lectern_spot.light_color = Color(1.0, 0.84, 0.52)
	lectern_spot.light_energy = 3.4
	lectern_spot.spot_range = 10.5
	lectern_spot.spot_attenuation = 1.05
	lectern_spot.spot_angle = 70.0
	lectern_spot.spot_angle_attenuation = 1.25
	lectern_spot.shadow_enabled = true
	lectern_spot.shadow_bias = 0.04
	lectern_spot.shadow_blur = 2.4
	lectern_spot.light_volumetric_fog_energy = 1.2
	lectern_spot.set_meta("rpg_high_shadow", true)
	root.add_child(lectern_spot)
	lectern_spot.look_at(Vector3(11.45, 0.45, -0.75), Vector3.UP)

	# Cool quiet stone-hall secondary fill positioned away from the gallery deck edge (no white edge grazing)
	var cool_clerestory := _light(root, Vector3(12.2, 3.60, 2.35), Color(0.58, 0.72, 0.94), 1.05, 16.5, false)
	cool_clerestory.name = "RpgLibraryCoolFill"
	cool_clerestory.omni_attenuation = 1.08
	cool_clerestory.set_meta("rpg_high_energy", 1.05)
	cool_clerestory.set_meta("rpg_low_energy", 1.55)

	# Low-quality indirect bounce stand-in (0 on High where SSIL carries bounce)
	var low_bounce := _light(root, Vector3(13.2, 3.20, 1.85), Color(0.96, 0.86, 0.68), 0.0, 20.0, false)
	low_bounce.name = "RpgLowBounceFill"
	low_bounce.omni_attenuation = 0.88
	low_bounce.light_volumetric_fog_energy = 0.0
	low_bounce.set_meta("rpg_high_energy", 0.0)
	low_bounce.set_meta("rpg_low_energy", 1.85)

	if amb != null:
		amb.spot_lamp_lights.append({"light": lectern_spot, "base": 3.4, "seed": 4.2, "flicker": 0.025})

	# Gold dust hanging quietly in the tall arched afternoon window light (High-only)
	_make_rpg_dust_zone(root, "RpgLibraryGoldDust1", Vector3(16.2, 2.35, -1.25), Vector3(1.65, 1.45, 1.25), Color(1.0, 0.86, 0.48, 0.30), 28)
	_make_rpg_dust_zone(root, "RpgLibraryGoldDust2", Vector3(11.5, 2.55, -0.85), Vector3(1.85, 1.35, 1.15), Color(1.0, 0.88, 0.54, 0.22), 22)

	# Dr. Henry Armitage (upgraded 74-year-old model with folio under left arm & ash cane) beside the iron rail
	var armitage_pos := RpgStudyStage.npc_position("library", "armitage")
	var armitage_npc := _faculty(root, "armitage", armitage_pos, -24.0)
	armitage_npc.name = "RpgNpc_armitage"
	_enable_shadows_recursive(armitage_npc, true)
	for child in root.get_children():
		if child is MeshInstance3D and child.name == "ContactShadow" and child.position.distance_to(Vector3(armitage_pos.x, 0.022, armitage_pos.z + 0.04)) < 0.25:
			child.visible = false
	var a_shadow_mat := CampusMaterials.overlay("rpg_armitage_foot_shadow", CampusTextures.soft_blob(), Color(0.0, 0.0, 0.0, 0.82))
	var a_shadow := _flat(armitage_npc, Vector2(0.96, 0.76), Vector3(0.0, 0.022, 0.0), a_shadow_mat)
	a_shadow.name = "RpgArmitageShadow"

	# Gentle warm modeling light for Armitage so his silver hair, spectacles, and folio read with natural shadow contrast
	var armitage_light := _light(root, Vector3(11.55, 2.08, -0.35), Color(1.0, 0.84, 0.62), 0.55, 4.6, false)
	armitage_light.name = "ArmitagePortraitLight"
	armitage_light.omni_attenuation = 1.35

	return {
		"npc": armitage_npc,
		"npc_light": armitage_light,
		"sun_spot": sun_spot,
		"lectern_spot": lectern_spot,
	}


## Replaces bare square fire spark particles with soft round glowing embers.
static func _soften_fire_embers(root: Node3D) -> void:
	for em_v in root.find_children("Embers", "CPUParticles3D", true, false):
		var em := em_v as CPUParticles3D
		var sq := QuadMesh.new()
		sq.size = Vector2(0.036, 0.036)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_texture = CampusTextures.soft_mote()
		sm.albedo_color = Color(1.0, 0.64, 0.22, 0.95)
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		sq.material = sm
		em.mesh = sq


## Dulls shelf wood, gallery timber deck, and dark iron specularity so no edge flashes white under oblique light.
static func _matte_library_furniture(node: Node3D, darken_wood: float = 0.86) -> void:
	for mi_v in node.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var cur := mi.get_active_material(s) as StandardMaterial3D
			if cur == null:
				continue
			var rname := cur.resource_name
			if rname.contains("LampGreen") or rname.contains("GreenGlass") or rname.contains("Shade") or rname.contains("Glass") or rname.contains("Page"):
				continue
			var dup := cur.duplicate() as StandardMaterial3D
			if rname.contains("Iron"):
				dup.roughness = maxf(dup.roughness, 0.68)
				dup.metallic = minf(dup.metallic, 0.40)
				dup.metallic_specular = minf(dup.metallic_specular, 0.12)
				dup.albedo_color = dup.albedo_color * Color(0.86, 0.86, 0.88, 1.0)
			elif rname.contains("Brass") or rname.contains("Gilt"):
				dup.roughness = maxf(dup.roughness, 0.44)
				dup.metallic_specular = minf(dup.metallic_specular, 0.30)
			else:
				# Wood shelves, mezzanine deck, book bindings, trim: velvety matte antique finish
				dup.roughness = maxf(dup.roughness, 0.94)
				dup.metallic = 0.0
				dup.metallic_specular = 0.02
				if rname.contains("Oak") or rname.contains("Walnut") or rname.contains("Mahogany") or rname.contains("Wood") or mi.name.contains("Deck") or mi.name.contains("Shelf"):
					dup.albedo_color = dup.albedo_color * Color(darken_wood, darken_wood * 0.98, darken_wood * 0.94, 1.0)
			mi.set_surface_override_material(s, dup)


## Builds an opaque afternoon sky material with subtle diamond lead cames baked into the texture.
static func _library_gothic_glass_material(seed_idx: int, key: String) -> StandardMaterial3D:
	var src_tex := WindowViews.arkham_day("afternoon", seed_idx, 1.0, true)
	var src_img := src_tex.get_image()
	var img := src_img.duplicate() as Image
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	for y in range(h):
		var v := 1.0 - float(y) / float(maxi(1, h - 1))
		for x in range(w):
			var u := float(x) / float(maxi(1, w - 1))
			var c := img.get_pixel(x, y)
			var a_came := fposmod(u * 2.4 + v * 2.4, 1.0)
			var b_came := fposmod(u * 2.4 - v * 2.4, 1.0)
			if a_came < 0.055 or b_came < 0.055:
				c = c.darkened(0.68)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.resource_name = key
	mat.albedo_texture = tex
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 1.40
	mat.roughness = 0.24
	mat.metallic_specular = 0.08
	return mat


## Exact inner stone opening half-width of a Library alcove Gothic lancet arch at height y (inset >= 12 mm).
static func library_lancet_inner_half_w(y: float) -> float:
	if y < 2.615 or y > 3.030:
		return 0.0
	var yc := clampf(y, 2.62, 3.025)
	var pts: Array[Vector2] = [
		Vector2(2.62, 0.325),
		Vector2(2.68, 0.318),
		Vector2(2.74, 0.300),
		Vector2(2.80, 0.272),
		Vector2(2.85, 0.240),
		Vector2(2.90, 0.195),
		Vector2(2.94, 0.148),
		Vector2(2.98, 0.090),
		Vector2(3.005, 0.045),
		Vector2(3.025, 0.000),
	]
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if yc >= a.x and yc <= b.x:
			var t := (yc - a.x) / maxf(0.0001, b.x - a.x)
			return lerpf(a.y, b.y, t)
	return 0.0


## Builds real 3D pointed Gothic lancet arch panes and circular oculus discs seated strictly inside each
## alcove's stone reveal (z = WALL_Z + 0.215, inside [WALL_Z + 0.17 .. WALL_Z + 0.31]) so no sky can protrude
## past the stone from any camera angle.
static func _build_library_gothic_panes(root: Node3D, alcove_positions: Array[Vector3]) -> void:
	var pane_z := WALL_Z + 0.215
	var lancet_profile: Array[Vector2] = [
		Vector2(2.62, 0.325),
		Vector2(2.68, 0.318),
		Vector2(2.74, 0.300),
		Vector2(2.80, 0.272),
		Vector2(2.85, 0.240),
		Vector2(2.90, 0.195),
		Vector2(2.94, 0.148),
		Vector2(2.98, 0.090),
		Vector2(3.005, 0.045),
		Vector2(3.025, 0.000),
	]
	var pane_idx := 0
	for alcove_pos in alcove_positions:
		var ax := alcove_pos.x
		# Two pointed lancet arches per alcove
		for sx: float in [-0.46, 0.46]:
			pane_idx += 1
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var y_min := 2.62
			var y_span := 3.025 - y_min
			for i in range(lancet_profile.size() - 1):
				var y0 := lancet_profile[i].x
				var hw0 := lancet_profile[i].y
				var y1 := lancet_profile[i + 1].x
				var hw1 := lancet_profile[i + 1].y
				var v0 := 1.0 - (y0 - y_min) / y_span
				var v1 := 1.0 - (y1 - y_min) / y_span
				var ul0 := 0.5 - hw0 / 0.66
				var ur0 := 0.5 + hw0 / 0.66
				var ul1 := 0.5 - hw1 / 0.66
				var ur1 := 0.5 + hw1 / 0.66
				var bl := Vector3(-hw0, y0 - y_min, 0.0)
				var br := Vector3(hw0, y0 - y_min, 0.0)
				var tl := Vector3(-hw1, y1 - y_min, 0.0)
				var tr := Vector3(hw1, y1 - y_min, 0.0)
				# Godot CW front-face winding facing +Z (front of alcove toward camera)
				if hw1 > 0.001:
					st.set_normal(Vector3(0, 0, 1)); st.set_uv(Vector2(ul0, v0)); st.add_vertex(bl)
					st.set_normal(Vector3(0, 0, 1)); st.set_uv(Vector2(ul1, v1)); st.add_vertex(tl)
					st.set_normal(Vector3(0, 0, 1)); st.set_uv(Vector2(ur1, v1)); st.add_vertex(tr)

					st.set_normal(Vector3(0, 0, 1)); st.set_uv(Vector2(ul0, v0)); st.add_vertex(bl)
					st.set_normal(Vector3(0, 0, 1)); st.set_uv(Vector2(ur1, v1)); st.add_vertex(tr)
					st.set_normal(Vector3(0, 0, 1)); st.set_uv(Vector2(ur0, v0)); st.add_vertex(br)
				else:
					var apex := Vector3(0.0, y1 - y_min, 0.0)
					st.set_normal(Vector3(0, 0, 1)); st.set_uv(Vector2(ul0, v0)); st.add_vertex(bl)
					st.set_normal(Vector3(0, 0, 1)); st.set_uv(Vector2(0.5, v1)); st.add_vertex(apex)
					st.set_normal(Vector3(0, 0, 1)); st.set_uv(Vector2(ur0, v0)); st.add_vertex(br)
			var mesh := st.commit()
			var mi := MeshInstance3D.new()
			mi.name = "RpgLibraryGothicLancet_%d" % pane_idx
			mi.mesh = mesh
			mi.material_override = _library_gothic_glass_material(pane_idx, "arkham_aft_lancet_%d" % pane_idx)
			mi.position = Vector3(ax + sx, y_min, pane_z)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_meta("rpg_gothic_pane", "lancet")
			mi.set_meta("alcove_x", ax)
			mi.set_meta("lancet_cx", ax + sx)
			root.add_child(mi)

		# Circular oculus disc strictly inside the stone oculus ring (radius 0.132m < 0.140m inner stone)
		pane_idx += 1
		var ost := SurfaceTool.new()
		ost.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rad := 0.132
		var segs := 16
		var center := Vector3.ZERO
		for s in range(segs):
			var a0 := TAU * float(s) / float(segs)
			var a1 := TAU * float(s + 1) / float(segs)
			var p0 := Vector3(cos(a0) * rad, sin(a0) * rad, 0.0)
			var p1 := Vector3(cos(a1) * rad, sin(a1) * rad, 0.0)
			# Godot CW winding facing +Z
			ost.set_normal(Vector3(0, 0, 1)); ost.set_uv(Vector2(0.5, 0.5)); ost.add_vertex(center)
			ost.set_normal(Vector3(0, 0, 1)); ost.set_uv(Vector2(0.5 + 0.5 * cos(a1), 0.5 - 0.5 * sin(a1))); ost.add_vertex(p1)
			ost.set_normal(Vector3(0, 0, 1)); ost.set_uv(Vector2(0.5 + 0.5 * cos(a0), 0.5 - 0.5 * sin(a0))); ost.add_vertex(p0)
		var omesh := ost.commit()
		var omi := MeshInstance3D.new()
		omi.name = "RpgLibraryGothicOculus_%d" % pane_idx
		omi.mesh = omesh
		omi.material_override = _library_gothic_glass_material(pane_idx + 10, "arkham_aft_oculus_%d" % pane_idx)
		omi.position = Vector3(ax, 3.625, pane_z)
		omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		omi.set_meta("rpg_gothic_pane", "oculus")
		omi.set_meta("alcove_x", ax)
		omi.set_meta("oculus_r", rad)
		root.add_child(omi)


## Procedural warm-lit Emeralite green cased-glass texture for the 3D banker's lamp half-cylinder shades:
## softly luminous jade-emerald over the bulb center, deepening smoothly to rich bottle-green near the ends & top ridge.
static func _banker_emerald_shade_material() -> StandardMaterial3D:
	var w := 64
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		# v = 0 at front-bottom rim, 0.5 at top crest, 1.0 at back-bottom rim
		var v := float(y) / float(h - 1)
		var rim_dist := minf(v, 1.0 - v) # 0 near lip, 0.5 at crest
		var warm_band := exp(-pow((v - 0.36) / 0.30, 2.0))
		for x in range(w):
			var u := float(x) / float(w - 1)
			var end_fade := clampf(1.0 - pow((u - 0.5) * 2.0, 4.0) * 0.45, 0.42, 1.0)
			var glow := clampf((0.40 + 0.60 * warm_band) * end_fade, 0.22, 1.0)
			var r := lerpf(0.02, 0.11, glow * glow)
			var g := lerpf(0.18, 0.56, glow)
			var b := lerpf(0.07, 0.20, glow)
			# Subtle dark bevel line along the bottom lip
			if rim_dist < 0.045:
				r *= 0.65; g *= 0.70; b *= 0.65
			img.set_pixel(x, y, Color(r, g, b, 1.0))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "RpgBankerEmeraldShade"
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.92, 1.0, 0.92)
	mat.roughness = 0.20
	mat.metallic = 0.0
	mat.metallic_specular = 0.36
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.82
	return mat


## Strips the GLB's backward cable-reel lamp heads on a runtime ArrayMesh duplicate (never modifying the GLB asset)
## and mounts authentic 3D Emeralite green glass half-cylinder banker's lamps over warm glowing bulbs.
static func _rebuild_library_banker_lamps(prop_node: Node3D, lamp_specs: Array) -> void:
	# Step 1: Trim old cable-reel lamp head triangles (Brass, BankerGlass, LampGlass above cut_y near each lamp cx)
	for mi_v in prop_node.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var src_mesh := mi.mesh as ArrayMesh
		if src_mesh == null:
			continue
		var new_mesh := ArrayMesh.new()
		var modified := false
		for s in range(src_mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			var rname := mat.resource_name if mat != null else ""
			var arrays := src_mesh.surface_get_arrays(s)
			var prim: Mesh.PrimitiveType = src_mesh.surface_get_primitive_type(s)
			var filter_this := rname.contains("Brass") or rname.contains("BankerGlass") or rname.contains("LampGlass")
			if not filter_this or prim != Mesh.PRIMITIVE_TRIANGLES or arrays.is_empty():
				new_mesh.add_surface_from_arrays(prim, arrays)
				if mat != null:
					new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, mat)
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var has_nrm: bool = arrays[Mesh.ARRAY_NORMAL] != null
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if has_nrm else PackedVector3Array()
			var has_uv: bool = arrays[Mesh.ARRAY_TEX_UV] != null
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if has_uv else PackedVector2Array()
			var has_idx: bool = arrays[Mesh.ARRAY_INDEX] != null
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if has_idx else PackedInt32Array()
			var tri_count := (indices.size() / 3) if has_idx else (verts.size() / 3)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var kept := 0
			for t in range(tri_count):
				var i0 := indices[t * 3] if has_idx else (t * 3)
				var i1 := indices[t * 3 + 1] if has_idx else (t * 3 + 1)
				var i2 := indices[t * 3 + 2] if has_idx else (t * 3 + 2)
				var v0 := verts[i0]
				var v1 := verts[i1]
				var v2 := verts[i2]
				var c := (v0 + v1 + v2) / 3.0
				var drop := false
				for sp_v in lamp_specs:
					var sp: Dictionary = sp_v as Dictionary
					var lcx := float(sp["cx"])
					var cut_y := float(sp["cut_y"])
					var cut_r := float(sp["cut_r"])
					if c.y >= cut_y and absf(c.x - lcx) <= cut_r:
						drop = true
						break
				if drop:
					modified = true
					continue
				for idx: int in [i0, i1, i2]:
					if has_nrm:
						st.set_normal(norms[idx])
					if has_uv:
						st.set_uv(uvs[idx])
					st.add_vertex(verts[idx])
				kept += 1
			if kept > 0:
				var surf_arrs := st.commit_to_arrays()
				new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arrs)
				if mat != null:
					new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, mat)
		if modified:
			mi.mesh = new_mesh
			for si in range(new_mesh.get_surface_count()):
				mi.set_surface_override_material(si, null)

	# Step 2: Mount full glowing emerald half-cylinder banker's lamps onto the intact brass pedestals
	var emerald_mat := _banker_emerald_shade_material()
	var liner_mat := StandardMaterial3D.new()
	liner_mat.resource_name = "RpgBankerWhiteLiner"
	liner_mat.albedo_color = Color(0.98, 0.93, 0.78)
	liner_mat.roughness = 0.35
	liner_mat.emission_enabled = true
	liner_mat.emission = Color(1.0, 0.88, 0.56)
	liner_mat.emission_energy_multiplier = 1.25

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.resource_name = "RpgBankerWarmBulb"
	bulb_mat.albedo_color = Color(1.0, 0.95, 0.80)
	bulb_mat.roughness = 0.15
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.90, 0.62)
	bulb_mat.emission_energy_multiplier = 2.2

	var brass_mat := StandardMaterial3D.new()
	brass_mat.resource_name = "RpgBankerAgedBrass"
	brass_mat.albedo_color = Color(0.56, 0.39, 0.14)
	brass_mat.metallic = 0.72
	brass_mat.roughness = 0.34
	brass_mat.metallic_specular = 0.45
	brass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for sp_v in lamp_specs:
		var sp: Dictionary = sp_v as Dictionary
		var lname := String(sp["name"])
		var cx := float(sp["cx"])
		var stem_y := float(sp["stem_y"])
		var stem_z := float(sp["stem_z"])
		var shade_y := float(sp["shade_y"])
		var shade_z := float(sp["shade_z"])
		var length := float(sp["length"])
		var rad := float(sp["radius"])
		var half_l := length * 0.5

		var lamp_root := Node3D.new()
		lamp_root.name = "RpgLibraryBankerLamp_" + lname
		lamp_root.set_meta("rpg_banker_lamp", true)
		prop_node.add_child(lamp_root)

		# Slender vertical stem + graceful forward brass swan neck to the shade yoke
		var stem_h := maxf(0.08, (shade_y - stem_y) + 0.01)
		_cyl(lamp_root, 0.013, stem_h, Vector3(cx, stem_y + stem_h * 0.5, stem_z), brass_mat, Vector3.ZERO, 10)
		var collar := CylinderMesh.new()
		collar.top_radius = 0.022
		collar.bottom_radius = 0.026
		collar.height = 0.032
		collar.radial_segments = 12
		_add(lamp_root, collar, brass_mat, Vector3(cx, stem_y + 0.016, stem_z))
		# Forward arm connecting stem top to shade pivot yoke
		var arm_len := absf(shade_z - stem_z) + 0.02
		_cyl(lamp_root, 0.010, arm_len, Vector3(cx, shade_y + 0.015, (stem_z + shade_z) * 0.5), brass_mat, Vector3(90.0, 0.0, 0.0), 8)
		# Delicate brass pull-chain hanging down in front of the stem
		_cyl(lamp_root, 0.0028, 0.11, Vector3(cx + 0.048, shade_y - 0.08, shade_z + 0.01), brass_mat, Vector3.ZERO, 6)
		var finial := SphereMesh.new()
		finial.radius = 0.009
		finial.height = 0.018
		_add(lamp_root, finial, brass_mat, Vector3(cx + 0.048, shade_y - 0.138, shade_z + 0.01))

		# Tilted shade head (angled 15° forward so the glowing green half-cylinder hood faces the camera & desk naturally)
		var head := Node3D.new()
		head.name = "ShadeHead"
		head.position = Vector3(cx, shade_y, shade_z)
		head.rotation_degrees = Vector3(15.0, 0.0, 0.0)
		lamp_root.add_child(head)

		# 1. Outer emerald cased-glass half-cylinder shade (arc -10 deg front-bottom over top to 190 deg back-bottom)
		var segs := 20
		var a_start := deg_to_rad(-10.0)
		var a_end := deg_to_rad(190.0)
		var outer_st := SurfaceTool.new()
		outer_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var inner_st := SurfaceTool.new()
		inner_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cap_st := SurfaceTool.new()
		cap_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var inner_r := rad - 0.008
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var a0 := lerpf(a_start, a_end, t0)
			var a1 := lerpf(a_start, a_end, t1)
			# Local frame: +Z is front toward camera, +Y is up, X is along the lamp cylinder axis
			var n0 := Vector3(0.0, sin(a0), cos(a0))
			var n1 := Vector3(0.0, sin(a1), cos(a1))
			var ol0 := Vector3(-half_l, n0.y * rad, n0.z * rad)
			var or0 := Vector3(half_l, n0.y * rad, n0.z * rad)
			var ol1 := Vector3(-half_l, n1.y * rad, n1.z * rad)
			var or1 := Vector3(half_l, n1.y * rad, n1.z * rad)

			# Outer curved green glass (Godot CW outward normal n0/n1)
			outer_st.set_normal(n0); outer_st.set_uv(Vector2(0.0, t0)); outer_st.add_vertex(ol0)
			outer_st.set_normal(n1); outer_st.set_uv(Vector2(0.0, t1)); outer_st.add_vertex(ol1)
			outer_st.set_normal(n1); outer_st.set_uv(Vector2(1.0, t1)); outer_st.add_vertex(or1)

			outer_st.set_normal(n0); outer_st.set_uv(Vector2(0.0, t0)); outer_st.add_vertex(ol0)
			outer_st.set_normal(n1); outer_st.set_uv(Vector2(1.0, t1)); outer_st.add_vertex(or1)
			outer_st.set_normal(n0); outer_st.set_uv(Vector2(1.0, t0)); outer_st.add_vertex(or0)

			# Inner warm white cased-glass liner (Godot CW inward normal -n0/-n1)
			var il0 := Vector3(-half_l + 0.004, n0.y * inner_r, n0.z * inner_r)
			var ir0 := Vector3(half_l - 0.004, n0.y * inner_r, n0.z * inner_r)
			var il1 := Vector3(-half_l + 0.004, n1.y * inner_r, n1.z * inner_r)
			var ir1 := Vector3(half_l - 0.004, n1.y * inner_r, n1.z * inner_r)

			inner_st.set_normal(-n0); inner_st.set_uv(Vector2(0.0, t0)); inner_st.add_vertex(il0)
			inner_st.set_normal(-n0); inner_st.set_uv(Vector2(1.0, t0)); inner_st.add_vertex(ir0)
			inner_st.set_normal(-n1); inner_st.set_uv(Vector2(1.0, t1)); inner_st.add_vertex(ir1)

			inner_st.set_normal(-n0); inner_st.set_uv(Vector2(0.0, t0)); inner_st.add_vertex(il0)
			inner_st.set_normal(-n1); inner_st.set_uv(Vector2(1.0, t1)); inner_st.add_vertex(ir1)
			inner_st.set_normal(-n1); inner_st.set_uv(Vector2(0.0, t1)); inner_st.add_vertex(il1)

			# Thin half-moon brass end caps matching ONLY the arched shade (Godot CW outward normals)
			var c_left := Vector3(-half_l - 0.002, 0.0, 0.0)
			var cl0 := Vector3(-half_l - 0.002, n0.y * (rad + 0.002), n0.z * (rad + 0.002))
			var cl1 := Vector3(-half_l - 0.002, n1.y * (rad + 0.002), n1.z * (rad + 0.002))
			cap_st.set_normal(Vector3(-1, 0, 0)); cap_st.add_vertex(c_left)
			cap_st.set_normal(Vector3(-1, 0, 0)); cap_st.add_vertex(cl0)
			cap_st.set_normal(Vector3(-1, 0, 0)); cap_st.add_vertex(cl1)

			var c_right := Vector3(half_l + 0.002, 0.0, 0.0)
			var cr0 := Vector3(half_l + 0.002, n0.y * (rad + 0.002), n0.z * (rad + 0.002))
			var cr1 := Vector3(half_l + 0.002, n1.y * (rad + 0.002), n1.z * (rad + 0.002))
			cap_st.set_normal(Vector3(1, 0, 0)); cap_st.add_vertex(c_right)
			cap_st.set_normal(Vector3(1, 0, 0)); cap_st.add_vertex(cr1)
			cap_st.set_normal(Vector3(1, 0, 0)); cap_st.add_vertex(cr0)

		var shade_mi := MeshInstance3D.new()
		shade_mi.name = "EmeraldShade"
		shade_mi.mesh = outer_st.commit()
		shade_mi.material_override = emerald_mat
		shade_mi.set_meta("rpg_banker_shade", true)
		head.add_child(shade_mi)

		var liner_mi := MeshInstance3D.new()
		liner_mi.name = "WhiteGlassLiner"
		liner_mi.mesh = inner_st.commit()
		liner_mi.material_override = liner_mat
		head.add_child(liner_mi)

		var caps_mi := MeshInstance3D.new()
		caps_mi.name = "BrassEndCaps"
		caps_mi.mesh = cap_st.commit()
		caps_mi.material_override = brass_mat
		head.add_child(caps_mi)

		# Small brass swivel knobs at the two ends of the shade + brass end-arms from stem
		for side: float in [-1.0, 1.0]:
			var knob := SphereMesh.new()
			knob.radius = 0.015
			knob.height = 0.030
			_add(head, knob, brass_mat, Vector3(side * (half_l + 0.012), 0.018, 0.0))

		# Warm frosted tubular showcase bulb nestled cleanly inside the half-cylinder shade
		var bulb := CapsuleMesh.new()
		bulb.radius = 0.018
		bulb.height = length * 0.58
		var bulb_mi := _add(head, bulb, bulb_mat, Vector3(0.0, 0.022, 0.0), Vector3(0.0, 0.0, 90.0))
		bulb_mi.name = "WarmBulb"


