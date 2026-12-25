extends Node3D
class_name Actors3D

var camera: Camera3D
var dyer_root: Node3D
var dyer_mesh: Node3D
var dyer_lamp: SpotLight3D
var dyer_lamp_cone: MeshInstance3D
var dyer_flash_light: SpotLight3D
var dyer_halo: OmniLight3D
var dyer_belt_lantern: OmniLight3D

var shoggoth_root: Node3D
var shoggoth_mesh: Node3D
var shoggoth_glow: OmniLight3D
var shoggoth_sonar_ring: MeshInstance3D

var dynamic_root: Node3D

var penguin_nodes: Array[Dictionary] = []
var elder_node: Dictionary = {}
var haunter_dict: Dictionary = {}
var polyp_nodes: Array[Dictionary] = []
var migo_nodes: Array[Dictionary] = []
var rat_nodes: Array[Dictionary] = []
var night_gaunt_nodes: Array[Dictionary] = []
var colour_globules: Array[Dictionary] = []
var thumper_nodes: Array[Dictionary] = []
var phantom_footprints: Array[Dictionary] = []

var flares: Array[Dictionary] = []
var charges: Array[Dictionary] = []
var tendrils: Array[Dictionary] = []
var icicles: Array[Dictionary] = []
var debris_chunks: Array[Dictionary] = []
var echo_rings: Array[Dictionary] = []
var snow_footprints: Array[Dictionary] = []
var scorch_marks: Array[Dictionary] = []
var shoggoth_trails: Array[Dictionary] = []

var shoggoth_eye_yaw: float = 0.0
var shoggoth_eye_pitch: float = 0.0

var _time: float = 0.0
var _walk_cycle: float = 0.0
var _cam_x: float = 6.2
var _cam_y: float = 2.55
var _cam_z: float = 11.4
var _cam_fov: float = 38.0
var _cam_roll: float = 0.0
var _cloth_normal_tex: ImageTexture
var _slime_normal_tex: ImageTexture
var _lamp_cone_mat: ShaderMaterial
var _dyer_joints: Dictionary = {}
var _shoggoth_joints: Dictionary = {}
var _foot_step_side: int = 1
var _last_shog_trail_x: float = -999.0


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


func is_ice_pick_visible() -> bool:
	if _dyer_joints.has("Rig_IcePick") and is_instance_valid(_dyer_joints["Rig_IcePick"]):
		return (_dyer_joints["Rig_IcePick"] as Node3D).visible
	return false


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
	if _dyer_joints.has("Rig_IcePick") and is_instance_valid(_dyer_joints["Rig_IcePick"]):
		(_dyer_joints["Rig_IcePick"] as Node3D).visible = GameState.has_pickaxe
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

	# Soft volumetric carbide headlamp cone mesh (Fresnel + longitudinal fade prevents Sobel outline artifacts)
	dyer_lamp_cone = MeshInstance3D.new()
	dyer_lamp_cone.name = "VolumetricHeadlampCone"
	var cone_mesh := CylinderMesh.new()
	var cone_len := 8.8
	cone_mesh.top_radius = 0.085
	cone_mesh.bottom_radius = 2.38
	cone_mesh.height = cone_len
	cone_mesh.radial_segments = 20
	cone_mesh.rings = 4
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false

	var vshader := Shader.new()
	vshader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
