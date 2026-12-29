class_name TestV7PolishAndTrim
extends RefCounted

## Regression tests for the 5-pillar v7 Polish & Trim pass:
##   1. Bundled 1931 typography (EB Garamond + Inter) & persistent Text Size setting (100% / 125% / 150%)
##   2. 44.1kHz multi-layered acoustic WAV audio bank overlaid cleanly in AudioEngine
##   3. Physical 3D Shoggoth strike-lane telegraph + recoil & Elder Thing expanding piping ring
##   4. Rebuilt Lake's Camp 1931 ski-plane wreck (9-cyl radial engine, cabin windows) & camp props
##   5. Trimmed HUD chrome, idle full-meter fading + instant wake on damage, and single-line Inter goals


static func run(runner: Node, main: MainGame, _sandbox_dir: String) -> void:
	# 1. Bundled 1931 fonts (zero SystemFont dependency) + Text Size persistence & scaling
	var f_serif: Font = EditorialType.serif(false)
	var f_serif_b: Font = EditorialType.serif(true)
	var f_italic: Font = EditorialType.serif_italic()
	var f_sans: Font = EditorialType.sans(false)
	var f_sans_b: Font = EditorialType.sans(true)
	var bundled_fonts_ok := (
		f_serif != null and not (f_serif is SystemFont)
		and f_serif_b != null and not (f_serif_b is SystemFont)
		and f_italic != null and not (f_italic is SystemFont)
		and f_sans != null and not (f_sans is SystemFont)
		and f_sans_b != null and not (f_sans_b is SystemFont)
		and FileAccess.file_exists("res://assets/fonts/EBGaramond12-Regular.otf")
		and FileAccess.file_exists("res://assets/fonts/Inter-Regular.otf")
		and FileAccess.file_exists("res://assets/fonts/LICENSE_EBGaramond.txt")
		and FileAccess.file_exists("res://assets/fonts/LICENSE_Inter.txt")
	)
	runner._assert(bundled_fonts_ok,
		"v7 Pillar 1 Fonts: Bundled EB Garamond & Inter fonts + SIL OFL licenses load without SystemFont fallback")

	var orig_scale := GameState.ui_text_scale
	GameState.ui_text_scale = 1.5
	GameState.save_settings()
	GameState.ui_text_scale = 1.0
	GameState.load_settings()
	var scale_persisted := is_equal_approx(GameState.ui_text_scale, 1.5)
	var test_lbl := Label.new()
	test_lbl.add_theme_font_size_override("font_size", 14)
	MenuStyle.apply_text_scale(test_lbl, 1.5)
	var scaled_150 := test_lbl.get_theme_font_size("font_size") == 21
	MenuStyle.apply_text_scale(test_lbl, 1.0)
	var restored_100 := test_lbl.get_theme_font_size("font_size") == 14
	test_lbl.queue_free()
	GameState.ui_text_scale = orig_scale
	GameState.save_settings()
	MenuStyle.apply_text_scale(main.modals, GameState.ui_text_scale)
	MenuStyle.apply_text_scale(main.hud, GameState.ui_text_scale)
	runner._assert(scale_persisted and scaled_150 and restored_100,
		"v7 Pillar 1 Text Size: ui_text_scale persists via settings.cfg and scales/restores UI font sizes cleanly")

	# 2. 44.1kHz acoustic WAV audio bank overlaid cleanly on AudioEngine
	var wav_count: int = AudioEngine.authored_audio_loaded_count
	var core_keys := ["wind_loop", "shepard_loop", "step_snow", "telegraph", "chapter_chord", "elder", "flare", "impact_thwack"]
	var core_wavs_ok := true
	for k in core_keys:
		var st = AudioEngine._sfx_streams.get(k, null)
		if st == null or not (st is AudioStreamWAV):
			core_wavs_ok = false
			break
		var w := st as AudioStreamWAV
		if w.mix_rate < 44100:
			core_wavs_ok = false
			break
	var wind_wav := AudioEngine._sfx_streams.get("wind_loop", null) as AudioStreamWAV
	var wind_loops: bool = wind_wav != null and wind_wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
	runner._assert(wav_count >= 30 and core_wavs_ok and wind_loops,
		"v7 Pillar 2 Audio: %d authored 44.1kHz acoustic WAV assets loaded and loop flags applied" % wav_count)

	# 3. Physical 3D Shoggoth strike-lane telegraph + recoil & Elder Thing expanding piping ring
	GameState.build_expedition("81S-777", "standard")
	GameState.started = true
	GameState.ended = false
	GameState.chapter_transition_timer = 0.0
	main.rebuild_all()
	GameState.player_x = GameState.ruins_start_x + 4.0
	GameState.shoggoth_x = GameState.player_x + 6.0
	GameState.shoggoth_windup = 0.45
	GameState.shoggoth_stun = 0.0
	main.actors.sync_visuals(0.05, false)
	var shog_lane_on := main.actors.shoggoth_lunge_telegraph != null and main.actors.shoggoth_lunge_telegraph.visible
	var shog_coiled_x := main.actors.shoggoth_mesh.position.x
	GameState.shoggoth_windup = 0.0
	GameState.shoggoth_stun = 1.2
	main.actors.sync_visuals(0.05, false)
	var shog_lane_off := main.actors.shoggoth_lunge_telegraph != null and not main.actors.shoggoth_lunge_telegraph.visible
	var shog_staggered := main.actors.shoggoth_mesh.scale.y < 0.78
	var elder_ring_ok := false
	if not main.actors.elder_node.is_empty():
		main.actors.elder_node["drone_windup"] = 0.6
		main.actors.sync_visuals(0.05, false)
		elder_ring_ok = main.actors.elder_pipe_ring != null and main.actors.elder_pipe_ring.visible
		main.actors.elder_node["drone_windup"] = 0.0
		main.actors.sync_visuals(0.05, false)
		elder_ring_ok = elder_ring_ok and (not main.actors.elder_pipe_ring.visible)
	GameState.shoggoth_stun = 0.0
	runner._assert(shog_lane_on and shog_coiled_x > 0.1 and shog_lane_off and shog_staggered and elder_ring_ok,
		"v7 Pillar 3 Combat Readability: Shoggoth 3D strike-lane + coil-back + stun recoil and Elder Thing 3D piping ring activate cleanly")

	# 4. Rebuilt Lake's Camp 1931 ski-plane wreck & weathered camp props in env_camp.glb
	var camp_scene := load("res://assets/models/env_camp.glb") as PackedScene
	var camp_props_ok := false
	if camp_scene:
		var inst := camp_scene.instantiate()
		var has_radial := inst.find_child("SkiPlane_RadialCyl_0", true, false) != null
		var has_win := inst.find_child("SkiPlane_CabinWin_Front_0", true, false) != null
		var has_crate_frame := inst.find_child("CampCrate_Diag_0", true, false) != null
		var has_tent_pole := inst.find_child("CampTent_ApexPole", true, false) != null
		camp_props_ok = has_radial and has_win and has_crate_frame and has_tent_pole
		inst.free()
	runner._assert(camp_props_ok,
		"v7 Pillar 4 Lake's Camp Props: env_camp.glb contains rebuilt 9-cyl radial ski-plane, cabin windows, framed crates, and guyed tent")

	# 5. Aggressive HUD Trim: hidden corner button bar, idle full-meter fade + instant wake on damage, spare camp pocket strip
	# Reuse the already-built Chapter I world from test 3 instead of rebuilding a duplicate Ch. I
	GameState.started = true
	GameState.ended = false
	GameState.chapter_transition_timer = 0.0
	GameState.heat = 100.0
	GameState.sanity = 100.0
	GameState.echo = 0.0
	GameState.insight = 0.0
	GameState.frost_buffer_timer = 0.0
	GameState.gust_intensity = 0.0
	main._reset_timers()
	main.hud.set_gameplay_visible(true)
	main.hud.refresh()
	var corner_trimmed := main.hud._zone_actions != null and not main.hud._zone_actions.visible
	# Simulate 4 seconds of calm, full vitals -> Heat & Sanity fade quietly into the corner
	for _i in range(40):
		main.hud.update_dynamic(0.12, main.actors.camera)
	var faded_quiet := main.hud._heat_row.modulate.a < 0.45 and main.hud._san_row.modulate.a < 0.45 and main.hud._vitals_panel.modulate.a < 0.55
	# Drop Heat -> snaps back immediately to 1.0 alpha
	GameState.heat = 78.0
	main.hud.update_dynamic(0.05, main.actors.camera)
	var woke_on_drop := is_equal_approx(main.hud._heat_row.modulate.a, 1.0) and is_equal_approx(main.hud._vitals_panel.modulate.a, 1.0)
	runner._assert(corner_trimmed and faded_quiet and woke_on_drop,
		"v7 Pillar 5 HUD Trim: Top-right action strip hidden, full idle meters fade quietly (%.2f) and snap back to 1.0 on drop" % main.hud._san_row.modulate.a)

	# Check Elder ✦ prompt & ▲ danger banner while still in Chapter I before switching chapters
	var mural_x := -1.0
	for hs in GameState.hotspots:
		if String(hs.get("kind", "")) == "mural":
			mural_x = float(hs["x"])
			break
	var elder_shape_ok := false
	if mural_x > 0.0:
		GameState.player_x = mural_x
		GameState.player_y = 0.0
		main.actors.sync_visuals(0.05, false)
		main.hud.update_dynamic(0.05, main.actors.camera)
		elder_shape_ok = main.hud._prompt_panel.visible and main.hud._prompt_label.text.contains("✦")
	GameState.shoggoth_x = GameState.player_x + 4.0
	GameState.shoggoth_windup = 0.45
	main.hud.refresh()
	var danger_shape_ok := main.hud._banner_label.text.begins_with("▲")
	GameState.shoggoth_windup = 0.0
	main.hud.refresh()

	# 6. v7.1 Item 1 — Biome continuity: Professor coat in Ch. V/VI/VIII, Parka in Ch. I/VII, and biome-matched 3D folios/alcoves/braziers
	# Note: enter_*_expedition() emits chapter_entered -> _on_chapter_entered already rebuilds world & creatures
	GameState.equipped_outfit = "expedition_parka"
	GameState.enter_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main._reset_timers()
	main.actors.sync_visuals(0.05, false)
	var ch5_prof := main.actors.dyer_professor_rig.visible and not main.actors.dyer_parka_rig.visible
	var ch5_props := (
		main.world_builder.find_child("InnsmouthDoorAlcove", true, false) != null
		and main.world_builder.find_child("IronWatchBrazier", true, false) != null
		and main.world_builder.find_child("LeatherFolio", true, false) != null
	)
	var ch5_tele_ok := false
	if not main.mythos.stalker.is_empty():
		GameState.shoggoth_stun = 0.0
		GameState.shoggoth_windup = 0.45
		main.mythos.update(0.05)
		var tl5 := main.mythos.stalker.get("tele_lane", null) as MeshInstance3D
		var tr5 := main.mythos.stalker.get("tele_ring", null) as MeshInstance3D
		ch5_tele_ok = tl5 != null and tl5.visible and tr5 != null and tr5.visible and String(main.mythos.stalker.get("state", "")) == "WINDUP"
		GameState.shoggoth_windup = 0.0

	GameState.enter_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main._reset_timers()
	main.actors.sync_visuals(0.05, false)
	var ch6_prof := main.actors.dyer_professor_rig.visible and not main.actors.dyer_parka_rig.visible
	var ch6_props := (
		main.world_builder.find_child("DunwichCellarAlcove", true, false) != null
		and main.world_builder.find_child("WatchFirePyre", true, false) != null
		and main.world_builder.find_child("LeatherFolio", true, false) != null
	)
	var ch6_tele_ok := false
	if not main.mythos.stalker.is_empty():
		main.dunwich.banished = false
		main.dunwich.entity_visible_timer = 0.0 # unseen Horror!
		main.mythos.stalker["vis"] = 0.0
		main.dunwich.shock_telegraph = 0.55
		main.mythos.update(0.05)
		var tl6 := main.mythos.stalker.get("tele_lane", null) as MeshInstance3D
		var tr6 := main.mythos.stalker.get("tele_ring", null) as MeshInstance3D
		ch6_tele_ok = (not (main.mythos.stalker["node"] as Node3D).visible) and tl6 != null and tl6.visible and tr6 != null and tr6.visible
		main.dunwich.shock_telegraph = 0.0

	GameState.enter_hyperborea_expedition()
	GameState.chapter_transition_timer = 0.0
	main._reset_timers()
	main.actors.sync_visuals(0.05, false)
	var ch7_parka := main.actors.dyer_parka_rig.visible and not main.actors.dyer_professor_rig.visible
	var ch7_stele := main.world_builder.find_child("ElderSteleSlab", true, false) != null
	var ch7_tele_ok := false
	if not main.mythos.stalker.is_empty():
		GameState.shoggoth_stun = 0.0
		GameState.shoggoth_windup = 0.42
		main.mythos.update(0.05)
		var tl7 := main.mythos.stalker.get("tele_lane", null) as MeshInstance3D
		ch7_tele_ok = tl7 != null and tl7.visible and String(main.mythos.stalker.get("state", "")) == "WINDUP"
		GameState.shoggoth_windup = 0.0

	GameState.enter_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	main._reset_timers()
	main.actors.sync_visuals(0.05, false)
	var ch8_prof := main.actors.dyer_professor_rig.visible and not main.actors.dyer_parka_rig.visible
	var ch8_props := (
		main.world_builder.find_child("CarpathianArchAlcove", true, false) != null
		and main.world_builder.find_child("WatchFirePyre", true, false) != null
		and main.world_builder.find_child("LeatherFolio", true, false) != null
	)
	var ch8_tele_ok := false
	if not main.mythos.stalker.is_empty():
		GameState.stregoicavar_midnight_timer = 18.0
		GameState.stregoicavar_eclipse_timer = 0.0
		main.mythos.update(0.05)
		var tr8 := main.mythos.stalker.get("tele_ring", null) as MeshInstance3D
		ch8_tele_ok = tr8 != null and tr8.visible
	runner._assert(ch5_prof and ch5_props and ch6_prof and ch6_props and ch7_parka and ch7_stele and ch8_prof and ch8_props,
		"v7.1 Item 1 Biome Continuity: Ch. V/VI/VIII wear Professor tweed + spawn biome alcoves, braziers/watch-fires & 3D leather folios; Ch. VII wears Parka + carved Elder stele")
	runner._assert(ch5_tele_ok and ch6_tele_ok and ch7_tele_ok and ch8_tele_ok,
		"v7.1 Item 4 Stalker Telegraphs: Deep One(%s), unseen Dunwich Horror(%s), Voormis(%s), and Black Stone Entity(%s) all project physical 3D telegraphs" % [str(ch5_tele_ok), str(ch6_tele_ok), str(ch7_tele_ok), str(ch8_tele_ok)])

	# 7. v7.1 Item 2 — Caseboard defaults to Antarctica ("START HERE"), marks campus prep tags, and confirms early LATER departure
	GameState.enter_miskatonic_campus(false)
	GameState.started = true
	GameState.ended = false
	GameState.chapter_transition_timer = 0.0
	var board := GameState.get_campus_caseboard()
	var prep_tags_ok := not board.is_empty()
	for lead in board:
		if String(lead.get("prep_tag", "")).strip_edges() == "":
			prep_tags_ok = false
	var jrn := main.modals.journal
	jrn._caseboard_selected_pin = ""
	jrn._refresh_caseboard()
	var default_ant := jrn._caseboard_selected_pin == "antarctica" and jrn._caseboard_depart_btn != null and jrn._caseboard_depart_btn.text.contains("ANTARCTICA")
	# Simulate selecting Dunwich before Antarctica is cleared in a fresh archive check
	var arch_bak := GameState.load_archive()
	var saved_endings: Array = (arch_bak.get("endings", []) as Array).duplicate()
	if not saved_endings.is_empty():
		arch_bak["endings"] = []
		GameState._write_archive(arch_bak)
	jrn._on_caseboard_pin_selected("dunwich")
	var later_lbl_ok := jrn._caseboard_depart_btn != null and jrn._caseboard_depart_btn.text.contains("LATER")
	jrn._on_caseboard_depart_pressed()
	var stayed_for_confirm := GameState.chapter == 0 and jrn._caseboard_depart_btn.text.contains("CLICK AGAIN")
	if not saved_endings.is_empty():
		arch_bak["endings"] = saved_endings
		GameState._write_archive(arch_bak)
	jrn._on_caseboard_pin_selected("antarctica")
	runner._assert(prep_tags_ok and default_ant and later_lbl_ok and stayed_for_confirm,
		"v7.1 Item 2 Caseboard Flow: Defaults to Antarctica (START HERE), tags every campus lead reward, and requires 2-click confirmation on LATER destinations")

	# 8. v7.1 Item 3 — 150% Journal responsive reflow + color-blind semantic shape pairing (▲ danger, ✦ Elder cyan)
	var prev_sc := GameState.ui_text_scale
	GameState.ui_text_scale = 1.5
	jrn._refresh_journal_content()
	var reflow_150_ok := jrn._bind_grid != null and jrn._bind_grid.columns == 1 and jrn._fx_grid != null and jrn._fx_grid.columns == 2
	var unclipped_ok := true
	for act_k in jrn._rebind_btns.keys():
		var rb: Button = jrn._rebind_btns[act_k]
		if rb.clip_text:
			unclipped_ok = false
	GameState.ui_text_scale = prev_sc
	jrn._refresh_journal_content()
	runner._assert(reflow_150_ok and unclipped_ok and elder_shape_ok and danger_shape_ok,
		"v7.1 Item 3 Reflow & Shapes: 150% Journal reflows bindings to 1 unclipped column and pairs ▲ danger & ✦ Elder shapes")

	# 9. v7.1 Item 5 — Expanded 61-cue 44.1kHz acoustic WAV bank across all 8 chapters
	var full_wav_count: int = AudioEngine.authored_audio_loaded_count
	var extra_keys := ["static_loop", "carpathian_flute", "ibn_ghazi_shimmer", "commoriom_resonance", "surf_swell", "whippoorwill", "step_wharf", "step_leaves"]
	var extra_ok := true
	for ek in extra_keys:
		var est := AudioEngine._sfx_streams.get(ek, null) as AudioStreamWAV
		if est == null or est.mix_rate < 44100:
			extra_ok = false
			break
	var static_wav := AudioEngine._sfx_streams.get("static_loop", null) as AudioStreamWAV
	var static_loops := static_wav != null and static_wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
	runner._assert(full_wav_count >= 58 and extra_ok and static_loops,
		"v7.1 Item 5 Expanded Audio Bank: %d authored 44.1kHz WAV cues loaded across all 8 chapters (including looping static_loop)" % full_wav_count)

	# 10. v7.2 Pillar 1 — HUD Singularity & Clean Chapter Transitions
	GameState.enter_innsmouth_expedition()
	GameState.started = true
	GameState.ended = false
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main._reset_timers()
	main.hud.set_gameplay_visible(true)
	GameState.field_thought.emit("Innsmouth stale whisper", 4.0)
	var had_thought: bool = main.hud._thought_timer > 0.0 and main.hud._thought_panel.visible
	GameState.enter_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	var cleared_on_entry: bool = main.hud._thought_timer == 0.0 and (not main.hud._thought_panel.visible) and (not main.hud._alert_panel.visible)
	# Also verify duplicate floating danger suppression when critical banner is visible in Ch. I
	GameState.build_expedition("81S-777", "standard")
	GameState.started = true
	GameState.ended = false
	GameState.chapter_transition_timer = 0.0
	main.rebuild_all()
	main.hud.set_gameplay_visible(true)
	GameState.player_x = GameState.ruins_start_x + 4.0
	GameState.shoggoth_x = GameState.player_x + 4.0
	GameState.shoggoth_windup = 0.45
	GameState.shoggoth_stun = 0.0
	main.hud.refresh()
	main.hud.update_dynamic(0.05, main.actors.camera)
	var dup_suppressed: bool = main.hud._alert_panel.visible and main.hud._banner_kind == "critical" and (not main.hud._danger_panel.visible)
	GameState.shoggoth_windup = 0.0
	runner._assert(had_thought and cleared_on_entry and dup_suppressed,
		"v7.2 Pillar 1 HUD Singularity: Chapter entry clears stale thoughts/alerts and top critical banner suppresses duplicate floating danger tag")

	# 11. v7.2 Pillar 2 — Authentic 1931 Props & Soft Additive Fire
	var bundle := main.world_builder._build_blasting_charge_bundle()
	var bundle_ok: bool = bundle != null and bundle.name == "BlastingChargeBundle" and bundle.get_child_count() >= 6
	if bundle:
		bundle.free()
	GameState.enter_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	var brazier := main.world_builder.find_child("IronWatchBrazier", true, false)
	var brazier_ok := false
	if brazier:
		var has_add_shimmer := false
		for ch in brazier.find_children("*", "MeshInstance3D", true, false):
			var qm := (ch as MeshInstance3D).mesh as QuadMesh
			if qm and qm.material is StandardMaterial3D and (qm.material as StandardMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
				has_add_shimmer = true
		brazier_ok = brazier.get_child_count() >= 10 and has_add_shimmer
	GameState.enter_dunwich_expedition()
	GameState.chapter_transition_timer = 0.0
	var pyre := main.world_builder.find_child("WatchFirePyre", true, false)
	var pyre_ok := false
	if pyre:
		var has_embers := pyre.find_child("FireEmbers", true, false) is CPUParticles3D
		var add_quads := 0
		for ch in pyre.find_children("*", "MeshInstance3D", true, false):
			var qm2 := (ch as MeshInstance3D).mesh as QuadMesh
			if qm2 and qm2.material is StandardMaterial3D and (qm2.material as StandardMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
				add_quads += 1
		pyre_ok = has_embers and add_quads >= 3
	runner._assert(bundle_ok and brazier_ok and pyre_ok,
		"v7.2 Pillar 2 Props & Fire: BlastingChargeBundle(%s), ribbed IronWatchBrazier shimmer(%s), and WatchFirePyre additive flames + embers(%s)" % [str(bundle_ok), str(brazier_ok), str(pyre_ok)])

	# 12. v7.2 Pillar 3 — Smooth Additive 3D Telegraphs & Platform Headroom
	var sr_mesh := main.actors.shoggoth_sonar_ring.mesh as TorusMesh
	var sr_mat := sr_mesh.material as StandardMaterial3D if sr_mesh else null
	var lt_mesh := main.actors.shoggoth_lunge_telegraph.mesh as QuadMesh
	var lt_mat := lt_mesh.material as StandardMaterial3D if lt_mesh else null
	var ep_mesh := main.actors.elder_pipe_ring.mesh as TorusMesh
	var ep_mat := ep_mesh.material as StandardMaterial3D if ep_mesh else null
	var smooth_actors_ok := (
		sr_mesh != null and sr_mesh.rings == 32 and sr_mat != null and sr_mat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
		and lt_mesh != null and lt_mat != null and lt_mat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
		and ep_mesh != null and ep_mesh.rings == 32 and ep_mat != null and ep_mat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
	)
	GameState.enter_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	var ch5_air := main.world_builder.expedition_air
	GameState.shoggoth_windup = 0.45
	GameState.shoggoth_stun = 0.0
	ch5_air.advance(0.05, false, GameState.player_x, [])
	var ch5_lane_guarded := not ch5_air.lunge_lane.visible
	GameState.shoggoth_windup = 0.0
	var deep_scale_ok := is_equal_approx(float(MythosCreatures.STALKER_SCALE["deep_one"]), 0.96)
	var st_ring_ok := false
	var deep_crouch_ok := false
	if not main.mythos.stalker.is_empty():
		var st_r := main.mythos.stalker.get("tele_ring", null) as MeshInstance3D
		var st_tor := st_r.mesh as TorusMesh if st_r else null
		var st_mat := st_tor.material as StandardMaterial3D if st_tor else null
		st_ring_ok = st_tor != null and st_tor.rings == 32 and st_mat != null and st_mat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
		if not GameState.platforms.is_empty():
			var p0: Dictionary = GameState.platforms[0]
			var px := (float(p0["x0"]) + float(p0["x1"])) * 0.5
			var saved_sx := GameState.shoggoth_x
			var saved_st := GameState.shoggoth_state
			var saved_py := float(p0["y"])
			GameState.shoggoth_x = px
			GameState.shoggoth_state = "HUNT"
			p0["y"] = 2.1
			main.mythos.update(0.25)
			main.mythos.update(0.25)
			deep_crouch_ok = (main.mythos.stalker["mesh"] as Node3D).position.y < -0.05
			p0["y"] = saved_py
			GameState.shoggoth_x = saved_sx
			GameState.shoggoth_state = saved_st
	GameState.build_expedition("81S-777", "standard")
	GameState.chapter_transition_timer = 0.0
	main.rebuild_all()
	var elder_z_ok := true
	if not main.actors.elder_node.is_empty() and not GameState.platforms.is_empty():
		var ep0: Dictionary = GameState.platforms[0]
		var orig_epy := float(ep0["y"])
		ep0["y"] = 2.0
		main.actors.elder_node["x"] = (float(ep0["x0"]) + float(ep0["x1"])) * 0.5
		main.actors.elder_node["y"] = 0.0
		main.actors._interp_ready = false
		main.actors.sync_visuals(0.05, false)
		elder_z_ok = (main.actors.elder_node["node"] as Node3D).position.z < -0.9
		ep0["y"] = orig_epy
	runner._assert(smooth_actors_ok and ch5_lane_guarded and deep_scale_ok and st_ring_ok and deep_crouch_ok and elder_z_ok,
		"v7.2 Pillar 3 Telegraphs & Headroom: Smooth 32-ring additive rings/quads(%s), Ch.V lane guard(%s), Deep One scale/ring/crouch(%s/%s/%s), Elder Z-clearance(%s)" % [str(smooth_actors_ok), str(ch5_lane_guarded), str(deep_scale_ok), str(st_ring_ok), str(deep_crouch_ok), str(elder_z_ok)])

	# 13. v7.2 Pillar 4 — Universal 150% Accessibility Reflow across Title, Dialog, Chapter Card, Ending & Apparatus
	var bak_scale := GameState.ui_text_scale
	GameState.ui_text_scale = 1.5
	main.modals.title.sync_title_controls()
	var slots_unclipped := true
	for sb in main.modals.title._slot_btns:
		if sb.clip_text:
			slots_unclipped = false
	var title_scaled := slots_unclipped and main.modals.title._title_vbox.custom_minimum_size.x > TitleScreen.COLUMN_W
	main.modals.dialog.open_log("Field Note", "A concise 1931 dispatch tested at 150% scale.", "NOTE", [{"label": "Close", "subtle": true}])
	var dialog_scaled := main.modals.dialog._log_panel.custom_minimum_size.x > DialogPanel.CARD_WIDTH and main.modals.dialog._log_body.get_theme_font_size("font_size") >= 21
	main.modals.dialog.close_log()
	main.modals.chapter_card.show_chapter_card()
	var cc_scaled := main.modals.chapter_card._chap_sub.custom_minimum_size.x > 520.0
	main.modals.chapter_card.hide_chapter_card()
	main.modals.ending._on_ending_triggered("escape", "Test Dispatch", "Survived the Antarctic ridge.")
	var end_scaled := main.modals.ending._end_body_scroll != null and main.modals.ending._end_card.custom_minimum_size.x > EndingScreen.PAGE_WIDTH
	main.modals.ending.hide_ending()
	ApparatusKit.apply_responsive_scale(main.modals.radio._radio_card)
	var app_scaled := main.modals.radio._radio_card.custom_minimum_size.x > ApparatusKit.CARD_W
	GameState.ui_text_scale = bak_scale
	MenuStyle.apply_text_scale(main.modals, bak_scale)
	main.modals.title.sync_title_controls()
	ApparatusKit.apply_responsive_scale(main.modals.radio._radio_card)
	GameState.started = true
	GameState.ended = false
	GameState.enter_miskatonic_campus(false)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	runner._assert(title_scaled and dialog_scaled and cc_scaled and end_scaled and app_scaled,
		"v7.2 Pillar 4 Universal 150%% Reflow: Title(%s), Dialog(%s), ChapterCard(%s), Ending(%s), ApparatusKit(%s)" % [str(title_scaled), str(dialog_scaled), str(cc_scaled), str(end_scaled), str(app_scaled)])

	# 14. v7.2 Pillar 5 — Complete 91/91 44.1kHz Acoustic WAV Audio Bank (90 eager + lazy amb_gramophone)
	var all_90_ok: bool = AudioEngine.authored_audio_loaded_count == 90
	var v72_keys := [
		"clock_tick", "clock_tock", "fire_pop", "thunder_far", "timber_creak",
		"card_drawer", "latch", "gate_rattle", "tea_clink", "needle_drop",
		"step_rug", "step_wood", "step_flag", "step_tar",
		"pipe_beckon", "pipe_mimic", "pipe_swarm",
		"mirage_thunder", "crookes_zap", "migo_buzz", "morse_ping", "ammonia_hiss",
		"pick_hook", "dial_turn", "dial_lock", "drip", "crackle", "glacier", "stone",
	]
	var keys_44k_ok := true
	for vk in v72_keys:
		var vw := AudioEngine._sfx_streams.get(vk, null) as AudioStreamWAV
		if vw == null or vw.mix_rate < 44100:
			keys_44k_ok = false
			break
	# Phase 5 already wound the gramophone earlier in the test run, verifying lazy load; confirm the stream is our 44.1kHz looping WAV!
	var gram_wav := AudioEngine._sfx_streams.get("amb_gramophone", null) as AudioStreamWAV
	if gram_wav == null and ResourceLoader.exists("res://assets/audio/amb_gramophone.wav"):
		gram_wav = load("res://assets/audio/amb_gramophone.wav") as AudioStreamWAV
	var gram_ok := gram_wav != null and gram_wav.mix_rate >= 44100 and gram_wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
	runner._assert(all_90_ok and keys_44k_ok and gram_ok,
		"v7.2 Pillar 5 Audio 91/91: %d/90 eager 44.1kHz WAVs loaded (keys=%s) + lazy amb_gramophone.wav 44.1kHz LOOP_FORWARD (%s)" % [AudioEngine.authored_audio_loaded_count, str(keys_44k_ok), str(gram_ok)])


