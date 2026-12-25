extends Node3D
class_name Actors3D

var camera: Camera3D
var dyer_root: Node3D
var dyer_mesh: Node3D
var dyer_lamp: SpotLight3D
var dyer_halo: OmniLight3D

var danforth_root: Node3D
var danforth_mesh: Node3D
var danforth_lantern: OmniLight3D

var shoggoth_root: Node3D
var shoggoth_mesh: Node3D
var shoggoth_glow: OmniLight3D
var shoggoth_sonar_ring: MeshInstance3D

var rope_mesh: MeshInstance3D
var dynamic_root: Node3D

var penguin_nodes: Array[Dictionary] = []
var elder_node: Dictionary = {}
var flares: Array[Dictionary] = []
var charges: Array[Dictionary] = []
var tendrils: Array[Dictionary] = []
var icicles: Array[Dictionary] = []
var debris_chunks: Array[Dictionary] = []
var echo_rings: Array[Dictionary] = []

var _time: float = 0.0
var _walk_cycle: float = 0.0
var _danforth_walk_cycle: float = 0.0
var _prev_danforth_x: float = 3.6
var _cam_x: float = 6.2
var _cloth_normal_tex: ImageTexture
var _slime_normal_tex: ImageTexture
var _dyer_joints: Dictionary = {}
var _danforth_joints: Dictionary = {}


func _ready() -> void:
	_build_actor_normals()

	dynamic_root = Node3D.new()
	dynamic_root.name = "DynamicEntities"
	add_child(dynamic_root)

	camera = Camera3D.new()
	camera.fov = 38.0
	camera.position = Vector3(6.2, 2.55, 11.4)
	camera.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	camera.current = true
	add_child(camera)

	_build_dyer()
	_build_danforth()
	_build_shoggoth()
	_build_rope()

	GameState.echo_emitted.connect(spawn_echo_ring)


func _collect_joints(node: Node, out: Dictionary) -> void:
	if node is Node3D and node.name.begins_with("Rig_"):
		out[node.name] = node
	for child in node.get_children():
		_collect_joints(child, out)


func _build_actor_normals() -> void:
	var cn := FastNoiseLite.new()
	cn.seed = 4041
	cn.noise_type = FastNoiseLite.TYPE_PERLIN
	cn.fractal_octaves = 3
	cn.frequency = 0.055
	var cimg := cn.get_seamless_image(128, 128)
	cimg.bump_map_to_normal_map(2.4)
	_cloth_normal_tex = ImageTexture.create_from_image(cimg)

	var sn := FastNoiseLite.new()
	sn.seed = 9091
	sn.noise_type = FastNoiseLite.TYPE_CELLULAR
	sn.frequency = 0.045
	var simg := sn.get_seamless_image(128, 128)
	simg.bump_map_to_normal_map(3.2)
	_slime_normal_tex = ImageTexture.create_from_image(simg)


func _apply_actor_grit(node: Node, normal_tex: Texture2D, uv_scale: float, min_roughness: float, spec: float = 0.14) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var src_mat := mi.get_active_material(s)
				var mat: StandardMaterial3D
				if src_mat is StandardMaterial3D:
					mat = (src_mat as StandardMaterial3D).duplicate()
				else:
					mat = StandardMaterial3D.new()
				mat.normal_enabled = true
				mat.normal_texture = normal_tex
				mat.normal_scale = 0.55
				mat.uv1_triplanar = true
				mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
				if not mat.emission_enabled and mat.metallic < 0.45:
					mat.roughness = maxf(mat.roughness, min_roughness)
					mat.metallic_specular = spec
				mi.set_surface_override_material(s, mat)
	for child in node.get_children():
		_apply_actor_grit(child, normal_tex, uv_scale, min_roughness, spec)


