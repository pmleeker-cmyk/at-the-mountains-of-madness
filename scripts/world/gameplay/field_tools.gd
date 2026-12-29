class_name FieldTools
extends RefCounted
## What Dyer carries and uses: the ice pick, the 1931 flash camera and its
## photographic plates, kerosene flasks, and workbench crafting.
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


func _init(main_game: MainGame) -> void:
	game = main_game


func _in_swing_arc(target_x: float, reach: float = 2.85, back_pad: float = 0.65) -> bool:
	var dx := (target_x - GameState.player_x) * float(GameState.player_dir)
	return dx >= -back_pad and dx <= reach


func _has_swing_target() -> bool:
	for w in GameState.ice_walls:
		if _in_swing_arc(float(w["x"]), 2.95, 0.70):
			return true
	for t in actors.tendrils:
		if _in_swing_arc(float(t["x"]), 2.85, 0.80):
			return true
	if (GameState.shoggoth_lash_windup > 0.0 or GameState.shoggoth_lash_active > 0.0) and _in_swing_arc(GameState.shoggoth_lash_x, 3.10, 0.95) and GameState.player_y >= 1.45:
		return true
	for ic in actors.icicles:
		if bool(ic["falling"]) and _in_swing_arc(float(ic["x"]), 2.75, 0.80) and float(ic["y"]) < 2.8:
			return true
	var shog_present := GameState.chapter in [1, 2, 3, 4] and (GameState.chapter >= 2 or GameState.player_x > GameState.ruins_start_x - 10.0 or GameState.escape_active or GameState.shoggoth_flash > 0.05)
	if shog_present and _in_swing_arc(GameState.shoggoth_x, 3.25, 1.05) and GameState.player_y < 1.85:
		return true
	if not actors.elder_node.is_empty() and _in_swing_arc(float(actors.elder_node["x"]), 3.15, 0.90) and absf(float(actors.elder_node.get("y", 0.0)) - GameState.player_y) < 1.55:
		return true
	if game.mythos != null:
		var hit_x := GameState.player_x + float(GameState.player_dir) * 1.45
		for c in game.mythos.creatures:
			if absf(float(c.get("x", -999.0)) - hit_x) < 2.4:
				return true
		if not game.mythos.stalker.is_empty() and GameState.player_y < 1.95:
			var sx := float(game.mythos.stalker.get("x", -999.0))
			var sdx := (sx - GameState.player_x) * float(GameState.player_dir)
			if absf(sx - hit_x) < 2.5 or (sdx >= -0.75 and sdx <= 3.15):
				return true
	return false


