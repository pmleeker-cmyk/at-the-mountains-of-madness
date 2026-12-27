extends Node3D
class_name Actors3D

## Emitted after rebuild_creatures() has emptied and refilled the dynamic root.
signal creatures_rebuilt

var camera: Camera3D
var dyer_root: Node3D
var dyer_mesh: Node3D
var dyer_parka_rig: Node3D
var dyer_professor_rig: Node3D
## Soft shadow under the Professor's shoes in Chapter 0.
var campus_contact_shadow: MeshInstance3D
var dyer_ground_shadow: MeshInstance3D # contact disc for the chapters that have no shadow of their own
## Id of the hotspot the Professor's head is turned toward ("" when he is looking at nothing).
var professor_glance_id: String = ""
var dyer_lamp: SpotLight3D
var dyer_lamp_cone: MeshInstance3D
var dyer_halo: OmniLight3D
var dyer_belt_lantern: OmniLight3D

var shoggoth_root: Node3D
var shoggoth_mesh: Node3D
var shoggoth_glow: OmniLight3D
var shoggoth_sonar_ring: MeshInstance3D
var shoggoth_lash_reticle: MeshInstance3D
var shoggoth_lash_spike: MeshInstance3D

var dynamic_root: Node3D

var penguin_nodes: Array[Dictionary] = []
var elder_node: Dictionary = {}
var flares: Array[Dictionary] = []
var charges: Array[Dictionary] = []
var tendrils: Array[Dictionary] = []
var icicles: Array[Dictionary] = []
var debris_chunks: Array[Dictionary] = []
var echo_rings: Array[Dictionary] = []
var camera_flashes: Array[Dictionary] = []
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
var _parka_joints: Dictionary = {}
var _professor_joints: Dictionary = {}
var _shoggoth_joints: Dictionary = {}
var _foot_step_side: int = 1
var _last_shog_trail_x: float = -999.0
const GLANCE_REACH := 3.4 # metres within which the Professor looks at something he could use
const GLANCE_MAX := 0.70 # radians the head may turn from the chest
const GLANCE_PROP_Z := -1.3 # campus furniture stands along the back wall
const CAMPUS_SHADOW_Y := 0.022 # just above the rugs (0.010)
const INTERACT_ANIM_SEC := 0.62
var _interact_timer: float = 0.0
const SHOGGOTH_SEGMENTS := 6 # Rig_Segment_n: body lobes that heave out of step
const SHOGGOTH_BUBBLES := 8 # Rig_Bubble_n: blisters of film that swell and burst
const ELDER_WING_RIBS := 5 # Rig_WingLeftRib_n / Rig_WingRightRib_n: the leaves of each fan wing
const ELDER_WING_RAISE := 0.96 # radians the whole fan lifts from its folded place down the flank
const ELDER_WING_FAN := 0.366 # further radians between one rib and the next when the fan is open
var _shog_heave: float = 0.0
var _breath_phase: float = 0.0
# Rim light: a thin fresnel edge on Dyer so his outline never sinks into dark stone, shadow or fog
const RIM_WARM := Color(1.0, 0.72, 0.36) # brass lamplight indoors
const RIM_COLD := Color(0.50, 0.86, 1.0) # glacial cyan under the open sky
const RIM_STRENGTH := 0.40
var _dyer_rim_mat: ShaderMaterial
var _rim_color: Color = RIM_WARM
var _rim_strength: float = RIM_STRENGTH
var dyer_rim_surfaces: int = 0 # meshes of the two costumes that carry the rim overlay
# Pose blends (0..1), eased every frame so no pose snaps into the next
const GROUND_SHADOW_LIFT := 0.03
const CROUCH_DROP := 0.125 # metres the hips sink in the sneak crouch
const TUCK_DROP := 0.42 # and in the slide or the tunnel crawl
const LANTERN_GRIP := Vector3(0.012, -0.085, 0.0) # the palm, in the hand joint's own space
const LANTERN_RAISE_SEC := 0.9
const SWING_FOLLOW_SEC := 0.16
var _crouch: float = 0.0
var _tuck: float = 0.0
var _lantern_raise: float = 0.0
var _lantern_raise_timer: float = 0.0
var _swing_follow: float = 0.0
var _camera_aim: float = 0.0
var _lantern_rest: Dictionary = {} # Rig_BeltLantern node -> its place on the belt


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


## True while Dyer shows his ice axe at all: in his hand, or hanging from the frog on his belt.
func is_ice_pick_visible() -> bool:
	return is_ice_pick_in_hand() or is_ice_pick_on_hip()


func is_ice_pick_in_hand() -> bool:
	return _joint_visible("Rig_IcePick")


func is_ice_pick_on_hip() -> bool:
	return _joint_visible("Rig_IcePickHip")


func _joint_visible(key: String) -> bool:
	return _dyer_joints.has(key) and is_instance_valid(_dyer_joints[key]) and (_dyer_joints[key] as Node3D).visible


## The axe hangs at the hip until he swings it. A rig without a belt frog (the campus overcoat)
## carries it in the hand, as before. Never shown on the calm campus.
func _sync_ice_pick(in_use: bool) -> void:
	var owned := GameState.has_pickaxe and GameState.chapter != 0
	var has_hip := _dyer_joints.has("Rig_IcePickHip") and is_instance_valid(_dyer_joints["Rig_IcePickHip"])
	if _dyer_joints.has("Rig_IcePick") and is_instance_valid(_dyer_joints["Rig_IcePick"]):
		(_dyer_joints["Rig_IcePick"] as Node3D).visible = owned and (in_use or not has_hip)
	if has_hip:
		(_dyer_joints["Rig_IcePickHip"] as Node3D).visible = owned and not in_use


## Edge-light colour for where Dyer stands: warm brass on the campus and inside the ruins,
## cold glacial cyan under the open sky.
static func rim_light_for(chapter: int, indoor: bool) -> Color:
	return RIM_WARM if (chapter in [0, 4] or indoor) else RIM_COLD


