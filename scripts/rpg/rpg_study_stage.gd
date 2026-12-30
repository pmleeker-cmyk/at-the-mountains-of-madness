class_name RpgStudyStage
extends RefCounted
## Fixed angled camera, walkable floor bounds, solid furniture colliders, and
## interactive study object definitions for Detective RPG Scene 1 (Professor's Study).

## Fixed angled camera: set to the left-front looking down ~30.5 degrees across the study.
## Keeps the hallway doorway, oak desk, rain-streaked window, and trunk in view while
## ensuring Dyer's full body stays inside the frame and above the control strip everywhere he can stand.
const CAM_POS := Vector3(8.95, 5.20, 5.55)
const CAM_LOOK_AT := Vector3(14.65, 0.25, -0.45)
const CAM_FOV := 42.5

## Eased dialogue cameras for each interaction subject so both Dyer and the thing he is
## using (or speaking with) remain clearly visible on the left side of the dialogue panel.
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
}

## Walkable floor footprint inside the Study: deep enough for X/Z movement while keeping
## Dyer's feet and head strictly inside the 1280x720 picture and above the bottom-left control strip.
const WALK_X_MIN := 11.40
const WALK_X_MAX := 20.65
const WALK_Z_MIN := -1.10
const WALK_Z_MAX := 1.15
const PLAYER_RADIUS := 0.38
const WALK_SPEED := 3.6

## Solid furniture footprints [x0, x1, z0, z1] that Dyer cannot walk through.
## Tall furniture sits behind z <= -1.05; low foreground pieces sit outside WALK_Z_MAX.
const OBSTACLES: Array[Array] = [
	[12.20, 14.55, -2.50, -0.98], # Oak desk (drawer & letter)
	[14.50, 15.35, -2.90, -1.95], # Floor globe
	[17.45, 19.15, 2.82, 3.78],   # Foreground coffee table on right carpet
	[19.85, 20.60, 2.55, 3.22],   # Foreground book pile
	[19.90, 21.30, -2.90, -1.70], # Lake's strapped trunk
]

## The four interactive things in Scene 1, mapped to their matching S1-030 choices.
## world_pos is where the floating label anchors (with a vertical leader line);
## interact_pos is the nearby floor point used for proximity checks and bot navigation.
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


## Returns the four corner points of the walkable Study floor.
static func walkable_corners() -> Array[Vector2]:
	return [
		Vector2(WALK_X_MIN, WALK_Z_MIN),
		Vector2(WALK_X_MAX, WALK_Z_MIN),
		Vector2(WALK_X_MIN, WALK_Z_MAX),
		Vector2(WALK_X_MAX, WALK_Z_MAX),
	]


## Looks up the camera focus key for a chosen Study object choice ID (or "" if none).
static func focus_for_choice_id(choice_id: String) -> String:
	for obj in STUDY_OBJECTS:
		if String(obj.get("choice_id", "")) == choice_id:
			return String(obj.get("focus", "desk"))
	return ""


## Determines which camera framing to use for the current RPG state based on the
## active object focus stored in RpgState (never by parsing line numbers).
static func camera_focus_for_state(rpg: RpgState) -> String:
	if rpg == null or rpg.is_room_explore_active():
		return "explore"
	if rpg.gedney_arrived:
		return "door"
	if DIALOGUE_CAMERAS.has(rpg.active_focus):
		return rpg.active_focus
	return "desk"


## Returns {"pos": Vector3, "look_at": Vector3, "fov": float} for a given focus key.
static func camera_for_focus(focus_key: String) -> Dictionary:
	if DIALOGUE_CAMERAS.has(focus_key):
		return DIALOGUE_CAMERAS[focus_key]
	return {"pos": CAM_POS, "look_at": CAM_LOOK_AT, "fov": CAM_FOV}


## Exact downward pitch angle of the fixed camera in degrees (target: 30 to 35 deg).
static func camera_pitch_deg() -> float:
	var d := CAM_LOOK_AT - CAM_POS
	var horiz := Vector2(d.x, d.z).length()
	return rad_to_deg(atan2(-d.y, maxf(0.001, horiz)))


## Ground-plane movement basis projected from the fixed camera so Left/Right moves
## horizontally across the screen and Up/Down walks away from / toward the camera.
static func camera_ground_basis() -> Dictionary:
	var fwd3 := (CAM_LOOK_AT - CAM_POS).normalized()
	var fwd := Vector2(fwd3.x, fwd3.z).normalized()
	# Right-hand perpendicular on the XZ floor (y is +Z, x is +X): rotating fwd by +90 deg gives +right.
	var right := Vector2(-fwd.y, fwd.x).normalized()
	return {"right": right, "forward": fwd}


## Moves (x, z) by (dx, dz), resolves all furniture AABB collisions smoothly, and
## clamps inside the deepened Study floor.
static func resolve_walk_position(pos: Vector2, delta_move: Vector2, gedney_present: bool = false) -> Vector2:
	var p := Vector2(
		clampf(pos.x + delta_move.x, WALK_X_MIN, WALK_X_MAX),
		clampf(pos.y + delta_move.y, WALK_Z_MIN, WALK_Z_MAX)
	)
	var boxes: Array[Array] = OBSTACLES.duplicate()
	if gedney_present:
		boxes.append([10.25, 11.20, -2.15, -1.15])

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
					if c.x >= WALK_X_MIN and c.x <= WALK_X_MAX and c.y >= WALK_Z_MIN and c.y <= WALK_Z_MAX:
						var cost := p.distance_to(c)
						if cost < best_cost:
							best_cost = cost
							best_pt = c
				p = best_pt
		p.x = clampf(p.x, WALK_X_MIN, WALK_X_MAX)
		p.y = clampf(p.y, WALK_Z_MIN, WALK_Z_MAX)
	return p


## Returns true if the given floor point lies inside any solid furniture obstacle.
static func is_inside_obstacle(pos: Vector2) -> bool:
	for b in OBSTACLES:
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
