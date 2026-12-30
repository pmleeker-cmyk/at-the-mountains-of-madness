class_name RpgController
extends RefCounted
## Drives the Detective RPG mode inside MainGame across Scenes 1-3:
## - Scene 1: Professor's Study (3D walking, furniture collision, Gedney doorway arrival)
## - Scene 2: Faculty Lounge (Dr. Evelyn Mercer, hearth satchel, free conversation & Show Clue)
## - Scene 3: Orne Library (Dr. Henry Armitage, free conversation & Show Clue, end card)
## - Fixed angled camera + eased conversation shots driven strictly from room + partner
## - Mouse, keyboard, and gamepad input; RPG journal; separate RPG save slots.

const GEDNEY_DOOR_POS := Vector3(10.72, 1.45, -1.65)
const MERCER_SATCHEL_LOOK_POS := Vector3(10.30, 0.30, -1.68)

var game: MainGame
var state: RpgState = RpgState.new()
var ui: RpgStudyUI = null

var _gedney_node: Node3D = null
var _active_npc_node: Node3D = null
var _active_npc_id: String = ""
var _active_npc_light: OmniLight3D = null
var _mercer_satchel_node: Node3D = null
var _door_light: OmniLight3D = null
var _lounge_fx: Dictionary = {}
var _lounge_time: float = 0.0
var _pending_transition_scene: String = ""
var _step_timer: float = 0.0
var _stick_nav_cd: float = 0.0


func _init(main_game: MainGame) -> void:
	game = main_game


func setup_ui(parent_layer: Node) -> void:
	if ui != null and is_instance_valid(ui):
		return
	ui = RpgStudyUI.new()
	ui.name = "RpgStudyUI"
	parent_layer.add_child(ui)
	ui.object_label_clicked.connect(_on_object_label_clicked)
	ui.dialogue_choice_selected.connect(_on_dialogue_choice_selected)
	ui.dialogue_continue_pressed.connect(_on_dialogue_continue_pressed)
	ui.clue_picker_selected.connect(_on_clue_picker_selected)
	ui.clue_picker_cancelled.connect(_on_clue_picker_cancelled)
	ui.journal_toggle_requested.connect(_on_journal_toggle_requested)
	ui.save_and_quit_requested.connect(save_and_return_to_title)
	ui.room_transition_midpoint.connect(_on_room_transition_midpoint)
	ui.room_transition_finished.connect(_on_room_transition_finished)
	ui.end_card_finished.connect(_on_end_card_finished)


func is_active() -> bool:
	return state.active


func start_new_case(slot_idx: int = -1, preserve_rng_seed: bool = false) -> bool:
	if not state.start_new_case(GameState._storage_dir, slot_idx, preserve_rng_seed):
		return false
	_enter_rpg_room(false)
	return true


func continue_case(slot_idx: int = -1) -> bool:
	if not state.load_from_slot(GameState._storage_dir, slot_idx):
		return false
	_enter_rpg_room(false)
	return true


func _enter_rpg_study() -> void:
	_enter_rpg_room(false)


