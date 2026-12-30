class_name TestRpgJob2LoungeLibrary
extends RefCounted
## Verification suite for Detective RPG Job 2 (Two new rooms, 5 Study repairs, and free conversation):
## - Exhaustive validation across ALL 8 case files (24 scenes), ALL 4 clue files, and show_clues.json
## - Loader rule checks: variant_of, any requirements, skipping non-choice lines with unmet requires
## - 5 Study repairs verified (edge-transparent header backdrops, lit sconce globe, quiet bronze door plates,
##   dyer_key.light_specular=0.15 restored outside RPG, dyer_rim action height=1.55)
## - Character & prop GLB checks (char_mercer.glb, upgraded char_armitage.glb, lounge props)
## - Lounge & Library fixed camera pitch (30-35 deg), walkable framing, obstacles, conversation two-shots, High/Low parity
## - JOB_2_NOTES.md tests 1-5 via real player inputs (keyboard, gamepad, mouse) choosing by line ID.

const DT := 1.0 / 30.0
const DYER_HEAD_Y := 1.88


static func _goto_s1_talk(main: MainGame, pass_drawer: bool, slot_idx: int = 1) -> void:
	var seed_val := TestRpgJob1Study._find_seed_for_check(3, 8, pass_drawer)
	main.rpg.state.set_dice_seed(seed_val)
	main.start_rpg_case(slot_idx, true)
	await TestRpgJob1Study._settle(main, 2)
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	TestRpgJob1Study._walk_bot_to(main, TestRpgJob1Study._object_interact_pos("S1-030"))
	TestRpgJob1Study._send_action_key(main, "interact")
	TestRpgJob1Study._choose_by_id(main, "S1-041")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	TestRpgJob1Study._walk_bot_to(main, TestRpgJob1Study._object_interact_pos("S1-033"))
	TestRpgJob1Study._send_action_key(main, "interact")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	TestRpgJob1Study._choose_by_id(main, "S1-130")
	TestRpgJob1Study._advance_until_explore_or_choices(main)


static func _finish_s1_to_s2_talk(main: MainGame) -> void:
	if main.rpg.state.is_choice_available("S1-505"):
		TestRpgJob1Study._choose_by_id(main, "S1-505")
		TestRpgJob1Study._advance_until_explore_or_choices(main)
	if main.rpg.state.is_choice_available("S1-221"):
		TestRpgJob1Study._choose_by_id(main, "S1-221")
		TestRpgJob1Study._advance_until_explore_or_choices(main)
	if main.rpg.ui.is_room_transitioning():
		TestRpgJob1Study._complete_room_transition(main)
	TestRpgJob1Study._advance_until_explore_or_choices(main)


static func _finish_s2_to_s3_talk(main: MainGame, get_a2: bool = false) -> void:
	if main.rpg.state.is_choice_available("S2-505"):
		TestRpgJob1Study._choose_by_id(main, "S2-505")
		TestRpgJob1Study._advance_until_explore_or_choices(main)
	if get_a2:
		# Pass composure (2 vs 9) on S2-060 -> Clue A2 + mercer_candor
		var comp_seed := TestRpgJob1Study._find_seed_for_check(main.rpg.state.get_skill("composure"), 9, true)
		main.rpg.state.set_dice_seed(comp_seed)
		TestRpgJob1Study._choose_by_id(main, "S2-060")
	else:
		TestRpgJob1Study._choose_by_id(main, "S2-062")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	if main.rpg.ui.is_room_transitioning():
		TestRpgJob1Study._complete_room_transition(main)
	TestRpgJob1Study._advance_until_explore_or_choices(main)


static func _scrim_edges_transparent(tr: TextureRect) -> bool:
	if tr == null or tr.texture == null:
		return false
	var img := tr.texture.get_image()
	if img == null or img.get_width() < 4 or img.get_height() < 4:
		return false
	var w := img.get_width()
	var h := img.get_height()
	for x in range(w):
		if img.get_pixel(x, h - 1).a > 0.01:
			return false
	# Check inner side edge (left side if anchored right, right side if anchored left)
	var inner_x := 0 if tr.anchor_left > 0.5 else (w - 1)
	for y in range(h):
		if img.get_pixel(inner_x, y).a > 0.01:
			return false
	return true


