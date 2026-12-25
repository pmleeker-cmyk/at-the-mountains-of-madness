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

const VERSION := "4.0.0"
const ZONE_LEN := 16.0
const ENDINGS_TOTAL := MythosData.ENDINGS_TOTAL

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
	{"title": "THE BOX OF THE TRAPEZOHEDRON", "text": "Elder scientists sealing a multi-faceted dark crystal from Yuggoth inside a crinkly iron box—warning that total darkness releases a Three-Lobed Eye."},
	{"title": "TREATY WITH THE FUNGI OF YUGGOTH", "text": "Winged crustacean Mi-Go descending onto northern peaks while the Old Ones fortified the southern polar continent."},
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

# Persistent settings & meta-progression
var volume: float = 0.8
var muted: bool = false
var difficulty: String = "standard"
var equipped_curio: String = "none"
var dossier: String = "1931-ARKHAM"

# Expedition & world layout
var seed_code: String = "81S-492"
var started: bool = false
var ended: bool = false
var chapter: int = 1
var act_branch: String = "antarctica" # "antarctica", "sea", "u29_trench", "leng_plateau", "miskatonic", "knyan_strata"
var endless_stratum: int = 1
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

# v4.0.0 Mythos & Miskatonic environmental structures
var aerolites: Array = []
var trapezohedrons: Array = []
var eryx_walls: Array = []
var fungal_patches: Array = []
var witch_portals: Array = []
var suction_drafts: Array = []
var active_log_deck: String = "lake"
var seeded_logs: Array = []
var puzzle_locks: Dictionary = {}

# Katabatic polar gale weather system (outdoor zones)
var gust_state: String = "calm" # "calm", "warn", "active"
var gust_timer: float = 11.0
var gust_intensity: float = 0.0
var sheltered_wind: bool = false

# REC-4 Shortwave Radio (3 core bands + 7 Mythos Ghost Frequencies)
var radio_freqs := {
	"armitage": 88.8,
	"wilmarth": 91.8,
	"ship": 93.6,
	"devils_reef": 95.4,
	"lake": 98.4,
	"vigilant": 101.2,
	"abyss": 104.0,
	"u29": 106.0,
	"aurora": 107.0,
	"yith_1935": 107.8,
}
var radio_used := {}
var sonar_ping_timer: float = 0.0
var sonar_bonus_sec: float = 0.0
var ibn_ghazi_craft_unlocked: bool = false
var upper_caches_marked: bool = false
var folds_revealed: bool = false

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
var portal_warp_cd: float = 0.0

# Survival stats, 1931 Miskatonic Tools & Relics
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

# v4.0.0 1931 Miskatonic Tools & Relics
var has_camera: bool = false
var camera_plates: int = 0
var exposed_plates: int = 0
var developed_plates: int = 0
var photographed_ids: Dictionary = {}
var camera_flash_timer: float = 0.0

var has_uv_lens: bool = false
var uv_mode: bool = false
var uv_continuous_time: float = 0.0

var ibn_flares: int = 0
var active_flare_kind: String = "crimson" # "crimson", "ibn_ghazi"

var ammonia_ampoules: int = 0
var thermal_cloak_timer: float = 0.0

var thumper_spikes: int = 0
var thumper_scan_timer: float = 0.0

var has_crookes_tube: bool = false
var active_gadget: String = "ammonia" # "ammonia", "thumper", "crookes"

var has_brain_cylinder: bool = false
var brain_cylinder_active: bool = true
var assay_buff: String = "" # "", "tokl_shield", "abyssal_gold", "elder_soapstone"

# Orthogonal threat & psychosis runtime state
var haunter_manifest: float = 0.0
var elder_pacified: bool = false
var penguin_harmed: bool = false
var star_spawn_x: float = -1.0
var star_spawn_pulse_timer: float = 11.0
var star_spawn_pulsing: float = 0.0
var pole_star_somnolence: float = 0.0
var colour_shader_strength: float = 0.0
var colour_world_x: float = -999.0
var colour_world_y: float = 1.2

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
var gate_route: String = "sea" # "sea", "u29_trench", "leng_plateau"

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
var mythos_puzzle_open: bool = false


func _ready() -> void:
	load_settings()
	seed_code = random_seed_code()
	build_expedition(seed_code, difficulty)


func get_difficulty() -> Dictionary:
	return DIFFICULTIES.get(difficulty, DIFFICULTIES["standard"])


func is_menu_paused() -> bool:
	return dialogue_open or radio_open or journal_open or mural_rubbing_open or star_lock_open or mythos_puzzle_open or chapter_transition_timer > 0.0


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
		if player_x >= float(z["x0"]) and player_x < float(z["x1"]):
			return z
	return zones[0] if zones.size() > 0 else {}


func get_nearest_hotspot(max_dist: float = 2.8) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	var one_shot_kinds := [
		"flask", "charge", "upper_flare", "upper_charge", "elder_tablet",
		"pickman_camera", "uv_lens_kit", "ibn_ghazi_tin", "ammonia_kit",
		"thumper_kit", "crookes_kit", "brain_cylinder",
	]
	for h in hotspots:
		var kind: String = h.get("kind", "")
		if kind in one_shot_kinds and crates_looted.has(h["id"]):
			continue
		if kind == "beacon":
			var b_idx: int = int(h["beacon_idx"])
			if b_idx >= 0 and b_idx < beacons.size() and bool(beacons[b_idx]["lit"]):
				continue
		if kind == "bulkhead_lever":
			var bh_idx: int = int(h.get("bulkhead_idx", -1))
			if bh_idx >= 0 and bh_idx < bulkheads.size():
				var bh: Dictionary = bulkheads[bh_idx]
				if bool(bh["closed"]) or bool(bh["broken"]):
					continue
		if kind == "migo_lure" and bool(h.get("dispelled", false)):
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


func _clear_world_arrays() -> void:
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
	aerolites.clear()
	trapezohedrons.clear()
	eryx_walls.clear()
	fungal_patches.clear()
	witch_portals.clear()
	suction_drafts.clear()


func _reset_actor_motion(spawn_x: float = 6.2) -> void:
	player_x = spawn_x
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
	portal_warp_cd = 0.0
	sneaking = false
	hidden = false
	hidden_full = false
	unseen_cd = 0.0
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
	camera_flash_timer = 0.0
	gust_state = "calm"
	gust_timer = 11.0
	gust_intensity = 0.0
	sheltered_wind = false
	haunter_manifest = 0.0
	pole_star_somnolence = 0.0
	star_spawn_x = -1.0
	star_spawn_pulse_timer = 11.0
	star_spawn_pulsing = 0.0
	colour_shader_strength = 0.0
	dialogue_open = false
	radio_open = false
	journal_open = false
	mural_rubbing_open = false
	star_lock_open = false
	mythos_puzzle_open = false


