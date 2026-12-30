class_name TestRpgJob1Study
extends RefCounted
## Verification suite for Detective RPG Job 1 (Professor's Study, Scene 1):
## - Exhaustive validation of res://data/rpg/*.json (S1-S3, clues, start, speakers)
## - Exact 36-outcome 2d6 odds verification
## - Arthur Gedney Blender model validation (char_gedney.glb)
## - Fixed angled camera (30-35 deg), walkable floor framing, furniture collisions, typography >= 24px
## - Review items 1-7 verification using real Input.parse_input_event() and mouse clicks at button rects
## - Input-only bot playthroughs: Passed check, Failed check (fail-forward), and mid-scene Save/Quit/Continue/Finish

const DT := 1.0 / 30.0
const DYER_HEAD_Y := 1.88


static func _settle(main: MainGame, frames: int = 2) -> void:
	for _i in range(frames):
		await main.get_tree().process_frame


static func _send_key(main: MainGame, keycode: Key) -> void:
	var dn := InputEventKey.new()
	dn.keycode = keycode
	dn.physical_keycode = keycode
	dn.pressed = true
	Input.parse_input_event(dn)
	var up := InputEventKey.new()
	up.keycode = keycode
	up.physical_keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	main.step_simulation(DT)


static func _send_action_key(main: MainGame, action: String) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var ke := ev as InputEventKey
			var code := ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
			if code != 0:
				_send_key(main, code)
				return
	var dn := InputEventAction.new()
	dn.action = action
	dn.pressed = true
	Input.parse_input_event(dn)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	main.step_simulation(DT)


static func _send_joy_btn(main: MainGame, btn: JoyButton) -> void:
	var dn := InputEventJoypadButton.new()
	dn.button_index = btn
	dn.pressed = true
	Input.parse_input_event(dn)
	var up := InputEventJoypadButton.new()
	up.button_index = btn
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	main.step_simulation(DT)


static func _click_control(main: MainGame, ctrl: Control) -> void:
	await _settle(main, 2)
	var vp := ctrl.get_viewport()
	var pt := vp.get_final_transform() * ctrl.get_global_rect().get_center()
	var mv := InputEventMouseMotion.new()
	mv.position = pt
	mv.global_position = pt
	Input.parse_input_event(mv)
	var dn := InputEventMouseButton.new()
	dn.button_index = MOUSE_BUTTON_LEFT
	dn.button_mask = MOUSE_BUTTON_MASK_LEFT
	dn.pressed = true
	dn.position = pt
	dn.global_position = pt
	Input.parse_input_event(dn)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pt
	up.global_position = pt
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await _settle(main, 1)


static func _release_walk_actions() -> void:
	for a in ["move_left", "move_right", "jump", "sneak", "depth_up", "depth_down"]:
		Input.action_release(a)


## Walks Dyer to target_pos on the Study floor using real keyboard input actions
## (move_left/move_right/jump/sneak) projected through the fixed camera ground basis.
static func _walk_bot_to(main: MainGame, target_pos: Vector2, max_steps: int = 360) -> bool:
	var basis := RpgStudyStage.camera_ground_basis()
	var right_v: Vector2 = basis["right"]
	var fwd_v: Vector2 = basis["forward"]
	for _i in range(max_steps):
		var cur := Vector2(GameState.player_x, GameState.player_z)
		var diff := target_pos - cur
		if diff.length() <= 0.42:
			_release_walk_actions()
			main.step_simulation(DT)
			return true
		var rx := diff.dot(right_v)
		var fy := diff.dot(fwd_v)
		Input.action_press("move_right") if rx > 0.12 else Input.action_release("move_right")
		Input.action_press("move_left") if rx < -0.12 else Input.action_release("move_left")
		Input.action_press("jump") if fy > 0.12 else Input.action_release("jump")
		Input.action_press("sneak") if fy < -0.12 else Input.action_release("sneak")
		main.step_simulation(DT)
	_release_walk_actions()
	return Vector2(GameState.player_x, GameState.player_z).distance_to(target_pos) <= 1.2


static func _find_seed_for_check(skill_rank: int, difficulty: int, want_pass: bool) -> int:
	for s in range(1, 5000):
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var d1 := rng.randi_range(1, 6)
		var d2 := rng.randi_range(1, 6)
		var ok := (d1 + d2 + skill_rank) >= difficulty
		if ok == want_pass:
			return s
	return 1


static func _merged_aabb(node: Node3D) -> AABB:
	var have := false
	var acc := AABB()
	for mi_v in node.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		if mi.mesh == null:
			continue
		var box := mi.mesh.get_aabb()
		var xf := node.global_transform.affine_inverse() * mi.global_transform
		for i in range(8):
			var pt := xf * box.get_endpoint(i)
			if not have:
				acc = AABB(pt, Vector3.ZERO)
				have = true
			else:
				acc = acc.expand(pt)
	return acc


static func _advance_until_explore_or_choices(main: MainGame, max_taps: int = 24) -> void:
	for _i in range(max_taps):
		if not main.rpg.is_active():
			return
		if main.rpg.ui.is_room_transitioning():
			return
		if main.rpg.state.is_room_explore_active():
			return
		if main.rpg.ui.has_dialogue_choices():
			return
		if main.rpg.ui.is_end_card_showing():
			return
		_send_action_key(main, "interact")


