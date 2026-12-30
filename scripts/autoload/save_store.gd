class_name SaveStore
extends RefCounted
## Dedicated persistence layer for Notes from the Northwing:
## atomic JSON writes with healthy-only .bak rotation, multi-slot journey saves,
## archive + scholar-profile storage, settings.cfg, and legacy userdata migration.

const SAVE_SLOT_COUNT := 3


static func join_dir(dir: String, filename: String) -> String:
	if dir.ends_with("://") or dir.ends_with("/"):
		return dir + filename
	return dir + "/" + filename


static func slot_filename(slot_idx: int) -> String:
	var idx := clampi(slot_idx, 1, SAVE_SLOT_COUNT)
	return "save_run.json" if idx == 1 else "save_slot_%d.json" % idx


static func slot_path(storage_dir: String, slot_idx: int) -> String:
	return join_dir(storage_dir, slot_filename(slot_idx))


static func parse_json_dict(txt: String) -> Variant:
	if txt.strip_edges() == "":
		return null
	var jp := JSON.new()
	if jp.parse(txt) == OK and typeof(jp.data) == TYPE_DICTIONARY:
		return jp.data
	return null


static func write_json_atomic(path: String, payload: Dictionary) -> bool:
	var raw := JSON.stringify(payload)
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(raw)
	f.flush()
	f.close()
	var abs_path := ProjectSettings.globalize_path(path)
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_bak := ProjectSettings.globalize_path(path + ".bak")
	# Only rotate the existing file into .bak if it parses cleanly, so a damaged
	# primary file can never clobber a healthy backup.
	if FileAccess.file_exists(path):
		var old_txt := FileAccess.get_file_as_string(path)
		if parse_json_dict(old_txt) != null:
			DirAccess.copy_absolute(abs_path, abs_bak)
	var err := DirAccess.rename_absolute(abs_tmp, abs_path)
	if err != OK:
		var fallback := FileAccess.open(path, FileAccess.WRITE)
		if not fallback:
			return false
		fallback.store_string(raw)
		fallback.flush()
		fallback.close()
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)
	return true


static func read_json_with_backup(path: String) -> Dictionary:
	var has_primary := FileAccess.file_exists(path)
	if has_primary:
		var txt := FileAccess.get_file_as_string(path)
		var parsed = parse_json_dict(txt)
		if parsed != null:
			return {"ok": true, "data": parsed, "corrupt": false, "from_backup": false}
	var bak_path := path + ".bak"
	if FileAccess.file_exists(bak_path):
		var btxt := FileAccess.get_file_as_string(bak_path)
		var bparsed = parse_json_dict(btxt)
		if bparsed != null:
			return {"ok": true, "data": bparsed, "corrupt": false, "from_backup": true}
	return {"ok": false, "data": {}, "corrupt": has_primary, "from_backup": false}


static func remove_with_backups(path: String) -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


static func migrate_legacy_user_data(storage_dir: String) -> void:
	# Copy saves/archive/settings from the legacy "At the Mountains of Madness"
	# userdata directory on first launch without overwriting newer files.
	if storage_dir != "user://":
		return
	var cur_dir := OS.get_user_data_dir()
	var legacy_dir := cur_dir.get_base_dir().path_join("At the Mountains of Madness")
	if legacy_dir == cur_dir or not DirAccess.dir_exists_absolute(legacy_dir):
		return
	DirAccess.make_dir_recursive_absolute(cur_dir)
	for fname in ["save_run.json", "save_slot_2.json", "save_slot_3.json", "archive.json", "settings.cfg"]:
		var src := legacy_dir.path_join(fname)
		var dst := cur_dir.path_join(fname)
		if FileAccess.file_exists(src) and not FileAccess.file_exists(dst):
			DirAccess.copy_absolute(src, dst)


