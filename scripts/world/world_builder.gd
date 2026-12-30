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
	# Lake's Camp hero props (blender/build_camp_props.py)
	"camp_sled": "res://assets/models/prop_camp_sled.glb",
	"camp_specimen_tarp": "res://assets/models/prop_camp_specimen_tarp.glb",
	"camp_workbench": "res://assets/models/prop_camp_workbench.glb",
	"camp_cairn": "res://assets/models/prop_camp_cairn.glb",
	# Modular expedition architecture & prop kits (blender/build_expedition_kits.py)
	"kit_crate": "res://assets/models/kit_expedition_crate.glb",
	"kit_catwalk": "res://assets/models/kit_cyclopean_catwalk.glb",
	"kit_ice_shelf": "res://assets/models/kit_ice_shelf.glb",
	"kit_basalt_arch": "res://assets/models/kit_basalt_arch.glb",
	"tile_snow": "res://assets/models/tile_glacier_snow.glb",
	"tile_flagstone": "res://assets/models/tile_cyclopean_flagstone.glb",
	"kit_catwalk_corbel": "res://assets/models/kit_catwalk_corbel.glb",
	"kit_catwalk_pillar": "res://assets/models/kit_catwalk_pillar.glb",
	"kit_camp_stove": "res://assets/models/kit_camp_stove.glb",
	"kit_mural_frame": "res://assets/models/kit_mural_frame.glb",
	"kit_bulkhead_lever": "res://assets/models/kit_bulkhead_lever.glb",
	"kit_sea_beacon": "res://assets/models/kit_sea_beacon.glb",
	"kit_stair_steps": "res://assets/models/kit_stair_steps.glb",
	# v5.8 sculpted apparatus (the five field puzzles and the Chapter III astral pylon)
	"kit_apparatus_zann_pipe": "res://assets/models/kit_apparatus_zann_pipe.glb",
	"kit_apparatus_gilman_sextant": "res://assets/models/kit_apparatus_gilman_sextant.glb",
	"kit_apparatus_yith_scroll": "res://assets/models/kit_apparatus_yith_scroll.glb",
	"kit_apparatus_u29_hydrophone": "res://assets/models/kit_apparatus_u29_hydrophone.glb",
	"kit_apparatus_geology_assay": "res://assets/models/kit_apparatus_geology_assay.glb",
	"kit_astral_pylon": "res://assets/models/kit_astral_pylon.glb",
}

var _loaded_scenes: Dictionary = {}
var _zone_root: Node3D
var _prop_root: Node3D
var _world_env: WorldEnvironment
var _sun_light: DirectionalLight3D
var _rim_light: DirectionalLight3D
var _snow_particles: GPUParticles3D
var _stone_normal_tex: ImageTexture
var _ice_normal_tex: ImageTexture

var _prop_nodes: Dictionary = {}
## The one colour that means "this will hurt you". Nothing helpful uses it.
const COL_DANGER := Color(1.0, 0.27, 0.10)
## Scenery that is not a barrier keeps its front face behind this depth.
const LANE_BACK_Z := -0.12

var _ice_wall_nodes: Array[Node3D] = []
var _secret_wall_nodes: Array[Node3D] = []
var _crevasse_nodes: Array[Node3D] = []
var _steam_vent_nodes: Array[Dictionary] = []
var _bulkhead_nodes: Array[Dictionary] = []
var _occluder_entries: Array[Dictionary] = []
var faded_occluder_count: int = 0
var _platform_nodes: Array[Node3D] = []
var _last_dual_lantern: int = -1
var _low_tunnel_nodes: Array[Node3D] = []
var _fungal_nodes: Array[Node3D] = []
var _parallax_skyline_root: Node3D
var _beacon_lights: Array[OmniLight3D] = []
var _beacon_orbs: Array[MeshInstance3D] = []
var _pylon_lights: Array[OmniLight3D] = []
var _pylon_orbs: Array[MeshInstance3D] = []
var _gate_light: OmniLight3D
var _fx_time: float = 0.0
## Mist, light shafts, near snow and contact shadows of the expedition chapters (null in Chapter 0).
var expedition_air: ExpeditionAtmosphere
## When true, Chapter 0 Study uses dramatic RPG chiaroscuro lighting (low cool night ambient,
## zero directional wash, green banker's lamp key + rain-blue window secondary).
var rpg_study_lighting: bool = false


func _ready() -> void:
	for k in MODEL_PATHS.keys():
		if ResourceLoader.exists(MODEL_PATHS[k]):
			_loaded_scenes[k] = load(MODEL_PATHS[k])

	_build_procedural_normals()

	_zone_root = Node3D.new()
	_zone_root.name = "Zones3D"
	add_child(_zone_root)

	_prop_root = Node3D.new()
	_prop_root.name = "Props3D"
	add_child(_prop_root)

	_setup_environment()
	_setup_snow()
	apply_graphics_quality()


func _build_procedural_normals() -> void:
	# Synchronous ridged-fissure basalt normal map (tuned to avoid micro-specular fireflies)
	var rock_noise := FastNoiseLite.new()
	rock_noise.seed = 1931
	rock_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rock_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rock_noise.fractal_octaves = 3 # v5.4 second pass: one octave fewer, so fissures read but grain does not
	rock_noise.fractal_lacunarity = 2.1
	rock_noise.fractal_gain = 0.46
	rock_noise.frequency = 0.026
	var rock_img := rock_noise.get_seamless_image(256, 256)
	rock_img.bump_map_to_normal_map(2.2)
	# Mipmaps: without them the relief turns to per-pixel sparkle at a distance, and the ink pass
	# then outlines every sparkle as black stipple.
	rock_img.generate_mipmaps(true)
	_stone_normal_tex = ImageTexture.create_from_image(rock_img)

	# Crisp crystalline fracture normal map for glacial ice walls & snowdrifts
	var ice_noise := FastNoiseLite.new()
	ice_noise.seed = 3109
	ice_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	ice_noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	# Broad fracture plates (about 14 across the tile), not a fine crackle: the planes read, the grain does not
	ice_noise.frequency = 0.020
	var ice_img := ice_noise.get_seamless_image(256, 256)
	ice_img.bump_map_to_normal_map(1.8)
	ice_img.generate_mipmaps(true)
	_ice_normal_tex = ImageTexture.create_from_image(ice_img)


## Where a surface sits in the 2.5D staging, from its depth behind the walking lane:
## 0 = foreground / lane (full relief), 1 = far backdrop (quiet, matte, almost no relief).
const GRIT_NEAR_Z := -1.2
const GRIT_FAR_Z := -4.6


func _apply_surface_grit(node: Node, normal_tex: Texture2D, uv_scale: float = 0.42, min_roughness: float = 0.86, parent_xf: Transform3D = Transform3D.IDENTITY) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var aabb := mi.mesh.get_aabb()
			var depth_z := (xf * aabb.get_center()).z
			var recede := smoothstep(GRIT_NEAR_Z, GRIT_FAR_Z, depth_z)
			var horiz_span := maxf(aabb.size.x, aabb.size.z)
			var is_flat_floor := horiz_span > 1.2 and aabb.size.y < horiz_span * 0.20
			var nlow := mi.name.to_lower()
			if "floor" in nlow or "ground" in nlow or "snow" in nlow or "plane" in nlow or "water" in nlow:
				is_flat_floor = true

			for s in range(mi.mesh.get_surface_count()):
				var src_mat := mi.get_active_material(s)
				var mat: StandardMaterial3D
				if src_mat is StandardMaterial3D:
					mat = (src_mat as StandardMaterial3D).duplicate()
				else:
					mat = StandardMaterial3D.new()
				var mlow := mat.resource_name.to_lower()
				if "snow" in mlow or "water" in mlow or "floor" in mlow or "ground" in mlow:
					is_flat_floor = true
				# Keep emissive surfaces and custom albedo_texture materials (Study rug, art, clock, parchment) un-overwritten
				if not mat.emission_enabled and mat.albedo_texture == null:
					mat.normal_enabled = true
					mat.normal_texture = normal_tex
					# Three planes: crisp foreground relief, calmer midground, quiet backdrop
					mat.normal_scale = 0.14 if is_flat_floor else lerpf(0.46, 0.03, recede)
					mat.uv1_triplanar = true
					mat.uv1_world_triplanar = true
					mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
					if is_flat_floor and ("snow" in nlow or "snow" in mlow or mat.albedo_color.get_luminance() > 0.72):
						# Deep shadowy Antarctic twilight snow so Dyer and warm camp pools lead the eye
						mat.albedo_color = Color(
							minf(mat.albedo_color.r, 0.96) * 0.44,
							minf(mat.albedo_color.g, 0.96) * 0.52,
							minf(mat.albedo_color.b, 0.98) * 0.64,
							mat.albedo_color.a
						)
					elif not is_flat_floor and recede > 0.25:
						# Softly calm distant backdrop saturation & value contrast so Dyer's lane stays focal
						var col := mat.albedo_color
						var l := col.get_luminance()
						var calm := Color(l, l, l, col.a).lerp(Color(0.24, 0.27, 0.31, col.a), 0.18)
						mat.albedo_color = col.lerp(calm, clampf((recede - 0.25) * 0.34, 0.0, 0.26))
					if mat.metallic < 0.45:
						mat.roughness = maxf(mat.roughness, 0.96 if is_flat_floor else lerpf(min_roughness, 0.98, recede))
						mat.metallic_specular = 0.04 if is_flat_floor else lerpf(0.16, 0.03, recede)
				mi.set_surface_override_material(s, mat)
	for child in node.get_children():
		_apply_surface_grit(child, normal_tex, uv_scale, min_roughness, xf)


func _darken_snow_ground(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var src_mat := mi.get_active_material(s)
				var mat: StandardMaterial3D = (src_mat as StandardMaterial3D).duplicate() if src_mat is StandardMaterial3D else StandardMaterial3D.new()
				mat.albedo_color = Color(0.32, 0.40, 0.52, mat.albedo_color.a)
				mat.roughness = 0.98
				mat.metallic_specular = 0.03
				mi.set_surface_override_material(s, mat)
	for child in node.get_children():
		_darken_snow_ground(child)


func _setup_environment() -> void:
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.065, 0.105, 0.155)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.34, 0.45)
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.085, 0.125, 0.175)
	env.fog_density = 0.013
	# Forward+ depth & atmospheric lighting (guarded so gl_compatibility/mobile logs zero warnings)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = 1.15
		# v5.8 desktop Vulkan tuning: a little less occlusion with a harder falloff (it stays in the
		# crevices instead of greying whole floors) and less of it under direct light, so lantern
		# pools, Dyer and dark basalt keep their separation.
		env.ssao_intensity = 1.25
		env.ssao_power = 1.8
		env.ssao_detail = 0.65
		env.ssao_light_affect = 0.12
		env.ssil_enabled = true
		env.ssil_radius = 4.2
		env.ssil_intensity = 0.80 # was 0.55: more bounce out of lit snow and lamp pools into the shadow side
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.016
		env.volumetric_fog_albedo = Color(0.68, 0.78, 0.90)
		env.volumetric_fog_emission = Color(0.012, 0.020, 0.030)
		env.volumetric_fog_anisotropy = 0.58
		env.volumetric_fog_length = 42.0
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_bloom = 0.06
	_world_env.environment = env
	add_child(_world_env)

	# Harsh low-angle raking Antarctic sun throwing sharp faceted shadows
	_sun_light = DirectionalLight3D.new()
	_sun_light.light_color = Color(0.84, 0.90, 0.98)
	_sun_light.light_energy = 1.42
	_sun_light.rotation_degrees = Vector3(-30.0, -52.0, 0.0)
	_sun_light.shadow_enabled = true
	_sun_light.shadow_bias = 0.03
	_sun_light.shadow_blur = 1.35
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun_light.directional_shadow_blend_splits = true
	add_child(_sun_light)

	# Cold glacial rim backlight carving razor-sharp silhouettes on peaks, ruins, and explorers
	_rim_light = DirectionalLight3D.new()
	_rim_light.light_color = Color(0.46, 0.72, 0.94)
	_rim_light.light_energy = 0.74
	_rim_light.rotation_degrees = Vector3(-20.0, 150.0, 0.0)
	_rim_light.shadow_enabled = false
	add_child(_rim_light)


func _setup_snow() -> void:
	_snow_particles = GPUParticles3D.new()
	_snow_particles.amount = 260
	_snow_particles.lifetime = 2.8
	_snow_particles.visibility_aabb = AABB(Vector3(-30, -2, -12), Vector3(60, 18, 24))

	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(16.0, 0.5, 5.0)
	mat.direction = Vector3(-0.95, -1.0, 0.0)
	mat.spread = 9.0
	mat.initial_velocity_min = 4.5
	mat.initial_velocity_max = 7.5
	mat.gravity = Vector3(-2.4, -1.8, 0.0)
	mat.scale_min = 0.55
	mat.scale_max = 1.15
	_snow_particles.process_material = mat

	# Sharp wind-driven sleet streaks instead of soft floating dots
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.095, 0.018)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.84, 0.91, 0.96, 0.68)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = smat
	_snow_particles.draw_pass_1 = mesh
	_snow_particles.position = Vector3(6.0, 9.5, 1.5)
	add_child(_snow_particles)


func rebuild_world() -> void:
	for c in _zone_root.get_children():
		_zone_root.remove_child(c)
		c.queue_free()
	for c in _prop_root.get_children():
		_prop_root.remove_child(c)
		c.queue_free()
	_prop_nodes.clear()
	_ice_wall_nodes.clear()
	_secret_wall_nodes.clear()
	_crevasse_nodes.clear()
	_steam_vent_nodes.clear()
	_bulkhead_nodes.clear()
	_platform_nodes.clear()
	_last_dual_lantern = -1
	_low_tunnel_nodes.clear()
	_fungal_nodes.clear()
	_parallax_skyline_root = null
	_beacon_lights.clear()
	_beacon_orbs.clear()
	_pylon_lights.clear()
	_pylon_orbs.clear()
	_gate_light = null

	expedition_air = null
	# Only the chapters that have a palette get the expedition air; the campus and the later expeditions keep their own look
	if ExpeditionAtmosphere.palette_for(GameState.chapter, false) != "":
		expedition_air = ExpeditionAtmosphere.new()
		_zone_root.add_child(expedition_air)
		expedition_air.build()

	# Distant 2.5D parallax skylines (Chapter I Elder City towers; Chapter III Range Beyond the Mountains; Chapter IV Arkham gables)
	if GameState.chapter == 1:
		_parallax_skyline_root = _build_parallax_elder_skyline()
		_zone_root.add_child(_parallax_skyline_root)
	elif GameState.chapter == 3:
		_parallax_skyline_root = _build_parallax_violet_rim_skyline()
		_zone_root.add_child(_parallax_skyline_root)
	elif GameState.chapter == 4:
		_parallax_skyline_root = MiskatonicBuilder.build_arkham_skyline()
		_zone_root.add_child(_parallax_skyline_root)

	# Deep dark bedrock under-plane dropped well below y=0.0 to eliminate all Z-fighting
	var floor_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(GameState.world_len + 28.0, 0.6, 16.0)
	var fmat := StandardMaterial3D.new()
	if GameState.chapter == 2:
		fmat.albedo_color = Color(0.035, 0.085, 0.105)
		fmat.roughness = 0.44
		fmat.metallic_specular = 0.25
	elif GameState.chapter == 3:
		fmat.albedo_color = Color(0.032, 0.026, 0.055)
		fmat.roughness = 0.78
		fmat.metallic_specular = 0.18
	elif GameState.chapter in [0, 4]:
		fmat.albedo_color = Color(0.11, 0.09, 0.08)
		fmat.roughness = 0.84
		fmat.metallic_specular = 0.14
	elif GameState.chapter in [5, 6]:
		fmat.albedo_color = TownBuilder.bedrock_color(GameState.chapter)
		fmat.roughness = 0.90
		fmat.metallic_specular = 0.10
	elif GameState.chapter in [7, 8]:
		fmat.albedo_color = WeirdTalesScenery.bedrock_color(GameState.chapter)
		fmat.roughness = 0.90
		fmat.metallic_specular = 0.10
	else:
		fmat.albedo_color = Color(0.11, 0.14, 0.17)
		fmat.roughness = 0.92
		fmat.metallic_specular = 0.12
	fmat.normal_enabled = true
	fmat.normal_texture = _stone_normal_tex
	fmat.normal_scale = 0.65
	fmat.uv1_triplanar = true
	fmat.uv1_world_triplanar = true
	fmat.uv1_scale = Vector3(0.36, 0.36, 0.36)
	box.material = fmat
	floor_mesh.mesh = box
	floor_mesh.position = Vector3(GameState.world_len * 0.5, -0.52, 0.0)
	_zone_root.add_child(floor_mesh)

	# Instantiate real 3D Blender .glb, Violet Rim, or Miskatonic University architecture for every zone
	for z in GameState.zones:
		var ztype: String = z["type"]
		var cx: float = float(z["x0"]) + GameState.ZONE_LEN * 0.5
		if ztype == "rim":
			var rim_bay := _build_violet_rim_bay(cx, int(z["index"]))
			_zone_root.add_child(rim_bay)
			var rl := OmniLight3D.new()
			rl.light_color = Color(0.62, 0.38, 0.98)
			rl.light_energy = 1.45
			rl.omni_range = 13.5
			rl.position = Vector3(cx, 2.7, -2.6)
			_zone_root.add_child(rl)
			continue
		if ztype.begins_with("miskatonic_"):
			var mu_bay := MiskatonicBuilder.build_miskatonic_bay(cx, ztype, int(z["index"]))
			if GameState.chapter != 0:
				_apply_surface_grit(mu_bay, _stone_normal_tex, 0.40, 0.86)
			_zone_root.add_child(mu_bay)
			continue

		# Innsmouth and Dunwich have their own ground, backdrop and props, not the Antarctic scenes
		var is_town_zone := TownBuilder.handles(ztype)
		if is_town_zone:
			_zone_root.add_child(TownBuilder.build_bay(cx, ztype, int(z["index"])))
		# So do glacial Commoriom and the Black Stone's mountain (recognised by archetype, Chapters VII and VIII only)
		var weird_key := WeirdTalesScenery.key_for(z, GameState.chapter)
		if weird_key != "":
			is_town_zone = true
			_zone_root.add_child(WeirdTalesScenery.build_bay(cx, weird_key, int(z["index"])))

		var key := "glacier"
		if ztype == "sea":
			key = "sea"
		elif ztype == "gate":
			key = "gate"
		elif ztype == "camp":
			key = "camp"
		elif bool(z["indoor"]):
			key = "ruins" if int(z["index"]) % 2 == 0 else "ruins_b"

		if not is_town_zone and _loaded_scenes.has(key):
			var inst: Node3D = _loaded_scenes[key].instantiate()
			inst.position = Vector3(cx, 0.0, -2.2)
			# Gently scale X so adjacent bays overlap cleanly with zero seam gaps
			inst.scale = Vector3(0.76, 0.90, 0.85)
			if ztype not in ["camp", "gate"] and int(z["index"]) % 2 == 1:
				inst.scale.x *= -1.0
			var use_tex: Texture2D = _ice_normal_tex if key in ["glacier", "camp"] else _stone_normal_tex
			var min_r: float = 0.62 if key == "sea" else 0.88
			_apply_surface_grit(inst, use_tex, 0.38, min_r)
			_zone_root.add_child(inst)
			_clear_walk_lane(inst)

		# Sculpted 3D ground tiles (wind-carved Antarctic snowdrifts outdoors; cracked five-sided flagstones in ruins)
		if not is_town_zone and GameState.chapter == 1:
			var tile_key := "tile_snow" if key in ["camp", "glacier"] else ("tile_flagstone" if key in ["ruins", "ruins_b", "gate"] else "")
			if tile_key != "" and _loaded_scenes.has(tile_key):
				var tile_y := -0.008 if tile_key == "tile_snow" else 0.0
				for t_i in range(2):
					var t_node := _camp_model(tile_key)
					t_node.name = "GroundTile_%d_%d" % [int(z["index"]), t_i]
					t_node.position = Vector3(float(z["x0"]) + 4.0 + float(t_i) * 8.0, tile_y, 0.0)
					if tile_key == "tile_snow":
						_darken_snow_ground(t_node)
					_zone_root.add_child(t_node)

		# Moody, calibrated architectural pool lights so carved star reliefs & arches read crisply
		if ztype == "anomaly":
			var al := OmniLight3D.new()
			al.light_color = Color(0.28, 0.74, 0.88)
			al.light_energy = 1.55
			al.omni_range = 10.5
			al.position = Vector3(cx, 3.6, -0.6)
			_zone_root.add_child(al)
		elif z["archetype"] is Dictionary and not (z["archetype"] as Dictionary).is_empty():
			var arch: Dictionary = z["archetype"]
			var zl := OmniLight3D.new()
			zl.light_color = arch["tint"].lightened(0.45)
			zl.light_energy = 1.05
			zl.omni_range = 9.5
			zl.position = Vector3(cx, 4.0, -1.2)
			_zone_root.add_child(zl)
		elif ztype == "sea":
			var sl := OmniLight3D.new()
			sl.light_color = Color(0.26, 0.78, 0.84)
			sl.light_energy = 1.45
			sl.omni_range = 13.0
			sl.position = Vector3(cx, 1.5, -3.2)
			_zone_root.add_child(sl)

	if GameState.chapter != 0:
		var cover_script := preload("res://scripts/world/depth_cover_props.gd")
		cover_script.build(_prop_root, GameState.chapter, GameState.world_len)

	# Shadowed hiding alcoves tailored to each chapter's architecture (Antarctic basalt vs. Colonial wharf doorway / fieldstone cellar / Carpathian ruin)
	for a in GameState.alcoves:
		var alc := _build_biome_alcove(float(a["x"]))
		if alc:
			_prop_root.add_child(alc)

	# Multi-tier 3D walkable platforms (five-sided basalt catwalks, crumbling stairs, glacial ice shelves)
	for plat in GameState.platforms:
		var pnode := _build_platform(plat)
		_prop_root.add_child(pnode)
		_platform_nodes.append(pnode)

	# Low crawl / crouch-slide arch tunnels
	for tun in GameState.low_tunnels:
		var tnode := _build_low_tunnel(tun)
		_prop_root.add_child(tnode)
		_low_tunnel_nodes.append(tnode)

	# Interactable 3D props (including elevated upper-tier pickups)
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

	# Outdoor Glacial Windbreak Cairns (shelter during katabatic whiteout gusts)
	for wb in GameState.windbreaks:
		_prop_root.add_child(_build_windbreak(float(wb["x"])))

	# Outdoor Glacial Crevasse Ice Bridges
	for cr in GameState.crevasses:
		var cnode := _build_crevasse(float(cr["x"]), float(cr["w"]))
		_prop_root.add_child(cnode)
		_crevasse_nodes.append(cnode)

	# Indoor / Sea Geothermal Steam Vents
	for sv in GameState.steam_vents:
		var sv_dict := _build_steam_vent(float(sv["x"]))
		_prop_root.add_child(sv_dict["root"])
		_steam_vent_nodes.append(sv_dict)

	# Five-Sided Basalt Portcullis Bulkheads
	var fp_lights := RenderingServer.get_current_rendering_method() == "forward_plus"
	for bh in GameState.bulkheads:
		var bh_dict := _build_bulkhead(float(bh["x"]))
		if fp_lights:
			var bl := OmniLight3D.new()
			bl.name = "BulkheadSconceLight"
			bl.light_color = Color(0.98, 0.68, 0.32)
			bl.light_energy = 1.4
			bl.omni_range = 6.2
			bl.omni_attenuation = 1.4
			bl.position = Vector3(0.0, 2.85, 0.45)
			(bh_dict["root"] as Node3D).add_child(bl)
		_prop_root.add_child(bh_dict["root"])
		_bulkhead_nodes.append(bh_dict)

	MiskatonicBuilder.build_campus_props(_prop_root, _fungal_nodes)
	refresh_prop_visuals()
	_apply_part5_visual_polish()
	_index_occluders()
	apply_graphics_quality()