func _enter_rpg_room(ease_from_explore: bool = false) -> void:
	game.modals.title.hide_title()
	game.modals.ending.hide_ending()
	game.modals.chapter_card.hide_chapter_card()
	game.modals.dialog.close_log()
	game.modals.journal.toggle_journal(false)
	game.hud.set_gameplay_visible(false)

	GameState.started = true
	GameState.ended = false
	GameState.dialogue_open = false
	GameState.journal_open = false
	GameState.enter_miskatonic_campus(true)
	GameState._set_campus_room(state.room_id)
	GameState.chapter_transition_timer = 0.0
	game.modals.chapter_card.hide_chapter_card()

	game.world_builder.rebuild_world()
	game.actors.rebuild_creatures()

	_gedney_node = null
	_active_npc_node = null
	_active_npc_id = ""
	_active_npc_light = null
	_mercer_satchel_node = null
	_door_light = null
	_lounge_fx.clear()
	_lounge_time = 0.0

	var room_root := game.world_builder.find_child("CampusRoom_" + state.room_id, true, false) as Node3D
	if room_root != null:
		if state.room_id == "study":
			var enh := CampusRooms.enhance_study_for_rpg(room_root)
			_gedney_node = enh.get("gedney", null) as Node3D
			_active_npc_node = _gedney_node
			_active_npc_id = "gedney"
			_door_light = enh.get("door_light", null) as OmniLight3D
		elif state.room_id == "lounge":
			var enh := CampusRooms.enhance_lounge_for_rpg(room_root)
			_lounge_fx = enh
			_active_npc_node = enh.get("npc", null) as Node3D
			_active_npc_id = "mercer"
			_active_npc_light = enh.get("npc_light", null) as OmniLight3D
			_mercer_satchel_node = enh.get("satchel", null) as Node3D
		elif state.room_id == "library":
			var enh := CampusRooms.enhance_library_for_rpg(room_root)
			_active_npc_node = enh.get("npc", null) as Node3D
			_active_npc_id = "armitage"
			_active_npc_light = enh.get("npc_light", null) as OmniLight3D

	game.world_builder.set_rpg_room_lighting(true, state.room_id)
	game.actors.set_rpg_room_id(state.room_id)

	var clamped := RpgStudyStage.resolve_walk_position(
		Vector2(state.player_x, state.player_z),
		Vector2.ZERO,
		state.gedney_arrived and not state.gedney_departed,
		state.room_id
	)
	state.player_x = clamped.x
	state.player_z = clamped.y
	GameState.player_x = state.player_x
	GameState.player_y = 0.0
	GameState.player_z = state.player_z
	GameState.player_vx = 0.0
	GameState.player_vy = 0.0
	GameState.player_vz = 0.0
	GameState.player_dir = state.player_dir
	GameState.player_grounded = true
	_step_timer = 0.0

	var init_focus := "explore" if (ease_from_explore and state.room_id != "lounge") else RpgStudyStage.camera_focus_for_state(state)
	var init_cam := RpgStudyStage.camera_for_room_and_focus(state.room_id, init_focus)
	game.actors.set_rpg_fixed_camera(true, init_cam["pos"] as Vector3, init_cam["look_at"] as Vector3, float(init_cam["fov"]))
	if state.room_id == "lounge":
		CampusRooms.set_lounge_backdrop_camera(_lounge_fx, init_focus, init_cam["pos"] as Vector3, init_cam["look_at"] as Vector3, float(init_cam["fov"]))
		CampusRooms.update_lounge_backdrop_live(_lounge_fx, 0.0, GameState.is_low_graphics())
	game.actors.sync_visuals(0.016, false)
	game.actors.snap_camera()

	_sync_npc_visuals()
	_sync_camera_for_state(true if state.room_id == "lounge" else (not ease_from_explore))
	if ui != null:
		ui.set_journal_open(false, state, game.actors.camera)
		ui.sync_from_state(state, game.actors.camera)


func _latest_transcript_speaker() -> String:
	for i in range(state.transcript.size() - 1, -1, -1):
		var item: Dictionary = state.transcript[i]
		if String(item.get("kind", "")) == "line":
			return String(item.get("speaker", ""))
	return ""


func _sync_gedney_visuals() -> void:
	_sync_npc_visuals()