func _swing_pick() -> void:
	if GameState.swing_cd > 0.0:
		return
	var was_still := absf(GameState.player_vx) < 0.35
	if was_still and GameState.is_lamp_sputtering() and not _has_swing_target():
		# Knocking the sputtering brass carbide housing while standing still steadies the flame for 3s without lunging or slashing
		GameState.swing_cd = 0.28
		GameState.lamp_steadied_timer = 3.0
		AudioEngine.play_sfx("brass", -3.0, 1.15)
		GameState.emit_echo(GameState.player_x, 8.0, 5.5)
		GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.25, "CARBIDE STEADIED (3S) · +ECHO", Color(0.95, 0.84, 0.52))
		return
	GameState.swing_timer = 0.22
	GameState.swing_cd = 0.34
	GameState.player_vx = clampf(GameState.player_vx + float(GameState.player_dir) * 2.6, -9.5, 9.5)
	AudioEngine.play_sfx("swing")
	actors.spawn_pick_slash(GameState.player_x, GameState.player_y, GameState.player_dir, GameState.has_pickaxe, GameState.pick_tempered)
	var hit_x := GameState.player_x + float(GameState.player_dir) * 1.45
	var hit := false

	for i in range(GameState.ice_walls.size() - 1, -1, -1):
		var w: Dictionary = GameState.ice_walls[i]
		if _in_swing_arc(float(w["x"]), 2.95, 0.70):
			var wall_dmg := (2.2 if GameState.pick_tempered else 1.0) if GameState.has_pickaxe else 0.35
			if GameState.has_black_stone_resonance():
				wall_dmg *= 1.25
			var thermal_soft := false
			for fl in actors.flares:
				if absf(float(fl["x"]) - float(w["x"])) < 3.6:
					thermal_soft = true
					break
			if thermal_soft:
				wall_dmg *= 2.5
			wall_dmg *= GameState.ScholarRPGScript.mechanics_pick_mul(GameState.get_skill_rank("mechanics"))
			wall_dmg *= 1.0 + float(GameState.get_gear_tier("ice_pick_temper") - 1) * 0.20
			w["hp"] = float(w["hp"]) - wall_dmg
			hit = true
			AudioEngine.play_sfx("hit")
			actors.spawn_debris(float(w["x"]), 1.6, Color(0.95, 0.56, 0.32) if thermal_soft else Color(0.56, 0.82, 0.94), 8 if thermal_soft else 6)
			if float(w["hp"]) <= 0.0:
				var wx: float = float(w["x"])
				GameState.ice_walls.remove_at(i)
				actors.spawn_debris(wx, 1.8, Color(0.95, 0.62, 0.36) if thermal_soft else Color(0.62, 0.88, 0.98), 14)
				world_builder.refresh_prop_visuals()
				GameState.float_text_requested.emit(wx, 2.2, "FLARE + PICK: THERMAL SHATTER!" if thermal_soft else "ICE SHATTERED", Color(1.0, 0.78, 0.48) if thermal_soft else Color(0.79, 0.93, 0.97))
			elif not GameState.has_pickaxe:
				GameState.float_text_requested.emit(float(w["x"]), 2.0, "SHOVE · FIND ICE PICK", Color(0.84, 0.82, 0.72))
			else:
				GameState.float_text_requested.emit(float(w["x"]), 2.0, "CRACK ([C] BLAST)" if GameState.charges > 0 else "CRACK", Color(0.66, 0.86, 0.91))

	# Flare + Ice Pick combo: burning flare softens fungal floor mold so one pick swing purges it
	for fp in GameState.fungal_patches:
		if not bool(fp.get("purged", false)) and _in_swing_arc(float(fp["x"]), 2.85, 0.75):
			for fl in actors.flares:
				if absf(float(fl["x"]) - float(fp["x"])) < 3.6:
					fp["purged"] = true
					hit = true
					AudioEngine.play_sfx("hit")
					actors.spawn_debris(float(fp["x"]), 0.4, Color(0.84, 0.92, 0.36), 10)
					world_builder.refresh_prop_visuals()
					GameState.float_text_requested.emit(float(fp["x"]), 1.6, "FLARE + PICK: MOLD PURGED!", Color(0.84, 0.96, 0.44))
					break

	for i in range(actors.tendrils.size() - 1, -1, -1):
		var t: Dictionary = actors.tendrils[i]
		if _in_swing_arc(float(t["x"]), 2.85, 0.80):
			t["hp"] = float(t["hp"]) - (2.0 if GameState.has_pickaxe else 1.0)
			hit = true
			AudioEngine.play_sfx("hit")
			var tx: float = float(t["x"])
			if float(t["hp"]) <= 0.0:
				(t["node"] as Node3D).queue_free()
				actors.tendrils.remove_at(i)
				actors.spawn_debris(tx, 1.0, Color(0.08, 0.05, 0.06), 7)
				GameState.kills += 1
				GameState.echo = maxf(0.0, GameState.echo - 6.0)
				GameState.float_text_requested.emit(tx, 1.8, "SEVERED", Color(0.87, 0.89, 0.87))
			else:
				actors.spawn_debris(tx, 1.0, Color(0.32, 0.08, 0.10), 5)
				GameState.float_text_requested.emit(tx, 1.8, "SLASHED!", Color(0.95, 0.72, 0.44))

	# Sever vertical Shoggoth CATWALK_LASH pseudopod from an elevated catwalk!
	if (GameState.shoggoth_lash_windup > 0.0 or GameState.shoggoth_lash_active > 0.0) and _in_swing_arc(GameState.shoggoth_lash_x, 3.10, 0.95) and GameState.player_y >= 1.45:
		var lx := GameState.shoggoth_lash_x
		var ly := GameState.shoggoth_lash_y
		GameState.shoggoth_lash_windup = 0.0
		GameState.shoggoth_lash_active = 0.0
		GameState.shoggoth_lash_cd = 6.5
		GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 3.8)
		GameState.shoggoth_state = "STUNNED"
		GameState.kills += 1
		AudioEngine.play_sfx("hit")
		actors.spawn_debris(lx, ly + 0.4, Color(0.08, 0.04, 0.06), 10)
		GameState.float_text_requested.emit(lx, ly + 1.1, "LASH SEVERED!", Color(0.95, 0.41, 0.33))
		hit = true

	for i in range(actors.icicles.size() - 1, -1, -1):
		var ic: Dictionary = actors.icicles[i]
		if bool(ic["falling"]) and _in_swing_arc(float(ic["x"]), 2.75, 0.80) and float(ic["y"]) < 2.8:
			AudioEngine.play_sfx("hit")
			actors.spawn_debris(float(ic["x"]), float(ic["y"]), Color(0.72, 0.90, 0.98), 8)
			GameState.float_text_requested.emit(float(ic["x"]), 2.0, "SHATTER", Color(0.87, 0.89, 0.87))
			(ic["node"] as Node3D).queue_free()
			actors.icicles.remove_at(i)
			hit = true

	var shog_present := GameState.chapter in [1, 2, 3, 4] and (GameState.chapter >= 2 or GameState.player_x > GameState.ruins_start_x - 10.0 or GameState.escape_active or GameState.shoggoth_flash > 0.05)
	if shog_present and _in_swing_arc(GameState.shoggoth_x, 3.25, 1.05) and GameState.player_y < 1.85:
		var push := 1.0 if GameState.shoggoth_x >= GameState.player_x else -1.0
		if GameState.shoggoth_stun <= 0.0:
			var is_parry := GameState.shoggoth_windup > 0.0 and GameState.shoggoth_stun_immunity <= 0.0
			var temper_bonus := float(GameState.get_gear_tier("ice_pick_temper") - 1) * 0.35
			if is_parry:
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 3.6, 2.5, GameState.world_len - 2.5)
				GameState.shoggoth_stun = 2.6 + temper_bonus
				GameState.shoggoth_stun_max = GameState.shoggoth_stun
				GameState.shoggoth_stun_immunity = GameState.shoggoth_stun + 2.4
				GameState.shoggoth_windup = 0.0
				GameState.shoggoth_lunging = 0.0
				GameState.shoggoth_check_warn = 0.0
				GameState.shoggoth_state = "STUNNED"
				GameState.shoggoth_flash = 3.0
				GameState.shake = maxf(GameState.shake, 0.68)
				GameState.invuln = maxf(GameState.invuln, 0.55)
				GameState.sanity = minf(100.0, GameState.sanity + 5.0)
				GameState.hit_stop = maxf(GameState.hit_stop, 0.06)
				AudioEngine.play_sfx("hit")
				actors.spawn_debris(GameState.shoggoth_x, 1.45, Color(1.0, 0.84, 0.44), 12)
				actors.spawn_sonic_pulse(GameState.shoggoth_x, 1.45, Color(1.0, 0.84, 0.44, 0.90), 2.8)
				GameState.float_text_requested.emit(GameState.shoggoth_x, 2.55, "PARRIED! STUNNED!", Color(1.0, 0.88, 0.48))
			else:
				GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 2.8, 2.5, GameState.world_len - 2.5)
				GameState.shoggoth_recoil = maxf(GameState.shoggoth_recoil, 0.65)
				GameState.shoggoth_flash = 1.6
				GameState.shake = maxf(GameState.shake, 0.38)
				AudioEngine.play_sfx("hit")
				actors.spawn_debris(GameState.shoggoth_x, 1.35, Color(0.45, 0.08, 0.10), 6)
				GameState.float_text_requested.emit(GameState.shoggoth_x, 2.4, "SHOVED!", Color(0.95, 0.56, 0.38))
			hit = true
		else:
			GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 0.8, 2.5, GameState.world_len - 2.5)
			AudioEngine.play_sfx("hit")
			actors.spawn_debris(GameState.shoggoth_x, 1.25, Color(0.35, 0.08, 0.10), 4)
			GameState.float_text_requested.emit(GameState.shoggoth_x, 2.4, "STUNNED — MOVE PAST!", Color(0.95, 0.82, 0.44))
			hit = true

	if not actors.elder_node.is_empty() and _in_swing_arc(float(actors.elder_node["x"]), 3.15, 0.90) and absf(float(actors.elder_node.get("y", 0.0)) - GameState.player_y) < 1.55:
		var ex := float(actors.elder_node["x"])
		var ey := float(actors.elder_node.get("y", 0.0))
		if float(actors.elder_node["retreat"]) <= 0.0:
			actors.elder_node["retreat"] = 3.2
			actors.elder_node["drone_windup"] = 0.0
			actors.elder_node["alert"] = 0.0
			actors.elder_node["dir"] = 1 if ex >= GameState.player_x else -1
			AudioEngine.play_sfx("elder")
			actors.spawn_debris(ex, ey + 1.4, Color(0.54, 0.90, 0.96), 7)
			GameState.float_text_requested.emit(ex, GameState.player_y + 2.4, "DRIVEN BACK!", Color(0.61, 0.90, 0.93))
			hit = true
		else:
			actors.spawn_debris(ex, ey + 1.4, Color(0.54, 0.90, 0.96), 4)
			GameState.float_text_requested.emit(ex, GameState.player_y + 2.4, "RETREATING!", Color(0.61, 0.90, 0.93))
			hit = true

	if game.mythos.on_swing(hit_x):
		hit = true

	if hit:
		AudioEngine.play_sfx("impact_thwack", -4.0, randf_range(0.95, 1.1))
		GameState.trigger_hit_stop(0.038)
		GameState.pulse_haptics(0.35, 0.65, 0.12)
		GameState.shake = maxf(GameState.shake, 0.36)
		GameState.emit_echo(hit_x, 7.0, 4.8)


