extends Node
## Deterministic Stage 1 screenshot harness: captures every zone of all 8 chapters,
## all 3 campus rooms, plus stealth/occluded/prompt verification poses at the active
## viewport resolution (1280x720 or 1920x1080) and renderer (Forward+ or gl_compatibility).
##
## Usage:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy \
##     --resolution 1280x720 --rendering-driver opengl3 \
##     --path . res://tests/tools/capture_stage1.tscn -- <out_dir> [all|quick|name1,name2]

const SANDBOX_DIR := "user://capture_stage1_sandbox"

var _main: MainGame
var _out_dir := "user://stage1_shots"
var _manifest: Array = []


func _ready() -> void:
	call_deferred("_run")


func _step_and_snap(shot_name: String, meta: Dictionary, sim_steps: int = 12, settle_frames: int = 1) -> void:
	GameState.chapter_transition_timer = 0.0
	if _main.modals != null and _main.modals.chapter_card != null:
		_main.modals.chapter_card.hide_chapter_card()
	if _main.get("_room_fade") != null:
		var rf: Control = _main.get("_room_fade")
		rf.visible = false
		rf.modulate.a = 0.0
	if _main.actors != null:
		_main.actors.snap_camera()
	for _i in range(sim_steps):
		GameState.invuln = 99.0
		GameState.heat = 100.0
		GameState.sanity = 100.0
		if meta.get("keep_stealth", false):
			GameState.sneaking = true
			GameState.hidden = true
			GameState.hidden_full = true
			GameState.lamp_on = false
		if meta.get("keep_shoggoth", false):
			GameState.shoggoth_stun = 0.0
			GameState.shoggoth_state = "HUNT"
			GameState.shoggoth_windup = 0.45
			GameState.shoggoth_x = GameState.player_x + 4.4
		else:
			GameState.shoggoth_stun = 99.0
		_main.step_simulation(0.05)
	if _main.actors != null:
		_main.actors.snap_camera()
	for _f in range(settle_frames):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(shot_name + ".png")
	img.save_png(path)

	var dyer_xy := [-1.0, -1.0]
	var head_xy := [-1.0, -1.0]
	var feet_xy := [-1.0, -1.0]
	var cam: Camera3D = _main.get_viewport().get_camera_3d()
	if cam != null:
		var torso := Vector3(GameState.player_x, GameState.player_y + 1.0, GameState.player_z)
		var head := Vector3(GameState.player_x, GameState.player_y + 1.95, GameState.player_z)
		var feet := Vector3(GameState.player_x, GameState.player_y, GameState.player_z)
		var p_t := cam.unproject_position(torso)
		var p_h := cam.unproject_position(head)
		var p_f := cam.unproject_position(feet)
		dyer_xy = [snappedf(p_t.x, 0.1), snappedf(p_t.y, 0.1)]
		head_xy = [snappedf(p_h.x, 0.1), snappedf(p_h.y, 0.1)]
		feet_xy = [snappedf(p_f.x, 0.1), snappedf(p_f.y, 0.1)]

	var entry := meta.duplicate()
	entry["name"] = shot_name
	entry["player_x"] = snappedf(GameState.player_x, 0.01)
	entry["player_y"] = snappedf(GameState.player_y, 0.01)
	entry["player_z"] = snappedf(GameState.player_z, 0.01)
	entry["dyer_screen_xy"] = dyer_xy
	entry["head_screen_xy"] = head_xy
	entry["feet_screen_xy"] = feet_xy
	entry["viewport"] = [img.get_width(), img.get_height()]
	entry["renderer"] = RenderingServer.get_current_rendering_method()
	_manifest.append(entry)
	print("[STAGE1_SHOT] %s (%dx%d, dyer=%s)" % [shot_name, img.get_width(), img.get_height(), str(dyer_xy)])


func _safe_zone_x(z: Dictionary) -> float:
	var x0 := float(z.get("x0", 0.0))
	var x1 := float(z.get("x1", 16.0))
	var mid := clampf((x0 + x1) * 0.5, x0 + 2.5, x1 - 2.5)
	# Avoid crevasses and hazards so Dyer stands cleanly on solid ground.
	var candidates := [mid, mid - 2.4, mid + 2.4, x0 + 3.2, x1 - 3.2]
	for cx in candidates:
		var bad := false
		for cr in GameState.crevasses:
			var crx := float(cr.get("x", -999.0))
			var crw := float(cr.get("w", 2.0))
			if absf(cx - crx) < crw * 0.5 + 1.1:
				bad = true
				break
		if not bad:
			return cx
	return mid


func _load_chapter(ch: int) -> void:
	GameState.build_expedition("81S-777", "standard")
	_main.rebuild_all()
	_main.start_expedition()
	match ch:
		2:
			GameState.enter_subterranean_sea()
		3:
			GameState.enter_violet_rim()
		4:
			_main.start_miskatonic_university()
		5:
			_main.launch_innsmouth_expedition()
		6:
			_main.launch_dunwich_expedition()
		7:
			_main.launch_hyperborea_expedition()
		8:
			_main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	if _main.modals != null and _main.modals.chapter_card != null:
		_main.modals.chapter_card.hide_chapter_card()


