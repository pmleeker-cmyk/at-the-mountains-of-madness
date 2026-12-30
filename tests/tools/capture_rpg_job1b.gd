extends Node
## Captures Forward+ proof screenshots & High/Low/GI benchmarks for Detective RPG Job 1B:
## Mode "1080p":
##   - after_study_1080p.png (High, real-time SSIL, no story text)
##   - after_study_320x180.png, after_study_gray_1080p.png, after_study_gray_320x180.png
##   - gi_baked_voxelgi_1080p.png (Baked VoxelGI A/B comparison)
##   - after_study_low_1080p.png (Low setting, no story text)
##   - Prints frame-time benchmarks for High (Real-time SSIL), Baked (VoxelGI), and Low.
## Mode "720p":
##   - 01_study_720p.png, 02_choice_with_odds.png, 03_dice_result.png,
##     04_open_door_talking_shot.png, 05_window_shot.png, 06_trunk_scene.png

const SANDBOX_DIR := "user://capture_rpg_job1b_sandbox"
const DT := 1.0 / 30.0

var _main: MainGame
var _out_dir := "user://rpg_job1b_shots"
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


func _log_luminance_stats(img: Image, shot_name: String) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var hist_luma: PackedInt32Array = PackedInt32Array()
	var hist_val: PackedInt32Array = PackedInt32Array()
	var hist_left_luma: PackedInt32Array = PackedInt32Array()
	var hist_left_val: PackedInt32Array = PackedInt32Array()
	hist_luma.resize(256)
	hist_val.resize(256)
	hist_left_luma.resize(256)
	hist_left_val.resize(256)
	var total := w * h
	var half_w := w / 2
	var left_total := half_w * h
	var dark_luma := 0
	var dark_val := 0
	var left_dark_luma := 0
	var left_dark_val := 0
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
			if x < half_w:
				hist_left_luma[l8] += 1
				hist_left_val[v8] += 1
				if l8 < 16:
					left_dark_luma += 1
				if v8 < 16:
					left_dark_val += 1
	var med_luma := _median_from_hist(hist_luma, total)
	var med_val := _median_from_hist(hist_val, total)
	var left_med_luma := _median_from_hist(hist_left_luma, left_total)
	var left_med_val := _median_from_hist(hist_left_val, left_total)
	print("[RPG_1B_STATS] %s | full: luma<16=%.1f%% med=%d, val<16=%.1f%% med=%d | left_half: luma<16=%.1f%% med=%d, val<16=%.1f%% med=%d" % [
		shot_name,
		100.0 * float(dark_luma) / float(maxi(1, total)), med_luma,
		100.0 * float(dark_val) / float(maxi(1, total)), med_val,
		100.0 * float(left_dark_luma) / float(maxi(1, left_total)), left_med_luma,
		100.0 * float(left_dark_val) / float(maxi(1, left_total)), left_med_val,
	])


func _median_from_hist(hist: PackedInt32Array, total: int) -> int:
	var target := total / 2
	var acc := 0
	for i in range(256):
		acc += hist[i]
		if acc >= target:
			return i
	return 255


func _save_img(img: Image, shot_name: String) -> void:
	var path := _out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("[RPG_1B_SHOT] %s (%dx%d, renderer=%s)" % [path, img.get_width(), img.get_height(), RenderingServer.get_current_rendering_method()])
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


