extends RefCounted
class_name CampusMaterials
## One shared, textured material per named surface of the campus furniture.
##
## The prop_campus_*.glb models carry only flat named materials (see
## blender/campus_palette.py); when a model is placed in a room each surface is
## swapped for the richer material of the same name from here. Sharing them also
## lets the room's ambience flicker every ember and lamp by changing one material.

static var _cache: Dictionary = {}

const WOODS: Dictionary = {
	"Mahogany": [Color(0.255, 0.125, 0.082), 0.36],
	"Walnut": [Color(0.185, 0.115, 0.072), 0.40],
	"Oak": [Color(0.40, 0.275, 0.16), 0.48],
	"Ebony": [Color(0.07, 0.058, 0.052), 0.28],
	"CrateWood": [Color(0.36, 0.275, 0.18), 0.84],
	"Bark": [Color(0.17, 0.105, 0.065), 0.94],
}

const LEATHERS: Dictionary = {
	"LeatherOxblood": [Color(0.255, 0.070, 0.062), 0.40],
	"LeatherGreen": [Color(0.085, 0.18, 0.115), 0.44],
	"LeatherBrown": [Color(0.29, 0.165, 0.09), 0.42],
}

const CLOTHS: Dictionary = {
	"Velvet": Color(0.215, 0.055, 0.062),
	"VelvetGreen": Color(0.075, 0.18, 0.12),
	"Baize": Color(0.065, 0.25, 0.14),
	"RadioCloth": Color(0.44, 0.35, 0.21),
	"Rope": Color(0.58, 0.48, 0.31),
	"Canvas": Color(0.20, 0.15, 0.11),
}

# colour, roughness, metallic
const METALS: Dictionary = {
	"Brass": [Color(0.84, 0.65, 0.31), 0.26, 0.78],
	"Gilt": [Color(0.64, 0.48, 0.21), 0.34, 0.72],
	"Silver": [Color(0.82, 0.83, 0.85), 0.20, 0.82],
	"Iron": [Color(0.11, 0.11, 0.12), 0.44, 0.65],
}

## Metals old enough to have tarnished.
const PATINATED: Array[String] = ["Brass", "Gilt"]

# colour, roughness
const PLAIN: Dictionary = {
	"Soot": [Color(0.030, 0.027, 0.025), 0.97],
	"China": [Color(0.90, 0.88, 0.82), 0.26],
	"Paper": [Color(0.72, 0.67, 0.54), 0.92],
	"Ivory": [Color(0.86, 0.82, 0.70), 0.44],
	"Wax": [Color(0.90, 0.86, 0.74), 0.62],
	"Shellac": [Color(0.035, 0.035, 0.04), 0.22],
	"Bakelite": [Color(0.075, 0.065, 0.06), 0.30],
	"Soapstone": [Color(0.36, 0.43, 0.39), 0.58],
	"ClockFace": [Color(0.90, 0.86, 0.74), 0.58],
	"BookRed": [Color(0.27, 0.075, 0.068), 0.74],
	"BookGreen": [Color(0.075, 0.165, 0.11), 0.76],
	"BookNavy": [Color(0.075, 0.105, 0.19), 0.76],
	"BookOchre": [Color(0.36, 0.255, 0.115), 0.72],
	"BookCalf": [Color(0.235, 0.15, 0.09), 0.78],
	"BookBlack": [Color(0.075, 0.07, 0.075), 0.62],
}

# colour, emission colour, emission energy
const GLOWS: Dictionary = {
	"LampGlass": [Color(1.0, 0.88, 0.62), Color(1.0, 0.80, 0.46), 2.0],
	"BankerGlass": [Color(0.10, 0.42, 0.24), Color(0.15, 0.60, 0.31), 1.25],
	"DialGlow": [Color(0.98, 0.74, 0.34), Color(1.0, 0.68, 0.26), 1.7],
	"TubeGlow": [Color(1.0, 0.56, 0.20), Color(1.0, 0.50, 0.16), 1.3],
	"Ember": [Color(0.90, 0.30, 0.06), Color(1.0, 0.36, 0.08), 1.9],
	"CandleFlame": [Color(1.0, 0.80, 0.40), Color(1.0, 0.72, 0.30), 2.3],
	"CrateSeam": [Color(0.46, 0.34, 0.88), Color(0.56, 0.42, 0.96), 1.5],
	"LeadedGlass": [Color(0.16, 0.20, 0.27), Color(0.20, 0.26, 0.36), 0.5],
}


