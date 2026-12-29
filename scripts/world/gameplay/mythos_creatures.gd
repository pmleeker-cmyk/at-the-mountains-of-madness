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
## The four later expeditions each have one creature of their own, shown where that chapter's
## threat already is. These are the chapter's "stalker": a sculpted rig with an idle and a stalk,
## lit from behind so it reads as a shape. They add no attack of their own.
##
##   Deep One            (Ch. V)     prowls where the unseen pursuer is; recoils from the flashbulb.
##   Dunwich Horror      (Ch. VI)    stands where the invisible entity is, and can only be seen while
##                                   the Powder of Ibn-Ghazi clings to it.
##   Voormis             (Ch. VII)   keeps the ice-arches with its spear, where the pursuer is.
##   Black Stone entity  (Ch. VIII)  rises out of the ground beside the monolith as midnight nears.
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
## chapter -> the creature that haunts it
const STALKER_KIND := {5: "deep_one", 6: "dunwich_horror", 7: "voormis", 8: "black_stone_entity"}
const STALKER_MODELS := {
	"deep_one": "res://assets/models/creature_deep_one.glb",
	"dunwich_horror": "res://assets/models/creature_dunwich_horror.glb",
	"voormis": "res://assets/models/creature_voormis.glb",
	"black_stone_entity": "res://assets/models/creature_black_stone_entity.glb",
}
const STALKER_SCALE := {"deep_one": 0.96, "dunwich_horror": 1.0, "voormis": 1.05, "black_stone_entity": 1.0}
## how far behind the walking lane each one stands (the big two stay well back of it)
const STALKER_Z := {"deep_one": -0.62, "dunwich_horror": -2.35, "voormis": -0.78, "black_stone_entity": -2.6}
const STALKER_HEIGHT := {"deep_one": 1.9, "dunwich_horror": 4.3, "voormis": 2.6, "black_stone_entity": 3.2}
## the light that stands behind each one and draws its outline
const STALKER_RIM := {
	"deep_one": Color(0.42, 0.95, 0.80), "dunwich_horror": Color(0.72, 0.42, 1.0),
	"voormis": Color(0.56, 0.82, 1.0), "black_stone_entity": Color(1.0, 0.46, 0.20),
}
const STALKER_STALK_REACH := 10.0 # metres at which a stalker stops idling and leans toward Dyer
const TOAD_SUNK_Y := -2.05 # the Black Stone entity at dusk: only horns and eyes above the turf
const TOAD_BESIDE_STONE := 3.7 # metres along the summit from the monolith
const DUST_GLITTER := Color(0.90, 0.86, 0.62) # Ibn-Ghazi's powder on the Horror's hide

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
var stalker: Dictionary = {} # the chapter creature of Chapters V-VIII (empty elsewhere)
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
	stalker = {}
	if GameState.chapter == 0 or actors == null or actors.dynamic_root == null:
		return
	for spec in layout(GameState.chapter):
		_spawn(String(spec[0]), float(spec[1]), float(spec[2]), float(spec[3]))
	if STALKER_KIND.has(GameState.chapter):
		_spawn_stalker(String(STALKER_KIND[GameState.chapter]))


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


const BESTIARY_KIND_MAP := {
	"polyp": "flying_polyp",
	"migo": "mi_go",
	"nightgaunt": "night_gaunt",
	"jenkin": "brown_jenkin",
}


