class_name TestRpgJob1Study
extends RefCounted
## Verification suite for Detective RPG Job 1 (Professor's Study, Scene 1):
## - Exhaustive validation of res://data/rpg/*.json (S1-S3, clues, start)
## - Exact 36-outcome 2d6 odds verification
## - Arthur Gedney Blender model validation (char_gedney.glb)
## - Fixed angled camera (30-35 deg), deepened floor, furniture collisions, typography >= 24px
## - Input-only bot playthroughs: Passed check, Failed check (fail-forward), and mid-scene Save/Quit/Continue/Finish

const DT := 1.0 / 30.0


static func _tap_action(main: MainGame, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	main._unhandled_input(ev)


static func _tap_key(main: MainGame, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	main._unhandled_input(ev)


static func _release_walk_actions() -> void:
	for a in ["move_left", "move_right", "jump", "sneak", "depth_up", "depth_down"]:
		Input.action_release(a)


## Walks Dyer to target_pos on the Study floor using ONLY real keyboard input actions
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


static func _advance_until_explore_or_choices(main: MainGame, max_taps: int = 12) -> void:
	for _i in range(max_taps):
		if not main.rpg.is_active():
			return
		if main.rpg.state.is_room_explore_active():
			return
		if main.rpg.ui.has_dialogue_choices():
			return
		if main.rpg.ui.is_end_card_showing():
			return
		_tap_action(main, "interact")
		main.step_simulation(DT)


static func _object_interact_pos(choice_id: String) -> Vector2:
	for obj in RpgStudyStage.STUDY_OBJECTS:
		if String(obj["choice_id"]) == choice_id:
			return obj["interact_pos"]
	return RpgState.STUDY_SPAWN_POS


static func run(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	# 1. Data validation across ALL scenes (S1, S2, S3), clues, and start.json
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

	# 2. Exhaustive 36-outcome 2d6 odds verification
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

	# 3. Gedney Blender model (char_gedney.glb) verification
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

	# 4. Fixed angled camera pitch (30-35 deg), furniture collision, and >= 24px body typography
	var pitch_deg := RpgStudyStage.camera_pitch_deg()
	var desk_blocked := RpgStudyStage.resolve_walk_position(Vector2(13.4, -0.55), Vector2(0.0, -1.5))
	var table_blocked := RpgStudyStage.resolve_walk_position(Vector2(18.3, 2.20), Vector2(0.0, 1.5))
	var col_ok := (not RpgStudyStage.is_inside_obstacle(desk_blocked)) and (not RpgStudyStage.is_inside_obstacle(table_blocked)) and desk_blocked.y >= -0.98 + RpgStudyStage.PLAYER_RADIUS - 0.02
	runner._assert(
		pitch_deg >= 30.0 and pitch_deg <= 35.0 and col_ok and RpgStudyUI.STORY_FONT_SIZE >= 24 and RpgStudyUI.CHOICE_FONT_SIZE >= 24,
		"RPG Stage & Type: fixed camera pitch=%.1f deg (30-35), furniture blocks Dyer, story/choice font=%dpx (>=24px)" % [pitch_deg, RpgStudyUI.STORY_FONT_SIZE]
	)

	# 5. Bot Playthroughs (PASS check, FAIL check, and mid-scene Save/Quit/Continue/Finish)
	run_bot_playthroughs(runner, main, sandbox_dir)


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
	runner._assert(
		ts._rpg_start_btn != null and ts._rpg_start_btn.is_visible_in_tree() and ts._start_btn != null and ts._start_btn.text.contains("CLASSIC EXPEDITION"),
		"RPG Title: main button starts Case One and smaller Classic Expedition button remains available"
	)

	# --- Bot Run A: Passed Fieldcraft check (player inputs only) ---
	var pass_seed := _find_seed_for_check(3, 8, true)
	main.rpg.state.set_dice_seed(pass_seed)
	main.start_rpg_case(1, true)
	_advance_until_explore_or_choices(main)
	runner._assert(main.rpg.state.is_room_explore_active(), "RPG Bot (Pass): advancing opening lines enters Study exploration via player inputs")

	# Verify Dyer can walk in both X and Z across deepened floor
	var walked_deep := _walk_bot_to(main, Vector2(15.2, 2.2))
	var walked_drawer := _walk_bot_to(main, _object_interact_pos("S1-030"))
	runner._assert(walked_deep and walked_drawer, "RPG Bot (Pass): walks freely in X and Z across deepened Study floor to desk drawer")

	# Open Desk drawer via interact -> check upfront odds -> press KEY_1 to pass Fieldcraft 3 vs 8
	_tap_action(main, "interact")
	main.step_simulation(DT)
	var odds_shown := main.rpg.ui.has_dialogue_choices()
	_tap_key(main, KEY_1)
	main.step_simulation(DT)
	var pass_chk := main.rpg.state.last_check_result.duplicate()
	var pass_clue_ok := bool(pass_chk.get("passed", false)) and main.rpg.state.clues.has("A1")
	_advance_until_explore_or_choices(main)
	var drawer_once_gone := not main.rpg.state.is_choice_available("S1-030")
	runner._assert(
		odds_shown and pass_clue_ok and drawer_once_gone,
		"RPG Bot (Pass): passed Fieldcraft 3 vs 8 (%d+%d+3=%d), gained Clue A1, and desk_drawer once-choice disappeared" % [
			int(pass_chk.get("d1", 0)), int(pass_chk.get("d2", 0)), int(pass_chk.get("sum", 0)),
		]
	)

	# Visit Lake's trunk and Study window via player inputs
	_walk_bot_to(main, _object_interact_pos("S1-031"))
	_tap_action(main, "interact")
	main.step_simulation(DT)
	_advance_until_explore_or_choices(main)
	_walk_bot_to(main, _object_interact_pos("S1-032"))
	_tap_action(main, "interact")
	main.step_simulation(DT)
	_advance_until_explore_or_choices(main)
	var both_once_gone := (not main.rpg.state.is_choice_available("S1-031")) and (not main.rpg.state.is_choice_available("S1-032"))

	# Use Whitmore's letter -> Gedney arrives at the door
	_walk_bot_to(main, _object_interact_pos("S1-033"))
	_tap_action(main, "interact")
	main.step_simulation(DT)
	var gedney_visible_ok := main.rpg.state.gedney_arrived and main.rpg._gedney_node != null and main.rpg._gedney_node.visible
	_advance_until_explore_or_choices(main) # S1-110 -> S1-120 + S1-130 group
	_tap_key(main, KEY_1) # Spoken choice S1-130
	main.step_simulation(DT)
	_advance_until_explore_or_choices(main) # S1-140 -> S1-150 -> S1-200 -> S1-210 + S1-220 group
	_tap_key(main, KEY_2) # Spoken choice S1-221 -> S1-250 (+1 Gedney trust)
	main.step_simulation(DT)
	var trust_gained_ok := main.rpg.state.get_trust("gedney") == 4 and main.rpg.state.get_trust_delta_from_start("gedney") == 1
	# Open Journal via toggle_journal to verify clues, skills & trust changes render cleanly
	_tap_action(main, "toggle_journal")
	main.step_simulation(DT)
	var journal_opened_ok := main.rpg.ui.is_journal_open()
	_tap_action(main, "toggle_journal")
	main.step_simulation(DT)
	_advance_until_explore_or_choices(main) # S1-250 -> S1-280 -> END card
	var end_card_ok := main.rpg.ui.is_end_card_showing() and main.rpg.ui.get_end_card_text() == "October 13, 1931, morning"
	_tap_action(main, "interact") # Dismiss end card -> return to Title
	main.step_simulation(DT)
	var returned_title_ok := (not main.rpg.is_active()) and ts.is_showing()
	runner._assert(
		both_once_gone and gedney_visible_ok and trust_gained_ok and journal_opened_ok and end_card_ok and returned_title_ok,
		"RPG Bot (Pass): completed Scene 1 via inputs only (Gedney arrived, trust +1, Journal opened, end card 'October 13, 1931, morning', returned to title)"
	)

	# --- Bot Run B: Failed Fieldcraft check (fail-forward, player inputs only) ---
	var fail_seed := _find_seed_for_check(3, 8, false)
	main.rpg.state.set_dice_seed(fail_seed)
	main.start_rpg_case(2, true)
	_advance_until_explore_or_choices(main)
	_walk_bot_to(main, _object_interact_pos("S1-030"))
	_tap_action(main, "interact")
	main.step_simulation(DT)
	_tap_key(main, KEY_1)
	main.step_simulation(DT)
	var fail_chk := main.rpg.state.last_check_result.duplicate()
	var fail_forward_ok := int(fail_chk.get("d1", 0)) >= 1 and int(fail_chk.get("d2", 0)) >= 1 and (not bool(fail_chk.get("passed", true))) and (not main.rpg.state.clues.has("A1"))
	_advance_until_explore_or_choices(main)
	_walk_bot_to(main, _object_interact_pos("S1-033"))
	_tap_action(main, "interact")
	main.step_simulation(DT)
	_advance_until_explore_or_choices(main)
	_tap_key(main, KEY_3) # S1-132 (gloves)
	main.step_simulation(DT)
	_advance_until_explore_or_choices(main)
	_tap_key(main, KEY_1) # S1-220
	main.step_simulation(DT)
	_advance_until_explore_or_choices(main)
	var fail_end_ok := main.rpg.ui.is_end_card_showing() and main.rpg.ui.get_end_card_text() == "October 13, 1931, morning"
	_tap_action(main, "interact")
	main.step_simulation(DT)
	runner._assert(
		fail_forward_ok and fail_end_ok and (not main.rpg.is_active()) and ts.is_showing(),
		"RPG Bot (Fail): failed Fieldcraft 3 vs 8 (%d+%d+3=%d) failed forward cleanly and finished Scene 1 via inputs only" % [
			int(fail_chk.get("d1", 0)), int(fail_chk.get("d2", 0)), int(fail_chk.get("sum", 0)),
		]
	)

	# --- Bot Run C: Save mid-scene, quit, continue, verify clues/trust/used choices, and finish ---
	main.rpg.state.set_dice_seed(pass_seed)
	main.start_rpg_case(3, true)
	_advance_until_explore_or_choices(main)
	_walk_bot_to(main, _object_interact_pos("S1-030"))
	_tap_action(main, "interact")
	main.step_simulation(DT)
	_tap_key(main, KEY_1) # Pass Fieldcraft check -> Clue A1 + used_once["desk_drawer"]
	main.step_simulation(DT)
	_advance_until_explore_or_choices(main)
	_walk_bot_to(main, _object_interact_pos("S1-033"))
	_tap_action(main, "interact")
	main.step_simulation(DT)
	_advance_until_explore_or_choices(main)
	_tap_key(main, KEY_2) # S1-131
	main.step_simulation(DT)
	_advance_until_explore_or_choices(main)
	_tap_key(main, KEY_2) # S1-221 -> S1-250 (+1 Gedney trust, now 4)
	main.step_simulation(DT)

	# Quit mid-conversation via RPG Journal -> Save & Return to Title
	_tap_action(main, "toggle_journal")
	main.step_simulation(DT)
	main.rpg.ui._journal_save_quit_btn.pressed.emit()
	main.step_simulation(DT)
	var rpg_slot3_file := RpgState.rpg_slot_path(sandbox_dir, 3)
	var classic_untouched := FileAccess.get_file_as_string(GameState.save_run_path) == classic_save_before
	ts._rpg_slot_btns[2].pressed.emit() # Select Case Slot III on Title Screen
	var continue_visible := ts._rpg_continue_btn.visible and FileAccess.file_exists(rpg_slot3_file)

	# Continue Case Slot III via Title button
	ts._rpg_continue_btn.pressed.emit()
	main.step_simulation(DT)
	var restored_ok := (
		main.rpg.is_active()
		and main.rpg.state.clues.has("A1")
		and bool(main.rpg.state.used_once.get("desk_drawer", false))
		and main.rpg.state.get_trust("gedney") == 4
		and main.rpg.state.gedney_arrived
		and main.rpg.state.current_line_id == "S1-250"
	)
	_advance_until_explore_or_choices(main) # S1-250 -> S1-280 -> END card
	var resumed_end_ok := main.rpg.ui.is_end_card_showing() and main.rpg.ui.get_end_card_text() == "October 13, 1931, morning"
	_tap_action(main, "interact")
	main.step_simulation(DT)
	runner._assert(
		classic_untouched and continue_visible and restored_ok and resumed_end_ok and (not main.rpg.is_active()),
		"RPG Save/Quit/Continue: separate RPG slot preserves Clue A1, Gedney trust +1, used choices, and finishes Scene 1 without touching classic saves"
	)

	# Reset title screen back to Slot I cleanly
	ts._rpg_slot_btns[0].pressed.emit()
	_release_walk_actions()
