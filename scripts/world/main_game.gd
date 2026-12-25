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
var _next_rats_scurry: float = 4.2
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
	_next_rats_scurry = 4.2
	_heartbeat_timer = 0.0


func _on_chapter_entered(_ch: int) -> void:
	world_builder.rebuild_world()
	actors.rebuild_creatures()
	AudioEngine.play_sfx("chapter_chord")
	modals.show_chapter_card()
	if GameState.started and not GameState.ended:
		var ck := "Chapter II: Subterranean Sea"
		if GameState.act_branch == "miskatonic":
			ck = "Act III: Miskatonic University"
		elif GameState.act_branch == "u29_trench":
			ck = "Act II-B: Wreck of U-29"
		elif GameState.act_branch == "leng_plateau":
			ck = "Finale: Plateau of Leng"
		elif GameState.act_branch == "knyan_strata":
			ck = "K'n-yan Stratum %d" % GameState.endless_stratum
		GameState.save_run(ck)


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
	if GameState.act_branch == "miskatonic":
		GameState.toast_requested.emit("Arkham, Autumn 1931 (%s) — seal all 3 Miskatonic Campus Wards!" % d_lbl, 4.0)
	else:
		GameState.toast_requested.emit("Seed %s (%s) — recover the Ice Pick & watch for dark alcoves." % [GameState.seed_code, d_lbl], 3.8)
	hud.refresh()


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
	var ch_lbl := "Act III: Miskatonic" if GameState.act_branch == "miskatonic" else ("Chapter II" if GameState.chapter == 2 else "Chapter I")
	GameState.toast_requested.emit("Resumed Seed %s · %s" % [GameState.seed_code, ch_lbl], 3.6)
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
	modals.close_mythos_puzzle()
	modals.close_log()
	GameState.started = false
	hud.set_gameplay_visible(false)
	modals.show_title()


func restart_expedition(new_random_seed: bool) -> void:
	var target_seed := GameState.random_seed_code() if new_random_seed else GameState.seed_code
	modals.close_star_lock()
	modals.close_mural_rubbing()
	modals.close_mythos_puzzle()
	GameState.build_expedition(target_seed, GameState.difficulty)
	rebuild_all()
	GameState.started = true
	modals.hide_ending()
	hud.set_gameplay_visible(true)
	hud.refresh()


func launch_miskatonic_act() -> void:
	modals.close_star_lock()
	modals.close_mural_rubbing()
	modals.close_mythos_puzzle()
	modals.close_log()
	modals.hide_ending()
	GameState.ended = false
	GameState.started = true
	GameState.enter_miskatonic_university(true)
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
		if GameState.mythos_puzzle_open:
			modals.close_mythos_puzzle()
		elif GameState.star_lock_open:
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

	# 5 Tactile Procedural Mythos Puzzle controls (Zann Pipe, Gilman Sextant, Yith Scroll, U-29 Hydrophone, Geology Assay)
	if GameState.mythos_puzzle_open and modals.mythos_puzzles:
		if event.is_action_pressed("move_left"):
			modals.mythos_puzzles.adjust_x(-1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_right"):
			modals.mythos_puzzles.adjust_x(1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("jump"):
			modals.mythos_puzzles.adjust_y(1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("sneak"):
			modals.mythos_puzzles.adjust_y(-1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("dash"):
			modals.mythos_puzzles.trigger_aux_action()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			modals.mythos_puzzles.submit_attempt()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var pkc: int = event.keycode
			if pkc >= KEY_1 and pkc <= KEY_5:
				modals.mythos_puzzles.select_slot(pkc - KEY_1)
				get_viewport().set_input_as_handled()
				return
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
		if not GameState.lamp_on:
			GameState.uv_mode = false
		AudioEngine.play_sfx("lamp_on" if GameState.lamp_on else "lamp_off")
		hud.refresh()
	elif event.is_action_pressed("toggle_uv"):
		toggle_uv_filter()
	elif event.is_action_pressed("cycle_flare"):
		cycle_flare_type()
	elif event.is_action_pressed("snap_camera"):
		cancel_aim()
		trigger_pickman_camera()
	elif event.is_action_pressed("cycle_gadget"):
		cycle_field_gadget()
	elif event.is_action_pressed("use_gadget"):
		use_field_gadget()
	elif event.is_action_pressed("jump"):
		if not try_witch_angle_fold(true) and not GameState.in_low_tunnel:
			trigger_jump()
	elif event.is_action_released("jump"):
		if GameState.player_vy > 3.2:
			GameState.player_vy *= 0.52
	elif event.is_action_pressed("sneak"):
		if try_witch_angle_fold(false):
			pass
		elif GameState.player_grounded and GameState.player_y > 0.15 and absf(GameState.player_vx) < 3.8 and GameState.crouch_tap_timer > 0.0:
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
	GameState.camera_flash_timer = maxf(0.0, GameState.camera_flash_timer - dt)

	if GameState.chapter_transition_timer > 0.0:
		GameState.chapter_transition_timer = maxf(0.0, GameState.chapter_transition_timer - dt)
		if GameState.chapter_transition_timer <= 0.0:
			modals.hide_chapter_card()
			hud.refresh()
			if GameState.act_branch == "miskatonic" and not GameState.ended:
				GameState.field_thought.emit("Miskatonic University is dark—the Museum Trapezohedron has awakened!", 3.8)
				GameState.toast_requested.emit("ACT III: MISKATONIC UNIVERSITY — Engage all 3 Campus Wards [E]", 4.5)
			elif GameState.chapter == 2 and not GameState.ended:
				GameState.field_thought.emit("A warm subterranean ocean... four miles beneath the mountains.", 3.6)
				GameState.toast_requested.emit("CHAPTER II: THE SUBTERRANEAN SEA — Ignite all 3 Elder Beacons [E]", 4.5)
				AudioEngine.play_tekeli_li("beckon", 0.85, GameState.shoggoth_x - GameState.player_x)

	var cur_zone := GameState.get_current_zone()
	var in_ruins: bool = bool(cur_zone.get("indoor", false))
	var is_sea: bool = String(cur_zone.get("type", "")) in ["sea", "u29_trench"]

	world_builder.update_atmosphere(dt, cur_zone)
	_update_colour_shader_uniforms(dt)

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
	GameState.portal_warp_cd = maxf(0.0, GameState.portal_warp_cd - dt)
	GameState.thermal_cloak_timer = maxf(0.0, GameState.thermal_cloak_timer - dt)
	GameState.thumper_scan_timer = maxf(0.0, GameState.thumper_scan_timer - dt)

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
			AudioEngine.play_footstep(in_ruins, is_sea, true)
			if _is_snow_surface(in_ruins):
				actors.spawn_snow_footprint(GameState.player_x, GameState.player_y, GameState.player_dir)
	else:
		# Aimed Flare / Blasting Charge trajectory steering while holding [F] or [C]
		if GameState.aim_active:
			GameState.aim_hold_time += dt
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

		# Horizontal momentum, snow/stone traction, dash, and athletic crouch-slide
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
						AudioEngine.play_footstep(in_ruins, is_sea, GameState.sneaking)
						actors.spawn_debris(GameState.player_x, GameState.player_y + 0.08, puff_col, 3)
						if _is_snow_surface(in_ruins):
							actors.spawn_snow_footprint(GameState.player_x, GameState.player_y, GameState.player_dir)
						if p_impact > 6.8 and in_ruins and not GameState.sneaking:
							GameState.emit_echo(GameState.player_x, 3.2, 3.8)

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
					AudioEngine.play_footstep(in_ruins, is_sea, GameState.sneaking)
					actors.spawn_debris(GameState.player_x, 0.08, puff_col, 4)
					if _is_snow_surface(in_ruins):
						actors.spawn_snow_footprint(GameState.player_x, 0.0, GameState.player_dir)
					if impact > 6.5 and in_ruins and not GameState.sneaking:
						GameState.emit_echo(GameState.player_x, 4.0, 4.2)

	GameState.in_low_tunnel = _is_inside_low_tunnel(GameState.player_x, GameState.player_y)
	if GameState.in_low_tunnel:
		GameState.sneaking = true

	var moving := absf(GameState.player_vx) > 0.45 and GameState.mantle_timer <= 0.0
	if moving and GameState.player_grounded and GameState.slide_timer <= 0.0 and GameState.dash_timer <= 0.0:
		_step_timer -= dt
		if _step_timer <= 0.0:
			_step_timer = 0.56 if GameState.sneaking else clampf(2.0 / maxf(absf(GameState.player_vx), 2.5), 0.24, 0.44)
			AudioEngine.play_footstep(in_ruins, is_sea, GameState.sneaking)
			if _is_snow_surface(in_ruins):
				actors.spawn_snow_footprint(GameState.player_x, GameState.player_y, GameState.player_dir)
			elif GameState.sanity < 28.0:
				actors.spawn_phantom_footprint(GameState.player_x, GameState.player_y, GameState.player_dir)
			if not GameState.sneaking and in_ruins:
				GameState.emit_echo(GameState.player_x, 1.8, 3.2)

	# Glacial ice wall, closed basalt bulkhead, & Eryx refractive ice-glass barrier collision (ground floor; upper catwalks vault over!)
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
		for ew in GameState.eryx_walls:
			if not bool(ew.get("bypassed", false)):
				var ex: float = float(ew["x"])
				var bumped := false
				if prev_x < ex - 0.55 and GameState.player_x > ex - 0.65:
					GameState.player_x = ex - 0.65
					GameState.player_vx = minf(0.0, GameState.player_vx)
					bumped = true
				elif prev_x > ex + 0.55 and GameState.player_x < ex + 0.65:
					GameState.player_x = ex + 0.65
					GameState.player_vx = maxf(0.0, GameState.player_vx)
					bumped = true
				if bumped and float(ew.get("revealed", 0.0)) <= 0.1 and not GameState.uv_mode:
					ew["revealed"] = 2.4
					AudioEngine.play_sfx("hit", -6.0, 1.35)
					GameState.float_text_requested.emit(ex, 1.9, "ERYX REFRACTIVE WALL! [U] UV / [X] PICK", Color(0.61, 0.90, 0.93))

	# Alcove stealth check (can slide or crouch cleanly into darkened alcoves on ground floor; Ammonia cloak also masks Dyer!)
	var near_alcove: Dictionary = {}
	if GameState.player_y < 0.35:
		for a in GameState.alcoves:
			if absf(GameState.player_x - float(a["x"])) < 1.65:
				near_alcove = a
				break
	GameState.hidden = ((not near_alcove.is_empty()) and (GameState.sneaking or GameState.slide_timer > 0.0) and GameState.player_grounded and (not GameState.escape_active)) or GameState.thermal_cloak_timer > 0.0
	GameState.hidden_full = (GameState.hidden and ((not GameState.lamp_on) or GameState.battery <= 0.0)) or GameState.thermal_cloak_timer > 0.0
	if GameState.hidden_full or GameState.in_low_tunnel:
		GameState.echo = maxf(0.0, GameState.echo - 8.5 * dt)

	_update_weather_and_hazards(dt, cur_zone, in_ruins, moving)
	_update_mythos_zones_and_hazards(dt, cur_zone, in_ruins, moving)
	_update_field_observations()
	_update_charges_and_flares(dt)
	_update_tendrils_and_icicles(dt, cur_zone, in_ruins, is_sea)
	_update_shoggoth(dt, in_ruins)
	_update_creatures(dt)
	_update_mythos_creatures(dt)
	_update_survival_and_ambience(dt, cur_zone, in_ruins, is_sea)

	actors.sync_visuals(dt, moving)
	hud.update_dynamic(dt, actors.camera)


func _update_colour_shader_uniforms(_dt: float) -> void:
	if not _post_fx_rect or not (_post_fx_rect.material is ShaderMaterial):
		return
	var smat := _post_fx_rect.material as ShaderMaterial
	var strain := clampf((65.0 - GameState.sanity) / 55.0, 0.0, 1.0)
	if GameState.started and GameState.echo > 70.0:
		strain = maxf(strain, (GameState.echo - 70.0) / 45.0)
	smat.set_shader_parameter("sanity_strain", strain if GameState.started else 0.0)

	# Compute The Colour Out of Space non-noir magenta-chartreuse presence near Aerolite craters & drifting globules
	var best_d := 999.0
	var src_x := -999.0
	var src_y := 1.2
	for ar in GameState.aerolites:
		var d := absf(float(ar["x"]) - GameState.player_x)
		if d < best_d:
			best_d = d
			src_x = float(ar["x"])
			src_y = 1.15
	for cg in actors.colour_globules:
		var d_cg := absf(float(cg["x"]) - GameState.player_x)
		if d_cg < best_d:
			best_d = d_cg
			src_x = float(cg["x"])
			src_y = float(cg["y"])

	var strength := clampf(1.0 - best_d / 13.5, 0.0, 1.0) if (GameState.started and best_d < 13.5) else 0.0
	GameState.colour_shader_strength = strength
	GameState.colour_world_x = src_x
	GameState.colour_world_y = src_y
	smat.set_shader_parameter("colour_presence", strength)
	if strength > 0.005 and actors and actors.camera:
		var vp_size := get_viewport().get_visible_rect().size
		if vp_size.x > 1.0 and vp_size.y > 1.0:
			var sp := actors.camera.unproject_position(Vector3(src_x, src_y, 0.0))
			var uv := Vector2(clampf(sp.x / vp_size.x, 0.05, 0.95), clampf(sp.y / vp_size.y, 0.05, 0.95))
			smat.set_shader_parameter("colour_uv", uv)


func try_witch_angle_fold(going_up: bool) -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused() or GameState.portal_warp_cd > 0.0:
		return false
	for wp in GameState.witch_portals:
		if not bool(wp.get("active", true)):
			continue
		var wx: float = float(wp["x"])
		if absf(GameState.player_x - wx) > 0.88:
			continue
		var y_low: float = float(wp.get("y_low", 0.0))
		var y_high: float = float(wp.get("y_high", 2.34))
		if going_up and absf(GameState.player_y - y_low) < 0.45:
			GameState.portal_warp_cd = 0.85
			GameState.player_x = wx + 0.45
			GameState.player_y = y_high
			GameState.player_vy = 0.0
			GameState.player_grounded = true
			GameState.sanity = maxf(1.0, GameState.sanity - 2.0)
			AudioEngine.play_sfx("uv_hum")
			actors.spawn_debris(wx, y_high + 0.4, Color(0.72, 0.38, 1.0), 6)
			GameState.float_text_requested.emit(wx, y_high + 1.1, "37° FOLD!", Color(0.74, 0.46, 0.96))
			return true
		elif (not going_up) and absf(GameState.player_y - y_high) < 0.45:
			GameState.portal_warp_cd = 0.85
			GameState.player_x = wx + 0.45
			GameState.player_y = y_low
			GameState.player_vy = 0.0
			GameState.player_grounded = true
			GameState.active_platform_id = ""
			GameState.sanity = maxf(1.0, GameState.sanity - 2.0)
			AudioEngine.play_sfx("uv_hum")
			actors.spawn_debris(wx, y_low + 0.5, Color(0.72, 0.38, 1.0), 6)
			GameState.float_text_requested.emit(wx, y_low + 1.3, "143° FOLD!", Color(0.74, 0.46, 0.96))
			return true
	return false


func toggle_uv_filter() -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
		return false
	if not GameState.has_uv_lens:
		GameState.toast_requested.emit("Tillinghast UV Quartz Filter not yet recovered.", 2.0)
		return false
	if GameState.battery <= 0.0:
		GameState.toast_requested.emit("Headlamp battery depleted!", 2.0)
		return false
	if not GameState.lamp_on:
		GameState.lamp_on = true
	GameState.uv_mode = not GameState.uv_mode
	if not GameState.uv_mode:
		GameState.uv_continuous_time = 0.0
	AudioEngine.play_sfx("uv_hum")
	GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.2, "UV BEAM ON (2.4X BAT)" if GameState.uv_mode else "CARBIDE BEAM", Color(0.74, 0.46, 0.96) if GameState.uv_mode else Color(0.91, 0.89, 0.82))
	hud.refresh()
	return GameState.uv_mode


func cycle_flare_type() -> String:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
		return GameState.active_flare_kind
	GameState.active_flare_kind = "ibn_ghazi" if GameState.active_flare_kind == "crimson" else "crimson"
	AudioEngine.play_sfx("brass", -5.0)
	var lbl := "IBN-GHAZI SALT FLARE (%d)" % GameState.ibn_flares if GameState.active_flare_kind == "ibn_ghazi" else "CRIMSON FLARE (%d)" % GameState.flares
	GameState.toast_requested.emit("Active Flare [F]: %s" % lbl, 2.0)
	hud.refresh()
	return GameState.active_flare_kind


func trigger_pickman_camera() -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
		return false
	if not GameState.has_camera:
		GameState.toast_requested.emit("1931 Folding Plate Camera not yet recovered.", 2.0)
		return false
	if GameState.camera_plates <= 0:
		GameState.toast_requested.emit("No unexposed glass plates remaining!", 2.0)
		return false

	GameState.camera_plates -= 1
	GameState.exposed_plates += 1
	GameState.camera_flash_timer = 0.30
	GameState.shake = maxf(GameState.shake, 0.38)
	AudioEngine.play_sfx("camera_flash")
	GameState.emit_echo(GameState.player_x, 14.0, 8.5)

	# 1. Tactical Magnesium Flash Cone: banishes Haunter, breaks Night-Gaunts, blinds Shoggoth/Mi-Go/Tendrils!
	if GameState.haunter_manifest > 0.0:
		GameState.haunter_manifest = 0.0
		GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.7, "HAUNTER BANISHED!", Color(1.0, 0.92, 0.66))

	var dir := GameState.player_dir
	for ng in actors.night_gaunt_nodes:
		if absf(float(ng["x"]) - GameState.player_x) < 8.5:
			ng["retreat"] = 5.5
			ng["swooping"] = false
			GameState.float_text_requested.emit(float(ng["x"]), float(ng["y"]) + 0.6, "FLASH BLINDED!", Color(1.0, 0.92, 0.66))

	for mg in actors.migo_nodes:
		var mdx := float(mg["x"]) - GameState.player_x
		if absf(mdx) < 9.0 and (1 if mdx >= 0.0 else -1) == dir:
			mg["retreat"] = 5.0
			if not GameState.photographed_ids.has("subj_migo"):
				GameState.photographed_ids["subj_migo"] = true
				GameState.insight = minf(100.0, GameState.insight + 8.0)

	for pp in actors.polyp_nodes:
		var pdx := float(pp["x"]) - GameState.player_x
		if absf(pdx) < 9.5 and (1 if pdx >= 0.0 else -1) == dir:
			pp["dusted"] = maxf(float(pp["dusted"]), 5.5)
			if not GameState.photographed_ids.has("subj_polyp"):
				GameState.photographed_ids["subj_polyp"] = true
				GameState.insight = minf(100.0, GameState.insight + 8.0)

	for j in range(actors.tendrils.size() - 1, -1, -1):
		var tdx := float(actors.tendrils[j]["x"]) - GameState.player_x
		if absf(tdx) < 5.2 and (1 if tdx >= 0.0 else -1) == dir:
			(actors.tendrils[j]["node"] as Node3D).queue_free()
			actors.tendrils.remove_at(j)
			GameState.kills += 1

	var sdx := GameState.shoggoth_x - GameState.player_x
	if absf(sdx) < 9.2 and (1 if sdx >= 0.0 else -1) == dir:
		GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 3.2)
		GameState.shoggoth_windup = 0.0
		GameState.shoggoth_lunging = 0.0
		GameState.shoggoth_state = "STUNNED"
		if not GameState.photographed_ids.has("subj_shoggoth"):
			GameState.photographed_ids["subj_shoggoth"] = true
			GameState.insight = minf(100.0, GameState.insight + 10.0)
		GameState.float_text_requested.emit(GameState.shoggoth_x, 2.4, "FLASH STUNNED!", Color(1.0, 0.92, 0.66))

	for ew in GameState.eryx_walls:
		if absf(float(ew["x"]) - GameState.player_x) < 9.0:
			ew["revealed"] = maxf(float(ew["revealed"]), 6.0)

	# 2. Archival Photographic Evidence of nearby Murals, Specimens, Beacons, or Star-Spawn
	var snapped_label := "PLATE EXPOSED (DEVELOP AT STOVE/DARKROOM)"
	for h in GameState.hotspots:
		var hk := String(h.get("kind", ""))
		if hk in ["mural", "specimen", "elder_tablet", "trapezohedron_box", "u29_temple_shrine", "leng_finale", "beacon"]:
			if absf(float(h["x"]) - GameState.player_x) < 6.5 and not GameState.photographed_ids.has(h["id"]):
				GameState.photographed_ids[h["id"]] = true
				GameState.insight = minf(100.0, GameState.insight + 8.0)
				snapped_label = "EVIDENCE PLATE EXPOSED! (+8 INS)"
				break
	if GameState.star_spawn_x > 0.0 and absf(GameState.star_spawn_x - GameState.player_x) < 14.0 and not GameState.photographed_ids.has("star_spawn"):
		GameState.photographed_ids["star_spawn"] = true
		GameState.insight = minf(100.0, GameState.insight + 10.0)
		snapped_label = "STAR-SPAWN PLATE EXPOSED! (+10 INS)"

	GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.2, snapped_label, Color(1.0, 0.92, 0.66))
	hud.refresh()
	return true


