extends Node

signal state_changed
signal toast_requested(msg: String, duration: float)
signal field_thought(msg: String, duration: float)
signal float_text_requested(world_x: float, world_y: float, text: String, color: Color)
signal log_requested(title: String, body: String, tag: String, choices: Array)
signal ending_triggered(kind: String, title: String, body: String)
signal chapter_entered(chapter_num: int)
signal echo_emitted(world_x: float, radius: float)
signal blast_detonated(world_x: float)

const VERSION := "3.5.0"
const ZONE_LEN := 16.0
const ENDINGS_TOTAL := 5

const DIFFICULTIES := {
	"standard": {
		"key": "standard",
		"label": "Expedition",
		"heat_drain": 1.0,
		"damage_mul": 1.0,
		"shog_speed_mul": 1.0,
		"start_flares": 3,
		"battery_drain": 1.0,
	},
	"hard": {
		"key": "hard",
		"label": "Polar Gale",
		"heat_drain": 1.38,
		"damage_mul": 1.35,
		"shog_speed_mul": 1.22,
		"start_flares": 2,
		"battery_drain": 1.25,
	},
}

const SEAL_GLYPHS := ["STAR", "EYE", "WAVE", "WING", "SPIRE"]

const MURAL_POOL := [
	{"title": "ARRIVAL FROM THE STARS", "text": "Winged star-headed beings descending from outer void onto a boiling Earth, raising vast five-pointed cities before humanity existed."},
	{"title": "CREATION OF THE SHOGGOTHS", "text": "Viscous black masses shaped by hypnotic musical piping to haul cyclopean basalt blocks from the polar ocean."},
	{"title": "THE GREAT REBELLION", "text": "Carvings show servant protoplasm imitating the masters' five-voiced piping—surging upward in a riot of crimson eyes."},
	{"title": "THE FINAL WARNING", "text": "A tidal wave of black eyes sweeping a spiral stair beneath a five-pointed star seal meant never to be opened."},
	{"title": "WAR WITH THE STAR-SPAWN", "text": "Colossal winged Elder Things battling strange octopus-headed titans from across the cosmos amid volcanic steam."},
	{"title": "THE SUBTERRANEAN SEA", "text": "Far below the black masonry lies a warm, phosphorescent ocean teeming with blind albino life and ancient beacons."},
	{"title": "THE FALL OF THE POLAR CITIES", "text": "As ice crept south across millennia, the Old Ones retreated downward, sealing great basalt valves behind their retreating lamps."},
	{"title": "CARTOGRAPHY OF MADNESS", "text": "Star-charts carved in inverted relief point toward a mountain range even higher and blacker beyond the western mirage."},
]

const HALL_ARCHETYPES := [
	{"key": "gallery", "name": "COLLAPSED GALLERY", "tint": Color(0.14, 0.17, 0.22), "icicle_mul": 0.72, "heat_mul": 1.0, "note": "Frost fractures overhead—watch the ceiling."},
	{"key": "specimen", "name": "SPECIMEN CHAMBER", "tint": Color(0.12, 0.34, 0.38), "icicle_mul": 1.1, "heat_mul": 1.0, "note": "Stone dissection slabs... forty million years untouched."},
	{"key": "fissure", "name": "FLOODED FISSURE", "tint": Color(0.10, 0.24, 0.36), "icicle_mul": 1.0, "heat_mul": 1.35, "note": "Black water dripping right beneath these slabs."},
	{"key": "vault", "name": "BASALT VAULT", "tint": Color(0.24, 0.13, 0.16), "icicle_mul": 1.2, "heat_mul": 0.92, "note": "Five-sided masonry... older than the Antarctic ice sheet."},
]

const LAKE_LOGS := [
	"LAKE'S NOTE (1/4): \"The dogs bolted at 3 a.m. Not a wolf sound—more like a five-note flute coming straight out of the basalt.\"",
	"LAKE'S NOTE (2/4): \"Specimen 4 shows no circulatory failure—its tissues appear freshly thawed after forty million years.\"",
	"LAKE'S NOTE (3/4): \"Gedney found footprints leading DOWN from the camp tarp. Broad, webbed, and still warm in the slush.\"",
	"LAKE'S NOTE (4/4): \"If you read this, do NOT unseal the star-door. Flares blind the black things only for seconds.\"",
]

const SETTINGS_PATH := "user://settings.cfg"
const ARCHIVE_PATH := "user://archive.json"
const SAVE_RUN_PATH := "user://save_run.json"

# Persistent settings
var volume: float = 0.8
var muted: bool = false
var difficulty: String = "standard"

# Expedition & world layout
var seed_code: String = "81S-492"
var started: bool = false
var ended: bool = false
var chapter: int = 1
var chapter_transition_timer: float = 0.0
var run_start_msec: int = 0

var world_len: float = 144.0
var ruins_start_x: float = 64.0
var gate_x: float = 138.0
var stove_x: float = 4.6

var zones: Array = []
var hotspots: Array = []
var alcoves: Array = []
var ice_walls: Array = []
var secret_walls: Array = []
var beacons: Array = []
var crevasses: Array = []
var windbreaks: Array = []
var steam_vents: Array = []
var bulkheads: Array = []
var platforms: Array = []
var low_tunnels: Array = []

# Katabatic polar gale weather system (outdoor zones)
var gust_state: String = "calm" # "calm", "warn", "active"
var gust_timer: float = 11.0
var gust_intensity: float = 0.0
var sheltered_wind: bool = false

var radio_freqs := {"ship": 94.2, "lake": 99.8, "abyss": 104.6}
var radio_used := {"ship": false, "lake": false, "abyss": false}
var sonar_ping_timer: float = 0.0

