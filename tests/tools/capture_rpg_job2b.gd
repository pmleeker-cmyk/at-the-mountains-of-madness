extends Node
## Captures all required Job 2B Forward+ screenshots and High/Low 1080p frame-time benchmarks:
##   1. lounge_high_1080p.png & lounge_low_1080p.png (1920x1080, no story text) + ms/frame benchmark
##   2. dyer_pos_1_fire.png, dyer_pos_2_far_right.png, dyer_pos_3_far_left.png, dyer_pos_4_front.png, dyer_pos_5_occluded.png
##   3. dyer_closeup_front.png & dyer_closeup_side.png (in the running game!)
##   4. dyer_walk_1.png .. dyer_walk_4.png (4 stride frames)
##   5. study_new_dyer.png & library_new_dyer.png (no story text)
##   6. spoiler_lounge_conversation.png (1280x720, single conversation screenshot for PR SPOILERS section)

const OUT_DIR := "user://job2b_shots"
const DT := 1.0 / 30.0


func _ready() -> void:
	call_deferred("_run")


func _save_shot(abs_dir: String, fname: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(abs_dir.path_join(fname))
	print("[capture_job2b] Saved %s (%dx%d)" % [fname, img.get_width(), img.get_height()])


func _step_n(main: MainGame, n: int, moving: bool = false) -> void:
	for _i in range(n):
		main.step_simulation(DT)
		if moving:
			main.actors.sync_visuals(DT, true)
		await get_tree().process_frame


func _bench_ms(main: MainGame, frames: int) -> float:
	# Warmup 4 frames
	for _w in range(4):
		main.step_simulation(DT)
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for _f in range(frames):
		main.step_simulation(DT)
		await get_tree().process_frame
	var t1 := Time.get_ticks_usec()
	return float(t1 - t0) / (1000.0 * float(frames))


func _place_dyer(main: MainGame, wx: float, wz: float, yaw_dir: int = 1, vx: float = 0.0, vz: float = 0.0) -> void:
	main.rpg.state.player_x = wx
	main.rpg.state.player_z = wz
	GameState.player_x = wx
	GameState.player_z = wz
	GameState.player_vx = vx
	GameState.player_vz = vz
	GameState.player_dir = yaw_dir
	main.actors._dyer_z_sim = wz
	main.actors.dyer_root.position = Vector3(wx, 0.0, wz)


func _run() -> void:
	var abs_dir := OS.get_environment("JOB2B_OUT_DIR")
	if abs_dir == "":
		abs_dir = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var main: MainGame = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.set_storage_dir("user://job2b_sandbox")
	GameState.skip_tutorial(true)
	GameState.outline_scale = 1.0
	GameState.fx_cross_hatch = true

	# Start RPG case and enter Faculty Lounge explore mode (no story text)
	main.rpg.start_new_case(0, true)
	main.rpg.state.begin_scene("S2")
	main.rpg.state.awaiting_room_explore = true
	main.rpg.state.conversation_partner = ""
	main.rpg.state.active_focus = "explore"
	main.rpg._enter_rpg_room(false)
	if main.rpg.ui != null:
		main.rpg.ui.visible = false
	GameState.set_graphics_quality("high")
	await _step_n(main, 12)

	# 1. Lounge 1920x1080 High + benchmark
	var high_ms := await _bench_ms(main, 10)
	print("[BENCH] AFTER LOUNGE_HIGH (1920x1080): %.1f ms/frame" % high_ms)
	await _save_shot(abs_dir, "lounge_high_1080p.png")

	# 2. Lounge 1920x1080 Low + benchmark
	GameState.set_graphics_quality("low")
	await _step_n(main, 8)
	var low_ms := await _bench_ms(main, 10)
	print("[BENCH] AFTER LOUNGE_LOW (1920x1080): %.1f ms/frame" % low_ms)
	await _save_shot(abs_dir, "lounge_low_1080p.png")

	# Return to High for remaining shots
	GameState.set_graphics_quality("high")
	await _step_n(main, 6)

	# 3. Dyer in 5 places in the lounge
	# (1) By the fire
	main.actors.set_rpg_dyer_look_target(false)
	_place_dyer(main, 11.15, -0.35, -1)
	main.actors.dyer_mesh.rotation.y = deg_to_rad(-115.0)
	await _step_n(main, 6)
	await _save_shot(abs_dir, "dyer_pos_1_fire.png")

	# (2) Far right
	_place_dyer(main, 15.85, 0.20, -1)
	main.actors.dyer_mesh.rotation.y = deg_to_rad(-140.0)
	await _step_n(main, 6)
	await _save_shot(abs_dir, "dyer_pos_2_far_right.png")

	# (3) Far left (near leaded window)
	_place_dyer(main, 7.65, 0.35, 1)
	main.actors.dyer_mesh.rotation.y = deg_to_rad(-40.0)
	await _step_n(main, 6)
	await _save_shot(abs_dir, "dyer_pos_3_far_left.png")

	# (4) At the front (closer to camera, unobstructed on exposed polished floorboards, clear of Mercer shadow)
	_place_dyer(main, 12.10, 1.05, 1)
	main.actors.set_rpg_dyer_look_target(true, Vector3(9.8, 1.50, 1.60))
	await _step_n(main, 6)
	await _save_shot(abs_dir, "dyer_pos_4_front.png")

	# (5) Partly hidden behind foreground tufted leather ottoman (visibly occluded in 16:9 frame)
	_place_dyer(main, 9.60, 2.34, 1)
	main.actors.set_rpg_dyer_look_target(true, Vector3(11.5, 1.50, 1.25))
	await _step_n(main, 6)
	await _save_shot(abs_dir, "dyer_pos_5_occluded.png")

	# 4. Dyer walking in 4 stride frames across the hearth foreground
	main.actors.set_rpg_dyer_look_target(false)
	var walk_pts := [
		Vector2(9.10, 0.85),
		Vector2(9.80, 0.72),
		Vector2(10.50, 0.58),
		Vector2(11.20, 0.44),
	]
	for wi in range(4):
		var wp: Vector2 = walk_pts[wi]
		_place_dyer(main, wp.x, wp.y, 1, 1.85, -0.35)
		main.actors.dyer_mesh.rotation.y = atan2(0.35, 1.85)
		if main.actors.dyer_rpg_anim != null and main.actors.dyer_rpg_anim.has_animation("walk"):
			main.actors.dyer_rpg_anim.play("walk", 0.0)
			main.actors.dyer_rpg_anim.seek(float(wi) * 0.20, true)
			main.actors._dyer_rpg_cur_anim = "walk"
		await _step_n(main, 2, true)
		await _save_shot(abs_dir, "dyer_walk_%d.png" % (wi + 1))

	# 5. Dyer close-up in the running game (true front portrait and crisp side profile against unwarped hearth backdrop)
	_place_dyer(main, 11.45, 0.45, 1, 0.0, 0.0)
	main.actors.set_rpg_dyer_look_target(true, Vector3(10.45, 1.50, 1.55))
	if main.actors.dyer_rpg_anim != null and main.actors.dyer_rpg_anim.has_animation("idle"):
		main.actors.dyer_rpg_anim.play("idle", 0.0)
		main.actors.dyer_rpg_anim.seek(0.2, true)
		main.actors._dyer_rpg_cur_anim = "idle"
	# Front portrait closeup (aligned with explore view direction: warm firelight on one cheek, cool window light on the other)
	main.actors.set_rpg_camera_target(Vector3(10.67, 1.54, 1.32), Vector3(11.45, 1.46, 0.45), 34.0, true)
	await _step_n(main, 6)
	await _save_shot(abs_dir, "dyer_closeup_front.png")
	# Side profile closeup (keep camera aligned with explore view so Cycles hearth backdrop stays crisp & unwarped; turn Dyer 90 deg!)
	main.actors.set_rpg_dyer_look_target(true, Vector3(12.85, 1.50, 1.25))
	await _step_n(main, 8)
	await _save_shot(abs_dir, "dyer_closeup_side.png")
	main.actors.set_rpg_dyer_look_target(false)

	# 6. Study and Library with the new Dyer (no story text)
	main.rpg.state.begin_scene("S1")
	main.rpg.state.awaiting_room_explore = true
	main.rpg.state.conversation_partner = ""
	main.rpg.state.active_focus = "explore"
	main.rpg._enter_rpg_room(false)
	if main.rpg.ui != null:
		main.rpg.ui.visible = false
	await _step_n(main, 10)
	await _save_shot(abs_dir, "study_new_dyer.png")

	main.rpg.state.begin_scene("S3")
	main.rpg.state.awaiting_room_explore = true
	main.rpg.state.conversation_partner = ""
	main.rpg.state.active_focus = "explore"
	main.rpg._enter_rpg_room(false)
	if main.rpg.ui != null:
		main.rpg.ui.visible = false
	await _step_n(main, 10)
	await _save_shot(abs_dir, "library_new_dyer.png")

	# 7. One SPOILER screenshot of a conversation in the lounge (with dialogue UI visible!)
	main.rpg.state.begin_scene("S2")
	main.rpg._enter_rpg_room(false)
	if main.rpg.ui != null:
		main.rpg.ui.visible = true
	await _step_n(main, 10)
	await _save_shot(abs_dir, "spoiler_lounge_conversation.png")

	print("[capture_job2b] All screenshots captured successfully!")
	get_tree().quit(0)
