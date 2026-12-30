class_name RpgState
extends RefCounted
## Runtime state, dialogue engine, and dedicated save persistence for the Detective RPG.
## Stored completely separately from classic action expedition saves (save_rpg_slot_*.json).

const SAVE_VERSION := 1
const RPG_SLOT_COUNT := 3
const STUDY_EXPLORE_GROUP := "S1-030"
const STUDY_SPAWN_POS := Vector2(13.4, 0.35)

var active: bool = false
var case_id: String = "case_one"
var scene_id: String = "S1"
var room_id: String = "study"
var current_line_id: String = ""
var awaiting_room_explore: bool = false
var scene_ended: bool = false
var gedney_arrived: bool = false
var gedney_departed: bool = false
var active_focus: String = "desk"

var skills: Dictionary = {}
var initial_trust: Dictionary = {}
var trust: Dictionary = {}
var trust_min: int = 0
var trust_max: int = 5
var trust_log: Array = [] # Array of {"who": String, "delta": int, "value": int, "scene": String}
var clues: Array[String] = []
var flags: Dictionary = {}
var used_once: Dictionary = {}
var applied_effect_lines: Dictionary = {}
var transcript: Array = [] # Entries rendered in the right-hand dialogue panel
var last_check_result: Dictionary = {}

var player_x: float = STUDY_SPAWN_POS.x
var player_z: float = STUDY_SPAWN_POS.y
var player_dir: int = 1
var active_slot: int = 1

var dice_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _case_data: Dictionary = {}
var _clues_data: Dictionary = {}
var _start_data: Dictionary = {}


func _init() -> void:
	dice_rng.randomize()


func set_dice_seed(seed_value: int) -> void:
	dice_rng.seed = seed_value


func _ensure_loaded() -> void:
	if _case_data.is_empty():
		_case_data = RpgContentLoader.load_case_one()
	if _clues_data.is_empty():
		_clues_data = RpgContentLoader.load_clues_case_one()
	if _start_data.is_empty():
		_start_data = RpgContentLoader.load_start()


func start_new_case(storage_dir: String, slot_idx: int = -1, preserve_rng_seed: bool = false) -> bool:
	_ensure_loaded()
	if _case_data.is_empty() or _start_data.is_empty():
		return false
	if slot_idx >= 1 and slot_idx <= RPG_SLOT_COUNT:
		active_slot = slot_idx
	if not preserve_rng_seed:
		dice_rng.randomize()
	active = true
	case_id = String(_case_data.get("case", "case_one"))
	scene_id = "S1"
	var sc := get_current_scene()
	room_id = String(sc.get("room", "study"))
	skills = (_start_data.get("skills", {}) as Dictionary).duplicate(true)
	trust_min = int(_start_data.get("trust_min", 0))
	trust_max = int(_start_data.get("trust_max", 5))
	initial_trust = (_start_data.get("trust", {}) as Dictionary).duplicate(true)
	trust = initial_trust.duplicate(true)
	trust_log.clear()
	clues.clear()
	flags.clear()
	used_once.clear()
	applied_effect_lines.clear()
	transcript.clear()
	last_check_result.clear()
	awaiting_room_explore = false
	scene_ended = false
	gedney_arrived = false
	gedney_departed = false
	active_focus = "desk"
	player_x = STUDY_SPAWN_POS.x
	player_z = STUDY_SPAWN_POS.y
	player_dir = 1

	var start_lid := String(sc.get("start", "S1-010"))
	_enter_line(start_lid, true)
	# Save automatically at the start of the scene.
	save_to_slot(storage_dir, active_slot)
	return true


func get_current_scene() -> Dictionary:
	_ensure_loaded()
	var scenes: Dictionary = _case_data.get("scenes", {})
	return scenes.get(scene_id, {})


func get_scene_title() -> String:
	return String(get_current_scene().get("title", "Professor's Study"))


func get_scene_datetime() -> String:
	var sc := get_current_scene()
	return RpgContentLoader.format_scene_datetime(String(sc.get("date", "")), String(sc.get("time", "")))


func get_line(line_id: String) -> Dictionary:
	var lines_by_id: Dictionary = get_current_scene().get("lines_by_id", {})
	return lines_by_id.get(line_id, {})


func get_current_line() -> Dictionary:
	return get_line(current_line_id)