static func has(name: String) -> bool:
	return WOODS.has(name) or LEATHERS.has(name) or CLOTHS.has(name) or METALS.has(name) or PLAIN.has(name) \
		or GLOWS.has(name) or name in ["Stone", "StoneDark", "Brick", "Glass", "GlobeMap"]


## The shared material for a named campus surface, or null if the name is not one of ours.
static func get_named(name: String) -> StandardMaterial3D:
	if _cache.has(name):
		return _cache[name]
	if not has(name):
		return null
	var m := StandardMaterial3D.new()
	m.resource_name = name
	if WOODS.has(name):
		m.albedo_color = WOODS[name][0]
		m.albedo_texture = CampusTextures.grain()
		m.roughness = WOODS[name][1]
		m.metallic_specular = 0.50
		m.normal_enabled = true
		m.normal_texture = StudyTextures.get_wood_normal()
		m.normal_scale = 0.38
		m.uv1_scale = Vector3(0.55, 2.6, 1.0)
		# the polish breaks along the grain
		m.roughness = minf(1.0, float(WOODS[name][1]) / 0.84)
		m.roughness_texture = CampusTextures.grain_rough()
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	elif LEATHERS.has(name):
		m.albedo_color = LEATHERS[name][0]
		m.roughness = LEATHERS[name][1]
		m.metallic_specular = 0.48
		m.normal_enabled = true
		m.normal_texture = CampusTextures.fine_normal()
		m.normal_scale = 0.30
		m.uv1_scale = Vector3(2.4, 2.4, 1.0)
	elif CLOTHS.has(name):
		m.albedo_color = CLOTHS[name]
		m.roughness = 0.96
		m.metallic_specular = 0.06
		m.normal_enabled = true
		m.normal_texture = CampusTextures.fine_normal()
		m.normal_scale = 0.22
		m.uv1_scale = Vector3(4.0, 4.0, 1.0)
	elif METALS.has(name):
		m.albedo_color = METALS[name][0]
		m.roughness = METALS[name][1]
		m.metallic = METALS[name][2]
		m.metallic_specular = 0.55
		if name in PATINATED:
			# aged, not factory-new: soft tarnish blooms that are also duller than the clean metal
			m.albedo_texture = CampusTextures.patina()
			m.roughness = minf(1.0, float(METALS[name][1]) / 0.66)
			m.roughness_texture = CampusTextures.patina_rough()
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(1.6, 1.6, 1.6)
	elif PLAIN.has(name):
		m.albedo_color = PLAIN[name][0]
		m.roughness = PLAIN[name][1]
		m.metallic_specular = 0.10 if float(PLAIN[name][1]) > 0.6 else 0.40
		if name.begins_with("Book"):
			# handled bindings: rubbed joints, greased boards and a leather grain, laid on in world
			# space so no two spines on a shelf wear alike
			m.albedo_color = (PLAIN[name][0] as Color).lightened(0.06)
			m.albedo_texture = CampusTextures.leather_wear()
			m.normal_enabled = true
			m.normal_texture = CampusTextures.fine_normal()
			m.normal_scale = 0.26
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(2.2, 2.2, 2.2)
			m.metallic_specular = 0.26
	elif GLOWS.has(name):
		m.albedo_color = GLOWS[name][0]
		m.roughness = 0.3
		m.emission_enabled = true
		m.emission = GLOWS[name][1]
		m.emission_energy_multiplier = GLOWS[name][2]
	elif name == "Stone" or name == "StoneDark":
		m.albedo_color = Color(0.40, 0.38, 0.345) if name == "Stone" else Color(0.29, 0.275, 0.255)
		m.albedo_texture = CampusTextures.stone_mottle()
		m.roughness = 0.90
		m.metallic_specular = 0.10
		m.normal_enabled = true
		m.normal_texture = CampusTextures.stone_normal()
		m.normal_scale = 0.55
		m.uv1_scale = Vector3(0.8, 0.8, 1.0)
	elif name == "Brick":
		m.albedo_texture = StudyTextures.get_brick_albedo()
		m.albedo_color = Color(0.62, 0.56, 0.52)
		m.roughness = 0.92
		m.metallic_specular = 0.08
		m.normal_enabled = true
		m.normal_texture = CampusTextures.stone_normal()
		m.normal_scale = 0.45
		m.uv1_scale = Vector3(0.9, 0.9, 1.0)
	elif name == "Glass":
		m.albedo_color = Color(0.78, 0.86, 0.88, 0.13)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.06
		m.metallic_specular = 0.6
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif name == "GlobeMap":
		m.albedo_texture = CampusTextures.globe_map()
		m.roughness = 0.46
		m.metallic_specular = 0.3
	_cache[name] = m
	return m