func _load_glb(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var sc: PackedScene = load(path)
		if sc:
			return sc.instantiate()
	var fallback := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.75
	fallback.mesh = cap
	fallback.position.y = 0.9
	return fallback


func _build_dyer() -> void:
	dyer_root = Node3D.new()
	dyer_root.name = "ProfDyer"
	add_child(dyer_root)

	dyer_mesh = _load_glb("res://assets/models/char_dyer.glb")
	_apply_actor_grit(dyer_mesh, _cloth_normal_tex, 2.0, 0.88, 0.14)
	_dyer_joints.clear()
	_collect_joints(dyer_mesh, _dyer_joints)
	dyer_root.add_child(dyer_mesh)

	# Tight, piercing 1931 carbide headlamp beam for brutal chiaroscuro contrast
	dyer_lamp = SpotLight3D.new()
	dyer_lamp.light_color = Color(0.95, 0.97, 1.0)
	dyer_lamp.light_energy = 13.5
	dyer_lamp.spot_range = 19.5
	dyer_lamp.spot_angle = 28.0
	dyer_lamp.spot_attenuation = 1.25
	dyer_lamp.shadow_enabled = true
	dyer_lamp.position = Vector3(0.25, 1.56, 0.15)
	dyer_lamp.rotation_degrees = Vector3(-6.0, -90.0, 0.0)
	dyer_root.add_child(dyer_lamp)

	# Subtle rim fill so Dyer's silhouette reads cleanly without washing out shadows
	dyer_halo = OmniLight3D.new()
	dyer_halo.light_color = Color(0.78, 0.88, 0.96)
	dyer_halo.light_energy = 1.15
	dyer_halo.omni_range = 4.0
	dyer_halo.position = Vector3(0.0, 1.45, 0.65)
	dyer_root.add_child(dyer_halo)


func _build_danforth() -> void:
	danforth_root = Node3D.new()
	danforth_root.name = "Danforth"
	add_child(danforth_root)

	danforth_mesh = _load_glb("res://assets/models/char_danforth.glb")
	danforth_mesh.scale = Vector3(0.96, 0.96, 0.96)
	_apply_actor_grit(danforth_mesh, _cloth_normal_tex, 2.0, 0.88, 0.14)
	_danforth_joints.clear()
	_collect_joints(danforth_mesh, _danforth_joints)
	danforth_root.add_child(danforth_mesh)

	danforth_lantern = OmniLight3D.new()
	danforth_lantern.light_color = Color(1.0, 0.64, 0.24)
	danforth_lantern.light_energy = 4.0
	danforth_lantern.omni_range = 8.0
	danforth_lantern.shadow_enabled = true
	danforth_lantern.position = Vector3(0.45, 0.95, 0.35)
	danforth_root.add_child(danforth_lantern)


func _build_shoggoth() -> void:
	shoggoth_root = Node3D.new()
	shoggoth_root.name = "Shoggoth"
	add_child(shoggoth_root)

	shoggoth_mesh = _load_glb("res://assets/models/creature_shoggoth.glb")
	shoggoth_mesh.scale = Vector3(1.12, 1.12, 1.12)
	_apply_actor_grit(shoggoth_mesh, _slime_normal_tex, 1.4, 0.26, 0.42)
	shoggoth_root.add_child(shoggoth_mesh)

	shoggoth_glow = OmniLight3D.new()
	shoggoth_glow.light_color = Color(0.96, 0.22, 0.14)
	shoggoth_glow.light_energy = 3.8
	shoggoth_glow.omni_range = 9.5
	shoggoth_glow.position = Vector3(0.0, 1.4, 0.75)
	shoggoth_root.add_child(shoggoth_glow)

	shoggoth_sonar_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.4
	torus.outer_radius = 1.56
	torus.rings = 8
	torus.ring_segments = 6
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.95, 0.36, 0.28, 0.85)
	smat.emission_enabled = true
	smat.emission = Color(0.95, 0.32, 0.24)
	smat.emission_energy_multiplier = 3.2
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	torus.material = smat
	shoggoth_sonar_ring.mesh = torus
	shoggoth_sonar_ring.rotation_degrees.x = 90.0
	shoggoth_sonar_ring.position = Vector3(0.0, 1.5, 0.4)
	shoggoth_sonar_ring.visible = false
	shoggoth_root.add_child(shoggoth_sonar_ring)


