extends Node3D
class_name MainGame

@onready var world_builder: WorldBuilder3D = $WorldBuilder
@onready var actors: Actors3D = $Actors
@onready var _post_fx_rect: ColorRect = $PostFXLayer/PostFXRect
@onready var hud: HudUI = $UILayer/HudUI
@onready var modals: ModalsUI = $UILayer/ModalsUI

var _step_timer: float = 0.0
var _next_tendril: float = 4.5
var _next_icicle: float = 3.0
var _next_piping: float = 5.5
var _next_drip: float = 2.4
var _next_groan: float = 7.0
var _next_crackle: float = 0.8
var _heartbeat_timer: float = 0.0


func _ready() -> void:
	GameState.chapter_entered.connect(_on_chapter_entered)
	GameState.state_changed.connect(_on_state_changed)
	rebuild_all()


func rebuild_all() -> void:
	world_builder.rebuild_world()
	actors.rebuild_creatures()
	_reset_timers()
	hud.refresh()
	modals.sync_title_controls()


func _reset_timers() -> void:
	_step_timer = 0.0
	_next_tendril = 4.5
	_next_icicle = 3.0
	_next_piping = 5.5
	_next_drip = 2.4
	_next_groan = 7.0
	_next_crackle = 0.8
	_heartbeat_timer = 0.0


func _on_chapter_entered(ch: int) -> void:
	world_builder.rebuild_world()
	actors.rebuild_creatures()
	AudioEngine.play_sfx("chapter_chord")
	modals.show_chapter_card()
	if GameState.started and not GameState.ended:
		var cp_lbl := "Chapter III: The Violet Rim" if ch == 3 else "Chapter II: Subterranean Sea"
		GameState.save_run(cp_lbl)


func _on_state_changed() -> void:
	world_builder.refresh_prop_visuals()
	hud.refresh()


func start_expedition() -> void:
	GameState.started = true
	GameState.run_start_msec = Time.get_ticks_msec()
	modals.hide_title()
	hud.set_gameplay_visible(true)
	AudioEngine.play_tekeli_li("beckon", 0.65, GameState.shoggoth_x - GameState.player_x)
	var d_lbl: String = GameState.get_difficulty()["label"]
	var mut_lbls := GameState.get_active_mutator_labels()
	var mut_suffix := (" · " + " + ".join(mut_lbls)) if not mut_lbls.is_empty() else ""
	var dispatch_prefix := "DAILY DISPATCH " if GameState.is_daily_dispatch else "Seed "
	GameState.toast_requested.emit("%s%s (%s%s) — recover the Ice Pick & watch for dark alcoves." % [dispatch_prefix, GameState.seed_code, d_lbl, mut_suffix], 4.0)
	hud.refresh()


func start_daily_dispatch() -> void:
	GameState.is_daily_dispatch = true
	var d_seed := GameState.daily_seed_code()
	GameState.build_expedition(d_seed, GameState.difficulty)
	rebuild_all()
	start_expedition()


func resume_saved_expedition() -> bool:
	if not GameState.load_saved_run():
		GameState.toast_requested.emit("No expedition checkpoint found.", 2.4)
		return false
	world_builder.rebuild_world()
	actors.rebuild_creatures()
	_reset_timers()
	GameState.started = true
	modals.hide_title()
	modals.hide_ending()
	hud.set_gameplay_visible(true)
	AudioEngine.play_sfx("paper")
	var ch_lbl := "Chapter III" if GameState.chapter == 3 else ("Chapter II" if GameState.chapter == 2 else "Chapter I")
	GameState.toast_requested.emit("Resumed Seed %s · %s (%d/3 decoded)" % [GameState.seed_code, ch_lbl, GameState.murals_decoded.size()], 3.6)
	hud.refresh()
	return true


func save_and_return_to_title() -> void:
	if not GameState.started or GameState.ended:
		return
	GameState.aim_active = false
	GameState.aim_kind = ""
	GameState.save_run("Field Journal")
	modals.toggle_journal(false)
	modals.toggle_radio(false)
	modals.close_mural_rubbing()
	modals.close_star_lock()
	modals.close_log()
	GameState.started = false
	hud.set_gameplay_visible(false)
	modals.show_title()


