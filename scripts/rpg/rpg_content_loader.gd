class_name RpgContentLoader
extends RefCounted
## Loads and validates all Detective RPG story, clue, show-clue, speaker, and
## starting-state JSON files from res://data/rpg/. Story prose is never hardcoded in GDScript.

const DATA_DIR := "res://data/rpg/"
const CASE_ONE_PATH := "res://data/rpg/case_one_first_half.json"
const CLUES_ONE_PATH := "res://data/rpg/clues_case_one.json"
const START_PATH := "res://data/rpg/start.json"
const SPEAKERS_PATH := "res://data/rpg/speakers.json"
const SHOW_CLUES_PATH := "res://data/rpg/show_clues.json"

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
static var _all_cases_cache: Dictionary = {}
static var _clues_cache: Dictionary = {}
static var _all_clues_cache: Dictionary = {}
static var _start_cache: Dictionary = {}
static var _speakers_cache: Dictionary = {}
static var _show_clues_cache: Dictionary = {}


static func clear_cache() -> void:
	_case_cache.clear()
	_all_cases_cache.clear()
	_clues_cache.clear()
	_all_clues_cache.clear()
	_start_cache.clear()
	_speakers_cache.clear()
	_show_clues_cache.clear()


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


static func _index_case_file(path: String) -> Dictionary:
	var raw := _read_json_dict(path)
	if raw.is_empty():
		return {}
	var scenes_by_id: Dictionary = {}
	var scene_order: Array[String] = []
	var case_name := String(raw.get("case", ""))
	var raw_scenes: Variant = raw.get("scenes", [])
	if raw_scenes is Array:
		for sc_v in (raw_scenes as Array):
			if not (sc_v is Dictionary):
				continue
			var sc: Dictionary = (sc_v as Dictionary).duplicate(true)
			var sid := String(sc.get("id", ""))
			if sid == "":
				continue
			sc["case"] = case_name
			var lines_by_id: Dictionary = {}
			var groups: Dictionary = {}
			var variants: Dictionary = {}
			var group_talk: Dictionary = {}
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
						var talk_who := String(ln.get("talk", "")).to_lower()
						if talk_who != "" and not group_talk.has(grp):
							group_talk[grp] = talk_who
					var var_key := String(ln.get("variant_of", ""))
					if var_key != "":
						if not variants.has(var_key):
							variants[var_key] = []
						(variants[var_key] as Array).append(ln)
			sc["lines_by_id"] = lines_by_id
			sc["groups"] = groups
			sc["variants"] = variants
			sc["group_talk"] = group_talk
			scenes_by_id[sid] = sc
			scene_order.append(sid)
	return {
		"path": path,
		"case": case_name,
		"part": String(raw.get("part", "")),
		"source": String(raw.get("source", "")),
		"scenes": scenes_by_id,
		"scene_order": scene_order,
	}


static func discover_data_files(prefix: String, suffix: String = ".json") -> Array[String]:
	var found: Dictionary = {}
	var dir := DirAccess.open(DATA_DIR)
	if dir == null:
		push_error("RpgContentLoader: failed to open %s" % DATA_DIR)
		return []
	dir.list_dir_begin()
	while true:
		var fname := dir.get_next()
		if fname == "":
			break
		if dir.current_is_dir() or fname.begins_with("."):
			continue
		if fname.ends_with(".remap"):
			fname = fname.substr(0, fname.length() - 6)
		if fname.begins_with(prefix) and fname.ends_with(suffix):
			found[DATA_DIR + fname] = true
	dir.list_dir_end()
	var out: Array[String] = []
	for k in found.keys():
		out.append(String(k))
	out.sort()
	return out


static func discover_case_files() -> Array[String]:
	return discover_data_files("case_", ".json")


static func discover_clue_files() -> Array[String]:
	return discover_data_files("clues_case_", ".json")


