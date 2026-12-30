extends Node3D
class_name Actors3D

## Emitted after rebuild_creatures() has emptied and refilled the dynamic root.
signal creatures_rebuilt

var camera: Camera3D
var depth_outline_quad: MeshInstance3D
var _depth_outline_mat: ShaderMaterial
var dyer_root: Node3D
var dyer_mesh: Node3D
var dyer_parka_rig: Node3D
var dyer_professor_rig: Node3D
var dyer_rpg_rig: Node3D
var dyer_rpg_skeleton: Skeleton3D
var dyer_rpg_anim: AnimationPlayer
var _dyer_rpg_cur_anim: String = ""
var _dyer_rpg_room_id: String = "study"
var _dyer_rpg_foot_l_idx: int = -1
var _dyer_rpg_foot_r_idx: int = -1
var _dyer_shoe_shadow_l: MeshInstance3D
var _dyer_shoe_shadow_r: MeshInstance3D
## Soft shadow under the Professor's shoes in Chapter 0.
var campus_contact_shadow: MeshInstance3D
## Id of the hotspot the Professor's head is turned toward ("" when he is looking at nothing).
var professor_glance_id: String = ""
var dyer_lamp: SpotLight3D
var dyer_lamp_cone: MeshInstance3D
var dyer_halo: OmniLight3D
var dyer_belt_lantern: OmniLight3D
var dyer_rim: OmniLight3D
var dyer_lamp_lens: MeshInstance3D
var dyer_breath: CPUParticles3D

var shoggoth_root: Node3D
var shoggoth_mesh: Node3D
var shoggoth_glow: OmniLight3D
var shoggoth_sonar_ring: MeshInstance3D
var shoggoth_lash_reticle: MeshInstance3D
var shoggoth_lash_spike: MeshInstance3D
var shoggoth_lunge_telegraph: MeshInstance3D
var shoggoth_stun_ring: MeshInstance3D
var elder_pipe_ring: MeshInstance3D
var stregoicavar_shadow_band: MeshInstance3D
var innsmouth_tide_plane: MeshInstance3D
var hyperborea_mirage_nodes: Array[MeshInstance3D] = []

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
var slash_arcs: Array[Dictionary] = []
var sonic_pulses: Array[Dictionary] = []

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
var _dyer_rim_mat: ShaderMaterial
## Render layer used only by Dyer's own meshes (layer 11), and the stencil value that marks his pixels.
const DYER_LIGHT_LAYER := 1 << 10
const DYER_STENCIL_REF := 1
const DYER_KEY_ENERGY := 3.4
const ALL_LIGHT_LAYERS := 0xFFFFF
## Soft front light that touches only Dyer, so his face and coat read clearly in every chapter.
var dyer_key: OmniLight3D
var _dyer_accent_mat: StandardMaterial3D
var _dyer_occluded: bool = false
var _dyer_rim_strength: float = 0.0
var _dyer_joints: Dictionary = {}
var _parka_joints: Dictionary = {}
var _professor_joints: Dictionary = {}
var _shoggoth_joints: Dictionary = {}
var _shoggoth_eye_nodes: Array[Node3D] = []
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
var _interp_ready: bool = false
var _prev_dyer_pos: Vector3 = Vector3.ZERO
var _curr_dyer_pos: Vector3 = Vector3.ZERO
var _prev_cam_pos: Vector3 = Vector3(6.2, 2.55, 11.4)
var _curr_cam_pos: Vector3 = Vector3(6.2, 2.55, 11.4)
var _prev_cam_fov: float = 38.0
var _curr_cam_fov: float = 38.0
var _prev_cam_roll: float = 0.0
var _curr_cam_roll: float = 0.0
var _prev_shog_pos: Vector3 = Vector3.ZERO
var _curr_shog_pos: Vector3 = Vector3.ZERO
var _dyer_z_sim: float = 0.0
var _shog_z_sim: float = 0.05
var rpg_fixed_camera_active: bool = false
var _rpg_cam_pos: Vector3 = Vector3.ZERO
var _rpg_cam_look_at: Vector3 = Vector3.ZERO
var _rpg_cam_fov: float = 44.0
var _rpg_cam_target_pos: Vector3 = Vector3.ZERO
var _rpg_cam_target_look_at: Vector3 = Vector3.ZERO
var _rpg_cam_target_fov: float = 44.0
var _prev_rpg_cam_pos: Vector3 = Vector3.ZERO
var _prev_rpg_cam_look_at: Vector3 = Vector3.ZERO
var _prev_rpg_cam_fov: float = 44.0
var rpg_look_target_active: bool = false
var _rpg_look_target: Vector3 = Vector3.ZERO
var rpg_speaker_mode: String = "" # "", "self" (Dyer speaking), or "other" (listening)


func _apply_rpg_scarf_mode(rpg_on: bool) -> void:
	if dyer_professor_rig != null and is_instance_valid(dyer_professor_rig):
		var scarf_root := dyer_professor_rig.find_child("ProfAccentScarf", true, false) as Node3D
		if scarf_root != null:
			scarf_root.visible = not rpg_on
		var back_trail := dyer_professor_rig.find_child("ProfAccentScarf_Trail", true, false) as Node3D
		if back_trail != null:
			back_trail.visible = not rpg_on
		_apply_dyer_rim_overlay(dyer_professor_rig, null if rpg_on else _dyer_rim_mat)
		CampusRooms._enable_shadows_recursive(dyer_professor_rig, rpg_on)
	if campus_contact_shadow != null and is_instance_valid(campus_contact_shadow):
		var sm := campus_contact_shadow.mesh as PlaneMesh
		if sm != null:
			sm.size = Vector2(0.98, 0.72) if rpg_on else Vector2(0.86, 0.50)
			if sm.material is StandardMaterial3D:
				(sm.material as StandardMaterial3D).albedo_color = Color(0.0, 0.0, 0.0, 0.84 if rpg_on else 0.62)
	if _dyer_accent_mat != null:
		if rpg_on:
			_dyer_accent_mat.albedo_color = Color(0.46, 0.17, 0.11)
			_dyer_accent_mat.emission_energy_multiplier = 0.0
		else:
			_dyer_accent_mat.albedo_color = Color(0.86, 0.36, 0.10)
			_dyer_accent_mat.emission_energy_multiplier = 0.30


func set_rpg_fixed_camera(enabled: bool, cam_pos: Vector3 = Vector3.ZERO, look_at_pt: Vector3 = Vector3.ZERO, fov_deg: float = 44.0) -> void:
	rpg_fixed_camera_active = enabled
	if not enabled:
		rpg_speaker_mode = ""
		if dyer_key != null:
			dyer_key.light_specular = 0.15
	_apply_rpg_scarf_mode(enabled)
	_sync_dyer_rpg_layers()
	sync_player_costume()
	_rpg_cam_pos = cam_pos
	_rpg_cam_look_at = look_at_pt
	_rpg_cam_fov = fov_deg
	_rpg_cam_target_pos = cam_pos
	_rpg_cam_target_look_at = look_at_pt
	_rpg_cam_target_fov = fov_deg
	_prev_rpg_cam_pos = cam_pos
	_prev_rpg_cam_look_at = look_at_pt
	_prev_rpg_cam_fov = fov_deg
	if enabled and is_instance_valid(camera):
		camera.position = cam_pos
		camera.fov = fov_deg
		camera.look_at(look_at_pt, Vector3.UP)
		_cam_x = cam_pos.x
		_cam_y = cam_pos.y
		_cam_z = cam_pos.z
		_cam_fov = fov_deg
		_prev_cam_pos = cam_pos
		_curr_cam_pos = cam_pos
		_prev_cam_fov = fov_deg
		_curr_cam_fov = fov_deg


func set_rpg_camera_target(cam_pos: Vector3, look_at_pt: Vector3, fov_deg: float = 44.0, instant: bool = false) -> void:
	_rpg_cam_target_pos = cam_pos
	_rpg_cam_target_look_at = look_at_pt
	_rpg_cam_target_fov = fov_deg
	if instant:
		_rpg_cam_pos = cam_pos
		_rpg_cam_look_at = look_at_pt
		_rpg_cam_fov = fov_deg
		_prev_rpg_cam_pos = cam_pos
		_prev_rpg_cam_look_at = look_at_pt
		_prev_rpg_cam_fov = fov_deg
		if rpg_fixed_camera_active and is_instance_valid(camera):
			camera.position = cam_pos
			camera.fov = fov_deg
			camera.look_at(look_at_pt, Vector3.UP)


func set_rpg_dyer_look_target(enabled: bool, target_world: Vector3 = Vector3.ZERO) -> void:
	rpg_look_target_active = enabled
	_rpg_look_target = target_world


func set_rpg_speaker_mode(mode: String) -> void:
	rpg_speaker_mode = mode


func set_rpg_room_id(room_id: String) -> void:
	_dyer_rpg_room_id = room_id if room_id != "" else "study"
	_sync_dyer_rpg_layers()


func _sync_dyer_rpg_layers() -> void:
	if dyer_rpg_rig == null or not is_instance_valid(dyer_rpg_rig):
		return
	CampusRooms._set_layers_recursive(dyer_rpg_rig, DYER_LIGHT_LAYER)


func set_depth_outline_lounge_mode(enabled: bool) -> void:
	if _depth_outline_mat == null:
		return
	if enabled:
		_depth_outline_mat.set_shader_parameter("depth_threshold", 0.36)
		_depth_outline_mat.set_shader_parameter("normal_threshold", 0.72)
		_depth_outline_mat.set_shader_parameter("depth_fade_start", 6.5)
		_depth_outline_mat.set_shader_parameter("depth_fade_end", 13.5)
		_depth_outline_mat.set_shader_parameter("ink_width", 1.25)
	else:
		_depth_outline_mat.set_shader_parameter("depth_threshold", 0.34)
		_depth_outline_mat.set_shader_parameter("normal_threshold", 0.52)
		_depth_outline_mat.set_shader_parameter("depth_fade_start", 12.2)
		_depth_outline_mat.set_shader_parameter("depth_fade_end", 25.5)
		_depth_outline_mat.set_shader_parameter("ink_width", 1.5)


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
	set_process(true)

	# Forward+ 3D depth + normal-buffer Mignola ink pass (only loaded on Forward+; gl_compatibility uses 2D Sobel)
	if is_forward_plus():
		# SMAA smooths the ink lines themselves; MSAA only smooths model edges
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
		depth_outline_quad = MeshInstance3D.new()
		depth_outline_quad.name = "ForwardPlusDepthOutline"
		var qm := QuadMesh.new()
		qm.size = Vector2(2.0, 2.0)
		qm.flip_faces = true
		var o_shader := load("res://assets/shaders/noir_depth_outline.gdshader") as Shader
		if o_shader:
			_depth_outline_mat = ShaderMaterial.new()
			_depth_outline_mat.shader = o_shader
			qm.material = _depth_outline_mat
		depth_outline_quad.mesh = qm
		depth_outline_quad.extra_cull_margin = 16384.0
		depth_outline_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		depth_outline_quad.ignore_occlusion_culling = true
		depth_outline_quad.visible = false
		camera.add_child(depth_outline_quad)

	_build_dyer()
	_build_shoggoth()

	GameState.echo_emitted.connect(spawn_echo_ring)


func is_forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


func set_depth_outline_strength(strength: float) -> void:
	if not is_instance_valid(depth_outline_quad):
		return
	var active := is_forward_plus() and strength > 0.001 and _depth_outline_mat != null
	depth_outline_quad.visible = active
	if _depth_outline_mat:
		_depth_outline_mat.set_shader_parameter("outline_strength", strength)


func update_depth_outline_focus(screen_uv: Vector2, dyer_depth: float, focus_strength: float) -> void:
	if _depth_outline_mat:
		_depth_outline_mat.set_shader_parameter("dyer_screen_uv", screen_uv)
		_depth_outline_mat.set_shader_parameter("dyer_depth", dyer_depth)
		_depth_outline_mat.set_shader_parameter("dyer_focus_strength", focus_strength)


