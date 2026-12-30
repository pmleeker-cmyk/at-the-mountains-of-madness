class_name RpgState
extends RefCounted
## Runtime state, dialogue engine, Show Clue state machine, and dedicated save persistence
## for the Detective RPG (Scenes 1-3 in Job 2).
## Stored completely separately from classic action expedition saves (save_rpg_slot_*.json).

const SAVE_VERSION := 2
const RPG_SLOT_COUNT := 3
const STUDY_EXPLORE_GROUP := "S1-030"
const STUDY_SPAWN_POS := Vector2(13.4, 0.35)
const SHOW_CLUE_CHOICE_ID := "__show_clue__"
const PLAYABLE_SCENES: Array[String] = ["S1", "S2", "S3"]

var active: bool = false
var case_id: String = "case_one"
var scene_id: String = "S1"
var room_id: String = "study"
var current_line_id: String = ""
var awaiting_room_explore: bool = false
var scene_ended: bool = false
var game_ended: bool = false
var gedney_arrived: bool = false
var gedney_departed: bool = false
var mercer_away: bool = false
var active_focus: String = "desk"
var conversation_partner: String = ""
var pending_scene_transition: String = ""
var pending_room_change: String = ""

var skills: Dictionary = {}
var initial_trust: Dictionary = {}
var trust: Dictionary = {}
var trust_min: int = 0
var trust_max: int = 5
var trust_log: Array = [] # Array of {"who": String, "delta": int, "value": int, "scene": String}
var clues: Array[String] = []
var clue_display_as: Dictionary = {} # canonical clue_id -> alias clue_id (e.g. "G3" -> "G3_CLARA")
var proved_conclusions: Array[String] = []
var flags: Dictionary = {}
var used_once: Dictionary = {}
var applied_effect_lines: Dictionary = {}
var shown_clues_in_scene: Dictionary = {} # "scene:person:clue" -> true
var applied_show_clue_effects: Dictionary = {} # "person:clue:entry_idx" -> true
var show_clue_default_idx: Dictionary = {} # person -> int
var active_show_clue_queue: Array = [] # Remaining lines from show_clues.json response
var clue_picker_open: bool = false
var transcript: Array = [] # Entries rendered in the right-hand dialogue panel
var last_check_result: Dictionary = {}

var player_x: float = STUDY_SPAWN_POS.x
var player_z: float = STUDY_SPAWN_POS.y
var player_dir: int = 1
var active_slot: int = 1

var dice_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _all_cases: Dictionary = {}
var _clues_data: Dictionary = {}
var _show_clues_data: Dictionary = {}
var _start_data: Dictionary = {}


func _init() -> void:
	dice_rng.randomize()


func set_dice_seed(seed_value: int) -> void:
	dice_rng.seed = seed_value


func _ensure_loaded() -> void:
	if _all_cases.is_empty():
		_all_cases = RpgContentLoader.load_all_cases()
	if _clues_data.is_empty():
		_clues_data = RpgContentLoader.load_all_clues()
	if _show_clues_data.is_empty():
		_show_clues_data = RpgContentLoader.load_show_clues()
	if _start_data.is_empty():
		_start_data = RpgContentLoader.load_start()


func start_new_case(storage_dir: String, slot_idx: int = -1, preserve_rng_seed: bool = false) -> bool:
	_ensure_loaded()
	if _all_cases.is_empty() or _start_data.is_empty():
		return false
	if slot_idx >= 1 and slot_idx <= RPG_SLOT_COUNT:
		active_slot = slot_idx
	if not preserve_rng_seed:
		dice_rng.randomize()
	active = true
	case_id = "case_one"
	skills = (_start_data.get("skills", {}) as Dictionary).duplicate(true)
	trust_min = int(_start_data.get("trust_min", 0))
	trust_max = int(_start_data.get("trust_max", 5))
	initial_trust = (_start_data.get("trust", {}) as Dictionary).duplicate(true)
	trust = initial_trust.duplicate(true)
	trust_log.clear()
	clues.clear()
	clue_display_as.clear()
	proved_conclusions.clear()
	flags.clear()
	used_once.clear()
	applied_effect_lines.clear()
	shown_clues_in_scene.clear()
	applied_show_clue_effects.clear()
	show_clue_default_idx.clear()
	active_show_clue_queue.clear()
	clue_picker_open = false
	transcript.clear()
	last_check_result.clear()
	scene_ended = false
	game_ended = false
	pending_scene_transition = ""
	pending_room_change = ""

	begin_scene("S1")
	# Save automatically at the start of the scene.
	save_to_slot(storage_dir, active_slot)
	return true


