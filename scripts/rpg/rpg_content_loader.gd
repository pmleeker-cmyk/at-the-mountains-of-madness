class_name RpgContentLoader
extends RefCounted
## Loads and validates all Detective RPG story, clue, and starting-state JSON files
## from res://data/rpg/. Story prose is never hardcoded in GDScript.

const CASE_ONE_PATH := "res://data/rpg/case_one_first_half.json"
const CLUES_ONE_PATH := "res://data/rpg/clues_case_one.json"
const START_PATH := "res://data/rpg/start.json"
const SPEAKERS_PATH := "res://data/rpg/speakers.json"

const SKILL_NAMES: Dictionary = {
	"occultism": "Occultism",
	"fieldcraft": "Fieldcraft",
	"stealth": "Stealth",
	"mechanics": "Mechanics",
	"composure": "Composure",
}

const SKILL_ORDER: Array[String] = [
	"occultism",
	"fieldcraft",
	"stealth",
	"mechanics",
	"composure",
]

const MONTHS: Array[String] = [
	"", "January", "February", "March", "April", "May", "June",
	"July", "August", "September", "October", "November", "December",
]

static var _case_cache: Dictionary = {}
static var _clues_cache: Dictionary = {}
static var _start_cache: Dictionary = {}
static var _speakers_cache: Dictionary = {}


static func clear_cache() -> void:
	_case_cache.clear()
	_clues_cache.clear()
	_start_cache.clear()
	_speakers_cache.clear()