func restart_expedition(new_random_seed: bool) -> void:
	if new_random_seed:
		GameState.is_daily_dispatch = false
	var target_seed := GameState.random_seed_code() if new_random_seed else GameState.seed_code
	modals.close_star_lock()
	modals.close_mural_rubbing()
	GameState.build_expedition(target_seed, GameState.difficulty)
	rebuild_all()
	GameState.started = true
	modals.hide_ending()
	hud.set_gameplay_visible(true)
	hud.refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not GameState.started:
		return

	if GameState.chapter_transition_timer > 0.0:
		if GameState.chapter_transition_timer < 2.0 and (event.is_action_pressed("interact") or event.is_action_pressed("dash") or event.is_action_pressed("ui_cancel")):
			GameState.chapter_transition_timer = 0.0
			modals.hide_chapter_card()
			hud.refresh()
		return

	if event.is_action_pressed("toggle_journal"):
		cancel_aim()
		modals.toggle_journal()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_mute"):
		GameState.muted = not GameState.muted
		GameState.save_settings()
		AudioEngine.apply_volume_settings()
		hud.refresh()
		return
	if event.is_action_pressed("ui_cancel"):
		if GameState.star_lock_open:
			modals.close_star_lock()
		elif GameState.mural_rubbing_open:
			modals.close_mural_rubbing()
		elif GameState.journal_open:
			modals.toggle_journal(false)
		elif GameState.radio_open:
			modals.toggle_radio(false)
		elif GameState.dialogue_open:
			GameState.gate_input.clear()
			modals.close_log()
		elif GameState.aim_active:
			cancel_aim()
		get_viewport().set_input_as_handled()
		return

	# Tactile 3-Ring Concentric Five-Pointed Star-Lock controls
	if GameState.star_lock_open:
		if event.is_action_pressed("move_left"):
			modals.rotate_star_lock_ring(-1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_right"):
			modals.rotate_star_lock_ring(1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("jump"):
			modals.cycle_star_lock_ring(-1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("sneak"):
			modals.cycle_star_lock_ring(1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			modals.engage_star_lock()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var skc: int = event.keycode
			if skc >= KEY_1 and skc <= KEY_3:
				modals.select_star_lock_ring(skc - KEY_1)
				get_viewport().set_input_as_handled()
				return
		return

	# Interactive Charcoal Mural Rubbing controls: SPACE/E sweep, 1-5 glyph identification
	if GameState.mural_rubbing_open:
		if event.is_action_pressed("dash") or event.is_action_pressed("interact"):
			modals.sweep_mural_charcoal()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var mkc: int = event.keycode
			if mkc >= KEY_1 and mkc <= KEY_5:
				var g_idx: int = mkc - KEY_1
				if g_idx < GameState.SEAL_GLYPHS.size():
					modals.guess_mural_glyph(String(GameState.SEAL_GLYPHS[g_idx]))
					get_viewport().set_input_as_handled()
					return
		return

	# Number keys 1-9 for log choices
	if GameState.dialogue_open and event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc >= KEY_1 and kc <= KEY_9:
			if modals.select_log_choice(kc - KEY_1):
				get_viewport().set_input_as_handled()
				return

	if event.is_action_pressed("toggle_radio"):
		cancel_aim()
		modals.toggle_radio()
		get_viewport().set_input_as_handled()
		return

	if GameState.ended:
		return

	if GameState.dialogue_open:
		if event.is_action_pressed("interact") or event.is_action_pressed("dash"):
			if not modals.has_choices():
				modals.close_log()
				get_viewport().set_input_as_handled()
		return

	if GameState.is_menu_paused():
		return

	# Mouse cursor trajectory steering while holding [F] Flare or [C] Blasting Charge
	if GameState.aim_active and event is InputEventMouseMotion and actors and actors.camera:
		var mpos: Vector2 = (event as InputEventMouseMotion).position
		var ray_o := actors.camera.project_ray_origin(mpos)
		var ray_d := actors.camera.project_ray_normal(mpos)
		if absf(ray_d.z) > 0.001:
			var t_plane := (0.22 - ray_o.z) / ray_d.z
			if t_plane > 0.0:
				var hit_p := ray_o + ray_d * t_plane
				aim_toward_world(hit_p.x, maxf(0.14, hit_p.y))
		return

	if event.is_action_released("throw_flare") and GameState.aim_active and GameState.aim_kind == "flare":
		release_aimed_throw()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released("plant_charge") and GameState.aim_active and GameState.aim_kind == "charge":
		release_aimed_throw()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("throw_flare"):
		begin_aim("flare")
	elif event.is_action_pressed("plant_charge"):
		begin_aim("charge")
	elif GameState.aim_active and (event.is_action_pressed("jump") or event.is_action_pressed("sneak")):
		# While holding F/C, W/S steers throw elevation in _process() instead of jumping/sliding
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_lamp"):
		GameState.lamp_on = (not GameState.lamp_on) and GameState.battery > 0.0
		AudioEngine.play_sfx("lamp_on" if GameState.lamp_on else "lamp_off")
		hud.refresh()
	elif event.is_action_pressed("jump"):
		if not GameState.in_low_tunnel:
			trigger_jump()
	elif event.is_action_released("jump"):
		if GameState.player_vy > 3.2:
			GameState.player_vy *= 0.52
	elif event.is_action_pressed("sneak"):
		if GameState.player_grounded and GameState.player_y > 0.15 and absf(GameState.player_vx) < 3.8 and GameState.crouch_tap_timer > 0.0:
			trigger_drop_through()
		else:
			GameState.crouch_tap_timer = 0.34
			if GameState.player_grounded and absf(GameState.player_vx) >= 4.0 and GameState.slide_timer <= 0.0 and GameState.dash_timer <= 0.0:
				trigger_slide()
	elif event.is_action_pressed("use_flask"):
		_use_flask()
	elif event.is_action_pressed("dash"):
		if GameState.player_grounded and GameState.player_y > 0.15 and Input.is_action_pressed("sneak"):
			trigger_drop_through()
		elif not GameState.in_low_tunnel:
			_trigger_dash()
	elif event.is_action_pressed("attack"):
		cancel_aim()
		_swing_pick()
	elif event.is_action_pressed("camera_snap"):
		cancel_aim()
		trigger_camera_flash()
	elif event.is_action_pressed("interact"):
		cancel_aim()
		var h := GameState.get_nearest_hotspot(2.9)
		if not h.is_empty():
			interact(h)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)

	if GameState.hit_stop > 0.0:
		GameState.hit_stop = maxf(0.0, GameState.hit_stop - dt)
		GameState.shake = maxf(0.0, GameState.shake - dt * 0.8)
		actors.sync_visuals(dt, false)
		return

	GameState.shake = maxf(0.0, GameState.shake - dt * 2.0)
	GameState.hit_flash = maxf(0.0, GameState.hit_flash - dt * 2.2)
	GameState.sonar_ping_timer = maxf(0.0, GameState.sonar_ping_timer - dt)

	if GameState.chapter_transition_timer > 0.0:
		GameState.chapter_transition_timer = maxf(0.0, GameState.chapter_transition_timer - dt)
		if GameState.chapter_transition_timer <= 0.0:
			modals.hide_chapter_card()
			hud.refresh()
			if GameState.chapter == 2 and not GameState.ended:
				GameState.field_thought.emit("A warm subterranean ocean... four miles beneath the mountains.", 3.6)
				GameState.toast_requested.emit("CHAPTER II: THE SUBTERRANEAN SEA — Ignite all 3 Elder Beacons [E]", 4.5)
				AudioEngine.play_tekeli_li("beckon", 0.85, GameState.shoggoth_x - GameState.player_x)
			elif GameState.chapter == 3 and not GameState.ended:
				GameState.field_thought.emit("Shattered sky-bridges facing an impossible black mountain range... attune the three Astral Pylons.", 3.8)
				GameState.toast_requested.emit("CHAPTER III: THE VIOLET RIM — Attune all 3 Astral Survey Pylons [E]", 4.5)
				AudioEngine.play_sfx("mirage_thunder", -5.0)

	var cur_zone := GameState.get_current_zone()
	var ztype: String = String(cur_zone.get("type", ""))
	var in_ruins: bool = bool(cur_zone.get("indoor", false))
	var is_sea: bool = ztype == "sea"

	if GameState.chapter == 3 and GameState.started and not GameState.is_menu_paused():
		GameState.mirage_flash = maxf(0.0, GameState.mirage_flash - dt * 1.35)
		GameState.mirage_timer -= dt
		if GameState.mirage_timer <= 0.0:
			GameState.mirage_flash = 1.0
			GameState.mirage_timer = randf_range(5.2, 8.8)
			AudioEngine.play_sfx("mirage_thunder", -8.0)

	world_builder.update_atmosphere(dt, cur_zone)

	if _post_fx_rect and _post_fx_rect.material is ShaderMaterial:
		var smat := _post_fx_rect.material as ShaderMaterial
		var strain := clampf((65.0 - GameState.sanity) / 55.0, 0.0, 1.0)
		if GameState.started and GameState.echo > 70.0:
			strain = maxf(strain, (GameState.echo - 70.0) / 45.0)
		smat.set_shader_parameter("sanity_strain", strain if GameState.started else 0.0)
		smat.set_shader_parameter("edge_strength", 0.84 * GameState.outline_scale)

	if not GameState.started or GameState.ended:
		AudioEngine.set_acoustics(in_ruins, is_sea, false, false)
		actors.sync_visuals(dt, false)
		return

	# Full Menu Pause: freeze threats, Shoggoth, heat/battery drain
	if GameState.is_menu_paused():
		AudioEngine.set_acoustics(in_ruins, is_sea, GameState.hidden_full, true)
		actors.sync_visuals(dt, false)
		return

	AudioEngine.set_acoustics(in_ruins, is_sea, GameState.hidden_full, false)

	GameState.invuln = maxf(0.0, GameState.invuln - dt)
	GameState.dash_cd = maxf(0.0, GameState.dash_cd - dt)
	GameState.swing_cd = maxf(0.0, GameState.swing_cd - dt)
	GameState.swing_timer = maxf(0.0, GameState.swing_timer - dt)
	GameState.throw_timer = maxf(0.0, GameState.throw_timer - dt)
	GameState.camera_cd = maxf(0.0, GameState.camera_cd - dt)
	GameState.camera_flash_timer = maxf(0.0, GameState.camera_flash_timer - dt)
	GameState.elder_clash_cd = maxf(0.0, GameState.elder_clash_cd - dt)
	GameState.hurt_timer = maxf(0.0, GameState.hurt_timer - dt)
	GameState.shoggoth_flash = maxf(0.0, GameState.shoggoth_flash - dt * 0.6)
	GameState.shoggoth_stun = maxf(0.0, GameState.shoggoth_stun - dt)
	GameState.piping_pulse = maxf(0.0, GameState.piping_pulse - dt * 0.9)
	GameState.unseen_cd = maxf(0.0, GameState.unseen_cd - dt)
	GameState.callout_cd = maxf(0.0, GameState.callout_cd - dt)
	GameState.land_squash = maxf(0.0, GameState.land_squash - dt)
	GameState.turn_skid = maxf(0.0, GameState.turn_skid - dt)
	GameState.jump_buffer = maxf(0.0, GameState.jump_buffer - dt)
	GameState.drop_through_timer = maxf(0.0, GameState.drop_through_timer - dt)
	GameState.crouch_tap_timer = maxf(0.0, GameState.crouch_tap_timer - dt)

	GameState.current_surface = detect_surface_material(in_ruins, is_sea)

	var prev_x := GameState.player_x
	var move_dir := Input.get_axis("move_left", "move_right")
	var was_in_tunnel := _is_inside_low_tunnel(prev_x, GameState.player_y)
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
			var rs_x := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
			var rs_y := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
			if Vector2(rs_x, rs_y).length() > 0.24:
				GameState.aim_vx = clampf(rs_x * 15.0, -15.5, 15.5)
				GameState.aim_vy = clampf(-rs_y * 12.2 + 3.6, -2.5, 14.2)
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
			GameState.coyote_timer = 0.12
		else:
			GameState.coyote_timer = maxf(0.0, GameState.coyote_timer - dt)
		if GameState.jump_buffer > 0.0 and not GameState.in_low_tunnel and not GameState.aim_active:
			_try_consume_jump()

		# Horizontal momentum, snow/stone/tar traction, dash, and athletic crouch-slide
		if GameState.dash_timer > 0.0:
			GameState.dash_timer = maxf(0.0, GameState.dash_timer - dt)
			GameState.player_vx = float(GameState.dash_dir) * 15.2
			if randf() < dt * 24.0:
				actors.spawn_debris(GameState.player_x - float(GameState.dash_dir) * 0.35, GameState.player_y + 0.12, puff_col, 1)
		elif GameState.slide_timer > 0.0:
			GameState.slide_timer = maxf(0.0, GameState.slide_timer - dt)
			var slide_drag := 13.5 if not in_ruins else 17.0
			GameState.player_vx = move_toward(GameState.player_vx, float(GameState.player_dir) * 2.2, slide_drag * dt)
			if randf() < dt * 22.0:
				actors.spawn_debris(GameState.player_x - float(GameState.player_dir) * 0.25, GameState.player_y + 0.08, puff_col, 1)
		elif GameState.aim_active and GameState.player_grounded:
			GameState.player_vx = move_toward(GameState.player_vx, 0.0, 34.0 * dt)
		else:
			var max_spd := 3.0 if GameState.sneaking else (7.6 if GameState.escape_active else 6.8)
			if GameState.current_surface == "tar":
				max_spd *= 0.74
			var target_vx := signf(move_dir) * max_spd if absf(move_dir) > 0.12 else 0.0
			if absf(move_dir) > 0.12:
				var desired_dir := 1 if move_dir > 0.0 else -1
				if GameState.player_grounded and desired_dir * GameState.player_vx < -2.4:
					GameState.turn_skid = 0.15
					actors.spawn_debris(GameState.player_x, GameState.player_y + 0.08, puff_col, 2)
				GameState.player_dir = desired_dir
			var accel := (36.0 if GameState.player_grounded else 22.0)
			var decel := ((28.0 if not in_ruins else 38.0) if GameState.player_grounded else 10.0)
			var rate := accel if absf(target_vx) > 0.05 else decel
			GameState.player_vx = move_toward(GameState.player_vx, target_vx, rate * dt)

		GameState.player_x = clampf(GameState.player_x + GameState.player_vx * dt, 1.5, GameState.world_len - 1.5)

		# Low crawl/slide arch lintel collision (blocks upright walking; allows crouch/slide underneath)
		for tun in GameState.low_tunnels:
			var tx0: float = float(tun["x0"])
			var tx1: float = float(tun["x1"])
			var clr: float = float(tun.get("clearance", 1.15))
			if GameState.player_y < clr - 0.10 and not GameState.sneaking and GameState.slide_timer <= 0.0 and not was_in_tunnel:
				if prev_x <= tx0 - 0.18 and GameState.player_x > tx0 - 0.22:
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
			GameState.player_vy -= grav * dt
			GameState.player_y += GameState.player_vy * dt

			if GameState.drop_through_timer > 0.0 and GameState.player_y < GameState.drop_through_from_y - 0.42:
				GameState.drop_through_timer = 0.0

			# One-way elevated platform top-surface landing
			if GameState.player_vy <= 0.0:
				var best_plat := {}
				var best_py := -999.0
				for plat in GameState.platforms:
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
						actors.spawn_debris(GameState.player_x, GameState.player_y + 0.08, puff_col, 3)
						if _is_snow_surface(in_ruins):
							actors.spawn_snow_footprint(GameState.player_x, GameState.player_y, GameState.player_dir)
						if p_impact > 6.8 and in_ruins and not GameState.sneaking:
							GameState.emit_echo(GameState.player_x, 3.8, 4.2)

			# Ice-Pick Ledge Mantling check near upper platform lips
			if not GameState.player_grounded and GameState.has_pickaxe and GameState.drop_through_timer <= 0.0:
				try_ledge_mantle(move_dir)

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
					actors.spawn_debris(GameState.player_x, 0.08, puff_col, 4)
					if _is_snow_surface(in_ruins):
						actors.spawn_snow_footprint(GameState.player_x, 0.0, GameState.player_dir)
					if impact > 6.5 and in_ruins and not GameState.sneaking:
						GameState.emit_echo(GameState.player_x, 4.0, 4.2)

	GameState.in_low_tunnel = _is_inside_low_tunnel(GameState.player_x, GameState.player_y)
	if GameState.in_low_tunnel:
		GameState.sneaking = true

	GameState.current_surface = detect_surface_material(in_ruins, is_sea)
	var moving := absf(GameState.player_vx) > 0.45 and GameState.mantle_timer <= 0.0
	if moving and GameState.player_grounded and GameState.slide_timer <= 0.0 and GameState.dash_timer <= 0.0:
		_step_timer -= dt
		if _step_timer <= 0.0:
			_step_timer = 0.56 if GameState.sneaking else clampf(2.0 / maxf(absf(GameState.player_vx), 2.5), 0.24, 0.44)
			AudioEngine.play_surface_footstep(GameState.current_surface, GameState.sneaking)
			if _is_snow_surface(in_ruins):
				actors.spawn_snow_footprint(GameState.player_x, GameState.player_y, GameState.player_dir)
			if GameState.current_surface == "tar":
				GameState.emit_echo(GameState.player_x, 2.2 if GameState.sneaking else 3.4, 3.6)
			elif not GameState.sneaking and in_ruins:
				var step_echo := 2.45 if GameState.current_surface == "catwalk" else 1.8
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

	# Alcove stealth check (can slide or crouch cleanly into darkened alcoves on ground floor)
	var near_alcove: Dictionary = {}
	if GameState.player_y < 0.35:
		for a in GameState.alcoves:
			if absf(GameState.player_x - float(a["x"])) < 1.65:
				near_alcove = a
				break
	GameState.hidden = (not near_alcove.is_empty()) and (GameState.sneaking or GameState.slide_timer > 0.0) and GameState.player_grounded and (not GameState.escape_active)
	GameState.hidden_full = GameState.hidden and ((not GameState.lamp_on) or GameState.battery <= 0.0)
	if GameState.hidden_full or GameState.in_low_tunnel:
		GameState.echo = maxf(0.0, GameState.echo - 8.5 * dt)

	_update_weather_and_hazards(dt, cur_zone, in_ruins, moving)
	_update_field_observations()
	_update_charges_and_flares(dt)
	_update_tendrils_and_icicles(dt, cur_zone, in_ruins, is_sea)
	_update_shoggoth(dt, in_ruins)
	_update_creatures(dt)
	_update_survival_and_ambience(dt, cur_zone, in_ruins, is_sea)

	actors.sync_visuals(dt, moving)
	hud.update_dynamic(dt, actors.camera)


func detect_surface_material(in_ruins: bool, is_sea: bool) -> String:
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
	if not in_ruins:
		return "snow"
	return "basalt"


func _find_supporting_platform(wx: float, wy: float) -> Dictionary:
	for plat in GameState.platforms:
		var py: float = float(plat["y"])
		if absf(py - wy) <= 0.14 and wx >= float(plat["x0"]) - 0.24 and wx <= float(plat["x1"]) + 0.24:
			return plat
	return {}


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
	if not GameState.has_pickaxe or GameState.player_grounded or GameState.mantle_timer > 0.0 or GameState.drop_through_timer > 0.0:
		return false
	if GameState.player_vy > 5.6:
		return false
	var reach_x := 1.24 if GameState.pick_tempered else 0.92
	var reach_y := 1.30 if GameState.pick_tempered else 1.05
	for plat in GameState.platforms:
		var py: float = float(plat["y"])
		if GameState.player_y < py - reach_y or GameState.player_y > py + 0.18:
			continue
		var lx0: float = float(plat["x0"])
		var lx1: float = float(plat["x1"])
		var hook_left := absf(GameState.player_x - lx0) <= reach_x and (GameState.player_dir >= 0 or move_dir > 0.05)
		var hook_right := absf(GameState.player_x - lx1) <= reach_x and (GameState.player_dir < 0 or move_dir < -0.05)
		if not hook_left and not hook_right:
			continue
		var ledge_x := lx0 if hook_left else lx1
		var target_x := minf(lx0 + 0.58, (lx0 + lx1) * 0.5) if hook_left else maxf(lx1 - 0.58, (lx0 + lx1) * 0.5)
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
		actors.spawn_mantle_sparks(ledge_x, py)
		GameState.emit_echo(ledge_x, 2.5, 3.0)
		GameState.float_text_requested.emit(ledge_x, py + 0.65, "MANTLE!", Color(0.86, 0.90, 0.94))
		return true
	return false


func begin_aim(kind: String) -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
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
	var vx := GameState.aim_vx
	var vy := GameState.aim_vy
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
		hud.refresh()
		return true
	return false


func trigger_jump() -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused() or GameState.in_low_tunnel:
		return false
	GameState.jump_buffer = 0.14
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
	actors.spawn_debris(GameState.player_x, GameState.player_y + 0.1, puff_col, 4)
	return true


func trigger_slide() -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused() or not GameState.player_grounded:
		return false
	GameState.slide_timer = 0.36
	GameState.player_vx = float(GameState.player_dir) * maxf(absf(GameState.player_vx) + 2.6, 9.6)
	AudioEngine.play_sfx("dash", -8.0)
	var in_ruins := bool(GameState.get_current_zone().get("indoor", false))
	var puff_col := Color(0.70, 0.82, 0.90) if not in_ruins else Color(0.26, 0.28, 0.32)
	actors.spawn_debris(GameState.player_x, GameState.player_y + 0.1, puff_col, 5)
	return true


func _update_weather_and_hazards(dt: float, _cur_zone: Dictionary, in_ruins: bool, moving: bool) -> void:
	var diff := GameState.get_difficulty()

	# 1. Katabatic Polar Whiteout Gusts (outdoor glacier zones only)
	if not in_ruins and GameState.chapter == 1 and not GameState.escape_active:
		GameState.gust_timer -= dt
		if GameState.gust_state == "calm":
			GameState.gust_intensity = lerpf(GameState.gust_intensity, 0.0, clampf(dt * 2.4, 0.0, 1.0))
			if GameState.gust_timer <= 0.0 and GameState.player_x > 13.0:
				GameState.gust_state = "warn"
				GameState.gust_timer = 2.6
				AudioEngine.play_sfx("glacier", -6.0)
				GameState.toast_requested.emit("KATABATIC GALE RISING — Slide/Crouch [S/SHIFT] or take cover by a cairn!", 2.8)
				if GameState.callout_cd <= 0.0:
					GameState.callout_cd = 5.0
					GameState.field_thought.emit("Katabatic whiteout building—get low or behind a basalt cairn.", 2.6)
		elif GameState.gust_state == "warn":
			GameState.gust_intensity = lerpf(GameState.gust_intensity, 0.38, clampf(dt * 2.5, 0.0, 1.0))
			if GameState.gust_timer <= 0.0:
				GameState.gust_state = "active"
				GameState.gust_timer = 4.6
				GameState.shake = maxf(GameState.shake, 0.25)
		else: # active
			GameState.gust_intensity = lerpf(GameState.gust_intensity, 1.0, clampf(dt * 3.5, 0.0, 1.0))
			var sheltered := GameState.sneaking or GameState.slide_timer > 0.0 or absf(GameState.player_x - GameState.stove_x) < 3.6
			if not sheltered:
				for wb in GameState.windbreaks:
					if absf(GameState.player_x - float(wb["x"])) < 2.2:
						sheltered = true
						break
			GameState.sheltered_wind = sheltered
			if not sheltered and GameState.dash_timer <= 0.0:
				GameState.player_x = clampf(GameState.player_x - 2.35 * dt, 1.5, GameState.world_len - 1.5)
				GameState.heat = maxf(0.0, GameState.heat - 3.8 * float(diff["heat_drain"]) * dt)
				GameState.shake = maxf(GameState.shake, 0.12)
			if GameState.gust_timer <= 0.0:
				GameState.gust_state = "calm"
				GameState.gust_timer = randf_range(12.5, 17.5)
				GameState.sheltered_wind = false
	else:
		GameState.gust_state = "calm"
		GameState.gust_intensity = lerpf(GameState.gust_intensity, 0.0, clampf(dt * 3.0, 0.0, 1.0))
		GameState.sheltered_wind = false

	# 2. Outdoor Glacial Crevasse Ice Bridges (jump [W], dash [SPACE], or sneak [S/SHIFT] across safely)
	for cr in GameState.crevasses:
		var cx: float = float(cr["x"])
		var half_w: float = float(cr["w"]) * 0.46
		if absf(GameState.player_x - cx) < half_w:
			if GameState.dash_timer > 0.0 or GameState.player_y > 0.25:
				continue
			if bool(cr["cracked"]):
				GameState.take_damage(12.0, 5.0, "CREVASSE! [W] JUMP / [SPACE]")
				GameState.player_x = cx - (half_w + 0.55) if GameState.player_dir >= 0 else cx + (half_w + 0.55)
				GameState.player_vx = 0.0
				actors.spawn_debris(cx, 0.4, Color(0.54, 0.78, 0.90), 6)
			elif not GameState.sneaking and moving:
				cr["stress"] = float(cr["stress"]) + dt * 1.85
				if float(cr["stress"]) >= 0.58:
					cr["cracked"] = true
					AudioEngine.play_sfx("hit")
					actors.spawn_debris(cx, 0.35, Color(0.56, 0.82, 0.94), 10)
					GameState.emit_echo(cx, 12.0, 6.0)
					GameState.take_damage(10.0, 5.0, "ICE CRACKED! [W] JUMP")
					world_builder.refresh_prop_visuals()
		else:
			cr["stress"] = maxf(0.0, float(cr["stress"]) - dt * 0.7)

	# 3. Rhythmic Geothermal Steam Vents (warm pre-eruption; jump/dash past or lure Shoggoth into jet!)
	for sv in GameState.steam_vents:
		var cyc: float = float(sv["cycle"])
		var ph: float = fmod(float(sv["phase"]) + dt, cyc)
		sv["phase"] = ph
		sv["shog_seared_cd"] = maxf(0.0, float(sv["shog_seared_cd"]) - dt)
		var was_erupting: bool = bool(sv["erupting"])
		sv["telegraph"] = ph >= cyc - 2.8 and ph < cyc - 1.7
		sv["erupting"] = ph >= cyc - 1.7
		var vx: float = float(sv["x"])

		if bool(sv["erupting"]) and not was_erupting and absf(vx - GameState.player_x) < 12.0:
			AudioEngine.play_sfx("flare", -8.0)

		if bool(sv["erupting"]):
			if absf(GameState.player_x - vx) < 1.05 and GameState.dash_timer <= 0.0 and GameState.player_y < 1.15 and not GameState.hidden:
				GameState.take_damage(10.0, 5.0, "SCALDED!")
				GameState.player_x = clampf(GameState.player_x + (1.4 if GameState.player_x >= vx else -1.4), 1.5, GameState.world_len - 1.5)
			for j in range(actors.tendrils.size() - 1, -1, -1):
				if absf(float(actors.tendrils[j]["x"]) - vx) < 1.85:
					(actors.tendrils[j]["node"] as Node3D).queue_free()
					actors.tendrils.remove_at(j)
					GameState.kills += 1
					actors.spawn_debris(vx, 0.8, Color(0.10, 0.08, 0.10), 6)
					GameState.float_text_requested.emit(vx, 1.8, "SEARED", Color(0.61, 0.90, 0.93))
			if absf(GameState.shoggoth_x - vx) < 1.95 and float(sv["shog_seared_cd"]) <= 0.0 and GameState.shoggoth_stun <= 0.0:
				sv["shog_seared_cd"] = 6.0
				GameState.shoggoth_stun = 4.5
				GameState.shoggoth_windup = 0.0
				GameState.shoggoth_lunging = 0.0
				GameState.shoggoth_lash_windup = 0.0
				GameState.shoggoth_lash_active = 0.0
				GameState.shoggoth_state = "STUNNED"
				GameState.shoggoth_flash = 3.0
				var push := 1.0 if GameState.shoggoth_x >= vx else -1.0
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 4.5, 2.5, GameState.world_len - 2.5)
				AudioEngine.play_tekeli_li("swarm", 1.0, GameState.shoggoth_x - GameState.player_x)
				actors.spawn_debris(vx, 1.4, Color(0.55, 0.92, 0.96), 10)
				GameState.shake = maxf(GameState.shake, 0.65)
				GameState.float_text_requested.emit(vx, 2.5, "VENT SEARED! STUNNED", Color(0.61, 0.90, 0.93))
		elif absf(GameState.player_x - vx) < 1.65:
			GameState.heat = minf(100.0, GameState.heat + 4.8 * dt)

	# 4. Closed Five-Sided Basalt Portcullis Bulkhead timers
	for bh in GameState.bulkheads:
		if bool(bh["closed"]) and not bool(bh["broken"]):
			bh["timer"] = float(bh["timer"]) - dt
			if float(bh["timer"]) <= 0.0:
				bh["closed"] = false
				AudioEngine.play_sfx("stone")
				GameState.float_text_requested.emit(float(bh["x"]), 2.8, "BULKHEAD RISING", Color(0.72, 0.58, 0.34))
				world_builder.refresh_prop_visuals()


func _update_field_observations() -> void:
	if GameState.callout_cd > 0.0 or GameState.hidden_full:
		return
	for h in GameState.hotspots:
		var kind: String = h.get("kind", "")
		if kind in ["flask", "charge", "crate", "bulkhead_lever"] and not GameState.crates_looted.has(h["id"]) and not GameState.spotted_caches.has(h["id"]):
			var d := absf(float(h["x"]) - GameState.player_x)
			if d < 7.8 and d > 2.4:
				GameState.spotted_caches[h["id"]] = true
				GameState.callout_cd = 8.0
				var msg := "A brass counterweight lever ahead—could drop that bulkhead behind me." if kind == "bulkhead_lever" else ("Blasting charge resting by the masonry." if kind == "charge" else ("Kerosene flask left along the wall." if kind == "flask" else "Abandoned Miskatonic crate ahead."))
				GameState.field_thought.emit(msg, 2.8)
				break


func _update_charges_and_flares(dt: float) -> void:
	for i in range(actors.charges.size() - 1, -1, -1):
		var ch: Dictionary = actors.charges[i]
		if not bool(ch.get("stuck", true)):
			var prev_cy: float = float(ch.get("y", 0.14))
			ch["x"] = clampf(float(ch["x"]) + float(ch.get("vx", 0.0)) * dt, 1.2, GameState.world_len - 1.2)
			ch["y"] = prev_cy + float(ch.get("vy", 0.0)) * dt
			ch["vy"] = float(ch.get("vy", 0.0)) - 16.0 * dt
			if float(ch["vy"]) <= 0.0:
				for plat in GameState.platforms:
					var py: float = float(plat["y"])
					if float(ch["x"]) >= float(plat["x0"]) - 0.12 and float(ch["x"]) <= float(plat["x1"]) + 0.12:
						if prev_cy >= py - 0.04 and float(ch["y"]) <= py + 0.14:
							ch["y"] = py + 0.14
							ch["stuck"] = true
							break
			if not bool(ch["stuck"]) and float(ch["y"]) <= 0.14:
				ch["y"] = 0.14
				ch["stuck"] = true
			(ch["node"] as Node3D).position = Vector3(float(ch["x"]), float(ch["y"]), 0.2)
		ch["timer"] = float(ch["timer"]) - dt
		if ch["timer"] <= 0.0:
			var cx: float = float(ch["x"])
			var cy_surf: float = maxf(0.0, float(ch.get("y", 0.14)) - 0.14)
			(ch["node"] as Node3D).queue_free()
			actors.charges.remove_at(i)
			_detonate_charge(cx, cy_surf)

	for i in range(actors.flares.size() - 1, -1, -1):
		var fl: Dictionary = actors.flares[i]
		var is_thermite := bool(fl.get("thermite", false))
		fl["timer"] = float(fl["timer"]) - dt
		if not bool(fl["stuck"]):
			var prev_fy: float = float(fl["y"])
			fl["x"] = clampf(float(fl["x"]) + float(fl["vx"]) * dt, 1.2, GameState.world_len - 1.2)
			fl["y"] = prev_fy + float(fl["vy"]) * dt
			fl["vy"] = float(fl["vy"]) - 16.0 * dt
			if float(fl["vy"]) <= 0.0:
				for plat in GameState.platforms:
					var py: float = float(plat["y"])
					if float(fl["x"]) >= float(plat["x0"]) - 0.12 and float(fl["x"]) <= float(plat["x1"]) + 0.12:
						if prev_fy >= py - 0.04 and float(fl["y"]) <= py + 0.14:
							fl["y"] = py + 0.14
							fl["stuck"] = true
							break
			if not bool(fl["stuck"]) and float(fl["y"]) <= 0.14:
				fl["y"] = 0.14
				fl["stuck"] = true
		if bool(fl["stuck"]) and not bool(fl.get("scorched", false)):
			fl["scorched"] = true
			actors.spawn_scorch_mark(float(fl["x"]), maxf(0.0, float(fl["y"]) - 0.14), 0.82 if is_thermite else 0.68)

		var fnode: Node3D = fl["node"]
		fnode.position = Vector3(float(fl["x"]), float(fl["y"]), 0.25)
		var base_e := 8.2 if is_thermite else 5.8
		(fl["light"] as OmniLight3D).light_energy = base_e + sin(Time.get_ticks_msec() * 0.03) * 1.4

		var fx: float = float(fl["x"])
		var fy: float = float(fl["y"])
		if is_thermite and absf(GameState.player_x - fx) < 3.6 and absf(GameState.player_y - fy) < 1.8:
			GameState.heat = minf(100.0, GameState.heat + 8.5 * dt)

		if fy < 1.65:
			for j in range(actors.tendrils.size() - 1, -1, -1):
				if absf(float(actors.tendrils[j]["x"]) - fx) < (3.8 if is_thermite else 3.0):
					(actors.tendrils[j]["node"] as Node3D).queue_free()
					actors.tendrils.remove_at(j)
					GameState.kills += 1
					GameState.float_text_requested.emit(fx, 1.6, "BURNED", Color(0.95, 0.41, 0.33))

		var stun_r := 5.0 if is_thermite else 4.2
		var stun_y := 2.65 if is_thermite else 2.15
		if absf(GameState.shoggoth_x - fx) < stun_r and fy < stun_y and GameState.shoggoth_stun <= 0.0:
			var push := 1.0 if GameState.shoggoth_x >= fx else -1.0
			GameState.shoggoth_stun = (3.8 if is_thermite else 2.8) if GameState.escape_active else (5.8 if is_thermite else 4.2)
			GameState.shoggoth_windup = 0.0
			GameState.shoggoth_lunging = 0.0
			GameState.shoggoth_lash_windup = 0.0
			GameState.shoggoth_lash_active = 0.0
			GameState.shoggoth_state = "STUNNED"
			GameState.shoggoth_flash = 3.0
			GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 6.0, 2.5, GameState.world_len - 2.5)
			AudioEngine.play_tekeli_li("swarm", 0.95, GameState.shoggoth_x - GameState.player_x)
			GameState.shake = maxf(GameState.shake, 0.55)
			GameState.float_text_requested.emit(fx, 2.2, "THERMITE STUN!" if is_thermite else "STUNNED!", Color(0.68, 0.95, 1.0) if is_thermite else Color(0.95, 0.41, 0.33))
		elif bool(fl["stuck"]) and GameState.shoggoth_stun <= 0.0 and absf(GameState.shoggoth_x - fx) < 14.5 and (absf(fx - GameState.player_x) > 3.8 or fy > 1.8):
			GameState.shoggoth_investigate_x = fx
			GameState.shoggoth_investigate_timer = maxf(GameState.shoggoth_investigate_timer, 4.2)
			if not bool(fl["lured_noticed"]) and absf(GameState.shoggoth_x - fx) < 11.5:
				fl["lured_noticed"] = true
				GameState.float_text_requested.emit(fx, fy + 1.4, "LURED", Color(0.95, 0.72, 0.36))

		if float(fl["timer"]) <= 0.0:
			fnode.queue_free()
			actors.flares.remove_at(i)


func _update_tendrils_and_icicles(dt: float, cur_zone: Dictionary, in_ruins: bool, is_sea: bool) -> void:
	if (GameState.chapter >= 2 or GameState.player_x > GameState.ZONE_LEN * 0.85) and not GameState.hidden_full:
		_next_tendril -= dt
		if _next_tendril <= 0.0 and actors.tendrils.size() < (4 if GameState.escape_active else 3):
			_next_tendril = randf_range(2.2, 4.0) if GameState.escape_active else (randf_range(4.8, 8.8) if in_ruins else randf_range(7.5, 12.5))
			var dir := -1 if GameState.escape_mode == "seal" else (GameState.player_dir if randf() < 0.72 else -GameState.player_dir)
			var min_x := 6.0 if GameState.chapter >= 2 else GameState.ZONE_LEN
			var tx := clampf(GameState.player_x + float(dir) * randf_range(4.2, 9.0), min_x, GameState.world_len - 2.6)
			actors.spawn_tendril(tx)

	for i in range(actors.tendrils.size() - 1, -1, -1):
		var t: Dictionary = actors.tendrils[i]
		if float(t["warn"]) > 0.0:
			t["warn"] = float(t["warn"]) - dt
		else:
			t["height"] = minf(1.0, float(t["height"]) + 3.2 * dt)
			t["life"] = float(t["life"]) - dt
			(t["node"] as Node3D).scale.y = float(t["height"])
			if not GameState.hidden_full and GameState.player_y < 0.65 and absf(float(t["x"]) - GameState.player_x) < 0.95:
				GameState.take_damage(12.0, 10.0, "-HEAT / -SAN")
			if float(t["life"]) <= 0.0:
				(t["node"] as Node3D).queue_free()
				actors.tendrils.remove_at(i)

	var is_rim := String(cur_zone.get("type", "")) == "rim"
	if (in_ruins and not is_sea and not is_rim) or GameState.escape_active:
		var arch: Dictionary = cur_zone.get("archetype", {})
		var ic_mul: float = float(arch.get("icicle_mul", 1.0))
		_next_icicle -= dt
		if _next_icicle <= 0.0:
			var base := 1.8 if String(cur_zone.get("type", "")) == "anomaly" else 3.8
			_next_icicle = randf_range(1.1, 2.2) if GameState.escape_active else (base + randf() * 2.5) * ic_mul
			var min_ix := 10.0 if GameState.escape_active else GameState.ruins_start_x + 1.2
			var ix := clampf(GameState.player_x + (randf() - 0.35) * 10.0, min_ix, GameState.world_len - 2.0)
			var close_warn := absf(ix - GameState.player_x) < 3.4
			if close_warn and GameState.callout_cd <= 0.0:
				GameState.callout_cd = 4.5
				GameState.field_thought.emit("Ice cracking directly overhead—move!", 2.0)
			actors.spawn_icicle(ix, 1.05 if close_warn else 0.78)

	for i in range(actors.icicles.size() - 1, -1, -1):
		var ic: Dictionary = actors.icicles[i]
		var inode: Node3D = ic["node"]
		if float(ic["warn"]) > 0.0:
			ic["warn"] = float(ic["warn"]) - dt
			inode.position.x = float(ic["x"]) + randf_range(-0.08, 0.08)
		else:
			ic["falling"] = true
			ic["vy"] = float(ic["vy"]) + 20.0 * dt
			ic["y"] = float(ic["y"]) - float(ic["vy"]) * dt
			inode.position = Vector3(float(ic["x"]), float(ic["y"]), 0.0)
			if not GameState.in_low_tunnel and absf(float(ic["x"]) - GameState.player_x) < 0.85 and float(ic["y"]) < GameState.player_y + 1.85 and float(ic["y"]) > GameState.player_y:
				GameState.take_damage(10.0, 6.0, "ICICLE!")
				AudioEngine.play_sfx("hit")
				actors.spawn_debris(float(ic["x"]), GameState.player_y + 1.4, Color(0.68, 0.88, 0.96), 6)
				inode.queue_free()
				actors.icicles.remove_at(i)
				continue
			if float(ic["y"]) <= 0.0:
				actors.spawn_debris(float(ic["x"]), 0.2, Color(0.68, 0.88, 0.96), 5)
				inode.queue_free()
				actors.icicles.remove_at(i)


func _move_shoggoth_step(step_dx: float, dt: float) -> void:
	var prev_x := GameState.shoggoth_x
	var next_x := clampf(prev_x + step_dx, 2.5, GameState.world_len - 2.5)
	for bh in GameState.bulkheads:
		if bool(bh["closed"]) and not bool(bh["broken"]):
			var bx: float = float(bh["x"])
			var blocked := (prev_x < bx - 1.0 and next_x >= bx - 1.35) or (prev_x > bx + 1.0 and next_x <= bx + 1.35)
			if blocked:
				next_x = bx - 1.35 if prev_x < bx else bx + 1.35
				GameState.shoggoth_lunging = 0.0
				bh["hp"] = float(bh["hp"]) - dt * 0.72
				if randf() < dt * 2.5:
					GameState.shake = maxf(GameState.shake, 0.35)
					AudioEngine.play_sfx("stone")
					actors.spawn_debris(bx, 1.6, Color(0.14, 0.17, 0.20), 5)
				if float(bh["hp"]) <= 0.0:
					bh["broken"] = true
					bh["closed"] = false
					AudioEngine.play_sfx("explosion")
					actors.spawn_debris(bx, 1.8, Color(0.14, 0.17, 0.20), 14)
					GameState.shake = maxf(GameState.shake, 0.9)
					GameState.float_text_requested.emit(bx, 2.8, "BULKHEAD SHATTERED!", Color(0.95, 0.41, 0.33))
					world_builder.refresh_prop_visuals()
				break
	GameState.shoggoth_x = next_x
	if absf(next_x - prev_x) > 0.0004:
		actors.spawn_shoggoth_trail(next_x, 0.0)


func _update_shoggoth(dt: float, in_ruins: bool) -> void:
	var diff := GameState.get_difficulty()
	var lit_beacons := 0
	if GameState.chapter == 2:
		for b in GameState.beacons:
			if b["lit"]:
				lit_beacons += 1
	elif GameState.chapter == 3:
		for p in GameState.survey_pylons:
			if bool(p["attuned"]):
				lit_beacons += 1
	var ch_mul := (1.0 + float(lit_beacons) * 0.26) if GameState.chapter >= 2 else 1.0
	var mut_mul := 1.18 if GameState.is_mutator_active("blood_echo") else 1.0
	var shog_mul: float = float(diff["shog_speed_mul"]) * ch_mul * mut_mul

	GameState.shoggoth_lash_cd = maxf(0.0, GameState.shoggoth_lash_cd - dt)
	if GameState.player_y >= 1.75 and not GameState.hidden_full:
		GameState.catwalk_linger_timer += dt
	else:
		GameState.catwalk_linger_timer = maxf(0.0, GameState.catwalk_linger_timer - dt * 2.0)

	if GameState.shoggoth_investigate_timer > 0.0:
		GameState.shoggoth_investigate_timer = maxf(0.0, GameState.shoggoth_investigate_timer - dt)

	if GameState.shoggoth_stun > 0.0:
		GameState.shoggoth_state = "STUNNED"
		GameState.shoggoth_windup = 0.0
		GameState.shoggoth_lunging = 0.0
		GameState.shoggoth_lash_windup = 0.0
		GameState.shoggoth_lash_active = 0.0
	elif in_ruins or GameState.escape_active:
		# Vertical Catwalk Lash telegraphed strike & impact resolution
		if GameState.shoggoth_lash_windup > 0.0:
			GameState.shoggoth_lash_windup -= dt
			GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 1.8)
			if GameState.shoggoth_lash_windup <= 0.0:
				GameState.shoggoth_lash_active = 0.42
				AudioEngine.play_tekeli_li("swarm", 1.05, GameState.shoggoth_lash_x - GameState.player_x)
				GameState.shake = maxf(GameState.shake, 0.48)
		elif GameState.shoggoth_lash_active > 0.0:
			GameState.shoggoth_lash_active = maxf(0.0, GameState.shoggoth_lash_active - dt)
			if absf(GameState.player_x - GameState.shoggoth_lash_x) < 1.15 and absf(GameState.player_y - GameState.shoggoth_lash_y) < 0.95 and GameState.dash_timer <= 0.0:
				GameState.take_damage(18.0, 15.0, "CATWALK GRASP!")
				GameState.shoggoth_lash_active = 0.0

		var dist_p := absf(GameState.shoggoth_x - GameState.player_x)
		var lamp_spot := GameState.lamp_on and GameState.battery > 0.0 and dist_p < 13.0 and (1 if GameState.shoggoth_x >= GameState.player_x else -1) == GameState.player_dir and not GameState.in_low_tunnel

		if GameState.hidden_full and not GameState.escape_active:
			GameState.shoggoth_windup = 0.0
			GameState.shoggoth_lunging = 0.0
			GameState.shoggoth_lash_windup = 0.0
			GameState.shoggoth_lash_active = 0.0
			if GameState.shoggoth_investigate_timer > 0.0 and absf(GameState.shoggoth_x - GameState.shoggoth_investigate_x) > 1.2:
				GameState.shoggoth_state = "INVESTIGATE"
				_move_shoggoth_step(signf(GameState.shoggoth_investigate_x - GameState.shoggoth_x) * 2.6 * float(diff["shog_speed_mul"]) * mut_mul * dt, dt)
			else:
				GameState.shoggoth_state = "STALK"
				_move_shoggoth_step(float(GameState.shoggoth_patrol_dir) * 2.1 * float(diff["shog_speed_mul"]) * mut_mul * dt, dt)
				if GameState.shoggoth_x < GameState.ruins_start_x + 2.5:
					GameState.shoggoth_patrol_dir = 1
				if GameState.shoggoth_x > GameState.gate_x - 2.5:
					GameState.shoggoth_patrol_dir = -1
			if absf(GameState.shoggoth_x - GameState.player_x) < 3.4:
				_heartbeat_timer -= dt
				if _heartbeat_timer <= 0.0:
					_heartbeat_timer = 0.72
					AudioEngine.play_sfx("heartbeat")
				if GameState.unseen_cd <= 0.0 and absf(GameState.shoggoth_x - GameState.player_x) < 1.65:
					GameState.unseen_cd = 5.5
					GameState.stealth_evades += 1
					GameState.echo = maxf(0.0, GameState.echo - 18.0)
					GameState.float_text_requested.emit(GameState.player_x, 2.3, "UNSEEN", Color(0.62, 0.78, 0.85))
		elif GameState.shoggoth_windup > 0.0:
			# 0.65s telegraphed crimson coil before striking
			GameState.shoggoth_state = "WINDUP"
			GameState.shoggoth_windup -= dt
			GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 1.5)
			if GameState.shoggoth_windup <= 0.0:
				GameState.shoggoth_state = "LUNGE"
				GameState.shoggoth_lunging = 0.62
				AudioEngine.play_tekeli_li("swarm", 1.1, GameState.shoggoth_x - GameState.player_x)
				GameState.shake = maxf(GameState.shake, 0.55)
		elif GameState.shoggoth_lunging > 0.0:
			GameState.shoggoth_state = "LUNGE"
			GameState.shoggoth_lunging -= dt
			var lunge_spd := (6.5 if GameState.escape_active else 5.6) * shog_mul
			_move_shoggoth_step(signf(GameState.player_x - GameState.shoggoth_x) * lunge_spd * dt, dt)
			if absf(GameState.shoggoth_x - GameState.player_x) < 1.4 and GameState.player_y < 1.85:
				GameState.take_damage(22.0, 18.0, "SHOGGOTH!")
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + (3.0 if GameState.player_x < GameState.shoggoth_x else -3.0), 2.5, GameState.world_len - 2.5)
				GameState.shoggoth_lunging = 0.0
		else:
			GameState.shoggoth_lunge_cd -= dt
			var hunting := GameState.escape_active or GameState.echo >= 58.0 or (dist_p < 8.5 and not GameState.in_low_tunnel) or lamp_spot
			if hunting:
				GameState.shoggoth_state = "HUNT"
				if GameState.escape_active:
					GameState.shake = maxf(GameState.shake, 0.22)
				var chase_spd := ((4.8 if GameState.escape_mode == "seal" else 3.5) if GameState.escape_active else (0.75 + (GameState.echo / 100.0) * 1.75)) * shog_mul
				if dist_p > 1.3 and GameState.shoggoth_lash_windup <= 0.0:
					_move_shoggoth_step(signf(GameState.player_x - GameState.shoggoth_x) * chase_spd * dt, dt)
				if GameState.player_y >= 1.75 and dist_p < 4.5 and GameState.catwalk_linger_timer >= 1.35 and GameState.shoggoth_lash_cd <= 0.0 and GameState.shoggoth_lash_windup <= 0.0 and GameState.shoggoth_lash_active <= 0.0:
					GameState.shoggoth_lash_windup = 0.85
					GameState.shoggoth_lash_x = GameState.player_x
					GameState.shoggoth_lash_y = GameState.player_y
					GameState.shoggoth_lash_cd = 5.6
					GameState.shoggoth_flash = 2.6
					AudioEngine.play_sfx("lash_warn")
					GameState.toast_requested.emit("SHOGGOTH LASHING CATWALK! Dash [SPACE], Drop [S+SPACE], Flash [V], or Sever [X]!", 2.4)
				elif GameState.shoggoth_lunge_cd <= 0.0 and dist_p < 11.2 and GameState.player_y < 1.85:
					GameState.shoggoth_lunge_cd = 4.8 if GameState.escape_active else maxf(3.8, 6.6 - float(lit_beacons) * 1.1)
					GameState.shoggoth_windup = 0.65
					GameState.shoggoth_state = "WINDUP"
					GameState.shoggoth_flash = 2.5
					AudioEngine.play_tekeli_li("mimic", 1.0, GameState.shoggoth_x - GameState.player_x)
					GameState.toast_requested.emit("SHOGGOTH COILING! Dash [SPACE], Flare [F], or Vault to Catwalk!", 2.2)
			elif GameState.shoggoth_investigate_timer > 0.0 and absf(GameState.shoggoth_x - GameState.shoggoth_investigate_x) > 1.2:
				GameState.shoggoth_state = "INVESTIGATE"
				_move_shoggoth_step(signf(GameState.shoggoth_investigate_x - GameState.shoggoth_x) * 2.4 * shog_mul * dt, dt)
			else:
				GameState.shoggoth_state = "STALK"
				_move_shoggoth_step(float(GameState.shoggoth_patrol_dir) * 1.8 * shog_mul * dt, dt)
				if GameState.shoggoth_x < GameState.ruins_start_x + 2.5:
					GameState.shoggoth_patrol_dir = 1
				if GameState.shoggoth_x > GameState.gate_x - 2.5:
					GameState.shoggoth_patrol_dir = -1

			if absf(GameState.shoggoth_x - GameState.player_x) < 1.4 and GameState.player_y < 1.85:
				GameState.take_damage(22.0, 18.0, "SHOGGOTH!")
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + (2.8 if GameState.player_x < GameState.shoggoth_x else -2.8), 2.5, GameState.world_len - 2.5)

	# Climax victory & Chapter II Gate Descent
	if GameState.escape_active:
		if GameState.escape_mode == "seal" and GameState.player_x < 8.4:
			GameState.trigger_ending("escape", "EXPEDITION SURVIVOR", "You outrun the collapsing basalt halls, sprint across the glacial drift back to Lake's Camp, and roar skyward into the polar gale. Seed %s sealed — %d severed." % [GameState.seed_code, GameState.kills])
			return
		if GameState.escape_mode == "open":
			if not GameState.gate_opened:
				GameState.gate_open_timer = maxf(0.0, GameState.gate_open_timer - dt)
				if GameState.gate_open_timer <= 0.0:
					GameState.gate_opened = true
					AudioEngine.play_tekeli_li("beckon", 1.0, 0.0)
					GameState.toast_requested.emit("THE FIVE-POINTED GATE HAS OPENED — STEP THROUGH!", 3.5)
			elif GameState.player_x >= GameState.gate_x - 1.1:
				GameState.enter_subterranean_sea()