func set_dyer_occluded(occluded: bool) -> void:
	_dyer_occluded = occluded


func get_dyer_rim_strength() -> float:
	return _dyer_rim_strength


## Gives every opaque part of a Dyer rig a clean, sharp finish:
##  - marks his pixels in the stencil buffer so noir_depth_outline.gdshader inks AROUND him, not over him
##  - puts him on his own light layer, so the lamps he carries light the room without bleaching him
##  - samples his cloth and leather with anisotropic filtering so it stays crisp at glancing angles
func _apply_dyer_clean_finish(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.layers = DYER_LIGHT_LAYER
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
				if mat == null or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					continue
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
				mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
				mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
				mat.stencil_reference = DYER_STENCIL_REF
	for child in node.get_children():
		_apply_dyer_clean_finish(child)


## Marks a companion or NPC rig in the no-ink stencil buffer (so Forward+ depth ink goes AROUND
## their silhouette instead of across their face and clothing), while leaving them on default
## world lighting layers (without Dyer's portrait key or pale rim) so Dyer stays the clearest figure.
static func apply_companion_clean_ink(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
				if mat == null or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					continue
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
				mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
				mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
				mat.stencil_reference = DYER_STENCIL_REF
	for child in node.get_children():
		apply_companion_clean_ink(child)


func _build_dyer_rim_material() -> ShaderMaterial:
	var smat := ShaderMaterial.new()
	var sh: Shader = load("res://assets/shaders/dyer_rim_silhouette.gdshader")
	if sh != null:
		smat.shader = sh
	smat.set_shader_parameter("rim_color", Color(0.99, 0.95, 0.84))
	smat.set_shader_parameter("rim_strength", 1.15)
	smat.set_shader_parameter("rim_power", 1.85)
	smat.set_shader_parameter("edge_inner", 0.18)
	smat.set_shader_parameter("edge_outer", 0.68)
	return smat


## Attaches Dyer's thin pale silhouette rim as material_overlay on opaque rig meshes
## without modifying base materials, textures, roughness, or surface_override_material.
func _apply_dyer_rim_overlay(node: Node, rim_mat: ShaderMaterial) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			if rim_mat == null:
				mi.material_overlay = null
			else:
				var is_glass := false
				for s in range(mi.mesh.get_surface_count()):
					var sm := mi.mesh.surface_get_material(s) as BaseMaterial3D
					if sm != null and (sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.resource_name in ["DyerLens", "ProfLens"]):
						is_glass = true
						break
				if not is_glass:
					mi.material_overlay = rim_mat
	for child in node.get_children():
		_apply_dyer_rim_overlay(child, rim_mat)


## Adds one small, consistent 1931 saffron-ochre wool scarf accent on Rig_Torso so
## Dyer separates cleanly by hue as well as brightness in teal, blue, violet, and dark wood scenes.
func _attach_dyer_warm_accent(joints: Dictionary, node_name: String, is_professor: bool) -> void:
	if not joints.has("Rig_Torso") or not is_instance_valid(joints["Rig_Torso"]):
		return
	var torso := joints["Rig_Torso"] as Node3D
	if torso.find_child(node_name, false, false) != null:
		return
	if _dyer_accent_mat == null:
		_dyer_accent_mat = StandardMaterial3D.new()
		_dyer_accent_mat.resource_name = "DyerWarmAccent"
		_dyer_accent_mat.albedo_color = Color(0.86, 0.36, 0.10)
		_dyer_accent_mat.roughness = 0.92
		_dyer_accent_mat.metallic = 0.0
		_dyer_accent_mat.metallic_specular = 0.08
		_dyer_accent_mat.emission_enabled = true
		_dyer_accent_mat.emission = Color(0.82, 0.30, 0.08)
		_dyer_accent_mat.emission_energy_multiplier = 0.30

	var holder := Node3D.new()
	holder.name = node_name
	torso.add_child(holder)

	# Collar wrap nestled cleanly inside shoulder width, clearly visible in profile
	var collar := MeshInstance3D.new()
	collar.name = node_name + "_Collar"
	var cm := TorusMesh.new()
	cm.inner_radius = 0.088 if is_professor else 0.114
	cm.outer_radius = 0.126 if is_professor else 0.162
	cm.rings = 16
	cm.ring_segments = 10
	cm.material = _dyer_accent_mat
	collar.mesh = cm
	collar.position = Vector3(0.015, 0.475 if is_professor else 0.475, 0.0)
	collar.rotation_degrees = Vector3(0.0, 0.0, -8.0)
	holder.add_child(collar)

	# Front chest drape nestled neatly against the coat lapel (smooth capsule cloth fold)
	var tail := MeshInstance3D.new()
	tail.name = node_name + "_Tail"
	var tm := CapsuleMesh.new()
	tm.radius = 0.036 if is_professor else 0.048
	tm.height = 0.24 if is_professor else 0.28
	tm.radial_segments = 12
	tm.rings = 4
	tm.material = _dyer_accent_mat
	tail.mesh = tm
	tail.scale = Vector3(0.68, 1.0, 1.45)
	tail.position = Vector3(0.106 if is_professor else 0.158, 0.355 if is_professor else 0.335, 0.0)
	tail.rotation_degrees = Vector3(0.0, 0.0, -10.0)
	holder.add_child(tail)

	# Short trailing scarf end tucked over the back of the collar
	var trail := MeshInstance3D.new()
	trail.name = node_name + "_Trail"
	var bm := CapsuleMesh.new()
	bm.radius = 0.034 if is_professor else 0.044
	bm.height = 0.20 if is_professor else 0.24
	bm.radial_segments = 12
	bm.rings = 4
	bm.material = _dyer_accent_mat
	trail.mesh = bm
	trail.scale = Vector3(0.68, 1.0, 1.40)
	trail.position = Vector3(-0.098 if is_professor else -0.148, 0.38 if is_professor else 0.365, 0.0)
	trail.rotation_degrees = Vector3(0.0, 0.0, 14.0)
	holder.add_child(trail)


func _collect_joints(node: Node, out: Dictionary) -> void:
	if node is Node3D and node.name.begins_with("Rig_"):
		out[node.name] = node
	for child in node.get_children():
		_collect_joints(child, out)


func is_ice_pick_visible() -> bool:
	if _dyer_joints.has("Rig_IcePick") and is_instance_valid(_dyer_joints["Rig_IcePick"]):
		return (_dyer_joints["Rig_IcePick"] as Node3D).visible
	return false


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


## The field figure for each expedition companion (GameState.equipped_companion).
const FIELD_COMPANION_RIGS := {
	"armitage": "res://assets/models/char_armitage_field.glb",
	"pabodie": "res://assets/models/char_pabodie_field.glb",
	"wilmarth": "res://assets/models/char_wilmarth_field.glb",
}


## Path of a companion's field model, or "" for "none" or anyone unknown.
static func field_companion_rig_path(companion_id: String) -> String:
	return String(FIELD_COMPANION_RIGS.get(companion_id, ""))


## A fresh copy of a companion's field figure (facing +x, feet on y = 0), or null if there is none.
func build_field_companion_rig(companion_id: String) -> Node3D:
	var path := field_companion_rig_path(companion_id)
	if path == "" or not ResourceLoader.exists(path):
		return null
	var rig := _load_glb(path)
	rig.name = "FieldCompanion_%s" % companion_id
	rig.set_meta("field_companion", companion_id)
	apply_companion_clean_ink(rig)
	return rig


func _build_professor_rig() -> Node3D:
	# 1931 Miskatonic History Professor: sculpted Blender rig (blender/build_professor.py) in tweed,
	# waistcoat, collar & tie, flannel slacks and oxfords, with hip/knee/shoulder/elbow/head joints.
	var rig := _load_glb("res://assets/models/char_professor.glb")
	rig.name = "ProfessorCostume"
	return rig


## Plays the professor's reach-and-inspect gesture (called when the player uses something).
func play_interact() -> void:
	_interact_timer = INTERACT_ANIM_SEC


func is_professor_rig_articulated() -> bool:
	for key in ["Rig_Torso", "Rig_Head", "Rig_HipFront", "Rig_HipBack", "Rig_KneeFront", "Rig_KneeBack", "Rig_ArmFront", "Rig_ArmBack", "Rig_ElbowFront", "Rig_ElbowBack"]:
		if not _professor_joints.has(key):
			return false
	return true


func sync_player_costume() -> void:
	var use_rpg_dyer := rpg_fixed_camera_active and dyer_rpg_rig != null and is_instance_valid(dyer_rpg_rig)
	var use_professor := GameState.chapter in [0, 4, 5, 6, 8]
	if GameState.equipped_outfit == "tweed_professor":
		use_professor = true
	elif GameState.equipped_outfit == "antarctic_parka":
		use_professor = false
	elif GameState.equipped_outfit in ["innsmouth_oilskin", "carpathian_cloak"]:
		use_professor = GameState.chapter not in [1, 2, 3, 7]
	if dyer_rpg_rig and is_instance_valid(dyer_rpg_rig):
		dyer_rpg_rig.visible = use_rpg_dyer
	if dyer_professor_rig and is_instance_valid(dyer_professor_rig):
		dyer_professor_rig.visible = (not use_rpg_dyer) and use_professor
	if dyer_parka_rig and is_instance_valid(dyer_parka_rig):
		dyer_parka_rig.visible = (not use_rpg_dyer) and (not use_professor)
	_dyer_joints = _professor_joints if (use_rpg_dyer or use_professor) else _parka_joints


## How far the Professor's head turns (radians, in the body's own frame) to look at something
## dx metres along the room and dz metres toward the back wall, given the way the body faces.
static func glance_yaw(dx: float, dz: float, body_yaw: float) -> float:
	return clampf(wrapf(atan2(-dz, dx) - body_yaw, -PI, PI), -GLANCE_MAX, GLANCE_MAX)


func _make_shoe_contact_shadow(sname: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = sname
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.32, 0.24)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = CampusTextures.soft_blob()
	mat.albedo_color = Color(0.0, 0.0, 0.0, 0.88)
	mat.disable_receive_shadows = true
	mat.render_priority = 2
	pm.material = mat
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


func _find_first_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch in node.get_children():
		var found := _find_first_skeleton(ch)
		if found != null:
			return found
	return null


func _find_first_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var found := _find_first_anim_player(ch)
		if found != null:
			return found
	return null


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

	# Soft dark contact shadows under EACH of Prof. Dyer's shoes in RPG rooms (tracked to foot_l / foot_r bones)
	_dyer_shoe_shadow_l = _make_shoe_contact_shadow("RpgDyerShoeShadow_L")
	_dyer_shoe_shadow_r = _make_shoe_contact_shadow("RpgDyerShoeShadow_R")

	dyer_mesh = Node3D.new()
	dyer_mesh.name = "DyerVisualRoot"
	dyer_root.add_child(dyer_mesh)

	_dyer_rim_mat = _build_dyer_rim_material()

	# Sculpted Blender rig (blender/build_dyer.py). It carries its own canvas, fur and leather textures,
	# so it is not given the generic cloth grit that would paint over them: only the shine is taken off.
	dyer_parka_rig = _load_glb("res://assets/models/char_dyer.glb")
	_soften_actor_sheen(dyer_parka_rig, 0.88, 0.14)
	_apply_dyer_rim_overlay(dyer_parka_rig, _dyer_rim_mat)
	_parka_joints.clear()
	_collect_joints(dyer_parka_rig, _parka_joints)
	_attach_dyer_warm_accent(_parka_joints, "DyerAccentScarf", false)
	_apply_dyer_clean_finish(dyer_parka_rig)
	dyer_mesh.add_child(dyer_parka_rig)

	dyer_professor_rig = _build_professor_rig()
	_apply_dyer_rim_overlay(dyer_professor_rig, _dyer_rim_mat)
	_professor_joints.clear()
	_collect_joints(dyer_professor_rig, _professor_joints)
	_attach_dyer_warm_accent(_professor_joints, "ProfAccentScarf", true)
	_apply_dyer_clean_finish(dyer_professor_rig)
	dyer_mesh.add_child(dyer_professor_rig)

	# Realistic MPFB2-based Prof. Dyer for all 3 Detective RPG rooms (zero white rim; real Skeleton3D + 5 animations)
	if ResourceLoader.exists("res://assets/models/char_dyer_rpg.glb"):
		dyer_rpg_rig = _load_glb("res://assets/models/char_dyer_rpg.glb")
		dyer_rpg_rig.name = "DyerRpgCostume"
		_apply_dyer_clean_finish(dyer_rpg_rig)
		_apply_dyer_rim_overlay(dyer_rpg_rig, null)
		CampusRooms._enable_shadows_recursive(dyer_rpg_rig, true)
		dyer_rpg_rig.visible = false
		dyer_mesh.add_child(dyer_rpg_rig)
		dyer_rpg_skeleton = _find_first_skeleton(dyer_rpg_rig)
		dyer_rpg_anim = _find_first_anim_player(dyer_rpg_rig)
		if dyer_rpg_skeleton != null:
			_dyer_rpg_foot_l_idx = dyer_rpg_skeleton.find_bone("foot_l")
			_dyer_rpg_foot_r_idx = dyer_rpg_skeleton.find_bone("foot_r")
		if dyer_rpg_anim != null:
			for loop_clip in ["idle", "walk", "listen", "talk"]:
				if dyer_rpg_anim.has_animation(loop_clip):
					var an := dyer_rpg_anim.get_animation(loop_clip)
					if an != null:
						an.loop_mode = Animation.LOOP_LINEAR
			if dyer_rpg_anim.has_animation("idle"):
				dyer_rpg_anim.play("idle")
				_dyer_rpg_cur_anim = "idle"

	sync_player_costume()
	if _dyer_joints.has("Rig_IcePick") and is_instance_valid(_dyer_joints["Rig_IcePick"]):
		(_dyer_joints["Rig_IcePick"] as Node3D).visible = GameState.has_pickaxe and GameState.chapter != 0

	# Tight, piercing 1931 carbide headlamp beam for brutal chiaroscuro contrast
	dyer_lamp = SpotLight3D.new()
	dyer_lamp.light_color = Color(0.95, 0.97, 1.0)
	dyer_lamp.light_energy = 14.0
	dyer_lamp.spot_range = 20.5
	dyer_lamp.spot_angle = 29.0
	dyer_lamp.spot_attenuation = 1.25
	dyer_lamp.light_volumetric_fog_energy = 0.0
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

	# Crisp cool rim fill so Dyer's silhouette reads cleanly against dark stone
	dyer_halo = OmniLight3D.new()
	dyer_halo.light_color = Color(0.84, 0.92, 1.0)
	dyer_halo.light_energy = 2.2
	dyer_halo.light_volumetric_fog_energy = 0.0
	dyer_halo.omni_range = 3.8
	dyer_halo.position = Vector3(0.0, 1.42, 0.72)
	dyer_root.add_child(dyer_halo)

	# Tight rear-shoulder separation rim (pale silver-ice edge behind hood, pack & coat)
	dyer_rim = OmniLight3D.new()
	dyer_rim.light_color = Color(0.86, 0.94, 1.0)
	dyer_rim.light_energy = 2.1
	dyer_rim.light_volumetric_fog_energy = 0.0
	dyer_rim.omni_range = 2.6
	dyer_rim.position = Vector3(0.0, 1.55, -0.58)
	dyer_root.add_child(dyer_rim)

	# Compact carbide headlamp lens glint mounted directly onto Dyer's parka brow cap
	dyer_lamp_lens = MeshInstance3D.new()
	dyer_lamp_lens.name = "HeadlampLensGlint"
	var l_mesh := SphereMesh.new()
	l_mesh.radius = 0.014
	l_mesh.height = 0.028
	l_mesh.radial_segments = 10
	l_mesh.rings = 6
	var l_mat := StandardMaterial3D.new()
	l_mat.albedo_color = Color(1.0, 0.96, 0.86)
	l_mat.emission_enabled = true
	l_mat.emission = Color(1.0, 0.94, 0.78)
	l_mat.emission_energy_multiplier = 1.15
	l_mat.roughness = 0.20
	l_mesh.material = l_mat
	dyer_lamp_lens.mesh = l_mesh
	dyer_lamp_lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dyer_lamp_lens.position = Vector3(0.055, 1.685, 0.0)
	dyer_root.add_child(dyer_lamp_lens)

	# Subtle Antarctic cold-breath vapor puffs (active outdoors in Ch. I & Ch. VII)
	dyer_breath = CPUParticles3D.new()
	dyer_breath.name = "ColdBreathVapor"
	dyer_breath.amount = 6
	dyer_breath.lifetime = 1.25
	dyer_breath.preprocess = 1.25
	dyer_breath.local_coords = false
	dyer_breath.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
	dyer_breath.direction = Vector3(0.65, 0.38, 0.0)
	dyer_breath.spread = 22.0
	dyer_breath.initial_velocity_min = 0.35
	dyer_breath.initial_velocity_max = 0.72
	dyer_breath.gravity = Vector3(0.0, 0.22, 0.0)
	dyer_breath.scale_amount_min = 0.55
	dyer_breath.scale_amount_max = 1.25
	var b_grad := Gradient.new()
	b_grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	b_grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0)])
	dyer_breath.color_ramp = b_grad
	var bq := QuadMesh.new()
	bq.size = Vector2(0.16, 0.16)
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	bmat.vertex_color_use_as_albedo = true
	bmat.albedo_texture = CampusTextures.soft_blob()
	bmat.albedo_color = Color(0.86, 0.93, 1.0, 0.10)
	bmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bq.material = bmat
	dyer_breath.mesh = bq
	dyer_breath.position = Vector3(0.22, 1.48, 0.10)
	dyer_breath.emitting = false
	dyer_breath.visible = false
	dyer_root.add_child(dyer_breath)

	# Warm antique brass belt storm-lantern for rich warm-vs-cold chiaroscuro solo contrast
	dyer_belt_lantern = OmniLight3D.new()
	dyer_belt_lantern.light_color = Color(1.0, 0.70, 0.34)
	dyer_belt_lantern.light_energy = 3.2
	dyer_belt_lantern.light_volumetric_fog_energy = 0.0
	dyer_belt_lantern.omni_range = 6.8
	dyer_belt_lantern.position = Vector3(-0.22, 0.95, 0.35)
	dyer_root.add_child(dyer_belt_lantern)

	# The lamps Dyer carries sit centimetres from his coat and burn it out to white. They keep lighting
	# the room; he is lit instead by one soft portrait light that touches nothing else.
	dyer_halo.light_cull_mask = ALL_LIGHT_LAYERS & ~DYER_LIGHT_LAYER
	dyer_belt_lantern.light_cull_mask = ALL_LIGHT_LAYERS & ~DYER_LIGHT_LAYER
	dyer_key = OmniLight3D.new()
	dyer_key.name = "DyerPortraitKey"
	dyer_key.light_color = Color(1.0, 0.95, 0.88)
	dyer_key.light_energy = DYER_KEY_ENERGY
	dyer_key.light_specular = 0.15
	dyer_key.light_volumetric_fog_energy = 0.0
	dyer_key.omni_range = 6.0
	dyer_key.omni_attenuation = 0.8
	dyer_key.light_cull_mask = DYER_LIGHT_LAYER
	dyer_key.position = Vector3(1.1, 2.1, 2.2)
	dyer_root.add_child(dyer_key)