## Begins a playable scene (S1, S2, or S3), placing Dyer at that room's spawn and entering its start line.
func begin_scene(target_scene_id: String) -> bool:
	_ensure_loaded()
	var scenes: Dictionary = _all_cases.get("scenes", {})
	if not scenes.has(target_scene_id):
		return false
	scene_id = target_scene_id
	var sc: Dictionary = scenes[scene_id]
	case_id = String(sc.get("case", case_id))
	room_id = String(sc.get("room", "study"))
	awaiting_room_explore = false
	scene_ended = false
	game_ended = false
	gedney_arrived = false
	gedney_departed = false
	mercer_away = false
	conversation_partner = ""
	pending_scene_transition = ""
	pending_room_change = ""
	active_show_clue_queue.clear()
	clue_picker_open = false
	transcript.clear()
	last_check_result.clear()

	var spawn := RpgStudyStage.spawn_for_room(room_id)
	player_x = spawn.x
	player_z = spawn.y
	player_dir = RpgStudyStage.spawn_dir_for_room(room_id)
	active_focus = "desk" if room_id == "study" else "explore"

	var start_lid := String(sc.get("start", ""))
	_enter_line(start_lid, true)
	return true


func scene_requirements_met(target_scene_id: String) -> bool:
	var sc := get_scene_by_id(target_scene_id)
	if sc.is_empty():
		return false
	if not sc.has("requires"):
		return true
	var sc_case := String(sc.get("case", case_id))
	return RpgContentLoader.requirements_met(sc.get("requires"), clues, flags, sc_case, trust)


## Finds the next scene after `from_scene_id` in `scene_list` whose scene-level `requires` is met,
## skipping any scene whose `requires` is not met (README.md: "A scene may have requires. Skip the scene if it is not met.").
func next_eligible_scene_in(scene_list: Array[String], from_scene_id: String) -> String:
	var idx := scene_list.find(from_scene_id)
	if idx < 0:
		return ""
	for i in range(idx + 1, scene_list.size()):
		var cand := scene_list[i]
		if scene_requirements_met(cand):
			return cand
	return ""


func next_playable_scene_id() -> String:
	return next_eligible_scene_in(PLAYABLE_SCENES, scene_id)


func get_scene_by_id(sid: String) -> Dictionary:
	_ensure_loaded()
	var scenes: Dictionary = _all_cases.get("scenes", {})
	return scenes.get(sid, {})


func get_current_scene() -> Dictionary:
	return get_scene_by_id(scene_id)


func get_scene_title() -> String:
	return String(get_current_scene().get("title", "Professor's Study"))


func get_scene_datetime() -> String:
	var sc := get_current_scene()
	return RpgContentLoader.format_scene_datetime(String(sc.get("date", "")), String(sc.get("time", "")))


func get_scene_datetime_for(sid: String) -> String:
	var sc := get_scene_by_id(sid)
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


## Returns the clue definition to display in the journal and Show Clue picker.
## When a clue effect specified `as` (e.g. {"clue": "G3", "as": "G3_CLARA"}), the clue
## still counts as `G3` for requirements and conclusions, while displaying `G3_CLARA`'s
## title and summary.
func get_clue_display_def(clue_id: String) -> Dictionary:
	var alias_id := String(clue_display_as.get(clue_id, ""))
	if alias_id != "":
		var alias_def := get_clue_def(alias_id)
		if not alias_def.is_empty():
			return alias_def
	return get_clue_def(clue_id)