func _bench_frames(label: String, count: int = 6) -> float:
	await _settle(3)
	var t0 := Time.get_ticks_usec()
	for _i in range(count):
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
	var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var avg_ms := elapsed_ms / float(count)
	print("[RPG_1B_BENCH] %s: %.1f ms/frame avg over %d frames (%dx%d, %s)" % [
		label, avg_ms, count,
		get_viewport().size.x, get_viewport().size.y,
		RenderingServer.get_current_rendering_method(),
	])
	return avg_ms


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

	var pass_seed := TestRpgJob1Study._find_seed_for_check(3, 8, true)
	_main.rpg.state.set_dice_seed(pass_seed)
	_main.start_rpg_case(1, true)
	await _settle(6)

	# Enter Study exploration and walk Dyer to the oak desk area (matching Before shot)
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	for _i in range(36):
		_main.step_simulation(DT)
	TestRpgJob1Study._walk_bot_to(_main, Vector2(14.15, 0.25))
	TestRpgJob1Study._walk_bot_to(_main, Vector2(14.15, -0.35))
	for _i in range(14):
		_main.step_simulation(DT)

	if _mode == "1080p":
		# 1. High setting (Real-time SSIL) 1920x1080 + 320x180 + grayscale derivatives
		var high_img := await _snap_img()
		_save_img(high_img, "after_study_1080p")

		var small_img := high_img.duplicate() as Image
		small_img.resize(320, 180, Image.INTERPOLATE_LANCZOS)
		_save_img(small_img, "after_study_320x180")

		var gray_img := _to_grayscale(high_img)
		_save_img(gray_img, "after_study_gray_1080p")

		var gray_small := gray_img.duplicate() as Image
		gray_small.resize(320, 180, Image.INTERPOLATE_LANCZOS)
		_save_img(gray_small, "after_study_gray_320x180")

		await _bench_frames("HIGH_REALTIME_SSIL", 6)

		# 2. Baked VoxelGI A/B comparison on the same Study room (optional via 3rd arg "skip_gi")
		var skip_gi := args.size() > 2 and args[2] == "skip_gi"
		var study_root := _main.world_builder.find_child("CampusRoom_study", true, false) as Node3D
		if (not skip_gi) and study_root != null and _main.world_builder._world_env != null:
			var env := _main.world_builder._world_env.environment
			var old_ssil := env.ssil_enabled
			env.ssil_enabled = false
			var vgi := VoxelGI.new()
			vgi.name = "ProbeStudyVoxelGI"
			vgi.size = Vector3(20.0, 7.0, 12.0)
			vgi.position = Vector3(14.5, 2.5, 0.5)
			vgi.subdiv = VoxelGI.SUBDIV_64
			study_root.add_child(vgi)
			var bake_t0 := Time.get_ticks_usec()
			vgi.bake(study_root, false)
			var bake_ms := float(Time.get_ticks_usec() - bake_t0) / 1000.0
			print("[RPG_1B_BENCH] BAKED_VOXELGI_BAKE_TIME: %.1f ms" % bake_ms)
			var baked_img := await _snap_img()
			_save_img(baked_img, "gi_baked_voxelgi_1080p")
			await _bench_frames("HIGH_BAKED_VOXELGI", 6)
			vgi.queue_free()
			await _settle(2)
			env.ssil_enabled = old_ssil

		# 3. Low graphics quality 1920x1080 + benchmark
		GameState.set_graphics_quality("low")
		for _i in range(6):
			_main.step_simulation(DT)
		var low_img := await _snap_img()
		_save_img(low_img, "after_study_low_1080p")
		await _bench_frames("LOW_QUALITY", 6)
		GameState.set_graphics_quality("high")
	else:
		# 1280x720 suite of gameplay & dialogue states
		_save_img(await _snap_img(), "01_study_720p")

		# Desk drawer -> choice with upfront 2d6 odds
		TestRpgJob1Study._send_action_key(_main, "interact")
		for _i in range(45):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "02_choice_with_odds")

		# Choice 1 -> dice result card
		TestRpgJob1Study._send_key(_main, KEY_1)
		for _i in range(10):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "03_dice_result")

		# Window shot (proves quiet dark header backdrop over bright window glass)
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		for _i in range(25):
			_main.step_simulation(DT)
		TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-032"))
		TestRpgJob1Study._send_action_key(_main, "interact")
		for _i in range(50):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "05_window_shot")

		# Trunk shot (proves zero violet glow + clear left-half framing)
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		for _i in range(25):
			_main.step_simulation(DT)
		TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-031"))
		TestRpgJob1Study._send_action_key(_main, "interact")
		for _i in range(50):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "06_trunk_scene")

		# Open-door talking shot with Arthur Gedney (closer two-shot, open hallway behind visitor)
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		for _i in range(25):
			_main.step_simulation(DT)
		TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-033"))
		TestRpgJob1Study._send_action_key(_main, "interact")
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		for _i in range(55):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "04_open_door_talking_shot")

	get_tree().quit(0)
