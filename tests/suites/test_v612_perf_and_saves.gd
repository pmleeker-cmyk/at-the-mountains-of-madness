class_name TestV612PerfAndSaves
extends RefCounted
## Modular verification suite for v6.12:
##   - AudioEngine compressed PCM cache & corrupt-cache fallback
##   - 120/144 Hz render-frame interpolation & teleport snapping
##   - SaveStore extraction & chapter build-vs-begin decoupling
##   - 3 independent journey save slots & Title Screen slot picker
##   - Defeat-ending scholar-profile clarity


static func run(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	runner._wipe_sandbox()
	GameState.set_storage_dir(sandbox_dir)

	# 1. AudioEngine compressed PCM cache round-trip & corrupt-cache fallback
	var cache_file := SaveStore.join_dir(sandbox_dir, "audio_test_cache.bin")
	var orig_count := AudioEngine._sfx_streams.size()
	var saved_cache := AudioEngine._save_audio_cache(cache_file)
	var saved_streams_backup := AudioEngine._sfx_streams.duplicate()
	AudioEngine._sfx_streams.clear()
	var t0 := Time.get_ticks_usec()
	var loaded_cache := AudioEngine._load_audio_cache(cache_file)
	var load_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var wind_wav := AudioEngine._sfx_streams.get("wind_loop", null) as AudioStreamWAV
	var sput_wav := AudioEngine._sfx_streams.get("carbide_sputter", null) as AudioStreamWAV
	var cache_ok := (
		saved_cache and loaded_cache
		and AudioEngine._sfx_streams.size() == orig_count
		and wind_wav != null and wind_wav.data.size() > 1000 and wind_wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and sput_wav != null and sput_wav.data.size() > 100
		and load_ms < 500.0
	)
	var bad_cache := SaveStore.join_dir(sandbox_dir, "audio_corrupt.bin")
	var bf := FileAccess.open(bad_cache, FileAccess.WRITE)
	if bf:
		bf.store_string("not-a-valid-compressed-cache")
		bf.close()
	var bad_rejected := not AudioEngine._load_audio_cache(bad_cache)
	if not loaded_cache:
		AudioEngine._sfx_streams = saved_streams_backup
	runner._assert(cache_ok and bad_rejected, "v6.12 Audio Cache: Compressed PCM cache round-trips all %d streams cleanly (%.1f ms) and rejects corrupt caches" % [orig_count, load_ms])

	# 2. 120/144 Hz Render-Frame Interpolation & Teleport Snapping
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.shake = 0.0
	main.actors.reset_render_interpolation()
	GameState.player_x = 10.0
	GameState.player_y = 0.0
	GameState.player_z = 0.0
	main.actors.sync_visuals(0.016, true)
	var cam_x0 := main.actors._curr_cam_pos.x
	GameState.player_x = 11.0
	main.actors.sync_visuals(0.016, true)
	var cam_x1 := main.actors._curr_cam_pos.x
	main.actors.apply_render_interpolation(0.5)
	var mid_dyer_ok := absf(main.actors.dyer_root.position.x - 10.5) < 0.02
	var mid_cam_ok := absf(main.actors.camera.position.x - (cam_x0 + cam_x1) * 0.5) < 0.02
	# Large jump (teleport / room switch) must snap cleanly without mid-air rubber-banding
	GameState.player_x = 40.0
	main.actors.sync_visuals(0.016, false)
	main.actors.apply_render_interpolation(0.5)
	var snap_ok := absf(main.actors.dyer_root.position.x - 40.0) < 0.02
	runner._assert(mid_dyer_ok and mid_cam_ok and snap_ok, "v6.12 Interpolation: Render-frame smoothing interpolates Dyer & camera between 60 Hz ticks and snaps on teleports")

	# 3. Structural Build-vs-Begin Decoupling: load_saved_run() never emits chapter_entered
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.research_xp = 315
	main.save_checkpoint("Chapter V: The Shadow Over Innsmouth")
	var emitted_during_load := [0]
	var spy := func(_ch: int) -> void: emitted_during_load[0] = int(emitted_during_load[0]) + 1
	GameState.chapter_entered.connect(spy)
	var load_ok := GameState.load_saved_run()
	GameState.chapter_entered.disconnect(spy)
	runner._assert(load_ok and int(emitted_during_load[0]) == 0 and GameState.chapter == 5 and GameState.research_xp == 315, "v6.12 Architecture: SaveStore.load_saved_run() rebuilds chapter layout cleanly with 0 chapter_entered signals")

	# 4. 3 Independent Journey Save Slots & Title Screen Slot Picker
	runner._wipe_sandbox()
	GameState.set_storage_dir(sandbox_dir)
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.campus_day = 2
	GameState.research_xp = 111
	main.save_and_return_to_title()
	var ts: TitleScreen = main.modals.title
	var slot1_tag_ok := ts._slot_btns.size() == 3 and ts._slot_btns[0].text.contains("CAMPUS") and ts._slot_btns[1].text.contains("EMPTY")
	# Switch to Slot II via UI button
	ts._slot_btns[1].pressed.emit()
	var slot2_empty_ok := GameState.active_save_slot == 2 and (not ts._btn_resume.visible) and GameState.save_run_path.ends_with("save_slot_2.json")
	# Start Chapter V in Slot II and save
	main.launch_innsmouth_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = 18.5
	GameState.research_xp = 222
	main.save_and_return_to_title()
	var both_tags_ok := ts._slot_btns[0].text.contains("CAMPUS") and ts._slot_btns[1].text.contains("CH. V") and ts._slot_btns[2].text.contains("EMPTY")
	# Switch back to Slot I and resume -> restores Campus + day 2 while preserving the newer shared scholar profile (222 XP)
	ts._slot_btns[0].pressed.emit()
	var res1_ok := main.resume_saved_expedition() and GameState.chapter == 0 and GameState.campus_day == 2 and GameState.research_xp == 222
	# Return to title, switch to Slot II and resume -> restores Ch. V + x=18.5 + 222 XP
	main.return_to_title_screen()
	ts._slot_btns[1].pressed.emit()
	var cfg_slot := ConfigFile.new()
	var slot_persisted := cfg_slot.load(GameState.settings_path) == OK and int(cfg_slot.get_value("game", "active_save_slot", 0)) == 2
	var res2_ok := main.resume_saved_expedition() and GameState.chapter == 5 and absf(GameState.player_x - 18.5) < 0.1 and GameState.research_xp == 222
	GameState.set_active_save_slot(1, true)
	runner._assert(slot1_tag_ok and slot2_empty_ok and both_tags_ok and res1_ok and res2_ok and slot_persisted, "v6.12 Multi-Slot Saves: 3 independent slots switch cleanly on Title Screen, persist active slot, and resume separate runs")

	# 5. Defeat ending transparently states scholar profile endures + save field classification intact
	GameState.ended = false
	GameState.trigger_ending("cold", "FROZEN IN SILENCE", "Exposure test.")
	var ledger_txt := ""
	for lbl in main.modals.ending._end_ledger.find_children("*", "Label", true, false):
		ledger_txt += (lbl as Label).text + " "
	var defeat_note_ok := ledger_txt.contains("XP, skills & gear endure at Miskatonic")
	var classified_ok := GameState.get_unclassified_save_fields().is_empty()
	runner._assert(defeat_note_ok and classified_ok, "v6.12 Polish: Defeat ending clarifies enduring scholar profile and all GameState vars remain save-classified")

	# 6. Shared Scholar Profile Protection across Save Slots:
	# Save an older Slot II -> win in Slot I with high XP/skills/gear -> load older Slot II -> die -> relaunch -> zero progress lost
	runner._wipe_sandbox()
	GameState.set_storage_dir(sandbox_dir)
	GameState.set_active_save_slot(2, true)
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.research_xp = 25
	GameState.research_xp_total = 25
	GameState.scholar_skills["occultism"] = 1
	GameState.scholar_skills["fieldcraft"] = 1
	GameState.gear_tiers["pick"] = 1
	GameState.gear_tiers["lamp"] = 1
	main.save_and_return_to_title()

	# Switch to Slot I, advance XP, skills, and gear, and win
	GameState.set_active_save_slot(1, true)
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.research_xp = 480
	GameState.research_xp_total = 720
	GameState.scholar_skills["occultism"] = 3
	GameState.scholar_skills["fieldcraft"] = 3
	GameState.gear_tiers["pick"] = 3
	GameState.gear_tiers["lamp"] = 2
	GameState.ended = false
	GameState.trigger_ending("escape", "EXPEDITION SURVIVOR", "Won in Slot I.")
	var won_xp := GameState.research_xp
	var won_xp_total := GameState.research_xp_total

	# Load the older Slot II -> shared scholar profile must override Slot II's stale XP/skills/gear
	GameState.set_active_save_slot(2, true)
	var loaded_older_ok := main.resume_saved_expedition()
	var override_on_load_ok := (
		loaded_older_ok
		and GameState.research_xp == won_xp
		and GameState.research_xp_total == won_xp_total
		and int(GameState.scholar_skills.get("occultism", 0)) == 3
		and int(GameState.scholar_skills.get("fieldcraft", 0)) == 3
		and int(GameState.gear_tiers.get("pick", 0)) == 3
		and int(GameState.gear_tiers.get("lamp", 0)) == 2
	)
	# Die in Slot II
	GameState.ended = false
	GameState.trigger_ending("cold", "FROZEN IN SILENCE", "Died in older Slot II.")
	# Simulate full relaunch from disk
	GameState.set_storage_dir(sandbox_dir)
	var reloaded_profile_ok := GameState.load_scholar_profile()
	var no_loss_after_relaunch := (
		reloaded_profile_ok
		and GameState.research_xp >= won_xp
		and GameState.research_xp_total >= won_xp_total
		and int(GameState.scholar_skills.get("occultism", 0)) == 3
		and int(GameState.scholar_skills.get("fieldcraft", 0)) == 3
		and int(GameState.gear_tiers.get("pick", 0)) == 3
		and int(GameState.gear_tiers.get("lamp", 0)) == 2
	)
	GameState.set_active_save_slot(1, true)
	runner._assert(override_on_load_ok and no_loss_after_relaunch,
		"Part 1 Save Slot Protection: Winning in Slot I, loading older Slot II, dying, and relaunching preserves all XP (%d), skills, and gear" % GameState.research_xp)
