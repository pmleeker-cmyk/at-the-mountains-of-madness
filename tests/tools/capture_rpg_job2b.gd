extends Node
## Captures all Forward+ proof screenshots & High/Low frame-time benchmarks for Detective RPG Job 2B:
## Mode "1080p" (run at --resolution 1920x1080):
##   - lounge_high_1080p, lounge_low_1080p, lounge_320x180, lounge_gray_1080p, lounge_gray_320x180
##   - Logs pixel luminance stats (luma<16% <= 35%) and High/Low frame times on this machine.
## Mode "720p" (run at --resolution 1280x720):
##   - dyer_closeup_front_720p, dyer_closeup_side_720p (Dyer in Lounge firelight)
##   - dyer_walk_f1..f4 + composited dyer_walk_4frames_720p (4 stride phases)
##   - study_new_dyer_720p, library_new_dyer_720p (Study & Library with new Dyer, no story text)
##   - spoiler_lounge_conversation_720p (Lounge conversation with Mercer, placed under SPOILERS in PR)

const SANDBOX_DIR := "user://capture_rpg_job2b_sandbox"
const DT := 1.0 / 30.0

var _main: MainGame
var _out_dir := "docs/screenshots/rpg-job-2b-drawn-look"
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
	var hist_luma := PackedInt32Array()
	hist_luma.resize(256)
	var total := w * h
	var dark_luma := 0
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var l8 := clampi(int(round(c.r * 54.213 + c.g * 182.376 + c.b * 18.411)), 0, 255)
			hist_luma[l8] += 1
			if l8 < 16:
				dark_luma += 1
	print("[RPG_2B_STATS] %s | luma<16=%.1f%% med=%d" % [
		shot_name,
		100.0 * float(dark_luma) / float(maxi(1, total)),
		_median_from_hist(hist_luma, total),
	])


func _save_img(img: Image, shot_name: String) -> void:
	var path := _out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("[RPG_2B_SHOT] %s (%dx%d, renderer=%s)" % [path, img.get_width(), img.get_height(), RenderingServer.get_current_rendering_method()])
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
	print("[RPG_2B_BENCH] %s: %.1f ms/frame avg over %d frames (%dx%d, %s)" % [
		label, avg_ms, count,
		get_viewport().size.x, get_viewport().size.y,
		RenderingServer.get_current_rendering_method(),
	])
	return avg_ms


