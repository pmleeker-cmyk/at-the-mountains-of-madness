class_name Predators
extends RefCounted
## The Shoggoth's hunting behaviour, the penguins, the Elder Thing, and the
## clash between predators. Also ends the Chapter I climax.
##
## One of the gameplay parts owned by MainGame (scripts/world/main_game.gd).

var game: MainGame

var actors: Actors3D:
	get:
		return game.actors

var hud: HudUI:
	get:
		return game.hud

var world_builder: WorldBuilder3D:
	get:
		return game.world_builder
var _heartbeat_timer: float = 0.0
var _anim_clock: float = 0.0


func _init(main_game: MainGame) -> void:
	game = main_game


func reset() -> void:
	# Called whenever a run is built, resumed or restarted.
	_heartbeat_timer = 0.0


func _move_shoggoth_step(step_dx: float, dt: float) -> void:
	var prev_x := GameState.shoggoth_x
	var next_x := clampf(prev_x + step_dx, 2.5, GameState.world_len - 2.5)
	for bh in GameState.bulkheads:
		if bool(bh["closed"]) and not bool(bh["broken"]):
			var bx: float = float(bh["x"])
			var blocked := (prev_x < bx - 1.0 and next_x >= bx - 1.35) or (prev_x > bx + 1.0 and next_x <= bx + 1.35)
			if blocked:
				next_x = bx - 1.35 if prev_x < bx else bx + 1.35
				GameState.shoggoth_lunging = 0.0
				bh["hp"] = float(bh["hp"]) - dt * 0.72
				if randf() < dt * 2.5:
					GameState.shake = maxf(GameState.shake, 0.35)
					AudioEngine.play_sfx("stone")
					actors.spawn_debris(bx, 1.6, Color(0.14, 0.17, 0.20), 5)
				if float(bh["hp"]) <= 0.0:
					bh["broken"] = true
					bh["closed"] = false
					AudioEngine.play_sfx("explosion")
					actors.spawn_debris(bx, 1.8, Color(0.14, 0.17, 0.20), 14)
					GameState.shake = maxf(GameState.shake, 0.9)
					GameState.float_text_requested.emit(bx, 2.8, "BULKHEAD SHATTERED!", Color(0.95, 0.41, 0.33))
					world_builder.refresh_prop_visuals()
				break
	if GameState.chapter == 5 and game != null and game.innsmouth != null and game.innsmouth.is_door_holding("gilman_204"):
		var gd: Dictionary = game.innsmouth.doors.get("gilman_204", {})
		var dx_door: float = float(gd.get("x", -999.0))
		if dx_door > 0.0:
			var door_blocked := (prev_x < dx_door - 0.9 and next_x >= dx_door - 1.25) or (prev_x > dx_door + 0.9 and next_x <= dx_door + 1.25)
			if door_blocked:
				next_x = dx_door - 1.25 if prev_x < dx_door else dx_door + 1.25
				GameState.shoggoth_lunging = 0.0
	GameState.shoggoth_x = next_x
	if GameState.chapter in [1, 2, 3, 4] and absf(next_x - prev_x) > 0.0004:
		actors.spawn_shoggoth_trail(next_x, 0.0)


