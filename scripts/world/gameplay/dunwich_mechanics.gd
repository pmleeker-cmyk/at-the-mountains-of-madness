class_name DunwichMechanics
extends RefCounted
## Modular gameplay mechanics for Expedition #6: The Dunwich Horror (Chapter VI).
##   1. Invisible Entity Tracking & Powder of Ibn-Ghazi Dusting (coats entity for 8.0s).
##   2. Sentinel Hill 3-Stage Counter-Incantation climax (requires dusted entity or Insight 60+).

const DUST_DURATION := 18.0
const DUST_REACH := 10.0
const ALTAR_REACH := 4.5
const INCANTATION_STAGES := 3
const SHOCK_TELEGRAPH_SEC := 0.85
const SHOCK_COOLDOWN_SEC := 4.2
const HIDE_DETECT_DIST := 10.5

var entity_x: float = 42.0
var entity_visible_timer: float = 0.0
var ground_dust_timer: float = 0.0
var incantation_stage: int = 0
var banished: bool = false
var entity_hiding: bool = false
var hide_anchor_x: float = 42.0
var shock_telegraph: float = 0.0
var attack_cd: float = 1.8
var altar_cd: float = 0.0


func reset(start_x: float = 42.0) -> void:
	entity_x = start_x
	entity_visible_timer = 0.0
	ground_dust_timer = 0.0
	incantation_stage = 0
	banished = false
	entity_hiding = false
	hide_anchor_x = start_x
	shock_telegraph = 0.0
	attack_cd = 1.8
	altar_cd = 0.0


func serialize() -> Dictionary:
	return {
		"entity_x": entity_x,
		"entity_visible_timer": entity_visible_timer,
		"ground_dust_timer": ground_dust_timer,
		"incantation_stage": incantation_stage,
		"banished": banished,
		"entity_hiding": entity_hiding,
		"hide_anchor_x": hide_anchor_x,
	}


func deserialize(data: Dictionary) -> void:
	if data.is_empty():
		return
	entity_x = float(data.get("entity_x", entity_x))
	entity_visible_timer = float(data.get("entity_visible_timer", 0.0))
	ground_dust_timer = float(data.get("ground_dust_timer", 0.0))
	incantation_stage = int(data.get("incantation_stage", 0))
	banished = bool(data.get("banished", false))
	entity_hiding = bool(data.get("entity_hiding", false))
	hide_anchor_x = float(data.get("hide_anchor_x", entity_x))
	shock_telegraph = 0.0
	attack_cd = 1.8
	altar_cd = 0.0


func is_entity_visible() -> bool:
	return entity_visible_timer > 0.0 and not banished


func dust_with_ibn_ghazi(player_x: float) -> Dictionary:
	if banished:
		return {"dusted": false, "reason": "banished"}
	ground_dust_timer = DUST_DURATION
	if absf(entity_x - player_x) > DUST_REACH:
		# Do not yank a distant hiding Horror across the map; the player must track it down.
		return {"dusted": false, "reason": "too_far", "dist": absf(entity_x - player_x), "ground_dusted": true}
	entity_hiding = false
	entity_visible_timer = DUST_DURATION
	return {"dusted": true, "visible_for": entity_visible_timer, "ground_dusted": true}


func advance_incantation(player_x: float, altar_x: float, insight: float = 0.0, respect_cd: bool = false) -> Dictionary:
	if banished:
		return {"ok": false, "stage": incantation_stage, "banished": true}
	if absf(player_x - altar_x) > ALTAR_REACH:
		return {"ok": false, "stage": incantation_stage, "banished": false, "reason": "away_from_altar"}
	if respect_cd and altar_cd > 0.0:
		return {"ok": false, "stage": incantation_stage, "banished": false, "reason": "cooldown", "remaining": altar_cd}
	if not is_entity_visible():
		return {"ok": false, "stage": incantation_stage, "banished": false, "reason": "needs_dust"}
	incantation_stage = mini(INCANTATION_STAGES, incantation_stage + 1)
	altar_cd = 1.4
	shock_telegraph = 0.0
	if incantation_stage >= INCANTATION_STAGES:
		banished = true
		entity_visible_timer = 0.0
		entity_hiding = false
	else:
		# Horror flees deep into the valley/glen after each verse and hides there until tracked down
		entity_visible_timer = 0.0
		ground_dust_timer = 0.0
		entity_hiding = true
		hide_anchor_x = 22.0 if incantation_stage == 1 else 36.0
		entity_x = hide_anchor_x
	return {"ok": true, "stage": incantation_stage, "banished": banished}


var _footstep_timer: float = 0.0
var _prowl_clock: float = 0.0


func step(dt: float, player_x: float, player_hidden: bool = false) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	if banished:
		return {"tremor": 0.0, "visible": false, "banished": true, "footstep_ripple": false, "dust_footprint": false, "shock_warn": false, "shock_hit": false}
	_prowl_clock += step_dt
	if entity_visible_timer > 0.0:
		entity_visible_timer = maxf(0.0, entity_visible_timer - step_dt)
	if ground_dust_timer > 0.0:
		ground_dust_timer = maxf(0.0, ground_dust_timer - step_dt)
	if altar_cd > 0.0:
		altar_cd = maxf(0.0, altar_cd - step_dt)
	attack_cd = maxf(0.0, attack_cd - step_dt)
	var dist := absf(entity_x - player_x)
	var moved := false
	if entity_hiding:
		# Stay hidden in the valley/glen prowling around hide_anchor_x until the player actually comes looking
		if dist <= HIDE_DETECT_DIST:
			entity_hiding = false
		else:
			var prowl_target := hide_anchor_x + sin(_prowl_clock * 0.7) * 2.4
			entity_x = move_toward(entity_x, prowl_target, 0.9 * step_dt)
			moved = true
	else:
		# Stalk slowly toward the player once discovered or dusted
		var spd := 1.15 if entity_visible_timer > 0.0 else 1.45
		if shock_telegraph <= 0.0 and dist > 3.2:
			entity_x = move_toward(entity_x, player_x, spd * step_dt)
			moved = true
	dist = absf(entity_x - player_x)
	var shock_warn := false
	var shock_hit := false
	if shock_telegraph > 0.0:
		shock_telegraph -= step_dt
		if shock_telegraph <= 0.0:
			shock_telegraph = 0.0
			attack_cd = SHOCK_COOLDOWN_SEC
			if dist <= 4.0 and not player_hidden:
				shock_hit = true
	elif not entity_hiding and dist <= 3.6 and attack_cd <= 0.0 and not player_hidden:
		shock_telegraph = SHOCK_TELEGRAPH_SEC
		shock_warn = true
	var ripple := false
	if moved and dist <= 18.0:
		_footstep_timer -= step_dt
		if _footstep_timer <= 0.0:
			_footstep_timer = 0.95
			ripple = true
	var dust_print := ripple and ground_dust_timer > 0.0
	var tremor := clampf(1.0 - dist / 14.0, 0.0, 1.0)
	return {"tremor": tremor, "visible": is_entity_visible(), "banished": false, "footstep_ripple": ripple, "dust_footprint": dust_print, "shock_warn": shock_warn, "shock_hit": shock_hit}
