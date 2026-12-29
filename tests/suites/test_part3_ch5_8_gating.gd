class_name TestPart3Ch58Gating
extends RefCounted
## Part 3 verification: Chapters V-VIII require their own play steps,
## holding right cannot finish any of them, and progress persists in saves.


static func run(runner: Node, main: MainGame, _sandbox_dir: String) -> void:
	# Helper to fetch hotspot by kind or id
	var find_hs := func(kind_or_id: String, by_id: bool = false) -> Dictionary:
		for h in GameState.hotspots:
			if by_id and String(h.get("id", "")) == kind_or_id:
				return h
			if (not by_id) and String(h.get("kind", "")) == kind_or_id:
				return h
		return {}

	# 1. Holding right straight to the exit cannot finish Ch. V, VI, VII, or VIII
	var ch5_blocked := true
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = GameState.gate_x
	main.interactions.interact(find_hs.call("innsmouth_extract"))
	ch5_blocked = (not GameState.dialogue_open) and (not GameState.ended)

	# Ch. V full step gate + save/load
	GameState.ch5_zadok_heard = true
	main.interactions.interact(find_hs.call("innsmouth_extract"))
	var ch5_needs_lamp := (not GameState.dialogue_open)
	GameState.beacons[0]["lit"] = true
	main.interactions.interact(find_hs.call("innsmouth_extract"))
	var ch5_needs_surge := (not GameState.dialogue_open)
	GameState.ch5_tide_surge_survived = true
	GameState.save_run("Ch5 Progress")
	GameState.ch5_zadok_heard = false
	GameState.ch5_tide_surge_survived = false
	var ch5_loaded := main.resume_saved_expedition() and GameState.ch5_zadok_heard and GameState.ch5_tide_surge_survived
	main.interactions.interact(find_hs.call("innsmouth_extract"))
	var ch5_unlocked := GameState.dialogue_open
	main.modals.dialog.close_log()
	runner._assert(ch5_blocked and ch5_needs_lamp and ch5_needs_surge and ch5_loaded and ch5_unlocked,
		"Part 3 Ch. V Innsmouth Gate: Holding right blocked(%s), needs lamp(%s), needs tide surge(%s), persists(%s), unlocks after all steps(%s)" % [str(ch5_blocked), str(ch5_needs_lamp), str(ch5_needs_surge), str(ch5_loaded), str(ch5_unlocked)])

	# 2. Ch. VI Dunwich: Horror hides after each verse and must be dusted again even at Insight >= 60
	main.launch_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.insight = 95.0
	var altar_x := GameState.gate_x
	main.dunwich.entity_x = altar_x - 2.0
	main.dunwich.entity_visible_timer = 0.0
	var ch6_blocked_undusted := not bool(main.dunwich.advance_incantation(altar_x, altar_x, 95.0, false).get("ok", false))
	main.dunwich.entity_visible_timer = 8.0
	var v1 := main.dunwich.advance_incantation(altar_x, altar_x, 95.0, false)
	var hid_after_v1 := bool(v1.get("ok", false)) and (not main.dunwich.is_entity_visible()) and main.dunwich.entity_x < altar_x - 10.0
	var v2_blocked := not bool(main.dunwich.advance_incantation(altar_x, altar_x, 95.0, false).get("ok", false))
	runner._assert(ch6_blocked_undusted and hid_after_v1 and v2_blocked,
		"Part 3 Ch. VI Dunwich Loop: Undusted altar blocked even at 95 Insight(%s), Horror hides after verse 1(%s), verse 2 requires re-dusting(%s)" % [str(ch6_blocked_undusted), str(hid_after_v1), str(v2_blocked)])

	# 3. Ch. VII Commoriom: leaf -> brazier -> obsidian -> flare + 25s hold at arch
	main.launch_hyperborea_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = GameState.gate_x
	main.interactions.interact(find_hs.call("hyperborea_seal"))
	var ch7_blocked := (not GameState.dialogue_open) and (not GameState.ended)
	main.interactions.interact(find_hs.call("hyp_eibon_leaf", true))
	main.modals.dialog.close_log()
	GameState.beacons[0]["lit"] = true
	main.interactions.interact(find_hs.call("hyp_obsidian_rubbing", true))
	main.modals.dialog.close_log()
	GameState.flares = 1
	GameState.ch7_arch_hold_timer = 0.0
	main.interactions.interact(find_hs.call("hyperborea_seal"))
	var ch7_needs_hold := (not GameState.dialogue_open)
	GameState.ch7_arch_hold_timer = 25.0
	GameState.save_run("Ch7 Progress")
	GameState.ch7_leaf_read = false
	GameState.ch7_name_learned = false
	GameState.ch7_arch_hold_timer = 0.0
	var ch7_loaded := main.resume_saved_expedition() and GameState.ch7_leaf_read and GameState.ch7_name_learned and GameState.ch7_arch_hold_timer >= 25.0
	main.interactions.interact(find_hs.call("hyperborea_seal"))
	var ch7_unlocked := GameState.dialogue_open
	main.modals.dialog.close_log()
	runner._assert(ch7_blocked and ch7_needs_hold and ch7_loaded and ch7_unlocked,
		"Part 3 Ch. VII Commoriom Gate: Holding right blocked(%s), needs 25s flare hold(%s), persists(%s), unlocks when ready(%s)" % [str(ch7_blocked), str(ch7_needs_hold), str(ch7_loaded), str(ch7_unlocked)])

	# 4. Ch. VIII Stregoicavar: real shadow sweep crosses Black Stone (45.2) AND chapter finishes after midnight
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = GameState.gate_x
	var shadow_crossed_stone := false
	var shadow_cleared_stone := false
	for _s in range(420):
		GameState.sanity = 100.0
		GameState.heat = 100.0
		main.step_simulation(0.05)
		if absf(GameState.stregoicavar_shadow_x - GameState.gate_x) <= 4.5:
			shadow_crossed_stone = true
		elif shadow_crossed_stone:
			shadow_cleared_stone = true
			break
	main.interactions.interact(find_hs.call("black_stone_altar"))
	var s1_ok := GameState.ch8_stone_strikes == 1 and (not GameState.dialogue_open) and (not GameState.ch8_shadow_passed_since_strike)
	main.interactions.interact(find_hs.call("black_stone_altar"))
	var s2_needs_pass := GameState.ch8_stone_strikes == 1 and (not GameState.dialogue_open)
	# Wait for real shadow sweep to reset ch8_shadow_passed_since_strike, then clear for Strike 2
	for _s2 in range(420):
		GameState.sanity = 100.0
		GameState.heat = 100.0
		main.step_simulation(0.05)
		if GameState.ch8_shadow_passed_since_strike and absf(GameState.stregoicavar_shadow_x - GameState.gate_x) > 4.5:
			break
	main.interactions.interact(find_hs.call("black_stone_altar"))
	var s2_ok := GameState.ch8_stone_strikes == 2 and (not GameState.dialogue_open)
	# Verify post-midnight completion: force midnight (timer -> 0), step past cooldown, land Strike 3 & unlock climax!
	GameState.stregoicavar_midnight_timer = 0.02
	for _pm in range(90):
		GameState.sanity = 100.0
		GameState.heat = 100.0
		main.step_simulation(0.05)
		if GameState.stregoicavar_midnight_timer <= 0.0 and GameState.ch8_shadow_passed_since_strike:
			break
	main.interactions.interact(find_hs.call("black_stone_altar"))
	var s3_after_mid := GameState.ch8_stone_strikes == 3 and GameState.dialogue_open
	main.modals.dialog.close_log()
	runner._assert(shadow_crossed_stone and shadow_cleared_stone and s1_ok and s2_needs_pass and s2_ok and s3_after_mid,
		"Ch. VIII Fix: Shadow crosses Stone(%s) & clears(%s), Strike 1(%s), blocks repeat(%s), real-sweep Strike 2(%s), post-midnight Strike 3 & climax(%s)" % [
			str(shadow_crossed_stone), str(shadow_cleared_stone), str(s1_ok), str(s2_needs_pass), str(s2_ok), str(s3_after_mid)])

	# 5. Ch. V Innsmouth surge rules: must not count before Zadok+lamp or on ground; hurts in surge; counts on high ground after Zadok+lamp
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = 38.0
	GameState.player_y = 2.30
	main.innsmouth.tide_state = "RISING"
	main.innsmouth.tide_timer = 0.05
	for _t0 in range(210):
		main.step_simulation(0.05)
	var surge_ignored_before_prereqs := not GameState.ch5_tide_surge_survived
	# Now meet prereqs but stand on ground (y = 0) during SURGE: must HURT and NOT count
	GameState.ch5_zadok_heard = true
	GameState.beacons[0]["lit"] = true
	GameState.player_y = 0.0
	GameState.heat = 90.0
	GameState.sanity = 90.0
	GameState.frost_buffer_timer = 5.0 # standing in surge must hurt even with frost buffer
	main.innsmouth.tide_state = "RISING"
	main.innsmouth.tide_timer = 0.05
	for _t1 in range(210):
		main.step_simulation(0.05)
	var surge_hurt := GameState.heat < 80.0 and GameState.sanity < 85.0
	var surge_rejected_low_ground := not GameState.ch5_tide_surge_survived
	# Now stand on high ground (plat_inns_wharf_2 at y = 2.30) through full surge: MUST count
	GameState.player_x = 38.0
	GameState.player_y = 2.30
	GameState.player_grounded = true
	GameState.active_platform_id = "plat_inns_wharf_2"
	GameState.heat = 95.0
	GameState.sanity = 95.0
	main.innsmouth.tide_state = "RISING"
	main.innsmouth.tide_timer = 0.05
	for _t2 in range(210):
		main.step_simulation(0.05)
	var surge_counted_high := GameState.ch5_tide_surge_survived
	runner._assert(surge_ignored_before_prereqs and surge_hurt and surge_rejected_low_ground and surge_counted_high,
		"Ch. V Surge Fix: Ignored before prereqs(%s), hurts on ground(%s), rejected on ground(%s), counted on high ground(%s)" % [
			str(surge_ignored_before_prereqs), str(surge_hurt), str(surge_rejected_low_ground), str(surge_counted_high)])

	# 6. Ch. VII Commoriom: carried flare does NOT count; lit flare near arch counts; 0-flare resupply at ward-brazier works
	main.launch_hyperborea_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.ch7_leaf_read = true
	GameState.beacons[0]["lit"] = true
	GameState.ch7_name_learned = true
	GameState.player_x = GameState.gate_x
	GameState.flares = 3
	GameState.ch7_arch_hold_timer = 0.0
	for _c7a in range(40):
		GameState.heat = 100.0
		main.step_simulation(0.05)
	var carried_did_not_tick := GameState.ch7_arch_hold_timer == 0.0
	main.actors.spawn_flare(GameState.gate_x, 0.2, 0.0, 0.0, false)
	for _c7b in range(40):
		GameState.heat = 100.0
		main.step_simulation(0.05)
	var lit_did_tick := GameState.ch7_arch_hold_timer > 1.0
	# Zero-flare resupply at lit ward-brazier
	GameState.flares = 0
	GameState.thermite_flares = 0
	main.interactions.interact(find_hs.call("beacon"))
	var resupplied := GameState.flares >= 2
	runner._assert(carried_did_not_tick and lit_did_tick and resupplied,
		"Ch. VII Flare Fix: Carried flare does not tick(%s), lit flare ticks hold(%s), 0-flare resupply at ward-brazier(%s)" % [
			str(carried_did_not_tick), str(lit_did_tick), str(resupplied)])

	# 7. Death shortcut guard: dying mid-collapse in Ch. I must never warp closer to camp exit
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.skip_tutorial(false)
	GameState.start_climax("seal")
	GameState.player_x = 110.0
	GameState.checkpoint_x = GameState.stove_x # stale camp checkpoint
	GameState.respawn_at_checkpoint("cold")
	var no_shortcut := GameState.player_x >= 109.5
	runner._assert(no_shortcut,
		"Death Shortcut Fix: Dying at x=110 during Ch. I seal escape respawns at x=%.1f (never closer to camp exit x=%.1f)" % [GameState.player_x, GameState.stove_x])

	# 8. Tutorial 15s timeout: ignoring tutorial prompt hides it after 15s and restores the goal bar
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.replay_tutorial(false)
	var before_timeout := GameState.get_tutorial_prompt() != ""
	for _tt in range(320): # 16 seconds
		main.step_simulation(0.05)
	var after_timeout_hidden := GameState.get_tutorial_prompt() == ""
	main.hud.refresh()
	var goal_restored: bool = main.hud._objective_label != null and main.hud._objective_label.visible and String(main.hud._objective_label.text) != ""
	GameState.skip_tutorial(false)
	runner._assert(before_timeout and after_timeout_hidden and goal_restored,
		"Tutorial 15s Timeout Fix: Shows initially(%s), auto-hides after 15s(%s), goal line returns(%s)" % [
			str(before_timeout), str(after_timeout_hidden), str(goal_restored)])