func _build_shoggoth() -> void:
	shoggoth_root = Node3D.new()
	shoggoth_root.name = "Shoggoth"
	add_child(shoggoth_root)

	shoggoth_mesh = _load_glb("res://assets/models/creature_shoggoth.glb")
	shoggoth_mesh.scale = Vector3(1.06, 0.78, 1.06)
	_apply_actor_grit(shoggoth_mesh, _slime_normal_tex, 1.4, 0.14, 0.78)
	_shoggoth_eye_nodes.clear()
	for mi_n in shoggoth_mesh.find_children("*", "MeshInstance3D", true, false):
		var smi := mi_n as MeshInstance3D
		var nm := smi.name.to_lower()
		if ("eye" in nm) and not ("socket" in nm) and not ("pupil" in nm):
			_shoggoth_eye_nodes.append(smi)
			continue
		if smi.mesh == null:
			continue
		for s in range(smi.mesh.get_surface_count()):
			var mat := (smi.get_surface_override_material(s) if smi.get_surface_override_material(s) != null else smi.mesh.surface_get_material(s)) as StandardMaterial3D
			if mat == null or mat.emission_enabled:
				continue
			var wet := mat.duplicate() as StandardMaterial3D
			wet.roughness = 0.09
			wet.metallic_specular = 0.92
			wet.clearcoat_enabled = true
			wet.clearcoat = 0.95
			wet.clearcoat_roughness = 0.06
			smi.set_surface_override_material(s, wet)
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
	torus.inner_radius = 1.16
	torus.outer_radius = 1.22
	torus.rings = 32
	torus.ring_segments = 8
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.disable_fog = true
	smat.emission_enabled = false
	smat.albedo_color = Color(0.95, 0.28, 0.20, 0.48)
	torus.material = smat
	shoggoth_sonar_ring.mesh = torus
	shoggoth_sonar_ring.rotation_degrees.x = 90.0
	shoggoth_sonar_ring.position = Vector3(0.0, 1.5, 0.4)
	shoggoth_sonar_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

	# Diegetic 3D enemy stun countdown floor ring (shrinks as stun expires)
	shoggoth_stun_ring = MeshInstance3D.new()
	var storus := TorusMesh.new()
	storus.inner_radius = 0.84
	storus.outer_radius = 1.0
	storus.rings = 16
	storus.ring_segments = 6
	var stmat := StandardMaterial3D.new()
	stmat.albedo_color = Color(0.95, 0.80, 0.36, 0.82)
	stmat.emission_enabled = true
	stmat.emission = Color(1.0, 0.82, 0.38)
	stmat.emission_energy_multiplier = 3.2
	stmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	storus.material = stmat
	shoggoth_stun_ring.mesh = storus
	shoggoth_stun_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shoggoth_stun_ring.visible = false
	add_child(shoggoth_stun_ring)

	# Diegetic 3D ground strike-lane telegraph showing exact Shoggoth lunge path during windup
	shoggoth_lunge_telegraph = MeshInstance3D.new()
	var lplane := QuadMesh.new()
	lplane.size = Vector2(4.6, 1.45)
	var ltmat := StandardMaterial3D.new()
	ltmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ltmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ltmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ltmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ltmat.disable_fog = true
	ltmat.albedo_texture = CampusTextures.soft_blob()
	ltmat.albedo_color = Color(0.95, 0.16, 0.12, 0.42)
	ltmat.emission_enabled = true
	ltmat.emission = Color(1.0, 0.22, 0.14)
	ltmat.emission_energy_multiplier = 2.4
	lplane.material = ltmat
	shoggoth_lunge_telegraph.mesh = lplane
	shoggoth_lunge_telegraph.rotation_degrees.x = -90.0
	shoggoth_lunge_telegraph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shoggoth_lunge_telegraph.visible = false
	add_child(shoggoth_lunge_telegraph)

	# Diegetic 3D Elder Thing concentric cyan-verdigris acoustic piping ring
	elder_pipe_ring = MeshInstance3D.new()
	var eptorus := TorusMesh.new()
	eptorus.inner_radius = 1.06
	eptorus.outer_radius = 1.12
	eptorus.rings = 32
	eptorus.ring_segments = 8
	var epmat := StandardMaterial3D.new()
	epmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	epmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	epmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	epmat.disable_fog = true
	epmat.emission_enabled = false
	epmat.albedo_color = Color(0.38, 0.88, 0.94, 0.48)
	eptorus.material = epmat
	elder_pipe_ring.mesh = eptorus
	elder_pipe_ring.rotation_degrees.x = 90.0
	elder_pipe_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elder_pipe_ring.visible = false
	add_child(elder_pipe_ring)

	# Chapter VIII: visible sweeping Monolith Shadow band (6.4m wide translucent dark violet-indigo veil)
	stregoicavar_shadow_band = MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(6.4, 7.6, 3.2)
	var sbmat := StandardMaterial3D.new()
	sbmat.albedo_color = Color(0.08, 0.02, 0.14, 0.44)
	sbmat.emission_enabled = true
	sbmat.emission = Color(0.32, 0.08, 0.48)
	sbmat.emission_energy_multiplier = 0.65
	sbmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sbmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sbm.material = sbmat
	stregoicavar_shadow_band.mesh = sbm
	stregoicavar_shadow_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stregoicavar_shadow_band.visible = false
	add_child(stregoicavar_shadow_band)

	# Chapter V: dynamic rising Spring Tide water plane in the outdoor play lane
	innsmouth_tide_plane = MeshInstance3D.new()
	var tpm := BoxMesh.new()
	tpm.size = Vector3(26.0, 0.14, 5.2)
	var tpmat := StandardMaterial3D.new()
	tpmat.albedo_color = Color(0.08, 0.24, 0.26, 0.62)
	tpmat.emission_enabled = true
	tpmat.emission = Color(0.10, 0.30, 0.34)
	tpmat.emission_energy_multiplier = 0.45
	tpmat.roughness = 0.18
	tpmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tpm.material = tpmat
	innsmouth_tide_plane.mesh = tpm
	innsmouth_tide_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	innsmouth_tide_plane.visible = false
	add_child(innsmouth_tide_plane)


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
	slash_arcs.clear()
	sonic_pulses.clear()
	_last_shog_trail_x = -999.0
	reset_render_interpolation()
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
	elif GameState.chapter in [3, 4]:
		# Chapters V-VIII leave the Antarctic: no penguins or Elder Things there, only the chapter's own stalker
		_spawn_penguin(GameState.ZONE_LEN + 9.2, GameState.ZONE_LEN + 5.5, GameState.ZONE_LEN * 2.0 - 2.0, rng)
		_spawn_elder_thing(GameState.ZONE_LEN * 2.0 + 6.8, GameState.ZONE_LEN + 4.0, GameState.world_len - 4.5)