func _sync_npc_visuals() -> void:
	var spk := _latest_transcript_speaker().to_lower()
	if state.room_id == "study":
		var show_gedney := state.active and state.gedney_arrived and not state.gedney_departed
		if is_instance_valid(_gedney_node):
			_gedney_node.visible = show_gedney
			if _gedney_node.has_method("set_rpg_speaker_role"):
				if show_gedney:
					_gedney_node.call("set_rpg_speaker_role", "self" if spk == "gedney" else "listener")
				else:
					_gedney_node.call("set_rpg_speaker_role", "")
		if is_instance_valid(_door_light):
			_door_light.visible = show_gedney
		if game.actors != null:
			if show_gedney:
				game.actors.set_rpg_dyer_look_target(true, GEDNEY_DOOR_POS)
				game.actors.set_rpg_speaker_mode("self" if spk == "dyer" else "other")
			else:
				game.actors.set_rpg_speaker_mode("")
				var focus_key := RpgStudyStage.camera_focus_for_state(state)
				if focus_key == "trunk":
					game.actors.set_rpg_dyer_look_target(true, Vector3(20.60, 0.95, -2.25))
				elif focus_key == "window":
					game.actors.set_rpg_dyer_look_target(true, Vector3(16.00, 1.85, -2.85))
				elif focus_key == "desk" and not state.is_room_explore_active():
					game.actors.set_rpg_dyer_look_target(true, Vector3(13.40, 0.95, -1.55))
				else:
					game.actors.set_rpg_dyer_look_target(false)
	elif state.room_id == "lounge":
		var show_mercer := state.active and not state.mercer_away
		if is_instance_valid(_active_npc_node):
			_active_npc_node.visible = show_mercer
			if _active_npc_node.has_method("set_rpg_speaker_role"):
				_active_npc_node.call("set_rpg_speaker_role", ("self" if spk == "mercer" else "listener") if show_mercer else "")
		if is_instance_valid(_active_npc_light):
			_active_npc_light.visible = show_mercer
		if is_instance_valid(_mercer_satchel_node):
			_mercer_satchel_node.visible = state.active
		if game.actors != null:
			if show_mercer:
				var mpos := RpgStudyStage.npc_position("lounge", "mercer")
				game.actors.set_rpg_dyer_look_target(true, mpos + Vector3(0.0, 1.48, 0.0))
				game.actors.set_rpg_speaker_mode("self" if spk == "dyer" else "other")
			else:
				game.actors.set_rpg_dyer_look_target(true, MERCER_SATCHEL_LOOK_POS)
				game.actors.set_rpg_speaker_mode("")
	elif state.room_id == "library":
		var show_armitage := state.active
		if is_instance_valid(_active_npc_node):
			_active_npc_node.visible = show_armitage
			if _active_npc_node.has_method("set_rpg_speaker_role"):
				_active_npc_node.call("set_rpg_speaker_role", ("self" if spk == "armitage" else "listener") if show_armitage else "")
		if is_instance_valid(_active_npc_light):
			_active_npc_light.visible = show_armitage
		if game.actors != null:
			if show_armitage:
				var apos := RpgStudyStage.npc_position("library", "armitage")
				game.actors.set_rpg_dyer_look_target(true, apos + Vector3(0.0, 1.50, 0.0))
				game.actors.set_rpg_speaker_mode("self" if spk == "dyer" else "other")
			else:
				game.actors.set_rpg_dyer_look_target(false)
				game.actors.set_rpg_speaker_mode("")


func _sync_camera_for_state(instant: bool = false) -> void:
	if not state.active or game.actors == null:
		return
	var focus_key := RpgStudyStage.camera_focus_for_state(state)
	var cam := RpgStudyStage.camera_for_room_and_focus(state.room_id, focus_key)
	# Fixed Cycles-rendered lounge cameras ALWAYS cut cleanly (never slide between fixed projection viewpoints)
	var use_instant := true if state.room_id == "lounge" else instant
	game.actors.set_rpg_camera_target(cam["pos"] as Vector3, cam["look_at"] as Vector3, float(cam["fov"]), use_instant)
	if state.room_id == "lounge":
		CampusRooms.set_lounge_backdrop_camera(_lounge_fx, focus_key, cam["pos"] as Vector3, cam["look_at"] as Vector3, float(cam["fov"]))


func save_progress() -> bool:
	if not state.active or state.scene_ended:
		return false
	state.player_x = GameState.player_x
	state.player_z = GameState.player_z
	state.player_dir = GameState.player_dir
	return state.save_to_slot(GameState._storage_dir, state.active_slot)


func save_and_return_to_title() -> void:
	if state.active and not state.scene_ended:
		save_progress()
	exit_to_title()


