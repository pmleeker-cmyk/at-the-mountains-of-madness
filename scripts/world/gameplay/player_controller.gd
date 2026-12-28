class_name PlayerController
extends RefCounted
## Dyer's movement: running, jumping, sliding, dashing, ice-pick mantling,
## dropping through catwalks, and aiming thrown flares and charges.
##
## One of the gameplay parts owned by MainGame (scripts/world/main_game.gd).

var game: MainGame

var actors: Actors3D:
	get:
		return game.actors

var hud: HudUI:
	get:
		return game.hud

# Movement feel
const CAMPUS_WALK_SPEED := 3.9 # an unhurried walk between rooms
const CAMPUS_STROLL_SPEED := 2.1 # with sneak held: a slow browse along the shelves
const COYOTE_TIME := 0.13 # seconds a jump still works after stepping off a ledge
const JUMP_BUFFER_TIME := 0.15 # seconds a jump pressed early is remembered before landing
const TURN_ACCEL_GROUND := 62.0
const TURN_ACCEL_AIR := 30.0
const APEX_HANG_SPEED := 1.6
const APEX_HANG_GRAVITY := 0.70
const FALL_GRAVITY := 1.12
const PLAYER_HEAD_HEIGHT := 1.75 # matches Dyer's capsule height in actors_3d.gd

var _step_timer: float = 0.0
var _reach_tip_shown: bool = false # one-time "too high" note, per session
var _mantle_block_timer: float = 0.0
var _dash_speed: float = 15.2


func _init(main_game: MainGame) -> void:
	game = main_game


func _any_joy_button_pressed(btn: JoyButton) -> bool:
	for pad_id in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad_id, btn):
			return true
	return false


func _first_joy_axis(axis: JoyAxis, deadzone: float = 0.0) -> float:
	for pad_id in Input.get_connected_joypads():
		var val := Input.get_joy_axis(pad_id, axis)
		if absf(val) >= deadzone:
			return val
	return 0.0


func reset() -> void:
	# Called whenever a run is built, resumed or restarted.
	_step_timer = 0.0
	_reach_tip_shown = false
	_mantle_block_timer = 0.0
	_dash_speed = 15.2


