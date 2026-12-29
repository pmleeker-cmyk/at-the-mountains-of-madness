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

	# 4. Ch. VIII Stregoicavar: 3 strikes on the Stone between passes of its shadow
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = GameState.gate_x
	GameState.stregoicavar_shadow_x = 10.0 # clear of stone
	main.interactions.interact(find_hs.call("black_stone_altar"))
	var s1_ok := GameState.ch8_stone_strikes == 1 and (not GameState.dialogue_open) and (not GameState.ch8_shadow_passed_since_strike)
	main.interactions.interact(find_hs.call("black_stone_altar"))
	var s2_needs_pass := GameState.ch8_stone_strikes == 1 and (not GameState.dialogue_open)
	GameState.ch8_shadow_passed_since_strike = true
	main.interactions.interact(find_hs.call("black_stone_altar"))
	var s2_ok := GameState.ch8_stone_strikes == 2 and (not GameState.dialogue_open)
	GameState.ch8_shadow_passed_since_strike = true
	main.interactions.interact(find_hs.call("black_stone_altar"))
	var s3_ok := GameState.ch8_stone_strikes == 3
	var ch8_unlocked := GameState.dialogue_open
	main.modals.dialog.close_log()
	runner._assert(s1_ok and s2_needs_pass and s2_ok and s3_ok and ch8_unlocked,
		"Part 3 Ch. VIII Black Stone Gate: Strike 1(%s), blocks repeat before shadow pass(%s), Strike 2(%s), Strike 3(%s), unlocks climax(%s)" % [str(s1_ok), str(s2_needs_pass), str(s2_ok), str(s3_ok), str(ch8_unlocked)])