func exit_to_title() -> void:
	var prev_room := state.room_id
	state.active = false
	_gedney_node = null
	_active_npc_node = null
	_active_npc_id = ""
	_active_npc_light = null
	_mercer_satchel_node = null
	_door_light = null
	_lounge_fx.clear()
	_lounge_time = 0.0
	_pending_transition_scene = ""
	if game.world_builder != null:
		game.world_builder.set_rpg_room_lighting(false, prev_room)
	if ui != null:
		ui.visible = false
		if ui.is_journal_open():
			ui._journal_open = false
			ui._journal_layer.visible = false
	if game.actors != null:
		game.actors.set_rpg_room_id("study")
		game.actors.set_rpg_fixed_camera(false)
		game.actors.set_rpg_dyer_look_target(false)
	GameState.started = false
	GameState.ended = false
	GameState.enter_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	GameState.player_x = 12.6
	GameState.player_z = 0.0
	game.modals.chapter_card.hide_chapter_card()
	game.rebuild_all()
	game.hud.set_gameplay_visible(false)
	game.modals.title.show_title()


func _on_end_card_finished() -> void:
	exit_to_title()


func _maybe_start_transition() -> bool:
	if state.pending_scene_transition != "":
		_pending_transition_scene = state.pending_scene_transition
		state.pending_scene_transition = ""
		var nxt_sc := state.get_scene_by_id(_pending_transition_scene)
		var nxt_title := String(nxt_sc.get("title", "Miskatonic University"))
		var nxt_dt := state.get_scene_datetime_for(_pending_transition_scene)
		if ui != null:
			ui.show_room_transition(nxt_title, nxt_dt)
		else:
			_on_room_transition_midpoint()
		return true
	if state.pending_room_change != "":
		state.pending_room_change = ""
		_enter_rpg_room(true)
	return false


func _on_room_transition_midpoint() -> void:
	if _pending_transition_scene == "":
		return
	var target_sid := _pending_transition_scene
	_pending_transition_scene = ""
	state.begin_scene(target_sid)
	_enter_rpg_room(true)
	save_progress()


func _on_room_transition_finished() -> void:
	if state.active and ui != null:
		ui.sync_from_state(state, game.actors.camera)


# ---------------------------------------------------------------------------
# Frame Simulation (3D floor walking + furniture collisions + world labels)
# ---------------------------------------------------------------------------