func _apply_part5_visual_polish() -> void:
	var ch := GameState.chapter
	# 1. Lake's Camp: replace neon-looking cyan vertical spire strips with frosted pale ice
	#    and lift wrecked ski-plane contrast against the polar fog.
	if ch == 1:
		for n in find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var nlow := mi.name.to_lower()
			for s in range(mi.mesh.get_surface_count()):
				var mat := (mi.get_surface_override_material(s) if mi.get_surface_override_material(s) != null else mi.mesh.surface_get_material(s)) as StandardMaterial3D
				if mat == null:
					continue
				var is_neon_cyan := mat.emission_enabled and mat.emission.b > 0.65 and mat.emission.g > 0.60 and mat.emission.r < 0.55 and mat.emission_energy_multiplier >= 0.50
				if is_neon_cyan and not ("lens" in nlow or "lamp" in nlow or "orb" in nlow or "beacon" in nlow):
					var ice := mat.duplicate() as StandardMaterial3D
					ice.emission_enabled = false
					ice.albedo_color = Color(0.50, 0.64, 0.76)
					ice.roughness = 0.64
					ice.metallic = 0.04
					mi.set_surface_override_material(s, ice)
				elif "plane" in nlow or "fuselage" in nlow or "dornier" in nlow or "wing" in nlow or "tail" in nlow:
					var pm := mat.duplicate() as StandardMaterial3D
					if "red" in nlow or "stripe" in nlow or "cowling" in nlow or pm.albedo_color.r > pm.albedo_color.b + 0.12:
						pm.albedo_color = Color(0.74, 0.20, 0.15) # bold weathered Miskatonic crimson markings
					elif "snow" in nlow:
						pm.albedo_color = pm.albedo_color.darkened(0.28)
					else:
						pm.albedo_color = Color(0.32, 0.36, 0.42) # dark weathered duralumin cuts sharply against pale polar mist
					pm.roughness = 0.58
					pm.metallic = 0.24
					pm.metallic_specular = 0.24
					mi.set_surface_override_material(s, pm)
				elif "rock" in nlow or "boulder" in nlow or "cairn" in nlow:
					var rm := mat.duplicate() as StandardMaterial3D
					rm.roughness = 0.96
					rm.metallic = 0.0
					rm.metallic_specular = 0.08
					rm.albedo_color = rm.albedo_color.lerp(Color(0.32, 0.38, 0.44), 0.35)
					rm.normal_enabled = true
					rm.normal_texture = _stone_normal_tex
					rm.normal_scale = 1.65
					mi.set_surface_override_material(s, rm)
		_build_camp_snow_details()

	# Stage 4: Apply Lake's Camp focal lighting & surface detail across Chapters I-IV
	if ch in [1, 2, 3, 4]:
		_build_expedition_focal_and_surface_details(ch)

	# 2. Commoriom: prevent the right-side floor behind the arch from blowing out to white
	if ch == 7:
		for n in find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var nlow := mi.name.to_lower()
			if "floor" in nlow or "ground" in nlow or "tile" in nlow or "slab" in nlow:
				for s in range(mi.mesh.get_surface_count()):
					var mat := (mi.get_surface_override_material(s) if mi.get_surface_override_material(s) != null else mi.mesh.surface_get_material(s)) as StandardMaterial3D
					if mat == null:
						continue
					var fm := mat.duplicate() as StandardMaterial3D
					fm.roughness = maxf(fm.roughness, 0.84)
					fm.metallic_specular = minf(fm.metallic_specular, 0.14)
					mi.set_surface_override_material(s, fm)

	# 3. Chapters V-VIII: distinct walkway & crate palette cohesion (on top of bespoke geometry)
	if ch in [5, 6, 7, 8]:
		var walk_tint := Color(0.24, 0.34, 0.32) # V: brine-weathered wharf timber
		var crate_tint := Color(0.26, 0.32, 0.28)
		match ch:
			6:
				walk_tint = Color(0.40, 0.29, 0.20) # VI: aged New England barn oak & fieldstone
				crate_tint = Color(0.42, 0.30, 0.20)
			7:
				walk_tint = Color(0.22, 0.32, 0.50) # VII: frost-rimmed Hyperborean obsidian
				crate_tint = Color(0.24, 0.34, 0.48)
			8:
				walk_tint = Color(0.32, 0.20, 0.21) # VIII: charred Carpathian ironwood & slate
				crate_tint = Color(0.30, 0.19, 0.17)
		for pnode in _platform_nodes:
			for n in pnode.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				if mi.mesh == null:
					continue
				for s in range(mi.mesh.get_surface_count()):
					var mat := (mi.get_surface_override_material(s) if mi.get_surface_override_material(s) != null else mi.mesh.surface_get_material(s)) as StandardMaterial3D
					if mat == null or mat.emission_enabled:
						continue
					var wm := mat.duplicate() as StandardMaterial3D
					wm.albedo_color = wm.albedo_color.lerp(walk_tint, 0.22)
					mi.set_surface_override_material(s, wm)
		for hid in _prop_nodes.keys():
			if not ("crate" in String(hid).to_lower()):
				continue
			var cnode := _prop_nodes[hid] as Node3D
			if cnode == null:
				continue
			for n in cnode.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				if mi.mesh == null:
					continue
				for s in range(mi.mesh.get_surface_count()):
					var mat := (mi.get_surface_override_material(s) if mi.get_surface_override_material(s) != null else mi.mesh.surface_get_material(s)) as StandardMaterial3D
					if mat == null or mat.emission_enabled:
						continue
					var cm := mat.duplicate() as StandardMaterial3D
					cm.albedo_color = cm.albedo_color.lerp(crate_tint, 0.20)
					mi.set_surface_override_material(s, cm)


func _build_expedition_focal_and_surface_details(ch: int) -> void:
	if _prop_root == null:
		return
	var det_root := Node3D.new()
	det_root.name = "ExpeditionSurfaceAndFocalDetails"
	_prop_root.add_child(det_root)

	# 1. Single-focal-point warm/vivid pool lights anchored on chapter landmarks & usable props
	#    so darker surrounds read like the Professor's Study and Lake's Camp.
	for z in GameState.zones:
		var ztype: String = String(z.get("type", ""))
		var x0: float = float(z.get("x0", 0.0))
		var cx: float = x0 + GameState.ZONE_LEN * 0.5
		if ch == 1 and bool(z.get("indoor", false)):
			# Focused warm amber floor-brazier / mural pool against dark basalt vaults
			var rl := OmniLight3D.new()
			rl.name = "RuinsFocalPool_%d" % int(z.get("index", 0))
			rl.light_color = Color(0.96, 0.68, 0.36)
			rl.light_energy = 1.9
			rl.omni_range = 7.2
			rl.omni_attenuation = 1.85
			rl.position = Vector3(cx - 1.2, 2.3, 0.85)
			det_root.add_child(rl)
		elif ch == 2:
			# Focused warm-teal thermal pool along the subterranean sea causeway
			var sl := OmniLight3D.new()
			sl.name = "SeaFocalPool_%d" % int(z.get("index", 0))
			sl.light_color = Color(0.95, 0.66, 0.34) if int(z.get("index", 0)) % 2 == 0 else Color(0.32, 0.88, 0.90)
			sl.light_energy = 2.3
			sl.omni_range = 7.8
			sl.omni_attenuation = 1.75
			sl.position = Vector3(cx, 2.4, 0.9)
			det_root.add_child(sl)
		elif ch == 3:
			# Focused warm-amber expedition flare-pool contrasting the darkened violet stone
			var vl := OmniLight3D.new()
			vl.name = "RimFocalPool_%d" % int(z.get("index", 0))
			vl.light_color = Color(1.0, 0.72, 0.38) if int(z.get("index", 0)) % 2 == 0 else Color(0.76, 0.46, 1.0)
			vl.light_energy = 2.5
			vl.omni_range = 7.6
			vl.omni_attenuation = 1.85
			vl.position = Vector3(cx + 0.8, 2.5, 0.85)
			det_root.add_child(vl)
		elif ch == 4 and ztype.begins_with("miskatonic_"):
			# Warm brass reading-lamp focal pool in the darkened blackout halls
			var ml := OmniLight3D.new()
			ml.name = "BlackoutFocalPool_%d" % int(z.get("index", 0))
			ml.light_color = Color(1.0, 0.74, 0.38)
			ml.light_energy = 2.1
			ml.omni_range = 7.0
			ml.omni_attenuation = 1.80
			ml.position = Vector3(cx - 0.6, 2.35, 0.85)
			det_root.add_child(ml)

	# 2. Ground surface detail (rubble stones, frost drifts, wet tide-line scree, blackout debris)
	#    strictly behind or flush with the lane so silhouettes stay crisp and nothing blocks movement.
	var rock_col := Color(0.18, 0.22, 0.26)
	var rock_rough := 0.95
	if ch == 2:
		rock_col = Color(0.10, 0.20, 0.24)
		rock_rough = 0.48
	elif ch == 3:
		rock_col = Color(0.17, 0.14, 0.24)
		rock_rough = 0.92
	elif ch == 4:
		rock_col = Color(0.24, 0.18, 0.14)
		rock_rough = 0.88
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = rock_col
	rock_mat.roughness = rock_rough
	rock_mat.metallic = 0.0
	rock_mat.metallic_specular = 0.12 if ch != 2 else 0.45
	rock_mat.normal_enabled = true
	rock_mat.normal_texture = _stone_normal_tex
	rock_mat.normal_scale = 1.2

	var frost_mat := StandardMaterial3D.new()
	frost_mat.albedo_color = Color(0.56, 0.66, 0.74) if ch != 3 else Color(0.46, 0.40, 0.58)
	frost_mat.roughness = 0.94
	frost_mat.metallic_specular = 0.04

	var step_x := 5.5
	var rx := 6.0
	var idx := 0
	while rx < GameState.world_len - 4.0:
		if ch == 1 and rx < GameState.ruins_start_x:
			rx += step_x
			idx += 1
			continue
		var rz := -1.55 - float(idx % 3) * 0.35
		if ch == 4:
			# Fallen stacked book / plaster splinter behind walk lane in storm blackout
			var deb := _make_box(Vector3(0.46, 0.10, 0.34), Color(0.32, 0.22, 0.16) if idx % 2 == 0 else Color(0.48, 0.44, 0.36), 0.90)
			deb.position = Vector3(rx, 0.05, rz)
			deb.rotation_degrees.y = float((idx * 29) % 50 - 25)
			deb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			det_root.add_child(deb)
		else:
			# Low angular scree stone + soft banked frost/slime patch behind walk lane
			var st := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.32
			sp.height = 0.52
			sp.radial_segments = 7
			sp.rings = 4
			sp.material = rock_mat
			st.mesh = sp
			st.scale = Vector3(1.1 + float(idx % 3) * 0.32, 0.48 + float(idx % 2) * 0.22, 0.85)
			st.position = Vector3(rx, 0.08, rz)
			st.rotation_degrees.y = float((idx * 37) % 180)
			st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			det_root.add_child(st)
			if idx % 2 == 0:
				var dr := MeshInstance3D.new()
				var ds := SphereMesh.new()
				ds.radius = 0.55
				ds.height = 0.20
				ds.radial_segments = 10
				ds.rings = 4
				ds.material = frost_mat
				dr.mesh = ds
				dr.scale = Vector3(1.5, 0.35, 0.72)
				dr.position = Vector3(rx + 0.55, 0.015, rz + 0.18)
				dr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				det_root.add_child(dr)
		rx += step_x
		idx += 1


func _build_camp_snow_details() -> void:
	if _prop_root == null:
		return
	var snow_root := Node3D.new()
	snow_root.name = "CampSnowDetails"
	_prop_root.add_child(snow_root)

	# Warm focal key light anchored on Lake's Camp stove/tent (Study-style single focal pool)
	var focal := OmniLight3D.new()
	focal.name = "CampFocalWarmLight"
	focal.light_color = Color(1.0, 0.72, 0.36)
	focal.light_energy = 4.2
	focal.omni_range = 10.5
	focal.omni_attenuation = 1.65
	focal.position = Vector3(GameState.stove_x + 1.2, 2.2, 1.35)
	snow_root.add_child(focal)

	# Matte cool-shadowed snow material for wind ridges & banked drifts
	var drift_mat := StandardMaterial3D.new()
	drift_mat.albedo_color = Color(0.70, 0.76, 0.82)
	drift_mat.roughness = 0.94
	drift_mat.metallic = 0.0
	drift_mat.metallic_specular = 0.08
	drift_mat.normal_enabled = true
	drift_mat.normal_texture = _stone_normal_tex
	drift_mat.normal_scale = 0.35

	# Banked snow drifts against the stove, tent, and supply crates
	var drifts := [
		[GameState.stove_x - 0.85, -0.45, Vector3(1.15, 0.24, 0.72)],
		[GameState.stove_x + 2.85, -1.35, Vector3(2.20, 0.34, 1.05)],
		[11.0, -0.85, Vector3(1.85, 0.28, 0.88)],
		[15.6, -1.10, Vector3(2.40, 0.36, 1.12)],
		[18.8, -0.65, Vector3(1.65, 0.22, 0.80)],
	]
	for i in range(drifts.size()):
		var d: Array = drifts[i]
		var dm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 14
		sm.rings = 7
		sm.material = drift_mat
		dm.mesh = sm
		dm.name = "CampSnowDrift_%d" % i
		dm.scale = d[2]
		dm.position = Vector3(float(d[0]), 0.04, float(d[1]))
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		snow_root.add_child(dm)

	# Soft tapered wind-sculpted sastrugi snow ripples (rounded ellipsoids so they never draw rectangular ink boxes)
	var ridge_mat := StandardMaterial3D.new()
	ridge_mat.albedo_color = Color(0.66, 0.74, 0.82)
	ridge_mat.roughness = 0.96
	ridge_mat.metallic_specular = 0.02
	for r_i in range(6):
		var rx := 3.2 + float(r_i) * 3.1
		var rz := -0.75 if (r_i % 2 == 0) else 0.72
		var rm := MeshInstance3D.new()
		var sm_r := SphereMesh.new()
		sm_r.radius = 0.5
		sm_r.height = 1.0
		sm_r.radial_segments = 12
		sm_r.rings = 5
		sm_r.material = ridge_mat
		rm.mesh = sm_r
		rm.name = "CampWindRidge_%d" % r_i
		rm.scale = Vector3(2.1 + float(r_i % 2) * 0.6, 0.055, 0.48)
		rm.position = Vector3(rx, -0.004, rz)
		rm.rotation_degrees.y = -9.0 + float(r_i % 3) * 4.5
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		snow_root.add_child(rm)

	# Subtle boot footprint trail leading from Lake's Camp tent out toward the wrecked sled
	var print_mat := StandardMaterial3D.new()
	print_mat.albedo_color = Color(0.46, 0.54, 0.64)
	print_mat.roughness = 0.98
	print_mat.metallic_specular = 0.02
	for f_i in range(16):
		var fx := 5.2 + float(f_i) * 0.92
		var fz := 0.08 if (f_i % 2 == 0) else -0.10
		var fp := MeshInstance3D.new()
		var fbm := BoxMesh.new()
		fbm.size = Vector3(0.28, 0.012, 0.13)
		fbm.material = print_mat
		fp.mesh = fbm
		fp.name = "CampFootprint_%d" % f_i
		fp.position = Vector3(fx, 0.008, fz)
		fp.rotation_degrees.y = 4.0 if (f_i % 2 == 0) else -4.0
		fp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		snow_root.add_child(fp)


func _collect_subtree_meshes(node: Node, parent_xf: Transform3D, out_meshes: Array, out_bounds: Dictionary) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var wb: AABB = xf * mi.mesh.get_aabb()
			if out_bounds["empty"]:
				out_bounds["aabb"] = wb
				out_bounds["empty"] = false
			else:
				out_bounds["aabb"] = (out_bounds["aabb"] as AABB).merge(wb)
			out_meshes.append(mi)
	for child in node.get_children():
		_collect_subtree_meshes(child, xf, out_meshes, out_bounds)


func _register_occluder_subtree(node: Node3D, parent_xf: Transform3D, kind: String) -> void:
	var meshes: Array = []
	var bounds := {"empty": true, "aabb": AABB()}
	_collect_subtree_meshes(node, parent_xf, meshes, bounds)
	if bounds["empty"] or meshes.is_empty():
		return
	var wb: AABB = bounds["aabb"]
	var orig_overrides: Array = []
	for mi_v in meshes:
		var mi := mi_v as MeshInstance3D
		var surf_orig: Array = []
		for s in range(mi.mesh.get_surface_count()):
			surf_orig.append(mi.get_surface_override_material(s))
		orig_overrides.append(surf_orig)
	_occluder_entries.append({
		"node": node,
		"kind": kind,
		"aabb": wb,
		"meshes": meshes,
		"orig_overrides": orig_overrides,
		"fade_mat": null,
		"fade_t": 0.0,
		"faded": false,
	})


func _index_occluders() -> void:
	_occluder_entries.clear()
	faded_occluder_count = 0
	var seen_nodes := {}

	# 1. All foreground 2.5D cover props & overhead framing props (FgCover_*, FgSilhouette_*)
	var cover_root: Node3D = null
	for pchild in _prop_root.get_children():
		if pchild is Node3D and pchild.name == "DepthCoverProps" and not pchild.is_queued_for_deletion():
			cover_root = pchild as Node3D
	if cover_root != null:
		var cxf := _prop_root.transform * cover_root.transform
		for child in cover_root.get_children():
			if child is Node3D and not child.is_queued_for_deletion():
				_register_occluder_subtree(child as Node3D, cxf, "cover")
				seen_nodes[child.get_instance_id()] = true

	# 2. Walkable platforms / decks / stairs (faded ONLY when Dyer is behind them at deeper z,
	# never while standing on top of them)
	for pnode in _platform_nodes:
		if is_instance_valid(pnode) and not pnode.is_queued_for_deletion():
			_register_occluder_subtree(pnode, _prop_root.transform, "deck")
			seen_nodes[pnode.get_instance_id()] = true

	# 3. Any standalone foreground pillars / props in _zone_root whose center sits in front of lane (z > 0.45)
	_scan_foreground_occluders(_zone_root, _zone_root.transform, seen_nodes)


func _scan_foreground_occluders(node: Node, parent_xf: Transform3D, seen_nodes: Dictionary) -> void:
	if node == _parallax_skyline_root or node.is_queued_for_deletion():
		return
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D and not seen_nodes.has(node.get_instance_id()):
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var nlow := mi.name.to_lower()
			var skip := ("floor" in nlow or "ground" in nlow or "snow" in nlow or "water" in nlow or "plane" in nlow or "rug" in nlow or "sky" in nlow)
			if not skip:
				var wb: AABB = xf * mi.mesh.get_aabb()
				var center_z := wb.position.z + wb.size.z * 0.5
				var is_flat := maxf(wb.size.x, wb.size.z) > 2.4 and wb.size.y < 0.25
				if not is_flat and center_z > 0.45 and wb.size.y > 0.35 and wb.size.x < 4.8 and wb.position.y < 3.2:
					var surf_orig: Array = []
					for s in range(mi.mesh.get_surface_count()):
						surf_orig.append(mi.get_surface_override_material(s))
					_occluder_entries.append({
						"node": mi,
						"kind": "pillar",
						"aabb": wb,
						"meshes": [mi],
						"orig_overrides": [surf_orig],
						"fade_mat": null,
						"fade_t": 0.0,
						"faded": false,
					})
					seen_nodes[mi.get_instance_id()] = true
	for child in node.get_children():
		_scan_foreground_occluders(child, xf, seen_nodes)


const OCCLUDER_FADE_SEC := 0.15
const OCCLUDER_FADE_MIN_ALPHA := 0.20
const OCCLUDER_FADE_TINT := Color(0.76, 0.80, 0.86, 1.0)


func _ensure_fade_mat(entry: Dictionary) -> StandardMaterial3D:
	var fm: StandardMaterial3D = entry["fade_mat"] as StandardMaterial3D
	if fm != null:
		return fm
	# One uniform, light-tinted material with DEPTH_DRAW_ALWAYS so overlapping internal crate boards
	# or beams never double-blend into patchy see-through blotches across Dyer's legs.
	fm = StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	fm.cull_mode = BaseMaterial3D.CULL_BACK
	fm.metallic = 0.0
	fm.roughness = 1.0
	fm.albedo_color = Color(OCCLUDER_FADE_TINT.r, OCCLUDER_FADE_TINT.g, OCCLUDER_FADE_TINT.b, OCCLUDER_FADE_MIN_ALPHA)
	entry["fade_mat"] = fm
	return fm


## Fades any foreground pillar, cover prop, or blocking deck positioned between the camera and Dyer
## smoothly over OCCLUDER_FADE_SEC (0.15s) to one even, light tint. Works identically in Forward+
## and gl_compatibility. Pass dt < 0 for an immediate snap (used by deterministic single-step checks).
func update_occluder_fades(player_pos: Vector3, dt: float = -1.0) -> bool:
	var count := 0
	var d_min_x := player_pos.x - 0.58
	var d_max_x := player_pos.x + 0.58
	var d_min_y := player_pos.y + 0.08
	var d_max_y := player_pos.y + 1.88
	var fade_step := 1.0 if dt < 0.0 else clampf(dt / OCCLUDER_FADE_SEC, 0.0, 1.0)

	for entry in _occluder_entries:
		var root_v = entry["node"]
		if not is_instance_valid(root_v):
			continue
		var root_node := root_v as Node
		if root_node == null or root_node.is_queued_for_deletion():
			continue
		var wb: AABB = entry["aabb"]
		var kind: String = String(entry["kind"])
		var occ_min_x := wb.position.x - 0.32
		var occ_max_x := wb.position.x + wb.size.x + 0.32
		var occ_min_y := wb.position.y
		var occ_max_y := wb.position.y + wb.size.y
		var occ_center_z := wb.position.z + wb.size.z * 0.5
		var occ_max_z := wb.position.z + wb.size.z

		var z_in_front := (occ_max_z > player_pos.z + 0.15 and player_pos.z < -0.18) if kind == "deck" else (occ_center_z > player_pos.z + 0.25)
		var x_overlap := d_max_x >= occ_min_x and d_min_x <= occ_max_x
		var y_overlap := d_max_y >= occ_min_y and d_min_y <= occ_max_y
		var standing_on := kind == "deck" and player_pos.y >= occ_max_y - 0.16
		var should_fade := z_in_front and x_overlap and y_overlap and not standing_on

		if should_fade:
			count += 1
		var prev_t := float(entry["fade_t"])
		var target_t := 1.0 if should_fade else 0.0
		var next_t := move_toward(prev_t, target_t, fade_step)
		entry["fade_t"] = next_t

		var want_override := next_t > 0.001
		var was_override := bool(entry["faded"])
		if want_override:
			var fm := _ensure_fade_mat(entry)
			var smooth_t := next_t * next_t * (3.0 - 2.0 * next_t)
			fm.albedo_color.a = lerpf(0.96, OCCLUDER_FADE_MIN_ALPHA, smooth_t)
			if not was_override:
				entry["faded"] = true
				var meshes: Array = entry["meshes"]
				for i in range(meshes.size()):
					var mi_v = meshes[i]
					if not is_instance_valid(mi_v) or not (mi_v is MeshInstance3D):
						continue
					var mi := mi_v as MeshInstance3D
					if mi.mesh == null:
						continue
					for s in range(mi.mesh.get_surface_count()):
						mi.set_surface_override_material(s, fm)
		elif was_override:
			entry["faded"] = false
			var meshes: Array = entry["meshes"]
			var orig_ov: Array = entry["orig_overrides"]
			for i in range(meshes.size()):
				var mi_v = meshes[i]
				if not is_instance_valid(mi_v) or not (mi_v is MeshInstance3D):
					continue
				var mi := mi_v as MeshInstance3D
				if mi.mesh == null:
					continue
				var so: Array = orig_ov[i]
				for s in range(mini(mi.mesh.get_surface_count(), so.size())):
					mi.set_surface_override_material(s, so[s])
	faded_occluder_count = count
	return count > 0