func _want(shot_name: String, mode: String, filter_set: Array) -> bool:
	if mode == "all":
		return true
	if mode == "quick":
		return shot_name in [
			"campus_study",
			"ch1_z0",
			"ch1_z4",
			"ch2_z1",
			"ch3_z1",
			"ch4_z1",
			"ch5_z0",
			"ch5_z2",
			"ch6_z1",
			"ch7_z1",
			"ch8_z1",
			"pose_occluded_cover",
			"pose_stealth_hidden",
			"pose_prompt_danger",
		]
	return filter_set.has(shot_name)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	var mode := "all"
	var filter_set: Array = []
	if args.size() > 1:
		var farg := String(args[1])
		if farg == "all" or farg == "quick":
			mode = farg
		else:
			mode = "list"
			for tok in farg.split(","):
				if not tok.strip_edges().is_empty():
					filter_set.append(tok.strip_edges())

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	GameState.set_storage_dir("%s_%d" % [SANDBOX_DIR, OS.get_process_id()])
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	for _i in range(4):
		await get_tree().process_frame

	# 1. All 3 Campus rooms
	for room: String in ["study", "library", "lounge"]:
		var sname: String = "campus_" + room
		if not _want(sname, mode, filter_set):
			continue
		_main.start_miskatonic_campus(true)
		if room != "study":
			GameState.enter_campus_room(room)
		GameState.player_x = 12.4
		GameState.player_y = 0.0
		GameState.player_z = 0.0
		GameState.player_dir = 1
		await _step_and_snap(sname, {"chapter": 0, "zone_index": 0, "zone_label": room.to_upper()})

	# 2. Every zone of Chapters 1 through 8
	for ch in range(1, 9):
		var need_ch := false
		# Always check if any shot in this chapter is wanted
		if mode == "all" or mode == "quick":
			need_ch = true
		else:
			for tok in filter_set:
				if String(tok).begins_with("ch%d_" % ch):
					need_ch = true
					break
		if not need_ch:
			continue

		_load_chapter(ch)
		var zone_count := GameState.zones.size()
		for zi in range(zone_count):
			var sname := "ch%d_z%d" % [ch, zi]
			if not _want(sname, mode, filter_set):
				continue
			var z: Dictionary = GameState.zones[zi]
			var px := _safe_zone_x(z)
			GameState.player_x = px
			GameState.player_y = 0.0
			GameState.player_z = 0.0
			GameState.player_vx = 0.0
			GameState.player_vy = 0.0
			GameState.player_dir = 1
			GameState.sneaking = false
			GameState.hidden = false
			GameState.hidden_full = false
			GameState.lamp_on = true
			await _step_and_snap(sname, {
				"chapter": ch,
				"zone_index": zi,
				"zone_label": String(z.get("label", z.get("type", "ZONE_%d" % zi))),
			})

	# 3. Special Stage 1 verification poses
	if _want("pose_occluded_cover", mode, filter_set):
		_load_chapter(1)
		GameState.player_x = 10.5
		GameState.player_y = 0.0
		GameState.player_z = 0.0
		GameState.player_dir = 1
		GameState.sneaking = false
		GameState.hidden = false
		GameState.hidden_full = false
		await _step_and_snap("pose_occluded_cover", {
			"chapter": 1,
			"zone_index": 0,
			"zone_label": "OCCLUDED BEHIND FG_COVER_0",
		})

	if _want("pose_stealth_hidden", mode, filter_set):
		_load_chapter(1)
		var ax := 58.0
		if GameState.alcoves.size() > 0:
			ax = float(GameState.alcoves[0].get("x", 58.0))
		GameState.player_x = ax
		GameState.player_y = 0.0
		GameState.player_z = -0.55
		GameState.player_dir = 1
		GameState.sneaking = true
		GameState.hidden = true
		GameState.hidden_full = true
		GameState.lamp_on = false
		await _step_and_snap("pose_stealth_hidden", {
			"chapter": 1,
			"zone_index": 4,
			"zone_label": "STEALTH HIDDEN IN ALCOVE",
			"keep_stealth": true,
		}, 4, 2)

	if _want("pose_prompt_danger", mode, filter_set):
		_load_chapter(1)
		var hx := 8.0
		if GameState.hotspots.size() > 0:
			hx = float(GameState.hotspots[0].get("x", 8.0))
		GameState.player_x = hx
		GameState.player_y = 0.0
		GameState.player_z = 0.0
		GameState.player_dir = 1
		GameState.sneaking = false
		GameState.hidden = false
		GameState.hidden_full = false
		GameState.shoggoth_stun = 0.0
		GameState.shoggoth_state = "HUNT"
		GameState.shoggoth_windup = 0.45
		GameState.shoggoth_x = hx + 4.4
		await _step_and_snap("pose_prompt_danger", {
			"chapter": 1,
			"zone_index": 0,
			"zone_label": "PROMPT AND DANGER NEAR DYER",
			"keep_shoggoth": true,
		}, 6, 2)

	# Write manifest.json for automated luminance / overlap inspection
	var mf := FileAccess.open(_out_dir.path_join("manifest.json"), FileAccess.WRITE)
	if mf != null:
		mf.store_string(JSON.stringify(_manifest, "\t"))
		mf.close()
	print("[STAGE1_DONE] count=%d dir=%s" % [_manifest.size(), _out_dir])
	get_tree().quit(0)
