extends Node
## Captures Forward+ proof screenshots & High/Low frame-time benchmarks for Detective RPG Job 2:
## Mode "1080p" (run at --resolution 1920x1080):
##   - Faculty Lounge (no story text): lounge_high_1080p, lounge_low_1080p, lounge_320x180, lounge_gray_1080p, lounge_gray_320x180
##   - Orne Library (no story text):   library_high_1080p, library_low_1080p, library_320x180, library_gray_1080p, library_gray_320x180
##   - Logs pixel luminance stats (luma<16% must be <=35% on High & Low) and High/Low frame times per room.
## Mode "720p" (run at --resolution 1280x720):
##   - Non-spoiler Study repair shots: study_repair_trunk_720p, study_repair_door_720p
##   - SPOILER gameplay shots: spoiler_s1_free_conversation_720p, spoiler_s2_lounge_mercer_720p,
##                             spoiler_s2_show_clue_picker_720p, spoiler_s3_library_armitage_720p

const SANDBOX_DIR := "user://capture_rpg_job2_sandbox"
const DT := 1.0 / 30.0

var _main: MainGame
var _out_dir := "docs/screenshots/rpg-job-2-lounge-library"
var _mode := "1080p"


func _ready() -> void:
	call_deferred("_run")


func _settle(frames: int = 8) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _snap_img() -> Image:
	await _settle(6)
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _median_from_hist(hist: PackedInt32Array, total: int) -> int:
	var target := total / 2
	var acc := 0
	for i in range(256):
		acc += hist[i]
		if acc >= target:
			return i
	return 255


func _log_luminance_stats(img: Image, shot_name: String) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var hist_luma: PackedInt32Array = PackedInt32Array()
	var hist_val: PackedInt32Array = PackedInt32Array()
	hist_luma.resize(256)
	hist_val.resize(256)
	var total := w * h
	var dark_luma := 0
	var dark_val := 0
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var r8 := clampi(int(round(c.r * 255.0)), 0, 255)
			var g8 := clampi(int(round(c.g * 255.0)), 0, 255)
			var b8 := clampi(int(round(c.b * 255.0)), 0, 255)
			var l8 := clampi(int(round(c.r * 54.213 + c.g * 182.376 + c.b * 18.411)), 0, 255)
			var v8 := maxi(r8, maxi(g8, b8))
			hist_luma[l8] += 1
			hist_val[v8] += 1
			if l8 < 16:
				dark_luma += 1
			if v8 < 16:
				dark_val += 1
	print("[RPG_2_STATS] %s | luma<16=%.1f%% med=%d | val<16=%.1f%% med=%d" % [
		shot_name,
		100.0 * float(dark_luma) / float(maxi(1, total)), _median_from_hist(hist_luma, total),
		100.0 * float(dark_val) / float(maxi(1, total)), _median_from_hist(hist_val, total),
	])


func _save_img(img: Image, shot_name: String) -> void:
	var path := _out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("[RPG_2_SHOT] %s (%dx%d, renderer=%s)" % [path, img.get_width(), img.get_height(), RenderingServer.get_current_rendering_method()])
	_log_luminance_stats(img, shot_name)


func _to_grayscale(src: Image) -> Image:
	var out := src.duplicate() as Image
	if out.get_format() != Image.FORMAT_RGB8 and out.get_format() != Image.FORMAT_RGBA8:
		out.convert(Image.FORMAT_RGB8)
	var w := out.get_width()
	var h := out.get_height()
	for y in range(h):
		for x in range(w):
			var c := out.get_pixel(x, y)
			var l := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
			out.set_pixel(x, y, Color(l, l, l, c.a))
	return out


func _bench_frames(label: String, count: int = 8) -> float:
	await _settle(3)
	var t0 := Time.get_ticks_usec()
	for _i in range(count):
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
	var avg_ms := (float(Time.get_ticks_usec() - t0) / 1000.0) / float(count)
	print("[RPG_2_BENCH] %s: %.1f ms/frame avg over %d frames (%dx%d, %s)" % [
		label, avg_ms, count,
		get_viewport().size.x, get_viewport().size.y,
		RenderingServer.get_current_rendering_method(),
	])
	return avg_ms


