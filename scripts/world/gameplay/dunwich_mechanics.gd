class_name DunwichMechanics
extends RefCounted
## Modular gameplay mechanics for Expedition #6: The Dunwich Horror (Chapter VI).
##   1. Invisible Entity Tracking & Powder of Ibn-Ghazi Dusting (coats entity for 8.0s).
##   2. Sentinel Hill 3-Stage Counter-Incantation climax (requires dusted entity or Insight 60+).

const DUST_DURATION := 8.0
const DUST_REACH := 10.0
const ALTAR_REACH := 4.5
const INCANTATION_STAGES := 3
const SHOCK_TELEGRAPH_SEC := 0.85
const SHOCK_COOLDOWN_SEC := 4.2

var entity_x: float = 42.0
var entity_visible_timer: float = 0.0
var ground_dust_timer: float = 0.0
var incantation_stage: int = 0
var banished: bool = false
var shock_telegraph: float = 0.0
var attack_cd: float = 1.8
var altar_cd: float = 0.0


func reset(start_x: float = 42.0) -> void:
	entity_x = start_x
	entity_visible_timer = 0.0
	ground_dust_timer = 0.0
	incantation_stage = 0
	banished = false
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
	}


func deserialize(data: Dictionary) -> void:
	if data.is_empty():
		return
	entity_x = float(data.get("entity_x", entity_x))
	entity_visible_timer = float(data.get("entity_visible_timer", 0.0))
	ground_dust_timer = float(data.get("ground_dust_timer", 0.0))
	incantation_stage = int(data.get("incantation_stage", 0))
	banished = bool(data.get("banished", false))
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
		# Pull the unseen horror closer when mineral salt hits the wind
		entity_x = move_toward(entity_x, player_x, 6.0)
		return {"dusted": false, "reason": "too_far", "dist": absf(entity_x - player_x), "ground_dusted": true}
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
	else:
		# Horror slips back out of sight after each verse and must be found and dusted again
		entity_visible_timer = 0.0
		ground_dust_timer = 0.0
		entity_x = maxf(6.0, altar_x - 14.0 - float(incantation_stage) * 8.0)
	return {"ok": true, "stage": incantation_stage, "banished": banished}


var _footstep_timer: float = 0.0


func step(dt: float, player_x: float, player_hidden: bool = false) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	if banished:
		return {"tremor": 0.0, "visible": false, "banished": true, "footstep_ripple": false, "dust_footprint": false, "shock_warn": false, "shock_hit": false}
	if entity_visible_timer > 0.0:
		entity_visible_timer = maxf(0.0, entity_visible_timer - step_dt)
	if ground_dust_timer > 0.0:
		ground_dust_timer = maxf(0.0, ground_dust_timer - step_dt)
	if altar_cd > 0.0:
		altar_cd = maxf(0.0, altar_cd - step_dt)
	attack_cd = maxf(0.0, attack_cd - step_dt)
	# Invisible horror stalks slowly toward the player along the hillside
	var spd := 0.85 if entity_visible_timer > 0.0 else 1.45
	var moved := false
	if shock_telegraph <= 0.0 and absf(entity_x - player_x) > 3.2:
		entity_x = move_toward(entity_x, player_x, spd * step_dt)
		moved = true
	var dist := absf(entity_x - player_x)
	var shock_warn := false
	var shock_hit := false
	if shock_telegraph > 0.0:
		shock_telegraph -= step_dt
		if shock_telegraph <= 0.0:
			shock_telegraph = 0.0
			attack_cd = SHOCK_COOLDOWN_SEC
			if dist <= 4.0 and not player_hidden:
				shock_hit = true
	elif dist <= 3.6 and attack_cd <= 0.0 and not player_hidden:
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
