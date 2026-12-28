class_name GuidedOpening
extends RefCounted
## Stage 2: A Guided Opening — ordered, action-cleared onboarding state machine
## for Miskatonic Campus (Ch. 0) and Antarctica (Ch. I).
##
## Rules enforced here:
## - Every instruction is 12 words or fewer and uses GameState.key_text() bindings.
## - Steps clear ONLY when the player performs the action, never on a timer.
## - If stuck on a step for 20 seconds, adds a hint in Prof. Dyer's voice.
## - Progress is stored in settings.cfg (never in a run save slot).
## - HUD elements reveal progressively as each mechanic is taught; real danger is never hidden.

const STUCK_HINT_SEC := 20.0

const STEP_ORDER: Array[String] = [
	"campus_move",
	"campus_telegram",
	"campus_journal",
	"campus_library_clue",
	"campus_depart",
	"ant_stove",
	"ant_thin_ice",
	"ant_ice_pick",
	"ant_mural",
	"ant_lamp_sanity",
	"ant_noise_hide",
	"ant_flare",
	"done",
]

const STEPS := {
	"campus_move": {
		"chapter": 0,
		"text": "Move around your study with [A] and [D].",
		"hint": "My legs are stiff from the train. Better walk across the study.",
		"unlocks": [],
	},
	"campus_telegram": {
		"chapter": 0,
		"text": "Read Lake's telegram beside the shortwave with [E].",
		"hint": "Lake's wireless wire sits beside the glowing shortwave to the right.",
		"unlocks": [],
	},
	"campus_journal": {
		"chapter": 0,
		"text": "Open your Field Journal with [TAB] to check leads.",
		"hint": "My caseboard, notes, and campus leads live inside the Field Journal.",
		"unlocks": ["journal"],
	},
	"campus_library_clue": {
		"chapter": 0,
		"text": "Enter Orne Library left and check one clue.",
		"hint": "Step through the left mahogany door and inspect the brass card catalogue.",
		"unlocks": ["journal"],
	},
	"campus_depart": {
		"chapter": 0,
		"text": "Depart for Antarctica from the Study door or Caseboard.",
		"hint": "S.S. Arkham waits. Use the far-right Study door, or launch from Caseboard.",
		"unlocks": ["journal"],
	},
	"ant_stove": {
		"chapter": 1,
		"text": "Warm up beside the camp stove with [E].",
		"hint": "The iron stove glows at Lake's Camp—step close and use it.",
		"unlocks": ["journal", "heat"],
	},
	"ant_thin_ice": {
		"chapter": 1,
		"text": "Jump [W] or creep [SHIFT] over cracked thin ice.",
		"hint": "Running cracks thin ice. Creep slowly across or clear it with a jump.",
		"unlocks": ["journal", "heat", "dash"],
	},
	"ant_ice_pick": {
		"chapter": 1,
		"text": "Take the Ice Pick [E] and swing it [X].",
		"hint": "Lake's ice pick rests at the wrecked sled east—claim it and swing.",
		"unlocks": ["journal", "heat", "dash", "ice_pick"],
	},
	"ant_mural": {
		"chapter": 1,
		"text": "Examine the carved wall mural with [E].",
		"hint": "Move deeper into the basalt vault and inspect the glowing five-pointed relief.",
		"unlocks": ["journal", "heat", "dash", "ice_pick", "murals"],
	},
	"ant_lamp_sanity": {
		"chapter": 1,
		"text": "Toggle your lamp [L]—light steadies your sanity.",
		"hint": "Darkness frays the nerves. Toggle the carbide headlamp once to test it.",
		"unlocks": ["journal", "heat", "dash", "ice_pick", "murals", "lamp", "sanity"],
	},
	"ant_noise_hide": {
		"chapter": 1,
		"text": "Hide in the alcove: hold [SHIFT] and douse [L].",
		"hint": "Noise draws it in. Step into a dark wall alcove, crouch, and kill the lamp.",
		"unlocks": ["journal", "heat", "dash", "ice_pick", "murals", "lamp", "sanity", "echo"],
	},
	"ant_flare": {
		"chapter": 1,
		"text": "Throw a flare [F] to drive the creature back.",
		"hint": "Tap or hold your flare binding to hurl magnesium fire into its path.",
		"unlocks": ["journal", "heat", "dash", "ice_pick", "murals", "lamp", "sanity", "echo", "flares", "pack_all"],
	},
}


static func step_index(step_id: String) -> int:
	var idx := STEP_ORDER.find(step_id)
	return idx if idx >= 0 else 0


static func next_step(step_id: String) -> String:
	var idx := step_index(step_id)
	if idx + 1 < STEP_ORDER.size():
		return STEP_ORDER[idx + 1]
	return "done"


static func unlocks_through(step_id: String) -> Dictionary:
	var out := {}
	var target := step_index(step_id)
	for i in range(mini(target + 1, STEP_ORDER.size())):
		var sid := STEP_ORDER[i]
		if STEPS.has(sid):
			for k in (STEPS[sid]["unlocks"] as Array):
				out[String(k)] = true
	return out


static func get_step_def(step_id: String) -> Dictionary:
	return STEPS.get(step_id, {})


## Word count of the raw template (treating [KEY] bindings as one word) for tests & QA.
static func instruction_word_count(step_id: String) -> int:
	var def := get_step_def(step_id)
	if def.is_empty():
		return 0
	var raw := String(def["text"]).replace("—", " ")
	var parts := raw.split(" ", false)
	return parts.size()


## Returns true if the player is currently on a safe threat practice beat in Antarctica
## (first Shoggoth stalks visibly near the first alcove without lunging or dealing damage).
static func is_safe_threat_step(step_id: String) -> bool:
	return step_id in ["ant_noise_hide", "ant_flare"]


## Returns true if a specific HUD feature should be visible during the current state.
## Real danger (low heat, low sanity, high echo, low battery) ALWAYS overrides hiding.
static func is_hud_item_visible(gs: Node, key: String) -> bool:
	if not gs.is_guided_active() or gs.chapter > 1:
		return true
	if bool(gs.guide_hud_unlocked.get("pack_all", false)):
		return true
	# Never hide a meter or indicator when real danger is active!
	match key:
		"heat":
			if gs.heat < 48.0:
				return true
		"sanity":
			if gs.sanity < 68.0:
				return true
		"echo":
			if gs.echo >= 35.0:
				return true
		"lamp":
			if gs.battery < 28.0:
				return true
		"flares":
			if gs.shoggoth_windup > 0.0 or gs.escape_active:
				return true
	return bool(gs.guide_hud_unlocked.get(key, false))
