class_name TestStage2GuidedOpening
extends RefCounted
## Verification suite for Stage 2 (A Guided Opening):
##   1. First-game default ("Guided") vs existing-player auto-complete & Title controls
##   2. Instruction brevity (<= 12 words) & live keybind/gamepad text (zero hard-coded keys)
##   3. Action-only clearing (never on a timer) & 20-second stuck hint in Dyer's voice
##   4. Campus required leads (telegram + one library clue), optional preps & Caseboard Antarctica-first + "Later" confirm
##   5. End-to-end completion across Campus -> Antarctica, progressive HUD reveal + real danger override, safe threat practice
##   6. Quitting halfway resumes from settings.cfg and NEVER writes tutorial progress into save_run.json
##   7. Skipping at any time and replaying from Settings


static func run(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	# --- 1. Fresh player default vs existing player auto-complete & Title UI ---
	runner._wipe_sandbox()
	GameState.chapter = 0
	GameState.set_storage_dir(sandbox_dir)
	var fresh_ok := GameState.is_guided_active() and GameState.guide_mode == "guided" and (not GameState.guide_completed) and GameState.guide_step == "campus_move"
	main.modals.title.show_title()
	var t_guided: Button = main.modals.title._btn_guide_on
	var t_skip: Button = main.modals.title._btn_guide_off
	var title_ui_ok := t_guided != null and t_skip != null and t_guided.focus_mode == Control.FOCUS_ALL and t_skip.focus_mode == Control.FOCUS_ALL
	if title_ui_ok:
		t_skip.pressed.emit()
		var switched_skip := (not GameState.is_guided_active()) and GameState.guide_mode == "free"
		t_guided.pressed.emit()
		var switched_guided := GameState.is_guided_active() and GameState.guide_mode == "guided"
		title_ui_ok = switched_skip and switched_guided
	main.modals.title.hide_title()
	runner._assert(fresh_ok and title_ui_ok,
		"Stage 2 Title & Fresh Default: New player starts Guided (step=%s) with focusable Guided / I know the way toggle" % GameState.guide_step)

	# Existing player detection: archive.json or save_run.json present without settings.cfg auto-completes guide
	runner._wipe_sandbox()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(sandbox_dir))
	var arch_f := FileAccess.open(sandbox_dir.path_join("archive.json"), FileAccess.WRITE)
	arch_f.store_string("{\"runs\":1}")
	arch_f.close()
	GameState.set_storage_dir(sandbox_dir)
	GameState.load_settings()
	var existing_ok := GameState.guide_completed and (not GameState.is_guided_active())
	runner._assert(existing_ok,
		"Stage 2 Existing Player: Pre-existing archive/save history automatically marks Guided Opening completed")

	# Reset to clean brand-new player for remaining Stage 2 tests
	runner._wipe_sandbox()
	GameState.set_storage_dir(sandbox_dir)
	GameState.load_settings()

	# --- 2. Word count <= 12 & live bindings (keyboard custom rebind + gamepad) ---
	var max_words := 0
	var over_step := ""
	for sid in GuidedOpening.STEPS.keys():
		var wc := GuidedOpening.instruction_word_count(String(sid))
		if wc > max_words:
			max_words = wc
		if wc > 12:
			over_step = "%s(%d)" % [sid, wc]
	main.start_miskatonic_campus(true)
	GameState.advance_guide_to_step("campus_telegram", false)
	GameState.rebind_action_key("interact", KEY_J, false)
	var rebind_txt := String(GameState.get_active_guide_prompt().get("text", ""))
	var rebind_ok := rebind_txt.contains("[J]") and not rebind_txt.contains("[E]")
	GameState.reset_default_keybinds()
	GameState.using_controller = true
	GameState.advance_guide_to_step("campus_journal", false)
	var pad_txt := String(GameState.get_active_guide_prompt().get("text", ""))
	var pad_ok := (not pad_txt.contains("[TAB]")) and pad_txt.contains("[")
	GameState.using_controller = false
	runner._assert(over_step == "" and rebind_ok and pad_ok,
		"Stage 2 Prompts & Bindings: Max instruction length %d<=12 words, custom keybind reflected ('%s'), gamepad binding reflected ('%s')" % [max_words, rebind_txt, pad_txt])

	# --- 3. Never clears on a timer + 20-second stuck hint in Dyer's voice ---
	GameState.replay_guided_opening()
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	GameState.tick_guided_opening(15.0)
	var still_before_20 := GameState.guide_step == "campus_move" and (not GameState.guide_hint_shown)
	GameState.tick_guided_opening(5.5)
	var gp_stuck := GameState.get_active_guide_prompt()
	var stuck_hint_ok := GameState.guide_step == "campus_move" and bool(gp_stuck.get("show_hint", false)) and String(gp_stuck.get("hint", "")).begins_with("Dyer: \"")
	GameState.player_x += 2.4
	GameState.tick_guided_opening(0.05)
	var cleared_by_action := GameState.guide_step == "campus_telegram" and (not GameState.guide_hint_shown) and GameState.guide_stuck_timer == 0.0
	runner._assert(still_before_20 and stuck_hint_ok and cleared_by_action,
		"Stage 2 Stuck Hint & Action Clear: Step stays until action, reveals Dyer hint after 20s, and resets cleanly when performed")

	# --- 4. Campus leads (telegram + 1 library clue), optional preps, Caseboard Antarctica-first & Later confirm ---
	var lead_tel := GameState.next_campus_lead()
	var req_tel_ok := String(lead_tel.get("kind", "")) == "lead_antarctica" and (not bool(lead_tel.get("optional", true)))
	GameState.campus_clues["telegram_read"] = true
	GameState.tick_guided_opening(0.05)
	var moved_to_journal := GameState.guide_step == "campus_journal"
	# Open Journal -> Caseboard tab
	main.modals.journal.toggle_journal(true)
	var moved_to_lib := GameState.guide_step == "campus_library_clue"
	main.modals.journal.select_journal_tab(4)
	var default_ant_ok := main.modals.journal._caseboard_selected_pin == "antarctica"
	# Picking a Later destination opens confirmation instead of departing immediately
	main.modals.journal.depart_from_caseboard_pin("dunwich", false)
	var confirm_later_ok := main.modals.journal.is_caseboard_confirm_open() and GameState.chapter == 0
	main.modals.journal.toggle_journal(false)
	# Study door while missing library clue gates departure with required-leads message
	main.interactions._open_autumn_casebook("TEST DOOR", "Body")
	var gate_blocked_ok := main.modals.dialog.is_open() and main.modals.dialog._log_body.text.contains("Orne Library")
	main.modals.dialog.close_log()
	# Complete one library clue -> departure ready & remaining leads marked Optional preparation with rewards
	GameState.campus_clues["call_slip"] = true
	GameState.tick_guided_opening(0.05)
	var dep_ready_ok := GameState.is_campus_departure_ready() and GameState.guide_step == "campus_depart"
	var opt_lead := GameState.next_campus_lead()
	var opt_obj := String(GameState.current_objective().get("text", ""))
	var opt_marked_ok := bool(opt_lead.get("optional", false)) and String(opt_lead.get("reward", "")) != "" and opt_obj.begins_with("Optional preparation:")
	runner._assert(req_tel_ok and moved_to_journal and moved_to_lib and default_ant_ok and confirm_later_ok and gate_blocked_ok and dep_ready_ok and opt_marked_ok,
		"Stage 2 Campus & Caseboard: Requires telegram + 1 library clue, marks optional preps with rewards, defaults Caseboard to Antarctica, and confirms Later destinations")

	# --- 5. Antarctica guided progression, progressive HUD reveal + real danger override, safe threat practice ---
	main.launch_antarctic_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.tick_guided_opening(0.05)
	main.hud.refresh()
	var ant_start_ok := GameState.guide_step == "ant_stove"
	var prog_hide_ok := GameState.is_hud_revealed("heat") and (not GameState.is_hud_revealed("sanity")) and (not GameState.is_hud_revealed("flares")) and (not GameState.is_hud_revealed("lamp"))
	# Real danger NEVER hidden
	GameState.sanity = 42.0
	GameState.echo = 48.0
	var danger_override_ok := GameState.is_hud_revealed("sanity") and GameState.is_hud_revealed("echo")
	GameState.sanity = 100.0
	GameState.echo = 0.0
	# Step 1: Stove
	GameState.notify_guide_action("stove")
	var step_ice_ok := GameState.guide_step == "ant_thin_ice"
	# Step 2: Thin ice (creep near first crevasse)
	if not GameState.crevasses.is_empty():
		GameState.player_x = float(GameState.crevasses[0]["x"]) - 0.5
	else:
		GameState.player_x = GameState.stove_x + 18.0
	GameState.sneaking = true
	GameState.tick_guided_opening(0.05)
	GameState.sneaking = false
	var step_pick_ok := GameState.guide_step == "ant_ice_pick"
	# Step 3: Ice pick + swing
	GameState.has_pickaxe = true
	GameState.swing_cd = 0.0
	main.tools._swing_pick()
	var step_mural_ok := GameState.guide_step == "ant_mural"
	# Step 4: Mural decoded
	GameState.murals_decoded["mural_1"] = true
	GameState.notify_guide_action("mural_decoded")
	var step_lamp_ok := GameState.guide_step == "ant_lamp_sanity" and GameState.is_hud_revealed("lamp") and GameState.is_hud_revealed("sanity")
	# Step 5: Lamp toggle
	GameState.notify_guide_action("lamp_toggle")
	var step_hide_ok := GameState.guide_step == "ant_noise_hide" and GameState.is_guide_safe_threat() and GameState.is_hud_revealed("echo")
	# Safe threat practice: Shoggoth approaches visibly without winding up, lunging, or damaging Dyer
	var alc_x := float(GameState.alcoves[0]["x"]) if GameState.alcoves.size() > 0 else GameState.ruins_start_x + 5.0
	GameState.player_x = alc_x
	GameState.player_y = 0.0
	GameState.hidden_full = false
	GameState.invuln = 0.0
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_x = alc_x + 2.0
	GameState.shoggoth_lunge_cd = 0.0
	var hp_before := GameState.heat
	var san_before := GameState.sanity
	for _i in range(20):
		main.predators._update_shoggoth(0.05, true)
	var safe_threat_ok := GameState.shoggoth_windup == 0.0 and GameState.shoggoth_lunging == 0.0 and is_equal_approx(GameState.heat, hp_before) and is_equal_approx(GameState.sanity, san_before) and absf(GameState.shoggoth_x - GameState.player_x) >= 3.5
	# Hide in alcove -> moves to ant_flare
	GameState.hidden_full = true
	GameState.tick_guided_opening(0.05)
	GameState.hidden_full = false
	var step_flare_ok := GameState.guide_step == "ant_flare" and GameState.is_hud_revealed("flares") and GameState.is_guide_safe_threat()
	# Throw flare -> completes Guided Opening & cleanly stuns practice Shoggoth
	GameState.flares = maxi(2, GameState.flares)
	main.player.begin_aim("flare")
	main.player.release_aimed_throw()
	var completed_ok := GameState.guide_completed and GameState.guide_step == "done" and (not GameState.is_guided_active()) and (not GameState.is_guide_safe_threat()) and GameState.shoggoth_stun > 0.0
	runner._assert(ant_start_ok and prog_hide_ok and danger_override_ok and step_ice_ok and step_pick_ok and step_mural_ok and step_lamp_ok and step_hide_ok and safe_threat_ok and step_flare_ok and completed_ok,
		"Stage 2 Full Antarctica Completion: Stove -> thin ice -> pick -> mural -> lamp -> safe hide -> flare completes cleanly with progressive HUD & danger overrides")

	# --- 6. Quitting halfway persists in settings.cfg and NEVER in save_run.json ---
	GameState.replay_guided_opening()
	GameState.advance_guide_to_step("ant_ice_pick", true)
	GameState.save_run("Halfway Test")
	var raw_save := FileAccess.get_file_as_string(sandbox_dir.path_join("save_run.json"))
	var save_clean_ok := (not raw_save.contains("guide_step")) and (not raw_save.contains("guide_completed")) and (not raw_save.contains("guide_mode"))
	# Simulate quit & relaunch by scrambling in-memory guide state and reloading settings.cfg
	GameState.guide_step = "campus_move"
	GameState.guide_completed = true
	GameState.guide_hud_unlocked.clear()
	GameState.load_settings()
	var resume_halfway_ok := (not GameState.guide_completed) and GameState.is_guided_active() and GameState.guide_step == "ant_ice_pick" and GameState.is_hud_revealed("heat") and (not GameState.is_hud_revealed("flares"))
	runner._assert(save_clean_ok and resume_halfway_ok,
		"Stage 2 Quit Halfway: Tutorial progress resumes from settings.cfg (step=%s) and is absent from save_run.json" % GameState.guide_step)

	# --- 7. Skipping at any time & Replaying from Settings ---
	main.hud._guide_skip_btn.pressed.emit()
	var skipped_ok := GameState.guide_completed and (not GameState.is_guided_active()) and GameState.is_hud_revealed("flares") and GameState.is_hud_revealed("pack_all")
	# Verify skip persisted to settings.cfg
	GameState.guide_completed = false
	GameState.load_settings()
	var skip_persisted_ok := GameState.guide_completed and (not GameState.is_guided_active())
	# Verify Settings UI buttons exist and Replay restarts Guided Opening
	main.modals.journal.toggle_journal(true)
	main.modals.journal.select_journal_tab(JournalScreen.CONTROLS_TAB)
	var s_replay: Button = main.modals.journal._guide_replay_btn
	var s_skip: Button = main.modals.journal._guide_skip_btn
	var settings_btns_ok := s_replay != null and s_skip != null and s_replay.focus_mode == Control.FOCUS_ALL and s_skip.focus_mode == Control.FOCUS_ALL
	if settings_btns_ok:
		s_replay.pressed.emit()
	var replayed_ok := (not GameState.guide_completed) and GameState.is_guided_active() and GameState.guide_step == "ant_stove"
	main.modals.journal.toggle_journal(false)
	# Leave guide completed cleanly for teardown
	GameState.skip_guided_opening()
	runner._assert(skipped_ok and skip_persisted_ok and settings_btns_ok and replayed_ok,
		"Stage 2 Skip & Replay: Skipping from HUD persists in settings.cfg, unlocks full HUD, and Settings Replay restarts Guided Opening cleanly")