func trigger_creature_clash() -> bool:
	if actors == null or actors.elder_node.is_empty():
		return false
	var et := actors.elder_node
	var cx := (float(et["x"]) + GameState.shoggoth_x) * 0.5
	GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 4.8)
	GameState.shoggoth_windup = 0.0
	GameState.shoggoth_lunging = 0.0
	GameState.shoggoth_lash_windup = 0.0
	GameState.shoggoth_lash_active = 0.0
	GameState.shoggoth_state = "STUNNED"
	GameState.shoggoth_flash = 3.2
	et["clash_timer"] = 1.8
	et["retreat"] = 5.2
	et["target_y"] = 2.35
	et["dir"] = 1 if float(et["x"]) >= GameState.shoggoth_x else -1
	var shog_push := -float(et["dir"])
	GameState.shoggoth_x = clampf(GameState.shoggoth_x + shog_push * 3.4, 2.5, GameState.world_len - 2.5)
	GameState.elder_clash_cd = 14.0
	var first_clash := GameState.creature_clashes == 0
	GameState.creature_clashes += 1
	var ins_gain := 12.0 if first_clash else 4.0
	GameState.insight = minf(100.0, GameState.insight + ins_gain)
	if first_clash:
		GameState.add_journal_note(
			"predator_clash",
			"mural",
			"ANCIENT MASTER & REBEL SERVANT",
			"+12 Insight",
			"In the pitch dark, the awakened five-winged Old One collided violently with its rebellious protoplasmic creation—fluting a piercing command chord before banking into the upper vaults."
		)
	AudioEngine.play_sfx("clash_roar")
	actors.spawn_debris(cx, 1.5, Color(0.54, 0.88, 0.96), 8)
	actors.spawn_debris(cx, 1.1, Color(0.08, 0.04, 0.06), 8)
	GameState.shake = maxf(GameState.shake, 0.72)
	GameState.float_text_requested.emit(cx, 2.8, "ANCIENT CLASH! +%d INS" % roundi(ins_gain), Color(0.76, 0.56, 1.0))
	GameState.toast_requested.emit("ELDER THING & SHOGGOTH CLASH — Predator stunned, bypass open!", 3.2)
	hud.refresh()
	return true