func _build_seeded_log_deck(rng: RandomNumberGenerator) -> void:
	var deck_keys := ["lake", "gedney", "pabodie", "armitage"]
	active_log_deck = deck_keys[rng.randi_range(0, deck_keys.size() - 1)]
	seeded_logs.clear()
	var primary: Array = MythosData.EXPEDITION_LOG_DECKS[active_log_deck]
	for entry in primary:
		seeded_logs.append({"deck": active_log_deck, "text": String(entry)})
	for dk in deck_keys:
		if dk != active_log_deck:
			var arr: Array = MythosData.EXPEDITION_LOG_DECKS[dk]
			seeded_logs.append({"deck": dk, "text": String(arr[rng.randi_range(0, arr.size() - 1)])})


func apply_equipped_curio() -> void:
	match equipped_curio:
		"geophone":
			thumper_spikes += 2
			active_gadget = "thumper"
		"uv_lens":
			has_uv_lens = true
		"ibn_ghazi":
			ibn_flares += 2
			active_flare_kind = "ibn_ghazi"
		"munoz_flask":
			ammonia_ampoules += 2
			active_gadget = "ammonia"
		"pickman_camera":
			has_camera = true
			camera_plates += 3
		"brain_cylinder":
			has_brain_cylinder = true
			brain_cylinder_active = true
			if gate_code.size() > 0:
				known_glyphs[0] = String(gate_code[0])


func build_expedition(raw_seed: String, diff_key: String = "") -> void:
	if diff_key != "" and DIFFICULTIES.has(diff_key):
		difficulty = diff_key
		save_settings()
	seed_code = normalize_seed(raw_seed)
	var diff := get_difficulty()
	var rng := make_rng(seed_code)

	radio_freqs = MythosData.build_seeded_radio_freqs(rng)
	radio_used.clear()
	for rk in radio_freqs.keys():
		radio_used[rk] = false
	sonar_ping_timer = 0.0
	sonar_bonus_sec = 0.0
	ibn_ghazi_craft_unlocked = false
	upper_caches_marked = false
	folds_revealed = false

	_build_seeded_log_deck(rng)
	puzzle_locks.clear()

	# Build Chapter I Antarctic Expedition (with Aerolite Crater & Trapezohedron Vault)
	var middle := ["ridge", "wreck", "specimen", "aerolite", "mural", "mural", "anomaly", "trapezohedron", "mural"]
	_shuffle_array(middle, rng)
	var outdoor := []
	var indoor := []
	for t in middle:
		if t in ["ridge", "wreck", "specimen", "aerolite"]:
			outdoor.append(t)
		else:
			indoor.append(t)
	var w_idx := outdoor.find("wreck")
	if w_idx > 1:
		var tmp = outdoor[1]
		outdoor[1] = outdoor[w_idx]
		outdoor[w_idx] = tmp

	var zone_types := ["camp"]
	zone_types.append_array(outdoor)
	zone_types.append_array(indoor)
	zone_types.append("gate")

	_clear_world_arrays()
	ruins_start_x = -1.0

	var lore_deck := MURAL_POOL.duplicate()
	_shuffle_array(lore_deck, rng)
	var glyph_deck := SEAL_GLYPHS.duplicate()
	_shuffle_array(glyph_deck, rng)
	gate_code = glyph_deck.slice(0, 3)
	gate_route = "sea"

	var arch_deck := HALL_ARCHETYPES.duplicate()
	arch_deck.append_array(MythosData.EXTRA_HALL_ARCHETYPES)
	_shuffle_array(arch_deck, rng)

	var x := 0.0
	var mural_count := 0
	var indoor_idx := 0
	var outdoor_idx := 0
	for idx in range(zone_types.size()):
		var ztype: String = zone_types[idx]
		var is_indoor := ztype in ["mural", "anomaly", "trapezohedron", "gate"]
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
			windbreaks.append({"x": x + 2.6})
			if outdoor_idx < 2:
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
				platforms.append({"id": "plat_ruins_catwalk_1", "x0": x + 2.6, "x1": x + 9.6, "y": 2.25, "kind": "basalt_catwalk", "one_way": true})
				hotspots.append({
					"id": "ibn_tin_ruins",
					"kind": "ibn_ghazi_tin",
					"label": "Armitage Ibn-Ghazi Flare Tin",
					"x": x + 7.6,
					"y": 2.25,
				})
			elif indoor_idx == 2:
				low_tunnels.append({
					"id": "tunnel_ruins_0",
					"x0": x + 4.2,
					"x1": x + 7.1,
					"clearance": 1.15,
					"top_y": 2.32,
					"kind": "basalt_arch",
				})
				suction_drafts.append({
					"id": "draft_nameless_0",
					"x0": x + 3.8,
					"x1": x + 7.6,
					"force": 1.85,
					"sealed": false,
				})
				platforms.append({"id": "plat_ruins_stair_2", "x0": x + 1.4, "x1": x + 3.9, "y": 1.22, "kind": "stair_step", "one_way": true})
				platforms.append({"id": "plat_ruins_catwalk_2", "x0": x + 3.8, "x1": x + 12.2, "y": 2.32, "kind": "basalt_catwalk", "one_way": true})
				hotspots.append({
					"id": "tablet_ruins_upper",
					"kind": "elder_tablet",
					"label": "Star-Etched Basalt Tablet",
					"title": "CHRONICLE OF THE UPPER VAULTS",
					"text": "Incised star-diagrams record how the Old Ones built elevated five-sided galleries above the shoggoth hauling-pits—and carved alternate Star-Lock triads [ WAVE · EYE · SPIRE ] for the sunken sea-trench and [ STAR · SPIRE · WING ] for the Plateau of Leng.",
					"x": x + 9.8,
					"y": 2.32,
				})
			elif indoor_idx == 3:
				low_tunnels.append({
					"id": "tunnel_ruins_1",
					"x0": x + 9.2,
					"x1": x + 12.4,
					"clearance": 1.15,
					"top_y": 2.30,
					"kind": "basalt_arch",
					"rat_infested": true,
				})
				platforms.append({"id": "plat_ruins_catwalk_3", "x0": x + 2.4, "x1": x + 11.4, "y": 2.34, "kind": "basalt_catwalk", "one_way": true})
				witch_portals.append({
					"id": "witch_fold_0",
					"x": x + 2.2,
					"y_low": 0.0,
					"y_high": 2.34,
					"active": true,
				})
				fungal_patches.append({
					"id": "fungal_ruins_0",
					"x": x + 6.4,
					"w": 2.6,
					"purged": false,
				})
			elif indoor_idx == 4:
				platforms.append({"id": "plat_ruins_catwalk_4", "x0": x + 3.0, "x1": x + 11.6, "y": 2.30, "kind": "basalt_catwalk", "one_way": true})
				hotspots.append({
					"id": "zann_shrine_0",
					"kind": "zann_pipe",
					"label": "Five-Reed Elder Harmonic Pipe",
					"x": x + 12.8,
					"y": 0.0,
				})
				hotspots.append({
					"id": "yith_case_0",
					"kind": "yith_scroll",
					"label": "Yithian Rustless Scroll-Case",
					"x": x + 7.4,
					"y": 2.30,
				})

			if indoor_idx < 3:
				steam_vents.append({
					"x": x + 10.8,
					"phase": float(indoor_idx) * 2.1 + rng.randf() * 0.8,
					"cycle": 6.6,
					"telegraph": false,
					"erupting": false,
					"shog_seared_cd": 0.0,
				})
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
				hotspots.append({"id": "stove", "kind": "stove", "label": "Camp Stove & Darkroom Tray", "x": stove_x, "y": 0.0})
				hotspots.append({"id": "crate_camp", "kind": "crate", "label": "Supply Crate", "x": x + 11.2, "y": 0.0})
				hotspots.append({"id": "ammonia_camp", "kind": "ammonia_kit", "label": "Dr. Muñoz Ammonia Kit", "x": x + 8.2, "y": 0.0})
			"ridge":
				z["label"] = "GLACIAL RIDGE"
				hotspots.append({"id": "crate_ridge", "kind": "crate", "label": "Frozen Cache", "x": cx + (rng.randf() - 0.5) * 2.4, "y": 0.0})
				hotspots.append({"id": "thumper_ridge", "kind": "thumper_kit", "label": "Pabodie Geophone Case", "x": x + 4.8, "y": 0.0})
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
				platforms.append({"id": "plat_specimen_ledge", "x0": x + 4.4, "x1": x + 11.6, "y": 2.20, "kind": "ice_shelf", "one_way": true})
				hotspots.append({
					"id": "upper_specimen_flares",
					"kind": "upper_flare",
					"label": "Surveyor Ice-Shelf Flares",
					"x": x + 9.4,
					"y": 2.20,
				})
			"aerolite":
				z["label"] = "AEROLITE CRATER"
				aerolites.append({"id": "aerolite_0", "x": cx, "radius": 4.4})
				hotspots.append({"id": "pickman_cam_pickup", "kind": "pickman_camera", "label": "1931 Folding Plate Camera", "x": x + 4.6, "y": 0.0})
				platforms.append({"id": "plat_aerolite_shelf", "x0": x + 4.8, "x1": x + 11.8, "y": 2.24, "kind": "ice_shelf", "one_way": true})
				hotspots.append({"id": "crookes_aerolite", "kind": "crookes_kit", "label": "Crookes Cathode-Ray Tube", "x": x + 8.6, "y": 2.24})
			"anomaly":
				z["label"] = "MAGNETIC ANOMALY"
				hotspots.append({"id": "crate_anom", "kind": "crate", "label": "Dropped Pack", "x": cx - 2.2, "y": 0.0})
				hotspots.append({"id": "uv_kit_anom", "kind": "uv_lens_kit", "label": "Tillinghast UV Quartz Filter", "x": x + 4.4, "y": 0.0})
				hotspots.append({"id": "sextant_anom", "kind": "gilman_sextant", "label": "Non-Euclidean Survey Transit", "x": x + 10.6, "y": 0.0})
				eryx_walls.append({"id": "eryx_0", "x": x + 12.2, "hp": 3.0, "revealed": 0.0, "bypassed": false})
			"trapezohedron":
				z["label"] = "TRAPEZOHEDRON VAULT"
				z["archetype"] = MythosData.EXTRA_HALL_ARCHETYPES[0]
				trapezohedrons.append({"id": "trapezohedron_0", "x": cx, "active": true})
				hotspots.append({"id": "trap_box_0", "kind": "trapezohedron_box", "label": "Shining Trapezohedron Box", "x": cx, "y": 0.0})
				hotspots.append({"id": "brain_cyl_0", "kind": "brain_cylinder", "label": "Yuggoth Brass Brain-Cylinder", "x": x + 12.4, "y": 0.0})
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
		ruins_start_x = ZONE_LEN * 5.0

	ice_walls.append({"x": ruins_start_x + ZONE_LEN * 1.72, "hp": 4.0, "max_hp": 4.0, "hit_timer": 0.0})
	secret_walls.append({"x": ruins_start_x + ZONE_LEN * 0.86, "cracked": true, "looted": false})

	ended = false
	chapter = 1
	act_branch = "antarctica"
	endless_stratum = 1
	chapter_transition_timer = 0.0
	mantles_performed = 0
	stealth_evades = 0
	kills = 0
	bulkheads_sealed = 0
	_reset_actor_motion(6.2)

	heat = 100.0
	sanity = 100.0
	insight = 0.0
	echo = 0.0
	battery = 100.0
	lamp_on = true
	flares = int(diff["start_flares"]) + (2 if dossier == "1935-HAUNTER" else 0)
	flasks = 0
	charges = 0
	has_pickaxe = false
	has_specimen_notes = false

	has_camera = false
	camera_plates = 0
	exposed_plates = 0
	developed_plates = 0
	photographed_ids.clear()
	has_uv_lens = false
	uv_mode = false
	uv_continuous_time = 0.0
	ibn_flares = 0
	active_flare_kind = "crimson"
	ammonia_ampoules = 0
	thermal_cloak_timer = 0.0
	thumper_spikes = 0
	thumper_scan_timer = 0.0
	has_crookes_tube = false
	active_gadget = "ammonia"
	has_brain_cylinder = false
	brain_cylinder_active = true
	assay_buff = ""
	elder_pacified = false
	penguin_harmed = false

	murals_decoded.clear()
	crates_looted.clear()
	spotted_caches.clear()
	visited_zones.clear()
	logs_read = 0
	journal_notes.clear()
	known_glyphs = ["", "", ""]
	gate_input.clear()
	gate_unlocked = false

	apply_equipped_curio()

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
	run_start_msec = Time.get_ticks_msec()

	if dossier == "1931-MISKATONIC":
		enter_miskatonic_university(false)
		chapter_transition_timer = 0.0
		return
	elif dossier == "1930-KN-YAN":
		enter_knyan_stratum(1, false)
		chapter_transition_timer = 0.0
		return

	state_changed.emit()


