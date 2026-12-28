class_name Survival
extends RefCounted
## Heat, battery and echo drain, first-visit observations, and ambient sound.
##
## One of the gameplay parts owned by MainGame (scripts/world/main_game.gd).

var game: MainGame
var _next_piping: float = 5.5
var _next_drip: float = 2.4
var _next_groan: float = 7.0
var _next_crackle: float = 0.8
var _insight_sense_cd: float = 0.0


func _init(main_game: MainGame) -> void:
	game = main_game


func reset() -> void:
	# Called whenever a run is built, resumed or restarted.
	_next_piping = 5.5
	_next_drip = 2.4
	_next_groan = 7.0
	_next_crackle = 0.8
	_insight_sense_cd = 0.0


func _update_survival_and_ambience(dt: float, cur_zone: Dictionary, in_ruins: bool, is_sea: bool) -> void:
	if GameState.chapter == 0:
		GameState.heat = 100.0
		GameState.sanity = 100.0
		GameState.battery = 100.0
		GameState.echo = 0.0
		var campus_arch: Dictionary = cur_zone.get("archetype", {})
		if not campus_arch.is_empty():
			var cz_idx: int = int(cur_zone["index"])
			if not GameState.visited_zones.has(cz_idx):
				GameState.visited_zones[cz_idx] = true
				if GameState.callout_cd <= 0.0:
					GameState.callout_cd = 5.0
					GameState.field_thought.emit(String(campus_arch.get("note", "")), 3.4)
		return
	var diff := GameState.get_difficulty()
	var ztype: String = String(cur_zone.get("type", ""))
	var is_rim := ztype == "rim"
	var is_miskatonic := GameState.chapter == 4
	var near_stove := GameState.chapter in [1, 4] and absf(GameState.player_x - GameState.stove_x) < 3.4
	if is_sea:
		GameState.heat = minf(100.0, GameState.heat + 0.9 * dt)
	elif near_stove:
		GameState.heat = minf(100.0, GameState.heat + 20.0 * dt)
	elif GameState.frost_buffer_timer <= 0.0:
		var arch: Dictionary = cur_zone.get("archetype", {})
		var heat_mul: float = float(arch.get("heat_mul", 1.0))
		var outdoor_mul := 1.25 if GameState.is_mutator_active("polar_night") else 1.0
		var is_temperate := GameState.chapter in [5, 6, 8]
		var base_drain := (0.28 if ztype == "miskatonic_catacombs" else 0.08) if is_miskatonic else ((0.10 if in_ruins else 0.22) if is_temperate else (0.52 if is_rim else ((0.35 * heat_mul) if in_ruins else (1.2 * outdoor_mul))))
		var curio_mul := 0.85 if (GameState.equipped_curio == "munoz_flask" or GameState.secondary_curio == "munoz_flask") else 1.0
		if GameState.equipped_outfit == "innsmouth_oilskin":
			curio_mul *= 0.90
		if GameState.has_eibon_frost_ward():
			curio_mul *= 0.75
		var fc_mul := GameState.ScholarRPGScript.fieldcraft_drain_mul(GameState.get_skill_rank("fieldcraft"))
		var lining_mul := 1.0 - float(GameState.get_gear_tier("expedition_lining") - 1) * 0.10
		var ng_heat_mul := 1.25 if GameState.return_expedition_ngplus else 1.0
		GameState.heat = maxf(0.0, GameState.heat - base_drain * curio_mul * fc_mul * lining_mul * ng_heat_mul * float(diff["heat_drain"]) * dt)
	# Heat or Sanity at zero ends the run whatever drained it (murals, the specimen, a dash, a gale).
	if GameState.check_vitals():
		return

	if GameState.armitage_ward_timer > 0.0:
		GameState.armitage_ward_timer = maxf(0.0, GameState.armitage_ward_timer - dt)
	if GameState.lamp_on and not GameState.lamp_hooded and GameState.battery > 0.0:
		var fc_bat_mul := GameState.ScholarRPGScript.fieldcraft_drain_mul(GameState.get_skill_rank("fieldcraft"))
		var lens_mul := 1.0 - float(GameState.get_gear_tier("condenser_lens") - 1) * 0.10
		var eng_mul := 0.90 if GameState.get_dept_rank("engineering_wing") >= 2 else 1.0
		var pab_mul := 0.85 if GameState.equipped_companion == "pabodie" else 1.0
		var ng_bat_mul := 1.25 if GameState.return_expedition_ngplus else 1.0
		GameState.battery = maxf(0.0, GameState.battery - 0.52 * fc_bat_mul * lens_mul * eng_mul * pab_mul * ng_bat_mul * float(diff["battery_drain"]) * dt)
		if GameState.battery <= 0.0:
			GameState.lamp_on = false
	GameState.echo = maxf(0.0, GameState.echo - 2.2 * dt)

	# First-entry solo hall archetype observation
	var arch_d: Dictionary = cur_zone.get("archetype", {})
	if not arch_d.is_empty():
		var z_idx: int = int(cur_zone["index"])
		if not GameState.visited_zones.has(z_idx):
			GameState.visited_zones[z_idx] = true
			if not GameState.hidden_full and GameState.callout_cd <= 0.0:
				GameState.callout_cd = 5.5
				GameState.field_thought.emit(String(arch_d.get("note", "")), 3.0)

	# Insight >= 60 Sixth Sense: Subsurface Resonance near unlooted secret walls
	if _insight_sense_cd > 0.0:
		_insight_sense_cd = maxf(0.0, _insight_sense_cd - dt)
	if GameState.has_insight_secret_sense() and _insight_sense_cd <= 0.0:
		for sw in GameState.secret_walls:
			if bool(sw.get("cracked", false)) and not bool(sw.get("looted", false)):
				var swx: float = float(sw["x"])
				if absf(swx - GameState.player_x) < 6.5:
					_insight_sense_cd = 10.0
					AudioEngine.play_sfx_at("radio_tune", swx - GameState.player_x, -12.0, 1.25)
					GameState.float_text_requested.emit(swx, 2.2, "HOLLOW MASONRY (INSIGHT 60+)", Color(0.80, 0.62, 1.0))
					break

	# Ambient SFX timers
	if GameState.chapter in [1, 4] and absf(GameState.player_x - GameState.stove_x) < 8.5:
		_next_crackle -= dt
		if _next_crackle <= 0.0:
			AudioEngine.play_sfx("crackle", -10.0)
			_next_crackle = randf_range(0.5, 1.4)

	if in_ruins:
		_next_drip -= dt
		if _next_drip <= 0.0:
			AudioEngine.play_sfx_at("drip", randf_range(-8.0, 8.0), -12.0, randf_range(0.85, 1.25), 60.0)
			_next_drip = randf_range(2.8, 6.5)
	else:
		_next_groan -= dt
		if _next_groan <= 0.0:
			# Open ground: the glacier groans or cracks somewhere off to one side, and gusts cross the camp
			var roll := randf()
			if GameState.chapter == 4:
				AudioEngine.play_sfx_at("thunder_far", randf_range(-8.0, 8.0), -12.0, randf_range(0.85, 1.1), 60.0)
			elif roll < 0.4:
				AudioEngine.play_sfx_at("glacier", randf_range(-8.0, 8.0), -12.0, 1.0, 60.0)
			elif roll < 0.7:
				AudioEngine.play_sfx_at("ice_creak", randf_range(-8.0, 8.0), -13.0, randf_range(0.8, 1.15), 60.0)
			else:
				AudioEngine.play_sfx_at("gust_whoosh", randf_range(-6.0, 6.0), -9.0, randf_range(0.85, 1.15), 60.0)
			_next_groan = randf_range(6.5, 13.0)

	_next_piping -= dt
	if _next_piping <= 0.0 and GameState.chapter in [1, 2, 3, 4] and (GameState.chapter >= 2 or GameState.player_x > GameState.ZONE_LEN):
		var variant := "swarm" if (GameState.echo > 65.0 or GameState.escape_active) else ("mimic" if in_ruins else "beckon")
		AudioEngine.play_tekeli_li(variant, 0.95 if (in_ruins or GameState.escape_active) else 0.6, GameState.shoggoth_x - GameState.player_x)
		_next_piping = randf_range(4.5, 7.5) if GameState.escape_active else (randf_range(11.0, 19.0) if in_ruins else randf_range(18.0, 28.0))