func update_movement(dt: float, in_ruins: bool, is_sea: bool) -> bool:
	# Runs, jumps, mantles and collides Dyer for one frame. Returns true while he is moving on foot.
	if _mantle_block_timer > 0.0:
		_mantle_block_timer = maxf(0.0, _mantle_block_timer - dt)
	GameState.current_surface = detect_surface_material(in_ruins, is_sea)

	var prev_x := GameState.player_x
	var move_dir := Input.get_axis("move_left", "move_right")
	var move_z := get_campus_depth_input() if GameState.chapter == 0 else get_expedition_depth_input()
	var was_in_tunnel := _is_inside_low_tunnel(prev_x, GameState.player_y)
	if GameState.chapter == 0:
		# In Chapter 0, S / Down walks forward in 3D depth; Shift / Left-Stick click toggles slow browse stroll.
		GameState.sneaking = Input.is_physical_key_pressed(KEY_SHIFT) or _any_joy_button_pressed(JOY_BUTTON_LEFT_STICK)
	else:
		GameState.sneaking = Input.is_action_pressed("sneak") or was_in_tunnel
	var puff_col := Color(0.66, 0.78, 0.86) if not in_ruins else Color(0.24, 0.27, 0.30)

	# Active Ice-Pick Ledge Mantling climb interpolation
	if GameState.mantle_timer > 0.0:
		GameState.mantle_timer = maxf(0.0, GameState.mantle_timer - dt)
		var prog := 1.0 - (GameState.mantle_timer / maxf(0.05, GameState.mantle_dur))
		var y_t := clampf(prog / 0.72, 0.0, 1.0)
		y_t = 1.0 - pow(1.0 - y_t, 2.0)
		var x_t := 1.0 - pow(1.0 - clampf(prog, 0.0, 1.0), 2.2)
		GameState.player_y = lerpf(GameState.mantle_start_y, GameState.mantle_target_y, y_t)
		GameState.player_x = lerpf(GameState.mantle_start_x, GameState.mantle_target_x, x_t)
		GameState.player_vx = 0.0
		GameState.player_vy = 0.0
		if GameState.mantle_timer <= 0.0:
			GameState.player_x = GameState.mantle_target_x
			GameState.player_y = GameState.mantle_target_y
			GameState.player_grounded = true
			GameState.air_dash_used = false
			GameState.land_squash = 0.14
			GameState.current_surface = detect_surface_material(in_ruins, is_sea)
			AudioEngine.play_surface_footstep(GameState.current_surface, true)
			if _is_snow_surface(in_ruins):
				actors.spawn_snow_footprint(GameState.player_x, GameState.player_y, GameState.player_dir)
	else:
		# Aimed Flare / Blasting Charge trajectory steering (Mouse, Keyboard W/A/S/D, or Twin-Stick Right Analog)
		if GameState.aim_active:
			GameState.aim_hold_time += dt
			var rs_vec := Vector2.ZERO
			for pad_id in Input.get_connected_joypads():
				var rv := Vector2(Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y))
				if rv.length() > 0.24:
					rs_vec = rv
					break
			if rs_vec.length() > 0.24:
				GameState.aim_vx = clampf(rs_vec.x * 15.0, -15.5, 15.5)
				GameState.aim_vy = clampf(-rs_vec.y * 12.2 + 3.6, -2.5, 14.2)
				if absf(GameState.aim_vx) > 0.35:
					GameState.player_dir = 1 if GameState.aim_vx >= 0.0 else -1
			else:
				var steer_y := (1.0 if Input.is_action_pressed("jump") else 0.0) - (1.0 if Input.is_action_pressed("sneak") else 0.0)
				if absf(move_dir) > 0.08:
					GameState.aim_vx = clampf(GameState.aim_vx + move_dir * 16.5 * dt, -15.5, 15.5)
					if absf(GameState.aim_vx) > 0.35:
						GameState.player_dir = 1 if GameState.aim_vx >= 0.0 else -1
				if absf(steer_y) > 0.08:
					GameState.aim_vy = clampf(GameState.aim_vy + steer_y * 13.5 * dt, -2.5, 14.2)

		# Coyote time & buffered jump execution
		if GameState.player_grounded:
			GameState.coyote_timer = COYOTE_TIME
		else:
			GameState.coyote_timer = maxf(0.0, GameState.coyote_timer - dt)
		if GameState.jump_buffer > 0.0 and not GameState.in_low_tunnel and not GameState.aim_active:
			_try_consume_jump()

		# Horizontal momentum, snow/stone/tar traction, dash, and athletic crouch-slide
		if GameState.dash_timer > 0.0:
			GameState.dash_timer = maxf(0.0, GameState.dash_timer - dt)
			GameState.player_vx = float(GameState.dash_dir) * _dash_speed
			if randf() < dt * 24.0:
				_spawn_move_debris(GameState.player_x - float(GameState.dash_dir) * 0.35, GameState.player_y + 0.12, puff_col, 1)
		elif GameState.slide_timer > 0.0:
			GameState.slide_timer = maxf(0.0, GameState.slide_timer - dt)
			var slide_drag := 13.5 if not in_ruins else 17.0
			GameState.player_vx = move_toward(GameState.player_vx, float(GameState.player_dir) * 2.2, slide_drag * dt)
			if randf() < dt * 22.0:
				_spawn_move_debris(GameState.player_x - float(GameState.player_dir) * 0.25, GameState.player_y + 0.08, puff_col, 1)
		elif GameState.aim_active and GameState.player_grounded:
			GameState.player_vx = move_toward(GameState.player_vx, 0.0, 16.0 * dt)
		else:
			# On campus the Professor strolls freely in X and Z; on expedition he runs in 2.5D
			var campus := GameState.chapter == 0
			var max_spd := 3.0 if GameState.sneaking else (7.6 if GameState.escape_active else 6.8)
			if campus:
				max_spd = CAMPUS_STROLL_SPEED if GameState.sneaking else CAMPUS_WALK_SPEED
			if GameState.current_surface == "tar":
				max_spd *= 0.74
			if GameState.chapter == 5 and game.innsmouth != null and game.innsmouth.is_flooding_ground(GameState.player_y):
				max_spd *= 0.72
			var can_depth := campus or (GameState.player_grounded and GameState.player_y < 0.25 and not was_in_tunnel)
			var inp_vec := Vector2(move_dir if absf(move_dir) > 0.12 else 0.0, move_z if (can_depth and absf(move_z) > 0.12) else 0.0)
			if inp_vec.length() > 1.0:
				inp_vec = inp_vec.normalized()
			var target_vx := inp_vec.x * max_spd if campus else (signf(move_dir) * max_spd if absf(move_dir) > 0.12 else 0.0)
			var target_vz := inp_vec.y * (max_spd if campus else (max_spd * 0.72)) if can_depth else 0.0
			var reversing := false
			if absf(move_dir) > 0.12:
				var desired_dir := 1 if move_dir > 0.0 else -1
				reversing = float(desired_dir) * GameState.player_vx < -0.3
				if not campus and GameState.player_grounded and desired_dir * GameState.player_vx < -2.4:
					GameState.turn_skid = 0.15
					_spawn_move_debris(GameState.player_x, GameState.player_y + 0.08, puff_col, 2)
				GameState.player_dir = desired_dir
			var accel := (36.0 if GameState.player_grounded else 22.0)
			var decel := ((28.0 if not in_ruins else 38.0) if GameState.player_grounded else 10.0)
			if campus:
				accel = 13.0
				decel = 17.0
			elif reversing:
				# Turn-around: plant and push off hard, so a reversal never feels like skating
				accel = TURN_ACCEL_GROUND if GameState.player_grounded else TURN_ACCEL_AIR
			var rate := accel if absf(target_vx) > 0.05 else decel
			GameState.player_vx = move_toward(GameState.player_vx, target_vx, rate * dt)
			if can_depth:
				var rate_z := (accel if campus else 24.0) if absf(target_vz) > 0.05 else (decel if campus else 26.0)
				GameState.player_vz = move_toward(GameState.player_vz, target_vz, rate_z * dt)
			else:
				GameState.player_vz = 0.0

		# wind_push_vx: a Flying Polyp's whirlwind dragging him, on top of his own movement
		GameState.player_x = clampf(GameState.player_x + (GameState.player_vx + GameState.wind_push_vx) * dt, 1.5, GameState.world_len - 1.5)
		if GameState.chapter == 0:
			GameState.player_z = clampf(GameState.player_z + GameState.player_vz * dt, GameState.CAMPUS_Z_MIN, GameState.CAMPUS_Z_MAX)
		elif GameState.player_grounded and GameState.player_y < 0.25 and not was_in_tunnel:
			GameState.player_z = clampf(GameState.player_z + GameState.player_vz * dt, GameState.EXPEDITION_Z_MIN, GameState.EXPEDITION_Z_MAX)
		else:
			GameState.player_z = move_toward(GameState.player_z, 0.0, 5.5 * dt)
			GameState.player_vz = 0.0

		# Low crawl/slide arch lintel collision (blocks upright walking; auto-ducks smoothly when sprinting + crouching)
		for tun in GameState.low_tunnels:
			var tx0: float = float(tun["x0"])
			var tx1: float = float(tun["x1"])
			var clr: float = float(tun.get("clearance", 1.15))
			if GameState.player_y < clr - 0.10 and not GameState.sneaking and GameState.slide_timer <= 0.0 and not was_in_tunnel:
				if GameState.dash_timer > 0.0 and ((prev_x <= tx0 - 0.18 and GameState.player_x > tx0 - 0.22) or (prev_x >= tx1 + 0.18 and GameState.player_x < tx1 + 0.22)):
					# Dashing straight into a low arch converts into a clean low slide underneath!
					GameState.dash_timer = 0.0
					GameState.slide_timer = 0.34
					GameState.sneaking = true
				elif prev_x <= tx0 - 0.18 and GameState.player_x > tx0 - 0.22:
					GameState.player_x = tx0 - 0.22
					GameState.player_vx = minf(0.0, GameState.player_vx)
				elif prev_x >= tx1 + 0.18 and GameState.player_x < tx1 + 0.22:
					GameState.player_x = tx1 + 0.22
					GameState.player_vx = maxf(0.0, GameState.player_vx)

		# Check if Dyer walked off an elevated one-way platform edge
		if GameState.player_grounded and GameState.player_y > 0.02:
			var sup := _find_supporting_platform(GameState.player_x, GameState.player_y)
			if sup.is_empty():
				GameState.player_grounded = false
				GameState.active_platform_id = ""
			else:
				GameState.active_platform_id = String(sup.get("id", ""))

		# Vertical gravity, one-way elevated platform landing, Ice-Pick ledge mantling & crisp touchdown
		var was_grounded := GameState.player_grounded
		if not GameState.player_grounded or GameState.player_vy > 0.0:
			var prev_y := GameState.player_y
			var grav := 10.0 if GameState.dash_timer > 0.0 else 24.5
			if GameState.dash_timer <= 0.0:
				if absf(GameState.player_vy) < APEX_HANG_SPEED:
					# a breath of hang at the top of the jump makes landings easier to place
					grav *= APEX_HANG_GRAVITY
				elif GameState.player_vy < 0.0:
					grav *= FALL_GRAVITY
			GameState.player_vy -= grav * dt
			GameState.player_y += GameState.player_vy * dt

			if GameState.drop_through_timer > 0.0 and GameState.player_y < GameState.drop_through_from_y - 0.42:
				GameState.drop_through_timer = 0.0

			# Underside ceiling collision when jumping beneath a solid overhead deck without the ice pick
			if GameState.player_vy > 0.0 and not GameState.has_pickaxe and GameState.drop_through_timer <= 0.0:
				var hit_plat := _find_overhead_ceiling(GameState.player_x, prev_y, GameState.player_y)
				if not hit_plat.is_empty():
					var ceil_y := maxf(0.0, _platform_bottom(hit_plat) - PLAYER_HEAD_HEIGHT)
					GameState.player_y = ceil_y
					GameState.player_vy = 0.0
					var bonk_surface := "ice" if String(hit_plat.get("kind", "")) == "ice_shelf" else "catwalk"
					AudioEngine.play_surface_footstep(bonk_surface, false)
					_spawn_move_debris(GameState.player_x, _platform_bottom(hit_plat), puff_col, 3)
					_show_overhead_reach_tip(hit_plat)

			# One-way elevated platform top-surface landing
			if GameState.player_vy <= 0.0:
				var best_plat := {}
				var best_py := -999.0
				for plat in GameState.platforms:
					if not is_platform_solid(plat):
						continue
					var py: float = float(plat["y"])
					if GameState.drop_through_timer > 0.0 and absf(py - GameState.drop_through_from_y) < 0.22:
						continue
					if GameState.player_x >= float(plat["x0"]) - 0.22 and GameState.player_x <= float(plat["x1"]) + 0.22:
						if prev_y >= py - 0.12 and GameState.player_y <= py and py > best_py:
							best_py = py
							best_plat = plat
				if not best_plat.is_empty():
					var p_impact := absf(GameState.player_vy)
					GameState.player_y = best_py
					GameState.player_vy = 0.0
					GameState.player_grounded = true
					GameState.active_platform_id = String(best_plat.get("id", ""))
					GameState.air_dash_used = false
					if not was_grounded:
						GameState.land_squash = 0.16
						GameState.current_surface = detect_surface_material(in_ruins, is_sea)
						AudioEngine.play_surface_footstep(GameState.current_surface, GameState.sneaking)
						_spawn_move_debris(GameState.player_x, GameState.player_y + 0.08, puff_col, 3)
						if _is_snow_surface(in_ruins):
							actors.spawn_snow_footprint(GameState.player_x, GameState.player_y, GameState.player_dir)
						if p_impact > 6.8 and in_ruins and not GameState.sneaking:
							GameState.emit_echo(GameState.player_x, 3.8, 4.2)

			# Ice-Pick Ledge Mantling check near upper platform lips
			if not GameState.player_grounded and GameState.has_pickaxe and GameState.drop_through_timer <= 0.0:
				try_ledge_mantle(move_dir)
			elif not GameState.player_grounded and not GameState.has_pickaxe and not _reach_tip_shown \
					and prev_y < GameState.player_y:
				var overhead := _find_deck_overhead()
				if not overhead.is_empty():
					# Without the pick a deck overhead is out of reach: say so once.
					_show_overhead_reach_tip(overhead)

			# Main ground floor touchdown
			if not GameState.player_grounded and GameState.mantle_timer <= 0.0 and GameState.player_y <= 0.0:
				var impact := absf(GameState.player_vy)
				GameState.player_y = 0.0
				GameState.player_vy = 0.0
				GameState.player_grounded = true
				GameState.active_platform_id = ""
				GameState.air_dash_used = false
				if not was_grounded:
					GameState.land_squash = 0.18
					GameState.current_surface = detect_surface_material(in_ruins, is_sea)
					AudioEngine.play_surface_footstep(GameState.current_surface, GameState.sneaking)
					_spawn_move_debris(GameState.player_x, 0.08, puff_col, 4)
					if _is_snow_surface(in_ruins):
						actors.spawn_snow_footprint(GameState.player_x, 0.0, GameState.player_dir)
					if impact > 6.5 and in_ruins and not GameState.sneaking:
						GameState.emit_echo(GameState.player_x, 4.0, 4.2)

	GameState.in_low_tunnel = _is_inside_low_tunnel(GameState.player_x, GameState.player_y)
	if GameState.in_low_tunnel:
		GameState.sneaking = true

	GameState.current_surface = detect_surface_material(in_ruins, is_sea)
	var move_spd := Vector2(GameState.player_vx, GameState.player_vz).length() if GameState.chapter == 0 else absf(GameState.player_vx)
	var moving := move_spd > 0.45 and GameState.mantle_timer <= 0.0
	if moving and GameState.player_grounded and GameState.slide_timer <= 0.0 and GameState.dash_timer <= 0.0:
		_step_timer -= dt
		if _step_timer <= 0.0:
			_step_timer = 0.56 if GameState.sneaking else clampf(2.0 / maxf(move_spd, 2.5), 0.24, 0.44)
			if GameState.chapter == 0:
				_step_timer = 0.62 if GameState.sneaking else 0.50
			AudioEngine.play_surface_footstep(GameState.current_surface, GameState.sneaking)
			if _is_snow_surface(in_ruins):
				actors.spawn_snow_footprint(GameState.player_x, GameState.player_y, GameState.player_dir)
			if GameState.current_surface == "tar":
				GameState.emit_echo(GameState.player_x, 2.2 if GameState.sneaking else 3.4, 3.6)
			elif (not GameState.sneaking and in_ruins) or GameState.chapter in [5, 8]:
				var step_echo := 2.45 if GameState.current_surface == "catwalk" else (1.4 if GameState.sneaking else 1.8)
				GameState.emit_echo(GameState.player_x, step_echo, 3.5 if GameState.current_surface == "catwalk" else 3.2)

	# Glacial ice wall & closed basalt bulkhead player collision (ground floor level; elevated catwalks vault above!)
	if GameState.player_y < 1.95:
		for iw in GameState.ice_walls:
			var wx: float = float(iw["x"])
			if prev_x < wx - 0.85 and GameState.player_x > wx - 0.95:
				GameState.player_x = wx - 0.95
				GameState.player_vx = minf(0.0, GameState.player_vx)
			if prev_x > wx + 0.85 and GameState.player_x < wx + 0.95:
				GameState.player_x = wx + 0.95
				GameState.player_vx = maxf(0.0, GameState.player_vx)
	if GameState.player_y < 2.05:
		for bh in GameState.bulkheads:
			if bool(bh["closed"]) and not bool(bh["broken"]):
				var bx: float = float(bh["x"])
				if prev_x < bx - 0.75 and GameState.player_x > bx - 0.85:
					GameState.player_x = bx - 0.85
					GameState.player_vx = minf(0.0, GameState.player_vx)
				if prev_x > bx + 0.75 and GameState.player_x < bx + 0.85:
					GameState.player_x = bx + 0.85
					GameState.player_vx = maxf(0.0, GameState.player_vx)

	# Alcove stealth check (crouching inside a hiding alcove automatically hoods the carbide headlamp!)
	var near_alcove: Dictionary = {}
	if GameState.player_y < 0.35:
		for a in GameState.alcoves:
			if absf(GameState.player_x - float(a["x"])) < 1.75:
				near_alcove = a
				break
	# 2.5D Depth Cover: stepping into deep background shadow (z <= -0.72) or foreground cover (z >= 0.72)
	GameState.depth_cover_active = (GameState.chapter != 0 and GameState.player_grounded and GameState.player_y < 0.25 and absf(GameState.player_z) >= 0.72)
	var deep_lane_stealth := GameState.depth_cover_active and absf(GameState.player_z) >= 0.85
	var in_alcove_crouch := (not near_alcove.is_empty()) and (GameState.sneaking or GameState.slide_timer > 0.0) and GameState.player_grounded and (not GameState.escape_active)
	GameState.hidden = (in_alcove_crouch or (deep_lane_stealth and (GameState.sneaking or GameState.slide_timer > 0.0) and GameState.player_grounded and (not GameState.escape_active)))
	GameState.lamp_hooded = in_alcove_crouch and GameState.lamp_on and GameState.battery > 0.0
	GameState.hidden_full = GameState.hidden and (GameState.lamp_hooded or (not GameState.lamp_on) or GameState.battery <= 0.0)
	if GameState.hidden_full or GameState.in_low_tunnel:
		GameState.echo = maxf(0.0, GameState.echo - 8.5 * dt)
	return moving