func enter_subterranean_sea() -> void:
	chapter = 2
	act_branch = "sea"
	escape_active = false
	escape_mode = ""
	gate_opened = false
	_clear_world_arrays()
	_reset_actor_motion(4.0)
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
	star_spawn_x = ZONE_LEN * 2.35
	star_spawn_pulse_timer = 11.5

	alcoves = [
		{"x": ZONE_LEN + 3.6, "w": 2.8},
		{"x": ZONE_LEN * 2.0 + 11.0, "w": 2.8},
	]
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
		{"id": "assay_sea_0", "kind": "geology_assay", "label": "Innsmouth Gold-Alloy Deposit", "x": 13.4, "y": 0.0},
		{"id": "hydrophone_sea_0", "kind": "u29_hydrophone", "label": "U-29 Brass Hydrophone Array", "x": ZONE_LEN + 5.6, "y": 0.0},
		{"id": "pickup_sea_flask", "kind": "flask", "label": "Kerosene Flask", "x": ZONE_LEN * 2.0 + 2.6, "y": 0.0},
		{"id": "lever_sea_0", "kind": "bulkhead_lever", "bulkhead_idx": 0, "label": "Drop Abyssal Bulkhead", "x": ZONE_LEN * 2.0 + 13.3, "y": 0.0},
		{"id": "upper_sea_cache", "kind": "upper_charge", "label": "Elevated Causeway Cache", "x": ZONE_LEN + 7.2, "y": 2.35},
		{
			"id": "tablet_sea_upper",
			"kind": "elder_tablet",
			"label": "Abyssal Star-Chart Tablet",
			"title": "CHARTS OF THE SUNLESS TIDE",
			"text": "Phosphorescent inlays map currents flowing beneath the continental ice cap toward Devil's Reef and an older abyssal trench where U-29 came to rest.",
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
		"Beyond the Five-Pointed Gate lies a warm subterranean ocean. Three unlit Elder Beacons line the pier—and a colossal Star-Spawn stirs beneath the Drowned Archway."
	)
	chapter_entered.emit(2)
	state_changed.emit()