## A magnesium flashbulb went off. Returns how many creatures it affected.
func on_camera_flash() -> int:
	var hit := 0
	var lamp_lit := GameState.lamp_on and GameState.battery > 0.0
	for c in creatures:
		var dx := float(c["x"]) - GameState.player_x
		if absf(dx) > FLASH_REACH or dx * float(GameState.player_dir) < -1.8:
			continue
		hit += 1
		var ckind := String(c["kind"])
		GameState.record_bestiary_encounter(String(BESTIARY_KIND_MAP.get(ckind, ckind)))
		var st := String(c.get("state", "PATROL"))
		var overload := lamp_lit and (st == "WINDUP" or st == "STRIKE")
		if ckind == "polyp":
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
		var cx := float(c["x"])
		var dx_dir := (cx - GameState.player_x) * float(GameState.player_dir)
		var in_reach := absf(cx - hit_x) < 2.2 or (dx_dir >= -0.65 and dx_dir <= 2.95)
		if kind == "polyp":
			if in_reach and absf(float(c["y"]) - GameState.player_y) < 2.4:
				GameState.record_bestiary_encounter("flying_polyp")
				c["vis"] = maxf(float(c.get("vis", 0.14)), 0.72)
				actors.spawn_sonic_pulse(cx, float(c["y"]) + 0.55, Color(0.62, 0.88, 1.0, 0.85), 2.1)
				GameState.float_text_requested.emit(cx, float(c["y"]) + 1.45, "INTANGIBLE · FLASH [V]!", Color(0.72, 0.92, 1.0))
			continue # there is nothing solid to strike
		if in_reach and absf(float(c["y"]) - GameState.player_y) < 1.95:
			GameState.record_bestiary_encounter(String(BESTIARY_KIND_MAP.get(kind, kind)))
			var st := String(c.get("state", "PATROL"))
			if st == "WINDUP" or st == "STRIKE":
				_retreat(c, 7.5, "DEFLECTED! +5 SAN")
				GameState.invuln = maxf(GameState.invuln, 0.55)
				GameState.sanity = minf(100.0, GameState.sanity + 5.0)
				GameState.kills += 1
				GameState.hit_stop = maxf(GameState.hit_stop, 0.055)
				actors.spawn_debris(cx, float(c["y"]) + 0.9, Color(0.98, 0.88, 0.62), 10)
			else:
				_retreat(c, 5.0, "DRIVEN OFF")
				actors.spawn_debris(cx, float(c["y"]) + 0.9, Color(0.84, 0.92, 0.96), 6)
			struck = true

	# Chapters V-VIII featured stalkers (Deep One, Voormis, Dunwich Horror)
	if not stalker.is_empty() and GameState.player_y < 1.95:
		var skind := String(stalker.get("kind", ""))
		var sx := float(stalker.get("x", -999.0))
		var sdx_dir := (sx - GameState.player_x) * float(GameState.player_dir)
		var s_in_reach := absf(sx - hit_x) < 2.5 or (sdx_dir >= -0.75 and sdx_dir <= 3.15)
		if s_in_reach:
			if skind in ["deep_one", "voormis"]:
				var push := 1.0 if sx >= GameState.player_x else -1.0
				if GameState.shoggoth_stun <= 0.0:
					var is_parry := GameState.shoggoth_windup > 0.0 and GameState.shoggoth_stun_immunity <= 0.0
					var temper_bonus := float(GameState.get_gear_tier("ice_pick_temper") - 1) * 0.35
					AudioEngine.play_sfx("hit")
					if is_parry:
						GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 3.4, 2.5, GameState.world_len - 2.5)
						GameState.shoggoth_stun = 2.6 + temper_bonus
						GameState.shoggoth_stun_max = GameState.shoggoth_stun
						GameState.shoggoth_stun_immunity = GameState.shoggoth_stun + 2.4
						GameState.shoggoth_windup = 0.0
						GameState.shoggoth_lunging = 0.0
						GameState.shoggoth_state = "STUNNED"
						GameState.invuln = maxf(GameState.invuln, 0.55)
						GameState.sanity = minf(100.0, GameState.sanity + 5.0)
						GameState.hit_stop = maxf(GameState.hit_stop, 0.06)
						actors.spawn_debris(sx, 1.45, Color(1.0, 0.84, 0.44), 12)
						actors.spawn_sonic_pulse(sx, 1.45, Color(1.0, 0.84, 0.44, 0.90), 2.8)
						GameState.float_text_requested.emit(sx, 2.55, "PARRIED! STUNNED!", Color(1.0, 0.88, 0.48))
					else:
						GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 2.4, 2.5, GameState.world_len - 2.5)
						GameState.shoggoth_recoil = maxf(GameState.shoggoth_recoil, 0.65)
						actors.spawn_debris(sx, 1.35, Color(0.52, 0.86, 0.84), 6)
						GameState.float_text_requested.emit(sx, 2.4, "SHOVED!", Color(0.68, 0.95, 0.96))
				else:
					GameState.shoggoth_x = clampf(GameState.shoggoth_x + push * 0.8, 2.5, GameState.world_len - 2.5)
					actors.spawn_debris(sx, 1.3, Color(0.52, 0.86, 0.84), 4)
					GameState.float_text_requested.emit(sx, 2.4, "STUNNED — MOVE PAST!", Color(0.95, 0.82, 0.44))
				struck = true
			elif skind == "dunwich_horror":
				if float(stalker.get("vis", 0.0)) < 0.25:
					actors.spawn_sonic_pulse(sx, 1.4, Color(0.78, 0.68, 1.0, 0.78), 2.0)
					GameState.float_text_requested.emit(sx, 2.3, "UNSEEN · DUST WITH POWDER!", Color(0.84, 0.76, 1.0))
				else:
					actors.spawn_debris(sx, 1.5, Color(0.84, 0.78, 0.96), 6)
					GameState.float_text_requested.emit(sx, 2.3, "BANISH AT ALTAR!", Color(0.92, 0.82, 1.0))
	return struck


