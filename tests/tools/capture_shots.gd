extends Node
## Renders real 1280x720 screenshots of the game for visual review.
##
## Run with a display (not --headless), for example:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 \
##     --path . res://tests/tools/capture.tscn -- <out_dir> [shot ...]
## With no shot names every shot is taken. Saves go to a sandbox folder.

const SANDBOX_DIR := "user://capture_sandbox"

const ELDER_SHOT_DX := -7.0 # metres along from where the Elder Thing spawns, to a clear stretch of wall

var _main: MainGame
var _out_dir := "user://shots"


func _ready() -> void:
	call_deferred("_run")


func _settle(frames: int = 50) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _snap(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("[SHOT] %s" % path)


func _campus(room: String, px: float) -> void:
	_main.start_miskatonic_campus(true)
	if GameState.has_method("enter_campus_room") and room != "study":
		GameState.call("enter_campus_room", room)
	GameState.chapter_transition_timer = 0.0
	_main.modals.chapter_card.hide_chapter_card()
	GameState.player_x = px
	GameState.player_dir = 1


func _expedition(ch: int, px: float) -> void:
	GameState.build_expedition("81S-777", "standard")
	_main.rebuild_all()
	_main.start_expedition()
	if ch == 2:
		GameState.enter_subterranean_sea()
	elif ch == 3:
		GameState.enter_violet_rim()
	elif ch == 4:
		_main.start_miskatonic_university()
	elif ch == 5:
		_main.launch_innsmouth_expedition()
	elif ch == 6:
		_main.launch_dunwich_expedition()
	elif ch == 7:
		_main.launch_hyperborea_expedition()
	elif ch == 8:
		_main.launch_stregoicavar_expedition()
	GameState.chapter_transition_timer = 0.0
	_main.modals.chapter_card.hide_chapter_card()
	if px >= 0.0:
		GameState.player_x = px
	GameState.shoggoth_stun = 99.0


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var wanted: Array = args.slice(1)

	GameState.set_storage_dir(SANDBOX_DIR)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	await _settle(20)

	# name, kind, room or chapter, player x
	var shots := [
		["title", "title", "", 0.0],
		["study_left", "campus", "study", 5.0],
		["study_mid", "campus", "study", 12.4],
		["study_right", "campus", "study", 19.5],
		["caseboard", "caseboard", "study", 12.4],
		["library_left", "campus", "library", 5.0],
		["library_mid", "campus", "library", 12.4],
		["library_right", "campus", "library", 19.5],
		["lounge_left", "campus", "lounge", 5.0],
		["lounge_mid", "campus", "lounge", 12.4],
		["lounge_right", "campus", "lounge", 19.5],
		["ch1_camp", "exp", 1, 8.0],
		["ch1_glacier", "exp", 1, 40.0],
		["ch1_ruins", "exp", 1, 78.0],
		["ch2_sea", "exp", 2, 24.0],
		["ch3_rim", "exp", 3, 22.0],
		["ch4_blackout", "exp", 4, 22.0],
		["ch5_square", "exp", 5, 9.0],
		["ch5_gilman", "exp", 5, 23.0],
		["ch5_wharf", "exp", 5, 40.0],
		["ch5_reef", "exp", 5, 56.0],
		["ch6_store", "exp", 6, 9.0],
		["ch6_farm", "exp", 6, 24.0],
		["ch6_glen", "exp", 6, 40.0],
		["ch6_altar", "exp", 6, 56.0],
		["ch7_rim", "exp", 7, 8.0],
		["ch7_vault", "exp", 7, 24.0],
		["ch7_threshold", "exp", 7, 40.0],
		["ch8_path", "exp", 8, 8.0],
		["ch8_shelf", "exp", 8, 24.0],
		["ch8_summit", "exp", 8, 40.0],
		["ch1_lunge", "lunge", 1, 78.0],
		["study_dialog", "ui", "dialog", 12.4],
		["journal_status", "ui", "journal0", 12.4],
		["journal_notes", "ui", "journal1", 12.4],
		["journal_plates", "ui", "journal2", 12.4],
		["journal_controls", "ui", "journal3", 12.4],
		["chapter_card", "ui", "card", 8.0],
		["ending", "ui", "ending", 40.0],
		["radio", "ui", "radio", 8.0],
		["star_lock", "ui", "star_lock", 78.0],
		["puzzle_pipe", "ui", "puzzle_zann_pipe", 40.0],
		["puzzle_assay", "ui", "puzzle_geology_assay", 40.0],
		["puzzle_hydrophone", "ui", "puzzle_u29_hydrophone", 40.0],
		["rubbing", "ui", "rubbing", 78.0],
		["hud_workbench", "ui", "workbench", 8.0],
		["ch1_shoggoth", "shoggoth", 1, 78.0],
		["ch1_elder", "elder", 1, 0.0],
		["ch1_elder_flight", "elder", 1, 1.7],
		["ch1_migo", "creature", 1, "migo"],
		["ch1_polyp", "creature", 1, "polyp"],
		["ch2_nightgaunt", "creature", 2, "nightgaunt"],
		["ch3_polyp", "creature", 3, "polyp"],
		["ch4_jenkin", "creature", 4, "jenkin"],
	]
	for s in shots:
		var sname := String(s[0])
		if not wanted.is_empty() and not wanted.has(sname):
			continue
		match String(s[1]):
			"campus":
				_campus(String(s[2]), float(s[3]))
			"exp":
				_expedition(int(s[2]), float(s[3]))
			"creature":
				# stand a few metres from the creature while it gives its warning
				_expedition(int(s[2]), -1.0)
				var cr: Dictionary = _main.mythos.first(String(s[3]))
				GameState.player_x = float(cr["x"]) - 3.2
				GameState.player_dir = 1
				GameState.heat = 100.0
				GameState.sanity = 100.0
				cr["cd"] = 0.0
				await _settle(40)
				cr["x"] = GameState.player_x + (0.6 if String(s[3]) == "nightgaunt" else 3.2)
				cr["cd"] = 0.0
				cr["state"] = "PATROL"
				GameState.invuln = 99.0
				cr["timer"] = 0.0
				await _settle(40 if String(s[3]) != "jenkin" else 24)
				await _snap(sname)
				continue
			"lunge":
				# the Shoggoth coiled a few metres off, held in its wind-up so the lane shows
				_expedition(int(s[2]), float(s[3]))
				for _i in range(60):
					GameState.shoggoth_stun = 0.0
					GameState.shoggoth_x = GameState.player_x + 5.0
					GameState.shoggoth_windup = 0.5
					GameState.invuln = 99.0
					await get_tree().process_frame
				await _snap(sname)
				continue
			"ui":
				await _ui_shot(sname, String(s[2]), float(s[3]))
				continue
			"shoggoth":
				# the Shoggoth hunting in the open, a few metres off, not yet coiled
				_expedition(int(s[2]), float(s[3]))
				for _i in range(90):
					GameState.shoggoth_stun = 0.0
					GameState.shoggoth_windup = 0.0
					GameState.shoggoth_lunging = 0.0
					GameState.shoggoth_state = "HUNT"
					GameState.shoggoth_x = GameState.player_x + 4.2
					GameState.invuln = 99.0
					GameState.heat = 100.0
					GameState.sanity = 100.0
					await get_tree().process_frame
				await _snap(sname)
				continue
			"elder":
				# beside the Awakened Elder Thing: standing (height 0) or on the wing (height > 0)
				_expedition(int(s[2]), -1.0)
				var et: Dictionary = _main.actors.elder_node
				var ex: float = float(et["x"]) + ELDER_SHOT_DX
				GameState.player_x = ex - 3.4
				GameState.player_dir = 1
				for c in _main.mythos.creatures:
					c["state"] = "RETREAT"
					c["timer"] = 999.0
				for _i in range(90):
					GameState.shoggoth_stun = 99.0
					GameState.shoggoth_x = ex - 30.0
					GameState.invuln = 99.0
					GameState.heat = 100.0
					GameState.sanity = 100.0
					# lamp off for the standing shot: lamplight alarms it, and an alarmed one opens its wings
					GameState.lamp_on = float(s[3]) > 0.0
					et["x"] = ex
					et["y"] = float(s[3])
					et["target_y"] = float(s[3])
					await get_tree().process_frame
				await _snap(sname)
				continue
			"caseboard":
				_campus("study", float(s[3]))
				GameState.campus_clues["telegram_read"] = true
				GameState.campus_clues["call_slip"] = true
				GameState.campus_preps["faculty_kit"] = true
				GameState.campus_preps["pabodie_blueprints"] = true
				await _settle(10)
				_main.modals.journal.toggle_journal()
		await _settle(70)
		await _snap(sname)
		if GameState.journal_open:
			_main.modals.journal.toggle_journal(false)
	get_tree().quit(0)


## One menu or modal on top of the game, then closed again.
func _ui_shot(sname: String, what: String, px: float) -> void:
	var m := _main.modals
	if what == "dialog" or what.begins_with("journal"):
		_campus("study", px)
	else:
		_expedition(1, px)
	await _settle(30)
	if what == "dialog":
		m.dialog.open_log(
			"TELEGRAM FROM THE BARQUE ARKHAM",
			"DYER STOP LAKE PARTY SILENT SINCE THE GALE STOP TEN TENTS FLATTENED STOP SPECIMENS MISSING STOP COME AT ONCE STOP\n\nThe paper is still cold from the wireless room. Someone has underlined SPECIMENS twice in red pencil.",
			"Wireless Office · 24 January 1931",
			[
				{"label": "Pin the telegram to the caseboard", "action": m.dialog.close_log},
				{"label": "Ask Pabodie about the drill blueprints", "action": m.dialog.close_log},
				{"label": "Burn it in the grate", "danger": true, "action": m.dialog.close_log},
				{"label": "Put it back", "subtle": true, "action": m.dialog.close_log},
			])
	elif what.begins_with("journal"):
		GameState.add_journal_note("shot_a", "mural", "ELDER MURAL I", "+20 Insight", "Five-pointed heads bowed over a city of cones and cubes; the carvers never repeat a line.")
		GameState.add_journal_note("shot_b", "note", "LAKE'S FIELD BOOK", "Camp", "Eight perfect specimens, fourteen in all. The dogs will not go near them.")
		m.journal.toggle_journal()
		m.journal.select_journal_tab(int(what.substr(7)))
	elif what == "card":
		# the game hides the card as soon as this timer runs out, so hold it open
		GameState.chapter_transition_timer = 99.0
		m.chapter_card.show_chapter_card()
		await _settle(60)
		await _snap(sname)
		GameState.chapter_transition_timer = 0.0
		m.chapter_card.hide_chapter_card()
		return
	elif what == "ending":
		GameState.trigger_ending("cold", "THE COLD TOOK HIM", GameState.cold_ending_body())
	elif what == "radio":
		m.radio.toggle_radio(true)
	elif what == "star_lock":
		m.star_lock.open_star_lock(func() -> void: pass, func() -> void: pass)
	elif what.begins_with("puzzle_"):
		m.puzzle.open_puzzle(what.substr(7), "shot_" + what, func() -> void: pass)
	elif what == "rubbing":
		m.rubbing.open_mural_rubbing({"id": "shot_mural", "label": "Elder Mural", "glyph": "STAR", "mural_idx": 0}, func() -> void: pass)
		for _i in range(6):
			m.rubbing.sweep_mural_charcoal()
	elif what == "workbench":
		_main.interactions._open_workbench_modal("CAMP STOVE & WORKBENCH", true)
	await _settle(70)
	await _snap(sname)
	m.dialog.close_log()
	m.journal.toggle_journal(false)
	m.radio.toggle_radio(false)
	m.star_lock.close_star_lock()
	m.puzzle.close_puzzle()
	m.rubbing.close_mural_rubbing()
	if GameState.ended:
		m.ending.hide_ending()
		GameState.ended = false