func enter_u29_trench() -> void:
	# Alternate Act II-B: Wreck of U-29 & Dagon Black-Mire Trench (*The Temple* + *Dagon*)
	chapter = 2
	act_branch = "u29_trench"
	escape_active = false
	escape_mode = ""
	gate_opened = false
	_clear_world_arrays()
	_reset_actor_motion(4.0)
	chapter_transition_timer = 2.4

	zones = [
		{"index": 0, "type": "u29_trench", "x0": 0.0, "x1": ZONE_LEN, "indoor": true, "label": "BLACK MIRE MONOLITH", "archetype": {}},
		{"index": 1, "type": "u29_trench", "x0": ZONE_LEN, "x1": ZONE_LEN * 2.0, "indoor": true, "label": "WRECK OF SUBMARINE U-29", "archetype": {}},
		{"index": 2, "type": "u29_trench", "x0": ZONE_LEN * 2.0, "x1": ZONE_LEN * 3.0, "indoor": true, "label": "SUNKEN DOLPHIN COLONNADE", "archetype": {}},
		{"index": 3, "type": "u29_trench", "x0": ZONE_LEN * 3.0, "x1": ZONE_LEN * 4.0, "indoor": true, "label": "ABYSSAL SLUICE THRESHOLD", "archetype": {}},
	]
	world_len = ZONE_LEN * 4.0
	ruins_start_x = 0.0
	gate_x = world_len - 2.4
	star_spawn_x = ZONE_LEN * 2.4
	star_spawn_pulse_timer = 10.0

	alcoves = [
		{"x": ZONE_LEN + 3.4, "w": 2.8},
		{"x": ZONE_LEN * 2.0 + 11.2, "w": 2.8},
	]
	beacons = [
		{"x": ZONE_LEN + 12.2, "lit": false},
		{"x": ZONE_LEN * 2.0 + 6.8, "lit": false},
		{"x": ZONE_LEN * 3.0 + 12.4, "lit": false},
	]
	platforms = [
		{"id": "plat_u29_deck_0", "x0": ZONE_LEN + 2.4, "x1": ZONE_LEN + 11.2, "y": 2.28, "kind": "sea_catwalk", "one_way": true},
		{"id": "plat_u29_colonnade_1", "x0": ZONE_LEN * 2.0 + 3.0, "x1": ZONE_LEN * 2.0 + 11.0, "y": 2.30, "kind": "sea_catwalk", "one_way": true},
		{"id": "plat_u29_sluice_2", "x0": ZONE_LEN * 3.0 + 2.8, "x1": ZONE_LEN * 3.0 + 10.6, "y": 2.24, "kind": "sea_catwalk", "one_way": true},
	]
	low_tunnels = [
		{"id": "tunnel_u29_keel", "x0": ZONE_LEN + 5.2, "x1": ZONE_LEN + 8.4, "clearance": 1.15, "top_y": 2.28, "kind": "sea_arch"},
	]
	fungal_patches = [
		{"id": "fungal_u29_0", "x": ZONE_LEN * 2.0 + 4.8, "w": 2.6, "purged": false},
	]
	hotspots = [
		{"id": "dagon_monolith_0", "kind": "elder_tablet", "label": "Dagon Black-Mire Monolith", "title": "MONOLITH OF FATHER DAGON", "text": "Gigantic scaly aquatic figures bow before a glowing seafloor temple while marine shoggoths haul cyclopean blocks.", "x": 8.6, "y": 0.0},
		{"id": "u29_conning_hydro", "kind": "u29_hydrophone", "label": "U-29 Conning Hydrophone (1917)", "x": ZONE_LEN + 4.0, "y": 2.28},
		{"id": "u29_assay", "kind": "geology_assay", "label": "Carved Ivory & Deep-Gold Shrine", "x": ZONE_LEN * 2.0 + 8.8, "y": 0.0},
		{"id": "u29_temple_door", "kind": "u29_temple_shrine", "label": "Glowing Seafloor Temple Portal", "x": ZONE_LEN * 3.0 + 8.2, "y": 0.0},
	]
	for i in range(beacons.size()):
		hotspots.append({
			"id": "beacon_%d" % i,
			"kind": "beacon",
			"beacon_idx": i,
			"label": "Open Pressure Sluice Beacon %d" % (i + 1),
			"x": beacons[i]["x"],
			"y": 0.0,
		})

	shoggoth_x = world_len - 5.5
	shoggoth_state = "STALK"
	shoggoth_stun = 3.0
	has_pickaxe = true
	heat = maxf(heat, 75.0)
	sanity = maxf(sanity, 55.0)
	flares = maxi(flares, 2)

	add_journal_note(
		"chapter_2_u29",
		"mural",
		"ACT II-B · WRECK OF U-29 & DAGON TRENCH",
		"Sunken Trench",
		"An alternate Star-Lock triad opened a drained black-mire trench holding Klt. von Altberg-Ehrenstein's crippled 1917 submarine U-29 beside a glowing pre-human seafloor shrine."
	)
	chapter_entered.emit(2)
	state_changed.emit()