func _update_shoggoth(dt: float, in_ruins: bool) -> void:
	if GameState.chapter in [0, 6, 8]:
		return
	var diff := GameState.get_difficulty()
	var lit_beacons := 0
	if GameState.chapter in [2, 4]:
		for b in GameState.beacons:
			if b["lit"]:
				lit_beacons += 1
	elif GameState.chapter == 3:
		for p in GameState.survey_pylons:
			if bool(p["attuned"]):
				lit_beacons += 1
	var ch_mul := (1.0 + float(lit_beacons) * 0.22) if GameState.chapter >= 2 else 1.0
	var mut_mul := 1.18 if GameState.is_mutator_active("blood_echo") else 1.0
	var shog_mul: float = minf(1.58, float(diff["shog_speed_mul"]) * ch_mul * mut_mul)

	GameState.shoggoth_lash_cd = maxf(0.0, GameState.shoggoth_lash_cd - dt)
	GameState.shoggoth_recoil = maxf(0.0, GameState.shoggoth_recoil - dt)
	GameState.shoggoth_stun_immunity = maxf(0.0, GameState.shoggoth_stun_immunity - dt)
	if GameState.player_y >= 1.75 and not GameState.hidden_full:
		GameState.catwalk_linger_timer += dt
	else:
		GameState.catwalk_linger_timer = maxf(0.0, GameState.catwalk_linger_timer - dt * 2.0)

	if GameState.shoggoth_investigate_timer > 0.0:
		GameState.shoggoth_investigate_timer = maxf(0.0, GameState.shoggoth_investigate_timer - dt)

	if GameState.shoggoth_stun > 0.0:
		GameState.shoggoth_state = "STUNNED"
		GameState.shoggoth_windup = 0.0
		GameState.shoggoth_lunging = 0.0
		GameState.shoggoth_lash_windup = 0.0
		GameState.shoggoth_lash_active = 0.0
		GameState.shoggoth_check_warn = 0.0
	elif GameState.shoggoth_recoil > 0.0:
		GameState.shoggoth_state = "STALK"
		GameState.shoggoth_windup = 0.0
		GameState.shoggoth_lunging = 0.0
		GameState.shoggoth_lash_windup = 0.0
		GameState.shoggoth_lash_active = 0.0
		GameState.shoggoth_check_warn = 0.0
		var recoil_dir := 1.0 if GameState.shoggoth_x >= GameState.player_x else -1.0
		_move_shoggoth_step(recoil_dir * 1.15 * dt, dt)
	elif GameState.is_shoggoth_held_back():
		GameState.shoggoth_windup = 0.0
		GameState.shoggoth_lunging = 0.0
		GameState.shoggoth_lash_windup = 0.0
		GameState.shoggoth_lash_active = 0.0
		GameState.shoggoth_check_warn = 0.0
		GameState.shoggoth_state = "STALK"
		_move_shoggoth_step(float(GameState.shoggoth_patrol_dir) * 1.4 * float(diff["shog_speed_mul"]) * dt, dt)
		if GameState.shoggoth_x < GameState.ruins_start_x + 4.5:
			GameState.shoggoth_patrol_dir = 1
		if GameState.shoggoth_x > GameState.gate_x - 2.5:
			GameState.shoggoth_patrol_dir = -1
	elif in_ruins or GameState.escape_active:
		# Vertical Catwalk Lash telegraphed strike & impact resolution
		if GameState.shoggoth_lash_windup > 0.0:
			GameState.shoggoth_lash_windup -= dt
			GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 1.8)
			if GameState.shoggoth_lash_windup <= 0.0:
				GameState.shoggoth_lash_active = 0.42
				AudioEngine.play_tekeli_li("swarm", 1.05, GameState.shoggoth_lash_x - GameState.player_x)
				GameState.shake = maxf(GameState.shake, 0.48)
		elif GameState.shoggoth_lash_active > 0.0:
			GameState.shoggoth_lash_active = maxf(0.0, GameState.shoggoth_lash_active - dt)
			if absf(GameState.player_x - GameState.shoggoth_lash_x) < 1.15 and absf(GameState.player_y - GameState.shoggoth_lash_y) < 0.95 and GameState.dash_timer <= 0.0:
				GameState.take_damage(18.0, 15.0, "CATWALK GRASP!", GameState.shoggoth_lash_x)
				GameState.shoggoth_lash_active = 0.0
				GameState.shoggoth_recoil = 1.4

		var dist_p := absf(GameState.shoggoth_x - GameState.player_x)
		var lamp_spot := GameState.lamp_on and GameState.battery > 0.0 and dist_p < 13.0 and (1 if GameState.shoggoth_x >= GameState.player_x else -1) == GameState.player_dir and not GameState.in_low_tunnel

		if GameState.hidden_full and not GameState.escape_active:
			GameState.shoggoth_windup = 0.0
			GameState.shoggoth_lunging = 0.0
			GameState.shoggoth_lash_windup = 0.0
			GameState.shoggoth_lash_active = 0.0
			if GameState.shoggoth_was_hunting:
				GameState.shoggoth_was_hunting = false
				GameState.shoggoth_investigate_x = GameState.player_x
				GameState.shoggoth_investigate_timer = randf_range(6.0, 10.0)
			if GameState.shoggoth_check_warn > 0.0:
				GameState.shoggoth_state = "INVESTIGATE"
				GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 1.8)
				GameState.shoggoth_check_warn = maxf(0.0, GameState.shoggoth_check_warn - dt)
				if GameState.shoggoth_check_warn <= 0.0:
					if absf(GameState.shoggoth_x - GameState.player_x) < 2.6:
						GameState.take_damage(20.0, 16.0, "COVER BREACHED!", GameState.shoggoth_x)
						GameState.shoggoth_recoil = 1.4
					GameState.shoggoth_investigate_timer = 0.0
			elif GameState.shoggoth_investigate_timer > 0.0:
				GameState.shoggoth_state = "INVESTIGATE"
				if absf(GameState.shoggoth_x - GameState.shoggoth_investigate_x) > 1.2:
					_move_shoggoth_step(signf(GameState.shoggoth_investigate_x - GameState.shoggoth_x) * 3.0 * float(diff["shog_speed_mul"]) * mut_mul * dt, dt)
				elif absf(GameState.shoggoth_x - GameState.player_x) < 2.4 and GameState.shoggoth_check_warn <= 0.0:
					GameState.shoggoth_check_warn = 1.5
					AudioEngine.play_sfx_at("telegraph", GameState.shoggoth_x - GameState.player_x, -3.5)
					GameState.float_text_requested.emit(GameState.shoggoth_x, 2.55, "CHECKING COVER!", Color(0.95, 0.44, 0.36))
					GameState.toast_requested.emit("It pauses by your hiding place — move before it checks!", 1.8)
			else:
				GameState.shoggoth_state = "STALK"
				_move_shoggoth_step(float(GameState.shoggoth_patrol_dir) * 2.1 * float(diff["shog_speed_mul"]) * mut_mul * dt, dt)
				if GameState.shoggoth_x < GameState.ruins_start_x + 2.5:
					GameState.shoggoth_patrol_dir = 1
				if GameState.shoggoth_x > GameState.gate_x - 2.5:
					GameState.shoggoth_patrol_dir = -1
			if absf(GameState.shoggoth_x - GameState.player_x) < 3.4:
				_heartbeat_timer -= dt
				if _heartbeat_timer <= 0.0:
					_heartbeat_timer = 0.72
					AudioEngine.play_sfx("heartbeat")
				if GameState.unseen_cd <= 0.0 and absf(GameState.shoggoth_x - GameState.player_x) < 1.65 and GameState.shoggoth_check_warn <= 0.0:
					GameState.unseen_cd = 5.5
					GameState.stealth_evades += 1
					GameState.echo = maxf(0.0, GameState.echo - 18.0)
					GameState.float_text_requested.emit(GameState.player_x, 2.3, "UNSEEN", Color(0.62, 0.78, 0.85))
		elif GameState.shoggoth_windup > 0.0:
			# 0.65s telegraphed crimson coil before striking
			GameState.shoggoth_check_warn = 0.0
			GameState.shoggoth_was_hunting = true
			GameState.shoggoth_state = "WINDUP"
			GameState.shoggoth_windup -= dt
			GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 1.5)
			if GameState.shoggoth_windup <= 0.0:
				GameState.shoggoth_state = "LUNGE"
				GameState.shoggoth_lunging = 0.62
				if GameState.chapter in [1, 2, 3, 4]:
					AudioEngine.play_tekeli_li("swarm", 1.1, GameState.shoggoth_x - GameState.player_x)
				else:
					AudioEngine.play_sfx_at("clash_roar", GameState.shoggoth_x - GameState.player_x, -4.0)
				GameState.shake = maxf(GameState.shake, 0.55)
		elif GameState.shoggoth_lunging > 0.0:
			GameState.shoggoth_check_warn = 0.0
			GameState.shoggoth_was_hunting = true
			GameState.shoggoth_state = "LUNGE"
			GameState.shoggoth_lunging -= dt
			var lunge_spd := (6.5 if GameState.escape_active else 6.0) * shog_mul
			if GameState.difficulty == "standard" and not GameState.escape_active:
				lunge_spd = minf(lunge_spd, 6.8)
			_move_shoggoth_step(signf(GameState.player_x - GameState.shoggoth_x) * lunge_spd * dt, dt)
			var hit_sx := float(game.mythos.stalker.get("x", GameState.shoggoth_x)) if (GameState.chapter in [5, 7] and game.mythos != null and not game.mythos.stalker.is_empty()) else GameState.shoggoth_x
			if absf(hit_sx - GameState.player_x) < 1.4 and GameState.player_y < 1.85:
				if GameState.chapter == 5:
					GameState.take_damage(22.0, 18.0, "DEEP ONE!", hit_sx)
				elif GameState.chapter == 7:
					GameState.take_damage(22.0, 18.0, "VOORMIS!", hit_sx)
				else:
					GameState.take_damage(22.0, 18.0, "SHOGGOTH!", hit_sx)
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + (3.0 if GameState.player_x < hit_sx else -3.0), 2.5, GameState.world_len - 2.5)
				GameState.shoggoth_lunging = 0.0
				GameState.shoggoth_recoil = 1.4
		else:
			GameState.shoggoth_check_warn = 0.0
			GameState.shoggoth_lunge_cd -= dt
			var hunt_prox := 8.5 * GameState.get_insight_hearing_mul()
			var hunting := GameState.escape_active or GameState.echo >= 58.0 or (dist_p < hunt_prox and not GameState.in_low_tunnel) or lamp_spot
			var is_shog_ch := GameState.chapter in [1, 2, 3, 4]
			if hunting:
				GameState.shoggoth_was_hunting = true
				GameState.shoggoth_state = "HUNT"
				if GameState.escape_active:
					GameState.shake = maxf(GameState.shake, 0.22)
				var chase_spd := 0.0
				if GameState.escape_active:
					if GameState.escape_mode == "seal":
						# Pace the collapse chase to hover ~5 m behind a good run (6.8 m/s)
						if dist_p > 7.5:
							chase_spd = 7.3
						elif dist_p < 4.2:
							chase_spd = 4.6
						else:
							chase_spd = 6.1
					else:
						chase_spd = 4.4 * shog_mul
				else:
					var base_hunt := clampf(3.6 + (GameState.echo / 100.0) * 2.0, 3.6, 5.6)
					chase_spd = base_hunt * shog_mul
					if GameState.difficulty == "standard":
						chase_spd = minf(chase_spd, 6.3)
				if dist_p > 1.3 and GameState.shoggoth_lash_windup <= 0.0:
					_move_shoggoth_step(signf(GameState.player_x - GameState.shoggoth_x) * chase_spd * dt, dt)
				if is_shog_ch and GameState.player_y >= 1.75 and dist_p < 4.5 and GameState.catwalk_linger_timer >= 1.35 and GameState.shoggoth_lash_cd <= 0.0 and GameState.shoggoth_lash_windup <= 0.0 and GameState.shoggoth_lash_active <= 0.0:
					GameState.shoggoth_lash_windup = 0.85 + GameState.get_insight_windup_bonus()
					GameState.shoggoth_lash_x = GameState.player_x
					GameState.shoggoth_lash_y = GameState.player_y
					GameState.shoggoth_lash_cd = 5.6
					GameState.shoggoth_flash = 2.6
					GameState.shake = maxf(GameState.shake, 0.24)
					AudioEngine.play_sfx("lash_warn")
				elif GameState.shoggoth_lunge_cd <= 0.0 and dist_p <= 4.8 and GameState.player_y < 1.85:
					GameState.shoggoth_lunge_cd = 4.8 if GameState.escape_active else maxf(3.8, 6.6 - float(lit_beacons) * 1.1)
					GameState.shoggoth_windup = 0.65 + GameState.get_insight_windup_bonus()
					GameState.shoggoth_state = "WINDUP"
					GameState.shoggoth_flash = 2.5
					GameState.shake = maxf(GameState.shake, 0.22)
					AudioEngine.play_sfx_at("telegraph", GameState.shoggoth_x - GameState.player_x, -4.0)
					if is_shog_ch:
						AudioEngine.play_tekeli_li("mimic", 1.0, GameState.shoggoth_x - GameState.player_x)
			elif GameState.shoggoth_investigate_timer > 0.0 and absf(GameState.shoggoth_x - GameState.shoggoth_investigate_x) > 1.2:
				GameState.shoggoth_was_hunting = false
				GameState.shoggoth_state = "INVESTIGATE"
				_move_shoggoth_step(signf(GameState.shoggoth_investigate_x - GameState.shoggoth_x) * 2.8 * shog_mul * dt, dt)
			else:
				if GameState.shoggoth_was_hunting:
					GameState.shoggoth_was_hunting = false
					GameState.shoggoth_investigate_x = GameState.player_x
					GameState.shoggoth_investigate_timer = randf_range(6.0, 10.0)
				GameState.shoggoth_state = "STALK"
				_move_shoggoth_step(float(GameState.shoggoth_patrol_dir) * 1.8 * shog_mul * dt, dt)
				if GameState.shoggoth_x < GameState.ruins_start_x + 2.5:
					GameState.shoggoth_patrol_dir = 1
				if GameState.shoggoth_x > GameState.gate_x - 2.5:
					GameState.shoggoth_patrol_dir = -1

			var contact_sx := float(game.mythos.stalker.get("x", GameState.shoggoth_x)) if (GameState.chapter in [5, 7] and game.mythos != null and not game.mythos.stalker.is_empty()) else GameState.shoggoth_x
			if absf(contact_sx - GameState.player_x) < 1.4 and GameState.player_y < 1.85:
				if GameState.chapter == 5:
					GameState.take_damage(22.0, 18.0, "DEEP ONE!", contact_sx)
				elif GameState.chapter == 7:
					GameState.take_damage(22.0, 18.0, "VOORMIS!", contact_sx)
				else:
					GameState.take_damage(22.0, 18.0, "SHOGGOTH!", contact_sx)
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + (2.8 if GameState.player_x < contact_sx else -2.8), 2.5, GameState.world_len - 2.5)
				GameState.shoggoth_recoil = 1.4

	# Climax victory & Chapter II Gate Descent
	if GameState.escape_active:
		if GameState.escape_mode == "seal" and GameState.player_x < 8.4:
			GameState.trigger_ending("escape", "EXPEDITION SURVIVOR", "You outrun the collapsing basalt halls, sprint across the glacial drift back to Lake's Camp, and roar skyward into the polar gale. The five-pointed gate is sealed — %d severed." % GameState.kills)
			return
		if GameState.escape_mode == "open":
			if not GameState.gate_opened:
				GameState.gate_open_timer = maxf(0.0, GameState.gate_open_timer - dt)
				if GameState.gate_open_timer <= 0.0:
					GameState.gate_opened = true
					AudioEngine.play_tekeli_li("beckon", 1.0, 0.0)
					GameState.toast_requested.emit("THE FIVE-POINTED GATE HAS OPENED — STEP THROUGH!", 3.5)
			elif GameState.player_x >= GameState.gate_x - 1.1:
				GameState.enter_subterranean_sea()


