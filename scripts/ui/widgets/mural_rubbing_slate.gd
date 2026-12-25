class_name MuralRubbingSlate
extends Control
## Drawn widget used by the menus (scripts/ui/menus/).

signal clarity_changed(clarity: float)

const COLS := 16
const ROWS := 8

var _glyph: String = "STAR"
var _cells: PackedFloat32Array = PackedFloat32Array()
var _dragging: bool = false
var _sweep_idx: int = 0
var _seed_hash: int = 0
var _last_sfx_ms: int = 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	_cells.resize(COLS * ROWS)
	_cells.fill(0.0)

func setup(glyph: String, seed_hash: int) -> void:
	_glyph = glyph
	_seed_hash = seed_hash
	_sweep_idx = 0
	_dragging = false
	_cells.resize(COLS * ROWS)
	_cells.fill(0.0)
	queue_redraw()

func get_clarity() -> float:
	if _cells.is_empty():
		return 0.0
	var sum := 0.0
	for v in _cells:
		sum += v
	return clampf(sum / float(_cells.size()), 0.0, 1.0)

func sweep_stroke() -> void:
	# Deterministic tactile diagonal-horizontal charcoal pass for keyboard/gamepad & click button
	var pass_idx := _sweep_idx % 4
	_sweep_idx += 1
	var target_row := 1.5 + float(pass_idx) * 1.75
	for c in range(COLS):
		var wave_r := target_row + sin(float(c) * 0.45 + float(pass_idx) * 1.3) * 0.9
		_rub_grid_point(float(c) + 0.5, wave_r, 1.75, 0.72)
	# Also lightly brush center glyph zone so 2–3 sweeps give sharp recognition
	_rub_grid_point(float(COLS) * 0.5 + float(pass_idx - 1) * 1.6, float(ROWS) * 0.5, 2.3, 0.55)
	clarity_changed.emit(get_clarity())
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			_rub_at_pos(event.position)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_rub_at_pos(event.position)
		accept_event()

func _rub_at_pos(pos: Vector2) -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	var gx := clampf(pos.x / size.x, 0.0, 1.0) * float(COLS)
	var gy := clampf(pos.y / size.y, 0.0, 1.0) * float(ROWS)
	_rub_grid_point(gx, gy, 1.85, 0.46)
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_sfx_ms > 160:
		_last_sfx_ms = now_ms
		AudioEngine.play_sfx("paper", -12.0)
	clarity_changed.emit(get_clarity())
	queue_redraw()