func enter_leng_plateau() -> void:
	# Antarctic Finale: The Western Mirage — Plateau of Leng (*AtMoM* Climax + *Dream-Quest* + *Polaris*)
	chapter = 3
	act_branch = "leng_plateau"
	escape_active = false
	escape_mode = ""
	gate_opened = false
	_clear_world_arrays()
	_reset_actor_motion(4.0)
	chapter_transition_timer = 2.4

	zones = [
		{"index": 0, "type": "leng", "x0": 0.0, "x1": ZONE_LEN, "indoor": false, "label": "WESTERN MIRAGE PASS (24,000 FT)", "archetype": {}},
		{"index": 1, "type": "leng", "x0": ZONE_LEN, "x1": ZONE_LEN * 2.0, "indoor": true, "label": "WINDOWLESS MONASTERY OF LENG", "archetype": MythosData.EXTRA_HALL_ARCHETYPES[3]},
		{"index": 2, "type": "leng", "x0": ZONE_LEN * 2.0, "x1": ZONE_LEN * 3.0, "indoor": false, "label": "RIM OF UNKNOWN KADATH", "archetype": {}},
	]
	world_len = ZONE_LEN * 3.0
	ruins_start_x = ZONE_LEN
	gate_x = world_len - 2.6

	windbreaks = [{"x": 5.4}, {"x": ZONE_LEN * 2.0 + 4.8}]
	alcoves = [{"x": ZONE_LEN + 3.6, "w": 2.8}]
	platforms = [
		{"id": "plat_leng_sky_0", "x0": 4.2, "x1": 12.8, "y": 2.32, "kind": "ice_shelf", "one_way": true},
		{"id": "plat_leng_monastery_1", "x0": ZONE_LEN + 3.2, "x1": ZONE_LEN + 12.4, "y": 2.35, "kind": "basalt_catwalk", "one_way": true},
		{"id": "plat_leng_rim_2", "x0": ZONE_LEN * 2.0 + 3.6, "x1": ZONE_LEN * 2.0 + 11.8, "y": 2.34, "kind": "ice_shelf", "one_way": true},
	]
	witch_portals = [
		{"id": "witch_leng_0", "x": ZONE_LEN + 2.4, "y_low": 0.0, "y_high": 2.35, "active": true},
	]
	hotspots = [
		{"id": "leng_zann_0", "kind": "zann_pipe", "label": "harmonics of the Cold Waste", "x": ZONE_LEN + 8.4, "y": 0.0},
		{"id": "leng_yith_0", "kind": "yith_scroll", "label": "Pnakotic Watchtower Cylinder", "x": ZONE_LEN + 8.2, "y": 2.35},
		{"id": "leng_kadath_altar", "kind": "leng_finale", "label": "Threshold of Unknown Kadath", "x": world_len - 3.6, "y": 0.0},
	]
	shoggoth_x = world_len - 5.0
	shoggoth_state = "STALK"
	shoggoth_stun = 2.8
	has_pickaxe = true
	heat = maxf(heat, 74.0)
	sanity = maxf(sanity, 54.0)
	flares = maxi(flares, 2)

	add_journal_note(
		"chapter_3_leng",
		"mural",
		"ANTARCTIC FINALE · PLATEAU OF LENG",
		"24,000 Ft",
		"Above the subterranean sea rises the forbidden western range higher than Everest—windowless stone monasteries under a winking Pole Star where Night-Gaunts wheel silently overhead."
	)
	chapter_entered.emit(3)
	state_changed.emit()