func get_all_clues() -> Array:
	_ensure_loaded()
	return _clues_data.get("clues", [])


func get_all_conclusions() -> Array:
	_ensure_loaded()
	return _clues_data.get("conclusions", [])


func is_playing_show_clue() -> bool:
	return not active_show_clue_queue.is_empty()


func is_in_choice_group() -> bool:
	if is_playing_show_clue() or pending_scene_transition != "":
		return false
	var ln := get_current_line()
	return not ln.is_empty() and String(ln.get("group", "")) != ""


func is_room_explore_active() -> bool:
	if not active or scene_ended or pending_scene_transition != "" or is_playing_show_clue():
		return false
	return awaiting_room_explore and _current_group_id() == STUDY_EXPLORE_GROUP


func _current_group_id() -> String:
	return String(get_current_line().get("group", ""))


func get_current_talk_person() -> String:
	var grp_id := _current_group_id()
	if grp_id == "":
		return ""
	var group_talk: Dictionary = get_current_scene().get("group_talk", {})
	return String(group_talk.get(grp_id, "")).to_lower()


func can_show_clue_now() -> bool:
	return is_in_choice_group() and get_current_talk_person() != "" and not clues.is_empty()


func is_clue_shown_in_scene(person: String, clue_id: String) -> bool:
	var key := "%s:%s:%s" % [scene_id, person.to_lower(), clue_id]
	return bool(shown_clues_in_scene.get(key, false))


func get_available_choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_in_choice_group():
		return out
	var grp_id := _current_group_id()
	if grp_id == "":
		return out
	var groups: Dictionary = get_current_scene().get("groups", {})
	var regular: Array[Dictionary] = []
	var exit_choices: Array[Dictionary] = []
	var talk_person := get_current_talk_person()

	for ln_v in (groups.get(grp_id, []) as Array):
		var ln: Dictionary = ln_v as Dictionary
		var once_key := String(ln.get("once", ""))
		if once_key != "" and bool(used_once.get(once_key, false)):
			continue
		if ln.has("requires") and not RpgContentLoader.requirements_met(ln.get("requires"), clues, flags, case_id, trust):
			continue
		if talk_person != "" and once_key == "":
			exit_choices.append(ln)
		else:
			regular.append(ln)

	for ch in regular:
		out.append(ch)

	# JOB_2_NOTES.md §2: In a group with `talk`, add "Show something from the journal." right above the last choice
	# whenever the player holds at least one clue.
	if talk_person != "" and not clues.is_empty():
		var show_choice := {
			"id": SHOW_CLUE_CHOICE_ID,
			"type": "choice",
			"speaker": "dyer",
			"text": "Show something from the journal.",
			"spoken": false,
			"talk": talk_person,
			"is_show_clue_action": true,
		}
		if not exit_choices.is_empty():
			out.append(show_choice)
			for ech in exit_choices:
				out.append(ech)
		elif out.size() >= 1:
			var last_ch: Dictionary = out.pop_back()
			out.append(show_choice)
			out.append(last_ch)
		else:
			out.append(show_choice)
	else:
		for ech in exit_choices:
			out.append(ech)

	return out


func is_choice_available(choice_id: String) -> bool:
	for ch in get_available_choices():
		if String(ch.get("id", "")) == choice_id:
			return true
	return false


func get_skill(skill_key: String) -> int:
	var base := clampi(int(skills.get(skill_key, 1)), 1, 5)
	# README rule: From Case Four on, companions add +1 to their specialty (max +1 per skill).
	if case_id != "" and not (case_id in ["case_one", "case_two", "case_three"]):
		var bonus := 0
		if skill_key == "mechanics" and bool(flags.get("crew_pabodie", false)):
			bonus = 1
		elif skill_key == "occultism" and bool(flags.get("crew_wilmarth", false)):
			bonus = 1
		elif skill_key == "fieldcraft" and (bool(flags.get("crew_danforth", false)) or bool(flags.get("crew_mercer", false))):
			bonus = 1
		return base + bonus
	return base