func trigger_creature_clash() -> bool:
	if actors == null or actors.elder_node.is_empty():
		return false
	var et := actors.elder_node
	var cx := (float(et["x"]) + GameState.shoggoth_x) * 0.5
	GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 4.8)
	GameState.shoggoth_windup = 0.0
	GameState.shoggoth_lunging = 0.0
	GameState.shoggoth_lash_windup = 0.0
	GameState.shoggoth_lash_active = 0.0
	GameState.shoggoth_state = "STUNNED"
	GameState.shoggoth_flash = 3.2
	et["clash_timer"] = 1.8
	et["retreat"] = 5.2
	et["drone_windup"] = 0.0
	et["target_y"] = 2.35
	et["dir"] = 1 if float(et["x"]) >= GameState.shoggoth_x else -1
	var shog_push := -float(et["dir"])
	GameState.shoggoth_x = clampf(GameState.shoggoth_x + shog_push * 3.4, 2.5, GameState.world_len - 2.5)
	GameState.elder_clash_cd = 14.0
	var first_clash := GameState.creature_clashes == 0
	GameState.creature_clashes += 1
	var ins_gain := 12.0 if first_clash else 4.0
	GameState.insight = minf(100.0, GameState.insight + ins_gain)
	if first_clash:
		GameState.add_journal_note(
			"predator_clash",
			"mural",
			"ANCIENT MASTER & REBEL SERVANT",
			"+12 Insight",
			"In the pitch dark, the awakened five-winged Old One collided violently with its rebellious protoplasmic creation—fluting a piercing command chord before banking into the upper vaults."
		)
	AudioEngine.play_sfx("clash_roar")
	actors.spawn_debris(cx, 1.5, Color(0.54, 0.88, 0.96), 8)
	actors.spawn_debris(cx, 1.1, Color(0.08, 0.04, 0.06), 8)
	GameState.shake = maxf(GameState.shake, 0.72)
	GameState.float_text_requested.emit(cx, 2.8, "ANCIENT CLASH! +%d INS" % roundi(ins_gain), Color(0.76, 0.56, 1.0))
	GameState.toast_requested.emit("ELDER THING & SHOGGOTH CLASH — Predator stunned, bypass open!", 3.2)
	hud.refresh()
	return true


