class_name StarLockDial
extends Control
## The three-ring star lock, drawn by hand: basalt rings with brass rims, the
## keystone window at twelve o'clock, a ring list on the left and what sits
## under the keystone on the right. Brass marks the ring in hand, verdigris a
## seal that matches its decoded clue, crimson a wrong attempt.

signal dial_changed

const GLYPHS := ["STAR", "EYE", "WAVE", "WING", "SPIRE"]
const RING_RADII := [
	[124.0, 91.0],
	[88.0, 57.0],
	[54.0, 24.0],
]

const LEGEND_W := 138.0

var selected_ring: int = 0
var ring_indices: Array[int] = [0, 1, 2]
var _vis_angles: Array[float] = [0.0, 0.0, 0.0]
var _shock_timer: float = 0.0
var _psy_strain: float = 0.0
var _dragging: bool = false
var _drag_prev_ang: float = 0.0
var _drag_accum: float = 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func setup_from_gate() -> void:
	selected_ring = 0
	_shock_timer = 0.0
	_dragging = false
	var offsets := [2, 3, 1]
	for r in range(3):
		var target_g := String(GameState.gate_code[r]) if r < GameState.gate_code.size() else "STAR"
		var base_idx := maxi(0, GLYPHS.find(target_g))
		ring_indices[r] = (base_idx + offsets[r]) % GLYPHS.size()
		_vis_angles[r] = _target_angle_for(ring_indices[r])
	queue_redraw()

func _target_angle_for(glyph_idx: int) -> float:
	return -float(glyph_idx) * (TAU / float(GLYPHS.size()))

func select_ring(r: int) -> void:
	selected_ring = clampi(r, 0, 2)
	dial_changed.emit()
	queue_redraw()

func spin_selected(delta_step: int) -> void:
	ring_indices[selected_ring] = posmod(ring_indices[selected_ring] + delta_step, GLYPHS.size())
	dial_changed.emit()
	queue_redraw()

func set_ring_glyph(r: int, glyph: String) -> void:
	var idx := GLYPHS.find(glyph)
	if r >= 0 and r < 3 and idx >= 0:
		ring_indices[r] = idx
		_vis_angles[r] = _target_angle_for(idx)
		dial_changed.emit()
		queue_redraw()

func get_aligned_glyphs() -> Array:
	return [
		GLYPHS[ring_indices[0]],
		GLYPHS[ring_indices[1]],
		GLYPHS[ring_indices[2]],
	]

func trigger_mismatch_shock() -> void:
	_shock_timer = 0.45
	queue_redraw()

func tick_anim(delta: float, strain: float) -> void:
	var dirty := absf(_psy_strain - strain) > 0.01
	_psy_strain = strain
	if _shock_timer > 0.0:
		_shock_timer = maxf(0.0, _shock_timer - delta)
		dirty = true
	for r in range(3):
		var tgt := _target_angle_for(ring_indices[r])
		var diff := wrapf(tgt - _vis_angles[r], -PI, PI)
		if absf(diff) > 0.002:
			_vis_angles[r] = lerp_angle(_vis_angles[r], tgt, clampf(delta * 16.0, 0.0, 1.0))
			dirty = true
		else:
			_vis_angles[r] = tgt
	if dirty:
		queue_redraw()

func _dial_center() -> Vector2:
	return Vector2(size.x * 0.50, size.y * 0.52)


## The box for ring `r` in the left-hand ring list (or the right-hand keystone
## readout). Used for drawing and for mouse clicks.
func _legend_rect(r: int, right_side: bool) -> Rect2:
	var top := size.y * 0.52 - 92.0 + float(r) * 62.0
	return Rect2(Vector2(size.x - 16.0 - LEGEND_W if right_side else 16.0, top), Vector2(LEGEND_W, 50.0))