func _rub_grid_point(gx: float, gy: float, radius: float, strength: float) -> void:
	for r in range(ROWS):
		for c in range(COLS):
			var dx := (float(c) + 0.5) - gx
			var dy := (float(r) + 0.5) - gy
			var d := sqrt(dx * dx + dy * dy)
			if d <= radius:
				var falloff := 1.0 - (d / radius) * 0.65
				var idx := r * COLS + c
				_cells[idx] = clampf(_cells[idx] + strength * falloff, 0.0, 1.0)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 2.0 or h <= 2.0:
		return

	# 1. Dark basalt slate backing + subtle carved 5-sided architectural border lines
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.065, 0.075, 1.0), true)
	var margin := 14.0
	var frame_pts := PackedVector2Array([
		Vector2(margin + 18.0, margin),
		Vector2(w - margin - 18.0, margin),
		Vector2(w - margin, margin + 22.0),
		Vector2(w - margin, h - margin),
		Vector2(margin, h - margin),
		Vector2(margin, margin + 22.0),
		Vector2(margin + 18.0, margin),
	])
	draw_polyline(frame_pts, Color(0.32, 0.28, 0.21, 0.55), 1.5, true)

	# 2. Procedural 1931 engraved basalt chisel marks & Elder relief glyph in the center
	var cx := w * 0.5
	var cy := h * 0.52
	var rad := minf(w * 0.22, h * 0.36)
	_draw_carved_glyph(Vector2(cx, cy), rad)

	# Subtle flanking Elder dot-work & surveyor scale ticks
	for s in [-1.0, 1.0]:
		var sx: float = cx + float(s) * (rad + 76.0)
		draw_line(Vector2(sx, margin + 24.0), Vector2(sx, h - margin - 24.0), Color(0.28, 0.36, 0.40, 0.35), 1.0)
		for k in range(5):
			var ty := lerpf(margin + 36.0, h - margin - 36.0, float(k) / 4.0)
			draw_line(Vector2(sx - 8.0, ty), Vector2(sx + 8.0, ty), Color(0.45, 0.62, 0.66, 0.45), 1.5)

	# 3. Frost & unrubbed vellum overlay grid — rubbing scrapes away rime and deposits dark charcoal
	var cw := w / float(COLS)
	var ch := h / float(ROWS)
	for r in range(ROWS):
		for c in range(COLS):
			var rub := _cells[r * COLS + c]
			var cell_rect := Rect2(Vector2(float(c) * cw, float(r) * ch), Vector2(cw + 0.8, ch + 0.8))
			var n := float(((c * 73 + r * 137 + _seed_hash) & 31)) / 31.0
			if rub < 0.96:
				var frost_alpha := clampf((1.0 - rub) * (0.90 + 0.08 * n), 0.0, 0.98)
				var frost_col := Color(0.76 - 0.10 * n, 0.81 - 0.08 * n, 0.83 - 0.06 * n, frost_alpha)
				draw_rect(cell_rect, frost_col, true)
				# Hand-hatched rime / parchment grain lines
				if frost_alpha > 0.25:
					var p0 := cell_rect.position + Vector2(3.0, ch * (0.25 + 0.5 * n))
					var p1 := cell_rect.position + Vector2(cw - 3.0, ch * (0.75 - 0.4 * n))
					draw_line(p0, p1, Color(0.92, 0.95, 0.96, frost_alpha * 0.35), 1.0)
			if rub > 0.12:
				# Charcoal graphite dust along rubbed ridges
				var grain_a := minf(rub, 1.0) * (0.14 + 0.10 * n)
				var g0 := cell_rect.position + Vector2(2.0, 2.0 + n * (ch - 4.0))
				var g1 := cell_rect.position + Vector2(cw - 2.0, ch - 2.0 - n * (ch - 4.0))
				draw_line(g0, g1, Color(0.05, 0.05, 0.06, grain_a), 1.5)

	# 4. Crisp vellum corner brackets
	var corner_col := Color(0.72, 0.58, 0.34, 0.85)
	draw_line(Vector2(6, 6), Vector2(22, 6), corner_col, 2.0)
	draw_line(Vector2(6, 6), Vector2(6, 22), corner_col, 2.0)
	draw_line(Vector2(w - 6, 6), Vector2(w - 22, 6), corner_col, 2.0)
	draw_line(Vector2(w - 6, 6), Vector2(w - 6, 22), corner_col, 2.0)
	draw_line(Vector2(6, h - 6), Vector2(22, h - 6), corner_col, 2.0)
	draw_line(Vector2(6, h - 6), Vector2(6, h - 22), corner_col, 2.0)
	draw_line(Vector2(w - 6, h - 6), Vector2(w - 22, h - 6), corner_col, 2.0)
	draw_line(Vector2(w - 6, h - 6), Vector2(w - 6, h - 22), corner_col, 2.0)

