class_name InnsmouthMechanics
extends RefCounted
## Modular coastal gameplay mechanics for Expedition #5: The Shadow Over Innsmouth.
## Designed to be self-contained and unit-tested independently of 3D room visuals:
##   1. Spring Tide Surge Cycles (LOW -> RISING -> SURGE -> EBBING) forcing vertical traversal.
##   2. Gilman House Door-Bolting (buy 6.0s against pursuers while escaping via upper ledges).
##   3. Devil's Reef Fog-Horn Stealth Masking (periodic loud blasts that cover movement noise).

const TIDE_LOW_DUR := 14.0
const TIDE_RISE_DUR := 5.0
const TIDE_SURGE_DUR := 8.0
const TIDE_EBB_DUR := 5.0
const TIDE_MAX_LEVEL := 1.55
const SAFE_LEDGE_Y := 1.65
const BOLT_HOLD_SECONDS := 6.0
const FOG_HORN_PERIOD := 15.5
const FOG_HORN_ACTIVE_WINDOW := 3.5

var tide_state: String = "LOW"
var tide_timer: float = TIDE_LOW_DUR
var tide_level: float = 0.0
var fog_horn_clock: float = 0.0
var look_exposure: float = 0.0
var doors: Dictionary = {} # door_id -> {id, x, bolted, hold_timer, broken}


func reset() -> void:
	tide_state = "LOW"
	tide_timer = TIDE_LOW_DUR
	tide_level = 0.0
	fog_horn_clock = 0.0
	look_exposure = 0.0
	doors.clear()


func serialize() -> Dictionary:
	return {
		"tide_state": tide_state,
		"tide_timer": tide_timer,
		"tide_level": tide_level,
		"fog_horn_clock": fog_horn_clock,
		"look_exposure": look_exposure,
		"doors": doors.duplicate(true),
	}


func deserialize(data: Dictionary) -> void:
	if data.is_empty():
		return
	tide_state = String(data.get("tide_state", "LOW"))
	tide_timer = float(data.get("tide_timer", TIDE_LOW_DUR))
	tide_level = float(data.get("tide_level", 0.0))
	fog_horn_clock = float(data.get("fog_horn_clock", 0.0))
	look_exposure = float(data.get("look_exposure", 0.0))
	var saved_doors = data.get("doors", {})
	if saved_doors is Dictionary:
		for did in saved_doors.keys():
			if doors.has(did) and saved_doors[did] is Dictionary:
				doors[did]["bolted"] = bool(saved_doors[did].get("bolted", false))
				doors[did]["hold_timer"] = float(saved_doors[did].get("hold_timer", 0.0))
				doors[did]["broken"] = bool(saved_doors[did].get("broken", false))


func add_door(door_id: String, x: float) -> void:
	doors[door_id] = {
		"id": door_id,
		"x": x,
		"bolted": false,
		"hold_timer": 0.0,
		"broken": false,
	}


func bolt_door(door_id: String) -> bool:
	if not doors.has(door_id):
		return false
	var d: Dictionary = doors[door_id]
	if bool(d["broken"]) or bool(d["bolted"]):
		return false
	d["bolted"] = true
	d["hold_timer"] = BOLT_HOLD_SECONDS
	return true


func is_door_holding(door_id: String) -> bool:
	if not doors.has(door_id):
		return false
	var d: Dictionary = doors[door_id]
	return bool(d["bolted"]) and not bool(d["broken"]) and float(d["hold_timer"]) > 0.0


func advance_pursuer(door_id: String, dt: float) -> Dictionary:
	if not doors.has(door_id):
		return {"holding": false, "breached": false, "remaining": 0.0}
	var d: Dictionary = doors[door_id]
	if bool(d["broken"]):
		return {"holding": false, "breached": true, "remaining": 0.0}
	if not bool(d["bolted"]):
		return {"holding": false, "breached": false, "remaining": 0.0}
	d["hold_timer"] = maxf(0.0, float(d["hold_timer"]) - maxf(0.0, dt))
	if float(d["hold_timer"]) <= 0.0:
		d["bolted"] = false
		d["broken"] = true
		return {"holding": false, "breached": true, "remaining": 0.0}
	return {"holding": true, "breached": false, "remaining": float(d["hold_timer"])}


func is_fog_horn_masking() -> bool:
	return fog_horn_clock >= (FOG_HORN_PERIOD - FOG_HORN_ACTIVE_WINDOW)


func is_flooding_ground(player_y: float) -> bool:
	return tide_level >= 1.25 and player_y < 0.85


func step_look(dt: float, lamp_blazing: bool, player_y: float) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	if lamp_blazing and player_y < 1.2:
		look_exposure = minf(6.0, look_exposure + 0.85 * step_dt)
	else:
		look_exposure = maxf(0.0, look_exposure - 1.15 * step_dt)
	return {"exposed": look_exposure >= 4.5, "level": look_exposure}


func step(dt: float, player_y: float) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	var warning := ""
	fog_horn_clock = fmod(fog_horn_clock + step_dt, FOG_HORN_PERIOD)

	tide_timer -= step_dt
	while tide_timer <= 0.0:
		var overflow := -tide_timer
		match tide_state:
			"LOW":
				tide_state = "RISING"
				tide_timer = TIDE_RISE_DUR - overflow
				warning = "SPRING TIDE RISING — CLIMB TO UPPER LEDGES!"
			"RISING":
				tide_state = "SURGE"
				tide_timer = TIDE_SURGE_DUR - overflow
				tide_level = TIDE_MAX_LEVEL
			"SURGE":
				tide_state = "EBBING"
				tide_timer = TIDE_EBB_DUR - overflow
			"EBBING":
				tide_state = "LOW"
				tide_timer = TIDE_LOW_DUR - overflow
				tide_level = 0.0

	match tide_state:
		"LOW":
			tide_level = 0.0
		"RISING":
			var u := clampf(1.0 - tide_timer / TIDE_RISE_DUR, 0.0, 1.0)
			tide_level = lerpf(0.0, TIDE_MAX_LEVEL, u)
		"SURGE":
			tide_level = TIDE_MAX_LEVEL
		"EBBING":
			var u2 := clampf(1.0 - tide_timer / TIDE_EBB_DUR, 0.0, 1.0)
			tide_level = lerpf(TIDE_MAX_LEVEL, 0.0, u2)

	var submerged := tide_level > 0.45 and player_y < minf(SAFE_LEDGE_Y, tide_level - 0.15)
	var heat_drain := (7.5 * step_dt) if submerged else 0.0
	return {
		"tide_state": tide_state,
		"tide_level": tide_level,
		"submerged": submerged,
		"heat_drain": heat_drain,
		"warning": warning,
		"fog_horn_masking": is_fog_horn_masking(),
	}
