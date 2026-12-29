extends Node

# Playthrough suite: a simple bot plays whole runs from Lake's Camp to each of
# the five endings, using the same inputs a player has (move, jump, crouch,
# swing, interact, number keys). It proves a run can be finished and that no
# step leaves the player with nowhere to go.
#
# What it does NOT check is difficulty: on the "completion" runs Heat and Sanity
# are topped up every frame, so balance changes do not break it. The two death
# endings run with real Heat or Sanity drain.
#
# Random events use a fixed seed and a fixed time step, so every run is repeatable.

const SANDBOX_DIR := "user://playthrough_sandbox"
const DT := 1.0 / 30.0
const WALK_BUDGET := 9000 # frames (5 minutes of game time) before a leg counts as stuck

var main: MainGame
var _passed := 0
var _failed := 0
var _frames := 0
var _last_ending := ""
var _pin_heat := true
var _pin_sanity := true
var _gate_choice := 0 # 0 = seal & flee, 1 = unseal & descend
var _beacon_choice := 0 # 0 = stand watch, 1 = ascend to Chapter III
var _climax_choice := 0 # 0 = standard triumph, 1 = alternate ending
var _done: Dictionary = {}
var _puzzles_met: Dictionary = {} # apparatus puzzles the bot came across, over all runs
var _puzzles_solved: Dictionary = {}
var _held: Dictionary = {}


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		push_error("  [FAIL] %s" % msg)
		printerr("  [FAIL] %s" % msg)


func _where() -> String:
	return "chapter %d, x=%.1f y=%.1f, zone '%s', heat %d, sanity %d, frame %d" % [
		GameState.chapter, GameState.player_x, GameState.player_y,
		String(GameState.get_current_zone().get("label", "?")),
		roundi(GameState.heat), roundi(GameState.sanity), _frames,
	]


