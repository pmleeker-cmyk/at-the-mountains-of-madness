class_name GuidedOpening
extends RefCounted
## Part 5: Short, skippable Guided Opening for first-time players.
##
## Teaches ten core actions one at a time by doing them, starting in Prof. Dyer's
## Study (Ch. 0) and continuing into Lake's Camp & the ruins (Ch. I):
##   move -> use -> journal -> jump -> dash -> lamp -> warmth_sanity -> noise -> hiding -> flares
##
## Design guarantees:
## - One short sentence per step in Dyer's voice, with live keyboard or controller bindings.
## - Each prompt appears only when needed and clears the moment the player performs the action.
## - The player cannot die while the basics are still being taught.
## - Progress lives in settings.cfg (never in a run save slot), so quitting partway resumes
##   where the player left off without touching existing saves.
## - Returning players (existing archive or save slots) skip by default.

const STEP_ORDER: Array[String] = [
	"move",
	"use",
	"journal",
	"jump",
	"dash",
	"lamp",
	"warmth_sanity",
	"noise",
	"hiding",
	"flares",
	"done",
]

const STEPS := {
	"move": {
		"chapter": 0,
		"prompt": "I should get my bearings around the study with [A] and [D].",
	},
	"use": {
		"chapter": 0,
		"prompt": "Lake's telegram waits by the shortwave — inspect it with [E].",
	},
	"journal": {
		"chapter": 0,
		"prompt": "Let me open my Field Journal with [TAB] to check my notes.",
	},
	"jump": {
		"chapter": 1,
		"prompt": "The drifts run deep here — I'll test my footing with a jump [W].",
	},
	"dash": {
		"chapter": 1,
		"prompt": "If the whiteout turns ugly, I'll need a quick dash [SPACE].",
	},
	"lamp": {
		"chapter": 1,
		"prompt": "Better test my carbide headlamp [L] before the shadows close in.",
	},
	"warmth_sanity": {
		"chapter": 1,
		"prompt": "Cold and dread wear a man down — tend the camp stove with [E].",
	},
	"noise": {
		"chapter": 1,
		"prompt": "Heavy boots carry across the ice — creep quietly with [SHIFT].",
	},
	"hiding": {
		"chapter": 1,
		"prompt": "If something hunts nearby, slip into an alcove with [SHIFT] and douse [L].",
	},
	"flares": {
		"chapter": 1,
		"prompt": "A magnesium flare will drive the dark back — throw one with [F].",
	},
}


static func is_valid_step(step_id: String) -> bool:
	return STEP_ORDER.has(step_id)


static func step_index(step_id: String) -> int:
	var idx := STEP_ORDER.find(step_id)
	return idx if idx >= 0 else 0


static func next_step(step_id: String) -> String:
	var idx := step_index(step_id)
	if idx + 1 < STEP_ORDER.size():
		return STEP_ORDER[idx + 1]
	return "done"


static func step_chapter(step_id: String) -> int:
	if not STEPS.has(step_id):
		return -1
	return int((STEPS[step_id] as Dictionary).get("chapter", -1))


static func raw_prompt(step_id: String) -> String:
	if not STEPS.has(step_id):
		return ""
	return String((STEPS[step_id] as Dictionary).get("prompt", ""))


## Returns true only when the active tutorial step is actually relevant right now,
## so prompts never nag before they are needed (e.g. Study prompts stop after
## Journal until the player arrives in Lake's Camp; stealth prompts wait until
## leaving camp or nearing alcoves/ruins).
static func is_prompt_needed(gs: Node) -> bool:
	if gs == null or not bool(gs.started) or bool(gs.ended):
		return false
	if String(gs.tutorial_status) != "active":
		return false
	var step_id := String(gs.tutorial_step)
	if step_id == "done" or not STEPS.has(step_id):
		return false
	var req_ch := step_chapter(step_id)
	if int(gs.chapter) != req_ch:
		return false
	if req_ch == 0:
		# Study steps appear only in the Study (and disappear cleanly once done).
		return String(gs.campus_room) == "study" or step_id == "journal"
	# Chapter I (Lake's Camp -> Ice -> Ruins)
	var px := float(gs.player_x)
	var ruins_x := float(gs.ruins_start_x)
	match step_id:
		"jump", "dash", "lamp", "warmth_sanity":
			return true
		"noise":
			return px >= 11.0 or float(gs.echo) >= 22.0 or px >= ruins_x - 8.0
		"hiding":
			if bool(gs.hidden) or bool(gs.hidden_full) or px >= ruins_x - 6.0:
				return true
			for a in (gs.alcoves as Array):
				if absf(float((a as Dictionary).get("x", -999.0)) - px) <= 9.0:
					return true
			return false
		"flares":
			if px >= ruins_x - 4.0 or px >= 30.0:
				return true
			if String(gs.shoggoth_state) != "PATROL" or absf(float(gs.shoggoth_x) - px) <= 22.0:
				return true
			return false
	return true