func _action_non_shift_key_pressed(action: String) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var kev := ev as InputEventKey
			var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
			if kc != KEY_NONE and kc != KEY_SHIFT and Input.is_physical_key_pressed(kc):
				return true
	return false


func get_campus_depth_input() -> float:
	var z_in := 0.0
	if Input.is_action_pressed("depth_up") or _action_non_shift_key_pressed("jump"):
		z_in -= 1.0
	if Input.is_action_pressed("depth_down") or _action_non_shift_key_pressed("sneak"):
		z_in += 1.0
	var joy_y := _first_joy_axis(JOY_AXIS_LEFT_Y, 0.18)
	if absf(joy_y) > 0.18:
		z_in = clampf(z_in + joy_y, -1.0, 1.0)
	return z_in


func get_expedition_depth_input() -> float:
	# 2.5D expedition depth steering: rebindable depth_up / depth_down (default I / K),
	# Shift + jump/sneak keys, or Gamepad Left Stick Y.
	var z_in := 0.0
	var shift_held := Input.is_physical_key_pressed(KEY_SHIFT)
	if Input.is_action_pressed("depth_up") or (shift_held and _action_non_shift_key_pressed("jump")):
		z_in -= 1.0
	if Input.is_action_pressed("depth_down") or (shift_held and _action_non_shift_key_pressed("sneak")):
		z_in += 1.0
	var joy_y := _first_joy_axis(JOY_AXIS_LEFT_Y, 0.22)
	if absf(joy_y) > 0.22:
		z_in = clampf(z_in + joy_y, -1.0, 1.0)
	return z_in


