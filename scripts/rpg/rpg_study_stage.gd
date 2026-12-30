class_name RpgStudyStage
extends RefCounted
## Fixed angled cameras, closer conversation shots, walkable floor bounds, solid furniture
## colliders, and interactive object definitions for Detective RPG rooms:
## - study (Scene 1: Professor's Study)
## - lounge (Scene 2: Faculty Lounge)
## - library (Scene 3: Orne Library)
## Camera selection comes strictly from the room and the person/object being focused, never line numbers.

## Fixed angled Study camera (kept as top-level constants for backward compatibility).
const CAM_POS := Vector3(8.95, 5.20, 5.55)
const CAM_LOOK_AT := Vector3(14.65, 0.25, -0.45)
const CAM_FOV := 42.5

## Eased Study dialogue cameras (kept as top-level constant for backward compatibility).
const DIALOGUE_CAMERAS: Dictionary = {
	"desk": {
		"pos": Vector3(10.25, 4.95, 4.75),
		"look_at": Vector3(16.15, 0.35, -0.80),
		"fov": 42.0,
	},
	"window": {
		"pos": Vector3(12.85, 4.85, 4.25),
		"look_at": Vector3(18.65, 0.45, -1.10),
		"fov": 42.0,
	},
	"trunk": {
		"pos": Vector3(17.15, 4.75, 4.05),
		"look_at": Vector3(23.00, 0.35, -0.60),
		"fov": 42.0,
	},
	"door": {
		"pos": Vector3(14.15, 2.55, 4.10),
		"look_at": Vector3(13.65, 1.08, -2.15),
		"fov": 38.0,
	},
	"gedney": {
		"pos": Vector3(14.15, 2.55, 4.10),
		"look_at": Vector3(13.65, 1.08, -2.15),
		"fov": 38.0,
	},
}

## Walkable floor footprint inside the Study.
const WALK_X_MIN := 11.40
const WALK_X_MAX := 20.65
const WALK_Z_MIN := -1.10
const WALK_Z_MAX := 1.15
const PLAYER_RADIUS := 0.38
const WALK_SPEED := 3.6

## Solid furniture footprints [x0, x1, z0, z1] in the Study.
const OBSTACLES: Array[Array] = [
	[12.20, 14.55, -2.50, -0.98], # Oak desk (drawer & letter)
	[14.50, 15.35, -2.90, -1.95], # Floor globe
	[17.45, 19.15, 2.82, 3.78],   # Foreground coffee table on right carpet
	[19.85, 20.60, 2.55, 3.22],   # Foreground book pile
	[19.90, 21.30, -2.90, -1.70], # Lake's strapped trunk
]

