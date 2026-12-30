extends Node
## Captures 1280x720 Forward+ screenshots for Detective RPG Job 1 (Professor's Study):
##   01_study.png, 02_choice_with_odds.png, 03_dice_result.png,
##   04_gedney_at_door.png, 05_journal.png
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
	await _settle(6)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("[RPG_SHOT] %s (%dx%d, renderer=%s)" % [path, img.get_width(), img.get_height(), RenderingServer.get_current_rendering_method()])


func _tap_action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	_main._unhandled_input(ev)


func _tap_key(kc: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.pressed = true
	_main._unhandled_input(ev)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	GameState.set_storage_dir(SANDBOX_DIR)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	await _settle(16)

	# Start Case One with a seed whose first 2d6+3 roll passes 8 cleanly (e.g. 5+4+3=12)
	var pass_seed := TestRpgJob1Study._find_seed_for_check(3, 8, true)
	_main.rpg.state.set_dice_seed(pass_seed)
	_main.start_rpg_case(1, true)
	await _settle(8)

	# Advance S1-010 and S1-020 into Study exploration
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	# Walk near the desk so multiple Study labels (Desk drawer, Whitmore's letter, Window) are crisp
	TestRpgJob1Study._walk_bot_to(_main, Vector2(14.15, 0.15))
	await _snap("01_study")

	# Interact with the Desk drawer -> S1-040 + choices with upfront 2d6 odds
	_tap_action("interact")
	_main.step_simulation(DT)
	await _snap("02_choice_with_odds")

	# Select choice 1 (Fieldcraft 3 against 8: 83% chance) -> dice result card + S1-050 (Clue A1)
	_tap_key(KEY_1)
	_main.step_simulation(DT)
	await _snap("03_dice_result")

	# Return to Study exploration, walk to Whitmore's letter, and end the evening -> Gedney arrives
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	TestRpgJob1Study._walk_bot_to(_main, TestRpgJob1Study._object_interact_pos("S1-033"))
	_tap_action("interact")
	_main.step_simulation(DT)
	TestRpgJob1Study._advance_until_explore_or_choices(_main) # S1-110 -> S1-120 + S1-130 choices
	# Let Dyer turn smoothly toward Gedney in the doorway
	for _i in range(25):
		_main.step_simulation(DT)
	await _snap("04_gedney_at_door")

	# Pick spoken response S1-130 -> advance to S1-220 -> pick S1-221 (+1 Gedney trust) -> open Journal
	_tap_key(KEY_1)
	_main.step_simulation(DT)
	TestRpgJob1Study._advance_until_explore_or_choices(_main)
	_tap_key(KEY_2) # +1 Gedney trust
	_main.step_simulation(DT)
	_tap_action("toggle_journal")
	_main.step_simulation(DT)
	await _snap("05_journal")

	get_tree().quit(0)