uniform vec4 beam_color : source_color = vec4(0.78, 0.91, 1.0, 1.0);
uniform float beam_energy : hint_range(0.0, 1.0) = 0.265;
void fragment() {
	float rim = pow(max(0.0, dot(NORMAL, VIEW)), 2.15);
	float near_fade = smoothstep(0.0, 0.07, UV.y);
	float far_fade = pow(max(0.0, 1.0 - UV.y), 1.95);
	float dust = 0.90 + 0.10 * sin(UV.y * 24.0 - TIME * 2.2 + UV.x * 6.28318);
	float alpha = clamp(beam_energy * rim * near_fade * far_fade * dust, 0.0, 1.0);
	ALBEDO = beam_color.rgb;
	ALPHA = alpha;
}
"""
	_lamp_cone_mat = ShaderMaterial.new()
	_lamp_cone_mat.shader = vshader
	cone_mesh.material = _lamp_cone_mat
	dyer_lamp_cone.mesh = cone_mesh
	dyer_lamp_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dyer_lamp_cone.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	dyer_lamp_cone.position = Vector3(0.0, 0.0, -cone_len * 0.5 - 0.10)
	dyer_lamp.add_child(dyer_lamp_cone)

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

	# 1931 Pickman Folding Plate Camera magnesium flash-powder SpotLight3D cone
	dyer_flash_light = SpotLight3D.new()
	dyer_flash_light.light_color = Color(1.0, 0.96, 0.88)
	dyer_flash_light.light_energy = 24.0
	dyer_flash_light.spot_range = 17.5
	dyer_flash_light.spot_angle = 44.0
	dyer_flash_light.spot_attenuation = 1.1
	dyer_flash_light.visible = false
	dyer_flash_light.position = Vector3(0.32, 1.38, 0.20)
	dyer_flash_light.rotation_degrees = Vector3(-3.0, -90.0, 0.0)
	dyer_root.add_child(dyer_flash_light)


func _build_shoggoth() -> void:
	shoggoth_root = Node3D.new()
	shoggoth_root.name = "Shoggoth"
	add_child(shoggoth_root)

	shoggoth_mesh = _load_glb("res://assets/models/creature_shoggoth.glb")
	shoggoth_mesh.scale = Vector3(1.06, 0.78, 1.06)
	_apply_actor_grit(shoggoth_mesh, _slime_normal_tex, 1.4, 0.22, 0.46)
	_shoggoth_joints.clear()
	_collect_joints(shoggoth_mesh, _shoggoth_joints)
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
	haunter_dict.clear()
	polyp_nodes.clear()
	migo_nodes.clear()
	rat_nodes.clear()
	night_gaunt_nodes.clear()
	colour_globules.clear()
	thumper_nodes.clear()
	phantom_footprints.clear()
	flares.clear()
	charges.clear()
	tendrils.clear()
	icicles.clear()
	debris_chunks.clear()
	echo_rings.clear()
	snow_footprints.clear()
	scorch_marks.clear()
	shoggoth_trails.clear()
	_last_shog_trail_x = -999.0

	# Strip any transient Mi-Go voice-mimicry fake crate lures before rebuilding
	for i in range(GameState.hotspots.size() - 1, -1, -1):
		if String(GameState.hotspots[i].get("kind", "")) == "migo_lure":
			GameState.hotspots.remove_at(i)

	var rng := GameState.make_rng(GameState.seed_code + "-CR-%d-%s" % [GameState.chapter, GameState.act_branch])

	# Always mount Haunter of the Dark rig (hidden until darkness timer manifests in Trapezohedron zones / 1935-HAUNTER)
	haunter_dict = MythosWorldExt.build_haunter_rig()
	dynamic_root.add_child(haunter_dict["node"])

	if GameState.act_branch == "miskatonic":
		# Act III: Miskatonic University (Arkham, Autumn 1931) creature roster
		_spawn_penguin(GameState.ZONE_LEN * 4.0 + 9.2, GameState.ZONE_LEN * 4.0 + 5.2, GameState.world_len - 4.8, rng)
		_spawn_elder_thing(GameState.ZONE_LEN + 8.6, GameState.ZONE_LEN * 0.55, GameState.ZONE_LEN * 2.35)
		_spawn_flying_polyp(GameState.ZONE_LEN * 4.0 + 8.5, GameState.ZONE_LEN * 4.0 + 2.8, GameState.world_len - 3.6)
		for plat in GameState.platforms:
			var pid := String(plat.get("id", ""))
			if pid in ["plat_mu_stacks_1", "plat_mu_skylight_3"]:
				var px0 := float(plat["x0"]) + 0.8
				var px1 := float(plat["x1"]) - 0.8
				_spawn_migo_scout((px0 + px1) * 0.5, float(plat["y"]), px0, px1, pid == "plat_mu_skylight_3")
	elif GameState.act_branch == "leng_plateau":
		_spawn_elder_thing(GameState.ZONE_LEN + 9.5, GameState.ZONE_LEN + 3.2, GameState.ZONE_LEN * 2.0 - 2.4)
		_spawn_flying_polyp(GameState.ZONE_LEN + 11.0, GameState.ZONE_LEN + 2.6, GameState.world_len - 4.0)
		for plat in GameState.platforms:
			if String(plat.get("kind", "")) == "ice_shelf":
				_spawn_night_gaunt(plat)
	elif GameState.chapter == 1:
		var indoor_idx := 0
		for z in GameState.zones:
			var zt := String(z["type"])
			if zt == "aerolite":
				_spawn_colour_globule(float(z["x0"]) + 6.0, float(z["x0"]) + 2.4, float(z["x1"]) - 2.4, 1.35)
				_spawn_colour_globule(float(z["x0"]) + 11.2, float(z["x0"]) + 2.4, float(z["x1"]) - 2.4, 2.05)
			elif zt == "anomaly":
				_spawn_colour_globule(float(z["x0"]) + 8.0, float(z["x0"]) + 2.8, float(z["x1"]) - 2.8, 1.55)
			if bool(z["indoor"]) and zt != "gate":
				if indoor_idx < 3:
					var px: float = float(z["x0"]) + 8.5 + float(indoor_idx) * 0.6
					_spawn_penguin(px, float(z["x0"]) + 4.5, float(z["x1"]) - 1.8, rng)
				indoor_idx += 1
		_spawn_elder_thing(
			GameState.ruins_start_x + GameState.ZONE_LEN * 2.55,
			GameState.ruins_start_x + GameState.ZONE_LEN * 1.95,
			GameState.gate_x - 6.0
		)
		_spawn_flying_polyp(
			GameState.ruins_start_x + GameState.ZONE_LEN * 1.65,
			GameState.ruins_start_x + GameState.ZONE_LEN * 0.95,
			GameState.gate_x - 7.5
		)
		if GameState.dossier == "1935-PEASLEE":
			_spawn_flying_polyp(
				GameState.ruins_start_x + GameState.ZONE_LEN * 3.25,
				GameState.ruins_start_x + GameState.ZONE_LEN * 2.35,
				GameState.gate_x - 4.5
			)
		var migo_spawned := 0
		var migo_cap := 2 if GameState.dossier == "1930-YUGGOTH" else 1
		for plat in GameState.platforms:
			var pkind := String(plat.get("kind", ""))
			if pkind == "basalt_catwalk" and migo_spawned < migo_cap and float(plat["x0"]) >= GameState.ruins_start_x + GameState.ZONE_LEN * 0.8:
				var mx0 := float(plat["x0"]) + 0.8
				var mx1 := float(plat["x1"]) - 0.8
				_spawn_migo_scout((mx0 + mx1) * 0.5, float(plat["y"]), mx0, mx1, migo_spawned == 0)
				migo_spawned += 1
			elif pkind == "ice_shelf" and String(plat.get("id", "")) in ["plat_specimen_ledge", "plat_aerolite_shelf"]:
				_spawn_night_gaunt(plat)
	else:
		# Chapter II: Subterranean Sea / U-29 Trench / K'n-yan Strata
		_spawn_penguin(GameState.ZONE_LEN + 8.4, GameState.ZONE_LEN + 5.2, GameState.ZONE_LEN * 2.0 - 2.0, rng)
		_spawn_penguin(GameState.ZONE_LEN * 3.0 + 5.4, GameState.ZONE_LEN * 3.0 + 1.8, GameState.world_len - 5.2, rng)
		_spawn_elder_thing(GameState.ZONE_LEN * 2.0 + 8.2, GameState.ZONE_LEN + 6.5, GameState.world_len - 5.2)
		_spawn_flying_polyp(GameState.ZONE_LEN * 2.0 + 10.5, GameState.ZONE_LEN * 1.4, GameState.world_len - 4.5)
		for plat in GameState.platforms:
			if String(plat.get("id", "")) in ["plat_sea_viaduct_1", "plat_u29_colonnade_1", "plat_kn_1"]:
				var sx0 := float(plat["x0"]) + 0.8
				var sx1 := float(plat["x1"]) - 0.8
				_spawn_migo_scout((sx0 + sx1) * 0.5, float(plat["y"]), sx0, sx1, true)

	# Spawn Brown Jenkin / Rat-Thing scurriers inside any rat-infested low crawlways
	for tun in GameState.low_tunnels:
		if bool(tun.get("rat_infested", false)):
			_spawn_rat_thing(tun)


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


func _spawn_flying_polyp(x: float, min_x: float, max_x: float) -> void:
	var rig := MythosWorldExt.build_flying_polyp_rig(_slime_normal_tex)
	var root: Node3D = rig["node"]
	root.position = Vector3(x, 0.0, -0.20)
	dynamic_root.add_child(root)
	polyp_nodes.append({
		"node": root,
		"rings": rig["rings"],
		"mats": rig["mats"],
		"light": rig["light"],
		"x": x,
		"min_x": min_x,
		"max_x": max_x,
		"dir": -1,
		"vis_phase": 0.0,
		"dusted": 0.0,
		"stun": 0.0,
		"wind_cd": 3.5,
		"print_cd": 0.0,
	})


func _spawn_migo_scout(x: float, y: float, min_x: float, max_x: float, with_lure: bool = false) -> void:
	var rig := MythosWorldExt.build_migo_scout_rig()
	var root: Node3D = rig["node"]
	root.position = Vector3(x, y, -0.18)
	dynamic_root.add_child(root)
	var lure_id := ""
	var lure_node: Node3D = null
	if with_lure:
		lure_id = "migo_lure_%d" % migo_nodes.size()
		var lx := clampf(x - 1.4, min_x, max_x)
		lure_node = Node3D.new()
		lure_node.position = Vector3(lx, y, -0.16)
		var lbox := MythosWorldExt.make_box(Vector3(0.72, 0.48, 0.54), Color(0.24, 0.16, 0.15), 0.84)
		lbox.position = Vector3(0.0, 0.24, 0.0)
		lure_node.add_child(lbox)
		var lg := OmniLight3D.new()
		lg.light_color = Color(0.86, 0.42, 0.66)
		lg.light_energy = 1.05
		lg.omni_range = 3.6
		lg.position = Vector3(0.0, 0.62, 0.22)
		lure_node.add_child(lg)
		dynamic_root.add_child(lure_node)
		GameState.hotspots.append({
			"id": lure_id,
			"kind": "migo_lure",
			"label": "Expedition Supply Cache (?)",
			"x": lx,
			"y": y,
			"dispelled": false,
		})
	migo_nodes.append({
		"node": root,
		"head": rig["head"],
		"wing_l": rig["wing_l"],
		"wing_r": rig["wing_r"],
		"glow": rig["glow"],
		"x": x,
		"y": y,
		"min_x": min_x,
		"max_x": max_x,
		"dir": -1,
		"retreat": 0.0,
		"mimic_cd": 4.0,
		"lure_id": lure_id,
		"lure_node": lure_node,
	})


func _spawn_rat_thing(tun: Dictionary) -> void:
	var rig := MythosWorldExt.build_rat_thing_rig()
	var root: Node3D = rig["node"]
	var tx0 := float(tun["x0"]) + 0.35
	var tx1 := float(tun["x1"]) - 0.35
	var rx := (tx0 + tx1) * 0.5
	root.position = Vector3(rx, 0.0, 0.05)
	dynamic_root.add_child(root)
	rat_nodes.append({
		"node": root,
		"head": rig["head"],
		"tunnel_id": String(tun.get("id", "")),
		"x": rx,
		"min_x": tx0,
		"max_x": tx1,
		"dir": 1,
		"flushed": 0.0,
		"bite_cd": 0.0,
	})


func _spawn_night_gaunt(plat: Dictionary) -> void:
	var rig := MythosWorldExt.build_night_gaunt_rig()
	var root: Node3D = rig["node"]
	var px0 := float(plat["x0"])
	var px1 := float(plat["x1"])
	var py := float(plat["y"])
	var gx := (px0 + px1) * 0.5
	root.position = Vector3(gx, py + 1.45, -0.10)
	dynamic_root.add_child(root)
	night_gaunt_nodes.append({
		"node": root,
		"wing_l": rig["wing_l"],
		"wing_r": rig["wing_r"],
		"tail": rig["tail"],
		"x": gx,
		"y": py + 1.45,
		"home_y": py + 1.45,
		"shelf_y": py,
		"min_x": px0 - 0.4,
		"max_x": px1 + 0.4,
		"dir": 1,
		"swooping": false,
		"retreat": 0.0,
	})


func _spawn_colour_globule(x: float, min_x: float, max_x: float, base_y: float) -> void:
	var rig := MythosWorldExt.build_colour_globule()
	var root: Node3D = rig["node"]
	root.position = Vector3(x, base_y, 0.08)
	dynamic_root.add_child(root)
	colour_globules.append({
		"node": root,
		"outer": rig["outer"],
		"inner": rig["inner"],
		"light": rig["light"],
		"x": x,
		"y": base_y,
		"base_y": base_y,
		"min_x": min_x,
		"max_x": max_x,
		"dir": 1,
		"phase": randf() * TAU,
	})


func spawn_thumper_spike(wx: float, wy: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(wx, wy, 0.18)
	var spike := MythosWorldExt.make_prism(0.025, 0.09, 0.52, 6, Color(0.76, 0.58, 0.28), 0.30, 0.88, Color(0.42, 0.92, 0.96), 1.4)
	spike.position = Vector3(0.0, 0.26, 0.0)
	root.add_child(spike)
	var light := OmniLight3D.new()
	light.light_color = Color(0.42, 0.92, 0.96)
	light.light_energy = 1.6
	light.omni_range = 5.5
	light.position = Vector3(0.0, 0.55, 0.15)
	root.add_child(light)
	dynamic_root.add_child(root)
	thumper_nodes.append({
		"node": root,
		"light": light,
		"x": wx,
		"y": wy,
		"life": 9.0,
		"beat": 0.15,
	})


func spawn_flare(x: float, dir: int, custom_vx: float = NAN, custom_vy: float = NAN, start_y: float = NAN, flare_kind: String = "") -> void:
	var kind_use := flare_kind if flare_kind != "" else "crimson"
	var is_ibn := (kind_use == "ibn_ghazi")
	var root := Node3D.new()
	var stick := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.045
	cm.height = 0.34
	cm.radial_segments = 6
	var mat := StandardMaterial3D.new()
	var stick_col := Color(0.36, 0.96, 0.92) if is_ibn else Color(1.0, 0.32, 0.24)
	mat.albedo_color = stick_col
	mat.emission_enabled = true
	mat.emission = stick_col
	mat.emission_energy_multiplier = 6.2
	cm.material = mat
	stick.mesh = cm
	stick.rotation_degrees.z = 90.0
	root.add_child(stick)

	if is_ibn:
		var cloud := MythosWorldExt.make_octahedron(0.85, 0.95, 6, Color(0.32, 0.94, 0.90, 0.22), 0.2, 0.0, Color(0.36, 0.98, 0.94), 2.4, true)
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cloud)

	var light := OmniLight3D.new()
	light.light_color = Color(0.34, 0.96, 0.92) if is_ibn else Color(1.0, 0.26, 0.20)
	light.light_energy = 7.6 if is_ibn else 7.2
	light.omni_range = 14.0 if is_ibn else 13.0
	light.shadow_enabled = true
	root.add_child(light)

	var sy := (GameState.player_y + 1.35) if is_nan(start_y) else start_y
	var vx := (float(dir) * 11.2) if is_nan(custom_vx) else custom_vx
	var vy := 5.2 if is_nan(custom_vy) else custom_vy

	root.position = Vector3(x, sy, 0.25)
	dynamic_root.add_child(root)
	flares.append({
		"node": root,
		"light": light,
		"kind": kind_use,
		"supercharged": false,
		"x": x,
		"y": sy,
		"vx": vx,
		"vy": vy,
		"timer": 9.5 if is_ibn else 8.5,
		"stuck": false,
		"scorched": false,
		"lured_noticed": false,
	})


func spawn_charge(x: float, custom_vx: float = 0.0, custom_vy: float = 0.0, start_y: float = NAN) -> void:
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

	var ballistic := absf(custom_vx) > 0.05 or absf(custom_vy) > 0.05
	var sy := ((GameState.player_y + 1.25) if ballistic else (GameState.player_y + 0.14)) if is_nan(start_y) else start_y

	root.position = Vector3(x, sy, 0.2)
	dynamic_root.add_child(root)
	charges.append({
		"node": root,
		"light": light,
		"x": x,
		"y": sy,
		"vx": custom_vx,
		"vy": custom_vy,
		"stuck": not ballistic,
		"timer": 1.65 if ballistic else 1.45,
	})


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


func spawn_snow_footprint(wx: float, wy: float, dir: int) -> void:
	if not is_instance_valid(dynamic_root):
		return
	if snow_footprints.size() > 0:
		var last: Dictionary = snow_footprints[snow_footprints.size() - 1]
		if absf(float(last["x"]) - wx) < 0.34 and absf(float(last["y"]) - wy) < 0.20:
			return
	_foot_step_side = -_foot_step_side
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.30, 0.024, 0.14)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.11, 0.16, 0.23, 0.74)
	mat.roughness = 0.96
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.material = mat
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(wx, wy + 0.014, 0.15 + float(_foot_step_side) * 0.075)
	mi.rotation_degrees.y = 4.0 * float(_foot_step_side * dir)
	dynamic_root.add_child(mi)
	snow_footprints.append({"node": mi, "x": wx, "y": wy})
	if snow_footprints.size() > 96:
		var oldest: Dictionary = snow_footprints.pop_front()
		if is_instance_valid(oldest["node"]):
			(oldest["node"] as Node3D).queue_free()
	if GameState.sanity < 28.0:
		spawn_phantom_footprint(wx, wy, dir)


func spawn_phantom_footprint(wx: float, wy: float, dir: int) -> void:
	if not is_instance_valid(dynamic_root):
		return
	var px := clampf(wx - float(dir) * 1.8, 1.0, GameState.world_len - 1.0)
	if phantom_footprints.size() > 0:
		var last_p: Dictionary = phantom_footprints[phantom_footprints.size() - 1]
		if absf(float(last_p["x"]) - px) < 0.42:
			return
	var root := Node3D.new()
	root.position = Vector3(px, wy + 0.018, 0.18 + float(_foot_step_side) * 0.09)
	# Webbed 5-toed non-human print trailing 1.8m behind Dyer
	var palm := MythosWorldExt.make_prism(0.17, 0.19, 0.022, 5, Color(0.22, 0.36, 0.42, 0.76), 0.90, 0.0, Color(0.24, 0.56, 0.62), 0.45, null, true)
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(palm)
	for t_i in range(5):
		var a := lerpf(-0.75, 0.75, float(t_i) / 4.0)
		var tx := cos(a) * 0.22 * float(dir)
		var tz := sin(a) * 0.18
		var toe := MythosWorldExt.make_box(Vector3(0.06, 0.02, 0.04), Color(0.24, 0.44, 0.50, 0.78), 0.9, 0.0, Color(0.28, 0.62, 0.68), 0.5, null, true)
		toe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		toe.position = Vector3(tx, 0.0, tz)
		root.add_child(toe)
	dynamic_root.add_child(root)
	phantom_footprints.append({"node": root, "x": px, "y": wy})
	if phantom_footprints.size() > 24:
		var old_pf: Dictionary = phantom_footprints.pop_front()
		if is_instance_valid(old_pf["node"]):
			(old_pf["node"] as Node3D).queue_free()


func spawn_scorch_mark(wx: float, wy: float, radius: float = 0.72) -> void:
	if not is_instance_valid(dynamic_root):
		return
	var root := Node3D.new()
	root.position = Vector3(wx, wy + 0.018, 0.20)

	var soot := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius * 1.08
	cm.height = 0.018
	cm.radial_segments = 10
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.015, 0.014, 0.016, 0.88)
	smat.roughness = 0.96
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.material = smat
	soot.mesh = cm
	soot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(soot)

	var ember := MeshInstance3D.new()
	var ecm := CylinderMesh.new()
	ecm.top_radius = radius * 0.36
	ecm.bottom_radius = radius * 0.42
	ecm.height = 0.022
	ecm.radial_segments = 8
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color(0.45, 0.10, 0.06, 0.82)
	emat.emission_enabled = true
	emat.emission = Color(0.95, 0.26, 0.12)
	emat.emission_energy_multiplier = 1.85
	emat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ecm.material = emat
	ember.mesh = ecm
	ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ember)

	dynamic_root.add_child(root)
	scorch_marks.append({"node": root, "ember_mat": emat, "x": wx, "y": wy, "cool": 12.0})
	if scorch_marks.size() > 48:
		var old_s: Dictionary = scorch_marks.pop_front()
		if is_instance_valid(old_s["node"]):
			(old_s["node"] as Node3D).queue_free()


func spawn_shoggoth_trail(wx: float, wy: float = 0.0) -> void:
	if not is_instance_valid(dynamic_root):
		return
	if absf(wx - _last_shog_trail_x) < 0.52:
		return
	_last_shog_trail_x = wx
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var rad := randf_range(0.46, 0.74)
	cm.top_radius = rad * 0.88
	cm.bottom_radius = rad
	cm.height = 0.032
	cm.radial_segments = 7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.012, 0.010, 0.016, 0.88)
	mat.roughness = 0.12
	mat.metallic = 0.10
	mat.emission_enabled = true
	mat.emission = Color(0.38, 0.05, 0.04)
	mat.emission_energy_multiplier = 0.35
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.material = mat
	mi.mesh = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(wx + randf_range(-0.14, 0.14), wy + 0.016, 0.05 + randf_range(-0.12, 0.14))
	mi.scale = Vector3(1.25, 1.0, 0.82)
	mi.rotation_degrees.y = randf_range(0.0, 360.0)
	dynamic_root.add_child(mi)
	shoggoth_trails.append({"node": mi, "mat": mat, "x": wx, "life": 4.8, "max_life": 4.8})
	if shoggoth_trails.size() > 36:
		var old_t: Dictionary = shoggoth_trails.pop_front()
		if is_instance_valid(old_t["node"]):
			(old_t["node"] as Node3D).queue_free()


func spawn_mantle_sparks(wx: float, wy: float) -> void:
	if not is_instance_valid(dynamic_root):
		return
	for _i in range(7):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.035, 0.035)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.82, 0.42)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.72, 0.28)
		mat.emission_energy_multiplier = 4.2
		bm.material = mat
		mi.mesh = bm
		mi.position = Vector3(wx, wy + 0.06, 0.32)
		dynamic_root.add_child(mi)
		debris_chunks.append({
			"node": mi,
			"vel": Vector3(randf_range(-3.2, 3.2), randf_range(2.2, 5.4), randf_range(-1.2, 1.8)),
			"spin": Vector3(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0), randf_range(-14.0, 14.0)),
			"life": 0.36,
			"max_life": 0.36,
		})


func _lerp_joint_z(joints: Dictionary, key: String, target_rad: float, rate: float) -> void:
	if joints.has(key) and is_instance_valid(joints[key]):
		var j := joints[key] as Node3D
		j.rotation.z = lerpf(j.rotation.z, target_rad, rate)


func _lerp_joint_x(joints: Dictionary, key: String, target_rad: float, rate: float) -> void:
	if joints.has(key) and is_instance_valid(joints[key]):
		var j := joints[key] as Node3D
		j.rotation.x = lerpf(j.rotation.x, target_rad, rate)


func _lerp_joint_y(joints: Dictionary, key: String, target_rad: float, rate: float) -> void:
	if joints.has(key) and is_instance_valid(joints[key]):
		var j := joints[key] as Node3D
		j.rotation.y = lerpf(j.rotation.y, target_rad, rate)


func sync_visuals(delta: float, moving: bool) -> void:
	_time += delta
	var anim_rate := clampf(delta * 16.0, 0.0, 1.0)
	var speed_abs := absf(GameState.player_vx)
	var sliding := GameState.slide_timer > 0.0
	var mantling := GameState.mantle_timer > 0.0
	var airborne := (not GameState.player_grounded) and (not mantling)
	if moving and not airborne and not sliding and not mantling and not GameState.is_menu_paused():
		var cycle_rate := clampf(speed_abs * 1.55, 3.8, 13.5)
		_walk_cycle += delta * cycle_rate

	# Toggle gleaming Ice Pick attachment in Dyer's right hand once recovered
	if _dyer_joints.has("Rig_IcePick") and is_instance_valid(_dyer_joints["Rig_IcePick"]):
		(_dyer_joints["Rig_IcePick"] as Node3D).visible = GameState.has_pickaxe

	# Prof. Dyer 3D transform: vertical jump/catwalk height, velocity lean, squash-and-stretch, & articulated joints
	var target_yaw := 0.0 if GameState.player_dir >= 0 else PI
	var target_z := -1.15 if GameState.hidden else 0.15
	dyer_root.position.x = GameState.player_x
	dyer_root.position.y = GameState.player_y
	dyer_root.position.z = lerpf(dyer_root.position.z, target_z, clampf(delta * 12.0, 0.0, 1.0))
	dyer_mesh.rotation.y = lerp_angle(dyer_mesh.rotation.y, target_yaw, clampf(delta * 18.0, 0.0, 1.0))

	# Expressive squash-and-stretch (jump stretch, landing impact squash, low crawl/slide crouch)
	var target_sy := 1.0
	var target_sx := 1.0
	if sliding or GameState.in_low_tunnel:
		target_sy = 0.62
		target_sx = 1.12
	elif GameState.sneaking:
		target_sy = 0.80
		target_sx = 1.05
	elif mantling:
		target_sy = 1.05
		target_sx = 0.98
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
	if not airborne and not sliding and not mantling:
		bob = absf(sin(_walk_cycle)) * clampf(speed_abs * 0.011, 0.0, 0.085) if moving else sin(_time * 1.8) * 0.012
	dyer_mesh.position.y = bob

	# Kinetic body lean (mantle haul, dash dive, athletic slide, momentum run lean)
	var target_lean := 0.0
	if mantling:
		target_lean = -0.26 * float(GameState.player_dir)
	elif GameState.dash_timer > 0.0:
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

	# Articulated limb rig responding to sprint, jump, mantle haul, aimed throw, slide, and overhead pick-chop
	var dyer_sw := sin(_walk_cycle)
	if mantling:
		var m_prog := 1.0 - clampf(GameState.mantle_timer / maxf(0.05, GameState.mantle_dur), 0.0, 1.0)
		_lerp_joint_z(_dyer_joints, "Rig_HipFront", lerpf(0.85, 0.15, m_prog), clampf(delta * 26.0, 0.0, 1.0))
		_lerp_joint_z(_dyer_joints, "Rig_HipBack", lerpf(-0.45, -0.10, m_prog), clampf(delta * 26.0, 0.0, 1.0))
		_lerp_joint_z(_dyer_joints, "Rig_ArmBack", lerpf(0.95, 0.10, m_prog), clampf(delta * 26.0, 0.0, 1.0))
	elif sliding:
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

	if mantling:
		var m_prog2 := 1.0 - clampf(GameState.mantle_timer / maxf(0.05, GameState.mantle_dur), 0.0, 1.0)
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", lerpf(1.32, 0.24, m_prog2), clampf(delta * 28.0, 0.0, 1.0))
	elif GameState.swing_timer > 0.0:
		var prog := 1.0 - clampf(GameState.swing_timer / 0.2, 0.0, 1.0)
		var chop := lerpf(1.42, -0.82, prog)
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", chop, clampf(delta * 30.0, 0.0, 1.0))
	elif GameState.aim_active:
		var aim_pitch := clampf(atan2(GameState.aim_vy, maxf(1.5, absf(GameState.aim_vx))), -0.25, 1.25)
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", 0.55 + aim_pitch * 0.65, clampf(delta * 20.0, 0.0, 1.0))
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

	# Physical swinging brass belt storm-lantern rig pivot
	var lantern_swing := -clampf(GameState.player_vx * float(GameState.player_dir) * 0.052, -0.42, 0.42)
	if moving and not airborne:
		lantern_swing += sin(_walk_cycle * 2.0) * 0.14
	elif airborne or mantling:
		lantern_swing += clampf(GameState.player_vy * 0.035, -0.28, 0.28)
	else:
		lantern_swing += sin(_time * 2.3) * 0.04
	_lerp_joint_z(_dyer_joints, "Rig_BeltLantern", lantern_swing, clampf(delta * 12.0, 0.0, 1.0))
	_lerp_joint_x(_dyer_joints, "Rig_BeltLantern", sin(_time * 1.9 + _walk_cycle) * 0.08, clampf(delta * 10.0, 0.0, 1.0))

	var dyer_head_pitch := (-0.20 if (GameState.sneaking or sliding or GameState.in_low_tunnel) else 0.0) + sin(_time * 1.4) * 0.04
	if GameState.aim_active:
		dyer_head_pitch = clampf(atan2(GameState.aim_vy, maxf(2.0, absf(GameState.aim_vx))) * 0.35, -0.15, 0.35)
	elif airborne:
		dyer_head_pitch += clampf(GameState.player_vy * 0.025, -0.18, 0.18)
	if GameState.echo > 65.0 or GameState.sanity < 35.0:
		dyer_head_pitch += 0.12
	_lerp_joint_z(_dyer_joints, "Rig_Head", dyer_head_pitch, clampf(delta * 10.0, 0.0, 1.0))

	# Headlamp real 3D SpotLight3D + soft volumetric cone mesh, pitch sweep & ominous stress flicker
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
	var is_uv := lamp_active and GameState.uv_mode and GameState.has_uv_lens
	dyer_lamp.visible = lamp_active
	dyer_lamp.light_color = Color(0.74, 0.40, 1.0) if is_uv else Color(0.95, 0.97, 1.0)
	dyer_lamp.light_energy = (11.5 if is_uv else 14.0) * lamp_mul
	if dyer_lamp_cone:
		dyer_lamp_cone.visible = lamp_active
		if _lamp_cone_mat:
			_lamp_cone_mat.set_shader_parameter("beam_color", Color(0.70, 0.36, 1.0, 1.0) if is_uv else Color(0.78, 0.91, 1.0, 1.0))
			_lamp_cone_mat.set_shader_parameter("beam_energy", (0.31 if is_uv else 0.265) * lamp_mul)
	var lamp_y := 1.02 if (sliding or GameState.in_low_tunnel) else (1.30 if GameState.sneaking else 1.56 + bob * 0.6)
	var lamp_pitch := -6.0 + clampf(GameState.player_vy * 1.6, -12.0, 12.0) + (sin(_walk_cycle * 2.0) * 1.4 if (moving and not airborne) else 0.0)
	dyer_lamp.position = Vector3(0.28 * float(GameState.player_dir), lamp_y, 0.18)
	dyer_lamp.rotation_degrees = Vector3(lamp_pitch, -90.0 if GameState.player_dir >= 0 else 90.0, 0.0)
	dyer_halo.light_energy = (1.25 * lamp_mul) if lamp_active else (0.16 if GameState.hidden_full else 0.42)

	if dyer_flash_light:
		var flash_on := GameState.camera_flash_timer > 0.0
		dyer_flash_light.visible = flash_on
		if flash_on:
			dyer_flash_light.position = Vector3(0.32 * float(GameState.player_dir), lamp_y - 0.12, 0.22)
			dyer_flash_light.rotation_degrees = Vector3(-3.0, -90.0 if GameState.player_dir >= 0 else 90.0, 0.0)
			dyer_flash_light.light_energy = 26.0 * clampf(GameState.camera_flash_timer / 0.28, 0.0, 1.0)

	# Vanish phantom 5th footprints immediately when Dyer turns and shines his headlamp or camera flash on them!
	if (lamp_active or GameState.camera_flash_timer > 0.0) and phantom_footprints.size() > 0:
		for i in range(phantom_footprints.size() - 1, -1, -1):
			var pf: Dictionary = phantom_footprints[i]
			var pfx := float(pf["x"])
			var facing_pf := (1 if pfx >= GameState.player_x else -1) == GameState.player_dir
			if facing_pf and absf(pfx - GameState.player_x) < 8.0:
				if is_instance_valid(pf["node"]):
					(pf["node"] as Node3D).queue_free()
				phantom_footprints.remove_at(i)

	# Warm antique brass belt storm-lantern OmniLight3D synced to hip (dims cleanly in stealth)
	if dyer_belt_lantern:
		dyer_belt_lantern.position = Vector3(-0.22 * float(GameState.player_dir), 0.65 if (sliding or GameState.in_low_tunnel) else 0.96 + bob * 0.5, 0.36)
		if GameState.hidden_full or GameState.thermal_cloak_timer > 0.0:
			dyer_belt_lantern.light_energy = 0.18
		elif GameState.hidden:
			dyer_belt_lantern.light_energy = 0.85
		else:
			dyer_belt_lantern.light_energy = (2.4 + sin(_time * 9.5) * 0.22) * (0.85 + 0.15 * lamp_mul)

	# Haunter of the Dark: Three-Lobed Burning Eye descending from vaulted ceiling in total darkness
	if not haunter_dict.is_empty() and is_instance_valid(haunter_dict.get("node")):
		var h_node := haunter_dict["node"] as Node3D
		var hm := clampf(GameState.haunter_manifest, 0.0, 1.0)
		h_node.visible = hm > 0.05
		if h_node.visible:
			h_node.position = Vector3(
				GameState.player_x + sin(_time * 2.6) * 0.55,
				lerpf(5.6, GameState.player_y + 1.85, hm),
				0.05
			)
			var flap := sin(_time * (7.0 + hm * 8.0)) * 0.42
			(haunter_dict["wing_l"] as Node3D).rotation.z = flap
			(haunter_dict["wing_r"] as Node3D).rotation.z = -flap
			(haunter_dict["eye"] as Node3D).rotation.z = sin(_time * 4.2) * 0.16
			(haunter_dict["light"] as OmniLight3D).light_energy = hm * 4.6

	# Flying Polyps: counter-rotating vortex rings & intermittent invisibility (exposed by UV beam or Ibn-Ghazi dust)
	for pp in polyp_nodes:
		if not is_instance_valid(pp.get("node")):
			continue
		var pnode := pp["node"] as Node3D
		pnode.position = Vector3(float(pp["x"]), sin(_time * 3.1) * 0.08, -0.20)
		var rings: Array = pp["rings"]
		for r_i in range(rings.size()):
			if is_instance_valid(rings[r_i]):
				(rings[r_i] as Node3D).rotation.y = _time * (2.6 if r_i % 2 == 0 else -3.2)
		var uv_hit := is_uv and absf(float(pp["x"]) - GameState.player_x) < 13.0 and ((1 if float(pp["x"]) >= GameState.player_x else -1) == GameState.player_dir)
		var vis_a := 0.07 + maxf(0.0, sin(_time * 2.2 + float(pp["x"]))) * 0.14
		if uv_hit or float(pp.get("dusted", 0.0)) > 0.0 or float(pp.get("stun", 0.0)) > 0.0:
			vis_a = 0.86
		for pm in pp["mats"]:
			if pm is StandardMaterial3D:
				(pm as StandardMaterial3D).albedo_color.a = lerpf((pm as StandardMaterial3D).albedo_color.a, vis_a, clampf(delta * 10.0, 0.0, 1.0))
		if is_instance_valid(pp.get("light")):
			(pp["light"] as OmniLight3D).light_energy = 2.4 if vis_a > 0.5 else 0.35

	# Mi-Go Fungoid Scouts: buzzing 28 Hz dorsal wings & tilting spore head on elevated catwalks
	for mg in migo_nodes:
		if not is_instance_valid(mg.get("node")):
			continue
		var mnode := mg["node"] as Node3D
		mnode.position = Vector3(float(mg["x"]), float(mg["y"]) + sin(_time * 5.2) * 0.05, -0.18)
		mnode.rotation.y = 0.0 if int(mg["dir"]) >= 0 else PI
		var buzz := sin(_time * 38.0) * 0.36
		(mg["wing_l"] as Node3D).rotation.x = -0.32 + buzz
		(mg["wing_r"] as Node3D).rotation.x = 0.32 - buzz
		(mg["head"] as Node3D).rotation.z = sin(_time * 3.4) * 0.18

	# Brown Jenkin / Rat-Thing Scurriers inside low crawlways
	for rt in rat_nodes:
		if not is_instance_valid(rt.get("node")):
			continue
		var rnode := rt["node"] as Node3D
		var flushed := float(rt.get("flushed", 0.0)) > 0.0
		rnode.visible = not flushed
		if rnode.visible:
			rnode.position = Vector3(float(rt["x"]), absf(sin(_time * 18.0)) * 0.05, 0.05)
			rnode.rotation.y = 0.0 if int(rt["dir"]) >= 0 else PI
			(rt["head"] as Node3D).rotation.y = sin(_time * 11.0) * 0.25

	# Silent Night-Gaunts wheeling above high outdoor shelves
	for ng in night_gaunt_nodes:
		if not is_instance_valid(ng.get("node")):
			continue
		var gnode := ng["node"] as Node3D
		gnode.position = Vector3(float(ng["x"]), float(ng["y"]), -0.10)
		gnode.rotation.y = 0.0 if int(ng["dir"]) >= 0 else PI
		var gflap := sin(_time * 5.6 + float(ng["x"])) * 0.44
		(ng["wing_l"] as Node3D).rotation.x = -gflap
		(ng["wing_r"] as Node3D).rotation.x = gflap
		(ng["tail"] as Node3D).rotation.z = sin(_time * 6.8) * 0.32

	# Colour Out of Space drifting iridescent globules
	for cg in colour_globules:
		if not is_instance_valid(cg.get("node")):
			continue
		var cnode := cg["node"] as Node3D
		cnode.position = Vector3(float(cg["x"]), float(cg["y"]), 0.08)
		(cg["outer"] as Node3D).rotation.y = _time * 1.6
		(cg["inner"] as Node3D).rotation.x = -_time * 2.3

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
		var head_pitch := (0.28 + sin(_time * 14.0) * 0.10) if st > 0.0 else (sin(_time * 1.6 + ph) * 0.14)
		var head_roll := sin(_time * 2.1 + ph) * (0.22 if st > 0.0 else 0.12)
		_lerp_joint_z(pj, "Rig_Head", head_pitch, clampf(delta * 7.0, 0.0, 1.0))
		_lerp_joint_x(pj, "Rig_Head", head_roll, clampf(delta * 7.0, 0.0, 1.0))
		if p.has("mesh") and is_instance_valid(p["mesh"]):
			(p["mesh"] as Node3D).rotation.x = w_sin * 0.07

	# Living Shoggoth: protoplasmic breathing, tracking crimson eye-clusters, & reaching pseudopod pivots
	var show_shog := (GameState.chapter >= 2 or GameState.player_x > GameState.ruins_start_x - 10.0 or GameState.shoggoth_flash > 0.05 or GameState.escape_active or GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_windup > 0.0)
	shoggoth_root.visible = show_shog
	shoggoth_root.position = Vector3(GameState.shoggoth_x, 0.0, 0.05)
	if GameState.shoggoth_windup > 0.0:
		var w_jitter := sin(_time * 48.0) * 0.06
		shoggoth_mesh.scale = Vector3(0.92 + w_jitter, 0.86 - w_jitter * 0.5, 1.14)
		shoggoth_glow.light_energy = 8.5 + sin(_time * 36.0) * 2.0
	else:
		var rate := 14.0 if GameState.shoggoth_stun > 0.0 else (6.5 if GameState.shoggoth_state == "HUNT" else 3.4)
		shoggoth_mesh.scale = Vector3(
			1.06 + sin(_time * rate) * 0.06,
			0.78 + cos(_time * rate * 0.85) * 0.04,
			1.06
		)
		shoggoth_glow.light_energy = 5.6 if (GameState.shoggoth_stun > 0.0 or GameState.escape_active or GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_state in ["HUNT", "LUNGE"]) else 2.4

	# Articulated tracking crimson eye-clusters & reaching pseudopods orienting toward Dyer
	var tracking_dyer := (not GameState.hidden_full) and (GameState.shoggoth_state in ["HUNT", "WINDUP", "LUNGE"] or GameState.escape_active)
	var dx_dyer := GameState.player_x - GameState.shoggoth_x
	var dy_dyer := (GameState.player_y + 1.15) - 1.45
	var target_eye_yaw := 0.0
	var target_eye_pitch := 0.0
	if tracking_dyer:
		target_eye_yaw = clampf(atan2(dx_dyer, 2.1), -0.85, 0.85)
		target_eye_pitch = -clampf(atan2(dy_dyer, maxf(1.5, absf(dx_dyer) * 0.55)), -0.68, 0.78)
	elif GameState.shoggoth_state == "INVESTIGATE" and GameState.shoggoth_investigate_x >= 0.0:
		target_eye_yaw = clampf(atan2(GameState.shoggoth_investigate_x - GameState.shoggoth_x, 2.4), -0.70, 0.70)
		target_eye_pitch = sin(_time * 2.5) * 0.12
	else:
		target_eye_yaw = sin(_time * 1.4) * 0.28 + float(GameState.shoggoth_patrol_dir) * 0.22
		target_eye_pitch = cos(_time * 1.1) * 0.14

	var track_rate := clampf(delta * (14.0 if tracking_dyer else 5.5), 0.0, 1.0)
	shoggoth_eye_yaw = lerpf(shoggoth_eye_yaw, target_eye_yaw, track_rate)
	shoggoth_eye_pitch = lerpf(shoggoth_eye_pitch, target_eye_pitch, track_rate)
	for c_i in range(3):
		var ckey := "Rig_EyeCluster_%d" % c_i
		var jitter_y := sin(_time * 19.0 + float(c_i) * 2.1) * (0.06 if GameState.shoggoth_windup > 0.0 else 0.015)
		_lerp_joint_y(_shoggoth_joints, ckey, shoggoth_eye_yaw + jitter_y, track_rate)
		_lerp_joint_x(_shoggoth_joints, ckey, shoggoth_eye_pitch, track_rate)

	# 6 reaching pseudopods: indices 0,1,4 on -X (left); indices 2,3,5 on +X (right)
	for p_i in range(6):
		var pkey := "Rig_Pseudopod_%d" % p_i
		var is_right_side := p_i in [2, 3, 5]
		var side_sgn := 1.0 if is_right_side else -1.0
		var facing_target := tracking_dyer and ((dx_dyer >= 0.0 and is_right_side) or (dx_dyer < 0.0 and not is_right_side))
		var writhe := sin(_time * (7.5 if tracking_dyer else 3.2) + float(p_i) * 1.35) * 0.18
		var target_pz := writhe
		var target_py := cos(_time * 2.8 + float(p_i)) * 0.14
		if GameState.shoggoth_state == "WINDUP":
			# Coil pseudopods tightly back before erupting forward!
			target_pz = side_sgn * 0.48 + sin(_time * 38.0 + float(p_i)) * 0.08
		elif GameState.shoggoth_state == "LUNGE" and facing_target:
			var elev := clampf(dy_dyer * 0.25, -0.15, 0.58)
			target_pz = -side_sgn * (0.44 - elev * 0.5) + writhe * 0.5
			target_py = side_sgn * 0.18
		elif facing_target:
			var elev_h := clampf(dy_dyer * 0.28, -0.10, 0.62)
			target_pz = -side_sgn * (0.24 - elev_h * 0.75) + writhe
		_lerp_joint_z(_shoggoth_joints, pkey, target_pz, clampf(delta * 10.0, 0.0, 1.0))
		_lerp_joint_y(_shoggoth_joints, pkey, target_py, clampf(delta * 8.0, 0.0, 1.0))

	shoggoth_sonar_ring.visible = GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_windup > 0.0
	if shoggoth_sonar_ring.visible:
		var pulse_s := 0.85 + fmod(_time * (4.0 if GameState.shoggoth_windup > 0.0 else 2.2), 1.4)
		shoggoth_sonar_ring.scale = Vector3(pulse_s, pulse_s, pulse_s)

	# Fade transient viscous Shoggoth dark tar trail decals
	for i in range(shoggoth_trails.size() - 1, -1, -1):
		var tr: Dictionary = shoggoth_trails[i]
		tr["life"] = float(tr["life"]) - delta
		var tn: MeshInstance3D = tr["node"]
		if float(tr["life"]) <= 0.0 or not is_instance_valid(tn):
			if is_instance_valid(tn):
				tn.queue_free()
			shoggoth_trails.remove_at(i)
			continue
		var frac := clampf(float(tr["life"]) / float(tr["max_life"]), 0.0, 1.0)
		var tmat: StandardMaterial3D = tr["mat"]
		if tmat:
			tmat.albedo_color.a = frac * 0.86
			tmat.emission_energy_multiplier = frac * 0.35
		tn.scale = Vector3(1.25 + (1.0 - frac) * 0.25, 1.0, 0.82 + (1.0 - frac) * 0.18)

	# Cool ember glow on persistent scorched flare/blast floor marks (charred soot scar persists!)
	for sm_it in scorch_marks:
		if float(sm_it["cool"]) > 0.0:
			sm_it["cool"] = maxf(0.0, float(sm_it["cool"]) - delta)
			var emat: StandardMaterial3D = sm_it["ember_mat"]
			if emat:
				var c_frac := float(sm_it["cool"]) / 12.0
				emat.emission_energy_multiplier = c_frac * 1.85
				emat.albedo_color.a = 0.25 + c_frac * 0.57

	# Update tumbling 3D shatter debris chunks & mantle sparks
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

	# Dynamic kinetic camera: velocity look-ahead, catwalk/jump vertical framing, aiming zoom, FOV punch & roll
	var target_cam_x: float
	var target_cam_y := 2.55
	var target_cam_z := 11.4
	var target_fov := 38.0
	var target_roll := 0.0
	if not GameState.started:
		target_cam_x = 6.2 + sin(_time * 0.25) * 0.85
	else:
		var vel_lead := clampf(GameState.player_vx * 0.28, -2.4, 2.4)
		var aim_lead := clampf(GameState.aim_vx * 0.16, -2.2, 2.2) if GameState.aim_active else 0.0
		target_cam_x = clampf(GameState.player_x + float(GameState.player_dir) * 1.15 + vel_lead + aim_lead, 7.2, maxf(7.2, GameState.world_len - 7.2))
		target_cam_y = 2.55 + GameState.player_y * 0.56 - (0.14 if (GameState.sneaking or sliding or GameState.in_low_tunnel) else 0.0)
		if GameState.hidden:
			target_cam_z = 10.45
			target_fov = 35.5
		elif GameState.player_y > 1.4 or GameState.aim_active:
			# Pull camera slightly back on elevated catwalks or while aiming so both upper catwalk & ground threats stay framed!
			target_cam_z = 12.15
			target_fov = 40.5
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