func _gui_input(event: InputEvent) -> void:
	var center := _dial_center()
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var rel := mb.position - center
		var dist := rel.length()
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			spin_selected(-1)
			AudioEngine.play_sfx("dial_turn")
			accept_event()
			return
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spin_selected(1)
			AudioEngine.play_sfx("dial_turn")
			accept_event()
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				# Clicking a ring's name in the left-hand list takes that ring in hand.
				for r in range(3):
					if _legend_rect(r, false).has_point(mb.position):
						select_ring(r)
						AudioEngine.play_sfx("brass", -6.0)
						accept_event()
						return
				for r in range(3):
					var ro: float = RING_RADII[r][0]
					var ri: float = RING_RADII[r][1]
					if dist <= ro + 4.0 and dist >= ri - 3.0:
						selected_ring = r
						break
				_dragging = true
				_drag_prev_ang = atan2(rel.y, rel.x)
				_drag_accum = 0.0
				# Clicking a side of a ring also gives immediate single-step tactile rotation
				if dist >= 22.0 and dist <= 132.0 and absf(rel.x) > 16.0:
					spin_selected(1 if rel.x > 0.0 else -1)
					AudioEngine.play_sfx("dial_turn")
				else:
					dial_changed.emit()
					queue_redraw()
				accept_event()
			else:
				_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var rel_m := (event as InputEventMouseMotion).position - center
		if rel_m.length() > 16.0:
			var ang := atan2(rel_m.y, rel_m.x)
			var d_ang := wrapf(ang - _drag_prev_ang, -PI, PI)
			_drag_prev_ang = ang
			_drag_accum += d_ang
			var step_rad := TAU / float(GLYPHS.size())
			if absf(_drag_accum) >= step_rad * 0.72:
				var dir_step := -1 if _drag_accum > 0.0 else 1
				_drag_accum = 0.0
				spin_selected(dir_step)
				AudioEngine.play_sfx("dial_turn")
				accept_event()

