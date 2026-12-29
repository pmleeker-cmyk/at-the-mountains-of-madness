class_name TestPart5GuidedOpening
extends RefCounted
## Part 5: Guided Opening automated regression suite.
## Covers finishing all 10 steps (Study -> Lake's Camp -> Ruins), contextual prompt visibility,
## no-death protection until basics finish, skipping (start & mid-way), quitting partway &
## resuming via settings.cfg, replaying from Settings, returning-player default skip,
## save compatibility, and live keyboard rebind + gamepad button prompts.


static func _wipe_dir(dir_path: String) -> void:
	var abs_dir := ProjectSettings.globalize_path(dir_path)
	if DirAccess.dir_exists_absolute(abs_dir):
		for f in DirAccess.get_files_at(abs_dir):
			DirAccess.remove_absolute(abs_dir.path_join(f))
	DirAccess.make_dir_recursive_absolute(abs_dir)


static func run(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	var p5_dir := sandbox_dir.trim_suffix("/") + "_part5_guided"
	_wipe_dir(p5_dir)

	# 1. First-time player defaults to active Guided Opening at step 'move' and Title offers Skip
	GameState.set_storage_dir(p5_dir)
	GameState.load_settings()
	main.return_to_title_screen()
	var fresh_ok := (
		GameState.tutorial_status == "active"
		and GameState.tutorial_step == "move"
		and GameState.is_tutorial_active()
		and main.modals.title._btn_tut_guided != null
		and main.modals.title._btn_tut_skip != null
	)
	runner._assert(fresh_ok,
		"Part 5 Fresh Start: Brand-new player starts with active Guided Opening at 'move' and Title Screen offers Guided/Skip")

	# 2. Live keyboard rebind & gamepad button prompts (Dyer's voice, one short sentence each)
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.hud.refresh()
	var move_prompt_kb := GameState.get_tutorial_prompt()
	GameState.using_controller = true
	var move_prompt_pad := GameState.get_tutorial_prompt()
	GameState.using_controller = false
	GameState.set_tutorial_step("use", false)
	GameState.rebind_action_key("interact", KEY_G, false)
	var use_prompt_rebound := GameState.get_tutorial_prompt()
	GameState.reset_default_keybinds()
	GameState.set_tutorial_step("move", false)
	var all_short_single_sentence := true
	for sid in GuidedOpening.STEP_ORDER:
		if sid == "done":
			continue
		var raw := GuidedOpening.raw_prompt(sid)
		if raw.is_empty() or raw.length() > 92 or raw.contains("\n"):
			all_short_single_sentence = false
	var bindings_ok := (
		move_prompt_kb.contains("[A]") and move_prompt_kb.contains("[D]")
		and move_prompt_pad.contains("[LEFT STICK]")
		and use_prompt_rebound.contains("[G]")
		and all_short_single_sentence
	)
	runner._assert(bindings_ok,
		"Part 5 Dyer Voice & Live Bindings: All 10 prompts are short single sentences reflecting keyboard rebinds ([G]) and gamepad ([LEFT STICK])")

	# 3. End-to-end completion across all 10 steps (Study -> Lake's Camp -> Ruins) + contextual visibility
	GameState.replay_tutorial(true)
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.hud._thought_timer = 0.0
	main.hud.refresh()
	var s1_move_shown := main.hud._tutorial_panel.visible and GameState.tutorial_step == "move"
	GameState.note_tutorial_move(1.5)
	var s2_use := GameState.tutorial_step == "use" and GameState.get_tutorial_prompt().contains("[E]")
	# Perform 'use' on a Study hotspot
	var study_h := {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "lead_antarctica":
			study_h = h
			break
	if not study_h.is_empty():
		main.interactions.interact(study_h)
		main.modals.dialog.close_log()
	else:
		GameState.note_tutorial_use()
	var s3_journal := GameState.tutorial_step == "journal" and GameState.get_tutorial_prompt().contains("[TAB]")
	main.modals.journal.toggle_journal(true)
	main.modals.journal.toggle_journal(false)
	# Once Journal clears in Study, prompt stays quiet on Campus until Lake's Camp!
	var quiet_after_study := GameState.tutorial_step == "jump" and GameState.get_tutorial_prompt() == ""

	# Continue into Lake's Camp (Chapter I)
	main.launch_antarctic_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.hud._thought_timer = 0.0
	main.hud.refresh()
	var s4_jump_shown := GameState.tutorial_step == "jump" and main.hud._tutorial_panel.visible and GameState.get_tutorial_prompt().contains("[W]")
	GameState.player_grounded = true
	main.player.trigger_jump()
	var s5_dash := GameState.tutorial_step == "dash" and GameState.get_tutorial_prompt().contains("[SPACE]")
	GameState.player_grounded = true
	GameState.dash_cd = 0.0
	main.player._trigger_dash()
	var s6_lamp := GameState.tutorial_step == "lamp" and GameState.get_tutorial_prompt().contains("[L]")
	GameState.note_tutorial_lamp()
	var s7_warmth := GameState.tutorial_step == "warmth_sanity" and GameState.get_tutorial_prompt().contains("[E]")
	# Use camp stove to clear warmth_sanity
	var stove_h := {}
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == "stove":
			stove_h = h
			break
	if not stove_h.is_empty():
		GameState.player_x = float(stove_h["x"])
		main.interactions.interact(stove_h)
		main.modals.dialog.close_log()
	else:
		GameState.note_tutorial_warmth_sanity()

	# Contextual visibility: noise prompt waits until moving out from stove/camp
	GameState.player_x = 4.6
	GameState.echo = 0.0
	var noise_hidden_at_stove := GameState.tutorial_step == "noise" and GameState.get_tutorial_prompt() == ""
	GameState.player_x = 14.0
	var s8_noise_shown := GameState.get_tutorial_prompt().contains("[SHIFT]")
	GameState.sneaking = true
	GameState.note_tutorial_noise(0.8)
	GameState.sneaking = false

	# Contextual visibility: hiding prompt waits until near ruins/alcove
	GameState.player_x = 14.0
	GameState.hidden = false
	GameState.hidden_full = false
	var hide_hidden_in_snow := GameState.tutorial_step == "hiding" and GameState.get_tutorial_prompt() == ""
	GameState.player_x = GameState.ruins_start_x + 3.2
	var s9_hide_shown := GameState.get_tutorial_prompt().contains("[L]")
	GameState.hidden_full = true
	GameState.note_tutorial_hiding()
	GameState.hidden_full = false

	# Flares step finishes the tutorial
	var s10_flare_shown := GameState.tutorial_step == "flares" and GameState.get_tutorial_prompt().contains("[F]")
	GameState.flares = maxi(GameState.flares, 2)
	main.player.begin_aim("flare")
	main.player.release_aimed_throw()
	main.hud.refresh()
	var finished_ok := (
		s1_move_shown and s2_use and s3_journal and quiet_after_study
		and s4_jump_shown and s5_dash and s6_lamp and s7_warmth
		and noise_hidden_at_stove and s8_noise_shown
		and hide_hidden_in_snow and s9_hide_shown
		and s10_flare_shown
		and GameState.tutorial_status == "completed"
		and GameState.tutorial_step == "done"
		and not GameState.is_tutorial_active()
		and not main.hud._tutorial_panel.visible
	)
	runner._assert(finished_ok,
		"Part 5 Finishing Flow: All 10 steps (move->use->journal->jump->dash->lamp->warmth_sanity->noise->hiding->flares) show only when needed and clear cleanly on action")

	# 4. No-death protection while basics are active, normal death once finished/skipped
	GameState.replay_tutorial(true)
	GameState.set_tutorial_step("lamp", true)
	GameState.ended = false
	GameState.started = true
	GameState.invuln = 0.0
	GameState.heat = 5.0
	GameState.sanity = 5.0
	GameState.take_damage(200.0, 200.0, "SHOGGOTH!", GameState.player_x + 1.0)
	var survived_damage := (not GameState.ended) and GameState.heat >= 18.0 and GameState.sanity >= 18.0
	GameState.heat = 0.0
	GameState.sanity = 0.0
	var vitals_blocked := not GameState.check_vitals() and (not GameState.ended) and GameState.heat >= 18.0 and GameState.sanity >= 18.0
	# After completing/skipping: default recovers at checkpoint (Heat/Sanity >= 55); Permadeath ends run immediately
	GameState.skip_tutorial(true)
	GameState.equipped_companion = "none"
	GameState.checkpoint_x = 12.0
	GameState.player_x = 40.0
	GameState.shoggoth_x = 13.0
	GameState.mutators["permadeath"] = false
	GameState.heat = 0.0
	GameState.sanity = 10.0
	var respawn_ok := (not GameState.check_vitals()) and (not GameState.ended) and GameState.heat >= 55.0 and GameState.sanity >= 55.0 and is_equal_approx(GameState.player_x, 12.0) and absf(GameState.shoggoth_x - GameState.player_x) >= 15.0
	GameState.mutators["permadeath"] = true
	GameState.heat = 0.0
	var dies_after_skip := GameState.check_vitals() and GameState.ended
	GameState.mutators["permadeath"] = false
	GameState.ended = false
	GameState.heat = 100.0
	GameState.sanity = 100.0
	runner._assert(survived_damage and vitals_blocked and respawn_ok and dies_after_skip,
		"Part 5 No-Death Protection: Dyer cannot die while basics are taught; after skip, default recovers at checkpoint and Permadeath ends the run")

	# 5. Quitting partway saves progress in settings.cfg (NOT save_run.json) and resumes exact step
	GameState.replay_tutorial(true)
	GameState.set_tutorial_step("dash", true)
	GameState.save_run("Part 5 Mid-Tutorial Checkpoint")
	var raw_save := FileAccess.get_file_as_string(GameState.save_run_path)
	var save_clean := (not raw_save.contains("tutorial_status")) and (not raw_save.contains("tutorial_step"))
	# Simulate full quit & relaunch
	GameState.set_storage_dir(p5_dir)
	GameState.load_settings()
	var resumed_midway_ok := GameState.tutorial_status == "active" and GameState.tutorial_step == "dash" and save_clean
	runner._assert(resumed_midway_ok,
		"Part 5 Quit Partway: Quitting at 'dash' resumes at 'dash' from settings.cfg without polluting save_run.json")

	# 6. Skipping (Title button & HUD Skip button) persists across reload
	main.return_to_title_screen()
	main.modals.title._btn_tut_skip.pressed.emit()
	GameState.set_storage_dir(p5_dir)
	GameState.load_settings()
	var skip_title_ok := GameState.tutorial_status == "skipped" and GameState.tutorial_step == "done" and not GameState.is_tutorial_active()

	# 7. Replaying from Settings resets tutorial and shows prompts again; HUD Skip cancels mid-run
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	main.modals.journal.open_settings_tab()
	main.modals.journal._replay_tutorial_btn.pressed.emit()
	main.modals.journal.toggle_journal(false)
	main.hud._thought_timer = 0.0
	main.hud.refresh()
	var replay_ok := GameState.tutorial_status == "active" and GameState.tutorial_step == "move" and main.hud._tutorial_panel.visible
	main.hud._tutorial_skip_btn.pressed.emit()
	var hud_skip_ok := GameState.tutorial_status == "skipped" and not main.hud._tutorial_panel.visible
	runner._assert(skip_title_ok and replay_ok and hud_skip_ok,
		"Part 5 Skip & Replay: Title Skip persists across reload, Settings 'Replay tutorial' restarts prompts, and HUD Skip dismisses mid-run")

	# 8. Returning players (existing save or archive without [tutorial] in settings.cfg) skip by default and existing saves still load cleanly
	var returning_dir := sandbox_dir.trim_suffix("/") + "_part5_returning"
	_wipe_dir(returning_dir)
	GameState.set_storage_dir(returning_dir)
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.save_run("Legacy Pre-Tutorial Save")
	# Delete settings.cfg so this looks like an existing player upgrading to Part 5
	var abs_cfg := ProjectSettings.globalize_path(GameState.settings_path)
	if FileAccess.file_exists(abs_cfg):
		DirAccess.remove_absolute(abs_cfg)
	GameState.set_storage_dir(returning_dir)
	GameState.load_settings()
	var returning_skipped := GameState.tutorial_status == "skipped" and GameState.tutorial_step == "done" and not GameState.is_tutorial_active()
	var legacy_save_loads := main.resume_saved_expedition() and GameState.chapter == 1
	runner._assert(returning_skipped and legacy_save_loads,
		"Part 5 Returning Players & Existing Saves: Existing saves without [tutorial] auto-skip the tutorial and load cleanly")

	# 9. Part 1: Ignoring tutorial in Chapter I (protected < 3m in ruins, Shoggoth held back, dies after 3m in ruins)
	GameState.set_storage_dir(p5_dir)
	GameState.replay_tutorial(true)
	GameState.build_expedition("81S-777", "standard")
	GameState.started = true
	GameState.ended = false
	GameState.equipped_companion = "none"
	GameState.chapter_transition_timer = 0.0
	main.rebuild_all()
	GameState.set_tutorial_step("jump", true)
	GameState.tutorial_ruins_time = 60.0
	GameState.player_x = GameState.ruins_start_x + 4.0
	GameState.shoggoth_x = GameState.player_x + 1.0
	GameState.shoggoth_windup = 0.0
	GameState.shoggoth_stun = 0.0
	var held_back_ok := GameState.is_shoggoth_held_back()
	var prev_h_hb := GameState.heat
	main.predators._update_shoggoth(0.05, true)
	var no_attack_while_held := is_equal_approx(GameState.heat, prev_h_hb) and GameState.shoggoth_windup == 0.0
	# After 3 minutes (180s) in ruins while ignoring tutorial, protection ends and lethal damage/vitals kill (under Permadeath)
	GameState.tutorial_ruins_time = 180.5
	var expired_ok := (not GameState.is_tutorial_death_protected()) and (not GameState.is_shoggoth_held_back())
	GameState.mutators["permadeath"] = true
	GameState.heat = 0.0
	var dies_after_3m := GameState.check_vitals() and GameState.ended
	GameState.mutators["permadeath"] = false
	GameState.ended = false
	GameState.heat = 100.0
	GameState.sanity = 100.0
	runner._assert(held_back_ok and no_attack_while_held and expired_ok and dies_after_3m,
		"Part 1 Ch. I Ignore Tutorial: Protected <180s in ruins with Shoggoth held back(%s/%s); expires at 180s and dies normally(%s/%s)" % [str(held_back_ok), str(no_attack_while_held), str(expired_ok), str(dies_after_3m)])

	# 10. Part 1: Ignoring tutorial in Chapters V-VIII never grants death protection
	var ch5_8_unprotected := true
	GameState.replay_tutorial(true)
	GameState.mutators["permadeath"] = true
	for ch_fn in ["enter_innsmouth_expedition", "enter_dunwich_expedition", "enter_hyperborea_expedition", "enter_stregoicavar_expedition"]:
		GameState.call(ch_fn)
		GameState.started = true
		GameState.ended = false
		GameState.equipped_companion = "none"
		if GameState.is_tutorial_death_protected():
			ch5_8_unprotected = false
		GameState.heat = 0.0
		if not (GameState.check_vitals() and GameState.ended):
			ch5_8_unprotected = false
		GameState.ended = false
		GameState.heat = 100.0
		GameState.sanity = 100.0
	GameState.mutators["permadeath"] = false
	runner._assert(ch5_8_unprotected,
		"Part 1 Ch. V-VIII Ignore Tutorial: Active tutorial never protects player from death in Chapters V, VI, VII, or VIII")

	# 11. Part 1: Out-of-order step credit & flare step safety net
	GameState.build_expedition("81S-777", "standard")
	GameState.started = true
	GameState.ended = false
	GameState.set_tutorial_step("jump", true)
	GameState.note_tutorial_lamp()
	GameState.note_tutorial_dash()
	var ooo_credited := GameState.is_tutorial_step_done("lamp") and GameState.is_tutorial_step_done("dash") and GameState.tutorial_step == "jump"
	GameState.note_tutorial_jump()
	var ooo_skipped := GameState.tutorial_step == "warmth_sanity"
	GameState.set_tutorial_step("flares", true)
	GameState.flares = 0
	GameState.ensure_tutorial_flare()
	var flare_granted := GameState.flares == 1 and GameState.tutorial_flare_gifted
	runner._assert(ooo_credited and ooo_skipped and flare_granted,
		"Part 1 Out-of-Order & Flare Net: Doing dash/lamp before jump credits them & skips ahead(%s/%s); 0 flares at flare step grants 1(%s)" % [str(ooo_credited), str(ooo_skipped), str(flare_granted)])

	# Restore clean test runner sandbox (tutorial skipped for any subsequent legacy assertions)
	GameState.set_storage_dir(sandbox_dir)
	GameState.load_settings()
	GameState.skip_tutorial(false)
	_wipe_dir(p5_dir)
	_wipe_dir(returning_dir)