static func has_returning_player_data(storage_dir: String) -> bool:
	if FileAccess.file_exists(join_dir(storage_dir, "archive.json")):
		return true
	for s_idx in range(1, SAVE_SLOT_COUNT + 1):
		if FileAccess.file_exists(slot_path(storage_dir, s_idx)):
			return true
	return false


static func load_settings(gs: Node) -> void:
	var returning := has_returning_player_data(gs._storage_dir)
	var cfg := ConfigFile.new()
	if cfg.load(gs.settings_path) != OK:
		gs.tutorial_status = "skipped" if returning else "active"
		gs.tutorial_step = "done" if returning else "move"
		gs.tutorial_move_dist = 0.0
		gs.tutorial_sneak_dist = 0.0
		return
	gs.volume = clampf(float(cfg.get_value("audio", "volume", 0.8)), 0.0, 1.0)
	gs.muted = bool(cfg.get_value("audio", "muted", false))
	var d := String(cfg.get_value("game", "difficulty", "standard"))
	if gs.DIFFICULTIES.has(d):
		gs.difficulty = d
	var slot_v := clampi(int(cfg.get_value("game", "active_save_slot", 1)), 1, SAVE_SLOT_COUNT)
	gs.active_save_slot = slot_v
	gs.save_run_path = slot_path(gs._storage_dir, slot_v)
	gs.outline_scale = clampf(float(cfg.get_value("video", "outline_scale", 1.0)), 0.0, 1.5)
	gs.brightness = clampf(float(cfg.get_value("video", "brightness", 1.0)), 0.5, 1.6)
	var dh := String(cfg.get_value("video", "dyer_highlight", "subtle")).to_lower()
	if gs.DYER_HIGHLIGHT_MODES.has(dh):
		gs.dyer_highlight = dh
	else:
		gs.dyer_highlight = "subtle"
	var gq := String(cfg.get_value("video", "graphics_quality", "high")).to_lower()
	if gs.GRAPHICS_QUALITY_MODES.has(gq):
		gs.graphics_quality = gq
	else:
		gs.graphics_quality = "high"
	var ts_val := float(cfg.get_value("video", "ui_text_scale", 1.0))
	if absf(ts_val - 1.5) < 0.05:
		gs.ui_text_scale = 1.5
	elif absf(ts_val - 1.25) < 0.05:
		gs.ui_text_scale = 1.25
	else:
		gs.ui_text_scale = 1.0
	gs.fx_screen_shake = bool(cfg.get_value("video", "fx_screen_shake", true))
	gs.fx_camera_roll_lock = bool(cfg.get_value("video", "fx_camera_roll_lock", false))
	gs.fx_chromatic_aberration = bool(cfg.get_value("video", "fx_chromatic_aberration", true))
	gs.fx_haptics = bool(cfg.get_value("input", "fx_haptics", true))
	gs.fx_cross_hatch = bool(cfg.get_value("video", "fx_cross_hatch", true))
	gs.fx_full_advice = bool(cfg.get_value("game", "fx_full_advice", false))
	gs.fx_steady_instruments = bool(cfg.get_value("game", "fx_steady_instruments", false))
	var ec := String(cfg.get_value("game", "equipped_curio", "none"))
	if MiskatonicCurios.CATALOG.has(ec):
		gs.equipped_curio = ec
	var sc := String(cfg.get_value("game", "secondary_curio", "none"))
	if MiskatonicCurios.CATALOG.has(sc):
		gs.secondary_curio = sc
	if cfg.has_section("tutorial"):
		var t_status := String(cfg.get_value("tutorial", "status", "skipped" if returning else "active"))
		if not (t_status in ["active", "completed", "skipped"]):
			t_status = "skipped" if returning else "active"
		var t_step := String(cfg.get_value("tutorial", "step", "done" if t_status != "active" else "move"))
		if not GuidedOpening.is_valid_step(t_step):
			t_step = "done" if t_status != "active" else "move"
		if t_status == "active" and t_step == "done":
			t_status = "completed"
		gs.tutorial_status = t_status
		gs.tutorial_step = t_step
		var raw_done = cfg.get_value("tutorial", "done_steps", []) if cfg.has_section_key("tutorial", "done_steps") else null
		var loaded_done: Array[String] = []
		if raw_done is Array:
			for sid_v in raw_done:
				var sid := String(sid_v)
				if GuidedOpening.is_valid_step(sid) and sid != "done" and not loaded_done.has(sid):
					loaded_done.append(sid)
		else:
			var cur_i := GuidedOpening.step_index(t_step)
			for i in range(cur_i):
				var sid_old: String = GuidedOpening.STEP_ORDER[i]
				if sid_old != "done":
					loaded_done.append(sid_old)
		gs.tutorial_steps_done = loaded_done
	else:
		gs.tutorial_status = "skipped" if returning else "active"
		gs.tutorial_step = "done" if returning else "move"
		gs.tutorial_steps_done.clear()
	gs.tutorial_move_dist = 0.0
	gs.tutorial_sneak_dist = 0.0
	gs.tutorial_ruins_time = 0.0
	gs.tutorial_flare_gifted = false
	if cfg.has_section("keybinds"):
		for act in cfg.get_section_keys("keybinds"):
			var kc := int(cfg.get_value("keybinds", act, 0))
			if kc > 0:
				gs.rebind_action_key(act, kc as Key, false)
	if cfg.has_section("joybinds"):
		for act in cfg.get_section_keys("joybinds"):
			var btn := int(cfg.get_value("joybinds", act, -1))
			if btn >= 0:
				gs.rebind_action_joy_button(act, btn, false)