func _make_box(size: Vector3, color: Color, roughness: float = 0.82, metallic: float = 0.0, emission: Color = Color.BLACK, em_energy: float = 0.0, use_grit: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if use_grit and _stone_normal_tex:
		mat.normal_enabled = true
		mat.normal_texture = _stone_normal_tex
		mat.normal_scale = 0.62
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	if em_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = em_energy
	bm.material = mat
	mi.mesh = bm
	return mi


func _make_prism(bottom_r: float, top_r: float, height: float, sides: int, color: Color, roughness: float = 0.78, metallic: float = 0.0, emission: Color = Color.BLACK, em_energy: float = 0.0, normal_tex: Texture2D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	cm.radial_segments = maxi(3, sides)
	cm.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 0.68
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	if em_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = em_energy
	cm.material = mat
	mi.mesh = cm
	return mi


## A Lake's Camp hero model, or null when its .glb is missing (the caller then builds the old boxes).
func _camp_model(key: String) -> Node3D:
	if not _loaded_scenes.has(key):
		return null
	var inst: Node3D = _loaded_scenes[key].instantiate()
	inst.name = "Model"
	return inst


func _build_biome_alcove(x: float) -> Node3D:
	# Polar / Hyperborean chapters keep the 5-sided cyclopean basalt alcove
	if GameState.chapter in [1, 2, 3, 7]:
		if _loaded_scenes.has("alcove"):
			var alc: Node3D = _loaded_scenes["alcove"].instantiate()
			alc.name = "PolarAlcove"
			alc.position = Vector3(x, 0.0, -1.65)
			alc.scale = Vector3(1.05, 1.05, 1.05)
			_apply_surface_grit(alc, _stone_normal_tex, 0.55, 0.84)
			return alc
		return null

	var root := Node3D.new()
	root.position = Vector3(x, 0.0, -1.58)
	# Deep shadowed interior recess plane shared across temperate hiding niches
	var recess := _make_box(Vector3(1.38, 2.32, 0.44), Color(0.015, 0.016, 0.020), 0.96, 0.0, Color.BLACK, 0.0, false)
	recess.position = Vector3(0.0, 1.18, -0.22)
	root.add_child(recess)

	if GameState.chapter == 5:
		# Innsmouth: Salt-bleached New England clapboard wharf doorway with pitched pediment hood & nailed boards
		root.name = "InnsmouthDoorAlcove"
		var wood_col := Color(0.14, 0.16, 0.17)
		var trim_col := Color(0.20, 0.22, 0.22)
		for sgn in [-1.0, 1.0]:
			var jamb := _make_box(Vector3(0.24, 2.42, 0.56), wood_col, 0.88)
			jamb.position = Vector3(sgn * 0.78, 1.21, 0.0)
			root.add_child(jamb)
		var lintel := _make_box(Vector3(1.92, 0.24, 0.64), trim_col, 0.86)
		lintel.position = Vector3(0.0, 2.48, 0.04)
		root.add_child(lintel)
		for sgn in [-1.0, 1.0]:
			var gable := _make_box(Vector3(1.08, 0.14, 0.68), wood_col, 0.88)
			gable.position = Vector3(sgn * 0.46, 2.74, 0.05)
			gable.rotation_degrees.z = -sgn * 19.0
			root.add_child(gable)
		var plank := _make_box(Vector3(1.52, 0.13, 0.08), Color(0.22, 0.17, 0.12), 0.90)
		plank.position = Vector3(0.0, 1.86, 0.22)
		plank.rotation_degrees.z = -7.0
		root.add_child(plank)
	elif GameState.chapter == 6:
		# Dunwich: Crumbling New England granite fieldstone cellar recess with heavy rough-hewn oak lintel
		root.name = "DunwichCellarAlcove"
		var stone_col := Color(0.16, 0.16, 0.18)
		for sgn in [-1.0, 1.0]:
			for tier in range(4):
				var blk := _make_box(Vector3(0.38 - float(tier % 2) * 0.04, 0.56, 0.60), stone_col.darkened(float(tier % 2) * 0.12), 0.92, 0.04, Color.BLACK, 0.0, true)
				blk.position = Vector3(sgn * (0.82 + float(tier % 2) * 0.03), 0.28 + float(tier) * 0.55, 0.0)
				root.add_child(blk)
		var beam := _make_box(Vector3(2.12, 0.28, 0.68), Color(0.18, 0.12, 0.08), 0.90)
		beam.position = Vector3(0.0, 2.34, 0.04)
		beam.rotation_degrees.z = 1.5
		root.add_child(beam)
	elif GameState.chapter == 8:
		# Stregoicavar: Ruined Carpathian Romanesque masonry arch with stepped keystone
		root.name = "CarpathianArchAlcove"
		var mason_col := Color(0.15, 0.13, 0.12)
		for sgn in [-1.0, 1.0]:
			var pier := _make_box(Vector3(0.36, 2.24, 0.62), mason_col, 0.90)
			pier.position = Vector3(sgn * 0.80, 1.12, 0.0)
			root.add_child(pier)
			var voussoir := _make_box(Vector3(0.84, 0.26, 0.64), mason_col.lightened(0.06), 0.88)
			voussoir.position = Vector3(sgn * 0.44, 2.42, 0.02)
			voussoir.rotation_degrees.z = -sgn * 24.0
			root.add_child(voussoir)
		var keystone := _make_prism(0.22, 0.16, 0.36, 4, mason_col.lightened(0.10), 0.86, 0.05, Color.BLACK, 0.0, _stone_normal_tex)
		keystone.position = Vector3(0.0, 2.62, 0.04)
		root.add_child(keystone)
	else:
		# Chapter IV Miskatonic: Neo-Gothic dark walnut & brick campus corridor alcove
		root.name = "MiskatonicArchAlcove"
		var oak_col := Color(0.16, 0.10, 0.07)
		for sgn in [-1.0, 1.0]:
			var pilaster := _make_box(Vector3(0.28, 2.46, 0.58), oak_col, 0.82)
			pilaster.position = Vector3(sgn * 0.80, 1.23, 0.0)
			root.add_child(pilaster)
		var cornice := _make_box(Vector3(2.04, 0.26, 0.66), oak_col.lightened(0.06), 0.78)
		cornice.position = Vector3(0.0, 2.52, 0.04)
		root.add_child(cornice)
	return root


func _make_soft_flame_quad(sz: Vector2, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.disable_fog = true
	fm.albedo_texture = CampusTextures.soft_blob()
	fm.albedo_color = col
	qm.material = fm
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_blasting_charge_bundle() -> Node3D:
	var b := Node3D.new()
	b.name = "BlastingChargeBundle"
	var offsets := [Vector2(0.055, 0.0), Vector2(0.055, 0.105), Vector2(0.145, 0.052)]
	for off in offsets:
		var stick := _make_prism(0.052, 0.052, 0.44, 8, Color(0.58, 0.12, 0.10), 0.62, 0.0, Color(0.78, 0.20, 0.12), 0.22)
		stick.rotation_degrees.z = 90.0
		stick.position = Vector3(0.0, float(off.x), float(off.y) - 0.052)
		b.add_child(stick)
	for sx in [-0.11, 0.11]:
		var strap := _make_box(Vector3(0.032, 0.19, 0.23), Color(0.10, 0.10, 0.11), 0.50, 0.85)
		strap.position = Vector3(sx, 0.10, 0.0)
		b.add_child(strap)
	var cap := _make_prism(0.022, 0.022, 0.09, 6, Color(0.78, 0.60, 0.24), 0.30, 0.90)
	cap.rotation_degrees.z = 90.0
	cap.position = Vector3(0.24, 0.145, 0.0)
	b.add_child(cap)
	var fuse := _make_prism(0.012, 0.010, 0.16, 5, Color(0.84, 0.78, 0.64), 0.88)
	fuse.rotation_degrees = Vector3(24.0, 0.0, -32.0)
	fuse.position = Vector3(0.27, 0.20, 0.02)
	b.add_child(fuse)
	return b


func _build_biome_heat_source(root: Node3D) -> void:
	if GameState.chapter in [6, 8]:
		# Dunwich & Stregoicavar Watch-Fire Ridge: Stacked birch/pine watch-fire pyre in a fieldstone ring
		var pyre := Node3D.new()
		pyre.name = "WatchFirePyre"
		for i in range(8):
			var ang := float(i) * TAU / 8.0
			var st := _make_prism(0.14, 0.11, 0.18, 5, Color(0.16, 0.15, 0.15), 0.90, 0.04, Color.BLACK, 0.0, _stone_normal_tex)
			st.position = Vector3(cos(ang) * 0.44, 0.09, sin(ang) * 0.40)
			pyre.add_child(st)
		for l_i in range(4):
			var log_m := _make_prism(0.065, 0.058, 0.78, 6, Color(0.24, 0.17, 0.11) if l_i % 2 == 0 else Color(0.42, 0.38, 0.33), 0.88)
			log_m.position = Vector3(0.0, 0.20 + float(l_i) * 0.05, 0.0)
			log_m.rotation_degrees = Vector3(22.0 if l_i % 2 == 0 else -22.0, float(l_i) * 44.0, 68.0)
			pyre.add_child(log_m)
		var coals := _make_prism(0.28, 0.20, 0.14, 6, Color(0.48, 0.14, 0.05), 0.65, 0.0, Color(0.95, 0.30, 0.06), 1.55)
		coals.position = Vector3(0.0, 0.15, 0.0)
		pyre.add_child(coals)
		# Soft crossed additive flame washes (avoids harsh inked white cones)
		var flame_a := _make_soft_flame_quad(Vector2(0.58, 0.84), Color(1.0, 0.56, 0.16, 0.82))
		flame_a.position = Vector3(0.0, 0.50, 0.0)
		pyre.add_child(flame_a)
		var flame_b := _make_soft_flame_quad(Vector2(0.58, 0.84), Color(1.0, 0.56, 0.16, 0.82))
		flame_b.position = Vector3(0.0, 0.50, 0.0)
		flame_b.rotation_degrees.y = 90.0
		pyre.add_child(flame_b)
		var flame_core := _make_soft_flame_quad(Vector2(0.34, 0.52), Color(1.0, 0.80, 0.34, 0.75))
		flame_core.position = Vector3(0.0, 0.42, 0.02)
		pyre.add_child(flame_core)
		var embers := CPUParticles3D.new()
		embers.name = "FireEmbers"
		embers.amount = 12
		embers.lifetime = 1.6
		embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		embers.emission_sphere_radius = 0.22
		embers.direction = Vector3(0.0, 1.0, 0.0)
		embers.spread = 22.0
		embers.initial_velocity_min = 0.35
		embers.initial_velocity_max = 0.72
		embers.gravity = Vector3(0.0, 0.55, 0.0)
		embers.position = Vector3(0.0, 0.34, 0.0)
		embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var eq := QuadMesh.new()
		eq.size = Vector2(0.08, 0.08)
		var em := StandardMaterial3D.new()
		em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		em.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		em.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		em.disable_fog = true
		em.albedo_texture = CampusTextures.soft_blob()
		em.albedo_color = Color(1.0, 0.64, 0.22, 0.85)
		eq.material = em
		embers.mesh = eq
		pyre.add_child(embers)
		root.add_child(pyre)
	elif GameState.chapter in [4, 5]:
		# Miskatonic & Innsmouth: 1931 perforated cast-iron watchman's coal brazier
		var brazier := Node3D.new()
		brazier.name = "IronWatchBrazier"
		for leg_i in range(3):
			var la := float(leg_i) * TAU / 3.0 + 0.3
			var leg := _make_prism(0.038, 0.032, 0.46, 5, Color(0.10, 0.11, 0.12), 0.52, 0.84)
			leg.position = Vector3(cos(la) * 0.22, 0.22, sin(la) * 0.22)
			leg.rotation_degrees.z = -cos(la) * 14.0
			brazier.add_child(leg)
		var drum := _make_prism(0.28, 0.23, 0.48, 8, Color(0.10, 0.11, 0.12), 0.54, 0.82, Color.BLACK, 0.0, _stone_normal_tex)
		drum.position = Vector3(0.0, 0.56, 0.0)
		brazier.add_child(drum)
		for rib_i in range(6):
			var ra := float(rib_i) * TAU / 6.0
			var rib := _make_prism(0.022, 0.020, 0.36, 4, Color(0.07, 0.08, 0.09), 0.48, 0.86)
			rib.position = Vector3(cos(ra) * 0.29, 0.72, sin(ra) * 0.29)
			brazier.add_child(rib)
		var rim := _make_prism(0.34, 0.33, 0.06, 8, Color(0.16, 0.15, 0.16), 0.46, 0.86)
		rim.position = Vector3(0.0, 0.84, 0.0)
		brazier.add_child(rim)
		var coal_bed := _make_prism(0.23, 0.20, 0.14, 8, Color(0.92, 0.30, 0.07), 0.55, 0.0, Color(0.98, 0.36, 0.08), 1.70)
		coal_bed.position = Vector3(0.0, 0.82, 0.0)
		brazier.add_child(coal_bed)
		var shimmer := _make_soft_flame_quad(Vector2(0.46, 0.58), Color(1.0, 0.58, 0.18, 0.72))
		shimmer.position = Vector3(0.0, 0.98, 0.0)
		brazier.add_child(shimmer)
		root.add_child(brazier)
	else:
		# Antarctica & Hyperborea: 1931 polar expedition iron potbelly camp stove
		if _loaded_scenes.has("kit_camp_stove"):
			var stove_m := _camp_model("kit_camp_stove")
			stove_m.name = "CampStove"
			root.add_child(stove_m)
		else:
			var stove := _make_prism(0.34, 0.28, 0.76, 6, Color(0.11, 0.10, 0.10), 0.58, 0.78, Color.BLACK, 0.0, _stone_normal_tex)
			stove.position = Vector3(0.0, 0.38, 0.0)
			root.add_child(stove)
			var pipe := _make_prism(0.08, 0.07, 1.35, 6, Color(0.09, 0.09, 0.10), 0.55, 0.82)
			pipe.position = Vector3(-0.08, 1.38, -0.06)
			root.add_child(pipe)
		var ember := _make_box(Vector3(0.28, 0.18, 0.10), Color(1.0, 0.52, 0.14), 0.35, 0.0, Color(1.0, 0.48, 0.12), 3.6, false)
		ember.position = Vector3(0.0, 0.42, 0.31)
		root.add_child(ember)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.24)
	light.light_energy = 3.2
	light.omni_range = 8.5
	light.shadow_enabled = true
	light.position = Vector3(0.0, 1.0, 0.45)
	root.add_child(light)


func _build_hotspot_prop(h: Dictionary) -> Node3D:
	var root := Node3D.new()
	var hy: float = float(h.get("y", 0.0))
	root.position = Vector3(float(h["x"]), hy, -0.16 if hy > 0.2 else -0.55)
	var kind: String = h.get("kind", "")

	match kind:
		"stove":
			_build_biome_heat_source(root)
		"zann_pipe":
			var kit_zann_pipe := _camp_model("kit_apparatus_zann_pipe")
			if kit_zann_pipe:
				kit_zann_pipe.name = "ApparatusZannPipe"
				root.add_child(kit_zann_pipe)
			else:
				var ped := _make_prism(0.32, 0.26, 0.72, 5, Color(0.08, 0.10, 0.12), 0.84, 0.2, Color.BLACK, 0.0, _stone_normal_tex)
				ped.position = Vector3(0.0, 0.36, 0.0)
				root.add_child(ped)
				for r_i in range(5):
					var reed := _make_prism(0.032, 0.028, 0.36 + float(r_i) * 0.07, 5, Color(0.78, 0.60, 0.28), 0.28, 0.90, Color(0.42, 0.90, 0.95), 0.85)
					reed.position = Vector3(-0.16 + float(r_i) * 0.08, 0.92 + float(r_i) * 0.03, 0.04)
					root.add_child(reed)
		"gilman_sextant":
			var kit_gilman_sextant := _camp_model("kit_apparatus_gilman_sextant")
			if kit_gilman_sextant:
				kit_gilman_sextant.name = "ApparatusGilmanSextant"
				root.add_child(kit_gilman_sextant)
			else:
				var tripod := _make_prism(0.28, 0.08, 0.88, 3, Color(0.24, 0.16, 0.10), 0.82)
				tripod.position = Vector3(0.0, 0.44, 0.0)
				root.add_child(tripod)
				var arc := _make_prism(0.24, 0.24, 0.06, 5, Color(0.78, 0.60, 0.28), 0.30, 0.90, Color(0.72, 0.42, 0.98), 1.4)
				arc.rotation_degrees.x = 90.0
				arc.position = Vector3(0.0, 1.02, 0.06)
				root.add_child(arc)
		"yith_scroll":
			var kit_yith_scroll := _camp_model("kit_apparatus_yith_scroll")
			if kit_yith_scroll:
				kit_yith_scroll.name = "ApparatusYithScroll"
				root.add_child(kit_yith_scroll)
			else:
				var cradle := _make_box(Vector3(0.56, 0.34, 0.36), Color(0.09, 0.11, 0.13), 0.78, 0.25)
				cradle.position = Vector3(0.0, 0.17, 0.04)
				root.add_child(cradle)
				var scroll := _make_prism(0.14, 0.14, 0.52, 7, Color(0.56, 0.64, 0.68), 0.26, 0.88, Color(0.42, 0.92, 0.96), 0.45)
				scroll.rotation_degrees.z = 90.0
				scroll.position = Vector3(0.0, 0.44, 0.08)
				root.add_child(scroll)
		"u29_hydrophone":
			var kit_u29_hydrophone := _camp_model("kit_apparatus_u29_hydrophone")
			if kit_u29_hydrophone:
				kit_u29_hydrophone.name = "ApparatusU29Hydrophone"
				root.add_child(kit_u29_hydrophone)
			else:
				var post := _make_prism(0.18, 0.14, 0.92, 8, Color(0.14, 0.16, 0.18), 0.55, 0.82)
				post.position = Vector3(0.0, 0.46, 0.0)
				root.add_child(post)
				var wheel := _make_prism(0.26, 0.26, 0.08, 12, Color(0.76, 0.58, 0.28), 0.30, 0.90, Color(0.38, 0.92, 0.88), 1.2)
				wheel.rotation_degrees.x = 75.0
				wheel.position = Vector3(0.0, 1.02, 0.08)
				root.add_child(wheel)
		"geology_assay":
			var kit_geology_assay := _camp_model("kit_apparatus_geology_assay")
			if kit_geology_assay:
				kit_geology_assay.name = "ApparatusGeologyAssay"
				root.add_child(kit_geology_assay)
			else:
				var bench := _make_box(Vector3(0.76, 0.54, 0.44), Color(0.16, 0.11, 0.08), 0.82, 0.12)
				bench.position = Vector3(0.0, 0.27, 0.02)
				root.add_child(bench)
				var beam := _make_box(Vector3(0.48, 0.04, 0.05), Color(0.82, 0.66, 0.32), 0.28, 0.92, Color(0.92, 0.76, 0.36), 1.1, false)
				beam.position = Vector3(0.0, 0.78, 0.06)
				root.add_child(beam)
				var ore := _make_prism(0.11, 0.03, 0.20, 5, Color(0.78, 0.68, 0.26), 0.28, 0.88, Color(0.54, 0.92, 0.78), 1.8)
				ore.position = Vector3(0.18, 0.66, 0.08)
				root.add_child(ore)
		"crate":
			if GameState.chapter == 5:
				# Innsmouth: salt-stained hooped brine barrel + ship's keg & hemp rope coil
				var keg := _make_prism(0.32, 0.30, 0.72, 10, Color(0.22, 0.25, 0.22), 0.90, 0.04, Color.BLACK, 0.0, _stone_normal_tex)
				keg.name = "InnsmouthBrineBarrel"
				keg.position = Vector3(-0.14, 0.36, 0.0)
				root.add_child(keg)
				for hoop_y in [0.14, 0.58]:
					var hoop := _make_prism(0.335, 0.335, 0.05, 10, Color(0.14, 0.16, 0.15), 0.45, 0.82)
					hoop.position = Vector3(-0.14, float(hoop_y), 0.0)
					root.add_child(hoop)
				var side_keg := _make_prism(0.22, 0.22, 0.50, 10, Color(0.26, 0.28, 0.24), 0.90)
				side_keg.position = Vector3(0.30, 0.22, 0.06)
				side_keg.rotation_degrees = Vector3(0.0, 22.0, 90.0)
				root.add_child(side_keg)
				var rope := _make_prism(0.18, 0.16, 0.09, 10, Color(0.54, 0.44, 0.28), 0.94)
				rope.position = Vector3(-0.14, 0.74, 0.0)
				root.add_child(rope)
			elif GameState.chapter == 6:
				# Dunwich: slatted New England farm crate + tied burlap grain sack
				var slats := _make_box(Vector3(0.84, 0.58, 0.62), Color(0.36, 0.25, 0.15), 0.92)
				slats.name = "DunwichFarmCrate"
				slats.position = Vector3(-0.10, 0.29, 0.0)
				root.add_child(slats)
				for sy in [0.12, 0.29, 0.46]:
					var rib := _make_box(Vector3(0.88, 0.08, 0.66), Color(0.28, 0.19, 0.11), 0.94)
					rib.position = Vector3(-0.10, float(sy), 0.0)
					root.add_child(rib)
				var sack := _make_prism(0.20, 0.25, 0.46, 8, Color(0.50, 0.42, 0.28), 0.96)
				sack.position = Vector3(0.38, 0.23, 0.06)
				sack.rotation_degrees.z = -12.0
				root.add_child(sack)
			elif GameState.chapter == 7:
				# Commoriom: frost-rimmed Hyperborean bronze-banded reliquary coffer
				var coffer := _make_box(Vector3(0.86, 0.52, 0.56), Color(0.14, 0.20, 0.30), 0.62, 0.22)
				coffer.name = "CommoriomBronzeCoffer"
				coffer.position = Vector3(0.0, 0.26, 0.0)
				root.add_child(coffer)
				var lid := _make_prism(0.32, 0.32, 0.88, 6, Color(0.18, 0.26, 0.38), 0.56, 0.28)
				lid.position = Vector3(0.0, 0.52, 0.0)
				lid.rotation_degrees.z = 90.0
				root.add_child(lid)
				for bx in [-0.28, 0.28]:
					var strap := _make_box(Vector3(0.07, 0.60, 0.60), Color(0.68, 0.54, 0.26), 0.34, 0.86)
					strap.position = Vector3(float(bx), 0.34, 0.0)
					root.add_child(strap)
			elif GameState.chapter == 8:
				# Stregoicavar: iron-strapped Carpathian oak & leather field trunk
				var trunk := _make_box(Vector3(0.90, 0.56, 0.60), Color(0.24, 0.14, 0.11), 0.86)
				trunk.name = "StregoicavarFieldTrunk"
				trunk.position = Vector3(0.0, 0.28, 0.0)
				root.add_child(trunk)
				for bx in [-0.34, 0.0, 0.34]:
					var iron := _make_box(Vector3(0.07, 0.59, 0.64), Color(0.12, 0.11, 0.12), 0.44, 0.86)
					iron.position = Vector3(float(bx), 0.29, 0.0)
					root.add_child(iron)
				var clasp := _make_box(Vector3(0.12, 0.14, 0.06), Color(0.76, 0.56, 0.22), 0.32, 0.90, Color(0.92, 0.66, 0.24), 0.35, false)
				clasp.position = Vector3(0.0, 0.44, 0.32)
				root.add_child(clasp)
			else:
				var crate_model := _camp_model("kit_crate")
				if crate_model:
					root.add_child(crate_model)
				else:
					var crate := _make_box(Vector3(0.96, 0.68, 0.72), Color(0.24, 0.16, 0.10), 0.88)
					crate.position = Vector3(0.0, 0.34, 0.0)
					root.add_child(crate)
					var band := _make_box(Vector3(0.99, 0.10, 0.75), Color(0.14, 0.14, 0.15), 0.55, 0.75, Color.BLACK, 0.0, false)
					band.position = Vector3(0.0, 0.50, 0.0)
					root.add_child(band)
			var flare_top := _make_prism(0.055, 0.055, 0.42, 6, Color(0.84, 0.20, 0.14), 0.42, 0.0, Color(0.98, 0.32, 0.18), 1.8)
			flare_top.rotation_degrees.z = 90.0
			flare_top.position = Vector3(0.0, 0.74, 0.0)
			flare_top.name = "Glint"
			root.add_child(flare_top)
		"sled":
			var sled_model := _camp_model("camp_sled")
			if sled_model:
				root.add_child(sled_model)
			else:
				var sled := _make_box(Vector3(1.65, 0.20, 0.85), Color(0.22, 0.15, 0.10), 0.90)
				sled.position = Vector3(0.0, 0.22, 0.0)
				sled.rotation_degrees.z = -11.0
				root.add_child(sled)
			var pick_handle := _make_prism(0.036, 0.032, 0.96, 5, Color(0.32, 0.21, 0.13), 0.82)
			pick_handle.position = Vector3(0.2, 0.68, 0.1)
			pick_handle.rotation_degrees.z = -24.0
			pick_handle.name = "Pickaxe"
			root.add_child(pick_handle)
			var pick_head := _make_box(Vector3(0.58, 0.07, 0.05), Color(0.72, 0.82, 0.90), 0.22, 0.94, Color(0.58, 0.82, 0.96), 0.85, false)
			pick_head.position = Vector3(0.38, 1.08, 0.1)
			pick_head.rotation_degrees.z = -8.0
			pick_head.name = "PickHead"
			root.add_child(pick_head)
		"specimen":
			var tarp_model := _camp_model("camp_specimen_tarp")
			if tarp_model:
				root.add_child(tarp_model)
			else:
				var tarp := _make_box(Vector3(1.75, 0.52, 0.92), Color(0.22, 0.25, 0.22), 0.94)
				tarp.position = Vector3(0.0, 0.26, 0.0)
				tarp.rotation_degrees.z = 3.0
				root.add_child(tarp)
			var glow := OmniLight3D.new()
			glow.light_color = Color(0.48, 0.84, 0.88)
			glow.light_energy = 0.85
			glow.omni_range = 4.2
			glow.position = Vector3(0.0, 0.9, 0.3)
			glow.name = "Glint"
			root.add_child(glow)
		"flask":
			var flask_root := Node3D.new()
			flask_root.name = "KeroseneFlask"
			var body := _make_prism(0.14, 0.14, 0.30, 10, Color(0.24, 0.14, 0.08), 0.82)
			body.scale = Vector3(1.0, 1.0, 0.55)
			body.position = Vector3(0.0, 0.17, 0.18)
			flask_root.add_child(body)
			var band := _make_prism(0.145, 0.145, 0.04, 10, Color(0.68, 0.50, 0.22), 0.34, 0.86)
			band.scale = Vector3(1.0, 1.0, 0.58)
			band.position = Vector3(0.0, 0.18, 0.18)
			flask_root.add_child(band)
			var shoulder := _make_prism(0.11, 0.045, 0.11, 10, Color(0.76, 0.58, 0.24), 0.30, 0.88, Color(0.92, 0.70, 0.28), 0.32)
			shoulder.position = Vector3(0.0, 0.34, 0.18)
			flask_root.add_child(shoulder)
			var neck := _make_prism(0.042, 0.036, 0.07, 8, Color(0.72, 0.54, 0.22), 0.32, 0.88)
			neck.position = Vector3(0.0, 0.40, 0.18)
			flask_root.add_child(neck)
			var cork := _make_prism(0.036, 0.030, 0.06, 7, Color(0.46, 0.32, 0.18), 0.90)
			cork.position = Vector3(0.0, 0.44, 0.18)
			flask_root.add_child(cork)
			var fl_l := OmniLight3D.new()
			fl_l.light_color = Color(0.96, 0.70, 0.32)
			fl_l.light_energy = 0.55
			fl_l.omni_range = 2.6
			fl_l.position = Vector3(0.0, 0.38, 0.34)
			flask_root.add_child(fl_l)
			root.add_child(flask_root)
		"charge":
			var bndl := _build_blasting_charge_bundle()
			bndl.position = Vector3(0.0, 0.0, 0.16)
			root.add_child(bndl)
			var cl := OmniLight3D.new()
			cl.light_color = Color(0.96, 0.46, 0.26)
			cl.light_energy = 0.55
			cl.omni_range = 2.8
			cl.position = Vector3(0.0, 0.36, 0.34)
			root.add_child(cl)
		"upper_flare":
			var tin_root := Node3D.new()
			tin_root.name = "SignalFlareTin"
			var tin := _make_box(Vector3(0.56, 0.20, 0.34), Color(0.20, 0.22, 0.17), 0.68, 0.42)
			tin.position = Vector3(0.0, 0.10, 0.08)
			tin_root.add_child(tin)
			var lid := _make_box(Vector3(0.56, 0.03, 0.34), Color(0.16, 0.18, 0.14), 0.66, 0.45)
			lid.position = Vector3(0.0, 0.31, -0.06)
			lid.rotation_degrees.x = -68.0
			tin_root.add_child(lid)
			for fi in range(3):
				var fx := -0.10 + float(fi) * 0.10
				var fz := 0.06 + (0.04 if fi == 1 else 0.0)
				var fl_stick := _make_prism(0.040, 0.040, 0.36, 8, Color(0.68, 0.14, 0.12), 0.52, 0.0, Color(0.84, 0.20, 0.14), 0.32)
				fl_stick.rotation_degrees = Vector3(12.0, float(fi - 1) * 14.0, 86.0)
				fl_stick.position = Vector3(fx, 0.24, fz)
				tin_root.add_child(fl_stick)
				var cap := _make_prism(0.043, 0.043, 0.06, 8, Color(0.76, 0.58, 0.24), 0.30, 0.88)
				cap.rotation_degrees = fl_stick.rotation_degrees
				cap.position = fl_stick.position + Vector3(0.16, 0.01, 0.0)
				tin_root.add_child(cap)
				var pband := _make_prism(0.042, 0.042, 0.06, 8, Color(0.84, 0.78, 0.66), 0.84)
				pband.rotation_degrees = fl_stick.rotation_degrees
				pband.position = fl_stick.position - Vector3(0.04, 0.0, 0.0)
				tin_root.add_child(pband)
			var ufl := OmniLight3D.new()
			ufl.light_color = Color(0.98, 0.38, 0.26)
			ufl.light_energy = 0.65
			ufl.omni_range = 3.2
			ufl.position = Vector3(0.0, 0.48, 0.32)
			tin_root.add_child(ufl)
			root.add_child(tin_root)
		"upper_charge":
			var pack := _make_box(Vector3(0.58, 0.22, 0.36), Color(0.16, 0.13, 0.10), 0.84, 0.12)
			pack.position = Vector3(0.0, 0.11, 0.08)
			root.add_child(pack)
			var strap := _make_box(Vector3(0.10, 0.23, 0.38), Color(0.28, 0.18, 0.10), 0.76, 0.10)
			strap.position = Vector3(0.0, 0.11, 0.08)
			root.add_child(strap)
			var bndl_u := _build_blasting_charge_bundle()
			bndl_u.position = Vector3(0.0, 0.22, 0.10)
			root.add_child(bndl_u)
			var ucl := OmniLight3D.new()
			ucl.light_color = Color(0.98, 0.56, 0.28)
			ucl.light_energy = 0.65
			ucl.omni_range = 3.2
			ucl.position = Vector3(0.0, 0.52, 0.32)
			root.add_child(ucl)
		"elder_tablet":
			var lbl_low := String(h.get("label", "")).to_lower()
			var is_manuscript := GameState.chapter in [4, 5, 6, 8] or lbl_low.contains("diary") or lbl_low.contains("leaf") or lbl_low.contains("ledger") or lbl_low.contains("papyrus") or lbl_low.contains("scroll") or lbl_low.contains("notes") or lbl_low.contains("journal")
			if is_manuscript:
				# Recognizable 1931 Leather-Bound Field Folio / Ciphered Manuscript on a weathered timber stand + brass reading lamp
				var stand := _make_box(Vector3(0.56, 0.42, 0.42), Color(0.18, 0.12, 0.08), 0.88)
				stand.name = "ManuscriptStand"
				stand.position = Vector3(0.0, 0.21, 0.02)
				root.add_child(stand)
				var trim := _make_box(Vector3(0.60, 0.05, 0.46), Color(0.12, 0.08, 0.05), 0.84)
				trim.position = Vector3(0.0, 0.43, 0.02)
				root.add_child(trim)
				var folio := Node3D.new()
				folio.name = "LeatherFolio"
				folio.position = Vector3(-0.04, 0.50, 0.06)
				folio.rotation_degrees = Vector3(24.0, -8.0, 0.0)
				var cover := _make_box(Vector3(0.42, 0.035, 0.31), Color(0.24, 0.07, 0.05), 0.68, 0.05)
				folio.add_child(cover)
				for p_sgn in [-1.0, 1.0]:
					var page := _make_box(Vector3(0.18, 0.028, 0.27), Color(0.84, 0.77, 0.62), 0.82, 0.0, Color(0.94, 0.84, 0.62), 0.28, false)
					page.position = Vector3(p_sgn * 0.098, 0.024, 0.0)
					page.rotation_degrees.z = -p_sgn * 5.0
					folio.add_child(page)
					for ln_i in range(3):
						var ink_ln := _make_box(Vector3(0.12, 0.006, 0.018), Color(0.16, 0.12, 0.10), 0.90, 0.0, Color.BLACK, 0.0, false)
						ink_ln.position = Vector3(p_sgn * 0.098, 0.041, -0.06 + float(ln_i) * 0.06)
						folio.add_child(ink_ln)
				var clasp := _make_box(Vector3(0.04, 0.045, 0.32), Color(0.76, 0.58, 0.24), 0.32, 0.88, Color(0.92, 0.72, 0.32), 0.45, false)
				folio.add_child(clasp)
				var ribbon := _make_box(Vector3(0.026, 0.012, 0.16), Color(0.68, 0.10, 0.09), 0.76, 0.0, Color(0.82, 0.14, 0.12), 0.35, false)
				ribbon.position = Vector3(0.03, 0.03, 0.18)
				folio.add_child(ribbon)
				root.add_child(folio)
				# Small antique brass storm-candle beside the open folio
				var lantern_base := _make_prism(0.07, 0.06, 0.16, 6, Color(0.72, 0.52, 0.20), 0.34, 0.88)
				lantern_base.position = Vector3(0.21, 0.52, -0.06)
				root.add_child(lantern_base)
				var wick := _make_prism(0.032, 0.012, 0.09, 5, Color(1.0, 0.78, 0.36), 0.20, 0.0, Color(1.0, 0.74, 0.32), 2.8)
				wick.position = Vector3(0.21, 0.63, -0.06)
				root.add_child(wick)
				var ml_warm := OmniLight3D.new()
				ml_warm.light_color = Color(0.98, 0.78, 0.42)
				ml_warm.light_energy = 1.35
				ml_warm.omni_range = 4.6
				ml_warm.position = Vector3(0.06, 0.76, 0.36)
				root.add_child(ml_warm)
			else:
				# Carved 5-sided dark soapstone Elder Thing relief stele (matte stone body + recessed glowing star inlay, never a blank white block)
				var ped := _make_prism(0.38, 0.30, 0.32, 5, Color(0.06, 0.08, 0.10), 0.86, 0.18, Color.BLACK, 0.0, _stone_normal_tex)
				ped.name = "ElderStelePlinth"
				ped.position = Vector3(0.0, 0.16, 0.04)
				root.add_child(ped)
				var slab := _make_prism(0.34, 0.30, 0.12, 5, Color(0.09, 0.12, 0.15), 0.78, 0.22, Color.BLACK, 0.0, _stone_normal_tex)
				slab.name = "ElderSteleSlab"
				slab.rotation_degrees.x = 74.0
				slab.position = Vector3(0.0, 0.56, 0.04)
				root.add_child(slab)
				var star_core := _make_prism(0.14, 0.12, 0.04, 5, Color(0.24, 0.78, 0.86), 0.28, 0.20, Color(0.36, 0.92, 0.98), 1.45)
				star_core.rotation_degrees.x = 74.0
				star_core.position = Vector3(0.0, 0.58, 0.10)
				root.add_child(star_core)
				for g_i in [-1, 1]:
					var glyph_inlay := _make_box(Vector3(0.22, 0.025, 0.03), Color(0.28, 0.82, 0.90), 0.30, 0.15, Color(0.36, 0.92, 0.98), 1.25, false)
					glyph_inlay.position = Vector3(0.0, 0.44 if g_i < 0 else 0.71, 0.12 if g_i < 0 else 0.07)
					root.add_child(glyph_inlay)
				var tl := OmniLight3D.new()
				tl.light_color = Color(0.42, 0.92, 0.98)
				tl.light_energy = 1.15
				tl.omni_range = 4.8
				tl.position = Vector3(0.0, 0.72, 0.38)
				root.add_child(tl)
		"mural":
			# Sculpted open five-sided obsidian architrave so Blender's carved star reliefs remain visible
			if _loaded_scenes.has("kit_mural_frame"):
				var mf := _camp_model("kit_mural_frame")
				mf.name = "MuralFrame"
				mf.position = Vector3(0.0, 0.0, -1.26)
				root.add_child(mf)
			else:
				var bar_color := Color(0.08, 0.10, 0.12)
				var top_bar := _make_box(Vector3(2.35, 0.18, 0.22), bar_color, 0.84)
				top_bar.position = Vector3(0.0, 3.18, -1.26)
				root.add_child(top_bar)
				var bot_bar := _make_box(Vector3(2.35, 0.24, 0.28), bar_color, 0.84)
				bot_bar.position = Vector3(0.0, 0.45, -1.24)
				root.add_child(bot_bar)
				var left_bar := _make_box(Vector3(0.18, 2.75, 0.22), bar_color, 0.84)
				left_bar.position = Vector3(-1.12, 1.82, -1.26)
				root.add_child(left_bar)
				var right_bar := _make_box(Vector3(0.18, 2.75, 0.22), bar_color, 0.84)
				right_bar.position = Vector3(1.12, 1.82, -1.26)
				root.add_child(right_bar)
			var glyph_bar := _make_box(Vector3(1.15, 0.08, 0.10), Color(0.32, 0.72, 0.80), 0.35, 0.2, Color(0.38, 0.82, 0.90), 1.3, false)
			glyph_bar.position = Vector3(0.0, 0.62, -1.12)
			glyph_bar.name = "Relief"
			root.add_child(glyph_bar)
			var ml := OmniLight3D.new()
			ml.light_color = Color(0.48, 0.84, 0.94)
			ml.light_energy = 0.75
			ml.omni_range = 5.2
			ml.position = Vector3(0.0, 1.9, -0.35)
			ml.name = "MuralLight"
			root.add_child(ml)
		"gate":
			_gate_light = OmniLight3D.new()
			_gate_light.light_color = Color(0.92, 0.22, 0.16)
			_gate_light.light_energy = 2.0
			_gate_light.omni_range = 9.5
			_gate_light.position = Vector3(0.0, 2.6, 0.4)
			root.add_child(_gate_light)
		"beacon":
			var crystal := MeshInstance3D.new()
			var sm := SphereMesh.new()
			var orb_y := 3.35
			var orb_col := Color(0.22, 0.64, 0.72)
			var orb_em := Color(0.36, 0.95, 0.98)
			if GameState.chapter == 5:
				# Innsmouth: Cast-iron harbor channel lamp post on weathered wharf piling
				var base_pile := _make_prism(0.30, 0.28, 0.75, 8, Color(0.16, 0.20, 0.18), 0.92, 0.04, Color.BLACK, 0.0, _stone_normal_tex)
				base_pile.name = "InnsmouthHarborLamp"
				base_pile.position = Vector3(0.0, 0.37, -0.35)
				root.add_child(base_pile)
				var post := _make_prism(0.09, 0.065, 2.25, 8, Color(0.11, 0.13, 0.13), 0.42, 0.84)
				post.position = Vector3(0.0, 1.85, -0.35)
				root.add_child(post)
				var collar := _make_prism(0.20, 0.14, 0.18, 8, Color(0.22, 0.28, 0.24), 0.50, 0.72)
				collar.position = Vector3(0.0, 2.95, -0.35)
				root.add_child(collar)
				for bar_i in range(4):
					var ang := float(bar_i) * TAU / 4.0 + 0.4
					var cage_bar := _make_prism(0.022, 0.022, 0.56, 4, Color(0.12, 0.14, 0.13), 0.44, 0.85)
					cage_bar.position = Vector3(cos(ang) * 0.24, 3.28, -0.35 + sin(ang) * 0.24)
					root.add_child(cage_bar)
				var hood := _make_prism(0.34, 0.06, 0.26, 8, Color(0.24, 0.32, 0.26), 0.42, 0.78)
				hood.position = Vector3(0.0, 3.64, -0.35)
				root.add_child(hood)
				sm.radius = 0.22
				sm.height = 0.46
				sm.radial_segments = 10
				sm.rings = 6
				orb_y = 3.28
				orb_col = Color(0.84, 0.62, 0.26)
				orb_em = Color(1.0, 0.76, 0.32)
			elif GameState.chapter == 6:
				# Dunwich: Dry-laid New England fieldstone cairn + timber gallows arm & hanging oil storm-lantern
				for st_i in range(5):
					var sy := 0.14 + float(st_i) * 0.18
					var sr := 0.46 - float(st_i) * 0.05
					var stone := _make_prism(sr, sr * 0.88, 0.20, 7, Color(0.28, 0.25, 0.21), 0.94, 0.04, Color.BLACK, 0.0, _stone_normal_tex)
					stone.name = "DunwichStormLanternPost_%d" % st_i
					stone.position = Vector3(0.04 * sin(float(st_i) * 1.9), sy, -0.35)
					stone.rotation_degrees.y = float(st_i) * 28.0
					root.add_child(stone)
				var timber := _make_box(Vector3(0.14, 2.25, 0.14), Color(0.24, 0.17, 0.11), 0.90)
				timber.position = Vector3(-0.18, 2.02, -0.35)
				timber.rotation_degrees.z = -3.0
				root.add_child(timber)
				var arm := _make_box(Vector3(0.68, 0.11, 0.11), Color(0.22, 0.16, 0.10), 0.90)
				arm.position = Vector3(0.10, 3.08, -0.35)
				root.add_child(arm)
				var cap := _make_prism(0.24, 0.06, 0.16, 8, Color(0.16, 0.12, 0.10), 0.50, 0.78)
				cap.position = Vector3(0.24, 2.86, -0.35)
				root.add_child(cap)
				var foot := _make_prism(0.20, 0.22, 0.10, 8, Color(0.16, 0.12, 0.10), 0.50, 0.78)
				foot.position = Vector3(0.24, 2.38, -0.35)
				root.add_child(foot)
				sm.radius = 0.18
				sm.height = 0.40
				sm.radial_segments = 10
				sm.rings = 6
				orb_y = 2.62
				crystal.position = Vector3(0.24, orb_y, -0.35)
				orb_col = Color(0.84, 0.54, 0.22)
				orb_em = Color(1.0, 0.68, 0.28)
			elif GameState.chapter == 7:
				# Commoriom: Fluted Hyperborean obsidian tripod & Saturnian bronze rings cradling frost-flame prism
				var ped := _make_prism(0.56, 0.44, 0.42, 6, Color(0.08, 0.10, 0.16), 0.72, 0.26, Color.BLACK, 0.0, _stone_normal_tex)
				ped.name = "CommoriomObsidianTripod"
				ped.position = Vector3(0.0, 0.21, -0.35)
				root.add_child(ped)
				for leg_i in range(3):
					var la := float(leg_i) * TAU / 3.0 + 0.3
					var leg := _make_prism(0.10, 0.07, 2.35, 6, Color(0.09, 0.12, 0.20), 0.62, 0.34, Color.BLACK, 0.0, _stone_normal_tex)
					leg.position = Vector3(cos(la) * 0.24, 1.52, -0.35 + sin(la) * 0.24)
					leg.rotation_degrees = Vector3(sin(la) * 9.0, 0.0, -cos(la) * 9.0)
					root.add_child(leg)
				for ry in [1.15, 2.45]:
					var ring := _make_prism(0.36, 0.36, 0.08, 12, Color(0.68, 0.54, 0.26), 0.32, 0.88)
					ring.position = Vector3(0.0, float(ry), -0.35)
					root.add_child(ring)
				var bowl := _make_prism(0.44, 0.24, 0.32, 8, Color(0.12, 0.16, 0.24), 0.52, 0.45)
				bowl.position = Vector3(0.0, 2.75, -0.35)
				root.add_child(bowl)
				sm.radius = 0.28
				sm.height = 0.72
				sm.radial_segments = 6
				sm.rings = 3
				orb_y = 3.18
				orb_col = Color(0.38, 0.58, 0.84)
				orb_em = Color(0.56, 0.80, 1.0)
			elif GameState.chapter == 8:
				# Stregoicavar: Carpathian mountain stone plinth + forged-iron spiked watch-fire cresset
				var cairn := _make_prism(0.58, 0.42, 1.10, 7, Color(0.18, 0.14, 0.15), 0.92, 0.06, Color.BLACK, 0.0, _stone_normal_tex)
				cairn.name = "StregoicavarFireCresset"
				cairn.position = Vector3(0.0, 0.55, -0.35)
				root.add_child(cairn)
				var shaft := _make_prism(0.11, 0.09, 1.55, 6, Color(0.10, 0.09, 0.10), 0.46, 0.86)
				shaft.position = Vector3(0.0, 1.82, -0.35)
				root.add_child(shaft)
				var basket := _make_prism(0.42, 0.24, 0.56, 8, Color(0.11, 0.10, 0.11), 0.48, 0.84)
				basket.position = Vector3(0.0, 2.74, -0.35)
				root.add_child(basket)
				for sp_i in range(6):
					var sa := float(sp_i) * TAU / 6.0
					var rib := _make_prism(0.032, 0.014, 0.72, 4, Color(0.14, 0.11, 0.12), 0.44, 0.88)
					rib.position = Vector3(cos(sa) * 0.36, 2.94, -0.35 + sin(sa) * 0.36)
					rib.rotation_degrees = Vector3(-sin(sa) * 16.0, 0.0, cos(sa) * 16.0)
					root.add_child(rib)
				sm.radius = 0.26
				sm.height = 0.54
				sm.radial_segments = 8
				sm.rings = 4
				orb_y = 2.96
				orb_col = Color(0.82, 0.26, 0.16)
				orb_em = Color(1.0, 0.44, 0.20)
			else:
				# Antarctic / Miskatonic chapters (I-IV): Five-fold Elder Thing obsidian obelisk & angular bipyramidal crystal
				if _loaded_scenes.has("kit_sea_beacon"):
					var bm_node := _camp_model("kit_sea_beacon")
					bm_node.name = "SeaBeaconObelisk"
					bm_node.position = Vector3(0.0, 0.0, -0.35)
					root.add_child(bm_node)
				else:
					var plinth := _make_prism(0.76, 0.58, 0.42, 5, Color(0.06, 0.08, 0.10), 0.82, 0.25, Color.BLACK, 0.0, _stone_normal_tex)
					plinth.position = Vector3(0.0, 0.21, -0.35)
					root.add_child(plinth)
					var obelisk := _make_prism(0.46, 0.22, 2.75, 5, Color(0.08, 0.11, 0.14), 0.76, 0.30, Color.BLACK, 0.0, _stone_normal_tex)
					obelisk.position = Vector3(0.0, 1.65, -0.35)
					root.add_child(obelisk)
				sm.radius = 0.36
				sm.height = 0.92
				sm.radial_segments = 5
				sm.rings = 2
			var omat := StandardMaterial3D.new()
			omat.albedo_color = orb_col
			omat.roughness = 0.28
			omat.metallic = 0.15
			omat.emission_enabled = true
			omat.emission = orb_em
			omat.emission_energy_multiplier = 0.58
			sm.material = omat
			crystal.mesh = sm
			if GameState.chapter != 6:
				crystal.position = Vector3(0.0, orb_y, -0.35)
			root.add_child(crystal)
			_beacon_orbs.append(crystal)

			var bl := OmniLight3D.new()
			bl.light_color = orb_em
			bl.light_energy = 1.15 if GameState.chapter in [5, 6, 7, 8] else 0.52
			bl.omni_range = 14.5
			bl.position = Vector3(0.0, orb_y, 0.35)
			root.add_child(bl)
			_beacon_lights.append(bl)
		"innsmouth_zadok":
			root.add_child(_build_zadok())
		"bulkhead_lever":
			if _loaded_scenes.has("kit_bulkhead_lever"):
				var lev_base := _camp_model("kit_bulkhead_lever")
				lev_base.name = "LeverPedestal"
				lev_base.position = Vector3(0.0, 0.0, -0.35)
				root.add_child(lev_base)
			else:
				var base := _make_prism(0.32, 0.22, 0.95, 5, Color(0.09, 0.11, 0.13), 0.84, 0.25, Color.BLACK, 0.0, _stone_normal_tex)
				base.position = Vector3(0.0, 0.48, -0.35)
				root.add_child(base)
			var arm := _make_box(Vector3(0.08, 0.85, 0.08), Color(0.76, 0.56, 0.24), 0.34, 0.86, Color(0.92, 0.62, 0.22), 0.9, false)
			arm.position = Vector3(0.0, 1.08, -0.30)
			arm.rotation_degrees.z = 28.0
			arm.name = "LeverArm"
			root.add_child(arm)
			var ll := OmniLight3D.new()
			ll.light_color = Color(0.95, 0.68, 0.28)
			ll.light_energy = 0.9
			ll.omni_range = 4.2
			ll.position = Vector3(0.0, 1.35, 0.1)
			ll.name = "LeverLight"
			root.add_child(ll)
		"workbench":
			# 1931 Miskatonic Field Tinkering Workbench: timber-and-iron chest, brass anvil vice, & cobalt kerosene blowtorch
			var bench_model := _camp_model("camp_workbench")
			if bench_model:
				root.add_child(bench_model)
			else:
				var bench := _make_box(Vector3(1.18, 0.64, 0.72), Color(0.20, 0.14, 0.09), 0.86)
				bench.position = Vector3(0.0, 0.32, -0.10)
				root.add_child(bench)
				var iron_top := _make_box(Vector3(1.24, 0.07, 0.76), Color(0.11, 0.12, 0.14), 0.46, 0.82, Color.BLACK, 0.0, false)
				iron_top.position = Vector3(0.0, 0.67, -0.10)
				root.add_child(iron_top)
				var anvil := _make_prism(0.16, 0.11, 0.26, 5, Color(0.16, 0.18, 0.20), 0.35, 0.88)
				anvil.position = Vector3(-0.34, 0.82, -0.05)
				root.add_child(anvil)
				var burner := _make_prism(0.10, 0.08, 0.24, 6, Color(0.76, 0.56, 0.22), 0.32, 0.88)
				burner.position = Vector3(0.28, 0.81, -0.06)
				root.add_child(burner)
			var flame := _make_prism(0.06, 0.015, 0.18, 6, Color(0.45, 0.90, 1.0), 0.18, 0.0, Color(0.38, 0.88, 1.0), 3.6)
			flame.position = Vector3(0.28, 1.01, -0.06)
			root.add_child(flame)
			var wbl := OmniLight3D.new()
			wbl.light_color = Color(0.95, 0.74, 0.38)
			wbl.light_energy = 1.95
			wbl.omni_range = 5.8
			wbl.position = Vector3(0.0, 1.25, 0.35)
			root.add_child(wbl)
		"pylon":
			# Chapter III Five-Sided Obsidian & Violet-Amethyst Astral Survey Pylon
			var kit_pylon := _camp_model("kit_astral_pylon")
			if kit_pylon:
				kit_pylon.name = "AstralPylon"
				kit_pylon.position = Vector3(0.0, 0.0, -0.22)
				root.add_child(kit_pylon)
			else:
				var p_plinth := _make_prism(0.72, 0.54, 0.38, 5, Color(0.05, 0.045, 0.08), 0.82, 0.28, Color.BLACK, 0.0, _stone_normal_tex)
				p_plinth.position = Vector3(0.0, 0.19, -0.22)
				root.add_child(p_plinth)
				var p_shaft := _make_prism(0.40, 0.22, 1.75, 5, Color(0.07, 0.06, 0.11), 0.74, 0.32, Color.BLACK, 0.0, _stone_normal_tex)
				p_shaft.position = Vector3(0.0, 1.22, -0.22)
				root.add_child(p_shaft)
				for sgn in [-1.0, 1.0]:
					var prong := _make_prism(0.11, 0.035, 1.15, 5, Color(0.10, 0.08, 0.15), 0.65, 0.42)
					prong.position = Vector3(sgn * 0.34, 2.38, -0.22)
					prong.rotation_degrees.z = sgn * 11.0
					root.add_child(prong)
			var p_orb := MeshInstance3D.new()
			var psm := SphereMesh.new()
			psm.radius = 0.32
			psm.height = 0.88
			psm.radial_segments = 5
			psm.rings = 2
			var pmat := StandardMaterial3D.new()
			pmat.albedo_color = Color(0.62, 0.34, 0.96)
			pmat.roughness = 0.16
			pmat.metallic = 0.18
			pmat.emission_enabled = true
			pmat.emission = Color(0.76, 0.44, 1.0)
			pmat.emission_energy_multiplier = 0.85
			psm.material = pmat
			p_orb.mesh = psm
			p_orb.position = Vector3(0.0, 2.48, -0.22)
			root.add_child(p_orb)
			_pylon_orbs.append(p_orb)

			var pl := OmniLight3D.new()
			pl.light_color = Color(0.76, 0.44, 1.0)
			pl.light_energy = 0.85
			pl.omni_range = 14.0
			pl.position = Vector3(0.0, 2.55, 0.32)
			root.add_child(pl)
			_pylon_lights.append(pl)
	return root


## Old Zadok Allen (char_zadok.glb), waiting by the wharf pilings behind the walking lane with his
## harbour lantern lit. He breathes, and turns his head to Dyer when he comes near.
const ZADOK_Z := -1.42 # behind the hotspot marker, so his lantern hand stays back of TownBuilder.PROP_FRONT_Z

func _build_zadok() -> Node3D:
	var npc := CampusRooms.FacultyIdle.new()
	npc.name = "FieldNpc_zadok"
	npc.set_meta("field_npc", "zadok")
	npc.notice_chapter = 5
	npc.position = Vector3(0.0, 0.0, ZADOK_Z)
	npc.rotation_degrees.y = -78.0
	var path := "res://assets/models/char_zadok.glb"
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		push_warning("Field NPC model missing: char_zadok")
		return npc
	var rig := scene.instantiate() as Node3D
	rig.name = "Rig"
	Actors3D.apply_companion_clean_ink(rig)
	npc.add_child(rig)
	npc.bind(rig, 2.3)
	# soft contact shadow under his boots, like the Professor's
	var shadow := MeshInstance3D.new()
	shadow.name = "ContactShadow"
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.80, 0.64)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_texture = CampusTextures.soft_blob()
	smat.albedo_color = Color(0.0, 0.0, 0.0, 0.60)
	plane.material = smat
	shadow.mesh = plane
	shadow.position = Vector3(0.04, 0.024, 0.0)
	shadow.rotation_degrees.y = 78.0
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	npc.add_child(shadow)
	# the lantern in his right hand throws a small warm pool on the planks
	var lamp := OmniLight3D.new()
	lamp.name = "ZadokLanternLight"
	lamp.light_color = Color(1.0, 0.66, 0.28)
	lamp.light_energy = 2.6
	lamp.omni_range = 4.6
	lamp.omni_attenuation = 1.3
	lamp.position = Vector3(0.24, 0.84, 0.20)
	npc.add_child(lamp)
	return npc


func _build_violet_rim_bay(cx: float, z_idx: int) -> Node3D:
	# Open-sky Chapter III cyclopean parapet & shattered colonnade framing the western mirage
	var root := Node3D.new()
	root.name = "VioletRimBay_%d" % z_idx
	root.position = Vector3(cx, 0.0, 0.0)
	var obs := Color(0.055, 0.050, 0.082)
	var obs_dark := Color(0.032, 0.028, 0.052)
	var trim_v := Color(0.62, 0.36, 0.96)

	var causeway := _make_box(Vector3(GameState.ZONE_LEN + 0.45, 0.36, 5.2), obs, 0.84, 0.18)
	causeway.position = Vector3(0.0, -0.18, -0.65)
	root.add_child(causeway)

	if _loaded_scenes.has("tile_flagstone"):
		for ft_i in range(2):
			var ft := _camp_model("tile_flagstone")
			ft.name = "RimFlagstone_%d" % ft_i
			ft.position = Vector3(-4.0 + float(ft_i) * 8.0, 0.0, 0.0)
			root.add_child(ft)

	var curb := _make_box(Vector3(GameState.ZONE_LEN + 0.40, 0.24, 0.42), obs_dark, 0.78, 0.24)
	curb.position = Vector3(0.0, 0.12, -2.85)
	root.add_child(curb)

	var inlay := _make_box(Vector3(GameState.ZONE_LEN - 0.6, 0.04, 0.10), trim_v, 0.34, 0.55, trim_v, 0.65, false)
	inlay.position = Vector3(0.0, 0.02, -2.55)
	root.add_child(inlay)

	# Broken five-sided cyclopean pillars spaced wide apart so the western mirage peaks command the horizon
	var pillar_offsets := [-6.2, -1.8, 2.4, 6.4]
	for p_i in range(pillar_offsets.size()):
		var px: float = pillar_offsets[p_i]
		var ph: float = 2.9 + float(((z_idx + p_i) * 3) % 4) * 0.82
		if _loaded_scenes.has("kit_catwalk_pillar"):
			var col_m := _camp_model("kit_catwalk_pillar")
			col_m.name = "RimPillar_%d" % p_i
			col_m.position = Vector3(px, 0.0, -2.75)
			col_m.scale = Vector3(1.55, ph, 1.55)
			col_m.rotation_degrees.y = float(p_i * 36 + z_idx * 18)
			root.add_child(col_m)
		else:
			var col := _make_prism(0.48, 0.36, ph, 5, obs_dark, 0.84, 0.20, Color.BLACK, 0.0, _stone_normal_tex)
			col.position = Vector3(px, ph * 0.5, -2.75)
			col.rotation_degrees.y = float(p_i * 36 + z_idx * 18)
			root.add_child(col)

		var shard := _make_prism(0.32, 0.06, 0.95, 5, obs, 0.80, 0.22, Color.BLACK, 0.0, _stone_normal_tex)
		shard.position = Vector3(px + 0.08, ph + 0.28, -2.75)
		shard.rotation_degrees = Vector3(0.0, float(p_i) * 40.0, -14.0 if p_i % 2 == 0 else 16.0)
		root.add_child(shard)

	# Broken overhead Gothic-pentagonal arch rib framing the open violet sky
	for sgn in [-1.0, 1.0]:
		var rib := _make_box(Vector3(2.8, 0.36, 0.55), obs_dark, 0.84, 0.20)
		rib.position = Vector3(sgn * 4.6, 4.35, -2.72)
		rib.rotation_degrees.z = -sgn * 19.0
		root.add_child(rib)
	return root


func _build_parallax_violet_rim_skyline() -> Node3D:
	# Colossal Range Beyond the Mountains: monolithic jagged black peaks & violet mirage lightning fissures
	var root := Node3D.new()
	root.name = "ParallaxVioletRimSkyline"
	root.position = Vector3(0.0, -1.2, -13.8)
	var peak_col := Color(0.014, 0.010, 0.026)
	var ridge_col := Color(0.024, 0.018, 0.044)
	var vein_col := Color(0.70, 0.38, 1.0)

	var peak_specs := [
		[-6.0, 4.2, 13.5, -3.0],
		[-0.5, 5.4, 16.8, -4.2],
		[ 5.5, 4.8, 15.2, -2.6],
		[11.8, 6.2, 18.6, -4.8],
		[18.4, 4.9, 15.8, -3.1],
		[24.6, 5.8, 17.6, -4.4],
		[31.2, 5.1, 16.0, -2.8],
		[37.8, 6.0, 18.2, -4.0],
	]
	for idx in range(peak_specs.size()):
		var sp: Array = peak_specs[idx]
		var px: float = sp[0]
		var pr: float = sp[1]
		var ph: float = sp[2]
		var pz: float = sp[3]
		var peak := _make_prism(pr, 0.14, ph, 5, peak_col if idx % 2 == 1 else ridge_col, 0.90, 0.12, Color.BLACK, 0.0, _stone_normal_tex)
		peak.position = Vector3(px, ph * 0.46, pz)
		peak.rotation_degrees = Vector3(0.0, float(idx) * 29.0, float((idx % 3) - 1) * 4.5)
		root.add_child(peak)

		# Carved non-Euclidean cyclopean citadel ramparts clinging to the impossible peaks
		var bastion := _make_prism(pr * 0.32, pr * 0.24, ph * 0.26, 5, peak_col, 0.84, 0.20)
		bastion.position = Vector3(px + 0.55, ph * 0.54, pz + 1.15)
		bastion.rotation_degrees.y = float(idx) * 36.0
		root.add_child(bastion)

		var vein := _make_box(Vector3(0.14, ph * 0.34, 0.14), vein_col, 0.25, 0.0, vein_col, 1.85, false)
		vein.position = Vector3(px + 0.42, ph * 0.62, pz + 1.48)
		vein.rotation_degrees.z = -12.0 if idx % 2 == 0 else 14.0
		root.add_child(vein)

	# Glowing five-pointed astral mirage sigil suspended high in the western sky
	for arm_i in range(5):
		var ang := deg_to_rad(float(arm_i) * 72.0 - 90.0)
		var ray := _make_box(Vector3(0.12, 2.35, 0.08), vein_col, 0.20, 0.0, vein_col, 2.4, false)
		ray.position = Vector3(17.5 + cos(ang) * 1.15, 11.6 + sin(ang) * 1.15, -5.2)
		ray.rotation.z = ang + PI * 0.5
		root.add_child(ray)
	return root


func _build_parallax_elder_skyline() -> Node3D:
	# Colossal distant five-sided Elder City cyclopean towers & high sky-bridges moving at 0.56x camera parallax
	var root := Node3D.new()
	root.name = "ParallaxElderSkyline"
	root.position = Vector3(0.0, -0.4, -13.6)
	var obs := Color(0.022, 0.032, 0.048)
	var tower_specs := [
		[-4.5, 1.55,  8.8, 3],
		[-0.6, 1.85, 10.6, 4],
		[ 3.4, 2.10, 11.8, 4],
		[ 7.4, 1.75,  9.9, 3],
		[11.4, 1.95, 11.1, 4],
		[16.2, 1.70,  9.5, 3],
		[21.6, 2.05, 11.4, 4],
		[27.2, 1.80, 10.2, 3],
		[33.4, 2.00, 11.2, 4],
	]
	for idx in range(tower_specs.size()):
		var sp: Array = tower_specs[idx]
		var tx: float = sp[0]
		var br: float = sp[1]
		var th: float = sp[2]
		var tiers: int = sp[3]
		var tz := float(idx % 2) * -1.1
		for k in range(tiers):
			var frac := float(k) / float(tiers)
			var seg_h := (th * 0.82) / float(tiers)
			var r0 := br * (1.0 - frac * 0.48)
			var tier_mesh := _make_prism(r0, r0 * 0.86, seg_h + 0.25, 5, obs, 0.88, 0.12, Color.BLACK, 0.0, _stone_normal_tex)
			tier_mesh.position = Vector3(tx, frac * th * 0.80 + seg_h * 0.5, tz)
			tier_mesh.rotation_degrees.y = float(idx) * 24.0
			root.add_child(tier_mesh)
		var crown := _make_prism(br * 0.40, 0.07, th * 0.24, 5, obs, 0.85, 0.14)
		crown.position = Vector3(tx, th * 0.88, tz)
		crown.rotation_degrees.y = float(idx) * 24.0
		root.add_child(crown)
	# Broken cyclopean high sky-bridges spanning between monolithic Elder spires
	for b_pair in [[-0.6, 3.4, 7.2], [3.4, 7.4, 6.6], [7.4, 11.4, 7.0], [21.6, 27.2, 6.9]]:
		var bx0: float = b_pair[0]
		var bx1: float = b_pair[1]
		var by: float = b_pair[2]
		var span := bx1 - bx0
		var br_l := _make_box(Vector3(span * 0.36, 0.42, 0.65), obs, 0.88, 0.10)
		br_l.position = Vector3(bx0 + span * 0.21, by, -0.5)
		br_l.rotation_degrees.z = -5.0
		root.add_child(br_l)
		var br_r := _make_box(Vector3(span * 0.32, 0.40, 0.65), obs, 0.88, 0.10)
		br_r.position = Vector3(bx1 - span * 0.18, by - 0.18, -0.5)
		br_r.rotation_degrees.z = 7.0
		root.add_child(br_r)
	# Colossal distant Antarctic mountain range silhouettes behind the Elder spires (past 3D outline fade)
	var mtn_col := Color(0.036, 0.054, 0.082)
	var mtn_specs := [
		[-12.0, 6.2, 22.0, -14.0],
		[ -1.5, 7.8, 28.0, -16.5],
		[ 10.5, 7.0, 25.5, -15.0],
		[ 23.0, 8.2, 30.0, -17.5],
		[ 36.0, 6.8, 24.0, -14.8],
	]
	for m_i in range(mtn_specs.size()):
		var ms: Array = mtn_specs[m_i]
		var peak := _make_prism(float(ms[1]), 0.35, float(ms[2]), 5, mtn_col, 0.96, 0.04)
		peak.position = Vector3(float(ms[0]), float(ms[2]) * 0.42, float(ms[3]))
		peak.rotation_degrees = Vector3(0.0, float(m_i) * 33.0, float((m_i % 3) - 1) * 3.0)
		root.add_child(peak)
	return root


func _build_platform(plat: Dictionary) -> Node3D:
	var x0: float = float(plat["x0"])
	var x1: float = float(plat["x1"])
	var py: float = float(plat["y"])
	var w := maxf(1.2, x1 - x0)
	var cx := (x0 + x1) * 0.5
	var kind: String = String(plat.get("kind", "basalt_catwalk"))

	var root := Node3D.new()
	root.name = String(plat.get("id", "Platform"))
	root.position = Vector3(cx, py, -0.05)

	if kind == "ice_shelf":
		# Sculpted crystalline glacial shelf + rolled snow crust + hanging icicle teeth
		if _loaded_scenes.has("kit_ice_shelf"):
			var seg_cnt := maxi(1, int(roundf(w / 1.45)))
			var seg_w := w / float(seg_cnt)
			for s_i in range(seg_cnt):
				var seg := _camp_model("kit_ice_shelf")
				seg.name = "IceShelfSeg_%d" % s_i
				seg.position = Vector3(-w * 0.5 + (float(s_i) + 0.5) * seg_w, 0.0, 0.0)
				seg.scale = Vector3(seg_w * (-1.0 if s_i % 2 == 1 else 1.0), 1.0, 1.0)
				root.add_child(seg)
		else:
			var ice_deck := _make_box(Vector3(w, 0.28, 1.52), Color(0.34, 0.58, 0.72), 0.40, 0.06, Color(0.18, 0.42, 0.56), 0.22, false)
			var imat := (ice_deck.mesh as BoxMesh).material as StandardMaterial3D
			if imat and _ice_normal_tex:
				imat.normal_enabled = true
				imat.normal_texture = _ice_normal_tex
				imat.normal_scale = 0.50
				imat.uv1_triplanar = true
				imat.uv1_scale = Vector3(0.45, 0.45, 0.45)
			ice_deck.position = Vector3(0.0, -0.14, 0.0)
			root.add_child(ice_deck)

			var snow_cap := _make_box(Vector3(w + 0.08, 0.07, 1.56), Color(0.68, 0.77, 0.85), 0.92, 0.0, Color.BLACK, 0.0, false)
			snow_cap.position = Vector3(0.0, -0.01, 0.0)
			root.add_child(snow_cap)

		var tooth_cnt := maxi(3, int(roundf(w / 1.4)))
		for i in range(tooth_cnt):
			var tx := lerpf(-w * 0.44, w * 0.44, float(i) / float(maxi(1, tooth_cnt - 1)))
			var th := 0.55 + float((i * 3) % 4) * 0.18
			var tooth := _make_prism(0.24, 0.03, th, 5, Color(0.42, 0.68, 0.82), 0.20, 0.05, Color(0.20, 0.46, 0.60), 0.18, _ice_normal_tex)
			tooth.rotation_degrees.z = 180.0 + float((i % 3) - 1) * 6.0
			# Under a low step the icicles hang behind the walking lane, not in it
			var tooth_z := -0.22 + float(i % 2) * 0.35 if py >= 1.8 else -0.55 - float(i % 2) * 0.2
			tooth.position = Vector3(tx, -0.26 - th * 0.45, tooth_z)
			root.add_child(tooth)
		if py >= OVERHEAD_LEDGE_Y:
			_dress_overhead_ledge(root, w, 0.28, 0.76, Color(0.05, 0.11, 0.17), true)
		else:
			_dress_low_step(root, w, py, 0.76, true)
	elif kind == "stair_step":
		# Crumbling stepped five-sided basalt masonry treads leading up to upper catwalks
		if _loaded_scenes.has("kit_stair_steps"):
			var st := _camp_model("kit_stair_steps")
			st.name = "StairSteps"
			# Stands behind the walking lane so nothing solid-looking is walked through
			st.position = Vector3(0.0, -py, -0.47)
			st.scale = Vector3(w, py, 1.0)
			root.add_child(st)
		else:
			var treads := 3
			for t_i in range(treads):
				var frac := float(t_i + 1) / float(treads)
				var step_h := py * frac
				var step_w := w / float(treads) + 0.14
				var sx := -w * 0.5 + (float(t_i) + 0.5) * (w / float(treads))
				# The treads stand behind the walking lane: the step is a ledge to jump
				# onto, not a block, so nothing solid-looking is walked through.
				var blk := _make_box(Vector3(step_w, step_h, 0.80), Color(0.09, 0.11, 0.14), 0.86, 0.12)
				blk.position = Vector3(sx, -py + step_h * 0.5, -0.47)
				root.add_child(blk)
		var trim := _make_box(Vector3(w + 0.06, 0.07, 0.10), Color(0.58, 0.44, 0.22), 0.40, 0.78, Color(0.72, 0.54, 0.24), 0.45, false)
		trim.position = Vector3(0.0, -0.04, -0.03)
		root.add_child(trim)
		_dress_low_step(root, w, py, -0.03, false)
	elif String(plat.get("phase_mode", "always")) in ["lantern_solid", "shadow_solid"]:
		var lmode := String(plat.get("phase_mode", "always"))
		var is_lantern := lmode == "lantern_solid"
		# Solid: a real slab (dark hammered bronze/obsidian body, glowing rim, shimmering face). Phased out: drifting dashed ghost.
		var base_col := Color(0.16, 0.11, 0.048, 0.94) if is_lantern else Color(0.085, 0.055, 0.16, 0.94)
		var em_col := Color(0.95, 0.72, 0.28) if is_lantern else Color(0.50, 0.30, 0.92)
		var deck := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, 0.22, 1.44)
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = base_col
		mat.roughness = 0.44 if is_lantern else 0.56
		mat.metallic = 0.62 if is_lantern else 0.24
		mat.emission_enabled = true
		mat.emission = em_col
		mat.emission_energy_multiplier = DUAL_SOLID_EMISSION
		bm.material = mat
		deck.mesh = bm
		deck.position = Vector3(0.0, -0.11, 0.0)
		root.add_child(deck)
		var trim := _make_box(Vector3(w + 0.06, 0.05, 0.08), em_col, 0.25, 0.65, em_col, 1.15, false)
		trim.position = Vector3(0.0, -0.04, 0.72)
		root.add_child(trim)

		# Shimmer sheet on the front face: carbide heat-flicker (amber) or slow void drift (violet-indigo)
		var shimmer := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(w, 0.30)
		var smat := ShaderMaterial.new()
		smat.shader = _dual_shimmer_shader()
		smat.set_shader_parameter("tint", em_col)
		smat.set_shader_parameter("voidish", 0.0 if is_lantern else 1.0)
		smat.set_shader_parameter("span", w)
		smat.set_shader_parameter("solid", 1.0)
		qm.material = smat
		shimmer.mesh = qm
		shimmer.position = Vector3(0.0, -0.12, 0.735)
		shimmer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(shimmer)

		# Only there while the slab is solid: dark underside and the two end caps that make it read as mass
		var dress := Node3D.new()
		dress.name = "SolidDress"
		root.add_child(dress)
		var under := _make_box(Vector3(w - 0.10, 0.08, 1.34), base_col.darkened(0.72), 0.95, 0.0, Color.BLACK, 0.0, false)
		under.position = Vector3(0.0, -0.25, 0.0)
		dress.add_child(under)
		for sgn in [-1.0, 1.0]:
			var cap := _make_prism(0.13, 0.09, 0.30, 5, base_col.lightened(0.10), 0.36, 0.70 if is_lantern else 0.30, em_col, 0.70)
			cap.position = Vector3(sgn * (w * 0.5 - 0.05), -0.10, 0.58)
			dress.add_child(cap)

		root.set_meta("plat_id", String(plat.get("id", "")))
		root.set_meta("x0", float(plat.get("x0", 0.0)))
		root.set_meta("x1", float(plat.get("x1", 0.0)))
		root.set_meta("phase_mode", lmode)
		root.set_meta("dual_mat", mat)
		root.set_meta("dual_trim", trim)
		root.set_meta("dual_shimmer", smat)
		root.set_meta("dual_dress", dress)
	elif GameState.chapter in [5, 6, 7, 8]:
		# Chapter-authentic elevated walkways for Chapters V-VIII (replacing the Antarctic basalt catwalk)
		var ch := GameState.chapter
		if ch == 5:
			# Innsmouth: Rotting brine-soaked wharf timber deck, cross-joists, tarred pilings & green slime bands
			var stringer := _make_box(Vector3(w, 0.16, 1.38), Color(0.14, 0.18, 0.17), 0.92)
			stringer.name = "InnsmouthWharfStringer"
			stringer.position = Vector3(0.0, -0.18, 0.0)
			root.add_child(stringer)
			var plank_cnt := maxi(4, int(roundf(w / 0.62)))
			var pw := w / float(plank_cnt)
			for p_i in range(plank_cnt):
				var px := -w * 0.5 + (float(p_i) + 0.5) * pw
				var rot_var := 1.4 if p_i % 3 == 0 else (-1.2 if p_i % 3 == 1 else 0.4)
				var pcol := Color(0.20, 0.26, 0.24) if p_i % 2 == 0 else Color(0.16, 0.22, 0.20)
				var plank := _make_box(Vector3(pw - 0.04, 0.09, 1.50), pcol, 0.88)
				plank.position = Vector3(px, -0.05, 0.0)
				plank.rotation_degrees.z = rot_var
				root.add_child(plank)
			var trim := _make_box(Vector3(w + 0.06, 0.06, 0.08), Color(0.32, 0.52, 0.42), 0.48, 0.52, Color(0.38, 0.62, 0.50), 0.28, false)
			trim.position = Vector3(0.0, -0.06, 0.74)
			root.add_child(trim)
			if py >= OVERHEAD_LEDGE_Y:
				_dress_overhead_ledge(root, w, 0.26, 0.75, Color(0.05, 0.09, 0.09), false)
			var pile_cnt := maxi(2, int(roundf(w / 2.8)) + 1)
			for i in range(pile_cnt):
				var bx := lerpf(-w * 0.44, w * 0.44, float(i) / float(maxi(1, pile_cnt - 1)))
				var pile := _make_prism(0.18, 0.21, py, 8, Color(0.14, 0.16, 0.14), 0.94, 0.04, Color.BLACK, 0.0, _stone_normal_tex)
				pile.position = Vector3(bx, -py * 0.5, -0.78)
				root.add_child(pile)
				var algae := _make_prism(0.20, 0.21, 0.36, 8, Color(0.08, 0.24, 0.14), 0.46)
				algae.position = Vector3(bx, -py + 0.48, -0.78)
				root.add_child(algae)
				var bollard := _make_prism(0.11, 0.12, 0.52, 8, Color(0.18, 0.20, 0.18), 0.92)
				bollard.position = Vector3(bx, 0.24, -0.68)
				root.add_child(bollard)
			for sgn in [-1.0, 1.0]:
				var cleat := _make_box(Vector3(0.26, 0.10, 0.12), Color(0.68, 0.54, 0.24), 0.36, 0.86, Color(0.86, 0.66, 0.28), 0.55, false)
				cleat.position = Vector3(sgn * (w * 0.5 - 0.12), -0.06, 0.68)
				root.add_child(cleat)
		elif ch == 6:
			# Dunwich: Dry-laid New England fieldstone piers + rough-hewn weathered barn-oak loft deck
			var beam := _make_box(Vector3(w, 0.18, 1.36), Color(0.24, 0.16, 0.10), 0.92)
			beam.name = "DunwichOakBeam"
			beam.position = Vector3(0.0, -0.17, 0.0)
			root.add_child(beam)
			var plank_cnt := maxi(4, int(roundf(w / 0.72)))
			var pw := w / float(plank_cnt)
			for p_i in range(plank_cnt):
				var px := -w * 0.5 + (float(p_i) + 0.5) * pw
				var ocol := Color(0.34, 0.23, 0.14) if p_i % 2 == 0 else Color(0.28, 0.19, 0.11)
				var plank := _make_box(Vector3(pw - 0.03, 0.09, 1.50), ocol, 0.92)
				plank.position = Vector3(px, -0.04, 0.0)
				root.add_child(plank)
			var trim := _make_box(Vector3(w + 0.06, 0.06, 0.08), Color(0.62, 0.42, 0.20), 0.46, 0.64, Color(0.78, 0.52, 0.22), 0.32, false)
			trim.position = Vector3(0.0, -0.05, 0.74)
			root.add_child(trim)
			if py >= OVERHEAD_LEDGE_Y:
				_dress_overhead_ledge(root, w, 0.26, 0.75, Color(0.10, 0.07, 0.05), false)
			var pier_cnt := maxi(2, int(roundf(w / 3.0)) + 1)
			for i in range(pier_cnt):
				var bx := lerpf(-w * 0.43, w * 0.43, float(i) / float(maxi(1, pier_cnt - 1)))
				var courses := maxi(3, int(roundf(py / 0.42)))
				var ch_h := py / float(courses)
				for c_i in range(courses):
					var sw := 0.54 - float(c_i % 2) * 0.06
					var st := _make_box(Vector3(sw, ch_h + 0.02, 0.54), Color(0.28, 0.25, 0.21) if c_i % 2 == 0 else Color(0.23, 0.20, 0.17), 0.95)
					st.position = Vector3(bx + (0.03 if c_i % 2 == 0 else -0.03), -py + (float(c_i) + 0.5) * ch_h, -0.78)
					root.add_child(st)
				var post := _make_box(Vector3(0.14, 0.46, 0.14), Color(0.26, 0.18, 0.11), 0.92)
				post.position = Vector3(bx, 0.22, -0.68)
				root.add_child(post)
			for sgn in [-1.0, 1.0]:
				var strap := _make_box(Vector3(0.18, 0.24, 0.12), Color(0.54, 0.34, 0.18), 0.42, 0.82, Color(0.84, 0.56, 0.24), 0.48, false)
				strap.position = Vector3(sgn * (w * 0.5 - 0.09), -0.11, 0.68)
				root.add_child(strap)
		elif ch == 7:
			# Commoriom: Frost-rimmed Hyperborean obsidian gallery bridge + fluted bronze-collared columns
			var deck := _make_box(Vector3(w, 0.24, 1.48), Color(0.08, 0.12, 0.20), 0.58, 0.26)
			deck.name = "CommoriomObsidianDeck"
			deck.position = Vector3(0.0, -0.12, 0.0)
			root.add_child(deck)
			var frost_cap := _make_box(Vector3(w + 0.04, 0.05, 1.52), Color(0.42, 0.58, 0.76), 0.78, 0.08, Color(0.28, 0.48, 0.72), 0.22, false)
			frost_cap.position = Vector3(0.0, -0.015, 0.0)
			root.add_child(frost_cap)
			var trim := _make_box(Vector3(w + 0.06, 0.06, 0.08), Color(0.44, 0.68, 0.92), 0.30, 0.68, Color(0.42, 0.68, 0.98), 0.52, false)
			trim.position = Vector3(0.0, -0.07, 0.74)
			root.add_child(trim)
			if py >= OVERHEAD_LEDGE_Y:
				_dress_overhead_ledge(root, w, 0.26, 0.75, Color(0.04, 0.06, 0.12), false)
			var col_cnt := maxi(2, int(roundf(w / 2.8)) + 1)
			for i in range(col_cnt):
				var bx := lerpf(-w * 0.44, w * 0.44, float(i) / float(maxi(1, col_cnt - 1)))
				var col := _make_prism(0.22, 0.18, py, 8, Color(0.09, 0.12, 0.22), 0.58, 0.30, Color.BLACK, 0.0, _stone_normal_tex)
				col.position = Vector3(bx, -py * 0.5, -0.80)
				root.add_child(col)
				var bronze_cap := _make_prism(0.28, 0.22, 0.18, 8, Color(0.64, 0.52, 0.26), 0.34, 0.86)
				bronze_cap.position = Vector3(bx, -0.32, -0.80)
				root.add_child(bronze_cap)
			for sgn in [-1.0, 1.0]:
				var clasp := _make_prism(0.14, 0.10, 0.28, 6, Color(0.68, 0.54, 0.26), 0.32, 0.88, Color(0.54, 0.76, 0.98), 0.62)
				clasp.position = Vector3(sgn * (w * 0.5 - 0.06), -0.10, 0.64)
				root.add_child(clasp)
		else:
			# Stregoicavar (Ch. VIII): Ruined Carpathian fortress rampart — mountain slate corbels & charred ironwood planks
			var ramp := _make_box(Vector3(w, 0.20, 1.40), Color(0.16, 0.11, 0.12), 0.92)
			ramp.name = "StregoicavarRampart"
			ramp.position = Vector3(0.0, -0.16, 0.0)
			root.add_child(ramp)
			var plank_cnt := maxi(4, int(roundf(w / 0.68)))
			var pw := w / float(plank_cnt)
			for p_i in range(plank_cnt):
				var px := -w * 0.5 + (float(p_i) + 0.5) * pw
				var charred := _make_box(Vector3(pw - 0.03, 0.08, 1.50), Color(0.22, 0.13, 0.12) if p_i % 2 == 0 else Color(0.15, 0.10, 0.10), 0.94)
				charred.position = Vector3(px, -0.04, 0.0)
				root.add_child(charred)
			var trim := _make_box(Vector3(w + 0.06, 0.06, 0.08), Color(0.58, 0.26, 0.18), 0.42, 0.72, Color(0.84, 0.36, 0.18), 0.42, false)
			trim.position = Vector3(0.0, -0.06, 0.74)
			root.add_child(trim)
			if py >= OVERHEAD_LEDGE_Y:
				_dress_overhead_ledge(root, w, 0.26, 0.75, Color(0.07, 0.04, 0.05), false)
			var pier_cnt := maxi(2, int(roundf(w / 2.8)) + 1)
			for i in range(pier_cnt):
				var bx := lerpf(-w * 0.44, w * 0.44, float(i) / float(maxi(1, pier_cnt - 1)))
				var pier := _make_prism(0.26, 0.20, py, 6, Color(0.18, 0.14, 0.16), 0.92, 0.08, Color.BLACK, 0.0, _stone_normal_tex)
				pier.position = Vector3(bx, -py * 0.5, -0.80)
				root.add_child(pier)
				var merlon := _make_box(Vector3(0.36, 0.42, 0.22), Color(0.20, 0.15, 0.17), 0.92)
				merlon.position = Vector3(bx, 0.20, -0.68)
				root.add_child(merlon)
			for sgn in [-1.0, 1.0]:
				var iron_b := _make_box(Vector3(0.16, 0.28, 0.12), Color(0.14, 0.12, 0.13), 0.42, 0.88, Color(0.92, 0.42, 0.20), 0.55, false)
				iron_b.position = Vector3(sgn * (w * 0.5 - 0.08), -0.10, 0.68)
				root.add_child(iron_b)
	else:
		# Elevated five-sided basalt catwalk (Ruins, Subterranean Sea, & Chapter III Violet Rim Sky-Bridge)
		var is_sea := kind == "sea_catwalk"
		var is_rim := kind == "rim_skybridge"
		var stone_col := Color(0.055, 0.050, 0.088) if is_rim else (Color(0.06, 0.10, 0.13) if is_sea else Color(0.09, 0.11, 0.14))
		var trim_col := Color(0.70, 0.40, 1.0) if is_rim else (Color(0.28, 0.78, 0.86) if is_sea else Color(0.64, 0.48, 0.24))
		if _loaded_scenes.has("kit_catwalk"):
			var seg_cnt := maxi(1, int(roundf(w / 1.35)))
			var seg_w := w / float(seg_cnt)
			for s_i in range(seg_cnt):
				var seg := _camp_model("kit_catwalk")
				seg.name = "CatwalkSeg_%d" % s_i
				seg.position = Vector3(-w * 0.5 + (float(s_i) + 0.5) * seg_w, 0.0, 0.0)
				seg.scale = Vector3(seg_w, 1.0, 1.0)
				root.add_child(seg)
		else:
			var deck := _make_box(Vector3(w, 0.26, 1.50), stone_col, 0.82, 0.16)
			deck.position = Vector3(0.0, -0.13, 0.0)
			root.add_child(deck)
		if py >= OVERHEAD_LEDGE_Y:
			_dress_overhead_ledge(root, w, 0.26, 0.75, stone_col.darkened(0.62), false)

		# Carved front cornice strip + glowing Ice-Pick mantle brass/cyan/violet edge brackets at x0 & x1
		var cornice := _make_box(Vector3(w + 0.06, 0.06, 0.08), trim_col, 0.36, 0.68, trim_col, 1.05 if is_rim else (0.75 if is_sea else 0.42), false)
		cornice.position = Vector3(0.0, -0.05, 0.74)
		root.add_child(cornice)

		for sgn in [-1.0, 1.0]:
			var lip := _make_prism(0.16, 0.12, 0.32, 5, Color(0.72, 0.54, 0.24), 0.32, 0.88, Color(0.92, 0.68, 0.28), 0.85)
			lip.position = Vector3(sgn * (w * 0.5 - 0.04), -0.10, 0.56)
			root.add_child(lip)

		# Sculpted five-sided corbel brackets & fluted support piers (z=-0.82 so ground lane stays 100% unobstructed)
		var corbel_cnt := maxi(2, int(roundf(w / 2.6)) + 1)
		for i in range(corbel_cnt):
			var bx := lerpf(-w * 0.45, w * 0.45, float(i) / float(maxi(1, corbel_cnt - 1)))
			if _loaded_scenes.has("kit_catwalk_corbel"):
				var corb := _camp_model("kit_catwalk_corbel")
				corb.name = "CatwalkCorbel_%d" % i
				corb.position = Vector3(bx, -0.22, -0.10)
				root.add_child(corb)
			else:
				var corbel := _make_prism(0.32, 0.10, 0.92, 5, stone_col.darkened(0.15), 0.86, 0.14, Color.BLACK, 0.0, _stone_normal_tex)
				corbel.position = Vector3(bx, -0.68, -0.12)
				root.add_child(corbel)
			if i == 0 or i == corbel_cnt - 1:
				if _loaded_scenes.has("kit_catwalk_pillar"):
					var pil := _camp_model("kit_catwalk_pillar")
					pil.name = "CatwalkPillar_%d" % i
					pil.position = Vector3(bx, -py, -0.82)
					pil.scale = Vector3(1.0, maxf(0.5, py - 0.18), 1.0)
					root.add_child(pil)
				else:
					var post := _make_prism(0.22, 0.20, py, 5, stone_col.darkened(0.22), 0.88, 0.12, Color.BLACK, 0.0, _stone_normal_tex)
					post.position = Vector3(bx, -py * 0.5, -0.82)
					root.add_child(post)
			# Low broken back-railing stubs behind Dyer's silhouette
			var rail_stub := _make_prism(0.11, 0.08, 0.48, 5, stone_col.lightened(0.06), 0.84, 0.15)
			rail_stub.position = Vector3(bx, 0.22, -0.68)
			root.add_child(rail_stub)
	return root