func cycle_field_gadget() -> String:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
		return GameState.active_gadget
	var order := ["ammonia", "thumper", "crookes"]
	var cur_i := maxi(0, order.find(GameState.active_gadget))
	GameState.active_gadget = String(order[(cur_i + 1) % order.size()])
	AudioEngine.play_sfx("brass", -5.0)
	var names := {
		"ammonia": "Dr. Muñoz Ammonia Ampoule (%d)" % GameState.ammonia_ampoules,
		"thumper": "Pabodie Geophone Thumper (%d)" % GameState.thumper_spikes,
		"crookes": "Crookes Cathode-Ray Tube (%s)" % ("READY" if GameState.has_crookes_tube else "UNOWNED"),
	}
	GameState.toast_requested.emit("Active Gadget [G]: %s" % names[GameState.active_gadget], 2.2)
	hud.refresh()
	return GameState.active_gadget


func use_field_gadget() -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
		return false
	match GameState.active_gadget:
		"ammonia":
			if GameState.ammonia_ampoules <= 0:
				GameState.toast_requested.emit("No Ammonia Cooling Ampoules left!", 2.0)
				return false
			GameState.ammonia_ampoules -= 1
			GameState.heat = maxf(8.0, GameState.heat - 28.0)
			GameState.thermal_cloak_timer = 12.0
			AudioEngine.play_sfx("ammonia_hiss")
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.2, "THERMAL CLOAK (12S) · -28 HEAT", Color(0.61, 0.90, 0.93))
			hud.refresh()
			return true
		"thumper":
			if GameState.thumper_spikes <= 0:
				GameState.toast_requested.emit("No Pabodie Geophone Thumpers left!", 2.0)
				return false
			GameState.thumper_spikes -= 1
			GameState.thumper_scan_timer = 12.0
			GameState.sonar_ping_timer = maxf(GameState.sonar_ping_timer, 9.0)
			actors.spawn_thumper_spike(GameState.player_x, GameState.player_y)
			AudioEngine.play_sfx("thumper_hit")
			for ew in GameState.eryx_walls:
				if absf(float(ew["x"]) - GameState.player_x) < 16.0:
					ew["revealed"] = maxf(float(ew["revealed"]), 9.0)
			GameState.shoggoth_investigate_x = GameState.player_x
			GameState.shoggoth_investigate_timer = 9.0
			if GameState.shoggoth_state == "STALK":
				GameState.shoggoth_state = "INVESTIGATE"
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.2, "GEOPHONE PLANTED (DECOY + SCAN)", Color(0.86, 0.75, 0.54))
			hud.refresh()
			return true
		"crookes":
			if not GameState.has_crookes_tube:
				GameState.toast_requested.emit("Crookes Cathode-Ray Tube not yet recovered!", 2.0)
				return false
			if GameState.battery < 35.0:
				GameState.toast_requested.emit("Need 35% Battery to fire Crookes Cathode-Ray Tube!", 2.2)
				return false
			GameState.battery = maxf(0.0, GameState.battery - 35.0)
			if GameState.battery <= 0.0:
				GameState.lamp_on = false
				GameState.uv_mode = false
			AudioEngine.play_sfx("crookes_zap")
			GameState.shake = maxf(GameState.shake, 0.45)
			GameState.emit_echo(GameState.player_x, 12.0, 7.5)
			var hits := 0
			for fp in GameState.fungal_patches:
				if not bool(fp["purged"]) and absf(float(fp["x"]) - GameState.player_x) < 7.0:
					fp["purged"] = true
					hits += 1
			for pp in actors.polyp_nodes:
				if absf(float(pp["x"]) - GameState.player_x) < 8.5:
					pp["stun"] = 5.5
					pp["dusted"] = 8.0
					var push_p := 1.0 if float(pp["x"]) >= GameState.player_x else -1.0
					pp["x"] = clampf(float(pp["x"]) + push_p * 3.5, float(pp["min_x"]), float(pp["max_x"]))
					hits += 1
			for b_i in range(GameState.beacons.size()):
				if not bool(GameState.beacons[b_i]["lit"]) and absf(float(GameState.beacons[b_i]["x"]) - GameState.player_x) < 6.5:
					for h in GameState.hotspots:
						if String(h.get("kind", "")) == "beacon" and int(h.get("beacon_idx", -1)) == b_i:
							interact(h)
							hits += 1
							break
			world_builder.refresh_prop_visuals()
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.2, "CATHODE DISCHARGE! (%d HIT)" % hits if hits > 0 else "CATHODE DISCHARGE!", Color(0.42, 0.96, 1.0))
			hud.refresh()
			return true
	return false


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
	for plat in GameState.platforms:
		var py: float = float(plat["y"])
		if GameState.player_y < py - 1.05 or GameState.player_y > py + 0.18:
			continue
		var lx0: float = float(plat["x0"])
		var lx1: float = float(plat["x1"])
		var hook_left := absf(GameState.player_x - lx0) <= 0.92 and (GameState.player_dir >= 0 or move_dir > 0.05)
		var hook_right := absf(GameState.player_x - lx1) <= 0.92 and (GameState.player_dir < 0 or move_dir < -0.05)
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


