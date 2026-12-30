extends Node
## Captures 1280x720 Forward+ screenshots for Detective RPG Job 1 (Professor's Study):
##   00_title_screen.png, 01_study.png (Dyer from behind, no story text),
##   02_choice_with_odds.png, 03_dice_result.png, 04_gedney_at_door.png,
##   05_journal.png, 06_trunk_scene.png
##
## Run under Forward+ with Vulkan (e.g. Mesa Lavapipe under xvfb-run):
##   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json \
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-method forward_plus \
##     --path . res://tests/tools/capture_rpg_job1.tscn -- <out_dir>

const SANDBOX_DIR := "user://capture_rpg_sandbox"
const DT := 1.0 / 30.0

var _main: MainGame
var _out_dir := "user://rpg_shots"


func _ready() -> void:
	call_deferred("_run")


func _settle(frames: int = 12) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _snap(shot_name: String) -> void:
	await _settle(8)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("[RPG_SHOT] %s (%dx%d, renderer=%s)" % [path, img.get_width(), img.get_height(), RenderingServer.get_current_rendering_method()])


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	# Wipe capture sandbox so Title Screen shows clean Case One framing
	var abs_sb := ProjectSettings.globalize_path(SANDBOX_DIR)
	if DirAccess.dir_exists_absolute(abs_sb):
		for f in DirAccess.get_files_at(abs_sb):
			DirAccess.remove_absolute(abs_sb.path_join(f))
	GameState.set_storage_dir(SANDBOX_DIR)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	await _settle(16)
	_main.modals.title.sync_title_controls()
	_main.modals.title.refresh_hints()
	await _snap("00_title_screen")

	# Start Case One with a seed whose first 2d6+3 roll passes 8 cleanly
	var pass_seed := TestRpgJob1Study._find_seed_for_check(3, 8, true)
	_main.rpg.state.set_dice_seed(pass_seed)
	_main.start_rpg_case(1, true)
	await _settle(8)

	# Advance opening lines into Study exploration and let explore camera settle
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	for _i in range(45):
		_main.step_simulation(DT)
	# Walk near the desk facing away from camera so Dyer's back & collar scarf read cleanly
	TestRpgJob1Study._walk_bot_to(_main, Vector2(14.15, 0.25))
	TestRpgJob1Study._walk_bot_to(_main, Vector2(14.15, -0.35))
	for _i in range(12):
		_main.step_simulation(DT)
	await _snap("01_study")

	# Interact with Desk drawer -> choice with upfront 2d6 odds
	TestRpgJob1Study._send_action_key(_main, "interact")
	for _i in range(45):
		_main.step_simulation(DT)
	await _snap("02_choice_with_odds")

	# Select choice 1 -> dice result card
	TestRpgJob1Study._send_key(_main, KEY_1)
	for _i in range(12):
		_main.step_simulation(DT)
	await _snap("03_dice_result")

	# Return to Study exploration, walk to Lake's trunk, interact, and let eased trunk camera settle
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	for _i in range(30):
		_main.step_simulation(DT)
	TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-031"))
	TestRpgJob1Study._send_action_key(_main, "interact")
	for _i in range(55):
		_main.step_simulation(DT)
	await _snap("06_trunk_scene")

	# Return to Study exploration, walk to Whitmore's letter, and end the evening -> Gedney at door
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	for _i in range(30):
		_main.step_simulation(DT)
	TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-033"))
	TestRpgJob1Study._send_action_key(_main, "interact")
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	for _i in range(55):
		_main.step_simulation(DT)
	await _snap("04_gedney_at_door")

	# Advance to trust gain -> open Journal (now showing Clara Vance + keyboard/pad focus!)
	TestRpgJob1Study._send_key(_main, KEY_1)
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	TestRpgJob1Study._send_key(_main, KEY_2)
	TestRpgJob1Study._send_action_key(_main, "toggle_journal")
	await _settle(6)
	# Step focus down once so SAVE & RETURN TO TITLE focus highlight is also clearly demonstrated
	await _snap("05_journal")

	get_tree().quit(0)