func detect_surface_material(in_ruins: bool, is_sea: bool) -> String:
	if GameState.chapter == 0:
		return GameState.campus_surface_at(GameState.player_x, GameState.player_z)
	if GameState.player_grounded and GameState.player_y < 0.25 and actors != null:
		for tr in actors.shoggoth_trails:
			if absf(float(tr["x"]) - GameState.player_x) < 0.82:
				return "tar"
	if GameState.player_y > 0.12:
		var sup := _find_supporting_platform(GameState.player_x, GameState.player_y)
		if not sup.is_empty():
			return "ice" if String(sup.get("kind", "")) == "ice_shelf" else "catwalk"
	for cr in GameState.crevasses:
		if absf(GameState.player_x - float(cr["x"])) <= float(cr["w"]) * 0.52:
			return "ice"
	if is_sea:
		return "sea"
	match GameState.chapter:
		3, 7:
			return "obsidian"
		5:
			return "wharf"
		6:
			return "leaves"
		8:
			return "shale"
	if not in_ruins:
		return "snow"
	return "basalt"


func is_platform_solid(plat: Dictionary) -> bool:
	return GameState.is_platform_solid_at(plat, actors.flares if actors != null else [])


func _find_supporting_platform(wx: float, wy: float) -> Dictionary:
	for plat in GameState.platforms:
		if not is_platform_solid(plat):
			continue
		var py: float = float(plat["y"])
		if absf(py - wy) <= 0.14 and wx >= float(plat["x0"]) - 0.24 and wx <= float(plat["x1"]) + 0.24:
			return plat
	return {}


