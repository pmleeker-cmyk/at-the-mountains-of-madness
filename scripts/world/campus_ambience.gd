extends Node3D
class_name CampusAmbience
## The living details of a campus room: firelight that flickers, flames that
## lick, a pendulum that swings, rain running down the glass, a turning record.
## CampusRooms fills the lists below while it builds the room.

var fire_lights: Array[Dictionary] = [] # {"light": OmniLight3D, "base": float, "seed": float}
var lamp_lights: Array[Dictionary] = [] # steadier lamps that only breathe a little
var flames: Array[Dictionary] = [] # {"node": MeshInstance3D, "scale": Vector3, "seed": float}
var pendulums: Array[Node3D] = []
var rain_materials: Array[StandardMaterial3D] = []
var records: Array[Node3D] = []
var halos: Array[Dictionary] = [] # {"node": MeshInstance3D, "scale": Vector3, "seed": float, "fire": bool}

var _t: float = 0.0
var _record_speed: float = 0.0
## Counts whole pendulum swings, so tests and the audio can follow the clock.
var pendulum_swings: int = 0
var _last_swing_sign: float = 1.0


func _process(delta: float) -> void:
	advance(delta)


## Moves everything on by `delta` seconds (also called directly by the headless tests).
func advance(delta: float) -> void:
	_t += delta

	# Firelight: two slow swells and a fast crackle, never fully dark
	for f in fire_lights:
		var light := f["light"] as OmniLight3D
		if not is_instance_valid(light):
			continue
		var s: float = f["seed"]
		var k := 0.80 + 0.13 * sin(_t * 7.3 + s) + 0.09 * sin(_t * 12.9 + s * 2.1) + 0.06 * sin(_t * 23.0 + s * 0.7)
		light.light_energy = float(f["base"]) * k
	for l in lamp_lights:
		var lamp := l["light"] as OmniLight3D
		if is_instance_valid(lamp):
			lamp.light_energy = float(l["base"]) * (0.985 + 0.015 * sin(_t * 1.7 + float(l["seed"])))

	for fl in flames:
		var node := fl["node"] as MeshInstance3D
		if not is_instance_valid(node):
			continue
		var s2: float = fl["seed"]
		var base: Vector3 = fl["scale"]
		node.scale = Vector3(
			base.x * (0.90 + 0.14 * sin(_t * 9.0 + s2)),
			base.y * (0.86 + 0.20 * sin(_t * 11.0 + s2 * 1.7) + 0.08 * sin(_t * 19.0 + s2)),
			1.0
		)
		node.rotation.z = 0.07 * sin(_t * 6.0 + s2 * 3.0)

	for h in halos:
		var hn := h["node"] as MeshInstance3D
		if not is_instance_valid(hn):
			continue
		var hs: float = h["seed"]
		var amt := (0.10 * sin(_t * 8.0 + hs) + 0.06 * sin(_t * 17.0 + hs)) if bool(h["fire"]) else 0.025 * sin(_t * 1.9 + hs)
		hn.scale = (h["scale"] as Vector3) * (1.0 + amt)

	# Shared glowing materials: embers breathe, candles gutter, the radio dial and crate seam pulse
	var ember := CampusMaterials.get_named("Ember")
	ember.emission_energy_multiplier = 1.7 + 0.5 * sin(_t * 2.3) + 0.25 * sin(_t * 9.1)
	var candle := CampusMaterials.get_named("CandleFlame")
	candle.emission_energy_multiplier = 2.2 + 0.35 * sin(_t * 10.0) + 0.2 * sin(_t * 23.0)
	var dial := CampusMaterials.get_named("DialGlow")
	dial.emission_energy_multiplier = 1.6 + 0.18 * sin(_t * 0.9) + 0.05 * sin(_t * 31.0)
	var seam := CampusMaterials.get_named("CrateSeam")
	seam.emission_energy_multiplier = 1.25 + 0.55 * sin(_t * 2.0 * PI * 0.38)

	# The longcase clock beats seconds: one swing each way per second
	var swing := sin(_t * PI)
	for p in pendulums:
		if is_instance_valid(p):
			p.rotation.z = swing * 0.085
	if signf(swing) != _last_swing_sign and swing != 0.0:
		_last_swing_sign = signf(swing)
		pendulum_swings += 1

	for rm in rain_materials:
		rm.uv1_offset.y = fposmod(rm.uv1_offset.y - delta * 0.16, 1.0)

	var target_speed := 8.2 if GameState.campus_gramophone_on else 0.0
	_record_speed = lerpf(_record_speed, target_speed, clampf(delta * 1.6, 0.0, 1.0))
	for r in records:
		if is_instance_valid(r):
			r.rotation.y -= _record_speed * delta