func _update_creatures(dt: float) -> void:
	var penguin_bypass := GameState.in_low_tunnel or GameState.player_y >= 1.85
	for pg in actors.penguin_nodes:
		pg["shriek_cd"] = maxf(0.0, float(pg["shriek_cd"]) - dt)
		var spd: float = 2.4 if float(pg["startled"]) > 0.0 else float(pg["speed"])
		if float(pg["startled"]) > 0.0:
			pg["startled"] = float(pg["startled"]) - dt
		pg["x"] = float(pg["x"]) + float(pg["dir"]) * spd * dt
		if float(pg["x"]) <= float(pg["min_x"]):
			pg["x"] = float(pg["min_x"])
			pg["dir"] = 1
		if float(pg["x"]) >= float(pg["max_x"]):
			pg["x"] = float(pg["max_x"])
			pg["dir"] = -1
		var pnode: Node3D = pg["node"]
		var hop := absf(sin(Time.get_ticks_msec() * 0.022)) * 0.28 if float(pg["startled"]) > 0.0 else 0.0
		pnode.position = Vector3(float(pg["x"]), hop, -0.35)
		pnode.rotation.y = 0.0 if int(pg["dir"]) >= 0 else PI

		if not GameState.hidden_full and not penguin_bypass and float(pg["shriek_cd"]) <= 0.0:
			var d := absf(float(pg["x"]) - GameState.player_x)
			var facing := (1 if float(pg["x"]) >= GameState.player_x else -1) == GameState.player_dir
			var lamp_flash := GameState.lamp_on and GameState.battery > 0.0 and facing and d < 4.0
			var bump := d < 1.35 and not GameState.sneaking and GameState.player_y < 0.75
			if lamp_flash or bump:
				pg["startled"] = 2.6
				pg["shriek_cd"] = 6.5
				pg["dir"] = 1 if float(pg["x"]) >= GameState.player_x else -1
				AudioEngine.play_sfx("penguin")
				GameState.emit_echo(float(pg["x"]), 30.0, 9.5)
				GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 2.2)
				GameState.float_text_requested.emit(float(pg["x"]), 2.2, "SHRIEK! +ECHO", Color(0.85, 0.90, 0.94))
				if GameState.callout_cd <= 0.0:
					GameState.callout_cd = 4.0
					GameState.field_thought.emit("Kill the headlamp [L]—my beam startled the blind bird!", 2.5)

	if not actors.elder_node.is_empty():
		var et := actors.elder_node
		et["drone_cd"] = maxf(0.0, float(et["drone_cd"]) - dt)
		et["alert"] = maxf(0.0, float(et["alert"]) - dt * 1.4)
		et["clash_timer"] = maxf(0.0, float(et.get("clash_timer", 0.0)) - dt)

		var ed := absf(float(et["x"]) - GameState.player_x)
		var desired_y := 0.0
		if float(et["retreat"]) > 0.0:
			desired_y = 2.25
		elif not GameState.hidden_full and not GameState.in_low_tunnel and GameState.player_y >= 1.65 and ed < 10.5:
			desired_y = 2.10
		elif sin(Time.get_ticks_msec() * 0.0007) > 0.65:
			desired_y = 1.95
		var prev_et_y := float(et.get("y", 0.0))
		if desired_y > 1.0 and prev_et_y < 0.25 and ed < 12.0:
			AudioEngine.play_sfx("elder_wing", -7.0)
		et["target_y"] = desired_y
		et["y"] = move_toward(prev_et_y, desired_y, 2.35 * dt)

		if float(et["retreat"]) > 0.0:
			et["retreat"] = float(et["retreat"]) - dt
			et["x"] = clampf(float(et["x"]) + float(et["dir"]) * 3.8 * dt, float(et["min_x"]), float(et["max_x"]))
		else:
			et["x"] = float(et["x"]) + float(et["dir"]) * (2.65 if float(et["alert"]) > 0.0 else 1.25) * dt
			if float(et["x"]) <= float(et["min_x"]):
				et["x"] = float(et["min_x"])
				et["dir"] = 1
			if float(et["x"]) >= float(et["max_x"]):
				et["x"] = float(et["max_x"])
				et["dir"] = -1
			var same_tier := absf(GameState.player_y - float(et["y"])) <= 1.35
			var lit := GameState.lamp_on and GameState.battery > 0.0 and ed < 8.0 and (1 if float(et["x"]) >= GameState.player_x else -1) == GameState.player_dir and same_tier
			if not GameState.hidden_full and not GameState.in_low_tunnel and same_tier and (lit or ed < 1.65):
				et["alert"] = 2.2
				et["dir"] = 1 if GameState.player_x >= float(et["x"]) else -1
				if float(et["drone_cd"]) <= 0.0:
					et["drone_cd"] = 3.2
					AudioEngine.play_sfx("elder")
					GameState.emit_echo(float(et["x"]), 12.0, 7.0)
					GameState.take_damage(4.0, 12.0, "ELDER DRONE")
					if GameState.callout_cd <= 0.0:
						GameState.callout_cd = 4.5
						GameState.field_thought.emit("Douse the headlamp [L], flash [V], or slide through the low arch culvert!", 2.4)

		for fl in actors.flares:
			if absf(float(et["x"]) - float(fl["x"])) < 5.2 and float(et["retreat"]) <= 0.0:
				et["retreat"] = 4.0
				et["dir"] = 1 if float(et["x"]) >= float(fl["x"]) else -1
				AudioEngine.play_sfx("elder")
				GameState.float_text_requested.emit(float(et["x"]), float(et["y"]) + 2.4, "REPELLED", Color(0.61, 0.90, 0.93))

		# Emergent Predator-vs-Predator Clash when Elder Thing & Shoggoth cross paths
		var shog_active := GameState.chapter >= 2 or GameState.player_x > GameState.ruins_start_x - 8.0 or GameState.escape_active
		if shog_active and GameState.elder_clash_cd <= 0.0 and GameState.shoggoth_stun <= 0.0 and absf(float(et["x"]) - GameState.shoggoth_x) < 3.2:
			trigger_creature_clash()