static func save_settings(gs: Node) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume", gs.volume)
	cfg.set_value("audio", "muted", gs.muted)
	cfg.set_value("game", "difficulty", gs.difficulty)
	cfg.set_value("game", "active_save_slot", gs.active_save_slot)
	cfg.set_value("game", "equipped_curio", gs.equipped_curio)
	cfg.set_value("game", "secondary_curio", gs.secondary_curio)
	cfg.set_value("video", "outline_scale", gs.outline_scale)
	cfg.set_value("video", "brightness", gs.brightness)
	cfg.set_value("video", "dyer_highlight", gs.dyer_highlight)
	cfg.set_value("video", "graphics_quality", gs.graphics_quality)
	cfg.set_value("video", "ui_text_scale", gs.ui_text_scale)
	cfg.set_value("video", "fx_screen_shake", gs.fx_screen_shake)
	cfg.set_value("video", "fx_camera_roll_lock", gs.fx_camera_roll_lock)
	cfg.set_value("video", "fx_chromatic_aberration", gs.fx_chromatic_aberration)
	cfg.set_value("input", "fx_haptics", gs.fx_haptics)
	cfg.set_value("game", "fx_full_advice", gs.fx_full_advice)
	cfg.set_value("game", "fx_steady_instruments", gs.fx_steady_instruments)
	cfg.set_value("video", "fx_cross_hatch", gs.fx_cross_hatch)
	cfg.set_value("tutorial", "status", gs.tutorial_status)
	cfg.set_value("tutorial", "step", gs.tutorial_step)
	cfg.set_value("tutorial", "done_steps", gs.tutorial_steps_done)
	for act in gs.custom_keybinds.keys():
		cfg.set_value("keybinds", String(act), int(gs.custom_keybinds[act]))
	for act in gs.custom_joybinds.keys():
		cfg.set_value("joybinds", String(act), int(gs.custom_joybinds[act]))
	cfg.save(gs.settings_path)