func _spawn_penguin(x: float, min_x: float, max_x: float, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	var m := _load_glb("res://assets/models/creature_penguin.glb")
	m.scale = Vector3(0.85, 0.85, 0.85)
	_apply_actor_grit(m, _cloth_normal_tex, 2.2, 0.90, 0.12)
	# Keep blind pale penguins readable instead of blowing out to a white faceted lump
	for mi_n in m.find_children("*", "MeshInstance3D", true, false):
		var pmi := mi_n as MeshInstance3D
		if pmi.mesh == null:
			continue
		for s in range(pmi.mesh.get_surface_count()):
			var sm := (pmi.get_surface_override_material(s) if pmi.get_surface_override_material(s) != null else pmi.mesh.surface_get_material(s)) as StandardMaterial3D
			if sm == null:
				continue
			var dup := sm.duplicate() as StandardMaterial3D
			dup.emission_enabled = false
			dup.roughness = 0.96
			dup.metallic = 0.0
			dup.metallic_specular = 0.0
			dup.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			var col := dup.albedo_color
			var is_beak := col.r > col.b + 0.18 and col.r > 0.45
			if is_beak:
				dup.albedo_color = Color(0.58, 0.36, 0.15) # warm ochre-horn beak
			elif col.get_luminance() > 0.38:
				dup.albedo_color = Color(0.38, 0.41, 0.44) # matte pale bone-grey plumage that won't blow out under headlamp
			elif col.get_luminance() < 0.28:
				dup.albedo_color = Color(0.10, 0.13, 0.18) # dark slate wings/back for crisp silhouette
			pmi.set_surface_override_material(s, dup)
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
		"drone_windup": 0.0,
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


func spawn_phantom_prints(wx: float, wy: float, dir: int) -> void:
	if not is_instance_valid(dynamic_root) or GameState.fx_steady_instruments:
		return
	for step_i in range(3):
		var px := clampf(wx + float(dir) * float(step_i) * 0.72, 2.0, GameState.world_len - 2.0)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16
		cm.bottom_radius = 0.18
		cm.height = 0.02
		cm.radial_segments = 5 # eerie five-pointed radial impression
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.08, 0.12, 0.20, 0.62)
		mat.roughness = 0.96
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.material = mat
		mi.mesh = cm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(px, wy + 0.015, 0.16 + (0.09 if step_i % 2 == 0 else -0.09))
		dynamic_root.add_child(mi)
		snow_footprints.append({"node": mi, "x": px, "y": wy, "phantom": true})
		if snow_footprints.size() > 96:
			var oldest: Dictionary = snow_footprints.pop_front()
			if is_instance_valid(oldest["node"]):
				(oldest["node"] as Node3D).queue_free()


func spawn_dunwich_footprint(wx: float, wy: float) -> void:
	if not is_instance_valid(dynamic_root):
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.44 # barrel-wide unseen hoofprint
	cm.bottom_radius = 0.48
	cm.height = 0.025
	cm.radial_segments = 10
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.88, 0.96, 0.78)
	mat.emission_enabled = true
	mat.emission = Color(0.62, 0.86, 0.98)
	mat.emission_energy_multiplier = 1.4
	mat.roughness = 0.85
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.material = mat
	mi.mesh = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(wx, wy + 0.018, 0.12)
	dynamic_root.add_child(mi)
	snow_footprints.append({"node": mi, "x": wx, "y": wy, "dunwich_dust": true})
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


func spawn_pick_slash(wx: float, wy: float, dir: int, has_pick: bool = true, tempered: bool = false) -> void:
	if not is_instance_valid(dynamic_root):
		return
	var root := Node3D.new()
	root.position = Vector3(wx, wy + 1.18, 0.34)
	# Use yaw rotation instead of negative scale so winding stays valid on all renderers
	root.rotation.y = 0.0 if dir >= 0 else PI
	var mat := StandardMaterial3D.new()
	var col := Color(1.0, 0.84, 0.44, 0.92) if tempered else (Color(0.84, 0.96, 1.0, 0.92) if has_pick else Color(0.86, 0.84, 0.78, 0.65))
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 3.2 if tempered else (2.6 if has_pick else 1.4)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rad := 1.72 if has_pick else 1.25
	var seg_count := 6
	for i in range(seg_count):
		var frac := float(i) / float(seg_count - 1)
		var ang := lerpf(1.02, -0.78, frac)
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var thick := lerpf(0.055, 0.145, sin(frac * PI)) * (1.15 if has_pick else 0.75)
		bm.size = Vector3(0.54 if has_pick else 0.38, thick, 0.04)
		bm.material = mat
		seg.mesh = bm
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.position = Vector3(cos(ang) * rad, sin(ang) * rad * 0.78, 0.0)
		seg.rotation.z = ang - PI * 0.5
		root.add_child(seg)
	dynamic_root.add_child(root)
	slash_arcs.append({
		"node": root,
		"mat": mat,
		"life": 0.18,
		"max_life": 0.18,
		"base_alpha": col.a,
		"start_roll": 0.35,
		"end_roll": -0.32,
	})