## Blast concussion stuns and drives back nearby patrolling Mythos creatures.
func on_blast(cx: float, radius: float = 7.5) -> int:
	var affected := 0
	for c in creatures:
		if absf(float(c.get("x", -999.0)) - cx) <= radius:
			_retreat(c, 5.5, "BLAST-DRIVEN!")
			actors.spawn_debris(float(c["x"]), float(c.get("y", 1.0)) + 0.6, Color(0.98, 0.74, 0.42), 8)
			affected += 1
	return affected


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
	if GameState.chapter in [1, 2, 3, 4, 5, 7] and GameState.shoggoth_windup > 0.0 and absf(GameState.shoggoth_x - GameState.player_x) <= 4.2:
		return true
	if GameState.chapter in [1, 2, 3, 4] and GameState.shoggoth_lash_windup > 0.0 and absf(GameState.shoggoth_lash_x - GameState.player_x) <= 2.8:
		return true
	if GameState.chapter == 6 and game.dunwich != null and game.dunwich.shock_telegraph > 0.0 and absf(game.dunwich.entity_x - GameState.player_x) <= 4.5:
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
	_update_stalker(dt)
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
					GameState.take_damage(5.0, 9.0, "MI-GO CLAWS!", float(c["x"]))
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
			var polyp_dur := maxf(0.1, float(WINDUP["polyp"]) + GameState.get_insight_windup_bonus())
			var k := clampf(1.0 - float(c["timer"]) / polyp_dur, 0.0, 1.0)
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
					GameState.take_damage(9.0, 7.0, "WIND-RENT!", float(c["x"]))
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
					GameState.take_damage(5.0, 9.0, "SNATCHED!", float(c["x"]))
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
					GameState.take_damage(3.0, 8.0, "JENKIN'S BITE!", float(c["x"]))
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
		var w_dur := maxf(0.1, float(WINDUP[kind]) + GameState.get_insight_windup_bonus())
		warn = clampf(1.0 - float(c["timer"]) / w_dur, 0.0, 1.0)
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


# ---------------------------------------------------------------------------
# The chapter creatures of Chapters V-VIII
# ---------------------------------------------------------------------------
## Where the chapter's creature belongs right now: x along the level, and whether it is being hunted by.
func stalker_anchor_x(kind: String) -> float:
	match kind:
		"dunwich_horror":
			return game.dunwich.entity_x
		"black_stone_entity":
			return GameState.gate_x - TOAD_BESIDE_STONE
	return GameState.shoggoth_x


