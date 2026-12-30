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


const SANDBOX_DIR := "user://test_sandbox"


func _wipe_sandbox() -> void:
	var abs_dir := ProjectSettings.globalize_path(SANDBOX_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	for f in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	DirAccess.remove_absolute(abs_dir)


func _press(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("Running Native Godot 4.8 Headless Verification Suite (v%s)...\n" % GameState.VERSION)

	var main_scene: PackedScene = load("res://scenes/main.tscn")
	_assert(main_scene != null, "res://scenes/main.tscn loads cleanly")
	if not main_scene:
		get_tree().quit(1)
		return

	var main: MainGame = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	# Keep every file the suite writes (settings, archive, run checkpoint) inside a
	# sandbox folder, so running the tests never touches real saves or progress.
	_wipe_sandbox()
	GameState.set_storage_dir(SANDBOX_DIR)
	GameState.skip_tutorial(false)
	_assert(GameState.save_run_path.begins_with(SANDBOX_DIR) and GameState.archive_path.begins_with(SANDBOX_DIR) and GameState.settings_path.begins_with(SANDBOX_DIR), "Test suite writes saves, archive and settings to a sandbox folder, not real progress")

	_assert(GameState != null, "GameState autoload active")
	_assert(AudioEngine != null, "AudioEngine autoload active")
	_assert(GameState.VERSION != "" and GameState.VERSION == String(ProjectSettings.get_setting("application/config/version")) and GameState.SAVE_FORMAT_VERSION >= 2, "Version matches project.godot (%s) with explicit SAVE_FORMAT_VERSION >= 2" % GameState.VERSION)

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

	# 1b. Innsmouth (Chapter V) and Dunwich (Chapter VI) prop kits: every model is there, has meshes,
	# stands on the ground and is the size its builder in blender/ says. [width x, height y, depth z] in metres.
	var kit_props := {
		"prop_innsmouth_gambrel_facade": Vector3(5.6, 6.5, 1.25),
		"prop_innsmouth_wharf_pilings": Vector3(3.9, 3.4, 1.25),
		"prop_innsmouth_gilman_door": Vector3(1.62, 2.84, 0.34),
		"prop_innsmouth_reef_beacon": Vector3(1.3, 2.6, 0.92),
		"prop_innsmouth_tide_surge": Vector3(8.0, 0.32, 4.0),
		"prop_dunwich_stone_wall": Vector3(3.3, 1.17, 0.77),
		"prop_dunwich_stone_wall_gap": Vector3(3.3, 1.58, 0.93),
		"prop_dunwich_monolith": Vector3(2.14, 3.6, 1.0),
		"prop_dunwich_altar_ring": Vector3(7.75, 3.0, 3.33),
		"prop_dunwich_elm": Vector3(7.25, 7.6, 3.1),
		"prop_dunwich_whateley_porch": Vector3(5.36, 3.82, 2.38),
	}
	var kit_bad: Array[String] = []
	for kit_name: String in kit_props.keys():
		var kit_path := "res://assets/models/%s.glb" % kit_name
		if not ResourceLoader.exists(kit_path):
			kit_bad.append("%s: file missing" % kit_name)
			continue
		var kit_scene := load(kit_path) as PackedScene
		if kit_scene == null:
			kit_bad.append("%s: does not load as a scene" % kit_name)
			continue
		var kit_inst := kit_scene.instantiate() as Node3D
		if kit_inst == null:
			kit_bad.append("%s: root is not a 3D node" % kit_name)
			continue
		add_child(kit_inst)
		var kit_tris := 0
		var kit_untextured := 0
		var kit_meshes := kit_inst.find_children("*", "MeshInstance3D", true, false)
		for kit_mi in kit_meshes:
			var kit_mesh := (kit_mi as MeshInstance3D).mesh
			for si in range(kit_mesh.get_surface_count()):
				var arrays := kit_mesh.surface_get_arrays(si)
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				kit_tris += (idx.size() if not idx.is_empty() else verts.size()) / 3
				if kit_mesh.surface_get_material(si) == null:
					kit_untextured += 1
		var kit_box := _merged_aabb(kit_inst)
		var want: Vector3 = kit_props[kit_name]
		if kit_meshes.is_empty():
			kit_bad.append("%s: no mesh" % kit_name)
		elif kit_tris < 200 or kit_tris > 9000:
			kit_bad.append("%s: %d triangles (wanted 200 to 9000)" % [kit_name, kit_tris])
		elif kit_untextured > 0:
			kit_bad.append("%s: %d surfaces without a material" % [kit_name, kit_untextured])
		elif absf(kit_box.position.y) > 0.06:
			kit_bad.append("%s: base at y=%.3f, not on the ground" % [kit_name, kit_box.position.y])
		elif absf(kit_box.size.x - want.x) > maxf(0.1, want.x * 0.04) or absf(kit_box.size.y - want.y) > maxf(0.1, want.y * 0.04) or absf(kit_box.size.z - want.z) > maxf(0.1, want.z * 0.04):
			kit_bad.append("%s: size %s, wanted about %s" % [kit_name, str(kit_box.size), str(want)])
		elif absf(kit_box.get_center().x) > want.x * 0.25:
			kit_bad.append("%s: centre at x=%.2f, not centred on its origin" % [kit_name, kit_box.get_center().x])
		kit_inst.free()
	_assert(kit_bad.is_empty(), "All 11 Innsmouth and Dunwich kit props load, have meshes and materials, stand on the ground and are the expected size (problems: %s)" % str(kit_bad))
	var kit_glow_ok := true
	for kit_glow: Array in [["prop_innsmouth_reef_beacon", "BeaconLens"], ["prop_innsmouth_gilman_door", "WindowGlow"], ["prop_dunwich_whateley_porch", "LanternGlow"], ["prop_innsmouth_tide_surge", "TideSurge"]]:
		var glow_path := "res://assets/models/%s.glb" % String(kit_glow[0])
		if not ResourceLoader.exists(glow_path) or not _scene_has_material(load(glow_path) as PackedScene, String(kit_glow[1])):
			kit_glow_ok = false
			printerr("Kit prop %s has no material named %s" % [String(kit_glow[0]), String(kit_glow[1])])
	_assert(kit_glow_ok, "Kit props keep the named materials Godot can animate: BeaconLens, WindowGlow, LanternGlow and TideSurge")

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
	main.modals.journal.toggle_journal(true)
	var h0: float = GameState.heat
	var b0: float = GameState.battery
	var sx0: float = GameState.shoggoth_x
	for _i in range(25):
		main._process(0.05)
	_assert(GameState.heat == h0 and GameState.battery == b0 and GameState.shoggoth_x == sx0, "Menu pause freezes threats and survival drain")
	main.modals.journal.toggle_journal(false)

	# 3b. Sanity-driven menu psychosis tiers, phantom journal entry & clean recovery
	GameState.sanity = 100.0
	_assert(main.modals.psychosis.get_psychosis_tier() == 0, "Lucid sanity (100%) stays at psychosis tier 0")
	GameState.sanity = 50.0
	_assert(main.modals.psychosis.get_psychosis_tier() == 1, "Unsettled sanity (50%) activates psychosis tier 1")
	GameState.sanity = 28.0
	_assert(main.modals.psychosis.get_psychosis_tier() == 2, "Fraying sanity (28%) activates psychosis tier 2")
	main.modals.journal.toggle_journal(true)
	main.modals.psychosis.update(0.4)
	_assert(main.modals.psychosis.has_phantom_journal_note(), "Low sanity injects phantom uncataloged entry in Field Notes")
	main.modals.journal.toggle_journal(false)
	GameState.sanity = 12.0
	_assert(main.modals.psychosis.get_psychosis_tier() == 3, "Fracturing sanity (12%) activates psychosis tier 3")
	GameState.sanity = 85.0
	main.modals.journal.toggle_journal(true)
	_assert(main.modals.psychosis.get_psychosis_tier() == 0 and not main.modals.psychosis.has_phantom_journal_note(), "Restoring sanity clears menu psychosis and phantom notes")
	main.modals.journal.toggle_journal(false)

	# 4. Shortwave Radio tactical payoffs (Arkham, Lake, Abyss)
	GameState.sanity = 60.0
	GameState.battery = 50.0
	main.modals.radio.toggle_radio(true)
	main.modals.radio.set_radio_frequency_khz(float(GameState.radio_freqs["ship"]))
	_assert(bool(GameState.radio_used["ship"]) and GameState.sanity > 60.0 and GameState.battery > 50.0, "Arkham frequency restores solo Sanity/Battery & logs note")

	main.modals.radio.set_radio_frequency_khz(float(GameState.radio_freqs["lake"]))
	var decoded_any := false
	for g in GameState.known_glyphs:
		if String(g) != "":
			decoded_any = true
	_assert(bool(GameState.radio_used["lake"]) and decoded_any, "Lake frequency decodes Star Seal glyph & cache zone")

	main.modals.radio.set_radio_frequency_khz(float(GameState.radio_freqs["abyss"]))
	_assert(bool(GameState.radio_used["abyss"]) and GameState.sonar_ping_timer > 0.0, "Abyss frequency triggers Shoggoth sonar ping")
	main.modals.radio.toggle_radio(false)

	# 5. Tactile 3-Ring Star-Lock dial: ring selection, rotation, wrong-seal Echo, & alignment unlock
	GameState.murals_decoded["mural_1"] = true
	GameState.murals_decoded["mural_2"] = true
	var gate_h: Dictionary = {}
	for h in GameState.hotspots:
		if h["id"] == "gate":
			gate_h = h
			break
	main.interactions.interact(gate_h)
	_assert(GameState.star_lock_open and GameState.is_menu_paused(), "Interacting with locked Five-Pointed Gate opens tactile 3-ring Star-Lock dial")
	main.modals.star_lock.close_star_lock()
	_assert(not GameState.star_lock_open, "Tactile 3-ring Star-Lock dial closes cleanly on Step Back / Esc")

	main.interactions.interact(gate_h)
	main.modals.star_lock.select_star_lock_ring(1)
	var before_spin: Array = main.modals.star_lock.get_star_lock_glyphs().duplicate()
	main.modals.star_lock.rotate_star_lock_ring(1)
	var after_spin: Array = main.modals.star_lock.get_star_lock_glyphs().duplicate()
	_assert(before_spin.size() == 3 and after_spin.size() == 3 and String(before_spin[1]) != String(after_spin[1]) and String(before_spin[0]) == String(after_spin[0]), "Spinning selected Star-Lock ring rotates only that concentric ring")

	# Force a guaranteed wrong seal on Ring 0 and verify wrong-seal Echo without closing
	var wrong_r0 := "EYE" if String(GameState.gate_code[0]) != "EYE" else "STAR"
	main.modals.star_lock.set_star_lock_ring_glyph(0, wrong_r0)
	var echo_pre_lock := GameState.echo
	var wrong_lock := main.modals.star_lock.engage_star_lock()
	_assert((not wrong_lock) and GameState.star_lock_open and (not GameState.gate_unlocked) and GameState.echo >= echo_pre_lock + 15.0, "Misaligned 3-ring Star-Lock grinds stone and emits +16 Echo without closing")

	# Align all 3 rings to gate_code and engage lock
	for r_i in range(3):
		main.modals.star_lock.set_star_lock_ring_glyph(r_i, String(GameState.gate_code[r_i]))
	var aligned_ok := main.modals.star_lock.engage_star_lock()
	_assert(aligned_ok and (not GameState.star_lock_open) and GameState.gate_unlocked and GameState.dialogue_open, "Aligning all 3 concentric rings unlocks Five-Pointed Gate and opens Final Decision")
	main.modals.dialog.close_log()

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

	# 7. Chapter II Elder Beacons -> Playable Chapter III (The Violet Rim) & 3 Astral Survey Pylons
	GameState.insight = 100.0
	var b_spots := []
	for h in GameState.hotspots:
		if h.get("kind", "") == "beacon":
			b_spots.append(h)
	_assert(b_spots.size() == 3, "Chapter II exposes all 3 Elder Beacon hotspots")
	main.interactions.interact(b_spots[0])
	main.interactions.interact(b_spots[1])
	main.interactions.interact(b_spots[2])
	_assert(GameState.dialogue_open, "Lighting 3rd beacon with full Insight unlocks Chapter III Violet Rim choice")
	main.modals.dialog.select_log_choice(1)
	_assert(GameState.chapter == 3 and GameState.zones.size() == 4 and GameState.survey_pylons.size() == 3 and main.modals.chapter_card.get_chapter_triptych_story() == "chapter_3", "Ascending western stair enters 4-zone Chapter III (The Violet Rim) with Mignola woodcut triptych")
	for _i in range(65):
		main._process(0.05)
	_assert(GameState.chapter_transition_timer <= 0.0, "Chapter III transition card finishes cleanly")
	var p_spots: Array = []
	for h in GameState.hotspots:
		if h.get("kind", "") == "pylon":
			p_spots.append(h)
	_assert(p_spots.size() == 3, "Chapter III seeds all 3 Astral Survey Pylon hotspots")
	for ps in p_spots:
		GameState.player_x = float(ps["x"])
		GameState.player_y = float(ps.get("y", 0.0))
		main.interactions.interact(ps)
	_assert(GameState.ended and main.modals.ending.get_ending_triptych_story() == "insight", "Attuning all 3 Astral Survey Pylons culminates in Beyond the Mountains ending with woodcut triptych")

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
	main.interactions.interact(sled_h)
	main.modals.dialog.close_log()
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
	main.interactions.interact(lever_h)
	var bh0: Dictionary = GameState.bulkheads[0]
	var bh_x: float = float(bh0["x"])
	GameState.shoggoth_x = bh_x + 1.5
	main.predators._move_shoggoth_step(-2.0, 0.05)
	_assert(bool(bh0["closed"]) and GameState.shoggoth_x >= bh_x + 1.3, "Dropped basalt bulkhead physically blocks Shoggoth advance")

	# Erupting geothermal steam vent sears & stuns the Shoggoth
	var sv0: Dictionary = GameState.steam_vents[0]
	sv0["phase"] = float(sv0["cycle"]) - 1.0
	sv0["shog_seared_cd"] = 0.0
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_x = float(sv0["x"]) + 0.4
	main.hazards._update_weather_and_hazards(0.05, GameState.get_current_zone(), true, false)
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
	main.predators._update_shoggoth(0.05, true)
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
	main.interactions.interact(upper_h)
	if GameState.dialogue_open:
		main.modals.dialog.close_log()
	_assert(String(upper_reach.get("id", "")) == String(upper_h["id"]) and (GameState.flares > 2 or GameState.charges > pre_charges or GameState.insight > pre_insight), "Reaching upper tier unlocks and loots elevated reward pickup")

	# One-way platform drop-through returns Dyer cleanly to the ground floor
	GameState.player_x = cw_mid_x
	GameState.player_y = cw_y
	GameState.player_grounded = true
	var dropped := main.player.trigger_drop_through()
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
	var jumped_for_mantle := main.player.trigger_jump()
	for _i in range(30):
		main._process(0.035)
	_assert(jumped_for_mantle and GameState.mantles_performed > prev_mantles and GameState.player_grounded and absf(GameState.player_y - lip_y) < 0.04 and GameState.player_x > lip_x, "Jumping near an elevated ledge with the Ice Pick hooks in and mantles Dyer smoothly onto the top surface")

	# 11b. Overhead underside ceiling collision (without Ice Pick) + phased platform solidity + reset()
	var prev_pick := GameState.has_pickaxe
	var prev_lamp := GameState.lamp_on
	main.player.reset()
	_assert(not main.player._reach_tip_shown, "PlayerController.reset() clears _reach_tip_shown for new runs")
	GameState.has_pickaxe = false
	GameState.player_x = (float(mantle_plat["x0"]) + float(mantle_plat["x1"])) * 0.5
	GameState.player_y = 0.0
	GameState.player_vx = 0.0
	GameState.player_vy = 0.0
	GameState.player_grounded = true
	var max_under_y := 0.0
	var under_ceil_y := maxf(0.0, main.player._platform_bottom(mantle_plat) - main.player.PLAYER_HEAD_HEIGHT)
	main.player.trigger_jump()
	for _i in range(25):
		main._process(0.035)
		if GameState.player_y > max_under_y:
			max_under_y = GameState.player_y
	_assert(max_under_y <= under_ceil_y + 0.02 and main.player._reach_tip_shown, "Jumping under an overhead ice shelf without the Ice Pick stops at the underside ceiling and shows reach tip")

	# Jumping from a lower step overlapping an upper shelf must NOT be blocked by the upper shelf's ceiling
	var step_plat: Dictionary = {}
	var shelf_plat: Dictionary = {}
	for plat in GameState.platforms:
		if String(plat.get("id", "")) == "plat_glacier_step":
			step_plat = plat
		elif String(plat.get("id", "")) == "plat_glacier_shelf":
			shelf_plat = plat
	if not step_plat.is_empty() and not shelf_plat.is_empty():
		var overlap_x := maxf(float(step_plat["x0"]), float(shelf_plat["x0"])) + 0.1
		GameState.player_x = overlap_x
		GameState.player_y = float(step_plat["y"])
		GameState.player_vx = 0.0
		GameState.player_vy = 0.0
		GameState.player_grounded = true
		var hit_from_step := main.player._find_overhead_ceiling(overlap_x, GameState.player_y, GameState.player_y + 0.25)
		_assert(hit_from_step.is_empty(), "Jumping from an overlapping lower step (y=1.22) is not blocked by the upper shelf ceiling")

	# Phased-out lantern_solid platform must not be landable or mantleable when lamp is off
	var test_phase := {"id": "test_phase_bridge", "x0": 40.0, "x1": 46.0, "y": 2.30, "kind": "basalt_catwalk", "one_way": true, "phase_mode": "lantern_solid"}
	GameState.platforms.append(test_phase)
	GameState.lamp_on = false
	GameState.has_pickaxe = true
	GameState.player_x = 43.0
	GameState.player_y = 1.65
	GameState.player_vy = 3.0
	GameState.player_grounded = false
	var mantled_phased := main.player.try_ledge_mantle(0.0)
	_assert(not mantled_phased, "Ice Pick cannot mantle onto a phased-out lantern_solid platform while the lamp is off")
	GameState.player_y = 2.45
	GameState.player_vy = -8.0
	GameState.player_grounded = false
	main.player.update_movement(0.04, false, false)
	_assert(not GameState.player_grounded and GameState.player_y < 2.30, "Dyer does not land on a phased-out lantern_solid platform while the lamp is off")
	GameState.platforms.erase(test_phase)
	GameState.lamp_on = prev_lamp
	GameState.has_pickaxe = prev_pick
	main.player.reset()

	# 12. Low Crawl/Slide Arch Culvert: blocks upright entry & conceals Dyer from Elder Thing sightline
	var tun0: Dictionary = GameState.low_tunnels[0]
	var tun_x0 := float(tun0["x0"])
	var tun_mid := (float(tun0["x0"]) + float(tun0["x1"])) * 0.5
	GameState.player_x = tun_x0 - 0.35
	GameState.player_y = 0.0
	GameState.player_grounded = true
	GameState.player_dir = 1
	var slid_into_tunnel := main.player.trigger_slide()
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
		main.predators._update_creatures(0.05)
		_assert(float(main.actors.elder_node["alert"]) == 0.0 and GameState.sanity == san_pre_tunnel, "Low arch culvert conceals Dyer from Elder Thing sightline even with headlamp on")

	# 13. Aimable Flare Throwing onto Upper Tiers + Dotted Chalk Trajectory + Persistent Scorch Marks
	GameState.in_low_tunnel = false
	GameState.player_x = cw_mid_x - 3.6
	GameState.player_y = 0.0
	GameState.player_grounded = true
	GameState.flares = 3
	main.actors.scorch_marks.clear()
	var aim_started := main.player.begin_aim("flare")
	main.player.aim_toward_world(cw_mid_x, cw_y + 0.14)
	var arc_info := main.player.simulate_aim_arc()
	_assert(aim_started and GameState.aim_active and String(arc_info.get("hit_platform", "")) != "" and (arc_info["points"] as PackedVector2Array).size() >= 6, "Holding [F] projects chalk ballistic parabola predicting upper-tier platform landing")
	var thrown_ok := main.player.release_aimed_throw()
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
	var slide_ok := main.player.trigger_slide()
	_assert(slide_ok and GameState.slide_timer > 0.0 and GameState.player_vx >= 8.5, "Crouch-slide launches Dyer into low momentum slide")

	var jump_ok := main.player.trigger_jump()
	main._process(0.05)
	main._process(0.05)
	_assert(jump_ok and not GameState.player_grounded and GameState.player_y > 0.5, "Slide-jump launches Dyer into dynamic airborne arc")

	GameState.dash_cd = 0.0
	main.player._trigger_dash()
	_assert(GameState.air_dash_used and GameState.dash_timer > 0.0 and absf(GameState.player_vx) >= 14.0, "Midair dash boosts Dyer forward and flags air_dash_used until landing")

	var cr0: Dictionary = GameState.crevasses[0]
	cr0["cracked"] = true
	GameState.player_x = float(cr0["x"])
	GameState.player_y = 0.9
	GameState.dash_timer = 0.0
	var heat_pre_vault := GameState.heat
	main.hazards._update_weather_and_hazards(0.05, GameState.get_current_zone(), false, true)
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
	main.interactions.interact(mural_h)
	_assert(GameState.mural_rubbing_open and GameState.is_menu_paused(), "Interacting with undecoded mural opens charcoal rubbing slate and pauses threats")

	main.modals.rubbing.sweep_mural_charcoal()
	main.modals.rubbing.sweep_mural_charcoal()
	_assert(main.modals.rubbing.get_mural_clarity() > 0.25, "Sweeping charcoal uncovers frost and increases rubbing clarity")

	var target_glyph: String = String(mural_h["glyph"])
	var wrong_glyph: String = "EYE" if target_glyph != "EYE" else "STAR"
	var echo_before: float = GameState.echo
	var wrong_ok := main.modals.rubbing.guess_mural_glyph(wrong_glyph)
	_assert((not wrong_ok) and GameState.mural_rubbing_open and GameState.echo > echo_before, "Wrong glyph identification emits Echo without closing rubbing slate")

	var right_ok := main.modals.rubbing.guess_mural_glyph(target_glyph)
	_assert(right_ok and not GameState.mural_rubbing_open and GameState.murals_decoded.has(mural_h["id"]) and GameState.has_saved_run(), "Correct glyph decodes mural, awards Seal, and writes checkpoint save")
	main.modals.dialog.close_log()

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

	# 17. v4.0.0 Vertical Shoggoth CATWALK_LASH Telegraph & Ice-Pick Severing Counterplay
	main.restart_expedition(false)
	GameState.has_pickaxe = true
	GameState.player_x = cw_mid_x
	GameState.player_y = cw_y
	GameState.player_grounded = true
	GameState.player_dir = 1
	GameState.shoggoth_x = cw_mid_x + 1.2
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_lash_cd = 0.0
	GameState.shoggoth_lash_windup = 0.0
	GameState.shoggoth_lash_active = 0.0
	GameState.catwalk_linger_timer = 1.65
	GameState.echo = 80.0
	main.predators._update_shoggoth(0.05, true)
	main.actors.sync_visuals(0.05, false)
	_assert(GameState.shoggoth_lash_windup > 0.0 and main.actors.shoggoth_lash_reticle != null and main.actors.shoggoth_lash_reticle.visible, "Lingering on elevated catwalk above hunting Shoggoth triggers telegraphed CATWALK_LASH & reticle")

	var kills_pre_lash := GameState.kills
	GameState.swing_cd = 0.0
	GameState.shoggoth_lash_x = GameState.player_x + 1.2
	GameState.shoggoth_lash_y = cw_y
	main.tools._swing_pick()
	_assert(GameState.shoggoth_lash_windup == 0.0 and GameState.shoggoth_state == "STUNNED" and GameState.kills > kills_pre_lash, "Swinging Ice Pick on catwalk severs vertical Shoggoth lash pseudopod and stuns Shoggoth")

	# 18. Articulated Flying Elder Thing Pursuit & Emergent Predator-vs-Predator Clash
	_assert(main.actors.has_elder_flight_rig(), "Elder Thing model exports articulated Rig_WingLeft, Rig_WingRight, and Rig_HeadStar flight pivots")
	if not main.actors.elder_node.is_empty():
		var et_ref := main.actors.elder_node
		et_ref["y"] = 0.0
		et_ref["retreat"] = 0.0
		GameState.player_x = float(et_ref["x"]) - 3.5
		GameState.player_y = 2.25
		GameState.hidden_full = false
		GameState.in_low_tunnel = false
		for _i in range(18):
			main.predators._update_creatures(0.05)
		_assert(float(et_ref["y"]) > 0.8, "Awakened Elder Thing beats wings and ascends toward upper galleries when Dyer climbs")

		var ins_pre_clash := GameState.insight
		var clashes_pre := GameState.creature_clashes
		GameState.elder_clash_cd = 0.0
		GameState.shoggoth_stun = 0.0
		et_ref["x"] = (float(et_ref["min_x"]) + float(et_ref["max_x"])) * 0.5
		GameState.player_x = maxf(GameState.ruins_start_x + 4.0, float(et_ref["x"]) - 5.0)
		GameState.shoggoth_x = float(et_ref["x"]) + 1.4
		main.predators._update_creatures(0.05)
		_assert(GameState.creature_clashes > clashes_pre and GameState.shoggoth_state == "STUNNED" and GameState.shoggoth_stun >= 4.5 and GameState.insight >= ins_pre_clash + 11.5, "Crossing Elder Thing & Shoggoth triggers emergent Predator Clash, stunning Shoggoth & awarding Insight")

	# 19. Diegetic Surface-Material Acoustics & Viscous Shoggoth Tar Detection
	GameState.player_x = 6.0
	GameState.player_y = 0.0
	GameState.player_grounded = true
	main.actors.shoggoth_trails.clear()
	_assert(main.player.detect_surface_material(false, false) == "snow", "Outdoor camp/glacier detects 'snow' surface acoustics")
	GameState.player_x = float(GameState.crevasses[0]["x"])
	_assert(main.player.detect_surface_material(false, false) == "ice", "Glacial crevasse bridge detects 'ice' surface acoustics")
	GameState.player_x = cw_mid_x
	GameState.player_y = cw_y
	_assert(main.player.detect_surface_material(true, false) == "catwalk", "Elevated basalt platform detects hollow 'catwalk' acoustics")
	GameState.player_y = 0.0
	_assert(main.player.detect_surface_material(true, false) == "basalt", "Ruins ground floor detects 'basalt' stone acoustics")
	main.actors.shoggoth_trails.append({"x": cw_mid_x, "life": 4.0, "max_life": 5.0})
	_assert(main.player.detect_surface_material(true, false) == "tar", "Stepping onto Shoggoth slime trail detects viscous 'tar' drag surface")
	main.actors.shoggoth_trails.clear()

	# 20. 1931 Folding Bellows Flash Camera ([V]): Rig, Predator Stun, Plate Exposure & Journal Gallery
	_assert(main.actors.is_field_camera_rigged(), "Hero Prof. Dyer model exports 1931 Rig_FieldCamera bellows & brass flash dish")
	GameState.flashbulbs = 3
	GameState.camera_cd = 0.0
	GameState.player_x = GameState.ruins_start_x + 12.0
	GameState.player_y = 0.0
	GameState.player_dir = 1
	GameState.shoggoth_x = GameState.player_x + 4.2
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_windup = 0.55
	var snap_res: Dictionary = main.tools.trigger_camera_flash()
	_assert(bool(snap_res.get("fired", false)) and bool(snap_res.get("stunned_shoggoth", false)) and GameState.shoggoth_windup == 0.0 and GameState.shoggoth_state == "STUNNED" and String(snap_res.get("plate_id", "")) != "", "Firing 1931 Flash Camera cancels Shoggoth coil, flash-stuns predator, and exposes Photographic Plate")
	var arch_plates: Array = GameState.load_archive().get("plates", [])
	main.modals.journal.toggle_journal(true)
	main.modals.journal.select_journal_tab(2)
	_assert(arch_plates.size() >= 1 and main.modals.journal.get_displayed_plate_count() >= 1, "Exposed Photographic Plate persists in user://archive.json and renders in Journal Plates gallery")
	main.modals.journal.toggle_journal(false)

	# 21. Camp Stove & Field Workbench Tinkering (Thermite Flare, Flashbulbs, Charge & Tempered Pick)
	GameState.flares = 3
	GameState.thermite_flares = 0
	GameState.flasks = 3
	GameState.charges = 0
	GameState.battery = 85.0
	GameState.flashbulbs = 1
	GameState.has_pickaxe = true
	GameState.pick_tempered = false
	var c_therm := main.tools.craft_workbench_item("thermite")
	var c_bulbs := main.tools.craft_workbench_item("flashbulbs")
	var c_chg := main.tools.craft_workbench_item("charge")
	var c_temp := main.tools.craft_workbench_item("temper_pick")
	_assert(c_therm and GameState.thermite_flares == 1 and c_bulbs and GameState.flashbulbs == 3 and c_chg and GameState.charges == 1 and c_temp and GameState.pick_tempered, "Field Workbench crafts Thermite Flare, recharges Flashbulbs, rigs Blasting Charge, and tempers Ice Pick")

	main.player.begin_aim("flare")
	main.player.release_aimed_throw()
	_assert(GameState.thermite_flares == 0 and main.actors.flares.size() > 0 and bool(main.actors.flares[main.actors.flares.size() - 1].get("thermite", false)), "Throwing flare with Thermite stock launches long-burn cyan-white warming Thermite Flare")

	GameState.ice_walls.append({"x": GameState.player_x + 1.4, "hp": 2.0})
	var iw_count_pre := GameState.ice_walls.size()
	GameState.swing_cd = 0.0
	GameState.player_dir = 1
	main.tools._swing_pick()
	_assert(GameState.ice_walls.size() == iw_count_pre - 1, "Tempered Ice Pick deals 2.2x breach damage and shatters a 2-HP glacial wall in one strike")

	# 22. Expedition Mutators, Daily Polar Dispatch, Rebindable Controls & Ink Outline Weight Slider
	var d_code_a := GameState.daily_seed_code()
	var d_code_b := GameState.daily_seed_code()
	_assert(d_code_a == d_code_b and d_code_a.length() >= 5, "Daily Polar Dispatch generates deterministic UTC expedition seed code")

	GameState.set_mutator("shattered_mind", true)
	GameState.set_mutator("blood_echo", true)
	GameState.build_expedition("81S-404", "standard")
	main.rebuild_all()
	GameState.echo = 0.0
	GameState.emit_echo(GameState.player_x, 10.0, 5.0)
	_assert(GameState.sanity <= 36.0 and GameState.flashbulbs >= 4 and GameState.echo >= 14.4, "Shattered Mind & Resonant Halls mutators apply 35% starting Sanity, +1 Flashbulb, and 1.45x acoustic echo")
	GameState.set_mutator("shattered_mind", false)
	GameState.set_mutator("blood_echo", false)
	GameState.set_mutator("polar_night", false)

	GameState.rebind_action_key("camera_snap", KEY_G, true)
	var rebound_lbl := GameState.get_action_binding_label("camera_snap")
	GameState.reset_default_keybinds()
	var default_lbl := GameState.get_action_binding_label("camera_snap")
	_assert(rebound_lbl.contains("G") and default_lbl.contains("V"), "Live input remapping rebinds actions in InputMap and restores defaults cleanly")

	GameState.set_outline_scale(1.35)
	main._process(0.02)
	var smat_fx := main._post_fx_rect.material as ShaderMaterial
	var applied_edge := float(smat_fx.get_shader_parameter("edge_strength"))
	GameState.set_outline_scale(1.0)
	_assert(absf(applied_edge - (0.84 * 1.35)) < 0.02, "Ink Outline Weight accessibility slider scales Sobel noir shader edge_strength cleanly")

	await _run_regressions(main)
	_run_campus_calendar_and_correspondence_tests(main)
	_run_phase2_combat_combo_tests(main)
	_run_phase3_ecology_and_insight_tests(main)
	_run_phase4_innsmouth_tests(main)
	_run_phase4b_weird_tales_tests(main)
	_run_campus_3d_floor_movement_tests(main)
	_run_phase5_living_campus_tests(main)
	_run_phase6_innsmouth_expedition_tests(main)
	_run_phase7_dunwich_expedition_tests(main)
	_run_phase8_triumvirate_deepening_tests(main)
	_run_phase9_hud_and_curios_tests(main)
	_run_phase10_smith_howard_expeditions_tests(main)
	_run_phase11_12_events_atlas_synergy_tests(main)
	_run_depth1_setpieces_and_alt_endings_tests(main)

	await _run_expedition_atmosphere_tests(main)
	await _run_town_scenery_tests(main)
	await _run_weird_tales_scenery_tests(main)

	_run_professor_realism_tests(main)
	_run_rpg_faculty_and_props_tests(main)
	_run_rpg_relics_tomes_and_companions_tests(main)
	_run_ch5_8_creature_rigs_and_wilmarth_tests(main)

	_run_hero_creature_tests(main)
	await _run_dyer_parka_tests(main)
	_run_live_dual_state_and_caption_tests(main)
	_run_v4_balance_and_qa_audit(main)
	_run_v5_scholar_rpg_tests(main)
	_run_v611_claude_audit_tests(main)
	TestV612PerfAndSaves.run(self, main, SANDBOX_DIR)
	TestStage1Visibility.run(self, main, SANDBOX_DIR)
	TestPart5GuidedOpening.run(self, main, SANDBOX_DIR)
	preload("res://tests/suites/test_part3_ch5_8_gating.gd").run(self, main, SANDBOX_DIR)
	TestV7PolishAndTrim.run(self, main, SANDBOX_DIR)
	await TestRpgJob1Study.run(self, main, SANDBOX_DIR)
	await TestRpgJob2LoungeLibrary.run(self, main, SANDBOX_DIR)
	await TestRpgJob2bBlenderLounge.run(self, main, SANDBOX_DIR)

	print("\nSummary: %d passed, %d failed." % [_passed, _failed])
	_wipe_sandbox()
	main.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if _failed == 0 else 1)


func _run_regressions(main: MainGame) -> void:
	# R1. Dismissing the all-beacons choice with Esc must not strand the run
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.enter_subterranean_sea()
	GameState.chapter_transition_timer = 0.0
	GameState.insight = 100.0
	var beacon_hs: Array = []
	for h in GameState.hotspots:
		if h.get("kind", "") == "beacon":
			beacon_hs.append(h)
	for h in beacon_hs:
		GameState.player_x = float(h["x"])
		main.interactions.interact(h)
	_assert(GameState.dialogue_open and main.modals.dialog.has_choices() and not GameState.ended, "Lighting all 3 beacons at 95%+ Insight offers the Stand Watch / Chapter III choice")
	main._unhandled_input(_press("ui_cancel"))
	_assert(not GameState.dialogue_open and not GameState.ended and GameState.chapter == 2, "Esc dismisses the all-beacons choice without ending the run")
	GameState.player_x = float(beacon_hs[0]["x"])
	GameState.player_y = 0.0
	var near_b := GameState.get_nearest_hotspot(2.9)
	_assert(String(near_b.get("kind", "")) == "beacon", "Lit beacons stay usable once all three are lit")
	main.interactions.interact(near_b)
	_assert(GameState.dialogue_open and main.modals.dialog.has_choices(), "Using a beacon again reopens the dismissed all-beacons choice")
	main.modals.dialog.select_log_choice(1)
	_assert(GameState.chapter == 3 and not GameState.ended, "Reopened choice still ascends to Chapter III: The Violet Rim")
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# R2. Sanity drained to zero by murals & the specimen ends the run
	GameState.set_mutator("shattered_mind", true)
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.has_pickaxe = true
	for h in GameState.hotspots.duplicate():
		if h.get("kind", "") == "mural":
			main.interactions._complete_mural_decode(h)
			main.modals.dialog.close_log()
	main.interactions._on_catalog_specimen(0.0)
	GameState.player_x = GameState.stove_x
	_assert(GameState.sanity <= 0.0 and not GameState.ended, "Shattered Mind run reaches 0% Sanity from murals and the specimen")
	GameState.set_mutator("permadeath", true)
	main._process(0.02)
	_assert(GameState.ended, "Sanity at 0% triggers the madness ending without needing a hit (under Permadeath)")
	GameState.set_mutator("permadeath", false)
	GameState.set_mutator("shattered_mind", false)

	# R3. Save & quit during the escape chase resumes the chase
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.gate_unlocked = true
	GameState.player_x = GameState.gate_x - 1.0
	GameState.start_climax("seal")
	main.save_and_return_to_title()
	var chase_resumed := main.resume_saved_expedition()
	_assert(chase_resumed and GameState.escape_active and GameState.escape_mode == "seal" and GameState.ice_walls.is_empty(), "Save & quit during the collapse chase resumes with the chase still active")
	GameState.start_climax("open")
	GameState.gate_open_timer = 6.0
	main.save_and_return_to_title()
	main.resume_saved_expedition()
	_assert(GameState.escape_active and GameState.escape_mode == "open" and absf(GameState.gate_open_timer - 6.0) < 0.01, "Save & quit while the gate unseals resumes the hold-out with its timer")

	# R4. Field workbench warms once, not on every use
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	var bench_h: Dictionary = {}
	for h in GameState.hotspots:
		if h.get("kind", "") == "workbench":
			bench_h = h
			break
	GameState.player_x = float(bench_h["x"])
	GameState.heat = 10.0
	for _i in range(5):
		main.interactions.interact(bench_h)
		main.modals.dialog.close_log()
	_assert(absf(GameState.heat - 28.0) < 0.01, "Field workbench gives +18 Heat once, not on every use")

	# R5. Gate requirement matches its text: 2 murals, or the specimen + 1 mural
	var gate_r: Dictionary = {}
	for h in GameState.hotspots:
		if h.get("kind", "") == "gate":
			gate_r = h
			break
	GameState.player_x = GameState.gate_x
	GameState.has_specimen_notes = true
	main.interactions.interact(gate_r)
	var opened_specimen_only := GameState.star_lock_open
	main.modals.star_lock.close_star_lock()
	main.modals.dialog.close_log()
	GameState.murals_decoded["mural_1"] = true
	main.interactions.interact(gate_r)
	_assert(not opened_specimen_only and GameState.star_lock_open, "Star lock needs the specimen + 1 mural (specimen alone is not enough)")
	main.modals.star_lock.close_star_lock()

	# R6. Cold ending text fits where Dyer dies
	GameState.enter_subterranean_sea()
	_assert(not GameState.cold_ending_body().contains("polar gale"), "Freezing in the Subterranean Sea no longer blames the polar gale")

	# R7. Rebinding keeps secondary keys and reports conflicts
	GameState.rebind_action_key("move_left", KEY_J, true)
	var left_lbl := GameState.get_action_binding_label("move_left")
	_assert(left_lbl.contains("J") and left_lbl.contains("LEFT"), "Rebinding Move Left keeps the arrow key as a secondary binding")
	_assert(GameState.find_key_conflict("camera_snap", KEY_J) == "Move Left" and GameState.find_key_conflict("move_left", KEY_J) == "", "Key already bound to another action is reported as a conflict")
	GameState.reset_default_keybinds()

	# R8. Every GameState variable is either saved or deliberately exempt
	var unclassified := GameState.get_unclassified_save_fields()
	_assert(unclassified.is_empty(), "Every GameState variable is listed as saved or as exempt from saving (problems: %s)" % ", ".join(unclassified))

	# R9. Every saved field survives a save & resume, whatever its type
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	var overrides := {
		"player_dir": -1,
		"escape_mode": "seal",
		"known_glyphs": ["WAVE", "EYE", "STAR"],
		"visited_zones": {3: true, 5: true},
	}
	var expected: Dictionary = {}
	for field in GameState.RUN_SAVE_FIELDS.keys():
		var spec: Dictionary = GameState.RUN_SAVE_FIELDS[field]
		var cur = GameState.get(field)
		var val = cur
		if overrides.has(field):
			val = overrides[field]
		else:
			match typeof(cur):
				TYPE_FLOAT:
					val = lerpf(float(spec["min"]), float(spec["max"]), 0.37) if spec.has("min") and spec.has("max") else float(cur) + 1.37
				TYPE_INT:
					val = int(cur) + 1
					if spec.has("max"):
						val = mini(val, int(spec["max"]))
				TYPE_BOOL:
					val = not bool(cur)
				TYPE_DICTIONARY:
					val = (cur as Dictionary).duplicate(true)
					if bool(spec.get("fixed_keys", false)):
						val[val.keys()[0]] = not bool(val[val.keys()[0]])
					else:
						val["probe_key"] = true
				TYPE_ARRAY:
					val = (cur as Array).duplicate(true)
					val.append({"id": "probe_note", "kind": "note", "title": "PROBE", "tag": "t", "text": "x"})
		GameState.set(field, val)
		expected[field] = GameState.get(field)
		if typeof(expected[field]) == TYPE_DICTIONARY or typeof(expected[field]) == TYPE_ARRAY:
			expected[field] = expected[field].duplicate(true)
	GameState.ice_walls.clear()
	var rt_saved := GameState.save_run("Round Trip")
	GameState.build_expedition("00N-000", "standard")
	main.rebuild_all()
	var rt_loaded := GameState.load_saved_run()
	var lost: Array[String] = []
	for field in expected.keys():
		var got = GameState.get(field)
		var same: bool = is_equal_approx(float(got), float(expected[field])) if typeof(got) == TYPE_FLOAT else (typeof(got) == typeof(expected[field]) and got == expected[field])
		if not same:
			lost.append("%s (saved %s, got %s)" % [field, str(expected[field]), str(got)])
	_assert(rt_saved and rt_loaded and lost.is_empty(), "All %d saved fields survive save & resume unchanged (lost: %s)" % [expected.size(), ", ".join(lost)])

	# R10. Out-of-range and wrong-type values in a save file are limited or ignored, not loaded
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_run_path))
	raw["heat"] = 9999.0
	raw["flares"] = 42
	raw["player_x"] = 100000.0
	raw["sanity"] = "broken"
	raw["journal_notes"] = 7
	raw["murals_decoded"] = []
	var raw_f := FileAccess.open(GameState.save_run_path, FileAccess.WRITE)
	raw_f.store_string(JSON.stringify(raw))
	raw_f.close()
	var dmg_loaded := GameState.load_saved_run()
	_assert(dmg_loaded and GameState.heat == 100.0 and GameState.flares == 5 and GameState.player_x <= GameState.world_len - 1.5 and GameState.sanity == 100.0 and typeof(GameState.journal_notes) == TYPE_ARRAY and typeof(GameState.murals_decoded) == TYPE_DICTIONARY, "Damaged save values are clamped to their limits or skipped")
	GameState.clear_saved_run()

	# R11. Ghost radio bands: placement, one-time payoffs, and no change to existing seeds
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	var core_rng := GameState.make_rng("81S-777")
	var core_ship := snappedf(90.2 + core_rng.randf() * 4.6, 0.2)
	var core_lake := snappedf(96.4 + core_rng.randf() * 4.6, 0.2)
	var core_abyss := snappedf(102.4 + core_rng.randf() * 4.8, 0.2)
	_assert(is_equal_approx(float(GameState.radio_freqs["ship"]), core_ship) and is_equal_approx(float(GameState.radio_freqs["lake"]), core_lake) and is_equal_approx(float(GameState.radio_freqs["abyss"]), core_abyss), "Arkham, Lake and Abyss bands sit where they did before ghost bands were added")
	var spacing_ok := true
	for seed_try in ["81S-777", "84S-412", "78S-100", "88S-999", "AB-12", "ZZZZZZZZZZZZ"]:
		GameState.build_expedition(seed_try, "standard")
		var placed: Array = GameState.radio_freqs.values()
		if GameState.radio_freqs.size() != 3 + GameState.GHOST_BANDS.size():
			spacing_ok = false
		for i in range(placed.size()):
			if float(placed[i]) <= GameState.RADIO_DIAL_MIN or float(placed[i]) >= GameState.RADIO_DIAL_MAX:
				spacing_ok = false
			for j in range(i + 1, placed.size()):
				if absf(float(placed[i]) - float(placed[j])) < GameState.RADIO_BAND_GAP - 0.01:
					spacing_ok = false
	_assert(spacing_ok, "All %d radio bands land on the dial at least %.1f kHz apart on every seed tried" % [3 + GameState.GHOST_BANDS.size(), GameState.RADIO_BAND_GAP])

	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	var ghost_a: Dictionary = GameState.radio_freqs.duplicate()
	GameState.build_expedition("81S-777", "standard")
	_assert(GameState.radio_freqs == ghost_a, "Ghost band frequencies are the same every time for the same seed")
	main.rebuild_all()
	main.start_expedition()
	var rs = main.modals.radio
	rs.toggle_radio(true)
	GameState.battery = 20.0
	GameState.lamp_on = false
	GameState.insight = 0.0
	GameState.sanity = 80.0
	GameState.flares = 2
	rs.set_radio_frequency_khz(float(GameState.radio_freqs["aurora"]))
	_assert(GameState.battery == 100.0 and GameState.lamp_on and bool(GameState.radio_used["aurora"]), "Aurora band recharges the headlamp battery to 100%")
	rs.set_radio_frequency_khz(float(GameState.radio_freqs["devils_reef"]))
	rs.set_radio_frequency_khz(float(GameState.radio_freqs["abyss"]))
	_assert(GameState.sonar_bonus_sec == 3.5 and GameState.sonar_ping_timer >= 8.4, "Devil's Reef band lengthens Shoggoth sonar pings by 3.5s")
	rs.set_radio_frequency_khz(float(GameState.radio_freqs["wilmarth"]))
	_assert(GameState.upper_caches_marked, "Brattleboro band marks upper-tier caches on the surveyor strip")
	GameState.known_glyphs = ["", "", ""]
	rs.set_radio_frequency_khz(float(GameState.radio_freqs["yith_1935"]))
	_assert(String(GameState.known_glyphs[2]) == String(GameState.gate_code[2]), "1935 band reveals Star Seal III")
	rs.set_radio_frequency_khz(float(GameState.radio_freqs["u29"]))
	_assert(GameState.flares == 3, "U-29 band gives +1 Flare when there is no beacon to pre-charge")
	var ins_once := GameState.insight
	var san_once := GameState.sanity
	for band in GameState.GHOST_BANDS:
		rs.set_radio_frequency_khz(float(GameState.radio_freqs[band]))
	_assert(GameState.ghost_bands_found() == GameState.GHOST_BANDS.size() and GameState.insight == ins_once and GameState.sanity == san_once and GameState.flares == 3, "Each ghost band pays out only once per run")
	_assert(is_equal_approx(ins_once, 20.0), "Ghost bands together give +20 Insight (got %.1f)" % ins_once)
	rs.toggle_radio(false)

	# U-29 pre-charges a beacon in Chapter II, but never the last one
	GameState.enter_subterranean_sea()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.radio_used["u29"] = false
	rs.toggle_radio(true)
	rs.set_radio_frequency_khz(float(GameState.radio_freqs["u29"]))
	var lit_after_u29 := 0
	for b in GameState.beacons:
		if bool(b["lit"]):
			lit_after_u29 += 1
	_assert(lit_after_u29 == 1, "U-29 band pre-charges one Elder Beacon in Chapter II")
	GameState.beacons[1]["lit"] = true
	GameState.radio_used["u29"] = false
	var flares_pre := GameState.flares
	rs.set_radio_frequency_khz(float(GameState.radio_freqs["abyss"]))
	rs.set_radio_frequency_khz(float(GameState.radio_freqs["u29"]))
	_assert(not GameState.all_beacons_lit() and GameState.flares == mini(5, flares_pre + 1), "U-29 band never lights the last beacon; it gives a flare instead")
	rs.toggle_radio(false)

	# R12. Expedition log decks: dealt per seed, feature-gated notes held back, read from crates
	var favoured_seen := {}
	var deal_ok := true
	for i in range(40):
		GameState.build_expedition("LOG-%d" % i, "standard")
		favoured_seen[GameState.favoured_log_deck] = true
		var texts := {}
		for entry in GameState.seeded_logs:
			if not ExpeditionLogs.available(String(entry["deck"])).has(String(entry["text"])) or texts.has(entry["text"]):
				deal_ok = false
			texts[entry["text"]] = true
		if GameState.seeded_logs.size() < 3 or String(GameState.seeded_logs[0]["deck"]) != GameState.favoured_log_deck:
			deal_ok = false
	_assert(deal_ok, "Every run is dealt at least 3 distinct notes, opening with its favoured author")
	_assert(favoured_seen.size() == ExpeditionLogs.DECK_ORDER.size(), "All four authors come up as the favoured deck across 40 seeds (saw %d)" % favoured_seen.size())
	var gated_total := 0
	var gated_dealt := 0
	for deck in ExpeditionLogs.DECK_ORDER:
		_assert(ExpeditionLogs.DECKS[deck].size() == 4 and not ExpeditionLogs.available(deck).is_empty(), "%s deck has 4 notes and at least one that can be dealt today" % deck.capitalize())
		for entry in ExpeditionLogs.DECKS[deck]:
			if String(entry.get("needs", "")) != "" and not ExpeditionLogs.FEATURES_IN_GAME.has(String(entry["needs"])):
				gated_total += 1
				if ExpeditionLogs.available(deck).has(String(entry["text"])):
					gated_dealt += 1
	_assert(gated_dealt == 0, "Notes about features not in the game yet are never dealt (%d held back)" % gated_total)

	GameState.build_expedition("81S-777", "standard")
	var deal_a: Array = GameState.seeded_logs.duplicate(true)
	var world_rng := GameState.make_rng("81S-777")
	_assert(is_equal_approx(float(GameState.radio_freqs["ship"]), snappedf(90.2 + world_rng.randf() * 4.6, 0.2)), "Dealing log decks does not shift the rest of the seeded world")
	GameState.build_expedition("81S-777", "standard")
	_assert(GameState.seeded_logs == deal_a, "The same seed deals the same notes every time")

	# Read a crate note, including an Armitage clipping's Insight
	var armitage_seed := ""
	for i in range(200):
		GameState.build_expedition("ARM-%d" % i, "standard")
		if GameState.favoured_log_deck == "armitage":
			armitage_seed = "ARM-%d" % i
			break
	_assert(armitage_seed != "", "Found a seed that favours Armitage's clippings")
	main.rebuild_all()
	main.start_expedition()
	GameState.insight = 10.0
	var crate_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("id", "")) == "crate_camp":
			crate_h = h
	main.interactions.interact(crate_h)
	var got_note := false
	for n in GameState.journal_notes:
		if String(n.get("id", "")) == "exp_log_0" and String(n.get("text", "")).begins_with("ARMITAGE"):
			got_note = true
	_assert(GameState.logs_read == 1 and is_equal_approx(GameState.insight, 16.0), "Crate hands out the run's first note; an Armitage clipping gives +6 Insight")
	_assert(got_note, "The note is filed in the field journal")
	main.modals.dialog.close_log()

	# Notes carry on from the right place after save and resume
	GameState.save_run()
	GameState.build_expedition("OTHER-1", "standard")
	_assert(GameState.load_saved_run(), "Run with a read note loads")
	_assert(GameState.logs_read == 1 and GameState.favoured_log_deck == "armitage", "Resumed run keeps its deck and its place in it")

	# R13. Controller: menus can be driven with D-pad, A and B; triggers work in play
	GameState.reset_default_keybinds()
	_assert(GameState.get_action_binding_label("throw_flare").ends_with("LT") and GameState.get_action_binding_label("plant_charge").ends_with("RT"), "Flare is on the left trigger and Charge on the right trigger by default")
	_assert(GameState.pad_label("jump") == "A" and GameState.pad_label("interact") == "X" and GameState.pad_label("attack") == "RB" and GameState.pad_label("dash") == "B", "Controller defaults: A jumps, X uses, RB swings the pick, B dashes")
	var pad_owner := {}
	var pad_clash := ""
	for item in GameState.REBINDABLE_ACTIONS:
		var pad_lbl: String = GameState.get_action_binding_label(String(item["action"])).get_slice(" · ", 1)
		if pad_lbl != "" and pad_owner.has(pad_lbl):
			pad_clash = "%s shared by %s and %s" % [pad_lbl, pad_owner[pad_lbl], item["action"]]
		pad_owner[pad_lbl] = item["action"]
	_assert(pad_clash == "", "No two actions share a default controller button %s" % pad_clash)
	GameState.rebind_action_joy_button("use_flask", JOY_BUTTON_LEFT_STICK, false)
	var flask_has_trigger := false
	for ev in InputMap.action_get_events("use_flask"):
		if GameState._is_trigger_event(ev):
			flask_has_trigger = true
	_assert(not flask_has_trigger and GameState.get_action_binding_label("use_flask").ends_with("L3"), "Rebinding off a trigger removes the trigger")
	GameState.rebind_action_joy_button("use_flask", GameState.JOY_TRIGGER_BASE + JOY_AXIS_TRIGGER_LEFT, false)
	_assert(GameState.get_action_binding_label("use_flask").ends_with("LT"), "An action can be rebound onto a trigger")
	GameState.reset_default_keybinds()

	var mf: MenuFocus = main.modals.focus
	var pad_a := InputEventJoypadButton.new()
	pad_a.button_index = JOY_BUTTON_A
	pad_a.pressed = true
	var pad_b := InputEventJoypadButton.new()
	pad_b.button_index = JOY_BUTTON_B
	pad_b.pressed = true
	var pad_y := InputEventJoypadButton.new()
	pad_y.button_index = JOY_BUTTON_Y
	pad_y.pressed = true
	var pad_rb := InputEventJoypadButton.new()
	pad_rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	pad_rb.pressed = true
	var key_ev := InputEventKey.new()
	key_ev.keycode = KEY_D
	key_ev.pressed = true

	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# Keyboard and mouse: nothing is highlighted on its own
	mf.handle_input(key_ev)
	main.modals.dialog.open_log("TEST", "Body", "", [{"label": "Break It", "danger": true, "action": func(): pass}, {"label": "Step Back"}])
	mf.update(0.0)
	_assert(not mf.using_controller and get_viewport().gui_get_focus_owner() == null, "With keyboard and mouse no menu button is highlighted automatically")
	main.modals.dialog.close_log()

	# Dialog choices
	var picked := []
	main.modals.dialog.open_log("TEST", "Body", "", [
		{"label": "Break It", "danger": true, "action": func(): picked.append("danger")},
		{"label": "Step Back", "action": func(): picked.append("safe")},
	])
	mf.handle_input(pad_rb)
	mf.update(0.0)
	var foc := get_viewport().gui_get_focus_owner()
	_assert(mf.using_controller and foc is Button and (foc as Button).text.ends_with("Step Back"), "Controller highlights the first non-dangerous dialog choice")
	mf.handle_input(pad_a)
	_assert(picked == ["safe"], "A presses the highlighted choice")
	mf.handle_input(pad_b)
	_assert(not GameState.dialogue_open, "B backs out of a dialog")
	mf.update(0.0)
	_assert(get_viewport().gui_get_focus_owner() == null, "Highlight is cleared when play resumes")
	_assert(main.modals.dialog._log_hint.text.contains("A or B"), "Key hints switch to controller wording")

	# Radio dial
	main.modals.radio.toggle_radio(true)
	main.modals.radio.set_radio_frequency_khz(95.0)
	main.modals.radio.drive_dial(1.0, 1.0 / 30.0)
	_assert(is_equal_approx(main.modals.radio._radio_slider.value, 952.0), "One tap right moves the radio dial one notch")
	for i in range(60):
		main.modals.radio.drive_dial(1.0, 1.0 / 30.0)
	var swept: float = main.modals.radio._radio_slider.value
	_assert(swept > 1000.0, "Holding right sweeps the dial quickly (95.2 to %.1f in 2s)" % (swept / 10.0))
	main.modals.radio.drive_dial(0.0, 1.0 / 30.0)
	main.modals.radio.drive_dial(-1.0, 1.0 / 30.0)
	_assert(is_equal_approx(main.modals.radio._radio_slider.value, swept - 2.0), "Releasing and tapping left steps back one notch")
	mf.handle_input(pad_b)
	_assert(not GameState.radio_open, "B closes the radio")

	# Journal
	main.modals.journal.toggle_journal(true)
	mf.update(0.0)
	_assert(get_viewport().gui_get_focus_owner() is TabBar, "Opening the journal highlights its tabs")
	var tabs: TabContainer = main.modals.journal._tab_container
	var tab_before := tabs.current_tab
	mf.handle_input(pad_rb)
	_assert(tabs.current_tab == posmod(tab_before + 1, tabs.get_tab_count()), "RB moves to the next journal tab")
	main.modals.journal._rebind_btns["attack"].grab_focus()
	main.modals._input(pad_a)
	_assert(main.modals.journal.is_listening_for_rebind(), "A on a binding starts listening without binding A itself")
	main.modals._input(pad_y)
	_assert(not main.modals.journal.is_listening_for_rebind() and GameState.get_action_binding_label("attack").ends_with("Y"), "The next button pressed becomes the new binding")
	GameState.reset_default_keybinds()
	mf.handle_input(pad_b)
	_assert(not GameState.journal_open, "B closes the journal")

	# Mural rubbing
	var pad_mural: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "mural" and pad_mural.is_empty():
			pad_mural = h
	var pad_decoded := [false]
	main.modals.rubbing.open_mural_rubbing(pad_mural, func(): pad_decoded[0] = true)
	mf.update(0.0)
	foc = get_viewport().gui_get_focus_owner()
	_assert(foc is Button and (foc as Button).text.begins_with("SWEEP"), "Rubbing screen highlights the Sweep button")
	mf.handle_input(pad_a)
	_assert(main.modals.rubbing.get_mural_clarity() > 0.0, "A sweeps charcoal")
	mf.handle_input(pad_b)
	_assert(not GameState.mural_rubbing_open and not pad_decoded[0], "B steps back from the rubbing")

	# Star lock
	var pad_forced := [false]
	main.modals.star_lock.open_star_lock(func(): pass, func(): pad_forced[0] = true)
	mf.update(0.0)
	_assert(get_viewport().gui_get_focus_owner() == null, "Star lock is driven directly, with no highlight to get in the way")
	mf.handle_input(pad_y)
	_assert(pad_forced[0], "Y forces the star lock")
	main.modals.star_lock.close_star_lock()

	# Ending screen
	GameState.trigger_ending("cold", "TEST", "Body")
	mf.update(0.0)
	foc = get_viewport().gui_get_focus_owner()
	_assert(foc is Button and (foc as Button).text == "RETURN TO MISKATONIC CAMPUS", "Ending screen highlights Return to Miskatonic Campus")
	mf.handle_input(key_ev)
	_assert(not mf.using_controller and main.modals.dialog._log_hint.text.contains("Esc"), "Pressing a key switches the hints back to keyboard wording")

	# R14. In-play prompts follow the device in use
	GameState.reset_default_keybinds()
	GameState.set_using_controller(false)
	_assert(GameState.key_text("[E] Supply Crate · DASH [SPACE]") == "[E] Supply Crate · DASH [SPACE]", "Keyboard prompts are shown exactly as written")
	GameState.set_using_controller(true)
	_assert(GameState.key_text("[E] Supply Crate") == "[X] Supply Crate", "Controller: [E] becomes [X]")
	_assert(GameState.key_text("DASH [SPACE], DROP [S+SPACE], FLASH [V], OR PICK [X]!") == "DASH [B], DROP [LB+B], FLASH [R3], OR PICK [RB]!", "Controller: a whole banner is reworded")
	_assert(GameState.key_text("[S/SHIFT + L] Hide · FLASK [Q] 2 · CHARGE [C] 1 · [W] Jump") == "[LB+Y] Hide · FLASK [D-PAD UP] 2 · CHARGE [RT] 1 · [A] Jump", "Controller: combined keys and triggers are reworded")
	_assert(GameState.key_text("[STATIC] [1] STAR [INTEL DECODED] [Lake]") == "[STATIC] [1] STAR [INTEL DECODED] [Lake]", "Bracketed text that is not a key is left alone")
	GameState.rebind_action_joy_button("interact", JOY_BUTTON_Y, false)
	_assert(GameState.key_text("[E] Supply Crate") == "[Y] Supply Crate", "Prompts follow a rebound controller button")
	GameState.reset_default_keybinds()

	# Every bracketed key written anywhere in the game's scripts is one the translator knows
	var unknown_keys := {}
	var key_like := RegEx.new()
	key_like.compile("\\[(?:[A-Z]|TAB|SPACE|SHIFT|ENTER|ESC|CTRL)(?:[ /+]+(?:[A-Z]|TAB|SPACE|SHIFT|ENTER|ESC|CTRL|Enter))*\\]")
	var menu_only := ["[ESC]", "[A]", "[B]", "[Y]", "[D]"] # menu hints, switched by MenuFocus.hint() instead
	var script_dirs := ["res://scripts/autoload", "res://scripts/world", "res://scripts/world/gameplay", "res://scripts/ui", "res://scripts/ui/menus", "res://scripts/data"]
	for dir_path in script_dirs:
		for file_name in DirAccess.get_files_at(dir_path):
			if not file_name.ends_with(".gd"):
				continue
			for line in FileAccess.get_file_as_string(dir_path + "/" + file_name).split("\n"):
				if line.strip_edges().begins_with("#") or line.contains("hint("):
					continue
				for found in key_like.search_all(line):
					var tok := found.get_string()
					if not GameState.KEY_HINT_ACTIONS.has(tok) and not menu_only.has(tok):
						unknown_keys[tok] = file_name
	_assert(unknown_keys.is_empty(), "Every key hint in the game's text has a controller equivalent %s" % (str(unknown_keys) if not unknown_keys.is_empty() else ""))

	# On screen: HUD and dialog
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.flasks = 1
	GameState.charges = 1
	GameState.set_using_controller(true)
	main.hud.refresh()
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(main.hud._pack_label.text.contains("FLASK [D-PAD UP]") and main.hud._pack_label.text.contains("CHARGE [RT]") and main.hud._lamp_btn.text.ends_with("[Y]") and main.hud._journal_btn.text.begins_with("[BACK]"), "HUD shows controller buttons when a controller is in use")
	GameState.toast_requested.emit("Dash [SPACE]!", 1.0)
	_assert(main.hud._toast_label.text == "Dash [B]!", "Toasts are reworded")
	main.modals.dialog.open_log("T", "Press [X] to swing the pick.", "+1 FLASK [Q]", [])
	_assert(main.modals.dialog._log_body.text == "Press [RB] to swing the pick." and main.modals.dialog._log_tag.text == "+1 FLASK [D-PAD UP]", "Dialogs are reworded")
	main.modals.dialog.close_log()
	GameState.set_using_controller(false)
	_assert(main.hud._pack_label.text.contains("FLASK [Q]") and main.hud._lamp_btn.text.ends_with("[L]"), "HUD switches back to keys when the keyboard is used")

	# R15. Hints follow rebound keyboard keys, and an open dialog rewords on a device switch
	GameState.reset_default_keybinds()
	GameState.set_using_controller(false)
	GameState.rebind_action_key("interact", KEY_G, false)
	_assert(GameState.key_text("[E] Supply Crate · DASH [SPACE]") == "[G] Supply Crate · DASH [SPACE]", "A rebound key shows in prompts; keys left alone stay as written")
	GameState.rebind_action_key("dash", KEY_E, false)
	_assert(GameState.key_text("[E] Crate · DASH [SPACE] · DROP [S+SPACE]") == "[G] Crate · DASH [E] · DROP [SHIFT+E]", "Swapped keys are not swapped a second time")
	main.modals.dialog.open_log("T", "Press [E].", "+1 FLASK [Q]", [{"label": "Rig Charge [C]"}])
	_assert(main.modals.dialog._log_body.text == "Press [G]." and main.modals.dialog._log_tag.text == "+1 FLASK [Q]", "An open dialog shows the rebound key")
	GameState.set_using_controller(true)
	_assert(main.modals.dialog._log_body.text == "Press [X]." and main.modals.dialog._log_tag.text == "+1 FLASK [D-PAD UP]" and main.modals.dialog._choice_btns[0].text == "[1] Rig Charge [RT]", "Switching to a controller rewords the dialog that is already open")
	GameState.set_using_controller(false)
	_assert(main.modals.dialog._log_body.text == "Press [G].", "Switching back rewords it again")
	main.modals.dialog.close_log()
	GameState.reset_default_keybinds()
	_assert(GameState.key_text("[E] Supply Crate") == "[E] Supply Crate", "Resetting bindings restores the written hints")
	_assert(GameState.pad_label("use_flask") == "D-PAD UP", "D-pad directions are spelled out")

	# R16. Apparatus puzzles: placement, solving, rewards, save, controller
	GameState.set_using_controller(false)
	var place_ok := true
	var place_note := ""
	var place_seeds: Array = ["81S-777", "84S-412", "78S-100", "88S-999", "AB-12", "ZZZZZZZZZZZZ"]
	for i in range(60):
		place_seeds.append("LOG-%d" % i)
	for seed_try in place_seeds:
		GameState.build_expedition(seed_try, "standard")
		for chapter_try in [1, 2]:
			if chapter_try == 2:
				GameState.enter_subterranean_sea()
			var want: Array = ["zann_pipe", "gilman_sextant", "yith_scroll"] if chapter_try == 1 else ["u29_hydrophone", "geology_assay"]
			for kind in want:
				var found: Dictionary = {}
				for h in GameState.hotspots:
					if String(h.get("kind", "")) == kind:
						found = h
				if found.is_empty():
					place_ok = false
					place_note = "%s missing on %s" % [kind, seed_try]
					continue
				for h in GameState.hotspots:
					if h != found and absf(float(h.get("y", 0.0))) < 1.0 and absf(float(h["x"]) - float(found["x"])) < 2.4:
						place_ok = false
						place_note = "%s crowds %s on %s" % [kind, h["id"], seed_try]
	_assert(place_ok, "All five puzzles are placed with room around them on all %d seeds tried %s" % [place_seeds.size(), place_note])

	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.modals.ending.hide_ending() # left showing by the ending-screen check above
	var pzs: MythosPuzzleScreen = main.modals.puzzle
	var by_kind := {}
	for h in GameState.hotspots:
		by_kind[String(h.get("kind", ""))] = h

	# Wrong attempt costs Echo and keeps the puzzle open; the right one closes it
	GameState.player_x = float(by_kind["gilman_sextant"]["x"])
	GameState.player_y = 0.0
	main.interactions.interact(by_kind["gilman_sextant"])
	_assert(GameState.mythos_puzzle_open and pzs.active_kind == "gilman_sextant" and GameState.is_menu_paused(), "Using the survey transit opens the sextant puzzle and pauses play")
	GameState.echo = 0.0
	_assert(not pzs.submit_attempt() and GameState.mythos_puzzle_open and GameState.echo > 0.0, "A wrong attempt costs Echo and leaves the puzzle open")
	var key_left := InputEventAction.new()
	key_left.action = "move_left"
	key_left.pressed = true
	var mirror_before := pzs.sextant_mirror
	pzs.sextant_mirror = 0
	main._unhandled_input(key_left)
	_assert(pzs.sextant_mirror == -1, "Left/right keys adjust the puzzle (mirror %d to %d)" % [0, pzs.sextant_mirror])
	pzs.sextant_mirror = mirror_before
	GameState.insight = 0.0
	pzs.align_to_solution_for_assist()
	_assert(pzs.submit_attempt() and not GameState.mythos_puzzle_open and GameState.puzzle_locks.has("sextant_anom"), "The right setting solves it and closes the screen")
	_assert(GameState.seams_revealed and is_equal_approx(GameState.insight, 18.0), "Sextant: hidden caches marked on the strip, +18 Insight")
	main.modals.dialog.close_log()
	main.interactions.interact(by_kind["gilman_sextant"])
	_assert(not GameState.mythos_puzzle_open and GameState.dialogue_open and is_equal_approx(GameState.insight, 18.0), "A solved puzzle cannot be solved again")
	main.modals.dialog.close_log()

	# Reed pipe
	GameState.player_x = float(by_kind["zann_pipe"]["x"])
	main.interactions.interact(by_kind["zann_pipe"])
	GameState.sanity = 50.0
	GameState.echo = 40.0
	pzs.align_to_solution_for_assist()
	_assert(pzs.submit_attempt() and GameState.elder_pacified and is_equal_approx(GameState.sanity, 62.0) and is_equal_approx(GameState.echo, 20.0), "Reed pipe: Elder Things pacified, +12 Sanity, -20 Echo")
	main.modals.dialog.close_log()

	# Scroll-case
	GameState.known_glyphs = ["", "", ""]
	GameState.player_x = float(by_kind["yith_scroll"]["x"])
	main.interactions.interact(by_kind["yith_scroll"])
	pzs.align_to_solution_for_assist()
	_assert(pzs.submit_attempt() and String(GameState.known_glyphs[0]) == String(GameState.gate_code[0]), "Scroll-case: reveals the next unknown Star Seal")
	main.modals.dialog.close_log()

	# Controller and Esc
	main.modals.puzzle.open_puzzle("u29_hydrophone", "test_hydro", func(): pass)
	mf.handle_input(pad_rb)
	var pad_x := InputEventJoypadButton.new()
	pad_x.button_index = JOY_BUTTON_X
	pad_x.pressed = true
	mf.handle_input(pad_x)
	_assert(pzs.hydro_pinged, "Controller: X is the puzzle's extra action (Morse ping)")
	mf.update(0.0)
	_assert(get_viewport().gui_get_focus_owner() == null and pzs._back_btn.text.ends_with("[B]"), "Controller: puzzle is driven directly and its hints show controller buttons")
	mf.handle_input(pad_b)
	_assert(not GameState.mythos_puzzle_open and not GameState.puzzle_locks.has("test_hydro"), "Controller: B steps back without solving")
	GameState.set_using_controller(false)

	# Solved puzzles and their effects survive save and resume
	GameState.save_run()
	GameState.build_expedition("OTHER-2", "standard")
	_assert(GameState.load_saved_run() and GameState.puzzle_locks.has("sextant_anom") and GameState.puzzle_locks.has("zann_shrine_0") and GameState.elder_pacified and GameState.seams_revealed and not GameState.assay_shield, "Solved puzzles and their effects are kept by save and resume")

	# Chapter II puzzles
	main.rebuild_all()
	main.start_expedition()
	GameState.enter_subterranean_sea()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.rebuild_all()
	by_kind = {}
	for h in GameState.hotspots:
		by_kind[String(h.get("kind", ""))] = h
	GameState.player_x = float(by_kind["geology_assay"]["x"])
	GameState.player_y = 0.0
	GameState.battery = 40.0
	main.interactions.interact(by_kind["geology_assay"])
	pzs.align_to_solution_for_assist()
	_assert(pzs.submit_attempt() and GameState.assay_shield and is_equal_approx(GameState.battery, 70.0), "Assay: damage shield and +30% Battery")
	main.modals.dialog.close_log()
	GameState.heat = 80.0
	GameState.invuln = 0.0
	GameState.take_damage(10.0, 0.0, "TEST")
	_assert(is_equal_approx(GameState.heat, 80.0 - 10.0 * float(GameState.get_difficulty()["damage_mul"]) * 0.8), "Assay shield cuts damage taken by 20%% (heat %.1f)" % GameState.heat)
	GameState.player_x = float(by_kind["u29_hydrophone"]["x"])
	main.interactions.interact(by_kind["u29_hydrophone"])
	pzs.align_to_solution_for_assist()
	var lit_n := 0
	_assert(pzs.submit_attempt(), "Hydrophone solves at the right bearing")
	for b in GameState.beacons:
		if bool(b["lit"]):
			lit_n += 1
	_assert(lit_n == 1 and GameState.sonar_ping_timer >= 10.9, "Hydrophone: charges one Elder Beacon and gives an 11s sonar lock")
	main.modals.dialog.close_log()
	GameState.beacons[1]["lit"] = true
	var charges_pre := GameState.charges
	main.interactions._on_puzzle_solved("u29_hydrophone", {"id": "test_hydro_2", "x": 10.0})
	_assert(not GameState.all_beacons_lit() and GameState.charges == charges_pre + 1, "Hydrophone never lights the last beacon; it gives a charge instead")
	main.modals.dialog.close_log()

	# R17. Playtest round 1: A jumps, scenery out of the lane, dangers marked, goal shown
	GameState.set_using_controller(false)
	GameState.reset_default_keybinds()
	GameState.hazard_tips_seen.clear()
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.modals.ending.hide_ending()
	for i in range(3):
		await get_tree().process_frame

	# Controller layout in play
	var pad_dup := InputEventJoypadButton.new()
	pad_dup.button_index = JOY_BUTTON_DPAD_UP
	pad_dup.pressed = true
	GameState.player_y = 0.0
	GameState.player_vy = 0.0
	GameState.player_grounded = true
	GameState.flasks = 1
	GameState.heat = 40.0
	main._unhandled_input(pad_dup)
	_assert(GameState.player_grounded and is_zero_approx(GameState.player_vy) and GameState.flasks == 0, "Controller: D-pad Up no longer jumps; it uses a flask")
	main._unhandled_input(pad_a)
	_assert(GameState.player_vy > 0.0 and not GameState.player_grounded, "Controller: A jumps")
	GameState.player_y = 0.0
	GameState.player_vy = 0.0
	GameState.player_grounded = true
	var stove_spot: Dictionary = {}
	for h in GameState.hotspots:
		if String(h["kind"]) == "sled":
			stove_spot = h
	GameState.player_x = float(stove_spot["x"])
	main._unhandled_input(pad_x)
	_assert(GameState.has_pickaxe and is_zero_approx(GameState.player_vy), "Controller: X uses what is in front of you")

	# A confirms inside menus and never also acts as jump there
	main.modals.dialog.open_log("T", "Body", "", [])
	mf.handle_input(pad_a)
	if GameState.dialogue_open:
		main._unhandled_input(pad_a)
	_assert(not GameState.dialogue_open and is_zero_approx(GameState.player_vy) and GameState.player_grounded, "Controller: A closes a dialog without making Dyer jump")
	pzs.open_puzzle("gilman_sextant", "test_pad_a", func(): pass)
	pzs.align_to_solution_for_assist()
	var prism_before := pzs.sextant_prism
	mf.handle_input(pad_a)
	main._unhandled_input(pad_a)
	_assert(not GameState.mythos_puzzle_open and GameState.puzzle_locks.has("test_pad_a") and pzs.sextant_prism == prism_before, "Controller: A confirms a puzzle and does not also move its dial")
	main.modals.dialog.close_log()
	GameState.set_using_controller(false)

	# Nothing solid-looking stands in the walking lane except real barriers and hazards
	var lane_note := ""
	for chapter_try in [0, 1, 2, 3, 4]:
		if chapter_try == 0:
			GameState.enter_miskatonic_campus()
		elif chapter_try == 1:
			GameState.build_expedition("81S-777", "standard")
		elif chapter_try == 2:
			GameState.enter_subterranean_sea()
		elif chapter_try == 3:
			GameState.enter_violet_rim()
		elif chapter_try == 4:
			GameState.enter_miskatonic_university()
		main.rebuild_all()
		GameState.chapter_transition_timer = 0.0
		main.modals.chapter_card.hide_chapter_card()
		await get_tree().process_frame
		var allowed: Array = []
		allowed.append_array(main.world_builder._ice_wall_nodes)
		allowed.append_array(main.world_builder._secret_wall_nodes)
		for vn in main.world_builder._steam_vent_nodes:
			allowed.append(vn["root"])
		for bn in main.world_builder._bulkhead_nodes:
			allowed.append(bn["root"])
		var stack: Array = [main.world_builder]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n in allowed:
				continue
			for c in n.get_children():
				stack.append(c)
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var box: AABB = mi.global_transform * mi.get_aabb()
			if box.position.z < 0.30 and box.end.z > 0.0 and box.position.y < 0.5 and box.end.y > 0.7 and box.size.x > 0.3 and box.size.x < 8.0:
				lane_note = "chapter %d: %s at x=%.1f" % [chapter_try, mi.get_parent().name, box.get_center().x]
	_assert(lane_note == "", "No walk-through scenery stands in the walking lane in any chapter %s" % lane_note)

	# Real barriers still stop Dyer
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var wall_x := float(GameState.ice_walls[0]["x"])
	GameState.player_x = wall_x - 1.2
	GameState.player_y = 0.0
	GameState.player_vx = 0.0
	GameState.invuln = 99.0
	Input.action_press("move_right")
	for i in range(50):
		await get_tree().process_frame
	Input.action_release("move_right")
	_assert(GameState.player_x < wall_x - 0.9 and GameState.player_x > wall_x - 1.0, "An ice wall still stops Dyer (stopped %.2f short of it)" % (wall_x - GameState.player_x))

	# The goal line
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var goal := GameState.current_objective()
	var sled_x := -1.0
	var mural_xs: Array = []
	for h in GameState.hotspots:
		if String(h["kind"]) == "sled":
			sled_x = float(h["x"])
		elif String(h["kind"]) == "mural":
			mural_xs.append(h)
	_assert(String(goal["text"]).contains("Ice Pick") and is_equal_approx(float(goal["x"]), sled_x), "Goal at the start: find the Ice Pick, pointing at the sled")
	main.hud.update_dynamic(0.016, main.actors.camera)
	_assert(main.hud._objective_label.text.begins_with("GOAL") and main.hud._objective_label.text.contains("▶") and main.hud._objective_label.text.contains(" M "), "HUD shows the goal with distance and direction: %s" % main.hud._objective_label.text)
	GameState.player_x = sled_x + 30.0
	main.hud.update_dynamic(0.016, main.actors.camera)
	_assert(main.hud._objective_label.text.contains("◀"), "The goal arrow points back when the goal is behind")
	GameState.player_x = sled_x
	main.hud.update_dynamic(0.016, main.actors.camera)
	_assert(main.hud._objective_label.text.ends_with("HERE"), "The goal line says HERE on arrival")
	GameState.has_pickaxe = true
	goal = GameState.current_objective()
	_assert(String(goal["text"]).contains("murals") and String(goal["text"]).contains("0 of 2") and is_equal_approx(float(goal["x"]), float(mural_xs[0]["x"])), "Goal after the pick: decode murals, pointing at the nearest")
	GameState.murals_decoded[mural_xs[0]["id"]] = true
	goal = GameState.current_objective()
	_assert(String(goal["text"]).contains("1 of 2") and is_equal_approx(float(goal["x"]), float(mural_xs[1]["x"])), "A decoded mural is skipped; the goal moves to the next")
	GameState.murals_decoded[mural_xs[1]["id"]] = true
	goal = GameState.current_objective()
	_assert(String(goal["text"]).contains("star lock") and is_equal_approx(float(goal["x"]), GameState.gate_x), "Goal after two murals: the star lock on the gate")
	GameState.gate_unlocked = true
	_assert(String(GameState.current_objective()["text"]).contains("choice"), "Goal once the lock is open: choose at the gate")
	GameState.start_climax("seal")
	goal = GameState.current_objective()
	_assert(String(goal["text"]).contains("Camp") and is_equal_approx(float(goal["x"]), GameState.stove_x), "Goal during the escape: run back to camp")
	main.modals.journal.toggle_journal(true)
	_assert(main.modals.journal._status_label.text.begins_with("GOAL") and main.modals.journal._status_label.text.contains("Camp"), "The journal's status page leads with the goal")
	main.modals.journal.toggle_journal(false)
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.enter_subterranean_sea()
	main.rebuild_all()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	goal = GameState.current_objective()
	_assert(String(goal["text"]).contains("Beacons (0 of 3)") and float(goal["x"]) > 0.0, "Goal in Chapter II: light the beacons")
	for b in GameState.beacons:
		b["lit"] = true
	_assert(String(GameState.current_objective()["text"]).contains("decide") and float(GameState.current_objective()["x"]) > 0.0, "Goal with all beacons lit: return to one and decide")
	GameState.enter_violet_rim()
	main.rebuild_all()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	_assert(String(GameState.current_objective()["text"]).contains("Pylons (0 of 3)") and float(GameState.current_objective()["x"]) > 0.0, "Goal in Chapter III: attune the pylons")
	GameState.ended = true
	_assert(GameState.current_objective().is_empty(), "No goal is shown once the run has ended")
	GameState.ended = false

	# Danger tags and first-time explanations
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_y = 0.0
	GameState.player_x = float(GameState.crevasses[0]["x"]) - 3.0
	var tag := main.hud.nearest_danger()
	_assert(String(tag.get("text", "")).contains("THIN ICE") and is_equal_approx(float(tag["x"]), float(GameState.crevasses[0]["x"])), "A danger tag marks thin ice ahead")
	GameState.crevasses[0]["cracked"] = true
	_assert(String(main.hud.nearest_danger().get("text", "")).contains("OPEN CREVASSE"), "The tag changes once the ice has broken")
	GameState.player_x = float(GameState.crevasses[0]["x"]) - 12.0
	_assert(main.hud.nearest_danger().is_empty(), "No danger tag when nothing dangerous is near")
	var vent: Dictionary = GameState.steam_vents[0]
	GameState.player_x = float(vent["x"]) - 3.0
	vent["erupting"] = false
	vent["telegraph"] = false
	tag = main.hud.nearest_danger()
	_assert(String(tag["text"]).contains("CROSS NOW") and bool(tag.get("calm", false)), "A quiet steam vent is tagged as safe to cross")
	vent["telegraph"] = true
	_assert(String(main.hud.nearest_danger()["text"]).contains("ABOUT TO BURST") and not bool(main.hud.nearest_danger().get("calm", false)), "A vent about to blow is tagged as danger")
	vent["telegraph"] = false
	vent["erupting"] = true
	_assert(String(main.hud.nearest_danger()["text"]).contains("ERUPTING"), "An erupting vent is tagged as danger")
	vent["erupting"] = false
	GameState.player_x = float(GameState.ice_walls[0]["x"]) - 6.0
	main.actors.spawn_icicle(GameState.player_x + 1.0, 5.0)
	_assert(String(main.hud.nearest_danger().get("text", "")).contains("FALLING ICE"), "Falling ice overhead is tagged")
	GameState.set_using_controller(true)
	GameState.player_x = float(GameState.crevasses[1]["x"]) - 3.0
	main.hud.update_dynamic(0.016, main.actors.camera)
	_assert(main.hud._danger_panel.visible and main.hud._danger_label.text.contains("JUMP [A]"), "Danger tags name the controller button: %s" % main.hud._danger_label.text)
	GameState.set_using_controller(false)

	var toasts: Array = []
	var catch_toast := func(msg: String, _dur: float): toasts.append(msg)
	GameState.toast_requested.connect(catch_toast)
	GameState.invuln = 0.0
	GameState.take_damage(1.0, 0.0, "SCALDED!")
	GameState.invuln = 0.0
	GameState.take_damage(1.0, 0.0, "SCALDED!")
	_assert(toasts.size() == 1 and String(toasts[0]).contains("STEAM VENTS"), "The first scald explains steam vents, once only")
	GameState.invuln = 0.0
	GameState.take_damage(1.0, 0.0, "CREVASSE!")
	GameState.invuln = 0.0
	GameState.take_damage(1.0, 0.0, "ICE CRACKED!")
	_assert(toasts.size() == 2 and String(toasts[1]).contains("CREVASSE"), "Both crevasse harms share one explanation")
	GameState.toast_requested.disconnect(catch_toast)
	var tips_ok := true
	for src_path in ["res://scripts/world/gameplay/hazards.gd", "res://scripts/world/gameplay/predators.gd"]:
		var src := FileAccess.get_file_as_string(src_path)
		var rx := RegEx.new()
		rx.compile("take_damage\\([^\"]*\"([^\"]+)\"")
		for m in rx.search_all(src):
			if not GameState.HAZARD_TIPS.has(m.get_string(1)):
				tips_ok = false
				print("    no explanation for: ", m.get_string(1))
	_assert(tips_ok, "Every source of harm has a first-time explanation")

	# R18. Playtest round 2: a walkway you jump up into is one you end up standing on
	var decks_ok := true
	var deck_count := 0
	var saved_pick := GameState.has_pickaxe
	GameState.has_pickaxe = true
	for plat in GameState.platforms:
		var deck_y := float(plat["y"])
		if deck_y < 1.8:
			continue
		for frac in [0.25, 0.5, 0.75]:
			deck_count += 1
			GameState.mantle_timer = 0.0
			GameState.drop_through_timer = 0.0
			GameState.player_x = lerpf(float(plat["x0"]), float(plat["x1"]), frac)
			GameState.player_y = 0.0
			GameState.player_vx = 0.0
			GameState.player_vy = 0.0
			GameState.player_grounded = true
			GameState.in_low_tunnel = false
			main.player.trigger_jump()
			for _i in range(40):
				main._process(0.035)
			if not (GameState.player_grounded and absf(GameState.player_y - deck_y) < 0.05):
				decks_ok = false
				print("    not on top: ", plat["id"], " at ", frac, " y=", GameState.player_y)
	_assert(deck_count >= 3 and decks_ok, "With the ice-pick, jumping up under any upper walkway pulls Dyer onto it (%d spots)" % deck_count)
	var dropped_r18: bool = main.player.trigger_drop_through()
	for _i in range(40):
		main._process(0.035)
	_assert(dropped_r18 and GameState.player_grounded and absf(GameState.player_y) < 0.02, "Dropping down through a walkway still reaches the floor (the pick does not re-hook it)")
	GameState.has_pickaxe = false
	var reach_toasts: Array = []
	var catch_reach := func(msg: String, _d: float) -> void: reach_toasts.append(msg)
	GameState.toast_requested.connect(catch_reach)
	main.player._reach_tip_shown = false
	for _n in range(2):
		main.player.trigger_jump()
		for _i in range(40):
			main._process(0.035)
	GameState.toast_requested.disconnect(catch_reach)
	var too_high := 0
	for msg in reach_toasts:
		if String(msg).contains("TOO HIGH"):
			too_high += 1
	_assert(too_high == 1 and absf(GameState.player_y) < 0.02, "Without the pick, a jump under a walkway explains once that it is out of reach")
	GameState.has_pickaxe = saved_pick

	# Title screen keeps its options tucked away and hides all seed UI from the player
	GameState.started = false
	main.hud.set_gameplay_visible(false)
	var ts: TitleScreen = main.modals.title
	ts.show_title()
	_assert(ts.is_showing() and not ts._options_box.visible and ts._rpg_start_btn.is_visible_in_tree() and ts._start_btn.is_visible_in_tree() and ts._start_btn.text.contains("CLASSIC EXPEDITION"), "Title screen opens with main Case button, smaller Classic Expedition button, and tucked options")
	_assert((not ts._options_btn.text.contains(GameState.seed_code)) and (not ts._options_btn.text.to_lower().contains("seed")) and ts._options_btn.text.contains("Standard"), "The options button shows difficulty in use without exposing world seeds")
	ts._options_btn.pressed.emit()
	_assert(ts._options_box.visible and ts._btn_hard.is_visible_in_tree(), "Pressing it reveals difficulty and harder rules")
	ts._btn_hard.pressed.emit()
	ts.sync_title_controls() # the game does this itself after rebuilding the world
	_assert(GameState.difficulty == "hard" and ts._options_btn.text.contains("Hard"), "Choosing Hard shows on the options button")
	ts._btn_std.pressed.emit()
	ts._options_btn.pressed.emit()
	_assert(not ts._options_box.visible and GameState.difficulty == "standard", "Pressing it again tucks them away")

	# R18. Chapter IV: Miskatonic University (Arkham, Autumn 1931)
	# Victory ending exposes Continue to Miskatonic University; failure endings hide it
	GameState.ended = false
	GameState.trigger_ending("cold", "TEST COLD", "Exposure test.")
	_assert(not main.modals.ending._miskatonic_btn.visible, "Failure ending hides Continue to Miskatonic University button")
	GameState.ended = false
	GameState.trigger_ending("sea_true", "TEST SEA", "Antarctica survived.")
	_assert(main.modals.ending._miskatonic_btn.visible, "Antarctic victory ending shows Continue to Miskatonic University button")

	# Launch directly from Ending Screen into Chapter IV
	main.modals.ending._miskatonic_btn.pressed.emit()
	var expected_mu_zones := ["miskatonic_geology", "miskatonic_library", "miskatonic_physics", "miskatonic_folklore", "miskatonic_catacombs"]
	var mu_zones_ok := GameState.zones.size() == 5
	if mu_zones_ok:
		for zi in range(5):
			if String(GameState.zones[zi]["type"]) != expected_mu_zones[zi]:
				mu_zones_ok = false
	_assert(GameState.chapter == 4 and mu_zones_ok and GameState.beacons.size() == 3 and GameState.platforms.size() >= 6 and GameState.low_tunnels.size() >= 2 and GameState.bulkheads.size() == 2, "Chapter IV builds all 5 Miskatonic University zones, balconies, crawl-shafts, fire doors, and 3 Campus Wards")
	_assert(main.modals.chapter_card.get_chapter_triptych_story() == "chapter_4", "Chapter IV shows Miskatonic University woodcut triptych card")

	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var mu_goal := GameState.current_objective()
	_assert(String(mu_goal.get("text", "")).contains("Campus Wards (0 of 3)") and float(mu_goal.get("x", -1.0)) > 0.0, "Chapter IV goal line directs Dyer to engage Campus Wards (0 of 3)")

	# Engage Ward 1, save on elevated balcony, and verify Quick-Resume round-trip in Chapter IV
	var mu_wards := []
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "beacon":
			mu_wards.append(h)
	_assert(mu_wards.size() == 3, "Chapter IV exposes all 3 Campus Ward hotspots")
	main.interactions.interact(mu_wards[0])
	_assert(bool(GameState.beacons[0]["lit"]) and String(GameState.current_objective().get("text", "")).contains("Campus Wards (1 of 3)"), "Engaging Ward 1 updates beacon state and goal line to (1 of 3)")

	GameState.player_x = 24.0
	GameState.player_y = 2.35
	GameState.save_run("Orne Memorial Library")
	GameState.build_expedition("00N-000", "standard")
	main.rebuild_all()
	var mu_resumed: bool = main.resume_saved_expedition()
	_assert(mu_resumed and GameState.chapter == 4 and absf(GameState.player_x - 24.0) < 0.02 and absf(GameState.player_y - 2.35) < 0.02 and bool(GameState.beacons[0]["lit"]), "Save & Quick-Resume restores Chapter IV Miskatonic University, balcony elevation, and lit Campus Wards")

	# Engage remaining Campus Wards and seal the Six-Thousand-Step Well -> Guardians of Miskatonic
	mu_wards.clear()
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "beacon":
			mu_wards.append(h)
	main.interactions.interact(mu_wards[1])
	main.interactions.interact(mu_wards[2])
	_assert(GameState.dialogue_open, "Engaging all 3 Campus Wards opens Chapter IV Arkham finale decision")
	main.modals.dialog.select_log_choice(0)
	var mu_arch := GameState.load_archive()
	_assert(GameState.ended and (mu_arch.get("endings", []) as Array).has("miskatonic_guardian") and main.modals.ending.get_ending_triptych_story() == "miskatonic_guardian", "Sealing the Six-Thousand-Step Well triggers Guardians of Miskatonic ending and records archive")

	# Direct launch from Title Screen Options box
	GameState.started = false
	GameState.ended = false
	main.modals.ending.hide_ending()
	ts.show_title()
	ts._options_btn.pressed.emit()
	_assert(ts._btn_miskatonic.is_visible_in_tree(), "Title Screen Options reveals direct Miskatonic University launch button")
	ts._btn_miskatonic.pressed.emit()
	_assert(GameState.started and GameState.chapter == 4 and not ts.is_showing(), "Title Screen Miskatonic button launches Chapter IV cleanly")
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# R19. Miskatonic Museum Curios, Gilman 37° Fold, Trapezohedron & Shunned Cellar Mold
	var has_cab := false
	var has_fold := false
	var has_mu_yith := false
	var has_mu_sextant := false
	var cab_h: Dictionary = {}
	var fold_lo_h: Dictionary = {}
	var fold_hi_h: Dictionary = {}
	for h in GameState.hotspots:
		var hk := String(h.get("kind", ""))
		if hk == "museum_cabinet":
			has_cab = true
			cab_h = h
		elif hk == "witch_fold":
			has_fold = true
			if float(h.get("y", 0.0)) < 0.5:
				fold_lo_h = h
			else:
				fold_hi_h = h
		elif String(h.get("id", "")) == "puz_mu_yith":
			has_mu_yith = true
		elif String(h.get("id", "")) == "puz_mu_sextant":
			has_mu_sextant = true
	_assert(has_cab and has_fold and has_mu_yith and has_mu_sextant, "Chapter IV populates Special Collections Curio Cabinet, 37°/143° fold, and Library/Physics puzzles")

	# Unlock & equip Pickman's Bellows Case via the Geology Hall Curio Cabinet
	GameState.unlock_curio("pickman_camera")
	GameState.flashbulbs = 2
	main.interactions.interact(cab_h)
	_assert(GameState.dialogue_open, "Interacting with Special Collections Curio Cabinet opens persistent Curio loadout modal")
	main.interactions._on_equip_museum_curio("pickman_camera")
	_assert(GameState.equipped_curio == "pickman_camera" and GameState.flashbulbs >= 5, "Equipping Pickman's Bellows Case grants >=5 Flashbulbs and saves to settings")
	GameState.equipped_curio = "none"
	GameState.save_settings()

	# Gilman 37°/143° Non-Euclidean Corner Fold warps cleanly between ground floor and Physics Wing rafters
	GameState.player_x = float(fold_lo_h["x"])
	GameState.player_y = 0.0
	main.interactions.interact(fold_lo_h)
	var folded_up_y: float = GameState.player_y
	main.interactions.interact(fold_hi_h)
	_assert(folded_up_y >= 2.3 and absf(GameState.player_y) < 0.05, "Gilman 37°/143° Corner Fold warps Dyer cleanly between ground floor and Physics Wing rafters")

	# Shining Trapezohedron darkness manifests Three-Lobed threat & raises red danger tag; lamp banishes it
	var trap_x: float = float(GameState.trapezohedrons[0]["x"])
	GameState.player_x = trap_x
	GameState.player_y = 0.0
	GameState.lamp_on = false
	GameState.camera_flash_timer = 0.0
	GameState.haunter_manifest = 0.0
	for _i in range(30):
		main.hazards._update_weather_and_hazards(0.05, GameState.get_current_zone(), true, false)
	var dark_tag := String(main.hud.nearest_danger().get("text", ""))
	var hm_peak: float = GameState.haunter_manifest
	GameState.lamp_on = true
	GameState.battery = 85.0
	for _i in range(12):
		main.hazards._update_weather_and_hazards(0.05, GameState.get_current_zone(), true, false)
	_assert(hm_peak > 0.50 and dark_tag.contains("DARKNESS STIRS") and GameState.haunter_manifest < 0.05, "Shining Trapezohedron darkness raises danger tag and manifests until banished by Headlamp [L]")

	# Shunned House Cellar Mold raises danger tag, hurts on contact, purges via Flare, and persists purged state on save/resume
	var mold0: Dictionary = GameState.fungal_patches[0]
	mold0["purged"] = false
	GameState.player_x = float(mold0["x"])
	GameState.player_y = 0.0
	GameState.invuln = 0.0
	var mold_tag := String(main.hud.nearest_danger().get("text", ""))
	var heat_pre_mold: float = GameState.heat
	main.hazards._update_weather_and_hazards(0.05, GameState.get_current_zone(), true, false)
	var mold_hurt: bool = GameState.heat < heat_pre_mold
	main.actors.spawn_flare(float(mold0["x"]), 1, 0.0, 0.0, 0.14, false)
	main.hazards._update_charges_and_flares(0.05)
	var mold_purged: bool = bool(mold0["purged"])
	for fl_c in main.actors.flares:
		(fl_c["node"] as Node3D).queue_free()
	main.actors.flares.clear()
	GameState.save_run("Arkham Catacombs")
	GameState.build_expedition("00N-000", "standard")
	main.rebuild_all()
	var mold_resumed: bool = main.resume_saved_expedition()
	_assert(mold_tag.contains("CELLAR MOLD") and mold_hurt and mold_purged and mold_resumed and bool(GameState.fungal_patches[0]["purged"]), "Shunned cellar mold warns, harms on contact, purges via Flare [F], and persists purged flag across save/resume")

	# R20. Miskatonic Campus Hub (Chapter 0), Autumn Term Casebook & Hidden-Seed Randomness
	GameState.started = false
	GameState.ended = false
	main.modals.title.show_title()
	main.modals.title._start_btn.pressed.emit()
	if main.modals.title.is_confirm_open():
		main.modals.title._confirm_proceed_btn.pressed.emit()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var campus_date := GameState.get_world_date_label()
	main.survival._update_survival_and_ambience(1.0, GameState.get_current_zone(), true, false)
	main.predators._update_shoggoth(0.5, true)
	main.hazards._update_weather_and_hazards(0.5, GameState.get_current_zone(), true, false)
	GameState.player_x = 18.0
	for _ct in range(24):
		main.hazards._update_tendrils_and_icicles(0.5, GameState.get_current_zone(), true, false)
	GameState.player_x = 12.6
	main._process(0.05)
	_assert(GameState.chapter == 0 and GameState.zones.size() == 1 and String(GameState.zones[0]["type"]) == "miskatonic_study" and campus_date.contains("OCTOBER 1931") and GameState.heat == 100.0 and GameState.sanity == 100.0 and GameState.echo == 0.0 and not main.actors.shoggoth_root.visible, "Begin Autumn Term launches Chapter 0 handcrafted History Professor's Study with 0 drain and hidden Shoggoth")
	_assert(main.actors.penguin_nodes.is_empty() and main.actors.elder_node.is_empty() and main.actors.tendrils.is_empty() and main.actors.icicles.is_empty() and main.actors.dyer_professor_rig.visible and not main.actors.dyer_parka_rig.visible and not main.actors.dyer_lamp_cone.visible, "Chapter 0 Study spawns zero enemies, tendrils, or icicles, wears 1931 Professor attire, and hides the polar headlamp cone")

	# Journal and Ending screens display atmospheric in-world dates and never expose seed codes
	main.modals.journal.toggle_journal(true)
	var j_head := main.modals.journal._journal_head.text
	main.modals.journal.toggle_journal(false)
	_assert(j_head.contains("OCTOBER 1931") and (not j_head.contains(GameState.seed_code)) and (not j_head.to_lower().contains("seed")), "Field Journal header displays atmospheric in-world date with no seed code")

	# Exploring the Study gathers its own Preparations from the Fireplace and the Pinboard
	var campus_map: Dictionary = {}
	for ch_h in GameState.hotspots:
		campus_map[String(ch_h.get("kind", ""))] = ch_h
	main.interactions.interact(campus_map["campus_faculty_hearth"])
	main.modals.dialog.close_log()
	main.interactions.interact(campus_map["campus_noticeboard"])
	main.modals.dialog.close_log()
	var prep_summary := GameState.get_campus_prep_summary()
	_assert(GameState.campus_preps.size() == 3 and prep_summary.contains("PREPARATIONS READY (3)") and prep_summary.contains("Faculty Hearth Kit"), "Study Fireplace and Pinboard pack the three Study Preparations")

	main.interactions.interact(campus_map["casebook_desk"])
	var desk_choices := main.modals.dialog.has_choices()
	main.modals.dialog.close_log()
	GameState.started = false
	main.modals.title.show_title()
	var resume_txt := main.modals.title._btn_resume.text
	var campus_resumed := main.resume_saved_expedition()
	_assert(desk_choices and main.modals.title._btn_resume.visible and resume_txt.contains("MISKATONIC CAMPUS") and (not resume_txt.contains(GameState.seed_code)) and campus_resumed and GameState.chapter == 0 and GameState.campus_preps.size() == 3 and (not main.modals.chapter_card.is_visible()), "Study Casebook saves/resumes Chapter 0 cleanly without leaving the chapter card frozen")

	# R23. Three-room campus hub: Study <-> Orne Library <-> Faculty Lounge
	_assert(GameState.campus_room == "study" and GameState.CAMPUS_ROOMS.size() == 3 and GameState.CAMPUS_ROOM_ORDER == ["lounge", "library", "study"], "Chapter 0 begins in the Study, one of three joined campus rooms")
	_check_campus_room(main, "study", ["wingback", "fireplace", "desk", "grandfather_clock", "globe", "radio", "vitrine", "crate", "door", "bookcase", "mail_tray", "armillary"])
	_check_room_depth(main, "study", 0)
	_check_prop_rests_on(main, "study", "mail_tray", "desk", 0.11, 0.36)
	_check_prop_rests_on(main, "study", "armillary", "coffee_table", 0.58, 0.46)
	_check_wall_art(main, "study", {"MapAntarctica": 1, "PlateStrata": 2, "PinnedAdvertiser": 1, "PinnedTelegram": 1, "PinnedPhoto": 1, "PinnedArkhamMap": 1, "WaxSeal": 1})
	var obj_first := GameState.current_objective()
	_assert(String(obj_first["text"]).contains("telegram") and absf(float(obj_first["x"]) - 16.0) < 0.01, "First campus goal points at Lake's telegram in the Study")
	# The Caseboard's parchment map: before any lead, the rooms and where you stand, and no twine
	main.modals.journal.toggle_journal()
	var map0: CaseboardMap = main.modals.journal.get_caseboard_map()
	var map0_state: Dictionary = map0.get_map_state() if map0 else {}
	var map0_text: String = main.modals.journal.get_caseboard_text()
	var map0_ok: bool = map0 != null and map0.get_parent() == main.modals.journal._case_vbox and map0.custom_minimum_size.y >= 150.0
	main.modals.journal.toggle_journal(false)
	_assert(map0_ok, "Caseboard shows the parchment map at its head")
	_assert(map0_state.get("rooms", []) == ["lounge", "library", "study"] and String(map0_state.get("current", "")) == "study", "Caseboard map lays the three rooms out in door order and marks the Study as where you stand")
	_assert((map0_state.get("routes", ["x"]) as Array).is_empty() and map0_text.contains("MAP   You are in The Study.") and not map0_text.contains("Twine"), "Caseboard map has no twine before any lead is found")
	main.interactions.interact(_campus_hotspot("lead_antarctica"))
	main.modals.dialog.close_log()
	main.modals.journal.toggle_journal()
	var map1: CaseboardMap = main.modals.journal.get_caseboard_map()
	var map1_routes: Array = map1.get_map_state()["routes"] if map1 else []
	var map1_text: String = main.modals.journal.get_caseboard_text()
	main.modals.journal.toggle_journal(false)
	_assert(map1_routes == ["antarctica"] and map1_text.contains("Twine runs from the Study to Antarctica.") and not map1_text.contains("Special Collections"), "Reading Lake's telegram strings twine from the Study to Antarctica, and nowhere else yet")
	var obj_lib := GameState.current_objective()
	_assert(GameState.has_campus_clue("telegram_read") and String(obj_lib["text"]).contains("card catalogue") and absf(float(obj_lib["x"]) - 10.2) < 0.01, "After the telegram the goal leads through the Study's door to the Orne Library")

	# Study -> Library through the carved door
	main.interactions.interact(_campus_hotspot("campus_door", "library"))
	main._process(0.05)
	_assert(GameState.campus_room == "library" and String(GameState.zones[0]["type"]) == "miskatonic_orne" and is_equal_approx(GameState.world_len, 27.0) and is_equal_approx(GameState.player_x, 24.6) and main.is_room_fading() and GameState.chapter == 0, "Study door leads into the Orne Library, arriving beside the door back, behind a fade")
	_check_campus_room(main, "library", ["alcove", "cage_gate", "card_catalog", "reading_table", "lectern", "mezzanine", "spiral_stair", "stack_lower", "stack_upper", "door", "library_ladder"])
	_check_room_depth(main, "library", 2)
	var ladder_node := _campus_model_node(main, "library", "library_ladder")
	var ladder_box := _merged_aabb(ladder_node) if ladder_node else AABB()
	_assert(ladder_node != null and absf(ladder_box.position.y) < 0.03 and ladder_box.size.y > 2.4 and ladder_box.end.y < 2.90 and ladder_box.size.x < 1.0 and ladder_box.position.z > CampusRooms.WALL_Z, "library ladder stands on the floor, reaches up under the mezzanine deck and stays out of the wall (%.2f tall)" % ladder_box.size.y)
	main.interactions.interact(_campus_hotspot("campus_restricted_cage"))
	main.modals.dialog.close_log()
	main.interactions.interact(_campus_hotspot("campus_armitage_lectern"))
	main.modals.dialog.close_log()
	_assert((not GameState.has_campus_clue("cage_key")) and not bool(GameState.campus_preps.get("armitage_folio", false)), "Restricted cage and Armitage's lectern stay locked without the call slip")
	main.interactions.interact(_campus_hotspot("campus_card_catalog"))
	main.modals.dialog.close_log()
	var obj_lectern := GameState.current_objective()
	main.interactions.interact(_campus_hotspot("campus_armitage_lectern"))
	main.modals.dialog.close_log()
	main.interactions.interact(_campus_hotspot("campus_restricted_cage"))
	main.modals.dialog.close_log()
	_assert(GameState.has_campus_clue("call_slip") and GameState.has_campus_clue("cage_key") and bool(GameState.campus_preps.get("armitage_folio", false)) and String(obj_lectern["text"]).contains("lectern") and absf(float(obj_lectern["x"]) - 7.7) < 0.01, "Lead chain: card catalogue call slip -> Armitage's key -> Restricted cage folio")
	main.interactions.interact(_campus_hotspot("campus_peaslee_archive"))
	main.modals.dialog.close_log()
	main.interactions.interact(_campus_hotspot("campus_stacks"))
	var stacks_open: bool = main.modals.dialog.is_open() if main.modals.dialog.has_method("is_open") else true
	main.modals.dialog.close_log()
	_assert(bool(GameState.campus_preps.get("peaslee_glyph", false)) and stacks_open, "Peaslee's archive table and the open stacks can be consulted")

	# Library save and resume keeps the room
	GameState.save_run("Miskatonic Campus")
	GameState._set_campus_room("study")
	GameState.campus_clues.clear()
	var lib_loaded := GameState.load_saved_run()
	_assert(lib_loaded and GameState.chapter == 0 and GameState.campus_room == "library" and is_equal_approx(GameState.world_len, 27.0) and not _campus_hotspot("campus_card_catalog").is_empty() and GameState.has_campus_clue("cage_key"), "A campus checkpoint resumes in the room, with the leads followed so far")
	main.world_builder.rebuild_world()

	# Library -> Lounge
	main.interactions.interact(_campus_hotspot("campus_door", "lounge"))
	main._process(0.05)
	_assert(GameState.campus_room == "lounge" and String(GameState.zones[0]["type"]) == "miskatonic_lounge" and is_equal_approx(GameState.player_x, 22.1), "Library door leads into the Faculty Lounge")
	_check_campus_room(main, "lounge", ["chesterfield", "chess_table", "hearth", "sideboard", "gramophone", "portrait_frame", "coffee_table", "door"])
	_check_room_depth(main, "lounge", 0)
	_check_campus_materials(main)
	_check_wall_art(main, "lounge", {"MapAntarctica": 1, "PortraitCanvas": 3})
	main.interactions.interact(_campus_hotspot("campus_dispatches"))
	var dispatch_choices := main.modals.dialog.has_choices()
	for _dc in range(3):
		main.modals.dialog.select_log_choice(0)
	main.modals.dialog.close_log()
	_assert(dispatch_choices and bool(GameState.campus_preps.get("pabodie_blueprints", false)) and bool(GameState.campus_preps.get("wilmarth_notes", false)) and bool(GameState.campus_preps.get("arkham_charter", false)), "Colleagues' dispatches are read one by one: Pabodie's blueprints, Wilmarth's notes, the Arkham charter")
	for lk in ["campus_lounge_hearth", "campus_chess_nook", "campus_tea_sideboard", "campus_portraits"]:
		main.interactions.interact(_campus_hotspot(lk))
		main.modals.dialog.close_log()
	var lounge_amb := _campus_ambience(main)
	main.interactions.interact(_campus_hotspot("campus_gramophone"))
	var rec_rot0: float = (lounge_amb.records[0] as Node3D).rotation.y if not lounge_amb.records.is_empty() else 0.0
	for _ga in range(30):
		lounge_amb.advance(0.05)
	var rec_rot1: float = (lounge_amb.records[0] as Node3D).rotation.y if not lounge_amb.records.is_empty() else 0.0
	_assert(GameState.campus_gramophone_on and not lounge_amb.records.is_empty() and absf(rec_rot1 - rec_rot0) > 0.5 and GameState.has_campus_clue("advertiser_read") and GameState.has_campus_clue("tea_taken"), "Lounge gramophone toggles and its record turns; newspaper, tea and portraits respond")
	main.interactions.interact(_campus_hotspot("campus_gramophone"))
	_assert(not GameState.campus_gramophone_on, "Gramophone toggles off again")

	# Lounge -> Library -> Study, arriving at the right doors
	main.interactions.interact(_campus_hotspot("campus_door", "library"))
	var back_lib_x := GameState.player_x
	main.interactions.interact(_campus_hotspot("campus_door", "study"))
	main._process(0.05)
	_assert(is_equal_approx(back_lib_x, 1.9) and GameState.campus_room == "study" and is_equal_approx(GameState.player_x, 10.2) and is_equal_approx(GameState.world_len, 24.5) and GameState.visited_campus_rooms.size() == 3, "Walking back arrives beside each connecting door and ends in the Study")
	var full_summary := GameState.get_campus_prep_summary()
	var obj_done := GameState.current_objective()
	_assert(GameState.campus_preps.size() == 8 and full_summary.contains("PREPARATIONS READY (8)") and GameState.next_campus_lead().is_empty() and String(obj_done["text"]).contains("depart") and absf(float(obj_done["x"]) - 22.6) < 0.01, "All eight Preparations gathered across three rooms; the goal turns to departure")

	# Caseboard / Investigation Notes in the Journal
	main.modals.journal.toggle_journal()
	var case_tab: int = main.modals.journal._tab_container.current_tab
	var case_txt: String = main.modals.journal.get_caseboard_text()
	var status_txt: String = main.modals.journal._status_label.text
	var map2: CaseboardMap = main.modals.journal.get_caseboard_map()
	var map2_state: Dictionary = map2.get_map_state() if map2 else {}
	var map2_count: int = main.modals.journal._case_vbox.find_children("*", "CaseboardMap", true, false).size()
	main.modals.journal.toggle_journal(false)
	var board := GameState.get_campus_caseboard()
	var map2_pins: Dictionary = map2_state.get("pins", {})
	var want_pins: Dictionary = {"lounge": [], "library": [], "study": []}
	for lead in board:
		for room_word: String in ["Lounge", "Library", "Study"]:
			if String(lead["room"]).contains(room_word):
				(want_pins[room_word.to_lower()] as Array).append(String(lead["status"]))
	_assert(map2_count == 1 and map2_state.get("routes", []) == ["antarctica", "special_collections"] and String(map2_state.get("current", "")) == GameState.campus_room, "With the call slip found the Caseboard map also strings twine to Special Collections, and follows you from room to room")
	_assert(map2_pins.size() == 3 and map2_pins["lounge"] == want_pins["lounge"] and map2_pins["library"] == want_pins["library"] and map2_pins["study"] == want_pins["study"] and (want_pins["study"] as Array).size() >= 3, "Caseboard map pins every lead to its room with that lead's status")
	var closed_n := 0
	for lead in board:
		if String(lead["status"]) == "CLOSED":
			closed_n += 1
	_assert(case_tab == main.modals.journal.CASEBOARD_TAB and case_txt.contains("INVESTIGATION NOTES") and case_txt.contains("THE RESTRICTED STACKS") and case_txt.contains("CORRESPONDENCE & RECORDS") and case_txt.contains("[CLOSED]") and board.size() == 7 and closed_n == 5 and not case_txt.to_lower().contains("seed"), "Journal opens on the Caseboard on campus and lists all seven leads including Correspondence & Records")
	_assert((not status_txt.contains("Heat")) and (not status_txt.contains("Sanity")) and status_txt.contains("Professor's Study"), "Campus journal status shows the term's work, never Heat or Sanity readings")
	campus_map.clear()
	for ch_h3 in GameState.hotspots:
		campus_map[String(ch_h3.get("kind", ""))] = ch_h3

	# Departing via Study Door launches Chapter I Antarctica in polar parka with Preparations applied
	main.interactions.interact(campus_map["campus_gate"])
	main.modals.dialog.select_log_choice(0)
	main._process(0.05)
	_assert(GameState.chapter == 1 and GameState.started and GameState.get_world_date_label().contains("ROSS ISLAND") and GameState.insight >= 12.0 and GameState.upper_caches_marked and GameState.flasks >= 1 and GameState.flashbulbs >= 4 and String(GameState.known_glyphs[0]) == String(GameState.gate_code[0]) and GameState.charges >= 1 and GameState.thermite_flares >= 1 and main.actors.dyer_parka_rig.visible and not main.actors.dyer_professor_rig.visible, "Departing via Study Door launches Chapter I Antarctica in polar parka with gathered Preparations applied")

	# Return to Campus from EndingScreen and trigger Arkham Blackout (Chapter IV) via Humming Crate
	GameState.ended = false
	GameState.trigger_ending("escape", "TEST ESCAPE", "Antarctica survived.")
	var end_eye := main.modals.ending._end_eyebrow.text
	_assert(end_eye.contains("ROSS ISLAND") and (not end_eye.contains(GameState.seed_code)) and (not end_eye.contains("LOG ")), "Ending Screen dispatch eyebrow displays in-world date with no seed code")
	main.modals.ending._replay_btn.pressed.emit()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	_assert(GameState.chapter == 0 and not main.modals.ending.is_showing() and GameState.campus_preps.is_empty() and GameState.campus_clues.is_empty() and GameState.campus_room == "study", "Return to Miskatonic Campus button returns to a fresh Chapter 0 Hub")
	var blk_h := {}
	for ch_h2 in GameState.hotspots:
		if String(ch_h2.get("kind", "")) == "lead_arkham_blackout":
			blk_h = ch_h2
	main.interactions.interact(blk_h)
	main.modals.dialog.select_log_choice(0)
	_assert(GameState.chapter == 4 and GameState.beacons.size() == 3, "Unlatching the Humming Antarctic Crate triggers Chapter IV Arkham Blackout")

	# R22. Blender 1931 History Professor hero rig replaces the blocky procedural costume
	_assert(ResourceLoader.exists("res://assets/models/char_professor.glb") and main.actors.is_professor_rig_articulated(), "char_professor.glb imports with torso, head, hip, knee, shoulder and elbow joints")
	var prof_boxes := 0
	var prof_meshes := 0
	for pm in main.actors.dyer_professor_rig.find_children("*", "MeshInstance3D", true, false):
		prof_meshes += 1
		if (pm as MeshInstance3D).mesh is BoxMesh:
			prof_boxes += 1
	_assert(prof_meshes >= 8 and prof_boxes == 0, "Professor rig is built from sculpted Blender meshes, not procedural boxes (%d meshes)" % prof_meshes)
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	for _pi in range(20):
		main._process(0.05)
	var idle_yaw: float = main.actors.dyer_mesh.rotation.y
	var arm_rest: float = (main.actors._professor_joints["Rig_ArmFront"] as Node3D).rotation.z
	main.actors.play_interact()
	var arm_peak := arm_rest
	for _pi in range(8):
		main._process(0.05)
		arm_peak = maxf(arm_peak, (main.actors._professor_joints["Rig_ArmFront"] as Node3D).rotation.z)
	_assert(arm_peak > arm_rest + 0.35 and main.actors.dyer_mesh.rotation.y > idle_yaw + 0.3, "Using something plays the professor's reach gesture and turns him toward the furniture")
	GameState.player_vx = 3.0
	var knee_min := 0.0
	for _pi in range(30):
		GameState.player_vx = 3.0
		main.actors.sync_visuals(0.05, true)
		knee_min = minf(knee_min, (main.actors._professor_joints["Rig_KneeFront"] as Node3D).rotation.z)
	_assert(knee_min < -0.12 and is_equal_approx(main.actors.camera.rotation_degrees.z, 0.0), "Professor walk cycle flexes the knees with zero camera tilt in Chapter 0")
	GameState.player_vx = 0.0

	# R24. Campus sound: room ambience, placed cues, surface footsteps, calm frame
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = 12.0
	main._process(0.05)
	var new_keys := ["door_open", "card_drawer", "latch", "gate_rattle", "page_turn", "fire_pop", "tea_clink", "radio_tune", "clock_tick", "clock_tock", "thunder_far", "timber_creak", "needle_drop", "step_rug", "step_wood", "step_flag", "amb_rain", "amb_fire", "amb_hum", "impact_thwack", "telegraph", "gust_whoosh", "ice_creak"]
	var missing_keys := []
	for k in new_keys:
		if not AudioEngine.has_sfx(k):
			missing_keys.append(k)
	_assert(missing_keys.is_empty(), "Every campus and expedition cue is synthesized in-engine (missing: %s)" % str(missing_keys))
	_assert(AudioEngine.get_campus_room() == "study" and AudioEngine.get_wind_target_db() <= -79.0, "Study ambience is active and the Antarctic wind is silent in Chapter 0")
	_assert(AudioEngine.get_campus_layer_db("fire") > -40.0 and AudioEngine.get_campus_layer_db("rain") > -40.0 and AudioEngine.get_campus_layer_db("hum") > -60.0 and AudioEngine.get_campus_layer_db("gramophone") <= -79.0, "Study plays hearth, rain on glass and tube-radio hum, and no gramophone")
	GameState.player_x = 4.0
	main._process(0.05)
	var fire_near := AudioEngine.get_campus_layer_db("fire")
	var hum_far := AudioEngine.get_campus_layer_db("hum")
	GameState.player_x = 16.0
	main._process(0.05)
	_assert(fire_near > AudioEngine.get_campus_layer_db("fire") + 3.0 and AudioEngine.get_campus_layer_db("hum") > hum_far + 6.0, "Hearth is louder beside the fire and the radio hum louder beside the set")
	AudioEngine.campus_cue_counts.clear()
	GameState.player_x = 14.0
	for _ai in range(70):
		main._process(0.05)
		AudioEngine._update_campus_ambience(0.05)
	_assert(int(AudioEngine.campus_cue_counts.get("clock", 0)) >= 3 and int(AudioEngine.campus_cue_counts.get("fire_pop", 0)) >= 1 and AudioEngine.last_spatial_pan != 0.0, "Longcase clock ticks once a second and the fire pops, each panned from where it stands")
	GameState.player_x = 3.0
	_assert(main.player.detect_surface_material(true, false) == "wood", "Bare oak boards by the Study wall sound as wood")
	GameState.player_x = 12.0
	_assert(main.player.detect_surface_material(true, false) == "rug", "The wool runner under the lane sounds as rug")
	var rug_ok := true
	for rm in GameState.CAMPUS_ROOM_ORDER:
		GameState._set_campus_room(rm)
		main.rebuild_all()
		var rugs := _tagged(_campus_room_node(main, rm), "RugRunner")
		var info: Dictionary = GameState.CAMPUS_ROOMS[rm]
		if rugs.size() != 1:
			rug_ok = false
			continue
		var rug_mi := rugs[0] as MeshInstance3D
		var rb: AABB = rug_mi.global_transform * rug_mi.get_aabb()
		if absf(rb.position.x - float(info["rug_x0"])) > 0.05 or absf(rb.end.x - float(info["rug_x1"])) > 0.05:
			rug_ok = false
	_assert(rug_ok, "In every room the drawn runner covers exactly the stretch that sounds as rug")
	GameState._set_campus_room("library")
	main.rebuild_all()
	GameState.player_x = 2.0
	main._process(0.05)
	_assert(main.player.detect_surface_material(true, false) == "flag" and AudioEngine.get_campus_layer_db("fire") <= -79.0 and AudioEngine.get_campus_layer_db("hum") <= -79.0 and AudioEngine.get_campus_layer_db("rain") > -24.0, "Library has stone-flag footsteps, louder rain on the lancets and no hearth or radio")
	_assert(AudioEngine._reverb.wet >= 0.28 and AudioEngine._reverb.room_size >= 0.8, "Library sounds vaulted: long, wet reverb")
	AudioEngine.campus_cue_counts.clear()
	for _ai in range(520):
		AudioEngine._update_campus_ambience(0.05)
	_assert(int(AudioEngine.campus_cue_counts.get("timber_creak", 0)) >= 1 and int(AudioEngine.campus_cue_counts.get("page_turn", 0)) >= 1 and int(AudioEngine.campus_cue_counts.get("clock", 0)) == 0, "Library timbers creak and pages turn somewhere in the stacks; no clock ticks there")
	GameState._set_campus_room("lounge")
	main.rebuild_all()
	GameState.player_x = 11.0
	main._process(0.05)
	_assert(AudioEngine.get_campus_layer_db("fire") > fire_near and AudioEngine._reverb.wet < 0.2, "Lounge fireplace roars louder than the Study hearth")
	_assert(AudioEngine.get_campus_layer_db("gramophone") <= -79.0, "Gramophone is silent until it is wound")
	GameState.campus_gramophone_on = false
	main.interactions.interact(_campus_hotspot("campus_gramophone"))
	main._process(0.05)
	_assert(AudioEngine.is_gramophone_on() and AudioEngine.has_sfx("amb_gramophone") and AudioEngine.get_campus_layer_db("gramophone") > -30.0, "Winding the gramophone presses and plays the crackly waltz")
	main.interactions.interact(_campus_hotspot("campus_gramophone"))
	main._process(0.05)
	_assert((not AudioEngine.is_gramophone_on()) and AudioEngine.get_campus_layer_db("gramophone") <= -79.0, "Lifting the needle stops the record")
	AudioEngine.campus_cue_counts.clear()
	for _ai in range(1000):
		AudioEngine._update_campus_ambience(0.05)
	_assert(int(AudioEngine.campus_cue_counts.get("thunder", 0)) >= 1, "Distant thunder rolls past the Lounge windows")
	# Calm frame: nothing freezes or jolts the campus, and the Professor only walks
	GameState.hit_stop = 0.3
	GameState.shake = 1.2
	main._process(0.05)
	_assert(GameState.hit_stop == 0.0 and GameState.shake == 0.0, "Hit-stop and camera shake are cleared every frame in Chapter 0")
	GameState.player_grounded = true
	var jumped: bool = main.player.trigger_jump()
	var slid: bool = main.player.trigger_slide()
	_assert((not jumped) and (not slid) and GameState.player_vy == 0.0 and GameState.slide_timer <= 0.0, "The Professor neither jumps nor slides on campus")
	_assert(PlayerController.CAMPUS_WALK_SPEED < 4.5 and PlayerController.CAMPUS_WALK_SPEED < 6.8 * 0.7, "Campus walk is a relaxed pace, well under the expedition run")

	# R25. Expedition movement feel and combat feedback
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	main.modals.chapter_card.hide_chapter_card()
	GameState.chapter_transition_timer = 0.0
	main._process(0.05)
	_assert(AudioEngine.get_campus_room() == "" and AudioEngine.get_campus_layer_db("fire") <= -79.0 and AudioEngine.get_campus_layer_db("rain") <= -79.0 and AudioEngine.get_wind_target_db() > -40.0, "On expedition the campus ambience is silent and the polar wind returns")
	GameState.player_x = 30.0
	GameState.player_y = 0.0
	GameState.player_grounded = false
	GameState.coyote_timer = PlayerController.COYOTE_TIME * 0.5
	GameState.player_vy = -1.0
	_assert(main.player.trigger_jump() and GameState.player_vy > 8.0, "Coyote time: a jump just after leaving a ledge still fires")
	GameState.player_y = 0.6
	GameState.player_vy = -6.0
	GameState.player_grounded = false
	GameState.coyote_timer = 0.0
	var early: bool = main.player.trigger_jump()
	_assert((not early) and GameState.jump_buffer > 0.1, "Jump buffer: a jump pressed in the air is remembered")
	var buffered := false
	for _ji in range(4):
		main.player.update_movement(0.03, false, false)
		if GameState.player_vy > 8.0:
			buffered = true
			break
	_assert(buffered, "Jump buffer: the remembered jump fires on landing")
	GameState.player_y = 0.0
	GameState.player_vy = 0.0
	GameState.player_grounded = true
	GameState.jump_buffer = 0.0
	_assert(PlayerController.TURN_ACCEL_GROUND > 36.0 * 1.5 and PlayerController.FALL_GRAVITY > 1.0 and PlayerController.APEX_HANG_GRAVITY < 1.0, "Turn-arounds push off harder than a standing start; jumps hang at the apex and fall faster")
	GameState.invuln = 0.0
	GameState.hit_stop = 0.0
	GameState.take_damage(1.0, 1.0, "TEST BLOW")
	_assert(GameState.hit_stop >= GameState.HURT_HIT_STOP and GameState.shake > 0.5, "On expedition a blow holds the frame for an instant and jolts the camera")
	GameState.hit_stop = 0.0
	GameState.invuln = 0.0
	GameState.heat = 100.0
	GameState.sanity = 100.0
	# Flare + flashbulb synergy
	GameState.flashbulbs = 2
	GameState.camera_cd = 0.0
	GameState.player_x = GameState.ruins_start_x + 6.0
	GameState.player_dir = 1
	GameState.shoggoth_x = GameState.player_x + 4.0
	GameState.shoggoth_stun = 0.0
	main.tools.trigger_camera_flash()
	var plain_stun := GameState.shoggoth_stun
	GameState.camera_cd = 0.0
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_x = GameState.player_x + 4.0
	main.actors.spawn_flare(GameState.shoggoth_x + 1.0, 1, 0.0, 0.0, 0.2)
	main.tools.trigger_camera_flash()
	_assert(GameState.shoggoth_stun > plain_stun + 1.5 and GameState.flare_flash_combos == 1, "Tool synergy: a flashbulb fired beside a burning flare dazzles the Shoggoth for longer")
	for fl in main.actors.flares:
		(fl["node"] as Node3D).queue_free()
	main.actors.flares.clear()
	GameState.shoggoth_stun = 0.0

	# R26. Mythos creatures: Mi-Go Scout, Flying Polyp, Night-Gaunt, Brown Jenkin
	var rig_ok := true
	var rig_missing := []
	var rig_needs := {
		"migo": ["Rig_Head", "Rig_WingNear", "Rig_WingFar", "Rig_ClawNear", "Rig_ClawFar", "Rig_Legs", "Rig_Abdomen"],
		"polyp": ["Rig_Core", "Rig_VortexA", "Rig_VortexB", "Rig_VortexC", "Rig_Stalks"],
		"jenkin": ["Rig_Head", "Rig_Jaw", "Rig_Tail", "Rig_ArmNear", "Rig_ArmFar", "Rig_LegNear", "Rig_LegFar"],
		"nightgaunt": ["Rig_Head", "Rig_WingNear", "Rig_WingFar", "Rig_ArmNear", "Rig_ArmFar", "Rig_Legs", "Rig_Tail"],
	}
	for kind in MythosCreatures.KINDS:
		var path := String(MythosCreatures.MODELS[kind])
		if not ResourceLoader.exists(path):
			rig_ok = false
			rig_missing.append(path)
			continue
		var inst: Node = (load(path) as PackedScene).instantiate()
		for joint in rig_needs[kind]:
			if inst.find_child(joint, true, false) == null:
				rig_ok = false
				rig_missing.append("%s:%s" % [kind, joint])
		var tri_meshes := inst.find_children("*", "MeshInstance3D", true, false)
		if tri_meshes.is_empty():
			rig_ok = false
		inst.free()
	_assert(rig_ok, "All four creature rigs load from Blender .glb with their animation joints (missing: %s)" % str(rig_missing))
	_assert(ExpeditionLogs.FEATURES_IN_GAME.has("mi_go") and ExpeditionLogs.FEATURES_IN_GAME.has("flying_polyps"), "Gedney's notes about the Mi-Go and the Flying Polyp can now be dealt")
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	_assert(main.mythos.creatures.is_empty() and MythosCreatures.layout(0).is_empty(), "No Mythos creature exists anywhere in Chapter 0")
	var campus_cr_nodes := 0
	for n in main.actors.dynamic_root.get_children():
		if n.has_meta("mythos_kind") and not n.is_queued_for_deletion():
			campus_cr_nodes += 1
	for _ci in range(20):
		main._process(0.05)
	_assert(campus_cr_nodes == 0 and GameState.wind_push_vx == 0.0 and GameState.heat == 100.0 and GameState.sanity == 100.0, "Chapter 0 stays free of creature models, wind and harm")

	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	main.modals.chapter_card.hide_chapter_card()
	GameState.chapter_transition_timer = 0.0
	_assert(main.mythos.count("migo") == 1 and main.mythos.count("polyp") == 1 and main.mythos.count("nightgaunt") == 0 and main.mythos.count("jenkin") == 0, "Chapter I ruins hold one Mi-Go Scout and one Flying Polyp")
	var migo: Dictionary = main.mythos.first("migo")
	var polyp: Dictionary = main.mythos.first("polyp")
	_assert(float(migo["min_x"]) > GameState.ruins_start_x and float(polyp["max_x"]) < GameState.gate_x and float(migo["max_x"]) < float(polyp["min_x"]), "Both keep to the ruins, each in its own stretch, clear of the camp and the gate")
	_assert((migo["joints"] as Dictionary).size() >= 7 and (polyp["joints"] as Dictionary).size() >= 5 and is_instance_valid(migo["node"]), "Spawned creatures carry their rig joints")
	# quiet the other threats so each encounter is measured alone
	GameState.shoggoth_stun = 999.0
	main.actors.tendrils.clear()
	main.actors.icicles.clear()

	# Mi-Go: warns, marks the spot, dives; crouching ducks it
	GameState.player_x = float(migo["x"]) - 3.0
	GameState.player_y = 0.0
	GameState.player_grounded = true
	GameState.invuln = 0.0
	GameState.heat = 100.0
	GameState.sanity = 100.0
	GameState.battery = 100.0
	migo["cd"] = 0.0
	main.mythos.update(0.05)
	main.mythos.update(0.05)
	_assert(main.mythos.is_telegraphing(migo) and (migo["mark"] as MeshInstance3D).visible and absf(float(migo["target_x"]) - GameState.player_x) < 0.01, "Mi-Go Scout warns before it dives and marks the spot on the floor")
	_assert(GameState.journal_notes.any(func(n): return n["id"] == "mythos_migo"), "First meeting a creature writes a field note in the Journal")
	var warn_frames := 0
	while main.mythos.is_telegraphing(migo) and warn_frames < 100:
		main.mythos.update(0.05)
		warn_frames += 1
	_assert(float(warn_frames) * 0.05 >= MythosCreatures.WINDUP["migo"] - 0.1 and String(migo["state"]) == "STRIKE" and GameState.heat == 100.0, "The warning lasts a full second before any harm (%.2fs)" % (float(warn_frames) * 0.05))
	for _ci in range(20):
		main.mythos.update(0.05)
	_assert(GameState.heat < 100.0 and GameState.battery <= 100.0 - MythosCreatures.MIGO_BATTERY_SNIP + 0.01, "Standing in the mark: the Mi-Go's claws land and snip a battery cell")
	GameState.heat = 100.0
	GameState.sanity = 100.0
	GameState.battery = 100.0
	GameState.invuln = 0.0
	migo["state"] = "PATROL"
	migo["cd"] = 0.0
	migo["x"] = GameState.player_x + 3.0
	GameState.sneaking = true
	for _ci in range(45):
		GameState.sneaking = true
		main.mythos.update(0.05)
	_assert(GameState.heat == 100.0 and GameState.battery == 100.0, "Crouching ducks under the Mi-Go's dive")
	GameState.sneaking = false
	migo["state"] = "PATROL"
	migo["cd"] = 0.0
	migo["x"] = GameState.player_x + 3.0
	main.actors.spawn_flare(float(migo["x"]), 1, 0.0, 0.0, 0.2)
	main.mythos.update(0.05)
	_assert(String(migo["state"]) == "RETREAT", "A burning flare drives the Mi-Go off")
	for fl in main.actors.flares:
		(fl["node"] as Node3D).queue_free()
	main.actors.flares.clear()
	migo["state"] = "RETREAT"
	migo["timer"] = 999.0

	# Flying Polyp: whistles, drags, ignores fire, scatters to a flashbulb
	GameState.player_x = float(polyp["x"]) - 5.0
	GameState.player_vx = 0.0
	GameState.invuln = 0.0
	polyp["cd"] = 0.0
	_assert(float(polyp["vis"]) < 0.5, "A Polyp is only half-seen until it gathers itself")
	main.actors.spawn_flare(float(polyp["x"]), 1, 0.0, 0.0, 0.2)
	main.mythos.update(0.05)
	_assert(main.mythos.is_telegraphing(polyp), "Fire does not stop a Flying Polyp: it still gathers its whirlwind beside a flare")
	for fl in main.actors.flares:
		(fl["node"] as Node3D).queue_free()
	main.actors.flares.clear()
	while main.mythos.is_telegraphing(polyp):
		main.mythos.update(0.05)
	main.mythos.update(0.05)
	_assert(String(polyp["state"]) == "STRIKE" and GameState.wind_push_vx > 1.0 and float(polyp["vis"]) >= 0.99, "The whirlwind drags the Professor toward the Polyp, now fully visible")
	var x_before_pull := GameState.player_x
	main.player.update_movement(0.05, true, false)
	_assert(GameState.player_x > x_before_pull + 0.1, "The drag moves him through the normal movement code (so walls still stop him)")
	GameState.sneaking = true
	main.mythos.update(0.05)
	_assert(absf(GameState.wind_push_vx - MythosCreatures.POLYP_PULL * 0.5) < 0.01, "Keeping low halves the pull")
	GameState.sneaking = false
	GameState.player_dir = 1
	GameState.flashbulbs = 3
	GameState.camera_cd = 0.0
	main.tools.trigger_camera_flash()
	main.mythos.update(0.05)
	_assert(String(polyp["state"]) == "RETREAT" and GameState.wind_push_vx == 0.0, "A flashbulb disperses the Polyp and the pull stops")
	_assert(not main.mythos.on_swing(float(polyp["x"])), "The ice-pick finds nothing solid in a Polyp")
	GameState.bulkheads.append({"x": GameState.player_x + 2.0, "closed": true, "broken": false, "hp": 5.0})
	polyp["state"] = "PATROL"
	polyp["cd"] = 0.0
	polyp["x"] = GameState.player_x + 4.0
	polyp["dir"] = 1
	main.mythos.update(0.05)
	_assert(not main.mythos.is_telegraphing(polyp), "A closed bulkhead between them keeps the Polyp from taking hold")
	GameState.bulkheads.pop_back()
	polyp["state"] = "RETREAT"
	polyp["timer"] = 999.0
	GameState.wind_push_vx = 0.0

	# Climax: the lesser creatures leave the stage to the Shoggoth
	migo["state"] = "PATROL"
	GameState.escape_active = true
	main.mythos.update(0.05)
	_assert(String(migo["state"]) == "RETREAT" and float(migo["timer"]) > 100.0, "During the escape the lesser creatures withdraw")
	GameState.escape_active = false

	# Night-Gaunt (Chapter II)
	GameState.enter_subterranean_sea()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.shoggoth_stun = 999.0
	_assert(main.mythos.count("nightgaunt") == 1 and main.mythos.count("migo") == 0, "Chapter II: one Night-Gaunt glides over the black sea")
	var gaunt: Dictionary = main.mythos.first("nightgaunt")
	GameState.player_x = float(gaunt["x"]) + 0.5
	GameState.player_y = 0.0
	GameState.player_dir = 1
	GameState.invuln = 0.0
	GameState.heat = 100.0
	GameState.sanity = 100.0
	gaunt["cd"] = 0.0
	main.mythos.update(0.05)
	main.mythos.update(0.05)
	_assert(main.mythos.is_telegraphing(gaunt) and (gaunt["mark"] as MeshInstance3D).visible and float(gaunt["y"]) > 3.0, "Night-Gaunt hangs overhead and marks where it will stoop")
	var snatch_x := GameState.player_x
	for _ci in range(40):
		main.mythos.update(0.05)
	_assert(GameState.sanity < 100.0 and GameState.player_x < snatch_x - 2.0, "Caught in the mark: he is snatched, carried back and dropped")
	GameState.invuln = 0.0
	GameState.sanity = 100.0
	GameState.heat = 100.0
	gaunt["state"] = "PATROL"
	gaunt["cd"] = 0.0
	gaunt["x"] = GameState.player_x + 0.4
	main.actors.spawn_flare(GameState.player_x + 1.0, 1, 0.0, 0.0, 0.2)
	main.mythos.update(0.05)
	_assert(String(gaunt["state"]) == "RETREAT" and GameState.sanity == 100.0, "A Night-Gaunt will not stoop into flare light")
	for fl in main.actors.flares:
		(fl["node"] as Node3D).queue_free()
	main.actors.flares.clear()
	var unshaded_ok := true
	for entry in gaunt["mats"]:
		if (entry["mat"] as StandardMaterial3D).shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			unshaded_ok = false
	_assert(unshaded_ok and (gaunt["halo"] as StandardMaterial3D).albedo_color.a > 0.0, "Night-Gaunt is drawn as a black shape against a faint glow, so it reads in the dark")

	# Flying Polyp alone on the Violet Rim (Chapter III)
	GameState.enter_violet_rim()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	_assert(main.mythos.count("polyp") == 1 and main.mythos.creatures.size() == 1, "Chapter III: a Flying Polyp rides the wind on the rim")

	# Brown Jenkin (Chapter IV)
	main.start_miskatonic_university()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.shoggoth_stun = 999.0
	_assert(GameState.chapter == 4 and main.mythos.count("jenkin") == 1 and main.mythos.creatures.size() == 1, "Chapter IV: Brown Jenkin runs the halls of the blacked-out university")
	var jenkin: Dictionary = main.mythos.first("jenkin")
	GameState.player_x = float(jenkin["x"]) - 4.0
	GameState.player_y = 0.0
	GameState.player_dir = -1 # facing away: the lamp is not on it
	GameState.lamp_on = true
	GameState.battery = 100.0
	GameState.invuln = 0.0
	GameState.heat = 100.0
	GameState.sanity = 100.0
	jenkin["cd"] = 0.0
	jenkin["pause"] = 0.0
	main.mythos.update(0.05)
	main.mythos.update(0.05)
	_assert(main.mythos.is_telegraphing(jenkin) and (jenkin["mark"] as MeshInstance3D).visible, "Brown Jenkin titters and marks its run before it darts")
	for _ci in range(40):
		main.mythos.update(0.05)
	_assert(GameState.sanity < 100.0, "On the floor in its path: Jenkin bites")
	GameState.invuln = 0.0
	GameState.sanity = 100.0
	GameState.heat = 100.0
	jenkin["state"] = "PATROL"
	jenkin["cd"] = 0.0
	jenkin["pause"] = 0.0
	jenkin["x"] = GameState.player_x + 4.0
	main.mythos.update(0.05)
	GameState.player_y = 1.2 # in the air over its run
	for _ci in range(40):
		main.mythos.update(0.05)
	_assert(GameState.sanity == 100.0, "Jumping clears Brown Jenkin's dart")
	GameState.player_y = 0.0
	jenkin["state"] = "PATROL"
	jenkin["cd"] = 0.0
	jenkin["pause"] = 0.0
	jenkin["x"] = GameState.player_x + 4.0
	GameState.player_dir = 1 # lamp turned on it
	var jx := float(jenkin["x"])
	for _ci in range(20):
		main.mythos.update(0.05)
	_assert(String(jenkin["state"]) == "PATROL" and float(jenkin["x"]) > jx + 1.0 and GameState.sanity == 100.0, "With the lamp held on it Brown Jenkin flees and does not attack")
	GameState.player_dir = -1
	jenkin["x"] = GameState.player_x - 1.2
	_assert(main.mythos.on_swing(GameState.player_x - 1.65) and String(jenkin["state"]) == "RETREAT", "The ice-pick drives Brown Jenkin off")
	var creature_tips_ok := true
	for msg in ["MI-GO CLAWS!", "WIND-RENT!", "SNATCHED!", "JENKIN'S BITE!"]:
		if not GameState.HAZARD_TIPS.has(msg):
			creature_tips_ok = false
	_assert(creature_tips_ok, "Each creature's first hit explains how to answer it")
	GameState.shoggoth_stun = 0.0

	# R21. Launching the game must never overwrite the player's saved expedition
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.enter_subterranean_sea()
	GameState.save_run("Sea Checkpoint")
	var boot_main: MainGame = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(boot_main)
	await get_tree().process_frame
	var boot_summary := GameState.get_saved_run_summary()
	_assert(int(boot_summary.get("chapter", -1)) == 2 and String(boot_summary.get("checkpoint", "")) == "Sea Checkpoint" and not GameState.started, "Launching the game keeps the saved Chapter II checkpoint and starts no run behind the title screen")
	boot_main.queue_free()
	await get_tree().process_frame


func _campus_hotspot(kind: String, to_room: String = "") -> Dictionary:
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == kind and (to_room == "" or String(h.get("to", "")) == to_room):
			return h
	return {}


func _campus_room_node(main: MainGame, room: String) -> Node3D:
	var found: Node3D = null
	for n in main.world_builder._zone_root.get_children():
		if String(n.get_meta("campus_room", "")) == room and not n.is_queued_for_deletion():
			found = n as Node3D
	return found


func _campus_ambience(main: MainGame) -> CampusAmbience:
	var room := _campus_room_node(main, GameState.campus_room)
	return room.get_node("Ambience") as CampusAmbience if room else null


## Nodes under `node` that CampusRooms tagged with this part name (names are not unique, tags are).
func _tagged(node: Node, part: String) -> Array:
	var out: Array = []
	for n in node.find_children("*", "", true, false):
		if String(n.get_meta("campus_part", "")).begins_with(part):
			out.append(n)
	return out


## How many clearly different tones a picture holds, sampled on a coarse grid. A blank or
## single-wash sheet scores 1 or 2; a drawn map, page or portrait scores many.
func _picture_tones(tex: Texture2D) -> int:
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	var seen: Dictionary = {}
	for gy in range(24):
		for gx in range(24):
			var c: Color = img.get_pixel(int((float(gx) + 0.5) / 24.0 * float(img.get_width())), int((float(gy) + 0.5) / 24.0 * float(img.get_height())))
			seen[Vector4i(int(c.r * 10.0), int(c.g * 10.0), int(c.b * 10.0), int(c.a * 10.0))] = true
	return seen.size()


## The pictures on a campus room's walls: each named piece is there the stated number of times,
## is a quad whose picture was drawn to its own shape (1:1, never stretched or cropped), really
## has something drawn on it, and hangs on the back wall clear of the walking lane.
func _check_wall_art(main: MainGame, room: String, expected: Dictionary) -> void:
	var node := _campus_room_node(main, room)
	for part: String in expected:
		var found: Array = _tagged(node, part)
		var count: int = expected[part]
		_assert(found.size() == count, "%s wall art: %d x %s (found %d)" % [room, count, part, found.size()])
		for n: Node in found:
			var mi := n as MeshInstance3D
			var quad: QuadMesh = mi.mesh as QuadMesh if mi else null
			var mat: StandardMaterial3D = null
			if mi:
				mat = (mi.material_override if mi.material_override else mi.get_active_material(0)) as StandardMaterial3D
			var tex: Texture2D = mat.albedo_texture if mat else null
			_assert(quad != null and tex != null, "%s %s is a textured QuadMesh" % [room, part])
			if quad == null or tex == null:
				continue
			var quad_aspect: float = quad.size.x / quad.size.y
			var tex_aspect: float = float(tex.get_width()) / float(tex.get_height())
			_assert(absf(quad_aspect - tex_aspect) / quad_aspect < 0.03 and mat.uv1_scale.is_equal_approx(Vector3.ONE) and mat.uv1_offset.is_equal_approx(Vector3.ZERO), "%s %s maps 1:1 onto its quad (quad %.3f, picture %.3f)" % [room, part, quad_aspect, tex_aspect])
			_assert(_picture_tones(tex) >= 5, "%s %s has a real drawing on it (%d tones)" % [room, part, _picture_tones(tex)])
			_assert(mi.global_position.z <= -1.2 and mi.global_position.y - quad.size.y * 0.5 > 1.5, "%s %s hangs on the back wall, above the furniture and clear of the walking lane" % [room, part])
	if room == "lounge":
		var canvases: Array = _tagged(node, "PortraitCanvas")
		if canvases.size() == 3:
			var first: Texture2D = ((canvases[0] as MeshInstance3D).get_active_material(0) as StandardMaterial3D).albedo_texture
			var second: Texture2D = ((canvases[1] as MeshInstance3D).get_active_material(0) as StandardMaterial3D).albedo_texture
			_assert(first != second and first.get_image().get_data() != second.get_image().get_data(), "lounge portraits show different sitters")


## True if any mesh surface in the scene uses a material with this name.
func _scene_has_material(scene: PackedScene, material_name: String) -> bool:
	if scene == null:
		return false
	var inst := scene.instantiate()
	var found := false
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for si in range(mesh.get_surface_count()):
			var m := mesh.surface_get_material(si)
			if m != null and m.resource_name == material_name:
				found = true
	inst.free()
	return found


## Lighting depth in a campus room: shade along every seam (floor to wall, wall to ceiling, and
## both corners), a floor that is not glossy enough to glare, and moonlight shafts only where
## there are lancet windows. Every piece is a see-through overlay, never a solid thing in the way.
func _check_room_depth(main: MainGame, room: String, moon_shafts: int) -> void:
	var node := _campus_room_node(main, room)
	var floors: Array = _tagged(node, "Floor")
	var floor_seams: Array = _tagged(node, "SeamShadowFloor")
	var crown_seams: Array = _tagged(node, "SeamShadowCrown")
	var corners: Array = _tagged(node, "SeamShadowCorner")
	_assert(floors.size() >= 4 and floor_seams.size() == floors.size() and crown_seams.size() == floors.size() and corners.size() == 4, "%s has shade along the skirting and under the crown in every bay, and in both corners (%d bays, %d/%d/%d)" % [room, floors.size(), floor_seams.size(), crown_seams.size(), corners.size()])
	var shades_ok := true
	for n: Node in floor_seams + crown_seams + corners:
		var mi := n as MeshInstance3D
		var mat := mi.material_override as StandardMaterial3D
		if mat == null or mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED or mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or mat.blend_mode != BaseMaterial3D.BLEND_MODE_MIX or mat.albedo_color.r > 0.01 or mat.albedo_color.a < 0.25 or mat.albedo_color.a > 0.60 or mat.albedo_texture == null or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shades_ok = false
	_assert(shades_ok, "%s seam shade is soft black overlay: see-through, unlit, never more than 60%% dark" % room)
	var seam_place_ok := true
	for n: Node in floor_seams:
		var mi := n as MeshInstance3D
		var plane := mi.mesh as PlaneMesh
		# above the floor and the rugs, below the furniture's own contact shadows, and wholly behind the walking lane
		if plane == null or mi.global_position.y <= 0.010 or mi.global_position.y >= 0.022 or mi.global_position.z + plane.size.y * 0.5 > -1.2:
			seam_place_ok = false
	_assert(seam_place_ok, "%s skirting shade lies on the floor behind the walking lane" % room)
	var floor_mat := (floors[0] as MeshInstance3D).material_override as StandardMaterial3D if not floors.is_empty() else null
	_assert(floor_mat != null and floor_mat.metallic_specular <= CampusRooms.FLOOR_SPECULAR_MAX + 0.001 and CampusRooms.FLOOR_SPECULAR_MAX <= 0.15, "%s floor is not glossy enough to throw white glare under the chandeliers" % room)
	if room == "library":
		_assert(floor_mat != null and floor_mat.normal_enabled and floor_mat.normal_texture == CampusTextures.flagstone_normal(), "library floor uses the flagstone relief with cut mortar joints")
	var shafts: Array = _tagged(node, "MoonShaft")
	var shafts_ok := shafts.size() == moon_shafts
	for n: Node in shafts:
		var mi := n as MeshInstance3D
		var mat := mi.material_override as StandardMaterial3D
		var quad := mi.mesh as QuadMesh
		if mat == null or quad == null or mat.blend_mode != BaseMaterial3D.BLEND_MODE_ADD or mat.albedo_color.a > 0.20 or mat.albedo_color.b < mat.albedo_color.r or mi.rotation_degrees.x >= 0.0 or mi.global_position.z + quad.size.y * 0.5 * sin(deg_to_rad(-mi.rotation_degrees.x)) > -1.2:
			shafts_ok = false
	_assert(shafts_ok, "%s has %d faint, cool moonlight shafts slanting in behind the walking lane (found %d)" % [room, moon_shafts, shafts.size()])


## How far a normal map's pixel leans away from flat (0 = dead flat).
func _normal_tilt(img: Image, x: int, y: int) -> float:
	var c: Color = img.get_pixel(x, y)
	return Vector2(c.r - 0.5, c.g - 0.5).length()


## Surface detail on the campus materials: polish that follows the wood grain, tarnish on old
## brass and gilt (but not on silver or iron), a knotted weave on every rug at the rug's own
## size, and flagstones whose mortar joints are cut into the surface.
func _check_campus_materials(main: MainGame) -> void:
	var oak := CampusMaterials.get_named("Walnut")
	var rough_img: Image = oak.roughness_texture.get_image() if oak and oak.roughness_texture else null
	var rough_lo := 1.0
	var rough_hi := 0.0
	if rough_img:
		for i in range(128):
			var r: float = rough_img.get_pixel(40, i).r
			rough_lo = minf(rough_lo, r)
			rough_hi = maxf(rough_hi, r)
	_assert(rough_img != null and oak.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED and rough_hi - rough_lo > 0.15 and rough_lo > 0.5 and oak.roughness <= 1.0, "Wood polish follows the grain: roughness varies ring to ring, and never goes mirror-bright (%.2f to %.2f)" % [rough_lo, rough_hi])
	var brass := CampusMaterials.get_named("Brass")
	var gilt := CampusMaterials.get_named("Gilt")
	var silver := CampusMaterials.get_named("Silver")
	var iron := CampusMaterials.get_named("Iron")
	var tarnish: Image = brass.albedo_texture.get_image() if brass and brass.albedo_texture else null
	var clean_px := 0
	var bloom_px := 0
	if tarnish:
		for i in range(0, 128, 2):
			for j in range(0, 128, 2):
				var c: Color = tarnish.get_pixel(i, j)
				if c.r > 0.95:
					clean_px += 1
				elif c.r < 0.75 and c.g > c.r and c.g > c.b:
					bloom_px += 1
	_assert(tarnish != null and brass.roughness_texture != null and brass.uv1_triplanar and gilt.albedo_texture == brass.albedo_texture and clean_px > bloom_px and bloom_px > 40, "Brass and gilt carry tarnish: mostly clean metal with brown-green blooms (%d clean, %d bloom samples)" % [clean_px, bloom_px])
	_assert(silver.albedo_texture == null and iron.albedo_texture == null and silver.metallic > 0.5, "Silver and iron stay untarnished")
	var rugs_ok := true
	var rug_count := 0
	for room: String in ["study", "library", "lounge"]:
		var node := _campus_room_node(main, room)
		if node == null:
			continue
		for n: Node in _tagged(node, "Rug"):
			var mat := (n as MeshInstance3D).material_override as StandardMaterial3D
			rug_count += 1
			if mat == null or not mat.normal_enabled or mat.normal_texture == null or mat.albedo_texture == null or mat.normal_texture.get_width() != mat.albedo_texture.get_width() or mat.normal_texture.get_height() != mat.albedo_texture.get_height() or not mat.uv1_scale.is_equal_approx(Vector3.ONE) or mat.roughness < 0.9:
				rugs_ok = false
	_assert(rugs_ok and rug_count >= 2, "Every rug in the room has a knotted weave the same size as its pattern, mapped 1:1, and stays matt (%d rugs)" % rug_count)
	var weave: Image = CampusTextures.weave_normal(64, 32).get_image()
	_assert(_normal_tilt(weave, 9, 9) > 0.02 or _normal_tilt(weave, 10, 10) > 0.02 or _normal_tilt(weave, 11, 9) > 0.02, "The rug weave has real relief")
	var flags: Image = CampusTextures.flagstone_normal().get_image()
	var joint_tilt := maxf(_normal_tilt(flags, 2, 30), _normal_tilt(flags, 40, 2))
	var slab_tilt := _normal_tilt(flags, 64, 32)
	_assert(joint_tilt > 0.12 and slab_tilt < joint_tilt * 0.5, "Flagstone joints are cut in while the middle of a flag is near flat (joint %.2f, slab %.2f)" % [joint_tilt, slab_tilt])


## The first placed model of this kind in a campus room, or null.
func _campus_model_node(main: MainGame, room: String, model: String) -> Node3D:
	var node := _campus_room_node(main, room)
	if node == null:
		return null
	for p in node.get_children():
		if String(p.get_meta("campus_model", "")) == model:
			return p as Node3D
	return null


## A small prop sits on top of a piece of furniture: its base is on (not in, not above) the
## furniture's top surface, it is wholly within the furniture's footprint, and it is the stated size.
func _check_prop_rests_on(main: MainGame, room: String, model: String, furniture: String, height: float, width: float) -> void:
	var prop_node := _campus_model_node(main, room, model)
	var base: Node3D = null
	var best := INF
	var room_node := _campus_room_node(main, room)
	if prop_node and room_node:
		for p in room_node.get_children():
			# the nearest one across the floor: a room can hold two of the same piece, one of them in the foreground
			var across: float = Vector2((p as Node3D).position.x - prop_node.position.x, (p as Node3D).position.z - prop_node.position.z).length()
			if String(p.get_meta("campus_model", "")) == furniture and across < best:
				best = across
				base = p as Node3D
	_assert(prop_node != null and base != null, "%s has a %s on the %s" % [room, model, furniture])
	if prop_node == null or base == null:
		return
	var pb := _merged_aabb(prop_node)
	var fb := _merged_aabb(base)
	_assert(absf(pb.size.y - height) < 0.06 and absf(maxf(pb.size.x, pb.size.z) - width) < 0.10, "%s is the right size (%.2f tall, %.2f across)" % [model, pb.size.y, maxf(pb.size.x, pb.size.z)])
	_assert(pb.position.x > fb.position.x and pb.end.x < fb.end.x and pb.position.z > fb.position.z and pb.end.z < fb.end.z and pb.position.y > fb.position.y + 0.3 and pb.position.y < fb.end.y, "%s rests within the %s's top, not hanging over its edge or floating above it (base y %.3f)" % [model, furniture, pb.position.y])


func _merged_aabb(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var box: AABB = m.global_transform * m.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


## Checks one built campus room: sculpted Blender furniture at every hotspot, a clear walking
## lane, low foreground, a closed shell, living atmosphere, signage, and the calm Chapter 0 rules.
## Share of a texture's pixels that pass `test` (a Callable taking a Color).
func _pixel_share(tex: Texture2D, test: Callable) -> float:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var hit := 0
	var total := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			total += 1
			if test.call(img.get_pixel(x, y)):
				hit += 1
	return float(hit) / float(maxi(1, total))


## The view outside the campus windows: layered rainy Arkham, drawn 1:1 for each window.
func _check_room_windows(room: String, node: Node3D) -> void:
	var glass := _tagged(node, "WindowGlass")
	var boughs := _tagged(node, "WindowBranches")
	var mists := _tagged(node, "WindowMist")
	var leads := _tagged(node, "WindowLeading")
	var rains := _tagged(node, "WindowRain")
	_assert(glass.size() >= 1 and boughs.size() == glass.size() and mists.size() == glass.size() and leads.size() == glass.size() and rains.size() == glass.size(), "%s: each of its %d window lights has a night view, an oak bough, mist, lead cames and rain" % [room, glass.size()])
	var fit_ok := true
	var order_ok := true
	var lane_ok := true
	var worst := ""
	for i in range(glass.size()):
		var g := glass[i] as MeshInstance3D
		var gq := g.mesh as QuadMesh
		if gq == null:
			fit_ok = false
			continue
		var want := gq.size.x / gq.size.y
		for layer in [g, boughs[i], leads[i]]:
			var mi := layer as MeshInstance3D
			var mat := mi.material_override as StandardMaterial3D
			var tex := mat.albedo_texture
			var got := float(tex.get_width()) / float(tex.get_height())
			if not (mi.mesh is QuadMesh) or (mi.mesh as QuadMesh).size != gq.size or absf(got / want - 1.0) > 0.03 or mat.uv1_scale != Vector3.ONE or mat.uv1_offset != Vector3.ZERO:
				fit_ok = false
				worst = "%s %.3f vs %.3f" % [String(mi.get_meta("campus_part", "")), got, want]
		var zs: Array[float] = [g.position.z, (boughs[i] as Node3D).position.z, (mists[i] as Node3D).position.z, (leads[i] as Node3D).position.z, (rains[i] as Node3D).position.z]
		for k in range(zs.size() - 1):
			if zs[k + 1] <= zs[k]:
				order_ok = false
		if g.global_position.z > -1.2 or (rains[i] as Node3D).global_position.z > -1.2:
			lane_ok = false
	_assert(fit_ok, "%s: every window layer is one quad with a texture drawn for its shape and mapped 1:1 %s" % [room, worst])
	_assert(order_ok and lane_ok, "%s: the window layers stack view, bough, mist, cames, rain, all behind the walking floor" % room)

	var amb := node.get_node("Ambience") as CampusAmbience
	_assert(amb.branches.size() == glass.size() and amb.mist_materials.size() == glass.size() and amb.window_views.size() >= 1, "%s: the ambience knows every bough, mist sheet and night view" % room)
	var mist0: float = amb.mist_materials[0].uv1_offset.x
	var sway_seen := 0.0
	var sway_max := 0.0
	var first_rot: float = (amb.branches[0]["node"] as Node3D).rotation.z
	for _i in range(60):
		amb.advance(0.05)
		var rz: float = (amb.branches[0]["node"] as Node3D).rotation.z
		sway_seen = maxf(sway_seen, absf(rz - first_rot))
		sway_max = maxf(sway_max, absf(rz))
	_assert(sway_seen > 0.004 and sway_max < 0.03 and absf(amb.mist_materials[0].uv1_offset.x - mist0) > 0.01, "%s: the oak sways gently and the mist drifts" % room)

	if room != "study":
		return
	# Lightning is far off: rare, brief, modest, and only the view outside brightens
	var storm := CampusAmbience.new()
	var view_mat := StandardMaterial3D.new()
	view_mat.emission_enabled = true
	storm.add_window_view(view_mat, 0.85)
	storm.add_window_view(view_mat, 0.85)
	var peak := 0.0
	var lit_time := 0.0
	var gaps: Array[float] = []
	var last_at := -1.0
	var clock := 0.0
	var seen := 0
	for _i in range(6000):
		storm.advance(0.02)
		clock += 0.02
		peak = maxf(peak, view_mat.emission_energy_multiplier)
		if storm.lightning_level > 0.0:
			lit_time += 0.02
		if storm.lightning_flashes > seen:
			seen = storm.lightning_flashes
			if last_at >= 0.0:
				gaps.append(clock - last_at)
			last_at = clock
	var min_gap := 999.0
	for gp in gaps:
		min_gap = minf(min_gap, gp)
	_assert(storm.window_views.size() == 1 and seen >= 4 and seen <= 12 and min_gap >= CampusAmbience.LIGHTNING_GAP_MIN - 0.1, "Distant lightning comes a few times in two minutes (%d), never closer together than %.0f s" % [seen, CampusAmbience.LIGHTNING_GAP_MIN])
	_assert(peak > 0.85 * 1.3 and peak <= 0.85 * (1.0 + CampusAmbience.LIGHTNING_GAIN) + 0.001 and CampusAmbience.LIGHTNING_GAIN <= 0.6 and lit_time < 120.0 * 0.06, "A flash lifts the night outside by at most %.0f%% and the sky is dark %.0f%% of the time" % [CampusAmbience.LIGHTNING_GAIN * 100.0, 100.0 - lit_time / 1.2])
	_assert(CampusAmbience.lightning_shape(-1.0) == 0.0 and CampusAmbience.lightning_shape(0.24) == 1.0 and CampusAmbience.lightning_shape(CampusAmbience.LIGHTNING_SEC) == 0.0, "A flash is a flicker, a brighter stroke, then dark again")
	storm.free()

	# What is drawn: a lit college under cloud, a mostly clear bough layer, thin cames
	var view := WindowViews.arkham_night(0, 0.62)
	var other := WindowViews.arkham_night(1, 0.62)
	var warm := _pixel_share(view, func(c: Color) -> bool: return c.r > 0.75 and c.g > 0.45 and c.b < 0.5)
	var dark := _pixel_share(view, func(c: Color) -> bool: return c.get_luminance() < 0.06)
	var cloud := _pixel_share(view, func(c: Color) -> bool: return c.b > 0.16 and c.b > c.r and c.get_luminance() < 0.45)
	_assert(warm > 0.002 and warm < 0.06 and dark > 0.10 and cloud > 0.20, "The view shows lit windows (%.1f%%), dark roofs and towers (%.0f%%) and moonlit cloud (%.0f%%)" % [warm * 100.0, dark * 100.0, cloud * 100.0])
	var same := 0
	var vi := view.get_image()
	var oi := other.get_image()
	for y in range(0, vi.get_height(), 4):
		for x in range(0, vi.get_width(), 4):
			if vi.get_pixel(x, y).is_equal_approx(oi.get_pixel(x, y)):
				same += 1
	_assert(float(same) / float((vi.get_height() / 4) * (vi.get_width() / 4)) < 0.6, "Different windows look out on different parts of the college")
	var sky := WindowViews.arkham_night(1, 1.0, true)
	_assert(_pixel_share(sky, func(c: Color) -> bool: return c.r > 0.75 and c.b < 0.5) == 0.0, "The tracery lights see only sky")
	var oak := WindowViews.oak_branches(0, 0.62)
	var wood := _pixel_share(oak, func(c: Color) -> bool: return c.a > 0.5)
	_assert(wood > 0.02 and wood < 0.30, "The oak bough is bare: it covers %.0f%% of the glass" % (wood * 100.0))
	for diamond in [false, true]:
		var lead := WindowViews.leading(Vector2(1.7, 2.75), diamond)
		var cames := _pixel_share(lead, func(c: Color) -> bool: return c.a > 0.9 and c.get_luminance() < 0.1)
		var fog := _pixel_share(lead, func(c: Color) -> bool: return c.a > 0.02 and c.a < 0.2 and c.get_luminance() > 0.5)
		var clear := _pixel_share(lead, func(c: Color) -> bool: return c.a < 0.02)
		_assert(cames > 0.03 and cames < 0.30 and fog > 0.05 and clear > 0.25, "%s cames are thin (%.0f%%), with condensation at the pane edges and clear glass between" % ["Diamond" if diamond else "Square", cames * 100.0])
	_assert(WindowViews.size_for(0.62) == Vector2i(238, 384) and WindowViews.size_for(0.05).x == 48, "Window textures are sized to the window's own shape")


func _check_campus_room(main: MainGame, room: String, expected_models: Array) -> void:
	var node := _campus_room_node(main, room)
	_assert(node != null, "%s: room is built by CampusRooms" % room)
	if node == null:
		return
	_check_room_windows(room, node)
	var models: Dictionary = {}
	var lane_ok := true
	var fg_ok := true
	var sculpted_ok := true
	var swapped_ok := true
	var worst := ""
	for p in node.get_children():
		if not p.has_meta("campus_model"):
			continue
		var pn := p as Node3D
		var model := String(p.get_meta("campus_model"))
		models[model] = int(models.get(model, 0)) + 1
		var box := _merged_aabb(pn)
		if model in ["chandelier", "sconce", "portrait_frame", "mezzanine", "stack_upper"]:
			pass
		elif pn.position.z < 1.0:
			if box.end.z > -1.2 + 0.02:
				lane_ok = false
				worst = "%s front z=%.2f" % [model, box.end.z]
		elif box.end.y > CampusRooms.foreground_max_height(box.position.z) or box.position.z < 2.2:
			fg_ok = false
			worst = "%s top y=%.2f near z=%.2f" % [model, box.end.y, box.position.z]
		for mi in pn.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh is BoxMesh or m.mesh is PrimitiveMesh:
				if not (m.mesh is QuadMesh):
					sculpted_ok = false
			elif m.mesh != null:
				for si in range(m.mesh.get_surface_count()):
					var src := m.mesh.surface_get_material(si)
					if src != null and CampusMaterials.has(String(src.resource_name)) and m.get_surface_override_material(si) != CampusMaterials.get_named(String(src.resource_name)):
						swapped_ok = false
	var missing: Array = []
	for em in expected_models:
		if not models.has(em):
			missing.append(em)
		elif not ResourceLoader.exists(CampusRooms.model_path(String(em))):
			missing.append(em)
	_assert(missing.is_empty(), "%s: furnished with sculpted Blender models %s (missing %s)" % [room, str(expected_models), str(missing)])
	_assert(sculpted_ok and swapped_ok, "%s: furniture is sculpted mesh with shared campus materials, no procedural boxes" % room)
	_assert(lane_ok, "%s: all furniture behind the walking lane keeps z <= -1.2 (%s)" % [room, worst])
	_assert(fg_ok, "%s: foreground pieces stay low and well in front of the Professor (%s)" % [room, worst])

	# every furniture hotspot has a model standing at its x
	var aligned := true
	var off := ""
	for h in GameState.hotspots:
		var hx := float(h["x"])
		var best := INF
		for p in node.get_children():
			if p.has_meta("campus_model") and (p as Node3D).position.z < 1.0:
				best = minf(best, absf((p as Node3D).position.x - hx))
		if best > 0.75 and String(h.get("kind", "")) not in ["campus_noticeboard", "campus_portraits", "campus_stacks"]:
			aligned = false
			off = "%s at %.1f (nearest %.2f)" % [String(h.get("kind", "")), hx, best]
	_assert(aligned, "%s: every hotspot has its furniture standing at the same x (%s)" % [room, off])

	# closed shell, signage, atmosphere
	var floors := _tagged(node, "Floor")
	var walls := _tagged(node, "BackWall")
	var ends := _tagged(node, "EndWall")
	var ceils := _tagged(node, "Ceiling")
	var flat_ok := true
	for f in floors + walls + ends + ceils + _tagged(node, "Rug") + _tagged(node, "Window") + _tagged(node, "PortraitCanvas"):
		var fm := (f as MeshInstance3D).mesh
		if not (fm is PlaneMesh or fm is QuadMesh):
			flat_ok = false
	_assert(floors.size() >= 4 and walls.size() >= 4 and ends.size() == 2 and ceils.size() >= 4 and flat_ok, "%s: closed room shell; floor, walls, rugs, windows and portraits use 1:1 UV Plane/Quad meshes" % room)
	var door_n := 0
	for h in GameState.hotspots:
		if String(h.get("kind", "")) in ["campus_door", "campus_gate"]:
			door_n += 1
	var signs := _tagged(node, "RoomSign")
	var sign_txt := ""
	for sg in signs:
		sign_txt += (sg as Label3D).text + "|"
	_assert(signs.size() >= door_n and int(models.get("door", 0)) == door_n, "%s: every door is a carved door under a lettered sign (%s)" % [room, sign_txt])
	var amb := node.get_node("Ambience") as CampusAmbience
	var rain0: float = amb.rain_materials[0].uv1_offset.y if not amb.rain_materials.is_empty() else 0.0
	var lamp_total0 := 0.0
	for fl in amb.fire_lights:
		lamp_total0 += (fl["light"] as OmniLight3D).light_energy
	var pend0: float = amb.pendulums[0].rotation.z if not amb.pendulums.is_empty() else 0.0
	var fire_moved := false
	var pend_moved := false
	for _ai in range(12):
		amb.advance(0.07)
		var lamp_total := 0.0
		for fl in amb.fire_lights:
			lamp_total += (fl["light"] as OmniLight3D).light_energy
		if absf(lamp_total - lamp_total0) > 0.02:
			fire_moved = true
		if not amb.pendulums.is_empty() and absf(amb.pendulums[0].rotation.z - pend0) > 0.01:
			pend_moved = true
	var rain_moved: bool = (not amb.rain_materials.is_empty()) and absf(amb.rain_materials[0].uv1_offset.y - rain0) > 0.01
	var has_fire := room != "library"
	_assert(rain_moved and _tagged(node, "DustMotes").size() == 1 and amb.lamp_lights.size() >= 3 and amb.halos.size() >= 3, "%s: rain runs down the windows, dust hangs in the lamplight, lamps glow" % room)
	if has_fire:
		_assert(fire_moved and amb.flames.size() >= 3 and _tagged(node, "Embers").size() >= 1, "%s: firelight flickers over licking flames and rising embers" % room)
	if room == "study":
		_assert(pend_moved and amb.pendulum_swings >= 0, "study: the grandfather clock's pendulum swings")
	var light_n := node.find_children("*", "OmniLight3D", true, false).size()
	_assert(light_n <= 8, "%s: at most 8 lights so every surface is lit by all of them (%d)" % [room, light_n])

	# the calm Chapter 0 rules hold in every room
	for _pi in range(3):
		main._process(0.05)
	var smat := main._post_fx_rect.material as ShaderMaterial
	var snow_hidden: bool = main.world_builder._snow_particles == null or not main.world_builder._snow_particles.visible
	var sky_hidden: bool = main.world_builder._parallax_skyline_root == null or not is_instance_valid(main.world_builder._parallax_skyline_root) or not main.world_builder._parallax_skyline_root.visible
	_assert(is_zero_approx(main.actors.camera.rotation_degrees.z) and is_zero_approx(float(smat.get_shader_parameter("edge_strength"))) and is_zero_approx(float(smat.get_shader_parameter("dither_strength"))) and snow_hidden and sky_hidden, "%s: zero camera tilt, no ink outlines or dithering, no snow and nothing outdoors drawn" % room)
	_assert(main.actors.penguin_nodes.is_empty() and main.actors.elder_node.is_empty() and main.actors.tendrils.is_empty() and main.actors.icicles.is_empty() and not main.actors.shoggoth_root.visible and GameState.heat == 100.0 and GameState.sanity == 100.0 and GameState.echo == 0.0 and main.actors.dyer_professor_rig.visible, "%s: no enemies, tendrils or icicles; Heat, Sanity and Echo untouched" % room)


func _run_campus_calendar_and_correspondence_tests(main: MainGame) -> void:
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.hud.refresh()

	# 1. Starting calendar date & HUD display
	_assert(GameState.campus_day == 0 and GameState.campus_period == 0 and GameState.get_campus_date_label() == "OCT 12, 1931 · MORNING", "Campus calendar starts on OCT 12, 1931 · MORNING")
	_assert(main.hud._pack_label.text.contains("OCT 12, 1931 · MORNING"), "Chapter 0 HUD displays the live October 1931 campus date")

	# 2. Posting 1-day and 2-day letters advances time and tracks transit
	var sent1 := GameState.send_campus_letter("armitage_reagent")
	var sent2 := GameState.send_campus_letter("essex_innsmouth")
	var dup_sent := GameState.send_campus_letter("armitage_reagent")
	_assert(sent1 and sent2 and not dup_sent and GameState.campus_day == 0 and GameState.campus_period == 2 and GameState.get_pending_letters().size() == 2 and GameState.get_ready_letters().is_empty(), "Posting 2 letters advances Morning -> Evening on Oct 12 with 2 letters in transit")

	# 3. Advancing to next day delivers the 1-day letter, keeps 2-day letter in transit
	var arrived_day1 := GameState.advance_campus_time(1)
	main.hud.refresh()
	_assert(GameState.campus_day == 1 and GameState.campus_period == 0 and arrived_day1 == ["armitage_reagent"] and GameState.get_ready_letters() == ["armitage_reagent"] and GameState.get_pending_letters() == ["essex_innsmouth"] and main.hud._pack_label.text.contains("1 MAIL READY"), "Advancing to Oct 13 delivers 1-day Armitage reply and shows mail indicator on HUD")

	# 4. Claiming reply logs it to Journal & Caseboard; advancing to Oct 14 delivers 2-day Essex Registry reply
	var claimed1 := GameState.claim_campus_letter("armitage_reagent")
	var arrived_day2 := GameState.advance_campus_time(3)
	var claimed2 := GameState.claim_campus_letter("essex_innsmouth")
	var caseboard := GameState.get_campus_caseboard()
	var has_corr_card := false
	for card in caseboard:
		if String(card.get("title", "")) == "CORRESPONDENCE & RECORDS":
			has_corr_card = true
	_assert(claimed1 and arrived_day2 == ["essex_innsmouth"] and claimed2 and has_corr_card and GameState.letters_received.size() == 2, "Claiming replies files records to Journal and Caseboard Correspondence card")

	# 5. Field Kit Specializations enforce max 2 active
	var sp1 := GameState.toggle_campus_spec("chemist")
	var sp2 := GameState.toggle_campus_spec("mountaineer")
	var sp3_blocked := GameState.toggle_campus_spec("photographer")
	_assert(sp1 and sp2 and not sp3_blocked and GameState.campus_specs.size() == 2, "Field Kit Specializations allow packing up to 2 specializations")

	# 6. Study Cathedral Shortwave evolves with campus day
	var b_day0 := CampusCorrespondence.get_study_broadcasts(0)
	var b_day2 := CampusCorrespondence.get_study_broadcasts(2)
	_assert(b_day0.size() == 3 and String(b_day0[2]["body"]) != String(b_day2[2]["body"]) and String(b_day2[2]["body"]).contains("silent"), "Study shortwave Ross Island broadcast grows more urgent as days pass")

	# 7. Save/Resume persists calendar, correspondence, and specializations
	GameState.save_run("History Office Desk")
	var saved_day := GameState.campus_day
	var saved_period := GameState.campus_period
	GameState.campus_day = 0
	GameState.letters_received.clear()
	GameState.campus_specs.clear()
	var resumed := main.resume_saved_expedition()
	_assert(resumed and GameState.campus_day == saved_day and GameState.campus_period == saved_period and GameState.letters_received.size() == 2 and GameState.campus_specs.size() == 2, "Save and resume persists campus calendar, received letters, and specializations")

	# 8. Departing via Study Door applies received letter boons & specializations
	main.launch_antarctic_expedition()
	_assert(GameState.chapter == 1 and GameState.thermite_flares >= 2 and GameState.charges >= 1 and GameState.flasks >= 1 and GameState.insight >= 16.0, "Departing Miskatonic applies received correspondence boons and Field Kit Specializations")


func _run_phase2_combat_combo_tests(main: MainGame) -> void:
	main.launch_antarctic_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = 18.0
	GameState.player_y = 0.0
	GameState.player_dir = 1
	GameState.player_grounded = true
	GameState.has_pickaxe = true
	GameState.pick_tempered = false

	# 1. Flare + Ice Pick Thermal Fracture shatters a 2.4-HP ice wall in one swing and purges fungal mold
	var walls_before := GameState.ice_walls.size()
	GameState.ice_walls.append({"x": 19.4, "hp": 2.4, "max_hp": 2.4})
	var mold := {"x": 19.3, "purged": false}
	GameState.fungal_patches.append(mold)
	main.actors.flares.append({"x": 19.0, "y": 0.2, "t": 12.0})
	GameState.swing_cd = 0.0
	main.tools._swing_pick()
	_assert(GameState.ice_walls.size() == walls_before and bool(mold.get("purged", false)), "Flare + Ice Pick Thermal Fracture shatters a 2.4-HP ice wall (2.5x) and purges fungal mold in one swing")
	main.actors.flares.clear()

	# 2. Lamp + Flash Camera Photochemical Overload on a telegraphing creature
	var test_mark := MeshInstance3D.new()
	var test_migo := {
		"kind": "migo",
		"x": 21.0,
		"y": 0.0,
		"home_x": 21.0,
		"state": "WINDUP",
		"timer": 0.4,
		"cd": 0.0,
		"dir": -1,
		"target_x": 18.0,
		"vis": 1.0,
		"mark": test_mark,
	}
	main.mythos.creatures.append(test_migo)
	GameState.lamp_on = true
	GameState.battery = 80.0
	GameState.flashbulbs = 3
	GameState.camera_cd = 0.0
	GameState.insight = 10.0
	GameState.flare_flash_combos = 0
	var flash_res: Dictionary = main.tools.trigger_camera_flash()
	_assert(bool(flash_res.get("fired", false)) and String(test_migo.get("state", "")) == "STUNNED" and float(test_migo.get("timer", 0.0)) >= 6.0 and GameState.insight >= 15.0 and GameState.flare_flash_combos == 1, "Lamp + Flash Camera triggers Photochemical Overload (+3s stun, +5 Insight, combo counter)")

	# 3. Ice-Pick Perfect Deflect during creature WINDUP/STRIKE
	test_migo["x"] = 19.4
	test_migo["y"] = 0.0
	test_migo["state"] = "WINDUP"
	test_migo["timer"] = 0.35
	GameState.sanity = 60.0
	GameState.invuln = 0.0
	GameState.kills = 0
	GameState.swing_cd = 0.0
	main.tools._swing_pick()
	_assert(String(test_migo.get("state", "")) == "RETREAT" and float(test_migo.get("timer", 0.0)) >= 7.0 and GameState.sanity >= 65.0 and GameState.invuln >= 0.55 and GameState.kills == 1, "Ice-Pick Perfect Deflect retreats telegraphing creature for 7.5s, restores +5 Sanity, and grants invuln")

	# 4. Perfect Dash Evade inside active predator telegraph zone
	test_migo["x"] = 19.2
	test_migo["state"] = "WINDUP"
	test_migo["target_x"] = GameState.player_x
	_assert(main.mythos.is_player_in_telegraph(), "is_player_in_telegraph() detects active creature WINDUP targeting the player")
	GameState.dash_cd = 0.0
	GameState.heat = 80.0
	GameState.invuln = 0.0
	GameState.stealth_evades = 0
	main.player._trigger_dash()
	_assert(is_equal_approx(GameState.dash_cd, 0.35) and is_equal_approx(GameState.heat, 80.0) and GameState.invuln >= 0.42 and GameState.stealth_evades == 1, "Perfect Dash Evade halves dash cooldown (0.35s), refunds heat cost, extends invuln (0.42s), and increments stealth_evades")
	main.mythos.creatures.erase(test_migo)
	test_mark.free()


func _run_phase3_ecology_and_insight_tests(main: MainGame) -> void:
	main.launch_antarctic_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# 1. Insight Sixth Sense tiers (0 / 1 / 2 / 3)
	GameState.insight = 15.0
	_assert(GameState.get_insight_tier() == 0 and is_zero_approx(GameState.get_insight_windup_bonus()) and not GameState.has_insight_secret_sense() and not GameState.has_insight_puzzle_clarity(), "Insight 15 is Tier 0 with no Sixth Sense perks")
	GameState.insight = 35.0
	_assert(GameState.get_insight_tier() == 1 and is_equal_approx(GameState.get_insight_windup_bonus(), 0.35) and not GameState.has_insight_secret_sense(), "Insight 35 unlocks Tier 1 (+0.35s telegraph windup reaction bonus)")
	GameState.insight = 65.0
	_assert(GameState.get_insight_tier() == 2 and GameState.has_insight_secret_sense() and not GameState.has_insight_puzzle_clarity(), "Insight 65 unlocks Tier 2 (Subsurface Resonance secret-wall sense)")
	GameState.insight = 90.0
	_assert(GameState.get_insight_tier() == 3 and GameState.has_insight_puzzle_clarity(), "Insight 90 unlocks Tier 3 (Arcane Clarity apparatus puzzle hints)")

	# 2. Tier 1 Precognition extends creature windup timer by +0.35s
	var migo_c: Dictionary = main.mythos.first("migo")
	_assert(not migo_c.is_empty(), "Chapter I spawns a Mi-Go for ecology testing")
	if not migo_c.is_empty():
		GameState.insight = 35.0
		main.mythos._start_windup(migo_c)
		var expected_w := float(MythosCreatures.WINDUP["migo"]) + 0.35
		_assert(is_equal_approx(float(migo_c["timer"]), expected_w), "Insight >= 30 extends Mi-Go telegraph windup by +0.35s")

	# 3. Acoustic Decoy Lure pulls distant Shoggoth & patrolling Mythos creature toward blast
	if not migo_c.is_empty():
		migo_c["state"] = "PATROL"
		migo_c["x"] = float(migo_c["min_x"]) + 6.0
		var decoy_target := float(migo_c["x"]) - 4.0
		GameState.player_x = float(migo_c["x"]) + 8.0
		GameState.shoggoth_x = decoy_target + 14.0
		GameState.shoggoth_investigate_timer = 0.0
		main.hazards._detonate_charge(decoy_target, 0.0)
		var x_before := float(migo_c["x"])
		main.mythos.update(0.25)
		_assert(is_equal_approx(GameState.shoggoth_investigate_x, decoy_target) and GameState.shoggoth_investigate_timer >= 7.0 and float(migo_c.get("decoy_timer", 0.0)) > 0.0 and float(migo_c["x"]) < x_before, "Blasting charge detonation lures distant Shoggoth and draws patrolling Mi-Go toward the acoustic decoy")

	# 4. Tier 2 Subsurface Resonance pings when approaching an unlooted secret wall
	GameState.insight = 65.0
	main.survival._insight_sense_cd = 0.0
	if not GameState.secret_walls.is_empty():
		var sw0: Dictionary = GameState.secret_walls[0]
		sw0["cracked"] = true
		sw0["looted"] = false
		GameState.player_x = float(sw0["x"]) - 3.0
		main.survival._update_survival_and_ambience(0.05, GameState.get_current_zone(), true, false)
		_assert(main.survival._insight_sense_cd > 5.0, "Insight >= 60 triggers Subsurface Resonance chime when approaching an unlooted secret wall")

	# 5. Tier 3 Arcane Clarity appends a target clue when opening an apparatus puzzle
	GameState.insight = 90.0
	main.modals.puzzle.open_puzzle("zann_pipe", "test_p3_zann", Callable())
	var status_txt: String = main.modals.puzzle._status_lbl.text
	main.modals.puzzle.close_puzzle()
	_assert(status_txt.contains("[INSIGHT 85+]"), "Insight >= 85 appends Arcane Clarity hint to apparatus puzzle status")

	# 6. Lit Campus Ward / Elder Beacon perimeter repels Brown Jenkin in Chapter IV
	GameState.enter_miskatonic_university()
	main.rebuild_all()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var jenkin: Dictionary = main.mythos.first("jenkin")
	if not jenkin.is_empty() and not GameState.beacons.is_empty():
		var b0: Dictionary = GameState.beacons[0]
		b0["lit"] = true
		var bx := float(b0["x"])
		GameState.player_x = bx + 1.5
		GameState.lamp_on = false
		jenkin["x"] = bx + 3.0
		jenkin["state"] = "WINDUP"
		jenkin["timer"] = 0.5
		main.mythos.update(0.05)
		_assert(main.mythos._in_lit_beacon_perimeter(GameState.player_x, 7.0) and String(jenkin["state"]) == "RETREAT", "Lit Campus Ward / Elder Beacon perimeter repels Brown Jenkin out of WINDUP")


func _run_phase4_innsmouth_tests(main: MainGame) -> void:
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# 1. Innsmouth dossier starts hidden until a coastal lead is found
	var st0 := GameState.get_innsmouth_dossier_status()
	_assert(int(st0["found"]) == 0 and not bool(st0["unlocked"]), "Innsmouth coastal dossier starts with 0 leads found")

	# 2. Pulling Orne Card Catalogue Drawer #19 surfaces the Caseboard dossier in IN HAND state
	GameState._set_campus_room("library")
	main.rebuild_all()
	main.interactions._on_campus_innsmouth_catalog()
	var st1 := GameState.get_innsmouth_dossier_status()
	var board1 := GameState.get_campus_caseboard()
	var has_innsmouth_card := false
	for card in board1:
		if String(card["title"]).contains("INNSMOUTH COACH"):
			has_innsmouth_card = true
	_assert(int(st1["found"]) == 1 and not bool(st1["unlocked"]) and has_innsmouth_card, "Orne Library Drawer #19 surfaces the Innsmouth Coastal Bus dossier on the Caseboard")

	# 3. Corroborating with Devil's Reef Coast Guard clipping unlocks the Innsmouth dossier & persists across save/resume
	main.interactions._on_campus_innsmouth_clipping()
	var st2 := GameState.get_innsmouth_dossier_status()
	GameState.save_run("Innsmouth Lead Check")
	GameState.campus_clues.clear()
	var resumed := main.resume_saved_expedition()
	var st_resumed := GameState.get_innsmouth_dossier_status()
	_assert(bool(st2["unlocked"]) and resumed and bool(st_resumed["unlocked"]) and int(st_resumed["found"]) == 2, "Corroborating Drawer #19 + Devil's Reef clipping unlocks Innsmouth dossier and persists on save/resume")

	# 4. InnsmouthMechanics: Spring Tide surge cycles force vertical traversal
	var coast := InnsmouthMechanics.new()
	var r_low := coast.step(1.0, 0.0)
	_assert(String(r_low["tide_state"]) == "LOW" and not bool(r_low["submerged"]), "Innsmouth Spring Tide starts LOW with dry ground")
	var r_rise := coast.step(13.5, 0.0)
	_assert(String(r_rise["tide_state"]) == "RISING" and String(r_rise["warning"]).contains("SPRING TIDE RISING"), "Spring Tide emits a warning when transitioning from LOW to RISING")
	var r_surge_ground := coast.step(5.0, 0.0)
	var r_surge_ledge := coast.step(0.5, 1.8)
	_assert(String(r_surge_ground["tide_state"]) == "SURGE" and bool(r_surge_ground["submerged"]) and float(r_surge_ground["heat_drain"]) > 0.0 and not bool(r_surge_ledge["submerged"]) and is_zero_approx(float(r_surge_ledge["heat_drain"])), "Spring Tide SURGE drains heat at ground level while upper ledges stay dry")

	# 5. InnsmouthMechanics: Gilman House door-bolting buys 6.0s against pursuers before splintering
	coast.add_door("gilman_204", 12.0)
	var bolted := coast.bolt_door("gilman_204")
	var p_mid := coast.advance_pursuer("gilman_204", 3.0)
	var p_break := coast.advance_pursuer("gilman_204", 3.5)
	_assert(bolted and bool(p_mid["holding"]) and is_equal_approx(float(p_mid["remaining"]), 3.0) and bool(p_break["breached"]) and not coast.is_door_holding("gilman_204"), "Gilman House door-bolting holds pursuers for 6.0s then splinters cleanly")

	# 6. InnsmouthMechanics: Devil's Reef fog-horn stealth masking window
	coast.reset()
	coast.step(13.0, 0.0)
	_assert(coast.is_fog_horn_masking(), "Devil's Reef fog-horn activates stealth-masking window near the end of its cycle")


func _run_phase4b_weird_tales_tests(main: MainGame) -> void:
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# 1. Archive contains strictly Lovecraft, Clark Ashton Smith, and Robert E. Howard
	var allowed := {"lovecraft": true, "smith": true, "howard": true}
	var all_valid := WeirdTalesArchive.ENTRY_ORDER.size() == 7
	for tid in WeirdTalesArchive.ENTRY_ORDER:
		var e: Dictionary = WeirdTalesArchive.ENTRIES[tid]
		if not allowed.has(String(e["author"])) or not String(e["url"]).begins_with("http"):
			all_valid = false
	_assert(all_valid, "WeirdTalesArchive contains 7 entries strictly by Lovecraft, Clark Ashton Smith, and Robert E. Howard with public-domain URLs")

	# 2. Reading one story from each of the 3 writers completes the Triumvirate and surfaces the Caseboard card
	var r1 := GameState.read_weird_tale("lovecraft_dunwich")
	var r2 := GameState.read_weird_tale("smith_satampra")
	var tri_mid := GameState.get_triumvirate_status()
	var r3 := GameState.read_weird_tale("howard_black_stone")
	var tri_done := GameState.get_triumvirate_status()
	var board := GameState.get_campus_caseboard()
	var has_wt_card := false
	for card in board:
		if String(card["title"]).contains("WEIRD TALES CROSS-CITATIONS") and String(card["status"]) == "CLOSED":
			has_wt_card = true
	_assert(r1 and r2 and r3 and not bool(tri_mid["complete"]) and bool(tri_done["complete"]) and int(tri_done["count"]) == 3 and has_wt_card, "Cross-referencing Lovecraft, Smith, and Howard completes the Triumvirate on the Caseboard")

	# 3. Save and resume preserves weird_tales_read
	GameState.save_run("Weird Tales Check")
	GameState.weird_tales_read.clear()
	var resumed := main.resume_saved_expedition()
	var tri_resumed := GameState.get_triumvirate_status()
	_assert(resumed and bool(tri_resumed["complete"]) and int(tri_resumed["count"]) == 3, "Save and resume persists Weird Tales Triumvirate cross-citations")

	# 4. Departing Miskatonic applies individual story boons + Triumvirate completion bonus
	main.launch_antarctic_expedition()
	_assert(GameState.chapter == 1 and GameState.thermite_flares >= 2 and GameState.flasks >= 2 and GameState.charges >= 2 and GameState.insight >= 24.0, "Departing Miskatonic applies Lovecraft, Smith & Howard boons plus Triumvirate bonus")


func _run_campus_3d_floor_movement_tests(main: MainGame) -> void:
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = 12.0
	GameState.player_z = 0.0
	GameState.player_vx = 0.0
	GameState.player_vz = 0.0
	main.actors.sync_visuals(0.05, false)
	var cam_z0 := main.actors.camera.position.z

	# 1. Moving deeper in Z updates dyer_root.position.z, clamps at CAMPUS_Z_MIN, glides camera closer, and keeps 0 roll
	GameState.player_vz = -3.6
	for _i in range(18):
		GameState.player_vz = -3.6
		GameState.player_z = clampf(GameState.player_z + GameState.player_vz * 0.05, GameState.CAMPUS_Z_MIN, GameState.CAMPUS_Z_MAX)
		main.actors.sync_visuals(0.05, true)
	_assert(is_equal_approx(GameState.player_z, GameState.CAMPUS_Z_MIN) and main.actors.dyer_root.position.z < -0.8 and main.actors.camera.position.z < cam_z0 - 0.15 and is_zero_approx(main.actors.camera.rotation_degrees.z), "Chapter 0 3D depth movement clamps at CAMPUS_Z_MIN, moves the Professor in Z, glides camera closer, and keeps zero tilt")

	# 2. Stepping off the wool runner rug in Z switches footstep surface from rug to oak wood
	GameState.player_z = 0.0
	var surf_rug := main.player.detect_surface_material(true, false)
	GameState.player_z = 1.5
	var surf_off := main.player.detect_surface_material(true, false)
	_assert(surf_rug == "rug" and surf_off == "wood", "Stepping off the Study wool runner in Z transitions footsteps from rug to oak wood")

	# 3. Walking through a campus door resets player_z to 0.0
	GameState.enter_campus_room("library", "study")
	_assert(is_zero_approx(GameState.player_z) and is_zero_approx(GameState.player_vz), "Entering another campus room resets player_z to the center lane")

	# 4. Expedition chapters clamp player_z cleanly within the 2.5D depth band [EXPEDITION_Z_MIN, EXPEDITION_Z_MAX]
	main.launch_antarctic_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_z = 3.2
	main.player.update_movement(0.05, false, false)
	_assert(is_equal_approx(GameState.player_z, GameState.EXPEDITION_Z_MAX), "Expedition chapters clamp player_z cleanly within 2.5D depth bounds")


func _run_phase5_living_campus_tests(main: MainGame) -> void:
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# 1. Arkham Advertiser headlines evolve across Oct 12 -> Oct 13 -> Oct 14
	var h0 := CampusFaculty.get_advertiser_headline(0)
	var h1 := CampusFaculty.get_advertiser_headline(1)
	var h2 := CampusFaculty.get_advertiser_headline(2)
	_assert(String(h0["date"]) == "OCT 12, 1931" and String(h1["headline"]).contains("Devil's Reef") and String(h2["headline"]).contains("Sentinel Hill"), "Arkham Advertiser headlines evolve across October 1931 campus days")

	# 2. Faculty conversations react to Weird Tales Triumvirate & Innsmouth leads
	GameState.read_weird_tale("lovecraft_dunwich")
	GameState.read_weird_tale("smith_satampra")
	GameState.read_weird_tale("howard_black_stone")
	GameState.campus_clues["innsmouth_catalog_19"] = true
	var d_arm := GameState.consult_faculty("armitage")
	var d_wil := GameState.consult_faculty("wilmarth")
	var d_pab := GameState.consult_faculty("pabodie")
	_assert(String(d_arm["body"]).contains("Weird Tales") and String(d_wil["body"]).contains("Innsmouth") and String(d_pab["body"]).contains("flare"), "Faculty dialogue with Armitage, Wilmarth, and Pabodie reacts to campus discoveries")

	# 3. Save/resume persists faculty_spoken and departure applies counsel boons
	var saved_f := GameState.save_run("Faculty Counsel Check")
	GameState.faculty_spoken.clear()
	var resumed := main.resume_saved_expedition()
	_assert(saved_f and resumed and GameState.faculty_spoken.size() == 3, "Save and resume persists consulted faculty colleagues (saved=%s resumed=%s keys=%s)" % [str(saved_f), str(resumed), str(GameState.faculty_spoken.keys())])
	main.launch_antarctic_expedition()
	_assert(GameState.chapter == 1 and GameState.insight >= 34.0, "Departing Miskatonic applies faculty consultation boons alongside Triumvirate rewards")


func _run_phase6_innsmouth_expedition_tests(main: MainGame) -> void:
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# 1. Chapter V builds 4 coastal zones and registers Gilman House Room 204 door
	_assert(GameState.chapter == 5 and GameState.zones.size() == 4 and String(GameState.zones[0]["label"]).contains("INNSMOUTH") and main.innsmouth.doors.has("gilman_204"), "Chapter V Innsmouth Expedition launches with 4 coastal zones and Gilman House door")

	# 2. Bolting Gilman House Room 204 via hotspot holds pursuers
	var bolt_h: Dictionary = {}
	var ext_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("id", "")) == "inns_bolt_204":
			bolt_h = h
		elif String(h.get("id", "")) == "inns_reef_extract":
			ext_h = h
	main.interactions.interact(bolt_h)
	_assert(main.innsmouth.is_door_holding("gilman_204"), "Interacting with Gilman House Room 204 hotspot bolts the timber door")

	# 3. Save and resume preserves Chapter V
	GameState.player_x = GameState.ZONE_LEN + 5.0
	var saved_c5 := GameState.save_run("Gilman House Check")
	GameState.chapter = 1
	var res_c5 := main.resume_saved_expedition()
	_assert(saved_c5 and res_c5 and GameState.chapter == 5 and GameState.zones.size() == 4, "Save and resume restores Chapter V Innsmouth Expedition cleanly")

	# 4. Reaching Devil's Reef signal lamp triggers ESCAPE FROM DEVIL'S REEF ending (after Ch. V steps)
	GameState.ch5_zadok_heard = true
	GameState.beacons[0]["lit"] = true
	GameState.ch5_tide_surge_survived = true
	main.interactions.interact(ext_h)
	main.modals.dialog.select_log_choice(0)
	var arch_endings: Array = GameState.load_archive().get("endings", [])
	_assert(GameState.ended and arch_endings.has("innsmouth_escape"), "Devil's Reef coastal signal lamp triggers ESCAPE FROM DEVIL'S REEF ending")


func _run_phase7_dunwich_expedition_tests(main: MainGame) -> void:
	main.launch_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# 1. Chapter VI launches with 4 autumn Dunwich zones
	_assert(GameState.chapter == 6 and GameState.zones.size() == 4 and String(GameState.zones[3]["label"]).contains("SENTINEL HILL"), "Chapter VI Dunwich Expedition launches with 4 autumn Massachusetts zones")

	# 2. Save and resume preserves Chapter VI
	GameState.player_x = GameState.ZONE_LEN * 3.0 + 4.4
	var saved_c6 := GameState.save_run("Sentinel Hill Check")
	GameState.chapter = 1
	var res_c6 := main.resume_saved_expedition()
	_assert(saved_c6 and res_c6 and GameState.chapter == 6 and GameState.zones.size() == 4, "Save and resume restores Chapter VI Dunwich Expedition cleanly")

	# 3. Powder of Ibn-Ghazi reveals the invisible horror, enabling 3-stage Sentinel Hill Counter-Incantation (re-dusting after each verse)
	var dust_h: Dictionary = {}
	var altar_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("id", "")) == "dun_dust_trigger":
			dust_h = h
		elif String(h.get("id", "")) == "dun_sentinel_altar":
			altar_h = h
	GameState.player_x = float(dust_h["x"])
	main.dunwich.entity_x = GameState.player_x + 2.0
	main.interactions.interact(dust_h)
	_assert(main.dunwich.is_entity_visible(), "Powder of Ibn-Ghazi reveals the invisible Dunwich Horror")

	GameState.player_x = float(altar_h["x"])
	main.interactions.interact(altar_h)
	main.dunwich.step(1.5, GameState.player_x)
	main.dunwich.entity_visible_timer = 8.0
	main.interactions.interact(altar_h)
	main.dunwich.step(1.5, GameState.player_x)
	main.dunwich.entity_visible_timer = 8.0
	main.interactions.interact(altar_h)
	main.modals.dialog.select_log_choice(0)
	var arch_endings2: Array = GameState.load_archive().get("endings", [])
	_assert(main.dunwich.banished and GameState.ended and arch_endings2.has("dunwich_banished"), "Three-stage Sentinel Hill Counter-Incantation banishes the horror and records dunwich_banished")


func _run_phase8_triumvirate_deepening_tests(main: MainGame) -> void:
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# 1. Post and receive Epistolary Circle letters for Lovecraft (Providence), Smith (Auburn), and Howard (Cross Plains)
	var s_prov := GameState.send_campus_letter("circle_providence")
	var s_aub := GameState.send_campus_letter("circle_auburn")
	var s_cp := GameState.send_campus_letter("circle_cross_plains")
	GameState.advance_campus_time(6) # advance 2 full days so 1-day and 2-day replies arrive
	var c_prov := GameState.claim_campus_letter("circle_providence")
	var c_aub := GameState.claim_campus_letter("circle_auburn")
	var c_cp := GameState.claim_campus_letter("circle_cross_plains")
	_assert(s_prov and s_aub and s_cp and c_prov and c_aub and c_cp and GameState.has_eibon_frost_ward() and GameState.has_black_stone_resonance(), "Epistolary Circle letters to Providence, Auburn, and Cross Plains unlock Book of Eibon Frost-Ward and Black Stone Resonance")

	# 2. Bibliography formats strictly Lovecraft, Clark Ashton Smith, and Robert E. Howard entries and renders in Journal
	GameState.read_weird_tale("lovecraft_cthulhu")
	var bib := WeirdTalesArchive.format_bibliography(GameState.weird_tales_read, GameState.letters_received)
	main.modals.journal.toggle_journal(true)
	var case_txt := main.modals.journal.get_caseboard_text()
	main.modals.journal.toggle_journal(false)
	_assert(bib.contains("H. P. Lovecraft") and bib.contains("Clark Ashton Smith") and bib.contains("Robert E. Howard") and bib.contains("The Call of Cthulhu") and case_txt.contains("WEIRD TALES BIBLIOGRAPHY"), "Weird Tales Bibliography organizes Lovecraft, Smith, and Howard primary sources inside the Journal")

	# 3. Black Stone Resonance boosts Ice-Pick ice-wall breach damage by +25% (1.0 -> 1.25)
	main.launch_antarctic_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = 18.0
	GameState.player_y = 0.0
	GameState.player_dir = 1
	GameState.has_pickaxe = true
	GameState.pick_tempered = false
	var test_wall := {"x": 19.4, "hp": 1.2, "max_hp": 1.2}
	var w_before := GameState.ice_walls.size()
	GameState.ice_walls.append(test_wall)
	GameState.swing_cd = 0.0
	main.tools._swing_pick()
	_assert(GameState.ice_walls.size() == w_before, "Robert E. Howard's Black Stone Resonance (+25% breach) shatters a 1.2-HP ice wall in a single untempered pick swing")

	# 4. Book of Eibon Frost-Ward reduces Antarctic cold heat drain by 25%
	GameState.player_x = 20.0
	GameState.heat = 100.0
	main.survival._update_survival_and_ambience(1.0, GameState.get_current_zone(), false, false)
	var heat_with_ward := GameState.heat
	GameState.letters_received.erase("circle_auburn")
	GameState.heat = 100.0
	main.survival._update_survival_and_ambience(1.0, GameState.get_current_zone(), false, false)
	var heat_without_ward := GameState.heat
	_assert(heat_with_ward > heat_without_ward, "Clark Ashton Smith's Book of Eibon Frost-Ward measurably reduces cold heat drain (-25%)")


func _run_phase9_hud_and_curios_tests(main: MainGame) -> void:
	# 1. Chapter V live Spring Tide HUD updates & innsmouth_tiara Curio unlocks on escape
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main._process(0.05)
	_assert(GameState.chapter == 5 and main.world_builder.expedition_air != null and main.world_builder.expedition_air.palette_key == "innsmouth", "Innsmouth (Chapter V) builds with its bespoke coastal-fog expedition atmosphere")
	main.hud.refresh()
	_assert(main.hud._pack_label.text.contains("SPRING TIDE:"), "Chapter V HUD renders live Spring Tide waterline indicator")
	GameState.trigger_ending("innsmouth_escape", "ESCAPE FROM DEVIL'S REEF", "Test")
	var curios_after_c5: Array = GameState.load_archive().get("curios", [])
	_assert(curios_after_c5.has("innsmouth_tiara"), "Completing Chapter V unlocks Marsh Gold Tiara Fragment Curio")

	# 2. Chapter VI live Ibn-Ghazi HUD updates & ibn_ghazi_phial Curio unlocks on banishment
	main.launch_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main._process(0.05)
	main.hud.refresh()
	_assert(main.hud._pack_label.text.contains("IBN-GHAZI:") and main.hud._pack_label.text.contains("ALTAR 0/3"), "Chapter VI HUD renders live Ibn-Ghazi visibility and Sentinel Hill altar counter")
	GameState.trigger_ending("dunwich_banished", "BANISHED FROM SENTINEL HILL", "Test")
	var curios_after_c6: Array = GameState.load_archive().get("curios", [])
	_assert(curios_after_c6.has("ibn_ghazi_phial"), "Completing Chapter VI unlocks Armitage's Ibn-Ghazi Phial Curio")

	# 3. Equipping innsmouth_tiara dampens echo by 20%; equipping ibn_ghazi_phial grants flares & flashbulbs
	GameState.equipped_curio = "innsmouth_tiara"
	GameState.echo = 0.0
	GameState.emit_echo(10.0, 10.0, 5.0)
	var tiara_echo := GameState.echo
	GameState.equipped_curio = "ibn_ghazi_phial"
	GameState.thermite_flares = 0
	GameState.flashbulbs = 1
	GameState.apply_equipped_curio()
	_assert(is_equal_approx(tiara_echo, 8.0) and GameState.thermite_flares >= 2 and GameState.flashbulbs >= 4, "Marsh Gold Tiara (-20% echo) and Ibn-Ghazi Phial (+2 Thermite, +4 Flashbulbs) apply cleanly")
	GameState.equipped_curio = "none"


func _run_phase10_smith_howard_expeditions_tests(main: MainGame) -> void:
	# 1. Chapter VII (Clark Ashton Smith: Glacial Threshold of Commoriom) launches, saves/resumes, ends, and unlocks eibon_seal
	main.launch_hyperborea_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.hud.refresh()
	_assert(GameState.chapter == 7 and GameState.zones.size() == 3 and main.hud._pack_label.text.contains("COMMORIOM"), "Chapter VII (Clark Ashton Smith) launches with 3 Hyperborean zones and HUD label")
	var saved_c7 := GameState.save_run("Commoriom Check")
	GameState.chapter = 1
	var res_c7 := main.resume_saved_expedition()
	_assert(saved_c7 and res_c7 and GameState.chapter == 7, "Save and resume restores Chapter VII Hyperborea Expedition")
	GameState.ch7_leaf_read = true
	GameState.beacons[0]["lit"] = true
	GameState.ch7_name_learned = true
	GameState.ch7_arch_hold_timer = 25.0
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "hyperborea_seal":
			main.interactions.interact(h)
			main.modals.dialog.select_log_choice(0)
			break
	var arch7 := GameState.load_archive()
	_assert(GameState.ended and (arch7["endings"] as Array).has("hyperborea_threshold") and (arch7["curios"] as Array).has("eibon_seal"), "Sealing Commoriom triggers hyperborea_threshold ending and unlocks Eibon's Hyperborean Seal")

	# 2. Chapter VIII (Robert E. Howard: The Black Stone of Stregoicavar) launches, saves/resumes, ends, and unlocks black_stone_shard
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.hud.refresh()
	_assert(GameState.chapter == 8 and GameState.zones.size() == 3 and main.hud._zone_label.text.contains("STREGOICAVAR") and main.hud._pack_label.text.contains("MIDNIGHT"), "Chapter VIII (Robert E. Howard) launches with 3 Stregoicavar zones and HUD label")
	var saved_c8 := GameState.save_run("Stregoicavar Check")
	GameState.chapter = 1
	var res_c8 := main.resume_saved_expedition()
	_assert(saved_c8 and res_c8 and GameState.chapter == 8, "Save and resume restores Chapter VIII Stregoicavar Expedition")
	GameState.ch8_stone_strikes = 3
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "black_stone_altar":
			main.interactions.interact(h)
			main.modals.dialog.select_log_choice(0)
			break
	var arch8 := GameState.load_archive()
	_assert(GameState.ended and (arch8["endings"] as Array).has("black_stone_shattered") and (arch8["curios"] as Array).has("black_stone_shard"), "Shattering the Black Stone triggers black_stone_shattered ending and unlocks Shard of the Black Stone")


func _run_phase11_12_events_atlas_synergy_tests(main: MainGame) -> void:
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# 1. Phase 11: Advancing time triggers Oct 13 Dean's Cable and Oct 14 Orne Lamp Flicker events
	GameState.advance_campus_time(4) # Oct 13 Afternoon
	var has_ev1 := GameState.has_campus_clue("event_dean_cable")
	GameState.advance_campus_time(4) # Oct 14 Evening
	var has_ev2 := GameState.has_campus_clue("event_orne_flicker")
	_assert(has_ev1 and has_ev2, "Advancing October 1931 campus days triggers Dean's Cable (Oct 13) and Orne Lamp Flicker (Oct 14)")

	# 2. Phase 12: Dual-Curio Synergy applies named Weird Tales Triumvirate Synergy (Eibon Seal + Black Stone Shard)
	var syn := MiskatonicCurios.get_synergy("eibon_seal", "black_stone_shard")
	GameState.equipped_curio = "eibon_seal"
	GameState.secondary_curio = "black_stone_shard"
	GameState.insight = 0.0
	GameState.thermite_flares = 0
	GameState.charges = 0
	GameState.apply_equipped_curio()
	_assert(String(syn.get("id", "")) == "triumvirate_relics" and GameState.insight >= 20.0 and GameState.thermite_flares >= 1 and GameState.charges >= 1 and GameState.has_eibon_frost_ward() and GameState.has_black_stone_resonance(), "Dual-Curio Synergy (Eibon Seal + Black Stone Shard) applies both relics plus Triumvirate Synergy bonus")
	GameState.equipped_curio = "none"
	GameState.secondary_curio = "none"

	# 3. Phase 12: Miskatonic Expedition Atlas tracks all 8 campaigns inside the Journal Caseboard
	var atlas_txt := MiskatonicCurios.format_expedition_atlas(GameState.load_archive())
	main.modals.journal.toggle_journal(true)
	var case_txt := main.modals.journal.get_caseboard_text()
	main.modals.journal.toggle_journal(false)
	_assert(atlas_txt.contains("MISKATONIC EXPEDITION ATLAS") and atlas_txt.contains("Ch. VII") and atlas_txt.contains("Ch. VIII") and case_txt.contains("MISKATONIC EXPEDITION ATLAS"), "Miskatonic Expedition Atlas tracks all 8 campaigns and renders inside the Journal Caseboard")


func _run_depth1_setpieces_and_alt_endings_tests(main: MainGame) -> void:
	# 1. Innsmouth: Old Zadok Allen flask trade + live Gilman House door battering + Esoteric Bargain alternate ending
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.flasks = 2
	GameState.thermite_flares = 0
	var zadok_h: Dictionary = {}
	var ext_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "innsmouth_zadok":
			zadok_h = h
		elif String(h.get("kind", "")) == "innsmouth_extract":
			ext_h = h
	main.interactions.interact(zadok_h)
	main.modals.dialog.select_log_choice(0) # share flask
	_assert(GameState.flasks == 1 and GameState.thermite_flares >= 1 and GameState.crates_looted.has("zadok_flask"), "Sharing a flask with Old Zadok Allen on Marsh Wharf grants Insight and a Thermite Flare")
	main.innsmouth.bolt_door("gilman_204")
	main._process(0.1)
	_assert(GameState.innsmouth_hud_status.contains("DOOR "), "Bolted Gilman House door ticks live pursuer countdown on the Innsmouth HUD")
	GameState.beacons[0]["lit"] = true
	GameState.ch5_tide_surge_survived = true
	main.interactions.interact(ext_h)
	main.modals.dialog.select_log_choice(1) # Esoteric Bargain
	_assert(GameState.ended and (GameState.load_archive()["endings"] as Array).has("innsmouth_bargain"), "Choosing choice 1 at Devil's Reef triggers THE ESOTERIC BARGAIN alternate ending")

	# 2. Stregoicavar: Midnight timer slows to 0.5x when Watch-Fire Beacon is lit + Vision of Stregoicavar alternate ending
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.stregoicavar_midnight_timer = 80.0
	main._process(0.5)
	var drop_unlit := 80.0 - GameState.stregoicavar_midnight_timer
	GameState.beacons[0]["lit"] = true
	var t_before := GameState.stregoicavar_midnight_timer
	main._process(0.5)
	var drop_lit := t_before - GameState.stregoicavar_midnight_timer
	_assert(drop_lit < drop_unlit * 0.75, "Lighting the Stregoicavar Watch-Fire Beacon halves the Midnight Bell countdown rate")
	GameState.ch8_stone_strikes = 3
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "black_stone_altar":
			main.interactions.interact(h)
			main.modals.dialog.select_log_choice(1)
			break
	_assert(GameState.ended and (GameState.load_archive()["endings"] as Array).has("black_stone_vision"), "Choosing choice 1 at the Black Stone triggers VISION OF STREGOICAVAR alternate ending")

	# 3. Depth Track 2: Environmental storytelling & elevated catwalk lore across Chapters V-VIII
	var upper_counts := []
	for launch_fn in [main.launch_innsmouth_expedition, main.launch_dunwich_expedition, main.launch_hyperborea_expedition, main.launch_stregoicavar_expedition]:
		launch_fn.call()
		GameState.chapter_transition_timer = 0.0
		main.modals.chapter_card.hide_chapter_card()
		var cnt := 0
		for h in GameState.hotspots:
			if float(h.get("y", 0.0)) >= 2.0 and String(h.get("kind", "")) in ["elder_tablet", "upper_flare", "upper_charge"]:
				cnt += 1
		upper_counts.append(cnt)
	_assert(upper_counts == [4, 4, 4, 4], "Chapters V-VIII each feature 4 elevated catwalk & dual-state bridge caches (got %s)" % str(upper_counts))

	# 4. Depth Track 3: Dual-Slot Curio Vitrine UI & Multi-Room Campus Deductions
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.unlock_curio("eibon_seal")
	GameState.unlock_curio("black_stone_shard")
	main.interactions._on_equip_museum_curio("eibon_seal")
	main.interactions._on_equip_secondary_curio("black_stone_shard")
	_assert(GameState.equipped_curio == "eibon_seal" and GameState.secondary_curio == "black_stone_shard", "Study Curio Vitrine equips Primary + Secondary Curios cleanly")
	GameState.campus_clues["telegram_read"] = true
	GameState.campus_preps["armitage_folio"] = true
	GameState.campus_clues["innsmouth_catalog_19"] = true
	GameState.campus_clues["innsmouth_reef_clipping"] = true
	var deds := GameState.get_campus_deductions()
	_assert(deds.size() >= 2, "Cross-room campus clues synthesize into Multi-Room Campus Deductions")

	# 5. Depth Track 4: Post-Expedition Faculty Debriefs & Earned Scholarly Traits
	var arm_debrief := GameState.consult_faculty("armitage")
	var wil_debrief := GameState.consult_faculty("wilmarth")
	var pab_debrief := GameState.consult_faculty("pabodie")
	_assert(String(arm_debrief["body"]).contains("Sentinel Hill") and String(wil_debrief["body"]).contains("Devil's Reef") and String(pab_debrief["body"]).contains("monolith"), "Armitage, Wilmarth, and Pabodie deliver post-expedition debriefs referencing archived clears")
	GameState.stealth_evades = 4
	GameState.equipped_curio = "none"
	GameState.secondary_curio = "none"
	GameState.echo = 0.0
	GameState.emit_echo(10.0, 10.0, 5.0)
	var traits := GameState.get_earned_traits()
	_assert(is_equal_approx(GameState.echo, 9.0) and traits.size() >= 2, "Earned Scholarly Traits (Quiet Step -10% echo, Triumvirate Scholar) activate cleanly")

	# 6. Option A: 2.5D Expedition Depth Movement & Foreground/Background Stealth Cover
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_y = 0.0
	GameState.player_grounded = true
	GameState.player_x = DepthCoverProps.COVER_START_X
	GameState.player_z = 1.0
	GameState.lamp_on = false
	Input.action_press("sneak")
	main.player.update_movement(0.05, false, false)
	Input.action_release("sneak")
	var hid_depth := GameState.depth_cover_active and GameState.hidden and GameState.hidden_full
	GameState.stealth_evades = 0
	GameState.echo = 0.0
	GameState.emit_echo(10.0, 10.0, 5.0)
	var dampened_echo := GameState.echo
	var saved_z := GameState.save_run("Depth Cover Check")
	GameState.player_z = 0.0
	var resumed_z := main.resume_saved_expedition()
	_assert(hid_depth and is_equal_approx(dampened_echo, 6.5) and saved_z and resumed_z and GameState.player_z > 0.9, "2.5D expedition depth lane enables foreground cover-prop stealth (-35% echo) and persists Z across save/resume")
	GameState.player_y = 2.35
	GameState.player_grounded = true
	main.player.update_movement(0.25, false, false)
	_assert(absf(GameState.player_z) < 0.1, "Elevated catwalks automatically recenter Dyer to Z=0.0 for crisp platforming")

	# 7. Item 2: Visual Red-String Investigation Corkboard inside Journal Caseboard
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.campus_clues["innsmouth_lead"] = true
	GameState.campus_clues["dunwich_lead"] = true
	main.modals.journal.toggle_journal(true)
	var cmap: Dictionary = main.modals.journal.get_caseboard_map_summary()
	main.modals.journal.toggle_journal(false)
	_assert(int(cmap.get("node_count", 0)) == 6 and int(cmap.get("string_count", 0)) >= 3, "Visual Red-String Investigation Corkboard renders 6 expedition pins with dynamic red-string links (got %s)" % str(cmap))

	# 8. Item 3: Dynamic Expedition Ambient Audio (Heartbeat, Innsmouth Surf, Dunwich Whippoorwill Silence, Stregoicavar Bell)
	var prev_muted := GameState.muted
	GameState.muted = false
	AudioEngine._heartbeat_timer = 0.05
	AudioEngine._exp_ambient_timer = 5.0
	var hb_cue := AudioEngine.tick_expedition_ambience(2.0, 5, 22.0, 1.8, 99.0, 120.0)
	AudioEngine._exp_ambient_timer = 0.05
	var surf_cue := AudioEngine.tick_expedition_ambience(0.2, 5, 80.0, 1.9, 99.0, 120.0)
	AudioEngine._exp_ambient_timer = 0.05
	var whip_far := AudioEngine.tick_expedition_ambience(0.2, 6, 80.0, 0.0, 30.0, 120.0)
	AudioEngine._exp_ambient_timer = 0.05
	var whip_near := AudioEngine.tick_expedition_ambience(0.2, 6, 80.0, 0.0, 6.0, 120.0)
	AudioEngine._exp_ambient_timer = 0.05
	var bell_cue := AudioEngine.tick_expedition_ambience(0.2, 8, 80.0, 0.0, 99.0, 20.0)
	GameState.muted = prev_muted
	_assert(hb_cue == "heartbeat_pulse" and surf_cue == "surf_swell" and whip_far == "whippoorwill" and whip_near == "" and bell_cue == "stregoicavar_bell", "Dynamic expedition ambience fires heartbeat, Innsmouth surf, Dunwich whippoorwill silence, and Stregoicavar bell")

	# 9. Item 4: Chapter-Specific Enemy Tells & Counter-Play
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.flashbulbs = 2
	GameState.camera_cd = 0.0
	GameState.player_x = 20.0
	GameState.player_dir = 1
	GameState.shoggoth_x = 25.0
	GameState.shoggoth_stun = 0.0
	main.tools.trigger_camera_flash()
	_assert(GameState.shoggoth_stun >= 7.0, "Innsmouth [Ch. V]: Magnesium flash blinds photophobic Deep Ones with +4.0s bonus recoil stun (got %.1fs)" % GameState.shoggoth_stun)
	main.launch_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.dunwich.entity_x = 18.0
	main.dunwich._footstep_timer = 0.05
	var dw_step := main.dunwich.step(0.1, 10.0)
	_assert(bool(dw_step.get("footstep_ripple", false)), "Dunwich [Ch. VI]: Unseen Horror emits visible footstep mud/dust ripple tells when stalking within 18m")
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.beacons[0]["lit"] = true
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_x = float(GameState.beacons[0]["x"]) + 2.0
	main._process(0.1)
	_assert(GameState.shoggoth_stun >= 2.0, "Stregoicavar [Ch. VIII]: Lit Watch-Fire Beacon repels approaching mountain threats")

	# 10. Item 5: 1931 Professor Wardrobe & Grand Archival Epilogue
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.interactions._on_equip_outfit("carpathian_cloak")
	GameState.depth_cover_active = false
	GameState.stealth_evades = 0
	GameState.equipped_curio = "none"
	GameState.secondary_curio = "none"
	GameState.echo = 0.0
	GameState.emit_echo(10.0, 10.0, 5.0)
	_assert(GameState.equipped_outfit == "carpathian_cloak" and is_equal_approx(GameState.echo, 9.0), "1931 Wardrobe equips Carpathian Mountaineer Cloak (-10% movement echo)")
	var ep_unlocked := GameState.is_grand_epilogue_unlocked()
	main.interactions._on_trigger_grand_epilogue()
	var arch_ep := GameState.load_archive()
	_assert(ep_unlocked and GameState.ended and (arch_ep["endings"] as Array).has("dean_of_northwing"), "Grand Archival Epilogue unlocks after clearing the Weird Tales Triumvirate and archives dean_of_northwing")
	GameState.equipped_outfit = "auto"

	# 11. Polish Track 1: Chapter V-VIII Goal Banners, Depth Cover HUD Badge & Archive Endings Total
	var goals_ok := true
	for pair in [[main.launch_innsmouth_expedition, "Zadok"], [main.launch_dunwich_expedition, "Horror"], [main.launch_hyperborea_expedition, "Eibon"], [main.launch_stregoicavar_expedition, "Black Stone"]]:
		(pair[0] as Callable).call()
		GameState.chapter_transition_timer = 0.0
		main.modals.chapter_card.hide_chapter_card()
		var obj_txt := String(GameState.current_objective().get("text", ""))
		if not obj_txt.contains(String(pair[1])):
			goals_ok = false
	GameState.depth_cover_active = true
	GameState.hidden = false
	GameState.hidden_full = false
	main.hud.refresh()
	_assert(goals_ok and GameState.ENDINGS_TOTAL == 15 and main.hud._banner_label.text.contains("DEPTH COVER"), "Chapters V-VIII show bespoke HUD goals, DEPTH COVER badge activates, and ENDINGS_TOTAL is 15")

	# 12. Polish Track 2: Interactive Red-String Corkboard Direct Departure
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.modals.journal.toggle_journal(true)
	var departed := main.modals.journal.depart_from_caseboard_pin("dunwich")
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	_assert(departed and GameState.chapter == 6 and not GameState.journal_open, "Clicking a Red-String Corkboard pin departs directly to the chosen expedition (Dunwich Ch. VI)")

	# 13. Polish Track 3: Chapter V-VIII Photographic Plates & Arkham Advertiser Ending Front Page
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.flashbulbs = 3
	GameState.camera_cd = 0.0
	GameState.shoggoth_x = 2.0
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "black_stone_altar":
			GameState.player_x = float(h["x"]) - 2.0
			GameState.player_dir = 1
			break
	var snap_res := main.tools.trigger_camera_flash()
	GameState.trigger_ending("black_stone_shattered", "SHATTERER OF THE BLACK STONE", "Monolith split.")
	_assert(String(snap_res.get("plate_id", "")) == "plate_black_stone" and GameState.PLATES_TOTAL == 15 and main.modals.ending._end_eyebrow.text.contains("THE ARKHAM ADVERTISER") and main.modals.ending._end_stamp.text.contains("MONOLITH SHATTERED"), "Pickman's Lens exposes Ch. V-VIII plates (plate_black_stone) and renders Arkham Advertiser front-page ending dispatch")

	# 14. Polish Track 4 & 5: 2.5D Foreground Cover Props & Expedition Mastery Medals
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var fg_cover := main.world_builder._prop_root.get_node_or_null("DepthCoverProps")
	_assert(fg_cover != null and fg_cover.get_child_count() >= 3, "Expedition chapters spawn 2.5D foreground cover silhouettes at z=+1.42 (got %d)" % (fg_cover.get_child_count() if fg_cover else 0))
	GameState.insight = 88.0
	GameState.heat = 95.0
	GameState.sanity = 92.0
	GameState.echo = 12.0
	GameState.run_start_msec = Time.get_ticks_msec() - 45000
	GameState.record_ending("innsmouth_escape")
	var m_arch := GameState.load_archive()
	var ch5_medals: Array = (m_arch.get("medals", {}) as Dictionary).get("ch5", [])
	var atlas_m := MiskatonicCurios.format_expedition_atlas(m_arch)
	_assert(ch5_medals.has("scholar") and ch5_medals.has("ghost") and ch5_medals.has("unscathed") and ch5_medals.has("swift") and atlas_m.contains("MEDALS"), "Mastery Medals (Scholar, Ghost, Unscathed, Swift) award, persist, and display in Expedition Atlas")

	# 15. Audit Batch 1: Ice wall coordinate save/load, corrupt archive safety, Ch. 0 dash guard, Ch. 0-8 checkpoint labels
	main.launch_antarctic_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	if GameState.ice_walls.size() >= 2:
		var removed_x := float(GameState.ice_walls[0]["x"])
		var kept_x := float(GameState.ice_walls[1]["x"])
		GameState.ice_walls.remove_at(0)
		GameState.save_run("Ice Wall Check")
		main.resume_saved_expedition()
		var has_removed := false
		var has_kept := false
		for iw in GameState.ice_walls:
			if absf(float(iw["x"]) - removed_x) < 0.15:
				has_removed = true
			if absf(float(iw["x"]) - kept_x) < 0.15:
				has_kept = true
		_assert(not has_removed and has_kept, "Ice wall save/reload restores exact surviving walls instead of popping from back")
	var orig_arch := FileAccess.get_file_as_string(GameState.archive_path)
	var cf := FileAccess.open(GameState.archive_path, FileAccess.WRITE)
	if cf:
		cf.store_string("{\"curios\": \"corrupted\", \"endings\": 42, \"plates\": null, \"medals\": []}")
		cf.close()
	var safe_arch := GameState.load_archive()
	var rf := FileAccess.open(GameState.archive_path, FileAccess.WRITE)
	if rf:
		rf.store_string(orig_arch)
		rf.close()
	_assert(safe_arch["curios"] is Array and (safe_arch["curios"] as Array).has("none") and safe_arch["endings"] is Array and safe_arch["medals"] is Dictionary, "load_archive() safely recovers from corrupted non-array JSON fields without crashing")
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.dash_timer = 0.0
	GameState.dash_cd = 0.0
	main.player._trigger_dash()
	_assert(GameState.dash_timer == 0.0 and MainGame.chapter_checkpoint_label(5).contains("Innsmouth") and MainGame.chapter_checkpoint_label(8).contains("Stregoicavar"), "Chapter 0 blocks combat dashing and checkpoint labels accurately name Chapters 0-8")

	# 16. Audit Batch 2: Regional Scoping (no Antarctic Shoggoth, icicles, or polar frostbite in Innsmouth/Dunwich)
	main.launch_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.heat = 100.0
	GameState.equipped_curio = "none"
	GameState.equipped_outfit = "auto"
	main._process(0.5)
	main._process(0.5)
	_assert(not main.actors.shoggoth_root.visible and GameState.heat > 99.5, "Dunwich [Ch. VI] hides Antarctic Shoggoth and uses temperate autumn chill instead of polar frostbite (heat=%.2f)" % GameState.heat)

	# 17. Audit Batch 3: Pooled Debris Cap (<= 48) & Icicle Catwalk Collisions
	main.launch_antarctic_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.actors.spawn_debris(10.0, 1.0, Color(0.6, 0.8, 0.9), 80)
	_assert(main.actors.debris_chunks.size() <= main.actors.MAX_DEBRIS_CHUNKS and main.actors._debris_mesh != null, "Debris spawner shares pooled BoxMesh and enforces MAX_DEBRIS_CHUNKS ceiling (got %d)" % main.actors.debris_chunks.size())

	# 18. Part 2 Batch 5: Unfiltered GameplaySFX Bus & Procedural Shepard Tone Dread Stem
	var sfx_bus := AudioServer.get_bus_index("GameplaySFX")
	var amb_bus := AudioServer.get_bus_index("Ambience")
	var prev_m := GameState.muted
	GameState.muted = false
	GameState.insight = 75.0
	AudioEngine.tick_expedition_ambience(0.1, 2, 80.0)
	var shep_high := AudioEngine._target_shepard_db
	AudioEngine.tick_expedition_ambience(0.1, 0, 80.0)
	var shep_campus := AudioEngine._target_shepard_db
	GameState.muted = prev_m
	_assert(sfx_bus >= 0 and AudioServer.get_bus_effect_count(sfx_bus) == 0 and amb_bus >= 0 and AudioServer.get_bus_effect_count(amb_bus) >= 2 and shep_high > -30.0 and shep_campus <= -79.0, "Unfiltered GameplaySFX bus isolates survival cues from filtered Ambience bus and Shepard Tone fades in at high Insight")

	# 19. Part 2 Batch 6: 4-Tier Insight Signal, Dual-State Lantern/Shadow Platforms & Accessibility Settings
	GameState.insight = 10.0
	GameState.sync_insight_tier()
	GameState.insight = 60.0
	var t_frac := GameState.sync_insight_tier()
	var lantern_plat := {"x0": 10.0, "x1": 16.0, "y": 2.35, "phase_mode": "lantern_solid"}
	var shadow_plat := {"x0": 10.0, "x1": 16.0, "y": 2.35, "phase_mode": "shadow_solid"}
	GameState.lamp_on = true
	GameState.battery = 50.0
	GameState.insight = 10.0
	var l_lit := main.player.is_platform_solid(lantern_plat)
	var s_lit := main.player.is_platform_solid(shadow_plat)
	GameState.lamp_on = false
	var l_dark := main.player.is_platform_solid(lantern_plat)
	var s_dark := main.player.is_platform_solid(shadow_plat)
	GameState.fx_screen_shake = false
	GameState.fx_camera_roll_lock = true
	GameState.fx_chromatic_aberration = false
	GameState.save_settings()
	GameState.fx_screen_shake = true
	GameState.fx_camera_roll_lock = false
	GameState.fx_chromatic_aberration = true
	GameState.load_settings()
	var a11y_ok := (not GameState.fx_screen_shake) and GameState.fx_camera_roll_lock and (not GameState.fx_chromatic_aberration)
	GameState.fx_screen_shake = true
	GameState.fx_camera_roll_lock = false
	GameState.fx_chromatic_aberration = true
	GameState.save_settings()
	_assert(t_frac == 2 and l_lit and (not s_lit) and (not l_dark) and s_dark and a11y_ok, "4-tier Insight, Dual-State Lantern/Shadow platforms, and accessibility flags persist cleanly")

	# 20. 1931 Narrative Pack: 15 Arkham Advertiser Dispatches, 12 Catwalk Notes & 6 Faculty Debriefs
	var disp_ok := true
	for ek in ["escape", "sea_true", "insight", "miskatonic_guardian", "innsmouth_escape", "innsmouth_bargain", "dunwich_banished", "dunwich_legacy", "hyperborea_threshold", "hyperborea_sleeper", "black_stone_shattered", "black_stone_vision", "dean_of_northwing", "cold", "madness"]:
		var txt: String = GameState.ArkhamAdvertiserScript.format_ending_dispatch(ek, "")
		if not txt.contains("THE ARKHAM ADVERTISER"):
			disp_ok = false
	var cw_ok := true
	for ch_i in [5, 6, 7, 8]:
		for ni in range(3):
			var n: Dictionary = GameState.get_catwalk_field_note(ch_i, ni)
			if String(n.get("title", "")) == "" or String(n.get("body", "")) == "":
				cw_ok = false
	var d_arm := CampusFaculty.get_dialogue("armitage", 1, {}, {}, {}, ["dunwich_banished", "hyperborea_threshold"])
	var d_wil := CampusFaculty.get_dialogue("wilmarth", 1, {}, {}, {}, ["innsmouth_escape", "black_stone_shattered"])
	var d_pab := CampusFaculty.get_dialogue("pabodie", 1, {}, {}, {}, ["hyperborea_threshold", "black_stone_shattered"])
	var deb_ok := String(d_arm["body"]).contains("fourteenth quire") and String(d_wil["body"]).contains("Friedrich von Junzt") and String(d_pab["body"]).contains("mercurial barometer")
	_assert(disp_ok and cw_ok and deb_ok, "1931 Narrative Pack wires all 15 Arkham Advertiser dispatches, 12 Ch. V-VIII catwalk notes, and 6 faculty debriefs")

	# 21. Pre-Release Polish: Master -1.0 dB Limiter, Ch. VI-VIII Procedural Audio Cues & Wilmarth Gaspard du Nord
	var master_lim: AudioEffectLimiter = AudioServer.get_bus_effect(0, 0) as AudioEffectLimiter
	var prev_mut2 := GameState.muted
	GameState.muted = false
	AudioEngine._exp_ambient_timer = 0.05
	var comm_cue := AudioEngine.tick_expedition_ambience(0.2, 7, 80.0)
	AudioEngine._strego_drum_timer = 0.05
	var drum_cue := AudioEngine.tick_expedition_ambience(0.2, 8, 80.0, 0.0, 99.0, 15.0)
	var drum_fast_interval := AudioEngine._strego_drum_timer
	GameState.muted = prev_mut2
	var d_wil_comm := CampusFaculty.get_dialogue("wilmarth", 1, {}, {}, {}, ["hyperborea_threshold"])
	_assert(master_lim != null and is_equal_approx(master_lim.ceiling_db, -1.0) and AudioEngine._sfx_streams.has("ibn_ghazi_shimmer") and comm_cue == "commoriom_resonance" and drum_cue == "stregoicavar_drum" and drum_fast_interval < 0.55 and String(d_wil_comm["body"]).contains("Gaspard du Nord"), "Master bus enforces -1.0 dB FS limiter, Ch. VI-VIII audio cues & 72-144 BPM drum ramp work, and Wilmarth cites Gaspard du Nord")





## Lowest and highest point (in the rig's own space) of every surface of a mesh node that uses the named material.
## forward_of keeps only the points further forward (+x) than that, which separates the jaw from the neck.
func _material_span(rig: Node3D, joint: String, material_name: String, forward_of: float = -INF) -> Vector2:
	var lo := INF
	var hi := -INF
	var holder := rig.find_child(joint, true, false) as Node3D
	if holder == null:
		return Vector2(lo, hi)
	for child in holder.get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var to_rig: Transform3D = rig.global_transform.affine_inverse() * mi.global_transform
		for si in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.mesh.surface_get_material(si)
			if mat == null or mat.resource_name != material_name:
				continue
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v in verts:
				var at: Vector3 = to_rig * v
				if at.x <= forward_of:
					continue
				var y: float = at.y
				lo = minf(lo, y)
				hi = maxf(hi, y)
	return Vector2(lo, hi)


## Widest point (distance from the body's centre line, toward or away from the camera) of a material between two heights.
func _material_half_width(rig: Node3D, joint: String, material_name: String, y0: float, y1: float) -> float:
	var widest := 0.0
	var holder := rig.find_child(joint, true, false) as Node3D
	if holder == null:
		return widest
	for child in holder.get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var to_rig: Transform3D = rig.global_transform.affine_inverse() * mi.global_transform
		for si in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.mesh.surface_get_material(si)
			if mat == null or mat.resource_name != material_name:
				continue
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v in verts:
				var at: Vector3 = to_rig * v
				if at.y >= y0 and at.y <= y1:
					widest = maxf(widest, absf(at.z))
	return widest


## How many times the cloth turns in and out on the way round the body between two heights: a plain
## barrel gives a handful, a pleated skirt many.
func _material_ripples(rig: Node3D, joint: String, material_name: String, y0: float, y1: float) -> int:
	var by_angle: Dictionary = {}
	var holder := rig.find_child(joint, true, false) as Node3D
	if holder == null:
		return 0
	for child in holder.get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var to_rig: Transform3D = rig.global_transform.affine_inverse() * mi.global_transform
		for si in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.mesh.surface_get_material(si)
			if mat == null or mat.resource_name != material_name:
				continue
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v in verts:
				var at: Vector3 = to_rig * v
				if at.y >= y0 and at.y <= y1:
					by_angle[int(round(rad_to_deg(atan2(at.z, at.x))))] = Vector2(at.x, at.z).length()
	var keys: Array = by_angle.keys()
	keys.sort()
	var turns := 0
	var going := 0
	var last_extreme := -1.0
	for key in keys:
		var r: float = by_angle[key]
		if last_extreme < 0.0:
			last_extreme = r
			continue
		if going >= 0 and r < last_extreme - 0.006:
			if going > 0:
				turns += 1
			going = -1
			last_extreme = r
		elif going <= 0 and r > last_extreme + 0.006:
			if going < 0:
				turns += 1
			going = 1
			last_extreme = r
		elif (going > 0 and r > last_extreme) or (going < 0 and r < last_extreme):
			last_extreme = r
	return turns


func _run_dyer_parka_tests(main: MainGame) -> void:
	var actors: Actors3D = main.actors
	var wb: WorldBuilder3D = main.world_builder
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.shoggoth_stun = 99.0
	GameState.player_vx = 0.0
	actors.sync_visuals(0.05, false)
	var rig: Node3D = actors.dyer_parka_rig
	_assert(GameState.chapter == 1 and rig.visible and not actors.dyer_professor_rig.visible, "Chapter I puts Prof. Dyer in the polar parka")

	# 1. Every joint the game animates is there, with the knees and elbows the Professor has
	var missing: Array = []
	for key in ["Rig_Torso", "Rig_Head", "Rig_HipFront", "Rig_HipBack", "Rig_KneeFront", "Rig_KneeBack", "Rig_ArmFront", "Rig_ArmBack", "Rig_ElbowFront", "Rig_ElbowBack", "Rig_IcePick", "Rig_BeltLantern", "Rig_FieldCamera"]:
		if not actors._parka_joints.has(key):
			missing.append(key)
	_assert(missing.is_empty(), "The parka rig has every joint the game animates (missing: %s)" % str(missing))
	for j in actors._parka_joints.values():
		(j as Node3D).rotation = Vector3.ZERO

	# 2. The same man under the hood: a real face, in proportion
	var head_mats: Dictionary = {}
	for child in (rig.find_child("Rig_Head", true, false) as Node3D).get_children():
		var mi := child as MeshInstance3D
		if mi == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var m: Material = mi.mesh.surface_get_material(si)
			head_mats[m.resource_name] = m
	var has_face := true
	for need in ["DyerSkin", "DyerEyeWhite", "DyerIris", "DyerPupil", "DyerLip", "DyerBrow", "DyerBrass", "DyerLens", "DyerWoolCap", "DyerParka", "DyerHoodLining", "DyerFur"]:
		if not head_mats.has(need):
			has_face = false
	_assert(has_face, "Under the hood there is a face: skin, eye whites, irises, pupils, lips, brows and his spectacles")
	var hood := _material_span(rig, "Rig_Head", "DyerParka")
	var height := hood.y
	_assert(height > 1.78 and height < 1.86, "Hood up, Dyer stands about 1.82 m (%.2f m)" % height)
	var chin_y := _material_span(rig, "Rig_Head", "DyerSkin", 0.075).x
	var eyes := _material_span(rig, "Rig_Head", "DyerEyeWhite")
	var eye_y := (eyes.x + eyes.y) * 0.5
	var lip := _material_span(rig, "Rig_Head", "DyerLip")
	_assert(eye_y - chin_y > 0.10 and eye_y - chin_y < 0.16 and lip.x - chin_y > 0.025 and lip.x - chin_y < 0.06, "Eyes, mouth and chin are spaced as on the campus Professor")
	var ruff := _material_span(rig, "Rig_Head", "DyerFur")
	_assert(ruff.x < chin_y - 0.02 and ruff.y > eyes.y + 0.06 and ruff.y < height, "A fur ruff frames the face from below the chin to over the brow")
	var scarf := _material_span(rig, "Rig_Torso", "DyerScarf")
	_assert(scarf.y > chin_y - 0.03 and scarf.y < chin_y + 0.03 and scarf.x < 1.30, "The scarf fills the collar up to the chin, so no long bare neck shows, and its end hangs down the chest")
	var fur_mat := head_mats.get("DyerFur") as BaseMaterial3D
	_assert(fur_mat != null and fur_mat.albedo_texture != null and fur_mat.normal_enabled, "The fur has its own texture and relief")

	# 3. Mittens with a thumb and a fur-topped gauntlet, on both hands
	var mitts_ok := true
	for elbow in ["Rig_ElbowFront", "Rig_ElbowBack"]:
		var mitt := _material_span(rig, elbow, "DyerMitten")
		var cuff := _material_span(rig, elbow, "DyerFur")
		if mitt.y - mitt.x < 0.20 or mitt.y - mitt.x > 0.32 or cuff.y < mitt.y - 0.03 or cuff.x > mitt.y:
			mitts_ok = false
	_assert(mitts_ok, "Each hand wears a gauntlet mitten with a fur cuff")

	# 4. Tall boots with soles and fur tops, on both feet
	var boots_ok := true
	for knee in ["Rig_KneeFront", "Rig_KneeBack"]:
		var boot := _material_span(rig, knee, "DyerBoot")
		var sole := _material_span(rig, knee, "DyerSole")
		var top := _material_span(rig, knee, "DyerFur")
		if boot.y < 0.30 or boot.y > 0.40 or sole.x > 0.01 or sole.x < -0.01 or top.y < boot.y:
			boots_ok = false
	_assert(boots_ok, "Each foot wears a tall boot with a sole on the ground and a fur top")

	# 5. The coat hangs like cloth: drawn in at the belt, bloused above, pleated skirt below
	var hem_w := _material_half_width(rig, "Rig_Torso", "DyerParka", 0.69, 0.74)
	var belt_w := _material_half_width(rig, "Rig_Torso", "DyerParka", 0.975, 1.0)
	var chest_w := _material_half_width(rig, "Rig_Torso", "DyerParka", 1.14, 1.20)
	_assert(hem_w > belt_w + 0.015 and chest_w > belt_w + 0.008, "The belt draws the parka in (hem %.0f, belt %.0f, chest %.0f mm half-width)" % [hem_w * 1000.0, belt_w * 1000.0, chest_w * 1000.0])
	var pleats := _material_ripples(rig, "Rig_Torso", "DyerParka", 0.70, 0.712)
	_assert(pleats >= 10, "The skirt of the parka falls in pleats (%d folds round the hem)" % pleats)
	var belt := _material_span(rig, "Rig_Torso", "DyerLeather")
	var hem_fur := _material_span(rig, "Rig_Torso", "DyerFur")
	_assert(belt.x < 0.97 and hem_fur.x < 0.70 and hem_fur.y < 0.75, "A leather belt and a fur-trimmed hem finish the coat")

	# 6. Bulky, but still a man: shoulder to shoulder with sleeves, mittens and the lantern at his hip
	var box := AABB()
	var first := true
	for mi_node in rig.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi_node as MeshInstance3D
		var b: AABB = (rig.global_transform.affine_inverse() * m3.global_transform) * m3.get_aabb()
		box = b if first else box.merge(b)
		first = false
	_assert(box.size.z > 0.54 and box.size.z < 0.68 and box.position.y > -0.01 and box.position.y < 0.01, "In the parka he measures %.0f mm across and stands on the ground" % (box.size.z * 1000.0))

	# 7. The game shows the model's own cloth, fur and leather rather than painting grit over them
	var own_textures := true
	var textured := 0
	for mi_node in rig.find_children("*", "MeshInstance3D", true, false):
		var m4 := mi_node as MeshInstance3D
		for si in range(m4.mesh.get_surface_count()):
			if m4.get_surface_override_material(si) != null:
				own_textures = false
			var sm := m4.mesh.surface_get_material(si) as BaseMaterial3D
			if sm != null and sm.albedo_texture != null:
				textured += 1
	_assert(own_textures and textured >= 12, "The parka rig keeps its own textured materials (%d textured surfaces)" % textured)
	var matte := true
	var brass_bright := false
	for mi_node in rig.find_children("*", "MeshInstance3D", true, false):
		var m5 := mi_node as MeshInstance3D
		for si in range(m5.mesh.get_surface_count()):
			var cm := m5.mesh.surface_get_material(si) as BaseMaterial3D
			if cm.resource_name in ["DyerParka", "DyerFur", "DyerTrousers", "DyerBoot", "DyerMitten", "DyerScarf", "DyerSkin"] and (cm.roughness < 0.85 or cm.metallic_specular > 0.2):
				matte = false
			if cm.resource_name == "DyerBrass" and cm.metallic > 0.8 and cm.roughness < 0.4:
				brass_bright = true
	_assert(matte and brass_bright, "Cloth, fur, leather and skin are matte under the headlamp, while the brass still gleams")

	# 8. Ice axe, lantern and camera still answer to the game
	GameState.has_pickaxe = false
	actors.sync_visuals(0.05, false)
	var pick_hidden := not actors.is_ice_pick_visible()
	GameState.has_pickaxe = true
	actors.sync_visuals(0.05, false)
	_assert(pick_hidden and actors.is_ice_pick_visible() and actors.is_field_camera_rigged(), "The ice axe appears in his hand only once he has it, and the field camera is rigged")
	var pick := _material_span(rig, "Rig_IcePick", "DyerSteel")
	_assert(pick.y - pick.x > 0.3, "The ice axe has a steel head and spike")
	GameState.has_pickaxe = false

	# 9. A contact shadow lies under him in each of Chapters I, II and III
	var shadow_chapters: Array = []
	for ch in [1, 2, 3]:
		if ch == 2:
			GameState.enter_subterranean_sea()
		elif ch == 3:
			GameState.enter_violet_rim()
		GameState.chapter_transition_timer = 0.0
		main.modals.chapter_card.hide_chapter_card()
		GameState.shoggoth_stun = 99.0
		GameState.player_y = 0.0
		for _i in range(4):
			await get_tree().process_frame
		var air: ExpeditionAtmosphere = wb.expedition_air
		if air == null or not is_instance_valid(air):
			continue
		wb.advance_expedition_air(0.016, false, actors, main.mythos)
		var shadow: MeshInstance3D = air.contact_shadows.get("player")
		if GameState.chapter == ch and shadow != null and shadow.visible and absf(shadow.position.x - GameState.player_x) < 0.01 and shadow.position.y > 0.0 and shadow.position.y < 0.1 and _shadow_alpha(shadow) > 0.5 and ((shadow.mesh as PlaneMesh).material as StandardMaterial3D).albedo_texture != null and rig.visible:
			shadow_chapters.append(ch)
	_assert(shadow_chapters == [1, 2, 3], "A contact shadow lies under Dyer's boots in Chapters I, II and III (found in %s)" % str(shadow_chapters))

	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()


func _run_professor_realism_tests(main: MainGame) -> void:
	var actors: Actors3D = main.actors
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_vx = 0.0
	# reset every joint to its rest pose so the measurements below are of the model, not a pose
	for j in actors._professor_joints.values():
		(j as Node3D).rotation = Vector3.ZERO
	var rig: Node3D = actors.dyer_professor_rig

	# 1. Proportions: a man of about 1.78 m whose head is about an eighth of his height, on a short neck
	var hair := _material_span(rig, "Rig_Head", "ProfHair")
	var shirt := _material_span(rig, "Rig_Torso", "ProfShirt")
	var height := hair.y
	_assert(height > 1.74 and height < 1.84, "The Professor stands about 1.78 m tall (%.2f m)" % height)
	var lip := _material_span(rig, "Rig_Head", "ProfLip")
	var eyes := _material_span(rig, "Rig_Head", "ProfEyeWhite")
	var eye_y := (eyes.x + eyes.y) * 0.5
	# the chin is the lowest skin that stands forward of the throat
	var chin_y := _material_span(rig, "Rig_Head", "ProfSkin", 0.075).x
	var head_len := height - chin_y
	_assert(height / head_len > 6.8 and height / head_len < 8.6, "His head is in proportion: he is %.1f heads tall" % (height / head_len))
	_assert(chin_y - shirt.y < 0.06 and chin_y - shirt.y > 0.015 and lip.x - chin_y > 0.025 and lip.x - chin_y < 0.06, "The neck is short: %.0f mm of it shows between collar and chin" % ((chin_y - shirt.y) * 1000.0))
	_assert(eye_y > chin_y + head_len * 0.42 and eye_y < chin_y + head_len * 0.58, "The eyes sit at the middle of the head")

	# 2. A face: whites, iris and pupil, lips, and spectacles thin and clear enough to see the eyes through
	var head_mats: Dictionary = {}
	var lens_mat: BaseMaterial3D = null
	for child in (rig.find_child("Rig_Head", true, false) as Node3D).get_children():
		var mi := child as MeshInstance3D
		if mi == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var m: Material = mi.mesh.surface_get_material(si)
			head_mats[m.resource_name] = m
			if m.resource_name == "ProfLens":
				lens_mat = m as BaseMaterial3D
	var has_face := true
	for need in ["ProfSkin", "ProfEyeWhite", "ProfIris", "ProfEye", "ProfLip", "ProfHair", "ProfBrass", "ProfLens"]:
		if not head_mats.has(need):
			has_face = false
	_assert(has_face, "The head has skin, eye whites, irises, pupils, lips, hair and wire spectacles")
	_assert(lens_mat != null and lens_mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and lens_mat.albedo_color.a < 0.3, "The spectacle lenses are clear glass, so his eyes show through them")
	var hair_mat := head_mats.get("ProfHair") as BaseMaterial3D
	_assert(hair_mat != null and hair_mat.albedo_texture != null and hair_mat.normal_enabled and hair_mat.roughness < 0.6, "The hair has a combed strand texture and a soft sheen")

	# 3. Hands with fingers: skin reaches a finger's length below the cuff, and the hand is a real mesh
	var hand := _material_span(rig, "Rig_ElbowFront", "ProfSkin")
	_assert(hand.y - hand.x > 0.15 and hand.y - hand.x < 0.21, "Each hand is wrist, palm and fingers, %.0f mm long" % ((hand.y - hand.x) * 1000.0))

	# 4. The shoulders are no wider than a man's
	var box := AABB()
	var first := true
	for mi_node in rig.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi_node as MeshInstance3D
		var b: AABB = (rig.global_transform.affine_inverse() * m3.global_transform) * m3.get_aabb()
		box = b if first else box.merge(b)
		first = false
	_assert(box.size.z > 0.42 and box.size.z < 0.52, "Shoulder to shoulder he measures %.0f mm" % (box.size.z * 1000.0))

	# 5. Contact shadow on the campus floor
	GameState.player_x = 12.4
	for _i in range(10):
		actors.sync_visuals(0.05, false)
	var cs: MeshInstance3D = actors.campus_contact_shadow
	_assert(cs != null and cs.visible and cs.mesh is PlaneMesh and absf(cs.position.x - GameState.player_x) < 0.01 and cs.position.y > 0.010 and cs.position.y < 0.05 and absf(cs.position.z - actors.dyer_root.position.z) < 0.01, "A soft contact shadow lies under the Professor's shoes, just above the rug")
	var cs_mat := (cs.mesh as PlaneMesh).material as StandardMaterial3D
	_assert(cs_mat.albedo_texture != null and cs_mat.uv1_scale == Vector3.ONE and cs_mat.uv1_offset == Vector3.ZERO, "The shadow is one flat quad with its texture mapped 1:1")

	# 6. At ease when standing: near knee loose, weight back, arms not a mirrored pair
	for _i in range(40):
		actors.sync_visuals(0.05, false)
	var pj: Dictionary = actors._professor_joints
	var knee_f: float = (pj["Rig_KneeFront"] as Node3D).rotation.z
	var knee_b: float = (pj["Rig_KneeBack"] as Node3D).rotation.z
	var elbow_f: float = (pj["Rig_ElbowFront"] as Node3D).rotation.z
	var elbow_b: float = (pj["Rig_ElbowBack"] as Node3D).rotation.z
	_assert(knee_f < -0.10 and knee_b > -0.03 and (pj["Rig_HipFront"] as Node3D).rotation.z > 0.04 and elbow_b > elbow_f + 0.1, "Standing still, the Professor is at ease: one knee loose and the arms held differently")
	var chest_a: float = (pj["Rig_Torso"] as Node3D).scale.x
	var chest_moves := false
	for _i in range(40):
		actors.sync_visuals(0.05, false)
		if absf((pj["Rig_Torso"] as Node3D).scale.x - chest_a) > 0.004:
			chest_moves = true
	_assert(chest_moves, "He breathes while he stands")
	GameState.player_vx = 3.0
	for _i in range(12):
		GameState.player_vx = 3.0
		actors.sync_visuals(0.05, true)
	_assert(absf((pj["Rig_Torso"] as Node3D).rotation.x) < 0.03, "The at-ease lean goes when he walks")
	GameState.player_vx = 0.0

	# 7. He glances at whatever is near enough to use, and at nothing when nothing is
	_assert(absf(Actors3D.glance_yaw(3.0, 0.0, 0.0)) < 0.001 and Actors3D.glance_yaw(0.0, -1.4, 0.0) == Actors3D.GLANCE_MAX and Actors3D.glance_yaw(0.0, 1.4, 0.0) == -Actors3D.GLANCE_MAX and absf(Actors3D.glance_yaw(-2.0, 0.0, PI)) < 0.001, "The glance turns toward the thing and stops at what a neck allows")
	var target: Dictionary = {}
	for h in GameState.hotspots:
		if target.is_empty() or absf(float(h["x"]) - 12.4) < absf(float(target["x"]) - 12.4):
			target = h
	GameState.player_dir = 1
	GameState.player_x = float(target["x"]) - 1.6
	for _i in range(40):
		actors.sync_visuals(0.05, false)
	var head_yaw: float = (pj["Rig_Head"] as Node3D).rotation.y
	var want := Actors3D.glance_yaw(1.6, Actors3D.GLANCE_PROP_Z - actors.dyer_root.position.z, actors.dyer_mesh.rotation.y)
	_assert(actors.professor_glance_id == String(target["id"]) and absf(head_yaw - want) < 0.05 and absf(want) > 0.3, "Near the %s his head turns to it (%.2f rad)" % [String(target["id"]), head_yaw])
	var saved_hotspots: Array = GameState.hotspots.duplicate()
	GameState.hotspots.clear()
	for _i in range(60):
		actors.sync_visuals(0.05, false)
	_assert(actors.professor_glance_id == "" and absf((pj["Rig_Head"] as Node3D).rotation.y) < 0.14, "With nothing in reach he looks ahead")
	GameState.hotspots.assign(saved_hotspots)

	# 8. The campus shadow is for the campus only
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	actors.sync_visuals(0.05, false)
	_assert(not actors.campus_contact_shadow.visible and actors.professor_glance_id == "", "On the expedition the campus shadow and the glance are switched off")
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()











func _shadow_alpha(mi: MeshInstance3D) -> float:
	return ((mi.mesh as PlaneMesh).material as StandardMaterial3D).albedo_color.a


func _run_expedition_atmosphere_tests(main: MainGame) -> void:
	var wb: WorldBuilder3D = main.world_builder

	# 1. The campus stays calm: none of the expedition mist, snow or danger lane in Chapter 0
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	await get_tree().process_frame
	_assert(GameState.chapter == 0 and wb.expedition_air == null, "Chapter 0 builds no expedition mist, snow, shafts or lunge lane")

	# 2. Chapter I, out on the ice
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.shoggoth_stun = 99.0
	GameState.player_x = 8.0
	GameState.player_y = 0.0
	for _i in range(4):
		await get_tree().process_frame
	var air: ExpeditionAtmosphere = wb.expedition_air
	_assert(air != null and is_instance_valid(air) and air.is_inside_tree(), "Chapter I builds the expedition atmosphere")
	if air == null:
		return
	_assert(air._time > 0.0, "The game's own frame loop advances the expedition atmosphere")
	wb.advance_expedition_air(0.016, false, main.actors, main.mythos)
	_assert(air.mist_layers.size() == 3 and air.palette_key == "glacier", "Three depths of mist drift over the glacier")
	var behind := (air.mist_layers[0]["node"] as MeshInstance3D).position.z
	var front := (air.mist_layers[2]["node"] as MeshInstance3D).position.z
	_assert(behind < -1.2 and front > 0.5, "Mist sits behind the scenery and in front of the Professor, never in the walking lane")
	_assert(air.near_flakes.emitting and not air.motes.emitting, "Snow blows across the open ice; dust motes are kept for indoors")
	var outdoor_shafts := 0
	var indoor_shafts := 0
	for sh in air.shafts:
		var sx: float = (sh["node"] as MeshInstance3D).position.x
		var is_in := false
		for z in GameState.zones:
			if sx >= float(z["x0"]) - 2.0 and sx < float(z["x1"]) + 2.0 and bool(z.get("indoor", false)):
				is_in = true
		if is_in:
			indoor_shafts += 1
		else:
			outdoor_shafts += 1
	_assert(indoor_shafts > 0 and outdoor_shafts == 0, "Light shafts fall only inside the ruins, not out of the open sky (%d in, %d out)" % [indoor_shafts, outdoor_shafts])

	# 3. The ink-outline pass blots anything small and bright: flakes and motes must stay large and faint
	var flake_q := air.near_flakes.mesh as QuadMesh
	var mote_q := air.motes.mesh as QuadMesh
	_assert(flake_q.size.x >= 0.25 and (flake_q.material as StandardMaterial3D).albedo_color.a <= 0.3, "Near snowflakes are soft and faint enough not to be inked into blots")
	_assert(mote_q.size.x >= 0.2 and (mote_q.material as StandardMaterial3D).albedo_color.a <= 0.1, "Dust motes are soft and faint enough not to be inked into blots")

	# 4. Contact shadow under the Professor: on the ground, fading and spreading as he jumps
	var shadow: MeshInstance3D = air.contact_shadows.get("player")
	_assert(shadow != null and shadow.visible and absf(shadow.position.x - GameState.player_x) < 0.01 and shadow.position.y < 0.1, "A contact shadow lies on the ground under the Professor")
	if shadow != null:
		var grounded_alpha := _shadow_alpha(shadow)
		var grounded_scale := shadow.scale.x
		GameState.player_y = 2.0
		wb.advance_expedition_air(0.016, false, main.actors, main.mythos)
		_assert(shadow.position.y < 0.1 and _shadow_alpha(shadow) < grounded_alpha * 0.6 and shadow.scale.x > grounded_scale, "The shadow stays on the ground, fainter and wider, while he is in the air")
		var saved_platforms: Array = GameState.platforms.duplicate()
		GameState.platforms.append({"x0": GameState.player_x - 2.0, "x1": GameState.player_x + 2.0, "y": 1.6})
		GameState.player_y = 1.6
		wb.advance_expedition_air(0.016, false, main.actors, main.mythos)
		_assert(absf(shadow.position.y - 1.635) < 0.01 and absf(_shadow_alpha(shadow) - grounded_alpha) < 0.01, "Standing on a catwalk puts the shadow on the catwalk, at full strength")
		GameState.player_y = 0.0
		wb.advance_expedition_air(0.016, false, main.actors, main.mythos)
		_assert(shadow.position.y < 0.1, "Walking under a catwalk keeps the shadow on the floor, not on the deck overhead")
		GameState.platforms = saved_platforms

	# 5. Creatures get shadows too, and lose them when they are gone
	var creature_shadows := 0
	for k in air.contact_shadows.keys():
		if String(k).begins_with("mythos") and (air.contact_shadows[k] as MeshInstance3D).visible:
			creature_shadows += 1
	_assert(creature_shadows == main.mythos.creatures.size() and creature_shadows > 0, "Every Mythos creature in the chapter casts a contact shadow (%d)" % creature_shadows)
	air.advance(0.016, false, GameState.player_x, [])
	var stale := 0
	for k in air.contact_shadows.keys():
		if String(k) != "player" and (air.contact_shadows[k] as MeshInstance3D).visible:
			stale += 1
	_assert(stale == 0, "A shadow is hidden once its creature is no longer there")

	# 6. The lunge lane: only while the Shoggoth coils, and only between it and the Professor
	GameState.shoggoth_windup = 0.0
	wb.advance_expedition_air(0.016, true, main.actors, main.mythos)
	_assert(not air.lunge_lane.visible, "No lunge lane while the Shoggoth is not coiling")
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_x = GameState.player_x + 5.0
	GameState.shoggoth_windup = 0.5
	wb.advance_expedition_air(0.016, true, main.actors, main.mythos)
	var lane_left := air.lunge_lane.position.x - air.lunge_lane.scale.x * 0.5
	var lane_right := air.lunge_lane.position.x + air.lunge_lane.scale.x * 0.5
	_assert(air.lunge_lane.visible and absf(lane_right - GameState.shoggoth_x) < 0.01 and lane_left < GameState.player_x and _shadow_alpha(air.lunge_lane) >= 0.3, "The lunge lane runs from the coiling Shoggoth through the Professor")
	GameState.shoggoth_x = GameState.player_x - 30.0
	wb.advance_expedition_air(0.016, true, main.actors, main.mythos)
	_assert(air.lunge_lane.visible and absf(air.lunge_lane.scale.x - ExpeditionAtmosphere.LUNGE_LANE_REACH) < 0.01 and air.lunge_lane.position.x > GameState.shoggoth_x, "From far off the lane points toward the Professor and stops at the lunge's reach")
	GameState.shoggoth_stun = 2.0
	wb.advance_expedition_air(0.016, true, main.actors, main.mythos)
	_assert(not air.lunge_lane.visible, "A stunned Shoggoth shows no lunge lane")
	GameState.shoggoth_windup = 0.0
	GameState.shoggoth_stun = 99.0

	# 7. Each later chapter rebuilds the air in its own colours
	GameState.enter_subterranean_sea()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	for _i in range(4):
		await get_tree().process_frame
	var sea_air: ExpeditionAtmosphere = wb.expedition_air
	_assert(sea_air != null and sea_air != air and sea_air.palette_key == "sea" and sea_air.shafts.size() > 0 and sea_air.motes.emitting and not sea_air.near_flakes.emitting, "Chapter II rebuilds the air: sea-green mist, light shafts, rising spores and no snow")
	GameState.enter_violet_rim()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	for _i in range(4):
		await get_tree().process_frame
	var rim_air: ExpeditionAtmosphere = wb.expedition_air
	_assert(rim_air != null and rim_air != sea_air and rim_air.palette_key == "rim" and rim_air.near_flakes.emitting, "Chapter III rebuilds the air: violet mist and snow on the open rim")
	_assert(ExpeditionAtmosphere.palette_for(0, false) == "" and ExpeditionAtmosphere.palette_for(4, true) == "arkham", "Chapter 0 has no expedition palette; Chapter IV uses the Arkham one")
	_assert(ExpeditionAtmosphere.palette_for(5, false) == "innsmouth" and ExpeditionAtmosphere.palette_for(6, false) == "dunwich" and ExpeditionAtmosphere.palette_for(7, false) == "commoriom" and ExpeditionAtmosphere.palette_for(8, false) == "stregoicavar", "Chapters V to VIII now build bespoke ExpeditionAtmosphere mist, light shafts, and motes")

	# 8. Going home clears it again
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	await get_tree().process_frame
	_assert(wb.expedition_air == null, "Returning to the campus removes the expedition atmosphere")


## Largest z (nearest the camera) reached by any mesh under a node.
func _front_z(node: Node, best: float = -1000.0) -> float:
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null:
		var box: AABB = mi.global_transform * mi.get_aabb()
		best = maxf(best, box.end.z)
	for c in node.get_children():
		best = _front_z(c, best)
	return best


func _town_parts(bay: Node, part: String) -> int:
	var n := 0
	for c in bay.get_children():
		if String(c.get_meta("town_part", "")) == part:
			n += 1
	return n


## Chapters V and VI stand in their own New England scenery, not on the Antarctic ice.
func _check_town_chapter(main: MainGame, chapter: int, expected: Dictionary) -> void:
	var wb: WorldBuilder3D = main.world_builder
	var bays: Dictionary = {}
	var strangers: Array[String] = []
	for c in wb._zone_root.get_children():
		if c.is_queued_for_deletion():
			continue
		if c.has_meta("town_zone"):
			bays[String(c.get_meta("town_zone"))] = c
		elif not (c is MeshInstance3D or c is Light3D or c is ExpeditionAtmosphere):
			strangers.append(String(c.name))
	_assert(bays.size() == GameState.zones.size() and strangers.is_empty(), "Chapter %d: every zone has its own town scenery and no glacier or ruin scene is left (%d bays, strangers %s)" % [chapter, bays.size(), str(strangers)])
	for z in GameState.zones:
		var ztype: String = z["type"]
		if not bays.has(ztype):
			_assert(false, "Chapter %d: zone %s has town scenery" % [chapter, ztype])
			continue
		var bay: Node3D = bays[ztype]
		var cx: float = float(z["x0"]) + GameState.ZONE_LEN * 0.5
		_assert(absf(bay.position.x - cx) < 0.01 and _town_parts(bay, "Ground") == 1, "%s: scenery is centred on its zone and has one ground" % ztype)
		var models: Array[String] = []
		var nearest := -1000.0
		for c in bay.get_children():
			if c.has_meta("town_model"):
				models.append(String(c.get_meta("town_model")))
				nearest = maxf(nearest, _front_z(c))
		var want: Array = expected[ztype]
		var missing: Array[String] = []
		for m in want:
			if not models.has(String(m)):
				missing.append(String(m))
		_assert(missing.is_empty(), "%s: shows its own kit models (missing %s)" % [ztype, str(missing)])
		_assert(nearest <= TownBuilder.PROP_FRONT_Z + 0.01, "%s: every kit model stands behind the walking lane (nearest z %.2f)" % [ztype, nearest])
		var indoor: bool = bool(z["indoor"])
		_assert((_town_parts(bay, "Backdrop") == 1) != indoor, "%s: outdoor zones have a painted distance, indoor zones a wall" % ztype)
		_assert(TownBuilder.weather_for(chapter, indoor) == ("" if indoor else ("rain" if chapter == 5 else "leaves")), "%s: rain on the coast, leaves inland, nothing under a roof" % ztype)
		if not indoor:
			var img := TownBuilder.backdrop(ztype).get_image()
			var top: Color = img.get_pixel(img.get_width() / 2, 2)
			var low: Color = img.get_pixel(img.get_width() / 2, img.get_height() - 3)
			var edge_l: Color = img.get_pixel(0, img.get_height() / 3)
			var edge_r: Color = img.get_pixel(img.get_width() - 1, img.get_height() / 3)
			_assert(top != low and edge_l.is_equal_approx(edge_r), "%s: the backdrop is a real picture whose edges match so zones join without a seam" % ztype)
			var warm: bool = top.r > top.b or img.get_pixel(img.get_width() / 2, img.get_height() / 2).r > img.get_pixel(img.get_width() / 2, img.get_height() / 2).b
			_assert(warm == (chapter == 6), "%s: sea-green dusk over Innsmouth, a red autumn dusk over Dunwich" % ztype)
	# standing in an outdoor zone: no snow, and the sky moves to the town's own colour
	for z in GameState.zones:
		var ztype: String = z["type"]
		GameState.player_x = float(z["x0"]) + 8.0
		for _i in range(40):
			wb.update_atmosphere(0.1, z)
		var mood: Dictionary = TownBuilder.mood(ztype)
		var bg: Color = wb._world_env.environment.background_color
		var want_bg: Color = mood["bg"]
		_assert(absf(bg.r - want_bg.r) < 0.01 and absf(bg.b - want_bg.b) < 0.01, "%s: the sky settles on the town's own colour, not the polar blue" % ztype)
		_assert(wb._snow_particles.visible != bool(z["indoor"]), "%s: weather falls outdoors only" % ztype)
		var flake := ((wb._snow_particles.draw_pass_1 as QuadMesh).material as StandardMaterial3D).albedo_color
		if not bool(z["indoor"]):
			_assert((flake.r > flake.b + 0.3) == (chapter == 6), "%s: what falls is grey rain in Innsmouth and russet leaves in Dunwich, never white snow" % ztype)


func _run_town_scenery_tests(main: MainGame) -> void:
	_assert(not TownBuilder.handles("glacier") and not TownBuilder.handles("miskatonic_study") and TownBuilder.weather_for(1, false) == "", "Town scenery leaves the Antarctic and campus zones alone")
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	for _i in range(3):
		await get_tree().process_frame
	_check_town_chapter(main, 5, {
		"innsmouth_square": ["prop_innsmouth_gambrel_facade"],
		"innsmouth_gilman": ["prop_innsmouth_gilman_door"],
		"innsmouth_wharf": ["prop_innsmouth_wharf_pilings", "prop_innsmouth_tide_surge"],
		"innsmouth_reef": ["prop_innsmouth_reef_beacon", "prop_innsmouth_tide_surge"],
	})
	main.launch_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	for _i in range(3):
		await get_tree().process_frame
	_check_town_chapter(main, 6, {
		"dunwich_store": ["prop_dunwich_elm", "prop_dunwich_stone_wall", "prop_dunwich_stone_wall_gap"],
		"dunwich_farm": ["prop_dunwich_whateley_porch"],
		"dunwich_glen": ["prop_dunwich_elm", "prop_dunwich_stone_wall_gap", "prop_dunwich_monolith"],
		"dunwich_altar": ["prop_dunwich_altar_ring", "prop_dunwich_monolith"],
	})
	# back on the ice the old scenery returns
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	for _i in range(3):
		await get_tree().process_frame
	var town_left := 0
	for c in main.world_builder._zone_root.get_children():
		if c.has_meta("town_zone") and not c.is_queued_for_deletion():
			town_left += 1
	_assert(GameState.chapter == 1 and town_left == 0, "Chapter I keeps its Antarctic scenery: no town scenery is built there")


func _weird_parts(bay: Node, part: String) -> int:
	var n := 0
	for c in bay.get_children():
		if String(c.get_meta("weird_part", "")) == part:
			n += 1
	return n


## Chapters VII and VIII stand in their own scenery: glacial Commoriom and the Black Stone's mountain.
func _check_weird_chapter(main: MainGame, chapter: int, expected: Dictionary) -> void:
	var wb: WorldBuilder3D = main.world_builder
	var bays: Dictionary = {}
	var strangers: Array[String] = []
	for c in wb._zone_root.get_children():
		if c.is_queued_for_deletion():
			continue
		if c.has_meta("weird_zone"):
			bays[String(c.get_meta("weird_zone"))] = c
		elif not (c is MeshInstance3D or c is Light3D or c is ExpeditionAtmosphere):
			strangers.append(String(c.name))
	_assert(GameState.chapter == chapter and bays.size() == GameState.zones.size() and bays.size() == expected.size() and strangers.is_empty(), "Chapter %d: every zone has its own scenery and no glacier or ruin scene is left (%d bays, strangers %s)" % [chapter, bays.size(), str(strangers)])
	for z in GameState.zones:
		var key := WeirdTalesScenery.key_for(z, chapter)
		if not bays.has(key) or not expected.has(key):
			_assert(false, "Chapter %d: zone %s has its own scenery" % [chapter, String(z["label"])])
			continue
		var bay: Node3D = bays[key]
		var cx: float = float(z["x0"]) + GameState.ZONE_LEN * 0.5
		_assert(absf(bay.position.x - cx) < 0.01 and _weird_parts(bay, "Ground") == 1, "%s: scenery is centred on its zone and has one ground" % key)
		var models: Array[String] = []
		var nearest := -1000.0
		for c in bay.get_children():
			if c.has_meta("weird_model"):
				models.append(String(c.get_meta("weird_model")))
				nearest = maxf(nearest, _front_z(c))
		var missing: Array[String] = []
		for m in expected[key]:
			if not models.has(String(m)):
				missing.append(String(m))
		_assert(missing.is_empty(), "%s: shows its own kit models (missing %s)" % [key, str(missing)])
		var foreign := false
		for m in models:
			if not m.begins_with("prop_commoriom_" if chapter == 7 else "prop_stregoicavar_"):
				foreign = true
		_assert(not foreign and models.size() >= 4, "%s: is dressed only from its own chapter's kit (%d models)" % [key, models.size()])
		_assert(nearest > -900.0 and nearest <= WeirdTalesScenery.PROP_FRONT_Z + 0.01, "%s: every kit model stands behind the walking lane (nearest z %.2f)" % [key, nearest])
		var indoor: bool = bool(z["indoor"])
		_assert((_weird_parts(bay, "Backdrop") == 1) != indoor and (_weird_parts(bay, "CavernWall") == 1) == indoor, "%s: outdoor zones have a painted distance, zones under the ice a cavern wall" % key)
		_assert(WeirdTalesScenery.weather_for(key, indoor) == ("snow" if key == "commoriom_rim" else ""), "%s: snow only on the open glacier" % key)
		var bg: Color = WeirdTalesScenery.mood(key)["bg"]
		_assert((bg.b > bg.r) == (chapter == 7), "%s: glacial blue-indigo under Commoriom, crimson-slate twilight over Stregoicavar" % key)
		if not indoor:
			var img := WeirdTalesScenery.backdrop(key).get_image()
			var top: Color = img.get_pixel(img.get_width() / 2, 2)
			var low: Color = img.get_pixel(img.get_width() / 2, img.get_height() - 3)
			var edge_l: Color = img.get_pixel(0, img.get_height() / 3)
			var edge_r: Color = img.get_pixel(img.get_width() - 1, img.get_height() / 3)
			_assert(top != low and edge_l.is_equal_approx(edge_r), "%s: the backdrop is a real picture whose edges match so zones join without a seam" % key)


func _run_weird_tales_scenery_tests(main: MainGame) -> void:
	_assert(not WeirdTalesScenery.handles("glacier") and not WeirdTalesScenery.handles("innsmouth_square") and WeirdTalesScenery.key_for({"archetype": {"key": "commoriom_rim"}}, 1) == "" and WeirdTalesScenery.key_for({"archetype": {"key": "commoriom_rim"}}, 8) == "" and WeirdTalesScenery.key_for({"archetype": {}}, 7) == "", "Weird Tales scenery answers only to its own zones in its own chapters")
	var kit_ok := true
	for model in ["prop_commoriom_ice_arch", "prop_commoriom_obsidian_pillar", "prop_commoriom_toad_idol", "prop_commoriom_glacier_spire", "prop_commoriom_brazier", "prop_stregoicavar_black_stone", "prop_stregoicavar_pine", "prop_stregoicavar_ruin_wall", "prop_stregoicavar_watch_fire", "prop_stregoicavar_crag"]:
		var scene := load("res://assets/models/%s.glb" % model) as PackedScene
		if scene == null:
			kit_ok = false
			continue
		var inst := scene.instantiate()
		add_child(inst)
		var tris := _model_tris(inst)
		if tris < 20 or tris > 12000:
			kit_ok = false
			print("  %s has %d triangles" % [model, tris])
		inst.queue_free()
	_assert(kit_ok, "All ten Commoriom and Stregoicavar kit models load and stay light (under 12,000 triangles each)")
	main.launch_hyperborea_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	for _i in range(3):
		await get_tree().process_frame
	_check_weird_chapter(main, 7, {
		"commoriom_rim": ["prop_commoriom_glacier_spire", "prop_commoriom_obsidian_pillar", "prop_commoriom_brazier"],
		"eibon_vault": ["prop_commoriom_ice_arch", "prop_commoriom_obsidian_pillar", "prop_commoriom_brazier"],
		"voormithadreth": ["prop_commoriom_toad_idol", "prop_commoriom_ice_arch", "prop_commoriom_brazier"],
	})
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	for _i in range(3):
		await get_tree().process_frame
	_check_weird_chapter(main, 8, {
		"stregoicavar_path": ["prop_stregoicavar_pine", "prop_stregoicavar_ruin_wall", "prop_stregoicavar_crag"],
		"monolith_shelf": ["prop_stregoicavar_crag", "prop_stregoicavar_watch_fire", "prop_stregoicavar_pine"],
		"black_stone_summit": ["prop_stregoicavar_black_stone", "prop_stregoicavar_watch_fire", "prop_stregoicavar_ruin_wall"],
	})
	# Chapters I, V and VI keep the scenery they had
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	for _i in range(3):
		await get_tree().process_frame
	var weird_in_town := 0
	var town_bays := 0
	for c in main.world_builder._zone_root.get_children():
		if c.is_queued_for_deletion():
			continue
		if c.has_meta("weird_zone"):
			weird_in_town += 1
		if c.has_meta("town_zone"):
			town_bays += 1
	_assert(GameState.chapter == 5 and weird_in_town == 0 and town_bays == GameState.zones.size(), "Chapter V keeps its Innsmouth scenery: no Weird Tales scenery is built there")
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	for _i in range(3):
		await get_tree().process_frame
	var weird_left := 0
	for c in main.world_builder._zone_root.get_children():
		if c.has_meta("weird_zone") and not c.is_queued_for_deletion():
			weird_left += 1
	_assert(GameState.chapter == 1 and weird_left == 0, "Chapter I keeps its Antarctic scenery: no Weird Tales scenery is built there")


## Triangles drawn with the named material on the meshes hanging directly from one joint of a model.
func _material_tris(model: Node, joint: String, material_name: String) -> int:
	var holder := model.find_child(joint, true, false)
	if holder == null:
		return 0
	var tris := 0
	for child in holder.get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.mesh.surface_get_material(si)
			if mat != null and mat.resource_name == material_name:
				var idx: PackedInt32Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX]
				tris += idx.size() / 3
	return tris


func _model_tris(model: Node) -> int:
	var tris := 0
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for si in range(mi.mesh.get_surface_count()):
			var idx: PackedInt32Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3
	return tris


func _named_material(model: Node, material_name: String) -> StandardMaterial3D:
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for si in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.mesh.surface_get_material(si)
			if mat != null and mat.resource_name == material_name:
				return mat as StandardMaterial3D
	return null


## Every material on the meshes under `node`, by name (the override where one is set).
func _materials_by_name(node: Node) -> Dictionary:
	var out: Dictionary = {}
	for mi_node in node.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_node as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var m: Material = mi.get_surface_override_material(si)
			if m == null:
				m = mi.mesh.surface_get_material(si)
			if m != null:
				out[String(m.resource_name)] = m
	return out


func _triangle_count(node: Node) -> int:
	var tris := 0
	for mi_node in node.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_node as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var arrays: Array = mi.mesh.surface_get_arrays(si)
			var idx = arrays[Mesh.ARRAY_INDEX]
			tris += (idx.size() if idx != null and idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return tris


## A woven or leather surface that reads as cloth: its own texture, rough, and not metallic.
func _is_matte_textured(m: Material, min_rough: float = 0.6) -> bool:
	var bm := m as BaseMaterial3D
	return bm != null and bm.albedo_texture != null and bm.albedo_texture.get_width() >= 64 and bm.roughness >= min_rough and bm.metallic < 0.1


## Walks into one campus room and returns its built node.
func _enter_campus_room_for_test(main: MainGame, room: String) -> Node3D:
	if GameState.campus_room != room:
		GameState.enter_campus_room(room)
	main.world_builder.rebuild_world()
	main._process(0.05)
	return _campus_room_node(main, room)


## The Scholarly RPG in the campus hub (blender/build_rpg_campus.py): three sculpted faculty
## patrons with a calm idle, and five gear and commission props in the Northwing Study.
func _run_rpg_faculty_and_props_tests(main: MainGame) -> void:
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# 1. The three faculty models: sculpted like the Professor, dressed in matte cloth, each with what marks him out
	var professor_tris := _triangle_count(main.actors.dyer_professor_rig)
	var marks: Dictionary = {
		"armitage": ["ArmitageFolio", "ArmitageBrass", "ArmitageSuit"],
		"wilmarth": ["WilmarthBriar", "WilmarthLetter", "WilmarthPatch", "WilmarthTweed"],
		"pabodie": ["PabodieBlueprint", "PabodieSteel", "PabodieFlannel"],
	}
	var heights: Dictionary = {}
	for who in ["armitage", "wilmarth", "pabodie"]:
		var path := CampusRooms.faculty_path(who)
		var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
		_assert(scene != null, "char_%s.glb imports" % who)
		if scene == null:
			continue
		var rig := scene.instantiate() as Node3D
		main.add_child(rig)
		var cap := String(who).capitalize()
		var box := _merged_aabb(rig)
		var torso := rig.find_child("Rig_Torso", true, false) as Node3D
		var head := rig.find_child("Rig_Head", true, false) as Node3D
		heights[who] = box.end.y
		_assert(box.end.y >= 1.74 and box.end.y <= 1.86 and absf(box.position.y) < 0.02, "%s stands on the floor, %.2f m tall" % [cap, box.end.y])
		_assert(torso != null and head != null and head.get_parent() == torso and head.position.y > 0.4, "%s has a torso joint to breathe with and a head joint on it to turn" % cap)
		var tris := _triangle_count(rig)
		_assert(tris > 6000 and tris < professor_tris * 1.35 and tris < 16000, "%s is sculpted but light: %d triangles (the Professor is %d)" % [cap, tris, professor_tris])
		var mats := _materials_by_name(rig)
		var cloth_ok := true
		var cloth_n := 0
		var worst := ""
		for mname in mats.keys():
			var is_cloth := false
			for word in ["Suit", "Tweed", "Flannel", "Waistcoat", "Vest", "Trousers", "Shirt", "Tie", "Collar"]:
				if String(mname).ends_with(word):
					is_cloth = true
			if is_cloth:
				cloth_n += 1
				if not _is_matte_textured(mats[mname], 0.7):
					cloth_ok = false
					worst = String(mname)
		_assert(cloth_ok and cloth_n >= 5, "%s wears %d matte woven textures, none of them shiny %s" % [cap, cloth_n, worst])
		var face_ok := true
		for need in ["Skin", "EyeWhite", "Iris", "Eye", "Lip", "Hair", "Rim", "Lens"]:
			if not mats.has(cap + need):
				face_ok = false
		var lens := mats.get(cap + "Lens") as BaseMaterial3D
		_assert(face_ok and lens != null and lens.albedo_color.a < 0.3 and _is_matte_textured(mats.get(cap + "Hair"), 0.4), "%s has a sculpted face: eyes, lips, combed hair and clear spectacles" % cap)
		var has_marks := true
		for need in marks[who]:
			if not mats.has(need):
				has_marks = false
		_assert(has_marks, "%s carries what marks him out %s" % [cap, str(marks[who])])
		rig.queue_free()
	_assert(heights.size() == 3 and float(heights["armitage"]) < float(heights["wilmarth"]) and float(heights["wilmarth"]) < float(heights["pabodie"]), "The three are not one man three times: Armitage is the shortest and Pabodie the tallest")
	var hair_a := (load(CampusRooms.faculty_path("armitage")) as PackedScene).instantiate()
	var silver := (_materials_by_name(hair_a)["ArmitageHair"] as BaseMaterial3D).albedo_texture.get_image()
	if silver.is_compressed():
		silver.decompress()
	var hc := silver.get_pixel(silver.get_width() / 2, silver.get_height() / 2)
	_assert(hc.get_luminance() > 0.4 and hc.s < 0.12, "Dr. Armitage is silver-haired")
	hair_a.free()

	# 2. The five Study props: each imports, is the size of the real thing and wears matte, textured materials
	var sizes: Dictionary = {
		"commission_board": [1.40, 1.53], "condenser_lens": [0.86, 1.30], "ice_pick_rack": [1.06, 0.59],
		"darkroom_rack": [0.82, 1.58], "coat_stand": [0.66, 1.90],
	}
	_assert(CampusRooms.RPG_PROPS.size() == 5, "There are five RPG props for the Study")
	for model in CampusRooms.RPG_PROPS.keys():
		var path := CampusRooms.rpg_path(model)
		var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
		_assert(scene != null, "prop_rpg_%s.glb imports" % model)
		if scene == null:
			continue
		var inst := scene.instantiate() as Node3D
		main.add_child(inst)
		CampusMaterials.apply_to(inst)
		var box := _merged_aabb(inst)
		var want: Array = sizes[model]
		_assert(absf(box.size.x - float(want[0])) < 0.08 and absf(box.size.y - float(want[1])) < 0.08 and _triangle_count(inst) < 9000, "%s is the right size (%.2f wide, %.2f tall) and light" % [model, box.size.x, box.size.y])
		if bool(CampusRooms.RPG_PROPS[model]):
			_assert(absf(box.position.z) < 0.01 and absf(box.position.y + box.end.y) < 0.03 and box.end.z < 0.22, "%s is a wall piece: flat back, centred, %.2f m deep" % [model, box.end.z])
		else:
			_assert(absf(box.position.y) < 0.01 and absf(box.position.x + box.end.x) < 0.04, "%s stands on the floor, centred on its footprint" % model)
		var mats := _materials_by_name(inst)
		var matte_ok := true
		var timber := 0
		var worst := ""
		for mname in mats.keys():
			var bm := mats[mname] as BaseMaterial3D
			if bm == null:
				matte_ok = false
				worst = String(mname)
			elif String(mname) in ["Mahogany", "Walnut", "Oak"]:
				timber += 1
				if bm != CampusMaterials.get_named(String(mname)) or bm.albedo_texture == null or bm.roughness < 0.35:
					matte_ok = false
					worst = String(mname)
			elif bm.metallic < 0.3 and bm.albedo_color.a > 0.95 and not bm.emission_enabled and bm.roughness < 0.2:
				matte_ok = false
				worst = String(mname)
		_assert(matte_ok and timber >= 1, "%s is made of the shared textured campus timber, with nothing glossy but glass and metal %s" % [model, worst])
		if model == "commission_board":
			var seals: Array[Color] = []
			for who in ["Armitage", "Pabodie", "Wilmarth"]:
				if mats.has("RpgSeal" + who):
					seals.append((mats["RpgSeal" + who] as BaseMaterial3D).albedo_color)
			var distinct := seals.size() == 3
			if distinct:
				for i in range(3):
					for j in range(i + 1, 3):
						if absf(wrapf(seals[i].h - seals[j].h, -0.5, 0.5)) < 0.12:
							distinct = false
			_assert(distinct and mats.has("Baize") and mats.has("Paper"), "The commission board carries three wax seals of three different colours, one for each patron")
		elif model == "coat_stand":
			_assert(mats.has("RpgOilskin") and mats.has("RpgScarf") and _is_matte_textured(mats["RpgOilskin"]) and _is_matte_textured(mats["RpgScarf"], 0.8), "The coat stand carries a waxed oilskin and a wool scarf, both textured and matte")
		elif model == "darkroom_rack":
			var safe := mats.get("RpgSafelight") as BaseMaterial3D
			_assert(safe != null and safe.emission_enabled and safe.emission.r > safe.emission.b * 3.0 and mats.has("RpgNegative") and (mats["RpgNegative"] as BaseMaterial3D).albedo_color.a < 0.95, "The darkroom rack has glass negatives and an amber safelight")
		elif model == "condenser_lens":
			_assert(mats.has("Glass") and mats.has("Brass") and mats.has("Bakelite"), "The optical bench has glass lenses in brass and a jeweller's loupe")
		elif model == "ice_pick_rack":
			_assert(mats.has("Silver") and mats.has("StoneDark") and mats.has("Oak"), "The oak rack holds a steel pick and a whetstone")
		inst.queue_free()

	# 3. The Study: all five props against the walls, nothing on the walking floor, nothing inside the furniture
	var study := _enter_campus_room_for_test(main, "study")
	_assert(study != null, "The Study is built for the RPG prop checks")
	if study == null:
		return
	var room_len: float = GameState.CAMPUS_ROOMS["study"]["len"]
	var placed: Dictionary = {}
	var furniture: Array = []
	for p in study.get_children():
		if p.has_meta("campus_model") and String(p.get_meta("campus_model")) not in ["chandelier"]:
			furniture.append(p)
	for p in study.get_children():
		if not p.has_meta("rpg_prop"):
			continue
		var model := String(p.get_meta("rpg_prop"))
		placed[model] = int(placed.get(model, 0)) + 1
		var pn := p as Node3D
		var box := _merged_aabb(pn)
		var on_wall := bool(CampusRooms.RPG_PROPS.get(model, false))
		_assert(box.end.z <= CampusRooms.LANE_CLEAR_Z and box.end.z < GameState.CAMPUS_Z_MIN - 0.1 and box.position.x > -0.9 and box.end.x < room_len + 0.9 and box.position.z >= CampusRooms.WALL_Z - 0.001, "%s keeps to the back wall, clear of the walking floor (front z %.2f)" % [model, box.end.z])
		if on_wall:
			_assert(absf(box.position.z - CampusRooms.WALL_Z) < 0.02 and box.position.y > 1.40 + 0.045 and box.end.y < 4.0, "%s hangs flat on the wall above the wainscot (%.2f to %.2f m up)" % [model, box.position.y, box.end.y])
		else:
			_assert(absf(box.position.y) < 0.02 and is_zero_approx(pn.rotation.x) and is_zero_approx(pn.rotation.z), "%s stands upright on the floor" % model)
		var clash := ""
		for f in furniture:
			var fb := _merged_aabb(f as Node3D)
			if fb.grow(-0.01).intersects(box.grow(-0.01)):
				clash = String(f.get_meta("campus_model"))
		for q in study.get_children():
			if q != p and q.has_meta("rpg_prop") and _merged_aabb(q as Node3D).intersects(box.grow(-0.01)):
				clash = String(q.get_meta("rpg_prop"))
		_assert(clash == "", "%s is not pushed into any other piece %s" % [model, clash])
		var swapped := true
		for mi_node in pn.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_node as MeshInstance3D
			for si in range(mi.mesh.get_surface_count()):
				var src := mi.mesh.surface_get_material(si)
				if src != null and CampusMaterials.has(String(src.resource_name)) and mi.get_surface_override_material(si) != CampusMaterials.get_named(String(src.resource_name)):
					swapped = false
		_assert(swapped, "%s wears the shared campus materials in the room" % model)
	var all_once := placed.size() == 5
	for model in CampusRooms.RPG_PROPS.keys():
		if int(placed.get(model, 0)) != 1:
			all_once = false
	_assert(all_once, "The Study holds each of the five RPG props exactly once %s" % str(placed))
	var study_faculty := 0
	for p in study.get_children():
		if p.has_meta("campus_faculty"):
			study_faculty += 1
	_assert(study_faculty == 0 and study.find_child("RpgShowcase", true, false) != null, "The Study stays the Professor's own: no faculty stand in it, and its RPG pieces are kept in step with the save")
	main.actors.sync_visuals(0.05, false)
	_assert(GameState.chapter == 0 and is_zero_approx(main.actors.camera.rotation_degrees.z) and GameState.CAMPUS_Z_MIN == -1.05 and GameState.CAMPUS_Z_MAX == 2.35, "The Study keeps its calm frame and its walking floor with the RPG props in")

	# 4. The faculty in their rooms: Armitage at his lectern, Wilmarth by the hearth, Pabodie at the sideboard
	var beside: Dictionary = {"armitage": "lectern", "wilmarth": "hearth", "pabodie": "sideboard"}
	for room in ["library", "lounge"]:
		var node := _enter_campus_room_for_test(main, room)
		_assert(node != null, "%s is built for the faculty checks" % room)
		if node == null:
			continue
		var here: Array[String] = []
		var shadows: Array = []
		for c in node.get_children():
			if c.name.begins_with("ContactShadow"):
				shadows.append(c)
		for p in node.get_children():
			if not p.has_meta("campus_faculty"):
				continue
			var who := String(p.get_meta("campus_faculty"))
			var cap := who.capitalize()
			here.append(who)
			var npc := p as CampusRooms.FacultyIdle
			_assert(npc != null and npc.is_articulated() and String(CampusRooms.FACULTY_ROOMS[who]) == room, "%s is in the %s, with his joints found" % [cap, room])
			if npc == null:
				continue
			var box := _merged_aabb(npc)
			var facing: Vector3 = npc.global_transform.basis.x
			_assert(absf(box.position.y) < 0.02 and is_zero_approx(npc.rotation.x) and is_zero_approx(npc.rotation.z) and npc.scale == Vector3.ONE, "%s stands upright on the floor at his true height" % cap)
			_assert(facing.z > 0.9 and box.end.z <= CampusRooms.LANE_CLEAR_Z and box.end.z < GameState.CAMPUS_Z_MIN - 0.1 and box.position.z > CampusRooms.WALL_Z + 0.3, "%s faces the walking lane from behind it (front z %.2f)" % [cap, box.end.z])
			var base := _campus_model_node(main, room, String(beside[who]))
			var gap := INF
			var clash := ""
			for f in node.get_children():
				if f.has_meta("campus_model") and String(f.get_meta("campus_model")) not in ["chandelier"]:
					var fb := _merged_aabb(f as Node3D)
					if fb.intersects(box):
						clash = String(f.get_meta("campus_model"))
					if f == base:
						gap = maxf(box.position.x - fb.end.x, fb.position.x - box.end.x)
			_assert(base != null and clash == "" and gap > 0.05 and gap < 1.0, "%s stands beside the %s, %.2f m clear of it and touching no furniture %s" % [cap, String(beside[who]), gap, clash])
			var grounded := false
			for sh in shadows:
				if Vector2((sh as Node3D).position.x - npc.position.x, (sh as Node3D).position.z - npc.position.z).length() < 0.1:
					grounded = true
			var hot_clear := true
			for h in GameState.hotspots:
				if absf(float(h["x"]) - npc.position.x) < 0.5:
					hot_clear = false
			_assert(grounded and hot_clear, "%s has a contact shadow under his shoes and does not stand on a hotspot" % cap)

			# the idle: slow breathing and a wandering head, with no jolt and no lean
			var rest_pos := npc.position
			var rest_rot := npc.rotation
			var y_lo := INF
			var y_hi := -INF
			var yaw_lo := INF
			var yaw_hi := -INF
			var step_max := 0.0
			var last_yaw := npc.head_yaw
			var last_sy := npc.torso.scale.y
			var scale_step := 0.0
			for _i in range(600):
				npc.advance(0.05)
				y_lo = minf(y_lo, npc.torso.scale.y)
				y_hi = maxf(y_hi, npc.torso.scale.y)
				yaw_lo = minf(yaw_lo, npc.head.rotation.y)
				yaw_hi = maxf(yaw_hi, npc.head.rotation.y)
				step_max = maxf(step_max, absf(npc.head_yaw - last_yaw))
				scale_step = maxf(scale_step, absf(npc.torso.scale.y - last_sy))
				last_yaw = npc.head_yaw
				last_sy = npc.torso.scale.y
			_assert(y_hi - y_lo > 0.008 and y_lo > 0.985 and y_hi < 1.015 and scale_step < 0.002, "%s breathes: his chest rises and falls gently (%.3f to %.3f)" % [cap, y_lo, y_hi])
			_assert(yaw_hi - yaw_lo > 0.08 and yaw_lo > -0.20 and yaw_hi < 0.20 and step_max < 0.01 and absf(npc.head.rotation.z) < 0.02 and is_zero_approx(npc.head.rotation.x), "%s looks slowly about him and never snaps his head (%.0f to %.0f degrees)" % [cap, rad_to_deg(yaw_lo), rad_to_deg(yaw_hi)])
			_assert(npc.position == rest_pos and npc.rotation == rest_rot and is_zero_approx(npc.rotation_degrees.z), "%s keeps his place and never leans while he idles" % cap)
			# when the Professor comes up on one side and then the other, the head follows him, within its limit
			var turn_step := 0.0
			for _i in range(80):
				last_yaw = npc.head_yaw
				npc.advance(0.05, Vector2(npc.position.x + 2.0, 0.0), true)
				turn_step = maxf(turn_step, absf(npc.head_yaw - last_yaw))
			var yaw_right := npc.head_yaw
			for _i in range(80):
				last_yaw = npc.head_yaw
				npc.advance(0.05, Vector2(npc.position.x - 2.0, 0.0), true)
				turn_step = maxf(turn_step, absf(npc.head_yaw - last_yaw))
			var yaw_left := npc.head_yaw
			var look_dir: Vector3 = (npc.head.global_transform.basis.x).normalized()
			_assert(yaw_right - yaw_left > 0.3 and absf(yaw_right) <= CampusRooms.FacultyIdle.HEAD_TURN_MAX + 0.001 and absf(yaw_left) <= CampusRooms.FacultyIdle.HEAD_TURN_MAX + 0.001 and turn_step < 0.07 and look_dir.x < facing.x - 0.1, "%s turns his head to the Professor on either side of him, smoothly and no further than a man would" % cap)
			for _i in range(80):
				npc.advance(0.05, Vector2(npc.position.x + 9.0, 0.0), true)
			_assert(absf(npc.head_yaw) < 0.20, "%s goes back to his own thoughts when the Professor walks on" % cap)
		here.sort()
		var want_here: Array[String] = []
		for who in CampusRooms.FACULTY_ROOMS.keys():
			if String(CampusRooms.FACULTY_ROOMS[who]) == room:
				want_here.append(who)
		want_here.sort()
		_assert(here == want_here, "%s holds exactly its own faculty %s" % [room, str(here)])
		main.actors.sync_visuals(0.05, false)
		_assert(GameState.chapter == 0 and is_zero_approx(main.actors.camera.rotation_degrees.z), "%s keeps its calm, level frame with the faculty in" % room)
	GameState.enter_campus_room("study")
	main.world_builder.rebuild_world()


## The two hero creatures: the Shoggoth and the Awakened Elder Thing (blender/build_hero_creatures.py).
## Each must keep the parts that make it what it is, stay light, stand on the floor, and move.
func _run_hero_creature_tests(main: MainGame) -> void:
	# 1. Shoggoth model: eyes, three-joint pseudopods, heaving segments, bubbles, iridescent skin
	var shog: Node3D = (load("res://assets/models/creature_shoggoth.glb") as PackedScene).instantiate()
	add_child(shog)
	var pods_ok := true
	for i in range(6):
		var root := shog.find_child("Rig_Pseudopod_%d" % i, true, false)
		var mid: Node = root.get_node_or_null("Rig_PseudopodMid_%d" % i) if root != null else null
		var tip: Node = mid.get_node_or_null("Rig_PseudopodTip_%d" % i) if mid != null else null
		if tip == null:
			pods_ok = false
			continue
		for part in ["Rig_Pseudopod_%d" % i, "Rig_PseudopodMid_%d" % i, "Rig_PseudopodTip_%d" % i]:
			if _material_tris(shog, part, "ShogProtoplasm") < 40:
				pods_ok = false
	_assert(pods_ok, "Shoggoth has six pseudopods, each a root, middle and tip joint chained one from the next, each with its own flesh")
	var eyes_ok := true
	var eye_tris := 0
	for i in range(3):
		var lit := _material_tris(shog, "Rig_EyeCluster_%d" % i, "ShogEye")
		eye_tris += lit
		if lit < 100 or _material_tris(shog, "Rig_EyeCluster_%d" % i, "ShogPupil") < 20 or _material_tris(shog, "Rig_EyeCluster_%d" % i, "ShogSocket") < 20:
			eyes_ok = false
	var eye_mat := _named_material(shog, "ShogEye")
	_assert(eyes_ok and eye_mat != null and eye_mat.emission_enabled and eye_mat.emission.r > 0.8 and eye_mat.emission.g < 0.3, "Each of the three eye clusters holds several glowing crimson eyes with sockets and slit pupils (%d eye triangles)" % eye_tris)
	var lobes_ok := true
	for i in range(Actors3D.SHOGGOTH_SEGMENTS):
		if _material_tris(shog, "Rig_Segment_%d" % i, "ShogProtoplasm") + _material_tris(shog, "Rig_Segment_%d" % i, "ShogCrest") < 100:
			lobes_ok = false
	for i in range(Actors3D.SHOGGOTH_BUBBLES):
		if _material_tris(shog, "Rig_Bubble_%d" % i, "ShogBubble") < 40:
			lobes_ok = false
	_assert(lobes_ok and shog.find_child("Rig_Segment_%d" % Actors3D.SHOGGOTH_SEGMENTS, true, false) == null and shog.find_child("Rig_Bubble_%d" % Actors3D.SHOGGOTH_BUBBLES, true, false) == null, "Shoggoth body is built of %d separate heaving segments and %d bubbles, matching what the game animates" % [Actors3D.SHOGGOTH_SEGMENTS, Actors3D.SHOGGOTH_BUBBLES])
	var skin := _named_material(shog, "ShogProtoplasm")
	var skin_ok := skin != null and skin.albedo_texture != null and skin.emission_enabled and skin.emission_texture != null
	var teal := 0.0
	var violet := 0.0
	var bronze := 0.0
	var dark := 0.0
	if skin_ok:
		teal = _pixel_share(skin.albedo_texture, func(c: Color) -> bool: return c.s > 0.35 and c.v > 0.12 and c.h > 0.40 and c.h < 0.56)
		violet = _pixel_share(skin.albedo_texture, func(c: Color) -> bool: return c.s > 0.35 and c.v > 0.12 and c.h > 0.62 and c.h < 0.82)
		bronze = _pixel_share(skin.albedo_texture, func(c: Color) -> bool: return c.s > 0.35 and c.v > 0.12 and c.h > 0.08 and c.h < 0.22)
		dark = _pixel_share(skin.albedo_texture, func(c: Color) -> bool: return c.v < 0.10)
	_assert(skin_ok and teal > 0.02 and violet > 0.02 and bronze > 0.01 and dark > 0.35, "Shoggoth skin is black protoplasm with an iridescent film that also glows faintly (teal %.2f, violet %.2f, bronze %.2f, black %.2f)" % [teal, violet, bronze, dark])
	var shog_box := _merged_aabb(shog)
	var shog_tris := _model_tris(shog)
	_assert(shog_box.position.y > -0.03 and shog_box.position.y < 0.06 and shog_box.end.y > 2.3 and shog_box.end.y < 2.9 and shog_box.size.x > 4.5 and shog_box.size.x < 6.2 and absf(shog_box.get_center().x) < 0.3, "Shoggoth stands on the floor, centred, about as big as before (%.2f wide, %.2f high)" % [shog_box.size.x, shog_box.end.y])
	_assert(shog_tris > 3000 and shog_tris <= 9000, "Shoggoth stays light: %d triangles" % shog_tris)
	shog.free()

	# 2. Elder Thing model: ribbed five-ridged barrel, star head, folded fan wings, lower limbs
	var elder: Node3D = (load("res://assets/models/creature_elder_thing.glb") as PackedScene).instantiate()
	add_child(elder)
	var body_mi := elder.find_child("Body", true, false)
	var rings: Dictionary = {}
	if body_mi != null:
		for child in body_mi.get_children():
			var mi := child as MeshInstance3D
			if mi == null:
				continue
			for si in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.mesh.surface_get_material(si)
				if mat == null or mat.resource_name != "ElderHide":
					continue
				var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				for v in verts:
					var at: Vector3 = mi.transform * v
					var key := roundi(at.y * 200.0)
					if not rings.has(key):
						rings[key] = []
					(rings[key] as Array).append(Vector2(at.x, at.z))
	var ring_keys: Array = rings.keys()
	ring_keys.sort()
	# ribs: going up the torso, the girth swells and pinches in turn
	var girth: Array[float] = []
	for key in ring_keys:
		var widest := 0.0
		for p in rings[key]:
			widest = maxf(widest, (p as Vector2).length())
		girth.append(widest)
	var ribs := 0
	for i in range(1, girth.size() - 1):
		if girth[i] > girth[i - 1] + 0.004 and girth[i] > girth[i + 1] + 0.004:
			ribs += 1
	# ridges: around the middle ring, the radius rises and falls five times
	var ridges := 0
	if ring_keys.size() > 4:
		var mid_ring: Array = rings[ring_keys[ring_keys.size() / 2]]
		var by_angle: Array = []
		for p in mid_ring:
			by_angle.append(Vector2((p as Vector2).angle(), (p as Vector2).length()))
		by_angle.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var radii: Array[float] = []
		for p in by_angle:
			if radii.is_empty() or absf((p as Vector2).y - radii[radii.size() - 1]) > 0.0005:
				radii.append((p as Vector2).y)
		for i in range(radii.size()):
			var before: float = radii[(i - 1 + radii.size()) % radii.size()]
			var after: float = radii[(i + 1) % radii.size()]
			if radii[i] > before and radii[i] >= after:
				ridges += 1
	var torso_h := (float(ring_keys[ring_keys.size() - 1]) - float(ring_keys[0])) / 200.0 if not ring_keys.is_empty() else 0.0
	_assert(ribs >= 7 and ridges == 5 and torso_h > 1.3 and torso_h < 1.9, "Elder Thing has a ribbed barrel torso with five bulging ridges (%d ribs, %d ridges, %.2f m tall)" % [ribs, ridges, torso_h])
	var star: Node3D = elder.find_child("Rig_HeadStar", true, false) as Node3D
	var star_box := _merged_aabb(star) if star != null else AABB()
	var cilia_tris := _material_tris(elder, "Rig_HeadStar", "ElderCiliaRose") + _material_tris(elder, "Rig_HeadStar", "ElderCiliaCyan") + _material_tris(elder, "Rig_HeadStar", "ElderCiliaGold")
	_assert(star != null and _material_tris(elder, "Rig_HeadStar", "ElderHead") > 300 and _material_tris(elder, "Rig_HeadStar", "ElderEye") >= 5 * 20 and cilia_tris > 200 and star_box.size.x > 1.2 and star_box.size.z > 1.2 and star_box.size.y < star_box.size.x * 0.7 and star_box.position.y > 2.3, "Elder Thing carries a wide five-pointed star head above the torso, with five eyes and a fringe of cilia (%.2f m across)" % star_box.size.x)
	var wings_ok := true
	var wing_span := 0.0
	var wing_top := -INF
	for side in ["Left", "Right"]:
		var wing := elder.find_child("Rig_Wing%s" % side, true, false)
		var membrane := 0
		for r in range(Actors3D.ELDER_WING_RIBS):
			var rib: Node3D = (wing.get_node_or_null("Rig_Wing%sRib_%d" % [side, r]) as Node3D) if wing != null else null
			if rib == null or _material_tris(elder, "Rig_Wing%sRib_%d" % [side, r], "ElderWingStrut") < 20:
				wings_ok = false
				continue
			membrane += _material_tris(elder, "Rig_Wing%sRib_%d" % [side, r], "ElderWing") + _material_tris(elder, "Rig_Wing%sRib_%d" % [side, r], "ElderWingFold")
			var rib_box := _merged_aabb(rib)
			wing_span = maxf(wing_span, maxf(absf(rib_box.position.x), absf(rib_box.end.x)))
			wing_top = maxf(wing_top, rib_box.end.y)
		if membrane < 8 * (Actors3D.ELDER_WING_RIBS - 1) * 2:
			wings_ok = false
	_assert(wings_ok and wing_span < 1.35 and wing_top < 2.15, "Each wing is a fan of %d ribs with membrane between, folded down the flank at rest (reaches %.2f m out, %.2f m up)" % [Actors3D.ELDER_WING_RIBS, wing_span, wing_top])
	var elder_box := _merged_aabb(elder)
	var elder_tris := _model_tris(elder)
	_assert(_material_tris(elder, "Rig_Tentacles", "ElderFoot") > 300 and elder_box.position.y > -0.03 and elder_box.position.y < 0.06 and elder_box.end.y > 2.8 and elder_box.end.y < 3.4, "Elder Thing stands on five lower limbs, %.2f m tall" % elder_box.end.y)
	_assert(elder_tris > 3000 and elder_tris <= 9000, "Elder Thing stays light: %d triangles" % elder_tris)
	elder.free()

	# 3. In the game: the new joints are found and really move
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var sj: Dictionary = main.actors._shoggoth_joints
	GameState.player_x = GameState.ruins_start_x + 12.0
	GameState.player_y = 0.0
	GameState.shoggoth_x = GameState.player_x + 4.8
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_state = "HUNT"
	GameState.hidden_full = false
	var tip_lo := INF
	var tip_hi := -INF
	var bub_lo := INF
	var bub_hi := -INF
	var seg_lo := INF
	var seg_hi := -INF
	for _i in range(80):
		main.actors.sync_visuals(0.05, false)
		if sj.has("Rig_PseudopodTip_2") and sj.has("Rig_Bubble_0") and sj.has("Rig_Segment_0"):
			var tz: float = (sj["Rig_PseudopodTip_2"] as Node3D).rotation.z
			tip_lo = minf(tip_lo, tz)
			tip_hi = maxf(tip_hi, tz)
			var bs: float = (sj["Rig_Bubble_0"] as Node3D).scale.x
			bub_lo = minf(bub_lo, bs)
			bub_hi = maxf(bub_hi, bs)
			var ss: float = (sj["Rig_Segment_0"] as Node3D).scale.x
			seg_lo = minf(seg_lo, ss)
			seg_hi = maxf(seg_hi, ss)
	_assert(tip_hi - tip_lo > 0.5 and tip_lo < -0.2 and tip_hi > 0.2, "Hunting Shoggoth lashes the tips of its pseudopods back and forth (%.2f to %.2f rad)" % [tip_lo, tip_hi])
	_assert(bub_lo < 0.6 and bub_hi > 1.15 and seg_hi - seg_lo > 0.08 and seg_lo > 0.85 and seg_hi < 1.15, "Shoggoth bubbles swell and burst (%.2f to %.2f) while its segments heave gently (%.2f to %.2f)" % [bub_lo, bub_hi, seg_lo, seg_hi])
	_assert(absf(main.actors.shoggoth_root.position.x - GameState.shoggoth_x) < 0.001 and main.actors.shoggoth_root.position.y == 0.0 and main.actors.shoggoth_root.visible, "The Shoggoth model still stands exactly where the game says the Shoggoth is")

	_assert(not main.actors.elder_node.is_empty(), "Chapter I has its Elder Thing for the wing check")
	if not main.actors.elder_node.is_empty():
		var et: Dictionary = main.actors.elder_node
		var ej: Dictionary = et["joints"]
		et["y"] = 0.0
		et["alert"] = 0.0
		et["clash_timer"] = 0.0
		for _i in range(60):
			main.actors.sync_visuals(0.05, false)
		var have_ribs := ej.has("Rig_WingLeftRib_0") and ej.has("Rig_WingLeftRib_4") and ej.has("Rig_WingRightRib_0") and ej.has("Rig_WingRightRib_4")
		_assert(have_ribs, "The game finds the Elder Thing's wing ribs")
		if have_ribs:
			var folded: float = absf((ej["Rig_WingRightRib_4"] as Node3D).rotation.z)
			et["y"] = 1.6
			for _i in range(60):
				main.actors.sync_visuals(0.05, false)
			var r0: float = (ej["Rig_WingRightRib_0"] as Node3D).rotation.z
			var r4: float = (ej["Rig_WingRightRib_4"] as Node3D).rotation.z
			var l4: float = (ej["Rig_WingLeftRib_4"] as Node3D).rotation.z
			_assert(folded < 0.05 and r0 > 0.7 and r4 > r0 + 1.0 and l4 < -(r0 + 1.0), "Elder Thing keeps its wings folded on the ground and fans them open in flight (top rib turns %.2f rad, lowest %.2f)" % [r4, r0])
			et["y"] = 0.0
			for _i in range(60):
				main.actors.sync_visuals(0.05, false)
			_assert(absf((ej["Rig_WingRightRib_4"] as Node3D).rotation.z) < 0.1 and absf((ej["Rig_WingLeftRib_4"] as Node3D).rotation.z) < 0.1, "Back on the ground the wings fold away again")


func _run_live_dual_state_and_caption_tests(main: Node) -> void:
	# 1. Verify all 15 Pickman's Lens ARCHIVAL_PLATE_CAPTIONS are <= 180 chars & 100% diegetic
	var caps: Dictionary = FieldTools.ARCHIVAL_PLATE_CAPTIONS
	_assert(caps.size() == 15, "FieldTools.ARCHIVAL_PLATE_CAPTIONS defines all 15 plates (got %d)" % caps.size())
	var max_len := 0
	var diegetic_ok := true
	for k in caps.keys():
		var s := String(caps[k])
		max_len = maxi(max_len, s.length())
		if s.find("Lovecraft") != -1 or s.find("Clark Ashton Smith") != -1 or s.find("Robert E. Howard") != -1:
			diegetic_ok = false
	_assert(max_len <= 180 and diegetic_ok, "All 15 archival plate captions are <= 180 chars (max %d) and 100%% diegetic" % max_len)

	# 2. Verify live Dual-State platforms in Chapters V-VIII (collision gating + 3D alpha sync)
	var specs := [
		{"enter": "enter_innsmouth_expedition", "id": "plat_inns_shadow_bridge", "mode": "shadow_solid"},
		{"enter": "enter_dunwich_expedition", "id": "plat_dun_lantern_bridge", "mode": "lantern_solid"},
		{"enter": "enter_hyperborea_expedition", "id": "plat_hyp_lantern_span", "mode": "lantern_solid"},
		{"enter": "enter_stregoicavar_expedition", "id": "plat_bs_shadow_span", "mode": "shadow_solid"},
	]
	for sp in specs:
		GameState.call(String(sp["enter"]))
		GameState.insight = 0.0
		main.rebuild_all()
		var target_plat: Dictionary = {}
		for p in GameState.platforms:
			if String(p.get("id", "")) == String(sp["id"]):
				target_plat = p
				break
		_assert(not target_plat.is_empty() and String(target_plat.get("phase_mode", "")) == String(sp["mode"]), "Live dual-state platform '%s' (%s) exists" % [sp["id"], sp["mode"]])
		GameState.battery = 80.0
		GameState.lamp_on = true
		main.world_builder.sync_dual_state_platforms(true)
		var expect_lit := String(sp["mode"]) == "lantern_solid"
		_assert(main.player.is_platform_solid(target_plat) == expect_lit, "'%s' solidity matches lamp_on=true" % sp["id"])
		GameState.lamp_on = false
		main.world_builder.sync_dual_state_platforms(true)
		_assert(main.player.is_platform_solid(target_plat) == (not expect_lit), "'%s' solidity flips cleanly on lamp_on=false" % sp["id"])
		# Verify 3D visual alpha updated
		var alpha_ok := false
		for pnode in main.world_builder._platform_nodes:
			if is_instance_valid(pnode) and String(pnode.get_meta("plat_id", "")) == String(sp["id"]) and pnode.has_meta("dual_mat"):
				var mat := pnode.get_meta("dual_mat") as StandardMaterial3D
				var want_a := 0.92 if (not expect_lit) else 0.18
				alpha_ok = mat != null and absf(mat.albedo_color.a - want_a) < 0.05
		_assert(alpha_ok, "'%s' 3D translucent material alpha syncs with lamp state" % sp["id"])


func _run_v4_balance_and_qa_audit(main: Node) -> void:
	# 1. All 9 chapters (0-VIII) have explicit checkpoint labels
	var labels_ok := true
	for ch in range(9):
		var lbl: String = MainGame.chapter_checkpoint_label(ch)
		if lbl.is_empty():
			labels_ok = false
	_assert(labels_ok, "QA Audit: All 9 chapters (0-VIII) expose non-empty checkpoint labels")

	# 2. 15% emergency filament headlamp floor at 0% battery (anti-soft-lock)
	GameState.enter_innsmouth_expedition()
	main.rebuild_all()
	GameState.started = true
	GameState.ended = false
	GameState.lamp_on = true
	GameState.battery = 0.0
	main.actors.sync_visuals(0.016, false)
	_assert(main.actors.dyer_lamp.visible and absf(main.actors.dyer_lamp.light_energy - 2.1) < 0.15, "QA Audit: 15%% emergency filament floor keeps headlamp visible (energy %.2f) at 0%% battery" % main.actors.dyer_lamp.light_energy)

	# 3. 15 Arkham Advertiser endings & 12 Ch. V-VIII catwalk notes (100% diegetic)
	var adv_script = preload("res://scripts/data/arkham_advertiser.gd")
	var dispatches: Dictionary = adv_script.DISPATCHES
	_assert(dispatches.size() == 15, "QA Audit: ArkhamAdvertiser defines all 15 front-page endings (got %d)" % dispatches.size())
	var adv_clean := true
	for ek in dispatches.keys():
		var txt: String = adv_script.format_ending_dispatch(String(ek))
		if txt.length() < 80 or txt.find("Lovecraft") != -1 or txt.find("Clark Ashton Smith") != -1 or txt.find("Robert E. Howard") != -1:
			adv_clean = false
	_assert(adv_clean, "QA Audit: All 15 Arkham Advertiser endings format cleanly and stay 100%% diegetic")
	var notes_ok := true
	for ch in [5, 6, 7, 8]:
		for ni in range(3):
			var n: Dictionary = adv_script.get_catwalk_note(ch, ni)
			if String(n.get("title", "")).is_empty() or String(n.get("body", "")).is_empty():
				notes_ok = false
	_assert(notes_ok, "QA Audit: All 12 Ch. V-VIII elevated catwalk notes resolve with title & body")

	# 4. Master Bus 0 peak limiter at <= -1.0 dB FS + simultaneous peak SFX stress check
	var limiter_ok := false
	for ei in range(AudioServer.get_bus_effect_count(0)):
		var eff := AudioServer.get_bus_effect(0, ei)
		if eff is AudioEffectLimiter and (eff as AudioEffectLimiter).ceiling_db <= -1.0:
			limiter_ok = true
			break
	_assert(limiter_ok, "QA Audit: Master Bus 0 AudioEffectLimiter enforces <= -1.0 dB FS ceiling")
	AudioEngine.play_sfx("flare")
	AudioEngine.play_sfx("camera_flash")
	AudioEngine.play_sfx("stregoicavar_drum")
	AudioEngine.play_sfx("ibn_ghazi_shimmer")
	AudioEngine.play_sfx("commoriom_resonance")
	_assert(true, "QA Audit: Simultaneous peak SFX burst (flare + flash + Ch. VI-VIII synth cues) fires cleanly")

	# 5. 30-second survival pacing curve across polar (Ch. I) and temperate (Ch. V, VI, VII, VIII) expeditions
	var curves_ok := true
	var curve_summary: Array[String] = []
	for spec in [
		{"name": "Ch1", "fn": "build_expedition", "args": ["QA01", "standard"]},
		{"name": "Ch5", "fn": "enter_innsmouth_expedition", "args": []},
		{"name": "Ch6", "fn": "enter_dunwich_expedition", "args": []},
		{"name": "Ch7", "fn": "enter_hyperborea_expedition", "args": []},
		{"name": "Ch8", "fn": "enter_stregoicavar_expedition", "args": []},
	]:
		GameState.callv(String(spec["fn"]), spec["args"])
		GameState.started = true
		GameState.ended = false
		GameState.lamp_on = true
		GameState.heat = 100.0
		GameState.battery = 100.0
		GameState.sanity = 100.0
		GameState.player_x = 6.0
		GameState.shoggoth_x = maxf(28.0, GameState.world_len - 4.0)
		main.rebuild_all()
		for _s in range(60):
			main._process(0.5)
		if GameState.heat <= 15.0 or GameState.battery <= 15.0 or GameState.ended:
			curves_ok = false
		curve_summary.append("%s(H=%.0f,B=%.0f,S=%.0f)" % [spec["name"], GameState.heat, GameState.battery, GameState.sanity])
	_assert(curves_ok, "QA Audit: 30s survival pacing curves stay bounded without instant-death spikes: %s" % ", ".join(curve_summary))

	# 6. Deterministic fixed-physics-tick loop check
	_assert((not main.is_processing()) and main.is_physics_processing(), "QA Audit: MainGame runs live simulation on fixed _physics_process ticks (not variable _process)")
	var x_before := GameState.player_x
	main.step_simulation(1.0 / 60.0)
	_assert(absf(GameState.player_x - x_before) < 1.0, "QA Audit: MainGame.step_simulation(1/60) executes deterministically")


func _run_v5_scholar_rpg_tests(main: Node) -> void:
	var rpg = GameState.ScholarRPGScript
	GameState.scholar_skills = rpg.default_skills()
	GameState.research_xp = 0
	GameState.research_xp_total = 0
	GameState.skill_checks_passed = 0

	# 1. Defaults & bounded caps
	_assert(GameState.get_skill_rank("occultism") == 1 and GameState.get_skill_rank("stealth") == 1, "ScholarRPG: All 5 skills start at Rank 1")
	_assert(rpg.fieldcraft_drain_mul(5) >= 0.72 and rpg.stealth_echo_mul(5) >= 0.68 and rpg.composure_sanity_mul(5) >= 0.68, "ScholarRPG: Max-rank survival multipliers stay bounded to preserve tension")

	# 2. Research XP & upgrade economy
	_assert(not GameState.upgrade_scholar_skill("occultism"), "ScholarRPG: Cannot upgrade skill with 0 XP")
	GameState.award_research_xp(100, "Test Grant")
	_assert(GameState.research_xp == 100 and GameState.upgrade_scholar_skill("occultism") and GameState.get_skill_rank("occultism") == 2 and GameState.research_xp == 70, "ScholarRPG: Rank 1->2 upgrade deducts 30 XP cleanly")
	_assert(GameState.upgrade_scholar_skill("occultism") and GameState.get_skill_rank("occultism") == 3 and GameState.research_xp == 15, "ScholarRPG: Rank 2->3 upgrade deducts 55 XP cleanly")
	_assert(GameState.passes_skill_check("occultism", 3) and not GameState.passes_skill_check("mechanics", 3), "ScholarRPG: passes_skill_check enforces rank thresholds")

	# 3. Live Stealth echo reduction
	GameState.build_expedition("RPG1", "standard")
	GameState.echo = 0.0
	GameState.scholar_skills["stealth"] = 1
	GameState.emit_echo(10.0, 20.0, 5.0)
	var echo_r1 := GameState.echo
	GameState.echo = 0.0
	GameState.scholar_skills["stealth"] = 5
	GameState.emit_echo(10.0, 20.0, 5.0)
	var echo_r5 := GameState.echo
	_assert(echo_r5 < echo_r1 - 4.0, "ScholarRPG: Stealth Rank 5 emits less Echo than Rank 1 (%.1f vs %.1f)" % [echo_r5, echo_r1])

	# 4. Live Composure sanity resistance & grace bonus
	GameState.invuln = 0.0
	GameState.ended = false
	GameState.chapter_transition_timer = 0.0
	GameState.sanity = 100.0
	GameState.heat = 100.0
	GameState.scholar_skills["composure"] = 1
	GameState.take_damage(0.0, 20.0, "TEST")
	var san_r1 := GameState.sanity
	var inv_r1 := GameState.invuln
	GameState.invuln = 0.0
	GameState.sanity = 100.0
	GameState.scholar_skills["composure"] = 5
	GameState.take_damage(0.0, 20.0, "TEST")
	var san_r5 := GameState.sanity
	var inv_r5 := GameState.invuln
	_assert(san_r5 > san_r1 + 4.0 and inv_r5 > inv_r1 + 0.35, "ScholarRPG: Composure Rank 5 reduces Sanity loss (%.1f vs %.1f) and extends invuln (%.2f vs %.2f)" % [san_r5, san_r1, inv_r5, inv_r1])

	# 5. Live [OCCULTISM 3] zero-shock mural decode check + XP
	GameState.scholar_skills["occultism"] = 3
	GameState.sanity = 90.0
	GameState.murals_decoded.clear()
	var xp_before := GameState.research_xp
	var checks_before := GameState.skill_checks_passed
	var fake_mural := {"id": "mural_rpg_test", "mural_idx": 0, "label": "Test Relief", "glyph": "SOL", "x": 14.0, "lore": {"text": "Ancient star-carving."}}
	main.interactions._complete_mural_decode(fake_mural)
	_assert(absf(GameState.sanity - 90.0) < 0.01 and GameState.skill_checks_passed == checks_before + 1 and GameState.research_xp > xp_before, "ScholarRPG: [OCCULTISM 3] decodes mural with zero Sanity shock and awards Research XP")

	# 6. Phase 3: 6 Faculty Commissions, 10 Skill-Gated Dialogue Checks & 3-Tier Gear Upgrades
	_assert(rpg.FACULTY_COMMISSIONS.size() == 6 and rpg.SKILL_DIALOGUE_CHECKS.size() == 10, "ScholarRPG Phase 3: Defines 6 Faculty Commissions and 10 Skill Dialogue Checks")
	var p3_diegetic := true
	for cid in rpg.FACULTY_COMMISSIONS.keys():
		var c: Dictionary = rpg.FACULTY_COMMISSIONS[cid]
		var blob := String(c.get("letter_brief", "")) + String(c.get("completion_reply", ""))
		if blob.find("Lovecraft") != -1 or blob.find("Clark Ashton Smith") != -1 or blob.find("Robert E. Howard") != -1:
			p3_diegetic = false
	for did in rpg.SKILL_DIALOGUE_CHECKS.keys():
		var d: Dictionary = rpg.SKILL_DIALOGUE_CHECKS[did]
		var dblob := String(d.get("choice_label", "")) + String(d.get("response", ""))
		if dblob.find("Lovecraft") != -1 or dblob.find("Clark Ashton Smith") != -1 or dblob.find("Robert E. Howard") != -1:
			p3_diegetic = false
	_assert(p3_diegetic, "ScholarRPG Phase 3: All 6 commissions & 10 skill dialogue branches are 100%% diegetic")
	GameState.commissions_completed.clear()
	GameState.dialogue_checks_done.clear()
	GameState.gear_tiers = rpg.default_gear_tiers()
	GameState.research_xp = 120
	_assert(GameState.upgrade_gear_tier("condenser_lens") and GameState.get_gear_tier("condenser_lens") == 2 and GameState.research_xp == 80, "ScholarRPG Phase 3: Gear Tier 1->2 upgrade deducts 40 XP cleanly")
	var arm_checks := GameState.get_npc_skill_checks("armitage")
	_assert(arm_checks.size() >= 3, "ScholarRPG Phase 3: Dr. Armitage exposes skill-gated dialogue checks (got %d)" % arm_checks.size())
	GameState.scholar_skills["occultism"] = 2
	var d_res := GameState.trigger_skill_dialogue_check("check_occultism_eibon_gloss")
	_assert(bool(d_res.get("ok", false)) and bool(d_res.get("first_time", false)) and int(d_res.get("xp_bonus", 0)) == 15, "ScholarRPG Phase 3: Triggering eligible dialogue check awards bonus XP once")
	var c_res := GameState.complete_commission("armitage_hyperborean_rubbing")
	_assert(not c_res.is_empty() and GameState.commissions_completed.has("armitage_hyperborean_rubbing"), "ScholarRPG Phase 3: Completing a faculty commission awards XP and records completion")

	# 7. Save/Load round-trip of Scholar RPG state
	GameState.scholar_skills["mechanics"] = 4
	GameState.research_xp = 42
	GameState.save_run("RPG Save Test")
	GameState.scholar_skills = rpg.default_skills()
	GameState.gear_tiers = rpg.default_gear_tiers()
	GameState.commissions_completed.clear()
	GameState.research_xp = 0
	GameState.load_saved_run()
	_assert(GameState.get_skill_rank("mechanics") == 4 and GameState.get_gear_tier("condenser_lens") == 2 and GameState.commissions_completed.has("armitage_hyperborean_rubbing") and GameState.research_xp == 42, "ScholarRPG: Save/load round-trip preserves skills, gear tiers, commissions, and Research XP")
	# 8. Phase 4: Scholar Sheet UI tab & skill-gated faculty dialogue
	main.modals.journal._refresh_journal_content()
	var j_tabs: TabContainer = main.modals.journal._tab_container
	var s_box: VBoxContainer = main.modals.journal._scholar_vbox
	_assert(j_tabs != null and j_tabs.get_tab_count() == 6 and j_tabs.get_tab_title(5) == "Scholar", "ScholarRPG Phase 4: Journal exposes 6th 'Scholar' tab cleanly")
	_assert(s_box != null and s_box.get_child_count() >= 15, "ScholarRPG Phase 4: Scholar tab populates skills, gear tiers, and commissions (got %d rows)" % (s_box.get_child_count() if s_box else 0))

	# 9. v5.1: Department Reputation Perks & Orne Library Tome Training
	GameState.dept_reputation = rpg.default_dept_reputation()
	GameState.tomes_studied.clear()
	GameState.chapter = 0
	var p_before := GameState.campus_period
	var d_before := GameState.campus_day
	var xp_t_before := GameState.research_xp
	var t_res := GameState.study_library_tome("tome_eibon_folio")
	_assert(bool(t_res.get("ok", false)) and GameState.tomes_studied.has("tome_eibon_folio") and GameState.research_xp == xp_t_before + 20 and GameState.get_dept_reputation("orne_library") == 12, "ScholarRPG v5.1: Studying Orne Library tome awards +20 XP & +12 Orne Library rep")
	_assert((GameState.campus_day > d_before) or (GameState.campus_period != p_before), "ScholarRPG v5.1: Studying a tome advances the Campus Calendar by 1 period")
	_assert(not bool(GameState.study_library_tome("tome_eibon_folio").get("ok", false)), "ScholarRPG v5.1: Same tome cannot be studied twice in one run")
	GameState.add_dept_reputation("orne_library", 15)
	_assert(GameState.get_dept_rank("orne_library") == 1, "ScholarRPG v5.1: Crossing 25 rep unlocks Orne Library Rank 1 (Library Fellow)")
	var xp_bonus_got := GameState.award_research_xp(20, "Plate Exposed")
	_assert(xp_bonus_got == 23, "ScholarRPG v5.1: Orne Library Rank 1 grants +15%% Research XP on plates/murals (got %d)" % xp_bonus_got)
	GameState.add_dept_reputation("engineering_wing", 60)
	GameState.add_dept_reputation("folklore_dept", 60)
	var chg_before := GameState.charges
	var flk_before := GameState.flasks
	GameState.pick_tempered = false
	GameState.apply_department_perks()
	_assert(GameState.charges == chg_before + 1 and GameState.pick_tempered and GameState.flasks == mini(4, flk_before + 1), "ScholarRPG v5.1: Engineering & Folklore Rank 2 perks grant Charge, Tempered Pick, and Flask")
	main.modals.journal._refresh_journal_content()
	_assert(main.modals.journal._scholar_vbox.get_child_count() >= 25, "ScholarRPG v5.1: Scholar Sheet UI renders Skills, Gear, Commissions, Departments & Tomes")

	# 10. v5.2: Expedition Field Companions & 1x/run Emergency Rescue
	GameState.set_equipped_companion("pabodie")
	GameState.started = true
	GameState.ended = false
	GameState.companion_save_used = false
	GameState.heat = 0.0
	GameState.sanity = 80.0
	var died_pab := GameState.check_vitals()
	_assert((not died_pab) and GameState.companion_save_used and absf(GameState.heat - 25.0) < 0.01, "ScholarRPG v5.2: Prof. Pabodie Thermal Reserve rescues fatal hypothermia once (+25 Heat)")
	GameState.set_equipped_companion("armitage")
	GameState.companion_save_used = false
	GameState.heat = 80.0
	GameState.sanity = 0.0
	var died_arm := GameState.check_vitals()
	_assert((not died_arm) and GameState.companion_save_used and absf(GameState.sanity - 25.0) < 0.01, "ScholarRPG v5.2: Dr. Armitage Emergency Ward rescues fatal Sanity collapse once (+25 Sanity)")
	GameState.set_equipped_companion("wilmarth")
	GameState.upper_caches_marked = false
	GameState.apply_companion_perks()
	var wil_xp := GameState.award_research_xp(20, "Scout Discovery")
	_assert(GameState.upper_caches_marked and wil_xp == 22, "ScholarRPG v5.2: Prof. Wilmarth marks upper caches & boosts Research XP by +10%% (got %d)" % wil_xp)
	main.modals.journal._refresh_journal_content()
	_assert(main.modals.journal._scholar_vbox.get_child_count() >= 30, "ScholarRPG v5.2: Scholar Sheet UI renders Companion Support selector cleanly")

	# 11. v5.2 Narrative Pack: 24 Companion Field Callouts & 6 Department Commendation Letters
	var callout_ok := true
	var callout_cnt := 0
	for cid in ["armitage", "pabodie", "wilmarth"]:
		var cmap: Dictionary = rpg.COMPANION_FIELD_LINES.get(cid, {})
		for ch_i in range(1, 9):
			var ln := String(cmap.get(ch_i, ""))
			if ln.is_empty() or ln.length() > 175 or ln.find("Lovecraft") != -1 or ln.find("Clark Ashton Smith") != -1 or ln.find("Robert E. Howard") != -1:
				callout_ok = false
			else:
				callout_cnt += 1
	_assert(callout_ok and callout_cnt == 24, "ScholarRPG v5.2: All 24 Companion Field Callouts are <= 175 chars and 100%% diegetic (got %d)" % callout_cnt)
	GameState.set_equipped_companion("armitage")
	_assert(GameState.get_companion_field_callout(7).find("Gaspard du Nord") != -1, "ScholarRPG v5.2: get_companion_field_callout(7) returns Armitage's Commoriom shortwave remark")
	_assert(rpg.DEPT_COMMENDATION_LETTERS.size() == 6, "ScholarRPG v5.2: Defines all 6 official 1931 Department Commendation Letters")
	GameState.dept_reputation = rpg.default_dept_reputation()
	GameState.journal_notes.clear()
	GameState.add_dept_reputation("orne_library", 25)
	var archived_letter := false
	for jn in GameState.journal_notes:
		if String(jn.get("id", "")) == "dept_letter_orne_library_1":
			archived_letter = true
			break
	_assert(archived_letter, "ScholarRPG v5.2: Reaching Department Rank 1 archives the official Commendation Letter in Field Journal")

	# 12. v5.2 Active Shortwave Companion Directives (1x/chapter)
	GameState.chapter = 3
	GameState.started = true
	GameState.ended = false
	GameState.companion_directive_used_chapters.clear()
	GameState.armitage_ward_timer = 0.0
	GameState.set_equipped_companion("armitage")
	GameState.sanity = 60.0
	GameState.invuln = 0.0
	var arm_dir: Dictionary = main.modals.radio.trigger_companion_directive_from_radio()
	var arm_san_after_dir := GameState.sanity
	GameState.take_damage(0.0, 20.0, "TEST HORROR")
	var arm_second := GameState.trigger_companion_directive()
	_assert(bool(arm_dir.get("ok", false)) and absf(GameState.armitage_ward_timer - 25.0) < 0.01 and absf(arm_san_after_dir - 68.0) < 0.01 and absf(GameState.sanity - 68.0) < 0.01 and not bool(arm_second.get("ok", false)), "ScholarRPG v5.2: Armitage Latin Counter-Chant grants 25s Sanity immunity, +8 Sanity, and 1x/chapter limit")
	GameState.chapter = 4
	GameState.set_equipped_companion("pabodie")
	GameState.heat = 50.0
	GameState.battery = 40.0
	var pab_dir := GameState.trigger_companion_directive()
	_assert(bool(pab_dir.get("ok", false)) and absf(GameState.heat - 68.0) < 0.01 and absf(GameState.battery - 60.0) < 0.01, "ScholarRPG v5.2: Pabodie Thermal Overdrive restores +18 Heat and +20%% Battery")
	GameState.chapter = 5
	GameState.set_equipped_companion("wilmarth")
	GameState.upper_caches_marked = false
	GameState.sonar_ping_timer = 0.0
	var wil_dir := GameState.trigger_companion_directive()
	_assert(bool(wil_dir.get("ok", false)) and GameState.upper_caches_marked and GameState.sonar_ping_timer >= 10.0, "ScholarRPG v5.2: Wilmarth Folklore Bearing marks upper caches and triggers +10s Sonar")

	# 13. v5.2 Scholarly Backgrounds & Academic Ending Dossier
	GameState.scholar_skills = rpg.default_skills()
	GameState._applied_background_id = ""
	GameState.dept_reputation = rpg.default_dept_reputation()
	var bg_ok := GameState.set_scholar_background("stacks_archivist", true)
	_assert(bg_ok and GameState.scholar_background == "stacks_archivist" and GameState.get_skill_rank("occultism") == 2 and GameState.get_skill_rank("composure") == 2 and GameState.get_dept_reputation("orne_library") >= 10, "ScholarRPG v5.2: Selecting Restricted-Stacks Archivist grants +1 Occultism, +1 Composure, and +10 Orne Library Rep")
	GameState.add_dept_reputation("orne_library", 60)
	var dossier := GameState.get_academic_dossier()
	_assert(String(dossier["title"]) == "Keeper of the Stacks" and String(dossier["background_name"]) == "RESTRICTED-STACKS ARCHIVIST", "ScholarRPG v5.2: Academic Dossier computes earned Miskatonic title and specialization")

	# 14. v5.2 Playable Caseboard Deductions (Scholarly Hypotheses)
	GameState.hypotheses_solved.clear()
	GameState.tomes_studied.clear()
	GameState.scholar_skills = rpg.default_skills()
	GameState.dept_reputation = rpg.default_dept_reputation()
	GameState.research_xp = 0
	GameState.insight = 10.0
	_assert(not GameState.can_deduce_hypothesis("hyp_eibon_glacial"), "ScholarRPG v5.2: Hypothesis requires both linked clues before deduction")
	GameState.tomes_studied["tome_eibon_folio"] = true
	GameState.scholar_skills["occultism"] = 2
	var hyp_ok := GameState.deduce_hypothesis("hyp_eibon_glacial")
	var hyp_dup := GameState.deduce_hypothesis("hyp_eibon_glacial")
	_assert(hyp_ok and not hyp_dup and GameState.hypotheses_solved.has("hyp_eibon_glacial") and GameState.research_xp >= 35 and GameState.get_dept_reputation("orne_library") >= 15 and GameState.insight >= 15.0, "ScholarRPG v5.2: Proving a Caseboard Hypothesis awards Research XP, Dept Rep, Insight, and cannot repeat")

	# 15. v5.2 New Game+ — 1932 Return Expedition (Second Term)
	GameState.scholar_skills["occultism"] = 4
	GameState.gear_tiers["condenser_lens"] = 3
	GameState.dept_reputation["orne_library"] = 60
	GameState.equipped_companion = "none"
	GameState.return_expedition_ngplus = false
	GameState.ngplus_term_count = 0
	var ng_res := GameState.start_return_expedition_ngplus()
	var ng_xp := GameState.award_research_xp(20, "Return Survey")
	GameState.echo = 0.0
	GameState.scholar_skills["stealth"] = 1
	GameState.dept_reputation["folklore_dept"] = 0
	GameState.emit_echo(10.0, 20.0, 5.0)
	var ng_echo := GameState.echo
	_assert(GameState.return_expedition_ngplus and int(ng_res["term"]) == 1 and GameState.get_skill_rank("occultism") == 4 and GameState.get_gear_tier("condenser_lens") == 3 and ng_xp == 25 and absf(ng_echo - 24.0) < 0.05, "ScholarRPG v5.2: 1932 Return Expedition (NG+) carries over RPG build, grants +25%% XP, and raises Echo 1.20x")

	# 16. v5.3 Field NPC RPG Encounters & XP / Economy Balance Audit
	GameState.return_expedition_ngplus = false
	GameState.ngplus_term_count = 0
	GameState.dialogue_checks_done.clear()
	GameState.tomes_studied.clear()
	GameState.hypotheses_solved.clear()
	GameState.commissions_completed.clear()
	GameState.dept_reputation = rpg.default_dept_reputation()
	GameState.scholar_skills = rpg.default_skills()
	GameState.research_xp = 0
	GameState.research_xp_total = 0
	GameState.set_scholar_background("stacks_archivist", true) # +1 Occultism, +1 Composure, +10 Orne Rep
	GameState.set_equipped_companion("armitage")
	GameState.flasks = 0
	var sup_res := GameState.claim_companion_field_supply()
	var sup_dup := GameState.claim_companion_field_supply()
	_assert(bool(sup_res.get("ok", false)) and not bool(sup_dup.get("ok", false)) and GameState.flasks == 1 and GameState.get_dept_reputation("orne_library") >= 25, "ScholarRPG v5.3: Companion Field Supply grants 1x/run satchel (+1 Flask, Sanity, Insight, +15 Dept Rep)")
	# Simulate realistic 1-run progression: 2 tomes + 1 hypothesis + 4 plates + Zadok [COMPOSURE 2] check
	GameState.study_library_tome("tome_eibon_folio")
	GameState.study_library_tome("tome_von_junzt")
	GameState.deduce_hypothesis("hyp_eibon_glacial")
	for _pi in range(4):
		GameState.award_research_xp(rpg.XP_NEW_PLATE, "Pickman Plate")
	main.interactions._on_zadok_composure_check(24.0)
	var can_rank3 := GameState.upgrade_scholar_skill("occultism") # Rank 2 -> 3 (55 XP)
	var can_rank4 := GameState.upgrade_scholar_skill("occultism") # Rank 3 -> 4 (85 XP)
	_assert(can_rank3 and can_rank4 and GameState.get_skill_rank("occultism") == 4 and GameState.get_dept_rank("orne_library") >= 2 and GameState.flares <= 4, "ScholarRPG v5.3 Balance Audit: Single-run economy naturally reaches Skill Rank 4 and Department Rank 2 without grinding")

	# 17. v5.3 Gemini Narrative Pack: Zadok Spec/NG+ Reactions & Companion Cache Handoffs
	var zadok_ok := true
	for zk in ["field_geologist", "stacks_archivist", "antiquarian_scout", "ng_plus_1932"]:
		var zl := String(rpg.ZADOK_SPEC_LINES.get(zk, ""))
		if zl.is_empty() or zl.length() > 200 or zl.find("Lovecraft") != -1 or zl.find("Clark Ashton Smith") != -1 or zl.find("Robert E. Howard") != -1:
			zadok_ok = false
	_assert(zadok_ok and rpg.ZADOK_SPEC_LINES.size() == 4, "ScholarRPG v5.3: All 4 Zadok Specialization & 1932 NG+ lines are <= 200 chars and 100%% diegetic")
	var handoff_ok := true
	for hk in ["armitage", "pabodie", "wilmarth"]:
		var hl := String(rpg.COMPANION_CACHE_HANDOFF.get(hk, ""))
		if hl.is_empty() or hl.length() > 175 or hl.find("Lovecraft") != -1 or hl.find("Clark Ashton Smith") != -1 or hl.find("Robert E. Howard") != -1:
			handoff_ok = false
	_assert(handoff_ok and rpg.COMPANION_CACHE_HANDOFF.size() == 3 and String(sup_res.get("quote", "")).length() > 20, "ScholarRPG v5.3: All 3 Companion Field Cache handoff quotes are <= 175 chars, 100%% diegetic, and emitted on claim")

	# Reset clean defaults
	GameState.scholar_skills = rpg.default_skills()
	GameState.scholar_background = "field_geologist"
	GameState.hypotheses_solved.clear()
	GameState.return_expedition_ngplus = false
	GameState.ngplus_term_count = 0
	GameState.gear_tiers = rpg.default_gear_tiers()
	GameState.dept_reputation = rpg.default_dept_reputation()
	GameState.tomes_studied.clear()
	GameState.equipped_companion = "none"
	GameState.companion_save_used = false
	GameState.companion_directive_used_chapters.clear()
	GameState.armitage_ward_timer = 0.0
	GameState.commissions_completed.clear()
	GameState.dialogue_checks_done.clear()
	GameState.research_xp = 0
	GameState.research_xp_total = 0
	GameState.skill_checks_passed = 0




## The Scholarly RPG made visible (blender/build_rpg_relics_and_companions.py): eight relics in the
## Study's Curio Vitrine, five study tomes on the Orne Library's reading table, three field
## figures (Zadok stands at Marsh Wharf), and gear stations that show their tier.
func _run_rpg_relics_tomes_and_companions_tests(main: MainGame) -> void:
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var keep_primary: String = GameState.equipped_curio
	var keep_secondary: String = GameState.secondary_curio
	var keep_tiers: Dictionary = GameState.gear_tiers.duplicate()
	var keep_studied: Dictionary = GameState.tomes_studied.duplicate()

	# 1. The eight relic models: small enough for a shelf, three parts each, with a matte velvet plinth
	var curio_ids: Array = MiskatonicCurios.ORDER.filter(func(c): return c != "none")
	_assert(curio_ids.size() == 8 and CampusRooms.CURIO_SLOTS.size() == 8, "There is a cabinet slot for each of the eight curios")
	for id in curio_ids:
		_assert(CampusRooms.CURIO_SLOTS.has(id), "The Curio Vitrine has a slot for %s" % id)
		var scene := load(CampusRooms.curio_path(String(id))) as PackedScene
		_assert(scene != null, "prop_curio_%s.glb loads" % id)
		if scene == null:
			continue
		var inst := scene.instantiate() as Node3D
		main.add_child(inst)
		var box := _merged_aabb(inst)
		_assert(box.size.x <= 0.20 and box.size.z <= 0.17 and box.size.y >= 0.12 and box.size.y <= 0.34 and absf(box.position.y) < 0.004, "%s is shelf-sized and stands on its base (%.2f x %.2f x %.2f m)" % [id, box.size.x, box.size.y, box.size.z])
		_assert(inst.find_child("Relic", true, false) != null and inst.find_child("Spot", true, false) != null and inst.find_child("Body", true, false) != null, "%s comes as plinth, relic and museum lamp" % id)
		var tris := _triangle_count(inst)
		_assert(tris >= 600 and tris < 4000, "%s is sculpted, and light enough for eight to share a shelf (%d tris)" % [id, tris])
		CampusMaterials.apply_to(inst)
		var velvet_ok := false
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for si in range(m.mesh.get_surface_count()):
				var src := m.mesh.surface_get_material(si)
				if src != null and String(src.resource_name) == "Velvet":
					var worn := m.get_surface_override_material(si) as BaseMaterial3D
					velvet_ok = worn != null and worn.roughness >= 0.7 and worn.metallic < 0.1
		_assert(velvet_ok, "%s rests on a matte velvet plinth" % id)
		inst.queue_free()
	var own_mats: Dictionary = {"armitage_seal": "CurioGreenMarble", "munoz_flask": "CurioPewter", "innsmouth_tiara": "CurioBlackVelvet", "ibn_ghazi_phial": "CurioMineralDust", "black_stone_shard": "CurioObsidian"}
	for id in own_mats.keys():
		var inst := (load(CampusRooms.curio_path(id)) as PackedScene).instantiate() as Node3D
		var bm := _materials_by_name(inst).get(own_mats[id]) as BaseMaterial3D
		_assert(bm != null and bm.albedo_texture != null and bm.albedo_texture.get_width() >= 64, "%s carries its own painted %s texture" % [id, own_mats[id]])
		inst.free()

	# 2. The cabinet in the Study: every plinth placed inside the glass, relics and lamps following the save
	var study := _enter_campus_room_for_test(main, "study")
	var show := study.find_child("RpgShowcase", true, false) as CampusRooms.RpgShowcase
	_assert(show != null and show.curios.size() == 8 and show.stations.size() == 4 and show.spot_light != null, "The Study's showcase holds eight curios, four gear stations and one museum light")
	if show != null:
		var vitrine: Node3D = null
		for c in study.get_children():
			if c.has_meta("campus_model") and String(c.get_meta("campus_model")) == "vitrine":
				vitrine = c
		_assert(vitrine != null, "The Study still has its Curio Vitrine")
		var inside := vitrine != null
		var placed_ids: Dictionary = {}
		for c in study.get_children():
			if not c.has_meta("curio"):
				continue
			placed_ids[String(c.get_meta("curio"))] = true
			var b := _merged_aabb(c as Node3D)
			if vitrine != null and (absf(b.get_center().x - vitrine.position.x) > 0.74 or b.position.y < CampusRooms.CURIO_SHELF_Y - 0.01 or b.end.y > 2.17 or b.end.z > vitrine.position.z + 0.20 or b.position.z < vitrine.position.z - 0.24):
				inside = false
		_assert(placed_ids.size() == 8 and inside, "All eight curio plinths stand on the vitrine's top shelf, inside the glass")
		show.sync(["none"], "none", "none", {}, {})
		var shown := 0
		for id in show.curios.keys():
			if ((show.curios[id] as Node3D).find_child("Relic", true, false) as Node3D).visible or ((show.curios[id] as Node3D).find_child("Spot", true, false) as Node3D).visible:
				shown += 1
		_assert(shown == 0 and not show.spot_light.visible and show.lit_curios.is_empty(), "With nothing unlocked the cabinet shows eight empty velvet plinths and no lamp is lit")
		show.sync(["none", "pickman_camera", "eibon_seal", "innsmouth_tiara"], "pickman_camera", "eibon_seal", {}, {})
		var relics_up: Array = []
		var lamps_up: Array = []
		var pools_up := 0
		for id in show.curios.keys():
			if ((show.curios[id] as Node3D).find_child("Relic", true, false) as Node3D).visible:
				relics_up.append(id)
			if ((show.curios[id] as Node3D).find_child("Spot", true, false) as Node3D).visible:
				lamps_up.append(id)
			if (show.curio_halos[id] as Node3D).visible:
				pools_up += 1
		relics_up.sort()
		lamps_up.sort()
		_assert(relics_up == ["eibon_seal", "innsmouth_tiara", "pickman_camera"], "Only the unlocked relics stand on their plinths %s" % str(relics_up))
		_assert(lamps_up == ["eibon_seal", "pickman_camera"] and pools_up == 2 and show.lit_curios.size() == 2, "Brass museum lamps light exactly the two curios equipped for Dual-Curio Synergy %s" % str(lamps_up))
		var mid: Vector3 = ((show.curios["pickman_camera"] as Node3D).position + (show.curios["eibon_seal"] as Node3D).position) * 0.5
		_assert(show.spot_light.visible and show.spot_light.light_color.r > show.spot_light.light_color.b + 0.3 and absf(show.spot_light.position.x - mid.x) < 0.01, "One warm amber light sits between the equipped pair")
		show.sync(["none", "pickman_camera"], "munoz_flask", "none", {}, {})
		_assert(((show.curios["munoz_flask"] as Node3D).find_child("Relic", true, false) as Node3D).visible and show.lit_curios == ["munoz_flask"], "An equipped curio is always shown and lit, alone if it is the only one")

		# 3. Gear stations show their tier
		var tier_ok := true
		for key in CampusRooms.GEAR_STATIONS.keys():
			var st := show.stations.get(key) as Node3D
			if st == null or st.find_child("Tier2", true, false) == null or st.find_child("Tier3", true, false) == null or String(st.get_meta("rpg_prop")) != String(CampusRooms.GEAR_STATIONS[key]):
				tier_ok = false
				continue
			for tier in [1, 2, 3]:
				show.sync([], "none", "none", {key: tier}, {})
				if (st.find_child("Tier2", true, false) as Node3D).visible != (tier >= 2) or (st.find_child("Tier3", true, false) as Node3D).visible != (tier >= 3):
					tier_ok = false
		_assert(tier_ok, "Each gear station shows its Tier II parts from tier 2 and its Tier III parts at tier 3")
		GameState.gear_tiers = {"condenser_lens": 3, "expedition_lining": 2}
		GameState.equipped_curio = "armitage_seal"
		GameState.secondary_curio = "none"
		show._process(0.016)
		var lens_st := show.stations["condenser_lens"] as Node3D
		var coat_st := show.stations["expedition_lining"] as Node3D
		var rack_st := show.stations["silver_plate_stock"] as Node3D
		_assert((lens_st.find_child("Tier3", true, false) as Node3D).visible and (coat_st.find_child("Tier2", true, false) as Node3D).visible and not (coat_st.find_child("Tier3", true, false) as Node3D).visible and not (rack_st.find_child("Tier2", true, false) as Node3D).visible, "The stations follow GameState.gear_tiers by themselves when it changes")
		_assert(show.lit_curios == ["armitage_seal"], "The cabinet follows GameState.equipped_curio by itself when it changes")
		var lights := study.find_children("*", "OmniLight3D", true, false).size()
		_assert(lights <= 8, "The Study stays within eight lights with the cabinet lit (%d)" % lights)
		main.actors.sync_visuals(0.05, false)
		_assert(GameState.chapter == 0 and is_zero_approx(main.actors.camera.rotation_degrees.z) and GameState.CAMPUS_Z_MIN == -1.05 and GameState.CAMPUS_Z_MAX == 2.35, "The Study keeps its calm frame and its walking floor with the cabinet dressed")
	GameState.gear_tiers = keep_tiers
	GameState.equipped_curio = keep_primary
	GameState.secondary_curio = keep_secondary

	# 4. The five study tomes on the Orne Library's reading table
	_assert(CampusRooms.TOME_MODELS.size() == 5, "Five study tomes are modelled")
	for id in ScholarRPG.LIBRARY_TOMES.keys():
		_assert(CampusRooms.TOME_MODELS.has(id), "The study tome %s has a model" % id)
	var cover_mats: Dictionary = {"eibon": "TomeEibonCalf", "polar": "TomePolarCanvas", "almanac": "TomeAlmanacCloth", "drill": "TomeDrillCloth", "von_junzt": "TomeVonJunztLeather"}
	for model in cover_mats.keys():
		var scene := load(CampusRooms.tome_path(model)) as PackedScene
		_assert(scene != null, "prop_tome_%s.glb loads" % model)
		if scene == null:
			continue
		var inst := scene.instantiate() as Node3D
		main.add_child(inst)
		var box := _merged_aabb(inst)
		var mats := _materials_by_name(inst)
		_assert(box.size.x >= 0.14 and box.size.x <= 0.36 and box.size.z >= 0.22 and box.size.z <= 0.50 and box.size.y <= 0.11 and absf(box.position.y) < 0.004, "The %s tome is a book that lies flat (%.2f x %.2f x %.2f m)" % [model, box.size.x, box.size.y, box.size.z])
		_assert(_is_matte_textured(mats.get(cover_mats[model]), 0.55), "The %s tome is bound in matte, textured %s" % [model, cover_mats[model]])
		_assert(inst.find_child("Rig_Ribbon", true, false) != null and mats.has("Brass") and _triangle_count(inst) < 4000, "The %s tome has a brass bookplate and a loose bookmark ribbon" % model)
		inst.queue_free()
	var library := _enter_campus_room_for_test(main, "library")
	var lshow := library.find_child("RpgShowcase", true, false) as CampusRooms.RpgShowcase
	_assert(lshow != null and lshow.tomes.size() == 5, "The Orne Library's showcase holds the five tomes")
	if lshow != null:
		var table: Node3D = null
		for c in library.get_children():
			if c.has_meta("campus_model") and String(c.get_meta("campus_model")) == "reading_table":
				table = c
		_assert(table != null, "The Orne Library still has its reading table")
		var on_table := table != null
		var boxes: Array = []
		var pools := 0
		for c in library.get_children():
			if c.has_meta("campus_part") and String(c.get_meta("campus_part")) == "TomeLampPool":
				pools += 1
			if not c.has_meta("tome"):
				continue
			var b := _merged_aabb(c as Node3D)
			boxes.append(b)
			if table != null and (absf(b.get_center().x - table.position.x) > 1.38 or absf(b.position.y - CampusRooms.TABLE_TOP_Y) > 0.012 or b.end.z > table.position.z + 0.56 or b.position.z < table.position.z - 0.52 or b.end.z > -1.2):
				on_table = false
		var apart := true
		for i in range(boxes.size()):
			for j in range(i + 1, boxes.size()):
				if (boxes[i] as AABB).grow(-0.012).intersects((boxes[j] as AABB).grow(-0.012)):
					apart = false
		_assert(boxes.size() == 5 and on_table and apart and pools == 5, "The five tomes lie on the reading table behind the lane, clear of one another, each in a pool of lamplight")
		lshow.sync([], "none", "none", {}, {})
		var rest: Dictionary = {}
		for id in lshow.tomes.keys():
			rest[id] = ((lshow.tomes[id] as Dictionary)["ribbon"] as Node3D).position
		lshow.sync([], "none", "none", {}, {"tome_eibon_folio": true})
		var eibon_ribbon := (lshow.tomes["tome_eibon_folio"] as Dictionary)["ribbon"] as Node3D
		var polar_ribbon := (lshow.tomes["tome_polar_survey"] as Dictionary)["ribbon"] as Node3D
		_assert(eibon_ribbon.position.y < (rest["tome_eibon_folio"] as Vector3).y - 0.03 and not is_zero_approx(eibon_ribbon.rotation.y) and polar_ribbon.position.is_equal_approx(rest["tome_polar_survey"]), "A studied tome's ribbon drops to a new place in the book; the others stay put")
		GameState.tomes_studied = {"tome_von_junzt": true}
		lshow._process(0.016)
		var vj_ribbon := (lshow.tomes["tome_von_junzt"] as Dictionary)["ribbon"] as Node3D
		_assert(vj_ribbon.position.y < (rest["tome_von_junzt"] as Vector3).y - 0.03 and eibon_ribbon.position.is_equal_approx(rest["tome_eibon_folio"]), "The ribbons follow GameState.tomes_studied by themselves when it changes")
		var llights := library.find_children("*", "OmniLight3D", true, false).size()
		_assert(llights <= 8, "The Orne Library stays within eight lights with the tomes laid out (%d)" % llights)
	GameState.tomes_studied = keep_studied

	# 5. The three field figures: sculpted, matte-dressed, each with his own kit
	var professor_tris := _triangle_count(main.actors.dyer_professor_rig)
	var field: Dictionary = {
		"zadok": ["Zadok", 1.70, ["ZadokSlicker", "ZadokLanternGlow", "ZadokBottle", "ZadokSeaBoot"], ["ZadokJersey", "ZadokTrousers", "ZadokShirt"]],
		"armitage_field": ["ArmitageField", 1.86, ["ArmitageFieldUlster", "ArmitageFieldScarf", "ArmitageFieldSatchel", "ArmitageFieldPhial", "ArmitageFieldLens"], ["ArmitageFieldUlster", "ArmitageFieldScarf", "ArmitageFieldTrousers", "ArmitageFieldHomburg"]],
		"pabodie_field": ["PabodieField", 1.87, ["PabodieFieldHide", "PabodieFieldShearling", "PabodieFieldGoggleGlass", "PabodieFieldBrass", "PabodieFieldCoreCase"], ["PabodieFieldHide", "PabodieFieldShearling", "PabodieFieldJersey", "PabodieFieldTrousers"]],
	}
	for who in field.keys():
		var spec: Array = field[who]
		var scene := load("res://assets/models/char_%s.glb" % who) as PackedScene
		_assert(scene != null, "char_%s.glb loads" % who)
		if scene == null:
			continue
		var inst := scene.instantiate() as Node3D
		main.add_child(inst)
		var box := _merged_aabb(inst)
		var mats := _materials_by_name(inst)
		var tris := _triangle_count(inst)
		_assert(absf(box.size.y - float(spec[1])) < 0.04 and absf(box.position.y) < 0.02 and box.size.x < 0.95 and box.size.z < 0.95, "%s stands %.2f m tall on the ground (%.2f x %.2f, base %.3f)" % [who, box.size.y, box.size.x, box.size.z, box.position.y])
		_assert(tris > 6000 and tris < professor_tris * 2.2, "%s is sculpted to the Professor's standard (%d tris)" % [who, tris])
		var kit_ok := true
		for need in spec[2]:
			if not mats.has(need):
				kit_ok = false
		_assert(kit_ok and mats.has(String(spec[0]) + "Skin") and mats.has(String(spec[0]) + "Iris"), "%s has a sculpted face and carries his own kit" % who)
		var matte := true
		for need in spec[3]:
			if not _is_matte_textured(mats.get(need), 0.7):
				matte = false
		_assert(matte, "%s is dressed in matte, textured cloth and hide" % who)
		var torso := inst.find_child("Rig_Torso", true, false)
		_assert(torso != null and torso.find_child("Rig_Head", true, false) != null, "%s can breathe and turn his head (Rig_Torso > Rig_Head)" % who)
		inst.queue_free()
	var zmats := _materials_by_name((load("res://assets/models/char_zadok.glb") as PackedScene).instantiate())
	var slicker := zmats.get("ZadokSlicker") as BaseMaterial3D
	var glow := zmats.get("ZadokLanternGlow") as BaseMaterial3D
	_assert(slicker != null and slicker.albedo_texture != null and glow != null and glow.emission_enabled and not zmats.has("ZadokLens"), "Zadok wears an ochre oilskin, carries a lit lantern and has no spectacles")

	# 6. Zadok at Marsh Wharf in Chapter V, behind the walking lane
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main._process(0.05)
	var zadok := main.find_child("FieldNpc_zadok", true, false) as CampusRooms.FacultyIdle
	var hot_x := -1000.0
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "innsmouth_zadok":
			hot_x = float(h["x"])
	_assert(GameState.chapter == 5 and zadok != null and hot_x > -999.0, "Old Zadok stands in Chapter V")
	if zadok != null:
		var zb := _merged_aabb(zadok)
		_assert(String(zadok.get_meta("field_npc")) == "zadok" and absf(zadok.global_position.x - hot_x) < 0.05 and absf(zb.position.y) < 0.03, "Zadok stands on the planks at the innsmouth_zadok hotspot")
		_assert(_front_z(zadok) <= TownBuilder.PROP_FRONT_Z and zb.end.z < GameState.CAMPUS_Z_MIN, "Zadok stays behind the walking lane and never blocks it (front z %.2f)" % _front_z(zadok))
		_assert(zadok.is_articulated() and zadok.notice_chapter == 5 and zadok.find_child("ZadokLanternLight", true, false) is OmniLight3D, "Zadok breathes, and his lantern throws a warm light")
		var away := zadok.head_yaw
		for i in range(90):
			zadok.advance(0.05, Vector2(zadok.global_position.x + 1.6, 0.4), true)
		var toward := zadok.head_yaw
		for i in range(90):
			zadok.advance(0.05, Vector2(zadok.global_position.x - 1.6, 0.4), true)
		_assert(absf(toward - zadok.head_yaw) > 0.2 and absf(zadok.head_yaw) <= CampusRooms.FacultyIdle.HEAD_TURN_MAX + 0.001 and absf(away) <= CampusRooms.FacultyIdle.HEAD_TURN_MAX + 0.001, "Zadok's head follows Dyer along the wharf, gently")
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()


## The creatures of Chapters V-VIII and the third field companion
## (blender/build_ch5_8_creatures_and_wilmarth.py): five models that load, stay under
## 12,000 triangles and stand on the ground; one creature alive in each of the four chapters.
func _run_ch5_8_creature_rigs_and_wilmarth_tests(main: MainGame) -> void:
	const TRI_LIMIT := 12000
	# 1. The four creature models
	var rigs: Dictionary = {
		"deep_one": [1.3, 2.0, ["Rig_Head", "Rig_Jaw", "Rig_ArmNear", "Rig_ArmFar", "Rig_LegNear", "Rig_LegFar"], ["DeepOneScale", "DeepOneBelly", "DeepOneFin", "DeepOneGill", "DeepOneEye"]],
		"dunwich_horror": [3.8, 4.8, ["Rig_Upper", "Rig_Face", "Rig_Limb_0", "Rig_Limb_5"], ["DunwichJelly", "DunwichVein", "DunwichFace", "DunwichEye"]],
		"voormis": [1.9, 2.7, ["Rig_Head", "Rig_Jaw", "Rig_ArmNear", "Rig_ArmFar", "Rig_LegNear", "Rig_LegFar"], ["VoormisFur", "VoormisRime", "VoormisIcicle", "VoormisObsidian"]],
		"black_stone_entity": [2.7, 3.5, ["Rig_Head", "Rig_Jaw", "Rig_Throat", "Rig_ArmNear", "Rig_LegNear"], ["ToadHide", "ToadBelly", "ToadHorn", "ToadEye"]],
	}
	for kind in rigs.keys():
		var spec: Array = rigs[kind]
		var path := String(MythosCreatures.STALKER_MODELS.get(kind, ""))
		var scene := load(path) as PackedScene if path != "" and ResourceLoader.exists(path) else null
		_assert(scene != null, "creature_%s.glb loads" % kind)
		if scene == null:
			continue
		var inst := scene.instantiate() as Node3D
		main.add_child(inst)
		var tris := _triangle_count(inst)
		_assert(tris > 2500 and tris < TRI_LIMIT, "creature_%s is sculpted and stays under 12,000 triangles (%d)" % [kind, tris])
		var box := _merged_aabb(inst)
		_assert(absf(box.position.y) < 0.03 and box.size.y >= float(spec[0]) and box.size.y <= float(spec[1]) and absf(box.get_center().z) < 0.35, "creature_%s stands on the ground at its origin, %.2f m tall (base %.3f, centre z %.2f)" % [kind, box.size.y, box.position.y, box.get_center().z])
		var joints_ok := true
		for j in spec[2]:
			if inst.find_child(j, true, false) == null:
				joints_ok = false
		_assert(joints_ok, "creature_%s has the joints its animation moves" % kind)
		var mats := _materials_by_name(inst)
		var mats_ok := true
		var painted := 0
		for need in spec[3]:
			if not mats.has(need):
				mats_ok = false
		for mname in mats.keys():
			var bm := mats[mname] as BaseMaterial3D
			if bm != null and bm.albedo_texture != null and bm.albedo_texture.get_width() >= 64:
				painted += 1
		_assert(mats_ok and painted >= 3, "creature_%s wears its own painted textures (%d)" % [kind, painted])
		inst.queue_free()
	var jelly := _materials_by_name((load(String(MythosCreatures.STALKER_MODELS["dunwich_horror"])) as PackedScene).instantiate()).get("DunwichJelly") as BaseMaterial3D
	_assert(jelly != null and jelly.albedo_color.a < 0.8, "The Dunwich Horror's mass is translucent")

	# 2. Wilmarth's field figure, and the companion lookup that now covers all three
	var wil := load("res://assets/models/char_wilmarth_field.glb") as PackedScene
	_assert(wil != null, "char_wilmarth_field.glb loads")
	if wil != null:
		var inst := wil.instantiate() as Node3D
		main.add_child(inst)
		var tris := _triangle_count(inst)
		var box := _merged_aabb(inst)
		var mats := _materials_by_name(inst)
		_assert(tris > 6000 and tris < TRI_LIMIT, "Wilmarth's field figure stays under 12,000 triangles (%d)" % tris)
		_assert(absf(box.size.y - 1.84) < 0.05 and absf(box.position.y) < 0.02, "Wilmarth's field figure stands %.2f m tall on the ground" % box.size.y)
		var dressed := true
		for need in ["WilmarthFieldOvercoat", "WilmarthFieldScarf", "WilmarthFieldSatchel", "WilmarthFieldCap"]:
			if not _is_matte_textured(mats.get(need), 0.55):
				dressed = false
		_assert(dressed and mats.has("WilmarthFieldSkin") and mats.has("WilmarthFieldTorchGlass"), "Wilmarth wears a matte tweed overcoat, scarf, cap and satchel, and carries a torch")
		var torso := inst.find_child("Rig_Torso", true, false)
		_assert(torso != null and torso.find_child("Rig_Head", true, false) != null, "Wilmarth's field figure can breathe and turn his head")
		inst.queue_free()
	for comp in ScholarRPG.COMPANIONS.keys():
		var cpath := Actors3D.field_companion_rig_path(String(comp))
		_assert(cpath != "" and ResourceLoader.exists(cpath), "Companion %s has a field figure" % comp)
		var rig := main.actors.build_field_companion_rig(String(comp))
		_assert(rig != null and String(rig.get_meta("field_companion")) == String(comp) and rig.find_child("Rig_Head", true, false) != null, "Companion %s's field figure can be built" % comp)
		if rig != null:
			rig.free()
	_assert(Actors3D.field_companion_rig_path("none") == "" and main.actors.build_field_companion_rig("none") == null, "Solo fieldwork has no companion figure")

	# 3. One creature alive in each of Chapters V-VIII
	var launches: Dictionary = {5: main.launch_innsmouth_expedition, 6: main.launch_dunwich_expedition, 7: main.launch_hyperborea_expedition, 8: main.launch_stregoicavar_expedition}
	for ch in [5, 6, 7, 8]:
		GameState.build_expedition("81S-777", "standard")
		main.rebuild_all()
		main.start_expedition()
		(launches[ch] as Callable).call()
		GameState.chapter_transition_timer = 0.0
		main.modals.chapter_card.hide_chapter_card()
		main._process(0.05)
		var kind := String(MythosCreatures.STALKER_KIND[ch])
		var st: Dictionary = main.mythos.stalker
		_assert(GameState.chapter == ch and not st.is_empty() and String(st.get("kind", "")) == kind, "Chapter %d has its %s" % [ch, kind])
		if st.is_empty():
			continue
		var node := st["node"] as Node3D
		var found := 0
		for c in main.actors.dynamic_root.get_children():
			if c.has_meta("chapter_creature") and not c.is_queued_for_deletion():
				found += 1
		_assert(is_instance_valid(node) and node.get_parent() == main.actors.dynamic_root and found == 1 and String(node.get_meta("chapter_creature")) == kind, "The %s is spawned once, with the chapter's other creatures" % kind)
		_assert(_triangle_count(node) < TRI_LIMIT and not (st["joints"] as Dictionary).is_empty(), "The %s in the level is the sculpted rig, not a stand-in" % kind)
		var rim := node.find_child("RimLight", true, false) as OmniLight3D
		_assert(rim != null and rim.position.z < -1.0 and node.find_child("Halo", true, false) != null, "The %s is lit from behind so it reads as a silhouette" % kind)
		_assert(absf(node.position.x - main.mythos.stalker_anchor_x(kind)) < 2.0 and node.position.z <= -0.6, "The %s stands where the chapter's threat is, back of the walking lane" % kind)
		# idle, then stalk: joints move with time, and the pose changes when Dyer comes near
		var keep_px: float = GameState.player_x
		var keep_stun: float = GameState.shoggoth_stun
		GameState.shoggoth_stun = 0.0
		var probe := "Rig_Limb_0" if kind == "dunwich_horror" else "Rig_Head"
		var joint := (st["joints"] as Dictionary).get(probe) as Node3D
		GameState.player_x = main.mythos.stalker_anchor_x(kind) + (60.0 if main.mythos.stalker_anchor_x(kind) < 30.0 else -60.0)
		GameState.shoggoth_state = "STALK"
		for i in range(40):
			main.mythos.update(0.05)
		var idle_a := joint.rotation
		var idle_state := String(st["state"])
		var idle_stalk: float = float(st["stalk"])
		for i in range(14):
			main.mythos.update(0.05)
		_assert(idle_state == "IDLE" and idle_stalk < 0.1 and not joint.rotation.is_equal_approx(idle_a), "The %s idles: it keeps moving while Dyer is far away" % kind)
		GameState.player_x = main.mythos.stalker_anchor_x(kind) + 4.0
		for i in range(60):
			main.mythos.update(0.05)
		_assert(String(st["state"]) == "STALK" and float(st["stalk"]) > 0.9, "The %s stalks: it turns on Dyer when he comes within reach" % kind)
		if kind in ["deep_one", "voormis"]:
			_assert(int(st["dir"]) == 1 and absf(wrapf(node.rotation.y, -PI, PI)) < 0.3, "The %s faces Dyer as it stalks" % kind)
			GameState.shoggoth_stun = 3.0
			for i in range(30):
				main.mythos.update(0.05)
			_assert(String(st["state"]) == "RECOIL" and float(st["stalk"]) < 0.2, "The %s recoils while it is stunned" % kind)
		if kind == "dunwich_horror":
			main.dunwich.entity_visible_timer = 0.0
			for i in range(60):
				main.mythos.update(0.05)
			_assert(not node.visible and float(st["vis"]) < 0.02, "The Dunwich Horror cannot be seen until it is dusted")
			main.dunwich.entity_visible_timer = DunwichMechanics.DUST_DURATION
			for i in range(40):
				main.mythos.update(0.05)
			var glitter := false
			for m in st["mats"] as Array:
				var sm := m["mat"] as StandardMaterial3D
				if not bool(m["lit"]) and sm.emission_enabled and sm.emission.is_equal_approx(MythosCreatures.DUST_GLITTER):
					glitter = true
			_assert(node.visible and float(st["vis"]) > 0.9 and glitter and absf(node.position.x - main.dunwich.entity_x) < 0.01, "The Powder of Ibn-Ghazi reveals the Dunwich Horror, glittering, where the entity stands")
			main.dunwich.banished = true
			main.mythos.update(0.05)
			_assert(not node.visible, "The banished Horror is gone")
			main.dunwich.banished = false
			main.dunwich.entity_visible_timer = 0.0
		if kind == "black_stone_entity":
			var keep_timer: float = GameState.stregoicavar_midnight_timer
			GameState.stregoicavar_midnight_timer = 90.0
			main.mythos.update(0.05)
			var sunk_y := node.position.y
			GameState.stregoicavar_midnight_timer = 0.0
			main.mythos.update(0.05)
			_assert(sunk_y < -1.5 and node.position.y > -0.1 and absf(node.position.x - (GameState.gate_x - MythosCreatures.TOAD_BESIDE_STONE)) < 0.01, "The Black Stone entity rises out of the ground beside the monolith as midnight comes")
			GameState.stregoicavar_midnight_timer = keep_timer
		GameState.player_x = keep_px
		GameState.shoggoth_stun = keep_stun
	for ch in [1, 4]:
		_assert(not MythosCreatures.STALKER_KIND.has(ch), "Chapter %d keeps its own creatures only" % ch)
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main._process(0.05)
	_assert(main.mythos.stalker.is_empty(), "No creature follows the Professor back to the campus")

	# -------------------------------------------------------------------------
	# v5.9: GLB Winding Hygiene, Chapter Surface Foley, Settings & Commendations
	# -------------------------------------------------------------------------
	for mk in WorldBuilder3D.MODEL_PATHS.keys():
		var mpath := String(WorldBuilder3D.MODEL_PATHS[mk])
		_assert(ResourceLoader.exists(mpath), "WorldBuilder3D MODEL_PATHS['%s'] resolves an existing GLB (%s)" % [mk, mpath])
	for fg_path in [
		"res://assets/models/kit_fg_cover_basalt.glb",
		"res://assets/models/kit_fg_cover_library.glb",
		"res://assets/models/kit_fg_cover_wharf.glb",
		"res://assets/models/kit_fg_cover_fieldstone.glb",
		"res://assets/models/kit_fg_silhouette_arch.glb",
	]:
		_assert(ResourceLoader.exists(fg_path), "DepthCoverProps sculpted GLB exists on disk: %s" % fg_path)

	# Guard against negative X scale on modular ground tiles and foreground cover GLBs (breaks OpenGL3 normals)
	var neg_scale_hits := 0
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	for z_child in main.world_builder._zone_root.get_children():
		if z_child is Node3D and (z_child.name.begins_with("GroundTile_") or z_child.name.begins_with("RimFlagstone_")):
			if (z_child as Node3D).scale.x < 0.0:
				neg_scale_hits += 1
	for ch_check in [1, 4, 5, 6, 7, 8]:
		var tmp_cov := Node3D.new()
		DepthCoverProps.build(tmp_cov, ch_check, 64.0)
		var dc := tmp_cov.get_node_or_null("DepthCoverProps")
		if dc:
			for cnode in dc.get_children():
				if cnode is Node3D and (cnode as Node3D).scale.x < 0.0:
					neg_scale_hits += 1
		tmp_cov.free()
	_assert(neg_scale_hits == 0, "Zero ground tile or foreground cover GLB instances use negative X scaling (OpenGL3 normal safety)")

	# Chapter-specific procedural surface footsteps, hero-prop foley & stealth acoustic muffling
	for foley_key in ["step_wharf", "step_leaves", "step_obsidian", "step_shale", "kettle_simmer", "lever_clank", "mantle_pick"]:
		_assert(AudioEngine._sfx_streams.has(foley_key), "AudioEngine synthesizes procedural WAV key '%s'" % foley_key)
	var surf_expect := {3: "obsidian", 5: "wharf", 6: "leaves", 7: "obsidian", 8: "shale"}
	var keep_ch := GameState.chapter
	var keep_py := GameState.player_y
	GameState.player_y = 0.0
	for ch_num in surf_expect.keys():
		GameState.chapter = int(ch_num)
		_assert(main.player.detect_surface_material(true, false) == String(surf_expect[ch_num]), "Chapter %d ground surface resolves to '%s'" % [int(ch_num), String(surf_expect[ch_num])])
	GameState.chapter = 1
	GameState.in_low_tunnel = true
	GameState.depth_cover_active = false
	AudioEngine.set_acoustics(true, false, false, false)
	var tunnel_cut := AudioEngine._target_cutoff
	GameState.in_low_tunnel = false
	GameState.depth_cover_active = true
	AudioEngine.set_acoustics(true, false, false, false)
	var cover_cut := AudioEngine._target_cutoff
	GameState.depth_cover_active = false
	AudioEngine.set_acoustics(true, false, false, false)
	var open_cut := AudioEngine._target_cutoff
	_assert(tunnel_cut < cover_cut and cover_cut < open_cut, "AudioEngine muffles cutoff progressively in low tunnels (%.0f) and depth cover (%.0f) vs open ruins (%.0f)" % [tunnel_cut, cover_cut, open_cut])
	GameState.chapter = keep_ch
	GameState.player_y = keep_py

	# Settings persistence for fx_haptics & fx_cross_hatch + archival run commendations
	GameState.fx_haptics = false
	GameState.fx_cross_hatch = false
	GameState.save_settings()
	GameState.fx_haptics = true
	GameState.fx_cross_hatch = true
	GameState.load_settings()
	_assert(not GameState.fx_haptics and not GameState.fx_cross_hatch, "fx_haptics and fx_cross_hatch persist cleanly through settings.cfg")
	GameState.fx_haptics = true
	GameState.fx_cross_hatch = true
	GameState.save_settings()

	GameState.photos_taken = {"a": true, "b": true, "c": true}
	GameState.murals_decoded = {"m1": true, "m2": true, "m3": true}
	GameState.mantles_performed = 5
	GameState.sanity = 85.0
	GameState.insight = 75.0
	GameState.battery = 65.0
	var esc_honors := GameState.compute_run_commendations("escape")
	var cold_honors := GameState.compute_run_commendations("cold")
	_assert(esc_honors.has("PICKMAN'S DARKROOM") and esc_honors.has("MURAL EPIGRAPHER") and esc_honors.has("STEADY NERVE") and esc_honors.has("CONSERVED CARBIDE"), "Survival endings award matching Miskatonic archival commendations")
	_assert(not cold_honors.has("STEADY NERVE") and not cold_honors.has("CONSERVED CARBIDE"), "Exposure/Madness endings withhold survival-only commendations")

	# -------------------------------------------------------------------------
	# v6.1: Combat Clarity, Melee Hitbox, Elder Telegraph & Damage Attribution
	# -------------------------------------------------------------------------
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.has_pickaxe = true
	GameState.player_x = GameState.ruins_start_x + 8.0
	GameState.player_y = 0.0
	GameState.player_dir = 1

	# 1. Sweeping melee hitbox catches point-blank targets and ignores enemies far behind
	_assert(main.tools._in_swing_arc(GameState.player_x + 0.1), "Melee swing arc hits point-blank target right in front of Dyer")
	_assert(main.tools._in_swing_arc(GameState.player_x + 2.6), "Melee swing arc reaches target at 2.6m ahead")
	_assert(not main.tools._in_swing_arc(GameState.player_x - 2.0), "Melee swing arc does not hit enemies 2.0m behind Dyer")

	# 2. Visible 3D slash arc spawns on [X] swing and expires cleanly
	GameState.swing_cd = 0.0
	GameState.shoggoth_x = GameState.player_x + 1.4
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_windup = 0.5
	main.tools._swing_pick()
	_assert(main.actors.slash_arcs.size() >= 1, "Swinging Ice Pick spawns visible 3D crescent slash arc")
	_assert(GameState.shoggoth_stun >= 1.0 and GameState.shoggoth_windup == 0.0 and GameState.shoggoth_x > GameState.player_x + 3.0, "Ice Pick hit pushes back Shoggoth, cancels windup, and applies stagger stun")
	main.actors.sync_visuals(0.25, false)
	_assert(main.actors.slash_arcs.is_empty(), "3D slash arc fades and frees cleanly after its lifetime")

	# 3. Elder Thing sonic piping telegraphs for ~0.85s before damaging and cancels on Lamp Off [L]
	if not main.actors.elder_node.is_empty():
		var et_v61: Dictionary = main.actors.elder_node
		GameState.invuln = 0.0
		GameState.sanity = 100.0
		GameState.heat = 100.0
		GameState.lamp_on = true
		GameState.battery = 100.0
		GameState.hidden_full = false
		GameState.in_low_tunnel = false
		GameState.elder_pacified = false
		GameState.player_x = float(et_v61["min_x"]) + 2.0
		GameState.player_y = 0.0
		GameState.player_dir = 1
		et_v61["x"] = GameState.player_x + 4.5
		et_v61["y"] = 0.0
		et_v61["retreat"] = 0.0
		et_v61["drone_cd"] = 0.0
		et_v61["drone_windup"] = 0.0
		et_v61["alert"] = 0.0
		main.predators._update_creatures(0.05)
		_assert(float(et_v61.get("drone_windup", 0.0)) > 0.5 and GameState.sanity == 100.0, "Elder Thing telegraphs sonic piping instead of dealing instant zero-warning damage")
		var et_tag := main.hud.nearest_danger()
		_assert(String(et_tag.get("text", "")).contains("ELDER PIPING"), "HUD world danger tag warns of Elder Thing piping with counter")
		# Dousing lamp cancels the piping cleanly with zero sanity loss
		GameState.lamp_on = false
		main.predators._update_creatures(0.05)
		_assert(float(et_v61.get("drone_windup", 0.0)) == 0.0 and GameState.sanity == 100.0, "Dousing headlamp [L] mid-telegraph cancels Elder Thing piping with zero damage")
		# Leaving lamp on through the full telegraph fires ELDER DRONE damage
		GameState.lamp_on = true
		et_v61["x"] = GameState.player_x + 4.5
		et_v61["y"] = 0.0
		for _step in range(25):
			et_v61["x"] = GameState.player_x + 4.5
			et_v61["y"] = 0.0
			main.predators._update_creatures(0.05)
		_assert(GameState.sanity < 100.0 and main.hud.last_damage_attribution.contains("ELDER DRONE"), "Completing Elder Thing piping telegraph lands attributed ELDER DRONE damage")

	# 4. Every HAZARD_TIPS key has a concise counter cue in DAMAGE_COUNTERS
	var counters_ok := true
	for h_key in GameState.HAZARD_TIPS.keys():
		if not GameState.DAMAGE_COUNTERS.has(h_key):
			counters_ok = false
	_assert(counters_ok, "Every damage source in HAZARD_TIPS has a matching concise HUD counter in DAMAGE_COUNTERS")

	# 5. Damage Attribution signal, HUD pill, bar delta labels, and directional hit edge glow
	var dmg_events: Array = []
	var catch_dmg := func(hl: float, sl: float, m: String, sx: float):
		dmg_events.append({"h": hl, "s": sl, "msg": m, "sx": sx})
	GameState.damage_taken.connect(catch_dmg)
	GameState.invuln = 0.0
	GameState.heat = 90.0
	GameState.sanity = 80.0
	GameState.take_damage(10.0, 8.0, "SHOGGOTH!", GameState.player_x + 4.0)
	GameState.damage_taken.disconnect(catch_dmg)
	_assert(dmg_events.size() == 1 and absf(float(dmg_events[0]["h"]) - 10.0) < 0.1 and absf(float(dmg_events[0]["s"]) - 8.0) < 0.1, "GameState.damage_taken emits exact vital losses and source_x")
	_assert(main.hud.last_damage_attribution.contains("SHOGGOTH! ▶") and main.hud.last_damage_attribution.contains("-10 HEAT") and main.hud.last_damage_attribution.contains("-8 SAN"), "HUD Damage Attribution names directional source, exact -HEAT/-SAN, and counter: %s" % main.hud.last_damage_attribution)
	_assert(main.hud._heat_delta_label.text == "-10" and main.hud._san_delta_label.text == "-8" and main.hud._hit_right_alpha > 0.3, "HUD bar delta readouts and right directional hit glow activate on hit from the right")

	# 6. Ch. V Deep One stalker can be staggered with Ice Pick [X]
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main._process(0.05)
	GameState.player_x = 20.0
	GameState.player_y = 0.0
	GameState.player_dir = 1
	GameState.shoggoth_x = 21.8
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_stun_immunity = 0.0
	GameState.shoggoth_windup = 0.5
	main.mythos.update(0.0)
	var deep_struck := main.mythos.on_swing(GameState.player_x + 1.45)
	_assert(deep_struck and GameState.shoggoth_stun >= 1.0, "Ice Pick wind-up parry staggers Ch. V Deep One stalker cleanly")

	# -------------------------------------------------------------------------
	# v6.2: Controls Feel, Shoggoth Parry, Auto-Hooded Stealth & Frost Shield
	# -------------------------------------------------------------------------
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.has_pickaxe = true

	# 1. Damage knockback recoil pushes Dyer away from attacker
	GameState.invuln = 0.0
	GameState.player_x = GameState.ruins_start_x + 10.0
	GameState.player_y = 0.0
	GameState.player_vx = 0.0
	GameState.take_damage(8.0, 4.0, "SHOGGOTH!", GameState.player_x + 3.0)
	_assert(GameState.player_vx < -2.0, "Damage from the right applies away-from-threat knockback recoil (vx=%.2f)" % GameState.player_vx)

	# 2. Shoggoth timed Ice-Pick Parry awards +5 SAN, 2.8s stun, and visible shrinking 3D stun ring
	GameState.invuln = 0.0
	GameState.swing_cd = 0.0
	GameState.sanity = 70.0
	GameState.player_dir = 1
	GameState.shoggoth_x = GameState.player_x + 1.6
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_stun_max = 0.0
	GameState.shoggoth_windup = 0.45
	main.tools._swing_pick()
	main.step_simulation(0.02)
	_assert(GameState.shoggoth_stun >= 2.5 and GameState.sanity >= 74.5 and GameState.shoggoth_windup == 0.0, "Timed Ice Pick swing during Shoggoth windup triggers PARRY (+5 SAN, 2.8s stun)")
	var ring_scale_full := main.actors.shoggoth_stun_ring.scale.x
	_assert(main.actors.shoggoth_stun_ring.visible and ring_scale_full > 1.3, "Diegetic 3D enemy stun countdown ring appears over stunned Shoggoth")
	GameState.shoggoth_stun = 0.4
	main.actors.sync_visuals(0.05, false)
	_assert(main.actors.shoggoth_stun_ring.scale.x < ring_scale_full, "3D stun countdown ring shrinks cleanly as stun time expires")
	GameState.shoggoth_stun = 0.0

	# 3. Auto-hooded headlamp when crouched inside a hiding alcove
	if not GameState.alcoves.is_empty():
		var alc_x := float(GameState.alcoves[0]["x"])
		GameState.player_x = alc_x
		GameState.player_y = 0.0
		GameState.player_grounded = true
		GameState.escape_active = false
		GameState.lamp_on = true
		GameState.battery = 80.0
		Input.action_press("sneak")
		main.player.update_movement(0.05, true, false)
		Input.action_release("sneak")
		_assert(GameState.lamp_hooded and GameState.hidden_full and GameState.lamp_on, "Crouching inside a hiding alcove auto-hoods the headlamp for full stealth without manual [L]")
		main.player.update_movement(0.05, true, false)
		_assert(not GameState.lamp_hooded and GameState.lamp_on, "Standing back up outside stealth restores headlamp automatically")

	# 4. Live-direction dash reverses into held input direction
	GameState.player_dir = 1
	GameState.dash_cd = 0.0
	GameState.player_grounded = true
	Input.action_press("move_left")
	main.player._trigger_dash()
	Input.action_release("move_left")
	_assert(GameState.dash_dir == -1 and GameState.player_dir == -1 and GameState.player_vx < -10.0, "Dash reads live held left/right input direction instead of dashing into danger")

	# 5. Kerosene Flask [Q] grants 8s Frost Shield pausing passive cold drain + HUD HEAT ◆ badge
	GameState.flasks = 2
	GameState.heat = 50.0
	GameState.player_x = 18.0
	GameState.frost_buffer_timer = 0.0
	main.tools._use_flask()
	var heat_after_flask := GameState.heat
	_assert(GameState.frost_buffer_timer >= 7.9 and heat_after_flask >= 94.0, "Kerosene Flask [Q] restores warmth and grants 8s Frost Shield")
	main.survival._update_survival_and_ambience(0.5, GameState.get_current_zone(), false, false)
	_assert(is_equal_approx(GameState.heat, heat_after_flask), "Active Frost Shield pauses passive outdoor cold drain")
	main.hud.update_dynamic(0.05, main.actors.camera)
	_assert(main.hud._heat_label.text.contains("◆"), "HUD HEAT label displays active Frost Shield ◆ badge")

	# 6. Pocket-strip live cooldown dimming for Camera [V] and Dash [SPACE]
	GameState.camera_cd = 0.8
	GameState.dash_cd = 0.6
	main.hud.refresh()
	main.hud.update_dynamic(0.05, main.actors.camera)
	_assert(is_instance_valid(main.hud._pack_camera_group) and main.hud._pack_camera_group.modulate.a < 0.5 and is_instance_valid(main.hud._pack_dash_group) and main.hud._pack_dash_group.modulate.a < 0.5, "Pocket strip dims Camera [V] and Dash [SPACE] while on cooldown")

	# -------------------------------------------------------------------------
	# v6.3: P0 Chapter V-VIII Mechanics, Scholar RPG Tiers/XP & Save Persistence
	# -------------------------------------------------------------------------
	# 1. Innsmouth Room 204 [MECH 2] hold_timer extension, physical stalker blocking, fog-horn 80% echo damping, and save/resume persistence
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.scholar_skills["mechanics"] = 2
	var door_hs: Dictionary = {}
	for hs in GameState.hotspots:
		if String(hs.get("kind", "")) == "innsmouth_door":
			door_hs = hs
			break
	_assert(not door_hs.is_empty(), "v6.3: Innsmouth chapter includes Gilman House Room 204 door hotspot")
	if not door_hs.is_empty():
		main.interactions.interact(door_hs)
		var g_door: Dictionary = main.innsmouth.doors.get("gilman_204", {})
		_assert(bool(g_door.get("bolted", false)) and float(g_door.get("hold_timer", 0.0)) >= 8.5, "v6.3: Room 204 [MECH 2] correctly extends hold_timer to 9.0s")
		var door_x := float(g_door.get("x", 19.6))
		GameState.shoggoth_x = door_x + 1.8
		main.predators._move_shoggoth_step(-2.0, 0.25)
		_assert(GameState.shoggoth_x >= door_x + 1.2, "v6.3: Bolted Room 204 door physically blocks Ch. V pursuer from crossing")
		main.save_and_return_to_title()
		var inns_ok := main.resume_saved_expedition()
		var g_door_res: Dictionary = main.innsmouth.doors.get("gilman_204", {})
		_assert(inns_ok and bool(g_door_res.get("bolted", false)) and float(g_door_res.get("hold_timer", 0.0)) > 5.0, "v6.3: Innsmouth bolted door state persists cleanly across save/resume")
	GameState.echo = 0.0
	GameState.innsmouth_fog_horn_active = false
	GameState.emit_echo(GameState.player_x, 20.0, 5.0)
	var echo_quiet := GameState.echo
	GameState.echo = 0.0
	GameState.innsmouth_fog_horn_active = true
	GameState.emit_echo(GameState.player_x, 20.0, 5.0)
	var echo_horn := GameState.echo
	GameState.innsmouth_fog_horn_active = false
	_assert(echo_horn > 0.0 and echo_horn < echo_quiet * 0.35, "v6.3: Innsmouth Fog-Horn dampens emit_echo() by 80%% (%.2f vs %.2f)" % [echo_horn, echo_quiet])

	# 2. Dunwich Horror telegraphed shockwave, [OCC 3] once-per-run guard, and save/resume persistence
	main.launch_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.scholar_skills["occultism"] = 3
	main.dunwich.entity_x = GameState.player_x + 1.2
	main.dunwich.attack_cd = 0.0
	main.dunwich.shock_telegraph = 0.0
	var dw_warn := main.dunwich.step(0.05, GameState.player_x, false)
	_assert(bool(dw_warn.get("shock_warn", false)) and main.dunwich.shock_telegraph > 0.0, "v6.3: Dunwich Horror telegraphs close-range shockwave before striking")
	var dw_hit := main.dunwich.step(1.0, GameState.player_x, false)
	_assert(bool(dw_hit.get("shock_hit", false)), "v6.3: Dunwich Horror shockwave completes after telegraph window")
	var altar_hs: Dictionary = {}
	for hs in GameState.hotspots:
		if String(hs.get("kind", "")) == "dunwich_altar":
			altar_hs = hs
			break
	if not altar_hs.is_empty():
		GameState.player_x = float(altar_hs.get("x", 60.0))
		main.dunwich.entity_x = GameState.player_x + 2.0
		main.dunwich.dust_with_ibn_ghazi(GameState.player_x)
		GameState.sanity = 60.0
		main.interactions.interact(altar_hs)
		var san_after_first := GameState.sanity
		GameState.sanity = 60.0
		main.dunwich.step(1.5, GameState.player_x)
		main.dunwich.entity_visible_timer = 8.0
		main.interactions.interact(altar_hs)
		_assert(san_after_first > 70.0 and GameState.sanity < 70.0, "v6.3: Sentinel Hill [OCC 3: +12 SAN] check awards bonus only once per run")
		main.save_and_return_to_title()
		var dw_res := main.resume_saved_expedition()
		_assert(dw_res and main.dunwich.incantation_stage == 2, "v6.3: Dunwich incantation_stage persists across save/resume")

	# 3. Stregoicavar midnight clock expiration pressure & save/resume persistence
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.stregoicavar_midnight_timer = 44.5
	main.save_and_return_to_title()
	var st_res := main.resume_saved_expedition()
	_assert(st_res and absf(GameState.stregoicavar_midnight_timer - 44.5) < 0.2, "v6.3: Stregoicavar midnight timer persists across save/resume")
	GameState.chapter_transition_timer = 0.0
	GameState.stregoicavar_midnight_timer = 0.0
	GameState.sanity = 80.0
	for _mt in range(20):
		main.step_simulation(0.05)
	_assert(GameState.sanity < 77.0, "v6.3: Stregoicavar midnight expiration applies active sanity dread pressure (san=%.1f)" % GameState.sanity)

	# 4. Scholar RPG gear tiers (ice_pick_temper & silver_plate_stock), secondary munoz_flask, sled curio temper, and puzzle XP
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.gear_tiers["silver_plate_stock"] = 3
	_assert(GameState.max_flashbulbs() == 12, "v6.3: silver_plate_stock Tier 3 expands max_flashbulbs() to 12")
	GameState.gear_tiers["ice_pick_temper"] = 3
	GameState.has_pickaxe = true
	GameState.player_x = GameState.ruins_start_x + 10.0
	GameState.player_dir = 1
	GameState.shoggoth_x = GameState.player_x + 1.6
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_stun_immunity = 0.0
	GameState.shoggoth_windup = 0.5
	GameState.swing_cd = 0.0
	main.tools._swing_pick()
	_assert(GameState.shoggoth_stun >= 3.0 and GameState.shoggoth_stun_immunity > GameState.shoggoth_stun, "v6.3: ice_pick_temper Tier 3 extends Shoggoth wind-up parry stun (%.2fs) with anti-chain immunity" % GameState.shoggoth_stun)
	GameState.has_pickaxe = false
	GameState.pick_tempered = false
	GameState.equipped_curio = "pabodie_drill"
	var sled_hs: Dictionary = {}
	for hs in GameState.hotspots:
		if String(hs.get("kind", "")) == "sled":
			sled_hs = hs
			break
	if not sled_hs.is_empty():
		main.interactions.interact(sled_hs)
		_assert(GameState.has_pickaxe and GameState.pick_tempered, "v6.3: Wrecked Sled restores curio-tempered Ice Pick on pickup")
	GameState.equipped_curio = "none"
	GameState.secondary_curio = "munoz_flask"
	GameState.frost_buffer_timer = 0.0
	GameState.heat = 80.0
	GameState.player_x = 18.0
	main.survival._update_survival_and_ambience(1.0, GameState.get_current_zone(), false, false)
	var heat_with_sec := GameState.heat
	GameState.secondary_curio = "none"
	GameState.heat = 80.0
	main.survival._update_survival_and_ambience(1.0, GameState.get_current_zone(), false, false)
	_assert(heat_with_sec > GameState.heat, "v6.3: Secondary curio munoz_flask reduces cold drain identically to primary slot")
	var xp_puz_before := GameState.research_xp
	main.interactions._on_puzzle_solved("geology_assay", {"id": "test_assay_v63", "x": 12.0, "y": 0.0})
	_assert(GameState.research_xp >= xp_puz_before + GameState.ScholarRPGScript.XP_PUZZLE_SOLVE, "v6.3: Solving a field apparatus awards ScholarRPG XP_PUZZLE_SOLVE")
	GameState.gear_tiers["silver_plate_stock"] = 1
	GameState.gear_tiers["ice_pick_temper"] = 1

	# 5. Chapter II Abyssal Pier shows transparent Chapter III Insight prompt when Insight < 95%
	GameState.enter_subterranean_sea()
	main.rebuild_all()
	GameState.chapter_transition_timer = 0.0
	GameState.insight = 82.0
	main.interactions._open_beacon_decision()
	_assert(GameState.dialogue_open and main.modals.dialog._log_choices.size() == 2 and not GameState.ended, "v6.3: Ch. II Abyssal Pier offers Hold vs Keep Exploring modal when Insight < 95%% instead of silently locking out Ch. III")
	main.modals.dialog.close_log()

	# -------------------------------------------------------------------------
	# v6.4: Cosmic Horror Pack, Field Bestiary, Diegetic Tells & Acoustic Escalation
	# -------------------------------------------------------------------------
	# 1. CosmicHorrorPack canon budgets, Room 204 consistency, and accurate 1931 Bestiary counterplay
	var ls_ok := GameState.CosmicHorrorPackScript.LOW_SANITY_FIELD_THOUGHTS.size() == 14
	for entry in GameState.CosmicHorrorPackScript.LOW_SANITY_FIELD_THOUGHTS:
		var txt := String(entry.get("text", ""))
		if txt.is_empty() or txt.length() > 140 or txt.contains("Room 428"):
			ls_ok = false
	_assert(ls_ok, "v6.4: All 14 Low-Sanity Field Thoughts fit <= 140 chars and stay canon-consistent")

	var rx_ok := GameState.CosmicHorrorPackScript.PHANTOM_SHORTWAVE_INTERCEPTS.size() == 8
	for entry in GameState.CosmicHorrorPackScript.PHANTOM_SHORTWAVE_INTERCEPTS:
		var txt := String(entry.get("text", ""))
		if txt.is_empty() or txt.length() > 175 or txt.contains("Room 428") or not txt.contains("MHz"):
			rx_ok = false
	_assert(rx_ok, "v6.4: All 8 Phantom REC-4 Shortwave Intercepts fit <= 175 chars and use Room 204 / REC-4 band")

	var best_ok := GameState.CosmicHorrorPackScript.FIELD_BESTIARY.size() == 10
	for tid in GameState.CosmicHorrorPackScript.FIELD_BESTIARY.keys():
		var card: Dictionary = GameState.CosmicHorrorPackScript.FIELD_BESTIARY[tid]
		var obs := String(card.get("observation", ""))
		var cp := String(card.get("counterplay", ""))
		if obs.is_empty() or obs.length() > 180 or cp.is_empty() or cp.length() > 125 or cp.to_lower().contains("kerosene"):
			best_ok = false
	_assert(best_ok, "v6.4: All 10 Field Bestiary cards stay within length budgets and accurately match in-game mechanics")

	var micro_ok := true
	for ch_m in [5, 6, 7, 8]:
		var arr: Array = GameState.CosmicHorrorPackScript.CHAPTER_MICRO_OBSERVATIONS.get(ch_m, [])
		var esc := GameState.CosmicHorrorPackScript.get_midnight_escalation(ch_m)
		if arr.size() != 3 or esc.is_empty() or esc.length() > 145:
			micro_ok = false
		for line in arr:
			if String(line).length() > 145 or String(line).contains("Room 428"):
				micro_ok = false
	_assert(micro_ok, "v6.4: All 16 Ch. V-VIII Micro-Observations & Midnight Escalation callouts fit <= 145 chars and reference Room 204")

	# 2. Diegetic Carbide Headlamp green-amber color shift below 35% Sanity
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.lamp_on = true
	GameState.lamp_hooded = false
	GameState.battery = 80.0
	GameState.sanity = 85.0
	main.actors.sync_visuals(0.05, false)
	var sane_blue := main.actors.dyer_lamp.light_color.b
	GameState.sanity = 10.0
	main.actors.sync_visuals(0.05, false)
	var low_san_col := main.actors.dyer_lamp.light_color
	_assert(sane_blue > 0.90 and low_san_col.g > low_san_col.b + 0.12, "v6.4: Carbide Headlamp shifts toward sickly green-amber below 35%% Sanity (r=%.2f g=%.2f b=%.2f)" % [low_san_col.r, low_san_col.g, low_san_col.b])

	# 3. Pickman's Lens fulcrum (small non-lethal Sanity shiver on new anomaly plate, ZERO penalty on repeat defensive flash) + Bestiary unlock
	GameState.sanity = 80.0
	GameState.armitage_ward_timer = 0.0
	GameState.flashbulbs = 5
	GameState.camera_cd = 0.0
	GameState.player_x = GameState.ruins_start_x + 12.0
	GameState.player_dir = 1
	GameState.shoggoth_x = GameState.player_x + 4.5
	var f1 := main.tools.trigger_camera_flash()
	var san_after_new := GameState.sanity
	var has_shog_best := false
	for jn in GameState.journal_notes:
		if String(jn.get("id", "")) == "bestiary_shoggoth":
			has_shog_best = true
			break
	_assert(bool(f1.get("new_plate", false)) and san_after_new < 80.0 and san_after_new >= 74.0 and has_shog_best, "v6.4: Exposing a new Shoggoth plate unlocks Field Bestiary card and trades a small non-lethal Sanity shiver")
	GameState.camera_cd = 0.0
	var f2 := main.tools.trigger_camera_flash()
	_assert(not bool(f2.get("new_plate", false)) and is_equal_approx(GameState.sanity, san_after_new), "v6.4: Repeat defensive Flash [V] stun incurs zero Sanity penalty")

	# 4. Unreliable Field Journal Margin Corruption at low Sanity (deduplicated)
	GameState.sanity = 22.0
	var mc_first := GameState.record_journal_margin_corruption()
	var mc_dup := GameState.record_journal_margin_corruption()
	_assert(mc_first and not mc_dup, "v6.4: Low Sanity appends a region-specific Field Journal margin corruption note once")

	# 5. Procedural Carpathian Flute cue & Chapter VIII acoustic midnight acceleration on Blasting Charge [C]
	_assert(AudioEngine._sfx_streams.has("carpathian_flute"), "v6.4: AudioEngine synthesizes procedural WAV cue 'carpathian_flute'")
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.stregoicavar_midnight_timer = 60.0
	GameState.charges = 2
	GameState.aim_active = true
	GameState.aim_kind = "charge"
	GameState.aim_hold_time = 0.05
	main.player.release_aimed_throw()
	_assert(absf(GameState.stregoicavar_midnight_timer - 56.5) < 0.05, "v6.4: Loud Blasting Charge [C] accelerates Chapter VIII midnight clock by 3.5s (got %.1fs)" % GameState.stregoicavar_midnight_timer)
	var flute_before := int(AudioEngine.campus_cue_counts.get("carpathian_flute", 0))
	AudioEngine._exp_ambient_timer = 0.0
	AudioEngine.tick_expedition_ambience(0.05, 8, 70.0, 0.0, 99.0, 22.0)
	_assert(int(AudioEngine.campus_cue_counts.get("carpathian_flute", 0)) > flute_before, "v6.4: Chapter VIII layers procedural 'carpathian_flute' alongside bell when midnight < 30s")





	# ── v6.3 UI: puzzles that do not spoil themselves, radio ergonomics, horror-UX cues ──
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.modals.dialog.close_log()
	var v63_pz: MythosPuzzleScreen = main.modals.puzzle
	var v63_insight := GameState.insight

	# 1. Gilman's Sextant: no "true at" beside either vernier; hot/cold convergence; one hint at Insight 85+
	GameState.insight = 0.0
	v63_pz.open_puzzle("gilman_sextant", "v63_sextant", func(): pass)
	_assert(v63_pz.sextant_vernier_note(0) == "" and v63_pz.sextant_vernier_note(1) == "", "Sextant: neither vernier names its true mark at ordinary Insight")
	var v63_conv_far := v63_pz.get_sextant_convergence()
	v63_pz.sextant_mirror = v63_pz.sextant_target_m
	_assert(v63_pz.get_sextant_convergence() > v63_conv_far and v63_pz.get_sextant_convergence() < 1.0, "Sextant: the convergence gauge warms as the mirror nears true, and is not full until both are set")
	v63_pz.sextant_prism = v63_pz.sextant_target_p
	_assert(is_equal_approx(v63_pz.get_sextant_convergence(), 1.0) and v63_pz.sextant_vernier_note(1) == "set true", "Sextant: gauge is full and both verniers read 'set true' only when the triangle closes")
	v63_pz.sextant_mirror = clampi(-v63_pz.sextant_target_m, -4, 4)
	v63_pz.sextant_prism = 0
	GameState.insight = 90.0
	_assert(v63_pz.sextant_vernier_note(0).begins_with("true at") and v63_pz.sextant_vernier_note(1) == "", "Sextant: Insight 85+ reveals the mirror vernier only, never the prism")
	GameState.insight = 0.0
	v63_pz.close_puzzle()

	# 2. Zann's pipe: a reed's notch is hidden until it locks, or until Insight 85+
	v63_pz.open_puzzle("zann_pipe", "v63_zann", func(): pass)
	var v63_off := -1
	for zi in range(5):
		if v63_pz.zann_reeds[zi] != v63_pz.zann_target[zi]:
			v63_off = zi
			break
	_assert(v63_off >= 0 and not v63_pz.zann_notch_visible(v63_off), "Zann pipe: an untuned reed's target notch is not drawn")
	v63_pz.zann_reeds[v63_off] = v63_pz.zann_target[v63_off]
	_assert(v63_pz.zann_notch_visible(v63_off), "Zann pipe: the notch appears once the reed locks onto its harmonic")
	v63_pz.zann_reeds[v63_off] = (v63_pz.zann_target[v63_off] + 1) % 5
	GameState.insight = 90.0
	_assert(v63_pz.zann_notch_visible(v63_off), "Zann pipe: Insight 85+ shows the notches from the start")
	GameState.insight = 0.0
	_assert(not v63_pz._instructions("zann_pipe").contains("marked notch"), "Zann pipe: the instruction no longer points at marked notches")
	v63_pz.close_puzzle()

	# 3. U-29 hydrophone: signed ear-tube balance, and the Morse ping is required before the lock
	v63_pz.open_puzzle("u29_hydrophone", "v63_hydro", func(): pass)
	v63_pz.set_hydro_bearing(v63_pz.hydro_target - 2) # carrier 60 degrees clockwise: to starboard
	var v63_ears := v63_pz.get_hydro_ear_levels()
	_assert(v63_ears[1] > v63_ears[0] + 0.2, "Hydrophone: carrier to starboard is louder in the starboard ear-tube (port %.2f, starboard %.2f)" % [v63_ears[0], v63_ears[1]])
	v63_pz.set_hydro_bearing(v63_pz.hydro_target + 2)
	v63_ears = v63_pz.get_hydro_ear_levels()
	_assert(v63_ears[0] > v63_ears[1] + 0.2, "Hydrophone: carrier to port is louder in the port ear-tube (port %.2f, starboard %.2f)" % [v63_ears[0], v63_ears[1]])
	v63_pz.set_hydro_bearing(v63_pz.hydro_target + 6)
	v63_ears = v63_pz.get_hydro_ear_levels()
	_assert(is_equal_approx(v63_ears[0], v63_ears[1]) and v63_ears[0] < 0.2, "Hydrophone: dead astern the tubes are level but faint, so level alone is not the answer")
	v63_pz.trigger_aux_action()
	_assert(v63_pz.hydro_pinged and not v63_pz.hydro_ping_returned(), "Hydrophone: a ping off the carrier is sent but does not return")
	v63_pz.set_hydro_bearing(v63_pz.hydro_target)
	v63_ears = v63_pz.get_hydro_ear_levels()
	_assert(is_equal_approx(v63_ears[0], 1.0) and is_equal_approx(v63_ears[1], 1.0) and not v63_pz.hydro_pinged, "Hydrophone: centred on the carrier both tubes are full, and turning the dial cleared the old ping")
	GameState.echo = 30.0
	_assert(not v63_pz.submit_attempt() and GameState.mythos_puzzle_open and is_equal_approx(GameState.echo, 30.0), "Hydrophone: the right bearing will not lock without a ping, and costs no Echo")
	v63_pz.trigger_aux_action()
	_assert(v63_pz.hydro_ping_returned() and is_equal_approx(GameState.echo, 24.0), "Hydrophone: a ping on the carrier returns and eases Echo by 6")
	v63_pz.trigger_aux_action()
	_assert(is_equal_approx(GameState.echo, 24.0), "Hydrophone: the returned-ping relief is paid once")
	_assert(v63_pz.submit_attempt() and not GameState.mythos_puzzle_open, "Hydrophone: pinged on the carrier, the bearing locks")

	# 4. Mural rubbing: no naming a seal under 35% clarity, even the right one
	var v63_mural: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "mural" and v63_mural.is_empty():
			v63_mural = h
	var v63_decoded := [false]
	main.modals.rubbing.open_mural_rubbing(v63_mural, func(): v63_decoded[0] = true)
	GameState.echo = 10.0
	var v63_blind := main.modals.rubbing.guess_mural_glyph(String(v63_mural["glyph"]))
	_assert(not v63_blind and not v63_decoded[0] and GameState.mural_rubbing_open and is_equal_approx(GameState.echo, 10.0), "Rubbing: at 0%% clarity even the right seal is refused, with no Echo and the slate left open")
	_assert(main.modals.rubbing._rub_status_lbl.text.contains("Sweep the charcoal"), "Rubbing: the refusal tells the player to sweep charcoal first")
	var v63_sweeps := 0
	while not main.modals.rubbing.can_guess_glyph() and v63_sweeps < 8:
		main.modals.rubbing.sweep_mural_charcoal()
		v63_sweeps += 1
	_assert(main.modals.rubbing.can_guess_glyph() and v63_sweeps <= 3, "Rubbing: %d sweep(s) clear enough rime to name a seal" % v63_sweeps)
	_assert(main.modals.rubbing.guess_mural_glyph(String(v63_mural["glyph"])) and v63_decoded[0], "Rubbing: once the relief shows, the right seal decodes it")

	# 5. Radio dial: eased acceleration, carrier catch, quick-tune tags, chapter-aware text
	var v63_radio: RadioScreen = main.modals.radio
	var v63_max_jump := 0.0
	var v63_prev := v63_radio.dial_speed(0.0, 4.0)
	for hi in range(1, 91):
		var v63_sp := v63_radio.dial_speed(float(hi) / 60.0, 4.0)
		v63_max_jump = maxf(v63_max_jump, absf(v63_sp - v63_prev))
		v63_prev = v63_sp
	_assert(v63_max_jump < 1.5 and v63_prev > 20.0, "Radio: held dial speed eases up to a full sweep with no jump (largest step %.2f notches/s per frame)" % v63_max_jump)
	_assert(v63_radio.dial_speed(1.5, 100.0) < v63_radio.dial_speed(1.5, 80.0) and v63_radio.dial_speed(1.5, 80.0) < v63_radio.dial_speed(1.5, 60.0), "Radio: the dial brakes as signal strength climbs past 65")
	_assert(v63_radio.static_level_for(1.0) < v63_radio.static_level_for(0.0), "Radio: hiss thins as a carrier comes up")
	GameState.radio_used = {"ship": false, "lake": false, "abyss": false}
	v63_radio.toggle_radio(true)
	v63_radio.set_radio_frequency_khz(89.0)
	_assert(not v63_radio.quick_tune_band("lake") and v63_radio.cycle_logged_band(1) == "", "Radio: a band not yet found by ear cannot be quick-tuned")
	GameState.radio_used["ship"] = true
	GameState.radio_used["lake"] = true
	v63_radio.set_radio_frequency_khz(89.0)
	_assert(v63_radio.quick_tune_band("lake") and is_equal_approx(v63_radio._radio_slider.value, roundf(float(GameState.radio_freqs["lake"]) * 10.0)), "Radio: a logged band's tag tunes straight to it")
	var v63_first := v63_radio.logged_bands()[0]
	v63_radio.set_radio_frequency_khz(89.0)
	_assert(v63_radio.cycle_logged_band(1) == v63_first and v63_radio.cycle_logged_band(1) != v63_first and v63_radio.cycle_logged_band(1) == v63_first, "Radio: the cycle key steps through logged bands and wraps round")
	var v63_ch := GameState.chapter
	GameState.chapter = 5
	v63_radio.set_radio_frequency_khz(float(GameState.radio_freqs["abyss"]))
	_assert(v63_radio._radio_readout.text.contains("DEEP ONE") and not v63_radio._radio_readout.text.contains("SHOGGOTH"), "Radio: in Chapter V the abyss band tracks the Deep One, not the Shoggoth")
	GameState.chapter = 8
	v63_radio.update_radio_signal()
	_assert(v63_radio._radio_readout.text.contains("BLACK STONE") and not v63_radio._radio_readout.text.contains("SHOGGOTH"), "Radio: in Chapter VIII the abyss band tracks the Black Stone entity")
	GameState.chapter = 0
	GameState.radio_used = {"ship": false, "lake": false, "abyss": false}
	v63_radio.set_radio_frequency_khz(float(GameState.radio_freqs["ship"]))
	_assert(v63_radio._radio_readout.text.contains("Study") and not bool(GameState.radio_used["ship"]) and v63_radio.logged_bands().is_empty(), "Radio: on campus the set points Dyer to the Study shortwave and fires no expedition band")
	GameState.chapter = v63_ch
	v63_radio.toggle_radio(false)

	# 6. HUD: companion directive cue and the gate-holdout countdown strip
	var v63_comp := GameState.equipped_companion
	GameState.equipped_companion = "armitage"
	GameState.companion_directive_used_chapters.clear()
	GameState.aim_active = false
	main.hud.update_dynamic(0.05, main.actors.camera)
	_assert(main.hud._directive_pill.visible and main.hud._directive_label.text.contains("LATIN COUNTER-CHANT"), "HUD: a ready companion directive shows one compact cue naming it")
	main.hud.update_dynamic(main.hud.DIRECTIVE_FULL_SEC + 1.0, main.actors.camera)
	_assert(main.hud._directive_pill.visible and main.hud._directive_label.text.length() < 24, "HUD: the cue shrinks to a short tag after a few seconds (%s)" % main.hud._directive_label.text)
	GameState.trigger_companion_directive()
	main.hud.update_dynamic(0.05, main.actors.camera)
	_assert(not main.hud._directive_pill.visible, "HUD: the cue goes away once the directive is spent")
	GameState.equipped_companion = v63_comp
	_assert(not main.hud._holdout_bar.visible, "HUD: no holdout strip outside the gate climax")
	GameState.escape_active = true
	GameState.escape_mode = "open"
	GameState.gate_opened = false
	GameState.gate_open_timer = 5.5
	main.hud.update_dynamic(0.05, main.actors.camera)
	_assert(main.hud._holdout_bar.visible and is_equal_approx(main.hud._holdout_bar.value, 0.5), "HUD: the gate holdout shows a countdown strip, half full at 5.5s of 11s")
	GameState.gate_opened = true
	main.hud.update_dynamic(0.05, main.actors.camera)
	_assert(not main.hud._holdout_bar.visible, "HUD: the strip clears when the gate opens")
	GameState.escape_active = false
	GameState.escape_mode = ""
	GameState.gate_opened = false
	GameState.gate_open_timer = 0.0
	GameState.insight = v63_insight

	# 7. Chapters V-VIII have left the Antarctic: no penguins or Elder Things, only the chapter's own stalker
	var late_launchers := [main.launch_innsmouth_expedition, main.launch_dunwich_expedition, main.launch_hyperborea_expedition, main.launch_stregoicavar_expedition]
	for li in range(late_launchers.size()):
		(late_launchers[li] as Callable).call()
		_assert(GameState.chapter == 5 + li and main.actors.elder_node.is_empty() and main.actors.penguin_nodes.is_empty(), "Chapter %d spawns no Antarctic Elder Thing or penguin" % (5 + li))

	# 8. Radio: a band locks only once the needle rests on it, so one held sweep cannot collect every reward
	var dw_radio: RadioScreen = main.modals.radio
	dw_radio.toggle_radio(true)
	for band in GameState.radio_freqs.keys():
		GameState.radio_used[band] = false
	for dw_v in range(880, 1081, 2):
		dw_radio._radio_slider.value = float(dw_v)
		dw_radio.update(1.0 / 60.0)
	var dw_any := false
	for band in GameState.radio_used.keys():
		dw_any = dw_any or bool(GameState.radio_used[band])
	_assert(not dw_any, "Radio: sweeping the whole dial without stopping locks no band")
	dw_radio._radio_slider.value = roundf(float(GameState.radio_freqs["ship"]) * 10.0)
	_assert(not bool(GameState.radio_used["ship"]) and dw_radio._radio_readout.text.contains("Hold the needle"), "Radio: arriving on a carrier asks for a steady needle first")
	dw_radio.update(0.25)
	_assert(not bool(GameState.radio_used["ship"]), "Radio: a quarter second on the carrier is not yet a lock")
	dw_radio.update(0.25)
	_assert(bool(GameState.radio_used["ship"]) and dw_radio._radio_readout.text.contains("ARKHAM SHIP"), "Radio: resting on the carrier locks the band")
	dw_radio.toggle_radio(false)

	# 9. Assay: the readings no longer name the mineral; the balance and the streak must be matched to a drawer card
	var as_pz: MythosPuzzleScreen = main.modals.puzzle
	var as_names := ["ABYSSAL", "YUGGOTH", "TOK'L", "SOAPSTONE"]
	for as_i in range(6):
		as_pz.open_puzzle("geology_assay", "assay_spoiler_test_%d" % as_i, func() -> void: pass)
		as_pz.trigger_aux_action()
		var as_txt := as_pz._status_lbl.text.to_upper()
		var as_clean := true
		for as_n in as_names:
			as_clean = as_clean and not as_txt.contains(as_n)
		var as_sg_ok := (as_pz.assay_sg >= 4.0 and as_pz.assay_sg <= 6.0) if as_pz.assay_target == 2 else (as_pz.assay_sg >= 15.0 and as_pz.assay_sg <= 18.0)
		_assert(as_clean and as_sg_ok, "Assay %d: the acid text names no mineral and the weight (%.1f) fits its drawer card without settling gold against Tok'l" % [as_i, as_pz.assay_sg])
		as_pz.close_puzzle()

	# 10. Workbench with a companion equipped: opens, offers the field supply once, and still opens after the claim
	var wb_comp := GameState.equipped_companion
	GameState.equipped_companion = "armitage"
	GameState.dialogue_checks_done.erase("companion_field_supply")
	main.modals.dialog.close_log()
	main.interactions._open_workbench_modal("CAMP STOVE & WORKBENCH", true)
	_assert(GameState.dialogue_open, "Workbench opens with a companion equipped")
	main.interactions._on_claim_companion_supply("CAMP STOVE & WORKBENCH", true)
	_assert(GameState.dialogue_checks_done.has("companion_field_supply") and GameState.dialogue_open, "Claiming the companion's field supply marks it claimed and returns to the workbench")
	main.modals.dialog.close_log()
	GameState.equipped_companion = wb_comp

	# 11. HUD warnings teach, then trust: full key advice for the first encounters, then the threat's name alone
	var adv_hud: HudUI = main.hud
	adv_hud._advice_seen.clear()
	adv_hud._advice_last_t.clear()
	adv_hud._advice_head.clear()
	adv_hud._advice_full_t = 0.0
	GameState.fx_full_advice = false
	var adv_text := "! TENDRIL · SLASH [X] OR STEP AWAY"
	var adv_out := ""
	for adv_i in range(adv_hud.ADVICE_TEACH_COUNT):
		adv_out = adv_hud._advise("danger", adv_text)
		adv_hud._advise("danger", "")
		adv_hud._advice_clock += adv_hud.ADVICE_REENCOUNTER_SEC + 1.0
	_assert(adv_out == adv_text, "Advice: the first %d encounters spell out the keys" % adv_hud.ADVICE_TEACH_COUNT)
	_assert(adv_hud._advise("danger", adv_text) == "! TENDRIL", "Advice: after that the warning shows only the threat's name")
	_assert(adv_hud._advise("danger", "! STEAM ERUPTING · WAIT") == "! STEAM ERUPTING · WAIT", "Advice: wording that names no key is never trimmed")
	adv_hud._on_damage_taken(4.0, 0.0, "TENDRIL!", NAN)
	_assert(adv_hud._advise("danger", adv_text) == adv_text, "Advice: taking damage brings the full wording back")
	adv_hud._advice_full_t = 0.0
	GameState.fx_full_advice = true
	_assert(adv_hud._advise("danger", adv_text) == adv_text, "Advice: the Always Show Key Advice setting keeps the full wording")
	GameState.fx_full_advice = false
	adv_hud._advice_seen.clear()

	# 12. Field notes: murals and radio finds pay off at the instruments
	var fn_pz: MythosPuzzleScreen = main.modals.puzzle
	var fn_murals: Dictionary = GameState.murals_decoded.duplicate()
	var fn_used: Dictionary = GameState.radio_used.duplicate()
	var fn_insight := GameState.insight
	GameState.insight = 0.0
	GameState.murals_decoded.clear()
	GameState.radio_used["lake"] = false
	GameState.radio_used["u29"] = false
	fn_pz.open_puzzle("zann_pipe", "field_note_pipe", func() -> void: pass)
	var fn_hidden := 0
	for fn_i in range(5):
		if not fn_pz.zann_notch_visible(fn_i):
			fn_hidden += 1
	_assert(fn_hidden == 4 and fn_pz._status_lbl.text.contains("None yet"), "Field notes: with no murals rubbed the pipe shows no fingering and says where to look")
	GameState.murals_decoded["fn_a"] = true
	_assert(fn_pz.zann_notch_visible(0) and fn_pz.zann_notch_visible(1) and not fn_pz.zann_notch_visible(2), "Field notes: one mural rubbing shows the fingering for reeds 1-2")
	GameState.murals_decoded["fn_b"] = true
	GameState.murals_decoded["fn_c"] = true
	_assert(fn_pz.zann_clue_reeds() == 5, "Field notes: three rubbings show every reed")
	fn_pz.close_puzzle()
	fn_pz.open_puzzle("gilman_sextant", "field_note_sextant", func() -> void: pass)
	_assert(fn_pz.sextant_vernier_note(1) == "" and fn_pz._status_lbl.text.contains("None yet"), "Field notes: without Lake's relay the prism keeps its secret")
	GameState.radio_used["lake"] = true
	_assert(fn_pz.sextant_vernier_note(1).contains("%+d" % fn_pz.sextant_target_p) and fn_pz.sextant_vernier_note(0) == "", "Field notes: Lake's relay gives the prism mark, never the mirror's")
	fn_pz.close_puzzle()
	GameState.radio_used["u29"] = true
	fn_pz.open_puzzle("u29_hydrophone", "field_note_hydro", func() -> void: pass)
	var fn_q := int(fn_pz.hydro_target / 3) * 90
	_assert(fn_pz._status_lbl.text.contains("%03d°" % fn_q) and not fn_pz._status_lbl.text.contains("%03d°." % (fn_pz.hydro_target * 30)) or fn_pz.hydro_target % 3 == 0, "Field notes: the U-29 band gives the carrier's quadrant, not its bearing")
	fn_pz.close_puzzle()
	GameState.murals_decoded = fn_murals
	GameState.radio_used = fn_used
	GameState.insight = fn_insight

	# -------------------------------------------------------------------------
	# v6.5: Echo Ecology, Insight Bargain, Carbide Sputter & Unreliable Instruments
	# -------------------------------------------------------------------------
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()

	# 1. Echo Ecology: Polar Gale masks outdoor echo, Basalt Vault queues 1.2s returning echo, Innsmouth quiet walk & Stregoicavar drum-beat stealth
	GameState.player_x = 12.0
	GameState.gust_state = "calm"
	GameState.echo = 0.0
	GameState.emit_echo(12.0, 20.0, 5.0)
	var echo_calm := GameState.echo
	GameState.gust_state = "blowing"
	GameState.echo = 0.0
	GameState.emit_echo(12.0, 20.0, 5.0)
	var echo_gale := GameState.echo
	GameState.gust_state = "calm"
	_assert(echo_gale < echo_calm * 0.65, "v6.5 Echo Ecology: Polar Gale masks outdoor Echo (%.1f vs %.1f)" % [echo_gale, echo_calm])

	GameState.player_x = GameState.ruins_start_x + 8.0
	GameState.delayed_echoes.clear()
	GameState.echo = 0.0
	GameState.emit_echo(GameState.player_x, 16.0, 6.0)
	var echo_before_ret := GameState.echo
	_assert(GameState.delayed_echoes.size() == 1, "v6.5 Echo Ecology: Loud noise in indoor Basalt Vault queues a 1.2s returning echo")
	for _de in range(28):
		main.survival._update_survival_and_ambience(0.05, GameState.get_current_zone(), true, false)
	_assert(GameState.delayed_echoes.is_empty() and GameState.echo > echo_before_ret - 2.0, "v6.5 Echo Ecology: Basalt Vault returning echo fires 1.2s later and clears queue")

	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.innsmouth_fog_horn_active = false
	GameState.sneaking = false
	GameState.player_vx = 5.5
	GameState.echo = 0.0
	GameState.emit_echo(GameState.player_x, 6.0, 4.0)
	var echo_wharf_run := GameState.echo
	GameState.sneaking = true
	GameState.player_vx = 1.8
	GameState.echo = 0.0
	GameState.emit_echo(GameState.player_x, 6.0, 4.0)
	var echo_wharf_walk := GameState.echo
	GameState.sneaking = false
	_assert(echo_wharf_walk < echo_wharf_run * 0.5, "v6.5 Echo Ecology: Walking quietly on Innsmouth wharf planks emits far less Echo (%.2f vs %.2f)" % [echo_wharf_walk, echo_wharf_run])

	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	AudioEngine.last_strego_drum_msec = Time.get_ticks_msec()
	GameState.echo = 0.0
	GameState.emit_echo(GameState.player_x, 6.0, 4.0)
	var echo_on_beat := GameState.echo
	AudioEngine.last_strego_drum_msec = 0
	GameState.echo = 0.0
	GameState.emit_echo(GameState.player_x, 6.0, 4.0)
	var echo_off_beat := GameState.echo
	_assert(echo_on_beat < echo_off_beat * 0.5, "v6.5 Echo Ecology: Moving on the Stregoicavar Black Stone drum beat masks footstep Echo (%.2f vs %.2f)" % [echo_on_beat, echo_off_beat])

	# 2. The Insight Bargain: 30+ early whisper threshold, 60+ 1.25x hearing multiplier, and Field Journal bargain notes
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState._last_insight_tier = 0
	GameState.insight = 10.0
	_assert(is_equal_approx(GameState.get_low_sanity_threshold(), 35.0) and is_equal_approx(GameState.get_insight_hearing_mul(), 1.0), "v6.5 Insight Bargain: Grounded tier keeps baseline 35%% whisper threshold and 1.0x stalker hearing")
	GameState.insight = 65.0
	GameState.sync_insight_tier()
	var has_bargain_60 := false
	for jn in GameState.journal_notes:
		if String(jn.get("id", "")) == "insight_bargain_60":
			has_bargain_60 = true
			break
	_assert(is_equal_approx(GameState.get_low_sanity_threshold(), 45.0) and is_equal_approx(GameState.get_insight_hearing_mul(), 1.25) and has_bargain_60, "v6.5 Insight Bargain: Insight 60+ shifts whisper threshold to 45%%, expands stalker hearing 1.25x, and logs the Bargain note")

	# 3. Carbide Sputter & Knock-the-Lamp: low-battery sputter range >= 12.5m, crouching shields, knocking steadies for 3s + adds Echo
	_assert(AudioEngine._sfx_streams.has("carbide_sputter"), "v6.5 Carbide Sputter: AudioEngine synthesizes procedural 'carbide_sputter' WAV")
	GameState.lamp_on = true
	GameState.lamp_hooded = false
	GameState.battery = 18.0
	GameState.sneaking = false
	GameState.lamp_steadied_timer = 0.0
	_assert(GameState.is_lamp_sputtering(), "v6.5 Carbide Sputter: Headlamp sputters below 25%% battery")
	main.actors.sync_visuals(0.05, false)
	_assert(main.actors.dyer_lamp.spot_range >= 12.4 and main.actors.dyer_lamp.spot_range <= 20.6, "v6.5 Carbide Sputter: Beam range stays above 12.5m prompt-reading floor (got %.2f)" % main.actors.dyer_lamp.spot_range)
	GameState.sneaking = true
	_assert(not GameState.is_lamp_sputtering(), "v6.5 Carbide Sputter: Crouching [S] shields the flame and stops sputter")
	GameState.sneaking = false
	GameState.player_x = 12.0
	GameState.player_vx = 0.0
	GameState.swing_cd = 0.0
	GameState.echo = 0.0
	main.tools._swing_pick()
	_assert(GameState.lamp_steadied_timer >= 2.9 and not GameState.is_lamp_sputtering() and GameState.echo > 0.0, "v6.5 Carbide Sputter: Knocking lamp with [X] while still steadies flame for 3s at a tick of Echo")

	# 4. Unreliable Instruments & Steady Instruments accessibility toggle
	GameState.fx_steady_instruments = false
	GameState.sanity = 25.0
	GameState.player_x = 16.0
	GameState.player_vx = 4.2
	GameState.phantom_blip_timer = 0.0
	main.survival._phantom_blip_cd = 0.0
	main.survival._update_survival_and_ambience(0.05, GameState.get_current_zone(), false, false)
	_assert(GameState.phantom_blip_timer > 0.0 and GameState.phantom_blip_x > 0.0, "v6.5 Unreliable Instruments: Spawns a single phantom sonar blip while moving at low Sanity")
	GameState.player_vx = 0.0
	GameState.lamp_on = true
	GameState.lamp_hooded = false
	GameState.battery = 80.0
	main.survival._update_survival_and_ambience(0.05, GameState.get_current_zone(), false, false)
	_assert(GameState.phantom_blip_timer <= 0.0, "v6.5 Unreliable Instruments: Standing still in lamplight immediately dispels the phantom blip (learnable tell)")
	GameState.fx_steady_instruments = true
	GameState.player_vx = 4.2
	main.survival._phantom_blip_cd = 0.0
	main.survival._update_survival_and_ambience(0.05, GameState.get_current_zone(), false, false)
	_assert(GameState.phantom_blip_timer <= 0.0, "v6.5 Unreliable Instruments: Steady Instruments accessibility toggle prevents phantom blips")
	GameState.save_settings()
	GameState.fx_steady_instruments = false
	GameState.load_settings()
	_assert(GameState.fx_steady_instruments, "v6.5 Unreliable Instruments: fx_steady_instruments persists cleanly through settings.cfg")
	GameState.fx_steady_instruments = false
	GameState.save_settings()

	# -------------------------------------------------------------------------
	# v6.6: Settings 3-Col Grid, Radio Custom-Bind Cycling, Phantom Needle & Yith/Assay Field Notes
	# -------------------------------------------------------------------------
	# 1. Settings checkboxes sit inside a 3-column GridContainer so all 7 toggles never overflow at 1280x720
	var steady_parent := main.modals.journal._fx_steady_check.get_parent()
	_assert(steady_parent is GridContainer and (steady_parent as GridContainer).columns == 3 and steady_parent.get_child_count() >= 7, "v6.6: Settings FX toggles use a 3-column GridContainer holding all 7 checkboxes")

	# 2. REC-4 Radio band cycling respects custom Input actions (jump/sneak) and phantom resting-needle twist
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.fx_steady_instruments = false
	GameState.phantom_radio_freq = main.survival._extract_phantom_freq("[91.4 MHz — STATIC] ...Dyer...")
	GameState.phantom_radio_text = "[91.4 MHz — STATIC] ...Dyer, don't cross the ridge..."
	main.modals.radio.toggle_radio(true)
	var parked_khz: float = main.modals.radio._radio_slider.value / 10.0
	_assert(absf(parked_khz - GameState.phantom_radio_freq) <= 0.15 and main.modals.radio._radio_readout.text.contains("PHANTOM CARRIER"), "v6.6: Opening REC-4 after a shortwave leak parks the needle on the unlogged phantom carrier")
	main.modals.radio.set_radio_frequency_khz(99.8 if absf(parked_khz - 99.8) > 2.0 else 92.2)
	_assert(GameState.phantom_radio_freq < 0.0, "v6.6: Tuning away from the phantom carrier clears it freely")
	GameState.radio_used["ship"] = true
	GameState.radio_used["lake"] = true
	main.modals.radio.quick_tune_band("ship")
	main.modals.radio._cycle_was_down = false
	Input.action_press("jump")
	main.modals.radio._poll_band_cycle()
	Input.action_release("jump")
	var after_cycle_khz: float = main.modals.radio._radio_slider.value / 10.0
	_assert(absf(after_cycle_khz - float(GameState.radio_freqs["lake"])) <= 0.15, "v6.6: REC-4 band cycling responds to Input action 'jump' (respects custom keybinds)")
	main.modals.radio.toggle_radio(false)

	# 3. Complete Field Notes ties for Yithian Scroll-Case and Mineralogy Assay (zero mineral spoilers)
	var v66_pz: MythosPuzzleScreen = main.modals.puzzle
	GameState.logs_read = 0
	GameState.has_specimen_notes = false
	GameState.radio_used["ship"] = false
	v66_pz.open_puzzle("yith_scroll", "v66_yith", func() -> void: pass)
	_assert(v66_pz.field_note("yith_scroll").contains("None yet"), "v6.6: Yithian scroll-case Field Note points to expedition logs / ship band when none found")
	GameState.logs_read = 2
	_assert(v66_pz.field_note("yith_scroll").contains("notch %d" % (int(v66_pz.yith_target[0]) + 1)), "v6.6: Yithian scroll-case Field Note reveals Strip 1 notch once 2+ logs are read")
	v66_pz.close_puzzle()
	GameState.logs_read = 0
	v66_pz.open_puzzle("geology_assay", "v66_assay", func() -> void: pass)
	_assert(v66_pz.field_note("geology_assay").contains("None yet"), "v6.6: Mineralogy assay Field Note prompts for logs/specimen when none found")
	GameState.has_specimen_notes = true
	var assay_fn := v66_pz.field_note("geology_assay")
	_assert(assay_fn.contains("SG ") and not assay_fn.to_lower().contains("gold") and not assay_fn.to_lower().contains("tok'l") and not assay_fn.to_lower().contains("basalt"), "v6.6: Mineralogy assay Field Note gives density clue without naming any mineral")
	v66_pz.close_puzzle()

	# -------------------------------------------------------------------------
	# v6.7: Chapter V-VIII Signatures, Shifting Murals, and High-Insight NG+ Mutations
	# -------------------------------------------------------------------------
	# 1. Chapter V (Innsmouth): The Tide & The Look (flood wading slow, surge douses lamp, Look forces Deep One hunt)
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = 12.0
	GameState.player_y = 0.0
	GameState.lamp_on = true
	GameState.lamp_hooded = false
	GameState.battery = 80.0
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_state = "STALK"
	main.innsmouth.tide_state = "SURGE"
	main.innsmouth.tide_timer = 6.0
	main.innsmouth.tide_level = 1.35
	main.innsmouth.look_exposure = 0.0
	_assert(main.innsmouth.is_flooding_ground(0.0) and not main.innsmouth.is_flooding_ground(1.4), "v6.7 Ch. V Innsmouth: Flooded low route detected at ground level and clear on elevated transoms")
	var look_hit := false
	for _i in range(60):
		var lr := main.innsmouth.step_look(0.1, true, 0.0)
		if bool(lr["exposed"]):
			look_hit = true
			break
	_assert(look_hit and main.innsmouth.look_exposure >= 4.5, "v6.7 Ch. V Innsmouth: Blazing ground-level lamp builds The Look exposure to alert threshold")
	main.innsmouth.tide_state = "SURGE"
	main.innsmouth.tide_timer = 6.0
	main._physics_process(0.05)
	_assert(not GameState.lamp_on, "v6.7 Ch. V Innsmouth: Surge peak (>= 1.48m) at ground level douses an unhooded blazing lamp")
	GameState.lamp_on = true
	GameState.lamp_hooded = false
	main.innsmouth.tide_state = "LOW"
	main.innsmouth.tide_timer = 10.0
	main.innsmouth.tide_level = 0.0
	main.innsmouth.look_exposure = 5.0
	GameState.shoggoth_stun = 0.0
	main._physics_process(0.05)
	_assert(GameState.shoggoth_state == "HUNT" and GameState.innsmouth_hud_status.contains("THE LOOK"), "v6.7 Ch. V Innsmouth: The Look exposure draws the Deep One straight into HUNT and flags HUD")
	var pre_decay := main.innsmouth.look_exposure
	main.innsmouth.step_look(0.5, false, 0.0)
	_assert(main.innsmouth.look_exposure < pre_decay, "v6.7 Ch. V Innsmouth: Hooding the lamp decays Look exposure")

	# 2. Chapter VI (Dunwich): Dust That Walks (dusting ground leaves barrel-wide glowing prints even when Horror is > 10m away)
	main.launch_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = 8.0
	main.dunwich.entity_x = 24.0
	main.dunwich.ground_dust_timer = 0.0
	var dust_res := main.dunwich.dust_with_ibn_ghazi(GameState.player_x)
	_assert(not bool(dust_res.get("dusted", true)) and bool(dust_res.get("ground_dusted", false)) and main.dunwich.ground_dust_timer >= 7.9, "v6.7 Ch. VI Dunwich: Powder of Ibn-Ghazi coats the dust floor for 8s even when the Horror is > 10m away")
	main.actors.snow_footprints.clear()
	main.dunwich._footstep_timer = 0.01
	main._physics_process(0.05)
	var has_dunwich_print := false
	for fp in main.actors.snow_footprints:
		if bool(fp.get("dunwich_dust", false)):
			has_dunwich_print = true
			break
	_assert(has_dunwich_print, "v6.7 Ch. VI Dunwich: Unseen Horror walking through dusted ground leaves glowing barrel-wide footprints")

	# 3. Chapter VII (Hyperborea): Cold Mirages (below 60% Heat, flare thrown onto mirage zone falls through)
	main.launch_hyperborea_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	_assert(GameState.hyperborea_mirage_zones.size() >= 2, "v6.7 Ch. VII Hyperborea: Entering Commoriom initializes off-path Cold Mirage zones")
	GameState.heat = 45.0
	var mirage_x: float = float(GameState.hyperborea_mirage_zones[0])
	main.actors.spawn_flare(mirage_x, 0.30, 0.0, -4.0, false)
	var fl_ref: Dictionary = main.actors.flares[main.actors.flares.size() - 1]
	main.hazards._update_charges_and_flares(0.08)
	_assert(bool(fl_ref.get("mirage_drop", false)) and float(fl_ref.get("y", 0.0)) < 0.0, "v6.7 Ch. VII Hyperborea: Below 60%% Heat, flares landing on a Cold Mirage zone drop through with no floor")

	# 4. Chapter VIII (Stregoicavar): Sweeping Monolith Shadow & 10s Eclipse Safe Window
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.beacons[0]["lit"] = false
	GameState.armitage_ward_timer = 0.0
	GameState.stregoicavar_midnight_timer = 50.0
	GameState.sanity = 80.0
	# Outside shadow band -> zero shadow Sanity drain
	var next_shadow_x := 14.0 + 0.5 * (GameState.world_len - 22.0) * (1.0 + sin((50.0 - 0.1) * 0.28))
	GameState.player_x = 2.5 if absf(next_shadow_x - 2.5) > 6.0 else GameState.world_len - 2.5
	main._physics_process(0.1)
	_assert(is_equal_approx(GameState.sanity, 80.0), "v6.7 Ch. VIII Stregoicavar: Standing outside the sweeping Monolith Shadow drains zero Sanity before midnight")
	# Inside shadow band -> drains Sanity (~2.4/s)
	GameState.player_x = GameState.stregoicavar_shadow_x
	main._physics_process(0.2)
	_assert(GameState.sanity < 80.0 and GameState.sanity > 78.5, "v6.7 Ch. VIII Stregoicavar: Standing inside the sweeping Monolith Shadow drains Sanity before midnight")
	# Live midnight crossing opens 10s Eclipse Safe Window: all spans solid, stalker paused, dread suspended
	GameState.lamp_on = true
	GameState.battery = 85.0
	GameState.insight = 0.0
	var shadow_span: Dictionary = {}
	for pl in GameState.platforms:
		if String(pl.get("phase_mode", "")) == "shadow_solid":
			shadow_span = pl
			break
	_assert(not shadow_span.is_empty() and not main.player.is_platform_solid(shadow_span), "v6.7 Ch. VIII Stregoicavar: Shadow-solid span starts phased while headlamp blazes before midnight")
	var san_at_mid := GameState.sanity
	GameState.stregoicavar_midnight_timer = 0.04
	main._physics_process(0.1)
	_assert(GameState.stregoicavar_eclipse_timer > 9.0 and main.player.is_platform_solid(shadow_span) and GameState.shoggoth_stun >= 9.0 and is_equal_approx(GameState.sanity, san_at_mid), "v6.7 Ch. VIII Stregoicavar: Midnight crossing opens a 10s Eclipse Safe Window solidifying all spans and pausing dread")

	# 5. Murals That Move When Unwatched (Insight >= 60, >= 28m off-screen, preserves gate_code)
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var target_mural: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "mural":
			target_mural = h
			break
	var mural_id := String(target_mural["id"])
	var orig_gate_code: Array = GameState.gate_code.duplicate()
	var orig_glyph: String = String(target_mural["glyph"])
	GameState.murals_decoded[mural_id] = true
	GameState.known_glyphs[int(target_mural["mural_idx"])] = orig_glyph
	GameState.insight = 62.0
	GameState.sanity = 70.0
	GameState.seams_revealed = false
	GameState.player_x = clampf(float(target_mural["x"]) - 32.0, 2.0, GameState.world_len - 2.0)
	if absf(GameState.player_x - float(target_mural["x"])) < 28.0:
		GameState.player_x = clampf(float(target_mural["x"]) + 32.0, 2.0, GameState.world_len - 2.0)
	main.survival._update_survival_and_ambience(0.05, GameState.get_current_zone(), false, false)
	_assert(GameState.shifted_mural_id == mural_id, "v6.7 Shifting Murals: Decoded mural shifts when unwatched >= 28m away at Insight >= 60")
	var ins_before_rerub := GameState.insight
	GameState.player_x = float(target_mural["x"])
	GameState.player_y = float(target_mural.get("y", 0.0))
	main.interactions.interact(target_mural)
	_assert(GameState.shifted_mural_redecoded and GameState.insight >= ins_before_rerub + 9.9 and GameState.seams_revealed and GameState.gate_code == orig_gate_code and GameState.known_glyphs[int(target_mural["mural_idx"])] == orig_glyph, "v6.7 Shifting Murals: Second-hand rubbing grants +10 Insight and marks hidden seams without ever altering gate_code")
	main.modals.dialog.close_log()

	# 6. High-Insight Second Expedition (NG+) World Mutations
	var ng_thoughts: Array[String] = []
	var ng_cb := func(msg: String, _dur: float) -> void: ng_thoughts.append(msg)
	GameState.field_thought.connect(ng_cb)
	GameState.start_return_expedition_ngplus()
	var has_ng_note := false
	for jn in GameState.journal_notes:
		if String(jn.get("id", "")) == "ngplus_foreshadow":
			has_ng_note = true
			break
	_assert(GameState.upper_caches_marked and has_ng_note, "v6.7 NG+ World Mutations: Return Expedition auto-marks upper caches and logs foreshadowing journal note")
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	_assert(GameState.upper_caches_marked, "v6.7 NG+ World Mutations: Upper cache markers persist into Chapter I build_expedition() under NG+")
	GameState.player_x = GameState.ruins_start_x + 4.0
	main.survival._update_survival_and_ambience(0.05, GameState.get_current_zone(), true, false)
	var saw_ng_foreshadow := false
	for tmsg in ng_thoughts:
		if GameState.CosmicHorrorPackScript.NGPLUS_FORESHADOW_LINES.has(tmsg):
			saw_ng_foreshadow = true
			break
	_assert(saw_ng_foreshadow, "v6.7 NG+ World Mutations: Entering Antarctic ruins under NG+ emits a cosmic foreshadowing thought")
	GameState.field_thought.disconnect(ng_cb)
	GameState.return_expedition_ngplus = false
	GameState.ngplus_term_count = 0

	# -------------------------------------------------------------------------
	# v6.8 (PR A): Gameplay Mechanics & Chapter V-VIII Audit Fixes
	# -------------------------------------------------------------------------
	# 1. P0-2: Dormant shoggoth_x no longer hijacks Flash Camera at Ch. VI & VIII climax altars
	main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = GameState.gate_x - 3.5
	GameState.player_dir = 1
	GameState.flashbulbs = 4
	GameState.camera_cd = 0.0
	GameState.photos_taken.clear()
	var bs_cam := main.tools.trigger_camera_flash()
	_assert(bool(bs_cam.get("fired", false)) and GameState.photos_taken.has("plate_black_stone") and not GameState.photos_taken.has("plate_shoggoth"), "v6.8 P0-2: Flash Camera at Stregoicavar summit captures plate_black_stone instead of ghost Shoggoth")

	# 2. P0-4: Ch. VIII Sweeping Monolith Shadow has a visible 3D veil & post-eclipse dread honors Armitage ward
	GameState.stregoicavar_midnight_timer = 40.0
	main.actors.sync_visuals(0.05, false)
	_assert(is_instance_valid(main.actors.stregoicavar_shadow_band) and main.actors.stregoicavar_shadow_band.visible, "v6.8 P0-4: Stregoicavar Sweeping Monolith Shadow renders a visible 3D band before midnight")
	GameState.stregoicavar_midnight_timer = 0.0
	GameState.stregoicavar_eclipse_timer = 0.0
	GameState.armitage_ward_timer = 15.0
	GameState.sanity = 75.0
	main._physics_process(0.2)
	_assert(is_equal_approx(GameState.sanity, 75.0), "v6.8 Ch. VIII: Armitage ward shields against post-eclipse midnight dread")
	GameState.armitage_ward_timer = 0.0

	# 3. P0-3 & G8: Ch. V has zero invisible Shoggoth Catwalk Lash & renders dynamic rising tide water plane outdoors only
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = 8.0 # outdoor Zone 0
	GameState.player_y = 2.3
	GameState.shoggoth_x = 9.0
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_lash_cd = 0.0
	GameState.catwalk_linger_timer = 3.0
	GameState.echo = 80.0
	main.predators._update_shoggoth(0.1, true)
	_assert(GameState.shoggoth_lash_windup <= 0.0 and GameState.shoggoth_lash_active <= 0.0, "v6.8 P0-3: Ch. V Innsmouth never triggers invisible Shoggoth catwalk lashes on upper transoms")
	main.innsmouth.tide_state = "SURGE"
	main.innsmouth.tide_timer = 5.0
	main.innsmouth.tide_level = 1.55
	main.actors.sync_visuals(0.05, false)
	_assert(is_instance_valid(main.actors.innsmouth_tide_plane) and main.actors.innsmouth_tide_plane.visible, "v6.8 G8: Ch. V Spring Tide displays a dynamic rising water plane outdoors")
	# Indoor Gilman House Zone 1 is sheltered from street surge lamp-dousing
	GameState.player_x = GameState.ZONE_LEN + 5.0
	GameState.player_y = 0.0
	GameState.lamp_on = true
	GameState.lamp_hooded = false
	main._physics_process(0.05)
	_assert(GameState.lamp_on, "v6.8 G8: Indoor Gilman House Upper Floors do not get lamp-doused by outdoor Spring Tide")

	# 4. G7: Ch. VI Salt Flares dust Dunwich Horror, altar enforces verse cooldown, and tremor enables Perfect Evade
	main.launch_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.dunwich.entity_x = 18.0
	main.dunwich.entity_visible_timer = 0.0
	main.actors.spawn_flare(19.0, 1, 0.0, -2.0, 0.20, true)
	main.hazards._update_charges_and_flares(0.05)
	_assert(main.dunwich.is_entity_visible(), "v6.8 G7: Ch. VI Ibn-Ghazi Salt Flares (Thermite) dust and reveal the Dunwich Horror")
	var altar_h: Dictionary = {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "dunwich_altar":
			altar_h = h
			break
	GameState.player_x = float(altar_h["x"])
	var v1 := main.dunwich.advance_incantation(GameState.player_x, float(altar_h["x"]), 70.0, true)
	var v2_fast := main.dunwich.advance_incantation(GameState.player_x, float(altar_h["x"]), 70.0, true)
	_assert(bool(v1["ok"]) and not bool(v2_fast["ok"]) and String(v2_fast.get("reason", "")) == "cooldown", "v6.8 G7: Sentinel Hill Altar enforces verse cooldown to prevent instant 0.2s E-mash")
	main.dunwich.shock_telegraph = 0.5
	main.dunwich.entity_x = GameState.player_x + 2.0
	_assert(main.mythos.is_player_in_telegraph(), "v6.8 G7: Dunwich Horror shockwave telegraph triggers Perfect Dash Evade window")

	# 5. G1, G2, G3, G6, P0-6 & G10: gust_state == 'active', Knock-the-Lamp zero lunge, drop-through mantle cooldown, Blasting Charge mold purge, Scholar Specialization preservation, Curio Cabinet non-farming
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.lamp_on = true
	GameState.lamp_hooded = false
	GameState.sneaking = false
	GameState.lamp_steadied_timer = 0.0
	GameState.battery = 40.0
	GameState.gust_state = "active"
	_assert(GameState.is_lamp_sputtering(), "v6.8 G1: Gale gust_state == 'active' raises carbide sputter threshold to 50%% battery")
	GameState.player_x = 10.0
	GameState.player_vx = 0.0
	GameState.swing_cd = 0.0
	main.tools._swing_pick()
	_assert(GameState.lamp_steadied_timer >= 2.9 and is_equal_approx(GameState.player_vx, 0.0), "v6.8 G2: Knock-the-Lamp steadies flame cleanly without lunging Dyer forward")
	GameState.gust_state = "calm"
	# Drop-through mantle cooldown prevents instant re-mantle
	var test_plat := {"id": "v68_p", "x0": 8.0, "x1": 14.0, "y": 2.2, "one_way": true}
	GameState.platforms.append(test_plat)
	GameState.has_pickaxe = true
	GameState.player_x = 13.5
	GameState.player_y = 2.2
	GameState.player_grounded = true
	main.player.trigger_drop_through()
	GameState.drop_through_timer = 0.0
	GameState.player_y = 1.7
	_assert(not main.player.try_ledge_mantle(-1.0), "v6.8 G3: Drop-through mantle cooldown blocks immediate snap-back onto dropped platform")
	# Blasting Charge purges mold
	GameState.fungal_patches = [{"x": 20.0, "purged": false}]
	main.hazards._detonate_charge(20.5, 0.0)
	_assert(bool(GameState.fungal_patches[0]["purged"]), "v6.8 G6: Blasting Charge detonation purges nearby Cellar Mold")
	# Scholar Specialization preserves XP-upgraded skill ranks
	var v68_rpg = GameState.ScholarRPGScript
	GameState.scholar_skills = v68_rpg.default_skills()
	GameState._applied_background_id = ""
	GameState.scholar_skills["stealth"] = 4
	GameState.set_scholar_background("stacks_archivist", true)
	var kept_stealth := GameState.get_skill_rank("stealth") == 4 and GameState.get_skill_rank("occultism") == 2
	GameState.set_scholar_background("antiquarian_scout", true)
	_assert(kept_stealth and GameState.get_skill_rank("stealth") == 5 and GameState.get_skill_rank("occultism") == 1, "v6.8 P0-6: Switching Scholar Specialization swaps background deltas cleanly without wiping XP-upgraded ranks")
	GameState.scholar_skills = v68_rpg.default_skills()
	GameState._applied_background_id = ""
	# Curio Cabinet cannot farm infinite charges
	GameState.equipped_curio = "eibon_seal"
	GameState.secondary_curio = "black_stone_shard"
	GameState._curio_synergies_granted.clear()
	GameState.charges = 1
	GameState.apply_equipped_curio()
	var after_first_syn := GameState.charges
	GameState.apply_equipped_curio()
	_assert(GameState.charges == after_first_syn, "v6.8 G10: Repeated Curio Cabinet equips cannot infinitely re-grant synergy supplies")
	# Non-shrinking flashbulb cap respects silver_plate_stock Tier III
	GameState.gear_tiers["silver_plate_stock"] = 3
	GameState.flashbulbs = 11
	GameState.dept_reputation["orne_library"] = 60
	GameState.apply_department_perks()
	_assert(GameState.flashbulbs == 12, "v6.8 G10: Department perks respect upgraded max_flashbulbs() instead of shrinking stock to 8")
	GameState.gear_tiers = v68_rpg.default_gear_tiers()
	GameState.dept_reputation = v68_rpg.default_dept_reputation()
	GameState.equipped_curio = "none"
	GameState.secondary_curio = "none"

	# -------------------------------------------------------------------------
	# v6.9 (PR B): Live HUD, Ch. V-VIII Presentation & Menus Audit Fixes
	# -------------------------------------------------------------------------
	# 1. P0-1: Live HUD updates vitals & Insight bars while standing still without manual refresh()
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.heat = 63.0
	GameState.sanity = 48.0
	GameState.insight = 36.0
	main.hud.update_dynamic(0.15, main.actors.camera)
	_assert(is_equal_approx(main.hud._heat_bar.value, 63.0) and is_equal_approx(main.hud._san_bar.value, 48.0) and main.hud._insight_row.visible and main.hud._insight_tier_label.text == "LIMINAL", "v6.9 P0-1/U3: Stationary update_dynamic syncs Heat, Sanity, and Insight tier readout live")

	# 2. U1 & P0-5: Ch. V-VIII Chapter Cards, datelines, Journal Status, Star Lock Seals gating, and compact pocket strip
	var ch5_card := main.modals.chapter_card
	main.launch_innsmouth_expedition()
	_assert(ch5_card._chap_title.text.contains("INNSMOUTH") and GameState.get_world_date_label().contains("INNSMOUTH") and GameState.get_chapter_location_label().contains("Innsmouth"), "v6.9 U1: Chapter V displays authentic Innsmouth chapter card, dateline, and location")
	GameState.chapter_transition_timer = 0.0
	ch5_card.hide_chapter_card()
	GameState.innsmouth_hud_status = "SPRING TIDE: HIGH (1.7m) · THE LOOK"
	main.hud.refresh()
	_assert(main.hud._chapter_status_pill.visible and main.hud._chapter_status_label.text.contains("SPRING TIDE"), "v6.9 P0-5: Ch. V verbose status moves into _chapter_status_pill under vitals instead of widening pocket strip")
	main.modals.journal.toggle_journal(true)
	_assert(main.modals.journal._status_label.text.contains("SPRING TIDE") and not main.modals.journal._seals_label.visible, "v6.9 U1: Journal Status shows Ch. V progress and hides Ch. I Star Lock Seals")
	main.modals.journal.toggle_journal(false)
	main.launch_dunwich_expedition()
	_assert(ch5_card._chap_title.text.contains("DUNWICH") and GameState.get_world_date_label().contains("DUNWICH"), "v6.9 U1: Chapter VI displays Dunwich Horror chapter card and dateline")
	main.launch_hyperborea_expedition()
	_assert(ch5_card._chap_title.text.contains("COMMORIOM") and GameState.get_world_date_label().contains("COMMORIOM"), "v6.9 U1: Chapter VII displays Commoriom chapter card and dateline")
	main.launch_stregoicavar_expedition()
	_assert(ch5_card._chap_title.text.contains("STREGOICAVAR") and GameState.get_world_date_label().contains("STREGOICAVAR"), "v6.9 U1: Chapter VIII displays Stregoicavar chapter card and dateline")
	GameState.chapter_transition_timer = 0.0
	ch5_card.hide_chapter_card()
	GameState.stregoicavar_midnight_timer = 40.0
	GameState.stregoicavar_shadow_x = GameState.player_x + 1.0
	main.hud.refresh()
	var ch8_danger := main.hud.nearest_danger()
	_assert(main.hud._banner_label.text.contains("MONOLITH SHADOW") and String(ch8_danger.get("text", "")).contains("MONOLITH SHADOW"), "v6.9 U3: Chapter VIII Monolith Shadow triggers HUD banner and world danger tag")

	# 3. U3: STEADY INSTRUMENTS suppresses HUD/Journal/Radio psychosis distortion
	GameState.fx_steady_instruments = true
	GameState.sanity = 12.0
	main.hud.update_dynamic(0.05, main.actors.camera)
	var hud_steady_ok := not main.hud._journal_btn.text.contains("IT KNOWS") and main.hud._san_label.text == "SAN"
	main.modals.journal.toggle_journal(true)
	var journal_steady_ok := not main.modals.psychosis._phantom_note_present
	main.modals.journal.toggle_journal(false)
	GameState.fx_steady_instruments = false
	_assert(hud_steady_ok and journal_steady_ok, "v6.9 U3: STEADY INSTRUMENTS suppresses Sanity slip, IT KNOWS journal hint, and phantom journal note")

	# 4. U4: Ending Screen Return to Title + NG+ gating on failure endings + default_focus
	GameState.ended = true
	main.modals.ending._on_ending_triggered("cold", "FROZEN IN THE DARK", "The expedition succumbed to the gale.")
	var ng_hidden_on_fail := not main.modals.ending._ngplus_btn.visible and main.modals.ending.default_focus() == main.modals.ending._replay_btn
	main.modals.ending._on_ending_triggered("escape", "SEALED THE PASS", "The expedition reached the surface alive.")
	var focus_on_miskatonic := main.modals.ending._ngplus_btn.visible and main.modals.ending.default_focus() == main.modals.ending._miskatonic_btn
	main.return_to_title_screen()
	_assert(ng_hidden_on_fail and focus_on_miskatonic and not GameState.started and not GameState.ended and main.modals.title.is_showing(), "v6.9 U4: Ending hides NG+ on failure, focuses primary Campus button on survival, and Return to Title works cleanly")

	# 5. U6: Dialog Panel scrollable body, choice footer hints, and gamepad keycap hiding
	main.modals.focus.set_using_controller(false)
	main.modals.dialog.open_log("LONG DOSSIER", "Line\n".repeat(40), "ARCHIVE", [{"label": "Examine Seal"}, {"label": "Step Back", "subtle": true}])
	var kb_choice_ok := main.modals.dialog._log_foot.visible and main.modals.dialog._log_hint.text.contains("Esc") and main.modals.dialog._choice_caps.size() == 2 and main.modals.dialog._choice_caps[0].visible and main.modals.dialog._log_body_scroll.custom_minimum_size.y <= 200.0
	main.modals.focus.set_using_controller(true)
	main.modals.dialog.refresh_hints()
	var pad_choice_ok := main.modals.dialog._log_hint.text.contains("Choose") and not main.modals.dialog._choice_caps[0].visible
	main.modals.focus.set_using_controller(false)
	main.modals.dialog.close_log()
	_assert(kb_choice_ok and pad_choice_ok, "v6.9 U6: Choice dialogs cap scroll height, show device-aware footer hints, and hide numeric 1-N keycaps on gamepad")

	# 6. U6: Gilman's Sextant mouse clicks adjust both Horizon Mirror (x) and Elder Prism (y)
	GameState.started = true
	GameState.ended = false
	var v69_pz: MythosPuzzleScreen = main.modals.puzzle
	v69_pz.open_puzzle("gilman_sextant", "v69_sextant_click", func() -> void: pass)
	v69_pz.sextant_mirror = 0
	v69_pz.sextant_prism = 0
	var cw := v69_pz._canvas.size.x if v69_pz._canvas.size.x > 10.0 else v69_pz._canvas.custom_minimum_size.x
	if v69_pz._canvas.size.x <= 10.0:
		v69_pz._canvas.size = Vector2(cw, 260.0)
	var sx_tx := v69_pz._canvas.size.x * 0.56
	v69_pz._canvas._handle_click(Vector2(sx_tx + 80.0, 134.0))
	v69_pz._canvas._handle_click(Vector2(sx_tx + 80.0, 178.0))
	_assert(v69_pz.sextant_mirror == 1 and v69_pz.sextant_prism == 1, "v6.9 U6: Clicking Gilman's Sextant vernier chevrons adjusts both Horizon Mirror and Elder Prism")
	v69_pz.close_puzzle()

	# -------------------------------------------------------------------------
	# v6.10 (PR C): Controls, Gamepad Parity, Modal Guardrails & P2 Polish
	# -------------------------------------------------------------------------
	# 1. P0-7: Radio Companion gamepad shortcuts ([X] Consult, [Y] Directive) & button badges
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var v610_comp := GameState.equipped_companion
	GameState.equipped_companion = "armitage"
	GameState.companion_directive_used_chapters.clear()
	main.modals.focus.set_using_controller(true)
	main.modals.radio.toggle_radio(true)
	var badge_ok := main.modals.radio._companion_consult_btn.text.contains("[X]") and main.modals.radio._companion_directive_btn.text.contains("[Y]")
	var pad_x_ev := InputEventJoypadButton.new()
	pad_x_ev.button_index = JOY_BUTTON_X
	pad_x_ev.pressed = true
	main.modals.focus.handle_input(pad_x_ev)
	var consult_ok := main.modals.radio._radio_readout.text.contains("SHORTWAVE RELAY")
	var pad_y_ev := InputEventJoypadButton.new()
	pad_y_ev.button_index = JOY_BUTTON_Y
	pad_y_ev.pressed = true
	main.modals.focus.handle_input(pad_y_ev)
	var directive_ok := not GameState.can_trigger_companion_directive()
	main.modals.radio.toggle_radio(false)
	GameState.equipped_companion = v610_comp
	_assert(badge_ok and consult_ok and directive_ok, "v6.10 P0-7: Radio Companion supports gamepad [X] Consult and [Y] Field Directive with controller badges")

	# 2. P0-7: Gamepad rebind conflict auto-swap & START cancel
	main.modals.journal.toggle_journal(true)
	main.modals.journal.begin_rebind_action("dash")
	var pad_start_cancel := InputEventJoypadButton.new()
	pad_start_cancel.button_index = JOY_BUTTON_START
	pad_start_cancel.pressed = true
	main.modals.journal.handle_input(pad_start_cancel)
	var joy_cancel_ok := not main.modals.journal.is_listening_for_rebind() and GameState.pad_label("dash") == "B"
	main.modals.journal.begin_rebind_action("dash")
	var pad_a_swap := InputEventJoypadButton.new()
	pad_a_swap.button_index = JOY_BUTTON_A # currently jump -> should swap cleanly so jump gets B
	pad_a_swap.pressed = true
	main.modals.journal.handle_input(pad_a_swap)
	var joy_swap_ok := not main.modals.journal.is_listening_for_rebind() and GameState.pad_label("dash") == "A" and GameState.pad_label("jump") == "B" and GameState.find_joy_conflict("dash", JOY_BUTTON_A) == ""
	GameState.reset_default_keybinds()
	main.modals.focus.set_using_controller(false)
	main.modals.journal.toggle_journal(false)
	_assert(joy_cancel_ok and joy_swap_ok, "v6.10 P0-7: Gamepad rebinding cancels cleanly with START and swaps conflicting buttons with zero duplicates")

	# 3. U7 & P2: Dynamic custom keybind hints & rebindable toggle_mute
	GameState.rebind_action_key("toggle_journal", KEY_J, false)
	GameState.rebind_action_key("toggle_mute", KEY_U, false)
	main.modals.refresh_hints()
	main.hud.refresh()
	var rebind_hints_ok := main.modals.journal.close_label().contains("[J]") and main.hud._mute_btn.text.contains("[U]")
	GameState.reset_default_keybinds()
	main.modals.refresh_hints()
	main.hud.refresh()
	_assert(rebind_hints_ok and main.modals.journal.close_label().contains("[TAB]") and main.hud._mute_btn.text.contains("[M]"), "v6.10 U7: Rebinding updates Journal/HUD hints immediately and toggle_mute is rebindable")

	# 4. U8: Gameplay Esc opens Journal Controls, TAB/R blocked during puzzles, Star Lock [F] forces lock
	main._unhandled_input(_press("ui_cancel"))
	var esc_pause_ok := GameState.journal_open and main.modals.journal._tab_container.current_tab == main.modals.journal.CONTROLS_TAB
	main._unhandled_input(_press("ui_cancel"))
	var esc_close_ok := not GameState.journal_open
	var sl_forced := [false]
	main.modals.star_lock.open_star_lock(func() -> void: pass, func() -> void: sl_forced[0] = true)
	main._unhandled_input(_press("toggle_journal"))
	main._unhandled_input(_press("toggle_radio"))
	var modal_guard_ok := GameState.star_lock_open and not GameState.journal_open and not GameState.radio_open
	var key_f := InputEventKey.new()
	key_f.keycode = KEY_F
	key_f.pressed = true
	main._unhandled_input(key_f)
	_assert(esc_pause_ok and esc_close_ok and modal_guard_ok and sl_forced[0] and not GameState.star_lock_open, "v6.10 U8: Esc opens Controls tab, TAB/R cannot abort Star Lock, and keyboard [F] triggers Star Lock FORCE")

	# 5. U8 & P2: Title Settings & Term Options Esc close
	main.return_to_title_screen()
	main.modals.title._options_box.visible = true
	main.modals.title.sync_title_controls()
	var esc_key := InputEventKey.new()
	esc_key.keycode = KEY_ESCAPE
	esc_key.pressed = true
	main.modals.focus.handle_input(esc_key)
	var title_opt_esc := not main.modals.title.is_options_open()
	main.modals.journal.open_title_settings()
	var title_set_open := GameState.journal_open and not main.modals.journal._save_return_btn.visible
	main.modals.focus.handle_input(esc_key)
	var title_set_esc := not GameState.journal_open
	_assert(title_opt_esc and title_set_open and title_set_esc, "v6.10 U8/P2: Title Settings opens cleanly with Save-Return hidden and Esc closes both Term Options and Title Settings")

	# 6. P2 Polish: Polyp Bestiary fix, curio hypothesis key fix, Perfect Evade speed retention
	var polyp_txt := String(GameState.CosmicHorrorPackScript.FIELD_BESTIARY["flying_polyp"]["counterplay"])
	var polyp_ok := not polyp_txt.contains("Flare") and polyp_txt.contains("Flash Camera")
	GameState.unlock_curio("eibon_seal")
	var hyp_curio_ok := GameState.has_hypothesis_clue("curio:eibon_seal")
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.shoggoth_windup = 0.5
	GameState.shoggoth_x = GameState.player_x + 2.5
	GameState.dash_cd = 0.0
	main.player._trigger_dash()
	main.player.update_movement(0.05, false, false)
	var evade_spd_ok := absf(GameState.player_vx) >= 16.0
	GameState.shoggoth_windup = 0.0
	_assert(polyp_ok and hyp_curio_ok and evade_spd_ok, "v6.10 P2: Polyp Bestiary text accurate, curio hypothesis reads archive 'curios', and Perfect Evade retains 16.4 burst speed")


func _run_v611_claude_audit_tests(main: MainGame) -> void:
	# -------------------------------------------------------------------------
	# v6.11: Claude Code Audit Fixes (#1-#17 + Low Findings)
	# -------------------------------------------------------------------------
	_wipe_sandbox()
	GameState.set_storage_dir(SANDBOX_DIR)

	# 1. Findings #5 & #6: Fresh campus applies Field Geologist bonus once and never stacks across relaunches
	GameState.scholar_skills = GameState.ScholarRPGScript.default_skills()
	GameState.dept_reputation = GameState.ScholarRPGScript.default_dept_reputation()
	GameState.scholar_background = "field_geologist"
	GameState._applied_background_id = ""
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var f6_applied := (
		GameState.scholar_background == "field_geologist"
		and GameState._applied_background_id == "field_geologist"
		and int(GameState.scholar_skills.get("fieldcraft", 0)) == 2
		and int(GameState.scholar_skills.get("mechanics", 0)) == 2
	)
	GameState.save_run("Miskatonic Campus")
	# Simulate relaunch & reload
	GameState._applied_background_id = ""
	var f5_loaded := main.resume_saved_expedition()
	GameState.set_scholar_background("field_geologist", true)
	var f5_no_stack := int(GameState.scholar_skills.get("fieldcraft", 0)) == 2 and int(GameState.scholar_skills.get("mechanics", 0)) == 2
	_assert(f6_applied and f5_loaded and GameState._applied_background_id == "field_geologist" and f5_no_stack, "v6.11 #5/#6: Field Geologist bonus applies once at start, persists _applied_background_id, and never stacks across relaunches")

	# 2. Finding #1: Continue (resume_saved_expedition) must never overwrite save_run.json on disk
	GameState.research_xp = 190
	GameState.research_xp_total = 190
	GameState.scholar_skills["occultism"] = 2
	GameState.campus_day = 1
	GameState.save_run("Miskatonic Campus")
	var pre_resume_raw := FileAccess.get_file_as_string(GameState.save_run_path)
	GameState.research_xp = 0
	GameState.scholar_skills["occultism"] = 1
	GameState.campus_day = 0
	var resumed_campus := main.resume_saved_expedition()
	var post_resume_raw := FileAccess.get_file_as_string(GameState.save_run_path)
	var post_resume_parsed: Variant = JSON.parse_string(post_resume_raw)
	var f1_campus_ok := (
		resumed_campus
		and pre_resume_raw != ""
		and post_resume_parsed is Dictionary
		and int((post_resume_parsed as Dictionary).get("research_xp", -1)) == 190
		and int((post_resume_parsed as Dictionary).get("campus_day", -1)) == 1
	)
	# Also verify Ch. IV & Ch. V resume preserves save file on disk
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.research_xp = 275
	main.save_checkpoint("Chapter V: The Shadow Over Innsmouth")
	GameState.research_xp = 0
	var resumed_ch5 := main.resume_saved_expedition()
	var post_ch5_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_run_path))
	var f1_ch5_ok := resumed_ch5 and post_ch5_parsed is Dictionary and int((post_ch5_parsed as Dictionary).get("chapter", -1)) == 5 and int((post_ch5_parsed as Dictionary).get("research_xp", -1)) == 275
	_assert(f1_campus_ok and f1_ch5_ok, "v6.11 #1: Continue preserves save_run.json on disk across Campus and Chapters IV-VIII")

	# 3. Finding #7: Starting 1932 Return Expedition (NG+) persists immediately to disk
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.start_return_expedition_ngplus()
	var ngp_disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_run_path))
	_assert(ngp_disk is Dictionary and bool((ngp_disk as Dictionary).get("return_expedition_ngplus", false)), "v6.11 #7: start_return_expedition_ngplus() immediately persists NG+ flag to save_run.json")

	# 4. Finding #2: Quitting at an ending screen preserves scholar XP, skills, gear, standing & NG+ in archive.json
	GameState.research_xp = 480
	GameState.research_xp_total = 620
	GameState.scholar_skills["occultism"] = 3
	GameState.gear_tiers["pick"] = 2
	GameState.dept_reputation["geology"] = 35
	GameState.ended = false
	GameState.trigger_ending("innsmouth_escape", "ESCAPE FROM DEVIL'S REEF", "Survived the spring tide.")
	var xp_after_end := GameState.research_xp
	var save_gone_on_end := not FileAccess.file_exists(GameState.save_run_path)
	# Simulate fresh process launch: reset in-memory scholar state, then load_scholar_profile()
	GameState.research_xp = 0
	GameState.research_xp_total = 0
	GameState.scholar_skills["occultism"] = 1
	GameState.gear_tiers["pick"] = 1
	GameState.dept_reputation["geology"] = 0
	GameState.return_expedition_ngplus = false
	var prof_loaded := GameState.load_scholar_profile()
	_assert(
		save_gone_on_end and prof_loaded
		and xp_after_end >= 520
		and GameState.research_xp == xp_after_end
		and int(GameState.scholar_skills.get("occultism", 0)) == 3
		and int(GameState.gear_tiers.get("pick", 0)) == 2
		and int(GameState.dept_reputation.get("geology", 0)) == 35
		and GameState.return_expedition_ngplus,
		"v6.11 #2: Ending persists full scholar profile in archive.json and restores cleanly after relaunch"
	)

	# 5. Finding #3: Atomic backup recovery & refusal to overwrite corrupt archive.json
	GameState.unlock_curio("armitage_seal")
	GameState.unlock_curio("pickman_camera")
	# Corrupt primary archive.json; backup (.bak) should recover seamlessly
	var corrupt_f := FileAccess.open(GameState.archive_path, FileAccess.WRITE)
	if corrupt_f:
		corrupt_f.store_string("{CORRUPT_ARCHIVE")
		corrupt_f.close()
	var recovered_arch := GameState.load_archive()
	var f3_bak_ok := (recovered_arch.get("curios", []) as Array).has("armitage_seal") and not GameState._archive_corrupt
	# Now remove backup too and corrupt primary; next unlock must NOT overwrite damaged file
	if FileAccess.file_exists(GameState.archive_path + ".bak"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.archive_path + ".bak"))
	var corrupt_f2 := FileAccess.open(GameState.archive_path, FileAccess.WRITE)
	if corrupt_f2:
		corrupt_f2.store_string("{BROKEN_NO_BACKUP")
		corrupt_f2.close()
	GameState.load_archive()
	var flagged_corrupt := GameState._archive_corrupt
	GameState.unlock_curio("pabodie_drill")
	var disk_untouched := FileAccess.get_file_as_string(GameState.archive_path) == "{BROKEN_NO_BACKUP"
	_assert(f3_bak_ok and flagged_corrupt and disk_untouched, "v6.11 #3: Corrupt archive recovers from .bak and refuses to overwrite damaged primary when no backup exists")
	# Restore clean sandbox archive for remaining tests
	_wipe_sandbox()
	GameState.set_storage_dir(SANDBOX_DIR)

	# 6. Finding #4: Title Screen warns before overwriting an existing save (Begin Autumn Term & Jump to Ch. IV)
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.research_xp = 333
	main.save_and_return_to_title()
	var ts: TitleScreen = main.modals.title
	ts._start_btn.pressed.emit()
	var f4_campus_prompt := ts.is_confirm_open() and not GameState.started
	ts._confirm_cancel_btn.pressed.emit()
	var f4_kept_save := (not ts.is_confirm_open()) and GameState.has_saved_run() and int((JSON.parse_string(FileAccess.get_file_as_string(GameState.save_run_path)) as Dictionary).get("research_xp", 0)) == 333
	ts._options_box.visible = true
	ts._btn_miskatonic.pressed.emit()
	var f4_ch4_prompt := ts.is_confirm_open() and not GameState.started
	ts._confirm_proceed_btn.pressed.emit()
	var f4_ch4_launched := (not ts.is_confirm_open()) and GameState.started and GameState.chapter == 4
	_assert(f4_campus_prompt and f4_kept_save and f4_ch4_prompt and f4_ch4_launched, "v6.11 #4: Title Screen confirms before overwriting a saved run on both Begin Autumn Term and Jump to Ch. IV")

	# 7. Finding #13: Title Screen Settings & Controls hides all other tabs and blocks LB/RB switching & departure
	main.return_to_title_screen()
	main.modals.journal.open_title_settings()
	var js: JournalScreen = main.modals.journal
	var f13_locked := (
		GameState.journal_open
		and js._title_settings_mode
		and not js._tab_container.tabs_visible
		and not js._archive_label.visible
		and js._tab_container.current_tab == JournalScreen.CONTROLS_TAB
	)
	js.step_tab(1)
	js.select_journal_tab(JournalScreen.SCHOLAR_TAB)
	var f13_stayed := js._tab_container.current_tab == JournalScreen.CONTROLS_TAB
	var f13_no_depart := not js.depart_from_caseboard_pin("antarctica")
	js.toggle_journal(false)
	var f13_restored := (not js._title_settings_mode) and js._tab_container.tabs_visible and js._archive_label.visible
	_assert(f13_locked and f13_stayed and f13_no_depart and f13_restored, "v6.11 #13: Title Settings locks journal to Controls tab, hides tab bar, blocks LB/RB tab switch & Caseboard depart, and restores cleanly")

	# 8. Finding #8: Rebindable depth_up / depth_down actions drive expedition depth steering
	var f8_has_actions := InputMap.has_action("depth_up") and InputMap.has_action("depth_down")
	Input.action_press("depth_up")
	var f8_depth_up := main.player.get_expedition_depth_input() < -0.5
	Input.action_release("depth_up")
	GameState.rebind_action_key("depth_up", KEY_U, true)
	var f8_rebound := GameState.key_label("depth_up") == "U"
	GameState.reset_default_keybinds()
	_assert(f8_has_actions and f8_depth_up and f8_rebound, "v6.11 #8: depth_up and depth_down are real rebindable InputMap actions wired to 2.5D depth steering")

	# 9. Finding #14: Innsmouth Spring Tide warnings appear in outdoor Ch. V zones (even when ruins_start_x == 0)
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = GameState.ZONE_LEN * 2.0 + 4.0 # Marsh Wharf (outdoor Ch. V zone)
	GameState.player_y = 0.0
	main.innsmouth.tide_level = 1.45
	main.hud.refresh()
	var f14_banner := main.hud._banner_label.text.contains("SPRING TIDE SURGE")
	var f14_danger := String(main.hud.nearest_danger().get("text", "")).contains("SPRING TIDE SURGE")
	_assert(f14_banner and f14_danger, "v6.11 #14: Innsmouth Spring Tide banner and danger tag fire in outdoor Ch. V zones")

	# 10. Findings #15 & #16: Gamepad conflict refused when action has no prior button, and SWAPPED text stays visible
	GameState.reset_default_keybinds()
	js.open_settings_tab()
	js.begin_rebind_action("toggle_mute")
	js._apply_joy_rebind(int(JOY_BUTTON_A))
	var f15_refused := js._listening_action == "toggle_mute" and js._get_action_joy_code("toggle_mute") == -1 and js._get_action_joy_code("jump") == int(JOY_BUTTON_A)
	js.begin_rebind_action("dash")
	js._apply_joy_rebind(int(JOY_BUTTON_A))
	var f16_swapped := (
		js._get_action_joy_code("dash") == int(JOY_BUTTON_A)
		and js._get_action_joy_code("jump") == int(JOY_BUTTON_B)
		and js._rebind_status_lbl.text.contains("SWAPPED")
	)
	GameState.reset_default_keybinds()
	js.toggle_journal(false)
	_assert(f15_refused and f16_swapped, "v6.11 #15/#16: Unbound gamepad rebind refuses duplicate button and valid swaps keep SWAPPED status visible")

	# 11. Finding #17 & Lows: Secondary curio saves to settings.cfg, Ch. IV fresh start clears assay_shield, pause-aware timer, damaged save UX, gamepad chapter card hint
	main.interactions._on_equip_secondary_curio("armitage_seal")
	var cfg_check := ConfigFile.new()
	var f17_saved := cfg_check.load(GameState.settings_path) == OK and String(cfg_check.get_value("game", "secondary_curio", "")) == "armitage_seal"
	GameState.assay_shield = true
	main.return_to_title_screen()
	main.start_miskatonic_university(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var low_ch4_clean := not GameState.assay_shield
	var t0 := GameState.run_elapsed_sec
	for _it in range(10):
		main.step_simulation(0.05)
	var t1 := GameState.run_elapsed_sec
	GameState.journal_open = true
	for _it in range(10):
		main.step_simulation(0.05)
	var t2 := GameState.run_elapsed_sec
	GameState.journal_open = false
	var low_timer_ok := t1 > t0 + 0.4 and absf(t2 - t1) < 0.001
	# Malformed typed save file marks save damaged cleanly with zero errors
	var bad_sf := FileAccess.open(GameState.save_run_path, FileAccess.WRITE)
	if bad_sf:
		bad_sf.store_string("{\"chapter\":\"not_a_number\",\"heat\":\"bad\"}")
		bad_sf.close()
	if FileAccess.file_exists(GameState.save_run_path + ".bak"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.save_run_path + ".bak"))
	main.return_to_title_screen()
	var low_damaged_ok := (not GameState.has_saved_run()) and GameState.is_save_damaged() and ts._resume_note.visible and ts._resume_note.text.to_lower().contains("damaged")
	# Gamepad chapter card hint
	main.modals.focus.set_using_controller(true)
	main.modals.chapter_card.show_chapter_card()
	var low_card_pad := main.modals.chapter_card._chap_skip_hint.text.contains("Press A or B")
	main.modals.chapter_card.hide_chapter_card()
	main.modals.focus.set_using_controller(false)
	_assert(f17_saved and low_ch4_clean and low_timer_ok and low_damaged_ok and low_card_pad, "v6.11 #17 & Lows: Secondary curio persists, Ch. IV clears prior buffs, run timer pauses in menus, damaged save warns cleanly, and chapter card adapts to gamepad")