func get_clue_def(clue_id: String) -> Dictionary:
	_ensure_loaded()
	var by_id: Dictionary = _clues_data.get("clues_by_id", {})
	return by_id.get(clue_id, {})


func get_all_clues() -> Array:
	_ensure_loaded()
	return _clues_data.get("clues", [])


func get_all_conclusions() -> Array:
	_ensure_loaded()
	return _clues_data.get("conclusions", [])


func is_in_choice_group() -> bool:
	var ln := get_current_line()
	return not ln.is_empty() and String(ln.get("group", "")) != ""


func is_room_explore_active() -> bool:
	if not active or scene_ended:
		return false
	return awaiting_room_explore and _current_group_id() == STUDY_EXPLORE_GROUP


func _current_group_id() -> String:
	return String(get_current_line().get("group", ""))


func get_available_choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var grp_id := _current_group_id()
	if grp_id == "":
		return out
	var groups: Dictionary = get_current_scene().get("groups", {})
	for ln_v in (groups.get(grp_id, []) as Array):
		var ln: Dictionary = ln_v as Dictionary
		var once_key := String(ln.get("once", ""))
		if once_key != "" and bool(used_once.get(once_key, false)):
			continue
		out.append(ln)
	return out


func is_choice_available(choice_id: String) -> bool:
	for ch in get_available_choices():
		if String(ch.get("id", "")) == choice_id:
			return true
	return false


func get_skill(skill_key: String) -> int:
	return clampi(int(skills.get(skill_key, 1)), 1, 5)


func get_trust(who: String) -> int:
	return clampi(int(trust.get(who, 0)), trust_min, trust_max)


func get_trust_delta_from_start(who: String) -> int:
	return get_trust(who) - int(initial_trust.get(who, 0))


func _apply_effects(ln: Dictionary) -> void:
	var lid := String(ln.get("id", ""))
	if lid == "" or bool(applied_effect_lines.get(lid, false)):
		return
	applied_effect_lines[lid] = true
	var effs: Variant = ln.get("effects", [])
	if not (effs is Array):
		return
	for eff_v in (effs as Array):
		if not (eff_v is Dictionary):
			continue
		var eff: Dictionary = eff_v as Dictionary
		if eff.has("clue"):
			var cid := String(eff["clue"])
			if cid != "" and not clues.has(cid):
				clues.append(cid)
		if eff.has("trust"):
			var who := String(eff["trust"])
			var delta := int(eff.get("delta", 0))
			if who != "" and delta != 0:
				var cur := get_trust(who)
				var nxt := clampi(cur + delta, trust_min, trust_max)
				trust[who] = nxt
				trust_log.append({
					"who": who,
					"delta": delta,
					"value": nxt,
					"scene": scene_id,
				})
		if eff.has("flag"):
			var fl := String(eff["flag"])
			if fl != "":
				flags[fl] = true


func _enter_line(target_id: String, clear_transcript: bool = false) -> void:
	if target_id == "END":
		scene_ended = true
		awaiting_room_explore = false
		return
	var ln := get_line(target_id)
	if ln.is_empty():
		scene_ended = true
		awaiting_room_explore = false
		return
	current_line_id = target_id
	if clear_transcript:
		transcript.clear()

	# Scene 1 doorway choreography tied to exact story line IDs.
	if scene_id == "S1":
		if target_id == "S1-110":
			gedney_arrived = true
			gedney_departed = false
			active_focus = "door"
		elif target_id == "S1-280":
			gedney_departed = true

	var grp := String(ln.get("group", ""))
	if grp != "":
		if scene_id == "S1" and grp == STUDY_EXPLORE_GROUP:
			awaiting_room_explore = true
			active_focus = "explore"
		else:
			awaiting_room_explore = false
		return

	awaiting_room_explore = false
	_apply_effects(ln)
	transcript.append({
		"kind": "line",
		"id": target_id,
		"speaker": String(ln.get("speaker", "")),
		"type": String(ln.get("type", "examine")),
		"text": String(ln.get("text", "")),
	})

	# If the line immediately transitions into an in-dialogue choice group (not room explore),
	# expose those choices directly below this line so the player sees the prompt + choices together,
	# matching the concept layout.
	var nxt := String(ln.get("next", ""))
	if nxt != "" and nxt != "END":
		var nxt_ln := get_line(nxt)
		var nxt_grp := String(nxt_ln.get("group", ""))
		if nxt_grp != "" and not (scene_id == "S1" and nxt_grp == STUDY_EXPLORE_GROUP):
			current_line_id = nxt