func _platform_bottom(plat: Dictionary) -> float:
	var py: float = float(plat["y"])
	var kind := String(plat.get("kind", ""))
	if kind == "ice_shelf":
		return py - 0.28
	if String(plat.get("phase_mode", "always")) in ["lantern_solid", "shadow_solid"]:
		return py - 0.22
	return py - 0.26


func _find_overhead_ceiling(wx: float, prev_y: float, new_y: float) -> Dictionary:
	# Stops Dyer's head against the underside of a solid overhead deck (py >= 1.90)
	# without blocking jumps off lower stair steps (e.g. y=1.22).
	var best_plat := {}
	var best_ceil := 999.0
	for plat in GameState.platforms:
		if not is_platform_solid(plat):
			continue
		var py: float = float(plat["y"])
		if py < 1.90:
			continue
		if wx <= float(plat["x0"]) or wx >= float(plat["x1"]):
			continue
		var ceil_y := maxf(0.0, _platform_bottom(plat) - PLAYER_HEAD_HEIGHT)
		if prev_y <= ceil_y + 0.15 and new_y > ceil_y and ceil_y < best_ceil:
			best_ceil = ceil_y
			best_plat = plat
	return best_plat


func _find_deck_overhead() -> Dictionary:
	# Returns a solid overhead walkway that a plain jump from here cannot reach.
	for plat in GameState.platforms:
		if not is_platform_solid(plat):
			continue
		var py: float = float(plat["y"])
		if GameState.player_x > float(plat["x0"]) and GameState.player_x < float(plat["x1"]) \
				and GameState.player_y > py - 1.3 and GameState.player_y < py - 0.3 \
				and GameState.player_y + GameState.player_vy * GameState.player_vy / 49.0 < py:
			return plat
	return {}


