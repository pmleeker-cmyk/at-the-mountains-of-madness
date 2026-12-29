class_name Hazards
extends RefCounted
## Things in the world that hurt: gales, crevasses, steam vents, bulkhead timers,
## tendrils, icicles, and thrown flares and blasting charges once they land.
##
## One of the gameplay parts owned by MainGame (scripts/world/main_game.gd).

var game: MainGame

var actors: Actors3D:
	get:
		return game.actors

var hud: HudUI:
	get:
		return game.hud

var modals: ModalsUI:
	get:
		return game.modals

var world_builder: WorldBuilder3D:
	get:
		return game.world_builder
var _next_tendril: float = 4.5
var _next_icicle: float = 3.0
var _anim_clock: float = 0.0


func _init(main_game: MainGame) -> void:
	game = main_game


func reset() -> void:
	# Called whenever a run is built, resumed or restarted.
	_next_tendril = 4.5
	_next_icicle = 3.0


func _update_weather_and_hazards(dt: float, _cur_zone: Dictionary, in_ruins: bool, moving: bool) -> void:
	if GameState.chapter == 0:
		return
	var diff := GameState.get_difficulty()

	# 1. Katabatic Polar Whiteout Gusts (outdoor glacier zones only)
	if not in_ruins and GameState.chapter == 1 and not GameState.escape_active:
		GameState.gust_timer -= dt
		if GameState.gust_state == "calm":
			GameState.gust_intensity = lerpf(GameState.gust_intensity, 0.0, clampf(dt * 2.4, 0.0, 1.0))
			if GameState.gust_timer <= 0.0 and GameState.player_x > 13.0:
				GameState.gust_state = "warn"
				GameState.gust_timer = 2.6
				AudioEngine.play_sfx("glacier", -6.0)
				GameState.toast_requested.emit("KATABATIC GALE RISING — Slide/Crouch [S/SHIFT] or take cover by a cairn!", 2.8)
				if GameState.callout_cd <= 0.0:
					GameState.callout_cd = 5.0
					GameState.field_thought.emit("Katabatic whiteout building—get low or behind a basalt cairn.", 2.6)
		elif GameState.gust_state == "warn":
			GameState.gust_intensity = lerpf(GameState.gust_intensity, 0.38, clampf(dt * 2.5, 0.0, 1.0))
			if GameState.gust_timer <= 0.0:
				GameState.gust_state = "active"
				GameState.gust_timer = 4.6
				GameState.shake = maxf(GameState.shake, 0.25)
		else: # active
			GameState.gust_intensity = lerpf(GameState.gust_intensity, 1.0, clampf(dt * 3.5, 0.0, 1.0))
			var sheltered := GameState.sneaking or GameState.slide_timer > 0.0 or absf(GameState.player_x - GameState.stove_x) < 3.6
			if not sheltered:
				for wb in GameState.windbreaks:
					if absf(GameState.player_x - float(wb["x"])) < 2.2:
						sheltered = true
						break
			GameState.sheltered_wind = sheltered
			if not sheltered and GameState.dash_timer <= 0.0:
				GameState.player_x = clampf(GameState.player_x - 2.35 * dt, 1.5, GameState.world_len - 1.5)
				if GameState.frost_buffer_timer <= 0.0:
					GameState.heat = maxf(0.0, GameState.heat - 3.8 * float(diff["heat_drain"]) * dt)
				GameState.shake = maxf(GameState.shake, 0.12)
			if GameState.gust_timer <= 0.0:
				GameState.gust_state = "calm"
				GameState.gust_timer = randf_range(12.5, 17.5)
				GameState.sheltered_wind = false
	else:
		GameState.gust_state = "calm"
		GameState.gust_intensity = lerpf(GameState.gust_intensity, 0.0, clampf(dt * 3.0, 0.0, 1.0))
		GameState.sheltered_wind = false

	# 2. Outdoor Glacial Crevasse Ice Bridges (jump [W], dash [SPACE], or sneak [S/SHIFT] across safely)
	for cr in GameState.crevasses:
		var cx: float = float(cr["x"])
		var half_w: float = float(cr["w"]) * 0.46
		if absf(GameState.player_x - cx) < half_w:
			if GameState.dash_timer > 0.0 or GameState.player_y > 0.25:
				continue
			if bool(cr["cracked"]):
				GameState.take_damage(12.0, 5.0, "CREVASSE!", cx)
				GameState.player_x = cx - (half_w + 0.55) if GameState.player_dir >= 0 else cx + (half_w + 0.55)
				GameState.player_vx = 0.0
				actors.spawn_debris(cx, 0.4, Color(0.54, 0.78, 0.90), 6)
			elif not GameState.sneaking and moving:
				cr["stress"] = float(cr["stress"]) + dt * 1.85
				if float(cr["stress"]) >= 0.58:
					cr["cracked"] = true
					AudioEngine.play_sfx("hit")
					actors.spawn_debris(cx, 0.35, Color(0.56, 0.82, 0.94), 10)
					GameState.emit_echo(cx, 12.0, 6.0)
					GameState.take_damage(10.0, 5.0, "ICE CRACKED!", cx)
					world_builder.refresh_prop_visuals()
		else:
			cr["stress"] = maxf(0.0, float(cr["stress"]) - dt * 0.7)

	# 3. Rhythmic Geothermal Steam Vents (warm pre-eruption; jump/dash past or lure Shoggoth into jet!)
	for sv in GameState.steam_vents:
		var cyc: float = float(sv["cycle"])
		var ph: float = fmod(float(sv["phase"]) + dt, cyc)
		sv["phase"] = ph
		sv["shog_seared_cd"] = maxf(0.0, float(sv["shog_seared_cd"]) - dt)
		var was_erupting: bool = bool(sv["erupting"])
		sv["telegraph"] = ph >= cyc - 2.8 and ph < cyc - 1.7
		sv["erupting"] = ph >= cyc - 1.7
		var vx: float = float(sv["x"])

		if bool(sv["erupting"]) and not was_erupting and absf(vx - GameState.player_x) < 12.0:
			AudioEngine.play_sfx("flare", -8.0)

		if bool(sv["erupting"]):
			if absf(GameState.player_x - vx) < 1.05 and GameState.dash_timer <= 0.0 and GameState.player_y < 1.15 and not GameState.hidden:
				GameState.take_damage(10.0, 5.0, "SCALDED!", vx)
				GameState.player_x = clampf(GameState.player_x + (1.4 if GameState.player_x >= vx else -1.4), 1.5, GameState.world_len - 1.5)
			for j in range(actors.tendrils.size() - 1, -1, -1):
				if absf(float(actors.tendrils[j]["x"]) - vx) < 1.85:
					(actors.tendrils[j]["node"] as Node3D).queue_free()
					actors.tendrils.remove_at(j)
					GameState.kills += 1
					actors.spawn_debris(vx, 0.8, Color(0.10, 0.08, 0.10), 6)
					GameState.float_text_requested.emit(vx, 1.8, "SEARED", Color(0.61, 0.90, 0.93))
			if absf(GameState.shoggoth_x - vx) < 1.95 and float(sv["shog_seared_cd"]) <= 0.0 and GameState.shoggoth_stun <= 0.0:
				sv["shog_seared_cd"] = 6.0
				GameState.shoggoth_stun = 4.5
				GameState.shoggoth_windup = 0.0
				GameState.shoggoth_lunging = 0.0
				GameState.shoggoth_lash_windup = 0.0
				GameState.shoggoth_lash_active = 0.0
				GameState.shoggoth_state = "STUNNED"
				GameState.shoggoth_flash = 3.0
				var push := 1.0 if GameState.shoggoth_x >= vx else -1.0
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 4.5, 2.5, GameState.world_len - 2.5)
				AudioEngine.play_tekeli_li("swarm", 1.0, GameState.shoggoth_x - GameState.player_x)
				actors.spawn_debris(vx, 1.4, Color(0.55, 0.92, 0.96), 10)
				GameState.shake = maxf(GameState.shake, 0.65)
				GameState.float_text_requested.emit(vx, 2.5, "VENT SEARED! STUNNED", Color(0.61, 0.90, 0.93))
		elif absf(GameState.player_x - vx) < 1.65:
			GameState.heat = minf(100.0, GameState.heat + 4.8 * dt)

	# 4. Closed Five-Sided Basalt Portcullis Bulkhead timers
	for bh in GameState.bulkheads:
		if bool(bh["closed"]) and not bool(bh["broken"]):
			bh["timer"] = float(bh["timer"]) - dt
			if float(bh["timer"]) <= 0.0:
				bh["closed"] = false
				AudioEngine.play_sfx("stone")
				GameState.float_text_requested.emit(float(bh["x"]), 2.8, "BULKHEAD RISING", Color(0.72, 0.58, 0.34))
				world_builder.refresh_prop_visuals()

	# 5. Shunned House Phosphorescent Cellar Mold (drains Heat & Sanity unless jumped over or burned with a Flare/Charge)
	for fp in GameState.fungal_patches:
		if not bool(fp.get("purged", false)) and GameState.player_y < 0.45 and GameState.dash_timer <= 0.0:
			var half_fw: float = float(fp.get("w", 2.4)) * 0.5
			if absf(GameState.player_x - float(fp["x"])) < half_fw:
				GameState.take_damage(7.0, 6.0, "CELLAR MOLD!", float(fp["x"]))

	# 6. Shining Trapezohedron Light-Inversion Darkness Hazard (banished by Headlamp [L], Flare [F], or Flash [V])
	var in_trap_vault := false
	for tr in GameState.trapezohedrons:
		if bool(tr.get("active", true)) and absf(float(tr["x"]) - GameState.player_x) < 5.5:
			in_trap_vault = true
			break
	if in_trap_vault:
		var has_light := (GameState.lamp_on and GameState.battery > 0.0) or GameState.camera_flash_timer > 0.0
		if not has_light:
			for fl in actors.flares:
				if absf(float(fl["x"]) - GameState.player_x) < 7.5:
					has_light = true
					break
		if not has_light:
			var prev_hm := GameState.haunter_manifest
			GameState.haunter_manifest = minf(1.0, GameState.haunter_manifest + dt / 2.6)
			if prev_hm < 0.45 and GameState.haunter_manifest >= 0.45:
				AudioEngine.play_sfx("elder")
			if GameState.haunter_manifest >= 1.0:
				GameState.take_damage(10.0, 14.0, "DARKNESS STIRS!", GameState.player_x)
				GameState.haunter_manifest = 0.25
		else:
			if GameState.haunter_manifest >= 0.45:
				GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.4, "BANISHED BY LIGHT!", Color(0.95, 0.88, 0.62))
			GameState.haunter_manifest = maxf(0.0, GameState.haunter_manifest - dt * 3.5)
	else:
		GameState.haunter_manifest = maxf(0.0, GameState.haunter_manifest - dt * 2.5)