func _resolve_available_flare_kind() -> String:
	if GameState.active_flare_kind == "ibn_ghazi":
		if GameState.ibn_flares > 0:
			return "ibn_ghazi"
		elif GameState.flares > 0:
			GameState.active_flare_kind = "crimson"
			return "crimson"
	else:
		if GameState.flares > 0:
			return "crimson"
		elif GameState.ibn_flares > 0:
			GameState.active_flare_kind = "ibn_ghazi"
			return "ibn_ghazi"
	return ""


func begin_aim(kind: String) -> bool:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
		return false
	if kind == "flare" and _resolve_available_flare_kind() == "":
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
		var fkind := _resolve_available_flare_kind()
		if fkind == "":
			hud.refresh()
			return false
		if fkind == "ibn_ghazi":
			GameState.ibn_flares -= 1
		else:
			GameState.flares -= 1
		GameState.throw_timer = 0.30
		var sx := clampf(GameState.player_x + float(GameState.player_dir) * 0.50, 1.2, GameState.world_len - 1.2)
		actors.spawn_flare(sx, GameState.player_dir, vx, vy, GameState.player_y + 1.35, fkind)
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
	if not in_ruins and (GameState.chapter == 1 or GameState.act_branch == "leng_plateau") and not GameState.escape_active:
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

	# 3. Rhythmic Geothermal Steam Vents (warm pre-eruption; Ammonia cloak grants steam immunity!)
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
			if absf(GameState.player_x - vx) < 1.05 and GameState.dash_timer <= 0.0 and GameState.player_y < 1.15 and not GameState.hidden and GameState.thermal_cloak_timer <= 0.0:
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
				GameState.shoggoth_state = "STUNNED"
				GameState.shoggoth_flash = 3.0
				var push := 1.0 if GameState.shoggoth_x >= vx else -1.0
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 4.5, 2.5, GameState.world_len - 2.5)
				AudioEngine.play_tekeli_li("swarm", 1.0, GameState.shoggoth_x - GameState.player_x)
				actors.spawn_debris(vx, 1.4, Color(0.55, 0.92, 0.96), 10)
				GameState.shake = maxf(GameState.shake, 0.65)
				GameState.float_text_requested.emit(vx, 2.5, "VENT SEARED! STUNNED", Color(0.61, 0.90, 0.93))
		elif absf(GameState.player_x - vx) < 1.65 and GameState.thermal_cloak_timer <= 0.0:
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


func _update_mythos_zones_and_hazards(dt: float, cur_zone: Dictionary, in_ruins: bool, moving: bool) -> void:
	# 1. Eryx refractive barrier reveal decay & UV revelation
	for ew in GameState.eryx_walls:
		if float(ew.get("revealed", 0.0)) > 0.0:
			ew["revealed"] = maxf(0.0, float(ew["revealed"]) - dt)
		if GameState.uv_mode and GameState.lamp_on and absf(float(ew["x"]) - GameState.player_x) < 11.0:
			ew["revealed"] = maxf(float(ew["revealed"]), 0.8)

	# 2. Nameless City low-crawlway suction drafts (gentle wind resistance unless sliding/dashing)
	for sd in GameState.suction_drafts:
		if not bool(sd.get("sealed", false)) and GameState.player_y < 1.05:
			if GameState.player_x >= float(sd["x0"]) and GameState.player_x <= float(sd["x1"]):
				if GameState.slide_timer <= 0.0 and GameState.dash_timer <= 0.0:
					GameState.player_x = clampf(GameState.player_x - float(sd.get("force", 1.35)) * 0.55 * dt, 1.5, GameState.world_len - 1.5)

	# 3. The Shunned House phosphorescent sub-floor fungal mold (leeches Heat & Sanity unless purged or Ammonia-cloaked)
	for fp in GameState.fungal_patches:
		if not bool(fp.get("purged", false)) and GameState.player_y < 0.45 and GameState.thermal_cloak_timer <= 0.0:
			var half_fw: float = float(fp.get("w", 2.6)) * 0.5
			if absf(GameState.player_x - float(fp["x"])) < half_fw:
				GameState.heat = maxf(0.0, GameState.heat - 4.4 * dt)
				GameState.sanity = maxf(0.0, GameState.sanity - 3.6 * dt)
				if GameState.heat <= 0.0:
					GameState.trigger_ending("cold", "FROZEN IN SILENCE", "The sub-floor phosphorescent mold drains the last warmth from your limbs.")
					return
				elif GameState.sanity <= 0.0:
					GameState.trigger_ending("madness", "THE FINAL WHISPER", "Vapors rising from the yellow-cyan mold dissolve your memory into the cellar stones.")
					return

	# 4. The Haunter of the Dark — light-inversion darkness hunter in Trapezohedron vaults & 1935-HAUNTER
	var ztype := String(cur_zone.get("type", ""))
	var in_haunter_zone := (ztype == "trapezohedron") or (GameState.dossier == "1935-HAUNTER" and in_ruins)
	if not in_haunter_zone:
		for tr in GameState.trapezohedrons:
			if bool(tr.get("active", true)) and absf(float(tr["x"]) - GameState.player_x) < 7.5:
				in_haunter_zone = true
				break
	if in_haunter_zone:
		var has_light := (GameState.lamp_on and GameState.battery > 0.0) or GameState.camera_flash_timer > 0.0
		if not has_light:
			for fl in actors.flares:
				if absf(float(fl["x"]) - GameState.player_x) < 7.5:
					has_light = true
					break
		if not has_light:
			for b in GameState.beacons:
				if bool(b["lit"]) and absf(float(b["x"]) - GameState.player_x) < 6.5:
					has_light = true
					break
		if not has_light:
			var prev_hm := GameState.haunter_manifest
			GameState.haunter_manifest = minf(1.0, GameState.haunter_manifest + dt / 2.6)
			if prev_hm < 0.45 and GameState.haunter_manifest >= 0.45:
				AudioEngine.play_sfx("haunter_wings")
				GameState.toast_requested.emit("THREE-LOBED EYE OVERHEAD — IGNITE HEADLAMP [L] OR FLARE [F]!", 2.4)
			if GameState.haunter_manifest >= 1.0:
				AudioEngine.play_sfx("haunter_wings")
				GameState.take_damage(14.0, 20.0, "HAUNTER OF THE DARK! [L] LIGHT!")
				GameState.haunter_manifest = 0.30
		else:
			if GameState.haunter_manifest >= 0.50:
				GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.6, "BANISHED BY LIGHT!", Color(0.95, 0.88, 0.62))
			GameState.haunter_manifest = maxf(0.0, GameState.haunter_manifest - dt * 3.5)
	else:
		GameState.haunter_manifest = maxf(0.0, GameState.haunter_manifest - dt * 2.5)

	# 5. Dormant Star-Spawn 38 Hz telepathic pulse in Chapter II (countered by standing near any Elder Beacon)
	if GameState.star_spawn_x > 0.0:
		if GameState.star_spawn_pulsing > 0.0:
			GameState.star_spawn_pulsing = maxf(0.0, GameState.star_spawn_pulsing - dt)
			if GameState.star_spawn_pulsing <= 0.0:
				var near_beacon := GameState.hidden_full
				for b in GameState.beacons:
					if absf(float(b["x"]) - GameState.player_x) < 3.8:
						near_beacon = true
						break
				if near_beacon:
					GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "WARDED BY BEACON", Color(0.61, 0.90, 0.93))
				else:
					GameState.sanity = maxf(1.0, GameState.sanity - 9.0)
					GameState.emit_echo(GameState.player_x, 10.0, 6.0)
					GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "STAR-SPAWN PULSE! -9 SAN", Color(0.95, 0.41, 0.33))
		else:
			GameState.star_spawn_pulse_timer -= dt
			if GameState.star_spawn_pulse_timer <= 0.0:
				GameState.star_spawn_pulse_timer = 13.5
				GameState.star_spawn_pulsing = 2.0
				AudioEngine.play_sfx("star_pulse")
				GameState.toast_requested.emit("STAR-SPAWN TELEPATHIC SWELL — STAND NEAR AN ELDER BEACON!", 2.5)

	# 6. Plateau of Leng Pole-Star (*Polaris*) somnolence when standing motionless outdoors
	if GameState.act_branch == "leng_plateau" and not in_ruins:
		if not moving and GameState.dash_timer <= 0.0:
			GameState.pole_star_somnolence = minf(1.0, GameState.pole_star_somnolence + dt * 0.16)
			if GameState.pole_star_somnolence > 0.65:
				GameState.sanity = maxf(1.0, GameState.sanity - 2.2 * dt)
		else:
			GameState.pole_star_somnolence = maxf(0.0, GameState.pole_star_somnolence - dt * 0.6)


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
			actors.spawn_scorch_mark(float(fl["x"]), maxf(0.0, float(fl["y"]) - 0.14), 0.68)

		var fx: float = float(fl["x"])
		var fy: float = float(fl["y"])
		var fkind := String(fl.get("kind", "crimson"))

		# Aerolite Crater supercharges flares passing through the Colour halo into Spectrum Flares!
		if not bool(fl.get("supercharged", false)):
			for ar in GameState.aerolites:
				if absf(fx - float(ar["x"])) < 4.5:
					fl["supercharged"] = true
					fl["timer"] = float(fl["timer"]) + 5.0
					(fl["light"] as OmniLight3D).light_color = Color(0.95, 0.28, 0.88)
					(fl["light"] as OmniLight3D).omni_range = 17.5
					GameState.float_text_requested.emit(fx, fy + 1.0, "SPECTRUM FLARE!", Color(0.95, 0.34, 0.88))
					break

		var fnode: Node3D = fl["node"]
		fnode.position = Vector3(fx, fy, 0.25)
		var base_e := 8.5 if bool(fl.get("supercharged", false)) else 5.8
		(fl["light"] as OmniLight3D).light_energy = base_e + sin(Time.get_ticks_msec() * 0.03) * 1.4

		# Reveal nearby Eryx refractive walls, burn Shunned fungal patches, and flush Rat-Things!
		for ew in GameState.eryx_walls:
			if absf(float(ew["x"]) - fx) < 5.5:
				ew["revealed"] = maxf(float(ew["revealed"]), 2.5)
		var dirty_props := false
		for fp in GameState.fungal_patches:
			if not bool(fp["purged"]) and fy < 1.2 and absf(float(fp["x"]) - fx) < 3.2:
				fp["purged"] = true
				dirty_props = true
				GameState.float_text_requested.emit(float(fp["x"]), 1.2, "MOLD PURGED!", Color(0.61, 0.90, 0.93))
		for rt in actors.rat_nodes:
			if fy < 1.3 and absf(float(rt["x"]) - fx) < 4.2 and float(rt["flushed"]) <= 0.0:
				rt["flushed"] = 10.0
				GameState.float_text_requested.emit(float(rt["x"]), 1.1, "RAT-THING FLUSHED!", Color(0.95, 0.72, 0.36))

		# Ibn-Ghazi chemical salt dust (or Spectrum Flare) coats invisible Flying Polyps & dispels Mi-Go voice lures!
		if fkind == "ibn_ghazi" or bool(fl.get("supercharged", false)):
			for pp in actors.polyp_nodes:
				if absf(float(pp["x"]) - fx) < 5.8:
					if float(pp["dusted"]) <= 0.2:
						GameState.float_text_requested.emit(float(pp["x"]), 2.2, "POLYP EXPOSED!", Color(0.36, 0.96, 0.92))
					pp["dusted"] = 9.5
			for h in GameState.hotspots:
				if String(h.get("kind", "")) == "migo_lure" and not bool(h.get("dispelled", false)) and absf(float(h["x"]) - fx) < 5.2:
					h["dispelled"] = true
					dirty_props = true
					GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.2)) + 1.0, "ILLUSION DISPELLED!", Color(0.36, 0.96, 0.92))
		for mg in actors.migo_nodes:
			if absf(float(mg["x"]) - fx) < 4.8 and absf(float(mg["y"]) - fy) < 1.6 and float(mg["retreat"]) <= 0.0:
				mg["retreat"] = 5.5
				GameState.float_text_requested.emit(float(mg["x"]), float(mg["y"]) + 1.2, "MI-GO REPELLED!", Color(0.95, 0.72, 0.36))

		if dirty_props:
			world_builder.refresh_prop_visuals()

		if fy < 1.65:
			for j in range(actors.tendrils.size() - 1, -1, -1):
				if absf(float(actors.tendrils[j]["x"]) - fx) < 3.0:
					(actors.tendrils[j]["node"] as Node3D).queue_free()
					actors.tendrils.remove_at(j)
					GameState.kills += 1
					GameState.float_text_requested.emit(fx, 1.6, "BURNED", Color(0.95, 0.41, 0.33))

		var stun_r := 5.8 if bool(fl.get("supercharged", false)) else 4.2
		if absf(GameState.shoggoth_x - fx) < stun_r and fy < 2.15 and GameState.shoggoth_stun <= 0.0:
			var push := 1.0 if GameState.shoggoth_x >= fx else -1.0
			var stun_dur := (4.2 if GameState.escape_active else 6.0) if bool(fl.get("supercharged", false)) else (2.8 if GameState.escape_active else 4.2)
			GameState.shoggoth_stun = stun_dur
			GameState.shoggoth_windup = 0.0
			GameState.shoggoth_lunging = 0.0
			GameState.shoggoth_state = "STUNNED"
			GameState.shoggoth_flash = 3.0
			GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 6.0, 2.5, GameState.world_len - 2.5)
			AudioEngine.play_tekeli_li("swarm", 0.95, GameState.shoggoth_x - GameState.player_x)
			GameState.shake = maxf(GameState.shake, 0.55)
			GameState.float_text_requested.emit(fx, 2.2, "STUNNED!", Color(0.95, 0.41, 0.33))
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
	if (GameState.chapter == 2 or GameState.player_x > GameState.ZONE_LEN * 0.85) and not GameState.hidden_full:
		_next_tendril -= dt
		if _next_tendril <= 0.0 and actors.tendrils.size() < (4 if GameState.escape_active else 3):
			_next_tendril = randf_range(2.2, 4.0) if GameState.escape_active else (randf_range(4.8, 8.8) if in_ruins else randf_range(7.5, 12.5))
			var dir := -1 if GameState.escape_mode == "seal" else (GameState.player_dir if randf() < 0.72 else -GameState.player_dir)
			var min_x := 6.0 if GameState.chapter == 2 else GameState.ZONE_LEN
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

	if (in_ruins and not is_sea) or GameState.escape_active:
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
	if GameState.chapter >= 2:
		for b in GameState.beacons:
			if b["lit"]:
				lit_beacons += 1
	var ch2_mul := (1.0 + float(lit_beacons) * 0.24) if GameState.chapter >= 2 else 1.0
	var shog_mul: float = float(diff["shog_speed_mul"]) * ch2_mul

	if GameState.shoggoth_investigate_timer > 0.0:
		GameState.shoggoth_investigate_timer = maxf(0.0, GameState.shoggoth_investigate_timer - dt)

	if GameState.shoggoth_stun > 0.0:
		GameState.shoggoth_state = "STUNNED"
		GameState.shoggoth_windup = 0.0
		GameState.shoggoth_lunging = 0.0
	elif in_ruins or GameState.escape_active:
		var dist_p := absf(GameState.shoggoth_x - GameState.player_x)
		var lamp_spot := GameState.lamp_on and GameState.battery > 0.0 and dist_p < 13.0 and (1 if GameState.shoggoth_x >= GameState.player_x else -1) == GameState.player_dir and not GameState.in_low_tunnel

		if GameState.hidden_full and not GameState.escape_active:
			GameState.shoggoth_windup = 0.0
			GameState.shoggoth_lunging = 0.0
			if GameState.shoggoth_investigate_timer > 0.0 and absf(GameState.shoggoth_x - GameState.shoggoth_investigate_x) > 1.2:
				GameState.shoggoth_state = "INVESTIGATE"
				_move_shoggoth_step(signf(GameState.shoggoth_investigate_x - GameState.shoggoth_x) * 2.6 * float(diff["shog_speed_mul"]) * dt, dt)
			else:
				GameState.shoggoth_state = "STALK"
				_move_shoggoth_step(float(GameState.shoggoth_patrol_dir) * 2.1 * float(diff["shog_speed_mul"]) * dt, dt)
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
				if dist_p > 1.3:
					_move_shoggoth_step(signf(GameState.player_x - GameState.shoggoth_x) * chase_spd * dt, dt)
				if GameState.shoggoth_lunge_cd <= 0.0 and dist_p < 11.2 and GameState.player_y < 1.85:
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

	# Climax victory & Chapter II Gate Descent (routes to Sea, Wreck of U-29, or Plateau of Leng!)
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
				if GameState.gate_route == "u29_trench":
					GameState.enter_u29_trench()
				elif GameState.gate_route == "leng_plateau":
					GameState.enter_leng_plateau()
				else:
					GameState.enter_subterranean_sea()


