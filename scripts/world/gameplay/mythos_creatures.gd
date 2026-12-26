class_name MythosCreatures
extends RefCounted
## Four further creatures of the expedition chapters. Each one warns before it acts
## and has a plain answer:
##
##   Mi-Go Scout    (Ch. I ruins)   buzzes a borrowed voice, then dives. Crouch or dash; a flare drives it up.
##   Flying Polyp   (Ch. I, III)    whistles, then drags you into its whirlwind. Fire does nothing;
##                                  a flashbulb disperses it, a closed bulkhead or a low tunnel stops the pull.
##   Night-Gaunt    (Ch. II)        silent; its shadow marks where it will stoop. Dash or slide clear;
##                                  it will not stoop into flare light.
##   Brown Jenkin   (Ch. IV)        titters, then darts to bite. Jump it, or keep the lamp on it.
##
## None of them exists in Chapter 0.
##
## One of the gameplay parts owned by MainGame (scripts/world/main_game.gd).

const KINDS: Array[String] = ["migo", "polyp", "nightgaunt", "jenkin"]
const MODELS := {
	"migo": "res://assets/models/creature_migo.glb",
	"polyp": "res://assets/models/creature_polyp.glb",
	"nightgaunt": "res://assets/models/creature_nightgaunt.glb",
	"jenkin": "res://assets/models/creature_jenkin.glb",
}
## Seconds of warning before each creature acts.
const WINDUP := {"migo": 1.05, "polyp": 1.20, "nightgaunt": 1.10, "jenkin": 0.75}
## Seconds the act itself lasts.
const STRIKE := {"migo": 0.60, "polyp": 1.80, "nightgaunt": 0.60, "jenkin": 0.55}
## Seconds before it will try again.
const COOLDOWN := {"migo": 8.5, "polyp": 9.5, "nightgaunt": 9.0, "jenkin": 7.0}
## How close the Professor must be for it to notice him.
const NOTICE := {"migo": 8.5, "polyp": 7.5, "nightgaunt": 13.0, "jenkin": 6.0}
const HOVER_Y := {"migo": 2.9, "polyp": 1.25, "nightgaunt": 3.7, "jenkin": 0.0}
const IDLE_GLOW := {"migo": 3.2, "polyp": 0.9, "nightgaunt": 1.1, "jenkin": 1.6}
const HALO_SIZE := {"migo": Vector2(3.4, 2.8), "polyp": Vector2(3.0, 3.0), "nightgaunt": Vector2(4.6, 3.6), "jenkin": Vector2(1.6, 0.9)}
const HALO_Y := {"migo": 0.2, "polyp": 0.0, "nightgaunt": 0.1, "jenkin": 0.25}
const HALO_IDLE := {"migo": 0.22, "polyp": 0.10, "nightgaunt": 0.45, "jenkin": 0.16}
const TARGET_LOCK := 0.38 # the marked spot stops following this long before the strike
const POLYP_PULL := 3.4
const FLARE_REACH := 5.6
const FLASH_REACH := 9.2
const SNATCH_CARRY := 5.0
const MIGO_BATTERY_SNIP := 20.0

const FIELD_NOTES := {
	"migo": ["WINGED CRUSTACEAN ON THE GALLERIES", "It buzzed my name in Lake's voice from the upper gallery, then dropped on me claws-first. A pinkish, crab-jointed thing with a puckered ellipsoid where a head should be. It cut a cell from my battery pack as neatly as a surgeon."],
	"polyp": ["THE WHISTLING IN THE DARK", "A whistling out of the floor, and then the air itself took hold of me and pulled. Half-seen, polypous, never wholly there. Flame passed straight through it; the magnesium flash scattered it for a while."],
	"nightgaunt": ["FACELESS FLIERS OVER THE BLACK SEA", "They make no sound at all. A lean, rubbery-black shape with horns curving toward one another and nothing where a face should be. Only the shadow under it gave warning. It would not come down into the flare light."],
	"jenkin": ["THE THING IN THE WALLS", "A big brown rat with a bearded, wicked little human face and hands like a child's. It tittered at me from the wainscot before it ran in to bite. It cannot bear the lamp held on it."],
}

var game: MainGame

var actors: Actors3D:
	get:
		return game.actors

## One dictionary per creature (see _spawn).
var creatures: Array[Dictionary] = []
var _time: float = 0.0
var _fire_tip_shown: bool = false


func _init(main_game: MainGame) -> void:
	game = main_game


func reset() -> void:
	_time = 0.0


func count(kind: String) -> int:
	var n := 0
	for c in creatures:
		if String(c["kind"]) == kind:
			n += 1
	return n


func first(kind: String) -> Dictionary:
	for c in creatures:
		if String(c["kind"]) == kind:
			return c
	return {}


## Where each chapter's creatures roam: [kind, start x, min x, max x].
static func layout(chapter: int) -> Array:
	var zl: float = GameState.ZONE_LEN
	match chapter:
		1:
			var rs: float = GameState.ruins_start_x
			var span: float = GameState.gate_x - rs
			if rs < 0.0 or span < zl * 2.0:
				return []
			return [
				["migo", rs + span * 0.30, rs + span * 0.12, rs + span * 0.46],
				["polyp", rs + span * 0.70, rs + span * 0.56, rs + span * 0.86],
			]
		2:
			return [["nightgaunt", zl * 1.35, zl * 0.9, GameState.world_len - 6.0]]
		3:
			return [["polyp", zl * 2.1, zl * 1.2, zl * 2.9]]
		4:
			return [["jenkin", GameState.world_len * 0.55, 10.0, GameState.world_len - 8.0]]
	return []