## Per-room stage definitions (Study, Faculty Lounge, Orne Library).
const ROOM_STAGES: Dictionary = {
	"study": {
		"spawn": Vector2(13.40, 0.35),
		"spawn_dir": 1,
		"ink": {"enabled": false},
		"explore_cam": {"pos": CAM_POS, "look_at": CAM_LOOK_AT, "fov": CAM_FOV},
		"talk_cams": {
			"desk": DIALOGUE_CAMERAS["desk"],
			"window": DIALOGUE_CAMERAS["window"],
			"trunk": DIALOGUE_CAMERAS["trunk"],
			"door": DIALOGUE_CAMERAS["door"],
			"gedney": DIALOGUE_CAMERAS["gedney"],
		},
		"walk_x_min": WALK_X_MIN,
		"walk_x_max": WALK_X_MAX,
		"walk_z_min": WALK_Z_MIN,
		"walk_z_max": WALK_Z_MAX,
		"obstacles": OBSTACLES,
		"npc_pos": {"gedney": Vector3(10.72, 0.0, -1.72)},
	},
	"lounge": {
		"spawn": Vector2(11.35, -0.25),
		"spawn_dir": -1,
		"ink": {
			"enabled": true,
			"outline_strength": 0.80,
			"chiaroscuro_steps": 0.22,
			"hatch_strength": 0.28,
			"contrast_boost": 0.10,
			"dither_strength": 0.010,
			"depth_fade_start": 8.4,
			"depth_fade_end": 15.2,
			"near_boost_start": 5.0,
			"near_boost_end": 10.8,
			"far_normal_cut": 0.72,
			"depth_threshold": 0.36,
			"normal_threshold": 0.62,
			"ink_width": 1.45,
		},
		"explore_cam": {
			"pos": Vector3(9.95, 3.68, 7.55),
			"look_at": Vector3(11.38, 1.14, 0.22),
			"fov": 32.2,
		},
		"talk_cams": {
			"mercer": {
				"pos": Vector3(13.15, 2.58, 4.15),
				"look_at": Vector3(12.25, 1.05, -2.10),
				"fov": 38.0,
			},
		},
		"walk_x_min": 8.20,
		"walk_x_max": 14.90,
		"walk_z_min": -0.95,
		"walk_z_max": 1.10,
		"obstacles": [
			[9.10, 12.90, -2.95, -1.90],  # Stone hearth & fender + satchel
			[7.95, 9.25, -2.35, -1.15],   # Mercer's leather wingback chair
			[6.45, 8.65, -2.95, -1.20],   # Chesterfield & coffee table
			[12.50, 13.85, -2.40, -1.20], # Right leather wingback chair
			[10.20, 12.10, 2.75, 3.85],   # Foreground coffee table on hearth rug
		],
		"npc_pos": {"mercer": Vector3(9.45, 0.0, -1.30)},
	},
	"library": {
		"spawn": Vector2(12.85, -0.25),
		"spawn_dir": -1,
		"ink": {"enabled": false},
		"explore_cam": {
			"pos": Vector3(7.45, 5.20, 4.95),
			"look_at": Vector3(13.35, 0.30, -0.75),
			"fov": 44.5,
		},
		"talk_cams": {
			"armitage": {
				"pos": Vector3(14.55, 2.68, 4.30),
				"look_at": Vector3(13.65, 1.08, -2.10),
				"fov": 38.0,
			},
		},
		"walk_x_min": 10.10,
		"walk_x_max": 16.50,
		"walk_z_min": -0.95,
		"walk_z_max": 0.75,
		"obstacles": [
			[7.20, 8.35, -2.25, -1.25],   # Armitage lectern
			[8.75, 10.35, -2.95, -1.35],  # Spiral staircase base
			[14.25, 17.55, -2.45, -1.05], # Long oak reading table
			[10.35, 11.35, -1.80, -0.85], # Armitage standing spot
		],
		"npc_pos": {"armitage": Vector3(10.85, 0.0, -1.32)},
	},
}

## The four interactive things in Scene 1, mapped to their matching S1-030 choices.
const STUDY_OBJECTS: Array[Dictionary] = [
	{
		"id": "desk_drawer",
		"choice_id": "S1-030",
		"once": "desk_drawer",
		"focus": "desk",
		"label": "Desk drawer",
		"world_pos": Vector3(14.15, 0.92, -1.35),
		"interact_pos": Vector2(14.20, -0.45),
		"near_radius": 2.35,
		"label_radius": 4.20,
	},
	{
		"id": "whitmore_letter",
		"choice_id": "S1-033",
		"once": "",
		"focus": "desk",
		"label": "Whitmore's letter",
		"world_pos": Vector3(12.65, 0.95, -1.48),
		"interact_pos": Vector2(12.55, -0.45),
		"near_radius": 2.35,
		"label_radius": 4.20,
	},
	{
		"id": "study_window",
		"choice_id": "S1-032",
		"once": "study_window",
		"focus": "window",
		"label": "Rain-streaked window",
		"world_pos": Vector3(16.00, 2.25, -2.85),
		"interact_pos": Vector2(16.00, -0.85),
		"near_radius": 2.45,
		"label_radius": 4.50,
	},
	{
		"id": "lakes_trunk",
		"choice_id": "S1-031",
		"once": "lakes_trunk",
		"focus": "trunk",
		"label": "Lake's trunk",
		"world_pos": Vector3(20.60, 0.95, -2.25),
		"interact_pos": Vector2(20.15, -0.80),
		"near_radius": 2.15,
		"label_radius": 4.80,
	},
]