func _update_creatures(dt: float) -> void:
	var vertical_bypass := GameState.in_low_tunnel or GameState.player_y >= 1.85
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

		if not GameState.hidden_full and not vertical_bypass and float(pg["shriek_cd"]) <= 0.0:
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
		if float(et["retreat"]) > 0.0:
			et["retreat"] = float(et["retreat"]) - dt
			et["x"] = clampf(float(et["x"]) + float(et["dir"]) * 3.8 * dt, float(et["min_x"]), float(et["max_x"]))
		else:
			et["x"] = float(et["x"]) + float(et["dir"]) * (2.5 if float(et["alert"]) > 0.0 else 1.2) * dt
			if float(et["x"]) <= float(et["min_x"]):
				et["x"] = float(et["min_x"])
				et["dir"] = 1
			if float(et["x"]) >= float(et["max_x"]):
				et["x"] = float(et["max_x"])
				et["dir"] = -1
			var ed := absf(float(et["x"]) - GameState.player_x)
			if GameState.elder_pacified:
				# Reconciled via Erich Zann's 5-Reed Harmonic Pitch-Pipe — peaceful fellow scientist!
				et["alert"] = 0.0
				if ed < 3.2 and float(et["drone_cd"]) <= 0.0:
					et["drone_cd"] = 7.5
					if GameState.has_brain_cylinder and GameState.brain_cylinder_active:
						GameState.field_thought.emit(MythosData.translate_alien_utterance("elder", "pacified"), 3.2)
					else:
						GameState.float_text_requested.emit(float(et["x"]), 2.6, "HARMONIC KINSHIP", Color(0.61, 0.90, 0.93))
			else:
				var lit := GameState.lamp_on and GameState.battery > 0.0 and ed < 8.0 and (1 if float(et["x"]) >= GameState.player_x else -1) == GameState.player_dir
				if not GameState.hidden_full and not vertical_bypass and (lit or ed < 1.65):
					et["alert"] = 2.0
					et["dir"] = 1 if GameState.player_x >= float(et["x"]) else -1
					if float(et["drone_cd"]) <= 0.0:
						et["drone_cd"] = 3.2
						AudioEngine.play_sfx("elder")
						GameState.emit_echo(float(et["x"]), 12.0, 7.0)
						GameState.take_damage(4.0, 12.0, "ELDER DRONE")
						if GameState.callout_cd <= 0.0:
							GameState.callout_cd = 4.5
							var thought_msg := MythosData.translate_alien_utterance("elder", "alert") if (GameState.has_brain_cylinder and GameState.brain_cylinder_active) else "Douse the headlamp [L]—or slide through the low arch culvert!"
							GameState.field_thought.emit(thought_msg, 2.6)
		if not GameState.elder_pacified:
			for fl in actors.flares:
				if absf(float(et["x"]) - float(fl["x"])) < 5.2 and float(et["retreat"]) <= 0.0:
					et["retreat"] = 4.0
					et["dir"] = 1 if float(et["x"]) >= float(fl["x"]) else -1
					AudioEngine.play_sfx("elder")
					GameState.float_text_requested.emit(float(et["x"]), 2.6, "REPELLED", Color(0.61, 0.90, 0.93))
		var enode: Node3D = et["node"]
		enode.position = Vector3(float(et["x"]), sin(Time.get_ticks_msec() * 0.003) * 0.18, -0.45)
		var eglow := et["glow"] as OmniLight3D
		eglow.light_color = Color(0.86, 0.78, 0.44) if GameState.elder_pacified else Color(0.42, 0.88, 0.94)
		eglow.light_energy = 1.35 if GameState.elder_pacified else (2.4 if float(et["alert"]) > 0.0 else 0.7)