func _build_rope() -> void:
	rope_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 0.035, 0.035)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.68, 0.60, 0.45)
	rmat.roughness = 0.9
	bm.material = rmat
	rope_mesh.mesh = bm
	add_child(rope_mesh)


func rebuild_creatures() -> void:
	for c in dynamic_root.get_children():
		c.queue_free()
	penguin_nodes.clear()
	elder_node.clear()
	flares.clear()
	charges.clear()
	tendrils.clear()
	icicles.clear()
	debris_chunks.clear()
	echo_rings.clear()

	var rng := GameState.make_rng(GameState.seed_code + "-CR-%d" % GameState.chapter)

	if GameState.chapter == 1:
		var indoor_idx := 0
		for z in GameState.zones:
			if bool(z["indoor"]) and String(z["type"]) != "gate":
				if indoor_idx < 3:
					var px: float = float(z["x0"]) + 8.5 + float(indoor_idx) * 0.6
					_spawn_penguin(px, float(z["x0"]) + 4.5, float(z["x1"]) - 1.8, rng)
				indoor_idx += 1
		_spawn_elder_thing(
			GameState.ruins_start_x + GameState.ZONE_LEN * 2.55,
			GameState.ruins_start_x + GameState.ZONE_LEN * 1.95,
			GameState.gate_x - 6.0
		)
	else:
		_spawn_penguin(GameState.ZONE_LEN + 8.4, GameState.ZONE_LEN + 5.2, GameState.ZONE_LEN * 2.0 - 2.0, rng)
		_spawn_penguin(GameState.ZONE_LEN * 3.0 + 5.4, GameState.ZONE_LEN * 3.0 + 1.8, GameState.world_len - 5.2, rng)
		_spawn_elder_thing(GameState.ZONE_LEN * 2.0 + 8.2, GameState.ZONE_LEN + 6.5, GameState.world_len - 5.2)


func _spawn_penguin(x: float, min_x: float, max_x: float, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	var m := _load_glb("res://assets/models/creature_penguin.glb")
	m.scale = Vector3(0.85, 0.85, 0.85)
	_apply_actor_grit(m, _cloth_normal_tex, 2.2, 0.90, 0.12)
	var p_joints: Dictionary = {}
	_collect_joints(m, p_joints)
	root.add_child(m)
	root.position = Vector3(x, 0.0, -0.35)
	dynamic_root.add_child(root)
	penguin_nodes.append({
		"node": root,
		"mesh": m,
		"joints": p_joints,
		"x": x,
		"min_x": min_x,
		"max_x": max_x,
		"dir": 1 if rng.randf() < 0.5 else -1,
		"speed": 0.95 + rng.randf() * 0.45,
		"startled": 0.0,
		"shriek_cd": 0.0,
		"phase": rng.randf() * TAU,
	})


func _spawn_elder_thing(x: float, min_x: float, max_x: float) -> void:
	var root := Node3D.new()
	var m := _load_glb("res://assets/models/creature_elder_thing.glb")
	m.scale = Vector3(0.95, 0.95, 0.95)
	_apply_actor_grit(m, _cloth_normal_tex, 1.8, 0.72)
	root.add_child(m)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.42, 0.88, 0.94)
	glow.light_energy = 0.85
	glow.omni_range = 6.2
	glow.position = Vector3(0.0, 2.0, 0.5)
	root.add_child(glow)
	root.position = Vector3(x, 0.0, -0.45)
	dynamic_root.add_child(root)
	elder_node = {
		"node": root,
		"glow": glow,
		"x": x,
		"min_x": min_x,
		"max_x": max_x,
		"dir": -1,
		"alert": 0.0,
		"retreat": 0.0,
		"drone_cd": 0.0,
	}


