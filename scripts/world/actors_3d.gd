extends Node3D
class_name Actors3D

var camera: Camera3D
var dyer_root: Node3D
var dyer_mesh: Node3D
var dyer_lamp: SpotLight3D
var dyer_halo: OmniLight3D
var dyer_belt_lantern: OmniLight3D

var shoggoth_root: Node3D
var shoggoth_mesh: Node3D
var shoggoth_glow: OmniLight3D
var shoggoth_sonar_ring: MeshInstance3D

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
var _cam_x: float = 6.2
var _cam_y: float = 2.55
var _cam_z: float = 11.4
var _cam_fov: float = 38.0
var _cam_roll: float = 0.0
var _cloth_normal_tex: ImageTexture
var _slime_normal_tex: ImageTexture
var _dyer_joints: Dictionary = {}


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
	_build_shoggoth()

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
	dyer_lamp.light_energy = 14.0
	dyer_lamp.spot_range = 20.5
	dyer_lamp.spot_angle = 29.0
	dyer_lamp.spot_attenuation = 1.25
	dyer_lamp.shadow_enabled = true
	dyer_lamp.position = Vector3(0.25, 1.56, 0.15)
	dyer_lamp.rotation_degrees = Vector3(-6.0, -90.0, 0.0)
	dyer_root.add_child(dyer_lamp)

	# Subtle cool rim fill so Dyer's silhouette reads cleanly against dark stone
	dyer_halo = OmniLight3D.new()
	dyer_halo.light_color = Color(0.78, 0.88, 0.96)
	dyer_halo.light_energy = 1.25
	dyer_halo.omni_range = 4.2
	dyer_halo.position = Vector3(0.0, 1.45, 0.65)
	dyer_root.add_child(dyer_halo)

	# Warm antique brass belt storm-lantern for rich warm-vs-cold chiaroscuro solo contrast
	dyer_belt_lantern = OmniLight3D.new()
	dyer_belt_lantern.light_color = Color(1.0, 0.66, 0.28)
	dyer_belt_lantern.light_energy = 2.4
	dyer_belt_lantern.omni_range = 6.8
	dyer_belt_lantern.position = Vector3(-0.22, 0.95, 0.35)
	dyer_root.add_child(dyer_belt_lantern)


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
	var anim_rate := clampf(delta * 16.0, 0.0, 1.0)
	var speed_abs := absf(GameState.player_vx)
	var sliding := GameState.slide_timer > 0.0
	var airborne := not GameState.player_grounded
	if moving and not airborne and not sliding and not GameState.is_menu_paused():
		var cycle_rate := clampf(speed_abs * 1.55, 3.8, 13.5)
		_walk_cycle += delta * cycle_rate

	# Prof. Dyer 3D transform: vertical jump arc, velocity lean, squash-and-stretch, & articulated joints
	var target_yaw := 0.0 if GameState.player_dir >= 0 else PI
	var target_z := -1.15 if GameState.hidden else 0.15
	dyer_root.position.x = GameState.player_x
	dyer_root.position.y = GameState.player_y
	dyer_root.position.z = lerpf(dyer_root.position.z, target_z, clampf(delta * 12.0, 0.0, 1.0))
	dyer_mesh.rotation.y = lerp_angle(dyer_mesh.rotation.y, target_yaw, clampf(delta * 18.0, 0.0, 1.0))

	# Expressive squash-and-stretch (jump stretch, landing impact squash, low slide crouch)
	var target_sy := 1.0
	var target_sx := 1.0
	if sliding:
		target_sy = 0.64
		target_sx = 1.12
	elif GameState.sneaking:
		target_sy = 0.80
		target_sx = 1.05
	elif airborne:
		var stretch := clampf(GameState.player_vy * 0.012, -0.05, 0.09)
		target_sy = 1.0 + stretch
		target_sx = 1.0 - stretch * 0.5
	elif GameState.land_squash > 0.0:
		var sq := clampf(GameState.land_squash / 0.18, 0.0, 1.0)
		target_sy = 1.0 - sq * 0.18
		target_sx = 1.0 + sq * 0.10

	dyer_mesh.scale.x = lerpf(dyer_mesh.scale.x, target_sx, clampf(delta * 16.0, 0.0, 1.0))
	dyer_mesh.scale.y = lerpf(dyer_mesh.scale.y, target_sy, clampf(delta * 16.0, 0.0, 1.0))
	dyer_mesh.scale.z = lerpf(dyer_mesh.scale.z, target_sx, clampf(delta * 16.0, 0.0, 1.0))

	var bob := 0.0
	if not airborne and not sliding:
		bob = absf(sin(_walk_cycle)) * clampf(speed_abs * 0.011, 0.0, 0.085) if moving else sin(_time * 1.8) * 0.012
	dyer_mesh.position.y = bob

	# Kinetic body lean (dash dive, athletic slide, momentum run lean, turn-skid counter-lean)
	var target_lean := 0.0
	if GameState.dash_timer > 0.0:
		target_lean = -0.30 * float(GameState.dash_dir)
	elif sliding:
		target_lean = -0.38 * float(GameState.player_dir)
	elif GameState.turn_skid > 0.0:
		target_lean = 0.16 * float(GameState.player_dir)
	elif airborne:
		target_lean = -clampf(GameState.player_vx * 0.025, -0.22, 0.22)
	elif GameState.sneaking:
		target_lean = -0.14 * float(GameState.player_dir)
	else:
		target_lean = -clampf(GameState.player_vx * 0.022, -0.16, 0.16)
	dyer_mesh.rotation.z = lerpf(dyer_mesh.rotation.z, target_lean, clampf(delta * 14.0, 0.0, 1.0))

	# Articulated limb rig responding to sprint, jump apex/fall, slide, and overhead pick-chop
	var dyer_sw := sin(_walk_cycle)
	if sliding:
		_lerp_joint_z(_dyer_joints, "Rig_HipFront", 0.72, anim_rate)
		_lerp_joint_z(_dyer_joints, "Rig_HipBack", -0.52, anim_rate)
		_lerp_joint_z(_dyer_joints, "Rig_ArmBack", -0.58, anim_rate)
	elif airborne:
		var rise := clampf(GameState.player_vy / 8.0, -1.0, 1.0)
		_lerp_joint_z(_dyer_joints, "Rig_HipFront", 0.58 + rise * 0.18, anim_rate)
		_lerp_joint_z(_dyer_joints, "Rig_HipBack", -0.42 - rise * 0.14, anim_rate)
		_lerp_joint_z(_dyer_joints, "Rig_ArmBack", -0.35 + rise * 0.35, anim_rate)
	else:
		var dyer_stride := clampf(speed_abs * 0.10, 0.0, 0.72) if moving else 0.0
		_lerp_joint_z(_dyer_joints, "Rig_HipFront", dyer_sw * dyer_stride, anim_rate)
		_lerp_joint_z(_dyer_joints, "Rig_HipBack", -dyer_sw * dyer_stride, anim_rate)
		_lerp_joint_z(_dyer_joints, "Rig_ArmBack", dyer_sw * dyer_stride * 0.78, anim_rate)

	if GameState.swing_timer > 0.0:
		var prog := 1.0 - clampf(GameState.swing_timer / 0.2, 0.0, 1.0)
		var chop := lerpf(1.42, -0.82, prog)
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", chop, clampf(delta * 30.0, 0.0, 1.0))
	elif GameState.throw_timer > 0.0:
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", 0.96, clampf(delta * 24.0, 0.0, 1.0))
	elif airborne:
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", 0.42 + clampf(GameState.player_vy * 0.04, -0.25, 0.30), anim_rate)
	elif sliding:
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", 0.55, anim_rate)
	else:
		var rest_arm := 0.16 if GameState.has_pickaxe else 0.04
		var stride_a := clampf(speed_abs * 0.09, 0.0, 0.65) if moving else 0.0
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", rest_arm - dyer_sw * stride_a * 0.72, anim_rate)

	var dyer_head_pitch := (-0.20 if (GameState.sneaking or sliding) else 0.0) + sin(_time * 1.4) * 0.04
	if airborne:
		dyer_head_pitch += clampf(GameState.player_vy * 0.025, -0.18, 0.18)
	if GameState.echo > 65.0 or GameState.sanity < 35.0:
		dyer_head_pitch += 0.12
	_lerp_joint_z(_dyer_joints, "Rig_Head", dyer_head_pitch, clampf(delta * 10.0, 0.0, 1.0))

	# Headlamp real 3D SpotLight3D direction, jump/stride pitch sweep & ominous stress flicker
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
	dyer_lamp.light_energy = 14.0 * lamp_mul
	var lamp_y := 1.02 if sliding else (1.30 if GameState.sneaking else 1.56 + bob * 0.6)
	var lamp_pitch := -6.0 + clampf(GameState.player_vy * 1.6, -12.0, 12.0) + (sin(_walk_cycle * 2.0) * 1.4 if (moving and not airborne) else 0.0)
	dyer_lamp.position = Vector3(0.28 * float(GameState.player_dir), lamp_y, 0.18)
	dyer_lamp.rotation_degrees = Vector3(lamp_pitch, -90.0 if GameState.player_dir >= 0 else 90.0, 0.0)
	dyer_halo.light_energy = (1.25 * lamp_mul) if lamp_active else (0.16 if GameState.hidden_full else 0.42)

	# Warm antique brass belt storm-lantern clipped at Dyer's hip (dims cleanly in stealth)
	if dyer_belt_lantern:
		dyer_belt_lantern.position = Vector3(-0.22 * float(GameState.player_dir), 0.65 if sliding else 0.96 + bob * 0.5, 0.36)
		if GameState.hidden_full:
			dyer_belt_lantern.light_energy = 0.18
		elif GameState.hidden:
			dyer_belt_lantern.light_energy = 0.85
		else:
			dyer_belt_lantern.light_energy = (2.4 + sin(_time * 9.5) * 0.22) * (0.85 + 0.15 * lamp_mul)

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

	# Dynamic kinetic camera: velocity look-ahead, jump vertical follow, stealth zoom, FOV punch & roll
	var target_cam_x: float
	var target_cam_y := 2.55
	var target_cam_z := 11.4
	var target_fov := 38.0
	var target_roll := 0.0
	if not GameState.started:
		target_cam_x = 6.2 + sin(_time * 0.25) * 0.85
	else:
		var vel_lead := clampf(GameState.player_vx * 0.28, -2.4, 2.4)
		target_cam_x = clampf(GameState.player_x + float(GameState.player_dir) * 1.15 + vel_lead, 7.2, maxf(7.2, GameState.world_len - 7.2))
		target_cam_y = 2.55 + GameState.player_y * 0.34 - (0.14 if (GameState.sneaking or sliding) else 0.0)
		if GameState.hidden:
			target_cam_z = 10.45
			target_fov = 35.5
		elif GameState.dash_timer > 0.0 or sliding or GameState.escape_active:
			target_cam_z = 11.75
			target_fov = 41.5
		else:
			target_cam_z = 11.4 + clampf(speed_abs * 0.04, 0.0, 0.32)
			target_fov = 38.0 + clampf(speed_abs * 0.22, 0.0, 1.8)
		target_roll = clampf(-GameState.player_vx * 0.14, -1.25, 1.25)

	_cam_x = lerpf(_cam_x, target_cam_x, clampf(delta * 6.5, 0.0, 1.0))
	_cam_y = lerpf(_cam_y, target_cam_y, clampf(delta * 7.5, 0.0, 1.0))
	_cam_z = lerpf(_cam_z, target_cam_z, clampf(delta * 5.0, 0.0, 1.0))
	_cam_fov = lerpf(_cam_fov, target_fov, clampf(delta * 7.0, 0.0, 1.0))
	_cam_roll = lerpf(_cam_roll, target_roll, clampf(delta * 8.0, 0.0, 1.0))
	var sx := (randf() - 0.5) * GameState.shake * 0.45 if GameState.shake > 0.01 else 0.0
	var sy := (randf() - 0.5) * GameState.shake * 0.32 if GameState.shake > 0.01 else 0.0
	camera.position = Vector3(_cam_x + sx, _cam_y + sy, _cam_z)
	camera.fov = _cam_fov
	camera.rotation_degrees = Vector3(-6.0, 0.0, _cam_roll)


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
