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
	GameState.build_expedition("81S-777", "standard")
	GameState.started = true
	GameState.ended = false
	GameState.chapter_transition_timer = 0.0
	GameState.heat = 100.0
	GameState.sanity = 100.0
	GameState.echo = 0.0
	GameState.insight = 0.0
	GameState.frost_buffer_timer = 0.0
	GameState.gust_intensity = 0.0
	main.rebuild_all()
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