## Called after Actors3D has rebuilt its creatures (the dynamic root has been emptied).
func rebuild() -> void:
	creatures.clear()
	if GameState.chapter == 0 or actors == null or actors.dynamic_root == null:
		return
	for spec in layout(GameState.chapter):
		_spawn(String(spec[0]), float(spec[1]), float(spec[2]), float(spec[3]))


func _spawn(kind: String, x: float, min_x: float, max_x: float) -> void:
	var root := Node3D.new()
	root.set_meta("mythos_kind", kind)
	var mesh: Node3D = actors._load_glb(String(MODELS[kind]))
	if kind == "jenkin":
		mesh.scale = Vector3.ONE * 1.6 # a little larger than life so it reads at the camera's distance
	root.add_child(mesh)
	var joints: Dictionary = {}
	actors._collect_joints(mesh, joints)
	# own copies of the materials, so one creature can fade without touching another
	var mats: Array = []
	for mi in mesh.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		for s in range(inst.mesh.get_surface_count()):
			var src := inst.mesh.surface_get_material(s)
			if src is StandardMaterial3D:
				var dup := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				if kind == "polyp":
					dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				elif kind == "nightgaunt":
					# a Night-Gaunt takes no light at all: it is always a black shape against the cavern
					dup.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				inst.set_surface_override_material(s, dup)
				mats.append({"mat": dup, "alpha": dup.albedo_color.a})
	var light := OmniLight3D.new()
	light.omni_range = 5.5
	light.light_energy = 0.0
	light.light_color = {
		"migo": Color(0.45, 1.0, 0.70), "polyp": Color(0.62, 0.85, 1.0),
		"nightgaunt": Color(0.55, 0.60, 0.85), "jenkin": Color(1.0, 0.62, 0.22),
	}[kind]
	light.position = Vector3(0.0, 0.2, 0.9)
	root.add_child(light)
	# a soft glow behind it, so the shape always stands out from the dark (brightest as it warns)
	var halo := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = HALO_SIZE[kind]
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.albedo_texture = CampusTextures.soft_blob()
	hm.albedo_color = Color(light.light_color.r, light.light_color.g, light.light_color.b, 0.0)
	hm.disable_fog = true
	hq.material = hm
	halo.mesh = hq
	halo.position = Vector3(0.0, HALO_Y[kind], -0.9)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	var mark: MeshInstance3D = actors._danger_mark(1.05 if kind != "jenkin" else 0.75)
	mark.visible = false
	actors.dynamic_root.add_child(mark)
	root.position = Vector3(x, float(HOVER_Y[kind]), _lane_z(kind))
	actors.dynamic_root.add_child(root)
	creatures.append({
		"kind": kind, "node": root, "mesh": mesh, "joints": joints, "mats": mats, "light": light, "mark": mark,
		"x": x, "y": float(HOVER_Y[kind]), "min_x": min_x, "max_x": max_x, "dir": 1,
		"state": "PATROL", "timer": 0.0, "cd": 3.0, "target_x": x, "target_y": 0.0,
		"halo": hm, "from_x": x, "vis": 0.14 if kind == "polyp" else 1.0, "met": false, "resolved": false, "pause": 0.0,
	})


func _lane_z(kind: String) -> float:
	return -0.4 if kind == "jenkin" else (-0.15 if kind == "polyp" else -0.25)


## True while a creature is giving its warning.
func is_telegraphing(c: Dictionary) -> bool:
	return String(c["state"]) == "WINDUP"


func _start_windup(c: Dictionary) -> void:
	var kind := String(c["kind"])
	c["state"] = "WINDUP"
	c["timer"] = float(WINDUP[kind]) + GameState.get_insight_windup_bonus()
	c["target_x"] = GameState.player_x
	c["target_y"] = GameState.player_y
	c["resolved"] = false
	var dx := float(c["x"]) - GameState.player_x
	AudioEngine.play_sfx_at("telegraph", dx, -8.0)
	match kind:
		"migo":
			AudioEngine.play_sfx_at("migo_drone", dx, -3.0)
			GameState.float_text_requested.emit(float(c["x"]), float(c["y"]) + 0.9, "\"...Dyer? Up here...\"", Color(0.62, 1.0, 0.78))
		"polyp":
			AudioEngine.play_sfx_at("polyp_whistle", dx, -3.0)
			GameState.float_text_requested.emit(float(c["x"]), 2.6, "WHISTLING...", Color(0.72, 0.90, 1.0))
		"nightgaunt":
			AudioEngine.play_sfx_at("nightgaunt_wing", dx, -4.0)
		"jenkin":
			AudioEngine.play_sfx_at("jenkin_titter", dx, -3.0)
	if not bool(c["met"]):
		c["met"] = true
		var note: Array = FIELD_NOTES[kind]
		GameState.add_journal_note("mythos_" + kind, "log", String(note[0]), "+5 Insight", String(note[1]))
		GameState.insight = minf(100.0, GameState.insight + 5.0)
		GameState.toast_requested.emit({
			"migo": "MI-GO SCOUT! Crouch [S/SHIFT] or Dash [SPACE] under its dive — a Flare [F] drives it up.",
			"polyp": "FLYING POLYP! It drags you in — Flash [V] to scatter it. Fire passes through it.",
			"nightgaunt": "NIGHT-GAUNT! Watch its shadow — Dash [SPACE] or slide clear. It shuns flare light.",
			"jenkin": "BROWN JENKIN! Jump [W] over its dart, or hold the lamp on it.",
		}[kind], 5.5)