func get_trust(who: String) -> int:
	return clampi(int(trust.get(who, 0)), trust_min, trust_max)


func get_trust_delta_from_start(who: String) -> int:
	return get_trust(who) - int(initial_trust.get(who, 0))


func _apply_effect_list(effs: Variant) -> void:
	if not (effs is Array):
		return
	for eff_v in (effs as Array):
		if not (eff_v is Dictionary):
			continue
		var eff: Dictionary = eff_v as Dictionary
		if eff.has("clue"):
			var cid := String(eff["clue"])
			if cid != "":
				var had_already := clues.has(cid)
				if not had_already:
					clues.append(cid)
				if eff.has("as"):
					var alias_id := String(eff["as"])
					if alias_id != "" and (not had_already or not clue_display_as.has(cid)):
						clue_display_as[cid] = alias_id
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
		if eff.has("prove"):
			var coid := String(eff["prove"])
			if coid != "" and not proved_conclusions.has(coid):
				proved_conclusions.append(coid)


func _apply_effects(ln: Dictionary) -> void:
	var lid := String(ln.get("id", ""))
	if lid == "" or bool(applied_effect_lines.get(lid, false)):
		return
	applied_effect_lines[lid] = true
	_apply_effect_list(ln.get("effects", []))


## Purely resolves the next actually visible line ID (expanding variant_of and skipping
## non-choice lines whose `requires` is not met) without mutating runtime state.
func _resolve_next_visible_id(start_id: String) -> String:
	var cur := start_id
	var visited: Dictionary = {}
	var sc := get_current_scene()
	var lines_by_id: Dictionary = sc.get("lines_by_id", {})
	var variants: Dictionary = sc.get("variants", {})

	while cur != "" and not RpgContentLoader.is_end_target(cur):
		if visited.has(cur):
			return "END"
		visited[cur] = true
		if not lines_by_id.has(cur):
			return "END"
		var ln: Dictionary = lines_by_id[cur]
		var var_key := String(ln.get("variant_of", ""))
		if var_key != "" and variants.has(var_key):
			var matched_id := ""
			for v_v in (variants[var_key] as Array):
				var vln: Dictionary = v_v as Dictionary
				if RpgContentLoader.requirements_met(vln.get("requires"), clues, flags, case_id, trust):
					matched_id = String(vln.get("id", ""))
					break
			if matched_id != "":
				return matched_id
			cur = String(ln.get("next", "END"))
			continue
		var grp := String(ln.get("group", ""))
		if grp == "" and ln.has("requires") and not RpgContentLoader.requirements_met(ln.get("requires"), clues, flags, case_id, trust):
			cur = String(ln.get("next", "END"))
			continue
		return cur
	return cur if RpgContentLoader.is_end_target(cur) else "END"


func _handle_scene_end(is_end_game: bool = false) -> void:
	awaiting_room_explore = false
	clue_picker_open = false
	active_show_clue_queue.clear()
	if is_end_game:
		game_ended = true
		scene_ended = true
		pending_scene_transition = ""
		return
	var nxt_scene := next_playable_scene_id()
	if nxt_scene != "":
		pending_scene_transition = nxt_scene
	else:
		scene_ended = true


func _update_staging_for_line(target_id: String, ln: Dictionary) -> void:
	var spk := String(ln.get("speaker", "")).to_lower()
	var talk_who := String(ln.get("talk", "")).to_lower()
	if talk_who != "":
		conversation_partner = talk_who
	elif spk != "" and spk != "dyer":
		conversation_partner = spk

	# Room override on a line (README.md: fade to this room if not already there)
	var line_room := String(ln.get("room", ""))
	if line_room != "" and line_room != room_id:
		room_id = line_room
		pending_room_change = line_room

	# Scene 1 doorway arrival/departure
	if scene_id == "S1":
		if spk == "gedney" or talk_who == "gedney":
			gedney_arrived = true
			gedney_departed = false
			active_focus = "gedney"
		elif target_id == "S1-280":
			gedney_departed = true
	# Scene 2 Mercer leaves for the hall to check on the porter (S2-130 -> S2-140..S2-150) and returns on S2-160/S2-170
	elif scene_id == "S2":
		if target_id == "S2-140" or target_id == "S2-141" or target_id == "S2-150":
			mercer_away = true
		elif spk == "mercer" or talk_who == "mercer":
			mercer_away = false