func _update_survival_and_ambience(dt: float, cur_zone: Dictionary, in_ruins: bool, is_sea: bool) -> void:
	var diff := GameState.get_difficulty()
	var ztype: String = String(cur_zone.get("type", ""))
	var is_rim := ztype == "rim"
	var near_stove := GameState.chapter == 1 and absf(GameState.player_x - GameState.stove_x) < 3.4
	if is_sea:
		GameState.heat = minf(100.0, GameState.heat + 0.9 * dt)
	elif near_stove:
		GameState.heat = minf(100.0, GameState.heat + 20.0 * dt)
	else:
		var arch: Dictionary = cur_zone.get("archetype", {})
		var heat_mul: float = float(arch.get("heat_mul", 1.0))
		var outdoor_mul := 1.25 if GameState.is_mutator_active("polar_night") else 1.0
		var base_drain := 0.52 if is_rim else ((0.35 * heat_mul) if in_ruins else (1.2 * outdoor_mul))
		GameState.heat = maxf(0.0, GameState.heat - base_drain * float(diff["heat_drain"]) * dt)
		if GameState.heat <= 0.0:
			GameState.trigger_ending("cold", "FROZEN IN SILENCE", "The polar gale drains the last warmth from your limbs before you can reach the stove.")
			return

	if GameState.lamp_on and GameState.battery > 0.0:
		GameState.battery = maxf(0.0, GameState.battery - 0.52 * float(diff["battery_drain"]) * dt)
		if GameState.battery <= 0.0:
			GameState.lamp_on = false
	GameState.echo = maxf(0.0, GameState.echo - 2.2 * dt)

	# First-entry solo hall archetype observation
	var arch_d: Dictionary = cur_zone.get("archetype", {})
	if not arch_d.is_empty():
		var z_idx: int = int(cur_zone["index"])
		if not GameState.visited_zones.has(z_idx):
			GameState.visited_zones[z_idx] = true
			if not GameState.hidden_full and GameState.callout_cd <= 0.0:
				GameState.callout_cd = 5.5
				GameState.field_thought.emit(String(arch_d.get("note", "")), 3.0)

	# Ambient SFX timers
	if GameState.chapter == 1 and absf(GameState.player_x - GameState.stove_x) < 8.5:
		_next_crackle -= dt
		if _next_crackle <= 0.0:
			AudioEngine.play_sfx("crackle", -10.0)
			_next_crackle = randf_range(0.5, 1.4)

	if in_ruins:
		_next_drip -= dt
		if _next_drip <= 0.0:
			AudioEngine.play_sfx("drip", -12.0, randf_range(0.85, 1.25))
			_next_drip = randf_range(2.8, 6.5)
	else:
		_next_groan -= dt
		if _next_groan <= 0.0:
			AudioEngine.play_sfx("glacier", -12.0)
			_next_groan = randf_range(8.5, 16.0)

	_next_piping -= dt
	if _next_piping <= 0.0 and (GameState.chapter >= 2 or GameState.player_x > GameState.ZONE_LEN):
		var variant := "swarm" if (GameState.echo > 65.0 or GameState.escape_active) else ("mimic" if in_ruins else "beckon")
		AudioEngine.play_tekeli_li(variant, 0.95 if (in_ruins or GameState.escape_active) else 0.6, GameState.shoggoth_x - GameState.player_x)
		_next_piping = randf_range(4.5, 7.5) if GameState.escape_active else (randf_range(11.0, 19.0) if in_ruins else randf_range(18.0, 28.0))