func _retreat(c: Dictionary, seconds: float, label: String = "") -> void:
	c["state"] = "RETREAT"
	c["timer"] = seconds
	c["cd"] = maxf(float(c["cd"]), float(COOLDOWN[String(c["kind"])]))
	c["dir"] = 1 if float(c["x"]) >= GameState.player_x else -1
	(c["mark"] as MeshInstance3D).visible = false
	if label != "":
		GameState.float_text_requested.emit(float(c["x"]), float(c["y"]) + 1.6, label, Color(0.72, 0.92, 0.98))


func _stun(c: Dictionary, seconds: float, label: String) -> void:
	c["state"] = "STUNNED"
	c["timer"] = seconds
	c["cd"] = maxf(float(c["cd"]), float(COOLDOWN[String(c["kind"])]))
	(c["mark"] as MeshInstance3D).visible = false
	GameState.float_text_requested.emit(float(c["x"]), float(c["y"]) + 1.6, label, Color(0.94, 0.97, 1.0))


## A magnesium flashbulb went off. Returns how many creatures it affected.
func on_camera_flash() -> int:
	var hit := 0
	var lamp_lit := GameState.lamp_on and GameState.battery > 0.0
	for c in creatures:
		var dx := float(c["x"]) - GameState.player_x
		if absf(dx) > FLASH_REACH or dx * float(GameState.player_dir) < -1.8:
			continue
		hit += 1
		var st := String(c.get("state", "PATROL"))
		var overload := lamp_lit and (st == "WINDUP" or st == "STRIKE")
		if String(c["kind"]) == "polyp":
			_retreat(c, 10.0 if overload else 7.0, "PHOTOCHEMICAL OVERLOAD! +5 INS" if overload else "DISPERSED")
			c["vis"] = 1.0 # the flash shows the whole of it for an instant
		else:
			_stun(c, 6.4 if overload else 3.4, "PHOTOCHEMICAL OVERLOAD! +5 INS" if overload else "FLASH-BLINDED")
		if overload:
			GameState.insight = minf(100.0, GameState.insight + 5.0)
			GameState.flare_flash_combos += 1
	return hit


## The ice-pick was swung at hit_x. Returns true if it struck one of these creatures.
## Timing the swing during WINDUP or STRIKE triggers a Perfect Deflect (+5 Sanity & brief invuln).
func on_swing(hit_x: float) -> bool:
	var struck := false
	for c in creatures:
		var kind := String(c["kind"])
		if kind == "polyp":
			continue # there is nothing solid to strike
		if absf(float(c["x"]) - hit_x) < 2.2 and absf(float(c["y"]) - GameState.player_y) < 1.95:
			var st := String(c.get("state", "PATROL"))
			if st == "WINDUP" or st == "STRIKE":
				_retreat(c, 7.5, "DEFLECTED! +5 SAN")
				GameState.invuln = maxf(GameState.invuln, 0.55)
				GameState.sanity = minf(100.0, GameState.sanity + 5.0)
				GameState.kills += 1
				GameState.hit_stop = maxf(GameState.hit_stop, 0.055)
				actors.spawn_debris(float(c["x"]), float(c["y"]) + 0.9, Color(0.98, 0.88, 0.62), 10)
			else:
				_retreat(c, 5.0, "DRIVEN OFF")
			struck = true
	return struck


## True when the player is standing inside an active predator telegraph/attack zone
## (used to reward last-second Perfect Dash Evades).
func is_player_in_telegraph() -> bool:
	if GameState.chapter == 0:
		return false
	for c in creatures:
		var st := String(c.get("state", "PATROL"))
		if st == "WINDUP" or st == "STRIKE":
			var tx := float(c.get("target_x", c.get("x", 0.0)))
			if absf(GameState.player_x - tx) <= 2.4 or absf(GameState.player_x - float(c["x"])) <= 2.4:
				return true
	if GameState.shoggoth_windup > 0.0 and absf(GameState.shoggoth_x - GameState.player_x) <= 4.2:
		return true
	if GameState.shoggoth_lash_windup > 0.0 and absf(GameState.shoggoth_lash_x - GameState.player_x) <= 2.8:
		return true
	return false


func _flare_near(x: float, reach: float) -> bool:
	for fl in actors.flares:
		if absf(float(fl["x"]) - x) < reach:
			return true
	return false


## True when x lies inside the protective light radius of a lit Elder Beacon (Ch. II)
## or engaged Miskatonic Campus Ward (Ch. IV).
func _in_lit_beacon_perimeter(x: float, reach: float = 7.0) -> bool:
	for b in GameState.beacons:
		if bool(b.get("lit", false)) and absf(float(b.get("x", -999.0)) - x) <= reach:
			return true
	return false