func _update_mythos_creatures(dt: float) -> void:
	# 1. Pabodie Geophone Thumper Spikes (9s rhythmic seismic decoy)
	for i in range(actors.thumper_nodes.size() - 1, -1, -1):
		var th: Dictionary = actors.thumper_nodes[i]
		th["life"] = float(th["life"]) - dt
		th["beat"] = float(th["beat"]) - dt
		if float(th["beat"]) <= 0.0:
			th["beat"] = 1.65
			var tx := float(th["x"])
			AudioEngine.play_sfx("thumper_hit", -5.0)
			actors.spawn_echo_ring(tx, 6.5)
			GameState.shoggoth_investigate_x = tx
			GameState.shoggoth_investigate_timer = 4.5
			if GameState.shoggoth_state == "STALK":
				GameState.shoggoth_state = "INVESTIGATE"
		if float(th["life"]) <= 0.0:
			if is_instance_valid(th.get("node")):
				(th["node"] as Node3D).queue_free()
			actors.thumper_nodes.remove_at(i)

	# 2. Flying Polyps (*The Shadow Out of Time*): semi-invisible wind predator blocked by closed bulkheads; immune to crimson flare stun!
	for pp in actors.polyp_nodes:
		pp["dusted"] = maxf(0.0, float(pp.get("dusted", 0.0)) - dt)
		pp["stun"] = maxf(0.0, float(pp.get("stun", 0.0)) - dt)
		pp["wind_cd"] = maxf(0.0, float(pp.get("wind_cd", 0.0)) - dt)
		pp["print_cd"] = maxf(0.0, float(pp.get("print_cd", 0.0)) - dt)
		if float(pp["stun"]) > 0.0:
			continue
		var prev_px := float(pp["x"])
		var next_px := prev_px + float(pp["dir"]) * 1.95 * dt
		if next_px <= float(pp["min_x"]):
			next_px = float(pp["min_x"])
			pp["dir"] = 1
		elif next_px >= float(pp["max_x"]):
			next_px = float(pp["max_x"])
			pp["dir"] = -1
		for bh in GameState.bulkheads:
			if bool(bh["closed"]) and not bool(bh["broken"]):
				var bx := float(bh["x"])
				if (prev_px < bx - 0.8 and next_px >= bx - 1.0) or (prev_px > bx + 0.8 and next_px <= bx + 1.0):
					next_px = prev_px
					pp["dir"] = -int(pp["dir"])
					break
		pp["x"] = next_px
		if float(pp["print_cd"]) <= 0.0 and absf(next_px - GameState.player_x) < 16.0:
			pp["print_cd"] = 1.45
			actors.spawn_debris(next_px, 0.15, Color(0.54, 0.44, 0.76), 2)
		var pd := absf(next_px - GameState.player_x)
		if pd < 3.4 and not GameState.hidden_full and not GameState.in_low_tunnel and GameState.player_y < 1.95 and float(pp["wind_cd"]) <= 0.0:
			pp["wind_cd"] = 3.6
			AudioEngine.play_sfx("polyp_wind")
			var push_dir := 1.0 if GameState.player_x >= next_px else -1.0
			GameState.player_vx = push_dir * 7.2
			GameState.take_damage(10.0, 12.0, "FLYING POLYP VORTEX!")

	# 3. Mi-Go Fungoid Scouts (*The Whisperer in Darkness*): elevated catwalk sentry & buzzing voice mimicry
	for mg in actors.migo_nodes:
		mg["retreat"] = maxf(0.0, float(mg.get("retreat", 0.0)) - dt)
		mg["mimic_cd"] = maxf(0.0, float(mg.get("mimic_cd", 0.0)) - dt)
		var mspd := 3.6 if float(mg["retreat"]) > 0.0 else 1.45
		mg["x"] = clampf(float(mg["x"]) + float(mg["dir"]) * mspd * dt, float(mg["min_x"]), float(mg["max_x"]))
		if float(mg["x"]) <= float(mg["min_x"]) + 0.05:
			mg["dir"] = 1
		elif float(mg["x"]) >= float(mg["max_x"]) - 0.05:
			mg["dir"] = -1
		var md := absf(float(mg["x"]) - GameState.player_x)
		if md < 10.5 and float(mg["mimic_cd"]) <= 0.0 and float(mg["retreat"]) <= 0.0:
			mg["mimic_cd"] = 8.5
			AudioEngine.play_sfx("migo_buzz", -6.0)
			if GameState.callout_cd <= 0.0:
				GameState.callout_cd = 4.5
				var m_msg := MythosData.translate_alien_utterance("migo", "mimic") if (GameState.has_brain_cylinder and GameState.brain_cylinder_active) else "A buzzing voice from the upper catwalk... imitating human speech!"
				GameState.field_thought.emit(m_msg, 2.8)
		# UV beam dispels Mi-Go fake crate lures automatically!
		if GameState.uv_mode and GameState.lamp_on and String(mg.get("lure_id", "")) != "":
			var lid := String(mg["lure_id"])
			for h in GameState.hotspots:
				if String(h["id"]) == lid and not bool(h.get("dispelled", false)) and absf(float(h["x"]) - GameState.player_x) < 10.0:
					h["dispelled"] = true
					if is_instance_valid(mg.get("lure_node")):
						(mg["lure_node"] as Node3D).visible = false
					world_builder.refresh_prop_visuals()
					GameState.float_text_requested.emit(float(h["x"]), float(h["y"]) + 0.9, "MI-GO LURE EXPOSED!", Color(0.74, 0.46, 0.96))
		if float(mg["retreat"]) <= 0.0 and not GameState.hidden_full and absf(GameState.player_y - float(mg["y"])) < 0.85 and md < 1.35:
			mg["retreat"] = 2.6
			mg["dir"] = -int(mg["dir"])
			AudioEngine.play_sfx("migo_buzz")
			GameState.take_damage(9.0, 11.0, "MI-GO NIPPER!")

	# 4. Brown Jenkin / Rat-Thing Scurriers (*Dreams in the Witch House*): contest low crawlways unless flushed by fast Slide + Lamp ON or Flare!
	for rt in actors.rat_nodes:
		rt["flushed"] = maxf(0.0, float(rt.get("flushed", 0.0)) - dt)
		rt["bite_cd"] = maxf(0.0, float(rt.get("bite_cd", 0.0)) - dt)
		if float(rt["flushed"]) > 0.0:
			continue
		rt["x"] = clampf(float(rt["x"]) + float(rt["dir"]) * 2.5 * dt, float(rt["min_x"]), float(rt["max_x"]))
		if float(rt["x"]) <= float(rt["min_x"]) + 0.04:
			rt["dir"] = 1
		elif float(rt["x"]) >= float(rt["max_x"]) - 0.04:
			rt["dir"] = -1
		var rd := absf(float(rt["x"]) - GameState.player_x)
		if GameState.player_y < 0.95 and rd < 2.2 and GameState.slide_timer > 0.04 and GameState.lamp_on and GameState.battery > 0.0:
			rt["flushed"] = 9.5
			AudioEngine.play_sfx("rats_wall")
			GameState.float_text_requested.emit(float(rt["x"]), 1.1, "RAT-THING FLUSHED!", Color(0.95, 0.88, 0.62))
			continue
		if GameState.in_low_tunnel and rd < 1.05 and float(rt["bite_cd"]) <= 0.0:
			rt["bite_cd"] = 2.4
			AudioEngine.play_sfx("rats_wall")
			GameState.battery = maxf(0.0, GameState.battery - 10.0)
			GameState.take_damage(7.0, 10.0, "RAT-THING! (SLIDE + LAMP!)")

	# 5. Silent Night-Gaunts (*Dream-Quest*): zero-audio outdoor high-shelf swoopers broken by [X] Ice-Pick swing or [V] Camera Flash!
	for ng in actors.night_gaunt_nodes:
		ng["retreat"] = maxf(0.0, float(ng.get("retreat", 0.0)) - dt)
		var target_ny := float(ng["home_y"])
		if float(ng["retreat"]) > 0.0:
			ng["swooping"] = false
			target_ny = float(ng["home_y"]) + 1.5
			ng["x"] = clampf(float(ng["x"]) + float(ng["dir"]) * 3.8 * dt, float(ng["min_x"]), float(ng["max_x"]))
		else:
			var on_shelf := GameState.player_y >= float(ng["shelf_y"]) - 0.45 and absf(GameState.player_x - float(ng["x"])) < 5.2
			ng["swooping"] = on_shelf
			if on_shelf:
				var sdir := 1 if GameState.player_x >= float(ng["x"]) else -1
				ng["dir"] = sdir
				ng["x"] = move_toward(float(ng["x"]), GameState.player_x, 3.6 * dt)
				target_ny = GameState.player_y + 0.85
				if absf(float(ng["x"]) - GameState.player_x) < 1.05 and absf(float(ng["y"]) - (GameState.player_y + 0.85)) < 0.65:
					ng["retreat"] = 3.8
					GameState.player_vx = -float(sdir) * 6.8
					GameState.take_damage(8.0, 10.0, "NIGHT-GAUNT GRAPPLE! [X] PICK!")
			else:
				ng["x"] = clampf(float(ng["x"]) + float(ng["dir"]) * 1.8 * dt, float(ng["min_x"]), float(ng["max_x"]))
				if float(ng["x"]) <= float(ng["min_x"]) + 0.05:
					ng["dir"] = 1
				elif float(ng["x"]) >= float(ng["max_x"]) - 0.05:
					ng["dir"] = -1
		ng["y"] = lerpf(float(ng["y"]), target_ny, clampf(dt * 4.5, 0.0, 1.0))

	# 6. Colour Out of Space drifting iridescent globules
	for cg in actors.colour_globules:
		cg["phase"] = float(cg["phase"]) + dt * 1.8
		cg["x"] = clampf(float(cg["x"]) + float(cg["dir"]) * 1.15 * dt, float(cg["min_x"]), float(cg["max_x"]))
		if float(cg["x"]) <= float(cg["min_x"]) + 0.05:
			cg["dir"] = 1
		elif float(cg["x"]) >= float(cg["max_x"]) - 0.05:
			cg["dir"] = -1
		cg["y"] = float(cg["base_y"]) + sin(float(cg["phase"])) * 0.55
		if absf(float(cg["x"]) - GameState.player_x) < 0.95 and absf(float(cg["y"]) - (GameState.player_y + 1.0)) < 1.05 and GameState.invuln <= 0.0:
			GameState.battery = maxf(0.0, GameState.battery - 14.0)
			if GameState.battery <= 0.0:
				GameState.lamp_on = false
				GameState.uv_mode = false
			GameState.take_damage(4.0, 9.0, "COLOUR DRAIN! -14% BAT")


func _update_survival_and_ambience(dt: float, cur_zone: Dictionary, in_ruins: bool, is_sea: bool) -> void:
	var diff := GameState.get_difficulty()
	var is_miskatonic := GameState.act_branch == "miskatonic"
	var near_stove := (GameState.chapter == 1 or is_miskatonic) and absf(GameState.player_x - GameState.stove_x) < 3.4
	if is_sea:
		GameState.heat = minf(100.0, GameState.heat + 0.9 * dt)
	elif near_stove:
		GameState.heat = minf(100.0, GameState.heat + 20.0 * dt)
	elif is_miskatonic:
		# Heated Arkham academic buildings drain core heat gently only in the deep catacombs
		var cat_drain := 0.28 if String(cur_zone.get("type", "")) == "miskatonic_catacombs" else 0.06
		GameState.heat = maxf(0.0, GameState.heat - cat_drain * float(diff["heat_drain"]) * dt)
	else:
		var arch: Dictionary = cur_zone.get("archetype", {})
		var heat_mul: float = float(arch.get("heat_mul", 1.0))
		GameState.heat = maxf(0.0, GameState.heat - (0.35 * heat_mul if in_ruins else 1.2) * float(diff["heat_drain"]) * dt)
		if GameState.heat <= 0.0:
			GameState.trigger_ending("cold", "FROZEN IN SILENCE", "The polar gale drains the last warmth from your limbs before you can reach the stove.")
			return

	# Battery drain: 2.4x when Tillinghast UV Filter is active; 2.2x inside Aerolite Colour crater radius!
	var bat_mul := 1.0
	if GameState.uv_mode and GameState.has_uv_lens and GameState.lamp_on:
		bat_mul *= 2.4
		GameState.uv_continuous_time += dt
		if GameState.uv_continuous_time > 9.5:
			GameState.sanity = maxf(1.0, GameState.sanity - 1.8 * dt)
	else:
		GameState.uv_continuous_time = maxf(0.0, GameState.uv_continuous_time - dt * 2.0)

	for ar in GameState.aerolites:
		if absf(float(ar["x"]) - GameState.player_x) < float(ar.get("radius", 4.4)):
			bat_mul *= 2.2
			break

	if GameState.lamp_on and GameState.battery > 0.0:
		GameState.battery = maxf(0.0, GameState.battery - 0.52 * bat_mul * float(diff["battery_drain"]) * dt)
		if GameState.battery <= 0.0:
			GameState.lamp_on = false
			GameState.uv_mode = false
	elif bat_mul > 1.8 and GameState.battery > 0.0:
		# Aerolite meteoric field inductively bleeds a fraction of battery even with lamp off
		GameState.battery = maxf(0.0, GameState.battery - 0.25 * dt)

	# Cursed Mi-Go Brain-Cylinder whispers gently when standing completely motionless
	if GameState.has_brain_cylinder and GameState.brain_cylinder_active and absf(GameState.player_vx) < 0.15:
		GameState.sanity = maxf(1.0, GameState.sanity - 0.35 * dt)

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

	# Ambient SFX timers (including *The Rats in the Walls* sub-masonry proximity tell!)
	if (GameState.chapter == 1 or is_miskatonic) and absf(GameState.player_x - GameState.stove_x) < 8.5:
		_next_crackle -= dt
		if _next_crackle <= 0.0:
			AudioEngine.play_sfx("crackle", -10.0)
			_next_crackle = randf_range(0.5, 1.4)

	if in_ruins:
		_next_rats_scurry -= dt
		if _next_rats_scurry <= 0.0:
			var near_secret := false
			for sw in GameState.secret_walls:
				if bool(sw["cracked"]) and absf(float(sw["x"]) - GameState.player_x) < 11.5:
					near_secret = true
					break
			if near_secret or (GameState.hidden and GameState.sanity < 45.0):
				AudioEngine.play_sfx("rats_wall", -7.0 if near_secret else -11.0)
				_next_rats_scurry = randf_range(4.2, 7.5)
			else:
				_next_rats_scurry = 2.5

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
			w["hp"] = float(w["hp"]) - (1.0 if GameState.has_pickaxe else 0.35)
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

	# Shatter refractive Eryx ice-glass barriers with 3 Ice-Pick strikes
	for ew in GameState.eryx_walls:
		if not bool(ew.get("bypassed", false)) and absf(float(ew["x"]) - hit_x) < 2.1:
			ew["hp"] = float(ew.get("hp", 3.0)) - (1.2 if GameState.has_pickaxe else 0.4)
			ew["revealed"] = 5.0
			hit = true
			AudioEngine.play_sfx("hit")
			actors.spawn_debris(float(ew["x"]), 1.5, Color(0.62, 0.92, 1.0), 7)
			if float(ew["hp"]) <= 0.0:
				ew["bypassed"] = true
				world_builder.refresh_prop_visuals()
				GameState.float_text_requested.emit(float(ew["x"]), 2.2, "ERYX CRYSTAL SHATTERED!", Color(0.61, 0.90, 0.93))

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

	for i in range(actors.icicles.size() - 1, -1, -1):
		var ic: Dictionary = actors.icicles[i]
		if bool(ic["falling"]) and absf(float(ic["x"]) - hit_x) < 2.0 and float(ic["y"]) < 2.8:
			AudioEngine.play_sfx("hit")
			actors.spawn_debris(float(ic["x"]), float(ic["y"]), Color(0.72, 0.90, 0.98), 8)
			GameState.float_text_requested.emit(float(ic["x"]), 2.0, "SHATTER", Color(0.87, 0.89, 0.87))
			(ic["node"] as Node3D).queue_free()
			actors.icicles.remove_at(i)
			hit = true

	# Break Night-Gaunt silent swoop on high outdoor shelves with mid-air / ledge Ice-Pick swing!
	for ng in actors.night_gaunt_nodes:
		if float(ng["retreat"]) <= 0.0 and absf(float(ng["x"]) - hit_x) < 2.4 and absf(float(ng["y"]) - (GameState.player_y + 1.1)) < 1.8:
			ng["retreat"] = 6.5
			ng["swooping"] = false
			GameState.kills += 1
			AudioEngine.play_sfx("hit")
			actors.spawn_debris(float(ng["x"]), float(ng["y"]), Color(0.06, 0.06, 0.09), 7)
			GameState.float_text_requested.emit(float(ng["x"]), float(ng["y"]) + 0.6, "NIGHT-GAUNT REPELLED!", Color(0.87, 0.89, 0.87))
			hit = true

	# Drive off Mi-Go Fungoid Scouts & smash fake voice-mimic lures on upper catwalks
	for mg in actors.migo_nodes:
		if float(mg["retreat"]) <= 0.0 and absf(float(mg["x"]) - hit_x) < 2.3 and absf(float(mg["y"]) - GameState.player_y) < 1.1:
			mg["retreat"] = 5.8
			mg["dir"] = 1 if float(mg["x"]) >= GameState.player_x else -1
			GameState.kills += 1
			AudioEngine.play_sfx("migo_buzz")
			GameState.float_text_requested.emit(float(mg["x"]), float(mg["y"]) + 1.2, "MI-GO DRIVEN OFF!", Color(0.86, 0.54, 0.72))
			hit = true

	for pg in actors.penguin_nodes:
		if absf(float(pg["x"]) - hit_x) < 1.4 and GameState.player_y < 0.8:
			GameState.penguin_harmed = true

	if absf(GameState.shoggoth_x - hit_x) < 2.6 and GameState.shoggoth_stun <= 0.0:
		var push := 1.0 if GameState.shoggoth_x >= GameState.player_x else -1.0
		GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 2.5, 2.5, GameState.world_len - 2.5)
		GameState.shoggoth_flash = 2.0
		GameState.shake = 0.5
		AudioEngine.play_sfx("hit")
		GameState.float_text_requested.emit(GameState.shoggoth_x, 2.4, "REPELLED", Color(0.95, 0.41, 0.33))
		hit = true

	if not actors.elder_node.is_empty() and not GameState.elder_pacified and absf(float(actors.elder_node["x"]) - hit_x) < 2.5 and float(actors.elder_node["retreat"]) <= 0.0:
		actors.elder_node["retreat"] = 3.2
		actors.elder_node["dir"] = 1 if float(actors.elder_node["x"]) >= GameState.player_x else -1
		AudioEngine.play_sfx("elder")
		GameState.float_text_requested.emit(float(actors.elder_node["x"]), 2.6, "DRIVEN BACK", Color(0.61, 0.90, 0.93))
		hit = true

	if hit:
		GameState.hit_stop = 0.038
		GameState.shake = maxf(GameState.shake, 0.36)
		GameState.emit_echo(hit_x, 7.0, 4.8)


