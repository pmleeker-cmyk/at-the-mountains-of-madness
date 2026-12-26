extends RefCounted
class_name MiskatonicBuilder
## Procedural 3D architecture for Chapter IV: Miskatonic University (Arkham, 1931).
## All decorative masonry, arches, bookshelves, and lamps sit strictly behind the
## walking lane (z <= -1.2) so nothing blocks or intersects Prof. Dyer's path.


static func _make_mat(col: Color, rough: float = 0.88, metal: float = 0.08, em_col: Color = Color.BLACK, em_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if em_e > 0.0:
		m.emission_enabled = true
		m.emission = em_col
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


static func build_miskatonic_bay(cx: float, ztype: String, zone_idx: int) -> Node3D:
	var root := Node3D.new()
	root.name = "MiskatonicBay_%s_%d" % [ztype, zone_idx]
	root.position = Vector3(cx, 0.0, 0.0)

	var is_catacombs := ztype == "miskatonic_catacombs"
	var brick_col := Color(0.11, 0.12, 0.13) if is_catacombs else Color(0.24, 0.13, 0.11)
	var trim_col := Color(0.16, 0.18, 0.17) if is_catacombs else Color(0.42, 0.39, 0.34)
	var wood_col := Color(0.10, 0.09, 0.08) if is_catacombs else Color(0.17, 0.11, 0.07)
	var floor_col := Color(0.09, 0.10, 0.10) if is_catacombs else Color(0.15, 0.12, 0.10)

	var m_brick := _make_mat(brick_col, 0.92, 0.04)
	var m_trim := _make_mat(trim_col, 0.86, 0.08)
	var m_wood := _make_mat(wood_col, 0.84, 0.06)
	var m_floor := _make_mat(floor_col, 0.80, 0.08)
	var m_iron := _make_mat(Color(0.08, 0.09, 0.10), 0.55, 0.62)
	var m_glass := _make_mat(Color(0.14, 0.22, 0.30), 0.25, 0.15, Color(0.24, 0.38, 0.52), 0.72)
	var m_lamp := _make_mat(Color(0.95, 0.78, 0.44), 0.25, 0.10, Color(0.96, 0.74, 0.34), 2.4)

	# Continuous corridor floor slab (strictly at y <= 0.0) & high ceiling cornice (y >= 5.2)
	_box(root, Vector3(16.6, 0.30, 5.4), Vector3(0.0, -0.15, -1.3), m_floor)
	_box(root, Vector3(16.6, 0.42, 5.4), Vector3(0.0, 5.45, -1.6), m_trim)

	# Georgian brick / catacomb stone back wall & wainscotting (strictly behind z = -2.8)
	_box(root, Vector3(16.6, 5.6, 0.45), Vector3(0.0, 2.75, -3.55), m_brick)
	_box(root, Vector3(16.6, 1.35, 0.16), Vector3(0.0, 0.68, -3.26), m_wood)
	_box(root, Vector3(16.6, 0.18, 0.22), Vector3(0.0, 1.38, -3.22), m_trim)

	# Limestone Gothic / Georgian pilasters & overhead arch spandrels
	for px in [-6.4, -2.1, 2.1, 6.4]:
		_box(root, Vector3(0.56, 5.4, 0.52), Vector3(px, 2.70, -3.10), m_trim)
		_box(root, Vector3(0.74, 0.24, 0.64), Vector3(px, 4.95, -3.04), m_trim)

	# Leaded Gothic campus windows (or damp catacomb stone arches in Zone 4)
	if not is_catacombs:
		for wx in [-4.25, 0.0, 4.25]:
			_box(root, Vector3(2.15, 2.65, 0.10), Vector3(wx, 3.15, -3.30), m_glass)
			_box(root, Vector3(2.35, 0.18, 0.20), Vector3(wx, 1.80, -3.24), m_trim)
			_box(root, Vector3(2.35, 0.22, 0.20), Vector3(wx, 4.52, -3.24), m_trim)
			# Mullion crossbars
			_box(root, Vector3(0.08, 2.65, 0.14), Vector3(wx, 3.15, -3.22), m_iron)
			_box(root, Vector3(2.15, 0.08, 0.14), Vector3(wx, 3.15, -3.22), m_iron)
	else:
		# Deep catacomb rib arches & cyan-emerald Six-Thousand-Step Well masonry
		var m_well := _make_mat(Color(0.08, 0.24, 0.26), 0.4, 0.2, Color(0.18, 0.64, 0.72), 1.35)
		for wx in [-4.25, 0.0, 4.25]:
			_box(root, Vector3(2.4, 3.0, 0.18), Vector3(wx, 2.6, -3.28), m_iron)
		_box(root, Vector3(3.4, 0.18, 1.2), Vector3(3.6, 0.02, -2.55), m_well)

	# Zone-specific background set-dressing (strictly at z <= -2.35)
	if ztype == "miskatonic_library":
		# Tall mahogany bookstacks & folio rows in Orne Memorial Library
		for bx in [-5.2, -1.2, 2.8, 5.4]:
			_box(root, Vector3(1.55, 4.2, 0.55), Vector3(bx, 2.10, -2.85), m_wood)
			for sy in [0.75, 1.55, 2.35, 3.15, 3.85]:
				_box(root, Vector3(1.42, 0.08, 0.58), Vector3(bx, sy, -2.82), m_trim)
	elif ztype == "miskatonic_geology":
		# Museum mahogany specimen cabinets behind the walkway
		for cx_b in [-3.8, 0.8, 4.8]:
			_box(root, Vector3(2.1, 1.85, 0.62), Vector3(cx_b, 0.92, -2.85), m_wood)
			_box(root, Vector3(1.9, 0.95, 0.50), Vector3(cx_b, 1.30, -2.75), m_glass)
	elif ztype == "miskatonic_physics":
		# Tillinghast brass coils & violet quartz resonators
		var m_coil := _make_mat(Color(0.72, 0.56, 0.28), 0.35, 0.75)
		var m_uv := _make_mat(Color(0.62, 0.36, 0.96), 0.2, 0.2, Color(0.62, 0.36, 0.96), 2.1)
		for rx in [-3.6, 1.6, 5.0]:
			_box(root, Vector3(0.45, 2.4, 0.45), Vector3(rx, 1.2, -2.85), m_coil)
			_box(root, Vector3(0.32, 0.32, 0.32), Vector3(rx, 2.55, -2.85), m_uv, Vector3(0.0, 45.0, 45.0))
	elif ztype == "miskatonic_folklore":
		# Wilmarth's archive desks & brass phonograph horns
		var m_brass := _make_mat(Color(0.76, 0.60, 0.32), 0.32, 0.78)
		for fx in [-4.0, 0.4, 4.4]:
			_box(root, Vector3(1.8, 0.95, 0.68), Vector3(fx, 0.48, -2.82), m_wood)
			_box(root, Vector3(0.36, 0.32, 0.36), Vector3(fx + 0.25, 1.12, -2.76), m_brass)

	# Warm brass gas/electric wall sconces mounted high on pilasters
	for sx in [-4.25, 4.25]:
		_box(root, Vector3(0.16, 0.42, 0.22), Vector3(sx, 3.65, -3.02), m_iron)
		_box(root, Vector3(0.24, 0.28, 0.24), Vector3(sx, 3.92, -2.92), m_lamp)
		var sconce := OmniLight3D.new()
		sconce.light_color = Color(0.38, 0.78, 0.84) if is_catacombs else Color(0.95, 0.74, 0.42)
		sconce.light_energy = 1.15 if is_catacombs else 1.35
		sconce.omni_range = 8.5
		sconce.position = Vector3(sx, 3.75, -2.4)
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
	# 1. Special Collections Curio Cabinet (mahogany + brass glass case, behind walking lane)
	for h in GameState.hotspots:
		var hk := String(h.get("kind", ""))
		var hx := float(h.get("x", 0.0))
		var hy := float(h.get("y", 0.0))
		if hk == "museum_cabinet":
			var cab := Node3D.new()
			cab.name = "Prop_MuseumCabinet"
			cab.position = Vector3(hx, hy, -1.65)
			var m_wood := _make_mat(Color(0.20, 0.11, 0.07), 0.78, 0.10)
			var m_brass := _make_mat(Color(0.82, 0.66, 0.34), 0.30, 0.78)
			var m_glow := _make_mat(Color(0.56, 0.90, 0.94), 0.20, 0.15, Color(0.45, 0.88, 0.94), 1.65)
			_box(cab, Vector3(1.55, 2.05, 0.56), Vector3(0.0, 1.02, 0.0), m_wood)
			_box(cab, Vector3(1.32, 1.12, 0.14), Vector3(0.0, 1.24, 0.24), m_glow)
			_box(cab, Vector3(1.62, 0.12, 0.62), Vector3(0.0, 2.08, 0.0), m_brass)
			var cl := OmniLight3D.new()
			cl.light_color = Color(0.61, 0.90, 0.93)
			cl.light_energy = 1.25
			cl.omni_range = 4.6
			cl.position = Vector3(0.0, 1.4, 0.6)
			cab.add_child(cl)
			parent.add_child(cab)
		elif hk == "casebook_desk":
			var desk := Node3D.new()
			desk.name = "Prop_CasebookDesk"
			desk.position = Vector3(hx, hy, -1.70)
			var m_wood := _make_mat(Color(0.22, 0.13, 0.08), 0.78, 0.08)
			var m_lamp := _make_mat(Color(0.95, 0.80, 0.44), 0.22, 0.12, Color(0.95, 0.76, 0.36), 2.1)
			var m_paper := _make_mat(Color(0.88, 0.84, 0.74), 0.90, 0.0)
			_box(desk, Vector3(1.50, 0.86, 0.72), Vector3(0.0, 0.43, 0.0), m_wood)
			_box(desk, Vector3(0.46, 0.05, 0.34), Vector3(-0.22, 0.89, 0.05), m_paper)
			_box(desk, Vector3(0.24, 0.36, 0.24), Vector3(0.42, 1.04, -0.05), m_lamp)
			var dl := OmniLight3D.new()
			dl.light_color = Color(0.96, 0.78, 0.44)
			dl.light_energy = 1.35
			dl.omni_range = 4.6
			dl.position = Vector3(0.42, 1.35, 0.45)
			desk.add_child(dl)
			parent.add_child(desk)
		elif hk == "lead_antarctica":
			var tele := Node3D.new()
			tele.name = "Prop_LakeTelegram"
			tele.position = Vector3(hx, hy, -1.70)
			var m_wood := _make_mat(Color(0.18, 0.12, 0.08), 0.82, 0.08)
			var m_brass := _make_mat(Color(0.84, 0.68, 0.34), 0.28, 0.78)
			var m_cyan := _make_mat(Color(0.61, 0.90, 0.93), 0.25, 0.10, Color(0.55, 0.88, 0.94), 1.8)
			_box(tele, Vector3(1.10, 0.88, 0.62), Vector3(0.0, 0.44, 0.0), m_wood)
			_box(tele, Vector3(0.42, 0.28, 0.28), Vector3(0.0, 1.02, 0.0), m_brass)
			_box(tele, Vector3(0.32, 0.04, 0.24), Vector3(0.28, 0.90, 0.12), m_cyan)
			var tl2 := OmniLight3D.new()
			tl2.light_color = Color(0.61, 0.90, 0.93)
			tl2.light_energy = 1.3
			tl2.omni_range = 4.4
			tl2.position = Vector3(0.0, 1.35, 0.45)
			tele.add_child(tl2)
			parent.add_child(tele)
		elif hk == "lead_arkham_blackout":
			var crate := Node3D.new()
			crate.name = "Prop_HummingCrate"
			crate.position = Vector3(hx, hy, -1.75)
			var m_crate := _make_mat(Color(0.24, 0.17, 0.10), 0.86, 0.06)
			var m_seam := _make_mat(Color(0.52, 0.32, 0.92), 0.22, 0.20, Color(0.66, 0.40, 1.0), 2.1)
			_box(crate, Vector3(1.18, 1.02, 0.86), Vector3(0.0, 0.51, 0.0), m_crate)
			_box(crate, Vector3(1.20, 0.08, 0.88), Vector3(0.0, 0.62, 0.0), m_seam)
			var cl2 := OmniLight3D.new()
			cl2.light_color = Color(0.74, 0.46, 0.96)
			cl2.light_energy = 1.4
			cl2.omni_range = 4.5
			cl2.position = Vector3(0.0, 1.25, 0.45)
			crate.add_child(cl2)
			parent.add_child(crate)
		elif hk in ["campus_lore_orne", "campus_lore_wilmarth"]:
			var lect := Node3D.new()
			lect.name = "Prop_CampusLore"
			lect.position = Vector3(hx, hy, -1.68)
			var m_wood := _make_mat(Color(0.20, 0.12, 0.07), 0.80, 0.08)
			var m_page := _make_mat(Color(0.90, 0.85, 0.72), 0.85, 0.0, Color(0.86, 0.75, 0.54), 0.85)
			_box(lect, Vector3(0.76, 1.02, 0.54), Vector3(0.0, 0.51, 0.0), m_wood)
			_box(lect, Vector3(0.56, 0.08, 0.38), Vector3(0.0, 1.06, 0.02), m_page, Vector3(18.0, 0.0, 0.0))
			parent.add_child(lect)
		elif hk == "campus_gate":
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
			hearth.position = Vector3(hx, hy, -1.85)
			var m_brick := _make_mat(Color(0.28, 0.14, 0.11), 0.90, 0.05)
			var m_mantel := _make_mat(Color(0.18, 0.11, 0.07), 0.78, 0.08)
			var m_ember := _make_mat(Color(0.96, 0.48, 0.16), 0.25, 0.0, Color(0.98, 0.56, 0.18), 2.8)
			_box(hearth, Vector3(2.10, 2.25, 0.65), Vector3(0.0, 1.12, 0.0), m_brick)
			_box(hearth, Vector3(2.26, 0.16, 0.74), Vector3(0.0, 2.28, 0.04), m_mantel)
			_box(hearth, Vector3(1.12, 0.78, 0.24), Vector3(0.0, 0.45, 0.24), m_ember)
			var hl := OmniLight3D.new()
			hl.light_color = Color(0.98, 0.62, 0.28)
			hl.light_energy = 1.9
			hl.omni_range = 6.2
			hl.position = Vector3(0.0, 0.95, 0.65)
			hearth.add_child(hl)
			parent.add_child(hearth)
		elif hk == "campus_noticeboard":
			var board := Node3D.new()
			board.name = "Prop_CampusNoticeboard"
			board.position = Vector3(hx, hy, -1.82)
			var m_wood := _make_mat(Color(0.20, 0.12, 0.07), 0.80, 0.08)
			var m_cork := _make_mat(Color(0.42, 0.30, 0.18), 0.92, 0.0)
			var m_paper := _make_mat(Color(0.90, 0.86, 0.76), 0.88, 0.0, Color(0.86, 0.78, 0.62), 0.55)
			_box(board, Vector3(1.85, 1.32, 0.16), Vector3(0.0, 1.55, 0.0), m_wood)
			_box(board, Vector3(1.66, 1.12, 0.18), Vector3(0.0, 1.55, 0.02), m_cork)
			for px in [-0.48, 0.02, 0.48]:
				_box(board, Vector3(0.36, 0.46, 0.04), Vector3(px, 1.58, 0.12), m_paper)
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

