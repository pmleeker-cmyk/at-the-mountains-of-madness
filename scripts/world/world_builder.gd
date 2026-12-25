extends Node3D
class_name WorldBuilder3D

const MODEL_PATHS := {
	"camp": "res://assets/models/env_camp.glb",
	"glacier": "res://assets/models/env_glacier.glb",
	"ruins": "res://assets/models/env_ruins.glb",
	"ruins_b": "res://assets/models/env_ruins_b.glb",
	"gate": "res://assets/models/env_gate.glb",
	"sea": "res://assets/models/env_sea.glb",
	"alcove": "res://assets/models/prop_alcove.glb",
}

var _loaded_scenes: Dictionary = {}
var _zone_root: Node3D
var _prop_root: Node3D
var _world_env: WorldEnvironment
var _sun_light: DirectionalLight3D
var _snow_particles: GPUParticles3D

var _prop_nodes: Dictionary = {}
var _ice_wall_nodes: Array[Node3D] = []
var _secret_wall_nodes: Array[Node3D] = []
var _beacon_lights: Array[OmniLight3D] = []
var _beacon_orbs: Array[MeshInstance3D] = []
var _gate_light: OmniLight3D


func _ready() -> void:
	for k in MODEL_PATHS.keys():
		if ResourceLoader.exists(MODEL_PATHS[k]):
			_loaded_scenes[k] = load(MODEL_PATHS[k])

	_zone_root = Node3D.new()
	_zone_root.name = "Zones3D"
	add_child(_zone_root)

	_prop_root = Node3D.new()
	_prop_root.name = "Props3D"
	add_child(_prop_root)

	_setup_environment()
	_setup_snow()


func _setup_environment() -> void:
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.025, 0.036, 0.048)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.24, 0.30)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.10, 0.13)
	env.fog_density = 0.022
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.22
	_world_env.environment = env
	add_child(_world_env)

	_sun_light = DirectionalLight3D.new()
	_sun_light.light_color = Color(0.68, 0.78, 0.90)
	_sun_light.light_energy = 0.52
	_sun_light.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	_sun_light.shadow_enabled = true
	add_child(_sun_light)


func _setup_snow() -> void:
	_snow_particles = GPUParticles3D.new()
	_snow_particles.amount = 220
	_snow_particles.lifetime = 3.5
	_snow_particles.visibility_aabb = AABB(Vector3(-30, -2, -12), Vector3(60, 18, 24))

	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(16.0, 0.5, 5.0)
	mat.direction = Vector3(-0.7, -1.0, 0.0)
	mat.spread = 14.0
	mat.initial_velocity_min = 3.0
	mat.initial_velocity_max = 5.5
	mat.gravity = Vector3(-1.2, -1.5, 0.0)
	mat.scale_min = 0.03
	mat.scale_max = 0.065
	_snow_particles.process_material = mat

	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.08, 0.08)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.86, 0.92, 0.96, 0.72)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = smat
	_snow_particles.draw_pass_1 = mesh
	_snow_particles.position = Vector3(6.0, 9.5, 1.5)
	add_child(_snow_particles)