static func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("RpgContentLoader: missing file %s" % path)
		return {}
	var raw := FileAccess.get_file_as_string(path)
	if raw.strip_edges().is_empty():
		push_error("RpgContentLoader: empty file %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("RpgContentLoader: invalid JSON object in %s" % path)
		return {}
	return parsed as Dictionary


static func load_case_one(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _case_cache.is_empty():
		return _case_cache
	var raw := _read_json_dict(CASE_ONE_PATH)
	if raw.is_empty():
		return {}
	var scenes_by_id: Dictionary = {}
	var scene_order: Array[String] = []
	var raw_scenes: Variant = raw.get("scenes", [])
	if raw_scenes is Array:
		for sc_v in (raw_scenes as Array):
			if not (sc_v is Dictionary):
				continue
			var sc: Dictionary = (sc_v as Dictionary).duplicate(true)
			var sid := String(sc.get("id", ""))
			if sid == "":
				continue
			var lines_by_id: Dictionary = {}
			var groups: Dictionary = {}
			var raw_lines: Variant = sc.get("lines", [])
			if raw_lines is Array:
				for ln_v in (raw_lines as Array):
					if not (ln_v is Dictionary):
						continue
					var ln: Dictionary = ln_v as Dictionary
					var lid := String(ln.get("id", ""))
					if lid != "":
						lines_by_id[lid] = ln
					var grp := String(ln.get("group", ""))
					if grp != "":
						if not groups.has(grp):
							groups[grp] = []
						(groups[grp] as Array).append(ln)
			sc["lines_by_id"] = lines_by_id
			sc["groups"] = groups
			scenes_by_id[sid] = sc
			scene_order.append(sid)
	_case_cache = {
		"case": String(raw.get("case", "case_one")),
		"part": String(raw.get("part", "")),
		"source": String(raw.get("source", "")),
		"scenes": scenes_by_id,
		"scene_order": scene_order,
	}
	return _case_cache


static func load_clues_case_one(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _clues_cache.is_empty():
		return _clues_cache
	var raw := _read_json_dict(CLUES_ONE_PATH)
	if raw.is_empty():
		return {}
	var clues_by_id: Dictionary = {}
	var clues_list: Array = []
	if raw.get("clues", []) is Array:
		for c_v in (raw["clues"] as Array):
			if c_v is Dictionary:
				var c: Dictionary = (c_v as Dictionary).duplicate(true)
				var cid := String(c.get("id", ""))
				if cid != "":
					clues_by_id[cid] = c
					clues_list.append(c)
	var conclusions_by_id: Dictionary = {}
	var conclusions_list: Array = []
	if raw.get("conclusions", []) is Array:
		for co_v in (raw["conclusions"] as Array):
			if co_v is Dictionary:
				var co: Dictionary = (co_v as Dictionary).duplicate(true)
				var coid := String(co.get("id", ""))
				if coid != "":
					conclusions_by_id[coid] = co
					conclusions_list.append(co)
	_clues_cache = {
		"clues": clues_list,
		"clues_by_id": clues_by_id,
		"conclusions": conclusions_list,
		"conclusions_by_id": conclusions_by_id,
	}
	return _clues_cache


static func load_start(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _start_cache.is_empty():
		return _start_cache
	var raw := _read_json_dict(START_PATH)
	if raw.is_empty():
		return {}
	_start_cache = raw.duplicate(true)
	return _start_cache


static func load_speakers(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _speakers_cache.is_empty():
		return _speakers_cache
	var raw := _read_json_dict(SPEAKERS_PATH)
	if raw.is_empty():
		return {}
	var sp_map: Dictionary = {}
	var raw_sp: Variant = raw.get("speakers", {})
	if raw_sp is Dictionary:
		for k_v in (raw_sp as Dictionary).keys():
			sp_map[String(k_v).to_lower()] = String((raw_sp as Dictionary)[k_v])
	_speakers_cache = sp_map
	return _speakers_cache


static func speaker_display_name(speaker_id: String) -> String:
	var key := speaker_id.to_lower()
	var sp_map := load_speakers()
	if sp_map.has(key):
		return String(sp_map[key])
	return speaker_id.capitalize()


static func skill_display_name(skill_key: String) -> String:
	var key := skill_key.to_lower()
	if SKILL_NAMES.has(key):
		return String(SKILL_NAMES[key])
	return skill_key.capitalize()


static func format_scene_datetime(date_iso: String, time_of_day: String) -> String:
	var parts := date_iso.split("-")
	var date_str := date_iso
	if parts.size() == 3:
		var yr := int(parts[0])
		var mo := int(parts[1])
		var dy := int(parts[2])
		if mo >= 1 and mo < MONTHS.size():
			date_str = "%s %d, %d" % [MONTHS[mo], dy, yr]
	if time_of_day.strip_edges() != "":
		return "%s, %s" % [date_str, time_of_day]
	return date_str


## Validates all data/rpg/*.json files: schema integrity, zero missing targets,
## every line reachable from its scene's start, and no dead ends (every reachable
## line has a path to END). Returns an empty array when everything is valid.
static func validate_all() -> Array[String]:
	var errors: Array[String] = []
	var start_data := load_start(true)
	var clues_data := load_clues_case_one(true)
	var case_data := load_case_one(true)
	var speakers_map := load_speakers(true)

	if start_data.is_empty():
		errors.append("start.json failed to load or is empty")
		return errors
	if clues_data.is_empty():
		errors.append("clues_case_one.json failed to load or is empty")
		return errors
	if case_data.is_empty():
		errors.append("case_one_first_half.json failed to load or is empty")
		return errors
	if speakers_map.is_empty():
		errors.append("speakers.json failed to load or is empty")
		return errors

	var skills_dict: Dictionary = start_data.get("skills", {})
	var trust_dict: Dictionary = start_data.get("trust", {})
	for sk in SKILL_ORDER:
		if not skills_dict.has(sk):
			errors.append("start.json missing skill '%s'" % sk)
		else:
			var v := int(skills_dict[sk])
			if v < 1 or v > 5:
				errors.append("start.json skill '%s' out of 1..5 range (%d)" % [sk, v])
	var t_min := int(start_data.get("trust_min", 0))
	var t_max := int(start_data.get("trust_max", 5))
	if t_min != 0 or t_max != 5:
		errors.append("start.json trust range must be 0..5 (got %d..%d)" % [t_min, t_max])
	for tk in trust_dict.keys():
		var tv := int(trust_dict[tk])
		if tv < t_min or tv > t_max:
			errors.append("start.json trust '%s' out of %d..%d range (%d)" % [String(tk), t_min, t_max, tv])
		if not speakers_map.has(String(tk).to_lower()):
			errors.append("start.json trust key '%s' missing from speakers.json" % String(tk))

	var clues_by_id: Dictionary = clues_data.get("clues_by_id", {})
	for co_v in (clues_data.get("conclusions", []) as Array):
		var co: Dictionary = co_v as Dictionary
		var coid := String(co.get("id", "?"))
		if int(co.get("needs", 0)) != 2:
			errors.append("conclusion '%s' needs must be 2" % coid)
		for cid_v in (co.get("clues", []) as Array):
			var cid := String(cid_v)
			if not clues_by_id.has(cid):
				errors.append("conclusion '%s' references missing clue '%s'" % [coid, cid])

	var scenes: Dictionary = case_data.get("scenes", {})
	if scenes.size() < 3:
		errors.append("case_one_first_half.json expected at least 3 scenes, got %d" % scenes.size())

	for sid_v in (case_data.get("scene_order", []) as Array):
		var sid := String(sid_v)
		var sc: Dictionary = scenes[sid]
		var lines_by_id: Dictionary = sc.get("lines_by_id", {})
		var groups: Dictionary = sc.get("groups", {})
		var start_id := String(sc.get("start", ""))
		if not lines_by_id.has(start_id):
			errors.append("scene %s: start line '%s' missing" % [sid, start_id])
			continue

		# Build directed adjacency graph (forward and reverse) for reachability & dead-end checks
		var fwd: Dictionary = {} # node_id -> Array[String] (including "END")
		var rev: Dictionary = {"END": []}
		for lid_v in lines_by_id.keys():
			var lid := String(lid_v)
			fwd[lid] = []
			rev[lid] = []

		for lid_v in lines_by_id.keys():
			var lid := String(lid_v)
			var ln: Dictionary = lines_by_id[lid]
			if String(ln.get("type", "")) == "says":
				var spk := String(ln.get("speaker", "")).to_lower()
				if spk == "" or not speakers_map.has(spk):
					errors.append("scene %s line %s: speaker '%s' missing from speakers.json" % [sid, lid, spk])
			var targets: Array[String] = []
			if ln.has("check"):
				var chk: Dictionary = ln["check"]
				var csk := String(chk.get("skill", ""))
				if not skills_dict.has(csk):
					errors.append("scene %s line %s: unknown check skill '%s'" % [sid, lid, csk])
				var diff := int(chk.get("difficulty", -1))
				if diff < 7 or diff > 13:
					errors.append("scene %s line %s: check difficulty %d outside 7..13" % [sid, lid, diff])
				for branch in ["on_pass", "on_fail"]:
					var tgt := String(chk.get(branch, ""))
					if tgt == "" or (tgt != "END" and not lines_by_id.has(tgt)):
						errors.append("scene %s line %s: missing check.%s target '%s'" % [sid, lid, branch, tgt])
					else:
						targets.append(tgt)
			else:
				var nxt := String(ln.get("next", ""))
				if nxt == "" or (nxt != "END" and not lines_by_id.has(nxt)):
					errors.append("scene %s line %s: missing next target '%s'" % [sid, lid, nxt])
				else:
					targets.append(nxt)

			# Effects validation
			if ln.has("effects") and ln["effects"] is Array:
				for eff_v in (ln["effects"] as Array):
					if not (eff_v is Dictionary):
						continue
					var eff: Dictionary = eff_v as Dictionary
					if eff.has("clue"):
						var ec := String(eff["clue"])
						if not clues_by_id.has(ec):
							errors.append("scene %s line %s: effect references missing clue '%s'" % [sid, lid, ec])
					if eff.has("trust"):
						var et := String(eff["trust"])
						if not trust_dict.has(et):
							errors.append("scene %s line %s: effect references unknown trust key '%s'" % [sid, lid, et])

			# When a target points to a line that belongs to a group, every choice in that group is offered.
			var expanded: Array[String] = []
			for t in targets:
				if t != "END" and lines_by_id.has(t):
					var t_grp := String((lines_by_id[t] as Dictionary).get("group", ""))
					if t_grp != "" and groups.has(t_grp):
						for gln_v in (groups[t_grp] as Array):
							var glid := String((gln_v as Dictionary).get("id", ""))
							if glid != "" and not expanded.has(glid):
								expanded.append(glid)
						continue
				if not expanded.has(t):
					expanded.append(t)

			fwd[lid] = expanded
			for t in expanded:
				if not rev.has(t):
					rev[t] = []
				(rev[t] as Array).append(lid)

		# Forward BFS from start_id (including group expansion if start itself is a group)
		var reachable: Dictionary = {}
		var q: Array[String] = []
		var start_grp := String((lines_by_id[start_id] as Dictionary).get("group", ""))
		if start_grp != "" and groups.has(start_grp):
			for gln_v in (groups[start_grp] as Array):
				var glid := String((gln_v as Dictionary).get("id", ""))
				if glid != "" and not reachable.has(glid):
					reachable[glid] = true
					q.append(glid)
		else:
			reachable[start_id] = true
			q.append(start_id)

		while not q.is_empty():
			var cur: String = q.pop_front()
			for nxt in (fwd.get(cur, []) as Array):
				var ns := String(nxt)
				if ns == "END":
					continue
				if not reachable.has(ns):
					reachable[ns] = true
					q.append(ns)

		for lid_v in lines_by_id.keys():
			var lid := String(lid_v)
			if not reachable.has(lid):
				errors.append("scene %s: unreachable line '%s'" % [sid, lid])

		# Reverse BFS from END to ensure zero dead ends
		var can_end: Dictionary = {"END": true}
		var rq: Array[String] = ["END"]
		while not rq.is_empty():
			var cur_r: String = rq.pop_front()
			for prev in (rev.get(cur_r, []) as Array):
				var ps := String(prev)
				if not can_end.has(ps):
					can_end[ps] = true
					rq.append(ps)

		for lid_v in reachable.keys():
			var lid := String(lid_v)
			if not can_end.has(lid):
				errors.append("scene %s: dead-end line '%s' cannot reach END" % [sid, lid])

	return errors
