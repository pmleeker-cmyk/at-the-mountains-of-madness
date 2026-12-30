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
var window_views: Array[Dictionary] = [] # {"mat": StandardMaterial3D, "base": float}: the night outside each window
var branches: Array[Dictionary] = [] # {"node": MeshInstance3D, "seed": float}: oak boughs that sway in the wind
var mist_materials: Array[StandardMaterial3D] = []
var rain_shadow_materials: Array[StandardMaterial3D] = [] # moving rain shadow cast onto the Study floor
var spot_lamp_lights: Array[Dictionary] = [] # {"light": Light3D, "base": float, "seed": float, "flicker": float}
var shimmer_nodes: Array[Dictionary] = [] # {"node": MeshInstance3D, "base_y": float, "seed": float}

## Far-off lightning: how long between flashes, how long one lasts, and how much brighter the
## night outside gets at its peak. It is silent and never lights the room itself.
const LIGHTNING_GAP_MIN := 11.0
const LIGHTNING_GAP_MAX := 26.0
const LIGHTNING_SEC := 0.55
const LIGHTNING_GAIN := 0.55

var _t: float = 0.0
var _record_speed: float = 0.0
## Counts whole pendulum swings, so tests and the audio can follow the clock.
var pendulum_swings: int = 0
var _last_swing_sign: float = 1.0
## Counts flashes of distant lightning, so tests can follow the storm.
var lightning_flashes: int = 0
## 0 when the sky is dark, up to 1 at the height of a flash.
var lightning_level: float = 0.0
var _flash_age: float = -1.0
var _next_flash: float = 7.0
var _storm := RandomNumberGenerator.new()


func _init() -> void:
	_storm.seed = 1931


## Registers the night view behind one window so lightning can brighten it.
func add_window_view(mat: StandardMaterial3D, base: float) -> void:
	for wv in window_views:
		if wv["mat"] == mat:
			return
	window_views.append({"mat": mat, "base": base})


## Brightness of a flash `age` seconds after it starts: a first flicker, then a brighter second.
static func lightning_shape(age: float) -> float:
	if age < 0.0 or age >= LIGHTNING_SEC:
		return 0.0
	var first := maxf(0.0, 1.0 - absf(age - 0.06) / 0.06) * 0.6
	var second := maxf(0.0, 1.0 - absf(age - 0.24) / 0.10)
	var tail := maxf(0.0, 1.0 - (age - 0.30) / 0.25) * 0.25 if age > 0.30 else 0.0
	return clampf(maxf(maxf(first, second), tail), 0.0, 1.0)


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
	for sl in spot_lamp_lights:
		var slight := sl["light"] as Light3D
		if is_instance_valid(slight):
			var sd := float(sl.get("seed", 1.0))
			var amp := float(sl.get("flicker", 0.045))
			# Subtle 1931 incandescent filament waver (never harsh or strobing)
			var w := sin(_t * 3.1 + sd) * 0.50 + sin(_t * 8.7 + sd * 2.3) * 0.32 + sin(_t * 15.4 + sd * 0.7) * 0.18
			slight.light_energy = float(sl["base"]) * (1.0 + w * amp)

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

	for sh in shimmer_nodes:
		var sn := sh["node"] as MeshInstance3D
		if not is_instance_valid(sn):
			continue
		var ss := float(sh["seed"])
		var by := float(sh["base_y"])
		sn.position.y = by + sin(_t * 2.6 + ss) * 0.035
		sn.scale.x = 1.0 + 0.05 * sin(_t * 3.8 + ss * 1.4)
		sn.scale.y = 0.96 + 0.08 * sin(_t * 2.9 + ss * 0.9)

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
	for rsm in rain_shadow_materials:
		rsm.uv1_offset.y = fposmod(rsm.uv1_offset.y - delta * 0.20, 1.0)
		rsm.uv1_offset.x = fposmod(rsm.uv1_offset.x + delta * 0.015, 1.0)

	# Outside the glass: the oak sways (a slow lean with a quicker tremor in the gusts) and mist drifts
	var gust := 0.5 + 0.5 * sin(_t * 0.31)
	for br in branches:
		var bn := br["node"] as MeshInstance3D
		if is_instance_valid(bn):
			var bs: float = br["seed"]
			bn.rotation.z = 0.010 * sin(_t * 0.85 + bs) + 0.006 * gust * sin(_t * 2.6 + bs * 1.9)
	for mm in mist_materials:
		mm.uv1_offset.x = fposmod(mm.uv1_offset.x + delta * 0.011, 1.0)

	# Distant lightning behind the cloud: only the view outside brightens, briefly
	if _flash_age >= 0.0:
		_flash_age += delta
		if _flash_age >= LIGHTNING_SEC:
			_flash_age = -1.0
	elif _t >= _next_flash:
		_flash_age = 0.0
		lightning_flashes += 1
		_next_flash = _t + _storm.randf_range(LIGHTNING_GAP_MIN, LIGHTNING_GAP_MAX)
	lightning_level = lightning_shape(_flash_age)
	for wv in window_views:
		(wv["mat"] as StandardMaterial3D).emission_energy_multiplier = float(wv["base"]) * (1.0 + LIGHTNING_GAIN * lightning_level)

	var target_speed := 8.2 if GameState.campus_gramophone_on else 0.0
	_record_speed = lerpf(_record_speed, target_speed, clampf(delta * 1.6, 0.0, 1.0))
	for r in records:
		if is_instance_valid(r):
			r.rotation.y -= _record_speed * delta