func _enter_line(target_id: String, clear_transcript: bool = false) -> void:
	var resolved_id := _resolve_next_visible_id(target_id)
	if RpgContentLoader.is_end_target(resolved_id):
		_handle_scene_end(resolved_id == "END_GAME")
		return
	var ln := get_line(resolved_id)
	if ln.is_empty():
		_handle_scene_end(false)
		return
	current_line_id = resolved_id
	if clear_transcript:
		transcript.clear()

	_update_staging_for_line(resolved_id, ln)

	var grp := String(ln.get("group", ""))
	if grp != "":
		if scene_id == "S1" and grp == STUDY_EXPLORE_GROUP:
			awaiting_room_explore = true
			active_focus = "explore"
			conversation_partner = ""
		else:
			awaiting_room_explore = false
			var twho := get_current_talk_person()
			if twho != "":
				conversation_partner = twho
		return

	awaiting_room_explore = false
	_apply_effects(ln)
	transcript.append({
		"kind": "line",
		"id": resolved_id,
		"speaker": String(ln.get("speaker", "")),
		"type": String(ln.get("type", "examine")),
		"text": String(ln.get("text", "")),
	})

	# If the line immediately transitions (after skipping unmet-requires lines) into an in-dialogue choice group,
	# expose those choices directly below this line so the player sees prompt + choices together.
	var nxt := String(ln.get("next", ""))
	if nxt != "" and not RpgContentLoader.is_end_target(nxt):
		var nxt_resolved := _resolve_next_visible_id(nxt)
		if nxt_resolved != "" and not RpgContentLoader.is_end_target(nxt_resolved):
			var nxt_ln := get_line(nxt_resolved)
			var nxt_grp := String(nxt_ln.get("group", ""))
			if nxt_grp != "" and not (scene_id == "S1" and nxt_grp == STUDY_EXPLORE_GROUP):
				current_line_id = nxt_resolved
				var nxt_talk := get_current_talk_person()
				if nxt_talk != "":
					conversation_partner = nxt_talk


## Looks up the show_clues.json response for showing `clue_id` to `person` without mutating state.
func resolve_show_clue(person: String, clue_id: String, peek_only: bool = false) -> Dictionary:
	_ensure_loaded()
	var pkey := person.to_lower()
	var people: Dictionary = _show_clues_data.get("people", {}) as Dictionary
	if not people.has(pkey):
		return {"ok": false, "lines": [], "effects": [], "is_default": true, "effect_key": ""}
	var pdata: Dictionary = people[pkey] as Dictionary
	var pclues: Dictionary = pdata.get("clues", {}) as Dictionary
	if pclues.has(clue_id) and pclues[clue_id] is Array:
		var entries: Array = pclues[clue_id] as Array
		for ei in range(entries.size()):
			var entry: Dictionary = entries[ei] as Dictionary
			if RpgContentLoader.requirements_met(entry.get("requires"), clues, flags, case_id, trust):
				return {
					"ok": true,
					"lines": (entry.get("lines", []) as Array).duplicate(true),
					"effects": (entry.get("effects", []) as Array).duplicate(true),
					"is_default": false,
					"effect_key": "%s:%s:%d" % [pkey, clue_id, ei],
				}
	# Fallback to person's default lines in rotation so the same default never comes twice in a row.
	var defs: Array = pdata.get("default", []) as Array
	if defs.is_empty():
		return {"ok": false, "lines": [], "effects": [], "is_default": true, "effect_key": ""}
	var idx := int(show_clue_default_idx.get(pkey, 0)) % defs.size()
	if not peek_only:
		show_clue_default_idx[pkey] = (idx + 1) % defs.size()
	return {
		"ok": true,
		"lines": [(defs[idx] as Dictionary).duplicate(true)],
		"effects": [],
		"is_default": true,
		"effect_key": "",
	}


