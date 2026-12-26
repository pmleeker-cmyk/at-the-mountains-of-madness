class_name DunwichMechanics
extends RefCounted
## Modular gameplay mechanics for Expedition #6: The Dunwich Horror (Chapter VI).
##   1. Invisible Entity Tracking & Powder of Ibn-Ghazi Dusting (coats entity for 8.0s).
##   2. Sentinel Hill 3-Stage Counter-Incantation climax (requires dusted entity or Insight 60+).

const DUST_DURATION := 8.0
const DUST_REACH := 10.0
const ALTAR_REACH := 4.5
const INCANTATION_STAGES := 3

var entity_x: float = 42.0
var entity_visible_timer: float = 0.0
var incantation_stage: int = 0
var banished: bool = false


func reset(start_x: float = 42.0) -> void:
	entity_x = start_x
	entity_visible_timer = 0.0
	incantation_stage = 0
	banished = false


func is_entity_visible() -> bool:
	return entity_visible_timer > 0.0 and not banished


func dust_with_ibn_ghazi(player_x: float) -> Dictionary:
	if banished:
		return {"dusted": false, "reason": "banished"}
	if absf(entity_x - player_x) > DUST_REACH:
		# Pull the unseen horror closer when mineral salt hits the wind
		entity_x = move_toward(entity_x, player_x, 6.0)
		return {"dusted": false, "reason": "too_far", "dist": absf(entity_x - player_x)}
	entity_visible_timer = DUST_DURATION
	return {"dusted": true, "visible_for": entity_visible_timer}


func advance_incantation(player_x: float, altar_x: float, insight: float = 0.0) -> Dictionary:
	if banished:
		return {"ok": false, "stage": incantation_stage, "banished": true}
	if absf(player_x - altar_x) > ALTAR_REACH:
		return {"ok": false, "stage": incantation_stage, "banished": false, "reason": "away_from_altar"}
	if not is_entity_visible() and insight < 60.0:
		return {"ok": false, "stage": incantation_stage, "banished": false, "reason": "needs_dust"}
	incantation_stage = mini(INCANTATION_STAGES, incantation_stage + 1)
	if incantation_stage >= INCANTATION_STAGES:
		banished = true
		entity_visible_timer = 0.0
	return {"ok": true, "stage": incantation_stage, "banished": banished}


var _footstep_timer: float = 0.0


func step(dt: float, player_x: float) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	if banished:
		return {"tremor": 0.0, "visible": false, "banished": true, "footstep_ripple": false}
	if entity_visible_timer > 0.0:
		entity_visible_timer = maxf(0.0, entity_visible_timer - step_dt)
	# Invisible horror stalks slowly toward the player along the hillside
	var spd := 0.85 if entity_visible_timer > 0.0 else 1.45
	var moved := false
	if absf(entity_x - player_x) > 3.2:
		entity_x = move_toward(entity_x, player_x, spd * step_dt)
		moved = true
	var dist := absf(entity_x - player_x)
	var ripple := false
	if moved and dist <= 18.0:
		_footstep_timer -= step_dt
		if _footstep_timer <= 0.0:
			_footstep_timer = 0.95
			ripple = true
	var tremor := clampf(1.0 - dist / 14.0, 0.0, 1.0)
	return {"tremor": tremor, "visible": is_entity_visible(), "banished": false, "footstep_ripple": ripple}