## Platforms at or above this height need the Ice Pick to mantle (matches the y >= 2.20 ledges in GameState).
const OVERHEAD_LEDGE_Y := 1.8
const DUAL_SOLID_EMISSION := 0.42
const DUAL_PHASED_EMISSION := 0.10

static var _dual_shader: Shader


## Visual cue only (no physics): an overhead ledge that has to be mantled with the Ice Pick.
## Dark underside so it reads as a solid mass overhead; on ice, a pale beveled frost lip along the
## front edge and a brass piton with a steel ring and two pick scars at each outer corner.
func _dress_overhead_ledge(root: Node3D, w: float, deck_h: float, front_z: float, under_col: Color, icy: bool) -> void:
	# A thick, near-black soffit flush with the front face: from the lane the slab reads as a solid
	# roof overhead (it is one: without the Ice Pick the player's head stops against it).
	var under := _make_box(Vector3(w - 0.04, 0.17, front_z * 2.0 - 0.02), under_col.darkened(0.42), 0.97, 0.0, Color.BLACK, 0.0, false)
	under.position = Vector3(0.0, -deck_h - 0.075, 0.0)
	under.name = "LedgeUnderside"
	root.add_child(under)
	if not icy:
		return
	# Brass corner straps on the two outer corners: the anchor cue, readable from across the bay
	for sgn in [-1.0, 1.0]:
		var strap := _make_box(Vector3(0.20, deck_h + 0.20, 0.035), Color(0.78, 0.58, 0.24), 0.34, 0.85, Color(0.95, 0.66, 0.24), 0.30, false)
		strap.position = Vector3(sgn * (w * 0.5 - 0.10), -deck_h * 0.5 - 0.06, front_z + 0.012)
		strap.name = "AnchorStrap"
		root.add_child(strap)
		for ry in [0.0, -deck_h - 0.10]:
			var rivet := _make_box(Vector3(0.05, 0.05, 0.03), Color(0.74, 0.80, 0.86), 0.24, 0.95, Color.BLACK, 0.0, false)
			rivet.position = Vector3(sgn * (w * 0.5 - 0.10), float(ry) - 0.02, front_z + 0.035)
			root.add_child(rivet)
	var lip := _make_box(Vector3(w + 0.05, 0.105, 0.105), Color(0.84, 0.93, 0.98), 0.62, 0.0, Color(0.55, 0.78, 0.92), 0.16, false)
	lip.position = Vector3(0.0, -0.025, front_z)
	lip.rotation_degrees.x = 45.0
	lip.name = "FrostLip"
	root.add_child(lip)
	for sgn in [-1.0, 1.0]:
		var ax: float = sgn * (w * 0.5 - 0.26)
		var piton := _make_prism(0.044, 0.024, 0.30, 5, Color(0.72, 0.54, 0.24), 0.30, 0.90, Color(0.92, 0.68, 0.28), 0.65)
		piton.position = Vector3(ax, -0.13, front_z + 0.06)
		piton.rotation_degrees = Vector3(78.0, 0.0, sgn * 10.0)
		piton.name = "PickAnchor"
		root.add_child(piton)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.052
		tm.outer_radius = 0.084
		tm.rings = 10
		tm.ring_segments = 5
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.70, 0.76, 0.82)
		rmat.roughness = 0.26
		rmat.metallic = 0.92
		tm.material = rmat
		ring.mesh = tm
		ring.position = Vector3(ax, -0.235, front_z + 0.19)
		ring.rotation_degrees.x = 90.0
		root.add_child(ring)
		# Two shallow pick scars beside the anchor: bright chipped ice
		for k in range(2):
			var scar := _make_box(Vector3(0.26 - float(k) * 0.08, 0.028, 0.02), Color(0.90, 0.97, 1.0), 0.50, 0.0, Color(0.70, 0.90, 1.0), 0.30, false)
			scar.position = Vector3(ax - sgn * (0.16 + float(k) * 0.10), -0.12 - float(k) * 0.05, front_z + 0.012)
			scar.rotation_degrees.z = sgn * (34.0 - float(k) * 12.0)
			root.add_child(scar)


