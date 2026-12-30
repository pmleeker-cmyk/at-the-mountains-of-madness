extends Node3D
class_name MainGame
## The game scene: owns the world, actors and UI nodes, runs the frame loop,
## routes input, and starts, saves, resumes and restarts runs.
##
## The gameplay itself lives in the parts below (scripts/world/gameplay/).

@onready var world_builder: WorldBuilder3D = $WorldBuilder
@onready var actors: Actors3D = $Actors
@onready var _post_fx_rect: ColorRect = $PostFXLayer/PostFXRect
@onready var hud: HudUI = $UILayer/HudUI
@onready var modals: ModalsUI = $UILayer/ModalsUI

var player := PlayerController.new(self)
var tools := FieldTools.new(self)
var hazards := Hazards.new(self)
var predators := Predators.new(self)
var interactions := Interactions.new(self)
var survival := Survival.new(self)
var mythos := MythosCreatures.new(self)
var innsmouth := InnsmouthMechanics.new()
var dunwich := DunwichMechanics.new()
var rpg := RpgController.new(self)
var _last_fx_strain: float = -1.0
var _last_fx_is_study: bool = false
var _last_fx_edge: float = -1.0
var _last_fx_chapter: int = -1
var _last_fx_frost: float = -1.0
var _last_fx_flash: float = -1.0
var _last_fx_flare: float = -1.0
var _last_fx_brightness: float = -1.0


func _ready() -> void:
	GameState.chapter_entered.connect(_on_chapter_entered)
	GameState.state_changed.connect(_on_state_changed)
	GameState.graphics_quality_changed.connect(world_builder.apply_graphics_quality)
	GameState.graphics_quality_changed.connect(actors.sync_rpg_camera_dof)
	GameState.campus_room_entered.connect(_on_campus_room_entered)
	actors.creatures_rebuilt.connect(mythos.rebuild)
	hud.actors = actors
	hud.game = self
	rpg.setup_ui($UILayer)
	# The Study is only the backdrop of the title screen here: no run has begun,
	# so nothing may be saved over the player's checkpoint and no play input runs.
	GameState.enter_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	GameState.player_x = 12.6
	modals.chapter_card.hide_chapter_card()
	rebuild_all()
	if absf(GameState.ui_text_scale - 1.0) > 0.01:
		MenuStyle.apply_text_scale(hud, GameState.ui_text_scale)
		MenuStyle.apply_text_scale(modals, GameState.ui_text_scale)
	# Run live simulation exclusively on fixed-rate physics ticks for frame-rate independence.
	set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if rpg != null and rpg.is_active():
			rpg.save_progress()


func rebuild_all() -> void:
	world_builder.rebuild_world()
	actors.rebuild_creatures()
	_reset_timers()
	hud.refresh()
	modals.title.sync_title_controls()


func _reset_timers() -> void:
	player.reset()
	hazards.reset()
	predators.reset()
	survival.reset()
	mythos.reset()
	innsmouth.reset()
	if GameState.chapter == 5:
		innsmouth.add_door("gilman_204", GameState.ZONE_LEN + 3.6)
	dunwich.reset(GameState.ZONE_LEN * 3.0 + 6.0)


static func chapter_checkpoint_label(ch: int) -> String:
	match ch:
		0:
			return "Miskatonic Campus"
		1:
			return "Chapter I: Lake's Camp & The City"
		2:
			return "Chapter II: Subterranean Sea"
		3:
			return "Chapter III: The Violet Rim"
		4:
			return "Chapter IV: Miskatonic Blackout"
		5:
			return "Chapter V: The Shadow Over Innsmouth"
		6:
			return "Chapter VI: The Dunwich Horror"
		7:
			return "Chapter VII: Glacial Threshold of Commoriom"
		8:
			return "Chapter VIII: The Black Stone of Stregoicavar"
		_:
			return "Expedition Log"


func save_checkpoint(label: String) -> void:
	GameState.checkpoint_x = GameState.player_x
	if GameState.chapter == 5 and innsmouth != null:
		GameState.innsmouth_saved_state = innsmouth.serialize()
	elif GameState.chapter == 6 and dunwich != null:
		GameState.dunwich_saved_state = dunwich.serialize()
	GameState.save_run(label)


func _on_chapter_entered(ch: int) -> void:
	if ch == 5 and innsmouth != null:
		innsmouth.reset()
		innsmouth.add_door("gilman_204", GameState.ZONE_LEN + 3.6)
	elif ch == 6 and dunwich != null:
		dunwich.reset(GameState.ZONE_LEN * 3.0 + 6.0)
	world_builder.rebuild_world()
	actors.rebuild_creatures()
	if hud != null:
		hud.clear_transients()
	AudioEngine.play_sfx("page_turn" if ch == 0 else "chapter_chord")
	modals.chapter_card.show_chapter_card()
	if GameState.started and not GameState.ended:
		save_checkpoint(chapter_checkpoint_label(ch))


## Walk through a campus door: the screen dips to black, the next room is built, and it fades back in.
func travel_campus_room(room: String) -> void:
	if GameState.chapter != 0 or not GameState.CAMPUS_ROOMS.has(room) or room == GameState.campus_room:
		return
	modals.dialog.close_log()
	AudioEngine.play_sfx("door_open")
	GameState.enter_campus_room(room)


func _on_campus_room_entered(room: String) -> void:
	world_builder.rebuild_world()
	actors.rebuild_creatures()
	actors.snap_camera()
	player.reset()
	hud.refresh()
	_start_room_fade()
	if GameState.started and not GameState.ended:
		GameState.toast_requested.emit(String(GameState.CAMPUS_ROOMS[room]["name"]), 2.2)
		GameState.save_run("Miskatonic Campus")


var _room_fade: ColorRect
var _room_fade_tween: Tween