func _deck_overhead() -> bool:
	return not _find_deck_overhead().is_empty()


func _has_adjacent_step(overhead: Dictionary) -> bool:
	var ox0: float = float(overhead.get("x0", 0.0))
	var ox1: float = float(overhead.get("x1", 0.0))
	var oy: float = float(overhead.get("y", 0.0))
	for plat in GameState.platforms:
		if not is_platform_solid(plat):
			continue
		var py: float = float(plat["y"])
		if py <= 0.1 or py >= oy - 0.4 or py >= 1.8:
			continue
		if float(plat["x1"]) >= ox0 - 1.5 and float(plat["x0"]) <= ox1 + 1.5:
			return true
	return false


func _show_overhead_reach_tip(overhead: Dictionary) -> void:
	if _reach_tip_shown:
		return
	_reach_tip_shown = true
	if _has_adjacent_step(overhead):
		GameState.toast_requested.emit("TOO HIGH TO JUMP ONTO — climb the low step first, or find the ice-pick to hook the deck.", 6.0)
	else:
		var pick_hint := "find the Ice Pick at the wrecked sled to hook this ledge." if GameState.chapter == 1 else "use the Ice Pick to hook this ledge."
		GameState.toast_requested.emit("TOO HIGH TO JUMP ONTO — %s" % pick_hint, 6.0)


func _is_inside_low_tunnel(wx: float, wy: float) -> bool:
	for tun in GameState.low_tunnels:
		var clr: float = float(tun.get("clearance", 1.15))
		if wy < clr - 0.05 and wx > float(tun["x0"]) - 0.16 and wx < float(tun["x1"]) + 0.16:
			return true
	return false


func _is_snow_surface(in_ruins: bool) -> bool:
	if GameState.chapter == 1 and not in_ruins and GameState.player_y <= 0.08:
		return true
	if GameState.player_y > 0.10:
		var sup := _find_supporting_platform(GameState.player_x, GameState.player_y)
		if not sup.is_empty() and String(sup.get("kind", "")) == "ice_shelf":
			return true
	return false


func trigger_drop_through() -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
		return false
	if not GameState.player_grounded or GameState.player_y <= 0.15:
		return false
	var sup := _find_supporting_platform(GameState.player_x, GameState.player_y)
	if not sup.is_empty() and not bool(sup.get("one_way", true)):
		return false
	GameState.drop_through_from_y = GameState.player_y
	GameState.drop_through_timer = 0.28
	_mantle_block_timer = 0.34
	GameState.crouch_tap_timer = 0.0
	GameState.player_grounded = false
	GameState.active_platform_id = ""
	GameState.player_y = maxf(0.0, GameState.player_y - 0.08)
	GameState.player_vy = -1.8
	AudioEngine.play_sfx("dash", -11.0)
	return true


func try_ledge_mantle(move_dir: float = 0.0) -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
		return false
	if not GameState.has_pickaxe or GameState.player_grounded or GameState.mantle_timer > 0.0 or GameState.drop_through_timer > 0.0 or _mantle_block_timer > 0.0:
		return false
	if GameState.player_vy > 5.6:
		return false
	var reach_x := 1.32 if GameState.pick_tempered else 1.02
	var reach_y := 1.36 if GameState.pick_tempered else 1.12
	for plat in GameState.platforms:
		if not is_platform_solid(plat):
			continue
		var py: float = float(plat["y"])
		if GameState.player_y < py - reach_y or GameState.player_y > py + 0.18:
			continue
		var lx0: float = float(plat["x0"])
		var lx1: float = float(plat["x1"])
		var hook_left := absf(GameState.player_x - lx0) <= reach_x and (GameState.player_dir >= 0 or move_dir > 0.05)
		var hook_right := absf(GameState.player_x - lx1) <= reach_x and (GameState.player_dir < 0 or move_dir < -0.05)
		# Jumping up underneath the deck hooks it from below, anywhere along its
		# length, so a walkway Dyer rises into is always one he ends up standing on.
		var hook_under := not hook_left and not hook_right and GameState.player_vy > 0.0 \
				and GameState.player_y < py - 0.30 and GameState.player_x > lx0 and GameState.player_x < lx1
		if not hook_left and not hook_right and not hook_under:
			continue
		var ledge_x := lx0 if hook_left else lx1
		var target_x := minf(lx0 + 0.58, (lx0 + lx1) * 0.5) if hook_left else maxf(lx1 - 0.58, (lx0 + lx1) * 0.5)
		if hook_under:
			ledge_x = GameState.player_x
			target_x = clampf(GameState.player_x, minf(lx0 + 0.3, (lx0 + lx1) * 0.5), maxf(lx1 - 0.3, (lx0 + lx1) * 0.5))
		else:
			GameState.player_dir = 1 if hook_left else -1
		GameState.mantle_timer = GameState.mantle_dur
		GameState.mantle_start_x = GameState.player_x
		GameState.mantle_start_y = GameState.player_y
		GameState.mantle_target_x = target_x
		GameState.mantle_target_y = py
		GameState.mantle_ledge_x = ledge_x
		GameState.active_platform_id = String(plat.get("id", ""))
		GameState.player_vx = 0.0
		GameState.player_vy = 0.0
		GameState.slide_timer = 0.0
		GameState.dash_timer = 0.0
		GameState.mantles_performed += 1
		AudioEngine.play_sfx("pick_hook")
		AudioEngine.play_sfx("mantle_pick", -4.5, randf_range(0.94, 1.08))
		GameState.pulse_haptics(0.28, 0.45, 0.10)
		actors.spawn_mantle_sparks(ledge_x, py)
		GameState.emit_echo(ledge_x, 2.5, 3.0)
		GameState.float_text_requested.emit(ledge_x, py + 0.65, "MANTLE!", Color(0.86, 0.90, 0.94))
		return true
	return false