const FLARE_FLASH_REACH := 6.5
const FLARE_FLASH_BONUS_STUN := 1.8

func trigger_camera_flash() -> Dictionary:
	if not GameState.started or GameState.ended or GameState.is_menu_paused():
		return {"fired": false, "reason": "paused"}
	if GameState.camera_cd > 0.0:
		return {"fired": false, "reason": "cooldown"}
	if GameState.flashbulbs <= 0:
		GameState.toast_requested.emit("No magnesium flashbulbs left! Craft more at a Workbench.", 2.5)
		return {"fired": false, "reason": "empty"}

	GameState.flashbulbs -= 1
	GameState.camera_cd = 1.10
	GameState.camera_flash_timer = 0.48
	GameState.shake = maxf(GameState.shake, 0.32)
	GameState.pulse_haptics(0.45, 0.55, 0.14)
	AudioEngine.play_sfx("camera_flash")
	actors.spawn_camera_flash(GameState.player_x, GameState.player_y, GameState.player_dir)
	GameState.emit_echo(GameState.player_x, 18.0, 8.6)

	var stunned_shog := false
	var repelled_elder := false
	var shog_vis := GameState.chapter in [1, 2, 3, 4] and (GameState.chapter >= 2 or GameState.player_x > GameState.ruins_start_x - 10.0 or GameState.escape_active or GameState.shoggoth_windup > 0.0 or GameState.shoggoth_lash_windup > 0.0)
	var dx_shog := GameState.shoggoth_x - GameState.player_x
	if shog_vis and absf(dx_shog) <= 9.2 and (dx_shog * float(GameState.player_dir) >= -1.8):
		stunned_shog = true
		var push := 1.0 if dx_shog >= 0.0 else -1.0
		GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 2.5 if GameState.escape_active else 3.6)
		GameState.shoggoth_windup = 0.0
		GameState.shoggoth_lunging = 0.0
		GameState.shoggoth_lash_windup = 0.0
		GameState.shoggoth_lash_active = 0.0
		GameState.shoggoth_state = "STUNNED"
		GameState.shoggoth_flash = 3.0
		GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 3.2, 2.5, GameState.world_len - 2.5)
		AudioEngine.play_tekeli_li("swarm", 0.9, dx_shog)
		GameState.float_text_requested.emit(GameState.shoggoth_x, 2.4, "FLASH-BLINDED!", Color(0.94, 0.97, 1.0))
		GameState.record_bestiary_encounter("shoggoth")
		# Tool synergy: a flashbulb fired beside a burning flare dazzles for far longer
		for fl in actors.flares:
			if absf(float(fl["x"]) - GameState.shoggoth_x) < FLARE_FLASH_REACH:
				GameState.shoggoth_stun += FLARE_FLASH_BONUS_STUN
				GameState.flare_flash_combos += 1
				GameState.float_text_requested.emit(GameState.shoggoth_x, 3.0, "FLARE + FLASH: DAZZLED", Color(1.0, 0.82, 0.55))
				break
	elif GameState.chapter in [5, 7]:
		# Chapter V Deep One & Chapter VII Voormis photophobic stun (without hijacking climax plate framing or playing Tekeli-li)
		var stalker_x := GameState.shoggoth_x
		if game.mythos != null and not game.mythos.stalker.is_empty():
			var mx := float(game.mythos.stalker.get("x", GameState.shoggoth_x))
			if absf(mx - GameState.player_x) < absf(stalker_x - GameState.player_x):
				stalker_x = mx
		var dx_st := stalker_x - GameState.player_x
		if absf(dx_st) <= 9.2 and (dx_st * float(GameState.player_dir) >= -1.8):
			stunned_shog = true
			var push_st := 1.0 if dx_st >= 0.0 else -1.0
			GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 7.6 if GameState.chapter == 5 else 3.6)
			GameState.shoggoth_windup = 0.0
			GameState.shoggoth_lunging = 0.0
			GameState.shoggoth_state = "STUNNED"
			GameState.shoggoth_flash = 2.8
			GameState.shoggoth_x = clampf(GameState.shoggoth_x + push_st * (5.2 if GameState.chapter == 5 else 3.2), 2.5, GameState.world_len - 2.5)
			if GameState.chapter == 5:
				GameState.record_bestiary_encounter("deep_one")
				GameState.insight = minf(100.0, GameState.insight + 4.0)
				GameState.float_text_requested.emit(stalker_x, 3.0, "MAGNESIUM FLASH · DEEP ONES RECOIL!", Color(0.68, 0.95, 0.96))
			else:
				GameState.record_bestiary_encounter("voormis")
				GameState.float_text_requested.emit(stalker_x, 2.6, "FLASH-BLINDED!", Color(0.94, 0.97, 1.0))
			for fl in actors.flares:
				if absf(float(fl["x"]) - stalker_x) < FLARE_FLASH_REACH:
					GameState.shoggoth_stun += FLARE_FLASH_BONUS_STUN
					GameState.flare_flash_combos += 1
					GameState.float_text_requested.emit(stalker_x, 3.3, "FLARE + FLASH: DAZZLED", Color(1.0, 0.82, 0.55))
					break

	game.mythos.on_camera_flash()

	if not actors.elder_node.is_empty():
		var et := actors.elder_node
		var dx_et := float(et["x"]) - GameState.player_x
		if absf(dx_et) <= 9.2 and (dx_et * float(GameState.player_dir) >= -1.8):
			repelled_elder = true
			GameState.record_bestiary_encounter("elder_thing")
			et["retreat"] = maxf(float(et["retreat"]), 4.4)
			et["drone_windup"] = 0.0
			et["alert"] = 0.0
			et["dir"] = 1 if dx_et >= 0.0 else -1
			AudioEngine.play_sfx("elder")
			GameState.float_text_requested.emit(float(et["x"]), float(et.get("y", 0.0)) + 2.4, "FLASH-REPELLED", Color(0.86, 0.96, 1.0))

	var subj := _identify_photo_subject(shog_vis)
	var plate_id := ""
	var new_plate := false
	if not subj.is_empty():
		plate_id = String(subj["id"])
		var p_title := String(subj["title"])
		var p_motif := String(subj["motif"])
		var p_caption := String(subj["caption"])
		var p_gain := float(subj["insight"])
		new_plate = GameState.record_photo_plate(plate_id, p_title, p_motif, p_caption)
		var best_id: String = GameState.CosmicHorrorPackScript.bestiary_id_for_plate(plate_id)
		if best_id != "":
			GameState.record_bestiary_encounter(best_id)
		if new_plate:
			var plate_mul := 1.0 + float(GameState.get_gear_tier("silver_plate_stock") - 1) * 0.15
			var eff_gain := p_gain * GameState.ScholarRPGScript.occultism_insight_mul(GameState.get_skill_rank("occultism")) * plate_mul
			GameState.insight = minf(100.0, GameState.insight + eff_gain)
			# Pickman's Lens fulcrum: photographing a new cosmic horror subject trades a small non-lethal Sanity shiver for permanent Insight
			var san_tag := ""
			if plate_id in ["plate_shoggoth", "plate_clash", "plate_elder", "plate_violet_rim", "plate_sentinel_hill", "plate_commoriom_arch", "plate_black_stone"] and GameState.armitage_ward_timer <= 0.0:
				var lens_shock := 4.0 * GameState.ScholarRPGScript.composure_sanity_mul(GameState.get_skill_rank("composure"))
				if GameState.sanity > 12.0:
					GameState.sanity = maxf(12.0, GameState.sanity - lens_shock)
					GameState.mirage_flash = maxf(GameState.mirage_flash, 0.42)
					san_tag = " · -%d SAN" % maxi(1, roundi(lens_shock))
			GameState.award_research_xp(GameState.ScholarRPGScript.XP_NEW_PLATE, "Plate Exposed")
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.45, "PLATE EXPOSED! +%d INS%s · +%d XP" % [roundi(eff_gain), san_tag, GameState.ScholarRPGScript.XP_NEW_PLATE], Color(0.94, 0.97, 1.0))
			GameState.toast_requested.emit("EXPOSED PLATE: %s (+%d Insight%s, +%d XP — view in Journal [TAB])" % [p_title, roundi(eff_gain), san_tag, GameState.ScholarRPGScript.XP_NEW_PLATE], 3.4)
		else:
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.35, "PLATE ON FILE", Color(0.75, 0.84, 0.90))

	hud.refresh()
	return {
		"fired": true,
		"stunned_shoggoth": stunned_shog,
		"repelled_elder": repelled_elder,
		"plate_id": plate_id,
		"new_plate": new_plate,
	}