static func _complete_room_transition(main: MainGame, max_steps: int = 120) -> bool:
	if not main.rpg.ui.is_room_transitioning():
		return false
	for _i in range(max_steps):
		if not main.rpg.ui.is_room_transitioning():
			return true
		main.step_simulation(DT)
	return not main.rpg.ui.is_room_transitioning()


## Picks a choice from the currently displayed dialogue choice list (or clue picker) by line/item ID
## using real keyboard or gamepad input events (never hardcoded choice positions).
static func _choose_by_id(main: MainGame, choice_id: String, use_gamepad: bool = false) -> bool:
	if not main.rpg.ui.has_dialogue_choices():
		return false
	var idx := main.rpg.ui.get_choice_index_by_id(choice_id)
	if idx < 0:
		return false
	if (not use_gamepad) and idx < 9:
		_send_key(main, KEY_1 + idx)
		return true
	var max_hops := maxi(12, main.rpg.ui._choice_rows.size() + 2)
	for _h in range(max_hops):
		if main.rpg.ui.get_highlighted_choice_id() == choice_id:
			if use_gamepad:
				_send_joy_btn(main, JOY_BUTTON_A)
			else:
				_send_key(main, KEY_ENTER)
			return true
		if use_gamepad:
			_send_joy_btn(main, JOY_BUTTON_DPAD_DOWN)
		else:
			_send_key(main, KEY_DOWN)
	return false


static func _object_interact_pos(choice_id: String) -> Vector2:
	for obj in RpgStudyStage.STUDY_OBJECTS:
		if String(obj["choice_id"]) == choice_id:
			return obj["interact_pos"]
	return RpgState.STUDY_SPAWN_POS


static func _collect_label_texts(root: Node) -> String:
	var parts: Array[String] = []
	for lbl_v in root.find_children("*", "Label", true, false):
		var lbl := lbl_v as Label
		if lbl != null and lbl.text != "":
			parts.append(lbl.text)
	return " | ".join(parts)