func _update_charges_and_flares(dt: float) -> void:
	for i in range(actors.charges.size() - 1, -1, -1):
		var ch: Dictionary = actors.charges[i]
		if not bool(ch.get("stuck", true)):
			var prev_cy: float = float(ch.get("y", 0.14))
			ch["x"] = clampf(float(ch["x"]) + float(ch.get("vx", 0.0)) * dt, 1.2, GameState.world_len - 1.2)
			ch["y"] = prev_cy + float(ch.get("vy", 0.0)) * dt
			ch["vy"] = float(ch.get("vy", 0.0)) - 16.0 * dt
			if float(ch["vy"]) <= 0.0:
				for plat in GameState.platforms:
					if not GameState.is_platform_solid_at(plat, actors.flares):
						continue
					var py: float = float(plat["y"])
					if float(ch["x"]) >= float(plat["x0"]) - 0.12 and float(ch["x"]) <= float(plat["x1"]) + 0.12:
						if prev_cy >= py - 0.04 and float(ch["y"]) <= py + 0.14:
							ch["y"] = py + 0.14
							ch["stuck"] = true
							break
			if not bool(ch["stuck"]) and float(ch["y"]) <= 0.14:
				ch["y"] = 0.14
				ch["stuck"] = true
			(ch["node"] as Node3D).position = Vector3(float(ch["x"]), float(ch["y"]), 0.2)
		ch["timer"] = float(ch["timer"]) - dt
		if ch["timer"] <= 0.0:
			var cx: float = float(ch["x"])
			var cy_surf: float = maxf(0.0, float(ch.get("y", 0.14)) - 0.14)
			(ch["node"] as Node3D).queue_free()
			actors.charges.remove_at(i)
			_detonate_charge(cx, cy_surf)

	for i in range(actors.flares.size() - 1, -1, -1):
		var fl: Dictionary = actors.flares[i]
		var is_thermite := bool(fl.get("thermite", false))
		fl["timer"] = float(fl["timer"]) - dt
		if not bool(fl["stuck"]):
			var prev_fy: float = float(fl["y"])
			fl["x"] = clampf(float(fl["x"]) + float(fl["vx"]) * dt, 1.2, GameState.world_len - 1.2)
			fl["y"] = prev_fy + float(fl["vy"]) * dt
			fl["vy"] = float(fl["vy"]) - 16.0 * dt
			if float(fl["vy"]) <= 0.0:
				for plat in GameState.platforms:
					if not GameState.is_platform_solid_at(plat, actors.flares):
						continue
					var py: float = float(plat["y"])
					if float(fl["x"]) >= float(plat["x0"]) - 0.12 and float(fl["x"]) <= float(plat["x1"]) + 0.12:
						if prev_fy >= py - 0.04 and float(fl["y"]) <= py + 0.14:
							fl["y"] = py + 0.14
							fl["stuck"] = true
							break
			if not bool(fl["stuck"]) and float(fl["y"]) <= 0.14:
				var mirage_hit := false
				if GameState.chapter == 7 and GameState.heat < 60.0:
					for mx in GameState.hyperborea_mirage_zones:
						if absf(float(fl["x"]) - float(mx)) <= 2.6:
							mirage_hit = true
							break
				if mirage_hit:
					fl["y"] = -1.2
					fl["stuck"] = true
					fl["mirage_drop"] = true
					fl["timer"] = minf(float(fl["timer"]), 0.45)
					AudioEngine.play_sfx("ice_creak", -4.0)
					GameState.float_text_requested.emit(float(fl["x"]), 1.8, "COLD MIRAGE — NO FLOOR!", Color(0.68, 0.90, 1.0))
				else:
					fl["y"] = 0.14
					fl["stuck"] = true
		if bool(fl["stuck"]) and not bool(fl.get("scorched", false)) and not bool(fl.get("mirage_drop", false)):
			fl["scorched"] = true
			actors.spawn_scorch_mark(float(fl["x"]), maxf(0.0, float(fl["y"]) - 0.14), 0.82 if is_thermite else 0.68)

		var fnode: Node3D = fl["node"]
		fnode.position = Vector3(float(fl["x"]), float(fl["y"]), 0.25)
		var base_e := 8.2 if is_thermite else 5.8
		_anim_clock += dt
		(fl["light"] as OmniLight3D).light_energy = base_e + sin(_anim_clock * 30.0) * 1.4

		var fx: float = float(fl["x"])
		var fy: float = float(fl["y"])
		if is_thermite and absf(GameState.player_x - fx) < 3.6 and absf(GameState.player_y - fy) < 1.8:
			GameState.heat = minf(100.0, GameState.heat + 8.5 * dt)

		# Chapter VI Ibn-Ghazi Salt Flares (or magnesium flares) dust the Dunwich Horror and ground
		if GameState.chapter == 6 and game.dunwich != null and not game.dunwich.banished and not bool(fl.get("dunwich_dusted", false)):
			if absf(game.dunwich.entity_x - fx) < 7.5:
				fl["dunwich_dusted"] = true
				game.dunwich.entity_visible_timer = maxf(game.dunwich.entity_visible_timer, game.dunwich.DUST_DURATION)
				game.dunwich.ground_dust_timer = maxf(game.dunwich.ground_dust_timer, game.dunwich.DUST_DURATION)
				game.dunwich.entity_hiding = false
				GameState.ch6_horror_visible = true
				GameState.record_bestiary_encounter("dunwich_horror")
				AudioEngine.play_sfx("ibn_ghazi_shimmer")
				GameState.float_text_requested.emit(game.dunwich.entity_x, 2.5, "FLARE · HORROR REVEALED!", Color(0.76, 0.95, 1.0))

		if fy < 1.65:
			var purged_any := false
			for fp in GameState.fungal_patches:
				if not bool(fp.get("purged", false)) and absf(float(fp["x"]) - fx) < 3.4:
					fp["purged"] = true
					purged_any = true
					GameState.float_text_requested.emit(float(fp["x"]), 1.4, "MOLD PURGED!", Color(0.61, 0.90, 0.93))
			if purged_any:
				world_builder.refresh_prop_visuals()
			for j in range(actors.tendrils.size() - 1, -1, -1):
				if absf(float(actors.tendrils[j]["x"]) - fx) < (3.8 if is_thermite else 3.0):
					(actors.tendrils[j]["node"] as Node3D).queue_free()
					actors.tendrils.remove_at(j)
					GameState.kills += 1
					GameState.float_text_requested.emit(fx, 1.6, "BURNED", Color(0.95, 0.41, 0.33))

		var stun_r := 5.0 if is_thermite else 4.2
		var stun_y := 2.65 if is_thermite else 2.15
		if GameState.chapter in [1, 2, 3, 4, 5, 7]:
			if absf(GameState.shoggoth_x - fx) < stun_r and fy < stun_y and GameState.shoggoth_stun <= 0.0:
				var push := 1.0 if GameState.shoggoth_x >= fx else -1.0
				GameState.shoggoth_stun = (3.8 if is_thermite else 2.8) if GameState.escape_active else (5.8 if is_thermite else 4.2)
				GameState.shoggoth_windup = 0.0
				GameState.shoggoth_lunging = 0.0
				GameState.shoggoth_lash_windup = 0.0
				GameState.shoggoth_lash_active = 0.0
				GameState.shoggoth_state = "STUNNED"
				GameState.shoggoth_flash = 3.0
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 6.0, 2.5, GameState.world_len - 2.5)
				if GameState.chapter in [1, 2, 3, 4]:
					AudioEngine.play_tekeli_li("swarm", 0.95, GameState.shoggoth_x - GameState.player_x)
				else:
					AudioEngine.play_sfx_at("clash_roar", GameState.shoggoth_x - GameState.player_x, -5.0)
				GameState.shake = maxf(GameState.shake, 0.55)
				GameState.float_text_requested.emit(fx, 2.2, "THERMITE STUN!" if is_thermite else "STUNNED!", Color(0.68, 0.95, 1.0) if is_thermite else Color(0.95, 0.41, 0.33))
			elif bool(fl["stuck"]) and GameState.shoggoth_stun <= 0.0 and absf(GameState.shoggoth_x - fx) < 14.5 and (absf(fx - GameState.player_x) > 3.8 or fy > 1.8):
				GameState.shoggoth_investigate_x = fx
				GameState.shoggoth_investigate_timer = maxf(GameState.shoggoth_investigate_timer, 4.2)
				if not bool(fl["lured_noticed"]) and absf(GameState.shoggoth_x - fx) < 11.5:
					fl["lured_noticed"] = true
					GameState.float_text_requested.emit(fx, fy + 1.4, "LURED", Color(0.95, 0.72, 0.36))

		if float(fl["timer"]) <= 0.0:
			fnode.queue_free()
			actors.flares.remove_at(i)


