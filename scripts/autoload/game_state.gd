extends Node

signal state_changed
signal graphics_quality_changed(mode: String)
signal input_device_changed
signal toast_requested(msg: String, duration: float)
signal field_thought(msg: String, duration: float)
signal float_text_requested(world_x: float, world_y: float, text: String, color: Color)
signal log_requested(title: String, body: String, tag: String, choices: Array)
signal ending_triggered(kind: String, title: String, body: String)
signal chapter_entered(chapter_num: int)
signal campus_room_entered(room: String)
signal echo_emitted(world_x: float, radius: float)
signal blast_detonated(world_x: float)
signal insight_tier_changed(new_tier: int, old_tier: int)
signal scholar_skill_upgraded(skill_key: String, new_rank: int)
signal damage_taken(h_loss: float, s_loss: float, msg: String, source_x: float)

const VERSION := "7.3.0"
const SAVE_FORMAT_VERSION := 2
const SAVE_SLOT_COUNT := SaveStore.SAVE_SLOT_COUNT
const ZONE_LEN := 16.0
const ENDINGS_TOTAL := 15
const PLATES_TOTAL := 15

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

const MUTATOR_DEFS := {
	"polar_night": {
		"key": "polar_night",
		"label": "Polar Night",
		"short": "POLAR NIGHT",
		"desc": "Zero daylight across the glacier (+25% outdoor cold).",
	},
	"shattered_mind": {
		"key": "shattered_mind",
		"label": "Shattered Mind",
		"short": "SHATTERED MIND",
		"desc": "Start at 35% Sanity with +1 extra Flashbulb.",
	},
	"blood_echo": {
		"key": "blood_echo",
		"label": "Resonant Halls",
		"short": "RESONANT HALLS",
		"desc": "+45% acoustic echo & +18% faster Shoggoth pursuit.",
	},
	"permadeath": {
		"key": "permadeath",
		"label": "Permadeath",
		"short": "PERMADEATH",
		"desc": "Death ends the expedition immediately instead of returning to your last checkpoint.",
	},
}

# Controller names as printed on an Xbox pad. Triggers are stored in settings as
# JOY_TRIGGER_BASE + axis, since they are analog axes and not buttons.
const JOY_BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "BACK", JOY_BUTTON_GUIDE: "GUIDE", JOY_BUTTON_START: "START",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-PAD UP", JOY_BUTTON_DPAD_DOWN: "D-PAD DOWN",
	JOY_BUTTON_DPAD_LEFT: "D-PAD LEFT", JOY_BUTTON_DPAD_RIGHT: "D-PAD RIGHT",
}
const JOY_TRIGGER_BASE := 100
const JOY_TRIGGER_NAMES := {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}

# Keyboard key hints as they are written in the game's text, and the action
# each stands for. With a controller in use, key_text() swaps each for that
# action's current controller button, so prompts follow rebinding too.
const KEY_HINT_ACTIONS := {
	"[E]": ["interact"],
	"[E/Enter]": ["interact"],
	"[X]": ["attack"],
	"[C]": ["plant_charge"],
	"[F]": ["throw_flare"],
	"[Q]": ["use_flask"],
	"[L]": ["toggle_lamp"],
	"[V]": ["camera_snap"],
	"[R]": ["toggle_radio"],
	"[TAB]": ["toggle_journal"],
	"[M]": ["toggle_mute"],
	"[SPACE]": ["dash"],
	"[W]": ["jump"],
	"[A]": ["move_left"],
	"[D]": ["move_right"],
	"[SHIFT]": ["sneak"],
	"[S/SHIFT]": ["sneak"],
	"[S / SHIFT]": ["sneak"],
	"[S+SPACE]": ["sneak", "dash"],
	"[S/SHIFT + L]": ["sneak", "toggle_lamp"],
}
const KEY_HINT_FIXED := {
	"[MOUSE / W·A·S·D / R-STICK]": "[RIGHT STICK]",
	"[A] and [D]": "[LEFT STICK]",
}

## Shown once, the first time each kind of harm lands, keyed by the word that
## floats over the player when it does.
const HAZARD_TIPS := {
	"CREVASSE!": "THIN ICE HIDES A CREVASSE. Jump [W] over it, or crouch [S/SHIFT] to creep across.",
	"ICE CRACKED!": "THIN ICE HIDES A CREVASSE. Jump [W] over it, or crouch [S/SHIFT] to creep across.",
	"SCALDED!": "STEAM VENTS BURN WHILE THEY ERUPT. Wait for the burst to end, then cross.",
	"TENDRIL!": "BLACK TENDRILS RISE FROM THE FLOOR. Step aside when one starts to push up.",
	"ICICLE!": "ICE FALLS FROM THE ROOF. Move out from under it while it is still shaking.",
	"BLAST!": "THAT WAS YOUR OWN BLASTING CHARGE. Throw it, then back well away.",
	"SHOGGOTH!": "THE SHOGGOTH HUNTS BY NOISE AND LIGHT. Dash [SPACE] clear, then hide in a dark alcove with the lamp off [L].",
	"CATWALK GRASP!": "THE SHOGGOTH CAN REACH THE CATWALKS. Dash [SPACE] clear when it coils.",
	"ELDER DRONE": "THE ELDER THING'S PIPING WEARS AT YOUR MIND. Put out the lamp [L] or keep your distance.",
	"MI-GO CLAWS!": "THE MI-GO DIVES WHERE ITS MARK FALLS. Crouch [S/SHIFT] or Dash [SPACE] under it; a Flare [F] drives it up.",
	"WIND-RENT!": "THE FLYING POLYP DRAGS YOU IN. Fire passes through it: Flash [V] to scatter it, or shelter behind a closed bulkhead.",
	"SNATCHED!": "THE NIGHT-GAUNT STOOPS ON ITS SHADOW. Dash [SPACE] or slide out of the mark; it will not come down into flare light.",
	"JENKIN'S BITE!": "BROWN JENKIN DARTS ALONG THE FLOOR. Jump [W] over it, or keep the lamp [L] turned on it.",
	"CELLAR MOLD!": "PHOSPHORESCENT CELLAR MOLD DRAINS WARMTH AND SANITY. Jump [W] clear, or burn it away with a Flare [F] or Charge [C].",
	"DARKNESS STIRS!": "THE SHINING TRAPEZOHEDRON HUNTS IN TOTAL DARKNESS. Keep your Headlamp [L] lit, or banish it with a Flare [F] or Flash [V].",
	"DUNWICH HORROR!": "THE UNSEEN HORROR SHAKES THE HILLSIDE. Dash [SPACE] clear of tremors, and dust it with Powder of Ibn-Ghazi!",
	"DEEP ONE!": "DEEP ONES HUNT BY LAMPGLOW ALONG THE WHARF. Blind them with the Flash Camera [V], hood your lamp, or climb to upper transoms.",
	"VOORMIS!": "VOORMIS STALK THE GLACIAL VAULTS OF COMMORIOM. Parry [X] their pounce, Dash [SPACE] clear, or drive them back with a Flare [F].",
	"COVER BREACHED!": "THE SHOGGOTH CHECKS WHERE IT LAST LOST YOU. Move away during its pause, or blind it with a Flare [F] / Flash [V].",
}

## Concise counter cues shown in the HUD Damage Attribution bar whenever damage lands.
const DAMAGE_COUNTERS := {
	"CREVASSE!": "Jump [W] or Crouch [S/SHIFT]",
	"ICE CRACKED!": "Jump [W] or Crouch [S/SHIFT]",
	"SCALDED!": "Wait for steam burst to end",
	"TENDRIL!": "Slash [X] or step clear",
	"ICICLE!": "Move clear when roof shakes",
	"BLAST!": "Back away after throwing [C]",
	"SHOGGOTH!": "Pick [X], Flash [V], or Hide [L]",
	"CATWALK GRASP!": "Dash [SPACE], Drop [S+SPACE], or [X]",
	"ELDER DRONE": "Douse Lamp [L], Flash [V], or Pick [X]",
	"MI-GO CLAWS!": "Crouch [S/SHIFT], Dash [SPACE], or [X]",
	"WIND-RENT!": "Flash [V] (solid hits pass through)",
	"SNATCHED!": "Dash [SPACE], Flare [F], or Pick [X]",
	"JENKIN'S BITE!": "Jump [W], Lamp [L], or Pick [X]",
	"CELLAR MOLD!": "Jump [W] or Flare [F]",
	"DARKNESS STIRS!": "Keep Lamp [L] lit or Flash [V]",
	"DUNWICH HORROR!": "Dash [SPACE] tremors · Dust with Powder",
	"DEEP ONE!": "Flash [V], Hood Lamp [L], or Climb",
	"VOORMIS!": "Parry [X], Dash [SPACE], or Flare [F]",
	"COVER BREACHED!": "Move on warning, Flare [F], or Flash [V]",
}

const REBINDABLE_ACTIONS: Array[Dictionary] = [
	{"action": "move_left", "label": "Move Left"},
	{"action": "move_right", "label": "Move Right"},
	{"action": "depth_up", "label": "Step Deeper (2.5D)"},
	{"action": "depth_down", "label": "Step Closer (2.5D)"},
	{"action": "jump", "label": "Jump / Mantle"},
	{"action": "dash", "label": "Dash / Drop"},
	{"action": "sneak", "label": "Crouch / Slide"},
	{"action": "interact", "label": "Examine / Use"},
	{"action": "toggle_lamp", "label": "Headlamp Toggle"},
	{"action": "throw_flare", "label": "Aim / Throw Flare"},
	{"action": "plant_charge", "label": "Aim / Throw Charge"},
	{"action": "use_flask", "label": "Use Kerosene Flask"},
	{"action": "attack", "label": "Swing Ice Pick"},
	{"action": "camera_snap", "label": "1931 Flash Camera"},
	{"action": "toggle_radio", "label": "Radio Receiver"},
	{"action": "toggle_journal", "label": "Field Journal"},
	{"action": "toggle_mute", "label": "Mute Audio"},
]

# Extra shortwave bands hidden on the dial, beside Arkham, Lake and the Abyss.
# Each is found once per run and gives a one-time payoff (see RadioScreen).
const GHOST_BANDS: Array[String] = ["wilmarth", "devils_reef", "u29", "aurora", "yith_1935"]
const RADIO_DIAL_MIN := 88.0
const RADIO_DIAL_MAX := 108.0
const RADIO_BAND_GAP := 1.0 # no two bands sit closer than this, so a lock is never ambiguous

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

const SETTINGS_PATH := "user://settings.cfg"
const ARCHIVE_PATH := "user://archive.json"
const SAVE_RUN_PATH := "user://save_run.json"

# Where settings, the archive and the run checkpoint are stored. The tests point
# these at a sandbox folder (see set_storage_dir) so they never touch real progress.
var _storage_dir: String = "user://"
var active_save_slot: int = 1
var settings_path: String = SETTINGS_PATH
var archive_path: String = ARCHIVE_PATH
var save_run_path: String = SAVE_RUN_PATH

# ---------------------------------------------------------------------------
# WHAT A CHECKPOINT SAVES
#
# Every variable in this script must appear in exactly one of the lists below.
# The test suite fails if one is missing, so a new variable cannot be forgotten.
#
#   RUN_SAVE_HEADER    read first; decides which world gets rebuilt
#   RUN_SAVE_FIELDS    saved and restored as they are   <- add new run state here
#   WORLD_SAVE_FLAGS   one true/false per world object (a beacon being lit, ...)
#   SAVE_EXEMPT_FIELDS deliberately not saved, with the reason
#
# Options for a RUN_SAVE_FIELDS entry:
#   "min" / "max"   limits applied when loading
#   "fixed_keys"    dictionary whose keys never change; only its true/false values load
#   "int_set"       dictionary used as a set of whole numbers
# ---------------------------------------------------------------------------
const RUN_SAVE_HEADER: Array[String] = ["seed_code", "difficulty", "mutators", "is_daily_dispatch", "chapter"]

const RUN_SAVE_FIELDS := {
	# Where Dyer is
	"player_x": {},
	"checkpoint_x": {},
	"ch5_zadok_heard": {},
	"ch5_tide_surge_survived": {},
	"ch7_leaf_read": {},
	"ch7_name_learned": {},
	"ch7_arch_hold_timer": {"min": 0.0, "max": 25.0},
	"ch8_stone_strikes": {"min": 0, "max": 3},
	"ch8_shadow_passed_since_strike": {},
	"player_y": {"min": 0.0},
	"player_z": {"min": EXPEDITION_Z_MIN, "max": CAMPUS_Z_MAX},
	"player_dir": {},
	# Survival meters
	"heat": {"min": 1.0, "max": 100.0},
	"sanity": {"min": 1.0, "max": 100.0},
	"insight": {"min": 0.0, "max": 100.0},
	"echo": {"min": 0.0, "max": 100.0},
	"battery": {"min": 0.0, "max": 100.0},
	"lamp_on": {},
	# Inventory & tools
	"flares": {"min": 0, "max": 5},
	"thermite_flares": {"min": 0, "max": 4},
	"flasks": {"min": 0},
	"charges": {"min": 0},
	"flashbulbs": {"min": 0, "max": 12},
	"photos_taken": {},
	"has_pickaxe": {},
	"pick_tempered": {},
	"crafts_completed": {},
	"has_specimen_notes": {},
	# Discoveries & journal
	"murals_decoded": {},
	"crates_looted": {},
	"spotted_caches": {},
	"visited_zones": {"int_set": true},
	"logs_read": {},
	"journal_notes": {},
	"known_glyphs": {},
	"gate_unlocked": {},
	"radio_used": {"fixed_keys": true},
	"sonar_bonus_sec": {"min": 0.0},
	"upper_caches_marked": {},
	# Apparatus puzzles & Miskatonic campus preparations
	"puzzle_locks": {},
	"campus_preps": {},
	"campus_clues": {},
	"campus_room": {},
	"visited_campus_rooms": {},
	"campus_day": {"min": 0},
	"campus_period": {"min": 0},
	"letters_sent": {},
	"letters_received": {},
	"campus_specs": {},
	"weird_tales_read": {},
	"faculty_spoken": {},
	"secondary_curio": {},
	"equipped_outfit": {},
	"elder_pacified": {},
	"assay_shield": {},
	"seams_revealed": {},
	# Run statistics
	"kills": {},
	"creature_clashes": {},
	"flare_flash_combos": {},
	"bulkheads_sealed": {},
	"mantles_performed": {},
	"stealth_evades": {},
	# The Shoggoth & the climax at the gate
	"shoggoth_x": {},
	"escape_active": {},
	"escape_mode": {},
	"gate_open_timer": {"min": 0.0},
	"gate_opened": {},
	# Chapter V-VIII bespoke progress
	"stregoicavar_midnight_timer": {"min": 0.0},
	"innsmouth_saved_state": {},
	"dunwich_saved_state": {},
	# v5.0 Scholar RPG progression
	"scholar_skills": {},
	"research_xp": {"min": 0},
	"research_xp_total": {"min": 0},
	"skill_checks_passed": {"min": 0},
	"commissions_completed": {},
	"dialogue_checks_done": {},
	"gear_tiers": {},
	"dept_reputation": {},
	"tomes_studied": {},
	"equipped_companion": {},
	"companion_save_used": {},
	"companion_directive_used_chapters": {},
	"armitage_ward_timer": {"min": 0.0},
	"scholar_background": {},
	"_applied_background_id": {},
	"hypotheses_solved": {},
	"return_expedition_ngplus": {},
	"ngplus_term_count": {"min": 0},
	"run_elapsed_sec": {"min": 0.0},
}

const WORLD_SAVE_FLAGS: Array[Dictionary] = [
	{"list": "beacons", "key": "lit", "save_as": "beacons_lit"},
	{"list": "survey_pylons", "key": "attuned", "save_as": "pylons_attuned"},
	{"list": "secret_walls", "key": "cracked", "save_as": "secret_cracked"},
	{"list": "secret_walls", "key": "looted", "save_as": "secret_looted"},
	{"list": "crevasses", "key": "cracked", "save_as": "crev_cracked"},
	{"list": "bulkheads", "key": "broken", "save_as": "bh_broken"},
	{"list": "fungal_patches", "key": "purged", "save_as": "mold_purged"},
]

const SAVE_EXEMPT_FIELDS := {
	"Settings, kept in settings.cfg instead": [
		"volume", "muted", "outline_scale", "brightness", "dyer_highlight", "graphics_quality", "ui_text_scale", "equipped_curio", "custom_keybinds", "custom_joybinds",
		"fx_screen_shake", "fx_camera_roll_lock", "fx_chromatic_aberration", "fx_haptics", "fx_cross_hatch", "fx_full_advice", "fx_steady_instruments",
		"tutorial_status", "tutorial_step", "tutorial_steps_done",
		"_default_input_events", "_storage_dir", "active_save_slot", "settings_path", "archive_path", "save_run_path",
	],
	"Session flags, set by starting, resuming or ending a run": [
		"started", "ended", "chapter_transition_timer", "using_controller", "hazard_tips_seen", "campus_gramophone_on",
		"wind_push_vx", "depth_cover_active", "_last_insight_tier", "innsmouth_fog_horn_active",
		"lamp_steadied_timer", "delayed_echoes", "phantom_blip_x", "phantom_blip_timer",
		"phantom_radio_freq", "phantom_radio_text", "hyperborea_mirage_zones",
		"stregoicavar_shadow_x", "stregoicavar_eclipse_timer", "shifted_mural_id",
		"shifted_mural_redecoded", "_curio_synergies_granted", "_loading_run",
		"_archive_corrupt", "_save_corrupt",
		"tutorial_move_dist", "tutorial_sneak_dist", "tutorial_protect_toast_cd",
		"tutorial_ruins_time", "tutorial_flare_gifted",
		"tutorial_prompt_elapsed", "tutorial_prompt_step_shown",
		"ch5_surge_riding", "ch6_horror_x", "ch6_horror_visible", "ch6_verses_done",
		"ch7_flare_lit_at_arch", "ch8_shadow_phase", "ch8_post_midnight_cd",
	],
	"Saved in another form (elapsed time; number of ice walls left)": [
		"run_start_msec", "ice_walls",
	],
	"World layout, rebuilt from the seed and chapter": [
		"world_len", "ruins_start_x", "gate_x", "stove_x", "zones", "hotspots", "alcoves",
		"windbreaks", "platforms", "low_tunnels", "radio_freqs", "gate_code",
		"favoured_log_deck", "seeded_logs",
		"steam_vents", "trapezohedrons", "witch_portals",
	],
	"World objects whose saved part is listed in WORLD_SAVE_FLAGS": [
		"beacons", "survey_pylons", "secret_walls", "crevasses", "bulkheads", "fungal_patches",
	],
	"Weather and ambience of the moment": [
		"gust_state", "gust_timer", "gust_intensity", "sheltered_wind", "mirage_flash",
		"mirage_timer", "sonar_ping_timer", "piping_pulse", "piping_origin_x", "haunter_manifest",
		"innsmouth_hud_status", "dunwich_hud_status",
	],
	"Movement of the moment; Dyer resumes standing still": [
		"player_vx", "player_vy", "player_vz", "player_grounded", "active_platform_id", "current_surface",
		"drop_through_timer", "drop_through_from_y", "crouch_tap_timer", "mantle_timer",
		"mantle_dur", "mantle_start_x", "mantle_start_y", "mantle_target_x", "mantle_target_y",
		"mantle_ledge_x", "in_low_tunnel", "aim_active", "aim_kind", "aim_vx", "aim_vy",
		"aim_hold_time", "coyote_timer", "jump_buffer", "slide_timer", "land_squash",
		"turn_skid", "air_dash_used", "sneaking", "hidden", "hidden_full", "lamp_hooded", "unseen_cd",
		"dash_timer", "dash_cd", "dash_dir", "swing_timer", "swing_cd", "throw_timer",
		"hurt_timer", "invuln", "frost_buffer_timer", "hit_stop", "shake", "hit_flash", "callout_cd",
		"camera_cd", "camera_flash_timer", "gate_input",
	],
	"Shoggoth behaviour of the moment; it resumes stalking from its saved position": [
		"shoggoth_state", "shoggoth_investigate_x", "shoggoth_investigate_timer",
		"shoggoth_windup", "shoggoth_stun", "shoggoth_stun_max", "shoggoth_flash", "shoggoth_lunge_cd",
		"shoggoth_lunging", "shoggoth_patrol_dir", "shoggoth_lash_windup",
		"shoggoth_lash_active", "shoggoth_lash_x", "shoggoth_lash_y", "shoggoth_lash_cd",
		"shoggoth_recoil", "shoggoth_stun_immunity", "shoggoth_check_warn", "shoggoth_was_hunting",
		"catwalk_linger_timer", "elder_clash_cd",
	],
	"Open menus; a run resumes with every menu closed": [
		"dialogue_open", "radio_open", "journal_open", "mural_rubbing_open", "star_lock_open", "mythos_puzzle_open",
	],
}

const DYER_HIGHLIGHT_MODES: Array[String] = ["off", "subtle", "strong"]
const GRAPHICS_QUALITY_MODES: Array[String] = ["low", "high"]

# Persistent settings & accessibility
var volume: float = 0.8
var muted: bool = false
var difficulty: String = "standard"
var outline_scale: float = 1.0
var brightness: float = 1.0
var dyer_highlight: String = "subtle"
var graphics_quality: String = "high"
var ui_text_scale: float = 1.0 # 1.0 (100%), 1.25 (125%), or 1.5 (150%)
const TUTORIAL_RUINS_PROTECT_MAX_SEC := 180.0
var tutorial_status: String = "active" # "active", "completed", "skipped" (stored in settings.cfg)
var tutorial_step: String = "move"
var tutorial_steps_done: Array[String] = []
var tutorial_move_dist: float = 0.0
var tutorial_sneak_dist: float = 0.0
var tutorial_protect_toast_cd: float = 0.0
var tutorial_ruins_time: float = 0.0
var tutorial_flare_gifted: bool = false
var equipped_curio: String = "none"
var custom_keybinds: Dictionary = {}
var custom_joybinds: Dictionary = {}
var hazard_tips_seen: Dictionary = {} # which first-time danger explanations have been shown this session
var using_controller: bool = false # which device the player touched last; picks the wording of key hints
var _default_input_events: Dictionary = {}

# Expedition mutators & daily dispatch
var mutators: Dictionary = {
	"polar_night": false,
	"shattered_mind": false,
	"blood_echo": false,
}
var is_daily_dispatch: bool = false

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
var survey_pylons: Array = []
var crevasses: Array = []
var windbreaks: Array = []
var steam_vents: Array = []
var bulkheads: Array = []
var platforms: Array = []
var low_tunnels: Array = []
var trapezohedrons: Array = []
var witch_portals: Array = []
var fungal_patches: Array = []
var haunter_manifest: float = 0.0

# Katabatic polar gale weather & Chapter III Violet Mirage lightning
var gust_state: String = "calm" # "calm", "warn", "active"
var gust_timer: float = 11.0
var gust_intensity: float = 0.0
var sheltered_wind: bool = false
var mirage_flash: float = 0.0
var mirage_timer: float = 4.2

var radio_freqs := {"ship": 94.2, "lake": 99.8, "abyss": 104.6}
var radio_used := {"ship": false, "lake": false, "abyss": false}
var sonar_ping_timer: float = 0.0
var sonar_bonus_sec: float = 0.0 # Devil's Reef band: longer Shoggoth sonar pings
var upper_caches_marked: bool = false # Brattleboro band: upper-tier caches shown on the surveyor strip

# Solo Professor Dyer kinetic movement, multi-tier platforming, mantling & aimed tools
const CAMPUS_Z_MIN := -1.05
const CAMPUS_Z_MAX := 2.35
const EXPEDITION_Z_MIN := -1.35
const EXPEDITION_Z_MAX := 1.35
var depth_cover_active: bool = false
var player_x: float = 6.2
var checkpoint_x: float = -1.0
var ch5_zadok_heard: bool = false
var ch5_tide_surge_survived: bool = false
var ch5_surge_riding: bool = false
var ch6_horror_x: float = 42.0
var ch6_horror_visible: bool = false
var ch6_verses_done: int = 0
var ch7_leaf_read: bool = false
var ch7_name_learned: bool = false
var ch7_arch_hold_timer: float = 0.0
var ch7_flare_lit_at_arch: bool = false
var ch8_stone_strikes: int = 0
var ch8_shadow_passed_since_strike: bool = true
var ch8_shadow_phase: float = 0.0
var ch8_post_midnight_cd: float = 0.0
const TUTORIAL_PROMPT_MAX_SEC := 15.0
var tutorial_prompt_elapsed: float = 0.0
var tutorial_prompt_step_shown: String = ""
var player_y: float = 0.0
var player_z: float = 0.0
var player_vx: float = 0.0
var player_vy: float = 0.0
var player_vz: float = 0.0
var player_dir: int = 1
var player_grounded: bool = true
var active_platform_id: String = ""
var current_surface: String = "snow"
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
var lamp_hooded: bool = false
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
var frost_buffer_timer: float = 0.0
var shoggoth_stun_max: float = 0.0
var wind_push_vx: float = 0.0 # metres a second a whirlwind is dragging the Professor this frame
var flare_flash_combos: int = 0 # times a flashbulb was fired beside a burning flare
var hit_stop: float = 0.0
var shake: float = 0.0
var hit_flash: float = 0.0
var kills: int = 0
var bulkheads_sealed: int = 0
var callout_cd: float = 0.0

# Survival stats, 1931 Flash Camera & Workbench Tinkering inventory
var heat: float = 100.0
var sanity: float = 100.0
var insight: float = 0.0
var echo: float = 0.0
var battery: float = 100.0
var lamp_on: bool = true
var flares: int = 3
var thermite_flares: int = 0
var flasks: int = 0
var charges: int = 0
var flashbulbs: int = 3
var camera_cd: float = 0.0
var camera_flash_timer: float = 0.0
var photos_taken: Dictionary = {}
var has_pickaxe: bool = false
var pick_tempered: bool = false
var crafts_completed: int = 0
var has_specimen_notes: bool = false