func _draw_annulus(center: Vector2, r_in: float, r_out: float, col: Color, segs: int = 40) -> void:
	for i in range(segs):
		var a0 := float(i) * TAU / float(segs)
		var a1 := float(i + 1) * TAU / float(segs)
		var quad := PackedVector2Array([
			center + Vector2(cos(a0), sin(a0)) * r_in,
			center + Vector2(cos(a0), sin(a0)) * r_out,
			center + Vector2(cos(a1), sin(a1)) * r_out,
			center + Vector2(cos(a1), sin(a1)) * r_in,
		])
		draw_colored_polygon(quad, col)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 4.0 or h <= 4.0:
		return
	var center := _dial_center()
	var brass := MenuStyle.COL_BRASS
	var brass_hi := MenuStyle.COL_BRASS_HI
	var signal_col := ApparatusKit.COL_SIGNAL
	var shock := _shock_timer / 0.45

	# 1. Dark well floor and corner brackets (the brackets redden under strain)
	ApparatusKit.draw_well_floor(self, size)
	ApparatusKit.draw_corner_brackets(self, size, MenuStyle.COL_BRASS_DIM.lerp(Color(ApparatusKit.COL_STRAIN, 0.6), _psy_strain * 0.5))

	# Faint five-pointed setting behind the wheels, and the fixed degree ring
	var bg_pent := PackedVector2Array()
	for i in range(6):
		var a := -PI * 0.5 + float(i % 5) * TAU / 5.0
		bg_pent.append(center + Vector2(cos(a), sin(a)) * 138.0)
	draw_polyline(bg_pent, Color(brass, 0.16), 1.0, true)
	for k in range(25):
		var ta := float(k) * TAU / 25.0
		var major := (k % 5) == 0
		var r1 := 134.0 if major else 130.0
		draw_line(center + Vector2(cos(ta), sin(ta)) * 126.5, center + Vector2(cos(ta), sin(ta)) * r1, Color(brass, 0.85 if major else 0.4), 1.5 if major else 1.0)

	# 2. Three concentric basalt rings with brass rims
	var ring_fills: Array[Color] = [
		Color(0.115, 0.108, 0.10, 1.0),
		Color(0.092, 0.087, 0.081, 1.0),
		Color(0.072, 0.068, 0.064, 1.0),
	]
	for r in range(3):
		var ro: float = RING_RADII[r][0]
		var ri: float = RING_RADII[r][1]
		var rmid := (ro + ri) * 0.5
		var is_sel := (r == selected_ring)
		var fill_col: Color = ring_fills[r].lightened(0.06 if is_sel else 0.0)
		if _shock_timer > 0.0:
			fill_col = fill_col.lerp(Color(0.36, 0.08, 0.07, 1.0), shock)
		_draw_annulus(center, ri, ro, fill_col, 45)

		var base_rot := _vis_angles[r]
		for g_i in range(GLYPHS.size()):
			# Divider spoke halfway between slots
			var div_a := -PI * 0.5 + base_rot + (float(g_i) + 0.5) * (TAU / 5.0)
			draw_line(
				center + Vector2(cos(div_a), sin(div_a)) * (ri + 2.0),
				center + Vector2(cos(div_a), sin(div_a)) * (ro - 2.0),
				Color(brass, 0.35),
				1.0
			)
			# Carved Elder Glyph slot
			var slot_a := -PI * 0.5 + base_rot + float(g_i) * (TAU / 5.0)
			var g_pos := center + Vector2(cos(slot_a), sin(slot_a)) * rmid
			var at_top: bool = (g_i == ring_indices[r])
			var known_g: String = String(GameState.known_glyphs[r]) if r < GameState.known_glyphs.size() else ""
			var matches_clue: bool = at_top and known_g != "" and GLYPHS[g_i] == known_g
			var glyph_rad := (ro - ri) * 0.32
			_draw_mini_glyph(g_pos, glyph_rad, GLYPHS[g_i], at_top, is_sel, matches_clue)
	# Rims go on after every ring face, so the ring in hand keeps a clean bright edge
	for r in range(3):
		var is_sel_rim := (r == selected_ring)
		draw_arc(center, RING_RADII[r][1], 0.0, TAU, 64, Color(brass, 0.55), 1.0, true)
		if not is_sel_rim:
			draw_arc(center, RING_RADII[r][0], 0.0, TAU, 64, Color(brass, 0.7), 1.2, true)
	draw_arc(center, RING_RADII[selected_ring][0], 0.0, TAU, 64, brass_hi, 2.6, true)
	draw_arc(center, RING_RADII[selected_ring][1], 0.0, TAU, 64, brass_hi, 1.6, true)

	# 3. Brass keystone window and pointer at twelve o'clock
	var kw := 26.0
	var ky_top := center.y - 129.0
	var ky_bot := center.y - 21.0
	draw_rect(Rect2(Vector2(center.x - kw * 0.5, ky_top), Vector2(kw, ky_bot - ky_top)), Color(MenuStyle.COL_VELLUM, 0.06), true)
	draw_rect(Rect2(Vector2(center.x - kw * 0.5, ky_top), Vector2(kw, ky_bot - ky_top)), brass_hi, false, 1.5)
	var ptr := PackedVector2Array([
		Vector2(center.x, ky_top + 2.0),
		Vector2(center.x - 8.0, ky_top - 9.0),
		Vector2(center.x + 8.0, ky_top - 9.0),
	])
	draw_colored_polygon(ptr, brass_hi)

	# 4. Obsidian hub with the gate's own star
	draw_circle(center, 22.0, ApparatusKit.WELL_BG)
	draw_arc(center, 22.0, 0.0, TAU, 32, brass, 1.5, true)
	var hub_col := ApparatusKit.COL_STRAIN if _shock_timer > 0.0 else brass_hi
	_draw_mini_glyph(center, 11.5, "STAR", true, true, false, hub_col)

	# 5. Left: the three rings and their decoded clues. Right: what sits under the keystone.
	var names: Array[String] = ["I · OUTER", "II · MIDDLE", "III · INNER"]
	var romans: Array[String] = ["I", "II", "III"]
	var head_y := _legend_rect(0, false).position.y - 10.0
	ApparatusKit.draw_text(self, Vector2(16.0, head_y), "RINGS", MenuStyle.FS_MICRO, brass)
	ApparatusKit.draw_text(self, Vector2(w - 16.0 - LEGEND_W, head_y), "AT THE KEYSTONE", MenuStyle.FS_MICRO, brass)
	for r in range(3):
		var is_sel_r := (r == selected_ring)
		var clue := String(GameState.known_glyphs[r]) if r < GameState.known_glyphs.size() else ""
		var cur_g: String = GLYPHS[ring_indices[r]]
		var matched := clue != "" and cur_g == clue
		var text_w := LEGEND_W - 20.0

		var box_l := _legend_rect(r, false)
		draw_rect(box_l, Color(brass, 0.12) if is_sel_r else Color(ApparatusKit.PLATE_BG, 0.7), true)
		draw_rect(box_l, brass_hi if is_sel_r else MenuStyle.COL_BRASS_DIM, false, 1.5 if is_sel_r else 1.0)
		ApparatusKit.draw_text(self, box_l.position + Vector2(10.0, 20.0), "RING %s" % names[r], MenuStyle.FS_CAPTION, brass_hi if is_sel_r else MenuStyle.COL_VELLUM, text_w)
		ApparatusKit.draw_text(self, box_l.position + Vector2(10.0, 39.0), "Clue · %s" % (clue if clue != "" else "unknown"), MenuStyle.FS_CAPTION, signal_col if clue != "" else MenuStyle.COL_VELLUM_DIM, text_w)

		var box_r := _legend_rect(r, true)
		draw_rect(box_r, Color(signal_col, 0.12) if matched else Color(ApparatusKit.PLATE_BG, 0.7), true)
		draw_rect(box_r, signal_col if matched else (brass_hi if is_sel_r else MenuStyle.COL_BRASS_DIM), false, 1.5 if (matched or is_sel_r) else 1.0)
		ApparatusKit.draw_text(self, box_r.position + Vector2(10.0, 19.0), "SEAL %s%s" % [romans[r], "  ·  MATCH" if matched else ""], MenuStyle.FS_MICRO, signal_col if matched else brass, text_w)
		ApparatusKit.draw_text(self, box_r.position + Vector2(10.0, 40.0), cur_g, MenuStyle.FS_BODY, signal_col if matched else MenuStyle.COL_VELLUM, text_w - 28.0)
		_draw_mini_glyph(box_r.position + Vector2(LEGEND_W - 22.0, 27.0), 10.0, cur_g, true, true, matched)