static func run(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	# 1. Data validation across ALL scenes (S1, S2, S3), clues, start.json, and speakers.json
	var data_errors := RpgContentLoader.validate_all()
	runner._assert(
		data_errors.is_empty(),
		"RPG Data Validation: all data/rpg/*.json files have zero missing targets, zero dead ends, and every line reachable (errors: %s)" % str(data_errors)
	)
	var case_data := RpgContentLoader.load_case_one()
	var scenes: Dictionary = case_data.get("scenes", {})
	runner._assert(
		scenes.has("S1") and scenes.has("S2") and scenes.has("S3"),
		"RPG Loader: loads all three Case One first-half scenes (S1 Study, S2 Lounge, S3 Library)"
	)

	# 2. Item 3 — Speaker names loaded strictly from data/rpg/speakers.json (no SPEAKER_NAMES in code)
	var loader_src := FileAccess.get_file_as_string("res://scripts/rpg/rpg_content_loader.gd")
	var speakers_map := RpgContentLoader.load_speakers(true)
	var clara_name := RpgContentLoader.speaker_display_name("clara")
	runner._assert(
		(not loader_src.contains("SPEAKER_NAMES")) and (not speakers_map.is_empty()) and clara_name == String(speakers_map.get("clara", "")),
		"RPG Speakers JSON: names load from data/rpg/speakers.json with SPEAKER_NAMES removed (clara='%s')" % clara_name
	)

	# 3. Exhaustive 36-outcome 2d6 odds verification
	var odds_ok := true
	var odds_err := ""
	for sk in range(1, 6):
		for dc in range(7, 14):
			var expected_hits := 0
			for d1 in range(1, 7):
				for d2 in range(1, 7):
					if d1 + d2 + sk >= dc:
						expected_hits += 1
			var got_hits := RpgDice.passing_outcomes(sk, dc)
			var expected_pct := roundi(float(expected_hits) * 100.0 / 36.0)
			var got_pct := RpgDice.pass_chance_percent(sk, dc)
			if got_hits != expected_hits or got_pct != expected_pct:
				odds_ok = false
				odds_err = "skill=%d dc=%d got %d/36 (%d%%), want %d/36 (%d%%)" % [sk, dc, got_hits, got_pct, expected_hits, expected_pct]
				break
		if not odds_ok:
			break
	var sample_odds := RpgDice.format_odds_label("fieldcraft", 3, 8)
	runner._assert(
		odds_ok and sample_odds == "Fieldcraft 3 against 8: 83% chance",
		"RPG 2d6 Odds: exact across all 36 dice pairs for skills 1-5 and DC 7-13 ('%s', err='%s')" % [sample_odds, odds_err]
	)

	# 4. Gedney Blender model (char_gedney.glb) verification
	var gedney_path := "res://assets/models/char_gedney.glb"
	var gedney_ok := ResourceLoader.exists(gedney_path)
	var gedney_detail := "missing"
	if gedney_ok:
		var g_scene := load(gedney_path) as PackedScene
		gedney_ok = g_scene != null
		if gedney_ok:
			var g_inst := g_scene.instantiate() as Node3D
			runner.add_child(g_inst)
			var g_meshes := g_inst.find_children("*", "MeshInstance3D", true, false)
			var g_torso := g_inst.find_child("Rig_Torso", true, false)
			var g_head := g_inst.find_child("Rig_Head", true, false)
			var g_box := _merged_aabb(g_inst)
			gedney_detail = "meshes=%d h=%.2fm base_y=%.3f torso=%s head=%s" % [g_meshes.size(), g_box.size.y, g_box.position.y, str(g_torso != null), str(g_head != null)]
			gedney_ok = (not g_meshes.is_empty()) and g_torso != null and g_head != null and absf(g_box.position.y) < 0.05 and g_box.size.y > 1.65 and g_box.size.y < 1.85
			g_inst.free()
	runner._assert(gedney_ok, "RPG Model: char_gedney.glb loads with Rig_Torso & Rig_Head, grounded at y=0 (%s)" % gedney_detail)

	# 5. Fixed angled camera pitch (30-35 deg), furniture collision, and >= 24px body typography
	var pitch_deg := RpgStudyStage.camera_pitch_deg()
	var desk_blocked := RpgStudyStage.resolve_walk_position(Vector2(13.4, -0.55), Vector2(0.0, -1.5))
	var trunk_blocked := RpgStudyStage.resolve_walk_position(Vector2(20.4, -1.05), Vector2(0.0, -1.5))
	var col_ok := (
		(not RpgStudyStage.is_inside_obstacle(desk_blocked))
		and (not RpgStudyStage.is_inside_obstacle(trunk_blocked))
		and desk_blocked.y >= -0.98 + RpgStudyStage.PLAYER_RADIUS - 0.02
	)
	runner._assert(
		pitch_deg >= 30.0 and pitch_deg <= 35.0 and col_ok and RpgStudyUI.STORY_FONT_SIZE >= 24 and RpgStudyUI.CHOICE_FONT_SIZE >= 24,
		"RPG Stage & Type: fixed camera pitch=%.1f deg (30-35), furniture blocks Dyer, story/choice font=%dpx (>=24px)" % [pitch_deg, RpgStudyUI.STORY_FONT_SIZE]
	)

	# 6. Bot Playthroughs + Review Items 1-7 real-input tests
	await run_bot_playthroughs(runner, main, sandbox_dir)


static func run_bot_playthroughs(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	# Clean sandbox & keep a classic save on disk to prove RPG saves never touch classic saves.
	runner._wipe_sandbox()
	GameState.set_storage_dir(sandbox_dir)
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.save_and_return_to_title()
	var classic_save_before := FileAccess.get_file_as_string(GameState.save_run_path)

	var ts: TitleScreen = main.modals.title
	ts.show_title()
	ts.refresh_hints()
	await _settle(main, 2)

	# Item 7 check: RPG Title screen copy & RPG bottom keys (no Jump/Dash)
	var title_hints_txt := _collect_label_texts(ts._hint_holder)
	var title_copy_ok := (
		ts._title_sub.text == "Arkham, October 1931. A professor of geology, a locked drawer, and a report he must confirm by Wednesday."
		and title_hints_txt.contains("Walk")
		and title_hints_txt.contains("Examine")
		and (not title_hints_txt.contains("Jump"))
		and (not title_hints_txt.contains("Dash"))
	)
	runner._assert(
		ts._rpg_start_btn != null and ts._rpg_start_btn.is_visible_in_tree() and ts._start_btn != null and ts._start_btn.text.contains("CLASSIC EXPEDITION") and title_copy_ok,
		"RPG Title: main button starts Case One, Classic Expedition remains available, RPG subtitle & keys shown ('%s')" % title_hints_txt
	)

	# --- Bot Run A: Passed check + Review Items 1, 2, 3, 6 ---
	var pass_seed := _find_seed_for_check(3, 8, true)
	main.rpg.state.set_dice_seed(pass_seed)
	main.start_rpg_case(1, true)
	await _settle(main, 2)
	_advance_until_explore_or_choices(main)
	for _i in range(30):
		main.step_simulation(DT)
	await _settle(main, 2)
	runner._assert(main.rpg.state.is_room_explore_active(), "RPG Bot (Pass): advancing opening lines enters Study exploration via player inputs")

	# Item 6 check: no glowing orange back scarf trail on Dyer in RPG mode
	var back_trail := main.actors.dyer_professor_rig.find_child("ProfAccentScarf_Trail", true, false) as Node3D
	runner._assert(
		back_trail != null and (not back_trail.visible) and main.actors._dyer_accent_mat.emission_energy_multiplier <= 0.001,
		"RPG Dyer Back Scarf: back scarf trail hidden and matte collar accent active in RPG mode"
	)

	# Review Item 1 Test: stand Dyer at every corner of the walkable floor AND try walking toward (10.0, 3.2);
	# confirm both head and feet stay strictly inside the 1280x720 picture and never under the bottom-left control strip.
	var cam := main.actors.camera
	var vp_size := main.get_viewport().get_visible_rect().size
	if vp_size.x <= 0.0:
		vp_size = Vector2(1280.0, 720.0)
	var hint_rect := main.rpg.ui.get_explore_hint_rect()
	var corners_ok := true
	var corner_detail := ""
	for corner in RpgStudyStage.walkable_corners():
		var cpos := RpgStudyStage.resolve_walk_position(corner, Vector2.ZERO, false)
		GameState.player_x = cpos.x
		GameState.player_z = cpos.y
		main.rpg.state.player_x = cpos.x
		main.rpg.state.player_z = cpos.y
		main.actors.sync_visuals(DT, false)
		var feet_w := Vector3(cpos.x, 0.0, cpos.y)
		var head_w := Vector3(cpos.x, DYER_HEAD_Y, cpos.y)
		var feet_s := cam.unproject_position(feet_w)
		var head_s := cam.unproject_position(head_w)
		var in_view := (
			(not cam.is_position_behind(feet_w))
			and (not cam.is_position_behind(head_w))
			and feet_s.x >= 16.0 and feet_s.x <= vp_size.x - 16.0
			and head_s.x >= 16.0 and head_s.x <= vp_size.x - 16.0
			and head_s.y >= 16.0 and feet_s.y <= vp_size.y - 16.0
		)
		var over_strip := hint_rect.size.x > 0.0 and (hint_rect.grow(4.0).has_point(feet_s) or hint_rect.grow(4.0).has_point(head_s))
		if not in_view or over_strip:
			corners_ok = false
			corner_detail = "corner=%s feet=%s head=%s strip=%s" % [str(cpos), str(feet_s), str(head_s), str(hint_rect)]
			break
	# Also try walking toward (10.0, 3.2) using real movement inputs and confirm Dyer stays in view
	_walk_bot_to(main, Vector2(10.0, 3.2), 180)
	var sw_feet := cam.unproject_position(Vector3(GameState.player_x, 0.0, GameState.player_z))
	var sw_head := cam.unproject_position(Vector3(GameState.player_x, DYER_HEAD_Y, GameState.player_z))
	var sw_ok := (
		sw_feet.x >= 16.0 and sw_feet.x <= vp_size.x - 16.0
		and sw_head.y >= 16.0 and sw_feet.y <= vp_size.y - 16.0
		and not (hint_rect.size.x > 0.0 and hint_rect.grow(4.0).has_point(sw_feet))
	)
	runner._assert(
		corners_ok and sw_ok,
		"RPG Review #1 (Walkable Framing): Dyer's head & feet stay inside frame and clear of control strip at all 4 floor corners and near-left edge (%s)" % (corner_detail if corner_detail != "" else "sw_feet=%s strip=%s" % [str(sw_feet), str(hint_rect)])
	)

	# Verify Dyer walks in both X and Z across the Study floor to desk drawer
	var walked_deep := _walk_bot_to(main, Vector2(15.2, 1.05))
	var walked_drawer := _walk_bot_to(main, _object_interact_pos("S1-030"))
	runner._assert(walked_deep and walked_drawer, "RPG Bot (Pass): walks freely in X and Z across Study floor to desk drawer")

	# Open Desk drawer via real key -> choose S1-041 by ID to pass Fieldcraft 3 vs 8
	_send_action_key(main, "interact")
	var odds_shown := main.rpg.ui.has_dialogue_choices()
	_choose_by_id(main, "S1-041")
	var pass_chk := main.rpg.state.last_check_result.duplicate()
	var pass_clue_ok := bool(pass_chk.get("passed", false)) and main.rpg.state.clues.has("A1")
	_advance_until_explore_or_choices(main)
	var drawer_once_gone := not main.rpg.state.is_choice_available("S1-030")
	runner._assert(
		odds_shown and pass_clue_ok and drawer_once_gone,
		"RPG Bot (Pass): passed check (%d+%d+3=%d), gained Clue A1, and S1-030 once-choice disappeared" % [
			int(pass_chk.get("d1", 0)), int(pass_chk.get("d2", 0)), int(pass_chk.get("sum", 0)),
		]
	)

	# Review Item 2 Test: Trunk scene eases camera so BOTH Dyer and trunk are in the clear left half
	_walk_bot_to(main, _object_interact_pos("S1-031"))
	_send_action_key(main, "interact")
	for _i in range(45):
		main.step_simulation(DT)
	var trunk_dyer_feet := cam.unproject_position(Vector3(GameState.player_x, 0.0, GameState.player_z))
	var trunk_dyer_head := cam.unproject_position(Vector3(GameState.player_x, DYER_HEAD_Y, GameState.player_z))
	var trunk_obj_pt := cam.unproject_position(Vector3(20.60, 0.65, -2.35))
	var clear_left_max := vp_size.x * 0.48
	var trunk_framing_ok := (
		main.rpg.ui.is_dialogue_showing()
		and trunk_dyer_feet.x >= 40.0 and trunk_dyer_feet.x <= clear_left_max
		and trunk_dyer_head.x >= 40.0 and trunk_dyer_head.x <= clear_left_max
		and trunk_obj_pt.x >= 40.0 and trunk_obj_pt.x <= clear_left_max
		and trunk_dyer_head.y >= 20.0 and trunk_dyer_feet.y <= vp_size.y - 20.0
	)
	runner._assert(
		trunk_framing_ok,
		"RPG Review #2 (Trunk Framing): eased dialogue camera keeps Dyer (feet=%s, head=%s) and trunk (%s) in clear left half (x <= %.0f)" % [
			str(trunk_dyer_feet), str(trunk_dyer_head), str(trunk_obj_pt), clear_left_max,
		]
	)
	_advance_until_explore_or_choices(main)

	# Visit window via real player inputs
	_walk_bot_to(main, _object_interact_pos("S1-032"))
	_send_action_key(main, "interact")
	_advance_until_explore_or_choices(main)
	var both_once_gone := (not main.rpg.state.is_choice_available("S1-031")) and (not main.rpg.state.is_choice_available("S1-032"))

	# Trigger S1-033 -> arrival at door -> S1-500 free conversation -> finish Scene 1 -> S2 -> S3 -> end card
	_walk_bot_to(main, _object_interact_pos("S1-033"))
	_send_action_key(main, "interact")
	var gedney_visible_ok := main.rpg.state.gedney_arrived and main.rpg._gedney_node != null and main.rpg._gedney_node.visible
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S1-130")
	_advance_until_explore_or_choices(main)
	# Now in S1-500 free conversation; leave via S1-505
	var reached_s1_talk := main.rpg.state.is_choice_available("S1-505") and main.rpg.state.is_choice_available("S1-503")
	_choose_by_id(main, "S1-505")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S1-221")
	var trust_gained_ok := main.rpg.state.get_trust("gedney") == 4 and main.rpg.state.get_trust_delta_from_start("gedney") == 1

	# Review Item 3 UI check: open Journal via real Tab key and confirm Clara's name matches speakers.json
	_send_action_key(main, "toggle_journal")
	await _settle(main, 2)
	var journal_opened_ok := main.rpg.ui.is_journal_open()
	var trust_ui_txt := _collect_label_texts(main.rpg.ui._journal_trust_vbox)
	var expected_clara := RpgContentLoader.speaker_display_name("clara")
	runner._assert(
		journal_opened_ok and trust_ui_txt.contains(expected_clara),
		"RPG Review #3 (Journal Speakers): trust list renders '%s' from speakers.json (got '%s')" % [expected_clara, trust_ui_txt]
	)
	_send_action_key(main, "toggle_journal")
	_advance_until_explore_or_choices(main)
	# End of Scene 1 now fades smoothly into Scene 2 (Faculty Lounge, October 13, 1931, morning)
	var s1_to_s2_fade := main.rpg.ui.is_room_transitioning() and main.rpg.ui.get_transition_text().contains("October 13, 1931, morning")
	_complete_room_transition(main)
	var in_s2_lounge := main.rpg.state.scene_id == "S2" and main.rpg.state.room_id == "lounge"
	# Play through Scene 2 via real inputs choosing by ID
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S2-505")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S2-062")
	_advance_until_explore_or_choices(main)
	var s2_to_s3_fade := main.rpg.ui.is_room_transitioning() and main.rpg.ui.get_transition_text().contains("October 13, 1931, afternoon")
	_complete_room_transition(main)
	var in_s3_library := main.rpg.state.scene_id == "S3" and main.rpg.state.room_id == "library"
	# Play through Scene 3 via real inputs choosing by ID -> end card at end of Scene 3
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S3-505")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S3-052")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S3-131")
	_advance_until_explore_or_choices(main)
	var end_card_ok := main.rpg.ui.is_end_card_showing() and main.rpg.ui.get_end_card_text() == "January 1931, noon"
	_send_action_key(main, "interact")
	var returned_title_ok := (not main.rpg.is_active()) and ts.is_showing()
	runner._assert(
		both_once_gone and gedney_visible_ok and reached_s1_talk and trust_gained_ok and journal_opened_ok and s1_to_s2_fade and in_s2_lounge and s2_to_s3_fade and in_s3_library and end_card_ok and returned_title_ok,
		"RPG Bot (Pass): completed Scenes 1 -> 2 -> 3 continuously via real inputs only and reached Scene 3 end card (s1_talk=%s s12=%s s2=%s s23=%s s3=%s end=%s)" % [
			str(reached_s1_talk), str(s1_to_s2_fade), str(in_s2_lounge), str(s2_to_s3_fade), str(in_s3_library), str(end_card_ok),
		]
	)

	# --- Bot Run B: Failed check (fail-forward, real inputs only across S1 -> S2 -> S3) ---
	var fail_seed := _find_seed_for_check(3, 8, false)
	main.rpg.state.set_dice_seed(fail_seed)
	main.start_rpg_case(2, true)
	await _settle(main, 2)
	_advance_until_explore_or_choices(main)
	_walk_bot_to(main, _object_interact_pos("S1-030"))
	_send_action_key(main, "interact")
	_choose_by_id(main, "S1-041")
	var fail_chk := main.rpg.state.last_check_result.duplicate()
	var fail_forward_ok := int(fail_chk.get("d1", 0)) >= 1 and int(fail_chk.get("d2", 0)) >= 1 and (not bool(fail_chk.get("passed", true))) and (not main.rpg.state.clues.has("A1"))
	_advance_until_explore_or_choices(main)
	_walk_bot_to(main, _object_interact_pos("S1-033"))
	_send_action_key(main, "interact")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S1-132")
	_advance_until_explore_or_choices(main)
	var no_clue_choice_hidden := not main.rpg.state.is_choice_available("S1-503")
	_choose_by_id(main, "S1-505")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S1-220")
	_advance_until_explore_or_choices(main)
	_complete_room_transition(main)
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S2-505")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S2-062")
	_advance_until_explore_or_choices(main)
	_complete_room_transition(main)
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S3-505")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S3-052")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S3-131")
	_advance_until_explore_or_choices(main)
	var fail_end_ok := main.rpg.ui.is_end_card_showing() and main.rpg.ui.get_end_card_text() == "January 1931, noon"
	_send_action_key(main, "interact")
	runner._assert(
		fail_forward_ok and no_clue_choice_hidden and fail_end_ok and (not main.rpg.is_active()) and ts.is_showing(),
		"RPG Bot (Fail): failed check (%d+%d+3=%d) failed forward cleanly, hid clue-locked choice, and finished Scenes 1-3 via real inputs only" % [
			int(fail_chk.get("d1", 0)), int(fail_chk.get("d2", 0)), int(fail_chk.get("sum", 0)),
		]
	)

	# --- Bot Run C + Review Items 4 & 5: Journal gamepad/keyboard focus, Save/Quit/Continue, and NEW CASE overwrite confirmation ---
	main.rpg.state.set_dice_seed(pass_seed)
	main.start_rpg_case(3, true)
	await _settle(main, 2)
	_advance_until_explore_or_choices(main)
	_walk_bot_to(main, _object_interact_pos("S1-030"))
	_send_action_key(main, "interact")
	_choose_by_id(main, "S1-041") # Gain Clue A1 + used_once["desk_drawer"]
	_advance_until_explore_or_choices(main)
	_walk_bot_to(main, _object_interact_pos("S1-033"))
	_send_action_key(main, "interact")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S1-131")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S1-505")
	_advance_until_explore_or_choices(main)
	_choose_by_id(main, "S1-221") # +1 Gedney trust (now 4), lands on S1-250

	# Review Item 5 Test: Open Journal with real key, verify starting focus, navigate with gamepad D-pad & keyboard,
	# and press "Save & Return to Title" via gamepad A (zero mouse clicks or .pressed.emit())!
	_send_action_key(main, "toggle_journal")
	await _settle(main, 2)
	var vp := main.get_viewport()
	var start_focus_ok := main.rpg.ui.is_journal_open() and vp.gui_get_focus_owner() == main.rpg.ui._journal_close_btn
	_send_joy_btn(main, JOY_BUTTON_DPAD_DOWN)
	var pad_focus_save_ok := vp.gui_get_focus_owner() == main.rpg.ui._journal_save_quit_btn
	_send_joy_btn(main, JOY_BUTTON_DPAD_UP)
	var pad_focus_close_ok := vp.gui_get_focus_owner() == main.rpg.ui._journal_close_btn
	_send_key(main, KEY_DOWN)
	var kb_focus_save_ok := vp.gui_get_focus_owner() == main.rpg.ui._journal_save_quit_btn
	_send_joy_btn(main, JOY_BUTTON_A) # Activate "SAVE & RETURN TO TITLE" via gamepad A!
	await _settle(main, 2)
	var pad_quit_ok := (not main.rpg.is_active()) and ts.is_showing()
	runner._assert(
		start_focus_ok and pad_focus_save_ok and pad_focus_close_ok and kb_focus_save_ok and pad_quit_ok,
		"RPG Review #5 (Journal Focus): Journal opens with starting focus and every button is reachable/activatable via keyboard and gamepad"
	)

	var rpg_slot3_file := RpgState.rpg_slot_path(sandbox_dir, 3)
	var classic_untouched := FileAccess.get_file_as_string(GameState.save_run_path) == classic_save_before
	# Select Case Slot III using a real mouse click at the button's screen position
	await _click_control(main, ts._rpg_slot_btns[2])
	var slot_after_click := ts.active_rpg_slot
	var continue_visible := ts._rpg_continue_btn.visible and FileAccess.file_exists(rpg_slot3_file)

	# Review Item 4 Test: Clicking NEW CASE on a used RPG slot asks first, with Cancel focused by default!
	await _click_control(main, ts._rpg_start_btn)
	var confirm_opened := ts.is_confirm_open()
	var focus_on_open := vp.gui_get_focus_owner()
	var cancel_default_focus := focus_on_open == ts._confirm_cancel_btn
	_send_key(main, KEY_ENTER) # Default Enter triggers KEEP SAVE (Cancel)!
	await _settle(main, 2)
	var cancel_kept_save := (not ts.is_confirm_open()) and ts.is_showing() and (not main.rpg.is_active()) and int(RpgState.summarize_slot(sandbox_dir, 3).get("clues", 0)) == 1
	runner._assert(
		confirm_opened and cancel_default_focus and cancel_kept_save,
		"RPG Review #4 (Overwrite Guard): slot=%d rect=%s opened=%s focus=%s cancel_def=%s kept=%s" % [
			slot_after_click, str(ts._rpg_slot_btns[2].get_global_rect()), str(confirm_opened),
			focus_on_open.name if focus_on_open else "null", str(cancel_default_focus), str(cancel_kept_save),
		]
	)

	# Continue Case Slot III via a real mouse click on the Continue button
	await _click_control(main, ts._rpg_continue_btn)
	main.step_simulation(DT)
	var restored_ok := (
		main.rpg.is_active()
		and main.rpg.state.clues.has("A1")
		and bool(main.rpg.state.used_once.get("desk_drawer", false))
		and main.rpg.state.get_trust("gedney") == 4
		and main.rpg.state.gedney_arrived
		and main.rpg.state.current_line_id == "S1-250"
	)
	_advance_until_explore_or_choices(main)
	var resumed_to_s2 := main.rpg.ui.is_room_transitioning() and _complete_room_transition(main) and main.rpg.state.scene_id == "S2" and main.rpg.state.room_id == "lounge"
	main.rpg.exit_to_title()
	await _settle(main, 2)
	runner._assert(
		classic_untouched and continue_visible and restored_ok and resumed_to_s2 and (not main.rpg.is_active()),
		"RPG Save/Quit/Continue: classic=%s cont_vis=%s restored=%s to_s2=%s active=%s" % [
			str(classic_untouched), str(continue_visible), str(restored_ok), str(resumed_to_s2), str(main.rpg.is_active()),
		]
	)

	# Also verify confirming OVERWRITE actually starts a fresh case on a used slot (via mouse click + focus move + Enter)
	await _click_control(main, ts._rpg_slot_btns[2])
	await _click_control(main, ts._rpg_start_btn)
	var overwrite_prompt_ok := ts.is_confirm_open() and vp.gui_get_focus_owner() == ts._confirm_cancel_btn
	_send_key(main, KEY_RIGHT)
	var focused_overwrite := vp.gui_get_focus_owner() == ts._confirm_proceed_btn
	_send_key(main, KEY_ENTER)
	await _settle(main, 2)
	var overwrite_started_fresh := main.rpg.is_active() and main.rpg.state.clues.is_empty() and main.rpg.state.current_line_id == "S1-010"
	main.rpg.exit_to_title()
	await _settle(main, 2)
	runner._assert(
		overwrite_prompt_ok and focused_overwrite and overwrite_started_fresh,
		"RPG Review #4 (Confirm Overwrite): prompt=%s foc_ow=%s fresh=%s" % [
			str(overwrite_prompt_ok), str(focused_overwrite), str(overwrite_started_fresh),
		]
	)

	# Job 1B checks: object-driven camera focus, Study look invariants, open door, and High/Low quality toggle
	await _run_job1b_checks(runner, main, sandbox_dir)

	# Reset title screen back to Slot I cleanly via real mouse click
	await _click_control(main, ts._rpg_slot_btns[0])
	_release_walk_actions()