var murals_decoded: Dictionary = {}
var crates_looted: Dictionary = {}
var puzzle_locks: Dictionary = {} # apparatus puzzles solved this run, by hotspot id
var campus_preps: Dictionary = {} # preparations gathered on Miskatonic Campus before departing
var campus_clues: Dictionary = {} # leads followed on campus this term (call slip, cage key, telegram read, ...)
var campus_room: String = "study" # which of the three Chapter 0 rooms the Professor is standing in
var visited_campus_rooms: Dictionary = {} # campus rooms entered this term
var campus_day: int = 0 # 0 = Oct 12, 1931; increments when time passes on campus
var campus_period: int = 0 # 0 = MORNING, 1 = AFTERNOON, 2 = EVENING
var letters_sent: Dictionary = {} # letter_id -> arrival campus_day (int)
var letters_received: Dictionary = {} # letter_id -> true once opened/claimed
var campus_specs: Dictionary = {} # up to 2 Field Kit Specializations selected before departure
var weird_tales_read: Dictionary = {} # WeirdTalesArchive entry_id -> true (Lovecraft, Smith, Howard)
var faculty_spoken: Dictionary = {} # colleague_id -> true once consulted this term
var secondary_curio: String = "none" # second Museum Curio equipped for Dual-Curio Synergy
const OUTFIT_CATALOG := {
	"auto": {"name": "Season & Field Default", "desc": "Tweed jacket on Campus, Polar Parka on Expeditions."},
	"tweed_professor": {"name": "1931 Miskatonic Tweed", "desc": "Classic Northwing history professor attire on Campus and in the field."},
	"antarctic_parka": {"name": "Polar Expedition Parka", "desc": "Heavy fur-lined expedition coat from the 1931 Ross Ice Barrier."},
	"innsmouth_oilskin": {"name": "Newburyport Oilskin Slicker", "desc": "Weatherproof coastal slicker (-10% cold/wet drain)."},
	"carpathian_cloak": {"name": "Carpathian Mountaineer Cloak", "desc": "Heavy dark wool cloak (-10% movement echo on expeditions)."},
}
var equipped_outfit: String = "auto"


func is_grand_epilogue_unlocked() -> bool:
	var arch := load_archive()
	var ends: Array = arch.get("endings", [])
	var has_lovecraft := ends.has("escape") or ends.has("sea_true") or ends.has("insight") or ends.has("innsmouth_escape") or ends.has("innsmouth_bargain") or ends.has("dunwich_banished") or ends.has("dunwich_legacy")
	var has_smith := ends.has("hyperborea_threshold") or ends.has("hyperborea_sleeper")
	var has_howard := ends.has("black_stone_shattered") or ends.has("black_stone_vision")
	return (has_lovecraft and has_smith and has_howard) or ends.size() >= 4
var innsmouth_hud_status: String = "SPRING TIDE: LOW (0.0m)"
var innsmouth_fog_horn_active: bool = false
var innsmouth_saved_state: Dictionary = {}
var dunwich_hud_status: String = "IBN-GHAZI: UNSEEN · ALTAR 0/3"
var dunwich_saved_state: Dictionary = {}
var stregoicavar_midnight_timer: float = 90.0
var lamp_steadied_timer: float = 0.0
var delayed_echoes: Array = []
var phantom_blip_x: float = -1.0
var phantom_blip_timer: float = 0.0
var phantom_radio_freq: float = -1.0
var phantom_radio_text: String = ""
var hyperborea_mirage_zones: Array = []
var stregoicavar_shadow_x: float = 28.0
var stregoicavar_eclipse_timer: float = 0.0
var shifted_mural_id: String = ""
var shifted_mural_redecoded: bool = false
var campus_gramophone_on: bool = false # the Faculty Lounge gramophone is playing
var elder_pacified: bool = false # reed pipe: Elder Things no longer attack
var assay_shield: bool = false # mineral assay: 20% less damage taken
var seams_revealed: bool = false # sextant: hidden caches shown on the surveyor strip
var spotted_caches: Dictionary = {}
var visited_zones: Dictionary = {}
var logs_read: int = 0
var favoured_log_deck: String = "lake" # the author this run's crates favour (see ExpeditionLogs)
var seeded_logs: Array = [] # this run's notes, in the order crates hand them out
var journal_notes: Array = []

var gate_code: Array = ["STAR", "EYE", "WING"]
var known_glyphs: Array = ["", "", ""]
var gate_input: Array = []
var gate_unlocked: bool = false

# Shoggoth Predator FSM, Vertical Catwalk Lash & Emergent Creature Clash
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
var shoggoth_lash_windup: float = 0.0
var shoggoth_lash_active: float = 0.0
var shoggoth_lash_x: float = 0.0
var shoggoth_lash_y: float = 2.3
var shoggoth_lash_cd: float = 3.5
var shoggoth_recoil: float = 0.0
var shoggoth_stun_immunity: float = 0.0
var shoggoth_check_warn: float = 0.0
var shoggoth_was_hunting: bool = false
var catwalk_linger_timer: float = 0.0
var elder_clash_cd: float = 0.0
var creature_clashes: int = 0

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
var run_elapsed_sec: float = 0.0
var _archive_corrupt: bool = false
var _save_corrupt: bool = false


func _ready() -> void:
	_snapshot_default_inputs()
	_migrate_legacy_user_data()
	load_settings()
	load_scholar_profile()
	seed_code = random_seed_code()
	build_expedition(seed_code, difficulty)


func _migrate_legacy_user_data() -> void:
	SaveStore.migrate_legacy_user_data(_storage_dir)


func get_save_slot_path(slot_idx: int) -> String:
	return SaveStore.slot_path(_storage_dir, slot_idx)


func set_active_save_slot(slot_idx: int, persist: bool = true) -> void:
	active_save_slot = clampi(slot_idx, 1, SAVE_SLOT_COUNT)
	save_run_path = get_save_slot_path(active_save_slot)
	_save_corrupt = false
	if persist:
		save_settings()
	state_changed.emit()


func get_save_slot_summary(slot_idx: int) -> Dictionary:
	var res := SaveStore.summarize_run(get_save_slot_path(slot_idx))
	if clampi(slot_idx, 1, SAVE_SLOT_COUNT) == active_save_slot:
		_save_corrupt = bool(res["corrupt"])
	return res["summary"] as Dictionary


func is_slot_damaged(slot_idx: int) -> bool:
	var res := SaveStore.summarize_run(get_save_slot_path(slot_idx))
	return bool(res["corrupt"])


func set_storage_dir(dir: String) -> void:
	# Redirect every file this script reads or writes into `dir`, and return
	# settings and key bindings to their defaults so nothing loaded from the
	# real settings file carries over.
	var base := dir.trim_suffix("/")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base))
	_storage_dir = base
	active_save_slot = 1
	settings_path = SaveStore.join_dir(base, "settings.cfg")
	archive_path = SaveStore.join_dir(base, "archive.json")
	save_run_path = SaveStore.slot_path(base, 1)
	_archive_corrupt = false
	_save_corrupt = false
	volume = 0.8
	muted = false
	difficulty = "standard"
	outline_scale = 1.0
	brightness = 1.0
	dyer_highlight = "subtle"
	ui_text_scale = 1.0
	var returning_dir := SaveStore.has_returning_player_data(_storage_dir)
	tutorial_status = "skipped" if returning_dir else "active"
	tutorial_step = "done" if returning_dir else "move"
	tutorial_move_dist = 0.0
	tutorial_sneak_dist = 0.0
	tutorial_protect_toast_cd = 0.0
	tutorial_ruins_time = 0.0
	tutorial_flare_gifted = false
	fx_haptics = true
	fx_cross_hatch = true
	fx_full_advice = false
	fx_steady_instruments = false
	scholar_skills = ScholarRPGScript.default_skills()
	research_xp = 0
	research_xp_total = 0
	skill_checks_passed = 0
	commissions_completed.clear()
	gear_tiers = ScholarRPGScript.default_gear_tiers()
	dept_reputation = ScholarRPGScript.default_dept_reputation()
	tomes_studied.clear()
	equipped_companion = "none"
	scholar_background = "field_geologist"
	_applied_background_id = ""
	hypotheses_solved.clear()
	return_expedition_ngplus = false
	ngplus_term_count = 0
	for act in _default_input_events.keys():
		if InputMap.has_action(act):
			InputMap.action_erase_events(act)
			for ev in _default_input_events[act]:
				InputMap.action_add_event(act, (ev as InputEvent).duplicate())
	custom_keybinds.clear()
	custom_joybinds.clear()


func _snapshot_default_inputs() -> void:
	if not _default_input_events.is_empty():
		return
	for item in REBINDABLE_ACTIONS:
		var act: String = String(item["action"])
		if InputMap.has_action(act):
			var copied: Array[InputEvent] = []
			for ev in InputMap.action_get_events(act):
				copied.append(ev.duplicate())
			_default_input_events[act] = copied


func rebind_action_key(action: String, physical_kc: Key, persist: bool = true) -> void:
	if not InputMap.has_action(action):
		return
	# Replace only the primary key. Secondary keys (such as the arrow keys for
	# movement) and gamepad bindings are kept.
	var keep: Array[InputEvent] = []
	var primary_replaced := false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			if not primary_replaced:
				primary_replaced = true
				continue
			if _event_keycode(ev as InputEventKey) == physical_kc:
				continue
		keep.append(ev)
	InputMap.action_erase_events(action)
	var kev := InputEventKey.new()
	kev.physical_keycode = physical_kc
	InputMap.action_add_event(action, kev)
	for ev in keep:
		InputMap.action_add_event(action, ev)
	custom_keybinds[action] = int(physical_kc)
	if persist:
		save_settings()
		state_changed.emit()


static func _event_keycode(kev: InputEventKey) -> Key:
	return kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode


func find_key_conflict(action: String, physical_kc: Key) -> String:
	# Label of another rebindable action that already uses this key, or "".
	for item in REBINDABLE_ACTIONS:
		var other: String = String(item["action"])
		if other == action or not InputMap.has_action(other):
			continue
		for ev in InputMap.action_get_events(other):
			if ev is InputEventKey and _event_keycode(ev as InputEventKey) == physical_kc:
				return String(item["label"])
	return ""


func joy_code_label(code: int) -> String:
	if code >= JOY_TRIGGER_BASE:
		return String(JOY_TRIGGER_NAMES.get(code - JOY_TRIGGER_BASE, "TRIG %d" % (code - JOY_TRIGGER_BASE)))
	return String(JOY_BUTTON_NAMES.get(code, "PAD %d" % code))


func find_joy_conflict(action: String, code: int) -> String:
	# Label of another rebindable action that already uses this controller button or trigger, or "".
	for item in REBINDABLE_ACTIONS:
		var other: String = String(item["action"])
		if other == action or not InputMap.has_action(other):
			continue
		for ev in InputMap.action_get_events(other):
			if code >= JOY_TRIGGER_BASE:
				if _is_trigger_event(ev) and (JOY_TRIGGER_BASE + int((ev as InputEventJoypadMotion).axis)) == code:
					return String(item["label"])
			elif ev is InputEventJoypadButton and int((ev as InputEventJoypadButton).button_index) == code:
				return String(item["label"])
	return ""


func set_using_controller(on: bool) -> void:
	if on == using_controller:
		return
	using_controller = on
	input_device_changed.emit()


## The controller button (or trigger) an action is on, e.g. "A" or "RT".
func pad_label(action: String) -> String:
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton:
				var idx: int = (ev as InputEventJoypadButton).button_index
				return String(JOY_BUTTON_NAMES.get(idx, "PAD %d" % idx))
			if _is_trigger_event(ev):
				return String(JOY_TRIGGER_NAMES[(ev as InputEventJoypadMotion).axis])
	return "?"


## The keyboard key an action is on, e.g. "E" or "SPACE".
func key_label(action: String) -> String:
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				return OS.get_keycode_string(_event_keycode(ev as InputEventKey)).to_upper()
	return "?"


## Text as it should be shown. Key hints such as [E] are swapped for the
## action's controller button when a controller is in use, and for the player's
## own key when they have rebound it. Otherwise the text is left as written.
func key_text(text: String) -> String:
	if not text.contains("[") or (not using_controller and custom_keybinds.is_empty()):
		return text
	if using_controller:
		for token in KEY_HINT_FIXED.keys():
			text = text.replace(token, String(KEY_HINT_FIXED[token]))
	# Longest hints first, and each swap is parked behind a placeholder, so a key
	# that was just written in (say [E] for a rebound Dash) is not swapped again.
	var tokens: Array = KEY_HINT_ACTIONS.keys()
	tokens.sort_custom(func(a, b): return String(a).length() > String(b).length())
	var swapped: Array[String] = []
	for token in tokens:
		if not text.contains(token):
			continue
		var actions: Array = KEY_HINT_ACTIONS[token]
		if not using_controller:
			var rebound := false
			for action in actions:
				if custom_keybinds.has(action):
					rebound = true
			if not rebound:
				continue
		var names: Array[String] = []
		for action in actions:
			names.append(pad_label(String(action)) if using_controller else key_label(String(action)))
		text = text.replace(token, "\u0001%d\u0001" % swapped.size())
		swapped.append("[%s]" % "+".join(names))
	for i in range(swapped.size()):
		text = text.replace("\u0001%d\u0001" % i, swapped[i])
	return text


func _is_trigger_event(ev: InputEvent) -> bool:
	return ev is InputEventJoypadMotion and JOY_TRIGGER_NAMES.has((ev as InputEventJoypadMotion).axis)


## Binds an action to a controller button, or to a trigger when `code` is
## JOY_TRIGGER_BASE + the trigger's axis. Replaces the action's previous button
## or trigger; stick directions (movement) are kept.
func rebind_action_joy_button(action: String, code: int, persist: bool = true) -> void:
	if not InputMap.has_action(action):
		return
	var keep: Array[InputEvent] = []
	for ev in InputMap.action_get_events(action):
		if not (ev is InputEventJoypadButton) and not _is_trigger_event(ev):
			keep.append(ev)
	InputMap.action_erase_events(action)
	for ev in keep:
		InputMap.action_add_event(action, ev)
	if code >= JOY_TRIGGER_BASE:
		var tev := InputEventJoypadMotion.new()
		tev.axis = (code - JOY_TRIGGER_BASE) as JoyAxis
		tev.axis_value = 1.0
		InputMap.action_add_event(action, tev)
		InputMap.action_set_deadzone(action, 0.5)
	else:
		var jev := InputEventJoypadButton.new()
		jev.button_index = code as JoyButton
		InputMap.action_add_event(action, jev)
	custom_joybinds[action] = code
	if persist:
		save_settings()
		state_changed.emit()


func reset_default_keybinds() -> void:
	for act in _default_input_events.keys():
		if InputMap.has_action(act):
			InputMap.action_erase_events(act)
			var defaults: Array = _default_input_events[act]
			for ev in defaults:
				InputMap.action_add_event(act, (ev as InputEvent).duplicate())
	custom_keybinds.clear()
	custom_joybinds.clear()
	save_settings()
	state_changed.emit()


func get_action_binding_label(action: String) -> String:
	if not InputMap.has_action(action):
		return "UNBOUND"
	var key_names: Array[String] = []
	var pad_names: Array[String] = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var kev := ev as InputEventKey
			var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
			var ks: String = OS.get_keycode_string(kc).to_upper()
			if ks != "" and not key_names.has(ks) and key_names.size() < 2:
				key_names.append(ks)
		elif ev is InputEventJoypadButton:
			var jev := ev as InputEventJoypadButton
			var ps := String(JOY_BUTTON_NAMES.get(jev.button_index, "PAD %d" % int(jev.button_index)))
			if not pad_names.has(ps) and pad_names.size() < 1:
				pad_names.append(ps)
		elif _is_trigger_event(ev):
			var ts := String(JOY_TRIGGER_NAMES[(ev as InputEventJoypadMotion).axis])
			if not pad_names.has(ts) and pad_names.size() < 1:
				pad_names.append(ts)
	var parts: Array[String] = []
	if not key_names.is_empty():
		parts.append("/".join(key_names))
	if not pad_names.is_empty():
		parts.append(pad_names[0])
	return " · ".join(parts) if not parts.is_empty() else "UNBOUND"


func set_outline_scale(val: float) -> void:
	outline_scale = clampf(val, 0.0, 1.5)
	save_settings()
	state_changed.emit()


func set_brightness(val: float) -> void:
	brightness = clampf(val, 0.5, 1.6)
	save_settings()
	state_changed.emit()


func set_dyer_highlight(mode: String) -> void:
	var norm := mode.strip_edges().to_lower()
	if not DYER_HIGHLIGHT_MODES.has(norm):
		norm = "subtle"
	dyer_highlight = norm
	save_settings()
	state_changed.emit()


func get_dyer_highlight_factor() -> float:
	match dyer_highlight:
		"off":
			return 0.0
		"strong":
			return 1.55
		_:
			return 1.0


func set_graphics_quality(mode: String) -> void:
	var norm := mode.strip_edges().to_lower()
	if not GRAPHICS_QUALITY_MODES.has(norm):
		norm = "high"
	var changed := (graphics_quality != norm)
	graphics_quality = norm
	save_settings()
	if changed:
		graphics_quality_changed.emit(graphics_quality)
	state_changed.emit()


func is_low_graphics() -> bool:
	return graphics_quality == "low"


func set_ui_text_scale(scale_val: float) -> void:
	if absf(scale_val - 1.5) < 0.05:
		ui_text_scale = 1.5
	elif absf(scale_val - 1.25) < 0.05:
		ui_text_scale = 1.25
	else:
		ui_text_scale = 1.0
	save_settings()
	state_changed.emit()


func set_mutator(m_key: String, active: bool) -> void:
	if MUTATOR_DEFS.has(m_key):
		mutators[m_key] = active
		state_changed.emit()


func toggle_mutator(m_key: String) -> bool:
	if not MUTATOR_DEFS.has(m_key):
		return false
	var nxt: bool = not bool(mutators.get(m_key, false))
	mutators[m_key] = nxt
	state_changed.emit()
	return nxt


func is_mutator_active(m_key: String) -> bool:
	return bool(mutators.get(m_key, false))


func get_active_mutator_labels() -> Array[String]:
	var out: Array[String] = []
	for k in ["polar_night", "shattered_mind", "blood_echo"]:
		if bool(mutators.get(k, false)):
			var d: Dictionary = MUTATOR_DEFS[k]
			out.append(String(d["short"]))
	return out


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


static func daily_seed_code() -> String:
	var dt: Dictionary = Time.get_date_dict_from_system(true)
	var y: int = int(dt.get("year", 2026))
	var m: int = int(dt.get("month", 1))
	var d: int = int(dt.get("day", 1))
	var stamp := "%04d-%02d-%02d-MISKATONIC" % [y, m, d]
	var h: int = hash_seed(stamp)
	var lat: int = 78 + (h % 11)
	var num: int = 100 + (int(h / 13) % 900)
	return "%dS-%d" % [lat, num]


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


const CosmicHorrorPackScript := preload("res://scripts/data/cosmic_horror_pack.gd")


func record_bestiary_encounter(threat_id: String) -> bool:
	if threat_id == "":
		return false
	var entry: Dictionary = CosmicHorrorPackScript.get_bestiary_entry(threat_id)
	if entry.is_empty():
		return false
	var nid := "bestiary_" + threat_id
	for n in journal_notes:
		if n["id"] == nid:
			return false
	add_journal_note(
		nid,
		"note",
		"FIELD BESTIARY · %s" % String(entry["name"]),
		"1931 Counterplay",
		"%s\n\nCOUNTERPLAY: %s" % [String(entry["observation"]), String(entry["counterplay"])]
	)
	return true


func record_journal_margin_corruption() -> bool:
	if chapter == 0 or (sanity >= 35.0 and insight < 75.0):
		return false
	var region: String = CosmicHorrorPackScript.region_for_chapter(chapter)
	var note: Dictionary = CosmicHorrorPackScript.get_margin_corruption(chapter)
	if note.is_empty():
		return false
	var nid := "margin_corrupt_" + region.to_lower()
	for n in journal_notes:
		if n["id"] == nid:
			return false
	add_journal_note(
		nid,
		"note",
		String(note["title"]),
		String(note["subtitle"]),
		String(note["body"])
	)
	return true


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
			# Once all three are lit the beacons stay usable, so a dismissed
			# final choice can be reopened instead of stranding the run.
			if b_idx >= 0 and b_idx < beacons.size() and beacons[b_idx]["lit"] and not all_beacons_lit():
				continue
		if kind == "pylon":
			var p_idx: int = int(h.get("pylon_idx", -1))
			if p_idx >= 0 and p_idx < survey_pylons.size() and bool(survey_pylons[p_idx]["attuned"]):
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


func all_beacons_lit() -> bool:
	if beacons.is_empty():
		return false
	for b in beacons:
		if not bool(b["lit"]):
			return false
	return true