func _trigger_dash() -> void:
	if GameState.dash_cd > 0.0:
		return
	if not GameState.player_grounded:
		if GameState.air_dash_used:
			return
		GameState.air_dash_used = true
		GameState.player_vy = maxf(GameState.player_vy, 1.8)
	GameState.slide_timer = 0.0
	GameState.dash_dir = GameState.player_dir
	GameState.dash_timer = 0.20
	GameState.dash_cd = 0.85
	GameState.player_vx = float(GameState.dash_dir) * 15.2
	GameState.invuln = maxf(GameState.invuln, 0.26)
	GameState.heat = maxf(0.0, GameState.heat - 1.6)
	AudioEngine.play_sfx("dash")
	var in_ruins := bool(GameState.get_current_zone().get("indoor", false))
	var puff_col := Color(0.68, 0.80, 0.88) if not in_ruins else Color(0.26, 0.29, 0.32)
	actors.spawn_debris(GameState.player_x - float(GameState.dash_dir) * 0.3, GameState.player_y + 0.15, puff_col, 5)
	GameState.emit_echo(GameState.player_x, 5.0, 3.8)


func _swing_pick() -> void:
	if GameState.swing_cd > 0.0:
		return
	GameState.swing_timer = 0.2
	GameState.swing_cd = 0.34
	GameState.player_vx = clampf(GameState.player_vx + float(GameState.player_dir) * 2.6, -9.5, 9.5)
	AudioEngine.play_sfx("swing")
	var hit_x := GameState.player_x + float(GameState.player_dir) * 1.65
	var hit := false

	for i in range(GameState.ice_walls.size() - 1, -1, -1):
		var w: Dictionary = GameState.ice_walls[i]
		if absf(float(w["x"]) - hit_x) < 2.2:
			var wall_dmg := (2.2 if GameState.pick_tempered else 1.0) if GameState.has_pickaxe else 0.35
			w["hp"] = float(w["hp"]) - wall_dmg
			hit = true
			AudioEngine.play_sfx("hit")
			actors.spawn_debris(float(w["x"]), 1.6, Color(0.56, 0.82, 0.94), 6)
			if float(w["hp"]) <= 0.0:
				var wx: float = float(w["x"])
				GameState.ice_walls.remove_at(i)
				actors.spawn_debris(wx, 1.8, Color(0.62, 0.88, 0.98), 14)
				world_builder.refresh_prop_visuals()
				GameState.float_text_requested.emit(wx, 2.2, "ICE SHATTERED", Color(0.79, 0.93, 0.97))
			else:
				GameState.float_text_requested.emit(float(w["x"]), 2.0, "CRACK ([C] BLAST)" if GameState.charges > 0 else "CRACK", Color(0.66, 0.86, 0.91))

	for i in range(actors.tendrils.size() - 1, -1, -1):
		var t: Dictionary = actors.tendrils[i]
		if absf(float(t["x"]) - hit_x) < 2.1:
			t["hp"] = float(t["hp"]) - (2.0 if GameState.has_pickaxe else 1.0)
			hit = true
			AudioEngine.play_sfx("hit")
			if float(t["hp"]) <= 0.0:
				var tx: float = float(t["x"])
				(t["node"] as Node3D).queue_free()
				actors.tendrils.remove_at(i)
				actors.spawn_debris(tx, 1.0, Color(0.08, 0.05, 0.06), 7)
				GameState.kills += 1
				GameState.echo = maxf(0.0, GameState.echo - 6.0)
				GameState.float_text_requested.emit(tx, 1.8, "SEVERED", Color(0.87, 0.89, 0.87))

	# Sever vertical Shoggoth CATWALK_LASH pseudopod from an elevated catwalk!
	if (GameState.shoggoth_lash_windup > 0.0 or GameState.shoggoth_lash_active > 0.0) and absf(GameState.shoggoth_lash_x - hit_x) < 2.45 and GameState.player_y >= 1.45:
		var lx := GameState.shoggoth_lash_x
		var ly := GameState.shoggoth_lash_y
		GameState.shoggoth_lash_windup = 0.0
		GameState.shoggoth_lash_active = 0.0
		GameState.shoggoth_lash_cd = 6.5
		GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 3.8)
		GameState.shoggoth_state = "STUNNED"
		GameState.kills += 1
		AudioEngine.play_sfx("hit")
		actors.spawn_debris(lx, ly + 0.4, Color(0.08, 0.04, 0.06), 10)
		GameState.float_text_requested.emit(lx, ly + 1.1, "LASH SEVERED!", Color(0.95, 0.41, 0.33))
		hit = true

	for i in range(actors.icicles.size() - 1, -1, -1):
		var ic: Dictionary = actors.icicles[i]
		if bool(ic["falling"]) and absf(float(ic["x"]) - hit_x) < 2.0 and float(ic["y"]) < 2.8:
			AudioEngine.play_sfx("hit")
			actors.spawn_debris(float(ic["x"]), float(ic["y"]), Color(0.72, 0.90, 0.98), 8)
			GameState.float_text_requested.emit(float(ic["x"]), 2.0, "SHATTER", Color(0.87, 0.89, 0.87))
			(ic["node"] as Node3D).queue_free()
			actors.icicles.remove_at(i)
			hit = true

	if absf(GameState.shoggoth_x - hit_x) < 2.6 and GameState.player_y < 1.85 and GameState.shoggoth_stun <= 0.0:
		var push := 1.0 if GameState.shoggoth_x >= GameState.player_x else -1.0
		GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 2.5, 2.5, GameState.world_len - 2.5)
		GameState.shoggoth_flash = 2.0
		GameState.shake = 0.5
		AudioEngine.play_sfx("hit")
		GameState.float_text_requested.emit(GameState.shoggoth_x, 2.4, "REPELLED", Color(0.95, 0.41, 0.33))
		hit = true

	if not actors.elder_node.is_empty() and absf(float(actors.elder_node["x"]) - hit_x) < 2.5 and absf(float(actors.elder_node.get("y", 0.0)) - GameState.player_y) < 1.45 and float(actors.elder_node["retreat"]) <= 0.0:
		actors.elder_node["retreat"] = 3.2
		actors.elder_node["dir"] = 1 if float(actors.elder_node["x"]) >= GameState.player_x else -1
		AudioEngine.play_sfx("elder")
		GameState.float_text_requested.emit(float(actors.elder_node["x"]), GameState.player_y + 2.4, "DRIVEN BACK", Color(0.61, 0.90, 0.93))
		hit = true

	if hit:
		GameState.hit_stop = 0.038
		GameState.shake = maxf(GameState.shake, 0.36)
		GameState.emit_echo(hit_x, 7.0, 4.8)


func _throw_flare() -> void:
	var use_thermite := GameState.thermite_flares > 0
	if not use_thermite and GameState.flares <= 0:
		GameState.toast_requested.emit("No flares left!", 2.2)
		return
	if use_thermite:
		GameState.thermite_flares -= 1
	else:
		GameState.flares -= 1
	GameState.throw_timer = 0.3
	actors.spawn_flare(GameState.player_x + float(GameState.player_dir) * 0.5, GameState.player_dir, NAN, NAN, NAN, use_thermite)
	GameState.shake = maxf(GameState.shake, 0.35)
	AudioEngine.play_sfx("flare")
	GameState.emit_echo(GameState.player_x, 12.0, 7.5)


func trigger_camera_flash() -> Dictionary:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
		return {"fired": false, "reason": "paused"}
	if GameState.camera_cd > 0.0:
		return {"fired": false, "reason": "cooldown"}
	if GameState.flashbulbs <= 0:
		GameState.toast_requested.emit("No magnesium flashbulbs left! Craft more at a Workbench.", 2.5)
		return {"fired": false, "reason": "empty"}

	GameState.flashbulbs -= 1
	GameState.camera_cd = 1.10
	GameState.camera_flash_timer = 0.48
	GameState.shake = maxf(GameState.shake, 0.32)
	AudioEngine.play_sfx("camera_flash")
	actors.spawn_camera_flash(GameState.player_x, GameState.player_y, GameState.player_dir)
	GameState.emit_echo(GameState.player_x, 18.0, 8.6)

	var stunned_shog := false
	var repelled_elder := false
	var shog_vis := GameState.chapter >= 2 or GameState.player_x > GameState.ruins_start_x - 10.0 or GameState.escape_active or GameState.shoggoth_windup > 0.0 or GameState.shoggoth_lash_windup > 0.0
	var dx_shog := GameState.shoggoth_x - GameState.player_x
	if shog_vis and absf(dx_shog) <= 9.2 and (dx_shog * float(GameState.player_dir) >= -1.8):
		stunned_shog = true
		var push := 1.0 if dx_shog >= 0.0 else -1.0
		GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 2.5 if GameState.escape_active else 3.6)
		GameState.shoggoth_windup = 0.0
		GameState.shoggoth_lunging = 0.0
		GameState.shoggoth_lash_windup = 0.0
		GameState.shoggoth_lash_active = 0.0
		GameState.shoggoth_state = "STUNNED"
		GameState.shoggoth_flash = 3.0
		GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 3.2, 2.5, GameState.world_len - 2.5)
		AudioEngine.play_tekeli_li("swarm", 0.9, dx_shog)
		GameState.float_text_requested.emit(GameState.shoggoth_x, 2.4, "FLASH-BLINDED!", Color(0.94, 0.97, 1.0))

	if not actors.elder_node.is_empty():
		var et := actors.elder_node
		var dx_et := float(et["x"]) - GameState.player_x
		if absf(dx_et) <= 9.2 and (dx_et * float(GameState.player_dir) >= -1.8):
			repelled_elder = true
			et["retreat"] = maxf(float(et["retreat"]), 4.4)
			et["dir"] = 1 if dx_et >= 0.0 else -1
			AudioEngine.play_sfx("elder")
			GameState.float_text_requested.emit(float(et["x"]), float(et.get("y", 0.0)) + 2.4, "FLASH-REPELLED", Color(0.86, 0.96, 1.0))

	var subj := _identify_photo_subject(shog_vis)
	var plate_id := ""
	var new_plate := false
	if not subj.is_empty():
		plate_id = String(subj["id"])
		var p_title := String(subj["title"])
		var p_motif := String(subj["motif"])
		var p_caption := String(subj["caption"])
		var p_gain := float(subj["insight"])
		new_plate = GameState.record_photo_plate(plate_id, p_title, p_motif, p_caption)
		if new_plate:
			GameState.insight = minf(100.0, GameState.insight + p_gain)
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.45, "PLATE EXPOSED! +%d INS" % roundi(p_gain), Color(0.94, 0.97, 1.0))
			GameState.toast_requested.emit("EXPOSED PLATE: %s (+%d Insight — view in Journal [TAB])" % [p_title, roundi(p_gain)], 3.4)
		else:
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.35, "PLATE ON FILE", Color(0.75, 0.84, 0.90))

	hud.refresh()
	return {
		"fired": true,
		"stunned_shoggoth": stunned_shog,
		"repelled_elder": repelled_elder,
		"plate_id": plate_id,
		"new_plate": new_plate,
	}