func _enter_lounge_clean() -> void:
	_main.rpg.state.begin_scene("S2")
	_main.rpg._enter_rpg_room(false)
	for _i in range(18):
		_main.step_simulation(DT)
	var exp_cam := RpgStudyStage.camera_for_room_and_focus("lounge", "explore")
	_main.actors.set_rpg_camera_target(exp_cam["pos"] as Vector3, exp_cam["look_at"] as Vector3, float(exp_cam["fov"]), true)
	_main.rpg.ui._dialogue_layer.visible = false
	_main.rpg.ui._explore_layer.visible = false
	_main.actors.set_rpg_speaker_mode("")
	GameState.set_graphics_quality("high")
	for _i in range(14):
		_main.step_simulation(DT)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	if args.size() > 1:
		_mode = args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	var abs_sb := ProjectSettings.globalize_path(SANDBOX_DIR)
	DirAccess.make_dir_recursive_absolute(abs_sb)
	GameState.set_storage_dir(SANDBOX_DIR)

	var scene := load("res://scenes/main.tscn") as PackedScene
	_main = scene.instantiate() as MainGame
	add_child(_main)
	await _settle(4)

	var pass_seed := TestRpgJob1Study._find_seed_for_check(3, 8, true)
	_main.rpg.state.set_dice_seed(pass_seed)
	_main.start_rpg_case(1, true)
	await _settle(4)

	if _mode == "1080p":
		_enter_lounge_clean()
		# Report Dyer's exact screen height fraction and portrait visibility at spawn!
		var cam := _main.actors.camera
		var vp_sz := get_viewport().get_visible_rect().size
		var sp_feet := cam.unproject_position(Vector3(GameState.player_x, 0.0, GameState.player_z))
		var sp_head := cam.unproject_position(Vector3(GameState.player_x, 1.76, GameState.player_z))
		var dyer_h_frac := absf(sp_feet.y - sp_head.y) / maxf(1.0, vp_sz.y)
		var port_top := cam.unproject_position(Vector3(11.0, 3.26, CampusRooms.WALL_Z + 0.82))
		var port_bot := cam.unproject_position(Vector3(11.0, 2.66, CampusRooms.WALL_Z + 0.82))
		print("[RPG_2B_FRAMING] dyer_height=%.1f%% (feet_y=%.1f head_y=%.1f) portrait_y=[%.1f..%.1f] pitch=%.2f deg" % [
			dyer_h_frac * 100.0, sp_feet.y, sp_head.y, port_top.y, port_bot.y, RpgStudyStage.camera_pitch_deg("lounge"),
		])

		var high_img := await _snap_img()
		_save_img(high_img, "lounge_high_1080p")

		# Composite side-by-side Before vs After comparison (1920x540 -> crisp 960x540 each)
		var before_abs := ProjectSettings.globalize_path("res://docs/handoff/look_c/lounge-before.jpg")
		if FileAccess.file_exists(before_abs):
			var before_img := Image.load_from_file(before_abs)
			if before_img != null and not before_img.is_empty():
				before_img.convert(Image.FORMAT_RGB8)
				before_img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
				var after_half := high_img.duplicate() as Image
				after_half.convert(Image.FORMAT_RGB8)
				after_half.resize(960, 540, Image.INTERPOLATE_LANCZOS)
				var sbs := Image.create(1920, 540, false, Image.FORMAT_RGB8)
				sbs.blit_rect(before_img, Rect2i(0, 0, 960, 540), Vector2i(0, 0))
				sbs.blit_rect(after_half, Rect2i(0, 0, 960, 540), Vector2i(960, 0))
				_save_img(sbs, "lounge_before_after_side_by_side")

		var small_img := high_img.duplicate() as Image
		small_img.resize(320, 180, Image.INTERPOLATE_LANCZOS)
		_save_img(small_img, "lounge_320x180")

		var gray_img := _to_grayscale(high_img)
		_save_img(gray_img, "lounge_gray_1080p")

		var gray_small := gray_img.duplicate() as Image
		gray_small.resize(320, 180, Image.INTERPOLATE_LANCZOS)
		_save_img(gray_small, "lounge_gray_320x180")

		await _bench_frames("LOUNGE_2B_HIGH", 8)

		GameState.set_graphics_quality("low")
		for _i in range(10):
			_main.step_simulation(DT)
		var low_img := await _snap_img()
		_save_img(low_img, "lounge_low_1080p")
		await _bench_frames("LOUNGE_2B_LOW", 8)

		GameState.set_graphics_quality("high")
		for _i in range(4):
			_main.step_simulation(DT)
	else:
		# 720p mode: Dyer close-ups (front & side in Lounge firelight), 4-frame walk, Study & Library with new Dyer, and Lounge SPOILER conversation
		_enter_lounge_clean()
		GameState.player_x = 11.35
		GameState.player_z = -0.25
		_main.actors.set_rpg_dyer_look_target(true, Vector3(9.6, 1.48, 0.35))
		_main.actors.play_rpg_dyer_anim("idle", 0.0, 1.0)
		for _i in range(24):
			_main.step_simulation(DT)

		# 1. Dyer close-up FRONT (3/4 front portrait with full headroom in warm firelight + cool window light)
		var dy_pos := _main.actors.dyer_root.position
		var fwd_yaw := _main.actors.dyer_mesh.rotation.y
		var fwd_vec := Vector3(cos(fwd_yaw), 0.0, -sin(fwd_yaw)).normalized()
		var right_vec := Vector3(sin(fwd_yaw), 0.0, cos(fwd_yaw)).normalized()
		var front_cam := dy_pos + fwd_vec * 1.56 + right_vec * 0.34 + Vector3(0.0, 1.50, 0.0)
		_main.actors.set_rpg_camera_target(front_cam, dy_pos + Vector3(0.0, 1.42, 0.0), 32.0, true)
		_main.actors.camera.attributes = null
		for _i in range(8):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "dyer_closeup_front_720p")

		# 2. Dyer close-up SIDE (clean side profile against the warm Lounge fireplace & hearth!)
		GameState.player_x = 10.65
		GameState.player_z = -0.15
		_main.actors.set_rpg_dyer_look_target(true, Vector3(13.8, 1.48, 0.20))
		for _i in range(20):
			_main.step_simulation(DT)
		var dy_side_pos := _main.actors.dyer_root.position
		var side_cam := dy_side_pos + Vector3(0.32, 1.47, 1.60)
		_main.actors.set_rpg_camera_target(side_cam, dy_side_pos + Vector3(0.06, 1.38, 0.0), 33.0, true)
		_main.actors.camera.attributes = null
		for _i in range(8):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "dyer_closeup_side_720p")

		# 3. Dyer walking in 4 frames (head-to-shoes full stride across 4 quarter-cycle phases!)
		var walk_imgs: Array[Image] = []
		var anim_p := _main.actors.get_rpg_dyer_anim_player()
		_main.set_physics_process(false)
		_main.actors.set_rpg_dyer_look_target(false)
		GameState.player_dir = 1
		if anim_p != null and anim_p.has_animation("walk"):
			var w_len := anim_p.get_animation("walk").length
			anim_p.play("walk", 0.0)
			for fi in range(4):
				var t_seek := w_len * (float(fi) * 0.25)
				GameState.player_x = 10.25 + float(fi) * 0.42
				_main.actors.dyer_root.position = Vector3(GameState.player_x, 0.0, -0.25)
				_main.actors.dyer_mesh.rotation = Vector3.ZERO
				_main.actors.campus_contact_shadow.position = Vector3(GameState.player_x, Actors3D.CAMPUS_SHADOW_Y, -0.25)
				_main.actors.set_rpg_camera_target(
					Vector3(GameState.player_x, 1.08, 3.85),
					Vector3(GameState.player_x, 0.88, -0.25),
					36.0,
					true
				)
				_main.actors.camera.attributes = null
				anim_p.seek(t_seek, true)
				anim_p.pause()
				await _settle(4)
				await RenderingServer.frame_post_draw
				walk_imgs.append(get_viewport().get_texture().get_image())
			anim_p.play("idle", 0.0)
		_main.set_physics_process(true)
		# Composite 2x2 contact sheet (1280x720) of the 4 walk stride frames
		if walk_imgs.size() == 4:
			var sheet := Image.create(1280, 720, false, Image.FORMAT_RGB8)
			var offsets := [Vector2i(0, 0), Vector2i(640, 0), Vector2i(0, 360), Vector2i(640, 360)]
			for fi in range(4):
				var tile := walk_imgs[fi].duplicate() as Image
				tile.convert(Image.FORMAT_RGB8)
				tile.resize(640, 360, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(tile, Rect2i(0, 0, 640, 360), offsets[fi])
			_save_img(sheet, "dyer_walk_4frames_720p")

		# 4. Study with new Dyer (no story text)
		_main.rpg.state.begin_scene("S1")
		_main.rpg._enter_rpg_room(false)
		var st_cam := RpgStudyStage.camera_for_room_and_focus("study", "explore")
		_main.actors.set_rpg_camera_target(st_cam["pos"] as Vector3, st_cam["look_at"] as Vector3, float(st_cam["fov"]), true)
		_main.rpg.ui._dialogue_layer.visible = false
		_main.rpg.ui._explore_layer.visible = false
		for _i in range(14):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "study_new_dyer_720p")

		# 5. Library with new Dyer (no story text)
		_main.rpg.state.begin_scene("S3")
		_main.rpg._enter_rpg_room(false)
		var lib_cam := RpgStudyStage.camera_for_room_and_focus("library", "explore")
		_main.actors.set_rpg_camera_target(lib_cam["pos"] as Vector3, lib_cam["look_at"] as Vector3, float(lib_cam["fov"]), true)
		_main.rpg.ui._dialogue_layer.visible = false
		_main.rpg.ui._explore_layer.visible = false
		for _i in range(14):
			_main.step_simulation(DT)
		_save_img(await _snap_img(), "library_new_dyer_720p")

		# 6. SPOILER: Live conversation in the Faculty Lounge (kept strictly under SPOILERS in PR!)
		_main.rpg.state.begin_scene("S2")
		_main.rpg._enter_rpg_room(false)
		for _i in range(8):
			_main.step_simulation(DT)
		TestRpgJob1Study._advance_until_explore_or_choices(_main)
		for _i in range(28):
			_main.step_simulation(DT)
		_main.rpg.ui._dialogue_layer.visible = true
		_save_img(await _snap_img(), "spoiler_lounge_conversation_720p")

	get_tree().quit()