func _update_tendrils_and_icicles(dt: float, cur_zone: Dictionary, in_ruins: bool, is_sea: bool) -> void:
	if GameState.chapter == 0:
		return
	var is_tendril_ch := GameState.chapter in [1, 2, 3, 4]
	if is_tendril_ch and (GameState.chapter >= 2 or GameState.player_x > GameState.ZONE_LEN * 0.85) and not GameState.hidden_full:
		_next_tendril -= dt
		if _next_tendril <= 0.0 and actors.tendrils.size() < (4 if GameState.escape_active else 3):
			_next_tendril = randf_range(2.2, 4.0) if GameState.escape_active else (randf_range(4.8, 8.8) if in_ruins else randf_range(7.5, 12.5))
			var dir := -1 if GameState.escape_mode == "seal" else (GameState.player_dir if randf() < 0.72 else -GameState.player_dir)
			var min_x := 6.0 if GameState.chapter >= 2 else GameState.ZONE_LEN
			var tx := clampf(GameState.player_x + float(dir) * randf_range(4.2, 9.0), min_x, GameState.world_len - 2.6)
			actors.spawn_tendril(tx)

	for i in range(actors.tendrils.size() - 1, -1, -1):
		var t: Dictionary = actors.tendrils[i]
		if float(t["warn"]) > 0.0:
			t["warn"] = float(t["warn"]) - dt
		else:
			t["height"] = minf(1.0, float(t["height"]) + 3.2 * dt)
			t["life"] = float(t["life"]) - dt
			(t["node"] as Node3D).scale.y = float(t["height"])
			if not GameState.hidden_full and GameState.player_y < 0.65 and absf(float(t["x"]) - GameState.player_x) < 0.95:
				GameState.take_damage(12.0, 10.0, "TENDRIL!", float(t["x"]))
			if float(t["life"]) <= 0.0:
				(t["node"] as Node3D).queue_free()
				actors.tendrils.remove_at(i)

	var is_rim := String(cur_zone.get("type", "")) == "rim"
	var is_glacial_ch := GameState.chapter in [1, 2, 3, 7]
	if is_glacial_ch and ((in_ruins and not is_sea and not is_rim) or GameState.escape_active):
		var arch: Dictionary = cur_zone.get("archetype", {})
		var ic_mul: float = float(arch.get("icicle_mul", 1.0))
		_next_icicle -= dt
		if _next_icicle <= 0.0:
			var base := 1.8 if String(cur_zone.get("type", "")) == "anomaly" else 3.8
			_next_icicle = randf_range(1.1, 2.2) if GameState.escape_active else (base + randf() * 2.5) * ic_mul
			var min_ix := 10.0 if GameState.escape_active else GameState.ruins_start_x + 1.2
			var ix := clampf(GameState.player_x + (randf() - 0.35) * 10.0, min_ix, GameState.world_len - 2.0)
			var close_warn := absf(ix - GameState.player_x) < 3.4
			if close_warn and GameState.callout_cd <= 0.0:
				GameState.callout_cd = 4.5
				GameState.field_thought.emit("Ice cracking directly overhead—move!", 2.0)
			actors.spawn_icicle(ix, 1.05 if close_warn else 0.78)

	for i in range(actors.icicles.size() - 1, -1, -1):
		var ic: Dictionary = actors.icicles[i]
		var inode: Node3D = ic["node"]
		if float(ic["warn"]) > 0.0:
			ic["warn"] = float(ic["warn"]) - dt
			inode.position.x = float(ic["x"]) + randf_range(-0.08, 0.08)
		else:
			ic["falling"] = true
			ic["vy"] = float(ic["vy"]) + 20.0 * dt
			ic["y"] = float(ic["y"]) - float(ic["vy"]) * dt
			inode.position = Vector3(float(ic["x"]), float(ic["y"]), 0.0)
			if not GameState.in_low_tunnel and absf(float(ic["x"]) - GameState.player_x) < 0.85 and float(ic["y"]) < GameState.player_y + 1.85 and float(ic["y"]) > GameState.player_y:
				GameState.take_damage(10.0, 6.0, "ICICLE!", float(ic["x"]))
				AudioEngine.play_sfx("hit")
				actors.spawn_debris(float(ic["x"]), GameState.player_y + 1.4, Color(0.68, 0.88, 0.96), 6)
				inode.queue_free()
				actors.icicles.remove_at(i)
				continue
			var hit_plat_y := -1.0
			var ix_cur := float(ic["x"])
			var iy_cur := float(ic["y"])
			for plat in GameState.platforms:
				var py := float(plat.get("y", 0.0))
				if py > 0.2 and ix_cur >= float(plat.get("x0", 0.0)) and ix_cur <= float(plat.get("x1", 0.0)) and iy_cur <= py + 0.12 and iy_cur >= py - 0.85:
					hit_plat_y = py
					break
			if hit_plat_y > 0.0:
				actors.spawn_debris(ix_cur, hit_plat_y + 0.15, Color(0.68, 0.88, 0.96), 5)
				inode.queue_free()
				actors.icicles.remove_at(i)
				continue
			if iy_cur <= 0.0:
				actors.spawn_debris(ix_cur, 0.2, Color(0.68, 0.88, 0.96), 5)
				inode.queue_free()
				actors.icicles.remove_at(i)