func begin_aim(kind: String) -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused() or GameState.chapter == 0:
		return false
	if kind == "flare" and GameState.flares <= 0 and GameState.thermite_flares <= 0:
		GameState.toast_requested.emit("No flares left!", 2.2)
		return false
	if kind == "charge" and GameState.charges <= 0:
		GameState.toast_requested.emit("No blasting charges left!", 2.0)
		return false
	GameState.aim_active = true
	GameState.aim_kind = kind
	GameState.aim_hold_time = 0.0
	if kind == "flare":
		GameState.aim_vx = float(GameState.player_dir) * 11.2
		GameState.aim_vy = 5.6
	else:
		GameState.aim_vx = float(GameState.player_dir) * 7.6
		GameState.aim_vy = 4.6
	hud.refresh()
	return true


func cancel_aim() -> void:
	if not GameState.aim_active:
		return
	GameState.aim_active = false
	GameState.aim_kind = ""
	GameState.aim_hold_time = 0.0
	hud.refresh()


func aim_toward_world(target_wx: float, target_wy: float) -> void:
	var dx := target_wx - GameState.player_x
	if absf(dx) > 0.12:
		GameState.player_dir = 1 if dx >= 0.0 else -1
	var kind := GameState.aim_kind if GameState.aim_kind != "" else "flare"
	var start_x := GameState.player_x + float(GameState.player_dir) * (0.50 if kind == "flare" else 0.55)
	var start_y := GameState.player_y + (1.35 if kind == "flare" else 1.25)
	var span_x := target_wx - start_x
	var span_y := target_wy - start_y
	var min_t := sqrt(maxf(0.0, span_y + 0.75) / 7.5)
	var t_flight := clampf(maxf(min_t + 0.22, 0.38 + absf(span_x) * 0.062), 0.45, 1.35)
	GameState.aim_vx = clampf(span_x / t_flight, -15.5, 15.5)
	GameState.aim_vy = clampf(span_y / t_flight + 8.0 * t_flight, -2.5, 14.2)


func simulate_aim_arc(steps: int = 26, step_dt: float = 0.05) -> Dictionary:
	var kind := GameState.aim_kind if GameState.aim_kind != "" else "flare"
	return HudUI.simulate_ballistic_arc(kind, GameState.aim_vx, GameState.aim_vy, steps, step_dt)


func release_aimed_throw() -> bool:
	if not GameState.aim_active:
		return false
	var kind := GameState.aim_kind
	var hold_t := GameState.aim_hold_time
	var vx := GameState.aim_vx
	var vy := GameState.aim_vy
	if hold_t < 0.16:
		# Quick tap launches a crisp standard forward arc without waiting to aim
		vx = float(GameState.player_dir) * (11.2 if kind == "flare" else 7.6)
		vy = 5.4 if kind == "flare" else 4.5
	GameState.aim_active = false
	GameState.aim_kind = ""
	GameState.aim_hold_time = 0.0
	if absf(vx) > 0.10:
		GameState.player_dir = 1 if vx >= 0.0 else -1
	if kind == "flare":
		var use_thermite := GameState.thermite_flares > 0
		if not use_thermite and GameState.flares <= 0:
			hud.refresh()
			return false
		if use_thermite:
			GameState.thermite_flares -= 1
		else:
			GameState.flares -= 1
		GameState.throw_timer = 0.30
		var sx := clampf(GameState.player_x + float(GameState.player_dir) * 0.50, 1.2, GameState.world_len - 1.2)
		actors.spawn_flare(sx, GameState.player_dir, vx, vy, GameState.player_y + 1.35, use_thermite)
		GameState.shake = maxf(GameState.shake, 0.35)
		AudioEngine.play_sfx("flare")
		GameState.emit_echo(GameState.player_x, 12.0, 7.5)
		var completing_safe_flare := GameState.is_guide_safe_threat() and GameState.guide_step == "ant_flare"
		GameState.notify_guide_action("flare_throw")
		if completing_safe_flare and absf(GameState.shoggoth_x - GameState.player_x) < 16.0:
			GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 3.6)
			GameState.shoggoth_state = "STUNNED"
			GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 2.6)
		if GameState.chapter == 8 and GameState.stregoicavar_midnight_timer > 0.0:
			GameState.stregoicavar_midnight_timer = maxf(0.0, GameState.stregoicavar_midnight_timer - 1.5)
		hud.refresh()
		return true
	elif kind == "charge":
		if GameState.charges <= 0:
			hud.refresh()
			return false
		GameState.charges -= 1
		GameState.throw_timer = 0.28
		var cx := clampf(GameState.player_x + float(GameState.player_dir) * 0.55, 1.2, GameState.world_len - 1.2)
		actors.spawn_charge(cx, vx, vy, GameState.player_y + 1.25)
		AudioEngine.play_sfx("brass")
		GameState.float_text_requested.emit(cx, GameState.player_y + 1.5, "FUSE LIT — CLEAR OUT!", Color(1.0, 0.60, 0.41))
		if GameState.chapter == 8 and GameState.stregoicavar_midnight_timer > 0.0:
			GameState.stregoicavar_midnight_timer = maxf(0.0, GameState.stregoicavar_midnight_timer - 3.5)
			GameState.field_thought.emit("The charge echoes across the Hungarian valley—midnight draws nearer.", 2.8)
		hud.refresh()
		return true
	return false