# Solo Professor Dyer kinetic movement, multi-tier platforming, mantling & aimed tools
var player_x: float = 6.2
var player_y: float = 0.0
var player_vx: float = 0.0
var player_vy: float = 0.0
var player_dir: int = 1
var player_grounded: bool = true
var active_platform_id: String = ""
var drop_through_timer: float = 0.0
var drop_through_from_y: float = 0.0
var crouch_tap_timer: float = 0.0
var mantle_timer: float = 0.0
var mantle_dur: float = 0.28
var mantle_start_x: float = 0.0
var mantle_start_y: float = 0.0
var mantle_target_x: float = 0.0
var mantle_target_y: float = 0.0
var mantle_ledge_x: float = 0.0
var mantles_performed: int = 0
var in_low_tunnel: bool = false
var aim_active: bool = false
var aim_kind: String = ""
var aim_vx: float = 10.5
var aim_vy: float = 6.2
var aim_hold_time: float = 0.0
var coyote_timer: float = 0.0
var jump_buffer: float = 0.0
var slide_timer: float = 0.0
var land_squash: float = 0.0
var turn_skid: float = 0.0
var air_dash_used: bool = false
var sneaking: bool = false
var hidden: bool = false
var hidden_full: bool = false
var unseen_cd: float = 0.0
var stealth_evades: int = 0
var dash_timer: float = 0.0
var dash_cd: float = 0.0
var dash_dir: int = 1
var swing_timer: float = 0.0
var swing_cd: float = 0.0
var throw_timer: float = 0.0
var hurt_timer: float = 0.0
var invuln: float = 0.0
var hit_stop: float = 0.0
var shake: float = 0.0
var hit_flash: float = 0.0
var kills: int = 0
var bulkheads_sealed: int = 0
var callout_cd: float = 0.0

# Survival stats & inventory
var heat: float = 100.0
var sanity: float = 100.0
var insight: float = 0.0
var echo: float = 0.0
var battery: float = 100.0
var lamp_on: bool = true
var flares: int = 3
var flasks: int = 0
var charges: int = 0
var has_pickaxe: bool = false
var has_specimen_notes: bool = false

var murals_decoded: Dictionary = {}
var crates_looted: Dictionary = {}
var spotted_caches: Dictionary = {}
var visited_zones: Dictionary = {}
var logs_read: int = 0
var journal_notes: Array = []

var gate_code: Array = ["STAR", "EYE", "WING"]
var known_glyphs: Array = ["", "", ""]
var gate_input: Array = []
var gate_unlocked: bool = false

# Shoggoth 4-state Predator FSM & Climax
var shoggoth_x: float = 132.0
var shoggoth_state: String = "STALK" # STALK, INVESTIGATE, HUNT, WINDUP, LUNGE, STUNNED
var shoggoth_investigate_x: float = -1.0
var shoggoth_investigate_timer: float = 0.0
var shoggoth_windup: float = 0.0
var shoggoth_stun: float = 0.0
var shoggoth_flash: float = 0.0
var shoggoth_lunge_cd: float = 6.5
var shoggoth_lunging: float = 0.0
var shoggoth_patrol_dir: int = -1

var escape_active: bool = false
var escape_mode: String = ""
var gate_open_timer: float = 0.0
var gate_opened: bool = false

var piping_pulse: float = 0.0
var piping_origin_x: float = 120.0

# Menu / Pause state
var dialogue_open: bool = false
var radio_open: bool = false
var journal_open: bool = false
var mural_rubbing_open: bool = false
var star_lock_open: bool = false


func _ready() -> void:
	load_settings()
	seed_code = random_seed_code()
	build_expedition(seed_code, difficulty)


func get_difficulty() -> Dictionary:
	return DIFFICULTIES.get(difficulty, DIFFICULTIES["standard"])


func is_menu_paused() -> bool:
	return dialogue_open or radio_open or journal_open or mural_rubbing_open or star_lock_open or chapter_transition_timer > 0.0


static func normalize_seed(raw: String) -> String:
	var out := ""
	var up := raw.to_upper()
	for i in range(up.length()):
		var ch := up.substr(i, 1)
		var code := ch.unicode_at(0)
		if (code >= 65 and code <= 90) or (code >= 48 and code <= 57) or ch == "-":
			out += ch
			if out.length() >= 12:
				break
	if out.length() < 2:
		return random_seed_code()
	return out


static func random_seed_code() -> String:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return "%dS-%d" % [78 + r.randi_range(0, 10), 100 + r.randi_range(0, 899)]