func _throw_flare() -> void:
	var fkind := _resolve_available_flare_kind()
	if fkind == "":
		GameState.toast_requested.emit("No flares left!", 2.2)
		return
	if fkind == "ibn_ghazi":
		GameState.ibn_flares -= 1
	else:
		GameState.flares -= 1
	GameState.throw_timer = 0.3
	actors.spawn_flare(GameState.player_x + float(GameState.player_dir) * 0.5, GameState.player_dir, NAN, NAN, NAN, fkind)
	GameState.shake = maxf(GameState.shake, 0.35)
	AudioEngine.play_sfx("flare")
	GameState.emit_echo(GameState.player_x, 12.0, 7.5)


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

	for ew in GameState.eryx_walls:
		if not bool(ew.get("bypassed", false)) and absf(float(ew["x"]) - cx) < 6.2:
			ew["bypassed"] = true
			actors.spawn_debris(float(ew["x"]), 1.6, Color(0.62, 0.92, 1.0), 14)
			GameState.float_text_requested.emit(float(ew["x"]), 2.3, "ERYX WALL BREACHED!", Color(0.61, 0.90, 0.93))

	for fp in GameState.fungal_patches:
		if not bool(fp["purged"]) and absf(float(fp["x"]) - cx) < 5.5:
			fp["purged"] = true

	for pp in actors.polyp_nodes:
		if absf(float(pp["x"]) - cx) < 7.5:
			pp["stun"] = 6.5
			pp["dusted"] = 9.0
			var p_push := 1.0 if float(pp["x"]) >= cx else -1.0
			pp["x"] = clampf(float(pp["x"]) + p_push * 5.0, float(pp["min_x"]), float(pp["max_x"]))
			AudioEngine.play_sfx("polyp_wind")
			GameState.float_text_requested.emit(float(pp["x"]), 2.4, "POLYP BLAST-STUNNED!", Color(0.74, 0.46, 0.96))

	for mg in actors.migo_nodes:
		if absf(float(mg["x"]) - cx) < 6.5:
			mg["retreat"] = 7.0

	for rt in actors.rat_nodes:
		if absf(float(rt["x"]) - cx) < 6.0:
			rt["flushed"] = 12.0

	for pg in actors.penguin_nodes:
		if absf(float(pg["x"]) - cx) < 4.0:
			GameState.penguin_harmed = true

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
			GameState.battery = minf(100.0, GameState.battery + 45.0)
			var extra_lines: Array[String] = []
			if GameState.exposed_plates > 0:
				var dev_n := GameState.exposed_plates
				GameState.exposed_plates = 0
				GameState.developed_plates += dev_n
				var ins_gain := float(dev_n) * 20.0
				GameState.insight = minf(100.0, GameState.insight + ins_gain)
				GameState.unlock_curio("pickman_camera")
				extra_lines.append("DARKROOM TRAY: Developed %d glass plate%s (+%d Insight)." % [dev_n, "" if dev_n == 1 else "s", roundi(ins_gain)])
				if GameState.sanity < 50.0:
					var creepy := "DARKROOM ANOMALY (Pickman's Lens): Behind the carved stone in Plate #%d stands a fifth stooped silhouette that was not visible to your naked eye when the magnesium fired." % GameState.developed_plates
					extra_lines.append(creepy)
					GameState.add_journal_note("pickman_plate_%d" % GameState.developed_plates, "mural", "DEVELOPED GLASS PLATE #%d" % GameState.developed_plates, "Pickman Anomaly", creepy)
				else:
					GameState.add_journal_note("plate_dev_%d" % GameState.developed_plates, "note", "DEVELOPED EXPEDITION PLATES (%d)" % GameState.developed_plates, "Photographic Proof", "Silver-gelatin negatives confirm five-fold pre-Cambrian architecture beyond all doubt.")
			if GameState.ibn_ghazi_craft_unlocked and GameState.ibn_flares < 3:
				GameState.ibn_flares += 1
				extra_lines.append("ARMITAGE FORMULA: Synthesized +1 Ibn-Ghazi Chemical Salt Flare [T/F].")
			var save_lbl := "Miskatonic Geology Lab" if GameState.act_branch == "miskatonic" else "Lake's Camp Stove"
			GameState.save_run(save_lbl)
			AudioEngine.play_sfx("flask")
			GameState.float_text_requested.emit(GameState.player_x, 2.3, "+HEAT · +BAT · SAVED", Color(0.72, 0.52, 0.24))
			hud.refresh()
			var stove_title := "GEOLOGY HALL · BURNER & DARKROOM" if GameState.act_branch == "miskatonic" else "LAKE'S CAMP · STOVE & DARKROOM TRAY"
			var stove_body := "Warm burner heat restores core temperature, recharges your headlamp battery, and checkpoints your journal."
			if not extra_lines.is_empty():
				stove_body += "\n\n" + "\n\n".join(extra_lines)
			modals.open_log(stove_title, stove_body, "Heat 100% · Battery +45% · Saved", [])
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
			GameState.flares = mini(6, GameState.flares + 2)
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
			GameState.flares = mini(6, GameState.flares + 1)
			GameState.battery = minf(100.0, GameState.battery + 25.0)
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.3)) + 1.25, "+1 CHARGE [C] · +1 FLARE", Color(1.0, 0.60, 0.41))
			world_builder.refresh_prop_visuals()
			hud.refresh()
		"pickman_camera":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.has_camera = true
			GameState.camera_plates += 4
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 0.0)) + 2.0, "1931 PLATE CAMERA [V] (+4 PLATES)", Color(1.0, 0.92, 0.66))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.open_log("1931 FOLDING PLATE CAMERA ('PICKMAN'S LENS')", "Recovered a 1931 Graflex bellows camera with 4 glass plates and magnesium flash-powder pan.\n\nPress [V] to fire a blinding magnesium flash cone (banishes the Haunter of the Dark, breaks Night-Gaunts, stuns Shoggoths, and exposes archival glass plates). Develop exposed plates at any Camp Stove / Darkroom for +20 Insight each.", "Press [V] Flash & Snap", [])
		"uv_lens_kit":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.has_uv_lens = true
			GameState.battery = minf(100.0, GameState.battery + 25.0)
			AudioEngine.play_sfx("uv_hum")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 0.0)) + 2.0, "TILLINGHAST UV FILTER [U]", Color(0.74, 0.46, 0.96))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.open_log("TILLINGHAST UV QUARTZ HEADLAMP FILTER", "Ground violet quartz prism clip built from Crawford Tillinghast's 1920 optical notes.\n\nPress [U] to toggle ultraviolet headlamp illumination (2.4x battery drain)—exposing invisible Flying Polyps, refractive Eryx crystal barriers, Mi-Go illusions, and 37° non-Euclidean folds!", "Press [U] Toggle UV", [])
		"ibn_ghazi_tin":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.ibn_flares += 2
			GameState.ibn_ghazi_craft_unlocked = true
			GameState.active_flare_kind = "ibn_ghazi"
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 0.0)) + 1.8, "+2 IBN-GHAZI SALT FLARES [T/F]", Color(0.36, 0.96, 0.92))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.open_log("POWDER OF IBN-GHAZI CHEMICAL SALT FLARES", "Prepared from Dr. Henry Armitage's 1928 Dunwich notes.\n\nPress [T] to cycle between Crimson and Ibn-Ghazi Salt Flares, then hold/release [F] to lob. Blue-green particulate clouds coat invisible Flying Polyps for 9.5s and dispel Mi-Go illusions.", "+2 Ibn-Ghazi Flares [T/F]", [])
		"ammonia_kit":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.ammonia_ampoules += 2
			GameState.active_gadget = "ammonia"
			AudioEngine.play_sfx("ammonia_hiss")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 0.0)) + 1.9, "+2 AMMONIA AMPOULES [G]", Color(0.61, 0.90, 0.93))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.open_log("DR. MUÑOZ'S AMMONIA COOLING AMPOULES", "Volatile endothermic salts formulated by Dr. Muñoz (*Cool Air*).\n\nPress [G] (cycle gadgets with [B]) to snap an ampoule: instantly drops body Heat by -28% in exchange for 12s of complete thermal invisibility and immunity to scalding steam vents & Shunned mold.", "+2 Ammonia Ampoules [B/G]", [])
		"thumper_kit":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.thumper_spikes += 2
			GameState.active_gadget = "thumper"
			AudioEngine.play_sfx("thumper_hit")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 0.0)) + 1.9, "+2 GEOPHONE THUMPERS [G]", Color(0.86, 0.75, 0.54))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.open_log("PABODIE'S CLOCKWORK GEOPHONE THUMPER", "Spring-wound brass seismic spike from Prof. Frank Pabodie's drilling kit.\n\nPress [G] (cycle gadgets with [B]) to drive a 9-second rhythmic decoy spike into the stone—luring the Shoggoth away while revealing secret walls and Eryx barriers on your Surveyor Strip.", "+2 Geophone Spikes [B/G]", [])
		"crookes_kit":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.has_crookes_tube = true
			GameState.active_gadget = "crookes"
			GameState.battery = minf(100.0, GameState.battery + 35.0)
			AudioEngine.play_sfx("crookes_zap")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 0.0)) + 1.9, "CROOKES CATHODE TUBE [G]", Color(0.42, 0.96, 1.0))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.open_log("CROOKES CATHODE-RAY DISCHARGE TUBE", "High-voltage vacuum discharge tube adapted from Miskatonic's Physics Wing.\n\nSelect with [B] and fire with [G] (-35% Battery) to blast away Shunned phosphorescent mold, stun wind-vortex Flying Polyps, and remotely ignite nearby Elder Beacons & Campus Wards!", "Crookes Tube [B/G]", [])
		"brain_cylinder":
			if GameState.crates_looted.has(hid):
				modals.open_log("YUGGOTH BRASS BRAIN-CYLINDER", "Acoustic neural leads are currently %s." % ("ACTIVE" if GameState.brain_cylinder_active else "MUTED"), "Relic", [
					{"label": "Mute Neural Leads" if GameState.brain_cylinder_active else "Reconnect Neural Leads", "action": _on_toggle_brain_cylinder},
					{"label": "Step Back", "action": modals.close_log},
				])
				return
			GameState.crates_looted[hid] = true
			GameState.has_brain_cylinder = true
			GameState.brain_cylinder_active = true
			GameState.insight = minf(100.0, GameState.insight + 15.0)
			GameState.unlock_curio("brain_cylinder")
			AudioEngine.play_sfx("migo_buzz")
			GameState.add_journal_note(hid, "mural", "MI-GO BRASS BRAIN-CYLINDER", "+15 Insight", "Ribbed rustless Yuggoth canister (*The Whisperer in Darkness*). Translates Elder Thing piping, Mi-Go buzzing, and Shoggoth mimicry into live English subtitles.")
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.open_log("YUGGOTH BRASS BRAIN-CYLINDER TRANSCEIVER", "A ribbed cylinder of alien lustre wired to twin ocular lenses and acoustic leads.\n\nTranslates Elder Thing piping, Mi-Go voice mimicry, and Shoggoth calls into English field thoughts (+15 Insight), at the cost of a faint telepathic hum while standing still.", "Live Alien Subtitles", [])
		"museum_cabinet":
			_open_museum_curio_cabinet()
		"migo_lure":
			h["dispelled"] = true
			AudioEngine.play_sfx("migo_buzz")
			GameState.emit_echo(float(h["x"]), 18.0, 8.0)
			GameState.sanity = maxf(1.0, GameState.sanity - 6.0)
			world_builder.refresh_prop_visuals()
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.2)) + 1.1, "VOICE-MIMIC TRAP! +18 ECHO", Color(0.95, 0.41, 0.33))
			hud.refresh()
		"zann_pipe", "gilman_sextant", "yith_scroll", "u29_hydrophone", "geology_assay":
			if GameState.puzzle_locks.has(hid):
				modals.open_log(String(h.get("label", "SOLVED APPARATUS")).to_upper(), "Already harmonized and recorded in your Field Journal.", "Completed", [])
				return
			modals.open_mythos_puzzle(kind, hid, _on_mythos_puzzle_solved.bind(kind, h))
		"trapezohedron_box":
			var first_look := not GameState.puzzle_locks.has(hid)
			if first_look:
				GameState.puzzle_locks[hid] = true
				GameState.insight = minf(100.0, GameState.insight + 12.0)
				GameState.add_journal_note(hid, "mural", "THE SHINING TRAPEZOHEDRON", "+12 Insight", "Asymmetric metal box crinkly with prehistoric Yuggoth characters. Inside rests a dark crimson-striated polyhedron suspended by golden rods—never extinguish your lamp for long beside it.")
				hud.refresh()
			var t_choices := []
			if (not GameState.lamp_on) and GameState.insight >= 75.0:
				t_choices.append({
					"label": "Gaze into the Facets in Total Darkness (Three-Lobed Darkness)",
					"danger": true,
					"action": _on_ending_trapezohedron_dark
				})
			t_choices.append({"label": "Keep Light Burning & Step Back", "action": modals.close_log})
			modals.open_log("ASYMMETRIC BOX · THE SHINING TRAPEZOHEDRON", "Suspended inside the crinkly Elder iron lid hangs a many-faceted dark crystal pulsing with crimson striations. Total darkness awakens the winging thing inside—yet at >=75% Insight with your headlamp extinguished [L], other worlds glimmer within its facets.", "Light-Inversion Relic", t_choices)
		"u29_temple_shrine":
			modals.open_log("GLOWING SEAFLOOR TEMPLE · WRECK OF U-29", "Beyond Klt. Karl Heinrich von Altberg-Ehrenstein's rusted 1917 submarine hull blazes a colonnaded phosphor temple carved with dolphins. A rhythmic golden gleam beckons from within—while three pressure sluice beacons remain along the trench.", "The Temple (1917)", [
				{
					"label": "Answer the Blinding Gleam & Enter the Shrine (The Ivory Dolphin)",
					"danger": true,
					"action": _on_ending_u29_temple
				},
				{"label": "Resist the Compulsion & Light the Trench Beacons", "action": modals.close_log},
			])
		"leng_finale":
			var leng_choices := [
				{
					"label": "Sever the Kadath Rim & Return to Miskatonic University (Act III)",
					"action": _on_launch_miskatonic_from_log
				},
				{
					"label": "Seal the Western Pass & File the Leng Warning (The Plateau of Leng)",
					"action": _on_ending_leng_mirage
				},
				{
					"label": "Stand Watch Under the Winking Pole Star (Watchman of Olathoë)",
					"danger": true,
					"action": _on_ending_olathoe
				},
			]
			modals.open_log("THRESHOLD OF UNKNOWN KADATH · 24,000 FT", "At the summit of the black western range higher than Everest, cold violet light pours across a five-dimensional precipice linking Leng, Antarctica, and an ancient well beneath Arkham, Massachusetts.", "Antarctic Climax", leng_choices)
		"elder_tablet":
			var t_title: String = String(h.get("title", "STAR-ETCHED BASALT TABLET"))
			var t_text: String = String(h.get("text", "Incised star-diagrams record elevated five-sided galleries above the shoggoth hauling-pits."))
			if GameState.crates_looted.has(hid):
				modals.open_log(t_title, t_text, "Transcribed", [])
				return
			GameState.crates_looted[hid] = true
			GameState.insight = minf(100.0, GameState.insight + 20.0)
			GameState.flares = mini(6, GameState.flares + 1)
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
			GameState.flares = mini(6, GameState.flares + 1)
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
			elif GameState.logs_read < GameState.seeded_logs.size():
				var idx := GameState.logs_read
				GameState.logs_read += 1
				var entry_d: Dictionary = GameState.seeded_logs[idx]
				var deck_tag := String(entry_d.get("deck", "lake")).capitalize()
				var note: String = String(entry_d.get("text", ""))
				if deck_tag == "Armitage":
					GameState.insight = minf(100.0, GameState.insight + 6.0)
				GameState.add_journal_note("exp_log_%d" % idx, "note", "RECOVERED %s LOG (%d)" % [deck_tag.to_upper(), idx + 1], deck_tag, note)
				modals.open_log("RECOVERED EXPEDITION LOG · %s" % deck_tag.to_upper(), note, bonus, [])
			elif GameState.logs_read < GameState.LAKE_LOGS.size():
				var idx2 := GameState.logs_read
				GameState.logs_read += 1
				var note2: String = GameState.LAKE_LOGS[idx2]
				GameState.add_journal_note("lake_log_%d" % idx2, "note", "RECOVERED FIELD NOTE (%d/4)" % (idx2 + 1), "Lake", note2)
				modals.open_log("RECOVERED FIELD NOTE", note2, bonus, [])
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
			modals.open_log("WRECKED SLED · ICE PICK & DYNAMITE", "Recovered Lake's tempered steel ice pick and a bundled blasting charge.\n\nPress [X] to swing the pick. Jump [W] near elevated ledges to hook and mantle upward. Hold [F] or [C] to aim and lob flares or blasting charges.", "Ice Pick + Mantle + Charge", [])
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
			var ward_word := "WARD" if GameState.act_branch == "miskatonic" else "BEACON"
			GameState.float_text_requested.emit(float(h["x"]), 3.0, "%s %d/3 LIT" % [ward_word, lit_count], Color(0.61, 0.90, 0.93))
			if lit_count >= 3:
				_handle_all_beacons_lit()
			else:
				GameState.shoggoth_flash = 2.6
				AudioEngine.play_tekeli_li("swarm", 0.9, GameState.shoggoth_x - GameState.player_x)
				var rem := 3 - lit_count
				var noun := "campus ward" if GameState.act_branch == "miskatonic" else "beacon"
				GameState.field_thought.emit("%d %s%s left—the protoplasm is surging faster!" % [rem, noun, "" if rem == 1 else "s"], 2.8)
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