static func run(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	# 1. Exhaustive Loader & Validator across ALL 8 case files (24 scenes), ALL 4 clue files, and show_clues.json
	var errs := RpgContentLoader.validate_all()
	var all_cases := RpgContentLoader.load_all_cases()
	var all_clues := RpgContentLoader.load_all_clues()
	var show_clues := RpgContentLoader.load_show_clues()
	var scenes_dict: Dictionary = all_cases.get("scenes", {})
	var clues_arr: Array = all_clues.get("clues", [])
	var people_dict: Dictionary = show_clues.get("people", {})
	runner._assert(
		errs.is_empty() and scenes_dict.size() == 24 and clues_arr.size() >= 16 and people_dict.size() >= 9,
		"RPG Job 2 (Full Validation): 0 errors across %d scenes (all 8 case files), %d clues (all 4 clue files), and %d show_clues people (errs=%s)" % [
			scenes_dict.size(), clues_arr.size(), people_dict.size(), str(errs),
		]
	)

	# 2. Loader semantics: `any` requirements, `variant_of`, and unmet-`requires` line skipping (S3-520/522/524)
	var any_ok := (
		RpgContentLoader.requirements_met({"any": ["A1", "A2"]}, ["A2"], {}, "case_one")
		and (not RpgContentLoader.requirements_met({"any": ["A1", "A2"]}, [], {}, "case_one"))
		and RpgContentLoader.requirements_met({"has": ["A1"], "lacks": ["mercer_caught"]}, ["A1"], {}, "case_one")
		and (not RpgContentLoader.requirements_met({"has": ["A1"], "lacks": ["mercer_caught"]}, ["A1"], {"mercer_caught": true}, "case_one"))
	)
	var probe := RpgState.new()
	probe._ensure_loaded()
	probe.begin_scene("S3")
	probe.flags = {"mercer_caught": true}
	var res_caught := probe._resolve_next_visible_id("S3-520")
	probe.flags = {"mercer_candor": true}
	var res_candor := probe._resolve_next_visible_id("S3-520")
	probe.flags = {}
	var res_neither := probe._resolve_next_visible_id("S3-520")
	# Also verify variant_of resolution on a real scene that uses variant_of
	var var_ok := false
	for sid_v in scenes_dict.keys():
		var sc: Dictionary = scenes_dict[sid_v]
		var vars: Dictionary = sc.get("variants", {})
		if not vars.is_empty():
			var first_key := String(vars.keys()[0])
			var vlist: Array = vars[first_key]
			if vlist.size() >= 2:
				var probe_v := RpgState.new()
				probe_v._ensure_loaded()
				probe_v.scene_id = String(sid_v)
				probe_v.case_id = String(sc.get("case", "case_one"))
				var first_v_id := String((vlist[0] as Dictionary).get("id", ""))
				var resolved_v := probe_v._resolve_next_visible_id(first_v_id)
				var_ok = resolved_v != "" and resolved_v != "END"
				break
	runner._assert(
		any_ok and res_caught == "S3-520" and res_candor == "S3-522" and res_neither == "S3-524" and var_ok,
		"RPG Job 2 (Loader Rules): any=%s, S3-520 skip=(%s/%s/%s), variant_of=%s" % [
			str(any_ok), res_caught, res_candor, res_neither, str(var_ok),
		]
	)

	# 3. Exhaustive show_clues.json test: every clue x every person is non-empty, default lines never repeat twice in a row
	var show_all_ok := true
	var show_err := ""
	var total_pairs := 0
	for p_v in people_dict.keys():
		var person := String(p_v)
		var st := RpgState.new()
		st._ensure_loaded()
		var pdata: Dictionary = people_dict[person]
		var defs: Array = pdata.get("default", [])
		# Check every clue against this person
		for c_v in clues_arr:
			var cid := String((c_v as Dictionary).get("id", ""))
			var r := st.resolve_show_clue(person, cid, false)
			total_pairs += 1
			var lines: Array = r.get("lines", [])
			if not bool(r.get("ok", false)) or lines.is_empty():
				show_all_ok = false
				show_err = "%s+%s returned empty" % [person, cid]
				break
			for ln_v in lines:
				if String((ln_v as Dictionary).get("text", "")).strip_edges() == "":
					show_all_ok = false
					show_err = "%s+%s has blank line text" % [person, cid]
					break
			if not show_all_ok:
				break
		if not show_all_ok:
			break
		# Check default rotation never repeats consecutively when >= 2 defaults exist
		if defs.size() >= 2:
			var st_rot := RpgState.new()
			st_rot._ensure_loaded()
			var prev_txt := ""
			for _k in range(defs.size() * 2 + 1):
				var dr := st_rot.resolve_show_clue(person, "__unknown_clue_for_default__", false)
				var dlines: Array = dr.get("lines", [])
				var cur_txt := String((dlines[0] as Dictionary).get("text", "")) if not dlines.is_empty() else ""
				if cur_txt == "" or cur_txt == prev_txt:
					show_all_ok = false
					show_err = "%s default repeated ('%s')" % [person, cur_txt]
					break
				prev_txt = cur_txt
		if not show_all_ok:
			break
	runner._assert(
		show_all_ok and total_pairs == people_dict.size() * clues_arr.size() and total_pairs >= 144,
		"RPG Job 2 (Show Clues Matrix): %d person x clue pairs non-empty and default lines never repeat twice in a row (err='%s')" % [total_pairs, show_err]
	)

	# 4. New character & Lounge prop GLB validation (char_mercer.glb, upgraded char_armitage.glb, lounge props)
	var models_ok := true
	var model_detail := ""
	var mercer_path := "res://assets/models/char_mercer.glb"
	var arm_path := "res://assets/models/char_armitage.glb"
	for entry in [
		{"path": mercer_path, "min_h": 1.60, "max_h": 1.80, "extra_node": "Rig_Satchel", "extra_mat": ""},
		{"path": arm_path, "min_h": 1.68, "max_h": 1.86, "extra_node": "", "extra_mat": "ArmitageFolio"},
	]:
		var mpath := String(entry["path"])
		if not ResourceLoader.exists(mpath):
			models_ok = false
			model_detail = "missing " + mpath
			break
		var sc := load(mpath) as PackedScene
		var inst := sc.instantiate() as Node3D if sc else null
		if inst == null:
			models_ok = false
			model_detail = "failed load " + mpath
			break
		runner.add_child(inst)
		var meshes := inst.find_children("*", "MeshInstance3D", true, false)
		var torso := inst.find_child("Rig_Torso", true, false)
		var head := inst.find_child("Rig_Head", true, false)
		var extra_node_name := String(entry["extra_node"])
		var extra_mat_name := String(entry["extra_mat"])
		var extra_ok := true
		if extra_node_name != "":
			extra_ok = inst.find_child(extra_node_name, true, false) != null
		if extra_mat_name != "":
			var found_mat := false
			for mi_v in meshes:
				var mi := mi_v as MeshInstance3D
				if mi.mesh == null:
					continue
				for si in range(mi.mesh.get_surface_count()):
					var sm := mi.get_active_material(si)
					if sm != null and sm.resource_name.contains(extra_mat_name):
						found_mat = true
						break
				if found_mat:
					break
			extra_ok = extra_ok and found_mat
		var box := TestRpgJob1Study._merged_aabb(inst)
		var ok_one := (not meshes.is_empty()) and torso != null and head != null and extra_ok and absf(box.position.y) < 0.05 and box.size.y >= float(entry["min_h"]) and box.size.y <= float(entry["max_h"])
		if not ok_one:
			models_ok = false
			model_detail = "%s h=%.2f y=%.3f torso=%s head=%s extra=%s" % [mpath, box.size.y, box.position.y, str(torso != null), str(head != null), str(extra_ok)]
		inst.free()
		if not models_ok:
			break
	for prop_name in ["prop_rpg_mercer_satchel.glb", "prop_rpg_newspaper_stick.glb", "prop_rpg_coffee_cup.glb"]:
		if not ResourceLoader.exists("res://assets/models/" + prop_name):
			models_ok = false
			model_detail = "missing " + prop_name
	runner._assert(
		models_ok,
		"RPG Job 2 (Models): char_mercer.glb (with Rig_Satchel), upgraded char_armitage.glb (with ArmitageFolio), and 3 Lounge props load grounded (%s)" % (model_detail if model_detail != "" else "all ok")
	)

	# 5. All 5 Study repairs verified
	var pass_seed := TestRpgJob1Study._find_seed_for_check(3, 8, true)
	main.rpg.state.set_dice_seed(pass_seed)
	main.start_rpg_case(1, true)
	await TestRpgJob1Study._settle(main, 2)
	var exp_bg := main.rpg.ui.find_child("RpgExploreHeaderBackdrop", true, false) as TextureRect
	var dlg_bg := main.rpg.ui.find_child("RpgDlgHeaderBackdrop", true, false) as TextureRect
	var scrims_clean := _scrim_edges_transparent(exp_bg) and _scrim_edges_transparent(dlg_bg)

	var study_root := main.world_builder.find_child("CampusRoom_study", true, false) as Node3D
	var sconce_glow_ok := false
	var door_bronze_ok := false
	var door_no_gilt := true
	if study_root != null:
		for ch in study_root.get_children():
			if not (ch is Node3D):
				continue
			var cm := String(ch.get_meta("campus_model", ""))
			if cm == "sconce":
				for mi_v in ch.find_children("*", "MeshInstance3D", true, false):
					var mi := mi_v as MeshInstance3D
					if mi.mesh == null:
						continue
					for s in range(mi.mesh.get_surface_count()):
						var mat := mi.get_active_material(s) as StandardMaterial3D
						if mat != null and mat.resource_name == "RpgLitSconceGlass" and mat.emission_enabled and mat.emission_energy_multiplier >= 1.5:
							sconce_glow_ok = true
			elif cm == "door" and (ch as Node3D).position.x >= 22.0:
				for mi_v in ch.find_children("*", "MeshInstance3D", true, false):
					var mi := mi_v as MeshInstance3D
					if mi.mesh == null:
						continue
					for s in range(mi.mesh.get_surface_count()):
						var mat := mi.get_active_material(s) as StandardMaterial3D
						if mat != null:
							if mat.resource_name == "RpgDoorQuietBronze":
								door_bronze_ok = true
							if mat.resource_name.contains("Gilt") or mat.resource_name.contains("Brass"):
								door_no_gilt = false

	# Exit RPG mode and confirm action-game dyer_key.light_specular == 0.15 and dyer_rim height == 1.55
	main.rpg.exit_to_title()
	await TestRpgJob1Study._settle(main, 2)
	main.actors.sync_visuals(DT, false)
	var key_spec_ok := main.actors.dyer_key != null and is_equal_approx(main.actors.dyer_key.light_specular, 0.15)
	var rim_height_ok := main.actors.dyer_rim != null and absf(main.actors.dyer_rim.position.y - 1.55) <= 0.08
	runner._assert(
		scrims_clean and sconce_glow_ok and door_bronze_ok and door_no_gilt and key_spec_ok and rim_height_ok,
		"RPG Job 2 (5 Study Repairs): scrims=%s sconce_glow=%s door_bronze=%s no_gilt=%s key_spec=%.2f rim_y=%.2f" % [
			str(scrims_clean), str(sconce_glow_ok), str(door_bronze_ok), str(door_no_gilt),
			main.actors.dyer_key.light_specular if main.actors.dyer_key else -1.0,
			main.actors.dyer_rim.position.y if main.actors.dyer_rim else -1.0,
		]
	)

	# 6. Live Gameplay Bot Verification (JOB_2_NOTES.md tests 1-5 + Lounge/Library room & framing checks)
	await run_bot_tests(runner, main, sandbox_dir)


static func run_bot_tests(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	runner._wipe_sandbox()
	GameState.set_storage_dir(sandbox_dir)

	# --- JOB_2_NOTES Test #1 & #2: Ask every question in two different orders, shared `once`, clue-required visibility + accent mark ---
	# Order 1 on S1-500 (WITH Clue A1): S1-503 (clue-unlocked!), S1-500, S1-504, S1-501, S1-502 -> leave via S1-505
	await _goto_s1_talk(main, true, 1)
	var s1_choices_with_a1 := main.rpg.state.get_available_choices()
	var s1_has_a1_choice := main.rpg.state.is_choice_available("S1-503")
	var s1_show_above_exit := (
		s1_choices_with_a1.size() >= 7
		and String(s1_choices_with_a1[s1_choices_with_a1.size() - 2].get("id", "")) == RpgState.SHOW_CLUE_CHOICE_ID
		and String(s1_choices_with_a1[s1_choices_with_a1.size() - 1].get("id", "")) == "S1-505"
	)
	var s1_503_row := main.rpg.ui.get_choice_row_control("S1-503")
	var s1_clue_mark_ok := s1_503_row != null and s1_503_row.find_child("RpgClueChoiceMark", true, false) != null

	# --- JOB_2_NOTES Test #4: 7+ choices fit/scroll at 1280x720 with >=24px text without covering last spoken line, reachable via keyboard & gamepad ---
	await TestRpgJob1Study._settle(main, 3)
	var t_rect := main.rpg.ui._transcript_scroll.get_global_rect()
	var c_rect := main.rpg.ui._choices_scroll.get_global_rect()
	var no_cover_ok := t_rect.size.y >= 150.0 and (t_rect.position.y + t_rect.size.y) <= (c_rect.position.y + 4.0)
	var total_rows := main.rpg.ui._choice_rows.size()
	var kb_reached := {}
	for _i in range(total_rows):
		kb_reached[main.rpg.ui.get_highlighted_choice_id()] = true
		TestRpgJob1Study._send_key(main, KEY_DOWN)
	var pad_reached := {}
	for _i in range(total_rows):
		pad_reached[main.rpg.ui.get_highlighted_choice_id()] = true
		TestRpgJob1Study._send_joy_btn(main, JOY_BUTTON_DPAD_DOWN)
	var seven_choices_ok := (
		total_rows >= 7
		and RpgStudyUI.STORY_FONT_SIZE >= 24
		and RpgStudyUI.CHOICE_FONT_SIZE >= 24
		and no_cover_ok
		and kb_reached.size() == total_rows
		and pad_reached.size() == total_rows
	)
	runner._assert(
		seven_choices_ok,
		"RPG Job 2 (7+ Choices Layout & Nav): count=%d, transcript_h=%.0f (no overlap=%s), kb_reached=%d/%d, pad_reached=%d/%d" % [
			total_rows, t_rect.size.y, str(no_cover_ok), kb_reached.size(), total_rows, pad_reached.size(), total_rows,
		]
	)

	# --- JOB_2_NOTES Test #3 (Live Gameplay): Show Clue via keyboard/gamepad + Cancel with Back/Esc/B, returns to exact same choice list ---
	var before_show_ids: Array[String] = []
	for ch in main.rpg.state.get_available_choices():
		before_show_ids.append(String(ch.get("id", "")))
	# Open Show Clue picker via real input, then press ESC to cancel cleanly back to choice list
	TestRpgJob1Study._choose_by_id(main, RpgState.SHOW_CLUE_CHOICE_ID)
	var picker_opened := main.rpg.ui.is_clue_picker_open()
	TestRpgJob1Study._send_key(main, KEY_ESCAPE)
	var picker_esc_closed := (not main.rpg.ui.is_clue_picker_open()) and (not main.rpg.ui.is_journal_open()) and main.rpg.state.is_choice_available("S1-505")
	# Open Show Clue picker via gamepad, pick A1 via gamepad, advance response -> returns to exact same choice group!
	TestRpgJob1Study._choose_by_id(main, RpgState.SHOW_CLUE_CHOICE_ID, true)
	var picker_pad_opened := main.rpg.ui.is_clue_picker_open()
	TestRpgJob1Study._choose_by_id(main, "A1", true)
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	var after_show_ids: Array[String] = []
	for ch in main.rpg.state.get_available_choices():
		after_show_ids.append(String(ch.get("id", "")))
	var same_list_after_show := (before_show_ids == after_show_ids) and main.rpg.state.is_clue_shown_in_scene("gedney", "A1")
	# Re-open picker to verify A1 is now dimmed/disabled and Back closes via gamepad B
	TestRpgJob1Study._choose_by_id(main, RpgState.SHOW_CLUE_CHOICE_ID)
	var a1_row_idx := main.rpg.ui.get_choice_index_by_id("A1")
	var a1_dimmed_disabled := a1_row_idx >= 0 and bool(main.rpg.ui._choice_rows[a1_row_idx].get("disabled", false))
	TestRpgJob1Study._send_joy_btn(main, JOY_BUTTON_B)
	var picker_pad_b_closed := not main.rpg.ui.is_clue_picker_open()
	runner._assert(
		picker_opened and picker_esc_closed and picker_pad_opened and same_list_after_show and a1_dimmed_disabled and picker_pad_b_closed,
		"RPG Job 2 (Show Clue Live Flow): open=%s esc=%s pad_open=%s same_list=%s dimmed=%s pad_b=%s" % [
			str(picker_opened), str(picker_esc_closed), str(picker_pad_opened), str(same_list_after_show), str(a1_dimmed_disabled), str(picker_pad_b_closed),
		]
	)

	# Ask every question in S1-500 in Order 1
	var order1_ok := true
	for qid in ["S1-503", "S1-500", "S1-504", "S1-501", "S1-502"]:
		if not TestRpgJob1Study._choose_by_id(main, qid):
			order1_ok = false
			break
		TestRpgJob1Study._advance_until_explore_or_choices(main)
		if main.rpg.state.is_choice_available(qid):
			order1_ok = false
			break

	# Transition to Scene 2 (Faculty Lounge) and test Lounge framing + High/Low + S2-500 Order 1 (including shared `once`!)
	_finish_s1_to_s2_talk(main)
	for _i in range(45):
		main.step_simulation(DT)
	await TestRpgJob1Study._settle(main, 2)

	var vp_size := main.get_viewport().get_visible_rect().size
	if vp_size.x <= 0.0:
		vp_size = Vector2(1280.0, 720.0)
	var cam := main.actors.camera
	var lounge_pitch := RpgStudyStage.camera_pitch_deg("lounge")
	var lounge_m_head := cam.unproject_position(RpgStudyStage.npc_position("lounge", "mercer") + Vector3(0.0, 1.65, 0.0))
	var lounge_d_head := cam.unproject_position(Vector3(GameState.player_x, DYER_HEAD_Y, GameState.player_z))
	var lounge_talk_ok := (
		main.rpg.state.room_id == "lounge"
		and RpgStudyStage.camera_focus_for_state(main.rpg.state) == "mercer"
		and main.rpg._active_npc_node != null and main.rpg._active_npc_node.visible
		and main.rpg._mercer_satchel_node != null and main.rpg._mercer_satchel_node.visible
		and lounge_m_head.x >= 40.0 and lounge_m_head.x <= vp_size.x * 0.50
		and lounge_d_head.x >= 40.0 and lounge_d_head.x <= vp_size.x * 0.50
		and lounge_m_head.y >= 30.0 and lounge_m_head.y <= vp_size.y * 0.72
		and lounge_d_head.y >= 30.0 and lounge_d_head.y <= vp_size.y * 0.72
	)
	# Verify Lounge walkable corners stay inside viewport and solid hearth/chairs block Dyer
	var lounge_corners_ok := _check_room_walk_framing(main, "lounge", vp_size)
	var lounge_hearth_blocked := RpgStudyStage.resolve_walk_position(Vector2(11.0, -0.95), Vector2(0.0, -2.0), false, "lounge")
	var lounge_col_ok := not RpgStudyStage.is_inside_obstacle(lounge_hearth_blocked, "lounge")

	# Verify Lounge High/Low toggle
	var lounge_root := main.world_builder.find_child("CampusRoom_lounge", true, false) as Node3D
	var l_dust := lounge_root.find_child("RpgLoungeSunDust", false, false) as CPUParticles3D if lounge_root else null
	var l_fire := lounge_root.find_child("RpgLoungeFireSpot", false, false) as SpotLight3D if lounge_root else null
	var l_sun := lounge_root.find_child("RpgLoungeSunSpotLeft", false, false) as SpotLight3D if lounge_root else null
	var l_bounce := lounge_root.find_child("RpgLowBounceFill", false, false) as OmniLight3D if lounge_root else null
	GameState.set_graphics_quality("low")
	main.step_simulation(DT)
	var l_low_ok := l_dust != null and (not l_dust.visible) and l_sun != null and (not l_sun.shadow_enabled) and l_fire != null and l_fire.visible and l_bounce != null and l_bounce.light_energy > 1.0
	GameState.set_graphics_quality("high")
	main.step_simulation(DT)
	var l_high_ok := l_dust != null and l_dust.visible and l_sun != null and l_sun.shadow_enabled and l_bounce != null and l_bounce.light_energy <= 0.01
	runner._assert(
		lounge_pitch >= 30.0 and lounge_pitch <= 35.0 and lounge_talk_ok and lounge_corners_ok and lounge_col_ok and l_low_ok and l_high_ok,
		"RPG Job 2 (Faculty Lounge): pitch=%.1f talk=%s (mercer=%s dyer=%s) corners=%s col=%s low=%s high=%s" % [
			lounge_pitch, str(lounge_talk_ok), str(lounge_m_head), str(lounge_d_head), str(lounge_corners_ok), str(lounge_col_ok), str(l_low_ok), str(l_high_ok),
		]
	)

	# Ask S2-500 questions in Order 1 (checking shared `once` key removes both S2-502 and S2-503!)
	var s2_has_a1 := main.rpg.state.is_choice_available("S2-504")
	var s2_shared_once_ok := false
	TestRpgJob1Study._choose_by_id(main, "S2-502")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	s2_shared_once_ok = (not main.rpg.state.is_choice_available("S2-502")) and (not main.rpg.state.is_choice_available("S2-503"))
	for qid in ["S2-504", "S2-500", "S2-501"]:
		if not TestRpgJob1Study._choose_by_id(main, qid):
			order1_ok = false
			break
		TestRpgJob1Study._advance_until_explore_or_choices(main)
	# Also verify showing Clue A1 to Mercer returns to the same choice list
	TestRpgJob1Study._choose_by_id(main, RpgState.SHOW_CLUE_CHOICE_ID)
	TestRpgJob1Study._choose_by_id(main, "A1")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	var s2_after_show_ok := main.rpg.state.is_choice_available("S2-505") and main.rpg.state.is_clue_shown_in_scene("mercer", "A1")

	# Transition to Scene 3 (Orne Library) with Clue A2 gained so both S3-503 (A1) & S3-504 (A2) unlock!
	_finish_s2_to_s3_talk(main, true)
	for _i in range(45):
		main.step_simulation(DT)
	await TestRpgJob1Study._settle(main, 2)

	var lib_pitch := RpgStudyStage.camera_pitch_deg("library")
	var lib_a_head := cam.unproject_position(RpgStudyStage.npc_position("library", "armitage") + Vector3(0.0, 1.72, 0.0))
	var lib_d_head := cam.unproject_position(Vector3(GameState.player_x, DYER_HEAD_Y, GameState.player_z))
	var lib_talk_ok := (
		main.rpg.state.room_id == "library"
		and RpgStudyStage.camera_focus_for_state(main.rpg.state) == "armitage"
		and main.rpg._active_npc_node != null and main.rpg._active_npc_node.visible
		and lib_a_head.x >= 40.0 and lib_a_head.x <= vp_size.x * 0.50
		and lib_d_head.x >= 40.0 and lib_d_head.x <= vp_size.x * 0.50
		and lib_a_head.y >= 30.0 and lib_a_head.y <= vp_size.y * 0.72
		and lib_d_head.y >= 30.0 and lib_d_head.y <= vp_size.y * 0.72
	)
	var lib_corners_ok := _check_room_walk_framing(main, "library", vp_size)
	var lib_table_blocked := RpgStudyStage.resolve_walk_position(Vector2(15.5, -0.85), Vector2(0.0, -2.0), false, "library")
	var lib_col_ok := not RpgStudyStage.is_inside_obstacle(lib_table_blocked, "library")

	var lib_root := main.world_builder.find_child("CampusRoom_library", true, false) as Node3D
	var lib_dust := lib_root.find_child("RpgLibraryGoldDust1", false, false) as CPUParticles3D if lib_root else null
	var lib_sun := lib_root.find_child("RpgLibrarySunSpot", false, false) as SpotLight3D if lib_root else null
	var lib_lec := lib_root.find_child("RpgLibraryLecternSpot", false, false) as SpotLight3D if lib_root else null
	var lib_bounce := lib_root.find_child("RpgLowBounceFill", false, false) as OmniLight3D if lib_root else null
	GameState.set_graphics_quality("low")
	main.step_simulation(DT)
	var lib_low_ok := lib_dust != null and (not lib_dust.visible) and lib_lec != null and (not lib_lec.shadow_enabled) and lib_sun != null and lib_sun.visible and lib_bounce != null and lib_bounce.light_energy > 1.0
	GameState.set_graphics_quality("high")
	main.step_simulation(DT)
	var lib_high_ok := lib_dust != null and lib_dust.visible and lib_lec != null and lib_lec.shadow_enabled and lib_bounce != null and lib_bounce.light_energy <= 0.01
	runner._assert(
		lib_pitch >= 30.0 and lib_pitch <= 35.0 and lib_talk_ok and lib_corners_ok and lib_col_ok and lib_low_ok and lib_high_ok,
		"RPG Job 2 (Orne Library): pitch=%.1f talk=%s (armitage=%s dyer=%s) corners=%s col=%s low=%s high=%s" % [
			lib_pitch, str(lib_talk_ok), str(lib_a_head), str(lib_d_head), str(lib_corners_ok), str(lib_col_ok), str(lib_low_ok), str(lib_high_ok),
		]
	)

	# Verify S3-500 has both clue-unlocked questions (S3-503 & S3-504) with accent marks, and ask all 5 in Order 1
	var s3_both_clues_ok := (
		main.rpg.state.is_choice_available("S3-503")
		and main.rpg.state.is_choice_available("S3-504")
		and main.rpg.ui.get_choice_row_control("S3-503").find_child("RpgClueChoiceMark", true, false) != null
		and main.rpg.ui.get_choice_row_control("S3-504").find_child("RpgClueChoiceMark", true, false) != null
	)
	for qid in ["S3-504", "S3-501", "S3-503", "S3-500", "S3-502"]:
		if not TestRpgJob1Study._choose_by_id(main, qid):
			order1_ok = false
			break
		TestRpgJob1Study._advance_until_explore_or_choices(main)
		if main.rpg.state.is_choice_available(qid):
			order1_ok = false
			break
	# Leave Scene 3 -> reach end card
	TestRpgJob1Study._choose_by_id(main, "S3-505")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	TestRpgJob1Study._choose_by_id(main, "S3-052")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	TestRpgJob1Study._choose_by_id(main, "S3-131")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	var order1_ended := main.rpg.ui.is_end_card_showing()
	TestRpgJob1Study._send_action_key(main, "interact")
	await TestRpgJob1Study._settle(main, 2)

	# Order 2 (WITHOUT Clue A1 or A2): verify clue-locked choices are hidden, ask every remaining question in reverse order
	await _goto_s1_talk(main, false, 2)
	var s1_no_a1_hidden := not main.rpg.state.is_choice_available("S1-503")
	var order2_ok := true
	for qid in ["S1-504", "S1-502", "S1-501", "S1-500"]:
		if not TestRpgJob1Study._choose_by_id(main, qid):
			order2_ok = false
			break
		TestRpgJob1Study._advance_until_explore_or_choices(main)
	_finish_s1_to_s2_talk(main)
	var s2_no_a1_hidden := not main.rpg.state.is_choice_available("S2-504")
	# Order 2 on S2-500 picks S2-503 first (confirming S2-502 also disappears!)
	TestRpgJob1Study._choose_by_id(main, "S2-503")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	var s2_reverse_shared_ok := (not main.rpg.state.is_choice_available("S2-502")) and (not main.rpg.state.is_choice_available("S2-503"))
	for qid in ["S2-501", "S2-500"]:
		if not TestRpgJob1Study._choose_by_id(main, qid):
			order2_ok = false
			break
		TestRpgJob1Study._advance_until_explore_or_choices(main)
	_finish_s2_to_s3_talk(main, false)
	var s3_no_clues_hidden := (not main.rpg.state.is_choice_available("S3-503")) and (not main.rpg.state.is_choice_available("S3-504"))
	for qid in ["S3-502", "S3-500", "S3-501"]:
		if not TestRpgJob1Study._choose_by_id(main, qid):
			order2_ok = false
			break
		TestRpgJob1Study._advance_until_explore_or_choices(main)
	main.rpg.exit_to_title()
	await TestRpgJob1Study._settle(main, 2)

	runner._assert(
		s1_has_a1_choice and s1_show_above_exit and s1_clue_mark_ok and s2_has_a1 and s2_shared_once_ok and s2_after_show_ok and s3_both_clues_ok and order1_ok and order1_ended and s1_no_a1_hidden and s2_no_a1_hidden and s2_reverse_shared_ok and s3_no_clues_hidden and order2_ok,
		"RPG Job 2 (Free Conversation Orders & Clue Gating): order1=%s order2=%s clue_marks=%s shared_once=(%s/%s) hidden_without_clues=(%s/%s/%s)" % [
			str(order1_ok), str(order2_ok), str(s1_clue_mark_ok and s3_both_clues_ok),
			str(s2_shared_once_ok), str(s2_reverse_shared_ok),
			str(s1_no_a1_hidden), str(s2_no_a1_hidden), str(s3_no_clues_hidden),
		]
	)

	# --- JOB_2_NOTES Test #5: Save & Quit mid-scene in EACH room (study, lounge, library) & mid-choice-list; asked questions stay gone; Job 1 v1 save loads ---
	# 5a. Mid S1-500 in Study
	await _goto_s1_talk(main, true, 1)
	TestRpgJob1Study._choose_by_id(main, "S1-500")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	TestRpgJob1Study._choose_by_id(main, "S1-502")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	main.rpg.save_and_return_to_title()
	await TestRpgJob1Study._settle(main, 2)
	main.continue_rpg_case(1)
	await TestRpgJob1Study._settle(main, 2)
	var save_s1_ok := (
		main.rpg.state.scene_id == "S1"
		and main.rpg.state.room_id == "study"
		and (not main.rpg.state.is_choice_available("S1-500"))
		and (not main.rpg.state.is_choice_available("S1-502"))
		and main.rpg.state.is_choice_available("S1-501")
		and main.rpg.state.is_choice_available("S1-505")
	)

	# 5b. Mid S2-500 in Faculty Lounge
	_finish_s1_to_s2_talk(main)
	TestRpgJob1Study._choose_by_id(main, "S2-500")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	TestRpgJob1Study._choose_by_id(main, "S2-502")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	main.rpg.save_and_return_to_title()
	await TestRpgJob1Study._settle(main, 2)
	main.continue_rpg_case(1)
	await TestRpgJob1Study._settle(main, 2)
	var save_s2_ok := (
		main.rpg.state.scene_id == "S2"
		and main.rpg.state.room_id == "lounge"
		and (not main.rpg.state.is_choice_available("S2-500"))
		and (not main.rpg.state.is_choice_available("S2-502"))
		and (not main.rpg.state.is_choice_available("S2-503"))
		and main.rpg.state.is_choice_available("S2-501")
		and main.rpg.state.is_choice_available("S2-505")
	)

	# 5c. Mid S3-500 in Orne Library
	_finish_s2_to_s3_talk(main, true)
	TestRpgJob1Study._choose_by_id(main, "S3-501")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	main.rpg.save_and_return_to_title()
	await TestRpgJob1Study._settle(main, 2)
	main.continue_rpg_case(1)
	await TestRpgJob1Study._settle(main, 2)
	var save_s3_ok := (
		main.rpg.state.scene_id == "S3"
		and main.rpg.state.room_id == "library"
		and (not main.rpg.state.is_choice_available("S3-501"))
		and main.rpg.state.is_choice_available("S3-500")
		and main.rpg.state.is_choice_available("S3-505")
	)
	main.rpg.exit_to_title()
	await TestRpgJob1Study._settle(main, 2)

	# 5d. Backward compatibility: Job 1 v1 save file (lacking v2 keys) still loads cleanly!
	var v1_payload := {
		"version": 1,
		"slot": 3,
		"case_id": "case_one",
		"scene_id": "S1",
		"room_id": "study",
		"current_line_id": "S1-030",
		"awaiting_room_explore": true,
		"scene_ended": false,
		"gedney_arrived": false,
		"gedney_departed": false,
		"active_focus": "explore",
		"skills": {"fieldcraft": 3, "occultism": 2, "composure": 2, "medicine": 1, "mechanics": 2, "stealth": 1},
		"initial_trust": {"gedney": 3, "mercer": 2, "armitage": 3, "danforth": 4, "clara": 3},
		"trust": {"gedney": 3, "mercer": 2, "armitage": 3, "danforth": 4, "clara": 3},
		"trust_min": 0,
		"trust_max": 5,
		"trust_log": [],
		"clues": ["A1"],
		"flags": {},
		"used_once": {"desk_drawer": true},
		"applied_effect_lines": {"S1-050": true},
		"transcript": [],
		"player_x": 14.0,
		"player_z": 0.2,
		"player_dir": 1,
	}
	var v1_path := RpgState.rpg_slot_path(sandbox_dir, 3)
	var v1_f := FileAccess.open(v1_path, FileAccess.WRITE)
	v1_f.store_string(JSON.stringify(v1_payload))
	v1_f.close()
	var v1_loaded := main.continue_rpg_case(3)
	await TestRpgJob1Study._settle(main, 2)
	var v1_ok := (
		v1_loaded
		and main.rpg.state.scene_id == "S1"
		and main.rpg.state.room_id == "study"
		and main.rpg.state.clues.has("A1")
		and bool(main.rpg.state.used_once.get("desk_drawer", false))
		and main.rpg.state.is_room_explore_active()
	)
	main.rpg.exit_to_title()
	await TestRpgJob1Study._settle(main, 2)

	runner._assert(
		save_s1_ok and save_s2_ok and save_s3_ok and v1_ok,
		"RPG Job 2 (Per-Room & Mid-List Saves + Job 1 v1 Compat): study=%s lounge=%s library=%s job1_v1=%s" % [
			str(save_s1_ok), str(save_s2_ok), str(save_s3_ok), str(v1_ok),
		]
	)


static func _check_room_walk_framing(main: MainGame, room_id: String, vp_size: Vector2) -> bool:
	var cam := main.actors.camera
	var prev_cam := RpgStudyStage.camera_for_room_and_focus(room_id, RpgStudyStage.camera_focus_for_state(main.rpg.state))
	var exp_cam := RpgStudyStage.camera_for_room_and_focus(room_id, "explore")
	main.actors.set_rpg_camera_target(exp_cam["pos"] as Vector3, exp_cam["look_at"] as Vector3, float(exp_cam["fov"]), true)
	main.actors.sync_visuals(DT, false)
	var strip := main.rpg.ui.get_explore_hint_rect()
	var ok := true
	for corner in RpgStudyStage.walkable_corners(room_id):
		var cpos := RpgStudyStage.resolve_walk_position(corner, Vector2.ZERO, false, room_id)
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
		var over_strip := strip.size.x > 0.0 and (strip.grow(4.0).has_point(feet_s) or strip.grow(4.0).has_point(head_s))
		if not in_view or over_strip:
			ok = false
			break
	main.actors.set_rpg_camera_target(prev_cam["pos"] as Vector3, prev_cam["look_at"] as Vector3, float(prev_cam["fov"]), true)
	main.actors.sync_visuals(DT, false)
	return ok