## Shows `clue_id` to the current `talk` person. Applies effects once per game, marks the clue
## shown for this person in this scene, plays response lines, and returns to the same choice group.
func show_clue_to_person(clue_id: String) -> Dictionary:
	if not active or scene_ended or not can_show_clue_now():
		return {"ok": false}
	if not clues.has(clue_id):
		return {"ok": false}
	var person := get_current_talk_person()
	if person == "" or is_clue_shown_in_scene(person, clue_id):
		return {"ok": false}
	var res := resolve_show_clue(person, clue_id, false)
	if not bool(res.get("ok", false)):
		return {"ok": false}
	var lines: Array = res.get("lines", []) as Array
	if lines.is_empty():
		return {"ok": false}

	clue_picker_open = false
	shown_clues_in_scene["%s:%s:%s" % [scene_id, person, clue_id]] = true
	var eff_key := String(res.get("effect_key", ""))
	if eff_key != "" and not bool(applied_show_clue_effects.get(eff_key, false)):
		applied_show_clue_effects[eff_key] = true
		_apply_effect_list(res.get("effects", []))

	# Push first line into the transcript and queue any remaining lines.
	var first_ln: Dictionary = lines[0] as Dictionary
	transcript.append({
		"kind": "line",
		"id": "show_%s_%s_0" % [person, clue_id],
		"speaker": String(first_ln.get("speaker", person)),
		"type": String(first_ln.get("type", "says")),
		"text": String(first_ln.get("text", "")),
	})
	active_show_clue_queue.clear()
	for i in range(1, lines.size()):
		var qln: Dictionary = (lines[i] as Dictionary).duplicate(true)
		qln["_id"] = "show_%s_%s_%d" % [person, clue_id, i]
		active_show_clue_queue.append(qln)

	return {
		"ok": true,
		"person": person,
		"clue_id": clue_id,
		"lines_count": lines.size(),
		"is_default": bool(res.get("is_default", false)),
	}


## Advances a non-choice line (or queued show_clues.json response line).
## Returns the new state: "line", "choices", "explore", "transition", or "end".
func advance_line() -> String:
	if not active or scene_ended:
		return "end"
	if pending_scene_transition != "":
		return "transition"
	if not active_show_clue_queue.is_empty():
		var nxt_q: Dictionary = active_show_clue_queue.pop_front() as Dictionary
		transcript.append({
			"kind": "line",
			"id": String(nxt_q.get("_id", "show_clue")),
			"speaker": String(nxt_q.get("speaker", "")),
			"type": String(nxt_q.get("type", "says")),
			"text": String(nxt_q.get("text", "")),
		})
		if active_show_clue_queue.is_empty():
			return "choices"
		return "line"
	if is_in_choice_group():
		return "explore" if is_room_explore_active() else "choices"
	var ln := get_current_line()
	var nxt := String(ln.get("next", ""))
	_enter_line(nxt, false)
	if scene_ended:
		return "end"
	if pending_scene_transition != "":
		return "transition"
	if is_room_explore_active():
		return "explore"
	if is_in_choice_group():
		return "choices"
	return "line"