func _capture_room_suite(room_prefix: String, room_id: String) -> void:
	# Snap to the room's fixed wide explore camera and hide dialogue so ZERO story text appears.
	var exp_cam := RpgStudyStage.camera_for_room_and_focus(room_id, "explore")
	_main.actors.set_rpg_camera_target(exp_cam["pos"] as Vector3, exp_cam["look_at"] as Vector3, float(exp_cam["fov"]), true)
	_main.rpg.ui._dialogue_layer.visible = false
	_main.rpg.ui._explore_layer.visible = true
	for entry in _main.rpg.ui._world_label_nodes.values():
		(entry["panel"] as Control).visible = false
	GameState.set_graphics_quality("high")
	for _i in range(12):
		_main.step_simulation(DT)

	var high_img := await _snap_img()
	_save_img(high_img, room_prefix + "_high_1080p")

	var small_img := high_img.duplicate() as Image
	small_img.resize(320, 180, Image.INTERPOLATE_LANCZOS)
	_save_img(small_img, room_prefix + "_320x180")

	var gray_img := _to_grayscale(high_img)
	_save_img(gray_img, room_prefix + "_gray_1080p")

	var gray_small := gray_img.duplicate() as Image
	gray_small.resize(320, 180, Image.INTERPOLATE_LANCZOS)
	_save_img(gray_small, room_prefix + "_gray_320x180")

	await _bench_frames(room_prefix.to_upper() + "_HIGH", 8)

	GameState.set_graphics_quality("low")
	for _i in range(10):
		_main.step_simulation(DT)
	var low_img := await _snap_img()
	_save_img(low_img, room_prefix + "_low_1080p")
	await _bench_frames(room_prefix.to_upper() + "_LOW", 8)

	GameState.set_graphics_quality("high")
	for _i in range(6):
		_main.step_simulation(DT)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	if args.size() > 1:
		_mode = args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	var abs_sb := ProjectSettings.globalize_path(SANDBOX_DIR)
	if DirAccess.dir_exists_absolute(abs_sb):
		for f in DirAccess.get_files_at(abs_sb):
			DirAccess.remove_absolute(abs_sb.path_join(f))
	GameState.set_storage_dir(SANDBOX_DIR)
	GameState.set_graphics_quality("high")

	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	await _settle(10)

	# Play honestly via real inputs through Study -> Desk Drawer (Clue A1) -> Letter -> S1-500 -> S2 Lounge -> S3 Library
	var pass_seed := TestRpgJob1Study._find_seed_for_check(3, 8, true)
	_main.rpg.state.set_dice_seed(pass_seed)
	_main.start_rpg_case(1, true)
	await _settle(6)
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	for _i in range(25):
		_main.step_simulation(DT)

	# Gain Clue A1 at desk drawer
	TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-030"))
	TestRpgJob1Study._send_action_key(_main, "interact")
	TestRpgJob1Study._choose_by_id(_main, "S1-041")
	TestRpgJob1Study._advance_until_explore_or_choices(_main)

	if _mode == "720p":
		# 1. Non-spoiler Study repair shot: trunk + glowing wall lamp globe + quiet bronze door plates + smooth header fade
		TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-031"))
		var trunk_cam := RpgStudyStage.camera_for_room_and_focus("study", "trunk")
		_main.actors.set_rpg_camera_target(trunk_cam["pos"] as Vector3, trunk_cam["look_at"] as Vector3, float(trunk_cam["fov"]), true)
		for _i in range(18):
			_main.step_simulation(DT)
		_main.rpg.ui._label_root.visible = false
		_main.rpg.ui._leader_canvas.visible = false
		_save_img(await _snap_img(), "study_repair_trunk_720p")
		_main.rpg.ui._label_root.visible = true
		_main.rpg.ui._leader_canvas.visible = true

		# Trigger letter -> Gedney open-door talking shot
		TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-033"))
		TestRpgJob1Study._send_action_key(_main, "interact")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		TestRpgJob1Study._choose_by_id(_main, "S1-130")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		for _i in range(50):
			_main.step_simulation(DT)

		# 2. Non-spoiler Study repair shot: open-door two-shot with smooth explore header fade (zero story text)
		_main.rpg.ui._dialogue_layer.visible = false
		_main.rpg.ui._explore_layer.visible = true
		for entry in _main.rpg.ui._world_label_nodes.values():
			(entry["panel"] as Control).visible = false
		for _i in range(8):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "study_repair_door_720p")

		# 3. SPOILER: Scene 1 free conversation (7 choices, clue mark, Show from journal, smooth dialogue header fade)
		_main.rpg.ui._explore_layer.visible = false
		_main.rpg.ui._dialogue_layer.visible = true
		_main.rpg.ui.sync_from_state(_main.rpg.state, _main.actors.camera)
		for _i in range(10):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "spoiler_s1_free_conversation_720p")

		# Advance into Scene 2 (Faculty Lounge)
		TestRpgJob1Study._choose_by_id(_main, "S1-505")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		TestRpgJob1Study._choose_by_id(_main, "S1-221")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		TestRpgJob1Study._complete_room_transition(_main)
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		for _i in range(50):
			_main.step_simulation(DT)

		# 4. Non-spoiler Faculty Lounge close-up: hearth fire (round embers) & former dean oil portrait (zero story text)
		var prev_lounge_cam := RpgStudyStage.camera_for_room_and_focus("lounge", "mercer")
		_main.rpg.ui._dialogue_layer.visible = false
		_main.rpg.ui._explore_layer.visible = false
		_main.actors.set_rpg_camera_target(Vector3(11.20, 2.38, 2.15), Vector3(11.0, 2.15, -2.70), 48.0, true)
		for _i in range(20):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "lounge_fire_portrait_720p")
		_main.actors.set_rpg_camera_target(prev_lounge_cam["pos"] as Vector3, prev_lounge_cam["look_at"] as Vector3, float(prev_lounge_cam["fov"]), true)
		_main.rpg.ui._dialogue_layer.visible = true
		_main.rpg.ui.sync_from_state(_main.rpg.state, _main.actors.camera)
		for _i in range(10):
			_main.step_simulation(DT)

		# 5. SPOILER: Scene 2 Faculty Lounge talk shot AFTER asking a question (S2-500) so the full answer + choices are visible
		TestRpgJob1Study._choose_by_id(_main, "S2-500")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		for _i in range(12):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "spoiler_s2_lounge_mercer_720p")

		# 6. SPOILER: Scene 2 Show Clue picker open
		TestRpgJob1Study._choose_by_id(_main, RpgState.SHOW_CLUE_CHOICE_ID)
		for _i in range(8):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "spoiler_s2_show_clue_picker_720p")
		TestRpgJob1Study._send_key(_main, KEY_ESCAPE)

		# Advance into Scene 3 (Orne Library) with Clue A2 gained so both clue marks appear
		TestRpgJob1Study._choose_by_id(_main, "S2-505")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		var comp_seed := TestRpgJob1Study._find_seed_for_check(_main.rpg.state.get_skill("composure"), 9, true)
		_main.rpg.state.set_dice_seed(comp_seed)
		TestRpgJob1Study._choose_by_id(_main, "S2-060")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		TestRpgJob1Study._complete_room_transition(_main)
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		for _i in range(50):
			_main.step_simulation(DT)

		# 7. Non-spoiler Orne Library close-up: reading table with two glowing green half-cylinder lamps & Gothic arch window behind (zero story text)
		var prev_lib_cam := RpgStudyStage.camera_for_room_and_focus("library", "armitage")
		_main.rpg.ui._dialogue_layer.visible = false
		_main.rpg.ui._explore_layer.visible = false
		_main.actors.set_rpg_camera_target(Vector3(15.65, 2.25, 1.15), Vector3(17.15, 1.75, -2.25), 46.0, true)
		for _i in range(20):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "library_reading_table_window_720p")
		_main.actors.set_rpg_camera_target(prev_lib_cam["pos"] as Vector3, prev_lib_cam["look_at"] as Vector3, float(prev_lib_cam["fov"]), true)
		_main.rpg.ui._dialogue_layer.visible = true
		_main.rpg.ui.sync_from_state(_main.rpg.state, _main.actors.camera)
		for _i in range(10):
			_main.step_simulation(DT)

		# 8. SPOILER: Scene 3 Orne Library talk shot AFTER asking a question (S3-500) so the full answer + whole choices + overflow cue are visible
		TestRpgJob1Study._choose_by_id(_main, "S3-500")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		for _i in range(12):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "spoiler_s3_library_armitage_720p")
	else:
		# 1080p clean room proof shots (NO story text!) + High/Low benchmarks for Lounge & Library
		TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-033"))
		TestRpgJob1Study._send_action_key(_main, "interact")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		TestRpgJob1Study._choose_by_id(_main, "S1-130")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		TestRpgJob1Study._choose_by_id(_main, "S1-505")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		TestRpgJob1Study._choose_by_id(_main, "S1-221")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		TestRpgJob1Study._complete_room_transition(_main)
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		await _capture_room_suite("lounge", "lounge")

		# Restore dialogue layer to advance cleanly into Scene 3 (Orne Library)
		_main.rpg.ui._explore_layer.visible = false
		_main.rpg.ui._dialogue_layer.visible = true
		_main.rpg.ui.sync_from_state(_main.rpg.state, _main.actors.camera)
		TestRpgJob1Study._choose_by_id(_main, "S2-505")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		TestRpgJob1Study._choose_by_id(_main, "S2-062")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		TestRpgJob1Study._complete_room_transition(_main)
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		await _capture_room_suite("library", "library")

	get_tree().quit(0)