static func hash_seed(s: String) -> int:
	var h: int = 2166136261
	for i in range(s.length()):
		h = ((h ^ s.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return h


func make_rng(s: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash_seed(s)
	return rng


func add_journal_note(note_id: String, kind: String, title: String, tag: String, body: String) -> void:
	for n in journal_notes:
		if n["id"] == note_id:
			return
	journal_notes.push_front({
		"id": note_id,
		"kind": kind,
		"title": title,
		"tag": tag,
		"text": body,
	})


func get_current_zone() -> Dictionary:
	for z in zones:
		if player_x >= z["x0"] and player_x < z["x1"]:
			return z
	return zones[0] if zones.size() > 0 else {}


func get_nearest_hotspot(max_dist: float = 2.8) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for h in hotspots:
		var kind: String = h.get("kind", "")
		if kind in ["flask", "charge", "upper_flare", "upper_charge", "elder_tablet"] and crates_looted.has(h["id"]):
			continue
		if kind == "beacon":
			var b_idx: int = h["beacon_idx"]
			if b_idx >= 0 and b_idx < beacons.size() and beacons[b_idx]["lit"]:
				continue
		if kind == "bulkhead_lever":
			var bh_idx: int = int(h.get("bulkhead_idx", -1))
			if bh_idx >= 0 and bh_idx < bulkheads.size():
				var bh: Dictionary = bulkheads[bh_idx]
				if bool(bh["closed"]) or bool(bh["broken"]):
					continue
		var hy: float = float(h.get("y", 0.0))
		if absf(player_y - hy) > 1.35:
			continue
		var dx: float = player_x - float(h["x"])
		var dy: float = (player_y - hy) * 0.85
		var d: float = sqrt(dx * dx + dy * dy)
		if d < best_d:
			best_d = d
			best = h
	return best


func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func build_expedition(raw_seed: String, diff_key: String = "") -> void:
	if diff_key != "" and DIFFICULTIES.has(diff_key):
		difficulty = diff_key
		save_settings()
	seed_code = normalize_seed(raw_seed)
	var diff := get_difficulty()
	var rng := make_rng(seed_code)

	radio_freqs = {
		"ship": snappedf(90.2 + rng.randf() * 4.6, 0.2),
		"lake": snappedf(96.4 + rng.randf() * 4.6, 0.2),
		"abyss": snappedf(102.4 + rng.randf() * 4.8, 0.2),
	}
	radio_used = {"ship": false, "lake": false, "abyss": false}
	sonar_ping_timer = 0.0

	var middle := ["ridge", "wreck", "specimen", "mural", "mural", "anomaly", "mural"]
	_shuffle_array(middle, rng)
	var w_idx := middle.find("wreck")
	if w_idx > 2:
		var tmp = middle[1]
		middle[1] = middle[w_idx]
		middle[w_idx] = tmp

	var outdoor := []
	var indoor := []
	for t in middle:
		if t in ["ridge", "wreck", "specimen"]:
			outdoor.append(t)
		else:
			indoor.append(t)
	var zone_types := ["camp"]
	zone_types.append_array(outdoor)
	zone_types.append_array(indoor)
	zone_types.append("gate")

	zones.clear()
	hotspots.clear()
	alcoves.clear()
	ice_walls.clear()
	secret_walls.clear()
	beacons.clear()
	crevasses.clear()
	windbreaks.clear()
	steam_vents.clear()
	bulkheads.clear()
	platforms.clear()
	low_tunnels.clear()
	ruins_start_x = -1.0

	var lore_deck := MURAL_POOL.duplicate()
	_shuffle_array(lore_deck, rng)
	var glyph_deck := SEAL_GLYPHS.duplicate()
	_shuffle_array(glyph_deck, rng)
	gate_code = glyph_deck.slice(0, 3)

	var arch_deck := HALL_ARCHETYPES.duplicate()
	_shuffle_array(arch_deck, rng)

	var x := 0.0
	var mural_count := 0
	var indoor_idx := 0
	var outdoor_idx := 0
	for idx in range(zone_types.size()):
		var ztype: String = zone_types[idx]
		var is_indoor := ztype in ["mural", "anomaly", "gate"]
		if is_indoor and ruins_start_x < 0.0:
			ruins_start_x = x
		var z := {
			"index": idx,
			"type": ztype,
			"x0": x,
			"x1": x + ZONE_LEN,
			"indoor": is_indoor,
			"label": ztype.to_upper(),
			"archetype": {},
		}
		var cx := x + ZONE_LEN * 0.5

		if not is_indoor and ztype != "camp":
			# Glacial windbreak cairn for sheltering during katabatic polar whiteout gusts
			windbreaks.append({"x": x + 2.6})
			if outdoor_idx < 2:
				# Cracked ice bridge spanning a dark glacial crevasse (cross with Sneak [SHIFT] or Dash [SPACE])
				crevasses.append({
					"x": x + 12.6,
					"w": 2.0,
					"stress": 0.0,
					"cracked": false,
				})
			outdoor_idx += 1

		if is_indoor and ztype != "gate":
			alcoves.append({"x": x + 3.2, "w": 2.8})
			if indoor_idx == 0:
				hotspots.append({"id": "pickup_charge", "kind": "charge", "label": "Blasting Charge", "x": x + 13.0, "y": 0.0})
				# Multi-tier Bypass 1 (Ruins): crumbling five-sided stair + elevated basalt catwalk over steam vent & Shoggoth
				platforms.append({"id": "plat_ruins_stair_0", "x0": x + 1.4, "x1": x + 3.8, "y": 1.22, "kind": "stair_step", "one_way": true})
				platforms.append({"id": "plat_ruins_catwalk_0", "x0": x + 3.5, "x1": x + 12.2, "y": 2.38, "kind": "basalt_catwalk", "one_way": true})
				hotspots.append({
					"id": "upper_ruins_charge",
					"kind": "upper_charge",
					"label": "Upper Gallery Blasting Kit",
					"x": x + 9.6,
					"y": 2.38,
				})
			elif indoor_idx == 1:
				hotspots.append({"id": "pickup_flask", "kind": "flask", "label": "Kerosene Flask", "x": x + 6.0, "y": 0.0})
				# Multi-tier Bypass 2 (Ruins): Ice-Pick mantle basalt overpass stopping before the glacial ice wall
				platforms.append({"id": "plat_ruins_catwalk_1", "x0": x + 2.6, "x1": x + 9.6, "y": 2.25, "kind": "basalt_catwalk", "one_way": true})
			elif indoor_idx == 2:
				# Multi-tier Bypass 3 (Ruins Elder Thing hall): sunken crawl/slide arch tunnel + upper five-sided gallery catwalk
				low_tunnels.append({
					"id": "tunnel_ruins_0",
					"x0": x + 4.2,
					"x1": x + 7.1,
					"clearance": 1.15,
					"top_y": 2.32,
					"kind": "basalt_arch",
				})
				platforms.append({"id": "plat_ruins_stair_2", "x0": x + 1.4, "x1": x + 3.9, "y": 1.22, "kind": "stair_step", "one_way": true})
				platforms.append({"id": "plat_ruins_catwalk_2", "x0": x + 3.8, "x1": x + 12.2, "y": 2.32, "kind": "basalt_catwalk", "one_way": true})
				hotspots.append({
					"id": "tablet_ruins_upper",
					"kind": "elder_tablet",
					"label": "Star-Etched Basalt Tablet",
					"title": "CHRONICLE OF THE UPPER VAULTS",
					"text": "Incised star-diagrams record how the Old Ones built elevated five-sided galleries above the shoggoth hauling-pits—and carved low maintenance culverts beneath their sentry arches.",
					"x": x + 9.8,
					"y": 2.32,
				})
			# Rhythmic geothermal steam fissure (warms when dormant; sears player or stuns Shoggoth when erupting)
			if indoor_idx < 3:
				steam_vents.append({
					"x": x + 10.8,
					"phase": float(indoor_idx) * 2.1 + rng.randf() * 0.8,
					"cycle": 6.6,
					"telegraph": false,
					"erupting": false,
					"shog_seared_cd": 0.0,
				})
			# Ancient five-sided basalt portcullis bulkhead + counterweight lever
			if indoor_idx == 0 or indoor_idx == 2:
				var bh_idx := bulkheads.size()
				var bh_x := x + 14.6
				var lv_x := x + 13.7
				bulkheads.append({
					"id": "bulkhead_%d" % bh_idx,
					"x": bh_x,
					"lever_x": lv_x,
					"closed": false,
					"timer": 0.0,
					"hp": 3.0,
					"broken": false,
					"drop_y": 0.0,
				})
				hotspots.append({
					"id": "lever_%d" % bh_idx,
					"kind": "bulkhead_lever",
					"bulkhead_idx": bh_idx,
					"label": "Drop Basalt Bulkhead",
					"x": lv_x,
					"y": 0.0,
				})
			indoor_idx += 1

		match ztype:
			"camp":
				z["label"] = "LAKE'S CAMP"
				stove_x = x + 4.6
				hotspots.append({"id": "stove", "kind": "stove", "label": "Camp Stove & Tent", "x": stove_x, "y": 0.0})
				hotspots.append({"id": "crate_camp", "kind": "crate", "label": "Supply Crate", "x": x + 11.2, "y": 0.0})
			"ridge":
				z["label"] = "GLACIAL RIDGE"
				hotspots.append({"id": "crate_ridge", "kind": "crate", "label": "Frozen Cache", "x": cx + (rng.randf() - 0.5) * 2.4, "y": 0.0})
				# Outdoor Glacial Ice Shelf bypass arching across the crevasse
				platforms.append({"id": "plat_glacier_step", "x0": x + 3.8, "x1": x + 6.2, "y": 1.22, "kind": "ice_shelf", "one_way": true})
				platforms.append({"id": "plat_glacier_shelf", "x0": x + 5.8, "x1": x + 13.8, "y": 2.30, "kind": "ice_shelf", "one_way": true})
				hotspots.append({
					"id": "upper_glacier_flares",
					"kind": "upper_flare",
					"label": "High Ridge Flare Tin",
					"x": x + 10.4,
					"y": 2.30,
				})
			"wreck":
				z["label"] = "WRECKED SLED"
				hotspots.append({"id": "sled", "kind": "sled", "label": "Wrecked Sled (Ice Pick)", "x": cx, "y": 0.0})
			"specimen":
				z["label"] = "SPECIMEN TARP"
				hotspots.append({"id": "specimen", "kind": "specimen", "label": "Elder Thing Specimen", "x": cx, "y": 0.0})
				# Ice-Pick Mantle Glacial Ledge (y=2.20 requires Ice-Pick Ledge Mantle from ground)
				platforms.append({"id": "plat_specimen_ledge", "x0": x + 4.4, "x1": x + 11.6, "y": 2.20, "kind": "ice_shelf", "one_way": true})
				hotspots.append({
					"id": "upper_specimen_flares",
					"kind": "upper_flare",
					"label": "Surveyor Ice-Shelf Flares",
					"x": x + 9.4,
					"y": 2.20,
				})
			"anomaly":
				z["label"] = "MAGNETIC ANOMALY"
				hotspots.append({"id": "crate_anom", "kind": "crate", "label": "Dropped Pack", "x": cx, "y": 0.0})
			"mural":
				mural_count += 1
				var arch: Dictionary = arch_deck[(mural_count - 1) % arch_deck.size()]
				z["archetype"] = arch
				z["label"] = "%s · %d" % [arch["name"], mural_count]
				var lore: Dictionary = lore_deck[(mural_count - 1) % lore_deck.size()]
				var glyph: String = gate_code[(mural_count - 1) % 3]
				hotspots.append({
					"id": "mural_%d" % mural_count,
					"kind": "mural",
					"mural_idx": (mural_count - 1) % 3,
					"glyph": glyph,
					"label": "Mural %d: %s" % [mural_count, lore["title"]],
					"lore": lore,
					"x": cx,
					"y": 0.0,
				})
			"gate":
				z["label"] = "OBSIDIAN GATE"
				gate_x = x + 11.2
				hotspots.append({"id": "gate", "kind": "gate", "label": "Five-Pointed Gate", "x": gate_x, "y": 0.0})

		zones.append(z)
		x += ZONE_LEN

	world_len = x
	if ruins_start_x < 0.0:
		ruins_start_x = ZONE_LEN * 4.0

	ice_walls.append({"x": ruins_start_x + ZONE_LEN * 1.72, "hp": 4.0, "max_hp": 4.0, "hit_timer": 0.0})
	secret_walls.append({"x": ruins_start_x + ZONE_LEN * 0.86, "cracked": true, "looted": false})

	ended = false
	chapter = 1
	chapter_transition_timer = 0.0
	player_x = 6.2
	player_y = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_dir = 1
	player_grounded = true
	active_platform_id = ""
	drop_through_timer = 0.0
	drop_through_from_y = 0.0
	crouch_tap_timer = 0.0
	mantle_timer = 0.0
	mantles_performed = 0
	in_low_tunnel = false
	aim_active = false
	aim_kind = ""
	aim_vx = 10.5
	aim_vy = 6.2
	aim_hold_time = 0.0
	coyote_timer = 0.0
	jump_buffer = 0.0
	slide_timer = 0.0
	land_squash = 0.0
	turn_skid = 0.0
	air_dash_used = false
	callout_cd = 0.0
	sneaking = false
	hidden = false
	hidden_full = false
	unseen_cd = 0.0
	stealth_evades = 0
	dash_timer = 0.0
	dash_cd = 0.0
	swing_timer = 0.0
	swing_cd = 0.0
	throw_timer = 0.0
	hurt_timer = 0.0
	invuln = 0.0
	hit_stop = 0.0
	shake = 0.0
	hit_flash = 0.0
	kills = 0
	bulkheads_sealed = 0

	gust_state = "calm"
	gust_timer = 11.0
	gust_intensity = 0.0
	sheltered_wind = false

	heat = 100.0
	sanity = 100.0
	insight = 0.0
	echo = 0.0
	battery = 100.0
	lamp_on = true
	flares = int(diff["start_flares"])
	flasks = 0
	charges = 0
	has_pickaxe = false
	has_specimen_notes = false

	murals_decoded.clear()
	crates_looted.clear()
	spotted_caches.clear()
	visited_zones.clear()
	logs_read = 0
	journal_notes.clear()
	known_glyphs = ["", "", ""]
	gate_input.clear()
	gate_unlocked = false

	shoggoth_x = gate_x - 6.5
	shoggoth_state = "STALK"
	shoggoth_investigate_x = -1.0
	shoggoth_investigate_timer = 0.0
	shoggoth_windup = 0.0
	shoggoth_stun = 0.0
	shoggoth_flash = 0.0
	shoggoth_lunge_cd = 6.0
	shoggoth_lunging = 0.0
	shoggoth_patrol_dir = -1
	escape_active = false
	escape_mode = ""
	gate_open_timer = 0.0
	gate_opened = false
	piping_pulse = 0.0
	dialogue_open = false
	radio_open = false
	journal_open = false
	mural_rubbing_open = false
	star_lock_open = false
	run_start_msec = Time.get_ticks_msec()

	state_changed.emit()


func enter_subterranean_sea() -> void:
	chapter = 2
	escape_active = false
	escape_mode = ""
	gate_opened = false
	mural_rubbing_open = false
	star_lock_open = false
	aim_active = false
	aim_kind = ""
	chapter_transition_timer = 2.6

	zones = [
		{"index": 0, "type": "sea", "x0": 0.0, "x1": ZONE_LEN, "indoor": true, "label": "SUBTERRANEAN SHORE", "archetype": {}},
		{"index": 1, "type": "sea", "x0": ZONE_LEN, "x1": ZONE_LEN * 2.0, "indoor": true, "label": "PHOSPHORESCENT CAUSEWAY", "archetype": {}},
		{"index": 2, "type": "sea", "x0": ZONE_LEN * 2.0, "x1": ZONE_LEN * 3.0, "indoor": true, "label": "DROWNED ARCHWAY", "archetype": {}},
		{"index": 3, "type": "sea", "x0": ZONE_LEN * 3.0, "x1": ZONE_LEN * 4.0, "indoor": true, "label": "ABYSSAL PIER", "archetype": {}},
	]
	world_len = ZONE_LEN * 4.0
	ruins_start_x = 0.0
	gate_x = world_len - 2.4

	alcoves = [
		{"x": ZONE_LEN + 3.6, "w": 2.8},
		{"x": ZONE_LEN * 2.0 + 11.0, "w": 2.8},
	]
	ice_walls.clear()
	secret_walls.clear()
	crevasses.clear()
	windbreaks.clear()
	steam_vents = [
		{"x": ZONE_LEN + 7.6, "phase": 0.4, "cycle": 6.2, "telegraph": false, "erupting": false, "shog_seared_cd": 0.0},
		{"x": ZONE_LEN * 3.0 + 3.8, "phase": 3.2, "cycle": 6.2, "telegraph": false, "erupting": false, "shog_seared_cd": 0.0},
	]
	bulkheads = [
		{"id": "bulkhead_sea_0", "x": ZONE_LEN * 2.0 + 14.2, "lever_x": ZONE_LEN * 2.0 + 13.3, "closed": false, "timer": 0.0, "hp": 3.0, "broken": false, "drop_y": 0.0},
	]
	beacons = [
		{"x": ZONE_LEN + 11.6, "lit": false},
		{"x": ZONE_LEN * 2.0 + 6.6, "lit": false},
		{"x": ZONE_LEN * 3.0 + 12.0, "lit": false},
	]
	# Chapter II Multi-tier Walkable Platforms & Low Slide Arch (3 High/Low tactical bypass routes)
	platforms = [
		{"id": "plat_sea_stair_0", "x0": ZONE_LEN + 1.2, "x1": ZONE_LEN + 3.8, "y": 1.22, "kind": "stair_step", "one_way": true},
		{"id": "plat_sea_catwalk_0", "x0": ZONE_LEN + 3.5, "x1": ZONE_LEN + 10.4, "y": 2.35, "kind": "sea_catwalk", "one_way": true},
		{"id": "plat_sea_viaduct_1", "x0": ZONE_LEN * 2.0 + 3.6, "x1": ZONE_LEN * 2.0 + 11.8, "y": 2.30, "kind": "sea_catwalk", "one_way": true},
		{"id": "plat_sea_sentinel_2", "x0": ZONE_LEN * 3.0 + 2.6, "x1": ZONE_LEN * 3.0 + 10.2, "y": 2.25, "kind": "sea_catwalk", "one_way": true},
	]
	low_tunnels = [
		{"id": "tunnel_sea_0", "x0": ZONE_LEN * 2.0 + 7.8, "x1": ZONE_LEN * 2.0 + 10.4, "clearance": 1.15, "top_y": 2.30, "kind": "sea_arch"},
	]
	hotspots = [
		{"id": "crate_sea", "kind": "crate", "label": "Miskatonic Drop Kit", "x": 9.2, "y": 0.0},
		{"id": "pickup_sea_flask", "kind": "flask", "label": "Kerosene Flask", "x": ZONE_LEN * 2.0 + 2.6, "y": 0.0},
		{"id": "lever_sea_0", "kind": "bulkhead_lever", "bulkhead_idx": 0, "label": "Drop Abyssal Bulkhead", "x": ZONE_LEN * 2.0 + 13.3, "y": 0.0},
		{"id": "upper_sea_cache", "kind": "upper_charge", "label": "Elevated Causeway Cache", "x": ZONE_LEN + 7.2, "y": 2.35},
		{
			"id": "tablet_sea_upper",
			"kind": "elder_tablet",
			"label": "Abyssal Star-Chart Tablet",
			"title": "CHARTS OF THE SUNLESS TIDE",
			"text": "Phosphorescent inlays map currents flowing beneath the continental ice cap toward an older abyssal trench where the first beacons were kindled.",
			"x": ZONE_LEN * 2.0 + 8.8,
			"y": 2.30,
		},
		{"id": "upper_sea_flares", "kind": "upper_flare", "label": "Sentinel Flare Bundle", "x": ZONE_LEN * 3.0 + 6.4, "y": 2.25},
	]
	for i in range(beacons.size()):
		hotspots.append({
			"id": "beacon_%d" % i,
			"kind": "beacon",
			"beacon_idx": i,
			"label": "Light Elder Beacon %d" % (i + 1),
			"x": beacons[i]["x"],
			"y": 0.0,
		})

	player_x = 4.0
	player_y = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_dir = 1
	player_grounded = true
	active_platform_id = ""
	drop_through_timer = 0.0
	drop_through_from_y = 0.0
	mantle_timer = 0.0
	in_low_tunnel = false
	slide_timer = 0.0
	air_dash_used = false
	gust_state = "calm"
	gust_intensity = 0.0
	shoggoth_x = world_len - 6.0
	shoggoth_state = "STALK"
	shoggoth_investigate_x = -1.0
	shoggoth_investigate_timer = 0.0
	shoggoth_windup = 0.0
	shoggoth_stun = 3.2
	shoggoth_lunge_cd = 6.5
	shoggoth_lunging = 0.0
	echo = minf(echo, 35.0)
	heat = maxf(heat, 72.0)
	sanity = maxf(sanity, 58.0)
	battery = maxf(battery, 50.0)
	flares = maxi(flares, 2)
	has_pickaxe = true

	add_journal_note(
		"chapter_2_sea",
		"mural",
		"CHAPTER II · THE SUBTERRANEAN SEA",
		"Act II",
		"Beyond the Five-Pointed Gate lies a vast subterranean ocean warmed by volcanic vents. Three unlit Elder Beacons line the pier—igniting all three may drive the Shoggoth back into the abyss."
	)
	chapter_entered.emit(2)
	state_changed.emit()


func emit_echo(wx: float, amount: float, radius: float = 5.5) -> void:
	echo = minf(100.0, echo + amount)
	echo_emitted.emit(wx, radius)
	if amount >= 6.0 and (chapter == 2 or player_x > ruins_start_x - 10.0):
		shoggoth_investigate_x = wx
		shoggoth_investigate_timer = 7.5
		if shoggoth_state == "STALK":
			shoggoth_state = "INVESTIGATE"
	if echo >= 78.0 and (chapter == 2 or player_x > ruins_start_x - 6.0):
		shoggoth_flash = 2.0
		AudioEngine.play_tekeli_li("swarm" if echo >= 90.0 else "mimic", 1.0, shoggoth_x - player_x)
	state_changed.emit()


func take_damage(h_loss: float, s_loss: float, msg: String) -> void:
	if invuln > 0.0 or ended or chapter_transition_timer > 0.0:
		return
	var dmg_mul: float = get_difficulty()["damage_mul"]
	invuln = 0.95
	hurt_timer = 0.38
	shake = maxf(shake, 0.75)
	hit_flash = 0.55
	heat = maxf(0.0, heat - h_loss * dmg_mul)
	sanity = maxf(0.0, sanity - s_loss * dmg_mul)
	AudioEngine.play_sfx("damage")
	float_text_requested.emit(player_x, player_y + 2.2, msg, Color(0.95, 0.41, 0.33))
	state_changed.emit()
	if heat <= 0.0:
		trigger_ending("cold", "FROZEN IN SILENCE", "The polar gale drains the last warmth from your limbs before you can reach the stove.")
	elif sanity <= 0.0:
		trigger_ending("madness", "THE FINAL WHISPER", "The piping consumes your mind. You lower your headlamp and walk calmly toward the crimson eyes.")


func start_climax(mode: String) -> void:
	escape_active = true
	escape_mode = mode
	shoggoth_stun = 0.0
	shoggoth_flash = 4.0
	shake = 0.95
	echo = 100.0
	AudioEngine.play_tekeli_li("swarm", 1.15, shoggoth_x - player_x)
	if mode == "seal":
		ice_walls.clear()
		shoggoth_x = minf(world_len - 2.5, gate_x + 1.5)
		player_dir = -1
		field_thought.emit("The hall is collapsing—run back to camp!", 3.2)
		toast_requested.emit("THE HALL IS COLLAPSING — FLEE BACK TO LAKE'S CAMP!", 4.0)
	else:
		gate_open_timer = 11.0
		gate_opened = false
		shoggoth_x = maxf(ruins_start_x + 2.5, gate_x - 14.0)
		field_thought.emit("Hold the threshold until the five-pointed seal turns!", 3.2)
		toast_requested.emit("FIVE-POINTED GATE UNSEALING — SURVIVE UNTIL IT OPENS!", 4.0)
	state_changed.emit()


func trigger_ending(kind: String, title: String, body: String) -> void:
	if ended:
		return
	ended = true
	escape_active = false
	aim_active = false
	chapter_transition_timer = 0.0
	dialogue_open = false
	radio_open = false
	journal_open = false
	mural_rubbing_open = false
	star_lock_open = false
	clear_saved_run()
	record_ending(kind)
	ending_triggered.emit(kind, title, body)
	state_changed.emit()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		volume = clampf(float(cfg.get_value("audio", "volume", 0.8)), 0.0, 1.0)
		muted = bool(cfg.get_value("audio", "muted", false))
		var d := String(cfg.get_value("game", "difficulty", "standard"))
		if DIFFICULTIES.has(d):
			difficulty = d


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.save(SETTINGS_PATH)


func has_saved_run() -> bool:
	return FileAccess.file_exists(SAVE_RUN_PATH)


func clear_saved_run() -> void:
	if FileAccess.file_exists(SAVE_RUN_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_RUN_PATH))


func get_saved_run_summary() -> Dictionary:
	if not FileAccess.file_exists(SAVE_RUN_PATH):
		return {}
	var txt := FileAccess.get_file_as_string(SAVE_RUN_PATH)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = parsed
	var lit_b := 0
	for bl in d.get("beacons_lit", []):
		if bool(bl):
			lit_b += 1
	return {
		"seed_code": String(d.get("seed_code", "")),
		"difficulty": String(d.get("difficulty", "standard")),
		"chapter": int(d.get("chapter", 1)),
		"checkpoint": String(d.get("checkpoint", "Camp Log")),
		"murals": (d.get("murals_decoded", {}) as Dictionary).size(),
		"beacons": lit_b,
	}


func save_run(checkpoint_label: String = "Expedition Log") -> bool:
	if ended or not started:
		return false
	var beacons_lit := []
	for b in beacons:
		beacons_lit.append(bool(b["lit"]))
	var secret_cracked := []
	for sw in secret_walls:
		secret_cracked.append(bool(sw["cracked"]))
	var crev_cracked := []
	for cr in crevasses:
		crev_cracked.append(bool(cr["cracked"]))
	var bh_broken := []
	for bh in bulkheads:
		bh_broken.append(bool(bh["broken"]))
	var visited_keys := []
	for k in visited_zones.keys():
		visited_keys.append(int(k))

	var snap := {
		"version": VERSION,
		"checkpoint": checkpoint_label,
		"seed_code": seed_code,
		"difficulty": difficulty,
		"chapter": chapter,
		"player_x": player_x,
		"player_y": player_y,
		"player_dir": player_dir,
		"heat": heat,
		"sanity": sanity,
		"insight": insight,
		"echo": echo,
		"battery": battery,
		"lamp_on": lamp_on,
		"flares": flares,
		"flasks": flasks,
		"charges": charges,
		"has_pickaxe": has_pickaxe,
		"has_specimen_notes": has_specimen_notes,
		"murals_decoded": murals_decoded,
		"crates_looted": crates_looted,
		"spotted_caches": spotted_caches,
		"visited_zones": visited_keys,
		"logs_read": logs_read,
		"journal_notes": journal_notes,
		"known_glyphs": known_glyphs,
		"gate_unlocked": gate_unlocked,
		"radio_used": radio_used,
		"kills": kills,
		"bulkheads_sealed": bulkheads_sealed,
		"mantles_performed": mantles_performed,
		"shoggoth_x": shoggoth_x,
		"ice_wall_count": ice_walls.size(),
		"beacons_lit": beacons_lit,
		"secret_cracked": secret_cracked,
		"crev_cracked": crev_cracked,
		"bh_broken": bh_broken,
		"elapsed_msec": maxi(0, Time.get_ticks_msec() - run_start_msec),
	}
	var f := FileAccess.open(SAVE_RUN_PATH, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(snap))
	f.close()
	return true


func load_saved_run() -> bool:
	if not FileAccess.file_exists(SAVE_RUN_PATH):
		return false
	var txt := FileAccess.get_file_as_string(SAVE_RUN_PATH)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	var sc := String(d.get("seed_code", ""))
	var diff_k := String(d.get("difficulty", "standard"))
	if sc == "":
		return false

	build_expedition(sc, diff_k)
	if int(d.get("chapter", 1)) == 2:
		enter_subterranean_sea()
		chapter_transition_timer = 0.0

	player_x = clampf(float(d.get("player_x", player_x)), 1.5, world_len - 1.5)
	player_dir = int(d.get("player_dir", 1))
	player_y = maxf(0.0, float(d.get("player_y", 0.0)))
	player_vx = 0.0
	player_vy = 0.0
	player_grounded = true
	mantle_timer = 0.0
	drop_through_timer = 0.0
	aim_active = false
	slide_timer = 0.0
	air_dash_used = false
	heat = clampf(float(d.get("heat", 100.0)), 1.0, 100.0)
	sanity = clampf(float(d.get("sanity", 100.0)), 1.0, 100.0)
	insight = clampf(float(d.get("insight", 0.0)), 0.0, 100.0)
	echo = clampf(float(d.get("echo", 0.0)), 0.0, 100.0)
	battery = clampf(float(d.get("battery", 100.0)), 0.0, 100.0)
	lamp_on = bool(d.get("lamp_on", true)) and battery > 0.0
	flares = clampi(int(d.get("flares", 3)), 0, 5)
	flasks = maxi(0, int(d.get("flasks", 0)))
	charges = maxi(0, int(d.get("charges", 0)))
	has_pickaxe = bool(d.get("has_pickaxe", false))
	has_specimen_notes = bool(d.get("has_specimen_notes", false))

	murals_decoded = (d.get("murals_decoded", {}) as Dictionary).duplicate()
	crates_looted = (d.get("crates_looted", {}) as Dictionary).duplicate()
	spotted_caches = (d.get("spotted_caches", {}) as Dictionary).duplicate()
	visited_zones.clear()
	for vk in d.get("visited_zones", []):
		visited_zones[int(vk)] = true
	logs_read = int(d.get("logs_read", 0))
	journal_notes = (d.get("journal_notes", []) as Array).duplicate(true)
	var kg: Array = d.get("known_glyphs", ["", "", ""])
	if kg.size() >= 3:
		known_glyphs = [String(kg[0]), String(kg[1]), String(kg[2])]
	gate_unlocked = bool(d.get("gate_unlocked", false))
	var ru: Dictionary = d.get("radio_used", {})
	for rk in radio_used.keys():
		radio_used[rk] = bool(ru.get(rk, false))
	kills = int(d.get("kills", 0))
	bulkheads_sealed = int(d.get("bulkheads_sealed", 0))
	mantles_performed = int(d.get("mantles_performed", 0))
	shoggoth_x = clampf(float(d.get("shoggoth_x", shoggoth_x)), 2.5, world_len - 2.5)
	shoggoth_state = "STALK"
	shoggoth_windup = 0.0
	shoggoth_lunging = 0.0

	var iw_target := int(d.get("ice_wall_count", ice_walls.size()))
	while ice_walls.size() > iw_target:
		ice_walls.pop_back()
	var bl_arr: Array = d.get("beacons_lit", [])
	for i in range(mini(beacons.size(), bl_arr.size())):
		beacons[i]["lit"] = bool(bl_arr[i])
	var sw_arr: Array = d.get("secret_cracked", [])
	for i in range(mini(secret_walls.size(), sw_arr.size())):
		secret_walls[i]["cracked"] = bool(sw_arr[i])
	var cr_arr: Array = d.get("crev_cracked", [])
	for i in range(mini(crevasses.size(), cr_arr.size())):
		crevasses[i]["cracked"] = bool(cr_arr[i])
	var bh_arr: Array = d.get("bh_broken", [])
	for i in range(mini(bulkheads.size(), bh_arr.size())):
		bulkheads[i]["broken"] = bool(bh_arr[i])

	run_start_msec = Time.get_ticks_msec() - int(d.get("elapsed_msec", 0))
	started = true
	ended = false
	dialogue_open = false
	radio_open = false
	journal_open = false
	mural_rubbing_open = false
	star_lock_open = false
	state_changed.emit()
	return true


func load_archive() -> Dictionary:
	var fallback := {"endings": [], "cleared": 0, "kills": 0, "best_sec": -1}
	if not FileAccess.file_exists(ARCHIVE_PATH):
		return fallback
	var txt := FileAccess.get_file_as_string(ARCHIVE_PATH)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		return {
			"endings": parsed.get("endings", []),
			"cleared": int(parsed.get("cleared", 0)),
			"kills": int(parsed.get("kills", 0)),
			"best_sec": int(parsed.get("best_sec", -1)),
		}
	return fallback


func record_ending(kind: String) -> void:
	var arch := load_archive()
	var endings: Array = arch["endings"]
	if not endings.has(kind):
		endings.append(kind)
	arch["kills"] = int(arch["kills"]) + kills
	if kind in ["escape", "sea_true", "insight"]:
		arch["cleared"] = int(arch["cleared"]) + 1
		var elapsed := maxi(1, int((Time.get_ticks_msec() - run_start_msec) / 1000))
		if int(arch["best_sec"]) < 0 or elapsed < int(arch["best_sec"]):
			arch["best_sec"] = elapsed
	var f := FileAccess.open(ARCHIVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(arch))
		f.close()