func trigger_jump() -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused() or GameState.in_low_tunnel:
		return false
	if GameState.chapter == 0:
		return false # nobody vaults about his own study
	GameState.jump_buffer = JUMP_BUFFER_TIME
	return _try_consume_jump()


func _try_consume_jump() -> bool:
	if GameState.coyote_timer <= 0.0 and not GameState.player_grounded:
		return false
	GameState.player_vy = 9.2
	GameState.player_grounded = false
	GameState.active_platform_id = ""
	GameState.coyote_timer = 0.0
	GameState.jump_buffer = 0.0
	if GameState.slide_timer > 0.0:
		# Slide-jump boost! Launching out of a slide preserves brisk forward momentum
		GameState.slide_timer = 0.0
		GameState.player_vx = float(GameState.player_dir) * maxf(absf(GameState.player_vx), 8.2)
	AudioEngine.play_sfx("dash", -9.0)
	var in_ruins := bool(GameState.get_current_zone().get("indoor", false))
	var puff_col := Color(0.70, 0.82, 0.90) if not in_ruins else Color(0.28, 0.30, 0.34)
	_spawn_move_debris(GameState.player_x, GameState.player_y + 0.1, puff_col, 4)
	return true


func trigger_slide() -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused() or not GameState.player_grounded:
		return false
	if GameState.chapter == 0:
		return false
	GameState.slide_timer = 0.36
	GameState.player_vx = float(GameState.player_dir) * maxf(absf(GameState.player_vx) + 2.6, 9.6)
	AudioEngine.play_sfx("dash", -8.0)
	var in_ruins := bool(GameState.get_current_zone().get("indoor", false))
	var puff_col := Color(0.70, 0.82, 0.90) if not in_ruins else Color(0.26, 0.28, 0.32)
	_spawn_move_debris(GameState.player_x, GameState.player_y + 0.1, puff_col, 5)
	return true


func _trigger_dash() -> void:
	if GameState.chapter == 0:
		return
	if GameState.dash_cd > 0.0:
		return
	var live_dir := Input.get_axis("move_left", "move_right")
	if absf(live_dir) > 0.15:
		GameState.player_dir = 1 if live_dir > 0.0 else -1
	if not GameState.player_grounded:
		if GameState.air_dash_used:
			return
		GameState.air_dash_used = true
		GameState.player_vy = maxf(GameState.player_vy, 1.8)
	var perfect_evade: bool = GameState.chapter != 0 and game != null and game.mythos != null and game.mythos.is_player_in_telegraph()
	GameState.slide_timer = 0.0
	GameState.dash_dir = GameState.player_dir
	GameState.dash_timer = 0.20
	GameState.dash_cd = 0.35 if perfect_evade else 0.85
	_dash_speed = 16.4 if perfect_evade else 15.2
	GameState.player_vx = float(GameState.dash_dir) * _dash_speed
	GameState.invuln = maxf(GameState.invuln, 0.42 if perfect_evade else 0.26)
	if not perfect_evade:
		GameState.heat = maxf(0.0, GameState.heat - 1.6)
	else:
		GameState.stealth_evades += 1
		GameState.hit_stop = maxf(GameState.hit_stop, 0.035)
		GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.2, "PERFECT EVADE!", Color(0.61, 0.90, 0.93))
	AudioEngine.play_sfx("dash")
	var in_ruins := bool(GameState.get_current_zone().get("indoor", false))
	var puff_col := Color(0.61, 0.90, 0.93) if perfect_evade else (Color(0.68, 0.80, 0.88) if not in_ruins else Color(0.26, 0.29, 0.32))
	_spawn_move_debris(GameState.player_x - float(GameState.dash_dir) * 0.3, GameState.player_y + 0.15, puff_col, 8 if perfect_evade else 5)
	GameState.emit_echo(GameState.player_x, 3.0 if perfect_evade else 5.0, 2.2 if perfect_evade else 3.8)


func _spawn_move_debris(wx: float, wy: float, col: Color, count: int) -> void:
	# University oak floors and Persian runners do not kick up Antarctic snow or basalt rock chunks
	if GameState.chapter in [0, 4]:
		return
	actors.spawn_debris(wx, wy, col, count)
