extends Node
## Deterministic Stage 2 screenshot harness: captures Title Screen, Campus Study,
## Caseboard, Settings, Antarctica Camp, and Antarctica Ruins Threat at identical
## positions and resolutions (1280x720 & 1920x1080) in both Forward+ and gl_compatibility.

const SANDBOX_DIR := "user://capture_stage2_sandbox"

var _main: MainGame
var _out_dir := "user://stage2_shots"


func _ready() -> void:
	call_deferred("_run")


func _wipe_dir(path: String) -> void:
	var abs_p := ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(abs_p):
		return
	var d := DirAccess.open(abs_p)
	if d == null:
		return
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if not d.current_is_dir():
			d.remove(fn)
		fn = d.get_next()
	d.list_dir_end()


func _snap(shot_name: String, settle_frames: int = 2) -> void:
	for _i in range(settle_frames):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("[STAGE2_SHOT] %s (%dx%d, renderer=%s)" % [shot_name, img.get_width(), img.get_height(), RenderingServer.get_current_rendering_method()])


func _step_sim(steps: int = 8) -> void:
	GameState.chapter_transition_timer = 0.0
	if _main.modals != null and _main.modals.chapter_card != null:
		_main.modals.chapter_card.hide_chapter_card()
	if _main.get("_room_fade") != null:
		var rf: Control = _main.get("_room_fade")
		rf.visible = false
		rf.modulate.a = 0.0
	for _i in range(steps):
		GameState.invuln = 99.0
		_main.step_simulation(0.05)
	if _main.actors != null:
		_main.actors.snap_camera()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	var only_shot := String(args[1]) if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	# Fresh brand-new player directory so Stage 2 defaults to Guided first-game flow
	var sbox := "%s_%d" % [SANDBOX_DIR, OS.get_process_id()]
	_wipe_dir(sbox)
	GameState.set_storage_dir(sbox)

	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	for _i in range(4):
		await get_tree().process_frame

	# 1. Title screen on a fresh first game
	if only_shot == "" or only_shot == "s2_title":
		_main.modals.title.show_title()
		await _snap("s2_title", 2)

	# 2. Campus Study right after beginning a fresh term
	if only_shot == "" or only_shot in ["s2_campus_study", "s2_caseboard", "s2_settings"]:
		_main.start_miskatonic_campus(true)
		GameState.player_x = 12.4
		GameState.player_y = 0.0
		GameState.player_z = 0.0
		GameState.player_dir = 1
		_step_sim(6)
		if only_shot == "" or only_shot == "s2_campus_study":
			await _snap("s2_campus_study", 2)

		# 3. Journal Caseboard in Campus (tab 4)
		if only_shot == "" or only_shot == "s2_caseboard":
			_main.modals.journal.toggle_journal(true)
			_main.modals.journal.select_journal_tab(4)
			await _snap("s2_caseboard", 2)

		# 4. Journal Controls & Settings tab
		if only_shot == "" or only_shot == "s2_settings":
			if not GameState.journal_open:
				_main.modals.journal.toggle_journal(true)
			_main.modals.journal.select_journal_tab(JournalScreen.CONTROLS_TAB)
			await _snap("s2_settings", 2)
		if GameState.journal_open:
			_main.modals.journal.toggle_journal(false)

	# 5. Antarctica Lake's Camp beside the stove (progressive HUD + stove step)
	if only_shot == "" or only_shot in ["s2_ant_camp", "s2_ant_ruins_threat"]:
		GameState.build_expedition("81S-777", "standard")
		_main.rebuild_all()
		_main.start_expedition()
		if only_shot == "" or only_shot == "s2_ant_camp":
			GameState.player_x = GameState.stove_x + 1.4
			GameState.player_y = 0.0
			GameState.player_z = 0.0
			GameState.player_dir = -1
			GameState.heat = 74.0
			GameState.sanity = 100.0
			GameState.shoggoth_stun = 99.0
			_step_sim(6)
			await _snap("s2_ant_camp", 2)

		# 6. Antarctica Ruins beside the first alcove with first threat approaching
		if only_shot == "" or only_shot == "s2_ant_ruins_threat":
			var alc_x := float(GameState.alcoves[0]["x"]) if GameState.alcoves.size() > 0 else GameState.ruins_start_x + 4.0
			GameState.player_x = alc_x
			GameState.player_y = 0.0
			GameState.player_z = 0.0
			GameState.player_dir = 1
			GameState.has_pickaxe = true
			GameState.murals_decoded["mural_1"] = true
			if GameState.has_method("advance_guide_to_step"):
				GameState.call("advance_guide_to_step", "ant_noise_hide")
			GameState.shoggoth_stun = 0.0
			GameState.shoggoth_x = alc_x + 6.5
			GameState.shoggoth_state = "HUNT"
			_step_sim(4)
			await _snap("s2_ant_ruins_threat", 2)

	_wipe_dir(sbox)
	print("[STAGE2_DONE] dir=%s" % _out_dir)
	get_tree().quit(0)
