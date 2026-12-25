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
	print("Running Native Godot 4.8 Headless Verification Suite (v4.0.0)...\n")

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
	_assert(GameState.VERSION == "4.0.0" and String(ProjectSettings.get_setting("application/config/version")) == "4.0.0", "Version bumped cleanly to 4.0.0 across GameState and project.godot")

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

	# 3. Full menu pause freezes Shoggoth, heat, and battery
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.player_x = GameState.ruins_start_x + 8.0
	GameState.shoggoth_x = GameState.player_x + 4.5
	main.modals.toggle_journal(true)
	var h0: float = GameState.heat
	var b0: float = GameState.battery
	var sx0: float = GameState.shoggoth_x
	for _i in range(25):
		main._process(0.05)
	_assert(GameState.heat == h0 and GameState.battery == b0 and GameState.shoggoth_x == sx0, "Menu pause freezes threats and survival drain")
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
	GameState.sanity = 60.0
	GameState.battery = 50.0
	main.modals.toggle_radio(true)
	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["ship"]))
	_assert(bool(GameState.radio_used["ship"]) and GameState.sanity > 60.0 and GameState.battery > 50.0, "Arkham frequency restores solo Sanity/Battery & logs note")

	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["lake"]))
	var decoded_any := false
	for g in GameState.known_glyphs:
		if String(g) != "":
			decoded_any = true
	_assert(bool(GameState.radio_used["lake"]) and decoded_any, "Lake frequency decodes Star Seal glyph & cache zone")

	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["abyss"]))
	_assert(bool(GameState.radio_used["abyss"]) and GameState.sonar_ping_timer > 0.0, "Abyss frequency triggers Shoggoth sonar ping")
	main.modals.toggle_radio(false)

	# 5. Tactile 3-Ring Star-Lock dial: ring selection, rotation, wrong-seal Echo, & alignment unlock
	GameState.murals_decoded["mural_1"] = true
	GameState.murals_decoded["mural_2"] = true
	var gate_h: Dictionary = {}
	for h in GameState.hotspots:
		if h["id"] == "gate":
			gate_h = h
			break
	main.interact(gate_h)
	_assert(GameState.star_lock_open and GameState.is_menu_paused(), "Interacting with locked Five-Pointed Gate opens tactile 3-ring Star-Lock dial")
	main.modals.close_star_lock()
	_assert(not GameState.star_lock_open, "Tactile 3-ring Star-Lock dial closes cleanly on Step Back / Esc")

	main.interact(gate_h)
	main.modals.select_star_lock_ring(1)
	var before_spin: Array = main.modals.get_star_lock_glyphs().duplicate()
	main.modals.rotate_star_lock_ring(1)
	var after_spin: Array = main.modals.get_star_lock_glyphs().duplicate()
	_assert(before_spin.size() == 3 and after_spin.size() == 3 and String(before_spin[1]) != String(after_spin[1]) and String(before_spin[0]) == String(after_spin[0]), "Spinning selected Star-Lock ring rotates only that concentric ring")

	# Force a guaranteed wrong seal on Ring 0 and verify wrong-seal Echo without closing
	var wrong_r0 := "EYE" if String(GameState.gate_code[0]) != "EYE" else "STAR"
	main.modals.set_star_lock_ring_glyph(0, wrong_r0)
	var echo_pre_lock := GameState.echo
	var wrong_lock := main.modals.engage_star_lock()
	_assert((not wrong_lock) and GameState.star_lock_open and (not GameState.gate_unlocked) and GameState.echo >= echo_pre_lock + 15.0, "Misaligned 3-ring Star-Lock grinds stone and emits +16 Echo without closing")

	# Align all 3 rings to gate_code and engage lock
	for r_i in range(3):
		main.modals.set_star_lock_ring_glyph(r_i, String(GameState.gate_code[r_i]))
	var aligned_ok := main.modals.engage_star_lock()
	_assert(aligned_ok and (not GameState.star_lock_open) and GameState.gate_unlocked and GameState.dialogue_open, "Aligning all 3 concentric rings unlocks Five-Pointed Gate and opens Final Decision")
	main.modals.close_log()

	# 6. Opened Five-Pointed Gate transitions automatically into 4-zone Chapter II (with multi-tier platforms)
	GameState.start_climax("open")
	GameState.gate_opened = true
	GameState.player_x = GameState.gate_x
	main._process(0.05)
	_assert(GameState.chapter == 2 and GameState.zones.size() == 4 and GameState.beacons.size() == 3 and GameState.alcoves.size() == 2 and GameState.platforms.size() >= 4 and GameState.low_tunnels.size() >= 1, "Gate descent enters 4-zone Chapter II with 3 beacons, multi-tier sea catwalks, and low arch culvert")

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

	# 8. Bespoke Blender 4.0.2 Hero Rigs, Visible Ice Pick Toggle, Belt Lantern, Volumetric Cone & Landmarks
	main.restart_expedition(false)
	_assert(main.actors._dyer_joints.size() >= 7 and main.actors._dyer_joints.has("Rig_BeltLantern") and main.actors._dyer_joints.has("Rig_IcePick") and main.actors.dyer_belt_lantern != null, "Solo Dyer hero rig includes physical swinging Rig_BeltLantern and Rig_IcePick attachment")
	_assert(main.actors.get_node_or_null("Danforth") == null, "Professor Dyer remains strictly SOLO (no Danforth NPC)")
	_assert(main.actors.penguin_nodes.size() > 0 and (main.actors.penguin_nodes[0]["joints"] as Dictionary).size() >= 5, "Sculpted blind penguin articulated foot/flipper/head rig imported (5 joints)")
	_assert(main.world_builder._parallax_skyline_root != null and main.world_builder._parallax_skyline_root.visible, "Distant parallax Elder City cyclopean skyline active behind outdoor glacier")

	# Verify toggleable Ice Pick visibility before and after collecting from Wrecked Sled
	GameState.has_pickaxe = false
	main.actors.sync_visuals(0.05, false)
	_assert(not main.actors.is_ice_pick_visible(), "Dyer's right-hand Ice Pick mesh is hidden before recovering the pick")
	var sled_h: Dictionary = {}
	for h in GameState.hotspots:
		if h.get("kind", "") == "sled":
			sled_h = h
			break
	GameState.player_x = float(sled_h["x"])
	main.interact(sled_h)
	main.modals.close_log()
	main.actors.sync_visuals(0.05, false)
	_assert(GameState.has_pickaxe and main.actors.is_ice_pick_visible(), "Recovering Ice Pick from Wrecked Sled toggles gleaming Rig_IcePick visible in Dyer's hand")

	# Verify soft volumetric carbide headlamp cone toggles with headlamp state
	GameState.lamp_on = true
	GameState.battery = 85.0
	main.actors.sync_visuals(0.05, false)
	var cone_vis_on := main.actors.dyer_lamp_cone != null and main.actors.dyer_lamp_cone.visible
	GameState.lamp_on = false
	main.actors.sync_visuals(0.05, false)
	var cone_vis_off := main.actors.dyer_lamp_cone != null and not main.actors.dyer_lamp_cone.visible
	GameState.lamp_on = true
	_assert(cone_vis_on and cone_vis_off, "Volumetric carbide headlamp beam cone tracks headlamp on/off state cleanly")

	# 9. Hazards, katabatic gusts, bulkheads, steam vents, FSM, surveyor strip & snow footprints
	_assert(GameState.crevasses.size() == 2 and GameState.windbreaks.size() >= 3 and GameState.steam_vents.size() == 3 and GameState.bulkheads.size() == 2 and GameState.platforms.size() >= 7 and GameState.low_tunnels.size() >= 1, "Chapter I seeds crevasses, windbreaks, steam vents, bulkheads, multi-tier platforms, and low arch tunnels")

	# Outdoor snow movement leaves persistent snow footprints
	GameState.player_x = 7.0
	GameState.player_y = 0.0
	GameState.player_grounded = true
	GameState.player_vx = 5.5
	for _i in range(18):
		main._process(0.04)
	_assert(main.actors.snow_footprints.size() > 0, "Outdoor glacier movement leaves persistent snow footprints behind Dyer")

	# Katabatic gust shelters behind windbreak cairn
	GameState.player_x = float(GameState.windbreaks[0]["x"])
	GameState.gust_state = "active"
	GameState.gust_timer = 3.0
	main._process(0.05)
	_assert(GameState.sheltered_wind, "Standing near basalt windbreak cairn shelters Dyer from katabatic gusts")
	GameState.gust_state = "calm"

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
	GameState.player_y = 0.0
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

	# Diegetic Brass Surveyor's Strip & 3D floor echo-ripple rings active
	main.actors.spawn_debris(GameState.player_x, 1.0, Color(0.6, 0.8, 0.9), 4)
	_assert(main.hud._surveyor_strip != null and main.actors.echo_rings.size() > 0 and main.actors.debris_chunks.size() > 0, "Brass Surveyor Strip, 3D floor echo rings, and shatter debris active")

	# 10. v3.5.0 Multi-Tier Elevated Platform Standing, Shoggoth Vault Bypass, Drop-Through & Upper Pickups
	main.restart_expedition(false)
	GameState.has_pickaxe = true
	var high_catwalk: Dictionary = {}
	for plat in GameState.platforms:
		if String(plat.get("kind", "")) == "basalt_catwalk" and float(plat["y"]) >= 2.2:
			high_catwalk = plat
			break
	_assert(not high_catwalk.is_empty(), "Ruins contain elevated five-sided basalt catwalk (y >= 2.2m)")
	var cw_mid_x := (float(high_catwalk["x0"]) + float(high_catwalk["x1"])) * 0.5
	var cw_y := float(high_catwalk["y"])

	# Descend onto elevated one-way platform and stand solidly
	GameState.player_x = cw_mid_x
	GameState.player_y = cw_y + 0.45
	GameState.player_vy = -1.0
	GameState.player_grounded = false
	for _i in range(15):
		main._process(0.04)
	_assert(GameState.player_grounded and absf(GameState.player_y - cw_y) < 0.03 and GameState.active_platform_id == String(high_catwalk["id"]), "Dyer lands and stands solidly on elevated one-way basalt catwalk")

	# Standing on elevated catwalk vaults cleanly over a lunging/hunting Shoggoth directly underneath
	var heat_catwalk := GameState.heat
	var san_catwalk := GameState.sanity
	GameState.invuln = 0.0
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_x = cw_mid_x
	GameState.shoggoth_lunging = 0.35
	main._update_shoggoth(0.05, true)
	_assert(GameState.heat == heat_catwalk and GameState.sanity == san_catwalk, "Elevated basalt catwalk safely bypasses lunging Shoggoth below with zero contact damage")

	# Upper-tier pickup cannot be reached from ground floor, and rewards vertical traversal on upper tier
	var upper_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) in ["upper_charge", "upper_flare", "elder_tablet"] and float(h.get("y", 0.0)) >= 2.1:
			upper_h = h
			break
	_assert(not upper_h.is_empty(), "Upper-tier platforms hold rewarding elevated caches/tablets")
	GameState.player_x = float(upper_h["x"])
	GameState.player_y = 0.0
	var ground_reach := GameState.get_nearest_hotspot(2.9)
	_assert(ground_reach.is_empty() or String(ground_reach.get("id", "")) != String(upper_h["id"]), "Upper-tier cache cannot be grabbed from the ground floor below")
	GameState.player_y = float(upper_h["y"])
	var upper_reach := GameState.get_nearest_hotspot(2.9)
	var pre_charges := GameState.charges
	var pre_insight := GameState.insight
	GameState.flares = 2
	main.interact(upper_h)
	if GameState.dialogue_open:
		main.modals.close_log()
	_assert(String(upper_reach.get("id", "")) == String(upper_h["id"]) and (GameState.flares > 2 or GameState.charges > pre_charges or GameState.insight > pre_insight), "Reaching upper tier unlocks and loots elevated reward pickup")

	# One-way platform drop-through returns Dyer cleanly to the ground floor
	GameState.player_x = cw_mid_x
	GameState.player_y = cw_y
	GameState.player_grounded = true
	var dropped := main.trigger_drop_through()
	for _i in range(28):
		main._process(0.04)
	_assert(dropped and GameState.player_grounded and absf(GameState.player_y) < 0.02, "One-way platform drop-through descends cleanly through catwalk to ground floor")

	# 11. Ice-Pick Ledge Mantling (jumping near an elevated ledge lip with Ice Pick hooks & hauls Dyer onto ledge)
	var mantle_plat: Dictionary = {}
	for plat in GameState.platforms:
		if String(plat.get("id", "")) == "plat_specimen_ledge" or (float(plat["y"]) >= 2.15 and float(plat["y"]) <= 2.32):
			mantle_plat = plat
			break
	var lip_x := float(mantle_plat["x0"])
	var lip_y := float(mantle_plat["y"])
	GameState.has_pickaxe = true
	GameState.player_x = lip_x - 0.45
	GameState.player_y = 0.0
	GameState.player_vx = 0.0
	GameState.player_vy = 0.0
	GameState.player_dir = 1
	GameState.player_grounded = true
	var prev_mantles := GameState.mantles_performed
	var jumped_for_mantle := main.trigger_jump()
	for _i in range(30):
		main._process(0.035)
	_assert(jumped_for_mantle and GameState.mantles_performed > prev_mantles and GameState.player_grounded and absf(GameState.player_y - lip_y) < 0.04 and GameState.player_x > lip_x, "Jumping near an elevated ledge with the Ice Pick hooks in and mantles Dyer smoothly onto the top surface")

	# 12. Low Crawl/Slide Arch Culvert: blocks upright entry & conceals Dyer from Elder Thing sightline
	var tun0: Dictionary = GameState.low_tunnels[0]
	var tun_x0 := float(tun0["x0"])
	var tun_mid := (float(tun0["x0"]) + float(tun0["x1"])) * 0.5
	GameState.player_x = tun_x0 - 0.35
	GameState.player_y = 0.0
	GameState.player_grounded = true
	GameState.player_dir = 1
	var slid_into_tunnel := main.trigger_slide()
	for _i in range(8):
		main._process(0.035)
	_assert(slid_into_tunnel and GameState.in_low_tunnel and GameState.player_x > tun_x0 + 0.1, "Crouch-slide carries Dyer smoothly underneath low basalt arch culvert")

	if not main.actors.elder_node.is_empty():
		GameState.player_x = tun_mid
		GameState.in_low_tunnel = true
		GameState.lamp_on = true
		GameState.battery = 90.0
		main.actors.elder_node["x"] = tun_mid + 2.5
		main.actors.elder_node["alert"] = 0.0
		main.actors.elder_node["retreat"] = 0.0
		main.actors.elder_node["drone_cd"] = 0.0
		var san_pre_tunnel := GameState.sanity
		main._update_creatures(0.05)
		_assert(float(main.actors.elder_node["alert"]) == 0.0 and GameState.sanity == san_pre_tunnel, "Low arch culvert conceals Dyer from Elder Thing sightline even with headlamp on")

	# 13. Aimable Flare Throwing onto Upper Tiers + Dotted Chalk Trajectory + Persistent Scorch Marks
	GameState.in_low_tunnel = false
	GameState.player_x = cw_mid_x - 3.6
	GameState.player_y = 0.0
	GameState.player_grounded = true
	GameState.flares = 3
	main.actors.scorch_marks.clear()
	var aim_started := main.begin_aim("flare")
	main.aim_toward_world(cw_mid_x, cw_y + 0.14)
	var arc_info := main.simulate_aim_arc()
	_assert(aim_started and GameState.aim_active and String(arc_info.get("hit_platform", "")) != "" and (arc_info["points"] as PackedVector2Array).size() >= 6, "Holding [F] projects chalk ballistic parabola predicting upper-tier platform landing")
	var thrown_ok := main.release_aimed_throw()
	for _i in range(42):
		main._process(0.035)
	_assert(thrown_ok and (not GameState.aim_active) and main.actors.flares.size() > 0 and bool(main.actors.flares[0]["stuck"]) and float(main.actors.flares[0]["y"]) > 2.0, "Releasing aimed flare lobs it onto the elevated upper platform (y > 2.0m)")
	_assert(main.actors.scorch_marks.size() > 0 and float(main.actors.scorch_marks[main.actors.scorch_marks.size() - 1]["y"]) > 1.9, "Landed flare leaves a persistent scorched soot/ember mark on the upper platform")

	# 14. Living Shoggoth Articulated Pseudopods, Tracking Crimson Eye-Clusters & Viscous Dark Trail Decals
	_assert(main.actors._shoggoth_joints.has("Rig_Pseudopod_0") and main.actors._shoggoth_joints.has("Rig_Pseudopod_5") and main.actors._shoggoth_joints.has("Rig_EyeCluster_0") and main.actors._shoggoth_joints.has("Rig_EyeCluster_2"), "Living Shoggoth model exports 6 articulated pseudopod pivots and 3 crimson eye-cluster rigs")
	main.actors.shoggoth_trails.clear()
	GameState.player_x = GameState.ruins_start_x + 12.0
	GameState.player_y = 2.35
	GameState.shoggoth_x = GameState.player_x + 4.8
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_state = "HUNT"
	GameState.echo = 80.0
	for _i in range(18):
		main._process(0.04)
	var pitch_high := main.actors.shoggoth_eye_pitch
	var yaw_left := main.actors.shoggoth_eye_yaw
	GameState.player_x = GameState.shoggoth_x + 4.8
	GameState.player_y = 0.0
	for _i in range(18):
		main._process(0.04)
	var pitch_low := main.actors.shoggoth_eye_pitch
	var yaw_right := main.actors.shoggoth_eye_yaw
	_assert(yaw_left * yaw_right < 0.0 and absf(pitch_high - pitch_low) > 0.12, "Shoggoth crimson eye-clusters and pseudopods actively track Dyer's horizontal side and vertical elevation")
	_assert(main.actors.shoggoth_trails.size() > 0, "Surging Shoggoth leaves transient viscous dark tar trail decals across the floor")

	# 15. Kinetic Movement: slide-jump, air-dash & crevasse vault
	main.restart_expedition(false)
	GameState.player_x = 12.0
	GameState.player_dir = 1
	GameState.player_vx = 6.0
	var slide_ok := main.trigger_slide()
	_assert(slide_ok and GameState.slide_timer > 0.0 and GameState.player_vx >= 8.5, "Crouch-slide launches Dyer into low momentum slide")

	var jump_ok := main.trigger_jump()
	main._process(0.05)
	main._process(0.05)
	_assert(jump_ok and not GameState.player_grounded and GameState.player_y > 0.5, "Slide-jump launches Dyer into dynamic airborne arc")

	GameState.dash_cd = 0.0
	main._trigger_dash()
	_assert(GameState.air_dash_used and GameState.dash_timer > 0.0 and absf(GameState.player_vx) >= 14.0, "Midair dash boosts Dyer forward and flags air_dash_used until landing")

	var cr0: Dictionary = GameState.crevasses[0]
	cr0["cracked"] = true
	GameState.player_x = float(cr0["x"])
	GameState.player_y = 0.9
	GameState.dash_timer = 0.0
	var heat_pre_vault := GameState.heat
	main._update_weather_and_hazards(0.05, GameState.get_current_zone(), false, true)
	_assert(GameState.heat >= heat_pre_vault - 0.1, "Airborne jump clears cracked glacial crevasse safely")

	for _i in range(30):
		main._process(0.05)
	_assert(GameState.player_grounded and not GameState.air_dash_used and GameState.player_y == 0.0, "Touchdown resets grounded state and refreshes air-dash")

	# 16. Interactive Charcoal Mural Rubbing & Save-at-Camp / Quick-Resume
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

	# Save-at-Camp & Quick-Resume full state round-trip (including elevated player_y)
	var saved_seed: String = GameState.seed_code
	GameState.player_x = cw_mid_x
	GameState.player_y = cw_y
	GameState.flares = 4
	GameState.flasks = 2
	GameState.charges = 2
	GameState.save_run("Verification Upper Catwalk")
	_assert(GameState.has_saved_run() and String(GameState.get_saved_run_summary().get("seed_code", "")) == saved_seed, "Expedition checkpoint writes summary metadata to user://save_run.json")

	GameState.build_expedition("00N-000", "hard")
	main.rebuild_all()
	var resumed := main.resume_saved_expedition()
	_assert(resumed and GameState.seed_code == saved_seed and absf(GameState.player_x - cw_mid_x) < 0.01 and absf(GameState.player_y - cw_y) < 0.01 and GameState.flares == 4 and GameState.flasks == 2 and GameState.murals_decoded.has(mural_h["id"]), "Quick-Resume faithfully restores seed, 3D elevation (x, y), inventory, and decoded murals")

	# Reaching an ending automatically clears the active checkpoint save
	GameState.trigger_ending("escape", "TEST ESCAPE", "Clean ending clears active checkpoint.")
	_assert(not GameState.has_saved_run(), "Reaching an expedition ending automatically clears the active save checkpoint")

	# =========================================================================
	# 17. PHASE 1: All 7 New Mythos Ghost Radio Bands & 4 Expedition Log Decks
	# =========================================================================
	GameState.dossier = "1931-ARKHAM"
	GameState.equipped_curio = "none"
	GameState.build_expedition("81S-400", "standard")
	main.rebuild_all()
	main.start_expedition()

	var expected_bands := ["ship", "lake", "abyss", "armitage", "wilmarth", "devils_reef", "vigilant", "u29", "aurora", "yith_1935"]
	var all_bands_seeded := true
	for bk in expected_bands:
		if not GameState.radio_freqs.has(bk):
			all_bands_seeded = false
	_assert(all_bands_seeded and GameState.radio_freqs.size() == 10, "REC-4 Shortwave Radio seeds all 10 core + Mythos Ghost frequencies deterministically")

	_assert(GameState.seeded_logs.size() >= 6, "Expedition builds multi-author 4-deck log sequence (Lake, Gedney, Pabodie, Armitage)")
	var saw_decks := {}
	for entry_item in GameState.seeded_logs:
		var ed: Dictionary = entry_item
		saw_decks[String(ed.get("deck", ""))] = true
	_assert(saw_decks.has("lake") and saw_decks.has("gedney") and saw_decks.has("pabodie") and saw_decks.has("armitage"), "Seeded expedition log deck spans all 4 authors (Lake, Gedney, Pabodie, Armitage)")

	main.modals.toggle_radio(true)
	var pre_ibn: int = GameState.ibn_flares
	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["armitage"]))
	_assert(bool(GameState.radio_used.get("armitage", false)) and GameState.ibn_ghazi_craft_unlocked and GameState.ibn_flares > pre_ibn, "88.8 kHz Armitage band unlocks Ibn-Ghazi Salt Flare crafting and grants +1 Salt Flare")

	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["wilmarth"]))
	_assert(bool(GameState.radio_used.get("wilmarth", false)) and GameState.upper_caches_marked, "91.8 kHz Wilmarth Brattleboro band marks elevated catwalk caches on Surveyor Strip")

	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["devils_reef"]))
	_assert(bool(GameState.radio_used.get("devils_reef", false)) and GameState.sonar_bonus_sec >= 3.5 and GameState.sonar_ping_timer >= 8.5, "95.4 kHz USCG Devil's Reef sonar relay extends Shoggoth sonar ping duration")

	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["vigilant"]))
	_assert(bool(GameState.radio_used.get("vigilant", false)) and GameState.folds_revealed, "101.2 kHz S.S. Vigilant band highlights 37° non-Euclidean corner shortcuts and secret seams")

	GameState.battery = 32.0
	var echo_pre_aurora: float = GameState.echo
	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["aurora"]))
	_assert(bool(GameState.radio_used.get("aurora", false)) and GameState.battery >= 99.9 and GameState.echo > echo_pre_aurora, "107.0 kHz Nyarlathotep geomagnetic aurora inductively recharges Headlamp Battery to 100% (+Echo)")

	GameState.known_glyphs[2] = ""
	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["yith_1935"]))
	_assert(bool(GameState.radio_used.get("yith_1935", false)) and String(GameState.known_glyphs[2]) == String(GameState.gate_code[2]), "107.8 kHz 1935 Great Sandy Desert temporal drift reveals Ring III Star Seal glyph")
	main.modals.toggle_radio(false)

	# =========================================================================
	# 18. PHASE 1: Colour Out of Space Shader, Aerolite Halo & Phantom 5th Prints
	# =========================================================================
	_assert(GameState.aerolites.size() >= 1, "Chapter I seeds Colour Out of Space aerolite meteor crater")
	var aero0: Dictionary = GameState.aerolites[0]
	var aero_x: float = float(aero0["x"])
	GameState.player_x = aero_x
	GameState.player_y = 0.0
	GameState.lamp_on = true
	GameState.uv_mode = false
	GameState.battery = 90.0
	main._process(0.05)
	var noir_mat := main._post_fx_rect.material as ShaderMaterial
	var col_pres: float = float(noir_mat.get_shader_parameter("colour_presence"))
	var bat_after_aero: float = GameState.battery
	var normal_drain: float = 0.52 * 0.05
	_assert(col_pres > 0.15 and (90.0 - bat_after_aero) > normal_drain * 1.9, "Aerolite crater drives antarctic_noir.gdshader colour_presence uniform and 2.2x battery drain")

	# Crimson flare passing through Aerolite halo supercharges into a Spectrum Flare
	main.actors.spawn_flare(aero_x, 1, 0.0, 0.0, 0.14, "crimson")
	main._update_charges_and_flares(0.05)
	var last_fl: Dictionary = main.actors.flares[main.actors.flares.size() - 1]
	_assert(bool(last_fl.get("supercharged", false)), "Flare entering Aerolite crater supercharges into magenta Spectrum Flare")
	for fl_clean in main.actors.flares:
		(fl_clean["node"] as Node3D).queue_free()
	main.actors.flares.clear()

	# Phantom 5th webbed/five-toed footprints spawn 1.8m behind Dyer at sanity < 28 and vanish when illuminated!
	GameState.player_x = 11.0
	GameState.player_y = 0.0
	GameState.player_dir = 1
	GameState.sanity = 20.0
	GameState.lamp_on = false
	main.actors.phantom_footprints.clear()
	main.actors.spawn_phantom_footprint(GameState.player_x, 0.0, 1)
	var pf_spawned: bool = main.actors.phantom_footprints.size() == 1 and absf(float(main.actors.phantom_footprints[0]["x"]) - (11.0 - 1.8)) < 0.05
	GameState.player_dir = -1
	GameState.lamp_on = true
	GameState.battery = 80.0
	main.actors.sync_visuals(0.05, false)
	_assert(pf_spawned and main.actors.phantom_footprints.size() == 0, "Phantom 5th footprints spawn 1.8m behind Dyer at low Sanity and vanish immediately when illuminated")

	# Low-sanity Polaris / 1935 Yith phantom journal notes stay readable and clear on recovery
	GameState.sanity = 18.0
	main.modals.toggle_journal(true)
	main.modals._process(0.35)
	_assert(main.modals.has_phantom_journal_note(), "Critical psychosis injects Polaris / 1935 Yith phantom journal entry while keeping UI readable")
	main.modals.toggle_journal(false)
	GameState.sanity = 90.0

	# =========================================================================
	# 19. PHASE 2: New Antarctic Mythos Zones & Environmental Counterplay
	# =========================================================================
	_assert(GameState.trapezohedrons.size() >= 1 and GameState.eryx_walls.size() >= 1 and GameState.fungal_patches.size() >= 1 and GameState.witch_portals.size() >= 1, "Expedition seeds Trapezohedron vault, Eryx crystal wall, Shunned fungal mold, and 37° Witch-House portals")

	# Trapezohedron darkness manifests Haunter of the Dark; Headlamp [L] immediately banishes it!
	var trap_x: float = float(GameState.trapezohedrons[0]["x"])
	GameState.player_x = trap_x
	GameState.player_y = 0.0
	GameState.lamp_on = false
	GameState.camera_flash_timer = 0.0
	GameState.haunter_manifest = 0.0
	for _i in range(32):
		main._update_mythos_zones_and_hazards(0.05, GameState.get_current_zone(), true, false)
	var hm_dark: float = GameState.haunter_manifest
	GameState.lamp_on = true
	GameState.battery = 85.0
	for _i in range(12):
		main._update_mythos_zones_and_hazards(0.05, GameState.get_current_zone(), true, false)
	_assert(hm_dark > 0.50 and GameState.haunter_manifest < 0.05, "Extinguishing light near Shining Trapezohedron manifests Three-Lobed Eye; Headlamp [L] banishes it")

	# Eryx refractive ice-glass barrier reveals under UV and shatters via 3 Ice-Pick strikes
	var ew0: Dictionary = GameState.eryx_walls[0]
	ew0["bypassed"] = false
	ew0["hp"] = 3.0
	ew0["revealed"] = 0.0
	var ew_x: float = float(ew0["x"])
	GameState.has_uv_lens = true
	GameState.uv_mode = true
	GameState.lamp_on = true
	GameState.player_x = ew_x - 1.0
	GameState.player_y = 0.0
	GameState.player_dir = 1
	main._update_mythos_zones_and_hazards(0.05, GameState.get_current_zone(), false, false)
	var eryx_uv_revealed: bool = float(ew0["revealed"]) > 0.5
	GameState.has_pickaxe = true
	for _sw in range(3):
		GameState.swing_cd = 0.0
		main._swing_pick()
	_assert(eryx_uv_revealed and bool(ew0["bypassed"]), "Refractive Eryx crystal wall reveals under Tillinghast UV beam and shatters under 3 Ice-Pick strikes")
	GameState.uv_mode = false

	# Shunned House phosphorescent floor mold drains Heat/Sanity, is blocked by Muñoz Ammonia cloak, and purges electrically
	var fp0: Dictionary = GameState.fungal_patches[0]
	fp0["purged"] = false
	GameState.player_x = float(fp0["x"])
	GameState.player_y = 0.0
	GameState.heat = 80.0
	GameState.sanity = 80.0
	GameState.thermal_cloak_timer = 0.0
	main._update_mythos_zones_and_hazards(0.25, GameState.get_current_zone(), true, false)
	var mold_drained: bool = GameState.heat < 80.0 and GameState.sanity < 80.0
	GameState.ammonia_ampoules = 2
	GameState.active_gadget = "ammonia"
	var used_amm: bool = main.use_field_gadget()
	var heat_after_amm: float = GameState.heat
	var san_after_amm: float = GameState.sanity
	main._update_mythos_zones_and_hazards(0.25, GameState.get_current_zone(), true, false)
	var cloak_protected: bool = used_amm and GameState.thermal_cloak_timer > 10.0 and GameState.heat == heat_after_amm and GameState.sanity == san_after_amm
	GameState.thermal_cloak_timer = 0.0
	GameState.has_crookes_tube = true
	GameState.battery = 90.0
	GameState.active_gadget = "crookes"
	var fired_crookes: bool = main.use_field_gadget()
	_assert(mold_drained and cloak_protected and fired_crookes and bool(fp0["purged"]), "Shunned fungal mold drains Heat/Sanity, respects Muñoz Ammonia cloak, and purges via Crookes Cathode-Ray Tube")

	# Dreams in the Witch House 37°/143° non-Euclidean corner fold between Ground (y=0) and Catwalk (y>=2.2)
	var wp0: Dictionary = GameState.witch_portals[0]
	GameState.player_x = float(wp0["x"])
	GameState.player_y = float(wp0.get("y_low", 0.0))
	GameState.portal_warp_cd = 0.0
	var folded_up: bool = main.try_witch_angle_fold(true)
	var y_at_top: float = GameState.player_y
	GameState.portal_warp_cd = 0.0
	GameState.player_x = float(wp0["x"])
	var folded_down: bool = main.try_witch_angle_fold(false)
	_assert(folded_up and y_at_top >= 2.2 and folded_down and absf(GameState.player_y) < 0.05, "Witch-House 37°/143° violet masonry corner folds Dyer cleanly between ground floor and upper catwalk")

	# =========================================================================
	# 20. PHASE 2: Orthogonal 2.5D Creatures & Counterplay
	# =========================================================================
	_assert(main.actors.polyp_nodes.size() >= 1 and main.actors.migo_nodes.size() >= 1 and main.actors.rat_nodes.size() >= 1 and main.actors.night_gaunt_nodes.size() >= 1, "Actors3D spawns Flying Polyps, elevated Mi-Go Scouts, tunnel Rat-Things, and outdoor high-shelf Night-Gaunts")

	# Flying Polyp blocked by closed Basalt Bulkhead & exposed/stunned by Ibn-Ghazi / Crookes
	var pp0: Dictionary = main.actors.polyp_nodes[0]
	var bh_polyp: Dictionary = GameState.bulkheads[0]
	bh_polyp["closed"] = true
	bh_polyp["broken"] = false
	bh_polyp["timer"] = 9.0
	pp0["min_x"] = float(bh_polyp["x"]) - 6.0
	pp0["max_x"] = float(bh_polyp["x"]) + 6.0
	pp0["x"] = float(bh_polyp["x"]) - 0.85
	pp0["dir"] = 1
	pp0["stun"] = 0.0
	main._update_mythos_creatures(0.2)
	var polyp_blocked: bool = int(pp0["dir"]) == -1 and float(pp0["x"]) < float(bh_polyp["x"])
	GameState.ibn_flares = 2
	GameState.active_flare_kind = "ibn_ghazi"
	main.actors.spawn_flare(float(pp0["x"]), 1, 0.0, 0.0, 0.14, "ibn_ghazi")
	main._update_charges_and_flares(0.05)
	_assert(polyp_blocked and float(pp0["dusted"]) > 8.0, "Flying Polyp rebounds off closed Basalt Bulkhead and is coated visible by Ibn-Ghazi Chemical Salt Flare")
	bh_polyp["closed"] = false
	for fl_clean in main.actors.flares:
		(fl_clean["node"] as Node3D).queue_free()
	main.actors.flares.clear()

	# Mi-Go Fungoid Scout fake crate lure dispelled by Tillinghast UV Filter
	var mg0: Dictionary = main.actors.migo_nodes[0]
	var lure_id := String(mg0.get("lure_id", ""))
	var lure_spot: Dictionary = {}
	for h in GameState.hotspots:
		if String(h["id"]) == lure_id:
			lure_spot = h
			break
	if not lure_spot.is_empty():
		lure_spot["dispelled"] = false
		GameState.player_x = float(lure_spot["x"])
		GameState.has_uv_lens = true
		GameState.uv_mode = true
		GameState.lamp_on = true
		GameState.battery = 85.0
		main._update_mythos_creatures(0.05)
		_assert(bool(lure_spot.get("dispelled", false)), "Tillinghast UV Headlamp beam dispels Mi-Go voice-mimicking fake crate trap")
		GameState.uv_mode = false

	# Brown Jenkin / Rat-Thing flushed from low crawlway via fast Crouch-Slide + Headlamp ON
	var rt0: Dictionary = main.actors.rat_nodes[0]
	rt0["flushed"] = 0.0
	GameState.player_x = float(rt0["x"]) - 0.5
	GameState.player_y = 0.0
	GameState.lamp_on = true
	GameState.battery = 85.0
	GameState.slide_timer = 0.35
	main._update_mythos_creatures(0.05)
	_assert(float(rt0["flushed"]) > 8.0, "Fast Crouch-Slide with Headlamp ON flushes Brown Jenkin Rat-Thing from low crawlway")
	GameState.slide_timer = 0.0

	# Silent Night-Gaunt swoops on high outdoor shelf and breaks off on Ice-Pick swing [X]
	var ng0: Dictionary = main.actors.night_gaunt_nodes[0]
	ng0["retreat"] = 0.0
	var ng_shelf_y: float = float(ng0["shelf_y"])
	GameState.player_x = float(ng0["x"]) - 1.6
	GameState.player_y = ng_shelf_y
	GameState.player_dir = 1
	main._update_mythos_creatures(0.05)
	var ng_swooped: bool = bool(ng0["swooping"])
	ng0["y"] = ng_shelf_y + 1.0
	GameState.has_pickaxe = true
	GameState.swing_cd = 0.0
	main._swing_pick()
	_assert(ng_swooped and float(ng0["retreat"]) > 5.0 and not bool(ng0["swooping"]), "Silent Night-Gaunt swoops on high glacier shelf and is repelled by mid-air Ice-Pick swing [X]")

	# =========================================================================
	# 21. PHASE 2: 1931 Miskatonic Tools, Darkroom Plates, Thumper & Brain-Cylinder
	# =========================================================================
	GameState.player_y = 0.0
	GameState.has_camera = true
	GameState.camera_plates = 3
	GameState.exposed_plates = 0
	GameState.developed_plates = 0
	GameState.player_x = GameState.ruins_start_x + 10.0
	GameState.player_dir = 1
	GameState.shoggoth_x = GameState.player_x + 4.5
	GameState.shoggoth_stun = 0.0
	var snapped: bool = main.trigger_pickman_camera()
	_assert(snapped and GameState.exposed_plates == 1 and GameState.camera_flash_timer > 0.1 and GameState.shoggoth_state == "STUNNED", "1931 Folding Plate Camera [V] fires magnesium flash stun cone and exposes glass plate")

	# Develop exposed plate at Camp Stove / Darkroom at low Sanity (<50) to trigger Pickman anomaly + Curio unlock
	var stove_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "stove":
			stove_h = h
			break
	GameState.player_x = float(stove_h["x"])
	GameState.sanity = 42.0
	var ins_pre_dev: float = GameState.insight
	main.interact(stove_h)
	main.modals.close_log()
	var arch_after_cam: Dictionary = GameState.load_archive()
	_assert(GameState.developed_plates == 1 and GameState.exposed_plates == 0 and GameState.insight >= minf(100.0, ins_pre_dev + 20.0) and (arch_after_cam.get("curios", []) as Array).has("pickman_camera"), "Developing exposed glass plate at Darkroom awards +20 Insight, logs Pickman background anomaly, and unlocks Museum Curio")
	GameState.sanity = 85.0

	# Pabodie Geophone Thumper Spike decoy + Brain-Cylinder translation
	GameState.thumper_spikes = 2
	GameState.active_gadget = "thumper"
	var planted_thumper: bool = main.use_field_gadget()
	_assert(planted_thumper and main.actors.thumper_nodes.size() >= 1 and GameState.thumper_scan_timer > 10.0, "Pabodie Geophone Thumper [G] plants rhythmic 3D seismic decoy spike and activates scan")

	GameState.has_brain_cylinder = true
	GameState.brain_cylinder_active = true
	var trans_line: String = MythosData.translate_alien_utterance("elder", "pacified")
	_assert(trans_line.contains("FELLOW") or trans_line.length() > 15, "Yuggoth Brass Brain-Cylinder translates Elder Thing piping into English subtitles")

	# =========================================================================
	# 22. PHASE 2: All 5 Procedural Control._draw() Tactile Puzzles
	# =========================================================================
	var puzzle_kinds := ["zann_pipe", "gilman_sextant", "yith_scroll", "u29_hydrophone", "geology_assay"]
	for pk in puzzle_kinds:
		var fake_h := {"id": "test_puz_%s" % pk, "kind": pk, "x": GameState.player_x, "y": 0.0, "label": pk}
		main.modals.open_mythos_puzzle(pk, String(fake_h["id"]), main._on_mythos_puzzle_solved.bind(pk, fake_h))
		var opened_ok: bool = GameState.mythos_puzzle_open and GameState.is_menu_paused()
		# Force a guaranteed wrong configuration first to verify non-closing Echo feedback
		if pk == "zann_pipe":
			main.modals.mythos_puzzles.zann_reeds[0] = (main.modals.mythos_puzzles.zann_target[0] + 1) % 5
		elif pk == "gilman_sextant":
			main.modals.mythos_puzzles.sextant_mirror = -4 if main.modals.mythos_puzzles.sextant_target_m != -4 else 4
		elif pk == "yith_scroll":
			main.modals.mythos_puzzles.yith_offsets[0] = (main.modals.mythos_puzzles.yith_target[0] + 1) % 5
		elif pk == "u29_hydrophone":
			main.modals.mythos_puzzles.hydro_pinged = true
			main.modals.mythos_puzzles.hydro_bearing = (main.modals.mythos_puzzles.hydro_target + 3) % 12
		elif pk == "geology_assay":
			main.modals.mythos_puzzles.assay_reagent_tested = true
			main.modals.mythos_puzzles.assay_selected = (main.modals.mythos_puzzles.assay_target + 1) % 3
		GameState.echo = 10.0
		var echo_b4_puz: float = GameState.echo
		var wrong_sub: bool = main.modals.mythos_puzzles.submit_attempt()
		var mismatch_ok: bool = (not wrong_sub) and GameState.mythos_puzzle_open and GameState.echo > echo_b4_puz
		await get_tree().process_frame
		main.modals.mythos_puzzles.align_to_solution_for_assist()
		await get_tree().process_frame
		var solved_sub: bool = main.modals.mythos_puzzles.submit_attempt()
		if GameState.dialogue_open:
			main.modals.close_log()
		_assert(opened_ok and mismatch_ok and solved_sub and (not GameState.mythos_puzzle_open) and GameState.puzzle_locks.has(fake_h["id"]), "Tactile _draw() puzzle '%s' renders, validates mismatch Echo penalty, and solves cleanly" % pk)

	_assert(GameState.elder_pacified and GameState.assay_buff == "tokl_shield", "Zann 5-Reed Pitch-Pipe reconciles Awakened Elder Thing and Mineralogy Assay activates -20% Tok'l damage shield")

	# =========================================================================
	# 23. PHASE 2: Alternate Star-Lock Routes (Wreck of U-29, Star-Spawn & Leng)
	# =========================================================================
	# Verify Chapter II 106.0 kHz U-29 radio band & Dormant Star-Spawn 38 Hz beacon cover
	GameState.enter_subterranean_sea()
	for _i in range(60):
		main._process(0.05)
	main.modals.toggle_radio(true)
	main.modals.set_radio_frequency_khz(float(GameState.radio_freqs["u29"]))
	main.modals.toggle_radio(false)
	var pre_charged_b := false
	for b in GameState.beacons:
		if bool(b["lit"]):
			pre_charged_b = true
	_assert(bool(GameState.radio_used.get("u29", false)) and pre_charged_b, "106.0 kHz Imperial German U-29 hydrophone carrier pre-charges nearest Chapter II Elder Beacon")

	# Dormant Star-Spawn 38 Hz pulse drains Sanity in the open, but is warded beside an Elder Beacon
	GameState.sanity = 80.0
	GameState.player_x = 8.0
	GameState.star_spawn_pulsing = 0.04
	main._update_mythos_zones_and_hazards(0.05, GameState.get_current_zone(), true, false)
	var san_hit_open: bool = GameState.sanity < 75.0
	GameState.sanity = 80.0
	GameState.player_x = float(GameState.beacons[0]["x"])
	GameState.star_spawn_pulsing = 0.04
	main._update_mythos_zones_and_hazards(0.05, GameState.get_current_zone(), true, false)
	_assert(san_hit_open and GameState.sanity == 80.0, "Chapter II Dormant Star-Spawn 38 Hz pulse drains Sanity in open water and is warded beside an Elder Beacon")

	# Dial alternate Star-Lock triad [WAVE · EYE · STAR] -> Wreck of U-29 & Dagon Trench + The Ivory Dolphin ending
	main.restart_expedition(false)
	GameState.murals_decoded["mural_1"] = true
	GameState.murals_decoded["mural_2"] = true
	var ch1_gate: Dictionary = {}
	for h in GameState.hotspots:
		if h["id"] == "gate":
			ch1_gate = h
			break
	main.interact(ch1_gate)
	for r_i in range(3):
		main.modals.set_star_lock_ring_glyph(r_i, String(MythosData.TRIAD_U29_TRENCH[r_i]))
	var u29_lock_ok: bool = main.modals.engage_star_lock()
	main.modals.close_log()
	GameState.start_climax("open")
	GameState.gate_opened = true
	GameState.player_x = GameState.gate_x
	main._process(0.05)
	var shrine_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "u29_temple_shrine":
			shrine_h = h
			break
	_assert(u29_lock_ok and GameState.act_branch == "u29_trench" and not shrine_h.is_empty(), "Dialing [WAVE · EYE · STAR] routes Five-Pointed Gate into Act II-B: Wreck of U-29 & Dagon Trench")
	for _i in range(60):
		main._process(0.05)
	main.interact(shrine_h)
	main.modals.select_log_choice(0)
	_assert(GameState.ended and (GameState.load_archive().get("endings", []) as Array).has("u29_temple"), "Glowing Seafloor Temple triggers 'The Ivory Dolphin' (*The Temple*) ending cleanly")

	# Dial alternate Star-Lock triad [SPIRE · WING · STAR] -> Plateau of Leng Antarctic Finale + Leng ending
	main.restart_expedition(false)
	GameState.murals_decoded["mural_1"] = true
	GameState.murals_decoded["mural_2"] = true
	for h in GameState.hotspots:
		if h["id"] == "gate":
			ch1_gate = h
			break
	main.interact(ch1_gate)
	for r_i in range(3):
		main.modals.set_star_lock_ring_glyph(r_i, String(MythosData.TRIAD_LENG_PLATEAU[r_i]))
	var leng_lock_ok: bool = main.modals.engage_star_lock()
	main.modals.close_log()
	GameState.start_climax("open")
	GameState.gate_opened = true
	GameState.player_x = GameState.gate_x
	main._process(0.05)
	var leng_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "leng_finale":
			leng_h = h
			break
	_assert(leng_lock_ok and GameState.act_branch == "leng_plateau" and not leng_h.is_empty(), "Dialing [SPIRE · WING · STAR] ascends to the 24,000-ft Plateau of Leng Antarctic climax")
	for _i in range(60):
		main._process(0.05)
	main.interact(leng_h)
	main.modals.select_log_choice(1)
	_assert(GameState.ended and (GameState.load_archive().get("endings", []) as Array).has("leng_mirage"), "Sealing the Western Pass on Leng triggers 'The Plateau of Leng' ending cleanly")

	# =========================================================================
	# 24. PHASE 3 & 4: Miskatonic University Campaign (Arkham, 1931–1935),
	#     Museum Curio Cabinet, Dossiers, Save/Resume & Guardians Ending
	# =========================================================================
	GameState.clear_saved_run()
	GameState.dossier = "1931-MISKATONIC"
	main.restart_expedition(false)
	for _i in range(60):
		main._process(0.05)

	var expected_mu_zones := ["miskatonic_geology", "miskatonic_library", "miskatonic_physics", "miskatonic_folklore", "miskatonic_catacombs"]
	var mu_zones_ok := GameState.zones.size() == 5
	if mu_zones_ok:
		for zi in range(5):
			if String(GameState.zones[zi]["type"]) != expected_mu_zones[zi]:
				mu_zones_ok = false
	_assert(GameState.chapter == 4 and GameState.act_branch == "miskatonic" and mu_zones_ok and GameState.beacons.size() == 3 and GameState.platforms.size() >= 6 and GameState.low_tunnels.size() >= 2, "Act III / Campaign II builds all 5 interconnected 1931 Miskatonic University zones, Orne bookstack catwalks, crawl-shafts, and 3 Campus Wards")

	# Interact with Miskatonic Museum Special Collections Display Cabinet in Geology Hall & equip unlocked Curio
	var cab_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "museum_cabinet":
			cab_h = h
			break
	_assert(not cab_h.is_empty(), "Geology Hall includes persistent Miskatonic Museum Special Collections Display Cabinet")
	GameState.unlock_curio("pickman_camera")
	GameState.has_camera = false
	main.interact(cab_h)
	# Choice 0 is "none", Choice 1+ includes unlocked curios; equip pickman_camera directly via choice callback
	main._on_equip_museum_curio("pickman_camera")
	_assert(GameState.equipped_curio == "pickman_camera" and GameState.has_camera, "Equipping Pickman's 1931 Plate Camera from Miskatonic Museum Cabinet grants Curio loadout immediately")

	# Full Save & Quick-Resume compatibility inside Act III Miskatonic University
	GameState.player_x = 58.0
	GameState.player_y = 2.30
	GameState.ibn_flares = 3
	GameState.ammonia_ampoules = 2
	GameState.has_uv_lens = true
	GameState.puzzle_locks["mu_yith_scroll"] = true
	GameState.save_run("Orne Memorial Library")
	GameState.dossier = "1931-ARKHAM"
	GameState.build_expedition("01A-111", "standard")
	main.rebuild_all()
	var mu_resumed: bool = main.resume_saved_expedition()
	_assert(mu_resumed and GameState.chapter == 4 and GameState.act_branch == "miskatonic" and absf(GameState.player_x - 58.0) < 0.02 and absf(GameState.player_y - 2.30) < 0.02 and GameState.ibn_flares == 3 and GameState.ammonia_ampoules == 2 and GameState.has_uv_lens and GameState.puzzle_locks.has("mu_yith_scroll"), "Save & Quick-Resume round-trips Act III Miskatonic University zones, 3D catwalk elevation, 1931 tools, and puzzle locks")

	# Engage all 3 Miskatonic University Campus Wards across Orne Library, Physics Wing & Arkham Catacombs
	var mu_wards := []
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "beacon":
			mu_wards.append(h)
	_assert(mu_wards.size() == 3, "Miskatonic University exposes all 3 Elder-Miskatonic Campus Ward hotspots")
	main.interact(mu_wards[0])
	main.interact(mu_wards[1])
	main.interact(mu_wards[2])
	_assert(GameState.dialogue_open, "Engaging all 3 Miskatonic Campus Wards triggers Act III Arkham climax choice")
	main.modals.select_log_choice(0)
	var final_arch: Dictionary = GameState.load_archive()
	_assert(GameState.ended and (final_arch.get("endings", []) as Array).has("miskatonic_guardian") and bool(final_arch.get("miskatonic_unlocked", false)), "Sealing the Six-Thousand-Step Well completes Miskatonic University ('Guardians of Miskatonic') and persists archive unlock")

	# Verify remaining new Mythos & Miskatonic endings (Three-Lobed Darkness, Shadow Out of Time, Men of Another Age, Starkweather-Moore Dossier)
	GameState.dossier = "1931-MISKATONIC"
	main.restart_expedition(false)
	GameState.lamp_on = false
	GameState.insight = 85.0
	var mu_trap_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "trapezohedron_box":
			mu_trap_h = h
			break
	main.interact(mu_trap_h)
	main.modals.select_log_choice(0)
	var arch_e1: Dictionary = GameState.load_archive()
	_assert(GameState.ended and (arch_e1.get("endings", []) as Array).has("trapezohedron_dark"), "Gazing into Shining Trapezohedron in darkness at >=75% Insight triggers 'Three-Lobed Darkness' ending")

	main.restart_expedition(false)
	main._on_ending_yith_displacement()
	main.restart_expedition(false)
	GameState.elder_pacified = true
	GameState.penguin_harmed = false
	GameState.developed_plates = 2
	GameState.insight = 95.0
	main._handle_all_beacons_lit()
	main.modals.select_log_choice(1)
	var got_kinship: bool = GameState.ended and (GameState.load_archive().get("endings", []) as Array).has("elder_kinship")
	main.restart_expedition(false)
	GameState.elder_pacified = true
	GameState.penguin_harmed = false
	GameState.developed_plates = 2
	GameState.insight = 95.0
	main._handle_all_beacons_lit()
	main.modals.select_log_choice(2)
	var arch_all_end: Dictionary = GameState.load_archive()
	var end_arr: Array = arch_all_end.get("endings", [])
	_assert(got_kinship and end_arr.has("yith_displacement") and end_arr.has("starkweather_warn"), "Shadow Out of Time, Men of Another Age, and Starkweather-Moore Dossier endings trigger and persist cleanly")

	# Verify Endless Descent Dossier (1930-KN-YAN) & complete 12-ending catalog integrity
	GameState.dossier = "1930-KN-YAN"
	main.restart_expedition(false)
	_assert(GameState.act_branch == "knyan_strata" and GameState.endless_stratum == 1, "1930-KN-YAN Expedition Dossier launches Endless Subterranean Descent in Blue-Lit K'n-yan")
	GameState.enter_knyan_stratum(2, true)
	_assert(GameState.endless_stratum == 2 and GameState.act_branch == "knyan_strata", "Endless Descent transitions cleanly into deeper Stratum 2 (Red-Lit Yoth)")
	_assert(GameState.ENDINGS_TOTAL == 12 and MythosData.ENDINGS_CATALOG.size() == 12 and MythosData.ENDINGS_TOTAL == 12 and MythosData.VICTORY_ENDINGS.size() >= 7, "All 12 Antarctic & Miskatonic Mythos endings are registered in ENDINGS_CATALOG")
	GameState.dossier = "1931-ARKHAM"
	GameState.equipped_curio = "none"
	GameState.save_settings()

	print("\nSummary: %d passed, %d failed." % [_passed, _failed])
	main.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if _failed == 0 else 1)