const ARCHIVAL_PLATE_CAPTIONS: Dictionary = {
	"plate_clash": "Plate 01: Barrel-bodied crinoid entity locked in combat with a shifting black protoplasmic mass. Exposed by magnesium flash; emulsion warped along the margins.",
	"plate_shoggoth": "Plate 02: Fifteen-foot iridescent column of eyes and pseudopods surging through the lower tunnel. Captured on high-speed silver plate before the shutter jammed.",
	"plate_elder": "Plate 03: Five-winged radial specimen standing upright beside a basalt vault portal. Star-shaped head clearly resolved under carbide headlamp and flash.",
	"plate_violet_rim": "Plate 04: Astral Survey Pylon silhouetted against the violet-black peaks beyond the southern plateau. Magnetic compass needles spun freely during this exposure.",
	"plate_zadok": "Plate 05: Nonagenarian witness photographed beside the rotting pilings of Marsh Wharf at dusk. Subject vanished before federal agents cordoned the harbor.",
	"plate_devils_reef": "Plate 06: Cyclopean masonry rising above the spring-tide breakers along Devil's Reef. Searchlight beam catches wet green-black ledges unrecorded on coastal charts.",
	"plate_sentinel_hill": "Plate 07: Megalithic table-stone scorched by localized lightning above Cold Spring Glen. Airborne Ibn-Ghazi ash briefly outlines a towering mass above the slab.",
	"plate_commoriom_arch": "Plate 08: Hexagonal arch of translucent glacial ice beneath Mount Voormithadreth. Incised glyphs match Gaspard du Nord's Norman-French Hyperborean fragments.",
	"plate_black_stone": "Plate 09: Sixteen-foot octagonal monolith photographed seconds before midsummer midnight. Eroded toad-serpent friezes corroborate Friedrich von Junzt's dossier.",
	"plate_specimen": "Plate 10: Canvas field tarp pulled back at Lake's Camp, revealing a six-foot crinoid barrel torso. Dissection notes recovered beside the frozen table are sealed.",
	"plate_mural": "Plate 11: Five-pointed bas-reliefs chiseled into sub-glacial limestone walls. Carving technique predates all known terrestrial strata by tens of millions of years.",
	"plate_gate": "Plate 12: Concentric pentagonal stone lock sealing the lower corridor beneath Lake's Camp. Deep score marks around the rim indicate forced entry from within.",
	"plate_beacon": "Plate 13: Phosphorescent crystalline obelisk rising from the warm abyssal waters below the Ross Ice Shelf. Its pale radiance exposed the plate without flash.",
	"plate_tablet": "Plate 14: Elevated gallery tablet mapping unknown constellations in incised brass and slate. Orne Library astronomers refuse to verify the depicted epochs.",
	"plate_ski_plane": "Plate 15: Ice-sheared fuselage of a Miskatonic Dornier ski-plane half-buried at Lake's Camp. Fuselage ribs show torsional damage inconsistent with gale winds.",
}