func _start_room_fade() -> void:
	if _room_fade == null:
		_room_fade = ColorRect.new()
		_room_fade.name = "RoomFade"
		_room_fade.color = Color(0.02, 0.014, 0.01, 1.0)
		_room_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_room_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		$PostFXLayer.add_child(_room_fade)
	if _room_fade_tween and _room_fade_tween.is_valid():
		_room_fade_tween.kill()
	_room_fade.modulate.a = 1.0
	_room_fade.visible = true
	_room_fade_tween = create_tween()
	_room_fade_tween.tween_interval(0.08)
	_room_fade_tween.tween_property(_room_fade, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_room_fade_tween.tween_callback(func(): _room_fade.visible = false)


func is_room_fading() -> bool:
	return _room_fade != null and _room_fade.visible


func _on_state_changed() -> void:
	world_builder.refresh_prop_visuals()
	hud.refresh()


func _deactivate_rpg_if_needed() -> void:
	if rpg != null and rpg.is_active():
		rpg.state.active = false
		if rpg.ui != null:
			rpg.ui.visible = false
		if actors != null:
			actors.set_rpg_fixed_camera(false)
			actors.set_rpg_dyer_look_target(false)


func start_rpg_case(slot_idx: int = -1, preserve_rng_seed: bool = false) -> bool:
	return rpg.start_new_case(slot_idx, preserve_rng_seed)


func continue_rpg_case(slot_idx: int = -1) -> bool:
	return rpg.continue_case(slot_idx)


func start_expedition() -> void:
	_deactivate_rpg_if_needed()
	GameState.started = true
	GameState.run_start_msec = Time.get_ticks_msec()
	GameState.run_elapsed_sec = 0.0
	modals.title.hide_title()
	modals.ending.hide_ending()
	hud.set_gameplay_visible(true)
	AudioEngine.play_tekeli_li("beckon", 0.65, GameState.shoggoth_x - GameState.player_x)
	var d_lbl: String = GameState.get_difficulty()["label"]
	var mut_lbls := GameState.get_active_mutator_labels()
	var mut_suffix := (" · " + " + ".join(mut_lbls)) if not mut_lbls.is_empty() else ""
	GameState.toast_requested.emit("%s (%s%s)" % [GameState.get_world_date_label(), d_lbl, mut_suffix], 3.0)
	hud.refresh()


func start_miskatonic_campus(roll_fresh_world: bool = false) -> void:
	_deactivate_rpg_if_needed()
	if roll_fresh_world:
		GameState.return_expedition_ngplus = false
		GameState.is_daily_dispatch = false
		GameState.campus_preps.clear()
		GameState.campus_clues.clear()
		GameState.campus_day = 0
		GameState.campus_period = 0
		GameState.letters_sent.clear()
		GameState.letters_received.clear()
		GameState.campus_specs.clear()
		GameState.weird_tales_read.clear()
		GameState.faculty_spoken.clear()
		GameState.campus_gramophone_on = false
		GameState.ensure_default_background_applied()
		GameState.build_expedition(GameState.random_seed_code(), GameState.difficulty)
		GameState.run_elapsed_sec = 0.0
	modals.title.hide_title()
	modals.ending.hide_ending()
	modals.dialog.close_log()
	hud.set_gameplay_visible(true)
	GameState.started = true
	GameState.ended = false
	GameState.run_start_msec = Time.get_ticks_msec()
	GameState.enter_miskatonic_campus()
	actors.snap_camera()
	hud.refresh()


func launch_antarctic_expedition() -> void:
	modals.dialog.close_log()
	GameState.is_daily_dispatch = false
	if GameState.is_tutorial_active() and GuidedOpening.step_chapter(GameState.tutorial_step) == 0:
		GameState.set_tutorial_step("jump", true)
	GameState.build_expedition(GameState.random_seed_code(), GameState.difficulty)
	GameState.apply_campus_preps()
	rebuild_all()
	start_expedition()


func launch_innsmouth_expedition() -> void:
	modals.title.hide_title()
	modals.ending.hide_ending()
	modals.dialog.close_log()
	hud.set_gameplay_visible(true)
	GameState.is_daily_dispatch = false
	GameState.build_expedition(GameState.random_seed_code(), GameState.difficulty)
	GameState.enter_innsmouth_expedition()
	GameState.run_start_msec = Time.get_ticks_msec()
	GameState.run_elapsed_sec = 0.0
	rebuild_all()
	hud.refresh()


func launch_dunwich_expedition() -> void:
	modals.title.hide_title()
	modals.ending.hide_ending()
	modals.dialog.close_log()
	hud.set_gameplay_visible(true)
	GameState.is_daily_dispatch = false
	GameState.build_expedition(GameState.random_seed_code(), GameState.difficulty)
	GameState.enter_dunwich_expedition()
	GameState.run_start_msec = Time.get_ticks_msec()
	GameState.run_elapsed_sec = 0.0
	rebuild_all()
	hud.refresh()


func launch_hyperborea_expedition() -> void:
	modals.title.hide_title()
	modals.ending.hide_ending()
	modals.dialog.close_log()
	hud.set_gameplay_visible(true)
	GameState.is_daily_dispatch = false
	GameState.build_expedition(GameState.random_seed_code(), GameState.difficulty)
	GameState.enter_hyperborea_expedition()
	GameState.run_start_msec = Time.get_ticks_msec()
	GameState.run_elapsed_sec = 0.0
	rebuild_all()
	hud.refresh()


func launch_stregoicavar_expedition() -> void:
	modals.title.hide_title()
	modals.ending.hide_ending()
	modals.dialog.close_log()
	hud.set_gameplay_visible(true)
	GameState.is_daily_dispatch = false
	GameState.build_expedition(GameState.random_seed_code(), GameState.difficulty)
	GameState.enter_stregoicavar_expedition()
	GameState.run_start_msec = Time.get_ticks_msec()
	GameState.run_elapsed_sec = 0.0
	rebuild_all()
	hud.refresh()


func start_miskatonic_university(fresh_run: bool = false) -> void:
	if fresh_run or not GameState.started or GameState.ended:
		GameState.is_daily_dispatch = false
		GameState.ensure_default_background_applied()
		GameState.build_expedition(GameState.random_seed_code(), GameState.difficulty)
		GameState.run_elapsed_sec = 0.0
	modals.title.hide_title()
	modals.ending.hide_ending()
	modals.dialog.close_log()
	hud.set_gameplay_visible(true)
	GameState.started = true
	GameState.ended = false
	GameState.run_start_msec = Time.get_ticks_msec()
	GameState.enter_miskatonic_university()
	hud.refresh()


func resume_saved_expedition() -> bool:
	if not GameState.load_saved_run():
		GameState.toast_requested.emit("No expedition checkpoint found.", 2.4)
		return false
	world_builder.rebuild_world()
	actors.rebuild_creatures()
	_reset_timers()
	if GameState.chapter == 5 and not GameState.innsmouth_saved_state.is_empty():
		innsmouth.deserialize(GameState.innsmouth_saved_state)
	elif GameState.chapter == 6 and not GameState.dunwich_saved_state.is_empty():
		dunwich.deserialize(GameState.dunwich_saved_state)
	GameState.started = true
	modals.title.hide_title()
	modals.ending.hide_ending()
	modals.chapter_card.hide_chapter_card()
	hud.set_gameplay_visible(true)
	AudioEngine.play_sfx("paper")
	if GameState.escape_active:
		GameState.toast_requested.emit("THE HALL IS COLLAPSING — FLEE BACK TO LAKE'S CAMP!" if GameState.escape_mode == "seal" else "FIVE-POINTED GATE UNSEALING — SURVIVE UNTIL IT OPENS!", 4.0)
	GameState.toast_requested.emit("Resumed · %s" % GameState.get_world_date_label(), 3.6)
	hud.refresh()
	return true


func save_and_return_to_title() -> void:
	if rpg != null and rpg.is_active():
		rpg.save_and_return_to_title()
		return
	if not GameState.started or GameState.ended:
		return
	GameState.aim_active = false
	GameState.aim_kind = ""
	if GameState.chapter == 5:
		GameState.innsmouth_saved_state = innsmouth.serialize()
	elif GameState.chapter == 6:
		GameState.dunwich_saved_state = dunwich.serialize()
	GameState.save_run("Field Journal")
	modals.journal.toggle_journal(false)
	modals.radio.toggle_radio(false)
	modals.rubbing.close_mural_rubbing()
	modals.star_lock.close_star_lock()
	modals.puzzle.close_puzzle()
	modals.dialog.close_log()
	GameState.started = false
	hud.set_gameplay_visible(false)
	modals.title.show_title()


func return_to_title_screen() -> void:
	if rpg != null and rpg.is_active():
		rpg.exit_to_title()
		return
	GameState.aim_active = false
	GameState.aim_kind = ""
	modals.ending.hide_ending()
	modals.chapter_card.hide_chapter_card()
	modals.journal.toggle_journal(false)
	modals.radio.toggle_radio(false)
	modals.rubbing.close_mural_rubbing()
	modals.star_lock.close_star_lock()
	modals.puzzle.close_puzzle()
	modals.dialog.close_log()
	GameState.started = false
	GameState.ended = false
	hud.set_gameplay_visible(false)
	modals.title.show_title()


func restart_expedition(new_random_seed: bool) -> void:
	_deactivate_rpg_if_needed()
	if new_random_seed:
		GameState.return_expedition_ngplus = false
		GameState.is_daily_dispatch = false
	var target_seed := GameState.random_seed_code() if new_random_seed else GameState.seed_code
	modals.star_lock.close_star_lock()
	modals.puzzle.close_puzzle()
	modals.rubbing.close_mural_rubbing()
	GameState.build_expedition(target_seed, GameState.difficulty)
	rebuild_all()
	GameState.started = true
	modals.ending.hide_ending()
	hud.set_gameplay_visible(true)
	hud.refresh()


func _unhandled_input(event: InputEvent) -> void:
	if rpg != null and rpg.is_active():
		if rpg.handle_input(event):
			get_viewport().set_input_as_handled()
		return
	if not GameState.started:
		return

	if GameState.chapter_transition_timer > 0.0:
		if GameState.chapter_transition_timer < 2.0 and (_menu_confirm(event) or event.is_action_pressed("dash") or event.is_action_pressed("ui_cancel")):
			GameState.chapter_transition_timer = 0.0
			modals.chapter_card.hide_chapter_card()
			hud.refresh()
		return

	if event.is_action_pressed("toggle_journal"):
		if GameState.mythos_puzzle_open or GameState.star_lock_open or GameState.mural_rubbing_open or (GameState.dialogue_open and modals.dialog.has_choices()):
			get_viewport().set_input_as_handled()
			return
		player.cancel_aim()
		modals.journal.toggle_journal()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_mute"):
		GameState.muted = not GameState.muted
		GameState.save_settings()
		AudioEngine.apply_volume_settings()
		hud.refresh()
		return
	if event.is_action_pressed("ui_cancel"):
		if not modals.close_top():
			if GameState.aim_active:
				player.cancel_aim()
			elif not GameState.ended:
				modals.journal.open_settings_tab()
		get_viewport().set_input_as_handled()
		return

	# Apparatus puzzles: left/right and up/down adjust, Space is the puzzle's extra action, E confirms
	if GameState.mythos_puzzle_open:
		var pz := modals.puzzle
		if event.is_action_pressed("move_left"):
			pz.adjust_x(-1)
		elif event.is_action_pressed("move_right"):
			pz.adjust_x(1)
		elif _menu_confirm(event):
			pz.submit_attempt()
		elif _menu_step(event, "jump", "ui_up"):
			pz.adjust_y(1)
		elif _menu_step(event, "sneak", "ui_down"):
			pz.adjust_y(-1)
		elif _menu_step(event, "dash", ""):
			pz.trigger_aux_action()
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode <= KEY_5:
			pz.select_slot(event.keycode - KEY_1)
		else:
			return
		get_viewport().set_input_as_handled()
		return

	# Tactile 3-Ring Concentric Five-Pointed Star-Lock controls
	if GameState.star_lock_open:
		if event.is_action_pressed("move_left"):
			modals.star_lock.rotate_star_lock_ring(-1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("move_right"):
			modals.star_lock.rotate_star_lock_ring(1)
			get_viewport().set_input_as_handled()
			return
		if _menu_confirm(event):
			modals.star_lock.engage_star_lock()
			get_viewport().set_input_as_handled()
			return
		if _menu_step(event, "jump", "ui_up"):
			modals.star_lock.cycle_star_lock_ring(-1)
			get_viewport().set_input_as_handled()
			return
		if _menu_step(event, "sneak", "ui_down"):
			modals.star_lock.cycle_star_lock_ring(1)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var skc: int = event.keycode
			if skc >= KEY_1 and skc <= KEY_3:
				modals.star_lock.select_star_lock_ring(skc - KEY_1)
				get_viewport().set_input_as_handled()
				return
			elif skc == KEY_F:
				modals.star_lock.force_star_lock()
				get_viewport().set_input_as_handled()
				return
		return

	# Interactive Charcoal Mural Rubbing controls: SPACE/E sweep, 1-5 glyph identification
	if GameState.mural_rubbing_open:
		if _menu_confirm(event) or _menu_step(event, "dash", ""):
			modals.rubbing.sweep_mural_charcoal()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var mkc: int = event.keycode
			if mkc >= KEY_1 and mkc <= KEY_5:
				var g_idx: int = mkc - KEY_1
				if g_idx < GameState.SEAL_GLYPHS.size():
					modals.rubbing.guess_mural_glyph(String(GameState.SEAL_GLYPHS[g_idx]))
					get_viewport().set_input_as_handled()
					return
		return

	# Number keys 1-9 for log choices
	if GameState.dialogue_open and event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc >= KEY_1 and kc <= KEY_9:
			if modals.dialog.select_log_choice(kc - KEY_1):
				get_viewport().set_input_as_handled()
				return

	if event.is_action_pressed("toggle_radio"):
		if GameState.mythos_puzzle_open or GameState.star_lock_open or GameState.mural_rubbing_open or (GameState.dialogue_open and modals.dialog.has_choices()):
			get_viewport().set_input_as_handled()
			return
		player.cancel_aim()
		modals.radio.toggle_radio()
		get_viewport().set_input_as_handled()
		return

	if GameState.ended:
		return

	if GameState.dialogue_open:
		if _menu_confirm(event) or _menu_step(event, "dash", ""):
			if not modals.dialog.has_choices():
				modals.dialog.close_log()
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
				player.aim_toward_world(hit_p.x, maxf(0.14, hit_p.y))
		return

	if event.is_action_released("throw_flare") and GameState.aim_active and GameState.aim_kind == "flare":
		player.release_aimed_throw()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released("plant_charge") and GameState.aim_active and GameState.aim_kind == "charge":
		player.release_aimed_throw()
		get_viewport().set_input_as_handled()
		return

	var in_study := GameState.chapter == 0
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not in_study:
			if GameState.aim_active:
				player.release_aimed_throw()
			else:
				tools._swing_pick()
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_RIGHT and GameState.aim_active:
			player.cancel_aim()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("throw_flare"):
		if not in_study:
			player.begin_aim("flare")
	elif event.is_action_pressed("plant_charge"):
		if not in_study:
			player.begin_aim("charge")
	elif GameState.aim_active and (event.is_action_pressed("jump") or event.is_action_pressed("sneak")):
		# While holding F/C, W/S steers throw elevation in _process() instead of jumping/sliding
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_lamp"):
		if not in_study:
			GameState.lamp_on = (not GameState.lamp_on) and GameState.battery > 0.0
			AudioEngine.play_sfx("lamp_on" if GameState.lamp_on else "lamp_off")
			GameState.note_tutorial_lamp()
			hud.refresh()
	elif event.is_action_pressed("jump"):
		if not GameState.in_low_tunnel and not Input.is_physical_key_pressed(KEY_SHIFT):
			player.trigger_jump()
	elif event.is_action_released("jump"):
		if GameState.player_vy > 2.2:
			GameState.player_vy *= 0.45
	elif event.is_action_pressed("sneak"):
		if GameState.player_grounded and GameState.player_y > 0.15 and absf(GameState.player_vx) < 3.8 and GameState.crouch_tap_timer > 0.0:
			player.trigger_drop_through()
		else:
			GameState.crouch_tap_timer = 0.34
			if GameState.player_grounded and absf(GameState.player_vx) >= 4.0 and GameState.slide_timer <= 0.0 and GameState.dash_timer <= 0.0:
				player.trigger_slide()
	elif event.is_action_pressed("use_flask"):
		if not in_study:
			tools._use_flask()
	elif event.is_action_pressed("dash"):
		if GameState.player_grounded and GameState.player_y > 0.15 and Input.is_action_pressed("sneak"):
			player.trigger_drop_through()
		elif not GameState.in_low_tunnel:
			player._trigger_dash()
	elif event.is_action_pressed("attack"):
		if not in_study:
			player.cancel_aim()
			tools._swing_pick()
	elif event.is_action_pressed("camera_snap"):
		if not in_study:
			player.cancel_aim()
			tools.trigger_camera_flash()
	elif event.is_action_pressed("interact"):
		player.cancel_aim()
		var h := GameState.get_nearest_hotspot(2.9)
		if not h.is_empty():
			actors.play_interact()
			interactions.interact(h)
		elif GameState.chapter == 6 and dunwich != null and not dunwich.banished and not dunwich.is_entity_visible() and absf(dunwich.entity_x - GameState.player_x) <= 8.5:
			actors.play_interact()
			interactions.scatter_dunwich_powder_at_player()


## In a menu the controller's A button always confirms, whatever it does in
## play (it jumps). On the keyboard the Use key and Enter confirm.
func _menu_confirm(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		return event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_A
	if event is InputEventJoypadMotion:
		return false
	return event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")


## A keyboard play key that doubles as a menu key (W for up, Space for the
## extra action), or the menu direction itself. Controller play buttons do not
## double up, so jumping on A never also moves a dial.
func _menu_step(event: InputEvent, play_action: String, ui_action: String) -> bool:
	if ui_action != "" and event.is_action_pressed(ui_action):
		return true
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return false
	return event.is_action_pressed(play_action)


func _physics_process(delta: float) -> void:
	step_simulation(delta)


func _process(delta: float) -> void:
	step_simulation(delta)


func step_simulation(delta: float) -> void:
	var dt := minf(delta, 0.05)

	if GameState.chapter == 0:
		# The campus is calm: nothing ever freezes the frame or jolts the camera there
		GameState.hit_stop = 0.0
		GameState.shake = 0.0
		GameState.hit_flash = 0.0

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
			modals.chapter_card.hide_chapter_card()
			hud.refresh()
			var comp_line := GameState.get_companion_field_callout(GameState.chapter)
			if comp_line != "" and not GameState.ended:
				GameState.field_thought.emit(comp_line, 4.6)
			if GameState.chapter == 2 and not GameState.ended:
				GameState.field_thought.emit("A warm subterranean ocean... four miles beneath the mountains.", 3.6)
				GameState.toast_requested.emit("CHAPTER II: THE SUBTERRANEAN SEA — Ignite all 3 Elder Beacons [E]", 4.5)
				AudioEngine.play_tekeli_li("beckon", 0.85, GameState.shoggoth_x - GameState.player_x)
			elif GameState.chapter == 3 and not GameState.ended:
				GameState.field_thought.emit("Shattered sky-bridges facing an impossible black mountain range... attune the three Astral Pylons.", 3.8)
				GameState.toast_requested.emit("CHAPTER III: THE VIOLET RIM — Attune all 3 Astral Survey Pylons [E]", 4.5)
				AudioEngine.play_sfx("mirage_thunder", -5.0)
	elif modals.chapter_card.is_visible():
		modals.chapter_card.hide_chapter_card()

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
	world_builder.advance_expedition_air(dt, in_ruins, actors, mythos)
	AudioEngine.set_campus_room(GameState.campus_room if GameState.chapter == 0 else "", GameState.player_x)

	if _post_fx_rect and _post_fx_rect.material is ShaderMaterial:
		var smat := _post_fx_rect.material as ShaderMaterial
		var strain := clampf((65.0 - GameState.sanity) / 55.0, 0.0, 1.0)
		if GameState.started and GameState.echo > 70.0:
			strain = maxf(strain, (GameState.echo - 70.0) / 45.0)
		var is_study := GameState.chapter == 0
		var eff_strain := 0.0 if (is_study or not GameState.fx_chromatic_aberration) else (strain if GameState.started else 0.0)
		GameState.sync_insight_tier()
		world_builder.sync_dual_state_platforms(false, actors.flares)
		if absf(eff_strain - _last_fx_strain) > 0.002:
			_last_fx_strain = eff_strain
			smat.set_shader_parameter("sanity_strain", eff_strain)
		var is_rpg_study := is_study and rpg != null and rpg.is_active()
		var rpg_room := rpg.state.room_id if is_rpg_study else ""
		var room_ink: Dictionary = RpgStudyStage.room_ink_profile(rpg_room) if is_rpg_study else {}
		var rpg_ink_on := is_rpg_study and bool(room_ink.get("enabled", false))
		var eff_edge := 0.0
		if not is_study:
			eff_edge = 0.84 * GameState.outline_scale
		elif rpg_ink_on:
			eff_edge = float(room_ink.get("outline_strength", 0.80)) * GameState.outline_scale
		var eff_vignette := (0.16 if rpg_ink_on else 0.14) if is_rpg_study else (0.20 if is_study else 0.34)
		var last_fx_room := String(get_meta("_last_fx_room", ""))
		var last_fx_hatch := bool(get_meta("_last_fx_hatch", true))
		var last_fx_scale := float(get_meta("_last_fx_scale", -1.0))
		if is_study != _last_fx_is_study or absf(eff_edge - _last_fx_edge) > 0.002 \
				or is_rpg_study != bool(get_meta("_last_fx_rpg", false)) \
				or rpg_room != last_fx_room \
				or GameState.fx_cross_hatch != last_fx_hatch \
				or absf(GameState.outline_scale - last_fx_scale) > 0.002:
			set_meta("_last_fx_rpg", is_rpg_study)
			set_meta("_last_fx_room", rpg_room)
			set_meta("_last_fx_hatch", GameState.fx_cross_hatch)
			set_meta("_last_fx_scale", GameState.outline_scale)
			_last_fx_is_study = is_study
			_last_fx_edge = eff_edge
			var use_3d_ink := actors != null and actors.is_forward_plus()
			if actors != null:
				actors.set_depth_outline_profile(room_ink if rpg_ink_on else {})
				actors.set_depth_outline_strength(eff_edge)
			smat.set_shader_parameter("use_depth_outlines", 1.0 if use_3d_ink else 0.0)
			smat.set_shader_parameter("edge_strength", eff_edge)
			var ink_fac := clampf(GameState.outline_scale, 0.0, 1.0)
			if rpg_ink_on:
				smat.set_shader_parameter("chiaroscuro_steps", float(room_ink.get("chiaroscuro_steps", 0.22)) * ink_fac)
				smat.set_shader_parameter("hatch_strength", 0.0 if not GameState.fx_cross_hatch else (float(room_ink.get("hatch_strength", 0.28)) * ink_fac))
				smat.set_shader_parameter("dither_strength", float(room_ink.get("dither_strength", 0.010)))
				smat.set_shader_parameter("grain_strength", 0.008)
				smat.set_shader_parameter("contrast_boost", float(room_ink.get("contrast_boost", 0.10)))
			else:
				# Forward+ balance (v5.8, tuned on desktop Vulkan): its softer, fog-lit shadows take a firmer
				# tonal step and a heavier hatch before they read as inked; gl_compatibility keeps 0.28 / 0.26.
				smat.set_shader_parameter("chiaroscuro_steps", 0.0 if is_study else ((0.36 if use_3d_ink else 0.28) * ink_fac))
				smat.set_shader_parameter("hatch_strength", 0.0 if (is_study or not GameState.fx_cross_hatch) else ((0.50 if use_3d_ink else 0.26) * ink_fac))
				smat.set_shader_parameter("dither_strength", 0.0 if is_study else 0.020)
				smat.set_shader_parameter("grain_strength", 0.006 if is_rpg_study else (0.005 if is_study else 0.022))
				smat.set_shader_parameter("contrast_boost", 0.02 if is_rpg_study else (0.04 if is_study else 0.22))
			smat.set_shader_parameter("vignette_strength", eff_vignette)
		if GameState.chapter != _last_fx_chapter or is_rpg_study != bool(get_meta("_last_fx_rpg_tint", false)):
			set_meta("_last_fx_rpg_tint", is_rpg_study)
			_last_fx_chapter = GameState.chapter
			var s_tint := Vector3(0.86, 0.95, 1.08)
			var h_tint := Vector3(1.0, 1.0, 1.0)
			var bloom := 0.14
			match GameState.chapter:
				0:
					if is_rpg_study:
						s_tint = Vector3(0.90, 0.95, 1.08)
						h_tint = Vector3(1.05, 0.99, 0.90)
						bloom = 0.04 if not GameState.is_low_graphics() else 0.0
					else:
						s_tint = Vector3(1.04, 0.96, 0.88)
						h_tint = Vector3(1.06, 1.00, 0.90)
						bloom = 0.16
				1, 2, 3:
					s_tint = Vector3(0.84, 0.94, 1.10)
					h_tint = Vector3(0.98, 1.02, 1.06)
					bloom = 0.14
				4:
					s_tint = Vector3(0.88, 0.92, 1.06)
					h_tint = Vector3(0.96, 1.00, 1.08)
					bloom = 0.16
				5:
					s_tint = Vector3(0.84, 0.95, 1.05)
					h_tint = Vector3(1.06, 1.00, 0.86)
					bloom = 0.18
				6:
					s_tint = Vector3(1.02, 0.94, 0.84)
					h_tint = Vector3(1.00, 0.94, 1.10)
					bloom = 0.17
				7:
					s_tint = Vector3(0.80, 0.94, 1.14)
					h_tint = Vector3(0.94, 1.04, 1.10)
					bloom = 0.18
				8:
					s_tint = Vector3(1.08, 0.84, 0.86)
					h_tint = Vector3(1.12, 0.96, 0.84)
					bloom = 0.22
			smat.set_shader_parameter("shadow_tint", s_tint)
			smat.set_shader_parameter("highlight_tint", h_tint)
			smat.set_shader_parameter("bloom_strength", bloom)
		var eff_frost := 0.0
		if GameState.started and not is_study and not in_ruins and GameState.chapter == 1:
			eff_frost = clampf(GameState.gust_intensity * (0.35 if GameState.hidden else 0.92), 0.0, 1.0)
		if absf(eff_frost - _last_fx_frost) > 0.004:
			_last_fx_frost = eff_frost
			smat.set_shader_parameter("frost_amount", eff_frost)
		var eff_flash := 0.0
		if GameState.started and not is_study and GameState.camera_flash_timer > 0.0:
			eff_flash = clampf(GameState.camera_flash_timer / 0.25, 0.0, 1.0)
		if absf(eff_flash - _last_fx_flash) > 0.004:
			_last_fx_flash = eff_flash
			smat.set_shader_parameter("flash_pulse", eff_flash)
		var eff_flare := 0.0
		if GameState.started and not is_study and actors != null:
			for fl in actors.flares:
				var f_dist := absf(float(fl.get("x", -999.0)) - GameState.player_x)
				if f_dist < 8.5:
					eff_flare = maxf(eff_flare, clampf(1.0 - f_dist / 8.5, 0.0, 1.0))
		if absf(eff_flare - _last_fx_flare) > 0.004:
			_last_fx_flare = eff_flare
			smat.set_shader_parameter("flare_kiss", eff_flare)
		var eff_brightness := clampf(GameState.brightness, 0.5, 1.6)
		if absf(eff_brightness - _last_fx_brightness) > 0.002:
			_last_fx_brightness = eff_brightness
			smat.set_shader_parameter("brightness", eff_brightness)

		# Stage 1: pass Dyer's live viewport position & highlight factor to both post shaders
		var dyer_focus := GameState.get_dyer_highlight_factor() if GameState.started else 0.0
		var dyer_uv := Vector2(-10.0, -10.0)
		var dyer_depth := 11.4
		if GameState.started and get_viewport() != null:
			var active_cam: Camera3D = get_viewport().get_camera_3d()
			var dyer_mid := Vector3(GameState.player_x, GameState.player_y + 1.05, GameState.player_z)
			var vp_sz := get_viewport().get_visible_rect().size
			if active_cam != null and vp_sz.x > 1.0 and vp_sz.y > 1.0 and not active_cam.is_position_behind(dyer_mid):
				var sp: Vector2 = active_cam.unproject_position(dyer_mid)
				dyer_uv = Vector2(sp.x / vp_sz.x, sp.y / vp_sz.y)
				dyer_depth = maxf(2.0, active_cam.global_position.distance_to(dyer_mid))
		smat.set_shader_parameter("dyer_screen_uv", dyer_uv)
		smat.set_shader_parameter("dyer_focus_strength", dyer_focus)
		if actors != null:
			actors.update_depth_outline_focus(dyer_uv, dyer_depth, dyer_focus)

	if world_builder != null and actors != null:
		var occ := world_builder.update_occluder_fades(Vector3(GameState.player_x, GameState.player_y, GameState.player_z), dt) if GameState.started else false
		actors.set_dyer_occluded(occ)

	if rpg != null and rpg.is_active():
		rpg.update(dt)
		return

	if not GameState.started or GameState.ended:
		AudioEngine.set_acoustics(in_ruins, is_sea, false, false)
		actors.sync_visuals(dt, false)
		return

	# Full Menu Pause: freeze threats, Shoggoth, heat/battery drain
	if GameState.is_menu_paused():
		AudioEngine.set_acoustics(in_ruins, is_sea, GameState.hidden_full, true)
		actors.sync_visuals(dt, false)
		return

	GameState.run_elapsed_sec += dt
	AudioEngine.set_acoustics(in_ruins, is_sea, GameState.hidden_full, false)

	GameState.invuln = maxf(0.0, GameState.invuln - dt)
	GameState.frost_buffer_timer = maxf(0.0, GameState.frost_buffer_timer - dt)
	GameState.dash_cd = maxf(0.0, GameState.dash_cd - dt)
	GameState.swing_cd = maxf(0.0, GameState.swing_cd - dt)
	GameState.swing_timer = maxf(0.0, GameState.swing_timer - dt)
	GameState.throw_timer = maxf(0.0, GameState.throw_timer - dt)
	GameState.camera_cd = maxf(0.0, GameState.camera_cd - dt)
	GameState.camera_flash_timer = maxf(0.0, GameState.camera_flash_timer - dt)
	GameState.elder_clash_cd = maxf(0.0, GameState.elder_clash_cd - dt)
	GameState.hurt_timer = maxf(0.0, GameState.hurt_timer - dt)
	GameState.shoggoth_flash = maxf(0.0, GameState.shoggoth_flash - dt * 0.6)
	if GameState.shoggoth_stun > GameState.shoggoth_stun_max:
		GameState.shoggoth_stun_max = GameState.shoggoth_stun
	GameState.shoggoth_stun = maxf(0.0, GameState.shoggoth_stun - dt)
	if GameState.shoggoth_stun <= 0.0:
		GameState.shoggoth_stun_max = 0.0
	GameState.piping_pulse = maxf(0.0, GameState.piping_pulse - dt * 0.9)
	GameState.innsmouth_fog_horn_active = false
	if GameState.chapter == 5:
		var prev_tide_state := innsmouth.tide_state
		var tide := innsmouth.step(dt, GameState.player_y)
		var tide_state_now := String(tide["tide_state"])
		var tide_ready := GameState.ch5_zadok_heard and GameState.all_beacons_lit()
		var on_high_ground := GameState.player_y >= 1.2
		if prev_tide_state != "SURGE" and tide_state_now == "SURGE":
			GameState.ch5_surge_riding = tide_ready and on_high_ground
		if tide_state_now == "SURGE":
			if not tide_ready or not on_high_ground:
				GameState.ch5_surge_riding = false
		if prev_tide_state == "SURGE" and tide_state_now != "SURGE":
			if tide_ready and GameState.ch5_surge_riding and not GameState.ch5_tide_surge_survived:
				GameState.ch5_tide_surge_survived = true
				GameState.toast_requested.emit("You outlasted the spring tide surge on high ground — signal the Coast Guard cutter!", 3.2)
			GameState.ch5_surge_riding = false
		var tide_exposed := not in_ruins # Indoor Gilman House Upper Floors sit above street surge
		GameState.innsmouth_fog_horn_active = bool(tide["fog_horn_masking"])
		if String(tide["warning"]) != "":
			GameState.toast_requested.emit(String(tide["warning"]), 3.2)
		var in_surge_water := bool(tide["submerged"]) and not on_high_ground
		if in_surge_water and (tide_state_now == "SURGE" or (tide_exposed and GameState.frost_buffer_timer <= 0.0)):
			var surge_now := tide_state_now == "SURGE"
			GameState.heat = maxf(0.0, GameState.heat - ((10.5 * dt) if surge_now else float(tide["heat_drain"])))
			if surge_now:
				GameState.sanity = maxf(0.0, GameState.sanity - 4.5 * dt)
				GameState.hurt_timer = maxf(GameState.hurt_timer, 0.22)
			GameState.shake = maxf(GameState.shake, 0.16 if surge_now else 0.10)
			if GameState.callout_cd <= 0.0:
				GameState.callout_cd = 3.2
				GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.2, "SPRING TIDE SURGE — CLIMB!" if surge_now else "SPRING TIDE COLD!", Color(0.55, 0.88, 0.96))
			GameState.check_vitals()
		if tide_exposed and innsmouth.tide_level >= 1.48 and GameState.player_y < 0.8 and GameState.lamp_on and not GameState.lamp_hooded:
			GameState.lamp_on = false
			AudioEngine.play_sfx("drip", -2.0, 0.72)
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "SURGE DOUSED LAMP — CLIMB!", Color(0.52, 0.86, 0.98))
		var lamp_blazing := GameState.lamp_on and not GameState.lamp_hooded and GameState.battery > 0.0
		var prev_look := innsmouth.look_exposure
		var look_res := innsmouth.step_look(dt, lamp_blazing, GameState.player_y)
		if prev_look < 2.2 and innsmouth.look_exposure >= 2.2 and GameState.callout_cd <= 0.0:
			GameState.callout_cd = 3.2
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "EYES ON YOUR LAMP — HOOD OR CLIMB!", Color(0.95, 0.78, 0.44))
		if bool(look_res.get("exposed", false)) and GameState.shoggoth_stun <= 0.0:
			GameState.shoggoth_state = "HUNT"
			GameState.shoggoth_investigate_x = GameState.player_x
			GameState.shoggoth_investigate_timer = maxf(GameState.shoggoth_investigate_timer, 5.0)
			if GameState.callout_cd <= 0.0:
				GameState.callout_cd = 3.6
				GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.5, "THE LOOK — HOOD LAMP OR CLIMB!", Color(0.95, 0.62, 0.42))
		if bool(tide["fog_horn_masking"]):
			GameState.echo = maxf(0.0, GameState.echo - 6.0 * dt)
		var mask_s := " · FOG-HORN MASK" if bool(tide["fog_horn_masking"]) else ""
		if bool(look_res.get("exposed", false)):
			mask_s += " · THE LOOK"
		elif innsmouth.look_exposure >= 2.0:
			mask_s += " · WATCHED"
		if innsmouth.is_door_holding("gilman_204"):
			var p_res := innsmouth.advance_pursuer("gilman_204", dt)
			if bool(p_res["breached"]):
				AudioEngine.play_sfx("explosion", -4.0)
				GameState.shake = maxf(GameState.shake, 0.55)
				GameState.toast_requested.emit("GILMAN HOUSE DOOR SPLINTERED — KEEP TO THE UPPER TRANSOMS!", 3.2)
			else:
				mask_s += " · DOOR %.1fs" % float(p_res["remaining"])
		GameState.innsmouth_hud_status = "SPRING TIDE: %s (%.1fm)%s" % [tide_state_now, float(tide["tide_level"]), mask_s]
	elif GameState.chapter == 6:
		var d_res := dunwich.step(dt, GameState.player_x, GameState.hidden_full)
		GameState.ch6_horror_x = dunwich.entity_x
		GameState.ch6_horror_visible = dunwich.is_entity_visible()
		GameState.ch6_verses_done = dunwich.incantation_stage
		if float(d_res["tremor"]) > 0.65 and not bool(d_res["banished"]):
			GameState.shake = maxf(GameState.shake, float(d_res["tremor"]) * 0.18)
		if bool(d_res.get("dust_footprint", false)):
			actors.spawn_dunwich_footprint(dunwich.entity_x, 0.0)
		if bool(d_res.get("footstep_ripple", false)):
			actors.spawn_debris(dunwich.entity_x, 0.2, Color(0.55, 0.48, 0.36), 7)
			AudioEngine.play_sfx_at("impact_thwack", dunwich.entity_x - GameState.player_x, -10.0, 0.65)
		if bool(d_res.get("shock_warn", false)):
			AudioEngine.play_sfx_at("telegraph", dunwich.entity_x - GameState.player_x, -4.0)
			actors.spawn_sonic_pulse(dunwich.entity_x, 1.4, Color(0.76, 0.58, 1.0, 0.90), 3.0)
			GameState.float_text_requested.emit(dunwich.entity_x, 2.6, "UNSEEN TREMOR — DASH [SPACE]!", Color(0.84, 0.72, 1.0))
		if bool(d_res.get("shock_hit", false)) and GameState.dash_timer <= 0.0 and GameState.player_y < 1.2:
			actors.spawn_debris(dunwich.entity_x, 0.8, Color(0.72, 0.54, 0.96), 10)
			GameState.take_damage(8.0, 12.0, "DUNWICH HORROR!", dunwich.entity_x)
		var vis_s := "REVEALED (%.1fs)" % dunwich.entity_visible_timer if dunwich.is_entity_visible() else ("DUST FLOOR (%.0fs)" % dunwich.ground_dust_timer if dunwich.ground_dust_timer > 0.0 else "UNSEEN")
		GameState.dunwich_hud_status = "IBN-GHAZI: %s · ALTAR %d/3" % [vis_s, dunwich.incantation_stage]
	elif GameState.chapter == 7:
		# Chapter VII (Hyperborea) Counter-Play: burning flares project a Saturnian thermal ward against glacial cold
		var flare_at_arch := false
		for fl in actors.flares:
			if absf(float(fl["x"]) - GameState.player_x) < 4.5:
				GameState.heat = minf(100.0, GameState.heat + 5.5 * dt)
			if absf(float(fl["x"]) - GameState.gate_x) < 5.5:
				flare_at_arch = true
		GameState.ch7_flare_lit_at_arch = flare_at_arch
		var ready_for_arch := GameState.ch7_leaf_read and GameState.all_beacons_lit() and GameState.ch7_name_learned
		if ready_for_arch and absf(GameState.player_x - GameState.gate_x) <= 4.2 and flare_at_arch:
			var prev_hold := GameState.ch7_arch_hold_timer
			GameState.ch7_arch_hold_timer = minf(25.0, GameState.ch7_arch_hold_timer + dt)
			if prev_hold < 25.0 and GameState.ch7_arch_hold_timer >= 25.0:
				AudioEngine.play_sfx("beacon")
				GameState.toast_requested.emit("Eibon's arch is ready — seal the Polar Threshold!", 3.2)
	elif GameState.chapter == 8:
		var fire_lit := GameState.beacons.size() > 0 and bool(GameState.beacons[0].get("lit", false))
		var rate := 0.5 if fire_lit else 1.0
		var prev_mid := GameState.stregoicavar_midnight_timer
		GameState.stregoicavar_midnight_timer = maxf(0.0, GameState.stregoicavar_midnight_timer - dt * rate)
		var bx := float(GameState.beacons[0].get("x", 22.0)) if GameState.beacons.size() > 0 else 22.0
		if fire_lit:
			if absf(GameState.player_x - bx) < 4.8:
				GameState.heat = minf(100.0, GameState.heat + 4.0 * dt)
			if GameState.shoggoth_stun <= 0.0 and absf(GameState.shoggoth_x - bx) < 8.5:
				var rep_dir := 1.0 if GameState.shoggoth_x >= bx else -1.0
				GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 2.4)
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + rep_dir * 3.2, 2.5, GameState.world_len - 2.5)
				GameState.float_text_requested.emit(GameState.shoggoth_x, 2.6, "WATCH-FIRE REPULSION!", Color(1.0, 0.72, 0.34))
		if GameState.stregoicavar_midnight_timer > 0.0:
			# Sweeping Monolith Shadow: truly crosses the Black Stone (gate_x = 45.2) on every pass.
			GameState.ch8_shadow_phase += dt * 0.48
			var sweep_min := 14.0
			var sweep_max := maxf(GameState.gate_x + 3.8, GameState.world_len - 1.0)
			GameState.stregoicavar_shadow_x = lerpf(sweep_min, sweep_max, 0.5 * (1.0 + sin(GameState.ch8_shadow_phase)))
			if absf(GameState.stregoicavar_shadow_x - GameState.gate_x) <= 4.5:
				GameState.ch8_shadow_passed_since_strike = true
			var sheltered_by_fire := fire_lit and absf(GameState.player_x - bx) < 4.8
			if absf(GameState.player_x - GameState.stregoicavar_shadow_x) < 3.2 and not sheltered_by_fire and GameState.armitage_ward_timer <= 0.0:
				GameState.sanity = maxf(0.0, GameState.sanity - 2.4 * dt)
				if GameState.callout_cd <= 0.0:
					GameState.callout_cd = 2.6
					GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "MONOLITH SHADOW (-SAN)!", Color(0.86, 0.42, 0.96))
				GameState.check_vitals()
		else:
			if prev_mid > 0.0:
				GameState.stregoicavar_eclipse_timer = 10.0
				GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 10.0)
				GameState.ch8_post_midnight_cd = 0.0
				GameState.ch8_shadow_passed_since_strike = true
				world_builder.sync_dual_state_platforms(true, actors.flares)
				AudioEngine.play_sfx("clash_roar")
				GameState.shake = maxf(GameState.shake, 0.85)
				GameState.toast_requested.emit("MIDSUMMER MIDNIGHT ECLIPSE (10s) — ALL SPANS SOLID · SHATTER THE BLACK STONE!", 4.5)
			if GameState.ch8_post_midnight_cd > 0.0:
				GameState.ch8_post_midnight_cd = maxf(0.0, GameState.ch8_post_midnight_cd - dt)
				if GameState.ch8_post_midnight_cd <= 0.0:
					GameState.ch8_shadow_passed_since_strike = true
			elif not GameState.ch8_shadow_passed_since_strike:
				GameState.ch8_shadow_passed_since_strike = true
			if GameState.stregoicavar_eclipse_timer > 0.0:
				GameState.stregoicavar_eclipse_timer = maxf(0.0, GameState.stregoicavar_eclipse_timer - dt)
				if GameState.stregoicavar_eclipse_timer <= 0.0:
					world_builder.sync_dual_state_platforms(true, actors.flares)
			elif GameState.armitage_ward_timer <= 0.0:
				var dread_rate := 1.8 if fire_lit else 4.2
				GameState.sanity = maxf(0.0, GameState.sanity - dread_rate * dt)
				GameState.shake = maxf(GameState.shake, 0.14)
				GameState.check_vitals()
	if GameState.chapter != 0:
		var dw_dist := absf(dunwich.entity_x - GameState.player_x) if GameState.chapter == 6 else 99.0
		AudioEngine.tick_expedition_ambience(dt, GameState.chapter, GameState.sanity, innsmouth.tide_level if GameState.chapter == 5 else 0.0, dw_dist, GameState.stregoicavar_midnight_timer)
	GameState.unseen_cd = maxf(0.0, GameState.unseen_cd - dt)
	GameState.callout_cd = maxf(0.0, GameState.callout_cd - dt)
	GameState.land_squash = maxf(0.0, GameState.land_squash - dt)
	GameState.turn_skid = maxf(0.0, GameState.turn_skid - dt)
	GameState.jump_buffer = maxf(0.0, GameState.jump_buffer - dt)
	GameState.drop_through_timer = maxf(0.0, GameState.drop_through_timer - dt)
	GameState.crouch_tap_timer = maxf(0.0, GameState.crouch_tap_timer - dt)
	GameState.tutorial_protect_toast_cd = maxf(0.0, GameState.tutorial_protect_toast_cd - dt)
	if GameState.chapter == 1 and GameState.is_tutorial_active() and in_ruins:
		GameState.tutorial_ruins_time += dt
	if GameState.is_tutorial_active() and GuidedOpening.is_prompt_needed(GameState):
		if GameState.tutorial_prompt_step_shown != GameState.tutorial_step:
			GameState.tutorial_prompt_step_shown = GameState.tutorial_step
			GameState.tutorial_prompt_elapsed = 0.0
		elif GameState.tutorial_prompt_elapsed < GameState.TUTORIAL_PROMPT_MAX_SEC:
			GameState.tutorial_prompt_elapsed = minf(GameState.TUTORIAL_PROMPT_MAX_SEC, GameState.tutorial_prompt_elapsed + dt)
	GameState.ensure_tutorial_flare()

	var prev_px := GameState.player_x
	var moving := player.update_movement(dt, in_ruins, is_sea)
	var step_dx := absf(GameState.player_x - prev_px)
	if step_dx > 0.001:
		GameState.note_tutorial_move(step_dx)
		GameState.note_tutorial_noise(step_dx)

	hazards._update_weather_and_hazards(dt, cur_zone, in_ruins, moving)
	interactions._update_field_observations()
	hazards._update_charges_and_flares(dt)
	hazards._update_tendrils_and_icicles(dt, cur_zone, in_ruins, is_sea)
	predators._update_shoggoth(dt, in_ruins)
	predators._update_creatures(dt)
	mythos.update(dt)
	survival._update_survival_and_ambience(dt, cur_zone, in_ruins, is_sea)
	if GameState.hidden_full:
		GameState.note_tutorial_hiding()

	actors.sync_visuals(dt, moving)
	hud.update_dynamic(dt, actors.camera)