func spawn_flare(x: float, dir: int) -> void:
	var root := Node3D.new()
	var stick := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.045
	cm.height = 0.34
	cm.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.32, 0.24)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.25, 0.18)
	mat.emission_energy_multiplier = 6.0
	cm.material = mat
	stick.mesh = cm
	stick.rotation_degrees.z = 90.0
	root.add_child(stick)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.26, 0.20)
	light.light_energy = 7.2
	light.omni_range = 13.0
	light.shadow_enabled = true
	root.add_child(light)

	root.position = Vector3(x, 1.35, 0.25)
	dynamic_root.add_child(root)
	flares.append({
		"node": root,
		"light": light,
		"x": x,
		"y": 1.35,
		"vx": float(dir) * 11.2,
		"vy": 5.2,
		"timer": 8.5,
		"stuck": false,
		"lured_noticed": false,
	})


func spawn_charge(x: float) -> void:
	var root := Node3D.new()
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.22, 0.22)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.24, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.62, 0.20)
	mat.emission_energy_multiplier = 2.8
	bm.material = mat
	box.mesh = bm
	root.add_child(box)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.22)
	light.light_energy = 3.2
	light.omni_range = 6.0
	root.add_child(light)

	root.position = Vector3(x, 0.14, 0.2)
	dynamic_root.add_child(root)
	charges.append({"node": root, "light": light, "x": x, "timer": 1.45})


func spawn_tendril(x: float) -> void:
	var root := Node3D.new()
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.28
	cm.height = 1.65
	cm.radial_segments = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.04, 0.03, 0.04)
	mat.roughness = 0.14
	mat.normal_enabled = true
	mat.normal_texture = _slime_normal_tex
	mat.normal_scale = 1.3
	mat.emission_enabled = true
	mat.emission = Color(0.75, 0.10, 0.08)
	mat.emission_energy_multiplier = 0.75
	cm.material = mat
	cone.mesh = cm
	cone.position.y = 0.82
	root.add_child(cone)

	root.position = Vector3(x, 0.0, 0.1)
	root.scale = Vector3(1.0, 0.08, 1.0)
	dynamic_root.add_child(root)
	tendrils.append({"node": root, "x": x, "warn": 1.0, "life": 9.0, "hp": 2.0, "height": 0.08})


func spawn_icicle(x: float, warn_time: float) -> void:
	var root := Node3D.new()
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.17
	cm.bottom_radius = 0.015
	cm.height = 1.15
	cm.radial_segments = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.86, 0.96)
	mat.roughness = 0.14
	mat.emission_enabled = true
	mat.emission = Color(0.42, 0.74, 0.88)
	mat.emission_energy_multiplier = 0.45
	cm.material = mat
	cone.mesh = cm
	root.add_child(cone)

	root.position = Vector3(x, 6.2, 0.0)
	dynamic_root.add_child(root)
	icicles.append({"node": root, "x": x, "y": 6.2, "vy": 0.0, "warn": warn_time, "falling": false})


func _lerp_joint_z(joints: Dictionary, key: String, target_rad: float, rate: float) -> void:
	if joints.has(key) and is_instance_valid(joints[key]):
		var j := joints[key] as Node3D
		j.rotation.z = lerpf(j.rotation.z, target_rad, rate)


func _lerp_joint_x(joints: Dictionary, key: String, target_rad: float, rate: float) -> void:
	if joints.has(key) and is_instance_valid(joints[key]):
		var j := joints[key] as Node3D
		j.rotation.x = lerpf(j.rotation.x, target_rad, rate)