func _build_rim_material() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec3 rim_color : source_color = vec3(1.0, 0.72, 0.36);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.4;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	// strongest on edges that face up and away, where a light behind him would catch
	vec3 world_n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float lit = 0.40 + 0.60 * smoothstep(-0.55, 0.55, world_n.y);
	ALBEDO = rim_color;
	ALPHA = clamp(edge * lit * rim_strength, 0.0, 1.0);
}
"""
	_dyer_rim_mat = ShaderMaterial.new()
	_dyer_rim_mat.shader = sh
	_dyer_rim_mat.set_shader_parameter("rim_color", Vector3(_rim_color.r, _rim_color.g, _rim_color.b))
	_dyer_rim_mat.set_shader_parameter("rim_strength", _rim_strength)


## Lays the rim-light pass over every mesh of a rig. It is an overlay on this actor's own mesh
## instances, so the models' shared materials are left exactly as they were imported.
func _apply_rim(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_overlay = _dyer_rim_mat
		dyer_rim_surfaces += 1
	for child in node.get_children():
		_apply_rim(child)


## Lifts the belt lantern in the near hand for a moment (he holds it up to what he is examining).
func play_lantern_raise(seconds: float = LANTERN_RAISE_SEC) -> void:
	_lantern_raise_timer = maxf(_lantern_raise_timer, seconds)


func get_lantern_raise() -> float:
	return _lantern_raise


func get_crouch_tuck() -> float:
	return maxf(_crouch, _tuck)


func get_camera_aim() -> float:
	return _camera_aim


func is_field_camera_rigged() -> bool:
	return _dyer_joints.has("Rig_FieldCamera") and is_instance_valid(_dyer_joints["Rig_FieldCamera"])


func has_elder_flight_rig() -> bool:
	if elder_node.is_empty() or not elder_node.has("joints"):
		return false
	var ej: Dictionary = elder_node["joints"]
	return ej.has("Rig_WingLeft") and ej.has("Rig_WingRight") and ej.has("Rig_HeadStar")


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


## Keeps a sculpted rig's own textures but makes its cloth, fur and leather matte, so the headlamp
## does not sparkle on them. Metal, glass and anything that glows are left as they are.
func _soften_actor_sheen(node: Node, min_roughness: float, spec: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if mat and not mat.emission_enabled and mat.metallic < 0.45 and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					mat.roughness = maxf(mat.roughness, min_roughness)
					mat.metallic_specular = spec
	for child in node.get_children():
		_soften_actor_sheen(child, min_roughness, spec)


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


func _build_professor_rig() -> Node3D:
	# 1931 Miskatonic History Professor: sculpted Blender rig (blender/build_professor.py) in tweed,
	# waistcoat, collar & tie, flannel slacks and oxfords, with hip/knee/shoulder/elbow/head joints.
	var rig := _load_glb("res://assets/models/char_professor.glb")
	rig.name = "ProfessorCostume"
	return rig


## Plays the professor's reach-and-inspect gesture (called when the player uses something).
func play_interact() -> void:
	_interact_timer = INTERACT_ANIM_SEC
	if GameState.chapter != 0:
		play_lantern_raise()


func is_professor_rig_articulated() -> bool:
	for key in ["Rig_Torso", "Rig_Head", "Rig_HipFront", "Rig_HipBack", "Rig_KneeFront", "Rig_KneeBack", "Rig_ArmFront", "Rig_ArmBack", "Rig_ElbowFront", "Rig_ElbowBack"]:
		if not _professor_joints.has(key):
			return false
	return true


func sync_player_costume() -> void:
	var use_professor := GameState.chapter in [0, 4]
	if GameState.equipped_outfit == "tweed_professor":
		use_professor = true
	elif GameState.equipped_outfit in ["antarctic_parka", "innsmouth_oilskin", "carpathian_cloak"]:
		use_professor = false
	if dyer_professor_rig and is_instance_valid(dyer_professor_rig):
		dyer_professor_rig.visible = use_professor
	if dyer_parka_rig and is_instance_valid(dyer_parka_rig):
		dyer_parka_rig.visible = not use_professor
	_dyer_joints = _professor_joints if use_professor else _parka_joints


## How far the Professor's head turns (radians, in the body's own frame) to look at something
## dx metres along the room and dz metres toward the back wall, given the way the body faces.
static func glance_yaw(dx: float, dz: float, body_yaw: float) -> float:
	return clampf(wrapf(atan2(-dz, dx) - body_yaw, -PI, PI), -GLANCE_MAX, GLANCE_MAX)


func _build_dyer() -> void:
	dyer_root = Node3D.new()
	dyer_root.name = "ProfDyer"
	add_child(dyer_root)

	# Contact shadow on the campus floor: one flat quad with a soft round texture mapped 1:1
	campus_contact_shadow = MeshInstance3D.new()
	campus_contact_shadow.name = "CampusContactShadow"
	var shadow_mesh := PlaneMesh.new()
	shadow_mesh.size = Vector2(0.86, 0.50)
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_texture = CampusTextures.soft_blob()
	shadow_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.62)
	shadow_mat.disable_receive_shadows = true
	shadow_mesh.material = shadow_mat
	campus_contact_shadow.mesh = shadow_mesh
	campus_contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	campus_contact_shadow.visible = false
	add_child(campus_contact_shadow)

	# Ground contact disc for every chapter that does not lay a shadow of its own under him
	# (the campus has the quad above; Chapters I-IV get theirs from the expedition air)
	dyer_ground_shadow = MeshInstance3D.new()
	dyer_ground_shadow.name = "DyerGroundShadow"
	var disc_mesh := PlaneMesh.new()
	disc_mesh.size = Vector2(1.0, 1.0)
	var disc_mat := StandardMaterial3D.new()
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.albedo_texture = CampusTextures.soft_blob()
	disc_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.5)
	disc_mat.disable_receive_shadows = true
	disc_mat.disable_fog = true
	disc_mesh.material = disc_mat
	dyer_ground_shadow.mesh = disc_mesh
	dyer_ground_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dyer_ground_shadow.visible = false
	add_child(dyer_ground_shadow)

	dyer_mesh = Node3D.new()
	dyer_mesh.name = "DyerVisualRoot"
	dyer_root.add_child(dyer_mesh)

	# Sculpted Blender rig (blender/build_dyer.py). It carries its own canvas, fur and leather textures,
	# so it is not given the generic cloth grit that would paint over them: only the shine is taken off.
	dyer_parka_rig = _load_glb("res://assets/models/char_dyer.glb")
	_soften_actor_sheen(dyer_parka_rig, 0.88, 0.14)
	_parka_joints.clear()
	_collect_joints(dyer_parka_rig, _parka_joints)
	dyer_mesh.add_child(dyer_parka_rig)

	dyer_professor_rig = _build_professor_rig()
	_professor_joints.clear()
	_collect_joints(dyer_professor_rig, _professor_joints)
	dyer_mesh.add_child(dyer_professor_rig)

	# Thin fresnel rim light on both costumes, and where each belt lantern hangs at rest
	_build_rim_material()
	dyer_rim_surfaces = 0
	_apply_rim(dyer_parka_rig)
	_apply_rim(dyer_professor_rig)
	_lantern_rest.clear()
	for joints in [_parka_joints, _professor_joints]:
		if joints.has("Rig_BeltLantern"):
			_lantern_rest[joints["Rig_BeltLantern"]] = (joints["Rig_BeltLantern"] as Node3D).position

	sync_player_costume()
	_sync_ice_pick(false)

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

	# Vertical Catwalk Lash warning ring & erupting protoplasmic column
	shoggoth_lash_reticle = MeshInstance3D.new()
	var ltorus := TorusMesh.new()
	ltorus.inner_radius = 0.76
	ltorus.outer_radius = 0.94
	ltorus.rings = 10
	ltorus.ring_segments = 5
	var lrmat := StandardMaterial3D.new()
	lrmat.albedo_color = Color(0.98, 0.22, 0.16, 0.88)
	lrmat.emission_enabled = true
	lrmat.emission = Color(1.0, 0.24, 0.16)
	lrmat.emission_energy_multiplier = 3.8
	lrmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lrmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ltorus.material = lrmat
	shoggoth_lash_reticle.mesh = ltorus
	shoggoth_lash_reticle.visible = false
	add_child(shoggoth_lash_reticle)

	shoggoth_lash_spike = MeshInstance3D.new()
	var lcyl := CylinderMesh.new()
	lcyl.top_radius = 0.08
	lcyl.bottom_radius = 0.42
	lcyl.height = 3.4
	lcyl.radial_segments = 6
	var lsmat := StandardMaterial3D.new()
	lsmat.albedo_color = Color(0.025, 0.015, 0.025)
	lsmat.roughness = 0.16
	lsmat.normal_enabled = true
	lsmat.normal_texture = _slime_normal_tex
	lsmat.normal_scale = 1.35
	lsmat.emission_enabled = true
	lsmat.emission = Color(0.88, 0.14, 0.10)
	lsmat.emission_energy_multiplier = 1.35
	lcyl.material = lsmat
	shoggoth_lash_spike.mesh = lcyl
	shoggoth_lash_spike.visible = false
	add_child(shoggoth_lash_spike)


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
	camera_flashes.clear()
	snow_footprints.clear()
	scorch_marks.clear()
	shoggoth_trails.clear()
	_last_shog_trail_x = -999.0
	sync_player_costume()
	_spawn_chapter_creatures()
	creatures_rebuilt.emit()


func _spawn_chapter_creatures() -> void:
	if GameState.chapter == 0:
		if shoggoth_root and is_instance_valid(shoggoth_root):
			shoggoth_root.visible = false
		return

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
	elif GameState.chapter == 2:
		_spawn_penguin(GameState.ZONE_LEN + 8.4, GameState.ZONE_LEN + 5.2, GameState.ZONE_LEN * 2.0 - 2.0, rng)
		_spawn_penguin(GameState.ZONE_LEN * 3.0 + 5.4, GameState.ZONE_LEN * 3.0 + 1.8, GameState.world_len - 5.2, rng)
		_spawn_elder_thing(GameState.ZONE_LEN * 2.0 + 8.2, GameState.ZONE_LEN + 6.5, GameState.world_len - 5.2)
	else:
		_spawn_penguin(GameState.ZONE_LEN + 9.2, GameState.ZONE_LEN + 5.5, GameState.ZONE_LEN * 2.0 - 2.0, rng)
		_spawn_elder_thing(GameState.ZONE_LEN * 2.0 + 6.8, GameState.ZONE_LEN + 4.0, GameState.world_len - 4.5)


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
	var et_joints: Dictionary = {}
	_collect_joints(m, et_joints)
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
		"mesh": m,
		"joints": et_joints,
		"glow": glow,
		"x": x,
		"y": 0.0,
		"target_y": 0.0,
		"min_x": min_x,
		"max_x": max_x,
		"dir": -1,
		"alert": 0.0,
		"retreat": 0.0,
		"drone_cd": 0.0,
		"wing_phase": 0.0,
		"clash_timer": 0.0,
	}


func spawn_flare(x: float, dir: int, custom_vx: float = NAN, custom_vy: float = NAN, start_y: float = NAN, is_thermite: bool = false) -> void:
	if GameState.chapter == 0:
		return
	var root := Node3D.new()
	var stick := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.048 if is_thermite else 0.045
	cm.bottom_radius = 0.048 if is_thermite else 0.045
	cm.height = 0.36 if is_thermite else 0.34
	cm.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.96, 1.0) if is_thermite else Color(1.0, 0.32, 0.24)
	mat.emission_enabled = true
	mat.emission = Color(0.62, 0.94, 1.0) if is_thermite else Color(1.0, 0.25, 0.18)
	mat.emission_energy_multiplier = 7.8 if is_thermite else 6.0
	cm.material = mat
	stick.mesh = cm
	stick.rotation_degrees.z = 90.0
	root.add_child(stick)

	var light := OmniLight3D.new()
	light.light_color = Color(0.68, 0.95, 1.0) if is_thermite else Color(1.0, 0.26, 0.20)
	light.light_energy = 9.4 if is_thermite else 7.2
	light.omni_range = 15.5 if is_thermite else 13.0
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
		"x": x,
		"y": sy,
		"vx": vx,
		"vy": vy,
		"timer": 14.0 if is_thermite else 8.5,
		"thermite": is_thermite,
		"stuck": false,
		"scorched": false,
		"lured_noticed": false,
	})


func spawn_camera_flash(wx: float, wy: float, dir: int) -> void:
	if not is_instance_valid(dynamic_root):
		return
	var root := Node3D.new()
	var sgn := 1.0 if dir >= 0 else -1.0
	root.position = Vector3(wx + sgn * 0.42, wy + 1.36, 0.26)

	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var cone_len := 7.4
	cm.top_radius = 0.09
	cm.bottom_radius = 2.25
	cm.height = cone_len
	cm.radial_segments = 18
	cm.rings = 4
	cm.cap_top = false
	cm.cap_bottom = false

	var fshader := Shader.new()
	fshader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
uniform vec4 flash_color : source_color = vec4(0.86, 0.94, 1.0, 1.0);
uniform float flash_energy : hint_range(0.0, 1.0) = 0.36;
void fragment() {
	float rim = pow(max(0.0, dot(NORMAL, VIEW)), 1.95);
	float near_fade = smoothstep(0.0, 0.06, UV.y);
	float far_fade = pow(max(0.0, 1.0 - UV.y), 1.85);
	ALBEDO = flash_color.rgb;
	ALPHA = clamp(flash_energy * rim * near_fade * far_fade, 0.0, 1.0);
}
"""
	var cmat := ShaderMaterial.new()
	cmat.shader = fshader
	cm.material = cmat
	cone.mesh = cm
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.rotation_degrees = Vector3(0.0, 0.0, 90.0 if sgn > 0.0 else -90.0)
	cone.position = Vector3(sgn * cone_len * 0.5, 0.0, 0.0)
	root.add_child(cone)

	var fl := OmniLight3D.new()
	fl.light_color = Color(0.92, 0.97, 1.0)
	fl.light_energy = 6.8
	fl.omni_range = 11.5
	fl.position = Vector3(sgn * 1.6, 0.18, 0.45)
	root.add_child(fl)

	dynamic_root.add_child(root)
	camera_flashes.append({
		"node": root,
		"mat": cmat,
		"light": fl,
		"life": 0.34,
		"max_life": 0.34,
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

	root.add_child(_danger_mark(0.95))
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
	# Where it will land, marked on the floor from the moment it starts to shake
	var mark := _danger_mark(0.85)
	mark.top_level = true
	root.add_child(mark)
	mark.global_position = Vector3(x, 0.03, 0.15)
	icicles.append({"node": root, "x": x, "y": 6.2, "vy": 0.0, "warn": warn_time, "falling": false})


## A flat glowing red patch on the floor: "stand here and you get hurt".
func _danger_mark(radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.02
	cm.radial_segments = 14
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.27, 0.10, 0.62)
	cm.material = mat
	mi.mesh = cm
	mi.position.y = 0.03
	mi.scale.z = 0.6
	return mi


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
	var speed_abs := Vector2(GameState.player_vx, GameState.player_vz).length() if GameState.chapter == 0 else absf(GameState.player_vx)
	var sliding := GameState.slide_timer > 0.0
	var mantling := GameState.mantle_timer > 0.0
	var airborne := (not GameState.player_grounded) and (not mantling)
	if moving and not airborne and not sliding and not mantling and not GameState.is_menu_paused():
		var cycle_rate := clampf(speed_abs * 1.55, 3.8, 13.5)
		_walk_cycle += delta * cycle_rate

	sync_player_costume()
	# The ice axe hangs at his hip once recovered and comes to hand for the swing (never on calm campus)
	var swinging := GameState.swing_timer > 0.0
	_swing_follow = SWING_FOLLOW_SEC if swinging else maxf(0.0, _swing_follow - delta)
	_sync_ice_pick(swinging or _swing_follow > 0.0)

	# Prof. Dyer 3D transform: vertical jump/catwalk height, velocity lean, squash-and-stretch, & articulated joints
	var target_yaw := 0.0 if GameState.player_dir >= 0 else PI
	var target_z := GameState.player_z if (GameState.chapter == 0 or not GameState.hidden) else (GameState.player_z if absf(GameState.player_z) >= 0.72 else -1.15)
	dyer_root.position.x = GameState.player_x
	dyer_root.position.y = GameState.player_y
	dyer_root.position.z = lerpf(dyer_root.position.z, target_z, clampf(delta * 14.0, 0.0, 1.0))
	var is_professor := GameState.chapter in [0, 4]
	var interacting := _interact_timer > 0.0
	_interact_timer = maxf(0.0, _interact_timer - delta)
	var yaw_rate := 18.0
	if absf(GameState.player_vz) > 0.25 and not interacting:
		# When stepping across 2.5D depth lanes (Campus or Expedition), face the actual 2D walk vector
		target_yaw = atan2(-GameState.player_vz, GameState.player_vx if absf(GameState.player_vx) > 0.1 else float(GameState.player_dir) * 0.4)
		yaw_rate = 10.0 if GameState.chapter == 0 else 15.0
	elif is_professor:
		var facing := 1.0 if GameState.player_dir >= 0 else -1.0
		var quarter := 0.95 if interacting else (-0.40 if GameState.chapter == 0 else -0.22)
		target_yaw += quarter * facing
		yaw_rate = 9.0 if GameState.chapter == 0 else 14.0
	dyer_mesh.rotation.y = lerp_angle(dyer_mesh.rotation.y, target_yaw, clampf(delta * yaw_rate, 0.0, 1.0))

	# Soft shadow that plants the Professor's shoes on the campus floor (the expedition chapters have their own)
	if campus_contact_shadow and is_instance_valid(campus_contact_shadow):
		campus_contact_shadow.visible = GameState.chapter == 0
		campus_contact_shadow.position = Vector3(GameState.player_x, CAMPUS_SHADOW_Y, dyer_root.position.z)
	# The same for every chapter that lays no shadow of its own: a disc on whatever floor or deck is
	# under his boots, spreading and thinning as he leaves the ground
	if dyer_ground_shadow and is_instance_valid(dyer_ground_shadow):
		var has_own_shadow := GameState.chapter == 0 or ExpeditionAtmosphere.palette_for(GameState.chapter, false) != ""
		dyer_ground_shadow.visible = not has_own_shadow
		if not has_own_shadow:
			var ground := ExpeditionAtmosphere.surface_below(GameState.player_x, GameState.player_y)
			var lift := clampf((GameState.player_y - ground) / ExpeditionAtmosphere.SHADOW_FADE_HEIGHT, 0.0, 1.0)
			dyer_ground_shadow.position = Vector3(GameState.player_x, ground + GROUND_SHADOW_LIFT, dyer_root.position.z)
			var disc_w := 1.3 * (1.0 + lift * 0.7)
			dyer_ground_shadow.scale = Vector3(disc_w, 1.0, disc_w * 0.55)
			((dyer_ground_shadow.mesh as PlaneMesh).material as StandardMaterial3D).albedo_color.a = (0.20 if GameState.hidden_full else 0.55) * (1.0 - lift * 0.8)

	# Pose blends: each eases in and out, so a crouch, a raised lantern or the camera at his eye
	# is something he moves into rather than a pose he snaps to
	var crouch_want := GameState.sneaking and not sliding and not GameState.in_low_tunnel and not airborne and not mantling
	var tuck_want := (sliding or GameState.in_low_tunnel) and not mantling
	var pose_ease := clampf(delta * 11.0, 0.0, 1.0)
	_crouch = lerpf(_crouch, 1.0 if crouch_want else 0.0, pose_ease)
	_tuck = lerpf(_tuck, 1.0 if tuck_want else 0.0, pose_ease)
	var snapping := GameState.camera_flash_timer > 0.0
	_camera_aim = lerpf(_camera_aim, 1.0 if snapping else 0.0, clampf(delta * 18.0, 0.0, 1.0))
	var arm_busy := swinging or _swing_follow > 0.0 or GameState.aim_active or GameState.throw_timer > 0.0 or mantling or snapping
	_lantern_raise_timer = maxf(0.0, _lantern_raise_timer - delta)
	# With the headlamp dark he carries the belt lantern up in his near hand to see by
	var lamp_dark := GameState.started and (not GameState.lamp_on or GameState.battery <= 0.0)
	var raise_want := GameState.chapter != 0 and (lamp_dark or _lantern_raise_timer > 0.0) and not arm_busy and not airborne and not tuck_want and not GameState.hidden and not (is_professor and interacting)
	_lantern_raise = lerpf(_lantern_raise, 1.0 if raise_want else 0.0, clampf(delta * 7.0, 0.0, 1.0))

	# Squash-and-stretch stays for the jump and the landing. The crouch and the low tuck are now
	# posed with his knees, hips and back, so the body is no longer pinched flat to fit.
	var target_sy := 1.0
	var target_sx := 1.0
	if tuck_want:
		target_sy = 0.90
		target_sx = 1.04
	elif crouch_want:
		target_sy = 0.97
		target_sx = 1.01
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

	# The walk has weight: the body rises over the planted leg and sinks as the heel comes down
	var bob := 0.0
	if not airborne and not sliding and not mantling:
		bob = (absf(sin(_walk_cycle)) - 0.35) * clampf(speed_abs * 0.011, 0.0, 0.085) * (1.0 - 0.5 * _crouch) if moving else sin(_time * 1.8) * 0.012
	# bent legs lower him: this is how far the hips drop for the knee and hip angles set below
	var crouch_drop := _crouch * CROUCH_DROP + _tuck * TUCK_DROP
	dyer_mesh.position.y = bob - crouch_drop

	# Kinetic body lean (mantle haul, dash dive, slide, momentum run lean). The lean is worked out
	# along the way he travels and then turned into the rig's own frame, so it leans into the run
	# whether he faces right or left.
	var target_lean := 0.0
	if mantling:
		target_lean = -0.26 * float(GameState.player_dir)
	elif GameState.dash_timer > 0.0:
		target_lean = -0.30 * float(GameState.dash_dir)
	elif sliding:
		target_lean = 0.20 * float(GameState.player_dir) # feet first, weight back on the trailing hand
	elif GameState.in_low_tunnel:
		target_lean = -0.08 * float(GameState.player_dir)
	elif GameState.turn_skid > 0.0:
		target_lean = 0.16 * float(GameState.player_dir)
	elif airborne:
		target_lean = -clampf(GameState.player_vx * 0.025, -0.22, 0.22)
	elif GameState.sneaking:
		target_lean = -0.04 * float(GameState.player_dir)
	else:
		target_lean = -clampf(GameState.player_vx * 0.022, -0.16, 0.16)
	var rig_facing := 1.0 if cos(dyer_mesh.rotation.y) >= 0.0 else -1.0
	dyer_mesh.rotation.z = lerpf(dyer_mesh.rotation.z, target_lean * rig_facing, clampf(delta * 14.0, 0.0, 1.0))

	# Articulated limb rig. Every costume gets the whole of it: stride with knee and elbow flex,
	# breathing, crouch-tuck, slide, jump, mantle haul, ice-axe swing, aimed throw, camera to the
	# eye and the raised lantern. Targets are gathered first and applied once, so poses blend.
	var dyer_sw := sin(_walk_cycle)
	var dyer_cw := cos(_walk_cycle)
	var grounded_walk := moving and not airborne and not sliding and not mantling
	var stride := (clampf(speed_abs * 0.10, 0.0, 0.72) if grounded_walk else 0.0) * (1.0 - 0.35 * _crouch)
	var stride_a := (clampf(speed_abs * 0.09, 0.0, 0.65) if grounded_walk else 0.0) * (1.0 - 0.5 * _crouch)
	# Standing still, the Professor is at ease rather than at attention: weight on the back leg,
	# the near knee loose, one arm a little more bent than the other.
	var at_ease := 1.0 if (is_professor and not moving and not airborne and not sliding and not mantling and not GameState.sneaking) else 0.0
	_breath_phase += delta * (2.6 if (moving and speed_abs > 4.5) else (1.5 if is_professor else 1.8))
	var breath := sin(_breath_phase)
	var limb_rate := anim_rate
	var arm_f_rate := anim_rate

	var hip_f := dyer_sw * stride + 0.07 * at_ease
	var hip_b := -dyer_sw * stride - 0.03 * at_ease
	var knee_f := -maxf(0.0, dyer_cw) * stride * 1.25 - 0.15 * at_ease
	var knee_b := -maxf(0.0, -dyer_cw) * stride * 1.25
	var rest_arm := 0.16 if is_ice_pick_in_hand() else 0.04
	var arm_f := rest_arm - dyer_sw * stride_a * 0.72 + 0.05 * at_ease + breath * 0.012
	var arm_b := dyer_sw * stride * 0.78 - 0.05 * at_ease + breath * 0.012
	var elbow_f := 0.20 + maxf(0.0, -dyer_sw) * stride * 0.95
	var elbow_b := 0.20 + maxf(0.0, dyer_sw) * stride * 0.95 + 0.16 * at_ease
	# the hands trail the forearms a little, so the wrists are not locked
	var wrist_f := dyer_sw * stride * 0.30
	var wrist_b := -dyer_sw * stride * 0.30
	var arm_f_yaw := 0.0
	var arm_b_yaw := 0.0
	# the back carries the stride: pitched a little into it, shoulders turning against the hips
	var torso_pitch := -stride * 0.07 - (clampf(speed_abs * 0.006, 0.0, 0.05) if grounded_walk else 0.0)
	var torso_twist := -dyer_sw * stride * 0.16
	var head_nod := 0.0

	# Crouch-tuck: knees and hips fold, the back rounds forward, elbows come in to the ribs
	if _crouch > 0.001:
		hip_f += 0.55 * _crouch
		hip_b += 0.55 * _crouch
		knee_f -= 1.10 * _crouch
		knee_b -= 1.10 * _crouch
		torso_pitch -= 0.24 * _crouch
		arm_f -= 0.10 * _crouch
		arm_b -= 0.14 * _crouch
		elbow_f += 0.80 * _crouch
		elbow_b += 0.85 * _crouch
		head_nod += 0.10 * _crouch
	# Low tuck: the baseball slide (lead leg out, trailing leg folded) or the tunnel crawl
	if _tuck > 0.001:
		if sliding:
			hip_f = lerpf(hip_f, 1.30, _tuck)
			knee_f = lerpf(knee_f, -0.40, _tuck)
			hip_b = lerpf(hip_b, 0.95, _tuck)
			knee_b = lerpf(knee_b, -2.05, _tuck)
			torso_pitch = lerpf(torso_pitch, -0.20, _tuck)
			arm_f = lerpf(arm_f, 0.55, _tuck)
			arm_b = lerpf(arm_b, -0.58, _tuck)
			elbow_b = lerpf(elbow_b, 0.35, _tuck)
		else:
			var crawl := dyer_sw * 0.16 * (1.0 if moving else 0.0)
			hip_f = lerpf(hip_f, 1.25 + crawl, _tuck)
			hip_b = lerpf(hip_b, 1.25 - crawl, _tuck)
			knee_f = lerpf(knee_f, -2.15, _tuck)
			knee_b = lerpf(knee_b, -2.15, _tuck)
			torso_pitch = lerpf(torso_pitch, -0.55, _tuck)
			arm_f = lerpf(arm_f, 0.75 - crawl, _tuck)
			arm_b = lerpf(arm_b, 0.75 + crawl, _tuck)
			elbow_f = lerpf(elbow_f, 1.05, _tuck)
			elbow_b = lerpf(elbow_b, 1.05, _tuck)
			head_nod += 0.35 * _tuck

	if mantling:
		var m_prog := 1.0 - clampf(GameState.mantle_timer / maxf(0.05, GameState.mantle_dur), 0.0, 1.0)
		limb_rate = clampf(delta * 26.0, 0.0, 1.0)
		arm_f_rate = clampf(delta * 28.0, 0.0, 1.0)
		hip_f = lerpf(0.85, 0.15, m_prog)
		hip_b = lerpf(-0.45, -0.10, m_prog)
		knee_f = lerpf(-1.25, -0.20, m_prog)
		knee_b = -0.50
		arm_b = lerpf(0.95, 0.10, m_prog)
		arm_f = lerpf(1.32, 0.24, m_prog)
		elbow_f = lerpf(0.75, 0.10, m_prog)
		elbow_b = lerpf(0.85, 0.20, m_prog)
		torso_pitch = lerpf(-0.22, 0.0, m_prog)
	elif airborne:
		var rise := clampf(GameState.player_vy / 8.0, -1.0, 1.0)
		hip_f = 0.58 + rise * 0.18
		hip_b = -0.42 - rise * 0.14
		knee_f = -0.85
		knee_b = -0.35 - maxf(0.0, -rise) * 0.30
		arm_b = -0.35 + rise * 0.35
		arm_f = 0.42 + clampf(GameState.player_vy * 0.04, -0.25, 0.30)
		elbow_f = 0.45
		elbow_b = 0.55
		torso_pitch = -0.06 + rise * 0.05

	# The near arm: ice-axe swing, aimed throw, camera, raised lantern, or the Professor's reach
	if mantling:
		pass
	elif swinging:
		# wind up over the shoulder, then the weight of the head brings it down and through
		var prog := 1.0 - clampf(GameState.swing_timer / 0.2, 0.0, 1.0)
		var strike := clampf((prog - 0.22) / 0.78, 0.0, 1.0)
		arm_f = lerpf(1.85, 2.35, prog / 0.22) if prog < 0.22 else lerpf(2.35, 0.18, pow(strike, 1.5))
		elbow_f = lerpf(1.15, 0.12, strike)
		wrist_f = lerpf(-0.40, 0.32, strike)
		arm_b = lerpf(0.10, -0.55, strike)
		elbow_b = 0.55
		torso_twist = lerpf(0.20, -0.18, strike)
		torso_pitch += lerpf(0.06, -0.20, strike)
		arm_f_rate = clampf(delta * 34.0, 0.0, 1.0)
	elif _swing_follow > 0.0:
		arm_f = 0.10
		elbow_f = 0.22
		wrist_f = 0.20
		torso_pitch -= 0.10
	elif GameState.aim_active:
		var aim_pitch := clampf(atan2(GameState.aim_vy, maxf(1.5, absf(GameState.aim_vx))), -0.25, 1.25)
		arm_f = 0.55 + aim_pitch * 0.65
		elbow_f = 0.10
		arm_b = -0.28
		torso_twist = -0.12
		arm_f_rate = clampf(delta * 20.0, 0.0, 1.0)
	elif GameState.throw_timer > 0.0:
		arm_f = 0.96
		elbow_f = 0.10
		arm_b = -0.30
		torso_twist = 0.14
		torso_pitch -= 0.06
		arm_f_rate = clampf(delta * 24.0, 0.0, 1.0)
	elif is_professor and interacting:
		var reach := sin(clampf(1.0 - _interact_timer / INTERACT_ANIM_SEC, 0.0, 1.0) * PI)
		arm_f = 0.30 + reach * 0.95
		elbow_f = 0.35 + reach * 0.55
		wrist_f = -0.20 * reach
		torso_pitch -= 0.10
		arm_f_rate = clampf(delta * 22.0, 0.0, 1.0)
	else:
		# lantern lifted in the near hand: upper arm forward, forearm up, the light held out ahead of him
		arm_f = lerpf(arm_f, 0.80, _lantern_raise)
		elbow_f = lerpf(elbow_f, 0.85, _lantern_raise)
		wrist_f = lerpf(wrist_f, -0.15, _lantern_raise)
		torso_twist += 0.10 * _lantern_raise
		head_nod -= 0.04 * _lantern_raise
	# Camera aim: both hands bring Pickman's Lens up off the chest and he looks down into the finder
	if _camera_aim > 0.001 and not mantling and not swinging:
		arm_f = lerpf(arm_f, 0.15, _camera_aim)
		arm_b = lerpf(arm_b, 0.15, _camera_aim)
		elbow_f = lerpf(elbow_f, 1.60, _camera_aim)
		elbow_b = lerpf(elbow_b, 1.60, _camera_aim)
		arm_f_yaw = 0.55 * _camera_aim
		arm_b_yaw = -0.55 * _camera_aim
		wrist_f = lerpf(wrist_f, 0.25, _camera_aim)
		wrist_b = lerpf(wrist_b, 0.25, _camera_aim)
		torso_pitch -= 0.05 * _camera_aim
		head_nod -= 0.14 * _camera_aim
		arm_f_rate = clampf(delta * 22.0, 0.0, 1.0)

	_lerp_joint_z(_dyer_joints, "Rig_HipFront", hip_f, limb_rate)
	_lerp_joint_z(_dyer_joints, "Rig_HipBack", hip_b, limb_rate)
	_lerp_joint_z(_dyer_joints, "Rig_KneeFront", knee_f, limb_rate)
	_lerp_joint_z(_dyer_joints, "Rig_KneeBack", knee_b, limb_rate)
	_lerp_joint_z(_dyer_joints, "Rig_ArmFront", arm_f, arm_f_rate)
	_lerp_joint_z(_dyer_joints, "Rig_ArmBack", arm_b, limb_rate)
	_lerp_joint_y(_dyer_joints, "Rig_ArmFront", arm_f_yaw, arm_f_rate)
	_lerp_joint_y(_dyer_joints, "Rig_ArmBack", arm_b_yaw, limb_rate)
	_lerp_joint_z(_dyer_joints, "Rig_ElbowFront", elbow_f, arm_f_rate)
	_lerp_joint_z(_dyer_joints, "Rig_ElbowBack", elbow_b, limb_rate)
	_lerp_joint_z(_dyer_joints, "Rig_HandFront", wrist_f, arm_f_rate)
	_lerp_joint_z(_dyer_joints, "Rig_HandBack", wrist_b, limb_rate)

	# Breathing chest, shoulder counter-twist and the pitch of the back
	if _dyer_joints.has("Rig_Torso") and is_instance_valid(_dyer_joints["Rig_Torso"]):
		var torso_j := _dyer_joints["Rig_Torso"] as Node3D
		torso_j.scale = Vector3(1.0 + breath * 0.012, 1.0 + breath * 0.008, 1.0 + breath * 0.012)
		torso_j.rotation.y = lerpf(torso_j.rotation.y, torso_twist, anim_rate)
		torso_j.rotation.z = lerpf(torso_j.rotation.z, torso_pitch, anim_rate)
		torso_j.rotation.x = lerpf(torso_j.rotation.x, (0.028 + sin(_time * 0.42) * 0.010) * at_ease, clampf(delta * 3.0, 0.0, 1.0))

	# The overcoat's skirt swings on its own joints: the fronts ride up over the leading thigh,
	# the back falls away behind the trailing one and streams a little when he moves
	var skirt_flow := clampf(speed_abs * 0.022, 0.0, 0.20) if grounded_walk else 0.0
	_lerp_joint_z(_dyer_joints, "Rig_CoatFront", clampf(maxf(hip_f, hip_b), -0.02, 1.3) * 0.80 + sin(_time * 1.3) * 0.008, clampf(delta * 12.0, 0.0, 1.0))
	_lerp_joint_z(_dyer_joints, "Rig_CoatBack", minf(minf(hip_f, hip_b), 0.0) * 0.80 - skirt_flow - (clampf(GameState.player_vy * 0.03, 0.0, 0.35) if airborne else 0.0), clampf(delta * 9.0, 0.0, 1.0))
	# The parka's scarf tail lifts off his chest in a gust or a fall and flutters as it goes
	var tail_wind := GameState.gust_intensity * 0.55 + (clampf(-GameState.player_vy * 0.05, 0.0, 0.6) if airborne else 0.0) + clampf(speed_abs * 0.012, 0.0, 0.10)
	_lerp_joint_z(_dyer_joints, "Rig_ScarfTail", tail_wind * (0.75 + 0.25 * sin(_time * 6.1)) + 0.02 * sin(_time * 2.2), clampf(delta * 8.0, 0.0, 1.0))
	_lerp_joint_x(_dyer_joints, "Rig_ScarfTail", sin(_time * 4.3 + _walk_cycle) * (0.04 + tail_wind * 0.30), clampf(delta * 8.0, 0.0, 1.0))

	# The head idles, turns in with the reach, or glances at whatever is near enough to use
	var head_yaw := sin(_time * 0.55) * 0.12 * (0.0 if moving else 1.0)
	if is_professor:
		if interacting:
			head_yaw = 0.30
		professor_glance_id = ""
		if not interacting and GameState.chapter == 0:
			var near: Dictionary = GameState.get_nearest_hotspot(GLANCE_REACH)
			if not near.is_empty():
				professor_glance_id = String(near.get("id", near.get("kind", "?")))
				head_yaw = glance_yaw(float(near["x"]) - GameState.player_x, GLANCE_PROP_Z - dyer_root.position.z, dyer_mesh.rotation.y) * (0.55 if moving else 1.0)
	else:
		head_yaw *= 0.6
	_lerp_joint_y(_dyer_joints, "Rig_Head", head_yaw, clampf(delta * 6.0, 0.0, 1.0))

	# Physical swinging brass belt lantern, carried up in the near hand when it is raised
	var lantern_swing := -clampf(GameState.player_vx * float(GameState.player_dir) * 0.052, -0.42, 0.42)
	if moving and not airborne:
		lantern_swing += sin(_walk_cycle * 2.0) * 0.14
	elif airborne or mantling:
		lantern_swing += clampf(GameState.player_vy * 0.035, -0.28, 0.28)
	else:
		lantern_swing += sin(_time * 2.3) * 0.04
	_lerp_joint_z(_dyer_joints, "Rig_BeltLantern", lantern_swing * (1.0 - 0.5 * _lantern_raise), clampf(delta * 12.0, 0.0, 1.0))
	_lerp_joint_x(_dyer_joints, "Rig_BeltLantern", sin(_time * 1.9 + _walk_cycle) * 0.08, clampf(delta * 10.0, 0.0, 1.0))
	if _dyer_joints.has("Rig_BeltLantern") and is_instance_valid(_dyer_joints["Rig_BeltLantern"]):
		var lantern_j := _dyer_joints["Rig_BeltLantern"] as Node3D
		if _lantern_rest.has(lantern_j):
			var hook: Vector3 = _lantern_rest[lantern_j]
			var held := hook
			var hand_j := _dyer_joints.get("Rig_HandFront") as Node3D
			var holder := lantern_j.get_parent() as Node3D
			if _lantern_raise > 0.001 and hand_j != null and holder != null and hand_j.is_inside_tree():
				held = holder.global_transform.affine_inverse() * (hand_j.global_transform * LANTERN_GRIP)
			lantern_j.position = hook.lerp(held, _lantern_raise)

	var cam_pose_z := 0.54 if snapping else (sin(_walk_cycle) * 0.06 if moving else 0.0)
	_lerp_joint_z(_dyer_joints, "Rig_FieldCamera", cam_pose_z, clampf(delta * 22.0, 0.0, 1.0))

	# The head keeps level as the back pitches, and dips to the crawl, the aim and the finder
	var dyer_head_pitch := (-0.12 if (GameState.sneaking or sliding or GameState.in_low_tunnel) else 0.0) + sin(_time * 1.4) * 0.04 + breath * 0.010
	if GameState.aim_active:
		dyer_head_pitch = clampf(atan2(GameState.aim_vy, maxf(2.0, absf(GameState.aim_vx))) * 0.35, -0.15, 0.35)
	elif airborne:
		dyer_head_pitch += clampf(GameState.player_vy * 0.025, -0.18, 0.18)
	if GameState.echo > 65.0 or GameState.sanity < 35.0:
		dyer_head_pitch += 0.12
	dyer_head_pitch += head_nod - torso_pitch * 0.6
	_lerp_joint_z(_dyer_joints, "Rig_Head", dyer_head_pitch, clampf(delta * 10.0, 0.0, 1.0))

	# Rim light: warm brass indoors, glacial cyan in the open, dimmed when he is hiding
	var rim_target := rim_light_for(GameState.chapter, bool(GameState.get_current_zone().get("indoor", false)))
	_rim_color = _rim_color.lerp(rim_target, clampf(delta * 3.0, 0.0, 1.0))
	_rim_strength = lerpf(_rim_strength, RIM_STRENGTH * (0.25 if GameState.hidden_full else (0.55 if GameState.hidden else 1.0)), clampf(delta * 5.0, 0.0, 1.0))
	if _dyer_rim_mat:
		_dyer_rim_mat.set_shader_parameter("rim_color", Vector3(_rim_color.r, _rim_color.g, _rim_color.b))
		_dyer_rim_mat.set_shader_parameter("rim_strength", _rim_strength)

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
	var lamp_active := GameState.chapter != 0 and GameState.lamp_on and GameState.battery > 0.0
	var emergency_filament := GameState.chapter != 0 and GameState.lamp_on and GameState.battery <= 0.0
	dyer_lamp.visible = lamp_active or emergency_filament
	dyer_lamp.light_energy = (14.0 * lamp_mul) if lamp_active else (14.0 * 0.15)
	if dyer_lamp_cone:
		dyer_lamp_cone.visible = lamp_active or emergency_filament
		if _lamp_cone_mat:
			_lamp_cone_mat.set_shader_parameter("beam_energy", (0.265 * lamp_mul) if lamp_active else (0.265 * 0.15))
	var lamp_y := 1.02 if (sliding or GameState.in_low_tunnel) else (1.30 if GameState.sneaking else 1.56 + bob * 0.6)
	var lamp_pitch := -6.0 + clampf(GameState.player_vy * 1.6, -12.0, 12.0) + (sin(_walk_cycle * 2.0) * 1.4 if (moving and not airborne) else 0.0)
	dyer_lamp.position = Vector3(0.28 * float(GameState.player_dir), lamp_y, 0.18)
	dyer_lamp.rotation_degrees = Vector3(lamp_pitch, -90.0 if GameState.player_dir >= 0 else 90.0, 0.0)
	dyer_halo.light_energy = (1.25 * lamp_mul) if lamp_active else (0.16 if GameState.hidden_full else 0.42)

	# Warm antique brass belt storm-lantern OmniLight3D synced to hip (dims cleanly in stealth)
	if dyer_belt_lantern:
		var lantern_at := Vector3(-0.22 * float(GameState.player_dir), 0.65 if (sliding or GameState.in_low_tunnel) else 0.96 + bob * 0.5, 0.36)
		# raised, the light goes up and out ahead of him with the lantern
		dyer_belt_lantern.position = lantern_at.lerp(Vector3(0.42 * float(GameState.player_dir), 1.32, 0.36), _lantern_raise)
		if GameState.hidden_full:
			dyer_belt_lantern.light_energy = 0.18
		elif GameState.hidden:
			dyer_belt_lantern.light_energy = 0.85
		else:
			dyer_belt_lantern.light_energy = (2.4 + sin(_time * 9.5) * 0.22) * (0.85 + 0.15 * lamp_mul) * (1.0 + 0.45 * _lantern_raise)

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

	# Awakened Elder Thing: articulated membranous wingbeats, star-head tracking, & predator clash
	if not elder_node.is_empty() and is_instance_valid(elder_node.get("node")):
		var et_n := elder_node["node"] as Node3D
		var et_y: float = float(elder_node.get("y", 0.0))
		var et_alert: float = float(elder_node.get("alert", 0.0))
		var et_clash: float = float(elder_node.get("clash_timer", 0.0))
		var flying := et_y > 0.12 or et_alert > 0.30 or et_clash > 0.0
		var wing_rate := 14.5 if et_clash > 0.0 else (10.8 if flying else 2.2)
		var w_phase: float = float(elder_node.get("wing_phase", 0.0)) + delta * wing_rate
		elder_node["wing_phase"] = w_phase
		var hover_bob := sin(w_phase) * (0.11 if flying else 0.02)
		et_n.position = Vector3(float(elder_node["x"]), et_y + hover_bob, -0.45)

		if elder_node.has("joints"):
			var ej: Dictionary = elder_node["joints"]
			var flap_y := sin(w_phase) * (0.62 if flying else 0.14)
			var flap_z := cos(w_phase) * (0.28 if flying else 0.05)
			_lerp_joint_y(ej, "Rig_WingLeft", flap_y, clampf(delta * 18.0, 0.0, 1.0))
			_lerp_joint_y(ej, "Rig_WingRight", -flap_y, clampf(delta * 18.0, 0.0, 1.0))
			_lerp_joint_z(ej, "Rig_WingLeft", flap_z, clampf(delta * 16.0, 0.0, 1.0))
			_lerp_joint_z(ej, "Rig_WingRight", -flap_z, clampf(delta * 16.0, 0.0, 1.0))
			var star_pitch := sin(_time * 2.4) * 0.15 + (0.28 if et_clash > 0.0 else (0.16 if et_alert > 0.2 else 0.0))
			_lerp_joint_z(ej, "Rig_HeadStar", star_pitch, clampf(delta * 10.0, 0.0, 1.0))
			_lerp_joint_y(ej, "Rig_HeadStar", _time * (1.8 if et_clash > 0.0 else 0.45), clampf(delta * 6.0, 0.0, 1.0))
			var tent_sway := -0.32 if flying else sin(_time * 1.8) * 0.08
			_lerp_joint_z(ej, "Rig_Tentacles", tent_sway, clampf(delta * 10.0, 0.0, 1.0))
			# Fan wings: folded down the flanks at rest; in flight each rib swings up and apart
			var wing_open: float = lerpf(float(elder_node.get("wing_open", 0.0)), 1.0 if flying else 0.0, clampf(delta * 4.0, 0.0, 1.0))
			elder_node["wing_open"] = wing_open
			for r_i in range(ELDER_WING_RIBS):
				var rib_turn := wing_open * (ELDER_WING_RAISE + float(r_i) * ELDER_WING_FAN + sin(w_phase - float(r_i) * 0.5) * 0.06)
				_lerp_joint_z(ej, "Rig_WingLeftRib_%d" % r_i, -rib_turn, 1.0)
				_lerp_joint_z(ej, "Rig_WingRightRib_%d" % r_i, rib_turn, 1.0)
		if elder_node.has("glow") and is_instance_valid(elder_node["glow"]):
			var eg := elder_node["glow"] as OmniLight3D
			eg.light_color = Color(0.76, 0.44, 1.0) if et_clash > 0.0 else Color(0.42, 0.88, 0.94)
			eg.light_energy = 3.6 if et_clash > 0.0 else (1.75 if flying else 0.85)

	# Living Shoggoth: protoplasmic breathing, tracking crimson eye-clusters, & reaching pseudopod pivots
	var lashing := GameState.shoggoth_lash_windup > 0.0 or GameState.shoggoth_lash_active > 0.0
	var show_shog := GameState.chapter in [1, 2, 3, 4] and (GameState.chapter >= 2 or GameState.player_x > GameState.ruins_start_x - 10.0 or GameState.shoggoth_flash > 0.05 or GameState.escape_active or GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_windup > 0.0 or lashing)
	shoggoth_root.visible = show_shog
	shoggoth_root.position = Vector3(GameState.shoggoth_x, 0.0, 0.05)
	if GameState.shoggoth_windup > 0.0 or GameState.shoggoth_lash_windup > 0.0:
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
		shoggoth_glow.light_energy = 5.6 if (GameState.shoggoth_stun > 0.0 or GameState.escape_active or GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_state in ["HUNT", "LUNGE"] or lashing) else 2.4

	# Articulated tracking crimson eye-clusters & reaching pseudopods orienting toward Dyer
	var tracking_dyer := (not GameState.hidden_full) and (GameState.shoggoth_state in ["HUNT", "WINDUP", "LUNGE"] or GameState.escape_active or lashing)
	var shog_target_z := clampf(GameState.player_z * 0.55, -0.9, 0.9) if tracking_dyer else -0.25
	shoggoth_root.position.z = lerpf(shoggoth_root.position.z, shog_target_z, clampf(delta * (4.5 if tracking_dyer else 1.8), 0.0, 1.0))
	var dx_dyer := GameState.player_x - GameState.shoggoth_x
	var dy_dyer := (GameState.player_y + 1.15) - 1.45
	var target_eye_yaw := 0.0
	var target_eye_pitch := 0.0
	if lashing:
		target_eye_yaw = clampf(atan2(GameState.shoggoth_lash_x - GameState.shoggoth_x, 2.0), -0.85, 0.85)
		target_eye_pitch = -0.78
	elif tracking_dyer:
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
		var jitter_y := sin(_time * 19.0 + float(c_i) * 2.1) * (0.06 if (GameState.shoggoth_windup > 0.0 or lashing) else 0.015)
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
		if GameState.shoggoth_lash_active > 0.0 and p_i in [0, 2, 4, 5]:
			target_pz = -side_sgn * 1.18 + sin(_time * 32.0 + float(p_i)) * 0.08
		elif GameState.shoggoth_lash_windup > 0.0 and p_i in [0, 2, 4, 5]:
			target_pz = -side_sgn * 0.72 + sin(_time * 38.0 + float(p_i)) * 0.10
		elif GameState.shoggoth_state == "WINDUP":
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
		# the two joints beyond the root: a wave runs out along the pseudopod so it lashes like a whip
		var whip := 0.44 if (lashing or GameState.shoggoth_state in ["WINDUP", "LUNGE"]) else (0.28 if tracking_dyer else 0.15)
		var whip_t := _time * (9.0 if (tracking_dyer or lashing) else 3.4) + float(p_i) * 1.35
		_lerp_joint_z(_shoggoth_joints, "Rig_PseudopodMid_%d" % p_i, side_sgn * sin(whip_t - 0.9) * whip, clampf(delta * 12.0, 0.0, 1.0))
		_lerp_joint_z(_shoggoth_joints, "Rig_PseudopodTip_%d" % p_i, side_sgn * sin(whip_t - 1.8) * whip * 1.5, clampf(delta * 12.0, 0.0, 1.0))

	# Body segments heave out of step, and the film bubbles swell until they burst
	_shog_heave += delta * (9.0 if GameState.shoggoth_stun > 0.0 else (5.2 if (tracking_dyer or lashing) else 2.3))
	for s_i in range(SHOGGOTH_SEGMENTS):
		var seg: Node3D = _shoggoth_joints.get("Rig_Segment_%d" % s_i) as Node3D
		if seg != null:
			var swell := sin(_shog_heave + float(s_i) * 1.9) * 0.07
			seg.scale = Vector3(1.0 + swell, 1.0 - swell * 0.6, 1.0 + swell)
	for b_i in range(SHOGGOTH_BUBBLES):
		var bub: Node3D = _shoggoth_joints.get("Rig_Bubble_%d" % b_i) as Node3D
		if bub != null:
			var grow := fposmod(_shog_heave * (0.16 + float(b_i) * 0.021) + float(b_i) * 0.37, 1.0)
			var b_scale := (0.35 + 0.95 * sqrt(grow / 0.9)) if grow < 0.9 else lerpf(1.30, 0.35, (grow - 0.9) / 0.1)
			bub.scale = Vector3(b_scale, b_scale, b_scale)

	# Vertical Catwalk Lash warning ring & erupting tar pseudopod column
	if shoggoth_lash_reticle and shoggoth_lash_spike:
		shoggoth_lash_reticle.visible = lashing and show_shog
		shoggoth_lash_spike.visible = lashing and show_shog
		if lashing and show_shog:
			var r_pulse := 0.85 + absf(sin(_time * 18.0)) * 0.28
			shoggoth_lash_reticle.position = Vector3(GameState.shoggoth_lash_x, GameState.shoggoth_lash_y + 0.05, 0.22)
			shoggoth_lash_reticle.scale = Vector3(r_pulse, 1.0, r_pulse)
			if GameState.shoggoth_lash_active > 0.0:
				var h_scale := clampf((GameState.shoggoth_lash_y + 1.15) / 3.4, 0.45, 1.35)
				shoggoth_lash_spike.scale = Vector3(1.0, h_scale, 1.0)
				shoggoth_lash_spike.position = Vector3(GameState.shoggoth_lash_x, (3.4 * h_scale) * 0.5, 0.16)
			else:
				var w_prog := 1.0 - clampf(GameState.shoggoth_lash_windup / 0.85, 0.0, 1.0)
				var pre_scale := lerpf(0.18, 0.52, w_prog)
				shoggoth_lash_spike.scale = Vector3(0.85, pre_scale, 0.85)
				shoggoth_lash_spike.position = Vector3(lerpf(GameState.shoggoth_x, GameState.shoggoth_lash_x, w_prog), (3.4 * pre_scale) * 0.5, 0.16)

	shoggoth_sonar_ring.visible = GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_windup > 0.0
	if shoggoth_sonar_ring.visible:
		var pulse_s := 0.85 + fmod(_time * (4.0 if GameState.shoggoth_windup > 0.0 else 2.2), 1.4)
		shoggoth_sonar_ring.scale = Vector3(pulse_s, pulse_s, pulse_s)

	# Fade 1931 Folding Bellows Camera Magnesium Flash bursts
	for i in range(camera_flashes.size() - 1, -1, -1):
		var cf: Dictionary = camera_flashes[i]
		cf["life"] = float(cf["life"]) - delta
		var cfn: Node3D = cf["node"]
		if float(cf["life"]) <= 0.0 or not is_instance_valid(cfn):
			if is_instance_valid(cfn):
				cfn.queue_free()
			camera_flashes.remove_at(i)
			continue
		var c_prog := clampf(float(cf["life"]) / float(cf["max_life"]), 0.0, 1.0)
		var cmat: ShaderMaterial = cf["mat"]
		var cfl: OmniLight3D = cf["light"]
		if cmat:
			cmat.set_shader_parameter("flash_energy", c_prog * 0.36)
		if is_instance_valid(cfl):
			cfl.light_energy = c_prog * 6.8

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
			var depth_cam := GameState.player_z * (0.42 if GameState.chapter == 0 else 0.34)
			target_cam_z = 11.4 + depth_cam + clampf(speed_abs * 0.04, 0.0, 0.32)
			target_fov = 38.0 + clampf(speed_abs * 0.22, 0.0, 1.8)
		target_roll = 0.0 if (GameState.chapter == 0 or GameState.fx_camera_roll_lock) else clampf(-GameState.player_vx * 0.14, -1.25, 1.25)

	_cam_x = lerpf(_cam_x, target_cam_x, clampf(delta * 6.5, 0.0, 1.0))
	_cam_y = lerpf(_cam_y, target_cam_y, clampf(delta * 7.5, 0.0, 1.0))
	_cam_z = lerpf(_cam_z, target_cam_z, clampf(delta * 5.0, 0.0, 1.0))
	_cam_fov = lerpf(_cam_fov, target_fov, clampf(delta * 7.0, 0.0, 1.0))
	_cam_roll = lerpf(_cam_roll, target_roll, clampf(delta * 8.0, 0.0, 1.0))
	var do_shake := GameState.fx_screen_shake and GameState.shake > 0.01
	var sx := (randf() - 0.5) * GameState.shake * 0.45 if do_shake else 0.0
	var sy := (randf() - 0.5) * GameState.shake * 0.32 if do_shake else 0.0
	camera.position = Vector3(_cam_x + sx, _cam_y + sy, _cam_z)
	camera.fov = _cam_fov
	camera.rotation_degrees = Vector3(-6.0, 0.0, _cam_roll)


## Put the camera straight onto the Professor (used when a door leads to another room).
func snap_camera() -> void:
	_cam_x = clampf(GameState.player_x + float(GameState.player_dir) * 1.15, 7.2, maxf(7.2, GameState.world_len - 7.2))
	_cam_y = 2.55
	if is_instance_valid(camera):
		camera.position = Vector3(_cam_x, _cam_y, _cam_z)


const MAX_DEBRIS_CHUNKS := 48
var _debris_mesh: BoxMesh = null
var _debris_mats: Dictionary = {}


func spawn_debris(wx: float, wy: float, color: Color, count: int = 8) -> void:
	if not is_instance_valid(dynamic_root):
		return
	if _debris_mesh == null:
		_debris_mesh = BoxMesh.new()
		_debris_mesh.size = Vector3(1.0, 1.0, 1.0)
	var col_key := color.to_html(false)
	var mat: StandardMaterial3D = _debris_mats.get(col_key, null)
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.72
		_debris_mats[col_key] = mat
	var allowed := mini(count, maxi(0, MAX_DEBRIS_CHUNKS - debris_chunks.size()))
	for _i in range(allowed):
		var mi := MeshInstance3D.new()
		mi.mesh = _debris_mesh
		mi.material_override = mat
		mi.scale = Vector3(randf_range(0.12, 0.26), randf_range(0.08, 0.22), randf_range(0.10, 0.20))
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
