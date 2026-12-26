extends RefCounted
class_name MiskatonicBuilder
## Procedural 3D architecture for Chapter IV: Miskatonic University (Arkham, 1931).
## All decorative masonry, arches, bookshelves, and lamps sit strictly behind the
## walking lane (z <= -1.2) so nothing blocks or intersects Prof. Dyer's path.


static func _get_wood_normal() -> ImageTexture:
	return StudyTextures.get_wood_normal()


static func _make_mat(col: Color, rough: float = 0.88, metal: float = 0.08, em_col: Color = Color.BLACK, em_e: float = 0.0, use_wood_grain: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if use_wood_grain:
		m.normal_enabled = true
		m.normal_texture = _get_wood_normal()
		m.normal_scale = 0.42
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.4, 1.8, 0.4)
	if em_e > 0.0:
		m.emission_enabled = true
		m.emission = em_col
		m.emission_energy_multiplier = em_e
	return m


static func _make_tex_mat(tex: Texture2D, rough: float = 0.85, metal: float = 0.02, uv_scale: Vector3 = Vector3.ONE, triplanar: bool = false, em_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.15 if rough > 0.7 else 0.45
	m.uv1_triplanar = triplanar
	m.uv1_scale = uv_scale
	if em_e > 0.0:
		m.emission_enabled = true
		m.emission_texture = tex
		m.emission_energy_multiplier = em_e
	return m


static func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node3D, rad: float, pos: Vector3, mat: Material, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = segs
	sm.rings = 10
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _torus(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 18
	tm.ring_segments = 10
	tm.material = mat
	mi.mesh = tm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _plane(parent: Node3D, sz: Vector2, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = sz
	pm.material = mat
	mi.mesh = pm
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _quad(parent: Node3D, sz: Vector2, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	qm.material = mat
	mi.mesh = qm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func build_professor_study(_cx: float) -> Node3D:
	# Handcrafted single-room 1931 Miskatonic History Professor's Study (24.5m wide).
	# Centered at world_len * 0.5 (12.25) so every nook aligns 1:1 with its interactive prop.
	var root := Node3D.new()
	root.name = "MiskatonicProfessorStudy"
	root.position = Vector3(GameState.world_len * 0.5, 0.0, 0.0)

	var m_floor := _make_tex_mat(StudyTextures.get_plank_floor_albedo(), 0.72, 0.04, Vector3(0.45, 0.45, 0.45), true)
	m_floor.metallic_specular = 0.14
	m_floor.normal_enabled = true
	m_floor.normal_texture = _get_wood_normal()
	m_floor.normal_scale = 0.28
	var m_wall := _make_tex_mat(StudyTextures.get_damask_wall_albedo(), 0.86, 0.02, Vector3(0.55, 0.55, 0.55), true)
	var m_rug := _make_tex_mat(StudyTextures.get_persian_rug_albedo(), 0.96, 0.0, Vector3(1.0, 1.0, 1.0), false)
	m_rug.metallic_specular = 0.04
	var m_fringe := _make_mat(Color(0.72, 0.65, 0.48), 0.96, 0.0)
	var m_wood := _make_mat(Color(0.22, 0.13, 0.075), 0.58, 0.06, Color.BLACK, 0.0, true)
	var m_walnut := _make_mat(Color(0.145, 0.085, 0.050), 0.52, 0.08, Color.BLACK, 0.0, true)
	var m_trim := _make_mat(Color(0.38, 0.32, 0.25), 0.78, 0.06)
	var m_iron := _make_mat(Color(0.10, 0.095, 0.09), 0.40, 0.72)
	var m_brass := _make_mat(Color(0.84, 0.67, 0.32), 0.24, 0.86)
	var m_velvet := _make_mat(Color(0.34, 0.075, 0.088), 0.90, 0.0)
	var m_oxblood := _make_mat(Color(0.34, 0.09, 0.08), 0.44, 0.08, Color.BLACK, 0.0, true)
	var m_map := _make_tex_mat(StudyTextures.get_arkham_map_albedo(), 0.84, 0.0)
	var m_portrait := _make_tex_mat(StudyTextures.get_oil_portrait_albedo(), 0.68, 0.04)
	var m_window := _make_tex_mat(StudyTextures.get_window_night_albedo(), 0.88, 0.0, Vector3.ONE, false, 0.55)
	m_window.metallic_specular = 0.0
	var m_clock_face := _make_tex_mat(StudyTextures.get_clock_face_albedo(), 0.70, 0.04)
	var m_lamp := _make_mat(Color(1.0, 0.86, 0.56), 0.20, 0.05, Color(1.0, 0.80, 0.42), 2.1)
	var m_globe := _make_mat(Color(0.22, 0.46, 0.44), 0.36, 0.10, Color.BLACK, 0.0, true)
	var m_china := _make_mat(Color(0.92, 0.90, 0.84), 0.22, 0.08)

	# Continuous polished oak plank floor & coffered walnut ceiling (local x = -12.25 .. +12.25)
	_box(root, Vector3(25.6, 0.30, 5.6), Vector3(0.0, -0.15, -1.3), m_floor)
	_box(root, Vector3(25.6, 0.42, 5.6), Vector3(0.0, 5.45, -1.6), m_walnut)

	# Ornate woven Persian hallway runner with tasseled fringes (PlaneMesh for exact 1:1 UVs, flat y <= 0.014)
	_plane(root, Vector2(19.4, 1.86), Vector3(0.0, 0.012, -0.25), m_rug)
	_box(root, Vector3(0.14, 0.010, 1.82), Vector3(-9.77, 0.005, -0.25), m_fringe)
	_box(root, Vector3(0.14, 0.010, 1.82), Vector3(9.77, 0.005, -0.25), m_fringe)

	# Coffered dark-timber ceiling beams & 3 circular brass pendant chandeliers with frosted glass globes
	for bx_c in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		_box(root, Vector3(0.34, 0.38, 5.4), Vector3(bx_c, 5.12, -1.5), m_wood)
	_box(root, Vector3(25.6, 0.18, 0.28), Vector3(0.0, 5.04, -3.22), m_walnut)
	for ch_x in [-7.2, 0.8, 8.2]:
		_cyl(root, 0.08, 0.12, 0.10, Vector3(ch_x, 5.22, -1.05), m_brass, Vector3.ZERO, 12)
		_cyl(root, 0.022, 0.022, 0.86, Vector3(ch_x, 4.80, -1.05), m_iron, Vector3.ZERO, 10)
		_torus(root, 0.46, 0.52, Vector3(ch_x, 4.38, -1.05), m_brass)
		for gx in [-0.46, 0.0, 0.46]:
			_cyl(root, 0.04, 0.05, 0.07, Vector3(ch_x + gx, 4.43, -1.05), m_brass, Vector3.ZERO, 10)
			_sphere(root, 0.105, Vector3(ch_x + gx, 4.54, -1.05), m_lamp, 14)
		var cl := OmniLight3D.new()
		cl.light_color = Color(1.0, 0.80, 0.48)
		cl.light_energy = 2.15
		cl.omni_range = 11.0
		cl.position = Vector3(ch_x, 4.10, -1.1)
		root.add_child(cl)

	# Back wall (damask wallpaper), paneled walnut wainscoting, baseboard, brass chair rail, and end walls
	_box(root, Vector3(25.6, 5.6, 0.45), Vector3(0.0, 2.75, -3.55), m_wall)
	_box(root, Vector3(25.6, 1.48, 0.16), Vector3(0.0, 0.74, -3.26), m_wood)
	_box(root, Vector3(25.6, 0.18, 0.22), Vector3(0.0, 0.09, -3.22), m_walnut)
	_box(root, Vector3(25.6, 0.14, 0.24), Vector3(0.0, 1.48, -3.20), m_walnut)
	_box(root, Vector3(25.6, 0.05, 0.26), Vector3(0.0, 1.56, -3.18), m_brass)
	for wp in [-10.5, -8.5, -6.5, -4.5, -2.5, -0.5, 1.5, 3.5, 5.5, 7.5, 9.5, 11.2]:
		_box(root, Vector3(1.55, 0.94, 0.06), Vector3(wp, 0.78, -3.16), m_walnut)
		_box(root, Vector3(1.36, 0.76, 0.07), Vector3(wp, 0.78, -3.15), m_wood)
	_box(root, Vector3(0.45, 5.6, 3.4), Vector3(-12.1, 2.75, -2.05), m_walnut)
	_box(root, Vector3(0.45, 5.6, 3.4), Vector3(12.1, 2.75, -2.05), m_walnut)

	# Walnut pilasters framing the room's functional nooks
	for px in [-11.5, -6.2, -1.0, 4.8, 11.4]:
		_box(root, Vector3(0.48, 5.4, 0.48), Vector3(px, 2.70, -3.10), m_walnut)
		_box(root, Vector3(0.64, 0.22, 0.58), Vector3(px, 4.95, -3.04), m_trim)
		_box(root, Vector3(0.56, 0.08, 0.54), Vector3(px, 1.50, -3.06), m_brass)

	# 1. LEFT HEARTH NOOK (local x ~ -8.65, world x = 3.6): Framed antique Arkham/Antarctica map + tufted leather armchair + teacup table
	_box(root, Vector3(1.94, 1.24, 0.08), Vector3(-8.65, 3.38, -3.15), m_walnut)
	_box(root, Vector3(1.82, 1.12, 0.09), Vector3(-8.65, 3.38, -3.13), m_brass)
	_quad(root, Vector2(1.66, 0.96), Vector3(-8.65, 3.38, -3.075), m_map)
	# Tufted oxblood leather wingback armchair with turned walnut legs & rolled arms
	_box(root, Vector3(0.92, 0.28, 0.76), Vector3(-6.85, 0.34, -2.55), m_oxblood, Vector3(0.0, 18.0, 0.0))
	_box(root, Vector3(0.88, 0.92, 0.22), Vector3(-6.96, 0.84, -2.84), m_oxblood, Vector3(0.0, 18.0, 0.0))
	_cyl(root, 0.11, 0.11, 0.74, Vector3(-7.24, 0.56, -2.44), m_oxblood, Vector3(90.0, 18.0, 0.0), 12)
	_cyl(root, 0.11, 0.11, 0.74, Vector3(-6.46, 0.56, -2.66), m_oxblood, Vector3(90.0, 18.0, 0.0), 12)
	for lx in [-7.18, -6.52]:
		_cyl(root, 0.035, 0.025, 0.22, Vector3(lx, 0.11, -2.28), m_walnut, Vector3.ZERO, 10)
		_cyl(root, 0.035, 0.025, 0.22, Vector3(lx, 0.11, -2.82), m_walnut, Vector3.ZERO, 10)
	# Round walnut side table next to armchair with porcelain teacup & saucer
	_cyl(root, 0.26, 0.26, 0.04, Vector3(-5.95, 0.58, -2.52), m_walnut, Vector3.ZERO, 16)
	_cyl(root, 0.035, 0.045, 0.54, Vector3(-5.95, 0.30, -2.52), m_walnut, Vector3.ZERO, 12)
	_cyl(root, 0.15, 0.18, 0.04, Vector3(-5.95, 0.02, -2.52), m_walnut, Vector3.ZERO, 14)
	_cyl(root, 0.09, 0.06, 0.015, Vector3(-5.95, 0.61, -2.50), m_china, Vector3.ZERO, 12)
	_cyl(root, 0.045, 0.032, 0.075, Vector3(-5.95, 0.65, -2.50), m_china, Vector3.ZERO, 12)

	# 2. FLOOR-TO-CEILING MAHOGANY LIBRARY WALL (PACKED VOLUMES) & ROLLING LADDER (local x = -3.8 .. -1.4)
	var book_mats: Array[StandardMaterial3D] = [
		_make_mat(Color(0.46, 0.11, 0.10), 0.78, 0.04),
		_make_mat(Color(0.11, 0.26, 0.16), 0.80, 0.04),
		_make_mat(Color(0.12, 0.17, 0.30), 0.80, 0.04),
		_make_mat(Color(0.58, 0.42, 0.18), 0.72, 0.14),
		_make_mat(Color(0.32, 0.20, 0.12), 0.82, 0.04),
		_make_mat(Color(0.24, 0.10, 0.16), 0.80, 0.04),
	]
	for bi in range(2):
		var bx: float = [-3.2, -1.55][bi]
		_box(root, Vector3(1.60, 4.40, 0.56), Vector3(bx, 2.20, -2.86), m_wood)
		_box(root, Vector3(1.72, 0.16, 0.64), Vector3(bx, 4.44, -2.84), m_walnut)
		_box(root, Vector3(1.66, 0.06, 0.60), Vector3(bx, 4.34, -2.84), m_brass)
		for si in range(5):
			var sy: float = [0.72, 1.52, 2.32, 3.12, 3.84][si]
			_box(root, Vector3(1.48, 0.06, 0.58), Vector3(bx, sy, -2.82), m_walnut)
			# Pack 10 varied slender leather-bound volumes per shelf (with occasional tilted book)
			for k in range(10):
				var bmat: StandardMaterial3D = book_mats[(bi * 5 + si * 3 + k) % book_mats.size()]
				var bw := 0.095 + float((k + si) % 3) * 0.022
				var bh := 0.34 + float((k * 2 + si) % 4) * 0.055
				var tilt := 14.0 if (k == 9 and (si + bi) % 2 == 0) else 0.0
				var book_x := bx - 0.62 + float(k) * 0.136
				_box(root, Vector3(bw, bh, 0.34), Vector3(book_x, sy + 0.03 + bh * 0.5, -2.72), bmat, Vector3(0.0, 0.0, tilt))
				if (k + si) % 3 == 0:
					_box(root, Vector3(bw + 0.005, 0.025, 0.35), Vector3(book_x, sy + 0.03 + bh * 0.72, -2.71), m_brass, Vector3(0.0, 0.0, tilt))
	# Brass library ladder rail & angled wooden rolling ladder
	_cyl(root, 0.024, 0.024, 3.6, Vector3(-2.35, 4.08, -2.50), m_brass, Vector3(0.0, 0.0, 90.0), 10)
	_box(root, Vector3(0.055, 4.08, 0.055), Vector3(-2.72, 2.04, -2.42), m_wood, Vector3(8.0, 0.0, 0.0))
	_box(root, Vector3(0.055, 4.08, 0.055), Vector3(-2.14, 2.04, -2.42), m_wood, Vector3(8.0, 0.0, 0.0))
	for ry in [0.55, 1.15, 1.75, 2.35, 2.95, 3.55]:
		_box(root, Vector3(0.60, 0.045, 0.055), Vector3(-2.43, ry, -2.38 - ry * 0.03), m_wood)

	# 3. REALISTIC SPHERICAL BRASS TERRESTRIAL GLOBE ON TURNED WALNUT PEDESTAL (local x = -0.35)
	_cyl(root, 0.20, 0.26, 0.07, Vector3(-0.35, 0.035, -2.45), m_walnut)
	_cyl(root, 0.042, 0.068, 0.72, Vector3(-0.35, 0.43, -2.45), m_walnut)
	_cyl(root, 0.075, 0.075, 0.05, Vector3(-0.35, 0.45, -2.45), m_brass, Vector3.ZERO, 12)
	_sphere(root, 0.26, Vector3(-0.35, 1.06, -2.45), m_globe, 22)
	_torus(root, 0.27, 0.30, Vector3(-0.35, 1.06, -2.45), m_brass, Vector3(20.0, 0.0, 90.0))
	_torus(root, 0.28, 0.31, Vector3(-0.35, 1.06, -2.45), m_brass, Vector3(0.0, 0.0, 0.0))

	# 4. GRAND GOTHIC BAY WINDOW WITH RAINY ARKHAM TWILIGHT, PLEATED VELVET DRAPES & BRASS TELESCOPE (local x = 1.9)
	_quad(root, Vector2(3.45, 2.95), Vector3(1.9, 3.18, -3.26), m_window)
	_box(root, Vector3(3.85, 0.20, 0.32), Vector3(1.9, 1.70, -3.18), m_trim)
	_box(root, Vector3(3.86, 0.22, 0.28), Vector3(1.9, 4.66, -3.20), m_wood)
	for mx in [0.85, 1.9, 2.95]:
		_box(root, Vector3(0.065, 2.95, 0.14), Vector3(mx, 3.18, -3.22), m_iron)
	for my in [2.65, 3.65]:
		_box(root, Vector3(3.45, 0.065, 0.14), Vector3(1.9, my, -3.22), m_iron)
	# Pleated crimson velvet curtains (3 rounded drapery folds per side + gold tieback bands)
	for side in [-1.0, 1.0]:
		var cx_d: float = 1.9 + side * 1.74
		for fi in [-0.11, 0.0, 0.11]:
			_cyl(root, 0.075, 0.095, 3.10, Vector3(cx_d + fi, 3.14, -3.08), m_velvet, Vector3.ZERO, 10)
		_box(root, Vector3(0.34, 0.07, 0.20), Vector3(cx_d, 2.55, -3.04), m_brass)
	_cyl(root, 0.028, 0.028, 4.24, Vector3(1.9, 4.72, -3.02), m_brass, Vector3(0.0, 0.0, 90.0), 10)
	_sphere(root, 0.065, Vector3(-0.24, 4.72, -3.02), m_brass, 10)
	_sphere(root, 0.065, Vector3(4.04, 4.72, -3.02), m_brass, 10)
	# Small brass refracting telescope resting on the right window sill
	_cyl(root, 0.015, 0.022, 0.24, Vector3(3.12, 1.92, -3.10), m_brass, Vector3.ZERO, 10)
	_cyl(root, 0.038, 0.024, 0.44, Vector3(3.12, 2.06, -3.10), m_brass, Vector3(0.0, 0.0, 68.0), 12)

	# 5. FRAMED GILT OIL PORTRAIT & ANTIQUE GRANDFATHER CLOCK (ROMAN DIAL + PENDULUM + FINIALS)
	_box(root, Vector3(0.96, 1.22, 0.08), Vector3(-5.55, 2.95, -3.15), m_walnut)
	_box(root, Vector3(0.88, 1.14, 0.09), Vector3(-5.55, 2.95, -3.13), m_brass)
	_quad(root, Vector2(0.74, 1.00), Vector3(-5.55, 2.95, -3.075), m_portrait)
	# Grandfather clock body, plinth, crown, textured Roman dial & swinging pendulum
	_box(root, Vector3(0.70, 0.34, 0.48), Vector3(4.65, 0.17, -2.86), m_walnut)
	_box(root, Vector3(0.56, 1.62, 0.40), Vector3(4.65, 1.15, -2.86), m_wood)
	_box(root, Vector3(0.66, 0.56, 0.46), Vector3(4.65, 2.18, -2.86), m_walnut)
	_box(root, Vector3(0.74, 0.12, 0.50), Vector3(4.65, 2.50, -2.86), m_walnut)
	_sphere(root, 0.055, Vector3(4.65, 2.64, -2.84), m_brass, 10)
	_cyl(root, 0.24, 0.24, 0.04, Vector3(4.65, 2.16, -2.63), m_brass, Vector3(90.0, 0.0, 0.0), 20)
	_quad(root, Vector2(0.38, 0.38), Vector3(4.65, 2.16, -2.602), m_clock_face)
	_box(root, Vector3(0.32, 0.86, 0.04), Vector3(4.65, 1.24, -2.66), m_iron)
	_cyl(root, 0.014, 0.014, 0.64, Vector3(4.65, 1.32, -2.63), m_brass, Vector3.ZERO, 8)
	_cyl(root, 0.09, 0.09, 0.04, Vector3(4.65, 0.98, -2.62), m_brass, Vector3(90.0, 0.0, 0.0), 14)

	# 6. TALL PANELED MAHOGANY STUDY DOOR WITH BRASS NAMEPLATE & LEADED FANLIGHT TRANSOM (local x = 10.35)
	_box(root, Vector3(1.94, 3.48, 0.24), Vector3(10.35, 1.74, -3.16), m_walnut)
	_box(root, Vector3(1.56, 2.75, 0.14), Vector3(10.35, 1.38, -3.06), m_wood)
	_box(root, Vector3(1.24, 0.92, 0.08), Vector3(10.35, 2.02, -2.98), m_walnut)
	_box(root, Vector3(1.24, 0.82, 0.08), Vector3(10.35, 0.85, -2.98), m_walnut)
	_box(root, Vector3(0.46, 0.11, 0.05), Vector3(10.35, 2.12, -2.94), m_brass)
	_box(root, Vector3(0.06, 0.18, 0.05), Vector3(9.78, 1.24, -2.95), m_brass)
	_sphere(root, 0.055, Vector3(9.78, 1.24, -2.90), m_brass, 12)
	_box(root, Vector3(1.56, 0.46, 0.10), Vector3(10.35, 3.06, -3.08), m_window)
	for tx in [9.95, 10.35, 10.75]:
		_box(root, Vector3(0.04, 0.46, 0.12), Vector3(tx, 3.06, -3.04), m_iron)
	_box(root, Vector3(1.78, 0.12, 0.22), Vector3(10.35, 3.42, -3.10), m_brass)

	# Warm brass wall sconces with rounded frosted glass globes
	for sx in [-10.2, -4.6, 4.1, 9.0]:
		_box(root, Vector3(0.10, 0.34, 0.14), Vector3(sx, 3.45, -3.04), m_brass)
		_cyl(root, 0.02, 0.02, 0.16, Vector3(sx, 3.55, -2.94), m_brass, Vector3(65.0, 0.0, 0.0), 8)
		_sphere(root, 0.11, Vector3(sx, 3.70, -2.88), m_lamp, 14)
		var sc := OmniLight3D.new()
		sc.light_color = Color(1.0, 0.76, 0.40)
		sc.light_energy = 1.60
		sc.omni_range = 8.5
		sc.position = Vector3(sx, 3.55, -2.1)
		root.add_child(sc)

	return root


static func build_miskatonic_bay(cx: float, ztype: String, zone_idx: int) -> Node3D:
	if ztype in ["miskatonic_study", "miskatonic_orne", "miskatonic_lounge"]:
		return CampusRooms.build_room(GameState.campus_room)
	var root := Node3D.new()
	root.name = "MiskatonicBay_%s_%d" % [ztype, zone_idx]
	root.position = Vector3(cx, 0.0, 0.0)

	var is_catacombs := ztype == "miskatonic_catacombs"
	var is_calm := GameState.chapter == 0
	var brick_col := Color(0.11, 0.12, 0.13) if is_catacombs else Color(0.22, 0.12, 0.09)
	var trim_col := Color(0.16, 0.18, 0.17) if is_catacombs else Color(0.38, 0.32, 0.25)
	var wood_col := Color(0.10, 0.09, 0.08) if is_catacombs else Color(0.19, 0.11, 0.065)
	var walnut_col := Color(0.14, 0.08, 0.05)
	var floor_col := Color(0.09, 0.10, 0.10) if is_catacombs else Color(0.17, 0.115, 0.075)

	var m_brick := _make_mat(brick_col, 0.90, 0.04)
	var m_trim := _make_mat(trim_col, 0.84, 0.08)
	var m_wood := _make_mat(wood_col, 0.78, 0.08)
	var m_walnut := _make_mat(walnut_col, 0.74, 0.10)
	var m_floor := _make_mat(floor_col, 0.68, 0.10)
	var m_iron := _make_mat(Color(0.09, 0.085, 0.08), 0.50, 0.65)
	var m_brass := _make_mat(Color(0.80, 0.63, 0.30), 0.28, 0.80)
	var m_rug := _make_mat(Color(0.36, 0.09, 0.10), 0.94, 0.0)
	var m_rug_gold := _make_mat(Color(0.68, 0.52, 0.24), 0.85, 0.12)
	var m_velvet := _make_mat(Color(0.30, 0.08, 0.09), 0.92, 0.0)
	var m_emerald := _make_mat(Color(0.12, 0.52, 0.28), 0.22, 0.10, Color(0.18, 0.72, 0.36), 1.65)
	var m_glass := _make_mat(Color(0.16, 0.20, 0.28), 0.22, 0.15, Color(0.42, 0.36, 0.32) if is_calm else Color(0.24, 0.38, 0.52), 0.85 if is_calm else 0.72)
	var m_lamp := _make_mat(Color(1.0, 0.84, 0.48), 0.20, 0.10, Color(1.0, 0.78, 0.36), 2.8 if is_calm else 2.2)

	# Continuous oak corridor floor slab (y <= 0.0) & coffered walnut ceiling (y >= 5.1)
	_box(root, Vector3(16.6, 0.30, 5.4), Vector3(0.0, -0.15, -1.3), m_floor)
	_box(root, Vector3(16.6, 0.42, 5.4), Vector3(0.0, 5.45, -1.6), m_walnut)

	if not is_catacombs:
		# Cozy burgundy & gold woven Persian corridor runner (flat on floor, y <= 0.015)
		_box(root, Vector3(16.4, 0.014, 1.48), Vector3(0.0, 0.007, -0.15), m_rug)
		_box(root, Vector3(16.4, 0.016, 0.07), Vector3(0.0, 0.008, -0.82), m_rug_gold)
		_box(root, Vector3(16.4, 0.016, 0.07), Vector3(0.0, 0.008, 0.52), m_rug_gold)
		# Dark timber coffered ceiling beams & brass pendant chandeliers (high overhead, y >= 4.2)
		for bx_c in [-6.4, -2.1, 2.1, 6.4]:
			_box(root, Vector3(0.32, 0.36, 5.2), Vector3(bx_c, 5.12, -1.5), m_wood)
		for ch_x in [-4.25, 4.25]:
			_box(root, Vector3(0.05, 0.85, 0.05), Vector3(ch_x, 4.82, -1.05), m_iron)
			_box(root, Vector3(0.95, 0.09, 0.45), Vector3(ch_x, 4.38, -1.05), m_brass)
			for gx in [-0.36, 0.0, 0.36]:
				_box(root, Vector3(0.14, 0.22, 0.14), Vector3(ch_x + gx, 4.50, -1.05), m_lamp)

	# Warm Georgian brick / catacomb stone back wall & paneled walnut wainscoting (strictly behind z = -2.8)
	_box(root, Vector3(16.6, 5.6, 0.45), Vector3(0.0, 2.75, -3.55), m_brick)
	_box(root, Vector3(16.6, 1.45, 0.16), Vector3(0.0, 0.72, -3.26), m_wood)
	_box(root, Vector3(16.6, 0.14, 0.24), Vector3(0.0, 1.46, -3.20), m_walnut)
	_box(root, Vector3(16.6, 0.12, 0.22), Vector3(0.0, 0.08, -3.22), m_walnut)
	if not is_catacombs:
		for wp in [-6.0, -4.0, -2.0, 0.0, 2.0, 4.0, 6.0]:
			_box(root, Vector3(1.45, 0.92, 0.06), Vector3(wp, 0.76, -3.16), m_walnut)

	# Limestone & walnut Gothic pilasters with brass capitals
	for px in [-6.4, -2.1, 2.1, 6.4]:
		_box(root, Vector3(0.56, 5.4, 0.52), Vector3(px, 2.70, -3.10), m_trim if is_catacombs else m_walnut)
		_box(root, Vector3(0.74, 0.24, 0.64), Vector3(px, 4.95, -3.04), m_trim)
		if not is_catacombs:
			_box(root, Vector3(0.62, 0.08, 0.58), Vector3(px, 1.48, -3.06), m_brass)

	# Tall leaded Gothic campus windows with burgundy velvet drapes (or catacomb arches)
	if not is_catacombs:
		for wx in [-4.25, 0.0, 4.25]:
			_box(root, Vector3(2.15, 2.65, 0.10), Vector3(wx, 3.15, -3.30), m_glass)
			_box(root, Vector3(2.38, 0.18, 0.22), Vector3(wx, 1.80, -3.22), m_trim)
			_box(root, Vector3(2.42, 0.22, 0.24), Vector3(wx, 4.52, -3.20), m_wood)
			# Leaded mullions
			_box(root, Vector3(0.07, 2.65, 0.14), Vector3(wx, 3.15, -3.22), m_iron)
			_box(root, Vector3(0.07, 2.65, 0.14), Vector3(wx - 0.54, 3.15, -3.22), m_iron)
			_box(root, Vector3(0.07, 2.65, 0.14), Vector3(wx + 0.54, 3.15, -3.22), m_iron)
			_box(root, Vector3(2.15, 0.07, 0.14), Vector3(wx, 3.15, -3.22), m_iron)
			_box(root, Vector3(2.15, 0.07, 0.14), Vector3(wx, 3.85, -3.22), m_iron)
			# Burgundy velvet window drapes framing each Gothic window
			_box(root, Vector3(0.28, 2.86, 0.22), Vector3(wx - 1.06, 3.12, -3.14), m_velvet)
			_box(root, Vector3(0.28, 2.86, 0.22), Vector3(wx + 1.06, 3.12, -3.14), m_velvet)
			# Brass curtain rod
			_box(root, Vector3(2.58, 0.06, 0.06), Vector3(wx, 4.58, -3.05), m_brass)
	else:
		var m_well := _make_mat(Color(0.08, 0.24, 0.26), 0.4, 0.2, Color(0.18, 0.64, 0.72), 1.35)
		for wx in [-4.25, 0.0, 4.25]:
			_box(root, Vector3(2.4, 3.0, 0.18), Vector3(wx, 2.6, -3.28), m_iron)
		_box(root, Vector3(3.4, 0.18, 1.2), Vector3(3.6, 0.02, -2.55), m_well)

	# Colorful Dark Academia book-spine palette
	var book_mats: Array[StandardMaterial3D] = [
		_make_mat(Color(0.46, 0.11, 0.10), 0.82, 0.05), # oxblood
		_make_mat(Color(0.12, 0.26, 0.16), 0.84, 0.05), # forest green
		_make_mat(Color(0.13, 0.18, 0.30), 0.84, 0.05), # midnight navy
		_make_mat(Color(0.58, 0.42, 0.18), 0.76, 0.14), # antique ochre-gold
		_make_mat(Color(0.32, 0.20, 0.12), 0.85, 0.04), # aged calfskin
	]

	# Zone-specific Dark Academia set-dressing (strictly at z <= -2.35)
	if ztype == "miskatonic_library":
		# Tall mahogany bookstacks packed with colorful leather-bound volumes
		for bi in range(4):
			var bx: float = [-5.2, -1.2, 2.8, 5.4][bi]
			_box(root, Vector3(1.58, 4.25, 0.56), Vector3(bx, 2.12, -2.85), m_wood)
			_box(root, Vector3(1.68, 0.14, 0.62), Vector3(bx, 4.26, -2.84), m_walnut)
			for si in range(5):
				var sy: float = [0.75, 1.55, 2.35, 3.15, 3.85][si]
				_box(root, Vector3(1.44, 0.07, 0.58), Vector3(bx, sy, -2.82), m_walnut)
				# Row of varied leather-bound book spines
				for k in range(5):
					var bmat: StandardMaterial3D = book_mats[(bi * 3 + si * 2 + k) % book_mats.size()]
					var bh := 0.34 + float((k + si) % 3) * 0.06
					_box(root, Vector3(0.22, bh, 0.36), Vector3(bx - 0.52 + float(k) * 0.26, sy + 0.04 + bh * 0.5, -2.72), bmat)
	elif ztype == "miskatonic_geology":
		# Antique mahogany museum display vitrines with dark velvet backing, brass trim & miniature curios
		var m_portrait := _make_mat(Color(0.18, 0.14, 0.10), 0.80, 0.05)
		var m_baize := _make_mat(Color(0.08, 0.16, 0.11), 0.94, 0.0)
		var m_relic_stone := _make_mat(Color(0.46, 0.43, 0.38), 0.86, 0.06)
		var m_relic_jar := _make_mat(Color(0.54, 0.36, 0.18), 0.35, 0.20)
		for cx_b in [-3.8, 0.8, 4.8]:
			_box(root, Vector3(2.1, 1.78, 0.62), Vector3(cx_b, 0.89, -2.85), m_wood)
			# Recessed dark forest-green velvet vitrine backing (no glowing screen)
			_box(root, Vector3(1.86, 0.82, 0.12), Vector3(cx_b, 1.26, -2.58), m_baize)
			_box(root, Vector3(1.94, 0.06, 0.16), Vector3(cx_b, 1.68, -2.54), m_brass)
			_box(root, Vector3(1.94, 0.06, 0.16), Vector3(cx_b, 0.85, -2.54), m_brass)
			_box(root, Vector3(1.86, 0.05, 0.18), Vector3(cx_b, 1.24, -2.54), m_walnut)
			# Miniature curios inside the vitrine
			_box(root, Vector3(0.24, 0.26, 0.16), Vector3(cx_b - 0.52, 1.40, -2.52), m_relic_stone)
			_box(root, Vector3(0.20, 0.22, 0.16), Vector3(cx_b + 0.02, 1.38, -2.52), m_brass)
			_box(root, Vector3(0.22, 0.24, 0.16), Vector3(cx_b + 0.52, 1.39, -2.52), m_relic_jar)
			# Emerald-glass banker's lamp atop the cabinet
			_box(root, Vector3(0.14, 0.22, 0.14), Vector3(cx_b + 0.62, 1.89, -2.78), m_brass)
			_box(root, Vector3(0.28, 0.14, 0.18), Vector3(cx_b + 0.62, 2.04, -2.76), m_emerald)
		# Framed gilt-brass oil portraits between pilasters
		for ptx in [-2.1, 2.1]:
			_box(root, Vector3(0.92, 1.18, 0.08), Vector3(ptx, 2.85, -2.80), m_brass)
			_box(root, Vector3(0.76, 1.02, 0.09), Vector3(ptx, 2.85, -2.78), m_portrait)
	elif ztype == "miskatonic_physics":
		# Tillinghast brass coils, walnut lab benches & violet quartz resonators
		var m_uv := _make_mat(Color(0.62, 0.36, 0.96), 0.2, 0.2, Color(0.62, 0.36, 0.96), 2.1)
		for rx in [-3.6, 1.6, 5.0]:
			_box(root, Vector3(0.55, 0.92, 0.55), Vector3(rx, 0.46, -2.85), m_wood)
			_box(root, Vector3(0.40, 1.55, 0.40), Vector3(rx, 1.68, -2.85), m_brass)
			_box(root, Vector3(0.30, 0.30, 0.30), Vector3(rx, 2.62, -2.85), m_uv, Vector3(0.0, 45.0, 45.0))
	elif ztype == "miskatonic_folklore":
		# Cozy Faculty reading tables, emerald banker's lamps, brass phonographs & tufted oxblood leather armchairs
		var m_oxblood := _make_mat(Color(0.32, 0.09, 0.08), 0.62, 0.08)
		for fx in [-4.0, 0.4, 4.4]:
			_box(root, Vector3(1.85, 0.92, 0.68), Vector3(fx, 0.46, -2.82), m_wood)
			_box(root, Vector3(0.30, 0.14, 0.18), Vector3(fx - 0.55, 1.12, -2.74), m_emerald)
			_box(root, Vector3(0.12, 0.18, 0.12), Vector3(fx - 0.55, 1.00, -2.74), m_brass)
			_box(root, Vector3(0.34, 0.30, 0.34), Vector3(fx + 0.35, 1.08, -2.76), m_brass)
		# Tufted oxblood leather wingback armchairs tucked beside the tables (z = -2.60)
		for ax in [-2.1, 2.3]:
			_box(root, Vector3(0.86, 0.44, 0.72), Vector3(ax, 0.26, -2.65), m_oxblood)
			_box(root, Vector3(0.86, 0.92, 0.22), Vector3(ax, 0.76, -2.92), m_oxblood)
			_box(root, Vector3(0.16, 0.58, 0.68), Vector3(ax - 0.36, 0.44, -2.65), m_oxblood)
			_box(root, Vector3(0.16, 0.58, 0.68), Vector3(ax + 0.36, 0.44, -2.65), m_oxblood)

	# Warm amber brass gas/electric wall sconces casting rich cozy pools of light
	for sx in [-4.25, 0.0, 4.25]:
		if is_catacombs and sx == 0.0:
			continue
		_box(root, Vector3(0.16, 0.42, 0.22), Vector3(sx, 3.65, -3.02), m_iron)
		_box(root, Vector3(0.24, 0.28, 0.24), Vector3(sx, 3.92, -2.92), m_lamp)
		var sconce := OmniLight3D.new()
		sconce.light_color = Color(0.38, 0.78, 0.84) if is_catacombs else Color(1.0, 0.74, 0.38)
		sconce.light_energy = 1.15 if is_catacombs else (2.15 if is_calm else 1.45)
		sconce.omni_range = 10.5 if is_calm else 8.5
		sconce.position = Vector3(sx, 3.65, -2.1)
		root.add_child(sconce)

	return root


static func build_arkham_skyline() -> Node3D:
	var root := Node3D.new()
	root.name = "ArkhamParallaxSkyline"
	var m_sil := _make_mat(Color(0.045, 0.055, 0.075), 0.95, 0.0)
	var m_lit := _make_mat(Color(0.86, 0.68, 0.34), 0.3, 0.0, Color(0.86, 0.68, 0.34), 1.4)
	for i in range(9):
		var bx := -14.0 + float(i) * 11.5
		var bh := 7.5 + float((i * 5) % 4) * 2.4
		_box(root, Vector3(6.8, bh, 1.4), Vector3(bx, bh * 0.5 - 1.0, -24.0), m_sil)
		if i % 2 == 0:
			# Belfry / gambrel steeple silhouette
			_box(root, Vector3(1.8, 4.4, 1.2), Vector3(bx, bh + 1.1, -23.8), m_sil)
			_box(root, Vector3(0.45, 0.75, 0.2), Vector3(bx, bh - 1.5, -23.1), m_lit)
	return root


static func build_campus_props(parent: Node3D, fungal_nodes_out: Array[Node3D]) -> void:
	# Chapter 0's rooms are furnished whole by CampusRooms from the sculpted Blender set
	if GameState.chapter == 0:
		return
	# 1. Special Collections Curio Cabinet (mahogany + brass glass case, behind walking lane)
	for h in GameState.hotspots:
		var hk := String(h.get("kind", ""))
		var hx := float(h.get("x", 0.0))
		var hy := float(h.get("y", 0.0))
		if hk == "museum_cabinet":
			var cab := Node3D.new()
			cab.name = "Prop_MuseumCabinet"
			cab.position = Vector3(hx, hy, -1.65)
			var m_wood := _make_mat(Color(0.20, 0.11, 0.07), 0.58, 0.06, Color.BLACK, 0.0, true)
			var m_walnut := _make_mat(Color(0.14, 0.08, 0.05), 0.54, 0.08, Color.BLACK, 0.0, true)
			var m_brass := _make_mat(Color(0.84, 0.67, 0.32), 0.24, 0.86)
			var m_baize := _make_mat(Color(0.08, 0.18, 0.12), 0.94, 0.0)
			var m_stone := _make_mat(Color(0.42, 0.40, 0.36), 0.84, 0.06)
			var m_amber := _make_mat(Color(0.68, 0.40, 0.14), 0.24, 0.12)
			var m_folio := _make_mat(Color(0.46, 0.11, 0.10), 0.78, 0.04)
			var m_scroll := _make_mat(Color(0.84, 0.78, 0.62), 0.88, 0.0)
			var m_wax := _make_mat(Color(0.66, 0.12, 0.10), 0.45, 0.04)
			# Turned bun feet + wood-grained mahogany cabinet body & molded cornice
			for fx_c in [-0.66, 0.66]:
				_cyl(cab, 0.06, 0.04, 0.10, Vector3(fx_c, 0.05, 0.20), m_walnut, Vector3.ZERO, 10)
				_cyl(cab, 0.06, 0.04, 0.10, Vector3(fx_c, 0.05, -0.20), m_walnut, Vector3.ZERO, 10)
			_box(cab, Vector3(1.58, 2.00, 0.58), Vector3(0.0, 1.10, 0.0), m_wood)
			_box(cab, Vector3(1.70, 0.12, 0.66), Vector3(0.0, 2.14, 0.0), m_walnut)
			_box(cab, Vector3(1.64, 0.05, 0.62), Vector3(0.0, 2.06, 0.0), m_brass)
			# Lower cabinet paneled doors with brass knobs
			_box(cab, Vector3(0.58, 0.44, 0.06), Vector3(-0.34, 0.40, 0.28), m_walnut)
			_box(cab, Vector3(0.58, 0.44, 0.06), Vector3(0.34, 0.40, 0.28), m_walnut)
			_sphere(cab, 0.025, Vector3(-0.10, 0.42, 0.32), m_brass, 8)
			_sphere(cab, 0.025, Vector3(0.10, 0.42, 0.32), m_brass, 8)
			# Recessed forest-green velvet curio bay with brass frame & two walnut shelves
			_box(cab, Vector3(1.30, 1.18, 0.10), Vector3(0.0, 1.34, 0.26), m_baize)
			_box(cab, Vector3(1.36, 0.045, 0.14), Vector3(0.0, 1.94, 0.28), m_brass)
			_box(cab, Vector3(1.36, 0.045, 0.14), Vector3(0.0, 0.74, 0.28), m_brass)
			_box(cab, Vector3(0.045, 1.24, 0.14), Vector3(-0.66, 1.34, 0.28), m_brass)
			_box(cab, Vector3(0.045, 1.24, 0.14), Vector3(0.66, 1.34, 0.28), m_brass)
			_box(cab, Vector3(1.28, 0.045, 0.16), Vector3(0.0, 1.32, 0.28), m_walnut)
			# Sculpted 3D curios: brass astrolabe, basalt star-fossil, amber specimen jar, wax-sealed scroll & rare folio
			_torus(cab, 0.09, 0.11, Vector3(-0.38, 1.50, 0.31), m_brass, Vector3(15.0, 0.0, 0.0))
			_cyl(cab, 0.03, 0.05, 0.08, Vector3(-0.38, 1.38, 0.31), m_brass, Vector3.ZERO, 10)
			_box(cab, Vector3(0.20, 0.24, 0.08), Vector3(0.02, 1.48, 0.31), m_stone, Vector3(0.0, 0.0, 18.0))
			_cyl(cab, 0.065, 0.065, 0.18, Vector3(0.40, 1.45, 0.31), m_amber, Vector3.ZERO, 12)
			_cyl(cab, 0.04, 0.04, 0.04, Vector3(0.40, 1.56, 0.31), m_walnut, Vector3.ZERO, 10)
			_cyl(cab, 0.04, 0.04, 0.34, Vector3(-0.28, 0.82, 0.31), m_scroll, Vector3(0.0, 0.0, 90.0), 10)
			_sphere(cab, 0.03, Vector3(-0.28, 0.85, 0.35), m_wax, 8)
			_box(cab, Vector3(0.26, 0.07, 0.18), Vector3(0.28, 0.81, 0.30), m_folio)
			_box(cab, Vector3(0.22, 0.06, 0.16), Vector3(0.28, 0.88, 0.30), m_brass, Vector3(0.0, 14.0, 0.0))
			var cl := OmniLight3D.new()
			cl.light_color = Color(0.98, 0.80, 0.44)
			cl.light_energy = 1.35
			cl.omni_range = 4.6
			cl.position = Vector3(0.0, 1.65, 0.65)
			cab.add_child(cl)
			parent.add_child(cab)
		elif hk == "casebook_desk":
			var desk := Node3D.new()
			desk.name = "Prop_CasebookDesk"
			desk.position = Vector3(hx, hy, -1.70)
			var m_wood := _make_mat(Color(0.22, 0.13, 0.08), 0.56, 0.06, Color.BLACK, 0.0, true)
			var m_walnut := _make_mat(Color(0.145, 0.085, 0.050), 0.52, 0.08, Color.BLACK, 0.0, true)
			var m_brass := _make_mat(Color(0.84, 0.67, 0.32), 0.24, 0.86)
			var m_emerald := _make_mat(Color(0.12, 0.54, 0.28), 0.18, 0.08, Color(0.20, 0.72, 0.36), 1.60)
			var m_paper := _make_tex_mat(StudyTextures.get_parchment_text_albedo(), 0.88, 0.0)
			var m_blotter := _make_mat(Color(0.08, 0.18, 0.12), 0.88, 0.0)
			var m_book1 := _make_mat(Color(0.46, 0.11, 0.10), 0.78, 0.04)
			var m_book2 := _make_mat(Color(0.14, 0.26, 0.17), 0.78, 0.04)
			var m_ink := _make_mat(Color(0.06, 0.07, 0.09), 0.18, 0.20)
			var m_quill := _make_mat(Color(0.92, 0.88, 0.80), 0.72, 0.0)
			# Carved walnut swivel chair tucked behind desk
			_box(desk, Vector3(0.56, 0.10, 0.52), Vector3(-0.04, 0.52, -0.58), m_walnut)
			_box(desk, Vector3(0.54, 0.62, 0.09), Vector3(-0.04, 0.88, -0.80), m_walnut)
			_cyl(desk, 0.04, 0.05, 0.44, Vector3(-0.04, 0.24, -0.58), m_walnut, Vector3.ZERO, 10)
			# Carved pedestal oak desk (top slab + left/right drawer pedestals + knee-well)
			_box(desk, Vector3(1.70, 0.09, 0.80), Vector3(0.0, 0.84, 0.0), m_walnut)
			_box(desk, Vector3(0.46, 0.80, 0.70), Vector3(-0.54, 0.40, 0.0), m_wood)
			_box(desk, Vector3(0.46, 0.80, 0.70), Vector3(0.54, 0.40, 0.0), m_wood)
			_box(desk, Vector3(0.66, 0.66, 0.10), Vector3(0.0, 0.46, -0.26), m_walnut)
			for dy in [0.22, 0.46, 0.68]:
				_box(desk, Vector3(0.14, 0.03, 0.04), Vector3(-0.54, dy, 0.36), m_brass)
				_box(desk, Vector3(0.14, 0.03, 0.04), Vector3(0.54, dy, 0.36), m_brass)
			# Green leather desk blotter, textured open Casebook, brass inkwell & quill pen
			_box(desk, Vector3(0.70, 0.012, 0.44), Vector3(-0.04, 0.89, 0.06), m_blotter)
			_box(desk, Vector3(0.46, 0.025, 0.30), Vector3(-0.04, 0.91, 0.06), m_paper)
			_cyl(desk, 0.035, 0.04, 0.06, Vector3(0.28, 0.92, 0.02), m_ink, Vector3.ZERO, 10)
			_cyl(desk, 0.008, 0.005, 0.22, Vector3(0.30, 1.02, 0.02), m_quill, Vector3(0.0, 0.0, -24.0), 8)
			# Stacked leather books on left side of desk
			_box(desk, Vector3(0.28, 0.08, 0.22), Vector3(-0.56, 0.92, -0.04), m_book1)
			_box(desk, Vector3(0.24, 0.07, 0.20), Vector3(-0.54, 0.99, -0.02), m_book2, Vector3(0.0, 12.0, 0.0))
			# Turned brass & rounded emerald-glass banker's lamp
			_cyl(desk, 0.08, 0.10, 0.04, Vector3(0.54, 0.90, -0.04), m_brass)
			_cyl(desk, 0.02, 0.025, 0.24, Vector3(0.54, 1.04, -0.04), m_brass)
			_cyl(desk, 0.085, 0.085, 0.28, Vector3(0.54, 1.18, -0.02), m_emerald, Vector3(0.0, 0.0, 90.0), 14)
			var dl := OmniLight3D.new()
			dl.light_color = Color(0.98, 0.82, 0.48)
			dl.light_energy = 1.65
			dl.omni_range = 5.4
			dl.position = Vector3(0.54, 1.38, 0.45)
			desk.add_child(dl)
			parent.add_child(desk)
		elif hk == "lead_antarctica":
			var tele := Node3D.new()
			tele.name = "Prop_LakeTelegram"
			tele.position = Vector3(hx, hy, -1.70)
			var m_wood := _make_mat(Color(0.19, 0.115, 0.07), 0.56, 0.06, Color.BLACK, 0.0, true)
			var m_walnut := _make_mat(Color(0.13, 0.075, 0.045), 0.52, 0.08, Color.BLACK, 0.0, true)
			var m_brass := _make_mat(Color(0.84, 0.67, 0.32), 0.24, 0.86)
			var m_bakelite := _make_mat(Color(0.08, 0.075, 0.07), 0.26, 0.18)
			var m_dial := _make_mat(Color(0.96, 0.78, 0.42), 0.20, 0.05, Color(0.96, 0.72, 0.30), 1.65)
			var m_paper := _make_tex_mat(StudyTextures.get_parchment_text_albedo(), 0.88, 0.0)
			# Open 4-legged turned mahogany side table with lower shelf & dossier stack
			_box(tele, Vector3(1.18, 0.07, 0.66), Vector3(0.0, 0.84, 0.0), m_walnut)
			_box(tele, Vector3(1.06, 0.05, 0.56), Vector3(0.0, 0.26, 0.0), m_wood)
			for lx_t in [-0.50, 0.50]:
				for lz_t in [-0.25, 0.25]:
					_cyl(tele, 0.032, 0.024, 0.82, Vector3(lx_t, 0.41, lz_t), m_walnut, Vector3.ZERO, 10)
			_box(tele, Vector3(0.42, 0.09, 0.30), Vector3(-0.18, 0.33, 0.0), m_paper)
			# 1931 Walnut & Brass Shortwave Receiver + Vacuum-Tube Tuning Dial + Telegraph Key
			_box(tele, Vector3(0.56, 0.32, 0.32), Vector3(-0.18, 1.03, -0.06), m_wood)
			_box(tele, Vector3(0.48, 0.24, 0.04), Vector3(-0.18, 1.03, 0.10), m_bakelite)
			_cyl(tele, 0.055, 0.055, 0.03, Vector3(-0.18, 1.07, 0.12), m_dial, Vector3(90.0, 0.0, 0.0), 14)
			for kx in [-0.34, -0.02]:
				_cyl(tele, 0.026, 0.030, 0.04, Vector3(kx, 0.98, 0.13), m_brass, Vector3(90.0, 0.0, 0.0), 10)
			# Brass telegraph tapping key & Western Union telegram sheet on right
			_box(tele, Vector3(0.18, 0.03, 0.10), Vector3(0.32, 0.89, -0.10), m_brass)
			_cyl(tele, 0.025, 0.025, 0.04, Vector3(0.36, 0.92, -0.10), m_bakelite, Vector3.ZERO, 10)
			_box(tele, Vector3(0.32, 0.014, 0.24), Vector3(0.30, 0.885, 0.12), m_paper, Vector3(0.0, -8.0, 0.0))
			var tl2 := OmniLight3D.new()
			tl2.light_color = Color(0.98, 0.78, 0.44)
			tl2.light_energy = 1.25
			tl2.omni_range = 4.2
			tl2.position = Vector3(-0.10, 1.32, 0.45)
			tele.add_child(tl2)
			parent.add_child(tele)
		elif hk == "lead_arkham_blackout":
			var crate := Node3D.new()
			crate.name = "Prop_HummingCrate"
			crate.position = Vector3(hx, hy, -1.75)
			var m_crate := _make_tex_mat(StudyTextures.get_crate_wood_albedo(), 0.84, 0.04)
			var m_batten := _make_mat(Color(0.20, 0.13, 0.075), 0.82, 0.05, Color.BLACK, 0.0, true)
			var m_iron := _make_mat(Color(0.11, 0.11, 0.12), 0.44, 0.76)
			var m_brass := _make_mat(Color(0.80, 0.64, 0.30), 0.28, 0.82)
			var m_rope := _make_mat(Color(0.60, 0.50, 0.32), 0.92, 0.0)
			var m_seam := _make_mat(Color(0.46, 0.34, 0.88), 0.22, 0.10, Color(0.56, 0.42, 0.96), 1.85)
			# Slatted Ross Island expedition crate body + lid + subtle narrow recessed glow seam
			_box(crate, Vector3(1.12, 0.76, 0.82), Vector3(0.0, 0.38, 0.0), m_crate)
			_box(crate, Vector3(1.10, 0.035, 0.80), Vector3(0.0, 0.775, 0.0), m_seam)
			_box(crate, Vector3(1.16, 0.18, 0.86), Vector3(0.0, 0.88, 0.0), m_crate)
			# Wooden corner reinforcement battens & iron strapping
			for bx_c in [-0.55, 0.55]:
				_box(crate, Vector3(0.09, 0.98, 0.88), Vector3(bx_c, 0.49, 0.0), m_batten)
				_box(crate, Vector3(0.11, 0.12, 0.90), Vector3(bx_c, 0.08, 0.0), m_iron)
				_box(crate, Vector3(0.11, 0.12, 0.90), Vector3(bx_c, 0.91, 0.0), m_iron)
			# Brass hasp & padlock on front center + coiled hemp rope resting on crate lid
			_box(crate, Vector3(0.12, 0.20, 0.05), Vector3(0.0, 0.74, 0.43), m_brass)
			_torus(crate, 0.10, 0.16, Vector3(0.24, 1.00, 0.04), m_rope, Vector3(90.0, 0.0, 0.0))
			var cl2 := OmniLight3D.new()
			cl2.light_color = Color(0.68, 0.52, 0.94)
			cl2.light_energy = 1.05
			cl2.omni_range = 3.8
			cl2.position = Vector3(0.0, 1.15, 0.50)
			crate.add_child(cl2)
			parent.add_child(crate)
		elif hk in ["campus_lore_orne", "campus_lore_wilmarth"]:
			var lect := Node3D.new()
			lect.name = "Prop_CampusLore"
			lect.position = Vector3(hx, hy, -1.68)
			var m_wood := _make_mat(Color(0.20, 0.12, 0.07), 0.58, 0.06, Color.BLACK, 0.0, true)
			var m_walnut := _make_mat(Color(0.14, 0.08, 0.05), 0.54, 0.08, Color.BLACK, 0.0, true)
			var m_cover := _make_mat(Color(0.42, 0.10, 0.09), 0.76, 0.05)
			var m_page := _make_tex_mat(StudyTextures.get_parchment_text_albedo(), 0.88, 0.0)
			var m_ribbon := _make_mat(Color(0.68, 0.12, 0.12), 0.80, 0.0)
			# Turned walnut pedestal & stepped base + angled book-rest with lip
			_box(lect, Vector3(0.58, 0.08, 0.46), Vector3(0.0, 0.04, 0.0), m_walnut)
			_cyl(lect, 0.055, 0.085, 0.88, Vector3(0.0, 0.50, 0.0), m_wood, Vector3.ZERO, 12)
			_box(lect, Vector3(0.72, 0.06, 0.50), Vector3(0.0, 0.98, 0.0), m_walnut, Vector3(20.0, 0.0, 0.0))
			_box(lect, Vector3(0.72, 0.05, 0.04), Vector3(0.0, 0.90, 0.23), m_walnut)
			# Two-page open leather-bound antique folio with silk ribbon bookmark
			_box(lect, Vector3(0.58, 0.03, 0.38), Vector3(0.0, 1.03, 0.01), m_cover, Vector3(20.0, 0.0, 0.0))
			_box(lect, Vector3(0.26, 0.04, 0.34), Vector3(-0.14, 1.055, 0.02), m_page, Vector3(20.0, 0.0, 4.0))
			_box(lect, Vector3(0.26, 0.04, 0.34), Vector3(0.14, 1.055, 0.02), m_page, Vector3(20.0, 0.0, -4.0))
			_box(lect, Vector3(0.025, 0.18, 0.02), Vector3(0.04, 0.94, 0.22), m_ribbon)
			parent.add_child(lect)
		elif hk == "campus_gate" and GameState.chapter != 0:
			var gate := Node3D.new()
			gate.name = "Prop_CampusGate"
			gate.position = Vector3(hx, hy, -1.80)
			var m_stone := _make_mat(Color(0.34, 0.32, 0.28), 0.88, 0.06)
			var m_iron := _make_mat(Color(0.08, 0.09, 0.11), 0.50, 0.68)
			var m_lamp := _make_mat(Color(0.96, 0.78, 0.42), 0.24, 0.10, Color(0.96, 0.76, 0.36), 2.2)
			for px in [-1.25, 1.25]:
				_box(gate, Vector3(0.46, 3.20, 0.46), Vector3(px, 1.60, 0.0), m_stone)
				_box(gate, Vector3(0.28, 0.32, 0.28), Vector3(px, 3.38, 0.0), m_lamp)
			_box(gate, Vector3(2.96, 0.22, 0.26), Vector3(0.0, 3.05, 0.0), m_iron)
			for bx in [-0.75, -0.35, 0.35, 0.75]:
				_box(gate, Vector3(0.07, 2.85, 0.08), Vector3(bx, 1.45, 0.0), m_iron)
			var gl := OmniLight3D.new()
			gl.light_color = Color(0.95, 0.76, 0.42)
			gl.light_energy = 1.6
			gl.omni_range = 6.2
			gl.position = Vector3(0.0, 3.15, 0.6)
			gate.add_child(gl)
			parent.add_child(gate)
		elif hk == "campus_faculty_hearth":
			var hearth := Node3D.new()
			hearth.name = "Prop_FacultyHearth"
			hearth.position = Vector3(hx, hy, -1.95)
			var m_brick := _make_tex_mat(StudyTextures.get_brick_albedo(), 0.90, 0.02, Vector3(0.85, 0.85, 0.85), true)
			var m_stone := _make_mat(Color(0.32, 0.29, 0.25), 0.86, 0.04)
			var m_mantel := _make_mat(Color(0.16, 0.095, 0.058), 0.54, 0.08, Color.BLACK, 0.0, true)
			var m_soot := _make_mat(Color(0.04, 0.035, 0.035), 0.96, 0.0)
			var m_iron := _make_mat(Color(0.09, 0.085, 0.085), 0.42, 0.74)
			var m_log := _make_mat(Color(0.16, 0.09, 0.05), 0.92, 0.0, Color.BLACK, 0.0, true)
			var m_ember := _make_mat(Color(0.90, 0.32, 0.06), 0.42, 0.0, Color(0.96, 0.38, 0.08), 1.45)
			var m_flame := _make_mat(Color(1.0, 0.74, 0.24), 0.20, 0.0, Color(1.0, 0.66, 0.16), 2.2)
			var m_brass := _make_mat(Color(0.84, 0.67, 0.32), 0.24, 0.86)
			var m_wax := _make_mat(Color(0.92, 0.88, 0.78), 0.75, 0.0)
			var m_clock := _make_tex_mat(StudyTextures.get_clock_face_albedo(), 0.70, 0.04)
			# Limestone hearth apron + textured brick chimney breast + carved mahogany mantle & corbels
			_box(hearth, Vector3(2.44, 0.07, 1.02), Vector3(0.0, 0.035, 0.18), m_stone)
			_box(hearth, Vector3(2.16, 2.24, 0.64), Vector3(0.0, 1.12, 0.0), m_brick)
			_box(hearth, Vector3(2.38, 0.16, 0.76), Vector3(0.0, 2.28, 0.06), m_mantel)
			_box(hearth, Vector3(2.26, 0.12, 0.70), Vector3(0.0, 2.16, 0.04), m_mantel)
			for corb_x in [-0.96, 0.96]:
				_box(hearth, Vector3(0.18, 2.08, 0.12), Vector3(corb_x, 1.06, 0.34), m_mantel)
			# Brass mantel clock & twin turned brass candlesticks with warm candle tips
			_box(hearth, Vector3(0.42, 0.26, 0.16), Vector3(0.0, 2.49, 0.14), m_mantel)
			_cyl(hearth, 0.09, 0.09, 0.03, Vector3(0.0, 2.50, 0.22), m_brass, Vector3(90.0, 0.0, 0.0), 16)
			_box(hearth, Vector3(0.14, 0.14, 0.02), Vector3(0.0, 2.50, 0.235), m_clock)
			for cx_c in [-0.82, 0.82]:
				_cyl(hearth, 0.03, 0.06, 0.24, Vector3(cx_c, 2.48, 0.14), m_brass, Vector3.ZERO, 12)
				_cyl(hearth, 0.022, 0.022, 0.12, Vector3(cx_c, 2.66, 0.14), m_wax, Vector3.ZERO, 10)
				_sphere(hearth, 0.026, Vector3(cx_c, 2.75, 0.14), m_flame, 8)
			# Recessed soot firebox, brass fender rail, iron grate bars, crossed birch logs & layered fire
			_box(hearth, Vector3(1.22, 0.90, 0.16), Vector3(0.0, 0.50, 0.26), m_soot)
			_box(hearth, Vector3(1.42, 0.05, 0.05), Vector3(0.0, 0.14, 0.62), m_brass)
			for gx_f in [-0.42, -0.21, 0.0, 0.21, 0.42]:
				_cyl(hearth, 0.012, 0.012, 0.30, Vector3(gx_f, 0.22, 0.38), m_iron, Vector3.ZERO, 8)
			_box(hearth, Vector3(0.88, 0.10, 0.16), Vector3(0.0, 0.15, 0.32), m_ember)
			_cyl(hearth, 0.065, 0.07, 0.78, Vector3(-0.08, 0.25, 0.34), m_log, Vector3(0.0, 14.0, 78.0), 12)
			_cyl(hearth, 0.065, 0.07, 0.76, Vector3(0.10, 0.27, 0.34), m_log, Vector3(0.0, -16.0, -76.0), 12)
			_cyl(hearth, 0.02, 0.12, 0.34, Vector3(0.0, 0.42, 0.34), m_flame, Vector3.ZERO, 10)
			_cyl(hearth, 0.015, 0.08, 0.26, Vector3(-0.14, 0.37, 0.35), m_ember, Vector3(0.0, 0.0, 12.0), 10)
			_cyl(hearth, 0.015, 0.08, 0.26, Vector3(0.14, 0.36, 0.35), m_ember, Vector3(0.0, 0.0, -14.0), 10)
			var hl := OmniLight3D.new()
			hl.light_color = Color(0.98, 0.58, 0.22)
			hl.light_energy = 2.05
			hl.omni_range = 6.8
			hl.position = Vector3(0.0, 0.85, 0.75)
			hearth.add_child(hl)
			parent.add_child(hearth)
		elif hk == "campus_noticeboard":
			var board := Node3D.new()
			board.name = "Prop_CampusNoticeboard"
			board.position = Vector3(hx, hy, -1.82)
			var m_wood := _make_mat(Color(0.18, 0.105, 0.062), 0.58, 0.06, Color.BLACK, 0.0, true)
			var m_brass := _make_mat(Color(0.84, 0.67, 0.32), 0.24, 0.86)
			var m_cork := _make_tex_mat(StudyTextures.get_cork_albedo(), 0.94, 0.0, Vector3(1.5, 1.5, 1.0))
			var m_paper := _make_tex_mat(StudyTextures.get_parchment_text_albedo(), 0.90, 0.0)
			_box(board, Vector3(1.88, 1.34, 0.14), Vector3(0.0, 1.55, 0.0), m_wood)
			_box(board, Vector3(1.68, 1.14, 0.16), Vector3(0.0, 1.55, 0.02), m_cork)
			# Brass corner brackets
			for cx_b in [-0.88, 0.88]:
				for cy_b in [0.94, 2.16]:
					_box(board, Vector3(0.12, 0.12, 0.16), Vector3(cx_b, cy_b, 0.01), m_brass)
			# 5 varied slightly angled parchment notices with brass thumbtacks (non-emissive)
			var notices := [
				[Vector3(-0.52, 1.76, 0.11), Vector3(0.36, 0.44, 0.015), -3.0],
				[Vector3(0.0, 1.72, 0.11), Vector3(0.42, 0.48, 0.015), 2.0],
				[Vector3(0.54, 1.76, 0.11), Vector3(0.34, 0.42, 0.015), -4.0],
				[Vector3(-0.34, 1.24, 0.11), Vector3(0.38, 0.34, 0.015), 4.0],
				[Vector3(0.36, 1.24, 0.11), Vector3(0.40, 0.34, 0.015), -2.5],
			]
			for n in notices:
				var p: Vector3 = n[0]
				var s: Vector3 = n[1]
				var r: float = n[2]
				_box(board, s, p, m_paper, Vector3(0.0, 0.0, r))
				_sphere(board, 0.022, Vector3(p.x, p.y + s.y * 0.42, p.z + 0.018), m_brass, 8)
			parent.add_child(board)
		elif hk == "campus_lead_gilman":
			var chalk := Node3D.new()
			chalk.name = "Prop_GilmanChalkboard"
			chalk.position = Vector3(hx, hy, -1.82)
			var m_slate := _make_mat(Color(0.08, 0.11, 0.12), 0.90, 0.04)
			var m_frame := _make_mat(Color(0.22, 0.14, 0.08), 0.78, 0.08)
			var m_chalk := _make_mat(Color(0.76, 0.56, 0.98), 0.30, 0.0, Color(0.72, 0.46, 0.98), 1.65)
			_box(chalk, Vector3(2.10, 1.40, 0.14), Vector3(0.0, 1.50, 0.0), m_frame)
			_box(chalk, Vector3(1.92, 1.22, 0.16), Vector3(0.0, 1.50, 0.02), m_slate)
			_box(chalk, Vector3(0.68, 0.06, 0.04), Vector3(-0.22, 1.62, 0.11), m_chalk, Vector3(0.0, 0.0, 37.0))
			_box(chalk, Vector3(0.68, 0.06, 0.04), Vector3(0.26, 1.42, 0.11), m_chalk, Vector3(0.0, 0.0, -37.0))
			parent.add_child(chalk)
		elif hk == "campus_darkroom":
			var dark := Node3D.new()
			dark.name = "Prop_DarkroomLoft"
			dark.position = Vector3(hx, hy, -1.72)
			var m_wood := _make_mat(Color(0.16, 0.10, 0.07), 0.82, 0.08)
			var m_tray := _make_mat(Color(0.62, 0.68, 0.72), 0.32, 0.65)
			var m_safe := _make_mat(Color(0.88, 0.28, 0.16), 0.25, 0.0, Color(0.95, 0.32, 0.16), 2.2)
			_box(dark, Vector3(1.65, 0.88, 0.62), Vector3(0.0, 0.44, 0.0), m_wood)
			_box(dark, Vector3(0.48, 0.10, 0.36), Vector3(-0.35, 0.94, 0.04), m_tray)
			_box(dark, Vector3(0.48, 0.10, 0.36), Vector3(0.32, 0.94, 0.04), m_tray)
			_box(dark, Vector3(0.26, 0.26, 0.22), Vector3(0.0, 1.85, -0.05), m_safe)
			var sl := OmniLight3D.new()
			sl.light_color = Color(0.92, 0.36, 0.20)
			sl.light_energy = 1.2
			sl.omni_range = 4.2
			sl.position = Vector3(0.0, 1.75, 0.35)
			dark.add_child(sl)
			parent.add_child(dark)
		elif hk == "campus_wharf_arkham":
			var wharf := Node3D.new()
			wharf.name = "Prop_SSArkhamWharf"
			wharf.position = Vector3(hx, hy, -1.85)
			var m_hull := _make_mat(Color(0.09, 0.10, 0.12), 0.72, 0.25)
			var m_timber := _make_mat(Color(0.24, 0.16, 0.10), 0.86, 0.06)
			var m_lantern := _make_mat(Color(0.62, 0.92, 0.95), 0.20, 0.12, Color(0.56, 0.90, 0.95), 2.3)
			_box(wharf, Vector3(3.40, 2.60, 0.75), Vector3(0.4, 1.30, -0.35), m_hull)
			_box(wharf, Vector3(0.32, 1.15, 0.32), Vector3(-1.10, 0.58, 0.15), m_timber)
			_box(wharf, Vector3(0.26, 0.34, 0.26), Vector3(-1.10, 1.32, 0.15), m_lantern)
			var wl := OmniLight3D.new()
			wl.light_color = Color(0.61, 0.90, 0.93)
			wl.light_energy = 1.65
			wl.omni_range = 5.8
			wl.position = Vector3(-1.10, 1.45, 0.55)
			wharf.add_child(wl)
			parent.add_child(wharf)

	# 2. Shining Trapezohedron Iron Crate (behind walking lane, crimson-striated crystal inside)
	for tr in GameState.trapezohedrons:
		var tx := float(tr.get("x", 0.0))
		var tnode := Node3D.new()
		tnode.name = "Prop_TrapezohedronVault"
		tnode.position = Vector3(tx, 0.0, -1.75)
		var m_iron := _make_mat(Color(0.09, 0.09, 0.11), 0.52, 0.74)
		var m_crys := _make_mat(Color(0.32, 0.06, 0.10), 0.18, 0.25, Color(0.95, 0.24, 0.18), 2.1)
		_box(tnode, Vector3(0.95, 0.92, 0.72), Vector3(0.0, 0.46, 0.0), m_iron)
		_box(tnode, Vector3(0.30, 0.44, 0.30), Vector3(0.0, 1.15, 0.0), m_crys, Vector3(24.0, 45.0, 18.0))
		var tl := OmniLight3D.new()
		tl.light_color = Color(0.95, 0.28, 0.22)
		tl.light_energy = 1.35
		tl.omni_range = 4.8
		tl.position = Vector3(0.0, 1.35, 0.4)
		tnode.add_child(tl)
		parent.add_child(tnode)

	# 3. Gilman's 37°/143° Non-Euclidean Corner Fold (violet acute prism behind lane)
	for wp in GameState.witch_portals:
		var wx := float(wp.get("x", 0.0))
		var pnode := Node3D.new()
		pnode.name = "Prop_WitchCornerFold"
		pnode.position = Vector3(wx, 0.0, -1.55)
		var m_vio := _make_mat(Color(0.64, 0.34, 0.96), 0.25, 0.22, Color(0.70, 0.38, 1.0), 2.2)
		_box(pnode, Vector3(0.18, 2.95, 0.18), Vector3(-0.32, 1.48, 0.0), m_vio, Vector3(0.0, 0.0, 14.0))
		_box(pnode, Vector3(0.18, 2.95, 0.18), Vector3(0.32, 1.48, 0.0), m_vio, Vector3(0.0, 0.0, -14.0))
		var pl := OmniLight3D.new()
		pl.light_color = Color(0.74, 0.46, 0.96)
		pl.light_energy = 1.85
		pl.omni_range = 5.4
		pl.position = Vector3(0.0, 1.6, 0.5)
		pnode.add_child(pl)
		parent.add_child(pnode)

	# 4. Shunned House Phosphorescent Cellar Mold (flat danger floor patch, y <= 0.05)
	for fp in GameState.fungal_patches:
		var fx := float(fp.get("x", 0.0))
		var fw := float(fp.get("w", 2.4))
		var fnode := Node3D.new()
		fnode.name = "Hazard_CellarMold"
		fnode.position = Vector3(fx, 0.0, 0.0)
		var m_mold := _make_mat(Color(0.72, 0.88, 0.32), 0.55, 0.0, Color(0.95, 0.30, 0.14), 1.85)
		_box(fnode, Vector3(fw, 0.04, 1.35), Vector3(0.0, 0.02, 0.0), m_mold)
		var ml := OmniLight3D.new()
		ml.light_color = WorldBuilder3D.COL_DANGER
		ml.light_energy = 1.6
		ml.omni_range = 3.8
		ml.position = Vector3(0.0, 0.45, 0.15)
		fnode.add_child(ml)
		parent.add_child(fnode)
		fungal_nodes_out.append(fnode)