## Advances a non-choice line (pressing Continue / Interact / Click).
## Returns the new state: "line", "choices", "explore", or "end".
func advance_line() -> String:
	if not active or scene_ended:
		return "end"
	if is_in_choice_group():
		return "explore" if is_room_explore_active() else "choices"
	var ln := get_current_line()
	var nxt := String(ln.get("next", ""))
	_enter_line(nxt, false)
	if scene_ended:
		return "end"
	if is_room_explore_active():
		return "explore"
	if is_in_choice_group():
		return "choices"
	return "line"


## Selects a choice from the active choice group (either from a Study object label
## in S1-030 or from the right-hand dialogue panel).
func select_choice(choice_id: String, clear_beat: bool = false) -> Dictionary:
	if not active or scene_ended:
		return {"ok": false}
	var chosen: Dictionary = {}
	for ch in get_available_choices():
		if String(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false}

	var obj_focus := RpgStudyStage.focus_for_choice_id(choice_id)
	if obj_focus != "":
		active_focus = obj_focus

	var once_key := String(chosen.get("once", ""))
	if once_key != "":
		used_once[once_key] = true

	if clear_beat:
		transcript.clear()

	# spoken: true means Dyer says the choice aloud — show it as his line in the transcript.
	if bool(chosen.get("spoken", false)):
		transcript.append({
			"kind": "line",
			"id": choice_id,
			"speaker": String(chosen.get("speaker", "dyer")),
			"type": "says",
			"text": String(chosen.get("text", "")),
		})

	var check_result: Dictionary = {}
	var next_id := ""
	if chosen.has("check") and chosen["check"] is Dictionary:
		var chk: Dictionary = chosen["check"]
		var sk := String(chk.get("skill", "fieldcraft"))
		var diff := int(chk.get("difficulty", 8))
		check_result = RpgDice.roll_check(sk, get_skill(sk), diff, dice_rng)
		last_check_result = check_result
		transcript.append({
			"kind": "check_result",
			"check": check_result.duplicate(true),
		})
		next_id = String(chk.get("on_pass" if bool(check_result["passed"]) else "on_fail", "END"))
	else:
		last_check_result.clear()
		next_id = String(chosen.get("next", "END"))

	_enter_line(next_id, false)
	return {
		"ok": true,
		"choice": chosen,
		"check_result": check_result,
		"next_id": next_id,
	}


# ---------------------------------------------------------------------------
# Dedicated RPG Save Slots (never collides with classic save_run.json / save_slot_*.json)
# ---------------------------------------------------------------------------

static func rpg_slot_filename(slot_idx: int) -> String:
	return "save_rpg_slot_%d.json" % clampi(slot_idx, 1, RPG_SLOT_COUNT)


static func rpg_slot_path(storage_dir: String, slot_idx: int) -> String:
	return SaveStore.join_dir(storage_dir, rpg_slot_filename(slot_idx))


func serialize() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"case_id": case_id,
		"scene_id": scene_id,
		"room_id": room_id,
		"current_line_id": current_line_id,
		"awaiting_room_explore": awaiting_room_explore,
		"scene_ended": scene_ended,
		"gedney_arrived": gedney_arrived,
		"gedney_departed": gedney_departed,
		"active_focus": active_focus,
		"skills": skills.duplicate(true),
		"initial_trust": initial_trust.duplicate(true),
		"trust": trust.duplicate(true),
		"trust_min": trust_min,
		"trust_max": trust_max,
		"trust_log": trust_log.duplicate(true),
		"clues": clues.duplicate(),
		"flags": flags.duplicate(true),
		"used_once": used_once.duplicate(true),
		"applied_effect_lines": applied_effect_lines.duplicate(true),
		"transcript": transcript.duplicate(true),
		"last_check_result": last_check_result.duplicate(true),
		"player_x": player_x,
		"player_z": player_z,
		"player_dir": player_dir,
	}