static func _stage(room_id: String) -> Dictionary:
	if ROOM_STAGES.has(room_id):
		return ROOM_STAGES[room_id]
	return ROOM_STAGES["study"]


static func spawn_for_room(room_id: String) -> Vector2:
	return _stage(room_id)["spawn"] as Vector2


static func spawn_dir_for_room(room_id: String) -> int:
	return int(_stage(room_id).get("spawn_dir", 1))


static func room_ink_profile(room_id: String) -> Dictionary:
	return (_stage(room_id).get("ink", {"enabled": false}) as Dictionary)


static func npc_position(room_id: String, person_id: String) -> Vector3:
	var npcs: Dictionary = _stage(room_id).get("npc_pos", {})
	return npcs.get(person_id, Vector3.ZERO) as Vector3


## Returns the four corner points of the walkable floor for `room_id`.
static func walkable_corners(room_id: String = "study") -> Array[Vector2]:
	var st := _stage(room_id)
	var x0 := float(st["walk_x_min"])
	var x1 := float(st["walk_x_max"])
	var z0 := float(st["walk_z_min"])
	var z1 := float(st["walk_z_max"])
	return [
		Vector2(x0, z0),
		Vector2(x1, z0),
		Vector2(x0, z1),
		Vector2(x1, z1),
	]


## Looks up the camera focus key for a chosen Study object choice ID (or "" if none).
static func focus_for_choice_id(choice_id: String) -> String:
	for obj in STUDY_OBJECTS:
		if String(obj.get("choice_id", "")) == choice_id:
			return String(obj.get("focus", "desk"))
	return ""


static func has_camera_for(room_id: String, focus_key: String) -> bool:
	var talk_cams: Dictionary = _stage(room_id).get("talk_cams", {})
	return talk_cams.has(focus_key)


## Determines which camera framing to use strictly from the data's room and the
## person/object being spoken to (never from line numbers).
static func camera_focus_for_state(rpg: RpgState) -> String:
	if rpg == null or rpg.is_room_explore_active():
		return "explore"
	var room := rpg.room_id
	if room == "study":
		if rpg.conversation_partner == "gedney" or rpg.gedney_arrived:
			return "door"
		if has_camera_for(room, rpg.active_focus):
			return rpg.active_focus
		return "desk"
	if room == "lounge" and rpg.mercer_away:
		return "explore"
	if rpg.conversation_partner != "" and has_camera_for(room, rpg.conversation_partner):
		return rpg.conversation_partner
	if has_camera_for(room, rpg.active_focus):
		return rpg.active_focus
	return "explore"


## Returns {"pos": Vector3, "look_at": Vector3, "fov": float} for a given room and focus key.
static func camera_for_room_and_focus(room_id: String, focus_key: String) -> Dictionary:
	var st := _stage(room_id)
	var talk_cams: Dictionary = st.get("talk_cams", {})
	if talk_cams.has(focus_key):
		return talk_cams[focus_key]
	return st["explore_cam"]


## Backward-compatible single-argument lookup (Study room).
static func camera_for_focus(focus_key: String) -> Dictionary:
	return camera_for_room_and_focus("study", focus_key)


## Exact downward pitch angle of the fixed room camera in degrees (target: 30 to 35 deg).
static func camera_pitch_deg(room_id: String = "study") -> float:
	var cam: Dictionary = _stage(room_id)["explore_cam"]
	var d: Vector3 = (cam["look_at"] as Vector3) - (cam["pos"] as Vector3)
	var horiz := Vector2(d.x, d.z).length()
	return rad_to_deg(atan2(-d.y, maxf(0.001, horiz)))


