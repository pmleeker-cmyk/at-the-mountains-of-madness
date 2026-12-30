extends Node
## Pictures of the RPG's new Prof. Dyer in the running game, with no story text in them.
## Run at --resolution 1920x1080 with an output folder as the first user argument.

const DT := 1.0 / 30.0
var _main: MainGame
var _out := "user://dyer"


func _ready() -> void:
	call_deferred("_run")


func _steps(n: int) -> void:
	for _i in range(n):
		_main.step_simulation(DT)


func _snap(shot: String) -> void:
	_main.rpg.ui._dialogue_layer.visible = false
	_main.rpg.ui._explore_layer.visible = false
	for _i in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(shot + ".png"))
	print("[DYER_SHOT] ", shot)


func _room(room: String) -> void:
	var cam := RpgStudyStage.camera_for_room_and_focus(room, "explore")
	_main.actors.set_rpg_camera_target(cam["pos"] as Vector3, cam["look_at"] as Vector3, float(cam["fov"]), true)
	_steps(20)
	await _snap(room)
	var d: Vector3 = _main.actors.dyer_root.global_position
	var yaw: float = _main.actors.dyer_mesh.rotation.y + _main.actors.dyer_rpg_figure.look_yaw * 0.6
	for side: float in [-0.75, 0.75]:
		var at := d + Vector3(cos(yaw + side), 0.0, -sin(yaw + side)) * 1.55 + Vector3(0, 1.62, 0)
		if at.z > d.z + 0.2:
			_main.actors.set_rpg_camera_target(at, d + Vector3(0, 1.50, 0), 34.0, true)
			_main.actors.snap_camera()
			break
	await _snap(room + "_close")


func _next_room(choice: String) -> void:
	TestRpgJob1Study._choose_by_id(_main, choice)
	TestRpgJob1Study._advance_until_explore_or_choices(_main)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	GameState.set_storage_dir("user://capture_rpg_dyer_sandbox")
	GameState.set_graphics_quality("high")
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	for _i in range(10):
		await get_tree().process_frame
	_main.rpg.state.set_dice_seed(TestRpgJob1Study._find_seed_for_check(3, 8, true))
	_main.start_rpg_case(1, true)
	for _i in range(6):
		await get_tree().process_frame
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	_steps(25)
	await _room("study")
	TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-033"))
	TestRpgJob1Study._send_action_key(_main, "interact")
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	_next_room("S1-130")
	_next_room("S1-505")
	_next_room("S1-221")
	TestRpgJob1Study._complete_room_transition(_main)
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	_steps(50)
	await _room("lounge")
	get_tree().quit()