static func _run_job1b_checks(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	# 1. Verify camera_focus_for_state uses RpgState.active_focus (no line-number parsing)
	var stage_src := FileAccess.get_file_as_string("res://scripts/rpg/rpg_study_stage.gd")
	var no_line_parse := (not stage_src.contains("lid.substr(")) and (not stage_src.contains(">= 70")) and stage_src.contains("rpg.active_focus")
	runner._assert(
		no_line_parse,
		"RPG Job 1B (Focus Key): camera_focus_for_state reads RpgState.active_focus instead of parsing line numbers"
	)

	var pass_seed := _find_seed_for_check(3, 8, true)
	main.rpg.state.set_dice_seed(pass_seed)
	main.start_rpg_case(1, true)
	await _settle(main, 2)
	_advance_until_explore_or_choices(main)
	for _i in range(15):
		main.step_simulation(DT)

	var study_root := main.world_builder.find_child("CampusRoom_study", true, false) as Node3D
	var orne_sign := study_root.find_child("RoomSignGroup_orne_library", false, false) as Node3D if study_root else null
	var open_door := study_root.find_child("RpgOpenHallDoor", false, false) as Node3D if study_root else null
	var open_leaf := open_door.find_child("RpgOpenDoorLeaf", true, false) as Node3D if open_door else null
	var old_dust := study_root.find_child("DustMotes", false, false) as Node3D if study_root else null
	var lamp_dust := study_root.find_child("RpgLampDust", false, false) as CPUParticles3D if study_root else null
	var win_dust := study_root.find_child("RpgWindowDust", false, false) as CPUParticles3D if study_root else null
	var rain_sh := study_root.find_child("RpgWindowRainShadow", false, false) as MeshInstance3D if study_root else null
	var clock_node := study_root.find_child("RpgStudyClock", false, false) as Node3D if study_root else null
	var rad_node := study_root.find_child("RpgStudyRadiator", false, false) as Node3D if study_root else null
	var fg_chair := study_root.find_child("RpgFgWingback", false, false) as Node3D if study_root else null
	var crate_light := study_root.find_child("CrateSeamLight", true, false) as OmniLight3D if study_root else null
	var desk_spot := study_root.find_child("RpgDeskLampSpot", false, false) as SpotLight3D if study_root else null
	var win_spot := study_root.find_child("RpgWindowSpot", false, false) as SpotLight3D if study_root else null

	# Check zero emissive violet seam AND matte wrought-iron straps (no blue glossy metal) on Lake's trunk
	var trunk_clean := true
	var trunk_iron_ok := false
	if study_root != null:
		for ch in study_root.get_children():
			if ch is Node3D and String(ch.get_meta("campus_model", "")) == "crate":
				for cm_v in ch.find_children("*", "MeshInstance3D", true, false):
					var cm := cm_v as MeshInstance3D
					if cm.mesh == null:
						continue
					for s in range(cm.mesh.get_surface_count()):
						var mat := cm.get_active_material(s) as StandardMaterial3D
						if mat != null and mat.emission_enabled:
							trunk_clean = false
						if mat != null and mat.resource_name == "TrunkWroughtIron" and mat.metallic < 0.35 and mat.roughness > 0.65:
							trunk_iron_ok = true
	var trunk_sconce := study_root.find_child("RpgTrunkSconceLight", false, false) as OmniLight3D if study_root else null
	var trunk_sconce_ok := trunk_sconce != null and trunk_sconce.visible and trunk_sconce.light_energy >= 1.5

	# Check Dyer has zero pale rim material_overlay in RPG mode
	var dyer_no_rim_overlay := true
	for dm_v in main.actors.dyer_professor_rig.find_children("*", "MeshInstance3D", true, false):
		var dmi := dm_v as MeshInstance3D
		if dmi.material_overlay != null:
			dyer_no_rim_overlay = false
			break

	# Check MainGame._on_state_changed does not call apply_graphics_quality directly
	var main_src := FileAccess.get_file_as_string("res://scripts/world/main_game.gd")
	var state_changed_idx := main_src.find("func _on_state_changed()")
	var state_changed_block := main_src.substr(state_changed_idx, 180) if state_changed_idx >= 0 else ""
	var quality_signal_clean := (
		main_src.contains("graphics_quality_changed.connect")
		and (not state_changed_block.contains("apply_graphics_quality"))
	)

	# Check Dyer collar hidden, belt lantern off, foot shadows & header backdrops present
	var scarf_root := main.actors.dyer_professor_rig.find_child("ProfAccentScarf", true, false) as Node3D
	var gedney_sh := main.rpg._gedney_node.find_child("RpgGedneyShadow", true, false) as Node3D if main.rpg._gedney_node else null
	var exp_bg := main.rpg.ui.find_child("RpgExploreHeaderBackdrop", true, false)
	var dlg_bg := main.rpg.ui.find_child("RpgDlgHeaderBackdrop", true, false)

	var look_ok := (
		study_root != null
		and (orne_sign == null or not orne_sign.visible)
		and open_door != null and open_leaf != null
		and (old_dust == null or not old_dust.visible)
		and lamp_dust != null and win_dust != null and rain_sh != null
		and clock_node != null and rad_node != null and fg_chair != null
		and (crate_light == null or (not crate_light.visible and crate_light.light_energy <= 0.001))
		and trunk_clean and trunk_iron_ok and trunk_sconce_ok
		and dyer_no_rim_overlay and main.actors.get_dyer_rim_strength() <= 0.001
		and quality_signal_clean
		and desk_spot != null and win_spot != null
		and scarf_root != null and (not scarf_root.visible)
		and main.actors.dyer_belt_lantern != null and (not main.actors.dyer_belt_lantern.visible)
		and main.actors.campus_contact_shadow != null and main.actors.campus_contact_shadow.visible
		and gedney_sh != null and exp_bg != null and dlg_bg != null
	)
	runner._assert(
		look_ok,
		"RPG Job 1B (Study Look): open door, non-glowing dark-iron trunk with sconce light, localized dust, rain shadow, clock, radiator, foreground anchor, no Dyer pale rim overlay, quality signal decoupled, foot shadows & header backdrops verified"
	)

	# 2. Verify object-driven focus key persists across save/load (trunk focus)
	_walk_bot_to(main, _object_interact_pos("S1-031"))
	_send_action_key(main, "interact")
	var trunk_focus_ok := main.rpg.state.active_focus == "trunk" and RpgStudyStage.camera_focus_for_state(main.rpg.state) == "trunk"
	main.rpg.save_progress()
	var probe_state := RpgState.new()
	var focus_saved_ok := probe_state.load_from_slot(sandbox_dir, 1) and probe_state.active_focus == "trunk" and RpgStudyStage.camera_focus_for_state(probe_state) == "trunk"
	runner._assert(
		trunk_focus_ok and focus_saved_ok,
		"RPG Job 1B (Focus Persistence): choosing Lake's trunk sets active_focus='trunk' and restores identically from RPG save"
	)
	_advance_until_explore_or_choices(main)

	# 3. Verify High/Low graphics quality setting toggles live & persists in settings.cfg
	var prev_q := GameState.graphics_quality
	GameState.set_graphics_quality("low")
	main.step_simulation(DT)
	var low_ok := (
		GameState.is_low_graphics()
		and (not lamp_dust.visible)
		and (not win_spot.shadow_enabled)
		and desk_spot.visible and win_spot.visible
	)
	GameState.load_settings()
	var low_persisted := GameState.graphics_quality == "low"
	GameState.set_graphics_quality("high")
	main.step_simulation(DT)
	var high_ok := (
		(not GameState.is_low_graphics())
		and lamp_dust.visible
		and win_spot.shadow_enabled
	)
	GameState.set_graphics_quality(prev_q)
	runner._assert(
		low_ok and low_persisted and high_ok,
		"RPG Job 1B (High/Low Quality): Low drops optional fog/dust/secondary shadows while keeping main lights, persists in settings.cfg, and High restores cleanly"
	)

	# 4. Verify closer open-door talking shot frames both Gedney and Dyer in the clear left half
	_walk_bot_to(main, _object_interact_pos("S1-033"))
	_send_action_key(main, "interact")
	for _i in range(45):
		main.step_simulation(DT)
	var cam := main.actors.camera
	var vp_size := main.get_viewport().get_visible_rect().size
	if vp_size.x <= 0.0:
		vp_size = Vector2(1280.0, 720.0)
	var g_head := cam.unproject_position(Vector3(10.72, 1.74, -1.72))
	var d_head := cam.unproject_position(Vector3(GameState.player_x, DYER_HEAD_Y, GameState.player_z))
	var door_shot_ok := (
		main.rpg.state.gedney_arrived
		and RpgStudyStage.camera_focus_for_state(main.rpg.state) == "door"
		and g_head.x >= 40.0 and g_head.x <= vp_size.x * 0.50
		and d_head.x >= 40.0 and d_head.x <= vp_size.x * 0.50
		and g_head.y >= 40.0 and g_head.y <= vp_size.y * 0.65
		and d_head.y >= 40.0 and d_head.y <= vp_size.y * 0.65
	)
	runner._assert(
		door_shot_ok,
		"RPG Job 1B (Open-Door Talking Shot): closer talking camera keeps Gedney (%s) and Dyer (%s) clearly on the left half" % [str(g_head), str(d_head)]
	)

	main.rpg.exit_to_title()
	await _settle(main, 2)