func rebuild_world() -> void:
	for c in _zone_root.get_children():
		c.queue_free()
	for c in _prop_root.get_children():
		c.queue_free()
	_prop_nodes.clear()
	_ice_wall_nodes.clear()
	_secret_wall_nodes.clear()
	_beacon_lights.clear()
	_beacon_orbs.clear()
	_gate_light = null

	# Continuous walkable ground plane (snow/basalt/wet pier)
	var floor_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(GameState.world_len + 24.0, 0.6, 14.0)
	var fmat := StandardMaterial3D.new()
	if GameState.chapter == 2:
		fmat.albedo_color = Color(0.07, 0.14, 0.16)
		fmat.roughness = 0.28
	else:
		fmat.albedo_color = Color(0.46, 0.52, 0.58)
		fmat.roughness = 0.82
	box.material = fmat
	floor_mesh.mesh = box
	floor_mesh.position = Vector3(GameState.world_len * 0.5, -0.32, 0.0)
	_zone_root.add_child(floor_mesh)

	# Instantiate real 3D Blender .glb architecture for every seeded zone
	for z in GameState.zones:
		var ztype: String = z["type"]
		var cx: float = float(z["x0"]) + GameState.ZONE_LEN * 0.5
		var key := "glacier"
		if ztype == "sea":
			key = "sea"
		elif ztype == "gate":
			key = "gate"
		elif ztype == "camp":
			key = "camp"
		elif bool(z["indoor"]):
			key = "ruins" if int(z["index"]) % 2 == 0 else "ruins_b"

		if _loaded_scenes.has(key):
			var inst: Node3D = _loaded_scenes[key].instantiate()
			inst.position = Vector3(cx, 0.0, -2.2)
			# Gently scale X so adjacent bays overlap cleanly with zero seam gaps
			inst.scale = Vector3(0.76, 0.90, 0.85)
			if ztype not in ["camp", "gate"] and int(z["index"]) % 2 == 1:
				inst.scale.x *= -1.0
			_zone_root.add_child(inst)

		# Subtle zone atmospheric fill light matching hall archetype or anomaly
		if ztype == "anomaly":
			var al := OmniLight3D.new()
			al.light_color = Color(0.24, 0.68, 0.82)
			al.light_energy = 1.4
			al.omni_range = 10.5
			al.position = Vector3(cx, 3.6, -0.6)
			_zone_root.add_child(al)
		elif z["archetype"] is Dictionary and not (z["archetype"] as Dictionary).is_empty():
			var arch: Dictionary = z["archetype"]
			var zl := OmniLight3D.new()
			zl.light_color = arch["tint"].lightened(0.45)
			zl.light_energy = 0.85
			zl.omni_range = 9.0
			zl.position = Vector3(cx, 4.0, -1.2)
			_zone_root.add_child(zl)
		elif ztype == "sea":
			var sl := OmniLight3D.new()
			sl.light_color = Color(0.22, 0.72, 0.76)
			sl.light_energy = 1.15
			sl.omni_range = 13.0
			sl.position = Vector3(cx, 1.4, -3.5)
			_zone_root.add_child(sl)

	# Shadowed basalt hiding alcoves (real prop_alcove.glb)
	for a in GameState.alcoves:
		if _loaded_scenes.has("alcove"):
			var alc: Node3D = _loaded_scenes["alcove"].instantiate()
			alc.position = Vector3(float(a["x"]), 0.0, -1.65)
			alc.scale = Vector3(1.05, 1.05, 1.05)
			_prop_root.add_child(alc)

	# Interactable 3D props
	for h in GameState.hotspots:
		var node := _build_hotspot_prop(h)
		if node:
			_prop_root.add_child(node)
			_prop_nodes[h["id"]] = node

	# Destructible Glacial Ice Walls
	for iw in GameState.ice_walls:
		var wall := _build_ice_wall(float(iw["x"]))
		_prop_root.add_child(wall)
		_ice_wall_nodes.append(wall)

	# Cracked Basalt Secret Caches
	for sw in GameState.secret_walls:
		var snode := _build_secret_wall(float(sw["x"]))
		_prop_root.add_child(snode)
		_secret_wall_nodes.append(snode)

	refresh_prop_visuals()


