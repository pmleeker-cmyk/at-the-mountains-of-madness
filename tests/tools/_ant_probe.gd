extends Node
# Temporary probe (not committed): screenshots at given chapter:x pairs.
var _main: MainGame
func _ready() -> void:
	call_deferred("_run")
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0])
	DirAccess.make_dir_recursive_absolute(out)
	GameState.set_storage_dir("user://capture_sandbox")
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	for _i in range(20):
		await get_tree().process_frame
	var last_ch := -1
	for a in args.slice(1):
		var parts := String(a).split(":")
		var ch := int(parts[0])
		if ch != last_ch:
			GameState.build_expedition("81S-777", "standard")
			_main.rebuild_all()
			_main.start_expedition()
			if ch == 2:
				GameState.enter_subterranean_sea()
			GameState.chapter_transition_timer = 0.0
			_main.modals.chapter_card.hide_chapter_card()
			last_ch = ch
			var line := ""
			for z in GameState.zones:
				line += "%s@%d " % [z["type"], int(z["x0"])]
			print("[ZONES ch%d] %s | alcoves %s" % [ch, line, str(GameState.alcoves.map(func(al): return int(al["x"])))])
		GameState.player_x = float(parts[1])
		GameState.shoggoth_stun = 99.0
		for _i in range(60):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("p%d_%d.png" % [ch, int(float(parts[1]))]))
		print("[SHOT] p%d_%d" % [ch, int(float(parts[1]))])
	get_tree().quit()