func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func build_expedition(raw_seed: String, diff_key: String = "") -> void:
	if diff_key != "" and DIFFICULTIES.has(diff_key) and diff_key != difficulty:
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
	_place_ghost_bands()
	# Own random stream, like the ghost bands, so the rest of the world is unaffected
	var log_deal := ExpeditionLogs.deal(make_rng(seed_code + "|log-deck"))
	favoured_log_deck = String(log_deal["favoured"])
	seeded_logs = log_deal["notes"]
	radio_used = {}
	for band in radio_freqs.keys():
		radio_used[band] = false
	sonar_ping_timer = 0.0
	sonar_bonus_sec = 0.0
	upper_caches_marked = false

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
	survey_pylons.clear()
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
				hotspots.append({"id": "stove", "kind": "stove", "label": "Camp Stove & Workbench", "x": stove_x, "y": 0.0})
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
				hotspots.append({"id": "workbench_field", "kind": "workbench", "label": "Salvaged Field Workbench", "x": x + 5.2, "y": 0.0})
				hotspots.append({"id": "sled", "kind": "sled", "label": "Wrecked Sled (Ice Pick)", "x": cx, "y": 0.0})
			"specimen":
				z["label"] = "SPECIMEN TARP"
				hotspots.append({"id": "specimen", "kind": "specimen", "label": "Elder Thing Specimen", "x": cx, "y": 0.0})
				# Ice-Pick Mantle Glacial Ledge (y=2.20 requires Ice-Pick Ledge Mantle from ground)
				platforms.append({"id": "plat_specimen_ledge", "x0": x + 4.4, "x1": x + 11.6, "y": 2.20, "kind": "ice_shelf", "one_way": true})
				hotspots.append({
					"id": "upper_specimen_flares",
					"kind": "upper_flare",
					"label": "Surveyor Ice-Shelf Flares (Ice Pick)",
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

	# Apparatus puzzles go in last, into whatever floor space the zone has left
	# Each has a zone it belongs in; if that floor is full it moves to another ruin zone.
	var ruin_x0s: Array = []
	var anomaly_x0s: Array = []
	var gate_x0s: Array = []
	var mural_x0s: Array = []
	for pz in zones:
		var pz_type := String(pz["type"])
		if pz_type in ["mural", "anomaly", "gate"]:
			ruin_x0s.append(float(pz["x0"]))
		if pz_type == "anomaly":
			anomaly_x0s.append(float(pz["x0"]))
		elif pz_type == "gate":
			gate_x0s.append(float(pz["x0"]))
		elif pz_type == "mural":
			mural_x0s.push_front(float(pz["x0"])) # deepest mural hall first
	_place_puzzle("zann_shrine_0", "zann_pipe", "Five-Reed Elder Harmonic Pipe", gate_x0s + ruin_x0s, [5.4, 3.4, 7.2])
	_place_puzzle("sextant_anom", "gilman_sextant", "Non-Euclidean Survey Transit", anomaly_x0s + ruin_x0s, [10.6, 4.0, 12.2])
	_place_puzzle("yith_case_0", "yith_scroll", "Yithian Rustless Scroll-Case", mural_x0s + ruin_x0s, [11.4, 3.6, 12.6])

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
	current_surface = "snow"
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
	lamp_hooded = false
	unseen_cd = 0.0
	stealth_evades = 0
	dash_timer = 0.0
	dash_cd = 0.0
	swing_timer = 0.0
	swing_cd = 0.0
	throw_timer = 0.0
	hurt_timer = 0.0
	invuln = 0.0
	frost_buffer_timer = 0.0
	shoggoth_stun_max = 0.0
	hit_stop = 0.0
	shake = 0.0
	hit_flash = 0.0
	kills = 0
	bulkheads_sealed = 0

	gust_state = "calm"
	gust_timer = 11.0
	gust_intensity = 0.0
	sheltered_wind = false
	mirage_flash = 0.0
	mirage_timer = 4.2

	heat = 100.0
	sanity = 35.0 if is_mutator_active("shattered_mind") else 100.0
	insight = 0.0
	echo = 0.0
	battery = 100.0
	lamp_on = true
	flares = int(diff["start_flares"])
	thermite_flares = 0
	flasks = 0
	charges = 0
	flashbulbs = (3 if difficulty == "standard" else 2) + (1 if is_mutator_active("shattered_mind") else 0)
	camera_cd = 0.0
	camera_flash_timer = 0.0
	photos_taken.clear()
	has_pickaxe = false
	pick_tempered = false
	crafts_completed = 0
	has_specimen_notes = false

	murals_decoded.clear()
	crates_looted.clear()
	puzzle_locks.clear()
	elder_pacified = false
	assay_shield = false
	seams_revealed = false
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
	shoggoth_lash_windup = 0.0
	shoggoth_lash_active = 0.0
	shoggoth_lash_x = 0.0
	shoggoth_lash_y = 2.3
	shoggoth_recoil = 0.0
	shoggoth_stun_immunity = 0.0
	shoggoth_check_warn = 0.0
	shoggoth_was_hunting = false
	checkpoint_x = player_x
	tutorial_prompt_elapsed = 0.0
	tutorial_prompt_step_shown = tutorial_step
	shoggoth_lash_cd = 3.5
	catwalk_linger_timer = 0.0
	elder_clash_cd = 0.0
	creature_clashes = 0
	flare_flash_combos = 0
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
	mythos_puzzle_open = false
	trapezohedrons.clear()
	witch_portals.clear()
	fungal_patches.clear()
	haunter_manifest = 0.0
	innsmouth_fog_horn_active = false
	innsmouth_saved_state.clear()
	dunwich_saved_state.clear()
	lamp_steadied_timer = 0.0
	delayed_echoes.clear()
	phantom_blip_x = -1.0
	phantom_blip_timer = 0.0
	phantom_radio_freq = -1.0
	phantom_radio_text = ""
	hyperborea_mirage_zones.clear()
	stregoicavar_shadow_x = 28.0
	stregoicavar_eclipse_timer = 0.0
	shifted_mural_id = ""
	shifted_mural_redecoded = false
	_curio_synergies_granted.clear()
	if return_expedition_ngplus:
		upper_caches_marked = true
		add_journal_note("ngplus_foreshadow", "mural", "1932 RETURN EXPEDITION · ALTERED RELIEFS", "Second Expedition", "Phantom REC-4 bearings already mark upper caches across the plateau, and unfamiliar friezes of Hyperborean spires and a Hungarian black stone now crowd the Antarctic bas-reliefs.")
	apply_equipped_curio()
	run_start_msec = Time.get_ticks_msec()

	state_changed.emit()


func _finish_chapter_entry(ch: int, for_load: bool) -> void:
	tutorial_prompt_elapsed = 0.0
	tutorial_prompt_step_shown = tutorial_step
	if for_load:
		chapter_transition_timer = 0.0
	else:
		checkpoint_x = player_x
		chapter_entered.emit(ch)
	state_changed.emit()


func enter_subterranean_sea(for_load: bool = false) -> void:
	chapter = 2
	if not for_load:
		award_research_xp(ScholarRPGScript.XP_CHAPTER_COMPLETE, "Chapter I Cleared")
	escape_active = false
	escape_mode = ""
	gate_opened = false
	mural_rubbing_open = false
	star_lock_open = false
	mythos_puzzle_open = false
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
	survey_pylons.clear()
	crevasses.clear()
	windbreaks.clear()
	trapezohedrons.clear()
	witch_portals.clear()
	fungal_patches.clear()
	haunter_manifest = 0.0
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
		{"id": "workbench_sea", "kind": "workbench", "label": "Abyssal Field Workbench", "x": 12.6, "y": 0.0},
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
	var sea_x0s: Array = [0.0, ZONE_LEN, ZONE_LEN * 2.0, ZONE_LEN * 3.0]
	_place_puzzle("assay_sea_0", "geology_assay", "Innsmouth Gold-Alloy Deposit", sea_x0s, [6.4, 15.2])
	_place_puzzle("hydrophone_sea_0", "u29_hydrophone", "U-29 Brass Hydrophone Array", [ZONE_LEN] + sea_x0s, [5.6, 11.8, 12.8])

	player_x = 4.0
	player_y = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_dir = 1
	player_grounded = true
	active_platform_id = ""
	current_surface = "sea"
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
	shoggoth_lash_windup = 0.0
	shoggoth_lash_active = 0.0
	shoggoth_lash_cd = 3.5
	catwalk_linger_timer = 0.0
	echo = minf(echo, 35.0)
	heat = maxf(heat, 72.0)
	sanity = maxf(sanity, 58.0)
	battery = maxf(battery, 50.0)
	flares = maxi(flares, 2)
	flashbulbs = maxi(flashbulbs, 2)
	has_pickaxe = true

	add_journal_note(
		"chapter_2_sea",
		"mural",
		"CHAPTER II · THE SUBTERRANEAN SEA",
		"Act II",
		"Beyond the Five-Pointed Gate lies a vast subterranean ocean warmed by volcanic vents. Three unlit Elder Beacons line the pier—igniting all three may drive the Shoggoth back into the abyss."
	)
	_finish_chapter_entry(2, for_load)


func enter_violet_rim(for_load: bool = false) -> void:
	chapter = 3
	if not for_load:
		award_research_xp(ScholarRPGScript.XP_CHAPTER_COMPLETE, "Chapter II Cleared")
	escape_active = false
	escape_mode = ""
	gate_opened = false
	mural_rubbing_open = false
	star_lock_open = false
	mythos_puzzle_open = false
	aim_active = false
	aim_kind = ""
	chapter_transition_timer = 2.8

	zones = [
		{"index": 0, "type": "rim", "x0": 0.0, "x1": ZONE_LEN, "indoor": true, "label": "WESTERN ASCENT", "archetype": {}},
		{"index": 1, "type": "rim", "x0": ZONE_LEN, "x1": ZONE_LEN * 2.0, "indoor": true, "label": "SHATTERED SKY-BRIDGE", "archetype": {}},
		{"index": 2, "type": "rim", "x0": ZONE_LEN * 2.0, "x1": ZONE_LEN * 3.0, "indoor": true, "label": "PARAPET OF THE OLD ONES", "archetype": {}},
		{"index": 3, "type": "rim", "x0": ZONE_LEN * 3.0, "x1": ZONE_LEN * 4.0, "indoor": true, "label": "THE VIOLET SUMMIT", "archetype": {}},
	]
	world_len = ZONE_LEN * 4.0
	ruins_start_x = 0.0
	gate_x = world_len - 2.4

	alcoves = [
		{"x": ZONE_LEN + 2.8, "w": 2.8},
		{"x": ZONE_LEN * 2.0 + 14.2, "w": 2.8},
	]
	ice_walls.clear()
	secret_walls.clear()
	beacons.clear()
	crevasses.clear()
	windbreaks.clear()
	trapezohedrons.clear()
	witch_portals.clear()
	fungal_patches.clear()
	haunter_manifest = 0.0
	steam_vents = [
		{"x": ZONE_LEN + 8.4, "phase": 0.8, "cycle": 6.0, "telegraph": false, "erupting": false, "shog_seared_cd": 0.0},
		{"x": ZONE_LEN * 3.0 + 3.2, "phase": 3.4, "cycle": 6.0, "telegraph": false, "erupting": false, "shog_seared_cd": 0.0},
	]
	bulkheads = [
		{"id": "bulkhead_rim_0", "x": ZONE_LEN * 2.0 + 12.6, "lever_x": ZONE_LEN * 2.0 + 11.7, "closed": false, "timer": 0.0, "hp": 3.0, "broken": false, "drop_y": 0.0},
	]
	# Chapter III Multi-tier Broken Cyclopean Sky-Bridges & Ice-Pick Mantle Shafts
	platforms = [
		{"id": "plat_rim_stair_0", "x0": 9.8, "x1": 12.2, "y": 1.22, "kind": "stair_step", "one_way": true},
		{"id": "plat_rim_bridge_0", "x0": 11.8, "x1": ZONE_LEN + 7.4, "y": 2.35, "kind": "rim_skybridge", "one_way": true},
		{"id": "plat_rim_shaft_1", "x0": ZONE_LEN * 2.0 + 2.4, "x1": ZONE_LEN * 2.0 + 8.6, "y": 2.28, "kind": "rim_skybridge", "one_way": true},
		{"id": "plat_rim_stair_2", "x0": ZONE_LEN * 3.0 + 4.4, "x1": ZONE_LEN * 3.0 + 6.8, "y": 1.22, "kind": "stair_step", "one_way": true},
		{"id": "plat_rim_summit_2", "x0": ZONE_LEN * 3.0 + 6.4, "x1": ZONE_LEN * 3.0 + 13.8, "y": 2.32, "kind": "rim_skybridge", "one_way": true},
	]
	low_tunnels = [
		{"id": "tunnel_rim_0", "x0": ZONE_LEN * 2.0 + 4.4, "x1": ZONE_LEN * 2.0 + 7.2, "clearance": 1.15, "top_y": 2.28, "kind": "basalt_arch"},
	]
	survey_pylons = [
		{"x": ZONE_LEN + 4.6, "y": 2.35, "attuned": false},
		{"x": ZONE_LEN * 2.0 + 9.8, "y": 0.0, "attuned": false},
		{"x": ZONE_LEN * 3.0 + 11.8, "y": 2.32, "attuned": false},
	]
	hotspots = [
		{"id": "workbench_rim", "kind": "workbench", "label": "Astral Survey Workbench", "x": 7.4, "y": 0.0},
		{"id": "pickup_rim_flask", "kind": "flask", "label": "Kerosene Flask", "x": ZONE_LEN + 11.8, "y": 0.0},
		{"id": "lever_rim_0", "kind": "bulkhead_lever", "bulkhead_idx": 0, "label": "Drop Sky-Bridge Bulkhead", "x": ZONE_LEN * 2.0 + 11.7, "y": 0.0},
		{
			"id": "tablet_rim_upper",
			"kind": "elder_tablet",
			"label": "Obsidian Mirage Monolith",
			"title": "CHRONICLE OF THE WESTERN MIRAGE",
			"text": "Beyond this shattered rim rise nameless black pinnacles older than the Old Ones' first landing—where violet lightning refracts an alien sky.",
			"x": ZONE_LEN * 2.0 + 5.8,
			"y": 2.28,
		},
		{"id": "upper_rim_flares", "kind": "upper_flare", "label": "Summit Survey Flares", "x": ZONE_LEN * 3.0 + 8.4, "y": 2.32},
	]
	for i in range(survey_pylons.size()):
		hotspots.append({
			"id": "pylon_%d" % i,
			"kind": "pylon",
			"pylon_idx": i,
			"label": "Attune Astral Pylon %d" % (i + 1),
			"x": float(survey_pylons[i]["x"]),
			"y": float(survey_pylons[i]["y"]),
		})

	player_x = 4.0
	player_y = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_dir = 1
	player_grounded = true
	active_platform_id = ""
	current_surface = "basalt"
	drop_through_timer = 0.0
	drop_through_from_y = 0.0
	mantle_timer = 0.0
	in_low_tunnel = false
	slide_timer = 0.0
	air_dash_used = false
	gust_state = "calm"
	gust_intensity = 0.0
	mirage_flash = 0.85
	mirage_timer = 3.2
	shoggoth_x = world_len - 7.0
	shoggoth_state = "STALK"
	shoggoth_investigate_x = -1.0
	shoggoth_investigate_timer = 0.0
	shoggoth_windup = 0.0
	shoggoth_stun = 3.0
	shoggoth_lunge_cd = 6.0
	shoggoth_lunging = 0.0
	shoggoth_lash_windup = 0.0
	shoggoth_lash_active = 0.0
	shoggoth_lash_cd = 3.2
	catwalk_linger_timer = 0.0
	echo = minf(echo, 40.0)
	heat = maxf(heat, 76.0)
	sanity = maxf(sanity, 52.0)
	battery = maxf(battery, 55.0)
	flares = maxi(flares, 2)
	flashbulbs = maxi(flashbulbs, 2)
	has_pickaxe = true

	add_journal_note(
		"chapter_3_rim",
		"mural",
		"CHAPTER III · THE VIOLET RIM",
		"Act III",
		"Ascending the western basalt stair above the sunless sea reveals broken cyclopean sky-bridges facing a colossal black mountain range veiled in violet lightning. Attune all three Astral Survey Pylons along the rim to triangulate the forbidden horizon."
	)
	_finish_chapter_entry(3, for_load)


func get_world_date_label(ch: int = -1) -> String:
	var c := chapter if ch < 0 else ch
	match c:
		0:
			return "ARKHAM · OCTOBER 1931 · AUTUMN TERM"
		1:
			return "ROSS ISLAND · JANUARY 1931"
		2:
			return "SUBTERRANEAN SEA · FEBRUARY 1931"
		3:
			return "THE VIOLET RIM · FEBRUARY 1931"
		4:
			return "MISKATONIC UNIVERSITY · OCTOBER 1931"
		5:
			return "INNSMOUTH · OCTOBER 1931"
		6:
			return "DUNWICH VALLEY · OCTOBER 1931"
		7:
			return "COMMORIOM · HYPERBOREA"
		8:
			return "STREGOICAVAR · MIDSUMMER EVE"
		_:
			return "ARKHAM · 1931"


func get_chapter_location_label(ch: int = -1) -> String:
	var c := chapter if ch < 0 else ch
	match c:
		0:
			return "Miskatonic Campus"
		1:
			return "Ross Island"
		2:
			return "Subterranean Sea"
		3:
			return "The Violet Rim"
		4:
			return "Miskatonic Blackout"
		5:
			return "Innsmouth"
		6:
			return "Dunwich Valley"
		7:
			return "Commoriom"
		8:
			return "Stregoicavar"
		_:
			return "Miskatonic"


const CAMPUS_PREP_ORDER: Array[String] = [
	"armitage_folio", "wilmarth_notes", "faculty_kit", "gilman_battery",
	"darkroom_flash", "peaslee_glyph", "pabodie_blueprints", "arkham_charter",
]

const CAMPUS_PREP_LABELS: Dictionary = {
	"armitage_folio": "Armitage's Folio (+12 Insight)",
	"wilmarth_notes": "Wilmarth's Letters (Upper Caches Marked)",
	"faculty_kit": "Faculty Hearth Kit (+1 Flask, +1 Flare)",
	"gilman_battery": "Gilman's Coils (+15% Headlamp)",
	"darkroom_flash": "Darkroom Plates (+2 Flashbulbs)",
	"peaslee_glyph": "Peaslee's Rubbing (First Gate Glyph Known)",
	"pabodie_blueprints": "Pabodie's Drill Blueprints (+1 Blasting Charge)",
	"arkham_charter": "S.S. Arkham Charter (+1 Thermite Flare)",
}

## The three rooms of Chapter 0, in the order they join: Lounge <-> Library <-> Study.
const CAMPUS_ROOM_ORDER: Array[String] = ["lounge", "library", "study"]

const CAMPUS_ROOMS: Dictionary = {
	"study": {
		"type": "miskatonic_study", "len": 24.5, "name": "PROFESSOR'S STUDY", "label": "PROFESSOR'S STUDY · MISKATONIC",
		"door_name": "Professor's Study", "key": "campus_study", "tint": Color(0.24, 0.17, 0.11), "spawn_x": 12.6, "hearth_x": 3.6,
		"rug_x0": 4.9, "rug_x1": 19.9, "floor": "wood",
	},
	"library": {
		"type": "miskatonic_orne", "len": 27.0, "name": "ORNE MEMORIAL LIBRARY", "label": "ORNE MEMORIAL LIBRARY · MISKATONIC",
		"door_name": "Orne Memorial Library", "key": "campus_orne", "tint": Color(0.20, 0.17, 0.13), "spawn_x": 22.6, "hearth_x": -40.0,
		"rug_x0": 5.0, "rug_x1": 22.0, "floor": "flag",
	},
	"lounge": {
		"type": "miskatonic_lounge", "len": 24.0, "name": "FACULTY LOUNGE", "label": "FACULTY LOUNGE · MISKATONIC",
		"door_name": "Faculty Lounge", "key": "campus_lounge", "tint": Color(0.25, 0.16, 0.10), "spawn_x": 20.4, "hearth_x": 11.0,
		"rug_x0": 4.5, "rug_x1": 19.5, "floor": "wood",
	},
}


func get_campus_date_label() -> String:
	return CampusCorrespondence.format_campus_date(campus_day, campus_period)


func get_ready_letters() -> Array[String]:
	var ready: Array[String] = []
	for lid in CampusCorrespondence.LETTER_ORDER:
		if letters_sent.has(lid) and not bool(letters_received.get(lid, false)):
			if int(letters_sent[lid]) <= campus_day:
				ready.append(lid)
	return ready


func get_pending_letters() -> Array[String]:
	var pending: Array[String] = []
	for lid in CampusCorrespondence.LETTER_ORDER:
		if letters_sent.has(lid) and not bool(letters_received.get(lid, false)):
			if int(letters_sent[lid]) > campus_day:
				pending.append(lid)
	return pending


func advance_campus_time(periods: int = 1) -> Array[String]:
	var prev_ready := get_ready_letters()
	var total := campus_period + maxi(1, periods)
	campus_day += int(total / 3)
	campus_period = total % 3
	var now_ready := get_ready_letters()
	var newly_arrived: Array[String] = []
	for lid in now_ready:
		if not prev_ready.has(lid):
			newly_arrived.append(lid)
	var ev := CampusFaculty.get_calendar_event(campus_day, campus_period)
	if not ev.is_empty():
		var eid := String(ev["id"])
		if not has_campus_clue(eid):
			campus_clues[eid] = true
			add_journal_note("campus_" + eid, "log", String(ev["title"]), String(ev["tag"]), String(ev["body"]))
			toast_requested.emit(String(ev["toast"]), 3.4)
	state_changed.emit()
	return newly_arrived


func send_campus_letter(letter_id: String) -> bool:
	if not CampusCorrespondence.LETTERS.has(letter_id):
		return false
	if letters_sent.has(letter_id):
		return false
	var info: Dictionary = CampusCorrespondence.LETTERS[letter_id]
	var transit: int = int(info.get("transit_days", 1))
	letters_sent[letter_id] = campus_day + transit
	advance_campus_time(1)
	return true


func claim_campus_letter(letter_id: String) -> bool:
	if not CampusCorrespondence.LETTERS.has(letter_id):
		return false
	if not letters_sent.has(letter_id) or int(letters_sent[letter_id]) > campus_day:
		return false
	if bool(letters_received.get(letter_id, false)):
		return false
	letters_received[letter_id] = true
	var info: Dictionary = CampusCorrespondence.LETTERS[letter_id]
	add_journal_note(
		"letter_" + letter_id,
		"log",
		String(info["reply_title"]),
		String(info["reply_tag"]),
		String(info["journal_summary"])
	)
	state_changed.emit()
	return true


func toggle_campus_spec(spec_id: String) -> bool:
	if not CampusCorrespondence.SPECIALIZATIONS.has(spec_id):
		return false
	if bool(campus_specs.get(spec_id, false)):
		campus_specs.erase(spec_id)
		state_changed.emit()
		return true
	var active_count := 0
	for k in CampusCorrespondence.SPEC_ORDER:
		if bool(campus_specs.get(k, false)):
			active_count += 1
	if active_count >= 2:
		return false
	campus_specs[spec_id] = true
	state_changed.emit()
	return true


func get_campus_prep_summary() -> String:
	var items: Array[String] = []
	for k in CAMPUS_PREP_ORDER:
		if bool(campus_preps.get(k, false)):
			items.append("✓ " + String(CAMPUS_PREP_LABELS[k]))
	for lid in CampusCorrespondence.LETTER_ORDER:
		if bool(letters_received.get(lid, false)):
			items.append("✉ " + String(CampusCorrespondence.LETTERS[lid]["short"]))
	for sid in CampusCorrespondence.SPEC_ORDER:
		if bool(campus_specs.get(sid, false)):
			items.append("★ " + String(CampusCorrespondence.SPECIALIZATIONS[sid]["name"]))
	if equipped_curio != "none" and MiskatonicCurios.CATALOG.has(equipped_curio):
		items.append("✓ Curio: " + String(MiskatonicCurios.CATALOG[equipped_curio]["name"]))
	if items.is_empty():
		return "No preparations packed yet (try the Study desk, fireplace, pinboard, Orne Library, and Faculty Lounge)."
	return "PREPARATIONS READY (%d):\n" % items.size() + "   ·   ".join(items)


func apply_campus_preps() -> void:
	if bool(campus_preps.get("armitage_folio", false)):
		insight = minf(100.0, insight + 12.0)
	if bool(campus_preps.get("wilmarth_notes", false)):
		upper_caches_marked = true
	if bool(campus_preps.get("faculty_kit", false)):
		flasks = mini(4, flasks + 1)
		flares = mini(5, flares + 1)
	if bool(campus_preps.get("gilman_battery", false)):
		battery = minf(100.0, battery + 15.0)
	if bool(campus_preps.get("darkroom_flash", false)):
		flashbulbs = maxi(flashbulbs, mini(max_flashbulbs(), flashbulbs + 2))
	apply_department_perks()
	apply_companion_perks()
	if bool(campus_preps.get("peaslee_glyph", false)) and gate_code.size() > 0 and known_glyphs.size() > 0 and String(known_glyphs[0]) == "":
		known_glyphs[0] = String(gate_code[0])
	if bool(campus_preps.get("pabodie_blueprints", false)):
		charges += 1
	if bool(campus_preps.get("arkham_charter", false)):
		thermite_flares = maxi(thermite_flares, mini(4, thermite_flares + 1))
	# Apply boons from received 1931 correspondence
	if bool(letters_received.get("armitage_reagent", false)):
		thermite_flares = maxi(thermite_flares, mini(4, thermite_flares + 1))
		insight = minf(100.0, insight + 8.0)
	if bool(letters_received.get("wilmarth_cylinder", false)):
		upper_caches_marked = true
		insight = minf(100.0, insight + 6.0)
	if bool(letters_received.get("pabodie_schematics", false)):
		charges += 1
		battery = minf(100.0, battery + 10.0)
	if bool(letters_received.get("essex_innsmouth", false)):
		insight = minf(100.0, insight + 8.0)
	if bool(letters_received.get("uscg_devils_reef", false)):
		sonar_bonus_sec = maxf(sonar_bonus_sec, 4.0)
		flasks = maxi(flasks, mini(4, flasks + 1))
	if bool(letters_received.get("dunwich_parish", false)):
		flashbulbs = maxi(flashbulbs, mini(max_flashbulbs(), flashbulbs + 2))
		insight = minf(100.0, insight + 6.0)
	if bool(letters_received.get("circle_providence", false)):
		insight = minf(100.0, insight + 8.0)
	if bool(letters_received.get("circle_auburn", false)):
		flasks = maxi(flasks, mini(4, flasks + 1))
	if bool(letters_received.get("circle_cross_plains", false)):
		charges += 1
	# Apply selected Field Kit Specializations (up to 2)
	if bool(campus_specs.get("cartographer", false)):
		upper_caches_marked = true
		sonar_bonus_sec += 3.0
		insight = minf(100.0, insight + 10.0)
	if bool(campus_specs.get("chemist", false)):
		flares = maxi(flares, mini(5, flares + 1))
		thermite_flares = maxi(thermite_flares, mini(4, thermite_flares + 1))
	if bool(campus_specs.get("photographer", false)):
		flashbulbs = maxi(flashbulbs, mini(max_flashbulbs(), flashbulbs + 2))
		battery = minf(100.0, battery + 10.0)
	if bool(campus_specs.get("mountaineer", false)):
		flasks = maxi(flasks, mini(4, flasks + 1))
		charges += 1
	# Apply Weird Tales Triumvirate (Lovecraft, Smith, Howard) cross-citation boons
	for tid in WeirdTalesArchive.ENTRY_ORDER:
		if not bool(weird_tales_read.get(tid, false)):
			continue
		var entry: Dictionary = WeirdTalesArchive.ENTRIES[tid]
		var boon: Dictionary = entry.get("boon", {})
		if boon.has("insight"):
			insight = minf(100.0, insight + float(boon["insight"]))
		if boon.has("thermite_flares"):
			thermite_flares = maxi(thermite_flares, mini(4, thermite_flares + int(boon["thermite_flares"])))
		if boon.has("battery"):
			battery = minf(100.0, battery + float(boon["battery"]))
		if boon.has("flasks"):
			flasks = maxi(flasks, mini(4, flasks + int(boon["flasks"])))
		if boon.has("charges"):
			charges += int(boon["charges"])
		if boon.has("flashbulbs"):
			flashbulbs = maxi(flashbulbs, mini(max_flashbulbs(), flashbulbs + int(boon["flashbulbs"])))
	var tri := get_triumvirate_status()
	if bool(tri["complete"]):
		insight = minf(100.0, insight + 10.0)
		thermite_flares = maxi(thermite_flares, mini(4, thermite_flares + 1))
		flasks = maxi(flasks, mini(4, flasks + 1))
		charges += 1
	# Apply Faculty consultation boons (Phase 5)
	if bool(faculty_spoken.get("armitage", false)):
		insight = minf(100.0, insight + 5.0)
	if bool(faculty_spoken.get("wilmarth", false)):
		insight = minf(100.0, insight + 5.0)
	if bool(faculty_spoken.get("pabodie", false)):
		battery = minf(100.0, battery + 10.0)
	# Apply Multi-Room Campus Deductions (Depth Track 3)
	for ded in get_campus_deductions():
		if ded.has("insight"):
			insight = minf(100.0, insight + float(ded["insight"]))
		if ded.has("flasks"):
			flasks = maxi(flasks, mini(4, flasks + int(ded["flasks"])))
		if ded.has("flashbulbs"):
			flashbulbs = maxi(flashbulbs, mini(max_flashbulbs(), flashbulbs + int(ded["flashbulbs"])))
	# Apply Earned Scholarly Traits (Depth Track 4)
	for tr in get_earned_traits():
		if String(tr["id"]) == "triumvirate_scholar":
			insight = minf(100.0, insight + 8.0)


func get_campus_deductions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if has_campus_clue("telegram_read") and bool(campus_preps.get("armitage_folio", false)):
		out.append({"id": "five_pointed_check", "name": "Five-Pointed Cross-Check", "desc": "Study Telegram + Orne Folio (+10 Insight)", "insight": 10.0})
	if has_campus_clue("innsmouth_catalog_19") and has_campus_clue("innsmouth_reef_clipping"):
		out.append({"id": "coastal_convergence", "name": "Coastal Convergence", "desc": "Orne Drawer #19 + Lounge Clipping (+1 Flask)", "flasks": 1})
	if bool(get_triumvirate_status()["complete"]) and has_campus_clue("advertiser_read"):
		out.append({"id": "triumvirate_synthesis", "name": "Triumvirate Synthesis", "desc": "Weird Tales Triumvirate + Arkham Advertiser (+2 Flashbulbs)", "flashbulbs": 2})
	return out


func get_earned_traits() -> Array[Dictionary]:
	var traits: Array[Dictionary] = []
	var arch := load_archive()
	var total_kills := int(arch.get("kills", 0)) + kills
	var cleared_n := (arch.get("endings", []) as Array).size()
	if total_kills >= 3:
		traits.append({"id": "steady_hand", "name": "Steady Hand", "desc": "Proven in field encounters (3+ threats repelled)."})
	if stealth_evades >= 3:
		traits.append({"id": "quiet_step", "name": "Quiet Step", "desc": "10% quieter acoustic Echo from practiced evasion."})
	if cleared_n >= 3:
		traits.append({"id": "triumvirate_scholar", "name": "Triumvirate Scholar", "desc": "+8 Starting Insight from 3+ archived expedition endings."})
	return traits


func consult_faculty(colleague_id: String) -> Dictionary:
	var cleared: Array = load_archive().get("endings", [])
	var dlg := CampusFaculty.get_dialogue(colleague_id, campus_day, letters_received, get_triumvirate_status(), get_innsmouth_dossier_status(), cleared)
	if dlg.is_empty():
		return {}
	var first_time := not bool(faculty_spoken.get(colleague_id, false))
	faculty_spoken[colleague_id] = true
	add_journal_note("faculty_" + colleague_id, "log", String(dlg["note_title"]), String(dlg["tag"]), String(dlg["body"]))
	state_changed.emit()
	dlg["first_time"] = first_time
	return dlg


func read_weird_tale(tid: String) -> bool:
	if not WeirdTalesArchive.ENTRIES.has(tid):
		return false
	var first_time := not bool(weird_tales_read.get(tid, false))
	weird_tales_read[tid] = true
	var e: Dictionary = WeirdTalesArchive.ENTRIES[tid]
	var note_body := "%s (%s)\n\n%s\n\n%s\n\nPrimary Source: %s\nField Boon: %s" % [
		String(e["author_name"]),
		String(e["publication"]),
		String(e["excerpt"]),
		String(e["margin_note"]),
		String(e["url"]),
		String(e["boon_label"]),
	]
	add_journal_note("wt_" + tid, "log", "WEIRD TALES · " + String(e["title"]).to_upper(), String(e["author_name"]), note_body)
	state_changed.emit()
	return first_time


func get_triumvirate_status() -> Dictionary:
	var authors_hit := {"lovecraft": false, "smith": false, "howard": false}
	var count := 0
	for tid in WeirdTalesArchive.ENTRY_ORDER:
		if bool(weird_tales_read.get(tid, false)):
			count += 1
			var a := String(WeirdTalesArchive.ENTRIES[tid]["author"])
			authors_hit[a] = true
	var complete := bool(authors_hit["lovecraft"]) and bool(authors_hit["smith"]) and bool(authors_hit["howard"])
	return {
		"lovecraft": bool(authors_hit["lovecraft"]),
		"smith": bool(authors_hit["smith"]),
		"howard": bool(authors_hit["howard"]),
		"count": count,
		"complete": complete,
	}


func has_eibon_frost_ward() -> bool:
	return bool(letters_received.get("circle_auburn", false)) or equipped_curio == "eibon_seal" or secondary_curio == "eibon_seal"


func has_black_stone_resonance() -> bool:
	return bool(letters_received.get("circle_cross_plains", false)) or equipped_curio == "black_stone_shard" or secondary_curio == "black_stone_shard"


## What the Professor is walking on at (x, z) in the current campus room: the wool runner ("rug"),
## oak boards or parquet ("wood"), or the library's stone flags ("flag").
func campus_surface_at(x: float, z: float = 0.0) -> String:
	var info: Dictionary = CAMPUS_ROOMS.get(campus_room, CAMPUS_ROOMS["study"])
	if absf(z) <= 0.85 and x >= float(info["rug_x0"]) and x <= float(info["rug_x1"]):
		return "rug"
	return String(info["floor"])


func has_campus_clue(key: String) -> bool:
	return bool(campus_clues.get(key, false))


func _campus_hotspots(room: String) -> Array:
	match room:
		"library":
			return [
				{"id": "campus_door_lounge", "kind": "campus_door", "to": "lounge", "label": "Door · Faculty Lounge", "x": 1.9, "y": 0.0},
				{"id": "campus_restricted_cage", "kind": "campus_restricted_cage", "label": "Restricted Stacks · Dr. Armitage's Cage", "x": 4.6, "y": 0.0},
				{"id": "campus_armitage_lectern", "kind": "campus_armitage_lectern", "label": "Dr. Armitage's Locked Lectern", "x": 7.7, "y": 0.0},
				{"id": "campus_stacks", "kind": "campus_stacks", "label": "Open Stacks · History & Geology", "x": 12.4, "y": 0.0},
				{"id": "campus_peaslee_archive", "kind": "campus_peaslee_archive", "label": "Reading Table · Peaslee's Archive", "x": 17.2, "y": 0.0},
				{"id": "campus_card_catalog", "kind": "campus_card_catalog", "label": "Brass Card Catalogue", "x": 21.4, "y": 0.0},
				{"id": "campus_door_study", "kind": "campus_door", "to": "study", "label": "Door · Professor's Study", "x": 24.6, "y": 0.0},
			]
		"lounge":
			return [
				{"id": "campus_portraits", "kind": "campus_portraits", "label": "Faculty Portraits", "x": 2.6, "y": 0.0},
				{"id": "campus_gramophone", "kind": "campus_gramophone", "label": "Brass Gramophone", "x": 4.9, "y": 0.0},
				{"id": "campus_dispatches", "kind": "campus_dispatches", "label": "Chesterfield · Colleagues' Dispatches", "x": 7.6, "y": 0.0},
				{"id": "campus_lounge_hearth", "kind": "campus_lounge_hearth", "label": "Stone Hearth", "x": 11.0, "y": 0.0},
				{"id": "campus_chess_nook", "kind": "campus_chess_nook", "label": "Chess Table · Arkham Advertiser", "x": 15.4, "y": 0.0},
				{"id": "campus_tea_sideboard", "kind": "campus_tea_sideboard", "label": "Sideboard · Tea & Coffee", "x": 18.9, "y": 0.0},
				{"id": "campus_door_library", "kind": "campus_door", "to": "library", "label": "Door · Orne Memorial Library", "x": 22.1, "y": 0.0},
			]
	return [
		{"id": "campus_faculty_hearth", "kind": "campus_faculty_hearth", "label": "Study Fireplace · Dyer & Pabodie's Field Pack", "x": 3.6, "y": 0.0},
		{"id": "campus_museum_cabinet", "kind": "museum_cabinet", "label": "Built-In Curio Vitrine", "x": 7.2, "y": 0.0},
		{"id": "campus_door_library", "kind": "campus_door", "to": "library", "label": "Door · Orne Memorial Library", "x": 10.2, "y": 0.0},
		{"id": "campus_casebook", "kind": "casebook_desk", "label": "Oak Desk · Autumn Term Casebook", "x": 13.4, "y": 0.0},
		{"id": "campus_lead_antarctica", "kind": "lead_antarctica", "label": "Prof. Lake's Telegram & Shortwave", "x": 16.0, "y": 0.0},
		{"id": "campus_noticeboard", "kind": "campus_noticeboard", "label": "Study Pinboard · Gazette & Camera Kit", "x": 18.4, "y": 0.0},
		{"id": "campus_lead_blackout", "kind": "lead_arkham_blackout", "label": "Humming Antarctic Crate", "x": 20.6, "y": 0.0},
		{"id": "campus_gate", "kind": "campus_gate", "label": "Study Door · Depart Miskatonic", "x": 22.6, "y": 0.0},
	]


## Lays out one campus room: its length, single zone and hotspots. Nothing else changes.
func _set_campus_room(room: String) -> void:
	if not CAMPUS_ROOMS.has(room):
		room = "study"
	campus_room = room
	var info: Dictionary = CAMPUS_ROOMS[room]
	var notes: Dictionary = {
		"study": "Rain taps softly against my study's leaded window. A freshly decoded wire from Prof. Lake's Antarctic party rests beside the shortwave set.",
		"library": "Rain runs down the lancet windows of the Orne Library. Somewhere above, a timber settles and a page turns.",
		"lounge": "The Faculty Lounge fire roars against the October damp. Somebody has left the Arkham Advertiser open by the chessboard.",
	}
	world_len = float(info["len"])
	zones = [
		{
			"index": 0,
			"type": String(info["type"]),
			"x0": 0.0,
			"x1": world_len,
			"indoor": true,
			"label": String(info["label"]),
			"archetype": {"key": String(info["key"]), "name": String(info["name"]), "tint": info["tint"], "icicle_mul": 0.0, "heat_mul": 0.0, "note": String(notes[room])},
		},
	]
	ruins_start_x = world_len + 10.0
	stove_x = float(info["hearth_x"])
	gate_x = 22.6 if room == "study" else world_len + 40.0
	hotspots = _campus_hotspots(room)
	shoggoth_x = world_len - 1.5


## Walk through a door into another campus room; the Professor arrives beside the door he came through.
func enter_campus_room(room: String, from_room: String = "") -> void:
	if chapter != 0 or not CAMPUS_ROOMS.has(room):
		return
	if from_room == "":
		from_room = campus_room
	_set_campus_room(room)
	player_x = float(CAMPUS_ROOMS[room]["spawn_x"])
	for h in hotspots:
		if String(h.get("kind", "")) == "campus_door" and String(h.get("to", "")) == from_room:
			player_x = float(h["x"])
	player_y = 0.0
	player_z = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_vz = 0.0
	player_grounded = true
	visited_campus_rooms[room] = true
	campus_room_entered.emit(room)
	state_changed.emit()


## The hotspot kind and room where the next open campus lead continues, or {} when every lead is closed.
func next_campus_lead() -> Dictionary:
	if not has_campus_clue("telegram_read"):
		return {"room": "study", "kind": "lead_antarctica", "text": "Read Prof. Lake's telegram by the shortwave"}
	if not bool(campus_preps.get("armitage_folio", false)):
		if not has_campus_clue("call_slip"):
			return {"room": "library", "kind": "campus_card_catalog", "text": "Check the Library card catalogue for Lake's fossils"}
		if not has_campus_clue("cage_key"):
			return {"room": "library", "kind": "campus_armitage_lectern", "text": "Show the call slip at Dr. Armitage's lectern"}
		return {"room": "library", "kind": "campus_restricted_cage", "text": "Unlock the Restricted Stacks with Armitage's key"}
	if not bool(campus_preps.get("peaslee_glyph", false)):
		return {"room": "library", "kind": "campus_peaslee_archive", "text": "Study Peaslee's archive at the reading table"}
	if not (bool(campus_preps.get("wilmarth_notes", false)) and bool(campus_preps.get("pabodie_blueprints", false)) and bool(campus_preps.get("arkham_charter", false))):
		return {"room": "lounge", "kind": "campus_dispatches", "text": "Read colleagues' dispatches in the Faculty Lounge"}
	if not bool(campus_preps.get("faculty_kit", false)):
		return {"room": "study", "kind": "campus_faculty_hearth", "text": "Take the field pack by the Study fireplace"}
	if not bool(campus_preps.get("gilman_battery", false)):
		return {"room": "study", "kind": "campus_noticeboard", "text": "Check the Study pinboard for Gazette & camera"}
	return {}


## Where to walk in the current room to follow a lead that continues in `room`: the hotspot itself, or the door toward it.
func campus_lead_x(room: String, kind: String) -> float:
	if room == campus_room:
		return _objective_x(kind)
	var here := CAMPUS_ROOM_ORDER.find(campus_room)
	var there := CAMPUS_ROOM_ORDER.find(room)
	if here < 0 or there < 0:
		return -1.0
	var via: String = CAMPUS_ROOM_ORDER[here + (1 if there > here else -1)]
	for h in hotspots:
		if String(h.get("kind", "")) == "campus_door" and String(h.get("to", "")) == via:
			return float(h["x"])
	return -1.0


## The Investigation Notes shown on the Journal's Caseboard: one entry per lead, with its steps.
func get_campus_caseboard() -> Array[Dictionary]:
	var p := campus_preps
	var board: Array[Dictionary] = []
	board.append({
		"title": "LAKE'S SILENCE", "room": "Professor's Study",
		"prep_tag": "START HERE · Primary Antarctic Lead",
		"summary": "The Ross Island wireless went dead mid-sentence. The S.S. Arkham waits at Pier 4.",
		"steps": [
			{"text": "Read Prof. Lake's last telegram at the shortwave set", "done": has_campus_clue("telegram_read")},
			{"text": "Depart from the Study door when your preparations are packed", "done": false, "open_ended": true},
		],
	})
	board.append({
		"title": "THE RESTRICTED STACKS", "room": "Orne Memorial Library",
		"prep_tag": "OPTIONAL PREP · +12 Insight (+10 Cross-Check)",
		"summary": "Lake's five-pointed fossils match something Dr. Armitage keeps under lock and key.",
		"steps": [
			{"text": "Find the reference in the brass card catalogue", "done": has_campus_clue("call_slip")},
			{"text": "Present the call slip at Dr. Armitage's lectern", "done": has_campus_clue("cage_key")},
			{"text": "Unlock the cage and consult the Pnakotic folio", "done": bool(p.get("armitage_folio", false))},
		],
	})
	board.append({
		"title": "PEASLEE'S ARCHIVE", "room": "Orne Memorial Library",
		"prep_tag": "OPTIONAL PREP · Reveals First Gate Glyph",
		"summary": "Prof. Peaslee's Australian rubbings show the same curvilinear script as Lake's sketches.",
		"steps": [
			{"text": "Compare the rubbings at the reading table", "done": bool(p.get("peaslee_glyph", false))},
		],
	})
	board.append({
		"title": "COLLEAGUES' DISPATCHES", "room": "Faculty Lounge",
		"prep_tag": "OPTIONAL PREP · +1 Charge, +1 Thermite, Marks Caches",
		"summary": "Three colleagues left papers for you by the Chesterfield.",
		"steps": [
			{"text": "Pabodie's drill blueprints", "done": bool(p.get("pabodie_blueprints", false))},
			{"text": "Wilmarth's Vermont notes", "done": bool(p.get("wilmarth_notes", false))},
			{"text": "The S.S. Arkham charter", "done": bool(p.get("arkham_charter", false))},
		],
	})
	board.append({
		"title": "FIELD PROVISIONS", "room": "Professor's Study",
		"prep_tag": "OPTIONAL PREP · +1 Flask, +1 Flare, +15% Lamp, +2 Bulbs",
		"summary": "What you can carry south from your own study.",
		"steps": [
			{"text": "Dyer & Pabodie's pack by the fireplace", "done": bool(p.get("faculty_kit", false))},
			{"text": "Gazette lead, dry-cell and flashbulbs at the pinboard", "done": bool(p.get("gilman_battery", false))},
		],
	})
	board.append({
		"title": "THE HUMMING CRATE", "room": "Professor's Study",
		"prep_tag": "OPTIONAL PREP · Ross Island Specimen Clue",
		"summary": "A Ross Island specimen crate thrums at 38 Hz beside your door. Opening it will not be quiet.",
		"steps": [
			{"text": "Examine the crate", "done": has_campus_clue("crate_inspected")},
		],
	})
	var corr_steps: Array = []
	for lid in CampusCorrespondence.LETTER_ORDER:
		var linfo: Dictionary = CampusCorrespondence.LETTERS[lid]
		var txt := String(linfo["short"])
		var is_done := bool(letters_received.get(lid, false))
		if is_done:
			txt += " — reply filed"
		elif letters_sent.has(lid):
			var arr_d := int(letters_sent[lid])
			if arr_d <= campus_day:
				txt += " — REPLY WAITING AT DESK"
			else:
				txt += " — posted (arrives Oct %d)" % (CampusCorrespondence.START_OCT_DAY + arr_d)
		else:
			txt += " — write at Study Desk"
		corr_steps.append({"text": txt, "done": is_done})
	board.append({
		"title": "CORRESPONDENCE & RECORDS", "room": "Study Oak Desk · " + get_campus_date_label(),
		"prep_tag": "OPTIONAL PREP · Faculty Replies & Field Boons",
		"summary": "Write formal Miskatonic inquiries at your oak desk, pass time by the hearth, and collect replies in your mail tray.",
		"steps": corr_steps,
	})
	var innsmouth := get_innsmouth_dossier_status()
	if int(innsmouth["found"]) >= 1:
		board.append({
			"title": "THE INNSMOUTH COACH · COASTAL DOSSIER",
			"room": "Orne Library & Faculty Lounge",
			"prep_tag": "OPTIONAL LEAD · Unlocks Innsmouth Route (Ch. V)",
			"summary": "Corroborate coastal records to unlock the Newburyport-Innsmouth motor coach route (Expedition #5).",
			"steps": [
				{"text": "Pull Orne Card Catalogue Drawer #19 (1846 Harbor Survey)", "done": bool(innsmouth["catalog"])},
				{"text": "Inspect the Devil's Reef Coast Guard clipping in the Faculty Lounge", "done": bool(innsmouth["clipping"])},
				{"text": "Receive the Essex County Registry reply at your Study Desk", "done": bool(innsmouth["registry"])},
			],
			"status": "CLOSED" if bool(innsmouth["unlocked"]) else "IN HAND",
		})
	var tri := get_triumvirate_status()
	if int(tri["count"]) >= 1:
		board.append({
			"title": "THE WEIRD TALES CROSS-CITATIONS",
			"room": "Faculty Lounge Pulp Stack",
			"summary": "Cross-reference published stories by Lovecraft, Clark Ashton Smith, and Robert E. Howard against Miskatonic's restricted holdings for the Triumvirate Deduction Bonus.",
			"steps": [
				{"text": "H. P. Lovecraft (Providence, RI) — Necronomicon & Cyclopean geometry", "done": bool(tri["lovecraft"])},
				{"text": "Clark Ashton Smith (Auburn, CA) — Book of Eibon & Hyperborea", "done": bool(tri["smith"])},
				{"text": "Robert E. Howard (Cross Plains, TX) — Unausprechlichen Kulten & Black Stone", "done": bool(tri["howard"])},
			],
			"status": "CLOSED" if bool(tri["complete"]) else "IN HAND",
		})
	for lead in board:
		if lead.has("status"):
			continue
		var done_n := 0
		var need_n := 0
		for st in lead["steps"]:
			if bool(st.get("open_ended", false)):
				continue
			need_n += 1
			if bool(st["done"]):
				done_n += 1
		lead["status"] = "CLOSED" if done_n == need_n else ("IN HAND" if done_n > 0 else "OPEN")
	return board


func get_innsmouth_dossier_status() -> Dictionary:
	var has_cat := has_campus_clue("innsmouth_catalog_19")
	var has_clip := has_campus_clue("innsmouth_reef_clipping")
	var has_reg := bool(letters_received.get("essex_innsmouth", false))
	var found := (1 if has_cat else 0) + (1 if has_clip else 0) + (1 if has_reg else 0)
	return {
		"catalog": has_cat,
		"clipping": has_clip,
		"registry": has_reg,
		"found": found,
		"unlocked": found >= 2,
	}


## as_backdrop: build the Study behind the title screen without starting a run
## (so nothing is saved and no play input is taken until a term begins).
func enter_miskatonic_campus(as_backdrop: bool = false, for_load: bool = false) -> void:
	chapter = 0
	escape_active = false
	escape_mode = ""
	gate_opened = false
	mural_rubbing_open = false
	star_lock_open = false
	mythos_puzzle_open = false
	aim_active = false
	aim_kind = ""
	chapter_transition_timer = 2.4

	_set_campus_room("study")
	visited_campus_rooms = {"study": true}

	alcoves.clear()
	ice_walls.clear()
	secret_walls.clear()
	survey_pylons.clear()
	crevasses.clear()
	windbreaks.clear()
	steam_vents.clear()
	trapezohedrons.clear()
	witch_portals.clear()
	fungal_patches.clear()
	haunter_manifest = 0.0
	bulkheads.clear()
	beacons.clear()
	low_tunnels.clear()
	platforms.clear()
	player_x = 12.6
	player_y = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_dir = 1
	player_grounded = true
	active_platform_id = ""
	current_surface = "basalt"
	drop_through_timer = 0.0
	drop_through_from_y = 0.0
	mantle_timer = 0.0
	in_low_tunnel = false
	slide_timer = 0.0
	air_dash_used = false
	gust_state = "calm"
	gust_intensity = 0.0
	mirage_flash = 0.0
	shoggoth_x = world_len - 1.5
	shoggoth_state = "STALK"
	shoggoth_stun = 99.0
	shoggoth_windup = 0.0
	shoggoth_lunging = 0.0
	shoggoth_lash_windup = 0.0
	shoggoth_lash_active = 0.0
	catwalk_linger_timer = 0.0
	heat = 100.0
	sanity = 100.0
	battery = 100.0
	echo = 0.0
	lamp_on = true
	started = not as_backdrop
	ended = false
	apply_equipped_curio()

	add_journal_note(
		"campus_autumn_1931",
		"log",
		"AUTUMN TERM · PROFESSOR'S STUDY",
		"History Dept.",
		"In your oak-paneled study in History Hall, two urgent leads await: Prof. Lake's wireless telegram from Ross Island, and a humming Antarctic specimen crate set beside your door. The Orne Library and the Faculty Lounge are a door away."
	)
	_finish_chapter_entry(0, for_load)


func enter_miskatonic_university(for_load: bool = false) -> void:
	chapter = 4
	escape_active = false
	escape_mode = ""
	gate_opened = false
	mural_rubbing_open = false
	star_lock_open = false
	mythos_puzzle_open = false
	aim_active = false
	aim_kind = ""
	chapter_transition_timer = 2.8

	zones = [
		{
			"index": 0,
			"type": "miskatonic_geology",
			"x0": 0.0,
			"x1": ZONE_LEN,
			"indoor": true,
			"label": "GEOLOGY HALL & MUSEUM",
			"archetype": {"key": "geology", "name": "GEOLOGY HALL", "tint": Color(0.22, 0.17, 0.12), "icicle_mul": 1.4, "heat_mul": 0.25, "note": "Storm blackout across campus—the Antarctic crates in Special Collections are humming."},
		},
		{
			"index": 1,
			"type": "miskatonic_library",
			"x0": ZONE_LEN,
			"x1": ZONE_LEN * 2.0,
			"indoor": true,
			"label": "ORNE MEMORIAL LIBRARY",
			"archetype": {"key": "library", "name": "ORNE STACKS", "tint": Color(0.20, 0.16, 0.11), "icicle_mul": 1.4, "heat_mul": 0.25, "note": "Cast-iron bookstack catwalks—Dr. Armitage's Restricted Ward lies ahead."},
		},
		{
			"index": 2,
			"type": "miskatonic_physics",
			"x0": ZONE_LEN * 2.0,
			"x1": ZONE_LEN * 3.0,
			"indoor": true,
			"label": "PHYSICS WING & GILMAN RAFTERS",
			"archetype": {"key": "physics", "name": "PHYSICS WING", "tint": Color(0.18, 0.14, 0.26), "icicle_mul": 1.4, "heat_mul": 0.30, "note": "Tillinghast's resonators flicker in the rafters above a burst steam main."},
		},
		{
			"index": 3,
			"type": "miskatonic_folklore",
			"x0": ZONE_LEN * 3.0,
			"x1": ZONE_LEN * 4.0,
			"indoor": true,
			"label": "WILMARTH FOLKLORE ARCHIVE",
			"archetype": {"key": "folklore", "name": "FOLKLORE ARCHIVE", "tint": Color(0.14, 0.24, 0.26), "icicle_mul": 1.4, "heat_mul": 0.25, "note": "Wax-cylinder phonographs spin in the dark beneath the leaded skylight."},
		},
		{
			"index": 4,
			"type": "miskatonic_catacombs",
			"x0": ZONE_LEN * 4.0,
			"x1": ZONE_LEN * 5.0,
			"indoor": true,
			"label": "ARKHAM CATACOMBS · 6,000-STEP WELL",
			"archetype": {"key": "catacombs", "name": "ARKHAM CATACOMBS", "tint": Color(0.12, 0.20, 0.18), "icicle_mul": 1.2, "heat_mul": 0.75, "note": "Seventeenth-century foundations opening onto a bottomless Antarctic conduit."},
		},
	]
	world_len = ZONE_LEN * 5.0
	ruins_start_x = 0.0
	stove_x = 3.8
	gate_x = world_len - 2.6

	alcoves = [
		{"x": 11.4, "w": 2.6},
		{"x": ZONE_LEN + 3.6, "w": 2.6},
		{"x": ZONE_LEN * 2.0 + 12.2, "w": 2.6},
		{"x": ZONE_LEN * 3.0 + 3.8, "w": 2.6},
		{"x": ZONE_LEN * 4.0 + 4.0, "w": 2.6},
	]
	ice_walls.clear()
	secret_walls.clear()
	survey_pylons.clear()
	crevasses.clear()
	windbreaks.clear()
	steam_vents = [
		{"x": ZONE_LEN * 2.0 + 7.6, "phase": 0.6, "cycle": 6.4, "telegraph": false, "erupting": false, "shog_seared_cd": 0.0},
		{"x": ZONE_LEN * 4.0 + 7.2, "phase": 3.4, "cycle": 6.2, "telegraph": false, "erupting": false, "shog_seared_cd": 0.0},
	]
	trapezohedrons = [
		{"id": "trap_mu_geology", "x": 12.2, "active": true},
	]
	witch_portals = [
		{"id": "witch_mu_physics", "x": ZONE_LEN * 2.0 + 2.4, "y_low": 0.0, "y_high": 2.35, "active": true},
	]
	fungal_patches = [
		{"id": "mold_mu_catacomb", "x": ZONE_LEN * 4.0 + 3.6, "w": 2.4, "purged": false},
	]
	haunter_manifest = 0.0
	bulkheads = [
		{"id": "bulkhead_mu_0", "x": ZONE_LEN + 14.4, "lever_x": ZONE_LEN + 13.5, "closed": false, "timer": 0.0, "hp": 3.5, "broken": false, "drop_y": 0.0},
		{"id": "bulkhead_mu_1", "x": ZONE_LEN * 3.0 + 14.4, "lever_x": ZONE_LEN * 3.0 + 13.5, "closed": false, "timer": 0.0, "hp": 3.5, "broken": false, "drop_y": 0.0},
	]
	# Three Campus Wards across Orne Memorial Library, Physics Wing, and the Arkham Catacombs
	beacons = [
		{"x": ZONE_LEN + 11.2, "lit": false},
		{"x": ZONE_LEN * 2.0 + 10.6, "lit": false},
		{"x": ZONE_LEN * 4.0 + 11.8, "lit": false},
	]
	platforms = [
		{"id": "plat_mu_stair_0", "x0": 4.8, "x1": 6.8, "y": 1.22, "kind": "stair_step", "one_way": true},
		{"id": "plat_mu_museum_0", "x0": 6.6, "x1": 13.8, "y": 2.30, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_mu_stair_1", "x0": ZONE_LEN + 1.4, "x1": ZONE_LEN + 3.8, "y": 1.22, "kind": "stair_step", "one_way": true},
		{"id": "plat_mu_stacks_1", "x0": ZONE_LEN + 3.5, "x1": ZONE_LEN + 13.2, "y": 2.35, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_mu_rafters_2", "x0": ZONE_LEN * 2.0 + 2.8, "x1": ZONE_LEN * 2.0 + 12.4, "y": 2.35, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_mu_skylight_3", "x0": ZONE_LEN * 3.0 + 3.2, "x1": ZONE_LEN * 3.0 + 12.6, "y": 2.32, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_mu_well_4", "x0": ZONE_LEN * 4.0 + 2.8, "x1": ZONE_LEN * 4.0 + 10.6, "y": 2.28, "kind": "basalt_catwalk", "one_way": true},
	]
	low_tunnels = [
		{"id": "tunnel_mu_dumbwaiter", "x0": ZONE_LEN + 6.4, "x1": ZONE_LEN + 9.2, "clearance": 1.15, "top_y": 2.35, "kind": "miskatonic_shaft"},
		{"id": "tunnel_mu_attic", "x0": ZONE_LEN * 2.0 + 5.6, "x1": ZONE_LEN * 2.0 + 8.8, "clearance": 1.15, "top_y": 2.35, "kind": "miskatonic_shaft"},
	]
	hotspots = [
		{"id": "stove_mu", "kind": "stove", "label": "Geology Lab Burner & Save", "x": stove_x, "y": 0.0},
		{"id": "museum_cabinet_mu", "kind": "museum_cabinet", "label": "Special Collections Curio Cabinet", "x": 6.2, "y": 0.0},
		{"id": "workbench_mu", "kind": "workbench", "label": "Geology Hall Workbench", "x": 8.6, "y": 0.0},
		{"id": "crate_mu_0", "kind": "crate", "label": "Special Collections Crate", "x": 14.0, "y": 0.0},
		{"id": "puz_mu_yith", "kind": "yith_scroll", "label": "Peaslee's Yithian Scroll-Case", "x": ZONE_LEN + 5.0, "y": 0.0},
		{"id": "lever_mu_0", "kind": "bulkhead_lever", "bulkhead_idx": 0, "label": "Drop Library Fire Door", "x": ZONE_LEN + 13.5, "y": 0.0},
		{"id": "witch_fold_low", "kind": "witch_fold", "target_y": 2.35, "target_x": ZONE_LEN * 2.0 + 3.4, "label": "Step Into 37° Corner Fold (Up)", "x": ZONE_LEN * 2.0 + 2.4, "y": 0.0},
		{"id": "witch_fold_high", "kind": "witch_fold", "target_y": 0.0, "target_x": ZONE_LEN * 2.0 + 2.4, "label": "Step Into 143° Corner Fold (Down)", "x": ZONE_LEN * 2.0 + 3.4, "y": 2.35},
		{"id": "pickup_mu_flask", "kind": "flask", "label": "Lab Kerosene Flask", "x": ZONE_LEN * 2.0 + 4.8, "y": 0.0},
		{"id": "puz_mu_sextant", "kind": "gilman_sextant", "label": "Gilman's Rafters Sextant", "x": ZONE_LEN * 2.0 + 9.0, "y": 2.35},
		{"id": "lever_mu_1", "kind": "bulkhead_lever", "bulkhead_idx": 1, "label": "Drop Archive Fire Door", "x": ZONE_LEN * 3.0 + 13.5, "y": 0.0},
		{"id": "upper_mu_museum", "kind": "elder_tablet", "label": "Antarctic Specimen Ledger", "title": "MISKATONIC MUSEUM · ACCESSION 1931-B", "text": "Crated basalt fragments from Ross Island began resonating at 38 Hz the moment the autumn storm knocked out Arkham's power grid.", "x": 10.2, "y": 2.30},
		{"id": "upper_mu_orne", "kind": "upper_charge", "label": "Orne Restricted Stack Kit", "x": ZONE_LEN + 7.8, "y": 2.35},
		{"id": "upper_mu_wilmarth", "kind": "elder_tablet", "label": "Wilmarth's Phonograph Transcript", "title": "PROF. ALBERT WILMARTH · FOLKLORE ARCHIVE", "text": "The buzzing wax cylinders from Vermont match the five-voiced acoustic pattern recorded by your party beneath the Antarctic ice.", "x": ZONE_LEN * 3.0 + 7.6, "y": 2.32},
		{"id": "upper_mu_well", "kind": "upper_flare", "label": "Catacomb Survey Flares", "x": ZONE_LEN * 4.0 + 6.4, "y": 2.28},
	]
	var ward_labels := [
		"Engage Orne Library Ward (1/3)",
		"Engage Physics Wing Ward (2/3)",
		"Engage Six-Thousand-Step Ward (3/3)",
	]
	for i in range(beacons.size()):
		hotspots.append({
			"id": "beacon_mu_%d" % i,
			"kind": "beacon",
			"beacon_idx": i,
			"label": ward_labels[i],
			"x": float(beacons[i]["x"]),
			"y": 0.0,
		})

	player_x = 4.6
	player_y = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_dir = 1
	player_grounded = true
	active_platform_id = ""
	current_surface = "basalt"
	drop_through_timer = 0.0
	drop_through_from_y = 0.0
	mantle_timer = 0.0
	in_low_tunnel = false
	slide_timer = 0.0
	air_dash_used = false
	gust_state = "calm"
	gust_intensity = 0.0
	mirage_flash = 0.0
	shoggoth_x = world_len - 8.5
	shoggoth_state = "STALK"
	shoggoth_investigate_x = -1.0
	shoggoth_investigate_timer = 0.0
	shoggoth_windup = 0.0
	shoggoth_stun = 3.2
	shoggoth_lunge_cd = 6.2
	shoggoth_lunging = 0.0
	shoggoth_lash_windup = 0.0
	shoggoth_lash_active = 0.0
	shoggoth_lash_cd = 3.5
	catwalk_linger_timer = 0.0
	echo = minf(echo, 35.0)
	heat = maxf(heat, 88.0)
	sanity = maxf(sanity, 68.0)
	battery = maxf(battery, 72.0)
	flares = maxi(flares, 3)
	flashbulbs = maxi(flashbulbs, 2)
	has_pickaxe = true
	started = true
	ended = false
	apply_equipped_curio()
	apply_campus_preps()

	add_journal_note(
		"chapter_4_miskatonic",
		"mural",
		"CHAPTER IV · MISKATONIC UNIVERSITY (ARKHAM, 1931)",
		"Act IV",
		"Months after returning from Antarctica, an autumn blackout strikes Arkham. Something followed your crates into Special Collections and opened a conduit beneath campus. Engage all three Campus Wards across Orne Library, the Physics Wing, and the Arkham Catacombs to seal the Six-Thousand-Step Well."
	)
	_finish_chapter_entry(4, for_load)


func enter_innsmouth_expedition(for_load: bool = false) -> void:
	chapter = 5
	escape_active = false
	escape_mode = ""
	gate_opened = false
	mural_rubbing_open = false
	star_lock_open = false
	mythos_puzzle_open = false
	aim_active = false
	aim_kind = ""
	chapter_transition_timer = 2.6

	zones = [
		{
			"index": 0,
			"type": "innsmouth_square",
			"x0": 0.0,
			"x1": ZONE_LEN,
			"indoor": false,
			"label": "INNSMOUTH TOWN SQUARE",
			"archetype": {"key": "innsmouth_square", "name": "TOWN SQUARE", "tint": Color(0.14, 0.22, 0.24), "icicle_mul": 0.0, "heat_mul": 0.35, "note": "Salt mist clings to sagging gambrel roofs. The October spring tide is rising fast—climb to upper porches when the surge rolls in."},
		},
		{
			"index": 1,
			"type": "innsmouth_gilman",
			"x0": ZONE_LEN,
			"x1": ZONE_LEN * 2.0,
			"indoor": true,
			"label": "GILMAN HOUSE · UPPER FLOORS",
			"archetype": {"key": "gilman_house", "name": "GILMAN HOUSE", "tint": Color(0.18, 0.16, 0.14), "icicle_mul": 0.0, "heat_mul": 0.20, "note": "Footsteps creak in the lower corridor. Bolt Room 204's timber door and cross the upper transoms."},
		},
		{
			"index": 2,
			"type": "innsmouth_wharf",
			"x0": ZONE_LEN * 2.0,
			"x1": ZONE_LEN * 3.0,
			"indoor": false,
			"label": "ESOTERIC ORDER WHARF",
			"archetype": {"key": "order_wharf", "name": "MARSH WHARF", "tint": Color(0.12, 0.24, 0.26), "icicle_mul": 0.0, "heat_mul": 0.45, "note": "Barnacle-crusted pilings groan under the swell. Time your crossings with the Devil's Reef fog-horn."},
		},
		{
			"index": 3,
			"type": "innsmouth_reef",
			"x0": ZONE_LEN * 3.0,
			"x1": ZONE_LEN * 4.0,
			"indoor": false,
			"label": "DEVIL'S REEF SEA-WALL",
			"archetype": {"key": "devils_reef", "name": "DEVIL'S REEF", "tint": Color(0.10, 0.20, 0.28), "icicle_mul": 0.0, "heat_mul": 0.50, "note": "The Newburyport Coast Guard cutter waits offshore—reach the brass signal lamp at the end of the sea-wall."},
		},
	]
	world_len = ZONE_LEN * 4.0
	ruins_start_x = 0.0
	stove_x = 3.8
	gate_x = world_len - 2.6

	alcoves = [
		{"x": 10.6, "w": 2.6},
		{"x": ZONE_LEN + 11.4, "w": 2.6},
		{"x": ZONE_LEN * 2.0 + 9.2, "w": 2.6},
	]
	ice_walls.clear()
	secret_walls.clear()
	survey_pylons.clear()
	crevasses.clear()
	windbreaks.clear()
	steam_vents.clear()
	trapezohedrons.clear()
	witch_portals.clear()
	fungal_patches.clear()
	haunter_manifest = 0.0
	bulkheads = [
		{"id": "bulkhead_inns_0", "x": ZONE_LEN * 2.0 + 13.0, "lever_x": ZONE_LEN * 2.0 + 12.1, "closed": false, "timer": 0.0, "hp": 3.5, "broken": false, "drop_y": 0.0},
	]
	beacons = [
		{"x": ZONE_LEN * 2.0 + 5.8, "lit": false},
	]
	platforms = [
		{"id": "plat_inns_step_0", "x0": 5.0, "x1": 7.0, "y": 1.22, "kind": "stair_step", "one_way": true},
		{"id": "plat_inns_porch_0", "x0": 6.8, "x1": 14.0, "y": 2.25, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_inns_step_1", "x0": ZONE_LEN + 2.2, "x1": ZONE_LEN + 4.4, "y": 1.22, "kind": "stair_step", "one_way": true},
		{"id": "plat_inns_gilman_1", "x0": ZONE_LEN + 4.2, "x1": ZONE_LEN + 13.6, "y": 2.35, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_inns_wharf_2", "x0": ZONE_LEN * 2.0 + 3.0, "x1": ZONE_LEN * 2.0 + 12.6, "y": 2.30, "kind": "basalt_catwalk", "one_way": true},
		{"id": "plat_inns_shadow_bridge", "x0": ZONE_LEN * 2.0 + 12.8, "x1": ZONE_LEN * 2.0 + 16.4, "y": 2.30, "kind": "basalt_catwalk", "one_way": true, "phase_mode": "shadow_solid"},
		{"id": "plat_inns_reef_3", "x0": ZONE_LEN * 3.0 + 2.6, "x1": ZONE_LEN * 3.0 + 11.4, "y": 2.30, "kind": "basalt_catwalk", "one_way": true},
	]
	low_tunnels = [
		{"id": "tunnel_inns_cellar", "x0": ZONE_LEN + 7.2, "x1": ZONE_LEN + 10.2, "clearance": 1.15, "top_y": 2.35, "kind": "miskatonic_shaft"},
	]
	hotspots = [
		{"id": "stove_inns", "kind": "stove", "label": "Bus Depot Brazier & Save", "x": stove_x, "y": 0.0},
		{"id": "inns_bolt_204", "kind": "innsmouth_door", "door_id": "gilman_204", "label": "Bolt Gilman House Room 204 Door (6s Hold)", "x": ZONE_LEN + 3.6, "y": 0.0},
		{"id": "inns_bus_ticket", "kind": "elder_tablet", "label": "Newburyport Motor-Coach Stub", "title": "JOE SARGENT'S COACH · OCT 1931", "text": "A crumpled bus stub pinned under the upper porch rail: 'Last coach departs Town Square before the spring tide crests the seawall. Do not linger past high water.'", "x": 10.4, "y": 2.25},
		{"id": "inns_assay_bench", "kind": "geology_assay", "label": "Marsh Refining Co. Gold-Alloy Assay", "x": ZONE_LEN + 8.8, "y": 2.35},
		{"id": "inns_wharf_beacon", "kind": "beacon", "beacon_idx": 0, "label": "Ignite Harbor Channel Lamp", "x": ZONE_LEN * 2.0 + 5.8, "y": 0.0},
		{"id": "inns_marsh_manifest", "kind": "elder_tablet", "label": "Marsh Refining Co. Bullion Ledger", "title": "MARSH REFINING CO. · ASSAY LEDGER", "text": "Water-stained entries list impossible gold-alloy ingots dredged from Devil's Reef—too dense for terrestrial metallurgy, matching Miskatonic's Geology assay.", "x": ZONE_LEN * 2.0 + 7.8, "y": 2.30},
		{"id": "inns_shadow_cache", "kind": "upper_flare", "label": "Smuggler's Waterproof Flare Tin (Shadow Span)", "x": ZONE_LEN * 2.0 + 15.0, "y": 2.30},
		{"id": "inns_zadok", "kind": "innsmouth_zadok", "label": "Speak with Old Zadok Allen (Wharf Pilings)", "x": ZONE_LEN * 2.0 + 9.6, "y": 0.0},
		{"id": "inns_lever_0", "kind": "bulkhead_lever", "bulkhead_idx": 0, "label": "Drop Wharf Sea-Gate", "x": ZONE_LEN * 2.0 + 12.1, "y": 0.0},
		{"id": "inns_reef_cache", "kind": "upper_flare", "label": "Coast Guard Storm Flare Cache", "x": ZONE_LEN * 3.0 + 6.8, "y": 2.30},
		{"id": "inns_reef_extract", "kind": "innsmouth_extract", "label": "Signal Coast Guard Cutter (Escape Innsmouth)", "x": gate_x, "y": 0.0},
	]

	player_x = 4.6
	player_y = 0.0
	player_z = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_vz = 0.0
	player_dir = 1
	player_grounded = true
	active_platform_id = ""
	shoggoth_x = world_len - 5.0
	shoggoth_state = "STALK"
	shoggoth_stun = 3.0
	if not for_load:
		ch5_zadok_heard = false
		ch5_tide_surge_survived = false
	ch5_surge_riding = false
	shoggoth_windup = 0.0
	shoggoth_lunging = 0.0
	shoggoth_lash_windup = 0.0
	shoggoth_lash_active = 0.0
	shoggoth_investigate_x = -1.0
	shoggoth_investigate_timer = 0.0
	heat = maxf(heat, 92.0)
	sanity = maxf(sanity, 75.0)
	echo = 0.0
	battery = maxf(battery, 85.0)
	flares = maxi(flares, 3)
	flashbulbs = maxi(flashbulbs, 3)
	has_pickaxe = true
	started = true
	ended = false
	innsmouth_fog_horn_active = false
	innsmouth_saved_state.clear()
	apply_equipped_curio()
	apply_campus_preps()
	add_journal_note(
		"chapter_5_innsmouth",
		"mural",
		"CHAPTER V · THE SHADOW OVER INNSMOUTH (OCTOBER 1931)",
		"Expedition #5",
		"You step off the Newburyport motor coach into salt-drenched Innsmouth as the October spring tide begins to swell. Bolt Gilman House Room 204 if pursued, climb to upper porches during surges, and reach the Devil's Reef sea-wall signal lamp."
	)
	_finish_chapter_entry(5, for_load)


func enter_dunwich_expedition(for_load: bool = false) -> void:
	chapter = 6
	escape_active = false
	escape_mode = ""
	gate_opened = false
	mural_rubbing_open = false
	star_lock_open = false
	mythos_puzzle_open = false
	aim_active = false
	aim_kind = ""
	chapter_transition_timer = 2.6

	zones = [
		{
			"index": 0,
			"type": "dunwich_store",
			"x0": 0.0,
			"x1": ZONE_LEN,
			"indoor": false,
			"label": "OSBORN'S GENERAL STORE",
			"archetype": {"key": "dunwich_store", "name": "DUNWICH VILLAGE", "tint": Color(0.24, 0.18, 0.12), "icicle_mul": 0.0, "heat_mul": 0.25, "note": "Whippoorwills clamor along the covered bridge. Gather Dr. Armitage's Powder of Ibn-Ghazi before heading up the valley."},
		},
		{
			"index": 1,
			"type": "dunwich_farm",
			"x0": ZONE_LEN,
			"x1": ZONE_LEN * 2.0,
			"indoor": true,
			"label": "WHATELEY FARMHOUSE",
			"archetype": {"key": "whateley_farm", "name": "WHATELEY BARN", "tint": Color(0.20, 0.15, 0.12), "icicle_mul": 0.0, "heat_mul": 0.20, "note": "The barn's upper loft is torn open from within. Wilbur's ciphered diary lies on the workbench."},
		},
		{
			"index": 2,
			"type": "dunwich_glen",
			"x0": ZONE_LEN * 2.0,
			"x1": ZONE_LEN * 3.0,
			"indoor": false,
			"label": "COLD SPRING GLEN",
			"archetype": {"key": "cold_spring_glen", "name": "COLD SPRING GLEN", "tint": Color(0.14, 0.22, 0.16), "icicle_mul": 0.0, "heat_mul": 0.40, "note": "Tall ferns flatten beneath unseen footsteps. Dust the air with Powder of Ibn-Ghazi to expose the horror."},
		},
		{
			"index": 3,
			"type": "dunwich_altar",
			"x0": ZONE_LEN * 3.0,
			"x1": ZONE_LEN * 4.0,
			"indoor": false,
			"label": "SENTINEL HILL STONE ALTAR",
			"archetype": {"key": "sentinel_hill", "name": "SENTINEL HILL", "tint": Color(0.22, 0.14, 0.26), "icicle_mul": 0.0, "heat_mul": 0.35, "note": "Ancient standing stones crown the ridge. Dust the unseen horror and recite Dr. Armitage's three-stage counter-incantation at the altar."},
		},
	]
	world_len = ZONE_LEN * 4.0
	ruins_start_x = 0.0
	stove_x = 3.8
	gate_x = world_len - 2.8

	alcoves = [
		{"x": 11.2, "w": 2.6},
		{"x": ZONE_LEN + 10.6, "w": 2.6},
		{"x": ZONE_LEN * 2.0 + 8.8, "w": 2.6},
	]
	ice_walls.clear()
	secret_walls.clear()
	survey_pylons.clear()
	crevasses.clear()
	windbreaks.clear()
	steam_vents.clear()
	trapezohedrons.clear()
	witch_portals.clear()
	fungal_patches.clear()
	haunter_manifest = 0.0
	bulkheads.clear()
	beacons = [
		{"x": ZONE_LEN * 2.0 + 6.0, "lit": false},
	]
	platforms = [
		{"id": "plat_dun_porch_0", "x0": 6.4, "x1": 13.0, "y": 2.25, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_dun_loft_1", "x0": ZONE_LEN + 3.6, "x1": ZONE_LEN + 12.6, "y": 2.35, "kind": "miskatonic_balcony", "one_way": true},
		{"id": "plat_dun_ridge_2", "x0": ZONE_LEN * 2.0 + 4.0, "x1": ZONE_LEN * 2.0 + 12.0, "y": 2.28, "kind": "basalt_catwalk", "one_way": true},
		{"id": "plat_dun_lantern_bridge", "x0": ZONE_LEN * 2.0 + 12.2, "x1": ZONE_LEN * 2.0 + 15.8, "y": 2.28, "kind": "basalt_catwalk", "one_way": true, "phase_mode": "lantern_solid"},
	]
	low_tunnels.clear()
	hotspots = [
		{"id": "stove_dun", "kind": "stove", "label": "Osborn's Store Stove & Save", "x": stove_x, "y": 0.0},
		{"id": "dun_powder_crate", "kind": "dunwich_powder", "label": "Armitage's Powder of Ibn-Ghazi Case", "x": 9.2, "y": 0.0},
		{"id": "dun_store_ledger", "kind": "elder_tablet", "label": "Osborn's General Store Account Book", "title": "OSBORN'S STORE · WHATELEY ACCOUNT", "text": "Month after month, old Wizard Whateley bought timber and cattle enough for twenty men—yet no livestock ever stayed long in the upper barn.", "x": 9.8, "y": 2.25},
		{"id": "dun_whateley_diary", "kind": "elder_tablet", "label": "Wilbur Whateley's Ciphered Diary", "title": "WHATELEY FARMHOUSE · CIPHERED ENTRY", "text": "The twin on Sentinel Hill cannot bear the mineral salt of Ibn-Ghazi—once dusted in the autumn wind, Armitage's Latin formula unbinds it from the hilltop.", "x": ZONE_LEN + 7.2, "y": 0.0},
		{"id": "dun_loft_sketch", "kind": "elder_tablet", "label": "Armitage's Sentinel Hill Field Sketch", "title": "DR. ARMITAGE · SENTINEL HILL NOTES", "text": "Three measured verses at the standing-stone altar break the summons. Dust the air first—or rely on 60+ Insight to read the distortion in the ferns.", "x": ZONE_LEN + 8.6, "y": 2.35},
		{"id": "dun_glen_cache", "kind": "upper_flare", "label": "Sheriff's Magnesium Flare Pouch", "x": ZONE_LEN * 2.0 + 8.0, "y": 2.28},
		{"id": "dun_lantern_cache", "kind": "upper_charge", "label": "Mineral-Etched Blasting Tin (Lantern Span)", "x": ZONE_LEN * 2.0 + 14.4, "y": 2.28},
		{"id": "dun_dust_trigger", "kind": "dunwich_dust", "label": "Scatter Powder of Ibn-Ghazi (Reveal Horror)", "x": ZONE_LEN * 3.0 + 4.4, "y": 0.0},
		{"id": "dun_sentinel_altar", "kind": "dunwich_altar", "label": "Sentinel Hill Stone Altar (Armitage's Counter-Incantation)", "x": gate_x, "y": 0.0},
	]

	player_x = 4.6
	player_y = 0.0
	player_z = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_vz = 0.0
	player_dir = 1
	player_grounded = true
	active_platform_id = ""
	shoggoth_x = world_len - 4.5
	shoggoth_state = "STALK"
	shoggoth_stun = 4.0
	shoggoth_windup = 0.0
	shoggoth_lunging = 0.0
	shoggoth_lash_windup = 0.0
	shoggoth_lash_active = 0.0
	shoggoth_investigate_x = -1.0
	shoggoth_investigate_timer = 0.0
	heat = maxf(heat, 94.0)
	sanity = maxf(sanity, 78.0)
	echo = 0.0
	battery = maxf(battery, 85.0)
	flares = maxi(flares, 3)
	thermite_flares = maxi(thermite_flares, 2)
	flashbulbs = maxi(flashbulbs, 3)
	has_pickaxe = true
	started = true
	ended = false
	dunwich_saved_state.clear()
	ch6_horror_x = ZONE_LEN * 3.0 + 6.0
	ch6_horror_visible = false
	ch6_verses_done = 0
	apply_equipped_curio()
	apply_campus_preps()
	add_journal_note(
		"chapter_6_dunwich",
		"mural",
		"CHAPTER VI · THE DUNWICH HORROR (OCTOBER 1931)",
		"Expedition #6",
		"Autumn storms gather over Sentinel Hill. Collect Armitage's Powder of Ibn-Ghazi, dust the invisible horror in the valley wind, and recite the three-stage counter-incantation at the stone altar."
	)
	_finish_chapter_entry(6, for_load)


func enter_hyperborea_expedition(for_load: bool = false) -> void:
	chapter = 7
	escape_active = false
	escape_mode = ""
	gate_opened = false
	mural_rubbing_open = false
	star_lock_open = false
	mythos_puzzle_open = false
	aim_active = false
	aim_kind = ""
	chapter_transition_timer = 2.6

	zones = [
		{
			"index": 0,
			"type": "hyperborea_rim",
			"x0": 0.0,
			"x1": ZONE_LEN,
			"indoor": false,
			"label": "GLACIAL RIM OF COMMORIOM",
			"archetype": {"key": "commoriom_rim", "name": "COMMORIOM RIM", "tint": Color(0.14, 0.22, 0.30), "icicle_mul": 1.0, "heat_mul": 0.85, "note": "Elder Hyperborea sleeps beneath blue glacier ice—just as Clark Ashton Smith's Book of Eibon foretold."},
		},
		{
			"index": 1,
			"type": "hyperborea_vault",
			"x0": ZONE_LEN,
			"x1": ZONE_LEN * 2.0,
			"indoor": true,
			"label": "VAULT OF THE BOOK OF EIBON",
			"archetype": {"key": "eibon_vault", "name": "EIBON VAULT", "tint": Color(0.18, 0.14, 0.28), "icicle_mul": 0.6, "heat_mul": 0.65, "note": "Folded Saturnian thresholds bridge the frozen galleries above the black obsidian floor."},
		},
		{
			"index": 2,
			"type": "hyperborea_threshold",
			"x0": ZONE_LEN * 2.0,
			"x1": ZONE_LEN * 3.0,
			"indoor": true,
			"label": "THRESHOLD OF MOUNT VOORMITHADRETH",
			"archetype": {"key": "voormithadreth", "name": "VOORMITHADRETH", "tint": Color(0.12, 0.18, 0.26), "icicle_mul": 0.5, "heat_mul": 0.75, "note": "Seal Eibon's polar threshold before the sleeper beneath the mountain stirs."},
		},
	]
	world_len = ZONE_LEN * 3.0
	ruins_start_x = 0.0
	stove_x = 3.8
	gate_x = world_len - 2.8
	alcoves = [{"x": 10.8, "w": 2.6}, {"x": ZONE_LEN + 9.4, "w": 2.6}]
	ice_walls = [{"x": ZONE_LEN + 6.2, "hp": 2.4, "max_hp": 2.4}]
	secret_walls.clear()
	survey_pylons.clear()
	crevasses.clear()
	windbreaks.clear()
	steam_vents.clear()
	trapezohedrons.clear()
	witch_portals = [{"id": "witch_eibon_0", "x": ZONE_LEN + 2.6, "y_low": 0.0, "y_high": 2.35, "active": true}]
	fungal_patches.clear()
	haunter_manifest = 0.0
	bulkheads.clear()
	beacons = [{"x": ZONE_LEN + 11.4, "lit": false}]
	platforms = [
		{"id": "plat_hyp_0", "x0": ZONE_LEN + 3.0, "x1": ZONE_LEN + 12.6, "y": 2.35, "kind": "basalt_catwalk", "one_way": true},
		{"id": "plat_hyp_lantern_span", "x0": ZONE_LEN + 12.8, "x1": ZONE_LEN + 16.6, "y": 2.35, "kind": "basalt_catwalk", "one_way": true, "phase_mode": "lantern_solid"},
		{"id": "plat_hyp_1", "x0": ZONE_LEN * 2.0 + 3.2, "x1": ZONE_LEN * 2.0 + 11.2, "y": 2.30, "kind": "basalt_catwalk", "one_way": true},
	]
	low_tunnels.clear()
	hotspots = [
		{"id": "stove_hyp", "kind": "stove", "label": "Hyperborean Brazier & Save", "x": stove_x, "y": 0.0},
		{"id": "witch_hyp_up", "kind": "witch_fold", "target_y": 2.35, "target_x": ZONE_LEN + 3.6, "label": "Step Through Saturnian Threshold (Up)", "x": ZONE_LEN + 2.6, "y": 0.0},
		{"id": "hyp_eibon_leaf", "kind": "elder_tablet", "label": "Book of Eibon · Hyperborean Marginalia", "title": "BOOK OF EIBON · COMMORIOM LEAF", "text": "Gaspard du Nord's Norman-French marginalia: 'Before the white glacier buried Commoriom, Eibon sealed the Saturnian arch against the black gulf beneath Voormithadreth.'", "x": ZONE_LEN + 7.2, "y": 2.35},
		{"id": "hyp_cache", "kind": "upper_charge", "label": "Frozen Explorer's Thermal Charge", "x": ZONE_LEN + 10.6, "y": 2.35},
		{"id": "hyp_lantern_cache", "kind": "upper_flare", "label": "Saturnian Prism Flare Pouch (Lantern Span)", "x": ZONE_LEN + 15.0, "y": 2.35},
		{"id": "eibon_beacon", "kind": "beacon", "beacon_idx": 0, "label": "Kindle Hyperborean Ward-Brazier", "x": ZONE_LEN + 11.4, "y": 0.0},
		{"id": "hyp_obsidian_rubbing", "kind": "elder_tablet", "label": "Obsidian Cavern Rubbing", "title": "VOORMITHADRETH · OBSIDIAN RUBBING", "text": "A charcoal rubbing of a toad-like silhouette carved in elder basalt—warm to the touch despite the sub-zero gale.", "x": ZONE_LEN * 2.0 + 7.2, "y": 2.30},
		{"id": "hyp_seal_gate", "kind": "hyperborea_seal", "label": "Seal Eibon's Polar Threshold", "x": gate_x, "y": 0.0},
	]
	player_x = 4.6
	player_y = 0.0
	player_z = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_vz = 0.0
	player_dir = 1
	player_grounded = true
	active_platform_id = ""
	shoggoth_x = world_len - 4.5
	shoggoth_state = "STALK"
	shoggoth_stun = 4.0
	if not for_load:
		ch7_leaf_read = false
		ch7_name_learned = false
		ch7_arch_hold_timer = 0.0
	ch7_flare_lit_at_arch = false
	heat = maxf(heat, 94.0)
	sanity = maxf(sanity, 78.0)
	echo = 0.0
	battery = maxf(battery, 85.0)
	flares = maxi(flares, 3)
	flasks = maxi(flasks, 1)
	has_pickaxe = true
	started = true
	ended = false
	hyperborea_mirage_zones = [18.5, 34.5]
	apply_equipped_curio()
	apply_campus_preps()
	add_journal_note("chapter_7_hyperborea", "mural", "CHAPTER VII · THE GLACIAL THRESHOLD OF COMMORIOM", "Clark Ashton Smith", "Guided by the Auburn correspondence and the Book of Eibon, you descend into the pre-glacial vaults of Commoriom to seal the threshold beneath Mount Voormithadreth.")
	_finish_chapter_entry(7, for_load)


func enter_stregoicavar_expedition(for_load: bool = false) -> void:
	chapter = 8
	escape_active = false
	escape_mode = ""
	gate_opened = false
	mural_rubbing_open = false
	star_lock_open = false
	mythos_puzzle_open = false
	aim_active = false
	aim_kind = ""
	chapter_transition_timer = 2.6

	zones = [
		{
			"index": 0,
			"type": "stregoicavar_path",
			"x0": 0.0,
			"x1": ZONE_LEN,
			"indoor": false,
			"label": "STREGOICAVAR FOOTPATH",
			"archetype": {"key": "stregoicavar_path", "name": "MOUNTAIN PATH", "tint": Color(0.22, 0.16, 0.14), "icicle_mul": 0.0, "heat_mul": 0.30, "note": "Midsummer twilight settles over the ruined valley named in von Junzt's Unausprechlichen Kulten."},
		},
		{
			"index": 1,
			"type": "stregoicavar_shelf",
			"x0": ZONE_LEN,
			"x1": ZONE_LEN * 2.0,
			"indoor": false,
			"label": "MONOLITH FRACTURE SHELF",
			"archetype": {"key": "monolith_shelf", "name": "FRACTURE SHELF", "tint": Color(0.18, 0.14, 0.16), "icicle_mul": 0.0, "heat_mul": 0.35, "note": "Ancient black basalt seams block the ascent—strike them with Robert E. Howard's Black Stone Resonance or a Blasting Charge."},
		},
		{
			"index": 2,
			"type": "stregoicavar_summit",
			"x0": ZONE_LEN * 2.0,
			"x1": ZONE_LEN * 3.0,
			"indoor": false,
			"label": "THE BLACK STONE SUMMIT",
			"archetype": {"key": "black_stone_summit", "name": "BLACK STONE", "tint": Color(0.24, 0.12, 0.18), "icicle_mul": 0.0, "heat_mul": 0.40, "note": "The octagonal Black Stone hums beneath the stars. Fracture its resonance before midnight falls."},
		},
	]
	world_len = ZONE_LEN * 3.0
	ruins_start_x = 0.0
	stove_x = 3.8
	gate_x = world_len - 2.8
	alcoves = [{"x": 10.4, "w": 2.6}, {"x": ZONE_LEN + 10.0, "w": 2.6}]
	ice_walls = [{"x": ZONE_LEN + 5.8, "hp": 2.2, "max_hp": 2.2}]
	secret_walls.clear()
	survey_pylons.clear()
	crevasses.clear()
	windbreaks.clear()
	steam_vents.clear()
	trapezohedrons.clear()
	witch_portals.clear()
	fungal_patches.clear()
	haunter_manifest = 0.0
	bulkheads.clear()
	beacons = [{"x": ZONE_LEN + 11.8, "lit": false}]
	platforms = [
		{"id": "plat_bs_0", "x0": ZONE_LEN + 3.0, "x1": ZONE_LEN + 12.2, "y": 2.30, "kind": "basalt_catwalk", "one_way": true},
		{"id": "plat_bs_shadow_span", "x0": ZONE_LEN + 12.4, "x1": ZONE_LEN + 16.2, "y": 2.30, "kind": "basalt_catwalk", "one_way": true, "phase_mode": "shadow_solid"},
		{"id": "plat_bs_1", "x0": ZONE_LEN * 2.0 + 3.0, "x1": ZONE_LEN * 2.0 + 11.0, "y": 2.30, "kind": "basalt_catwalk", "one_way": true},
	]
	low_tunnels.clear()
	hotspots = [
		{"id": "stove_bs", "kind": "stove", "label": "Campfire & Save", "x": stove_x, "y": 0.0},
		{"id": "bs_folio", "kind": "elder_tablet", "label": "Von Junzt's Unausprechlichen Kulten Leaf", "title": "UNAUSPRECHLICHEN KULTEN · LEAF 42", "text": "The Black Stone of Stregoicavar answers only to iron struck along its northern seam—or dynamite packed into the basal cleft.", "x": 10.0, "y": 0.0},
		{"id": "bs_shepherd_note", "kind": "elder_tablet", "label": "Hungarian Shepherd's Warning", "title": "STREGOICAVAR · SHEPHERD'S NOTE", "text": "No villager climbs past the fracture shelf on Midsummer Eve. Those who sleep beside the octagonal stone wake speaking tongues older than the Magyar hills.", "x": ZONE_LEN + 6.4, "y": 2.30},
		{"id": "bs_cache", "kind": "upper_charge", "label": "Smuggler's Blasting Powder Tin", "x": ZONE_LEN + 9.6, "y": 2.30},
		{"id": "bs_shadow_cache", "kind": "upper_flare", "label": "Watch-Fire Flare Bundle (Shadow Span)", "x": ZONE_LEN + 14.6, "y": 2.30},
		{"id": "bs_beacon", "kind": "beacon", "beacon_idx": 0, "label": "Light Watch-Fire Beacon", "x": ZONE_LEN + 11.8, "y": 0.0},
		{"id": "bs_von_junzt_plate", "kind": "elder_tablet", "label": "Unausprechlichen Kulten · Torn Plate IV", "title": "VON JUNZT · TORN PLATE IV", "text": "Kindle the mountain watch-fire to halve the speed of the midnight summoning—giving you time to strike the northern fault seam.", "x": ZONE_LEN * 2.0 + 7.0, "y": 2.30},
		{"id": "bs_altar", "kind": "black_stone_altar", "label": "Shatter the Black Stone Monolith", "x": gate_x, "y": 0.0},
	]
	player_x = 4.6
	player_y = 0.0
	player_z = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_vz = 0.0
	player_dir = 1
	player_grounded = true
	active_platform_id = ""
	shoggoth_x = world_len - 4.5
	shoggoth_state = "STALK"
	shoggoth_stun = 4.0
	heat = maxf(heat, 94.0)
	sanity = maxf(sanity, 78.0)
	echo = 0.0
	battery = maxf(battery, 85.0)
	flares = maxi(flares, 3)
	charges = maxi(charges, 1)
	has_pickaxe = true
	started = true
	ended = false
	stregoicavar_midnight_timer = 90.0
	stregoicavar_shadow_x = 31.5
	stregoicavar_eclipse_timer = 0.0
	ch8_shadow_phase = 0.0
	ch8_post_midnight_cd = 0.0
	if not for_load:
		ch8_stone_strikes = 0
		ch8_shadow_passed_since_strike = true
	apply_equipped_curio()
	apply_campus_preps()
	add_journal_note("chapter_8_stregoicavar", "mural", "CHAPTER VIII · THE BLACK STONE OF STREGOICAVAR", "Robert E. Howard", "Following the Cross Plains correspondence and Friedrich von Junzt's Unausprechlichen Kulten, you ascend the twilight ridge of Stregoicavar to shatter the Black Stone before midnight.")
	_finish_chapter_entry(8, for_load)


func _place_ghost_bands() -> void:
	# Drops each ghost band into a free spot on the dial. This uses its own
	# random stream, so the three core bands and the rest of the world come out
	# exactly as they did before ghost bands existed.
	var rng := make_rng(seed_code + "|ghost-bands")
	for band in GHOST_BANDS:
		var slots: Array[float] = []
		var steps := roundi((RADIO_DIAL_MAX - RADIO_DIAL_MIN) / 0.2)
		for i in range(1, steps):
			var f := snappedf(RADIO_DIAL_MIN + float(i) * 0.2, 0.2)
			var free := true
			for other in radio_freqs.values():
				if absf(f - float(other)) < RADIO_BAND_GAP - 0.001:
					free = false
					break
			if free:
				slots.append(f)
		if not slots.is_empty():
			radio_freqs[band] = slots[rng.randi_range(0, slots.size() - 1)]


func ghost_bands_found() -> int:
	var n := 0
	for band in GHOST_BANDS:
		if bool(radio_used.get(band, false)):
			n += 1
	return n


const PUZZLE_KINDS: Array[String] = ["zann_pipe", "gilman_sextant", "yith_scroll", "u29_hydrophone", "geology_assay"]


## Puts a puzzle on the floor of the first listed zone that has room: at one of
## the preferred offsets if it can, otherwise anywhere along that zone that is
## clear of other things to interact with and of hazards. Uses no random
## numbers, so the rest of the seeded world is unaffected. Returns false if
## nowhere fits.
func _place_puzzle(id: String, kind: String, label: String, zone_x0s: Array, offsets: Array) -> bool:
	for zone_x0 in zone_x0s:
		var tries: Array = offsets.duplicate()
		var scan := 2.0
		while scan <= ZONE_LEN - 2.0:
			tries.append(scan)
			scan += 0.4
		for off in tries:
			var px := float(zone_x0) + float(off)
			if _floor_spot_is_clear(px):
				hotspots.append({"id": id, "kind": kind, "label": label, "x": px, "y": 0.0})
				return true
	return false


func _floor_spot_is_clear(px: float) -> bool:
	for h in hotspots:
		if absf(float(h.get("y", 0.0))) < 1.0 and absf(float(h["x"]) - px) < 2.4:
			return false
	for group in [ice_walls, secret_walls, crevasses, steam_vents, bulkheads, low_tunnels, alcoves, windbreaks]:
		for item in group:
			if item.has("x0") and item.has("x1"):
				if px > float(item["x0"]) - 1.2 and px < float(item["x1"]) + 1.2:
					return false
			elif item.has("x") and absf(float(item["x"]) - px) < 1.8:
				return false
	return true


func get_insight_tier() -> int:
	if chapter == 0:
		return 0
	if insight >= 85.0:
		return 3
	if insight >= 60.0:
		return 2
	if insight >= 30.0:
		return 1
	return 0


func get_insight_windup_bonus() -> float:
	return 0.35 if (chapter != 0 and insight >= 30.0) else 0.0


func get_insight_hearing_mul() -> float:
	return 1.25 if (chapter != 0 and insight >= 60.0) else 1.0


func get_low_sanity_threshold() -> float:
	return 45.0 if (chapter != 0 and insight >= 30.0) else 35.0


func has_insight_secret_sense() -> bool:
	return chapter != 0 and insight >= 60.0


func has_insight_puzzle_clarity() -> bool:
	return chapter != 0 and insight >= 85.0


func is_lamp_sputtering() -> bool:
	if chapter == 0 or not lamp_on or lamp_hooded or battery <= 0.0 or lamp_steadied_timer > 0.0 or sneaking:
		return false
	var thresh := 50.0 if gust_state in ["active", "blowing"] else 25.0
	return battery < thresh


func is_platform_solid_at(plat: Dictionary, flares_arr: Array = []) -> bool:
	var mode := String(plat.get("phase_mode", ""))
	if mode == "" or mode == "solid":
		return true
	if chapter == 8 and stregoicavar_eclipse_timer > 0.0:
		return true
	var lit := lamp_on and battery > 0.0
	if not lit and not flares_arr.is_empty():
		var px := (float(plat.get("x0", 0.0)) + float(plat.get("x1", 0.0))) * 0.5
		for fl in flares_arr:
			if not bool(fl.get("mirage_drop", false)) and absf(float(fl["x"]) - px) <= 4.5:
				lit = true
				break
	if mode == "lantern_solid":
		return lit
	if mode == "shadow_solid":
		return (not lit) or get_insight_tier() >= 2
	return true


func emit_echo(wx: float, amount: float, radius: float = 5.5, is_returning: bool = false) -> void:
	var eff_amount: float = amount * (1.45 if is_mutator_active("blood_echo") else 1.0)
	var eff_radius: float = radius
	if equipped_curio == "innsmouth_tiara" or secondary_curio == "innsmouth_tiara":
		eff_amount *= 0.80
	if stealth_evades >= 3:
		eff_amount *= 0.90
	if depth_cover_active:
		eff_amount *= 0.65
	if equipped_outfit == "carpathian_cloak":
		eff_amount *= 0.90
	eff_amount *= ScholarRPGScript.stealth_echo_mul(get_skill_rank("stealth"))
	if get_dept_rank("folklore_dept") >= 2:
		eff_amount *= 0.90
	if equipped_companion == "wilmarth":
		eff_amount *= 0.85
	if return_expedition_ngplus:
		eff_amount *= 1.20
	if chapter == 5 and innsmouth_fog_horn_active:
		eff_amount *= 0.20

	# Echo Ecology: each location treats sound differently
	var cur_z := get_current_zone()
	var indoor := bool(cur_z.get("indoor", false))
	var ztype := String(cur_z.get("type", ""))
	if chapter == 1 and not indoor and gust_state in ["active", "blowing"]:
		eff_amount *= 0.55 # Polar gale wind masks outdoor footsteps & clatter
	elif chapter == 2:
		eff_amount *= (1.28 if player_y < 1.0 else 0.78)
		eff_radius *= (1.35 if player_y < 1.0 else 0.75) # Sunless sea carries sound along the pier
	elif chapter == 5 and amount <= 8.0 and (sneaking or absf(player_vx) < 3.4):
		eff_amount *= 0.35 # Walking quietly on Innsmouth wharf planks makes little sound
	elif chapter == 8 and amount <= 8.0 and AudioEngine.last_strego_drum_msec > 0 and (Time.get_ticks_msec() - AudioEngine.last_strego_drum_msec) <= 220:
		eff_amount *= 0.35 # Moving on the Black Stone drum beat masks footsteps

	echo = minf(100.0, echo + eff_amount)
	echo_emitted.emit(wx, eff_radius)

	# Basalt Vault returning echo: loud noise fires a weaker return 1.2s later
	if not is_returning and eff_amount >= 10.0 and ((chapter == 1 and indoor) or (chapter == 4 and ztype == "miskatonic_catacombs")):
		if delayed_echoes.size() < 4:
			delayed_echoes.append({
				"x": wx,
				"amount": eff_amount * 0.35,
				"radius": eff_radius * 0.72,
				"timer": 1.2,
			})

	var hear_mul := get_insight_hearing_mul()
	var inv_thresh := 6.0 / hear_mul
	if eff_amount >= inv_thresh and (chapter >= 2 or player_x > ruins_start_x - 10.0):
		shoggoth_investigate_x = wx
		shoggoth_investigate_timer = 7.5 * hear_mul
		if shoggoth_state == "STALK":
			shoggoth_state = "INVESTIGATE"
	if echo >= 78.0 and (chapter >= 2 or player_x > ruins_start_x - 6.0):
		shoggoth_flash = 2.0
		AudioEngine.play_tekeli_li("swarm" if echo >= 90.0 else "mimic", 1.0, shoggoth_x - player_x)
	state_changed.emit()


const HURT_HIT_STOP := 0.05

func take_damage(h_loss: float, s_loss: float, msg: String, source_x: float = NAN) -> void:
	if invuln > 0.0 or ended or chapter_transition_timer > 0.0:
		return
	var dmg_mul: float = get_difficulty()["damage_mul"]
	if assay_shield:
		dmg_mul *= 0.80
	var comp_rank := get_skill_rank("composure")
	invuln = 0.95 + ScholarRPGScript.composure_grace_bonus(comp_rank)
	hurt_timer = 0.38
	shake = maxf(shake, 0.75)
	hit_flash = 0.55
	hit_stop = maxf(hit_stop, HURT_HIT_STOP) # the frame holds for an instant so the blow reads
	pulse_haptics(0.55, 0.85, 0.22)
	if not is_nan(source_x) and absf(source_x - player_x) > 0.12:
		var push_dir := -1.0 if source_x > player_x else 1.0
		player_vx = push_dir * 4.8
	elif chapter != 0:
		player_vx = float(-player_dir) * 3.6
	AudioEngine.play_sfx("impact_thwack", -6.0)
	var prev_heat := heat
	var prev_san := sanity
	var floor_v := 18.0 if is_tutorial_death_protected() else 0.0
	heat = maxf(floor_v, heat - h_loss * dmg_mul)
	var arm_san_mul := 0.0 if armitage_ward_timer > 0.0 else (0.85 if equipped_companion == "armitage" else 1.0)
	sanity = maxf(floor_v, sanity - s_loss * dmg_mul * ScholarRPGScript.composure_sanity_mul(comp_rank) * arm_san_mul)
	var actual_h := prev_heat - heat
	var actual_s := prev_san - sanity
	AudioEngine.play_sfx("damage")
	float_text_requested.emit(player_x, player_y + 2.2, msg, Color(0.95, 0.41, 0.33))
	damage_taken.emit(actual_h, actual_s, msg, source_x)
	if HAZARD_TIPS.has(msg) and not hazard_tips_seen.has(HAZARD_TIPS[msg]):
		hazard_tips_seen[HAZARD_TIPS[msg]] = true
		toast_requested.emit(String(HAZARD_TIPS[msg]), 6.5)
	state_changed.emit()
	check_vitals()


func cold_ending_body() -> String:
	var z := get_current_zone()
	if chapter == 1 and not bool(z.get("indoor", false)):
		return "The polar gale drains the last warmth from your limbs before you can reach the stove."
	if chapter == 2:
		return "The last warmth leaves your limbs on the black shore. The sunless tide closes over your lamp."
	if chapter == 3:
		return "The last warmth leaves your limbs on the shattered rim, beneath forks of violet lightning."
	return "The last warmth leaves your limbs among the cyclopean basalt halls. The piping draws nearer in the dark."


func respawn_at_checkpoint(cause_kind: String) -> void:
	var death_x := clampf(player_x, 1.5, world_len - 1.5)
	var target_x := checkpoint_x if (checkpoint_x > 0.0 and checkpoint_x <= world_len - 1.5) else (stove_x if chapter == 1 else 4.6)
	target_x = clampf(target_x, 1.5, world_len - 1.5)
	if escape_active:
		var exit_x := stove_x if escape_mode == "seal" else gate_x
		# During an escape, never respawn closer to the exit than the place of death.
		if absf(target_x - exit_x) < absf(death_x - exit_x):
			target_x = death_x
	player_x = target_x
	player_y = 0.0
	player_z = 0.0
	player_vx = 0.0
	player_vy = 0.0
	player_vz = 0.0
	player_grounded = true
	heat = maxf(55.0, heat)
	sanity = maxf(55.0, sanity)
	invuln = 2.2
	hurt_timer = 0.0
	echo = 0.0
	shoggoth_windup = 0.0
	shoggoth_lunging = 0.0
	shoggoth_lash_windup = 0.0
	shoggoth_lash_active = 0.0
	shoggoth_check_warn = 0.0
	shoggoth_recoil = 1.4
	shoggoth_was_hunting = false
	shoggoth_investigate_timer = 0.0
	shoggoth_state = "STALK"
	if absf(shoggoth_x - player_x) < 16.0:
		var push_dir := 1.0 if shoggoth_x >= player_x else -1.0
		if escape_active:
			# Keep the pursuer behind Dyer (away from the exit) rather than blocking the exit.
			push_dir = 1.0 if escape_mode == "seal" else -1.0
		var moved := clampf(player_x + push_dir * 18.0, 2.5, world_len - 2.5)
		if absf(moved - player_x) < 12.0:
			moved = clampf(player_x - push_dir * 18.0, 2.5, world_len - 2.5)
		shoggoth_x = moved
	var label := "FROZEN — RECOVERED AT CHECKPOINT" if cause_kind == "cold" else "OVERWHELMED — RECOVERED AT CHECKPOINT"
	float_text_requested.emit(player_x, player_y + 2.4, "CHECKPOINT RECOVERY", Color(0.95, 0.80, 0.44))
	toast_requested.emit(label, 3.8)
	state_changed.emit()


func check_vitals() -> bool:
	# Ends the run under Permadeath; otherwise recovers at the last checkpoint with Heat/Sanity >= 55.
	if ended or not started:
		return false
	if is_tutorial_death_protected():
		var clamped := false
		if heat < 18.0:
			heat = 18.0
			clamped = true
		if sanity < 18.0:
			sanity = 18.0
			clamped = true
		if clamped:
			if tutorial_protect_toast_cd <= 0.0:
				tutorial_protect_toast_cd = 6.0
				toast_requested.emit("Steady yourself — you cannot die while learning the basics.", 3.5)
			state_changed.emit()
		return false
	if heat <= 0.0:
		if equipped_companion == "pabodie" and not companion_save_used:
			companion_save_used = true
			heat = 25.0
			AudioEngine.play_sfx("beacon")
			toast_requested.emit(String(ScholarRPGScript.COMPANIONS["pabodie"]["rescue_toast"]), 4.0)
			state_changed.emit()
			return false
		if is_mutator_active("permadeath"):
			trigger_ending("cold", "FROZEN IN SILENCE", cold_ending_body())
			return true
		respawn_at_checkpoint("cold")
		return false
	if sanity <= 0.0:
		if equipped_companion == "armitage" and not companion_save_used:
			companion_save_used = true
			sanity = 25.0
			AudioEngine.play_sfx("beacon")
			toast_requested.emit(String(ScholarRPGScript.COMPANIONS["armitage"]["rescue_toast"]), 4.0)
			state_changed.emit()
			return false
		if is_mutator_active("permadeath"):
			trigger_ending("madness", "THE FINAL WHISPER", "The piping consumes your mind. You lower your headlamp and walk calmly toward the crimson eyes.")
			return true
		respawn_at_checkpoint("madness")
		return false
	return false


# --- Part 5: Guided Opening Tutorial ---

func is_tutorial_active() -> bool:
	return tutorial_status == "active" and tutorial_step != "done"


func is_tutorial_step_done(step_id: String) -> bool:
	if tutorial_steps_done.has(step_id):
		return true
	return tutorial_status != "active" or tutorial_step == "done"


func is_tutorial_death_protected() -> bool:
	return chapter == 1 and is_tutorial_active() and tutorial_ruins_time < TUTORIAL_RUINS_PROTECT_MAX_SEC


func is_shoggoth_held_back() -> bool:
	return chapter == 1 and is_tutorial_death_protected() and not is_tutorial_step_done("hiding") and not escape_active


func ensure_tutorial_flare() -> void:
	if is_tutorial_active() and chapter == 1 and tutorial_step == "flares" and flares <= 0 and not tutorial_flare_gifted:
		flares = 1
		tutorial_flare_gifted = true
		toast_requested.emit("You find a spare magnesium flare in your parka pocket.", 3.5)
		state_changed.emit()


func get_tutorial_prompt() -> String:
	if not GuidedOpening.is_prompt_needed(self):
		return ""
	if (tutorial_prompt_step_shown == "" or tutorial_prompt_step_shown == tutorial_step) and tutorial_prompt_elapsed >= TUTORIAL_PROMPT_MAX_SEC:
		return ""
	return key_text(GuidedOpening.raw_prompt(tutorial_step))


func skip_tutorial(persist: bool = true) -> void:
	tutorial_status = "skipped"
	tutorial_step = "done"
	tutorial_steps_done.clear()
	tutorial_move_dist = 0.0
	tutorial_sneak_dist = 0.0
	tutorial_prompt_elapsed = 0.0
	tutorial_prompt_step_shown = "done"
	if persist:
		save_settings()
	state_changed.emit()


func replay_tutorial(persist: bool = true) -> void:
	tutorial_status = "active"
	tutorial_step = "jump" if (started and chapter == 1) else "move"
	tutorial_steps_done.clear()
	if tutorial_step == "jump":
		for sid in ["move", "use", "journal"]:
			tutorial_steps_done.append(sid)
	tutorial_move_dist = 0.0
	tutorial_sneak_dist = 0.0
	tutorial_protect_toast_cd = 0.0
	tutorial_ruins_time = 0.0
	tutorial_flare_gifted = false
	tutorial_prompt_elapsed = 0.0
	tutorial_prompt_step_shown = tutorial_step
	if persist:
		save_settings()
	state_changed.emit()


func set_tutorial_step(step_id: String, persist: bool = true) -> void:
	if not GuidedOpening.is_valid_step(step_id):
		return
	tutorial_step = step_id
	tutorial_steps_done.clear()
	if step_id == "done":
		tutorial_status = "completed"
		for sid in GuidedOpening.STEP_ORDER:
			if sid != "done":
				tutorial_steps_done.append(sid)
	else:
		tutorial_status = "active"
		var target_idx := GuidedOpening.step_index(step_id)
		for i in range(target_idx):
			var sid_prev: String = GuidedOpening.STEP_ORDER[i]
			if sid_prev != "done":
				tutorial_steps_done.append(sid_prev)
	tutorial_move_dist = 0.0
	tutorial_sneak_dist = 0.0
	tutorial_flare_gifted = false
	tutorial_prompt_elapsed = 0.0
	tutorial_prompt_step_shown = tutorial_step
	if persist:
		save_settings()
	state_changed.emit()


func _advance_tutorial_cursor() -> void:
	var prev_step := tutorial_step
	for sid in GuidedOpening.STEP_ORDER:
		if sid == "done":
			tutorial_step = "done"
			tutorial_status = "completed"
			tutorial_prompt_elapsed = 0.0
			tutorial_prompt_step_shown = "done"
			return
		if not tutorial_steps_done.has(sid):
			tutorial_step = sid
			if tutorial_step != prev_step:
				tutorial_prompt_elapsed = 0.0
				tutorial_prompt_step_shown = tutorial_step
			return


func complete_tutorial_step(step_id: String) -> bool:
	if not is_tutorial_active() or not GuidedOpening.is_valid_step(step_id) or step_id == "done":
		return false
	if tutorial_steps_done.has(step_id):
		return false
	tutorial_steps_done.append(step_id)
	if step_id == "move":
		tutorial_move_dist = 0.0
	elif step_id == "noise":
		tutorial_sneak_dist = 0.0
	_advance_tutorial_cursor()
	ensure_tutorial_flare()
	save_settings()
	state_changed.emit()
	return true


func note_tutorial_move(dx: float) -> void:
	if is_tutorial_active() and chapter == 0 and not tutorial_steps_done.has("move"):
		tutorial_move_dist += absf(dx)
		if tutorial_move_dist >= 1.2:
			complete_tutorial_step("move")


func note_tutorial_use() -> void:
	if is_tutorial_active() and chapter == 0 and not tutorial_steps_done.has("use"):
		complete_tutorial_step("use")


func note_tutorial_journal() -> void:
	if is_tutorial_active() and chapter == 0 and not tutorial_steps_done.has("journal"):
		complete_tutorial_step("journal")


func note_tutorial_jump() -> void:
	if is_tutorial_active() and chapter == 1 and not tutorial_steps_done.has("jump"):
		complete_tutorial_step("jump")


func note_tutorial_dash() -> void:
	if is_tutorial_active() and chapter == 1 and not tutorial_steps_done.has("dash"):
		complete_tutorial_step("dash")


func note_tutorial_lamp() -> void:
	if is_tutorial_active() and chapter == 1 and not tutorial_steps_done.has("lamp"):
		complete_tutorial_step("lamp")


func note_tutorial_warmth_sanity() -> void:
	if is_tutorial_active() and chapter == 1 and not tutorial_steps_done.has("warmth_sanity"):
		complete_tutorial_step("warmth_sanity")


func note_tutorial_noise(dx: float) -> void:
	if is_tutorial_active() and chapter == 1 and not tutorial_steps_done.has("noise") and sneaking:
		tutorial_sneak_dist += absf(dx)
		if tutorial_sneak_dist >= 0.55:
			complete_tutorial_step("noise")


func note_tutorial_hiding() -> void:
	if is_tutorial_active() and chapter == 1 and not tutorial_steps_done.has("hiding") and hidden_full:
		complete_tutorial_step("hiding")


func note_tutorial_flare() -> void:
	if is_tutorial_active() and chapter == 1 and not tutorial_steps_done.has("flares"):
		complete_tutorial_step("flares")


## What the player should be doing right now, for the HUD and the journal:
## "text" says it, and "x" is where to go (-1.0 when there is nowhere to go).
func current_objective() -> Dictionary:
	if not started or ended:
		return {}
	if escape_active:
		if escape_mode == "seal":
			return {"text": "Run back to Lake's Camp before the halls collapse", "x": stove_x}
		if not gate_opened:
			return {"text": "Stay alive until the gate finishes opening", "x": -1.0}
		return {"text": "Step through the open gate", "x": gate_x}
	if chapter == 0:
		var lead := next_campus_lead()
		if lead.is_empty():
			return {"text": "Preparations packed — depart via the Study door", "x": campus_lead_x("study", "campus_gate")}
		return {"text": String(lead["text"]), "x": campus_lead_x(String(lead["room"]), String(lead["kind"]))}
	if chapter == 1:
		if not has_pickaxe:
			return {"text": "Find the Ice Pick at the wrecked sled", "x": _objective_x("sled")}
		var murals_n := murals_decoded.size()
		if murals_n < 2 and not (has_specimen_notes and murals_n >= 1):
			return {"text": "Decode the wall murals in the ruins (%d of 2)" % murals_n, "x": _objective_x("mural")}
		if not gate_unlocked:
			return {"text": "Open the star lock on the Five-Pointed Gate", "x": gate_x}
		return {"text": "Make your choice at the Five-Pointed Gate", "x": gate_x}
	if chapter == 2:
		var lit_n := 0
		for b in beacons:
			if bool(b["lit"]):
				lit_n += 1
		if lit_n < beacons.size():
			return {"text": "Light the Elder Beacons (%d of %d)" % [lit_n, beacons.size()], "x": _objective_x("beacon")}
		return {"text": "Return to a beacon and decide", "x": _objective_x("beacon")}
	if chapter == 4:
		var ward_n := 0
		for b in beacons:
			if bool(b["lit"]):
				ward_n += 1
		if ward_n < beacons.size():
			return {"text": "Engage the Campus Wards (%d of %d)" % [ward_n, beacons.size()], "x": _objective_x("beacon")}
		return {"text": "Return to a Campus Ward and seal the Well", "x": _objective_x("beacon")}
	if chapter == 5:
		if not ch5_zadok_heard:
			return {"text": "Speak with Old Zadok Allen on the wharf", "x": _objective_x("innsmouth_zadok")}
		if not all_beacons_lit():
			return {"text": "Light the Harbor Channel Lamp", "x": _objective_x("beacon")}
		if not ch5_tide_surge_survived:
			return {"text": "Outlast one spring tide surge on high ground", "x": ZONE_LEN * 2.0 + 7.8}
		return {"text": "Signal the Coast Guard Cutter at Devil's Reef", "x": _objective_x("innsmouth_extract")}
	if chapter == 6:
		if ch6_horror_visible:
			return {"text": "Recite verse %d/3 at Sentinel Hill Altar" % mini(3, ch6_verses_done + 1), "x": _objective_x("dunwich_altar")}
		return {"text": "Track and dust the Horror (verse %d/3)" % mini(3, ch6_verses_done + 1), "x": ch6_horror_x}
	if chapter == 7:
		if not ch7_leaf_read:
			return {"text": "Read Eibon's Commoriom leaf", "x": _objective_x_by_id("hyp_eibon_leaf")}
		if not all_beacons_lit():
			return {"text": "Light the Hyperborean ward-brazier", "x": _objective_x("beacon")}
		if not ch7_name_learned:
			return {"text": "Learn the name from the obsidian rubbing", "x": _objective_x_by_id("hyp_obsidian_rubbing")}
		if ch7_arch_hold_timer < 25.0:
			if not ch7_flare_lit_at_arch and flares <= 0 and thermite_flares <= 0:
				return {"text": "Draw fresh flares at the ward-brazier", "x": _objective_x("beacon")}
			if not ch7_flare_lit_at_arch:
				return {"text": "Light a flare at Eibon's arch (%ds/25s)" % floori(ch7_arch_hold_timer), "x": _objective_x("hyperborea_seal")}
			return {"text": "Hold Eibon's arch by the flare (%ds/25s)" % floori(ch7_arch_hold_timer), "x": _objective_x("hyperborea_seal")}
		return {"text": "Seal Eibon's Polar Threshold", "x": _objective_x("hyperborea_seal")}
	if chapter == 8:
		if ch8_stone_strikes < 3:
			if stregoicavar_midnight_timer <= 0.0:
				if not ch8_shadow_passed_since_strike:
					return {"text": "Steady your pick (%d/3 · MIDNIGHT)" % ch8_stone_strikes, "x": _objective_x("black_stone_altar")}
				return {"text": "Strike the Black Stone (%d/3 · MIDNIGHT)" % ch8_stone_strikes, "x": _objective_x("black_stone_altar")}
			if not ch8_shadow_passed_since_strike:
				return {"text": "Wait for the shadow to pass (%d/3)" % ch8_stone_strikes, "x": _objective_x("black_stone_altar")}
			if absf(stregoicavar_shadow_x - gate_x) <= 4.5:
				return {"text": "Wait for the shadow to clear (%d/3)" % ch8_stone_strikes, "x": _objective_x("black_stone_altar")}
			return {"text": "Strike the Black Stone (%d/3 · %ds)" % [ch8_stone_strikes, ceili(stregoicavar_midnight_timer)], "x": _objective_x("black_stone_altar")}
		if stregoicavar_midnight_timer <= 0.0:
			return {"text": "Decide the Black Stone's fate (MIDNIGHT)", "x": _objective_x("black_stone_altar")}
		return {"text": "Decide the Black Stone's fate (%ds)" % ceili(stregoicavar_midnight_timer), "x": _objective_x("black_stone_altar")}
	var att_n := 0
	for p in survey_pylons:
		if bool(p["attuned"]):
			att_n += 1
	return {"text": "Attune the Astral Pylons (%d of %d)" % [att_n, survey_pylons.size()], "x": _objective_x("pylon")}


func _objective_x_by_id(hid: String) -> float:
	for h in hotspots:
		if String(h.get("id", "")) == hid:
			return float(h.get("x", -1.0))
	return -1.0


## Where the nearest thing of this kind that still needs doing is, or -1.0.
func _objective_x(kind: String) -> float:
	var best_x := -1.0
	var best_d := INF
	var beacons_done := all_beacons_lit()
	for h in hotspots:
		if String(h.get("kind", "")) != kind:
			continue
		if kind == "mural" and murals_decoded.has(h["id"]):
			continue
		if kind == "beacon" and not beacons_done:
			var b_idx := int(h.get("beacon_idx", -1))
			if b_idx >= 0 and b_idx < beacons.size() and bool(beacons[b_idx]["lit"]):
				continue
		if kind == "pylon":
			var p_idx := int(h.get("pylon_idx", -1))
			if p_idx >= 0 and p_idx < survey_pylons.size() and bool(survey_pylons[p_idx]["attuned"]):
				continue
		var d := absf(float(h["x"]) - player_x)
		if d < best_d:
			best_d = d
			best_x = float(h["x"])
	return best_x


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
		checkpoint_x = clampf(player_x, 1.5, world_len - 1.5)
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


const ArkhamAdvertiserScript := preload("res://scripts/data/arkham_advertiser.gd")
const ScholarRPGScript := preload("res://scripts/data/scholar_rpg.gd")

var scholar_skills: Dictionary = ScholarRPGScript.default_skills()
var research_xp: int = 0
var research_xp_total: int = 0
var skill_checks_passed: int = 0
var commissions_completed: Dictionary = {}
var dialogue_checks_done: Dictionary = {}
var gear_tiers: Dictionary = ScholarRPGScript.default_gear_tiers()
var dept_reputation: Dictionary = ScholarRPGScript.default_dept_reputation()
var tomes_studied: Dictionary = {}
var equipped_companion: String = "none"
var companion_save_used: bool = false
var companion_directive_used_chapters: Dictionary = {}
var armitage_ward_timer: float = 0.0
var scholar_background: String = "field_geologist"
var _applied_background_id: String = ""
var _curio_synergies_granted: Dictionary = {}


func set_scholar_background(bg_id: String, apply_bonuses: bool = true) -> bool:
	if not ScholarRPGScript.BACKGROUNDS.has(bg_id):
		return false
	var prev_id := _applied_background_id
	scholar_background = bg_id
	var bg: Dictionary = ScholarRPGScript.BACKGROUNDS[bg_id]
	if apply_bonuses:
		if prev_id != "" and prev_id != bg_id and ScholarRPGScript.BACKGROUNDS.has(prev_id):
			var prev_bg: Dictionary = ScholarRPGScript.BACKGROUNDS[prev_id]
			var prev_bonuses: Dictionary = prev_bg.get("bonuses", {})
			for psk in prev_bonuses.keys():
				scholar_skills[psk] = ScholarRPGScript.clamp_rank(int(scholar_skills.get(psk, 1)) - int(prev_bonuses[psk]))
			var pdkey := String(prev_bg.get("dept", ""))
			var pdrep := int(prev_bg.get("dept_rep", 0))
			if pdkey != "" and pdrep > 0:
				dept_reputation[pdkey] = maxi(0, get_dept_reputation(pdkey) - pdrep)
		var need_apply := prev_id != bg_id
		if not need_apply:
			var chk_bonuses: Dictionary = bg.get("bonuses", {})
			for csk in chk_bonuses.keys():
				if int(scholar_skills.get(csk, 1)) < 1 + int(chk_bonuses[csk]):
					need_apply = true
					break
			var cdkey := String(bg.get("dept", ""))
			var cdrep := int(bg.get("dept_rep", 0))
			if cdkey != "" and cdrep > 0 and get_dept_reputation(cdkey) < cdrep:
				need_apply = true
		if need_apply:
			var bonuses: Dictionary = bg.get("bonuses", {})
			for sk in bonuses.keys():
				scholar_skills[sk] = ScholarRPGScript.clamp_rank(int(scholar_skills.get(sk, 1)) + int(bonuses[sk]))
			var dkey := String(bg.get("dept", ""))
			var drep := int(bg.get("dept_rep", 0))
			if dkey != "" and drep > 0:
				dept_reputation[dkey] = get_dept_reputation(dkey) + drep
			_applied_background_id = bg_id
	toast_requested.emit("SPECIALIZATION: %s (%s)" % [String(bg["name"]), String(bg["summary"])], 3.2)
	state_changed.emit()
	return true


func ensure_default_background_applied() -> void:
	# Apply the default specialization's advertised bonus once for a fresh scholar
	# without double-granting across loads or overwriting custom choices.
	if _applied_background_id != "" or not ScholarRPGScript.BACKGROUNDS.has(scholar_background):
		return
	var bg: Dictionary = ScholarRPGScript.BACKGROUNDS[scholar_background]
	var bonuses: Dictionary = bg.get("bonuses", {})
	for sk in bonuses.keys():
		scholar_skills[sk] = ScholarRPGScript.clamp_rank(int(scholar_skills.get(sk, 1)) + int(bonuses[sk]))
	var dkey := String(bg.get("dept", ""))
	var drep := int(bg.get("dept_rep", 0))
	if dkey != "" and drep > 0:
		dept_reputation[dkey] = get_dept_reputation(dkey) + drep
	_applied_background_id = scholar_background


func get_academic_dossier() -> Dictionary:
	var bg: Dictionary = ScholarRPGScript.BACKGROUNDS.get(scholar_background, ScholarRPGScript.BACKGROUNDS["field_geologist"])
	var comp_name := "Solo Fieldwork"
	if equipped_companion != "none" and ScholarRPGScript.COMPANIONS.has(equipped_companion):
		comp_name = String(ScholarRPGScript.COMPANIONS[equipped_companion]["name"])
	return {
		"title": ScholarRPGScript.scholar_academic_title(scholar_skills, dept_reputation),
		"background_id": scholar_background,
		"background_name": String(bg["name"]),
		"companion_name": comp_name,
		"commissions_done": commissions_completed.size(),
		"research_xp_total": research_xp_total,
		"skill_checks_passed": skill_checks_passed,
		"deans_commendation": return_expedition_ngplus,
		"ngplus_term": ngplus_term_count,
	}


var return_expedition_ngplus: bool = false
var ngplus_term_count: int = 0


func start_return_expedition_ngplus() -> Dictionary:
	return_expedition_ngplus = true
	ngplus_term_count += 1
	heat = 100.0
	sanity = 100.0
	battery = 100.0
	echo = 0.0
	ended = false
	companion_save_used = false
	companion_directive_used_chapters.clear()
	armitage_ward_timer = 0.0
	tomes_studied.clear()
	hypotheses_solved.clear()
	commissions_completed.clear()
	dialogue_checks_done.clear()
	upper_caches_marked = true
	add_journal_note("ngplus_foreshadow", "mural", "1932 RETURN EXPEDITION · ALTERED RELIEFS", "Second Expedition", "Phantom REC-4 bearings already mark upper caches across the plateau, and unfamiliar friezes of Hyperborean spires and a Hungarian black stone now crowd the Antarctic bas-reliefs.")
	toast_requested.emit("1932 RETURN EXPEDITION (TERM %d) — SKILLS, GEAR & STANDING CARRIED OVER!" % ngplus_term_count, 4.2)
	save_scholar_profile()
	if started:
		save_run("1932 Return Expedition (NG+)")
	state_changed.emit()
	return {
		"term": ngplus_term_count,
		"skills": scholar_skills.duplicate(),
		"gear_tiers": gear_tiers.duplicate(),
		"dept_reputation": dept_reputation.duplicate(),
	}


var hypotheses_solved: Dictionary = {}


func has_hypothesis_clue(clue_spec: String) -> bool:
	var parts := clue_spec.split(":")
	if parts.size() < 2:
		return false
	match parts[0]:
		"plate":
			return photos_taken.has(parts[1])
		"tome":
			return tomes_studied.has(parts[1])
		"curio":
			return (load_archive().get("curios", []) as Array).has(parts[1])
		"skill":
			return parts.size() >= 3 and get_skill_rank(parts[1]) >= int(parts[2])
		"insight":
			return insight >= float(parts[1])
	return false


func can_deduce_hypothesis(hyp_id: String) -> bool:
	if hypotheses_solved.has(hyp_id):
		return false
	for h in ScholarRPGScript.CASEBOARD_HYPOTHESES:
		if String(h["id"]) == hyp_id:
			var clues: Array = h.get("clues", [])
			for c in clues:
				if not has_hypothesis_clue(String(c)):
					return false
			return true
	return false


func deduce_hypothesis(hyp_id: String) -> bool:
	if not can_deduce_hypothesis(hyp_id):
		return false
	for h in ScholarRPGScript.CASEBOARD_HYPOTHESES:
		if String(h["id"]) == hyp_id:
			hypotheses_solved[hyp_id] = true
			var xp_gain := int(h.get("xp", 35))
			var rep_gain := int(h.get("rep", 15))
			var dept_key := String(h.get("dept", "orne_library"))
			var ins_gain := float(h.get("insight", 0.0))
			var fl_gain := int(h.get("flare", 0))
			award_research_xp(xp_gain, "Hypothesis: " + String(h["title"]))
			add_dept_reputation(dept_key, rep_gain)
			if ins_gain > 0.0:
				insight = minf(100.0, insight + ins_gain)
			if fl_gain > 0:
				flares = maxi(flares, mini(5, flares + fl_gain))
			add_journal_note("hyp_" + hyp_id, "mural", "HYPOTHESIS · %s" % String(h["title"]), "Caseboard Deduction", String(h["summary"]))
			AudioEngine.play_sfx("beacon")
			toast_requested.emit("HYPOTHESIS PROVEN: %s!" % String(h["title"]), 3.8)
			state_changed.emit()
			return true
	return false


func set_equipped_companion(comp_id: String) -> bool:
	if comp_id != "none" and not ScholarRPGScript.COMPANIONS.has(comp_id):
		return false
	equipped_companion = comp_id
	if comp_id == "none":
		toast_requested.emit("EXPEDITION COMPANION: SOLO FIELDWORK", 2.4)
	else:
		var c: Dictionary = ScholarRPGScript.COMPANIONS[comp_id]
		toast_requested.emit("FIELD COMPANION ASSIGNED: %s (%s)" % [String(c["name"]), String(c["role"])], 3.0)
	state_changed.emit()
	return true


func apply_companion_perks() -> void:
	companion_save_used = false
	companion_directive_used_chapters.clear()
	armitage_ward_timer = 0.0
	if equipped_companion == "pabodie":
		charges += 1
	elif equipped_companion == "wilmarth":
		upper_caches_marked = true


func can_trigger_companion_directive() -> bool:
	if equipped_companion == "none" or not ScholarRPGScript.COMPANIONS.has(equipped_companion):
		return false
	if chapter <= 0:
		return false
	return not companion_directive_used_chapters.has(str(chapter))


func trigger_companion_directive() -> Dictionary:
	if not can_trigger_companion_directive():
		return {"ok": false, "reason": "unavailable"}
	companion_directive_used_chapters[str(chapter)] = true
	var c: Dictionary = ScholarRPGScript.COMPANIONS[equipped_companion]
	var toast := String(c.get("directive_toast", "COMPANION DIRECTIVE EXECUTED"))
	match equipped_companion:
		"armitage":
			armitage_ward_timer = 25.0
			sanity = minf(100.0, sanity + 8.0)
			AudioEngine.play_sfx("beacon")
		"pabodie":
			heat = minf(100.0, heat + 18.0)
			battery = minf(100.0, battery + 20.0)
			AudioEngine.play_sfx("flask")
		"wilmarth":
			upper_caches_marked = true
			sonar_ping_timer = maxf(sonar_ping_timer, 10.0)
			AudioEngine.play_sfx("sonar")
	toast_requested.emit(toast, 3.8)
	state_changed.emit()
	return {"ok": true, "toast": toast, "line": get_companion_field_callout(chapter)}


func claim_companion_field_supply() -> Dictionary:
	if equipped_companion == "none" or not ScholarRPGScript.COMPANIONS.has(equipped_companion):
		return {"ok": false, "reason": "no_companion"}
	if dialogue_checks_done.has("companion_field_supply"):
		return {"ok": false, "reason": "already_claimed"}
	dialogue_checks_done["companion_field_supply"] = true
	var note := ""
	match equipped_companion:
		"armitage":
			flasks = maxi(flasks, mini(4, flasks + 1))
			sanity = minf(100.0, sanity + 15.0)
			insight = minf(100.0, insight + 5.0)
			add_dept_reputation("orne_library", 15)
			award_research_xp(20, "Armitage Field Cache")
			note = "DR. ARMITAGE'S SATCHEL: +1 Kerosene Flask · +15 Sanity · +5 Insight · +15 Orne Rep"
		"pabodie":
			charges = maxi(charges, mini(5, charges + 1))
			battery = minf(100.0, battery + 25.0)
			add_dept_reputation("engineering_wing", 15)
			award_research_xp(20, "Pabodie Field Cache")
			note = "PROF. PABODIE'S CRATE: +1 Blasting Charge · +25% Battery · +15 Eng. Rep"
		"wilmarth":
			flashbulbs = maxi(flashbulbs, mini(max_flashbulbs(), flashbulbs + 2))
			flares = maxi(flares, mini(5, flares + 1))
			add_dept_reputation("folklore_dept", 15)
			award_research_xp(20, "Wilmarth Field Cache")
			note = "PROF. WILMARTH'S PACK: +2 Flashbulbs · +1 Flare · +15 Folklore Rep"
	var handoff := String(ScholarRPGScript.COMPANION_CACHE_HANDOFF.get(equipped_companion, ""))
	AudioEngine.play_sfx("flask")
	toast_requested.emit(note, 3.6)
	if handoff != "":
		var cname := String(ScholarRPGScript.COMPANIONS.get(equipped_companion, {}).get("name", equipped_companion.to_upper()))
		field_thought.emit("%s: \"%s\"" % [cname, handoff], 4.4)
	state_changed.emit()
	return {"ok": true, "note": note, "quote": handoff}


func get_companion_field_callout(ch: int = -1) -> String:
	var target_ch := chapter if ch < 0 else ch
	if equipped_companion == "none" or target_ch <= 0:
		return ""
	var lines: Dictionary = ScholarRPGScript.COMPANION_FIELD_LINES.get(equipped_companion, {})
	if not lines.has(target_ch):
		return ""
	var cname := String(ScholarRPGScript.COMPANIONS.get(equipped_companion, {}).get("name", equipped_companion.to_upper()))
	return "%s [SHORTWAVE]: \"%s\"" % [cname, String(lines[target_ch])]


func get_dept_reputation(dept_key: String) -> int:
	return maxi(0, int(dept_reputation.get(dept_key, 0)))


func get_dept_rank(dept_key: String) -> int:
	return ScholarRPGScript.dept_rank(get_dept_reputation(dept_key))


func add_dept_reputation(dept_key: String, amount: int) -> int:
	if amount <= 0 or not ScholarRPGScript.DEPARTMENTS.has(dept_key):
		return get_dept_reputation(dept_key)
	var old_rank := get_dept_rank(dept_key)
	var new_rep := get_dept_reputation(dept_key) + amount
	dept_reputation[dept_key] = new_rep
	var new_rank := get_dept_rank(dept_key)
	if new_rank > old_rank:
		var dinfo: Dictionary = ScholarRPGScript.DEPARTMENTS[dept_key]
		var title := String(dinfo["rank1_title"] if new_rank == 1 else dinfo["rank2_title"])
		toast_requested.emit("%s STANDING: %s UNLOCKED!" % [String(dinfo["name"]), title.to_upper()], 3.5)
		var lkey := "%s_%d" % [dept_key, new_rank]
		var letter: Dictionary = ScholarRPGScript.DEPT_COMMENDATION_LETTERS.get(lkey, {})
		if not letter.is_empty():
			add_journal_note("dept_letter_" + lkey, "log", String(letter["title"]), String(letter["sender"]), String(letter["body"]))
	state_changed.emit()
	return new_rep


func apply_department_perks() -> void:
	if get_dept_rank("orne_library") >= 2:
		flashbulbs = maxi(flashbulbs, mini(max_flashbulbs(), flashbulbs + 1))
		insight = minf(100.0, insight + 10.0)
	if get_dept_rank("engineering_wing") >= 1:
		charges += 1
	if get_dept_rank("engineering_wing") >= 2:
		pick_tempered = true
	if get_dept_rank("folklore_dept") >= 1:
		flares = maxi(flares, mini(5, flares + 1))
	if get_dept_rank("folklore_dept") >= 2:
		flasks = maxi(flasks, mini(4, flasks + 1))


func study_library_tome(tome_id: String) -> Dictionary:
	if tomes_studied.has(tome_id):
		return {"ok": false, "reason": "already_studied"}
	var tome: Dictionary = ScholarRPGScript.LIBRARY_TOMES.get(tome_id, {})
	if tome.is_empty():
		return {"ok": false, "reason": "unknown"}
	tomes_studied[tome_id] = true
	var xp := int(tome.get("xp_gain", 20))
	var rep := int(tome.get("rep_gain", 12))
	var dept := String(tome.get("dept", "orne_library"))
	if chapter == 0:
		advance_campus_time(1)
	add_dept_reputation(dept, rep)
	award_research_xp(xp, "Orne Library Study")
	return {"ok": true, "tome": tome, "xp": xp, "rep": rep, "dept": dept}


func get_gear_tier(gear_key: String) -> int:
	return clampi(int(gear_tiers.get(gear_key, 1)), 1, ScholarRPGScript.GEAR_TIER_MAX)


func max_flashbulbs() -> int:
	return 8 + (get_gear_tier("silver_plate_stock") - 1) * 2


func upgrade_gear_tier(gear_key: String) -> bool:
	if not ScholarRPGScript.GEAR_UPGRADES.has(gear_key):
		return false
	var cur := get_gear_tier(gear_key)
	var cost := ScholarRPGScript.gear_upgrade_cost(cur)
	if cost < 0 or research_xp < cost:
		return false
	research_xp -= cost
	var nxt := cur + 1
	gear_tiers[gear_key] = nxt
	if gear_key == "ice_pick_temper":
		pick_tempered = true
	elif gear_key == "silver_plate_stock":
		flashbulbs = mini(max_flashbulbs(), flashbulbs + 2)
	var gname := String(ScholarRPGScript.GEAR_UPGRADES[gear_key]["name"])
	toast_requested.emit("%s UPGRADED TO TIER %d / %d" % [gname, nxt, ScholarRPGScript.GEAR_TIER_MAX], 3.0)
	state_changed.emit()
	return true


func is_commission_ready(comm_id: String) -> bool:
	if commissions_completed.has(comm_id):
		return false
	var c: Dictionary = ScholarRPGScript.FACULTY_COMMISSIONS.get(comm_id, {})
	if c.is_empty():
		return false
	if c.has("req_plate"):
		var pid := String(c["req_plate"])
		if photos_taken.has(pid):
			return true
		var arch := load_archive()
		for p in arch.get("plates", []):
			if typeof(p) == TYPE_DICTIONARY and String(p.get("id", "")) == pid:
				return true
		return false
	if c.has("req_flag"):
		return bool(get(String(c["req_flag"])))
	return false


func complete_commission(comm_id: String) -> Dictionary:
	if commissions_completed.has(comm_id):
		return {}
	var c: Dictionary = ScholarRPGScript.FACULTY_COMMISSIONS.get(comm_id, {})
	if c.is_empty():
		return {}
	commissions_completed[comm_id] = true
	var patron := String(c.get("patron", ""))
	if ScholarRPGScript.PATRON_TO_DEPT.has(patron):
		add_dept_reputation(String(ScholarRPGScript.PATRON_TO_DEPT[patron]), 25)
	var xp := int(c.get("xp_reward", 40))
	award_research_xp(xp, "Commission: %s" % String(c.get("title", comm_id)))
	return c


func get_npc_skill_checks(npc_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cid in ScholarRPGScript.SKILL_DIALOGUE_CHECKS.keys():
		var chk: Dictionary = ScholarRPGScript.SKILL_DIALOGUE_CHECKS[cid]
		if String(chk.get("npc", "")) == npc_id:
			out.append(chk)
	return out


func trigger_skill_dialogue_check(check_id: String) -> Dictionary:
	var chk: Dictionary = ScholarRPGScript.SKILL_DIALOGUE_CHECKS.get(check_id, {})
	if chk.is_empty():
		return {"ok": false, "reason": "unknown"}
	var sk := String(chk.get("skill", ""))
	var req := int(chk.get("min_rank", 2))
	if not passes_skill_check(sk, req):
		return {"ok": false, "reason": "rank_too_low", "required": req, "skill": sk}
	var first_time := not dialogue_checks_done.has(check_id)
	if first_time:
		dialogue_checks_done[check_id] = true
		skill_checks_passed += 1
		var npc := String(chk.get("npc", ""))
		if ScholarRPGScript.PATRON_TO_DEPT.has(npc):
			add_dept_reputation(String(ScholarRPGScript.PATRON_TO_DEPT[npc]), 10)
		award_research_xp(int(chk.get("xp_bonus", 15)), "Faculty Discourse")
	return {"ok": true, "first_time": first_time, "response": String(chk.get("response", "")), "xp_bonus": int(chk.get("xp_bonus", 15)) if first_time else 0}


func get_skill_rank(skill_key: String) -> int:
	return ScholarRPGScript.clamp_rank(int(scholar_skills.get(skill_key, ScholarRPGScript.RANK_MIN)))


func passes_skill_check(skill_key: String, required_rank: int) -> bool:
	return get_skill_rank(skill_key) >= required_rank


func award_research_xp(amount: int, reason: String = "") -> int:
	if amount <= 0:
		return 0
	var eff := amount
	if get_dept_rank("orne_library") >= 1 and (reason.find("Plate") != -1 or reason.find("Mural") != -1):
		eff = int(roundf(float(eff) * 1.15))
	if equipped_companion == "wilmarth":
		eff = int(roundf(float(eff) * 1.10))
	if return_expedition_ngplus:
		eff = int(roundf(float(eff) * 1.25))
	research_xp += eff
	research_xp_total += eff
	if reason != "":
		toast_requested.emit("+%d RESEARCH XP · %s (Total: %d XP)" % [eff, reason, research_xp], 2.6)
	state_changed.emit()
	return eff


func upgrade_scholar_skill(skill_key: String) -> bool:
	if not ScholarRPGScript.SKILLS.has(skill_key):
		return false
	var cur := get_skill_rank(skill_key)
	var cost := ScholarRPGScript.upgrade_cost(cur)
	if cost < 0 or research_xp < cost:
		return false
	research_xp -= cost
	var nxt := cur + 1
	scholar_skills[skill_key] = nxt
	scholar_skill_upgraded.emit(skill_key, nxt)
	var sname := String(ScholarRPGScript.SKILLS[skill_key]["name"])
	toast_requested.emit("%s RAISED TO RANK %d / %d" % [sname, nxt, ScholarRPGScript.RANK_MAX], 3.0)
	state_changed.emit()
	return true


func get_scholar_summary() -> String:
	var parts: Array[String] = []
	for k in ScholarRPGScript.SKILL_ORDER:
		var abbr := String(ScholarRPGScript.SKILLS[k]["name"]).substr(0, 3)
		parts.append("%s %d" % [abbr, get_skill_rank(k)])
	return "XP %d · %s" % [research_xp, " · ".join(parts)]


func get_catwalk_field_note(ch: int, idx: int) -> Dictionary:
	return ArkhamAdvertiserScript.get_catwalk_note(ch, idx)


func trigger_ending(kind: String, title: String, body: String) -> void:
	if ended:
		return
	ended = true
	if not (kind in ["cold", "madness"]):
		award_research_xp(ScholarRPGScript.XP_CHAPTER_COMPLETE, "Expedition Concluded")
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
	var dispatch_body: String = ArkhamAdvertiserScript.format_ending_dispatch(kind, body)
	ending_triggered.emit(kind, title, dispatch_body)
	state_changed.emit()


var fx_screen_shake: bool = true
var fx_camera_roll_lock: bool = false
var fx_chromatic_aberration: bool = true
var fx_haptics: bool = true
var fx_full_advice: bool = false # true: HUD warnings always spell out the counter keys
var fx_steady_instruments: bool = false # true: disables unreliable low-Sanity HUD blips & phantom prints
var fx_cross_hatch: bool = true
var _last_insight_tier: int = 0
const INSIGHT_TIER_NAMES := ["Grounded", "Liminal", "Fractured", "Awakened"]


func pulse_haptics(weak: float, strong: float, duration: float = 0.12) -> void:
	if not fx_haptics or Input.get_connected_joypads().is_empty():
		return
	Input.start_joy_vibration(0, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), clampf(duration, 0.02, 0.45))


func trigger_hit_stop(duration: float) -> void:
	if not fx_screen_shake:
		return
	hit_stop = maxf(hit_stop, clampf(duration, 0.0, 0.06))


func compute_run_commendations(ending_kind: String = "") -> Array[String]:
	var honors: Array[String] = []
	var survived := ending_kind not in ["cold", "madness"]
	if photos_taken.size() >= 3:
		honors.append("PICKMAN'S DARKROOM")
	if murals_decoded.size() >= 3:
		honors.append("MURAL EPIGRAPHER")
	if mantles_performed >= 4:
		honors.append("ALPINE MOUNTAINEER")
	if survived and sanity >= 75.0:
		honors.append("STEADY NERVE")
	if insight >= 70.0:
		honors.append("ARCANE SCHOLAR")
	if survived and battery >= 50.0:
		honors.append("CONSERVED CARBIDE")
	return honors


func sync_insight_tier() -> int:
	var cur := get_insight_tier()
	if cur != _last_insight_tier:
		var prev := _last_insight_tier
		_last_insight_tier = cur
		if chapter != 0 and cur > prev:
			if cur >= 1:
				add_journal_note("insight_bargain_30", "note", "INSIGHT BARGAIN · LIMINAL (30+)", "Gift & Cost", "GIFT: Longer creature windups (+0.35s to react).\nCOST: Unreliable whispers and phantom perceptions begin earlier (below 45% Sanity).")
			if cur >= 2:
				add_journal_note("insight_bargain_60", "note", "INSIGHT BARGAIN · FRACTURED (60+)", "Gift & Cost", "GIFT: Hidden masonry caches resonate on your Surveyor Strip.\nCOST: Stalkers investigate Echo and sense proximity from 25% farther away.")
			if cur >= 3:
				add_journal_note("insight_bargain_85", "note", "INSIGHT BARGAIN · AWAKENED (85+)", "Gift & Cost", "GIFT: Apparatus clarity hints unlock on field puzzles.\nCOST: Reality thins—shadow spans and phantom traces intensify along the corridor.")
		insight_tier_changed.emit(cur, prev)
	return cur


func load_settings() -> void:
	SaveStore.load_settings(self)


func save_settings() -> void:
	SaveStore.save_settings(self)


func has_saved_run() -> bool:
	return not get_saved_run_summary().is_empty()


func is_save_damaged() -> bool:
	return _save_corrupt


func clear_saved_run() -> void:
	_save_corrupt = false
	SaveStore.remove_with_backups(save_run_path)


func get_saved_run_summary() -> Dictionary:
	var res := SaveStore.summarize_run(save_run_path)
	_save_corrupt = bool(res["corrupt"])
	return res["summary"] as Dictionary


var _loading_run: bool = false


func save_run(checkpoint_label: String = "Expedition Log") -> bool:
	return SaveStore.save_run(self, checkpoint_label)


func _load_run_field(field: String, value, spec: Dictionary) -> void:
	# Copies one saved value into its variable, converted to the variable's own
	# type. A value of the wrong kind (a damaged or hand-edited file) is skipped.
	var cur = get(field)
	var vt := typeof(value)
	match typeof(cur):
		TYPE_FLOAT:
			if vt == TYPE_FLOAT or vt == TYPE_INT:
				var fv := float(value)
				if spec.has("min"):
					fv = maxf(fv, float(spec["min"]))
				if spec.has("max"):
					fv = minf(fv, float(spec["max"]))
				set(field, fv)
		TYPE_INT:
			if vt == TYPE_FLOAT or vt == TYPE_INT:
				var iv := int(value)
				if spec.has("min"):
					iv = maxi(iv, int(spec["min"]))
				if spec.has("max"):
					iv = mini(iv, int(spec["max"]))
				set(field, iv)
		TYPE_BOOL:
			if vt == TYPE_BOOL:
				set(field, bool(value))
		TYPE_STRING:
			if vt == TYPE_STRING:
				set(field, String(value))
		TYPE_DICTIONARY:
			var cur_d: Dictionary = cur
			if bool(spec.get("int_set", false)):
				# JSON has no integer keys, so these are stored as a list of numbers
				if vt == TYPE_ARRAY:
					cur_d.clear()
					for k in value:
						cur_d[int(k)] = true
			elif bool(spec.get("fixed_keys", false)):
				if vt == TYPE_DICTIONARY:
					for k in cur_d.keys():
						cur_d[k] = bool((value as Dictionary).get(k, false))
			elif vt == TYPE_DICTIONARY:
				set(field, (value as Dictionary).duplicate(true))
		TYPE_ARRAY:
			if vt == TYPE_ARRAY:
				set(field, (value as Array).duplicate(true))


func load_saved_run() -> bool:
	return SaveStore.load_saved_run(self)


func load_archive() -> Dictionary:
	var res := SaveStore.read_archive(archive_path)
	_archive_corrupt = bool(res["corrupt"])
	return res["archive"] as Dictionary


func _write_archive(arch: Dictionary) -> bool:
	return SaveStore.write_archive(archive_path, arch, _archive_corrupt)


func _build_scholar_profile_dict() -> Dictionary:
	return SaveStore.build_scholar_profile_dict(self)


func save_scholar_profile() -> bool:
	var arch := load_archive()
	if _archive_corrupt:
		return false
	arch["scholar_profile"] = _build_scholar_profile_dict()
	return _write_archive(arch)


func load_scholar_profile() -> bool:
	var arch := load_archive()
	return SaveStore.apply_scholar_profile(self, arch.get("scholar_profile", {}) as Dictionary)


func unlock_curio(curio_key: String) -> bool:
	if not MiskatonicCurios.CATALOG.has(curio_key):
		return false
	var arch := load_archive()
	if _archive_corrupt:
		return false
	var curios: Array = arch["curios"]
	if curios.has(curio_key):
		return false
	curios.append(curio_key)
	arch["curios"] = curios
	return _write_archive(arch)


func _apply_single_curio(ck: String) -> void:
	match ck:
		"pickman_camera":
			flashbulbs = maxi(flashbulbs, 5)
		"armitage_seal":
			thermite_flares = maxi(thermite_flares, 1)
			insight = maxf(insight, 15.0)
		"pabodie_drill":
			charges = maxi(charges, 1)
			if has_pickaxe:
				pick_tempered = true
		"munoz_flask":
			flasks = maxi(flasks, 1)
		"innsmouth_tiara":
			insight = maxf(insight, 12.0)
		"ibn_ghazi_phial":
			thermite_flares = maxi(thermite_flares, 2)
			flashbulbs = maxi(flashbulbs, 4)
		"eibon_seal":
			flasks = maxi(flasks, 1)
			insight = maxf(insight, 10.0)
		"black_stone_shard":
			charges = maxi(charges, 1)
			if has_pickaxe:
				pick_tempered = true


func apply_equipped_curio() -> void:
	_apply_single_curio(equipped_curio)
	if secondary_curio != "none" and secondary_curio != equipped_curio:
		_apply_single_curio(secondary_curio)
		var syn := MiskatonicCurios.get_synergy(equipped_curio, secondary_curio)
		var syn_key := "%s+%s" % [equipped_curio, secondary_curio] if equipped_curio < secondary_curio else "%s+%s" % [secondary_curio, equipped_curio]
		if not syn.is_empty() and not _curio_synergies_granted.has(syn_key):
			_curio_synergies_granted[syn_key] = true
			if syn.has("insight"):
				insight = minf(100.0, insight + float(syn["insight"]))
			if syn.has("thermite_flares"):
				thermite_flares = maxi(thermite_flares, mini(4, thermite_flares + int(syn["thermite_flares"])))
			if syn.has("flasks"):
				flasks = maxi(flasks, mini(4, flasks + int(syn["flasks"])))
			if syn.has("flashbulbs"):
				flashbulbs = maxi(flashbulbs, mini(max_flashbulbs(), flashbulbs + int(syn["flashbulbs"])))
			if syn.has("charges"):
				charges += int(syn["charges"])
			if syn.has("battery"):
				battery = minf(100.0, battery + float(syn["battery"]))


func record_photo_plate(plate_id: String, title: String, motif: String, caption: String) -> bool:
	var is_new_this_run: bool = not photos_taken.has(plate_id)
	photos_taken[plate_id] = true
	var arch := load_archive()
	var plates: Array = arch.get("plates", [])
	var exists_in_arch := false
	for p in plates:
		if typeof(p) == TYPE_DICTIONARY and String(p.get("id", "")) == plate_id:
			exists_in_arch = true
			break
	if not exists_in_arch and not _archive_corrupt:
		plates.append({
			"id": plate_id,
			"title": title,
			"motif": motif,
			"caption": caption,
			"seed": seed_code,
		})
		arch["plates"] = plates
		if plates.size() >= 2:
			var curios: Array = arch["curios"]
			if not curios.has("pickman_camera"):
				curios.append("pickman_camera")
				arch["curios"] = curios
		_write_archive(arch)
	add_journal_note(
		"plate_" + plate_id,
		"photo",
		"PLATE · " + title,
		"1931 Flash Exposure",
		caption
	)
	state_changed.emit()
	return is_new_this_run


func record_ending(kind: String) -> void:
	var arch := load_archive()
	if _archive_corrupt:
		return
	var endings: Array = arch["endings"]
	if not endings.has(kind):
		endings.append(kind)
	var curios: Array = arch["curios"]
	arch["kills"] = int(arch["kills"]) + kills
	if kind in ["escape", "sea_true", "insight", "miskatonic_guardian", "innsmouth_escape", "innsmouth_bargain", "dunwich_banished", "dunwich_legacy", "hyperborea_threshold", "hyperborea_sleeper", "black_stone_shattered", "black_stone_vision"]:
		arch["cleared"] = int(arch["cleared"]) + 1
		var elapsed := maxi(1, roundi(run_elapsed_sec)) if run_elapsed_sec > 0.0 else maxi(1, int((Time.get_ticks_msec() - run_start_msec) / 1000))
		if int(arch["best_sec"]) < 0 or elapsed < int(arch["best_sec"]):
			arch["best_sec"] = elapsed
		var medals: Dictionary = arch.get("medals", {}) if arch.get("medals") is Dictionary else {}
		var ch_key := "ch%d" % chapter
		var ch_medals: Array = medals.get(ch_key, []) if medals.get(ch_key) is Array else []
		if insight >= 80.0 and not ch_medals.has("scholar"):
			ch_medals.append("scholar")
		if (stealth_evades >= 2 or echo < 35.0) and not ch_medals.has("ghost"):
			ch_medals.append("ghost")
		if heat >= 80.0 and sanity >= 80.0 and not ch_medals.has("unscathed"):
			ch_medals.append("unscathed")
		if elapsed <= 240 and not ch_medals.has("swift"):
			ch_medals.append("swift")
		medals[ch_key] = ch_medals
		arch["medals"] = medals
	if kind in ["escape", "sea_true", "insight"] and not curios.has("pabodie_drill"):
		curios.append("pabodie_drill")
	if (kind == "miskatonic_guardian" or puzzle_locks.size() >= 2) and not curios.has("armitage_seal"):
		curios.append("armitage_seal")
	if (kind == "miskatonic_guardian" or (heat > 0.0 and heat <= 25.0)) and not curios.has("munoz_flask"):
		curios.append("munoz_flask")
	if kind in ["innsmouth_escape", "innsmouth_bargain"] and not curios.has("innsmouth_tiara"):
		curios.append("innsmouth_tiara")
	if kind in ["dunwich_banished", "dunwich_legacy"] and not curios.has("ibn_ghazi_phial"):
		curios.append("ibn_ghazi_phial")
	if kind in ["hyperborea_threshold", "hyperborea_sleeper"] and not curios.has("eibon_seal"):
		curios.append("eibon_seal")
	if kind in ["black_stone_shattered", "black_stone_vision"] and not curios.has("black_stone_shard"):
		curios.append("black_stone_shard")
	arch["curios"] = curios
	arch["scholar_profile"] = _build_scholar_profile_dict()
	_write_archive(arch)


func get_unclassified_save_fields() -> Array[String]:
	# Variables of this script that no save list mentions, plus any mentioned twice.
	# The test suite requires this to be empty.
	var seen: Dictionary = {}
	var problems: Array[String] = []
	var listed: Array = []
	listed.append_array(RUN_SAVE_HEADER)
	listed.append_array(RUN_SAVE_FIELDS.keys())
	for reason in SAVE_EXEMPT_FIELDS.keys():
		listed.append_array(SAVE_EXEMPT_FIELDS[reason])
	for field in listed:
		if seen.has(field):
			problems.append("%s (listed twice)" % field)
		seen[field] = true
	var declared: Dictionary = {}
	for prop in (get_script() as Script).get_script_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			declared[String(prop["name"])] = true
	for field in declared.keys():
		if not seen.has(field):
			problems.append("%s (not in any save list)" % field)
	for field in seen.keys():
		if not declared.has(field):
			problems.append("%s (listed, but no such variable)" % field)
	for flag in WORLD_SAVE_FLAGS:
		if not declared.has(String(flag["list"])):
			problems.append("%s (WORLD_SAVE_FLAGS names a missing list)" % String(flag["list"]))
	return problems