func _open_museum_curio_cabinet() -> void:
	var arch := GameState.load_archive()
	var unlocked: Array = arch.get("curios", ["none"])
	var choices := []
	for ck in MythosData.CURIO_ORDER:
		if unlocked.has(ck):
			var c_meta: Dictionary = MythosData.MUSEUM_CURIOS[ck]
			var eq_tag := " [EQUIPPED]" if GameState.equipped_curio == ck else ""
			choices.append({
				"label": "%s%s" % [c_meta["name"], eq_tag],
				"action": _on_equip_museum_curio.bind(String(ck))
			})
	choices.append({"label": "Close Cabinet", "action": modals.close_log})
	modals.open_log(
		"MISKATONIC MUSEUM · SPECIAL COLLECTIONS CABINET",
		"Mahogany-and-brass exhibition case curating artifacts recovered from Ross Island, Vermont, Dunwich, and Arkham (%d / %d unlocked). Select an unlocked Curio to equip its field kit immediately:" % [unlocked.size(), MythosData.CURIO_ORDER.size()],
		"Persistent Archive",
		choices
	)


func _on_mythos_puzzle_solved(kind: String, h: Dictionary) -> void:
	var hid := String(h["id"])
	GameState.puzzle_locks[hid] = true
	var hx := float(h["x"])
	var hy := float(h.get("y", 0.0))

	match kind:
		"zann_pipe":
			GameState.elder_pacified = true
			GameState.insight = minf(100.0, GameState.insight + 18.0)
			GameState.sanity = minf(100.0, GameState.sanity + 12.0)
			GameState.echo = maxf(0.0, GameState.echo - 20.0)
			GameState.add_journal_note(hid, "mural", "FIVE-REED HARMONIC RECONCILIATION", "+18 Insight", "Sounding the five-fold counter-chord flattened the void dissonance. Nearby Awakened Elder Things recognize you as a fellow mind of science.")
			GameState.float_text_requested.emit(hx, hy + 2.0, "ELDER HARMONIZED! +18 INS", Color(0.61, 0.90, 0.93))
			hud.refresh()
			modals.open_log("FIVE-REED COUNTER-CHORD · ELDER RECONCILIATION", "Pure five-fold brass overtones echo down the vault. The Awakened Elder Thing lowers its radial stalks in unmistakable scientific recognition—men of another age!", "+18 Insight · +12 Sanity · Elder Reconciled", [])
		"gilman_sextant":
			GameState.folds_revealed = true
			GameState.insight = minf(100.0, GameState.insight + 18.0)
			for ew in GameState.eryx_walls:
				ew["bypassed"] = true
			world_builder.refresh_prop_visuals()
			GameState.add_journal_note(hid, "mural", "NON-EUCLIDEAN 225° SEXTANT LOCK", "+18 Insight", "Walter Gilman's hyperbolic prism sight collapsed nearby refractive barriers and marked all 37° spatial folds on your Surveyor Strip.")
			GameState.float_text_requested.emit(hx, hy + 2.0, "225° SPACE FOLDED! +18 INS", Color(0.74, 0.46, 0.96))
			hud.refresh()
			modals.open_log("GILMAN'S SEXTANT · 225° HYPERBOLIC ALIGNMENT", "As the horizon mirror and violet Elder prism lock onto 225°, refractive crystal barriers fold flat across the fourth dimension and every 37° shortcut illuminates on your Surveyor Strip!", "+18 Insight · Barriers Folded", [])
		"yith_scroll":
			GameState.insight = minf(100.0, GameState.insight + 22.0)
			var revealed_g := ""
			for i in range(3):
				if String(GameState.known_glyphs[i]) == "" and i < GameState.gate_code.size():
					GameState.known_glyphs[i] = String(GameState.gate_code[i])
					revealed_g = " Seal %s is [ %s ]." % [["I", "II", "III"][i], GameState.gate_code[i]]
					break
			GameState.add_journal_note(hid, "mural", "YITHIAN CURVILINEAR SCROLL (1935)", "+22 Insight", "Beneath the pre-Cambrian wave-script lies a cursive English plate in your own 1935 handwriting addressed to Prof. Nathaniel Wingate Peaslee.%s" % revealed_g)
			GameState.float_text_requested.emit(hx, hy + 2.0, "1935 SCROLL DECODED! +22 INS", Color(0.61, 0.90, 0.93))
			hud.refresh()
			var y_choices := []
			if bool(GameState.radio_used.get("yith_1935", false)) or GameState.dossier == "1935-PEASLEE" or GameState.act_branch == "miskatonic":
				y_choices.append({
					"label": "Complete the Mind-Exchange to 1935 Australia (Shadow Out of Time)",
					"danger": true,
					"action": _on_ending_yith_displacement
				})
			y_choices.append({"label": "Seal Cylinder & Continue", "action": modals.close_log})
			modals.open_log("YITHIAN CUSTODIAL SCROLL-CASE · YOUR 1935 HANDWRITING", "The three pre-Cambrian wave strips click into phase, exposing an English brass plate engraved in your own handwriting four years in the future:\n\n\"WILLIAM DYER — GREAT SANDY DESERT, JULY 1935. BEWARE THE WHISTLING UPWARD WINDS.\"%s" % revealed_g, "+22 Insight", y_choices)
		"u29_hydrophone":
			GameState.insight = minf(100.0, GameState.insight + 16.0)
			GameState.sonar_ping_timer = 11.0
			var pre_lit := false
			for b in GameState.beacons:
				if not bool(b["lit"]):
					b["lit"] = true
					pre_lit = true
					break
			if not pre_lit:
				GameState.charges += 1
			world_builder.refresh_prop_visuals()
			GameState.add_journal_note(hid, "note", "U-29 HYDROPHONE BEARING LOCK", "+16 Insight", "1917 Kaiserliche Marine Morse ping triangulated the abyssal conduit and inductively charged the nearest sluice ward.")
			GameState.float_text_requested.emit(hx, hy + 2.0, "HYDROPHONE LOCKED! +16 INS", Color(0.61, 0.90, 0.93))
			hud.refresh()
			var all_lit := GameState.beacons.size() >= 3 and bool(GameState.beacons[0]["lit"]) and bool(GameState.beacons[1]["lit"]) and bool(GameState.beacons[2]["lit"])
			if pre_lit and all_lit:
				_handle_all_beacons_lit()
			else:
				modals.open_log("U-29 BRASS HYDROPHONE · RESONANCE LOCKED", "Dual acoustic ear-tubes peak in unison as your Morse ping echoes back from the seafloor conduit.\n\n(+16 Insight · 11s Deep Sonar Lock · %s)" % ("1 Beacon/Ward Remotely Charged!" if pre_lit else "+1 Blasting Charge [C]"), "1917 Naval Array", [])
		"geology_assay":
			GameState.assay_buff = "tokl_shield"
			GameState.insight = minf(100.0, GameState.insight + 16.0)
			GameState.battery = minf(100.0, GameState.battery + 30.0)
			GameState.ibn_flares += 1
			GameState.add_journal_note(hid, "note", "1931 MINERALOGY ASSAY", "+16 Insight", "Specific-gravity & acid-streak classification isolated non-terrestrial metal—reinforcing your field coat (-20% damage taken) and yielding +1 Ibn-Ghazi flare.")
			GameState.float_text_requested.emit(hx, hy + 2.0, "ASSAY COMPLETE! -20% DMG · +1 IBN", Color(0.86, 0.75, 0.54))
			hud.refresh()
			modals.open_log("DEPT. OF GEOLOGY · MINERALOGY ASSAY VERIFIED", "Your specific-gravity balance and acid-streak test isolate non-terrestrial Yuggoth-Innsmouth alloy.\n\n(+16 Insight · +30% Battery · +1 Ibn-Ghazi Flare · -20% Hazard Damage Shield)", "Assay Verified", [])