func update(dt: float) -> void:
	if not state.active:
		return
	if _stick_nav_cd > 0.0:
		_stick_nav_cd = maxf(0.0, _stick_nav_cd - dt)

	if ui != null and ui.is_end_card_showing():
		ui.step_end_card(dt)
		return

	if ui != null and ui.is_room_transitioning():
		ui.step_room_transition(dt)
		if game.world_builder != null:
			game.world_builder.update_atmosphere(dt, GameState.get_current_zone())
		if state.room_id == "lounge" and not _lounge_fx.is_empty():
			_lounge_time += dt
			CampusRooms.update_lounge_backdrop_live(_lounge_fx, _lounge_time, GameState.is_low_graphics())
		game.actors.sync_visuals(dt, false)
		return

	if state.room_id == "lounge" and not _lounge_fx.is_empty():
		_lounge_time += dt
		CampusRooms.update_lounge_backdrop_live(_lounge_fx, _lounge_time, GameState.is_low_graphics())

	var moving := false
	if state.is_room_explore_active() and (ui == null or not ui.is_journal_open()):
		var move_in := _read_walk_input()
		if move_in.length() > 0.08:
			if move_in.length() > 1.0:
				move_in = move_in.normalized()
			var basis := RpgStudyStage.camera_ground_basis(state.room_id)
			var right_v: Vector2 = basis["right"]
			var fwd_v: Vector2 = basis["forward"]
			var world_dir := right_v * move_in.x + fwd_v * move_in.y
			if world_dir.length() > 0.01:
				world_dir = world_dir.normalized()
			var vel := world_dir * RpgStudyStage.WALK_SPEED * minf(1.0, move_in.length())
			var cur_pos := Vector2(GameState.player_x, GameState.player_z)
			var next_pos := RpgStudyStage.resolve_walk_position(
				cur_pos,
				vel * dt,
				state.gedney_arrived and not state.gedney_departed,
				state.room_id
			)
			var actual := (next_pos - cur_pos) / maxf(0.001, dt)
			GameState.player_x = next_pos.x
			GameState.player_z = next_pos.y
			GameState.player_vx = actual.x
			GameState.player_vz = actual.y
			if absf(actual.x) > 0.15:
				GameState.player_dir = 1 if actual.x >= 0.0 else -1
			state.player_x = GameState.player_x
			state.player_z = GameState.player_z
			state.player_dir = GameState.player_dir
			moving = actual.length() > 0.15
			if moving:
				_step_timer -= dt
				if _step_timer <= 0.0:
					_step_timer = 0.42
					AudioEngine.play_surface_footstep(GameState.campus_surface_at(GameState.player_x, GameState.player_z), false)
		else:
			GameState.player_vx = move_toward(GameState.player_vx, 0.0, 18.0 * dt)
			GameState.player_vz = move_toward(GameState.player_vz, 0.0, 18.0 * dt)
	else:
		GameState.player_vx = 0.0
		GameState.player_vz = 0.0

	GameState.player_y = 0.0
	GameState.player_vy = 0.0
	GameState.player_grounded = true
	GameState.sneaking = false
	if game.world_builder != null:
		game.world_builder.update_atmosphere(dt, GameState.get_current_zone())
	AudioEngine.set_campus_room(state.room_id, GameState.player_x)
	game.actors.sync_visuals(dt, moving)
	if ui != null:
		ui.update_world_labels(state, game.actors.camera)


func _read_walk_input() -> Vector2:
	var ix := Input.get_axis("move_left", "move_right")
	var iy := 0.0
	if Input.is_action_pressed("jump") or Input.is_action_pressed("depth_up") or Input.is_action_pressed("ui_up"):
		iy += 1.0
	if Input.is_action_pressed("sneak") or Input.is_action_pressed("depth_down") or Input.is_action_pressed("ui_down"):
		iy -= 1.0
	for pad_id in Input.get_connected_joypads():
		var sx := Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X)
		var sy := -Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_Y)
		if absf(sx) >= 0.25:
			ix = sx
		if absf(sy) >= 0.25:
			iy = sy
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_UP):
			iy = 1.0
		elif Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_DOWN):
			iy = -1.0
	return Vector2(ix, iy)


# ---------------------------------------------------------------------------
# Input Routing (Keyboard, Mouse, Gamepad)
# ---------------------------------------------------------------------------