func enter_miskatonic_university(show_card: bool = true) -> void:
	# PHASE 3 POST-ANTARCTIC FOCUS: Act III / Campaign II — Miskatonic University (Arkham, Autumn 1931)
	chapter = 4
	act_branch = "miskatonic"
	escape_active = false
	escape_mode = ""
	gate_opened = false
	_clear_world_arrays()
	_reset_actor_motion(4.2)
	chapter_transition_timer = 2.6 if show_card else 0.0

	zones = [
		{
			"index": 0,
			"type": "miskatonic_geology",
			"x0": 0.0,
			"x1": ZONE_LEN,
			"indoor": true,
			"label": "GEOLOGY HALL & MUSEUM",
			"archetype": MythosData.EXTRA_HALL_ARCHETYPES[0],
		},
		{
			"index": 1,
			"type": "miskatonic_library",
			"x0": ZONE_LEN,
			"x1": ZONE_LEN * 2.0,
			"indoor": true,
			"label": "ORNE MEMORIAL LIBRARY",
			"archetype": {"key": "library", "name": "ORNE LIBRARY STACKS", "tint": Color(0.22, 0.18, 0.12), "icicle_mul": 1.4, "heat_mul": 0.4, "note": "Restricted cast-iron stacks—Armitage's Necronomicon vault lies ahead."},
		},
		{
			"index": 2,
			"type": "miskatonic_physics",
			"x0": ZONE_LEN * 2.0,
			"x1": ZONE_LEN * 3.0,
			"indoor": true,
			"label": "PHYSICS WING & GILMAN RAFTERS",
			"archetype": MythosData.EXTRA_HALL_ARCHETYPES[3],
		},
		{
			"index": 3,
			"type": "miskatonic_folklore",
			"x0": ZONE_LEN * 3.0,
			"x1": ZONE_LEN * 4.0,
			"indoor": true,
			"label": "WILMARTH FOLKLORE ARCHIVE",
			"archetype": {"key": "folklore", "name": "WILMARTH ARCHIVE", "tint": Color(0.14, 0.26, 0.28), "icicle_mul": 1.4, "heat_mul": 0.4, "note": "Wax-cylinder Dictaphones hum on the desk—buzzing voices echo from the skylight gallery!"},
		},
		{
			"index": 4,
			"type": "miskatonic_catacombs",
			"x0": ZONE_LEN * 4.0,
			"x1": ZONE_LEN * 5.0,
			"indoor": true,
			"label": "ARKHAM CATACOMBS & 6,000-STEP WELL",
			"archetype": MythosData.EXTRA_HALL_ARCHETYPES[2],
		},
	]
	world_len = ZONE_LEN * 5.0
	ruins_start_x = 0.0
	stove_x = 3.8
	gate_x = world_len - 2.8

	# Shadowed oak/stone campus hiding alcoves
	alcoves = [
		{"x": 11.4, "w": 2.6},
		{"x": ZONE_LEN + 3.6, "w": 2.6},
		{"x": ZONE_LEN * 2.0 + 12.2, "w": 2.6},
		{"x": ZONE_LEN * 3.0 + 3.8, "w": 2.6},
		{"x": ZONE_LEN * 4.0 + 4.0, "w": 2.6},
	]

	# Wrought-iron Orne Library & Museum balconies + Gilman's Witch-House Rafters
	platforms = [
		{"id": "plat_mu_museum_0", "x0": 5.2, "x1": 13.6, "y": 2.30, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_mu_stair_1", "x0": ZONE_LEN + 1.4, "x1": ZONE_LEN + 3.8, "y": 1.22, "kind": "stair_step", "one_way": true},
		{"id": "plat_mu_stacks_1", "x0": ZONE_LEN + 3.5, "x1": ZONE_LEN + 13.4, "y": 2.35, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_mu_rafters_2", "x0": ZONE_LEN * 2.0 + 2.8, "x1": ZONE_LEN * 2.0 + 12.6, "y": 2.36, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_mu_skylight_3", "x0": ZONE_LEN * 3.0 + 3.2, "x1": ZONE_LEN * 3.0 + 12.8, "y": 2.32, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_mu_well_4", "x0": ZONE_LEN * 4.0 + 3.0, "x1": ZONE_LEN * 4.0 + 10.8, "y": 2.28, "kind": "basalt_catwalk", "one_way": true},
	]

	# Orne Library book-lift dumbwaiter shaft & Gilman's rat-thing attic crawlspace
	low_tunnels = [
		{"id": "tunnel_mu_dumbwaiter", "x0": ZONE_LEN + 6.4, "x1": ZONE_LEN + 9.4, "clearance": 1.15, "top_y": 2.35, "kind": "miskatonic_shaft"},
		{"id": "tunnel_mu_attic", "x0": ZONE_LEN * 2.0 + 5.8, "x1": ZONE_LEN * 2.0 + 9.2, "clearance": 1.15, "top_y": 2.36, "kind": "miskatonic_shaft", "rat_infested": true},
	]

	# Campus fire doors / iron portcullis bulkheads
	bulkheads = [
		{"id": "bulkhead_mu_0", "x": ZONE_LEN + 14.6, "lever_x": ZONE_LEN + 13.6, "closed": false, "timer": 0.0, "hp": 3.5, "broken": false, "drop_y": 0.0},
		{"id": "bulkhead_mu_1", "x": ZONE_LEN * 3.0 + 14.6, "lever_x": ZONE_LEN * 3.0 + 13.6, "closed": false, "timer": 0.0, "hp": 3.5, "broken": false, "drop_y": 0.0},
	]

	# Zone 0 Geology Hall blackout Trapezohedron + Zone 2 Gilman 4D Corner Fold + Zone 4 Shunned Mold
	trapezohedrons = [{"id": "trap_mu_0", "x": 9.4, "active": true}]
	witch_portals = [
		{"id": "witch_mu_0", "x": ZONE_LEN * 2.0 + 2.4, "y_low": 0.0, "y_high": 2.36, "active": true},
	]
	eryx_walls = [
		{"id": "eryx_mu_0", "x": ZONE_LEN * 2.0 + 10.6, "hp": 3.0, "revealed": 0.0, "bypassed": false},
	]
	fungal_patches = [
		{"id": "fungal_mu_0", "x": ZONE_LEN * 4.0 + 7.2, "w": 3.0, "purged": false},
	]
	secret_walls = [
		{"x": ZONE_LEN + 11.2, "cracked": true, "looted": false},
	]

	# 3 Miskatonic Campus Ward Beacons (Orne Necronomicon Seal, Tillinghast Resonator Ward, Six-Thousand-Step Conduit Lock)
	beacons = [
		{"x": ZONE_LEN + 12.2, "lit": false},
		{"x": ZONE_LEN * 2.0 + 13.4, "lit": false},
		{"x": ZONE_LEN * 4.0 + 13.2, "lit": false},
	]

	hotspots = [
		# a) Geology Hall & Miskatonic Museum Special Collections
		{"id": "stove", "kind": "stove", "label": "Geology Lab Burner & Darkroom", "x": stove_x, "y": 0.0},
		{"id": "mu_curio_cabinet", "kind": "museum_cabinet", "label": "Miskatonic Museum Curio Cabinet", "x": 6.6, "y": 0.0},
		{"id": "mu_assay_bench", "kind": "geology_assay", "label": "Dyer's Mineralogy Assay Bench", "x": 8.4, "y": 2.30},
		{"id": "mu_camera_case", "kind": "pickman_camera", "label": "Pickman's Darkroom Graflex", "x": 12.0, "y": 2.30},
		{"id": "mu_trap_case", "kind": "trapezohedron_box", "label": "Museum Trapezohedron Display", "x": 9.4, "y": 0.0},

		# b) Orne Memorial Library — Restricted Stacks
		{"id": "mu_necronomicon", "kind": "elder_tablet", "label": "Armitage's Locked Necronomicon", "title": "ALHAZRED'S NECRONOMICON (ORNE VAULT)", "text": "Latin folio annotated by Dr. Henry Armitage: three Miskatonic wards—Orne Library, Physics Resonator, and the Six-Thousand-Step Well—must be sealed to sever the Arkham-Antarctic conduit.", "x": ZONE_LEN + 4.8, "y": 0.0},
		{"id": "mu_peaslee_scroll", "kind": "yith_scroll", "label": "Peaslee's Custodial Scroll-Case", "x": ZONE_LEN + 9.8, "y": 2.35},
		{"id": "mu_ibn_tin", "kind": "ibn_ghazi_tin", "label": "Armitage's 1928 Dunwich Ward Tin", "x": ZONE_LEN + 5.6, "y": 2.35},
		{"id": "lever_mu_0", "kind": "bulkhead_lever", "bulkhead_idx": 0, "label": "Drop Orne Iron Fire-Gate", "x": ZONE_LEN + 13.6, "y": 0.0},

		# c) Physics Wing & Gilman's Non-Euclidean Rafters
		{"id": "mu_uv_bench", "kind": "uv_lens_kit", "label": "Tillinghast UV Quartz Resonator", "x": ZONE_LEN * 2.0 + 4.2, "y": 0.0},
		{"id": "mu_gilman_sextant", "kind": "gilman_sextant", "label": "Gilman's 4D Calculus Sextant", "x": ZONE_LEN * 2.0 + 7.6, "y": 2.36},
		{"id": "mu_crookes_bench", "kind": "crookes_kit", "label": "High-Voltage Crookes Tube", "x": ZONE_LEN * 2.0 + 11.4, "y": 2.36},

		# d) Wilmarth Folklore Archive & Phonograph Study
		{"id": "mu_wilmarth_cyl", "kind": "brain_cylinder", "label": "Wilmarth's Vermont Mi-Go Cylinder", "x": ZONE_LEN * 3.0 + 6.2, "y": 0.0},
		{"id": "mu_zann_viol", "kind": "zann_pipe", "label": "Rue d'Auseil Five-Reed Pitch Organ", "x": ZONE_LEN * 3.0 + 10.6, "y": 0.0},
		{"id": "mu_upper_charges", "kind": "upper_charge", "label": "Campus Security Blasting Tin", "x": ZONE_LEN * 3.0 + 8.4, "y": 2.32},
		{"id": "lever_mu_1", "kind": "bulkhead_lever", "bulkhead_idx": 1, "label": "Drop Archive Vault Bulkhead", "x": ZONE_LEN * 3.0 + 13.6, "y": 0.0},

		# e) Sub-Campus Arkham Catacombs & Six-Thousand-Step Well
		{"id": "mu_catacomb_ammonia", "kind": "ammonia_kit", "label": "Medical School Ammonia Vials", "x": ZONE_LEN * 4.0 + 2.6, "y": 0.0},
		{"id": "mu_well_hydro", "kind": "u29_hydrophone", "label": "Abyssal Conduit Geophone", "x": ZONE_LEN * 4.0 + 6.4, "y": 2.28},
	]

	var ward_names := [
		"Seal Orne Library Ward (1/3)",
		"Engage Tillinghast Physics Ward (2/3)",
		"Lock Six-Thousand-Step Conduit (3/3)",
	]
	for i in range(beacons.size()):
		hotspots.append({
			"id": "beacon_%d" % i,
			"kind": "beacon",
			"beacon_idx": i,
			"label": ward_names[i],
			"x": beacons[i]["x"],
			"y": 0.0,
		})

	shoggoth_x = world_len - 5.5
	shoggoth_state = "STALK"
	shoggoth_stun = 3.5
	has_pickaxe = true
	heat = 100.0
	sanity = maxf(sanity, 72.0)
	battery = maxf(battery, 85.0)
	flares = maxi(flares, 3)
	charges = maxi(charges, 1)

	add_journal_note(
		"act_3_miskatonic",
		"mural",
		"ACT III · MISKATONIC UNIVERSITY (ARKHAM, 1931)",
		"Arkham Campus",
		"Returning from Ross Island to Arkham in autumn 1931, you find Miskatonic University plunged into storm and blackout. Engage all 3 Campus Wards across Orne Library, the Physics Wing, and the Six-Thousand-Step Catacombs before the Antarctic conduit breaches Arkham."
	)
	chapter_entered.emit(4)
	state_changed.emit()


func enter_knyan_stratum(stratum_num: int, show_card: bool = true) -> void:
	# 1930-KN-YAN Endless Strata Descent (*The Mound*: 1=Cyan K'n-yan -> 2=Red Yoth -> 3+=Black N'kai)
	chapter = 2
	act_branch = "knyan_strata"
	endless_stratum = maxi(1, stratum_num)
	escape_active = false
	escape_mode = ""
	gate_opened = false
	_clear_world_arrays()
	_reset_actor_motion(4.0)
	chapter_transition_timer = 2.0 if show_card else 0.0

	var realm := "BLUE-LIT K'N-YAN" if endless_stratum == 1 else ("RED-LIT YOTH" if endless_stratum == 2 else "LIGHTLESS N'KAI (TSATHOGGUA)")
	var tint := Color(0.10, 0.30, 0.38) if endless_stratum == 1 else (Color(0.36, 0.12, 0.12) if endless_stratum == 2 else Color(0.05, 0.05, 0.07))
	zones = []
	for i in range(4):
		zones.append({
			"index": i,
			"type": "sea" if endless_stratum == 1 else "mural",
			"x0": float(i) * ZONE_LEN,
			"x1": float(i + 1) * ZONE_LEN,
			"indoor": true,
			"label": "%s · STRATUM %d-%d" % [realm, endless_stratum, i + 1],
			"archetype": {"key": "knyan", "name": realm, "tint": tint, "icicle_mul": 1.0, "heat_mul": 0.8 + float(endless_stratum) * 0.15, "note": "Deeper beneath the crust—watch the stone troughs."},
		})
	world_len = ZONE_LEN * 4.0
	ruins_start_x = 0.0
	gate_x = world_len - 2.4

	alcoves = [{"x": ZONE_LEN + 3.6, "w": 2.8}, {"x": ZONE_LEN * 2.0 + 11.0, "w": 2.8}]
	platforms = [
		{"id": "plat_kn_0", "x0": ZONE_LEN + 3.0, "x1": ZONE_LEN + 11.0, "y": 2.32, "kind": "basalt_catwalk", "one_way": true},
		{"id": "plat_kn_1", "x0": ZONE_LEN * 2.0 + 3.2, "x1": ZONE_LEN * 2.0 + 11.4, "y": 2.30, "kind": "basalt_catwalk", "one_way": true},
	]
	beacons = [
		{"x": ZONE_LEN + 12.0, "lit": false},
		{"x": ZONE_LEN * 2.0 + 7.2, "lit": false},
		{"x": ZONE_LEN * 3.0 + 12.4, "lit": false},
	]
	hotspots = [
		{"id": "kn_crate_%d" % endless_stratum, "kind": "crate", "label": "Expedition Cache", "x": 9.0, "y": 0.0},
		{"id": "kn_upper_%d" % endless_stratum, "kind": "upper_flare", "label": "Stratum Flare Tin", "x": ZONE_LEN + 7.2, "y": 2.32},
	]
	for i in range(beacons.size()):
		hotspots.append({
			"id": "beacon_%d" % i,
			"kind": "beacon",
			"beacon_idx": i,
			"label": "Kindle Stratum Brazier %d" % (i + 1),
			"x": beacons[i]["x"],
			"y": 0.0,
		})
	shoggoth_x = world_len - 5.5
	shoggoth_state = "STALK"
	shoggoth_stun = 2.5
	has_pickaxe = true
	flares = maxi(flares, 2)
	heat = maxf(heat, 75.0)
	chapter_entered.emit(2)
	state_changed.emit()


func emit_echo(wx: float, amount: float, radius: float = 5.5) -> void:
	echo = minf(100.0, echo + amount)
	echo_emitted.emit(wx, radius)
	for ew in eryx_walls:
		if absf(float(ew["x"]) - wx) <= radius + 2.0:
			ew["revealed"] = maxf(float(ew["revealed"]), 5.5)
	if amount >= 6.0 and (chapter >= 2 or player_x > ruins_start_x - 10.0):
		shoggoth_investigate_x = wx
		shoggoth_investigate_timer = 7.5
		if shoggoth_state == "STALK":
			shoggoth_state = "INVESTIGATE"
	if echo >= 78.0 and (chapter >= 2 or player_x > ruins_start_x - 6.0):
		shoggoth_flash = 2.0
		AudioEngine.play_tekeli_li("swarm" if echo >= 90.0 else "mimic", 1.0, shoggoth_x - player_x)
		if has_brain_cylinder and brain_cylinder_active and callout_cd <= 0.0:
			callout_cd = 4.0
			field_thought.emit(MythosData.translate_alien_utterance("shoggoth", shoggoth_state), 3.0)
	state_changed.emit()


func take_damage(h_loss: float, s_loss: float, msg: String) -> void:
	if invuln > 0.0 or ended or chapter_transition_timer > 0.0:
		return
	var dmg_mul: float = float(get_difficulty()["damage_mul"])
	if assay_buff == "tokl_shield":
		dmg_mul *= 0.80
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
		trigger_ending("cold", "FROZEN IN SILENCE", "The polar gale drains the last warmth from your limbs before you can reach shelter.")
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
		eryx_walls.clear()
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
	mythos_puzzle_open = false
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
		var cur := String(cfg.get_value("game", "equipped_curio", "none"))
		if MythosData.MUSEUM_CURIOS.has(cur):
			equipped_curio = cur
		var dos := String(cfg.get_value("game", "dossier", "1931-ARKHAM"))
		if MythosData.EXPEDITION_DOSSIERS.has(dos):
			dossier = dos


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.set_value("game", "equipped_curio", equipped_curio)
	cfg.set_value("game", "dossier", dossier)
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
		"act_branch": String(d.get("act_branch", "antarctica")),
		"dossier": String(d.get("dossier", "1931-ARKHAM")),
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
	var fungal_purged := []
	for fp in fungal_patches:
		fungal_purged.append(bool(fp["purged"]))
	var visited_keys := []
	for k in visited_zones.keys():
		visited_keys.append(int(k))

	var snap := {
		"version": VERSION,
		"checkpoint": checkpoint_label,
		"seed_code": seed_code,
		"difficulty": difficulty,
		"dossier": dossier,
		"equipped_curio": equipped_curio,
		"chapter": chapter,
		"act_branch": act_branch,
		"endless_stratum": endless_stratum,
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
		"has_camera": has_camera,
		"camera_plates": camera_plates,
		"exposed_plates": exposed_plates,
		"developed_plates": developed_plates,
		"photographed_ids": photographed_ids,
		"has_uv_lens": has_uv_lens,
		"uv_mode": uv_mode,
		"ibn_flares": ibn_flares,
		"active_flare_kind": active_flare_kind,
		"ammonia_ampoules": ammonia_ampoules,
		"thumper_spikes": thumper_spikes,
		"has_crookes_tube": has_crookes_tube,
		"active_gadget": active_gadget,
		"has_brain_cylinder": has_brain_cylinder,
		"brain_cylinder_active": brain_cylinder_active,
		"assay_buff": assay_buff,
		"elder_pacified": elder_pacified,
		"penguin_harmed": penguin_harmed,
		"sonar_bonus_sec": sonar_bonus_sec,
		"ibn_ghazi_craft_unlocked": ibn_ghazi_craft_unlocked,
		"upper_caches_marked": upper_caches_marked,
		"folds_revealed": folds_revealed,
		"puzzle_locks": puzzle_locks,
		"murals_decoded": murals_decoded,
		"crates_looted": crates_looted,
		"spotted_caches": spotted_caches,
		"visited_zones": visited_keys,
		"logs_read": logs_read,
		"journal_notes": journal_notes,
		"known_glyphs": known_glyphs,
		"gate_unlocked": gate_unlocked,
		"gate_route": gate_route,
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
		"fungal_purged": fungal_purged,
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

	var saved_dos := String(d.get("dossier", "1931-ARKHAM"))
	if MythosData.EXPEDITION_DOSSIERS.has(saved_dos):
		dossier = saved_dos
	var saved_cur := String(d.get("equipped_curio", equipped_curio))
	if MythosData.MUSEUM_CURIOS.has(saved_cur):
		equipped_curio = saved_cur

	build_expedition(sc, diff_k)
	var branch := String(d.get("act_branch", "sea" if int(d.get("chapter", 1)) == 2 else "antarctica"))
	if branch == "sea":
		enter_subterranean_sea()
		chapter_transition_timer = 0.0
	elif branch == "u29_trench":
		enter_u29_trench()
		chapter_transition_timer = 0.0
	elif branch == "leng_plateau":
		enter_leng_plateau()
		chapter_transition_timer = 0.0
	elif branch == "miskatonic":
		enter_miskatonic_university(false)
		chapter_transition_timer = 0.0
	elif branch == "knyan_strata":
		enter_knyan_stratum(int(d.get("endless_stratum", 1)), false)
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
	flares = clampi(int(d.get("flares", 3)), 0, 7)
	flasks = maxi(0, int(d.get("flasks", 0)))
	charges = maxi(0, int(d.get("charges", 0)))
	has_pickaxe = bool(d.get("has_pickaxe", false))
	has_specimen_notes = bool(d.get("has_specimen_notes", false))

	has_camera = bool(d.get("has_camera", has_camera))
	camera_plates = maxi(0, int(d.get("camera_plates", camera_plates)))
	exposed_plates = maxi(0, int(d.get("exposed_plates", 0)))
	developed_plates = maxi(0, int(d.get("developed_plates", 0)))
	photographed_ids = (d.get("photographed_ids", {}) as Dictionary).duplicate()
	has_uv_lens = bool(d.get("has_uv_lens", has_uv_lens))
	uv_mode = bool(d.get("uv_mode", false)) and has_uv_lens and lamp_on
	ibn_flares = maxi(0, int(d.get("ibn_flares", ibn_flares)))
	active_flare_kind = String(d.get("active_flare_kind", "crimson"))
	ammonia_ampoules = maxi(0, int(d.get("ammonia_ampoules", ammonia_ampoules)))
	thumper_spikes = maxi(0, int(d.get("thumper_spikes", thumper_spikes)))
	has_crookes_tube = bool(d.get("has_crookes_tube", false))
	active_gadget = String(d.get("active_gadget", active_gadget))
	has_brain_cylinder = bool(d.get("has_brain_cylinder", has_brain_cylinder))
	brain_cylinder_active = bool(d.get("brain_cylinder_active", true))
	assay_buff = String(d.get("assay_buff", ""))
	elder_pacified = bool(d.get("elder_pacified", false))
	penguin_harmed = bool(d.get("penguin_harmed", false))
	sonar_bonus_sec = float(d.get("sonar_bonus_sec", 0.0))
	ibn_ghazi_craft_unlocked = bool(d.get("ibn_ghazi_craft_unlocked", false))
	upper_caches_marked = bool(d.get("upper_caches_marked", false))
	folds_revealed = bool(d.get("folds_revealed", false))
	puzzle_locks = (d.get("puzzle_locks", {}) as Dictionary).duplicate()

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
	gate_route = String(d.get("gate_route", "sea"))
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
	var fp_arr: Array = d.get("fungal_purged", [])
	for i in range(mini(fungal_patches.size(), fp_arr.size())):
		fungal_patches[i]["purged"] = bool(fp_arr[i])

	run_start_msec = Time.get_ticks_msec() - int(d.get("elapsed_msec", 0))
	started = true
	ended = false
	dialogue_open = false
	radio_open = false
	journal_open = false
	mural_rubbing_open = false
	star_lock_open = false
	mythos_puzzle_open = false
	state_changed.emit()
	return true


func load_archive() -> Dictionary:
	var fallback := {
		"endings": [],
		"cleared": 0,
		"kills": 0,
		"best_sec": -1,
		"curios": ["none"],
		"miskatonic_unlocked": false,
	}
	if not FileAccess.file_exists(ARCHIVE_PATH):
		return fallback
	var txt := FileAccess.get_file_as_string(ARCHIVE_PATH)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		var cur_list: Array = parsed.get("curios", ["none"])
		if not cur_list.has("none"):
			cur_list.push_front("none")
		return {
			"endings": parsed.get("endings", []),
			"cleared": int(parsed.get("cleared", 0)),
			"kills": int(parsed.get("kills", 0)),
			"best_sec": int(parsed.get("best_sec", -1)),
			"curios": cur_list,
			"miskatonic_unlocked": bool(parsed.get("miskatonic_unlocked", false)),
		}
	return fallback


func unlock_curio(curio_key: String) -> bool:
	if not MythosData.MUSEUM_CURIOS.has(curio_key):
		return false
	var arch := load_archive()
	var curios: Array = arch["curios"]
	if curios.has(curio_key):
		return false
	curios.append(curio_key)
	arch["curios"] = curios
	var f := FileAccess.open(ARCHIVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(arch))
		f.close()
	return true


func record_ending(kind: String) -> void:
	var arch := load_archive()
	var endings: Array = arch["endings"]
	if not endings.has(kind):
		endings.append(kind)
	var curios: Array = arch["curios"]
	arch["kills"] = int(arch["kills"]) + kills
	if kind in MythosData.VICTORY_ENDINGS:
		arch["cleared"] = int(arch["cleared"]) + 1
		arch["miskatonic_unlocked"] = true
		if not curios.has("geophone"):
			curios.append("geophone")
		var elapsed := maxi(1, int((Time.get_ticks_msec() - run_start_msec) / 1000))
		if int(arch["best_sec"]) < 0 or elapsed < int(arch["best_sec"]):
			arch["best_sec"] = elapsed
	if insight >= 90.0 and not curios.has("uv_lens"):
		curios.append("uv_lens")
	if developed_plates >= 1 and not curios.has("pickman_camera"):
		curios.append("pickman_camera")
	if heat > 0.0 and heat <= 25.0 and not curios.has("munoz_flask"):
		curios.append("munoz_flask")
	if has_brain_cylinder and not curios.has("brain_cylinder"):
		curios.append("brain_cylinder")
	var ghost_locked := 0
	for gk in ["armitage", "wilmarth", "devils_reef", "vigilant", "u29", "aurora", "yith_1935"]:
		if bool(radio_used.get(gk, false)):
			ghost_locked += 1
	if ghost_locked >= 2 and not curios.has("ibn_ghazi"):
		curios.append("ibn_ghazi")
	arch["curios"] = curios
	var f := FileAccess.open(ARCHIVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(arch))
		f.close()
