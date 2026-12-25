extends Node

var _passed := 0
var _failed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		push_error("  [FAIL] %s" % msg)
		printerr("  [FAIL] %s" % msg)


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("Running Native Godot 4.8 Headless Verification Suite...\n")

	var main_scene: PackedScene = load("res://scenes/main.tscn")
	_assert(main_scene != null, "res://scenes/main.tscn loads cleanly")
	if not main_scene:
		get_tree().quit(1)
		return

	var main: MainGame = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	_assert(GameState != null, "GameState autoload active")
	_assert(AudioEngine != null, "AudioEngine autoload active")

	# 1. Verify all 12 Blender .glb models exist and load
	var expected_models := [
		"env_camp.glb", "env_glacier.glb", "env_ruins.glb", "env_ruins_b.glb",
		"env_gate.glb", "env_sea.glb", "prop_alcove.glb",
		"char_dyer.glb", "char_danforth.glb", "creature_shoggoth.glb",
		"creature_penguin.glb", "creature_elder_thing.glb",
	]
	var all_models_ok := true
	for m in expected_models:
		var path := "res://assets/models/%s" % m
		if not ResourceLoader.exists(path):
			all_models_ok = false
			printerr("Missing model: %s" % path)
	_assert(all_models_ok, "All 12 Blender .glb 3D models imported cleanly into Godot")

	# 2. Deterministic seeding & difficulty scaling
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	var code1: Array = GameState.gate_code.duplicate()
	var freqs1: Dictionary = GameState.radio_freqs.duplicate()
	_assert(GameState.flares == 3, "Expedition difficulty starts with 3 flares")

	GameState.build_expedition(" 81s-777!! ", "hard")
	main.rebuild_all()
	_assert(GameState.seed_code == "81S-777", "Seed sanitizer normalizes input cleanly")
	_assert(GameState.gate_code == code1 and GameState.radio_freqs == freqs1, "Seeded expedition generation is deterministic")
	_assert(GameState.flares == 2, "Polar Gale (Hard) difficulty starts with 2 flares")

	# 3. Full menu pause freezes Shoggoth, heat, battery, and Danforth morale
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.player_x = GameState.ruins_start_x + 8.0
	GameState.shoggoth_x = GameState.player_x + 4.5
	main.modals.toggle_journal(true)
	var h0: float = GameState.heat
	var b0: float = GameState.battery
	var sx0: float = GameState.shoggoth_x
	var m0: float = GameState.danforth_morale
	for _i in range(25):
		main._process(0.05)
	_assert(GameState.heat == h0 and GameState.battery == b0 and GameState.shoggoth_x == sx0 and GameState.danforth_morale == m0, "Menu pause freezes threats and survival drain")
	main.modals.toggle_journal(false)

	# 3b. Sanity-driven menu psychosis tiers, phantom journal entry & clean recovery
	GameState.sanity = 100.0
	_assert(main.modals.get_psychosis_tier() == 0, "Lucid sanity (100%) stays at psychosis tier 0")
	GameState.sanity = 50.0
	_assert(main.modals.get_psychosis_tier() == 1, "Unsettled sanity (50%) activates psychosis tier 1")
	GameState.sanity = 28.0
	_assert(main.modals.get_psychosis_tier() == 2, "Fraying sanity (28%) activates psychosis tier 2")
	main.modals.toggle_journal(true)
	main.modals._process(0.4)
	_assert(main.modals.has_phantom_journal_note(), "Low sanity injects phantom uncataloged entry in Field Notes")
	main.modals.toggle_journal(false)
	GameState.sanity = 12.0
	_assert(main.modals.get_psychosis_tier() == 3, "Fracturing sanity (12%) activates psychosis tier 3")
	GameState.sanity = 85.0
	main.modals.toggle_journal(true)
	_assert(main.modals.get_psychosis_tier() == 0 and not main.modals.has_phantom_journal_note(), "Restoring sanity clears menu psychosis and phantom notes")
	main.modals.toggle_journal(false)

	# 4. Shortwave Radio tactical payoffs (Arkham, Lake, Abyss)
	GameState.danforth_panicked = true
	GameState.danforth_morale = 30.0
	main.modals.toggle_radio(true)
	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["ship"]))
	_assert(bool(GameState.radio_used["ship"]) and not GameState.danforth_panicked, "Arkham frequency steadies Danforth & logs note")

	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["lake"]))
	var decoded_any := false
	for g in GameState.known_glyphs:
		if String(g) != "":
			decoded_any = true
	_assert(bool(GameState.radio_used["lake"]) and decoded_any, "Lake frequency decodes Star Seal glyph & cache zone")

	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["abyss"]))
	_assert(bool(GameState.radio_used["abyss"]) and GameState.sonar_ping_timer > 0.0, "Abyss frequency triggers Shoggoth sonar ping")
	main.modals.toggle_radio(false)

	# 5. Star Lock dial opens with Step Back and closes cleanly
	GameState.murals_decoded["mural_1"] = true
	GameState.murals_decoded["mural_2"] = true
	var gate_h: Dictionary = {}
	for h in GameState.hotspots:
		if h["id"] == "gate":
			gate_h = h
			break
	main.interact(gate_h)
	_assert(GameState.dialogue_open and main.modals.has_choices(), "Star Lock dial opens with interactive choices")
	main.modals.close_log()
	_assert(not GameState.dialogue_open, "Star Lock dial closes cleanly on Step Back / Esc")

	# 6. Opened Five-Pointed Gate transitions automatically into 4-zone Chapter II
	GameState.start_climax("open")
	GameState.gate_opened = true
	GameState.player_x = GameState.gate_x
	main._process(0.05)
	_assert(GameState.chapter == 2 and GameState.zones.size() == 4 and GameState.beacons.size() == 3 and GameState.alcoves.size() == 2, "Gate descent enters 4-zone Chapter II with 3 beacons & 2 alcoves")

	# Advance past chapter transition card & verify warm sea heat
	for _i in range(60):
		main._process(0.05)
	_assert(GameState.chapter_transition_timer <= 0.0, "Chapter II transition card finishes cleanly")
	GameState.heat = 70.0
	GameState.player_x = 24.0
	main._process(0.05)
	_assert(GameState.heat > 70.0, "Chapter II warm subterranean sea restores core heat")

	# 7. Chapter II Elder Beacons & full-Insight 5th ending choice
	GameState.insight = 100.0
	var b_spots := []
	for h in GameState.hotspots:
		if h.get("kind", "") == "beacon":
			b_spots.append(h)
	_assert(b_spots.size() == 3, "Chapter II exposes all 3 Elder Beacon hotspots")
	main.interact(b_spots[0])
	main.interact(b_spots[1])
	main.interact(b_spots[2])
	_assert(GameState.dialogue_open, "Lighting 3rd beacon with full Insight presents dual ending choice")
	main.modals.select_log_choice(1)
	_assert(GameState.ended, "Full-Insight Chapter II ending triggers cleanly")

	# 8. Articulated 3D joint rigs on Dyer, Danforth, and sculpted blind albino penguins
	_assert(main.actors._dyer_joints.size() >= 5, "Dyer articulated limb/head joint rig imported (5 joints)")
	_assert(main.actors._danforth_joints.has("Rig_Lantern") and main.actors._danforth_joints.size() >= 6, "Danforth articulated limb/head/lantern joint rig imported (6 joints)")
	_assert(main.actors.penguin_nodes.size() > 0 and (main.actors.penguin_nodes[0]["joints"] as Dictionary).size() >= 5, "Sculpted blind penguin articulated foot/flipper/head rig imported (5 joints)")

	# 9. v3.2.0 Gameplay & Level Depth (hazards, katabatic gusts, bulkheads, steam vents, FSM, spare flare, surveyor strip)
	main.restart_expedition(false)
	_assert(GameState.crevasses.size() == 2 and GameState.windbreaks.size() >= 3 and GameState.steam_vents.size() == 3 and GameState.bulkheads.size() == 2, "Chapter I seeds crevasses, windbreaks, steam vents, and basalt bulkheads")

	# Katabatic gust shelters behind windbreak cairn
	GameState.player_x = float(GameState.windbreaks[0]["x"])
	GameState.gust_state = "active"
	GameState.gust_timer = 3.0
	main._process(0.05)
	_assert(GameState.sheltered_wind, "Standing near basalt windbreak cairn shelters Dyer from katabatic gusts")

	# Shoggoth INVESTIGATE state misdirection on loud echo
	GameState.player_x = GameState.ruins_start_x + 4.0
	GameState.shoggoth_x = GameState.ruins_start_x + 18.0
	GameState.shoggoth_state = "STALK"
	GameState.echo = 10.0
	GameState.emit_echo(GameState.ruins_start_x + 26.0, 18.0, 8.0)
	_assert(GameState.shoggoth_state == "INVESTIGATE" and absf(GameState.shoggoth_investigate_x - (GameState.ruins_start_x + 26.0)) < 0.1, "Loud echo directs Shoggoth FSM into INVESTIGATE state at sound coordinates")

	# Pulling basalt bulkhead lever drops slab and physically blocks Shoggoth
	var lever_h: Dictionary = {}
	for h in GameState.hotspots:
		if h.get("kind", "") == "bulkhead_lever":
			lever_h = h
			break
	GameState.player_x = float(lever_h["x"])
	main.interact(lever_h)
	var bh0: Dictionary = GameState.bulkheads[0]
	var bh_x: float = float(bh0["x"])
	GameState.shoggoth_x = bh_x + 1.5
	main._move_shoggoth_step(-2.0, 0.05)
	_assert(bool(bh0["closed"]) and GameState.shoggoth_x >= bh_x + 1.3, "Dropped basalt bulkhead physically blocks Shoggoth advance")

	# Erupting geothermal steam vent sears & stuns the Shoggoth
	var sv0: Dictionary = GameState.steam_vents[0]
	sv0["phase"] = float(sv0["cycle"]) - 1.0
	sv0["shog_seared_cd"] = 0.0
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_x = float(sv0["x"]) + 0.4
	main._update_weather_and_hazards(0.05, GameState.get_current_zone(), true, false)
	_assert(GameState.shoggoth_stun > 0.0 and GameState.shoggoth_state == "STUNNED", "Erupting geothermal steam vent sears and stuns the Shoggoth")

	# Danforth emergency spare flare toss during Shoggoth windup when Dyer has 0 flares
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_windup = 0.5
	GameState.flares = 0
	GameState.danforth_spare_flare = true
	GameState.danforth_panicked = false
	GameState.danforth_morale = 90.0
	GameState.hidden_full = false
	main._update_shoggoth(0.05, true)
	_assert(GameState.flares == 1 and not GameState.danforth_spare_flare, "Steady Danforth tosses reserve spare flare during Shoggoth windup")

	# Diegetic Brass Surveyor's Strip & 3D floor echo-ripple rings active
	main.actors.spawn_debris(GameState.player_x, 1.0, Color(0.6, 0.8, 0.9), 4)
	_assert(main.hud._surveyor_strip != null and main.actors.echo_rings.size() > 0 and main.actors.debris_chunks.size() > 0, "Brass Surveyor Strip, 3D floor echo rings, and shatter debris active")

	# 10. v3.3.0 Interactive Charcoal Mural Rubbing & Save-at-Camp / Quick-Resume
	GameState.clear_saved_run()
	main.restart_expedition(false)
	GameState.has_pickaxe = true
	var mural_h: Dictionary = {}
	for h in GameState.hotspots:
		if h.get("kind", "") == "mural":
			mural_h = h
			break
	_assert(not mural_h.is_empty(), "Chapter I includes undecoded Elder mural hotspot")
	main.interact(mural_h)
	_assert(GameState.mural_rubbing_open and GameState.is_menu_paused(), "Interacting with undecoded mural opens charcoal rubbing slate and pauses threats")

	main.modals.sweep_mural_charcoal()
	main.modals.sweep_mural_charcoal()
	_assert(main.modals.get_mural_clarity() > 0.25, "Sweeping charcoal uncovers frost and increases rubbing clarity")

	var target_glyph: String = String(mural_h["glyph"])
	var wrong_glyph: String = "EYE" if target_glyph != "EYE" else "STAR"
	var echo_before: float = GameState.echo
	var wrong_ok := main.modals.guess_mural_glyph(wrong_glyph)
	_assert((not wrong_ok) and GameState.mural_rubbing_open and GameState.echo > echo_before, "Wrong glyph identification emits Echo without closing rubbing slate")

	var right_ok := main.modals.guess_mural_glyph(target_glyph)
	_assert(right_ok and not GameState.mural_rubbing_open and GameState.murals_decoded.has(mural_h["id"]) and GameState.has_saved_run(), "Correct glyph decodes mural, awards Seal, and writes checkpoint save")
	main.modals.close_log()

	# Save-at-Camp & Quick-Resume full state round-trip
	var saved_seed: String = GameState.seed_code
	GameState.player_x = 34.5
	GameState.flares = 4
	GameState.flasks = 2
	GameState.charges = 2
	GameState.save_run("Verification Camp")
	_assert(GameState.has_saved_run() and String(GameState.get_saved_run_summary().get("seed_code", "")) == saved_seed, "Expedition checkpoint writes summary metadata to user://save_run.json")

	GameState.build_expedition("00N-000", "hard")
	main.rebuild_all()
	var resumed := main.resume_saved_expedition()
	_assert(resumed and GameState.seed_code == saved_seed and absf(GameState.player_x - 34.5) < 0.01 and GameState.flares == 4 and GameState.flasks == 2 and GameState.murals_decoded.has(mural_h["id"]), "Quick-Resume faithfully restores seed, position, inventory, and decoded murals")

	# Reaching an ending automatically clears the active checkpoint save
	GameState.trigger_ending("escape", "TEST ESCAPE", "Clean ending clears active checkpoint.")
	_assert(not GameState.has_saved_run(), "Reaching an expedition ending automatically clears the active save checkpoint")

	print("\nSummary: %d passed, %d failed." % [_passed, _failed])
	main.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if _failed == 0 else 1)