## Swap every named surface under `node` for its shared campus material. Returns how many were swapped.
static func apply_to(node: Node) -> int:
	var swapped := 0
	for mi_node in node.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_node as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var src := mi.mesh.surface_get_material(si)
			if src == null:
				continue
			var shared := get_named(String(src.resource_name))
			if shared != null:
				mi.set_surface_override_material(si, shared)
				swapped += 1
	return swapped


## World-space triplanar wood for room carpentry built in Godot (wainscot, beams, trim).
static func carpentry(name: String) -> StandardMaterial3D:
	var key := "carpentry_" + name
	if _cache.has(key):
		return _cache[key]
	var m := get_named(name).duplicate() as StandardMaterial3D
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.9, 0.35, 0.9)
	_cache[key] = m
	return m


## World-space triplanar stone for walls and piers built in Godot.
static func masonry(name: String) -> StandardMaterial3D:
	var key := "masonry_" + name
	if _cache.has(key):
		return _cache[key]
	var m := get_named(name).duplicate() as StandardMaterial3D
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_cache[key] = m
	return m


## A knotted wool rug: its picture mapped 1:1, with a weave of the same size laid over it as relief.
static func rug(key: String, tex: Texture2D) -> StandardMaterial3D:
	var ck := "picture_" + key
	if _cache.has(ck):
		return _cache[ck]
	var m := picture(key, tex, 0.97)
	m.normal_enabled = true
	m.normal_texture = CampusTextures.weave_normal(tex.get_width(), tex.get_height())
	m.normal_scale = 0.55
	return m


## A tiling picture material (floors, wallpaper): the texture repeats `tiles` times across the mesh's own UVs.
static func tiled(key: String, tex: Texture2D, tiles: Vector2, rough: float = 0.85, normal: Texture2D = null, normal_scale: float = 0.3) -> StandardMaterial3D:
	var ck := "tiled_%s_%s" % [key, str(tiles)]
	if _cache.has(ck):
		return _cache[ck]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = rough
	m.metallic_specular = 0.12 if rough > 0.7 else 0.3
	m.uv1_scale = Vector3(tiles.x, tiles.y, 1.0)
	if normal != null:
		m.normal_enabled = true
		m.normal_texture = normal
		m.normal_scale = normal_scale
	_cache[ck] = m
	return m


## A picture shown once, edge to edge (rugs, portraits, maps, signage).
static func picture(key: String, tex: Texture2D, rough: float = 0.9, emission: float = 0.0, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var ck := "picture_" + key
	if _cache.has(ck):
		return _cache[ck]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = rough
	m.metallic_specular = 0.06
	if emission > 0.0:
		m.emission_enabled = true
		m.emission_texture = tex
		m.emission_energy_multiplier = emission
	_cache[ck] = m
	return m


## Unlit alpha-blended sheet (contact shadows, rain on glass, lamp halos).
static func overlay(key: String, tex: Texture2D, tint: Color, additive: bool = false) -> StandardMaterial3D:
	var ck := "overlay_" + key
	if _cache.has(ck):
		return _cache[ck]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_cache[ck] = m
	return m