static func load_case_one(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _case_cache.is_empty():
		return _case_cache
	_case_cache = _index_case_file(CASE_ONE_PATH)
	return _case_cache


static func load_all_cases(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _all_cases_cache.is_empty():
		return _all_cases_cache
	var case_paths := discover_case_files()
	if case_paths.is_empty():
		push_error("RpgContentLoader: no case_*.json files found in %s" % DATA_DIR)
		return {}
	var all_scenes: Dictionary = {}
	var scene_order: Array[String] = []
	var files: Array[Dictionary] = []
	for path in case_paths:
		var indexed := _index_case_file(path)
		if indexed.is_empty():
			return {}
		files.append(indexed)
		var sc_map: Dictionary = indexed.get("scenes", {})
		for sid_v in (indexed.get("scene_order", []) as Array):
			var sid := String(sid_v)
			all_scenes[sid] = sc_map[sid]
			scene_order.append(sid)
	_all_cases_cache = {
		"files": files,
		"scenes": all_scenes,
		"scene_order": scene_order,
	}
	return _all_cases_cache


static func _index_clue_file(path: String) -> Dictionary:
	var raw := _read_json_dict(path)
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
	return {
		"path": path,
		"case": String(raw.get("case", "")),
		"clues": clues_list,
		"clues_by_id": clues_by_id,
		"conclusions": conclusions_list,
		"conclusions_by_id": conclusions_by_id,
	}


static func load_clues_case_one(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _clues_cache.is_empty():
		return _clues_cache
	_clues_cache = _index_clue_file(CLUES_ONE_PATH)
	return _clues_cache


static func load_all_clues(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _all_clues_cache.is_empty():
		return _all_clues_cache
	var clue_paths := discover_clue_files()
	if clue_paths.is_empty():
		push_error("RpgContentLoader: no clues_case_*.json files found in %s" % DATA_DIR)
		return {}
	var clues_by_id: Dictionary = {}
	var clues_list: Array = []
	var conclusions_by_id: Dictionary = {}
	var conclusions_list: Array = []
	var files: Array[Dictionary] = []
	for path in clue_paths:
		var idx := _index_clue_file(path)
		if idx.is_empty():
			return {}
		files.append(idx)
		for c_v in (idx.get("clues", []) as Array):
			var c: Dictionary = c_v as Dictionary
			var cid := String(c.get("id", ""))
			if cid != "":
				clues_by_id[cid] = c
				clues_list.append(c)
		for co_v in (idx.get("conclusions", []) as Array):
			var co: Dictionary = co_v as Dictionary
			var coid := String(co.get("id", ""))
			if coid != "":
				conclusions_by_id[coid] = co
				conclusions_list.append(co)
	_all_clues_cache = {
		"files": files,
		"clues": clues_list,
		"clues_by_id": clues_by_id,
		"conclusions": conclusions_list,
		"conclusions_by_id": conclusions_by_id,
	}
	return _all_clues_cache


static func load_show_clues(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _show_clues_cache.is_empty():
		return _show_clues_cache
	var raw := _read_json_dict(SHOW_CLUES_PATH)
	if raw.is_empty():
		return {}
	_show_clues_cache = raw.duplicate(true)
	return _show_clues_cache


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
	elif parts.size() == 2:
		var yr := int(parts[0])
		var mo := int(parts[1])
		if mo >= 1 and mo < MONTHS.size():
			date_str = "%s %d" % [MONTHS[mo], yr]
	if time_of_day.strip_edges() != "":
		return "%s, %s" % [date_str, time_of_day]
	return date_str


## Clue IDs are a single uppercase letter followed by one or more digits (e.g. A1, C2, D4),
## optionally followed by an uppercase alias suffix (e.g. G3_CLARA).
## Everything else in `requires` is a flag.
static func is_clue_id(token: String) -> bool:
	if token.length() < 2:
		return false
	var c0 := token.unicode_at(0)
	if c0 < 65 or c0 > 90: # 'A'..'Z'
		return false
	var i := 1
	var digit_count := 0
	while i < token.length():
		var ci := token.unicode_at(i)
		if ci >= 48 and ci <= 57: # '0'..'9'
			digit_count += 1
			i += 1
		else:
			break
	if digit_count == 0:
		return false
	if i == token.length():
		return true
	if token.unicode_at(i) != 95: # '_'
		return false
	i += 1
	if i >= token.length():
		return false
	while i < token.length():
		var ci := token.unicode_at(i)
		var is_upper := ci >= 65 and ci <= 90
		var is_digit := ci >= 48 and ci <= 57
		var is_under := ci == 95
		if not (is_upper or is_digit or is_under):
			return false
		i += 1
	return true


## Evaluates whether a single clue or flag token is held under the current RPG state.
static func has_token(token: String, clues: Array[String], flags: Dictionary, case_id: String = "case_one") -> bool:
	if is_clue_id(token):
		return clues.has(token)
	# README rule: In Case Two, mercer_ally wins over mercer_hostile; from Case Three on, ignore mercer_hostile.
	if token == "mercer_hostile":
		if case_id != "" and case_id != "case_one" and case_id != "case_two":
			return false
		if case_id == "case_two" and bool(flags.get("mercer_ally", false)):
			return false
	return bool(flags.get(token, false))


static func is_end_target(target_id: String) -> bool:
	return target_id == "END" or target_id == "END_GAME"


## Evaluates a `requires` dictionary (`has`, `lacks`, `any`, `two_of`, `trust`, `unless`, `count_of`)
## recursively against held clues, flags, and trust values. All parts of one `requires` must be met.
static func requirements_met(req: Variant, clues: Array[String], flags: Dictionary, case_id: String = "case_one", trust: Dictionary = {}) -> bool:
	if req == null or not (req is Dictionary):
		return true
	var r: Dictionary = req as Dictionary
	if r.is_empty():
		return true
	if r.has("has") and r["has"] is Array:
		for tok_v in (r["has"] as Array):
			if not has_token(String(tok_v), clues, flags, case_id):
				return false
	if r.has("lacks") and r["lacks"] is Array:
		for tok_v in (r["lacks"] as Array):
			if has_token(String(tok_v), clues, flags, case_id):
				return false
	if r.has("any") and r["any"] is Array:
		var any_arr: Array = r["any"] as Array
		if not any_arr.is_empty():
			var matched := false
			for tok_v in any_arr:
				if has_token(String(tok_v), clues, flags, case_id):
					matched = true
					break
			if not matched:
				return false
	if r.has("two_of") and r["two_of"] is Array:
		var two_arr: Array = r["two_of"] as Array
		var hits := 0
		for tok_v in two_arr:
			if has_token(String(tok_v), clues, flags, case_id):
				hits += 1
				if hits >= 2:
					break
		if hits < 2:
			return false
	if r.has("trust") and r["trust"] is Dictionary:
		var tr_req: Dictionary = r["trust"] as Dictionary
		for who_v in tr_req.keys():
			var who := String(who_v)
			var needed := int(tr_req[who_v])
			if int(trust.get(who, 0)) < needed:
				return false
	if r.has("unless") and r["unless"] is Dictionary:
		if requirements_met(r["unless"], clues, flags, case_id, trust):
			return false
	if r.has("count_of") and r["count_of"] is Dictionary:
		var co: Dictionary = r["count_of"] as Dictionary
		var need_n := int(co.get("n", 0))
		var of_v: Variant = co.get("of", [])
		var met_n := 0
		if of_v is Array:
			for sub_req in (of_v as Array):
				if requirements_met(sub_req, clues, flags, case_id, trust):
					met_n += 1
					if met_n >= need_n:
						break
		if met_n < need_n:
			return false
	return true


static func _req_references_clue(req: Variant) -> bool:
	if not (req is Dictionary):
		return false
	var r: Dictionary = req as Dictionary
	for key in ["has", "any", "two_of"]:
		if r.has(key) and r[key] is Array:
			for tok_v in (r[key] as Array):
				if is_clue_id(String(tok_v)):
					return true
	if r.has("count_of") and r["count_of"] is Dictionary:
		var of_v: Variant = (r["count_of"] as Dictionary).get("of", [])
		if of_v is Array:
			for sub_req in (of_v as Array):
				if _req_references_clue(sub_req):
					return true
	return false


## Returns true if a choice's `requires` block depends on holding at least one clue ID.
static func choice_requires_clue(ln: Dictionary) -> bool:
	return _req_references_clue(ln.get("requires", null))


static func _expand_target(target_id: String, lines_by_id: Dictionary, groups: Dictionary, variants: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if is_end_target(target_id) or not lines_by_id.has(target_id):
		out.append(target_id)
		return out
	var t_ln: Dictionary = lines_by_id[target_id]
	var t_grp := String(t_ln.get("group", ""))
	if t_grp != "" and groups.has(t_grp):
		for gln_v in (groups[t_grp] as Array):
			var glid := String((gln_v as Dictionary).get("id", ""))
			if glid != "" and not out.has(glid):
				out.append(glid)
		return out
	var t_var := String(t_ln.get("variant_of", ""))
	if t_var != "" and variants.has(t_var):
		for vln_v in (variants[t_var] as Array):
			var vlid := String((vln_v as Dictionary).get("id", ""))
			if vlid != "" and not out.has(vlid):
				out.append(vlid)
		return out
	out.append(target_id)
	return out


static func _validate_requires(req_val: Variant, ctx: String, clues_by_id: Dictionary, trust_dict: Dictionary, t_min: int, t_max: int, errors: Array[String]) -> void:
	if not (req_val is Dictionary):
		errors.append("%s: requires must be an object" % ctx)
		return
	var rq_d: Dictionary = req_val as Dictionary
	for rk_v in rq_d.keys():
		var rk := String(rk_v)
		if rk in ["has", "lacks", "any", "two_of"]:
			if not (rq_d[rk_v] is Array):
				errors.append("%s: requires.%s must be an array" % [ctx, rk])
				continue
			var arr: Array = rq_d[rk_v] as Array
			if rk == "two_of" and arr.size() < 2:
				errors.append("%s: requires.two_of needs at least 2 entries" % ctx)
			for tok_v in arr:
				var tok := String(tok_v)
				if is_clue_id(tok) and not clues_by_id.has(tok):
					errors.append("%s: requires.%s references missing clue '%s'" % [ctx, rk, tok])
		elif rk == "trust":
			if not (rq_d[rk_v] is Dictionary) or (rq_d[rk_v] as Dictionary).is_empty():
				errors.append("%s: requires.trust must be a non-empty object" % ctx)
				continue
			var tr_d: Dictionary = rq_d[rk_v] as Dictionary
			for who_v in tr_d.keys():
				var who := String(who_v)
				if not trust_dict.has(who):
					errors.append("%s: requires.trust references unknown trust key '%s'" % [ctx, who])
				var tv_raw: Variant = tr_d[who_v]
				if not (tv_raw is int or tv_raw is float):
					errors.append("%s: requires.trust.%s must be a number" % [ctx, who])
				else:
					var tv := int(tv_raw)
					if tv < t_min or tv > t_max:
						errors.append("%s: requires.trust.%s value %d outside %d..%d" % [ctx, who, tv, t_min, t_max])
		elif rk == "unless":
			_validate_requires(rq_d[rk_v], "%s.unless" % ctx, clues_by_id, trust_dict, t_min, t_max, errors)
		elif rk == "count_of":
			if not (rq_d[rk_v] is Dictionary):
				errors.append("%s: requires.count_of must be an object" % ctx)
				continue
			var co: Dictionary = rq_d[rk_v] as Dictionary
			var n_raw: Variant = co.get("n", null)
			var of_v: Variant = co.get("of", null)
			if not (n_raw is int or n_raw is float) or int(n_raw) < 1:
				errors.append("%s: requires.count_of.n must be >= 1" % ctx)
			if not (of_v is Array) or (of_v as Array).is_empty():
				errors.append("%s: requires.count_of.of must be a non-empty array" % ctx)
				continue
			var of_arr: Array = of_v as Array
			if (n_raw is int or n_raw is float) and of_arr.size() < int(n_raw):
				errors.append("%s: requires.count_of.of has %d entries (< n=%d)" % [ctx, of_arr.size(), int(n_raw)])
			for sub_i in range(of_arr.size()):
				_validate_requires(of_arr[sub_i], "%s.count_of[%d]" % [ctx, sub_i], clues_by_id, trust_dict, t_min, t_max, errors)
		else:
			errors.append("%s: unknown requires key '%s'" % [ctx, rk])


static func _validate_effects(effs_val: Variant, ctx: String, clues_by_id: Dictionary, trust_dict: Dictionary, conclusions_by_id: Dictionary, errors: Array[String]) -> void:
	if not (effs_val is Array):
		return
	for eff_v in (effs_val as Array):
		if not (eff_v is Dictionary):
			continue
		var eff: Dictionary = eff_v as Dictionary
		if eff.has("clue"):
			var ec := String(eff["clue"])
			if not clues_by_id.has(ec):
				errors.append("%s: effect references missing clue '%s'" % [ctx, ec])
		if eff.has("as"):
			var alias_id := String(eff["as"])
			if not eff.has("clue"):
				errors.append("%s: effect has 'as' ('%s') without 'clue'" % [ctx, alias_id])
			elif not clues_by_id.has(alias_id):
				errors.append("%s: effect 'as' references missing clue '%s'" % [ctx, alias_id])
			else:
				var alias_def: Dictionary = clues_by_id[alias_id] as Dictionary
				var counts_as := String(alias_def.get("counts_as", ""))
				if counts_as != "" and counts_as != String(eff["clue"]):
					errors.append("%s: effect 'as' '%s' counts_as '%s' does not match clue '%s'" % [ctx, alias_id, counts_as, String(eff["clue"])])
		if eff.has("trust"):
			var et := String(eff["trust"])
			if not trust_dict.has(et):
				errors.append("%s: effect references unknown trust key '%s'" % [ctx, et])
		if eff.has("prove"):
			var ep := String(eff["prove"])
			if not conclusions_by_id.has(ep):
				errors.append("%s: effect references missing conclusion '%s'" % [ctx, ep])


## Validates ALL discovered data/rpg/*.json files: every case_*.json file,
## every clues_case_*.json file, show_clues.json, speakers.json, and start.json.
## Checks schema integrity, zero missing targets, variant_of & group expansion,
## every line reachable from its scene's start, and no dead ends.
static func validate_all() -> Array[String]:
	var errors: Array[String] = []
	var discovered_cases := discover_case_files()
	var discovered_clues := discover_clue_files()
	var start_data := load_start(true)
	var all_clues_data := load_all_clues(true)
	var all_cases_data := load_all_cases(true)
	var show_clues_data := load_show_clues(true)
	var speakers_map := load_speakers(true)
	# Also refresh Case One caches so callers see the latest data.
	load_case_one(true)
	load_clues_case_one(true)

	if start_data.is_empty():
		errors.append("start.json failed to load or is empty")
		return errors
	if discovered_clues.is_empty() or all_clues_data.is_empty():
		errors.append("one or more clues_case_*.json files failed to load or are empty")
		return errors
	if discovered_cases.is_empty() or all_cases_data.is_empty():
		errors.append("one or more case_*.json files failed to load or are empty")
		return errors
	if (all_clues_data.get("files", []) as Array).size() != discovered_clues.size():
		errors.append("not all discovered clues_case_*.json files were loaded")
	if (all_cases_data.get("files", []) as Array).size() != discovered_cases.size():
		errors.append("not all discovered case_*.json files were loaded")
	if show_clues_data.is_empty():
		errors.append("show_clues.json failed to load or is empty")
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

	var clues_by_id: Dictionary = all_clues_data.get("clues_by_id", {})
	var conclusions_by_id: Dictionary = all_clues_data.get("conclusions_by_id", {})
	if clues_by_id.is_empty():
		errors.append("no clues loaded from clues_case_*.json files")
	for c_v in (all_clues_data.get("clues", []) as Array):
		var c: Dictionary = c_v as Dictionary
		var cid := String(c.get("id", ""))
		if not is_clue_id(cid):
			errors.append("clue id '%s' does not match clue ID format" % cid)
		if String(c.get("title", "")).strip_edges().is_empty():
			errors.append("clue '%s' missing title" % cid)
		if String(c.get("summary", "")).strip_edges().is_empty():
			errors.append("clue '%s' missing summary" % cid)
		if c.has("counts_as"):
			var target_cid := String(c.get("counts_as", ""))
			if target_cid == "" or target_cid == cid or not clues_by_id.has(target_cid):
				errors.append("clue '%s' has invalid counts_as '%s'" % [cid, target_cid])
	for co_v in (all_clues_data.get("conclusions", []) as Array):
		var co: Dictionary = co_v as Dictionary
		var coid := String(co.get("id", "?"))
		if int(co.get("needs", 0)) != 2:
			errors.append("conclusion '%s' needs must be 2" % coid)
		for cid_v in (co.get("clues", []) as Array):
			var cid := String(cid_v)
			if not clues_by_id.has(cid):
				errors.append("conclusion '%s' references missing clue '%s'" % [coid, cid])

	var scenes: Dictionary = all_cases_data.get("scenes", {})
	if scenes.is_empty():
		errors.append("no scenes loaded across discovered case_*.json files")

	var show_people: Dictionary = show_clues_data.get("people", {}) as Dictionary

	for sid_v in (all_cases_data.get("scene_order", []) as Array):
		var sid := String(sid_v)
		var sc: Dictionary = scenes[sid]
		if sc.has("requires"):
			_validate_requires(sc["requires"], "scene %s" % sid, clues_by_id, trust_dict, t_min, t_max, errors)
		var lines_by_id: Dictionary = sc.get("lines_by_id", {})
		var groups: Dictionary = sc.get("groups", {})
		var variants: Dictionary = sc.get("variants", {})
		var start_id := String(sc.get("start", ""))
		if not lines_by_id.has(start_id):
			errors.append("scene %s: start line '%s' missing" % [sid, start_id])
			continue

		# Build directed adjacency graph (forward and reverse) for reachability & dead-end checks
		var fwd: Dictionary = {} # node_id -> Array[String] (including "END" / "END_GAME")
		var rev: Dictionary = {"END": [], "END_GAME": []}
		for lid_v in lines_by_id.keys():
			var lid := String(lid_v)
			fwd[lid] = []
			rev[lid] = []

		for lid_v in lines_by_id.keys():
			var lid := String(lid_v)
			var ln: Dictionary = lines_by_id[lid]
			var ctx := "scene %s line %s" % [sid, lid]
			if String(ln.get("type", "")) == "says":
				var spk := String(ln.get("speaker", "")).to_lower()
				if spk == "" or not speakers_map.has(spk):
					errors.append("%s: speaker '%s' missing from speakers.json" % [ctx, spk])
			if ln.has("talk"):
				var twho := String(ln.get("talk", "")).to_lower()
				if twho == "" or not show_people.has(twho):
					errors.append("%s: talk person '%s' missing from show_clues.json" % [ctx, twho])
			if ln.has("requires"):
				_validate_requires(ln["requires"], ctx, clues_by_id, trust_dict, t_min, t_max, errors)

			var targets: Array[String] = []
			if ln.has("check"):
				var chk: Dictionary = ln["check"]
				var csk := String(chk.get("skill", ""))
				if not skills_dict.has(csk):
					errors.append("%s: unknown check skill '%s'" % [ctx, csk])
				var diff := int(chk.get("difficulty", -1))
				if diff < 7 or diff > 13:
					errors.append("%s: check difficulty %d outside 7..13" % [ctx, diff])
				for branch in ["on_pass", "on_fail"]:
					var tgt := String(chk.get(branch, ""))
					if tgt == "" or (not is_end_target(tgt) and not lines_by_id.has(tgt)):
						errors.append("%s: missing check.%s target '%s'" % [ctx, branch, tgt])
					else:
						targets.append(tgt)
			else:
				var nxt := String(ln.get("next", ""))
				if nxt == "" or (not is_end_target(nxt) and not lines_by_id.has(nxt)):
					errors.append("%s: missing next target '%s'" % [ctx, nxt])
				else:
					targets.append(nxt)

			# Effects validation
			if ln.has("effects"):
				_validate_effects(ln["effects"], ctx, clues_by_id, trust_dict, conclusions_by_id, errors)

			# Expand targets through group and variant_of sets
			var expanded: Array[String] = []
			for t in targets:
				for et in _expand_target(t, lines_by_id, groups, variants):
					if not expanded.has(et):
						expanded.append(et)

			fwd[lid] = expanded
			for t in expanded:
				if not rev.has(t):
					rev[t] = []
				(rev[t] as Array).append(lid)

		# Forward BFS from start_id (expanding group / variant_of if start itself is one)
		var reachable: Dictionary = {}
		var q: Array[String] = []
		for sl in _expand_target(start_id, lines_by_id, groups, variants):
			if not is_end_target(sl) and not reachable.has(sl):
				reachable[sl] = true
				q.append(sl)

		while not q.is_empty():
			var cur: String = q.pop_front()
			for nxt in (fwd.get(cur, []) as Array):
				var ns := String(nxt)
				if is_end_target(ns):
					continue
				if not reachable.has(ns):
					reachable[ns] = true
					q.append(ns)

		for lid_v in lines_by_id.keys():
			var lid := String(lid_v)
			if not reachable.has(lid):
				errors.append("scene %s: unreachable line '%s'" % [sid, lid])

		# Reverse BFS from END / END_GAME to ensure zero dead ends
		var can_end: Dictionary = {"END": true, "END_GAME": true}
		var rq: Array[String] = ["END", "END_GAME"]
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

	# Validate show_clues.json completely
	if show_people.is_empty():
		errors.append("show_clues.json has no people entries")
	for person_v in show_people.keys():
		var person := String(person_v)
		if not speakers_map.has(person.to_lower()):
			errors.append("show_clues.json: unknown person '%s' missing from speakers.json" % person)
		var pdata: Dictionary = show_people[person_v] as Dictionary
		var defs: Variant = pdata.get("default", [])
		if not (defs is Array) or (defs as Array).is_empty():
			errors.append("show_clues.json: person '%s' missing non-empty default array" % person)
		else:
			for dln_v in (defs as Array):
				var dln: Dictionary = dln_v as Dictionary
				var dspk := String(dln.get("speaker", "")).to_lower()
				if not speakers_map.has(dspk):
					errors.append("show_clues.json: person '%s' default unknown speaker '%s'" % [person, dspk])
				if String(dln.get("text", "")).strip_edges().is_empty():
					errors.append("show_clues.json: person '%s' default has empty text" % person)
		var pclues: Variant = pdata.get("clues", {})
		if pclues is Dictionary:
			for cid_v in (pclues as Dictionary).keys():
				var cid := String(cid_v)
				if not clues_by_id.has(cid):
					errors.append("show_clues.json: person '%s' references missing clue '%s'" % [person, cid])
				var entries: Variant = (pclues as Dictionary)[cid_v]
				if not (entries is Array) or (entries as Array).is_empty():
					errors.append("show_clues.json: person '%s' clue '%s' has empty entries" % [person, cid])
					continue
				for entry_v in (entries as Array):
					var entry: Dictionary = entry_v as Dictionary
					var ectx := "show_clues.json: person '%s' clue '%s'" % [person, cid]
					if entry.has("requires"):
						_validate_requires(entry["requires"], ectx, clues_by_id, trust_dict, t_min, t_max, errors)
					var elines: Variant = entry.get("lines", [])
					if not (elines is Array) or (elines as Array).is_empty():
						errors.append("%s entry has empty lines" % ectx)
					else:
						for eln_v in (elines as Array):
							var eln: Dictionary = eln_v as Dictionary
							var espk := String(eln.get("speaker", "")).to_lower()
							if not speakers_map.has(espk):
								errors.append("%s unknown speaker '%s'" % [ectx, espk])
							if String(eln.get("text", "")).strip_edges().is_empty():
								errors.append("%s has empty text" % ectx)
					if entry.has("effects"):
						_validate_effects(entry["effects"], ectx, clues_by_id, trust_dict, conclusions_by_id, errors)

	return errors