## Pulls nearby patrolling creatures toward an acoustic decoy (e.g. blasting charge)
## so the player can slip past on catwalks or through low tunnels.
func on_acoustic_decoy(decoy_x: float, radius: float = 16.0, duration: float = 6.0) -> int:
	var lured := 0
	for c in creatures:
		var kind := String(c["kind"])
		if kind == "nightgaunt":
			continue # Night-Gaunts hunt by sight, not sound
		if String(c.get("state", "PATROL")) == "PATROL" and absf(float(c["x"]) - decoy_x) <= radius:
			c["decoy_x"] = clampf(decoy_x, float(c.get("min_x", 2.0)), float(c.get("max_x", GameState.world_len - 2.0)))
			c["decoy_timer"] = duration
			lured += 1
			GameState.float_text_requested.emit(float(c["x"]), float(c["y"]) + 1.5, "DRAWN TO SOUND", Color(0.85, 0.88, 0.65))
	return lured


## True if a closed bulkhead or a standing ice wall lies between two points.
func _wall_between(x0: float, x1: float) -> bool:
	var lo := minf(x0, x1)
	var hi := maxf(x0, x1)
	for bh in GameState.bulkheads:
		if bool(bh["closed"]) and not bool(bh["broken"]) and float(bh["x"]) > lo and float(bh["x"]) < hi:
			return true
	for iw in GameState.ice_walls:
		if float(iw["x"]) > lo and float(iw["x"]) < hi:
			return true
	return false


## Moves the Professor by dx, stopping short of any wall in the way.
func _safe_shift(dx: float) -> void:
	var from := GameState.player_x
	var to := clampf(from + dx, 1.5, GameState.world_len - 1.5)
	var step := 0.5 * signf(to - from)
	var x := from
	while absf(to - x) > 0.5:
		if _wall_between(x, x + step * 2.4):
			break
		x += step
	GameState.player_x = x


func _patrol(c: Dictionary, speed: float, dt: float) -> void:
	c["x"] = float(c["x"]) + float(c["dir"]) * speed * dt
	if float(c["x"]) <= float(c["min_x"]):
		c["x"] = float(c["min_x"])
		c["dir"] = 1
	if float(c["x"]) >= float(c["max_x"]):
		c["x"] = float(c["max_x"])
		c["dir"] = -1


func update(dt: float) -> void:
	_time += dt
	GameState.wind_push_vx = 0.0
	if GameState.chapter == 0 or creatures.is_empty():
		return
	for c in creatures:
		c["cd"] = maxf(0.0, float(c["cd"]) - dt)
		if GameState.escape_active and String(c["state"]) in ["PATROL", "WINDUP"]:
			# the climax belongs to the Shoggoth: everything else gets out of the way
			_retreat(c, 999.0)
		match String(c["kind"]):
			"migo":
				_update_migo(c, dt)
			"polyp":
				_update_polyp(c, dt)
			"nightgaunt":
				_update_nightgaunt(c, dt)
			"jenkin":
				_update_jenkin(c, dt)
		_sync(c, dt)


func _can_see_player() -> bool:
	return not GameState.hidden_full and GameState.chapter_transition_timer <= 0.0 and not GameState.ended


func _track_target(c: Dictionary) -> void:
	# the marked spot follows the Professor until just before the strike, then holds
	if float(c["timer"]) > TARGET_LOCK:
		c["target_x"] = GameState.player_x
		c["target_y"] = GameState.player_y
	var mark := c["mark"] as MeshInstance3D
	mark.visible = true
	mark.position = Vector3(float(c["target_x"]), float(c["target_y"]) + 0.04, 0.15)
	var base_w := float(WINDUP[String(c["kind"])]) + GameState.get_insight_windup_bonus()
	var k := clampf(1.0 - float(c["timer"]) / maxf(0.1, base_w), 0.0, 1.0)
	mark.scale = Vector3(0.45 + 0.55 * k, 1.0, 0.6 * (0.45 + 0.55 * k))


func _step_decoy(c: Dictionary, speed: float, dt: float) -> bool:
	var t := float(c.get("decoy_timer", 0.0))
	if t <= 0.0:
		return false
	c["decoy_timer"] = maxf(0.0, t - dt)
	var tx := float(c.get("decoy_x", c["x"]))
	var dx := tx - float(c["x"])
	if absf(dx) > 0.45:
		c["dir"] = 1 if dx > 0.0 else -1
		c["x"] = clampf(float(c["x"]) + float(c["dir"]) * speed * dt, float(c["min_x"]), float(c["max_x"]))
	return true