func _identify_photo_subject(shog_vis: bool) -> Dictionary:
	var dir_f := float(GameState.player_dir)
	var shog_in_frame := shog_vis and absf(GameState.shoggoth_x - GameState.player_x) <= 9.5 and ((GameState.shoggoth_x - GameState.player_x) * dir_f >= -1.8)
	var et_in_frame := false
	if not actors.elder_node.is_empty():
		var edx := float(actors.elder_node["x"]) - GameState.player_x
		et_in_frame = absf(edx) <= 9.5 and (edx * dir_f >= -1.8)

	if shog_in_frame and et_in_frame:
		return {
			"id": "plate_clash",
			"title": "THE ANCIENT REBELLION",
			"motif": "clash",
			"insight": 20.0,
			"caption": "Silver-gelatin flash plate capturing a winged Old One clashing mid-vault with a surging mass of crimson-eyed Shoggoth protoplasm.",
		}
	if shog_in_frame:
		return {
			"id": "plate_shoggoth",
			"title": "PROTOPLASMIC HORROR",
			"motif": "shoggoth",
			"insight": 16.0,
			"caption": "High-contrast magnesium exposure freezing a fifteen-foot wall of iridescent black slime studded with tracking eyes.",
		}
	if et_in_frame:
		return {
			"id": "plate_elder",
			"title": "AWAKENED OLD ONE",
			"motif": "elder",
			"insight": 16.0,
			"caption": "Five membranous wings spread across the cyclopean vault—living proof that Lake's forty-million-year specimens were only dormant.",
		}
	if GameState.chapter == 3:
		for p in GameState.survey_pylons:
			var pdx := float(p["x"]) - GameState.player_x
			if absf(pdx) <= 8.5 and (pdx * dir_f >= -2.0):
				return {
					"id": "plate_violet_rim",
					"title": "THE VIOLET MIRAGE",
					"motif": "rim",
					"insight": 18.0,
					"caption": "Beyond the shattered Astral Survey Pylon rise monolithic black pinnacles split by forks of non-Euclidean violet lightning.",
				}

	var best_h: Dictionary = {}
	var best_d := 8.2
	for h in GameState.hotspots:
		var hdx := float(h["x"]) - GameState.player_x
		if absf(hdx) < best_d and (hdx * dir_f >= -1.5):
			var k: String = String(h.get("kind", ""))
			if k in ["specimen", "mural", "gate", "beacon", "elder_tablet"]:
				best_d = absf(hdx)
				best_h = h
	if not best_h.is_empty():
		var hk: String = String(best_h["kind"])
		match hk:
			"specimen":
				return {
					"id": "plate_specimen",
					"title": "SPECIMEN NO. 4 TARP",
					"motif": "specimen",
					"insight": 14.0,
					"caption": "Radiate crinoid barrel torso resting on glacial ice at Lake's forward excavation site.",
				}
			"mural":
				return {
					"id": "plate_mural",
					"title": "CYCLOPEAN STAR-RELIEF",
					"motif": "mural",
					"insight": 14.0,
					"caption": "Raking magnesium flash reveals deep five-pointed bas-reliefs chronicling the rise and fall of the polar metropolis.",
				}
			"gate":
				return {
					"id": "plate_gate",
					"title": "FIVE-POINTED BASALT VALVE",
					"motif": "gate",
					"insight": 14.0,
					"caption": "Concentric stone star-rings sealing the abyssal descent beneath the fifty-million-year citadel.",
				}
			"beacon":
				return {
					"id": "plate_beacon",
					"title": "SUBTERRANEAN SEA BEACON",
					"motif": "beacon",
					"insight": 15.0,
					"caption": "Bipyramidal phosphorescent crystal obelisk standing watch along the warm sunless ocean.",
				}
			"elder_tablet":
				return {
					"id": "plate_tablet",
					"title": "UPPER VAULT STAR-CHART",
					"motif": "mural",
					"insight": 15.0,
					"caption": "Inverted celestial cartography recovered from an elevated five-sided gallery.",
				}

	if GameState.chapter == 1 and GameState.player_x < 15.5:
		return {
			"id": "plate_ski_plane",
			"title": "WRECKED 1931 SKI-PLANE",
			"motif": "plane",
			"insight": 12.0,
			"caption": "Ice-sheared fuselage at Lake's Camp silhouetted against the distant cyclopean Elder skyline.",
		}
	return {}


func craft_workbench_item(recipe: String) -> bool:
	match recipe:
		"thermite":
			if GameState.flares < 1 or GameState.flasks < 1 or GameState.thermite_flares >= 4:
				GameState.toast_requested.emit("Requires 1 Flare + 1 Kerosene Flask (max 4 Thermite).", 2.4)
				return false
			GameState.flares -= 1
			GameState.flasks -= 1
			GameState.thermite_flares += 1
			GameState.crafts_completed += 1
			AudioEngine.play_sfx("workbench_craft")
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "+1 THERMITE FLARE [F]", Color(0.68, 0.95, 1.0))
			hud.refresh()
			return true
		"flashbulbs":
			if GameState.battery < 20.0 or GameState.flashbulbs >= 8:
				GameState.toast_requested.emit("Requires at least 20% Battery (max 8 Flashbulbs).", 2.4)
				return false
			GameState.battery = maxf(5.0, GameState.battery - 15.0)
			GameState.flashbulbs = mini(8, GameState.flashbulbs + 2)
			GameState.crafts_completed += 1
			AudioEngine.play_sfx("workbench_craft")
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "+2 FLASHBULBS [V]", Color(0.94, 0.97, 1.0))
			hud.refresh()
			return true
		"charge":
			if GameState.flares < 1 or GameState.flasks < 1:
				GameState.toast_requested.emit("Requires 1 Flare + 1 Kerosene Flask.", 2.4)
				return false
			GameState.flares -= 1
			GameState.flasks -= 1
			GameState.charges += 1
			GameState.crafts_completed += 1
			AudioEngine.play_sfx("workbench_craft")
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "+1 BLASTING CHARGE [C]", Color(1.0, 0.60, 0.41))
			hud.refresh()
			return true
		"temper_pick":
			if not GameState.has_pickaxe or GameState.pick_tempered or GameState.flasks < 1:
				GameState.toast_requested.emit("Requires Ice Pick & 1 Kerosene Flask.", 2.4)
				return false
			GameState.flasks -= 1
			GameState.pick_tempered = true
			GameState.crafts_completed += 1
			AudioEngine.play_sfx("workbench_craft")
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.35, "ICE PICK TEMPERED! (2X BREACH)", Color(0.95, 0.78, 0.36))
			hud.refresh()
			return true
	return false


func _on_workbench_craft(recipe: String, title: String, is_stove: bool) -> void:
	craft_workbench_item(recipe)
	_open_workbench_modal(title, is_stove)


func _open_workbench_modal(title: String, is_stove: bool) -> void:
	var pick_status := "TEMPERED (2x breach & wider mantle)" if GameState.pick_tempered else ("Ready to temper" if GameState.has_pickaxe else "Not yet recovered")
	var intro := "Warm kerosene heat restores core temperature and tops up your headlamp battery. Checkpoint saved.\n\n" if is_stove else "A 1931 Miskatonic field vice, brass blowtorch, and reagent tin allow on-site expedition tinkering.\n\n"
	var inv := "Stock: %d Flares · %d Thermite · %d Flasks · %d Charges · %d Flashbulbs · %d%% Battery\nIce Pick: %s" % [
		GameState.flares,
		GameState.thermite_flares,
		GameState.flasks,
		GameState.charges,
		GameState.flashbulbs,
		roundi(GameState.battery),
		pick_status,
	]
	var choices: Array = []
	if GameState.flares >= 1 and GameState.flasks >= 1 and GameState.thermite_flares < 4:
		choices.append({
			"label": "Bind Cyan-White Thermite Flare (1 Flare + 1 Flask -> +1 Long-Burn Warming Flare)",
			"action": _on_workbench_craft.bind("thermite", title, is_stove),
		})
	if GameState.battery >= 20.0 and GameState.flashbulbs < 8:
		choices.append({
			"label": "Charge Magnesium Flashbulbs (-15% Battery -> +2 Camera Flashbulbs [V])",
			"action": _on_workbench_craft.bind("flashbulbs", title, is_stove),
		})
	if GameState.flares >= 1 and GameState.flasks >= 1:
		choices.append({
			"label": "Rig Improvised Blasting Charge (1 Flare + 1 Flask -> +1 Charge [C])",
			"action": _on_workbench_craft.bind("charge", title, is_stove),
		})
	if GameState.has_pickaxe and not GameState.pick_tempered and GameState.flasks >= 1:
		choices.append({
			"label": "Temper & Sharpen Ice Pick (1 Flask -> 2x Ice Breach & Wider Mantle Reach)",
			"action": _on_workbench_craft.bind("temper_pick", title, is_stove),
		})
	choices.append({"label": "Step Away from Workbench", "subtle": true, "action": modals.close_log})
	var tag := "Heat 100% · Battery +40% · Saved" if is_stove else "1931 Field Tinkering"
	modals.open_log(title, intro + inv, tag, choices)


func _use_flask() -> void:
	if GameState.flasks <= 0:
		GameState.toast_requested.emit("No kerosene flasks left!", 2.0)
		return
	GameState.flasks -= 1
	GameState.heat = minf(100.0, GameState.heat + 45.0)
	GameState.battery = minf(100.0, GameState.battery + 50.0)
	AudioEngine.play_sfx("flask")
	GameState.float_text_requested.emit(GameState.player_x, 2.3, "+45 HEAT · +50% BAT", Color(0.95, 0.72, 0.36))
	hud.refresh()


func _plant_charge() -> void:
	if GameState.charges <= 0:
		GameState.toast_requested.emit("No blasting charges left!", 2.0)
		return
	GameState.charges -= 1
	var cx := GameState.player_x + float(GameState.player_dir) * 0.85
	actors.spawn_charge(cx)
	AudioEngine.play_sfx("brass")
	GameState.float_text_requested.emit(cx, 1.2, "FUSE LIT — CLEAR OUT!", Color(1.0, 0.60, 0.41))
	hud.refresh()


func _detonate_charge(cx: float, surf_y: float = 0.0) -> void:
	AudioEngine.play_sfx("explosion")
	GameState.hit_stop = 0.055
	GameState.shake = maxf(GameState.shake, 1.45)
	GameState.emit_echo(cx, 32.0, 12.5)
	GameState.blast_detonated.emit(cx)
	actors.spawn_scorch_mark(cx, surf_y, 1.15)

	for i in range(GameState.ice_walls.size() - 1, -1, -1):
		if absf(float(GameState.ice_walls[i]["x"]) - cx) < 6.0:
			var iwx: float = float(GameState.ice_walls[i]["x"])
			actors.spawn_debris(iwx, 1.8, Color(0.62, 0.88, 0.98), 16)
			GameState.float_text_requested.emit(iwx, 2.3, "BREACHED!", Color(0.79, 0.93, 0.97))
			GameState.ice_walls.remove_at(i)

	for sw in GameState.secret_walls:
		if bool(sw["cracked"]) and absf(float(sw["x"]) - cx) < 6.2:
			sw["cracked"] = false
			sw["looted"] = true
			actors.spawn_debris(float(sw["x"]), 1.6, Color(0.18, 0.16, 0.14), 14)
			GameState.flares = mini(5, GameState.flares + 1)
			GameState.flasks += 1
			GameState.insight = minf(100.0, GameState.insight + 15.0)
			GameState.float_text_requested.emit(float(sw["x"]), 2.4, "SECRET CACHE! +FLARE +FLASK", Color(0.95, 0.72, 0.36))
			var body := "Behind the fractured basalt slab lies a sealed bronze canister from an earlier age—along with a dry flare, kerosene flask, and star-etched wax tablets.\n\n(+1 Flare · +1 Flask [Q] · +15 Insight)"
			GameState.add_journal_note("secret_cache", "note", "SECRET MASONRY CACHE", "+15 Insight", body)
			modals.open_log("SECRET MASONRY CACHE", body, "Hidden Chamber", [])

	for i in range(actors.tendrils.size() - 1, -1, -1):
		if absf(float(actors.tendrils[i]["x"]) - cx) < 7.0:
			(actors.tendrils[i]["node"] as Node3D).queue_free()
			actors.tendrils.remove_at(i)
			GameState.kills += 1

	if absf(GameState.shoggoth_x - cx) < 8.8:
		var push := 1.0 if GameState.shoggoth_x >= cx else -1.0
		GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 8.5, 2.5, GameState.world_len - 2.5)
		GameState.shoggoth_stun = 6.5
		GameState.shoggoth_windup = 0.0
		GameState.shoggoth_lunging = 0.0
		GameState.shoggoth_lash_windup = 0.0
		GameState.shoggoth_lash_active = 0.0
		GameState.shoggoth_state = "STUNNED"
		GameState.shoggoth_flash = 3.5
		AudioEngine.play_tekeli_li("swarm", 1.1, GameState.shoggoth_x - GameState.player_x)
		GameState.float_text_requested.emit(GameState.shoggoth_x, 2.5, "BLAST STUNNED!", Color(1.0, 0.55, 0.40))

	if absf(GameState.player_x - cx) < 1.65 and absf(GameState.player_y - surf_y) < 1.80:
		GameState.take_damage(18.0, 6.0, "BLAST!")

	world_builder.refresh_prop_visuals()
	hud.refresh()