func _handle_all_beacons_lit() -> void:
	if GameState.act_branch == "miskatonic":
		var mu_choices := [
			{
				"label": "Seal the Six-Thousand-Step Well & Save Arkham (Guardians of Miskatonic)",
				"action": _on_ending_miskatonic_guardian
			},
		]
		if GameState.elder_pacified and not GameState.penguin_harmed:
			mu_choices.append({
				"label": "Ratify the Miskatonic-Elder Scientific Accord (Men of Another Age)",
				"action": _on_ending_elder_kinship
			})
		if GameState.developed_plates >= 2 and GameState.insight >= 85.0:
			mu_choices.append({
				"label": "Publish the Developed Plates to Halt Starkweather-Moore",
				"danger": true,
				"action": _on_ending_starkweather_warn
			})
		modals.open_log("MISKATONIC UNIVERSITY · ALL 3 CAMPUS WARDS ENGAGED", "Across Orne Memorial Library, the Physics Wing, and the Six-Thousand-Step Catacombs beneath Arkham, three Elder-Miskatonic wards flare against the storm, driving the surging protoplasm back down the abyssal conduit!", "Arkham Saved · Act III Finale", mu_choices)
		return

	if GameState.act_branch == "knyan_strata":
		var next_s := GameState.endless_stratum + 1
		var kn_choices := [
			{
				"label": "Descend Deeper into Stratum %d (%s)" % [next_s, "Red-Lit Yoth" if next_s == 2 else "Lightless N'kai"],
				"danger": true,
				"action": _on_descend_knyan.bind(next_s)
			},
			{
				"label": "Seal the Subterranean Mound & File Dossier (Light on the Abyss)",
				"action": _on_beacon_ending_watch
			},
		]
		modals.open_log("STRATUM %d BRAZIERS KINDLED" % GameState.endless_stratum, "Cyan fire holds back the formless spawn of the lower crust. Will you seal this stratum or descend deeper toward N'kai?", "Endless Descent", kn_choices)
		return

	# Antarctic Act II (Subterranean Sea or Wreck of U-29): keep Choice 0 & Choice 1 intact for full backwards compatibility, plus v4.0.0 endings & Act III Miskatonic transition!
	if GameState.insight >= 95.0 or GameState.elder_pacified or GameState.act_branch == "u29_trench":
		var sea_choices := [
			{"label": "Hold the Beacons & Stand Watch (Light on the Abyss)", "action": _on_beacon_ending_watch},
			{"label": "Chart the Western Mirage Beyond the Rim (Beyond the Mountains)", "danger": true, "action": _on_beacon_ending_insight},
		]
		if GameState.elder_pacified and not GameState.penguin_harmed:
			sea_choices.append({
				"label": "Parley with the Awakened Old Ones (Men of Another Age)",
				"action": _on_ending_elder_kinship
			})
		if GameState.difficulty == "hard" and GameState.developed_plates >= 2 and GameState.insight >= 90.0:
			sea_choices.append({
				"label": "Transmit Photographic Proof Against Starkweather-Moore",
				"action": _on_ending_starkweather_warn
			})
		sea_choices.append({
			"label": "Ascend the Western Range to the Plateau of Leng (Antarctic Finale)",
			"danger": true,
			"action": _on_enter_leng_from_log
		})
		sea_choices.append({
			"label": "Return to Miskatonic University, Arkham (Launch Act III Campaign)",
			"action": _on_launch_miskatonic_from_log
		})
		modals.open_log("ABYSSAL PIER · ALL BEACONS LIT", "Cyan fire drives the Shoggoth beneath the black tide. Beyond the sunless ocean, higher peaks and the long voyage back to Miskatonic University await.", "Act II Climax", sea_choices)
	else:
		_on_beacon_ending_watch()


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


func _on_beacon_ending_insight() -> void:
	modals.close_log()
	GameState.trigger_ending("insight", "BEYOND THE MOUNTAINS", "Your decoded tablets and anatomical sketches unlock the Elder star-charts. Across the glowing sea rises a forbidden western range no human eye was meant to map. Seed %s — %d severed, %d%% Insight." % [GameState.seed_code, GameState.kills, roundi(GameState.insight)])


func _on_toggle_brain_cylinder() -> void:
	GameState.brain_cylinder_active = not GameState.brain_cylinder_active
	modals.close_log()
	hud.refresh()


func _on_equip_museum_curio(curio_key: String) -> void:
	GameState.equipped_curio = curio_key
	GameState.save_settings()
	GameState.apply_equipped_curio()
	modals.close_log()
	var c_short := String(MythosData.MUSEUM_CURIOS.get(curio_key, {}).get("short", curio_key)).to_upper()
	GameState.float_text_requested.emit(GameState.player_x, 2.2, "EQUIPPED: %s" % c_short, Color(0.61, 0.90, 0.93))
	hud.refresh()


func _on_ending_trapezohedron_dark() -> void:
	modals.close_log()
	GameState.trigger_ending("trapezohedron_dark", "THREE-LOBED DARKNESS", "With your carbide lamp cold and full cosmic Insight unlocked, you stare deep into the Shining Trapezohedron. Worlds of dark spiral towers revolve across Yuggoth and beyond—and in the Arkham steeple-darkness, the Three-Lobed Burning Eye opens as your own.")


func _on_ending_u29_temple() -> void:
	modals.close_log()
	GameState.trigger_ending("u29_temple", "THE IVORY DOLPHIN", "Like Klt. von Altberg-Ehrenstein before you, you lower your instruments and walk calmly through the phosphor colonnade where carved ivory dolphins smile beneath a sunless ocean.")


func _on_ending_leng_mirage() -> void:
	modals.close_log()
	GameState.trigger_ending("leng_mirage", "THE PLATEAU OF LENG", "Standing at 24,000 feet above the subterranean sea where the western mirage meets Unknown Kadath, you topple the five-pointed threshold stone so nothing from Leng can follow you back to Ross Island.")


func _on_ending_olathoe() -> void:
	modals.close_log()
	GameState.trigger_ending("madness", "WATCHMAN OF OLATHOË", "The cold Pole Star winks overhead like an evil eye, promising that Antarctica and 1931 are only a brief fever-dream before dawn breaks over marble Olathoë.")


func _on_ending_yith_displacement() -> void:
	modals.close_log()
	GameState.trigger_ending("yith_displacement", "THE SHADOW OUT OF TIME", "Matching the 1935 radio drift to the Great Race's rustless cylinder projects your consciousness across four years into the black basalt vaults beneath the Great Sandy Desert—saving your Antarctic testimony beside Prof. Peaslee before the winds rise.")


func _on_ending_miskatonic_guardian() -> void:
	modals.close_log()
	GameState.trigger_ending("miskatonic_guardian", "GUARDIANS OF MISKATONIC", "Orne Library's Necronomicon vault, the Tillinghast Physics Ward, and the Six-Thousand-Step Catacomb Conduit lock in blazing cyan harmony. With Armitage, Wilmarth, and Peaslee beside you in rainy Arkham, the Antarctic breach beneath Miskatonic University is sealed. Seed %s — %d%% Insight." % [GameState.seed_code, roundi(GameState.insight)])


func _on_ending_elder_kinship() -> void:
	modals.close_log()
	GameState.trigger_ending("elder_kinship", "MEN OF ANOTHER AGE", "Through five-reed harmonic counter-piping and restraint toward their subterranean flock, the Awakened Elder Things salute you as a fellow scholar—radiates, vegetables, monsters, star-spawn, yet men of another age!")


func _on_ending_starkweather_warn() -> void:
	modals.close_log()
	GameState.trigger_ending("starkweather_warn", "THE STARKWEATHER-MOORE DOSSIER", "Backed by %d developed darkroom glass plates and %d%% Miskatonic Insight, your Arkham Gazette dossier forces the cancellation of the Starkweather-Moore Antarctic expedition before humanity wakes the deeper abyss." % [GameState.developed_plates, roundi(GameState.insight)])


func _on_descend_knyan(next_s: int) -> void:
	modals.close_log()
	GameState.enter_knyan_stratum(next_s, true)


func _on_enter_leng_from_log() -> void:
	modals.close_log()
	GameState.enter_leng_plateau()


func _on_launch_miskatonic_from_log() -> void:
	modals.close_log()
	launch_miskatonic_act()


func _on_gate_seal() -> void:
	modals.close_log()
	GameState.start_climax("seal")


func _on_gate_open() -> void:
	modals.close_log()
	GameState.start_climax("open")


func _open_gate_decision() -> void:
	var dest_lbl := "Chapter II: Subterranean Sea"
	if GameState.gate_route == "u29_trench":
		dest_lbl = "Act II-B: Wreck of U-29 & Dagon Trench"
	elif GameState.gate_route == "leng_plateau":
		dest_lbl = "Antarctic Finale: Plateau of Leng"
	modals.open_log("FIVE-POINTED GATE", "The basalt star-wheels grind into alignment [%s]. Piping surges up from the abyss behind you:" % dest_lbl, "Final Decision", [
		{"label": "Seal the Gate & Flee to Camp (Escape Chase)", "action": _on_gate_seal},
		{"label": "Unseal the Gate & Descend (%s)" % dest_lbl, "danger": true, "action": _on_gate_open},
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