func _detonate_charge(cx: float, surf_y: float = 0.0) -> void:
	AudioEngine.play_sfx("explosion")
	GameState.hit_stop = 0.055
	GameState.shake = maxf(GameState.shake, 1.45)
	GameState.emit_echo(cx, 32.0, 12.5)
	GameState.blast_detonated.emit(cx)
	actors.spawn_scorch_mark(cx, surf_y, 1.15)

	for i in range(GameState.ice_walls.size() - 1, -1, -1):
		if absf(float(GameState.ice_walls[i]["x"]) - cx) < 6.0:
			var iwx: float = float(GameState.ice_walls[i]["x"])
			actors.spawn_debris(iwx, 1.8, Color(0.62, 0.88, 0.98), 16)
			GameState.float_text_requested.emit(iwx, 2.3, "BREACHED!", Color(0.79, 0.93, 0.97))
			GameState.ice_walls.remove_at(i)

	for sw in GameState.secret_walls:
		if bool(sw["cracked"]) and absf(float(sw["x"]) - cx) < 6.2:
			sw["cracked"] = false
			sw["looted"] = true
			actors.spawn_debris(float(sw["x"]), 1.6, Color(0.18, 0.16, 0.14), 14)
			GameState.flares = mini(5, GameState.flares + 1)
			GameState.flasks += 1
			GameState.insight = minf(100.0, GameState.insight + 15.0)
			GameState.float_text_requested.emit(float(sw["x"]), 2.4, "SECRET CACHE! +FLARE +FLASK", Color(0.95, 0.72, 0.36))
			var body := "Behind the fractured basalt slab lies a sealed bronze canister from an earlier age—along with a dry flare, kerosene flask, and star-etched wax tablets.\n\n(+1 Flare · +1 Flask [Q] · +15 Insight)"
			GameState.add_journal_note("secret_cache", "note", "SECRET MASONRY CACHE", "+15 Insight", body)
			modals.dialog.open_log("SECRET MASONRY CACHE", body, "Hidden Chamber", [])

	for fp in GameState.fungal_patches:
		if not bool(fp.get("purged", false)) and absf(float(fp["x"]) - cx) < 6.2:
			fp["purged"] = true
			actors.spawn_debris(float(fp["x"]), 0.4, Color(0.84, 0.92, 0.36), 10)
			GameState.float_text_requested.emit(float(fp["x"]), 1.6, "BLAST PURGED MOLD!", Color(0.84, 0.96, 0.44))

	for i in range(actors.tendrils.size() - 1, -1, -1):
		if absf(float(actors.tendrils[i]["x"]) - cx) < 7.0:
			(actors.tendrils[i]["node"] as Node3D).queue_free()
			actors.tendrils.remove_at(i)
			GameState.kills += 1

	if not actors.elder_node.is_empty():
		var ex := float(actors.elder_node.get("x", -999.0))
		if absf(ex - cx) < 7.5:
			actors.elder_node["retreat"] = maxf(float(actors.elder_node.get("retreat", 0.0)), 5.2)
			actors.elder_node["drone_windup"] = 0.0
			actors.elder_node["alert"] = 0.0
			actors.elder_node["dir"] = 1 if ex >= cx else -1
			AudioEngine.play_sfx("elder")
			GameState.float_text_requested.emit(ex, 2.5, "BLAST-REPELLED!", Color(0.61, 0.90, 0.93))

	if GameState.chapter in [1, 2, 3, 4, 5, 7]:
		if absf(GameState.shoggoth_x - cx) < 8.8:
			var push := 1.0 if GameState.shoggoth_x >= cx else -1.0
			GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 8.5, 2.5, GameState.world_len - 2.5)
			GameState.shoggoth_stun = 6.5
			GameState.shoggoth_windup = 0.0
			GameState.shoggoth_lunging = 0.0
			GameState.shoggoth_lash_windup = 0.0
			GameState.shoggoth_lash_active = 0.0
			GameState.shoggoth_state = "STUNNED"
			GameState.shoggoth_flash = 3.5
			if GameState.chapter in [1, 2, 3, 4]:
				AudioEngine.play_tekeli_li("swarm", 1.1, GameState.shoggoth_x - GameState.player_x)
			else:
				AudioEngine.play_sfx_at("clash_roar", GameState.shoggoth_x - GameState.player_x, -3.0)
			GameState.float_text_requested.emit(GameState.shoggoth_x, 2.5, "BLAST STUNNED!", Color(1.0, 0.55, 0.40))
		elif absf(GameState.shoggoth_x - cx) < 28.0:
			GameState.shoggoth_investigate_x = cx
			GameState.shoggoth_investigate_timer = maxf(GameState.shoggoth_investigate_timer, 7.5)
	if game != null and game.mythos != null:
		game.mythos.on_blast(cx, 3.4)
		game.mythos.on_acoustic_decoy(cx, 18.0, 6.0)

	if absf(GameState.player_x - cx) < 1.65 and absf(GameState.player_y - surf_y) < 1.80:
		GameState.take_damage(18.0, 6.0, "BLAST!", cx)

	world_builder.refresh_prop_visuals()
	hud.refresh()