## Visual cue only (no physics): a low step that is simply hopped onto. It stands on the ground
## (footing blocks behind the walking lane) and carries a pale trodden nose along its front edge;
## no anchors, no dark underside.
func _dress_low_step(root: Node3D, w: float, py: float, front_z: float, icy: bool) -> void:
	var nose_col := Color(0.90, 0.95, 0.98) if icy else Color(0.42, 0.43, 0.44)
	var nose := _make_box(Vector3(w + 0.04, 0.045, 0.16), nose_col, 0.88, 0.0, Color.BLACK, 0.0, false)
	nose.position = Vector3(0.0, 0.012, front_z - 0.07)
	nose.name = "StepNose"
	root.add_child(nose)
	if not icy:
		return
	var foot_h := maxf(0.2, py - 0.28)
	for sgn in [-1.0, 1.0]:
		var foot := _make_prism(0.40, 0.30, foot_h, 5, Color(0.26, 0.46, 0.60), 0.46, 0.04, Color(0.12, 0.30, 0.42), 0.14, _ice_normal_tex)
		foot.position = Vector3(sgn * w * 0.30, -0.28 - foot_h * 0.5, -0.62)
		foot.rotation_degrees.y = 18.0 * sgn
		root.add_child(foot)


## Additive shimmer for the dual-state slabs. `solid` 1 = flickering lit face, 0 = drifting dashed ghost outline.
func _dual_shimmer_shader() -> Shader:
	if _dual_shader == null:
		_dual_shader = Shader.new()
		_dual_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.95, 0.72, 0.28);