func _spawn_stalker(kind: String) -> void:
	var root := Node3D.new()
	root.name = "Stalker_%s" % kind
	root.set_meta("chapter_creature", kind)
	var mesh: Node3D = actors._load_glb(String(STALKER_MODELS[kind]))
	mesh.scale = Vector3.ONE * float(STALKER_SCALE[kind])
	root.add_child(mesh)
	var joints: Dictionary = {}
	actors._collect_joints(mesh, joints)
	# its own copies of the materials, so the Horror can fade in and out with the dust
	var mats: Array = []
	for mi in mesh.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		if inst.mesh == null:
			continue
		for s in range(inst.mesh.get_surface_count()):
			var src := inst.mesh.surface_get_material(s)
			if src is StandardMaterial3D:
				var dup := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				if kind == "dunwich_horror":
					dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				inst.set_surface_override_material(s, dup)
				mats.append({"mat": dup, "alpha": dup.albedo_color.a, "lit": dup.emission_enabled})
	var h: float = float(STALKER_HEIGHT[kind])
	var tint: Color = STALKER_RIM[kind]
	# silhouette lighting: one light behind and above, and a soft glow on the wall behind
	var rim := OmniLight3D.new()
	rim.name = "RimLight"
	rim.light_color = tint
	rim.light_energy = 2.6
	rim.omni_range = h * 2.4
	rim.omni_attenuation = 1.2
	rim.position = Vector3(-0.35, h * 0.92, -1.3 - h * 0.22)
	root.add_child(rim)
	# and a faint one in front, so the shape is never only a black hole in a dark level
	var fill := OmniLight3D.new()
	fill.name = "FillLight"
	fill.light_color = tint.lerp(Color(1.0, 1.0, 1.0), 0.35)
	fill.light_energy = 1.1
	fill.omni_range = h * 1.9
	fill.omni_attenuation = 1.4
	fill.position = Vector3(0.4, h * 0.62, 1.5 + h * 0.12)
	root.add_child(fill)
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var hq := QuadMesh.new()
	hq.size = Vector2(h * 1.7, h * 1.45)
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.albedo_texture = CampusTextures.soft_blob()
	hm.albedo_color = Color(tint.r, tint.g, tint.b, 0.0)
	hm.disable_fog = true
	hq.material = hm
	halo.mesh = hq
	halo.position = Vector3(0.0, h * 0.52, -1.0 - h * 0.30)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	var x := stalker_anchor_x(kind)
	root.position = Vector3(x, 0.0, float(STALKER_Z[kind]))
	actors.dynamic_root.add_child(root)

	# Bespoke diegetic 3D ground/air telegraph meshes per chapter stalker (readable without any HUD banner)
	var tele_lane := MeshInstance3D.new()
	tele_lane.name = "StalkerTelegraphLane"
	var lquad := QuadMesh.new()
	lquad.size = Vector2(4.2, 1.55 if kind == "dunwich_horror" else 1.15)
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lmat.albedo_texture = CampusTextures.soft_blob()
	lmat.albedo_color = Color(tint.r, tint.g, tint.b, 0.44)
	lmat.disable_fog = true
	lquad.material = lmat
	tele_lane.mesh = lquad
	tele_lane.rotation_degrees.x = -90.0
	tele_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tele_lane.visible = false
	actors.dynamic_root.add_child(tele_lane)

	var tele_ring := MeshInstance3D.new()
	tele_ring.name = "StalkerTelegraphRing"
	var rtor := TorusMesh.new()
	rtor.inner_radius = 0.97
	rtor.outer_radius = 1.015
	rtor.rings = 32
	rtor.ring_segments = 8
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.disable_fog = true
	rmat.emission_enabled = false
	rmat.albedo_color = Color(tint.r * 0.72, tint.g * 0.72, tint.b * 0.72, 0.42)
	rtor.material = rmat
	tele_ring.mesh = rtor
	if kind == "black_stone_entity":
		tele_ring.rotation_degrees.x = 90.0
	tele_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tele_ring.visible = false
	actors.dynamic_root.add_child(tele_ring)

	stalker = {
		"kind": kind, "node": root, "mesh": mesh, "joints": joints, "mats": mats, "rim": rim, "fill": fill, "halo": hm,
		"tele_lane": tele_lane, "tele_lane_mat": lmat, "tele_ring": tele_ring, "tele_ring_mat": rmat,
		"x": x, "last_x": x, "dir": -1, "stalk": 0.0, "walk": 0.0, "gait": 0.0, "vis": 0.0 if kind == "dunwich_horror" else 1.0,
		"rise": 0.0, "state": "IDLE", "telegraphing": false,
	}
	_update_stalker(0.0)


## How much of the creature can be seen: 0 hidden, 1 plain.
func _stalker_target_vis(kind: String) -> float:
	if kind == "dunwich_horror":
		return 1.0 if game.dunwich.is_entity_visible() else 0.0
	return 1.0


func _sj(key: String) -> Node3D:
	return (stalker["joints"] as Dictionary).get(key, null) as Node3D


