extends RefCounted
class_name MythosWorldExt


static func make_box(size: Vector3, color: Color, roughness: float = 0.82, metallic: float = 0.0, emission: Color = Color.BLACK, em_energy: float = 0.0, normal_tex: Texture2D = null, alpha_blend: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if alpha_blend or color.a < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 1.15
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(0.8, 0.8, 0.8)
	if em_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = em_energy
	bm.material = mat
	mi.mesh = bm
	return mi


static func make_prism(bottom_r: float, top_r: float, height: float, sides: int, color: Color, roughness: float = 0.78, metallic: float = 0.0, emission: Color = Color.BLACK, em_energy: float = 0.0, normal_tex: Texture2D = null, alpha_blend: bool = false) -> MeshInstance3D:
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
	if alpha_blend or color.a < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 1.25
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(0.8, 0.8, 0.8)
	if em_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = em_energy
	cm.material = mat
	mi.mesh = cm
	return mi


static func make_octahedron(radius: float, height: float, sides: int, color: Color, roughness: float = 0.25, metallic: float = 0.2, emission: Color = Color.BLACK, em_energy: float = 0.0, alpha_blend: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = height
	sm.radial_segments = maxi(4, sides)
	sm.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if alpha_blend or color.a < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if em_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = em_energy
	sm.material = mat
	mi.mesh = sm
	return mi


# ── ENVIRONMENTAL STRUCTURES (PHASE 2 ANTARCTIC & PHASE 3 MISKATONIC) ─────────
static func build_aerolite(a: Dictionary, stone_tex: Texture2D, ice_tex: Texture2D) -> Dictionary:
	var root := Node3D.new()
	root.name = String(a.get("id", "AeroliteCrater"))
	root.position = Vector3(float(a["x"]), 0.0, -0.75)

	# Scorched vitrified glacial crater lip
	for i in range(7):
		var ang := float(i) * TAU / 7.0
		var rim := make_prism(0.56, 0.22, 0.85, 5, Color(0.14, 0.12, 0.18), 0.72, 0.18, Color(0.46, 0.14, 0.48), 0.35, ice_tex)
		rim.position = Vector3(cos(ang) * 1.65, 0.32, sin(ang) * 0.95)
		rim.rotation_degrees = Vector3(sin(ang) * 18.0, float(i) * 34.0, -cos(ang) * 24.0)
		root.add_child(rim)

	# Shrinking soft pitted meteoric core
	var core := make_octahedron(0.62, 1.28, 5, Color(0.24, 0.08, 0.28), 0.32, 0.45, Color(0.92, 0.22, 0.82), 3.2)
	core.position = Vector3(0.0, 0.78, 0.0)
	root.add_child(core)

	# Orbiting Colour Out of Space non-noir shards
	var orbit := Node3D.new()
	orbit.position = Vector3(0.0, 1.15, 0.0)
	root.add_child(orbit)
	for k in range(5):
		var ka := float(k) * TAU / 5.0
		var col_em := Color(0.95, 0.22, 0.86) if (k % 2 == 0) else Color(0.56, 0.96, 0.28)
		var shard := make_octahedron(0.15, 0.38, 4, col_em, 0.15, 0.1, col_em, 4.0)
		shard.position = Vector3(cos(ka) * 1.05, sin(ka * 2.0) * 0.22, sin(ka) * 0.65)
		orbit.add_child(shard)

	var light := OmniLight3D.new()
	light.light_color = Color(0.92, 0.28, 0.86)
	light.light_energy = 2.85
	light.omni_range = 8.5
	light.position = Vector3(0.0, 1.35, 0.35)
	root.add_child(light)
	return {"root": root, "orbit": orbit, "core": core, "light": light}


static func build_trapezohedron_pedestal(tr: Dictionary, stone_tex: Texture2D) -> Dictionary:
	var root := Node3D.new()
	root.name = String(tr.get("id", "TrapezohedronPedestal"))
	root.position = Vector3(float(tr["x"]), 0.0, -0.58)

	var col_base := make_prism(0.52, 0.38, 1.04, 5, Color(0.07, 0.08, 0.10), 0.84, 0.28, Color.BLACK, 0.0, stone_tex)
	col_base.position = Vector3(0.0, 0.52, 0.0)
	root.add_child(col_base)

	var iron_box := make_prism(0.36, 0.32, 0.30, 5, Color(0.14, 0.11, 0.10), 0.48, 0.82)
	iron_box.position = Vector3(0.0, 1.15, 0.0)
	iron_box.rotation_degrees.y = 17.0
	root.add_child(iron_box)

	var crystal := make_octahedron(0.24, 0.46, 5, Color(0.08, 0.02, 0.06), 0.12, 0.35, Color(0.86, 0.16, 0.32), 2.4)
	crystal.position = Vector3(0.0, 1.54, 0.0)
	root.add_child(crystal)

	var light := OmniLight3D.new()
	light.light_color = Color(0.88, 0.20, 0.34)
	light.light_energy = 1.65
	light.omni_range = 6.8
	light.position = Vector3(0.0, 1.75, 0.35)
	root.add_child(light)
	return {"root": root, "crystal": crystal, "light": light}


static func build_eryx_wall(ew: Dictionary, ice_tex: Texture2D) -> Dictionary:
	var root := Node3D.new()
	root.name = String(ew.get("id", "EryxMirageWall"))
	root.position = Vector3(float(ew["x"]), 0.0, 0.0)

	var mats: Array[StandardMaterial3D] = []
	var panes := [
		[Vector3(0.0, 1.35, 0.0), Vector3(0.36, 2.70, 1.68), 0.0],
		[Vector3(-0.16, 1.15, 0.45), Vector3(0.24, 2.30, 0.82), 11.0],
		[Vector3(0.16, 1.20, -0.45), Vector3(0.24, 2.40, 0.82), -12.0],
	]
	for sp in panes:
		var pane := make_box(sp[1], Color(0.62, 0.90, 0.98, 0.07), 0.08, 0.15, Color(0.46, 0.84, 0.98), 0.25, ice_tex, true)
		pane.position = sp[0]
		pane.rotation_degrees.y = float(sp[2])
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pm := (pane.mesh as BoxMesh).material as StandardMaterial3D
		if pm:
			mats.append(pm)
		root.add_child(pane)
	return {"root": root, "mats": mats}


static func build_fungal_patch(fp: Dictionary, stone_tex: Texture2D) -> Dictionary:
	var root := Node3D.new()
	root.name = String(fp.get("id", "ShunnedFungalPatch"))
	root.position = Vector3(float(fp["x"]), 0.0, 0.05)
	var w: float = float(fp.get("w", 2.6))

	# Anthropomorphic sub-floor phosphorescent mold outline (*The Shunned House*)
	var mat_col := Color(0.62, 0.94, 0.36, 0.78)
	var em_col := Color(0.54, 0.96, 0.44)
	var main_mat := make_prism(w * 0.46, w * 0.38, 0.035, 7, mat_col, 0.65, 0.0, em_col, 2.1, stone_tex, true)
	main_mat.scale = Vector3(1.0, 1.0, 0.52)
	main_mat.position = Vector3(0.0, 0.02, 0.0)
	root.add_child(main_mat)

	for i in range(6):
		var fx := lerpf(-w * 0.40, w * 0.40, float(i) / 5.0)
		var fz := sin(float(i) * 2.3) * 0.34
		var cap := make_prism(0.16, 0.24, 0.09, 5, Color(0.48, 0.92, 0.54, 0.85), 0.55, 0.0, em_col, 2.4, null, true)
		cap.position = Vector3(fx, 0.06, fz)
		root.add_child(cap)

	var light := OmniLight3D.new()
	light.light_color = Color(0.56, 0.96, 0.46)
	light.light_energy = 1.45
	light.omni_range = 4.6
	light.position = Vector3(0.0, 0.55, 0.25)
	root.add_child(light)
	return {"root": root, "light": light}


static func build_witch_portal(wp: Dictionary, stone_tex: Texture2D) -> Dictionary:
	var root := Node3D.new()
	root.name = String(wp.get("id", "WitchAngleFold"))
	root.position = Vector3(float(wp["x"]), 0.0, -0.45)

	var y_low: float = float(wp.get("y_low", 0.0))
	var y_high: float = float(wp.get("y_high", 2.34))
	var lights: Array[OmniLight3D] = []
	var vio := Color(0.70, 0.34, 0.98)

	for py in [y_low, y_high]:
		var node_frame := Node3D.new()
		node_frame.position = Vector3(0.0, py, 0.0)
		# Acute 37-degree / 143-degree non-Euclidean corner ribs
		var rib_l := make_box(Vector3(0.14, 1.55, 0.24), Color(0.11, 0.08, 0.16), 0.72, 0.25, vio, 0.65, stone_tex)
		rib_l.position = Vector3(-0.34, 0.78, 0.0)
		rib_l.rotation_degrees.z = -17.0
		node_frame.add_child(rib_l)

		var rib_r := make_box(Vector3(0.14, 1.55, 0.24), Color(0.11, 0.08, 0.16), 0.72, 0.25, vio, 0.65, stone_tex)
		rib_r.position = Vector3(0.34, 0.78, 0.0)
		rib_r.rotation_degrees.z = 17.0
		node_frame.add_child(rib_r)

		var seam := make_octahedron(0.24, 1.18, 4, Color(0.58, 0.26, 0.92, 0.58), 0.18, 0.2, vio, 3.0, true)
		seam.position = Vector3(0.0, 0.82, 0.06)
		node_frame.add_child(seam)

		var pl := OmniLight3D.new()
		pl.light_color = vio
		pl.light_energy = 1.35
		pl.omni_range = 4.4
		pl.position = Vector3(0.0, 0.95, 0.38)
		node_frame.add_child(pl)
		lights.append(pl)
		root.add_child(node_frame)

	return {"root": root, "lights": lights}


static func build_u29_trench_bay(z: Dictionary, stone_tex: Texture2D) -> Node3D:
	var root := Node3D.new()
	var idx: int = int(z.get("index", 0))
	var cx: float = float(z["x0"]) + GameState.ZONE_LEN * 0.5
	root.position = Vector3(cx, 0.0, -2.1)

	if idx == 0:
		# Upheaved Black-Mire Dagon Monolith (*Dagon*)
		var mono := make_prism(1.35, 0.86, 6.2, 5, Color(0.05, 0.08, 0.09), 0.76, 0.18, Color(0.20, 0.68, 0.62), 0.22, stone_tex)
		mono.position = Vector3(0.6, 3.0, -0.8)
		mono.rotation_degrees = Vector3(4.0, 22.0, -7.0)
		root.add_child(mono)
	elif idx == 1:
		# Crippled 1917 Imperial German Submarine U-29 hull & conning tower (*The Temple*)
		var hull := make_prism(1.45, 1.35, 12.8, 8, Color(0.12, 0.14, 0.15), 0.62, 0.78, Color.BLACK, 0.0, stone_tex)
		hull.rotation_degrees = Vector3(4.0, 0.0, 86.0)
		hull.position = Vector3(-0.4, 1.18, -1.35)
		root.add_child(hull)

		var tower := make_box(Vector3(2.55, 1.85, 1.45), Color(0.14, 0.16, 0.17), 0.58, 0.82, Color.BLACK, 0.0, stone_tex)
		tower.position = Vector3(-1.2, 2.55, -1.25)
		tower.rotation_degrees.z = -4.0
		root.add_child(tower)

		var periscope := make_prism(0.07, 0.06, 2.25, 6, Color(0.24, 0.26, 0.28), 0.35, 0.90)
		periscope.position = Vector3(-1.0, 4.15, -1.25)
		root.add_child(periscope)

		var porthole := make_octahedron(0.22, 0.22, 6, Color(0.38, 0.92, 0.88), 0.2, 0.1, Color(0.38, 0.95, 0.90), 2.8)
		porthole.position = Vector3(-0.3, 2.55, -0.48)
		root.add_child(porthole)
	else:
		# Sunken Greco-Atlantean Dolphin Colonnade & Phosphor Seafloor Temple
		for sgn in [-1.0, 1.0]:
			var col := make_prism(0.46, 0.40, 4.8, 8, Color(0.14, 0.20, 0.22), 0.72, 0.12, Color(0.26, 0.84, 0.82), 0.28, stone_tex)
			col.position = Vector3(sgn * 4.4, 2.4, -0.95)
			root.add_child(col)
		var pediment := make_prism(1.85, 0.12, 1.4, 3, Color(0.12, 0.18, 0.20), 0.74, 0.15, Color(0.34, 0.92, 0.88), 0.55, stone_tex)
		pediment.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		pediment.position = Vector3(0.2, 4.75, -0.95)
		root.add_child(pediment)
	return root


static func build_leng_bay(z: Dictionary, stone_tex: Texture2D) -> Node3D:
	var root := Node3D.new()
	var idx: int = int(z.get("index", 0))
	var cx: float = float(z["x0"]) + GameState.ZONE_LEN * 0.5
	root.position = Vector3(cx, 0.0, -2.3)

	# Windowless prehistoric black basalt monastery towers of Leng
	for k in range(3):
		var bx := -5.0 + float(k) * 5.0
		var bh := 5.6 + float((k + idx) % 2) * 1.4
		var tower := make_prism(1.25, 0.92, bh, 5, Color(0.035, 0.04, 0.055), 0.88, 0.15, Color.BLACK, 0.0, stone_tex)
		tower.position = Vector3(bx, bh * 0.5, -1.2 - float(k % 2) * 0.8)
		root.add_child(tower)

	if not bool(z.get("indoor", false)):
		# Cold winking Pole-Star (*Polaris*) & distant Kadath five-dimensional spires
		var pole_star := make_octahedron(0.28, 0.58, 4, Color(0.76, 0.96, 0.92), 0.1, 0.0, Color(0.72, 0.98, 0.90), 5.5)
		pole_star.position = Vector3(1.5, 7.6, -5.8)
		root.add_child(pole_star)
	return root


static func build_miskatonic_bay(z: Dictionary, stone_tex: Texture2D) -> Node3D:
	# 1931 Miskatonic University (Arkham, MA) Georgian Brick, Arkham Limestone Gothic Arches & Sub-Campus Vaults
	var root := Node3D.new()
	var ztype: String = String(z.get("type", "miskatonic_geology"))
	var cx: float = float(z["x0"]) + GameState.ZONE_LEN * 0.5
	root.position = Vector3(cx, 0.0, -2.25)

	var is_catacomb := (ztype == "miskatonic_catacombs")
	var wall_col := Color(0.07, 0.08, 0.09) if is_catacomb else (Color(0.16, 0.09, 0.08) if ztype == "miskatonic_geology" else Color(0.11, 0.09, 0.08))
	var wainscot_col := Color(0.05, 0.06, 0.07) if is_catacomb else Color(0.12, 0.08, 0.05)
	var stone_trim := Color(0.24, 0.23, 0.21)

	# Back architectural wall & dark oak wainscoting
	var back_wall := make_box(Vector3(GameState.ZONE_LEN + 0.35, 6.4, 0.42), wall_col, 0.88, 0.05, Color.BLACK, 0.0, stone_tex)
	back_wall.position = Vector3(0.0, 3.1, -0.55)
	root.add_child(back_wall)

	var wainscot := make_box(Vector3(GameState.ZONE_LEN + 0.38, 1.35, 0.48), wainscot_col, 0.76, 0.08, Color.BLACK, 0.0, stone_tex)
	wainscot.position = Vector3(0.0, 0.67, -0.48)
	root.add_child(wainscot)

	# 4 Arkham Limestone Gothic pilasters & vaulted ceiling ribs per 16m bay
	for p_i in range(4):
		var px := -6.0 + float(p_i) * 4.0
		var pilaster := make_box(Vector3(0.46, 6.2, 0.58), stone_trim.darkened(0.35), 0.84, 0.08, Color.BLACK, 0.0, stone_tex)
		pilaster.position = Vector3(px, 3.1, -0.32)
		root.add_child(pilaster)

		var rib := make_box(Vector3(0.36, 0.34, 2.8), stone_trim.darkened(0.45), 0.86, 0.10, Color.BLACK, 0.0, stone_tex)
		rib.position = Vector3(px, 5.95, 0.85)
		root.add_child(rib)

	if not is_catacomb:
		# Rain-lashed Arkham autumn leaded-glass Gothic windows + warm 1931 brass campus wall sconces
		var glass_em := Color(0.24, 0.42, 0.58) if ztype != "miskatonic_physics" else Color(0.46, 0.28, 0.72)
		for w_x in [-4.0, 4.0]:
			var frame := make_box(Vector3(1.75, 2.85, 0.18), Color(0.06, 0.06, 0.07), 0.75, 0.35)
			frame.position = Vector3(w_x, 3.35, -0.30)
			root.add_child(frame)
			var pane := make_box(Vector3(1.42, 2.48, 0.12), glass_em, 0.22, 0.1, glass_em, 1.35)
			pane.position = Vector3(w_x, 3.35, -0.26)
			root.add_child(pane)
			# Mullion crossbars
			var mul_v := make_box(Vector3(0.08, 2.52, 0.16), Color(0.04, 0.04, 0.05), 0.7, 0.5)
			mul_v.position = Vector3(w_x, 3.35, -0.22)
			root.add_child(mul_v)
			var mul_h := make_box(Vector3(1.46, 0.08, 0.16), Color(0.04, 0.04, 0.05), 0.7, 0.5)
			mul_h.position = Vector3(w_x, 3.55, -0.22)
			root.add_child(mul_h)

		# Warm antique brass Miskatonic electric wall lamp (flickering slightly during campus storm)
		var sconce := make_octahedron(0.16, 0.30, 6, Color(1.0, 0.76, 0.38), 0.2, 0.3, Color(1.0, 0.68, 0.28), 3.0)
		sconce.position = Vector3(0.0, 3.15, -0.05)
		root.add_child(sconce)
		var sl := OmniLight3D.new()
		sl.light_color = Color(1.0, 0.70, 0.34)
		sl.light_energy = 1.65 if ztype != "miskatonic_geology" else 0.75 # Geology Hall struck by blackout!
		sl.omni_range = 9.5
		sl.position = Vector3(0.0, 3.15, 0.45)
		root.add_child(sl)

	# Zone-specific 1931 Miskatonic University furnishings
	match ztype:
		"miskatonic_geology":
			# Slate lecture chalkboard + glass museum specimen vitrines
			var board := make_box(Vector3(2.8, 1.35, 0.12), Color(0.06, 0.09, 0.08), 0.90, 0.0)
			board.position = Vector3(-1.2, 2.25, -0.24)
			root.add_child(board)
		"miskatonic_library":
			# Soaring Orne Memorial Library cast-iron bookstacks & Armitage's wrought-iron Necronomicon cage
			for sx in [-5.0, -2.0, 1.5, 5.0]:
				var stack := make_box(Vector3(1.45, 4.8, 0.52), Color(0.10, 0.07, 0.05), 0.85, 0.12, Color.BLACK, 0.0, stone_tex)
				stack.position = Vector3(sx, 2.4, -0.18)
				root.add_child(stack)
				for row_y in [0.9, 1.8, 2.9, 3.8]:
					var books := make_box(Vector3(1.32, 0.36, 0.56), Color(0.26, 0.14, 0.10), 0.88, 0.0)
					books.position = Vector3(sx, row_y, -0.16)
					root.add_child(books)
		"miskatonic_physics":
			# Tillinghast copper resonator coils & Witch-House acute gambrel rafters
			for cx_off in [-2.4, 2.4]:
				var coil := make_prism(0.32, 0.26, 2.4, 8, Color(0.56, 0.34, 0.18), 0.35, 0.88, Color(0.58, 0.28, 0.92), 0.45)
				coil.position = Vector3(cx_off, 1.2, -0.05)
				root.add_child(coil)
		"miskatonic_folklore":
			# Wilmarth's wax-cylinder archive racks & leaded skylight beams
			for fx_off in [-2.8, 2.6]:
				var rack := make_box(Vector3(1.65, 2.2, 0.44), Color(0.14, 0.09, 0.06), 0.84, 0.08)
				rack.position = Vector3(fx_off, 1.1, -0.18)
				root.add_child(rack)
		"miskatonic_catacombs":
			# Six-Thousand-Step Well abyssal stone collar & cyan-lit Arkham-Antarctic conduit glow!
			var well_rim := make_prism(2.15, 1.95, 0.75, 8, Color(0.08, 0.10, 0.12), 0.88, 0.15, Color.BLACK, 0.0, stone_tex)
			well_rim.position = Vector3(2.8, 0.36, -0.35)
			root.add_child(well_rim)
			var conduit_glow := OmniLight3D.new()
			conduit_glow.light_color = Color(0.32, 0.88, 0.96)
			conduit_glow.light_energy = 2.4
			conduit_glow.omni_range = 11.0
			conduit_glow.position = Vector3(2.8, 1.2, 0.1)
			root.add_child(conduit_glow)
	return root


static func build_miskatonic_platform(plat: Dictionary, stone_tex: Texture2D) -> Node3D:
	# Wrought-iron Orne Library / Museum mezzanine catwalk with brass mantle brackets
	var x0: float = float(plat["x0"])
	var x1: float = float(plat["x1"])
	var py: float = float(plat["y"])
	var w := maxf(1.2, x1 - x0)
	var cx := (x0 + x1) * 0.5

	var root := Node3D.new()
	root.name = String(plat.get("id", "MiskatonicBalcony"))
	root.position = Vector3(cx, py, -0.05)

	var oak_deck := make_box(Vector3(w, 0.18, 1.48), Color(0.16, 0.10, 0.06), 0.78, 0.08, Color.BLACK, 0.0, stone_tex)
	oak_deck.position = Vector3(0.0, -0.09, 0.0)
	root.add_child(oak_deck)

	var iron_girder := make_box(Vector3(w + 0.08, 0.10, 0.12), Color(0.10, 0.11, 0.13), 0.45, 0.85)
	iron_girder.position = Vector3(0.0, -0.20, 0.70)
	root.add_child(iron_girder)

	var brass_trim := make_box(Vector3(w + 0.06, 0.05, 0.08), Color(0.76, 0.58, 0.28), 0.34, 0.86, Color(0.86, 0.66, 0.30), 0.55)
	brass_trim.position = Vector3(0.0, -0.03, 0.73)
	root.add_child(brass_trim)

	for sgn in [-1.0, 1.0]:
		var lip := make_prism(0.14, 0.11, 0.28, 6, Color(0.78, 0.60, 0.28), 0.30, 0.90, Color(0.95, 0.72, 0.32), 0.9)
		lip.position = Vector3(sgn * (w * 0.5 - 0.04), -0.09, 0.56)
		root.add_child(lip)

	# Background wrought-iron railing & slender cast-iron columns (z=-0.76 so ground path stays clear)
	var post_cnt := maxi(3, int(roundf(w / 2.2)) + 1)
	var top_rail := make_box(Vector3(w, 0.05, 0.06), Color(0.12, 0.13, 0.15), 0.45, 0.85)
	top_rail.position = Vector3(0.0, 0.62, -0.68)
	root.add_child(top_rail)
	for i in range(post_cnt):
		var bx := lerpf(-w * 0.46, w * 0.46, float(i) / float(maxi(1, post_cnt - 1)))
		var baluster := make_box(Vector3(0.05, 0.62, 0.05), Color(0.12, 0.13, 0.15), 0.45, 0.85)
		baluster.position = Vector3(bx, 0.31, -0.68)
		root.add_child(baluster)
		if i == 0 or i == post_cnt - 1:
			var col := make_prism(0.12, 0.10, py, 8, Color(0.09, 0.10, 0.12), 0.48, 0.86)
			col.position = Vector3(bx, -py * 0.5, -0.80)
			root.add_child(col)
	return root


static func build_miskatonic_shaft(tun: Dictionary, stone_tex: Texture2D) -> Node3D:
	var x0: float = float(tun["x0"])
	var x1: float = float(tun["x1"])
	var clr: float = float(tun.get("clearance", 1.15))
	var top_y: float = float(tun.get("top_y", 2.35))
	var w := maxf(1.6, x1 - x0)
	var cx := (x0 + x1) * 0.5

	var root := Node3D.new()
	root.name = String(tun.get("id", "MiskatonicShaft"))
	root.position = Vector3(cx, 0.0, -0.08)

	var lintel_h := maxf(0.65, top_y - clr)
	var casing := make_box(Vector3(w, lintel_h, 1.40), Color(0.11, 0.08, 0.06), 0.82, 0.18, Color.BLACK, 0.0, stone_tex)
	casing.position = Vector3(0.0, clr + lintel_h * 0.5, 0.0)
	root.add_child(casing)

	var brass_bar := make_box(Vector3(w + 0.04, 0.06, 0.10), Color(0.76, 0.58, 0.28), 0.35, 0.85, Color(0.92, 0.68, 0.30), 0.72)
	brass_bar.position = Vector3(0.0, clr + 0.03, 0.68)
	root.add_child(brass_bar)
	return root


static func build_star_spawn_silhouette(wx: float, stone_tex: Texture2D) -> Dictionary:
	# Colossal background Dormant Star-Spawn of Cthulhu in the subterranean sea (z = -6.4)
	var root := Node3D.new()
	root.name = "DormantStarSpawn"
	root.position = Vector3(wx, -0.35, -6.4)

	var skin := Color(0.025, 0.055, 0.065)
	var torso := make_prism(2.35, 1.75, 4.6, 7, skin, 0.65, 0.12, Color.BLACK, 0.0, stone_tex)
	torso.position = Vector3(0.0, 2.0, 0.0)
	root.add_child(torso)

	var cranium := make_octahedron(1.55, 2.85, 7, skin.lightened(0.03), 0.55, 0.15)
	cranium.position = Vector3(0.0, 4.55, 0.18)
	root.add_child(cranium)

	# 5 drooping cephalopod tentacles
	for t_i in range(-2, 3):
		var tent := make_prism(0.14, 0.24, 2.15, 5, skin, 0.55, 0.12)
		tent.position = Vector3(float(t_i) * 0.36, 3.05, 1.15)
		tent.rotation_degrees = Vector3(14.0, 0.0, float(t_i) * 7.0)
		root.add_child(tent)

	# Folded vestigial dragon wings
	for sgn in [-1.0, 1.0]:
		var wing := make_prism(1.45, 0.18, 4.8, 4, skin.darkened(0.2), 0.72, 0.10)
		wing.position = Vector3(sgn * 2.35, 3.1, -0.55)
		wing.rotation_degrees = Vector3(-12.0, 0.0, sgn * -22.0)
		root.add_child(wing)

	var eyes: Array[MeshInstance3D] = []
	for e_i in [-1, 0, 1]:
		var eye := make_octahedron(0.16, 0.12, 5, Color(0.22, 0.78, 0.72), 0.15, 0.1, Color(0.32, 0.96, 0.84), 1.6)
		eye.position = Vector3(float(e_i) * 0.42, 4.45 + (0.14 if e_i == 0 else 0.0), 1.38)
		root.add_child(eye)
		eyes.append(eye)

	var light := OmniLight3D.new()
	light.light_color = Color(0.28, 0.88, 0.80)
	light.light_energy = 1.4
	light.omni_range = 12.0
	light.position = Vector3(0.0, 4.5, 2.2)
	root.add_child(light)
	return {"root": root, "eyes": eyes, "light": light}


static func build_mythos_hotspot_prop(kind: String, stone_tex: Texture2D) -> Node3D:
	var root := Node3D.new()
	match kind:
		"pickman_camera":
			for leg_i in range(3):
				var a := float(leg_i) * TAU / 3.0
				var leg := make_prism(0.025, 0.018, 0.92, 5, Color(0.26, 0.17, 0.10), 0.80)
				leg.position = Vector3(cos(a) * 0.18, 0.42, sin(a) * 0.18)
				leg.rotation_degrees = Vector3(sin(a) * 16.0, 0.0, -cos(a) * 16.0)
				root.add_child(leg)
			var body := make_box(Vector3(0.34, 0.28, 0.28), Color(0.08, 0.08, 0.09), 0.65, 0.35)
			body.position = Vector3(0.0, 0.94, 0.0)
			root.add_child(body)
			var lens := make_prism(0.08, 0.09, 0.14, 8, Color(0.76, 0.60, 0.28), 0.25, 0.90, Color(0.95, 0.84, 0.52), 1.4)
			lens.rotation_degrees.x = 90.0
			lens.position = Vector3(0.0, 0.94, 0.18)
			root.add_child(lens)
		"uv_lens_kit":
			var case_box := make_box(Vector3(0.42, 0.18, 0.30), Color(0.16, 0.12, 0.09), 0.78, 0.25)
			case_box.position = Vector3(0.0, 0.09, 0.08)
			root.add_child(case_box)
			var quartz := make_prism(0.12, 0.12, 0.08, 6, Color(0.68, 0.34, 0.98), 0.15, 0.2, Color(0.72, 0.38, 1.0), 3.2)
			quartz.position = Vector3(0.0, 0.24, 0.08)
			root.add_child(quartz)
			var uvl := OmniLight3D.new()
			uvl.light_color = Color(0.72, 0.38, 1.0)
			uvl.light_energy = 1.35
			uvl.omni_range = 4.2
			uvl.position = Vector3(0.0, 0.55, 0.25)
			root.add_child(uvl)
		"ibn_ghazi_tin":
			var tin := make_box(Vector3(0.48, 0.24, 0.34), Color(0.12, 0.18, 0.18), 0.65, 0.45)
			tin.position = Vector3(0.0, 0.12, 0.08)
			root.add_child(tin)
			for s_i in [-1, 1]:
				var tube := make_prism(0.048, 0.048, 0.40, 6, Color(0.28, 0.88, 0.86), 0.30, 0.1, Color(0.36, 0.96, 0.92), 2.8)
				tube.rotation_degrees = Vector3(0.0, float(s_i) * 12.0, 90.0)
				tube.position = Vector3(float(s_i) * 0.06, 0.28, 0.10)
				root.add_child(tube)
		"ammonia_kit":
			var med := make_box(Vector3(0.44, 0.22, 0.28), Color(0.22, 0.14, 0.10), 0.80, 0.15)
			med.position = Vector3(0.0, 0.11, 0.10)
			root.add_child(med)
			for v_i in [-1, 0, 1]:
				var vial := make_prism(0.042, 0.036, 0.22, 6, Color(0.66, 0.92, 1.0), 0.15, 0.1, Color(0.56, 0.90, 1.0), 2.4)
				vial.position = Vector3(float(v_i) * 0.10, 0.28, 0.10)
				root.add_child(vial)
		"thumper_kit":
			var spike := make_prism(0.03, 0.11, 0.56, 6, Color(0.76, 0.58, 0.28), 0.34, 0.88, Color(0.92, 0.68, 0.28), 1.2)
			spike.position = Vector3(0.0, 0.28, 0.10)
			root.add_child(spike)
			var drum := make_prism(0.16, 0.16, 0.18, 8, Color(0.18, 0.16, 0.14), 0.50, 0.78)
			drum.position = Vector3(0.0, 0.58, 0.10)
			root.add_child(drum)
		"crookes_kit":
			var stand := make_box(Vector3(0.46, 0.12, 0.26), Color(0.16, 0.11, 0.08), 0.80, 0.2)
			stand.position = Vector3(0.0, 0.06, 0.10)
			root.add_child(stand)
			var bulb := make_prism(0.11, 0.09, 0.44, 8, Color(0.42, 0.94, 0.98, 0.75), 0.12, 0.15, Color(0.42, 0.96, 1.0), 3.4, null, true)
			bulb.rotation_degrees.z = 90.0
			bulb.position = Vector3(0.0, 0.26, 0.10)
			root.add_child(bulb)
		"brain_cylinder":
			var cyl := make_prism(0.18, 0.18, 0.48, 8, Color(0.62, 0.52, 0.36), 0.32, 0.88, Color(0.48, 0.88, 0.84), 0.75)
			cyl.position = Vector3(0.0, 0.26, 0.08)
			root.add_child(cyl)
			for e_s in [-1.0, 1.0]:
				var lens_eye := make_octahedron(0.05, 0.05, 6, Color(0.42, 0.95, 0.92), 0.1, 0.1, Color(0.42, 0.98, 0.94), 3.0)
				lens_eye.position = Vector3(e_s * 0.07, 0.34, 0.25)
				root.add_child(lens_eye)
		"zann_pipe":
			var ped := make_prism(0.32, 0.26, 0.72, 5, Color(0.08, 0.10, 0.12), 0.84, 0.2, Color.BLACK, 0.0, stone_tex)
			ped.position = Vector3(0.0, 0.36, 0.0)
			root.add_child(ped)
			for r_i in range(5):
				var reed := make_prism(0.032, 0.028, 0.36 + float(r_i) * 0.07, 5, Color(0.78, 0.60, 0.28), 0.28, 0.90, Color(0.42, 0.90, 0.95), 0.85)
				reed.position = Vector3(-0.16 + float(r_i) * 0.08, 0.92 + float(r_i) * 0.03, 0.04)
				root.add_child(reed)
		"gilman_sextant":
			var tri := make_prism(0.28, 0.08, 0.88, 3, Color(0.24, 0.16, 0.10), 0.82)
			tri.position = Vector3(0.0, 0.44, 0.0)
			root.add_child(tri)
			var arc := make_prism(0.24, 0.24, 0.06, 5, Color(0.78, 0.60, 0.28), 0.30, 0.90, Color(0.72, 0.42, 0.98), 1.4)
			arc.rotation_degrees.x = 90.0
			arc.position = Vector3(0.0, 1.02, 0.06)
			root.add_child(arc)
		"yith_scroll":
			var cradle := make_box(Vector3(0.56, 0.34, 0.36), Color(0.09, 0.11, 0.13), 0.78, 0.25, Color.BLACK, 0.0, stone_tex)
			cradle.position = Vector3(0.0, 0.17, 0.04)
			root.add_child(cradle)
			var scroll := make_prism(0.14, 0.14, 0.52, 7, Color(0.56, 0.64, 0.68), 0.26, 0.88, Color(0.42, 0.92, 0.96), 1.6)
			scroll.rotation_degrees.z = 90.0
			scroll.position = Vector3(0.0, 0.44, 0.08)
			root.add_child(scroll)
		"u29_hydrophone":
			var post := make_prism(0.18, 0.14, 0.92, 8, Color(0.14, 0.16, 0.18), 0.55, 0.82)
			post.position = Vector3(0.0, 0.46, 0.0)
			root.add_child(post)
			var wheel := make_prism(0.26, 0.26, 0.08, 12, Color(0.76, 0.58, 0.28), 0.30, 0.90, Color(0.38, 0.92, 0.88), 1.2)
			wheel.rotation_degrees.x = 75.0
			wheel.position = Vector3(0.0, 1.02, 0.08)
			root.add_child(wheel)
		"geology_assay":
			var bench := make_box(Vector3(0.76, 0.54, 0.44), Color(0.16, 0.11, 0.08), 0.82, 0.12)
			bench.position = Vector3(0.0, 0.27, 0.02)
			root.add_child(bench)
			var beam := make_box(Vector3(0.48, 0.04, 0.05), Color(0.82, 0.66, 0.32), 0.28, 0.92, Color(0.92, 0.76, 0.36), 1.1)
			beam.position = Vector3(0.0, 0.78, 0.06)
			root.add_child(beam)
			var ore := make_octahedron(0.11, 0.18, 5, Color(0.78, 0.68, 0.26), 0.28, 0.88, Color(0.54, 0.92, 0.78), 1.8)
			ore.position = Vector3(0.18, 0.62, 0.08)
			root.add_child(ore)
		"trapezohedron_box":
			var glint := OmniLight3D.new()
			glint.light_color = Color(0.92, 0.22, 0.36)
			glint.light_energy = 0.95
			glint.omni_range = 4.5
			glint.position = Vector3(0.0, 1.4, 0.25)
			root.add_child(glint)
		"museum_cabinet":
			var cab := make_box(Vector3(1.28, 1.95, 0.54), Color(0.16, 0.09, 0.06), 0.72, 0.12)
			cab.position = Vector3(0.0, 0.98, -0.10)
			root.add_child(cab)
			var glass := make_box(Vector3(1.12, 1.15, 0.58), Color(0.46, 0.84, 0.92, 0.28), 0.12, 0.2, Color(0.42, 0.88, 0.94), 0.95, null, true)
			glass.position = Vector3(0.0, 1.18, -0.08)
			root.add_child(glass)
		"u29_temple_shrine":
			var arch := make_prism(0.95, 0.82, 2.85, 6, Color(0.14, 0.22, 0.24), 0.62, 0.2, Color(0.38, 0.98, 0.90), 2.4, stone_tex)
			arch.position = Vector3(0.0, 1.42, -0.35)
			root.add_child(arch)
			var sl := OmniLight3D.new()
			sl.light_color = Color(0.42, 0.98, 0.90)
			sl.light_energy = 3.4
			sl.omni_range = 9.5
			sl.position = Vector3(0.0, 1.8, 0.45)
			root.add_child(sl)
		"leng_finale":
			var altar := make_prism(0.92, 0.68, 1.45, 5, Color(0.05, 0.06, 0.09), 0.76, 0.25, Color(0.56, 0.88, 0.96), 1.6, stone_tex)
			altar.position = Vector3(0.0, 0.72, -0.25)
			root.add_child(altar)
			var star_crown := make_octahedron(0.36, 0.78, 5, Color(0.62, 0.94, 0.98), 0.15, 0.2, Color(0.58, 0.96, 1.0), 3.8)
			star_crown.position = Vector3(0.0, 1.95, -0.25)
			root.add_child(star_crown)
	return root


# ── ORTHOGONAL 2.5D CREATURE PROCEDURAL RIGS (PHASE 2 & PHASE 3) ──────────────
static func build_haunter_rig() -> Dictionary:
	var root := Node3D.new()
	root.name = "HaunterOfTheDark"

	var body := make_octahedron(0.44, 1.15, 5, Color(0.02, 0.015, 0.025), 0.45, 0.25)
	root.add_child(body)

	var wing_l := Node3D.new()
	wing_l.name = "Rig_WingL"
	wing_l.position = Vector3(-0.26, 0.18, 0.0)
	var wl_mesh := make_prism(0.62, 0.06, 1.85, 4, Color(0.025, 0.02, 0.03), 0.55, 0.2)
	wl_mesh.rotation_degrees.z = 74.0
	wl_mesh.position = Vector3(-0.82, 0.16, 0.0)
	wing_l.add_child(wl_mesh)
	root.add_child(wing_l)

	var wing_r := Node3D.new()
	wing_r.name = "Rig_WingR"
	wing_r.position = Vector3(0.26, 0.18, 0.0)
	var wr_mesh := make_prism(0.62, 0.06, 1.85, 4, Color(0.025, 0.02, 0.03), 0.55, 0.2)
	wr_mesh.rotation_degrees.z = -74.0
	wr_mesh.position = Vector3(0.82, 0.16, 0.0)
	wing_r.add_child(wr_mesh)
	root.add_child(wing_r)

	# Iconic Three-Lobed Burning Eye
	var tri_eye := Node3D.new()
	tri_eye.name = "Rig_TriEye"
	tri_eye.position = Vector3(0.0, 0.06, 0.38)
	for i in range(3):
		var a := -PI * 0.5 + float(i) * TAU / 3.0
		var lobe := make_octahedron(0.11, 0.18, 5, Color(1.0, 0.32, 0.16), 0.1, 0.0, Color(1.0, 0.26, 0.14), 6.5)
		lobe.position = Vector3(cos(a) * 0.13, sin(a) * 0.13, 0.0)
		tri_eye.add_child(lobe)
	root.add_child(tri_eye)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.24, 0.16)
	light.light_energy = 0.0
	light.omni_range = 7.5
	light.position = Vector3(0.0, 0.0, 0.55)
	root.add_child(light)
	root.visible = false
	return {"node": root, "wing_l": wing_l, "wing_r": wing_r, "eye": tri_eye, "light": light}


static func build_flying_polyp_rig(slime_tex: Texture2D) -> Dictionary:
	var root := Node3D.new()
	root.name = "FlyingPolyp"

	var mats: Array[StandardMaterial3D] = []
	var rings: Array[Node3D] = []
	var specs := [
		[0.55, 0.42, 0.68, 0.92],
		[1.35, 0.62, 0.88, 1.05],
		[2.20, 0.48, 0.72, 0.88],
	]
	for i in range(specs.size()):
		var sp: Array = specs[i]
		var pivot := Node3D.new()
		pivot.name = "Rig_Ring%d" % i
		pivot.position = Vector3(0.0, float(sp[0]), 0.0)
		var seg := make_prism(float(sp[1]), float(sp[2]), float(sp[3]), 6, Color(0.14, 0.08, 0.22, 0.14), 0.28, 0.15, Color(0.54, 0.28, 0.88), 0.65, slime_tex, true)
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := (seg.mesh as CylinderMesh).material as StandardMaterial3D
		if sm:
			mats.append(sm)
		pivot.add_child(seg)

		# Blind shifting orifice-eyes around the polyp vortex
		var orb := make_octahedron(0.14, 0.20, 5, Color(0.76, 0.42, 0.98, 0.20), 0.15, 0.1, Color(0.74, 0.40, 1.0), 2.2, true)
		orb.position = Vector3(float(sp[2]) * 0.85, 0.0, 0.15)
		var om := (orb.mesh as SphereMesh).material as StandardMaterial3D
		if om:
			mats.append(om)
		pivot.add_child(orb)

		root.add_child(pivot)
		rings.append(pivot)

	var light := OmniLight3D.new()
	light.light_color = Color(0.62, 0.36, 0.96)
	light.light_energy = 0.45
	light.omni_range = 5.5
	light.position = Vector3(0.0, 1.4, 0.35)
	root.add_child(light)
	return {"node": root, "rings": rings, "mats": mats, "light": light}


static func build_migo_scout_rig() -> Dictionary:
	var root := Node3D.new()
	root.name = "MiGoScout"

	var crust := Color(0.36, 0.20, 0.24)
	var thorax := make_prism(0.28, 0.22, 0.78, 6, crust, 0.62, 0.18)
	thorax.rotation_degrees.z = 68.0
	thorax.position = Vector3(0.0, 0.62, 0.0)
	root.add_child(thorax)

	var head := Node3D.new()
	head.name = "Rig_Head"
	head.position = Vector3(0.38, 0.78, 0.0)
	var spore := make_octahedron(0.20, 0.32, 6, Color(0.64, 0.32, 0.48), 0.35, 0.1, Color(0.76, 0.38, 0.62), 1.85)
	head.add_child(spore)
	root.add_child(head)

	var wing_l := Node3D.new()
	wing_l.name = "Rig_WingL"
	wing_l.position = Vector3(-0.05, 0.78, -0.14)
	var wlm := make_box(Vector3(0.56, 0.74, 0.04), Color(0.46, 0.26, 0.34, 0.82), 0.35, 0.15, Color(0.52, 0.24, 0.38), 0.45, null, true)
	wlm.position = Vector3(-0.18, 0.34, -0.06)
	wing_l.add_child(wlm)
	root.add_child(wing_l)

	var wing_r := Node3D.new()
	wing_r.name = "Rig_WingR"
	wing_r.position = Vector3(-0.05, 0.78, 0.14)
	var wrm := make_box(Vector3(0.56, 0.74, 0.04), Color(0.46, 0.26, 0.34, 0.82), 0.35, 0.15, Color(0.52, 0.24, 0.38), 0.45, null, true)
	wrm.position = Vector3(-0.18, 0.34, 0.06)
	wing_r.add_child(wrm)
	root.add_child(wing_r)

	for l_i in range(-1, 2):
		var leg := make_prism(0.035, 0.02, 0.56, 4, crust.darkened(0.2), 0.70, 0.2)
		leg.position = Vector3(float(l_i) * 0.22, 0.28, 0.14)
		leg.rotation_degrees.z = float(l_i) * 14.0
		root.add_child(leg)

	var glow := OmniLight3D.new()
	glow.light_color = Color(0.84, 0.42, 0.66)
	glow.light_energy = 1.05
	glow.omni_range = 4.8
	glow.position = Vector3(0.25, 0.85, 0.35)
	root.add_child(glow)
	return {"node": root, "head": head, "wing_l": wing_l, "wing_r": wing_r, "glow": glow}


static func build_rat_thing_rig() -> Dictionary:
	var root := Node3D.new()
	root.name = "BrownJenkinRatThing"

	var fur := Color(0.11, 0.08, 0.07)
	var body := make_prism(0.15, 0.12, 0.52, 5, fur, 0.88, 0.05)
	body.rotation_degrees.z = 84.0
	body.position = Vector3(0.0, 0.18, 0.0)
	root.add_child(body)

	var head := Node3D.new()
	head.name = "Rig_Head"
	head.position = Vector3(0.26, 0.24, 0.0)
	var skull := make_prism(0.11, 0.05, 0.22, 5, Color(0.18, 0.14, 0.12), 0.82, 0.05)
	skull.rotation_degrees.z = -78.0
	head.add_child(skull)
	for ez in [-0.05, 0.05]:
		var eye := make_octahedron(0.028, 0.03, 4, Color(1.0, 0.56, 0.18), 0.1, 0.0, Color(1.0, 0.48, 0.14), 4.2)
		eye.position = Vector3(0.08, 0.03, ez)
		head.add_child(eye)
	root.add_child(head)

	var tail := make_prism(0.025, 0.008, 0.44, 4, Color(0.22, 0.14, 0.14), 0.78)
	tail.rotation_degrees.z = 102.0
	tail.position = Vector3(-0.42, 0.16, 0.0)
	root.add_child(tail)
	return {"node": root, "head": head}


static func build_night_gaunt_rig() -> Dictionary:
	var root := Node3D.new()
	root.name = "NightGaunt"

	var rubber_blk := Color(0.02, 0.022, 0.03)
	var torso := make_prism(0.18, 0.24, 0.92, 5, rubber_blk, 0.32, 0.22)
	torso.rotation_degrees.z = 48.0
	torso.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(torso)

	# Faceless blank smooth head with twin inward-curving horns
	var blank_head := make_octahedron(0.17, 0.28, 6, rubber_blk, 0.24, 0.25)
	blank_head.position = Vector3(0.36, 0.32, 0.0)
	root.add_child(blank_head)
	for hz in [-0.11, 0.11]:
		var horn := make_prism(0.04, 0.01, 0.28, 4, rubber_blk.lightened(0.04), 0.28, 0.30)
		horn.position = Vector3(0.38, 0.50, hz)
		horn.rotation_degrees.x = -hz * 160.0
		root.add_child(horn)

	var wing_l := Node3D.new()
	wing_l.name = "Rig_WingL"
	wing_l.position = Vector3(0.05, 0.18, -0.14)
	var wlm := make_prism(0.46, 0.05, 1.48, 4, rubber_blk, 0.38, 0.20)
	wlm.rotation_degrees.x = -68.0
	wlm.position = Vector3(-0.10, 0.42, -0.52)
	wing_l.add_child(wlm)
	root.add_child(wing_l)

	var wing_r := Node3D.new()
	wing_r.name = "Rig_WingR"
	wing_r.position = Vector3(0.05, 0.18, 0.14)
	var wrm := make_prism(0.46, 0.05, 1.48, 4, rubber_blk, 0.38, 0.20)
	wrm.rotation_degrees.x = 68.0
	wrm.position = Vector3(-0.10, 0.42, 0.52)
	wing_r.add_child(wrm)
	root.add_child(wing_r)

	var tail := Node3D.new()
	tail.name = "Rig_Tail"
	tail.position = Vector3(-0.36, -0.22, 0.0)
	var tm := make_prism(0.04, 0.015, 0.85, 4, rubber_blk, 0.32, 0.22)
	tm.rotation_degrees.z = 78.0
	tm.position = Vector3(-0.38, -0.08, 0.0)
	tail.add_child(tm)
	root.add_child(tail)
	return {"node": root, "wing_l": wing_l, "wing_r": wing_r, "tail": tail}


static func build_colour_globule() -> Dictionary:
	var root := Node3D.new()
	root.name = "ColourGlobule"
	var outer := make_octahedron(0.26, 0.44, 5, Color(0.94, 0.24, 0.86, 0.62), 0.1, 0.1, Color(0.96, 0.22, 0.88), 4.2, true)
	root.add_child(outer)
	var inner := make_octahedron(0.14, 0.24, 4, Color(0.56, 0.98, 0.32, 0.82), 0.1, 0.1, Color(0.58, 1.0, 0.34), 4.8, true)
	root.add_child(inner)
	var light := OmniLight3D.new()
	light.light_color = Color(0.92, 0.28, 0.86)
	light.light_energy = 1.95
	light.omni_range = 5.4
	root.add_child(light)
	return {"node": root, "outer": outer, "inner": inner, "light": light}