func _identify_photo_subject(shog_vis: bool) -> Dictionary:
	var dir_f := float(GameState.player_dir)
	var shog_in_frame := shog_vis and absf(GameState.shoggoth_x - GameState.player_x) <= 9.5 and ((GameState.shoggoth_x - GameState.player_x) * dir_f >= -1.8)
	var et_in_frame := false
	if not actors.elder_node.is_empty():
		var edx := float(actors.elder_node["x"]) - GameState.player_x
		et_in_frame = absf(edx) <= 9.5 and (edx * dir_f >= -1.8)

	if shog_in_frame and et_in_frame:
		return {
			"id": "plate_clash",
			"title": "THE ANCIENT REBELLION",
			"motif": "clash",
			"insight": 20.0,
			"caption": ARCHIVAL_PLATE_CAPTIONS["plate_clash"],
		}
	if shog_in_frame:
		return {
			"id": "plate_shoggoth",
			"title": "PROTOPLASMIC HORROR",
			"motif": "shoggoth",
			"insight": 16.0,
			"caption": ARCHIVAL_PLATE_CAPTIONS["plate_shoggoth"],
		}
	if et_in_frame:
		return {
			"id": "plate_elder",
			"title": "AWAKENED OLD ONE",
			"motif": "elder",
			"insight": 16.0,
			"caption": ARCHIVAL_PLATE_CAPTIONS["plate_elder"],
		}
	if GameState.chapter == 3:
		for p in GameState.survey_pylons:
			var pdx := float(p["x"]) - GameState.player_x
			if absf(pdx) <= 8.5 and (pdx * dir_f >= -2.0):
				return {
					"id": "plate_violet_rim",
					"title": "THE VIOLET MIRAGE",
					"motif": "rim",
					"insight": 18.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_violet_rim"],
				}

	var best_h: Dictionary = {}
	var best_d := 8.2
	for h in GameState.hotspots:
		var hdx := float(h["x"]) - GameState.player_x
		if absf(hdx) < best_d and (hdx * dir_f >= -1.5):
			var k: String = String(h.get("kind", ""))
			if k in ["specimen", "mural", "gate", "beacon", "elder_tablet", "innsmouth_zadok", "innsmouth_extract", "dunwich_altar", "hyperborea_seal", "black_stone_altar"]:
				best_d = absf(hdx)
				best_h = h
	if not best_h.is_empty():
		var hk: String = String(best_h["kind"])
		match hk:
			"innsmouth_zadok":
				return {
					"id": "plate_zadok",
					"title": "OLD ZADOK ALLEN · MARSH WHARF",
					"motif": "specimen",
					"insight": 14.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_zadok"],
				}
			"innsmouth_extract":
				return {
					"id": "plate_devils_reef",
					"title": "DEVIL'S REEF SEA-WALL",
					"motif": "beacon",
					"insight": 16.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_devils_reef"],
				}
			"dunwich_altar":
				return {
					"id": "plate_sentinel_hill",
					"title": "SENTINEL HILL STONE ALTAR",
					"motif": "gate",
					"insight": 16.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_sentinel_hill"],
				}
			"hyperborea_seal":
				return {
					"id": "plate_commoriom_arch",
					"title": "EIBON'S SATURNIAN THRESHOLD",
					"motif": "rim",
					"insight": 18.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_commoriom_arch"],
				}
			"black_stone_altar":
				return {
					"id": "plate_black_stone",
					"title": "THE BLACK STONE OF STREGOICAVAR",
					"motif": "mural",
					"insight": 18.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_black_stone"],
				}
			"specimen":
				return {
					"id": "plate_specimen",
					"title": "SPECIMEN NO. 4 TARP",
					"motif": "specimen",
					"insight": 14.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_specimen"],
				}
			"mural":
				return {
					"id": "plate_mural",
					"title": "CYCLOPEAN STAR-RELIEF",
					"motif": "mural",
					"insight": 14.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_mural"],
				}
			"gate":
				return {
					"id": "plate_gate",
					"title": "FIVE-POINTED BASALT VALVE",
					"motif": "gate",
					"insight": 14.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_gate"],
				}
			"beacon":
				return {
					"id": "plate_beacon",
					"title": "SUBTERRANEAN SEA BEACON",
					"motif": "beacon",
					"insight": 15.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_beacon"],
				}
			"elder_tablet":
				return {
					"id": "plate_tablet",
					"title": "UPPER VAULT STAR-CHART",
					"motif": "mural",
					"insight": 15.0,
					"caption": ARCHIVAL_PLATE_CAPTIONS["plate_tablet"],
				}

	if GameState.chapter == 1 and GameState.player_x < 15.5:
		return {
			"id": "plate_ski_plane",
			"title": "WRECKED 1931 SKI-PLANE",
			"motif": "plane",
			"insight": 12.0,
			"caption": ARCHIVAL_PLATE_CAPTIONS["plate_ski_plane"],
		}
	return {}