func _update_migo(c: Dictionary, dt: float) -> void:
	var d := float(c["x"]) - GameState.player_x
	var hover := float(HOVER_Y["migo"]) + sin(_time * 1.7) * 0.18
	match String(c["state"]):
		"PATROL":
			c["y"] = move_toward(float(c["y"]), hover, 2.0 * dt)
			if _flare_near(float(c["x"]), FLARE_REACH) or _in_lit_beacon_perimeter(float(c["x"]), 6.0):
				_retreat(c, 4.5, "REPELLED")
				return
			if _step_decoy(c, 2.5, dt) and absf(d) > 2.2:
				return
			if absf(d) < float(NOTICE["migo"]) and _can_see_player() and not GameState.in_low_tunnel:
				# hang over him, a little ahead
				c["dir"] = -1 if d > 0.0 else 1
				if absf(d) > 2.6:
					c["x"] = clampf(float(c["x"]) + float(c["dir"]) * 2.2 * dt, float(c["min_x"]), float(c["max_x"]))
				if float(c["cd"]) <= 0.0:
					_start_windup(c)
			else:
				_patrol(c, 1.4, dt)
		"WINDUP":
			c["timer"] = float(c["timer"]) - dt
			c["y"] = move_toward(float(c["y"]), hover + 0.35, 1.2 * dt)
			_track_target(c)
			if _flare_near(float(c["x"]), FLARE_REACH):
				_retreat(c, 4.5, "REPELLED")
			elif not _can_see_player():
				_retreat(c, 1.5)
			elif float(c["timer"]) <= 0.0:
				c["state"] = "STRIKE"
				c["timer"] = float(STRIKE["migo"])
				c["from_x"] = float(c["x"])
				AudioEngine.play_sfx_at("elder_wing", d, -6.0, 1.5)
		"STRIKE":
			c["timer"] = float(c["timer"]) - dt
			var u := 1.0 - float(c["timer"]) / float(STRIKE["migo"])
			var dive := sin(clampf(u, 0.0, 1.0) * PI) # down and back up
			c["x"] = lerpf(float(c["from_x"]), float(c["target_x"]), clampf(u * 2.0, 0.0, 1.0))
			c["y"] = lerpf(hover + 0.35, float(c["target_y"]) + 1.15, dive)
			if u >= 0.5 and not bool(c["resolved"]):
				c["resolved"] = true
				(c["mark"] as MeshInstance3D).visible = false
				var ducked := GameState.sneaking or GameState.slide_timer > 0.0 or GameState.dash_timer > 0.0
				if absf(GameState.player_x - float(c["target_x"])) < 1.05 and absf(GameState.player_y - float(c["target_y"])) < 1.2 and not ducked:
					var before := GameState.heat
					GameState.take_damage(5.0, 9.0, "MI-GO CLAWS!")
					if GameState.heat < before:
						GameState.battery = maxf(0.0, GameState.battery - MIGO_BATTERY_SNIP)
						GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.7, "BATTERY CELL SNIPPED", Color(0.62, 1.0, 0.78))
				elif ducked and absf(GameState.player_x - float(c["target_x"])) < 1.4:
					GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "DUCKED", Color(0.62, 0.78, 0.85))
			if float(c["timer"]) <= 0.0:
				_retreat(c, 1.4)
		"RETREAT":
			c["timer"] = float(c["timer"]) - dt
			c["y"] = move_toward(float(c["y"]), hover + 0.9, 2.6 * dt)
			c["x"] = clampf(float(c["x"]) + float(c["dir"]) * 2.4 * dt, float(c["min_x"]), float(c["max_x"]))
			if float(c["timer"]) <= 0.0:
				c["state"] = "PATROL"
		"STUNNED":
			c["timer"] = float(c["timer"]) - dt
			c["y"] = move_toward(float(c["y"]), 1.9, 1.6 * dt)
			if float(c["timer"]) <= 0.0:
				_retreat(c, 2.0)


func _update_polyp(c: Dictionary, dt: float) -> void:
	var d := float(c["x"]) - GameState.player_x
	c["y"] = float(HOVER_Y["polyp"]) + sin(_time * 1.1) * 0.12
	match String(c["state"]):
		"PATROL":
			c["vis"] = move_toward(float(c["vis"]), 0.14, 0.7 * dt)
			_patrol(c, 1.1, dt)
			if not _fire_tip_shown and _flare_near(float(c["x"]), 3.0) and absf(d) < 12.0:
				_fire_tip_shown = true
				c["vis"] = 0.7
				GameState.float_text_requested.emit(float(c["x"]), 2.6, "FIRE PASSES THROUGH IT", Color(0.72, 0.90, 1.0))
			if absf(d) < float(NOTICE["polyp"]) and float(c["cd"]) <= 0.0 and _can_see_player() and not GameState.in_low_tunnel \
					and not _wall_between(float(c["x"]), GameState.player_x):
				_start_windup(c)
		"WINDUP":
			c["timer"] = float(c["timer"]) - dt
			c["vis"] = move_toward(float(c["vis"]), 1.0, 1.2 * dt)
			var mark := c["mark"] as MeshInstance3D
			mark.visible = true
			mark.position = Vector3(float(c["x"]), 0.04, 0.15)
			var k := 1.0 - float(c["timer"]) / float(WINDUP["polyp"])
			mark.scale = Vector3(0.6 + 1.6 * k, 1.0, 0.6 * (0.6 + 1.6 * k))
			if float(c["timer"]) <= 0.0:
				c["state"] = "STRIKE"
				c["timer"] = float(STRIKE["polyp"])
				AudioEngine.play_sfx_at("gust_whoosh", d, -3.0, 1.2)
		"STRIKE":
			c["timer"] = float(c["timer"]) - dt
			c["vis"] = 1.0
			var mark2 := c["mark"] as MeshInstance3D
			mark2.position = Vector3(float(c["x"]), 0.04, 0.15)
			var sheltered := GameState.hidden or GameState.in_low_tunnel or _wall_between(float(c["x"]), GameState.player_x)
			if not sheltered and absf(d) < float(NOTICE["polyp"]) + 2.0:
				# the whirlwind drags him in; keeping low halves its grip
				var pull := POLYP_PULL * (0.5 if GameState.sneaking else 1.0)
				GameState.wind_push_vx = signf(d) * pull
				c["x"] = clampf(float(c["x"]) - signf(d) * 1.6 * dt, float(c["min_x"]) - 3.0, float(c["max_x"]) + 3.0)
				if absf(d) < 1.15 and GameState.player_y < 2.6 and GameState.dash_timer <= 0.0:
					GameState.take_damage(9.0, 7.0, "WIND-RENT!")
					GameState.wind_push_vx = 0.0
					_safe_shift(-signf(d) * 3.2 if d != 0.0 else -3.2)
					_retreat(c, 2.5)
					return
			if float(c["timer"]) <= 0.0:
				_retreat(c, 2.0)
		"RETREAT":
			c["timer"] = float(c["timer"]) - dt
			c["vis"] = move_toward(float(c["vis"]), 0.05, 0.8 * dt)
			c["x"] = clampf(float(c["x"]) + float(c["dir"]) * 2.0 * dt, float(c["min_x"]), float(c["max_x"]))
			if float(c["timer"]) <= 0.0:
				c["state"] = "PATROL"
		"STUNNED":
			c["timer"] = float(c["timer"]) - dt
			if float(c["timer"]) <= 0.0:
				c["state"] = "PATROL"