func deserialize(d: Dictionary) -> bool:
	_ensure_loaded()
	if d.is_empty() or not d.has("scene_id") or not d.has("current_line_id"):
		return false
	var sid := String(d.get("scene_id", "S1"))
	var scenes: Dictionary = _case_data.get("scenes", {})
	if not scenes.has(sid):
		return false
	active = true
	case_id = String(d.get("case_id", "case_one"))
	scene_id = sid
	room_id = String(d.get("room_id", String((scenes[sid] as Dictionary).get("room", "study"))))
	current_line_id = String(d.get("current_line_id", ""))
	awaiting_room_explore = bool(d.get("awaiting_room_explore", false))
	scene_ended = bool(d.get("scene_ended", false))
	gedney_arrived = bool(d.get("gedney_arrived", false))
	gedney_departed = bool(d.get("gedney_departed", false))
	active_focus = String(d.get("active_focus", "door" if gedney_arrived else ("explore" if awaiting_room_explore else "desk")))
	skills = (d.get("skills", _start_data.get("skills", {})) as Dictionary).duplicate(true)
	trust_min = int(d.get("trust_min", 0))
	trust_max = int(d.get("trust_max", 5))
	initial_trust = (d.get("initial_trust", _start_data.get("trust", {})) as Dictionary).duplicate(true)
	trust = (d.get("trust", initial_trust) as Dictionary).duplicate(true)
	trust_log = (d.get("trust_log", []) as Array).duplicate(true)
	clues.clear()
	var raw_clues: Variant = d.get("clues", [])
	if raw_clues is Array:
		for c in (raw_clues as Array):
			var cs := String(c)
			if cs != "" and not clues.has(cs):
				clues.append(cs)
	flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	used_once = (d.get("used_once", {}) as Dictionary).duplicate(true)
	applied_effect_lines = (d.get("applied_effect_lines", {}) as Dictionary).duplicate(true)
	transcript = (d.get("transcript", []) as Array).duplicate(true)
	last_check_result = (d.get("last_check_result", {}) as Dictionary).duplicate(true)
	player_x = float(d.get("player_x", STUDY_SPAWN_POS.x))
	player_z = float(d.get("player_z", STUDY_SPAWN_POS.y))
	player_dir = int(d.get("player_dir", 1))
	return true


func save_to_slot(storage_dir: String, slot_idx: int = -1) -> bool:
	if not active or scene_ended:
		return false
	var target_slot := active_slot if slot_idx < 1 else clampi(slot_idx, 1, RPG_SLOT_COUNT)
	active_slot = target_slot
	var path := rpg_slot_path(storage_dir, target_slot)
	return SaveStore.write_json_atomic(path, serialize())


func load_from_slot(storage_dir: String, slot_idx: int = -1) -> bool:
	var target_slot := active_slot if slot_idx < 1 else clampi(slot_idx, 1, RPG_SLOT_COUNT)
	var path := rpg_slot_path(storage_dir, target_slot)
	var res := SaveStore.read_json_with_backup(path)
	if not bool(res.get("ok", false)):
		return false
	var ok := deserialize(res["data"] as Dictionary)
	if ok:
		active_slot = target_slot
	return ok


static func delete_slot(storage_dir: String, slot_idx: int) -> void:
	SaveStore.remove_with_backups(rpg_slot_path(storage_dir, slot_idx))


static func summarize_slot(storage_dir: String, slot_idx: int) -> Dictionary:
	var path := rpg_slot_path(storage_dir, slot_idx)
	var res := SaveStore.read_json_with_backup(path)
	if not bool(res.get("ok", false)):
		return {}
	var d: Dictionary = res["data"]
	var sid := String(d.get("scene_id", ""))
	if sid == "":
		return {}
	var case_d := RpgContentLoader.load_case_one()
	var sc: Dictionary = (case_d.get("scenes", {}) as Dictionary).get(sid, {})
	var raw_clues: Variant = d.get("clues", [])
	var clue_n := (raw_clues as Array).size() if raw_clues is Array else 0
	return {
		"slot": clampi(slot_idx, 1, RPG_SLOT_COUNT),
		"scene_id": sid,
		"title": String(sc.get("title", "Professor's Study")),
		"datetime": RpgContentLoader.format_scene_datetime(String(sc.get("date", "")), String(sc.get("time", ""))),
		"clues": clue_n,
		"gedney_arrived": bool(d.get("gedney_arrived", false)),
	}