static func summarize_run(path: String) -> Dictionary:
	var res := read_json_with_backup(path)
	if not bool(res["ok"]):
		return {"summary": {}, "corrupt": bool(res["corrupt"])}
	var d: Dictionary = res["data"]
	var raw_sc = d.get("seed_code", "")
	var raw_ch = d.get("chapter", 1)
	if typeof(raw_sc) != TYPE_STRING or String(raw_sc) == "" or not (typeof(raw_ch) == TYPE_INT or typeof(raw_ch) == TYPE_FLOAT):
		return {"summary": {}, "corrupt": true}
	var lit_b := 0
	var raw_beacons = d.get("beacons_lit", [])
	if typeof(raw_beacons) == TYPE_ARRAY:
		for bl in (raw_beacons as Array):
			if bool(bl):
				lit_b += 1
	var att_p := 0
	var raw_pylons = d.get("pylons_attuned", [])
	if typeof(raw_pylons) == TYPE_ARRAY:
		for pl in (raw_pylons as Array):
			if bool(pl):
				att_p += 1
	var raw_murals = d.get("murals_decoded", {})
	var mural_n := (raw_murals as Dictionary).size() if typeof(raw_murals) == TYPE_DICTIONARY else 0
	var raw_diff = d.get("difficulty", "standard")
	var raw_cp = d.get("checkpoint", "Camp Log")
	return {
		"corrupt": false,
		"summary": {
			"seed_code": String(raw_sc),
			"difficulty": String(raw_diff) if typeof(raw_diff) == TYPE_STRING else "standard",
			"chapter": int(raw_ch),
			"checkpoint": String(raw_cp) if typeof(raw_cp) == TYPE_STRING else "Camp Log",
			"murals": mural_n,
			"beacons": lit_b,
			"pylons": att_p,
		},
	}


static func save_run(gs: Node, checkpoint_label: String = "Expedition Log") -> bool:
	if gs.ended or not gs.started or gs._loading_run:
		return false
	var iw_xs: Array = []
	for iw in gs.ice_walls:
		iw_xs.append(float(iw.get("x", 0.0)))
	var elapsed_ms := int(roundf(gs.run_elapsed_sec * 1000.0)) if gs.run_elapsed_sec > 0.0 else maxi(0, Time.get_ticks_msec() - gs.run_start_msec)
	var snap := {
		"version": gs.VERSION,
		"save_format": gs.SAVE_FORMAT_VERSION,
		"checkpoint": checkpoint_label,
		"elapsed_msec": elapsed_ms,
		"ice_wall_count": gs.ice_walls.size(),
		"ice_wall_xs": iw_xs,
	}
	for field in gs.RUN_SAVE_HEADER:
		snap[field] = gs.get(field)
	for field in gs.RUN_SAVE_FIELDS.keys():
		var spec: Dictionary = gs.RUN_SAVE_FIELDS[field]
		if bool(spec.get("int_set", false)):
			var int_keys := []
			for k in (gs.get(field) as Dictionary).keys():
				int_keys.append(int(k))
			snap[field] = int_keys
		else:
			snap[field] = gs.get(field)
	for flag in gs.WORLD_SAVE_FLAGS:
		var flags := []
		for obj in (gs.get(String(flag["list"])) as Array):
			flags.append(bool(obj[flag["key"]]))
		snap[String(flag["save_as"])] = flags

	var ok := write_json_atomic(gs.save_run_path, snap)
	if ok:
		gs._save_corrupt = false
		gs.save_scholar_profile()
	return ok