func _draw_carved_glyph(center: Vector2, r: float) -> void:
	var glow := Color(0.61, 0.90, 0.93, 0.42)
	var ink := Color(0.93, 0.92, 0.86, 0.96)
	var shadow := Color(0.02, 0.02, 0.03, 0.85)

	match _glyph:
		"STAR":
			# Five-pointed Elder Star with inner pentagon & five-fold center dot
			var outer := PackedVector2Array()
			var star_pts := PackedVector2Array()
			for i in range(5):
				var ang := -PI * 0.5 + float(i) * TAU / 5.0
				outer.append(center + Vector2(cos(ang), sin(ang)) * r)
			for i in range(6):
				var idx := (i * 2) % 5
				star_pts.append(outer[idx])
			draw_polyline(star_pts, glow, 7.0, true)
			draw_polyline(star_pts, ink, 3.2, true)
			var pent := PackedVector2Array()
			for i in range(6):
				var ang := -PI * 0.5 + float(i % 5) * TAU / 5.0 + PI / 5.0
				pent.append(center + Vector2(cos(ang), sin(ang)) * (r * 0.42))
			draw_polyline(pent, Color(0.72, 0.58, 0.34, 0.85), 2.0, true)
			draw_circle(center, 5.0, ink)
		"EYE":
			# Almond Elder Eye with concentric iris, vertical slit pupil, and five radial lashes
			var top_arc := PackedVector2Array()
			var bot_arc := PackedVector2Array()
			for i in range(17):
				var t := lerpf(-1.0, 1.0, float(i) / 16.0)
				var x := center.x + t * r * 1.18
				var bend := (1.0 - t * t) * r * 0.62
				top_arc.append(Vector2(x, center.y - bend))
				bot_arc.append(Vector2(x, center.y + bend))
			draw_polyline(top_arc, glow, 7.0, true)
			draw_polyline(bot_arc, glow, 7.0, true)
			draw_polyline(top_arc, ink, 3.2, true)
			draw_polyline(bot_arc, ink, 3.2, true)
			draw_arc(center, r * 0.36, 0.0, TAU, 28, ink, 2.8, true)
			draw_line(center + Vector2(0, -r * 0.28), center + Vector2(0, r * 0.28), glow, 6.0, true)
			draw_line(center + Vector2(0, -r * 0.28), center + Vector2(0, r * 0.28), ink, 2.6, true)
			for i in range(-2, 3):
				var a := -PI * 0.5 + float(i) * 0.34
				draw_line(center + Vector2(cos(a), sin(a)) * (r * 0.72), center + Vector2(cos(a), sin(a)) * (r * 0.98), ink, 2.2, true)
		"WAVE":
			# Three stacked cyclopean subterranean sea waves with crested curls
			for row in range(-1, 2):
				var pts := PackedVector2Array()
				var y0 := center.y + float(row) * (r * 0.44)
				for i in range(25):
					var t := float(i) / 24.0
					var x := center.x + lerpf(-r * 1.15, r * 1.15, t)
					var y := y0 - sin(t * TAU * 2.0 + float(row) * 0.6) * (r * 0.16)
					pts.append(Vector2(x, y))
				draw_polyline(pts, glow, 6.5, true)
				draw_polyline(pts, ink, 3.0, true)
		"WING":
			# Five-ribbed Elder Thing fan-wing with scalloped membrane arch
			var base := center + Vector2(0, r * 0.72)
			var tips := PackedVector2Array()
			for i in range(5):
				var ang := lerpf(-PI * 0.86, -PI * 0.14, float(i) / 4.0)
				var tip := base + Vector2(cos(ang), sin(ang)) * (r * 1.38)
				tips.append(tip)
				draw_line(base, tip, glow, 6.0, true)
				draw_line(base, tip, ink, 2.8, true)
			draw_polyline(tips, glow, 6.5, true)
			draw_polyline(tips, ink, 3.0, true)
			var mid := PackedVector2Array()
			for t_pt in tips:
				mid.append(base.lerp(t_pt, 0.58))
			draw_polyline(mid, Color(0.72, 0.58, 0.34, 0.9), 2.0, true)
			draw_circle(base, 5.5, ink)
		"SPIRE":
			# Stepped cyclopean five-sided basalt ziggurat & sharp obelisk crown
			var spire := PackedVector2Array([
				center + Vector2(-r * 0.85, r * 0.76),
				center + Vector2(-r * 0.58, r * 0.20),
				center + Vector2(-r * 0.36, r * 0.20),
				center + Vector2(-r * 0.22, -r * 0.36),
				center + Vector2(0.0, -r * 0.96),
				center + Vector2(r * 0.22, -r * 0.36),
				center + Vector2(r * 0.36, r * 0.20),
				center + Vector2(r * 0.58, r * 0.20),
				center + Vector2(r * 0.85, r * 0.76),
				center + Vector2(-r * 0.85, r * 0.76),
			])
			draw_polyline(spire, glow, 7.0, true)
			draw_polyline(spire, ink, 3.2, true)
			draw_line(center + Vector2(0.0, -r * 0.92), center + Vector2(0.0, r * 0.72), Color(0.72, 0.58, 0.34, 0.85), 2.0, true)
			draw_line(center + Vector2(-r * 0.56, r * 0.46), center + Vector2(r * 0.56, r * 0.46), ink, 2.2, true)
			draw_rect(Rect2(center + Vector2(-r * 0.12, r * 0.36), Vector2(r * 0.24, r * 0.40)), shadow, true)
		_:
			draw_circle(center, r * 0.5, ink)