func _make_box(size: Vector3, color: Color, roughness: float = 0.7, metallic: float = 0.0, emission: Color = Color.BLACK, em_energy: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if em_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = em_energy
	bm.material = mat
	mi.mesh = bm
	return mi


func _make_cyl(radius: float, height: float, color: Color, roughness: float = 0.6, metallic: float = 0.0, emission: Color = Color.BLACK, em_energy: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if em_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = em_energy
	cm.material = mat
	mi.mesh = cm
	return mi


func _build_hotspot_prop(h: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(float(h["x"]), 0.0, -0.55)
	var kind: String = h.get("kind", "")

	match kind:
		"stove":
			var stove := _make_cyl(0.32, 0.72, Color(0.18, 0.16, 0.15), 0.55, 0.75)
			stove.position = Vector3(0.0, 0.36, 0.0)
			root.add_child(stove)
			var ember := _make_cyl(0.24, 0.18, Color(1.0, 0.58, 0.18), 0.3, 0.0, Color(1.0, 0.56, 0.18), 3.2)
			ember.position = Vector3(0.0, 0.45, 0.08)
			root.add_child(ember)
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.68, 0.32)
			light.light_energy = 2.8
			light.omni_range = 8.5
			light.position = Vector3(0.0, 1.0, 0.4)
			root.add_child(light)
		"crate":
			var crate := _make_box(Vector3(0.95, 0.68, 0.72), Color(0.32, 0.22, 0.14), 0.85)
			crate.position = Vector3(0.0, 0.34, 0.0)
			root.add_child(crate)
			var flare_top := _make_cyl(0.06, 0.42, Color(0.82, 0.20, 0.16), 0.45, 0.0, Color(0.92, 0.26, 0.20), 1.4)
			flare_top.rotation_degrees.z = 90.0
			flare_top.position = Vector3(0.0, 0.74, 0.0)
			flare_top.name = "Glint"
			root.add_child(flare_top)
		"sled":
			var sled := _make_box(Vector3(1.6, 0.24, 0.85), Color(0.28, 0.20, 0.14), 0.85)
			sled.position = Vector3(0.0, 0.22, 0.0)
			sled.rotation_degrees.z = -11.0
			root.add_child(sled)
			var pick_handle := _make_cyl(0.04, 0.95, Color(0.40, 0.28, 0.18), 0.7)
			pick_handle.position = Vector3(0.2, 0.68, 0.1)
			pick_handle.rotation_degrees.z = -24.0
			pick_handle.name = "Pickaxe"
			root.add_child(pick_handle)
			var pick_head := _make_box(Vector3(0.55, 0.08, 0.06), Color(0.75, 0.84, 0.90), 0.25, 0.92, Color(0.65, 0.84, 0.95), 0.7)
			pick_head.position = Vector3(0.38, 1.08, 0.1)
			pick_head.name = "PickHead"
			root.add_child(pick_head)
		"specimen":
			var tarp := _make_box(Vector3(1.75, 0.55, 0.95), Color(0.34, 0.36, 0.32), 0.92)
			tarp.position = Vector3(0.0, 0.28, 0.0)
			root.add_child(tarp)
			var glow := OmniLight3D.new()
			glow.light_color = Color(0.55, 0.85, 0.88)
			glow.light_energy = 0.75
			glow.omni_range = 4.2
			glow.position = Vector3(0.0, 0.9, 0.3)
			glow.name = "Glint"
			root.add_child(glow)
		"flask":
			var f := _make_cyl(0.14, 0.44, Color(0.76, 0.56, 0.24), 0.32, 0.82, Color(0.96, 0.72, 0.30), 1.3)
			f.position = Vector3(0.0, 0.22, 0.2)
			root.add_child(f)
		"charge":
			var ch := _make_box(Vector3(0.46, 0.24, 0.24), Color(0.72, 0.22, 0.16), 0.6, 0.1, Color(0.95, 0.38, 0.26), 1.4)
			ch.position = Vector3(0.0, 0.12, 0.2)
			root.add_child(ch)
		"mural":
			var slab := _make_box(Vector3(2.2, 2.8, 0.24), Color(0.16, 0.19, 0.22), 0.72)
			slab.position = Vector3(0.0, 1.8, -1.25)
			root.add_child(slab)
			var relief := _make_box(Vector3(1.6, 2.0, 0.10), Color(0.30, 0.44, 0.50), 0.5, 0.1, Color(0.44, 0.78, 0.86), 0.4)
			relief.position = Vector3(0.0, 1.85, -1.10)
			relief.name = "Relief"
			root.add_child(relief)
			var ml := OmniLight3D.new()
			ml.light_color = Color(0.58, 0.86, 0.94)
			ml.light_energy = 0.65
			ml.omni_range = 4.8
			ml.position = Vector3(0.0, 2.0, -0.4)
			ml.name = "MuralLight"
			root.add_child(ml)
		"gate":
			_gate_light = OmniLight3D.new()
			_gate_light.light_color = Color(0.92, 0.24, 0.18)
			_gate_light.light_energy = 1.6
			_gate_light.omni_range = 9.0
			_gate_light.position = Vector3(0.0, 2.6, 0.4)
			root.add_child(_gate_light)
		"beacon":
			var pillar := _make_cyl(0.42, 2.8, Color(0.14, 0.18, 0.21), 0.65, 0.25)
			pillar.position = Vector3(0.0, 1.4, -0.35)
			root.add_child(pillar)
			var orb := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.34
			sm.height = 0.68
			var omat := StandardMaterial3D.new()
			omat.albedo_color = Color(0.28, 0.62, 0.66)
			omat.emission_enabled = true
			omat.emission = Color(0.42, 0.94, 0.95)
			omat.emission_energy_multiplier = 0.4
			sm.material = omat
			orb.mesh = sm
			orb.position = Vector3(0.0, 3.0, -0.35)
			root.add_child(orb)
			_beacon_orbs.append(orb)

			var bl := OmniLight3D.new()
			bl.light_color = Color(0.45, 0.95, 0.96)
			bl.light_energy = 0.45
			bl.omni_range = 14.0
			bl.position = Vector3(0.0, 3.1, 0.2)
			root.add_child(bl)
			_beacon_lights.append(bl)
	return root


func _build_ice_wall(wx: float) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(wx, 0.0, 0.0)
	var block := _make_box(Vector3(1.15, 3.4, 2.4), Color(0.56, 0.80, 0.90), 0.16, 0.05, Color(0.32, 0.60, 0.72), 0.25)
	block.position = Vector3(0.0, 1.7, 0.0)
	root.add_child(block)
	return root


func _build_secret_wall(wx: float) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(wx, 0.0, -1.45)
	var slab := _make_box(Vector3(1.9, 2.8, 0.55), Color(0.22, 0.20, 0.18), 0.85, 0.05, Color(0.95, 0.62, 0.24), 0.35)
	slab.position = Vector3(0.0, 1.4, 0.0)
	root.add_child(slab)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.96, 0.66, 0.28)
	gl.light_energy = 0.75
	gl.omni_range = 4.2
	gl.position = Vector3(0.0, 1.5, 0.55)
	root.add_child(gl)
	return root


func refresh_prop_visuals() -> void:
	for h in GameState.hotspots:
		var hid: String = h["id"]
		if not _prop_nodes.has(hid):
			continue
		var node: Node3D = _prop_nodes[hid]
		var kind: String = h.get("kind", "")
		if kind in ["flask", "charge"]:
			node.visible = not GameState.crates_looted.has(hid)
		elif kind == "crate":
			var glint := node.get_node_or_null("Glint")
			if glint:
				glint.visible = not GameState.crates_looted.has(hid)
		elif kind == "sled":
			var p1 := node.get_node_or_null("Pickaxe")
			var p2 := node.get_node_or_null("PickHead")
			if p1:
				p1.visible = not GameState.has_pickaxe
			if p2:
				p2.visible = not GameState.has_pickaxe
		elif kind == "specimen":
			var sg := node.get_node_or_null("Glint")
			if sg:
				sg.visible = not GameState.has_specimen_notes
		elif kind == "mural":
			var ml := node.get_node_or_null("MuralLight") as OmniLight3D
			if ml:
				var decoded := GameState.murals_decoded.has(hid)
				ml.light_energy = 2.0 if decoded else 0.55

	# Sync ice walls & secret walls visibility
	for i in range(_ice_wall_nodes.size()):
		if is_instance_valid(_ice_wall_nodes[i]):
			_ice_wall_nodes[i].visible = i < GameState.ice_walls.size()
	for i in range(_secret_wall_nodes.size()):
		if is_instance_valid(_secret_wall_nodes[i]):
			var show_sw := i < GameState.secret_walls.size() and bool(GameState.secret_walls[i]["cracked"])
			_secret_wall_nodes[i].visible = show_sw

	# Sync Chapter II Elder Beacons volumetric cyan illumination
	for i in range(_beacon_lights.size()):
		if i < GameState.beacons.size() and is_instance_valid(_beacon_lights[i]):
			var lit: bool = GameState.beacons[i]["lit"]
			_beacon_lights[i].light_energy = 5.2 if lit else 0.45
			if i < _beacon_orbs.size() and is_instance_valid(_beacon_orbs[i]):
				var sm := _beacon_orbs[i].mesh as SphereMesh
				if sm and sm.material is StandardMaterial3D:
					(sm.material as StandardMaterial3D).emission_energy_multiplier = 4.2 if lit else 0.4


func update_atmosphere(delta: float, cur_zone: Dictionary) -> void:
	var in_ruins: bool = bool(cur_zone.get("indoor", false))
	var is_sea: bool = String(cur_zone.get("type", "")) == "sea"

	if _snow_particles:
		_snow_particles.position.x = GameState.player_x
		var qm := _snow_particles.draw_pass_1 as QuadMesh
		if qm and qm.material is StandardMaterial3D:
			var sm := qm.material as StandardMaterial3D
			sm.albedo_color = Color(0.52, 0.92, 0.94, 0.48) if is_sea else Color(0.86, 0.92, 0.96, 0.72)

	if _world_env and _world_env.environment:
		var env := _world_env.environment
		var target_bg := Color(0.015, 0.045, 0.055) if is_sea else (Color(0.01, 0.014, 0.018) if in_ruins else Color(0.04, 0.06, 0.08))
		var target_amb := 0.24 if is_sea else (0.11 if in_ruins else 0.48)
		var target_fog := 0.024 if is_sea else (0.032 if in_ruins else 0.016)
		var t := clampf(delta * 3.0, 0.0, 1.0)
		env.background_color = env.background_color.lerp(target_bg, t)
		env.fog_light_color = env.fog_light_color.lerp(target_bg.lightened(0.08), t)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, target_amb, t)
		env.fog_density = lerpf(env.fog_density, target_fog, t)

	if _sun_light:
		var target_sun := 0.14 if is_sea else (0.06 if in_ruins else 0.56)
		_sun_light.light_energy = lerpf(_sun_light.light_energy, target_sun, clampf(delta * 3.0, 0.0, 1.0))

	if _gate_light and is_instance_valid(_gate_light):
		if GameState.escape_mode == "open":
			var prog := 1.0 if GameState.gate_opened else clampf(1.0 - GameState.gate_open_timer / 11.0, 0.0, 1.0)
			_gate_light.light_color = Color(0.92, 0.24, 0.18).lerp(Color(0.45, 0.96, 0.98), prog)
			_gate_light.light_energy = 1.8 + prog * 4.2
		else:
			_gate_light.light_energy = 1.4 + sin(Time.get_ticks_msec() * 0.004) * 0.35
