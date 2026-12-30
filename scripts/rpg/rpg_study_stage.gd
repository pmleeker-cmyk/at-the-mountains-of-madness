class_name RpgStudyStage
extends RefCounted
## Fixed angled camera, walkable floor bounds, solid furniture colliders, and
## interactive study object definitions for Detective RPG Scene 1 (Professor's Study).

## Fixed angled camera: set to the left-front looking down ~32 degrees across the study.
## Keeps the hallway doorway (Gedney), oak desk, rain-streaked window, and Lake's trunk
## in view while leaving Dyer and Gedney clear on the left half when dialogue opens.
const CAM_POS := Vector3(9.55, 5.15, 5.25)
const CAM_LOOK_AT := Vector3(15.05, 0.35, -0.35)
const CAM_FOV := 44.0

## Deepened walkable floor footprint inside the Study.
const WALK_X_MIN := 9.85
const WALK_X_MAX := 21.45
const WALK_Z_MIN := -1.10
const WALK_Z_MAX := 3.75
const PLAYER_RADIUS := 0.38
const WALK_SPEED := 3.6

## Solid furniture footprints [x0, x1, z0, z1] that Dyer cannot walk through.
## Tall furniture sits behind z <= -1.05; low foreground pieces are blocked cleanly too.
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
		"label": "Rain-streaked window",
		"world_pos": Vector3(16.00, 2.25, -2.85),
		"interact_pos": Vector2(16.00, -0.85),
		"near_radius": 2.55,
		"label_radius": 4.50,
	},
	{
		"id": "lakes_trunk",
		"choice_id": "S1-031",
		"once": "lakes_trunk",
		"label": "Lake's trunk",
		"world_pos": Vector3(20.60, 0.95, -2.25),
		"interact_pos": Vector2(20.25, -0.85),
		"near_radius": 2.65,
		"label_radius": 4.80,
	},
]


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