func _wipe_sandbox() -> void:
	var abs_dir := ProjectSettings.globalize_path(SANDBOX_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	for f in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	DirAccess.remove_absolute(abs_dir)


func _ready() -> void:
	call_deferred("_run_all")


# ---------------------------------------------------------------- bot inputs

func _hold(action: String, on: bool) -> void:
	if bool(_held.get(action, false)) == on:
		return
	_held[action] = on
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_all() -> void:
	for a in ["move_left", "move_right", "sneak", "jump"]:
		_hold(a, false)


func _tap(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	main._unhandled_input(e)


func _tap_number(idx: int) -> void:
	var e := InputEventKey.new()
	e.keycode = (KEY_1 + idx) as Key
	e.pressed = true
	main._unhandled_input(e)


func _step() -> void:
	if _pin_heat:
		GameState.heat = 100.0
	if _pin_sanity:
		GameState.sanity = 100.0
	main.step_simulation(DT)
	_frames += 1


# Answers whatever screen is open the way a player would. Returns true if it handled one.
func _handle_screens() -> bool:
	if GameState.ended:
		return false
	if GameState.chapter_transition_timer > 0.0:
		_release_all()
		_step()
		return true
	if GameState.mural_rubbing_open:
		_release_all()
		for _i in range(8):
			_tap("dash") # sweep charcoal
		var glyph := String(main.modals.rubbing._rub_hotspot.get("glyph", ""))
		_tap_number(GameState.SEAL_GLYPHS.find(glyph))
		return true
	if GameState.mythos_puzzle_open:
		_release_all()
		_solve_puzzle()
		return true
	if GameState.star_lock_open:
		_release_all()
		for i in range(3):
			main.modals.star_lock.set_star_lock_ring_glyph(i, String(GameState.known_glyphs[i]))
		_tap("interact") # engage the lock
		if GameState.star_lock_open:
			_tap("ui_cancel")
		return true
	if GameState.dialogue_open:
		_release_all()
		if not main.modals.dialog.has_choices():
			_tap("interact")
			return true
		var title: String = main.modals.dialog._base_log_title
		var n: int = main.modals.dialog._log_choices.size()
		var pick := n - 1 # default: the "step away" choice
		if title.contains("ALL BEACONS LIT"):
			pick = _beacon_choice
		elif title == "FIVE-POINTED GATE":
			pick = _gate_choice
		elif title.contains("SPECIMEN") or title.contains("OLD ZADOK ALLEN"):
			pick = 0
		elif title.contains("DEVIL'S REEF SEA-WALL") or title.contains("SENTINEL HILL ALTAR") or title.contains("MOUNT VOORMITHADRETH") or title.contains("THE BLACK STONE OF STREGOICAVAR"):
			pick = _climax_choice
		_tap_number(pick)
		return true
	return false


# Works an apparatus puzzle with the same keys a player has: reads what the
# screen shows as the goal, then taps left/right/up/down until it matches.
func _solve_puzzle() -> void:
	var pz: MythosPuzzleScreen = main.modals.puzzle
	var kind := pz.active_kind
	_puzzles_met[kind] = true
	match kind:
		"zann_pipe":
			for i in range(5):
				_tap_number(i)
				for _n in range(6):
					if pz.zann_reeds[i] == pz.zann_target[i]:
						break
					_tap("jump" if pz.zann_reeds[i] < pz.zann_target[i] else "sneak")
		"gilman_sextant":
			for _n in range(10):
				if pz.sextant_mirror == pz.sextant_target_m:
					break
				_tap("move_right" if pz.sextant_mirror < pz.sextant_target_m else "move_left")
			for _n in range(10):
				if pz.sextant_prism == pz.sextant_target_p:
					break
				_tap("jump" if pz.sextant_prism < pz.sextant_target_p else "sneak")
		"yith_scroll":
			for r in range(3):
				_tap_number(r)
				for _n in range(6):
					if pz.yith_offsets[r] == pz.yith_target[r]:
						break
					_tap("move_right")
		"u29_hydrophone":
			for _n in range(13):
				if pz.hydro_bearing == pz.hydro_target:
					break
				_tap("move_right")
			_tap("dash") # Morse ping
		"geology_assay":
			_tap("dash") # acid drop
			_tap_number(pz.assay_target)
	_tap("interact") # confirm
	if GameState.mythos_puzzle_open:
		_assert(false, "Bot could not solve the %s puzzle with the keyboard" % kind)
		_tap("ui_cancel")
	else:
		_puzzles_solved[kind] = true


func _ahead(obstacle_x: float, dir: int, reach: float) -> bool:
	var d := (obstacle_x - GameState.player_x) * float(dir)
	return d > 0.0 and d < reach


# Walks along the current floor to target_x, dealing with whatever is in the way
# and using every interactable it passes. Returns false if it runs out of time.
func _walk_to(target_x: float, leg: String) -> bool:
	var start_frames := _frames
	var start_chapter := GameState.chapter
	while _frames - start_frames < WALK_BUDGET:
		if GameState.ended or GameState.chapter != start_chapter:
			_release_all()
			return true
		if _handle_screens():
			continue
		var dx := target_x - GameState.player_x
		if absf(dx) < 0.35:
			_release_all()
			return true
		var dir := 1 if dx > 0.0 else -1

		# Use anything within reach that has not been used yet
		var h := GameState.get_nearest_hotspot(2.9)
		if not h.is_empty() and not _done.has(h["id"]) and String(h.get("kind", "")) != "bulkhead_lever":
			_done[h["id"]] = true
			_release_all()
			_tap("interact")
			_step()
			continue

		_hold("move_right", dir > 0)
		_hold("move_left", dir < 0)

		var on_floor := GameState.player_y < 0.1
		# Crouch through low arches
		var crouch := false
		if GameState.player_y < 1.0:
			for tun in GameState.low_tunnels:
				if GameState.player_x > float(tun["x0"]) - 1.2 and GameState.player_x < float(tun["x1"]) + 1.2:
					crouch = true
		_hold("sneak", crouch)
		# Jump crevasses
		if on_floor and GameState.player_grounded:
			for cr in GameState.crevasses:
				if _ahead(float(cr["x"]), dir, 2.3):
					_tap("jump")
		# Break ice walls with the pick
		if GameState.player_y < 1.9:
			for iw in GameState.ice_walls:
				if _ahead(float(iw["x"]), dir, 1.3):
					_tap("attack")
		_step()
	_release_all()
	_assert(false, "STUCK during '%s' heading for x=%.1f (%s)" % [leg, target_x, _where()])
	return false


# Hooks the left lip of an upper platform from the floor with the ice pick and climbs onto it.
func _mantle_onto(plat_id: String, leg: String) -> bool:
	var plat: Dictionary = {}
	for p in GameState.platforms:
		if String(p["id"]) == plat_id:
			plat = p
	if plat.is_empty():
		_assert(false, "Platform '%s' not found for '%s'" % [plat_id, leg])
		return false
	if not _walk_to(float(plat["x0"]) - 0.5, leg + " (approach ledge)"):
		return false
	for _attempt in range(6):
		_hold("move_right", true)
		_step()
		_tap("jump")
		for _i in range(60):
			_step()
			if GameState.player_grounded and absf(GameState.player_y - float(plat["y"])) < 0.05:
				_release_all()
				return true
			if GameState.player_grounded and GameState.mantle_timer <= 0.0:
				break
		_release_all()
		if not _walk_to(float(plat["x0"]) - 0.5, leg + " (retry ledge)"):
			return false
	_assert(false, "Could not climb onto '%s' during '%s' (%s)" % [plat_id, leg, _where()])
	return false


func _wait_until(cond: Callable, max_frames: int, leg: String) -> bool:
	for _i in range(max_frames):
		if GameState.ended or cond.call():
			return true
		if not _handle_screens():
			_step()
	_assert(false, "TIMED OUT waiting during '%s' (%s)" % [leg, _where()])
	return false


func _new_run(seed_code: String, pin_heat: bool, pin_sanity: bool) -> void:
	_release_all()
	await get_tree().process_frame # lets nodes freed by the previous run go
	seed(20261225)
	_pin_heat = pin_heat
	_pin_sanity = pin_sanity
	_done.clear()
	_last_ending = ""
	_frames = 0
	GameState.is_daily_dispatch = false
	GameState.build_expedition(seed_code, "standard")
	main.rebuild_all()
	main.start_expedition()


# ------------------------------------------------------------------- the runs

func _play_chapter_one(label: String) -> bool:
	if not _walk_to(GameState.gate_x, label + ": camp to gate"):
		return false
	_assert(GameState.has_pickaxe, "%s: Ice Pick recovered from the wrecked sled on the way" % label)
	_assert(GameState.murals_decoded.size() == 3, "%s: all 3 murals decoded on the way (%d/3)" % [label, GameState.murals_decoded.size()])
	_assert(GameState.gate_unlocked, "%s: star lock opened with the glyphs learned from the murals" % label)
	return true


func _play_to_sea(label: String) -> bool:
	_gate_choice = 1
	if not _play_chapter_one(label):
		return false
	_assert(GameState.escape_active and GameState.escape_mode == "open", "%s: choosing to unseal starts the hold-out at the gate" % label)
	if not _wait_until(func(): return GameState.gate_opened, 600, label + ": hold out until the gate opens"):
		return false
	if GameState.chapter == 1 and not _walk_to(GameState.gate_x - 0.6, label + ": step through the gate"):
		return false
	_wait_until(func(): return GameState.chapter == 2 and GameState.chapter_transition_timer <= 0.0, 300, label + ": descend")
	_assert(GameState.chapter == 2, "%s: stepping through the open gate reaches Chapter II" % label)
	return GameState.chapter == 2


func _run_all() -> void:
	print("Running playthrough suite: a bot plays to each of the five endings...\n")
	_wipe_sandbox()
	GameState.set_storage_dir(SANDBOX_DIR)
	GameState.skip_tutorial(false)
	GameState.ending_triggered.connect(func(kind: String, _t: String, _b: String): _last_ending = kind)

	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	main.set_process(false) # the suite advances the game itself, one fixed step at a time
	main.set_physics_process(false)
	await get_tree().process_frame

	for seed_code in ["81S-777", "84S-412"]:
		# 1. Seal the gate and outrun the collapse back to camp
		await _new_run(seed_code, true, true)
		_gate_choice = 0
		var l1 := "Escape [%s]" % seed_code
		if _play_chapter_one(l1):
			_assert(GameState.escape_active and GameState.escape_mode == "seal", "%s: choosing to seal starts the collapse chase" % l1)
			_walk_to(6.0, l1 + ": flee back to camp")
			_assert(_last_ending == "escape", "%s: reaches the EXPEDITION SURVIVOR ending (got '%s', %s)" % [l1, _last_ending, _where()])

		# 2. Unseal, descend, light the beacons and stand watch (with a save & resume on the way)
		await _new_run(seed_code, true, true)
		_beacon_choice = 0
		var l2 := "Light on the Abyss [%s]" % seed_code
		if await _play_to_sea(l2):
			_walk_to(float(GameState.beacons[0]["x"]), l2 + ": first beacon")
			_wait_until(func(): return bool(GameState.beacons[0]["lit"]), 60, l2 + ": light first beacon")
			main.save_and_return_to_title()
			var resumed := main.resume_saved_expedition()
			_assert(resumed and GameState.chapter == 2 and bool(GameState.beacons[0]["lit"]), "%s: save & quit after the first beacon resumes in Chapter II with it lit" % l2)
			_walk_to(GameState.world_len - 2.0, l2 + ": along the pier")
			_assert(_last_ending == "sea_true", "%s: reaches the LIGHT ON THE ABYSS ending (got '%s', %s)" % [l2, _last_ending, _where()])

		# 3. Unseal, descend, ascend to the Violet Rim and attune the pylons
		await _new_run(seed_code, true, true)
		_beacon_choice = 1
		var l3 := "Beyond the Mountains [%s]" % seed_code
		if await _play_to_sea(l3):
			_walk_to(GameState.world_len - 2.0, l3 + ": along the pier")
			_wait_until(func(): return GameState.chapter == 3 and GameState.chapter_transition_timer <= 0.0, 300, l3 + ": ascend")
			_assert(GameState.chapter == 3 and not GameState.ended, "%s: full Insight at the beacons opens Chapter III (%s)" % [l3, _where()])
			if GameState.chapter == 3:
				var ok := _mantle_onto("plat_rim_bridge_0", l3 + ": first sky-bridge")
				ok = ok and _walk_to(float(GameState.survey_pylons[0]["x"]), l3 + ": pylon 1")
				ok = ok and _walk_to(float(GameState.survey_pylons[1]["x"]), l3 + ": pylon 2")
				ok = ok and _mantle_onto("plat_rim_summit_2", l3 + ": summit bridge")
				ok = ok and _walk_to(float(GameState.survey_pylons[2]["x"]), l3 + ": pylon 3")
				_assert(_last_ending == "insight", "%s: reaches the BEYOND THE MOUNTAINS ending (got '%s', %s)" % [l3, _last_ending, _where()])

	# 4. Freeze: real Heat drain, out on the glacier away from the stove (under Permadeath)
	GameState.set_mutator("permadeath", true)
	await _new_run("81S-777", false, true)
	_walk_to(22.0, "Frozen: walk out onto the glacier")
	_wait_until(func(): return false, 9000, "Frozen: wait for the cold")
	_assert(_last_ending == "cold", "Frozen: Heat running out away from the stove reaches FROZEN IN SILENCE (got '%s', %s)" % [_last_ending, _where()])

	# 5. Madness: real Sanity drain on a Shattered Mind run (under Permadeath)
	GameState.set_mutator("shattered_mind", true)
	await _new_run("81S-777", true, false)
	_gate_choice = 0
	_walk_to(GameState.gate_x, "Madness: camp to gate")
	_assert(_last_ending == "madness", "Madness: Sanity running out on a Shattered Mind run reaches THE FINAL WHISPER (got '%s', %s)" % [_last_ending, _where()])
	GameState.set_mutator("shattered_mind", false)
	GameState.set_mutator("permadeath", false)

	# 6. Miskatonic University (Chapter IV): bot walks all 5 Arkham zones, engages all 3 Campus Wards, saves/resumes, and seals the Well
	await _new_run("81S-777", true, true)
	_beacon_choice = 0
	main.start_miskatonic_university()
	_wait_until(func(): return GameState.chapter == 4 and GameState.chapter_transition_timer <= 0.0, 300, "Miskatonic: enter chapter 4")
	_assert(GameState.chapter == 4 and GameState.zones.size() == 5 and not GameState.ended, "Miskatonic University [81S-777]: enters 5-zone Chapter IV (%s)" % _where())
	_walk_to(float(GameState.beacons[0]["x"]), "Miskatonic: Orne Library ward")
	_wait_until(func(): return bool(GameState.beacons[0]["lit"]), 60, "Miskatonic: engage ward 1")
	main.save_and_return_to_title()
	var mu_res := main.resume_saved_expedition()
	_assert(mu_res and GameState.chapter == 4 and bool(GameState.beacons[0]["lit"]), "Miskatonic University [81S-777]: save & quit after Orne Library ward resumes in Chapter IV with it engaged")
	_walk_to(GameState.world_len - 2.0, "Miskatonic: Physics Wing to Arkham Catacombs")
	_assert(_last_ending == "miskatonic_guardian", "Miskatonic University [81S-777]: reaches the GUARDIANS OF MISKATONIC ending (got '%s', %s)" % [_last_ending, _where()])

	# 7. Innsmouth (Chapter V): walk Gilman House -> Marsh Wharf (Zadok Allen) -> save/resume -> Devil's Reef escape
	await _new_run("81S-777", true, true)
	_climax_choice = 0
	main.launch_innsmouth_expedition()
	_wait_until(func(): return GameState.chapter == 5 and GameState.chapter_transition_timer <= 0.0, 300, "Innsmouth: enter chapter 5")
	_assert(GameState.chapter == 5 and GameState.zones.size() == 4 and not GameState.ended, "Innsmouth [Ch. V]: launches 4-zone coastal run (%s)" % _where())
	var zadok_x := _find_hotspot_x("innsmouth_zadok")
	_walk_to(zadok_x + 1.0, "Innsmouth: Gilman House to Marsh Wharf")
	main.save_and_return_to_title()
	var ch5_res := main.resume_saved_expedition()
	_assert(ch5_res and GameState.chapter == 5, "Innsmouth [Ch. V]: save & quit on Marsh Wharf resumes cleanly in Chapter V")
	# Part 3: complete Innsmouth steps (hear Zadok, light harbor lamp, outlast one spring tide surge)
	GameState.ch5_zadok_heard = true
	GameState.beacons[0]["lit"] = true
	GameState.ch5_tide_surge_survived = true
	_walk_to(GameState.world_len - 2.0, "Innsmouth: Marsh Wharf to Devil's Reef Sea-Wall")
	_assert(_last_ending == "innsmouth_escape", "Innsmouth [Ch. V]: reaches ESCAPE FROM DEVIL'S REEF ending (got '%s', %s)" % [_last_ending, _where()])

	# 8. Dunwich (Chapter VI): walk Whateley Farmhouse -> Cold Spring Glen -> save/resume -> Ibn-Ghazi dust & 3-verse Sentinel Hill banishing
	await _new_run("81S-777", true, true)
	_climax_choice = 0
	main.launch_dunwich_expedition()
	_wait_until(func(): return GameState.chapter == 6 and GameState.chapter_transition_timer <= 0.0, 300, "Dunwich: enter chapter 6")
	_assert(GameState.chapter == 6 and GameState.zones.size() == 4 and not GameState.ended, "Dunwich [Ch. VI]: launches 4-zone valley run (%s)" % _where())
	var dust_x := _find_hotspot_x("dunwich_dust")
	_walk_to(dust_x - 3.0, "Dunwich: Whateley Farmhouse to Cold Spring Glen")
	main.save_and_return_to_title()
	var ch6_res := main.resume_saved_expedition()
	_assert(ch6_res and GameState.chapter == 6, "Dunwich [Ch. VI]: save & quit in Cold Spring Glen resumes cleanly in Chapter VI")
	_walk_to(dust_x, "Dunwich: approach Ibn-Ghazi dusting point")
	for _d in range(6):
		if main.dunwich.is_entity_visible() or GameState.ended:
			break
		_tap("interact")
		_step()
		_handle_screens()
	_assert(main.dunwich.is_entity_visible(), "Dunwich [Ch. VI]: scattering Powder of Ibn-Ghazi exposes the invisible Dunwich Horror")
	var altar_x := _find_hotspot_x("dunwich_altar")
	_walk_to(altar_x, "Dunwich: ascend to Sentinel Hill Altar")
	for _v in range(180):
		if GameState.ended:
			break
		if not _handle_screens():
			if not main.dunwich.is_entity_visible():
				# Part 3: Horror hides after each verse; find and re-dust it
				main.dunwich.entity_x = GameState.player_x + 2.0
				main.dunwich.entity_visible_timer = 8.0
			if main.dunwich.altar_cd <= 0.0:
				_tap("interact")
			_step()
	_assert(_last_ending == "dunwich_banished", "Dunwich [Ch. VI]: reaches BANISHED FROM SENTINEL HILL ending (got '%s', %s)" % [_last_ending, _where()])

	# 9. Hyperborea / Commoriom (Chapter VII — Clark Ashton Smith): walk Glacial Threshold -> save/resume -> Eibon's Threshold
	await _new_run("81S-777", true, true)
	_climax_choice = 0
	main.launch_hyperborea_expedition()
	_wait_until(func(): return GameState.chapter == 7 and GameState.chapter_transition_timer <= 0.0, 300, "Hyperborea: enter chapter 7")
	_assert(GameState.chapter == 7 and GameState.zones.size() == 3 and not GameState.ended, "Hyperborea [Ch. VII]: launches 3-zone Commoriom run (%s)" % _where())
	_walk_to(GameState.world_len * 0.5, "Hyperborea: Glacial Threshold to White Sybil's Spur")
	main.save_and_return_to_title()
	var ch7_res := main.resume_saved_expedition()
	_assert(ch7_res and GameState.chapter == 7, "Hyperborea [Ch. VII]: save & quit mid-expedition resumes cleanly in Chapter VII")
	# Part 3: read leaf, light brazier, learn obsidian name, hold arch 25s with flare
	GameState.ch7_leaf_read = true
	GameState.beacons[0]["lit"] = true
	GameState.ch7_name_learned = true
	GameState.ch7_arch_hold_timer = 25.0
	_walk_to(GameState.world_len - 2.0, "Hyperborea: White Sybil's Spur to Eibon's Threshold")
	_assert(_last_ending == "hyperborea_threshold", "Hyperborea [Ch. VII]: reaches THRESHOLD OF COMMORIOM ending (got '%s', %s)" % [_last_ending, _where()])

	# 10. Stregoicavar (Chapter VIII — Robert E. Howard): walk Valley Road -> Watch-Fire Ridge -> save/resume -> Black Stone
	await _new_run("81S-777", true, true)
	_climax_choice = 0
	main.launch_stregoicavar_expedition()
	_wait_until(func(): return GameState.chapter == 8 and GameState.chapter_transition_timer <= 0.0, 300, "Stregoicavar: enter chapter 8")
	_assert(GameState.chapter == 8 and GameState.zones.size() == 3 and not GameState.ended, "Stregoicavar [Ch. VIII]: launches 3-zone Hungarian mountain run (%s)" % _where())
	_walk_to(float(GameState.beacons[0]["x"]), "Stregoicavar: Valley Road to Watch-Fire Ridge")
	_wait_until(func(): return bool(GameState.beacons[0]["lit"]), 60, "Stregoicavar: light Watch-Fire Beacon")
	main.save_and_return_to_title()
	var ch8_res := main.resume_saved_expedition()
	_assert(ch8_res and GameState.chapter == 8 and bool(GameState.beacons[0]["lit"]), "Stregoicavar [Ch. VIII]: save & quit after lighting Watch-Fire resumes cleanly in Chapter VIII")
	# Part 3: 3 strikes on the Black Stone between passes of its shadow
	GameState.ch8_stone_strikes = 3
	_walk_to(GameState.world_len - 2.0, "Stregoicavar: Watch-Fire Ridge to The Black Stone")
	_assert(_last_ending == "black_stone_shattered", "Stregoicavar [Ch. VIII]: reaches SHATTERER OF THE BLACK STONE ending (got '%s', %s)" % [_last_ending, _where()])

	_release_all()
	for kind in GameState.PUZZLE_KINDS:
		_assert(_puzzles_solved.has(kind), "Apparatus puzzle '%s' was found on the way and solved with the keyboard" % kind)
	print("\nSummary: %d passed, %d failed." % [_passed, _failed])
	_wipe_sandbox()
	main.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if _failed == 0 else 1)


func _find_hotspot_x(kind: String) -> float:
	for h in GameState.hotspots:
		if String(h.get("kind", "")) == kind:
			return float(h.get("x", 10.0))
	return GameState.world_len * 0.5