func handle_input(event: InputEvent) -> bool:
	if not state.active:
		return false

	# Track keyboard vs gamepad for live key/button names
	if event is InputEventJoypadButton and event.pressed:
		GameState.set_using_controller(true)
		if ui != null:
			ui.refresh_hints()
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) >= 0.5:
		GameState.set_using_controller(true)
		if ui != null:
			ui.refresh_hints()
	elif (event is InputEventKey and event.pressed) or event is InputEventMouseButton:
		if GameState.using_controller:
			GameState.set_using_controller(false)
			if ui != null:
				ui.refresh_hints()

	# End-of-scene card
	if ui != null and ui.is_end_card_showing():
		if _is_confirm(event) or event.is_action_pressed("dash") or event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
			ui.dismiss_end_card()
			return true
		return true

	# Slow room-to-room transition curtain
	if ui != null and ui.is_room_transitioning():
		if _is_confirm(event) or event.is_action_pressed("dash"):
			ui.skip_room_transition()
			return true
		return true

	# RPG Journal overlay
	if ui != null and ui.is_journal_open():
		if event.is_action_pressed("toggle_journal") or event.is_action_pressed("ui_cancel") or _is_pad_button(event, JOY_BUTTON_B):
			_on_journal_toggle_requested()
			return true
		return false

	# Show-Clue picker (Esc / B returns to the conversation choice list instead of opening menu)
	if ui != null and ui.is_clue_picker_open():
		if event.is_action_pressed("ui_cancel") or _is_pad_button(event, JOY_BUTTON_B):
			_on_clue_picker_cancelled()
			return true
		if event is InputEventKey and event.pressed and not event.echo:
			var kc := (event as InputEventKey).keycode
			if kc >= KEY_1 and kc <= KEY_9:
				var pick_id := ui.get_choice_id_by_index(kc - KEY_1)
				if pick_id != "":
					_activate_clue_picker_item(pick_id)
					return true
		if _is_nav_up(event):
			ui.step_highlighted_choice(-1)
			return true
		if _is_nav_down(event):
			ui.step_highlighted_choice(1)
			return true
		if _is_confirm(event):
			var sel_pick := ui.get_highlighted_choice_id()
			if sel_pick != "":
				_activate_clue_picker_item(sel_pick)
			return true
		return false

	# Open Journal from exploration (or non-blocking pause)
	if event.is_action_pressed("toggle_journal"):
		if state.is_room_explore_active() or (ui != null and not ui.has_dialogue_choices()):
			_on_journal_toggle_requested()
			return true
		return true

	if event.is_action_pressed("ui_cancel") or _is_pad_button(event, JOY_BUTTON_START):
		_on_journal_toggle_requested()
		return true

	# Dialogue Panel input (choices or continue)
	if not state.is_room_explore_active():
		if ui != null and ui.has_dialogue_choices():
			# Number keys 1-9
			if event is InputEventKey and event.pressed and not event.echo:
				var kc := (event as InputEventKey).keycode
				if kc >= KEY_1 and kc <= KEY_9:
					var cid := ui.get_choice_id_by_index(kc - KEY_1)
					if cid != "":
						_on_dialogue_choice_selected(cid)
						return true
			# Navigate choices via keyboard or gamepad
			if _is_nav_up(event):
				ui.step_highlighted_choice(-1)
				return true
			if _is_nav_down(event):
				ui.step_highlighted_choice(1)
				return true
			if _is_confirm(event):
				var sel_id := ui.get_highlighted_choice_id()
				if sel_id != "":
					_on_dialogue_choice_selected(sel_id)
				return true
			return false
		else:
			if _is_confirm(event) or event.is_action_pressed("dash"):
				_on_dialogue_continue_pressed()
				return true
			return false

	# Study exploration interact
	if _is_confirm(event) or event.is_action_pressed("interact"):
		var near := RpgStudyStage.nearest_usable_object(Vector2(GameState.player_x, GameState.player_z), state)
		if not near.is_empty():
			game.actors.play_interact()
			_trigger_study_object(String(near["choice_id"]))
			return true
	return false


func _activate_clue_picker_item(item_id: String) -> void:
	if item_id == RpgStudyUI.CLUE_PICKER_BACK_ID:
		_on_clue_picker_cancelled()
	else:
		_on_clue_picker_selected(item_id)