func craft_workbench_item(recipe: String) -> bool:
	match recipe:
		"thermite":
			if GameState.flares < 1 or GameState.flasks < 1 or GameState.thermite_flares >= 4:
				GameState.toast_requested.emit("Requires 1 Flare + 1 Kerosene Flask (max 4 Thermite).", 2.4)
				return false
			GameState.flares -= 1
			GameState.flasks -= 1
			GameState.thermite_flares = mini(4, GameState.thermite_flares + 1)
			GameState.crafts_completed += 1
			AudioEngine.play_sfx("workbench_craft")
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "+1 THERMITE FLARE [F]", Color(0.68, 0.95, 1.0))
			hud.refresh()
			return true
		"flashbulbs":
			var cap := GameState.max_flashbulbs()
			if GameState.battery < 20.0 or GameState.flashbulbs >= cap:
				GameState.toast_requested.emit("Requires at least 20%% Battery (max %d Flashbulbs)." % cap, 2.4)
				return false
			GameState.battery = maxf(5.0, GameState.battery - 15.0)
			GameState.flashbulbs = mini(cap, GameState.flashbulbs + 2)
			GameState.crafts_completed += 1
			AudioEngine.play_sfx("workbench_craft")
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "+2 FLASHBULBS [V]", Color(0.94, 0.97, 1.0))
			hud.refresh()
			return true
		"charge":
			if GameState.flares < 1 or GameState.flasks < 1:
				GameState.toast_requested.emit("Requires 1 Flare + 1 Kerosene Flask.", 2.4)
				return false
			GameState.flares -= 1
			GameState.flasks -= 1
			GameState.charges += 1
			GameState.crafts_completed += 1
			AudioEngine.play_sfx("workbench_craft")
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "+1 BLASTING CHARGE [C]", Color(1.0, 0.60, 0.41))
			hud.refresh()
			return true
		"temper_pick":
			if not GameState.has_pickaxe or GameState.pick_tempered or GameState.flasks < 1:
				GameState.toast_requested.emit("Requires Ice Pick & 1 Kerosene Flask.", 2.4)
				return false
			GameState.flasks -= 1
			GameState.pick_tempered = true
			GameState.crafts_completed += 1
			AudioEngine.play_sfx("workbench_craft")
			GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.35, "ICE PICK TEMPERED! (2X BREACH)", Color(0.95, 0.78, 0.36))
			hud.refresh()
			return true
	return false


func _use_flask() -> void:
	if GameState.flasks <= 0:
		GameState.toast_requested.emit("No kerosene flasks left!", 2.0)
		return
	GameState.flasks -= 1
	GameState.heat = minf(100.0, GameState.heat + 45.0)
	GameState.battery = minf(100.0, GameState.battery + 50.0)
	GameState.frost_buffer_timer = 8.0
	AudioEngine.play_sfx("flask")
	actors.spawn_debris(GameState.player_x, GameState.player_y + 1.15, Color(1.0, 0.74, 0.30), 10)
	actors.spawn_sonic_pulse(GameState.player_x, GameState.player_y + 1.15, Color(1.0, 0.76, 0.34, 0.85), 2.1)
	GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "+45 HEAT · +50% BAT · 8S FROST SHIELD", Color(1.0, 0.80, 0.42))
	GameState.note_tutorial_warmth_sanity()
	hud.refresh()