static func load_saved_run(gs: Node) -> bool:
	var res := read_json_with_backup(gs.save_run_path)
	gs._save_corrupt = bool(res["corrupt"])
	if not bool(res["ok"]):
		return false
	var d: Dictionary = res["data"]
	var raw_sc = d.get("seed_code", "")
	var raw_diff = d.get("difficulty", "standard")
	var raw_ch = d.get("chapter", 1)
	if typeof(raw_sc) != TYPE_STRING or String(raw_sc) == "" or not (typeof(raw_ch) == TYPE_INT or typeof(raw_ch) == TYPE_FLOAT):
		gs._save_corrupt = true
		return false
	var sc := String(raw_sc)
	var diff_k := String(raw_diff) if typeof(raw_diff) == TYPE_STRING and gs.DIFFICULTIES.has(String(raw_diff)) else "standard"

	# 1. Rebuild the chapter layout cleanly without emitting begin/autosave events.
	gs._load_run_field("mutators", d.get("mutators", {}), {"fixed_keys": true})
	gs.is_daily_dispatch = bool(d.get("is_daily_dispatch", false))
	gs._loading_run = true
	gs.build_expedition(sc, diff_k)
	var saved_chap := int(raw_ch)
	if saved_chap == 0:
		gs.enter_miskatonic_campus(false, true)
	elif saved_chap == 2:
		gs.enter_subterranean_sea(true)
	elif saved_chap == 3:
		gs.enter_violet_rim(true)
	elif saved_chap == 4:
		gs.enter_miskatonic_university(true)
	elif saved_chap == 5:
		gs.enter_innsmouth_expedition(true)
	elif saved_chap == 6:
		gs.enter_dunwich_expedition(true)
	elif saved_chap == 7:
		gs.enter_hyperborea_expedition(true)
	elif saved_chap == 8:
		gs.enter_stregoicavar_expedition(true)
	gs._loading_run = false
	gs.chapter_transition_timer = 0.0

	# 2. Overlay the saved values onto the freshly rebuilt world.
	for field in gs.RUN_SAVE_FIELDS.keys():
		if d.has(field):
			gs._load_run_field(field, d[field], gs.RUN_SAVE_FIELDS[field])
	# 2b. Once a shared scholar profile exists in archive.json, it overrides any older
	# scholar fields inside a run save so loading an older slot never rolls back XP, skills, or gear.
	gs.load_scholar_profile()
	for flag in gs.WORLD_SAVE_FLAGS:
		var objs: Array = gs.get(String(flag["list"]))
		var saved_flags = d.get(String(flag["save_as"]), [])
		if typeof(saved_flags) == TYPE_ARRAY:
			for i in range(mini(objs.size(), (saved_flags as Array).size())):
				objs[i][flag["key"]] = bool(saved_flags[i])
	var saved_iw_xs = d.get("ice_wall_xs", null)
	if typeof(saved_iw_xs) == TYPE_ARRAY:
		var kept_walls: Array = []
		for iw in gs.ice_walls:
			var wx := float(iw.get("x", -999.0))
			for sx in (saved_iw_xs as Array):
				if absf(wx - float(sx)) < 0.15:
					kept_walls.append(iw)
					break
		gs.ice_walls = kept_walls
	else:
		var iw_target := int(d.get("ice_wall_count", gs.ice_walls.size()))
		while gs.ice_walls.size() > iw_target:
			gs.ice_walls.pop_back()

	# 3. Keep loaded values consistent with the rebuilt world and with each other.
	if gs.chapter == 0:
		gs._set_campus_room(gs.campus_room)
	gs.player_x = clampf(gs.player_x, 1.5, gs.world_len - 1.5)
	gs.shoggoth_x = clampf(gs.shoggoth_x, 2.5, gs.world_len - 2.5)
	gs.lamp_on = gs.lamp_on and gs.battery > 0.0
	if gs.known_glyphs.size() != 3:
		gs.known_glyphs = ["", "", ""]
	for i in range(3):
		gs.known_glyphs[i] = String(gs.known_glyphs[i])
	# A chase in progress resumes as a chase (Chapter I only; later chapters have none).
	if not (gs.chapter == 1 and gs.escape_active and gs.escape_mode in ["seal", "open"]):
		gs.escape_active = false
		gs.escape_mode = ""
		gs.gate_open_timer = 0.0
		gs.gate_opened = false

	# 4. Everything momentary starts from rest.
	gs.player_vx = 0.0
	gs.player_vy = 0.0
	gs.player_grounded = true
	gs.mantle_timer = 0.0
	gs.drop_through_timer = 0.0
	gs.aim_active = false
	gs.aim_kind = ""
	gs.slide_timer = 0.0
	gs.air_dash_used = false
	gs.shoggoth_state = "STALK"
	gs.shoggoth_windup = 0.0
	gs.shoggoth_lunging = 0.0
	gs.shoggoth_lash_windup = 0.0
	gs.shoggoth_lash_active = 0.0
	var saved_ms := int(d.get("elapsed_msec", 0))
	if not d.has("run_elapsed_sec"):
		gs.run_elapsed_sec = maxf(0.0, float(saved_ms) / 1000.0)
	gs.run_start_msec = Time.get_ticks_msec() - saved_ms
	gs.started = true
	gs.ended = false
	gs.dialogue_open = false
	gs.radio_open = false
	gs.journal_open = false
	gs.mural_rubbing_open = false
	gs.star_lock_open = false
	gs.mythos_puzzle_open = false
	gs.state_changed.emit()
	return true