func _sj_rot(key: String, target: Vector3, rate: float) -> void:
	var j := _sj(key)
	if j:
		j.rotation = j.rotation.lerp(target, clampf(rate, 0.0, 1.0))


func _update_stalker(dt: float) -> void:
	if stalker.is_empty():
		return
	var node := stalker["node"] as Node3D
	if not is_instance_valid(node):
		stalker = {}
		return
	var kind := String(stalker["kind"])
	var t := _time
	var snap := dt <= 0.0
	var k := 1.0 if snap else clampf(dt * 6.0, 0.0, 1.0)
	var ax := stalker_anchor_x(kind)
	var dist := absf(ax - GameState.player_x)
	var stunned := (kind in ["deep_one", "voormis"] and GameState.shoggoth_stun > 0.0) or (kind == "black_stone_entity" and GameState.stregoicavar_eclipse_timer > 0.0)
	var winding_up := false
	var lunging := false
	if kind in ["deep_one", "voormis"]:
		winding_up = GameState.shoggoth_windup > 0.0
		lunging = GameState.shoggoth_state == "LUNGE"
	elif kind == "dunwich_horror" and game.dunwich != null and not game.dunwich.banished:
		winding_up = game.dunwich.shock_telegraph > 0.0
	elif kind == "black_stone_entity" and GameState.stregoicavar_midnight_timer > 0.0 and not stunned:
		winding_up = absf(GameState.player_x - GameState.stregoicavar_shadow_x) < 4.8 or GameState.stregoicavar_midnight_timer < 25.0
	stalker["telegraphing"] = winding_up

	var hunting := (kind in ["deep_one", "voormis"] and GameState.shoggoth_state in ["HUNT", "WINDUP", "LUNGE"]) or winding_up
	var want_stalk := 0.0 if stunned else (1.0 if (hunting or dist < STALKER_STALK_REACH) else 0.0)
	var stalk: float = lerpf(float(stalker["stalk"]), want_stalk, 1.0 if snap else clampf(dt * 2.5, 0.0, 1.0))
	stalker["stalk"] = stalk
	stalker["state"] = "RECOIL" if stunned else ("WINDUP" if winding_up else ("STALK" if want_stalk > 0.5 else "IDLE"))

	# a prowl of its own round the anchor, so it is never a statue even when the pursuer waits
	var prowl := 0.0
	if not hunting:
		if kind == "deep_one":
			prowl = sin(t * 0.42) * 1.5 * (1.0 - stalk * 0.6)
		elif kind == "voormis":
			prowl = sin(t * 0.21) * 0.6 * (1.0 - stalk)
	var x := ax + prowl
	var last_x: float = float(stalker["last_x"])
	var speed := 0.0 if snap else absf(x - last_x) / maxf(dt, 0.0001)
	var walk: float = lerpf(float(stalker["walk"]), clampf(speed / 1.2, 0.0, 1.0), k)
	stalker["walk"] = walk
	stalker["gait"] = float(stalker["gait"]) + dt * (2.0 + speed * 2.4)
	var gait: float = float(stalker["gait"])
	stalker["last_x"] = x
	stalker["x"] = x

	# facing: toward Dyer when stalking, otherwise the way it walks
	if kind != "black_stone_entity":
		if stalk > 0.4 or stunned or winding_up:
			stalker["dir"] = 1 if GameState.player_x >= x else -1
		elif absf(x - last_x) > 0.0005:
			stalker["dir"] = 1 if x > last_x else -1
	var dir: int = int(stalker["dir"])
	var dir_f := float(dir)
	var face := 0.0 if dir >= 0 else PI
	if kind == "black_stone_entity":
		face = -0.95 # squatting beside the monolith, turned out toward the path
	elif kind == "dunwich_horror":
		face += -0.35 if dir >= 0 else 0.35 # a quarter turn to the lane, so the face shows
	node.rotation.y = face if snap else lerp_angle(node.rotation.y, face, clampf(dt * 5.0, 0.0, 1.0))

	# seen or unseen
	var vis: float = lerpf(float(stalker["vis"]), _stalker_target_vis(kind), 1.0 if snap else clampf(dt * 3.2, 0.0, 1.0))
	if kind == "dunwich_horror" and game.dunwich.banished:
		vis = 0.0
	stalker["vis"] = vis
	node.visible = vis > 0.02
	var y := 0.0
	if kind == "black_stone_entity":
		# midnight draws it up out of the hill
		var rise := clampf(1.0 - GameState.stregoicavar_midnight_timer / 90.0, 0.0, 1.0)
		rise = rise * rise * (3.0 - 2.0 * rise)
		stalker["rise"] = rise
		y = lerpf(TOAD_SUNK_Y, 0.0, rise) + sin(t * 0.9) * 0.03
	node.position = Vector3(x, y, float(STALKER_Z[kind]))

	var dusted := kind == "dunwich_horror" and vis > 0.02
	for m in stalker["mats"] as Array:
		var sm := m["mat"] as StandardMaterial3D
		if kind == "dunwich_horror":
			sm.albedo_color.a = float(m["alpha"]) * vis
			if not bool(m["lit"]):
				# the powder itself: a cold glitter over the hide, flickering as it blows off
				sm.emission_enabled = dusted
				sm.emission = DUST_GLITTER
				sm.emission_energy_multiplier = (0.30 + 0.14 * sin(t * 9.0 + sm.albedo_color.r * 20.0)) * vis
	var rim := stalker["rim"] as OmniLight3D
	rim.light_energy = (2.6 + stalk * 1.6 + (2.4 if winding_up else 0.0) + (2.0 if stunned else 0.0)) * vis
	var halo := stalker["halo"] as StandardMaterial3D
	(stalker["fill"] as OmniLight3D).light_energy = (1.1 + stalk * 0.5 + (0.9 if winding_up else 0.0)) * vis
	halo.albedo_color.a = (0.30 + stalk * 0.16 + (0.24 if winding_up else 0.0)) * vis

	# Update diegetic 3D physical telegraphs in the walking lane
	var tele_lane := stalker.get("tele_lane", null) as MeshInstance3D
	var tele_lane_mat := stalker.get("tele_lane_mat", null) as StandardMaterial3D
	var tele_ring := stalker.get("tele_ring", null) as MeshInstance3D
	var tele_ring_mat := stalker.get("tele_ring_mat", null) as StandardMaterial3D
	if is_instance_valid(tele_lane) and is_instance_valid(tele_ring):
		if kind in ["deep_one", "voormis"]:
			tele_lane.visible = winding_up
			tele_ring.visible = winding_up
			if winding_up:
				var charge_p := clampf(1.0 - GameState.shoggoth_windup / 0.65, 0.18, 1.0)
				var span := 2.0 + charge_p * 3.4
				tele_lane.position = Vector3(x + dir_f * (0.65 + span * 0.5), 0.11, 0.0)
				var w_sc := (1.05 + 0.25 * absf(sin(t * 20.0))) if kind == "deep_one" else (0.80 + charge_p * 0.25)
				tele_lane.scale = Vector3(span / 4.2, w_sc, 1.0)
				tele_lane_mat.albedo_color.a = 0.34 + charge_p * 0.38
				var r_sc := 0.55 + fposmod(t * 3.2, 1.0) * 1.15
				tele_ring.position = Vector3(x, 0.09, 0.0)
				tele_ring.scale = Vector3(r_sc, 1.0, r_sc)
				tele_ring_mat.albedo_color.a = clampf((1.8 - r_sc) * 0.34, 0.08, 0.48)
		elif kind == "dunwich_horror":
			# Barrel-wide hoofprint tremor lane + expanding ground shockwave ring (always visible on pasture floor even when Horror is unseen!)
			tele_lane.visible = winding_up
			tele_ring.visible = winding_up
			if winding_up:
				var sh_p := clampf(1.0 - game.dunwich.shock_telegraph / 0.85, 0.15, 1.0)
				var h_span := 2.4 + sh_p * 4.6
				tele_lane.position = Vector3(ax + dir_f * (h_span * 0.45), 0.10, 0.0)
				tele_lane.scale = Vector3(h_span / 4.2, 1.20, 1.0)
				tele_lane_mat.albedo_color.a = 0.24 + sh_p * 0.26
				var wave_r := 0.75 + sh_p * 3.6
				tele_ring.position = Vector3(ax, 0.08, 0.0)
				tele_ring.scale = Vector3(wave_r, 1.0, wave_r * 0.65)
				tele_ring_mat.albedo_color.a = clampf((1.0 - sh_p * 0.55) * 0.42, 0.10, 0.46)
		elif kind == "black_stone_entity":
			tele_lane.visible = false
			var show_psychic := (winding_up or float(stalker["rise"]) > 0.22) and not stunned and GameState.stregoicavar_midnight_timer > 0.0
			tele_ring.visible = show_psychic
			if show_psychic:
				var rate_b := 2.6 if winding_up else 1.25
				var cyc := fposmod(t * rate_b, 1.0)
				var p_rad := 0.75 + cyc * (3.2 if winding_up else 2.0)
				tele_ring.position = Vector3(x, maxf(0.55, y + 1.45), -0.45)
				tele_ring.scale = Vector3(p_rad, p_rad, p_rad)
				tele_ring_mat.albedo_color.a = clampf((1.0 - cyc) * (0.48 if winding_up else 0.30), 0.06, 0.48)

	var breath := sin(t * 1.5)
	var mesh := stalker["mesh"] as Node3D
	var base: float = float(STALKER_SCALE[kind])
	var under_plat := false
	if kind in ["deep_one", "voormis"]:
		for plat in GameState.platforms:
			var px0 := float(plat.get("x0", 0.0))
			var px1 := float(plat.get("x1", 0.0))
			var py := float(plat.get("y", 0.0))
			if py >= 1.5 and py <= 2.75 and x >= px0 - 0.55 and x <= px1 + 0.55:
				under_plat = true
				break
	match kind:
		"deep_one":
			var crouch_y := -0.26 if winding_up else (0.28 if lunging else (-0.14 if under_plat else 0.0))
			mesh.position.y = lerpf(mesh.position.y, crouch_y, clampf(dt * 12.0, 0.0, 1.0) if not snap else 1.0)
			mesh.scale = Vector3(base * (1.10 if winding_up else 1.0), base * ((0.82 if winding_up else 1.0) + breath * 0.012), base)
			# Coils low into amphibian frog-crouch before leaping; throws arms across eyes when flashbulb stuns
			var target_pitch := -0.38 if winding_up else (0.24 if lunging else ((-0.16 if under_plat else -0.16 * stalk) + (0.30 if stunned else 0.0)))
			mesh.rotation.z = lerpf(mesh.rotation.z, target_pitch, k * 1.8)
			var swing := sin(gait * 2.2) * 0.42 * walk
			_sj_rot("Rig_LegNear", Vector3(0.0, 0.0, -0.55 if winding_up else swing), k * 2.0)
			_sj_rot("Rig_LegFar", Vector3(0.0, 0.0, -0.45 if winding_up else -swing), k * 2.0)
			var reach := -0.62 if winding_up else (1.15 if lunging else 0.55 * stalk)
			var cover := 1.7 if stunned else 0.0
			_sj_rot("Rig_ArmNear", Vector3(-0.10 * stalk, 0.0, reach + cover - swing * 0.5 + sin(t * 1.1) * 0.05), k * 1.6)
			_sj_rot("Rig_ArmFar", Vector3(0.10 * stalk, 0.0, reach * 0.8 + cover + swing * 0.5 + sin(t * 1.1 + 1.0) * 0.05), k * 1.6)
			_sj_rot("Rig_Head", Vector3(sin(t * 0.7) * 0.10 * (1.0 - stalk), sin(t * 0.5) * 0.22 * (1.0 - stalk), (0.24 if winding_up else 0.10 * stalk) - (0.35 if stunned else 0.0)), k)
			_sj_rot("Rig_Jaw", Vector3(0.0, 0.0, -(0.05 + 0.04 * sin(t * 3.1) + (0.48 if winding_up else 0.30 * stalk))), k * 1.8)
		"voormis":
			var vcrouch_y := -0.22 if winding_up else (0.18 if lunging else (-0.22 if under_plat else 0.0))
			mesh.position.y = lerpf(mesh.position.y, vcrouch_y, clampf(dt * 12.0, 0.0, 1.0) if not snap else 1.0)
			mesh.scale = Vector3(base, base * ((0.85 if winding_up else 1.0) + breath * 0.014), base)
			var vpitch := -0.28 if winding_up else (0.20 if lunging else ((-0.16 if under_plat else -0.12 * stalk) + (0.22 if stunned else 0.0)))
			mesh.rotation.z = lerpf(mesh.rotation.z, vpitch, k * 1.8)
			var vswing := sin(gait * 2.0) * 0.34 * walk
			_sj_rot("Rig_LegNear", Vector3(0.0, 0.0, vswing), k * 2.0)
			_sj_rot("Rig_LegFar", Vector3(0.0, 0.0, -vswing), k * 2.0)
			# Cocks bone-spear far back on windup, thrusts level on lunge
			var spear_ang := -1.38 if winding_up else (0.42 if lunging else (-0.95 * stalk + sin(t * 0.8) * 0.02))
			_sj_rot("Rig_ArmNear", Vector3(0.0, 0.0, spear_ang), k * 1.8)
			_sj_rot("Rig_ArmFar", Vector3(0.0, 0.0, 0.35 * stalk + vswing * 0.6 + sin(t * 0.9) * 0.05), k)
			_sj_rot("Rig_Head", Vector3(0.0, sin(t * 0.33) * 0.45 * (1.0 - stalk), 0.12 * stalk + sin(t * 1.5) * 0.02), k)
			_sj_rot("Rig_Jaw", Vector3(0.0, 0.0, -(0.03 + (0.44 if winding_up else 0.26 * stalk) + 0.03 * sin(t * 2.6))), k * 1.5)
		"dunwich_horror":
			var rear_swell := 0.08 if winding_up else 0.0
			mesh.scale = Vector3(base * (1.0 + breath * 0.02 + rear_swell), base * (1.0 - breath * 0.015 + rear_swell * 1.2), base * (1.0 + sin(t * 1.5 + 1.2) * 0.02))
			_sj_rot("Rig_Upper", Vector3(sin(t * 0.6) * 0.05, 0.0, 0.26 if winding_up else (sin(t * 0.45) * 0.06 - 0.06 * stalk)), k * 1.6)
			_sj_rot("Rig_Face", Vector3(sin(t * 0.8) * 0.08, sin(t * 0.37) * 0.30 * (1.0 - stalk), -0.16 * stalk), k)
			for i in range(6):
				var ph := float(i) * 1.7
				var slam_lift := 0.52 if winding_up else (-0.22 * stalk)
				_sj_rot("Rig_Limb_%d" % i, Vector3(sin(t * 0.9 + ph) * 0.16, sin(t * 0.7 + ph * 1.3) * 0.22, sin(t * 1.1 + ph) * 0.20 + slam_lift), k * 1.6)
		"black_stone_entity":
			var rise_now: float = float(stalker["rise"])
			var eclipse_squash := 0.76 if stunned else 1.0
			mesh.scale = Vector3(base * (1.12 if stunned else 1.0), base * eclipse_squash, base)
			# Throat swells faster when psychic pulse threatens Dyer; shudders during Midsummer Eclipse
			var pulse := 0.5 + 0.5 * sin(t * (4.8 if winding_up else (1.6 + rise_now * 2.2)))
			var throat := _sj("Rig_Throat")
			if throat:
				throat.scale = Vector3.ONE * (0.92 + pulse * (0.24 if winding_up else (0.14 + rise_now * 0.10)))
			_sj_rot("Rig_Jaw", Vector3(0.0, 0.0, -(0.04 + rise_now * 0.30 + pulse * (0.16 if winding_up else 0.05) + stalk * 0.10)), k)
			_sj_rot("Rig_Head", Vector3(0.0, sin(t * (14.0 if stunned else 0.3)) * (0.22 if stunned else 0.16) + 0.30 * stalk, sin(t * 0.8) * 0.03 + 0.10 * rise_now), k)
			_sj_rot("Rig_ArmNear", Vector3(0.0, 0.0, sin(t * 0.7) * 0.04 + (0.34 if winding_up else 0.10 * stalk)), k)
			_sj_rot("Rig_ArmFar", Vector3(0.0, 0.0, sin(t * 0.7 + 2.0) * 0.04 + (0.28 if winding_up else 0.0)), k)