uniform float solid = 1.0;
uniform float voidish = 0.0;
uniform float span = 4.0;
void fragment() {
	float x = UV.x * span;
	// carbide: quick fine heat flicker, hottest along the top edge
	float carb = (0.55 + 0.45 * sin(x * 9.0 + TIME * 5.2) * sin(x * 3.3 - TIME * 2.3)) * (1.0 - UV.y * 0.6);
	// void: slow dark motes sliding through violet
	float v = sin(x * 2.2 + TIME * 0.8) * sin(UV.y * 6.0 - TIME * 0.6 + x);
	v = smoothstep(0.15, 0.95, v * 0.5 + 0.5);
	float body = mix(carb, v, voidish);
	float ends = smoothstep(0.0, 0.10, x) * smoothstep(0.0, 0.10, span - x);
	// phased out: only the outline remains, as drifting dashes
	float rim = max(step(UV.y, 0.14), step(0.86, UV.y));
	float dash = step(0.5, fract(x * 2.0 - TIME * 0.35));
	float a = mix(rim * dash * 0.50, (0.10 + body * 0.42) * ends, solid);
	ALBEDO = tint;
	ALPHA = a;
}
"""
	return _dual_shader


func _build_low_tunnel(tun: Dictionary) -> Node3D:
	# Sunken five-sided cyclopean basalt arch with 1.15m low crawl/slide clearance underneath
	var x0: float = float(tun["x0"])
	var x1: float = float(tun["x1"])
	var clr: float = float(tun.get("clearance", 1.15))
	var top_y: float = float(tun.get("top_y", 2.30))
	var w := maxf(1.6, x1 - x0)
	var cx := (x0 + x1) * 0.5
	var is_sea := String(tun.get("kind", "")) == "sea_arch"

	var root := Node3D.new()
	root.name = String(tun.get("id", "LowTunnel"))
	root.position = Vector3(cx, 0.0, -0.08)

	var stone_col := Color(0.05, 0.09, 0.12) if is_sea else Color(0.07, 0.09, 0.11)
	var lintel_h := maxf(0.65, top_y - clr)
	if _loaded_scenes.has("kit_basalt_arch"):
		var seg_cnt := maxi(1, int(roundf(w / 1.45)))
		var seg_w := w / float(seg_cnt)
		for s_i in range(seg_cnt):
			var seg := _camp_model("kit_basalt_arch")
			seg.name = "ArchSeg_%d" % s_i
			seg.position = Vector3(-w * 0.5 + (float(s_i) + 0.5) * seg_w, clr, 0.0)
			seg.scale = Vector3(seg_w, lintel_h, 1.0)
			root.add_child(seg)
	else:
		var lintel := _make_box(Vector3(w, lintel_h, 1.42), stone_col, 0.86, 0.14)
		lintel.position = Vector3(0.0, clr + lintel_h * 0.5, 0.0)
		root.add_child(lintel)

	# Chiseled soffit teeth & glowing threshold line at y=clearance so the slide gap reads crisply
	var seam_col := Color(0.30, 0.82, 0.90) if is_sea else Color(0.68, 0.50, 0.24)
	var soffit_bar := _make_box(Vector3(w + 0.04, 0.06, 0.10), seam_col, 0.38, 0.55, seam_col, 0.72, false)
	soffit_bar.position = Vector3(0.0, clr + 0.03, 0.68)
	root.add_child(soffit_bar)

	for sgn in [-1.0, 1.0]:
		var jamb := _make_prism(0.26, 0.22, top_y, 5, stone_col.darkened(0.15), 0.88, 0.12, Color.BLACK, 0.0, _stone_normal_tex)
		jamb.position = Vector3(sgn * (w * 0.5 - 0.12), top_y * 0.5, -0.72)
		root.add_child(jamb)

	var back_vault := _make_box(Vector3(w - 0.2, clr, 0.22), Color(0.015, 0.02, 0.028), 0.95, 0.0, Color.BLACK, 0.0, false)
	back_vault.position = Vector3(0.0, clr * 0.5, -0.78)
	root.add_child(back_vault)
	return root


## Pushes back any piece of zone scenery that stands up out of the floor in the
## plane the player walks in. Only real barriers (ice walls, shut bulkheads)
## may stand there; a boulder you can walk through reads as a broken wall.
func _clear_walk_lane(inst: Node3D) -> void:
	var stack: Array = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		if box.end.z > LANE_BACK_Z and box.position.y < 0.5 and box.end.y > 0.6 and box.size.x < 8.0:
			mi.global_position.z -= box.end.z - LANE_BACK_Z


func _build_windbreak(wx: float) -> Node3D:
	# Stacked angular dark basalt cairn slabs with a 1931 crimson surveyor's wind pennant
	var root := Node3D.new()
	# Set well back: it is shelter to stand in front of, not something in the way.
	root.position = Vector3(wx, 0.0, -1.75)
	var cairn_model := _camp_model("camp_cairn")
	if cairn_model:
		root.add_child(cairn_model)
	else:
		var slab1 := _make_prism(0.72, 0.54, 1.65, 5, Color(0.08, 0.10, 0.12), 0.88, 0.05, Color.BLACK, 0.0, _stone_normal_tex)
		slab1.position = Vector3(0.0, 0.82, 0.0)
		slab1.rotation_degrees = Vector3(0.0, 18.0, 7.0)
		root.add_child(slab1)
		var slab2 := _make_prism(0.48, 0.32, 1.15, 5, Color(0.11, 0.14, 0.17), 0.86, 0.04, Color.BLACK, 0.0, _ice_normal_tex)
		slab2.position = Vector3(-0.42, 0.58, 0.18)
		slab2.rotation_degrees = Vector3(5.0, -24.0, -12.0)
		root.add_child(slab2)
		var pole := _make_prism(0.025, 0.02, 2.35, 5, Color(0.28, 0.20, 0.12), 0.85)
		pole.position = Vector3(0.22, 1.18, 0.12)
		pole.rotation_degrees.z = -6.0
		root.add_child(pole)
	# Pale survey pennant: red is kept for danger
	var flag := _make_box(Vector3(0.48, 0.22, 0.03), Color(0.74, 0.90, 0.92), 0.90, 0.0, Color(0.61, 0.90, 0.93), 0.45, false)
	flag.position = Vector3(0.46, 2.15, 0.12)
	root.add_child(flag)
	return root


func _build_crevasse(wx: float, width: float) -> Node3D:
	# Deep jagged dark chasm spanned by a thin cracked glacial ice crust
	var root := Node3D.new()
	root.position = Vector3(wx, 0.0, 0.0)
	var chasm := _make_box(Vector3(width, 0.06, 3.2), Color(0.01, 0.015, 0.025), 0.95, 0.0, Color.BLACK, 0.0, false)
	chasm.position = Vector3(0.0, 0.01, 0.0)
	root.add_child(chasm)
	for sgn in [-1.0, 1.0]:
		var lip := _make_prism(0.26, 0.06, 0.65, 5, Color(0.46, 0.72, 0.84), 0.26, 0.05, Color(0.22, 0.48, 0.62), 0.18, _ice_normal_tex)
		lip.position = Vector3(sgn * (width * 0.52), 0.22, -0.55)
		lip.rotation_degrees = Vector3(0.0, 15.0 * sgn, -28.0 * sgn)
		root.add_child(lip)
	var bridge := _make_box(Vector3(width * 0.92, 0.08, 1.55), Color(0.54, 0.78, 0.90), 0.24, 0.05, Color(0.32, 0.62, 0.76), 0.32, false)
	bridge.position = Vector3(0.0, 0.05, 0.05)
	bridge.name = "Bridge"
	root.add_child(bridge)
	# Danger marking: a glowing red line along each edge, and a red-flagged stake behind each
	for sgn in [-1.0, 1.0]:
		var edge := _make_box(Vector3(0.12, 0.05, 2.3), COL_DANGER.darkened(0.3), 0.8, 0.0, COL_DANGER, 0.7, false)
		edge.position = Vector3(sgn * (width * 0.5 + 0.06), 0.07, 0.1)
		root.add_child(edge)
		var stake := _make_prism(0.03, 0.025, 1.25, 5, Color(0.30, 0.22, 0.14), 0.85)
		stake.position = Vector3(sgn * (width * 0.5 + 0.18), 0.62, -0.75)
		root.add_child(stake)
		var warn_flag := _make_box(Vector3(0.40, 0.24, 0.03), COL_DANGER.darkened(0.3), 0.9, 0.0, COL_DANGER, 0.7, false)
		warn_flag.position = Vector3(sgn * (width * 0.5 + 0.18) + 0.19, 1.12, -0.75)
		root.add_child(warn_flag)
	return root


func _build_steam_vent(wx: float) -> Dictionary:
	# Five-sided volcanic fissure ring + multi-tier billowing translucent steam vapor puffs
	var root := Node3D.new()
	root.position = Vector3(wx, 0.0, -0.15)
	var ring := _make_prism(0.62, 0.46, 0.22, 5, Color(0.09, 0.11, 0.13), 0.86, 0.15, Color.BLACK, 0.0, _stone_normal_tex)
	ring.position = Vector3(0.0, 0.10, 0.0)
	root.add_child(ring)
	var core := _make_prism(0.34, 0.28, 0.08, 5, COL_DANGER.darkened(0.2), 0.4, 0.0, COL_DANGER, 1.6)
	core.position = Vector3(0.0, 0.18, 0.0)
	root.add_child(core)
	# Danger marking: a red patch on the floor as wide as the scalding reach
	var scorch := _make_prism(1.05, 1.05, 0.03, 10, COL_DANGER.darkened(0.35), 0.8, 0.0, COL_DANGER, 0.7)
	scorch.position = Vector3(0.0, 0.03, 0.3)
	scorch.scale.z = 0.62
	root.add_child(scorch)

	var plume := Node3D.new()
	plume.position = Vector3(0.0, 0.2, 0.0)
	var puff_specs := [
		[0.45, 0.26, 0.34, 0.75, 0.44],
		[1.25, 0.36, 0.46, 0.90, 0.34],
		[2.15, 0.46, 0.56, 0.95, 0.25],
		[3.05, 0.54, 0.68, 0.95, 0.16],
	]
	for idx in range(puff_specs.size()):
		var sp: Array = puff_specs[idx]
		var puff := _make_prism(sp[1], sp[2], sp[3], 6, Color(0.58, 0.86, 0.92), 0.92, 0.0, Color(0.28, 0.68, 0.76), 0.55)
		var pmat := (puff.mesh as CylinderMesh).material as StandardMaterial3D
		if pmat:
			pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pmat.albedo_color = Color(0.62, 0.88, 0.94, sp[4])
			pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.position = Vector3(sin(float(idx) * 2.1) * 0.12, sp[0], cos(float(idx) * 1.7) * 0.08)
		puff.rotation_degrees.y = float(idx) * 38.0
		plume.add_child(puff)
	plume.visible = false
	root.add_child(plume)

	var vl := OmniLight3D.new()
	vl.light_color = COL_DANGER
	vl.light_energy = 0.45
	vl.omni_range = 5.5
	vl.position = Vector3(0.0, 1.1, 0.35)
	root.add_child(vl)
	return {"root": root, "plume": plume, "light": vl, "core": core}


func _build_bulkhead(wx: float) -> Dictionary:
	# Cyclopean basalt archway frame + heavy sliding five-sided portcullis slab
	var root := Node3D.new()
	root.position = Vector3(wx, 0.0, 0.0)
	var header := _make_box(Vector3(1.15, 0.65, 3.2), Color(0.07, 0.09, 0.11), 0.88, 0.1)
	header.position = Vector3(0.0, 4.15, -0.25)
	root.add_child(header)
	for sz in [-1.35, 1.15]:
		var jamb := _make_prism(0.30, 0.24, 4.2, 5, Color(0.08, 0.10, 0.12), 0.86, 0.12, Color.BLACK, 0.0, _stone_normal_tex)
		jamb.position = Vector3(0.0, 2.1, sz)
		root.add_child(jamb)

	var slab := _make_box(Vector3(0.68, 3.6, 2.35), Color(0.11, 0.14, 0.17), 0.82, 0.18, Color(0.28, 0.68, 0.76), 0.22)
	slab.position = Vector3(0.0, 5.4, -0.1)
	root.add_child(slab)
	return {"root": root, "slab": slab}


func _build_ice_wall(wx: float) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(wx, 0.0, 0.0)
	if GameState.chapter == 8:
		# Stregoicavar: Charred mountain keep timbers & collapsed Carpathian stone barricade
		var b_specs := [
			[Vector3(0.0, 1.45, 0.0), Vector3(0.32, 2.9, 0.30), Vector3(0.0, 10.0, -9.0), Color(0.16, 0.10, 0.10)],
			[Vector3(-0.34, 1.15, 0.36), Vector3(0.28, 2.3, 0.28), Vector3(6.0, 22.0, 14.0), Color(0.22, 0.15, 0.14)],
			[Vector3(0.32, 1.25, -0.34), Vector3(0.30, 2.5, 0.28), Vector3(-5.0, -18.0, -15.0), Color(0.14, 0.09, 0.10)],
		]
		for sp in b_specs:
			var beam := _make_box(sp[1], sp[3], 0.94)
			beam.position = sp[0]
			beam.rotation_degrees = sp[2]
			root.add_child(beam)
		for r_i in range(4):
			var rub := _make_prism(0.42 - float(r_i) * 0.05, 0.28, 0.65, 6, Color(0.22, 0.17, 0.18), 0.94, 0.04, Color.BLACK, 0.0, _stone_normal_tex)
			rub.position = Vector3(-0.24 + float(r_i) * 0.16, 0.32 + float(r_i % 2) * 0.22, -0.45 + float(r_i) * 0.28)
			root.add_child(rub)
		return root
	elif GameState.chapter == 5:
		# Innsmouth: Splintered salt-rotted wharf piling & driftwood barricade
		for i in range(4):
			var post := _make_prism(0.22, 0.16, 2.4 + float(i % 2) * 0.7, 7, Color(0.16, 0.22, 0.20), 0.92, 0.04, Color.BLACK, 0.0, _stone_normal_tex)
			post.position = Vector3(-0.30 + float(i) * 0.20, 1.25, -0.45 + float(i) * 0.30)
			post.rotation_degrees = Vector3(float((i % 2) * 10 - 5), float(i * 24), float((i % 2) * 20 - 10))
			root.add_child(post)
		return root
	elif GameState.chapter == 6:
		# Dunwich: Fallen dry-laid fieldstone wall & tangled deadwood barricade
		for i in range(5):
			var st := _make_box(Vector3(0.56, 0.52, 0.48), Color(0.28, 0.25, 0.21) if i % 2 == 0 else Color(0.22, 0.19, 0.16), 0.95)
			st.position = Vector3(-0.18 + float(i % 2) * 0.34, 0.28 + float(i) * 0.38, -0.35 + float(i % 3) * 0.32)
			st.rotation_degrees = Vector3(0.0, float(i * 18), float((i % 2) * 12 - 6))
			root.add_child(st)
		return root
	# Antarctic & Hyperborea: Cluster of jagged tilted glacial shards
	var specs := [
		[Vector3(0.0, 1.85, 0.0), 0.52, 0.08, 3.7, Vector3(0.0, 12.0, -5.0)],
		[Vector3(-0.38, 1.35, 0.42), 0.38, 0.06, 2.7, Vector3(7.0, 48.0, 12.0)],
		[Vector3(0.36, 1.48, -0.38), 0.40, 0.05, 3.0, Vector3(-6.0, -34.0, -14.0)],
		[Vector3(-0.22, 1.05, -0.78), 0.34, 0.05, 2.1, Vector3(-9.0, 22.0, 8.0)],
		[Vector3(0.24, 1.15, 0.78), 0.32, 0.04, 2.3, Vector3(8.0, -18.0, -10.0)],
	]
	for sp in specs:
		var shard := _make_prism(sp[1], sp[2], sp[3], 5, Color(0.46, 0.72, 0.84), 0.22, 0.08, Color(0.24, 0.54, 0.68), 0.22, _ice_normal_tex)
		shard.position = sp[0]
		shard.rotation_degrees = sp[4]
		root.add_child(shard)
	return root


func _build_secret_wall(wx: float) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(wx, 0.0, -1.45)
	var slab_l := _make_box(Vector3(0.95, 2.8, 0.52), Color(0.15, 0.14, 0.13), 0.88)
	slab_l.position = Vector3(-0.52, 1.4, 0.0)
	slab_l.rotation_degrees.z = 4.0
	root.add_child(slab_l)
	var slab_r := _make_box(Vector3(0.95, 2.7, 0.52), Color(0.14, 0.13, 0.12), 0.88)
	slab_r.position = Vector3(0.54, 1.35, 0.04)
	slab_r.rotation_degrees.z = -5.0
	root.add_child(slab_r)
	var fissure := _make_box(Vector3(0.16, 2.2, 0.18), Color(0.95, 0.56, 0.18), 0.4, 0.0, Color(0.98, 0.58, 0.20), 2.4, false)
	fissure.position = Vector3(0.0, 1.35, 0.18)
	fissure.rotation_degrees.z = -6.0
	root.add_child(fissure)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.96, 0.62, 0.24)
	gl.light_energy = 0.85
	gl.omni_range = 4.4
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
		if kind in ["flask", "charge", "upper_flare", "upper_charge", "elder_tablet"]:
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
			var relief := node.get_node_or_null("Relief") as Node3D
			var shifted := hid == GameState.shifted_mural_id and GameState.shifted_mural_id != ""
			if relief:
				relief.rotation_degrees.z = 7.5 if shifted else 0.0
			if ml:
				var decoded := GameState.murals_decoded.has(hid)
				ml.light_energy = 2.6 if shifted else (2.2 if decoded else 0.72)
				ml.light_color = Color(0.74, 0.52, 1.0) if shifted else Color(0.64, 0.88, 0.96)
		elif kind == "bulkhead_lever":
			var bh_idx: int = int(h.get("bulkhead_idx", -1))
			if bh_idx >= 0 and bh_idx < GameState.bulkheads.size():
				var bh: Dictionary = GameState.bulkheads[bh_idx]
				var arm := node.get_node_or_null("LeverArm") as Node3D
				var ll := node.get_node_or_null("LeverLight") as OmniLight3D
				var used := bool(bh["closed"]) or bool(bh["broken"])
				if arm:
					arm.rotation_degrees.z = -38.0 if used else 28.0
				if ll:
					ll.light_energy = 0.15 if used else 0.95

	# Sync crevasse cracked ice bridges
	for i in range(_crevasse_nodes.size()):
		if i < GameState.crevasses.size() and is_instance_valid(_crevasse_nodes[i]):
			var br := _crevasse_nodes[i].get_node_or_null("Bridge")
			if br:
				br.visible = not bool(GameState.crevasses[i]["cracked"])

	# Sync ice walls & secret walls visibility
	for i in range(_ice_wall_nodes.size()):
		if is_instance_valid(_ice_wall_nodes[i]):
			_ice_wall_nodes[i].visible = i < GameState.ice_walls.size()
	for i in range(_secret_wall_nodes.size()):
		if is_instance_valid(_secret_wall_nodes[i]):
			var show_sw := i < GameState.secret_walls.size() and bool(GameState.secret_walls[i]["cracked"])
			_secret_wall_nodes[i].visible = show_sw
	for i in range(_fungal_nodes.size()):
		if is_instance_valid(_fungal_nodes[i]):
			_fungal_nodes[i].visible = i < GameState.fungal_patches.size() and not bool(GameState.fungal_patches[i].get("purged", false))

	sync_dual_state_platforms(true)

	# Sync Chapter II Elder Beacons volumetric cyan illumination
	for i in range(_beacon_lights.size()):
		if i < GameState.beacons.size() and is_instance_valid(_beacon_lights[i]):
			var lit: bool = GameState.beacons[i]["lit"]
			_beacon_lights[i].light_energy = 5.6 if lit else 0.55
			if i < _beacon_orbs.size() and is_instance_valid(_beacon_orbs[i]):
				var sm := _beacon_orbs[i].mesh as SphereMesh
				if sm and sm.material is StandardMaterial3D:
					(sm.material as StandardMaterial3D).emission_energy_multiplier = 4.6 if lit else 0.55

	# Sync Chapter III Astral Survey Pylons volumetric violet-cyan illumination
	for i in range(_pylon_lights.size()):
		if i < GameState.survey_pylons.size() and is_instance_valid(_pylon_lights[i]):
			var att: bool = bool(GameState.survey_pylons[i]["attuned"])
			_pylon_lights[i].light_energy = 5.8 if att else 0.85
			_pylon_lights[i].light_color = Color(0.54, 0.88, 1.0) if att else Color(0.76, 0.44, 1.0)
			if i < _pylon_orbs.size() and is_instance_valid(_pylon_orbs[i]):
				var psm := _pylon_orbs[i].mesh as SphereMesh
				if psm and psm.material is StandardMaterial3D:
					var pm := psm.material as StandardMaterial3D
					pm.emission = Color(0.56, 0.92, 1.0) if att else Color(0.76, 0.44, 1.0)
					pm.emission_energy_multiplier = 4.8 if att else 0.85


func sync_dual_state_platforms(force: bool = false, flares_arr: Array = []) -> void:
	var lit_flag := 1 if (GameState.lamp_on and GameState.battery > 0.0) else 0
	var hi_insight := 1 if GameState.get_insight_tier() >= 2 else 0
	var eclipse_open := 1 if (GameState.chapter == 8 and GameState.stregoicavar_eclipse_timer > 0.0) else 0
	var flare_bits := 0
	var p_idx := 0
	for pnode in _platform_nodes:
		if is_instance_valid(pnode) and pnode.has_meta("phase_mode"):
			var px0 := float(pnode.get_meta("x0", pnode.position.x - 1.5))
			var px1 := float(pnode.get_meta("x1", pnode.position.x + 1.5))
			var pdict := {"phase_mode": String(pnode.get_meta("phase_mode")), "x0": px0, "x1": px1}
			if GameState.is_platform_solid_at(pdict, flares_arr):
				flare_bits |= (1 << (p_idx % 20))
			p_idx += 1
	var state_key := (flare_bits << 4) | (eclipse_open * 4 + lit_flag * 2 + hi_insight)
	if not force and state_key == _last_dual_lantern:
		return
	_last_dual_lantern = state_key
	for pnode in _platform_nodes:
		if not is_instance_valid(pnode) or not pnode.has_meta("phase_mode"):
			continue
		var px0 := float(pnode.get_meta("x0", pnode.position.x - 1.5))
		var px1 := float(pnode.get_meta("x1", pnode.position.x + 1.5))
		var solid := GameState.is_platform_solid_at({"phase_mode": String(pnode.get_meta("phase_mode")), "x0": px0, "x1": px1}, flares_arr)
		var mat := pnode.get_meta("dual_mat") as StandardMaterial3D
		if mat:
			var c := mat.albedo_color
			c.a = 0.92 if solid else 0.18
			mat.albedo_color = c
			mat.emission_energy_multiplier = DUAL_SOLID_EMISSION if solid else DUAL_PHASED_EMISSION
		var trim := pnode.get_meta("dual_trim") as Node3D
		if trim:
			trim.visible = solid
		var shimmer := pnode.get_meta("dual_shimmer", null) as ShaderMaterial
		if shimmer:
			shimmer.set_shader_parameter("solid", 1.0 if solid else 0.0)
		var dress := pnode.get_meta("dual_dress", null) as Node3D
		if dress:
			dress.visible = solid


## Moves the expedition mist, shadows and telegraph lane for this frame.
func advance_expedition_air(delta: float, indoor: bool, actors: Actors3D, mythos: MythosCreatures) -> void:
	if expedition_air == null or not is_instance_valid(expedition_air) or GameState.chapter == 0:
		return
	var seen: Array = []
	if actors.shoggoth_root != null and actors.shoggoth_root.visible:
		seen.append(["shoggoth", GameState.shoggoth_x, 0.0, -0.2, 3.4])
	for i in range(actors.penguin_nodes.size()):
		seen.append(["penguin%d" % i, float(actors.penguin_nodes[i]["x"]), 0.0, -0.35, 0.8])
	if not actors.elder_node.is_empty():
		seen.append(["elder", float(actors.elder_node["x"]), float(actors.elder_node.get("y", 0.0)), -0.3, 1.5])
	for i in range(mythos.creatures.size()):
		var c: Dictionary = mythos.creatures[i]
		var w: float = {"migo": 1.5, "polyp": 1.3, "nightgaunt": 2.2, "jenkin": 0.7}[String(c["kind"])]
		seen.append(["mythos%d" % i, float(c["x"]), float(c["y"]), -0.25, w])
	# the chapter creature of Chapters V-VIII throws its shadow too, while it can be seen
	if not mythos.stalker.is_empty() and float(mythos.stalker["vis"]) > 0.5:
		var sk := String(mythos.stalker["kind"])
		var sw: float = {"deep_one": 1.1, "dunwich_horror": 3.0, "voormis": 1.3, "black_stone_entity": 3.2}[sk]
		seen.append(["stalker", float(mythos.stalker["x"]), 0.0, float(MythosCreatures.STALKER_Z[sk]), sw])
	expedition_air.advance(delta, indoor, actors.camera.position.x, seen)


func update_atmosphere(delta: float, cur_zone: Dictionary) -> void:
	_fx_time += delta
	var ztype: String = String(cur_zone.get("type", ""))
	var in_ruins: bool = bool(cur_zone.get("indoor", false))
	var is_sea: bool = ztype == "sea"
	var is_rim: bool = ztype == "rim"
	var is_miskatonic: bool = GameState.chapter in [0, 4]
	var is_cozy_campus: bool = GameState.chapter == 0
	var weird_key: String = WeirdTalesScenery.key_for(cur_zone, GameState.chapter)
	var is_town: bool = TownBuilder.handles(ztype) or weird_key != ""
	var town_mood: Dictionary = {}
	var town_weather: String = ""
	if weird_key != "":
		town_mood = WeirdTalesScenery.mood(weird_key)
		town_weather = WeirdTalesScenery.weather_for(weird_key, in_ruins)
	elif is_town:
		town_mood = TownBuilder.mood(ztype)
		town_weather = TownBuilder.weather_for(GameState.chapter, in_ruins)
	var is_polar_night: bool = (not in_ruins) and (not is_town) and GameState.is_mutator_active("polar_night")
	var gust := GameState.gust_intensity if (not in_ruins) else 0.0
	var mirage := GameState.mirage_flash if is_rim else 0.0

	if _parallax_skyline_root and is_instance_valid(_parallax_skyline_root):
		# Chapter 0's rooms are closed boxes: nothing outdoors is drawn at all
		_parallax_skyline_root.visible = (GameState.chapter == 1 and not in_ruins) or GameState.chapter == 3 or GameState.chapter == 4
		if _parallax_skyline_root.visible:
			_parallax_skyline_root.position.x = GameState.player_x * (0.52 if GameState.chapter == 3 else (0.48 if is_miskatonic else 0.56))

	if _snow_particles:
		# no snow in New England in October: rain on the coast, falling leaves inland, nothing under a roof
		# (nor on a Hungarian mountain at midsummer; the glacier over Commoriom keeps its snow)
		_snow_particles.visible = not is_cozy_campus and (not is_town or town_weather != "")
		_snow_particles.position.x = GameState.player_x
		var pmat := _snow_particles.process_material as ParticleProcessMaterial
		if pmat:
			if is_cozy_campus:
				# Gentle floating golden dust motes in the warm lamplight
				pmat.gravity = Vector3(-0.25, -0.18, 0.0)
				pmat.initial_velocity_min = 0.25
				pmat.initial_velocity_max = 0.65
			elif is_miskatonic or town_weather == "rain":
				pmat.gravity = Vector3(-3.8, -11.5, 0.0)
				pmat.initial_velocity_min = 6.5
				pmat.initial_velocity_max = 10.5
			elif town_weather == "leaves":
				pmat.gravity = Vector3(-0.9 - gust * 3.0, -0.8, 0.0)
				pmat.initial_velocity_min = 0.5
				pmat.initial_velocity_max = 1.4
			else:
				pmat.gravity = Vector3(-2.4 - gust * 11.5, -1.8, 0.0)
				pmat.initial_velocity_min = 4.5 + gust * 7.5
				pmat.initial_velocity_max = 7.5 + gust * 10.5
		var qm := _snow_particles.draw_pass_1 as QuadMesh
		if qm and qm.material is StandardMaterial3D:
			var sm := qm.material as StandardMaterial3D
			if is_cozy_campus:
				sm.albedo_color = Color(0.98, 0.84, 0.54, 0.38)
			elif town_weather == "leaves":
				sm.albedo_color = Color(0.78, 0.40, 0.13, 0.80)
			elif is_miskatonic or town_weather == "rain":
				sm.albedo_color = Color(0.64, 0.72, 0.80, 0.34)
			elif is_rim:
				sm.albedo_color = Color(0.76, 0.56, 1.0, 0.52 + mirage * 0.25)
			elif is_sea:
				sm.albedo_color = Color(0.46, 0.92, 0.95, 0.44)
			else:
				sm.albedo_color = Color(0.84, 0.91, 0.96, 0.68 + gust * 0.24)

	# Slowly rotate faceted Chapter II Elder Beacon & Chapter III Astral Pylon crystals
	for i in range(_beacon_orbs.size()):
		if is_instance_valid(_beacon_orbs[i]):
			_beacon_orbs[i].rotation.y = _fx_time * (1.8 if (i < GameState.beacons.size() and GameState.beacons[i]["lit"]) else 0.45)
	for i in range(_pylon_orbs.size()):
		if is_instance_valid(_pylon_orbs[i]):
			var att := i < GameState.survey_pylons.size() and bool(GameState.survey_pylons[i]["attuned"])
			_pylon_orbs[i].rotation.y = _fx_time * (2.2 if att else 0.65)
			_pylon_orbs[i].position.y = 2.48 + sin(_fx_time * 2.4 + float(i)) * 0.07

	# Sync Geothermal Steam Vents (dormant glow -> telegraph hiss -> roaring billowing vapor plume)
	for i in range(_steam_vent_nodes.size()):
		if i < GameState.steam_vents.size():
			var sv: Dictionary = GameState.steam_vents[i]
			var vn: Dictionary = _steam_vent_nodes[i]
			var plume: Node3D = vn["plume"]
			var vl: OmniLight3D = vn["light"]
			if is_instance_valid(plume) and is_instance_valid(vl):
				if bool(sv["erupting"]):
					plume.visible = true
					var jitter := 1.0 + sin(_fx_time * 24.0 + float(i)) * 0.08
					plume.scale = Vector3(1.0 * jitter, 1.0, 1.0 * jitter)
					plume.position.y = 0.18
					plume.rotation.y = _fx_time * 3.2
					vl.light_color = Color(1.0, 0.55, 0.35)
					vl.light_energy = 4.2 + sin(_fx_time * 24.0) * 0.5
				elif bool(sv["telegraph"]):
					plume.visible = true
					var h := 0.24 + absf(sin(_fx_time * 16.0)) * 0.14
					plume.scale = Vector3(0.7, h, 0.7)
					plume.position.y = 0.18
					plume.rotation.y = _fx_time * 1.6
					vl.light_color = Color(0.95, 0.64, 0.26)
					vl.light_energy = 1.8 + sin(_fx_time * 20.0) * 0.4
				else:
					plume.visible = false
					vl.light_color = COL_DANGER
					vl.light_energy = 0.45

	# Sync sliding Five-Sided Basalt Portcullis Bulkheads
	for i in range(_bulkhead_nodes.size()):
		if i < GameState.bulkheads.size():
			var bh: Dictionary = GameState.bulkheads[i]
			var bn: Dictionary = _bulkhead_nodes[i]
			var slab: MeshInstance3D = bn["slab"]
			if is_instance_valid(slab):
				slab.visible = not bool(bh["broken"])
				var target_y := 1.80 if bool(bh["closed"]) else 5.45
				slab.position.y = lerpf(slab.position.y, target_y, clampf(delta * 12.0, 0.0, 1.0))

	if _world_env and _world_env.environment:
		var env := _world_env.environment
		var target_bg: Color
		var target_amb: float
		var target_amb_col := Color(0.24, 0.34, 0.45)
		var target_fog: float
		if is_cozy_campus and rpg_study_lighting:
			var is_low_q := GameState.is_low_graphics()
			if rpg_room_id == "lounge":
				# Job 2B Faculty Lounge: low ambient so coal fire & October window carve deep magazine-illustration light
				target_bg = Color(0.032, 0.024, 0.020)
				target_amb_col = Color(0.32, 0.28, 0.26)
				target_amb = 0.42 if is_low_q else 0.16
				target_fog = 0.0018
			elif rpg_room_id == "library":
				target_bg = Color(0.040, 0.044, 0.052)
				target_amb_col = Color(0.34, 0.36, 0.42)
				target_amb = 0.72 if is_low_q else 0.50
				target_fog = 0.0018
			else:
				# Detective RPG Study: moody October evening — readable walls & dark furniture, warm desk lamp main key vs cool blue window
				target_bg = Color(0.036, 0.046, 0.062)
				target_amb_col = Color(0.30, 0.32, 0.38)
				target_amb = 0.64 if is_low_q else 0.42
				target_fog = 0.0022
		elif is_cozy_campus:
			# Cozy Dark Academia autumn twilight: warm espresso-mahogany glow, readable golden ambience
			target_bg = Color(0.068, 0.044, 0.028)
			target_amb = 0.36
			target_fog = 0.009
		elif is_miskatonic:
			# Storm blackout campus: moody dark amber & mahogany shadows
			target_bg = Color(0.032, 0.024, 0.020)
			target_amb = 0.20
			target_fog = 0.016
		elif is_rim:
			target_bg = Color(0.026, 0.016, 0.058).lerp(Color(0.20, 0.12, 0.36), mirage * 0.85)
			target_amb = 0.14 + mirage * 0.24
			target_fog = 0.014
		elif is_sea:
			target_bg = Color(0.014, 0.054, 0.072)
			target_amb = 0.15
			target_fog = 0.018
		elif in_ruins:
			target_bg = Color(0.010, 0.015, 0.022)
			target_amb = 0.10
			target_fog = 0.022
		elif is_polar_night:
			target_bg = Color(0.012, 0.020, 0.044).lerp(Color(0.05, 0.08, 0.14), gust * 0.5)
			target_amb = 0.15
			target_fog = 0.017 + gust * 0.032
		else:
			target_bg = Color(0.036, 0.062, 0.098).lerp(Color(0.14, 0.19, 0.25), gust * 0.65)
			target_amb = 0.22
			target_fog = 0.0065 + gust * 0.026
		if is_town:
			target_bg = town_mood["bg"]
			target_amb = town_mood["ambient"]
			target_fog = town_mood["fog"]
		var t := clampf(delta * (8.0 if mirage > 0.1 else 3.0), 0.0, 1.0)
		env.background_color = env.background_color.lerp(target_bg, t)
		env.ambient_light_color = env.ambient_light_color.lerp(target_amb_col, t)
		env.fog_light_color = env.fog_light_color.lerp(target_bg.lightened(0.08 + gust * 0.14 + mirage * 0.18), t)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, target_amb, t)
		env.fog_density = lerpf(env.fog_density, target_fog, t)
		if env.volumetric_fog_enabled:
			var is_camp_outdoors := (not is_cozy_campus and not is_miskatonic and not is_rim and not is_sea and not in_ruins and not is_polar_night and not is_town)
			var target_vfog := (0.0042 if rpg_room_id == "lounge" else 0.0060) if (is_cozy_campus and rpg_study_lighting) else (0.004 if is_cozy_campus else ((0.005 + gust * 0.014) if is_camp_outdoors else clampf(target_fog * 1.15, 0.010, 0.055)))
			env.volumetric_fog_density = lerpf(env.volumetric_fog_density, target_vfog, t)
			env.volumetric_fog_albedo = env.volumetric_fog_albedo.lerp(Color(0.58, 0.64, 0.74) if (is_cozy_campus and rpg_study_lighting) else target_bg.lightened(0.32 if is_camp_outdoors else 0.55), t)
			env.volumetric_fog_emission = env.volumetric_fog_emission.lerp(Color(0.005, 0.006, 0.009) if (is_cozy_campus and rpg_study_lighting) else target_bg * (0.12 if is_camp_outdoors else 0.25), t)

	if _sun_light:
		var rpg_sun := (0.26 if GameState.is_low_graphics() else 0.14) if rpg_room_id == "lounge" else (0.28 if GameState.is_low_graphics() else 0.18)
		var target_sun := rpg_sun if (is_cozy_campus and rpg_study_lighting) else (0.46 if is_cozy_campus else (0.14 if is_miskatonic else (0.14 if is_sea else (0.06 if in_ruins else (0.14 if is_polar_night else 0.62 - gust * 0.20)))))
		var target_sun_col := Color(0.88, 0.82, 0.74) if (is_cozy_campus and rpg_study_lighting) else (Color(1.0, 0.80, 0.50) if is_cozy_campus else (Color(0.88, 0.68, 0.44) if is_miskatonic else (Color(0.82, 0.64, 1.0) if is_rim else (Color(0.52, 0.68, 0.96) if is_polar_night else Color(0.76, 0.84, 0.96)))))
		if is_rim:
			target_sun = 0.20 + mirage * 1.65
		if is_town:
			target_sun = town_mood["sun"]
			target_sun_col = town_mood["sun_color"]
		_sun_light.light_color = _sun_light.light_color.lerp(target_sun_col, clampf(delta * 6.0, 0.0, 1.0))
		_sun_light.light_energy = lerpf(_sun_light.light_energy, target_sun, clampf(delta * (10.0 if mirage > 0.1 else 3.0), 0.0, 1.0))

	if _rim_light:
		var target_rim := ((0.28 if GameState.is_low_graphics() else 0.16) if rpg_room_id == "lounge" else (0.40 if GameState.is_low_graphics() else 0.30)) if (is_cozy_campus and rpg_study_lighting) else (0.62 if is_cozy_campus else (0.38 if is_miskatonic else ((0.52 + mirage * 1.45) if is_rim else (0.46 if is_sea else (0.30 if in_ruins else 0.46)))))
		var target_rim_col := Color(0.60, 0.70, 0.85) if (is_cozy_campus and rpg_study_lighting) else (Color(0.98, 0.74, 0.40) if is_cozy_campus else (Color(0.86, 0.64, 0.38) if is_miskatonic else (Color(0.74, 0.46, 1.0) if is_rim else Color(0.46, 0.72, 0.94))))
		if is_town:
			target_rim = town_mood["rim"]
			target_rim_col = town_mood["rim_color"]
		_rim_light.light_color = _rim_light.light_color.lerp(target_rim_col, clampf(delta * 6.0, 0.0, 1.0))
		_rim_light.light_energy = lerpf(_rim_light.light_energy, target_rim, clampf(delta * (10.0 if mirage > 0.1 else 3.0), 0.0, 1.0))

	if _gate_light and is_instance_valid(_gate_light):
		if GameState.escape_mode == "open":
			var prog := 1.0 if GameState.gate_opened else clampf(1.0 - GameState.gate_open_timer / 11.0, 0.0, 1.0)
			_gate_light.light_color = Color(0.92, 0.22, 0.16).lerp(Color(0.42, 0.96, 0.98), prog)
			_gate_light.light_energy = 2.0 + prog * 4.4
		else:
			_gate_light.light_energy = 1.6 + sin(Time.get_ticks_msec() * 0.004) * 0.4


var rpg_room_id: String = "study"


func set_rpg_study_lighting(enabled: bool) -> void:
	set_rpg_room_lighting(enabled, "study")


func set_rpg_room_lighting(enabled: bool, room_id: String = "study") -> void:
	rpg_study_lighting = enabled
	rpg_room_id = room_id if room_id != "" else "study"
	if enabled and _world_env and _world_env.environment:
		var is_low_q := GameState.is_low_graphics()
		var env := _world_env.environment
		if rpg_room_id == "lounge":
			env.background_color = Color(0.032, 0.024, 0.020)
			env.ambient_light_color = Color(0.32, 0.28, 0.26)
			env.ambient_light_energy = 0.42 if is_low_q else 0.16
			env.fog_density = 0.0018
			env.tonemap_mode = Environment.TONE_MAPPER_AGX
			env.tonemap_exposure = 1.44 if is_low_q else 1.50
			env.adjustment_enabled = true
			env.adjustment_contrast = 1.18
			env.adjustment_saturation = 1.20
			if _sun_light:
				_sun_light.light_color = Color(0.76, 0.84, 0.96)
				_sun_light.light_energy = 0.26 if is_low_q else 0.14
			if _rim_light:
				_rim_light.light_color = Color(0.95, 0.72, 0.48)
				_rim_light.light_energy = 0.28 if is_low_q else 0.16
		elif rpg_room_id == "library":
			env.background_color = Color(0.040, 0.044, 0.052)
			env.ambient_light_color = Color(0.34, 0.36, 0.42)
			env.ambient_light_energy = 0.72 if is_low_q else 0.50
			env.fog_density = 0.0018
			env.tonemap_mode = Environment.TONE_MAPPER_ACES
			env.tonemap_exposure = 1.28
			env.adjustment_enabled = false
			if _sun_light:
				_sun_light.light_color = Color(0.96, 0.86, 0.66)
				_sun_light.light_energy = 0.38 if is_low_q else 0.26
			if _rim_light:
				_rim_light.light_color = Color(0.64, 0.74, 0.92)
				_rim_light.light_energy = 0.42 if is_low_q else 0.32
		else:
			env.background_color = Color(0.036, 0.046, 0.062)
			env.ambient_light_color = Color(0.30, 0.32, 0.38)
			env.ambient_light_energy = 0.64 if is_low_q else 0.42
			env.fog_density = 0.0022
			env.tonemap_mode = Environment.TONE_MAPPER_ACES
			env.tonemap_exposure = 1.24
			env.adjustment_enabled = false
			if _sun_light:
				_sun_light.light_color = Color(0.88, 0.82, 0.74)
				_sun_light.light_energy = 0.28 if is_low_q else 0.18
			if _rim_light:
				_rim_light.light_color = Color(0.60, 0.70, 0.85)
				_rim_light.light_energy = 0.40 if is_low_q else 0.30
	elif _world_env and _world_env.environment:
		var env := _world_env.environment
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.12
		env.adjustment_enabled = false
		env.ssr_enabled = false
	apply_graphics_quality()


## Applies the High or Low graphics quality setting live across WorldEnvironment,
## viewport AA, and RPG room atmospheric nodes. Low drops GI/SSAO/SSR/volumetric fog/extra
## shadows/DoF while compensating direct room bounce so High and Low stay equally readable.
func apply_graphics_quality() -> void:
	var is_low := GameState.is_low_graphics()
	var is_fp := RenderingServer.get_current_rendering_method() == "forward_plus"
	var is_lounge_2b := rpg_study_lighting and rpg_room_id == "lounge"
	if _world_env and _world_env.environment:
		var env := _world_env.environment
		if rpg_study_lighting:
			if is_lounge_2b:
				env.tonemap_mode = Environment.TONE_MAPPER_AGX
				env.ambient_light_energy = 0.42 if is_low else 0.16
				env.tonemap_exposure = 1.44 if is_low else 1.50
				env.adjustment_enabled = true
				env.adjustment_contrast = 1.16 if is_low else 1.18
				env.adjustment_saturation = 1.18 if is_low else 1.20
				if _sun_light:
					_sun_light.light_energy = 0.26 if is_low else 0.14
				if _rim_light:
					_rim_light.light_energy = 0.28 if is_low else 0.16
			elif rpg_room_id == "library":
				env.tonemap_mode = Environment.TONE_MAPPER_ACES
				env.adjustment_enabled = false
				env.ambient_light_energy = 0.72 if is_low else 0.50
				env.tonemap_exposure = 1.32 if is_low else 1.28
				if _sun_light:
					_sun_light.light_energy = 0.38 if is_low else 0.26
				if _rim_light:
					_rim_light.light_energy = 0.42 if is_low else 0.32
			else:
				env.tonemap_mode = Environment.TONE_MAPPER_ACES
				env.adjustment_enabled = false
				env.ambient_light_energy = 0.64 if is_low else 0.42
				env.tonemap_exposure = 1.28 if is_low else 1.24
				if _sun_light:
					_sun_light.light_energy = 0.28 if is_low else 0.18
				if _rim_light:
					_rim_light.light_energy = 0.40 if is_low else 0.30
		if is_fp:
			env.ssao_enabled = not is_low
			env.ssil_enabled = not is_low
			env.ssr_enabled = false
			if not is_low and is_lounge_2b:
				env.ssao_radius = 0.90
				env.ssao_intensity = 1.35
				env.ssao_power = 1.7
				env.ssao_light_affect = 0.10
				env.ssil_radius = 6.2
				env.ssil_intensity = 1.85
			elif not is_low and rpg_study_lighting:
				env.ssao_radius = 0.80
				env.ssao_intensity = 1.05
				env.ssao_power = 1.8
				env.ssao_light_affect = 0.12
				env.ssil_radius = 5.4
				env.ssil_intensity = 1.30
			elif not is_low:
				env.ssao_radius = 1.15
				env.ssao_intensity = 1.25
				env.ssao_power = 1.8
				env.ssao_light_affect = 0.12
				env.ssil_radius = 4.2
				env.ssil_intensity = 0.80
			env.volumetric_fog_enabled = not is_low
		env.glow_enabled = not is_low
		if not is_low:
			env.glow_intensity = 0.20 if is_lounge_2b else (0.16 if rpg_study_lighting else 0.32)
			env.glow_bloom = 0.035 if is_lounge_2b else (0.025 if rpg_study_lighting else 0.06)
	var vp := get_viewport()
	if vp != null and is_fp:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if is_low else Viewport.SCREEN_SPACE_AA_SMAA
	if _zone_root != null and is_instance_valid(_zone_root):
		for n in _zone_root.find_children("*", "Node3D", true, false):
			if n.has_meta("rpg_high_only"):
				(n as Node3D).visible = not is_low
			if n is Light3D and n.has_meta("rpg_high_shadow"):
				(n as Light3D).shadow_enabled = not is_low
			if n is Light3D and n.has_meta("rpg_low_energy"):
				(n as Light3D).light_energy = float(n.get_meta("rpg_low_energy")) if is_low else float(n.get_meta("rpg_high_energy"))