func _draw_mini_glyph(c: Vector2, r: float, glyph: String, at_top: bool, ring_sel: bool, matched: bool, override_col = null) -> void:
	var ink: Color
	if override_col is Color:
		ink = override_col
	elif matched:
		ink = ApparatusKit.COL_SIGNAL.lightened(0.15)
	elif at_top:
		ink = MenuStyle.COL_VELLUM
	elif ring_sel:
		ink = Color(MenuStyle.COL_VELLUM, 0.72)
	else:
		ink = Color(MenuStyle.COL_VELLUM, 0.42)
	var w := 2.1 if at_top else 1.5

	match glyph:
		"STAR":
			var outer := PackedVector2Array()
			var pts := PackedVector2Array()
			for i in range(5):
				var a := -PI * 0.5 + float(i) * TAU / 5.0
				outer.append(c + Vector2(cos(a), sin(a)) * r)
			for i in range(6):
				pts.append(outer[(i * 2) % 5])
			draw_polyline(pts, ink, w, true)
		"EYE":
			var top_a := PackedVector2Array()
			var bot_a := PackedVector2Array()
			for i in range(9):
				var t := lerpf(-1.0, 1.0, float(i) / 8.0)
				var x := c.x + t * r * 1.12
				var b := (1.0 - t * t) * r * 0.58
				top_a.append(Vector2(x, c.y - b))
				bot_a.append(Vector2(x, c.y + b))
			draw_polyline(top_a, ink, w, true)
			draw_polyline(bot_a, ink, w, true)
			draw_circle(c, r * 0.24, ink)
		"WAVE":
			for row in [-1, 1]:
				var wpts := PackedVector2Array()
				var y0 := c.y + float(row) * r * 0.34
				for i in range(11):
					var t := float(i) / 10.0
					wpts.append(Vector2(c.x + lerpf(-r, r, t), y0 - sin(t * TAU * 1.5) * r * 0.22))
				draw_polyline(wpts, ink, w, true)
		"WING":
			var base := c + Vector2(0.0, r * 0.65)
			var tips := PackedVector2Array()
			for i in range(5):
				var a := lerpf(-PI * 0.85, -PI * 0.15, float(i) / 4.0)
				var tip := base + Vector2(cos(a), sin(a)) * (r * 1.32)
				tips.append(tip)
				draw_line(base, tip, ink, w * 0.85, true)
			draw_polyline(tips, ink, w, true)
		"SPIRE":
			var sp := PackedVector2Array([
				c + Vector2(-r * 0.78, r * 0.75),
				c + Vector2(-r * 0.48, r * 0.18),
				c + Vector2(-r * 0.24, -r * 0.32),
				c + Vector2(0.0, -r * 0.92),
				c + Vector2(r * 0.24, -r * 0.32),
				c + Vector2(r * 0.48, r * 0.18),
				c + Vector2(r * 0.78, r * 0.75),
				c + Vector2(-r * 0.78, r * 0.75),
			])
			draw_polyline(sp, ink, w, true)
		_:
			draw_circle(c, r * 0.5, ink)