func _update_creatures(dt: float) -> void:
	var penguin_bypass := GameState.in_low_tunnel or GameState.player_y >= 1.85
	var predator_hunting := GameState.shoggoth_state in ["HUNT", "WINDUP", "LUNGE"]
	for pg in actors.penguin_nodes:
		pg["shriek_cd"] = maxf(0.0, float(pg["shriek_cd"]) - dt)
		var shog_close := predator_hunting and absf(float(pg["x"]) - GameState.shoggoth_x) < 22.0
		pg["huddled"] = shog_close
		var spd: float = 0.0 if shog_close else (2.4 if float(pg["startled"]) > 0.0 else float(pg["speed"]))
		if float(pg["startled"]) > 0.0:
			pg["startled"] = float(pg["startled"]) - dt
		pg["x"] = float(pg["x"]) + float(pg["dir"]) * spd * dt
		if float(pg["x"]) <= float(pg["min_x"]):
			pg["x"] = float(pg["min_x"])
			pg["dir"] = 1
		if float(pg["x"]) >= float(pg["max_x"]):
			pg["x"] = float(pg["max_x"])
			pg["dir"] = -1
		var pnode: Node3D = pg["node"]
		_anim_clock += dt
		var hop := absf(sin(_anim_clock * 22.0)) * 0.28 if float(pg["startled"]) > 0.0 else 0.0
		pnode.position = Vector3(float(pg["x"]), hop, -0.35)
		pnode.rotation.y = 0.0 if int(pg["dir"]) >= 0 else PI

		if not shog_close and not GameState.hidden_full and not penguin_bypass and float(pg["shriek_cd"]) <= 0.0:
			var d := absf(float(pg["x"]) - GameState.player_x)
			var facing := (1 if float(pg["x"]) >= GameState.player_x else -1) == GameState.player_dir
			var lamp_flash := GameState.lamp_on and GameState.battery > 0.0 and facing and d < 4.0
			var bump := d < 1.35 and not GameState.sneaking and GameState.player_y < 0.75
			if lamp_flash or bump:
				pg["startled"] = 2.6
				pg["shriek_cd"] = 6.5
				pg["dir"] = 1 if float(pg["x"]) >= GameState.player_x else -1
				AudioEngine.play_sfx_at("penguin", float(pg["x"]) - GameState.player_x)
				GameState.emit_echo(float(pg["x"]), 30.0, 9.5)
				GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 2.2)
				GameState.float_text_requested.emit(float(pg["x"]), 2.2, "SHRIEK! +ECHO", Color(0.85, 0.90, 0.94))
				if GameState.callout_cd <= 0.0:
					GameState.callout_cd = 4.0
					GameState.field_thought.emit("Kill the headlamp [L]—my beam startled the blind bird!", 2.5)

	if not actors.elder_node.is_empty():
		var et := actors.elder_node
		et["drone_cd"] = maxf(0.0, float(et["drone_cd"]) - dt)
		et["alert"] = maxf(0.0, float(et["alert"]) - dt * 1.4)
		et["clash_timer"] = maxf(0.0, float(et.get("clash_timer", 0.0)) - dt)

		var ed := absf(float(et["x"]) - GameState.player_x)
		var desired_y := 0.0
		if float(et["retreat"]) > 0.0:
			desired_y = 2.25
		elif not GameState.hidden_full and not GameState.in_low_tunnel and GameState.player_y >= 1.65 and ed < 10.5:
			desired_y = 2.10
		elif sin(_anim_clock * 0.7) > 0.65:
			desired_y = 1.95
		var prev_et_y := float(et.get("y", 0.0))
		if desired_y > 1.0 and prev_et_y < 0.25 and ed < 12.0:
			AudioEngine.play_sfx_at("elder_wing", float(et["x"]) - GameState.player_x, -7.0)
		et["target_y"] = desired_y
		et["y"] = move_toward(prev_et_y, desired_y, 2.35 * dt)

		if float(et["retreat"]) > 0.0:
			et["retreat"] = float(et["retreat"]) - dt
			et["drone_windup"] = 0.0
			et["x"] = clampf(float(et["x"]) + float(et["dir"]) * 3.8 * dt, float(et["min_x"]), float(et["max_x"]))
		else:
			var charging := float(et.get("drone_windup", 0.0)) > 0.0
			var move_spd := 0.45 if charging else (2.65 if float(et["alert"]) > 0.0 else 1.25)
			et["x"] = float(et["x"]) + float(et["dir"]) * move_spd * dt
			if float(et["x"]) <= float(et["min_x"]):
				et["x"] = float(et["min_x"])
				et["dir"] = 1
			if float(et["x"]) >= float(et["max_x"]):
				et["x"] = float(et["max_x"])
				et["dir"] = -1
			var same_tier := absf(GameState.player_y - float(et["y"])) <= 1.35
			var lit := GameState.lamp_on and GameState.battery > 0.0 and ed < 8.0 and (1 if float(et["x"]) >= GameState.player_x else -1) == GameState.player_dir and same_tier
			var provoked := (not GameState.hidden_full) and (not GameState.in_low_tunnel) and same_tier and (lit or ed < 1.65)
			if GameState.elder_pacified:
				# Reconciled with the reed pipe: it goes about its patrol and leaves Dyer alone
				et["alert"] = 0.0
				et["drone_windup"] = 0.0
				if ed < 3.2 and same_tier and float(et["drone_cd"]) <= 0.0:
					et["drone_cd"] = 7.5
					GameState.float_text_requested.emit(float(et["x"]), float(et["y"]) + 2.6, "HARMONIC KINSHIP", Color(0.61, 0.90, 0.93))
			elif charging:
				if not provoked:
					et["drone_windup"] = 0.0
					GameState.float_text_requested.emit(float(et["x"]), float(et["y"]) + 2.4, "PIPING BROKEN!", Color(0.61, 0.90, 0.93))
				else:
					et["alert"] = maxf(float(et["alert"]), 1.2)
					et["dir"] = 1 if GameState.player_x >= float(et["x"]) else -1
					et["drone_windup"] = float(et["drone_windup"]) - dt
					if float(et["drone_windup"]) <= 0.0:
						et["drone_windup"] = 0.0
						et["drone_cd"] = 3.2
						AudioEngine.play_sfx_at("elder", float(et["x"]) - GameState.player_x)
						actors.spawn_sonic_pulse(float(et["x"]), float(et["y"]) + 1.85, Color(0.95, 0.38, 0.36, 0.90), 3.4)
						GameState.emit_echo(float(et["x"]), 12.0, 7.0)
						GameState.take_damage(4.0, 12.0, "ELDER DRONE", float(et["x"]))
			elif provoked:
				et["alert"] = 2.2
				et["dir"] = 1 if GameState.player_x >= float(et["x"]) else -1
				if float(et["drone_cd"]) <= 0.0:
					et["drone_windup"] = 0.85 + GameState.get_insight_windup_bonus()
					AudioEngine.play_sfx_at("telegraph", float(et["x"]) - GameState.player_x, -5.0)
					actors.spawn_sonic_pulse(float(et["x"]), float(et["y"]) + 1.85, Color(0.42, 0.92, 0.98, 0.88), 2.5)
					GameState.float_text_requested.emit(float(et["x"]), float(et["y"]) + 2.55, "PIPING! DOUSE [L] / FLASH [V]", Color(0.55, 0.94, 1.0))
					if GameState.callout_cd <= 0.0:
						GameState.callout_cd = 4.5
						GameState.field_thought.emit("Douse the headlamp [L], flash [V], or slide through the low arch culvert!", 2.4)

		for fl in actors.flares:
			if absf(float(et["x"]) - float(fl["x"])) < 5.2 and float(et["retreat"]) <= 0.0:
				et["retreat"] = 4.0
				et["drone_windup"] = 0.0
				et["dir"] = 1 if float(et["x"]) >= float(fl["x"]) else -1
				AudioEngine.play_sfx("elder")
				GameState.float_text_requested.emit(float(et["x"]), float(et["y"]) + 2.4, "REPELLED", Color(0.61, 0.90, 0.93))

		# Emergent Predator-vs-Predator Clash when Elder Thing & Shoggoth cross paths
		var shog_active := GameState.chapter >= 2 or GameState.player_x > GameState.ruins_start_x - 8.0 or GameState.escape_active
		if shog_active and GameState.elder_clash_cd <= 0.0 and GameState.shoggoth_stun <= 0.0 and absf(float(et["x"]) - GameState.shoggoth_x) < 3.2:
			trigger_creature_clash()