## Ground-plane movement basis projected from the fixed camera for `room_id`.
static func camera_ground_basis(room_id: String = "study") -> Dictionary:
	var cam: Dictionary = _stage(room_id)["explore_cam"]
	var fwd3: Vector3 = ((cam["look_at"] as Vector3) - (cam["pos"] as Vector3)).normalized()
	var fwd := Vector2(fwd3.x, fwd3.z).normalized()
	var right := Vector2(-fwd.y, fwd.x).normalized()
	return {"right": right, "forward": fwd}


## Moves (x, z) by (dx, dz), resolves all solid furniture AABB collisions smoothly,
## and clamps inside the room's walkable floor bounds.
static func resolve_walk_position(pos: Vector2, delta_move: Vector2, npc_present: bool = false, room_id: String = "study") -> Vector2:
	var st := _stage(room_id)
	var x_min := float(st["walk_x_min"])
	var x_max := float(st["walk_x_max"])
	var z_min := float(st["walk_z_min"])
	var z_max := float(st["walk_z_max"])
	var p := Vector2(
		clampf(pos.x + delta_move.x, x_min, x_max),
		clampf(pos.y + delta_move.y, z_min, z_max)
	)
	var boxes: Array = (st["obstacles"] as Array).duplicate()
	if room_id == "study" and npc_present:
		boxes.append([10.25, 11.20, -2.15, -1.15])
	elif room_id == "lounge" and npc_present:
		boxes.append([8.95, 9.95, -1.80, -0.80])

	for _pass in range(2):
		for b in boxes:
			var x0 := float(b[0]) - PLAYER_RADIUS
			var x1 := float(b[1]) + PLAYER_RADIUS
			var z0 := float(b[2]) - PLAYER_RADIUS
			var z1 := float(b[3]) + PLAYER_RADIUS
			if p.x > x0 and p.x < x1 and p.y > z0 and p.y < z1:
				var best_pt := p
				var best_cost := INF
				var candidates := [
					Vector2(x0, p.y),
					Vector2(x1, p.y),
					Vector2(p.x, z0),
					Vector2(p.x, z1),
				]
				for cand in candidates:
					var c: Vector2 = cand
					if c.x >= x_min and c.x <= x_max and c.y >= z_min and c.y <= z_max:
						var cost := p.distance_to(c)
						if cost < best_cost:
							best_cost = cost
							best_pt = c
				p = best_pt
		p.x = clampf(p.x, x_min, x_max)
		p.y = clampf(p.y, z_min, z_max)
	return p


## Returns true if the given floor point lies inside any solid furniture obstacle in `room_id`.
static func is_inside_obstacle(pos: Vector2, room_id: String = "study") -> bool:
	var st := _stage(room_id)
	for b in (st["obstacles"] as Array):
		if pos.x > float(b[0]) - PLAYER_RADIUS + 0.02 and pos.x < float(b[1]) + PLAYER_RADIUS - 0.02 \
				and pos.y > float(b[2]) - PLAYER_RADIUS + 0.02 and pos.y < float(b[3]) + PLAYER_RADIUS - 0.02:
			return true
	return false


## Returns the nearest usable Study object within near_radius of Dyer (or {} if none).
static func nearest_usable_object(player_pos: Vector2, rpg: RpgState) -> Dictionary:
	if rpg == null or not rpg.is_room_explore_active():
		return {}
	var best: Dictionary = {}
	var best_d := INF
	for obj in STUDY_OBJECTS:
		var cid := String(obj["choice_id"])
		if not rpg.is_choice_available(cid):
			continue
		var ipos: Vector2 = obj["interact_pos"]
		var d := player_pos.distance_to(ipos)
		if d <= float(obj["near_radius"]) and d < best_d:
			best_d = d
			best = obj
	return best


## Returns all available Study objects close enough to show their floating world label.
static func visible_labeled_objects(player_pos: Vector2, rpg: RpgState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rpg == null or not rpg.is_room_explore_active():
		return out
	for obj in STUDY_OBJECTS:
		var cid := String(obj["choice_id"])
		if not rpg.is_choice_available(cid):
			continue
		var ipos: Vector2 = obj["interact_pos"]
		if player_pos.distance_to(ipos) <= float(obj["label_radius"]):
			out.append(obj)
	return out