func sync_visuals(delta: float, moving: bool) -> void:
	_time += delta
	var anim_rate := clampf(delta * 14.0, 0.0, 1.0)
	if moving and not GameState.is_menu_paused():
		_walk_cycle += delta * (5.2 if GameState.sneaking else 9.8)

	# Prof. Dyer 3D transform & articulated stride/crouch/pick-swing animation
	var target_yaw := 0.0 if GameState.player_dir >= 0 else PI
	dyer_root.position = Vector3(GameState.player_x, 0.0, 0.15 if not GameState.hidden else -1.15)
	dyer_mesh.rotation.y = lerp_angle(dyer_mesh.rotation.y, target_yaw, anim_rate)

	var y_scale := 0.84 if GameState.sneaking else 1.0
	var bob := absf(sin(_walk_cycle)) * 0.065 if moving else sin(_time * 1.8) * 0.012
	dyer_mesh.scale = Vector3(1.0, lerpf(dyer_mesh.scale.y, y_scale, clampf(delta * 10.0, 0.0, 1.0)), 1.0)
	dyer_mesh.position.y = bob
	if GameState.dash_timer > 0.0:
		dyer_mesh.rotation.z = lerpf(dyer_mesh.rotation.z, -0.22 * float(GameState.dash_dir), anim_rate)
	elif GameState.sneaking:
		dyer_mesh.rotation.z = lerpf(dyer_mesh.rotation.z, -0.10 * float(GameState.player_dir), anim_rate)
	else:
		dyer_mesh.rotation.z = lerpf(dyer_mesh.rotation.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))

	var dyer_stride := (0.34 if GameState.sneaking else 0.56) if moving else 0.0
	var dyer_sw := sin(_walk_cycle)
	_lerp_joint_z(_dyer_joints, "Rig_HipFront", dyer_sw * dyer_stride, anim_rate)
	_lerp_joint_z(_dyer_joints, "Rig_HipBack", -dyer_sw * dyer_stride, anim_rate)
	_lerp_joint_z(_dyer_joints, "Rig_ArmBack", dyer_sw * dyer_stride * 0.72, anim_rate)
	if GameState.swing_timer > 0.0:
		var prog := 1.0 - clampf(GameState.swing_timer / 0.2, 0.0, 1.0)
		var chop := lerpf(1.35, -0.78, prog)
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", chop, clampf(delta * 28.0, 0.0, 1.0))
	elif GameState.throw_timer > 0.0:
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", 0.92, clampf(delta * 22.0, 0.0, 1.0))
	else:
		var rest_arm := 0.14 if GameState.has_pickaxe else 0.04
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", rest_arm - dyer_sw * dyer_stride * 0.65, anim_rate)
	var dyer_head_pitch := (-0.18 if GameState.sneaking else 0.0) + sin(_time * 1.4) * 0.04
	if GameState.echo > 65.0 or GameState.sanity < 35.0:
		dyer_head_pitch += 0.12
	_lerp_joint_z(_dyer_joints, "Rig_Head", dyer_head_pitch, clampf(delta * 8.0, 0.0, 1.0))

	# Headlamp real 3D SpotLight3D direction & ominous stress flicker
	var stress := maxf(
		maxf((GameState.echo - 65.0) / 35.0 if GameState.echo > 65.0 else 0.0,
		(45.0 - GameState.sanity) / 45.0 if GameState.sanity < 45.0 else 0.0),
		(20.0 - GameState.battery) / 20.0 if GameState.battery < 20.0 else 0.0
	)
	var lamp_mul := 1.0
	if stress > 0.0:
		var w := sin(_time * 27.0) * sin(_time * 43.0 + 1.3)
		if w > 0.72 - stress * 0.35:
			lamp_mul = maxf(0.18, 1.0 - stress * 0.82)
		else:
			lamp_mul = 0.86 + sin(_time * 19.0) * 0.14 * stress
	var lamp_active := GameState.lamp_on and GameState.battery > 0.0
	dyer_lamp.visible = lamp_active
	dyer_lamp.light_energy = 13.5 * lamp_mul
	dyer_lamp.position = Vector3(0.26 * float(GameState.player_dir), 1.32 if GameState.sneaking else 1.56, 0.18)
	dyer_lamp.rotation_degrees = Vector3(-6.0, -90.0 if GameState.player_dir >= 0 else 90.0, 0.0)
	dyer_halo.light_energy = (1.15 * lamp_mul) if lamp_active else (0.18 if GameState.hidden_full else 0.42)

	# Danforth 3D transform, articulated stride, & pendulum brass lantern
	var dan_speed := absf(GameState.danforth_x - _prev_danforth_x) / maxf(delta, 0.001)
	_prev_danforth_x = GameState.danforth_x
	var dan_moving := dan_speed > 0.25 and not GameState.is_menu_paused()
	if dan_moving:
		_danforth_walk_cycle += delta * clampf(dan_speed * 2.1, 4.5, 11.0)

	var jitter := sin(_time * 42.0) * 0.04 if GameState.danforth_panicked else 0.0
	danforth_root.position = Vector3(GameState.danforth_x + jitter, 0.0, -0.15 if not GameState.hidden else -1.25)
	var dan_yaw := 0.0 if GameState.danforth_dir >= 0 else PI
	danforth_mesh.rotation.y = lerp_angle(danforth_mesh.rotation.y, dan_yaw, clampf(delta * 10.0, 0.0, 1.0))
	danforth_mesh.position.y = absf(sin(_danforth_walk_cycle)) * 0.055 if dan_moving else sin(_time * 1.9 + 0.8) * 0.012

	var dan_stride := 0.50 if dan_moving else 0.0
	var dan_sw := sin(_danforth_walk_cycle)
	_lerp_joint_z(_danforth_joints, "Rig_HipFront", dan_sw * dan_stride, anim_rate)
	_lerp_joint_z(_danforth_joints, "Rig_HipBack", -dan_sw * dan_stride, anim_rate)
	_lerp_joint_z(_danforth_joints, "Rig_ArmBack", dan_sw * dan_stride * 0.72, anim_rate)
	# Lantern arm held steady ahead, raised/trembling when Danforth panics
	var lantern_arm := (0.42 + sin(_time * 22.0) * 0.08) if GameState.danforth_panicked else (0.20 + sin(_danforth_walk_cycle) * (0.12 if dan_moving else 0.02))
	_lerp_joint_z(_danforth_joints, "Rig_ArmFront", lantern_arm, anim_rate)
	var lantern_swing := (sin(_time * 26.0) * 0.18) if GameState.danforth_panicked else (-dan_sw * (0.24 if dan_moving else 0.0) + sin(_time * 2.6) * 0.05)
	_lerp_joint_z(_danforth_joints, "Rig_Lantern", lantern_swing - lantern_arm * 0.75, anim_rate)
	var dan_head := (sin(_time * 9.0) * 0.16) if GameState.danforth_panicked else (sin(_time * 1.3 + 1.1) * 0.06)
	_lerp_joint_z(_danforth_joints, "Rig_Head", dan_head, clampf(delta * 8.0, 0.0, 1.0))

	danforth_lantern.position = Vector3(0.45 * float(GameState.danforth_dir), 0.95, 0.35)
	if GameState.hidden_full:
		danforth_lantern.light_energy = 0.45
	elif GameState.danforth_panicked:
		danforth_lantern.light_energy = 2.2 + randf() * 1.6
	else:
		danforth_lantern.light_energy = 4.0 + sin(_time * 9.5) * 0.28

	# Blind Albino Penguins: articulated webbed-foot stomp, flipper flare, & listening head-cock
	for p in penguin_nodes:
		if not p.has("joints") or not is_instance_valid(p["node"]):
			continue
		var pj: Dictionary = p["joints"]
		var ph: float = float(p.get("phase", 0.0))
		var st: float = float(p.get("startled", 0.0))
		var w_sin := sin(ph)
		var foot_amp := 0.44 if st > 0.0 else 0.28
		_lerp_joint_z(pj, "Rig_FootFront", w_sin * foot_amp, anim_rate)
		_lerp_joint_z(pj, "Rig_FootBack", -w_sin * foot_amp, anim_rate)
		var flip_spread := 0.52 if st > 0.0 else 0.14
		_lerp_joint_x(pj, "Rig_FlipperFront", flip_spread + sin(ph * 1.5) * 0.12, anim_rate)
		_lerp_joint_x(pj, "Rig_FlipperBack", -(flip_spread + sin(ph * 1.5) * 0.12), anim_rate)
		_lerp_joint_z(pj, "Rig_FlipperFront", -0.18 + w_sin * 0.14, anim_rate)
		_lerp_joint_z(pj, "Rig_FlipperBack", -0.18 - w_sin * 0.14, anim_rate)
		# Blind bird cocks its eyeless skull upward/sideways listening for footsteps
		var head_pitch := (0.28 + sin(_time * 14.0) * 0.10) if st > 0.0 else (sin(_time * 1.6 + ph) * 0.14)
		var head_roll := sin(_time * 2.1 + ph) * (0.22 if st > 0.0 else 0.12)
		_lerp_joint_z(pj, "Rig_Head", head_pitch, clampf(delta * 7.0, 0.0, 1.0))
		_lerp_joint_x(pj, "Rig_Head", head_roll, clampf(delta * 7.0, 0.0, 1.0))
		if p.has("mesh") and is_instance_valid(p["mesh"]):
			(p["mesh"] as Node3D).rotation.x = w_sin * 0.07

	# Climbing rope connecting Dyer and Danforth
	var p_pos := Vector3(GameState.player_x, 1.05, dyer_root.position.z)
	var d_pos := Vector3(GameState.danforth_x, 1.02, danforth_root.position.z)
	var mid := (p_pos + d_pos) * 0.5
	var span := p_pos.distance_to(d_pos)
	rope_mesh.position = mid + Vector3(0.0, -minf(0.32, span * 0.06), 0.0)
	rope_mesh.scale = Vector3(maxf(0.1, span), 1.0, 1.0)

	# Shoggoth 3D transform, lunge-windup coil telegraph, protoplasmic breathing & sonar ring
	var show_shog := (GameState.chapter == 2 or GameState.player_x > GameState.ruins_start_x - 10.0 or GameState.shoggoth_flash > 0.05 or GameState.escape_active or GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_windup > 0.0)
	shoggoth_root.visible = show_shog
	shoggoth_root.position = Vector3(GameState.shoggoth_x, 0.0, 0.05)
	if GameState.shoggoth_windup > 0.0:
		# Tight coiled crouch + violent crimson flash before lunging!
		var w_jitter := sin(_time * 48.0) * 0.08
		shoggoth_mesh.scale = Vector3(0.92 + w_jitter, 1.32 - w_jitter, 1.24)
		shoggoth_glow.light_energy = 8.5 + sin(_time * 36.0) * 2.0
	else:
		var rate := 14.0 if GameState.shoggoth_stun > 0.0 else (6.5 if GameState.shoggoth_state == "HUNT" else 3.4)
		shoggoth_mesh.scale = Vector3(
			1.12 + sin(_time * rate) * 0.07,
			1.12 + cos(_time * rate * 0.85) * 0.06,
			1.12
		)
		shoggoth_glow.light_energy = 5.6 if (GameState.shoggoth_stun > 0.0 or GameState.escape_active or GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_state == "HUNT") else 2.4
	shoggoth_sonar_ring.visible = GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_windup > 0.0
	if shoggoth_sonar_ring.visible:
		var pulse_s := 0.85 + fmod(_time * (4.0 if GameState.shoggoth_windup > 0.0 else 2.2), 1.4)
		shoggoth_sonar_ring.scale = Vector3(pulse_s, pulse_s, pulse_s)

	# Update tumbling 3D shatter debris chunks
	for i in range(debris_chunks.size() - 1, -1, -1):
		var d: Dictionary = debris_chunks[i]
		d["life"] = float(d["life"]) - delta
		var dn: Node3D = d["node"]
		if float(d["life"]) <= 0.0 or not is_instance_valid(dn):
			if is_instance_valid(dn):
				dn.queue_free()
			debris_chunks.remove_at(i)
			continue
		var vel: Vector3 = d["vel"]
		vel.y -= 18.0 * delta
		d["vel"] = vel
		dn.position += vel * delta
		if dn.position.y < 0.06:
			dn.position.y = 0.06
			vel.y = absf(vel.y) * 0.35
			vel.x *= 0.72
			d["vel"] = vel
		dn.rotation += (d["spin"] as Vector3) * delta
		var s := clampf(float(d["life"]) / float(d["max_life"]), 0.0, 1.0)
		dn.scale = Vector3(s, s, s)

	# Update expanding in-world floor echo-ripple rings
	for i in range(echo_rings.size() - 1, -1, -1):
		var er: Dictionary = echo_rings[i]
		er["life"] = float(er["life"]) - delta
		var rn: MeshInstance3D = er["node"]
		if float(er["life"]) <= 0.0 or not is_instance_valid(rn):
			if is_instance_valid(rn):
				rn.queue_free()
			echo_rings.remove_at(i)
			continue
		var prog := 1.0 - (float(er["life"]) / float(er["max_life"]))
		var rad := lerpf(0.35, float(er["max_radius"]), prog)
		rn.scale = Vector3(rad, 1.0, rad)
		var mat := (rn.mesh as TorusMesh).material as StandardMaterial3D
		if mat:
			mat.albedo_color.a = (1.0 - prog) * 0.72

	# Camera tracking + look-ahead + trauma shake
	var target_cam_x: float
	if not GameState.started:
		target_cam_x = 6.2 + sin(_time * 0.25) * 0.85
	else:
		target_cam_x = clampf(GameState.player_x + float(GameState.player_dir) * 1.4, 7.2, maxf(7.2, GameState.world_len - 7.2))
	_cam_x = lerpf(_cam_x, target_cam_x, clampf(delta * 5.5, 0.0, 1.0))
	var sx := (randf() - 0.5) * GameState.shake * 0.45 if GameState.shake > 0.01 else 0.0
	var sy := (randf() - 0.5) * GameState.shake * 0.32 if GameState.shake > 0.01 else 0.0
	camera.position = Vector3(_cam_x + sx, 2.55 + sy, 11.4)