static func read_archive(path: String) -> Dictionary:
	var fallback := {
		"endings": [], "cleared": 0, "kills": 0, "best_sec": -1,
		"plates": [], "curios": ["none"], "medals": {}, "scholar_profile": {},
	}
	var res := read_json_with_backup(path)
	if not bool(res["ok"]):
		return {"archive": fallback, "corrupt": bool(res["corrupt"])}
	var parsed: Dictionary = res["data"]
	var raw_curios = parsed.get("curios", ["none"])
	var cur_list: Array = raw_curios if typeof(raw_curios) == TYPE_ARRAY else ["none"]
	if not cur_list.has("none"):
		cur_list.push_front("none")
	var raw_endings = parsed.get("endings", [])
	var end_list: Array = raw_endings if typeof(raw_endings) == TYPE_ARRAY else []
	var raw_plates = parsed.get("plates", [])
	var plate_list: Array = raw_plates if typeof(raw_plates) == TYPE_ARRAY else []
	var raw_medals = parsed.get("medals", {})
	var med_dict: Dictionary = raw_medals if typeof(raw_medals) == TYPE_DICTIONARY else {}
	var raw_prof = parsed.get("scholar_profile", {})
	var prof_dict: Dictionary = raw_prof if typeof(raw_prof) == TYPE_DICTIONARY else {}
	return {
		"corrupt": false,
		"archive": {
			"endings": end_list,
			"cleared": int(parsed.get("cleared", 0)),
			"kills": int(parsed.get("kills", 0)),
			"best_sec": int(parsed.get("best_sec", -1)),
			"plates": plate_list,
			"curios": cur_list,
			"medals": med_dict,
			"scholar_profile": prof_dict,
		},
	}


static func write_archive(path: String, arch: Dictionary, is_corrupt: bool) -> bool:
	if is_corrupt:
		return false
	return write_json_atomic(path, arch)


const SCHOLAR_PROFILE_FIELDS: Array[String] = [
	"research_xp", "research_xp_total", "skill_checks_passed",
	"scholar_skills", "gear_tiers", "dept_reputation",
	"tomes_studied", "commissions_completed",
	"scholar_background", "_applied_background_id",
	"equipped_companion", "hypotheses_solved",
	"return_expedition_ngplus", "ngplus_term_count",
]


static func build_scholar_profile_dict(gs: Node) -> Dictionary:
	var out := {}
	for field in SCHOLAR_PROFILE_FIELDS:
		var val = gs.get(field)
		if val is Dictionary:
			out[field] = (val as Dictionary).duplicate(true)
		elif val is Array:
			out[field] = (val as Array).duplicate(true)
		else:
			out[field] = val
	return out


static func apply_scholar_profile(gs: Node, prof: Dictionary) -> bool:
	if prof.is_empty():
		return false
	for field in SCHOLAR_PROFILE_FIELDS:
		if prof.has(field) and gs.RUN_SAVE_FIELDS.has(field):
			gs._load_run_field(field, prof[field], gs.RUN_SAVE_FIELDS[field])
	return true