func _update_nightgaunt(c: Dictionary, dt: float) -> void:
	var d := float(c["x"]) - GameState.player_x
	var hover := float(HOVER_Y["nightgaunt"]) + sin(_time * 0.9) * 0.22
	match String(c["state"]):
		"PATROL":
			c["y"] = move_toward(float(c["y"]), hover, 1.8 * dt)
			if absf(d) < float(NOTICE["nightgaunt"]) and _can_see_player() and not GameState.in_low_tunnel:
				if absf(d) > 0.25:
					c["dir"] = -1 if d > 0.0 else 1
					c["x"] = clampf(float(c["x"]) + float(c["dir"]) * 2.3 * dt, float(c["min_x"]), float(c["max_x"]))
				if absf(d) < 1.6 and float(c["cd"]) <= 0.0:
					if _flare_near(GameState.player_x, FLARE_REACH) or _in_lit_beacon_perimeter(GameState.player_x, 7.0):
						_retreat(c, 5.0, "SHIES FROM THE LIGHT")
					else:
						_start_windup(c)
			else:
				_patrol(c, 1.5, dt)
		"WINDUP":
			c["timer"] = float(c["timer"]) - dt
			c["y"] = move_toward(float(c["y"]), hover - 0.5, 0.9 * dt)
			c["x"] = move_toward(float(c["x"]), float(c["target_x"]), 3.0 * dt)
			_track_target(c)
			if _flare_near(float(c["target_x"]), FLARE_REACH) or _in_lit_beacon_perimeter(float(c["target_x"]), 7.0):
				_retreat(c, 5.0, "SHIES FROM THE LIGHT")
			elif not _can_see_player():
				_retreat(c, 2.0)
			elif float(c["timer"]) <= 0.0:
				c["state"] = "STRIKE"
				c["timer"] = float(STRIKE["nightgaunt"])
				c["from_x"] = float(c["x"])
		"STRIKE":
			c["timer"] = float(c["timer"]) - dt
			var u := 1.0 - float(c["timer"]) / float(STRIKE["nightgaunt"])
			var stoop := sin(clampf(u, 0.0, 1.0) * PI)
			c["x"] = lerpf(float(c["from_x"]), float(c["target_x"]), clampf(u * 2.0, 0.0, 1.0))
			c["y"] = lerpf(hover - 0.5, float(c["target_y"]) + 1.25, stoop)
			if u >= 0.5 and not bool(c["resolved"]):
				c["resolved"] = true
				(c["mark"] as MeshInstance3D).visible = false
				var clear := GameState.dash_timer > 0.0 or GameState.slide_timer > 0.0 or GameState.hidden
				if absf(GameState.player_x - float(c["target_x"])) < 1.0 and absf(GameState.player_y - float(c["target_y"])) < 1.2 and not clear:
					var before := GameState.sanity
					GameState.take_damage(5.0, 9.0, "SNATCHED!")
					if GameState.sanity < before:
						# carried off and dropped back the way he came
						_safe_shift(-float(GameState.player_dir) * SNATCH_CARRY)
						GameState.player_vx = 0.0
						GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.7, "CARRIED OFF & DROPPED", Color(0.70, 0.74, 0.95))
			if float(c["timer"]) <= 0.0:
				_retreat(c, 1.6)
		"RETREAT":
			c["timer"] = float(c["timer"]) - dt
			c["y"] = move_toward(float(c["y"]), hover + 0.7, 2.4 * dt)
			c["x"] = clampf(float(c["x"]) + float(c["dir"]) * 2.6 * dt, float(c["min_x"]), float(c["max_x"]))
			if float(c["timer"]) <= 0.0:
				c["state"] = "PATROL"
		"STUNNED":
			c["timer"] = float(c["timer"]) - dt
			c["y"] = move_toward(float(c["y"]), hover + 0.4, 1.5 * dt)
			if float(c["timer"]) <= 0.0:
				_retreat(c, 2.5)