func spawn_debris(wx: float, wy: float, color: Color, count: int = 8) -> void:
	if not is_instance_valid(dynamic_root):
		return
	for _i in range(count):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(0.12, 0.26), randf_range(0.08, 0.22), randf_range(0.10, 0.20))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.72
		bm.material = mat
		mi.mesh = bm
		mi.position = Vector3(wx + randf_range(-0.35, 0.35), wy + randf_range(-0.25, 0.45), randf_range(-0.3, 0.4))
		dynamic_root.add_child(mi)
		var life := randf_range(0.55, 0.95)
		debris_chunks.append({
			"node": mi,
			"vel": Vector3(randf_range(-4.5, 4.5), randf_range(2.6, 6.8), randf_range(-1.8, 2.2)),
			"spin": Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)),
			"life": life,
			"max_life": life,
		})


func spawn_echo_ring(wx: float, radius: float = 5.5) -> void:
	if not is_instance_valid(dynamic_root) or not GameState.started:
		return
	if echo_rings.size() >= 6:
		return
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.0
	tm.rings = 10
	tm.ring_segments = 4
	var mat := StandardMaterial3D.new()
	var is_danger := radius >= 8.0 or GameState.echo >= 68.0
	var col := Color(0.95, 0.36, 0.28, 0.72) if is_danger else Color(0.72, 0.86, 0.92, 0.60)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 2.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = mat
	mi.mesh = tm
	mi.position = Vector3(wx, 0.08, 0.15)
	mi.scale = Vector3(0.35, 1.0, 0.35)
	dynamic_root.add_child(mi)
	echo_rings.append({
		"node": mi,
		"life": 0.65,
		"max_life": 0.65,
		"max_radius": clampf(radius * 0.55, 1.8, 5.2),
	})