func spawn_sonic_pulse(wx: float, wy: float, col: Color = Color(0.48, 0.92, 0.98, 0.85), max_radius: float = 2.6) -> void:
	if not is_instance_valid(dynamic_root):
		return
	if sonic_pulses.size() >= 8:
		return
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86
	tm.outer_radius = 1.0
	tm.rings = 14
	tm.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = mat
	mi.mesh = tm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(wx, wy, 0.25)
	# Stand the ring upright in XY plane so the player reads it head-on in side-view
	mi.rotation_degrees.x = 90.0
	mi.scale = Vector3(0.32, 0.32, 0.32)
	dynamic_root.add_child(mi)
	sonic_pulses.append({
		"node": mi,
		"mat": mat,
		"life": 0.52,
		"max_life": 0.52,
		"max_radius": max_radius,
		"base_alpha": col.a,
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
		var cycle_rate := clampf(speed_abs * 1.9, 0.0, 12.5)
		_walk_cycle += delta * cycle_rate

	sync_player_costume()
	# Toggle gleaming Ice Pick attachment in Dyer's right hand once recovered (never on calm campus)
	if _dyer_joints.has("Rig_IcePick") and is_instance_valid(_dyer_joints["Rig_IcePick"]):
		(_dyer_joints["Rig_IcePick"] as Node3D).visible = GameState.has_pickaxe and GameState.chapter != 0

	# Prof. Dyer 3D transform: vertical jump/catwalk height, velocity lean, squash-and-stretch, & articulated joints
	var target_yaw := 0.0 if GameState.player_dir >= 0 else PI
	var target_z := GameState.player_z if (GameState.chapter == 0 or not GameState.hidden) else (GameState.player_z if absf(GameState.player_z) >= 0.72 else -1.15)
	_dyer_z_sim = lerpf(_dyer_z_sim, target_z, clampf(delta * 14.0, 0.0, 1.0)) if _interp_ready else target_z
	dyer_root.position.x = GameState.player_x
	dyer_root.position.y = GameState.player_y
	dyer_root.position.z = _dyer_z_sim
	var using_rpg_dyer := dyer_rpg_rig != null and is_instance_valid(dyer_rpg_rig) and dyer_rpg_rig.visible
	var is_professor := (not using_rpg_dyer) and dyer_professor_rig != null and is_instance_valid(dyer_professor_rig) and dyer_professor_rig.visible
	var interacting := _interact_timer > 0.0
	_interact_timer = maxf(0.0, _interact_timer - delta)
	var yaw_rate := 12.0
	if rpg_fixed_camera_active and rpg_look_target_active and not moving:
		var dx_t := _rpg_look_target.x - dyer_root.position.x
		var dz_t := _rpg_look_target.z - dyer_root.position.z
		if Vector2(dx_t, dz_t).length() > 0.05:
			target_yaw = atan2(-dz_t, dx_t)
		yaw_rate = 8.0
	elif rpg_fixed_camera_active and Vector2(GameState.player_vx, GameState.player_vz).length() > 0.15 and not interacting:
		target_yaw = atan2(-GameState.player_vz, GameState.player_vx)
		yaw_rate = 10.0
	elif absf(GameState.player_vz) > 0.25 and not interacting:
		# When stepping across 2.5D depth lanes (Campus or Expedition), face the actual 2D walk vector
		target_yaw = atan2(-GameState.player_vz, GameState.player_vx if absf(GameState.player_vx) > 0.1 else float(GameState.player_dir) * 0.4)
		yaw_rate = 9.0 if GameState.chapter == 0 else 11.5
	elif is_professor or using_rpg_dyer:
		var facing := 1.0 if GameState.player_dir >= 0 else -1.0
		var quarter := 0.95 if interacting else (-0.40 if GameState.chapter == 0 else -0.22)
		target_yaw += quarter * facing
		yaw_rate = 8.5 if GameState.chapter == 0 else 11.0
	dyer_mesh.rotation.y = lerp_angle(dyer_mesh.rotation.y, target_yaw, clampf(delta * yaw_rate, 0.0, 1.0))

	# Drive realistic MPFB2 Prof. Dyer skeletal animations (smooth blending, velocity-matched walk speed)
	if using_rpg_dyer and dyer_rpg_anim != null and is_instance_valid(dyer_rpg_anim):
		var want_anim := "idle"
		var want_speed := 1.0
		if interacting and dyer_rpg_anim.has_animation("examine"):
			want_anim = "examine"
			want_speed = 1.15
		elif moving and dyer_rpg_anim.has_animation("walk"):
			want_anim = "walk"
			want_speed = clampf(speed_abs / 1.48, 0.62, 1.85)
		elif rpg_speaker_mode == "self" and dyer_rpg_anim.has_animation("talk"):
			want_anim = "talk"
			want_speed = 1.0
		elif rpg_speaker_mode == "other" and dyer_rpg_anim.has_animation("listen"):
			want_anim = "listen"
			want_speed = 1.0
		if want_anim != _dyer_rpg_cur_anim or (not dyer_rpg_anim.is_playing() and want_anim != "examine"):
			dyer_rpg_anim.play(want_anim, 0.22)
			_dyer_rpg_cur_anim = want_anim
		dyer_rpg_anim.speed_scale = want_speed

	# Soft shadow that plants the Professor's shoes on the campus floor:
	# - RPG Dyer uses a dedicated soft contact shadow under EACH shoe tracked to foot_l / foot_r bones!
	# - Classic action-game Professor uses the single campus_contact_shadow.
	if campus_contact_shadow and is_instance_valid(campus_contact_shadow):
		campus_contact_shadow.visible = GameState.chapter == 0
		campus_contact_shadow.position = Vector3(GameState.player_x, CAMPUS_SHADOW_Y if not using_rpg_dyer else 0.020, dyer_root.position.z)
		var csm := campus_contact_shadow.mesh as PlaneMesh
		if csm != null and csm.material is StandardMaterial3D:
			(csm.material as StandardMaterial3D).albedo_color.a = 0.22 if using_rpg_dyer else (0.84 if rpg_fixed_camera_active else 0.62)
	if _dyer_shoe_shadow_l and is_instance_valid(_dyer_shoe_shadow_l) and _dyer_shoe_shadow_r and is_instance_valid(_dyer_shoe_shadow_r):
		var show_shoes := using_rpg_dyer and GameState.chapter == 0
		_dyer_shoe_shadow_l.visible = show_shoes
		_dyer_shoe_shadow_r.visible = show_shoes
		if show_shoes:
			var shoe_y := 0.023
			var base_p := Vector3(GameState.player_x, shoe_y, dyer_root.position.z)
			var right_v := Vector3(-sin(dyer_mesh.rotation.y), 0.0, cos(dyer_mesh.rotation.y))
			var pos_l := base_p - right_v * 0.13
			var pos_r := base_p + right_v * 0.13
			if dyer_rpg_skeleton != null and is_instance_valid(dyer_rpg_skeleton) and dyer_rpg_skeleton.is_inside_tree():
				if _dyer_rpg_foot_l_idx >= 0:
					var fl_w: Vector3 = dyer_rpg_skeleton.global_transform * dyer_rpg_skeleton.get_bone_global_pose(_dyer_rpg_foot_l_idx).origin
					pos_l = Vector3(fl_w.x, shoe_y, fl_w.z)
				if _dyer_rpg_foot_r_idx >= 0:
					var fr_w: Vector3 = dyer_rpg_skeleton.global_transform * dyer_rpg_skeleton.get_bone_global_pose(_dyer_rpg_foot_r_idx).origin
					pos_r = Vector3(fr_w.x, shoe_y, fr_w.z)
			_dyer_shoe_shadow_l.position = pos_l
			_dyer_shoe_shadow_r.position = pos_r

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

	dyer_mesh.scale.x = lerpf(dyer_mesh.scale.x, target_sx, clampf(delta * 11.0, 0.0, 1.0))
	dyer_mesh.scale.y = lerpf(dyer_mesh.scale.y, target_sy, clampf(delta * 11.0, 0.0, 1.0))
	dyer_mesh.scale.z = lerpf(dyer_mesh.scale.z, target_sx, clampf(delta * 11.0, 0.0, 1.0))

	var bob := 0.0
	if not using_rpg_dyer and not airborne and not sliding and not mantling:
		bob = absf(sin(_walk_cycle)) * clampf(speed_abs * 0.011, 0.0, 0.085) if moving else sin(_time * 1.8) * 0.012
	dyer_mesh.position.y = bob

	# Kinetic body lean (disabled on skeletal RPG Dyer so feet remain planted solidly on floor)
	var target_lean := 0.0
	if using_rpg_dyer:
		target_lean = 0.0
	elif mantling:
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
	# Standing still, the Professor is at ease rather than at attention: weight on the back leg,
	# the near knee loose, one arm a little more bent than the other.
	var at_ease := 1.0 if (is_professor and not moving and not airborne and not sliding and not mantling and not GameState.sneaking) else 0.0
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
		_lerp_joint_z(_dyer_joints, "Rig_HipFront", dyer_sw * dyer_stride + 0.07 * at_ease, anim_rate)
		_lerp_joint_z(_dyer_joints, "Rig_HipBack", -dyer_sw * dyer_stride - 0.03 * at_ease, anim_rate)
		_lerp_joint_z(_dyer_joints, "Rig_ArmBack", dyer_sw * dyer_stride * 0.78 - 0.05 * at_ease, anim_rate)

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
		_lerp_joint_z(_dyer_joints, "Rig_ArmFront", rest_arm - dyer_sw * stride_a * 0.72 + 0.05 * at_ease, anim_rate)

	# Professor rig extras: knee and elbow flex through the stride, breathing chest, shoulder
	# counter-twist, and a reach-and-inspect gesture while using something.
	if is_professor:
		_breath_phase += delta * (2.6 if (moving and speed_abs > 4.5) else 1.5)
		var breath := sin(_breath_phase)
		var grounded_walk := moving and not airborne and not sliding and not mantling
		var stride_k := clampf(speed_abs * 0.10, 0.0, 0.72) if grounded_walk else 0.0
		var dyer_cw := cos(_walk_cycle)
		var knee_f := -maxf(0.0, dyer_cw) * stride_k * 1.25
		var knee_b := -maxf(0.0, -dyer_cw) * stride_k * 1.25
		if airborne:
			knee_f = -0.85
			knee_b = -0.35
		elif sliding or mantling:
			knee_f = -0.95
			knee_b = -0.50
		elif GameState.sneaking:
			knee_f -= 0.38
			knee_b -= 0.38
		knee_f -= 0.15 * at_ease
		_lerp_joint_z(_dyer_joints, "Rig_KneeFront", knee_f, anim_rate)
		_lerp_joint_z(_dyer_joints, "Rig_KneeBack", knee_b, anim_rate)
		var elbow_f := 0.20 + maxf(0.0, -dyer_sw) * stride_k * 0.95
		var elbow_b := 0.20 + maxf(0.0, dyer_sw) * stride_k * 0.95 + 0.16 * at_ease
		if GameState.swing_timer > 0.0 or GameState.aim_active or GameState.throw_timer > 0.0 or mantling:
			elbow_f = 0.10
		if interacting:
			var reach := sin(clampf(1.0 - _interact_timer / INTERACT_ANIM_SEC, 0.0, 1.0) * PI)
			_lerp_joint_z(_dyer_joints, "Rig_ArmFront", 0.30 + reach * 0.95, clampf(delta * 22.0, 0.0, 1.0))
			elbow_f = 0.35 + reach * 0.55
		_lerp_joint_z(_dyer_joints, "Rig_ElbowFront", elbow_f, anim_rate)
		_lerp_joint_z(_dyer_joints, "Rig_ElbowBack", elbow_b, anim_rate)
		if _dyer_joints.has("Rig_Torso") and is_instance_valid(_dyer_joints["Rig_Torso"]):
			var torso_j := _dyer_joints["Rig_Torso"] as Node3D
			var rpg_shift := (sin(_time * 0.48) * 0.018) if (rpg_fixed_camera_active and at_ease > 0.5) else 0.0
			var talk_lean := 0.020 if (rpg_fixed_camera_active and rpg_speaker_mode == "self" and not moving) else 0.0
			torso_j.scale = Vector3(1.0 + breath * 0.012, 1.0 + breath * 0.008, 1.0 + breath * 0.012)
			torso_j.rotation.y = lerpf(torso_j.rotation.y, -dyer_sw * stride_k * 0.16, anim_rate)
			torso_j.rotation.z = lerpf(torso_j.rotation.z, (-0.10 if interacting else 0.0) - stride_k * 0.05 + rpg_shift + talk_lean, anim_rate)
			torso_j.rotation.x = lerpf(torso_j.rotation.x, (0.028 + sin(_time * 0.42) * 0.014) * at_ease, clampf(delta * 3.0, 0.0, 1.0))
		# The head idles, turns in with the reach, or glances at whatever is near enough to use
		var head_yaw := 0.30 if interacting else sin(_time * 0.55) * 0.12 * (0.0 if moving else 1.0)
		professor_glance_id = ""
		if rpg_fixed_camera_active and rpg_look_target_active and not moving:
			head_yaw = glance_yaw(_rpg_look_target.x - dyer_root.position.x, _rpg_look_target.z - dyer_root.position.z, dyer_mesh.rotation.y)
		elif not interacting and GameState.chapter == 0:
			var near: Dictionary = GameState.get_nearest_hotspot(GLANCE_REACH)
			if not near.is_empty():
				professor_glance_id = String(near.get("id", near.get("kind", "?")))
				head_yaw = glance_yaw(float(near["x"]) - GameState.player_x, GLANCE_PROP_Z - dyer_root.position.z, dyer_mesh.rotation.y) * (0.55 if moving else 1.0)
		_lerp_joint_y(_dyer_joints, "Rig_Head", head_yaw, clampf(delta * 6.0, 0.0, 1.0))

	# Physical swinging brass belt storm-lantern & 1931 Folding Bellows Camera rig pivots
	var lantern_swing := -clampf(GameState.player_vx * float(GameState.player_dir) * 0.052, -0.42, 0.42)
	if moving and not airborne:
		lantern_swing += sin(_walk_cycle * 2.0) * 0.14
	elif airborne or mantling:
		lantern_swing += clampf(GameState.player_vy * 0.035, -0.28, 0.28)
	else:
		lantern_swing += sin(_time * 2.3) * 0.04
	_lerp_joint_z(_dyer_joints, "Rig_BeltLantern", lantern_swing, clampf(delta * 12.0, 0.0, 1.0))
	_lerp_joint_x(_dyer_joints, "Rig_BeltLantern", sin(_time * 1.9 + _walk_cycle) * 0.08, clampf(delta * 10.0, 0.0, 1.0))

	var cam_pose_z := 0.54 if GameState.camera_flash_timer > 0.0 else (sin(_walk_cycle) * 0.06 if moving else 0.0)
	_lerp_joint_z(_dyer_joints, "Rig_FieldCamera", cam_pose_z, clampf(delta * 22.0, 0.0, 1.0))

	var dyer_head_pitch := (-0.20 if (GameState.sneaking or sliding or GameState.in_low_tunnel) else 0.0) + sin(_time * 1.4) * 0.04
	if rpg_fixed_camera_active and not moving:
		if rpg_speaker_mode == "self":
			dyer_head_pitch = 0.035 * sin(_time * 2.2)
		elif rpg_speaker_mode == "other":
			dyer_head_pitch = -0.015 + 0.014 * sin(_time * 0.95)
	if GameState.aim_active:
		dyer_head_pitch = clampf(atan2(GameState.aim_vy, maxf(2.0, absf(GameState.aim_vx))) * 0.35, -0.15, 0.35)
	elif airborne:
		dyer_head_pitch += clampf(GameState.player_vy * 0.025, -0.18, 0.18)
	if GameState.echo > 65.0 or GameState.sanity < 35.0:
		dyer_head_pitch += 0.12
	_lerp_joint_z(_dyer_joints, "Rig_Head", dyer_head_pitch, clampf(delta * 10.0, 0.0, 1.0))

	# Headlamp real 3D SpotLight3D + soft volumetric cone mesh, pitch sweep & ominous stress flicker
	var bat_stress := ((20.0 - GameState.battery) / 20.0) if (GameState.battery < 20.0 and GameState.lamp_steadied_timer <= 0.0) else 0.0
	var stress := maxf(
		maxf((GameState.echo - 65.0) / 35.0 if GameState.echo > 65.0 else 0.0,
		(45.0 - GameState.sanity) / 45.0 if GameState.sanity < 45.0 else 0.0),
		bat_stress
	)
	var lamp_mul := 1.0
	if stress > 0.0:
		var w := sin(_time * 27.0) * sin(_time * 43.0 + 1.3)
		if w > 0.72 - stress * 0.35:
			lamp_mul = maxf(0.18, 1.0 - stress * 0.82)
		else:
			lamp_mul = 0.86 + sin(_time * 19.0) * 0.14 * stress
	var lamp_active := GameState.chapter != 0 and GameState.lamp_on and not GameState.lamp_hooded and GameState.battery > 0.0
	var emergency_filament := GameState.chapter != 0 and GameState.lamp_on and not GameState.lamp_hooded and GameState.battery <= 0.0
	if is_instance_valid(dyer_mesh):
		if GameState.chapter != 0 and GameState.invuln > 0.0 and GameState.hurt_timer > 0.0 and not GameState.is_menu_paused():
			dyer_mesh.visible = (int(floor(_time * 20.0)) % 2 == 0)
		else:
			dyer_mesh.visible = true
	var san_dread := clampf((35.0 - GameState.sanity) / 35.0, 0.0, 1.0) if GameState.chapter != 0 else 0.0
	var low_san_flicker := 1.0
	if san_dread > 0.02:
		low_san_flicker = 1.0 - san_dread * (0.14 + 0.10 * sin(_time * 17.0 + sin(_time * 7.3)))
	var sputter_mul := 1.0
	var sputter_range := 20.5
	if GameState.is_lamp_sputtering():
		var wave := 0.5 + 0.5 * sin(_time * 11.2 + sin(_time * 4.7) * 1.4) # ~1.8 Hz (< 3 Hz photo-safety cap)
		sputter_mul = lerpf(0.72, 1.0, wave)
		sputter_range = lerpf(12.5, 20.5, wave) # never drops below prompt-reading floor
	var lamp_tint := Color(0.95, 0.97, 1.0).lerp(Color(0.74, 0.92, 0.62), san_dread * 0.85)
	var cone_tint := Color(0.78, 0.91, 1.0).lerp(Color(0.66, 0.88, 0.56), san_dread * 0.85)
	dyer_lamp.visible = lamp_active or emergency_filament
	dyer_lamp.light_color = lamp_tint
	dyer_lamp.spot_range = sputter_range if lamp_active else 14.0
	dyer_lamp.light_energy = (14.0 * lamp_mul * low_san_flicker * sputter_mul) if lamp_active else (14.0 * 0.15)
	if dyer_lamp_cone:
		dyer_lamp_cone.visible = lamp_active or emergency_filament
		if _lamp_cone_mat:
			_lamp_cone_mat.set_shader_parameter("beam_color", cone_tint)
			_lamp_cone_mat.set_shader_parameter("beam_energy", (0.265 * lamp_mul * low_san_flicker * sputter_mul) if lamp_active else (0.265 * 0.15))
	if dyer_breath:
		var z_info := GameState.get_current_zone()
		var cold_air := GameState.started and not GameState.ended and (
			(GameState.chapter == 1 and not bool(z_info.get("indoor", false))) or GameState.chapter == 7
		)
		if not cold_air and dyer_breath.emitting:
			dyer_breath.restart()
		dyer_breath.emitting = cold_air
		dyer_breath.visible = cold_air
		dyer_breath.position = Vector3(0.22 * float(GameState.player_dir), 0.96 if (sliding or GameState.in_low_tunnel) else (1.24 if GameState.sneaking else 1.48 + bob * 0.5), 0.10)
		dyer_breath.direction = Vector3(0.65 * float(GameState.player_dir) - GameState.gust_intensity * 0.9, 0.38, 0.0)
	var lamp_y := 1.02 if (sliding or GameState.in_low_tunnel) else (1.30 if GameState.sneaking else 1.56 + bob * 0.6)
	var lamp_pitch := -6.0 + clampf(GameState.player_vy * 1.6, -12.0, 12.0) + (sin(_walk_cycle * 2.0) * 1.4 if (moving and not airborne) else 0.0)
	dyer_lamp.position = Vector3(0.28 * float(GameState.player_dir), lamp_y, 0.18)
	dyer_lamp.rotation_degrees = Vector3(lamp_pitch, -90.0 if GameState.player_dir >= 0 else 90.0, 0.0)
	if dyer_lamp_lens:
		dyer_lamp_lens.visible = (lamp_active or emergency_filament) and dyer_parka_rig != null and dyer_parka_rig.visible
		dyer_lamp_lens.position = Vector3(0.055 * float(GameState.player_dir), lamp_y + 0.125, 0.0)
		var l_mat := (dyer_lamp_lens.mesh as SphereMesh).material as StandardMaterial3D
		if l_mat:
			l_mat.emission_energy_multiplier = (1.15 * lamp_mul) if lamp_active else 0.45
	dyer_halo.light_energy = 0.0 if rpg_fixed_camera_active else ((2.2 * lamp_mul) if lamp_active else (0.38 if GameState.hidden_full else 0.85))
	dyer_halo.visible = not rpg_fixed_camera_active
	if dyer_rim:
		var in_rpg_lounge := rpg_fixed_camera_active and _dyer_rpg_room_id == "lounge"
		dyer_rim.position = Vector3(0.0, 1.15 if (sliding or GameState.in_low_tunnel) else (1.76 if rpg_fixed_camera_active else 1.55 + bob * 0.4), -1.10 if rpg_fixed_camera_active else -0.58)
		if in_rpg_lounge:
			dyer_rim.light_color = Color(0.84, 0.88, 0.96)
			dyer_rim.light_energy = 0.14
			dyer_rim.light_specular = 0.04
		elif rpg_fixed_camera_active:
			dyer_rim.light_color = Color(0.86, 0.90, 0.96)
			dyer_rim.light_energy = 0.48
			dyer_rim.light_specular = 0.06
		elif GameState.hurt_timer > 0.0 and GameState.chapter != 0:
			dyer_rim.light_color = Color(1.0, 0.28, 0.22)
			dyer_rim.light_energy = 3.6
			dyer_rim.light_specular = 0.5
		else:
			dyer_rim.light_color = Color(0.96, 0.88, 0.74) if GameState.chapter == 0 else Color(0.84, 0.92, 0.98)
			dyer_rim.light_energy = 0.45 if GameState.hidden_full else (1.35 if GameState.hidden else (2.6 if GameState.chapter == 0 else 2.1))
			dyer_rim.light_specular = 0.5

	if dyer_key:
		var crouched: bool = sliding or GameState.in_low_tunnel
		var in_rpg_lounge := rpg_fixed_camera_active and _dyer_rpg_room_id == "lounge"
		if in_rpg_lounge:
			# In the Cycles-lit lounge, let the room's hearth firelight & window spotlights sculpt Dyer;
			# keep only a gentle low fill so his face & tweed stay clear in dark corners without flattening firelight contrast.
			dyer_key.light_color = Color(0.94, 0.86, 0.76)
			dyer_key.position = Vector3(-0.65, 2.05, 1.95)
			dyer_key.light_energy = 0.34
			dyer_key.light_specular = 0.04
		elif rpg_fixed_camera_active:
			# Clean warm-neutral portrait key so Dyer stands out clearly everywhere he walks (desk, window, trunk, door) without any pale outline
			dyer_key.light_color = Color(1.0, 0.91, 0.78)
			dyer_key.position = Vector3(0.95, 2.30, 2.05)
			dyer_key.light_energy = 1.42
			dyer_key.light_specular = 0.08
		elif GameState.chapter == 0:
			dyer_key.light_color = Color(1.0, 0.95, 0.88)
			dyer_key.position = Vector3(0.65 * float(GameState.player_dir), 1.95, 2.05)
			dyer_key.light_energy = DYER_KEY_ENERGY * 1.55
			dyer_key.light_specular = 0.15
		else:
			dyer_key.light_color = Color(1.0, 0.95, 0.88)
			dyer_key.position = Vector3(1.1 * float(GameState.player_dir), 1.5 if crouched else 2.1, 2.2)
			var key_mul := 0.30 if GameState.hidden_full else (0.55 if GameState.hidden else 1.0)
			dyer_key.light_energy = DYER_KEY_ENERGY * key_mul
			dyer_key.light_specular = 0.15

	# Warm antique brass belt storm-lantern OmniLight3D synced to hip (never active in RPG Study!)
	if dyer_belt_lantern:
		dyer_belt_lantern.visible = not rpg_fixed_camera_active
		dyer_belt_lantern.position = Vector3(-0.22 * float(GameState.player_dir), 0.65 if (sliding or GameState.in_low_tunnel) else 0.96 + bob * 0.5, 0.36)
		if rpg_fixed_camera_active:
			dyer_belt_lantern.light_energy = 0.0
		elif GameState.hidden_full:
			dyer_belt_lantern.light_energy = 0.32
		elif GameState.hidden:
			dyer_belt_lantern.light_energy = 1.15
		else:
			dyer_belt_lantern.light_energy = (3.2 + sin(_time * 9.5) * 0.22) * (0.88 + 0.12 * lamp_mul)

	# Stage 1: thin pale silhouette edge & warm accent (disabled completely in RPG Study so Dyer has zero white outline)
	var hl_fac := GameState.get_dyer_highlight_factor()
	var stealth_mul := 1.0
	if GameState.hidden_full:
		stealth_mul = 0.42
	elif GameState.hidden:
		stealth_mul = 0.62
	var rim_base := 1.15 * hl_fac * stealth_mul
	if rpg_fixed_camera_active:
		rim_base = 0.0
	elif hl_fac > 0.01:
		rim_base = maxf(rim_base, 0.44 if GameState.hidden_full else 0.62)
		if _dyer_occluded:
			rim_base = minf(2.15, rim_base + 0.42 * hl_fac)
		if GameState.chapter == 0:
			rim_base *= 0.86
	_dyer_rim_strength = rim_base
	if _dyer_rim_mat != null:
		var rim_col := Color(0.99, 0.95, 0.84)
		if rpg_fixed_camera_active:
			rim_col = Color(0.96, 0.86, 0.68)
		elif GameState.hurt_timer > 0.0 and GameState.chapter != 0:
			rim_col = Color(1.0, 0.68, 0.54)
		elif GameState.hidden_full:
			rim_col = Color(0.76, 0.86, 0.94)
		elif GameState.hidden:
			rim_col = Color(0.88, 0.90, 0.86)
		_dyer_rim_mat.set_shader_parameter("rim_color", rim_col)
		_dyer_rim_mat.set_shader_parameter("rim_strength", _dyer_rim_strength)
		_dyer_rim_mat.set_shader_parameter("rim_power", 2.4 if rpg_fixed_camera_active else (1.45 if GameState.dyer_highlight == "strong" else 1.85))
		_dyer_rim_mat.set_shader_parameter("edge_inner", 0.32 if rpg_fixed_camera_active else (0.10 if GameState.dyer_highlight == "strong" else 0.18))
	if _dyer_accent_mat != null:
		if rpg_fixed_camera_active:
			_dyer_accent_mat.emission_energy_multiplier = 0.0
		else:
			var acc_emit := 0.10 if GameState.hidden_full else (0.22 if GameState.hidden else (0.58 if GameState.dyer_highlight == "strong" else 0.42))
			if hl_fac <= 0.01:
				acc_emit = 0.08
			_dyer_accent_mat.emission_energy_multiplier = acc_emit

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
		var et_windup: float = float(elder_node.get("drone_windup", 0.0))
		var flying := et_y > 0.12 or et_alert > 0.30 or et_clash > 0.0 or et_windup > 0.0
		var wing_rate := 16.0 if et_windup > 0.0 else (14.5 if et_clash > 0.0 else (10.8 if flying else 2.2))
		var w_phase: float = float(elder_node.get("wing_phase", 0.0)) + delta * wing_rate
		elder_node["wing_phase"] = w_phase
		var et_x: float = float(elder_node["x"])
		var et_z_target := -0.45
		for plat in GameState.platforms:
			var px0 := float(plat.get("x0", 0.0))
			var px1 := float(plat.get("x1", 0.0))
			var py := float(plat.get("y", 0.0))
			if et_x >= px0 - 0.55 and et_x <= px1 + 0.55 and et_y + 2.55 > py - 0.45 and et_y < py + 0.25:
				et_z_target = -1.18
				break
		var et_z := lerpf(et_n.position.z, et_z_target, clampf(delta * 8.0, 0.0, 1.0)) if _interp_ready else et_z_target
		var hover_bob := sin(w_phase) * (0.11 if flying else 0.02)
		et_n.position = Vector3(et_x, et_y + hover_bob, et_z)

		if elder_node.has("joints"):
			var ej: Dictionary = elder_node["joints"]
			var flap_y := sin(w_phase) * (0.62 if flying else 0.14)
			var flap_z := cos(w_phase) * (0.28 if flying else 0.05)
			_lerp_joint_y(ej, "Rig_WingLeft", flap_y, clampf(delta * 18.0, 0.0, 1.0))
			_lerp_joint_y(ej, "Rig_WingRight", -flap_y, clampf(delta * 18.0, 0.0, 1.0))
			_lerp_joint_z(ej, "Rig_WingLeft", flap_z, clampf(delta * 16.0, 0.0, 1.0))
			_lerp_joint_z(ej, "Rig_WingRight", -flap_z, clampf(delta * 16.0, 0.0, 1.0))
			var star_pitch := sin(_time * 2.4) * 0.15 + (0.34 if et_windup > 0.0 else (0.28 if et_clash > 0.0 else (0.16 if et_alert > 0.2 else 0.0)))
			_lerp_joint_z(ej, "Rig_HeadStar", star_pitch, clampf(delta * 10.0, 0.0, 1.0))
			_lerp_joint_y(ej, "Rig_HeadStar", _time * (3.6 if et_windup > 0.0 else (1.8 if et_clash > 0.0 else 0.45)), clampf(delta * 6.0, 0.0, 1.0))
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
			if et_windup > 0.0:
				eg.light_color = Color(0.95, 0.42, 0.42).lerp(Color(0.45, 0.95, 1.0), 0.5 + 0.5 * sin(_time * 28.0))
				eg.light_energy = 4.2 + absf(sin(_time * 32.0)) * 2.2
			else:
				eg.light_color = Color(0.76, 0.44, 1.0) if et_clash > 0.0 else Color(0.42, 0.88, 0.94)
				eg.light_energy = 3.6 if et_clash > 0.0 else (1.75 if flying else 0.85)
		# Physical forward pitch toward Dyer during sonic piping windup + expanding 3D acoustic ring
		var et_dir := 1.0 if GameState.player_x >= et_x else -1.0
		var target_et_tilt := -et_dir * 0.24 if et_windup > 0.0 else 0.0
		et_n.rotation.z = lerpf(et_n.rotation.z, target_et_tilt, clampf(delta * 10.0, 0.0, 1.0))
		if elder_pipe_ring:
			elder_pipe_ring.visible = et_windup > 0.0
			if et_windup > 0.0:
				var pulse_p := fposmod(_time * 2.8, 1.0)
				var sc_ep := 0.45 + pulse_p * 1.65
				elder_pipe_ring.position = Vector3(et_x, et_y + hover_bob + 1.35, et_z + 0.55)
				elder_pipe_ring.scale = Vector3(sc_ep, sc_ep, sc_ep)
				var ep_mat := (elder_pipe_ring.mesh as TorusMesh).material as StandardMaterial3D
				if ep_mat:
					ep_mat.albedo_color.a = clampf((1.0 - pulse_p) * 0.62, 0.06, 0.62)
	elif elder_pipe_ring:
		elder_pipe_ring.visible = false

	# Living Shoggoth: protoplasmic breathing, physical coil/lunge/stagger, tracking eyes & reaching pseudopods
	var lashing := GameState.shoggoth_lash_windup > 0.0 or GameState.shoggoth_lash_active > 0.0
	var show_shog := GameState.chapter in [1, 2, 3, 4] and (GameState.chapter >= 2 or GameState.player_x > GameState.ruins_start_x - 10.0 or GameState.shoggoth_flash > 0.05 or GameState.escape_active or GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_windup > 0.0 or lashing)
	shoggoth_root.visible = show_shog
	shoggoth_root.position = Vector3(GameState.shoggoth_x, 0.0, 0.05)
	var shog_dir := 1.0 if GameState.player_x >= GameState.shoggoth_x else -1.0
	if GameState.shoggoth_windup > 0.0 or GameState.shoggoth_lash_windup > 0.0:
		# Unmistakable physical coil-back and crimson swell before erupting
		var w_jitter := sin(_time * 48.0) * 0.07
		shoggoth_mesh.scale = Vector3(0.98 + w_jitter, 1.12 - w_jitter * 0.4, 1.22)
		shoggoth_mesh.position.x = lerpf(shoggoth_mesh.position.x, -shog_dir * 0.46, clampf(delta * 12.0, 0.0, 1.0))
		shoggoth_mesh.rotation.z = lerpf(shoggoth_mesh.rotation.z, shog_dir * 0.24, clampf(delta * 12.0, 0.0, 1.0))
		shoggoth_mesh.rotation.y = sin(_time * 18.0) * 0.08
		shoggoth_glow.light_color = Color(1.0, 0.14, 0.08)
		shoggoth_glow.light_energy = 8.8 + sin(_time * 40.0) * 2.2
	elif GameState.shoggoth_state == "LUNGE":
		# Violent forward stretch and low predatory lean
		shoggoth_mesh.scale = Vector3(1.28, 0.74, 1.06)
		shoggoth_mesh.position.x = lerpf(shoggoth_mesh.position.x, shog_dir * 0.36, clampf(delta * 18.0, 0.0, 1.0))
		shoggoth_mesh.rotation.z = lerpf(shoggoth_mesh.rotation.z, -shog_dir * 0.20, clampf(delta * 18.0, 0.0, 1.0))
		shoggoth_mesh.rotation.y = lerpf(shoggoth_mesh.rotation.y, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		shoggoth_glow.light_color = Color(1.0, 0.24, 0.12)
		shoggoth_glow.light_energy = 7.6
	elif GameState.shoggoth_stun > 0.0:
		# Flattened staggered recoil with amber-stun shudder
		var st_shudder := sin(_time * 32.0) * 0.05
		shoggoth_mesh.scale = Vector3(1.18 + st_shudder, 0.54 - st_shudder * 0.5, 1.14)
		shoggoth_mesh.position.x = lerpf(shoggoth_mesh.position.x, -shog_dir * 0.25, clampf(delta * 10.0, 0.0, 1.0))
		shoggoth_mesh.rotation.z = lerpf(shoggoth_mesh.rotation.z, shog_dir * 0.12, clampf(delta * 10.0, 0.0, 1.0))
		shoggoth_glow.light_color = Color(0.96, 0.62, 0.24)
		shoggoth_glow.light_energy = 4.6
	elif GameState.shoggoth_state == "HUNT" or GameState.escape_active or lashing:
		var h_rate := 5.8
		shoggoth_mesh.scale = Vector3(
			0.96 + sin(_time * h_rate) * 0.08,
			0.72 + cos(_time * h_rate * 0.85) * 0.07,
			0.98 + sin(_time * 3.7) * 0.06
		)
		shoggoth_mesh.position.x = lerpf(shoggoth_mesh.position.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		shoggoth_mesh.rotation.z = lerpf(shoggoth_mesh.rotation.z, sin(_time * 2.8) * 0.06, clampf(delta * 6.0, 0.0, 1.0))
		shoggoth_mesh.rotation.y = sin(_time * 2.2) * 0.12
		shoggoth_glow.light_color = Color(0.86, 0.18, 0.12)
		shoggoth_glow.light_energy = 2.8
	else:
		# Show less until it attacks: low-slung dark wet shifting mass in the shadows
		var s_rate := 2.6
		shoggoth_mesh.scale = Vector3(
			0.82 + sin(_time * s_rate) * 0.09,
			0.54 + cos(_time * s_rate * 0.78) * 0.06,
			0.84 + sin(_time * 1.9) * 0.07
		)
		shoggoth_mesh.position.x = lerpf(shoggoth_mesh.position.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		shoggoth_mesh.rotation.z = lerpf(shoggoth_mesh.rotation.z, sin(_time * 1.5) * 0.05, clampf(delta * 5.0, 0.0, 1.0))
		shoggoth_mesh.rotation.y = sin(_time * 1.2) * 0.16
		shoggoth_glow.light_color = Color(0.65, 0.16, 0.12)
		shoggoth_glow.light_energy = 0.75

	# Eyes that asynchronously open and close (wide open when attacking)
	var wide_open := GameState.shoggoth_windup > 0.0 or GameState.shoggoth_state == "LUNGE"
	for e_i in range(_shoggoth_eye_nodes.size()):
		var en := _shoggoth_eye_nodes[e_i]
		if not is_instance_valid(en):
			continue
		if wide_open:
			en.scale = Vector3(1.18, 1.18, 1.18)
		else:
			var ph := fmod(_time * (0.42 + float(e_i % 5) * 0.09) + float(e_i) * 0.67, 1.0)
			var lid := 0.12 if (ph > 0.86 and ph < 0.94) else 1.0
			en.scale = en.scale.lerp(Vector3(1.0, lid, 1.0), clampf(delta * 16.0, 0.0, 1.0))

	if shoggoth_lunge_telegraph:
		var show_tele := show_shog and GameState.shoggoth_windup > 0.0
		shoggoth_lunge_telegraph.visible = show_tele
		if show_tele:
			var charge_t := clampf(1.0 - GameState.shoggoth_windup / 0.65, 0.15, 1.0)
			var lane_len := 1.8 + charge_t * 3.6
			shoggoth_lunge_telegraph.position = Vector3(GameState.shoggoth_x + shog_dir * (0.9 + lane_len * 0.5), 0.08, _shog_z_sim)
			shoggoth_lunge_telegraph.scale = Vector3(lane_len / 4.6, 0.88 + 0.20 * absf(sin(_time * 22.0)), 1.0)
			var lt_mat := (shoggoth_lunge_telegraph.mesh as QuadMesh).material as StandardMaterial3D
			if lt_mat:
				lt_mat.albedo_color.a = 0.28 + charge_t * 0.44

	# Articulated tracking crimson eye-clusters & reaching pseudopods orienting toward Dyer
	var tracking_dyer := (not GameState.hidden_full) and (GameState.shoggoth_state in ["HUNT", "WINDUP", "LUNGE"] or GameState.escape_active or lashing)
	var shog_target_z := clampf(GameState.player_z * 0.55, -0.9, 0.9) if tracking_dyer else -0.25
	_shog_z_sim = lerpf(_shog_z_sim, shog_target_z, clampf(delta * (4.5 if tracking_dyer else 1.8), 0.0, 1.0)) if _interp_ready else shog_target_z
	shoggoth_root.position.z = _shog_z_sim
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
		var pulse_s := 0.62 + fmod(_time * (2.8 if GameState.shoggoth_windup > 0.0 else 1.8), 0.85)
		shoggoth_sonar_ring.scale = Vector3(pulse_s, pulse_s, pulse_s)

	if is_instance_valid(shoggoth_stun_ring):
		var show_stun := GameState.started and GameState.chapter != 0 and GameState.shoggoth_stun > 0.0 and (show_shog or GameState.chapter in [5, 7])
		shoggoth_stun_ring.visible = show_stun
		if show_stun:
			var s_max := maxf(1.25, GameState.shoggoth_stun_max)
			var s_frac := clampf(GameState.shoggoth_stun / s_max, 0.0, 1.0)
			var s_rad := lerpf(0.45, 1.85, s_frac)
			shoggoth_stun_ring.position = Vector3(GameState.shoggoth_x, 0.08, 0.05)
			shoggoth_stun_ring.scale = Vector3(s_rad, 1.0, s_rad)
			var st_mat := (shoggoth_stun_ring.mesh as TorusMesh).material as StandardMaterial3D
			if st_mat:
				var ending_soon := GameState.shoggoth_stun < 0.75
				var col := Color(0.98, 0.36, 0.24, 0.88) if ending_soon else Color(0.96, 0.82, 0.38, 0.82)
				st_mat.albedo_color = col
				st_mat.emission = Color(col.r, col.g, col.b)
				st_mat.emission_energy_multiplier = (3.8 if int(floor(_time * 16.0)) % 2 == 0 else 1.4) if ending_soon else 2.8

	# Chapter VIII: sweeping Monolith Shadow visual veil
	if is_instance_valid(stregoicavar_shadow_band):
		var show_shadow := GameState.started and GameState.chapter == 8 and GameState.stregoicavar_midnight_timer > 0.0
		stregoicavar_shadow_band.visible = show_shadow
		if show_shadow:
			stregoicavar_shadow_band.position = Vector3(GameState.stregoicavar_shadow_x, 3.8, -0.3)
			var sb_mat := (stregoicavar_shadow_band.mesh as BoxMesh).material as StandardMaterial3D
			if sb_mat:
				var in_band := absf(GameState.player_x - GameState.stregoicavar_shadow_x) < 3.2
				sb_mat.albedo_color.a = (0.56 if in_band else 0.36) + 0.06 * sin(_time * 4.2)

	# Chapter V: dynamic rising Spring Tide water plane in outdoor play lane
	if is_instance_valid(innsmouth_tide_plane):
		var mg := get_parent()
		var tide_lvl := 0.0
		if mg != null and "innsmouth" in mg and mg.innsmouth != null:
			tide_lvl = float(mg.innsmouth.tide_level)
		var z_in := bool(GameState.get_current_zone().get("indoor", false))
		var show_tide := GameState.started and GameState.chapter == 5 and not z_in and tide_lvl > 0.05
		innsmouth_tide_plane.visible = show_tide
		if show_tide:
			innsmouth_tide_plane.position = Vector3(GameState.player_x, tide_lvl - 0.07 + sin(_time * 2.8) * 0.03, -0.4)

	# Chapter VII: shimmering Cold Mirage false-floor overlays when Heat < 60%
	var show_mirages := GameState.started and GameState.chapter == 7 and GameState.heat < 60.0 and not GameState.hyperborea_mirage_zones.is_empty()
	if show_mirages and hyperborea_mirage_nodes.size() != GameState.hyperborea_mirage_zones.size():
		for old_m in hyperborea_mirage_nodes:
			if is_instance_valid(old_m):
				old_m.queue_free()
		hyperborea_mirage_nodes.clear()
		for mx in GameState.hyperborea_mirage_zones:
			var mm := MeshInstance3D.new()
			var mq := BoxMesh.new()
			mq.size = Vector3(5.2, 0.05, 2.2)
			var mmat := StandardMaterial3D.new()
			mmat.albedo_color = Color(0.56, 0.84, 1.0, 0.34)
			mmat.emission_enabled = true
			mmat.emission = Color(0.42, 0.78, 1.0)
			mmat.emission_energy_multiplier = 1.2
			mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mq.material = mmat
			mm.mesh = mq
			mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mm.position = Vector3(float(mx), 0.04, 0.0)
			add_child(mm)
			hyperborea_mirage_nodes.append(mm)
	for mnode in hyperborea_mirage_nodes:
		if is_instance_valid(mnode):
			mnode.visible = show_mirages
			if show_mirages:
				var mpmat := (mnode.mesh as BoxMesh).material as StandardMaterial3D
				if mpmat:
					mpmat.albedo_color.a = 0.24 + 0.14 * absf(sin(_time * 3.5))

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

	# Update 3D Ice-Pick melee crescent slash arcs
	for i in range(slash_arcs.size() - 1, -1, -1):
		var sa: Dictionary = slash_arcs[i]
		sa["life"] = float(sa["life"]) - delta
		var sn: Node3D = sa["node"]
		if float(sa["life"]) <= 0.0 or not is_instance_valid(sn):
			if is_instance_valid(sn):
				sn.queue_free()
			slash_arcs.remove_at(i)
			continue
		var prog := 1.0 - (float(sa["life"]) / maxf(0.01, float(sa["max_life"])))
		sn.rotation.z = lerpf(float(sa["start_roll"]), float(sa["end_roll"]), prog)
		var sc := lerpf(0.86, 1.12, prog)
		sn.scale = Vector3(sc, sc, 1.0)
		var smat: StandardMaterial3D = sa["mat"]
		if smat:
			smat.albedo_color.a = (1.0 - prog) * float(sa["base_alpha"])

	# Update upright 3D sonic/spectral telegraph rings (Elder Thing piping, Flying Polyp ripple)
	for i in range(sonic_pulses.size() - 1, -1, -1):
		var sp: Dictionary = sonic_pulses[i]
		sp["life"] = float(sp["life"]) - delta
		var pn: MeshInstance3D = sp["node"]
		if float(sp["life"]) <= 0.0 or not is_instance_valid(pn):
			if is_instance_valid(pn):
				pn.queue_free()
			sonic_pulses.remove_at(i)
			continue
		var prog := 1.0 - (float(sp["life"]) / maxf(0.01, float(sp["max_life"])))
		var rad := lerpf(0.32, float(sp["max_radius"]), prog)
		pn.scale = Vector3(rad, rad, rad)
		var pmat: StandardMaterial3D = sp["mat"]
		if pmat:
			pmat.albedo_color.a = (1.0 - prog) * float(sp["base_alpha"])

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
		var ledge_peek := 0.0
		if GameState.chapter != 0 and GameState.player_y < 0.45:
			for plat in GameState.platforms:
				var py: float = float(plat.get("y", 0.0))
				if py >= 1.90 and GameState.player_x >= float(plat["x0"]) - 1.2 and GameState.player_x <= float(plat["x1"]) + 1.2:
					ledge_peek = 0.34
					break
		var land_dip := (GameState.land_squash * 0.55) if (GameState.fx_screen_shake and GameState.land_squash > 0.01) else 0.0
		target_cam_y = 2.55 + GameState.player_y * 0.56 + ledge_peek - land_dip - (0.14 if (GameState.sneaking or sliding or GameState.in_low_tunnel) else 0.0)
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
	var new_cam_pos := Vector3(_cam_x + sx, _cam_y + sy, _cam_z)
	var new_dyer_pos := dyer_root.position
	var new_shog_pos := shoggoth_root.position
	var teleported := (not _interp_ready) or _curr_dyer_pos.distance_to(new_dyer_pos) > 3.5 or _curr_cam_pos.distance_to(new_cam_pos) > 4.0
	if teleported:
		_prev_dyer_pos = new_dyer_pos
		_prev_cam_pos = new_cam_pos
		_prev_cam_fov = _cam_fov
		_prev_cam_roll = _cam_roll
		_prev_shog_pos = new_shog_pos
		_interp_ready = true
	else:
		_prev_dyer_pos = _curr_dyer_pos
		_prev_cam_pos = _curr_cam_pos
		_prev_cam_fov = _curr_cam_fov
		_prev_cam_roll = _curr_cam_roll
		_prev_shog_pos = _curr_shog_pos
	_curr_dyer_pos = new_dyer_pos
	_curr_cam_pos = new_cam_pos
	_curr_cam_fov = _cam_fov
	_curr_cam_roll = _cam_roll
	_curr_shog_pos = new_shog_pos

	if rpg_fixed_camera_active:
		_prev_rpg_cam_pos = _rpg_cam_pos
		_prev_rpg_cam_look_at = _rpg_cam_look_at
		_prev_rpg_cam_fov = _rpg_cam_fov
		var ease_t := clampf(1.0 - exp(-6.5 * maxf(0.0, delta)), 0.0, 1.0)
		_rpg_cam_pos = _rpg_cam_pos.lerp(_rpg_cam_target_pos, ease_t)
		_rpg_cam_look_at = _rpg_cam_look_at.lerp(_rpg_cam_target_look_at, ease_t)
		_rpg_cam_fov = lerpf(_rpg_cam_fov, _rpg_cam_target_fov, ease_t)
		camera.position = _rpg_cam_pos
		camera.fov = _rpg_cam_fov
		camera.look_at(_rpg_cam_look_at, Vector3.UP)
	else:
		camera.position = new_cam_pos
		camera.fov = _cam_fov
		camera.rotation_degrees = Vector3(-6.0, 0.0, _cam_roll)


func _process(_delta: float) -> void:
	if _interp_ready:
		apply_render_interpolation(Engine.get_physics_interpolation_fraction())


func apply_render_interpolation(alpha: float) -> void:
	if not _interp_ready:
		return
	var t := clampf(alpha, 0.0, 1.0)
	if is_instance_valid(dyer_root):
		var dp := _prev_dyer_pos.lerp(_curr_dyer_pos, t)
		dyer_root.position = dp
		if campus_contact_shadow and is_instance_valid(campus_contact_shadow) and campus_contact_shadow.visible:
			campus_contact_shadow.position = Vector3(dp.x, CAMPUS_SHADOW_Y, dp.z)
	if is_instance_valid(camera):
		if rpg_fixed_camera_active:
			var cp := _prev_rpg_cam_pos.lerp(_rpg_cam_pos, t)
			var cl := _prev_rpg_cam_look_at.lerp(_rpg_cam_look_at, t)
			camera.position = cp
			camera.fov = lerpf(_prev_rpg_cam_fov, _rpg_cam_fov, t)
			camera.look_at(cl, Vector3.UP)
		else:
			camera.position = _prev_cam_pos.lerp(_curr_cam_pos, t)
			camera.fov = lerpf(_prev_cam_fov, _curr_cam_fov, t)
			camera.rotation_degrees = Vector3(-6.0, 0.0, lerpf(_prev_cam_roll, _curr_cam_roll, t))
	if is_instance_valid(shoggoth_root):
		shoggoth_root.position = _prev_shog_pos.lerp(_curr_shog_pos, t)


func reset_render_interpolation() -> void:
	_interp_ready = false


## Put the camera straight onto the Professor (used when a door leads to another room).
func snap_camera() -> void:
	if rpg_fixed_camera_active and is_instance_valid(camera):
		_rpg_cam_pos = _rpg_cam_target_pos
		_rpg_cam_look_at = _rpg_cam_target_look_at
		_rpg_cam_fov = _rpg_cam_target_fov
		_prev_rpg_cam_pos = _rpg_cam_pos
		_prev_rpg_cam_look_at = _rpg_cam_look_at
		_prev_rpg_cam_fov = _rpg_cam_fov
		camera.position = _rpg_cam_pos
		camera.fov = _rpg_cam_fov
		camera.look_at(_rpg_cam_look_at, Vector3.UP)
		reset_render_interpolation()
		return
	_cam_x = clampf(GameState.player_x + float(GameState.player_dir) * 1.15, 7.2, maxf(7.2, GameState.world_len - 7.2))
	_cam_y = 2.55
	reset_render_interpolation()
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