func _update_jenkin(c: Dictionary, dt: float) -> void:
	var d := float(c["x"]) - GameState.player_x
	c["y"] = 0.0
	var facing_it := (1 if d >= 0.0 else -1) == GameState.player_dir
	var lamp_on_it := GameState.lamp_on and GameState.battery > 0.0 and facing_it and absf(d) < 6.5 and GameState.player_y < 1.2
	match String(c["state"]):
		"PATROL":
			if lamp_on_it or _flare_near(float(c["x"]), 4.0) or _in_lit_beacon_perimeter(float(c["x"]), 7.0):
				# it cannot bear the light held on it or a lit campus ward
				c["dir"] = 1 if d >= 0.0 else -1
				c["x"] = clampf(float(c["x"]) + float(c["dir"]) * 4.2 * dt, float(c["min_x"]), float(c["max_x"]))
				c["cd"] = maxf(float(c["cd"]), 1.5)
				return
			if _step_decoy(c, 3.4, dt) and absf(d) > 2.2:
				return
			c["pause"] = float(c["pause"]) - dt
			if float(c["pause"]) > 0.0:
				pass # sits up and listens
			else:
				_patrol(c, 2.6, dt)
				if float(c["pause"]) < -1.8:
					c["pause"] = randf_range(0.5, 1.1)
					AudioEngine.play_sfx_at("jenkin_skitter", d, -14.0)
			if absf(d) < float(NOTICE["jenkin"]) and float(c["cd"]) <= 0.0 and _can_see_player() and GameState.player_y < 1.0 and not _in_lit_beacon_perimeter(GameState.player_x, 7.0):
				c["dir"] = -1 if d > 0.0 else 1
				_start_windup(c)
		"WINDUP":
			c["timer"] = float(c["timer"]) - dt
			c["dir"] = -1 if d > 0.0 else 1
			var mark := c["mark"] as MeshInstance3D
			mark.visible = true
			# the mark runs along the floor from the rat toward where it will bite
			mark.position = Vector3(float(c["x"]) + float(c["dir"]) * 1.6, 0.04, 0.15)
			mark.scale = Vector3(2.2, 1.0, 0.22)
			if lamp_on_it or _in_lit_beacon_perimeter(GameState.player_x, 7.0):
				_retreat(c, 2.5, "COWERS FROM THE LIGHT")
			elif float(c["timer"]) <= 0.0:
				c["state"] = "STRIKE"
				c["timer"] = float(STRIKE["jenkin"])
				AudioEngine.play_sfx_at("jenkin_skitter", d, -6.0, 1.2)
		"STRIKE":
			c["timer"] = float(c["timer"]) - dt
			(c["mark"] as MeshInstance3D).visible = false
			c["x"] = clampf(float(c["x"]) + float(c["dir"]) * 9.0 * dt, float(c["min_x"]) - 2.0, float(c["max_x"]) + 2.0)
			if not bool(c["resolved"]) and absf(float(c["x"]) - GameState.player_x) < 0.75:
				c["resolved"] = true
				if GameState.player_y < 0.55 and GameState.dash_timer <= 0.0:
					GameState.take_damage(3.0, 8.0, "JENKIN'S BITE!")
				else:
					GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "CLEARED IT", Color(0.62, 0.78, 0.85))
			if float(c["timer"]) <= 0.0:
				_retreat(c, 2.5)
		"RETREAT":
			c["timer"] = float(c["timer"]) - dt
			c["x"] = clampf(float(c["x"]) + float(c["dir"]) * 4.4 * dt, float(c["min_x"]), float(c["max_x"]))
			if float(c["timer"]) <= 0.0:
				c["state"] = "PATROL"
		"STUNNED":
			c["timer"] = float(c["timer"]) - dt
			if float(c["timer"]) <= 0.0:
				_retreat(c, 3.0)


func _joint(c: Dictionary, key: String) -> Node3D:
	return (c["joints"] as Dictionary).get(key, null) as Node3D