## Selects a choice from the active choice group (either from a Study object label
## in S1-030 or from the right-hand dialogue panel).
func select_choice(choice_id: String, clear_beat: bool = false) -> Dictionary:
	if not active or scene_ended or pending_scene_transition != "":
		return {"ok": false}
	if choice_id == SHOW_CLUE_CHOICE_ID:
		if not can_show_clue_now():
			return {"ok": false}
		clue_picker_open = true
		return {"ok": true, "open_clue_picker": true}

	var chosen: Dictionary = {}
	for ch in get_available_choices():
		if String(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false}

	clue_picker_open = false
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
		"transition": pending_scene_transition,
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
		"game_ended": game_ended,
		"gedney_arrived": gedney_arrived,
		"gedney_departed": gedney_departed,
		"mercer_away": mercer_away,
		"active_focus": active_focus,
		"conversation_partner": conversation_partner,
		"pending_scene_transition": pending_scene_transition,
		"skills": skills.duplicate(true),
		"initial_trust": initial_trust.duplicate(true),
		"trust": trust.duplicate(true),
		"trust_min": trust_min,
		"trust_max": trust_max,
		"trust_log": trust_log.duplicate(true),
		"clues": clues.duplicate(),
		"clue_display_as": clue_display_as.duplicate(true),
		"proved_conclusions": proved_conclusions.duplicate(),
		"flags": flags.duplicate(true),
		"used_once": used_once.duplicate(true),
		"applied_effect_lines": applied_effect_lines.duplicate(true),
		"shown_clues_in_scene": shown_clues_in_scene.duplicate(true),
		"applied_show_clue_effects": applied_show_clue_effects.duplicate(true),
		"show_clue_default_idx": show_clue_default_idx.duplicate(true),
		"active_show_clue_queue": active_show_clue_queue.duplicate(true),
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
	var scenes: Dictionary = _all_cases.get("scenes", {})
	if not scenes.has(sid):
		return false
	active = true
	case_id = String(d.get("case_id", "case_one"))
	scene_id = sid
	room_id = String(d.get("room_id", String((scenes[sid] as Dictionary).get("room", "study"))))
	current_line_id = String(d.get("current_line_id", ""))
	awaiting_room_explore = bool(d.get("awaiting_room_explore", false))
	scene_ended = bool(d.get("scene_ended", false))
	game_ended = bool(d.get("game_ended", false))
	gedney_arrived = bool(d.get("gedney_arrived", false))
	gedney_departed = bool(d.get("gedney_departed", false))
	mercer_away = bool(d.get("mercer_away", false))
	active_focus = String(d.get("active_focus", "gedney" if gedney_arrived else ("explore" if awaiting_room_explore else "desk")))
	if active_focus == "door":
		active_focus = "gedney"
	conversation_partner = String(d.get("conversation_partner", ""))
	if conversation_partner == "":
		if scene_id == "S1" and gedney_arrived:
			conversation_partner = "gedney"
		elif scene_id == "S2":
			conversation_partner = "mercer"
		elif scene_id == "S3":
			conversation_partner = "armitage"
	pending_scene_transition = String(d.get("pending_scene_transition", ""))
	pending_room_change = ""
	clue_picker_open = false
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
	clue_display_as = (d.get("clue_display_as", {}) as Dictionary).duplicate(true)
	proved_conclusions.clear()
	var raw_proved: Variant = d.get("proved_conclusions", [])
	if raw_proved is Array:
		for p in (raw_proved as Array):
			var ps := String(p)
			if ps != "" and not proved_conclusions.has(ps):
				proved_conclusions.append(ps)
	flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	used_once = (d.get("used_once", {}) as Dictionary).duplicate(true)
	applied_effect_lines = (d.get("applied_effect_lines", {}) as Dictionary).duplicate(true)
	shown_clues_in_scene = (d.get("shown_clues_in_scene", {}) as Dictionary).duplicate(true)
	applied_show_clue_effects = (d.get("applied_show_clue_effects", {}) as Dictionary).duplicate(true)
	show_clue_default_idx = (d.get("show_clue_default_idx", {}) as Dictionary).duplicate(true)
	active_show_clue_queue = (d.get("active_show_clue_queue", []) as Array).duplicate(true)
	transcript = (d.get("transcript", []) as Array).duplicate(true)
	last_check_result = (d.get("last_check_result", {}) as Dictionary).duplicate(true)
	var default_spawn := RpgStudyStage.spawn_for_room(room_id)
	player_x = float(d.get("player_x", default_spawn.x))
	player_z = float(d.get("player_z", default_spawn.y))
	player_dir = int(d.get("player_dir", RpgStudyStage.spawn_dir_for_room(room_id)))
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
	var all_c := RpgContentLoader.load_all_cases()
	var sc: Dictionary = (all_c.get("scenes", {}) as Dictionary).get(sid, {})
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