func interact(h: Dictionary) -> void:
	if h.is_empty() or GameState.is_menu_paused() or GameState.ended:
		return
	var hid: String = h["id"]
	var kind: String = h.get("kind", "")

	match kind:
		"stove":
			GameState.heat = 100.0
			GameState.battery = minf(100.0, GameState.battery + 40.0)
			GameState.save_run("Lake's Camp Stove")
			AudioEngine.play_sfx("flask")
			GameState.float_text_requested.emit(GameState.player_x, 2.3, "+HEAT · +BAT · SAVED", Color(0.72, 0.52, 0.24))
			hud.refresh()
			_open_workbench_modal("LAKE'S CAMP · STOVE & WORKBENCH", true)
		"workbench":
			GameState.heat = minf(100.0, GameState.heat + 18.0)
			GameState.save_run(String(h.get("label", "Field Workbench")))
			AudioEngine.play_sfx("brass")
			hud.refresh()
			_open_workbench_modal(String(h.get("label", "FIELD WORKBENCH")).to_upper(), false)
		"flask":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.flasks += 1
			AudioEngine.play_sfx("flask")
			GameState.float_text_requested.emit(float(h["x"]), 2.0, "+1 KEROSENE FLASK [Q]", Color(0.95, 0.72, 0.36))
			world_builder.refresh_prop_visuals()
			hud.refresh()
		"charge":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.charges += 1
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), 2.0, "+1 BLASTING CHARGE [C]", Color(1.0, 0.54, 0.45))
			world_builder.refresh_prop_visuals()
			hud.refresh()
		"upper_flare":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.flares = mini(5, GameState.flares + 2)
			GameState.insight = minf(100.0, GameState.insight + 6.0)
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.2)) + 1.25, "+2 FLARES · +6 INS", Color(0.95, 0.41, 0.33))
			world_builder.refresh_prop_visuals()
			hud.refresh()
		"upper_charge":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.charges += 1
			GameState.flares = mini(5, GameState.flares + 1)
			GameState.battery = minf(100.0, GameState.battery + 25.0)
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.3)) + 1.25, "+1 CHARGE [C] · +1 FLARE", Color(1.0, 0.60, 0.41))
			world_builder.refresh_prop_visuals()
			hud.refresh()
		"elder_tablet":
			var t_title: String = String(h.get("title", "STAR-ETCHED BASALT TABLET"))
			var t_text: String = String(h.get("text", "Incised star-diagrams record elevated five-sided galleries above the shoggoth hauling-pits."))
			if GameState.crates_looted.has(hid):
				modals.open_log(t_title, t_text, "Transcribed", [])
				return
			GameState.crates_looted[hid] = true
			GameState.insight = minf(100.0, GameState.insight + 20.0)
			GameState.flares = mini(5, GameState.flares + 1)
			AudioEngine.play_sfx("elder")
			GameState.add_journal_note(hid, "mural", t_title, "+20 Insight", t_text)
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.3)) + 1.35, "+20 INSIGHT · +1 FLARE", Color(0.61, 0.90, 0.93))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.open_log(t_title, "%s\n\n(+20 Insight · +1 Crimson Flare)" % t_text, "Upper Gallery Lore", [])
		"crate":
			if GameState.crates_looted.has(hid):
				modals.open_log(String(h["label"]), "Already emptied.", "", [])
				return
			GameState.crates_looted[hid] = true
			GameState.flares = mini(5, GameState.flares + 1)
			GameState.battery = minf(100.0, GameState.battery + 30.0)
			var bonus := "+1 FLARE"
			if hid == "crate_ridge":
				GameState.flasks += 1
				bonus = "+1 FLARE · +1 FLASK [Q]"
			elif hid == "crate_anom" or hid == "crate_sea":
				GameState.charges += 1
				bonus = "+1 FLARE · +1 CHARGE [C]"
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), 2.1, bonus, Color(0.95, 0.41, 0.33))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			if hid == "crate_sea":
				modals.open_log("MISKATONIC DROP KIT", "Waterproof tin sealed against the warm subterranean spray—dry crimson flares and an intact blasting charge.", bonus, [])
			elif GameState.logs_read < GameState.LAKE_LOGS.size():
				var idx := GameState.logs_read
				GameState.logs_read += 1
				var note: String = GameState.LAKE_LOGS[idx]
				GameState.add_journal_note("lake_log_%d" % idx, "note", "RECOVERED FIELD NOTE (%d/4)" % (idx + 1), "Lake", note)
				modals.open_log("RECOVERED FIELD NOTE", note, bonus, [])
		"sled":
			if GameState.has_pickaxe:
				modals.open_log("WRECKED SLED", "Splintered ash runners half-buried in hard snow.", "", [])
				return
			GameState.has_pickaxe = true
			GameState.charges += 1
			AudioEngine.play_sfx("hit")
			GameState.float_text_requested.emit(float(h["x"]), 2.2, "ICE PICK · +1 CHARGE", Color(0.87, 0.89, 0.87))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.open_log("WRECKED SLED · ICE PICK & DYNAMITE", "Recovered Lake's tempered steel ice pick and a bundled blasting charge.\n\nPress [X] to swing the pick. Jump [W] near elevated ledges to hook and mantle upward. Press [V] to fire your 1931 Flash Camera, or hold [F] / [C] to aim throws.", "Ice Pick + Mantle + Charge", [])
		"specimen":
			if GameState.has_specimen_notes:
				modals.open_log("ELDER SPECIMEN", "Already cataloged in your Field Journal.", "", [])
				return
			modals.open_log("THAWED ELDER SPECIMEN", "Six-foot radial organism with five ridged wings. Studying its nerves reveals the gate's locking symmetry.", "", [
				{"label": "Catalog Anatomy (+25 Insight, -8 San)", "danger": true, "action": _on_catalog_specimen.bind(float(h["x"]))},
				{"label": "Leave it covered", "subtle": true, "action": modals.close_log},
			])
		"mural":
			var m_idx: int = int(h["mural_idx"])
			var romans := ["I", "II", "III"]
			var rom: String = romans[m_idx] if m_idx < 3 else "I"
			var lore: Dictionary = h["lore"]
			var glyph: String = String(h["glyph"])
			if GameState.murals_decoded.has(hid):
				modals.open_log(String(h["label"]), "%s\n\n[DECODED · SEAL %s: %s]" % [lore["text"], rom, glyph], "", [])
				return
			if not GameState.has_pickaxe:
				modals.open_log(String(h["label"]), "Frozen behind thick frost. Recover the Ice Pick from the wrecked sled first.", "", [])
				return
			modals.open_mural_rubbing(h, _complete_mural_decode.bind(h))
		"gate":
			if GameState.escape_active:
				return
			if GameState.murals_decoded.size() < 2 and not GameState.has_specimen_notes:
				modals.open_log("FIVE-POINTED GATE", "Decode at least 2 murals (or catalog the Elder Specimen + 1 mural) to understand the star lock.", "", [])
				return
			if not GameState.gate_unlocked:
				_open_star_lock_dial()
			else:
				_open_gate_decision()
		"beacon":
			var b_idx: int = int(h["beacon_idx"])
			if b_idx < 0 or b_idx >= GameState.beacons.size() or bool(GameState.beacons[b_idx]["lit"]):
				return
			GameState.beacons[b_idx]["lit"] = true
			GameState.hit_stop = 0.04
			GameState.insight = minf(100.0, GameState.insight + 15.0)
			GameState.sanity = minf(100.0, GameState.sanity + 10.0)
			GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 3.8)
			AudioEngine.play_sfx("beacon")
			world_builder.refresh_prop_visuals()
			var lit_count := 0
			for b in GameState.beacons:
				if b["lit"]:
					lit_count += 1
			GameState.float_text_requested.emit(float(h["x"]), 3.0, "BEACON %d/3 LIT" % lit_count, Color(0.61, 0.90, 0.93))
			if lit_count >= 3:
				if GameState.insight >= 95.0:
					modals.open_log("ABYSSAL PIER · ALL BEACONS LIT", "Cyan fire drives the Shoggoth beneath the black tide. With full expedition insight, an ancient western stair rises above the cavern toward the Violet Rim.", "Chapter III Unlocked", [
						{"label": "Hold the Beacons & Stand Watch (Light on the Abyss)", "action": _on_beacon_ending_watch},
						{"label": "Ascend the Western Stair to the Violet Rim (Chapter III)", "danger": true, "action": _on_ascend_violet_rim},
					])
				else:
					_on_beacon_ending_watch()
			else:
				GameState.shoggoth_flash = 2.6
				AudioEngine.play_tekeli_li("swarm", 0.9, GameState.shoggoth_x - GameState.player_x)
				var rem := 3 - lit_count
				GameState.field_thought.emit("%d beacon%s left—the Shoggoth is surging faster!" % [rem, "" if rem == 1 else "s"], 2.8)
			hud.refresh()
		"pylon":
			var p_idx: int = int(h.get("pylon_idx", -1))
			if p_idx < 0 or p_idx >= GameState.survey_pylons.size() or bool(GameState.survey_pylons[p_idx]["attuned"]):
				return
			GameState.survey_pylons[p_idx]["attuned"] = true
			GameState.hit_stop = 0.04
			GameState.insight = minf(100.0, GameState.insight + 10.0)
			GameState.sanity = minf(100.0, GameState.sanity + 10.0)
			GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 3.6)
			GameState.shoggoth_lash_windup = 0.0
			GameState.shoggoth_lash_active = 0.0
			GameState.mirage_flash = 1.0
			AudioEngine.play_sfx("beacon")
			AudioEngine.play_sfx("mirage_thunder", -6.0)
			world_builder.refresh_prop_visuals()
			var att_count := 0
			for p in GameState.survey_pylons:
				if bool(p["attuned"]):
					att_count += 1
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 0.0)) + 2.8, "ASTRAL PYLON %d/3" % att_count, Color(0.78, 0.56, 1.0))
			if att_count >= 3:
				_on_beacon_ending_insight()
			else:
				GameState.shoggoth_flash = 2.6
				var rem_p := 3 - att_count
				GameState.field_thought.emit("%d Astral Pylon%s remaining along the shattered sky-bridges!" % [rem_p, "" if rem_p == 1 else "s"], 2.8)
			hud.refresh()
		"bulkhead_lever":
			var bh_idx: int = int(h.get("bulkhead_idx", -1))
			if bh_idx < 0 or bh_idx >= GameState.bulkheads.size():
				return
			var bh: Dictionary = GameState.bulkheads[bh_idx]
			if bool(bh["closed"]) or bool(bh["broken"]):
				return
			bh["closed"] = true
			bh["timer"] = 11.0
			bh["hp"] = 3.0
			GameState.bulkheads_sealed += 1
			AudioEngine.play_sfx("stone")
			GameState.shake = maxf(GameState.shake, 0.42)
			GameState.emit_echo(float(bh["x"]), 10.0, 6.5)
			actors.spawn_debris(float(bh["x"]), 0.6, Color(0.14, 0.17, 0.20), 8)
			GameState.float_text_requested.emit(float(bh["x"]), 2.6, "BULKHEAD SEALED (11S)", Color(0.95, 0.72, 0.36))
			if GameState.callout_cd <= 0.0:
				GameState.callout_cd = 4.5
				GameState.field_thought.emit("That basalt slab won't hold it forever—keep moving!", 2.6)
			world_builder.refresh_prop_visuals()
			hud.refresh()


func _complete_mural_decode(h: Dictionary) -> void:
	var hid: String = String(h["id"])
	if GameState.murals_decoded.has(hid):
		return
	var m_idx: int = int(h["mural_idx"])
	var romans := ["I", "II", "III"]
	var rom: String = romans[m_idx] if m_idx < 3 else "I"
	var lore: Dictionary = h["lore"]
	var glyph: String = String(h["glyph"])
	GameState.murals_decoded[hid] = true
	GameState.known_glyphs[m_idx] = glyph
	GameState.insight = minf(100.0, GameState.insight + 28.0)
	GameState.sanity = maxf(0.0, GameState.sanity - 10.0)
	AudioEngine.play_sfx("hit")
	GameState.emit_echo(float(h["x"]), 18.0, 8.0)
	GameState.shake = 0.4
	GameState.float_text_requested.emit(float(h["x"]), 2.6, "SEAL %s: %s" % [rom, glyph], Color(0.61, 0.90, 0.93))
	GameState.add_journal_note(hid, "mural", String(h["label"]), "Seal %s: %s" % [rom, glyph], String(lore["text"]))
	GameState.save_run("Mural %s (%s)" % [rom, glyph])
	world_builder.refresh_prop_visuals()
	hud.refresh()
	modals.open_log(String(h["label"]), "%s\n\nCarved beneath the relief is Star Seal %s: [ %s ]" % [lore["text"], rom, glyph], "Mural %d/3 · Seal %s: %s · Saved" % [GameState.murals_decoded.size(), rom, glyph], [])


func _on_catalog_specimen(wx: float) -> void:
	GameState.has_specimen_notes = true
	GameState.insight = minf(100.0, GameState.insight + 25.0)
	GameState.sanity = maxf(0.0, GameState.sanity - 8.0)
	AudioEngine.play_sfx("elder")
	GameState.add_journal_note("specimen_notes", "mural", "ELDER THING ANATOMY", "+25 Insight", "Five-fold radial symmetry—tough leathery barrel torso, prismatic cilia, and star-headed sensory stalks. Its nervous geometry mirrors the five-pointed gate.")
	world_builder.refresh_prop_visuals()
	hud.refresh()
	modals.close_log()
	GameState.float_text_requested.emit(wx, 2.2, "+25 INS", Color(0.87, 0.89, 0.87))


func _on_beacon_ending_watch() -> void:
	modals.close_log()
	GameState.trigger_ending("sea_true", "LIGHT ON THE ABYSS", "All three ancient Elder Beacons flare across the subterranean sea, burning back the surging Shoggoth beneath a canopy of cyan light. Seed %s — %d severed, %d%% Insight." % [GameState.seed_code, GameState.kills, roundi(GameState.insight)])


func _on_ascend_violet_rim() -> void:
	modals.close_log()
	GameState.enter_violet_rim()


func _on_beacon_ending_insight() -> void:
	modals.close_log()
	GameState.trigger_ending("insight", "BEYOND THE MOUNTAINS", "From the shattered Violet Summit, all three Astral Survey Pylons lock onto the forbidden western horizon. Through forks of violet lightning towers a cyclopean range older and blacker than Earth itself. Seed %s — %d severed, %d%% Insight." % [GameState.seed_code, GameState.kills, roundi(GameState.insight)])


func _on_gate_seal() -> void:
	modals.close_log()
	GameState.start_climax("seal")


func _on_gate_open() -> void:
	modals.close_log()
	GameState.start_climax("open")


func _open_gate_decision() -> void:
	modals.open_log("FIVE-POINTED GATE", "The basalt star-wheels grind into alignment. Piping surges up from the abyss behind you:", "Final Decision", [
		{"label": "Seal the Gate & Flee to Camp (Escape Chase)", "action": _on_gate_seal},
		{"label": "Unseal the Gate & Descend (Chapter II)", "danger": true, "action": _on_gate_open},
		{"label": "Step Back", "subtle": true, "action": modals.close_log},
	])


func _on_star_lock_aligned() -> void:
	GameState.gate_unlocked = true
	GameState.float_text_requested.emit(GameState.gate_x, 2.8, "SEAL ALIGNED", Color(0.61, 0.90, 0.93))
	_open_gate_decision()


func _on_star_lock_force() -> void:
	GameState.emit_echo(GameState.gate_x, 25.0, 10.5)
	GameState.gate_unlocked = true
	_open_gate_decision()


func _open_star_lock_dial() -> void:
	modals.open_star_lock(_on_star_lock_aligned, _on_star_lock_force)