## Places the model and plays its procedural animation.
func _sync(c: Dictionary, dt: float) -> void:
	var node := c["node"] as Node3D
	if not is_instance_valid(node):
		return
	var kind := String(c["kind"])
	var state := String(c["state"])
	node.position = Vector3(float(c["x"]), float(c["y"]), _lane_z(kind))
	var face := 0.0 if int(c["dir"]) >= 0 else PI
	if kind != "polyp":
		node.rotation.y = lerp_angle(node.rotation.y, face, clampf(dt * 9.0, 0.0, 1.0))
	var warn := 0.0
	if state == "WINDUP":
		warn = 1.0 - float(c["timer"]) / float(WINDUP[kind])
	elif state == "STRIKE":
		warn = 1.0
	var light := c["light"] as OmniLight3D
	# a faint glow of its own keeps the silhouette readable in the dark; the warning flares it up
	var idle_glow: float = float(IDLE_GLOW[kind]) * (clampf(float(c["vis"]), 0.0, 1.0) if kind == "polyp" else 1.0)
	light.light_energy = lerpf(light.light_energy, idle_glow + warn * 5.0, clampf(dt * 10.0, 0.0, 1.0))
	var halo_mat := c["halo"] as StandardMaterial3D
	var halo_a: float = (float(HALO_IDLE[kind]) + warn * 0.5) * (clampf(float(c["vis"]), 0.0, 1.0) if kind == "polyp" else 1.0)
	halo_mat.albedo_color.a = lerpf(halo_mat.albedo_color.a, halo_a, clampf(dt * 10.0, 0.0, 1.0))
	var t := _time
	match kind:
		"migo":
			var beat := 26.0 if state != "STUNNED" else 6.0
			var flap := sin(t * beat) * 0.55
			var wn := _joint(c, "Rig_WingNear")
			var wf := _joint(c, "Rig_WingFar")
			if wn:
				wn.rotation.x = flap - 0.15
			if wf:
				wf.rotation.x = -flap + 0.15
			var spread := 0.75 * warn
			for key in ["Rig_ClawNear", "Rig_ClawFar"]:
				var cl := _joint(c, key)
				if cl:
					cl.rotation.z = lerpf(cl.rotation.z, spread + sin(t * 3.1) * 0.08, clampf(dt * 10.0, 0.0, 1.0))
			var legs := _joint(c, "Rig_Legs")
			if legs:
				legs.rotation.z = sin(t * 2.3) * 0.10 - 0.25 * warn
			var ab := _joint(c, "Rig_Abdomen")
			if ab:
				ab.rotation.z = sin(t * 1.9) * 0.12 + 0.3 * warn
			var hd := _joint(c, "Rig_Head")
			if hd:
				hd.rotation.x = sin(t * 4.3) * 0.10
				hd.rotation.z = -0.35 * warn
			node.rotation.z = -0.5 * (1.0 if state == "STRIKE" else 0.0) * (1.0 if int(c["dir"]) >= 0 else -1.0)
		"polyp":
			var spin := 1.2 + warn * 7.0
			var va := _joint(c, "Rig_VortexA")
			var vb := _joint(c, "Rig_VortexB")
			var vc := _joint(c, "Rig_VortexC")
			if va:
				va.rotation.y += spin * dt
			if vb:
				vb.rotation.y -= spin * 0.8 * dt
			if vc:
				vc.rotation.y += spin * 1.3 * dt
			var core := _joint(c, "Rig_Core")
			if core:
				var pulse := 1.0 + sin(t * 2.6) * 0.05 + warn * 0.10
				core.scale = Vector3(pulse, 2.0 - pulse, pulse)
				core.rotation.y += 0.3 * dt
			var st := _joint(c, "Rig_Stalks")
			if st:
				st.rotation.z = sin(t * 1.4) * 0.14
				st.rotation.x = cos(t * 1.1) * 0.12
			for entry in c["mats"]:
				var m := entry["mat"] as StandardMaterial3D
				m.albedo_color.a = float(entry["alpha"]) * clampf(float(c["vis"]), 0.0, 1.0)
		"nightgaunt":
			var glide := sin(t * 2.4) * 0.16
			var beat2 := (sin(t * 13.0) * 0.55) if state in ["WINDUP", "RETREAT"] else glide
			var gn := _joint(c, "Rig_WingNear")
			var gf := _joint(c, "Rig_WingFar")
			var fold := 0.85 if state == "STRIKE" else 0.0
			if gn:
				gn.rotation.x = lerpf(gn.rotation.x, beat2 - fold, clampf(dt * 12.0, 0.0, 1.0))
			if gf:
				gf.rotation.x = lerpf(gf.rotation.x, -beat2 + fold, clampf(dt * 12.0, 0.0, 1.0))
			for key2 in ["Rig_ArmNear", "Rig_ArmFar"]:
				var arm := _joint(c, key2)
				if arm:
					arm.rotation.z = lerpf(arm.rotation.z, -0.9 * warn, clampf(dt * 9.0, 0.0, 1.0))
			var tail := _joint(c, "Rig_Tail")
			if tail:
				tail.rotation.x = sin(t * 2.1) * 0.35
				tail.rotation.z = cos(t * 1.6) * 0.18
			var gl := _joint(c, "Rig_Legs")
			if gl:
				gl.rotation.z = sin(t * 1.3) * 0.08 + 0.3 * warn
			var gh := _joint(c, "Rig_Head")
			if gh:
				gh.rotation.z = -0.3 * warn
		"jenkin":
			var moving := state in ["STRIKE", "RETREAT"] or (state == "PATROL" and float(c["pause"]) <= 0.0)
			var gait := sin(t * (30.0 if state == "STRIKE" else 20.0)) * (0.7 if moving else 0.0)
			var an := _joint(c, "Rig_ArmNear")
			var af := _joint(c, "Rig_ArmFar")
			var ln := _joint(c, "Rig_LegNear")
			var lf := _joint(c, "Rig_LegFar")
			if an:
				an.rotation.z = gait
			if af:
				af.rotation.z = -gait
			if ln:
				ln.rotation.z = -gait
			if lf:
				lf.rotation.z = gait
			var tl := _joint(c, "Rig_Tail")
			if tl:
				tl.rotation.y = sin(t * 5.0) * 0.35
				tl.rotation.z = 0.25 * warn
			var jh := _joint(c, "Rig_Head")
			if jh:
				# sits up to look about when it pauses; lowers its head to charge
				jh.rotation.z = lerpf(jh.rotation.z, (0.45 if not moving and state == "PATROL" else 0.0) - 0.25 * warn, clampf(dt * 8.0, 0.0, 1.0))
			var jaw := _joint(c, "Rig_Jaw")
			if jaw:
				jaw.rotation.z = -absf(sin(t * 16.0)) * 0.45 * warn
			(c["mesh"] as Node3D).position.y = absf(sin(t * 20.0)) * 0.03 if moving else 0.0