func _is_confirm(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		var jb := (event as InputEventJoypadButton).button_index
		return event.pressed and (jb == JOY_BUTTON_A or jb == JOY_BUTTON_X)
	if event is InputEventJoypadMotion:
		return false
	return event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")


func _is_pad_button(event: InputEvent, btn: JoyButton) -> bool:
	return event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == btn


func _is_nav_up(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_DPAD_UP:
		return true
	if event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis == JOY_AXIS_LEFT_Y and (event as InputEventJoypadMotion).axis_value < -0.6 and _stick_nav_cd <= 0.0:
		_stick_nav_cd = 0.22
		return true
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return false
	return event.is_action_pressed("ui_up") or event.is_action_pressed("jump")


func _is_nav_down(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_DPAD_DOWN:
		return true
	if event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis == JOY_AXIS_LEFT_Y and (event as InputEventJoypadMotion).axis_value > 0.6 and _stick_nav_cd <= 0.0:
		_stick_nav_cd = 0.22
		return true
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return false
	return event.is_action_pressed("ui_down") or event.is_action_pressed("sneak")


# ---------------------------------------------------------------------------
# Dialogue, Show Clue & Study Object Actions
# ---------------------------------------------------------------------------

func _on_object_label_clicked(choice_id: String) -> void:
	if not state.is_room_explore_active():
		return
	var ppos := Vector2(GameState.player_x, GameState.player_z)
	for obj in RpgStudyStage.STUDY_OBJECTS:
		if String(obj["choice_id"]) == choice_id:
			var ipos: Vector2 = obj["interact_pos"]
			if ppos.distance_to(ipos) <= float(obj["label_radius"]):
				game.actors.play_interact()
				_trigger_study_object(choice_id)
			return


func _trigger_study_object(choice_id: String) -> void:
	AudioEngine.play_sfx("paper")
	var res := state.select_choice(choice_id, true)
	if not bool(res.get("ok", false)):
		return
	if state.gedney_arrived and not state.gedney_departed:
		AudioEngine.play_sfx("door_open")
	_sync_npc_visuals()
	_sync_camera_for_state(false)
	save_progress()
	if ui != null:
		ui.sync_from_state(state, game.actors.camera)


func _on_dialogue_choice_selected(choice_id: String) -> void:
	if not state.active or state.is_room_explore_active():
		return
	AudioEngine.play_sfx("brass")
	var res := state.select_choice(choice_id, false)
	if not bool(res.get("ok", false)):
		return
	if bool(res.get("open_clue_picker", false)):
		if ui != null:
			ui.sync_from_state(state, game.actors.camera)
		return
	if _maybe_start_transition():
		return
	_sync_npc_visuals()
	_sync_camera_for_state(false)
	save_progress()
	if state.scene_ended:
		_finish_scene()
	elif ui != null:
		ui.sync_from_state(state, game.actors.camera)


func _on_clue_picker_selected(clue_id: String) -> void:
	if not state.active or not state.clue_picker_open:
		return
	var res := state.show_clue_to_person(clue_id)
	if not bool(res.get("ok", false)):
		return
	AudioEngine.play_sfx("paper")
	_sync_npc_visuals()
	_sync_camera_for_state(false)
	save_progress()
	if ui != null:
		ui.sync_from_state(state, game.actors.camera)


func _on_clue_picker_cancelled() -> void:
	if not state.active:
		return
	state.clue_picker_open = false
	AudioEngine.play_sfx("paper", -6.0)
	if ui != null:
		ui.sync_from_state(state, game.actors.camera)


func _on_dialogue_continue_pressed() -> void:
	if not state.active or state.is_room_explore_active():
		return
	AudioEngine.play_sfx("paper", -6.0)
	var next_mode := state.advance_line()
	if next_mode == "transition" or state.pending_scene_transition != "":
		_maybe_start_transition()
		return
	if next_mode == "end" or state.scene_ended:
		_finish_scene()
		return
	if _maybe_start_transition():
		return
	_sync_npc_visuals()
	_sync_camera_for_state(false)
	save_progress()
	if ui != null:
		ui.sync_from_state(state, game.actors.camera)


func _on_journal_toggle_requested() -> void:
	if not state.active or ui == null or ui.is_end_card_showing() or ui.is_room_transitioning():
		return
	AudioEngine.play_sfx("paper")
	ui.set_journal_open(not ui.is_journal_open(), state, game.actors.camera)


func _finish_scene() -> void:
	if ui != null:
		var card_txt := "January 1931, noon"
		var all_cases := RpgContentLoader.load_all_cases()
		var scenes: Dictionary = all_cases.get("scenes", {})
		if scenes.has("S4"):
			var s4: Dictionary = scenes["S4"]
			var d_iso := String(s4.get("date", ""))
			var tod := String(s4.get("time", ""))
			if d_iso != "":
				card_txt = RpgContentLoader.format_scene_datetime(d_iso, tod)
		ui.show_end_card(card_txt)
